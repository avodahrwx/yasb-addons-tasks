pragma Singleton

import QtQuick
import Yasb
import Yasb.Common
import "backends"
import "tasks-logic.js" as Logic
import "backends/http-logic.js" as HttpLogic

// The tasks every Tasks widget shows: one backend, one set of timers and one cache for every bar. Widgets hand it
// their settings with configure(), and say when their popup opens and closes
QtObject {
    id: state

    readonly property DataFolder dataFolder: DataFolder {}
    readonly property string cacheFile: dataFolder.file("cache.json")
    // Your API tokens, entered in the popup and kept in the data folder: { ticktick, todoist }
    readonly property string tokensFile: dataFolder.file("tokens.json")
    property var tokens: Logic.parseTokens(FileStore.exists(tokensFile) ? FileStore.read(tokensFile) : "")
    property var config: Logic.resolveSettings({}, Logic.DEFAULTS)
    // The services' API address from a widget's settings: "" for the services' own. Kept apart from config, so the
    // Prefs settings file can't send the token elsewhere
    property string serviceAddress: ""
    // False until the first configure(), which loads the cache and starts the first refresh
    property bool started: false

    readonly property TickTickBackend ticktick: TickTickBackend {
        token: state.tokens.ticktick
        address: state.config.service === "ticktick" ? state.serviceAddress : ""
        projectId: state.config.service === "ticktick" ? state.activeProjectId : ""
        daysAhead: state.config.daysAhead
        showUndated: state.config.showUndated
    }
    readonly property TodoistBackend todoist: TodoistBackend {
        token: state.tokens.todoist
        address: state.config.service === "todoist" ? state.serviceAddress : ""
        projectId: state.config.service === "todoist" ? state.activeProjectId : ""
        daysAhead: state.config.daysAhead
        showUndated: state.config.showUndated
    }
    readonly property var backend: config.service === "todoist" ? todoist : ticktick
    // The service's desktop app when it's installed where the backend expects it, otherwise ""
    readonly property string appFile: {
        const file = Logic.expandPath(backend.appPath, name => Environment.value(name))
        return file !== "" && FileStore.exists(file) ? file : ""
    }
    // The project the backend reads: the chosen one, or all projects once the service says it no longer exists
    readonly property string activeProjectId: projectMissing ? "" : config.projectId

    // The tasks shown: the last refresh's, or the cache's until the first refresh
    property var tasks: []
    property double fetchedAt: 0
    // Ids of tasks ticked in a popup and waiting for the service, hidden from the list meanwhile
    property var hidden: ({})
    readonly property var visibleTasks: tasks.filter(task => hidden[task.id] !== true)
    property int openPopups: 0
    property int rateFailures: 0
    // Set by a rejected token; refreshing stops until a new token is saved, or the service changes
    property bool authFailed: false
    // The time, kept current each minute, so tasks move between sections as the day goes on
    property double now: Date.now()
    readonly property string since: fetchedAt > 0
        ? new Date(fetchedAt).toLocaleTimeString(Qt.locale(), Locale.ShortFormat) : ""
    readonly property string error: backend.errorKind === "rate" && rateFailures < HttpLogic.RATE_NOTICE ? ""
        : HttpLogic.message(backend.errorKind, backend.serviceName, since)
    readonly property string projectName: Logic.projectName(backend.projects, config.projectId)
    readonly property bool projectMissing: Logic.projectMissing(backend.projects, backend.projectsLoaded, config.projectId)

    // A deleted project drops the list to all projects, so fetch that list rather than waiting for the next timer tick.
    // The call is deferred because Qt does not order a property's listeners: the backends' projectId bindings
    // switch to "" in their own handlers, so the refresh runs once the backend has already moved to all projects.
    onProjectMissingChanged: {
        if (projectMissing && started)
            Qt.callLater(state.refresh)
    }

    readonly property Connections backendEvents: Connections {
        target: state.backend
        function onRefreshed() { state.takeTasks() }
        function onFailed(kind) { state.noteError(kind) }
    }

    readonly property Timer refreshTimer: Timer {
        interval: HttpLogic.waitMs(state.openPopups > 0 ? state.config.popupRefresh * 1000
            : state.config.backgroundInterval * 60000, state.rateFailures)
        repeat: true
        running: state.started && state.backend.configured && !state.authFailed
            && (state.openPopups > 0 || state.config.backgroundRefresh)
        onTriggered: state.refresh()
    }

    readonly property Timer clock: Timer {
        interval: 60000
        repeat: true
        running: true
        onTriggered: state.now = Date.now()
    }

    function refresh() {
        if (started && backend.configured && !authFailed)
            backend.refresh()
    }

    function takeTasks() {
        tasks = backend.tasks
        fetchedAt = Date.now()
        now = fetchedAt
        rateFailures = 0
        if (!FileStore.write(cacheFile, Logic.toCache(config.service, config.projectId, fetchedAt, tasks)))
            console.warn("Tasks: couldn't write the cache file")
    }

    function noteError(kind: string) {
        if (kind === "auth")
            authFailed = true
        else if (kind === "rate")
            rateFailures += 1
    }

    function loadCache() {
        const cached = Logic.fromCache(FileStore.read(cacheFile), config.service, config.projectId)
        tasks = cached !== null ? cached.tasks : []
        fetchedAt = cached !== null ? cached.fetchedAt : 0
    }

    // A widget's resolved settings. Every bar's widget calls this; a change of service, project, range or the undated
    // switch loads the matching cache and refreshes
    function configure(next: var) {
        if (started && JSON.stringify(next) === JSON.stringify(config))
            return
        const previous = config
        config = next
        const first = !started
        started = true
        // A token one service rejected says nothing about the other
        if (!first && previous.service !== next.service) {
            authFailed = false
            rateFailures = 0
        }
        if (first || previous.service !== next.service || previous.projectId !== next.projectId
            || previous.daysAhead !== next.daysAhead || previous.showUndated !== next.showUndated) {
            loadCache()
            if (!backend.projectsLoaded)
                backend.loadProjects(null)
            refresh()
        }
    }

    // Saves the token for the service in use, or forgets it when it's empty, and refreshes with it
    function saveToken(token: string): bool {
        const next = Logic.withToken(tokens, config.service, token)
        if (!FileStore.write(tokensFile, JSON.stringify(next, null, 2) + "\n")) {
            console.warn("Tasks: couldn't write the tokens file")
            return false
        }
        tokens = next
        authFailed = false
        rateFailures = 0
        if (backend.configured) {
            backend.loadProjects(null)
            refresh()
        }
        return true
    }

    function popupOpened() {
        openPopups += 1
        if (!backend.projectsLoaded)
            backend.loadProjects(null)
        if (Date.now() - fetchedAt > config.popupRefresh * 1000)
            refresh()
    }

    function popupClosed() {
        openPopups = Math.max(0, openPopups - 1)
    }

    function setHidden(id: string, value: bool) {
        const next = Object.assign({}, hidden)
        if (value)
            next[id] = true
        else
            delete next[id]
        hidden = next
    }

    // Hides the task at once. On success it leaves the list and a refresh follows, which brings a recurring task back
    // at its next date; on failure it shows again
    function complete(task: var, done: var) {
        setHidden(task.id, true)
        backend.complete(task, ok => {
            state.setHidden(task.id, false)
            if (ok)
                state.tasks = state.tasks.filter(item => item.id !== task.id)
            // A failed tick may be a task already completed elsewhere, so refresh then too
            state.refresh()
            done(ok)
        })
    }

    function create(title: string, done: var) {
        backend.create(title, activeProjectId, config.quickAddDue === "today", ok => {
            state.refresh()
            done(ok)
        })
    }

    // The desktop app when openIn says so and it's installed, otherwise the web app. The app is started from its
    // file; if the system can't open it, the web app opens instead
    function openService() {
        const web = backend.webUrl
        const url = config.openIn === "app" && appFile !== "" ? Logic.fileUrl(appFile) : web
        if (!Qt.openUrlExternally(url) && url !== web)
            Qt.openUrlExternally(web)
    }
}

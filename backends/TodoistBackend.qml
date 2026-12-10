pragma ComponentBehavior: Bound

import QtQuick
import "todoist-map.js" as Map

// Todoist through its API v1, with a personal token. Follows the backend contract in
// the design spec in the addon's repository. With a project, every task in it; without one, overdue and upcoming tasks
// from the filter, and the undated ones from the Inbox. Lists are read page by page
QtObject {
    id: backend

    property string token
    // The service's API address. "" is the service's own; a test points it at a fake server
    property string address: ""
    readonly property string base: address !== "" ? address : Map.BASE
    property string projectId
    property int daysAhead: 7
    property bool showUndated: true

    property var tasks: []
    // { id, name, inbox }, the Inbox marked
    property var projects: []
    property bool projectsLoaded: false
    property bool busy: false
    property string errorKind: ""
    readonly property bool configured: token !== ""
    readonly property string serviceName: "Todoist"
    readonly property string tokenName: "TODOIST_TOKEN"
    readonly property string tokenHelp: qsTr("In Todoist: Settings, Integrations, Developer, API token")
    readonly property string webUrl: Map.WEB_URL
    // The desktop app, with %NAME% variables; TasksState checks that it exists
    readonly property string appPath: Map.APP_PATH
    property int generation: 0

    signal refreshed()
    signal failed(string kind)

    readonly property HttpClient http: HttpClient {
        serviceName: backend.serviceName
    }

    // Reads every page of a list. pathFor(cursor) gives each page's path; done(items, kind) gets the items, or null
    // and the error kind. run is the refresh it belongs to, or -1 for one that belongs to none
    function fetchAll(pathFor: var, parse: var, run: int, done: var) {
        const items = []
        const next = (cursor, count) => {
            http.send("GET", base + pathFor(cursor), token, null, result => {
                if (run !== -1 && run !== backend.generation)
                    return
                if (!result.ok) {
                    done(null, result.kind)
                    return
                }
                const page = parse(result.data)
                for (const item of page.items)
                    items.push(item)
                if (page.cursor !== "" && count + 1 < Map.MAX_PAGES)
                    next(page.cursor, count + 1)
                else
                    done(items, "")
            })
        }
        next("", 0)
    }

    function loadProjects(then: var) {
        if (!configured)
            return
        fetchAll(cursor => Map.projectsPath(cursor), Map.parseProjectsPage, -1, (items, kind) => {
            if (items !== null) {
                backend.projects = items
                backend.projectsLoaded = true
            }
            if (typeof then === "function")
                then(items !== null, kind)
        })
    }

    function refresh() {
        if (!configured)
            return
        generation += 1
        const run = generation
        busy = true
        const fail = kind => {
            if (run !== backend.generation)
                return
            backend.busy = false
            backend.errorKind = kind
            backend.failed(kind)
        }
        const finish = list => {
            if (run !== backend.generation)
                return
            backend.busy = false
            backend.errorKind = ""
            backend.tasks = list
            backend.refreshed()
        }
        if (projectId !== "") {
            fetchAll(cursor => Map.projectTasksPath(projectId, cursor), Map.parseTasksPage, run,
                (items, kind) => items === null ? fail(kind)
                    : finish(Map.keepInRange(items, new Date(), backend.daysAhead, backend.showUndated)))
            return
        }
        fetchAll(cursor => Map.filterPath(daysAhead, cursor), Map.parseTasksPage, run, (dated, kind) => {
            if (dated === null) {
                fail(kind)
                return
            }
            const inRange = list => Map.keepInRange(list, new Date(), backend.daysAhead, backend.showUndated)
            if (!backend.showUndated) {
                finish(inRange(dated))
                return
            }
            const fromInbox = () => {
                if (run !== backend.generation)
                    return
                const inbox = Map.inboxId(backend.projects)
                if (inbox === "") {
                    finish(inRange(dated))
                    return
                }
                backend.fetchAll(cursor => Map.projectTasksPath(inbox, cursor), Map.parseTasksPage, run, (all, failed) => {
                    if (all === null)
                        fail(failed)
                    else
                        finish(inRange(dated).concat(all.filter(task => task.due === null)))
                })
            }
            if (backend.projectsLoaded)
                fromInbox()
            else
                backend.loadProjects((ok, failed) => ok ? fromInbox() : fail(failed))
        })
    }

    function complete(task: var, done: var) {
        if (!configured) {
            done(false)
            return
        }
        http.send("POST", base + Map.completePath(task), token, null, result => {
            if (!result.ok) {
                // Only a rejected token puts the bar in its problem state; the popup reports the other kinds itself
                if (result.kind === "auth")
                    backend.errorKind = "auth"
                backend.failed(result.kind)
            }
            done(result.ok)
        })
    }

    function create(title: string, project: string, dueToday: bool, done: var) {
        if (!configured) {
            done(false)
            return
        }
        http.send("POST", base + "/tasks", token, Map.createBody(title, project, dueToday), result => {
            if (!result.ok) {
                // Only a rejected token puts the bar in its problem state; the popup reports the other kinds itself
                if (result.kind === "auth")
                    backend.errorKind = "auth"
                backend.failed(result.kind)
            }
            done(result.ok)
        })
    }
}

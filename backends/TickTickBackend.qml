pragma ComponentBehavior: Bound

import QtQuick
import "ticktick-map.js" as Map

// TickTick through its Open API, with a personal token. Follows the backend contract in
// the design spec in the addon's repository: tasks due up to daysAhead days ahead from POST /task/filter, and the undated
// ones from the project's data, or the Inbox's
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
    property var projects: []
    property bool projectsLoaded: false
    property bool busy: false
    property string errorKind: ""
    readonly property bool configured: token !== ""
    readonly property string serviceName: "TickTick"
    readonly property string tokenName: "TICKTICK_TOKEN"
    readonly property string tokenHelp: qsTr("In the TickTick web app: your avatar, Settings, Account, API Token")
    readonly property string webUrl: Map.WEB_URL
    // The desktop app, with %NAME% variables; TasksState checks that it exists
    readonly property string appPath: Map.APP_PATH
    // Counts refreshes, so the replies of an older one are dropped
    property int generation: 0

    signal refreshed()
    signal failed(string kind)

    readonly property HttpClient http: HttpClient {
        serviceName: backend.serviceName
    }

    function refresh() {
        if (!configured)
            return
        generation += 1
        const run = generation
        const parts = { dated: null, undated: showUndated ? null : [], failed: false }
        busy = true
        const take = (result, key, parse) => {
            if (run !== backend.generation || parts.failed)
                return
            if (!result.ok) {
                parts.failed = true
                backend.busy = false
                backend.errorKind = result.kind
                backend.failed(result.kind)
                return
            }
            parts[key] = parse(result.data)
            if (parts.dated === null || parts.undated === null)
                return
            backend.busy = false
            backend.errorKind = ""
            backend.tasks = parts.dated.concat(parts.undated)
            backend.refreshed()
        }
        http.send("POST", base + "/task/filter", token, Map.filterBody(projectId, new Date(), daysAhead),
            result => take(result, "dated", Map.parseTasks))
        if (showUndated)
            http.send("GET", base + Map.undatedPath(projectId), token, null,
                result => take(result, "undated", Map.parseUndated))
    }

    function loadProjects(then: var) {
        if (!configured)
            return
        http.send("GET", base + "/project", token, null, result => {
            if (result.ok) {
                backend.projects = Map.parseProjects(result.data)
                backend.projectsLoaded = true
            }
            if (typeof then === "function")
                then(result.ok, result.kind)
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
        http.send("POST", base + "/task", token, Map.createBody(title, project, dueToday, new Date()), result => {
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

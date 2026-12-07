// Todoist's API v1, as the Tasks backend uses it: its replies as normalized tasks and projects, and the bodies and
// paths of its requests. Lists come in pages of { results, next_cursor }. Plain JavaScript, for QML and the tests.

var BASE = "https://api.todoist.com/api/v1"
var WEB_URL = "https://app.todoist.com/app/"
// The desktop app's usual per-user install. Not checked on a PC with Todoist; a missing app opens the web instead
var APP_PATH = "%LOCALAPPDATA%\\Programs\\todoist\\Todoist.exe"
// A list stops after this many pages, so a reply that always has a next cursor can't loop forever
var MAX_PAGES = 20

var DUE = /^(\d{4})-(\d{2})-(\d{2})(?:T(\d{2}):(\d{2})(?::(\d{2})(?:\.\d+)?)?(Z|[+-]\d{2}:?\d{2})?)?$/

// Todoist's due: "2026-12-06" for a whole day, "2026-12-06T09:30:00" for a time in the user's own time zone,
// "2026-12-06T17:00:00Z" for a fixed time. A datetime field, when present, wins over date
function parseDue(due) {
    if (due === null || typeof due !== "object")
        return null
    var text = typeof due.datetime === "string" && due.datetime !== "" ? due.datetime : due.date
    var m = typeof text === "string" ? DUE.exec(text) : null
    if (m === null)
        return null
    if (m[4] === undefined)
        return { date: new Date(+m[1], +m[2] - 1, +m[3]), allDay: true }
    if (m[7] === undefined)
        return { date: new Date(+m[1], +m[2] - 1, +m[3], +m[4], +m[5], +(m[6] ?? 0)), allDay: false }
    var date = new Date(text)
    return isNaN(date.getTime()) ? null : { date: date, allDay: false }
}

// One task, normalized, or null when it's done or deleted. Todoist's priority 4 is its highest ("p1")
function parseTask(raw) {
    if (raw === null || typeof raw !== "object" || raw.checked === true || raw.is_deleted === true || raw.id === undefined)
        return null
    var due = parseDue(raw.due)
    var priority = Number(raw.priority)
    return {
        id: String(raw.id),
        projectId: String(raw.project_id ?? ""),
        title: String(raw.content ?? ""),
        due: due === null ? null : due.date,
        allDay: due !== null && due.allDay,
        priority: priority >= 1 && priority <= 4 ? priority - 1 : 0,
        recurring: due !== null && raw.due.is_recurring === true,
    }
}

function page(body, parse) {
    var list = body !== null && typeof body === "object" && Array.isArray(body.results) ? body.results : []
    var cursor = body !== null && typeof body === "object" && typeof body.next_cursor === "string" ? body.next_cursor : ""
    return { items: list.map(parse).filter(function (item) { return item !== null }), cursor: cursor }
}

function parseTasksPage(body) {
    return page(body, parseTask)
}

function parseProject(raw) {
    if (raw === null || typeof raw !== "object" || raw.id === undefined || raw.is_deleted === true || raw.is_archived === true)
        return null
    return { id: String(raw.id), name: String(raw.name ?? ""), inbox: raw.inbox_project === true }
}

function parseProjectsPage(body) {
    return page(body, parseProject)
}

function inboxId(projects) {
    for (var i = 0; i < projects.length; i++) {
        if (projects[i].inbox === true)
            return projects[i].id
    }
    return ""
}

function withCursor(path, cursor) {
    return path + (cursor !== "" ? "&cursor=" + encodeURIComponent(cursor) : "")
}

// GET /tasks/filter: overdue tasks and those due through today plus daysAhead days. Todoist's "next N days" counts
// today as the first, so it asks for one more than daysAhead
function filterPath(daysAhead, cursor) {
    return withCursor("/tasks/filter?query=" + encodeURIComponent("overdue | next " + (daysAhead + 1) + " days") + "&limit=200", cursor)
}

function projectTasksPath(projectId, cursor) {
    return withCursor("/tasks?project_id=" + encodeURIComponent(projectId) + "&limit=200", cursor)
}

function projectsPath(cursor) {
    return withCursor("/projects?limit=200", cursor)
}

function completePath(task) {
    return "/tasks/" + encodeURIComponent(task.id) + "/close"
}

// POST /tasks: no project means the Inbox
function createBody(title, projectId, dueToday) {
    var body = { content: title }
    if (projectId !== "")
        body.project_id = projectId
    if (dueToday)
        body.due_string = "today"
    return body
}

// The tasks a refresh keeps: overdue ones and those due before the end of daysAhead days from now, and undated ones
// when showUndated is on
function keepInRange(tasks, now, daysAhead, showUndated) {
    var end = new Date(now.getFullYear(), now.getMonth(), now.getDate() + daysAhead + 1).getTime()
    return tasks.filter(function (task) { return task.due === null ? showUndated : task.due.getTime() < end })
}

if (typeof module !== "undefined")
    module.exports = {
        BASE, WEB_URL, APP_PATH, MAX_PAGES, parseDue, parseTask, parseTasksPage, parseProjectsPage, inboxId, filterPath,
        projectTasksPath, projectsPath, completePath, createBody, keepInRange,
    }

// TickTick's Open API, as the Tasks backend uses it: its replies as normalized tasks and projects, and the bodies and
// paths of its requests. Shapes checked against the live API on 2026-12-06. Plain JavaScript, for QML and the tests.

var BASE = "https://api.ticktick.com/open/v1"
var WEB_URL = "https://ticktick.com/webapp/"
// The desktop app, started directly: its ticktick:// link only reaches a running TickTick, which ignores it
var APP_PATH = "%ProgramFiles(x86)%\\TickTick\\TickTick.exe"

// TickTick's priorities 0, 1, 3, 5 as 0 to 3
var PRIORITY = { 0: 0, 1: 1, 3: 2, 5: 3 }

function startOfDay(date) {
    return new Date(date.getFullYear(), date.getMonth(), date.getDate())
}

// A TickTick date such as 2026-05-25T15:00:00.000+0000, or null. The offset gets a colon, a form every JavaScript
// engine reads
function parseDate(text) {
    if (typeof text !== "string" || text === "")
        return null
    var date = new Date(text.replace(/([+-]\d\d)(\d\d)$/, "$1:$2"))
    return isNaN(date.getTime()) ? null : date
}

function formatDate(date) {
    return date.toISOString().replace("Z", "+0000")
}

// One task, normalized, or null when it isn't open. An all-day task's due is midnight of its day, local time
function parseTask(raw) {
    if (raw === null || typeof raw !== "object" || raw.status !== 0 || typeof raw.id !== "string")
        return null
    // A timed task with a duration has an end in dueDate; its start is when it's due
    var due = parseDate(raw.isAllDay !== true && raw.startDate && raw.dueDate ? raw.startDate : raw.dueDate)
    var allDay = due !== null && raw.isAllDay === true
    return {
        id: raw.id,
        projectId: String(raw.projectId ?? ""),
        title: String(raw.title ?? ""),
        due: allDay ? startOfDay(due) : due,
        allDay: allDay,
        priority: PRIORITY[raw.priority] ?? 0,
        recurring: typeof raw.repeatFlag === "string" && raw.repeatFlag !== "",
    }
}

function parseTasks(list) {
    if (!Array.isArray(list))
        return []
    return list.map(parseTask).filter(function (task) { return task !== null })
}

// The open tasks with no date from GET /project/{id}/data
function parseUndated(projectData) {
    var list = projectData !== null && typeof projectData === "object" ? projectData.tasks : null
    return parseTasks(list).filter(function (task) { return task.due === null })
}

// GET /project: open projects in TickTick's order
function parseProjects(list) {
    if (!Array.isArray(list))
        return []
    return list
        .filter(function (p) { return p !== null && typeof p === "object" && typeof p.id === "string" && p.closed !== true })
        .sort(function (a, b) { return (a.sortOrder ?? 0) - (b.sortOrder ?? 0) })
        .map(function (p) { return { id: p.id, name: String(p.name ?? "") } })
}

// POST /task/filter: open tasks due before the end of the range, which includes every overdue one
function filterBody(projectId, now, daysAhead) {
    var end = new Date(now.getFullYear(), now.getMonth(), now.getDate() + daysAhead + 1)
    var body = { endDate: formatDate(end), status: [0] }
    if (projectId !== "")
        body.projectIds = [projectId]
    return body
}

// Where the undated tasks are: the project's data, or the Inbox's
function undatedPath(projectId) {
    return "/project/" + encodeURIComponent(projectId !== "" ? projectId : "inbox") + "/data"
}

function completePath(task) {
    return "/project/" + encodeURIComponent(task.projectId) + "/task/" + encodeURIComponent(task.id) + "/complete"
}

// POST /task: no project means the Inbox; due today is all day, from local midnight
function createBody(title, projectId, dueToday, now) {
    var body = { title: title }
    if (projectId !== "")
        body.projectId = projectId
    if (dueToday) {
        body.dueDate = formatDate(startOfDay(now))
        body.isAllDay = true
    }
    return body
}

if (typeof module !== "undefined")
    module.exports = {
        BASE, WEB_URL, APP_PATH, parseDate, formatDate, parseTask, parseTasks, parseUndated, parseProjects, filterBody,
        undatedPath, completePath, createBody,
    }

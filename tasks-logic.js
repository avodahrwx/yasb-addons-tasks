// The rules behind the Tasks widget: which section each task goes in, the badge, the settings that apply, the
// project choices and the cache. Plain JavaScript: QML imports it with `import "tasks-logic.js" as Logic`, and Node
// loads it for the tests.

// The widget's settings, with their defaults
var DEFAULTS = {
    service: "ticktick", projectId: "", daysAhead: 7, showUndated: true, quickAddDue: "none", openIn: "app",
    popupRefresh: 60, backgroundRefresh: true, backgroundInterval: 10, badgeStyle: "count", hideWhenEmpty: false,
}

var CHOICES = {
    service: ["ticktick", "todoist"], quickAddDue: ["none", "today"], openIn: ["app", "web"],
    badgeStyle: ["count", "dot"],
}

// Whole numbers, kept within these limits
var RANGES = { daysAhead: [1, 30], popupRefresh: [15, 600], backgroundInterval: [1, 120] }

var ORDER = ["overdue", "today", "upcoming", "undated"]

function startOfDay(date) {
    return new Date(date.getFullYear(), date.getMonth(), date.getDate())
}

function addDays(date, days) {
    return new Date(date.getFullYear(), date.getMonth(), date.getDate() + days)
}

// One setting: the value in from when it's valid, otherwise the one in fallback
function pick(key, from, fallback) {
    var value = from[key]
    if (CHOICES[key] !== undefined)
        return CHOICES[key].indexOf(value) >= 0 ? value : fallback[key]
    if (RANGES[key] !== undefined) {
        if (typeof value !== "number" || !isFinite(value))
            return fallback[key]
        return Math.min(RANGES[key][1], Math.max(RANGES[key][0], Math.round(value)))
    }
    if (typeof DEFAULTS[key] === "boolean")
        return typeof value === "boolean" ? value : fallback[key]
    return typeof value === "string" ? value : fallback[key]
}

function isObject(value) {
    return value !== null && typeof value === "object" && !Array.isArray(value)
}

// The settings that apply. Each comes from Prefs' section (user) when it's valid, otherwise from the widget's own
// settings (base), which are checked against the defaults first
function resolveSettings(user, base) {
    var section = isObject(user) ? user : {}
    var own = isObject(base) ? base : {}
    var safe = {}
    var result = {}
    for (var key in DEFAULTS) {
        safe[key] = pick(key, own, DEFAULTS)
        result[key] = pick(key, section, safe)
    }
    return result
}

// Where a task goes: "overdue", "today", "upcoming" (tomorrow to daysAhead days ahead), "undated", or "" when it's
// due later than that. A timed task is overdue once its time has passed; an all-day task once its day has
function sectionOf(task, now, daysAhead) {
    if (task.due === null)
        return "undated"
    var today = startOfDay(now).getTime()
    var due = task.due.getTime()
    if (task.allDay ? due < today : due < now.getTime())
        return "overdue"
    if (due < addDays(now, 1).getTime())
        return "today"
    return due < addDays(now, daysAhead + 1).getTime() ? "upcoming" : ""
}

// The tasks to list, in order, each with its section. Within a section: by day, all-day tasks before timed ones,
// then by time, then higher priority first. Undated tasks keep the service's order
function group(tasks, now, daysAhead, showUndated) {
    var rows = []
    for (var i = 0; i < tasks.length; i++) {
        var section = sectionOf(tasks[i], now, daysAhead)
        if (section === "" || (section === "undated" && !showUndated))
            continue
        rows.push({ task: tasks[i], section: section, index: i })
    }
    rows.sort(function (a, b) {
        var bySection = ORDER.indexOf(a.section) - ORDER.indexOf(b.section)
        if (bySection !== 0)
            return bySection
        if (a.section === "undated")
            return a.index - b.index
        var byDay = startOfDay(a.task.due).getTime() - startOfDay(b.task.due).getTime()
        if (byDay !== 0)
            return byDay
        if (a.task.allDay !== b.task.allDay)
            return a.task.allDay ? -1 : 1
        var byTime = a.task.due.getTime() - b.task.due.getTime()
        if (byTime !== 0)
            return byTime
        if (a.task.priority !== b.task.priority)
            return b.task.priority - a.task.priority
        return a.index - b.index
    })
    return rows.map(function (row) { return { task: row.task, section: row.section } })
}

// The bar's badge: how many tasks are overdue or due today, and whether any is overdue
function badge(tasks, now) {
    var count = 0
    var overdue = false
    for (var i = 0; i < tasks.length; i++) {
        var section = sectionOf(tasks[i], now, 0)
        if (section === "overdue")
            overdue = true
        if (section === "overdue" || section === "today")
            count += 1
    }
    return { count: count, overdue: overdue }
}

// The task the tooltip names: the first overdue or due today, or null
function nextDue(tasks, now) {
    var rows = group(tasks, now, 0, false)
    return rows.length > 0 ? rows[0].task : null
}

// What the row shows of the due date: "time" for a timed task due today, "date" for any other dated task except an
// all-day task due today, "none" for that one and for undated tasks
function dueKind(task, section, now) {
    if (task.due === null || (task.allDay && section === "today"))
        return "none"
    if (!task.allDay && startOfDay(task.due).getTime() === startOfDay(now).getTime())
        return "time"
    return "date"
}

// The project entry's choices: all projects, then the service's, then the saved project when it's no longer there
function projectChoices(projects, allLabel, current, missingLabel) {
    var choices = [{ value: "", label: allLabel }]
    var found = current === ""
    for (var i = 0; i < projects.length; i++) {
        choices.push({ value: projects[i].id, label: projects[i].name })
        if (projects[i].id === current)
            found = true
    }
    if (!found)
        choices.push({ value: current, label: missingLabel })
    return choices
}

function projectName(projects, id) {
    for (var i = 0; i < projects.length; i++) {
        if (projects[i].id === id)
            return projects[i].name
    }
    return ""
}

// True when a project is chosen, the service's projects have loaded, and it isn't among them
function projectMissing(projects, loaded, id) {
    return id !== "" && loaded && !projects.some(function (p) { return p.id === id })
}

// The cache file's text: the service, project, fetch time and tasks, with only the task fields
function toCache(service, projectId, fetchedAt, tasks) {
    return JSON.stringify({
        version: 1, service: service, projectId: projectId, fetchedAt: fetchedAt,
        tasks: tasks.map(function (t) {
            return {
                id: String(t.id), projectId: String(t.projectId), title: String(t.title),
                due: t.due === null ? null : t.due.toISOString(), allDay: t.allDay === true,
                priority: Number(t.priority) || 0, recurring: t.recurring === true,
            }
        }),
    })
}

// The cached tasks for this service and project, or null when the file is missing, unreadable or for another
function fromCache(text, service, projectId) {
    var data
    try {
        data = JSON.parse(text)
    } catch (error) {
        return null
    }
    if (!isObject(data) || data.version !== 1 || data.service !== service || data.projectId !== projectId
        || !Array.isArray(data.tasks) || typeof data.fetchedAt !== "number")
        return null
    return {
        fetchedAt: data.fetchedAt,
        tasks: data.tasks.filter(function (t) { return isObject(t) && typeof t.id === "string" }).map(function (t) {
            var due = typeof t.due === "string" ? new Date(t.due) : null
            return {
                id: t.id, projectId: t.projectId, title: t.title, due: due !== null && !isNaN(due.getTime()) ? due : null,
                allDay: t.allDay, priority: t.priority, recurring: t.recurring,
            }
        }),
    }
}

// A path with %NAME% variables made absolute, using lookup(name) for each; "" when a variable is unset
function expandPath(path, lookup) {
    var missing = false
    var out = path.replace(/%([^%]+)%/g, function (match, name) {
        var value = lookup(name)
        if (!value) missing = true
        return value || ""
    })
    return missing ? "" : out
}

// A Windows path as a file URL, for Qt.openUrlExternally
function fileUrl(path) {
    return "file:///" + path.replace(/\\/g, "/")
}

// Your API tokens, from tokens.json in the data folder: { ticktick, todoist }, "" for a service without one. A broken
// file reads as no tokens, so the popup asks again
function parseTokens(text) {
    var result = { ticktick: "", todoist: "" }
    try {
        var parsed = JSON.parse(text)
        if (isObject(parsed)) {
            for (var service in result) {
                if (typeof parsed[service] === "string")
                    result[service] = parsed[service].trim()
            }
        }
    } catch (error) {
    }
    return result
}

// The tokens with one service's token set, or removed when it's empty, as a new object
function withToken(tokens, service, token) {
    var result = parseTokens(JSON.stringify(isObject(tokens) ? tokens : {}))
    if (result[service] !== undefined)
        result[service] = typeof token === "string" ? token.trim() : ""
    return result
}

if (typeof module !== "undefined")
    module.exports = {
        DEFAULTS, startOfDay, addDays, resolveSettings, sectionOf, group, badge, nextDue, dueKind, projectChoices,
        projectName, projectMissing, toCache, fromCache, expandPath, fileUrl, parseTokens, withToken,
    }

process.env.TZ = "America/New_York"
const test = require("node:test")
const assert = require("node:assert/strict")
const path = require("node:path")

const logic = require(path.join(__dirname, "..", "tasks-logic.js"))

// Sunday 6 December 2026, 2 PM
const now = new Date(2026, 11, 6, 14, 0)

function task(overrides) {
    return { id: "t", projectId: "p", title: "Task", due: null, allDay: false, priority: 0, recurring: false, ...overrides }
}
const at = (day, hour, minute = 0) => new Date(2026, 11, day, hour, minute)
const onDay = day => new Date(2026, 11, day)

test("sections: overdue, today, upcoming, undated, and beyond the range", () => {
    assert.equal(logic.sectionOf(task({ due: at(6, 9) }), now, 7), "overdue")
    assert.equal(logic.sectionOf(task({ due: at(6, 18) }), now, 7), "today")
    assert.equal(logic.sectionOf(task({ due: onDay(6), allDay: true }), now, 7), "today")
    assert.equal(logic.sectionOf(task({ due: onDay(5), allDay: true }), now, 7), "overdue")
    assert.equal(logic.sectionOf(task({ due: at(7, 8) }), now, 7), "upcoming")
    assert.equal(logic.sectionOf(task({ due: at(13, 23) }), now, 7), "upcoming")
    assert.equal(logic.sectionOf(task({ due: onDay(14), allDay: true }), now, 7), "")
    assert.equal(logic.sectionOf(task({ due: null }), now, 7), "undated")
})

test("group: section order, all-day before timed, priority, undated in the service's order", () => {
    const tasks = [
        task({ id: "u1" }),
        task({ id: "up", due: at(8, 10) }),
        task({ id: "today-timed", due: at(6, 18) }),
        task({ id: "today-allday", due: onDay(6), allDay: true }),
        task({ id: "u2" }),
        task({ id: "late", due: at(5, 9) }),
        task({ id: "today-high", due: at(6, 18), priority: 3 }),
        task({ id: "far", due: at(20, 9) }),
    ]
    const rows = logic.group(tasks, now, 7, true)
    assert.deepEqual(rows.map(row => row.task.id),
        ["late", "today-allday", "today-high", "today-timed", "up", "u1", "u2"])
    assert.deepEqual(rows.map(row => row.section),
        ["overdue", "today", "today", "today", "upcoming", "undated", "undated"])
    assert.deepEqual(logic.group(tasks, now, 7, false).map(row => row.task.id),
        ["late", "today-allday", "today-high", "today-timed", "up"])
})

test("badge counts overdue and today, not upcoming or undated", () => {
    const tasks = [task({ due: at(5, 9) }), task({ due: at(6, 18) }), task({ due: at(9, 9) }), task({})]
    assert.deepEqual(logic.badge(tasks, now), { count: 2, overdue: true })
    assert.deepEqual(logic.badge([task({ due: at(6, 18) })], now), { count: 1, overdue: false })
    assert.deepEqual(logic.badge([], now), { count: 0, overdue: false })
})

test("next task due: overdue first, nothing when only upcoming", () => {
    assert.equal(logic.nextDue([task({ id: "a", due: at(6, 18) }), task({ id: "b", due: at(4, 9) })], now).id, "b")
    assert.equal(logic.nextDue([task({ due: at(9, 9) }), task({})], now), null)
})

test("due kind: a time today, a date otherwise, nothing for all-day today or undated", () => {
    assert.equal(logic.dueKind(task({ due: onDay(6), allDay: true }), "today", now), "none")
    assert.equal(logic.dueKind(task({ due: at(6, 18) }), "today", now), "time")
    assert.equal(logic.dueKind(task({ due: at(6, 9) }), "overdue", now), "time")
    assert.equal(logic.dueKind(task({ due: at(4, 9) }), "overdue", now), "date")
    assert.equal(logic.dueKind(task({ due: onDay(4), allDay: true }), "overdue", now), "date")
    assert.equal(logic.dueKind(task({ due: at(9, 9) }), "upcoming", now), "date")
    assert.equal(logic.dueKind(task({}), "undated", now), "none")
})

test("settings: a valid Prefs value wins, anything else falls back to the widget's own", () => {
    const base = { ...logic.DEFAULTS, service: "todoist", daysAhead: 3 }
    assert.deepEqual(logic.resolveSettings({}, base), base)
    assert.equal(logic.resolveSettings({ service: "ticktick" }, base).service, "ticktick")
    assert.equal(logic.resolveSettings({ service: "things" }, base).service, "todoist")
    assert.equal(logic.resolveSettings({ daysAhead: "9" }, base).daysAhead, 3)
    assert.equal(logic.resolveSettings({ daysAhead: 99 }, base).daysAhead, 30)
    assert.equal(logic.resolveSettings({ daysAhead: 4.6 }, base).daysAhead, 5)
    assert.equal(logic.resolveSettings({ showUndated: "no" }, base).showUndated, true)
    assert.equal(logic.resolveSettings({ projectId: 12 }, base).projectId, "")
    assert.deepEqual(logic.resolveSettings(null, base), base)
    assert.deepEqual(logic.resolveSettings([], base), base)
    assert.deepEqual(Object.keys(logic.resolveSettings({ extra: 1 }, base)).sort(), Object.keys(logic.DEFAULTS).sort())
})

test("settings: an invalid widget setting falls back to the default", () => {
    const base = { ...logic.DEFAULTS, badgeStyle: "stars", backgroundInterval: 0 }
    const resolved = logic.resolveSettings({}, base)
    assert.equal(resolved.badgeStyle, "count")
    assert.equal(resolved.backgroundInterval, 1)
})

test("project choices: All projects first, a saved project that's gone kept with a label", () => {
    const projects = [{ id: "p1", name: "Work" }, { id: "p2", name: "Home" }]
    assert.deepEqual(logic.projectChoices(projects, "All projects", "", "Not found"), [
        { value: "", label: "All projects" }, { value: "p1", label: "Work" }, { value: "p2", label: "Home" }])
    assert.deepEqual(logic.projectChoices(projects, "All projects", "gone", "Not found").at(-1),
        { value: "gone", label: "Not found" })
    assert.equal(logic.projectName(projects, "p2"), "Home")
    assert.equal(logic.projectName(projects, ""), "")
    assert.equal(logic.projectMissing(projects, true, "gone"), true)
    assert.equal(logic.projectMissing(projects, false, "gone"), false)
    assert.equal(logic.projectMissing(projects, true, ""), false)
})

test("cache: a round trip, and nothing from another service or project", () => {
    const tasks = [task({ id: "a", due: at(6, 18), priority: 2 }), task({ id: "b", recurring: true })]
    const text = logic.toCache("ticktick", "p1", 1000, tasks)
    const back = logic.fromCache(text, "ticktick", "p1")
    assert.equal(back.fetchedAt, 1000)
    assert.deepEqual(back.tasks, tasks)
    assert.equal(logic.fromCache(text, "todoist", "p1"), null)
    assert.equal(logic.fromCache(text, "ticktick", ""), null)
    assert.equal(logic.fromCache("", "ticktick", "p1"), null)
    assert.equal(logic.fromCache("{not json", "ticktick", "p1"), null)
})

test("cache: entries that aren't tasks are skipped, and a bad due date becomes null", () => {
    const good = { id: "a", projectId: "p1", title: "T", due: "not a date", allDay: false, priority: 0, recurring: false }
    const text = JSON.stringify({ version: 1, service: "ticktick", projectId: "", fetchedAt: 1,
        tasks: [null, 5, "x", { title: "no id" }, { id: 7 }, good] })
    const back = logic.fromCache(text, "ticktick", "")
    assert.deepEqual(back.tasks.map(t => t.id), ["a"])
    assert.equal(back.tasks[0].due, null)
})

test("days across the November 2026 clock change are whole days", () => {
    const before = new Date(2026, 9, 31, 20, 0)
    const next = logic.addDays(before, 1)
    assert.deepEqual([next.getMonth(), next.getDate(), next.getHours()], [10, 1, 0])
    const later = logic.addDays(before, 2)
    assert.deepEqual([later.getMonth(), later.getDate(), later.getHours()], [10, 2, 0])
    const now = new Date(2026, 10, 1, 9, 0)
    assert.equal(logic.sectionOf(task({ due: new Date(2026, 10, 1, 23, 30) }), now, 7), "today")
    assert.equal(logic.sectionOf(task({ due: new Date(2026, 10, 2, 0, 30) }), now, 7), "upcoming")
    assert.equal(logic.sectionOf(task({ due: new Date(2026, 10, 8, 23, 30) }), now, 7), "upcoming")
    assert.equal(logic.sectionOf(task({ due: new Date(2026, 10, 9, 0, 30) }), now, 7), "")
})

test("cache: only task fields are written, so a token on a task object never reaches the file", () => {
    const text = logic.toCache("ticktick", "", 1, [{ ...task({ id: "a" }), token: "secret-token-value" }])
    assert.ok(!text.includes("secret-token-value"))
})

test("expandPath fills %NAME% variables, and gives up when one is unset", () => {
    const env = { LOCALAPPDATA: "C:\\Users\\me\\AppData\\Local", "ProgramFiles(x86)": "C:\\Program Files (x86)" }
    const lookup = name => env[name]
    assert.equal(logic.expandPath("%ProgramFiles(x86)%\\TickTick\\TickTick.exe", lookup),
        "C:\\Program Files (x86)\\TickTick\\TickTick.exe")
    assert.equal(logic.expandPath("%LOCALAPPDATA%\\Programs\\todoist\\Todoist.exe", lookup),
        "C:\\Users\\me\\AppData\\Local\\Programs\\todoist\\Todoist.exe")
    assert.equal(logic.expandPath("%NOPE%\\app.exe", lookup), "")
})

test("fileUrl turns a Windows path into a file URL", () => {
    assert.equal(logic.fileUrl("C:\\Program Files (x86)\\TickTick\\TickTick.exe"),
        "file:///C:/Program Files (x86)/TickTick/TickTick.exe")
})

test("parseTokens reads tokens.json, and a broken file as no tokens", () => {
    assert.deepEqual(logic.parseTokens('{"ticktick": " abc ", "todoist": 5, "other": "x"}'), { ticktick: "abc", todoist: "" })
    assert.deepEqual(logic.parseTokens("{ broken"), { ticktick: "", todoist: "" })
    assert.deepEqual(logic.parseTokens(""), { ticktick: "", todoist: "" })
})

test("withToken sets or clears one service's token without changing the old object", () => {
    const before = { ticktick: "abc", todoist: "" }
    assert.deepEqual(logic.withToken(before, "todoist", " xyz "), { ticktick: "abc", todoist: "xyz" })
    assert.deepEqual(logic.withToken(before, "ticktick", ""), { ticktick: "", todoist: "" })
    assert.deepEqual(logic.withToken(before, "other", "x"), before)
    assert.deepEqual(before, { ticktick: "abc", todoist: "" })
})

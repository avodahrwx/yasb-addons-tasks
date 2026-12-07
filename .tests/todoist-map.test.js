process.env.TZ = "America/New_York"
const test = require("node:test")
const assert = require("node:assert/strict")
const fs = require("node:fs")
const path = require("node:path")

const map = require(path.join(__dirname, "..", "backends", "todoist-map.js"))
const fixture = name => JSON.parse(fs.readFileSync(path.join(__dirname, "fixtures", name), "utf8"))

test("due dates: a whole day, a local time, a fixed time, and datetime when it's given", () => {
    assert.deepEqual(map.parseDue({ date: "2026-12-05" }), { date: new Date(2026, 11, 5), allDay: true })
    assert.deepEqual(map.parseDue({ date: "2026-12-06T09:30:00" }), { date: new Date(2026, 11, 6, 9, 30), allDay: false })
    assert.equal(map.parseDue({ date: "2026-12-08T17:00:00Z" }).date.toISOString(), "2026-12-08T17:00:00.000Z")
    assert.equal(map.parseDue({ date: "2026-12-08", datetime: "2026-12-08T17:00:00Z" }).allDay, false)
    assert.equal(map.parseDue({ date: "2026-12-06T09:30:00.123456" }).date.getTime(), new Date(2026, 11, 6, 9, 30).getTime())
    assert.equal(map.parseDue({ datetime: "2026-12-08T17:00:00.000Z" }).date.toISOString(), "2026-12-08T17:00:00.000Z")
    assert.equal(map.parseDue(null), null)
    assert.equal(map.parseDue({ date: "next week" }), null)
})

test("task pages: open tasks normalized, the cursor kept, closed tasks dropped", () => {
    const first = map.parseTasksPage(fixture("todoist-tasks-page1.json"))
    assert.equal(first.cursor, "c2")
    assert.deepEqual(first.items.map(t => t.id), ["6X1", "6X2"])
    assert.equal(first.items[0].priority, 3)
    assert.equal(first.items[0].allDay, true)
    assert.equal(first.items[0].projectId, "in1")
    assert.equal(first.items[0].title, "Renew passport")
    assert.equal(first.items[1].recurring, true)
    const second = map.parseTasksPage(fixture("todoist-tasks-page2.json"))
    assert.equal(second.cursor, "")
    assert.deepEqual(second.items.map(t => t.id), ["6X3", "6X4"])
    assert.equal(second.items[1].due, null)
    assert.deepEqual(map.parseTasksPage({}), { items: [], cursor: "" })
})

test("priorities 1 to 4 become 0 to 3", () => {
    const base = { id: "x", project_id: "p", content: "T", checked: false, due: null }
    assert.deepEqual([1, 2, 3, 4, 9].map(priority => map.parseTask({ ...base, priority }).priority), [0, 1, 2, 3, 0])
})

test("projects: the Inbox is marked and found", () => {
    const page = map.parseProjectsPage(fixture("todoist-projects.json"))
    assert.deepEqual(page.items, [{ id: "in1", name: "Inbox", inbox: true }, { id: "pw", name: "Work", inbox: false }])
    assert.equal(map.inboxId(page.items), "in1")
    assert.equal(map.inboxId([]), "")
})

test("requests", () => {
    assert.equal(map.filterPath(7, ""), "/tasks/filter?query=overdue%20%7C%20next%208%20days&limit=200")
    assert.equal(map.filterPath(3, "c 2"), "/tasks/filter?query=overdue%20%7C%20next%204%20days&limit=200&cursor=c%202")
    assert.equal(map.projectTasksPath("pw", ""), "/tasks?project_id=pw&limit=200")
    assert.equal(map.projectsPath("c2"), "/projects?limit=200&cursor=c2")
    assert.equal(map.completePath({ id: "6X1" }), "/tasks/6X1/close")
    assert.deepEqual(map.createBody("Jot", "", false), { content: "Jot" })
    assert.deepEqual(map.createBody("Jot", "pw", true), { content: "Jot", project_id: "pw", due_string: "today" })
})

test("filterPath asks for one day more than daysAhead, since Todoist counts today as the first", () => {
    assert.ok(decodeURIComponent(map.filterPath(1, "")).includes("next 2 days"))
    const now = new Date(2026, 11, 6, 14, 0)
    const lastDay = { id: "last", due: new Date(2026, 11, 13, 9) }
    const beyond = { id: "beyond", due: new Date(2026, 11, 14, 9) }
    assert.deepEqual(map.keepInRange([lastDay, beyond], now, 7, true).map(t => t.id), ["last"])
})

test("keepInRange: overdue and in-range kept, later dropped, undated per setting", () => {
    const now = new Date(2026, 11, 6, 14, 0)
    const tasks = [
        { id: "overdue", due: new Date(2026, 11, 1, 9) },
        { id: "edge", due: new Date(2026, 11, 9, 23, 0) },
        { id: "later", due: new Date(2026, 11, 10) },
        { id: "undated", due: null },
    ]
    assert.deepEqual(map.keepInRange(tasks, now, 3, true).map(t => t.id), ["overdue", "edge", "undated"])
    assert.deepEqual(map.keepInRange(tasks, now, 3, false).map(t => t.id), ["overdue", "edge"])
})

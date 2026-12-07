process.env.TZ = "America/New_York"
const test = require("node:test")
const assert = require("node:assert/strict")
const fs = require("node:fs")
const path = require("node:path")

const map = require(path.join(__dirname, "..", "backends", "ticktick-map.js"))
const fixture = name => JSON.parse(fs.readFileSync(path.join(__dirname, "fixtures", name), "utf8"))
const now = new Date(2026, 11, 6, 14, 0)

test("dates: TickTick's offset form is read, and written back the same way", () => {
    assert.equal(map.parseDate("2026-05-25T15:00:00.000+0000").toISOString(), "2026-05-25T15:00:00.000Z")
    assert.equal(map.parseDate(""), null)
    assert.equal(map.parseDate(undefined), null)
    assert.equal(map.parseDate("soon"), null)
    assert.equal(map.formatDate(new Date(Date.UTC(2026, 11, 6, 5))), "2026-12-06T05:00:00.000+0000")
})

test("filter reply: open tasks normalized, the completed one dropped", () => {
    const tasks = map.parseTasks(fixture("ticktick-filter.json"))
    assert.deepEqual(tasks.map(t => t.id), ["a1", "a2", "a3"])
    const [plants, rent, plumber] = tasks
    assert.equal(plants.recurring, true)
    assert.equal(plants.allDay, false)
    assert.equal(plants.due.toISOString(), "2026-05-25T15:00:00.000Z")
    assert.equal(rent.allDay, true)
    assert.equal(rent.due.getTime(), new Date(2026, 11, 6).getTime())
    assert.equal(rent.priority, 3)
    assert.equal(plumber.priority, 2)
    assert.equal(plumber.projectId, "p1")
    assert.equal(plumber.title, "Call the plumber")
    assert.equal(map.parseTasks(null).length, 0)
})

test("priorities 0, 1, 3, 5 become 0, 1, 2, 3", () => {
    const base = { id: "x", projectId: "p", title: "T", status: 0 }
    assert.deepEqual([0, 1, 3, 5, 7].map(priority => map.parseTask({ ...base, priority }).priority), [0, 1, 2, 3, 0])
})

test("project data: only the tasks with no date", () => {
    const undated = map.parseUndated(fixture("ticktick-inbox-data.json"))
    assert.deepEqual(undated.map(t => t.id), ["b1", "b2"])
    assert.equal(undated[0].due, null)
    assert.equal(undated[0].allDay, false)
    assert.deepEqual(map.parseUndated({}), [])
})

test("projects: in TickTick's order, closed ones left out", () => {
    assert.deepEqual(map.parseProjects(fixture("ticktick-projects.json")),
        [{ id: "p1", name: "Work" }, { id: "p2", name: "Home" }])
})

test("requests", () => {
    assert.deepEqual(map.filterBody("", now, 7), { endDate: "2026-12-14T05:00:00.000+0000", status: [0] })
    assert.deepEqual(map.filterBody("p1", now, 1).projectIds, ["p1"])
    assert.equal(map.undatedPath(""), "/project/inbox/data")
    assert.equal(map.undatedPath("p 1"), "/project/p%201/data")
    assert.equal(map.completePath({ id: "a1", projectId: "p1" }), "/project/p1/task/a1/complete")
    assert.deepEqual(map.createBody("Jot", "", false, now), { title: "Jot" })
    assert.deepEqual(map.createBody("Jot", "p1", true, now),
        { title: "Jot", projectId: "p1", dueDate: "2026-12-06T05:00:00.000+0000", isAllDay: true })
})

test("a timed task with a duration is due at its start, not its end", () => {
    const raw = { id: "t", status: 0, title: "Call", isAllDay: false,
        startDate: "2026-12-07T14:00:00.000+0000", dueDate: "2026-12-07T15:00:00.000+0000" }
    assert.equal(map.parseTask(raw).due.toISOString(), "2026-12-07T14:00:00.000Z")
    assert.equal(map.parseTask({ ...raw, startDate: undefined }).due.toISOString(), "2026-12-07T15:00:00.000Z")
    const allDay = map.parseTask({ ...raw, isAllDay: true, startDate: "2026-12-06T05:00:00.000+0000",
        dueDate: "2026-12-07T05:00:00.000+0000" })
    assert.equal(allDay.due.getTime(), new Date(2026, 11, 7).getTime())
})

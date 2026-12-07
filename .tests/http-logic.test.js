process.env.TZ = "America/New_York"
const test = require("node:test")
const assert = require("node:assert/strict")
const path = require("node:path")

const http = require(path.join(__dirname, "..", "backends", "http-logic.js"))

test("classify: each status becomes ok or an error kind", () => {
    assert.deepEqual(http.classify(200, '{"a":1}'), { ok: true, kind: "", status: 200, data: { a: 1 } })
    assert.deepEqual(http.classify(204, ""), { ok: true, kind: "", status: 204, data: null })
    assert.equal(http.classify(0, "").kind, "offline")
    assert.equal(http.classify(401, "").kind, "auth")
    assert.equal(http.classify(403, "").kind, "auth")
    assert.equal(http.classify(429, "").kind, "rate")
    assert.equal(http.classify(500, "oops").kind, "http")
    assert.equal(http.classify(404, "").kind, "http")
    assert.equal(http.classify(200, "<html>").kind, "bad")
    assert.equal(http.classify(200, "<html>").ok, false)
})

test("messages for the user", () => {
    assert.equal(http.message("", "TickTick", ""), "")
    assert.equal(http.message("auth", "TickTick", ""), "TickTick rejected the token")
    assert.equal(http.message("offline", "TickTick", "10:42"), "Can't reach TickTick, showing tasks from 10:42")
    assert.equal(http.message("offline", "Todoist", ""), "Can't reach Todoist")
    assert.equal(http.message("rate", "Todoist", ""), "Todoist asked to slow down, trying again later")
    assert.equal(http.message("bad", "TickTick", ""), "TickTick sent something unexpected")
    assert.equal(http.message("http", "TickTick", ""), "TickTick answered with an error")
})

test("the wait doubles for each 429 in a row, up to 30 minutes", () => {
    assert.equal(http.waitMs(60000, 0), 60000)
    assert.equal(http.waitMs(60000, 1), 120000)
    assert.equal(http.waitMs(60000, 3), 480000)
    assert.equal(http.waitMs(60000, 10), 30 * 60000)
    assert.equal(http.waitMs(120 * 60000, 2), 120 * 60000)
})

test("log lines name the path and status, never the host, query or a token", () => {
    assert.equal(http.logLine("TickTick", "POST", "https://api.ticktick.com/open/v1/task/filter", 500),
        "Tasks: TickTick POST /open/v1/task/filter failed with 500")
    assert.equal(http.logLine("Todoist", "GET", "https://api.todoist.com/api/v1/tasks/filter?query=overdue&token=secret", 0),
        "Tasks: Todoist GET /api/v1/tasks/filter failed with no answer")
    assert.ok(!http.logLine("Todoist", "GET", "https://x/y?token=secret", 401).includes("secret"))
})

// How the backends read a reply, what the user is told about a failure, how long to wait after a 429, and what goes
// in YASB's log. Plain JavaScript, for QML and the tests.

// How many 429s in a row before the popup says anything
var RATE_NOTICE = 3
var MAX_WAIT = 30 * 60000

// A finished request as { ok, kind, status, data }. kind is "" when it worked, otherwise: offline (no answer, or the
// timeout), auth (401, 403), rate (429), http (any other status outside 2xx), bad (2xx with text that isn't JSON)
function classify(status, text) {
    if (status === 0)
        return { ok: false, kind: "offline", status: 0, data: null }
    if (status === 401 || status === 403)
        return { ok: false, kind: "auth", status: status, data: null }
    if (status === 429)
        return { ok: false, kind: "rate", status: status, data: null }
    if (status < 200 || status >= 300)
        return { ok: false, kind: "http", status: status, data: null }
    if (typeof text !== "string" || text === "")
        return { ok: true, kind: "", status: status, data: null }
    try {
        return { ok: true, kind: "", status: status, data: JSON.parse(text) }
    } catch (error) {
        return { ok: false, kind: "bad", status: status, data: null }
    }
}

// The popup's line for an error kind. since is the time of the tasks still shown, such as "10:42", or ""
function message(kind, serviceName, since) {
    switch (kind) {
    case "":
        return ""
    case "auth":
        return serviceName + " rejected the token"
    case "offline":
        return since !== "" ? "Can't reach " + serviceName + ", showing tasks from " + since : "Can't reach " + serviceName
    case "rate":
        return serviceName + " asked to slow down, trying again later"
    case "bad":
        return serviceName + " sent something unexpected"
    default:
        return serviceName + " answered with an error"
    }
}

// Milliseconds before the next refresh: the usual wait, doubled for each 429 in a row, at most 30 minutes, though
// never less than the usual wait
function waitMs(baseMs, rateFailures) {
    if (rateFailures <= 0)
        return baseMs
    return Math.max(baseMs, Math.min(MAX_WAIT, baseMs * Math.pow(2, rateFailures)))
}

// A line for YASB's log about a failed request: service, method, path and status. The host and the query string
// are dropped, and nothing here ever sees the token or a task's title
function logLine(serviceName, method, url, status) {
    var path = String(url).replace(/^[a-z]+:\/\/[^/]+/i, "").split("?")[0]
    return "Tasks: " + serviceName + " " + method + " " + path + " failed with " + (status === 0 ? "no answer" : status)
}

if (typeof module !== "undefined")
    module.exports = { RATE_NOTICE, classify, message, waitMs, logLine }

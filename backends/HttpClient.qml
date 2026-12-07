pragma ComponentBehavior: Bound

import QtQuick
import "http-logic.js" as HttpLogic

// Sends the backends' requests with the token, and gives up on any that take longer than timeout, since Qt's
// XMLHttpRequest has no timeout of its own. Every reply comes back once, as http-logic.js's { ok, kind, status, data }.
// A failure is logged by service, method, path and status only
QtObject {
    id: client

    property string serviceName
    property int timeout: 15000
    // Requests still waiting: { request, started, settled }. Always reassigned, so the watchdog's binding sees it
    property var waiting: []

    readonly property Timer watchdog: Timer {
        interval: 1000
        repeat: true
        running: client.waiting.length > 0
        onTriggered: client.expire()
    }

    function settle(entry: var, result: var, method: string, url: string, done: var) {
        if (entry.settled)
            return
        entry.settled = true
        waiting = waiting.filter(item => item !== entry)
        if (!result.ok)
            console.warn(HttpLogic.logLine(serviceName, method, url, result.status))
        done(result)
    }

    function send(method: string, url: string, token: string, body: var, done: var) {
        const request = new XMLHttpRequest()
        const entry = { request: request, started: Date.now(), settled: false, method: method, url: url, done: done }
        waiting = waiting.concat([entry])
        request.onreadystatechange = () => {
            if (request.readyState === XMLHttpRequest.DONE)
                client.settle(entry, HttpLogic.classify(request.status, request.responseText), method, url, done)
        }
        request.open(method, url)
        request.setRequestHeader("Authorization", "Bearer " + token)
        if (body !== null && body !== undefined) {
            request.setRequestHeader("Content-Type", "application/json")
            request.send(JSON.stringify(body))
        } else {
            request.send()
        }
    }

    // Settles every request older than timeout as offline, then aborts it; its own late reply is ignored
    function expire() {
        const now = Date.now()
        for (const entry of waiting.slice()) {
            if (now - entry.started >= timeout) {
                settle(entry, HttpLogic.classify(0, ""), entry.method, entry.url, entry.done)
                entry.request.abort()
            }
        }
    }
}

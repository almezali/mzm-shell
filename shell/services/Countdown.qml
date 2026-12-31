pragma Singleton

import QtQuick
import Quickshell

// A simple timer shown in the island. Start it from the command palette:  timer 10m  tea
Singleton {
    id: root

    property bool running: false
    property int total: 0
    property int remaining: 0
    property string label: ""

    function start(seconds, text) {
        total = seconds; remaining = seconds; label = text || ""; running = seconds > 0
    }
    function cancel() { running = false; remaining = 0 }
    function format(s) {
        const m = Math.floor(s / 60), sec = s % 60
        return m >= 60 ? Math.floor(m / 60) + ":" + pad2(m % 60) + ":" + pad2(sec) : m + ":" + pad2(sec)
    }
    function pad2(n) { return n < 10 ? "0" + n : String(n) }

    // "90", "5m", "1h30m", "2h" → seconds
    function parse(text) {
        const m = String(text).trim().match(/^(?:(\d+)h)?\s*(?:(\d+)m)?\s*(?:(\d+)s?)?$/i)
        if (!m || (!m[1] && !m[2] && !m[3])) return 0
        return (parseInt(m[1] || 0) * 3600) + (parseInt(m[2] || 0) * 60) + parseInt(m[3] || 0)
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.running
        onTriggered: {
            root.remaining--
            if (root.remaining <= 0) {
                root.running = false
                Quickshell.execDetached(["notify-send", "-u", "critical", "Timer finished", root.label !== "" ? root.label : "Time is up"])
                Hooks.fire("timer-finished", root.label)
            }
        }
    }
}

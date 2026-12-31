pragma Singleton

import QtQuick
import Quickshell

// Reads and edits ~/.config/niri/config.kdl through the backend (validated, backed up).
Singleton {
    id: root

    property var values: ({})
    property string path: ""
    property string error: ""
    property string notice: ""
    property bool loaded: false

    function get(key, fallback) {
        const v = values[key]
        return v === undefined || v === null ? fallback : v
    }
    function reload() {
        Backend.call(["niri-config", "get"], res => {
            if (res && res.ok) { values = res.values; path = res.path; nonxray = res.nonxray === true; error = ""; loaded = true }
            else { loaded = false; error = res && res.error ? String(res.error) : "cannot read the niri config" }
        })
    }
    property var queue: []
    property bool busy: false
    property bool nonxray: false

    // writes are queued and run one at a time: two processes editing the same file would lose changes
    function set(key, value) { queue.push([key, String(value)]); pump() }
    function setMany(obj) { for (const k of Object.keys(obj)) queue.push([k, String(obj[k])]); pump() }
    function pump() {
        if (busy || queue.length === 0) return
        busy = true
        notice = ""
        const job = queue.shift()
        Backend.call(["niri-config", "set", job[0], job[1]], res => {
            if (res && res.ok === false) { error = String(res.error); Backend.actionFailed(error); queue = [] }
            else { error = ""; notice = "Saved — niri applies it instantly" }
            busy = false
            if (queue.length > 0) pump(); else reload()
        })
    }
    // "see-through" = panels blur the windows behind them (non-xray blur)
    function setSeeThrough(on) {
        Backend.call(["niri-config", "xray", on ? "off" : "on"], res => {
            if (res && res.ok === false) { error = String(res.error); Backend.actionFailed(error) } else notice = "Saved — niri applies it instantly"
            reload()
        })
    }
    function validate() {
        Backend.call(["niri-config", "validate"], res => {
            if (res && res.ok) { error = ""; notice = "Config is valid" } else error = String(res && res.error ? res.error : "invalid")
        })
    }
    function restore() {
        Backend.call(["niri-config", "restore"], res => {
            if (res && res.ok) { error = ""; notice = "Previous version restored" } else error = String(res && res.error ? res.error : "nothing to restore")
            reload()
        })
    }

    Connections { target: Backend; function onBinaryChanged() { root.reload() } }
    Component.onCompleted: reload()
}

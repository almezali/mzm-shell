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
            if (res && res.ok) { values = res.values; path = res.path; error = ""; loaded = true }
            else { loaded = false; error = res && res.error ? String(res.error) : "cannot read the niri config" }
        })
    }
    function set(key, value) {
        notice = ""
        Backend.call(["niri-config", "set", key, String(value)], res => {
            if (res && res.ok === false) { error = String(res.error); Backend.actionFailed(error) }
            else { error = ""; notice = "Saved — niri applies it instantly" }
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

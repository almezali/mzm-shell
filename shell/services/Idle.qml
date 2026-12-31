pragma Singleton

import QtQuick
import Quickshell

// Idle actions: lock, screen off, suspend. Created defensively — if this Quickshell has no
// IdleMonitor the rest of the shell is unaffected. "Caffeine" (UI.caffeine) pauses everything.
Singleton {
    id: root

    property bool available: true
    property var monitors: []

    function clear() { for (const m of monitors) m.destroy(); monitors = [] }

    function make(minutes, action) {
        if (minutes <= 0) return
        try {
            const m = Qt.createQmlObject('import Quickshell.Wayland; IdleMonitor { respectInhibitors: true; timeout: ' + (minutes * 60) + ' }', root, "Idle" + action)
            m.isIdleChanged.connect(() => root.fire(action, m.isIdle))
            monitors = monitors.concat([m])
        } catch (e) {
            available = false
            console.warn("mzm-shell: idle detection unavailable (" + e + ")")
        }
    }
    function fire(action, idle) {
        if (UI.caffeine) return
        if (action === "lock" && idle) Quickshell.execDetached(["sh", "-c", Settings.lockCommand])
        else if (action === "screen" && idle) Backend.act(["niri-action", "power-off-monitors"])
        else if (action === "screen" && !idle) Backend.act(["niri-action", "power-on-monitors"])
        else if (action === "suspend" && idle) Backend.power("suspend")
    }
    function rebuild() {
        clear()
        make(Settings.idleLockMin, "lock")
        make(Settings.idleScreenOffMin, "screen")
        make(Settings.idleSuspendMin, "suspend")
    }
    function start() { rebuild() }

    Timer { id: debounce; interval: 800; onTriggered: root.rebuild() }
    Connections {
        target: Settings
        function onIdleLockMinChanged() { debounce.restart() }
        function onIdleScreenOffMinChanged() { debounce.restart() }
        function onIdleSuspendMinChanged() { debounce.restart() }
    }
}

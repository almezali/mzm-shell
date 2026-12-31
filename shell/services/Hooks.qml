pragma Singleton

import QtQuick
import Quickshell

// Event hooks: run your own command when something happens.
// Events: wallpaper-changed · theme-changed · scene-changed · timer-finished · recording-stopped · battery-low
Singleton {
    id: root

    readonly property var events: ["wallpaper-changed", "theme-changed", "scene-changed", "timer-finished", "recording-stopped", "battery-low"]

    function table() { try { return JSON.parse(Settings.hooksJson || "{}") } catch (e) { return {} } }
    function commandFor(event) { return table()[event] || "" }
    function setCommand(event, cmd) { const t = table(); if (cmd.trim() === "") delete t[event]; else t[event] = cmd; Settings.hooksJson = JSON.stringify(t) }

    function fire(event, arg) {
        const cmd = commandFor(event)
        if (cmd === "") return
        Quickshell.execDetached(["sh", "-c", "export MZM_EVENT=\"$1\" MZM_ARG=\"$2\"; eval \"$3\"", "sh", event, String(arg || ""), cmd])
    }

    Connections { target: Settings; function onWallpaperChanged() { root.fire("wallpaper-changed", Settings.wallpaper) } function onDarkModeChanged() { root.fire("theme-changed", Settings.darkMode ? "dark" : "light") } }
    property bool lowFired: false
    Connections {
        target: Backend
        function onBatteryChanged() {
            if (Backend.battery >= 0 && Backend.battery <= 15 && !Backend.charging) { if (!root.lowFired) { root.lowFired = true; root.fire("battery-low", Backend.battery) } }
            else if (Backend.battery > 20 || Backend.charging) root.lowFired = false
        }
    }
}

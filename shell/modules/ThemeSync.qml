pragma Singleton

import QtQuick
import Quickshell
import qs.common
import qs.services

// Pushes the accent colour to the rest of the system: Niri's focus ring and GTK / terminal colour files.
Singleton {
    id: root

    function hex(c) { return "#" + [c.r, c.g, c.b].map(v => Math.round(v * 255).toString(16).padStart(2, "0")).join("") }
    function start() { }

    Timer {
        id: debounce
        interval: 900
        onTriggered: {
            const colour = root.hex(Theme.accent)
            if (Settings.syncNiriAccent) { NiriConfig.set("focus-ring-active", colour); NiriConfig.set("border-active", colour) }
            if (Settings.exportThemes) Backend.act(["theme-export", colour, Theme.dark ? "dark" : "light"])
        }
    }
    Connections { target: Theme; function onAccentChanged() { debounce.restart() } function onDarkChanged() { if (Settings.exportThemes) debounce.restart() } }
    Connections { target: Settings; function onSyncNiriAccentChanged() { if (Settings.syncNiriAccent) debounce.restart() } function onExportThemesChanged() { if (Settings.exportThemes) debounce.restart() } }
}

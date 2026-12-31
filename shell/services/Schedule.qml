pragma Singleton

import QtQuick
import Quickshell

// Time-based automation: dark/light theme and Do-Not-Disturb.
Singleton {
    id: root

    property int lastTheme: -1      // 1 dark, 0 light — only act on changes so manual toggles are respected
    property int lastDnd: -1

    function inRange(hour, from, to) { return from === to ? false : (from < to ? hour >= from && hour < to : hour >= from || hour < to) }

    function tick() {
        const h = new Date().getHours()
        if (Settings.autoTheme !== "off") {
            const from = Settings.autoTheme === "sunset" ? 18 : Settings.darkFromHour
            const to = Settings.autoTheme === "sunset" ? 6 : Settings.lightFromHour
            const dark = inRange(h, from, to) ? 1 : 0
            if (dark !== lastTheme) { lastTheme = dark; Settings.darkMode = dark === 1 }
        } else lastTheme = -1
        if (Settings.dndSchedule) {
            const on = inRange(h, Settings.dndFromHour, Settings.dndToHour) ? 1 : 0
            if (on !== lastDnd) { lastDnd = on; UI.dnd = on === 1 }
        } else lastDnd = -1
    }
    function start() { tick() }

    Timer { interval: 30000; running: true; repeat: true; onTriggered: root.tick() }
    Connections { target: Settings; function onAutoThemeChanged() { root.lastTheme = -1; root.tick() } function onDndScheduleChanged() { root.lastDnd = -1; root.tick() } }
}

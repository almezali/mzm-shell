pragma Singleton

import QtQuick
import Quickshell

Singleton {
    readonly property date date: clock.date
    function time() {
        const base = Settings.clock24h ? "HH:mm" : "h:mm"
        return Qt.formatDateTime(clock.date, base + (Settings.clockSeconds ? ":ss" : "") + (Settings.clock24h ? "" : " AP"))
    }
    function day() { return Qt.formatDateTime(clock.date, "ddd d MMM") }
    function longDay() { return Qt.formatDateTime(clock.date, "dddd, d MMMM yyyy") }

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }
}

pragma Singleton

import QtQuick
import Quickshell

Singleton {
    readonly property date date: clock.date
    function time() { return Qt.formatDateTime(clock.date, "HH:mm") }
    function day() { return Qt.formatDateTime(clock.date, "ddd d MMM") }
    function longDay() { return Qt.formatDateTime(clock.date, "dddd, d MMMM yyyy") }

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }
}

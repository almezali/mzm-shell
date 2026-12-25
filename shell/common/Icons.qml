pragma Singleton

import QtQuick
import Quickshell

// Maps live state → freedesktop symbolic icon names (+ text fallbacks).
Singleton {
    function wifi(wifi) {
        if (!wifi || wifi.radio === "disabled") return "network-wireless-offline-symbolic"
        const c = wifi.connected
        if (!c) return "network-wireless-offline-symbolic"
        const s = c.signal || 0
        return "network-wireless-signal-" + (s >= 75 ? "excellent" : s >= 50 ? "good" : s >= 25 ? "ok" : "weak") + "-symbolic"
    }
    function volume(v, muted) {
        if (muted || v <= 0) return "audio-volume-muted-symbolic"
        return "audio-volume-" + (v < 34 ? "low" : v < 67 ? "medium" : "high") + "-symbolic"
    }
    function battery(p, charging) {
        if (p < 0) return "battery-missing-symbolic"
        const level = Math.max(0, Math.min(100, Math.round(p / 10) * 10))
        return "battery-level-" + level + (charging ? "-charging" : "") + "-symbolic"
    }
    function batteryColor(p, charging) {
        if (charging) return Theme.success
        return p >= 0 && p <= 15 ? Theme.danger : Theme.text
    }
}

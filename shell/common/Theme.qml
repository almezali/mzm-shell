pragma Singleton

import QtQuick
import Quickshell
import qs.services

// Design tokens. Everything visual reads from here so dark/light and the
// accent colour switch instantly and consistently.
Singleton {
    readonly property bool dark: Settings.darkMode

    // where the bar lives: bottom | top | left | right
    readonly property string edge: ["bottom", "top", "left", "right"].indexOf(Settings.barPosition) >= 0 ? Settings.barPosition : "bottom"
    readonly property bool vertical: edge === "left" || edge === "right"
    readonly property int barThickness: Math.max(56, Settings.dockIconSize + 26)
    readonly property int barZone: barThickness + 12
    readonly property color accent: Settings.accentMode === "wallpaper" && AccentPalette.ready ? AccentPalette.accent
        : (Settings.accentMode === "custom" ? Settings.accentCustom : Settings.accentColor)
    readonly property color onAccent: dark ? "#06121A" : "#FFFFFF"

    readonly property color text: dark ? "#F4F6FA" : "#12161D"
    readonly property color textDim: dark ? "#B4BBC8" : "#4A5362"
    readonly property color textFaint: dark ? "#7D8696" : "#7A8493"

    // real blur is only active when the blur-capable window type is installed AND enabled
    readonly property bool glass: BlurSupport.supported && Settings.blur
    readonly property real barAlpha: Settings.barOpacity
    readonly property color bar: mixTint(dark ? Qt.rgba(0.07, 0.082, 0.125, barAlpha) : Qt.rgba(0.957, 0.965, 0.98, barAlpha))

    function mixTint(base) {
        const t = Settings.glassTint
        return Qt.rgba(base.r * (1 - t) + accent.r * t, base.g * (1 - t) + accent.g * t, base.b * (1 - t) + accent.b * t, base.a)
    }
    function surfaceAlpha(kind) {
        switch (kind) {
        case "launcher": return Settings.opacityLauncher
        case "settings": return Settings.opacitySettings
        case "toasts": return Settings.opacityToasts
        case "osd": return Settings.opacityOsd
        case "bar": return Settings.barOpacity
        default: return Settings.opacityPanels
        }
    }
    // colour of a panel surface; transparency is controlled per kind in Settings › Glass
    function surfaceColor(kind) {
        const a = surfaceAlpha(kind)
        return mixTint(dark ? Qt.rgba(0.082, 0.094, 0.129, a) : Qt.rgba(0.969, 0.976, 0.988, a))
    }
    function blurOn(kind) {
        if (!glass) return false
        switch (kind) {
        case "bar": return Settings.blurBar
        case "launcher": return Settings.blurLauncher
        case "settings": return Settings.blurSettings
        case "osd": return Settings.blurOsd
        default: return Settings.blurPanels
        }
    }
    readonly property color flyout: surfaceColor("panels")
    readonly property color card: dark ? "#14FFFFFF" : "#0C000000"
    readonly property color cardHover: dark ? "#22FFFFFF" : "#16000000"
    readonly property color hover: dark ? "#24FFFFFF" : "#16000000"
    readonly property color stroke: dark ? "#2AFFFFFF" : "#22000000"
    readonly property color divider: dark ? "#1CFFFFFF" : "#1A000000"
    readonly property color sheen: dark ? "#14FFFFFF" : "#66FFFFFF"
    readonly property color shadow: dark ? "#A0000000" : "#50000000"

    readonly property color danger: "#FF6B6B"
    readonly property color success: "#4ADE80"
    readonly property color warning: "#FFC857"

    readonly property int radiusLarge: 18
    readonly property int radius: 14
    readonly property int radiusSmall: 9

    function dur(ms) { return Settings.reduceMotion ? 0 : ms }
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
    function pad2(n) { return n < 10 ? "0" + n : String(n) }

    function formatBytes(n) {
        const u = ["B", "KB", "MB", "GB", "TB"]
        let i = 0
        while (n >= 1024 && i < u.length - 1) { n /= 1024; i++ }
        return (i === 0 ? Math.round(n) : n.toFixed(n < 10 ? 1 : 0)) + " " + u[i]
    }
    function formatRate(n) { return formatBytes(n) + "/s" }
    function formatUptime(sec) {
        const d = Math.floor(sec / 86400), h = Math.floor(sec % 86400 / 3600), m = Math.floor(sec % 3600 / 60)
        return d > 0 ? d + "d " + h + "h" : (h > 0 ? h + "h " + m + "m" : m + "m")
    }
}

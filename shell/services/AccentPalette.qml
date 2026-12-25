pragma Singleton

import QtQuick
import Quickshell

// Picks an accent colour from the current wallpaper (Quickshell's ColorQuantizer).
// The quantizer is created defensively so a missing type can never break the theme.
Singleton {
    id: root

    property color accent: "#60CDFF"
    property bool ready: false
    property var quantizer: null

    function pick(colors) {
        let best = null, bestScore = -1
        for (let i = 0; i < colors.length; i++) {
            const c = colors[i]
            const s = c.hsvSaturation, v = c.hsvValue
            if (v < 0.25) continue
            const score = s * (1 - Math.abs(v - 0.8)) + 0.0001
            if (score > bestScore) { bestScore = score; best = c }
        }
        if (best === null) return null
        // make it vivid enough to be an accent
        return Qt.hsva(best.hsvHue < 0 ? 0 : best.hsvHue, Math.max(best.hsvSaturation, 0.5), Math.max(best.hsvValue, 0.82), 1)
    }
    function update() {
        if (!quantizer) return
        const picked = quantizer.colors && quantizer.colors.length > 0 ? pick(quantizer.colors) : null
        if (picked) { accent = picked; ready = true } else ready = false
    }
    function refresh() {
        if (!quantizer) return
        quantizer.source = Settings.wallpaper !== "" ? "file://" + Settings.wallpaper : ""
        if (Settings.wallpaper === "") ready = false
    }

    Connections { target: Settings; function onWallpaperChanged() { root.refresh() } }
    Component.onCompleted: {
        try {
            quantizer = Qt.createQmlObject('import Quickshell; ColorQuantizer { depth: 4; rescaleSize: 96 }', root, "PaletteQuantizer")
            quantizer.colorsChanged.connect(root.update)
            refresh()
        } catch (e) {
            console.warn("mzm-shell: wallpaper colours unavailable (" + e + ")")
        }
    }
}

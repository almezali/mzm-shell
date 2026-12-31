pragma Singleton

import QtQuick
import Quickshell

// One-click looks. Each preset is just a bundle of settings.
Singleton {
    id: root

    readonly property var presets: [
        { id: "frosted", name: "Frosted glass", note: "Translucent panels with blur",
          set: { darkMode: true, accentMode: "preset", accentName: "sky", blur: true, barOpacity: 0.55, opacityPanels: 0.55, opacityLauncher: 0.6, opacitySettings: 0.68,
                 opacityToasts: 0.6, opacityOsd: 0.6, glassTint: 0.12, spotlight: true, magnify: true } },
        { id: "aurora", name: "Aurora", note: "Accent follows the wallpaper",
          set: { darkMode: true, accentMode: "wallpaper", blur: true, barOpacity: 0.62, opacityPanels: 0.62, opacityLauncher: 0.66, opacitySettings: 0.74,
                 opacityToasts: 0.66, opacityOsd: 0.66, glassTint: 0.16, spotlight: true, animatedWallpaper: true } },
        { id: "neon", name: "Neon night", note: "Vivid pink, deep glass",
          set: { darkMode: true, accentMode: "preset", accentName: "rose", blur: true, barOpacity: 0.7, opacityPanels: 0.7, opacityLauncher: 0.74, opacitySettings: 0.8,
                 opacityToasts: 0.74, opacityOsd: 0.74, glassTint: 0.24, spotlight: true } },
        { id: "paper", name: "Paper", note: "Bright and calm",
          set: { darkMode: false, accentMode: "preset", accentName: "amber", blur: true, barOpacity: 0.78, opacityPanels: 0.82, opacityLauncher: 0.86, opacitySettings: 0.9,
                 opacityToasts: 0.86, opacityOsd: 0.86, glassTint: 0.05, spotlight: false } },
        { id: "lite", name: "Lightweight", note: "Fastest: no blur, no animation",
          set: { darkMode: true, blur: false, barOpacity: 1.0, opacityPanels: 1.0, opacityLauncher: 1.0, opacitySettings: 1.0, opacityToasts: 1.0, opacityOsd: 1.0,
                 glassTint: 0.0, spotlight: false, magnify: false, animatedWallpaper: false, reduceMotion: true } },
        { id: "solid", name: "Solid minimal", note: "No transparency, no effects",
          set: { darkMode: true, accentMode: "preset", accentName: "emerald", blur: false, barOpacity: 1.0, opacityPanels: 1.0, opacityLauncher: 1.0, opacitySettings: 1.0,
                 opacityToasts: 1.0, opacityOsd: 1.0, glassTint: 0.0, spotlight: false, magnify: false, animatedWallpaper: false } }
    ]

    readonly property var allowed: ["darkMode", "accentMode", "accentName", "accentCustom", "blur", "barOpacity", "opacityPanels", "opacityLauncher",
        "opacitySettings", "opacityToasts", "opacityOsd", "glassTint", "spotlight", "magnify", "animatedWallpaper", "dockIconSize", "showWorkspaces",
        "showSearch", "showMedia", "showClipboard", "clock24h", "reduceMotion", "blurBar", "blurPanels", "blurLauncher", "blurSettings", "blurOsd"]
    function applyObject(obj) {
        for (const k of Object.keys(obj)) if (allowed.indexOf(k) >= 0) Settings[k] = obj[k]
    }
    function applyPack(path) {
        Backend.call(["pack-read", path], r => { if (r && r.ok === false) Backend.actionFailed(String(r.error)); else applyObject(r) })
    }
    function apply(preset) {
        for (const key of Object.keys(preset.set)) Settings[key] = preset.set[key]
    }
}

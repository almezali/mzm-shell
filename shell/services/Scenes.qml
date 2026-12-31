pragma Singleton

import QtQuick
import Quickshell

// Automatic modes. A scene switches on by itself (an app starts, you unplug, the evening comes)
// or by hand, changes a few settings, and puts everything back when it ends.
Singleton {
    id: root

    // priority order: first match wins
    readonly property var defs: [
        { id: "presentation", name: "Presentation", note: "Never sleeps, no notifications, no night light",
          manual: true, effects: { dnd: true, caffeine: true, nightLight: false } },
        { id: "gaming", name: "Gaming", note: "Starts when a game window appears: max performance, no blur or animation, no interruptions",
          appsDefault: "steam_app_,gamescope,lutris,heroic,minecraft,retroarch,yuzu,ryujinx,wine",
          effects: { dnd: true, powerProfile: "performance", settings: { blur: false, reduceMotion: true, animatedWallpaper: false, spotlight: false } } },
        { id: "focus", name: "Focus", note: "Do not disturb and a quieter bar",
          manual: true, effects: { dnd: true, settings: { showMedia: false } } },
        { id: "night", name: "Night", note: "Warm colours and dark theme in the evening",
          timed: true, fromDefault: 22, toDefault: 6, effects: { nightLight: true, settings: { darkMode: true } } },
        { id: "battery", name: "On battery", note: "Power saver, calmer wallpaper — restored when you plug in",
          effects: { powerProfile: "power-saver", settings: { animatedWallpaper: false, spotlight: false } } }
    ]

    property string current: ""           // active scene id
    property var manual: ({})              // manually switched on
    property var saved: ({})               // values to put back

    function config() { try { return JSON.parse(Settings.scenesJson || "{}") } catch (e) { return {} } }
    function setConfig(id, key, value) { const c = config(); c[id] = c[id] || {}; c[id][key] = value; Settings.scenesJson = JSON.stringify(c); evaluate() }
    function option(id, key, fallback) { const c = config()[id]; return c && c[key] !== undefined ? c[key] : fallback }
    function enabled(id) { return option(id, "enabled", id === "gaming" || id === "battery") }
    function byId(id) { for (const d of defs) if (d.id === id) return d; return null }

    function toggleManual(id) { const m = Object.assign({}, manual); if (m[id]) delete m[id]; else m[id] = true; manual = m; evaluate() }

    function matches(d) {
        if (manual[d.id]) return true
        if (!enabled(d.id)) return false
        if (d.appsDefault !== undefined) {
            const apps = String(option(d.id, "apps", d.appsDefault)).toLowerCase().split(",").map(x => x.trim()).filter(x => x !== "")
            return Backend.windows.some(w => { const a = String(w.app_id || "").toLowerCase(); return apps.some(p => a.indexOf(p) >= 0) })
        }
        if (d.timed) {
            const h = new Date().getHours(), f = option(d.id, "from", d.fromDefault), t = option(d.id, "to", d.toDefault)
            return f === t ? false : (f < t ? h >= f && h < t : h >= f || h < t)
        }
        if (d.id === "battery") return Backend.battery >= 0 && !Backend.charging && Backend.battery <= option("battery", "below", 100)
        return false
    }

    function restore() {
        const s = saved
        if (s.settings) for (const k of Object.keys(s.settings)) Settings[k] = s.settings[k]
        if (s.dnd !== undefined) UI.dnd = s.dnd
        if (s.caffeine !== undefined) UI.caffeine = s.caffeine
        if (s.nightLight !== undefined && Backend.nightLight !== s.nightLight) Backend.toggleNightLight()
        if (s.powerProfile) Backend.setPowerProfile(s.powerProfile)
        saved = ({})
        Settings.sceneSavedJson = ""
    }
    function apply(d) {
        const e = d.effects, s = ({ settings: {} })
        if (e.settings) for (const k of Object.keys(e.settings)) { s.settings[k] = Settings[k]; Settings[k] = e.settings[k] }
        if (e.dnd !== undefined) { s.dnd = UI.dnd; UI.dnd = e.dnd }
        if (e.caffeine !== undefined) { s.caffeine = UI.caffeine; UI.caffeine = e.caffeine }
        if (e.nightLight !== undefined && Backend.nightLight !== e.nightLight) { s.nightLight = Backend.nightLight; Backend.toggleNightLight() }
        if (e.powerProfile && Backend.powerProfile !== "") { s.powerProfile = Backend.powerProfile; Backend.setPowerProfile(e.powerProfile) }
        saved = s
        Settings.sceneSavedJson = JSON.stringify(s)     // survives a crash or restart
    }

    function evaluate() {
        let next = ""
        for (const d of defs) if (matches(d)) { next = d.id; break }
        if (next === current) return
        if (current !== "") restore()
        current = next
        if (next !== "") apply(byId(next))
        Hooks.fire("scene-changed", next)
    }

    Component.onCompleted: {
        // left-over state from a previous run that did not end cleanly
        if (Settings.sceneSavedJson !== "") { try { saved = JSON.parse(Settings.sceneSavedJson); restore() } catch (e) { Settings.sceneSavedJson = "" } }
    }
    Timer { interval: 20000; running: true; repeat: true; onTriggered: root.evaluate() }
    Connections { target: Backend; function onWindowsChanged() { root.evaluate() } function onChargingChanged() { root.evaluate() } function onBatteryChanged() { root.evaluate() } }
}

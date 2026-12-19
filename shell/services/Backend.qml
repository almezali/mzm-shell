pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Bridge to mzm-shell-backend. One long-lived `watch` process streams JSON
// snapshots; every action runs as its own short-lived process, so nothing is
// ever dropped and slow tools never block the UI.
Singleton {
    id: root

    readonly property string binary: Quickshell.env("MZM_BACKEND") || (Quickshell.env("HOME") + "/.local/bin/mzm-shell-backend")

    // connection state
    property bool ready: false
    property bool missing: false
    signal actionFailed(string message)

    // telemetry
    property int volume: -1
    property bool muted: false
    property int brightness: -1
    property int battery: -1
    property bool charging: false
    property var stats: ({ cpu: 0, memPercent: 0, memUsed: 0, memTotal: 0, diskPercent: 0, diskUsed: 0, diskTotal: 0, temp: null, netDown: 0, netUp: 0, load1: 0, uptime: 0 })
    property var cpuHistory: []
    property var netHistory: []

    // connectivity / system
    property var wifi: ({ radio: "unknown", connected: null, networks: [] })
    property var bluetooth: ({ available: false, powered: null, connected: [] })
    property bool airplane: false
    property bool nightLight: false
    property string powerProfile: ""
    property var diagnostics: ({ capabilities: {}, wayland: false, niri: false })

    // niri
    property bool niriAvailable: false
    property var workspaces: []
    property var windows: []
    property string focusedOutput: ""

    // ── helpers ────────────────────────────────────────────────────────
    function same(a, b) { return JSON.stringify(a) === JSON.stringify(b) }
    function setIfChanged(name, value) { if (!same(root[name], value)) root[name] = value }
    function push(list, value, max) {
        const next = list.concat([value])
        return next.length > max ? next.slice(next.length - max) : next
    }

    function apply(d) {
        if (!d) return
        if (Date.now() - lastVolumeSet > 1500 && d.volume !== null && d.volume !== undefined) volume = d.volume
        muted = d.muted === true
        if (Date.now() - lastBrightnessSet > 1500 && d.brightness !== null && d.brightness !== undefined) brightness = d.brightness
        battery = d.battery === null || d.battery === undefined ? -1 : d.battery
        charging = d.charging === true
        niriAvailable = d.niriAvailable === true
        airplane = d.airplane === true
        nightLight = d.nightLight === true
        powerProfile = d.powerProfile || ""
        setIfChanged("wifi", d.wifi || root.wifi)
        setIfChanged("bluetooth", d.bluetooth || root.bluetooth)
        setIfChanged("diagnostics", d.diagnostics || root.diagnostics)
        setIfChanged("workspaces", Array.isArray(d.workspaces) ? d.workspaces : [])
        setIfChanged("windows", Array.isArray(d.windows) ? d.windows : [])
        for (const w of root.workspaces) if (w.is_focused === true && w.output) focusedOutput = w.output
        if (d.stats) {
            stats = d.stats
            cpuHistory = push(cpuHistory, d.stats.cpu || 0, 40)
            netHistory = push(netHistory, (d.stats.netDown || 0) + (d.stats.netUp || 0), 40)
        }
        ready = true
        missing = false
    }

    // ── actions ────────────────────────────────────────────────────────
    function act(args, refresh) {
        const p = oneShot.createObject(root, { command: [binary].concat(args.map(String)), wantRefresh: refresh === true })
        p.running = true
    }
    function refresh() { if (watcher.running) watcher.write("refresh\n") }

    property double lastVolumeSet: 0
    property double lastBrightnessSet: 0

    function setVolume(v) {
        lastVolumeSet = Date.now()
        volume = Math.max(0, Math.min(100, Math.round(v)))
        pendingVolume.restart()
    }
    function setBrightness(v) {
        lastBrightnessSet = Date.now()
        brightness = Math.max(1, Math.min(100, Math.round(v)))
        pendingBrightness.restart()
    }
    function stepVolume(delta) { act(["volume-step", delta]); settle.restart() }
    function stepBrightness(delta) { act(["brightness-step", delta]); settle.restart() }
    function toggleMute() { muted = !muted; act(["toggle-mute"], true) }
    function toggleWifi() { act(["wifi-toggle"], true) }
    function connectWifi(ssid) { act(["wifi-connect", ssid], true) }
    function toggleBluetooth() { act(["bluetooth-toggle"], true) }
    function toggleAirplane() { act(["airplane-toggle"], true) }
    function toggleNightLight() { nightLight = !nightLight; act(["night-light", "toggle"], true) }
    function setPowerProfile(name) { powerProfile = name; act(["power-profile", name], true) }
    function power(action) { act(["power", action]) }
    function focusWindow(id) { act(["focus-window", id]); settle.restart() }
    function closeWindow(id) { act(["close-window", id]); settle.restart() }
    function focusWorkspace(index) { act(["niri-action", "focus-workspace", index]); settle.restart() }
    function launch(entry) { if (entry) entry.execute() }
    function run(command) { Quickshell.execDetached(["sh", "-c", command]) }

    // ── internals ──────────────────────────────────────────────────────
    Timer { id: pendingVolume; interval: 60; onTriggered: root.act(["set-volume", root.volume]) }
    Timer { id: pendingBrightness; interval: 60; onTriggered: root.act(["set-brightness", root.brightness]) }
    Timer { id: settle; interval: 250; onTriggered: root.refresh() }

    Component {
        id: oneShot
        Process {
            id: proc
            property bool wantRefresh: false
            stdout: StdioCollector {
                onStreamFinished: {
                    try {
                        const r = JSON.parse(text)
                        if (r.ok === false && r.error) root.actionFailed(String(r.error))
                    } catch (e) { }
                }
            }
            onExited: (code, status) => {
                if (code !== 0 && code !== 2) root.actionFailed("backend exited with code " + code)
                if (wantRefresh) settle.restart()
                destroy()
            }
        }
    }

    property int failures: 0
    Process {
        id: watcher
        command: [root.binary, "watch", "1000"]
        running: true
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                try { root.apply(JSON.parse(line)); root.failures = 0 } catch (e) { }
            }
        }
        onExited: (code, status) => {
            root.failures++
            if (root.failures >= 3) root.missing = true
            restart.interval = Math.min(15000, 1000 * root.failures)
            restart.start()
        }
    }
    Timer { id: restart; onTriggered: watcher.running = true }
}

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Bridge to mzm-shell-backend.
//  • finds the binary on its own (env, ~/.local/bin, /usr/local, /usr, PATH, dev build)
//  • one long-lived `watch` process streams JSON snapshots; a watchdog restarts it if it stalls
//  • every action is its own short-lived process, so nothing is dropped and nothing blocks the UI
Singleton {
    id: root

    property string binary: ""
    // folder containing shell.qml — the backend is looked for here first
    readonly property string rootDir: (Quickshell.shellDir && Quickshell.shellDir !== "") ? Quickshell.shellDir
        : String(Qt.resolvedUrl("../")).replace(/^file:\/\//, "").replace(/\/$/, "")

    // connection state
    property bool ready: false
    property bool missing: false
    property double lastSnapshot: 0
    property double startedAt: 0
    readonly property string state: missing ? "missing" : (ready ? "connected" : (watcher.running ? "starting" : "idle"))
    property bool scanning: false
    signal actionFailed(string message)
    signal wifiFailed(string ssid, string message)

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
    property string connectingSsid: ""
    property var bluetooth: ({ available: false, powered: null, connected: [] })
    property bool airplane: false
    property bool nightLight: false
    property int micVolume: -1
    property bool micMuted: false
    property string powerProfile: ""
    property var diagnostics: ({ capabilities: {}, wayland: false, niri: false })

    // keyboard layouts (from niri)
    property var keyboardLayouts: []
    property int keyboardIndex: 0
    readonly property string keyboardCode: keyboardLayouts.length > 0 ? layoutCode(keyboardLayouts[keyboardIndex] || "") : ""

    // niri
    property bool niriAvailable: false
    property bool umbrielAvailable: false
    property string compositor: "unknown"
    property var workspaces: []
    property var windows: []
    property string focusedOutput: ""
    property var mru: []              // window ids, most recently focused first

    // ── helpers ────────────────────────────────────────────────────────
    function same(a, b) { return JSON.stringify(a) === JSON.stringify(b) }
    function setIfChanged(name, value) { if (!same(root[name], value)) root[name] = value }
    function push(list, value, max) {
        const next = list.concat([value])
        return next.length > max ? next.slice(next.length - max) : next
    }
    function layoutCode(name) {
        const map = { english: "EN", arabic: "AR", french: "FR", german: "DE", spanish: "ES", russian: "RU", turkish: "TR",
                      persian: "FA", farsi: "FA", italian: "IT", portuguese: "PT", hebrew: "HE", urdu: "UR", kurdish: "KU" }
        const first = String(name).toLowerCase().split(/[ (]/)[0]
        return map[first] || String(name).slice(0, 2).toUpperCase()
    }

    property double lastVolumeSet: 0
    property double lastBrightnessSet: 0

    function apply(d) {
        if (!d) return
        lastSnapshot = Date.now()
        if (Date.now() - lastVolumeSet > 1500) volume = (d.volume === null || d.volume === undefined) ? -1 : d.volume
        muted = d.muted === true
        if (Date.now() - lastBrightnessSet > 1500) brightness = (d.brightness === null || d.brightness === undefined) ? -1 : d.brightness
        battery = d.battery === null || d.battery === undefined ? -1 : d.battery
        charging = d.charging === true
        niriAvailable = d.niriAvailable === true
        umbrielAvailable = d.umbrielAvailable === true
        compositor = d.compositor || "unknown"
        airplane = d.airplane === true
        nightLight = d.nightLight === true
        powerProfile = d.powerProfile || ""
        if (d.mic) { micVolume = d.mic.volume; micMuted = d.mic.muted === true } else micVolume = -1
        setIfChanged("wifi", d.wifi || root.wifi)
        setIfChanged("bluetooth", d.bluetooth || root.bluetooth)
        setIfChanged("diagnostics", d.diagnostics || root.diagnostics)
        setIfChanged("workspaces", Array.isArray(d.workspaces) ? d.workspaces : [])
        setIfChanged("windows", Array.isArray(d.windows) ? d.windows : [])
        if (d.keyboard) {
            setIfChanged("keyboardLayouts", d.keyboard.names || [])
            keyboardIndex = d.keyboard.current || 0
        }
        for (const w of root.workspaces) if (w.is_focused === true && w.output) focusedOutput = w.output
        {
            const ids = root.windows.map(w => w.id)
            const focused = root.windows.find(w => w.is_focused === true)
            let next = root.mru.filter(id => ids.indexOf(id) >= 0)
            if (focused && next[0] !== focused.id) next = [focused.id].concat(next.filter(id => id !== focused.id))
            if (JSON.stringify(next) !== JSON.stringify(root.mru)) root.mru = next
        }
        if (d.stats) {
            stats = d.stats
            cpuHistory = push(cpuHistory, d.stats.cpu || 0, 40)
            netHistory = push(netHistory, (d.stats.netDown || 0) + (d.stats.netUp || 0), 40)
        }
        ready = true
        missing = false
    }

    // ── actions ────────────────────────────────────────────────────────
    // call(): run a backend command; cb receives the parsed JSON (or {ok:false,error}).
    function call(args, cb, refresh) {
        if (binary === "") {
            const err = { ok: false, error: "mzm-shell-backend not found — run ./install.sh" }
            if (cb) cb(err); else actionFailed(err.error)
            return
        }
        oneShot.createObject(root, { command: [binary].concat(args.map(String)), cb: cb || null, wantRefresh: refresh === true }).running = true
    }
    function act(args, refresh) { call(args, null, refresh) }
    function refresh() { if (watcher.running) watcher.write("refresh\n") }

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
    function rescanWifi() { scanning = true; scanDone.restart(); act(["wifi-rescan"]); settle.restart() }
    function disconnectWifi(ssid) { act(["wifi-disconnect", ssid], true) }
    function connectHidden(ssid, password) {
        connectingSsid = ssid
        call(["wifi-connect", ssid, password || "", "hidden"], res => {
            connectingSsid = ""
            if (res && res.ok === false) wifiFailed(ssid, String(res.error || "connection failed"))
            refresh()
        })
    }
    function connectWifi(ssid, password) {
        connectingSsid = ssid
        call(["wifi-connect", ssid].concat(password ? [password] : []), res => {
            connectingSsid = ""
            if (res && res.ok === false) wifiFailed(ssid, String(res.error || "connection failed"))
            refresh()
        })
    }
    function forgetWifi(ssid) { act(["wifi-forget", ssid], true) }
    function toggleBluetooth() { act(["bluetooth-toggle"], true) }
    function toggleAirplane() { act(["airplane-toggle"], true) }
    function toggleNightLight() { nightLight = !nightLight; act(["night-light", "toggle", Settings.nightTemp], true) }
    function applyNightLight() { if (nightLight) act(["night-light", "on", Settings.nightTemp], true) }
    function toggleMic() { micMuted = !micMuted; act(["mic-mute"], true) }
    function setMicVolume(v) { micVolume = Math.round(v); act(["set-mic-volume", Math.round(v)]) }
    function setPowerProfile(name) { powerProfile = name; act(["power-profile", name], true) }
    function power(action) { act(["power", action]) }
    function focusWindow(id) { act(["focus-window", id]); settle.restart() }
    function closeWindow(id) { act(["close-window", id]); settle.restart() }
    function focusWorkspace(index) { act(["niri-action", "focus-workspace", index]); settle.restart() }
    function switchLayout(which) { act(["switch-layout", which === undefined ? "next" : which]); settle.restart() }
    function launch(entry) { if (entry) entry.execute() }
    function run(command) { Quickshell.execDetached(["sh", "-c", command]) }

    // ── internals ──────────────────────────────────────────────────────
    Timer { id: pendingVolume; interval: 60; onTriggered: root.act(["set-volume", root.volume]) }
    Timer { id: pendingBrightness; interval: 60; onTriggered: root.act(["set-brightness", root.brightness]) }
    Timer { id: scanDone; interval: 4500; onTriggered: { root.scanning = false; root.refresh() } }
    Timer { id: settle; interval: 250; onTriggered: root.refresh() }

    Component {
        id: oneShot
        Process {
            id: proc
            property var cb: null
            property bool wantRefresh: false
            property string output: ""
            property bool exited: false
            property bool streamed: false
            property int exitCode: 0

            stdout: StdioCollector {
                onStreamFinished: { proc.output = text; proc.streamed = true; proc.finish() }
            }
            onExited: (code, status) => { proc.exitCode = code; proc.exited = true; proc.finish() }

            function finish() {
                if (!exited || !streamed) return
                let res
                try { res = JSON.parse(output) } catch (e) { res = { ok: exitCode === 0, error: exitCode === 0 ? "" : "backend exited with code " + exitCode } }
                if (cb) cb(res)
                else if (res && res.ok === false) root.actionFailed(String(res.error || "command failed"))
                if (wantRefresh) settle.restart()
                destroy()
            }
        }
    }

    // find the backend binary
    Process {
        id: resolver
        command: ["sh", "-c",
            "for p in \"$MZM_BACKEND\" \"$1/mzm-shell-backend\" \"$1/bin/mzm-shell-backend\" \"$HOME/.local/bin/mzm-shell-backend\" /usr/local/bin/mzm-shell-backend /usr/bin/mzm-shell-backend \"$1/../backend/target/release/mzm-shell-backend\" \"$(command -v mzm-shell-backend)\"; do [ -n \"$p\" ] && [ -f \"$p\" ] && { [ -x \"$p\" ] || chmod +x \"$p\" 2>/dev/null; [ -x \"$p\" ] && { printf %s \"$p\"; exit 0; }; }; done; exit 1",
            "sh", root.rootDir]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim()
                if (p !== "") { root.binary = p; watcher.running = true }
            }
        }
        onExited: (code, status) => {
            if (code !== 0) { root.missing = true; retryResolve.start() }
        }
    }
    Timer { id: retryResolve; interval: 5000; onTriggered: resolver.running = true }

    property int failures: 0
    Process {
        id: watcher
        command: [root.binary, "watch", "1000"]
        stdinEnabled: true
        onRunningChanged: if (running) root.startedAt = Date.now()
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
    Timer { id: restart; onTriggered: if (root.binary !== "") watcher.running = true }

    // watchdog: restart the stream if it never starts or stops arriving
    Timer {
        interval: 3000
        running: watcher.running
        repeat: true
        onTriggered: {
            const last = Math.max(root.lastSnapshot, root.startedAt)
            if (Date.now() - last > 8000) { root.ready = false; watcher.running = false }
        }
    }
}

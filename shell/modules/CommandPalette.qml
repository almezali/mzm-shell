import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.services

// One box for everything: actions, settings pages, windows, apps, projects, clipboard, timers, scenes…
//   timer 10m tea · scene gaming · look neon · p <project> · ssh <host> · v <clipboard> · > command
Flyout {
    id: root

    align: "center"
    surface: "launcher"
    grabKeyboard: true
    panelWidth: Math.min(700, (screen ? screen.width : 900) - 40)
    panelHeight: Math.min(600, (screen ? screen.height : 900) - 150)

    property string query: ""
    property int selected: 0
    property var projectsCache: []
    property var sshCache: []
    readonly property var results: build(query)

    readonly property var settingPages: [
        ["appearance", "Appearance"], ["glass", "Glass & transparency"], ["wallpapers", "Wallpapers"], ["panels", "Dock & panels"], ["widgets", "Desktop widgets"],
        ["network", "Network"], ["sound", "Sound"], ["display", "Display"], ["input", "Input"], ["niri", "Niri"], ["power", "Power & idle"],
        ["automation", "Scenes & automation"], ["monitor", "System monitor"], ["dev", "Developer tools"], ["system", "System health"]
    ]

    onOpenChanged: if (open) {
        input.text = ""; selected = 0
        Backend.call(["projects"].concat(Settings.devDirs.split(",").map(s => s.trim()).filter(s => s !== "")), r => { if (Array.isArray(r)) projectsCache = r })
        Backend.call(["ssh-hosts"], r => { if (Array.isArray(r)) sshCache = r })
        Qt.callLater(() => input.forceActiveFocus())
    }

    function term(cmd) { return Settings.terminal + " -e " + cmd }
    function act(title, kw, icon, fb, run) { return { kind: "Action", title: title, kw: kw, icon: icon, fb: fb, subtitle: "", run: run } }

    readonly property var actions: [
        act("Toggle dark / light theme", "theme dark light mode", "weather-clear-night-symbolic", "◐", () => Settings.darkMode = !Settings.darkMode),
        act("Toggle Do Not Disturb", "dnd notifications focus mute", "notifications-disabled-symbolic", "🔕", () => UI.dnd = !UI.dnd),
        act("Toggle night light", "night warm blue light", "night-light-symbolic", "☾", () => Backend.toggleNightLight()),
        act("Toggle Wi-Fi", "wifi network wireless", "network-wireless-symbolic", "⌁", () => Backend.toggleWifi()),
        act("Toggle Bluetooth", "bluetooth", "bluetooth-active-symbolic", "ᛒ", () => Backend.toggleBluetooth()),
        act("Toggle airplane mode", "airplane flight", "airplane-mode-symbolic", "✈", () => Backend.toggleAirplane()),
        act("Mute / unmute sound", "volume audio mute", "audio-volume-muted-symbolic", "🔇", () => Backend.toggleMute()),
        act("Mute / unmute microphone", "mic microphone mute", "microphone-sensitivity-muted-symbolic", "🎤", () => Backend.toggleMic()),
        act("Keep awake (caffeine)", "caffeine awake idle sleep inhibit", "my-caffeine-on-symbolic", "☕", () => UI.caffeine = !UI.caffeine),
        act("Lock the screen", "lock", "system-lock-screen-symbolic", "🔒", () => Backend.power("lock")),
        act("Sleep", "suspend sleep", "system-suspend-symbolic", "☾", () => Backend.power("suspend")),
        act("Open Wi-Fi networks", "wifi networks connect", "network-wireless-symbolic", "⌁", () => UI.show("wifi")),
        act("Open notifications", "notifications calendar", "preferences-system-notifications-symbolic", "🔔", () => UI.show("center")),
        act("Open quick settings", "quick settings", "preferences-system-symbolic", "⚙", () => UI.show("quick")),
        act("Open clipboard history", "clipboard paste history", "edit-paste-symbolic", "📋", () => UI.show("clipboard")),
        act("Open capture tools", "screenshot record screen qr colour picker", "camera-photo-symbolic", "📷", () => UI.show("capture")),
        act("Switch windows", "windows switcher alt tab", "preferences-system-windows-symbolic", "▤", () => UI.show("switcher")),
        act("Next wallpaper", "wallpaper background next", "preferences-desktop-wallpaper-symbolic", "🖼", () => Wallpapers.step(1)),
        act("Random wallpaper", "wallpaper background random shuffle", "preferences-desktop-wallpaper-symbolic", "🖼", () => Wallpapers.random()),
        act("Take a screenshot", "screenshot capture", "camera-photo-symbolic", "📷", () => Backend.act(["niri-action", "screenshot"])),
        act("Start screen recording", "record screen video", "media-record-symbolic", "⏺", () => Recorder.start("screen", false)),
        act("Stop screen recording", "record stop video", "media-playback-stop-symbolic", "⏹", () => Recorder.stop()),
        act("Show Niri overview", "overview workspaces", "view-grid-symbolic", "▦", () => Backend.act(["niri-action", "toggle-overview"])),
        act("Show keyboard shortcuts", "hotkeys shortcuts help", "input-keyboard-symbolic", "⌨", () => Backend.act(["niri-action", "show-hotkey-overlay"])),
        act("Toggle background blur", "blur glass transparency", "preferences-desktop-effects-symbolic", "◇", () => Settings.blur = !Settings.blur),
        act("Edit desktop widgets", "widgets desktop drag edit", "view-app-grid-symbolic", "▦", () => UI.widgetsEdit = true),
        act("Cancel timer", "timer stop cancel", "alarm-symbolic", "⏲", () => Countdown.cancel()),
        act("Reload the shell", "reload restart refresh", "view-refresh-symbolic", "↻", () => Quickshell.reload(true))
    ]

    function score(text, q) {
        const t = text.toLowerCase()
        if (t === q) return 100
        if (t.startsWith(q)) return 80
        if (t.indexOf(" " + q) >= 0) return 60
        return t.indexOf(q) >= 0 ? 40 : 0
    }

    function build(text) {
        const q = text.trim()
        const ql = q.toLowerCase()
        const out = []

        if (q[0] === ">") { const c = q.slice(1).trim(); return c ? [{ kind: "Command", title: "Run  " + c, subtitle: "Shell command", icon: "utilities-terminal", fb: ">", run: () => Backend.run(c) }] : [] }

        let m = ql.match(/^timer\s+(\S+)\s*(.*)$/)
        if (m) {
            const s = Countdown.parse(m[1])
            return s > 0 ? [{ kind: "Timer", title: "Start a " + Countdown.format(s) + " timer" + (m[2] ? " — " + m[2] : ""), subtitle: "Shown in the island, notifies when finished", icon: "alarm-symbolic", fb: "⏲", run: () => Countdown.start(s, m[2]) }]
                         : [{ kind: "Timer", title: "Timer: try  timer 10m  or  timer 1h30m  or  timer 90", subtitle: "", icon: "alarm-symbolic", fb: "⏲", run: () => {} }]
        }
        if (ql.startsWith("scene")) {
            const k = ql.slice(5).trim()
            return Scenes.defs.filter(d => k === "" || d.id.indexOf(k) >= 0 || d.name.toLowerCase().indexOf(k) >= 0)
                .map(d => ({ kind: "Scene", title: (Scenes.current === d.id ? "Stop scene: " : "Start scene: ") + d.name, subtitle: d.note, icon: "preferences-system-symbolic", fb: "✦", run: () => Scenes.toggleManual(d.id) }))
        }
        if (ql.startsWith("look")) {
            const k = ql.slice(4).trim()
            return Looks.presets.filter(p => k === "" || p.name.toLowerCase().indexOf(k) >= 0)
                .map(p => ({ kind: "Look", title: "Apply look: " + p.name, subtitle: p.note, icon: "preferences-desktop-theme-symbolic", fb: "◐", run: () => Looks.apply(p) }))
        }
        if (/^p(\s|$)/.test(ql)) {
            const k = ql.slice(1).trim()
            const list = projectsCache.filter(p => k === "" || p.name.toLowerCase().indexOf(k) >= 0).slice(0, 12)
            const r = []
            for (const p of list) {
                r.push({ kind: "Project", title: p.name, subtitle: (p.branch ? "⎇ " + p.branch + "  ·  " : "") + p.path, icon: "folder-symbolic", fb: "📁",
                         run: () => Quickshell.execDetached(["sh", "-c", Settings.editorCommand + " \"$1\"", "sh", p.path]) })
                r.push({ kind: "Project", title: "Terminal in " + p.name, subtitle: p.path, icon: "utilities-terminal", fb: ">",
                         run: () => Quickshell.execDetached(["sh", "-c", "cd \"$1\" && exec " + Settings.terminal, "sh", p.path]) })
            }
            return r.length ? r : [{ kind: "Project", title: "No git projects found", subtitle: "Set folders in Settings › Developer tools", icon: "folder-symbolic", fb: "📁", run: () => {} }]
        }
        if (ql.startsWith("ssh")) {
            const k = ql.slice(3).trim()
            return sshCache.filter(h => k === "" || h.toLowerCase().indexOf(k) >= 0).slice(0, 15)
                .map(h => ({ kind: "SSH", title: "ssh " + h, subtitle: "Opens a terminal", icon: "utilities-terminal", fb: ">", run: () => Quickshell.execDetached(["sh", "-c", "exec " + Settings.terminal + " -e ssh \"$1\"", "sh", h]) }))
        }
        if (/^v(\s|$)/.test(ql)) {
            const k = ql.slice(1).trim()
            return Clipboard.items.filter(i => !i.image && (k === "" || i.text.toLowerCase().indexOf(k) >= 0)).slice(0, 15)
                .map(i => ({ kind: "Clipboard", title: i.text.replace(/\s+/g, " ").slice(0, 90), subtitle: "Copy again", icon: "edit-paste-symbolic", fb: "📋", run: () => Clipboard.copy(i.text) }))
        }

        // default: everything, ranked
        const scored = []
        const push = (item, text2) => { const s = q === "" ? 1 : score(text2, ql); if (s > 0) scored.push({ s, item }) }
        for (const a of actions) push(a, a.title + " " + a.kw)
        for (const p of settingPages) push({ kind: "Settings", title: p[1], subtitle: "Open settings page", icon: "preferences-system-symbolic", fb: "⚙", run: () => UI.openSettings(p[0]) }, p[1] + " settings")
        for (const w of Backend.windows) {
            const e = w.app_id ? DesktopEntries.heuristicLookup(w.app_id) : null
            push({ kind: "Window", title: w.title || (e ? e.name : w.app_id), subtitle: (e ? e.name : w.app_id) + " — switch to this window", icon: e ? e.icon : "", fb: "▤", app: true, run: () => Backend.focusWindow(w.id) }, (w.title || "") + " " + (w.app_id || ""))
        }
        if (q !== "") {
            for (const e of DesktopEntries.applications.values) {
                if (e.noDisplay) continue
                push({ kind: "App", title: e.name, subtitle: e.comment || e.genericName || "Application", icon: e.icon, fb: "▦", app: true, run: () => { e.execute(); Settings.addRecent(e.id) } }, e.name)
            }
            for (const d of Scenes.defs) push({ kind: "Scene", title: "Scene: " + d.name, subtitle: d.note, icon: "preferences-system-symbolic", fb: "✦", run: () => Scenes.toggleManual(d.id) }, "scene " + d.name)
            for (const p of Looks.presets) push({ kind: "Look", title: "Look: " + p.name, subtitle: p.note, icon: "preferences-desktop-theme-symbolic", fb: "◐", run: () => Looks.apply(p) }, "look " + p.name)
        }
        scored.sort((a, b) => b.s - a.s)
        const ranked = scored.slice(0, 40).map(x => x.item)
        if (q === "") return ranked.slice(0, 18)
        return ranked
    }

    function activate(r) { if (!r) return; UI.closeAll(); r.run() }

    ColumnLayout {
        anchors { fill: parent; margins: 20 }
        spacing: 12

        Rectangle {
            Layout.fillWidth: true; Layout.preferredHeight: 48; radius: 24
            color: Theme.card
            border { width: 1.5; color: input.activeFocus ? Theme.accent : Theme.divider }
            RowLayout {
                anchors { fill: parent; leftMargin: 16; rightMargin: 14 }
                spacing: 10
                Text { text: "⌘"; color: Theme.accent; font { pixelSize: 18; weight: Font.Bold } }
                Item {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    TextInput {
                        id: input
                        anchors.fill: parent
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.text; font.pixelSize: 16; clip: true
                        selectionColor: Theme.accent; selectedTextColor: Theme.onAccent
                        onTextChanged: { root.query = text; root.selected = 0 }
                        Keys.onPressed: e => {
                            if (e.key === Qt.Key_Down) { root.selected = Math.min(root.selected + 1, root.results.length - 1); e.accepted = true }
                            else if (e.key === Qt.Key_Up) { root.selected = Math.max(root.selected - 1, 0); e.accepted = true }
                            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.activate(root.results[root.selected]); e.accepted = true }
                            else if (e.key === Qt.Key_Escape) { if (text !== "") text = ""; else UI.closeAll(); e.accepted = true }
                        }
                    }
                    Text { visible: input.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "Do anything…  timer 10m · scene gaming · p project · ssh host · v clipboard"; color: Theme.textFaint; font.pixelSize: 13 }
                }
            }
        }

        ListView {
            id: list
            Layout.fillWidth: true; Layout.fillHeight: true
            clip: true; spacing: 2
            currentIndex: root.selected
            model: ScriptModel { values: root.results }
            boundsBehavior: Flickable.StopAtBounds
            onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                width: ListView.view.width
                height: 50; radius: 12
                color: root.selected === index ? Theme.alpha(Theme.accent, 0.22) : (rm.containsMouse ? Theme.hover : "transparent")
                border { width: root.selected === index ? 1 : 0; color: Theme.alpha(Theme.accent, 0.6) }
                RowLayout {
                    anchors { fill: parent; leftMargin: 12; rightMargin: 14 }
                    spacing: 12
                    Item {
                        Layout.preferredWidth: 30; Layout.preferredHeight: 30
                        AppIcon { visible: row.modelData.app === true; anchors.fill: parent; size: 30; icon: row.modelData.icon; label: row.modelData.title }
                        Rectangle {
                            visible: row.modelData.app !== true
                            anchors.fill: parent; radius: 9; color: Theme.alpha(Theme.accent, 0.2)
                            Glyph { anchors.centerIn: parent; name: row.modelData.icon; fallback: row.modelData.fb; size: 17; color: Theme.accent }
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 0
                        Text { text: row.modelData.title; color: Theme.text; font { pixelSize: 14; weight: Font.Medium } elide: Text.ElideRight; Layout.fillWidth: true }
                        Text { visible: text !== ""; text: row.modelData.subtitle; color: Theme.textFaint; font.pixelSize: 11; elide: Text.ElideRight; Layout.fillWidth: true }
                    }
                    Text { text: row.modelData.kind; color: Theme.textFaint; font { pixelSize: 10; capitalization: Font.AllUppercase; letterSpacing: 0.6 } }
                }
                MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; onEntered: root.selected = row.index; onClicked: root.activate(row.modelData) }
            }
        }
    }
}

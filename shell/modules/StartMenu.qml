import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.services

// Launcher: fuzzy app search, calculator, `>` shell commands, web search,
// pinned + recent apps, all-apps grid, and confirmed power actions.
Flyout {
    id: root

    align: "center"
    panelWidth: Math.min(700, (screen ? screen.width : 900) - 40)
    panelHeight: Math.min(680, (screen ? screen.height : 900) - 150)
    grabKeyboard: true

    property string query: ""
    property int selected: 0
    property bool allApps: false
    property string pendingPower: ""

    readonly property var apps: DesktopEntries.applications.values
        .filter(e => !e.noDisplay)
        .sort((a, b) => a.name.localeCompare(b.name))
    readonly property var results: buildResults(query)
    readonly property var pinnedEntries: resolve(Settings.pinned)
    readonly property var recentEntries: resolve(Settings.recents)

    onOpenChanged: {
        if (open) {
            input.text = ""
            allApps = false
            pendingPower = ""
            Qt.callLater(() => input.forceActiveFocus())
        }
    }

    // ── logic ──────────────────────────────────────────────────────────
    function resolve(ids) {
        const _dep = DesktopEntries.applications.values
        const out = []
        for (const id of ids) {
            const e = DesktopEntries.byId(id) || DesktopEntries.heuristicLookup(id)
            if (e) out.push(e)
        }
        return out
    }
    function score(e, q) {
        const n = (e.name || "").toLowerCase()
        if (n === q) return 100
        if (n.startsWith(q)) return 80
        if (n.indexOf(" " + q) >= 0) return 65
        if (n.indexOf(q) >= 0) return 50
        const extra = ((e.genericName || "") + " " + (e.comment || "") + " " + (e.keywords || []).join(" ")).toLowerCase()
        return extra.indexOf(q) >= 0 ? 25 : 0
    }
    function math(q) {
        if (!/^[0-9+\-*\/().,%^\s]+$/.test(q) || !/[0-9]\s*[+\-*\/%^]\s*[0-9(]/.test(q)) return null
        try {
            const v = eval(q.replace(/,/g, ".").replace(/\^/g, "**"))
            return typeof v === "number" && isFinite(v) ? String(Math.round(v * 1e10) / 1e10) : null
        } catch (e) { return null }
    }
    function buildResults(text) {
        const q = text.trim()
        if (!q) return []
        if (q[0] === ">") {
            const c = q.slice(1).trim()
            return c ? [{ kind: "cmd", title: "Run  " + c, subtitle: "Shell command", icon: "utilities-terminal", cmd: c }] : []
        }
        const out = []
        const m = math(q)
        if (m !== null) out.push({ kind: "calc", title: "= " + m, subtitle: "Calculator — Enter copies the result", icon: "accessories-calculator", value: m })
        const ql = q.toLowerCase()
        apps.map(e => ({ e, s: score(e, ql) }))
            .filter(x => x.s > 0)
            .sort((a, b) => b.s - a.s || a.e.name.localeCompare(b.e.name))
            .slice(0, 30)
            .forEach(h => out.push({ kind: "app", title: h.e.name, subtitle: h.e.comment || h.e.genericName || "Application", icon: h.e.icon, entry: h.e }))
        out.push({ kind: "web", title: "Search the web for “" + q + "”", subtitle: "DuckDuckGo", icon: "web-browser",
                   url: "https://duckduckgo.com/?q=" + encodeURIComponent(q).replace(/'/g, "%27") })
        return out
    }
    function launchEntry(e) {
        UI.closeAll()
        e.execute()
        Settings.addRecent(e.id)
    }
    function activate(r) {
        if (!r) return
        if (r.kind === "app") { launchEntry(r.entry); return }
        UI.closeAll()
        if (r.kind === "calc") Backend.run("printf %s '" + r.value + "' | wl-copy")
        else if (r.kind === "web") Backend.run("xdg-open '" + r.url + "'")
        else if (r.kind === "cmd") Backend.run(r.cmd)
    }
    function doPower(action) {
        UI.closeAll()
        Backend.power(action)
    }

    component AppTile: Rectangle {
        id: tile
        property var entry
        signal activated()
        signal secondary()
        implicitWidth: 100; implicitHeight: 92
        radius: 14
        color: tm.containsMouse ? Theme.hover : "transparent"
        Behavior on color { ColorAnimation { duration: Theme.dur(120) } }
        ColumnLayout {
            anchors.centerIn: parent
            spacing: 7
            AppIcon {
                Layout.alignment: Qt.AlignHCenter
                size: 40
                icon: tile.entry ? tile.entry.icon : ""
                label: tile.entry ? tile.entry.name : ""
                scale: tm.pressed ? 0.9 : (tm.containsMouse ? 1.12 : 1)
                Behavior on scale { NumberAnimation { duration: Theme.dur(160); easing.type: Easing.OutBack } }
            }
            Text {
                Layout.preferredWidth: 88
                horizontalAlignment: Text.AlignHCenter
                text: tile.entry ? tile.entry.name : ""
                color: Theme.text
                elide: Text.ElideRight
                font.pixelSize: 11
            }
        }
        MouseArea {
            id: tm
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: m => { if (m.button === Qt.RightButton) tile.secondary(); else tile.activated() }
        }
    }

    // ── UI ─────────────────────────────────────────────────────────────
    ColumnLayout {
        anchors { fill: parent; margins: 22 }
        spacing: 14

        // search box
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 46
            radius: 23
            color: Theme.card
            border { width: 1.5; color: input.activeFocus ? Theme.accent : Theme.divider }
            Behavior on border.color { ColorAnimation { duration: Theme.dur(160) } }
            RowLayout {
                anchors { fill: parent; leftMargin: 16; rightMargin: 12 }
                spacing: 10
                Glyph { name: "edit-find-symbolic"; fallback: "⌕"; size: 18; color: Theme.textDim }
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    TextInput {
                        id: input
                        anchors.fill: parent
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.text
                        selectionColor: Theme.accent
                        selectedTextColor: Theme.onAccent
                        font.pixelSize: 15
                        clip: true
                        selectByMouse: true
                        onTextChanged: { root.query = text; root.selected = 0 }
                        Keys.onPressed: e => {
                            if (e.key === Qt.Key_Down) { root.selected = Math.min(root.selected + 1, root.results.length - 1); e.accepted = true }
                            else if (e.key === Qt.Key_Up) { root.selected = Math.max(root.selected - 1, 0); e.accepted = true }
                            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.activate(root.results[root.selected]); e.accepted = true }
                            else if (e.key === Qt.Key_Escape) { if (text !== "") text = ""; else UI.closeAll(); e.accepted = true }
                        }
                    }
                    Text {
                        visible: input.text === ""
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Search apps · type 2+2 · > command · or the web"
                        color: Theme.textFaint
                        font.pixelSize: 14
                    }
                }
                IconButton {
                    visible: input.text !== ""
                    icon: "edit-clear-symbolic"; fallback: "✕"
                    size: 28; iconSize: 13
                    onClicked: { input.text = ""; input.forceActiveFocus() }
                }
            }
        }

        // body
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // search results
            ListView {
                id: list
                anchors.fill: parent
                visible: root.query.trim() !== ""
                clip: true
                spacing: 2
                currentIndex: root.selected
                model: ScriptModel { values: root.results }
                boundsBehavior: Flickable.StopAtBounds
                onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    height: 52
                    radius: 12
                    color: root.selected === index ? Theme.alpha(Theme.accent, 0.22) : (rm.containsMouse ? Theme.hover : "transparent")
                    border { width: root.selected === index ? 1 : 0; color: Theme.alpha(Theme.accent, 0.6) }
                    Behavior on color { ColorAnimation { duration: Theme.dur(100) } }
                    RowLayout {
                        anchors { fill: parent; leftMargin: 12; rightMargin: 14 }
                        spacing: 12
                        AppIcon { size: 32; icon: row.modelData.icon; label: row.modelData.title }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Text { text: row.modelData.title; color: Theme.text; font { pixelSize: 14; weight: Font.Medium } elide: Text.ElideRight; Layout.fillWidth: true }
                            Text { text: row.modelData.subtitle; color: Theme.textFaint; font.pixelSize: 11; elide: Text.ElideRight; Layout.fillWidth: true }
                        }
                        Text { visible: root.selected === row.index; text: "↵"; color: Theme.textDim; font.pixelSize: 16 }
                    }
                    MouseArea {
                        id: rm
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: root.selected = row.index
                        onClicked: root.activate(row.modelData)
                    }
                }
            }

            // home: pinned + recent
            Flickable {
                id: home
                anchors.fill: parent
                visible: root.query.trim() === "" && !root.allApps
                contentHeight: homeCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: homeCol
                    width: home.width
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Pinned"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } Layout.fillWidth: true }
                        Rectangle {
                            implicitWidth: allLbl.implicitWidth + 22; implicitHeight: 28; radius: 8
                            color: allMa.containsMouse ? Theme.hover : Theme.card
                            Text { id: allLbl; anchors.centerIn: parent; text: "All apps  ›"; color: Theme.text; font.pixelSize: 12 }
                            MouseArea { id: allMa; anchors.fill: parent; hoverEnabled: true; onClicked: root.allApps = true }
                        }
                    }
                    GridLayout {
                        Layout.fillWidth: true
                        columns: Math.max(3, Math.floor(home.width / 104))
                        columnSpacing: 4
                        rowSpacing: 4
                        Repeater {
                            model: root.pinnedEntries
                            delegate: AppTile {
                                required property var modelData
                                entry: modelData
                                Layout.fillWidth: true
                                onActivated: root.launchEntry(modelData)
                                onSecondary: Settings.togglePin(modelData.id)
                            }
                        }
                    }
                    Text {
                        visible: root.pinnedEntries.length === 0
                        text: "Right-click any app in All apps… or in the dock to pin it."
                        color: Theme.textFaint; font.pixelSize: 12
                    }

                    Text {
                        visible: root.recentEntries.length > 0
                        Layout.topMargin: 8
                        text: "Recent"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold }
                    }
                    GridLayout {
                        visible: root.recentEntries.length > 0
                        Layout.fillWidth: true
                        columns: Math.max(3, Math.floor(home.width / 104))
                        columnSpacing: 4
                        Repeater {
                            model: root.recentEntries
                            delegate: AppTile {
                                required property var modelData
                                entry: modelData
                                Layout.fillWidth: true
                                onActivated: root.launchEntry(modelData)
                                onSecondary: Settings.togglePin(modelData.id)
                            }
                        }
                    }
                }
            }

            // all apps
            ColumnLayout {
                anchors.fill: parent
                visible: root.query.trim() === "" && root.allApps
                spacing: 8
                RowLayout {
                    Layout.fillWidth: true
                    Rectangle {
                        implicitWidth: backLbl.implicitWidth + 22; implicitHeight: 28; radius: 8
                        color: backMa.containsMouse ? Theme.hover : Theme.card
                        Text { id: backLbl; anchors.centerIn: parent; text: "‹  Back"; color: Theme.text; font.pixelSize: 12 }
                        MouseArea { id: backMa; anchors.fill: parent; hoverEnabled: true; onClicked: root.allApps = false }
                    }
                    Text { text: "All apps  ·  " + root.apps.length; color: Theme.textDim; font.pixelSize: 12; Layout.fillWidth: true; Layout.leftMargin: 6 }
                }
                GridView {
                    id: grid
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    readonly property int cols: Math.max(3, Math.floor(width / 104))
                    cellWidth: width / cols
                    cellHeight: 96
                    model: root.apps
                    boundsBehavior: Flickable.StopAtBounds
                    delegate: AppTile {
                        required property var modelData
                        entry: modelData
                        width: grid.cellWidth
                        height: grid.cellHeight
                        onActivated: root.launchEntry(modelData)
                        onSecondary: Settings.togglePin(modelData.id)
                    }
                }
            }
        }

        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.divider }

        // footer: user + power
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 44

            RowLayout {
                anchors.fill: parent
                visible: root.pendingPower === ""
                spacing: 10
                Rectangle {
                    Layout.preferredWidth: 36; Layout.preferredHeight: 36; radius: 18
                    gradient: Gradient {
                        GradientStop { position: 0; color: Theme.accent }
                        GradientStop { position: 1; color: Theme.alpha(Theme.accent, 0.5) }
                    }
                    Text {
                        anchors.centerIn: parent
                        text: (Quickshell.env("USER") || "?")[0].toUpperCase()
                        color: Theme.onAccent
                        font { pixelSize: 16; weight: Font.Bold }
                    }
                }
                ColumnLayout {
                    spacing: 0
                    Text { text: Quickshell.env("USER") || "user"; color: Theme.text; font { pixelSize: 13; weight: Font.DemiBold } }
                    Text { text: "Up " + Theme.formatUptime(Backend.stats.uptime); color: Theme.textFaint; font.pixelSize: 11 }
                }
                Item { Layout.fillWidth: true }
                IconButton { icon: "system-lock-screen-symbolic"; fallback: "🔒"; tooltip: "Lock"; onClicked: root.doPower("lock") }
                IconButton { icon: "system-suspend-symbolic"; fallback: "☾"; tooltip: "Sleep"; onClicked: root.pendingPower = "suspend" }
                IconButton { icon: "system-log-out-symbolic"; fallback: "⇥"; tooltip: "Log out"; onClicked: root.pendingPower = "logout" }
                IconButton { icon: "system-reboot-symbolic"; fallback: "↻"; tooltip: "Restart"; onClicked: root.pendingPower = "reboot" }
                IconButton { icon: "system-shutdown-symbolic"; fallback: "⏻"; tooltip: "Shut down"; onClicked: root.pendingPower = "poweroff" }
            }

            RowLayout {
                anchors.fill: parent
                visible: root.pendingPower !== ""
                spacing: 10
                Text {
                    Layout.fillWidth: true
                    text: ({ suspend: "Put the computer to sleep?", logout: "Log out of this session?", reboot: "Restart now?", poweroff: "Shut down now?" })[root.pendingPower] || ""
                    color: Theme.text
                    font { pixelSize: 14; weight: Font.Medium }
                }
                Rectangle {
                    implicitWidth: 92; implicitHeight: 36; radius: 10
                    color: cMa.containsMouse ? Theme.hover : Theme.card
                    Text { anchors.centerIn: parent; text: "Cancel"; color: Theme.text; font.pixelSize: 13 }
                    MouseArea { id: cMa; anchors.fill: parent; hoverEnabled: true; onClicked: root.pendingPower = "" }
                }
                Rectangle {
                    implicitWidth: 110; implicitHeight: 36; radius: 10
                    color: root.pendingPower === "suspend" ? Theme.accent : Theme.danger
                    scale: okMa.pressed ? 0.95 : 1
                    Text { anchors.centerIn: parent; text: "Confirm"; color: root.pendingPower === "suspend" ? Theme.onAccent : "white"; font { pixelSize: 13; weight: Font.DemiBold } }
                    MouseArea { id: okMa; anchors.fill: parent; onClicked: root.doPower(root.pendingPower) }
                }
            }
        }
    }
}

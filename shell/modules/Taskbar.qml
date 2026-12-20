import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import qs.common
import qs.services

// Floating glass dock: start · workspaces · apps (centered) · tray · status · clock.
PanelWindow {
    id: bar

    property bool intro: false
    readonly property var dock: buildDock()

    anchors { bottom: true; left: true; right: true }
    implicitHeight: 140
    exclusiveZone: Math.max(56, Settings.dockIconSize + 26) + 12
    color: "transparent"
    mask: Region { item: pill }
    WlrLayershell.namespace: "mzm-shell:bar"
    Component.onCompleted: intro = true

    function norm(id) { return String(id || "").toLowerCase().replace(/\.desktop$/, "") }

    function buildDock() {
        const _loaded = DesktopEntries.applications.values   // re-evaluate when apps finish loading
        const items = [], byKey = {}
        for (const id of Settings.pinned) {
            const e = DesktopEntries.byId(id) || DesktopEntries.heuristicLookup(id)
            if (!e) continue
            const key = norm(e.id)
            if (byKey[key]) continue
            byKey[key] = { key, entry: e, name: e.name, icon: e.icon, pinned: true, windows: [], focused: false }
            items.push(byKey[key])
        }
        const outputOf = {}
        for (const ws of Backend.workspaces) outputOf[ws.id] = ws.output
        for (const w of Backend.windows) {
            const out = outputOf[w.workspace_id]
            if (out !== undefined && bar.screen && out !== bar.screen.name) continue
            const e = w.app_id ? DesktopEntries.heuristicLookup(w.app_id) : null
            const key = e ? norm(e.id) : norm(w.app_id || ("window-" + w.id))
            let it = byKey[key]
            if (!it) {
                it = { key, entry: e, name: e ? e.name : (w.app_id || w.title || "Window"),
                       icon: e ? e.icon : String(w.app_id || "").toLowerCase(), pinned: false, windows: [], focused: false }
                byKey[key] = it
                items.push(it)
            }
            it.windows.push(w)
            if (w.is_focused) it.focused = true
        }
        return items
    }

    Item {
        id: pill
        anchors {
            left: parent.left; right: parent.right; bottom: parent.bottom
            leftMargin: 16; rightMargin: 16
            bottomMargin: bar.intro ? 10 : -70
        }
        height: Math.max(56, Settings.dockIconSize + 26)
        Behavior on anchors.bottomMargin { NumberAnimation { duration: Theme.dur(650); easing.type: Easing.OutBack; easing.overshoot: 0.8 } }

        // background lives in its own layer so tooltips above the bar are never clipped
        Rectangle {
            anchors.fill: parent
            radius: 22
            color: Theme.bar
            border { width: 1; color: Theme.stroke }
            Behavior on color { ColorAnimation { duration: Theme.dur(250) } }
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: Theme.shadow
                shadowBlur: 0.8
                shadowVerticalOffset: 3
            }
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                gradient: Gradient {
                    GradientStop { position: 0; color: Theme.sheen }
                    GradientStop { position: 0.5; color: "transparent" }
                }
            }
        }

        // ── left: start, search, workspaces ───────────────────────────
        RowLayout {
            anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
            spacing: 8

            Item {
                id: startBtn
                width: 44; height: 44
                readonly property bool on: UI.isOn("start", bar.screen)
                Rectangle {
                    anchors.fill: parent
                    radius: 14
                    color: startMouse.containsMouse || startBtn.on ? Theme.hover : "transparent"
                    Behavior on color { ColorAnimation { duration: Theme.dur(140) } }
                }
                Grid {
                    anchors.centerIn: parent
                    columns: 2; spacing: 3
                    rotation: startBtn.on ? 90 : (startMouse.containsMouse ? 45 : 0)
                    scale: startMouse.pressed ? 0.88 : 1
                    Behavior on rotation { NumberAnimation { duration: Theme.dur(320); easing.type: Easing.OutBack } }
                    Behavior on scale { NumberAnimation { duration: Theme.dur(100) } }
                    Repeater {
                        model: 4
                        Rectangle {
                            required property int index
                            width: 9; height: 9; radius: 3
                            color: index === 0 ? Theme.accent : Theme.alpha(Theme.accent, 0.55 + index * 0.1)
                        }
                    }
                }
                MouseArea {
                    id: startMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: UI.toggle("start", bar.screen)
                }
            }

            Rectangle {
                visible: Settings.showSearch && bar.width > 1180
                Layout.preferredWidth: searchMouse.containsMouse ? 190 : 160
                Layout.preferredHeight: 36
                radius: 18
                color: searchMouse.containsMouse ? Theme.cardHover : Theme.card
                border { width: 1; color: Theme.divider }
                Behavior on Layout.preferredWidth { NumberAnimation { duration: Theme.dur(200); easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: Theme.dur(140) } }
                RowLayout {
                    anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                    spacing: 8
                    Glyph { name: "edit-find-symbolic"; fallback: "⌕"; size: 15; color: Theme.textDim }
                    Text { text: "Search"; color: Theme.textDim; font.pixelSize: 13; Layout.fillWidth: true }
                }
                MouseArea {
                    id: searchMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: UI.show("start", bar.screen)
                }
            }

            // workspace pills
            Row {
                id: wsRow
                visible: Settings.showWorkspaces
                spacing: 6
                Layout.leftMargin: 4
                Repeater {
                    model: Backend.workspaces.filter(w => !bar.screen || !w.output || w.output === bar.screen.name)
                        .sort((a, b) => a.idx - b.idx)
                    delegate: Rectangle {
                        id: ws
                        required property var modelData
                        readonly property bool on: modelData.is_active === true
                        readonly property bool busy: modelData.active_window_id !== null && modelData.active_window_id !== undefined
                        width: on ? 28 : 10; height: 10; radius: 5
                        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                        color: on ? Theme.accent : (busy ? Theme.textDim : Theme.alpha(Theme.textDim, 0.35))
                        scale: wsMouse.containsMouse ? 1.25 : 1
                        Behavior on width { NumberAnimation { duration: Theme.dur(260); easing.type: Easing.OutBack } }
                        Behavior on color { ColorAnimation { duration: Theme.dur(160) } }
                        Behavior on scale { NumberAnimation { duration: Theme.dur(120) } }
                        MouseArea {
                            id: wsMouse
                            anchors { fill: parent; margins: -6 }
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Backend.focusWorkspace(ws.modelData.idx)
                        }
                    }
                }
                WheelHandler {
                    onWheel: e => Backend.act(["niri-action", e.angleDelta.y > 0 ? "focus-workspace-up" : "focus-workspace-down"], false)
                }
            }
        }

        // ── centre: dock ─────────────────────────────────────────────
        Row {
            id: dockRow
            anchors.centerIn: parent
            spacing: 4

            Repeater {
                model: ScriptModel { values: bar.dock; objectProp: "key" }
                delegate: Item {
                    id: di
                    required property var modelData
                    readonly property int count: modelData.windows.length
                    width: Settings.dockIconSize + 18; height: Settings.dockIconSize + 18

                    Rectangle {
                        anchors.fill: parent
                        radius: 14
                        color: dm.containsMouse ? Theme.hover : (di.modelData.focused ? Theme.card : "transparent")
                        Behavior on color { ColorAnimation { duration: Theme.dur(140) } }
                    }
                    AppIcon {
                        id: ic
                        anchors.centerIn: parent
                        size: Settings.dockIconSize
                        icon: di.modelData.icon
                        label: di.modelData.name
                        scale: dm.pressed ? 0.86 : (dm.containsMouse ? (Settings.magnify ? 1.22 : 1.06) : 1)
                        transform: Translate { id: lift; y: dm.containsMouse ? -4 : 0; Behavior on y { NumberAnimation { duration: Theme.dur(160); easing.type: Easing.OutBack } } }
                        Behavior on scale { NumberAnimation { duration: Theme.dur(160); easing.type: Easing.OutBack; easing.overshoot: 1.6 } }
                    }
                    // running indicator
                    Row {
                        anchors { bottom: parent.bottom; bottomMargin: 3; horizontalCenter: parent.horizontalCenter }
                        spacing: 3
                        Repeater {
                            model: Math.min(di.count, 3)
                            Rectangle {
                                width: di.modelData.focused && index === 0 ? 14 : 5
                                height: 4; radius: 2
                                color: di.modelData.focused ? Theme.accent : Theme.textDim
                                Behavior on width { NumberAnimation { duration: Theme.dur(220); easing.type: Easing.OutBack } }
                            }
                        }
                    }
                    SequentialAnimation {
                        id: bounce
                        NumberAnimation { target: lift; property: "y"; to: -14; duration: Theme.dur(180); easing.type: Easing.OutQuad }
                        NumberAnimation { target: lift; property: "y"; to: 0; duration: Theme.dur(260); easing.type: Easing.OutBounce }
                        NumberAnimation { target: lift; property: "y"; to: -8; duration: Theme.dur(160); easing.type: Easing.OutQuad }
                        NumberAnimation { target: lift; property: "y"; to: 0; duration: Theme.dur(220); easing.type: Easing.OutBounce }
                    }

                    property int cycle: 0
                    MouseArea {
                        id: dm
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: m => {
                            const wins = di.modelData.windows
                            if (m.button === Qt.RightButton) {
                                Settings.togglePin(di.modelData.entry ? di.modelData.entry.id : di.modelData.key)
                            } else if (m.button === Qt.MiddleButton) {
                                if (wins.length > 0) Backend.closeWindow(wins[wins.length - 1].id)
                                else if (di.modelData.entry) di.modelData.entry.execute()
                            } else if (wins.length === 0) {
                                if (di.modelData.entry) { bounce.start(); di.modelData.entry.execute(); Settings.addRecent(di.modelData.entry.id) }
                            } else if (wins.length === 1) {
                                Backend.focusWindow(wins[0].id)
                            } else {
                                di.cycle = (di.cycle + 1) % wins.length
                                Backend.focusWindow(wins[di.cycle].id)
                            }
                        }
                    }

                    // tooltip
                    Rectangle {
                        visible: opacity > 0.01
                        opacity: dm.containsMouse ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Theme.dur(120) } }
                        x: (parent.width - width) / 2; y: -height - 12
                        width: tt.implicitWidth + 20; height: 28; radius: 9
                        color: Theme.dark ? "#F0222630" : "#F0FFFFFF"
                        border { width: 1; color: Theme.stroke }
                        Text {
                            id: tt
                            anchors.centerIn: parent
                            text: di.modelData.name + (di.count > 1 ? "  ·  " + di.count : "")
                            color: Theme.text
                            font.pixelSize: 12
                        }
                    }
                }
            }
        }

        // ── right: tray, status, clock, notifications ────────────────
        RowLayout {
            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
            spacing: 4

            // now playing (also what the multimedia keys control)
            Rectangle {
                id: media
                visible: Settings.showMedia && Media.hasPlayer && bar.width > 1300
                Layout.preferredHeight: 38
                Layout.preferredWidth: mediaRow.implicitWidth + 16
                radius: 12
                color: Theme.card
                border { width: 1; color: Theme.divider }
                RowLayout {
                    id: mediaRow
                    anchors.centerIn: parent
                    spacing: 6
                    Rectangle {
                        Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: 7; clip: true
                        color: Theme.alpha(Theme.accent, 0.25)
                        Image { anchors.fill: parent; source: Media.active ? Media.active.trackArtUrl : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                    }
                    Text {
                        Layout.maximumWidth: 150
                        text: Media.active ? (Media.active.trackTitle || Media.active.identity) : ""
                        color: Theme.text; font { pixelSize: 12; weight: Font.Medium }
                        elide: Text.ElideRight
                    }
                    IconButton { icon: "media-skip-backward-symbolic"; fallback: "⏮"; size: 26; iconSize: 13; onClicked: Media.previous() }
                    IconButton {
                        icon: Media.active && Media.active.isPlaying ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"
                        fallback: Media.active && Media.active.isPlaying ? "⏸" : "▶"
                        size: 28; iconSize: 15; active: true; filled: true
                        onClicked: Media.playPause()
                    }
                    IconButton { icon: "media-skip-forward-symbolic"; fallback: "⏭"; size: 26; iconSize: 13; onClicked: Media.next() }
                }
            }

            IconButton {
                visible: Settings.showClipboard
                icon: "edit-paste-symbolic"; fallback: "📋"; tooltip: "Clipboard"
                size: 34; iconSize: 17
                active: UI.isOn("clipboard", bar.screen)
                onClicked: UI.toggle("clipboard", bar.screen)
            }

            Repeater {
                model: SystemTray.items
                delegate: Item {
                    id: tray
                    required property var modelData
                    Layout.preferredWidth: 30; Layout.preferredHeight: 30
                    Rectangle { anchors.fill: parent; radius: 9; color: tm.containsMouse ? Theme.hover : "transparent" }
                    IconImage {
                        anchors.centerIn: parent
                        implicitSize: 18
                        source: tray.modelData.icon
                    }
                    QsMenuAnchor {
                        id: trayMenu
                        menu: tray.modelData.menu
                        anchor.item: tray
                        anchor.edges: Edges.Top
                        anchor.gravity: Edges.Top
                    }
                    MouseArea {
                        id: tm
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        onClicked: m => {
                            if (m.button === Qt.LeftButton && !tray.modelData.onlyMenu) tray.modelData.activate()
                            else if (m.button === Qt.MiddleButton) tray.modelData.secondaryActivate()
                            else if (tray.modelData.hasMenu) trayMenu.open()
                        }
                    }
                }
            }
            Rectangle {
                visible: SystemTray.items.values.length > 0
                Layout.preferredWidth: 1; Layout.preferredHeight: 22
                color: Theme.divider
            }

            // keyboard layout indicator (click or scroll to switch)
            Rectangle {
                visible: Backend.keyboardLayouts.length > 1
                Layout.preferredWidth: 38; Layout.preferredHeight: 30; radius: 10
                color: km.containsMouse ? Theme.hover : Theme.card
                border { width: 1; color: Theme.divider }
                Behavior on color { ColorAnimation { duration: Theme.dur(140) } }
                Text {
                    anchors.centerIn: parent
                    text: Backend.keyboardCode
                    color: Theme.text
                    font { pixelSize: 12; weight: Font.Bold }
                }
                MouseArea {
                    id: km
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Backend.switchLayout("next")
                    onWheel: w => Backend.switchLayout(w.angleDelta.y > 0 ? "prev" : "next")
                }
            }

            // status cluster (click: quick settings · wheel: volume)
            Rectangle {
                id: status
                Layout.preferredHeight: 40
                Layout.preferredWidth: statusRow.implicitWidth + 22
                radius: 13
                color: UI.isOn("quick", bar.screen) ? Theme.hover : (sm.containsMouse ? Theme.hover : "transparent")
                Behavior on color { ColorAnimation { duration: Theme.dur(140) } }
                RowLayout {
                    id: statusRow
                    anchors.centerIn: parent
                    spacing: 11
                    Glyph { name: Icons.wifi(Backend.wifi); fallback: "⌁"; size: 17; color: Theme.text }
                    Glyph { name: Icons.volume(Backend.volume, Backend.muted); fallback: Backend.muted ? "🔇" : "🔊"; size: 17 }
                    RowLayout {
                        visible: Backend.battery >= 0
                        spacing: 4
                        Glyph { name: Icons.battery(Backend.battery, Backend.charging); fallback: "▮"; size: 18; color: Icons.batteryColor(Backend.battery, Backend.charging) }
                        Text { text: Backend.battery + "%"; color: Theme.text; font { pixelSize: 12; weight: Font.Medium } }
                    }
                }
                MouseArea {
                    id: sm
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: UI.toggle("quick", bar.screen)
                    onWheel: w => Backend.stepVolume(w.angleDelta.y > 0 ? 3 : -3)
                }
            }

            // clock
            Rectangle {
                Layout.preferredHeight: 40
                Layout.preferredWidth: clockCol.implicitWidth + 22
                radius: 13
                color: UI.isOn("center", bar.screen) || cm.containsMouse ? Theme.hover : "transparent"
                Behavior on color { ColorAnimation { duration: Theme.dur(140) } }
                Column {
                    id: clockCol
                    anchors.centerIn: parent
                    spacing: -1
                    Text { anchors.right: parent.right; text: Clock.time(); color: Theme.text; font { pixelSize: 14; weight: Font.DemiBold } }
                    Text { anchors.right: parent.right; text: Clock.day(); color: Theme.textDim; font.pixelSize: 10 }
                }
                MouseArea {
                    id: cm
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: UI.toggle("center", bar.screen)
                }
            }

            IconButton {
                icon: UI.dnd ? "notifications-disabled-symbolic" : "preferences-system-notifications-symbolic"
                fallback: UI.dnd ? "🔕" : "🔔"
                tooltip: UI.dnd ? "Do not disturb" : "Notifications"
                badge: UI.dnd ? 0 : Notifs.count
                active: UI.isOn("center", bar.screen)
                onClicked: UI.toggle("center", bar.screen)
            }
        }
    }
}

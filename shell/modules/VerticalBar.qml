import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import qs.common
import qs.services

// Floating glass bar for the left or right edge.
BlurPanel {
    id: bar

    blurItem: pill
    blurRadius: 22
    blurEnabled: Theme.blurOn("bar")

    property bool intro: false
    readonly property bool onLeft: Theme.edge === "left"

    anchors { top: true; bottom: true; left: onLeft; right: !onLeft }
    implicitWidth: 140
    exclusiveZone: Theme.barZone
    color: "transparent"
    mask: Region { item: pill }
    WlrLayershell.namespace: "mzm-shell:bar"
    Component.onCompleted: intro = true

    Item {
        id: pill
        anchors {
            top: parent.top; bottom: parent.bottom
            left: bar.onLeft ? parent.left : undefined
            right: bar.onLeft ? undefined : parent.right
            topMargin: 16; bottomMargin: 16
            leftMargin: bar.onLeft ? (bar.intro ? 10 : -70) : 0
            rightMargin: bar.onLeft ? 0 : (bar.intro ? 10 : -70)
        }
        width: Theme.barThickness
        Behavior on anchors.leftMargin { NumberAnimation { duration: Theme.dur(650); easing.type: Easing.OutBack; easing.overshoot: 0.8 } }
        Behavior on anchors.rightMargin { NumberAnimation { duration: Theme.dur(650); easing.type: Easing.OutBack; easing.overshoot: 0.8 } }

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
                shadowHorizontalOffset: bar.onLeft ? 3 : -3
            }
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Theme.sheen }
                    GradientStop { position: 0.5; color: "transparent" }
                }
            }
        }

        // ── top: start, search, workspaces ───────────────────────────
        ColumnLayout {
            anchors { top: parent.top; topMargin: 10; horizontalCenter: parent.horizontalCenter }
            spacing: 8

            Item {
                id: startBtn
                Layout.preferredWidth: 44; Layout.preferredHeight: 44
                Layout.alignment: Qt.AlignHCenter
                readonly property bool on: UI.isOn("start", bar.screen)
                Rectangle { anchors.fill: parent; radius: 14; color: sm.containsMouse || startBtn.on ? Theme.hover : "transparent" }
                Grid {
                    anchors.centerIn: parent
                    columns: 2; spacing: 3
                    rotation: startBtn.on ? 90 : (sm.containsMouse ? 45 : 0)
                    Behavior on rotation { NumberAnimation { duration: Theme.dur(320); easing.type: Easing.OutBack } }
                    Repeater {
                        model: 4
                        Rectangle { required property int index; width: 9; height: 9; radius: 3; color: index === 0 ? Theme.accent : Theme.alpha(Theme.accent, 0.55 + index * 0.1) }
                    }
                }
                MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: UI.toggle("start", bar.screen) }
            }

            IconButton {
                visible: Settings.showSearch
                Layout.alignment: Qt.AlignHCenter
                icon: "edit-find-symbolic"; fallback: "⌕"; tooltip: "Search"
                size: 36; iconSize: 17
                onClicked: UI.show("start", bar.screen)
            }

            Column {
                visible: Settings.showWorkspaces
                Layout.alignment: Qt.AlignHCenter
                spacing: 6
                Repeater {
                    model: Backend.workspaces.filter(w => !bar.screen || !w.output || w.output === bar.screen.name)
                        .sort((a, b) => a.idx - b.idx)
                    delegate: Rectangle {
                        id: ws
                        required property var modelData
                        readonly property bool on: modelData.is_active === true
                        readonly property bool busy: modelData.active_window_id !== null && modelData.active_window_id !== undefined
                        anchors.horizontalCenter: parent ? parent.horizontalCenter : undefined
                        width: 10; height: on ? 28 : 10; radius: 5
                        color: on ? Theme.accent : (busy ? Theme.textDim : Theme.alpha(Theme.textDim, 0.35))
                        Behavior on height { NumberAnimation { duration: Theme.dur(260); easing.type: Easing.OutBack } }
                        Behavior on color { ColorAnimation { duration: Theme.dur(160) } }
                        MouseArea { anchors { fill: parent; margins: -6 } cursorShape: Qt.PointingHandCursor; onClicked: Backend.focusWorkspace(ws.modelData.idx) }
                    }
                }
                WheelHandler { onWheel: e => Backend.act(["niri-action", e.angleDelta.y > 0 ? "focus-workspace-up" : "focus-workspace-down"], false) }
            }
        }

        // ── centre: dock ─────────────────────────────────────────────
        Column {
            anchors.centerIn: parent
            spacing: 4
            Repeater {
                model: ScriptModel { values: Dock.build(bar.screen ? bar.screen.name : ""); objectProp: "key" }
                delegate: DockItem { required property var modelData; item: modelData }
            }
        }

        // ── bottom: media, clipboard, tray, keyboard, status, clock, bell ──
        ColumnLayout {
            anchors { bottom: parent.bottom; bottomMargin: 10; horizontalCenter: parent.horizontalCenter }
            spacing: 4

            IconButton {
                visible: Settings.showMedia && Media.hasPlayer
                Layout.alignment: Qt.AlignHCenter
                icon: Media.active && Media.active.isPlaying ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"
                fallback: Media.active && Media.active.isPlaying ? "⏸" : "▶"
                size: 34; iconSize: 16; active: true; filled: true
                tooltip: Media.active ? (Media.active.trackTitle || Media.active.identity) : ""
                onClicked: Media.playPause()
                onMiddleClicked: Media.next()
            }
            IconButton {
                visible: Settings.showClipboard
                Layout.alignment: Qt.AlignHCenter
                icon: "edit-paste-symbolic"; fallback: "📋"; tooltip: "Clipboard"
                size: 34; iconSize: 17
                active: UI.isOn("clipboard", bar.screen)
                onClicked: UI.toggle("clipboard", bar.screen)
            }
            Repeater {
                model: Settings.showTray ? SystemTray.items : []
                delegate: TrayItem { required property var modelData; tray_: modelData; Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 30; Layout.preferredHeight: 30 }
            }
            Rectangle {
                visible: Backend.keyboardLayouts.length > 1
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 38; Layout.preferredHeight: 28; radius: 9
                color: km.containsMouse ? Theme.hover : Theme.card
                border { width: 1; color: Theme.divider }
                Text { anchors.centerIn: parent; text: Backend.keyboardCode; color: Theme.text; font { pixelSize: 12; weight: Font.Bold } }
                MouseArea { id: km; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Backend.switchLayout("next"); onWheel: w => Backend.switchLayout(w.angleDelta.y > 0 ? "prev" : "next") }
            }

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 44
                Layout.preferredHeight: statusCol.implicitHeight + 14
                radius: 13
                color: UI.isOn("quick", bar.screen) || UI.isOn("wifi", bar.screen) || qm.containsMouse ? Theme.hover : "transparent"
                MouseArea { id: qm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: UI.toggle("quick", bar.screen); onWheel: w => Backend.stepVolume(w.angleDelta.y > 0 ? 3 : -3) }
                ColumnLayout {
                    id: statusCol
                    anchors.centerIn: parent
                    spacing: 8
                    Item {
                        Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 26; Layout.preferredHeight: 22
                        Glyph { anchors.centerIn: parent; name: Icons.wifi(Backend.wifi); fallback: "⌁"; size: 17 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: UI.toggle("wifi", bar.screen) }
                    }
                    Glyph { Layout.alignment: Qt.AlignHCenter; name: Icons.volume(Backend.volume, Backend.muted); fallback: Backend.muted ? "🔇" : "🔊"; size: 17 }
                    Glyph { visible: Backend.battery >= 0; Layout.alignment: Qt.AlignHCenter; name: Icons.battery(Backend.battery, Backend.charging); fallback: "▮"; size: 18; color: Icons.batteryColor(Backend.battery, Backend.charging) }
                    Text { visible: Backend.battery >= 0; Layout.alignment: Qt.AlignHCenter; text: Backend.battery; color: Theme.textDim; font.pixelSize: 10 }
                }
            }

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 44; Layout.preferredHeight: 50
                radius: 13
                color: UI.isOn("center", bar.screen) || cm.containsMouse ? Theme.hover : "transparent"
                Column {
                    anchors.centerIn: parent
                    spacing: -2
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: Qt.formatDateTime(Clock.date, Settings.clock24h ? "HH" : "h"); color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: Qt.formatDateTime(Clock.date, "mm"); color: Theme.textDim; font { pixelSize: 13; weight: Font.Medium } }
                }
                MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: UI.toggle("center", bar.screen) }
            }
            IconButton {
                Layout.alignment: Qt.AlignHCenter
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

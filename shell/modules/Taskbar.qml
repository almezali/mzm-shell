import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import qs.common
import qs.services

// Floating glass bar for the top or bottom edge:
// start · workspaces · dock (centred) · media · clipboard · tray · keyboard · status · clock · bell
BlurPanel {
    id: bar

    blurItem: pill
    blurRadius: 22
    blurEnabled: Theme.blurOn("bar")

    property bool intro: false
    readonly property bool atTop: Theme.edge === "top"

    anchors { left: true; right: true; top: atTop; bottom: !atTop }
    implicitHeight: 140
    exclusiveZone: Theme.barZone
    color: "transparent"
    mask: Region { item: pill }
    WlrLayershell.namespace: "mzm-shell:bar"
    Component.onCompleted: intro = true

    Item {
        id: pill
        anchors {
            left: parent.left; right: parent.right
            top: bar.atTop ? parent.top : undefined
            bottom: bar.atTop ? undefined : parent.bottom
            leftMargin: 16; rightMargin: 16
            topMargin: bar.atTop ? (bar.intro ? 10 : -70) : 0
            bottomMargin: bar.atTop ? 0 : (bar.intro ? 10 : -70)
        }
        height: Theme.barThickness
        Behavior on anchors.topMargin { NumberAnimation { duration: Theme.dur(650); easing.type: Easing.OutBack; easing.overshoot: 0.8 } }
        Behavior on anchors.bottomMargin { NumberAnimation { duration: Theme.dur(650); easing.type: Easing.OutBack; easing.overshoot: 0.8 } }

        // background in its own layer so tooltips outside the bar are never clipped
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
                shadowVerticalOffset: bar.atTop ? -3 : 3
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
            anchors.centerIn: parent
            spacing: 4
            Repeater {
                model: ScriptModel { values: Dock.build(bar.screen ? bar.screen.name : ""); objectProp: "key" }
                delegate: DockItem { required property var modelData; item: modelData }
            }
        }

        // ── right ────────────────────────────────────────────────────
        RowLayout {
            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
            spacing: 4

            // now playing (also what the multimedia keys control)
            Rectangle {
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
                model: Settings.showTray ? SystemTray.items : []
                delegate: TrayItem { required property var modelData; tray_: modelData; Layout.preferredWidth: 30; Layout.preferredHeight: 30 }
            }
            Rectangle {
                visible: Settings.showTray && SystemTray.items.values.length > 0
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
                Text { anchors.centerIn: parent; text: Backend.keyboardCode; color: Theme.text; font { pixelSize: 12; weight: Font.Bold } }
                MouseArea {
                    id: km
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Backend.switchLayout("next")
                    onWheel: w => Backend.switchLayout(w.angleDelta.y > 0 ? "prev" : "next")
                }
            }

            // status cluster: Wi-Fi opens the network list, the rest opens quick settings (wheel: volume)
            Rectangle {
                Layout.preferredHeight: 40
                Layout.preferredWidth: statusRow.implicitWidth + 22
                radius: 13
                color: UI.isOn("quick", bar.screen) || UI.isOn("wifi", bar.screen) || sm.containsMouse ? Theme.hover : "transparent"
                Behavior on color { ColorAnimation { duration: Theme.dur(140) } }
                MouseArea {
                    id: sm
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: UI.toggle("quick", bar.screen)
                    onWheel: w => Backend.stepVolume(w.angleDelta.y > 0 ? 3 : -3)
                }
                RowLayout {
                    id: statusRow
                    anchors.centerIn: parent
                    spacing: 11
                    Item {
                        Layout.preferredWidth: 22; Layout.preferredHeight: 28
                        Glyph { anchors.centerIn: parent; name: Icons.wifi(Backend.wifi); fallback: "⌁"; size: 17 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: UI.toggle("wifi", bar.screen) }
                    }
                    Glyph { name: Icons.volume(Backend.volume, Backend.muted); fallback: Backend.muted ? "🔇" : "🔊"; size: 17 }
                    RowLayout {
                        visible: Backend.battery >= 0
                        spacing: 4
                        Glyph { name: Icons.battery(Backend.battery, Backend.charging); fallback: "▮"; size: 18; color: Icons.batteryColor(Backend.battery, Backend.charging) }
                        Text { text: Backend.battery + "%"; color: Theme.text; font { pixelSize: 12; weight: Font.Medium } }
                    }
                }
            }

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

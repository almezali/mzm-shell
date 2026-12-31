import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services

Flyout {
    id: root

    align: "right"
    panelWidth: 400
    panelHeight: Math.min(col.implicitHeight + 40, (screen ? screen.height : 900) - 110)
    property bool scenesOpen: false
    onOpenChanged: {
        if (open && Backend.wifi.radio === "enabled") Backend.rescanWifi()
        if (!open) scenesOpen = false
    }

    readonly property var caps: Backend.diagnostics.capabilities || ({})
    readonly property var profiles: [
        { id: "power-saver", label: "Saver", icon: "battery-level-30-symbolic", fb: "🍃" },
        { id: "balanced", label: "Balanced", icon: "battery-level-60-symbolic", fb: "⚖" },
        { id: "performance", label: "Performance", icon: "speedometer-symbolic", fb: "⚡" }
    ]

    Flickable {
        id: scroller
        anchors { fill: parent; topMargin: 6; bottomMargin: 6 }
        contentWidth: width
        contentHeight: col.implicitHeight + 28
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick

    ColumnLayout {
        id: col
        x: 20; y: 14
        width: scroller.width - 40
        spacing: 14

        // header
        RowLayout {
            Layout.fillWidth: true
            ColumnLayout {
                spacing: 0
                Text { text: "Quick settings"; color: Theme.text; font { pixelSize: 19; weight: Font.Bold } }
                Text { text: "Up " + Theme.formatUptime(Backend.stats.uptime) + "  ·  load " + Backend.stats.load1.toFixed(2); color: Theme.textFaint; font.pixelSize: 11 }
            }
            Item { Layout.fillWidth: true }
            IconButton { icon: "preferences-desktop-wallpaper-symbolic"; fallback: "🖼"; tooltip: "Wallpapers"; size: 34; onClicked: UI.openSettings("wallpapers", root.screen) }
            IconButton { icon: "preferences-system-symbolic"; fallback: "⚙"; tooltip: "Settings"; size: 34; onClicked: UI.openSettings("appearance", root.screen) }
            Rectangle {
                visible: Backend.battery >= 0
                implicitWidth: batRow.implicitWidth + 20; implicitHeight: 32; radius: 16
                color: Theme.card
                border { width: 1; color: Theme.divider }
                RowLayout {
                    id: batRow
                    anchors.centerIn: parent
                    spacing: 6
                    Glyph { name: Icons.battery(Backend.battery, Backend.charging); fallback: "▮"; size: 18; color: Icons.batteryColor(Backend.battery, Backend.charging) }
                    Text { text: Backend.battery + "%" + (Backend.charging ? " ⚡" : ""); color: Theme.text; font { pixelSize: 12; weight: Font.DemiBold } }
                }
            }
        }

        // tiles
        GridLayout {
            Layout.fillWidth: true
            columns: 2
            rowSpacing: 8
            columnSpacing: 8

            QuickTile {
                icon: Icons.wifi(Backend.wifi); fallback: "⌁"
                title: "Wi-Fi"
                subtitle: Backend.wifi.radio === "unknown" ? "Unavailable"
                        : Backend.wifi.radio === "disabled" ? "Off"
                        : (Backend.wifi.connected ? Backend.wifi.connected.ssid : "Not connected")
                active: Backend.wifi.radio === "enabled"
                available: Backend.wifi.radio !== "unknown"
                expandable: Backend.wifi.radio !== "unknown"
                onClicked: Backend.toggleWifi()
                onMore: UI.show("wifi", root.screen)
                onRightClicked: UI.show("wifi", root.screen)
            }
            QuickTile {
                icon: "bluetooth-active-symbolic"; fallback: "ᛒ"
                title: "Bluetooth"
                subtitle: !Backend.bluetooth.available ? "Unavailable"
                        : Backend.bluetooth.powered ? (Backend.bluetooth.connected.length > 0 ? Backend.bluetooth.connected[0] : "On") : "Off"
                active: Backend.bluetooth.powered === true
                available: Backend.bluetooth.available
                onClicked: Backend.toggleBluetooth()
            }
            QuickTile {
                icon: "airplane-mode-symbolic"; fallback: "✈"
                title: "Airplane mode"
                subtitle: Backend.airplane ? "On" : "Off"
                active: Backend.airplane
                available: Backend.wifi.radio !== "unknown"
                onClicked: Backend.toggleAirplane()
            }
            QuickTile {
                icon: "night-light-symbolic"; fallback: "☾"
                title: "Night light"
                subtitle: root.caps.gammastep || root.caps.wlsunset ? (Backend.nightLight ? "On" : "Off") : "Install gammastep"
                active: Backend.nightLight
                available: root.caps.gammastep === true || root.caps.wlsunset === true
                onClicked: Backend.toggleNightLight()
            }
            QuickTile {
                icon: "notifications-disabled-symbolic"; fallback: "🔕"
                title: "Do not disturb"
                subtitle: UI.dnd ? "Notifications muted" : "Off"
                active: UI.dnd
                onClicked: UI.dnd = !UI.dnd
            }
            QuickTile {
                icon: "weather-clear-night-symbolic"; fallback: "◐"
                title: Theme.dark ? "Dark mode" : "Light mode"
                subtitle: "Tap to switch"
                active: Theme.dark
                onClicked: Settings.darkMode = !Settings.darkMode
            }
            QuickTile {
                icon: "my-caffeine-on-symbolic"; fallback: "☕"
                title: "Keep awake"
                subtitle: UI.caffeine ? "Screen will not sleep" : "Off"
                active: UI.caffeine
                onClicked: UI.caffeine = !UI.caffeine
            }
            QuickTile {
                icon: "camera-photo-symbolic"; fallback: "📷"
                title: Recorder.recording ? "Recording…" : "Capture"
                subtitle: Recorder.recording ? "Tap to stop" : "Screenshot, record, QR"
                active: Recorder.recording
                onClicked: { if (Recorder.recording) Recorder.stop(); else UI.show("capture", root.screen) }
            }
        }

        // scenes: a single line; tap to expand the list
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: scenesCol.implicitHeight + 14
            radius: Theme.radius
            color: Theme.card
            border { width: 1; color: Scenes.current !== "" ? Theme.accent : Theme.divider }
            clip: true
            Behavior on implicitHeight { NumberAnimation { duration: Theme.dur(200); easing.type: Easing.OutCubic } }
            ColumnLayout {
                id: scenesCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 7 }
                spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Glyph { name: "preferences-system-symbolic"; fallback: "✦"; size: 16; color: Scenes.current !== "" ? Theme.accent : Theme.textDim }
                    Text { text: "Scenes"; color: Theme.text; font { pixelSize: 13; weight: Font.Medium } }
                    Text {
                        Layout.fillWidth: true
                        text: Scenes.current !== "" ? "· " + (Scenes.byId(Scenes.current) ? Scenes.byId(Scenes.current).name : "") : "· none active"
                        color: Scenes.current !== "" ? Theme.accent : Theme.textFaint
                        font.pixelSize: 12; elide: Text.ElideRight
                    }
                    Text { text: "›"; color: Theme.textDim; font.pixelSize: 18; rotation: root.scenesOpen ? 90 : 0; Behavior on rotation { NumberAnimation { duration: Theme.dur(160) } } }
                }
                Flow {
                    visible: root.scenesOpen
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: Scenes.defs
                        delegate: Chip {
                            required property var modelData
                            text: modelData.name
                            selected: Scenes.current === modelData.id
                            implicitHeight: 28
                            onClicked: Scenes.toggleManual(modelData.id)
                        }
                    }
                }
            }
            MouseArea {
                x: 0; y: 0; width: parent.width; height: 40
                cursorShape: Qt.PointingHandCursor
                onClicked: root.scenesOpen = !root.scenesOpen
            }
        }

        // sliders
        GlassSlider {
            icon: Icons.volume(Backend.volume, Backend.muted)
            fallback: Backend.muted ? "🔇" : "🔊"
            value: Backend.muted ? 0 : Math.max(0, Backend.volume)
            visible: Backend.volume >= 0
            onMoved: v => { if (Backend.muted) Backend.toggleMute(); Backend.setVolume(v) }
            onIconClicked: Backend.toggleMute()
        }
        GlassSlider {
            icon: "display-brightness-symbolic"
            fallback: "☀"
            value: Math.max(0, Backend.brightness)
            visible: Backend.brightness >= 0
            from: 1
            onMoved: v => Backend.setBrightness(v)
        }

        Text {
            visible: Backend.ready && (Backend.volume < 0 || Backend.brightness < 0)
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: Theme.warning
            font.pixelSize: 11
            text: (Backend.volume < 0 ? "Audio unavailable (wpctl / PipeWire). " : "") + (Backend.brightness < 0 ? "No controllable backlight found. " : "") + "See Settings › System."
        }

        // keyboard layout
        RowLayout {
            visible: Backend.keyboardLayouts.length > 1
            Layout.fillWidth: true
            spacing: 6
            Glyph { name: "input-keyboard-symbolic"; fallback: "⌨"; size: 16; color: Theme.textDim }
            Repeater {
                model: Backend.keyboardLayouts
                delegate: Chip {
                    required property string modelData
                    required property int index
                    text: Backend.layoutCode(modelData)
                    selected: Backend.keyboardIndex === index
                    onClicked: Backend.switchLayout(index)
                }
            }
            Item { Layout.fillWidth: true }
        }

        // power profile
        RowLayout {
            visible: Backend.powerProfile !== ""
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: root.profiles
                delegate: Rectangle {
                    id: pr
                    required property var modelData
                    readonly property bool on: Backend.powerProfile === modelData.id
                    Layout.fillWidth: true
                    implicitHeight: 38; radius: 11
                    color: on ? Theme.accent : (pm.containsMouse ? Theme.cardHover : Theme.card)
                    border { width: 1; color: on ? "transparent" : Theme.divider }
                    Behavior on color { ColorAnimation { duration: Theme.dur(160) } }
                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6
                        Glyph { name: pr.modelData.icon; fallback: pr.modelData.fb; size: 15; color: pr.on ? Theme.onAccent : Theme.text }
                        Text { text: pr.modelData.label; color: pr.on ? Theme.onAccent : Theme.text; font { pixelSize: 12; weight: Font.Medium } }
                    }
                    MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; onClicked: Backend.setPowerProfile(pr.modelData.id) }
                }
            }
        }

        // appearance
        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.divider }
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Text { text: "Accent"; color: Theme.textDim; font.pixelSize: 12 }
            Repeater {
                model: Object.keys(Settings.accents)
                delegate: Rectangle {
                    required property string modelData
                    width: 24; height: 24; radius: 12
                    color: Settings.accents[modelData]
                    border { width: Settings.accentName === modelData ? 3 : 0; color: Theme.text }
                    scale: sw.containsMouse ? 1.18 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.dur(120); easing.type: Easing.OutBack } }
                    MouseArea { id: sw; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Settings.accentName = parent.modelData }
                }
            }
            Item { Layout.fillWidth: true }
            Rectangle {
                implicitWidth: rmLbl.implicitWidth + 20; implicitHeight: 28; radius: 14
                color: Settings.reduceMotion ? Theme.accent : (rmMa.containsMouse ? Theme.cardHover : Theme.card)
                Text { id: rmLbl; anchors.centerIn: parent; text: "Reduce motion"; color: Settings.reduceMotion ? Theme.onAccent : Theme.text; font.pixelSize: 11 }
                MouseArea { id: rmMa; anchors.fill: parent; hoverEnabled: true; onClicked: Settings.reduceMotion = !Settings.reduceMotion }
            }
        }
        Text {
            Layout.fillWidth: true
            text: "CPU " + Math.round(Backend.stats.cpu) + "%  ·  RAM " + Theme.formatBytes(Backend.stats.memUsed) + " / " + Theme.formatBytes(Backend.stats.memTotal)
                + (Backend.stats.temp !== null && Backend.stats.temp !== undefined ? "  ·  " + Math.round(Backend.stats.temp) + "°C" : "")
            color: Theme.textFaint
            font.pixelSize: 11
            elide: Text.ElideRight
        }
    }
    }
}

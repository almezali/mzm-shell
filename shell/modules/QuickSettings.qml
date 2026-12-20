import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services

Flyout {
    id: root

    property bool showNets: false
    property string pwSsid: ""
    property string pwError: ""

    align: "right"
    panelWidth: 400
    panelHeight: Math.min(col.implicitHeight + 40, (screen ? screen.height : 900) - 110)
    grabKeyboard: pwSsid !== ""
    onOpenChanged: {
        if (open) { if (Backend.wifi.radio === "enabled") Backend.rescanWifi() }
        else { showNets = false; pwSsid = ""; pwError = ""; pwInput.text = "" }
    }

    function tryConnect(net) {
        pwError = ""
        if (net.secure && !net.known) { pwSsid = net.ssid; pwInput.text = ""; Qt.callLater(() => pwInput.forceActiveFocus()) }
        else Backend.connectWifi(net.ssid)
    }
    function submitPassword() {
        if (pwInput.text.length < 8) { pwError = "Wi-Fi passwords have at least 8 characters"; return }
        const ssid = pwSsid
        Backend.connectWifi(ssid, pwInput.text)
        pwSsid = ""; pwInput.text = ""; pwError = ""
    }
    Connections {
        target: Backend
        function onWifiFailed(ssid, message) {
            root.showNets = true
            root.pwSsid = ssid
            root.pwError = /secret|password|auth|key/i.test(message) ? "Wrong or missing password" : message
            Qt.callLater(() => pwInput.forceActiveFocus())
        }
    }

    readonly property var caps: Backend.diagnostics.capabilities || ({})
    readonly property var profiles: [
        { id: "power-saver", label: "Saver", icon: "battery-level-30-symbolic", fb: "🍃" },
        { id: "balanced", label: "Balanced", icon: "battery-level-60-symbolic", fb: "⚖" },
        { id: "performance", label: "Performance", icon: "speedometer-symbolic", fb: "⚡" }
    ]

    ColumnLayout {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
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
                expandable: Backend.wifi.radio === "enabled"
                expanded: root.showNets
                onClicked: Backend.toggleWifi()
                onMore: root.showNets = !root.showNets
                onRightClicked: root.showNets = !root.showNets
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
        }

        // wi-fi networks
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: root.showNets ? Math.min(netCol.implicitHeight + 16, 330) : 0
            visible: Layout.preferredHeight > 1
            clip: true
            radius: Theme.radius
            color: Theme.card
            border { width: 1; color: Theme.divider }
            Behavior on Layout.preferredHeight { NumberAnimation { duration: Theme.dur(260); easing.type: Easing.OutCubic } }
            ColumnLayout {
                id: netCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                spacing: 2

                // password prompt
                Rectangle {
                    visible: root.pwSsid !== ""
                    Layout.fillWidth: true
                    implicitHeight: pwCol.implicitHeight + 20
                    radius: 10
                    color: Theme.alpha(Theme.accent, 0.14)
                    border { width: 1; color: Theme.alpha(Theme.accent, 0.5) }
                    ColumnLayout {
                        id: pwCol
                        anchors { fill: parent; margins: 10 }
                        spacing: 8
                        Text { text: "Password for “" + root.pwSsid + "”"; color: Theme.text; font { pixelSize: 13; weight: Font.DemiBold } elide: Text.ElideRight; Layout.fillWidth: true }
                        Rectangle {
                            Layout.fillWidth: true; implicitHeight: 36; radius: 9
                            color: Theme.card
                            border { width: 1.5; color: pwInput.activeFocus ? Theme.accent : Theme.divider }
                            TextInput {
                                id: pwInput
                                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                verticalAlignment: TextInput.AlignVCenter
                                echoMode: TextInput.Password
                                color: Theme.text
                                font.pixelSize: 14
                                clip: true
                                onAccepted: root.submitPassword()
                                Keys.onEscapePressed: { root.pwSsid = ""; text = "" }
                            }
                        }
                        Text { visible: root.pwError !== ""; text: root.pwError; color: Theme.danger; font.pixelSize: 11; wrapMode: Text.Wrap; Layout.fillWidth: true }
                        RowLayout {
                            spacing: 8
                            Item { Layout.fillWidth: true }
                            Chip { text: "Cancel"; onClicked: { root.pwSsid = ""; root.pwError = ""; pwInput.text = "" } }
                            Chip { text: "Connect"; selected: true; onClicked: root.submitPassword() }
                        }
                    }
                }

                Repeater {
                    model: Backend.wifi.networks
                    delegate: Rectangle {
                        id: net
                        required property var modelData
                        readonly property bool busy: Backend.connectingSsid === modelData.ssid
                        Layout.fillWidth: true
                        implicitHeight: 40; radius: 9
                        color: nm.containsMouse ? Theme.hover : "transparent"
                        RowLayout {
                            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                            spacing: 10
                            Glyph {
                                name: "network-wireless-signal-" + (net.modelData.signal >= 75 ? "excellent" : net.modelData.signal >= 50 ? "good" : net.modelData.signal >= 25 ? "ok" : "weak") + "-symbolic"
                                fallback: "⌁"; size: 16
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                Text { text: net.modelData.ssid; color: Theme.text; font { pixelSize: 13; weight: net.modelData.active ? Font.DemiBold : Font.Normal } Layout.fillWidth: true; elide: Text.ElideRight }
                                Text {
                                    visible: net.busy || net.modelData.known || net.modelData.active
                                    text: net.busy ? "Connecting…" : (net.modelData.active ? "Connected" : "Saved")
                                    color: net.busy ? Theme.accent : Theme.textFaint; font.pixelSize: 10
                                }
                            }
                            Text { visible: net.modelData.secure; text: "🔒"; font.pixelSize: 11; opacity: 0.7 }
                            Text { visible: net.modelData.active; text: "✓"; color: Theme.accent; font { pixelSize: 15; weight: Font.Bold } }
                            Rectangle {
                                visible: net.modelData.known && !net.modelData.active && (nm.containsMouse || fm.containsMouse)
                                implicitWidth: forgetTxt.implicitWidth + 14; implicitHeight: 22; radius: 11
                                color: fm.containsMouse ? Theme.alpha(Theme.danger, 0.3) : Theme.card
                                Text { id: forgetTxt; anchors.centerIn: parent; text: "Forget"; color: Theme.danger; font.pixelSize: 10 }
                                MouseArea { id: fm; anchors.fill: parent; hoverEnabled: true; onClicked: Backend.forgetWifi(net.modelData.ssid) }
                            }
                        }
                        MouseArea { id: nm; anchors.fill: parent; hoverEnabled: true; z: -1; enabled: !net.modelData.active && !net.busy; cursorShape: Qt.PointingHandCursor; onClicked: root.tryConnect(net.modelData) }
                    }
                }
                Text {
                    visible: Backend.wifi.networks.length === 0
                    text: Backend.wifi.radio === "enabled" ? "Scanning… no networks yet" : "Turn Wi-Fi on to see networks"
                    color: Theme.textFaint; font.pixelSize: 12
                    Layout.margins: 8
                }
            }
        }
        Rectangle {
            visible: Backend.wifi.radio === "enabled"
            Layout.alignment: Qt.AlignLeft
            Layout.topMargin: -6
            implicitWidth: chipTxt.implicitWidth + 22; implicitHeight: 26; radius: 13
            color: chipMa.containsMouse ? Theme.hover : "transparent"
            Text { id: chipTxt; anchors.centerIn: parent; text: (root.showNets ? "Hide networks  ▴" : "Wi-Fi networks  ▾"); color: Theme.textDim; font.pixelSize: 12 }
            MouseArea { id: chipMa; anchors.fill: parent; hoverEnabled: true; onClicked: root.showNets = !root.showNets }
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

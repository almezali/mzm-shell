import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.services

// Wi-Fi: live network list, one-click connect, inline password, hidden networks.
Flyout {
    id: root

    property string expanded: ""        // ssid whose details / password field is open
    property string error: ""
    property bool showHidden: false
    readonly property bool on: Backend.wifi.radio === "enabled"

    align: "right"
    panelWidth: 400
    panelHeight: Math.min(col.implicitHeight + 38, (screen ? screen.height : 900) - 110)
    grabKeyboard: expanded !== "" || showHidden

    onOpenChanged: {
        if (open) { expanded = ""; error = ""; showHidden = false; if (on) Backend.rescanWifi() }
    }

    function activate(n) {
        error = ""
        if (n.active) { expanded = expanded === n.ssid ? "" : n.ssid; return }
        if (n.enterprise) { error = "“" + n.ssid + "” is a company/school (802.1X) network — set it up in the advanced editor."; return }
        if (n.secure && !n.known) { expanded = expanded === n.ssid ? "" : n.ssid; return }
        expanded = ""
        Backend.connectWifi(n.ssid)
    }

    Timer { interval: 3500; repeat: true; running: root.open && root.on; onTriggered: Backend.refresh() }
    Timer { interval: 15000; repeat: true; running: root.open && root.on; onTriggered: Backend.rescanWifi() }
    Connections {
        target: Backend
        function onWifiFailed(ssid, message) {
            root.error = /secret|password|auth|key|802-11/i.test(message) ? "Wrong or missing password for “" + ssid + "”" : message
            if (!root.showHidden) root.expanded = ssid
        }
        function onWifiChanged() {
            if (root.expanded !== "" && Backend.wifi.connected && Backend.wifi.connected.ssid === root.expanded) { root.expanded = ""; root.error = "" }
        }
    }

    ColumnLayout {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 18 }
        spacing: 12

        // header
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Glyph { name: Icons.wifi(Backend.wifi); fallback: "⌁"; size: 22; color: root.on ? Theme.accent : Theme.textDim }
            ColumnLayout {
                spacing: 0
                Text { text: "Wi-Fi"; color: Theme.text; font { pixelSize: 19; weight: Font.Bold } }
                Text {
                    text: !root.on ? "Off" : (Backend.scanning ? "Searching for networks…" : (Backend.wifi.connected ? "Connected to " + Backend.wifi.connected.ssid : Backend.wifi.networks.length + " networks found"))
                    color: Theme.textFaint; font.pixelSize: 11
                    elide: Text.ElideRight; Layout.maximumWidth: 220
                }
            }
            Item { Layout.fillWidth: true }
            IconButton {
                visible: root.on
                icon: "view-refresh-symbolic"; fallback: "↻"; tooltip: "Scan"
                size: 34; iconSize: 17
                rotation: Backend.scanning ? 360 : 0
                Behavior on rotation { enabled: Backend.scanning; NumberAnimation { duration: Theme.dur(900); easing.type: Easing.InOutQuad } }
                onClicked: Backend.rescanWifi()
            }
            Rectangle {
                implicitWidth: 46; implicitHeight: 26; radius: 13
                color: root.on ? Theme.accent : Theme.card
                border { width: 1; color: root.on ? "transparent" : Theme.stroke }
                Behavior on color { ColorAnimation { duration: Theme.dur(160) } }
                Rectangle {
                    width: 20; height: 20; radius: 10; y: 3
                    x: root.on ? parent.width - width - 3 : 3
                    color: root.on ? Theme.onAccent : Theme.textDim
                    Behavior on x { NumberAnimation { duration: Theme.dur(200); easing.type: Easing.OutBack } }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Backend.toggleWifi() }
            }
        }

        // errors
        Rectangle {
            visible: root.error !== ""
            Layout.fillWidth: true
            implicitHeight: errText.implicitHeight + 16
            radius: 10
            color: Theme.alpha(Theme.danger, 0.16)
            border { width: 1; color: Theme.alpha(Theme.danger, 0.5) }
            Text { id: errText; anchors { fill: parent; margins: 8 } text: root.error; color: Theme.text; font.pixelSize: 12; wrapMode: Text.Wrap }
        }

        // Wi-Fi off
        ColumnLayout {
            visible: !root.on
            Layout.fillWidth: true
            Layout.topMargin: 20; Layout.bottomMargin: 20
            spacing: 8
            Text { Layout.alignment: Qt.AlignHCenter; text: "📴"; font.pixelSize: 34 }
            Text { Layout.alignment: Qt.AlignHCenter; text: Backend.wifi.radio === "unknown" ? "NetworkManager (nmcli) was not found" : "Wi-Fi is turned off"; color: Theme.textDim; font.pixelSize: 13 }
            Chip { visible: Backend.wifi.radio === "disabled"; Layout.alignment: Qt.AlignHCenter; text: "Turn on Wi-Fi"; selected: true; onClicked: Backend.toggleWifi() }
        }

        // networks
        ListView {
            id: list
            visible: root.on
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 340)
            clip: true
            spacing: 4
            boundsBehavior: Flickable.StopAtBounds
            model: ScriptModel { values: Backend.wifi.networks; objectProp: "ssid" }
            displaced: Transition { NumberAnimation { properties: "y"; duration: Theme.dur(240); easing.type: Easing.OutCubic } }
            add: Transition { NumberAnimation { properties: "opacity"; from: 0; to: 1; duration: Theme.dur(220) } }

            delegate: Item {
                id: row
                required property var modelData
                readonly property bool open: root.expanded === modelData.ssid
                readonly property bool busy: Backend.connectingSsid === modelData.ssid
                width: ListView.view.width
                height: 54 + (open ? extra.implicitHeight + 10 : 0)
                clip: true
                Behavior on height { NumberAnimation { duration: Theme.dur(220); easing.type: Easing.OutCubic } }

                Rectangle {
                    anchors.fill: parent
                    radius: 12
                    color: modelData.active ? Theme.alpha(Theme.accent, 0.16) : (rm.containsMouse ? Theme.cardHover : Theme.card)
                    border { width: modelData.active ? 1.5 : 1; color: modelData.active ? Theme.accent : Theme.divider }
                    Behavior on color { ColorAnimation { duration: Theme.dur(120) } }
                }
                MouseArea { id: rm; x: 0; y: 0; width: parent.width; height: 54; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.activate(row.modelData) }

                RowLayout {
                    x: 14; y: 0; width: parent.width - 28; height: 54
                    spacing: 12
                    Glyph {
                        name: "network-wireless-signal-" + (row.modelData.signal >= 75 ? "excellent" : row.modelData.signal >= 50 ? "good" : row.modelData.signal >= 25 ? "ok" : "weak") + "-symbolic"
                        fallback: "⌁"; size: 20
                        color: row.modelData.active ? Theme.accent : Theme.text
                    }
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 0
                        Text { text: row.modelData.ssid; color: Theme.text; font { pixelSize: 14; weight: row.modelData.active ? Font.DemiBold : Font.Medium } elide: Text.ElideRight; Layout.fillWidth: true }
                        Text {
                            text: row.busy ? "Connecting…" : (row.modelData.active ? "Connected" : (row.modelData.enterprise ? "Enterprise (802.1X)" : (row.modelData.known ? "Saved" : (row.modelData.secure ? "Secured · enter password" : "Open network"))))
                                  + (row.busy ? "" : "  ·  " + row.modelData.signal + "%")
                            color: row.busy ? Theme.accent : Theme.textFaint; font.pixelSize: 11
                            SequentialAnimation on opacity {
                                running: row.busy; loops: Animation.Infinite
                                NumberAnimation { to: 0.35; duration: 600 } NumberAnimation { to: 1; duration: 600 }
                            }
                        }
                    }
                    Text { visible: row.modelData.secure && !row.modelData.active; text: "🔒"; font.pixelSize: 13; opacity: 0.65 }
                    Text { visible: row.modelData.active; text: "✓"; color: Theme.accent; font { pixelSize: 17; weight: Font.Bold } }
                }

                // expanded area: password form or connection actions
                ColumnLayout {
                    id: extra
                    x: 14; y: 58; width: parent.width - 28
                    spacing: 8
                    visible: row.open

                    // actions for the connected network
                    RowLayout {
                        visible: row.modelData.active
                        spacing: 8
                        Chip { text: "Disconnect"; onClicked: { root.expanded = ""; Backend.disconnectWifi(row.modelData.ssid) } }
                        Chip { text: "Forget"; danger: true; onClicked: { root.expanded = ""; Backend.forgetWifi(row.modelData.ssid) } }
                        Item { Layout.fillWidth: true }
                    }

                    // password form for new secured networks
                    ColumnLayout {
                        visible: !row.modelData.active
                        Layout.fillWidth: true
                        spacing: 8
                        Rectangle {
                            Layout.fillWidth: true; implicitHeight: 38; radius: 10
                            color: Theme.dark ? "#22000000" : "#10000000"
                            border { width: 1.5; color: pw.activeFocus ? Theme.accent : Theme.divider }
                            RowLayout {
                                anchors { fill: parent; leftMargin: 12; rightMargin: 8 }
                                TextInput {
                                    id: pw
                                    Layout.fillWidth: true
                                    echoMode: reveal.checked ? TextInput.Normal : TextInput.Password
                                    color: Theme.text; font.pixelSize: 14; clip: true
                                    selectByMouse: true
                                    onVisibleChanged: if (visible) { text = ""; Qt.callLater(forceActiveFocus) }
                                    onAccepted: connectBtn.go()
                                    Keys.onEscapePressed: root.expanded = ""
                                }
                                Rectangle {
                                    id: reveal
                                    property bool checked: false
                                    width: 28; height: 28; radius: 14
                                    color: rv.containsMouse ? Theme.hover : "transparent"
                                    Text { anchors.centerIn: parent; text: reveal.checked ? "🙈" : "👁"; font.pixelSize: 14 }
                                    MouseArea { id: rv; anchors.fill: parent; hoverEnabled: true; onClicked: reveal.checked = !reveal.checked }
                                }
                            }
                        }
                        RowLayout {
                            spacing: 8
                            Item { Layout.fillWidth: true }
                            Chip { text: "Cancel"; onClicked: root.expanded = "" }
                            Chip {
                                id: connectBtn
                                text: "Connect"; selected: true
                                function go() {
                                    if (pw.text.length < 8) { root.error = "Wi-Fi passwords have at least 8 characters"; return }
                                    root.error = ""
                                    Backend.connectWifi(row.modelData.ssid, pw.text)
                                }
                                onClicked: go()
                            }
                        }
                    }
                }
            }
        }

        Text {
            visible: root.on && Backend.wifi.networks.length === 0
            Layout.alignment: Qt.AlignHCenter
            text: Backend.scanning ? "Looking for networks…" : "No networks found — try scanning again"
            color: Theme.textFaint; font.pixelSize: 12
        }

        // hidden network
        ColumnLayout {
            visible: root.on && root.showHidden
            Layout.fillWidth: true
            spacing: 8
            Text { text: "Join a hidden network"; color: Theme.text; font { pixelSize: 13; weight: Font.DemiBold } }
            Rectangle {
                Layout.fillWidth: true; implicitHeight: 38; radius: 10; color: Theme.card
                border { width: 1.5; color: hiddenSsid.activeFocus ? Theme.accent : Theme.divider }
                TextInput { id: hiddenSsid; anchors { fill: parent; leftMargin: 12; rightMargin: 12 } verticalAlignment: TextInput.AlignVCenter; color: Theme.text; font.pixelSize: 14; clip: true
                    Text { visible: hiddenSsid.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "Network name (SSID)"; color: Theme.textFaint; font.pixelSize: 13 } }
            }
            Rectangle {
                Layout.fillWidth: true; implicitHeight: 38; radius: 10; color: Theme.card
                border { width: 1.5; color: hiddenPw.activeFocus ? Theme.accent : Theme.divider }
                TextInput { id: hiddenPw; anchors { fill: parent; leftMargin: 12; rightMargin: 12 } verticalAlignment: TextInput.AlignVCenter; echoMode: TextInput.Password; color: Theme.text; font.pixelSize: 14; clip: true
                    onAccepted: hiddenGo.clicked()
                    Text { visible: hiddenPw.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "Password (leave empty if open)"; color: Theme.textFaint; font.pixelSize: 13 } }
            }
            RowLayout {
                Item { Layout.fillWidth: true }
                Chip { text: "Cancel"; onClicked: root.showHidden = false }
                Chip { id: hiddenGo; text: "Connect"; selected: true; onClicked: { if (hiddenSsid.text.trim() !== "") { Backend.connectHidden(hiddenSsid.text.trim(), hiddenPw.text); root.showHidden = false; hiddenSsid.text = ""; hiddenPw.text = "" } } }
            }
        }

        // footer
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Chip { visible: root.on && !root.showHidden; text: "Hidden network…"; onClicked: { root.showHidden = true; Qt.callLater(() => hiddenSsid.forceActiveFocus()) } }
            Item { Layout.fillWidth: true }
            Chip { text: "Network settings"; onClicked: UI.openSettings("network", root.screen) }
        }
    }
}

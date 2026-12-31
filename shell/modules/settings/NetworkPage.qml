import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services

Flickable {
    id: page

    property var info: ({ connections: [], editor: false })
    property var devices: []
    property string pwSsid: ""
    property string pwError: ""
    contentHeight: col.implicitHeight + 8
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    function loadInfo() { Backend.call(["network-info"], r => { if (r && r.connections) info = r }) }
    function loadBt() { Backend.call(["bluetooth-devices"], r => { if (Array.isArray(r)) devices = r }) }
    function connectNet(n) {
        pwError = ""
        if (n.secure && !n.known) { pwSsid = n.ssid; pwInput.text = ""; Qt.callLater(() => pwInput.forceActiveFocus()) }
        else Backend.connectWifi(n.ssid)
    }
    function submit() {
        if (pwInput.text.length < 8) { pwError = "Wi-Fi passwords have at least 8 characters"; return }
        Backend.connectWifi(pwSsid, pwInput.text)
        pwSsid = ""; pwInput.text = ""; pwError = ""
        refreshTimer.restart()
    }
    function btToggle(d) {
        Backend.call([d.connected ? "bluetooth-disconnect" : "bluetooth-connect", d.mac], r => {
            if (r && r.ok === false) Backend.actionFailed(String(r.error))
            loadBt()
        })
    }

    property var vpns: []
    property bool hotspotOn: false
    property var phone: ({ available: true, devices: [] })
    function loadVpn() {
        Backend.call(["vpn-list"], r => { if (Array.isArray(r)) vpns = r })
        Backend.call(["hotspot-status"], r => { if (r) hotspotOn = r.active === true })
        Backend.call(["kdeconnect-devices"], r => { if (r && r.devices) phone = r })
    }
    Component.onCompleted: { loadInfo(); loadBt(); loadVpn(); Backend.rescanWifi() }
    Timer { id: refreshTimer; interval: 4000; onTriggered: page.loadInfo() }
    Timer { interval: 10000; repeat: true; running: true; onTriggered: page.loadInfo() }
    Connections {
        target: Backend
        function onWifiFailed(ssid, message) {
            page.pwSsid = ssid
            page.pwError = /secret|password|auth|key/i.test(message) ? "Wrong or missing password" : message
        }
    }

    ColumnLayout {
        id: col
        width: page.width
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            Text { text: "Network"; color: Theme.text; font { pixelSize: 22; weight: Font.Bold } Layout.fillWidth: true }
            Chip { text: "Advanced editor"; visible: page.info.editor; onClicked: Backend.run("nm-connection-editor") }
        }

        // active connections
        Repeater {
            model: page.info.connections
            delegate: Rectangle {
                id: conn
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: cc.implicitHeight + 24
                radius: Theme.radius
                color: Theme.card
                border { width: 1; color: Theme.divider }
                ColumnLayout {
                    id: cc
                    anchors { fill: parent; margins: 12 }
                    spacing: 4
                    RowLayout {
                        spacing: 10
                        Glyph { name: conn.modelData.type.indexOf("wireless") >= 0 ? "network-wireless-symbolic" : "network-wired-symbolic"; fallback: "⌁"; size: 20; color: Theme.accent }
                        Text { text: conn.modelData.name; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } Layout.fillWidth: true; elide: Text.ElideRight }
                        Text { text: conn.modelData.device; color: Theme.textFaint; font.pixelSize: 11 }
                    }
                    GridLayout {
                        columns: 2; columnSpacing: 12; rowSpacing: 2
                        Text { text: "IP address"; color: Theme.textFaint; font.pixelSize: 11 }
                        Text { text: conn.modelData.ip || "—"; color: Theme.text; font.pixelSize: 12 }
                        Text { text: "Gateway"; color: Theme.textFaint; font.pixelSize: 11 }
                        Text { text: conn.modelData.gateway || "—"; color: Theme.text; font.pixelSize: 12 }
                        Text { text: "DNS"; color: Theme.textFaint; font.pixelSize: 11 }
                        Text { text: conn.modelData.dns || "—"; color: Theme.text; font.pixelSize: 12 }
                        Text { text: "MAC"; color: Theme.textFaint; font.pixelSize: 11 }
                        Text { text: conn.modelData.mac || "—"; color: Theme.text; font.pixelSize: 12 }
                    }
                }
            }
        }
        Text { visible: page.info.connections.length === 0; text: "Not connected to any network"; color: Theme.textFaint; font.pixelSize: 12 }

        SwitchRow { title: "Wi-Fi"; checked: Backend.wifi.radio === "enabled"; onToggled: Backend.toggleWifi() }
        SwitchRow { title: "Bluetooth"; checked: Backend.bluetooth.powered === true; onToggled: Backend.toggleBluetooth() }
        SwitchRow { title: "Airplane mode"; description: "Turns off Wi-Fi and Bluetooth"; checked: Backend.airplane; onToggled: Backend.toggleAirplane() }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        RowLayout {
            Layout.fillWidth: true
            Text { text: "Wi-Fi networks"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } Layout.fillWidth: true }
            Chip { text: "Rescan"; onClicked: Backend.rescanWifi() }
        }

        Rectangle {
            visible: page.pwSsid !== ""
            Layout.fillWidth: true
            implicitHeight: pw.implicitHeight + 24
            radius: 12
            color: Theme.alpha(Theme.accent, 0.14)
            border { width: 1; color: Theme.alpha(Theme.accent, 0.5) }
            ColumnLayout {
                id: pw
                anchors { fill: parent; margins: 12 }
                spacing: 8
                Text { text: "Password for “" + page.pwSsid + "”"; color: Theme.text; font { pixelSize: 13; weight: Font.DemiBold } }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 38; radius: 9; color: Theme.card
                    border { width: 1.5; color: pwInput.activeFocus ? Theme.accent : Theme.divider }
                    TextInput {
                        id: pwInput
                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                        verticalAlignment: TextInput.AlignVCenter
                        echoMode: TextInput.Password
                        color: Theme.text; font.pixelSize: 14; clip: true
                        onAccepted: page.submit()
                    }
                }
                Text { visible: page.pwError !== ""; text: page.pwError; color: Theme.danger; font.pixelSize: 11 }
                RowLayout {
                    Item { Layout.fillWidth: true }
                    Chip { text: "Cancel"; onClicked: { page.pwSsid = ""; page.pwError = ""; pwInput.text = "" } }
                    Chip { text: "Connect"; selected: true; onClicked: page.submit() }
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
                implicitHeight: 46; radius: 10
                color: nm.containsMouse ? Theme.cardHover : Theme.card
                border { width: modelData.active ? 2 : 1; color: modelData.active ? Theme.accent : Theme.divider }
                RowLayout {
                    anchors { fill: parent; leftMargin: 12; rightMargin: 10 }
                    spacing: 10
                    Glyph {
                        name: "network-wireless-signal-" + (net.modelData.signal >= 75 ? "excellent" : net.modelData.signal >= 50 ? "good" : net.modelData.signal >= 25 ? "ok" : "weak") + "-symbolic"
                        fallback: "⌁"; size: 18
                    }
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 0
                        Text { text: net.modelData.ssid; color: Theme.text; font { pixelSize: 13; weight: Font.Medium } elide: Text.ElideRight; Layout.fillWidth: true }
                        Text { text: net.busy ? "Connecting…" : (net.modelData.active ? "Connected" : (net.modelData.known ? "Saved" : (net.modelData.secure ? "Secured" : "Open"))) + "  ·  " + net.modelData.signal + "%"; color: net.busy ? Theme.accent : Theme.textFaint; font.pixelSize: 10 }
                    }
                    Text { visible: net.modelData.secure; text: "🔒"; font.pixelSize: 12; opacity: 0.7 }
                    Chip { visible: net.modelData.known && !net.modelData.active; text: "Forget"; danger: true; implicitHeight: 26; onClicked: Backend.forgetWifi(net.modelData.ssid) }
                    Chip { visible: !net.modelData.active; text: "Connect"; implicitHeight: 26; onClicked: page.connectNet(net.modelData) }
                }
                MouseArea { id: nm; anchors.fill: parent; hoverEnabled: true; z: -1 }
            }
        }
        Text { visible: Backend.wifi.networks.length === 0; text: Backend.wifi.radio === "enabled" ? "Scanning…" : "Turn Wi-Fi on to see networks"; color: Theme.textFaint; font.pixelSize: 12 }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        RowLayout {
            Layout.fillWidth: true
            Text { text: "Bluetooth devices"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } Layout.fillWidth: true }
            Chip { text: "Refresh"; onClicked: page.loadBt() }
        }
        Repeater {
            model: page.devices
            delegate: Rectangle {
                id: dev
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: 44; radius: 10
                color: Theme.card
                border { width: modelData.connected ? 2 : 1; color: modelData.connected ? Theme.accent : Theme.divider }
                RowLayout {
                    anchors { fill: parent; leftMargin: 12; rightMargin: 10 }
                    Glyph { name: "bluetooth-active-symbolic"; fallback: "ᛒ"; size: 17 }
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 0
                        Text { text: dev.modelData.name; color: Theme.text; font { pixelSize: 13; weight: Font.Medium } elide: Text.ElideRight; Layout.fillWidth: true }
                        Text { text: dev.modelData.connected ? "Connected" : (dev.modelData.paired ? "Paired" : "Not paired"); color: Theme.textFaint; font.pixelSize: 10 }
                    }
                    Chip { text: dev.modelData.connected ? "Disconnect" : "Connect"; implicitHeight: 26; onClicked: page.btToggle(dev.modelData) }
                }
            }
        }
        Text { visible: page.devices.length === 0; text: Backend.bluetooth.available ? "No paired devices" : "Bluetooth is not available"; color: Theme.textFaint; font.pixelSize: 12 }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        RowLayout {
            Layout.fillWidth: true
            Text { text: "VPN"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } Layout.fillWidth: true }
            Chip { text: "Refresh"; onClicked: page.loadVpn() }
        }
        Repeater {
            model: page.vpns
            delegate: Rectangle {
                id: vp
                required property var modelData
                Layout.fillWidth: true; implicitHeight: 44; radius: 10; color: Theme.card
                border { width: modelData.active ? 2 : 1; color: modelData.active ? Theme.accent : Theme.divider }
                RowLayout {
                    anchors { fill: parent; leftMargin: 12; rightMargin: 10 }
                    ColumnLayout { Layout.fillWidth: true; spacing: 0
                        Text { text: vp.modelData.name; color: Theme.text; font { pixelSize: 13; weight: Font.Medium } }
                        Text { text: vp.modelData.type + (vp.modelData.active ? " — connected" : ""); color: Theme.textFaint; font.pixelSize: 10 } }
                    Chip { text: vp.modelData.active ? "Disconnect" : "Connect"; selected: !vp.modelData.active; implicitHeight: 26
                           onClicked: Backend.call(["vpn-toggle", vp.modelData.name], r => { if (r && r.ok === false) Backend.actionFailed(String(r.error)); page.loadVpn() }) }
                }
            }
        }
        Text { visible: page.vpns.length === 0; text: "No VPN connections in NetworkManager (import one in the advanced editor)."; color: Theme.textFaint; font.pixelSize: 11; wrapMode: Text.Wrap; Layout.fillWidth: true }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        Text { text: "Wi-Fi hotspot"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } }
        SwitchRow {
            title: "Share this connection"; description: "Creates a hotspot from your Wi-Fi card (password: 8+ characters)"
            checked: page.hotspotOn
            onToggled: {
                if (page.hotspotOn) Backend.call(["hotspot", "off"], r => page.loadVpn())
                else if (hsPass.text.length >= 8) Backend.call(["hotspot", "on", hsName.text || "mzm-hotspot", hsPass.text], r => { if (r && r.ok === false) Backend.actionFailed(String(r.error)); page.loadVpn() })
                else Backend.actionFailed("Type a hotspot password first (8+ characters)")
            }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            Rectangle { Layout.fillWidth: true; implicitHeight: 34; radius: 9; color: Theme.card; border { width: 1; color: hsName.activeFocus ? Theme.accent : Theme.divider }
                TextInput { id: hsName; anchors { fill: parent; leftMargin: 10; rightMargin: 10 } verticalAlignment: TextInput.AlignVCenter; color: Theme.text; font.pixelSize: 12; clip: true; text: "mzm-hotspot" } }
            Rectangle { Layout.fillWidth: true; implicitHeight: 34; radius: 9; color: Theme.card; border { width: 1; color: hsPass.activeFocus ? Theme.accent : Theme.divider }
                TextInput { id: hsPass; anchors { fill: parent; leftMargin: 10; rightMargin: 10 } verticalAlignment: TextInput.AlignVCenter; color: Theme.text; font.pixelSize: 12; clip: true; echoMode: TextInput.Password
                    Text { visible: hsPass.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "Password"; color: Theme.textFaint; font.pixelSize: 12 } } }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        Text { text: "Phone (KDE Connect)"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } }
        Text { visible: !page.phone.available; text: "Install kdeconnect to see your phone here."; color: Theme.textFaint; font.pixelSize: 11 }
        Repeater {
            model: page.phone.devices
            delegate: Rectangle {
                id: ph
                required property var modelData
                Layout.fillWidth: true; implicitHeight: 48; radius: 10; color: Theme.card
                border { width: 1; color: Theme.divider }
                RowLayout {
                    anchors { fill: parent; leftMargin: 12; rightMargin: 8 }
                    Glyph { name: "smartphone-symbolic"; fallback: "📱"; size: 20; color: Theme.accent }
                    ColumnLayout { Layout.fillWidth: true; spacing: 0
                        Text { text: ph.modelData.name; color: Theme.text; font { pixelSize: 13; weight: Font.Medium } }
                        Text { visible: ph.modelData.battery !== null && ph.modelData.battery !== undefined; text: "Battery " + ph.modelData.battery + " %"; color: Theme.textFaint; font.pixelSize: 10 } }
                    Chip { text: "Ping"; implicitHeight: 26; onClicked: Backend.act(["kdeconnect-ping", ph.modelData.id]) }
                    Chip { text: "Send file…"; implicitHeight: 26; onClicked: Backend.call(["pick", "image"], r => { if (r && r.ok) Backend.act(["kdeconnect-share", ph.modelData.id, r.path]) }) }
                }
            }
        }
        Text { visible: page.phone.available && page.phone.devices.length === 0; text: "No reachable phone. Open KDE Connect on it and pair."; color: Theme.textFaint; font.pixelSize: 11 }
    }
}

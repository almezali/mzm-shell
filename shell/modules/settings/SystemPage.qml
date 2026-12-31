import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.services

Flickable {
    id: page

    property var report: []
    property var sys: ({})
    property bool busy: false
    contentHeight: col.implicitHeight + 8
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    function check() {
        busy = true
        Backend.call(["doctor"], res => { busy = false; report = Array.isArray(res) ? res : [] })
    }
    Component.onCompleted: { check(); Backend.call(["system-info"], r => { if (r && !r.error) sys = r }) }

    ColumnLayout {
        id: col
        width: page.width
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            Text { text: "System health"; color: Theme.text; font { pixelSize: 22; weight: Font.Bold } Layout.fillWidth: true }
            Chip { text: page.busy ? "Checking…" : "Re-check"; onClicked: page.check() }
        }
        Text {
            text: "Backend " + (Backend.missing ? "not found" : (Backend.ready ? "connected" : "starting")) + (Backend.binary !== "" ? "  ·  " + Backend.binary : "")
            color: Backend.missing ? Theme.danger : Theme.textFaint
            font.pixelSize: 11; elide: Text.ElideMiddle; Layout.fillWidth: true
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: info.implicitHeight + 24
            radius: Theme.radius; color: Theme.card
            border { width: 1; color: Theme.divider }
            GridLayout {
                id: info
                anchors { fill: parent; margins: 12 }
                columns: 2; columnSpacing: 14; rowSpacing: 3
                Text { text: "System"; color: Theme.textFaint; font.pixelSize: 11 }
                Text { text: (page.sys.distro || "—") + "  ·  " + (page.sys.hostname || ""); color: Theme.text; font.pixelSize: 12; elide: Text.ElideRight; Layout.fillWidth: true }
                Text { text: "Kernel"; color: Theme.textFaint; font.pixelSize: 11 }
                Text { text: page.sys.kernel || "—"; color: Theme.text; font.pixelSize: 12 }
                Text { text: "CPU"; color: Theme.textFaint; font.pixelSize: 11 }
                Text { text: (page.sys.cpu || "—") + (page.sys.cores ? "  ·  " + page.sys.cores + " threads" : ""); color: Theme.text; font.pixelSize: 12; elide: Text.ElideRight; Layout.fillWidth: true }
                Text { text: "Memory"; color: Theme.textFaint; font.pixelSize: 11 }
                Text { text: page.sys.memory ? Theme.formatBytes(page.sys.memory) : "—"; color: Theme.text; font.pixelSize: 12 }
                Text { text: "Niri"; color: Theme.textFaint; font.pixelSize: 11 }
                Text { text: page.sys.niri || "—"; color: Theme.text; font.pixelSize: 12 }
                Text { text: "mzm-shell"; color: Theme.textFaint; font.pixelSize: 11 }
                Text { text: Version.version; color: Theme.text; font.pixelSize: 12 }
                Text { text: "Backend"; color: Theme.textFaint; font.pixelSize: 11 }
                Text { text: page.sys.backend || "—"; color: Theme.text; font.pixelSize: 12 }
            }
        }

        Repeater {
            model: page.report
            delegate: Rectangle {
                id: item
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: itemCol.implicitHeight + 20
                radius: Theme.radiusSmall + 3
                color: Theme.card
                border { width: 1; color: modelData.ok ? Theme.divider : Theme.alpha(Theme.warning, 0.7) }
                RowLayout {
                    anchors { fill: parent; margins: 10 }
                    spacing: 12
                    Rectangle {
                        Layout.preferredWidth: 22; Layout.preferredHeight: 22; radius: 11
                        color: item.modelData.ok ? Theme.success : Theme.warning
                        Text { anchors.centerIn: parent; text: item.modelData.ok ? "✓" : "!"; color: "#101418"; font { pixelSize: 13; weight: Font.Bold } }
                    }
                    ColumnLayout {
                        id: itemCol
                        Layout.fillWidth: true
                        spacing: 0
                        Text { text: item.modelData.name; color: Theme.text; font { pixelSize: 13; weight: Font.DemiBold } }
                        Text { text: item.modelData.detail; color: Theme.textFaint; font.pixelSize: 11; elide: Text.ElideRight; Layout.fillWidth: true }
                        Text { visible: !item.modelData.ok; text: "→ " + item.modelData.hint; color: Theme.warning; font.pixelSize: 11; wrapMode: Text.Wrap; Layout.fillWidth: true }
                    }
                }
            }
        }

        RowLayout {
            Layout.topMargin: 6
            spacing: 8
            Chip { text: "Reload shell"; onClicked: Quickshell.reload(true) }
            Chip { text: "Restart shell"; onClicked: Quickshell.execDetached(["sh", "-c", "\"$HOME/.local/bin/mzm-shell\" restart"]) }
            Chip { text: "Open settings file"; onClicked: Backend.run("xdg-open \"$HOME/.config/mzm-shell/settings.json\"") }
        }
    }
}

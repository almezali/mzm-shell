import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services

Flickable {
    id: page

    property var procs: []
    property var ports: []
    property int confirmPid: 0
    contentHeight: col.implicitHeight + 8
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    function load() { Backend.call(["top-processes"], r => { if (Array.isArray(r)) procs = r }) }
    function loadPorts() { Backend.call(["listening-ports"], r => { if (Array.isArray(r)) ports = r }) }
    function kill(pid, force) {
        Backend.call(["kill-process", pid].concat(force ? ["force"] : []), r => { if (r && r.ok === false) Backend.actionFailed(String(r.error)); confirmPid = 0; load() })
    }
    Component.onCompleted: { load(); loadPorts() }
    Timer { interval: 2500; repeat: true; running: true; onTriggered: page.load() }

    ColumnLayout {
        id: col
        width: page.width
        spacing: 12

        Text { text: "System monitor"; color: Theme.text; font { pixelSize: 22; weight: Font.Bold } }

        RowLayout {
            Layout.fillWidth: true; spacing: 6
            Ring { value: Backend.stats.cpu; label: Math.round(Backend.stats.cpu) + "%"; caption: "CPU"; Layout.fillWidth: true }
            Ring { value: Backend.stats.memPercent; label: Math.round(Backend.stats.memPercent) + "%"; caption: "RAM"; color: "#B692FF"; Layout.fillWidth: true }
            Ring { value: Backend.stats.diskPercent; label: Math.round(Backend.stats.diskPercent) + "%"; caption: "DISK"; color: "#4ADE9A"; Layout.fillWidth: true }
            Ring { value: Backend.stats.temp !== null && Backend.stats.temp !== undefined ? Math.min(100, Backend.stats.temp) : 0; label: Backend.stats.temp !== null && Backend.stats.temp !== undefined ? Math.round(Backend.stats.temp) + "°" : "–"; caption: "TEMP"; color: Theme.warning; Layout.fillWidth: true }
        }
        Spark { Layout.fillWidth: true; implicitHeight: 56; values: Backend.cpuHistory; minMax: 100 }
        Text { text: "RAM " + Theme.formatBytes(Backend.stats.memUsed) + " / " + Theme.formatBytes(Backend.stats.memTotal) + "   ·   ↓ " + Theme.formatRate(Backend.stats.netDown) + "   ↑ " + Theme.formatRate(Backend.stats.netUp) + "   ·   up " + Theme.formatUptime(Backend.stats.uptime); color: Theme.textFaint; font.pixelSize: 11 }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        Text { text: "Busiest processes"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } }
        Repeater {
            model: page.procs
            delegate: Rectangle {
                id: pr
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: 42; radius: 10; color: Theme.card
                border { width: 1; color: Theme.divider }
                RowLayout {
                    anchors { fill: parent; leftMargin: 12; rightMargin: 8 }
                    spacing: 10
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 0
                        Text { text: pr.modelData.name; color: Theme.text; font { pixelSize: 13; weight: Font.Medium } elide: Text.ElideRight; Layout.fillWidth: true }
                        Text { text: "pid " + pr.modelData.pid + " · " + pr.modelData.user; color: Theme.textFaint; font.pixelSize: 10 }
                    }
                    Text { text: pr.modelData.cpu.toFixed(1) + "% CPU"; color: pr.modelData.cpu > 50 ? Theme.danger : Theme.textDim; font { pixelSize: 11; weight: Font.Medium } }
                    Text { text: pr.modelData.mem.toFixed(1) + "% RAM"; color: Theme.textDim; font.pixelSize: 11 }
                    Chip { visible: page.confirmPid !== pr.modelData.pid; text: "End"; implicitHeight: 26; onClicked: page.confirmPid = pr.modelData.pid }
                    Chip { visible: page.confirmPid === pr.modelData.pid; text: "End now"; danger: true; implicitHeight: 26; onClicked: page.kill(pr.modelData.pid, false) }
                    Chip { visible: page.confirmPid === pr.modelData.pid; text: "Force"; danger: true; implicitHeight: 26; onClicked: page.kill(pr.modelData.pid, true) }
                }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        RowLayout {
            Layout.fillWidth: true
            Text { text: "Listening ports"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } Layout.fillWidth: true }
            Chip { text: "Refresh"; onClicked: page.loadPorts() }
        }
        Repeater {
            model: page.ports
            delegate: RowLayout {
                required property var modelData
                Layout.fillWidth: true; spacing: 10
                Text { text: modelData.port; color: Theme.accent; font { pixelSize: 12; weight: Font.DemiBold } Layout.preferredWidth: 60 }
                Text { text: modelData.process !== "" ? modelData.process : "—"; color: Theme.text; font.pixelSize: 12; Layout.fillWidth: true; elide: Text.ElideRight }
                Text { text: modelData.address; color: Theme.textFaint; font.pixelSize: 11 }
            }
        }
        Text { visible: page.ports.length === 0; text: "No listening ports (or `ss` is not installed)."; color: Theme.textFaint; font.pixelSize: 11 }
    }
}

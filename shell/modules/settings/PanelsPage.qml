import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services

Flickable {
    id: page
    contentHeight: col.implicitHeight + 8
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    ColumnLayout {
        id: col
        width: page.width
        spacing: 16

        Text { text: "Dock & panels"; color: Theme.text; font { pixelSize: 22; weight: Font.Bold } }

        ColumnLayout {
            spacing: 8
            Text { text: "Bar position"; color: Theme.textDim; font.pixelSize: 12 }
            Flow {
                Layout.fillWidth: true; spacing: 8
                Repeater {
                    model: [{ l: "Bottom", v: "bottom" }, { l: "Top", v: "top" }, { l: "Left", v: "left" }, { l: "Right", v: "right" }]
                    delegate: Chip { required property var modelData; text: modelData.l; selected: Theme.edge === modelData.v; onClicked: Settings.barPosition = modelData.v }
                }
            }
        }
        ColumnLayout {
            spacing: 8
            Text { text: "Dashboard position"; color: Theme.textDim; font.pixelSize: 12 }
            Flow {
                Layout.fillWidth: true; spacing: 8
                Repeater {
                    model: [{ l: "Top left", v: "top-left" }, { l: "Top right", v: "top-right" }, { l: "Bottom left", v: "bottom-left" }, { l: "Bottom right", v: "bottom-right" }]
                    delegate: Chip { required property var modelData; text: modelData.l; selected: Settings.dashboardPosition === modelData.v; onClicked: Settings.dashboardPosition = modelData.v }
                }
            }
        }
        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        ValueSlider { title: "Dock icon size"; from: 24; to: 48; value: Settings.dockIconSize; suffix: " px"; onMoved: v => Settings.dockIconSize = v }
        ValueSlider { title: "Bar transparency"; from: 40; to: 100; value: Settings.barOpacity * 100; suffix: " %"; onMoved: v => Settings.barOpacity = v / 100 }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        SwitchRow { title: "Icon magnification"; description: "Icons grow when you hover them"; checked: Settings.magnify; onToggled: Settings.magnify = !Settings.magnify }
        SwitchRow { title: "Workspace dots"; checked: Settings.showWorkspaces; onToggled: Settings.showWorkspaces = !Settings.showWorkspaces }
        SwitchRow { title: "Search box"; description: "Wide screens only"; checked: Settings.showSearch; onToggled: Settings.showSearch = !Settings.showSearch }
        SwitchRow { title: "Now-playing controls"; checked: Settings.showMedia; onToggled: Settings.showMedia = !Settings.showMedia }
        SwitchRow { title: "System tray"; description: "Turn off if a tray icon hangs the shell"; checked: Settings.showTray; onToggled: Settings.showTray = !Settings.showTray }
        SwitchRow { title: "Clipboard button"; checked: Settings.showClipboard; onToggled: Settings.showClipboard = !Settings.showClipboard }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        SwitchRow { title: "24-hour clock"; checked: Settings.clock24h; onToggled: Settings.clock24h = !Settings.clock24h }
        SwitchRow { title: "Show seconds"; checked: Settings.clockSeconds; onToggled: Settings.clockSeconds = !Settings.clockSeconds }

        ColumnLayout {
            spacing: 8
            Text { text: "Notification pop-up time"; color: Theme.textDim; font.pixelSize: 12 }
            RowLayout {
                spacing: 8
                Repeater {
                    model: [3, 6, 10, 20]
                    delegate: Chip { required property int modelData; text: modelData + " s"; selected: Settings.toastSeconds === modelData; onClicked: Settings.toastSeconds = modelData }
                }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        SwitchRow { title: "Dashboard rings"; description: "CPU, RAM, disk and temperature on the desktop"; checked: Settings.dashboardRings; onToggled: Settings.dashboardRings = !Settings.dashboardRings }
        SwitchRow { title: "Dashboard network graph"; checked: Settings.dashboardNetwork; onToggled: Settings.dashboardNetwork = !Settings.dashboardNetwork }
        SwitchRow { title: "Clipboard history"; description: "Record copied text (memory only, never saved to disk)"; checked: Settings.clipboardEnabled; onToggled: Settings.clipboardEnabled = !Settings.clipboardEnabled }
    }
}

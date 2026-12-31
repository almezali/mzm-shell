import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.services
import qs.modules.widgets

Flickable {
    id: page
    contentHeight: col.implicitHeight + 8
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    property var plugins: []
    Component.onCompleted: Backend.call(["plugins"], r => { if (Array.isArray(r)) plugins = r })

    ColumnLayout {
        id: col
        width: page.width
        spacing: 14

        Text { text: "Desktop widgets"; color: Theme.text; font { pixelSize: 22; weight: Font.Bold } }

        Flow {
            Layout.fillWidth: true; spacing: 8
            Chip { text: "Edit / move widgets"; selected: true; onClicked: { UI.widgetsEdit = true; UI.closeAll() } }
            Chip { text: "Reset positions"; onClicked: Settings.widgetsJson = "" }
        }

        SwitchRow { title: "Notes"; description: "A sticky note that is saved automatically"; checked: Settings.widgetNotes; onToggled: Settings.widgetNotes = !Settings.widgetNotes }
        SwitchRow { title: "Calendar"; checked: Settings.widgetCalendar; onToggled: Settings.widgetCalendar = !Settings.widgetCalendar }
        SwitchRow { title: "Now playing"; checked: Settings.widgetMedia; onToggled: Settings.widgetMedia = !Settings.widgetMedia }
        SwitchRow { title: "Weather"; description: "Asks wttr.in for the weather of the city below (the only widget that uses the internet)"; checked: Settings.widgetWeather; onToggled: Settings.widgetWeather = !Settings.widgetWeather }
        Rectangle {
            visible: Settings.widgetWeather
            Layout.fillWidth: true; implicitHeight: 36; radius: 9; color: Theme.card
            border { width: 1.5; color: city.activeFocus ? Theme.accent : Theme.divider }
            TextInput {
                id: city
                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                verticalAlignment: TextInput.AlignVCenter; color: Theme.text; font.pixelSize: 13; clip: true; text: Settings.weatherCity
                onEditingFinished: Settings.weatherCity = text
                Text { visible: city.text === "" && !city.activeFocus; anchors.verticalCenter: parent.verticalCenter; text: "City, e.g. Cairo"; color: Theme.textFaint; font.pixelSize: 13 }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        Text { text: "Plugins"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } }
        Text { text: "Drop a folder into ~/.config/mzm-shell/plugins/ with plugin.json and plugin.qml. It appears here and on the desktop; restart the shell to load new ones."; color: Theme.textFaint; font.pixelSize: 11; wrapMode: Text.Wrap; Layout.fillWidth: true }
        Repeater {
            model: page.plugins
            delegate: Rectangle {
                required property var modelData
                Layout.fillWidth: true; implicitHeight: 44; radius: 10; color: Theme.card
                border { width: 1; color: Theme.divider }
                ColumnLayout { anchors { fill: parent; leftMargin: 12; rightMargin: 12 } spacing: 0
                    Item { Layout.fillHeight: true }
                    Text { text: modelData.name || modelData.id; color: Theme.text; font { pixelSize: 13; weight: Font.Medium } }
                    Text { text: modelData.description || modelData.path; color: Theme.textFaint; font.pixelSize: 10; elide: Text.ElideMiddle; Layout.fillWidth: true }
                    Item { Layout.fillHeight: true } }
            }
        }
        Text { visible: page.plugins.length === 0; text: "No plugins installed."; color: Theme.textFaint; font.pixelSize: 11 }
        Chip { text: "Open plugins folder"; onClicked: Quickshell.execDetached(["sh", "-c", "mkdir -p \"$HOME/.config/mzm-shell/plugins\" && xdg-open \"$HOME/.config/mzm-shell/plugins\""]) }
    }
}

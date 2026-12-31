import QtQuick
import qs.common
import qs.services

// Movable widgets on the desktop. Turn on "Edit widgets" (palette or Settings) to drag them.
Item {
    id: root

    property var plugins: []
    function loadPlugins() { Backend.call(["plugins"], r => { if (Array.isArray(r)) plugins = r }) }
    Component.onCompleted: loadPlugins()
    Connections { target: Backend; function onBinaryChanged() { root.loadPlugins() } }

    NotesWidget { visible: Settings.widgetNotes }
    CalendarWidget { visible: Settings.widgetCalendar }
    WeatherWidget { visible: Settings.widgetWeather }
    MediaWidget { visible: Settings.widgetMedia }

    // drop-in plugins: ~/.config/mzm-shell/plugins/<name>/plugin.json + plugin.qml
    Repeater {
        model: root.plugins
        delegate: WidgetFrame {
            id: pf
            required property var modelData
            wid: "plugin-" + modelData.id
            defX: 0.3; defY: 0.3
            width: modelData.width; height: modelData.height
            Loader {
                anchors.fill: parent
                source: "file://" + pf.modelData.path
                onLoaded: {
                    const it = item
                    if (it.accent !== undefined) it.accent = Theme.accent
                    if (it.dark !== undefined) it.dark = Theme.dark
                    if (it.textColor !== undefined) it.textColor = Theme.text
                }
                onStatusChanged: if (status === Loader.Error) console.warn("mzm-shell: plugin " + pf.modelData.id + " failed to load")
            }
        }
    }

    Rectangle {
        visible: UI.widgetsEdit
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 60 }
        width: editRow.implicitWidth + 28; height: 44; radius: 22
        color: Theme.surfaceColor("panels"); border { width: 1; color: Theme.accent }
        Row {
            id: editRow
            anchors.centerIn: parent
            spacing: 12
            Text { anchors.verticalCenter: parent.verticalCenter; text: "Drag the widgets, then"; color: Theme.text; font.pixelSize: 13 }
            Chip { anchors.verticalCenter: parent.verticalCenter; text: "Reset positions"; implicitHeight: 28; onClicked: Settings.widgetsJson = "" }
            Chip { anchors.verticalCenter: parent.verticalCenter; text: "Done"; selected: true; implicitHeight: 28; onClicked: UI.widgetsEdit = false }
        }
    }
}

import QtQuick
import Quickshell
import Quickshell.Widgets

// Full-colour application icon with a lettered fallback.
Item {
    id: root

    property string icon: ""
    property string label: ""
    property real size: 32

    implicitWidth: size
    implicitHeight: size

    IconImage {
        id: img
        anchors.fill: parent
        source: root.icon ? Quickshell.iconPath(root.icon, "application-x-executable") : Quickshell.iconPath("application-x-executable", true)
        asynchronous: true
    }
    Rectangle {
        visible: img.status === Image.Error || img.source == ""
        anchors.fill: parent
        radius: width * 0.26
        color: Theme.alpha(Theme.accent, 0.25)
        Text {
            anchors.centerIn: parent
            text: root.label.length > 0 ? root.label[0].toUpperCase() : "?"
            color: Theme.text
            font.pixelSize: root.size * 0.5
            font.weight: Font.DemiBold
        }
    }
}

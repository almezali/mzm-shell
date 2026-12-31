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

    // some .desktop files say  Icon=name.png  — themes only know the bare name
    function cleanName(n) { return n && n[0] !== "/" ? n.replace(/\.(png|svg|xpm)$/i, "") : n }

    IconImage {
        id: img
        anchors.fill: parent
        implicitSize: root.size
        source: root.icon ? Quickshell.iconPath(root.cleanName(root.icon), "application-x-executable") : Quickshell.iconPath("application-x-executable", true)
        asynchronous: true
    }
    Rectangle {
        visible: img.status === Image.Error || img.status === Image.Null || img.source == ""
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

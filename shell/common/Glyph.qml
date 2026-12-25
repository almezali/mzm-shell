import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets

// Monochrome icon from the user's icon theme, tinted with `color`.
// Falls back to a plain text symbol when the theme lacks the icon.
Item {
    id: root

    property string name: ""
    property string fallback: ""
    property color color: Theme.text
    property real size: 18

    implicitWidth: size
    implicitHeight: size

    IconImage {
        id: img
        anchors.fill: parent
        implicitSize: root.size
        source: root.name ? Quickshell.iconPath(root.name, true) : ""
        visible: status === Image.Ready
        layer.enabled: visible
        layer.effect: MultiEffect {
            brightness: 1.0
            colorization: 1.0
            colorizationColor: root.color
        }
    }
    Text {
        visible: img.status !== Image.Ready
        anchors.centerIn: parent
        text: root.fallback
        color: root.color
        font.pixelSize: root.size * 0.9
    }
}

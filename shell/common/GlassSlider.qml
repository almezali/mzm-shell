import QtQuick
import QtQuick.Layouts

// Icon + smooth draggable track + value label.
RowLayout {
    id: root

    property real value: 0
    property real from: 0
    property real to: 100
    property string icon: ""
    property string fallback: ""
    property bool showValue: true
    property color fillColor: Theme.accent
    property bool dragging: false
    property real dragValue: 0

    signal moved(real v)
    signal iconClicked()

    Layout.fillWidth: true
    spacing: 10

    IconButton {
        icon: root.icon
        fallback: root.fallback
        size: 34
        iconSize: 18
        onClicked: root.iconClicked()
    }

    Item {
        id: area
        Layout.fillWidth: true
        implicitHeight: 34
        readonly property real shown: root.dragging ? root.dragValue : root.value
        readonly property real ratio: Math.max(0, Math.min(1, (shown - root.from) / (root.to - root.from)))

        Rectangle {
            id: track
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
            height: mouse.containsMouse || root.dragging ? 8 : 6
            radius: height / 2
            color: Theme.card
            border { width: 1; color: Theme.divider }
            Behavior on height { NumberAnimation { duration: Theme.dur(120) } }

            Rectangle {
                width: Math.max(track.height, track.width * area.ratio)
                height: parent.height
                radius: height / 2
                color: root.fillColor
                Behavior on width { enabled: !root.dragging; NumberAnimation { duration: Theme.dur(160); easing.type: Easing.OutCubic } }
            }
        }
        Rectangle {
            width: root.dragging ? 20 : (mouse.containsMouse ? 18 : 14)
            height: width; radius: width / 2
            color: "#FFFFFF"
            border { width: 2; color: root.fillColor }
            anchors.verticalCenter: parent.verticalCenter
            x: (area.width - 18) * area.ratio + (18 - width) / 2
            Behavior on width { NumberAnimation { duration: Theme.dur(120) } }
            Behavior on x { enabled: !root.dragging; NumberAnimation { duration: Theme.dur(160); easing.type: Easing.OutCubic } }
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            function setFromX(x) {
                const r = Math.max(0, Math.min(1, x / width))
                root.dragValue = root.from + r * (root.to - root.from)
                root.moved(root.dragValue)
            }
            onPressed: m => { root.dragging = true; setFromX(m.x) }
            onPositionChanged: m => { if (pressed) setFromX(m.x) }
            onReleased: root.dragging = false
            onCanceled: root.dragging = false
            onWheel: w => root.moved(Math.max(root.from, Math.min(root.to, root.value + (w.angleDelta.y > 0 ? 3 : -3))))
        }
    }

    Text {
        visible: root.showValue
        text: Math.round(area.shown) + "%"
        color: Theme.textDim
        font { pixelSize: 12; weight: Font.Medium }
        Layout.preferredWidth: 38
        horizontalAlignment: Text.AlignRight
    }
}

import QtQuick
import QtQuick.Layouts

// Titled slider. `moved` fires live while dragging, `committed` once on release.
ColumnLayout {
    id: root

    property string title: ""
    property real value: 0
    property real from: 0
    property real to: 100
    property real stepSize: 1
    property int decimals: 0
    property string suffix: ""
    property bool dragging: false
    property real dragValue: 0
    readonly property real shown: dragging ? dragValue : value

    signal moved(real v)
    signal committed(real v)

    Layout.fillWidth: true
    spacing: 2

    RowLayout {
        Layout.fillWidth: true
        Text { text: root.title; color: Theme.text; font { pixelSize: 13; weight: Font.Medium } Layout.fillWidth: true }
        Text { text: root.shown.toFixed(root.decimals) + root.suffix; color: Theme.textDim; font { pixelSize: 12; weight: Font.Medium } }
    }
    Item {
        Layout.fillWidth: true
        implicitHeight: 26
        readonly property real ratio: Math.max(0, Math.min(1, (root.shown - root.from) / (root.to - root.from)))
        Rectangle {
            id: track
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
            height: 6; radius: 3
            color: Theme.card
            border { width: 1; color: Theme.divider }
            Rectangle { width: Math.max(6, track.width * parent.parent.ratio); height: 6; radius: 3; color: Theme.accent }
        }
        Rectangle {
            width: root.dragging ? 18 : 14; height: width; radius: width / 2
            color: "white"; border { width: 2; color: Theme.accent }
            anchors.verticalCenter: parent.verticalCenter
            x: (parent.width - 18) * parent.ratio + (18 - width) / 2
            Behavior on width { NumberAnimation { duration: Theme.dur(100) } }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            function setFromX(x) {
                const r = Math.max(0, Math.min(1, x / width))
                let v = root.from + r * (root.to - root.from)
                v = Math.round(v / root.stepSize) * root.stepSize
                root.dragValue = Math.max(root.from, Math.min(root.to, v))
                root.moved(root.dragValue)
            }
            onPressed: m => { root.dragging = true; setFromX(m.x) }
            onPositionChanged: m => { if (pressed) setFromX(m.x) }
            onReleased: { root.dragging = false; root.committed(root.dragValue) }
            onCanceled: root.dragging = false
        }
    }
}

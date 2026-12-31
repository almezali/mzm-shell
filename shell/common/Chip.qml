import QtQuick

// Selectable pill button.
Rectangle {
    id: root

    property string text: ""
    property bool selected: false
    property bool danger: false
    signal clicked()

    implicitWidth: label.implicitWidth + 26
    implicitHeight: 32
    radius: 16
    color: selected ? Theme.accent : (ma.containsMouse ? Theme.cardHover : Theme.card)
    border { width: 1; color: selected ? "transparent" : Theme.divider }
    scale: ma.pressed ? 0.96 : 1
    Behavior on color { ColorAnimation { duration: Theme.dur(140) } }
    Behavior on scale { NumberAnimation { duration: Theme.dur(100) } }

    Text {
        id: label
        anchors.centerIn: parent
        text: root.text
        color: root.selected ? Theme.onAccent : (root.danger ? Theme.danger : Theme.text)
        font { pixelSize: 12; weight: Font.Medium }
    }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}

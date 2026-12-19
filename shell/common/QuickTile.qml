import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root

    property string icon: ""
    property string fallback: ""
    property string title: ""
    property string subtitle: ""
    property bool active: false
    property bool available: true

    signal clicked()
    signal rightClicked()

    Layout.fillWidth: true
    implicitHeight: 62
    radius: Theme.radius
    opacity: available ? 1 : 0.45
    color: active ? Theme.accent : (mouse.containsMouse ? Theme.cardHover : Theme.card)
    border { width: 1; color: active ? "transparent" : Theme.divider }
    scale: mouse.pressed ? 0.96 : 1
    Behavior on color { ColorAnimation { duration: Theme.dur(160) } }
    Behavior on scale { NumberAnimation { duration: Theme.dur(110); easing.type: Easing.OutCubic } }

    RowLayout {
        anchors { fill: parent; leftMargin: 12; rightMargin: 10 }
        spacing: 10
        Glyph {
            name: root.icon
            fallback: root.fallback
            size: 22
            color: root.active ? Theme.onAccent : Theme.text
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Text {
                text: root.title
                color: root.active ? Theme.onAccent : Theme.text
                font { pixelSize: 12; weight: Font.DemiBold }
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
            Text {
                visible: text !== ""
                text: root.subtitle
                color: root.active ? Theme.alpha(Theme.onAccent, 0.75) : Theme.textFaint
                font.pixelSize: 10
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: m => { if (m.button === Qt.RightButton) root.rightClicked(); else if (root.available) root.clicked() }
    }
}

import QtQuick
import QtQuick.Layouts

// Label + description + animated switch.
RowLayout {
    id: root

    property string title: ""
    property string description: ""
    property bool checked: false
    signal toggled()

    Layout.fillWidth: true
    spacing: 14

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 1
        Text { text: root.title; color: Theme.text; font { pixelSize: 14; weight: Font.Medium } }
        Text { visible: text !== ""; text: root.description; color: Theme.textFaint; font.pixelSize: 11; wrapMode: Text.Wrap; Layout.fillWidth: true }
    }
    Rectangle {
        implicitWidth: 46; implicitHeight: 26; radius: 13
        color: root.checked ? Theme.accent : Theme.card
        border { width: 1; color: root.checked ? "transparent" : Theme.stroke }
        Behavior on color { ColorAnimation { duration: Theme.dur(160) } }
        Rectangle {
            width: 20; height: 20; radius: 10
            y: 3
            x: root.checked ? parent.width - width - 3 : 3
            color: root.checked ? Theme.onAccent : Theme.textDim
            Behavior on x { NumberAnimation { duration: Theme.dur(200); easing.type: Easing.OutBack } }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggled() }
    }
}

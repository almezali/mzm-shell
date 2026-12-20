import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services

ColumnLayout {
    id: page
    spacing: 14

    Text { text: "Input"; color: Theme.text; font { pixelSize: 22; weight: Font.Bold } }
    Text { text: "Keyboard layout"; color: Theme.textDim; font.pixelSize: 12 }

    Repeater {
        model: Backend.keyboardLayouts
        delegate: Rectangle {
            id: row
            required property string modelData
            required property int index
            readonly property bool on: Backend.keyboardIndex === index
            Layout.fillWidth: true
            implicitHeight: 52; radius: Theme.radius
            color: on ? Theme.alpha(Theme.accent, 0.2) : (rm.containsMouse ? Theme.cardHover : Theme.card)
            border { width: on ? 2 : 1; color: on ? Theme.accent : Theme.divider }
            Behavior on color { ColorAnimation { duration: Theme.dur(140) } }
            RowLayout {
                anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                spacing: 14
                Rectangle {
                    Layout.preferredWidth: 40; Layout.preferredHeight: 28; radius: 8
                    color: row.on ? Theme.accent : Theme.hover
                    Text { anchors.centerIn: parent; text: Backend.layoutCode(row.modelData); color: row.on ? Theme.onAccent : Theme.text; font { pixelSize: 13; weight: Font.Bold } }
                }
                Text { text: row.modelData; color: Theme.text; font.pixelSize: 14; Layout.fillWidth: true }
                Text { visible: row.on; text: "Active"; color: Theme.accent; font { pixelSize: 12; weight: Font.DemiBold } }
            }
            MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Backend.switchLayout(row.index) }
        }
    }
    Text {
        visible: Backend.keyboardLayouts.length === 0
        text: "Layouts are read from Niri (input › keyboard › xkb). Nothing to show right now."
        color: Theme.textFaint; font.pixelSize: 12; wrapMode: Text.Wrap; Layout.fillWidth: true
    }
    Text {
        visible: Backend.keyboardLayouts.length > 1
        text: "Tip: your keyboard shortcut (for example Alt+Shift) also switches layouts — the dock indicator follows it."
        color: Theme.textFaint; font.pixelSize: 11; wrapMode: Text.Wrap; Layout.fillWidth: true
    }
    Item { Layout.fillHeight: true }
}

import QtQuick
import qs.common
import qs.services

WidgetFrame {
    wid: "notes"; defX: 0.72; defY: 0.12
    width: 270; height: 210

    Text { x: 16; y: 12; text: "Notes"; color: Theme.textDim; font { pixelSize: 11; weight: Font.DemiBold; capitalization: Font.AllUppercase; letterSpacing: 0.8 } }
    Flickable {
        anchors { fill: parent; topMargin: 34; leftMargin: 16; rightMargin: 16; bottomMargin: 14 }
        contentHeight: edit.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        TextEdit {
            id: edit
            width: parent.width
            wrapMode: TextEdit.Wrap
            color: Theme.text
            selectionColor: Theme.accent; selectedTextColor: Theme.onAccent
            font.pixelSize: 14
            readOnly: UI.widgetsEdit
            text: Settings.notesText
            onTextChanged: if (activeFocus) save.restart()
            Text { visible: edit.text === "" && !edit.activeFocus; text: "Click to write…"; color: Theme.textFaint; font: edit.font }
        }
    }
    Timer { id: save; interval: 700; onTriggered: Settings.notesText = edit.text }
}

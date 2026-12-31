import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.services

// Clipboard history: search, copy, pin, delete, pause recording.
Flyout {
    id: root

    align: "center"
    grabKeyboard: true
    panelWidth: Math.min(560, (screen ? screen.width : 900) - 40)
    panelHeight: Math.min(600, (screen ? screen.height : 900) - 150)

    property string tab: "history"
    property string query: ""
    property int selected: 0
    readonly property var shown: {
        const q = query.trim().toLowerCase()
        const all = Clipboard.items.slice().sort((a, b) => (b.pinned - a.pinned) || (b.time - a.time))
        return q === "" ? all : all.filter(i => i.text.toLowerCase().indexOf(q) >= 0)
    }

    property var snippetList: Clipboard.snippets()
    onOpenChanged: if (open) {
        snippetList = Clipboard.snippets(); search.text = ""; selected = 0; Qt.callLater(() => search.forceActiveFocus()) }

    function choose(item) {
        if (!item) return
        UI.closeAll()
        if (item.image) Clipboard.copyImage(item.text); else Clipboard.copy(item.text)
    }

    ColumnLayout {
        anchors { fill: parent; margins: 20 }
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            ColumnLayout {
                spacing: 0
                Text { text: root.tab === "history" ? "Clipboard" : "Snippets"; color: Theme.text; font { pixelSize: 19; weight: Font.Bold } }
                Text {
                    text: !Clipboard.available ? "Install wl-clipboard to record history"
                        : Clipboard.paused ? "Recording paused" : Clipboard.items.length + " items · kept in memory only"
                    color: Clipboard.available ? Theme.textFaint : Theme.warning; font.pixelSize: 11
                }
            }
            Item { Layout.fillWidth: true }
            Chip { text: "History"; selected: root.tab === "history"; onClicked: root.tab = "history" }
            Chip { text: "Snippets"; selected: root.tab === "snippets"; onClicked: root.tab = "snippets" }
            Chip { text: Clipboard.paused ? "Resume" : "Pause"; selected: Clipboard.paused; onClicked: Clipboard.paused = !Clipboard.paused }
            Chip { text: "Clear"; danger: true; onClicked: Clipboard.clear() }
        }

        Rectangle {
            Layout.fillWidth: true; Layout.preferredHeight: 42; radius: 21
            color: Theme.card
            border { width: 1.5; color: search.activeFocus ? Theme.accent : Theme.divider }
            RowLayout {
                anchors { fill: parent; leftMargin: 14; rightMargin: 12 }
                Glyph { name: "edit-find-symbolic"; fallback: "⌕"; size: 16; color: Theme.textDim }
                Item {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    TextInput {
                        id: search
                        anchors.fill: parent
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.text; font.pixelSize: 14; clip: true
                        selectionColor: Theme.accent; selectedTextColor: Theme.onAccent
                        onTextChanged: { root.query = text; root.selected = 0 }
                        Keys.onPressed: e => {
                            if (e.key === Qt.Key_Down) { root.selected = Math.min(root.selected + 1, root.shown.length - 1); e.accepted = true }
                            else if (e.key === Qt.Key_Up) { root.selected = Math.max(root.selected - 1, 0); e.accepted = true }
                            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.choose(root.shown[root.selected]); e.accepted = true }
                            else if (e.key === Qt.Key_Delete && (e.modifiers & Qt.ShiftModifier)) { if (root.shown[root.selected]) Clipboard.remove(root.shown[root.selected].text); e.accepted = true }
                            else if (e.key === Qt.Key_Escape) { if (text !== "") text = ""; else UI.closeAll(); e.accepted = true }
                        }
                    }
                    Text { visible: search.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "Search history…  (↑↓ Enter · Shift+Del removes)"; color: Theme.textFaint; font.pixelSize: 13 }
                }
            }
        }

        Item {
            Layout.fillWidth: true; Layout.fillHeight: true
            ListView {
                id: list
                anchors.fill: parent
                enabled: root.tab === "history"
                clip: true; spacing: 6
                visible: root.tab === "history" && root.shown.length > 0
                model: ScriptModel { values: root.shown }
                currentIndex: root.selected
                boundsBehavior: Flickable.StopAtBounds
                onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
                displaced: Transition { NumberAnimation { properties: "y"; duration: Theme.dur(180) } }
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    implicitHeight: row.modelData.image ? 84 : Math.min(txt.implicitHeight, 62) + 22
                    HoverHandler { id: rowHover }
                    radius: 11
                    color: root.selected === index ? Theme.alpha(Theme.accent, 0.2) : (rm.containsMouse ? Theme.hover : Theme.card)
                    border { width: root.selected === index ? 1 : 0; color: Theme.alpha(Theme.accent, 0.6) }
                    Behavior on color { ColorAnimation { duration: Theme.dur(100) } }
                    RowLayout {
                        anchors { fill: parent; leftMargin: 12; rightMargin: 8 }
                        spacing: 8
                        Image {
                            visible: row.modelData.image === true
                            Layout.preferredWidth: 110; Layout.preferredHeight: 66
                            source: row.modelData.image ? "file://" + row.modelData.text : ""
                            fillMode: Image.PreserveAspectFit
                            sourceSize: Qt.size(220, 132)
                            asynchronous: true
                        }
                        Text {
                            id: txt
                            visible: row.modelData.image !== true
                            Layout.fillWidth: true
                            text: row.modelData.text
                            color: Theme.text; font.pixelSize: 13
                            wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }
                        Item { visible: row.modelData.image === true; Layout.fillWidth: true }
                        Row {
                            visible: rowHover.hovered
                            spacing: 4
                            Chip { visible: row.modelData.image === true; text: "OCR"; implicitHeight: 24; onClicked: Clipboard.ocr(row.modelData.text) }
                            Chip { visible: row.modelData.image !== true && Settings.aiCommand !== ""; text: "→ EN"; implicitHeight: 24; onClicked: Clipboard.ai(row.modelData.text, "Translate the following text to English. Reply with the translation only.") }
                            Chip { visible: row.modelData.image !== true && Settings.aiCommand !== ""; text: "→ AR"; implicitHeight: 24; onClicked: Clipboard.ai(row.modelData.text, "Translate the following text to Arabic. Reply with the translation only.") }
                            Chip { visible: row.modelData.image !== true && Settings.aiCommand !== ""; text: "Summarize"; implicitHeight: 24; onClicked: Clipboard.ai(row.modelData.text, "Summarize the following text briefly. Reply with the summary only.") }
                        }
                        Rectangle {
                            visible: row.modelData.image !== true
                            Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 14
                            color: pm.containsMouse ? Theme.hover : "transparent"
                            Text { anchors.centerIn: parent; text: row.modelData.pinned ? "★" : "☆"; color: row.modelData.pinned ? Theme.warning : Theme.textDim; font.pixelSize: 16 }
                            MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; onClicked: Clipboard.togglePin(row.modelData.text) }
                        }
                        Rectangle {
                            Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 14
                            color: dm.containsMouse ? Theme.alpha(Theme.danger, 0.25) : "transparent"
                            Text { anchors.centerIn: parent; text: "✕"; color: Theme.textDim; font.pixelSize: 12 }
                            MouseArea { id: dm; anchors.fill: parent; hoverEnabled: true; onClicked: Clipboard.remove(row.modelData.text) }
                        }
                    }
                    MouseArea { id: rm; anchors.fill: parent; z: -1; hoverEnabled: true; onEntered: root.selected = row.index; onClicked: root.choose(row.modelData) }
                }
            }
            ColumnLayout {
                visible: root.tab === "snippets"
                anchors.fill: parent
                spacing: 8
                Text { text: "Variables: {date}  {time}  {clipboard}"; color: Theme.textFaint; font.pixelSize: 11 }
                ListView {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    clip: true; spacing: 6
                    model: ScriptModel { values: root.snippetList }
                    delegate: Rectangle {
                        id: sn
                        required property var modelData
                        required property int index
                        width: ListView.view.width; implicitHeight: 54; radius: 11; color: Theme.card
                        border { width: 1; color: Theme.divider }
                        RowLayout {
                            anchors { fill: parent; leftMargin: 12; rightMargin: 8 }
                            ColumnLayout { Layout.fillWidth: true; spacing: 0
                                Text { text: sn.modelData.name; color: Theme.text; font { pixelSize: 13; weight: Font.DemiBold } }
                                Text { text: sn.modelData.text.replace(/\s+/g, " "); color: Theme.textFaint; font.pixelSize: 11; elide: Text.ElideRight; Layout.fillWidth: true } }
                            Chip { text: "Copy"; selected: true; implicitHeight: 26; onClicked: { UI.closeAll(); Clipboard.copy(Clipboard.expand(sn.modelData.text)) } }
                            Chip { text: "Delete"; danger: true; implicitHeight: 26; onClicked: { Clipboard.removeSnippet(sn.index); root.snippetList = Clipboard.snippets() } }
                        }
                    }
                }
                Rectangle { Layout.fillWidth: true; implicitHeight: 34; radius: 9; color: Theme.card; border { width: 1; color: snName.activeFocus ? Theme.accent : Theme.divider }
                    TextInput { id: snName; anchors { fill: parent; leftMargin: 10; rightMargin: 10 } verticalAlignment: TextInput.AlignVCenter; color: Theme.text; font.pixelSize: 12; clip: true
                        Text { visible: snName.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "Name"; color: Theme.textFaint; font.pixelSize: 12 } } }
                Rectangle { Layout.fillWidth: true; implicitHeight: 34; radius: 9; color: Theme.card; border { width: 1; color: snText.activeFocus ? Theme.accent : Theme.divider }
                    TextInput { id: snText; anchors { fill: parent; leftMargin: 10; rightMargin: 10 } verticalAlignment: TextInput.AlignVCenter; color: Theme.text; font.pixelSize: 12; clip: true
                        Text { visible: snText.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "Text to insert…"; color: Theme.textFaint; font.pixelSize: 12 } } }
                Chip { text: "Add snippet"; selected: true; onClicked: { if (snName.text.trim() !== "" && snText.text !== "") { Clipboard.addSnippet(snName.text.trim(), snText.text); snName.text = ""; snText.text = ""; root.snippetList = Clipboard.snippets() } } }
            }
            ColumnLayout {
                visible: root.tab === "history" && root.shown.length === 0
                anchors.centerIn: parent
                spacing: 6
                Text { Layout.alignment: Qt.AlignHCenter; text: "📋"; font.pixelSize: 34 }
                Text { Layout.alignment: Qt.AlignHCenter; text: root.query !== "" ? "Nothing matches" : "Copy something and it appears here"; color: Theme.textDim; font.pixelSize: 13 }
            }
        }
    }
}

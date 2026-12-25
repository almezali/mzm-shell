import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.services

// Alt+Tab style switcher in most-recently-used order.
// Press the shortcut again (or Tab / arrows) to move, Enter to switch, Esc to cancel, Delete to close a window.
Flyout {
    id: root

    align: "center"
    grabKeyboard: true
    panelWidth: Math.min(Math.max(count * 176 + 48, 360), (screen ? screen.width : 1200) - 40)
    panelHeight: 232

    property int selected: 0
    readonly property var wins: {
        const byId = {}
        for (const w of Backend.windows) byId[w.id] = w
        const ordered = Backend.mru.filter(id => byId[id]).map(id => byId[id])
        for (const w of Backend.windows) if (Backend.mru.indexOf(w.id) < 0) ordered.push(w)
        return ordered
    }
    readonly property int count: wins.length

    onOpenChanged: if (open) { selected = count > 1 ? 1 : 0; Qt.callLater(() => keys.forceActiveFocus()) }

    Connections { target: UI; function onSwitcherStepChanged() { if (root.open) root.move(1) } }

    function move(delta) { if (count > 0) selected = (selected + delta + count) % count }
    function choose() {
        const w = wins[selected]
        UI.closeAll()
        if (w) Backend.focusWindow(w.id)
    }
    function iconOf(w) { const e = w.app_id ? DesktopEntries.heuristicLookup(w.app_id) : null; return e ? e.icon : String(w.app_id || "").toLowerCase() }
    function nameOf(w) { const e = w.app_id ? DesktopEntries.heuristicLookup(w.app_id) : null; return e ? e.name : (w.app_id || "Window") }

    Item {
        id: keys
        anchors.fill: parent
        focus: root.open
        Keys.onPressed: e => {
            if (e.key === Qt.Key_Tab) { root.move((e.modifiers & Qt.ShiftModifier) ? -1 : 1); e.accepted = true }
            else if (e.key === Qt.Key_Backtab || e.key === Qt.Key_Left || e.key === Qt.Key_Up) { root.move(-1); e.accepted = true }
            else if (e.key === Qt.Key_Right || e.key === Qt.Key_Down) { root.move(1); e.accepted = true }
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.choose(); e.accepted = true }
            else if (e.key === Qt.Key_Delete || e.key === Qt.Key_Backspace) { const w = root.wins[root.selected]; if (w) Backend.closeWindow(w.id); e.accepted = true }
            else if (e.key === Qt.Key_Escape) { UI.closeAll(); e.accepted = true }
        }
    }

    ColumnLayout {
        anchors { fill: parent; margins: 18 }
        spacing: 10
        RowLayout {
            Layout.fillWidth: true
            Text { text: "Windows"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } Layout.fillWidth: true }
            Text { text: "Tab · Enter · Del closes · Esc"; color: Theme.textFaint; font.pixelSize: 11 }
        }
        ListView {
            id: list
            Layout.fillWidth: true; Layout.fillHeight: true
            orientation: ListView.Horizontal
            spacing: 10
            clip: true
            model: root.wins
            currentIndex: root.selected
            boundsBehavior: Flickable.StopAtBounds
            highlightFollowsCurrentItem: true
            onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
            delegate: Rectangle {
                id: card
                required property var modelData
                required property int index
                readonly property bool on: root.selected === index
                width: 166; height: ListView.view.height
                radius: 16
                color: on ? Theme.alpha(Theme.accent, 0.22) : (cm.containsMouse ? Theme.cardHover : Theme.card)
                border { width: on ? 2 : 1; color: on ? Theme.accent : Theme.divider }
                scale: on ? 1.03 : 1
                Behavior on color { ColorAnimation { duration: Theme.dur(120) } }
                Behavior on scale { NumberAnimation { duration: Theme.dur(160); easing.type: Easing.OutBack } }
                ColumnLayout {
                    anchors { fill: parent; margins: 12 }
                    spacing: 6
                    AppIcon { Layout.alignment: Qt.AlignHCenter; size: 58; icon: root.iconOf(card.modelData); label: root.nameOf(card.modelData) }
                    Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: root.nameOf(card.modelData); color: Theme.text; font { pixelSize: 12; weight: Font.DemiBold } elide: Text.ElideRight }
                    Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: card.modelData.title || ""; color: Theme.textFaint; font.pixelSize: 10; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight }
                }
                MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; onEntered: root.selected = card.index; onClicked: root.choose() }
            }
        }
        Text { visible: root.count === 0; Layout.alignment: Qt.AlignHCenter; text: "No open windows"; color: Theme.textDim; font.pixelSize: 13 }
    }
}

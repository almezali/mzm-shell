import QtQuick
import qs.common
import qs.services

// Glass card that can be dragged around the desktop while "Edit widgets" is on.
Item {
    id: frame

    property string wid: ""
    property real defX: 0.7
    property real defY: 0.2
    default property alias content: holder.data
    property bool glass: true

    function load() {
        const w = parent ? parent.width : 0, h = parent ? parent.height : 0
        if (w <= 0 || h <= 0) return
        try {
            const m = JSON.parse(Settings.widgetsJson || "{}")
            if (m[wid]) { x = m[wid].x * w; y = m[wid].y * h; return }
        } catch (e) { }
        x = defX * w; y = defY * h
    }
    function save() {
        if (!parent || parent.width <= 0) return
        let m = {}
        try { m = JSON.parse(Settings.widgetsJson || "{}") } catch (e) { }
        m[wid] = { x: x / parent.width, y: y / parent.height }
        Settings.widgetsJson = JSON.stringify(m)
    }

    Component.onCompleted: load()
    Connections { target: frame.parent; function onWidthChanged() { if (!drag.active) frame.load() } function onHeightChanged() { if (!drag.active) frame.load() } }
    Connections { target: Settings; function onWidgetsJsonChanged() { if (!drag.active) frame.load() } }

    Rectangle {
        anchors.fill: parent
        radius: 20
        visible: frame.glass
        color: Theme.alpha(Theme.surfaceColor("panels"), Math.min(0.78, Theme.surfaceAlpha("panels")))
        border { width: UI.widgetsEdit ? 2 : 1; color: UI.widgetsEdit ? Theme.accent : Theme.stroke }
    }
    Item { id: holder; anchors.fill: parent }

    DragHandler {
        id: drag
        enabled: UI.widgetsEdit
        target: frame
        cursorShape: Qt.SizeAllCursor
        onActiveChanged: if (!active) frame.save()
    }
    Rectangle {
        visible: UI.widgetsEdit
        anchors { top: parent.top; right: parent.right; margins: 8 }
        width: 24; height: 24; radius: 12; color: Theme.accent
        Text { anchors.centerIn: parent; text: "✥"; color: Theme.onAccent; font.pixelSize: 13 }
    }
}

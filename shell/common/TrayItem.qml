import QtQuick
import Quickshell
import Quickshell.Widgets

// One system-tray icon; its menu opens towards the screen interior.
Item {
    id: tray

    property var tray_: null
    readonly property string edge: Theme.edge

    width: 30; height: 30

    Rectangle { anchors.fill: parent; radius: 9; color: tm.containsMouse ? Theme.hover : "transparent" }
    IconImage {
        anchors.centerIn: parent
        implicitSize: 18
        source: tray.tray_ ? tray.tray_.icon : ""
    }
    QsMenuAnchor {
        id: trayMenu
        menu: tray.tray_ ? tray.tray_.menu : null
        anchor.item: tray
        anchor.edges: tray.edge === "top" ? Edges.Bottom : tray.edge === "left" ? Edges.Right : tray.edge === "right" ? Edges.Left : Edges.Top
        anchor.gravity: tray.edge === "top" ? Edges.Bottom : tray.edge === "left" ? Edges.Right : tray.edge === "right" ? Edges.Left : Edges.Top
    }
    MouseArea {
        id: tm
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: m => {
            const t = tray.tray_
            if (!t) return
            if (m.button === Qt.LeftButton && !t.onlyMenu) t.activate()
            else if (m.button === Qt.MiddleButton) t.secondaryActivate()
            else if (t.hasMenu) trayMenu.open()
        }
    }
}

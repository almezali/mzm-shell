import QtQuick
import qs.services

// Soft light that follows the pointer across a glass surface.
Item {
    id: root

    property alias hovered: hover.hovered
    property real size: 460
    property real strength: 0.11
    anchors.fill: parent
    clip: true
    visible: Settings.spotlight && !Settings.reduceMotion

    HoverHandler { id: hover }

    Canvas {
        width: root.size; height: root.size
        x: hover.point.position.x - width / 2
        y: hover.point.position.y - height / 2
        opacity: hover.hovered ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 220 } }
        property real s: root.strength
        onSChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const c = width / 2
            const g = ctx.createRadialGradient(c, c, 0, c, c, c)
            g.addColorStop(0, Qt.rgba(1, 1, 1, s))
            g.addColorStop(1, Qt.rgba(1, 1, 1, 0))
            ctx.fillStyle = g
            ctx.fillRect(0, 0, width, height)
        }
    }
}

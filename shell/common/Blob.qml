import QtQuick
import qs.services

// Soft glowing orb that drifts slowly — the building block of the aurora wallpaper.
Item {
    id: root

    property color color: "#60CDFF"
    property real size: 700
    property real glow: 0.5
    property real fx: 0.5
    property real fy: 0.5
    property real driftX: 90
    property real driftY: 70
    property int period: 20000
    property bool animate: true
    property real shiftX: 0
    property real shiftY: 0

    width: size
    height: size
    x: parent.width * fx - size / 2 + shiftX
    y: parent.height * fy - size / 2 + shiftY

    // drift is driven at ~10 fps: the movement is slow, and this cuts the idle GPU load by ~85 %
    property real phase: Math.random() * 6.2832
    Timer {
        interval: 100
        repeat: true
        running: root.animate
        onTriggered: {
            root.phase += Math.PI * interval / root.period
            root.shiftX = root.driftX * Math.sin(root.phase)
            root.shiftY = root.driftY * Math.cos(root.phase * 0.77)
        }
    }

    Canvas {
        anchors.fill: parent
        onColorChanged: requestPaint()
        property color color: root.color
        property real glow: root.glow
        onGlowChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const c = width / 2
            const g = ctx.createRadialGradient(c, c, 0, c, c, c)
            g.addColorStop(0, Qt.rgba(color.r, color.g, color.b, glow))
            g.addColorStop(0.55, Qt.rgba(color.r, color.g, color.b, glow * 0.35))
            g.addColorStop(1, Qt.rgba(color.r, color.g, color.b, 0))
            ctx.fillStyle = g
            ctx.fillRect(0, 0, width, height)
        }
    }
}

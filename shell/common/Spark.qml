import QtQuick

// Smooth sparkline with gradient fill.
Canvas {
    id: root

    property var values: []
    property color color: Theme.accent
    property real minMax: 1

    antialiasing: true
    onValuesChanged: requestPaint()
    onColorChanged: requestPaint()
    onWidthChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        const v = root.values
        if (!v || v.length < 2) return
        const max = Math.max(root.minMax, Math.max.apply(null, v))
        const step = width / (v.length - 1)
        const pts = v.map((y, i) => ({ x: i * step, y: height - 3 - (height - 6) * (y / max) }))
        ctx.beginPath()
        ctx.moveTo(pts[0].x, pts[0].y)
        for (let i = 1; i < pts.length; i++) {
            const mx = (pts[i - 1].x + pts[i].x) / 2
            ctx.bezierCurveTo(mx, pts[i - 1].y, mx, pts[i].y, pts[i].x, pts[i].y)
        }
        ctx.strokeStyle = root.color
        ctx.lineWidth = 2
        ctx.lineJoin = "round"
        ctx.stroke()
        ctx.lineTo(width, height); ctx.lineTo(0, height); ctx.closePath()
        const g = ctx.createLinearGradient(0, 0, 0, height)
        g.addColorStop(0, Qt.rgba(root.color.r, root.color.g, root.color.b, 0.35))
        g.addColorStop(1, Qt.rgba(root.color.r, root.color.g, root.color.b, 0))
        ctx.fillStyle = g
        ctx.fill()
    }
}

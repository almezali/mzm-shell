import QtQuick

// Animated circular gauge.
Item {
    id: root

    property real value: 0          // 0..100
    property string label: ""
    property string caption: ""
    property color color: Theme.accent
    property real thickness: 6
    property real shown: value

    implicitWidth: 78
    implicitHeight: 78

    Behavior on shown { NumberAnimation { duration: Theme.dur(700); easing.type: Easing.OutCubic } }
    onShownChanged: canvas.requestPaint()
    onColorChanged: canvas.requestPaint()
    Connections { target: Theme; function onDarkChanged() { canvas.requestPaint() } }

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const c = width / 2, r = c - root.thickness
            ctx.lineWidth = root.thickness
            ctx.lineCap = "round"
            ctx.strokeStyle = Theme.dark ? "rgba(255,255,255,0.10)" : "rgba(0,0,0,0.10)"
            ctx.beginPath(); ctx.arc(c, c, r, 0, Math.PI * 2); ctx.stroke()
            const frac = Math.max(0.001, Math.min(1, root.shown / 100))
            ctx.strokeStyle = root.color
            ctx.beginPath(); ctx.arc(c, c, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * frac); ctx.stroke()
        }
    }
    Column {
        anchors.centerIn: parent
        spacing: -1
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.label
            color: Theme.text
            font { pixelSize: root.width * 0.22; weight: Font.DemiBold }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.caption
            color: Theme.textFaint
            font.pixelSize: root.width * 0.13
        }
    }
}

import QtQuick

// Round-rect icon button: hover glow, press squish, optional badge + tooltip.
Item {
    id: root

    property string icon: ""
    property string fallback: ""
    property string tooltip: ""
    property bool active: false
    property int badge: 0
    property real size: 40
    property real iconSize: 19
    property color iconColor: active && filled ? Theme.onAccent : Theme.text
    property bool filled: false           // accent background when active
    readonly property bool hovered: mouse.containsMouse

    signal clicked()
    signal rightClicked()
    signal middleClicked()

    implicitWidth: size
    implicitHeight: size

    Rectangle {
        id: bg
        anchors.fill: parent
        radius: Theme.radiusSmall + 2
        color: root.active && root.filled ? Theme.accent
             : root.active ? Theme.hover
             : mouse.containsMouse ? Theme.hover : "transparent"
        scale: mouse.pressed ? 0.92 : 1
        Behavior on color { ColorAnimation { duration: Theme.dur(140) } }
        Behavior on scale { NumberAnimation { duration: Theme.dur(110); easing.type: Easing.OutCubic } }

        Glyph {
            anchors.centerIn: parent
            name: root.icon
            fallback: root.fallback
            size: root.iconSize
            color: root.iconColor
        }
        Rectangle {
            visible: root.badge > 0
            width: Math.max(16, badgeText.implicitWidth + 8); height: 16; radius: 8
            anchors { top: parent.top; right: parent.right; topMargin: 2; rightMargin: 0 }
            color: Theme.accent
            Text {
                id: badgeText
                anchors.centerIn: parent
                text: root.badge > 9 ? "9+" : root.badge
                color: Theme.onAccent
                font { pixelSize: 10; weight: Font.Bold }
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: m => {
            if (m.button === Qt.RightButton) root.rightClicked()
            else if (m.button === Qt.MiddleButton) root.middleClicked()
            else root.clicked()
        }
    }

    Timer { id: tipDelay; interval: 450; running: mouse.containsMouse && root.tooltip !== "" }
    Rectangle {
        id: tip
        visible: opacity > 0.01
        opacity: tipDelay.running ? 0 : (mouse.containsMouse && root.tooltip !== "" ? 1 : 0)
        Behavior on opacity { NumberAnimation { duration: Theme.dur(120) } }
        z: 100
        x: Theme.edge === "left" ? root.width + 8 : (Theme.edge === "right" ? -width - 8 : (root.width - width) / 2)
        y: Theme.edge === "top" ? root.height + 8 : (Theme.vertical ? (root.height - height) / 2 : -height - 8)
        width: tipText.implicitWidth + 18; height: 26; radius: 8
        color: Theme.dark ? "#F0222630" : "#F0FFFFFF"
        border { width: 1; color: Theme.stroke }
        Text {
            id: tipText
            anchors.centerIn: parent
            text: root.tooltip
            color: Theme.text
            font.pixelSize: 11
        }
    }
}

import QtQuick
import qs.services

// One app in the dock — works on every bar edge.
Item {
    id: di

    property var item
    readonly property string edge: Theme.edge
    readonly property bool vertical: Theme.vertical
    readonly property int count: item ? item.windows.length : 0
    property int cycle: 0

    width: Settings.dockIconSize + 18
    height: Settings.dockIconSize + 18

    Rectangle {
        anchors.fill: parent
        radius: 14
        color: dm.containsMouse ? Theme.hover : (di.item && di.item.focused ? Theme.card : "transparent")
        Behavior on color { ColorAnimation { duration: Theme.dur(140) } }
    }

    // hover lift moves the icon towards the screen interior
    readonly property real liftX: vertical ? (edge === "left" ? 1 : -1) : 0
    readonly property real liftY: !vertical ? (edge === "top" ? 1 : -1) : 0
    AppIcon {
        id: ic
        anchors.centerIn: parent
        size: Settings.dockIconSize
        icon: di.item ? di.item.icon : ""
        label: di.item ? di.item.name : ""
        scale: dm.pressed ? 0.86 : (dm.containsMouse ? (Settings.magnify ? 1.22 : 1.06) : 1)
        transform: Translate {
            id: lift
            x: dm.containsMouse ? di.liftX * 4 : 0
            y: dm.containsMouse ? di.liftY * 4 : 0
            Behavior on x { NumberAnimation { duration: Theme.dur(160); easing.type: Easing.OutBack } }
            Behavior on y { NumberAnimation { duration: Theme.dur(160); easing.type: Easing.OutBack } }
        }
        Behavior on scale { NumberAnimation { duration: Theme.dur(160); easing.type: Easing.OutBack; easing.overshoot: 1.6 } }
    }

    // running indicator on the bar's outer edge
    Item {
        anchors {
            bottom: di.edge === "bottom" ? parent.bottom : undefined
            top: di.edge === "top" ? parent.top : undefined
            left: di.edge === "left" ? parent.left : undefined
            right: di.edge === "right" ? parent.right : undefined
            horizontalCenter: di.vertical ? undefined : parent.horizontalCenter
            verticalCenter: di.vertical ? parent.verticalCenter : undefined
            margins: 3
        }
        width: di.vertical ? 4 : dots.implicitWidth
        height: di.vertical ? dotsV.implicitHeight : 4
        Row {
            id: dots
            visible: !di.vertical
            spacing: 3
            Repeater {
                model: Math.min(di.count, 3)
                Rectangle {
                    required property int index
                    width: di.item.focused && index === 0 ? 14 : 5; height: 4; radius: 2
                    color: di.item.focused ? Theme.accent : Theme.textDim
                    Behavior on width { NumberAnimation { duration: Theme.dur(220); easing.type: Easing.OutBack } }
                }
            }
        }
        Column {
            id: dotsV
            visible: di.vertical
            spacing: 3
            Repeater {
                model: Math.min(di.count, 3)
                Rectangle {
                    required property int index
                    height: di.item.focused && index === 0 ? 14 : 5; width: 4; radius: 2
                    color: di.item.focused ? Theme.accent : Theme.textDim
                    Behavior on height { NumberAnimation { duration: Theme.dur(220); easing.type: Easing.OutBack } }
                }
            }
        }
    }

    SequentialAnimation {
        id: bounce
        NumberAnimation { target: lift; property: di.vertical ? "x" : "y"; to: (di.vertical ? di.liftX : di.liftY) * 14; duration: Theme.dur(180); easing.type: Easing.OutQuad }
        NumberAnimation { target: lift; property: di.vertical ? "x" : "y"; to: 0; duration: Theme.dur(260); easing.type: Easing.OutBounce }
        NumberAnimation { target: lift; property: di.vertical ? "x" : "y"; to: (di.vertical ? di.liftX : di.liftY) * 8; duration: Theme.dur(160); easing.type: Easing.OutQuad }
        NumberAnimation { target: lift; property: di.vertical ? "x" : "y"; to: 0; duration: Theme.dur(220); easing.type: Easing.OutBounce }
    }

    MouseArea {
        id: dm
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: m => {
            const it = di.item
            const wins = it.windows
            if (m.button === Qt.RightButton) {
                Settings.togglePin(it.entry ? it.entry.id : it.key)
            } else if (m.button === Qt.MiddleButton) {
                if (wins.length > 0) Backend.closeWindow(wins[wins.length - 1].id)
                else if (it.entry) it.entry.execute()
            } else if (wins.length === 0) {
                if (it.entry) { bounce.start(); it.entry.execute(); Settings.addRecent(it.entry.id) }
            } else if (wins.length === 1) {
                Backend.focusWindow(wins[0].id)
            } else {
                di.cycle = (di.cycle + 1) % wins.length
                Backend.focusWindow(wins[di.cycle].id)
            }
        }
    }

    Rectangle {
        visible: opacity > 0.01
        opacity: dm.containsMouse ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.dur(120) } }
        x: di.edge === "left" ? parent.width + 12 : (di.edge === "right" ? -width - 12 : (parent.width - width) / 2)
        y: di.edge === "top" ? parent.height + 12 : (di.vertical ? (parent.height - height) / 2 : -height - 12)
        width: tt.implicitWidth + 20; height: 28; radius: 9
        color: Theme.dark ? "#F0222630" : "#F0FFFFFF"
        border { width: 1; color: Theme.stroke }
        Text {
            id: tt
            anchors.centerIn: parent
            text: (di.item ? di.item.name : "") + (di.count > 1 ? "  ·  " + di.count : "")
            color: Theme.text
            font.pixelSize: 12
        }
    }
}

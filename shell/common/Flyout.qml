import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.services

// Full-screen click-catcher (closes on outside click) hosting one animated card.
PanelWindow {
    id: win

    property bool open: false
    property string align: "right"       // right | center | left
    property int panelWidth: 380
    property int panelHeight: 520
    property bool grabKeyboard: false
    property int bottomGap: Math.max(56, Settings.dockIconSize + 26) + 12
    default property alias content: body.data
    property alias card: card

    visible: open || card.opacity > 0.01
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    margins.bottom: bottomGap
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "mzm-shell:flyout"
    WlrLayershell.keyboardFocus: win.open && win.grabKeyboard ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Item {
        anchors.fill: parent
        focus: win.open
        Keys.onEscapePressed: UI.closeAll()
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: UI.closeAll()
    }

    Rectangle {
        id: card
        width: win.panelWidth
        height: win.panelHeight
        x: win.align === "right" ? parent.width - width - 12
         : win.align === "left" ? 12
         : (parent.width - width) / 2
        y: parent.height - height - 6 + (win.open ? 0 : 24)
        opacity: win.open ? 1 : 0
        scale: win.open ? 1 : 0.95
        transformOrigin: Item.Bottom
        radius: Theme.radiusLarge
        color: Theme.flyout
        border { width: 1; color: Theme.stroke }

        Behavior on y { NumberAnimation { duration: Theme.dur(280); easing.type: Easing.OutBack; easing.overshoot: 0.7 } }
        Behavior on opacity { NumberAnimation { duration: Theme.dur(200); easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: Theme.dur(260); easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: Theme.dur(250) } }

        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Theme.shadow
            shadowBlur: 1.0
            shadowVerticalOffset: 10
            shadowOpacity: 0.9
        }

        // glassy top sheen
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.sheen }
                GradientStop { position: 0.28; color: "transparent" }
            }
        }
        MouseArea { anchors.fill: parent }   // swallow clicks inside the card
        Item { id: body; anchors.fill: parent }
    }
}

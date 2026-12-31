import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.services

// Full-screen click-catcher (closes on outside click) hosting one animated card.
BlurPanel {
    id: win

    property string surface: "panels"      // panels | launcher | settings — picks the transparency & blur switches

    blurItem: card
    blurRadius: Theme.radiusLarge
    blurEnabled: Theme.blurOn(surface)

    property bool open: false
    property string align: "right"       // right | center | left
    property int panelWidth: 380
    property int panelHeight: 520
    property bool grabKeyboard: false
    readonly property int gap: Theme.barZone
    readonly property string edge: Theme.edge
    default property alias content: body.data
    property alias card: card

    visible: open || card.opacity > 0.01
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    margins.bottom: edge === "bottom" ? gap : 0
    margins.top: edge === "top" ? gap : 0
    margins.left: edge === "left" ? gap : 0
    margins.right: edge === "right" ? gap : 0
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

    // `card` animates as one unit; only its static background is rendered into a shadow layer,
    // so scrolling / hovering inside never re-renders the expensive blur shader.
    Item {
        id: card
        width: win.panelWidth
        height: win.panelHeight
        x: (Theme.vertical ? (win.edge === "left" ? 6 : parent.width - width - 6)
            : (win.align === "right" ? parent.width - width - 12 : win.align === "left" ? 12 : (parent.width - width) / 2))
           + (win.open ? 0 : (win.edge === "left" ? -24 : (win.edge === "right" ? 24 : 0)))
        y: (win.edge === "top" ? 6
            : (win.edge === "bottom" ? parent.height - height - 6
               : (win.align === "center" ? (parent.height - height) / 2 : parent.height - height - 12)))
           + (win.open ? 0 : (win.edge === "top" ? -24 : (win.edge === "bottom" ? 24 : 0)))
        opacity: win.open ? 1 : 0
        scale: win.open ? 1 : 0.95
        transformOrigin: win.edge === "top" ? Item.Top : (win.edge === "left" ? Item.Left : (win.edge === "right" ? Item.Right : Item.Bottom))

        Behavior on y { NumberAnimation { duration: Theme.dur(280); easing.type: Easing.OutBack; easing.overshoot: 0.7 } }
        Behavior on x { NumberAnimation { duration: Theme.dur(280); easing.type: Easing.OutBack; easing.overshoot: 0.7 } }
        Behavior on opacity { NumberAnimation { duration: Theme.dur(200); easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: Theme.dur(260); easing.type: Easing.OutCubic } }

        Rectangle {
            id: bg
            anchors.fill: parent
            radius: Theme.radiusLarge
            color: Theme.surfaceColor(win.surface)
            border { width: 1; color: Theme.stroke }
            Behavior on color { ColorAnimation { duration: Theme.dur(250) } }
            layer.enabled: card.opacity > 0.01
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: Theme.shadow
                shadowBlur: 0.9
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
        }
        Spotlight { }
        MouseArea { anchors.fill: parent }   // swallow clicks inside the card
        Item { id: body; anchors.fill: parent }
    }

    // when a panel is created already open (first use before it was pre-loaded), still run its "opened" handlers
    Component.onCompleted: if (open) openChanged()
}

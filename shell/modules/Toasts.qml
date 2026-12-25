import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import qs.common
import qs.services

// Pop-up notifications (top-right). Hover pauses the timer; critical ones stay.
PanelWindow {
    id: win

    readonly property bool active: (Backend.focusedOutput || UI.screenName) === (screen ? screen.name : "")

    visible: active && UI.popups.length > 0
    anchors { top: true; right: true; bottom: true }
    margins.top: Theme.edge === "top" ? Theme.barZone : 0
    margins.right: Theme.edge === "right" ? Theme.barZone : 0
    implicitWidth: 430
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region { item: stack }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "mzm-shell:toasts"

    Column {
        id: stack
        anchors { top: parent.top; right: parent.right; topMargin: 16; rightMargin: 16 }
        width: 390
        spacing: 10

        Repeater {
            model: UI.popups
            delegate: Item {
                id: toast
                required property var modelData
                property bool shown: false
                width: stack.width
                height: card.implicitHeight
                x: shown ? 0 : 440
                opacity: shown ? 1 : 0
                Component.onCompleted: shown = true
                Behavior on x { NumberAnimation { duration: Theme.dur(420); easing.type: Easing.OutBack; easing.overshoot: 0.9 } }
                Behavior on opacity { NumberAnimation { duration: Theme.dur(240) } }

                HoverHandler { id: hover }
                Timer {
                    interval: toast.modelData.expireTimeout > 0 ? toast.modelData.expireTimeout * 1000 : Settings.toastSeconds * 1000
                    running: !hover.hovered && toast.modelData.urgency !== NotificationUrgency.Critical
                    onTriggered: Notifs.dropPopup(toast.modelData)
                }
                NotifCard {
                    id: card
                    width: parent.width
                    n: toast.modelData
                    toast: true
                    onDismissed: Notifs.dropPopup(toast.modelData)
                }
            }
        }
    }
}

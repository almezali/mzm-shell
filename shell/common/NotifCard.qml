import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Notifications

// One notification, used both in toasts and in the notification centre.
Rectangle {
    id: card

    property var n
    property bool toast: false
    readonly property bool critical: n && n.urgency === NotificationUrgency.Critical

    implicitHeight: content.implicitHeight + 26
    radius: Theme.radius
    color: toast ? Theme.surfaceColor("toasts") : (hov.hovered ? Theme.cardHover : Theme.card)
    border { width: 1; color: critical ? Theme.danger : (toast ? Theme.stroke : Theme.divider) }
    Behavior on color { ColorAnimation { duration: Theme.dur(120) } }

    function invokeDefault() {
        if (!n) return
        for (const a of n.actions) if (a.identifier === "default") { a.invoke(); return }
    }

    HoverHandler { id: hov }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: card.invokeDefault()
    }

    RowLayout {
        id: content
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 13 }
        spacing: 12

        Item {
            Layout.preferredWidth: 40; Layout.preferredHeight: 40
            Layout.alignment: Qt.AlignTop
            Image {
                id: pic
                anchors.fill: parent
                visible: source != "" && status === Image.Ready
                source: card.n && card.n.image ? card.n.image : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
            AppIcon {
                visible: !pic.visible
                anchors.fill: parent
                size: 40
                icon: card.n ? card.n.appIcon : ""
                label: card.n ? card.n.appName : ""
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: card.n ? card.n.appName : ""
                    color: Theme.textFaint
                    font { pixelSize: 11; weight: Font.Medium; capitalization: Font.AllUppercase; letterSpacing: 0.6 }
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
                Rectangle {
                    visible: hov.hovered || card.toast
                    Layout.preferredWidth: 22; Layout.preferredHeight: 22; radius: 11
                    color: xm.containsMouse ? Theme.hover : "transparent"
                    Text { anchors.centerIn: parent; text: "✕"; color: Theme.textDim; font.pixelSize: 11 }
                    MouseArea {
                        id: xm
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: { if (card.n) card.n.dismiss(); card.dismissed() }
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                text: card.n ? card.n.summary : ""
                color: Theme.text
                font { pixelSize: 14; weight: Font.DemiBold }
                elide: Text.ElideRight
            }
            Text {
                visible: text !== ""
                Layout.fillWidth: true
                text: card.n ? card.n.body : ""
                textFormat: Text.StyledText
                color: Theme.textDim
                font.pixelSize: 12
                wrapMode: Text.Wrap
                maximumLineCount: card.toast ? 3 : 4
                elide: Text.ElideRight
            }
            Flow {
                visible: card.n && card.n.actions.length > 0
                Layout.fillWidth: true
                Layout.topMargin: 4
                spacing: 6
                Repeater {
                    model: card.n ? card.n.actions : []
                    delegate: Rectangle {
                        id: btn
                        required property var modelData
                        visible: modelData.identifier !== "default"
                        implicitWidth: lbl.implicitWidth + 22; implicitHeight: 28; radius: 8
                        color: bm.containsMouse ? Theme.accent : Theme.alpha(Theme.accent, 0.22)
                        Behavior on color { ColorAnimation { duration: Theme.dur(120) } }
                        Text { id: lbl; anchors.centerIn: parent; text: btn.modelData.text; color: bm.containsMouse ? Theme.onAccent : Theme.text; font { pixelSize: 12; weight: Font.Medium } }
                        MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; onClicked: btn.modelData.invoke() }
                    }
                }
            }
        }
    }

    signal dismissed()
}

import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services

Flickable {
    id: page
    contentHeight: col.implicitHeight + 8
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    component Field: Rectangle {
        id: f
        property alias text: ti.text
        property string placeholder: ""
        signal edited(string value)
        Layout.fillWidth: true; implicitHeight: 36; radius: 9; color: Theme.card
        border { width: 1.5; color: ti.activeFocus ? Theme.accent : Theme.divider }
        TextInput {
            id: ti
            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.text; font.pixelSize: 12; clip: true; selectByMouse: true
            onEditingFinished: f.edited(text)
            Text { visible: ti.text === "" && !ti.activeFocus; anchors.verticalCenter: parent.verticalCenter; text: f.placeholder; color: Theme.textFaint; font.pixelSize: 12 }
        }
    }

    ColumnLayout {
        id: col
        width: page.width
        spacing: 14

        Text { text: "Scenes & automation"; color: Theme.text; font { pixelSize: 22; weight: Font.Bold } }
        Text { text: "A scene changes a few settings while it is active and puts everything back afterwards. Only one scene is active at a time (top of the list wins)."; color: Theme.textFaint; font.pixelSize: 11; wrapMode: Text.Wrap; Layout.fillWidth: true }

        Repeater {
            model: Scenes.defs
            delegate: Rectangle {
                id: card
                required property var modelData
                readonly property bool on: Scenes.current === modelData.id
                Layout.fillWidth: true
                implicitHeight: cc.implicitHeight + 24
                radius: Theme.radius
                color: on ? Theme.alpha(Theme.accent, 0.16) : Theme.card
                border { width: on ? 2 : 1; color: on ? Theme.accent : Theme.divider }
                ColumnLayout {
                    id: cc
                    anchors { fill: parent; margins: 12 }
                    spacing: 8
                    RowLayout {
                        Layout.fillWidth: true
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 0
                            Text { text: card.modelData.name + (card.on ? "   ● active" : ""); color: card.on ? Theme.accent : Theme.text; font { pixelSize: 14; weight: Font.DemiBold } }
                            Text { text: card.modelData.note; color: Theme.textFaint; font.pixelSize: 11; wrapMode: Text.Wrap; Layout.fillWidth: true }
                        }
                        Chip { text: Scenes.manual[card.modelData.id] ? "Stop" : "Start now"; selected: !!Scenes.manual[card.modelData.id]; onClicked: Scenes.toggleManual(card.modelData.id) }
                    }
                    SwitchRow { visible: !card.modelData.manual; title: "Start automatically"; checked: Scenes.enabled(card.modelData.id); onToggled: Scenes.setConfig(card.modelData.id, "enabled", !Scenes.enabled(card.modelData.id)) }
                    ColumnLayout {
                        visible: card.modelData.appsDefault !== undefined
                        Layout.fillWidth: true; spacing: 4
                        Text { text: "Start when a window whose app id contains…  (comma separated)"; color: Theme.textDim; font.pixelSize: 11 }
                        Field { text: Scenes.option(card.modelData.id, "apps", card.modelData.appsDefault); onEdited: v => Scenes.setConfig(card.modelData.id, "apps", v) }
                    }
                    ColumnLayout {
                        visible: card.modelData.timed === true
                        Layout.fillWidth: true; spacing: 2
                        ValueSlider { title: "From"; from: 0; to: 23; value: Scenes.option(card.modelData.id, "from", card.modelData.fromDefault); suffix: ":00"; onCommitted: v => Scenes.setConfig(card.modelData.id, "from", v) }
                        ValueSlider { title: "Until"; from: 0; to: 23; value: Scenes.option(card.modelData.id, "to", card.modelData.toDefault); suffix: ":00"; onCommitted: v => Scenes.setConfig(card.modelData.id, "to", v) }
                    }
                    ValueSlider {
                        visible: card.modelData.id === "battery"
                        title: "Only below"; from: 10; to: 100; stepSize: 5; value: Scenes.option("battery", "below", 100); suffix: " %"
                        onCommitted: v => Scenes.setConfig("battery", "below", v)
                    }
                }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        Text { text: "Hooks"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } }
        Text { text: "Run your own command when something happens. The command can read $MZM_EVENT and $MZM_ARG."; color: Theme.textFaint; font.pixelSize: 11; wrapMode: Text.Wrap; Layout.fillWidth: true }
        Repeater {
            model: Hooks.events
            delegate: ColumnLayout {
                required property string modelData
                Layout.fillWidth: true; spacing: 3
                Text { text: modelData; color: Theme.textDim; font.pixelSize: 11 }
                Field { text: Hooks.commandFor(modelData); placeholder: "e.g. notify-send \"$MZM_EVENT\" \"$MZM_ARG\""; onEdited: v => Hooks.setCommand(modelData, v) }
            }
        }
    }
}

import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services

Flickable {
    id: page
    contentHeight: col.implicitHeight + 8
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    ColumnLayout {
        id: col
        width: page.width
        spacing: 14

        Text { text: "Power & idle"; color: Theme.text; font { pixelSize: 22; weight: Font.Bold } }

        SwitchRow { title: "Keep awake (caffeine)"; description: "Pauses every idle action below until you turn it off"; checked: UI.caffeine; onToggled: UI.caffeine = !UI.caffeine }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        Text { text: "When you are away"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } }
        Text { visible: !Idle.available; text: "Idle detection is not available in this Quickshell build."; color: Theme.warning; font.pixelSize: 11; wrapMode: Text.Wrap; Layout.fillWidth: true }
        ValueSlider { title: "Lock the screen after (0 = never)"; from: 0; to: 60; value: Settings.idleLockMin; suffix: " min"; onCommitted: v => Settings.idleLockMin = v }
        ValueSlider { title: "Turn the monitors off after (0 = never)"; from: 0; to: 60; value: Settings.idleScreenOffMin; suffix: " min"; onCommitted: v => Settings.idleScreenOffMin = v }
        ValueSlider { title: "Suspend after (0 = never)"; from: 0; to: 120; value: Settings.idleSuspendMin; suffix: " min"; onCommitted: v => Settings.idleSuspendMin = v }
        Text { text: "Lock command"; color: Theme.textDim; font.pixelSize: 12 }
        Rectangle {
            Layout.fillWidth: true; implicitHeight: 36; radius: 9; color: Theme.card
            border { width: 1.5; color: lockCmd.activeFocus ? Theme.accent : Theme.divider }
            TextInput { id: lockCmd; anchors { fill: parent; leftMargin: 10; rightMargin: 10 } verticalAlignment: TextInput.AlignVCenter; color: Theme.text; font.pixelSize: 12; clip: true; text: Settings.lockCommand; onEditingFinished: Settings.lockCommand = text }
        }
        Text { text: "Use the locker you already have (swaylock, gtklock…). A built-in lock screen is not included on purpose: it cannot be tested safely without risking a locked-out session."; color: Theme.textFaint; font.pixelSize: 11; wrapMode: Text.Wrap; Layout.fillWidth: true }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        Text { text: "Power profile"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } }
        Text { visible: Backend.powerProfile === ""; text: "power-profiles-daemon was not found."; color: Theme.warning; font.pixelSize: 11 }
        Flow {
            visible: Backend.powerProfile !== ""
            Layout.fillWidth: true; spacing: 8
            Chip { text: "Power saver"; selected: Backend.powerProfile === "power-saver"; onClicked: Backend.setPowerProfile("power-saver") }
            Chip { text: "Balanced"; selected: Backend.powerProfile === "balanced"; onClicked: Backend.setPowerProfile("balanced") }
            Chip { text: "Performance"; selected: Backend.powerProfile === "performance"; onClicked: Backend.setPowerProfile("performance") }
        }
        Text {
            visible: Backend.battery >= 0
            text: "Battery " + Backend.battery + " %" + (Backend.charging ? " — charging" : "")
            color: Theme.textDim; font.pixelSize: 12
        }
        Text { text: "Tip: the “On battery” scene (Scenes & automation) switches to power saver automatically when you unplug."; color: Theme.textFaint; font.pixelSize: 11; wrapMode: Text.Wrap; Layout.fillWidth: true }
    }
}

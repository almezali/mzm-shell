import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services

Flickable {
    id: page

    property string layoutText: ""
    contentHeight: col.implicitHeight + 8
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    readonly property var langs: [
        { id: "us", l: "English" }, { id: "ara", l: "Arabic" }, { id: "fr", l: "French" }, { id: "de", l: "German" },
        { id: "es", l: "Spanish" }, { id: "ru", l: "Russian" }, { id: "tr", l: "Turkish" }, { id: "ir", l: "Persian" },
        { id: "it", l: "Italian" }, { id: "pt", l: "Portuguese" }
    ]
    readonly property var switchKeys: [
        { id: "grp:alt_shift_toggle", l: "Alt + Shift" }, { id: "grp:win_space_toggle", l: "Super + Space" },
        { id: "grp:ctrl_shift_toggle", l: "Ctrl + Shift" }, { id: "grp:caps_toggle", l: "Caps Lock" }, { id: "", l: "None" }
    ]

    function layouts() { const s = NiriConfig.get("keyboard-layout", "us"); return s.split(",").map(x => x.trim()).filter(x => x !== "") }
    function options() { const s = NiriConfig.get("keyboard-options", ""); return s.split(",").map(x => x.trim()).filter(x => x !== "") }
    function toggleLang(id) {
        const l = layouts(), i = l.indexOf(id)
        if (i >= 0) { if (l.length > 1) l.splice(i, 1) } else l.push(id)
        NiriConfig.set("keyboard-layout", l.join(","))
    }
    function setSwitchKey(id) {
        const rest = options().filter(o => o.indexOf("grp:") !== 0)
        if (id !== "") rest.push(id)
        NiriConfig.set("keyboard-options", rest.join(","))
    }
    function toggleOption(id) {
        const l = options(), i = l.indexOf(id)
        if (i >= 0) l.splice(i, 1); else l.push(id)
        NiriConfig.set("keyboard-options", l.join(","))
    }
    readonly property string currentSwitch: { const o = options().filter(x => x.indexOf("grp:") === 0); return o.length ? o[0] : "" }

    Component.onCompleted: NiriConfig.reload()

    ColumnLayout {
        id: col
        width: page.width
        spacing: 14

        Text { text: "Input"; color: Theme.text; font { pixelSize: 22; weight: Font.Bold } }

        // live layouts
        Text { text: "Active layout"; color: Theme.textDim; font.pixelSize: 12 }
        Repeater {
            model: Backend.keyboardLayouts
            delegate: Rectangle {
                id: row
                required property string modelData
                required property int index
                readonly property bool on: Backend.keyboardIndex === index
                Layout.fillWidth: true
                implicitHeight: 48; radius: Theme.radius
                color: on ? Theme.alpha(Theme.accent, 0.2) : (rm.containsMouse ? Theme.cardHover : Theme.card)
                border { width: on ? 2 : 1; color: on ? Theme.accent : Theme.divider }
                RowLayout {
                    anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                    spacing: 12
                    Rectangle {
                        Layout.preferredWidth: 38; Layout.preferredHeight: 26; radius: 8
                        color: row.on ? Theme.accent : Theme.hover
                        Text { anchors.centerIn: parent; text: Backend.layoutCode(row.modelData); color: row.on ? Theme.onAccent : Theme.text; font { pixelSize: 12; weight: Font.Bold } }
                    }
                    Text { text: row.modelData; color: Theme.text; font.pixelSize: 13; Layout.fillWidth: true }
                    Text { visible: row.on; text: "Active"; color: Theme.accent; font { pixelSize: 11; weight: Font.DemiBold } }
                }
                MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Backend.switchLayout(row.index) }
            }
        }
        Text { visible: Backend.keyboardLayouts.length === 0; text: "Layouts are read from Niri. Nothing to show right now."; color: Theme.textFaint; font.pixelSize: 12 }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        Text { text: "Keyboard languages (saved in the niri config)"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } }
        Flow {
            Layout.fillWidth: true; spacing: 6
            Repeater {
                model: page.langs
                delegate: Chip { required property var modelData; text: modelData.l; selected: page.layouts().indexOf(modelData.id) >= 0; onClicked: page.toggleLang(modelData.id) }
            }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            Rectangle {
                Layout.fillWidth: true; implicitHeight: 36; radius: 9; color: Theme.card
                border { width: 1.5; color: customLayouts.activeFocus ? Theme.accent : Theme.divider }
                TextInput {
                    id: customLayouts
                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.text; font.pixelSize: 13; clip: true
                    text: NiriConfig.get("keyboard-layout", "us")
                    onAccepted: NiriConfig.set("keyboard-layout", text.replace(/\s+/g, ""))
                }
            }
            Chip { text: "Apply"; selected: true; onClicked: NiriConfig.set("keyboard-layout", customLayouts.text.replace(/\s+/g, "")) }
        }
        Text { text: "Any xkb code works, comma separated — for example  us,ara,fr"; color: Theme.textFaint; font.pixelSize: 11 }

        Text { text: "Switch layouts with"; color: Theme.textDim; font.pixelSize: 12 }
        Flow {
            Layout.fillWidth: true; spacing: 6
            Repeater {
                model: page.switchKeys
                delegate: Chip { required property var modelData; text: modelData.l; selected: page.currentSwitch === modelData.id; onClicked: page.setSwitchKey(modelData.id) }
            }
        }
        Flow {
            Layout.fillWidth: true; spacing: 6
            Chip { text: "Caps Lock → Escape"; selected: page.options().indexOf("caps:escape") >= 0; onClicked: page.toggleOption("caps:escape") }
            Chip { text: "Caps Lock → Ctrl"; selected: page.options().indexOf("ctrl:nocaps") >= 0; onClicked: page.toggleOption("ctrl:nocaps") }
        }

        ValueSlider { title: "Key repeat delay"; from: 150; to: 1000; stepSize: 10; value: NiriConfig.get("repeat-delay", 600); suffix: " ms"; onCommitted: v => NiriConfig.set("repeat-delay", v) }
        ValueSlider { title: "Key repeat rate"; from: 10; to: 80; value: NiriConfig.get("repeat-rate", 25); suffix: " /s"; onCommitted: v => NiriConfig.set("repeat-rate", v) }
        SwitchRow { title: "Num Lock on at login"; checked: NiriConfig.get("numlock", false); onToggled: NiriConfig.set("numlock", !NiriConfig.get("numlock", false)) }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        Text { text: "Touchpad"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } }
        SwitchRow { title: "Tap to click"; checked: NiriConfig.get("touchpad-tap", false); onToggled: NiriConfig.set("touchpad-tap", !NiriConfig.get("touchpad-tap", false)) }
        SwitchRow { title: "Natural scrolling"; checked: NiriConfig.get("touchpad-natural-scroll", false); onToggled: NiriConfig.set("touchpad-natural-scroll", !NiriConfig.get("touchpad-natural-scroll", false)) }
        SwitchRow { title: "Disable while typing"; checked: NiriConfig.get("touchpad-dwt", false); onToggled: NiriConfig.set("touchpad-dwt", !NiriConfig.get("touchpad-dwt", false)) }
        ValueSlider { title: "Pointer speed"; from: -1; to: 1; stepSize: 0.05; decimals: 2; value: NiriConfig.get("touchpad-accel-speed", 0); onCommitted: v => NiriConfig.set("touchpad-accel-speed", v) }

        Text { text: "Mouse"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } Layout.topMargin: 6 }
        RowLayout {
            spacing: 6
            Text { text: "Acceleration"; color: Theme.textDim; font.pixelSize: 12 }
            Chip { text: "Adaptive"; selected: NiriConfig.get("mouse-accel-profile", "adaptive") === "adaptive"; onClicked: NiriConfig.set("mouse-accel-profile", "adaptive") }
            Chip { text: "Flat"; selected: NiriConfig.get("mouse-accel-profile", "adaptive") === "flat"; onClicked: NiriConfig.set("mouse-accel-profile", "flat") }
        }
        ValueSlider { title: "Pointer speed"; from: -1; to: 1; stepSize: 0.05; decimals: 2; value: NiriConfig.get("mouse-accel-speed", 0); onCommitted: v => NiriConfig.set("mouse-accel-speed", v) }
        SwitchRow { title: "Natural scrolling"; checked: NiriConfig.get("mouse-natural-scroll", false); onToggled: NiriConfig.set("mouse-natural-scroll", !NiriConfig.get("mouse-natural-scroll", false)) }

        Text { visible: NiriConfig.error !== ""; text: NiriConfig.error; color: Theme.danger; font.pixelSize: 11; wrapMode: Text.Wrap; Layout.fillWidth: true }
        Text { visible: NiriConfig.notice !== "" && NiriConfig.error === ""; text: NiriConfig.notice; color: Theme.success; font.pixelSize: 11 }
    }
}

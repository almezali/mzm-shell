import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services

Flickable {
    id: page
    contentHeight: col.implicitHeight + 8
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    function flag(key) { return NiriConfig.get(key, false) }
    function toggle(key) { NiriConfig.set(key, !flag(key)) }
    function action(name) { Backend.act(["niri-action", name]) }
    Component.onCompleted: NiriConfig.reload()

    ColumnLayout {
        id: col
        width: page.width
        spacing: 14

        Text { text: "Niri"; color: Theme.text; font { pixelSize: 22; weight: Font.Bold } }
        Text {
            text: NiriConfig.loaded ? "Editing " + NiriConfig.path + " — every change is validated first and a backup is kept." : "Cannot read the niri config yet."
            color: NiriConfig.loaded ? Theme.textFaint : Theme.warning
            font.pixelSize: 11; wrapMode: Text.Wrap; Layout.fillWidth: true
        }

        // quick actions
        Text { text: "Quick actions"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } }
        Flow {
            Layout.fillWidth: true; spacing: 6
            Chip { text: "Overview"; onClicked: { UI.closeAll(); page.action("toggle-overview") } }
            Chip { text: "Screenshot (select)"; onClicked: { UI.closeAll(); page.action("screenshot") } }
            Chip { text: "Screenshot screen"; onClicked: { UI.closeAll(); page.action("screenshot-screen") } }
            Chip { text: "Screenshot window"; onClicked: { UI.closeAll(); page.action("screenshot-window") } }
            Chip { text: "Shortcuts list"; onClicked: { UI.closeAll(); page.action("show-hotkey-overlay") } }
            Chip { text: "Monitors off"; onClicked: page.action("power-off-monitors") }
            Chip { text: "Monitors on"; onClicked: page.action("power-on-monitors") }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        Text { text: "Layout"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } }
        ValueSlider { title: "Gaps between windows"; from: 0; to: 48; value: NiriConfig.get("gaps", 16); suffix: " px"; onCommitted: v => NiriConfig.set("gaps", v) }
        ValueSlider { title: "Focus ring width"; from: 0; to: 12; value: NiriConfig.get("focus-ring-width", 4); suffix: " px"; onCommitted: v => NiriConfig.set("focus-ring-width", v) }
        SwitchRow { title: "Hide focus ring"; checked: page.flag("focus-ring-off"); onToggled: page.toggle("focus-ring-off") }
        ValueSlider { title: "Border width"; from: 0; to: 12; value: NiriConfig.get("border-width", 4); suffix: " px"; onCommitted: v => NiriConfig.set("border-width", v) }
        SwitchRow { title: "Hide window borders"; checked: page.flag("border-off"); onToggled: page.toggle("border-off") }
        SwitchRow { title: "Center a lone column"; checked: page.flag("always-center-single-column"); onToggled: page.toggle("always-center-single-column") }
        RowLayout {
            spacing: 6
            Text { text: "Center focused column"; color: Theme.textDim; font.pixelSize: 12 }
            Repeater {
                model: ["never", "on-overflow", "always"]
                delegate: Chip { required property string modelData; text: modelData; selected: NiriConfig.get("center-focused-column", "never") === modelData; onClicked: NiriConfig.set("center-focused-column", modelData) }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        Text { text: "Blur (Niri 26.04+)"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } }
        SwitchRow { title: "Turn all blur off"; checked: page.flag("blur-off"); onToggled: page.toggle("blur-off") }
        ValueSlider { title: "Blur passes (smoothness, costs GPU)"; from: 1; to: 8; value: NiriConfig.get("blur-passes", 3); onCommitted: v => NiriConfig.set("blur-passes", v) }
        ValueSlider { title: "Blur offset (free smoothness)"; from: 1; to: 10; stepSize: 0.5; decimals: 1; value: NiriConfig.get("blur-offset", 3); onCommitted: v => NiriConfig.set("blur-offset", v) }
        ValueSlider { title: "Noise (reduces banding)"; from: 0; to: 0.1; stepSize: 0.01; decimals: 2; value: NiriConfig.get("blur-noise", 0.02); onCommitted: v => NiriConfig.set("blur-noise", v) }
        ValueSlider { title: "Saturation"; from: 0.5; to: 2; stepSize: 0.1; decimals: 1; value: NiriConfig.get("blur-saturation", 1.5); onCommitted: v => NiriConfig.set("blur-saturation", v) }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        Text { text: "Behaviour"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } }
        SwitchRow { title: "Focus follows mouse"; description: "Hovering a window focuses it"; checked: page.flag("focus-follows-mouse"); onToggled: page.toggle("focus-follows-mouse") }
        SwitchRow { title: "Warp mouse to focus"; description: "Cursor jumps to the newly focused window"; checked: page.flag("warp-mouse-to-focus"); onToggled: page.toggle("warp-mouse-to-focus") }
        SwitchRow { title: "Prefer server-side decorations"; description: "Removes client-drawn title bars where apps allow it"; checked: page.flag("prefer-no-csd"); onToggled: page.toggle("prefer-no-csd") }
        SwitchRow { title: "Disable animations"; checked: page.flag("animations-off"); onToggled: page.toggle("animations-off") }
        SwitchRow { title: "Skip the hotkey overlay at startup"; checked: page.flag("skip-hotkey-overlay"); onToggled: page.toggle("skip-hotkey-overlay") }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        Text { text: "Config file"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } }
        Flow {
            Layout.fillWidth: true; spacing: 6
            Chip { text: "Open in editor"; onClicked: Backend.run("xdg-open \"" + (NiriConfig.path || "$HOME/.config/niri/config.kdl") + "\"") }
            Chip { text: "Validate"; onClicked: NiriConfig.validate() }
            Chip { text: "Undo last change"; danger: true; onClicked: NiriConfig.restore() }
            Chip { text: "Reload view"; onClicked: NiriConfig.reload() }
        }
        Text { visible: NiriConfig.error !== ""; text: NiriConfig.error; color: Theme.danger; font.pixelSize: 11; wrapMode: Text.Wrap; Layout.fillWidth: true }
        Text { visible: NiriConfig.notice !== "" && NiriConfig.error === ""; text: NiriConfig.notice; color: Theme.success; font.pixelSize: 11 }
    }
}

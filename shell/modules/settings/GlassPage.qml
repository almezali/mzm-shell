import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.services

Flickable {
    id: page
    contentHeight: col.implicitHeight + 8
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    function setAll(v) {
        Settings.barOpacity = v; Settings.opacityPanels = v; Settings.opacityLauncher = v
        Settings.opacitySettings = Math.min(1, v + 0.06); Settings.opacityToasts = v; Settings.opacityOsd = v
    }
    function blurPreset(p) { NiriConfig.setMany({ "blur-passes": p.passes, "blur-offset": p.offset, "blur-noise": p.noise, "blur-saturation": p.sat }) }
    Component.onCompleted: NiriConfig.reload()

    component Surface: ColumnLayout {
        property string title: ""
        property real value: 1
        signal changed(real v)
        property alias blurChecked: sw.checked
        property bool hasBlur: true
        signal blurToggled()
        Layout.fillWidth: true
        spacing: 2
        ValueSlider { title: parent.title; from: 25; to: 100; value: parent.value * 100; suffix: " %"; onMoved: v => parent.changed(v / 100) }
        SwitchRow { id: sw; visible: hasBlur && BlurSupport.supported; title: "Blur behind"; onToggled: parent.blurToggled() }
    }

    ColumnLayout {
        id: col
        width: page.width
        spacing: 16

        Text { text: "Glass & transparency"; color: Theme.text; font { pixelSize: 22; weight: Font.Bold } }

        // status
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: st.implicitHeight + 24
            radius: Theme.radius
            color: BlurSupport.supported ? Theme.alpha(Theme.success, 0.14) : Theme.alpha(Theme.warning, 0.14)
            border { width: 1; color: BlurSupport.supported ? Theme.alpha(Theme.success, 0.5) : Theme.alpha(Theme.warning, 0.5) }
            ColumnLayout {
                id: st
                anchors { fill: parent; margins: 12 }
                spacing: 8
                Text {
                    Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.text; font.pixelSize: 12
                    text: BlurSupport.supported ? "Blur support is installed. Panels blur what is behind them."
                        : "Blur support is not installed yet. It needs Quickshell 0.3+ and Niri 26.04+. Transparency below works either way."
                }
                Flow {
                    spacing: 8
                    Chip { visible: !BlurSupport.supported; text: "Enable blur support"; selected: true; onClicked: Quickshell.execDetached(["sh", "-c", "\"$HOME/.local/bin/mzm-shell\" blur on"]) }
                    Chip { visible: BlurSupport.supported; text: "Remove blur support"; danger: true; onClicked: Quickshell.execDetached(["sh", "-c", "\"$HOME/.local/bin/mzm-shell\" blur off"]) }
                }
            }
        }

        SwitchRow { title: "Background blur"; description: "Master switch for every surface"; checked: Settings.blur; onToggled: Settings.blur = !Settings.blur; visible: BlurSupport.supported }

        // presets
        Text { text: "Transparency presets"; color: Theme.textDim; font.pixelSize: 12 }
        Flow {
            Layout.fillWidth: true; spacing: 8
            Chip { text: "Solid"; onClicked: page.setAll(1.0) }
            Chip { text: "Soft"; onClicked: page.setAll(0.85) }
            Chip { text: "Glass"; onClicked: page.setAll(0.62) }
            Chip { text: "Crystal"; onClicked: page.setAll(0.42) }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        Text { text: "Each surface"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } }

        Surface { title: "Bar"; value: Settings.barOpacity; onChanged: v => Settings.barOpacity = v; blurChecked: Settings.blurBar; onBlurToggled: Settings.blurBar = !Settings.blurBar }
        Surface { title: "Menus & panels (quick settings, Wi-Fi, notifications, clipboard, switcher)"; value: Settings.opacityPanels; onChanged: v => Settings.opacityPanels = v; blurChecked: Settings.blurPanels; onBlurToggled: Settings.blurPanels = !Settings.blurPanels }
        Surface { title: "Launcher & app library"; value: Settings.opacityLauncher; onChanged: v => Settings.opacityLauncher = v; blurChecked: Settings.blurLauncher; onBlurToggled: Settings.blurLauncher = !Settings.blurLauncher }
        Surface { title: "This settings window"; value: Settings.opacitySettings; onChanged: v => Settings.opacitySettings = v; blurChecked: Settings.blurSettings; onBlurToggled: Settings.blurSettings = !Settings.blurSettings }
        Surface { title: "Notification pop-ups"; value: Settings.opacityToasts; onChanged: v => Settings.opacityToasts = v; hasBlur: false }
        Surface { title: "On-screen display"; value: Settings.opacityOsd; onChanged: v => Settings.opacityOsd = v; blurChecked: Settings.blurOsd; onBlurToggled: Settings.blurOsd = !Settings.blurOsd }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        Text { text: "Glass look"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } }
        ValueSlider { title: "Accent tint"; from: 0; to: 40; value: Settings.glassTint * 100; suffix: " %"; onMoved: v => Settings.glassTint = v / 100 }
        SwitchRow { title: "Pointer spotlight"; description: "A soft light follows the cursor across panels"; checked: Settings.spotlight; onToggled: Settings.spotlight = !Settings.spotlight }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        Text { text: "Blur engine (Niri)"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } }
        Flow {
            Layout.fillWidth: true; spacing: 8
            Chip { text: "Subtle"; onClicked: page.blurPreset({ passes: 2, offset: 2, noise: 0.01, sat: 1.1 }) }
            Chip { text: "Frosted"; onClicked: page.blurPreset({ passes: 3, offset: 3, noise: 0.02, sat: 1.4 }) }
            Chip { text: "Heavy"; onClicked: page.blurPreset({ passes: 4, offset: 5, noise: 0.03, sat: 1.6 }) }
            Chip { text: "Vibrant"; onClicked: page.blurPreset({ passes: 3, offset: 4, noise: 0.02, sat: 2.0 }) }
        }
        SwitchRow { title: "See-through glass"; description: "Blur the windows behind panels, not just the wallpaper (adds a layer-rule to your niri config)"; checked: NiriConfig.nonxray; onToggled: NiriConfig.setSeeThrough(!NiriConfig.nonxray) }
        ValueSlider { title: "Passes (smoothness, costs GPU)"; from: 1; to: 8; value: NiriConfig.get("blur-passes", 3); onCommitted: v => NiriConfig.set("blur-passes", v) }
        ValueSlider { title: "Offset (free smoothness)"; from: 1; to: 10; stepSize: 0.5; decimals: 1; value: NiriConfig.get("blur-offset", 3); onCommitted: v => NiriConfig.set("blur-offset", v) }
        ValueSlider { title: "Noise (reduces banding)"; from: 0; to: 0.1; stepSize: 0.01; decimals: 2; value: NiriConfig.get("blur-noise", 0.02); onCommitted: v => NiriConfig.set("blur-noise", v) }
        ValueSlider { title: "Saturation"; from: 0.5; to: 2.5; stepSize: 0.1; decimals: 1; value: NiriConfig.get("blur-saturation", 1.5); onCommitted: v => NiriConfig.set("blur-saturation", v) }
        SwitchRow { title: "Turn all blur off in Niri"; checked: NiriConfig.get("blur-off", false); onToggled: NiriConfig.set("blur-off", !NiriConfig.get("blur-off", false)) }

        Text { visible: NiriConfig.error !== ""; text: NiriConfig.error; color: Theme.danger; font.pixelSize: 11; wrapMode: Text.Wrap; Layout.fillWidth: true }
        Text { visible: NiriConfig.notice !== "" && NiriConfig.error === ""; text: NiriConfig.notice; color: Theme.success; font.pixelSize: 11 }
    }
}

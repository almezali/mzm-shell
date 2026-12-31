import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services

Flickable {
    id: page

    property var outs: []
    contentHeight: col.implicitHeight + 8
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    function load() { Backend.call(["outputs"], r => { if (Array.isArray(r)) outs = r }) }
    function setOut(name, what, value) {
        const args = ["output", name, what].concat(value === undefined ? [] : [String(value)])
        Backend.call(args, r => { if (r && r.ok === false) Backend.actionFailed(String(r.error)); load() })
    }
    Component.onCompleted: load()

    ColumnLayout {
        id: col
        width: page.width
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            Text { text: "Display"; color: Theme.text; font { pixelSize: 22; weight: Font.Bold } Layout.fillWidth: true }
            Chip { text: "Refresh"; onClicked: page.load() }
        }

        GlassSlider {
            visible: Backend.brightness >= 0
            icon: "display-brightness-symbolic"; fallback: "☀"
            from: 1
            value: Math.max(0, Backend.brightness)
            onMoved: v => Backend.setBrightness(v)
        }
        Text { visible: Backend.brightness < 0; text: "No controllable backlight. Laptops need brightnessctl; external monitors need the ddcci driver."; color: Theme.warning; font.pixelSize: 11; wrapMode: Text.Wrap; Layout.fillWidth: true }

        SwitchRow { title: "Night light"; description: "Warmer colours in the evening (gammastep or wlsunset)"; checked: Backend.nightLight; onToggled: Backend.toggleNightLight() }
        RowLayout {
            spacing: 8
            Text { text: "Warmth"; color: Theme.textDim; font.pixelSize: 12 }
            Repeater {
                model: [{ l: "Very warm", t: 3000 }, { l: "Warm", t: 3800 }, { l: "Soft", t: 4500 }, { l: "Mild", t: 5500 }]
                delegate: Chip { required property var modelData; text: modelData.l; selected: Settings.nightTemp === modelData.t; onClicked: { Settings.nightTemp = modelData.t; Backend.applyNightLight() } }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        Text { text: "Monitors"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } }
        Text { text: "Changes apply instantly. To keep them after a restart, also set them in the niri config (Niri page)."; color: Theme.textFaint; font.pixelSize: 11; wrapMode: Text.Wrap; Layout.fillWidth: true }

        Repeater {
            model: page.outs
            delegate: Rectangle {
                id: out
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: oc.implicitHeight + 26
                radius: Theme.radius
                color: Theme.card
                border { width: 1; color: Theme.divider }
                ColumnLayout {
                    id: oc
                    anchors { fill: parent; margins: 13 }
                    spacing: 8
                    RowLayout {
                        Glyph { name: "video-display-symbolic"; fallback: "🖥"; size: 20; color: Theme.accent }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 0
                            Text { text: out.modelData.name + (out.modelData.model ? "  ·  " + out.modelData.model : ""); color: Theme.text; font { pixelSize: 14; weight: Font.DemiBold } elide: Text.ElideRight; Layout.fillWidth: true }
                            Text { text: out.modelData.enabled ? out.modelData.width + "×" + out.modelData.height + " @ " + out.modelData.refresh + " Hz" : "Off"; color: Theme.textFaint; font.pixelSize: 11 }
                        }
                    }
                    SwitchRow { title: "Enabled"; description: "Turning off your only monitor leaves a black screen — use with care"; checked: out.modelData.enabled; onToggled: page.setOut(out.modelData.name, out.modelData.enabled ? "off" : "on") }
                    Text { visible: out.modelData.enabled; text: "Scale"; color: Theme.textDim; font.pixelSize: 12 }
                    Flow {
                        visible: out.modelData.enabled
                        Layout.fillWidth: true; spacing: 6
                        Repeater {
                            model: [1, 1.25, 1.5, 1.75, 2, 2.5, 3]
                            delegate: Chip { required property real modelData; text: modelData + "×"; selected: Math.abs((out.modelData.scale || 1) - modelData) < 0.01; onClicked: page.setOut(out.modelData.name, "scale", modelData) }
                        }
                    }
                    Text { visible: out.modelData.enabled; text: "Rotation"; color: Theme.textDim; font.pixelSize: 12 }
                    Flow {
                        visible: out.modelData.enabled
                        Layout.fillWidth: true; spacing: 6
                        Repeater {
                            model: [{ l: "Normal", v: "normal" }, { l: "90°", v: "90" }, { l: "180°", v: "180" }, { l: "270°", v: "270" }]
                            delegate: Chip { required property var modelData; text: modelData.l; selected: String(out.modelData.transform).toLowerCase() === modelData.v || (modelData.v === "normal" && String(out.modelData.transform) === "Normal"); onClicked: page.setOut(out.modelData.name, "transform", modelData.v) }
                        }
                    }
                    SwitchRow { visible: out.modelData.enabled && out.modelData.vrrSupported === true; title: "Variable refresh rate"; checked: out.modelData.vrr === true; onToggled: page.setOut(out.modelData.name, "vrr", out.modelData.vrr ? "off" : "on") }
                    Text { visible: out.modelData.enabled && out.modelData.modes.length > 1; text: "Resolution · refresh rate"; color: Theme.textDim; font.pixelSize: 12 }
                    Flow {
                        visible: out.modelData.enabled
                        Layout.fillWidth: true; spacing: 6
                        Repeater {
                            model: out.modelData.modes.slice(0, 12)
                            delegate: Chip {
                                required property string modelData
                                readonly property var parts: modelData.split("@")
                                text: parts[0] + " @ " + Math.round(parseFloat(parts[1]))
                                selected: parts[0] === out.modelData.width + "x" + out.modelData.height && Math.abs(parseFloat(parts[1]) - out.modelData.refresh) < 0.6
                                onClicked: page.setOut(out.modelData.name, "mode", modelData)
                            }
                        }
                    }
                }
            }
        }
        Text { visible: page.outs.length === 0; text: "Monitor information comes from Niri — run the shell inside a Niri session."; color: Theme.textFaint; font.pixelSize: 12 }
    }
}

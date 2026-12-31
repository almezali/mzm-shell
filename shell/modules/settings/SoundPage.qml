import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.services

Flickable {
    id: page

    property var dev: ({ sinks: [], sources: [], pactl: true })
    property var apps: []
    contentHeight: col.implicitHeight + 8
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    function load() { Backend.call(["audio-devices"], r => { if (r && r.sinks) dev = r }) }
    function pick(kind, name) {
        Backend.call([kind === "sink" ? "set-default-sink" : "set-default-source", name], r => {
            if (r && r.ok === false) Backend.actionFailed(String(r.error))
            load(); Backend.refresh()
        })
    }
    function loadApps() { Backend.call(["app-volumes"], r => { if (Array.isArray(r)) apps = r }) }
    Component.onCompleted: { load(); loadApps() }
    Timer { interval: 2000; repeat: true; running: true; onTriggered: page.loadApps() }

    component DeviceRow: Rectangle {
        id: dr
        property var d
        property string kind: "sink"
        Layout.fillWidth: true
        implicitHeight: 44; radius: 10
        color: ma.containsMouse ? Theme.cardHover : Theme.card
        border { width: d.default ? 2 : 1; color: d.default ? Theme.accent : Theme.divider }
        RowLayout {
            anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
            Text { text: d.description; color: Theme.text; font { pixelSize: 13; weight: d.default ? Font.DemiBold : Font.Normal } elide: Text.ElideRight; Layout.fillWidth: true }
            Text { visible: d.default; text: "Default"; color: Theme.accent; font { pixelSize: 11; weight: Font.DemiBold } }
        }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.pick(dr.kind, dr.d.name) }
    }

    ColumnLayout {
        id: col
        width: page.width
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            Text { text: "Sound"; color: Theme.text; font { pixelSize: 22; weight: Font.Bold } Layout.fillWidth: true }
            Chip { text: "Refresh"; onClicked: page.load() }
        }

        Text { text: "Output"; color: Theme.textDim; font.pixelSize: 12 }
        GlassSlider {
            icon: Icons.volume(Backend.volume, Backend.muted); fallback: Backend.muted ? "🔇" : "🔊"
            value: Backend.muted ? 0 : Math.max(0, Backend.volume)
            onMoved: v => { if (Backend.muted) Backend.toggleMute(); Backend.setVolume(v) }
            onIconClicked: Backend.toggleMute()
        }
        Text { visible: Backend.volume < 0; text: "No audio server found (wpctl / PipeWire)."; color: Theme.warning; font.pixelSize: 11 }
        Repeater { model: page.dev.sinks; delegate: DeviceRow { required property var modelData; d: modelData; kind: "sink" } }
        Text { visible: page.dev.sinks.length === 0 && !page.dev.pactl; text: "Install pipewire-pulse (pactl) to list and switch devices."; color: Theme.textFaint; font.pixelSize: 11 }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        Text { text: "Applications"; color: Theme.textDim; font.pixelSize: 12 }
        Repeater {
            model: ScriptModel { values: page.apps; objectProp: "id" }
            delegate: ColumnLayout {
                id: ap
                required property var modelData
                Layout.fillWidth: true; spacing: 0
                RowLayout {
                    Layout.fillWidth: true
                    AppIcon { size: 22; icon: ap.modelData.icon; label: ap.modelData.name }
                    Text { text: ap.modelData.name + (ap.modelData.title && ap.modelData.title !== ap.modelData.name ? " — " + ap.modelData.title : ""); color: Theme.text; font.pixelSize: 12; elide: Text.ElideRight; Layout.fillWidth: true }
                    Chip { text: ap.modelData.muted ? "Unmute" : "Mute"; selected: ap.modelData.muted === true; implicitHeight: 24; onClicked: Backend.call(["mute-app", ap.modelData.id], r => page.loadApps()) }
                }
                GlassSlider {
                    icon: "audio-volume-medium-symbolic"; fallback: "🔊"
                    value: ap.modelData.volume
                    onMoved: v => Backend.act(["set-app-volume", ap.modelData.id, Math.round(v)])
                    onIconClicked: Backend.call(["mute-app", ap.modelData.id], r => page.loadApps())
                }
            }
        }
        Text { visible: page.apps.length === 0; text: "No application is playing sound right now."; color: Theme.textFaint; font.pixelSize: 11 }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        Text { text: "Input"; color: Theme.textDim; font.pixelSize: 12 }
        GlassSlider {
            icon: Backend.micMuted ? "microphone-sensitivity-muted-symbolic" : "audio-input-microphone-symbolic"; fallback: Backend.micMuted ? "🔇" : "🎤"
            value: Backend.micMuted ? 0 : Math.max(0, Backend.micVolume)
            visible: Backend.micVolume >= 0
            onMoved: v => Backend.setMicVolume(v)
            onIconClicked: Backend.toggleMic()
        }
        SwitchRow { visible: Backend.micVolume >= 0; title: "Mute microphone"; checked: Backend.micMuted; onToggled: Backend.toggleMic() }
        Repeater { model: page.dev.sources; delegate: DeviceRow { required property var modelData; d: modelData; kind: "source" } }
    }
}

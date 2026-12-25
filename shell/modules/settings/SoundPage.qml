import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services

Flickable {
    id: page

    property var dev: ({ sinks: [], sources: [], pactl: true })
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
    Component.onCompleted: load()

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

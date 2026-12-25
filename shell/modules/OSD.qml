import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.common
import qs.services

// Volume / brightness / error pill. Reacts to hardware keys, IPC and the sliders.
BlurPanel {
    id: win

    blurItem: pill
    blurRadius: 27
    blurEnabled: Theme.blurOn("osd")

    readonly property bool active: (Backend.focusedOutput || UI.screenName) === (screen ? screen.name : "")
    property string kind: "volume"       // volume | brightness | message
    property string message: ""
    property bool shown: false

    visible: shown || pill.opacity > 0.01
    anchors.bottom: true
    margins.bottom: 100 + (Theme.edge === "bottom" ? Theme.barZone : 0)
    implicitWidth: 360
    implicitHeight: 72
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "mzm-shell:osd"

    function show(k) {
        kind = k
        shown = true
        hide.restart()
    }
    Timer { id: hide; interval: 1700; onTriggered: win.shown = false }
    Timer { id: arm; interval: 3000; running: true }     // ignore the initial telemetry burst

    Connections {
        target: Backend
        function onVolumeChanged() { if (win.shouldShow(Backend.lastVolumeSet)) win.show("volume") }
        function onMutedChanged() { if (win.shouldShow(Backend.lastVolumeSet)) win.show("volume") }
        function onBrightnessChanged() { if (win.shouldShow(Backend.lastBrightnessSet)) win.show("brightness") }
        function onActionFailed(msg) {
            if (!win.active) return
            win.message = msg
            win.show("message")
        }
    }
    function shouldShow(lastSet) {
        // skip while the user is dragging a slider in quick settings
        return win.active && !arm.running && Date.now() - lastSet > 1500 && UI.open !== "quick"
    }

    Rectangle {
        id: pill
        anchors.centerIn: parent
        width: 330; height: 54; radius: 27
        color: Theme.surfaceColor("osd")
        border { width: 1; color: win.kind === "message" ? Theme.danger : Theme.stroke }
        opacity: win.shown ? 1 : 0
        scale: win.shown ? 1 : 0.9
        y: win.shown ? 0 : 14
        Behavior on opacity { NumberAnimation { duration: Theme.dur(180) } }
        Behavior on scale { NumberAnimation { duration: Theme.dur(260); easing.type: Easing.OutBack } }

        RowLayout {
            anchors { fill: parent; leftMargin: 18; rightMargin: 20 }
            spacing: 14
            Glyph {
                size: 22
                color: win.kind === "message" ? Theme.danger : Theme.text
                name: win.kind === "volume" ? Icons.volume(Backend.volume, Backend.muted)
                    : win.kind === "brightness" ? "display-brightness-symbolic" : "dialog-warning-symbolic"
                fallback: win.kind === "volume" ? (Backend.muted ? "🔇" : "🔊") : win.kind === "brightness" ? "☀" : "⚠"
            }
            Rectangle {
                visible: win.kind !== "message"
                Layout.fillWidth: true
                height: 8; radius: 4
                color: Theme.divider
                Rectangle {
                    height: parent.height; radius: 4
                    width: parent.width * Math.max(0, Math.min(1, (win.kind === "volume" ? (Backend.muted ? 0 : Backend.volume) : Backend.brightness) / 100))
                    color: Theme.accent
                    Behavior on width { NumberAnimation { duration: Theme.dur(120); easing.type: Easing.OutCubic } }
                }
            }
            Text {
                visible: win.kind !== "message"
                text: (win.kind === "volume" ? (Backend.muted ? 0 : Backend.volume) : Backend.brightness) + "%"
                color: Theme.text
                font { pixelSize: 13; weight: Font.DemiBold }
                Layout.preferredWidth: 40
                horizontalAlignment: Text.AlignRight
            }
            Text {
                visible: win.kind === "message"
                Layout.fillWidth: true
                text: win.message
                color: Theme.text
                font.pixelSize: 13
                elide: Text.ElideRight
            }
        }
    }
}

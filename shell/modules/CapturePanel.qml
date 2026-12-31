import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.services

// Screenshots, screen recording, QR scanner and colour picker.
Flyout {
    id: root

    align: "center"
    panelWidth: 460
    panelHeight: col.implicitHeight + 40

    property bool audio: false
    property var pending: null

    // close the panel first so it is not in the picture
    function after(fn) { UI.closeAll(); pending = fn; delay.restart() }
    Timer { id: delay; interval: 380; onTriggered: { if (root.pending) root.pending(); root.pending = null } }

    function notifyCopy(title, text) { Clipboard.copy(text); Quickshell.execDetached(["notify-send", title, text]) }

    ColumnLayout {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            ColumnLayout {
                spacing: 0
                Text { text: "Capture"; color: Theme.text; font { pixelSize: 19; weight: Font.Bold } }
                Text { text: Recorder.recording ? "Recording… " + Countdown.format(Recorder.seconds) : "Screenshots, recording and tools"; color: Recorder.recording ? Theme.danger : Theme.textFaint; font.pixelSize: 11 }
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2; rowSpacing: 8; columnSpacing: 8
            QuickTile { icon: "camera-photo-symbolic"; fallback: "📷"; title: "Screenshot"; subtitle: "Select an area"; onClicked: root.after(() => Backend.act(["niri-action", "screenshot"])) }
            QuickTile { icon: "video-display-symbolic"; fallback: "🖥"; title: "Full screen"; subtitle: "Whole monitor"; onClicked: root.after(() => Backend.act(["niri-action", "screenshot-screen"])) }
            QuickTile { icon: "preferences-system-windows-symbolic"; fallback: "▤"; title: "Window"; subtitle: "Active window"; onClicked: root.after(() => Backend.act(["niri-action", "screenshot-window"])) }
            QuickTile {
                icon: "view-fullscreen-symbolic"; fallback: "⛶"; title: "QR scanner"; subtitle: "Select, copy the text"
                onClicked: root.after(() => Backend.call(["scan-qr"], r => { if (r && r.ok) root.notifyCopy("QR code copied", r.text); else if (r) Backend.actionFailed(String(r.error)) }))
            }
            QuickTile {
                icon: "color-select-symbolic"; fallback: "🎨"; title: "Pick a colour"; subtitle: "Click any pixel"
                onClicked: root.after(() => Backend.call(["pick-color"], r => { if (r && r.ok) root.notifyCopy("Colour copied", r.hex); else if (r) Backend.actionFailed(String(r.error)) }))
            }
            QuickTile { icon: "folder-pictures-symbolic"; fallback: "🗂"; title: "Screenshots"; subtitle: "Open the folder"; onClicked: { UI.closeAll(); Backend.run("xdg-open \"$HOME/Pictures/Screenshots\" || xdg-open \"$HOME/Pictures\"") } }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        Text { text: "Screen recording"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } }
        Text { visible: !Recorder.available; text: "Install wf-recorder (and slurp for regions) to record the screen."; color: Theme.warning; font.pixelSize: 11; wrapMode: Text.Wrap; Layout.fillWidth: true }
        SwitchRow { title: "Record audio"; checked: root.audio; onToggled: root.audio = !root.audio }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            Chip { visible: !Recorder.recording; text: "Record screen"; selected: true; onClicked: { UI.closeAll(); Recorder.start("screen", root.audio) } }
            Chip { visible: !Recorder.recording; text: "Record a region"; onClicked: { UI.closeAll(); Recorder.start("region", root.audio) } }
            Chip { visible: Recorder.recording; text: "Stop recording"; danger: true; onClicked: Recorder.stop() }
            Chip { text: "Open recordings"; onClicked: { UI.closeAll(); Backend.run("xdg-open \"$HOME/Videos/Recordings\"") } }
        }
    }
}

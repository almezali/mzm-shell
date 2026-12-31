import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.common
import qs.services

// A small pill at the top of the screen that shows what is happening right now:
// recording, a running timer, or the track that just started playing.
BlurPanel {
    id: win

    readonly property bool active: (Backend.focusedOutput || UI.screenName) === (screen ? screen.name : "")
    property bool peek: false
    readonly property string mode: !Settings.showIsland || !active ? ""
        : (Recorder.recording ? "rec" : (Countdown.running ? "timer" : (peek ? "media" : "")))

    blurItem: pill
    blurRadius: pill.radius
    blurEnabled: Theme.blurOn("osd")

    visible: mode !== "" || pill.opacity > 0.01
    anchors.top: true
    margins.top: (Theme.edge === "top" ? Theme.barZone : 0) + 8
    implicitWidth: 520
    implicitHeight: 100
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region { item: pill }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "mzm-shell:island"

    Timer { id: peekTimer; interval: 5000; onTriggered: { if (hover.hovered) restart(); else win.peek = false } }
    Connections {
        target: Media.active
        ignoreUnknownSignals: true
        function onTrackTitleChanged() {
            if (Media.active && Media.active.trackTitle && Media.active.isPlaying) { win.peek = true; peekTimer.restart() }
        }
    }

    Rectangle {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        y: win.mode !== "" ? 0 : -20
        width: win.mode === "media" ? (hover.hovered ? 440 : 340) : (win.mode === "timer" ? 240 : 190)
        height: win.mode === "media" ? (hover.hovered ? 78 : 56) : 40
        radius: height / 2 > 28 ? 28 : height / 2
        color: Theme.surfaceColor("osd")
        border { width: 1; color: win.mode === "rec" ? Theme.danger : Theme.stroke }
        opacity: win.mode !== "" ? 1 : 0
        scale: win.mode !== "" ? 1 : 0.85
        Behavior on width { NumberAnimation { duration: Theme.dur(300); easing.type: Easing.OutBack; easing.overshoot: 0.8 } }
        Behavior on height { NumberAnimation { duration: Theme.dur(300); easing.type: Easing.OutBack; easing.overshoot: 0.8 } }
        Behavior on opacity { NumberAnimation { duration: Theme.dur(200) } }
        Behavior on scale { NumberAnimation { duration: Theme.dur(300); easing.type: Easing.OutBack } }
        Behavior on y { NumberAnimation { duration: Theme.dur(300); easing.type: Easing.OutCubic } }

        HoverHandler { id: hover }

        // recording
        RowLayout {
            visible: win.mode === "rec"
            anchors { fill: parent; leftMargin: 16; rightMargin: 8 }
            spacing: 10
            Rectangle {
                width: 10; height: 10; radius: 5; color: Theme.danger
                SequentialAnimation on opacity { running: win.mode === "rec"; loops: Animation.Infinite; NumberAnimation { to: 0.3; duration: 700 } NumberAnimation { to: 1; duration: 700 } }
            }
            Text { text: "REC  " + Countdown.format(Recorder.seconds); color: Theme.text; font { pixelSize: 13; weight: Font.DemiBold } Layout.fillWidth: true }
            IconButton { icon: "media-playback-stop-symbolic"; fallback: "⏹"; size: 28; iconSize: 14; onClicked: Recorder.stop() }
        }

        // timer
        RowLayout {
            visible: win.mode === "timer"
            anchors { fill: parent; leftMargin: 16; rightMargin: 8 }
            spacing: 10
            Glyph { name: "alarm-symbolic"; fallback: "⏲"; size: 17; color: Theme.accent }
            Text { text: Countdown.format(Countdown.remaining) + (Countdown.label !== "" ? "  " + Countdown.label : ""); color: Theme.text; font { pixelSize: 13; weight: Font.DemiBold } elide: Text.ElideRight; Layout.fillWidth: true }
            IconButton { icon: "window-close-symbolic"; fallback: "✕"; size: 26; iconSize: 12; onClicked: Countdown.cancel() }
        }

        // media
        RowLayout {
            visible: win.mode === "media"
            anchors { fill: parent; leftMargin: 8; rightMargin: 12 }
            spacing: 10
            Rectangle {
                Layout.preferredWidth: pill.height - 16; Layout.preferredHeight: pill.height - 16
                radius: 10; clip: true; color: Theme.alpha(Theme.accent, 0.25)
                Image { anchors.fill: parent; source: Media.active ? Media.active.trackArtUrl : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true }
            }
            ColumnLayout {
                Layout.fillWidth: true; spacing: 0
                Text { text: Media.active ? Media.active.trackTitle : ""; color: Theme.text; font { pixelSize: 13; weight: Font.DemiBold } elide: Text.ElideRight; Layout.fillWidth: true }
                Text { text: Media.active ? (Media.active.trackArtist || Media.active.identity) : ""; color: Theme.textDim; font.pixelSize: 11; elide: Text.ElideRight; Layout.fillWidth: true }
            }
            RowLayout {
                visible: hover.hovered
                spacing: 0
                IconButton { icon: "media-skip-backward-symbolic"; fallback: "⏮"; size: 30; iconSize: 14; onClicked: Media.previous() }
                IconButton { icon: Media.active && Media.active.isPlaying ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"; fallback: Media.active && Media.active.isPlaying ? "⏸" : "▶"; size: 32; iconSize: 16; active: true; filled: true; onClicked: Media.playPause() }
                IconButton { icon: "media-skip-forward-symbolic"; fallback: "⏭"; size: 30; iconSize: 14; onClicked: Media.next() }
            }
        }
    }
}

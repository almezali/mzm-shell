import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services

WidgetFrame {
    wid: "media"; defX: 0.5; defY: 0.82
    width: 330; height: 96

    RowLayout {
        anchors { fill: parent; margins: 14 }
        spacing: 12
        Rectangle {
            Layout.preferredWidth: 68; Layout.preferredHeight: 68; radius: 14; clip: true; color: Theme.alpha(Theme.accent, 0.25)
            Image { anchors.fill: parent; source: Media.active ? Media.active.trackArtUrl : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true }
            Text { anchors.centerIn: parent; visible: !Media.active; text: "♪"; color: Theme.text; font.pixelSize: 26 }
        }
        ColumnLayout {
            Layout.fillWidth: true; spacing: 2
            Text { text: Media.active ? (Media.active.trackTitle || "Nothing playing") : "Nothing playing"; color: Theme.text; font { pixelSize: 14; weight: Font.DemiBold } elide: Text.ElideRight; Layout.fillWidth: true }
            Text { text: Media.active ? (Media.active.trackArtist || Media.active.identity) : ""; color: Theme.textDim; font.pixelSize: 11; elide: Text.ElideRight; Layout.fillWidth: true }
            RowLayout {
                spacing: 0
                IconButton { icon: "media-skip-backward-symbolic"; fallback: "⏮"; size: 30; iconSize: 14; onClicked: Media.previous() }
                IconButton { icon: Media.active && Media.active.isPlaying ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"; fallback: Media.active && Media.active.isPlaying ? "⏸" : "▶"; size: 32; iconSize: 16; active: true; filled: true; onClicked: Media.playPause() }
                IconButton { icon: "media-skip-forward-symbolic"; fallback: "⏭"; size: 30; iconSize: 14; onClicked: Media.next() }
            }
        }
    }
}

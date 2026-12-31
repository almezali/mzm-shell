import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.services

ColumnLayout {
    id: page
    spacing: 12

    Component.onCompleted: if (Wallpapers.images.length === 0) Wallpapers.reload()

    RowLayout {
        Layout.fillWidth: true
        Text { text: "Wallpapers"; color: Theme.text; font { pixelSize: 22; weight: Font.Bold } Layout.fillWidth: true }
        Text { text: Wallpapers.loading ? "Scanning…" : Wallpapers.images.length + " images"; color: Theme.textFaint; font.pixelSize: 12 }
    }

    RowLayout {
        visible: Quickshell.screens.length > 1
        spacing: 8
        Text { text: "Apply to"; color: Theme.textDim; font.pixelSize: 12 }
        Chip { text: "All monitors"; selected: Wallpapers.target === "all"; onClicked: Wallpapers.target = "all" }
        Repeater {
            model: Quickshell.screens
            delegate: Chip { required property var modelData; text: modelData.name; selected: Wallpapers.target === modelData.name; onClicked: Wallpapers.target = modelData.name }
        }
    }
    Flow {
        Layout.fillWidth: true
        spacing: 8
        Chip { text: "Choose image…"; onClicked: Wallpapers.chooseImage() }
        Chip { text: "Choose folder…"; onClicked: Wallpapers.chooseFolder() }
        Chip { text: "Shuffle"; onClicked: Wallpapers.random() }
        Chip { text: "Aurora"; selected: Wallpapers.current() === ""; onClicked: Wallpapers.useAurora() }
        Chip { text: "Fill"; selected: Settings.wallpaperFill === "crop"; onClicked: Settings.wallpaperFill = "crop" }
        Chip { text: "Fit"; selected: Settings.wallpaperFill === "fit"; onClicked: Settings.wallpaperFill = "fit" }
    }
    RowLayout {
        spacing: 8
        Text { text: "Slideshow"; color: Theme.textDim; font.pixelSize: 12 }
        Repeater {
            model: [{ l: "Off", m: 0 }, { l: "5 min", m: 5 }, { l: "15 min", m: 15 }, { l: "30 min", m: 30 }, { l: "1 h", m: 60 }]
            delegate: Chip {
                required property var modelData
                text: modelData.l
                selected: Settings.slideshowMinutes === modelData.m
                onClicked: Settings.slideshowMinutes = modelData.m
            }
        }
    }
    Text { text: "Folder: " + Wallpapers.folderLabel; color: Theme.textFaint; font.pixelSize: 11; elide: Text.ElideMiddle; Layout.fillWidth: true }

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        GridView {
            id: grid
            anchors.fill: parent
            clip: true
            visible: Wallpapers.images.length > 0
            readonly property int cols: Math.max(2, Math.floor(width / 176))
            cellWidth: width / cols
            cellHeight: cellWidth * 0.62
            model: Wallpapers.images
            boundsBehavior: Flickable.StopAtBounds
            delegate: Item {
                id: cell
                required property var modelData
                readonly property bool current: Wallpapers.current() === modelData.path
                width: grid.cellWidth; height: grid.cellHeight
                Rectangle {
                    anchors { fill: parent; margins: 5 }
                    radius: 12
                    color: Theme.card
                    clip: true
                    border { width: cell.current ? 3 : 1; color: cell.current ? Theme.accent : Theme.divider }
                    scale: cm.containsMouse ? 1.03 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.dur(140); easing.type: Easing.OutCubic } }
                    Image {
                        anchors { fill: parent; margins: 2 }
                        source: "file://" + cell.modelData.path
                        sourceSize: Qt.size(360, 220)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                        opacity: status === Image.Ready ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Theme.dur(250) } }
                    }
                    Rectangle {
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                        height: 26
                        visible: cm.containsMouse
                        color: "#B0000000"
                        Text { anchors { fill: parent; leftMargin: 8; rightMargin: 8 } verticalAlignment: Text.AlignVCenter; text: cell.modelData.name; color: "white"; font.pixelSize: 11; elide: Text.ElideRight }
                    }
                    Rectangle {
                        visible: cell.current
                        anchors { top: parent.top; right: parent.right; margins: 8 }
                        width: 22; height: 22; radius: 11; color: Theme.accent
                        Text { anchors.centerIn: parent; text: "✓"; color: Theme.onAccent; font { pixelSize: 13; weight: Font.Bold } }
                    }
                    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Wallpapers.apply(cell.modelData.path) }
                }
            }
        }
        ColumnLayout {
            visible: Wallpapers.images.length === 0 && !Wallpapers.loading
            anchors.centerIn: parent
            spacing: 6
            Text { Layout.alignment: Qt.AlignHCenter; text: "🖼"; font.pixelSize: 34 }
            Text { Layout.alignment: Qt.AlignHCenter; text: Wallpapers.error !== "" ? Wallpapers.error : "No images found"; color: Theme.textDim; font.pixelSize: 13 }
            Text { Layout.alignment: Qt.AlignHCenter; text: "Use “Choose folder…” or “Choose image…”"; color: Theme.textFaint; font.pixelSize: 11 }
        }
    }
}

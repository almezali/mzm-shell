import QtQuick
import Quickshell
import Quickshell.Wayland

// Panel window with compositor background blur (ext-background-effect-v1).
PanelWindow {
    id: win

    property Item blurItem: null
    property real blurRadius: 0
    property bool blurEnabled: true
    readonly property bool blurSupported: true

    BackgroundEffect.blurRegion: blurEnabled && blurItem ? blurRegion : null

    Region {
        id: blurRegion
        item: win.blurItem
        // this Quickshell version has no Region.radius: the blur is rectangular
    }

    // the region does not always follow animated items by itself
    Connections {
        target: win.blurItem
        function onXChanged() { blurRegion.changed() }
        function onYChanged() { blurRegion.changed() }
        function onWidthChanged() { blurRegion.changed() }
        function onHeightChanged() { blurRegion.changed() }
    }
}

import QtQuick
import Quickshell

// Panel window that can blur what is behind it. This is the SAFE default: no blur.
// Run `mzm-shell blur on` (Quickshell >= 0.3 and Niri >= 26.04) to swap in the real implementation.
PanelWindow {
    property Item blurItem: null
    property real blurRadius: 0
    property bool blurEnabled: false
    readonly property bool blurSupported: false
}

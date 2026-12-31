pragma Singleton

import QtQuick
import Quickshell

// Which overlay is open, on which screen, plus transient UI state.
Singleton {
    id: root

    property string screenName: Quickshell.screens.length > 0 ? Quickshell.screens[0].name : ""
    property string open: ""          // "", "start", "quick", "center", "settings", "clipboard", "wifi", "switcher", "palette", "capture"
    property string settingsPage: "appearance"
    property bool dnd: false
    property bool caffeine: false      // keeps the screen awake (idle actions paused)
    property bool widgetsEdit: false   // desktop widgets can be dragged
    property int switcherStep: 0
    property var popups: []           // notifications currently shown as toasts
    property string flash: ""         // short error/info text shown by the OSD

    readonly property bool anyOpen: open !== ""

    function toggle(name, screen) {
        if (screen) screenName = screen.name
        open = (open === name && (!screen || screen.name === screenName)) ? "" : name
    }
    function show(name, screen) {
        if (screen) screenName = screen.name
        open = name
    }
    function openSettings(page, screen) {
        settingsPage = page || "appearance"
        show("settings", screen)
    }
    function closeAll() { open = "" }
    function isOn(name, screen) {
        return open === name && screen && screen.name === screenName
    }
}

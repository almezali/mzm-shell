//@ pragma Env QS_NO_RELOAD_POPUP=1

import QtQuick
import Quickshell
import Quickshell.Io
import qs.common
import qs.services
import qs.modules

// mzm-shell — a glass desktop shell for Niri, built on Quickshell.
ShellRoot {
    id: root

    function activeScreen() {
        const name = Backend.focusedOutput || UI.screenName
        for (let i = 0; i < Quickshell.screens.length; i++)
            if (Quickshell.screens[i].name === name) return Quickshell.screens[i]
        return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    }

    // one set of windows per monitor; flyouts open on the screen you used
    Variants {
        model: Quickshell.screens

        Scope {
            id: perScreen
            required property var modelData

            Wallpaper { screen: perScreen.modelData }
            // the bar can live on any edge; only the matching layout is loaded
            LazyLoader { active: !Theme.vertical; Taskbar { screen: perScreen.modelData } }
            LazyLoader { active: Theme.vertical; VerticalBar { screen: perScreen.modelData } }
            StartMenu { screen: perScreen.modelData; open: UI.isOn("start", perScreen.modelData) }
            WifiPanel { screen: perScreen.modelData; open: UI.isOn("wifi", perScreen.modelData) }
            QuickSettings { screen: perScreen.modelData; open: UI.isOn("quick", perScreen.modelData) }
            NotificationCenter { screen: perScreen.modelData; open: UI.isOn("center", perScreen.modelData) }
            SettingsPanel { screen: perScreen.modelData; open: UI.isOn("settings", perScreen.modelData) }
            ClipboardPanel { screen: perScreen.modelData; open: UI.isOn("clipboard", perScreen.modelData) }
            Toasts { screen: perScreen.modelData }
            OSD { screen: perScreen.modelData }
        }
    }

    // Bind these in niri's config:  spawn "qs" "-c" "mzm-shell" "ipc" "call" "mzm" "toggleStart"
    IpcHandler {
        target: "mzm"

        function toggleStart(): void { UI.toggle("start", root.activeScreen()) }
        function search(): void { UI.show("start", root.activeScreen()) }
        function toggleQuick(): void { UI.toggle("quick", root.activeScreen()) }
        function toggleWifi(): void { UI.toggle("wifi", root.activeScreen()) }
        function toggleCenter(): void { UI.toggle("center", root.activeScreen()) }
        function closeAll(): void { UI.closeAll() }
        function toggleDnd(): void { UI.dnd = !UI.dnd }
        function toggleTheme(): void { Settings.darkMode = !Settings.darkMode }
        function volumeUp(): void { Backend.stepVolume(5) }
        function volumeDown(): void { Backend.stepVolume(-5) }
        function volumeMute(): void { Backend.toggleMute() }
        function brightnessUp(): void { Backend.stepBrightness(5) }
        function brightnessDown(): void { Backend.stepBrightness(-5) }
        function toggleSettings(): void { UI.toggle("settings", root.activeScreen()) }
        function wallpapers(): void { UI.openSettings("wallpapers", root.activeScreen()) }
        function wallpaperNext(): void { Wallpapers.step(1) }
        function wallpaperPrev(): void { Wallpapers.step(-1) }
        function wallpaperRandom(): void { Wallpapers.random() }
        function switchLayout(): void { Backend.switchLayout("next") }
        function toggleClipboard(): void { UI.toggle("clipboard", root.activeScreen()) }
        function mediaPlayPause(): void { Media.playPause() }
        function mediaPlay(): void { Media.play() }
        function mediaPause(): void { Media.pause() }
        function mediaNext(): void { Media.next() }
        function mediaPrevious(): void { Media.previous() }
        function mediaStop(): void { Media.stop() }
        function micMute(): void { Backend.toggleMic() }
        function lock(): void { Backend.power("lock") }
        function reload(): void { Quickshell.reload(true) }
    }
}

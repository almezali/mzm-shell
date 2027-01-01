//@ pragma Env QS_NO_RELOAD_POPUP=1

import QtQuick
import Quickshell
import Quickshell.Io
import qs.common
import qs.services
import qs.modules
import "desktop-widget-control/ui" as Dwc
// mzm-shell — a glass desktop shell for Niri, built on Quickshell.
ShellRoot {
    id: root

    // Load Desktop Widget Control with the shell.
    Dwc.DwcHost { }

    // Open DWC automatically after its IPC handler has had time to register.
    Process {
        id: dwcStartupProcess
        command: ["qs", "-c", "mzm-shell", "ipc", "call", "desktopWidgets", "toggle"]
    }

    Timer {
        id: dwcStartupTimer
        interval: 2000
        running: true
        repeat: false
        onTriggered: dwcStartupProcess.running = true
    }

    Component.onCompleted: { Schedule.start(); ThemeSync.start(); AccentPalette.refresh(); Idle.start(); Scenes.evaluate(); Recorder.refresh(); Hooks.events }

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

            // Panels are created in stages after start-up (or on first use) instead of all at once.
            property int stage: 0
            Timer {
                interval: 350
                running: true
                repeat: true
                onTriggered: { perScreen.stage++; if (perScreen.stage > 9) running = false }
            }

            Wallpaper { screen: perScreen.modelData }
            // the bar can live on any edge; only the matching layout is loaded
            LazyLoader { active: !Theme.vertical; Taskbar { screen: perScreen.modelData } }
            LazyLoader { active: Theme.vertical; VerticalBar { screen: perScreen.modelData } }
            LazyLoader { active: perScreen.stage >= 1; Toasts { screen: perScreen.modelData } }
            LazyLoader { active: perScreen.stage >= 1; OSD { screen: perScreen.modelData } }
            LazyLoader { active: perScreen.stage >= 2 || UI.open === "start"; StartMenu { screen: perScreen.modelData; open: UI.isOn("start", perScreen.modelData) } }
            LazyLoader { active: perScreen.stage >= 3 || UI.open === "quick"; QuickSettings { screen: perScreen.modelData; open: UI.isOn("quick", perScreen.modelData) } }
            LazyLoader { active: perScreen.stage >= 4 || UI.open === "center"; NotificationCenter { screen: perScreen.modelData; open: UI.isOn("center", perScreen.modelData) } }
            LazyLoader { active: perScreen.stage >= 5 || UI.open === "wifi"; WifiPanel { screen: perScreen.modelData; open: UI.isOn("wifi", perScreen.modelData) } }
            LazyLoader { active: perScreen.stage >= 6 || UI.open === "clipboard"; ClipboardPanel { screen: perScreen.modelData; open: UI.isOn("clipboard", perScreen.modelData) } }
            LazyLoader { active: perScreen.stage >= 7 || UI.open === "switcher"; WindowSwitcher { screen: perScreen.modelData; open: UI.isOn("switcher", perScreen.modelData) } }
            LazyLoader { active: perScreen.stage >= 1; Island { screen: perScreen.modelData } }
            LazyLoader { active: perScreen.stage >= 6 || UI.open === "palette"; CommandPalette { screen: perScreen.modelData; open: UI.isOn("palette", perScreen.modelData) } }
            LazyLoader { active: perScreen.stage >= 7 || UI.open === "capture"; CapturePanel { screen: perScreen.modelData; open: UI.isOn("capture", perScreen.modelData) } }
            LazyLoader { active: perScreen.stage >= 8 || UI.open === "settings"; SettingsPanel { screen: perScreen.modelData; open: UI.isOn("settings", perScreen.modelData) } }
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
        function switcher(): void {
            const s = root.activeScreen()
            if (UI.isOn("switcher", s)) UI.switcherStep += 1   // pressing the shortcut again moves on
            else UI.show("switcher", s)
        }
        function palette(): void { UI.toggle("palette", root.activeScreen()) }
        function capture(): void { UI.toggle("capture", root.activeScreen()) }
        function timer(minutes: int): void { Countdown.start(minutes * 60, "") }
        function scene(name: string): void { Scenes.toggleManual(name) }
        function caffeine(): void { UI.caffeine = !UI.caffeine }
        function widgetsEdit(): void { UI.widgetsEdit = !UI.widgetsEdit }
        function record(): void { if (Recorder.recording) Recorder.stop(); else Recorder.start("screen", false) }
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

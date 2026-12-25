pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Persistent user settings → ~/.config/mzm-shell/settings.json (hot-reloaded).
Singleton {
    id: root

    readonly property string dir: Quickshell.env("HOME") + "/.config/mzm-shell"

    readonly property var accents: ({
        sky: "#60CDFF", violet: "#B692FF", rose: "#FF7AA8",
        emerald: "#4ADE9A", amber: "#FFC857", coral: "#FF8A65"
    })

    property alias darkMode: adapter.darkMode
    property alias accentName: adapter.accentName
    property alias wallpaper: adapter.wallpaper
    property alias animatedWallpaper: adapter.animatedWallpaper
    property alias reduceMotion: adapter.reduceMotion
    property alias showDashboard: adapter.showDashboard
    property alias pinned: adapter.pinned
    property alias recents: adapter.recents
    property alias terminal: adapter.terminal
    property alias wallpaperDir: adapter.wallpaperDir
    property alias wallpaperFill: adapter.wallpaperFill
    property alias slideshowMinutes: adapter.slideshowMinutes
    property alias iconTheme: adapter.iconTheme
    property alias dockIconSize: adapter.dockIconSize
    property alias barOpacity: adapter.barOpacity
    property alias magnify: adapter.magnify
    property alias showWorkspaces: adapter.showWorkspaces
    property alias showSearch: adapter.showSearch
    property alias showMedia: adapter.showMedia
    property alias showClipboard: adapter.showClipboard
    property alias clock24h: adapter.clock24h
    property alias clockSeconds: adapter.clockSeconds
    property alias toastSeconds: adapter.toastSeconds
    property alias nightTemp: adapter.nightTemp
    property alias dashboardRings: adapter.dashboardRings
    property alias dashboardNetwork: adapter.dashboardNetwork
    property alias clipboardEnabled: adapter.clipboardEnabled
    property alias clipboardMax: adapter.clipboardMax
    property alias barPosition: adapter.barPosition
    property alias showTray: adapter.showTray
    property alias blur: adapter.blur
    property alias glassOpacity: adapter.glassOpacity
    property alias opacityPanels: adapter.opacityPanels
    property alias opacityLauncher: adapter.opacityLauncher
    property alias opacitySettings: adapter.opacitySettings
    property alias opacityToasts: adapter.opacityToasts
    property alias opacityOsd: adapter.opacityOsd
    property alias blurBar: adapter.blurBar
    property alias blurPanels: adapter.blurPanels
    property alias blurLauncher: adapter.blurLauncher
    property alias blurSettings: adapter.blurSettings
    property alias blurOsd: adapter.blurOsd
    property alias glassTint: adapter.glassTint
    property alias spotlight: adapter.spotlight
    property alias accentMode: adapter.accentMode
    property alias accentCustom: adapter.accentCustom
    property alias syncNiriAccent: adapter.syncNiriAccent
    property alias exportThemes: adapter.exportThemes
    property alias autoTheme: adapter.autoTheme
    property alias darkFromHour: adapter.darkFromHour
    property alias lightFromHour: adapter.lightFromHour
    property alias dndSchedule: adapter.dndSchedule
    property alias dndFromHour: adapter.dndFromHour
    property alias dndToHour: adapter.dndToHour
    property alias dashboardPosition: adapter.dashboardPosition
    readonly property color accentColor: accents[adapter.accentName] || accents.sky

    function togglePin(id) {
        id = String(id).replace(/\.desktop$/, "")
        const list = adapter.pinned.slice()
        const at = list.indexOf(id)
        if (at >= 0) list.splice(at, 1)
        else list.push(id)
        adapter.pinned = list
    }
    function addRecent(id) {
        id = String(id).replace(/\.desktop$/, "")
        adapter.recents = [id].concat(adapter.recents.filter(x => x !== id)).slice(0, 6)
    }
    function isPinned(id) {
        return adapter.pinned.indexOf(String(id).replace(/\.desktop$/, "")) >= 0
    }

    Process {
        id: mkdir
        command: ["mkdir", "-p", root.dir]
        running: true
    }

    FileView {
        id: file
        path: root.dir + "/settings.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoadFailed: error => { if (error === FileViewError.FileNotFound) writeAdapter() }

        adapter: JsonAdapter {
            id: adapter
            property bool darkMode: true
            property string accentName: "sky"
            property string wallpaper: ""
            property bool animatedWallpaper: true
            property bool reduceMotion: false
            property bool showDashboard: true
            property string terminal: "foot"
            property string wallpaperDir: ""
            property string wallpaperFill: "crop"
            property int slideshowMinutes: 0
            property string iconTheme: ""
            property int dockIconSize: 30
            property real barOpacity: 0.88
            property bool magnify: true
            property bool showWorkspaces: true
            property bool showSearch: true
            property bool showMedia: true
            property bool showClipboard: true
            property bool clock24h: true
            property bool clockSeconds: false
            property int toastSeconds: 6
            property int nightTemp: 3800
            property bool dashboardRings: true
            property bool dashboardNetwork: true
            property bool clipboardEnabled: true
            property int clipboardMax: 60
            property string barPosition: "bottom"
            property bool showTray: true
            property bool blur: true
            property real glassOpacity: 0.62
            property real opacityPanels: 0.96
            property real opacityLauncher: 0.96
            property real opacitySettings: 0.97
            property real opacityToasts: 0.96
            property real opacityOsd: 0.96
            property bool blurBar: true
            property bool blurPanels: true
            property bool blurLauncher: true
            property bool blurSettings: true
            property bool blurOsd: true
            property real glassTint: 0.06
            property bool spotlight: true
            property string accentMode: "preset"
            property string accentCustom: "#60CDFF"
            property bool syncNiriAccent: false
            property bool exportThemes: false
            property string autoTheme: "off"
            property int darkFromHour: 19
            property int lightFromHour: 7
            property bool dndSchedule: false
            property int dndFromHour: 22
            property int dndToHour: 7
            property string dashboardPosition: "top-left"
            property list<string> recents: []
            property list<string> pinned: ["firefox", "org.kde.dolphin", "foot", "code"]
        }
    }
}

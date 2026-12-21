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
            property string dashboardPosition: "top-left"
            property list<string> recents: []
            property list<string> pinned: ["firefox", "org.kde.dolphin", "foot", "code"]
        }
    }
}

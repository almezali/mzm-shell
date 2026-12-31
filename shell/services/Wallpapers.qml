pragma Singleton

import QtQuick
import Quickshell

// Wallpaper library: scans folders, applies, cycles and (optionally) slideshows.
Singleton {
    id: root

    property var images: []
    property string target: "all"          // "all" or a monitor name
    property bool loading: false
    property string error: ""
    readonly property string folderLabel: Settings.wallpaperDir !== "" ? Settings.wallpaperDir : "Pictures · Wallpapers · system backgrounds"

    function reload() {
        if (Backend.binary === "") return
        loading = true
        error = ""
        Backend.call(["wallpapers"].concat(Settings.wallpaperDir !== "" ? [Settings.wallpaperDir] : []), res => {
            loading = false
            if (Array.isArray(res)) images = res
            else { images = []; error = res && res.error ? String(res.error) : "could not scan folders" }
        })
    }
    function current() { return target === "all" ? Settings.wallpaper : Settings.wallpaperFor(target) }
    function apply(path) { Settings.setWallpaper(target, path) }
    function useAurora() { Settings.setWallpaper(target, "") }

    function step(delta) {
        const n = images.length
        if (n === 0) { reload(); return }
        let i = images.findIndex(x => x.path === current())
        i = i < 0 ? (delta > 0 ? 0 : n - 1) : (i + delta + n) % n
        apply(images[i].path)
    }
    function random() {
        const n = images.length
        if (n === 0) { reload(); return }
        if (n === 1) { apply(images[0].path); return }
        let i
        do { i = Math.floor(Math.random() * n) } while (images[i].path === current())
        apply(images[i].path)
    }

    function chooseImage() {
        Backend.call(["pick", "image"], res => {
            if (res && res.ok) apply(res.path)
            else if (res && res.error && res.error !== "cancelled") Backend.actionFailed(String(res.error))
        })
    }
    function chooseFolder() {
        Backend.call(["pick", "dir"], res => {
            if (res && res.ok) Settings.wallpaperDir = res.path
            else if (res && res.error && res.error !== "cancelled") Backend.actionFailed(String(res.error))
        })
    }

    Connections { target: Backend; function onBinaryChanged() { root.reload() } }
    Connections { target: Settings; function onWallpaperDirChanged() { root.reload() } }
    Component.onCompleted: reload()

    Timer {
        interval: Math.max(1, Settings.slideshowMinutes) * 60000
        running: Settings.slideshowMinutes > 0 && root.images.length > 1
        repeat: true
        onTriggered: root.random()
    }
}

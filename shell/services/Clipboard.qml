pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Clipboard history (text). Lives in memory only — nothing is written to disk.
Singleton {
    id: root

    property var items: []            // newest first: { text, pinned, time }
    property bool paused: false
    property bool available: true

    function add(raw) {
        const text = String(raw).replace(/\u001e/g, "")
        if (paused || text.trim() === "" || text.length > 30000) return
        const old = items.find(i => i.text === text)
        const entry = { text: text, pinned: old ? old.pinned : false, time: Date.now() }
        let list = [entry].concat(items.filter(i => i.text !== text))
        // trim to the limit, never dropping pinned entries
        let unpinned = 0
        list = list.filter(i => i.pinned || ++unpinned <= Settings.clipboardMax)
        items = list
    }
    function copy(text) {
        Quickshell.execDetached(["sh", "-c", "printf %s \"$1\" | wl-copy", "sh", text])
    }
    function togglePin(text) { items = items.map(i => i.text === text ? { text: i.text, pinned: !i.pinned, time: i.time } : i) }
    function remove(text) { items = items.filter(i => i.text !== text) }
    function clear() { items = items.filter(i => i.pinned) }

    property int failures: 0
    Process {
        id: watcher
        // wl-paste runs the command on every change and pipes the new content in
        command: ["wl-paste", "--type", "text", "--watch", "sh", "-c", "cat; printf '\\036'"]
        running: Settings.clipboardEnabled && root.available
        stdout: SplitParser {
            splitMarker: "\u001e"
            onRead: data => { root.add(data); root.failures = 0 }
        }
        onExited: (code, status) => {
            root.failures++
            if (root.failures >= 4) root.available = false
            else retry.start()
        }
    }
    Timer { id: retry; interval: 2500; onTriggered: if (Settings.clipboardEnabled) watcher.running = true }
}

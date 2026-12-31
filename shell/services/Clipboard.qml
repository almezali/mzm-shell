pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Clipboard history: text and images. Lives in memory (images in the runtime tmpfs) — never on disk.
// Anything a password manager marks as secret is skipped.
Singleton {
    id: root

    property var items: []            // newest first: { text, pinned, time, image }
    property bool paused: false
    property bool available: true

    function isImage(t) { return /\/mzm-clip\/[0-9]+\.png$/.test(t) }

    function add(raw) {
        const text = String(raw).replace(/\u001e/g, "")
        if (paused || text.trim() === "" || text.length > 30000) return
        const image = isImage(text)
        const old = items.find(i => i.text === text)
        const entry = { text: text, pinned: !image && old ? old.pinned : false, time: Date.now(), image: image }
        let list = [entry].concat(items.filter(i => i.text !== text))
        let unpinned = 0, pics = 0
        list = list.filter(i => {
            if (i.image) return ++pics <= 12
            return i.pinned || ++unpinned <= Settings.clipboardMax
        })
        items = list
        if (image) Backend.act(["clip-prune", 12])
    }
    function copy(text) { Quickshell.execDetached(["sh", "-c", "printf %s \"$1\" | wl-copy", "sh", text]) }
    function copyImage(path) { Quickshell.execDetached(["sh", "-c", "wl-copy --type image/png < \"$1\"", "sh", path]) }
    function togglePin(text) { items = items.map(i => i.text === text && !i.image ? { text: i.text, pinned: !i.pinned, time: i.time, image: false } : i) }
    function remove(text) { items = items.filter(i => i.text !== text) }
    function clear() { items = items.filter(i => i.pinned) }

    // text from an image (needs tesseract)
    function ocr(path) {
        Quickshell.execDetached(["sh", "-c", "command -v tesseract >/dev/null || { notify-send 'OCR needs tesseract' 'Install tesseract and a language pack'; exit 1; }; tesseract \"$1\" stdout 2>/dev/null | wl-copy && notify-send 'Text copied' 'recognised from the image'", "sh", path])
    }
    // run your own command (Settings › Developer tools › AI command) on a text; result goes to the clipboard
    function ai(text, instruction) {
        if (Settings.aiCommand.trim() === "") { Backend.actionFailed("Set an AI command first (Settings › Developer tools)"); return }
        Quickshell.execDetached(["sh", "-c", "printf '%s\\n\\n%s' \"$1\" \"$2\" | " + Settings.aiCommand + " | wl-copy && notify-send 'AI result copied'", "sh", instruction, text])
    }

    // snippets with variables:  {date} {time} {clipboard}
    function snippets() { try { return JSON.parse(Settings.snippetsJson || "[]") } catch (e) { return [] } }
    function addSnippet(name, text) { const l = snippets(); l.push({ name: name, text: text }); Settings.snippetsJson = JSON.stringify(l) }
    function removeSnippet(i) { const l = snippets(); l.splice(i, 1); Settings.snippetsJson = JSON.stringify(l) }
    function expand(text) {
        const now = new Date()
        const top = items.find(i => !i.image)
        return text.replace(/\{date\}/g, Qt.formatDate(now, "yyyy-MM-dd")).replace(/\{time\}/g, Qt.formatTime(now, "HH:mm")).replace(/\{clipboard\}/g, top ? top.text : "")
    }

    property int failures: 0
    Process {
        id: watcher
        // wl-paste runs the command on every change and pipes the new content in
        command: ["wl-paste", "--type", "text", "--watch", "sh", "-c",
                  "wl-paste --list-types 2>/dev/null | grep -qi passwordmanagerhint && { printf '\\036'; exit 0; }; cat; printf '\\036'"]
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
    Process {
        id: imageWatcher
        command: ["wl-paste", "--type", "image/png", "--watch", "sh", "-c",
                  "d=\"${XDG_RUNTIME_DIR:-/tmp}/mzm-clip\"; mkdir -p \"$d\"; f=\"$d/$(date +%s%N).png\"; cat > \"$f\"; if [ -s \"$f\" ]; then printf '%s\\036' \"$f\"; else rm -f \"$f\"; printf '\\036'; fi"]
        running: Settings.clipboardEnabled && Settings.clipboardImages && root.available
        stdout: SplitParser { splitMarker: "\u001e"; onRead: data => root.add(data) }
        onExited: if (Settings.clipboardEnabled && Settings.clipboardImages && root.available) retryImg.start()
    }
    Timer { id: retry; interval: 2500; onTriggered: if (Settings.clipboardEnabled) watcher.running = true }
    Timer { id: retryImg; interval: 6000; onTriggered: if (Settings.clipboardEnabled && Settings.clipboardImages) imageWatcher.running = true }
}

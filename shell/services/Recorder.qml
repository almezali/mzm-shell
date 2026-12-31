pragma Singleton

import QtQuick
import Quickshell

// Screen recording through wf-recorder (started and stopped from the capture panel or palette).
Singleton {
    id: root

    property bool recording: false
    property bool available: true
    property int seconds: 0
    property string lastDir: ""

    function refresh() {
        Backend.call(["record-status"], r => {
            if (!r) return
            const was = recording
            recording = r.recording === true
            available = r.available === true
            if (was && !recording) { Quickshell.execDetached(["notify-send", "Recording saved", lastDir]); Hooks.fire("recording-stopped", lastDir) }
        })
    }
    function start(mode, audio) {
        Backend.call(["record-start", mode, audio ? "audio" : "mute"], r => {
            if (r && r.ok === false) { Backend.actionFailed(String(r.error)); return }
            lastDir = r.dir; seconds = 0; recording = true
        })
    }
    function stop() { Backend.call(["record-stop"], r => { recording = false; refresh() }) }

    Timer { interval: 1000; repeat: true; running: root.recording; onTriggered: { root.seconds++; if (root.seconds % 3 === 0) root.refresh() } }
    Component.onCompleted: refresh()
}

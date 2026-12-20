pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// Picks the "active" MPRIS player (playing one first) so multimedia keys work anywhere.
Singleton {
    id: root

    readonly property var active: pick()
    readonly property bool hasPlayer: active !== null

    function pick() {
        const players = Mpris.players.values
        let first = null
        for (let i = 0; i < players.length; i++) {
            if (players[i].isPlaying) return players[i]
            if (first === null) first = players[i]
        }
        return first
    }
    function playPause() { if (active && active.canTogglePlaying) active.togglePlaying() }
    function play() { if (active && active.canPlay) active.play() }
    function pause() { if (active && active.canPause) active.pause() }
    function next() { if (active && active.canGoNext) active.next() }
    function previous() { if (active && active.canGoPrevious) active.previous() }
    function stop() { if (active) active.stop() }
}

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// Native freedesktop notification daemon (no mako/dunst needed).
Singleton {
    id: root

    readonly property var list: server.trackedNotifications
    readonly property int count: server.trackedNotifications.values.length

    function dismissAll() {
        const all = server.trackedNotifications.values.slice()
        for (const n of all) n.dismiss()
        UI.popups = []
    }
    function dropPopup(n) { UI.popups = UI.popups.filter(x => x !== n) }

    NotificationServer {
        id: server
        keepOnReload: true
        actionsSupported: true
        bodyMarkupSupported: true
        bodySupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: n => {
            n.tracked = true
            if (UI.dnd && n.urgency !== NotificationUrgency.Critical) return
            UI.popups = [n].concat(UI.popups.filter(x => x !== n)).slice(0, 4)
            n.closed.connect(() => root.dropPopup(n))
        }
    }
}

pragma Singleton

import QtQuick
import Quickshell

// Builds the dock model: pinned apps first, then every other running app.
Singleton {
    property var cache: ({})
    Connections { target: DesktopEntries.applications; function onValuesChanged() { cache = ({}) } }
    function lookup(appId) {
        if (!appId) return null
        if (cache[appId] === undefined) cache[appId] = DesktopEntries.heuristicLookup(appId) || null
        return cache[appId]
    }
    function norm(id) { return String(id || "").toLowerCase().replace(/\.desktop$/, "") }

    function build(screenName) {
        const _loaded = DesktopEntries.applications.values   // re-evaluate when the app list finishes loading
        const items = [], byKey = {}
        for (const id of Settings.pinned) {
            const e = DesktopEntries.byId(id) || DesktopEntries.heuristicLookup(id)
            if (!e) continue
            const key = norm(e.id)
            if (byKey[key]) continue
            byKey[key] = { key, entry: e, name: e.name, icon: e.icon, pinned: true, windows: [], focused: false }
            items.push(byKey[key])
        }
        const outputOf = {}
        for (const ws of Backend.workspaces) outputOf[ws.id] = ws.output
        for (const w of Backend.windows) {
            const out = outputOf[w.workspace_id]
            if (out !== undefined && screenName && out !== screenName) continue
            const e = lookup(w.app_id)
            const key = e ? norm(e.id) : norm(w.app_id || ("window-" + w.id))
            let it = byKey[key]
            if (!it) {
                it = { key, entry: e, name: e ? e.name : (w.app_id || w.title || "Window"),
                       icon: e ? e.icon : String(w.app_id || "").toLowerCase(), pinned: false, windows: [], focused: false }
                byKey[key] = it
                items.push(it)
            }
            it.windows.push(w)
            if (w.is_focused) it.focused = true
        }
        return items
    }
}

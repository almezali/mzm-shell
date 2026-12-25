import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.services

// Launcher: fuzzy app search, calculator, `>` shell commands, web search,
// pinned + recent apps, all-apps grid, and confirmed power actions.
Flyout {
    id: root

    align: "center"
    surface: "launcher"
    panelWidth: Math.min(700, (screen ? screen.width : 900) - 40)
    panelHeight: Math.min(680, (screen ? screen.height : 900) - 150)
    grabKeyboard: true

    property string query: ""
    property int selected: 0
    property bool allApps: false
    property string pendingPower: ""
    property string category: "all"

    // freedesktop menu categories → a handful of friendly groups
    readonly property var catLabels: ({ all: "All", internet: "Internet", media: "Media", graphics: "Graphics", office: "Office",
        development: "Development", games: "Games", education: "Education", utilities: "Utilities", system: "System", settings: "Settings", other: "Other" })
    readonly property var catOrder: ["all", "internet", "media", "graphics", "office", "development", "games", "education", "utilities", "system", "settings", "other"]
    readonly property var catRules: [
        { id: "games", m: ["Game"] },
        { id: "development", m: ["Development", "IDE", "Debugger", "WebDevelopment", "Building", "RevisionControl", "GUIDesigner", "Profiling", "Translation"] },
        { id: "graphics", m: ["Graphics", "2DGraphics", "3DGraphics", "Photography", "RasterGraphics", "VectorGraphics", "Scanning", "OCR"] },
        { id: "media", m: ["AudioVideo", "Audio", "Video", "Player", "Music", "Recorder", "Mixer", "Sequencer", "Midi", "Tuner", "TV", "DiscBurning"] },
        { id: "internet", m: ["Network", "WebBrowser", "Email", "Chat", "InstantMessaging", "IRCClient", "FileTransfer", "P2P", "News", "RemoteAccess", "Telephony", "VideoConference", "Feed"] },
        { id: "office", m: ["Office", "WordProcessor", "Spreadsheet", "Presentation", "Calendar", "ContactManagement", "Dictionary", "Finance", "Publishing", "Database", "Project"] },
        { id: "education", m: ["Education", "Science", "Math", "Astronomy", "Chemistry", "Physics", "Biology", "Geography", "Languages", "Literature", "Engineering"] },
        { id: "settings", m: ["Settings", "DesktopSettings", "HardwareSettings", "Preferences", "PackageManager"] },
        { id: "system", m: ["System", "Monitor", "TerminalEmulator", "FileManager", "Security", "Emulator"] },
        { id: "utilities", m: ["Utility", "Accessibility", "Archiving", "Calculator", "Clock", "Compression", "FileTools", "TextTools", "TextEditor", "Documentation"] }
    ]
    readonly property var catMeta: ({
        all: { c: "#7C8DA6", icon: "view-app-grid-symbolic", fb: "▦" },
        internet: { c: "#4DA3FF", icon: "applications-internet-symbolic", fb: "🌐" },
        media: { c: "#FF6B9A", icon: "applications-multimedia-symbolic", fb: "🎵" },
        graphics: { c: "#B692FF", icon: "applications-graphics-symbolic", fb: "🎨" },
        office: { c: "#FFB84D", icon: "applications-office-symbolic", fb: "📄" },
        development: { c: "#4ADE9A", icon: "applications-development-symbolic", fb: "💻" },
        games: { c: "#FF7A59", icon: "applications-games-symbolic", fb: "🎮" },
        education: { c: "#5CE0D8", icon: "applications-science-symbolic", fb: "🎓" },
        utilities: { c: "#A0AEC0", icon: "applications-utilities-symbolic", fb: "🧰" },
        system: { c: "#8FA3FF", icon: "applications-system-symbolic", fb: "🖥" },
        settings: { c: "#9AA7BD", icon: "preferences-system-symbolic", fb: "⚙" },
        other: { c: "#8B93A5", icon: "applications-other-symbolic", fb: "✦" }
    })
    // grouping is computed ONCE per app-list change (was: once per card per rule per app)
    readonly property var catMap: { const m = {}; for (const a of apps) m[a.id] = catOf(a); return m }
    readonly property var grouped: { const g = {}; for (const a of apps) { const k = catMap[a.id]; (g[k] = g[k] || []).push(a) } return g }
    function appsOf(id) { return grouped[id] || [] }

    // emoji picker: type  :smile   (Arabic keywords work too)
    readonly property var emojis: [
        ["😀","grinning smile happy ابتسامة سعيد"],["😂","laugh joy tears ضحك"],["🤣","rofl laughing ضحك"],["😊","blush smile سعادة"],["😍","love heart eyes حب"],["😘","kiss قبلة"],
        ["😎","cool sunglasses رائع"],["🤔","thinking تفكير"],["😢","cry sad حزين بكاء"],["😭","sob crying بكاء"],["😡","angry غضب"],["😴","sleep نوم"],["🙄","eye roll"],["😉","wink غمزة"],
        ["🥳","party celebrate احتفال"],["🤯","mind blown"],["🥺","pleading"],["😇","angel"],["🤗","hug عناق"],["😱","scream shock صدمة"],["🙃","upside down"],["😅","sweat smile"],
        ["👍","thumbs up like ok موافق"],["👎","thumbs down dislike"],["👏","clap تصفيق"],["🙏","pray thanks please شكرا دعاء"],["💪","strong muscle قوة"],["👋","wave hello مرحبا"],["🤝","handshake اتفاق"],["✌️","peace victory"],["🤞","fingers crossed"],["👌","ok perfect"],
        ["❤️","heart love red قلب حب"],["💔","broken heart"],["💙","blue heart"],["💚","green heart"],["💜","purple heart"],["🔥","fire hot نار"],["✨","sparkles stars لمعان"],["⭐","star نجمة"],["🌟","glowing star"],["💯","hundred perfect"],
        ["🎉","tada party celebration"],["🎁","gift present هدية"],["🎂","cake birthday عيد ميلاد"],["🎮","game controller لعبة"],["🎵","music note موسيقى"],["🎧","headphones"],["📷","camera كاميرا"],["💻","laptop computer حاسوب"],["📱","phone هاتف"],["⌨️","keyboard لوحة مفاتيح"],
        ["🐧","linux penguin tux لينكس"],["🦀","rust crab"],["🐍","python snake"],["🐛","bug حشرة"],["🚀","rocket launch صاروخ"],["⚡","lightning fast power برق"],["🔒","lock secure قفل"],["🔑","key مفتاح"],["⚙️","gear settings إعدادات"],["🛠️","tools wrench أدوات"],
        ["✅","check done ok تم"],["❌","cross wrong no خطأ"],["⚠️","warning تحذير"],["❓","question سؤال"],["❗","exclamation"],["💡","idea bulb فكرة"],["📌","pin"],["📎","paperclip"],["📝","memo note ملاحظة"],["📅","calendar تقويم"],
        ["☕","coffee قهوة"],["🍕","pizza"],["🍔","burger"],["🍎","apple تفاحة"],["🍰","cake"],["🍺","beer"],["🌙","moon قمر"],["☀️","sun شمس"],["🌧️","rain مطر"],["❄️","snow ثلج"],
        ["🌍","earth world عالم"],["🏠","home بيت"],["🚗","car سيارة"],["✈️","plane طيارة"],["🕌","mosque مسجد"],["🌹","rose وردة"],["🌴","palm نخلة"],["🐱","cat قطة"],["🐶","dog كلب"],["🐎","horse حصان"],
        ["➡️","arrow right سهم"],["⬅️","arrow left"],["⬆️","arrow up"],["⬇️","arrow down"],["🔁","repeat loop"],["➕","plus add"],["➖","minus"],["©️","copyright"],["™️","trademark"],["°","degree درجة"]
    ]
    function catOf(e) {
        const cats = e.categories || []
        for (const rule of catRules)
            for (const c of cats)
                if (rule.m.indexOf(c) >= 0 || (rule.id === "games" && /Game$/.test(c))) return rule.id
        return "other"
    }
    readonly property var catCounts: {
        const c = { all: apps.length }
        for (const k of Object.keys(grouped)) c[k] = grouped[k].length
        return c
    }
    readonly property var catChips: catOrder.filter(id => (catCounts[id] || 0) > 0).map(id => ({ id: id, label: catLabels[id], count: catCounts[id] }))
    readonly property var visibleApps: category === "all" ? apps : (grouped[category] || [])

    // the app list is only built once the launcher has been opened (or shortly after start-up)
    property bool primed: false
    Timer { interval: 2500; running: true; onTriggered: root.primed = true }
    readonly property var apps: !primed ? [] : DesktopEntries.applications.values
        .filter(e => !e.noDisplay)
        .sort((a, b) => a.name.localeCompare(b.name))
    readonly property var results: buildResults(query)
    readonly property var pinnedEntries: resolve(Settings.pinned)
    readonly property var recentEntries: resolve(Settings.recents)

    onOpenChanged: {
        if (open) {
            primed = true
            input.text = ""
            allApps = false
            category = "all"
            pendingPower = ""
            Qt.callLater(() => input.forceActiveFocus())
        }
    }

    // ── logic ──────────────────────────────────────────────────────────
    function resolve(ids) {
        const _dep = DesktopEntries.applications.values
        const out = []
        for (const id of ids) {
            const e = DesktopEntries.byId(id) || DesktopEntries.heuristicLookup(id)
            if (e) out.push(e)
        }
        return out
    }
    function score(e, q) {
        const n = (e.name || "").toLowerCase()
        if (n === q) return 100
        if (n.startsWith(q)) return 80
        if (n.indexOf(" " + q) >= 0) return 65
        if (n.indexOf(q) >= 0) return 50
        const extra = ((e.genericName || "") + " " + (e.comment || "") + " " + (e.keywords || []).join(" ")).toLowerCase()
        return extra.indexOf(q) >= 0 ? 25 : 0
    }
    function math(q) {
        if (!/^[0-9+\-*\/().,%^\s]+$/.test(q) || !/[0-9]\s*[+\-*\/%^]\s*[0-9(]/.test(q)) return null
        try {
            const v = eval(q.replace(/,/g, ".").replace(/\^/g, "**"))
            return typeof v === "number" && isFinite(v) ? String(Math.round(v * 1e10) / 1e10) : null
        } catch (e) { return null }
    }
    function buildResults(text) {
        const q = text.trim()
        if (!q) return []
        if (q[0] === ">") {
            const c = q.slice(1).trim()
            return c ? [{ kind: "cmd", title: "Run  " + c, subtitle: "Shell command", icon: "utilities-terminal", cmd: c }] : []
        }
        if (q[0] === ":") {
            const k = q.slice(1).trim().toLowerCase()
            return emojis.filter(e => k === "" || e[1].toLowerCase().indexOf(k) >= 0).slice(0, 60)
                .map(e => ({ kind: "emoji", title: e[0] + "   " + e[1].split(" ")[0], subtitle: "Emoji — Enter copies it", icon: "face-smile-symbolic", value: e[0] }))
        }
        const out = []
        const m = math(q)
        if (m !== null) out.push({ kind: "calc", title: "= " + m, subtitle: "Calculator — Enter copies the result", icon: "accessories-calculator", value: m })
        const ql = q.toLowerCase()
        apps.map(e => ({ e, s: score(e, ql) }))
            .filter(x => x.s > 0)
            .sort((a, b) => b.s - a.s || a.e.name.localeCompare(b.e.name))
            .slice(0, 30)
            .forEach(h => out.push({ kind: "app", title: h.e.name, subtitle: catLabels[catMap[h.e.id] || "other"] + "  ·  " + (h.e.comment || h.e.genericName || "Application"), icon: h.e.icon, entry: h.e }))
        out.push({ kind: "web", title: "Search the web for “" + q + "”", subtitle: "DuckDuckGo", icon: "web-browser",
                   url: "https://duckduckgo.com/?q=" + encodeURIComponent(q).replace(/'/g, "%27") })
        return out
    }
    function launchEntry(e) {
        UI.closeAll()
        e.execute()
        Settings.addRecent(e.id)
    }
    function activate(r) {
        if (!r) return
        if (r.kind === "app") { launchEntry(r.entry); return }
        UI.closeAll()
        if (r.kind === "calc") Backend.run("printf %s '" + r.value + "' | wl-copy")
        else if (r.kind === "web") Backend.run("xdg-open '" + r.url + "'")
        else if (r.kind === "cmd") Backend.run(r.cmd)
        else if (r.kind === "emoji") Clipboard.copy(r.value)
    }
    function doPower(action) {
        UI.closeAll()
        Backend.power(action)
    }

    // App Library card: coloured glass tile with a 2×2 preview of the apps inside
    component CategoryCard: Rectangle {
        id: card
        property string cid: "other"
        readonly property var meta: root.catMeta[cid]
        readonly property var preview: root.appsOf(cid).slice(0, 4)
        signal opened()
        implicitHeight: 104
        radius: 18
        color: Theme.alpha(meta.c, ccm.containsMouse ? 0.26 : 0.16)
        border { width: 1; color: Theme.alpha(meta.c, ccm.containsMouse ? 0.7 : 0.35) }
        scale: ccm.pressed ? 0.97 : (ccm.containsMouse ? 1.025 : 1)
        Behavior on color { ColorAnimation { duration: Theme.dur(140) } }
        Behavior on scale { NumberAnimation { duration: Theme.dur(160); easing.type: Easing.OutBack } }
        Rectangle {
            anchors.fill: parent; radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0; color: Theme.alpha(card.meta.c, 0.20) }
                GradientStop { position: 1; color: "transparent" }
            }
        }
        RowLayout {
            anchors { fill: parent; margins: 14 }
            spacing: 10
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Rectangle {
                    Layout.preferredWidth: 34; Layout.preferredHeight: 34; radius: 11
                    color: card.meta.c
                    Glyph { anchors.centerIn: parent; name: card.meta.icon; fallback: card.meta.fb; size: 19; color: "#101418" }
                }
                Item { Layout.fillHeight: true }
                Text { text: root.catLabels[card.cid]; color: Theme.text; font { pixelSize: 14; weight: Font.DemiBold } }
                Text { text: (root.catCounts[card.cid] || 0) + " apps"; color: Theme.textDim; font.pixelSize: 11 }
            }
            Grid {
                columns: 2; spacing: 6
                Layout.alignment: Qt.AlignVCenter
                Repeater {
                    model: card.preview
                    delegate: AppIcon { required property var modelData; size: 26; icon: modelData.icon; label: modelData.name }
                }
            }
        }
        MouseArea { id: ccm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: card.opened() }
    }

    // left rail entry in the category view
    component RailItem: Rectangle {
        id: rail
        property string cid: "all"
        readonly property var meta: root.catMeta[cid]
        readonly property bool on: root.category === cid
        signal picked()
        Layout.fillWidth: true
        implicitHeight: 40; radius: 12
        color: on ? Theme.alpha(meta.c, 0.24) : (rm2.containsMouse ? Theme.hover : "transparent")
        border { width: on ? 1.5 : 0; color: meta.c }
        Behavior on color { ColorAnimation { duration: Theme.dur(140) } }
        RowLayout {
            anchors { fill: parent; leftMargin: 8; rightMargin: 10 }
            spacing: 9
            Rectangle {
                Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: 8
                color: rail.on ? rail.meta.c : Theme.alpha(rail.meta.c, 0.28)
                Glyph { anchors.centerIn: parent; name: rail.meta.icon; fallback: rail.meta.fb; size: 15; color: rail.on ? "#101418" : rail.meta.c }
            }
            Text { text: root.catLabels[rail.cid]; color: Theme.text; font { pixelSize: 13; weight: rail.on ? Font.DemiBold : Font.Medium } Layout.fillWidth: true }
            Text { text: root.catCounts[rail.cid] || 0; color: Theme.textFaint; font.pixelSize: 11 }
        }
        MouseArea { id: rm2; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: rail.picked() }
    }

    component AppTile: Rectangle {
        id: tile
        property var entry
        property color tint: Theme.accent
        signal activated()
        signal secondary()
        implicitWidth: 100; implicitHeight: 92
        radius: 14
        color: tm.containsMouse ? Theme.alpha(tile.tint, 0.2) : "transparent"
        border { width: tm.containsMouse ? 1 : 0; color: Theme.alpha(tile.tint, 0.5) }
        Behavior on color { ColorAnimation { duration: Theme.dur(120) } }
        ColumnLayout {
            anchors.centerIn: parent
            spacing: 7
            AppIcon {
                Layout.alignment: Qt.AlignHCenter
                size: 40
                icon: tile.entry ? tile.entry.icon : ""
                label: tile.entry ? tile.entry.name : ""
                scale: tm.pressed ? 0.9 : (tm.containsMouse ? 1.12 : 1)
                Behavior on scale { NumberAnimation { duration: Theme.dur(160); easing.type: Easing.OutBack } }
            }
            Text {
                Layout.preferredWidth: 88
                horizontalAlignment: Text.AlignHCenter
                text: tile.entry ? tile.entry.name : ""
                color: Theme.text
                elide: Text.ElideRight
                font.pixelSize: 11
            }
        }
        MouseArea {
            id: tm
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: m => { if (m.button === Qt.RightButton) tile.secondary(); else tile.activated() }
        }
    }

    // ── UI ─────────────────────────────────────────────────────────────
    ColumnLayout {
        anchors { fill: parent; margins: 22 }
        spacing: 14

        // search box
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 46
            radius: 23
            color: Theme.card
            border { width: 1.5; color: input.activeFocus ? Theme.accent : Theme.divider }
            Behavior on border.color { ColorAnimation { duration: Theme.dur(160) } }
            RowLayout {
                anchors { fill: parent; leftMargin: 16; rightMargin: 12 }
                spacing: 10
                Glyph { name: "edit-find-symbolic"; fallback: "⌕"; size: 18; color: Theme.textDim }
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    TextInput {
                        id: input
                        anchors.fill: parent
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.text
                        selectionColor: Theme.accent
                        selectedTextColor: Theme.onAccent
                        font.pixelSize: 15
                        clip: true
                        selectByMouse: true
                        onTextChanged: { root.query = text; root.selected = 0 }
                        Keys.onPressed: e => {
                            if (e.key === Qt.Key_Down) { root.selected = Math.min(root.selected + 1, root.results.length - 1); e.accepted = true }
                            else if (e.key === Qt.Key_Up) { root.selected = Math.max(root.selected - 1, 0); e.accepted = true }
                            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.activate(root.results[root.selected]); e.accepted = true }
                            else if (e.key === Qt.Key_Escape) { if (text !== "") text = ""; else UI.closeAll(); e.accepted = true }
                        }
                    }
                    Text {
                        visible: input.text === ""
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Search apps  ·  2+2  ·  > command  ·  :emoji  ·  or the web"
                        color: Theme.textFaint
                        font.pixelSize: 14
                    }
                }
                IconButton {
                    visible: input.text !== ""
                    icon: "edit-clear-symbolic"; fallback: "✕"
                    size: 28; iconSize: 13
                    onClicked: { input.text = ""; input.forceActiveFocus() }
                }
            }
        }

        // body
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // search results
            ListView {
                id: list
                anchors.fill: parent
                visible: root.query.trim() !== ""
                clip: true
                spacing: 2
                currentIndex: root.selected
                model: ScriptModel { values: root.results }
                boundsBehavior: Flickable.StopAtBounds
                onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    height: 52
                    radius: 12
                    color: root.selected === index ? Theme.alpha(Theme.accent, 0.22) : (rm.containsMouse ? Theme.hover : "transparent")
                    border { width: root.selected === index ? 1 : 0; color: Theme.alpha(Theme.accent, 0.6) }
                    Behavior on color { ColorAnimation { duration: Theme.dur(100) } }
                    RowLayout {
                        anchors { fill: parent; leftMargin: 12; rightMargin: 14 }
                        spacing: 12
                        AppIcon { size: 32; icon: row.modelData.icon; label: row.modelData.title }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Text { text: row.modelData.title; color: Theme.text; font { pixelSize: 14; weight: Font.Medium } elide: Text.ElideRight; Layout.fillWidth: true }
                            Text { text: row.modelData.subtitle; color: Theme.textFaint; font.pixelSize: 11; elide: Text.ElideRight; Layout.fillWidth: true }
                        }
                        Text { visible: root.selected === row.index; text: "↵"; color: Theme.textDim; font.pixelSize: 16 }
                    }
                    MouseArea {
                        id: rm
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: root.selected = row.index
                        onClicked: root.activate(row.modelData)
                    }
                }
            }

            // home: pinned + recent
            Flickable {
                id: home
                anchors.fill: parent
                visible: root.query.trim() === "" && !root.allApps
                contentHeight: homeCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: homeCol
                    width: home.width
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Pinned"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } Layout.fillWidth: true }
                        Rectangle {
                            implicitWidth: allLbl.implicitWidth + 22; implicitHeight: 28; radius: 8
                            color: allMa.containsMouse ? Theme.hover : Theme.card
                            Text { id: allLbl; anchors.centerIn: parent; text: "All apps  ›"; color: Theme.text; font.pixelSize: 12 }
                            MouseArea { id: allMa; anchors.fill: parent; hoverEnabled: true; onClicked: root.allApps = true }
                        }
                    }
                    GridLayout {
                        Layout.fillWidth: true
                        columns: Math.max(3, Math.floor(home.width / 104))
                        columnSpacing: 4
                        rowSpacing: 4
                        Repeater {
                            model: root.pinnedEntries
                            delegate: AppTile {
                                required property var modelData
                                entry: modelData
                                Layout.fillWidth: true
                                onActivated: root.launchEntry(modelData)
                                onSecondary: Settings.togglePin(modelData.id)
                            }
                        }
                    }
                    Text {
                        visible: root.pinnedEntries.length === 0
                        text: "Right-click any app in All apps… or in the dock to pin it."
                        color: Theme.textFaint; font.pixelSize: 12
                    }

                    Text {
                        visible: root.recentEntries.length > 0
                        Layout.topMargin: 8
                        text: "Recent"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold }
                    }
                    GridLayout {
                        visible: root.recentEntries.length > 0
                        Layout.fillWidth: true
                        columns: Math.max(3, Math.floor(home.width / 104))
                        columnSpacing: 4
                        Repeater {
                            model: root.recentEntries
                            delegate: AppTile {
                                required property var modelData
                                entry: modelData
                                Layout.fillWidth: true
                                onActivated: root.launchEntry(modelData)
                                onSecondary: Settings.togglePin(modelData.id)
                            }
                        }
                    }

                    RowLayout {
                        Layout.topMargin: 12
                        Layout.fillWidth: true
                        Text { text: "App Library"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } Layout.fillWidth: true }
                        Text { text: root.apps.length + " apps"; color: Theme.textFaint; font.pixelSize: 11 }
                    }
                    GridLayout {
                        Layout.fillWidth: true
                        columns: home.width > 560 ? 3 : 2
                        columnSpacing: 10; rowSpacing: 10
                        Repeater {
                            model: root.catChips.filter(c => c.id !== "all")
                            delegate: CategoryCard {
                                required property var modelData
                                cid: modelData.id
                                Layout.fillWidth: true
                                onOpened: { root.category = modelData.id; root.allApps = true }
                            }
                        }
                    }
                    Item { Layout.preferredHeight: 6 }
                }
            }

            // category view: coloured rail + grid
            RowLayout {
                anchors.fill: parent
                visible: root.query.trim() === "" && root.allApps
                spacing: 12

                ColumnLayout {
                    Layout.preferredWidth: 168
                    Layout.fillHeight: true
                    spacing: 4
                    Chip { text: "‹  Library"; implicitHeight: 30; onClicked: root.allApps = false }
                    Item { Layout.preferredHeight: 4 }
                    Flickable {
                        Layout.fillWidth: true; Layout.fillHeight: true
                        contentHeight: railCol.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        ColumnLayout {
                            id: railCol
                            width: parent.width
                            spacing: 3
                            Repeater {
                                model: root.catChips
                                delegate: RailItem { required property var modelData; cid: modelData.id; onPicked: root.category = modelData.id }
                            }
                        }
                    }
                }

                Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: Theme.divider }

                ColumnLayout {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    spacing: 10
                    RowLayout {
                        spacing: 12
                        Rectangle {
                            Layout.preferredWidth: 46; Layout.preferredHeight: 46; radius: 15
                            color: root.catMeta[root.category].c
                            Glyph { anchors.centerIn: parent; name: root.catMeta[root.category].icon; fallback: root.catMeta[root.category].fb; size: 25; color: "#101418" }
                        }
                        ColumnLayout {
                            spacing: 0
                            Text { text: root.catLabels[root.category]; color: Theme.text; font { pixelSize: 21; weight: Font.Bold } }
                            Text { text: root.visibleApps.length + (root.visibleApps.length === 1 ? " app" : " apps"); color: Theme.textDim; font.pixelSize: 12 }
                        }
                    }
                    GridView {
                        id: grid
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        readonly property int cols: Math.max(3, Math.floor(width / 104))
                        cellWidth: width / cols
                        cellHeight: 96
                        model: root.visibleApps
                        boundsBehavior: Flickable.StopAtBounds
                        delegate: AppTile {
                            required property var modelData
                            entry: modelData
                            tint: root.catMeta[root.catMap[modelData.id] || "other"].c
                            width: grid.cellWidth
                            height: grid.cellHeight
                            onActivated: root.launchEntry(modelData)
                            onSecondary: Settings.togglePin(modelData.id)
                        }
                        // content slides in whenever the category changes
                        Connections { target: root; function onCategoryChanged() { slide.restart() } }
                        ParallelAnimation {
                            id: slide
                            NumberAnimation { target: grid; property: "opacity"; from: 0; to: 1; duration: Theme.dur(260); easing.type: Easing.OutCubic }
                            NumberAnimation { target: grid; property: "y"; from: 14; to: 0; duration: Theme.dur(300); easing.type: Easing.OutCubic }
                        }
                    }
                }
            }
        }

        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.divider }

        // footer: user + power
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 44

            RowLayout {
                anchors.fill: parent
                visible: root.pendingPower === ""
                spacing: 10
                Rectangle {
                    Layout.preferredWidth: 36; Layout.preferredHeight: 36; radius: 18
                    gradient: Gradient {
                        GradientStop { position: 0; color: Theme.accent }
                        GradientStop { position: 1; color: Theme.alpha(Theme.accent, 0.5) }
                    }
                    Text {
                        anchors.centerIn: parent
                        text: (Quickshell.env("USER") || "?")[0].toUpperCase()
                        color: Theme.onAccent
                        font { pixelSize: 16; weight: Font.Bold }
                    }
                }
                ColumnLayout {
                    spacing: 0
                    Text { text: Quickshell.env("USER") || "user"; color: Theme.text; font { pixelSize: 13; weight: Font.DemiBold } }
                    Text { text: "Up " + Theme.formatUptime(Backend.stats.uptime); color: Theme.textFaint; font.pixelSize: 11 }
                }
                Item { Layout.fillWidth: true }
                IconButton { icon: "system-lock-screen-symbolic"; fallback: "🔒"; tooltip: "Lock"; onClicked: root.doPower("lock") }
                IconButton { icon: "system-suspend-symbolic"; fallback: "☾"; tooltip: "Sleep"; onClicked: root.pendingPower = "suspend" }
                IconButton { icon: "system-log-out-symbolic"; fallback: "⇥"; tooltip: "Log out"; onClicked: root.pendingPower = "logout" }
                IconButton { icon: "system-reboot-symbolic"; fallback: "↻"; tooltip: "Restart"; onClicked: root.pendingPower = "reboot" }
                IconButton { icon: "computer-symbolic"; fallback: "⚙"; tooltip: "Restart to firmware (UEFI)"; onClicked: root.pendingPower = "firmware" }
                IconButton { icon: "system-shutdown-symbolic"; fallback: "⏻"; tooltip: "Shut down"; onClicked: root.pendingPower = "poweroff" }
            }

            RowLayout {
                anchors.fill: parent
                visible: root.pendingPower !== ""
                spacing: 10
                Text {
                    Layout.fillWidth: true
                    text: ({ suspend: "Put the computer to sleep?", logout: "Log out of this session?", reboot: "Restart now?", firmware: "Restart into the firmware (UEFI) setup?", poweroff: "Shut down now?" })[root.pendingPower] || ""
                    color: Theme.text
                    font { pixelSize: 14; weight: Font.Medium }
                }
                Rectangle {
                    implicitWidth: 92; implicitHeight: 36; radius: 10
                    color: cMa.containsMouse ? Theme.hover : Theme.card
                    Text { anchors.centerIn: parent; text: "Cancel"; color: Theme.text; font.pixelSize: 13 }
                    MouseArea { id: cMa; anchors.fill: parent; hoverEnabled: true; onClicked: root.pendingPower = "" }
                }
                Rectangle {
                    implicitWidth: 110; implicitHeight: 36; radius: 10
                    color: root.pendingPower === "suspend" ? Theme.accent : Theme.danger
                    scale: okMa.pressed ? 0.95 : 1
                    Text { anchors.centerIn: parent; text: "Confirm"; color: root.pendingPower === "suspend" ? Theme.onAccent : "white"; font { pixelSize: 13; weight: Font.DemiBold } }
                    MouseArea { id: okMa; anchors.fill: parent; onClicked: root.doPower(root.pendingPower) }
                }
            }
        }
    }
}

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.services

Flickable {
    id: page

    property var themes: []
    property string systemTheme: ""
    property var profiles: []
    property var packs: []
    contentHeight: col.implicitHeight + 8
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    function loadPacks() { Backend.call(["packs", Backend.rootDir + "/themes"], r => { if (Array.isArray(r)) packs = r }) }
    function loadProfiles() { Backend.call(["profile-list"], r => { if (Array.isArray(r)) profiles = r }) }
    Component.onCompleted: {
        loadProfiles()
        loadPacks()
        Backend.call(["icon-themes"], res => { if (res && Array.isArray(res.themes)) { page.themes = res.themes; page.systemTheme = res.system || "" } })
    }

    component Divider: Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
    component Heading: Text { color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } }

    ColumnLayout {
        id: col
        width: page.width
        spacing: 16

        Text { text: "Appearance"; color: Theme.text; font { pixelSize: 22; weight: Font.Bold } }

        // ── looks ──
        Heading { text: "Looks" }
        Text { text: "One click sets colours, transparency and effects together."; color: Theme.textFaint; font.pixelSize: 11 }
        Flow {
            Layout.fillWidth: true; spacing: 10
            Repeater {
                model: Looks.presets
                delegate: Rectangle {
                    id: look
                    required property var modelData
                    width: 168; height: 66; radius: 14
                    color: lm.containsMouse ? Theme.cardHover : Theme.card
                    border { width: 1; color: lm.containsMouse ? Theme.accent : Theme.divider }
                    scale: lm.pressed ? 0.97 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.dur(100) } }
                    ColumnLayout {
                        anchors { fill: parent; margins: 12 }
                        spacing: 0
                        Text { text: look.modelData.name; color: Theme.text; font { pixelSize: 13; weight: Font.DemiBold } }
                        Text { text: look.modelData.note; color: Theme.textFaint; font.pixelSize: 10; elide: Text.ElideRight; Layout.fillWidth: true }
                    }
                    MouseArea { id: lm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Looks.apply(look.modelData) }
                }
            }
        }

        Heading { text: "Theme packs" }
        Text { text: "Shareable .mzmtheme files — look, colours, transparency and effects."; color: Theme.textFaint; font.pixelSize: 11 }
        Flow {
            Layout.fillWidth: true; spacing: 8
            Repeater {
                model: page.packs
                delegate: Chip { required property var modelData; text: modelData.name; onClicked: Looks.applyPack(modelData.path) }
            }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            Chip { text: "Import…"; onClicked: Backend.call(["pick", "theme"], r => { if (r && r.ok) Looks.applyPack(r.path); else if (r && r.error && r.error !== "cancelled") Backend.actionFailed(String(r.error)) }) }
            Rectangle {
                Layout.fillWidth: true; implicitHeight: 34; radius: 9; color: Theme.card
                border { width: 1.5; color: packName.activeFocus ? Theme.accent : Theme.divider }
                TextInput { id: packName; anchors { fill: parent; leftMargin: 10; rightMargin: 10 } verticalAlignment: TextInput.AlignVCenter; color: Theme.text; font.pixelSize: 12; clip: true; maximumLength: 40
                    Text { visible: packName.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "Name to export as (saved in ~/Documents)"; color: Theme.textFaint; font.pixelSize: 12 } }
            }
            Chip { text: "Export"; selected: true; onClicked: { if (packName.text.trim() !== "") Backend.call(["pack-export", "~/Documents/" + packName.text.trim()], r => { if (r && r.ok === false) Backend.actionFailed(String(r.error)); else { Quickshell.execDetached(["notify-send", "Theme exported", "~/Documents/" + packName.text.trim() + ".mzmtheme"]); packName.text = "" } }) } }
        }

        Divider { }

        // ── theme + schedule ──
        Heading { text: "Theme" }
        RowLayout {
            spacing: 8
            Chip { text: "Dark"; selected: Theme.dark; onClicked: { Settings.autoTheme = "off"; Settings.darkMode = true } }
            Chip { text: "Light"; selected: !Theme.dark; onClicked: { Settings.autoTheme = "off"; Settings.darkMode = false } }
            Item { Layout.preferredWidth: 10 }
            Chip { text: "Auto: sunset"; selected: Settings.autoTheme === "sunset"; onClicked: Settings.autoTheme = Settings.autoTheme === "sunset" ? "off" : "sunset" }
            Chip { text: "Auto: custom hours"; selected: Settings.autoTheme === "custom"; onClicked: Settings.autoTheme = Settings.autoTheme === "custom" ? "off" : "custom" }
        }
        ValueSlider { visible: Settings.autoTheme === "custom"; title: "Dark from"; from: 0; to: 23; value: Settings.darkFromHour; suffix: ":00"; onMoved: v => Settings.darkFromHour = v }
        ValueSlider { visible: Settings.autoTheme === "custom"; title: "Light from"; from: 0; to: 23; value: Settings.lightFromHour; suffix: ":00"; onMoved: v => Settings.lightFromHour = v }
        SwitchRow { title: "Do-not-disturb schedule"; description: "Mute notifications automatically"; checked: Settings.dndSchedule; onToggled: Settings.dndSchedule = !Settings.dndSchedule }
        ValueSlider { visible: Settings.dndSchedule; title: "From"; from: 0; to: 23; value: Settings.dndFromHour; suffix: ":00"; onMoved: v => Settings.dndFromHour = v }
        ValueSlider { visible: Settings.dndSchedule; title: "Until"; from: 0; to: 23; value: Settings.dndToHour; suffix: ":00"; onMoved: v => Settings.dndToHour = v }

        Divider { }

        // ── accent ──
        Heading { text: "Accent colour" }
        RowLayout {
            spacing: 8
            Chip { text: "Presets"; selected: Settings.accentMode === "preset"; onClicked: Settings.accentMode = "preset" }
            Chip { text: "From wallpaper"; selected: Settings.accentMode === "wallpaper"; onClicked: Settings.accentMode = "wallpaper" }
            Chip { text: "Custom"; selected: Settings.accentMode === "custom"; onClicked: Settings.accentMode = "custom" }
        }
        Row {
            visible: Settings.accentMode === "preset"
            spacing: 12
            Repeater {
                model: Object.keys(Settings.accents)
                delegate: Rectangle {
                    required property string modelData
                    width: 34; height: 34; radius: 17
                    color: Settings.accents[modelData]
                    border { width: Settings.accentName === modelData ? 3 : 0; color: Theme.text }
                    scale: am.containsMouse ? 1.14 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.dur(120); easing.type: Easing.OutBack } }
                    MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Settings.accentName = parent.modelData }
                }
            }
        }
        RowLayout {
            visible: Settings.accentMode === "custom"
            spacing: 8
            Rectangle { Layout.preferredWidth: 34; Layout.preferredHeight: 34; radius: 17; color: Settings.accentCustom; border { width: 2; color: Theme.text } }
            Rectangle {
                Layout.preferredWidth: 130; implicitHeight: 36; radius: 9; color: Theme.card
                border { width: 1.5; color: hex.activeFocus ? Theme.accent : Theme.divider }
                TextInput {
                    id: hex
                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.text; font.pixelSize: 13; text: Settings.accentCustom; maximumLength: 7
                    onAccepted: if (/^#[0-9a-fA-F]{6}$/.test(text)) Settings.accentCustom = text
                }
            }
            Chip { text: "Apply"; selected: true; onClicked: if (/^#[0-9a-fA-F]{6}$/.test(hex.text)) Settings.accentCustom = hex.text }
        }
        Text { visible: Settings.accentMode === "wallpaper"; text: AccentPalette.ready ? "Colour picked from your wallpaper — it changes when the wallpaper does." : "Choose a wallpaper image first (the aurora has no fixed colours)."; color: AccentPalette.ready ? Theme.textDim : Theme.warning; font.pixelSize: 11; wrapMode: Text.Wrap; Layout.fillWidth: true }
        SwitchRow { title: "Sync Niri focus ring & borders"; description: "Window outlines follow the accent colour (edits your niri config safely)"; checked: Settings.syncNiriAccent; onToggled: Settings.syncNiriAccent = !Settings.syncNiriAccent }
        SwitchRow { title: "Export colours for GTK & terminals"; description: "Writes ~/.config/mzm-shell/theme/ (gtk.css, kitty.conf, foot.ini, colors.json)"; checked: Settings.exportThemes; onToggled: Settings.exportThemes = !Settings.exportThemes }

        Divider { }

        // ── icons ──
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8
            RowLayout {
                Heading { text: "App icon theme"; Layout.fillWidth: true }
                Text { text: page.systemTheme !== "" ? "System: " + page.systemTheme : ""; color: Theme.textFaint; font.pixelSize: 11 }
            }
            Flow {
                Layout.fillWidth: true; spacing: 8
                Chip { text: "Match system"; selected: Settings.iconTheme === ""; onClicked: Settings.iconTheme = "" }
                Repeater {
                    model: page.themes
                    delegate: Chip { required property var modelData; text: modelData.name; selected: Settings.iconTheme === modelData.id; onClicked: Settings.iconTheme = modelData.id }
                }
            }
            RowLayout {
                spacing: 10
                Text { Layout.fillWidth: true; text: "Icon themes load when the shell starts — restart after changing."; color: Theme.textFaint; font.pixelSize: 11; wrapMode: Text.Wrap }
                Chip { text: "Restart shell"; onClicked: Quickshell.execDetached(["sh", "-c", "\"$HOME/.local/bin/mzm-shell\" restart"]) }
            }
        }

        Divider { }

        // ── profiles ──
        Heading { text: "Profiles" }
        Text { text: "Save your whole setup (look, bar, wallpaper, options) and switch between setups instantly."; color: Theme.textFaint; font.pixelSize: 11; wrapMode: Text.Wrap; Layout.fillWidth: true }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            Rectangle {
                Layout.fillWidth: true; implicitHeight: 36; radius: 9; color: Theme.card
                border { width: 1.5; color: pname.activeFocus ? Theme.accent : Theme.divider }
                TextInput {
                    id: pname
                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.text; font.pixelSize: 13; clip: true; maximumLength: 40
                    onAccepted: saveBtn.go()
                    Text { visible: pname.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "Profile name"; color: Theme.textFaint; font.pixelSize: 13 }
                }
            }
            Chip {
                id: saveBtn
                text: "Save current"; selected: true
                function go() { if (pname.text.trim() !== "") Backend.call(["profile-save", pname.text.trim()], r => { if (r && r.ok === false) Backend.actionFailed(String(r.error)); else pname.text = ""; page.loadProfiles() }) }
                onClicked: go()
            }
        }
        Repeater {
            model: page.profiles
            delegate: Rectangle {
                id: prof
                required property string modelData
                Layout.fillWidth: true
                implicitHeight: 42; radius: 10; color: Theme.card
                border { width: 1; color: Theme.divider }
                RowLayout {
                    anchors { fill: parent; leftMargin: 12; rightMargin: 8 }
                    Text { text: prof.modelData; color: Theme.text; font { pixelSize: 13; weight: Font.Medium } Layout.fillWidth: true; elide: Text.ElideRight }
                    Chip { text: "Load"; implicitHeight: 26; onClicked: Backend.call(["profile-load", prof.modelData], r => { if (r && r.ok === false) Backend.actionFailed(String(r.error)) }) }
                    Chip { text: "Delete"; danger: true; implicitHeight: 26; onClicked: Backend.call(["profile-delete", prof.modelData], r => page.loadProfiles()) }
                }
            }
        }

        Divider { }

        SwitchRow { title: "Reduce motion"; description: "Turn off UI animations (saves power)"; checked: Settings.reduceMotion; onToggled: Settings.reduceMotion = !Settings.reduceMotion }
        SwitchRow { title: "Desktop dashboard"; description: "Clock and system rings on the desktop"; checked: Settings.showDashboard; onToggled: Settings.showDashboard = !Settings.showDashboard }
        SwitchRow { title: "Animated aurora"; description: "Slowly drifting light behind everything (auto-pauses on low battery)"; checked: Settings.animatedWallpaper; onToggled: Settings.animatedWallpaper = !Settings.animatedWallpaper }
    }
}

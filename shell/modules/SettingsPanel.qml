import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services
import qs.modules.settings

// Appearance · Wallpapers · Input · System health.
Flyout {
    id: root

    align: "center"
    surface: "settings"
    grabKeyboard: true
    panelWidth: Math.min(980, (screen ? screen.width : 1100) - 40)
    panelHeight: Math.min(720, (screen ? screen.height : 900) - 150)

    readonly property var pages: [
        { id: "appearance", label: "Appearance", icon: "preferences-desktop-theme-symbolic", fb: "◐" },
        { id: "glass", label: "Glass & transparency", icon: "preferences-desktop-effects-symbolic", fb: "◇" },
        { id: "wallpapers", label: "Wallpapers", icon: "preferences-desktop-wallpaper-symbolic", fb: "🖼" },
        { id: "panels", label: "Dock & panels", icon: "view-app-grid-symbolic", fb: "▦" },
        { id: "network", label: "Network", icon: "network-wireless-symbolic", fb: "⌁" },
        { id: "sound", label: "Sound", icon: "audio-volume-high-symbolic", fb: "🔊" },
        { id: "display", label: "Display", icon: "video-display-symbolic", fb: "🖥" },
        { id: "input", label: "Input", icon: "input-keyboard-symbolic", fb: "⌨" },
        { id: "niri", label: "Niri", icon: "preferences-system-windows-symbolic", fb: "▤" },
        { id: "system", label: "System", icon: "preferences-system-symbolic", fb: "⚙" }
    ]

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // sidebar
        Rectangle {
            Layout.preferredWidth: 210
            Layout.fillHeight: true
            Layout.margins: 10
            radius: Theme.radius
            color: Theme.card

            ColumnLayout {
                anchors { fill: parent; margins: 14 }
                spacing: 4
                RowLayout {
                    Layout.bottomMargin: 10
                    Layout.leftMargin: 6
                    spacing: 8
                    Rectangle { width: 10; height: 10; radius: 3; color: Theme.accent }
                    Text { text: "mzm-shell"; color: Theme.text; font { pixelSize: 16; weight: Font.Bold } }
                }
                Repeater {
                    model: root.pages
                    delegate: Rectangle {
                        id: nav
                        required property var modelData
                        readonly property bool on: UI.settingsPage === modelData.id
                        Layout.fillWidth: true
                        implicitHeight: 36; radius: 11
                        color: on ? Theme.accent : (nm.containsMouse ? Theme.hover : "transparent")
                        Behavior on color { ColorAnimation { duration: Theme.dur(140) } }
                        RowLayout {
                            anchors { fill: parent; leftMargin: 12 }
                            spacing: 12
                            Glyph { name: nav.modelData.icon; fallback: nav.modelData.fb; size: 18; color: nav.on ? Theme.onAccent : Theme.text }
                            Text { text: nav.modelData.label; color: nav.on ? Theme.onAccent : Theme.text; font { pixelSize: 14; weight: Font.Medium } }
                        }
                        MouseArea { id: nm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: UI.settingsPage = nav.modelData.id }
                    }
                }
                Item { Layout.fillHeight: true }
                Text { text: "backend " + (Backend.diagnostics.version || "—"); color: Theme.textFaint; font.pixelSize: 10; Layout.leftMargin: 6 }
            }
        }

        // pages
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Loader {
                anchors { fill: parent; margins: 24 }
                active: root.open
                sourceComponent: ({ glass: glass, wallpapers: wallpapers, panels: panels, network: network, sound: sound, display: display,
                                    input: input, niri: niriPage, system: system })[UI.settingsPage] || appearance
                opacity: 1
            }
            Component { id: appearance; AppearancePage { } }
            Component { id: wallpapers; WallpapersPage { } }
            Component { id: input; InputPage { } }
            Component { id: system; SystemPage { } }
            Component { id: glass; GlassPage { } }
            Component { id: panels; PanelsPage { } }
            Component { id: network; NetworkPage { } }
            Component { id: sound; SoundPage { } }
            Component { id: display; DisplayPage { } }
            Component { id: niriPage; NiriPage { } }
        }
    }
}

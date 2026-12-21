import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.services

Flickable {
    id: page

    property var themes: []
    property string systemTheme: ""
    contentHeight: col.implicitHeight + 8
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    Component.onCompleted: Backend.call(["icon-themes"], res => {
        if (res && Array.isArray(res.themes)) { page.themes = res.themes; page.systemTheme = res.system || "" }
    })

    ColumnLayout {
        id: col
        width: page.width
        spacing: 18

        Text { text: "Appearance"; color: Theme.text; font { pixelSize: 22; weight: Font.Bold } }

        ColumnLayout {
            spacing: 8
            Text { text: "Theme"; color: Theme.textDim; font.pixelSize: 12 }
            RowLayout {
                spacing: 8
                Chip { text: "Dark"; selected: Theme.dark; onClicked: Settings.darkMode = true }
                Chip { text: "Light"; selected: !Theme.dark; onClicked: Settings.darkMode = false }
            }
        }

        ColumnLayout {
            spacing: 8
            Text { text: "Accent colour"; color: Theme.textDim; font.pixelSize: 12 }
            Row {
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
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8
            RowLayout {
                Text { text: "App icon theme"; color: Theme.textDim; font.pixelSize: 12; Layout.fillWidth: true }
                Text { text: page.systemTheme !== "" ? "System: " + page.systemTheme : ""; color: Theme.textFaint; font.pixelSize: 11 }
            }
            Flow {
                Layout.fillWidth: true
                spacing: 8
                Chip { text: "Match system"; selected: Settings.iconTheme === ""; onClicked: Settings.iconTheme = "" }
                Repeater {
                    model: page.themes
                    delegate: Chip {
                        required property var modelData
                        text: modelData.name
                        selected: Settings.iconTheme === modelData.id
                        onClicked: Settings.iconTheme = modelData.id
                    }
                }
            }
            RowLayout {
                spacing: 10
                Text {
                    Layout.fillWidth: true
                    text: "Icon themes load when the shell starts. After changing it, restart the shell."
                    color: Theme.textFaint; font.pixelSize: 11; wrapMode: Text.Wrap
                }
                Chip { text: "Restart shell"; onClicked: Quickshell.execDetached(["sh", "-c", "\"$HOME/.local/bin/mzm-shell\" restart"]) }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }

        SwitchRow { title: "Reduce motion"; description: "Turn off UI animations (saves power)"; checked: Settings.reduceMotion; onToggled: Settings.reduceMotion = !Settings.reduceMotion }
        SwitchRow { title: "Desktop dashboard"; description: "Clock and system rings on the desktop"; checked: Settings.showDashboard; onToggled: Settings.showDashboard = !Settings.showDashboard }
        SwitchRow { title: "Animated aurora"; description: "Slowly drifting light behind everything (auto-pauses on low battery)"; checked: Settings.animatedWallpaper; onToggled: Settings.animatedWallpaper = !Settings.animatedWallpaper }
    }
}

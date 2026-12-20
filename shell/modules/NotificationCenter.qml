import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import qs.common
import qs.services

Flyout {
    id: root

    property date view: new Date()
    property string todayKey: ""
    readonly property var items: Notifs.list.values.slice().reverse()

    align: "right"
    panelWidth: 430
    panelHeight: Math.min(760, (screen ? screen.height : 900) - 100)

    onOpenChanged: if (open) {
        const n = new Date()
        view = n
        todayKey = n.getFullYear() + "-" + n.getMonth() + "-" + n.getDate()
    }

    function cells(v) {
        const y = v.getFullYear(), m = v.getMonth()
        const first = new Date(y, m, 1)
        const fdow = Qt.locale().firstDayOfWeek % 7
        const offset = (first.getDay() - fdow + 7) % 7
        const out = []
        for (let i = 0; i < 42; i++) {
            const d = new Date(y, m, 1 - offset + i)
            out.push({ day: d.getDate(), inMonth: d.getMonth() === m,
                       key: d.getFullYear() + "-" + d.getMonth() + "-" + d.getDate() })
        }
        return out
    }
    function shiftMonth(delta) { view = new Date(view.getFullYear(), view.getMonth() + delta, 1) }

    ColumnLayout {
        anchors { fill: parent; margins: 18 }
        spacing: 12

        // header
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            ColumnLayout {
                spacing: 0
                Text { text: "Notifications"; color: Theme.text; font { pixelSize: 19; weight: Font.Bold } }
                Text { text: UI.dnd ? "Do not disturb is on" : (Notifs.count === 0 ? "All caught up" : Notifs.count + " new"); color: Theme.textFaint; font.pixelSize: 11 }
            }
            Item { Layout.fillWidth: true }
            Rectangle {
                implicitWidth: dndRow.implicitWidth + 20; implicitHeight: 32; radius: 16
                color: UI.dnd ? Theme.accent : (dm.containsMouse ? Theme.cardHover : Theme.card)
                Behavior on color { ColorAnimation { duration: Theme.dur(140) } }
                RowLayout {
                    id: dndRow
                    anchors.centerIn: parent
                    spacing: 6
                    Glyph { name: "notifications-disabled-symbolic"; fallback: "🔕"; size: 15; color: UI.dnd ? Theme.onAccent : Theme.text }
                    Text { text: "Focus"; color: UI.dnd ? Theme.onAccent : Theme.text; font { pixelSize: 12; weight: Font.Medium } }
                }
                MouseArea { id: dm; anchors.fill: parent; hoverEnabled: true; onClicked: UI.dnd = !UI.dnd }
            }
            Rectangle {
                visible: Notifs.count > 0
                implicitWidth: clr.implicitWidth + 20; implicitHeight: 32; radius: 16
                color: cm.containsMouse ? Theme.cardHover : Theme.card
                Text { id: clr; anchors.centerIn: parent; text: "Clear all"; color: Theme.text; font { pixelSize: 12; weight: Font.Medium } }
                MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; onClicked: Notifs.dismissAll() }
            }
        }

        // list
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 120

            ListView {
                anchors.fill: parent
                clip: true
                spacing: 8
                visible: root.items.length > 0
                model: ScriptModel { values: root.items }
                boundsBehavior: Flickable.StopAtBounds
                add: Transition { NumberAnimation { properties: "opacity"; from: 0; to: 1; duration: Theme.dur(220) } NumberAnimation { properties: "x"; from: 40; duration: Theme.dur(260); easing.type: Easing.OutCubic } }
                remove: Transition { NumberAnimation { properties: "opacity"; to: 0; duration: Theme.dur(160) } }
                displaced: Transition { NumberAnimation { properties: "y"; duration: Theme.dur(220); easing.type: Easing.OutCubic } }
                delegate: NotifCard {
                    required property var modelData
                    width: ListView.view.width
                    n: modelData
                }
            }
            ColumnLayout {
                visible: root.items.length === 0
                anchors.centerIn: parent
                spacing: 6
                Text { Layout.alignment: Qt.AlignHCenter; text: UI.dnd ? "🌙" : "✨"; font.pixelSize: 34 }
                Text { Layout.alignment: Qt.AlignHCenter; text: UI.dnd ? "Focus mode is on" : "No new notifications"; color: Theme.textDim; font.pixelSize: 13 }
            }
        }

        // media players
        Repeater {
            model: Mpris.players
            delegate: Rectangle {
                id: media
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: 92
                radius: Theme.radius
                color: Theme.card
                border { width: 1; color: Theme.divider }

                FrameAnimation {
                    running: media.modelData.isPlaying && root.open
                    onTriggered: media.modelData.positionChanged()
                }
                RowLayout {
                    anchors { fill: parent; margins: 12 }
                    spacing: 12
                    Rectangle {
                        Layout.preferredWidth: 68; Layout.preferredHeight: 68; radius: 12
                        color: Theme.alpha(Theme.accent, 0.25)
                        clip: true
                        Image {
                            anchors.fill: parent
                            source: media.modelData.trackArtUrl
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                        Text { anchors.centerIn: parent; visible: !media.modelData.trackArtUrl; text: "♪"; color: Theme.text; font.pixelSize: 26 }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text { text: media.modelData.trackTitle || "Nothing playing"; color: Theme.text; font { pixelSize: 14; weight: Font.DemiBold } elide: Text.ElideRight; Layout.fillWidth: true }
                        Text { text: media.modelData.trackArtist || media.modelData.identity; color: Theme.textDim; font.pixelSize: 12; elide: Text.ElideRight; Layout.fillWidth: true }
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.topMargin: 4
                            height: 4; radius: 2
                            color: Theme.divider
                            visible: media.modelData.lengthSupported && media.modelData.length > 0
                            Rectangle {
                                width: parent.width * Math.max(0, Math.min(1, media.modelData.position / Math.max(1, media.modelData.length)))
                                height: parent.height; radius: 2
                                color: Theme.accent
                            }
                        }
                        RowLayout {
                            spacing: 2
                            IconButton { icon: "media-skip-backward-symbolic"; fallback: "⏮"; size: 30; iconSize: 15; visible: media.modelData.canGoPrevious; onClicked: media.modelData.previous() }
                            IconButton {
                                icon: media.modelData.isPlaying ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"
                                fallback: media.modelData.isPlaying ? "⏸" : "▶"
                                size: 30; iconSize: 17; active: true; filled: true
                                visible: media.modelData.canTogglePlaying
                                onClicked: media.modelData.togglePlaying()
                            }
                            IconButton { icon: "media-skip-forward-symbolic"; fallback: "⏭"; size: 30; iconSize: 15; visible: media.modelData.canGoNext; onClicked: media.modelData.next() }
                        }
                    }
                }
            }
        }

        // calendar
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: calCol.implicitHeight + 24
            radius: Theme.radius
            color: Theme.card
            border { width: 1; color: Theme.divider }

            ColumnLayout {
                id: calCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: Qt.locale().monthName(root.view.getMonth(), Locale.LongFormat) + " " + root.view.getFullYear()
                        color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold }
                        Layout.fillWidth: true
                    }
                    IconButton { icon: "go-previous-symbolic"; fallback: "‹"; size: 28; iconSize: 14; onClicked: root.shiftMonth(-1) }
                    IconButton { icon: "go-home-symbolic"; fallback: "●"; size: 28; iconSize: 12; tooltip: "Today"; onClicked: root.view = new Date() }
                    IconButton { icon: "go-next-symbolic"; fallback: "›"; size: 28; iconSize: 14; onClicked: root.shiftMonth(1) }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Repeater {
                        model: 7
                        delegate: Text {
                            required property int index
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: Qt.locale().dayName((Qt.locale().firstDayOfWeek % 7 + index) % 7, Locale.ShortFormat).slice(0, 2)
                            color: Theme.textFaint; font { pixelSize: 11; weight: Font.Medium }
                        }
                    }
                }
                GridLayout {
                    Layout.fillWidth: true
                    columns: 7
                    rowSpacing: 2; columnSpacing: 0
                    Repeater {
                        model: root.cells(root.view)
                        delegate: Item {
                            id: cell
                            required property var modelData
                            readonly property bool today: modelData.key === root.todayKey
                            Layout.fillWidth: true
                            implicitHeight: 30
                            Rectangle {
                                anchors.centerIn: parent
                                width: 28; height: 28; radius: 14
                                color: cell.today ? Theme.accent : (cma.containsMouse ? Theme.hover : "transparent")
                                Behavior on color { ColorAnimation { duration: Theme.dur(120) } }
                                Text {
                                    anchors.centerIn: parent
                                    text: cell.modelData.day
                                    color: cell.today ? Theme.onAccent : (cell.modelData.inMonth ? Theme.text : Theme.textFaint)
                                    opacity: cell.modelData.inMonth || cell.today ? 1 : 0.55
                                    font { pixelSize: 12; weight: cell.today ? Font.Bold : Font.Normal }
                                }
                            }
                            MouseArea { id: cma; anchors.fill: parent; hoverEnabled: true }
                        }
                    }
                }
            }
        }
    }
}

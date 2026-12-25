import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.common
import qs.services

// Desktop layer: aurora (or your image), live dashboard, right-click menu.
PanelWindow {
    id: win

    readonly property bool animate: Settings.animatedWallpaper && !Settings.reduceMotion
        && !(Backend.battery >= 0 && !Backend.charging && Backend.battery < 20)
    property bool menuOpen: false
    property real menuX: 0
    property real menuY: 0

    anchors { top: true; left: true; right: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    color: Theme.dark ? "#080D1A" : "#D8E6F1"
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "mzm-shell:wallpaper"

    // ── backdrop ───────────────────────────────────────────────────────
    // two layers cross-fade whenever the wallpaper changes
    property bool useA: true
    function showPhoto(path) {
        const target = useA ? imgB : imgA
        target.source = path !== "" ? "file://" + path : ""
        if (path !== "" && target.status === Image.Ready) useA = (target === imgA)
    }
    Connections { target: Settings; function onWallpaperChanged() { win.showPhoto(Settings.wallpaper) } }
    Component.onCompleted: showPhoto(Settings.wallpaper)

    component PhotoLayer: Image {
        property bool mine: false
        anchors.fill: parent
        fillMode: Settings.wallpaperFill === "fit" ? Image.PreserveAspectFit : Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        sourceSize.width: win.width
        opacity: Settings.wallpaper !== "" && win.useA === mine ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.dur(800); easing.type: Easing.InOutQuad } }
        onStatusChanged: if (status === Image.Ready && source != "") win.useA = mine
    }
    PhotoLayer { id: imgA; mine: true }
    PhotoLayer { id: imgB; mine: false }

    Item {
        anchors.fill: parent
        opacity: Settings.wallpaper === "" ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: Theme.dur(800) } }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.dark ? "#0F1B38" : "#C9DEF0" }
                GradientStop { position: 0.55; color: Theme.dark ? "#0B1226" : "#DCE9F3" }
                GradientStop { position: 1.0; color: Theme.dark ? "#070B16" : "#F1F5F8" }
            }
        }
        Blob { color: Theme.accent; fx: 0.78; fy: 0.22; size: 900; glow: Theme.dark ? 0.34 : 0.28; animate: win.animate; period: 22000 }
        Blob { color: "#8B5CF6"; fx: 0.18; fy: 0.72; size: 1000; glow: Theme.dark ? 0.26 : 0.18; animate: win.animate; period: 27000; driftX: 120 }
        Blob { color: "#22D3EE"; fx: 0.5; fy: 1.0; size: 900; glow: Theme.dark ? 0.18 : 0.16; animate: win.animate; period: 31000; driftY: 50 }
        Blob { color: "#F472B6"; fx: 0.92; fy: 0.85; size: 600; glow: Theme.dark ? 0.12 : 0.1; animate: win.animate; period: 24000 }
    }

    // ── dashboard ──────────────────────────────────────────────────────
    ColumnLayout {
        id: dashboard
        visible: Settings.showDashboard
        readonly property bool atRight: Settings.dashboardPosition.indexOf("right") >= 0
        readonly property bool atBottom: Settings.dashboardPosition.indexOf("bottom") >= 0
        x: atRight ? win.width - width - 56 - (Theme.edge === "right" ? Theme.barZone : 0) : 56 + (Theme.edge === "left" ? Theme.barZone : 0)
        y: atBottom ? win.height - height - 52 - (Theme.edge === "bottom" ? Theme.barZone : 0) : 52 + (Theme.edge === "top" ? Theme.barZone : 0)
        Behavior on x { NumberAnimation { duration: Theme.dur(350); easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: Theme.dur(350); easing.type: Easing.OutCubic } }
        spacing: 22
        opacity: Settings.showDashboard ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.dur(400) } }

        ColumnLayout {
            spacing: -4
            Text {
                Layout.alignment: dashboard.atRight ? Qt.AlignRight : Qt.AlignLeft
                text: Clock.time()
                color: Theme.text
                font { pixelSize: 92; weight: Font.Light; letterSpacing: -2 }
            }
            Text {
                Layout.alignment: dashboard.atRight ? Qt.AlignRight : Qt.AlignLeft
                text: Clock.longDay()
                color: Theme.textDim
                font { pixelSize: 18; weight: Font.Medium }
            }
        }

        Rectangle {
            Layout.preferredWidth: 372
            implicitHeight: dash.implicitHeight + 36
            radius: 22
            color: Theme.dark ? "#52111522" : "#70FFFFFF"
            border { width: 1; color: Theme.stroke }

            ColumnLayout {
                id: dash
                anchors { fill: parent; margins: 18 }
                spacing: 14

                RowLayout {
                    visible: Settings.dashboardRings
                    Layout.fillWidth: true
                    spacing: 6
                    Ring { value: Backend.stats.cpu; label: Backend.ready ? Math.round(Backend.stats.cpu) + "%" : "–"; caption: "CPU"; color: Theme.accent; Layout.fillWidth: true }
                    Ring { value: Backend.stats.memPercent; label: Backend.ready ? Math.round(Backend.stats.memPercent) + "%" : "–"; caption: "RAM"; color: "#B692FF"; Layout.fillWidth: true }
                    Ring { value: Backend.stats.diskPercent; label: Backend.ready ? Math.round(Backend.stats.diskPercent) + "%" : "–"; caption: "DISK"; color: "#4ADE9A"; Layout.fillWidth: true }
                    Ring {
                        Layout.fillWidth: true
                        value: Backend.stats.temp !== null && Backend.stats.temp !== undefined ? Math.min(100, Backend.stats.temp) : 0
                        label: Backend.stats.temp !== null && Backend.stats.temp !== undefined ? Math.round(Backend.stats.temp) + "°" : "–"
                        caption: "TEMP"
                        color: Backend.stats.temp > 80 ? Theme.danger : Theme.warning
                    }
                }
                Rectangle { visible: Settings.dashboardRings && Settings.dashboardNetwork; Layout.fillWidth: true; height: 1; color: Theme.divider }
                Spark {
                    visible: Settings.dashboardNetwork
                    Layout.fillWidth: true
                    implicitHeight: 54
                    values: Backend.netHistory
                    minMax: 50 * 1024
                    color: Theme.accent
                }
                RowLayout {
                    visible: Settings.dashboardNetwork
                    Layout.fillWidth: true
                    Text { text: "↓ " + Theme.formatRate(Backend.stats.netDown); color: Theme.textDim; font.pixelSize: 12; Layout.fillWidth: true }
                    Text { text: "↑ " + Theme.formatRate(Backend.stats.netUp); color: Theme.textDim; font.pixelSize: 12; Layout.fillWidth: true }
                    Text { text: "⏱ " + Theme.formatUptime(Backend.stats.uptime); color: Theme.textFaint; font.pixelSize: 12 }
                }
            }
        }
    }

    // Banner when the backend is not reachable
    Rectangle {
        visible: Backend.missing
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 18 + (Theme.edge === "top" ? Theme.barZone : 0) }
        width: warn.implicitWidth + 32; height: 38; radius: 19
        color: Theme.alpha(Theme.danger, 0.9)
        Text {
            id: warn
            anchors.centerIn: parent
            text: Backend.binary === "" ? "mzm-shell-backend not found — put it next to shell.qml or run ./install.sh" : "mzm-shell-backend is not responding — run: mzm-shell doctor"
            color: "white"
            font { pixelSize: 13; weight: Font.Medium }
        }
    }

    // ── context menu ───────────────────────────────────────────────────
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => {
            UI.closeAll()
            win.menuX = Math.min(m.x, win.width - 270)
            win.menuY = Math.min(m.y, win.height - 470)
            win.menuOpen = m.button === Qt.RightButton
        }
    }

    Rectangle {
        id: menu
        visible: opacity > 0.01
        opacity: win.menuOpen ? 1 : 0
        scale: win.menuOpen ? 1 : 0.94
        transformOrigin: Item.TopLeft
        x: win.menuX; y: win.menuY
        width: 256; height: menuCol.implicitHeight + 16
        radius: 14
        color: Theme.flyout
        border { width: 1; color: Theme.stroke }
        Behavior on opacity { NumberAnimation { duration: Theme.dur(140) } }
        Behavior on scale { NumberAnimation { duration: Theme.dur(180); easing.type: Easing.OutCubic } }

        component MenuRow: Rectangle {
            id: it
            property string text: ""
            property string hint: ""
            signal activated()
            Layout.fillWidth: true
            height: 34; radius: 8
            color: ma.containsMouse ? Theme.hover : "transparent"
            RowLayout {
                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                Text { text: it.text; color: Theme.text; font.pixelSize: 13; Layout.fillWidth: true }
                Text { text: it.hint; color: Theme.textFaint; font.pixelSize: 11 }
            }
            MouseArea {
                id: ma
                anchors.fill: parent
                hoverEnabled: true
                onClicked: { win.menuOpen = false; it.activated() }
            }
        }

        ColumnLayout {
            id: menuCol
            anchors { fill: parent; margins: 8 }
            spacing: 2
            MenuRow { text: "Wallpapers…"; onActivated: UI.openSettings("wallpapers", win.screen) }
            MenuRow { text: "Next wallpaper"; onActivated: Wallpapers.step(1) }
            MenuRow { text: "Settings…"; onActivated: UI.openSettings("appearance", win.screen) }
            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider; Layout.margins: 4 }
            MenuRow { text: "Open terminal"; onActivated: Backend.run(Settings.terminal) }
            MenuRow { text: "Files"; onActivated: Backend.run("xdg-open \"$HOME\"") }
            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider; Layout.margins: 4 }
            MenuRow { text: Theme.dark ? "Switch to light mode" : "Switch to dark mode"; onActivated: Settings.darkMode = !Settings.darkMode }
            MenuRow { text: Settings.showDashboard ? "Hide dashboard" : "Show dashboard"; onActivated: Settings.showDashboard = !Settings.showDashboard }
            MenuRow { text: Settings.animatedWallpaper ? "Pause wallpaper animation" : "Animate wallpaper"; onActivated: Settings.animatedWallpaper = !Settings.animatedWallpaper }
            RowLayout {
                Layout.fillWidth: true
                Layout.margins: 6
                spacing: 8
                Repeater {
                    model: Object.keys(Settings.accents)
                    delegate: Rectangle {
                        required property string modelData
                        width: 24; height: 24; radius: 12
                        color: Settings.accents[modelData]
                        border { width: Settings.accentName === modelData ? 3 : 0; color: Theme.text }
                        scale: sw.containsMouse ? 1.15 : 1
                        Behavior on scale { NumberAnimation { duration: Theme.dur(120) } }
                        MouseArea { id: sw; anchors.fill: parent; hoverEnabled: true; onClicked: Settings.accentName = parent.modelData }
                    }
                }
            }
            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider; Layout.margins: 4 }
            MenuRow { text: "Reload mzm-shell"; onActivated: Quickshell.reload(true) }
        }
    }
}

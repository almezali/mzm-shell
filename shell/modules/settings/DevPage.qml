import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.services

Flickable {
    id: page

    property var projects: []
    property var hosts: []
    property var units: []
    property string scope: "user"
    property var cont: ({ tool: null, items: [] })
    contentHeight: col.implicitHeight + 8
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    function dirs() { return Settings.devDirs.split(",").map(s => s.trim()).filter(s => s !== "") }
    function loadProjects() { Backend.call(["projects"].concat(dirs()), r => { if (Array.isArray(r)) projects = r }) }
    function loadUnits() { Backend.call(["services", scope], r => { if (Array.isArray(r)) units = r; else units = [] }) }
    function loadContainers() { Backend.call(["containers"], r => { if (r && r.items) cont = r }) }
    function unitAction(name, action) { Backend.call(["service-action", scope, name, action], r => { if (r && r.ok === false) Backend.actionFailed(String(r.error)); loadUnits() }) }
    function contAction(id, action) { Backend.call(["container-action", id, action], r => { if (r && r.ok === false) Backend.actionFailed(String(r.error)); loadContainers() }) }
    function open(cmd, path) { Quickshell.execDetached(["sh", "-c", cmd, "sh", path]) }
    Component.onCompleted: { loadProjects(); Backend.call(["ssh-hosts"], r => { if (Array.isArray(r)) hosts = r }) }

    component Field: Rectangle {
        id: f
        property alias text: ti.text
        signal edited(string v)
        Layout.fillWidth: true; implicitHeight: 36; radius: 9; color: Theme.card
        border { width: 1.5; color: ti.activeFocus ? Theme.accent : Theme.divider }
        TextInput { id: ti; anchors { fill: parent; leftMargin: 10; rightMargin: 10 } verticalAlignment: TextInput.AlignVCenter; color: Theme.text; font.pixelSize: 12; clip: true; selectByMouse: true; onEditingFinished: f.edited(text) }
    }
    component Row2: Rectangle {
        property string title: ""
        property string subtitle: ""
        default property alias actions: act.data
        Layout.fillWidth: true; implicitHeight: 46; radius: 10; color: Theme.card
        border { width: 1; color: Theme.divider }
        RowLayout {
            anchors { fill: parent; leftMargin: 12; rightMargin: 8 }
            spacing: 8
            ColumnLayout { Layout.fillWidth: true; spacing: 0
                Text { text: title; color: Theme.text; font { pixelSize: 13; weight: Font.Medium } elide: Text.ElideRight; Layout.fillWidth: true }
                Text { visible: subtitle !== ""; text: subtitle; color: Theme.textFaint; font.pixelSize: 10; elide: Text.ElideMiddle; Layout.fillWidth: true } }
            Row { id: act; spacing: 6 }
        }
    }

    ColumnLayout {
        id: col
        width: page.width
        spacing: 12

        Text { text: "Developer tools"; color: Theme.text; font { pixelSize: 22; weight: Font.Bold } }
        Text { text: "Tip: in the command palette type  p  to jump to a project and  ssh  to connect to a host."; color: Theme.textFaint; font.pixelSize: 11; wrapMode: Text.Wrap; Layout.fillWidth: true }

        Text { text: "Editor command"; color: Theme.textDim; font.pixelSize: 12 }
        Field { text: Settings.editorCommand; onEdited: v => Settings.editorCommand = v }
        Text { text: "AI command for the clipboard (translate / summarize) — leave empty to disable"; color: Theme.textDim; font.pixelSize: 12 }
        Field { text: Settings.aiCommand; onEdited: v => Settings.aiCommand = v }
        Text { text: "Example for a local model:  ollama run llama3.2   — nothing is sent anywhere unless the command you write does it."; color: Theme.textFaint; font.pixelSize: 10; wrapMode: Text.Wrap; Layout.fillWidth: true }
        Text { text: "Project folders (comma separated, empty = ~/Projects, ~/dev, ~/code, …)"; color: Theme.textDim; font.pixelSize: 12 }
        Field { text: Settings.devDirs; onEdited: v => { Settings.devDirs = v; page.loadProjects() } }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        RowLayout { Layout.fillWidth: true
            Text { text: "Projects  ·  " + page.projects.length; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } Layout.fillWidth: true }
            Chip { text: "Rescan"; onClicked: page.loadProjects() } }
        Repeater {
            model: page.projects.slice(0, 30)
            delegate: Row2 {
                id: pr
                required property var modelData
                title: modelData.name + (modelData.branch ? "   ⎇ " + modelData.branch : "")
                subtitle: modelData.path
                Chip { text: "Editor"; implicitHeight: 26; onClicked: page.open(Settings.editorCommand + " \"$1\"", pr.modelData.path) }
                Chip { text: "Terminal"; implicitHeight: 26; onClicked: page.open("cd \"$1\" && exec " + Settings.terminal, pr.modelData.path) }
                Chip { text: "Folder"; implicitHeight: 26; onClicked: page.open("xdg-open \"$1\"", pr.modelData.path) }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        Text { text: "SSH hosts  ·  " + page.hosts.length; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } }
        Flow {
            Layout.fillWidth: true; spacing: 8
            Repeater { model: page.hosts; delegate: Chip { required property string modelData; text: modelData; onClicked: page.open("exec " + Settings.terminal + " -e ssh \"$1\"", modelData) } }
        }
        Text { visible: page.hosts.length === 0; text: "No hosts in ~/.ssh/config"; color: Theme.textFaint; font.pixelSize: 11 }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        RowLayout { Layout.fillWidth: true; spacing: 8
            Text { text: "Services"; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } Layout.fillWidth: true }
            Chip { text: "User"; selected: page.scope === "user"; onClicked: { page.scope = "user"; page.loadUnits() } }
            Chip { text: "System"; selected: page.scope === "system"; onClicked: { page.scope = "system"; page.loadUnits() } }
            Chip { text: "Load"; selected: true; onClicked: page.loadUnits() } }
        Repeater {
            model: page.units.slice(0, 40)
            delegate: Row2 {
                id: un
                required property var modelData
                title: modelData.name
                subtitle: modelData.active + " (" + modelData.sub + ") — " + modelData.description
                Chip { visible: un.modelData.active !== "active"; text: "Start"; implicitHeight: 26; onClicked: page.unitAction(un.modelData.name, "start") }
                Chip { visible: un.modelData.active === "active"; text: "Stop"; danger: true; implicitHeight: 26; onClicked: page.unitAction(un.modelData.name, "stop") }
                Chip { text: "Restart"; implicitHeight: 26; onClicked: page.unitAction(un.modelData.name, "restart") }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.divider }
        RowLayout { Layout.fillWidth: true
            Text { text: "Containers" + (page.cont.tool ? "  ·  " + page.cont.tool : ""); color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } Layout.fillWidth: true }
            Chip { text: "Load"; selected: true; onClicked: page.loadContainers() } }
        Repeater {
            model: page.cont.items
            delegate: Row2 {
                id: ct
                required property var modelData
                title: modelData.name
                subtitle: modelData.image + " — " + modelData.status
                Chip { visible: ct.modelData.state !== "running"; text: "Start"; implicitHeight: 26; onClicked: page.contAction(ct.modelData.id, "start") }
                Chip { visible: ct.modelData.state === "running"; text: "Stop"; danger: true; implicitHeight: 26; onClicked: page.contAction(ct.modelData.id, "stop") }
                Chip { text: "Restart"; implicitHeight: 26; onClicked: page.contAction(ct.modelData.id, "restart") }
            }
        }
    }
}

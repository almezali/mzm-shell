import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services

WidgetFrame {
    id: w
    wid: "calendar"; defX: 0.72; defY: 0.5
    width: 262; height: 246

    readonly property date now: Clock.date
    readonly property var cells: {
        const y = now.getFullYear(), m = now.getMonth()
        const fdow = Qt.locale().firstDayOfWeek % 7
        const offset = (new Date(y, m, 1).getDay() - fdow + 7) % 7
        const out = []
        for (let i = 0; i < 42; i++) { const d = new Date(y, m, 1 - offset + i); out.push({ day: d.getDate(), inMonth: d.getMonth() === m, today: d.getDate() === now.getDate() && d.getMonth() === now.getMonth() && d.getFullYear() === now.getFullYear() }) }
        return out
    }

    ColumnLayout {
        anchors { fill: parent; margins: 14 }
        spacing: 4
        Text { text: Qt.locale().monthName(w.now.getMonth(), Locale.LongFormat) + " " + w.now.getFullYear(); color: Theme.text; font { pixelSize: 14; weight: Font.DemiBold } }
        GridLayout {
            Layout.fillWidth: true
            columns: 7; rowSpacing: 1; columnSpacing: 0
            Repeater {
                model: 7
                delegate: Text { required property int index; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
                    text: Qt.locale().dayName((Qt.locale().firstDayOfWeek % 7 + index) % 7, Locale.ShortFormat).slice(0, 2); color: Theme.textFaint; font.pixelSize: 10 }
            }
            Repeater {
                model: w.cells
                delegate: Item {
                    required property var modelData
                    Layout.fillWidth: true; implicitHeight: 28
                    Rectangle { anchors.centerIn: parent; width: 24; height: 24; radius: 12; color: modelData.today ? Theme.accent : "transparent" }
                    Text { anchors.centerIn: parent; text: modelData.day; color: modelData.today ? Theme.onAccent : (modelData.inMonth ? Theme.text : Theme.textFaint); opacity: modelData.inMonth || modelData.today ? 1 : 0.5; font { pixelSize: 11; weight: modelData.today ? Font.Bold : Font.Normal } }
                }
            }
        }
    }
}

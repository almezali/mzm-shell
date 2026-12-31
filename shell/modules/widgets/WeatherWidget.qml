import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services

// Opt-in: asks wttr.in for the weather of the city you type in Settings › Desktop widgets.
WidgetFrame {
    id: w
    wid: "weather"; defX: 0.72; defY: 0.74
    width: 262; height: 170

    property var data: null
    property string error: ""

    function load() {
        if (Settings.weatherCity.trim() === "") { data = null; return }
        Backend.call(["weather", Settings.weatherCity], r => {
            if (r && r.ok === false) { error = String(r.error); return }
            error = ""; data = r
        })
    }
    Component.onCompleted: Qt.callLater(load)
    Connections { target: Settings; function onWeatherCityChanged() { cityDelay.restart() } }
    Timer { id: cityDelay; interval: 1200; onTriggered: w.load() }
    Timer { interval: 1800000; repeat: true; running: true; onTriggered: w.load() }

    ColumnLayout {
        anchors { fill: parent; margins: 16 }
        spacing: 4
        Text { visible: !w.data; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.textDim; font.pixelSize: 12
               text: Settings.weatherCity.trim() === "" ? "Set a city in Settings › Desktop widgets" : (w.error !== "" ? w.error : "Loading weather…") }
        RowLayout {
            visible: !!w.data
            spacing: 12
            Text { text: w.data ? w.data.temp + "°" : ""; color: Theme.text; font { pixelSize: 44; weight: Font.Light } }
            ColumnLayout {
                spacing: 0
                Text { text: w.data ? w.data.place : ""; color: Theme.text; font { pixelSize: 13; weight: Font.DemiBold } }
                Text { text: w.data ? w.data.desc : ""; color: Theme.textDim; font.pixelSize: 12 }
                Text { text: w.data ? "Feels " + w.data.feels + "° · 💧" + w.data.humidity + "% · " + w.data.wind + " km/h" : ""; color: Theme.textFaint; font.pixelSize: 10 }
            }
        }
        Item { Layout.fillHeight: true }
        RowLayout {
            visible: !!w.data
            Layout.fillWidth: true
            Repeater {
                model: w.data ? w.data.days : []
                delegate: ColumnLayout {
                    required property var modelData
                    Layout.fillWidth: true; spacing: 0
                    Text { Layout.alignment: Qt.AlignHCenter; text: Qt.formatDate(new Date(modelData.date), "ddd"); color: Theme.textFaint; font.pixelSize: 10 }
                    Text { Layout.alignment: Qt.AlignHCenter; text: modelData.max + "° / " + modelData.min + "°"; color: Theme.text; font { pixelSize: 11; weight: Font.Medium } }
                }
            }
        }
    }
}

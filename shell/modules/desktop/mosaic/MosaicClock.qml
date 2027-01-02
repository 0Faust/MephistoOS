pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets

// The clock as stained glass (widgets/ClockWidget, `src`):
//   S  the time, a strip with the date and the degrees
//   M  the time, the date, the weather
//   L  the same, the next hours' weather and the nearest reminder
// No weather (off, or no answer yet): the time and the date take its room.
PaneSheet {
    id: root

    readonly property string size: src.size
    readonly property bool weather: src.weatherOn
    readonly property var wx: src.wx
    readonly property string date: cap(src.dateText)
    cols: size === "s" ? 2 : 4
    rows: size === "l" ? 2 : 1

    // the hours ahead: every second one, four of them
    readonly property var hours: size === "l" && weather ? (wx.hours || []).filter(h => h.at > src.nowMs).filter((h, i) => i % 2 === 1).slice(0, 4) : []
    readonly property var plan: {
        CalendarEvents.revision;
        return size === "l" ? CalendarEvents.upcoming()[0] || null : null;
    }
    function cap(t) {
        return t.charAt(0).toUpperCase() + t.slice(1);
    }

    readonly property real split: 0.64
    readonly property real low: 0.58

    Pane {
        id: time
        tone: "a"
        at: root.size === "s" ? Qt.rect(0, 0, 1, 0.68) : root.size === "m" ? Qt.rect(0, 0, root.weather ? 0.44 : 0.55, 1) : Qt.rect(0, 0, root.weather ? root.split : 1, root.low)
        PaneText {
            on: time
            anchors.centerIn: parent
            width: parent.width - time.pad * 2
            horizontalAlignment: Text.AlignHCenter
            px: root.size === "s" ? 46 : root.size === "m" ? 62 : 86
            thin: true
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 16
            text: root.src.timeText
        }
    }

    Pane {
        id: strip
        visible: root.size === "s"
        at: Qt.rect(0, 0.68, 1, 0.32)
        PaneText {
            on: strip
            anchors.centerIn: parent
            width: parent.width - strip.pad * 2
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: root.src.shortDate + (root.weather ? "  ·  " + Forecast.deg(root.wx.temp) : "")
        }
    }

    Pane {
        id: day
        visible: root.size !== "s"
        at: root.size === "m" ? Qt.rect(time.at.width, 0, root.weather ? 0.3 : 0.45, 1) : Qt.rect(0, root.low, root.hours.length ? 0.5 : 1, 1 - root.low)
        // M: the weekday over the day; L: both in a line, the nearest reminder under them
        Column {
            x: day.pad
            width: parent.width - day.pad * 2
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.u
            PaneText {
                on: day
                width: parent.width
                elide: Text.ElideRight
                font.bold: true
                text: root.size === "m" ? root.date.split(", ")[0] : root.date
            }
            PaneText {
                on: day
                width: parent.width
                soft: true
                elide: Text.ElideRight
                wrapMode: root.size === "l" ? Text.Wrap : Text.NoWrap
                maximumLineCount: 2
                text: root.size === "m" ? root.date.split(", ").slice(1).join(", ") : root.plan ? CalendarEvents.dayText(root.plan.at, new Date(root.src.nowMs)).replace(/^(сегодня|today), /, "") + " " + root.plan.text : I18n.t("Дел нет", "Nothing planned")
            }
        }
    }

    Pane {
        id: sky
        visible: root.size !== "s" && root.weather
        tone: "tb"
        at: root.size === "m" ? Qt.rect(0.74, 0, 0.26, 1) : Qt.rect(root.split, 0, 1 - root.split, root.low)
        Column {
            x: sky.pad
            width: parent.width - sky.pad * 2
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.u * 2
            Row {
                spacing: Theme.u * 3
                MosaicWeather {
                    anchors.verticalCenter: parent.verticalCenter
                    code: root.src.wxCode
                    day: root.src.wxDay
                    size: Theme.u * (root.size === "l" ? 20 : 15)
                }
                PaneText {
                    on: sky
                    anchors.verticalCenter: parent.verticalCenter
                    px: root.size === "l" ? 34 : 26
                    thin: root.size === "l"
                    text: Forecast.deg(root.wx.temp)
                }
            }
            PaneText {
                on: sky
                soft: true
                width: parent.width
                wrapMode: Text.Wrap
                maximumLineCount: 2
                lineHeight: 0.9
                elide: Text.ElideRight
                text: root.cap(Forecast.words(root.src.wxCode))
            }
            PaneText {
                on: sky
                soft: true
                visible: root.size === "l"
                width: parent.width
                elide: Text.ElideRight
                text: I18n.t("Ветер ", "Wind ") + Math.round(root.wx.wind || 0) + I18n.t(" м/с", " m/s")
            }
        }
    }

    Pane {
        id: ahead
        visible: root.hours.length > 0
        tone: "tc"
        at: Qt.rect(0.5, root.low, 0.5, 1 - root.low)
        Row {
            x: ahead.pad
            width: parent.width - ahead.pad * 2
            anchors.verticalCenter: parent.verticalCenter
            Repeater {
                model: root.hours
                Column {
                    id: hour
                    required property var modelData
                    width: parent ? parent.width / root.hours.length : 0
                    PaneText {
                        on: ahead
                        soft: true
                        kind: "tiny"
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: I18n.time(new Date(hour.modelData.at), false).replace(/:00/, "")
                    }
                    MosaicWeather {
                        anchors.horizontalCenter: parent.horizontalCenter
                        code: hour.modelData.code
                        day: hour.modelData.day
                        size: Theme.u * 11
                    }
                    PaneText {
                        on: ahead
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Forecast.deg(hour.modelData.temp)
                    }
                }
            }
        }
    }
}

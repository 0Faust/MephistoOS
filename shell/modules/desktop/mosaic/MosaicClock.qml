pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets

// The desktop clock in the Mosaic look (widgets/ClockWidget, `src`): a light time, the date, the
// weather in colour; L adds the wind, how it feels and the day's range.
Item {
    id: root

    required property var src
    readonly property string size: src.size
    readonly property bool weather: src.weatherOn

    implicitWidth: size === "s" ? Math.max(Theme.u * 80, small.implicitWidth) : Math.max(Theme.u * (size === "l" ? 156 : 136), top.implicitWidth)
    implicitHeight: size === "s" ? small.implicitHeight : col.implicitHeight

    component Time: PxText {
        text: root.src.timeText
        font.family: Theme.fontTitle
        font.weight: Font.Light
        lineHeight: 0.9
    }

    Column {
        id: small
        visible: root.size === "s"
        anchors.horizontalCenter: parent.horizontalCenter
        Time {
            anchors.horizontalCenter: parent.horizontalCenter
            font.pixelSize: Theme.fontPx(40, Theme.fontTitle)
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.u * 3
            PxText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.src.shortDate
                color: Theme.textDim
            }
            MosaicWeather {
                visible: root.weather
                anchors.verticalCenter: parent.verticalCenter
                code: root.src.wxCode
                day: root.src.wxDay
                size: Theme.u * 10
            }
            PxText {
                visible: root.weather
                anchors.verticalCenter: parent.verticalCenter
                text: Forecast.deg(root.src.wx.temp)
            }
        }
    }

    Column {
        id: col
        visible: root.size !== "s"
        width: parent.width
        spacing: Theme.u * 5
        Item {
            id: top
            width: parent.width
            implicitWidth: left.implicitWidth + (right.visible ? right.implicitWidth + Theme.u * 12 : 0)
            implicitHeight: Math.max(left.implicitHeight, right.visible ? right.implicitHeight : 0)
            Column {
                id: left
                anchors.verticalCenter: parent.verticalCenter
                x: right.visible ? 0 : (parent.width - width) / 2
                Time {
                    font.pixelSize: Theme.fontPx(root.size === "l" ? 68 : 54, Theme.fontTitle)
                }
                PxText {
                    leftPadding: Theme.u * 2
                    text: root.src.dateText.charAt(0).toUpperCase() + root.src.dateText.slice(1)
                    font.pixelSize: Theme.fontPx(root.size === "l" ? 16 : 14, Theme.fontTitle)
                    color: Theme.textDim
                }
            }
            Column {
                id: right
                visible: root.weather
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                MosaicWeather {
                    anchors.horizontalCenter: parent.horizontalCenter
                    code: root.src.wxCode
                    day: root.src.wxDay
                    size: Theme.u * (root.size === "l" ? 32 : 26)
                }
                PxText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Forecast.deg(root.src.wx.temp)
                    font.family: Theme.fontTitle
                    font.pixelSize: Theme.fontPx(root.size === "l" ? 24 : 20, Theme.fontTitle)
                }
            }
        }
        Row {
            visible: root.size === "l" && root.weather
            spacing: Theme.u * 4
            Repeater {
                model: root.size === "l" ? 3 : 0
                MosaicCard {
                    id: cell
                    color: Qt.alpha(Theme.text, 0.045)
                    required property int index
                    width: (col.width - Theme.u * 8) / 3
                    height: cellCol.implicitHeight + Theme.u * 6
                    Column {
                        id: cellCol
                        anchors.centerIn: parent
                        PxText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            kind: "tiny"
                            color: Theme.textDim
                            text: [I18n.t("ощущается", "feels like"), I18n.t("ветер", "wind"), I18n.t("за день", "today")][cell.index]
                        }
                        PxText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: [Forecast.deg(root.src.wx.feels), Math.round(root.src.wx.wind || 0) + I18n.t(" м/с", " m/s"), Forecast.deg(root.src.wx.min) + " … " + Forecast.deg(root.src.wx.max)][cell.index]
                        }
                    }
                }
            }
        }
    }
}

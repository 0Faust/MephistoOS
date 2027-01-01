pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.widgets
import qs.modules.desktop.mosaic

// The desktop clock. Stands still while nobody can see the desk.
//   S  the time, the weather small under it
//   M  the time and the date, the weather in the corner
//   L  a big time, the date, and the weather in words: feels like, wind, the day's ↑ ↓
// The weather (services/Weather, Open-Meteo) is on unless its right-click toggle says no.
// In hell (Theme.realm): Roman numerals in blackletter over a pentagram, the degrees Roman
// too, and between three and four in the night the date gives way to "hora diaboli".
Item {
    id: root

    property string screenName
    property var widget
    property string size: "m"
    property string frameKind: "window"
    property bool face: true
    readonly property bool passive: true     // nothing to click: no input copy needed
    readonly property var st: widget && widget.settings ? widget.settings : ({})
    readonly property bool seconds: !!st.seconds
    readonly property bool weatherWanted: st.weather !== false
    readonly property bool weatherOn: weatherWanted && Forecast.ok
    readonly property var wx: Forecast.now || ({})
    readonly property int wxCode: root.wx.code === undefined ? -1 : root.wx.code
    readonly property bool wxDay: root.wx.day !== false

    readonly property bool hell: Theme.hell
    readonly property var body: hell ? hellBody : heavenBody
    readonly property int minContentW: Theme.u * (size === "l" ? 156 : size === "m" ? 136 : 76)
    implicitWidth: mosaicView.item ? mosaicView.item.implicitWidth : Math.max(minContentW, body.implicitWidth + (size === "s" ? 0 : Theme.u * 8))
    implicitHeight: mosaicView.item ? mosaicView.item.implicitHeight : body.implicitHeight
    readonly property string timeText: I18n.time(clock.date, seconds)
    readonly property var locale: Qt.locale(I18n.english ? "en_US" : "ru_RU")
    // "понедельник, 5 октября" ("d MMMM" keeps the month's genitive in Russian)
    readonly property string dateText: locale.toString(clock.date, I18n.english ? "dddd, MMMM d" : "dddd, d MMMM")
    readonly property string shortDate: locale.toString(clock.date, I18n.english ? "ddd, MMM d" : "ddd, d MMM")
    readonly property int timePx: Theme.fontPx(size === "s" ? 32 : size === "l" ? (Theme.relic ? 76 : 62) : 54, Theme.fontTitle)

    SystemClock {
        id: clock
        enabled: !Shell.hiddenScreen(root.screenName)
        precision: root.seconds ? SystemClock.Seconds : SystemClock.Minutes
    }

    // the Mosaic look draws the same numbers its own way
    Loader {
        id: mosaicView
        active: Theme.mosaic && !Theme.hell
        width: parent.width
        sourceComponent: MosaicClock {
            src: root
        }
    }

    // ---- heaven ----
    // (Components, not inline `component`s: those can't see this file's ids)
    Component {
        id: timeView
        Item {
            implicitWidth: mainTime.implicitWidth
            implicitHeight: mainTime.implicitHeight
            // Crisp 1u pixel drop shadow in Classic (razor-sharp like the mockup, no fuzzy outline)
            PxText {
                visible: !Theme.relic && !Theme.hell && Theme.dark
                x: Theme.u
                y: Theme.u
                text: mainTime.text
                font.family: mainTime.font.family
                font.pixelSize: mainTime.font.pixelSize
                color: Theme.edge
            }
            PxText {
                id: mainTime
                text: I18n.time(clock.date, root.seconds)
                font.family: Theme.fontTitle
                font.pixelSize: root.timePx
                color: Theme.relic ? Theme.relicInk : Theme.dark ? Theme.text : Theme.edge
                style: Theme.relic && !Theme.relicDark ? Text.Normal : (!Theme.relic && !Theme.hell && Theme.dark) ? Text.Normal : Text.Outline
                styleColor: Theme.relic ? "#5a1420" : Qt.alpha(Theme.accent, 0.6)
            }
        }
    }
    Item {
        id: heavenBody
        visible: !root.hell && !mosaicView.active
        implicitWidth: root.size === "s" ? sCol.implicitWidth : root.size === "l" ? lCol.implicitWidth : mRow.implicitWidth
        implicitHeight: root.size === "s" ? sCol.implicitHeight : root.size === "l" ? lCol.implicitHeight : mRow.implicitHeight
        anchors.horizontalCenter: parent.horizontalCenter

        // S: the time, the weather small under it
        Column {
            id: sCol
            visible: root.size === "s"
            spacing: Theme.u
            Loader {
                anchors.horizontalCenter: parent.horizontalCenter
                sourceComponent: timeView
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.u * 3
                PxText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.shortDate
                    kind: "tiny"
                    dim: true
                }
                PxWeather {
                    visible: root.weatherOn
                    anchors.verticalCenter: parent.verticalCenter
                    code: root.wxCode
                    day: root.wxDay
                    pixel: Math.max(1, Theme.u - 1)
                    artPx: 32
                    ink: Theme.relic ? "#090407" : (Theme.dark ? Theme.text : Theme.edge)
                    fill: Theme.relic ? "#e5c9a8" : Theme.accent
                    light: Theme.relic ? "#e5c9a8" : "#ffffff"
                    fill2: Theme.relic ? Theme.relicGold : Theme.accent2
                    fill3: Theme.relic ? "#e5b34b" : Theme.accent3
                    body: Theme.relic ? "#9e7b56" : (Theme.dark ? Theme.faceAlt : Theme.sunken)
                }
                PxText {
                    visible: root.weatherOn
                    anchors.verticalCenter: parent.verticalCenter
                    text: Forecast.deg(root.wx.temp)
                    kind: "tiny"
                    font.bold: true
                    color: Theme.relic ? Theme.relicGold : Theme.text
                }
            }
        }

        // M: the time and the date, the weather in the corner
        Row {
            id: mRow
            visible: root.size === "m"
            spacing: Theme.u * 8
            Column {
                spacing: Theme.u * 2
                Loader {
                    anchors.horizontalCenter: parent.horizontalCenter
                    sourceComponent: timeView
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: Theme.u * 3
                    PxIcon {
                        visible: Theme.relic
                        anchors.verticalCenter: parent.verticalCenter
                        name: Theme.relic ? "sparkle" : "heart"
                        ink: Theme.relic ? "#090407" : (Theme.dark ? Theme.text : Theme.edge)
                        fill: Theme.relic ? Theme.relicGold : Theme.accent
                        light: Theme.relic ? "#faecc8" : "#ffffff"
                    }
                    PxText {
                        text: root.dateText
                        kind: "title"
                        dim: !Theme.relic
                        color: Theme.relic ? Theme.relicInkDim : Theme.textDim
                    }
                }
            }
            Column {
                visible: root.weatherOn
                spacing: Theme.u * 2
                topPadding: Theme.u * 2
                PxWeather {
                    anchors.horizontalCenter: parent.horizontalCenter
                    code: root.wxCode
                    day: root.wxDay
                    pixel: Theme.u * 2
                    artPx: 32
                    ink: Theme.relic ? "#090407" : (Theme.dark ? Theme.text : Theme.edge)
                    fill: Theme.relic ? "#e5c9a8" : Theme.accent
                    light: Theme.relic ? "#e5c9a8" : "#ffffff"
                    fill2: Theme.relic ? Theme.relicGold : Theme.accent2
                    fill3: Theme.relic ? "#e5b34b" : Theme.accent3
                    body: Theme.relic ? "#9e7b56" : (Theme.dark ? Theme.faceAlt : Theme.sunken)
                }
                PxText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Forecast.deg(root.wx.temp)
                    kind: "title"
                    font.bold: true
                    color: Theme.relic ? Theme.relicGold : Theme.text
                }
            }
        }

        // L: balanced 2-column cozy layout in Classic (matching approved mockup), stacked in Relic
        Column {
            id: lCol
            visible: root.size === "l"
            spacing: Theme.u * 3

            // Classic cozy L: big crisp time + date on left, 16-bit weather icon + temp on right, subtle footer below
            Row {
                visible: !Theme.relic
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.u * 8
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.u * 2
                    Loader {
                        anchors.horizontalCenter: parent.horizontalCenter
                        sourceComponent: timeView
                    }
                    PxText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.dateText
                        kind: "title"
                        dim: true
                        color: Theme.textDim
                    }
                }
                Column {
                    visible: root.weatherOn
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.u * 2
                    PxWeather {
                        anchors.horizontalCenter: parent.horizontalCenter
                        code: root.wxCode
                        day: root.wxDay
                        pixel: Theme.u * 2
                        artPx: 32 * Theme.u
                        ink: Theme.dark ? Theme.text : Theme.edge
                        fill: Theme.accent
                        light: "#ffffff"
                        fill2: Theme.accent2
                        fill3: Theme.accent3
                        body: Theme.dark ? Theme.faceAlt : Theme.sunken
                    }
                    PxText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Forecast.deg(root.wx.temp)
                        kind: "title"
                        font.bold: true
                        color: Theme.accent
                    }
                }
            }
            Rectangle {
                visible: !Theme.relic && root.weatherOn
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.max(Theme.u * 136, lFooter.implicitWidth)
                height: Math.max(1, Theme.u / 2)
                color: Qt.alpha(Theme.text, 0.16)
            }
            PxText {
                id: lFooter
                visible: !Theme.relic && root.weatherOn
                anchors.horizontalCenter: parent.horizontalCenter
                text: Forecast.words(root.wx.code) + " · " + I18n.t("ветер ", "wind ") + Math.round(root.wx.wind || 0) + I18n.t(" м/с", " m/s") + " · ↑" + Forecast.deg(root.wx.max) + " ↓" + Forecast.deg(root.wx.min)
                kind: "tiny"
                color: Theme.mix(Theme.textDim, Theme.text, 0.35)
            }

            // Relic L: centered time, date with sparkle, bronze/gold rule, and full weather row
            Loader {
                id: lTime
                visible: Theme.relic
                anchors.horizontalCenter: parent.horizontalCenter
                sourceComponent: timeView
            }
            Row {
                visible: Theme.relic
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.u * 3
                PxIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "sparkle"
                    ink: "#090407"
                    fill: Theme.relicGold
                    light: "#faecc8"
                }
                PxText {
                    text: root.dateText
                    kind: "title"
                    color: Theme.relicInkDim
                }
            }
            // clean crisp pixel rule in Relic (no crooked cross PNG)
            Item {
                visible: Theme.relic && root.weatherWanted
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.max(Theme.u * 60, lTime.width)
                height: Theme.u * 3
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: Theme.u
                    color: Theme.relicBronze
                    opacity: 0.75
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: Theme.u * 10
                    height: Theme.u
                    color: Theme.relicGold
                }
            }
            Item {
                visible: Theme.relic && root.weatherWanted
                anchors.horizontalCenter: parent.horizontalCenter
                implicitWidth: Math.max(Theme.u * 140, weatherRow.implicitWidth)
                implicitHeight: Math.max(Theme.u * 26, weatherRow.implicitHeight)
                Row {
                    id: weatherRow
                    visible: root.weatherOn
                    anchors.centerIn: parent
                    spacing: Theme.u * 5
                    PxWeather {
                        anchors.verticalCenter: parent.verticalCenter
                        code: root.wxCode
                        day: root.wxDay
                        pixel: Theme.u * 3
                        artPx: 32 * Theme.u
                        ink: "#090407"
                        fill: "#e5c9a8"
                        light: "#e5c9a8"
                        fill2: Theme.relicGold
                        fill3: "#e5b34b"
                        body: "#9e7b56"
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.u
                        PxText {
                            text: Forecast.deg(root.wx.temp) + "  " + Forecast.words(root.wx.code)
                            kind: "title"
                            font.bold: true
                            color: Theme.relicInk
                        }
                        PxText {
                            text: I18n.t("ощущается ", "feels like ") + Forecast.deg(root.wx.feels) + " · " + I18n.t("ветер ", "wind ") + Math.round(root.wx.wind || 0) + I18n.t(" м/с", " m/s")
                            kind: "tiny"
                            dim: true
                        }
                        PxText {
                            text: "↑ " + Forecast.deg(root.wx.max) + "  ↓ " + Forecast.deg(root.wx.min) + (Forecast.place ? "  · " + Forecast.place.name : "")
                            kind: "tiny"
                            dim: true
                        }
                    }
                }
                PxText {
                    visible: !root.weatherOn
                    anchors.centerIn: parent
                    text: "…"
                    kind: "tiny"
                    dim: true
                }
            }
        }
    }

    // ---- hell ----
    // the degrees in Roman too ("nulla" for zero, as the Romans had no numeral for it)
    function hellDeg(t) {
        if (t === undefined || t === null || isNaN(t))
            return "—";
        const r = Math.round(t);
        return r === 0 ? "nulla°" : (r < 0 ? "−" : "") + Theme.roman(Math.abs(r)) + "°";
    }
    Column {
        id: hellBody
        visible: root.hell
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Theme.u * (root.size === "l" ? 3 : 1)
        PxText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Theme.roman(clock.hours) + " : " + Theme.roman(clock.minutes) + (root.seconds ? " : " + Theme.roman(clock.seconds) : "")
            font.family: Theme.fontHell
            font.pixelSize: Theme.hellPx((root.size === "s" ? 1.4 : root.size === "l" ? 2.8 : 2) * Theme.fs)
            color: Theme.hellText
        }
        Row {
            visible: root.size !== "s"
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.u * 3
            PxIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: "pentagram"
                ink: Theme.hellRim
                fill: Theme.hellFace
            }
            PxText {
                readonly property bool witching: clock.hours === 3
                // "d MMMM" keeps the month's genitive in Russian; the day becomes Roman
                text: witching ? "hora diaboli" : root.locale.toString(clock.date, "dddd, d MMMM").replace(/\d+/, Theme.roman(clock.date.getDate()))
                kind: "title"
                font.family: Theme.hellCovers(text) ? Theme.fontHell : Theme.fontHellText
                font.pixelSize: Theme.hellCovers(text) ? Theme.hellPx(Theme.fs) : Theme.hellTextPx(Theme.fs)
                color: witching ? Theme.hellAccent : Theme.hellTextDim
            }
            PxIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: "pentagram"
                ink: Theme.hellRim
                fill: Theme.hellFace
            }
        }
        // the weather: the degrees in Roman, the words at L
        PxText {
            visible: root.weatherOn
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.hellDeg(root.wx.temp) + (root.size === "l" ? "  ·  " + Forecast.words(root.wx.code) + "  ·  ↑ " + root.hellDeg(root.wx.max) + "  ↓ " + root.hellDeg(root.wx.min) : "")
            font.family: Theme.hellCovers(text) ? Theme.fontHell : Theme.fontHellText
            font.pixelSize: Theme.hellCovers(text) ? Theme.hellPx(Theme.fs) : Theme.hellTextPx(Theme.fs)
            color: Theme.hellTextDim
        }
    }
}

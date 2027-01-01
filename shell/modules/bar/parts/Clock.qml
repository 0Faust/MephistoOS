import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.widgets
import qs.modules.bar

Item {
    id: root

    required property string screenName
    property bool above: true
    property bool showDate: true
    // in an upright bar (BarItem): as narrow as the bar. The hours and minutes alone in the big
    // line, the seconds and AM/PM small under them — "5:58 PM" (the 12-hour clock English
    // gets) and "17:58:23" in the title font stuck out of the bar and pushed its column aside
    property bool narrow: false
    readonly property var narrowParts: {
        const t = I18n.time(clock.date, false).split(" ");
        return [t[0], ((Config.bar.showSeconds ? Qt.formatTime(clock.date, ":ss") : "") + (t[1] ? " " + t[1] : "")).trim()];
    }
    readonly property var timeParts: {
        const t = I18n.time(clock.date, Config.bar.showSeconds).split(" ");
        return [t[0], t.slice(1).join(" ")];
    }
    // the hell bar (BarItem): the circle's text colours; the calendar open is its state
    property bool barInk: false
    readonly property bool barOpen: pop.visible
    Accessible.role: Accessible.Button
    Accessible.name: I18n.t("Календарь", "Calendar")
    Accessible.focusable: true
    Accessible.onPressAction: pop.toggle()

    implicitWidth: col.implicitWidth + Theme.u * (barInk ? 8 : 10)
    implicitHeight: col.implicitHeight

    // pauses on lock/idle, but keeps ticking when a window is fullscreen so the bar time stays accurate
    SystemClock {
        id: clock
        enabled: !Shell.locked && !Shell.setupLocked && !Shell.idleOver(root.screenName)
        precision: Config.bar.showSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }

    readonly property bool cozyClock: !root.barInk && !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.mosaic && Theme.dark

    // Classic 16-bit recessed LCD/CRT clock dock
    Rectangle {
        visible: root.cozyClock
        color: root.barOpen ? Theme.mix(Theme.sunken, Theme.accent, 0.16) : mouse.containsMouse ? Theme.mix(Theme.sunken, Theme.face, 0.35) : Theme.sunken
        anchors {
            fill: parent
            margins: 1
        }
    }
    BorderImage {
        visible: root.cozyClock
        anchors.fill: parent
        source: visible ? Qt.resolvedUrl("../../../assets/classic/input_frame.png") : ""
        horizontalTileMode: BorderImage.Stretch
        verticalTileMode: BorderImage.Stretch
        smooth: false
        asynchronous: true
        border {
            left: 4
            right: 4
            top: 4
            bottom: 4
        }
        Rectangle {
            visible: mouse.containsMouse || root.barOpen
            height: 1
            color: Theme.accent
            opacity: root.barOpen ? 0.90 : 0.65
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                leftMargin: 2
                rightMargin: 2
                topMargin: 1
            }
        }
    }

    PxBox {
        visible: Theme.relic && !root.barInk && (mouse.containsMouse || root.barOpen)
        anchors.fill: parent
        prominent: true
        sunken: root.barOpen
        color: root.barOpen ? (Theme.relicDark ? Theme.mix(Theme.faceAlt, Theme.relicCrimson, 0.45) : Theme.mix(Theme.face, Theme.relicCrimson, 0.18)) : Theme.mix(Theme.faceAlt, Theme.relicGold, 0.12)
        edgeColor: Theme.relicGold
    }

    Column {
        id: col
        anchors.centerIn: parent
        // the time; AM/PM (the 12-hour clock) small beside it, at the top like an index, so the
        // digits keep the line to themselves (the font's digits are all one width: the seconds
        // don't shake the bar)
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.u
            PxText {
                id: hours
                // the hell bar keeps its one line
                text: root.narrow ? root.narrowParts[0] : root.barInk ? I18n.time(clock.date, Config.bar.showSeconds) : root.timeParts[0]
                kind: root.showDate ? "body" : "title"
                font.bold: Theme.relic && !root.barInk
                color: root.barInk ? (root.barOpen ? Theme.hellAccent : Theme.hellText) : Theme.relic ? Theme.relicInk : Theme.text
            }
            PxText {
                visible: !root.narrow && !root.barInk && text !== ""
                y: Theme.u
                text: root.narrow ? "" : root.timeParts[1]
                kind: "tiny"
                color: root.barInk ? Theme.hellTextDim : Theme.relic ? Theme.relicGold : Theme.textDim
            }
        }
        PxText {
            visible: root.narrow && text !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.narrow ? root.narrowParts[1] : ""
            kind: "tiny"
            dim: true
            color: root.barInk ? Theme.hellTextDim : Theme.textDim
        }
        PxText {
            visible: root.showDate
            anchors.horizontalCenter: parent.horizontalCenter
            text: I18n.locale.toString(clock.date, I18n.english ? "ddd, MMM d" : "ddd d MMM")
            kind: "tiny"
            dim: !(Theme.relic && !root.barInk)
            color: root.barInk ? Theme.hellTextDim : Theme.relic ? Theme.relicInkDim : Theme.textDim
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: pop.toggle()
    }

    // built when the pointer comes to the clock, gone a while after it closed (LazyPopup)
    LazyPopup {
        id: pop
        panelId: "calendar"
        anchorItem: root
        warm: mouse.containsMouse
        CalendarPanel {
            id: panel
            anchorItem: root
            above: root.above
        }
    }
}

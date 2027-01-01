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

    readonly property bool plated: Theme.plates !== "" && !root.barInk

    SkinPlate {
        visible: root.plated
        anchors.fill: parent
        plate: root.barOpen ? "keyOn" : mouse.containsMouse ? "keyHover" : "bay"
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
                kind: root.showDate || root.plated ? "body" : "title"
                font.bold: root.plated
                color: root.barInk ? (root.barOpen ? Theme.hellAccent : Theme.hellText) : root.plated ? (root.barOpen ? "#fff6e0" : Theme.text) : Theme.text
            }
            PxText {
                visible: !root.narrow && !root.barInk && text !== ""
                y: Theme.u
                text: root.narrow ? "" : root.timeParts[1]
                kind: "tiny"
                color: root.barInk ? Theme.hellTextDim : root.plated ? MenuLook.brass : Theme.textDim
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
            dim: !root.plated
            color: root.barInk ? Theme.hellTextDim : root.plated ? MenuLook.brass : Theme.textDim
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

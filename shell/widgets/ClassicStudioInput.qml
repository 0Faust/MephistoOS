import QtQuick
import qs.config
import qs.services

// The pointer over the studio (widgets/ClassicStudio): one area for the whole desk that asks the
// scene what is under it, pixel by pixel. What answers gets an edge, a hand and a label that says
// what a click does; everywhere else the press goes on to the desktop (a selection, its menus).
Item {
    id: root

    property Item studio: null               // the scene, null = none
    required property string screenName
    signal pressed

    enabled: !!studio && visible
    readonly property string thing: studio ? studio.hover : ""

    // a widget that lies over the thing has the pointer
    function covered(x, y) {
        for (const uid of DesktopWidgets.uidsFor(screenName)) {
            const w = DesktopWidgets.hosts[uid];
            if (!w || !w.visible || w.width <= 0)
                continue;
            const p = w.mapFromItem(root, x, y);
            if (p.x >= 0 && p.y >= 0 && p.x < w.width && p.y < w.height)
                return true;
        }
        return false;
    }
    function find(x, y) {
        return studio && enabled && !covered(x, y) ? studio.thingAt(x, y) : "";
    }
    function look() {
        if (studio)
            studio.hover = hoverer.hovered ? find(hoverer.point.position.x, hoverer.point.position.y) : "";
    }
    onEnabledChanged: look()
    onThingChanged: {
        tip.shown = false;
        if (thing)
            rest.restart();
        else
            rest.stop();
    }
    Connections {
        target: root.studio
        // the cat sat up, the curtains moved: something else is under a pointer that stands still
        function onCatUpChanged() {
            root.look();
        }
        function onShutChanged() {
            later.restart();
        }
    }
    Timer {
        id: later
        interval: 1750
        onTriggered: root.look()
    }
    HoverHandler {
        id: hoverer
        cursorShape: root.thing ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPointChanged: root.look()
        onHoveredChanged: root.look()
    }
    MouseArea {
        property string held: ""
        property real wheel: 0
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        cursorShape: root.thing ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPressed: m => {
            held = root.find(m.x, m.y);
            m.accepted = held !== "";
            if (held)
                root.pressed();
        }
        onClicked: m => {
            if (held && root.find(m.x, m.y) === held)
                root.studio.press(held, m.x, m.y);
        }
        onWheel: w => {
            const t = root.find(w.x, w.y);
            if (!t || !root.studio.turns(t)) {
                w.accepted = false;
                return;
            }
            // a wheel's notch is 120, a touchpad sends it in crumbs
            wheel += w.angleDelta.y;
            while (Math.abs(wheel) >= 120) {
                root.studio.turn(t, wheel > 0 ? 1 : -1);
                wheel -= wheel > 0 ? 120 : -120;
            }
        }
    }
    Timer {
        id: rest
        interval: 380
        onTriggered: {
            tip.spot = hoverer.point.position;
            tip.shown = true;
        }
    }

    // the label: the thing's name, what a click does
    Item {
        id: tip
        property bool shown: false
        property point spot                  // where the pointer rested: a thing with no place of its own
        readonly property var words: root.studio && root.thing ? root.studio.about(root.thing) : kept
        property var kept: ["", ""]
        onWordsChanged: kept = words
        readonly property point at: {
            const p = root.studio && root.thing ? root.studio.tips[root.thing] : null;
            return p ? root.studio.toScreen(p[0], p[1]) : Qt.point(spot.x, spot.y - Theme.u * 6);
        }
        width: col.width + Theme.u * 10
        height: col.height + Theme.u * 7
        x: Math.round(Math.max(Theme.u * 3, Math.min(root.width - width - Theme.u * 3, at.x - width / 2)))
        y: Math.round(Math.max(Theme.u * 3, at.y - height))
        opacity: shown && root.thing ? 1 : 0
        visible: opacity > 0
        Behavior on opacity {
            NumberAnimation {
                duration: Motion.ms(120)
            }
        }
        PxBox {
            anchors.fill: parent
            prominent: true
        }
        Column {
            id: col
            anchors.centerIn: parent
            spacing: Theme.u
            PxText {
                width: Math.min(implicitWidth, Theme.u * 130)
                elide: Text.ElideRight
                maximumLineCount: 1
                kind: "title"
                text: tip.words[0]
            }
            PxText {
                width: Math.min(implicitWidth, Theme.u * 130)
                elide: Text.ElideRight
                maximumLineCount: 1
                dim: true
                text: tip.words[1]
            }
        }
    }
}

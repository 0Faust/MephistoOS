import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.widgets

// Left / center / right sections from BarLayout, across the taskbar or (on a side edge) in one
// column.
Item {
    id: root

    required property string screenName
    required property var barWindow
    property bool compact: false
    readonly property bool barGround: true      // Theme.onBar
    // a taskbar on the left or the right edge (BarLayout.vertical, like Windows 10): one column —
    // Start, the workspaces and the windows from the top, the rest (the centre's widgets
    // without the lyrics, then the right side's) at the bottom
    property bool vertical: false
    property int itemHeight: Theme.u * 15
    readonly property bool above: BarLayout.edge === "bottom"
    readonly property bool pixelBar: above && !vertical && Config.settingsUi.skin === "classic"
    readonly property var layout: BarLayout.effective
    readonly property bool lyricsShown: BarLayout.has("lyrics") && Config.lyrics.enabled && Lyrics.visibleToggle && Lyrics.hasLyrics && Lyrics.placeOn(screenName) === "bar"
    readonly property int gap: Theme.u * 4
    readonly property int edgeInset: pixelBar ? Theme.gap : Theme.u * 2

    Component.onCompleted: Shell.barViews[screenName] = root
    Component.onDestruction: {
        if (Shell.barViews[screenName] === root)
            delete Shell.barViews[screenName];
    }
    // upright: the widgets shown, in this item's coordinates (the self-test's check of the column)
    function columnItems() {
        const out = [];
        for (const sec of [vTop, vBottom])
            for (const c of sec.children) {
                if (c.wid === undefined || !c.visible || c.width <= 0 || c.height <= 0)
                    continue;
                const p = c.mapToItem(root, 0, 0);
                out.push({
                    "wid": c.wid,
                    "x": p.x,
                    "y": p.y,
                    "w": c.width,
                    "h": c.height
                });
            }
        return out;
    }
    function diagnostics() {
        return {
            width: width,
            lyricsShown: lyricsShown,
            leftWidth: left.width,
            leftImplicit: left.implicitWidth,
            rightX: right.x,
            rightWidth: right.width,
            centerX: center.x,
            centerWidth: center.width,
            centerImplicit: center.implicitWidth,
            leftNeed: center.leftNeed,
            lyricsMax: center.lyricsMax
        };
    }
    implicitHeight: itemHeight

    // Behind the widgets: right-clicks on task buttons keep their own action.
    ContextClick {
        anchors.fill: parent
        onMenu: (x, y) => panelMenu.openAt(x, y)
    }
    PanelMenu {
        id: panelMenu
        anchorItem: root
        above: root.above
    }
    // Over the widgets: any press on the bar closes the open popup first (the
    // grab of an xdg popup does not end on clicks inside the same client), then
    // lets the press through to whatever is underneath.
    MouseArea {
        anchors.fill: parent
        z: 100
        acceptedButtons: Qt.AllButtons
        onPressed: mouse => {
            PopupManager.barPressed();
            mouse.accepted = false;
        }
    }

    // ---- upright (a taskbar on the left or the right edge) ----
    Item {
        id: column
        anchors.fill: parent
        visible: root.vertical
        BarSection {
            id: vTop
            anchors.top: parent.top
            anchors.topMargin: Theme.u * 2
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: vBottom.top
            anchors.bottomMargin: root.gap + Theme.u * 3
            ids: root.vertical ? root.layout.left : []
            bar: root
            fillTasks: true
        }
        BarSection {
            id: vBottom
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Theme.u * 2
            anchors.left: parent.left
            anchors.right: parent.right
            ids: root.vertical ? root.layout.center.filter(id => id !== "lyrics").concat(root.layout.right) : []
            bar: root
            density: Config.bar.rightDensity || "normal"
        }
    }

    // ---- full width ----
    Item {
        id: full
        anchors.fill: parent
        visible: !root.vertical

        readonly property bool tasksLeft: root.layout.left.includes("tasks")
        readonly property real mid: width / 2
        // Settings → Bar → Start → "Taskbar": like Windows 11, Start with the window buttons in
        // the middle (they slide there and back); the lyrics then take the room on the left
        readonly property bool centered: Config.bar.taskbarAlign === "center"

        // Classic dark: recessed 16-bit studio tray bay behind right-side utility & status icons
        // (stops cleanly before the recessed LCD clock and ShowDesktop strip)
        Item {
            id: classicTrayBay
            readonly property bool classicDark: !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.mosaic && Theme.dark
            readonly property real padLeft: Theme.u * 2
            readonly property real padRight: Math.min(Theme.u * 2, Math.max(Theme.u, Math.floor(right.gap / 2)))
            readonly property real spanStart: {
                if (!classicDark || !right.visible || right.width <= 0)
                    return -1;
                let a = Infinity;
                for (const c of right.children) {
                    if (c.wid === undefined || c.wid === "clock" || c.wid === "showdesk" || !c.visible || c.width <= 0)
                        continue;
                    a = Math.min(a, c.x);
                }
                return a < Infinity ? a : -1;
            }
            readonly property real spanEnd: {
                if (!classicDark || !right.visible || right.width <= 0)
                    return -1;
                let b = -Infinity;
                for (const c of right.children) {
                    if (c.wid === undefined || c.wid === "clock" || c.wid === "showdesk" || !c.visible || c.width <= 0)
                        continue;
                    b = Math.max(b, c.x + c.width);
                }
                return b > -Infinity ? b : -1;
            }
            visible: classicDark && spanStart >= 0 && spanEnd > spanStart
            x: Math.round(right.x + spanStart - padLeft)
            anchors.verticalCenter: right.verticalCenter
            width: Math.round((spanEnd - spanStart) + padLeft + padRight)
            height: root.itemHeight + Theme.u
            z: -1

            Rectangle {
                color: Theme.mix(Theme.sunken, "#000000", 0.24)
                anchors {
                    fill: parent
                    margins: 1
                }
            }
            BorderImage {
                anchors.fill: parent
                source: parent.visible ? Qt.resolvedUrl("../../assets/classic/input_frame.png") : ""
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
            }
            Rectangle {
                height: 1
                color: Qt.rgba(0, 0, 0, 0.32)
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    leftMargin: 3
                    rightMargin: 3
                    topMargin: 2
                }
            }
        }
        // Recessed Sanctum obsidian-and-bronze system tray well behind right-side indicators
        Rectangle {
            visible: Theme.relic && right.visible && right.width > 0
            x: right.x - Theme.u * 2
            anchors.verticalCenter: right.verticalCenter
            width: right.width + Theme.u * 4
            height: root.itemHeight + Theme.u
            color: Qt.alpha(Theme.sunken, 0.86)
            border.width: Theme.u
            border.color: Qt.alpha(Theme.relicBronze, 0.72)
            z: -1
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Theme.u
                height: Theme.u
                color: Theme.relicDark ? Qt.alpha("#050203", 0.55) : Qt.alpha(Theme.lo, 0.45)
            }
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: Theme.u
                height: Theme.u
                color: Theme.relicDark ? Qt.alpha(Theme.relicGold, 0.16) : Qt.alpha(Theme.hi, 0.7)
            }
        }
        BarSection {
            id: right
            anchors.right: parent.right
            anchors.rightMargin: root.edgeInset
            anchors.verticalCenter: parent.verticalCenter
            ids: root.vertical ? [] : root.layout.right
            bar: root
            lyricsMax: Theme.u * 150
            density: Config.bar.rightDensity || "normal"
        }

        BarSection {
            id: center
            anchors.verticalCenter: parent.verticalCenter
            x: parent.centered ? root.edgeInset : Math.round(Math.max(leftNeed, Math.min(parent.mid - width / 2, right.x - root.gap - width)))
            ids: root.vertical ? [] : root.layout.center
            bar: root
            // widest centred run that still leaves room for the left side (+ a few task buttons) and the right side
            readonly property real leftNeed: root.edgeInset + left.implicitWidth + (parent.tasksLeft ? (root.compact ? Theme.u * 4 : Theme.u * 44) : 0) + root.gap
            // the lyrics box takes the song's longest line, up to all the room between the sides
            // (centred taskbar: the room left of the centred group)
            lyricsMax: parent.centered ? Math.max(0, left.x - root.gap - root.edgeInset - (root.layout.center.filter(id => id !== "runner").length > 1 ? Theme.u * 60 : 0)) : Math.max(0, Math.min(parent.width * 0.6, right.x - root.gap - leftNeed - (root.layout.center.filter(id => id !== "runner").length > 1 ? Theme.u * 60 : 0)))
        }

        BarSection {
            id: left
            anchors.verticalCenter: parent.verticalCenter
            // left: from the edge to the lyrics; centred: as wide as it needs, in the middle
            readonly property real room: Math.max(0, right.x - root.gap - root.edgeInset)
            readonly property real centeredX: Math.round(Math.max(root.edgeInset, Math.min((parent.width - width) / 2, right.x - root.gap - width)))
            x: parent.centered ? centeredX : root.edgeInset
            width: parent.centered ? Math.min(implicitWidth, room) : Math.max(implicitWidth, (center.implicitWidth > 0 && center.visible ? center.x : right.x - Theme.u * 6) - root.gap - x)
            ids: root.vertical ? [] : root.layout.left
            bar: root
            fillTasks: !parent.centered
            centered: parent.centered
            lyricsMax: Theme.u * 150
            // the Windows 11 slide when the alignment changes or a window button comes and goes
            Behavior on x {
                NumberAnimation {
                    duration: Motion.ms(320)
                    easing.type: Easing.OutCubic
                }
            }
        }
    }
}

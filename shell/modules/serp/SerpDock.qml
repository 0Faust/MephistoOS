pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// serp-skin: Serpantinum's dock — a flat slab at the bottom, every app on a tile of its own
// (surface0, radius 0.28 of the size, icon inset 0.14), the hovered one grows to 120% and lifts,
// its neighbours step aside. Under a tile: one window focused = an accent pill, else a dot per
// window (the first accent when focused). The apps: Serp.cfg.dockApps, else the taskbar's pins
// (Config.bar.taskPinned) — then the running ones that aren't pinned, after a line.
// Click: show the app (or start it); click its focused window: minimize; middle: a new one;
// right: its windows to pick. Autohide: comes up when the pointer touches the bottom edge.
PanelWindow {
    id: win

    required property var modelData
    readonly property string screenName: modelData.name

    readonly property int size: Serp.px(Serp.cfg.dockSize)
    readonly property int spacing: Serp.px(8)
    readonly property int pad: Serp.px(10)
    readonly property int margin: Serp.px(8)
    readonly property int slabH: size + pad * 2
    readonly property bool autohide: Serp.dockAutohideOn
    readonly property bool fullscreen: GameWatch.gameOrFullOn(screenName)
    property bool hover: false
    readonly property bool shown: items.length > 0 && !fullscreen && (!autohide || hover || menu.visible)

    // ---- the apps ----
    readonly property var pins: (Serp.cfg.dockApps && Serp.cfg.dockApps.length ? Serp.cfg.dockApps : Config.bar.taskPinned || [])
    function idOf(w) {
        const e = DesktopEntries.heuristicLookup(w.app_id);
        return e ? e.id : w.app_id || "#" + w.id;
    }
    readonly property var wins: Niri.windows.filter(w => !Minimize.isAppHidden(w))
    readonly property var winsByApp: {
        const m = {};
        for (const w of wins) {
            const pin = pins.find(p => p === w.app_id || p === idOf(w));
            const k = pin || idOf(w);
            (m[k] = m[k] || []).push(w);
        }
        return m;
    }
    readonly property var running: Serp.cfg.dockRunning ? Object.keys(winsByApp).filter(k => !pins.includes(k)) : []
    readonly property var items: pins.map(id => ({
                "id": id,
                "pinned": true
            })).concat(running.length ? [
            {
                "id": "|",
                "pinned": false
            }
        ].slice(pins.length ? 0 : 1) : []).concat(running.map(id => ({
                "id": id,
                "pinned": false
            })))

    function launch(id) {
        StartApps.launch(DesktopEntries.byId(id) || DesktopEntries.heuristicLookup(id));
    }
    function activate(id) {
        const ws = winsByApp[id] || [];
        if (!ws.length)
            return launch(id);
        const focused = ws.find(w => w.is_focused);
        if (focused && !Minimize.isMinimized(focused))
            return Minimize.request(focused.id, "bar");
        // the next of its windows after the focused one, minimized ones come back
        const w = ws.find(x => Minimize.isMinimized(x)) || ws[0];
        if (Minimize.isMinimized(w))
            Minimize.restore(w.id, false, screenName);
        else
            Niri.focusWindow(w.id);
    }

    screen: modelData
    anchors {
        bottom: true
        left: true
        right: true
    }
    // room above the slab for the lifted icon, the name and the menu (the mask passes it through).
    // One height always: grown when the menu opened, the surface was remade a size larger and the
    // dock jumped a frame or two (and the hover under the pointer flickered with it)
    implicitHeight: slabH + margin * 2 + Serp.px(48) + Serp.px(420)
    // the strip a bar on the bottom edge keeps for itself
    readonly property int barZone: Serp.cfg.barPosition === "bottom" ? Serp.barHeight : 0
    // the dock always stands on the bottom edge itself, in the middle of a bottom bar (the islands
    // stay at its ends) — it never rises above the bar
    // the bar keeps its own strip already: over it the dock adds only the part above
    exclusiveZone: Shell.dev || autohide ? 0 : Math.max(0, slabH + margin - barZone)
    exclusionMode: Shell.dev ? ExclusionMode.Ignore : ExclusionMode.Normal
    // what the snapshot maths needs: the whole inset from the bottom, the bar's and the dock's
    readonly property int dockInset: exclusiveZone + barZone
    // the bar's lift changes with the position setting, the zone itself may not: follow both
    onDockInsetChanged: Minimize.dockZone[screenName] = dockInset
    Component.onCompleted: {
        Minimize.dockZone[screenName] = dockInset;
        Minimize.dockEdge[screenName] = "bottom";
    }
    color: "transparent"
    WlrLayershell.namespace: "mephistoos-serpdock"
    WlrLayershell.layer: WlrLayer.Top
    ZoneReport {
        win: win
        key: "serpdock"
    }
    // only the slab takes the pointer (and the edge strip while hidden); on a bottom bar the column
    // down to the edge stays in the mask too, so a pointer left resting there keeps the dock up
    mask: Region {
        item: win.shown ? slab : edgeStrip
        Region {
            item: menu.visible ? menu : null
        }
        Region {
            item: win.shown && win.barZone > 0 ? catchArea : null
        }
    }
    BackgroundEffect.blurRegion: Serp.blurOn && win.shown ? blurRegion : null
    Region {
        id: blurRegion
        item: slab
        radius: slab.radius
    }

    Item {
        id: edgeStrip
        // the strip that brings the dock back stands just above a bottom bar, clear of it — the bar
        // can never take the hover; on the other edges it sits on the screen edge itself
        anchors.bottom: parent.bottom
        anchors.bottomMargin: win.barZone
        anchors.horizontalCenter: parent.horizontalCenter
        width: slab.width
        height: Serp.px(6)
    }
    Item {
        id: catchArea
        // a pointer thrown at a bottom bar stops on the edge, past the strip: this column keeps the
        // dock up instead of letting it drop once the leave timer runs out
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: edgeStrip.width
        height: win.slabH + win.margin + win.barZone
    }
    HoverHandler {
        id: hh
        onHoveredChanged: {
            if (hovered) {
                leave.stop();
                win.hover = true;
            } else
                leave.restart();
        }
    }
    Timer {
        id: leave
        interval: Math.max(200, Config.bar.autoHideMs || 600)
        onTriggered: win.hover = false
    }

    SerpBackdrop {
        id: glassBack
        screenName: win.screenName
    }
    SGlass {
        id: slab
        backdrop: glassBack
        // without the slide a hidden dock stopped 30 px above the surface's bottom and stayed on
        // screen as a clipped sliver that never went away
        readonly property real slide: win.shown ? 0 : height + win.margin + Serp.px(6)
        anchors.horizontalCenter: parent.horizontalCenter
        y: win.height - height - win.margin + slide
        width: row.width + win.pad * 2
        height: win.slabH
        radius: Math.min(Serp.px(18), Serp.radius * 1.6)
        Behavior on y {
            NumberAnimation {
                duration: win.shown ? Motion.durPanel : Motion.durClose + 40
                easing.type: win.shown ? Easing.OutExpo : Easing.InCubic
            }
        }
        Behavior on width {
            NumberAnimation {
                duration: Serp.normal
                easing.type: Easing.OutCubic
            }
        }
        // Specular Liquid Glass dock crystal rim + top highlight
        Rectangle {
            visible: Serp.glassOn
            z: 5
            radius: slab.radius
            color: Qt.rgba(0, 0, 0, 0)
            border.width: 1
            border.color: Qt.alpha(Serp.text, win.hover ? 0.24 : 0.14)
            anchors.fill: parent
            Behavior on border.color {
                ColorAnimation {
                    duration: Serp.quick
                }
            }
        }
        Rectangle {
            visible: Serp.glassOn
            z: 5
            height: 1
            color: Qt.rgba(1, 1, 1, 0.28)
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                leftMargin: Math.max(12, Math.round(slab.radius * 0.8))
                rightMargin: Math.max(12, Math.round(slab.radius * 0.8))
                topMargin: 1
            }
        }
        Rectangle {
            z: 5
            height: 1
            color: Qt.rgba(0, 0, 0, 0.24)
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                leftMargin: Math.max(12, Math.round(slab.radius * 0.8))
                rightMargin: Math.max(12, Math.round(slab.radius * 0.8))
                bottomMargin: 1
            }
        }

        Row {
            id: row
            x: win.pad
            anchors.verticalCenter: parent.verticalCenter
            spacing: win.spacing
            property int hovered: -1

            Repeater {
                model: win.items
                Item {
                    id: cell
                    required property var modelData
                    required property int index
                    readonly property bool sep: modelData.id === "|"
                    readonly property var ws: sep ? [] : win.winsByApp[modelData.id] || []
                    readonly property var entry: sep ? null : DesktopEntries.byId(modelData.id) || DesktopEntries.heuristicLookup(modelData.id)
                    readonly property bool isHover: row.hovered === index
                    readonly property int dist: row.hovered < 0 ? 99 : Math.abs(row.hovered - index)
                    readonly property real grow: !Serp.cfg.dockMagnify ? 1 : isHover ? 1.2 : dist === 1 ? 1.06 : 1
                    width: sep ? 1 : win.size
                    height: win.size

                    // the line between pinned and running
                    Rectangle {
                        visible: cell.sep
                        anchors.centerIn: parent
                        width: 1
                        height: win.size / 2
                        color: Qt.alpha(Serp.surface2, 0.7)
                    }

                    Item {
                        id: tile
                        visible: !cell.sep
                        width: win.size
                        height: win.size
                        // neighbours step aside from the grown one with springy tactile lift
                        x: row.hovered < 0 || cell.isHover || !Serp.cfg.dockMagnify ? 0 : (cell.index < row.hovered ? -1 : 1) * Math.min(Serp.px(11), win.size * 0.14) / cell.dist
                        y: cell.isHover && Serp.cfg.dockMagnify ? -Serp.px(7) : 0
                        scale: cell.grow * (tma.pressed ? 0.93 : 1)
                        transformOrigin: Item.Bottom
                        Behavior on x {
                            NumberAnimation {
                                duration: Serp.normal
                                easing.type: Easing.OutCubic
                            }
                        }
                        Behavior on y {
                            NumberAnimation {
                                duration: 240
                                easing.type: Easing.OutBack
                                easing.overshoot: 1.35
                            }
                        }
                        Behavior on scale {
                            NumberAnimation {
                                duration: 240
                                easing.type: Easing.OutBack
                                easing.overshoot: 1.25
                            }
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: win.size * 0.28
                            // Focused app gets luminous accent tint + glass rim; idle tiles keep crisp frosted depth
                            color: dots.focused
                                ? Qt.tint(Serp.glassOn ? Serp.surface0 : Serp.base, Qt.alpha(Serp.accent, tma.containsMouse ? 0.26 : 0.18))
                                : (Serp.glassOn ? (tma.containsMouse ? Qt.lighter(Serp.surface0, 1.16) : Serp.surface0) : Qt.tint(Serp.base, Qt.alpha(Serp.text, tma.containsMouse ? 0.18 : 0.10)))
                            border.width: 1
                            border.color: dots.focused ? Qt.alpha(Serp.accent, 0.72) : Qt.alpha(Serp.text, tma.containsMouse ? 0.24 : 0.10)
                            Behavior on color {
                                ColorAnimation {
                                    duration: Serp.quick
                                }
                            }
                            Behavior on border.color {
                                ColorAnimation {
                                    duration: Serp.quick
                                }
                            }
                            Rectangle {
                                height: 1
                                color: Qt.rgba(1, 1, 1, dots.focused ? 0.34 : 0.18)
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    top: parent.top
                                    leftMargin: Math.round(parent.radius * 0.5)
                                    rightMargin: Math.round(parent.radius * 0.5)
                                    topMargin: 1
                                }
                            }
                        }
                        AppIcon {
                            anchors.fill: parent
                            anchors.margins: win.size * 0.14
                            appId: cell.modelData.id
                            size: width
                        }
                        // the place minimized windows of this app fly to (services/Minimize)
                        function report() {
                            const w = tile.QsWindow.window;
                            if (!w || !w.screen)
                                return;
                            const p = tile.mapToItem(null, tile.width / 2, tile.height / 2);
                            const at = [(w.screen.width - w.width) / 2 + p.x, w.screen.height - w.height + p.y, tile.width];
                            for (const v of cell.ws)
                                Minimize.dockSlots[win.screenName + "|@w" + v.id] = at;
                        }
                        Connections {
                            target: Minimize
                            function onSlotsWanted(output) {
                                if (output === win.screenName)
                                    tile.report();
                            }
                        }
                        Component.onCompleted: report()
                    }

                    // the windows: a pill when one is focused, else dots
                    Row {
                        id: dots
                        visible: !cell.sep && cell.ws.length > 0
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: win.size + Serp.px(1)
                        spacing: Serp.px(3)
                        readonly property bool focused: cell.ws.some(w => w.is_focused)
                        Serpent {
                            visible: dots.focused
                            width: Serp.px(30)
                            height: Serp.px(9)
                            girth: Serp.px(2)
                            amp: Serp.px(2)
                            wave: Serp.px(14)
                            tail: Serp.px(1)
                            head: width - Serp.px(1)
                            toneA: Serp.accent2
                            toneB: Serp.accent
                            toneC: Serp.accent3
                        }
                        Repeater {
                            model: dots.focused ? 0 : Math.min(3, cell.ws.length)
                            Rectangle {
                                required property int index
                                y: Serp.px(2)
                                width: Serp.px(5)
                                height: width
                                radius: width / 2
                                color: index === 0 ? Serp.subtext0 : Serp.surface2
                            }
                        }
                    }

                    MouseArea {
                        id: tma
                        enabled: !cell.sep
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: {
                            if (containsMouse)
                                row.hovered = cell.index;
                            else if (row.hovered === cell.index)
                                row.hovered = -1;
                        }
                        onClicked: m => {
                            if (m.button === Qt.MiddleButton)
                                win.launch(cell.modelData.id);
                            else if (m.button === Qt.RightButton) {
                                menu.app = cell.modelData.id;
                                menu.pinned = cell.modelData.pinned;
                                menu.anchorX = slab.x + row.x + cell.x + cell.width / 2;
                                menu.visible = true;
                            } else
                                win.activate(cell.modelData.id);
                        }
                    }
                    // the name over the hovered tile
                    Rectangle {
                        readonly property bool tipShown: cell.isHover && !cell.sep && !menu.visible
                        visible: opacity > 0
                        opacity: tipShown ? 1 : 0
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: -height - Serp.px(tipShown ? 14 : 8)
                        width: tipRow.implicitWidth + Serp.px(14)
                        height: Serp.px(22)
                        radius: Serp.radiusSmall
                        color: Serp.base
                        border.width: 1
                        border.color: Qt.tint(Serp.base, Qt.alpha(Serp.text, 0.12))  // opaque: blur noise showed through the clear line
                        Behavior on opacity {
                            NumberAnimation {
                                duration: Motion.calm ? 0 : 140
                                easing.type: Easing.OutCubic
                            }
                        }
                        Behavior on y {
                            NumberAnimation {
                                duration: Motion.calm ? 0 : 140
                                easing.type: Easing.OutCubic
                            }
                        }
                        Row {
                            id: tipRow
                            anchors.centerIn: parent
                            spacing: Serp.px(4)
                            SText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: cell.entry ? cell.entry.name : cell.modelData.id
                                size: Serp.px(11)
                            }
                            SText {
                                visible: cell.ws.length > 1
                                anchors.verticalCenter: parent.verticalCenter
                                text: "· " + cell.ws.length
                                size: Serp.px(10)
                                dim: true
                            }
                        }
                    }
                }
            }
        }
    }

    // while the menu is open, a click anywhere but the menu and the dock closes it: a see-through
    // window over the screen that takes the pointer everywhere else (the dock's own window takes it
    // only on the slab and the menu, so a click on the desktop never reached it)
    LazyLoader {
        active: menu.visible
        PanelWindow {
            screen: win.modelData
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "mephistoos-serpdock-catch"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            // the dock window stands at the bottom: its items' places on this screen
            readonly property real top: height - win.height
            mask: Region {
                item: catcher
                Region {
                    x: menu.x
                    y: top + menu.y
                    width: menu.width
                    height: menu.height
                    intersection: Intersection.Subtract
                }
                Region {
                    x: slab.x
                    y: top + slab.y
                    width: slab.width
                    height: slab.height
                    intersection: Intersection.Subtract
                }
            }
            MouseArea {
                id: catcher
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onPressed: menu.visible = false
            }
        }
    }

    // the right-click menu: the app's windows, a new window, pin / unpin, close all
    Rectangle {
        id: menu
        property string app: ""
        property bool pinned: false
        property real anchorX: 0
        visible: false
        readonly property var ws: win.winsByApp[app] || []
        width: Serp.px(230)
        height: menuCol.implicitHeight + Serp.px(12)
        x: Math.max(Serp.px(8), Math.min(win.width - width - Serp.px(8), anchorX - width / 2))
        y: slab.y - height - Serp.px(8)
        radius: Serp.radius
        color: Serp.base
        border.width: 1
        border.color: Qt.tint(Serp.base, Qt.alpha(Serp.text, 0.12))  // opaque: blur noise showed through the clear line
        // the pointer leaving the dock area closes it
        transform: Translate {
            id: menuRise
        }
        ParallelAnimation {
            id: menuOpenAnim
            NumberAnimation {
                target: menu
                property: "opacity"
                from: 0
                to: 1
                duration: Motion.calm ? 0 : 140
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: menuRise
                property: "y"
                from: Serp.px(6)
                to: 0
                duration: Motion.calm ? 0 : 140
                easing.type: Easing.OutCubic
            }
        }
        onVisibleChanged: if (visible) {
            closeTimer.stop();
            menuOpenAnim.restart();
        }
        Timer {
            id: closeTimer
            interval: 900
            onTriggered: menu.visible = false
        }
        HoverHandler {
            onHoveredChanged: hovered ? closeTimer.stop() : closeTimer.restart()
        }
        Column {
            id: menuCol
            x: Serp.px(6)
            y: Serp.px(6)
            width: parent.width - Serp.px(12)
            spacing: Serp.px(2)
            component Item_: SButton {
                id: mi
                property string icon
                property string label
                width: menuCol.width
                implicitHeight: Serp.px(30)
                // left-aligned inside the button's centred box: a row as wide as the item less its
                // margins, at 0 (the old −width/2 shift counted the centring twice and threw the
                // labels out to the left of the menu)
                Row {
                    width: mi.width - Serp.px(24)
                    spacing: Serp.px(8)
                    SIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: mi.icon
                        size: Serp.px(14)
                    }
                    SText {
                        anchors.verticalCenter: parent.verticalCenter
                        width: mi.width - Serp.px(24) - Serp.px(14) - Serp.px(8)
                        text: mi.label
                        size: Serp.px(12)
                    }
                }
            }
            Repeater {
                model: menu.ws
                Item_ {
                    required property var modelData
                    icon: Minimize.isMinimized(modelData) ? "minimize-2" : modelData.is_focused ? "circle-dot" : "app-window"
                    label: Niri.titleOf(modelData) || modelData.app_id
                    onClicked: {
                        menu.visible = false;
                        if (Minimize.isMinimized(modelData))
                            Minimize.restore(modelData.id, false, win.screenName);
                        else
                            Niri.focusWindow(modelData.id);
                    }
                }
            }
            Rectangle {
                visible: menu.ws.length > 0
                width: menuCol.width
                height: 1
                color: Serp.line
            }
            Item_ {
                icon: "plus"
                label: I18n.t("Новое окно", "New window")
                onClicked: {
                    menu.visible = false;
                    win.launch(menu.app);
                }
            }
            Item_ {
                icon: menu.pinned ? "x" : "star"
                label: menu.pinned ? I18n.t("Открепить", "Unpin") : I18n.t("Закрепить", "Pin")
                onClicked: {
                    menu.visible = false;
                    const list = win.pins.slice();
                    Serp.cfg.dockApps = menu.pinned ? list.filter(p => p !== menu.app) : list.concat([menu.app]);
                }
            }
            Item_ {
                visible: menu.ws.length > 0
                icon: "circle-x"
                label: menu.ws.length > 1 ? I18n.t("Закрыть все окна", "Close all windows") : I18n.t("Закрыть", "Close")
                onClicked: {
                    menu.visible = false;
                    for (const w of menu.ws)
                        Niri.closeWindow(w.id);
                }
            }
        }
    }

    RightClickGuard {}
}

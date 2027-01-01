pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.modules.desktop
import qs.modules.capture
import qs.modules.happiness
import qs.modules.y2k
import qs.widgets
import "../../services/DesktopPlacement.js" as Placement

// Two background-layer surfaces per screen:
//   mephistoos-wallpaper — the picture, the desktop widgets' faces, the release's name
//                       (ReleaseMark) and the demon's broken glass (ScreenCracks); niri keeps it
//                       in the backdrop (layer-rule place-within-backdrop): it
//                       does not slide with workspaces and shows once in the
//                       overview, but gets no input
//   mephistoos-desktop   — transparent, drawn inside every workspace: the widgets'
//                       input copies (invisible unless a button in them is used,
//                       see DesktopWidgetHost), the right-click menu and the
//                       sparkle trail
// and, under angel-niri while windows stand behind a layered wallpaper (services/SceneBehind),
// a bottom-layer one:
//   mephistoos-scene-behind — the scene's nearer layers once more over each such window (niri draws
//                       it under this layer), click-through
Variants {
    model: Shell.desktopHeld ? [] : Shell.screens

    Scope {
        id: scope
        required property var modelData
        readonly property bool happinessHere: Happiness.playing && Happiness.output === modelData.name
        readonly property bool roomInput: happinessHere && !Shell.stillScreen(modelData.name)
                                          && !Niri.overviewOpen && !DesktopWidgets.editMode
        property var wallpaperSelection: null
        onHappinessHereChanged: wallpaperSelection = happinessHere ? JSON.parse(Wallpapers.stateKey) : null
        function selectedWallpaper(selection, desk) {
            const name = modelData.name;
            return (selection[2] || {})[name + ":" + desk] || (selection[1] || {})[name] || selection[0];
        }
        Connections {
            target: Wallpapers
            function onStateKeyChanged() {
                if (!scope.happinessHere || !scope.wallpaperSelection)
                    return;
                const previous = scope.wallpaperSelection;
                const next = JSON.parse(Wallpapers.stateKey);
                const ws = Niri.activeWorkspace(scope.modelData.name);
                const desk = ws ? ws.idx : 1;
                scope.wallpaperSelection = next;
                if (scope.selectedWallpaper(previous, desk) !== scope.selectedWallpaper(next, desk))
                    Happiness.leave();
            }
        }

        PanelWindow {
            screen: scope.modelData
            color: LiveEngine.mode ? "transparent" : Theme.desk
            // decided when the window is made: an opaque one turns black instead of see-through later
            surfaceFormat.opaque: false
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            // two windows on one layer stand in the order they came: with a live wallpaper this one
            // is a layer over the engine's, whichever of them starts again
            WlrLayershell.layer: LiveEngine.mode ? WlrLayer.Bottom : WlrLayer.Background
            WlrLayershell.namespace: "mephistoos-wallpaper"
            // Wallpaper & widget faces never take pointer input; mephistoos-desktop on Bottom owns all clicks/drags.
            mask: Region {}

            Rectangle {
                anchors.fill: parent
                visible: LiveEngine.mode && opacity > 0
                opacity: wallpaper.visible ? wallpaper.cover : 1
                color: Theme.desk
            }
            WallpaperView {
                id: wallpaper
                anchors.fill: parent
                screenName: scope.modelData.name
                visible: !scope.happinessHere
            }

            Loader {
                id: happiness
                anchors.fill: parent
                active: scope.happinessHere
                sourceComponent: Room {
                    id: room
                    interactive: scope.roomInput
                    onLeaveRequested: Qt.callLater(() => Happiness.leave())
                    Connections {
                        target: Happiness
                        function onLeaving(keepRoom) { room.pause(keepRoom); }
                    }
                }
            }

            // The close-up dims the backdrop. Widgets, panels and apps keep their own layers.
            Rectangle {
                anchors.fill: parent
                visible: Happiness.directing && Happiness.output === scope.modelData.name
                color: "#110b1a"
                opacity: Math.max(0.76 * Happiness.zoom, Happiness.phase === "depart" && width > 0
                    ? Math.min(1, 0.76 + 0.45 * Happiness.swipeX / width) : 0)
            }

            // The reference's winged MephistoOS wordmark is a real pixel widget
            // over the wallpaper. No letters are embedded in the cathedral PNG.
            AngelLogo {
                visible: Theme.relic && !Theme.hell
                x: Theme.u * 12
                y: Theme.u * 9
                variant: "classic"
                fontSize: Theme.sizeTitle
                pixel: Theme.u
            }

            // Focus Mode 2.0: softly dim the wallpaper during active Pomodoro focus.
            Rectangle {
                anchors.fill: parent
                color: "#000000"
                opacity: Timers.focusActive ? 0.34 : 0
                visible: opacity > 0.005
                Behavior on opacity {
                    NumberAnimation {
                        duration: Motion.ms(400)
                        easing.type: Easing.InOutQuad
                    }
                }
            }

            // the desktop widgets as you see them: pinned like the wallpaper
            Item {
                id: faceArea
                anchors.fill: parent
                anchors.topMargin: Serp.on && Serp.cfg.barPosition === "top" ? Serp.barHeight + Serp.barGap + 8 : 0
                opacity: Timers.focusActive && Timers.focusHideWidgets ? 0 : 1
                Behavior on opacity {
                    NumberAnimation {
                        duration: Motion.ms(320)
                        easing.type: Easing.InOutQuad
                    }
                }
                anchors.bottomMargin: Serp.on && Serp.cfg.barPosition === "bottom" ? Serp.barHeight + Serp.barGap + 8 : 0
                anchors.leftMargin: Serp.on && Serp.cfg.barPosition === "left" ? Serp.barHeight + Serp.barGap + 8 : 0
                anchors.rightMargin: Serp.on && Serp.cfg.barPosition === "right" ? Serp.barHeight + Serp.barGap + 8 : 0
                // the music's wave out of the CRT passes through the widgets as through the scene
                // (shaders/scene_kick, the wall's own kick), and the meteor's blast; not while they
                // are moved about
                readonly property Item wall: scope.happinessHere ? null : wallpaper.sceneItem
                layer.enabled: !!wall && (wall.kick > 0 || wall.edge > 0 || wall.breathOn || (wall.shockAge >= 0 && wall.shockAge < 3)) && !DesktopWidgets.editMode
                layer.smooth: false
                layer.effect: SceneKickFx {
                    wall: faceArea.wall
                    widgets: true
                }
                // edit mode: the grid under the widgets, the dragged one's landing place over them
                DesktopGrid {
                    anchors.fill: parent
                    screenName: scope.modelData.name
                }
                // in a layered wallpaper the widgets stand between its layers (WidgetDepth):
                // their shadows on the layers behind them, the widgets, the nearer layers over them
                Repeater {
                    model: DesktopWidgets.uidsFor(scope.modelData.name)
                    Rectangle {
                        required property string modelData
                        readonly property Item face: DesktopWidgets.faces[modelData] || null
                        readonly property var depth: face ? face.depth : null
                        visible: !!depth && depth.shadowed
                        x: face ? face.x + depth.shift.x + depth.shadowOffset.x : 0
                        y: face ? face.y + depth.shift.y + depth.shadowOffset.y : 0
                        width: face ? face.width : 0
                        height: face ? face.height : 0
                        color: depth ? depth.shade : "transparent"
                        opacity: face ? face.opacity : 0
                    }
                }
                Repeater {
                    model: DesktopWidgets.uidsFor(scope.modelData.name)
                    DesktopWidgetHost {
                        required property string modelData
                        role: "face"
                        uid: modelData
                        screenName: scope.modelData.name
                        area: faceArea
                        backdrop: happiness.item || wallpaper
                        sceneWall: faceArea.wall
                    }
                }
                Repeater {
                    model: DesktopWidgets.uidsFor(scope.modelData.name)
                    // over the frame, its own hard shadow and the one it casts on the scene
                    SceneFront {
                        required property string modelData
                        readonly property Item face: DesktopWidgets.faces[modelData] || null
                        readonly property var depth: face ? face.depth : null
                        readonly property int pad: Theme.u * 4
                        readonly property point reach: depth ? Qt.point(Math.max(pad, depth.shadowOffset.x), Math.max(pad, depth.shadowOffset.y)) : Qt.point(0, 0)
                        wall: depth ? depth.wall : null
                        wave: !faceArea.layer.enabled
                        plane: depth && depth.covered ? depth.plane : Infinity
                        area: face ? Qt.rect(face.x + depth.shift.x - pad, face.y + depth.shift.y - pad, face.width + pad + reach.x, face.height + pad + reach.y) : Qt.rect(0, 0, 0, 0)
                    }
                }
                DesktopGrid {
                    anchors.fill: parent
                    screenName: scope.modelData.name
                    ghost: true
                }
            }

            // «MephistoOS 3 · Principality», small, in a corner no widget covers
            ReleaseMark {
                anchors.fill: parent
                obstacles: faceArea
                screenName: scope.modelData.name
                backdropRelease: scope.happinessHere ? Happiness.releaseMark : null
            }

            // her glass, where her fist landed: pinned like the wallpaper
            ScreenCracks {
                anchors.fill: parent
                screenName: scope.modelData.name
            }

            RightClickGuard {}
        }

        PanelWindow {
            id: win

            readonly property var modelData: scope.modelData
            screen: scope.modelData
            // the wallpaper window came to this layer: this one comes again, to stand over it
            visible: !remap.running
            Timer {
                id: remap
                interval: 40
            }
            Connections {
                target: LiveEngine
                function onModeChanged() {
                    if (LiveEngine.mode)
                        remap.restart();
                }
            }
            color: "transparent"
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.namespace: "mephistoos-desktop"
            WlrLayershell.keyboardFocus: scope.roomInput ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

            readonly property bool sparkles: Config.y2k.sparkles && Heaven.has("fx.sparkles") && (!(Config.y2k.sparkleScreens || []).length || Config.y2k.sparkleScreens.includes(modelData.name)) && StreamMode.effectsOn(modelData.name)
            // where the pointer is, over the widgets too (Pointer: the demon's glass
            // clears up as it comes near)
            HoverHandler {
                onPointChanged: if (hovered)
                    Pointer.report("desk", win.modelData.name, point.position.x, point.position.y)
                onHoveredChanged: if (!hovered)
                    Pointer.left("desk", win.modelData.name)
            }
            // the menu opens where the right button went down (ContextClick: B2); the middle
            // button opens the ring, aimed while it is held
            function closeDesktopPopups(finishEditing) {
                menu.close();
                PopupManager.barPressed();
                if (finishEditing)
                    DesktopWidgets.editMode = false;
            }
            DesktopSelection {
                id: marquee
                anchors.fill: parent
                hoverEnabled: win.sparkles
                selectionEnabled: !Niri.overviewOpen
                // any of MephistoOS's popups (the clock's calendar, a flyout, a menu) holds the pointer grab too
                menuOpen: menu.visible || menu.reopening || !!PopupManager.active
                accent: Theme.hell ? Theme.hellAccent : Theme.relic ? Theme.relicGold : Theme.accent
                fillColor: Theme.relic && !Theme.hell ? Qt.alpha(Theme.relicCrimson, 0.16) : Qt.alpha(accent, 0.13)
                borderColor: Qt.alpha(accent, 0.92)
                cornerRadius: 0
                badgeText: DesktopWidgets.editMode && DesktopWidgets.selectedUids.length > 0 ? I18n.t(DesktopWidgets.selectedUids.length + " выбрано", DesktopWidgets.selectedUids.length + " selected") : ""
                badgeBg: Theme.relic ? Theme.faceAlt : Qt.alpha(Theme.face, 0.9)
                badgeFg: Theme.relic ? Theme.relicGold : Theme.text
                stroke: Math.max(1, Math.round(Theme.u / 2))
                animate: !Motion.still && StreamMode.effectsOn(win.modelData.name)

                onPositionChanged: m => {
                    if (win.sparkles)
                        trail.spawn(m.x, m.y);
                    if (m.buttons & Qt.MiddleButton)
                        ring.aim(m.x, m.y);
                }
                onMiddlePressed: (x, y) => {
                    menu.close();
                    ring.openRing(x, y);
                }
                onMiddleReleased: (x, y) => ring.release(x, y)
                onMenu: (x, y) => menu.openAt(x, y)
                onDismissMenu: win.closeDesktopPopups(false)
                onOtherClicked: m => {
                    // the middle button's ring stays: it closes by itself
                    if (m.button === Qt.MiddleButton)
                        return;
                    win.closeDesktopPopups(!marquee.selectionEnabled);
                }

                function widgetBounds(uid) {
                    const item = DesktopWidgets.hosts[uid];
                    return item && item.visible && item.width > 0 && item.height > 0
                        ? item.mapToItem(marquee, 0, 0, item.width, item.height) : null;
                }

                onCleared: if (DesktopWidgets.editMode) DesktopWidgets.selectedUids = []
                onAreaChanged: area => {
                    if (DesktopWidgets.editMode) {
                        const selected = DesktopWidgets.uidsFor(win.modelData.name).filter(uid => {
                            const r = marquee.widgetBounds(uid);
                            return r && Placement.intersects(area, r, 0);
                        });
                        const previous = DesktopWidgets.selectedUids;
                        if (selected.length !== previous.length || selected.some((uid, i) => uid !== previous[i]))
                            DesktopWidgets.selectedUids = selected;
                    }
                }
            }

            // Interactive CRT monitor hotspots for Classic Adaptive Room (mephistoos-wallpaper has mask: Region{})
            MouseArea {
                readonly property Item rm: wallpaper.classicRoomItem
                visible: wallpaper.classicRoomOn && !scope.happinessHere && !DesktopWidgets.editMode && !Niri.overviewOpen && !!rm && rm.monitorOn
                x: visible ? rm.mainCrtRect.x : 0
                y: visible ? rm.mainCrtRect.y : 0
                width: visible ? rm.mainCrtRect.width : 0
                height: visible ? rm.mainCrtRect.height : 0
                acceptedButtons: Qt.LeftButton
                cursorShape: Qt.PointingHandCursor
                onClicked: if (rm) rm.handleMainClick()
            }
            MouseArea {
                readonly property Item rm: wallpaper.classicRoomItem
                visible: wallpaper.classicRoomOn && !scope.happinessHere && !DesktopWidgets.editMode && !Niri.overviewOpen && !!rm && rm.monitorOn
                x: visible ? rm.pvmCrtRect.x : 0
                y: visible ? rm.pvmCrtRect.y : 0
                width: visible ? rm.pvmCrtRect.width : 0
                height: visible ? rm.pvmCrtRect.height : 0
                acceptedButtons: Qt.LeftButton
                cursorShape: Qt.PointingHandCursor
                onClicked: if (rm) rm.handlePvmClick()
            }
            // Interactive Classic Room objects: Lamp, Cat, Desk Clock, Radio, Notebook, Curtains
            MouseArea {
                readonly property Item rm: wallpaper.classicRoomItem
                visible: wallpaper.classicRoomOn && !scope.happinessHere && !DesktopWidgets.editMode && !Niri.overviewOpen && !!rm && !!rm.hasRoomProps
                x: visible ? rm.lampRect.x : 0
                y: visible ? rm.lampRect.y : 0
                width: visible ? rm.lampRect.width : 0
                height: visible ? rm.lampRect.height : 0
                acceptedButtons: Qt.LeftButton
                cursorShape: Qt.PointingHandCursor
                onClicked: if (rm) rm.handleLampClick()
            }
            MouseArea {
                readonly property Item rm: wallpaper.classicRoomItem
                visible: wallpaper.classicRoomOn && !scope.happinessHere && !DesktopWidgets.editMode && !Niri.overviewOpen && !!rm && !!rm.hasRoomProps
                x: visible ? rm.clockRect.x : 0
                y: visible ? rm.clockRect.y : 0
                width: visible ? rm.clockRect.width : 0
                height: visible ? rm.clockRect.height : 0
                acceptedButtons: Qt.LeftButton
                cursorShape: Qt.PointingHandCursor
                onClicked: if (rm) rm.handleClockClick()
            }
            MouseArea {
                readonly property Item rm: wallpaper.classicRoomItem
                visible: wallpaper.classicRoomOn && !scope.happinessHere && !DesktopWidgets.editMode && !Niri.overviewOpen && !!rm && !!rm.hasRoomProps
                x: visible ? rm.radioRect.x : 0
                y: visible ? rm.radioRect.y : 0
                width: visible ? rm.radioRect.width : 0
                height: visible ? rm.radioRect.height : 0
                acceptedButtons: Qt.LeftButton
                cursorShape: Qt.PointingHandCursor
                onClicked: if (rm) rm.handleRadioClick()
            }
            MouseArea {
                readonly property Item rm: wallpaper.classicRoomItem
                visible: wallpaper.classicRoomOn && !scope.happinessHere && !DesktopWidgets.editMode && !Niri.overviewOpen && !!rm && !!rm.hasRoomProps
                x: visible ? rm.notebookRect.x : 0
                y: visible ? rm.notebookRect.y : 0
                width: visible ? rm.notebookRect.width : 0
                height: visible ? rm.notebookRect.height : 0
                acceptedButtons: Qt.LeftButton
                cursorShape: Qt.PointingHandCursor
                onClicked: if (rm) rm.handleNotebookClick()
            }
            MouseArea {
                readonly property Item rm: wallpaper.classicRoomItem
                visible: wallpaper.classicRoomOn && !scope.happinessHere && !DesktopWidgets.editMode && !Niri.overviewOpen && !!rm && !!rm.hasRoomProps
                x: visible ? rm.curtainLRect.x : 0
                y: visible ? rm.curtainLRect.y : 0
                width: visible ? rm.curtainLRect.width : 0
                height: visible ? rm.curtainLRect.height : 0
                acceptedButtons: Qt.LeftButton
                cursorShape: Qt.PointingHandCursor
                onClicked: if (rm) rm.handleCurtainsClick()
            }
            MouseArea {
                readonly property Item rm: wallpaper.classicRoomItem
                visible: wallpaper.classicRoomOn && !scope.happinessHere && !DesktopWidgets.editMode && !Niri.overviewOpen && !!rm && !!rm.hasRoomProps
                x: visible ? rm.curtainRRect.x : 0
                y: visible ? rm.curtainRRect.y : 0
                width: visible ? rm.curtainRRect.width : 0
                height: visible ? rm.curtainRRect.height : 0
                acceptedButtons: Qt.LeftButton
                cursorShape: Qt.PointingHandCursor
                onClicked: if (rm) rm.handleCurtainsClick()
            }

            // The room only takes left presses on interactive pixels. Widgets above it,
            // the desktop's other buttons and blank wallpaper keep their usual input.
            MouseArea {
                id: roomPointer
                anchors.fill: parent
                enabled: scope.roomInput && !!happiness.item
                focus: enabled
                hoverEnabled: enabled
                acceptedButtons: Qt.LeftButton
                cursorShape: enabled ? happiness.item.pointerCursor : Qt.ArrowCursor
                onPressed: m => {
                    m.accepted = happiness.item.pressPointer(m.x, m.y);
                    if (m.accepted) {
                        roomPointer.forceActiveFocus();
                        win.closeDesktopPopups(true);
                    }
                }
                onPositionChanged: m => {
                    if (win.sparkles)
                        trail.spawn(m.x, m.y);
                    happiness.item.movePointer(m.x, m.y, m.buttons & Qt.LeftButton);
                }
                onReleased: m => happiness.item.releasePointer(m.x, m.y)
                onCanceled: if (happiness.item) happiness.item.cancelPointer()
                onExited: if (happiness.item) happiness.item.pointerLeft()
                Keys.onPressed: event => {
                    if (!roomPointer.enabled || event.isAutoRepeat) return;
                    if (event.key === Qt.Key_Escape)
                        event.accepted = happiness.item.handleEscape();
                    else if (event.key === Qt.Key_R || event.text.toLowerCase() === "к")
                        event.accepted = happiness.item.rotateKey(true);
                }
                Keys.onReleased: event => {
                    if (roomPointer.enabled && !event.isAutoRepeat && (event.key === Qt.Key_R || event.text.toLowerCase() === "к"))
                        event.accepted = happiness.item.rotateKey(false);
                }
            }

            // Y2K glitter behind the pointer (Settings → Y2K), under the widgets
            SparkleTrail {
                id: trail
                anchors.fill: parent
                visible: win.sparkles
            }

            // the desktop widgets' input copies (built-in + plugins)
            Item {
                id: deskArea
                anchors.fill: parent
                anchors.topMargin: Serp.on && Serp.cfg.barPosition === "top" ? Serp.barHeight + Serp.barGap + 8 : 0
                anchors.bottomMargin: Serp.on && Serp.cfg.barPosition === "bottom" ? Serp.barHeight + Serp.barGap + 8 : 0
                anchors.leftMargin: Serp.on && Serp.cfg.barPosition === "left" ? Serp.barHeight + Serp.barGap + 8 : 0
                anchors.rightMargin: Serp.on && Serp.cfg.barPosition === "right" ? Serp.barHeight + Serp.barGap + 8 : 0
                // a switch the shell prepares waits for an input copy on show to be gone
                Connections {
                    target: deskArea.Window.window
                    enabled: DesktopWidgets.preparing
                    function onFrameSwapped() {
                        DesktopWidgets.framePresented(win.modelData.name);
                    }
                }
                Repeater {
                    model: DesktopWidgets.uidsFor(win.modelData.name)
                    DesktopWidgetHost {
                        required property string modelData
                        uid: modelData
                        screenName: win.modelData.name
                        area: deskArea
                        onInteractionStarted: menu.close()
                        onContextMenu: (x, y) => menu.openWidget(modelData, x, y)
                    }
                }
                Repeater {
                    model: DesktopWidgets.selectedUids
                    Rectangle {
                        required property string modelData
                        readonly property Item widgetHost: DesktopWidgets.hosts[modelData] || null
                        visible: !DesktopWidgets.steppedAside(win.modelData.name) && !!widgetHost && widgetHost.visible && widgetHost.screenName === win.modelData.name
                        x: widgetHost ? widgetHost.x : 0
                        y: widgetHost ? widgetHost.y : 0
                        width: widgetHost ? widgetHost.width : 0
                        height: widgetHost ? widgetHost.height : 0
                        color: "transparent"
                        border.color: marquee.accent
                        border.width: marquee.stroke
                    }
                }
            }

            DesktopCrops {
                anchors.fill: parent
                screenName: win.modelData.name
            }

            // «what's new» after an update to a big release, on the main screen
            ChangelogPaper {
                anchors.fill: parent
                screenName: win.modelData.name
            }

            Scope {
                id: menu
                readonly property var item: menuLoader.item
                readonly property bool visible: !!item && item.visible
                readonly property bool own: !!item && item.own
                readonly property var radial: ring
                function ensure() {
                    menuLoader.active = true;
                    return menuLoader.item;
                }
                function close() {
                    if (menuLoader.item)
                        menuLoader.item.close();
                    if (ringLoader.item && ringLoader.item.visible)
                        ringLoader.item.close();
                }
                function openWidget(uid, x, y) {
                    ensure().openWidget(uid, x, y);
                }
                function openWindow(w, x, y) {
                    ensure().openWindow(w, x, y);
                }
                function openGreen(w, x, y) {
                    ensure().openGreen(w, x, y);
                }
                function openAt(x, y) {
                    if (DeskMenu.overlay) {
                        if (visible)
                            close();
                        Achievements.note("deskmenu.open", DeskMenu.style);
                        ring.openAt(x, y);
                        return;
                    }
                    ensure().openAt(x, y);
                }
                Component.onCompleted: {
                    const m = Shell.desktopMenus;
                    m[win.modelData.name] = menu;
                    Shell.desktopMenus = m;
                }
                LazyLoader {
                    id: menuLoader
                    active: false
                    DesktopMenu {
                        parentWindow: win
                        radial: ring
                    }
                }
            }
            Loader {
                active: win.modelData === Shell.screens[0]
                sourceComponent: TitleIcons {}
            }
            // a right click on a window's title bar (angel-niri's stacking mode): its menu here
            Connections {
                target: Niri
                function onWindowMenuRequested(id, output, pos, green) {
                    const w = Niri.windows.find(x => x.id === id);
                    if (w && output === win.modelData.name) {
                        if (green)
                            menu.openGreen(w, pos[0], pos[1]);
                        else
                            menu.openWindow(w, pos[0], pos[1]);
                    }
                }
            }

            // the ring on the middle button, and the right-click menu's heaven's and hell's looks
            Scope {
                id: ring
                readonly property var item: ringLoader.item
                readonly property bool visible: !!item && item.visible
                function ensure() {
                    ringLoader.active = true;
                    return ringLoader.item;
                }
                function aim(x, y) {
                    if (ringLoader.item)
                        ringLoader.item.aim(x, y);
                }
                function openRing(x, y) {
                    ensure().openRing(x, y);
                }
                function release(x, y) {
                    if (ringLoader.item)
                        ringLoader.item.release(x, y);
                }
                function openAt(x, y) {
                    ensure().openAt(x, y);
                }
                function close() {
                    if (ringLoader.item)
                        ringLoader.item.close();
                }
                LazyLoader {
                    id: ringLoader
                    active: false
                    RadialMenu {
                        parentWindow: win
                    }
                }
            }

            // the surface is drawn inside every workspace, and its popups with it: an open menu
            // closes when the screen goes to another workspace (#99)
            readonly property int activeWsId: {
                const ws = Niri.activeWorkspace(modelData.name);
                return ws ? ws.id : -1;
            }
            onActiveWsIdChanged: {
                marquee.cancel();
                menu.close();
            }

            RightClickGuard {}
        }

        // edit mode's bar (the grid's cell, align all, done): over the windows, on the screen
        // edit mode was asked on only — lazy-loaded so idle desktops hold no extra PanelWindow
        LazyLoader {
            active: DesktopWidgets.editMode && DesktopWidgets.editScreen === scope.modelData.name
            PanelWindow {
                screen: scope.modelData
                visible: true
                anchors.top: true
                margins.top: Theme.u * 40
                exclusionMode: ExclusionMode.Ignore
                color: "transparent"
                implicitWidth: editBar.width + Theme.u * 3
                implicitHeight: editBar.height + Theme.u * 3
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.namespace: "mephistoos-editbar"
                EditBar {
                    id: editBar
                    screenName: scope.modelData.name
                }
                RightClickGuard {}
            }
        }

        // the windows behind the scene (services/SceneBehind): lazy-loaded so disabling
        // SceneBehind allocates zero fullscreen Wayland shm buffers per monitor
        Connections {
            target: faceArea
            Component.onCompleted: SceneBehind.setWall(scope.modelData.name, faceArea.wall)
            function onWallChanged() {
                SceneBehind.setWall(scope.modelData.name, faceArea.wall);
            }
        }

        LazyLoader {
            active: SceneBehind.on && !!faceArea.wall
            PanelWindow {
                id: front
                readonly property string name: scope.modelData.name
                readonly property Item wall: faceArea.wall
                // the windows' ids as JSON, kept as they are while only their places change
                property string idsJson: "[]"
                screen: scope.modelData
                visible: SceneBehind.on && !!wall && idsJson !== "[]"
                color: "transparent"
                exclusionMode: ExclusionMode.Ignore
                WlrLayershell.layer: WlrLayer.Bottom
                WlrLayershell.namespace: "mephistoos-scene-behind"
                Component.onCompleted: refresh()
                anchors {
                    top: true
                    bottom: true
                    left: true
                    right: true
                }
                mask: Region {}
                Connections {
                    target: Niri
                    function onWindowsChanged() {
                        front.refresh();
                    }
                    function onWorkspacesChanged() {
                        front.refresh();
                    }
                }
                Connections {
                    target: SceneBehind
                    function onAppsChanged() {
                        front.refresh();
                    }
                    function onOnChanged() {
                        front.refresh();
                    }
                }

                Repeater {
                    model: JSON.parse(front.idsJson)
                    SceneFront {
                        required property int modelData
                        readonly property var info: SceneBehind.windowsOn(front.name).find(x => x.id === modelData) || null
                        readonly property string depth: info ? info.depth : ""
                        // behind a thing: just under its z; a scene without that thing takes it by itself
                        readonly property var thing: front.wall && depth.startsWith("behind:") ? front.wall.layers.find(l => l.id === depth.slice(7)) || null : null
                        wall: info ? front.wall : null
                        area: info ? info.rect : Qt.rect(0, 0, 0, 0)
                        plane: !info || !front.wall ? Infinity : thing ? thing.z - 0.5 : front.wall.planeFor(info.rect, depth === "deep" ? 0.45 : 0.2)
                    }
                }
                RightClickGuard {}
                function refresh() {
                    const now = JSON.stringify(SceneBehind.windowsOn(name).map(x => x.id));
                    if (now !== idsJson)
                        idsJson = now;
                }
            }
        }
    }
}

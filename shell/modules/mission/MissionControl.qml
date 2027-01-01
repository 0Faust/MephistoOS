pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// Mission Control (services/Mission, Win+Tab / Mod+W):
// Interactive window & workspace manager with live double-buffered previews (zero flicker),
// type-to-filter search across all desks, All Windows view, mouse-wheel desk browsing,
// quick card actions (Float / Fullscreen / Scratchpad / Close), silent drag-n-drop,
// inline desk renaming, and workspace layout cycling.
Scope {
    LazyLoader {
        active: Mission.shown
        PanelWindow {
            id: win

            screen: Shell.screenByName(Mission.screenName) || Shell.focusedScreen
            readonly property string output: screen ? screen.name : ""
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            // takes input: full-screen Mission Control overlay (click on empty space closes)
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            WlrLayershell.namespace: "mephistoos-mission"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            readonly property int u: Theme.u
            readonly property var desks: Niri.workspacesOn(output).slice().sort((a, b) => a.idx - b.idx)
            readonly property var activeDesk: desks.find(d => d.is_active) || null
            property int viewDeskId: -1
            readonly property var desk: desks.find(d => d.id === viewDeskId) || activeDesk
            readonly property string deskKey: desks.map(d => d.id).join(",")
            property var deskIds: []
            onDeskKeyChanged: deskIds = deskKey ? deskKey.split(",").map(Number) : []
            onActiveDeskChanged: if (viewDeskId < 0 && activeDesk) viewDeskId = activeDesk.id

            // View & filter modes
            property bool allWindows: false
            property string searchQuery: ""
            property int renamingDeskId: -1
            readonly property bool mosaic: Theme.mosaic && !Theme.hell
            // what the compositor has (the adapter knows the same four), from the desk as it is
            readonly property var layoutModes: ["scrolling", "master", "dwindle", "stacking"]
            readonly property string layoutNow: {
                const m = activeDesk && activeDesk.layout ? String(activeDesk.layout) : "scrolling";
                return layoutModes.includes(m) ? m : "scrolling";
            }
            readonly property string layoutLabel: mosaic ? ({
                    "scrolling": I18n.t("лента", "scrolling"),
                    "master": I18n.t("мастер", "master"),
                    "dwindle": I18n.t("сетка", "dwindle"),
                    "stacking": I18n.t("стопка", "stacking")
                })[layoutNow] : layoutNow.charAt(0).toUpperCase() + layoutNow.slice(1)

            function windowsOf(d) {
                if (!d)
                    return [];
                const key = w => {
                    const l = Niri.layoutOf(w) || {};
                    const p = l.tile_pos_in_workspace_view;
                    const s = l.pos_in_scrolling_layout;
                    return p ? [p[0], p[1]] : s ? [s[0] * 10000, s[1]] : [0, 0];
                };
                return Niri.windows.filter(w => w.workspace_id === d.id && !Minimize.isMinimized(w) && !Minimize.isAppHidden(w)).sort((a, b) => {
                    const ka = key(a), kb = key(b);
                    return ka[0] - kb[0] || ka[1] - kb[1];
                });
            }

            function allDeskWindows() {
                const out = [];
                for (let i = 0; i < desks.length; i++) {
                    const list = windowsOf(desks[i]);
                    for (let j = 0; j < list.length; j++)
                        out.push(list[j]);
                }
                return out;
            }

            function filteredWindows() {
                const q = searchQuery.trim().toLowerCase();
                const base = (allWindows || q.length > 0) ? allDeskWindows() : windowsOf(desk);
                if (!q)
                    return base;
                return base.filter(w => {
                    const title = (hiddenFromStream(w) ? "" : (Niri.titleOf(w) || "")).toLowerCase();
                    const app = (appName(w) || "").toLowerCase();
                    const aid = (w && w.app_id ? w.app_id : "").toLowerCase();
                    return title.indexOf(q) !== -1 || app.indexOf(q) !== -1 || aid.indexOf(q) !== -1;
                });
            }

            readonly property string idsKey: filteredWindows().map(w => w.id).join(",")
            property var ids: []
            onIdsKeyChanged: {
                ids = idsKey ? idsKey.split(",").map(Number) : [];
                if (sel >= ids.length)
                    sel = ids.length > 0 ? ids.length - 1 : -1;
                else if (searchQuery.trim().length > 0 && ids.length > 0)
                    sel = 0;
            }

            function winById(id) {
                return Niri.windows.find(w => w.id === id) || null;
            }
            function deskOfWindow(w) {
                if (!w)
                    return null;
                return desks.find(d => d.id === w.workspace_id) || null;
            }
            function hiddenFromStream(w) {
                return Niri.previewPrivate(w);
            }
            function appName(w) {
                const e = w && w.app_id ? DesktopEntries.heuristicLookup(w.app_id) : null;
                return e ? e.name : (w && w.app_id ? w.app_id : "?");
            }
            function deskName(d) {
                if (!d)
                    return "";
                const names = Config.workspaces.names || {};
                const own = names[d.output + ":" + d.idx] || d.name || "";
                if (own)
                    return own;
                const list = windowsOf(d);
                if (list.length === 1 && list[0].is_fullscreen)
                    return appName(list[0]);
                return list.length ? I18n.t("Стол ", "Desk ") + d.idx : I18n.t("Новый стол", "New desk");
            }
            function saveDeskName(d, rawText) {
                if (!d)
                    return;
                const key = d.output + ":" + d.idx;
                const next = Object.assign({}, Config.workspaces.names || {});
                const cleaned = (rawText || "").trim();
                if (cleaned)
                    next[key] = cleaned;
                else
                    delete next[key];
                Config.workspaces.names = next;
                renamingDeskId = -1;
                keyRoot.forceActiveFocus();
            }
            function cycleViewedDesk(delta) {
                if (desks.length < 2)
                    return;
                const cur = desks.findIndex(d => d.id === (desk ? desk.id : -1));
                const nextIdx = (Math.max(0, cur) + delta + desks.length) % desks.length;
                allWindows = false;
                viewDeskId = desks[nextIdx].id;
            }
            function cycleLayout() {
                Niri.setWorkspaceLayout(layoutModes[(layoutModes.indexOf(layoutNow) + 1) % layoutModes.length]);
            }
            function sendToScratchpad(id) {
                if (!id)
                    return;
                Niri.focusWindow(id);
                Niri.toggleWindowScratchpad();
            }

            function grid(sizes, w, h, gap, maxK) {
                const top = maxK || 1;
                const n = sizes.length;
                if (!n || w <= 0 || h <= 0)
                    return [];
                let best = null;
                for (let c = 1; c <= n; c++) {
                    const r = Math.ceil(n / c);
                    const cw = (w - gap * (c - 1)) / c, ch = (h - gap * (r - 1)) / r;
                    if (cw <= 0 || ch <= 0)
                        continue;
                    let area = 0;
                    for (const s of sizes) {
                        const k = Math.min(cw / s[0], ch / s[1], top);
                        area += s[0] * s[1] * k * k;
                    }
                    if (!best || area > best.area)
                        best = { "c": c, "r": r, "cw": cw, "ch": ch, "area": area };
                }
                if (!best)
                    return [];
                const out = [];
                const y0 = (h - (best.r * best.ch + (best.r - 1) * gap)) / 2;
                for (let i = 0; i < n; i++) {
                    const row = Math.floor(i / best.c), col = i % best.c;
                    const inRow = Math.min(best.c, n - row * best.c);
                    const x0 = (w - (inRow * best.cw + (inRow - 1) * gap)) / 2;
                    const s = sizes[i];
                    const k = Math.min(best.cw / s[0], best.ch / s[1], top);
                    if (mosaic && maxK) {
                        const first = row * best.c;
                        const wide = sizes.slice(first, first + inRow).map(z => z[0] * Math.min(best.cw / z[0], best.ch / z[1], top));
                        const before = wide.slice(0, col).reduce((a, b) => a + b + gap, 0);
                        const all = wide.reduce((a, b) => a + b, 0) + gap * (inRow - 1);
                        out.push({
                            "x": Math.round((w - all) / 2 + before),
                            "y": Math.round(y0 + row * (best.ch + gap) + (best.ch - s[1] * k) / 2),
                            "w": Math.round(s[0] * k),
                            "h": Math.round(s[1] * k)
                        });
                        continue;
                    }
                    out.push({
                        "x": Math.round(x0 + col * (best.cw + gap) + (best.cw - s[0] * k) / 2),
                        "y": Math.round(y0 + row * (best.ch + gap) + (best.ch - s[1] * k) / 2),
                        "w": Math.round(s[0] * k),
                        "h": Math.round(s[1] * k)
                    });
                }
                return out;
            }
            function sizeOf(w) {
                const l = Niri.layoutOf(w);
                const s = l ? l.tile_size : null;
                return s && s[0] > 0 && s[1] > 0 ? s : [800, 600];
            }
            readonly property var cells: grid(ids.map(id => sizeOf(winById(id))), stage.width, stage.height - u * 16, u * 16, mosaic ? 0.62 : 0.45)

            Component.onCompleted: {
                if (activeDesk)
                    viewDeskId = activeDesk.id;
                opening.start();
            }

            property real progress: 0
            NumberAnimation {
                id: opening
                target: win
                property: "progress"
                to: 1
                duration: Motion.ms(200)
                easing.type: Easing.OutCubic
            }
            SequentialAnimation {
                id: closing
                NumberAnimation {
                    target: win
                    property: "progress"
                    to: 0
                    duration: Motion.ms(140)
                    easing.type: Easing.OutQuad
                }
                ScriptAction {
                    script: {
                        if (win.after)
                            win.after();
                        Mission.close();
                    }
                }
            }
            property string leaving: ""
            property int picked: -1
            property var after: null
            function leave(how, then) {
                if (closing.running)
                    return;
                leaving = how || "back";
                after = then || null;
                opening.stop();
                closing.start();
            }
            function focusAndLeave(id) {
                picked = id;
                leave("pick", () => Niri.focusWindow(id));
            }
            Connections {
                target: Mission
                function onLeaveAskedChanged() {
                    if (Mission.leaveAsked)
                        win.leave("back");
                }
            }

            // Keyboard controller: arrows, Enter, type-to-filter, 1-9 jump desks, Shift+1-9 move card,
            // F float, M fullscreen, S scratchpad, A all-windows, Del close, N new desk, F2 rename desk
            property int sel: -1
            Item {
                id: keyRoot
                anchors.fill: parent
                focus: true
                Keys.onPressed: e => {
                    if (win.renamingDeskId >= 0)
                        return;
                    const n = win.ids.length;
                    const shift = (e.modifiers & Qt.ShiftModifier) !== 0;
                    if (e.key === Qt.Key_Escape) {
                        if (win.searchQuery.length > 0)
                            win.searchQuery = "";
                        else
                            win.leave();
                    } else if (e.key === Qt.Key_Slash) {
                        searchInput.forceActiveFocus();
                    } else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && n > 0) {
                        const idx = win.sel >= 0 && win.sel < n ? win.sel : 0;
                        win.focusAndLeave(win.ids[idx]);
                    } else if (n && (e.key === Qt.Key_Right || e.key === Qt.Key_Down || e.key === Qt.Key_Tab)) {
                        win.sel = (win.sel + 1) % n;
                    } else if (n && (e.key === Qt.Key_Left || e.key === Qt.Key_Up || e.key === Qt.Key_Backtab)) {
                        win.sel = (win.sel - 1 + n) % n;
                    } else if ((e.key === Qt.Key_Delete || e.key === Qt.Key_Backspace) && win.sel >= 0 && win.sel < n) {
                        const cid = win.ids[win.sel];
                        Niri.closeWindow(cid);
                    } else if (e.key === Qt.Key_F && win.sel >= 0 && win.sel < n) {
                        Niri.toggleFloating(win.ids[win.sel]);
                    } else if (e.key === Qt.Key_M && win.sel >= 0 && win.sel < n) {
                        Niri.fullscreenWindow(win.ids[win.sel]);
                    } else if (e.key === Qt.Key_S && win.sel >= 0 && win.sel < n) {
                        win.sendToScratchpad(win.ids[win.sel]);
                    } else if (e.key === Qt.Key_A && !shift) {
                        win.allWindows = !win.allWindows;
                    } else if (e.key === Qt.Key_N && win.plus && !shift) {
                        win.leave("desk", () => win.openDesk());
                    } else if (e.key === Qt.Key_F2 && win.desk) {
                        win.renamingDeskId = win.desk.id;
                    } else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_9) {
                        const idx = e.key - Qt.Key_1;
                        if (idx < win.desks.length) {
                            if (shift && win.sel >= 0 && win.sel < n) {
                                Niri.moveWindowToWorkspaceSilent(win.ids[win.sel], win.desks[idx].idx);
                            } else {
                                const did = win.desks[idx].id;
                                win.leave("desk", () => Niri.focusWorkspace(did));
                            }
                        } else
                            return;
                    } else if (!shift && e.text && e.text.length === 1 && e.text.charCodeAt(0) >= 32 && !(e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
                        // Type-to-filter immediately on any printable key
                        win.searchQuery += e.text;
                        searchInput.forceActiveFocus();
                    } else {
                        return;
                    }
                    e.accepted = true;
                }
            }

            // Mosaic: the wallpaper alone behind the cards, so the windows are not seen twice
            Rectangle {
                anchors.fill: parent
                visible: win.mosaic
                opacity: win.progress
                color: Theme.desk
                Image {
                    readonly property string wall: win.mosaic ? Wallpapers.lockWall(win.output, win.activeDesk ? win.activeDesk.idx : 1) : ""
                    anchors.fill: parent
                    source: wall ? "file://" + Wallpapers.display(wall) : ""
                    sourceSize: Qt.size(win.width / 2, win.height / 2)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    opacity: Theme.dark ? 0.38 : 0.24
                }
            }
            // Atmospheric backdrop scrim
            Rectangle {
                visible: !win.mosaic
                anchors.fill: parent
                opacity: win.progress
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.alpha(Theme.desk, Mission.desktopUnder ? 0.42 : 0.86) }
                    GradientStop { position: 0.5; color: Qt.alpha(Theme.mosaic ? Theme.desk : "#09080c", Mission.desktopUnder ? 0.30 : 0.76) }
                    GradientStop { position: 1.0; color: Qt.alpha(Theme.desk, Mission.desktopUnder ? 0.48 : 0.88) }
                }
            }
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onClicked: {
                    if (win.renamingDeskId >= 0) {
                        win.renamingDeskId = -1;
                        keyRoot.forceActiveFocus();
                    } else {
                        win.leave();
                    }
                }
                onWheel: w => {
                    if (w.angleDelta.y > 0)
                        win.cycleViewedDesk(-1);
                    else if (w.angleDelta.y < 0)
                        win.cycleViewedDesk(1);
                }
            }

            // ---- Top Workspaces Dock ----
            readonly property real deskW: Math.round(Math.min(width * 0.12, u * 110))
            readonly property real deskH: Math.round(deskW * height / Math.max(1, width))
            property int dropDesk: -1
            readonly property bool plus: WindowConfig.newDeskShown(output)
            function openDesk(windowId) {
                Niri.openSpareDesk(output, windowId);
            }
            readonly property var zero: Niri.zeroDesk(output)
            function deskAt(x, y) {
                if (zeroTile.visible) {
                    const p = zeroTile.mapFromItem(win.contentItem, x, y);
                    if (p.x >= 0 && p.y >= 0 && p.x < zeroTile.width && p.y < zeroTile.height)
                        return win.zero.id;
                }
                if (plusTile.visible) {
                    const p = plusTile.mapFromItem(win.contentItem, x, y);
                    if (p.x >= 0 && p.y >= 0 && p.x < plusTile.width && p.y < plusTile.height)
                        return -2;
                }
                for (let i = 0; i < deskRep.count; i++) {
                    const t = deskRep.itemAt(i);
                    const p = t.mapFromItem(win.contentItem, x, y);
                    if (p.x >= 0 && p.y >= 0 && p.x < t.width && p.y < t.height)
                        return t.modelData.id;
                }
                return -1;
            }

            Rectangle {
                id: deskDockBg
                anchors.horizontalCenter: parent.horizontalCenter
                y: deskStrip.y - win.u * (win.mosaic ? 7 : 4)
                width: Math.min(win.width - win.u * 16, Math.max(deskStrip.width, toolbarRow.implicitWidth) + win.u * 14)
                height: deskStrip.height + toolbarRow.height + win.u * (win.mosaic ? 21 : 13)
                radius: Theme.smooth ? 16 : 0
                color: win.mosaic ? Qt.alpha(Theme.panel, 0.9) : Theme.smooth ? Qt.alpha(Theme.face, 0.80) : Qt.alpha(Theme.face, 0.92)
                border.width: Theme.smooth ? 1 : 2
                border.color: Theme.smooth ? Qt.alpha(Theme.text, 0.16) : Theme.edge
                opacity: win.progress
                Rectangle {
                    visible: !win.mosaic
                    height: 1
                    color: Theme.accent
                    opacity: Theme.smooth ? 0.35 : 0.48
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        margins: Theme.smooth ? 12 : 2
                    }
                }
            }
            Flickable {
                id: deskStrip
                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.round(win.u * (win.mosaic ? 15 : 10) - (1 - win.progress) * (height + win.u * 24))
                width: Math.min(win.width - win.u * 30, deskRow.width)
                height: deskRow.height
                contentWidth: deskRow.width
                contentHeight: height
                interactive: deskRow.width > width
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.HorizontalFlick
            }
            Row {
                id: deskRow
                parent: deskStrip.contentItem
                spacing: win.u * 6
                Item {
                    id: zeroTile
                    visible: !!win.zero
                    width: win.deskW
                    height: win.deskH + win.u * 10
                    readonly property bool hot: !!win.zero && win.dropDesk === win.zero.id || zeroArea.containsMouse
                    PxBox {
                        id: zeroBox
                        width: win.deskW
                        height: win.deskH
                        color: Theme.mephisto ? "transparent" : (zeroTile.hot ? Theme.accent : Theme.face)
                        edgeColor: win.zero && win.zero.is_active ? Theme.accent : Theme.edge
                        outline: !Theme.mephisto
                        flat: Theme.zine
                        BorderImage {
                            visible: Theme.mephisto
                            anchors.fill: parent
                            source: visible ? Qt.resolvedUrl("../../assets/mephisto/" + (zeroTile.hot || (win.zero && win.zero.is_active) ? "btn_active.png" : "btn_idle.png")) : ""
                            border { left: 6; top: 6; right: 6; bottom: 6 }
                            horizontalTileMode: BorderImage.Stretch
                            verticalTileMode: BorderImage.Stretch
                            smooth: false
                        }
                        PxIcon {
                            anchors.centerIn: parent
                            name: "plus"
                            pixel: win.u * 2
                            ink: zeroTile.hot ? "#ffffff" : Theme.textDim
                        }
                    }
                    PxText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: win.deskH + win.u * 2
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: I18n.t("Чистый стол", "Clean desk")
                        color: Theme.text
                        font.bold: !!win.zero && win.zero.is_active
                    }
                    MouseArea {
                        id: zeroArea
                        anchors.fill: zeroBox
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const id = win.zero.id;
                            win.leave("desk", () => Niri.focusWorkspace(id));
                        }
                    }
                }
                Repeater {
                    id: deskRep
                    model: win.deskIds
                    Item {
                        id: deskTile
                        required property int index
                        readonly property var modelData: win.desks[index] || ({ "id": -1, "idx": 0, "output": "", "is_active": false })
                        readonly property bool current: modelData.is_active
                        readonly property bool viewed: !win.allWindows && win.desk && win.desk.id === modelData.id
                        readonly property var list: win.windowsOf(modelData)
                        width: win.deskW
                        height: win.deskH + win.u * 10
                        PxBox {
                            id: deskBox
                            width: win.deskW
                            height: win.deskH
                            color: Theme.mephisto ? "transparent" : (win.dropDesk === deskTile.modelData.id ? Theme.accent : Theme.face)
                            edgeColor: deskTile.viewed ? Theme.accent : (deskTile.current ? Theme.accent2 : Theme.edge)
                            outline: !Theme.mephisto
                            flat: Theme.zine
                            BorderImage {
                                visible: Theme.mephisto
                                anchors.fill: parent
                                source: visible ? Qt.resolvedUrl("../../assets/mephisto/" + (win.dropDesk === deskTile.modelData.id || deskTile.viewed ? "btn_active.png" : "btn_idle.png")) : ""
                                border { left: 6; top: 6; right: 6; bottom: 6 }
                                horizontalTileMode: BorderImage.Stretch
                                verticalTileMode: BorderImage.Stretch
                                smooth: false
                            }
                            readonly property var minis: win.grid(deskTile.list.map(w => win.sizeOf(w)), width - win.u * 6, height - win.u * 6, win.u * 2)
                            Repeater {
                                model: deskTile.list.length
                                Item {
                                    id: mini
                                    required property int index
                                    readonly property var w: deskTile.list[index] || null
                                    readonly property var cell: deskBox.minis[index] || { "x": 0, "y": 0, "w": 1, "h": 1 }
                                    x: win.u * 3 + cell.x
                                    y: win.u * 3 + cell.y
                                    width: cell.w
                                    height: cell.h
                                    WindowPreview {
                                        id: miniShot
                                        anchors.fill: parent
                                        windowInfo: mini.w
                                        refreshMs: 3500
                                    }
                                    AppIcon {
                                        visible: miniShot.status !== Image.Ready
                                        anchors.centerIn: parent
                                        appId: mini.w ? mini.w.app_id || "" : ""
                                        size: Math.max(win.u * 4, Math.min(parent.width, parent.height) * 0.6)
                                    }
                                }
                            }
                            PxIcon {
                                visible: deskTile.list.length === 0
                                anchors.centerIn: parent
                                name: "plus"
                                pixel: win.u * 2
                                ink: Theme.textDim
                            }
                            Rectangle {
                                visible: deskTile.index < 9
                                x: win.u * 2
                                y: win.u * 2
                                width: Math.max(win.u * 8, deskIdxTxt.implicitWidth + win.u * 4)
                                height: win.u * 8
                                radius: Theme.smooth ? 4 : 0
                                color: deskTile.viewed ? Theme.accent : Qt.alpha(Theme.desk, 0.85)
                                border.width: win.mosaic ? 0 : 1
                                border.color: deskTile.viewed ? Theme.accent : Theme.edge
                                PxText {
                                    id: deskIdxTxt
                                    anchors.centerIn: parent
                                    kind: "tiny"
                                    font.bold: true
                                    text: String(deskTile.index + 1)
                                    color: deskTile.viewed ? Theme.desk : Theme.text
                                }
                            }
                            Rectangle {
                                visible: deskTile.list.length > 0 && !win.mosaic
                                width: Math.max(win.u * 8, deskCntTxt.implicitWidth + win.u * 4)
                                height: win.u * 7
                                radius: Theme.smooth ? 4 : 0
                                color: Qt.alpha(Theme.desk, 0.84)
                                border.width: 1
                                border.color: Theme.edge
                                anchors {
                                    right: parent.right
                                    bottom: parent.bottom
                                    margins: win.u * 2
                                }
                                PxText {
                                    id: deskCntTxt
                                    anchors.centerIn: parent
                                    kind: "tiny"
                                    text: String(deskTile.list.length)
                                    color: Theme.textDim
                                }
                            }
                        }
                        // Desk title or inline rename editor (double-click to rename)
                        PxText {
                            visible: win.renamingDeskId !== deskTile.modelData.id
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: win.deskH + win.u * 2
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: win.deskName(deskTile.modelData)
                            color: deskTile.viewed ? Theme.accent : Theme.text
                            font.bold: deskTile.viewed || deskTile.current
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.IBeamCursor
                                onDoubleClicked: win.renamingDeskId = deskTile.modelData.id
                            }
                        }
                        Rectangle {
                            visible: win.renamingDeskId === deskTile.modelData.id
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: win.deskH + win.u
                            width: parent.width
                            height: win.u * 9
                            radius: Theme.smooth ? 4 : 0
                            color: Theme.sunken
                            border.width: 1
                            border.color: Theme.accent
                            TextInput {
                                id: renameInput
                                verticalAlignment: TextInput.AlignVCenter
                                horizontalAlignment: TextInput.AlignHCenter
                                color: Theme.text
                                selectionColor: Theme.accent
                                font.family: Theme.fontBody
                                font.pixelSize: Theme.fontPx(11, Theme.fontBody)
                                text: visible ? win.deskName(deskTile.modelData) : ""
                                onVisibleChanged: {
                                    if (visible) {
                                        selectAll();
                                        forceActiveFocus();
                                    }
                                }
                                onAccepted: win.saveDeskName(deskTile.modelData, text)
                                Keys.onEscapePressed: {
                                    win.renamingDeskId = -1;
                                    keyRoot.forceActiveFocus();
                                }
                                anchors {
                                    fill: parent
                                    leftMargin: win.u * 2
                                    rightMargin: win.u * 2
                                }
                            }
                        }
                        DeskHit {
                            anchors.fill: deskBox
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                            Accessible.name: win.deskName(deskTile.modelData)
                            onClicked: m => {
                                const id = deskTile.modelData.id;
                                if (m && m.button === Qt.MiddleButton) {
                                    win.allWindows = false;
                                    win.viewDeskId = id;
                                } else {
                                    win.leave("desk", () => Niri.focusWorkspace(id));
                                }
                            }
                        }
                    }
                }
                Item {
                    id: plusTile
                    visible: win.plus
                    width: win.deskW
                    height: win.deskH + win.u * 10
                    PxBox {
                        id: plusBox
                        width: win.deskW
                        height: win.deskH
                        color: win.dropDesk === -2 || plusArea.containsMouse ? Theme.accent : Theme.face
                        edgeColor: Theme.edge
                        flat: Theme.zine
                        PxIcon {
                            anchors.centerIn: parent
                            name: "plus"
                            pixel: win.u * 2
                            ink: win.dropDesk === -2 || plusArea.containsMouse ? "#ffffff" : Theme.textDim
                        }
                    }
                    PxText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: win.deskH + win.u * 2
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: I18n.t("Новый стол", "New desk")
                        color: Theme.text
                    }
                    DeskHit {
                        id: plusArea
                        Accessible.name: I18n.t("Новый стол", "New desk")
                        anchors.fill: plusBox
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.leave("desk", () => win.openDesk())
                    }
                }
            }

            // ---- Integrated Power Toolbar (Search + All Windows + Layout Switcher) ----
            Row {
                id: toolbarRow
                anchors.horizontalCenter: parent.horizontalCenter
                y: deskStrip.y + deskStrip.height + win.u * (win.mosaic ? 7 : 3)
                height: win.u * (win.mosaic ? 17 : 13)
                spacing: win.u * 4
                opacity: win.progress

                // Live Type-to-Filter Search Box
                Rectangle {
                    width: win.mosaic ? win.u * 130 : Math.min(win.u * 120, win.width * 0.28)
                    height: parent.height
                    radius: Theme.smooth ? 8 : 0
                    color: win.mosaic ? Theme.faceAlt : Theme.sunken
                    border.width: win.mosaic && !searchInput.activeFocus && !win.searchQuery ? 0 : 1
                    border.color: searchInput.activeFocus || win.searchQuery.length > 0 ? Theme.accent : Theme.edge
                    Row {
                        spacing: win.u * 2
                        anchors {
                            fill: parent
                            leftMargin: win.u * (win.mosaic ? 5 : 3)
                            rightMargin: win.u * 3
                        }
                        MosaicIcon {
                            visible: win.mosaic
                            anchors.verticalCenter: parent.verticalCenter
                            name: "search"
                            size: win.u * 8
                            ink: win.searchQuery.length > 0 ? Theme.accent : Theme.textDim
                        }
                        PxText {
                            visible: !win.mosaic
                            anchors.verticalCenter: parent.verticalCenter
                            kind: "tiny"
                            text: "⌕"
                            color: win.searchQuery.length > 0 ? Theme.accent : Theme.textDim
                        }
                        TextInput {
                            id: searchInput
                            width: parent.width - win.u * 14
                            height: parent.height
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.text
                            selectionColor: Theme.accent
                            font.family: Theme.fontBody
                            font.pixelSize: Theme.fontPx(12, Theme.fontBody)
                            text: win.searchQuery
                            onTextChanged: if (text !== win.searchQuery) win.searchQuery = text
                            PxText {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !searchInput.text
                                leftPadding: win.mosaic ? win.u : 0
                                kind: win.mosaic ? "body" : "tiny"
                                color: Theme.textDim
                                text: win.mosaic ? I18n.t("Найти окно", "Find a window") : I18n.t("Поиск окон по всем столам (/ или печатай)...", "Filter windows across all desks (/ or type)...")
                            }
                            Keys.onPressed: e => {
                                const n = win.ids.length;
                                if (e.key === Qt.Key_Escape) {
                                    if (win.searchQuery.length > 0) {
                                        win.searchQuery = "";
                                        keyRoot.forceActiveFocus();
                                    } else {
                                        win.leave();
                                    }
                                    e.accepted = true;
                                } else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && n > 0) {
                                    const idx = win.sel >= 0 && win.sel < n ? win.sel : 0;
                                    win.focusAndLeave(win.ids[idx]);
                                    e.accepted = true;
                                } else if (e.key === Qt.Key_Down || e.key === Qt.Key_Tab) {
                                    if (n > 0) win.sel = (win.sel + 1) % n;
                                    e.accepted = true;
                                } else if (e.key === Qt.Key_Up || e.key === Qt.Key_Backtab) {
                                    if (n > 0) win.sel = (win.sel - 1 + n) % n;
                                    e.accepted = true;
                                }
                            }
                        }
                        PxText {
                            visible: win.searchQuery.length > 0
                            anchors.verticalCenter: parent.verticalCenter
                            kind: "tiny"
                            text: "×"
                            color: Theme.textDim
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -win.u * 2
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    win.searchQuery = "";
                                    keyRoot.forceActiveFocus();
                                }
                            }
                        }
                    }
                }

                // All Windows toggle pill
                Rectangle {
                    width: allBtnTxt.implicitWidth + win.u * (win.mosaic ? 14 : 8)
                    height: parent.height
                    radius: Theme.smooth ? 8 : 0
                    color: win.allWindows ? Theme.accent : (win.mosaic ? (allBtnHit.containsMouse ? Theme.mix(Theme.faceAlt, Theme.text, 0.1) : Theme.faceAlt) : allBtnHit.containsMouse ? Theme.faceAlt : Theme.sunken)
                    border.width: win.mosaic ? 0 : 1
                    border.color: win.allWindows ? Theme.accent : Theme.edge
                    PxText {
                        id: allBtnTxt
                        anchors.centerIn: parent
                        kind: win.mosaic ? "body" : "tiny"
                        font.bold: win.allWindows && !win.mosaic
                        color: win.allWindows ? (win.mosaic ? Theme.selectText : Theme.desk) : Theme.text
                        text: I18n.t("Все окна", "All windows") + " (" + win.allDeskWindows().length + ")"
                    }
                    MouseArea {
                        id: allBtnHit
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.allWindows = !win.allWindows
                    }
                }

                // Workspace Layout switcher pill
                Rectangle {
                    width: layoutBtnTxt.implicitWidth + win.u * (win.mosaic ? 14 : 8)
                    height: parent.height
                    radius: Theme.smooth ? 8 : 0
                    color: win.mosaic ? (layoutBtnHit.containsMouse ? Theme.mix(Theme.faceAlt, Theme.text, 0.1) : Theme.faceAlt) : layoutBtnHit.containsMouse ? Theme.faceAlt : Theme.sunken
                    border.width: win.mosaic ? 0 : 1
                    border.color: layoutBtnHit.containsMouse ? Theme.accent : Theme.edge
                    PxText {
                        id: layoutBtnTxt
                        anchors.centerIn: parent
                        kind: win.mosaic ? "body" : "tiny"
                        color: Theme.text
                        text: I18n.t("Раскладка: ", "Layout: ") + win.layoutLabel
                    }
                    MouseArea {
                        id: layoutBtnHit
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.cycleLayout()
                    }
                }
            }

            component DeskHit: MouseArea {
                id: hit
                Accessible.role: Accessible.Button
                Accessible.onPressAction: clicked(null)
                Keys.onEscapePressed: win.leave()
                Keys.onPressed: e => {
                    if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) {
                        hit.clicked(null);
                        e.accepted = true;
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 2
                    visible: hit.activeFocus
                    color: "transparent"
                    border.color: Theme.accent
                }
            }

            // ---- Window Cards Stage ----
            Item {
                id: stage
                x: win.u * 16
                y: deskDockBg.y + deskDockBg.height + win.u * 10
                width: win.width - win.u * 32
                height: win.height - y - win.u * 20

                Repeater {
                    model: win.ids
                    Item {
                        id: card
                        required property int modelData
                        required property int index
                        readonly property var w: win.winById(modelData)
                        readonly property var wDesk: win.deskOfWindow(w)
                        readonly property bool hidden: win.hiddenFromStream(w)
                        readonly property var cell: win.cells[index] || { "x": 0, "y": 0, "w": 1, "h": 1 }
                        property var from: null
                        Component.onCompleted: {
                            const l = Niri.layoutOf(w);
                            const p = l && l.tile_pos_in_workspace_view;
                            const s = win.sizeOf(w);
                            from = p ? {
                                "x": p[0] - stage.x,
                                "y": p[1] - stage.y,
                                "w": s[0],
                                "h": s[1]
                            } : {
                                "x": cell.x + cell.w * 0.1,
                                "y": cell.y + cell.h * 0.1,
                                "w": cell.w * 0.8,
                                "h": cell.h * 0.8
                            };
                        }
                        readonly property bool fades: win.leaving === "desk" || win.leaving === "pick" && win.picked !== modelData
                        readonly property real t: fades ? 1 : win.progress
                        readonly property var f: from || cell
                        property real dx: 0
                        property real dy: 0
                        property bool dragging: false
                        x: Math.round(f.x + (cell.x - f.x) * t + dx)
                        y: Math.round(f.y + (cell.y - f.y) * t + dy)
                        width: Math.round(f.w + (cell.w - f.w) * t)
                        height: Math.round(f.h + (cell.h - f.h) * t)
                        z: dragging ? 10 : (lit ? 4 : 0)
                        opacity: fades ? win.progress : from ? 1 : t
                        property point grab
                        transform: Scale {
                            origin.x: card.grab.x
                            origin.y: card.grab.y
                            xScale: card.dragScale
                            yScale: card.dragScale
                        }
                        property real dragScale: dragging ? Math.min(1, win.deskW * 1.2 / Math.max(1, width)) : 1
                        Behavior on dragScale {
                            NumberAnimation {
                                duration: Motion.ms(110)
                                easing.type: Easing.OutCubic
                            }
                        }

                        readonly property bool lit: pick.containsMouse || actHover.hovered || win.sel === index || dragging
                        HoverHandler { id: actHover }

                        BorderImage {
                            visible: Theme.mephisto
                            anchors.fill: parent
                            anchors.margins: -win.u * 2
                            source: visible ? Qt.resolvedUrl("../../assets/mephisto/" + (card.lit ? "btn_active.png" : "btn_idle.png")) : ""
                            border { left: 6; top: 6; right: 6; bottom: 6 }
                            horizontalTileMode: BorderImage.Stretch
                            verticalTileMode: BorderImage.Stretch
                            smooth: false
                        }
                        Rectangle {
                            visible: !Theme.mephisto
                            anchors.fill: parent
                            anchors.margins: -win.u * 2
                            radius: Theme.smooth ? 12 : 0
                            color: card.lit ? Qt.alpha(Theme.accent, 0.22) : Qt.alpha(Theme.face, 0.72)
                            border.width: card.lit ? 2 : 1
                            border.color: card.lit ? Theme.accent : Theme.edge
                        }
                        WindowPreview {
                            id: shot
                            anchors.fill: parent
                            windowInfo: card.w
                            refreshMs: win.mosaic ? 3000 : 1800
                            detail: win.mosaic ? Math.min(1, Math.max(0.25, Math.ceil(card.cell.w / win.sizeOf(card.w)[0] * 20) / 20)) : 0.25
                        }
                        Rectangle {
                            anchors.fill: parent
                            visible: shot.status !== Image.Ready
                            color: Theme.face
                            AppIcon {
                                anchors.centerIn: parent
                                appId: card.w ? card.w.app_id || "" : ""
                                size: Math.max(win.u * 8, Math.min(parent.width, parent.height) * 0.3)
                            }
                        }
                        // Desk badge top-left when viewing All Windows or searching
                        Rectangle {
                            visible: (win.allWindows || win.searchQuery.length > 0) && !!card.wDesk && win.progress > 0.5
                            x: win.u * 3
                            y: win.u * 3
                            width: cardDeskTxt.implicitWidth + win.u * 5
                            height: win.u * 8
                            radius: Theme.smooth ? 5 : 0
                            color: Qt.alpha(Theme.desk, 0.88)
                            border.width: 1
                            border.color: Theme.accent
                            PxText {
                                id: cardDeskTxt
                                anchors.centerIn: parent
                                kind: "tiny"
                                color: Theme.accent
                                text: card.wDesk ? win.deskName(card.wDesk) : ""
                            }
                        }
                        // Themed pill label under each window card
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: parent.height + win.u * 4
                            width: Math.min(Math.max(win.u * 44, card.width), titleRow.implicitWidth + win.u * 10)
                            height: Math.max(win.u * (win.mosaic ? 16 : 11), titleRow.implicitHeight + win.u * 4)
                            radius: Theme.smooth ? 8 : 0
                            color: card.lit ? Qt.alpha(Theme.faceAlt, 0.96) : Qt.alpha(Theme.face, 0.88)
                            border.width: win.mosaic ? 0 : 1
                            border.color: card.lit ? Theme.accent : Theme.edge
                            opacity: win.progress
                            Row {
                                id: titleRow
                                anchors.centerIn: parent
                                spacing: win.u * (win.mosaic ? 4 : 2)
                                AppIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    appId: card.w ? card.w.app_id || "" : ""
                                    size: win.u * (win.mosaic ? 10 : 7)
                                }
                                PxText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.min(implicitWidth, Math.max(win.u * 30, card.width - win.u * 16))
                                    elide: Text.ElideRight
                                    color: card.lit && !win.mosaic ? Theme.accent : Theme.text
                                    font.bold: card.lit && !win.mosaic
                                    text: card.hidden ? win.appName(card.w) : Niri.titleOf(card.w) || win.appName(card.w)
                                }
                            }
                        }
                        MouseArea {
                            id: pick
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                            cursorShape: card.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                            property point press
                            onPressed: m => {
                                press = mapToItem(win.contentItem, m.x, m.y);
                                card.grab = Qt.point(m.x, m.y);
                            }
                            onPositionChanged: m => {
                                if (!pressed)
                                    return;
                                const p = mapToItem(win.contentItem, m.x, m.y);
                                if (!card.dragging && Math.abs(p.x - press.x) + Math.abs(p.y - press.y) > win.u * 4)
                                    card.dragging = true;
                                if (card.dragging) {
                                    card.dx += p.x - press.x;
                                    card.dy += p.y - press.y;
                                    press = p;
                                    win.dropDesk = win.deskAt(p.x, p.y);
                                }
                            }
                            onReleased: m => {
                                if (card.dragging) {
                                    const to = win.dropDesk;
                                    card.dragging = false;
                                    card.dx = 0;
                                    card.dy = 0;
                                    win.dropDesk = -1;
                                    if (to === -2 && card.w)
                                        win.openDesk(card.modelData);
                                    else if (to >= 0 && card.w && to !== card.w.workspace_id) {
                                        const destination = Niri.workspaceById(to);
                                        if (destination)
                                            // Silent move: stay in Win+Tab so you can organize multiple windows!
                                            Niri.moveWindowToWorkspaceSilent(card.modelData, destination.idx);
                                    }
                                    return;
                                }
                                if (m.button === Qt.MiddleButton)
                                    Niri.closeWindow(card.modelData);
                                else
                                    win.focusAndLeave(card.modelData);
                            }
                        }

                        // Quick Action Bar (top-right on hover/select): Float | Fullscreen | Scratchpad | Close
                        Row {
                            visible: card.lit && !card.dragging && win.progress > 0.6
                            z: 6
                            spacing: win.u * 2
                            anchors {
                                top: parent.top
                                right: parent.right
                                margins: win.u * 3
                            }
                            Repeater {
                                model: 4
                                Rectangle {
                                    id: actBtn
                                    required property int index
                                    readonly property string act: index === 0 ? "float" : index === 1 ? "full" : index === 2 ? "pocket" : "close"
                                    readonly property string lbl: index === 0 ? "⧉" : index === 1 ? "⛶" : index === 2 ? "▾" : "×"
                                    readonly property bool isDanger: index === 3
                                    width: win.u * (win.mosaic ? 15 : 10)
                                    height: width
                                    radius: win.mosaic ? width / 2 : Theme.smooth ? 6 : 0
                                    color: actBtnHit.containsMouse
                                        ? (actBtn.isDanger ? Theme.danger : Theme.accent)
                                        : Qt.alpha(Theme.face, 0.92)
                                    border.width: win.mosaic ? 0 : 1
                                    border.color: actBtnHit.containsMouse
                                        ? (actBtn.isDanger ? Theme.danger : Theme.accent)
                                        : Theme.edge
                                    Accessible.role: Accessible.Button
                                    Accessible.name: [I18n.t("Поверх остальных", "Float"), I18n.t("На весь экран", "Full screen"), I18n.t("В карман", "To the scratchpad"), I18n.t("Закрыть", "Close")][index]
                                    MosaicIcon {
                                        visible: win.mosaic
                                        anchors.centerIn: parent
                                        name: ["copy", "maximize", "layers", "x"][actBtn.index]
                                        size: win.u * 8
                                        ink: !actBtnHit.containsMouse ? Theme.text : actBtn.isDanger ? "#ffffff" : Theme.selectText
                                    }
                                    PxText {
                                        visible: !win.mosaic
                                        anchors.centerIn: parent
                                        text: actBtn.lbl
                                        font.bold: true
                                        color: actBtnHit.containsMouse ? (actBtn.isDanger ? "#ffffff" : Theme.desk) : Theme.text
                                    }
                                    MouseArea {
                                        id: actBtnHit
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (actBtn.act === "close")
                                                Niri.closeWindow(card.modelData);
                                            else if (actBtn.act === "float")
                                                Niri.toggleFloating(card.modelData);
                                            else if (actBtn.act === "full")
                                                Niri.fullscreenWindow(card.modelData);
                                            else if (actBtn.act === "pocket")
                                                win.sendToScratchpad(card.modelData);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                PxText {
                    visible: win.ids.length === 0
                    anchors.centerIn: parent
                    color: Theme.textDim
                    opacity: win.progress
                    text: win.searchQuery.length > 0
                        ? I18n.t("Нет окон по запросу «" + win.searchQuery + "»", "No windows matching \"" + win.searchQuery + "\"")
                        : I18n.t("На этом столе нет окон", "No windows on this desk")
                }
            }

            // Compact bottom keyboard shortcut hint pill
            Rectangle {
                width: hintText.implicitWidth + win.u * 12
                height: hintText.implicitHeight + win.u * 5
                radius: Theme.smooth ? 10 : 0
                color: Qt.alpha(Theme.face, 0.86)
                border.width: win.mosaic ? 0 : 1
                border.color: Theme.edge
                opacity: win.progress * 0.92
                anchors {
                    horizontalCenter: parent.horizontalCenter
                    bottom: parent.bottom
                    bottomMargin: win.u * 6
                }
                PxText {
                    id: hintText
                    anchors.centerIn: parent
                    kind: "tiny"
                    color: Theme.textDim
                    text: win.mosaic ? I18n.t("Печатай — поиск    ·    1–9 — стол    ·    Shift+1–9 — перенести окно    ·    Del — закрыть    ·    двойной щелчок по имени — переименовать стол", "Type to search    ·    1–9 desk    ·    Shift+1–9 move the window    ·    Del close    ·    double-click a name to rename the desk") : I18n.t(
                        "Печать поиск  ·  Колесо/1–9 столы  ·  Shift+1–9 перенос  ·  A все окна  ·  F/M/S/Del действия  ·  2×клик имя стола",
                        "Type search  ·  Wheel/1–9 desks  ·  Shift+1–9 move  ·  A all  ·  F/M/S/Del actions  ·  2×click rename"
                    )
                }
            }
            RightClickGuard {}
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.widgets
import "../../config/Mosaic.js" as Mosaic

// The tiles of Mosaic's Start, in named groups one under another (services/StartTiles). A tile is
// dragged with the mouse: the others make room, dropped below all it starts a new group. A click on
// a group's name edits it. Keys (StartMosaic.nav): arrows walk, Ctrl+Shift+arrows move the tile.
Item {
    id: root

    required property Item host          // StartMosaic: px(), cell, gap, cols, run(), act(), menuAsked
    property string picked: ""           // the keyboard's tile
    readonly property var tiles: StartTiles.tiles
    property var draft: null             // the groups while a tile is dragged
    readonly property var groups: draft || StartTiles.groups
    readonly property var seen: Mosaic.present(groups, Object.keys(tiles))
    readonly property var order: seen.reduce((all, g) => all.concat(g.ids), [])
    readonly property var plan: Mosaic.laid(seen, id => StartTiles.spans[tiles[id].size], {
        "cols": host.cols,
        "cell": host.cell,
        "gap": host.gap,
        "head": host.px(34),
        "space": host.px(10)
    })
    readonly property string newName: I18n.t("Новая группа", "New group")

    // ---- keys ----
    function first() {
        picked = order[0] || "";
    }
    function walk(way) {
        const here = plan.at[picked];
        if (!here)
            return first();
        if (way === "left" || way === "right") {
            picked = order[order.indexOf(picked) + (way === "left" ? -1 : 1)] || (way === "left" ? "" : picked);
            return;
        }
        let best = "", far = 1e9;
        for (const id of order) {
            const t = plan.at[id], dy = way === "down" ? t.y - here.y - here.h : here.y - t.y - t.h;
            const dist = dy * 10 + Math.abs(t.x - here.x);
            if (dy >= 0 && dist < far) {
                far = dist;
                best = id;
            }
        }
        picked = best || picked;
    }
    function shift(way) {
        stir();
        StartTiles.keep(Mosaic.stepped(StartTiles.groups, Object.keys(tiles), picked, way, newName));
        Qt.callLater(reveal);
    }
    function openPicked() {
        open(tiles[picked]);
    }
    function reveal() {
        const t = plan.at[picked];
        if (t)
            flick.contentY = Math.max(0, Math.min(Math.max(t.y + t.h + host.gap - flick.height, flick.contentY), t.y - host.px(34)));
    }
    onPickedChanged: reveal()
    onTilesChanged: if (picked && !tiles[picked])
        picked = ""

    function reset() {
        picked = "";
        draft = null;
        held = "";
        flick.contentY = 0;
        wave.restart();
    }
    function open(t) {
        if (!t)
            return;
        const out = host.QsWindow.window && host.QsWindow.window.screen ? host.QsWindow.window.screen.name : "";
        if (t.app)
            host.run(t.app);
        else if (t.id === "~music")
            Lyrics.player.togglePlaying();
        else if (t.id === "~clock" || t.id === "~event")
            host.act(() => PopupManager.showPanel("calendar", out));
        else if (t.id === "~battery")
            host.act(() => PopupManager.showPanel("battery", out));
        else if (t.id === "~agents")
            host.act(() => AiHub.show());
        else if (t.id === "~photo")
            host.act(() => Qt.openUrlExternally("file://" + encodeURI(Config.bar.startPhotos)));
        else
            host.act(() => Shell.openSettings(t.id === "~load" ? "main" : "desktop"));
    }

    // ---- the tiles come one after another when Start opens ----
    property real since: 1e6             // ms since it opened
    readonly property real waveMs: 220 + Math.min(18, order.length) * 22
    NumberAnimation {
        id: wave
        target: root
        property: "since"
        from: 0
        to: root.waveMs
        duration: Motion.ms(root.waveMs)
    }

    // ---- moving ----
    property string held: ""             // the dragged tile
    property point grip                  // where in it the pointer holds
    property point at                    // the pointer, in the flickable's own pixels
    property real heldSince: 0           // the last change of its place
    readonly property bool fresh: held !== "" && at.y + flick.contentY > plan.end
    property bool lively: false          // places change smoothly only when someone moves things
    function stir() {
        lively = true;
        calm.restart();
    }
    Timer {
        id: calm
        interval: 400
        running: root.lively && root.held === ""
        onTriggered: root.lively = false
    }
    function grab(id, x, y) {
        draft = StartTiles.groups;
        grip = Qt.point(x, y);
        held = id;
        picked = "";
        stir();
    }
    function drag() {
        if (!held || fresh || Date.now() - heldSince < 160)
            return;
        const x = at.x, y = at.y + flick.contentY;
        const inside = t => x >= t.x && x <= t.x + t.w && y >= t.y && y <= t.y + t.h;
        const own = plan.at[held];
        const head = plan.heads.find(h => y >= h.y && y < h.bottom);
        if (!head || inside(own))
            return;
        const over = seen.find(g => g.at === head.at).ids.find(id => id !== held && inside(plan.at[id])) || "";
        if (!over && plan.heads[own.g].at === head.at)
            return;
        // past the tile when it comes from before it, so that the last place can be had too
        const ids = groups[head.at].ids, from = ids.indexOf(held);
        const before = over && from >= 0 && from < ids.indexOf(over) ? ids[ids.indexOf(over) + 1] || "" : over;
        heldSince = Date.now();
        draft = Mosaic.moved(groups, held, head.at, before);
    }
    function drop(keep) {
        const id = held, news = fresh;
        const now = news ? Mosaic.moved(groups, id, -1, "", newName) : groups;
        held = "";
        stir();
        if (keep)
            StartTiles.keep(now);
        draft = null;
        if (keep && news)
            Qt.callLater(() => {
                flick.contentY = Math.max(0, flick.contentHeight - flick.height);
                if (heads.count)
                    heads.itemAt(heads.count - 1).edit();
            });
    }
    // near the top or the bottom the board rolls
    FrameAnimation {
        running: root.held !== "" && (root.at.y < root.host.px(40) && flick.contentY > 0 || root.at.y > flick.height - root.host.px(40) && flick.contentY < flick.contentHeight - flick.height)
        onTriggered: {
            flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, flick.contentY + (root.at.y < flick.height / 2 ? -1 : 1) * 600 * frameTime));
            root.drag();
        }
    }

    Flickable {
        id: flick
        anchors.fill: parent
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: root.plan.end + root.host.px(56)

        Repeater {
            id: heads
            model: root.plan.heads.length
            Item {
                id: head
                required property int index
                readonly property var place: root.plan.heads[index] || ({ "name": "", "at": -1, "y": 0 })
                function edit() {
                    words.focus = true;
                    words.forceActiveFocus();
                    words.selectAll();
                }
                y: place.y
                width: flick.width
                height: root.host.px(34)
                Rectangle {
                    x: -root.host.px(2)
                    y: root.host.px(5)
                    width: Math.min(head.width, words.width + root.host.px(20))
                    height: root.host.px(24)
                    radius: Theme.tileRadius
                    color: words.activeFocus ? Qt.alpha(Theme.text, 0.12) : over.hovered ? Qt.alpha(Theme.text, 0.07) : "transparent"
                    TextInput {
                        id: words
                        x: root.host.px(6)
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(root.host.px(40), Math.min(head.width - root.host.px(20), contentWidth + 2))
                        clip: true
                        color: Theme.text
                        selectionColor: Theme.select
                        selectedTextColor: Theme.selectText
                        font.family: Theme.fontBody
                        font.pixelSize: Theme.sizeTiny
                        font.weight: Font.DemiBold
                        renderType: Text.NativeRendering
                        maximumLength: 40
                        activeFocusOnPress: true
                        readonly property string shown: StartTiles.groupName(head.place.name)
                        onShownChanged: if (!activeFocus)
                            text = shown
                        Component.onCompleted: text = shown
                        Accessible.role: Accessible.EditableText
                        Accessible.name: I18n.t("Название группы", "Group name")
                        onActiveFocusChanged: if (!activeFocus) {
                            StartTiles.rename(head.place.at, text);
                            text = shown;
                        }
                        Keys.onPressed: e => {
                            if (e.key === Qt.Key_Escape)
                                text = shown;
                            if (e.key === Qt.Key_Escape || e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                                root.host.focusSearch();
                                e.accepted = true;
                            }
                        }
                    }
                    HoverHandler {
                        id: over
                        cursorShape: Qt.IBeamCursor
                    }
                }
            }
        }

        // where the dragged tile will lie
        Rectangle {
            readonly property var place: root.plan.at[root.held]
            visible: !!place && !root.fresh
            x: place ? place.x : 0
            y: place ? place.y : 0
            width: place ? place.w : 0
            height: place ? place.h : 0
            radius: Theme.tileRadius
            color: Qt.alpha(Theme.accent, 0.12)
            border.width: 1
            border.color: Qt.alpha(Theme.accent, 0.55)
        }

        Repeater {
            // sorted: a tile that moves keeps its delegate
            model: ScriptModel {
                values: Object.keys(root.tiles).sort()
            }
            Item {
                id: t
                required property string modelData
                readonly property var tile: root.tiles[modelData] || ({ "id": modelData, "name": "", "app": null, "size": "medium" })
                readonly property var place: root.plan.at[modelData] || ({ "x": 0, "y": 0, "w": 0, "h": 0, "n": 0 })
                readonly property bool held: root.held === modelData
                readonly property bool small: tile.size === "small"
                readonly property real came: Math.max(0, Math.min(1, (root.since - Math.min(18, place.n) * 22) / 200))
                x: held ? root.at.x - root.grip.x : place.x
                y: held ? root.at.y + flick.contentY - root.grip.y : place.y
                z: held ? 10 : 0
                width: place.w
                height: place.h
                opacity: came * (held ? 0.92 : 1)
                scale: held ? 1.03 : area.pressed ? 0.97 : 1
                transform: Translate {
                    y: (1 - t.came) * (1 - t.came) * root.host.px(18)
                }
                Behavior on x {
                    enabled: root.lively && !t.held
                    NumberAnimation {
                        duration: Motion.ms(200)
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on y {
                    enabled: root.lively && !t.held
                    NumberAnimation {
                        duration: Motion.ms(200)
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on scale {
                    NumberAnimation {
                        duration: Motion.ms(90)
                    }
                }
                Accessible.role: Accessible.Button
                Accessible.name: tile.name
                Accessible.onPressAction: root.open(tile)

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.tileRadius
                    readonly property color ground: t.tile.app || t.tile.id === "~load" || t.tile.id === "~battery" ? Theme.card : Theme.softCard
                    color: t.held ? Theme.mix(Theme.faceAlt, Theme.accent, 0.2) : area.containsMouse ? Theme.mix(ground, Theme.text, 0.1) : ground
                    border.width: root.picked === t.modelData ? 2 : 0
                    border.color: Theme.accent
                    Behavior on color {
                        ColorAnimation {
                            duration: Motion.ms(120)
                        }
                    }
                }
                MouseArea {
                    id: area
                    property point from
                    property bool moved: false
                    anchors.fill: parent
                    hoverEnabled: true
                    preventStealing: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: t.held ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                    onPressed: m => {
                        from = Qt.point(m.x, m.y);
                        moved = false;
                    }
                    onPositionChanged: m => {
                        if (!(pressedButtons & Qt.LeftButton))
                            return;
                        if (!moved && Math.hypot(m.x - from.x, m.y - from.y) < 6)
                            return;
                        root.at = mapToItem(flick, m.x, m.y);
                        if (!moved) {
                            moved = true;
                            root.grab(t.modelData, from.x, from.y);
                        }
                        root.drag();
                    }
                    onReleased: if (moved && t.held)
                        root.drop(true)
                    onCanceled: if (t.held)
                        root.drop(false)
                    onClicked: m => {
                        if (moved)
                            return;
                        if (m.button === Qt.RightButton)
                            root.host.menuAsked((t.tile.app ? StartApps.menuFor(t.tile.app, () => root.host.run(t.tile.app)) : []).concat(StartTiles.menuFor(t.tile)), area, m.x, m.y);
                        else
                            root.open(t.tile);
                    }
                }
                AppIcon {
                    visible: !!t.tile.app
                    size: t.small ? root.host.px(32) : root.host.px(44)
                    x: t.small ? Math.round((t.width - width) / 2) : root.host.px(12)
                    y: t.small ? Math.round((t.height - height) / 2) : root.host.px(12)
                    iconName: t.tile.app ? t.tile.app.icon || "" : ""
                    appId: t.tile.app ? t.tile.app.id : ""
                }
                PxText {
                    visible: !!t.tile.app && !t.small
                    x: root.host.px(12)
                    width: parent.width - x * 2
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: root.host.px(9)
                    elide: Text.ElideRight
                    text: t.tile.name
                }
                Loader {
                    anchors.fill: parent
                    active: !t.tile.app
                    sourceComponent: StartLiveTile {
                        host: root.host
                        what: t.modelData
                        size: t.tile.size
                    }
                }
                EdgeLight {}
            }
        }

        // below all: «Добавить плитку», and a new group for the dragged one
        Rectangle {
            id: below
            y: root.plan.end + root.host.px(4)
            width: flick.width
            height: root.host.px(44)
            radius: Theme.tileRadius
            color: root.fresh ? Qt.alpha(Theme.accent, 0.2) : addArea.containsMouse ? Qt.alpha(Theme.text, 0.08) : Qt.alpha(Theme.text, 0.03)
            border.width: 1
            border.color: root.fresh ? Theme.accent : Qt.alpha(Theme.text, 0.18)
            PxText {
                anchors.centerIn: parent
                dim: !root.fresh
                text: root.held ? root.newName : I18n.t("Добавить плитку", "Add a tile")
            }
            MouseArea {
                id: addArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: m => root.host.menuAsked(StartTiles.addMenu(), addArea, m.x, m.y)
            }
            EdgeLight {}
        }
    }
}

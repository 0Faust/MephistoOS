pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.widgets
import "../../config/Mosaic.js" as Mosaic

// Mosaic's Start: a rail of buttons, the list of apps with the search over it, and tiles — the
// pinned apps and the live ones (the clock, the weather, what plays). Typing turns the list
// into the search's results. Keys: ↑↓ the list, → the tiles, Enter opens, Esc closes.
// A tile's right click sets its size (Config.bar.startTiles: {id: "small" | "medium" | "wide" | "off"}).
Item {
    id: root

    signal closeRequested
    signal menuAsked(var items, Item item, real x, real y)
    property int current: -1            // in the list
    property int tile: -1               // in the tiles; -1: the keys walk the list
    property string query: ""
    property real room: 0               // StartOverlay: the screen's height for it
    readonly property var prefs: StartPrefs.of("win11")

    function px(n) {
        return Math.round(n * Theme.fs * prefs.zoom);
    }
    readonly property int railW: px(52)
    readonly property int listW: px(252)
    readonly property int cell: px(61)
    readonly property int gap: px(6)
    readonly property int cols: 6
    readonly property int tilesW: cols * cell + (cols - 1) * gap
    readonly property int side: px(14)
    width: railW + listW + tilesW + side * 2
    height: Math.round(Math.min(room > 0 ? room : px(620), px(620)))

    // ---- the list: the most used, then every app under its letter; or what was found ----
    readonly property bool searching: query.trim() !== ""
    readonly property var rows: {
        if (searching)
            return StartApps.searchAll(query, 40).map(r => ({ "row": r }));
        const out = [];
        const often = StartApps.frequent.slice(0, 4);
        if (often.length) {
            out.push({ "head": I18n.t("Часто нужны", "Most used") });
            often.forEach(a => out.push({ "app": a }));
        }
        let letter = "";
        for (const a of StartApps.apps) {
            const c = String(a.name || "").charAt(0).toUpperCase();
            const l = /[0-9]/.test(c) ? "#" : c;
            if (l !== letter) {
                letter = l;
                out.push({ "head": l });
            }
            out.push({ "app": a });
        }
        return out;
    }
    function act(fn) {
        closeRequested();
        Qt.callLater(fn);
    }
    function run(app) {
        act(() => StartApps.launch(app));
    }
    function open(r) {
        if (!r || r.head)
            return;
        if (r.app)
            return run(r.app);
        const hit = r.row;
        if (hit.kind === "app")
            run(hit.app);
        else if (hit.kind === "file")
            act(() => FileSearch.open(hit.file));
        else if (hit.kind === "calc") {
            Calc.copy(hit.calc);
            if (hit.calc.copy)
                closeRequested();
        } else if (hit.keep)
            hit.run();
        else
            act(hit.run);
    }

    // ---- the tiles ----
    readonly property var sizes: ({ "small": [1, 1], "medium": [2, 2], "wide": [4, 2] })
    readonly property var chosen: Config.bar.startTiles || ({})
    function sizeOf(id, def) {
        return sizes[chosen[id]] || chosen[id] === "off" ? chosen[id] : def;
    }
    function setSize(id, size) {
        const m = Object.assign({}, chosen);
        m[id] = size;
        Config.bar.startTiles = m;
    }
    readonly property var tiles: {
        const apps = StartApps.pinned.slice(0, 14).map((a, i) => ({
                    "id": a.id,
                    "app": a,
                    "fill": i === 0 ? "accent" : "card",
                    "size": root.sizeOf(a.id, i >= 2 && i <= 5 ? "small" : "medium")
                }));
        const live = (id, fill) => ({ "id": id, "app": null, "fill": fill, "size": root.sizeOf(id, "wide") });
        const out = apps.slice(0, 1).concat([live("~clock", "soft")], apps.slice(1, 7));
        if (Forecast.ok)
            out.push(live("~weather", "card"));
        if (Lyrics.player && Lyrics.title !== "")
            out.push(live("~music", "soft"));
        return out.concat(apps.slice(7)).filter(t => t.size !== "off");
    }
    readonly property var places: Mosaic.pack(tiles.map(t => sizes[t.size]), cols)
    function openTile(t) {
        if (!t)
            return;
        if (t.app)
            run(t.app);
        else if (t.id === "~music")
            Lyrics.player.togglePlaying();
        else
            act(() => Shell.openSettings(t.id === "~clock" ? "main" : "desktop"));
    }
    function tileMenu(t) {
        const size = (id, label) => ({
                    "label": label,
                    "checkable": true,
                    "checked": t.size === id,
                    "run": () => root.setSize(t.id, id)
                });
        const out = [size("small", I18n.t("Маленькая плитка", "Small tile")), size("medium", I18n.t("Средняя плитка", "Medium tile")), size("wide", I18n.t("Широкая плитка", "Wide tile"))];
        out.push({
            "label": I18n.t("Убрать плитку", "Remove the tile"),
            "icon": "close",
            "run": () => root.setSize(t.id, "off")
        });
        return t.app ? StartApps.menuFor(t.app, () => root.run(t.app)).concat(out) : out.slice(1);
    }
    readonly property int hiddenTiles: Object.keys(chosen).filter(k => chosen[k] === "off").length
    function showAllTiles() {
        const m = {};
        for (const k in chosen)
            if (chosen[k] !== "off")
                m[k] = chosen[k];
        Config.bar.startTiles = m;
    }

    // ---- what StartOverlay calls ----
    function setQuery(t) {
        field.text = t;
        query = t;
        tile = -1;
        current = t ? 0 : -1;
    }
    function reset() {
        setQuery("");
        list.positionViewAtBeginning();
        tileFlick.contentY = 0;
        Qt.callLater(() => field.focusField());
    }
    function step(d) {
        let i = current;
        do
            i += d;
        while (i >= 0 && i < rows.length && rows[i].head);
        if (i < 0 || i >= rows.length)
            return;
        current = i;
        // the heading over the first app stays in sight
        list.positionViewAtIndex(i > 0 && rows[i - 1].head ? i - 1 : i, ListView.Contain);
        list.positionViewAtIndex(i, ListView.Contain);
    }
    // from a tile to the nearest one above or below
    function stepTile(d) {
        const [x, y] = places.at[tile];
        let best = -1, far = 1e9;
        places.at.forEach(([a, b], i) => {
            const dist = (b - y) * d * 10 + Math.abs(a - x);
            if ((b - y) * d > 0 && dist < far) {
                far = dist;
                best = i;
            }
        });
        if (best >= 0)
            tile = best;
    }
    function nav(e) {
        if (e.key === Qt.Key_Escape || e.key === Qt.Key_Super_L || e.key === Qt.Key_Super_R)
            closeRequested();
        else if (e.key === Qt.Key_Down || e.key === Qt.Key_Up) {
            const d = e.key === Qt.Key_Down ? 1 : -1;
            tile >= 0 ? stepTile(d) : step(d);
        } else if (e.key === Qt.Key_Right && !searching && tiles.length)
            tile = Math.min(tiles.length - 1, tile + 1);
        else if (e.key === Qt.Key_Left && !searching && tile >= 0)
            tile--;
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)
            tile >= 0 ? openTile(tiles[tile]) : open(rows[Math.max(0, current)]);
        else
            return false;
        e.accepted = true;
        return true;
    }
    function key(e) {
        if (nav(e))
            return;
        if (e.text && e.text.trim() !== "" && !(e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            setQuery(field.text + e.text);
            field.focusField();
            e.accepted = true;
        }
    }
    onTileChanged: if (tile >= 0 && places.at[tile]) {
        const y = places.at[tile][1] * (cell + gap), h = sizes[tiles[tile].size][1] * (cell + gap);
        if (y < tileFlick.contentY)
            tileFlick.contentY = y;
        else if (y + h > tileFlick.contentY + tileFlick.height)
            tileFlick.contentY = y + h - tileFlick.height;
    }

    PxBox {
        anchors.fill: parent
        color: root.prefs.opacity > 0 || !Theme.glass ? Qt.alpha(Theme.face, root.prefs.alpha) : Theme.glassPanel
        shadow: Config.appearance.shadows && root.prefs.shadow
    }

    // ---- the rail ----
    Rectangle {
        x: 1
        y: 1
        width: root.railW - 1
        height: parent.height - 2
        color: Theme.card
        topLeftRadius: Theme.radius - 1
        bottomLeftRadius: Theme.radius - 1
        StartUser {
            visible: root.prefs.user
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.px(10)
            size: root.px(34)
            showName: false
            onOpened: root.closeRequested()
        }
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.px(8)
            spacing: root.px(4)
            Repeater {
                model: [
                    {
                        "icon": "gear",
                        "label": I18n.t("Настройки", "Settings"),
                        "run": () => Shell.openSettings()
                    }
                ].concat(root.prefs.power ? StartItems.chosen.filter(b => b.id !== "settings") : [])
                PxButton {
                    id: railBtn
                    required property var modelData
                    width: root.px(40)
                    height: width
                    flat: true
                    icon: modelData.icon || "sparkle"
                    Accessible.name: modelData.label
                    onClicked: root.act(modelData.run)
                    PxBox {
                        visible: railBtn.hovered
                        x: parent.width + root.px(6)
                        anchors.verticalCenter: parent.verticalCenter
                        width: tipText.implicitWidth + root.px(16)
                        height: tipText.implicitHeight + root.px(10)
                        color: Theme.faceAlt
                        solid: true
                        PxText {
                            id: tipText
                            anchors.centerIn: parent
                            text: railBtn.modelData.label
                        }
                    }
                }
            }
        }
        z: 2
    }

    // ---- the search and the list ----
    Item {
        x: root.railW
        width: root.listW
        height: parent.height
        PxField {
            id: field
            x: root.px(10)
            y: root.px(10)
            width: parent.width - root.px(16)
            keepFocus: true
            icon: "search"
            placeholder: I18n.t("Поиск", "Search")
            onEdited: {
                root.query = text;
                root.tile = -1;
                root.current = text ? 0 : -1;
                list.positionViewAtBeginning();
            }
            onAccepted: root.tile >= 0 ? root.openTile(root.tiles[root.tile]) : root.open(root.rows[Math.max(0, root.current)])
            onKeyPressed: e => root.nav(e)
        }
        PxText {
            visible: root.searching && !root.rows.length
            anchors.horizontalCenter: parent.horizontalCenter
            y: field.y + field.height + root.px(30)
            dim: true
            text: I18n.t("Ничего не нашлось", "Nothing found")
        }
        ListView {
            id: list
            x: root.px(8)
            width: parent.width - root.px(12)
            anchors.top: field.bottom
            anchors.topMargin: root.px(8)
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.px(8)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            reuseItems: true
            model: root.rows
            delegate: Item {
                id: line
                required property var modelData
                required property int index
                readonly property string head: modelData.head || ""
                readonly property var app: modelData.app || (modelData.row ? modelData.row.app : null) || null
                readonly property var hit: modelData.row || null
                readonly property bool picked: root.tile < 0 && root.current === index && !head
                width: ListView.view.width
                height: head ? root.px(30) : hit && hit.sub ? root.px(48) : root.px(40)
                PxText {
                    visible: line.head !== ""
                    x: root.px(8)
                    anchors.verticalCenter: parent.verticalCenter
                    kind: "tiny"
                    font.weight: Font.DemiBold
                    dim: true
                    text: line.head
                }
                Rectangle {
                    visible: line.head === ""
                    anchors.fill: parent
                    anchors.bottomMargin: 1
                    radius: 6
                    color: line.picked ? Theme.softCard : lineArea.containsMouse ? Qt.alpha(Theme.text, 0.08) : "transparent"
                    EdgeLight {}
                }
                StartGlyph {
                    visible: line.head === ""
                    x: root.px(8)
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.px(28)
                    height: width
                    appSize: root.px(28)
                    app: line.app
                    file: line.hit && line.hit.kind === "file" ? line.hit.file : null
                    icon: line.hit && !line.app ? line.hit.icon || "search" : ""
                }
                Column {
                    visible: line.head === ""
                    x: root.px(46)
                    width: parent.width - x - root.px(6)
                    anchors.verticalCenter: parent.verticalCenter
                    PxText {
                        width: parent.width
                        elide: Text.ElideRight
                        text: line.modelData.app ? line.modelData.app.name : line.hit ? line.hit.title || line.hit.name || (line.app ? line.app.name : "") : ""
                    }
                    PxText {
                        visible: text !== ""
                        width: parent.width
                        elide: Text.ElideRight
                        kind: "tiny"
                        dim: true
                        text: line.hit ? line.hit.sub || "" : ""
                    }
                }
                MouseArea {
                    id: lineArea
                    anchors.fill: parent
                    enabled: line.head === ""
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: m => {
                        if (m.button === Qt.LeftButton)
                            root.open(line.modelData);
                        else if (line.app)
                            root.menuAsked(StartApps.menuFor(line.app, () => root.run(line.app)).concat([StartApps.taskPinEntry(line.app.id)]), lineArea, m.x, m.y);
                    }
                }
            }
        }
    }

    // ---- the tiles ----
    Item {
        x: root.railW + root.listW + root.side
        width: root.tilesW
        height: parent.height
        PxText {
            id: tilesHead
            x: root.px(2)
            y: root.px(18)
            kind: "tiny"
            font.weight: Font.DemiBold
            dim: true
            text: I18n.t("Плитки", "Tiles")
        }
        PxButton {
            visible: root.hiddenTiles > 0
            anchors.right: parent.right
            anchors.verticalCenter: tilesHead.verticalCenter
            compact: true
            flat: true
            text: I18n.t("Вернуть убранные", "Bring back removed")
            onClicked: root.showAllTiles()
        }
        PxText {
            visible: !root.tiles.length
            anchors.centerIn: parent
            dim: true
            text: I18n.t("Закрепи программу правой кнопкой", "Right-click an app to pin it")
        }
        Flickable {
            id: tileFlick
            width: parent.width
            anchors.top: parent.top
            anchors.topMargin: root.px(46)
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.px(10)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: width
            contentHeight: root.places.rows * (root.cell + root.gap) - root.gap
            Repeater {
                model: root.tiles
                Rectangle {
                    id: t
                    required property var modelData
                    required property int index
                    readonly property var place: root.places.at[index] || [0, 0]
                    readonly property var span: root.sizes[modelData.size]
                    readonly property bool small: modelData.size === "small"
                    readonly property bool accent: modelData.fill === "accent"
                    readonly property color ink: accent ? Theme.selectText : Theme.text
                    readonly property color ground: accent ? Theme.accent : modelData.fill === "soft" ? Theme.softCard : Theme.card
                    x: place[0] * (root.cell + root.gap)
                    y: place[1] * (root.cell + root.gap)
                    width: span[0] * root.cell + (span[0] - 1) * root.gap
                    height: span[1] * root.cell + (span[1] - 1) * root.gap
                    radius: 6
                    color: area.containsMouse ? Theme.mix(ground, ink, 0.1) : ground
                    border.width: root.tile === index ? 2 : 0
                    border.color: accent ? Theme.text : Theme.accent
                    scale: area.pressed ? 0.97 : 1
                    Behavior on color {
                        ColorAnimation {
                            duration: Motion.ms(120)
                        }
                    }
                    Behavior on scale {
                        NumberAnimation {
                            duration: Motion.ms(90)
                        }
                    }
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.app ? modelData.app.name : modelData.id === "~clock" ? I18n.t("Часы", "Clock") : modelData.id === "~weather" ? I18n.t("Погода", "Weather") : I18n.t("Музыка", "Music")
                    Accessible.onPressAction: root.openTile(modelData)
                    EdgeLight {
                        tone: t.accent ? Theme.selectText : Theme.accent
                    }

                    AppIcon {
                        visible: !!t.modelData.app
                        size: t.small ? root.px(32) : root.px(44)
                        x: t.small ? Math.round((t.width - width) / 2) : root.px(12)
                        y: t.small ? Math.round((t.height - height) / 2) : root.px(12)
                        iconName: t.modelData.app ? t.modelData.app.icon || "" : ""
                        appId: t.modelData.app ? t.modelData.app.id : ""
                    }
                    PxText {
                        visible: !!t.modelData.app && !t.small
                        x: root.px(12)
                        width: parent.width - x * 2
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: root.px(9)
                        elide: Text.ElideRight
                        color: t.ink
                        text: t.modelData.app ? t.modelData.app.name : ""
                    }
                    Loader {
                        anchors.fill: parent
                        anchors.margins: root.px(12)
                        active: !t.modelData.app
                        sourceComponent: t.modelData.id === "~clock" ? clockTile : t.modelData.id === "~weather" ? weatherTile : musicTile
                    }
                    MouseArea {
                        id: area
                        anchors.fill: parent
                        z: -1
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: m => m.button === Qt.RightButton ? root.menuAsked(root.tileMenu(t.modelData), area, m.x, m.y) : root.openTile(t.modelData)
                    }
                }
            }
        }
    }

    // a live tile's three lines: a word, the big one, a word
    component Lines: Item {
        id: lines
        property string over: ""
        property string big: ""
        property string under: ""
        property string icon: ""
        PxText {
            width: parent.width
            elide: Text.ElideRight
            text: lines.over
        }
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.px(10)
            PxIcon {
                visible: lines.icon !== ""
                name: lines.icon || "cloud"
                exactPixel: 2.8 * Theme.fs
                anchors.verticalCenter: parent.verticalCenter
            }
            PxText {
                kind: "huge"
                text: lines.big
            }
        }
        PxText {
            anchors.bottom: parent.bottom
            width: parent.width
            elide: Text.ElideRight
            text: lines.under
        }
    }
    Component {
        id: clockTile
        Lines {
            over: I18n.locale.toString(tick.date, "dddd")
            big: I18n.time(tick.date, false)
            under: I18n.locale.toString(tick.date, I18n.english ? "MMMM d" : "d MMMM")
        }
    }
    Component {
        id: weatherTile
        Lines {
            over: Forecast.place && Forecast.place.name ? Forecast.place.name : I18n.t("Погода", "Weather")
            icon: Forecast.now ? Forecast.icon(Forecast.now.code, Forecast.now.day) : ""
            big: Forecast.now ? Forecast.deg(Forecast.now.temp) : ""
            under: Forecast.now ? Forecast.words(Forecast.now.code) : ""
        }
    }
    Component {
        id: musicTile
        Item {
            PxText {
                width: parent.width
                elide: Text.ElideRight
                font.weight: Font.DemiBold
                text: Lyrics.title
            }
            PxText {
                y: root.px(22)
                width: parent.width
                elide: Text.ElideRight
                text: Lyrics.artist
            }
            Row {
                anchors.bottom: parent.bottom
                spacing: root.px(6)
                Repeater {
                    model: [["prev", () => Lyrics.player.previous()], [Lyrics.playing ? "pause" : "play", () => Lyrics.player.togglePlaying()], ["next", () => Lyrics.player.next()]]
                    PxButton {
                        required property var modelData
                        width: root.px(36)
                        height: width
                        flat: true
                        icon: modelData[0]
                        onClicked: if (Lyrics.player)
                            modelData[1]()
                    }
                }
            }
        }
    }
    SystemClock {
        id: tick
        precision: SystemClock.Minutes
    }
}

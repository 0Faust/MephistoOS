pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.widgets

// Mosaic's Start: a rail of buttons, the list of apps with the search over it, and the tiles in
// their groups (StartTileBoard; services/StartTiles). Typing turns the list into the search's
// results. Keys: ↑↓ the list, → the tiles, Ctrl+Shift+arrows move a tile, Enter opens, Esc closes.
Item {
    id: root

    signal closeRequested
    signal menuAsked(var items, Item item, real x, real y)
    property int current: -1            // in the list
    signal opened                       // Start was opened (again)
    readonly property bool awake: visible && !!QsWindow.window && QsWindow.window.visible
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
    readonly property int cols: 8
    readonly property int tilesW: cols * cell + (cols - 1) * gap
    readonly property int side: px(14)
    width: railW + listW + tilesW + side * 2
    height: Math.round(Math.min(room > 0 ? room : px(700), px(700)))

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

    // ---- what StartOverlay calls ----
    function setQuery(t) {
        field.text = t;
        query = t;
        board.picked = "";
        current = t ? 0 : -1;
    }
    function reset() {
        setQuery("");
        list.positionViewAtBeginning();
        board.reset();
        opened();
        // the weather known is old, or from before it had the days ahead: ask again
        if (Forecast.ok && !Forecast.busy && (!Forecast.now.next || Date.now() - (Forecast.now.at || 0) > Forecast.refreshMs))
            Forecast.refresh();
        Qt.callLater(focusSearch);
    }
    function focusSearch() {
        field.focusField();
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
    function nav(e) {
        const way = { [Qt.Key_Left]: "left", [Qt.Key_Right]: "right", [Qt.Key_Up]: "up", [Qt.Key_Down]: "down" }[e.key];
        const both = Qt.ControlModifier | Qt.ShiftModifier;
        if (e.key === Qt.Key_Escape || e.key === Qt.Key_Super_L || e.key === Qt.Key_Super_R)
            closeRequested();
        else if (way && board.picked)
            (e.modifiers & both) === both ? board.shift(way) : board.walk(way);
        else if (way === "up" || way === "down")
            step(way === "down" ? 1 : -1);
        else if (way === "right" && !searching && board.order.length)
            board.first();
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)
            board.picked ? board.openPicked() : open(rows[Math.max(0, current)]);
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
                board.picked = "";
                root.current = text ? 0 : -1;
                list.positionViewAtBeginning();
            }
            onAccepted: board.picked ? board.openPicked() : root.open(root.rows[Math.max(0, root.current)])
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
                readonly property bool picked: !board.picked && root.current === index && !head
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
                    radius: Theme.tileRadius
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
    StartTileBoard {
        id: board
        host: root
        x: root.railW + root.listW + root.side
        y: root.px(10)
        width: root.tilesW
        height: parent.height - root.px(20)
    }
}

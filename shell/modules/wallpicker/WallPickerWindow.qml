pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// The wallpaper picker (services/WallPicker): a sheet along the bottom of the screen it was
// called on, the screen above it clear so a pointed-at wallpaper is seen as it would be.
// Esc, × or a click above the sheet closes it (and drops the preview).
Scope {
    // Keep WallPicker warm for 2 minutes after closing so reopening is 0ms instant with full slide animation
    Linger {
        id: keep
        when: WallPicker.open
        ms: 120000
    }
    LazyLoader {
        active: keep.alive

        PanelWindow {
            id: win
            readonly property int u: Theme.u
            readonly property bool typing: mineFilter.input.activeFocus || whQuery.input.activeFocus || ghRepo.input.activeFocus || liveTab.typing
            property bool peekMode: false
            property bool shown: WallPicker.open
            property real reveal: Motion.still ? (WallPicker.open ? 1 : 0) : 0
            readonly property int selectedIndex: WallPicker.selected ? mine.list.findIndex(p => SceneMaker.pictureOf(p) === WallPicker.selected) : -1
            function stepMine(delta) {
                if (WallPicker.tab !== "mine" || !mine.list.length)
                    return;
                const cur = win.selectedIndex;
                const next = cur < 0 ? 0 : Math.max(0, Math.min(mine.list.length - 1, cur + delta));
                WallPicker.select(mine.list[next]);
                mineGrid.positionViewAtIndex(next, GridView.Contain);
            }
            function pickRandomMine() {
                if (!mine.list.length)
                    return;
                const idx = WallPicker.pickRandom(mine.list);
                if (idx >= 0)
                    mineGrid.positionViewAtIndex(idx, GridView.Contain);
            }
            function playOpen() {
                shown = true;
                peekMode = false;
                if (Motion.still) {
                    reveal = 1;
                } else {
                    revealAnim.stop();
                    reveal = 0;
                    revealAnim.to = 1;
                    revealAnim.duration = Motion.ms(220);
                    revealAnim.easing.type = Easing.OutCubic;
                    Qt.callLater(() => revealAnim.restart());
                }
            }
            function playClose() {
                if (!shown)
                    return;
                if (Motion.still) {
                    reveal = 0;
                    shown = false;
                } else {
                    revealAnim.stop();
                    revealAnim.to = 0;
                    revealAnim.duration = Motion.ms(145);
                    revealAnim.easing.type = Easing.InCubic;
                    revealAnim.restart();
                }
            }
            Component.onCompleted: if (WallPicker.open)
                playOpen()
            Connections {
                target: WallPicker
                function onOpenChanged() {
                    if (WallPicker.open) {
                        win.playOpen();
                        // a kept window: no field holds the keyboard from last time, the picked card is in view
                        sheet.forceActiveFocus();
                        if (win.selectedIndex >= 0)
                            mineGrid.positionViewAtIndex(win.selectedIndex, GridView.Contain);
                    } else
                        win.playClose();
                }
            }
            NumberAnimation {
                id: revealAnim
                target: win
                property: "reveal"
                onFinished: if (!WallPicker.open)
                    win.shown = false
            }
            screen: Shell.screenByName(WallPicker.screenName) || Shell.focusedScreen
            visible: shown
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "mephistoos-wallpicker"
            WlrLayershell.layer: WlrLayer.Overlay
            // takes input: the picker — its search fields want the keyboard, a click above it closes it
            WlrLayershell.keyboardFocus: WallPicker.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            MouseArea {
                anchors.fill: parent
                onClicked: WallPicker.close()
            }
            Shortcut {
                sequence: "Escape"
                onActivated: {
                    if (win.typing) {
                        sheet.forceActiveFocus();
                    } else if (win.peekMode) {
                        win.peekMode = false;
                    } else {
                        WallPicker.close();
                    }
                }
            }
            Shortcut {
                sequence: "Space"
                enabled: !win.typing && WallPicker.tab === "mine"
                onActivated: {
                    win.peekMode = !win.peekMode;
                    if (win.peekMode && !WallPicker.selected && mine.list.length)
                        WallPicker.select(mine.list[0]);
                }
            }
            Shortcut {
                sequence: "/"
                enabled: !win.typing
                onActivated: {
                    win.peekMode = false;
                    if (WallPicker.tab === "mine")
                        mineFilter.input.forceActiveFocus();
                    else if (WallPicker.tab === "live")
                        liveTab.focusSearch();
                    else if (WallPicker.source === "wallhaven")
                        whQuery.input.forceActiveFocus();
                    else if (WallPicker.source === "github")
                        ghRepo.input.forceActiveFocus();
                }
            }
            Shortcut {
                sequence: "R"
                enabled: !win.typing && WallPicker.tab === "mine"
                onActivated: win.pickRandomMine()
            }
            Shortcut {
                sequences: ["Return", "Enter"]
                enabled: !win.typing
                onActivated: WallPicker.tab === "live" ? liveTab.put() : WallPicker.applySelected()
            }
            Shortcut {
                sequence: "Tab"
                enabled: !win.typing
                onActivated: {
                    if (WallPicker.tab === "mine") {
                        WallPicker.tab = "live";
                    } else if (WallPicker.tab === "live") {
                        WallPicker.tab = "find";
                        if (!WallPicker.items.length)
                            WallPicker.search();
                    } else {
                        WallPicker.tab = "mine";
                    }
                }
            }
            Shortcut {
                sequence: "Left"
                enabled: !win.typing && (WallPicker.tab === "mine" || WallPicker.tab === "live")
                onActivated: WallPicker.tab === "live" ? liveTab.step(-1) : win.stepMine(-1)
            }
            Shortcut {
                sequence: "Right"
                enabled: !win.typing && (WallPicker.tab === "mine" || WallPicker.tab === "live")
                onActivated: WallPicker.tab === "live" ? liveTab.step(1) : win.stepMine(1)
            }
            Shortcut {
                sequence: "Up"
                enabled: !win.typing && (WallPicker.tab === "mine" || WallPicker.tab === "live")
                onActivated: WallPicker.tab === "live" ? liveTab.step(-liveTab.cols) : win.stepMine(-mine.cols)
            }
            Shortcut {
                sequence: "Down"
                enabled: !win.typing && (WallPicker.tab === "mine" || WallPicker.tab === "live")
                onActivated: WallPicker.tab === "live" ? liveTab.step(liveTab.cols) : win.stepMine(mine.cols)
            }
            Shortcut {
                sequence: "Delete"
                enabled: !win.typing && (WallPicker.tab === "mine" || WallPicker.tab === "live")
                onActivated: WallPicker.tab === "live" ? liveTab.askRemove() : panel.askTrash()
            }
            Shortcut {
                sequence: "F"
                enabled: !win.typing && WallPicker.selected !== ""
                onActivated: WallPicker.toggleFav(WallPicker.selected)
            }

            PxBox {
                id: sheet
                readonly property bool serpSheet: Theme.smooth && !Theme.hell
                readonly property bool cozySheet: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.smooth && Theme.dark
                visible: !win.peekMode
                opacity: win.reveal
                transform: Translate {
                    y: Math.round((1 - win.reveal) * 44)
                }
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: win.u * 6 + (BarLayout.edge === "bottom" ? Theme.barHeight : 0)
                width: Math.min(parent.width - win.u * 12, win.u * 560)
                height: sheet.serpSheet ? Math.min(parent.height * 0.66, win.u * 272) : Math.min(parent.height * 0.6, win.u * 250)
                prominent: Theme.relic
                flat: cozySheet || serpSheet
                outline: !Theme.mephisto && !cozySheet && !serpSheet
                color: (Theme.mephisto || serpSheet) ? Qt.rgba(0, 0, 0, 0) : Theme.face
                shadow: !Theme.mephisto && !cozySheet && !serpSheet
                focus: true

                // Serpantinum Specular Liquid Glass sheet
                Rectangle {
                    visible: sheet.serpSheet
                    radius: 22
                    color: Qt.rgba(Theme.panel.r, Theme.panel.g, Theme.panel.b, 0.94)
                    border.width: 1
                    border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
                    anchors.fill: parent
                    Rectangle {
                        height: 1
                        radius: 1
                        color: Qt.rgba(1, 1, 1, 0.16)
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            leftMargin: 22
                            rightMargin: 22
                            topMargin: 1
                        }
                    }
                }

                BorderImage {
                    visible: sheet.cozySheet
                    anchors.fill: parent
                    source: visible ? Qt.resolvedUrl("../../assets/classic/window_frame.png") : ""
                    horizontalTileMode: BorderImage.Stretch
                    verticalTileMode: BorderImage.Stretch
                    smooth: false
                    asynchronous: true
                    border {
                        left: 8
                        right: 8
                        top: 8
                        bottom: 8
                    }
                    Rectangle {
                        height: 1
                        color: Theme.accent
                        opacity: 0.50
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

                MephistoFrame {
                    visible: Theme.mephisto
                    anchors.fill: parent
                    anchors.margins: -win.u * 3
                    active: true
                }
                Image {
                    visible: Theme.relic
                    anchors.fill: parent
                    source: visible ? Qt.resolvedUrl("../../assets/relic/sanctum_damask_64x64.png") : ""
                    fillMode: Image.Tile
                    opacity: 0.35
                    smooth: false
                    asynchronous: true
                }
                // its own clicks are not clicks above it
                MouseArea {
                    anchors.fill: parent
                }

                // ---- the single clean top row: tabs + inline search/filters + actions ----
                Row {
                    id: head
                    x: sheet.serpSheet ? 16 : win.u * 4
                    y: sheet.serpSheet ? 14 : win.u * 4
                    spacing: sheet.serpSheet ? 8 : win.u * 2
                    PxButton {
                        compact: true
                        icon: "image"
                        text: I18n.t("Мои", "Mine")
                        checked: WallPicker.tab === "mine"
                        onClicked: WallPicker.tab = "mine"
                    }
                    PxButton {
                        compact: true
                        icon: "play"
                        text: I18n.t("Живые", "Live")
                        checked: WallPicker.tab === "live"
                        onClicked: WallPicker.tab = "live"
                    }
                    PxButton {
                        compact: true
                        icon: "layers"
                        text: I18n.t("Сцены", "Scenes")
                        checked: WallPicker.tab === "scenes"
                        onClicked: WallPicker.tab = "scenes"
                    }
                    PxButton {
                        compact: true
                        icon: "search"
                        text: I18n.t("Найти", "Find")
                        checked: WallPicker.tab === "find"
                        onClicked: {
                            WallPicker.tab = "find";
                            if (!WallPicker.items.length)
                                WallPicker.search();
                        }
                    }
                    PxField {
                        id: mineFilter
                        visible: WallPicker.tab === "mine"
                        width: win.u * 78
                        icon: "search"
                        placeholder: I18n.t("Поиск (/)", "Search (/)")
                        onEdited: mine.filter = text
                    }
                    PxButton {
                        compact: true
                        visible: WallPicker.tab === "mine"
                        checked: mine.favOnly
                        text: "★"
                        onClicked: mine.favOnly = !mine.favOnly
                    }
                    PxButton {
                        compact: true
                        visible: WallPicker.tab === "mine"
                        checked: mine.filtersOpen || mine.folder !== "" || mine.colorFilter !== ""
                        text: I18n.t("Фильтры", "Filters") + (mine.filtersOpen ? " ▴" : " ▾")
                        onClicked: mine.filtersOpen = !mine.filtersOpen
                    }
                }
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: sheet.serpSheet ? 16 : win.u * 4
                    y: sheet.serpSheet ? 14 : win.u * 4
                    spacing: sheet.serpSheet ? 8 : win.u * 2
                    PxButton {
                        compact: true
                        visible: WallPicker.tab === "mine"
                        icon: "refresh"
                        checked: WallPicker.slideshowMode !== "off"
                        text: WallPicker.slideshowLabel()
                        onClicked: WallPicker.cycleSlideshow()
                    }
                    PxButton {
                        compact: true
                        visible: WallPicker.tab === "mine"
                        icon: "maximize"
                        text: I18n.t("Обзор", "Preview")
                        onClicked: {
                            win.peekMode = true;
                            if (!WallPicker.selected && mine.list.length)
                                WallPicker.select(mine.list[0]);
                        }
                    }
                    PxButton {
                        compact: true
                        icon: "sparkle"
                        visible: WallPicker.tab !== "live"
                        text: I18n.t("Случайные", "Random")
                        onClicked: {
                            if (WallPicker.tab === "mine")
                                win.pickRandomMine();
                            else
                                Wallpapers.random(WallPicker.target === "all" ? "" : WallPicker.screenName);
                        }
                    }
                    // the windows aside for a look at the whole picture (angel-niri: they part to the edges)
                    PxButton {
                        compact: true
                        icon: "monitor"
                        text: I18n.t("Стол", "Desktop")
                        onClicked: DeskMenu.showDesktop(WallPicker.screenName)
                    }
                    PxButton {
                        compact: true
                        icon: "gear"
                        onClicked: {
                            WallPicker.close();
                            Shell.openSettings("wallpaper");
                        }
                    }
                    PxButton {
                        compact: true
                        icon: "close"
                        onClicked: WallPicker.close()
                    }
                }

                // ---- Мои: the recent ones over the folder's ----
                Item {
                    id: mine
                    visible: WallPicker.tab === "mine"
                    anchors.left: parent.left
                    anchors.right: panel.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.topMargin: head.y + head.height + (sheet.serpSheet ? 12 : win.u * 3)
                    anchors.leftMargin: sheet.serpSheet ? 16 : win.u * 4
                    anchors.rightMargin: sheet.serpSheet ? 12 : win.u * 4
                    anchors.bottomMargin: sheet.serpSheet ? 14 : win.u * 4
                    property string folder: ""
                    property string filter: ""
                    property bool favOnly: false
                    property bool favFirst: true
                    property bool filtersOpen: false
                    property string colorFilter: ""
                    readonly property var colorBuckets: [
                        { "id": "", "label": I18n.t("Все", "All"), "hex": "" },
                        { "id": "red", "label": I18n.t("Красный", "Red"), "hex": "#e05561" },
                        { "id": "warm", "label": I18n.t("Тёплый", "Warm"), "hex": "#e5a94c" },
                        { "id": "green", "label": I18n.t("Зелёный", "Green"), "hex": "#57b875" },
                        { "id": "blue", "label": I18n.t("Синий", "Blue"), "hex": "#4b9be5" },
                        { "id": "purple", "label": I18n.t("Фиолетовый", "Purple"), "hex": "#a56de2" },
                        { "id": "dark", "label": I18n.t("Тёмный", "Dark"), "hex": "#4e5260" }
                    ]
                    // a scene the networks made is its picture's effect: not a card of its own
                    readonly property var list: {
                        const filtered = Wallpapers.heads.filter(p => !SceneMaker.originOf(p) && (!favOnly || WallPicker.isFav(p)) && (!colorFilter || Wallpapers.colorOf(p) === colorFilter) && (!folder || p.slice(0, p.lastIndexOf("/")) === folder) && (!filter || p.toLowerCase().includes(filter.toLowerCase())));
                        if (!favFirst)
                            return filtered;
                        const favs = [], rest = [];
                        for (const p of filtered) {
                            if (WallPicker.isFav(p))
                                favs.push(p);
                            else
                                rest.push(p);
                        }
                        return favs.concat(rest);
                    }
                    readonly property var folders: {
                        const set = {};
                        for (const p of Wallpapers.heads)
                            if (!SceneMaker.originOf(p))
                                set[p.slice(0, p.lastIndexOf("/"))] = true;
                        return Object.keys(set).sort();
                    }
                    readonly property int cols: Math.max(3, Math.floor(width / (win.u * 92)))
                    readonly property int cell: Math.floor(width / cols)
                    // Collapsible filter drawer (folders + 6 color dots), hidden by default for a clean 1-row header
                    Row {
                        id: mineBar
                        visible: mine.filtersOpen
                        width: parent.width
                        height: visible ? win.u * 14 : 0
                        clip: true
                        spacing: win.u * 3
                        PxCombo {
                            anchors.verticalCenter: parent.verticalCenter
                            width: win.u * 80
                            model: [
                                {
                                    "label": I18n.t("все папки", "All folders"),
                                    "value": ""
                                }
                            ].concat(mine.folders.map(f => ({
                                        "label": f.replace(Config.home, "~"),
                                        "value": f
                                    })))
                            currentValue: mine.folder
                            onActivated: v => mine.folder = v
                        }
                        PxButton {
                            anchors.verticalCenter: parent.verticalCenter
                            compact: true
                            checked: mine.favFirst
                            text: I18n.t("★ сверху", "★ first")
                            onClicked: mine.favFirst = !mine.favFirst
                        }
                        Row {
                            id: colorBar
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: win.u * 2
                            Repeater {
                                model: mine.colorBuckets.length
                                Rectangle {
                                    id: cchip
                                    required property int index
                                    readonly property string bucketId: mine.colorBuckets[index].id
                                    readonly property string bucketLabel: mine.colorBuckets[index].label
                                    readonly property string bucketHex: mine.colorBuckets[index].hex
                                    readonly property bool active: mine.colorFilter === bucketId
                                    width: bucketHex ? win.u * 10 : cchipTxt.implicitWidth + win.u * 5
                                    height: win.u * 10
                                    radius: sheet.serpSheet ? height / 2 : 2
                                    color: bucketHex ? bucketHex : (active ? Theme.accent : Theme.face)
                                    border {
                                        width: active ? 2 : 1
                                        color: active ? Theme.text : (cchipMa.containsMouse ? Theme.accent : Theme.edge)
                                    }
                                    PxText {
                                        id: cchipTxt
                                        visible: !cchip.bucketHex
                                        anchors.centerIn: parent
                                        kind: "tiny"
                                        text: cchip.bucketLabel
                                        color: cchip.active ? Theme.selectText : Theme.text
                                    }
                                    MouseArea {
                                        id: cchipMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: mine.colorFilter = (mine.colorFilter === cchip.bucketId ? "" : cchip.bucketId)
                                    }
                                }
                            }
                        }
                    }
                    // only the cards in view exist (1000+ wallpapers): a GridView, the recent ones its header
                    GridView {
                        id: mineGrid
                        width: parent.width
                        clip: true
                        cellWidth: mine.cell
                        cellHeight: Math.round(mine.cell * 9 / 16)
                        cacheBuffer: cellHeight * 2
                        boundsBehavior: Flickable.StopAtBounds
                        anchors {
                            top: mineBar.bottom
                            topMargin: mine.filtersOpen ? win.u * 3 : 0
                            bottom: mineFoot.top
                            bottomMargin: win.u * 2
                        }
                        Component.onCompleted: Qt.callLater(() => {
                            if (win.selectedIndex >= 0)
                                mineGrid.positionViewAtIndex(win.selectedIndex, GridView.Center);
                        })
                        readonly property bool showRecent: WallPicker.recent.length > 0 && !mine.filter && !mine.folder && !mine.favOnly && !mine.colorFilter
                        model: mine.list
                        header: Column {
                            width: mineGrid.width
                            spacing: win.u * 2
                            bottomPadding: win.u * 2
                            PxText {
                                visible: mineGrid.showRecent
                                kind: "tiny"
                                font.bold: true
                                text: I18n.t("Недавние", "Recent")
                            }
                            Row {
                                visible: mineGrid.showRecent
                                Repeater {
                                    model: mineGrid.showRecent ? WallPicker.recent.slice(0, Math.max(3, Math.floor(mineGrid.width / mine.cell))) : []
                                    WallCard {
                                        width: mine.cell
                                    }
                                }
                            }
                            PxText {
                                kind: "tiny"
                                font.bold: true
                                text: I18n.t("Все", "All") + " · " + mine.list.length
                            }
                        }
                        delegate: WallCard {
                            width: mine.cell
                        }
                        // the look goes back to the picked one when the pointer leaves the pictures
                        HoverHandler {
                            onHoveredChanged: if (!hovered)
                                WallPicker.hoverLook("")
                        }
                        WheelHandler {
                            acceptedDevices: PointerDevice.AllDevices
                            onWheel: e => mineGrid.contentY = Math.max(mineGrid.originY, Math.min(mineGrid.originY + Math.max(0, mineGrid.contentHeight - mineGrid.height), mineGrid.contentY - e.angleDelta.y))
                        }
                    }
                    Item {
                        id: mineFoot
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: win.u * 8
                        PxText {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - mineCount.implicitWidth - win.u * 4
                            elide: Text.ElideRight
                            kind: "tiny"
                            dim: true
                            text: I18n.t("←→ выбор · Space обзор · / поиск · R случ. · F ★ · Del удалить · ⏎ поставить", "←→ pick · Space preview · / search · R random · F ★ · Del delete · ⏎ apply")
                        }
                        PxText {
                            id: mineCount
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            kind: "tiny"
                            dim: true
                            text: (win.selectedIndex >= 0 ? (win.selectedIndex + 1) + " / " : "") + mine.list.length
                        }
                    }
                    PxText {
                        anchors.centerIn: mineGrid
                        visible: mine.list.length === 0
                        width: Math.min(mineGrid.width - win.u * 12, win.u * 200)
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        dim: true
                        text: mine.favOnly
                            ? I18n.t("Нет избранных обоев — нажми ★ на карточке или клавишу F", "No favorite wallpapers yet — click ★ on a card or press F")
                            : I18n.t("Ничего не нашлось", "Nothing found")
                    }
                }

                // ---- Живые: the live wallpapers (services/LiveEngine) ----
                LiveTab {
                    id: liveTab
                    visible: WallPicker.tab === "live"
                    anchors {
                        fill: parent
                        margins: sheet.serpSheet ? 14 : win.u * 4
                        topMargin: head.y + head.height + (sheet.serpSheet ? 12 : win.u * 3)
                        leftMargin: sheet.serpSheet ? 16 : win.u * 4
                        rightMargin: sheet.serpSheet ? 16 : win.u * 4
                    }
                }

                // ---- Живые сцены: 4 diegetic interactive theme scenes + Classic Room live controls ----
                Item {
                    id: scenesTab
                    visible: WallPicker.tab === "scenes"
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        bottom: parent.bottom
                        topMargin: head.y + head.height + (sheet.serpSheet ? 12 : win.u * 4)
                        leftMargin: sheet.serpSheet ? 16 : win.u * 5
                        rightMargin: sheet.serpSheet ? 16 : win.u * 5
                        bottomMargin: sheet.serpSheet ? 14 : win.u * 4
                    }

                    Row {
                        id: roomQuickBar
                        width: parent.width
                        spacing: win.u * 3
                        height: win.u * 14
                        PxText {
                            anchors.verticalCenter: parent.verticalCenter
                            kind: "tiny"
                            font.bold: true
                            text: I18n.t("Classic Комната:", "Classic Room:")
                        }
                        PxButton {
                            compact: true
                            icon: "moon"
                            checked: !!Config.wallpaper.classicRoomBlinds
                            text: Config.wallpaper.classicRoomBlinds ? I18n.t("Шторы закрыты", "Curtains closed") : I18n.t("Шторы открыты", "Curtains open")
                            onClicked: Config.wallpaper.classicRoomBlinds = !Config.wallpaper.classicRoomBlinds
                        }
                        PxButton {
                            compact: true
                            icon: "sun"
                            text: I18n.t("Время: ", "Time: ") + (Config.wallpaper.classicRoomTime || "auto")
                            onClicked: {
                                const order = ["auto", "day", "sunset", "night"];
                                const cur = Config.wallpaper.classicRoomTime || "auto";
                                Config.wallpaper.classicRoomTime = order[(order.indexOf(cur) + 1) % order.length];
                            }
                        }
                        PxButton {
                            compact: true
                            icon: "sparkle"
                            text: I18n.t("Погода: ", "Weather: ") + (Config.wallpaper.classicRoomWeather || "auto")
                            onClicked: {
                                const order = ["auto", "clear", "rain", "snow", "fog"];
                                const cur = Config.wallpaper.classicRoomWeather || "auto";
                                Config.wallpaper.classicRoomWeather = order[(order.indexOf(cur) + 1) % order.length];
                            }
                        }
                    }

                    Grid {
                        columns: 2
                        rowSpacing: win.u * 4
                        columnSpacing: win.u * 4
                        anchors {
                            top: roomQuickBar.bottom
                            left: parent.left
                            right: parent.right
                            bottom: parent.bottom
                            topMargin: win.u * 3
                        }

                        Repeater {
                            model: scenesTab.visible ? 4 : 0
                            Item {
                                id: scCard
                                required property int index
                                readonly property string skinId: index === 0 ? "classic" : index === 1 ? "mephisto" : index === 2 ? "relic" : "serp"
                                readonly property string title: index === 0 ? I18n.t("Classic · 32-bit Студия", "Classic · 32-bit Studio") : index === 1 ? I18n.t("Mephisto · Обсидиановый Санктум", "Mephisto · Obsidian Sanctum") : index === 2 ? I18n.t("Relic · Готический Собор", "Relic · Gothic Cathedral") : I18n.t("Serpantinum · Пентхаус Glass", "Serpantinum · Glass Penthouse")
                                readonly property string desc: index === 0 ? I18n.t("Живое окно, погода, шторы и умный CRT-монитор", "Live window, weather, curtains & smart CRT monitor") : index === 1 ? I18n.t("Диегетический экран телеметрии и кузница", "Diegetic telemetry display & obsidian forge") : index === 2 ? I18n.t("Бронзовый планшет телеметрии и собор", "Gilded brass telemetry tablet & cathedral") : I18n.t("Панорамный пентхаус и стеклянный планшет", "Panoramic penthouse & glass telemetry tablet")
                                readonly property string imgPath: index === 0 ? "../../assets/classic/room_night.png" : index === 1 ? "../../assets/mephisto/mephisto_scene.png" : index === 2 ? "../../assets/relic/relic_scene.png" : "../../assets/serp/serp_scene.png"
                                readonly property bool active: (Config.settingsUi.skin || "classic") === skinId && !!Config.wallpaper.classicRoom
                                width: Math.floor((parent.width - win.u * 4) / 2)
                                height: Math.floor((parent.height - win.u * 4) / 2)

                                Rectangle {
                                    anchors.fill: parent
                                    radius: sheet.serpSheet ? 14 : 0
                                    color: Theme.sunken
                                    border {
                                        width: scCard.active ? 2 : 1
                                        color: scCard.active ? Theme.accent : (scMa.containsMouse ? Qt.alpha(Theme.accent, 0.7) : Theme.edge)
                                    }

                                    Image {
                                        anchors.fill: parent
                                        anchors.margins: 1
                                        source: scenesTab.visible ? Qt.resolvedUrl(scCard.imgPath) : ""
                                        sourceSize: Qt.size(640, 360)
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                    }

                                    Rectangle {
                                        height: win.u * 26
                                        color: Qt.rgba(0.05, 0.04, 0.07, 0.84)
                                        anchors {
                                            left: parent.left
                                            right: parent.right
                                            bottom: parent.bottom
                                        }
                                        Column {
                                            spacing: 2
                                            anchors {
                                                left: parent.left
                                                right: parent.right
                                                verticalCenter: parent.verticalCenter
                                                leftMargin: win.u * 5
                                                rightMargin: win.u * 5
                                            }
                                            PxText {
                                                text: scCard.title + (scCard.active ? "  ★" : "")
                                                kind: "body"
                                                font.bold: true
                                                color: scCard.active ? Theme.accent : Theme.text
                                            }
                                            PxText {
                                                width: parent.width
                                                elide: Text.ElideRight
                                                kind: "tiny"
                                                dim: true
                                                text: scCard.desc
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: scMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            Config.wallpaper.classicRoom = true;
                                            Config.settingsUi.skin = scCard.skinId;
                                            WallPicker.close();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ---- the picked one: its effect, where it goes, put it up ----
                PxBox {
                    id: panel
                    property bool trashArmed: false
                    property bool moreOpen: false
                    visible: WallPicker.tab === "mine"
                    onPicChanged: {
                        trashArmed = false;
                        WallPicker.trashError = "";
                    }
                    function askTrash() {
                        if (!panel.pic)
                            return;
                        if (panel.trashArmed)
                            WallPicker.trashWallpaper(panel.pic);
                        panel.trashArmed = !panel.trashArmed;
                    }
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.margins: sheet.serpSheet ? 14 : win.u * 4
                    anchors.topMargin: head.y + head.height + (sheet.serpSheet ? 12 : win.u * 3)
                    anchors.rightMargin: sheet.serpSheet ? 16 : win.u * 4
                    width: win.u * 126
                    sunken: !sheet.serpSheet
                    flat: sheet.serpSheet
                    outline: !sheet.serpSheet
                    color: sheet.serpSheet ? Qt.rgba(0, 0, 0, 0) : Theme.sunken
                    Rectangle {
                        visible: sheet.serpSheet
                        radius: 14
                        color: Qt.rgba(Theme.sunken.r, Theme.sunken.g, Theme.sunken.b, 0.55)
                        border.width: 1
                        border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10)
                        anchors.fill: parent
                    }
                    // held while the closed sheet slides away, so the panel does not empty on the way
                    property string pic: ""
                    Binding {
                        target: panel
                        property: "pic"
                        value: WallPicker.selected
                        when: WallPicker.open
                        restoreMode: Binding.RestoreNone
                    }
                    readonly property var picPalette: panel.pic ? Wallpapers.paletteOf(panel.pic) : []
                    readonly property string picAccent: panel.pic ? WallPicker.accentOf(panel.pic) : ""
                    Flickable {
                        visible: panel.pic !== ""
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: applyBtn.top
                        anchors.margins: win.u * 4
                        anchors.bottomMargin: win.u * 3
                        clip: true
                        contentWidth: width
                        contentHeight: panelCol.implicitHeight
                        boundsBehavior: Flickable.StopAtBounds
                        Column {
                            id: panelCol
                            width: parent.width
                            spacing: win.u * 3
                        Item {
                            width: parent.width
                            height: Math.max(picNameTxt.implicitHeight, picFavBtn.implicitHeight)
                            PxText {
                                id: picNameTxt
                                anchors.left: parent.left
                                anchors.right: picFavBtn.left
                                anchors.rightMargin: win.u * 2
                                anchors.verticalCenter: parent.verticalCenter
                                elide: Text.ElideMiddle
                                font.bold: true
                                text: Wallpapers.wallName(panel.pic)
                            }
                            PxButton {
                                id: picFavBtn
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                compact: true
                                kind: "tiny"
                                checked: WallPicker.isFav(panel.pic)
                                text: WallPicker.isFav(panel.pic) ? "★" : "☆"
                                onClicked: WallPicker.toggleFav(panel.pic)
                            }
                        }
                        Image {
                            width: parent.width
                            height: Math.round(width * 9 / 16)
                            source: panel.pic ? "file://" + Wallpapers.display(Wallpapers.pick(panel.pic, WallPicker.screenName)) : ""
                            sourceSize: Qt.size(width, height)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                        // Clean 5-color interactive palette right under preview (always visible, zero scroll!)
                        Row {
                            visible: panel.picPalette.length > 0
                            spacing: win.u * 2
                            Repeater {
                                model: panel.picPalette.slice(0, 5)
                                Rectangle {
                                    id: sw
                                    required property string modelData
                                    readonly property bool picked: panel.picAccent.toLowerCase() === modelData.toLowerCase()
                                    width: win.u * 12
                                    height: win.u * 12
                                    radius: sheet.serpSheet ? width / 2 : 2
                                    color: modelData
                                    border {
                                        width: picked ? 2 : 1
                                        color: picked ? (Theme.relic ? Theme.relicGoldBright : Theme.text) : (swMa.containsMouse ? Theme.text : Theme.edge)
                                    }
                                    MouseArea {
                                        id: swMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: WallPicker.setWallAccent(panel.pic, sw.modelData)
                                    }
                                }
                            }
                            PxButton {
                                visible: panel.picAccent !== ""
                                compact: true
                                kind: "tiny"
                                text: "×"
                                onClicked: WallPicker.clearWallAccent(panel.pic)
                            }
                        }
                        // 1 clean row: Where to apply
                        Flow {
                            width: parent.width
                            spacing: win.u * 2
                            Repeater {
                                model: [["all", I18n.t("Везде", "Everywhere")], ["output", I18n.t("Монитор", "Monitor")], ["workspace", I18n.t("Стол", "Desk")]]
                                PxButton {
                                    required property var modelData
                                    compact: true
                                    text: modelData[1]
                                    checked: WallPicker.target === modelData[0]
                                    onClicked: {
                                        WallPicker.target = modelData[0];
                                        WallPicker.previewOn("");
                                    }
                                }
                            }
                        }
                        // 1 clean row: Quick Actions (Lock, Files, Per Skin, Trash)
                        Flow {
                            width: parent.width
                            spacing: win.u * 2
                            PxButton {
                                compact: true
                                icon: "lock"
                                checked: WallPicker.isLockWallpaper(WallPicker.selectedPath || panel.pic)
                                text: I18n.t("Блокировка", "Lock")
                                onClicked: WallPicker.setLockWallpaper(WallPicker.selectedPath || panel.pic)
                            }
                            PxButton {
                                compact: true
                                icon: "folder"
                                onClicked: WallPicker.openInFiles(panel.pic)
                            }
                            PxButton {
                                compact: true
                                checked: WallPicker.bindBySkin
                                text: I18n.t("По скину", "Per skin")
                                onClicked: WallPicker.setBindBySkin(!WallPicker.bindBySkin)
                            }
                            PxButton {
                                compact: true
                                danger: panel.trashArmed
                                icon: "trash"
                                enabled: !WallPicker.trashing
                                text: panel.trashArmed ? I18n.t("Точно удалить?", "Really delete?") : I18n.t("Удалить", "Delete")
                                onClicked: panel.askTrash()
                            }
                        }
                        PxText {
                            visible: text !== ""
                            width: parent.width
                            wrapMode: Text.Wrap
                            kind: "tiny"
                            color: WallPicker.trashError ? Theme.danger : Theme.textDim
                            readonly property int files: panel.trashArmed ? WallPicker.trashFiles(panel.pic).length : 0
                            text: WallPicker.trashError || (!panel.trashArmed ? "" : files > 1 ? I18n.t("В корзину уйдут все варианты и копии этой картинки, файлов: ", "All versions and copies of this picture go to the trash, files: ") + files : I18n.t("Картинка уйдёт в корзину, её можно будет вернуть.", "The picture goes to the trash and can be restored."))
                        }
                        // Collapsible "More" drawer for Effects, Transitions & Music Visualizer
                        PxButton {
                            width: parent.width
                            compact: true
                            kind: "tiny"
                            checked: panel.moreOpen
                            text: (panel.moreOpen ? "▴ " : "▾ ") + I18n.t("Эффекты, переход и музыка", "Effects, transition & music")
                            onClicked: panel.moreOpen = !panel.moreOpen
                        }
                        Column {
                            visible: panel.moreOpen
                            width: parent.width
                            spacing: win.u * 2
                            Grid {
                                visible: !Wallpapers.sceneOf(panel.pic)
                                columns: 2
                                spacing: win.u * 2
                                Repeater {
                                    model: 4
                                    PxButton {
                                        required property int index
                                        readonly property string effKey: index === 0 ? "none" : index === 1 ? "depth" : index === 2 ? "parallax" : "spatial"
                                        readonly property string effLabel: index === 0 ? I18n.t("Нет", "None") : index === 1 ? I18n.t("Вырезка", "Cut out") : index === 2 ? I18n.t("Слои", "Layers") : I18n.t("Объём", "Volume")
                                        width: (panel.width - win.u * 10) / 2
                                        compact: true
                                        checked: WallPicker.effect === effKey
                                        text: effLabel + (WallPicker.making && SceneMaker.pending.mode === effKey ? " …" : effKey !== "none" && WallPicker.variants[effKey] ? " •" : "")
                                        enabled: !SceneMaker.busy || effKey === "none" || !!WallPicker.variants[effKey]
                                        onClicked: WallPicker.setEffect(effKey)
                                    }
                                }
                            }
                            PxCombo {
                                width: parent.width
                                model: Wallpapers.transitions.map(s => ({
                                            "label": s.label,
                                            "value": s.id
                                        })).concat([
                                        {
                                            "label": I18n.t("Случайный", "Random"),
                                            "value": "random"
                                        },
                                        {
                                            "label": I18n.t("Нет", "None"),
                                            "value": "none"
                                        }
                                    ])
                                currentValue: Config.wallpaper.transition
                                onActivated: v => Config.wallpaper.transition = v
                            }
                            PxButton {
                                width: parent.width
                                compact: true
                                icon: "music"
                                text: I18n.t("Анимировать под музыку", "Animate to music")
                                onClicked: {
                                    const p = WallPicker.selectedPath || panel.pic;
                                    WallPicker.close();
                                    WallStudio.edit(Wallpapers.sceneOf(p) || p);
                                }
                            }
                        }
                            PxText {
                                visible: WallPicker.bindBySkin
                                width: parent.width
                                elide: Text.ElideRight
                                kind: "tiny"
                                color: Theme.relic ? Theme.relicGold : Theme.accent
                                readonly property string curSkin: Config.settingsUi.skin || "classic"
                                readonly property string boundWall: WallPicker.skinWalls[curSkin] || ""
                                text: curSkin + " · " + (boundWall ? Wallpapers.wallName(boundWall) : I18n.t("не привязаны", "not bound"))
                            }
                        }
                    }
                    // at the bottom, always in the same place (the column above grows and shrinks)
                    PxButton {
                        id: applyBtn
                        visible: panel.pic !== ""
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: win.u * 4
                        accent: true
                        icon: "check"
                        text: I18n.t("Поставить", "Put up") + "  ⏎"
                        enabled: !!WallPicker.selectedPath
                        onClicked: WallPicker.applySelected()
                    }
                    PxText {
                        visible: panel.pic === ""
                        anchors.centerIn: parent
                        width: parent.width - win.u * 10
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        dim: true
                        text: I18n.t("Выбери картинку — здесь её эффекты (вырезка, слои, объём) и куда поставить.\n\nДвойной клик — поставить сразу.", "Pick a picture: its effects (cut out, layers, volume) and where it goes are here.\n\nDouble-click puts it up at once.")
                    }
                }

                // ---- Найти ----
                Item {
                    id: find
                    visible: WallPicker.tab === "find"
                    anchors.left: parent.left
                    anchors.right: panel.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.topMargin: win.u * 18
                    anchors.leftMargin: win.u * 4
                    anchors.rightMargin: win.u * 4
                    anchors.bottomMargin: win.u * 4
                    Row {
                        id: findBar
                        spacing: win.u * 2
                        Repeater {
                            model: [["wallhaven", "Wallhaven"], ["packs", I18n.t("Паки MephistoOS", "MephistoOS packs")], ["github", "GitHub"]]
                            PxButton {
                                required property var modelData
                                compact: true
                                text: modelData[1]
                                checked: WallPicker.source === modelData[0]
                                onClicked: WallPicker.setSource(modelData[0])
                            }
                        }
                        Item {
                            width: win.u * 4
                            height: 1
                        }
                        PxField {
                            id: whQuery
                            visible: WallPicker.source === "wallhaven"
                            width: win.u * 90
                            icon: "search"
                            placeholder: I18n.t("Что ищем (пусто — лучшее за месяц)", "What to find (empty: the month's best)")
                            onAccepted: {
                                WallPicker.query = text;
                                WallPicker.page = 1;
                                WallPicker.search();
                            }
                        }
                        Repeater {
                            model: WallPicker.source === "wallhaven" ? [["", I18n.t("Любые", "Any")], ["16x9", "16:9"], ["21x9", "21:9"], ["9x16", "9:16"]] : []
                            PxButton {
                                required property var modelData
                                compact: true
                                text: modelData[1]
                                checked: WallPicker.ratio === modelData[0]
                                onClicked: {
                                    WallPicker.ratio = modelData[0];
                                    WallPicker.page = 1;
                                    WallPicker.search();
                                }
                            }
                        }
                        PxField {
                            id: ghRepo
                            visible: WallPicker.source === "github"
                            width: win.u * 100
                            icon: "url"
                            text: Config.wallpaper.pickerRepo
                            placeholder: I18n.t("владелец/репозиторий с обоями", "owner/repository of wallpapers")
                            onAccepted: WallPicker.setRepo(text)
                        }
                        PxCombo {
                            visible: WallPicker.source !== "wallhaven" && WallPicker.folders.length > 1
                            width: win.u * 80
                            model: [
                                {
                                    "label": I18n.t("все папки", "All folders"),
                                    "value": ""
                                }
                            ].concat(WallPicker.folders.map(f => ({
                                        "label": f,
                                        "value": f
                                    })))
                            currentValue: WallPicker.folderFilter
                            onActivated: v => WallPicker.folderFilter = v
                        }
                    }
                    Row {
                        anchors.right: parent.right
                        spacing: win.u * 2
                        visible: WallPicker.source === "wallhaven"
                        PxButton {
                            compact: true
                            icon: "arrowLeft"
                            enabled: WallPicker.page > 1 && !WallPicker.loading
                            onClicked: {
                                WallPicker.page--;
                                WallPicker.search();
                            }
                        }
                        PxText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: WallPicker.page + " / " + WallPicker.lastPage
                        }
                        PxButton {
                            compact: true
                            icon: "arrowRight"
                            enabled: WallPicker.page < WallPicker.lastPage && !WallPicker.loading
                            onClicked: {
                                WallPicker.page++;
                                WallPicker.search();
                            }
                        }
                    }
                    GridView {
                        id: findGrid
                        anchors.top: findBar.bottom
                        anchors.topMargin: win.u * 3
                        anchors.bottom: parent.bottom
                        width: parent.width
                        clip: true
                        readonly property int cols: Math.max(3, Math.floor(width / (win.u * 66)))
                        cellWidth: Math.floor(width / cols)
                        cellHeight: Math.round(cellWidth * 9 / 16)
                        boundsBehavior: Flickable.StopAtBounds
                        // a GitHub repo can hold hundreds: a screenful at a time as it scrolls
                        cacheBuffer: 0
                        model: WallPicker.shownItems
                        delegate: Item {
                            id: hit
                            required property var modelData
                            width: findGrid.cellWidth
                            height: findGrid.cellHeight
                            readonly property var prog: WallPicker.progress[modelData.id]
                            readonly property bool have: !!WallPicker.saved[modelData.id]
                            PxBox {
                                anchors.fill: parent
                                anchors.margins: win.u
                                sunken: true
                                edgeColor: hm.containsMouse ? Theme.accent : Theme.edge
                                Image {
                                    anchors.fill: parent
                                    anchors.margins: 1
                                    source: hit.modelData.thumb
                                    sourceSize: Qt.size(Math.ceil(width / 64) * 64, Math.ceil(height / 64) * 64)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    PxText {
                                        anchors.centerIn: parent
                                        visible: parent.status === Image.Loading
                                        kind: "tiny"
                                        dim: true
                                        text: "…"
                                    }
                                }
                                // its download going
                                Rectangle {
                                    visible: hit.prog !== undefined
                                    anchors.left: parent.left
                                    anchors.bottom: parent.bottom
                                    height: win.u * 2
                                    width: parent.width * (hit.prog || 0)
                                    color: Theme.accent
                                }
                                PxIcon {
                                    visible: hit.have
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: win.u * 2
                                    name: "check"
                                }
                            }
                            HoverHandler {
                                id: hh
                            }
                            MouseArea {
                                id: hm
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: WallPicker.download(hit.modelData, "select")
                            }
                            Row {
                                visible: hh.hovered
                                anchors.bottom: parent.bottom
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottomMargin: win.u * 3
                                spacing: win.u * 2
                                PxButton {
                                    compact: true
                                    accent: true
                                    kind: "tiny"
                                    text: I18n.t("Поставить", "Put up")
                                    onClicked: WallPicker.download(hit.modelData, "apply")
                                }
                                PxButton {
                                    compact: true
                                    kind: "tiny"
                                    icon: "download"
                                    enabled: !hit.have
                                    onClicked: WallPicker.download(hit.modelData, "")
                                }
                            }
                        }
                        WheelHandler {
                            acceptedDevices: PointerDevice.AllDevices
                            onWheel: e => findGrid.contentY = Math.max(0, Math.min(Math.max(0, findGrid.contentHeight - findGrid.height), findGrid.contentY - e.angleDelta.y))
                        }
                    }
                    PxText {
                        anchors.centerIn: findGrid
                        visible: WallPicker.loading || WallPicker.error !== "" || (!WallPicker.shownItems.length && WallPicker.source === "github" && !WallPicker.repo)
                        dim: !WallPicker.error
                        color: WallPicker.error ? Theme.danger : Theme.text
                        text: WallPicker.loading ? I18n.t("Ищу…", "Searching…") : WallPicker.error ? WallPicker.error : I18n.t("Вставь ссылку на репозиторий GitHub с картинками и нажми Enter", "Paste a GitHub repository of pictures and press Enter")
                    }
                }
            }
            // full-screen live preview pill (Space): inspect the whole wallpaper while stepping with ←/→
            PxBox {
                id: peekPill
                visible: win.peekMode
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: win.u * 6 + (BarLayout.edge === "bottom" ? Theme.barHeight : 0)
                width: Math.min(parent.width - win.u * 12, peekRow.implicitWidth + win.u * 8)
                height: peekRow.implicitHeight + win.u * 6
                prominent: Theme.relic
                shadow: true
                MouseArea {
                    anchors.fill: parent
                }
                Row {
                    id: peekRow
                    anchors.centerIn: parent
                    spacing: win.u * 2
                    PxButton {
                        compact: true
                        icon: "arrowLeft"
                        onClicked: win.stepMine(-1)
                    }
                    PxText {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, win.u * 120)
                        elide: Text.ElideMiddle
                        font.bold: true
                        text: WallPicker.selected ? Wallpapers.wallName(WallPicker.selected) : I18n.t("Обои", "Wallpaper")
                    }
                    PxText {
                        anchors.verticalCenter: parent.verticalCenter
                        kind: "tiny"
                        dim: true
                        text: win.selectedIndex >= 0 ? ((win.selectedIndex + 1) + "/" + mine.list.length) : ""
                    }
                    PxButton {
                        compact: true
                        icon: "arrowRight"
                        onClicked: win.stepMine(1)
                    }
                    PxButton {
                        compact: true
                        icon: "sparkle"
                        onClicked: win.pickRandomMine()
                    }
                    PxButton {
                        compact: true
                        checked: WallPicker.selected !== "" && WallPicker.isFav(WallPicker.selected)
                        text: WallPicker.selected !== "" && WallPicker.isFav(WallPicker.selected) ? "★" : "☆"
                        onClicked: if (WallPicker.selected)
                            WallPicker.toggleFav(WallPicker.selected)
                    }
                    PxButton {
                        compact: true
                        accent: true
                        icon: "check"
                        text: I18n.t("Поставить", "Apply") + " ⏎"
                        enabled: !!WallPicker.selectedPath
                        onClicked: WallPicker.applySelected()
                    }
                    PxButton {
                        compact: true
                        text: I18n.t("Сетка", "Grid")
                        onClicked: win.peekMode = false
                    }
                }
            }
            // the networks at work (services/SceneMaker): a line along the bottom of the sheet
            PxBox {
                visible: SceneMaker.busy || SceneMaker.error !== ""
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: win.peekMode ? peekPill.top : sheet.top
                anchors.bottomMargin: win.u * 2
                width: makerLine.implicitWidth + win.u * 8
                height: makerLine.implicitHeight + win.u * 4
                PxText {
                    id: makerLine
                    anchors.centerIn: parent
                    color: SceneMaker.error ? Theme.danger : Theme.text
                    text: SceneMaker.busy ? "▦ " + SceneMaker.stepText + (SceneMaker.progress > 0 && SceneMaker.progress < 1 ? "  " + Math.round(SceneMaker.progress * 100) + "%" : "") : SceneMaker.error
                }
            }
            RightClickGuard {}
        }
    }
}

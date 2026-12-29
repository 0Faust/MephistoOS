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
    LazyLoader {
        active: WallPicker.open

        PanelWindow {
            id: win
            readonly property int u: Theme.u
            readonly property bool typing: mineFilter.input.activeFocus || whQuery.input.activeFocus || ghRepo.input.activeFocus
            property bool peekMode: false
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
            screen: Shell.screenByName(WallPicker.screenName) || Shell.focusedScreen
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
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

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
                onActivated: WallPicker.applySelected()
            }
            Shortcut {
                sequence: "Tab"
                enabled: !win.typing
                onActivated: {
                    if (WallPicker.tab === "mine") {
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
                enabled: !win.typing && WallPicker.tab === "mine"
                onActivated: win.stepMine(-1)
            }
            Shortcut {
                sequence: "Right"
                enabled: !win.typing && WallPicker.tab === "mine"
                onActivated: win.stepMine(1)
            }
            Shortcut {
                sequence: "Up"
                enabled: !win.typing && WallPicker.tab === "mine"
                onActivated: win.stepMine(-mine.cols)
            }
            Shortcut {
                sequence: "Down"
                enabled: !win.typing && WallPicker.tab === "mine"
                onActivated: win.stepMine(mine.cols)
            }
            Shortcut {
                sequence: "F"
                enabled: !win.typing && WallPicker.selected !== ""
                onActivated: WallPicker.toggleFav(WallPicker.selected)
            }

            PxBox {
                id: sheet
                readonly property bool serpSheet: Theme.serp && !Theme.hell
                readonly property bool cozySheet: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.serp && Theme.dark
                visible: !win.peekMode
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
                transform: Translate {
                    id: rise
                }
                NumberAnimation {
                    running: true
                    target: rise
                    property: "y"
                    from: win.u * 30
                    to: 0
                    duration: Motion.calm ? 0 : 180
                    easing.type: Easing.OutCubic
                }

                // ---- the top row: the tabs, where it goes, the rest ----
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
                        icon: "search"
                        text: I18n.t("Найти", "Find")
                        checked: WallPicker.tab === "find"
                        onClicked: {
                            WallPicker.tab = "find";
                            if (!WallPicker.items.length)
                                WallPicker.search();
                        }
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
                    readonly property int cols: Math.max(3, Math.floor(width / (win.u * 62)))
                    readonly property int cell: Math.floor(width / cols)
                    Row {
                        id: mineBar
                        width: parent.width
                        clip: true
                        spacing: win.u * 2
                        PxCombo {
                            width: win.u * 86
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
                        PxField {
                            id: mineFilter
                            width: win.u * 66
                            icon: "search"
                            placeholder: I18n.t("Поиск (/ )", "Search (/)")
                            onEdited: mine.filter = text
                        }
                        PxButton {
                            compact: true
                            checked: mine.favOnly
                            text: "★ " + I18n.t("Избранные", "Favorites") + (WallPicker.favorites.length > 0 ? " (" + WallPicker.favorites.length + ")" : "")
                            onClicked: mine.favOnly = !mine.favOnly
                        }
                        PxButton {
                            compact: true
                            checked: mine.favFirst
                            text: I18n.t("★ сверху", "★ first")
                            onClicked: mine.favFirst = !mine.favFirst
                        }
                    }
                    Row {
                        id: colorBar
                        anchors.top: mineBar.bottom
                        anchors.topMargin: win.u * 2
                        spacing: win.u * 2
                        PxText {
                            anchors.verticalCenter: parent.verticalCenter
                            kind: "tiny"
                            dim: true
                            text: I18n.t("Цвет:", "Color:")
                        }
                        Repeater {
                            model: mine.colorBuckets
                            Rectangle {
                                id: cchip
                                required property var modelData
                                readonly property bool active: mine.colorFilter === modelData.id
                                height: win.u * 10
                                width: modelData.hex ? (cchipRow.implicitWidth + win.u * 6) : (cchipRow.implicitWidth + win.u * 7)
                                radius: sheet.serpSheet ? height / 2 : 0
                                color: active ? (Theme.relic ? Theme.relicGold : Theme.accent) : sheet.serpSheet ? (cchipMa.containsMouse ? Qt.alpha(Theme.text, 0.12) : Qt.alpha(Theme.face, 0.65)) : (cchipMa.containsMouse ? Theme.faceAlt : Theme.face)
                                border.width: 1
                                border.color: active ? (Theme.relic ? Theme.relicGoldBright : Theme.accent) : sheet.serpSheet ? Qt.alpha(Theme.text, 0.12) : Theme.edge
                                Row {
                                    id: cchipRow
                                    anchors.centerIn: parent
                                    spacing: win.u * 2
                                    Rectangle {
                                        visible: cchip.modelData.hex !== ""
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: win.u * 5
                                        height: win.u * 5
                                        radius: sheet.serpSheet ? width / 2 : 0
                                        color: cchip.modelData.hex || "transparent"
                                        border.width: 1
                                        border.color: sheet.serpSheet ? Qt.alpha(Theme.text, 0.25) : Theme.edge
                                    }
                                    PxText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        kind: "tiny"
                                        color: cchip.active ? (Theme.relic ? "#16110e" : Theme.desk) : Theme.text
                                        text: cchip.modelData.label
                                    }
                                }
                                MouseArea {
                                    id: cchipMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: mine.colorFilter = (mine.colorFilter === cchip.modelData.id ? "" : cchip.modelData.id)
                                }
                            }
                        }
                    }
                    // only the cards in view exist (1000+ wallpapers): a GridView, the recent ones its header
                    GridView {
                        id: mineGrid
                        anchors.top: colorBar.bottom
                        anchors.topMargin: win.u * 2
                        anchors.bottom: mineFoot.top
                        anchors.bottomMargin: win.u * 2
                        width: parent.width
                        clip: true
                        cellWidth: mine.cell
                        cellHeight: Math.round(mine.cell * 9 / 16)
                        cacheBuffer: cellHeight * 2
                        boundsBehavior: Flickable.StopAtBounds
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
                            text: I18n.t("←→ выбор · Space обзор · / поиск · R случ. · F ★ · ⏎ поставить", "←→ pick · Space preview · / search · R random · F ★ · ⏎ apply")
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

                // ---- the picked one: its effect, where it goes, put it up ----
                PxBox {
                    id: panel
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.margins: sheet.serpSheet ? 14 : win.u * 4
                    anchors.topMargin: head.y + head.height + (sheet.serpSheet ? 12 : win.u * 3)
                    anchors.rightMargin: sheet.serpSheet ? 16 : win.u * 4
                    width: win.u * 110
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
                    readonly property string pic: WallPicker.selected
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
                        PxText {
                            kind: "tiny"
                            dim: true
                            text: I18n.t("Эффект", "Effect")
                        }
                        // a scene of its own (a hand-made pack) has its depth already
                        Grid {
                            visible: !Wallpapers.sceneOf(panel.pic)
                            columns: 2
                            spacing: win.u * 2
                            Repeater {
                                model: [["none", I18n.t("Нет", "None"), ""], ["depth", I18n.t("Вырезка", "Cut out"), I18n.t("виджеты за главным", "widgets behind the subject")], ["parallax", I18n.t("Слои", "Layers"), I18n.t("главное и фон расходятся", "subject and background drift")], ["spatial", I18n.t("Объём", "Volume"), I18n.t("кадр поворачивается за мышью", "the frame turns with the pointer")]]
                                PxButton {
                                    required property var modelData
                                    width: (panel.width - win.u * 10) / 2
                                    compact: true
                                    checked: WallPicker.effect === modelData[0]
                                    // made already: a dot; making now: …
                                    text: modelData[1] + (WallPicker.making && SceneMaker.pending.mode === modelData[0] ? " …" : modelData[0] !== "none" && WallPicker.variants[modelData[0]] ? " •" : "")
                                    enabled: !SceneMaker.busy || modelData[0] === "none" || !!WallPicker.variants[modelData[0]]
                                    onClicked: WallPicker.setEffect(modelData[0])
                                }
                            }
                        }
                        PxText {
                            visible: !!Wallpapers.sceneOf(panel.pic)
                            width: parent.width
                            wrapMode: Text.Wrap
                            kind: "tiny"
                            text: I18n.t("Это сцена со слоями: глубина в ней уже есть.", "A layered scene: it has its depth already.")
                        }
                        PxText {
                            width: parent.width
                            wrapMode: Text.Wrap
                            kind: "tiny"
                            dim: !SceneMaker.error
                            color: SceneMaker.error ? Theme.danger : Theme.text
                            text: WallPicker.making ? SceneMaker.stepText + (SceneMaker.progress > 0 && SceneMaker.progress < 1 ? "  " + Math.round(SceneMaker.progress * 100) + "%" : "") : SceneMaker.error ? SceneMaker.error : WallPicker.effect === "none" ? I18n.t("Нейросеть разложит картинку на слои: пара секунд, первый раз — установка.", "The networks split the picture into layers: a couple of seconds, the first time an install.") : ({
                                        "depth": I18n.t("Виджеты встают за главным.", "Widgets stand behind the subject."),
                                        "parallax": I18n.t("Главное и фон расходятся за мышью.", "Subject and background drift with the pointer."),
                                        "spatial": I18n.t("Шесть слоёв по глубине.", "Six slices by depth.")
                                    })[WallPicker.effect]
                        }
                        PxButton {
                            visible: WallPicker.effect !== "none" && !!WallPicker.variants[WallPicker.effect]
                            compact: true
                            kind: "tiny"
                            icon: "refresh"
                            text: I18n.t("Переделать", "Make again")
                            enabled: !SceneMaker.busy
                            onClicked: WallPicker.remake()
                        }
                        PxText {
                            kind: "tiny"
                            dim: true
                            text: I18n.t("Переход", "Transition")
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
                        PxText {
                            kind: "tiny"
                            dim: true
                            text: I18n.t("Куда", "Where")
                        }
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
                        Row {
                            spacing: win.u * 2
                            PxButton {
                                compact: true
                                icon: "music"
                                text: I18n.t("Под музыку", "With music")
                                onClicked: {
                                    const p = WallPicker.selectedPath || panel.pic;
                                    WallPicker.close();
                                    WallStudio.edit(Wallpapers.sceneOf(p) || p);
                                }
                            }
                            PxButton {
                                compact: true
                                icon: "folder"
                                onClicked: Quickshell.execDetached(["xdg-open", panel.pic.replace(/\/[^/]*$/, "")])
                            }
                            PxButton {
                                compact: true
                                checked: WallPicker.bindBySkin
                                text: I18n.t("По скину", "Per skin")
                                onClicked: WallPicker.setBindBySkin(!WallPicker.bindBySkin)
                            }
                        }
                            PxText {
                                visible: panel.picPalette.length > 0
                                kind: "tiny"
                                dim: true
                                text: I18n.t("Акцент обоев", "Wallpaper accent") + (panel.picAccent ? " · " + panel.picAccent : "")
                            }
                            Row {
                                visible: panel.picPalette.length > 0
                                spacing: win.u * 2
                                Repeater {
                                    model: panel.picPalette
                                    Rectangle {
                                        id: sw
                                        required property string modelData
                                        readonly property bool picked: panel.picAccent.toLowerCase() === modelData.toLowerCase()
                                        width: win.u * 11
                                        height: win.u * 11
                                        color: modelData
                                        border.width: picked ? 2 : 1
                                        border.color: picked ? (Theme.relic ? Theme.relicGoldBright : Theme.text) : (swMa.containsMouse ? Theme.text : Theme.edge)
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

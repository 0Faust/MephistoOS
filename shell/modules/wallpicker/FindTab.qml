pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.widgets

// «Найти в сети» in the wallpaper picker (WallPickerWindow): pictures from Wallhaven, MephistoOS's
// packs or any GitHub repository (services/WallPicker searches and downloads). A click picks one:
// on the right it is larger, with its tags and the buttons; a double click puts it up.
Item {
    id: root

    readonly property int u: Theme.u
    readonly property bool serp: Theme.smooth && !Theme.hell
    readonly property color line: Theme.relic ? Theme.relicGold : Theme.accent
    readonly property bool typing: search.input.activeFocus || repo.input.activeFocus
    readonly property alias cols: grid.cols
    readonly property bool wallhaven: WallPicker.source === "wallhaven"
    property string pickedId: ""
    readonly property var item: WallPicker.shownItems.find(i => i.id === pickedId) || null
    readonly property bool getting: !!item && WallPicker.progress[item.id] !== undefined
    readonly property bool have: !!item && WallPicker.fileOf(item) !== ""

    function focusSearch() {
        (wallhaven ? search : repo).input.forceActiveFocus();
    }
    function pick(i) {
        pickedId = i.id;
        WallPicker.getError = "";
        tagTimer.restart();
    }
    function step(delta) {
        const all = WallPicker.shownItems;
        if (!all.length)
            return;
        const at = all.findIndex(i => i.id === pickedId);
        const next = at < 0 ? 0 : Math.max(0, Math.min(all.length - 1, at + delta));
        pick(all[next]);
        grid.positionViewAtIndex(next, GridView.Contain);
    }
    function put() {
        if (item && !getting)
            WallPicker.download(item, "apply");
    }
    function ask(words) {
        typed.stop();
        if (words !== undefined)
            search.text = words;
        const q = search.text.trim();
        if (q === WallPicker.query && !WallPicker.error && WallPicker.items.length)
            return;
        WallPicker.query = q;
        again();
    }
    function again() {
        pickedId = "";
        grid.positionViewAtBeginning();
        WallPicker.search();
    }
    function look() {
        if (!visible)
            return;
        if (search.text.trim() !== WallPicker.query)
            search.text = WallPicker.query;
        if (!WallPicker.items.length && !WallPicker.loading)
            WallPicker.search();
    }
    onVisibleChanged: look()
    Component.onCompleted: look()
    Timer {
        id: typed
        interval: 700
        onTriggered: root.ask()
    }
    // not for every card the arrows run past
    Timer {
        id: tagTimer
        interval: 350
        onTriggered: WallPicker.wantTags(root.item)
    }

    Column {
        id: bar
        anchors {
            left: parent.left
            right: panel.left
            rightMargin: root.u * 4
        }
        spacing: root.u * 2
        Flow {
            width: parent.width
            spacing: root.u * 2
            Repeater {
                model: [["wallhaven", "Wallhaven"], ["packs", I18n.t("Паки MephistoOS", "MephistoOS packs")], ["github", "GitHub"]]
                PxButton {
                    required property var modelData
                    compact: true
                    text: modelData[1]
                    checked: WallPicker.source === modelData[0]
                    onClicked: {
                        root.pickedId = "";
                        WallPicker.setSource(modelData[0]);
                    }
                }
            }
            PxField {
                id: search
                visible: root.wallhaven
                width: root.u * 150
                icon: "search"
                placeholder: I18n.t("Искать по-английски: city, forest… (/)", "Search: city, forest… (/)")
                onEdited: typed.restart()
                onAccepted: root.ask()
            }
            PxField {
                id: repo
                visible: WallPicker.source === "github"
                width: root.u * 150
                icon: "url"
                text: Config.wallpaper.pickerRepo
                placeholder: I18n.t("владелец/репозиторий с обоями", "owner/repository of wallpapers")
                onAccepted: WallPicker.setRepo(text)
            }
            PxCombo {
                visible: !root.wallhaven && WallPicker.folders.length > 1
                width: root.u * 80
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
        Flow {
            id: filters
            visible: root.wallhaven
            width: parent.width
            spacing: root.u * 2
            component Choice: PxCombo {
                property string what: ""
                currentValue: WallPicker[what]
                onActivated: v => {
                    WallPicker[what] = v;
                    root.again();
                }
            }
            function options(pairs) {
                return pairs.map(p => ({
                            "value": p[0],
                            "label": p[1]
                        }));
            }
            Choice {
                what: "sorting"
                width: root.u * 86
                model: filters.options([["", WallPicker.query ? I18n.t("Подходящие", "Best match") : I18n.t("Лучшие за месяц", "This month's best")], ["toplist", I18n.t("Популярные", "Popular")], ["date_added", I18n.t("Новые", "New")], ["random", I18n.t("Случайные", "Random")]])
            }
            Choice {
                what: "category"
                width: root.u * 78
                model: filters.options([["", I18n.t("Всё подряд", "Everything")], ["general", I18n.t("Общие", "General")], ["anime", I18n.t("Аниме", "Anime")], ["people", I18n.t("Люди", "People")]])
            }
            Choice {
                what: "atleast"
                width: root.u * 78
                model: filters.options([["", I18n.t("Full HD и больше", "Full HD and up")], ["2560x1440", I18n.t("2K и больше", "2K and up")], ["3840x2160", I18n.t("4K и больше", "4K and up")]])
            }
            Choice {
                what: "ratio"
                width: root.u * 78
                model: filters.options([["", I18n.t("Любая форма", "Any shape")], ["16x9", "16:9"], ["21x9", "21:9"], ["9x16", I18n.t("9:16, стоя", "9:16, upright")]])
            }
        }
    }

    GridView {
        id: grid
        readonly property int cols: Math.max(3, Math.floor(width / (root.u * 72)))
        anchors {
            left: parent.left
            right: panel.left
            rightMargin: root.u * 4
            top: bar.bottom
            topMargin: root.u * 3
            bottom: parent.bottom
        }
        clip: true
        cellWidth: Math.floor(width / cols)
        cellHeight: Math.round(cellWidth * 9 / 16)
        boundsBehavior: Flickable.StopAtBounds
        // a GitHub repository can hold hundreds: a screenful at a time as it scrolls
        cacheBuffer: 0
        // by number, not by object: a new page does not make the cards above it again
        model: WallPicker.shownItems.length
        onContentYChanged: if (contentHeight > height && contentY - originY > contentHeight - height * 2)
            WallPicker.more()
        delegate: Item {
            id: card
            required property int index
            readonly property var it: WallPicker.shownItems[index] || ({
                    "id": "",
                    "thumb": "",
                    "name": "",
                    "folder": ""
                })
            readonly property var prog: WallPicker.progress[it.id]
            readonly property bool picked: it.id !== "" && root.pickedId === it.id
            width: grid.cellWidth
            height: grid.cellHeight
            PxBox {
                anchors.fill: parent
                anchors.margins: root.u
                sunken: !root.serp
                flat: root.serp
                outline: !root.serp
                color: Theme.sunken
                edgeColor: card.picked || hover.containsMouse ? root.line : Theme.edge
                Image {
                    anchors.fill: parent
                    anchors.margins: 1
                    source: card.it.thumb
                    sourceSize: Qt.size(320, 180)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
                // its download going
                Rectangle {
                    visible: card.prog !== undefined
                    anchors {
                        left: parent.left
                        bottom: parent.bottom
                    }
                    height: root.u * 2
                    width: parent.width * (card.prog || 0)
                    color: root.line
                }
                // it is on the disk
                Rectangle {
                    visible: card.it.id !== "" && WallPicker.fileOf(card.it) !== ""
                    anchors {
                        right: parent.right
                        top: parent.top
                        margins: root.u * 2
                    }
                    width: root.u * 10
                    height: width
                    color: Qt.alpha(Theme.desk, 0.84)
                    PxText {
                        anchors.centerIn: parent
                        kind: "tiny"
                        color: root.line
                        text: "✓"
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    color: "transparent"
                    border.width: card.picked ? root.u * 2 : hover.containsMouse ? root.u : 0
                    border.color: root.line
                }
            }
            MouseArea {
                id: hover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.forceActiveFocus(); // out of the search field: the arrows and Enter are the grid's now
                    root.pick(card.it);
                }
                onDoubleClicked: root.put()
            }
        }
        WheelHandler {
            acceptedDevices: PointerDevice.AllDevices
            onWheel: e => grid.contentY = Math.max(grid.originY, Math.min(grid.originY + Math.max(0, grid.contentHeight - grid.height), grid.contentY - e.angleDelta.y))
        }
    }
    Column {
        anchors.centerIn: grid
        visible: WallPicker.shownItems.length === 0
        width: Math.min(grid.width - root.u * 12, root.u * 200)
        spacing: root.u * 4
        PxText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            dim: true
            text: WallPicker.loading ? I18n.t("Ищу…", "Searching…") : WallPicker.error ? WallPicker.errorText(WallPicker.error) : WallPicker.source === "github" && !WallPicker.repo ? I18n.t("Вставь ссылку на репозиторий GitHub с картинками и нажми Enter", "Paste a GitHub repository of pictures and press Enter") : I18n.t("Ничего не нашлось", "Nothing found") + (/[а-яё]/i.test(WallPicker.query) ? I18n.t(".\nWallhaven понимает только английские слова: попробуй city, night, forest.", ".\nWallhaven knows English words only: try city, night, forest.") : "")
        }
        PxButton {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: WallPicker.error !== ""
            text: I18n.t("Повторить", "Try again")
            onClicked: root.again()
        }
    }

    PxBox {
        id: panel
        anchors {
            right: parent.right
            top: parent.top
            bottom: parent.bottom
        }
        width: root.u * 126
        sunken: !root.serp
        flat: root.serp
        outline: !root.serp
        color: root.serp ? Qt.rgba(Theme.sunken.r, Theme.sunken.g, Theme.sunken.b, 0.55) : Theme.sunken

        Flickable {
            id: about
            visible: !!root.item
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                bottom: buttons.top
                margins: root.u * 4
            }
            clip: true
            contentHeight: col.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: col
                width: parent.width
                spacing: root.u * 3
                // the whole picture, not cut to the card
                Image {
                    width: parent.width
                    height: Math.round(width * 9 / 16)
                    source: root.item ? (root.item.whole || root.item.thumb) : ""
                    sourceSize: Qt.size(640, 640)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                }
                PxText {
                    visible: text !== ""
                    width: parent.width
                    wrapMode: Text.Wrap
                    kind: "tiny"
                    dim: true
                    textFormat: Text.PlainText
                    text: {
                        const i = root.item;
                        if (!i)
                            return "";
                        return [i.w ? i.w + "×" + i.h : i.name, i.size ? (i.size / 1e6).toFixed(1) + I18n.t(" МБ", " MB") : ""].filter(t => t).join(" · ");
                    }
                }
                Flow {
                    width: parent.width
                    spacing: root.u * 2
                    Repeater {
                        model: root.item ? (WallPicker.tags[root.item.id] || []).slice(0, 8) : []
                        PxButton {
                            required property string modelData
                            compact: true
                            kind: "tiny"
                            maxWidth: col.width
                            text: modelData
                            onClicked: root.ask(modelData)
                        }
                    }
                }
                Flow {
                    width: parent.width
                    spacing: root.u * 2
                    Repeater {
                        model: [["all", I18n.t("Везде", "Everywhere")], ["output", I18n.t("Монитор", "Monitor")], ["workspace", I18n.t("Стол", "Desk")]]
                        PxButton {
                            required property var modelData
                            compact: true
                            text: modelData[1]
                            checked: WallPicker.target === modelData[0]
                            onClicked: WallPicker.target = modelData[0]
                        }
                    }
                }
                PxButton {
                    compact: true
                    text: I18n.t("Страница на сайте", "Page on the site")
                    onClicked: {
                        Quickshell.execDetached(["xdg-open", root.item.page]);
                        WallPicker.close();
                    }
                }
            }
            WheelHandler {
                acceptedDevices: PointerDevice.AllDevices
                onWheel: e => about.contentY = Math.max(0, Math.min(Math.max(0, about.contentHeight - about.height), about.contentY - e.angleDelta.y))
            }
        }
        Column {
            id: buttons
            visible: !!root.item
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                margins: root.u * 4
            }
            spacing: root.u * 2
            PxText {
                visible: text !== ""
                width: parent.width
                wrapMode: Text.Wrap
                kind: "tiny"
                color: Theme.danger
                text: WallPicker.getError ? WallPicker.errorText(WallPicker.getError) : ""
            }
            PxButton {
                width: parent.width
                icon: root.have ? "image" : "download"
                enabled: !root.getting
                text: root.have ? I18n.t("Открыть в «Моих»", "Open in «Mine»") : I18n.t("Только сохранить", "Only save")
                onClicked: WallPicker.download(root.item, root.have ? "select" : "")
            }
            PxButton {
                width: parent.width
                accent: true
                icon: "check"
                enabled: !root.getting
                text: root.getting ? I18n.t("Скачиваю… ", "Downloading… ") + Math.round((WallPicker.progress[root.item.id] || 0) * 100) + " %" : I18n.t("Поставить", "Put up") + "  ⏎"
                onClicked: root.put()
            }
        }
        PxText {
            visible: !root.item
            anchors.centerIn: parent
            width: parent.width - root.u * 10
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            dim: true
            text: root.wallhaven ? I18n.t("Картинки с wallhaven.cc.\n\nВыбери одну: покажу её целиком и метки, по которым ищутся похожие.\n\nДвойной клик ставит сразу.\n\n✓ уже у тебя", "Pictures from wallhaven.cc.\n\nPick one to see it whole, with its tags: each finds more like it.\n\nDouble-click puts it up at once.\n\n✓ you have it") : I18n.t("Выбери картинку.\n\nДвойной клик ставит сразу.\n\n✓ уже у тебя", "Pick a picture.\n\nDouble-click puts it up at once.\n\n✓ you have it")
        }
    }
}

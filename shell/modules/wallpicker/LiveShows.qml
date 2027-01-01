pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets

// «Живые» → «Плейлисты и время» (LiveTab): the playlists on the left, the picked one in the
// middle, on the right when what is shown (services/LiveShow). Choosing what a part of the day
// shows, or what goes into a playlist, happens in the middle too (`choosing`).
Item {
    id: root

    property real inset: 0              // the row of sources above
    readonly property int u: Theme.u
    readonly property bool serp: Theme.smooth && !Theme.hell
    readonly property color line: Theme.relic ? Theme.relicGold : Theme.accent
    readonly property bool typing: name.input.activeFocus || search.input.activeFocus
    readonly property alias cols: grid.cols

    property string listId: ""
    readonly property var list: LiveShow.listOf(listId) || LiveShow.lists[0] || null
    property bool dropping: false       // may the playlist be deleted?
    // what the middle is choosing for: "" | "list" (what goes into the playlist) | "0"…"3" (a part of the day) | "music"
    property string choosing: ""
    readonly property string chosen: choosing === "music" ? LiveShow.musicRef : choosing !== "" && choosing !== "list" ? LiveShow.day[Number(choosing)].ref : ""
    property string filter: ""
    readonly property var library: LiveEngine.library.filter(i => i.playable && (!filter || i.title.toLowerCase().includes(filter.toLowerCase())))
    readonly property var cards: choosing !== "" ? library : list ? list.items.map(s => LiveEngine.library.find(i => i.still === s) || {
            "id": s,
            "title": Wallpapers.nameOf(s),
            "still": s,
            "preview": "",
            "source": s
        }) : []

    function focusSearch() {
        if (choosing !== "")
            search.input.forceActiveFocus();
    }
    onVisibleChanged: {
        choosing = "";
        dropping = false;
    }
    onListChanged: dropping = false
    onChoosingChanged: {
        search.text = "";
        filter = "";
        grid.positionViewAtBeginning();
    }
    function choose(ref) {
        if (choosing === "music")
            LiveShow.setMusicRef(ref);
        else if (choosing !== "")
            LiveShow.setPart(Number(choosing), {
                "ref": ref
            });
        choosing = "";
    }
    function pick(item) {
        if (choosing === "list") {
            const id = list.id;
            LiveShow.take(item, still => LiveShow.toggleItem(id, still));
        } else {
            const now = choosing;
            LiveShow.take(item, still => {
                if (root.choosing === now)
                    root.choose(still);
            });
        }
    }
    function onOff(yes) {
        return yes ? I18n.t(": вкл", ": on") : I18n.t(": выкл", ": off");
    }
    function everyName(m) {
        return m === 0 ? I18n.t("С новой песней", "With a new song") : m < 60 ? m + I18n.t(" мин", " min") : m / 60 + I18n.t(" ч", " h");
    }

    // ---- the playlists ----
    PxBox {
        id: side
        anchors {
            left: parent.left
            top: parent.top
            topMargin: root.inset
            bottom: parent.bottom
        }
        width: root.u * 84
        sunken: !root.serp
        flat: root.serp
        outline: !root.serp
        color: root.serp ? Qt.rgba(Theme.sunken.r, Theme.sunken.g, Theme.sunken.b, 0.55) : Theme.sunken
        ListView {
            id: names
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                bottom: add.top
                margins: root.u * 3
            }
            clip: true
            spacing: root.u * 2
            boundsBehavior: Flickable.StopAtBounds
            model: LiveShow.lists
            delegate: PxButton {
                required property var modelData
                width: names.width
                maxWidth: names.width
                compact: true
                leadingContent: true
                icon: LiveShow.playingList && LiveShow.playingList.id === modelData.id ? "play" : "layers"
                text: modelData.name + " · " + modelData.items.length
                checked: root.choosing !== "music" && !!root.list && root.list.id === modelData.id
                onClicked: {
                    root.choosing = "";
                    root.listId = modelData.id;
                }
            }
        }
        PxButton {
            id: add
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                margins: root.u * 3
            }
            compact: true
            icon: "plus"
            text: I18n.t("Новый плейлист", "New playlist")
            onClicked: {
                root.listId = LiveShow.addList("");
                root.choosing = "list";
            }
        }
    }

    // ---- the middle: the playlist, or what there is to choose from ----
    Column {
        id: head
        anchors {
            left: side.right
            right: panel.left
            top: parent.top
            topMargin: root.inset
            leftMargin: root.u * 4
            rightMargin: root.u * 4
        }
        spacing: root.u * 2
        Flow {
            visible: root.choosing === "" && !!root.list
            width: parent.width
            spacing: root.u * 2
            PxField {
                id: name
                width: root.u * 74
                placeholder: I18n.t("Название", "Name")
                text: root.list ? root.list.name : ""
                onEditingFinished: {
                    const t = text.trim();
                    if (root.list && t && t !== root.list.name)
                        LiveShow.setList(root.list.id, {
                            "name": t.slice(0, 60)
                        });
                }
            }
            PxButton {
                compact: true
                icon: "plus"
                text: I18n.t("Добавить обои", "Add wallpapers")
                onClicked: root.choosing = "list"
            }
            PxButton {
                readonly property bool up: LiveShow.mode === "list" && !!root.list && LiveShow.listId === root.list.id
                compact: true
                accent: !up
                icon: up ? "pause" : "play"
                enabled: up || (!!root.list && root.list.items.length > 0)
                text: up ? I18n.t("Выключить", "Turn off") : I18n.t("Включить", "Play")
                onClicked: up ? LiveShow.stop() : LiveShow.playList(root.list.id)
            }
            PxButton {
                compact: true
                icon: "trash"
                danger: root.dropping
                text: root.dropping ? I18n.t("Точно удалить?", "Really delete?") : ""
                onClicked: {
                    if (!root.dropping) {
                        root.dropping = true;
                        return;
                    }
                    LiveShow.removeList(root.list.id);
                }
            }
        }
        Flow {
            visible: root.choosing === "" && !!root.list
            width: parent.width
            spacing: root.u * 2
            Repeater {
                model: [5, 15, 30, 60, 180, 0]
                PxButton {
                    required property int modelData
                    compact: true
                    icon: modelData === 0 ? "music" : ""
                    text: root.everyName(modelData)
                    checked: !!root.list && root.list.every === modelData
                    onClicked: LiveShow.setList(root.list.id, {
                        "every": modelData
                    })
                }
            }
            PxButton {
                compact: true
                icon: "refresh"
                text: I18n.t("Вперемешку", "Shuffle")
                checked: !!root.list && root.list.shuffle
                onClicked: LiveShow.setList(root.list.id, {
                    "shuffle": !root.list.shuffle
                })
            }
        }
        PxText {
            visible: root.choosing !== ""
            width: parent.width
            elide: Text.ElideRight
            font.bold: true
            textFormat: Text.PlainText
            text: root.choosing === "list" ? I18n.t("Что добавить в «", "What goes into «") + (root.list ? root.list.name : "") + "»" : root.choosing === "music" ? I18n.t("Что показывать, пока играет музыка", "What to show while music plays") : root.choosing !== "" ? LiveShow.partNames[Number(root.choosing)] + I18n.t(": что показывать", ": what to show") : ""
        }
        Flow {
            visible: root.choosing !== ""
            width: parent.width
            spacing: root.u * 2
            PxButton {
                compact: true
                accent: root.choosing === "list"
                icon: root.choosing === "list" ? "check" : "arrowLeft"
                text: root.choosing === "list" ? I18n.t("Готово", "Done") : I18n.t("Назад", "Back")
                onClicked: root.choosing = ""
            }
            PxField {
                id: search
                width: root.u * 64
                icon: "search"
                placeholder: I18n.t("Поиск (/)", "Search (/)")
                onEdited: root.filter = text
            }
            PxButton {
                visible: root.choosing !== "list"
                compact: true
                icon: "image"
                text: I18n.t("Мои обои", "My wallpaper")
                checked: root.chosen === ""
                onClicked: root.choose("")
            }
            Repeater {
                model: root.choosing !== "list" ? LiveShow.lists.filter(l => l.items.length) : []
                PxButton {
                    required property var modelData
                    compact: true
                    icon: "layers"
                    maxWidth: root.u * 80
                    text: modelData.name
                    checked: root.chosen === "list:" + modelData.id
                    onClicked: root.choose("list:" + modelData.id)
                }
            }
        }
        PxText {
            visible: text !== ""
            width: parent.width
            wrapMode: Text.Wrap
            kind: "tiny"
            color: Theme.danger
            text: LiveShow.error ? LiveEngine.errorText(LiveShow.error) : ""
        }
    }
    GridView {
        id: grid
        readonly property int cols: Math.max(3, Math.floor(width / (root.u * 92)))
        anchors {
            left: side.right
            right: panel.left
            leftMargin: root.u * 4
            rightMargin: root.u * 4
            top: head.bottom
            topMargin: root.u * 3
            bottom: parent.bottom
        }
        clip: true
        cellWidth: Math.floor(width / cols)
        cellHeight: Math.round(cellWidth * 9 / 16)
        cacheBuffer: cellHeight
        boundsBehavior: Flickable.StopAtBounds
        model: root.cards
        delegate: Item {
            id: card
            required property var modelData
            required property int index
            readonly property bool inList: root.choosing === "list" && !!root.list && modelData.still !== "" && root.list.items.includes(modelData.still)
            readonly property bool picked: inList || (root.choosing !== "" && root.choosing !== "list" && modelData.still !== "" && root.chosen === modelData.still)
            readonly property bool up: root.choosing === "" && LiveShow.wall !== "" && LiveShow.wall === modelData.still
            readonly property bool making: LiveShow.making.includes(modelData.source)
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
                    readonly property string file: card.modelData.preview || card.modelData.still
                    source: file ? "file://" + file.split("/").map(encodeURIComponent).join("/") : ""
                    sourceSize: Qt.size(320, 180)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    opacity: card.making ? 0.4 : 1
                }
                Rectangle {
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                        margins: 1
                    }
                    height: root.u * 9
                    color: Qt.alpha(Theme.desk, 0.84)
                    PxText {
                        anchors {
                            fill: parent
                            leftMargin: root.u * 2
                            rightMargin: root.u * 2
                        }
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        kind: "tiny"
                        textFormat: Text.PlainText
                        color: card.picked || card.up ? root.line : Theme.text
                        text: (card.making ? I18n.t("Готовлю… ", "Preparing… ") : card.picked ? "✓ " : card.up ? "● " : root.choosing === "" ? card.index + 1 + ". " : "") + card.modelData.title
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
                cursorShape: root.choosing !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: if (root.choosing !== "")
                    root.pick(card.modelData)
                // its place in the playlist, and out of it
                Row {
                    visible: root.choosing === "" && hover.containsMouse
                    anchors {
                        right: parent.right
                        top: parent.top
                        margins: root.u * 3
                    }
                    spacing: root.u
                    PxButton {
                        compact: true
                        icon: "arrowLeft"
                        enabled: card.index > 0
                        onClicked: LiveShow.moveItem(root.list.id, card.index, card.index - 1)
                    }
                    PxButton {
                        compact: true
                        icon: "arrowRight"
                        enabled: card.index < root.cards.length - 1
                        onClicked: LiveShow.moveItem(root.list.id, card.index, card.index + 1)
                    }
                    PxButton {
                        compact: true
                        icon: "close"
                        onClicked: LiveShow.toggleItem(root.list.id, card.modelData.still)
                    }
                }
            }
        }
        WheelHandler {
            acceptedDevices: PointerDevice.AllDevices
            onWheel: e => grid.contentY = Math.max(grid.originY, Math.min(grid.originY + Math.max(0, grid.contentHeight - grid.height), grid.contentY - e.angleDelta.y))
        }
    }
    PxText {
        anchors.centerIn: grid
        visible: root.cards.length === 0
        width: Math.min(grid.width - root.u * 12, root.u * 190)
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        dim: true
        text: root.choosing !== "" ? I18n.t("Ничего не нашлось", "Nothing found") : root.list ? I18n.t("Здесь пока пусто. Нажми «Добавить обои».", "Empty so far. Press «Add wallpapers».") : I18n.t("Плейлист меняет живые обои сам: по времени или с каждой новой песней.\n\nСправа можно выбрать обои для утра, дня, вечера и ночи.", "A playlist changes live wallpapers by itself: every so often or with every new song.\n\nOn the right, pick wallpapers for the morning, the day, the evening and the night.")
    }

    // ---- when what is shown ----
    component Target: PxButton {
        property string ref: ""
        property string slot: ""
        width: parent ? parent.width : 0
        maxWidth: width
        compact: true
        leadingContent: true
        icon: ref === "" ? "image" : ref.startsWith("list:") ? "layers" : "play"
        text: LiveShow.nameOf(ref)
        checked: root.choosing === slot
        onClicked: root.choosing = root.choosing === slot ? "" : slot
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
            id: when
            anchors.fill: parent
            anchors.margins: root.u * 4
            clip: true
            contentHeight: col.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: col
                width: parent.width
                spacing: root.u * 3
                PxText {
                    visible: text !== ""
                    width: parent.width
                    wrapMode: Text.Wrap
                    kind: "tiny"
                    textFormat: Text.PlainText
                    color: LiveEngine.blocked && LiveEngine.foreign ? Theme.danger : Theme.text
                    text: LiveEngine.blocked && LiveEngine.foreign ? I18n.t("Запущена отдельная программа Frame Rust: закрой её, и обои пойдут.", "The separate Frame Rust app is running: quit it and the wallpapers will play.") : LiveShow.wall ? I18n.t("Сейчас: ", "Now: ") + Wallpapers.nameOf(LiveShow.wall) : ""
                }
                Row {
                    visible: !!LiveShow.playingList && LiveShow.playingList.items.length > 1
                    spacing: root.u * 2
                    PxButton {
                        compact: true
                        icon: "prev"
                        onClicked: LiveShow.next(-1)
                    }
                    PxButton {
                        compact: true
                        icon: "next"
                        text: I18n.t("Следующие", "Next")
                        onClicked: LiveShow.next()
                    }
                }
                PxButton {
                    width: parent.width
                    compact: true
                    leadingContent: true
                    icon: "clock"
                    text: I18n.t("По времени суток", "By the time of day") + root.onOff(LiveShow.mode === "day")
                    checked: LiveShow.mode === "day"
                    onClicked: LiveShow.mode === "day" ? LiveShow.stop() : LiveShow.playDay()
                }
                Repeater {
                    model: 4
                    Column {
                        id: part
                        required property int index
                        readonly property var it: LiveShow.day[index]
                        width: col.width
                        spacing: root.u
                        Item {
                            width: parent.width
                            height: minus.implicitHeight
                            PxText {
                                anchors.verticalCenter: parent.verticalCenter
                                color: LiveShow.mode === "day" && LiveShow.part === part.index ? root.line : Theme.text
                                text: (LiveShow.mode === "day" && LiveShow.part === part.index ? "● " : "") + LiveShow.partNames[part.index]
                            }
                            Row {
                                anchors.right: parent.right
                                spacing: root.u
                                PxButton {
                                    id: minus
                                    compact: true
                                    icon: "minus"
                                    onClicked: LiveShow.setPart(part.index, {
                                        "from": (part.it.from + 23) % 24
                                    })
                                }
                                PxText {
                                    width: root.u * 26
                                    anchors.verticalCenter: parent.verticalCenter
                                    horizontalAlignment: Text.AlignHCenter
                                    text: I18n.t("с ", "from ") + part.it.from + ":00"
                                }
                                PxButton {
                                    compact: true
                                    icon: "plus"
                                    onClicked: LiveShow.setPart(part.index, {
                                        "from": (part.it.from + 1) % 24
                                    })
                                }
                            }
                        }
                        Target {
                            ref: part.it.ref
                            slot: String(part.index)
                        }
                    }
                }
                PxButton {
                    width: parent.width
                    compact: true
                    leadingContent: true
                    icon: "music"
                    text: I18n.t("Пока играет музыка", "While music plays") + root.onOff(LiveShow.music)
                    checked: LiveShow.music
                    onClicked: {
                        LiveShow.setMusic(!LiveShow.music);
                        if (LiveShow.music && !LiveShow.musicRef)
                            root.choosing = "music";
                    }
                }
                Target {
                    ref: LiveShow.musicRef
                    slot: "music"
                }
                PxText {
                    width: parent.width
                    wrapMode: Text.Wrap
                    kind: "tiny"
                    dim: true
                    text: I18n.t("Твои обычные обои не пропадают: выключишь, и они вернутся. Если поставить другие обои руками, плейлист и время суток выключатся.", "Your own wallpaper is not lost: turn this off and it is back. Putting another one up by hand turns the playlist and the time of day off.")
                }
            }
            WheelHandler {
                acceptedDevices: PointerDevice.AllDevices
                onWheel: e => when.contentY = Math.max(0, Math.min(Math.max(0, when.contentHeight - when.height), when.contentY - e.angleDelta.y))
            }
        }
    }
}

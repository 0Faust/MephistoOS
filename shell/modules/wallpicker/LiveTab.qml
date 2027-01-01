pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets

// «Живые» in the wallpaper picker (WallPickerWindow): the live wallpapers there are
// (services/LiveEngine: Steam Workshop, Wallpaper Engine's own, videos), and on the right the
// picked one with its sound and where it goes. Cards stand still: forty moving previews would make
// the sheet stutter. Only «Поставить» starts an engine.
Item {
    id: root

    readonly property int u: Theme.u
    readonly property bool serp: Theme.smooth && !Theme.hell
    property string filter: ""
    property string kind: ""            // "" | scene | video | web | music (moves to what plays)
    property string pickedId: ""
    property string note: ""            // why the last one did not go up
    property bool asking: false         // Frame Rust runs: may it be quit?
    property bool dropping: false       // may the picked one be deleted?
    readonly property string removal: LiveEngine.removal(item)
    readonly property bool online: LiveSources.isOnline(LiveSources.source)
    readonly property bool shows: LiveSources.source === "shows"    // playlists and the time of day
    readonly property bool mine: !online && !shows
    readonly property LiveShows showsPage: showsLoader.item as LiveShows
    readonly property LiveFind find: findLoader.item as LiveFind
    readonly property bool typing: search.input.activeFocus || (find !== null && find.typing) || (showsPage !== null && showsPage.typing)
    property string wanted: ""          // just downloaded: put up as soon as the library has it
    readonly property var list: LiveEngine.library.filter(i => (!kind || (kind === "music" ? i.music : i.type === kind)) && (!filter || i.title.toLowerCase().includes(filter.toLowerCase())))
    readonly property var item: LiveEngine.library.find(i => i.id === pickedId) || null
    readonly property int cols: online && find ? find.cols : shows && showsPage ? showsPage.cols : grid.cols
    readonly property bool busy: LiveEngine.preparing !== ""
    readonly property string problem: {
        if (!LiveEngine.engineFound)
            return LiveEngine.errorText("noengine");
        if (note)
            return LiveEngine.errorText(note);
        if (!item)
            return "";
        if (!item.playable)
            return LiveEngine.errorText(item.reason);
        const e = item.still ? LiveEngine.errorOf(item.still) : "";
        return e ? LiveEngine.errorText(e) : "";
    }

    readonly property bool tunes: !!item && item.type === "music"
    function kindName(k) {
        return k === "video" ? I18n.t("видео", "video") : k === "web" ? I18n.t("веб", "web") : k === "music" ? I18n.t("музыка", "music") : I18n.t("сцена", "scene");
    }
    function focusSearch() {
        if (online)
            return find?.focusSearch();
        if (shows)
            return showsPage?.focusSearch();
        search.input.forceActiveFocus();
    }
    function pick(i) {
        pickedId = i.id;
        note = "";
        asking = false;
        dropping = false;
    }
    // Delete asks first, the second time it does it
    function askRemove() {
        if (!mine || !removal || LiveEngine.removing)
            return;
        asking = false;
        if (!dropping) {
            dropping = true;
            return;
        }
        dropping = false;
        if (removal === "steam")
            return LiveEngine.unsubscribe(item);
        LiveEngine.remove(item, error => root.note = error);
    }
    function step(delta) {
        if (online)
            return find?.step(delta);
        if (shows || !list.length)
            return;
        const at = list.findIndex(i => i.id === pickedId);
        const next = at < 0 ? 0 : Math.max(0, Math.min(list.length - 1, at + delta));
        pick(list[next]);
        grid.positionViewAtIndex(next, GridView.Contain);
    }
    function put() {
        if (online)
            return find?.go();
        if (shows || !item || !item.playable || busy || !LiveEngine.engineFound)
            return;
        const f = LiveEngine.foreign;
        if (f && (f.running || f.autostart)) {
            dropping = false;
            asking = true;
            return;
        }
        putSource(item.source);
    }
    function putSource(source) {
        note = "";
        LiveEngine.prepare(source, WallPicker.screenName, (made, error) => {
            if (!made) {
                root.note = error;
                return;
            }
            const names = Object.assign({}, Wallpapers.liveNames);
            names[made.still] = made.title;
            Wallpapers.liveNames = names;
            LiveEngine.retry();
            Config.wallpaper.enginePaused = false;
            WallPicker.apply(made.still);
        });
    }
    onVisibleChanged: if (visible)
        look()
    function look() {
        LiveEngine.refresh();
        pickCurrent();
    }
    // the window is kept a while after it closes: opened again, the tab was visible all along
    Connections {
        target: WallPicker
        function onOpenChanged() {
            if (!root.visible)
                return;
            root.asking = false;
            root.dropping = false;
            root.note = "";
            root.pickedId = "";
            if (WallPicker.open)
                root.look();
        }
    }
    // one from the internet that is on the disk now: among the owner's own, and up
    function putWanted(id) {
        LiveSources.source = "mine";
        kind = "";
        search.text = "";
        filter = "";
        wanted = id;
        takeWanted();
        if (wanted)
            LiveEngine.refresh();
    }
    function takeWanted() {
        const got = wanted ? LiveEngine.library.find(i => i.id === wanted) : null;
        if (!got)
            return;
        wanted = "";
        pick(got);
        put();
    }
    Connections {
        target: LiveSources
        function onDownloaded(id) {
            if (root.visible && root.online && WallPicker.open)
                root.putWanted(id);
        }
    }
    // the one that is up, once the library is read
    function pickCurrent() {
        const now = pickedId ? null : LiveEngine.itemOf(WallPicker.current);
        if (now)
            pickedId = now.id;
    }
    Connections {
        target: LiveEngine
        function onLibraryChanged() {
            root.takeWanted();
            root.pickCurrent();
        }
    }
    Component.onCompleted: {
        if (visible)
            LiveEngine.refresh();
        takeAdded();
    }
    function takeAdded() {
        if (WallPicker.liveAdded)
            pickedId = WallPicker.liveAdded;
        note = WallPicker.liveNote;
        WallPicker.liveAdded = "";
        WallPicker.liveNote = "";
    }
    Connections {
        target: WallPicker
        function onLiveAddedChanged() {
            if (WallPicker.liveAdded)
                root.takeAdded();
        }
        function onLiveNoteChanged() {
            if (WallPicker.liveNote)
                root.takeAdded();
        }
    }

    Row {
        id: sources
        spacing: root.u * 2
        Repeater {
            model: [["mine", I18n.t("Мои", "Mine")], ["shows", I18n.t("Плейлисты и время", "Playlists and time")], ["steam", I18n.t("Мастерская Steam", "Steam Workshop")], ["motionbgs", "MotionBGS"], ["youtube", "YouTube"]]
            PxButton {
                required property var modelData
                compact: true
                text: modelData[1]
                checked: LiveSources.source === modelData[0]
                onClicked: LiveSources.source = modelData[0]
            }
        }
    }
    // built when a source on the internet is first looked at
    Loader {
        id: findLoader
        anchors.fill: parent
        active: root.online || item !== null
        visible: root.online
        sourceComponent: LiveFind {
            visible: root.online
            inset: sources.height + root.u * 3
            onPut: id => root.putWanted(id)
        }
    }
    Loader {
        id: showsLoader
        anchors.fill: parent
        active: root.shows || item !== null
        visible: root.shows
        sourceComponent: LiveShows {
            visible: root.shows
            inset: sources.height + root.u * 3
        }
    }

    Row {
        id: bar
        visible: root.mine
        anchors {
            top: sources.bottom
            topMargin: root.u * 3
        }
        spacing: root.u * 2
        PxField {
            id: search
            width: root.u * 78
            icon: "search"
            placeholder: I18n.t("Поиск (/)", "Search (/)")
            onEdited: root.filter = text
        }
        Repeater {
            model: [["", I18n.t("Все", "All")], ["scene", I18n.t("Сцены", "Scenes")], ["video", I18n.t("Видео", "Video")], ["web", I18n.t("Веб", "Web")], ["music", I18n.t("Под музыку", "To music")]]
            PxButton {
                required property var modelData
                compact: true
                text: modelData[1]
                checked: root.kind === modelData[0]
                onClicked: root.kind = modelData[0]
            }
        }
        PxButton {
            compact: true
            icon: "plus"
            text: I18n.t("Своё видео", "Own video")
            enabled: !root.busy
            onClicked: WallPicker.addLiveVideo()
        }
    }

    GridView {
        id: grid
        visible: root.mine
        readonly property int cols: Math.max(3, Math.floor(width / (root.u * 92)))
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
        cacheBuffer: cellHeight
        boundsBehavior: Flickable.StopAtBounds
        model: root.list
        delegate: Item {
            id: card
            required property var modelData
            readonly property bool picked: root.pickedId === modelData.id
            readonly property bool up: modelData.still !== "" && LiveEngine.playing(modelData.still)
            readonly property color line: Theme.relic ? Theme.relicGold : Theme.accent
            width: grid.cellWidth
            height: grid.cellHeight
            opacity: modelData.playable ? 1 : 0.45
            PxBox {
                anchors.fill: parent
                anchors.margins: root.u
                sunken: !root.serp
                flat: root.serp
                outline: !root.serp
                color: Theme.sunken
                edgeColor: card.picked || hover.containsMouse ? card.line : Theme.edge
                Image {
                    anchors.fill: parent
                    anchors.margins: 1
                    // the Workshop's own small picture; an own video has none: its still
                    readonly property string file: card.modelData.preview || card.modelData.still
                    source: file ? "file://" + file.split("/").map(encodeURIComponent).join("/") : ""
                    sourceSize: Qt.size(320, 180)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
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
                        color: card.up ? card.line : Theme.text
                        text: (card.up ? "● " : "") + card.modelData.title
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    color: "transparent"
                    border.width: card.picked ? root.u * 2 : hover.containsMouse ? root.u : 0
                    border.color: card.line
                }
            }
            MouseArea {
                id: hover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.forceActiveFocus(); // out of the search field, for the arrows
                    root.pick(card.modelData);
                }
                onDoubleClicked: root.put()
            }
        }
        WheelHandler {
            acceptedDevices: PointerDevice.AllDevices
            onWheel: e => grid.contentY = Math.max(grid.originY, Math.min(grid.originY + Math.max(0, grid.contentHeight - grid.height), grid.contentY - e.angleDelta.y))
        }
    }
    PxText {
        anchors.centerIn: grid
        visible: root.mine && root.list.length === 0
        width: Math.min(grid.width - root.u * 12, root.u * 200)
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        dim: true
        text: !LiveEngine.loaded ? I18n.t("Смотрю, что есть…", "Looking…") : LiveEngine.library.length ? I18n.t("Ничего не нашлось", "Nothing found") : I18n.t("Живых обоев пока нет.\n\nНайди их в Мастерской Steam или на MotionBGS (кнопки сверху) или добавь своё видео.", "No live wallpapers yet.\n\nFind some in the Steam Workshop or on MotionBGS (the buttons above) or add a video of your own.")
    }

    PxBox {
        id: panel
        visible: root.mine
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
                PxText {
                    width: parent.width
                    elide: Text.ElideRight
                    font.bold: true
                    textFormat: Text.PlainText
                    text: root.item ? root.item.title : ""
                }
                Image {
                    width: parent.width
                    height: Math.round(width * 9 / 16)
                    readonly property string file: root.item ? root.item.still || root.item.preview : ""
                    source: file ? "file://" + file.split("/").map(encodeURIComponent).join("/") : ""
                    sourceSize: Qt.size(640, 360)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
                PxText {
                    visible: text !== ""
                    width: parent.width
                    wrapMode: Text.Wrap
                    kind: "tiny"
                    textFormat: Text.PlainText
                    color: Theme.danger
                    text: root.problem
                }
                PxText {
                    width: parent.width
                    kind: "tiny"
                    dim: true
                    text: root.item ? root.kindName(root.item.type) + (root.item.music && root.item.type !== "music" ? I18n.t(" · слышит музыку", " · hears music") : "") + " · " + Config.wallpaper.engineFps + I18n.t(" кадров/с", " fps") + (root.item.still && LiveEngine.playing(root.item.still) ? I18n.t(" · играет", " · playing") : "") : ""
                }
                // what is playing: the engine draws it, and this is how
                PxText {
                    visible: root.tunes
                    width: parent.width
                    wrapMode: Text.Wrap
                    kind: "tiny"
                    text: I18n.t("Обложка, название и спектр того, что играет на компьютере.", "The cover, the title and the spectrum of what the computer plays.")
                }
                Flow {
                    visible: root.tunes
                    width: parent.width
                    spacing: root.u * 2
                    Repeater {
                        model: [["bars", I18n.t("Столбики", "Bars")], ["mirror", I18n.t("Зеркало", "Mirror")], ["off", I18n.t("Без спектра", "No spectrum")]]
                        PxButton {
                            required property var modelData
                            compact: true
                            text: modelData[1]
                            checked: Config.wallpaper.engineViz === modelData[0]
                            onClicked: Config.wallpaper.engineViz = modelData[0]
                        }
                    }
                }
                Flow {
                    visible: root.tunes
                    width: parent.width
                    spacing: root.u * 2
                    Repeater {
                        model: [["blur", I18n.t("Фон из обложки", "The cover behind")], ["gradient", I18n.t("Переливы", "Gradient")], ["minimal", I18n.t("Тёмный", "Dark")]]
                        PxButton {
                            required property var modelData
                            compact: true
                            text: modelData[1]
                            checked: Config.wallpaper.engineBackdrop === modelData[0]
                            onClicked: Config.wallpaper.engineBackdrop = modelData[0]
                        }
                    }
                }
                Row {
                    spacing: root.u * 2
                    PxButton {
                        compact: true
                        visible: !root.tunes
                        icon: Config.wallpaper.engineMuted ? "speakerMute" : "speaker"
                        text: Config.wallpaper.engineMuted ? I18n.t("Без звука", "Muted") : I18n.t("Со звуком", "Sound on")
                        checked: !Config.wallpaper.engineMuted
                        onClicked: Config.wallpaper.engineMuted = !Config.wallpaper.engineMuted
                    }
                    PxButton {
                        compact: true
                        visible: LiveEngine.mode
                        icon: Config.wallpaper.enginePaused ? "play" : "pause"
                        text: Config.wallpaper.enginePaused ? I18n.t("Дальше", "Resume") : I18n.t("Пауза", "Pause")
                        onClicked: Config.wallpaper.enginePaused = !Config.wallpaper.enginePaused
                    }
                }
                PxSlider {
                    visible: !Config.wallpaper.engineMuted && !root.tunes
                    width: parent.width
                    from: 0
                    to: 100
                    stepSize: 5
                    suffix: " %"
                    value: Config.wallpaper.engineVolume
                    onMoved: v => Config.wallpaper.engineVolume = Math.round(v)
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
                visible: root.asking
                width: parent.width
                wrapMode: Text.Wrap
                kind: "tiny"
                text: I18n.t("Отдельная программа Frame Rust тоже показывает обои и запускается при входе. Закрыть её и убрать из автозапуска? Сама программа и скачанное останутся.", "The separate Frame Rust app shows wallpapers too and starts at login. Quit it and take it out of the login start? The app and its downloads stay.")
            }
            PxButton {
                visible: root.asking
                width: parent.width
                accent: true
                text: I18n.t("Закрыть её и поставить", "Quit it and put up")
                onClicked: {
                    root.asking = false;
                    const source = root.item.source;
                    LiveEngine.release(() => root.putSource(source));
                }
            }
            PxButton {
                visible: root.asking
                width: parent.width
                text: I18n.t("Отмена", "Cancel")
                onClicked: root.asking = false
            }
            PxText {
                visible: root.dropping
                width: parent.width
                wrapMode: Text.Wrap
                kind: "tiny"
                text: root.removal === "steam" ? I18n.t("Файлы этих обоев хранит Steam. Откроется их страница: нажми там «Отписаться», и они исчезнут с диска и отсюда.", "Steam keeps this wallpaper's files. Its page will open: press Unsubscribe there and it is gone from the disk and from here.") : root.removal === "trash" ? I18n.t("Видео уйдёт в корзину, его можно будет вернуть.", "The video goes to the trash and can be restored.") : root.item && root.item.reason === "gone" ? I18n.t("Файлов уже нет, останется убрать обои из списка.", "The files are already gone; this takes it off the list.") : I18n.t("Обои пропадут из списка. Само видео останется там, где лежит.", "It leaves the list. The video itself stays where it is.")
            }
            PxButton {
                visible: root.dropping
                width: parent.width
                danger: true
                icon: root.removal === "steam" ? "" : "trash"
                text: root.removal === "steam" ? I18n.t("Открыть в Steam", "Open in Steam") : root.removal === "trash" ? I18n.t("В корзину", "To the trash") : I18n.t("Убрать из списка", "Take off the list")
                onClicked: root.askRemove()
            }
            PxButton {
                visible: root.dropping
                width: parent.width
                text: I18n.t("Отмена", "Cancel")
                onClicked: root.dropping = false
            }
            PxButton {
                visible: !root.asking && !root.dropping && root.removal !== ""
                width: parent.width
                icon: "trash"
                enabled: !LiveEngine.removing && !root.busy
                text: I18n.t("Удалить", "Delete")
                onClicked: root.askRemove()
            }
            // into the playlist opened last
            PxButton {
                readonly property var list: LiveShow.listOf(root.showsPage?.listId ?? "") || LiveShow.lists[0] || null
                readonly property bool inside: !!list && !!root.item && root.item.still !== "" && list.items.includes(root.item.still)
                visible: !root.asking && !root.dropping && !!root.item && root.item.playable
                width: parent.width
                maxWidth: width
                icon: inside ? "check" : "layers"
                enabled: !root.busy
                text: !list ? I18n.t("В плейлист", "Into a playlist") : inside ? I18n.t("Есть в «", "In «") + list.name + "»" : I18n.t("В «", "Into «") + list.name + "»"
                onClicked: {
                    const id = list ? list.id : LiveShow.addList("");
                    LiveShow.take(root.item, still => LiveShow.toggleItem(id, still));
                }
            }
            PxButton {
                visible: !root.asking && !root.dropping
                width: parent.width
                accent: true
                icon: "check"
                enabled: !!root.item && root.item.playable && !root.busy && LiveEngine.engineFound
                text: root.busy ? I18n.t("Готовлю…", "Preparing…") : root.item && root.item.still && LiveEngine.errorOf(root.item.still) ? I18n.t("Повторить", "Try again") : I18n.t("Поставить", "Put up") + "  ⏎"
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
            text: root.problem || I18n.t("Выбери обои: здесь их звук и куда поставить.\n\nДвойной клик ставит сразу.", "Pick a wallpaper: its sound and where it goes are here.\n\nDouble-click puts it up at once.")
        }
    }
}

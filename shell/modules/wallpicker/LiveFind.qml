pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.widgets

// «Живые» → «Мастерская Steam» / «MotionBGS» / «YouTube» (LiveTab): what services/LiveSources found, and on the
// right the picked one with how to get it. A Workshop one opens in Steam, where the owner presses
// «Подписаться»; a MotionBGS or YouTube video is downloaded here. One that is on the disk is put up by LiveTab.
Item {
    id: root

    property real inset: 0              // the row of sources above
    signal put(string id)               // it is among the owner's own under this id

    readonly property int u: Theme.u
    readonly property bool serp: Theme.smooth && !Theme.hell
    readonly property color line: Theme.relic ? Theme.relicGold : Theme.accent
    readonly property bool steam: LiveSources.source === "steam"
    readonly property bool youtube: LiveSources.source === "youtube"
    readonly property bool typing: search.input.activeFocus
    readonly property alias cols: grid.cols
    property string pickedId: ""
    readonly property var item: LiveSources.items.find(i => i.id === pickedId) || null
    readonly property string own: LiveEngine.library.length ? LiveSources.ownId(item) : ""
    readonly property bool getting: !!item && !!LiveSources.getting && LiveSources.getting.id === item.id
    readonly property bool waiting: !!item && !!LiveSources.waiting[item.id]

    function focusSearch() {
        search.input.forceActiveFocus();
    }
    function step(delta) {
        const all = LiveSources.items;
        if (!all.length)
            return;
        const at = all.findIndex(i => i.id === pickedId);
        const next = at < 0 ? 0 : Math.max(0, Math.min(all.length - 1, at + delta));
        pickedId = all[next].id;
        grid.positionViewAtIndex(next, GridView.Contain);
    }
    // the big button
    function go() {
        if (!item)
            return;
        if (own)
            put(own);
        else if (steam) {
            if (LiveSources.engine)
                LiveSources.openInSteam(item);
        } else if (!LiveSources.getting)
            LiveSources.get(item, (youtube || item.picture === "4K") && Screen.width * Screen.devicePixelRatio > 1920);
    }
    function ask() {
        typed.stop();
        LiveSources.query = search.text.trim();
        LiveSources.search(LiveSources.error !== "");
    }
    function look() {
        if (!visible)
            return;
        if (search.text.trim() !== LiveSources.query)
            search.text = LiveSources.query;
        LiveSources.search(false);
    }
    function toolHelps(error) {
        return youtube && (error === "notool" || error === "oldtool");
    }
    function megabytes(n) {
        return n < 1e6 ? "<1" + I18n.t(" МБ", " MB") : Math.round(n / 1e6) + I18n.t(" МБ", " MB");
    }
    onVisibleChanged: look()
    Component.onCompleted: look()
    Connections {
        target: LiveSources
        function onSourceChanged() {
            root.pickedId = "";
            root.look();
        }
        function onKindChanged() {
            root.look();
        }
    }
    Timer {
        id: typed
        interval: 700
        onTriggered: root.ask()
    }

    Row {
        id: bar
        y: root.inset
        spacing: root.u * 2
        PxField {
            id: search
            width: root.u * 110
            icon: "search"
            placeholder: root.steam ? I18n.t("Искать в Мастерской (/)", "Search the Workshop (/)") : root.youtube ? I18n.t("Поиск или ссылка на видео (/)", "Search or a video link (/)") : I18n.t("Искать, лучше по-английски (/)", "Search (/)")
            onEdited: typed.restart()
            onAccepted: root.ask()
        }
        Repeater {
            model: root.steam ? [["", I18n.t("Все", "All")], ["scene", I18n.t("Сцены", "Scenes")], ["video", I18n.t("Видео", "Video")], ["web", I18n.t("Веб", "Web")]] : []
            PxButton {
                required property var modelData
                compact: true
                text: modelData[1]
                checked: LiveSources.kind === modelData[0]
                onClicked: LiveSources.kind = modelData[0]
            }
        }
    }

    GridView {
        id: grid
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
        // by number, not by object: a new page does not make the cards above it again
        model: LiveSources.items.length
        onContentYChanged: if (contentHeight > height && contentY - originY > contentHeight - height * 2)
            LiveSources.more()
        delegate: Item {
            id: card
            required property int index
            readonly property var it: LiveSources.items[index] || ({
                    "id": "",
                    "title": ""
                })
            readonly property bool picked: it.id !== "" && root.pickedId === it.id
            readonly property bool have: LiveEngine.library.length > 0 && it.id !== "" && LiveSources.ownId(it) !== ""
            readonly property bool coming: !!LiveSources.waiting[it.id] || (!!LiveSources.getting && LiveSources.getting.id === it.id)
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
                    readonly property string file: LiveSources.thumbs[card.it.id] || ""
                    source: file ? "file://" + file : ""
                    sourceSize: Qt.size(320, 180)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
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
                        color: card.have ? root.line : Theme.text
                        text: (card.have ? "✓ " : card.coming ? "↓ " : "") + card.it.title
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
                    root.forceActiveFocus(); // out of the search field, for the arrows
                    root.pickedId = card.it.id;
                }
                onDoubleClicked: root.go()
            }
        }
        WheelHandler {
            acceptedDevices: PointerDevice.AllDevices
            onWheel: e => grid.contentY = Math.max(grid.originY, Math.min(grid.originY + Math.max(0, grid.contentHeight - grid.height), grid.contentY - e.angleDelta.y))
        }
    }
    Column {
        anchors.centerIn: grid
        visible: LiveSources.items.length === 0
        width: Math.min(grid.width - root.u * 12, root.u * 200)
        spacing: root.u * 4
        PxText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            dim: true
            text: LiveSources.tooling ? I18n.t("Скачиваю yt-dlp…", "Downloading yt-dlp…") : LiveSources.toolError ? LiveSources.errorText(LiveSources.toolError) : LiveSources.error ? LiveSources.errorText(LiveSources.error) : LiveSources.loading ? I18n.t("Ищу…", "Searching…") : I18n.t("Ничего не нашлось", "Nothing found")
        }
        PxButton {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.toolHelps(LiveSources.error)
            accent: true
            icon: "download"
            enabled: !LiveSources.tooling
            text: LiveSources.error === "notool" ? I18n.t("Скачать yt-dlp", "Download yt-dlp") : I18n.t("Обновить yt-dlp", "Update yt-dlp")
            onClicked: LiveSources.getTool(() => LiveSources.search(true))
        }
        PxButton {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: LiveSources.error !== "" && LiveSources.error !== "notool"
            text: I18n.t("Повторить", "Try again")
            onClicked: LiveSources.search(true)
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
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    font.bold: true
                    textFormat: Text.PlainText
                    text: root.item ? root.item.title : ""
                }
                Image {
                    width: parent.width
                    height: Math.round(width * 9 / 16)
                    readonly property string file: root.item ? LiveSources.thumbs[root.item.id] || "" : ""
                    source: file ? "file://" + file : ""
                    sourceSize: Qt.size(640, 360)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
                PxText {
                    width: parent.width
                    wrapMode: Text.Wrap
                    kind: "tiny"
                    dim: true
                    text: {
                        const i = root.item;
                        if (!i)
                            return "";
                        const kinds = {
                            "scene": I18n.t("сцена", "scene"),
                            "video": I18n.t("видео", "video"),
                            "web": I18n.t("веб", "web")
                        };
                        return [kinds[i.type], i.picture, i.size ? root.megabytes(i.size) : "", i.stars ? "★".repeat(Math.min(5, i.stars)) : "", i.subscribers ? I18n.t("подписчиков: ", "subscribers: ") + i.subscribers.toLocaleString(Qt.locale(), "f", 0) : ""].filter(t => t).join(" · ");
                    }
                }
                PxText {
                    visible: text !== ""
                    width: parent.width
                    wrapMode: Text.Wrap
                    kind: "tiny"
                    textFormat: Text.PlainText
                    text: root.item ? root.item.about : ""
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
                readonly property bool bad: !root.own && (root.steam ? !LiveSources.engine : !root.getting && !!root.item && LiveSources.getErrorId === root.item.id && LiveSources.getError !== "")
                visible: text !== ""
                width: parent.width
                wrapMode: Text.Wrap
                kind: "tiny"
                color: bad ? Theme.danger : Theme.text
                text: {
                    if (!root.item || root.own)
                        return "";
                    if (bad)
                        return root.steam ? I18n.t("Для обоев из Мастерской нужен купленный и установленный Wallpaper Engine в Steam.", "Workshop wallpapers need Wallpaper Engine bought and installed in Steam.") : LiveSources.errorText(LiveSources.getError);
                    if (root.youtube)
                        return root.item.long ? I18n.t("Видео длинное: скачаю кусок в 3 минуты, он будет идти по кругу.", "A long video: a piece of 3 minutes is downloaded and goes round and round.") : "";
                    if (root.waiting)
                        return I18n.t("Жду, когда Steam скачает эти обои. Если ещё не нажал «Подписаться» на их странице, нажми.", "Waiting for Steam to download this one. Press Subscribe on its page if you have not yet.");
                    if (root.steam)
                        return I18n.t("Откроется страница в Steam: нажми там «Подписаться». Когда обои скачаются, придёт уведомление с кнопкой «Поставить».", "Its page opens in Steam: press Subscribe there. A notification with a «Put up» button comes when it is downloaded.") + (root.item.needs ? "\n" + I18n.t("Это настройка к другим обоям: Steam предложит подписаться и на них, соглашайся.", "This is a preset of another wallpaper: agree when Steam offers to subscribe to that one too.") : "");
                    return "";
                }
            }
            PxButton {
                visible: !root.own && !root.getting && !!root.item && LiveSources.getErrorId === root.item.id && root.toolHelps(LiveSources.getError)
                width: parent.width
                icon: "download"
                enabled: !LiveSources.tooling
                text: LiveSources.tooling ? I18n.t("Скачиваю yt-dlp…", "Downloading yt-dlp…") : I18n.t("Обновить yt-dlp", "Update yt-dlp")
                onClicked: LiveSources.getTool(() => root.go())
            }
            Rectangle {
                visible: root.getting
                width: parent.width
                height: root.u * 3
                color: Theme.desk
                Rectangle {
                    height: parent.height
                    width: parent.width * LiveSources.progress
                    color: root.line
                }
            }
            PxButton {
                visible: root.getting || (root.waiting && !root.own)
                width: parent.width
                text: root.getting ? I18n.t("Отменить", "Cancel") : I18n.t("Не ждать", "Stop waiting")
                onClicked: root.getting ? LiveSources.cancelGet() : LiveSources.stopWaiting(root.item.id)
            }
            PxButton {
                width: parent.width
                accent: true
                icon: root.own ? "check" : ""
                enabled: !!root.item && (root.own !== "" || (root.steam ? LiveSources.engine : !LiveSources.getting))
                text: root.own ? I18n.t("Поставить", "Put up") + "  ⏎" : root.getting ? I18n.t("Скачиваю… ", "Downloading… ") + Math.round(LiveSources.progress * 100) + " %" : root.steam ? (root.waiting ? I18n.t("Открыть в Steam ещё раз", "Open in Steam again") : I18n.t("Открыть в Steam", "Open in Steam") + "  ⏎") : I18n.t("Скачать и поставить", "Download and put up") + "  ⏎"
                onClicked: root.go()
            }
        }
        PxText {
            visible: !root.item
            anchors.centerIn: parent
            width: parent.width - root.u * 10
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            dim: true
            text: root.steam ? I18n.t("Без запроса здесь лучшее за неделю.\n\nВыбери обои: покажу, сколько они весят и как их скачать.\n\n✓ уже у тебя", "Without a search: the best of this week.\n\nPick a wallpaper to see its size and how to get it.\n\n✓ you have it") : root.youtube ? I18n.t("Ищи видео или вставь ссылку с YouTube.\n\nВыбери: скачается и встанет одной кнопкой.\n\n✓ уже у тебя", "Search, or paste a YouTube link.\n\nPick one: a single button downloads it and puts it up.\n\n✓ you have it") : I18n.t("Видео с motionbgs.com.\n\nВыбери обои: скачаются и встанут одной кнопкой.\n\n✓ уже у тебя", "Videos from motionbgs.com.\n\nPick one: a single button downloads it and puts it up.\n\n✓ you have it")
        }
    }
}

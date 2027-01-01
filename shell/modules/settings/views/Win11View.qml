pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets
import qs.modules.settings.views

// Settings' own look (the view "win11" by its old name; Config.settingsUi.view): a sunken strip
// on the left — the search, your account card, the categories with their tiles, the open one
// unfolding its pages like a tree; on the right a title plate (the page's tile in its
// category's colour, «Category ›» and the page's name big) and the page as raised cards in
// columns (PxGroup, PxCards: SettingsView.fluent). A category with several pages has a page of
// its own: its pages as cards (CategoryPage). Narrow, the strip keeps only the tiles and a
// magnifier; searching, it opens over the page with the field and what it finds. ↑↓ walk the
// categories (the page follows), → or Enter opens the first page of a category, ← goes back
// up to it.
Item {
    id: root

    required property var view              // SettingsView
    readonly property alias searchSlot: searchSlot
    readonly property alias resultsSlot: resultsSlot
    readonly property alias pageSlot: pageSlot
    readonly property bool sidebarVisible: true
    readonly property bool pixelLayout: view.pixelLayout
    readonly property bool narrow: width < Theme.u * 330
    // narrow and not searching: the tiles only
    property bool searchOpen: false
    readonly property bool rail: narrow && !searchOpen
    readonly property real railWidth: Theme.u * (pixelLayout ? 24 : 22)
    readonly property real navWidth: rail ? railWidth : narrow ? Math.min(Theme.u * 170, width - railWidth) : Math.floor(Math.min(Theme.u * 128, width * (Theme.relic ? 0.27 : 0.29)))
    readonly property string here: root.view.settingsNav.settingsPage
    readonly property string hereSection: root.view.sectionOf(here)
    readonly property bool cozySidebar: !Theme.relic && !Theme.mephisto && !Theme.hell && !Theme.zine && !Theme.smooth && Theme.dark

    function groupHeaderFor(sectionId) {
        if (sectionId === "personal")
            return I18n.t("ИНТЕРФЕЙС", "INTERFACE");
        if (sectionId === "media")
            return I18n.t("ОБОРУДОВАНИЕ", "HARDWARE");
        if (sectionId === "apps")
            return I18n.t("СИСТЕМА", "SYSTEM");
        return "";
    }
    function pageIconOf(pageId) {
        const p = root.view.pageEntry(pageId);
        return p && p.icon ? p.icon : "gear";
    }
    function hiBitIconOf(name, pageId) {
        if (pageId === "plugin:cat")
            return "set_cat.png";
        if (pageId === "plugin:osu-mini")
            return "set_rhythm.png";
        if (pageId === "widgets")
            return "set_widgets.png";
        if (pageId === "animations")
            return "set_anim.png";
        if (pageId === "about")
            return "set_updates.png";
        switch (name) {
        case "sparkle": case "star": case "heart": case "heartSmall": return "set_home.png";
        case "terminal": return "set_terminal.png";
        case "bot": return "set_bot.png";
        case "note": case "document": return "set_note.png";
        case "palette": return "set_theme.png";
        case "image": return "set_wallpaper.png";
        case "taskbar": return "set_desktop.png";
        case "window": case "layers": return "set_window.png";
        case "monitor": return "set_display.png";
        case "speaker": case "speakerMute": case "volume": case "headphones": return "set_sound.png";
        case "wifi": case "wifiOff": return "set_network.png";
        case "bluetooth": return "set_bluetooth.png";
        case "gauge": return "set_gauge.png";
        case "keyboard": return "set_input.png";
        case "mouse": case "touchpad": return "set_mouse.png";
        case "battery": case "bolt": return "set_battery.png";
        case "chip": return "set_system.png";
        case "gear": return "set_gear.png";
        case "package": return "set_package.png";
        case "plug": return "set_plug.png";
        case "moon": return "set_night.png";
        case "download": case "check": return "set_updates.png";
        case "lock": return "power_lock.png";
        case "cursor": return "set_cursor.png";
        case "camera": return "set_camera.png";
        case "bell": return "set_bell.png";
        case "eye": return "set_eye.png";
        case "user": case "account": return "set_account.png";
        case "search": return "launcher_search.png";
        default: return "";
        }
    }

    function revealSearch() {
        if (narrow)
            searchOpen = true;
    }

    Connections {
        target: root.view
        function onSearchingChanged() {
            if (root.view.searching)
                root.searchOpen = true;
        }
        function onSearchFocusedChanged() {
            if (!root.view.searchFocused && root.view.query.trim() === "")
                root.searchOpen = false;
        }
    }
    // a page picked (a result, a tile): the page is what you want to see now
    Connections {
        target: root.view.settingsNav
        function onSettingsPageChanged() {
            root.searchOpen = false;
        }
    }

    function navKey(e) {
        if (e.key === Qt.Key_Down || e.key === Qt.Key_Up) {
            view.navSection(e.key === Qt.Key_Down ? 1 : -1);
            return true;
        }
        if (e.key === Qt.Key_Home || e.key === Qt.Key_End) {
            const list = view.navSections;
            view.openSection(e.key === Qt.Key_Home ? list[0] : list[list.length - 1]);
            return true;
        }
        if (e.key === Qt.Key_Right || e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
            // a category's own page → its first page; on a page → the next one of the category
            if (root.here.startsWith("cat:")) {
                const s = view.navSectionOf(root.here);
                if (s && s.pages.length) {
                    root.view.settingsNav.settingsPage = s.pages[0];
                    root.view.settingsNav.settingsSub = "";
                }
            } else
                view.navPage(1);
            return true;
        }
        if (e.key === Qt.Key_Left) {
            view.goUp();
            return true;
        }
        return false;
    }
    function go(mouse, id) {
        if (root.view.clickedNew(mouse, id))
            return;
        root.view.settingsNav.settingsPage = id;
        root.view.settingsNav.settingsSub = "";
        root.view.focusNav();
    }

    Rectangle {
        anchors.fill: parent
        z: 1
        visible: root.narrow && root.searchOpen
        color: Qt.alpha(Theme.shadow, Theme.dark ? 0.45 : 0.24)
        MouseArea {
            anchors.fill: parent
            onClicked: {
                root.view.setQuery("");
                root.view.focusNav();
            }
        }
    }

    component SelectionMark: Rectangle {
        readonly property real progress: root.pixelLayout && visible && !Motion.calm ? pageSlot.revealProgress : 1
        readonly property int step: Theme.u * 2
        width: Theme.u
        height: root.pixelLayout ? step * Math.max(1, Math.round((parent.height - Theme.gap) * progress / step)) : parent.height - Theme.gap
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.accent
    }

    // ---- the strip on the left: the search, you, the categories ----
    Item {
        id: nav
        readonly property int inset: Theme.gap
        readonly property int labelStart: root.cozySidebar ? 48 : Theme.u * 17
        readonly property int tileSize: root.cozySidebar ? 36 : Theme.u * 11
        readonly property int rowInset: Theme.u * 3
        readonly property int listEnd: inset + (root.pixelLayout ? cats.scrollbarGutter : 0)
        property Item tipAnchor: null
        property string tipText: ""
        z: 2
        width: root.navWidth
        height: parent.height

        function railHint(anchor, text) {
            tipAnchor = anchor;
            tipText = text;
            railDelay.restart();
        }

        Timer {
            id: railDelay
            interval: 500
        }
        Loader {
            active: root.rail && nav.tipAnchor !== null && !railDelay.running
            sourceComponent: PxTip {
                anchorItem: nav.tipAnchor
                text: nav.tipText
                above: false
                visible: true
            }
        }

        // A lower surface for navigation, with a crisp boundary at the page.
        Rectangle {
            anchors.fill: parent
            anchors.margins: -Theme.u * 2
            anchors.rightMargin: 0
            color: Theme.smooth ? (Theme.dark ? Qt.rgba(1, 1, 1, 0.03) : Qt.rgba(1, 1, 1, 0.45)) : Theme.mephisto ? "#140e10" : Theme.relic ? Theme.faceAlt : Theme.mix(Theme.face, Theme.sunken, Theme.dark ? 0.62 : 0.4)
            Rectangle {
                anchors.right: parent.right
                width: Theme.smooth ? 1 : Theme.relic ? Theme.u * 3 : Theme.mephisto ? 2 : Theme.u
                height: parent.height
                color: Theme.smooth ? (Theme.dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.08)) : Theme.mephisto ? "#5c403c" : Theme.relic ? Theme.relicGold : Theme.pixelDivider
            }
            Rectangle {
                visible: Theme.mephisto
                anchors.right: parent.right
                anchors.rightMargin: 2
                width: 1
                height: parent.height
                color: "#090607"
            }
            Rectangle {
                visible: Theme.relic
                anchors.right: parent.right
                anchors.rightMargin: Theme.u * 4
                width: Theme.u
                height: parent.height
                color: Theme.relicDark ? "#543421" : "#c19d59"
            }
        }

        // the search field (SettingsView puts it here); narrow, a magnifier that widens it
        Item {
            id: searchSlot
            visible: !root.rail
            x: Theme.relic ? Theme.u * 2 : nav.inset
            y: Theme.relic ? Theme.u * 2 : nav.inset
            width: Theme.relic ? parent.width - Theme.u * 6 : parent.width - x - nav.listEnd
            height: visible ? root.view.searchFieldHeight : 0
        }
        Rectangle {
            visible: Theme.relic && !root.rail
            x: Theme.u * 2
            y: searchSlot.y + searchSlot.height + Theme.u
            width: parent.width - Theme.u * 6
            height: Theme.u
            color: Qt.alpha(Theme.relicBronze, Theme.relicDark ? 0.55 : 0.45)
        }
        PxButton {
            id: lens
            visible: root.rail
            y: nav.inset
            anchors.horizontalCenter: parent.horizontalCenter
            compact: true
            flat: true
            icon: "search"
            Accessible.name: I18n.t("Поиск настроек", "Search settings")
            onClicked: root.view.focusSearch(true)
        }

        // you: the avatar, the name — your account
        PxBox {
            id: you
            readonly property bool sel: root.hereSection === "account"
            flat: true
            bevel: Math.max(1, Math.floor(Theme.u / 2))
            visible: !root.view.searching && !Theme.relic
            x: root.rail ? (root.pixelLayout ? cats.scrollbarGutter : Theme.u * 2) : nav.inset
            y: (root.rail ? lens.y + lens.height : searchSlot.y + searchSlot.height) + Theme.gap
            width: parent.width - x - (root.rail ? x : nav.listEnd)
            height: root.rail ? (root.pixelLayout ? Theme.u * 20 : Theme.fit(20)) : (root.cozySidebar ? 48 : Theme.fit(24))
            color: sel ? Theme.pixelSelected : youMouse.containsMouse ? Theme.pixelHover : Theme.face
            edgeColor: sel ? Theme.accent : Theme.pixelDivider
            PxBox {
                id: face
                x: root.rail ? Math.floor((parent.width - width) / 2) : nav.rowInset - you.inset
                anchors.verticalCenter: parent.verticalCenter
                width: root.rail && !root.pixelLayout ? Theme.u * 13 : nav.tileSize
                height: width
                color: Theme.faceAlt
                Image {
                    id: avatarPic
                    anchors.fill: parent
                    anchors.margins: face.inset
                    source: StartPrefs.avatarUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Config.bar.avatarPixel ? Qt.size(20, 20) : Qt.size(width * 2, height * 2)
                    smooth: !Config.bar.avatarPixel
                    visible: status === Image.Ready
                }
                Image {
                    visible: avatarPic.status !== Image.Ready && root.cozySidebar
                    anchors.centerIn: parent
                    width: 32
                    height: 32
                    source: visible ? Qt.resolvedUrl("../../../assets/classic/set_account.png") : ""
                    sourceSize: Qt.size(48, 48)
                    smooth: true
                    mipmap: true
                    asynchronous: true
                }
                PxIcon {
                    visible: avatarPic.status !== Image.Ready && !root.cozySidebar
                    anchors.centerIn: parent
                    name: "sparkle"
                    ink: Theme.accent
                    fill: Theme.accent2
                    fill2: Theme.accent
                    fill3: Theme.text
                    light: Theme.text
                    body: Theme.faceAlt
                }
            }
            Column {
                visible: !root.rail
                anchors.left: face.right
                anchors.leftMargin: nav.labelStart - nav.rowInset - nav.tileSize
                anchors.right: parent.right
                anchors.rightMargin: nav.rowInset
                anchors.verticalCenter: parent.verticalCenter
                PxText {
                    width: parent.width
                    text: StartPrefs.userName
                    font.bold: true
                    elide: Text.ElideRight
                }
                PxText {
                    width: parent.width
                    text: root.view.labelOf(SettingsTree.accountPage)
                    kind: "tiny"
                    dim: true
                    elide: Text.ElideRight
                }
            }
            MouseArea {
                id: youMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                cursorShape: Qt.PointingHandCursor
                onContainsMouseChanged: if (root.rail)
                    nav.railHint(containsMouse ? you : null, root.view.labelOf(SettingsTree.accountPage))
                onClicked: mouse => root.go(mouse, SettingsTree.accountPage)
            }
        }

        // the categories — the open one shows its pages — or what the search finds
        PxScroll {
            id: cats
            visible: !root.view.searching
            anchors.fill: parent
            anchors.topMargin: Theme.relic ? searchSlot.y + searchSlot.height + Theme.u * 3 : you.y + you.height + Theme.gap
            anchors.leftMargin: Theme.relic ? 0 : root.rail ? (root.pixelLayout ? scrollbarGutter : 0) : nav.inset
            anchors.rightMargin: Theme.relic ? Theme.u * 2 : root.rail ? 0 : nav.inset
            reserveScrollbar: !Theme.relic && root.pixelLayout
            compactScrollbar: !Theme.relic && root.pixelLayout && root.rail
            contentHeight: catCol.implicitHeight + Theme.u * 4

            Column {
                id: catCol
                width: parent.width
                spacing: root.cozySidebar ? Theme.u * 2 : Theme.u
                Repeater {
                    model: root.view.visibleSections
                    Column {
                        id: cat
                        required property var modelData
                        readonly property bool open: root.hereSection === modelData.id
                        // its pages under it, like a tree (a category of one page is that page)
                        readonly property bool tree: open && !root.rail && modelData.pages.length > 1
                        readonly property string groupTitle: root.cozySidebar && !root.rail ? root.groupHeaderFor(modelData.id) : ""
                        width: catCol.width

                        // Subtle micro-group header separating Overview / Interface / Hardware / System
                        Item {
                            visible: cat.groupTitle !== ""
                            width: parent.width
                            height: visible ? Theme.u * 11 : 0
                            Row {
                                spacing: Theme.u * 3
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    bottom: parent.bottom
                                    bottomMargin: Theme.u * 2
                                }
                                PxText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: cat.groupTitle
                                    kind: "tiny"
                                    font.bold: true
                                    color: Theme.textDim
                                    opacity: 0.78
                                }
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.max(0, parent.width - parent.children[0].implicitWidth - Theme.u * 3)
                                    height: 1
                                    color: Qt.alpha(Theme.lo, 0.55)
                                }
                            }
                        }

                        Rectangle {
                            id: categoryRow
                            readonly property bool picked: cat.open && (!cat.tree || root.here.startsWith("cat:"))
                            width: parent.width
                            height: root.pixelLayout && root.rail ? Theme.u * 17 : (root.cozySidebar ? 44 : Theme.fit(19))
                            radius: Theme.smooth ? 10 : 0
                            color: Theme.smooth ? (cat.open ? Qt.alpha(Theme.accent, 0.18) : catMouse.containsMouse ? Qt.rgba(1, 1, 1, Theme.dark ? 0.06 : 0.5) : Qt.rgba(0, 0, 0, 0)) : Theme.relic && cat.open ? Theme.mix(Theme.relicCrimson, Theme.face, 0.15) : cat.open && root.cozySidebar ? Theme.mix(Theme.face, Theme.accent, picked ? 0.18 : 0.10) : picked ? Theme.mix(Theme.face, Theme.text, Theme.dark ? 0.10 : 0.06) : catMouse.containsMouse ? Theme.pixelHover : (root.cozySidebar ? Theme.mix(Theme.face, Theme.sunken, 0.35) : Qt.rgba(0, 0, 0, 0))
                            border.width: Theme.smooth ? (cat.open ? 1 : 0) : (root.pixelLayout ? picked : cat.open) && root.view.navActive ? Math.max(1, Theme.u / 2) : (root.cozySidebar ? 1 : 0)
                            border.color: Theme.smooth ? Qt.alpha(Theme.accent, 0.45) : (root.pixelLayout ? picked : cat.open) && root.view.navActive ? Theme.accent : (root.cozySidebar ? (cat.open ? Qt.alpha(Theme.accent, 0.55) : Qt.alpha(Theme.lo, 0.65)) : Qt.rgba(0, 0, 0, 0))
                            SelectionMark {
                                visible: !Theme.relic && !Theme.smooth && (root.cozySidebar ? cat.open : categoryRow.picked) && (root.pixelLayout || !root.view.navActive)
                            }
                            Rectangle {
                                visible: Theme.relic && cat.open
                                width: Theme.u
                                height: parent.height
                                color: Theme.relicGold
                            }
                            Rectangle {
                                visible: Theme.relic
                                anchors.bottom: parent.bottom
                                x: Theme.u * 2
                                width: Math.max(0, parent.width - Theme.u * 4)
                                height: Theme.u
                                color: cat.open ? Theme.relicGold : Qt.alpha(Theme.relicBronze, Theme.relicDark ? 0.35 : 0.3)
                            }
                            SettingsTile {
                                x: root.rail ? Math.floor((parent.width - width) / 2) : nav.rowInset
                                anchors.verticalCenter: parent.verticalCenter
                                size: nav.tileSize
                                icon: cat.modelData.icon
                                active: cat.open && !Theme.relic
                                tint: Theme.relic ? Theme.relicGold : cat.modelData.tint
                            }
                            PxText {
                                visible: !root.rail
                                x: nav.labelStart
                                width: Math.max(0, cat.width - x - nav.rowInset - (catStar.visible ? catStar.width + Theme.u : 0) - (catChevron.visible ? catChevron.implicitWidth + Theme.u * 2 : 0))
                                anchors.verticalCenter: parent.verticalCenter
                                elide: Text.ElideRight
                                text: cat.modelData.label
                                font.bold: cat.open
                                color: cat.open && Theme.relic ? Theme.relicGold : cat.open ? Theme.text : Theme.mix(Theme.text, Theme.textDim, 0.25)
                            }
                            PxText {
                                id: catChevron
                                visible: !root.rail && root.cozySidebar && cat.modelData.pages.length > 1 && !catStar.visible
                                kind: "tiny"
                                text: cat.open ? "▾" : "▸"
                                color: cat.open ? Theme.accent : Theme.textDim
                                anchors {
                                    right: parent.right
                                    rightMargin: nav.rowInset
                                    verticalCenter: parent.verticalCenter
                                }
                            }
                            // something new in it (services/SettingsNews); on the rail, on the tile's corner
                            NewStar {
                                id: catStar
                                visible: SettingsNews.sectionNew(cat.modelData)
                                x: root.rail ? Math.floor((parent.width + nav.tileSize - width) / 2) : parent.width - width - nav.rowInset
                                y: root.rail ? Theme.u : (parent.height - height) / 2
                            }
                            MouseArea {
                                id: catMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                cursorShape: Qt.PointingHandCursor
                                onContainsMouseChanged: if (root.rail)
                                    nav.railHint(containsMouse ? categoryRow : null, cat.modelData.label)
                                onClicked: mouse => {
                                    if (root.view.clickedNew(mouse, root.view.sectionTarget(cat.modelData)))
                                        return;
                                    root.view.openSection(cat.modelData);
                                    root.view.focusNav();
                                }
                            }
                        }
                        // the open category's pages; nested inside a crisp sunken tree block
                        Item {
                            visible: cat.tree
                            width: parent.width
                            height: cat.tree ? subCol.implicitHeight + (root.cozySidebar ? Theme.u * 2 : 0) : 0

                            Rectangle {
                                visible: root.cozySidebar
                                anchors.fill: parent
                                color: Theme.mix(Theme.sunken, Theme.face, 0.45)
                                border.width: 1
                                border.color: Qt.alpha(Theme.lo, 0.55)
                            }

                            Column {
                                id: subCol
                                width: parent.width
                                y: root.cozySidebar ? Theme.u : 0
                                Repeater {
                                    model: cat.tree ? cat.modelData.pages : []
                                    Item {
                                        id: sub
                                        required property string modelData
                                        readonly property bool sel: root.here === modelData
                                        readonly property int highlightStart: Theme.relic ? Theme.u * 14 : root.cozySidebar ? Theme.u * 2 : root.pixelLayout ? 0 : nav.labelStart - Theme.gap
                                        width: subCol.width
                                        height: root.cozySidebar ? 34 : Theme.fit(15)
                                        // Relic: vertical tree guide & branch tick for sub-pages
                                        Rectangle {
                                            visible: Theme.relic
                                            x: Theme.u * 6
                                            width: Theme.u
                                            height: parent.height
                                            color: Qt.alpha(Theme.relicBronze, Theme.relicDark ? 0.45 : 0.4)
                                        }
                                        Rectangle {
                                            visible: Theme.relic
                                            x: Theme.u * 7
                                            y: Math.floor(parent.height / 2)
                                            width: sub.sel ? Theme.u * 2 : Theme.u * 4
                                            height: Theme.u
                                            color: sub.sel ? Theme.relicGold : Qt.alpha(Theme.relicBronze, Theme.relicDark ? 0.45 : 0.4)
                                        }
                                        SelectionMark {
                                            visible: !Theme.relic && sub.sel
                                            x: sub.highlightStart
                                            z: 1
                                        }
                                        Rectangle {
                                            x: sub.highlightStart
                                            width: parent.width - x - (root.cozySidebar ? Theme.u * 2 : 0)
                                            height: parent.height
                                            color: sub.sel ? (Theme.relic ? Theme.mix(Theme.relicCrimson, Theme.face, 0.25) : root.cozySidebar ? Theme.mix(Theme.face, Theme.accent, 0.16) : Theme.mix(Theme.face, Theme.text, Theme.dark ? 0.10 : 0.06)) : subMouse.containsMouse ? Theme.pixelHover : Qt.rgba(0, 0, 0, 0)
                                            border.width: !Theme.relic && root.pixelLayout && sub.sel && root.view.navActive ? Math.max(1, Theme.u / 2) : 0
                                            border.color: Theme.accent
                                            Rectangle {
                                                visible: Theme.relic && sub.sel
                                                width: Theme.u
                                                height: parent.height
                                                color: Theme.relicGold
                                            }
                                            Image {
                                                id: subHiBit
                                                readonly property string art: root.cozySidebar ? root.hiBitIconOf(root.pageIconOf(sub.modelData), sub.modelData) : ""
                                                visible: art !== ""
                                                x: Theme.u * 4
                                                width: 24
                                                height: 24
                                                anchors.verticalCenter: parent.verticalCenter
                                                source: visible ? Qt.resolvedUrl("../../../assets/classic/" + art) : ""
                                                sourceSize: Qt.size(art === "power_lock.png" ? 64 : art === "launcher_search.png" ? 32 : 48, art === "power_lock.png" ? 64 : art === "launcher_search.png" ? 32 : 48)
                                                smooth: true
                                                mipmap: true
                                                asynchronous: true
                                            }
                                            PxIcon {
                                                id: subIcon
                                                visible: root.cozySidebar && !subHiBit.visible
                                                x: Theme.u * 4
                                                anchors.verticalCenter: parent.verticalCenter
                                                name: root.pageIconOf(sub.modelData)
                                                pixel: Math.max(1, Theme.u - 1)
                                                ink: sub.sel ? Theme.accent : (subMouse.containsMouse ? Theme.text : Theme.textDim)
                                                fill: sub.sel ? Theme.accent2 : Theme.textDim
                                                fill2: sub.sel ? Theme.accent : Theme.textDim
                                                fill3: Theme.text
                                                light: Theme.text
                                                body: Theme.faceAlt
                                            }
                                            PxText {
                                                x: Theme.relic ? Theme.u * 3 : root.cozySidebar ? (subHiBit.visible ? subHiBit.x + subHiBit.width : subIcon.x + subIcon.width) + Theme.u * 4 : root.pixelLayout ? nav.labelStart + Theme.u * 2 : Theme.gap
                                                width: Math.max(0, parent.width - x - nav.rowInset - (subStar.visible ? subStar.width + Theme.u : 0))
                                                anchors.verticalCenter: parent.verticalCenter
                                                elide: Text.ElideRight
                                                text: (Theme.relic && sub.sel ? "◆ " : "") + root.view.labelOf(sub.modelData)
                                                font.bold: sub.sel
                                                color: sub.sel ? (Theme.relic ? Theme.relicGold : Theme.text) : subMouse.containsMouse ? Theme.text : Theme.textDim
                                            }
                                            NewStar {
                                                id: subStar
                                                visible: SettingsNews.pageNew(sub.modelData)
                                                x: parent.width - width - (root.pixelLayout ? nav.rowInset : Theme.u * 2)
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                            Rectangle {
                                                visible: Theme.relic && !sub.sel
                                                anchors.bottom: parent.bottom
                                                width: parent.width
                                                height: Theme.u
                                                color: Qt.alpha(Theme.relicBronze, 0.16)
                                            }
                                        }
                                        MouseArea {
                                            id: subMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: mouse => root.go(mouse, sub.modelData)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        Item {
            id: resultsSlot
            anchors.fill: parent
            anchors.topMargin: searchSlot.y + searchSlot.height + Theme.gap
            anchors.leftMargin: nav.inset
            anchors.rightMargin: nav.inset
        }
    }

    // ---- the right side: the title plate, then the page ----
    Item {
        id: main
        // the page keeps its place when the search opens over it
        anchors.left: parent.left
        anchors.leftMargin: (root.narrow ? root.railWidth : root.navWidth) + Theme.gap
        anchors.right: parent.right
        height: parent.height

        // Relic: subtle tiled gothic damask texture behind the Settings pages
        Image {
            visible: Theme.relic
            anchors.fill: parent
            source: Theme.relic ? Qt.resolvedUrl("../../../assets/relic/damask-tile.png") : ""
            fillMode: Image.Tile
            opacity: Theme.relicDark ? 0.65 : 0.08
            smooth: false
            asynchronous: true
        }

        // where you are: the page's tile, «Category › Page ›» small, the last one big
        readonly property var crumbs: root.view.crumbs
        readonly property var entry: root.view.currentPage
        Item {
            id: header
            x: Theme.relic ? 0 : Theme.gap
            width: parent.width - x * 2 - (!Theme.relic && root.pixelLayout && root.view.pageItem && root.view.pageItem.reserveScrollbar ? root.view.pageItem.scrollbarGutter : 0)
            height: Math.max(badge.height, relicBadge.height, titles.implicitHeight, undo.visible ? undo.height : newWin.height) + (Theme.relic ? Theme.u * 4 : Theme.gap * 2)
            SettingsTile {
                id: badge
                visible: !Theme.relic
                anchors.verticalCenter: parent.verticalCenter
                size: Theme.relic ? 0 : root.cozySidebar ? 56 : Theme.u * 20
                iconFill: 0.72
                active: !Theme.relic
                pageId: root.here
                icon: main.entry ? main.entry.icon || "gear" : "gear"
                tint: Theme.accent
            }
            RelicCross {
                id: relicBadge
                visible: Theme.relic
                anchors.verticalCenter: parent.verticalCenter
                pixel: Theme.u
            }
            Column {
                id: titles
                anchors.left: Theme.relic ? relicBadge.right : badge.right
                anchors.leftMargin: Theme.relic ? Theme.u * 5 : Theme.gap
                anchors.right: undo.visible ? undo.left : newWin.left
                anchors.rightMargin: Theme.gap
                anchors.verticalCenter: parent.verticalCenter
                // the earlier crumbs, each a click back up
                Flow {
                    visible: main.crumbs.length > 1
                    width: parent.width
                    spacing: Theme.u * 2
                    Repeater {
                        model: main.crumbs.slice(0, -1)
                        PxText {
                            id: crumb
                            required property string modelData
                            required property int index
                            width: Math.min(implicitWidth, titles.width)
                            elide: Text.ElideRight
                            kind: "tiny"
                            text: modelData + " ›"
                            color: crumbMouse.containsMouse ? Theme.accent : Theme.textDim
                            MouseArea {
                                id: crumbMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.view.crumbClicked(crumb.index)
                            }
                        }
                    }
                }
                PxText {
                    width: parent.width
                    elide: Text.ElideRight
                    text: main.crumbs.length ? main.crumbs[main.crumbs.length - 1] : ""
                    kind: root.narrow ? "title" : "big"
                    font.bold: true
                }
            }
            // "Undo": the last change of a setting (Config.undo)
            PxButton {
                id: undo
                visible: Config.canUndo
                anchors.right: newWin.left
                anchors.rightMargin: Theme.gap
                maxWidth: Math.max(1, header.width / 3)
                anchors.verticalCenter: parent.verticalCenter
                compact: true
                icon: "refresh"
                text: root.narrow ? "" : I18n.t("Отменить", "Undo") + (main.width > Theme.u * 320 && SettingsKeys.loaded ? " " + SettingsKeys.stepLabel(Config.lastStep) : "")
                Accessible.name: I18n.t("Отменить последнее изменение", "Undo last change")
                onClicked: Config.undo()
            }
            // this page in one more window (Ctrl+N; a middle click on a category does the same)
            PxButton {
                id: newWin
                visible: !root.cozySidebar
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                compact: true
                flat: true
                icon: "window"
                Accessible.name: I18n.t("Открыть в новом окне", "Open in a new window")
                enabled: Shell.settingsMore.count < Shell.settingsMoreMax
                opacity: enabled ? 1 : 0.35
                onClicked: root.view.openNew()
            }
        }

        Item {
            id: pageSlot
            anchors.fill: parent
            anchors.topMargin: header.height

            readonly property string location: root.view.loc
            readonly property bool ready: root.view.pageUp
            readonly property bool animate: root.pixelLayout && visible && root.view.settingsNav.settingsOpen && !Motion.still
            property bool completed: false
            property bool revealPending: false
            property real revealProgress: 1
            readonly property real revealStart: Motion.calm ? 0.94 : 0.81
            opacity: revealStart + (1 - revealStart) * revealProgress

            // A page and its sub-page can change together. Fade once, after the new page is ready.
            onLocationChanged: {
                revealPending = animate && completed;
                if (revealPending)
                    Qt.callLater(reveal);
            }
            onReadyChanged: if (ready && revealPending)
                Qt.callLater(reveal)
            onAnimateChanged: if (!animate) {
                revealPending = false;
                firstFrame.stop();
                revealAnimation.stop();
                revealProgress = 1;
            }
            Component.onCompleted: completed = true

            function reveal() {
                if (!revealPending || !ready)
                    return;
                revealPending = false;
                revealAnimation.stop();
                revealProgress = 0;
                firstFrame.restart();
            }

            // Give a newly loaded page a frame to lay out before starting the fade clock.
            FrameAnimation {
                id: firstFrame
                onTriggered: {
                    if (currentFrame < 2)
                        return;
                    stop();
                    revealAnimation.start();
                }
            }

            NumberAnimation {
                id: revealAnimation
                target: pageSlot
                property: "revealProgress"
                from: 0
                to: 1
                duration: Motion.calm ? 90 : Theme.fast
                easing.type: Easing.OutQuad
            }
        }
    }
}

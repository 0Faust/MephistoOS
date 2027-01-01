pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// The shortcut sheet (services/KeySheet): over everything on the focused screen, the theme's
// niri keys in their sections as cards. Held Meta: a look that never takes the keyboard. Mod+/:
// it stays, takes the keyboard for its search, Esc or a click outside closes it.
Scope {
    // kept a minute: looked at again and again while a shortcut is being learnt
    Linger {
        id: keep
        when: KeySheet.shown
        ms: 60000
    }
    LazyLoader {
        active: keep.alive

        PanelWindow {
            id: win
            readonly property bool open: KeySheet.mode === "open"
            readonly property int u: Theme.u
            property string query: ""
            // by their text: the same keys read again at each opening do not make every cap anew
            readonly property string _all: JSON.stringify(KeySheet.groups)
            readonly property var groups: {
                const all = JSON.parse(_all);
                const q = query.trim().toLowerCase();
                if (!q)
                    return all;
                return all.map(g => ({
                            "title": g.title,
                            "rows": g.rows.filter(r => (r.label + " " + r.keys + " " + g.title).toLowerCase().includes(q))
                        })).filter(g => g.rows.length);
            }

            visible: KeySheet.shown
            onVisibleChanged: if (visible) {
                search.text = "";
                query = "";
                flick.contentY = 0;
                shownAnim.restart();
            }
            // also when a held look turns into the one that stays
            onOpenChanged: if (open)
                search.input.forceActiveFocus()
            screen: Shell.focusedScreen
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "mephistoos-keysheet"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            // a held look never takes the pointer either: the windows under it stay as they are
            mask: open ? null : emptyMask
            Region {
                id: emptyMask
            }

            Rectangle {
                anchors.fill: parent
                color: Qt.alpha("#000000", 0.55)
                MouseArea {
                    anchors.fill: parent
                    enabled: win.open
                    onClicked: KeySheet.close()
                }
            }
            NumberAnimation {
                id: shownAnim
                running: true
                target: sheet
                property: "opacity"
                from: 0
                to: 1
                duration: Motion.calm ? 0 : 140
            }

            PxBox {
                id: sheet
                readonly property bool serpSheet: Theme.smooth && !Theme.hell
                readonly property bool cozySheet: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.smooth && Theme.dark
                anchors.centerIn: parent
                width: Math.min(parent.width - win.u * 24, win.u * 420)
                height: Math.min(parent.height - win.u * 24, head.height + flick.contentHeight + win.u * 14)
                prominent: Theme.relic
                flat: cozySheet || serpSheet
                outline: !Theme.mephisto && !cozySheet && !serpSheet
                color: (Theme.mephisto || serpSheet) ? Qt.rgba(0, 0, 0, 0) : Theme.face
                shadow: !Theme.mephisto && !cozySheet && !serpSheet

                Rectangle {
                    visible: sheet.serpSheet
                    radius: 20
                    color: Qt.rgba(Theme.panel.r, Theme.panel.g, Theme.panel.b, 0.94)
                    border.width: 1
                    border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
                    anchors.fill: parent
                    Rectangle {
                        height: 1
                        radius: 1
                        color: Qt.rgba(1, 1, 1, 0.15)
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            leftMargin: 20
                            rightMargin: 20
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

                // a click on the sheet itself is not a click outside
                MouseArea {
                    anchors.fill: parent
                }
                Item {
                    id: head
                    x: win.u * 5
                    y: win.u * 4
                    width: parent.width - win.u * 10
                    height: Math.max(title.implicitHeight, searchTools.visible ? searchTools.height : 0)
                    Row {
                        id: title
                        anchors.left: parent.left
                        anchors.right: searchTools.visible ? searchTools.left : parent.right
                        anchors.rightMargin: searchTools.visible ? win.u * 4 : 0
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: win.u * 2
                        clip: true
                        PxIcon {
                            id: titleIcon
                            anchors.verticalCenter: parent.verticalCenter
                            name: "keyboard"
                            pixel: Math.max(1, Math.round(win.u / 2))
                        }
                        PxText {
                            id: titleText
                            anchors.verticalCenter: parent.verticalCenter
                            font.bold: true
                            text: I18n.t("Клавиши", "Shortcuts") + (Keybinds.theme ? "  ·  " + Keybinds.theme : "")
                        }
                        PxText {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(0, title.width - titleIcon.width - titleText.implicitWidth - title.spacing * 2)
                            elide: Text.ElideRight
                            kind: "tiny"
                            dim: true
                            text: win.open ? I18n.t("Esc — закрыть · менять в Настройках → Клавиатура", "Esc closes · change them in Settings → Keyboard") : I18n.t("отпусти Win — исчезнет · Win+/ — оставить с поиском", "let Win go to hide · Win+/ keeps it, with a search")
                        }
                    }
                    Row {
                        id: searchTools
                        visible: win.open
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: win.u * 2
                        PxField {
                            id: search
                            anchors.verticalCenter: parent.verticalCenter
                            width: win.u * 86
                            icon: "search"
                            placeholder: I18n.t("Найти действие или клавишу", "Find an action or a key")
                            onEdited: win.query = text
                            Component.onCompleted: if (win.open)
                                input.forceActiveFocus()
                            Keys.onEscapePressed: KeySheet.close()
                        }
                        PxButton {
                            visible: win.query !== ""
                            anchors.verticalCenter: parent.verticalCenter
                            compact: true
                            icon: "close"
                            Accessible.name: I18n.t("Очистить поиск", "Clear search")
                            onClicked: {
                                search.text = "";
                                win.query = "";
                                search.input.forceActiveFocus();
                            }
                        }
                        PxButton {
                            anchors.verticalCenter: parent.verticalCenter
                            compact: true
                            icon: "gear"
                            Accessible.name: I18n.t("Настройки клавиатуры", "Keyboard settings")
                            onClicked: {
                                KeySheet.close();
                                Shell.openSettings("keyboard");
                            }
                        }
                    }
                }

                Flickable {
                    id: flick
                    x: win.u * 5
                    anchors.top: head.bottom
                    anchors.topMargin: win.u * 4
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: win.u * 5
                    width: parent.width - win.u * 10
                    contentHeight: cards.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    // masonry by hand: each card goes into the shortest of the columns
                    Item {
                        id: cards
                        width: flick.width
                        readonly property int cols: Math.max(1, Math.floor((width + gap) / (win.u * 120 + gap)))
                        readonly property int gap: win.u * 4
                        readonly property real colW: (width - gap * (cols - 1)) / cols
                        property var heights: []
                        implicitHeight: heights.length ? Math.max.apply(null, heights) : 0
                        function relayout() {
                            const h = new Array(cols).fill(0);
                            for (let i = 0; i < rep.count; i++) {
                                const c = rep.itemAt(i);
                                if (!c)
                                    continue;
                                let k = 0;
                                for (let j = 1; j < cols; j++)
                                    if (h[j] < h[k])
                                        k = j;
                                c.x = Math.round(k * (colW + gap));
                                c.y = Math.round(h[k]);
                                h[k] += c.height + gap;
                            }
                            heights = h.map(v => Math.max(0, v - gap));
                        }
                        onColsChanged: Qt.callLater(relayout)
                        onWidthChanged: Qt.callLater(relayout)

                        Repeater {
                            id: rep
                            model: win.groups
                            onItemAdded: Qt.callLater(cards.relayout)
                            onItemRemoved: Qt.callLater(cards.relayout)

                            Column {
                                id: card
                                required property var modelData
                                width: cards.colW
                                spacing: win.u
                                onHeightChanged: Qt.callLater(cards.relayout)
                                PxText {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    font.bold: true
                                    color: Theme.relic ? Theme.relicGold : Theme.accent
                                    text: card.modelData.title
                                }
                                Repeater {
                                    model: card.modelData.rows
                                    Item {
                                        id: row
                                        required property var modelData
                                        width: card.width
                                        height: Math.max(cap.height, lab.implicitHeight) + 2
                                        // split combo on "+" into individual keycap pills
                                        Row {
                                            id: cap
                                            readonly property var parts: String(row.modelData.keys || "").split(/\s*\+\s*/).filter(Boolean)
                                            width: Math.min(implicitWidth, Math.floor(row.width * 0.55))
                                            height: Math.max(win.u * 9, implicitHeight)
                                            spacing: win.u
                                            clip: true
                                            Repeater {
                                                model: cap.parts.length ? cap.parts : [row.modelData.keys]
                                                Row {
                                                    id: tok
                                                    required property string modelData
                                                    required property int index
                                                    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                                                    spacing: win.u
                                                    PxText {
                                                        visible: tok.index > 0
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        kind: "tiny"
                                                        dim: true
                                                        text: "+"
                                                    }
                                                    Rectangle {
                                                        width: tokText.implicitWidth + win.u * (sheet.cozySheet ? 5 : 3)
                                                        height: tokText.implicitHeight + win.u * (sheet.cozySheet ? 2 : 1) + 1
                                                        color: Theme.sunken
                                                        border.width: sheet.cozySheet ? 0 : 1
                                                        border.color: Theme.relic ? Theme.relicBronze : Theme.edge
                                                        BorderImage {
                                                            visible: sheet.cozySheet
                                                            anchors.fill: parent
                                                            source: visible ? Qt.resolvedUrl("../../assets/classic/keycap_idle.png") : ""
                                                            horizontalTileMode: BorderImage.Stretch
                                                            verticalTileMode: BorderImage.Stretch
                                                            smooth: false
                                                            asynchronous: true
                                                            border {
                                                                left: 5
                                                                top: 5
                                                                right: 5
                                                                bottom: 5
                                                            }
                                                        }
                                                        Rectangle {
                                                            anchors.left: parent.left
                                                            anchors.right: parent.right
                                                            anchors.bottom: parent.bottom
                                                            anchors.margins: 1
                                                            height: 1
                                                            color: Theme.relic ? Qt.alpha(Theme.relicGold, 0.35) : Theme.lo
                                                        }
                                                        PxText {
                                                            id: tokText
                                                            anchors.centerIn: parent
                                                            kind: "tiny"
                                                            color: Theme.relic ? Theme.relicInk : Theme.text
                                                            text: tok.modelData
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                        PxText {
                                            id: lab
                                            anchors.left: cap.right
                                            anchors.leftMargin: win.u * 2
                                            anchors.right: parent.right
                                            anchors.verticalCenter: cap.verticalCenter
                                            elide: Text.ElideRight
                                            text: row.modelData.label
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                // subtle bottom fade cue when more shortcut groups sit below the fold
                Rectangle {
                    visible: flick.contentHeight > flick.height && flick.contentY < flick.contentHeight - flick.height - win.u * 2
                    anchors.left: flick.left
                    anchors.right: flick.right
                    anchors.bottom: flick.bottom
                    height: win.u * 12
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 1.0; color: Qt.alpha(Theme.face, 0.92) }
                    }
                }
                PxText {
                    anchors.centerIn: parent
                    visible: !win.groups.length
                    dim: true
                    text: Keybinds.loaded ? I18n.t("Ничего не нашлось", "Nothing found") : I18n.t("Читаю клавиши…", "Reading the keys…")
                }
            }
            RightClickGuard {}
        }
    }
}

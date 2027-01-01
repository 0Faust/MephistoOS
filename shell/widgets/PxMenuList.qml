pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services

// One level of a pixel menu (PxMenu's own, a PxMenuSub's): the frame (services/MenuLook), an
// optional title, the everyday actions as signed icons in a row (`quick`, the menu's own level
// only), the rows of `items`, room for a menu's own parts on top (`header`) and below (`footer`)
// the rows, and the keyboard — the same in every menu: ↑↓ go round (↑ from the first row into
// the icons, ←→ along them), → opens a submenu (the tray's), ← goes back, ←→ on a row of
// choices picks one, Enter/Space choose, Esc closes this level, a letter jumps to the next entry
// starting with it. Rows taller than `maxHeight` scroll.
Item {
    id: list

    property var menu: null                 // the PxMenu it belongs to
    property int level: 0                   // 0: the menu itself, 1… its submenus
    property var items: []                  // see PxMenu for the entry schema
    property var quick: []                  // the row of icons over the list (same schema)
    property real tileScale: 1              // their size (Settings → Right-click menu → Size)
    property int qcurrent: -1               // the keyboard's icon in that row (-1: on the rows)
    property string title: ""
    property string look: "classic"
    // what PxMenuItems inside take their colours from (MenuLook.tokensFor), plugins' rows too
    readonly property var menuTokens: MenuLook.tokens(look)
    readonly property var t: menuTokens
    readonly property string settingsSkin: Theme.settingsSkinFor(list.parent)
    property int minWidth: MenuLook.minWidth
    property int maxWidth: MenuLook.maxWidth
    property int maxHeight: 0               // the level's height at most (0: no limit): its rows scroll
    property bool icons: true
    property int current: -1                // the lit entry: the keyboard's, or the one under the pointer
    property alias header: headCol.data
    property alias footer: footCol.data
    readonly property alias frame: frame

    width: frame.width
    height: frame.height
    focus: true
    // entries swapped while open (a menu whose entries come late, the tray's): the lit one stays lit
    property var shown: []
    onItemsChanged: {
        const was = current >= 0 ? shown[current] : null;
        shown = items;
        current = was ? find(was) : -1;
    }
    // where entry `e` is now: the same object, else the first with its label (-1: gone)
    function find(e) {
        const n = items ? items.length : 0;
        for (let i = 0; i < n; i++)
            if (items[i] === e)
                return i;
        const l = e && !e.separator ? String(e.label || "") : "";
        for (let i = 0; l !== "" && i < n; i++)
            if (!items[i].separator && String(items[i].label || "") === l)
                return i;
        return -1;
    }
    // the keyboard's entry scrolled into view
    function select(i) {
        current = i;
        const r = rows.itemAt(i), f = scroll.flick;
        if (!r || !scroll.overflows)
            return;
        if (r.y < f.contentY)
            f.contentY = r.y;
        else if (r.y + r.height > f.contentY + f.height)
            f.contentY = r.y + r.height - f.height;
    }

    function need(c) {
        return c.visible === false ? 0 : c.implicitWidth || 0;
    }
    function rowAt(i) {
        return rows.itemAt(i);
    }
    function usable(i) {
        const it = items[i], r = rows.itemAt(i);
        return !!it && !it.separator && MenuLook.on(it.enabled, true) && !!r && r.visible;
    }
    // the next usable entry from `current` (none: from the top or the bottom), round
    function step(dir) {
        const n = items.length;
        let i = current < 0 ? (dir > 0 ? -1 : n) : current;
        for (let k = 0; k < n; k++) {
            i = ((i + dir) % n + n) % n;
            if (usable(i))
                return i;
        }
        return current;
    }
    function jump(ch) {
        const n = items.length, c = String(ch).toLowerCase();
        for (let k = 1; k <= n; k++) {
            const i = ((current + k) % n + n) % n;
            if (usable(i) && String(items[i].label || "").trim().toLowerCase().startsWith(c))
                return i;
        }
        return -1;
    }

    // the first usable row: ↑ from it goes up into the icons
    function first() {
        for (let i = 0; i < items.length; i++)
            if (usable(i))
                return i;
        return -1;
    }
    function choicesAt(i) {
        const it = items[i];
        return it && it.choices ? Array.from(it.choices) : [];
    }
    Keys.onPressed: e => {
        if (!menu)
            return;
        const k = e.key;
        e.accepted = true;
        // in the row of icons
        if (qcurrent >= 0) {
            if (k === Qt.Key_Left || k === Qt.Key_Right)
                qcurrent = (qcurrent + (k === Qt.Key_Right ? 1 : -1) + quick.length) % quick.length;
            else if (k === Qt.Key_Down) {
                qcurrent = -1;
                select(step(1));
            } else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space)
                menu.activateQuick(list, qcurrent, -1);
            else if (k === Qt.Key_Escape)
                menu.close();
            else
                e.accepted = false;
            return;
        }
        const ch = current >= 0 ? choicesAt(current) : [];
        if (k === Qt.Key_Up && quick.length > 0 && (current < 0 || current === first())) {
            current = -1;
            qcurrent = 0;
        } else if (k === Qt.Key_Down || k === Qt.Key_Up)
            select(step(k === Qt.Key_Down ? 1 : -1));
        else if ((k === Qt.Key_Right || k === Qt.Key_Left) && ch.length > 0) {
            const r = rows.itemAt(current);
            if (r)
                r.choice = (r.choice + (k === Qt.Key_Right ? 1 : -1) + ch.length) % ch.length;
        } else if (k === Qt.Key_Right) {
            if (current >= 0 && MenuLook.hasKids(items[current]))
                menu.activate(list, current, true);
        } else if (k === Qt.Key_Left) {
            if (level > 0)
                menu.collapse(level);
        } else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) {
            if (current >= 0 && ch.length > 0)
                menu.runChoice(list, current, rows.itemAt(current) ? rows.itemAt(current).choice : 0);
            else if (current >= 0)
                menu.activate(list, current, true);
        } else if (k === Qt.Key_Escape) {
            if (level > 0)
                menu.collapse(level);
            else
                menu.close();
        } else if (e.text.length === 1 && e.text.trim() !== "" && !(e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            const i = jump(e.text);
            if (i >= 0)
                select(i);
        } else {
            e.accepted = false;
        }
    }

    // a little pop as it opens (the desktop's: Settings → Right-click menu → Animation)
    function popNow() {
        popAnim.restart();
    }
    property real _slideY: 0
    transformOrigin: Item.TopLeft
    opacity: 1
    transform: Translate {
        y: list._slideY
    }
    ParallelAnimation {
        id: popAnim
        OpacityAnimator {
            target: list
            from: 0
            to: 1
            duration: Motion.ms(140)
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: list
            property: "_slideY"
            from: -4
            to: 0
            duration: Motion.ms(150)
            easing.type: Easing.OutCubic
        }
    }

    PxBox {
        id: frame
        readonly property bool isMephistoScroll: Theme.mephisto && !list.t.hellBox
        readonly property bool isSerpMenu: Theme.smooth && !list.t.hellBox
        readonly property bool cozyMenu: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.smooth && !list.t.hellBox
        readonly property bool cozyDark: cozyMenu && Theme.dark
        readonly property int scrollPadX: isMephistoScroll ? Math.round(11 * Theme.artScaleV5(Screen.devicePixelRatio)) : isSerpMenu ? 4 : 0
        readonly property int scrollPadY: isMephistoScroll ? Math.round(18 * Theme.artScaleV5(Screen.devicePixelRatio)) : (cozyDark || isSerpMenu) ? Theme.u * 2 : 0
        readonly property real natural: Math.max(list.minWidth, titleNeed, quickRow.visible ? quickRow.implicitWidth + Theme.u * (cozyDark ? 10 : 4) : 0, ...rowCol.children.map(list.need), ...headCol.children.map(list.need), ...footCol.children.map(list.need))
        readonly property real titleNeed: list.title === "" ? 0 : plainText.implicitWidth + Theme.u * 8
        // the scroll bar's room on top of the widest row
        width: Math.min(list.maxWidth, Math.ceil(natural)) + inset * 2 + scrollPadX * 2 + (scroll.barVisible ? Theme.u * 11 : 0)
        height: col.implicitHeight + inset * 2 + scrollPadY * 2
        // everything but the rows: what a limited height leaves them
        readonly property real chrome: (plainText.visible ? plainText.height : 0) + (quickHolder.visible ? quickHolder.height + quickLine.height : 0) + headCol.height + footCol.height + inset * 2 + scrollPadY * 2
        largeRelicFrame: list.minWidth >= Theme.u * 60
        hell: list.t.hellBox
        color: isMephistoScroll || isSerpMenu || (cozyMenu && Theme.dark) ? Qt.rgba(0, 0, 0, 0) : cozyMenu ? Theme.panel : list.t.face
        outline: isMephistoScroll || isSerpMenu || (cozyMenu && Theme.dark) ? false : list.t.outline
        cornerStep: cozyMenu && !Theme.dark ? Theme.u * 2 : 0
        flat: isMephistoScroll || isSerpMenu || cozyMenu ? true : list.t.flat
        hiColor: list.t.hi
        loColor: list.t.lo
        edgeColor: cozyMenu ? Theme.edge : list.t.edge
        shadow: Config.appearance.shadows && list.t.shadow && !isMephistoScroll && !isSerpMenu
        shadowColor: list.t.shadowColor
        shadowSize: Theme.u * list.t.shadowU

        // Serpantinum Specular Liquid Glass context menu surface (Halo, desktop, tray)
        Rectangle {
            visible: frame.isSerpMenu
            radius: 14
            color: Qt.rgba(Theme.panel.r, Theme.panel.g, Theme.panel.b, 0.92)
            border.width: 1
            border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
            z: -2
            anchors {
                fill: parent
                margins: -frame.inset
            }
            Rectangle {
                height: 1
                radius: 1
                color: Qt.rgba(1, 1, 1, 0.12)
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    leftMargin: 12
                    rightMargin: 12
                    topMargin: 1
                }
            }
        }

        // Wallpaper-adaptive base fill inset 1px so 32-bit chamfered corners stay crisp
        Rectangle {
            visible: frame.cozyDark
            color: Theme.panel
            z: -2
            anchors {
                fill: parent
                margins: 1 - frame.inset
            }
        }
        // Classic 32-bit Hi-Bit sculpted brass-cornered menu frame + subtle woven grain
        BorderImage {
            visible: frame.cozyDark
            source: visible ? Qt.resolvedUrl("../assets/classic/menu_frame.png") : ""
            horizontalTileMode: BorderImage.Stretch
            verticalTileMode: BorderImage.Stretch
            smooth: false
            asynchronous: true
            z: -1
            anchors {
                fill: parent
                margins: -frame.inset
            }
            border {
                left: 8
                right: 8
                top: 8
                bottom: 8
            }
            Image {
                source: parent.visible ? Qt.resolvedUrl("../assets/classic/surface_grain.png") : ""
                sourceSize: Qt.size(16, 16)
                fillMode: Image.Tile
                smooth: false
                mipmap: false
                opacity: 0.65
                anchors {
                    fill: parent
                    margins: 4
                }
            }
        }
        PxBox {
            visible: frame.cozyMenu && !Theme.dark
            cornerStep: Theme.u
            outline: true
            flat: true
            color: Qt.rgba(0, 0, 0, 0)
            edgeColor: Qt.alpha(Theme.mix(Theme.hi, Theme.accent, 0.25), 0.48)
            z: -1
            anchors {
                fill: parent
                margins: Theme.u
            }
        }

        MephistoScrollMenu {
            visible: frame.isMephistoScroll
            x: -frame.inset
            y: -frame.inset
            width: frame.width
            height: frame.height
            z: -1
        }

        Column {
            id: col
            x: frame.scrollPadX
            y: frame.scrollPadY
            width: parent.width - frame.scrollPadX * 2

            // the title: small and dim (Classic Dark: warm antique-brass star prefix)
            PxText {
                id: plainText
                visible: list.title !== ""
                x: Theme.u * 4
                topPadding: Theme.u * 2
                bottomPadding: Theme.u
                width: col.width - Theme.u * 8
                elide: Text.ElideRight
                kind: "tiny"
                dim: !frame.cozyDark
                font.bold: frame.cozyDark
                color: frame.cozyDark ? "#f0c45e" : list.t.headText
                text: frame.cozyDark && list.title !== "" ? "✦ " + list.title : list.title
            }
            // the menu's own parts on top (a task's window and its name)
            Column {
                id: headCol
                width: parent.width
            }
            // the everyday actions: signed icons in a recessed 16-bit studio bay (Classic Dark)
            Item {
                id: quickHolder
                visible: list.quick.length > 0
                width: parent.width
                height: quickRow.implicitHeight + (frame.cozyDark ? Theme.u * 4 : 0)

                Item {
                    visible: frame.cozyDark
                    anchors {
                        fill: parent
                        leftMargin: Theme.u * 3
                        rightMargin: Theme.u * 3
                        topMargin: Theme.u
                        bottomMargin: Theme.u
                    }
                    Rectangle {
                        color: Theme.mix(Theme.sunken, "#000000", 0.28)
                        anchors {
                            fill: parent
                            margins: 1
                        }
                    }
                    BorderImage {
                        anchors.fill: parent
                        source: parent.visible ? Qt.resolvedUrl("../assets/classic/input_frame.png") : ""
                        horizontalTileMode: BorderImage.Stretch
                        verticalTileMode: BorderImage.Stretch
                        smooth: false
                        asynchronous: true
                        border {
                            left: 4
                            right: 4
                            top: 4
                            bottom: 4
                        }
                    }
                    Rectangle {
                        height: 1
                        color: Qt.rgba(0, 0, 0, 0.32)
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

                Row {
                    id: quickRow
                    visible: list.quick.length > 0
                    anchors.centerIn: parent
                    topPadding: frame.cozyDark ? Theme.u : Theme.u * 2
                    bottomPadding: frame.cozyDark ? Theme.u : Theme.u * 2
                    spacing: Theme.u
                    Repeater {
                        model: list.quick.length
                        PxMenuTile {
                            required property int index
                            entry: list.quick[index]
                            scale_: list.tileScale
                            highlighted: list.qcurrent === index
                            onTriggered: if (list.menu)
                                list.menu.activateQuick(list, index, -1)
                            onChoiceTriggered: j => {
                                if (list.menu)
                                    list.menu.activateQuick(list, index, j);
                            }
                        }
                    }
                }
            }
            PxMenuItem {
                id: quickLine
                visible: quickHolder.visible && list.items.length > 0
                separator: true
            }

            PxScroll {
                id: scroll
                width: parent.width
                height: list.maxHeight > 0 ? Math.min(rowCol.implicitHeight, Math.max(Theme.u * 24, list.maxHeight - Math.ceil(frame.chrome))) : rowCol.implicitHeight
                contentHeight: rowCol.implicitHeight
                trackColor: list.t.face
                handleColor: list.t.dim
                // a submenu hangs where its entry was: it closes when the rows move
                Connections {
                    target: scroll.flick
                    function onContentYChanged() {
                        if (list.menu)
                            list.menu.collapse(list.level + 1);
                    }
                }

                Column {
                    id: rowCol
                    width: scroll.flick.width
                    Repeater {
                        id: rows
                        model: list.items
                        PxMenuItem {
                            required property var modelData
                            required property int index
                            separator: !!modelData.separator
                            choices: modelData.choices ? Array.from(modelData.choices) : []
                            onChoiceTriggered: j => {
                                if (list.menu)
                                    list.menu.runChoice(list, index, j);
                            }
                            text: modelData.label || ""
                            icon: list.icons ? (modelData.icon || "") : ""
                            hint: modelData.hint || ""
                            keys: modelData.keys || ""
                            submenu: MenuLook.hasKids(modelData)
                            checkable: !!modelData.checkable
                            // a function is read live: the tick follows the setting while open (issue #5)
                            checked: typeof modelData.checked === "function" ? !!modelData.checked() : !!modelData.checked
                            enabled: MenuLook.on(modelData.enabled, true)
                            hoverLights: false
                            highlighted: list.current === index
                            onHoveredChanged: if (hovered && list.menu) {
                                list.qcurrent = -1;
                                list.menu.rowHovered(list, index);
                            }
                            onTriggered: if (list.menu)
                                list.menu.activate(list, index, false)
                        }
                    }
                }
            }
            // …and under them (plugins' QML entries)
            Column {
                id: footCol
                width: parent.width
            }
        }
    }
}

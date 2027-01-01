import QtQuick
import qs.config
import qs.services
import "A11y.js" as A11y

// Menu row: icon + label (+ optional hint or shortcut / check mark / submenu arrow, or a few
// small `choices` buttons on the right instead: the desks 1 2 3 4). separator: true draws a
// line. It wears the colours of the menu it stands in (services/MenuLook: the nearest
// PxMenuList's tokens), classic outside one.
Item {
    id: root

    property string text: ""
    property string icon: ""
    property string hint: ""
    property var keys: ""                   // a shortcut, ["Mod", "T"] or "Mod+T": right-aligned, one format
    property bool separator: false
    property bool submenu: false
    property bool checked: false
    property bool checkable: false
    property bool highlighted: false        // keyboard selection
    property var choices: []                // [{label, checked}]: buttons on the right
    property int choice: Math.max(0, choices.findIndex(c => MenuLook.on(c.checked, false))) // the keyboard's one
    signal choiceTriggered(int index)
    property bool hoverLights: true         // false: only `highlighted` lights it (PxMenuList moves it with the pointer)
    property var tokens: MenuLook.tokensFor(root.parent)
    readonly property var t: tokens || MenuLook.plain
    property real iconScale: 1              // bigger or smaller icons (Start → Fine-tune → Icons)
    readonly property bool hovered: mouse.containsMouse
    readonly property bool lit: ((hoverLights && mouse.containsMouse) || highlighted) && enabled
    readonly property bool serpMenu: Theme.smooth && !Theme.hell && !root.t.hellBox
    readonly property bool cozyDark: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.smooth && !root.t.hellBox && Theme.dark
    readonly property string keyText: MenuLook.keyText(keys)
    signal triggered

    Accessible.role: Accessible.MenuItem
    Accessible.name: A11y.name(text, root, icon)
    Accessible.description: keyText || hint
    Accessible.checkable: checkable
    Accessible.checked: checked
    Accessible.onPressAction: if (enabled)
        triggered()

    width: parent ? parent.width : implicitWidth
    implicitWidth: separator ? Theme.u * 20 : row.implicitWidth + (choiceRow.visible ? choiceRow.implicitWidth : side.implicitWidth) + Theme.u * (24 + root.t.pad - 5)
    implicitHeight: separator ? Theme.u * 5 : Theme.sizeBody + Theme.u * 8
    opacity: enabled ? 1 : 0.45

    Rectangle {
        visible: root.separator && !root.cozyDark && !root.serpMenu
        anchors.verticalCenter: parent.verticalCenter
        x: Theme.u * 2
        width: parent.width - Theme.u * 4
        height: Math.max(1, Theme.u / 2)
        color: root.t.sepLo
        Rectangle {
            y: parent.height
            width: parent.width
            height: parent.height
            color: root.t.sepHi
        }
    }
    // Serpantinum Liquid Glass subtle hairline separator
    Rectangle {
        visible: root.separator && root.serpMenu
        anchors.verticalCenter: parent.verticalCenter
        x: Theme.u * 4
        width: parent.width - Theme.u * 8
        height: 1
        color: Qt.alpha(Theme.text, 0.10)
    }
    // Classic Dark: 2px engraved studio groove with subtle antique-brass center diamond pip
    Item {
        visible: root.separator && root.cozyDark
        anchors.verticalCenter: parent.verticalCenter
        x: Theme.u * 4
        width: parent.width - Theme.u * 8
        height: 4
        Rectangle {
            y: 1
            width: parent.width
            height: 1
            color: Qt.rgba(8 / 255, 6 / 255, 14 / 255, 0.78)
        }
        Rectangle {
            y: 2
            width: parent.width
            height: 1
            color: Qt.rgba(255 / 255, 246 / 255, 224 / 255, 0.14)
        }
        Rectangle {
            anchors.centerIn: parent
            width: 3
            height: 3
            color: "#d4a046"
            opacity: 0.78
        }
    }

    // Classic Dark: refined inset studio row highlight (warm dark accent plate + 2px brass/accent left bar)
    Rectangle {
        visible: !root.separator && root.cozyDark && root.lit
        color: Theme.mix(Theme.faceAlt, Theme.accent, 0.22)
        border.width: 1
        border.color: Qt.alpha(Theme.accent, 0.58)
        anchors {
            fill: parent
            leftMargin: Theme.u * 2
            rightMargin: Theme.u * 2
            topMargin: 1
            bottomMargin: 1
        }
        Rectangle {
            height: 1
            color: "#fff8e6"
            opacity: 0.18
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: 1
            }
        }
        Rectangle {
            width: 2
            color: "#f0c45e"
            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
                margins: 1
            }
        }
    }

    // Serpantinum Liquid Glass rounded hover pill
    Rectangle {
        visible: !root.separator && root.serpMenu && root.lit
        radius: 8
        color: Qt.alpha(Theme.accent, 0.18)
        border.width: 1
        border.color: Qt.alpha(Theme.accent, 0.42)
        anchors {
            fill: parent
            leftMargin: Theme.u * 2
            rightMargin: Theme.u * 2
            topMargin: 1
            bottomMargin: 1
        }
    }

    // the highlight (other themes; Mephisto: forged crimson plate)
    Rectangle {
        visible: !root.separator && !root.cozyDark && !root.serpMenu && (!Theme.mephisto || !root.lit)
        anchors.fill: parent
        color: root.lit ? root.t.lit : Qt.rgba(0, 0, 0, 0)
    }
    Rectangle {
        visible: !root.separator && Theme.mephisto && root.lit
        anchors.fill: parent
        anchors.leftMargin: 2
        anchors.rightMargin: 2
        color: "#4d1714"
        border.width: 1
        border.color: "#0c0505"
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 1
            height: 1
            color: "#d45324"
        }
        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.margins: 1
            width: 2
            color: "#e86a28"
        }
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 1
            height: 1
            color: "#290b0a"
        }
    }

    Row {
        id: row
        visible: !root.separator
        anchors.left: parent.left
        anchors.leftMargin: Theme.u * root.t.pad
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.u * 4
        Item {
            width: Math.round(Theme.u * 12 * root.iconScale)
            height: Math.round(Theme.u * 11 * root.iconScale)
            anchors.verticalCenter: parent.verticalCenter
            // the entry's own icon, checked or not: the tick goes on the right
            PxIcon {
                anchors.centerIn: parent
                exactPixel: root.iconScale !== 1 ? Theme.u * root.iconScale : 0
                visible: root.icon !== ""
                name: root.icon || "heart"
                ink: root.cozyDark ? (root.lit ? "#ffe6a6" : root.t.ink) : (root.lit ? root.t.litInk : root.t.ink)
            }
        }
        PxText {
            id: label
            text: root.text
            color: root.cozyDark ? (root.lit ? "#fff6e6" : root.t.text) : (root.lit ? root.t.litText : root.t.text)
            style: root.t.outlineText !== "transparent" ? Text.Outline : Text.Normal
            styleColor: root.t.outlineText
            anchors.verticalCenter: parent.verticalCenter
            // never under the hint (bigger fonts, a narrow menu): it elides instead
            width: Math.max(0, Math.min(implicitWidth, root.width - x - row.anchors.leftMargin - (choiceRow.visible ? choiceRow.implicitWidth + Theme.u * 9 : side.visible ? side.implicitWidth + Theme.u * 9 : Theme.u * 5)))
            elide: Text.ElideRight
        }
    }
    // the right side: the submenu's arrow, else a check-box entry's tick (room kept for it
    // unticked), else the shortcut keycap pill or the hint
    Item {
        id: side
        readonly property bool tick: root.checkable && !root.submenu
        readonly property bool keyPill: root.cozyDark && !tick && !root.submenu && root.keyText !== ""
        visible: !root.separator && !choiceRow.visible && (root.submenu || tick || hintText.text !== "")
        anchors.right: parent.right
        anchors.rightMargin: Theme.u * 5
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: tick ? check.width : keyPill ? (hintText.implicitWidth + Theme.u * 4) : hintText.implicitWidth
        implicitHeight: parent.height
        PxIcon {
            id: check
            visible: side.tick && root.checked
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            name: "check"
            ink: root.cozyDark ? "#f0c45e" : (root.lit ? root.t.litInk : root.t.ink)
        }
        // Classic Dark: miniature recessed pixel keycap pill for keyboard shortcuts
        Rectangle {
            visible: side.keyPill
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: hintText.implicitWidth + Theme.u * 4
            height: hintText.implicitHeight + Theme.u * 2
            color: root.lit ? Theme.mix(Theme.sunken, Theme.accent, 0.22) : Theme.mix(Theme.sunken, "#000000", 0.25)
            border.width: 1
            border.color: root.lit ? Qt.alpha("#f0c45e", 0.55) : Qt.alpha(Theme.text, 0.16)
        }
        PxText {
            id: hintText
            visible: !side.tick
            text: root.submenu ? "▸" : root.keyText || root.hint
            kind: side.keyPill ? "tiny" : "body"
            dim: !root.lit && !side.keyPill
            color: root.cozyDark ? (root.submenu ? (root.lit ? "#f0c45e" : Theme.textDim) : root.lit ? "#fff0c8" : Theme.textDim) : (root.lit ? root.t.litText : root.t.dim)
            style: root.t.outlineText !== "transparent" ? Text.Outline : Text.Normal
            styleColor: root.t.outlineText
            anchors.right: parent.right
            anchors.rightMargin: side.keyPill ? Theme.u * 2 : 0
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    // the choices: small boxes, the current one filled, the keyboard's one outlined
    Row {
        id: choiceRow
        visible: !root.separator && root.choices.length > 0
        anchors.right: parent.right
        anchors.rightMargin: Theme.u * 4
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.u
        z: 2
        Repeater {
            model: root.choices
            Rectangle {
                id: chip
                required property var modelData
                required property int index
                readonly property bool on: MenuLook.on(modelData.checked, false)
                width: Math.max(Theme.u * 9, chipText.implicitWidth + Theme.u * 4)
                height: Theme.u * 9
                color: on ? Theme.accent : chipMouse.containsMouse ? Qt.alpha(Theme.accent, 0.3) : Qt.alpha(root.t.lo, 0.5)
                border.width: root.highlighted && root.choice === index ? Theme.u : Math.max(1, Theme.u / 2)
                border.color: root.highlighted && root.choice === index ? root.t.litText : root.t.edge
                PxText {
                    id: chipText
                    anchors.centerIn: parent
                    kind: "tiny"
                    text: chip.modelData.label || ""
                    color: chip.on ? Theme.selectText : root.lit ? root.t.litText : root.t.text
                }
                MouseArea {
                    id: chipMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.choiceTriggered(chip.index)
                }
            }
        }
    }

    MouseArea {
        id: mouse
        visible: !root.separator
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: root.triggered()
    }
}

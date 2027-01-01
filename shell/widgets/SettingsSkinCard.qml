import QtQuick
import qs.config
import qs.services

// A card to pick the settings skin (Config.settingsUi.skin): a shot of the desktop in that
// skin (SkinShot) and its name. In the first-run wizard, on the settings home (until
// one is picked) and in Appearance.
Item {
    id: root

    property string skin: "classic"
    property bool small: false          // the picture and a short name
    readonly property alias hovered: mouse.containsMouse
    readonly property bool checked: (Config.settingsUi.skin || "classic") === skin
    signal picked
    activeFocusOnTab: true
    Accessible.role: Accessible.RadioButton
    Accessible.name: (names[skin] || [skin])[0]
    Accessible.checked: checked
    Accessible.onPressAction: if (enabled)
        picked()
    Keys.onSpacePressed: picked()
    Keys.onReturnPressed: picked()
    Keys.onEnterPressed: picked()

    readonly property var names: ({
            "classic": [I18n.t("Классика MephistoOS", "MephistoOS Classic"), I18n.t("32-bit Hi-Bit студия и живая комната", "32-bit Hi-Bit studio & adaptive room")],
            "relic": [I18n.t("Реликвия", "Relic · Cathedral"), I18n.t("кармин, позолота и готический собор", "crimson, antique gold & gothic cathedral")],
            "mephisto": [I18n.t("Мефисто", "Mephisto · Obsidian"), I18n.t("обсидиан, ковка, лава и санктум", "obsidian, forged iron, lava & sanctum")],
            "serp": [I18n.t("Serpantinum", "Serpantinum · Glass"), I18n.t("змей, чешуя и стекло в цветах обоев", "a serpent, scales and glass in the wallpaper's colours")],
            "mosaic": [I18n.t("Мозаика", "Mosaic"), I18n.t("плитки, тонкие линии и цвет обоев", "tiles, thin lines & the wallpaper's colour")]
        })
    readonly property var shortNames: ({
            "classic": I18n.t("Классика", "Classic"),
            "relic": I18n.t("Реликвия", "Relic"),
            "mephisto": I18n.t("Мефисто", "Mephisto"),
            "serp": "Serpantinum",
            "mosaic": I18n.t("Мозаика", "Mosaic")
        })
    implicitWidth: Theme.u * 104
    implicitHeight: pic.y + pic.height + Theme.u * 4 + caption.implicitHeight + (small ? 0 : Theme.u * 3 + hint.twoLines) + Theme.u * 5

    PxBox {
        visible: !Theme.smooth
        anchors.fill: parent
        prominent: root.checked || mouse.containsMouse
        color: root.checked ? Theme.mix(Theme.face, Theme.accent, 0.25) : mouse.containsMouse ? Theme.mix(Theme.face, Theme.accent, 0.1) : Theme.face
        edgeColor: Theme.edge
        hiColor: Theme.hi
        loColor: Theme.lo
        sunken: root.checked
    }
    Rectangle {
        visible: Theme.smooth
        anchors.fill: parent
        radius: 14
        color: root.checked
            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
            : mouse.containsMouse
                ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08)
                : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.03)
        border {
            width: root.checked ? 1.5 : 1
            color: root.checked
                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.72)
                : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, mouse.containsMouse ? 0.20 : 0.10)
        }
        Rectangle {
            height: 1
            radius: 1
            color: Qt.rgba(1, 1, 1, root.checked ? 0.22 : 0.10)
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
    Rectangle {
        anchors.fill: parent
        visible: root.activeFocus
        radius: Theme.smooth ? 14 : 0
        color: "transparent"
        border {
            width: 2
            color: Theme.accent
        }
    }

    SkinShot {
        id: pic
        readonly property int inset: Theme.u * (root.small ? 3 : 4)
        x: inset
        y: inset
        width: parent.width - inset * 2
        height: Math.round(width * 9 / 16)
        skin: root.skin
        lit: root.checked
    }
    PxText {
        id: caption
        anchors.top: pic.bottom
        anchors.topMargin: Theme.u * 4
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width - Theme.u * 6
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: root.small ? root.shortNames[root.skin] || root.skin : (root.names[root.skin] || [root.skin])[0]
        font.bold: true
    }
    PxText {
        id: hint
        // cards side by side are one height, whatever the length of the words
        readonly property real twoLines: implicitHeight * (lineCount < 2 ? 2 : 1)
        visible: !root.small
        anchors.top: caption.bottom
        anchors.topMargin: Theme.u * 3
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width - Theme.u * 6
        horizontalAlignment: Text.AlignHCenter
        text: (root.names[root.skin] || ["", ""])[1]
        kind: "tiny"
        dim: true
        wrapMode: Text.Wrap
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            root.forceActiveFocus();
            root.picked();
        }
    }
}

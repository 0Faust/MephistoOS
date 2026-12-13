import QtQuick
import qs.config
import qs.services

// A card in the look in use (services/Skin, the Theme API): the body of a plugin's widget, a
// popup's panel, a group of rows. Pixel: a raised (or sunken) bevelled PxBox in the theme's face.
// Hell: hell's obsidian box.
// The content goes inside `padding`; the card is as big as its content unless sized:
//   SkinCard { width: Skin.px(220); Column { width: parent.width; PxText { text: "…" } } }
// Its children see settingsSkin, so the shared controls inside take the same look.
Item {
    id: root

    property bool sunken: false
    property bool group: sunken
    // the pixel box's colour (the face, or the well when sunken)
    property color pixelColor: sunken ? Theme.sunken : Theme.face
    property bool shadow: !sunken && !group
    property int padding: Skin.padding
    property real radius: group ? Skin.radius : Skin.cardRadius
    readonly property string settingsSkin: Theme.settingsSkinFor(parent)
    default property alias content: inner.data

    implicitWidth: inner.childrenRect.width + padding * 2
    implicitHeight: inner.childrenRect.height + padding * 2

    // ---- pixel and hell ----
    PxBox {
        anchors.fill: parent
        hell: Skin.hell
        sunken: root.sunken
        shadow: root.shadow && Config.appearance.shadows
        color: Skin.hell ? (root.sunken ? Theme.hellSunken : Theme.hellFace) : root.pixelColor
    }

    Item {
        id: inner
        x: root.padding
        y: root.padding
        width: Math.max(0, root.width - root.padding * 2)
        height: Math.max(0, root.height - root.padding * 2)
    }
}

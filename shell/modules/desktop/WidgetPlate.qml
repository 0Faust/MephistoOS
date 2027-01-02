import QtQuick
import QtQuick.Effects
import qs.config
import qs.services
import qs.widgets

// The desktop widget's other two frames (Settings → Widgets → Frame; DesktopWidgetHost):
//   plate  a plain pixel plate with a hard shadow, no title bar; the widget's name shows on a
//          little tab over its corner while the pointer is on it, in edit mode and in a drag
//   none   nothing at all: the content stands on the wallpaper with a hard pixel shadow under
//          it so it reads on any picture; the tab the same as above
// The whole frame is the handle (under the content: buttons in it still take their clicks).
// In hell (Theme.realm) the plate is the circle's obsidian with its rim, like PxWindow.
Item {
    id: root

    property bool bare: false               // "none"
    property bool hell: false
    property bool fill: true                // false: an input copy over its face draws only what's on top
    property bool shadow: Config.appearance.shadows
    property bool showName: false
    property bool closable: false
    property string title: ""
    property string icon: "heart"
    readonly property bool serpCard: Serp.on
    readonly property int padding: serpCard ? Serp.px(16) : bare ? Theme.u * 2 : Theme.u * 5
    readonly property alias bodyItem: inner
    readonly property alias dragArea: drag
    readonly property int tabHeight: tab.height
    property real above: tab.height         // the room over the frame: with none the tab hangs under it
    signal closeClicked

    // Serpantinum frosted glass card backing for desktop widgets
    GlassPlate {
        visible: root.serpCard && root.fill
        anchors.fill: parent
        radius: Math.min(Serp.px(24), Math.round(Serp.radius * 1.4))
        fill: Serp.cardFill
        rim: Qt.alpha(Serp.text, 0.16)
        toneA: Serp.accent
        toneB: Serp.accent2
        aurora: 1
    }

    PxBox {
        id: plate
        visible: !root.bare && !root.serpCard
        anchors.fill: parent
        flat: true
        color: !root.fill ? "transparent" : Theme.panel
        shadow: root.shadow && root.fill
        shadowSize: Theme.u * 3
    }

    // the whole frame (and the name tab while it shows) moves the widget
    MouseArea {
        id: drag
        anchors.fill: parent
        anchors.topMargin: tab.visible ? Math.min(0, tab.y) : 0
    }

    Item {
        id: inner
        x: root.padding
        y: root.padding
        width: root.width - root.padding * 2
        height: root.height - root.padding * 2
    }
    // none: a hard pixel shadow under the content, so it reads on any wallpaper (the content's
    // own picture, darkened and moved an art pixel down and right, under it)
    ShaderEffectSource {
        id: ink
        visible: false
        sourceItem: root.bare && root.fill && !root.serpCard ? inner : null
        live: true
    }
    MultiEffect {
        visible: root.bare && root.fill && !root.serpCard
        x: inner.x + Theme.u
        y: inner.y + Theme.u
        z: -1
        width: inner.width
        height: inner.height
        source: ink
        brightness: -1
        colorization: 1
        colorizationColor: Theme.dark ? "#000000" : Theme.shadow
        opacity: Theme.dark ? 0.8 : 0.45
    }

    // ---- the name tab over the top-left corner ----
    PxBox {
        id: tab
        visible: root.showName
        x: root.serpCard ? root.padding : root.bare ? 0 : Theme.u * 3
        // Serpantinum: a chip on the card's very edge
        y: root.serpCard ? -Math.round(height / 2) : root.above < height ? root.height - (root.bare ? 0 : plate.ob) : -height + (root.bare ? 0 : plate.ob)
        z: 4
        width: tabRow.implicitWidth + Theme.u * 6
        height: tabRow.implicitHeight + Theme.u * 3
        flat: true
        color: Theme.menuHeader
        corner: root.serpCard ? height / 2 : Math.min(Theme.radius, Math.round(height / 4))
        Row {
            id: tabRow
            anchors.centerIn: parent
            spacing: Theme.u * 2
            PxIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: root.icon
                pixel: Math.max(1, Theme.u - 1)
                ink: Theme.edge
                fill: "#ffffff"
                body: "#ffffff"
            }
            PxText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.title
                kind: "tiny"
                font.bold: true
                font.family: Theme.fontBody
                font.pixelSize: Theme.sizeTiny
                color: Theme.text
            }
        }
    }

    // ---- edit mode: the cross on the top-right corner ----
    PxButton {
        visible: root.closable
        x: root.width - width / 2 - Theme.u * 2
        y: -height / 2 + Theme.u * 2
        z: 5
        compact: true
        icon: "close"
        iconPixel: Math.max(1, Theme.u - 1)
        onClicked: root.closeClicked()
    }
}

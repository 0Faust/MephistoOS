import QtQuick
import Quickshell.Widgets
import qs.config
import qs.services
import qs.widgets

// The frame of a Mosaic widget (DesktopWidgetHost, frame "glass"): no title bar, one rounded sheet.
// Under the panes lie the wallpaper's blurred copy (`frost`, modules/background/WallFrost; none over a
// live wallpaper) and the seams, which light up around the pointer. A widget that isn't made of panes
// (`whole` false: Discord, the chat race, a plugin) gets one clear pane and some room.
// The name shows on a tab over the corner; the whole sheet is the handle.
Item {
    id: root

    property string uid: ""
    property bool whole: true
    property bool plain: false                // a picture: nothing under it
    property bool fill: true
    property bool shadow: Config.appearance.shadows
    property bool showName: false
    property bool closable: false
    property string title: ""
    property string hint: ""                  // a few more words beside the name
    property size cut: Qt.size(0, 0)          // `plain`: what is rounded, in the middle
    property Item frost: null
    property Item area: null                  // what `frost` covers, and the widget stands in
    readonly property int padding: whole || plain ? 0 : Theme.u * 7
    readonly property alias bodyItem: inner
    readonly property alias dragArea: drag
    readonly property int tabHeight: tab.height
    property real above: tab.height
    readonly property real round: Theme.radius * 1.75
    signal closeClicked

    Rectangle {
        visible: root.shadow && root.fill
        x: sheet.x
        y: sheet.y + Theme.u * 2
        width: sheet.width
        height: sheet.height
        radius: root.round
        color: "#000000"
        opacity: Theme.dark ? 0.28 : 0.13
    }
    MouseArea {
        id: drag
        anchors.fill: parent
        anchors.topMargin: tab.visible ? Math.min(0, tab.y) : 0
    }
    ClippingRectangle {
        id: sheet
        anchors.centerIn: parent
        width: root.plain && root.cut.width > 0 ? root.cut.width : parent.width
        height: root.plain && root.cut.height > 0 ? root.cut.height : parent.height
        radius: root.round
        color: "transparent"
        contentUnderBorder: true

        Loader {
            anchors.fill: parent
            active: !!root.frost && root.fill && !root.plain
            sourceComponent: ShaderEffectSource {
                // the part of the small blurred wallpaper that lies under the widget
                readonly property point here: {
                    root.parent.x; root.parent.y; root.x; root.y; root.width;
                    return root.area ? root.mapToItem(root.area, 0, 0) : Qt.point(0, 0);
                }
                readonly property real k: root.area && root.area.width > 0 ? root.frost.width / root.area.width : 0
                sourceItem: root.frost
                sourceRect: Qt.rect(here.x * k, here.y * k, Math.max(1, root.width * root.scale * k), Math.max(1, root.height * root.scale * k))
                smooth: true
            }
        }
        Rectangle {
            visible: root.fill && !root.plain
            anchors.fill: parent
            color: MosaicGlass.colours.seam
        }
        // the light in the seams, around the pointer
        Loader {
            anchors.fill: parent
            active: MosaicGlass.spotUid === root.uid && root.fill && !root.plain && !Theme.highContrast
            sourceComponent: ShaderEffect {
                readonly property real radius: root.round
                readonly property real reach: Theme.u * 75
                readonly property real line: 1.5
                readonly property real face: 0.9
                readonly property vector2d itemSize: Qt.vector2d(width, height)
                readonly property vector2d spot: Qt.vector2d(MosaicGlass.spot.x / root.scale, MosaicGlass.spot.y / root.scale)
                readonly property color tone: MosaicGlass.colours.marka
                fragmentShader: Qt.resolvedUrl("../../../shaders/edge_light.frag.qsb")
            }
        }
        Rectangle {
            visible: !root.whole && !root.plain && root.fill
            anchors.fill: parent
            anchors.margins: 1
            radius: root.round - 1
            // these draw in the theme's own inks: a little less see-through than a pane
            color: Qt.alpha(MosaicGlass.colours.glass.top, Math.max(0.84, MosaicGlass.colours.glass.alpha))
        }
        Item {
            id: inner
            x: root.padding - sheet.x
            y: root.padding - sheet.y
            width: root.width - root.padding * 2
            height: root.height - root.padding * 2
        }
    }

    // ---- the name over the top-left corner ----
    Rectangle {
        id: tab
        visible: root.showName
        x: Theme.u * 4
        // no room above: under the widget
        y: root.above < height + Theme.u ? root.height + Theme.u : -height - Theme.u
        z: 4
        width: tabRow.implicitWidth + Theme.u * 8
        height: tabRow.implicitHeight + Theme.u * 3
        radius: height / 2
        color: Theme.panel
        Row {
            id: tabRow
            anchors.centerIn: parent
            spacing: Theme.u * 3
            PxText {
                text: root.title
                kind: "tiny"
                font.bold: true
            }
            PxText {
                visible: text !== ""
                text: root.hint
                kind: "tiny"
                color: Theme.textDim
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

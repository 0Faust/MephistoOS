import QtQuick
import Quickshell.Widgets
import qs.config
import qs.services
import qs.widgets

// The frame of a Mosaic widget (DesktopWidgetHost, frame "glass"): one calm sheet of frosted glass
// without a title bar. Under it the wallpaper's blurred copy (`frost`, modules/background/WallFrost;
// none over a live wallpaper). The name shows on a tab while the pointer is over the widget; the whole
// sheet is the handle.
Item {
    id: root

    property bool fill: true
    property bool plain: false                // a picture: nothing around it
    property bool shadow: Config.appearance.shadows
    property bool showName: false
    property bool closable: false
    property string title: ""
    property Item frost: null
    property Item area: null                  // what `frost` covers, and the widget stands in
    readonly property int padding: plain ? 0 : Theme.u * 7
    readonly property alias bodyItem: inner
    readonly property alias dragArea: drag
    readonly property int tabHeight: tab.height
    property real above: tab.height
    signal closeClicked

    MouseArea {
        id: drag
        anchors.fill: parent
        anchors.topMargin: tab.visible ? Math.min(0, tab.y) : 0
    }
    Rectangle {
        visible: root.shadow && sheet.visible
        y: Theme.u
        width: parent.width
        height: parent.height
        radius: sheet.radius
        color: "#000000"
        opacity: Theme.dark ? 0.25 : 0.1
    }
    ClippingRectangle {
        id: sheet
        visible: root.fill && !root.plain
        anchors.fill: parent
        radius: Theme.radius * 1.5
        color: "transparent"
        contentUnderBorder: true
        border.width: Theme.liquid ? 0 : 1
        border.color: Qt.alpha(Theme.dark ? "#ffffff" : "#000000", 0.1)
        Loader {
            anchors.fill: parent
            active: !!root.frost && sheet.visible && !Theme.liquid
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
            anchors.fill: parent
            color: Theme.dark ? "#121317" : "#f7f8fa"
            opacity: Theme.glass ? 0.78 : 1
            visible: !pane.active
        }
    }
    // liquid glass: the wallpaper bends at the pane's round edge (shaders/liquid_pane)
    Loader {
        id: pane
        anchors.fill: sheet
        active: !!root.frost && sheet.visible && Theme.liquid
        sourceComponent: ShaderEffect {
            readonly property point here: {
                root.parent.x; root.parent.y; root.x; root.y; root.width;
                return root.area ? root.mapToItem(root.area, 0, 0) : Qt.point(0, 0);
            }
            readonly property var wall: root.frost.texture
            readonly property real radius: sheet.radius
            readonly property real bevel: 26
            readonly property real bend: 46
            readonly property real dark: Theme.dark ? 1 : 0
            readonly property vector2d itemSize: Qt.vector2d(width, height)
            readonly property vector2d origin: Qt.vector2d(here.x, here.y)
            readonly property vector2d deskSize: Qt.vector2d(root.area ? Math.max(1, root.area.width) : 1, root.area ? Math.max(1, root.area.height) : 1)
            readonly property vector4d tint: Theme.dark ? Qt.vector4d(0.07, 0.075, 0.095, 0.44) : Qt.vector4d(0.98, 0.985, 1, 0.52)
            fragmentShader: Qt.resolvedUrl("../../../shaders/liquid_pane.frag.qsb")
        }
    }
    LiquidRim {
        anchors.fill: sheet
        visible: sheet.visible
        radius: sheet.radius
        bevel: 12
    }
    Item {
        id: inner
        x: root.padding
        y: root.padding
        width: root.width - root.padding * 2
        height: root.height - root.padding * 2
    }

    // ---- the name over the top-left corner ----
    Rectangle {
        id: tab
        visible: root.showName
        x: Theme.u * 4
        // no room above: under the widget
        y: root.above < height + Theme.u ? root.height + Theme.u : -height - Theme.u
        z: 4
        width: name.implicitWidth + Theme.u * 8
        height: name.implicitHeight + Theme.u * 3
        radius: height / 2
        color: Theme.panel
        PxText {
            id: name
            anchors.centerIn: parent
            text: root.title
            kind: "tiny"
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

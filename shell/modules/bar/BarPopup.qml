import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// Popup window anchored to a bar item, framed as a small NGO window.
PopupWindow {
    id: root

    required property Item anchorItem
    property string title: ""
    property string panelId: title
    readonly property string outputName: anchorItem && anchorItem.QsWindow.window && anchorItem.QsWindow.window.screen ? anchorItem.QsWindow.window.screen.name : ""
    property string icon: "sparkle"
    property bool above: false
    property bool flatChrome: false
    // a child panel may open over this one without hiding it (the «Ещё» popup)
    property bool keepOpen: false
    property int contentWidth: Theme.u * 140
    property int contentHeight: Theme.u * 80
    default property alias content: holder.data
    readonly property string plainTitle: String(title).replace(/\.(exe|sh|bin)$/i, "")
    readonly property string shownTitle: Theme.mosaic ? plainTitle.charAt(0).toUpperCase() + plainTitle.slice(1) : Theme.relic || Theme.smooth ? plainTitle : title
    Component.onCompleted: PopupManager.registerPopup(root)
    Component.onDestruction: PopupManager.unregisterPopup(root)

    function toggle() {
        PopupManager.toggle(root);
    }

    // a taskbar on the left or the right edge (BarLayout.side): the popup opens beside it, from
    // the item's top down (sliding up where the screen ends)
    property string side: BarLayout.side
    anchor.item: anchorItem
    // opened by a key or a gesture while the bar is tucked away: the place of the bar that comes
    // out, not of the hidden one (the bar then lay over the panel's foot)
    readonly property var barWindow: anchorItem ? anchorItem.QsWindow.window : null
    readonly property real tuck: barWindow && barWindow.slide ? barWindow.slide : 0
    onTuckChanged: if (visible)
        Qt.callLater(anchor.updateAnchor)
    anchor.rect.x: side === "left" ? anchorItem.width + Theme.u * 2 + tuck : side === "right" ? -Theme.u * 2 - tuck : 0
    anchor.rect.y: side ? 0 : above ? -Theme.u * 2 - tuck : anchorItem.height + Theme.u * 2 + tuck
    anchor.rect.width: side ? 1 : anchorItem.width
    anchor.rect.height: side ? anchorItem.height : 1
    anchor.edges: side === "left" ? Edges.Top | Edges.Right : side === "right" ? Edges.Top | Edges.Left : (above ? Edges.Top : Edges.Bottom) | Edges.Right
    anchor.gravity: side === "left" ? Edges.Bottom | Edges.Right : side === "right" ? Edges.Bottom | Edges.Left : (above ? Edges.Top : Edges.Bottom) | Edges.Left
    anchor.adjustment: PopupAdjustment.Slide | PopupAdjustment.Flip
    grabFocus: true
    color: "transparent"
    implicitWidth: flatChrome ? contentWidth + Theme.fit(12) : contentWidth + Theme.u * 3
    implicitHeight: flatChrome ? contentHeight + Theme.fit(12) : win.titleHeight + contentHeight + Theme.pad * 2 + Theme.u * 8
    property bool _closing: false
    function requestClose() {
        if (!visible || _closing)
            return;
        if (Motion.still) {
            visible = false;
            return;
        }
        _closing = true;
        popAnim.stop();
        closeAnim.restart();
    }
    onVisibleChanged: {
        if (visible) {
            _closing = false;
            closeAnim.stop();
            if (PopupManager.active !== root) {
                if (PopupManager.active)
                    PopupManager.close(PopupManager.active);
                PopupManager.active = root;
            }
            if (!Motion.still) {
                popAnim.restart();
            } else {
                win.opacity = 1;
                win.scale = 1;
                flatPanel.opacity = 1;
                flatPanel.scale = 1;
            }
        } else {
            _closing = false;
            closeAnim.stop();
            PopupManager.hidden(root);
        }
    }
    // Mosaic's glass comes out from behind the bar, its blur with it (a blur does not fade)
    readonly property bool fromBar: Theme.glass && !flatChrome && !side
    readonly property real slideFrom: fromBar ? (above ? 1 : -1) * win.height : above ? 6 : -6
    ParallelAnimation {
        id: popAnim
        OpacityAnimator {
            target: root.flatChrome ? flatPanel : win
            from: root.fromBar ? 1 : 0
            to: 1
            duration: Motion.ms(150)
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: root.flatChrome ? flatPanel : winSlide
            property: root.flatChrome ? "_slideY" : "y"
            from: root.slideFrom
            to: 0
            duration: Motion.ms(root.fromBar ? 260 : 165)
            easing.type: root.fromBar ? Easing.OutQuint : Easing.OutCubic
        }
    }
    ParallelAnimation {
        id: closeAnim
        OpacityAnimator {
            target: root.flatChrome ? flatPanel : win
            to: root.fromBar ? 1 : 0
            duration: Motion.ms(105)
            easing.type: Easing.InCubic
        }
        NumberAnimation {
            target: root.flatChrome ? flatPanel : winSlide
            property: root.flatChrome ? "_slideY" : "y"
            to: root.fromBar ? root.slideFrom : root.above ? 4 : -4
            duration: Motion.ms(root.fromBar ? 150 : 105)
            easing.type: Easing.InCubic
        }
        onFinished: {
            if (root._closing) {
                root._closing = false;
                root.visible = false;
            }
        }
    }

    BackgroundEffect.blurRegion: root.flatChrome ? null : Config.appearance.blur ? blurRegion : null
    Region {
        id: blurRegion
        radius: Theme.radius
        item: root.fromBar ? null : win
        y: root.fromBar ? Math.max(0, winSlide.y) : 0
        width: root.fromBar ? win.width : 0
        height: root.fromBar ? Math.max(0, win.height - Math.abs(winSlide.y)) : 0
    }

    PxWindow {
        id: win
        glass: true
        readonly property bool cozyLook: !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.smooth
        visible: !root.flatChrome
        width: root.contentWidth
        height: root.implicitHeight - Theme.u * 3
        transformOrigin: root.above ? Item.Bottom : Item.Top
        title: root.shownTitle
        icon: root.icon
        compact: true
        decor: false
        cozy: cozyLook
        popupChrome: true
        cornerStep: cozyLook ? Theme.u * 2 : 0
        onCloseClicked: PopupManager.close(root)
        focus: !root.flatChrome
        Keys.onEscapePressed: PopupManager.close(root)
        transform: Translate {
            id: winSlide
        }
    }

    Rectangle {
        id: flatPanel
        property real _slideY: 0
        visible: root.flatChrome
        anchors.fill: parent
        transformOrigin: root.above ? Item.Bottom : Item.Top
        color: Theme.menuSurface
        border.color: Theme.menuBorder
        focus: root.flatChrome
        Keys.onEscapePressed: PopupManager.close(root)
        transform: Translate {
            y: flatPanel._slideY
        }

        Item {
            id: flatBody
            anchors.fill: parent
            anchors.margins: Theme.fit(6)
        }
    }

    Item {
        id: holder
        readonly property string settingsSkin: win.settingsSkin
        parent: root.flatChrome ? flatBody : win.bodyItem
        anchors.fill: parent
    }

    RightClickGuard {}
}

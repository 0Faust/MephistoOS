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
    Component.onCompleted: PopupManager.registerPopup(root)
    Component.onDestruction: PopupManager.unregisterPopup(root)

    function toggle() {
        PopupManager.toggle(root);
    }

    // a taskbar on the left or the right edge (BarLayout.side): the popup opens beside it, from
    // the item's top down (sliding up where the screen ends)
    property string side: BarLayout.side
    anchor.item: anchorItem
    anchor.rect.x: side === "left" ? anchorItem.width + Theme.u * 2 : side === "right" ? -Theme.u * 2 : 0
    anchor.rect.y: side ? 0 : above ? -Theme.u * 2 : anchorItem.height + Theme.u * 2
    anchor.rect.width: side ? 1 : anchorItem.width
    anchor.rect.height: side ? anchorItem.height : 1
    anchor.edges: side === "left" ? Edges.Top | Edges.Right : side === "right" ? Edges.Top | Edges.Left : (above ? Edges.Top : Edges.Bottom) | Edges.Right
    anchor.gravity: side === "left" ? Edges.Bottom | Edges.Right : side === "right" ? Edges.Bottom | Edges.Left : (above ? Edges.Top : Edges.Bottom) | Edges.Left
    anchor.adjustment: PopupAdjustment.Slide | PopupAdjustment.Flip
    grabFocus: true
    color: "transparent"
    implicitWidth: flatChrome ? contentWidth + Theme.fit(12) : contentWidth + Theme.u * 3
    implicitHeight: flatChrome ? contentHeight + Theme.fit(12) : win.titleHeight + contentHeight + Theme.pad * 2 + Theme.u * 8
    visible: false
    onVisibleChanged: {
        if (visible && PopupManager.active !== root) {
            if (PopupManager.active)
                PopupManager.close(PopupManager.active);
            PopupManager.active = root;
        }
        if (visible && !Motion.still)
            popAnim.restart();
        if (!visible)
            PopupManager.hidden(root);
    }
    ParallelAnimation {
        id: popAnim
        NumberAnimation {
            target: win
            property: "opacity"
            from: 0
            to: 1
            duration: Motion.ms(110)
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: winSlide
            property: "y"
            from: root.above ? Theme.u * 6 : -Theme.u * 6
            to: 0
            duration: Motion.ms(120)
            easing.type: Easing.OutCubic
        }
    }

    BackgroundEffect.blurRegion: root.flatChrome ? null : Config.appearance.blur ? blurRegion : null
    Region {
        id: blurRegion
        item: win
    }

    PxWindow {
        id: win
        readonly property bool cozyLook: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.serp
        visible: !root.flatChrome
        width: root.contentWidth
        height: root.implicitHeight - Theme.u * 3
        title: (Theme.relic || Theme.serp) ? root.plainTitle : root.title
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
        visible: root.flatChrome
        anchors.fill: parent
        color: Theme.menuSurface
        border.color: Theme.menuBorder
        focus: root.flatChrome
        Keys.onEscapePressed: PopupManager.close(root)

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

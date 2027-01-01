import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// Win98 taskbar, on the edge picked in Settings → Bar (Config.bar.edge, like Windows 10): the
// bottom, the top, or upright on the left or the right (BarContent.vertical). Auto-hide (Bar →
// Auto-hide): the bar slides off its edge leaving a thin line there, windows get the whole
// screen; the pointer at that edge, Start or a bar menu bring it back.
// In hell (BarLayout.hell): the circle's ground with calm plates under the widgets and a
// thin rim along the top (HellBarFrame) — nothing above the bar, nothing over its buttons.
PanelWindow {
    id: win

    required property var modelData
    readonly property bool compact: Config.bar.compactOnVertical && modelData.width < 1300
    readonly property string edge: BarLayout.edge
    readonly property bool vertical: BarLayout.vertical

    readonly property bool autoHide: Config.bar.autoHide
    // what keeps it up: the pointer on it, Start or one of its menus open on this screen
    readonly property bool held: hover.hovered || Shell.startScreen === modelData.name || (PopupManager.active !== null && (!PopupManager.active.outputName || PopupManager.active.outputName === modelData.name)) || PopupManager.registered.some(p => p.visible && p.outputName === modelData.name)
    property bool up: true
    onHeldChanged: {
        if (held) {
            hideLater.stop();
            up = true;
        } else if (autoHide)
            hideLater.restart();
    }
    onAutoHideChanged: {
        if (autoHide && !held)
            hideLater.restart();
        else
            up = true;
    }
    Timer {
        id: hideLater
        interval: Config.bar.autoHideMs
        onTriggered: if (win.autoHide && !win.held)
            win.up = false
    }
    // 0 = shown, 1 = tucked away below the edge (even-velocity OutCubic glide, no 1px creep)
    property real tucked: autoHide && !up ? 1 : 0
    Behavior on tucked {
        NumberAnimation {
            duration: Motion.ms(win.tucked < 0.5 ? 180 : 160)
            easing.type: Easing.OutCubic
        }
    }
    // the line that stays at the edge while it hides, the pointer finds it there
    readonly property int peek: Math.max(2, Theme.u)

    readonly property bool hell: BarLayout.hell
    readonly property int barHeight: Theme.barHeight
    // how deep the bar is from its edge: its height across, its width upright (room for the
    // icons, the clock and the tray's arrow)
    readonly property int thick: vertical ? Theme.u * 36 : barHeight
    // how far it has slid off its edge, towards the outside (subpixel-smooth for GPU Translate)
    readonly property real slide: tucked * (thick - peek)

    screen: modelData
    anchors {
        top: win.edge !== "bottom"
        bottom: win.edge !== "top"
        left: win.edge !== "right"
        right: win.edge !== "left"
    }
    implicitHeight: vertical ? 0 : thick
    implicitWidth: vertical ? thick : 0
    // Auto keeps the bar's depth from windows (implicitHeight, upright implicitWidth). No
    // `exclusiveZone` here: in Quickshell writing it switches exclusionMode back to Normal, so
    // `exclusiveZone: thick` undid Ignore on every start and auto-hide still kept the strip —
    // maximized windows stopped above it and the wallpaper showed there (#72)
    exclusionMode: Shell.dev || autoHide ? ExclusionMode.Ignore : ExclusionMode.Auto
    mask: Region {
        item: hot
    }
    // what takes the pointer: full bar when up, thin edge strip when tucked (commits Wayland
    // input region once on state flip instead of every animation frame!)
    Item {
        id: hot
        readonly property bool shown: !win.autoHide || win.up
        x: win.edge === "right" ? (shown ? 0 : win.width - win.peek) : 0
        y: win.edge === "bottom" ? (shown ? 0 : win.height - win.peek) : 0
        width: win.edge === "left" ? (shown ? win.thick : win.peek) : win.width - x
        height: win.edge === "top" ? (shown ? win.thick : win.peek) : win.height - y
    }
    color: "transparent"
    WlrLayershell.namespace: "mephistoos-bar"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    // the edge it keeps from windows, for the screenshot selector (services/Zones)
    ZoneReport {
        win: win
        key: "taskbar"
    }

    BackgroundEffect.blurRegion: Config.appearance.blur && !Theme.mephisto && (!win.autoHide || win.up) ? blurRegion : null
    Region {
        id: blurRegion
        item: box
    }

    // the pointer over the taskbar, in screen coordinates (Pointer: the demon's
    // glass over the Start button clears up as it comes near)
    HoverHandler {
        id: hover
        onPointChanged: if (hovered)
            Pointer.report("bar", win.modelData.name, (win.edge === "right" ? win.modelData.width - win.width : 0) + point.position.x, (win.edge === "bottom" ? win.modelData.height - win.height : 0) + point.position.y)
        onHoveredChanged: if (!hovered)
            Pointer.left("bar", win.modelData.name)
    }

    PxBox {
        id: box
        width: win.vertical ? win.thick : parent.width
        height: win.vertical ? parent.height : win.thick
        transform: Translate {
            x: win.edge === "left" ? -win.slide : win.edge === "right" ? win.slide : 0
            y: win.edge === "bottom" ? win.slide : win.edge === "top" ? -win.slide : 0
        }
        color: win.hell ? "transparent" : Theme.relic ? Theme.desk : Theme.panel
        corner: 0
        flat: Theme.mosaic && !win.hell || !Theme.relic && (settingsSkin === "windose" || p5 || (Theme.zine && !win.hell))
        hell: win.hell
        outline: false

        // Subtle wallpaper-adaptive 16-bit woven pixel grain across the Classic taskbar
        Image {
            visible: !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.mosaic && !win.hell && Theme.dark
            anchors.fill: parent
            source: visible ? Qt.resolvedUrl("../../assets/classic/surface_grain.png") : ""
            sourceSize: Qt.size(16, 16)
            fillMode: Image.Tile
            opacity: 0.72
            smooth: false
            mipmap: false
        }
        // Subtle gothic damask texture across the Relic taskbar
        Image {
            visible: Theme.relic && !win.hell
            anchors.fill: parent
            source: visible ? Qt.resolvedUrl("../../assets/relic/sanctum_damask_64x64.png") : ""
            sourceSize: Qt.size(64, 64)
            fillMode: Image.Tile
            opacity: Theme.relicDark ? 0.42 : 0.07
            smooth: false
            asynchronous: true
        }
        // Mephisto obsidian masonry taskbar + pulsing lava crack along top edge
        MephistoBarBg {
            visible: Theme.mephisto && !win.hell
            x: -box.inset
            y: -box.inset
            width: box.width
            height: box.height
        }

        Rectangle {
            // Crisp dark outer seam facing the desktop
            visible: !win.hell && !Theme.mephisto && !Theme.mosaic
            width: win.vertical ? Theme.u : box.width
            height: win.vertical ? box.height : Theme.u
            x: win.edge === "left" ? box.width - box.inset - Theme.u : -box.inset
            y: win.edge === "top" ? box.height - box.inset - Theme.u : -box.inset
            color: Theme.relic ? Theme.relicGold : !Theme.zine ? Qt.rgba(8 / 255, 6 / 255, 14 / 255, 0.96) : taskbarContent.pixelBar ? Theme.pixelDivider : Qt.alpha(Theme.text, Theme.dark ? 0.13 : 0.16)
        }
        Rectangle {
            // Classic 16-bit bright specular top bevel along the taskbar edge
            visible: !Theme.relic && !Theme.mephisto && !Theme.mosaic && !win.hell && !win.vertical
            width: box.width
            height: Math.max(1, Theme.u / 2)
            x: -box.inset
            y: win.edge === "top" ? box.height - box.inset - Theme.u - height : Theme.u - box.inset
            color: !Theme.zine ? Qt.rgba(245 / 255, 242 / 255, 255 / 255, 0.34) : Qt.alpha(Theme.text, Theme.dark ? 0.07 : 0.14)
        }
        Rectangle {
            // Classic 16-bit secondary accent-tinted inner step
            visible: !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.mosaic && !win.hell && !win.vertical && Theme.dark
            width: box.width
            height: Math.max(1, Theme.u / 2)
            x: -box.inset
            y: win.edge === "top" ? box.height - box.inset - Theme.u - height * 2 : Theme.u + height - box.inset
            color: Qt.alpha(Theme.accent, 0.24)
        }
        Rectangle {
            // Classic 16-bit bottom recessed lip shadow
            visible: !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.mosaic && !win.hell && !win.vertical && Theme.dark
            width: box.width
            height: Math.max(1, Theme.u / 2)
            x: -box.inset
            y: win.edge === "top" ? -box.inset : box.height - box.inset - height
            color: Qt.rgba(4 / 255, 3 / 255, 10 / 255, 0.55)
        }
        Rectangle {
            visible: Theme.mosaic && !win.hell
            width: win.vertical ? 1 : box.width
            height: win.vertical ? box.height : 1
            x: win.edge === "left" ? box.width - 1 : 0
            y: win.edge === "top" ? box.height - 1 : 0
            color: Qt.alpha(Theme.text, 0.1)
        }
        Rectangle {
            visible: Theme.relic && !win.hell && !win.vertical
            width: box.width
            height: Theme.u
            x: -box.inset
            y: win.edge === "top" ? box.height - box.inset - Theme.u * 2 : Theme.u - box.inset
            color: Theme.relicBronze
            opacity: 0.45
        }
        // hell: the ground, the plates under the widgets, the rim on top
        HellBarFrame {
            visible: win.hell
            x: -box.inset
            y: -box.inset
            width: box.width
            height: box.height
            content: taskbarContent
            rim: win.edge === "top" ? "bottom" : win.edge === "bottom" ? "top" : "all"
        }

        BarContent {
            id: taskbarContent
            anchors.fill: parent
            anchors.leftMargin: win.vertical ? 0 : Theme.u * 2
            anchors.rightMargin: win.vertical ? 0 : Theme.u * 2
            screenName: win.modelData.name
            barWindow: win
            vertical: win.vertical
            compact: win.compact || win.vertical
            itemHeight: Theme.mosaic ? Theme.fit(18) : Theme.fit(15)
        }
    }

    // a press anywhere on the bar closes an open Start of this screen (except on the Start button
    // itself, which toggles Start directly so press-close + release-reopen can never race).
    Item {
        anchors.fill: parent
        z: 1000
        PointHandler {
            id: barDismiss
            acceptedButtons: Qt.AllButtons
            onActiveChanged: {
                if (!active || Shell.startScreen !== win.modelData.name || !StartPrefs.of(StartPrefs.look).clickOutside)
                    return;
                const reg = Shell.startButtons[win.modelData.name];
                if (reg && reg.item && reg.window === win) {
                    const p = reg.item.mapFromItem(win.contentItem, barDismiss.point.position.x, barDismiss.point.position.y);
                    if (p.x >= 0 && p.y >= 0 && p.x <= reg.item.width && p.y <= reg.item.height)
                        return;
                }
                Shell.closeStart();
            }
        }
    }

    RightClickGuard {}
}

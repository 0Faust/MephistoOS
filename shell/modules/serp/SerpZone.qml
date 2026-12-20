import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// serp-skin: the room the islands bar keeps from windows. Exclusive zones on one edge add up:
// the Halo keeps its strip already (HaloWindow), so this keeps only the rest of the bar's height.
// Draws nothing and takes no input.
PanelWindow {
    id: win
    required property var modelData
    readonly property string screenName: modelData.name
    readonly property string haloZoneMode: Config.halo.windows === "maximized" && !WindowConfig.floatAll ? "bar" : Config.halo.windows || "bar"
    readonly property int haloZone: Halo.on(screenName) && Config.halo.reserve && haloZoneMode === "bar" && !Shell.dev ? Halo.strip : 0
    readonly property bool vertical: Serp.barVertical

    screen: modelData
    anchors {
        top: win.vertical || Serp.cfg.barPosition === "top"
        bottom: win.vertical || Serp.cfg.barPosition === "bottom"
        left: !win.vertical || Serp.cfg.barPosition === "left"
        right: !win.vertical || Serp.cfg.barPosition === "right"
    }
    implicitWidth: win.vertical ? 1 : modelData.width
    implicitHeight: win.vertical ? modelData.height : 1
    // the Halo keeping its strip (taller than the islands): nothing more — and never a moment of
    // the full height first, which pushed the Halo down under it at the shell's start
    // only a bar on the Halo's own edge leaves the strip to the Halo; on any other edge the bar
    // keeps its zone itself (before, a bottom bar reserved nothing and windows went under it)
    readonly property bool haloKeeps: Halo.on(screenName) && Config.halo.reserve && haloZoneMode === "bar" && Serp.cfg.barPosition === "top"
    exclusiveZone: Shell.dev || (haloKeeps && !win.vertical) ? 0 : Serp.barHeight
    onExclusiveZoneChanged: Serp.zoneNow = exclusiveZone
    Component.onCompleted: Serp.zoneNow = exclusiveZone
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "mephistoos-serpzone"
    WlrLayershell.layer: WlrLayer.Bottom
    ZoneReport {
        win: win
        key: "serpbar"
    }
    RightClickGuard {}
}

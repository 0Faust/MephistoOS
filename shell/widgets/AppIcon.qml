import QtQuick
import Quickshell
import qs.config
import qs.services

// App icon by app-id / icon name; falls back to a pixel window.
Item {
    id: root

    property string appId: ""
    property string iconName: ""
    property int size: Theme.u * 8
    property string tint: "off"   // off | mono | accent
    // on the hell bar: the circle's sprite ramp instead (HellBarTint), so no app icon turns
    // into a blot or sinks into the plate
    property bool hellBar: false
    layer.enabled: hellBar
    layer.effect: HellBarTint {}

    // the window's pid, when known: services/AppLookup finds a flatpak or a launched .desktop by it
    property int pid: 0
    // (services/AppLookup: the one resolver, kept per app — the entries may come after the icon
    // at a restart: it looks again once they're in)
    readonly property string resolved: AppLookup.icon(appId, pid, iconName)
    readonly property bool classicDefaultArt: root.resolved === "" && root.size >= 24 && !root.hellBar && !Theme.mephisto && !Theme.relic && !Theme.hell && !Theme.zine && !Theme.mosaic && !Serp.on && Theme.dark

    implicitWidth: size
    implicitHeight: size

    TintedImage {
        anchors.fill: parent
        visible: root.resolved !== ""
        source: root.resolved
        size: root.size
        mode: root.hellBar ? "off" : root.tint
    }
    Image {
        anchors.centerIn: parent
        visible: root.classicDefaultArt
        width: 24
        height: 24
        source: visible ? Qt.resolvedUrl("../assets/classic/task_app_default.png") : ""
        sourceSize: Qt.size(24, 24)
        smooth: false
        mipmap: false
    }
    Loader {
        anchors.centerIn: parent
        active: root.resolved === "" && !root.classicDefaultArt
        sourceComponent: PxIcon {
            name: "window"
            pixel: Math.max(1, Math.floor(root.size / 10))
        }
    }
}

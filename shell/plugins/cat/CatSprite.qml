import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.widgets
import "."
import "Frames.js" as Frames

// Animated cat: idle below walk threshold, walks, then runs faster with load.
// While the demon rules it is a puppy Cerberus (Frames.cerberus*): three heads, ember
// eyes, in the circle's colours — walking and running the same way; asleep he lies still
// (no zzz blinking: in hell things move rarely).
Item {
    id: root

    property var plugin
    property int pixel: Theme.u
    readonly property int walkAt: plugin ? plugin.get("walk", 15) : 15
    readonly property int runAt: Math.max(walkAt + 1, plugin ? plugin.get("run", 60) : 60)
    readonly property real cpu: Cpu.percent
    readonly property string pace: cpu < walkAt ? "idle" : cpu < runAt ? "walk" : "run"
    readonly property int frameMs: pace === "walk" ? 380 - (cpu - walkAt) / Math.max(1, runAt - walkAt) * 200 : 160 - (cpu - runAt) / Math.max(1, 100 - runAt) * 105
    readonly property color fur: plugin && plugin.get("colorMode", "theme") === "custom" ? plugin.get("color", "#e8a24c") : Theme.accent4
    readonly property bool hell: Angel.demon
    readonly property bool mephistoCat: Theme.mephisto && !hell
    readonly property bool popupMode: pixel >= Theme.u * 3
    readonly property real ps: Theme.artScaleV5(Screen.devicePixelRatio)
    readonly property int mephistoW: Math.round((popupMode ? 120 : 44) * ps)
    readonly property int mephistoH: Math.round((popupMode ? 68 : 26) * ps)
    readonly property int mephistoIdx: pace === "idle" ? (frame % 2) : (2 + (frame % 5))
    property color ink: fur
    // a cat in a popup takes the bar cat's frames, so the two walk and sleep in step (#82)
    property Item master: null
    property int frame: master ? master.frame : 0
    // shown on a screen: a cat in a closed popup or tucked bar stands still
    readonly property bool onScreen: visible && !Motion.still && !!Window.window && Window.window.visible && Window.window.height > 4

    implicitWidth: mephistoCat ? mephistoW : (hell ? cerberus.width : sprite.width)
    implicitHeight: mephistoCat ? mephistoH : ((hell ? cerberus.height : sprite.height) + pixel)

    Timer {
        interval: Math.max(50, root.frameMs)
        running: root.pace !== "idle" && root.onScreen && !root.master && (!root.mephistoCat || Config.appearance.mephistoAnim)
        repeat: true
        onTriggered: root.frame = (root.frame + 1) % 5
    }
    Timer {
        // slow zzz / breathing blink while asleep (paused in reduced motion; the Cerberus sleeps without it)
        interval: root.mephistoCat ? 950 : 700
        running: root.pace === "idle" && root.onScreen && !Motion.calm && !root.hell && !root.master && (!root.mephistoCat || Config.appearance.mephistoAnim)
        repeat: true
        onTriggered: root.frame = (root.frame + 1) % 2
    }

    Item {
        id: mephistoClip
        visible: root.mephistoCat
        width: root.mephistoW
        height: root.mephistoH
        clip: true
        Image {
            x: -root.mephistoIdx * mephistoClip.width
            y: 0
            width: mephistoClip.width * 7
            height: mephistoClip.height
            source: mephistoClip.visible ? Qt.resolvedUrl(Quickshell.shellPath(root.popupMode ? "assets/mephisto/cat_infernal_popup.png" : "assets/mephisto/cat_infernal_bar.png")) : ""
            sourceSize: root.popupMode ? Qt.size(840, 68) : Qt.size(308, 26)
            smooth: false
            mipmap: false
        }
    }

    PxIcon {
        id: sprite
        visible: !root.hell && !root.mephistoCat
        pixel: root.pixel
        bitmap: !visible ? Frames.sleep : root.pace === "idle" ? Frames.sleep.map((r, i) => root.frame === 1 && i < 2 ? r.replace(/y/g, ".") : r) : Frames.run(root.frame)
        // "from the theme": the fur of the bar's icons (their 'f'), so the cat reads as one of them
        body: root.plugin && root.plugin.get("colorMode", "theme") === "custom" ? root.fur : Theme.mosaic && !Theme.dark ? Theme.textDim : Theme.dark ? Theme.toneOf("classic", "faceAlt") : Theme.toneOf("classic", "sunken")
        fill: Theme.accent
        fill3: Theme.accent2
        light: "#ffffff"
        y: root.pace !== "idle" && root.frame % 2 === 1 ? 0 : root.pixel
    }
    CerberusSprite {
        id: cerberus
        visible: root.hell
        pixel: root.pixel
        frame: visible ? root.frame : 0
        asleep: !visible || root.pace === "idle"
        alert: visible && root.pace === "run"
        blink: visible && root.frame === 1
        y: root.pace !== "idle" && root.frame % 2 === 1 ? 0 : root.pixel
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.modules.y2k

// serp-skin: the boot screen under the serp skin («Пробуждение», in modules/y2k/BootScreen's
// window and on its clock `p`): a drop of light falls out of the dark, rings run out as on water,
// the drop opens into a halo that fills with light round from its top (the progress), the halo
// rises to where the Halo lives and the screen opens in a circle onto the desktop. The picture is
// one shader (shaders/serp_boot.frag) over the wallpaper as through frosted glass; the words are
// the skin's font. The show, its timing, its once-a-login and its click to skip stay the author's.
Item {
    id: root

    property real p: 0
    property string screenName: ""
    readonly property bool opensDesktop: true

    readonly property real m: Math.min(width, height)
    readonly property real cy: height * 0.42

    // the wallpaper in screen space (the glass's own backdrop), on even with the glass off
    SerpBackdrop {
        id: wallBack
        screenName: root.screenName
        active: true
        blur: 0
    }

    ShaderEffect {
        anchors.fill: parent
        property real p: root.p
        property size resolution: Qt.size(width, height)
        property color accent: Serp.accent
        property color base: Serp.crust
        property real haloY: Serp.barHeight / 2
        property real wallOn: wallBack.ready ? 1 : 0
        property variant wall: wallBack.texture
        fragmentShader: Qt.resolvedUrl("shaders/serp_boot.frag.qsb")
    }

    // the words under the halo
    BootWords {
        width: parent.width * 0.8
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.cy + root.m * 0.17 * 0.30 + root.m * 0.07
        size: root.m * 0.05
        p: root.p
        until: 0.80
        titleFont: Serp.font
        bodyFont: Serp.font
        ink: Serp.text
        dim: Qt.alpha(Serp.text, 0.78)
        crisp: false
    }
}

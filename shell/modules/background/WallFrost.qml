import QtQuick
import QtQuick.Effects
import qs.config
import qs.services

// The wallpaper once more, small and blurred: what Mosaic's widgets show through their glass
// (modules/desktop/mosaic/MosaicPlate takes its part of it). Made once per picture; it lies under the
// wallpaper, which covers it.
Item {
    id: root

    property string path: ""
    readonly property bool ready: pic.status === Image.Ready
    // liquid glass: larger and softened less, for the bend at a pane's edge has to be seen in it
    readonly property bool liquid: Theme.liquid
    // the whole of it as a texture, one for all the widgets (MosaicPlate's shader)
    readonly property alias texture: tex
    width: 240
    height: 135

    Image {
        id: pic
        anchors.fill: parent
        visible: false
        source: {
            const s = root.path ? Wallpapers.still(root.path, new Date()) : "";
            return s.startsWith("/") ? "file://" + s : s;
        }
        fillMode: Wallpapers.fillMode
        sourceSize: Qt.size(width, height)
        asynchronous: true
        retainWhileLoading: true
    }
    MultiEffect {
        anchors.fill: parent
        source: pic
        blurEnabled: true
        blur: 1
        blurMax: root.liquid ? 24 : 12
        saturation: 0.35
        autoPaddingEnabled: false
        id: soft
    }
    ShaderEffectSource {
        id: tex
        width: 1
        height: 1
        opacity: 0
        sourceItem: root.liquid ? soft : null
        smooth: true
    }
}

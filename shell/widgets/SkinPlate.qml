import QtQuick
import qs.config
import "Plates.js" as Plates

// One plate of the theme's chrome (art/chrome: a frame, a key, a well, a switch…) stretched over
// this item: the corners keep their art pixels, a `tile` plate repeats along its length.
Item {
    id: root

    property string plate: "key"
    property string skin: Theme.plates
    property int k: Theme.plateScale
    readonly property var info: skin !== "" && Plates.plates[skin][plate] || null
    readonly property int naturalWidth: info ? info.w * k : 0
    readonly property int naturalHeight: info ? info.h * k : 0

    BorderImage {
        readonly property var s: root.info ? root.info.s : [0, 0, 0, 0]
        width: Math.ceil(root.width / root.k)
        height: Math.ceil(root.height / root.k)
        transformOrigin: Item.TopLeft
        scale: root.k
        source: root.visible && root.info && width > 0 && height > 0 ? Qt.resolvedUrl("../assets/chrome/" + root.skin + "/" + root.plate + ".png") : ""
        // (slices that meet in a small box: each side gives way, the corners are cut, not squeezed)
        border.left: Math.min(s[0], Math.floor(width / 2))
        border.right: Math.min(s[2], Math.floor(width / 2))
        border.top: Math.min(s[1], Math.floor(height / 2))
        border.bottom: Math.min(s[3], Math.floor(height / 2))
        horizontalTileMode: root.info && root.info.tile ? BorderImage.Repeat : BorderImage.Stretch
        verticalTileMode: BorderImage.Stretch
        smooth: false
    }
}

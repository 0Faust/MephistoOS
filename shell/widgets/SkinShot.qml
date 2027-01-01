import QtQuick
import Quickshell.Widgets
import qs.config

// A theme as it looks on a real desktop: a shot of it (assets/skins, 16:9), framed.
ClippingRectangle {
    id: root

    property string skin: "classic"
    property bool lit: false
    implicitWidth: Theme.u * 96
    implicitHeight: Math.round(width * 9 / 16)
    radius: Theme.smooth ? 8 : 0
    color: Theme.sunken
    border {
        width: lit ? 2 : 1
        color: lit ? Theme.accent : Theme.smooth ? Qt.alpha(Theme.text, 0.14) : Theme.edge
    }
    Image {
        anchors.fill: parent
        source: Qt.resolvedUrl("../assets/skins/" + root.skin + ".jpg")
        // (one size for every place it stands in: a resize doesn't read the file again)
        sourceSize: Qt.size(960, 540)
        fillMode: Image.PreserveAspectCrop
        smooth: true
        mipmap: true
        asynchronous: true
        retainWhileLoading: true
    }
}

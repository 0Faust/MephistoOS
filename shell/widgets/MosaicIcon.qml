import QtQuick
import qs.config
import "MosaicIcons.js" as Lines

// One line icon (MosaicIcons.js) at an exact size, for what is drawn only in the Mosaic look.
Image {
    id: root

    property string name: "info"
    property color ink: Theme.text
    property real size: 20
    property real stroke: Lines.stroke(size)

    width: Math.round(size)
    height: width
    sourceSize: Qt.size(width * 2, width * 2)
    source: Lines.url(name, Theme.hex(ink), stroke)
    opacity: ink.a
    mipmap: true
    retainWhileLoading: true
}

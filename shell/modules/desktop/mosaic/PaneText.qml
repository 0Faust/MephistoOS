import QtQuick
import qs.config
import qs.widgets

// Words on a pane (`on`), in its ink; `soft` the quieter ink, `px` a size of its own (thin numbers).
PxText {
    property var on
    property bool soft: false
    property int px: 0
    property bool thin: false
    color: !on ? Theme.text : soft ? on.soft : on.ink
    font.family: px > 0 ? Theme.fontTitle : kind === "tiny" ? Theme.fontTiny : Theme.fontBody
    font.pixelSize: px > 0 ? Theme.fontPx(px, Theme.fontTitle) : basePx
    font.weight: thin ? Font.Light : font.bold ? Font.Bold : Font.Normal
}

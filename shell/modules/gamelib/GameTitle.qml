import QtQuick
import qs.config

// A game's name: the largest of the theme's sizes that fits in `room`, two lines at the smallest
GameText {
    id: root

    property real room: 800
    property var steps: gothic ? [84, 63, 42] : Theme.smooth ? [46, 38, 30] : [54, 45, 36]
    property int pair: 0                     // up to this size it may take two lines
    readonly property real full: measure.implicitWidth + 2
    readonly property int step: {
        const i = steps.findIndex(s => full * s / steps[0] <= room * (s <= pair ? 1.7 : 1));
        return i < 0 ? steps.length - 1 : i;
    }
    role: "title"
    font.pixelSize: steps[step]
    width: Math.min(room, Math.ceil(full * steps[step] / steps[0] * 1.02) + 4)
    wrapMode: Text.Wrap
    maximumLineCount: 2
    elide: Text.ElideRight
    lineHeight: gothic ? 0.85 : 1
    GameText {
        id: measure
        visible: false
        font.family: root.font.family
        font.weight: root.font.weight
        font.letterSpacing: root.font.letterSpacing
        font.pixelSize: root.steps[0]
        text: root.text
        renderType: root.renderType
    }
}

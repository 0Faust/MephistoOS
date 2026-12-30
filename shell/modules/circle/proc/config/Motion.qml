pragma Singleton

import QtQuick
import Quickshell

// The overlay process's stand-in for config/Motion: the shell's level (CircleLink sets it). The
// real one writes Config and runs mephisto-game-mode.
Singleton {
    property bool calm: false
    property bool still: false
    readonly property string level: still ? "off" : calm ? "calm" : "full"
    readonly property int durMicro: still ? 0 : 90
    readonly property int durMenu: still ? 0 : 185
    readonly property int durPanel: still ? 0 : 230
    readonly property int durClose: still ? 0 : 120
    function ms(duration) {
        return still ? 0 : duration;
    }
}

pragma Singleton

import QtQuick
import Quickshell
import qs.config

// angel-niri: the windows spring a pixel or two on each kick of the music (Settings → Windows →
// «Windows on the kick»; off by default). The compositor rescales them as they are drawn
// (src/window_pulse.rs), nothing is drawn twice; fullscreen windows stay put. Asked once whether
// the running angel-niri knows the action: an older one or stock niri answers Err, and it stays off.
Singleton {
    id: root

    // Umbriel has no live window-scale pulse effect yet.
    property bool supported: false
    readonly property bool on: false
}

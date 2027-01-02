import QtQuick
import Quickshell
import qs.services
import qs.widgets

// serp-skin: Serpantinum desktop shell (per-screen bar/zone/dock/panels/osd/deskstrip
// via SerpDesktop) plus single-screen Settings and Clipboard overlays.
Scope {
    SerpDesktop {}

    LazyLoader {
        active: Serp.on && Serp.settingsOpen
        SerpSettings {}
    }
    // the clipboard history (Mod+V…) in the skin's look; MephistoOS's own steps aside (LazyWindows)
    Linger {
        id: clipKeep
        when: Serp.on && Shell.clipboardOpen
    }
    LazyLoader {
        active: clipKeep.alive
        SerpClipboard {}
    }
}

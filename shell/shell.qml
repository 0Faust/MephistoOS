//@ pragma UseQApplication
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services
import qs.modules.background
import qs.modules.bar
import qs.modules.workspace
import qs.modules.island
import qs.modules.halo
import qs.widgets

// MephistoOS — real AngelOS shell, adapted to Umbriel via the adapter.
// Stage 1 minimal: background + bar only. Other modules are added later.
ShellRoot {
    settings.watchFiles: Quickshell.env("ANGELOS_DEV") === "1"

    Background {}
    Bar {}
    IslandProbe {}
    IslandEar {}
    HaloHost {}

    // The adapter owns the theme. Keep the AngelOS skin in step with it so a
    // `mephisto-ctl theme relic|classic` switches the real panel.
    Connections {
        target: Niri
        function onStateChanged() {
            const theme = Niri.state ? Niri.state.theme : "";
            if (theme !== "classic" && theme !== "relic")
                return;
            if (Config.settingsUi.skin !== theme)
                Config.settingsUi.skin = theme;
        }
    }
}

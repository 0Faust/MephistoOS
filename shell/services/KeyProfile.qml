pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.config

// MephistoOS runs on Umbriel: shortcuts are configured in ~/.config/mephistoos/umbriel-desktop.toml and
// passed to the compositor by session/mephistoos-session.sh. Older builds tried to swap niri
// key profiles from QML (scripts/keyprofile.py), but the niri templates are gone and that
// script failed on every start. Keep the small read-only API the UI uses.
Singleton {
    id: root

    readonly property bool live: false
    readonly property string want: "pixel"
    property string profile: "pixel"
    property string error: ""
    property string pendingSkin: ""
    readonly property bool busy: false

    function profileFor(skin) {
        return "pixel";
    }

    function refuse(reason) {
        error = reason;
        console.warn("MephistoOS keys:", reason);
    }

    function selectSkin(skin) {
        const next = ["classic", "relic", "mephisto", "serp", "mosaic"].includes(skin) ? skin : "classic";
        Config.settingsUi.skin = next;
        Config.settingsUi.skinChosen = true;
        return "ok";
    }

    function sync() {}
    function apply(p) {}
}

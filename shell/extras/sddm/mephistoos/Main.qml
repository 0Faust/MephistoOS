import QtQuick
import QtQuick.Window

// MephistoOS login (SDDM). The MephistoOS, Gothic, 2004, Quiet, Sanctuary, Inferno and Broadcast
// looks are picked in MephistoOS (Settings → Lock → Login screen) and
// kept in theme.conf's `look` — theme.conf.user (a link into walls/, the user's own part of
// the theme) overrides it, so changing the look needs no password:
//   mephisto  a dark castle under a blood moon, embers and a system-style login panel (MephistoLook.qml)
//   mosaic    the wallpaper, a light clock, a round portrait and one field (MosaicLook.qml)
//   gothic    a bronze portrait medallion whose rings answer the password, a serif clock (GothicLook.qml)
//   retro     MephistoOS 98: the logon dialog of a Y2K desktop (RetroLook.qml)
//   quiet     just the wallpaper, a big clock and a slim field (QuietLook.qml)
//   sanctuary a bright stone-and-gold MephistoOS shrine (legacy HeavenLook.qml, being reworked)
//   inferno   an ember-lit MephistoOS look (legacy HellLook.qml, being reworked)
//   broadcast the MephistoOS broadcast waiting room (legacy StreamLook.qml, being reworked)
// Each look is a whole screen of its own; the login state they share is Greeter.qml.
Rectangle {
    id: root

    width: Screen.width
    height: Screen.height
    color: "#000000"

    function conf(key, fallback) {
        const v = typeof config !== "undefined" && config ? config[key] : undefined;
        return v === undefined || v === null || String(v) === "" ? fallback : String(v);
    }
    readonly property var looks: ({
            "classic": "ClassicLook.qml",
            "mosaic": "MosaicLook.qml",
            "mephisto": "MephistoLook.qml",
            "gothic": "GothicLook.qml",
            "retro": "RetroLook.qml",
            "quiet": "QuietLook.qml",
            "sanctuary": "HeavenLook.qml",
            "inferno": "HellLook.qml",
            "broadcast": "StreamLook.qml"
        })
    readonly property var lookAliases: ({
            "heaven": "sanctuary",
            "hell": "inferno",
            "stream": "broadcast"
        })
    readonly property string requestedLook: conf("look", "mephisto")
    readonly property string look: looks[root.requestedLook] ? root.requestedLook
        : root.lookAliases[root.requestedLook] || "mephisto"
    // the login is on the primary screen; the others get the look's second screen
    // (theme.conf role=login|cam pins it: a preview of one or the other)
    // The main screen picked in MephistoOS (`mephistoos sddm primary`: walls/theme.conf.user) wins over
    // X's own pick, found by the monitor's serial, then its name, then the output name (X's
    // names are not niri's): exactly one screen must answer, or SDDM's primaryScreen decides
    function matches(s, key, want) {
        return want !== "" && !!s && String(s[key] || "") === want;
    }
    function pickedBy(key, want) {
        const all = Qt.application.screens || [];
        const hits = all.filter(s => matches(s, key, want));
        return hits.length === 1 ? hits[0] : null;
    }
    readonly property var picked: pickedBy("serialNumber", conf("primarySerial", "")) || pickedBy("model", conf("primaryModel", "")) || pickedBy("name", conf("primary", ""))
    property bool primary: conf("role", "") === "cam" ? false : conf("role", "") === "login" ? true : picked ? picked.name === Screen.name : typeof primaryScreen === "undefined" ? true : !!primaryScreen
    readonly property int u: view.item ? view.item.u : 1

    Loader {
        id: view
        objectName: "look"
        anchors.fill: parent
        source: root.looks[root.look]
        focus: true
        onLoaded: item.primary = Qt.binding(() => root.primary)
        // a look that does not load (a broken edit): the default MephistoOS look
        onStatusChanged: if (status === Loader.Error && source.toString().indexOf("MephistoLook") < 0)
            source = "MephistoLook.qml"
    }
}

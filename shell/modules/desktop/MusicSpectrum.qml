pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services
import qs.widgets

// The music widget's spectrum (MusicWidget: alone at S, under the player at L), from cava (raw
// ASCII output). Sound comes through
// scripts/audio-tap.py: pw-record of an output's monitor, a whole multichannel
// interface or one channel pair → FIFO → cava. cava's own `source = <sink>`
// silently fell back to the default *input*, i.e. the microphone.
// In hell (Theme.realm) the bars are dried blood; a loud one's top block is the one accent.
// cava and the tap stop while nobody can see the desk (locked, fullscreen game) and in the
// eco mode (services/Power: two processes and 30 frames a second for looks),
// and run only in the widget's face (`face`, DesktopWidgetHost) — its input copy (shown over
// the player's buttons) would share the FIFO and the config. A watchdog restarts a
// cava that stopped printing frames (B4).
Item {
    id: root

    property string screenName
    property var widget
    property bool face: true                 // the input copy draws nothing and runs nothing
    property int rows: 14                    // the pixel bars' height, in blocks
    property real fitWidth: 0                // > 0: the bars stretch to this width
    readonly property bool passive: true     // nothing to click: no input copy needed
    // music on pause: cava at 30 frames a second drew flat bars (16.10); the tests have no player
    property bool music: Lyrics.playing
    readonly property bool paused: Shell.stillScreen(screenName) || Shell.desktopCovered(screenName) || Power.eco || !music || Motion.still
    readonly property bool live: visible && face && !paused
    // the same spectrum on another screen shares one cava (services/SpectrumHub): only the leader runs it
    readonly property string key: source + "|" + bars
    readonly property bool leads: live && SpectrumHub.lead[key] === root
    onLiveChanged: {
        count(live);
        if (!live) {
            levels = [];
            pending = null;
        }
    }
    // Hysteresis around leads: 350ms start settle, 3s stop cooldown so quick window/workspace
    // switches don't repeatedly kill & cold-spawn audio-tap.py + cava + pw-record.
    property bool procWanted: false
    Timer {
        id: leadsGate
        interval: root.leads ? 350 : 3000
        onTriggered: {
            root.procWanted = root.leads;
            if (root.procWanted) {
                root.writeConf();
            } else {
                restart.stop();
                restart.interval = 2000;
                proc.running = false;
                proc.lastLine = "";
            }
        }
    }
    onLeadsChanged: {
        if (leads === procWanted)
            leadsGate.stop();
        else
            leadsGate.restart();
    }
    Connections {
        target: SpectrumHub
        enabled: root.live && !root.leads
        function onFrame(k, v) {
            if (k === root.key)
                root.pending = v;
        }
    }
    // the bars move on the desk's one clock (services/DeskClock), with the live wallpaper of the
    // same window: cava's newest frame waits in `pending` for the next tick — on a clock of its
    // own the window drew a frame for the scene and another for the bars
    property var pending: null
    property bool counted: false
    property string joinedKey: ""
    onKeyChanged: if (counted) {
        SpectrumHub.leave(joinedKey, root);
        joinedKey = key;
        SpectrumHub.join(key, root);
    }
    function count(on) {
        if (on === counted)
            return;
        counted = on;
        DeskClock.spectra += on ? 1 : -1;
        if (on) {
            joinedKey = key;
            SpectrumHub.join(key, root);
        } else {
            SpectrumHub.leave(joinedKey, root);
        }
        feed();
    }
    // what everything plays: LiveBeat hears its kicks here instead of a cava of its own
    readonly property bool feedsBeat: source === ""
    property bool fed: false
    function feed() {
        const want = counted && feedsBeat;
        if (want === fed)
            return;
        fed = want;
        LiveBeat.feeders += want ? 1 : -1;
    }
    onFeedsBeatChanged: feed()
    Component.onDestruction: count(false)
    Connections {
        target: DeskClock
        enabled: root.pending !== null
        function onTick() {
            root.levels = root.pending;
            root.pending = null;
        }
    }
    readonly property int bars: widget && widget.settings && widget.settings.bars ? widget.settings.bars : 32
    // "" = everything the computer plays (see audio-tap.py for the other specs)
    readonly property string source: widget && widget.settings && widget.settings.source ? widget.settings.source : ""
    property var levels: []
    property bool missing: false
    readonly property string conf: Quickshell.env("HOME") + "/.cache/mephistoos/cava-" + (widget ? widget.uid : "x") + ".conf"
    readonly property string fifo: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/angelos-cava-" + (widget ? widget.uid : "x") + ".fifo"

    readonly property int block: Theme.u * 2
    readonly property int blockGap: Math.max(1, Theme.u / 2)
    readonly property int barW: fitWidth > 0 ? Math.max(Theme.u, Math.floor((fitWidth - Theme.u * (bars - 1)) / bars)) : Theme.u * 2
    implicitWidth: fitWidth > 0 ? fitWidth : Theme.u * 6 * bars / 2 + Theme.u * 4
    implicitHeight: rows * (block + blockGap) + Theme.u * 9

    FileView {
        id: confFile
        path: root.conf
        preload: false
        atomicWrites: true
        onSaved: proc.running = root.procWanted
    }
    property bool ready: false
    property string written: ""
    function writeConf() {
        if (!ready || !procWanted)
            return;
        proc.running = false;
        const fps = Motion.calm ? 12 : 20;
        const text = ["[general]", "bars = " + bars, "framerate = " + fps, "sensitivity = 70", "autosens = 1", "[input]", "method = fifo", "source = " + root.fifo, "sample_rate = 22050", "sample_bits = 16", "[output]", "method = raw", "raw_target = /dev/stdout", "data_format = ascii", "ascii_max_range = 100", "bar_delimiter = 59", "frame_delimiter = 10", "channels = mono", "[smoothing]", "noise_reduction = 60", ""].join("\n");
        // the same text again (back from the lock, sleep, a fullscreen game): FileView writes
        // nothing and sends no `saved`, so cava never came back (B4) — start it right away
        if (text === written) {
            proc.running = true;
            return;
        }
        written = text;
        confFile.setText(text);
    }
    Component.onCompleted: {
        ready = true;
        count(live);
        // the lead came before ready: writeConf skipped, schedule it now
        if (leads && !procWanted)
            leadsGate.restart();
    }
    onBarsChanged: writeConf()
    onSourceChanged: writeConf()

    property double lastFrame: 0
    property int starts: 0                   // the self-test counts them
    Process {
        id: proc
        command: ["python3", Quickshell.shellDir + "/scripts/audio-tap.py", "run", "--conf", root.conf, "--fifo", root.fifo, root.source]
        property double startedAt: 0
        onStarted: {
            root.starts++;
            root.lastFrame = Date.now();
            startedAt = Date.now();
        }
        // the same frame again (silence prints zeros 30 times a second) changes nothing on screen:
        // no new levels, no frame drawn
        property string lastLine: ""
        stdout: SplitParser {
            onRead: line => {
                root.lastFrame = Date.now();
                if (line === proc.lastLine)
                    return;
                proc.lastLine = line;
                const v = line.split(";").filter(s => s !== "").map(n => parseInt(n) / 100);
                root.pending = v;
                SpectrumHub.frame(root.key, v);
                if (root.feedsBeat)
                    LiveBeat.feed(v[0] || 0);
            }
        }
        onExited: code => {
            if (code === 127) {
                root.missing = true;
            } else if (root.procWanted) {
                // a tap that ends right away (no sound server, the sink gone) is tried again
                // later and later, up to a minute — not every 2 s for ever; a run that lasted
                // brings the 2 s back
                restart.interval = Date.now() - startedAt > 15000 ? 2000 : Math.min(60000, restart.interval * 2);
                restart.start();
            }
        }
    }
    Timer {
        id: restart
        interval: 2000
        onTriggered: proc.running = root.procWanted
    }
    // the watchdog: a running cava prints 20 frames a second, silence included — 6 s without
    // one is a hang (a stuck tap, a stuck cava): start over. And whatever path forgot to
    // start it while the desk is shown, this does
    readonly property int stallMs: 6000
    Timer {
        interval: 2000
        repeat: true
        running: root.procWanted && !root.missing
        onTriggered: {
            if (proc.running && Date.now() - root.lastFrame > root.stallMs) {
                console.warn("cava widget " + (root.widget ? root.widget.uid : "") + ": no frames for " + Math.round((Date.now() - root.lastFrame) / 1000) + " s, restarting");
                proc.running = false;
            } else if (!proc.running && !restart.running && root.written !== "") {
                proc.running = true;
            }
        }
    }

    PxText {
        visible: root.missing
        anchors.centerIn: parent
        text: I18n.t("нужен cava: sudo pacman -S cava", "needs cava: sudo pacman -S cava")
        dim: true
    }

    Row {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Theme.u
        Repeater {
            model: root.bars
            Item {
                id: bar
                required property int index
                readonly property real v: root.levels[index] || 0
                width: root.barW
                height: root.height
                // in silence a dim floor, so the widget never stands empty
                // Mosaic: one smooth bar, a dot in silence
                Rectangle {
                    visible: Theme.mosaic && !Theme.hell
                    anchors.bottom: parent.bottom
                    width: bar.width
                    height: Math.max(width, Math.min(1, bar.v) * parent.height)
                    radius: width / 2
                    color: bar.v > 0 ? Theme.accent : Qt.alpha(Theme.text, 0.2)
                }
                Rectangle {
                    visible: stack.count === 0 && !(Theme.mosaic && !Theme.hell)
                    anchors.bottom: parent.bottom
                    width: bar.width
                    height: root.block
                    color: Theme.hell ? Qt.alpha(Theme.hellBlood, 0.35) : Qt.alpha(Theme.accent2, 0.25)
                }
                // stacked pixel blocks, pink at the bottom fading to cyan at the top. `rows` blocks
                // made once, the lit ones shown: a Repeater over the count destroyed and made
                // every block of a bar again each time its level moved — 30 times a second
                Column {
                    id: stack
                    readonly property int count: Math.min(root.rows, Math.round(bar.v * root.rows))
                    anchors.bottom: parent.bottom
                    spacing: root.blockGap
                    Repeater {
                        model: Theme.mosaic && !Theme.hell ? 0 : root.rows
                        Rectangle {
                            required property int index
                            // the Column stacks downwards and skips the hidden: the first lit
                            // block is the top one, `index` as it was counted from the top
                            readonly property int lit: index - (root.rows - stack.count)
                            visible: lit >= 0
                            width: bar.width
                            height: root.block
                            color: !Theme.hell ? Theme.mix(Theme.accent2, Theme.accent, (lit + 1) / root.rows) : lit === 0 && stack.count > root.rows * 0.65 ? Theme.hellAccent : Theme.hellBlood
                        }
                    }
                }
            }
        }
    }
}

pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Keyboard / mouse / touchpad settings living in Umbriel's umbriel-desktop.toml ([input.*]).
Singleton {
    id: root

    readonly property string file: Quickshell.shellDir + "/../session/umbriel-desktop.toml"
    property var state: ({})
    property string log: ""
    readonly property bool loaded: !!state.loaded

    readonly property string layouts: state.layouts || "us"
    readonly property string options: state.options || ""
    readonly property int repeatDelay: state.repeatDelay !== undefined ? state.repeatDelay : 600
    readonly property int repeatRate: state.repeatRate !== undefined ? state.repeatRate : 25
    readonly property bool numlock: !!state.numlock
    readonly property string accelProfile: state.accelProfile || "adaptive"
    readonly property real accelSpeed: state.accelSpeed !== undefined ? state.accelSpeed : 0.0
    readonly property bool focusFollowsMouse: !!state.focusFollowsMouse
    readonly property bool naturalScroll: !!state.naturalScroll
    readonly property bool touchpadOff: !!state.touchpadOff

    function tpFlag(name) {
        const flags = state.tpFlags || ({});
        return !!flags[name];
    }
    function tpValue(name, def) {
        const values = state.tpValues || ({});
        return values[name] !== undefined && values[name] !== null ? String(values[name]) : def;
    }

    readonly property var switchOptions: [
        {
            "label": "Caps Lock",
            "value": "grp:caps_toggle"
        },
        {
            "label": "Alt+Shift",
            "value": "grp:alt_shift_toggle"
        },
        {
            "label": "Ctrl+Shift",
            "value": "grp:ctrl_shift_toggle"
        },
        {
            "label": "Win+Space",
            "value": "grp:win_space_toggle"
        },
        {
            "label": "Alt+Space",
            "value": "grp:alt_space_toggle"
        },
        {
            "label": I18n.t("Правый Alt", "Right Alt"),
            "value": "grp:toggle"
        },
        {
            "label": I18n.t("Правый Ctrl", "Right Ctrl"),
            "value": "grp:rctrl_toggle"
        },
        {
            "label": I18n.t("не переключать", "Do not switch"),
            "value": ""
        }
    ]
    readonly property var extraOptions: [
        {
            "label": I18n.t("Caps Lock = Escape", "Caps Lock = Escape"),
            "value": "caps:escape"
        },
        {
            "label": "Caps Lock = Ctrl",
            "value": "ctrl:nocaps"
        },
        {
            "label": I18n.t("Compose на правом Alt", "Compose on Right Alt"),
            "value": "compose:ralt"
        },
        {
            "label": I18n.t("Индикатор раскладки на Scroll Lock", "Layout indicator on Scroll Lock"),
            "value": "grp_led:scroll"
        }
    ]
    readonly property var knownLayouts: ["us", "ru", "ua", "by", "kz", "de", "fr", "es", "it", "pl", "cz", "gb", "jp", "kr", "cn", "tr", "ge", "am", "il", "gr"]

    function refresh() {
        if (!reader.running)
            reader.running = true;
    }
    Component.onCompleted: refresh()

    // changes: {layouts, options, repeatDelay, repeatRate, numlock, accelProfile, accelSpeed, focusFollowsMouse, naturalScroll, touchpadOff, touchpad}
    function save(ch) {
        if (ch && ch.numlock)
            numlockKick.restart();
        writer.command = ["python3", Quickshell.shellDir + "/scripts/mephisto-input.py", JSON.stringify(ch || ({}))];
        writer.running = true;
    }

    Process {
        id: reader
        command: ["python3", Quickshell.shellDir + "/scripts/mephisto-input.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.state = JSON.parse(text);
                } catch (e) {}
            }
        }
    }

    Process {
        id: writer
        stdout: StdioCollector {
            onStreamFinished: if (text)
                root.log = text.trim()
        }
        stderr: StdioCollector {
            onStreamFinished: if (text)
                root.log = text.trim()
        }
        onExited: root.refresh()
    }

    property string numlockState: ""
    Timer {
        id: numlockKick
        interval: 1200
        onTriggered: if (!Shell.dev)
            numlocker.running = true
    }
    Timer {
        running: root.loaded && root.numlock && !Shell.dev
        interval: 3000
        onTriggered: numlockOnce.running = true
    }
    Process {
        id: numlockOnce
        command: ["sh", "-c", 'm="${XDG_RUNTIME_DIR:-/tmp}/mephistoos-numlock"; [ -e "$m" ] && exit 1; : > "$m"']
        onExited: code => {
            if (code === 0)
                numlocker.running = true;
        }
    }
    Process {
        id: numlocker
        command: ["python3", Quickshell.shellDir + "/scripts/numlock.py", "ensure"]
        stdout: StdioCollector {
            onStreamFinished: root.numlockState = text.trim()
        }
    }

    FileView {
        id: view
        path: root.file
        printErrors: false
        watchChanges: true
        onFileChanged: root.refresh()
    }
}

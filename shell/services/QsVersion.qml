pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Is the Quickshell under MephistoOS new enough (scripts/qs-version.sh, the installer asks the
// same)? Older than 0.3.2 runs, but without its crash fixes: one notification per version
// found, and Settings → System → This computer says it next to the version.
Singleton {
    id: root

    property string state: ""                // ok | old | too-old | missing; "" = not asked yet
    property string found: ""
    property string want: ""
    property bool qtMismatch: false
    property bool _qtNotified: false
    readonly property bool outdated: state === "old" || state === "too-old"
    readonly property string advice: qtMismatch ? I18n.t("Quickshell собран под другую версию Qt6 — пересобери пакет (paru -Sa --rebuild quickshell-git)", "Quickshell was built against a different Qt6 version — rebuild the package (paru -Sa --rebuild quickshell-git)") : !outdated ? "" : I18n.t("Quickshell %1 старее %2: обнови пакет quickshell — в %2 исправлены падения блокировки, перезагрузки и звука", "Quickshell %1 is older than %2: update the quickshell package — %2 fixes crashes of the lock, reloads and sound").arg(found).arg(want)

    function check() {
        probe.running = true;
        if (Quickshell.env("MEPHISTO_TEST") !== "1")
            compatProbe.running = true;
    }

    Process {
        id: probe
        command: ["sh", Quickshell.shellDir + "/scripts/qs-version.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim().split(/\s+/);
                root.found = p[1] && p[1] !== "-" ? p[1] : "";
                root.want = p[2] || "";
                root.state = p[0] || "";
                root.warnOnce();
            }
        }
    }

    Process {
        id: compatProbe
        command: ["quickshell", "--private-check-compat"]
        property string out: ""
        stdout: StdioCollector {
            onStreamFinished: compatProbe.out += text
        }
        stderr: StdioCollector {
            onStreamFinished: compatProbe.out += text
        }
        onExited: code => {
            root.qtMismatch = code !== 0 || /must be rebuilt|built against Qt/i.test(compatProbe.out);
            compatProbe.out = "";
            root.warnOnce();
        }
    }

    function warnOnce() {
        if (!Config.ready || Quickshell.env("MEPHISTO_TEST") === "1")
            return;
        if (qtMismatch && !_qtNotified) {
            _qtNotified = true;
            Quickshell.execDetached(["notify-send", "-a", "MephistoOS", "-i", "dialog-warning", I18n.t("Требуется пересборка Quickshell", "Quickshell rebuild needed"), advice]);
            return;
        }
        if (!outdated || Config.system.qsWarned === found)
            return;
        Config.system.qsWarned = found;
        Quickshell.execDetached(["notify-send", "-a", "MephistoOS", "-i", "dialog-warning", I18n.t("Устаревший Quickshell", "Quickshell is outdated"), advice]);
    }
    // settings.json may come after the answer
    Connections {
        target: Config
        function onReadyChanged() {
            root.warnOnce();
        }
    }
    Component.onCompleted: check()
}

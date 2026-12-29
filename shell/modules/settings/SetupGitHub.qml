pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services

// First-run GitHub CLI (`gh`) login & private settings sync (scripts/mephisto-gh-sync.py).
// Uses `gh auth login --web` with device code + QR code (qrencode) right inside SetupWizard.
Scope {
    id: root

    // "" asking | no-gh | no-login | waiting | ready | error
    property string state: ""
    property string login: ""
    property string repo: ""
    property bool hasBackup: false
    property string code: ""
    property string error: ""
    property string syncBusy: ""      // "" | "push" | "pull"
    property string syncMsg: ""
    readonly property string deviceUrl: "https://github.com/login/device"
    readonly property string qrPath: Config.cacheDir + "/github-device-qr.png"
    property bool qrReady: false
    readonly property string script: Quickshell.shellDir + "/scripts/mephisto-gh-sync.py"
    readonly property bool settled: state === "ready"

    function refresh() {
        if (signIn.running || syncProc.running)
            return;
        status.running = false;
        status.running = true;
    }
    function startLogin() {
        error = "";
        code = "";
        syncMsg = "";
        state = "waiting";
        if (!qrReady)
            qr.running = true;
        signIn.running = true;
    }
    function cancel() {
        signIn.running = false;
        code = "";
        state = "no-login";
    }
    function syncPush() {
        if (syncProc.running)
            return;
        error = "";
        syncBusy = "push";
        syncMsg = I18n.t("Сохраняю настройки в приватный репозиторий…", "Pushing settings to private repository…");
        syncProc.command = ["python3", root.script, "push"];
        syncProc.running = true;
    }
    function syncPull() {
        if (syncProc.running)
            return;
        error = "";
        syncBusy = "pull";
        syncMsg = I18n.t("Восстанавливаю настройки из GitHub…", "Restoring settings from GitHub…");
        syncProc.command = ["python3", root.script, "pull"];
        syncProc.running = true;
    }

    Process {
        id: status
        command: ["python3", root.script, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = String(text || "").trim();
                let d = null;
                if (raw.startsWith("{"))
                    d = JSON.parse(raw);
                if (!d) {
                    root.state = "no-gh";
                    return;
                }
                if (!d.gh) {
                    root.state = "no-gh";
                    return;
                }
                root.login = String(d.login || "");
                root.repo = String(d.repo || "");
                root.hasBackup = !!d.has_backup;
                root.state = root.login ? "ready" : "no-login";
            }
        }
    }
    Process {
        id: signIn
        command: ["gh", "auth", "login", "--hostname", "github.com", "--git-protocol", "https", "--web"]
        environment: ({
                "BROWSER": "true",
                "GH_PROMPT_DISABLED": "1"
            })
        stderr: SplitParser {
            onRead: line => {
                const m = line.match(/one-time code:\s*(\S+)/);
                if (m)
                    root.code = m[1];
            }
        }
        stdout: SplitParser {
            onRead: line => {
                const m = line.match(/one-time code:\s*(\S+)/);
                if (m)
                    root.code = m[1];
            }
        }
        onExited: code => {
            if (root.state !== "waiting")
                return;
            if (code === 0) {
                root.state = "";
                root.refresh();
            } else {
                root.state = "error";
                root.error = I18n.t("Вход в GitHub не завершился", "The GitHub login did not finish");
            }
        }
    }
    Process {
        id: syncProc
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = String(text || "").trim();
                let d = null;
                if (raw.startsWith("{"))
                    d = JSON.parse(raw);
                const mode = root.syncBusy;
                root.syncBusy = "";
                if (d && d.ok) {
                    root.hasBackup = true;
                    const cnt = Array.isArray(d.files) ? d.files.length : 0;
                    root.syncMsg = mode === "push"
                        ? I18n.t("Сохранено в ", "Saved to ") + (d.repo || root.repo) + " (" + cnt + I18n.t(" файлов) ✓", " files) ✓")
                        : I18n.t("Восстановлено из ", "Restored from ") + (d.repo || root.repo) + " (" + cnt + I18n.t(" файлов) ✓", " files) ✓");
                } else {
                    root.error = (d && d.error) ? String(d.error) : I18n.t("Ошибка синхронизации GitHub", "GitHub sync error");
                    root.syncMsg = "";
                }
            }
        }
    }
    Process {
        id: qr
        command: ["sh", "-c", 'command -v qrencode >/dev/null && mkdir -p "$(dirname "$1")" && qrencode -o "$1" -s 8 -m 2 "$2"', "sh", root.qrPath, root.deviceUrl]
        onExited: code => root.qrReady = code === 0
    }
}

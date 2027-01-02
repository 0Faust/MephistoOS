pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "AiAgents.js" as Logic

// What the AI agents are doing now (the «Now» list of the AI centre) and a word when one of them
// has finished or waits for the user. One watcher reads the agents' own records
// (scripts/ai-agents.py); «exact» adds a line to an agent's settings (scripts/ai-hooks.py).
Singleton {
    id: root

    property var agents: []         // ordered: waiting first
    property var exact: ({})        // {claude: {on, file}, codex: {…}}
    property int viewers: 0         // lists on the screen now
    property double now: Date.now()
    property string hookError: ""
    readonly property bool hookBusy: hooker.running

    property var _known: null

    function windowOf(agent) {
        return Logic.windowOf(agent, Niri.windows);
    }
    // open AI windows that no agent of the list runs in
    readonly property var otherWindows: {
        const own = agents.map(a => windowOf(a));
        return AiHub.aiWindows.filter(w => !own.includes(w.id));
    }
    function goTo(agent) {
        const id = windowOf(agent);
        if (id >= 0)
            Niri.focusWindow(id);
    }
    function nameOf(agent) {
        return {
            "claude": "Claude Code",
            "codex": "Codex",
            "opencode": "OpenCode",
            "antigravity": "Antigravity",
            "freebuff": "freebuff"
        }[agent] || agent;
    }
    function stateText(a) {
        switch (a.state) {
        case "waiting":
            return I18n.t("ждёт вас", "waiting for you");
        case "error":
            return I18n.t("ошибка", "error");
        case "working":
            return a.quiet ? I18n.t("молчит ", "silent for ") + a.quiet + I18n.t(" мин", " min") : I18n.t("работает", "working");
        case "done":
            return I18n.t("закончил", "done");
        case "stopped":
            return I18n.t("остановлен", "stopped");
        }
        return I18n.t("открыт", "open");
    }
    // how long it has been so
    function timeText(a) {
        const min = Math.floor(Math.max(0, now - a.since) / 60000);
        const span = min < 60 ? min + I18n.t(" мин", " min") : Math.floor(min / 60) + I18n.t(" ч ", " h ") + (min % 60) + I18n.t(" мин", " min");
        if (a.state === "open")
            return "";
        if (a.state === "working" && a.quiet)
            return I18n.t("всего ", "in all ") + span;
        if (a.state === "working" || a.state === "waiting")
            return min < 1 ? I18n.t("меньше минуты", "under a minute") : span;
        return min < 1 ? I18n.t("только что", "just now") : span + I18n.t(" назад", " ago");
    }
    function about(a) {
        return [a.project, a.title].filter(s => s).join(" · ");
    }
    // what «exact» does to an agent's settings, before it is done
    function exactText(agent) {
        const how = exact[agent];
        if (!how)
            return "";
        const file = how.file.replace(Quickshell.env("HOME"), "~");
        if (how.on)
            return I18n.t("Включено: ", "On: ") + nameOf(agent) + I18n.t(" сразу сообщает, когда ждёт вашего ответа. Наши строки в файле ", " tells at once when it waits for your answer. Our lines are in ") + file + I18n.t("; «Убрать» вынет только их.", "; “Remove” takes out only them.") + (agent === "codex" ? I18n.t(" Если Codex ещё не спрашивал о них, подтвердите их в нём один раз: команда /hooks.", " If Codex has not asked about them yet, allow them there once: the command /hooks.") : "");
        return nameOf(agent) + I18n.t(" сможет сразу сообщать, когда ждёт вашего ответа. Для этого в файл ", " can tell at once when it waits for your answer. For that, four lines go into ") + file + I18n.t(" добавятся четыре строки. Остальное в нём не изменится, копия прежнего сохранится.", ". The rest of the file stays, and a copy of it is kept.") + (agent === "codex" ? I18n.t(" Потом в Codex их надо один раз подтвердить: команда /hooks.", " Then allow them once in Codex: the command /hooks.") : I18n.t(" Подействует в новых сеансах.", " Works in new sessions."));
    }
    function setExact(agent, on) {
        if (hooker.running)
            return;
        hookError = "";
        hooker.command = ["python3", Quickshell.shellDir + "/scripts/ai-hooks.py", on ? "install" : "remove", agent];
        hooker.running = true;
    }

    function _take(line) {
        let j;
        try {
            j = JSON.parse(line);
        } catch (e) {
            return;
        }
        now = Date.now();
        const front = j.agents.filter(a => {
            const id = windowOf(a);
            return id >= 0 && id === Niri.focusedWindowId;
        }).map(a => a.key);
        const out = Logic.news(_known, j.agents, front);
        _known = out.known;
        agents = Logic.order(j.agents);
        exact = j.exact;
        if (Config.ai.notify)
            out.news.forEach(_tell);
    }
    function _tell(a) {
        const head = nameOf(a.agent) + ": " + stateText(a);
        const id = windowOf(a);
        // the shell's popup goes at its time, the notification stays in the list: --wait ends with `timeout`
        const cmd = ["timeout", "900", "notify-send", "-a", nameOf(a.agent), "-i", a.state === "error" ? "dialog-error" : a.state === "waiting" ? "dialog-question" : "dialog-information", "--wait"];
        if (id >= 0)
            cmd.push("-A", "default=" + I18n.t("К окну", "Go to window"));
        teller.createObject(root, {
            "agent": a,
            "command": cmd.concat(["--", head, about(a)])
        });
    }

    Component {
        id: teller
        Process {
            id: said
            property var agent
            running: true
            stdout: SplitParser {
                onRead: line => {
                    if (line.trim() === "default")
                        root.goTo(said.agent);
                }
            }
            onRunningChanged: if (!running)
                Qt.callLater(said.destroy)
        }
    }
    Process {
        id: watcher
        running: Config.ready && !DemoGuard.nested && (Config.ai.notify || root.viewers > 0)
        command: ["python3", Quickshell.shellDir + "/scripts/ai-agents.py", "--watch", "2"]
        stdout: SplitParser {
            onRead: line => root._take(line)
        }
        // a stop is not news: what finished meanwhile is not told on the next start
        onRunningChanged: if (!running)
            root._known = null
    }
    Process {
        id: hooker
        stderr: StdioCollector {
            onStreamFinished: root.hookError = text.trim().split("\n").slice(-1)[0]
        }
    }
    Timer {
        interval: 20000
        repeat: true
        running: root.viewers > 0
        triggeredOnStart: true
        onTriggered: root.now = Date.now()
    }
}

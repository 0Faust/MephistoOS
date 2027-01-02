pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.config

// AI Command Hub (Mod+Ctrl+A, `mephisto aihub`): unified full overlay for all AI
// companions (OpenCode, Codex, Claude, Celestia, Open LLM) plus live Niri AI windows.
Singleton {
    id: root

    property bool open: false
    property string activeId: ""

    readonly property var plugins: BarLayout.aiPlugins
    readonly property var activePlugin: plugins.find(p => p.id === activeId) || (plugins.length ? plugins[0] : null)

    readonly property var aiWindows: Niri.windows.filter(w => {
        const hay = (String(w.app_id || "") + " " + String(w.title || "")).toLowerCase();
        return /(?:antigravity|opencode|codex|claude|chatgpt|gemini|freebuff|ollama|cursor|windsurf|perplexity|celestia)/.test(hay);
    })

    function shortName(p) {
        if (!p)
            return "";
        const raw = I18n.label(p.name) || p.id;
        return raw.replace(/\s+Companion$/i, "").trim();
    }

    function toggle() {
        if (open)
            close();
        else
            show();
    }
    function show() {
        if (Shell.locked || Shell.setupLocked)
            return;
        open = true;
    }
    function close() {
        open = false;
    }
    function nextPlugin() {
        if (plugins.length < 2)
            return;
        const idx = Math.max(0, plugins.findIndex(p => p.id === (activePlugin ? activePlugin.id : "")));
        activeId = plugins[(idx + 1) % plugins.length].id;
    }
    function jumpToWindow(winId) {
        Niri.focusWindow(winId);
        close();
    }
    function launchCli(cmd) {
        const term = Config.system.terminal || "kitty";
        Quickshell.execDetached([term, "-e", "sh", "-c", cmd + "; exec $SHELL"]);
        close();
    }
}

pragma Singleton
import QtQuick
import qs.config
import qs.services

QtObject {
    id: root
    property var context: null
    readonly property string type: "plugin:mephistoos-typer"
    readonly property var papers: DesktopWidgets.widgets.filter(w => w.type === root.type && w.settings && w.settings.text)
    readonly property string draft: context ? String(context.get("draft", "")) : ""
    readonly property string folder: context ? String(context.get("folder", Config.home + "/Documents/Typer")) : (Config.home + "/Documents/Typer")
    readonly property var savedTabs: context ? context.get("tabs", []) : []
    readonly property string activeTabId: context ? String(context.get("activeTabId", "")) : ""
    readonly property var archive: context ? context.get("paperArchive", []) : []
    property bool editorOpen: false
    property var fading: []
    property string newest: ""
    property string error: ""

    function _defaultTabs() {
        const legacyText = context ? String(context.get("docText", "")) : "";
        const legacyTitle = context ? String(context.get("docTitle", "note.md")) : "note.md";
        return [{
            id: "tab-1",
            title: legacyTitle || "note.md",
            path: "",
            text: legacyText || draft || "",
            dirty: false
        }];
    }

    function tabs() {
        return Array.isArray(savedTabs) && savedTabs.length > 0 ? savedTabs : _defaultTabs();
    }

    function activeTab() {
        const list = tabs();
        return list.find(t => t.id === activeTabId) || list[0];
    }

    function _saveTabs(list, activeId) {
        if (!context)
            return;
        context.set("tabs", list);
        if (activeId !== undefined)
            context.set("activeTabId", activeId);
    }

    function newTab(title, path, text) {
        const list = tabs().slice();
        const id = "tab-" + Date.now().toString(36) + list.length;
        list.push({
            id: id,
            title: title || ("note-" + (list.length + 1) + ".md"),
            path: path || "",
            text: text || "",
            dirty: false
        });
        _saveTabs(list, id);
        return id;
    }

    function openDocument(path, name, text) {
        const list = tabs().slice();
        const existing = list.find(t => t.path && t.path === path);
        if (existing) {
            _saveTabs(list, existing.id);
            return existing.id;
        }
        return newTab(name || "note.md", path, text);
    }

    function selectTab(id) {
        if (!context)
            return;
        context.set("activeTabId", id);
    }

    function cycleTab(delta) {
        const list = tabs();
        if (list.length < 2)
            return;
        const cur = list.findIndex(t => t.id === activeTab().id);
        const next = (cur + delta + list.length) % list.length;
        selectTab(list[next].id);
    }

    function closeTab(id) {
        const list = tabs().filter(t => t.id !== id);
        if (!list.length) {
            const fresh = [{ id: "tab-" + Date.now().toString(36), title: "note.md", path: "", text: "", dirty: false }];
            _saveTabs(fresh, fresh[0].id);
            return;
        }
        const nextActive = activeTabId === id ? list[Math.max(0, list.length - 1)].id : activeTabId;
        _saveTabs(list, nextActive);
    }

    function updateTab(id, patch) {
        const list = tabs().map(t => t.id === id ? Object.assign({}, t, patch) : t);
        _saveTabs(list);
    }

    function setFolder(path) {
        if (context && path)
            context.set("folder", String(path));
    }

    function setDraft(text) { if (context && text !== draft) context.set("draft", text); }
    function openEditor() { editorOpen = true; }
    function closeEditor() { editorOpen = false; }

    function finishPending() {
        for (const entry of archive)
            if (entry.uid && DesktopWidgets.byUid(entry.uid)) DesktopWidgets.remove(entry.uid);
        for (const paper of papers)
            if (paper.depth === "deep") DesktopWidgets.setDepth(paper.uid, "");
    }
    function move(uid, x, y) {
        if (!Number.isFinite(x) || !Number.isFinite(y)) return;
        Config.desktop.widgets = (Config.desktop.widgets || []).map(w => w.uid === uid
            ? Object.assign({}, w, {x:x,y:y}) : w);
    }
    function pin(text, screen) {
        error = "";
        text = String(text).trim();
        if (!context || !text) return "";
        if (text.length > 8000) { error = "Для бумажки — до 8000 символов."; return ""; }
        const before = new Set(DesktopWidgets.widgets.map(w => w.uid));
        DesktopWidgets.add(type, screen || Niri.focusedOutput || Shell.primaryName);
        const added = DesktopWidgets.widgets.find(w => w.type === type && !before.has(w.uid));
        if (!added) { error = "Не получилось прикрепить заметку."; return ""; }
        DesktopWidgets.setFrame(added.uid, "none");
        DesktopWidgets.setDepth(added.uid, "");
        DesktopWidgets.setSetting(added.uid, "text", text);
        DesktopWidgets.setSetting(added.uid, "created", Date.now());
        newest = added.uid;
        setDraft("");
        return added.uid;
    }
    function dismiss(uid) {
        if (!context || fading.includes(uid)) return;
        const paper = DesktopWidgets.byUid(uid);
        if (!paper || paper.type !== type) return;
        context.set("paperArchive", archive.concat([{uid: uid, text: paper.settings.text, screen: paper.screen,
            x: paper.x, y: paper.y, created: paper.settings.created}]).slice(-20));
        fading = fading.concat([uid]);
        dismissTimer.restart();
    }
    function restore() {
        if (!context || !archive.length || fading.length) return "";
        const copy = archive.slice(), saved = copy.pop(), before = draft;
        const uid = pin(saved.text, saved.screen);
        if (!uid) return "";
        setDraft(before);
        move(uid, saved.x, saved.y);
        context.set("paperArchive", copy);
        return uid;
    }
    property Timer dismissTimer: Timer {
        interval: Skin.ms(160) + 10
        onTriggered: {
            const ids = root.fading;
            root.fading = [];
            for (const uid of ids) DesktopWidgets.remove(uid);
        }
    }
}

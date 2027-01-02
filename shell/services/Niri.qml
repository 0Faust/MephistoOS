pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "TabKey.js" as TabKey

// MephistoOS: Niri facade backed by the Umbriel adapter.
//
// MephistoOS QML speaks to niri through this singleton.  On MephistoOS the only
// process that touches the compositor IPC is adapter/mephisto_adapter.py, so
// this file keeps the public MephistoOS API but reads the adapter snapshot and
// sends adapter actions.  Umbriel window ids are strings; MephistoOS expects
// numbers, so each raw id gets a stable numeric alias for the shell.
Singleton {
    id: root

    readonly property string socketPath: Quickshell.env("MEPHISTO_ADAPTER_SOCKET")
        || ((Quickshell.env("XDG_RUNTIME_DIR") || "") + "/mephistoos-adapter/control.sock")
    readonly property bool available: connected

    property bool connected: false
    property var state: ({})

    property var windows: []
    property var taskWindows: []
    property var workspaces: []
    property var allWorkspaces: []
    property var outputs: []
    property var casts: []

    readonly property string hiddenPrefix: "mephistoos-minimized-"
    readonly property string plateTitle: "MephistoOS · Privacy для OBS"
    property int plateWindowId: -1
    property int plateWindowWs: -1

    property bool nativeMinimize: true
    property bool minimizeProbed: true
    property bool desktop10Supported: false
    property bool desktop10Probed: true
    property bool windowOpacity: false
    property bool moveWithPointer: false
    property bool deskZero: false
    property bool pointerKnown: false
    property bool pointerSeen: false
    property bool ready: false

    property int focusedWindowId: -1
    property int focusLostId: -1
    property real focusLostAt: 0
    property int titleTick: 0
    property var _layouts: ({})
    property int layoutTick: 0
    property var keyboardLayouts: []
    property int currentLayout: 0
    property bool overviewOpen: false
    property string submap: ""
    property var screencast: null

    // Umbriel's screencast event holds {serial, kind, ...}; kind is one of window,
    // output, follow_window, follow_output, follow_stop, clear. Only clear means
    // no dynamic target is set.
    readonly property bool screencastControlled: {
        const kind = screencast && typeof screencast === "object" ? screencast.kind : "";
        return typeof kind === "string" && kind !== "" && kind !== "clear";
    }

    readonly property string focusedOutput: {
        const ws = allWorkspaces.find(w => w.is_focused) || workspaces.find(w => w.is_focused);
        return ws ? ws.output : "";
    }
    readonly property var focusedWindow: windows.find(w => w.id === focusedWindowId) || null
    readonly property string layoutName: keyboardLayouts[currentLayout] || ""
    readonly property string layoutShort: shortLayout(layoutName)

    signal windowsReset()
    signal workspaceActivated(var ws, bool focused)
    signal deskZeroTaken()
    signal hiddenActivated(var ws, var from)
    signal restoreRequested(int id)
    signal minimizeRequested(int id, string output, var rect, string snapshot)
    signal windowMenuRequested(int id, string output, var pos, bool green)
    signal windowSnapped(int id, string output, string zone, var area)
    signal windowDraggedNearTop(int id, string output, var pos, bool dropped)
    signal desksThrown(var hits)
    signal layoutSwitched(string name)
    signal configLoaded(bool failed)
    signal windowClosed(int id)
    signal windowOpened(int id)

    // ------------------------------------------------------- raw id <-> alias
    property var _idMap: ({})
    property var _origId: ({})
    property int _nextId: 0
    property var _wsMap: ({})
    property var _wsOrig: ({})
    property int _nextWsId: 0
    property var _activeWsByOutput: ({})
    property string _outputsSig: ""
    property string _wsSig: ""
    property string _windowsSig: ""
    property string _layoutsSig: ""
    property string _screencastSig: ""

    function _alias(raw) {
        const key = String(raw);
        if (_idMap[key] !== undefined)
            return _idMap[key];
        _nextId += 1;
        _idMap[key] = _nextId;
        _origId[_nextId] = key;
        return _nextId;
    }

    function _raw(id) {
        return _origId[id] !== undefined ? _origId[id] : String(id);
    }

    function _wsAlias(raw) {
        const key = String(raw);
        if (key === "")
            return 0;
        if (_wsMap[key] !== undefined)
            return _wsMap[key];
        _nextWsId += 1;
        _wsMap[key] = _nextWsId;
        _wsOrig[_nextWsId] = key;
        return _nextWsId;
    }

    // ----------------------------------------------------------- state ingest
    function isHidden(ws) {
        return !!ws && String(ws.name || "").indexOf(hiddenPrefix) === 0;
    }

    function _mapWorkspace(ws) {
        const rawName = ws.name !== undefined && ws.name !== null ? String(ws.name) : "";
        return {
            "id": _wsAlias(ws.id),
            "raw_id": String(ws.id),
            "idx": ws.index,
            "name": rawName !== String(ws.index) ? rawName : "",
            "output": ws.output || "",
            "is_active": !!ws.active,
            "is_focused": !!ws.focused,
            "is_urgent": !!ws.urgent,
            "layout": ws.layout || "",
            "window_count": ws.window_count || 0,
            "active_window_id": ws.focused_window ? _alias(ws.focused_window) : null
        };
    }

    function _mapWindow(w) {
        const id = _alias(w.id);
        const column = w.column !== undefined ? w.column : 999;
        const row = w.row !== undefined ? w.row : 999;
        return {
            "id": id,
            "raw_id": String(w.id),
            "workspace_id": _wsAlias(w.workspace || ""),
            "app_id": w.app_id || "",
            "title": w.title || "",
            "pid": w.pid || 0,
            "is_focused": !!w.active,
            "is_floating": !!w.floating,
            "is_minimized": !!w.minimized,
            "is_fullscreen": !!w.fullscreen,
            "is_maximized": !!(w.maximized || w.maximized_to_edges),
            "is_tabbed": !!w.tabbed,
            "is_urgent": !!w.urgent,
            "is_on_top": !!w.pinned,
            "is_sticky": !!w.pinned,
            "is_shaded": false,
            "has_title_bar": false,
            "output": w.output || "",
            "layout": {
                "pos_in_scrolling_layout": [column, row],
                "tile_size": [w.w || 0, w.h || 0],
                "window_size": [w.w || 0, w.h || 0],
                "tile_pos_in_workspace_view": [w.x || 0, w.y || 0],
                "window_offset_in_tile": [0, 0],
                "x": w.x || 0,
                "y": w.y || 0,
                "width": w.w || 0,
                "height": w.h || 0
            }
        };
    }

    function _ingest(line) {
        let message;
        try {
            message = JSON.parse(line);
        } catch (error) {
            return;
        }
        if (!message || message.type !== "state")
            return;

        const first = !ready;
        state = message;
        connected = message.connected === true;

        const nextOutputs = Array.isArray(message.outputs) ? message.outputs : [];
        const outSig = JSON.stringify(nextOutputs);
        if (first || outSig !== _outputsSig) {
            _outputsSig = outSig;
            outputs = nextOutputs;
        }

        const workspaceList = Array.isArray(message.workspaces) ? message.workspaces : [];
        const wsSig = JSON.stringify(workspaceList);
        const activatedNow = [];
        if (first || wsSig !== _wsSig) {
            _wsSig = wsSig;
            allWorkspaces = workspaceList.map(_mapWorkspace);
            workspaces = allWorkspaces.filter(w => !isHidden(w) && w.idx !== 0);
            const nextActive = {};
            for (const ws of workspaces) {
                if (ws.is_active) {
                    nextActive[ws.output] = ws.id;
                    if (!first && _activeWsByOutput[ws.output] !== undefined && _activeWsByOutput[ws.output] !== ws.id)
                        activatedNow.push(ws);
                }
            }
            _activeWsByOutput = nextActive;
        }

        const windowList = Array.isArray(message.windows) ? message.windows : [];
        const winSig = JSON.stringify(windowList);
        if (first || winSig !== _windowsSig) {
            _windowsSig = winSig;
            const mapped = windowList.map(_mapWindow);
            const focused = mapped.find(w => w.is_focused);
            if (!focused && focusedWindowId >= 0) {
                focusLostId = focusedWindowId;
                focusLostAt = Date.now();
            }
            windows = mapped;
            focusedWindowId = focused ? focused.id : -1;
            taskWindows = mapped;
        }

        const layouts = message.keyboard_layouts;
        if (layouts && Array.isArray(layouts.names)) {
            const laySig = layouts.names.join("\0");
            if (first || laySig !== _layoutsSig) {
                _layoutsSig = laySig;
                keyboardLayouts = layouts.names;
            }
            const nextIdx = layouts.current_index || 0;
            if (currentLayout !== nextIdx)
                currentLayout = nextIdx;
        } else if (first) {
            const codes = (Quickshell.env("MEPHISTO_KEYBOARD_LAYOUTS") || "").split(",");
            if (codes.length > 0 && codes[0] !== "") {
                const names = { ru: "Russian", us: "English (US)", ua: "Ukrainian", by: "Belarusian",
                                kz: "Kazakh", de: "German", fr: "French", jp: "Japanese" };
                keyboardLayouts = codes.map(c => names[c.trim()] || c.trim());
                currentLayout = Number(Quickshell.env("MEPHISTO_KEYBOARD_INDEX") || 0);
            }
        }

        const nextSubmap = typeof message.submap === "string" ? message.submap : "";
        if (submap !== nextSubmap)
            submap = nextSubmap;

        const nextCast = message.screencast && typeof message.screencast === "object" ? message.screencast : null;
        const castSig = JSON.stringify(nextCast);
        if (first || castSig !== _screencastSig) {
            _screencastSig = castSig;
            screencast = nextCast;
        }

        ready = true;
        if (first) {
            windowsReset();
            _restoreUmbrielPrefs();
        }
        for (const ws of activatedNow)
            workspaceActivated(ws, !!ws.is_focused);
    }

    // ----------------------------------------------------------- adapters out
    function _send(message) {
        if (!socket.connected)
            return;
        socket.write(JSON.stringify(message) + "\n");
        socket.flush();
    }

    function _action(action, extra) {
        const message = Object.assign({
            "type": "action",
            "action": action
        }, extra || {});
        _send(message);
    }

    function setTheme(theme) {
        if (theme !== "classic" && theme !== "relic" && theme !== "mephisto" && theme !== "serp" && theme !== "mosaic")
            return;
        _send({ "type": "theme-set", "theme": theme });
    }

    // the smooth looks: the focused window's border in the wallpaper's colour
    readonly property string borderAccent: ready && Theme.smooth ? Theme.hex(Theme.accent) : ""
    onBorderAccentChanged: if (borderAccent)
        _send({ "type": "accent-set", "color": borderAccent })

    // ---- Umbriel 1.1.0 native capabilities (persisted in Config.umbriel) ----
    property string activeBorderEffect: ""
    property string activeScreenEffect: ""
    property int activeBlurRadius: 5
    property string activeBlurPreset: "standard"
    property real activeDimUnfocused: 0.35
    property bool activeHideCursorTyping: false
    property int activeSdrWhite: 203
    property bool _umbrielRestored: false
    property bool _autoNightApplied: false

    function _inNightWindow(hour, startH, endH) {
        if (startH === endH)
            return false;
        return startH > endH ? (hour >= startH || hour < endH) : (hour >= startH && hour < endH);
    }
    function syncAutoNight() {
        if (!ready || !Config.ready || !Config.umbriel)
            return;
        const u = Config.umbriel;
        if (!u.autoNight) {
            if (_autoNightApplied) {
                _autoNightApplied = false;
                if (activeScreenEffect === "mephisto_night")
                    effectScreenReset(true);
            }
            return;
        }
        const h = nightClock.hours;
        const want = _inNightWindow(h, u.autoNightStart, u.autoNightEnd);
        if (want && activeScreenEffect === "") {
            _autoNightApplied = true;
            effectScreenSet("mephisto_night", true);
        } else if (!want && _autoNightApplied) {
            _autoNightApplied = false;
            if (activeScreenEffect === "mephisto_night")
                effectScreenReset(true);
        }
    }

    function _restoreUmbrielPrefs() {
        if (_umbrielRestored || !ready || !Config.ready || !Config.umbriel)
            return;
        _umbrielRestored = true;
        const u = Config.umbriel;
        if (u.borderEffect)
            effectBorderSet(u.borderEffect, true);
        if (u.screenEffect)
            effectScreenSet(u.screenEffect, true);
        if (u.blurPreset && u.blurPreset !== "standard")
            setBlurPreset(u.blurPreset, true);
        if (Math.abs(u.dimUnfocused - 0.35) > 0.01)
            setDimUnfocused(u.dimUnfocused, true);
        if (u.hideCursorTyping)
            setCursorHideWhenTyping(true, true);
        if (u.sdrWhite && u.sdrWhite !== 203)
            setSdrWhite(u.sdrWhite, "", true);
        syncAutoNight();
    }

    function setSubmap(name) {
        _action("submap", { "name": name || "reset" });
    }
    function zoomIn() { _action("zoom-in"); }
    function zoomOut() { _action("zoom-out"); }
    function zoomReset() { _action("zoom-reset"); }
    // Mod+W (TabKey.js); false: nothing to put into tabs
    property var _tabJoined: ({})
    function tabs() {
        const ws = allWorkspaces.find(w => w.is_focused);
        const here = ws ? windows.filter(w => w.workspace_id === ws.id && !w.is_minimized) : [];
        const plan = TabKey.plan(here.map(w => ({
                    "id": w.raw_id,
                    "column": w.layout.pos_in_scrolling_layout[0],
                    "x": w.layout.x,
                    "w": w.layout.width,
                    "focused": w.is_focused,
                    "floating": w.is_floating,
                    "tabbed": w.is_tabbed
                })), ws ? ws.layout : "", _tabJoined);
        if (plan.mission)
            return false;
        _tabJoined = plan.joined;
        for (const a of plan.actions) {
            if (a === "tabs")
                setColumnDisplay("tabbed");
            else
                _action(a);
        }
        return true;
    }
    function toggleTabBar() { _action("column-toggle-tab-bar"); }
    function screencastSetWindow(id) {
        const raw = id !== undefined && id !== null ? _origId[id] : "";
        _action("screencast-set-window", raw ? { "window": raw } : {});
    }
    function screencastSetOutput(name) {
        _action("screencast-set-output", name ? { "output": name } : {});
    }
    function screencastFollowWindow() { _action("screencast-follow-window"); }
    function screencastFollowOutput() { _action("screencast-follow-output"); }
    function screencastFollowStop() { _action("screencast-follow-stop"); }
    function screencastClear() { _action("screencast-clear"); }
    function effectBorderSet(name, skipSave) {
        const preset = String(name || "");
        activeBorderEffect = preset;
        if (!skipSave && Config.ready && Config.umbriel)
            Config.umbriel.borderEffect = preset;
        if (preset)
            umbrielConfigSet("effects.border", JSON.stringify(preset));
        else
            umbrielConfigUnset("effects.border");
        _action("effect-border-reset");
    }
    function effectBorderCycle(pool) { _action("effect-border-cycle", pool ? { "pool": String(pool) } : {}); }
    function effectBorderReset(skipSave) {
        activeBorderEffect = "";
        if (!skipSave && Config.ready && Config.umbriel)
            Config.umbriel.borderEffect = "";
        umbrielConfigUnset("effects.border");
        _action("effect-border-reset");
    }
    function effectScreenSet(name, skipSave) {
        const preset = String(name || "");
        activeScreenEffect = preset;
        if (!skipSave && Config.ready && Config.umbriel)
            Config.umbriel.screenEffect = preset;
        ScreenTune.refused = false;
        _applyScreen();
    }
    // the night filter comes from the gamma table where there is one. services/ScreenTune
    // writes `gammaReady`: read from here in a binding, the two would wait for each other at start
    property bool gammaReady: false
    readonly property bool nightByGamma: activeScreenEffect === "mephisto_night" && gammaReady
    onActiveScreenEffectChanged: gammaReady = ScreenTune.canWarm
    onNightByGammaChanged: {
        ScreenTune.warm = nightByGamma;
        if (activeScreenEffect === "mephisto_night")
            _applyScreen();
    }
    function _applyScreen() {
        if (activeScreenEffect && !nightByGamma)
            umbrielConfigSet("effects.screen", JSON.stringify(activeScreenEffect));
        else
            umbrielConfigUnset("effects.screen");
        _action("effect-screen-reset");
    }
    function effectScreenCycle(pool) { _action("effect-screen-cycle", pool ? { "pool": String(pool) } : {}); }
    function effectScreenReset(skipSave) {
        activeScreenEffect = "";
        if (!skipSave && Config.ready && Config.umbriel)
            Config.umbriel.screenEffect = "";
        umbrielConfigUnset("effects.screen");
        _action("effect-screen-reset");
    }
    function setSdrWhite(nits, output, skipSave) {
        const val = Math.max(80, Math.min(500, Math.round(Number(nits) || 203)));
        activeSdrWhite = val;
        if (!skipSave && Config.ready && Config.umbriel)
            Config.umbriel.sdrWhite = val;
        const payload = { "nits": val };
        if (output)
            payload.output = String(output);
        _action("output-sdr-white", payload);
    }
    function setOutputTearing(output, enabled) {
        const list = output ? [String(output)] : (outputs.length > 0 ? outputs.map(o => String(o.name || "")).filter(Boolean) : [String(focusedOutput || "")].filter(Boolean));
        for (const out of list)
            umbrielConfigSet("output." + out + ".tearing", enabled ? "true" : "false");
    }
    function setOutputVrr(output, mode) {
        const allowed = { "disabled": true, "always": true, "fullscreen": true, "fullscreen_any": true };
        const val = allowed[mode] ? mode : "disabled";
        const list = output ? [String(output)] : (outputs.length > 0 ? outputs.map(o => String(o.name || "")).filter(Boolean) : [String(focusedOutput || "")].filter(Boolean));
        for (const out of list)
            umbrielConfigSet("output." + out + ".vrr", JSON.stringify(val));
    }
    function setDimUnfocused(value, skipSave) {
        const clamped = Math.max(0, Math.min(0.6, Number(value) || 0));
        activeDimUnfocused = clamped;
        if (!skipSave && Config.ready && Config.umbriel)
            Config.umbriel.dimUnfocused = clamped;
        umbrielConfigSet("animation.dim_unfocused.dim", clamped.toFixed(2));
    }
    function setBlurPreset(level, skipSave) {
        const key = String(level || "standard");
        activeBlurPreset = key;
        if (!skipSave && Config.ready && Config.umbriel)
            Config.umbriel.blurPreset = key;
        if (key === "off") {
            activeBlurRadius = 0;
            umbrielConfigSet("appearance.blur.enabled", "false");
            return;
        }
        const cfg = key === "soft" ? { p: 1, r: 3 } : key === "strong" ? { p: 4, r: 12 } : { p: 2, r: 5 };
        activeBlurRadius = cfg.r;
        umbrielConfigSet("appearance.blur.enabled", "true");
        umbrielConfigSet("appearance.blur.passes", String(cfg.p));
        umbrielConfigSet("appearance.blur.radius", String(cfg.r));
    }
    function setBlurRadius(radius) {
        const r = Math.max(1, Math.min(20, Math.round(Number(radius) || 5)));
        activeBlurRadius = r;
        umbrielConfigSet("appearance.blur.enabled", "true");
        umbrielConfigSet("appearance.blur.radius", String(r));
    }
    function setCursorHideWhenTyping(enabled, skipSave) {
        activeHideCursorTyping = !!enabled;
        if (!skipSave && Config.ready && Config.umbriel)
            Config.umbriel.hideCursorTyping = activeHideCursorTyping;
        umbrielConfigSet("input.cursor.hide_when_typing", enabled ? "true" : "false");
    }
    function umbrielConfigSet(key, value) {
        _send({ "type": "config-set", "key": String(key), "value": String(value) });
    }
    function umbrielConfigUnset(key) {
        _send({ "type": "config-unset", "key": String(key) });
    }
    function resetRuntimeConfig() {
        activeBorderEffect = "";
        activeScreenEffect = "";
        activeBlurRadius = 5;
        activeBlurPreset = "standard";
        activeDimUnfocused = 0.35;
        activeHideCursorTyping = false;
        activeSdrWhite = 203;
        if (Config.ready && Config.umbriel) {
            Config.umbriel.borderEffect = "";
            Config.umbriel.screenEffect = "";
            Config.umbriel.blurPreset = "standard";
            Config.umbriel.dimUnfocused = 0.35;
            Config.umbriel.hideCursorTyping = false;
            Config.umbriel.sdrWhite = 203;
        }
        umbrielConfigUnset("--all");
        _action("effect-border-reset");
        _action("effect-screen-reset");
        _action("output-sdr-white", { "nits": 203 });
    }
    function createVirtualOutput(name, mode) {
        _send({ "type": "output-create", "name": String(name), "mode": String(mode || "") });
    }
    function destroyVirtualOutput(name) {
        _send({ "type": "output-destroy", "name": String(name) });
    }

    property var _warnedActions: ({})
    // Known MephistoOS extensions that Umbriel has no runtime action for.  They return
    // "unsupported" so callers can use their fallback, but do not flood the log with warnings.
    property var _ignoredActions: ({
        "SetCursorZoom": true, "SetCursorCamera": true, "ToggleCursorCamera": true,
        "SetMinimizeTargets": true, "SetMinimizeStyle": true,
        "ShowDesktop": true, "PeekWindow": true, "TitleIconReady": true,
        "SetCastPause": true, "SetPrivacyLook": true, "SetCastOnlyLayer": true,
        "SetWorkspaceName": true, "UnsetWorkspaceName": true,
        "MoveWorkspaceToIndex": true, "MoveColumnToIndex": true,
        "DoScreenTransition": true, "SnapshotWindow": true,
        "MoveWindowWithPointer": true, "SetWindowOpacity": true,
        "SetWindowBehindScene": true, "SetAppPlace": true,
        "SetHideWindowsLayer": true
    })
    function _unsupported(name) {
        if (!name || _ignoredActions[name])
            return false;
        if (!_warnedActions[name]) {
            _warnedActions[name] = true;
            console.warn("MephistoOS: Niri action not supported by the Umbriel adapter:", name);
        }
        return false;
    }

    Socket {
        id: socket
        path: root.socketPath
        connected: true
        parser: SplitParser {
            onRead: (line) => root._ingest(line)
        }
        onConnectionStateChanged: {
            if (connected) {
                root._send({
                    "type": "get-state"
                });
            } else {
                root.connected = false;
                retry.restart();
            }
        }
        onError: (error) => {
            root.connected = false;
            retry.restart();
        }
    }

    Timer {
        id: retry
        interval: 750
        repeat: true
        running: false
        onTriggered: {
            if (!socket.connected)
                socket.connected = true;
        }
    }

    // ------------------------------------------------------------- public API
    function shortLayout(name) {
        if (!name)
            return "";
        const map = {
            "English (US)": "EN", "Russian": "RU", "Ukrainian": "UA",
            "German": "DE", "French": "FR", "Japanese": "JP",
            "Belarusian": "BY", "Kazakh": "KZ"
        };
        if (map[name])
            return map[name];
        const m = name.match(/\(([A-Z]{2})\)/);
        return m ? m[1] : name.slice(0, 2).toUpperCase();
    }

    readonly property var privateApps: {
        try {
            return JSON.parse(Quickshell.env("MEPHISTO_PRIVATE_APPS"));
        } catch (error) {
            return null;
        }
    }
    function previewPrivate(w) {
        const live = w && windows.find(item => item.raw_id === w.raw_id);
        return !connected || !live || !live.raw_id || !live.app_id || live.app_id !== w.app_id
            || !Array.isArray(privateApps) || privateApps.includes(live.app_id) || Privacy.has(live.app_id);
    }

    function titleOf(w) {
        titleTick;
        return w ? w.title || "" : "";
    }

    function layoutOf(w) {
        layoutTick;
        return w ? _layouts[w.id] || w.layout || null : null;
    }

    function withLayouts(list) {
        layoutTick;
        return list.map(w => {
            const l = _layouts[w.id];
            return l && l !== w.layout ? Object.assign({}, w, { "layout": l }) : w;
        });
    }

    function workspacesOn(output) {
        return workspaces.filter(w => w.output === output);
    }

    function activeWorkspace(output) {
        return workspaces.find(w => w.output === output && w.is_active) || null;
    }

    function windowsOn(wsId) {
        return windows.filter(w => w.workspace_id === wsId);
    }

    function workspaceById(id) {
        const key = String(id);
        return workspaces.find(w => w.id === id || w.raw_id === key)
            || allWorkspaces.find(w => w.id === id || w.raw_id === key) || null;
    }

    function sortedWindows(list) {
        return list.slice().sort((a, b) => {
            const wa = workspaceById(a.workspace_id), wb = workspaceById(b.workspace_id);
            const oa = wa ? wa.output + ":" + ("00" + wa.idx).slice(-3) : "~";
            const ob = wb ? wb.output + ":" + ("00" + wb.idx).slice(-3) : "~";
            if (oa !== ob)
                return oa < ob ? -1 : 1;
            const pa = a.layout && a.layout.pos_in_scrolling_layout ? a.layout.pos_in_scrolling_layout : [999, 999];
            const pb = b.layout && b.layout.pos_in_scrolling_layout ? b.layout.pos_in_scrolling_layout : [999, 999];
            return pa[0] - pb[0] || pa[1] - pb[1] || a.id - b.id;
        });
    }

    function zeroDesk(output) {
        return allWorkspaces.find(w => w.output === output && w.idx === 0) || null;
    }

    function shiftDeskKeys(map, output) {
        const out = {};
        for (const k in map || {}) {
            const m = k.match(/^(.*):([0-9]+)$/);
            out[m && m[1] === output ? output + ":" + (Number(m[2]) + 1) : k] = map[k];
        }
        return out;
    }

    function _workspacePosition(id) {
        const ws = workspaceById(id);
        return ws ? ws.idx : Number(id);
    }

    function _workspaceRaw(id) {
        const ws = workspaceById(id);
        return ws ? ws.raw_id : String(id);
    }

    // ---------------------------------------------------------------- actions
    readonly property var _actionMap: ({
        "FocusWindowLeft": "window-focus-left",
        "FocusWindowRight": "window-focus-right",
        "FocusWindowUp": "window-focus-up",
        "FocusWindowDown": "window-focus-down",
        "FocusWindowNext": "window-focus-next",
        "FocusWindowPrevious": "window-focus-previous",
        "FocusColumnLeft": "window-focus-left",
        "FocusColumnRight": "window-focus-right",
        "FocusColumnUp": "window-focus-up",
        "FocusColumnDown": "window-focus-down",
        "FocusColumnFirst": "column-focus-first",
        "FocusColumnLast": "column-focus-last",
        "FocusWorkspaceUp": "workspace-previous",
        "FocusWorkspaceDown": "workspace-next",
        "FocusWorkspacePrevious": "workspace-focus-last",
        "focus-workspace-up": "workspace-previous",
        "focus-workspace-down": "workspace-next",
        "focus-workspace-previous": "workspace-focus-last",
        "FocusOutputLeft": "output-focus-left",
        "FocusOutputRight": "output-focus-right",
        "FocusOutputUp": "output-focus-up",
        "FocusOutputDown": "output-focus-down",
        "FocusOutputNext": "output-focus-next",
        "FocusOutputPrevious": "output-focus-previous",
        "focus-monitor-left": "output-focus-left",
        "focus-monitor-right": "output-focus-right",
        "focus-monitor-up": "output-focus-up",
        "focus-monitor-down": "output-focus-down",
        "MoveColumnLeft": "column-move-left",
        "MoveColumnRight": "column-move-right",
        "MoveColumnToFirst": "column-move-to-first",
        "MoveColumnToLast": "column-move-to-last",
        "MoveColumnToWorkspaceUp": "column-move-to-workspace-previous",
        "MoveColumnToWorkspaceDown": "column-move-to-workspace-next",
        "MoveColumnToOutputLeft": "column-move-to-output-left",
        "MoveColumnToOutputRight": "column-move-to-output-right",
        "MoveColumnToOutputUp": "column-move-to-output-up",
        "MoveColumnToOutputDown": "column-move-to-output-down",
        "MoveWindowLeft": "window-move-left",
        "MoveWindowRight": "window-move-right",
        "MoveWindowUp": "window-move-up",
        "MoveWindowDown": "window-move-down",
        "MoveWindowToWorkspaceUp": "window-move-to-workspace-previous",
        "MoveWindowToWorkspaceDown": "window-move-to-workspace-next",
        "MoveWindowToOutputLeft": "window-move-to-output-left",
        "MoveWindowToOutputRight": "window-move-to-output-right",
        "MoveWindowToOutputUp": "window-move-to-output-up",
        "MoveWindowToOutputDown": "window-move-to-output-down",
        "MoveWindowToOutputNext": "window-move-to-output-next",
        "MoveWindowToOutputPrevious": "window-move-to-output-previous",
        "CenterWindow": "window-center",
        "CenterColumn": "column-center",
        "OverviewOpen": "overview-open",
        "OverviewClose": "overview-close",
        "OverviewToggle": "overview-toggle",
        "toggle-overview": "overview-toggle",
        "overview-toggle": "overview-toggle",
        "LayoutMasterCountIncrease": "layout-master-count-increase",
        "LayoutMasterCountDecrease": "layout-master-count-decrease",
        "EffectBorderSet": "effect-border-set",
        "EffectBorderCycle": "effect-border-cycle",
        "EffectBorderReset": "effect-border-reset",
        "EffectBorderToggle": "effect-border-toggle",
        "EffectWindowSet": "effect-window-set",
        "EffectWindowCycle": "effect-window-cycle",
        "EffectWindowReset": "effect-window-reset",
        "EffectWindowToggle": "effect-window-toggle",
        "EffectCursorSet": "effect-cursor-set",
        "EffectCursorCycle": "effect-cursor-cycle",
        "EffectCursorReset": "effect-cursor-reset",
        "EffectCursorToggle": "effect-cursor-toggle",
        "EffectScreenSet": "effect-screen-set",
        "EffectScreenCycle": "effect-screen-cycle",
        "EffectScreenReset": "effect-screen-reset",
        "EffectScreenToggle": "effect-screen-toggle"
    })

    function _actionExtra(a) {
        const extra = {};
        const w = a.window_id !== undefined ? a.window_id : a.id;
        if (w !== undefined && w !== null)
            extra.window = _raw(w);
        if (a.output !== undefined && a.output !== null)
            extra.output = String(a.output);
        if (a.name !== undefined && a.name !== null)
            extra.name = String(a.name);
        if (a.pool !== undefined && a.pool !== null)
            extra.pool = String(a.pool);
        if (a.scratchpad !== undefined && a.scratchpad !== null)
            extra.scratchpad = String(a.scratchpad);
        if (a.index !== undefined && a.index !== null)
            extra.index = a.index;
        if (a.nits !== undefined && a.nits !== null)
            extra.nits = a.nits;
        return extra;
    }

    function _changeValue(change, current) {
        if (!change)
            return current;
        if (change.SetFixed !== undefined)
            return Number(change.SetFixed);
        if (change.AdjustFixed !== undefined)
            return current + Number(change.AdjustFixed);
        return current;
    }
    function _snapRect(output, zone) {
        const o = outputs.find(x => x.name === output) || outputs.find(x => x.focused) || outputs[0];
        if (!o)
            return null;
        const area = o.usable_area && o.usable_area.width > 0 ? o.usable_area : {
            "x": (o.position && o.position.x) || 0,
            "y": (o.position && o.position.y) || 0,
            "width": (o.logical_size && o.logical_size.width) || 1920,
            "height": (o.logical_size && o.logical_size.height) || 1080
        };
        const fractions = {
            "left": [0, 0, 0.5, 1], "right": [0.5, 0, 0.5, 1],
            "top": [0, 0, 1, 0.5], "bottom": [0, 0.5, 1, 0.5],
            "top-left": [0, 0, 0.5, 0.5], "top-right": [0.5, 0, 0.5, 0.5],
            "bottom-left": [0, 0.5, 0.5, 0.5], "bottom-right": [0.5, 0.5, 0.5, 0.5],
            "left-third": [0, 0, 1 / 3, 1], "middle-third": [1 / 3, 0, 1 / 3, 1],
            "right-third": [2 / 3, 0, 1 / 3, 1],
            "left-two-thirds": [0, 0, 2 / 3, 1], "right-two-thirds": [1 / 3, 0, 2 / 3, 1]
        };
        const f = fractions[zone];
        if (!f)
            return null;
        const x0 = Math.round(area.width * f[0]);
        const x1 = Math.round(area.width * (f[0] + f[2]));
        const y0 = Math.round(area.height * f[1]);
        const y1 = Math.round(area.height * (f[1] + f[3]));
        return [area.x + x0, area.y + y0, x1 - x0, y1 - y0];
    }

    function action(name, args) {
        const a = args || {};
        if (name === "FocusWorkspace") {
            const ref = a.reference || {};
            focusWorkspace(ref.Id !== undefined ? ref.Id : ref.Index);
        } else if (name === "FocusWindow") {
            focusWindow(a.id);
        } else if (name === "CloseWindow") {
            closeWindow(a.id);
        } else if (name === "MoveWindowToWorkspace") {
            const ref = a.reference || {};
            moveWindowToWorkspace(a.window_id !== undefined ? a.window_id : a.id, ref.Id !== undefined ? _workspacePosition(ref.Id) : ref.Index);
        } else if (name === "MinimizeWindow") {
            _action("window-minimize", { "window": _raw(a.id) });
        } else if (name === "Quit") {
            _action("session-quit", { "skip_confirmation": true });
        } else if (name === "SwitchLayout") {
            _action("keyboard-layout-next");
        } else if (name === "FullscreenWindow") {
            _action("window-toggle-fullscreen", a.id !== undefined ? { "window": _raw(a.id) } : {});
        } else if (name === "SetWindowFlags") {
            if (a.id !== undefined && (a.on_top !== undefined || a.sticky !== undefined)) {
                const on = a.on_top !== undefined ? !!a.on_top : !!a.sticky;
                _action("window-set-pinned", { "window": _raw(a.id), "pinned": on });
            }
        } else if (name === "MoveFloatingWindow") {
            const w = windows.find(x => x.id === a.id);
            if (w) {
                const x = _changeValue(a.x, (w.layout && w.layout.x) || 0);
                const y = _changeValue(a.y, (w.layout && w.layout.y) || 0);
                _action("window-move-to", { "window": _raw(w.id), "anchor": "top_left", "x": Math.round(x), "y": Math.round(y) });
            }
        } else if (name === "SetWindowWidth" || name === "SetWindowHeight") {
            const w = windows.find(x => x.id === a.id);
            if (w) {
                const horizontal = name === "SetWindowWidth";
                const size = (w.layout && w.layout.window_size) || [0, 0];
                const cur = horizontal ? (size[0] || 0) : (size[1] || 0);
                const target = _changeValue(a.change, cur);
                const delta = Math.round(target - cur);
                if (delta !== 0)
                    _action(horizontal ? "window-modify-width-right" : "window-modify-height-down", {
                        "window": _raw(w.id),
                        "delta": delta
                    });
            }
        } else if (name === "SnapWindow") {
            const w = windows.find(x => x.id === a.id);
            const zone = String(a.zone || "");
            const output = String(a.output || (w && w.output) || focusedOutput || "");
            const area = _snapRect(output, zone);
            if (w && area) {
                _action("window-move-to", { "window": _raw(w.id), "anchor": "top_left", "x": area[0], "y": area[1] });
                const size = (w.layout && w.layout.window_size) || [0, 0];
                if (Math.abs(area[2] - (size[0] || 0)) > 1)
                    _action("window-modify-width-right", { "window": _raw(w.id), "delta": Math.round(area[2] - (size[0] || 0)) });
                if (Math.abs(area[3] - (size[1] || 0)) > 1)
                    _action("window-modify-height-down", { "window": _raw(w.id), "delta": Math.round(area[3] - (size[1] || 0)) });
                windowSnapped(w.id, output, zone, area);
            }
        } else if (_actionMap[name]) {
            _action(_actionMap[name], _actionExtra(a));
        } else if (typeof name === "string" && /^[a-z][a-z0-9-]*$/.test(name)) {
            const extra = _actionExtra(a);
            if (extra.window !== undefined && !/^window-(focus|close|kill|minimize|move-to-workspace|toggle-floating)/.test(name)
                && !/^column-focus-tab$/.test(name))
                delete extra.window;
            _action(name, extra);
        } else {
            // Other niri actions have no Umbriel adapter equivalent yet.
            return _unsupported(name);
        }
        return true;
    }

    function focusWorkspace(id) {
        _action("workspace-switch", { "workspace": _workspacePosition(id) });
    }

    function focusWindow(id) {
        _action("window-focus", { "window": _raw(id) });
    }

    function closeWindow(id) {
        _action("window-close", { "window": _raw(id) });
    }

    function moveWindowToWorkspace(id, wsIdx) {
        _action("window-move-to-workspace", {
            "window": _raw(id),
            "workspace": Number(wsIdx)
        });
    }

    function fullscreenWindow(id) {
        _action("window-toggle-fullscreen", id !== undefined && id >= 0 ? { "window": _raw(id) } : {});
    }
    function maximizeWindow(id) {
        _action("window-toggle-maximize", id !== undefined && id >= 0 ? { "window": _raw(id) } : {});
    }
    // "proportion 0.5" of the screen or "fixed 800" pixels, as WindowConfig keeps widths
    function setWindowWidth(id, width) {
        const m = String(width || "").match(/^(proportion|fixed)\s+([\d.]+)$/);
        if (!m)
            return;
        if (m[1] === "proportion")
            _action("window-set-primary-extent", { "window": _raw(id), "fraction": Number(m[2]) });
        else
            action("SetWindowWidth", { "id": id, "change": { "SetFixed": Number(m[2]) } });
    }
    function toggleFloating(id) {
        _action("window-toggle-floating", id !== undefined && id >= 0 ? { "window": _raw(id) } : {});
    }
    // direction toward another output by their layout rectangles (Umbriel moves windows
    // between outputs only by direction; there is no "move to named output" action)
    function _outputDirection(fromName, toName) {
        const from = outputs.find(o => o.name === fromName);
        const to = outputs.find(o => o.name === toName);
        if (!from || !to)
            return "";
        const rect = o => {
            const p = o.position || {}, s = o.logical_size || {};
            const x = Number(p.x) || 0, y = Number(p.y) || 0;
            const w = Number(s.width) || 0, h = Number(s.height) || 0;
            return { "cx": x + w / 2, "cy": y + h / 2, "w": w || 1, "h": h || 1 };
        };
        const a = rect(from), b = rect(to);
        const dx = b.cx - a.cx, dy = b.cy - a.cy;
        if (Math.abs(dx) < 1 && Math.abs(dy) < 1)
            return "";
        if (Math.abs(dx) / ((a.w + b.w) / 2) >= Math.abs(dy) / ((a.h + b.h) / 2))
            return dx < 0 ? "left" : "right";
        return dy < 0 ? "up" : "down";
    }
    function moveWindowToMonitor(id, output) {
        if (id === undefined || id === null || id < 0)
            return;
        const extra = { "window": _raw(id) };
        const target = String(output || "");
        const w = windows.find(x => x.id === id);
        const from = (w && w.output) || focusedOutput || "";
        if (target && from) {
            if (target === from)
                return;
            const dir = _outputDirection(from, target);
            if (dir) {
                _action("window-move-to-output-" + dir, extra);
                return;
            }
        }
        _action("window-move-to-output-next", extra);
    }
    function setWorkspaceLayout(mode) {
        _action("workspace-set-layout", { "layout": String(mode || "toggle") });
    }
    function toggleScratchpad(name) {
        _action("scratchpad-toggle", name ? { "scratchpad": String(name) } : {});
    }
    function toggleWindowScratchpad(name) {
        _action("window-toggle-scratchpad", name ? { "scratchpad": String(name) } : {});
    }
    function cycleScratchpad(prev, name) {
        _action(prev ? "scratchpad-window-cycle-previous" : "scratchpad-window-cycle", name ? { "scratchpad": String(name) } : {});
    }
    function focusNextScratchpad(name) {
        _action("scratchpad-focus-next", name ? { "scratchpad": String(name) } : {});
    }
    function moveWindowToWorkspaceSilent(windowId, workspace) {
        const extra = { "workspace": workspace };
        if (windowId !== undefined && windowId !== null && windowId !== "" && windowId >= 0)
            extra.window = String(windowId);
        _action("window-move-to-workspace-silent", extra);
    }
    function consumeOrExpel(right) {
        _action(right ? "window-consume-or-expel-right" : "window-consume-or-expel-left");
    }
    function setColumnDisplay(display) {
        _action("column-set-display", { "display": display === "tabbed" ? "tabbed" : "normal" });
    }
    function moveWorkspaceToOutput(dest, workspace) {
        const extra = { "destination": String(dest) };
        if (workspace !== undefined && workspace !== null && String(workspace).trim() !== "")
            extra.workspace = workspace;
        _action("workspace-move-to-output", extra);
    }
    function swapActiveOutput(dir) {
        const d = String(dir || "next");
        if (["next", "previous", "left", "right", "up", "down"].includes(d))
            _action("workspace-swap-active-output-" + d);
    }
    function reloadConfig() {
        _action("config-reload");
    }
    function configSet(key, value) {
        _send({ "type": "config-set", "key": String(key), "value": String(value) });
    }
    function configUnset(key) {
        _send({ "type": "config-unset", "key": String(key) });
    }
    function configureGlobalShortcuts() {
        _send({ "type": "global-shortcuts-configure" });
    }
    function revokeGlobalShortcuts(target) {
        _send({ "type": "global-shortcuts-revoke", "target": String(target || "all") });
    }
    function revokeInputCapture(target) {
        _send({ "type": "input-capture-revoke", "target": String(target || "all") });
    }
    function switchLayout(next) {
        _action("keyboard-layout-next");
    }
    function openSpareDesk(output, windowId) {
        const desks = workspacesOn(output);
        const next = Math.max(0, ...desks.map(ws => ws.idx)) + 1;
        if (next > 64)
            return;
        if (windowId !== undefined && windowId >= 0)
            moveWindowToWorkspace(windowId, next);
        else
            _action("workspace-switch", { "workspace": next });
    }
    function powerOffMonitors() {
        _action("dpms-off");
    }
    function toggleOverview() {
        _action("overview-toggle");
    }
    function quit() {
        _action("session-quit", { "skip_confirmation": true });
    }

    function pointer(cb) {
        if (cb)
            cb(null);
    }

    function request(obj, cb, quiet) {
        if (typeof obj === "string") {
            // PointerPosition and other angel-niri queries are not available.
            if (cb)
                cb(null, null);
            return;
        }
        const act = obj ? obj.Action : null;
        if (!act) {
            if (cb)
                cb({}, null);
            return;
        }
        const name = Object.keys(act)[0];
        const ok = action(name, act[name] || {});
        if (cb)
            cb(ok ? {} : null, ok ? null : "unsupported");
    }

    // Old IPC helpers kept so callers that reference them do not break.
    property var _queue: []
    property var _current: null
    function _pump() {
    }
    function _setWorkspaces(list) {
        allWorkspaces = list;
        workspaces = list.filter(w => !isHidden(w) && w.idx !== 0);
    }

    SystemClock {
        id: nightClock
        enabled: Config.ready && Config.umbriel.autoNight
        precision: SystemClock.Minutes
        onHoursChanged: root.syncAutoNight()
    }
}

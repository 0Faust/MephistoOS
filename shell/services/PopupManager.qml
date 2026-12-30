pragma Singleton

import QtQuick
import Quickshell

// Only one bar popup may be open at a time.
Singleton {
    id: root

    property var active: null
    property var registered: []
    // the open popups, bottom to top: a child panel may open over one that stays visible
    // (`keepOpen`, the «Ещё» popup)
    property var stack: []
    // A popup's input grab only ends on clicks outside MephistoOS, so presses on the
    // bar itself close the open popups here. The click that follows such a press
    // must not reopen the popup it just closed (its own button toggles it).
    property var dismissed: null
    property double dismissedAt: 0
    function barPressed() {
        const open = registered.filter(p => p.visible);
        if (!open.length)
            return;
        dismissed = open.find(p => p.keepOpen) || active || open[0];
        dismissedAt = Date.now();
        for (const p of open)
            p.visible = false;
        active = null;
        stack = [];
    }
    function registerPopup(popup) {
        registered = registered.concat([popup]);
    }
    function unregisterPopup(popup) {
        if (active === popup)
            active = null;
        stack = stack.filter(p => p !== popup);
        registered = registered.filter(p => p !== popup);
    }
    // a popup hid itself or was closed: the one under it stays open when it may
    function hidden(popup) {
        stack = stack.filter(p => p !== popup);
        if (active === popup) {
            const parent = stack.length ? stack[stack.length - 1] : null;
            active = parent && parent.visible ? parent : null;
        }
    }
    // popups that are built when first asked for (modules/bar/LazyPopup): known by their id
    // before that
    property var lazy: []
    function registerLazy(popup) {
        lazy = lazy.concat([popup]);
    }
    function unregisterLazy(popup) {
        lazy = lazy.filter(p => p !== popup);
    }
    function showPanel(name, output) {
        const popup = registered.find(p => p.panelId === name && (!output || p.outputName === output));
        if (popup) {
            toggle(popup);
            return true;
        }
        const later = lazy.find(p => p.panelId === name && (!output || p.outputName === output));
        if (later)
            later.toggle();
        return !!later;
    }

    function toggle(popup) {
        if (!popup)
            return;
        if (popup === dismissed && Date.now() - dismissedAt < 600) {
            dismissed = null;
            return;
        }
        dismissed = null;
        if (active === popup) {
            close(popup);
            return;
        }
        if (active && !(active.keepOpen && !popup.keepOpen)) {
            active.visible = false;
            stack = [];
        }
        if (!stack.includes(popup))
            stack = stack.concat([popup]);
        active = popup;
        popup.visible = true;
    }

    function close(popup) {
        if (!popup)
            return;
        if (popup.visible) {
            if (typeof popup.requestClose === "function")
                popup.requestClose();
            else
                popup.visible = false;
        }
        if (active === popup)
            hidden(popup);
    }
}

.pragma library

// Mod+W (Niri.tabs). Umbriel's own column-toggle-tabbed shows nothing for a window alone in its
// column, so: a lone window joins its neighbour as a tab, pressed again it goes back out to the
// side it came from; a stack made by hand turns into tabs and back; where there is nothing to
// join (one window, a floating one, layouts without tabs) all windows and desks are shown.
//
// windows: the tiled and floating ones of the focused desk, [{id, column, x, w, focused, floating, tabbed}]
// joined: {id: the side it leaves to} of the windows this key put together
// returns {mission} or {actions, joined}; the action "tabs" stands for column-set-display tabbed
function plan(windows, layout, joined) {
    const focused = windows.find(w => w.focused);
    const tiled = windows.filter(w => !w.floating);
    if (!focused || focused.floating || tiled.length < 2 || !["scrolling", "master"].includes(layout))
        return { mission: true };
    // master has no column numbers: one above the other is one column
    const together = (a, b) => layout === "scrolling" ? a.column === b.column : Math.abs(a.x - b.x) < 2 && Math.abs(a.w - b.w) < 2;
    const group = tiled.filter(w => together(w, focused));
    const next = Object.assign({}, joined);
    if (group.length > 1) {
        if (!focused.tabbed || !next[focused.id])
            return { actions: ["column-toggle-tabbed"], joined: next };
        const side = next[focused.id];
        delete next[focused.id];
        if (group.length === 2)
            group.forEach(w => delete next[w.id]);
        return { actions: ["window-consume-or-expel-" + side], joined: next };
    }
    const at = w => layout === "scrolling" ? w.column : w.x;
    const left = tiled.filter(w => at(w) < at(focused)).sort((a, b) => at(b) - at(a))[0];
    const other = left || tiled.filter(w => at(w) > at(focused)).sort((a, b) => at(a) - at(b))[0];
    next[focused.id] = left ? "right" : "left";
    if (tiled.filter(w => together(w, other)).length === 1)
        next[other.id] = left ? "left" : "right";
    return { actions: ["window-consume-" + (left ? "left" : "right"), "tabs"], joined: next };
}

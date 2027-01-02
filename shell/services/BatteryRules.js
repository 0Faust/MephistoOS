.pragma library

// The laptop's screen off the charger: which refresh rate is the calm one (services/Outputs) and
// how the brightness goes down and comes back (services/Backlight). Measured 02.01.2027: 60 Hz
// instead of 144 saves 2 W with something moving, half the backlight 1.5 W.

function innerName(names) {
    return (names || []).find(n => /^(eDP|LVDS|DSI)/i.test(n)) || "";
}

// the mode nearest 60 Hz at the size the screen runs now, "" when it has nothing faster or no such rate
function calmMode(modes) {
    const list = modes || [];
    const now = list.find(m => m.current) || list[0];
    if (!now)
        return "";
    const same = list.filter(m => m.width === now.width && m.height === now.height);
    if (!same.some(m => m.refresh_rate > 75000))
        return "";
    const calm = same.filter(m => m.refresh_rate >= 50000 && m.refresh_rate <= 75000).sort((a, b) => Math.abs(a.refresh_rate - 60000) - Math.abs(b.refresh_rate - 60000))[0];
    return calm ? calm.width + "x" + calm.height + "@" + (calm.refresh_rate / 1000).toFixed(3) : "";
}

// a monitor change while the calm rate is held: the mode to write, and whether the user picked
// a rate of their own (own: the hold ends). The held rate itself never gets into the settings.
function keptMode(mode, calm, configured) {
    return mode === calm ? {
        "mode": configured,
        "own": false
    } : {
        "mode": mode,
        "own": true
    };
}

// the charger is out: what to set and what to come back to; null = dark enough already
function dimmed(raw, target) {
    return raw > target ? {
        "before": raw,
        "set": target
    } : null;
}

// the charger is back: the old brightness, -1 when nothing was held or it was changed by hand
function restored(held, raw) {
    return held && Number.isInteger(held.before) && held.before > 0 && raw === held.set ? held.before : -1;
}

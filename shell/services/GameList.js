.pragma library

// What services/GameLibrary shows and how the themes' scenes walk over it, apart so that it can
// be tested alone (tests/test_game_list.py).

function plain(v, other) {
    return v === undefined || v === null ? other : JSON.parse(JSON.stringify(v));
}

// games: scripts/game-library.py's. cfg: Config.library as plain data. played(app_id) -> {s, last}:
// the screen-time counter's word on a game whose store keeps no time
function order(games, cfg, frames, played) {
    const c = cfg || {};
    const pinned = c.pinned || [], hidden = c.hidden || [], pictures = c.pictures || {}, windows = c.windows || {};
    const own = (c.own || []).filter(o => o && o.id && o.name && o.command && o.command.length).map(o => ({
                "id": o.id, "source": "own", "name": o.name, "installed": true, "minutes": 0, "twoWeeks": 0, "last": 0, "cover": "", "hero": "",
                "coverUrl": "", "heroUrl": "", "dir": o.dir || "", "store": "", "run": o.command, "steamId": "", "icon": o.icon || ""
            }));
    const seen = {};
    const out = [];
    for (const raw of (games || []).concat(own)) {
        if (seen[raw.id] || hidden.includes(raw.id))
            continue;
        seen[raw.id] = true;
        const g = Object.assign({ "icon": "" }, raw);
        const app = g.steamId && !windows[g.id] ? "steam_app_" + g.steamId : windows[g.id] || "";
        g.name = String(g.name).replace(/\s*[™®©]/g, "");      // the pixel faces have none of these
        g.pinned = pinned.includes(g.id);
        if (pictures[g.id]) {
            g.cover = g.hero = pictures[g.id];
            g.coverUrl = g.heroUrl = "";
        }
        if (app && !g.minutes && played) {
            const p = played(app);
            if (p && p.s >= 60) {
                g.minutes = Math.floor(p.s / 60);
                g.last = Math.max(g.last, p.last || 0);
            }
        }
        const f = app && frames ? frames[app.toLowerCase()] : null;
        g.fps = f ? f.fps : 0;
        g.low = f ? f.low : 0;
        out.push(g);
    }
    return out.sort((a, b) => b.installed - a.installed || b.pinned - a.pinned || a.pinned && pinned.indexOf(a.id) - pinned.indexOf(b.id)
        || b.last - a.last || a.name.localeCompare(b.name));
}

// how many of the (ordered) games can be played at once
function ready(items) {
    const i = items.findIndex(g => !g.installed);
    return i < 0 ? items.length : i;
}

// ---- Mosaic's wall: 12 columns; the last game's tile is 6×4 cells, the others' 3×2, the free
// slot beside the big one tells about the two weeks; what can be installed goes below as covers ----
const COLS = 12, CELL_W = 138, CELL_H = 134, GAP = 12, HEAD = 62, COVER_H = 207;
function wall(installed, free, stats) {
    const rects = [], slot = i => i < 4 ? [6 + i % 2 * 3, i >> 1 << 1] : [(i - 4) % 4 * 3, 4 + (i - 4 >> 2 << 1)];
    const box = (c, r, w, h) => ({ "x": c * (CELL_W + GAP), "y": r * (CELL_H + GAP), "w": w * (CELL_W + GAP) - GAP, "h": h * (CELL_H + GAP) - GAP });
    const at = stats && installed ? Math.min(installed - 1, 3) : -1;
    let rows = installed ? 4 : 0;
    for (let i = 0; i < installed; i++) {
        if (!i) {
            rects.push(box(0, 0, 6, 4));
            continue;
        }
        const s = slot(at >= 0 && i - 1 >= at ? i : i - 1);
        rects.push(box(s[0], s[1], 3, 2));
        rows = Math.max(rows, s[1] + 2);
    }
    const head = rows * (CELL_H + GAP);
    const top = head + (free ? HEAD : 0);
    for (let i = 0; i < free; i++)
        rects.push({ "x": i % COLS * (CELL_W + GAP), "y": top + Math.floor(i / COLS) * (COVER_H + GAP), "w": CELL_W, "h": COVER_H });
    const two = at >= 0 ? slot(at) : null;
    return {
        "rects": rects,
        "stats": two ? box(two[0], two[1], 3, 2) : null,
        "head": head,
        "width": COLS * (CELL_W + GAP) - GAP,
        "height": free ? top + Math.ceil(free / COLS) * (COVER_H + GAP) - GAP : Math.max(0, head - GAP)
    };
}

// the tile next to the i-th one that way; i itself at the edge
function beside(rects, i, way) {
    const a = rects[i];
    if (!a)
        return 0;
    const flat = way === "left" || way === "right", sign = way === "left" || way === "up" ? -1 : 1;
    const mid = (r, x) => x ? r.x + r.w / 2 : r.y + r.h / 2;
    let best = i, least = Infinity;
    for (let k = 0; k < rects.length; k++) {
        const b = rects[k];
        const along = flat ? (sign > 0 ? b.x - a.x - a.w : a.x - b.x - b.w) : (sign > 0 ? b.y - a.y - a.h : a.y - b.y - b.h);
        if (k === i || along < 0)
            continue;
        // the overlap across: a tile of the same row or column first
        const lo = flat ? Math.max(a.y, b.y) - Math.min(a.y + a.h, b.y + b.h) : Math.max(a.x, b.x) - Math.min(a.x + a.w, b.x + b.w);
        if (flat && lo >= 0)
            continue;
        const cost = along + Math.max(0, lo) * 3 + Math.abs(mid(a, !flat) - mid(b, !flat)) * 0.01 + (flat ? b.y : b.x) * 0.0001;
        if (cost < least) {
            least = cost;
            best = k;
        }
    }
    // the end of a row goes on with the next one
    if (best === i && flat)
        return Math.max(0, Math.min(rects.length - 1, i + sign));
    return best;
}

// ---- the other scenes are one line: down and up jump between its two halves, then by eight ----
function along(i, way, installed, count) {
    if (!count)
        return 0;
    const free = count - installed;
    let to = way === "left" ? i - 1 : way === "right" ? i + 1 : i;
    if (way === "down")
        to = free && i < installed ? installed : i + 8;
    else if (way === "up")
        to = i - 8 >= installed || i < installed ? i - 8 : i > installed ? installed : 0;
    return Math.max(0, Math.min(count - 1, to));
}

// A few delegates walk along a list of any length: the item the slot-th of them holds while the
// list is at `base`
function held(slot, base, slots) {
    return base + ((slot - base) % slots + slots) % slots;
}

// which new window is the game that was asked for. before: raw ids open at the start
function started(windows, before, game, isGame, idOf) {
    const launchers = /^(steam|heroic|net\.lutris\.lutris|lutris|faugus|.*\.faugus)/i;
    return windows.find(w => game.steamId && idOf(w) === "steam_app_" + game.steamId)
        || windows.find(w => !before.includes(w.raw_id) && (isGame(w) || game.source === "own" && !launchers.test(idOf(w)))) || null;
}

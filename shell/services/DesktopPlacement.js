.pragma library

function intersects(a, b, gap) {
    return a.x < b.x + b.width + gap && a.x + a.width + gap > b.x
        && a.y < b.y + b.height + gap && a.y + a.height + gap > b.y;
}

function groupOffset(members, obstacles, dx, dy, width, height, step, gap) {
    const minX = Math.ceil(-Math.min(...members.map(r => r.x)) / step);
    const minY = Math.ceil(-Math.min(...members.map(r => r.y)) / step);
    const maxX = Math.floor((width - Math.max(...members.map(r => r.x + r.width))) / step);
    const maxY = Math.floor((height - Math.max(...members.map(r => r.y + r.height))) / step);
    if (maxX < minX || maxY < minY)
        return null;

    const x = step * Math.max(minX, Math.min(maxX, Math.round(dx / step)));
    const y = step * Math.max(minY, Math.min(maxY, Math.round(dy / step)));
    const blocked = members.some(r => {
        const moved = {x: r.x + x, y: r.y + y, width: r.width, height: r.height};
        return obstacles.some(o => intersects(moved, o, gap));
    });
    return blocked ? null : {x, y};
}

// The free place nearest to (x, y) for a w × h widget among `before` ([x, y, w, h] each), `gap` apart,
// inside an aw × ah screen, on the lines of a grid `g` (0: none). The edges of the others (and of the
// screen) are where a free place can start. None: where it was asked.
function nearest(x, y, w, h, before, gap, aw, ah, g) {
    const free = (px, py) => {
        for (const r of before)
            if (px < r[0] + r[2] + gap && px + w + gap > r[0] && py < r[1] + r[3] + gap && py + h + gap > r[1])
                return false;
        return true;
    };
    if (free(x, y))
        return {x, y};
    // every line once, the nearest first: on a full desk there are dozens, most of them the same
    const lines = (list, size, room, at) => {
        const max = g ? Math.floor((room - size) / g) * g : room - size, out = {};
        for (const v of list)
            for (const e of g ? [Math.floor(v / g) * g, Math.ceil(v / g) * g] : [v])
                out[Math.max(0, Math.min(max, e))] = true;
        return Object.keys(out).map(Number).sort((a, b) => Math.abs(a - at) - Math.abs(b - at));
    };
    const xs = [x, 0, aw - w], ys = [y, 0, ah - h];
    for (const r of before) {
        xs.push(r[0], r[0] + r[2] + gap, r[0] - gap - w);
        ys.push(r[1], r[1] + r[3] + gap, r[1] - gap - h);
    }
    const lx = lines(xs, w, aw, x), ly = lines(ys, h, ah, y);
    let best = null, bestD = Infinity;
    for (const px of lx) {
        const dx = (px - x) * (px - x);
        if (dx >= bestD)
            break;
        for (const py of ly) {
            const d = dx + (py - y) * (py - y);
            if (d >= bestD)
                break;
            if (free(px, py)) {
                best = {"x": px, "y": py};
                bestD = d;
            }
        }
    }
    return best || {x, y};
}

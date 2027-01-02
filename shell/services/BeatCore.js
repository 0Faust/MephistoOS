.pragma library

// ---- the beat: scripts/music-beats.py's guesses ({bpm, beat: epoch ms, …} four times a second) held on
// one grid. A guess often counts the same pulse twice as fast or half as fast, or flips for a
// while to 4:3 or 3:2 of it: those don't move the grid; a different tempo has to hold for
// SWITCH ms first. Locked while most of the last WINDOW ms agreed.
var WINDOW = 6000;
var SWITCH = 3000;
var SHARE = 0.6;

function newBeat() {
    return {
        "P": 0,             // ms a beat
        "anchor": 0,        // epoch ms of a beat
        "since": 0,         // when this tempo was taken
        "first": 0,         // the first guess
        "own": 0,           // the last guess of our pulse (×1, ×2, ×½)
        "inPhase": 0,       // the last guess on our beat
        "votes": [],        // [{at, ok}]
        "others": [],       // [{at, P, beat}] guesses of another pulse, the last SWITCH ms
        "shifted": [],      // [{at, beat}] our tempo off our beat, the last SWITCH ms
        "locked": false
    };
}
// how a guessed period relates to ours: 1 the same, 2 / 0.5 the same pulse counted double or
// half, 0 unrelated; `loose` also takes the 4:3 and 3:2 flips
function related(p, P, loose) {
    var ms = loose ? [1, 2, 0.5, 4 / 3, 3 / 4, 3 / 2, 2 / 3] : [1, 2, 0.5];
    for (var i = 0; i < ms.length; i++)
        if (Math.abs(p / (P * ms[i]) - 1) < 0.025)
            return ms[i];
    return 0;
}
function wrap(x, step) {
    return x - Math.round(x / step) * step;
}
function take(b, P, beat, at) {
    b.P = P;
    b.anchor = beat;
    b.since = b.own = b.inPhase = at;
    b.votes = [];
    b.others = [];
    b.shifted = [];
}
function recent(list, at) {
    while (list.length && list[0].at < at - SWITCH)
        list.shift();
}
// a stretch of SWITCH ms that said the same all along
function held(list, at) {
    return list.length >= SWITCH / 250 * 0.6 && list[0].at <= at - SWITCH * 0.8;
}
function beatFeed(b, msg, at) {
    if (!msg || !(msg.bpm > 0))
        return b;
    var p = 60000 / msg.bpm;
    if (!b.first)
        b.first = at;
    if (!b.P)
        take(b, p, msg.beat, at);
    var strict = related(p, b.P, false);
    if (strict)
        b.own = at;
    else
        b.others.push({
            "at": at,
            "P": p,
            "beat": msg.beat
        });
    if (strict === 1) {
        // the guessed beat on our grid; far off it, our tempo on a beat of its own
        b.anchor += Math.round((msg.beat - b.anchor) / b.P) * b.P;
        var e = wrap(msg.beat - b.anchor, b.P);
        if (Math.abs(e) < 0.2 * b.P) {
            b.anchor += e * 0.3;
            b.P = b.P * 0.85 + p * 0.15;
            b.inPhase = at;
        } else
            b.shifted.push({
                "at": at,
                "beat": msg.beat
            });
    } else if (strict) {
        // the pulse counted double (its beats on ours and halfway) or half (on every other of ours)
        var step = strict === 0.5 ? b.P / 2 : b.P;
        if (Math.abs(wrap(msg.beat - b.anchor, step)) < 0.2 * step)
            b.inPhase = at;
    }
    recent(b.others, at);
    recent(b.shifted, at);
    // our tempo on another beat all along: the grid moves over, the lock stays
    if (at - b.inPhase >= SWITCH && held(b.shifted, at)) {
        b.anchor = msg.beat;
        b.inPhase = at;
        b.shifted = [];
    }
    // our pulse unheard for SWITCH ms and another one all that time: the track's tempo now
    if (!strict && at - b.own >= SWITCH && held(b.others, at)) {
        var same = 0;
        for (var i = 0; i < b.others.length; i++)
            if (related(b.others[i].P, p, false) === 1)
                same++;
        if (same >= b.others.length * 0.8)
            take(b, p, msg.beat, at);
    }
    b.votes.push({
        "at": at,
        "ok": related(p, b.P, true) !== 0
    });
    while (b.votes.length && b.votes[0].at < at - WINDOW)
        b.votes.shift();
    var good = 0;
    for (var k = 0; k < b.votes.length; k++)
        if (b.votes[k].ok)
            good++;
    var share = b.votes.length ? good / b.votes.length : 0;
    // on: most agreeing for a while; off again only well below, or off our beat
    var onBeat = at - b.inPhase < SWITCH;
    b.locked = onBeat && (b.locked ? share >= SHARE - 0.15 : share >= SHARE && at - b.since >= 4000 && b.votes.length >= 12);
    return b;
}

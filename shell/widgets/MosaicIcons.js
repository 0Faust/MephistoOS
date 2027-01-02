.pragma library
.import "MacIcons.js" as Lines
// The shell's pixel icon names (Icons.js) as line icons for the Mosaic look: MacIcons' own where
// it has the meaning, else one drawn here on the same 24-unit grid. "" when there is none: the
// pixel icon stays.
var names = {
    "speakerMute": "volume-x", "bellOff": "bell-off", "logout": "log-out", "rotate": "rotate-ccw", "minimize": "minus",
    "maximize": "maximize", "minus": "minus", "pause": "pause", "next": "skip-forward", "prev": "skip-back",
    "wifiOff": "wifi-off", "wifi1": "wifi-zero", "wifi2": "wifi-low", "ethernet": "ethernet-port", "bolt": "zap",
    "drop": "palette", "note": "file-text", "allDesks": "layers", "strip": "panel-left", "taskbar": "panel-left",
    "calc": "calculator", "gauge": "gauge", "eye": "eye", "crop": "scan", "bot": "bot", "botHorns": "bot",
    "hdd": "hard-drive", "cloud": "cloud", "fingerprint": "lock-keyhole", "laptop": "monitor",
    "heartBroken": "heart", "heartHorns": "heart", "heartSmall": "heart", "sparkleStar": "sparkles", "chat": "bell",
    "share": "external-link", "caps": "type", "touchpad": "mouse", "battery": "battery", "ampoule": "pill", "url": "globe", "screen": "monitor", "clipboard": "clipboard-paste",
    "coffeeSteam": "coffee", "coffeeCold": "coffee", "broadcast": "signal", "spider": "bot", "volume": "volume-2", "video": "camera", "coal": "zap", "sliders": "sliders-horizontal"
};
var own = {
    "pin": '<path d="M12 16v5"/><path d="M8 3h8"/><path d="M9 3v7l-3 4v2h12v-2l-3-4V3"/>',
    "headphones": '<path d="M4 18v-6a8 8 0 0 1 16 0v6"/><rect x="3" y="14" width="4" height="7" rx="1.5"/><rect x="17" y="14" width="4" height="7" rx="1.5"/>',
    "phone": '<rect x="6" y="2" width="12" height="20" rx="2.5"/><path d="M11 18h2"/>',
    "micMute": '<rect x="9" y="2" width="6" height="12" rx="3"/><path d="M5 11a7 7 0 0 0 14 0"/><path d="M12 18v4"/><path d="M3 3l18 18"/>',
    "warn": '<path d="M12 3 2 20h20Z"/><path d="M12 10v4"/><path d="M12 17h.01"/>',
    "cloudSun": '<path d="M12 2v2M4.93 4.93l1.41 1.41M20 12h2M19.07 4.93l-1.41 1.41M15.95 12.65a4 4 0 0 0-5.93-4.13M13 22H7a5 5 0 1 1 4.9-6H13a3 3 0 0 1 0 6z"/>',
    "rain": '<path d="M6 14a4.5 4.5 0 0 1 .6-8.9 6 6 0 0 1 11.3 1.7A3.7 3.7 0 0 1 18 14"/><path d="M8 17v3"/><path d="M12 18v3"/><path d="M16 17v3"/>',
    "snow": '<path d="M6 14a4.5 4.5 0 0 1 .6-8.9 6 6 0 0 1 11.3 1.7A3.7 3.7 0 0 1 18 14"/><path d="M8 18h.01"/><path d="M12 20h.01"/><path d="M16 18h.01"/>',
    "storm": '<path d="M6 14a4.5 4.5 0 0 1 .6-8.9 6 6 0 0 1 11.3 1.7A3.7 3.7 0 0 1 18 14"/><path d="m13 12-3 5h4l-3 5"/>',
    "fog": '<path d="M4 7h16"/><path d="M4 12h12"/><path d="M8 17h12"/>',
    "coffee": '<path d="M4 9h13v6a5 5 0 0 1-5 5H9a5 5 0 0 1-5-5Z"/><path d="M17 10h1a3 3 0 0 1 0 6h-1"/><path d="M8 3v3"/><path d="M13 3v3"/>',
    "leaf": '<path d="M5 19C4 10 10 4 20 4c0 10-5 16-13 15"/><path d="M5 21c1-5 4-8 9-11"/>',
    "plane": '<path d="M21 3 3 10l7 3 3 7Z"/><path d="m21 3-11 10"/>',
    "bluetoothOff": '<path d="m7 17 5-5v10l5-5-2-2"/><path d="M12 7V2l5 5-2 2"/><path d="M3 3l18 18"/>',
    "pen": '<path d="M4 20l1-5L16 4l4 4L9 19Z"/><path d="m14 6 4 4"/>',
    "pill": '<rect x="2" y="8" width="20" height="8" rx="4" transform="rotate(-45 12 12)"/><path d="m9 9 6 6"/>',
    "skull": '<path d="M12 3a8 8 0 0 0-5 14.2V21h10v-3.8A8 8 0 0 0 12 3Z"/><circle cx="9" cy="11.5" r="1.3"/><circle cx="15" cy="11.5" r="1.3"/><path d="M12 18v3"/>',
    "ghost": '<path d="M5 21V10a7 7 0 0 1 14 0v11l-3-2-2 2-2-2-2 2-2-2Z"/><path d="M9.5 10h.01"/><path d="M14.5 10h.01"/>',
    "eye-off": '<path d="M2 12s3.5-6.5 10-6.5S22 12 22 12s-3.5 6.5-10 6.5S2 12 2 12Z"/><circle cx="12" cy="12" r="2.8"/><path d="M4 4l16 16"/>',
    "signal": '<path d="M5 20v-4"/><path d="M10 20v-8"/><path d="M15 20V8"/><path d="M20 20V4"/>',
    "save": '<path d="M5 3h11l4 4v13a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1Z"/><path d="M8 21v-7h8v7"/><path d="M8 3v5h7"/>',
    "upload": '<path d="M12 16V4"/><path d="m7 9 5-5 5 5"/><path d="M4 20h16"/>',
    "move": '<path d="M12 3v18"/><path d="M3 12h18"/><path d="m9 6 3-3 3 3"/><path d="m9 18 3 3 3-3"/><path d="m6 9-3 3 3 3"/><path d="m18 9 3 3-3 3"/>',
    "height": '<path d="M12 3v18"/><path d="m8 7 4-4 4 4"/><path d="m8 17 4 4 4-4"/>',
    "width": '<path d="M3 12h18"/><path d="m7 8-4 4 4 4"/><path d="m17 8 4 4-4 4"/>',
    "eq": '<path d="M5 20v-5"/><path d="M9.7 20V9"/><path d="M14.3 20V4"/><path d="M19 20v-8"/>',
    "arrow-up": '<path d="M12 20V4"/><path d="m6 10 6-6 6 6"/>',
    "arrow-down": '<path d="M12 4v16"/><path d="m6 14 6 6 6-6"/>',
    "arrow-left": '<path d="M20 12H4"/><path d="m10 6-6 6 6 6"/>',
    "arrow-right": '<path d="M4 12h16"/><path d="m14 6 6 6-6 6"/>',
    "enter": '<path d="M20 5v6a4 4 0 0 1-4 4H4"/><path d="m9 10-5 5 5 5"/>',
    "cd": '<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="2.5"/>'
};

function has(name) {
    return !!(own[name] || names[name] || Lines.fromPixel(name));
}
// The signs people write with letters, as the icon of the same meaning. A font draws them each in its
// own way: a hair-thin cross, a triangle off the middle. `!`: filled.
var marks = {
    "×": "x", "✕": "x", "✖": "x", "✓": "check", "★": "star!", "☆": "star", "▾": "chevron-down", "▼": "chevron-down",
    "▴": "chevron-up", "▲": "chevron-up", "▸": "chevron-right", "›": "chevron-right", "◂": "chevron-left", "‹": "chevron-left",
    "▶": "play!", "↻": "refresh-cw", "⏎": "enter", "⧉": "copy", "✎": "pen", "＋": "plus",
    "↑": "arrow-up", "↓": "arrow-down", "←": "arrow-left", "→": "arrow-right"
};
// A label into {lead, text, tail}: a sign alone, or parted from the words by a space. An arrow among
// words stays a letter (it says «to», or a direction in a list where not each one has an icon).
function marked(label) {
    const t = String(label || "").trim(), none = { lead: "", text: label, tail: "" };
    if (marks[t])
        return { lead: marks[t], text: "", tail: "" };
    const sign = (edge, rest) => /\s/.test(rest) && !"↑↓←→".includes(edge) && marks[edge] || "";
    const lead = sign(t[0], t[1]), tail = sign(t[t.length - 1], t[t.length - 2]);
    return lead || tail ? { lead: lead, text: t.slice(lead ? 1 : 0, tail ? -1 : undefined).trim(), tail: tail } : none;
}
function url(name, color, stroke) {
    if (name.endsWith("!"))
        return Lines.url(name.slice(0, -1), color, stroke, color);
    const same = !own[name] && own[names[name]] ? names[name] : name;
    if (!own[same])
        return Lines.url(names[name] || Lines.fromPixel(name) || name, color, stroke);
    return "data:image/svg+xml;utf8," + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="' + color
        + '" stroke-width="' + stroke + '" stroke-linecap="round" stroke-linejoin="round">' + own[same] + "</svg>");
}
// the line's weight on the 24-unit grid: about 1.9, and on a small icon never under 1.4 px (thinner
// breaks into dots on a slant)
function stroke(size) {
    return Math.max(1.9, Math.min(3, 1.4 * 24 / Math.max(1, size)));
}

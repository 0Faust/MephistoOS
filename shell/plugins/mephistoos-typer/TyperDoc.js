.pragma library

// Pure Markdown / text editing helpers for MephistoOS Typer.

function wrapSelection(text, start, end, before, after, placeholder) {
    const s = String(text || "");
    const a = Math.max(0, Math.min(s.length, start));
    const b = Math.max(a, Math.min(s.length, end));
    const selected = a < b ? s.slice(a, b) : String(placeholder || "text");
    const out = s.slice(0, a) + before + selected + after + s.slice(b);
    return {
        text: out,
        selStart: a + before.length,
        selEnd: a + before.length + selected.length
    };
}

function prefixLine(text, pos, prefix) {
    const s = String(text || "");
    const p = Math.max(0, Math.min(s.length, pos));
    const lineStart = s.lastIndexOf("\n", Math.max(0, p - 1)) + 1;
    const out = s.slice(0, lineStart) + prefix + s.slice(lineStart);
    return {
        text: out,
        cursor: p + prefix.length
    };
}

function extractHeadings(text) {
    const lines = String(text || "").split("\n");
    const out = [];
    let offset = 0;
    for (let i = 0; i < lines.length; i++) {
        const m = /^(#{1,6})\s+(.+)$/.exec(lines[i]);
        if (m) {
            out.push({
                level: m[1].length,
                title: m[2].trim(),
                offset: offset
            });
        }
        offset += lines[i].length + 1;
    }
    return out;
}

function findAll(text, query) {
    const s = String(text || "").toLowerCase();
    const q = String(query || "").toLowerCase();
    if (!q)
        return [];
    const hits = [];
    let idx = 0;
    while (idx <= s.length - q.length && hits.length < 500) {
        const at = s.indexOf(q, idx);
        if (at < 0)
            break;
        hits.push(at);
        idx = at + Math.max(1, q.length);
    }
    return hits;
}

function replaceAll(text, query, replacement) {
    const s = String(text || "");
    const q = String(query || "");
    if (!q)
        return { text: s, count: 0 };
    const low = s.toLowerCase();
    const ql = q.toLowerCase();
    let out = "";
    let idx = 0;
    let count = 0;
    while (idx <= s.length) {
        const at = low.indexOf(ql, idx);
        if (at < 0) {
            out += s.slice(idx);
            break;
        }
        out += s.slice(idx, at) + String(replacement || "");
        idx = at + q.length;
        count++;
    }
    return { text: out, count: count };
}

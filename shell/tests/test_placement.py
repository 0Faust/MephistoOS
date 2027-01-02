#!/usr/bin/env python3
"""Where a desktop widget lands beside the others (services/DesktopPlacement.js)."""
from __future__ import annotations

import json
import shutil
import subprocess
import unittest
from pathlib import Path

SHELL = Path(__file__).resolve().parents[1]


@unittest.skipUnless(shutil.which("node"), "needs node")
class Nearest(unittest.TestCase):
    def js(self, code):
        src = (SHELL / "services/DesktopPlacement.js").read_text().replace(".pragma library", "")
        r = subprocess.run(["node", "-e", f"{src}\n{code}"], capture_output=True, text=True, timeout=10)
        self.assertEqual(r.returncode, 0, r.stderr)
        return json.loads(r.stdout)

    def test_a_free_wish_stays(self):
        self.assertEqual(self.js("console.log(JSON.stringify(nearest(16,32,100,100,[[200,0,50,50]],4,1000,800,16)))"), {"x": 16, "y": 32})

    def test_it_goes_next_to_the_one_in_its_place(self):
        self.assertEqual(self.js("console.log(JSON.stringify(nearest(0,32,92,92,[[0,0,92,92]],4,1000,800,16)))"), {"x": 0, "y": 96})

    def test_no_room_at_all(self):
        self.assertEqual(self.js("console.log(JSON.stringify(nearest(10,10,90,90,[[0,0,100,100]],4,100,100,0)))"), {"x": 10, "y": 10})

    def test_the_same_places_as_trying_every_pair(self):
        r = self.js("""
let seed = 7; const rnd = n => (seed = seed * 16807 % 2147483647) % n;
let bad = 0;
for (let t = 0; t < 400; t++) {
    const g = t % 2 ? 16 : 0, W = 1920, H = 1032, gap = 4, before = [];
    for (let i = 0; i < 6; i++) before.push([rnd(90) * 16, rnd(40) * 16, 92 + rnd(20) * 16, 92 + rnd(12) * 16]);
    const w = 92 + rnd(20) * 16, h = 92 + rnd(12) * 16, x = rnd(90) * 16, y = rnd(40) * 16;
    const px = Math.min(x, Math.floor((W - w) / 16) * 16), py = Math.min(y, Math.floor((H - h) / 16) * 16);
    const free = (a, b) => !before.some(r => a < r[0] + r[2] + gap && a + w + gap > r[0] && b < r[1] + r[3] + gap && b + h + gap > r[1]);
    const c = (v, m) => Math.max(0, Math.min(g ? Math.floor(m / g) * g : m, v));
    let xs = [px, 0, W - w], ys = [py, 0, H - h];
    for (const r of before) { xs.push(r[0], r[0] + r[2] + gap, r[0] - gap - w); ys.push(r[1], r[1] + r[3] + gap, r[1] - gap - h); }
    if (g) { const l = a => a.flatMap(v => [Math.floor(v / g) * g, Math.ceil(v / g) * g]); xs = l(xs); ys = l(ys); }
    let d0 = Infinity;
    for (const a of xs) for (const b of ys) { const p = c(a, W - w), q = c(b, H - h), d = (p - px) ** 2 + (q - py) ** 2; if (d < d0 && free(p, q)) d0 = d; }
    const n = nearest(px, py, w, h, before, gap, W, H, g), d = (n.x - px) ** 2 + (n.y - py) ** 2;
    if (d0 < Infinity ? d !== d0 || !free(n.x, n.y) : d !== 0) bad++;
}
console.log(bad);""")
        self.assertEqual(r, 0)


if __name__ == "__main__":
    unittest.main()

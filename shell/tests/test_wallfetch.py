#!/usr/bin/env python3
"""scripts/wallfetch.py: what is asked of Wallhaven, and what its troubles are called."""
from __future__ import annotations

import contextlib
import io
import json
import sys
import unittest
import urllib.error
import urllib.parse
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import wallfetch as wf  # noqa: E402

ANSWER = {"data": [{"id": "abc", "path": "https://w.wallhaven.cc/full/ab/wallhaven-abc.png", "thumbs": {"large": "https://t/abc.jpg"},
                    "dimension_x": 3840, "dimension_y": 2160, "file_size": 5, "url": "https://wallhaven.cc/w/abc"}], "meta": {"last_page": 7}}


class Wallhaven(unittest.TestCase):
    def run_main(self, *args, answer=ANSWER, trouble=None):
        out = io.StringIO()
        with mock.patch.object(wf, "fetch", side_effect=trouble, return_value=json.dumps(answer)) as fetch, contextlib.redirect_stdout(out):
            wf.main(list(args))
        url = fetch.call_args[0][0] if fetch.called else ""
        return json.loads(out.getvalue()), dict(urllib.parse.parse_qsl(urllib.parse.urlsplit(url).query)), url

    def test_search(self):
        r, q, _ = self.run_main("wallhaven", "", "1", "")
        self.assertEqual((r["last"], r["items"][0]["name"], r["items"][0]["size"]), (7, "wallhaven-abc.png", 5))
        self.assertEqual((q["sorting"], q["topRange"], q["atleast"], q["categories"]), ("toplist", "1M", "1920x1080", "111"))
        _, q, _ = self.run_main("wallhaven", "city&purity=111", "3", "16x9", "anime", "date_added", "3840x2160")
        self.assertEqual((q["q"], q["page"], q["ratios"], q["categories"], q["sorting"], q["atleast"]),
                         ("city&purity=111", "3", "16x9", "010", "date_added", "3840x2160"))
        self.assertEqual(q["purity"], "100")
        _, q, _ = self.run_main("wallhaven", "city", "1", "", "x", "x", "x")
        self.assertEqual((q["sorting"], q["categories"], q["atleast"]), ("relevance", "111", "1920x1080"))

    def test_tags(self):
        answer = {"data": {"tags": [{"name": "city", "purity": "sfw"}, {"name": "x", "purity": "sketchy"}]}}
        r, _, url = self.run_main("tags", "wh-abc", answer=answer)
        self.assertEqual((r, url), ({"id": "wh-abc", "tags": ["city"]}, "https://wallhaven.cc/api/v1/w/abc"))
        self.assertIn("error", self.run_main("tags", "wh-../x")[0])

    def test_troubles(self):
        for trouble, word in ((urllib.error.HTTPError("u", 429, "", None, None), "busy"), (urllib.error.HTTPError("u", 403, "", None, None), "site"),
                              (urllib.error.URLError("x"), "offline"), (TimeoutError(), "offline"), (OSError(28, "x"), "disk")):
            self.assertEqual(self.run_main("wallhaven", "a", trouble=trouble)[0], {"error": word})


if __name__ == "__main__":
    unittest.main()

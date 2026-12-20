# Third-party parts

Everything in this repository not listed here is © 2026 MixaDoDs under the MIT license
([`LICENSE`](LICENSE)). The parts below were made by others and keep their own licenses.

| What | Where | License | Source |
|---|---|---|---|
| Caveat | `shell/data/fonts/` | SIL OFL 1.1 | [googlefonts/caveat](https://github.com/googlefonts/caveat) |
| Jacquard 12, Jacquard 24 | `shell/data/fonts/` | SIL OFL 1.1 | [Soft Type Jacquard](https://github.com/scfried/soft-type-jacquard) |
| Jacquard 12 Hell (Jacquard 12 + Cyrillic) | `shell/data/fonts/` | SIL OFL 1.1 (a modified version) | ours on top of Jacquard 12 |
| Departure Mono | `shell/data/fonts/` | SIL OFL 1.1 | [Departure Mono](https://departuremono.com) by Helena Zhang |
| App icons of the setup wizard | `shell/data/app-icons/` | the apps' own; Simple Icons: CC0 | 16×16 pixel versions (`shell/scripts/app-icons.py`) of each app's icon from Flathub's appstream or of [Simple Icons](https://simpleicons.org) (CC0) for the tools without one. The logos are trademarks of their owners, used only to show which app is meant. |
| pixelarticons (one of the shell's icon styles, converted) | `shell/widgets/IconSets.js` | MIT | [halfmage/pixelarticons](https://github.com/halfmage/pixelarticons) |
| Pixel Icon Library by HackerNoon (an icon style, converted) | `shell/widgets/IconSets.js` | CC BY 4.0 | [hackernoon/pixel-icon-library](https://github.com/hackernoon/pixel-icon-library) |
| Lucide icons (line icons as SVG path data) | `shell/widgets/MacIcons.js` | ISC (the ones derived from Feather: MIT) — notices below | [lucide.dev](https://lucide.dev), lucide-static 1.52.0, unmodified paths |
| Claude Companion plugin (a port) | `shell/plugins/claude-companion/` | MIT (below) | [lowcache/noctalia-claude-plugin](https://github.com/lowcache/noctalia-claude-plugin) |
| Serpantinum theme & liquid-glass shader (ported via pc-kit) | `shell/modules/serp/` | GNU AGPL v3 | [ilyamiro/serpantinum](https://github.com/ilyamiro/serpantinum) — see [`CREDITS.md`](CREDITS.md) |

The SIL OFL 1.1 text with every font's copyright line: [`LICENSES/OFL-1.1.txt`](LICENSES/OFL-1.1.txt).

## Ideas, no code taken

The manifests credit these Noctalia plugins as the idea behind angelOS's own versions; their
code was not copied. Their licenses could not be checked (the repositories were not found):

- `cat` — idea: DotNetRob/cat (credited as MIT)
- `speedtest` — idea: nilsonlinux/speedtest-meter (credited as MIT)
- `web-search` — after notfinaldev/web-search (credited as MIT)

## Synthesised assets

- `shell/plugins/osu-mini/sfx/{hit,miss,perfect,break}.wav` — synthesised from scratch by
  `shell/plugins/osu-mini/sfx/gen_sfx.py` (MIT).
- All other shell sounds are synthesised by `shell/scripts/y2k-sounds.py` / `shell/scripts/soundlib.py`.
- The Wallhaven wallpapers, SDDM `pixel-cyberpunk`, LazyVim, and Spicetify themes from upstream AngelOS-Dotfiles
  are not shipped in MephistoOS.

Not third-party: the angel's and the demon's sprites (`shell/modules/y2k/sprites/`) are the author's.
NEEDY GIRL OVERDOSE and Undertale are only referenced (names, a voice style made by the synthesiser) — none of
their art or sound is included.

## Notices

### Cozette — MIT

```
MIT License

Copyright (c) 2020, Ines <ines@moonwit.ch>

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

### noctalia-claude-plugin (the Claude Companion port) — MIT

```
MIT License

Copyright (c) 2026 lowcache

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

pixelarticons' MIT notice and the HackerNoon credit are in
[`ICON-CREDITS.md`](.config/quickshell/angelos/docs/ICON-CREDITS.md).

### Lucide — ISC (and Feather — MIT, for the icons derived from it)

```
ISC License

Copyright (c) 2026 Lucide Icons and Contributors

Permission to use, copy, modify, and/or distribute this software for any
purpose with or without fee is hereby granted, provided that the above
copyright notice and this permission notice appear in all copies.

THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
```

```
The MIT License (MIT) (for the Lucide icons derived from Feather: airplay, calendar, check,
chevron-*, clock, command, download, info, lock, log-out, maximize, minimize, minimize-2, minus,
monitor, moon, music, plus, power, search, terminal, trash-2, type, x and others)

Copyright (c) 2013-present Cole Bemis

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

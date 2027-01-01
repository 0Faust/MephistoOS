# Battery and notification windows; Serpantinum in the wallpaper's colours

**Why.** The owner's screenshots (Mephisto, Relic): gauges and notification cards looked unfinished. Serpantinum wore a fixed emerald whatever the wallpaper.

**Decided with the owner**
- Notifications: one card for every message or group, no frame around the list, one small cross inside the card, the time once, «Тихий режим» as a row with its switch at the right edge.
- Battery: «94%» in one face on one line; Relic's stars whole, a part-filled one dimmed; Mephisto: ten small hearts at the picture's own size (never scaled: scaling blurs them).
- Serpantinum: shape, serpent and scales stay; colours come from the wallpaper (ground and three bright ones) and flow into the new ones. «Змей» (emerald) stays in the palette list.
- Mosaic does not change.

**Approaches.** Nudging margins: doesn't cure double frames and plates in plates. One accent from the wallpaper, as before: every picture gives nearly the same theme. Chosen: a new list (`NotifJournal.qml`; Mosaic keeps the old one, `MosaicNotifs.qml`) and four tones (`wall_tones` in `wallpaper-color.py`, `Glass.js: wall`, `appearance.wallTones`).

**Rules.** Text and accents read at 4.5:1 or better on both grounds, day and night (`test_glass.py`). Another colour scheme, a hand-picked accent or a part of the picture gives only its accent.

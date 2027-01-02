# Changelog

All notable changes to MephistoOS are documented in this file.

## [Unreleased]

### Added
- **The game library, Mod+Shift+G** (also «Game library» in Start's search): every game from Steam, Heroic and the other launchers on one full screen, over a running game too. Installed ones come first, then what can be installed. Start with Enter, type to search, pin, hide, change the picture, add a game of your own (a program or a command). It says how long and when you played and, once the game panel has measured them, how many frames the game gives; a Steam game's launch options can be changed right there. While a game starts, a screen with its picture stays until its window appears.
- **Each theme shows the library in its own way**: tiles on glass (Mosaic), covers on a ribbon (Serpantinum), a television in a room, by day or by night (Classic), a winged altar (Relic), slanted shards (Mephisto).
- **The library works from a gamepad**: sticks or cross, an on-screen keyboard for the search. Holding the centre button for a second opens it from the desktop, never in a game; Settings → System & OS → Games turns that off.
- **The disks widget shows what takes the most room** (Mosaic): games, system, pictures and so on, as a thin bar in three colours. Counted on your computer once a day, in the background, on mains only and never during a game; «Count now» is in its menu.
- **Every theme opens and closes windows, and changes desks, in its own way**: Classic gathers them from pixels, Relic parts an altar's wings, Mephisto cracks with lava and burns, in Serpantinum a serpent crosses the screen, Mosaic slides a sheet of glass. «As the theme» changes along with the theme; any one can be picked on its own in Settings → Desktop, on the page of animations and desks.

### Changed
- **Clean crosses, arrows and stars** (Mosaic and Serpantinum): signs that came out of a font, or too thin, are line icons now, the windows' close button a little larger.
- **Mosaic's widgets are calmer**: one sheet of frosted glass without a title bar (the name comes up under the pointer), their lines, bars and icons in the wallpaper's own colours. One widget can have its old frame back (right-click → Frame).
- **Screen time has one counter instead of two.** The quick panel and Settings show the same numbers now; the history of both is joined once, the old file is put aside in `~/.local/state/mephistoos/archives/`.

### Fixed
- **Mosaic's taskbar is solid when it hides by itself**: it comes out over windows, and their words and frames no longer show through it and cut across the clock.
- A desk full of widgets no longer freezes the shell while it looks for a free place for each.
- **The game panel counts frames in DirectX 12 games.** It showed none there, though the counting was on. Games where it was turned on in 1.2.0 need the button «Show frames» once more, and a restart of Steam.
- The NVIDIA temperature is back in the game panel with driver 620.

## [1.2.0] - 2027-01-02

### Added
- **The AI centre shows what the agents are doing now**: Claude Code, Codex, OpenCode, Antigravity and freebuff, each with its project, how long it has worked and a button to its window. A notification comes when one has finished (after more than 20 seconds of work) or waits for your answer; a click opens its window. Off in Settings → Notifications. For Claude Code and Codex the button “Exact” adds a few lines to their own settings, after showing what and where, so that “waiting for you” is known at once; it takes them out again too.
- **Mosaic, light and glass**: its panels are frosted glass over the wallpaper, and the edges of buttons, rows and tiles light up near the pointer. On battery saving, with blur off or high contrast they are solid.
- **Mosaic's Start in groups**: drag a tile anywhere, the others make room; dropped below all it starts a new group, a click on a group's name renames it. With the keys: arrows, and Ctrl+Shift+arrows to move a tile. New live tiles: the nearest reminder, the AI agents, the battery, the load and photos from a folder («Add a tile»); the weather shows five days ahead; live tiles can be large.
- **Mosaic's other screens**: quick settings open with the tiles, the sliders and the music, the rest behind «More»; the calendar marks the days with reminders and has notifications as cards; the search is one plain list; the lock screen has a glass card, the nearest reminder (its words only where Settings → Lock allows the text) and the music. The Mosaic login screen has the card too, after it is installed again in Settings → Lock.
- **A cursor of its own for every theme**, changing with it: ordinary clean shapes, smooth at every size, in the theme's colours. Ivory (Classic), gold (Relic), ember (Mephisto), the wallpaper's colour (Serpantinum and Mosaic). Each comes light and dark, as the appearance is, or always the one you like. Settings → Cursor turns this off or keeps one set for all themes; a cursor you had picked before stays.

- **The game mode works only while you play**: on when a game is in front, off 10 seconds after you leave it, however long its window stays open. On battery it doesn't raise the power. It knows games started by Steam, Heroic, Faugus and Lutris, no longer takes launchers for games, and your own word («a game» / «not a game») goes first: Settings → System & OS → Games.
- **The game panel, Mod+G**: over the game, never by itself. Frames a second and the worst drops, temperatures, battery, the game's and the voice chat's volume apart, a screenshot, a recording of the whole screen, quiet, «this is (not) a game». Measured only while it is open. The frames need MangoHud in the game: one button turns it on for a Steam game, with a warning where there is anti-cheat.
- **The instant replay (Mod+Alt+G) runs only while you play**, so it costs nothing the rest of the day. A switch in Settings → Screenshots and recording keeps it always on.
- **What came while you played**: notifications stay off the game, one card after it tells how many there were and from whom. Urgent ones and calls show at once. A hidden taskbar doesn't come out to the pointer over a game either.
- **A loading screen for every theme**: a drop of light becomes the Halo (Serpantinum), tiles fly together into the sign and part onto the desktop (Mosaic), a rose window lights up pane by pane (Relic), lava breaks the stone (Mephisto), the cat's desk (Classic). It greets you by name for the hour and shows today's nearest reminder; Settings → Loading screen → «Greet me» turns that off. Two and a half seconds, a click skips it.

### Removed
- **The spinning CD of the old loading screen**, and the donation link on the Sponsor page: the button comes back when `shell/data/sponsor.json` has a link.
- **osu!mini, the screen chalk, the experimental sidebar and the theme studio (Mod+Ctrl+D).** What the theme studio set is in Settings → Appearance; the gesture from the right edge opens notifications. Mod+Ctrl+D is free again, unless you gave it something of your own. The lyric line still moves with the music's beat.
- **The story, all of it**: the angel and the demon with their lines, hell and its circles, the novel, the diary, the flip phone, the story mini-games, the achievements, the cobwebs, the wizard's story opening and the fastfetch styles that went with them. Every look the achievements used to open is open to all. Saves are not lost: they are put aside in `~/.local/state/mephistoos/archives/story-saves.tar.gz`. The cat, the real phone's link, search by circle and lens, the games, Typer, Celestia and all five themes stay.
- `--import-angelos` and the scripts for moving from AngelOS and back.

### Fixed
- **The loading screen never showed at login** (since 1.1.0), and «Show it now» stood still on its first frame. Notifications now wait for its end.
- **«60 Hz on battery» did nothing** since the move to Umbriel. It works again, is on by default and has a switch in the battery's panel; the brightness goes down off the charger and comes back with it (Settings → Power & battery → The screen on battery). In games too, unless told otherwise.
- **The Halo came out over games and films.** Since the move to Umbriel the shell had not noticed full-screen windows at all. Now it does again: over them the Halo, notification cards and volume bars stay away, sounds are quiet, the screen does not go to sleep and the live wallpaper rests (each as set in Settings). A game in a window or maximized keeps the Halo, Serpantinum's dock and the cards away too.
- **Screen recording on laptops with two video cards** never started and said nothing: it asked the NVIDIA card the session keeps asleep. Now the card that draws the screen encodes, and a recording that can't start says so.
- **«f name» in the launcher** found files but showed blank rows.
- **A panel opened by a key or a gesture while the taskbar is hidden** was covered by the bar as it came out.
- **A right click between the tiles** closed Start.
- **Mod+W did nothing for a window alone in its column.** Now the window joins its neighbour as a tab and, pressed again, goes back out. Where there is nothing to join (one window, a floating one, layouts without tabs) it shows all windows and desks.
- **Mod+/ on the Russian layout** moved a window instead of opening the list of keys: that key writes a period there, and Mod+Period was bound too. Mod+Period now opens the list as well; Mod+] still moves the window.
- **Alt+Shift+Tab** went forward where Alt+Shift switches the keyboard layout; now back.
- **`mephisto restart` after an update** also restarts the part that talks to the compositor, if it is newer than the running one.
- **Commands Umbriel 1.1 turned down without a word**: tabs for a column, a window's exact width and height, moving a window by a step, sending a desk to another monitor.
- **Keys the shell promised but nothing was bound to**: Mod+Ctrl+A (AI centre), Mod+Ctrl+D (theme studio), Mod+Ctrl+P (system modes), Mod+P and a laptop's display key (second screen), Mod+Ctrl+X (show the window on stream), Mod+Ctrl+Shift+X (hide the app on stream). They are added to your own keys once, where the key is free; one you remove doesn't come back. Hints naming keys that never existed are corrected.
- **Alt+Tab for people outside the `input` group** (everyone after a fresh install): a quick tap left the switcher hanging and changed nothing. Now it picks the window by itself a moment after the last Tab, and the installer offers the group, with which letting Alt go picks at once. The «Umbriel's own» style, which switched Alt+Tab off, is gone.
- **Installing on a fresh Arch**: the one-command installer stopped at «git missing» before it got to the packages that bring git.
- **Classic's headings on a new machine** were set in an ordinary font: theirs can't be downloaded by a script. The installer brings Pixelify Sans, and the shell and the login screen use it where Pixeloid isn't.
- **Logging in after a session that broke off**: the new one took the old one's leftover for a stranger's, waited 12 seconds and closed.
- **Living wallpapers made before the rename** are recognised again.
- **Settings of sounds, the boot screen and the sparkles** are moved whichever way the new version first starts; after a crash or a reload right after an update they could go back to the defaults.
- **Commands the shell names but the terminal didn't know**: `mephisto updates`, `devices`, `quicklook`, `share`, `discord` and any other function of the shell. The file managers' menu items «Quick Look», «Squeeze for Discord» and «Send nearby» work.
- **macOS cursor sets installed by hand** (macOS-BigSur and others) can be picked again.
- **Two taskbars at once**: after `mephisto restart` the session could, once in a while, take the running shell for a missing one and start a second next to it.
- **A wrong password** in the shell's password window is said, not just wiped. The setup wizard's install log is in the wizard's language, and pacman's question it answers itself is no longer shown.
- **Apps from the AUR on a fresh Arch** (Spotify's theme and others) failed to build: the tools they are built with are installed first.
- **Without a graphics card** (most virtual machines) the session closed right after the password: now the processor draws it.
- **A browser's video keeps the screen awake** again, and only while it plays; «О системе» names the version that is installed.
- **The Steam theme** was never put together: its script looked for a file by an old name.
- **The serpent on the Serpantinum bar** holds its head straight and creeps from desk to desk in one smooth motion, near or far.

### Changed
- **MephistoOS goes by its own name everywhere**; AngelOS, which it grew out of, is thanked in `CREDITS.md`. Files installed under the old name (app colours for GTK, Qt and terminals, fonts, cursors, file manager actions) are renamed by themselves at the next start, together with the lines that read them. A file you changed or linked from elsewhere stays as it is, and `mephisto doctor` names it. An old file that has to go is put aside in `~/.local/state/mephistoos/backups/old-names-…`, not deleted. Plugins written for the old name keep working; recovery saves and the password store are still found.
- **Settings of sounds, the boot screen and the sparkles** have sections of their own (`sfx`, `boot`, `desktop`). They move by themselves; the file as it was stays next to it as `settings.json.before-story-removal`.
- **Dictation (Voxtype) no longer starts at login**: Mod+Shift+V brings it up, and two minutes after the last use it is unloaded.

## [1.1.0] - 2027-01-02

### Added
- **The setup wizard caught up with the shell**: all five themes with their real shots, a wallpaper step (a picture, a live one, the Classic studio; the online search can open right after the wizard), warm light in the evening, and «Для оболочки»: what the shell itself uses, what is missing and what each package is for, installed with the same one password.
- **One list of the shell's own packages** (`shell/data/shell-packages.json`) for the wizard, the one-command installer and the offer after an update; the installer now also brings gtk-layer-shell, libvips, cava, yt-dlp, translate-shell, gpu-screen-recorder, hunspell, smartmontools, pacman-contrib and libsecret.
- **Pictures from Wallhaven inside the picker** («Найти в сети»): search as you type, the best of the month, popular, new or random ones, by category, resolution and shape, scrolling on without end. A panel shows the whole picture, its size and its tags (a click searches for one); one click downloads it and puts it up everywhere, on one monitor or on one desk, or only saves it. Safe pictures only, no account.
- **Live wallpapers that change by themselves** («Живые» → «Плейлисты и время»): playlists (every so many minutes or with every new song, in order or shuffled), a wallpaper or a playlist for the morning, the day, the evening and the night, and one for while music plays. The wallpaper picked before is never overwritten: turn this off and it is back.
- **Wallpapers to music**: «Сейчас играет» shows the cover, the title and the spectrum of what the computer plays, and the «Под музыку» filter finds the Workshop wallpapers that move to it.
- **Live wallpapers from YouTube**: search or paste a link, one click downloads and puts it up; a long video gives a piece of 3 minutes. The shell can fetch yt-dlp for itself, without a password.
- **The themes in Settings → Appearance are shown as they look**: a large shot of the one in use (or under the pointer) and a row of all five; the quick picker shows the same shots.
- **Serpantinum follows the wallpaper**: the glass takes the picture's own ground, the serpent three of its bright colours, and they flow into the new ones when the wallpaper changes. The emerald «Змей» is still in its palette list.
- **Notifications under the calendar** in Classic, Relic and Mephisto redrawn: one kind of card, a small cross inside it, a row for the quiet mode. The battery window: ten small hearts (Mephisto), whole stars (Relic), the figure in one face.
- **Mosaic theme** (Settings → Appearance): a flat look with rounded corners, line icons and a smooth font, coloured from the wallpaper's own accent, day and night. Start has live tiles (clock, weather, music) next to the app list, and a search box sits on the bar. Quick settings, notifications, the volume display, all windows follow it. The desktop widgets have their own drawing: live CPU and GPU graphs, a light clock with coloured weather, a player with round buttons, folder tiles. The bar's right side is compact: one arrow opens the tray and the folded widgets together, the player is one button and the song, and the battery is an ordinary battery. The lock and the login screen have a matching look, «Мозаика» (Settings → Lock), which works with any theme.
- **Deleting wallpapers**: «Удалить» (or Del) in the picker, asked twice. A picture goes to the trash with its night version and copies, a downloaded video too; an own video only leaves the list; a Workshop one opens in Steam to unsubscribe from. Where a deleted one was up, another takes its place.
- **Live wallpapers from the internet**: «Живые» searches the Steam Workshop and MotionBGS. A Workshop one opens in Steam to subscribe to, and the shell says when it has arrived; a MotionBGS video downloads and goes up in one click. No keys or passwords.
- **Live wallpapers in the shell**: the picker's «Живые» tab lists Steam Workshop wallpapers (scenes, videos, web pages) and videos of your own, with sound, pause and a wallpaper per monitor or desk. The chosen one comes back by itself after a restart, over its still picture, and a failed one leaves the still. Needs the Frame Rust engine (`~/.local/opt/frame-rust`), Wallpaper Engine for scenes, and `gtk-layer-shell` for web pages.
- **16-bit Pixelorama `classic` asset suite** (`shell/assets/classic/`):
  - 9-slice window & popup frame (`window_frame.png`) and titlebar buttons (`btn_min`, `btn_max`, `btn_close`, `btn_close_hover`) wired into `PxWindow`, `StartWin11`, `Launcher`, `Osd`, `PxMenuList`, `PxCombo`, `PxGroup`, `PxTip`, `ClipboardPanel`, and `SidebarPanel`.
  - 9-slice tactile keycaps (`keycap_idle`, `keycap_hover`, `keycap_pressed`) wired into `PxButton` (leaving taskbar buttons untouched), `PxCombo`, `PxScroll`, `AltTabAngel`, `ClipboardPicker`, and `SidebarHost`.
  - 9-slice recessed inputs (`input_frame.png`) wired into `PxField`, `PxTextArea`, `PxCombo`, `PxSpin`, `ClipboardPanel`, and `ClipboardPicker`.
  - 9-slice fader slider (`slider_track`, `slider_thumb`, `slider_thumb_hover`) for `PxSlider`.
  - 16-bit animated toggle (`toggle_track`, `toggle_knob`, `toggle_knob_on`) for `PxToggle`.
  - 9-slice recessed progress trough (`progress_frame.png`) + beveled LED cells for `PxProgress`, `SysmonWidget`, and `DisksWidget`.
  - 16-bit checkboxes (`check_box`, `check_box_hover`) for `PxCheck`.
  - Bespoke 16-bit desktop sprites: 2-frame spinning cassette (`cassette_idle` / `cassette_spin` in `MusicPlayer`), `picture_idle` (`PictureWidget`), `hdd_drive` (`DisksWidget`), `note_pin` (`NoteWidget`), `notif_bell` (`CalendarPanel`), and `clipboard_empty` (`ClipboardPanel`).
  - Redrawn `32×32` 16-bit weather icon set (`shell/assets/weather/*.png`) with integer `Theme.u` scaling in `PxWeather` and `ClockWidget`.
- **Optional systemd user units** (`session/systemd/mephistoos-adapter.service`, `session/systemd/mephistoos-shell.service`) with automatic crash restart.
- **Qt6 CI QML syntax verification** (`qml-qt6` job in `.github/workflows/ci.yml`).
- **English README** (`README.en.md`) with language switcher in `README.md`.

### Changed
- **Lighter on the machine.** The shell takes about a third less memory (its allocator kept 120 MB of freed memory; the curtains' sheet is loaded only while they move). The Classic studio runs on one clock: to music 25 frames a second instead of 60 or more, with the same picture. The night filter comes from the screen's gamma table instead of a shader over every frame, so it stays on battery too and is no longer in screenshots; where there is no gamma control the shader is used as before. After `mephisto restart` the supervisor waits for the shell without looking through all processes every 2 seconds.
- **The Halo of Relic and Mephisto redrawn**, sculpted and lit like a 32-bit sprite (`art/halo`). Relic: a gilded reliquary with rubies and a sun whose gold catches a glint; it keeps its frame for the volume and notifications too. Mephisto: wrought iron with lava running in a groove, bone wings, a demon whose eyes follow the pointer and whose throat burns to the music.
- Painted icons never stand larger than the place laid out for them: keys, search fields, menus and lists in Classic, Relic and Mephisto.
- **Classic, Relic and Mephisto are redrawn**, each in its own material, down to every icon, menu, panel, switch and widget. Classic is brass and lacquer, Relic enamel and gold, Mephisto iron, stone and lava: painted plates and painted icons (`art/chrome`, `art/icons`). The taskbar, its icons, the Start buttons and the battery's own gauges (cells, stars, thorny hearts) stay as they were. Mosaic stays as it was.
- **Serpantinum is about a serpent now**: scales in its glass, a serpent that creeps from desk to desk on the bar, serpents round the gauges (battery, CPU, GPU, memory) and along the volume, its ring on the Start button, windows with round corners, its own emerald palette (the wallpaper's colours and the presets are still in its settings, and now colour the shell's shared windows too). The bar is taller; the system monitor draws real graphs.
- The battery's panel: the gauge, the number and the switches stand on one grid in every theme.
- The desktop widgets of Serpantinum keep off the screen's edges, their name tab no longer climbs on the bar; a sleeping second graphics card says so instead of «—».
- Classic's studio: a painting in a frame with light behind it instead of the neon heart (`art/classic-studio/painting.py`).
- **Win+Tab is the compositor's own overview** (the desk in the middle, the next ones above and below) in the theme's colours; Mission Control stays on F9.
- The lock screen can follow the theme: «Как тема» (Settings → Lock), the default for new installs.
- The theme cards in the settings and in the quick picker show small desks drawn with the real parts of each theme.
- **The Classic live scene is drawn anew** («32-bit Студия», Settings → Wallpaper or the picker's «Сцены»): one room at a window on a big city, its light put together from the sun, the sky, the lamp, the screens, the neon and the curtains, so each of them changes everything around it. The hour and the weather are the real ones (rain, snow, fog, storms), the town lights up at dusk. Every thing in it answers, with an edge and a label that says what a click does: the lamp (three levels), the big monitor (desk, music, focus: tabs on top), the little one (system, network, sound), the clock, the boombox (the wheel is the volume), the cassettes (next track), the notebook, the coffee (keeps the computer awake), the neon, the photos (wallpapers), the keyboard (search), ON AIR (the microphone), the curtains and the cat. Titles on the screens are in Cyrillic too.
- **The studio, second pass**: clouds are drawn clouds (heaps with lit crowns, a whole deck on a grey day) instead of noise, a fog is an even haze the city shows through; the city no longer moves after the pointer; the curtains are let go of their tie-backs and run along the rod with even pleats, behind what stands on the desk and the sill; the lamp is a desk lamp on arms that lights the notebook.
- **The studio, third pass**: a new cat, ginger and striped: it breathes in its sleep, twitches an ear, sits up drowsy when stroked, blinks and swings its tail. The curtains are drawn between their frames and between the pixels, the hem swinging after the rod; drawing them no longer repaints the whole shell in a new palette (that was the stutter). The mouse's cord goes behind the monitor.
- sysmon: the clock speed stands beside «CPU», where a high load's graph can't cover it.
- `mephisto restart` and the session's supervisor can no longer start two shells at the same moment.
- A picture put up in another theme no longer switches the Classic scene off, and the scene no longer forgets the pictures picked before it.
- Settings pages come up in pieces: the first screenful at once, the rest a card per frame; buttons, boxes, icons and drop-down lists make only the parts their look needs. Switching pages takes about a third less work, the longest freeze went from 0.4 to 0.15 s, and the shell holds about 110 MB less after a tour of the settings.
- Settings, Mosaic: a switch stands at its row's right edge, headings and fold rows match the theme, no buttons or logos hang out of their cards (the logo cards in every theme). The key sheet and Settings → Keyboard name every action and section in words, with arrows for the arrow keys. «Saved · /path…», process and uptime words are in Russian.
- Theme studio lists the Mephisto skin; the format ring has a solid plate in Mosaic; the lock's battery sign is visible in the light mode; the screensaver says MephistoOS.
- The task manager's window rule (Settings → Care: size, place, floating) is now really written to Umbriel's config.
- Mosaic: the tray's panel shows the folded widgets as equal named tiles; the battery and the equalizer have new panels; the overview stands on the wallpaper with packed window cards and a normal search; the speed test has a smooth gauge; icons of one size on the bar, in the session menu and in the modes window.
- Smoother windows: the settings, the wallpaper picker and the key sheet stay ready for a while after closing, so they reopen without the hitch, and the picker and the settings close without one. The settings open with a shorter pause: their search index is built when a search starts.
- App Sleep (`windows.sleepUnseen`, Settings → Windows → Background activity) works on Umbriel and is off until turned on.
- New installs: `Mod+E` opens the default file manager and `Mod+X` the default browser.

### Removed
- The live scenes of the Mephisto, Relic and Serpantinum themes: these themes have pictures and live wallpapers only.

### Fixed
- The setup wizard opened a second time checked the apps, browsers and GitHub forever, and its tips never came after «Начать работу».
- The wizard named keys that do nothing (the browser is Mod+X, the list of shortcuts Mod+/); its right-hand cards were cut by the scrollbar; its titles could not be read in light Mosaic.
- Looking over the apps takes a third of a second instead of ten.
- In the wallpaper picker, a click on a picture after searching left the keyboard in the search field: the arrows, Enter and Del did nothing to the picture.
- Settings search: a result hidden under «Ещё…» opens it, scrolls to the setting and lights it up; it used to stop at the top of the page.
- The desks overview: its layout key offered a layout that does not exist and always said Scrolling; window previews in Mosaic are sharp.
- A right click on an app in the tray's panel opens its menu beside the icon; the panel used to close and take the menu with it.
- The pointed-at entry of a menu is readable in the smooth themes (it was dark on dark).
- The gothic lock takes typing at once: on a real lock the password field had no focus until a click.
- `mephisto restart` could start a second copy of the shell next to the one the session had just brought back.
- The launcher showed an empty grey tag next to every app.
- Notes keep the last typed text when the drawer closes, take the keyboard at once, and adding a to-do works.
- Notes and the QR window no longer draw a stray white square; popups of the bar no longer stay invisible and catch clicks.
- Pinned live screen crops show up. The wallpaper slideshow works without favourites.
- «Блокировка» in the wallpaper picker sets the lock screen's own wallpaper (also in Settings → Lock).
- The administrator password window clears the field after a wrong password.
- Modes, AI hub, Projects, Theme studio and the theme picker reopen faster.
- Classic Room's desk number, scene weather and timer, the scratchpad and Do not disturb commands in search.
- The login screen theme finds its fonts wherever they are installed.
- The system monitor widget: the clock speed no longer runs into the load and is the fastest core's, not the first one's; the CPU and GPU plots show the shape of a light load instead of a flat line, and start without a false zero.
- A JPEG downloaded in the picker's «Найти» left an empty desktop where `qt6-imageformats` was not installed: it was re-saved as WebP. It now stays a JPEG, and the installer brings the package.
- Settings → Updates: the update no longer stops at the installer's `sudo` or at the missing `niri`; the config is checked with `umbriel config validate`, and so is a restore. An install of v1.0.0 still has the old updater: run `git -C ~/MephistoOS pull` once.
- Screen rotation, window widths from the menus, bug reports, telemetry, the SDDM main screen and the log archive use Umbriel instead of niri.
- The adapter no longer stops updating the shell when the window list grows past 64 KiB, and a change made while a slow client is served is sent too.
- Screen time counts quiet hours and sub-second switches, and skips suspend.
- Blur noise and saturation are saved to `[appearance.blur]` instead of the `[[layer_rule]]` after it.
- One window-rule editor in Settings, writing the keys Umbriel documents (`default_floating`, `default_workspace`, `default_fullscreen`); rules of the removed second editor are moved over.
- Signing out stops the adapter and the shell. The last five `shell.log` / `adapter.log` files are kept, and the pause between crash restarts grows up to 30 s.
- Running the tests or a nested session no longer restarts the live shell: the supervisor only looks at programs of its own session.
- An unconfirmed monitor change is rolled back even when the config came from an old archive: its backup is no longer pruned at once.
- Updates of built-in plugins reach existing installs: untouched old copies in `~/.config/mephistoos/plugins` move to `~/.local/state/mephistoos/bundled-plugin-copies`.
- `Skin.skinName` now exposes `"mephisto"` (with `Skin.mephisto`) while keeping `settingsSkin: "classic"` for pixel controls; aligned 4-theme documentation (`classic`, `relic`, `mephisto`, `serp`).
- `install.sh --uninstall` now removes `mephistoos-portals.conf` (in addition to legacy `umbriel-portals.conf`) and reports all removed paths in `--dry-run`.
- Eliminated `relicInset` binding loop on `PxMenuList` frame.
- Improved contrast of checked toggle tiles in `SidebarPanel`.

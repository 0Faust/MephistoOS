# Leaving AngelOS Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fix four everyday faults, cut the angel/demon story out of the shell, rename what is left to MephistoOS and retire the old AngelOS folders.

**Architecture:** Fixes first, then one story part per commit, each guarded by a growing list of forbidden names in one test. `Theme.hell` is a constant `false`, so every branch on it collapses to its "else" side with no change of look. The rename runs last, on the smaller code base.

**Tech Stack:** Quickshell/QML (Qt 6), Python 3 (unittest, gi), bash, Umbriel 1.1.0 through the adapter.

**Spec:** `docs/superpowers/specs/2027-01-02-leave-angelos-design.md`

## Global Constraints

- The five themes `classic`, `relic`, `mephisto`, `serp`, `mosaic` look as before, light and dark.
- Only the adapter talks to Umbriel. Every new text goes through `I18n.t(ru, en)`. New windows carry `RightClickGuard`.
- Never run engine `run-*` commands in the owner's session. Never touch `~/.config/niri`.
- `~/.config/angelos` is only read until Task 13.
- `LICENSE`, `CREDITS.md`, `THIRD-PARTY.md` and past `CHANGELOG.md` entries keep the old name.
- One commit per task (`SKIP_MEPHISTO_PRECOMMIT=1`, `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`). No push without a request.

## Gate (run at the end of every task)

1. `bash shell/scripts/qml-check.sh`: 0 errors.
2. `bash shell/scripts/static-checks.sh shell`: clean.
3. `python3 shell/tests/qml-singleton-cycles.py shell`: 0.
4. `python3 -m unittest discover -s shell/tests -p 'test_*.py'`: all pass (files may run in parallel, 3 at a time).
5. Nested session, two at most at once: the five themes, dark and light; bar, Start, launcher, settings, notification, lock. Shots match the ones taken before Task 1; the log has no new WARN/ERROR.

After Tasks 4, 10 and 12: back up the owner's settings, install, restart the shell, compare the settings file with the backup.

## Review Focus

1. A `settings.json` or `save.json` full of story keys: the shell starts, every other value is kept (Task 5, and again in Task 10).
2. A saved choice that no longer exists (sidebar look `phone`, a hell cursor, a story lock look, soundPack event): the usual default shows, no empty screen (Tasks 6, 7, 10).
3. An app that asked to keep the screen on and then crashed: the request is dropped (Task 2).
4. An old third-party plugin calling `qs -c angelos` or declaring `achievements`: it loads and its command works (Tasks 7, 11).
5. Story files changed by hand under `~/.config` (GTK, fish): kept and reported, never deleted (Task 12).

---

### Task 1: Power actions in search

**Files:** Modify `shell/services/StartItems.qml`, `shell/services/Search.qml`; Test `shell/tests/test_repo_invariants.py`

**Interfaces:** Produces `StartItems.buttons.poweroff` (`run: () => Shell.sessionAction("poweroff")`) and an optional `words: string` on a search action, scored like its title.

- [ ] Failing test `test_power_actions_have_words`: `poweroff` exists in `StartItems.qml` and goes through `sessionAction("poweroff")`; in `Search.qml` the words for it contain `откл`, `выключить`, `shutdown`; for reboot `перезагр`, `рестарт`, `restart`; sleep `сон`, `усыпить`, `suspend`; logout `выйти`, `log out`; lock `заблок`, `lock`.
- [ ] Run it: FAIL.
- [ ] Add the button and the words; include `words` in the action's score, below an equal match in the title.
- [ ] Nested session: «откл», «выключить», «shutdown», «перезагр», «сон» each list the action first, in the launcher and in the Serp launcher; Enter on power off opens the confirmation only.
- [ ] Gate, commit `fix: find power off, restart and sleep by what people type`.

### Task 2: Apps can keep the screen on

**Files:** Create `shell/scripts/screensaver-inhibit.py`; Modify `shell/services/Awake.qml`, `shell/config/SettingsSchema.qml` (`idle.awakeApps: true`), `shell/modules/settings/catalog/Lock.qml`; Test `shell/tests/test_screensaver_inhibit.py`

**Interfaces:** The script owns `org.freedesktop.ScreenSaver` at `/org/freedesktop/ScreenSaver` and `/ScreenSaver`: `Inhibit(s app, s reason) -> u cookie`, `UnInhibit(u cookie)`, `GetActive() -> b`. It prints one JSON line per change: `{"apps": [{"app": str, "reason": str}]}`. `Awake` gains `readonly property bool byApps` and the reason `"app"`.

- [ ] Reproduce first: in the owner's session hold a request through the portal and through `gdbus`, and watch `mephisto` report `awake` as off. If windowed Firefox video already keeps the screen on by itself, note it and keep the service for the apps that fail.
- [ ] Failing tests on a private bus (`dbus-run-session`): `test_inhibit_and_release` (one app listed, then none), `test_client_gone_releases` (client killed: list empty within 2 s), `test_wrong_cookie_ignored`, `test_foreign_cookie_refused` (another client cannot release it), `test_name_taken_exits_quietly` (exit code 0, the other owner keeps the name).
- [ ] Run: FAIL. Write the script with `gi`, following senders with `bus_watch_name`.
- [ ] `Awake` runs it while `Config.idle.awakeApps`; `active` also counts `byApps`. Switch in Settings → Lock: «Программы могут не гасить экран» / "Apps may keep the screen on".
- [ ] Gate, commit `fix: let apps keep the screen on`.

### Task 3: The real version

**Files:** Modify `shell/data/release.json`, `shell/widgets/ReleaseMark.qml`, `shell/modules/settings/catalog/Updates.qml`, `shell/scripts/telemetry.py`; Test `shell/tests/test_repo_invariants.py`

**Interfaces:** `release.json` becomes `{"version": "1.1.0", "date": "2027-01-02"}`; `Updates.release.version`.

- [ ] Failing test `test_release_matches_changelog`: version and date equal the first `## [x.y.z] - date` heading of `CHANGELOG.md`.
- [ ] Replace `number`/`codename` readers; the wallpaper packs' own `release.json` (`Wallpapers.qml:623`) keeps its format. "About" and the wallpaper mark read «MephistoOS 1.1.0».
- [ ] Gate, commit `fix: show the version that is installed`.

### Task 4: Two log errors

**Files:** Modify `shell/modules/serp/SerpBar.qml:824` and the file found in step 1

- [ ] Use superpowers:systematic-debugging. Find the source of "Model size of -3": nested session with the owner's settings seed and `QT_MESSAGE_PATTERN` with `%{backtrace}`, halving the loaded windows if the trace is not enough. Fix the count's cause, no `Math.max` over a wrong number.
- [ ] `SerpBar.qml:824`: the tray delegate centres without reading a null parent.
- [ ] Nested start plus adding and removing a tray icon: neither message appears.
- [ ] Gate, commit `fix: quiet two real errors at start`. Install for the owner.

### Task 5: The guard test, the save archive, novel and diary

**Files:** Create `shell/tests/test_no_legacy.py`, `shell/scripts/story-archive.py`; Delete `shell/services/{Novel,Diary}.qml`, `shell/modules/{novel,diary}/`, `shell/novel/`, `shell/story/diary.json`; Modify `LazyWindows.qml`, `Ipc.qml`, `HaloWindow.qml`, `Shell.qml`, `SettingsSchema.qml`, `SaveSchema.qml`, `catalog/Y2k.qml`, `plugin-studio.py`

**Interfaces:** `test_no_legacy.py` holds `GONE_NAMES: set[str]` (QML/JS identifiers) and `GONE_PATHS: set[str]`; Tasks 6 to 10 add to both. `story-archive.py make DEST` writes `mephistoos-story-2027-01-02.tar.gz`, mode 0600, prints its path and verifies it by reading every member back; missing files are skipped.

- [ ] Failing tests: `test_gone_names_unused` (whole-word search in `shell/**/*.{qml,js,py}`), `test_gone_paths_absent`, `test_archive_roundtrip`, `test_old_settings_load` (a fixture with `novel`, `game`, `phone`, `y2k` story keys: a nested start keeps every other value).
- [ ] Run the archive on the owner's files into `~/Documents`, check it opens.
- [ ] Remove the part; callers lose the call, not their own work.
- [ ] Gate, commit `refactor: remove the novel and the diary`.

### Task 6: Flip phone

**Files:** Delete `shell/modules/sidebar/Phone*.qml`, `Phone3D.js`, `shell/services/{PhoneLine.qml,PhoneLore.js,PhoneScripts.js}`, `shell/scripts/phone-sounds.py`; Modify `SidebarHost.qml`, `SettingsSchema.qml` (`sidebar.look`, `phone`), `catalog/Bar.qml`, `Timers.qml`, `SaveSchema.qml`
**Keep:** `phonelink/`, `PhoneLink.qml`, `scripts/phone.py`.

- [ ] Extend the guard (`PhoneLine`, `PhoneScreen`, `PhoneLore`, `PhoneScripts`): FAIL.
- [ ] Remove. Saved `look: "phone"` shows the panel; a finished timer still notifies and sounds.
- [ ] Nested: sidebar on with the old `phone` value, all sections open; the phone link window opens.
- [ ] Gate, commit `refactor: remove the flip phone`.

### Task 7: Achievements and rewards

**Files:** Delete `shell/services/{Achievements,Heaven,HeavenStars,Chests}.qml`, `shell/modules/chest/`, `y2k/AchievementToast.qml`, `shell/story/{achievements,items}.json`, `scripts/chest-art.py`; Modify every caller of `Achievements.note(...)` (about 45 services), `HaloWindow.qml`, `DeskMenu.qml`, `Cursors.qml`, `Serp.qml`, `LockStream.qml`, `HeavenLock.qml`, `docs/PLUGINS.md`, two plugin manifests

- [ ] Extend the guard: FAIL.
- [ ] `Heaven.has(x)` collapses to `true`: harp, wings and the other looks are open. Calls to `note` are deleted whole. Lock looks lose stars, prayers and the daily reward, and keep their picture.
- [ ] Test `test_plugin_with_achievements_loads`: the manifest validator accepts the field and ignores it.
- [ ] Gate, commit `refactor: remove achievements, every look is open`.

### Task 8: Cobwebs

**Files:** Delete `shell/modules/cobweb/`, `shell/services/Cobweb{.qml,Web.js,Layout.js}`, `widgets/{CobwebBadge,PixelSpider}.qml`; Modify `LazyWindows.qml`, `Ipc.qml`, `Tasks.qml`, `RadialMenu.qml`, `DeskMenu.qml`, `catalog/{Windows,Sfx}.qml`, `SettingsSchema.qml`, `y2k-sounds.py`, `shake-watch.py` (delete it if nothing else starts it)

- [ ] Extend the guard (`Cobweb`, `CobwebBadge`, `PixelSpider`): FAIL. Remove.
- [ ] Gate, commit `refactor: remove cobwebs`.

### Task 9: Story mini-games

**Files:** Delete `shell/modules/{reaper,happiness}/`, `shell/services/{Reaper,Happiness}.qml`; Modify `LazyWindows.qml`, `Ipc.qml`, `HaloButtons.qml`, `Background.qml`, `SceneSound.qml`
**Keep:** the app catalogue's `reaper` entry (the REAPER audio editor), `osu-mini`, Typer, `Waiting.qml`.

- [ ] Extend the guard with the file paths and the QML names `ReaperWindow`, `Happiness`: FAIL. Remove.
- [ ] Gate, commit `refactor: remove the story mini-games`.

### Task 10: Angel, demon, hell

**Files:** Delete `shell/services/{Angel,StreamAngel,Story,HellAmbient,HellFx,HellToys,CircleFx,Cracks}.qml`, `Angel*Lines.js`, `config/HellLook.qml`, `shell/story/`, `y2k/{Angel,Demon}Sprite*.js`, `y2k/sprites/`, `y2k/{CircleTransition,ScreenCracks,ScreenQuake,HeavenRays}.qml`, `bar/StartHell.qml`, `background/circles/`, `HellwheelWidget.qml`, `dresses/HellDress.qml`, `p5/dolls/`, `SetupPrequel*` and their sounds and pictures, `widgets/{Hell*,Cerberus*,AngelLogo,BreakageArt}`, `shaders/{hell_*,breakage,angel_skin}*`, `scripts/{hell-sounds,hell-wallpaper}.py`; Modify the files listed by `git grep -lE "Theme\.hell|\b(Angel|Story|HellLook|CircleFx|Cracks)\b" -- shell`
**Keep:** `SaveSchema.qml` and `save.json` with only the fields something outside the story reads (the «Забег» runner's; check each reader by `git grep`), `scripts/recovery.py` for them, `CircleHost`, `CircleSearch`, `modules/circle`, the Jacquard font and `assets/mephisto` wherever a theme refers to them, system sounds, both boot screens.

**Interfaces:** Settings that live on move from `y2k` to `sfx` (`sounds`, `soundVolume`, `soundOff`, `soundTweaks`, `soundPack`, `clickButtons`, `clickRelease`, `quiet*`, `cuteSounds`), `boot` (`screen`, `screens`) and `desktop` (`sparkles`, `sparkleScreens`). Migration runs once, after a copy `settings.json.before-story-removal`.

- [ ] Extend the guard (`Angel`, `StreamAngel`, `Story`, `HellLook`, `HellFx`, `HellToys`, `HellAmbient`, `CircleFx`, `Cracks`, `hellBar`, `demon`), and add `test_y2k_values_move` (volume 0.3, pack `pc2k`, `boot` false arrive in the new places; a second start changes nothing): FAIL.
- [ ] Sub-commit 1: collapse `Theme.hell*` branches to "else". Shots of the five themes are identical.
- [ ] Sub-commit 2: remove the corner figure, its settings, commands, menu entries and the figure on lock and login screens. A saved look that is gone falls back to the theme's own. The cat keeps its plain sprite and lines.
- [ ] Sub-commit 3: the setup wizard starts at its first step; Settings in the P5 look works without a doll.
- [ ] Sub-commit 4: migrate the settings, delete files nothing refers to. Before deleting each picture, sound, font and shader search its name in `shell`, `art`, `setup` and `session`.
- [ ] `git grep` for «ангел», «демон», «цербер», «angel», «demon» in visible texts: only the Mephisto theme's own wording remains.
- [ ] Gate (also wizard, lock, login screen preview, boot screens), commit, install for the owner.

### Task 11: The name in the code

**Files:** Modify every file from `git grep -il angelos` outside the allowed list; Test `shell/tests/test_no_legacy.py`

**Interfaces:** `ALLOWED_OLD_NAME: set[str]` = `LICENSE`, `CREDITS.md`, `THIRD-PARTY.md`, `CHANGELOG.md`, `docs/superpowers/**`, `shell/data/old-names.json` and the test itself. `old-names.json` lists `{"old": path, "new": path, "marker": str}` for Task 12. `Plugins.command(argv)` turns `qs -c angelos ipc call A B` into the present shell's call.

- [ ] Failing tests: `test_old_name_only_where_allowed`; `test_plugin_command_translated` (the OpenCode line from its manifest, a command with quotes, a command without the old name unchanged).
- [ ] Rename by form, not blindly: `angelOS` → `MephistoOS`, `ANGELOS_` → `MEPHISTO_`, `angelos-`/`angelos_`/`angelos.` → `mephistoos…`. Rebuild every changed shader with its `.qsb`. Links to the original repository stay in the allowed files only.
- [ ] Drop `--import-angelos` and the seeding in `session/mephistoos-session.sh:79-110`, `shell/bin/mephisto`, and the installer.
- [ ] Gate (also GTK, Qt, terminal and Discord theming written into a test home), commit `refactor: the old name is gone`.

### Task 12: The name on disk

**Files:** Create `shell/scripts/rename-installed.py`; Modify `shell/scripts/doctor.py`, `install.sh`; Test `shell/tests/test_rename_installed.py`

**Interfaces:** `rename-installed.py plan|apply [--home DIR]` reads `old-names.json`, prints JSON `{"moved": [], "removed": [], "kept": []}`.

- [ ] Failing tests in a temporary home: `test_own_file_replaced`, `test_changed_file_kept_and_reported`, `test_gtk_import_line_follows`, `test_second_run_does_nothing`, `test_symlink_not_followed`.
- [ ] `plan` on the owner's home, read the list, back the files up, `apply`. Repair the owner's `opencode-companion` plugin after a copy, press «продолжить» and «новая сессия».
- [ ] GTK and Qt apps, fish and fastfetch open with the same look. Gate, commit, install for the owner.

### Task 13: The old folders

- [ ] The owner has logged in at least once after Task 12. Confirm nothing reads the folders: no open files there, no access times newer than the login, no names in the running shell's environment.
- [ ] Archive `~/.config/angelos`, `~/.local/share/angelos`, `~/.local/state/angelos` to `~/Documents/angelos-archive-2027-01.tar.zst`, mode 0600. Unpack into a new empty folder and compare SHA-256 of every file.
- [ ] Only on a full match delete those three and `~/.cache/angelos`. Restart the shell, check the settings.
- [ ] Update the rule about `~/.config/angelos` in `.agents/skills/mephistoos/SKILL.md`; commit.

### Task 14: A clean system

- [ ] CachyOS in a virtual machine or, if none can run here, a clean container plus a nested session; say which was used. Run the one-command installer from a local copy of the repository as a new user.
- [ ] Login screen, wizard, all five themes, lock, search, sound, update check, removal. Fix what breaks with a test first.
- [ ] `CHANGELOG.md` → `[Unreleased]` and both READMEs describe the result. Gate, commit. Report what was not checked.

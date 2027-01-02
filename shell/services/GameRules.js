.pragma library

// What services/GameWatch decides with, apart so that it can be tested alone (tests/test_game_rules.py).

// not games, whatever started them: a browser opened from a game carries the game's environment
const PROGRAMS = ["steam", "steamwebhelper", "lutris", "heroic", "heroicgameslauncher", "faugus-launcher", "bottles", "protonplus", "protonup-qt",
    "quickshell", "mephistoos", "firefox", "chromium", "chromium-browser", "google-chrome", "helium", "zen", "brave-browser", "brave", "vivaldi", "vivaldi-stable",
    "obsidian", "code", "codium", "antigravity", "discord", "vesktop", "telegram", "desktop", "telegramdesktop", "obs", "studio", "mpv", "vlc", "pixelorama",
    "blender", "gimp", "krita", "foot", "footclient", "kitty", "alacritty", "wezterm", "ghostty", "konsole", "nautilus", "dolphin", "thunar", "goverlay"];
// launchers and Wine's own windows (without their ".exe")
const WINDOWS_PROGRAMS = ["epicgameslauncher", "epicwebhelper", "galaxyclient", "battle.net", "upc", "uplaywebcore",
    "ubisoftconnect", "eadesktop", "ealauncher", "origin", "rockstargameslauncher", "launcher", "launcherpatcher",
    "steam", "explorer", "winecfg", "control", "regedit", "winefile", "notepad", "cmd", "wineconsole", "msiexec"];
// Wallpaper Engine has an appid as the games have
const STEAM_PROGRAMS = ["steam_app_431960"];
// under umu (Faugus, Heroic) a launcher and its games are all "steam_app_default": its title tells
const LAUNCHER_TITLES = /^(epic games launcher|gog galaxy|battle\.net|ubisoft connect|ea|ea app|rockstar games launcher)$/i;
const GAMES = ["gamescope", "cs2", "dota2", "hl2_linux", "tf_linux64", "portal2_linux", "left4dead2", "minecraft", "osu!", "osu", "terraria", "celeste",
    "hollow_knight", "deadcells", "hades", "hades2", "stardew", "factorio", "valheim", "retroarch", "rpcs3", "pcsx2", "pcsx2-qt", "dolphin-emu", "yuzu", "ryujinx", "cemu",
    "ppsspp", "citra", "melonds", "duckstation", "duckstation-qt", "xonotic", "supertuxkart", "0ad", "warthunder", "cyberpunk2077", "eldenring", "witcher3",
    "balatro", "slaythespire", "isaac", "binding-of-isaac", "rimworld", "projectzomboid", "dontstarve", "subnautica", "rust", "apex", "overwatch",
    "valorant", "league"];

// an app id's own names: itself, its last part ("org.xonotic.Xonotic"), its first ("Terraria.bin.x86_64")
function namesOf(appId) {
    const id = String(appId || "").toLowerCase();
    const parts = id.split(".");
    return { "id": id, "last": parts[parts.length - 1], "first": parts[0] };
}

function bare(id) {
    return id.slice(0, -4);
}

// choice: the user's own word ("game" | "not" | ""), origin: the launcher that started it
// ("" = none known), big: full-screen or maximized, title: the window's. The first rule that knows decides
function verdict(appId, o) {
    const n = namesOf(appId);
    const opts = o || {};
    if (!n.id)
        return false;
    if (opts.choice === "game" || opts.choice === "not")
        return opts.choice === "game";
    const exe = n.last === "exe";
    if (exe && WINDOWS_PROGRAMS.includes(bare(n.id)) || STEAM_PROGRAMS.includes(n.id) || !exe && (PROGRAMS.includes(n.id) || PROGRAMS.includes(n.last)))
        return false;
    if ((exe || n.id.startsWith("steam_app_")) && LAUNCHER_TITLES.test(String(opts.title || "").trim()))
        return false;
    if (/^steam_app_/.test(n.id) || GAMES.includes(n.id) || GAMES.includes(n.last) || GAMES.includes(n.first))
        return true;
    if (opts.origin)
        return true;
    return exe && !!opts.big;
}

// an incoming call rings over a game too
function isCall(hints, actionIds) {
    return /^call/.test(String((hints || {}).category || "")) || (actionIds || []).some(a => /^(answer|accept)/i.test(String(a)));
}

function missedCount(n, ru) {
    if (!ru)
        return n + (n === 1 ? " notification" : " notifications");
    const a = n % 10, b = n % 100;
    return n + (a === 1 && b !== 11 ? " уведомление" : a >= 2 && a <= 4 && (b < 12 || b > 14) ? " уведомления" : " уведомлений");
}
// "Telegram (2), Discord, +1": who wrote, three at most
function missedApps(apps) {
    const count = {};
    for (const a of apps)
        count[a] = (count[a] || 0) + 1;
    const names = Object.keys(count);
    const out = names.slice(0, 3).map(k => count[k] > 1 ? k + " (" + count[k] + ")" : k);
    return out.concat(names.length > 3 ? ["+" + (names.length - 3)] : []).join(", ");
}

// ---- the panel's two sliders: streams as {app, binary, pid, role} ----
const VOICE = /discord|vesktop|webcord|legcord|webrtc voiceengine|teamspeak|ts3client|mumble|telegram|skype|zoom|element|signal/i;
function voiceStreams(streams) {
    return streams.filter(s => VOICE.test(s.app) || VOICE.test(s.binary));
}
// the game's own: its processes, else a name alike, else what says it is a game (SDL) or plays through Wine
function gameStreams(streams, pids, appId) {
    const voice = voiceStreams(streams);
    const rest = streams.filter(s => !voice.includes(s));
    const own = rest.filter(s => pids.includes(s.pid));
    if (own.length)
        return own;
    const id = String(appId || "").toLowerCase();
    const named = rest.filter(s => id && [s.app, s.binary].some(x => String(x || "").toLowerCase() === id));
    return named.length ? named : rest.filter(s => s.role === "Game" || /^wine/i.test(s.binary) || namesOf(s.app).last === "exe");
}

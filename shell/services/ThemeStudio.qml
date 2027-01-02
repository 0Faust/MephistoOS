pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Theme & Rice Studio (Mod+Ctrl+D, `mephisto themestudio`): live appearance tuner
// and 1-click JSON rice preset saver/loader in ~/.config/mephistoos/themes/.
Singleton {
    id: root

    property bool open: false
    property var presets: []
    property string statusMsg: ""
    readonly property string themesDir: Config.home + "/.config/mephistoos/themes"

    function toggle() {
        if (open)
            close();
        else
            show();
    }
    function show() {
        if (Shell.locked || Shell.setupLocked)
            return;
        statusMsg = "";
        open = true;
        refresh();
    }
    function close() {
        open = false;
    }

    function refresh() {
        lister.running = false;
        lister.running = true;
    }

    function savePreset(name) {
        const clean = String(name || "").trim();
        if (!clean)
            return;
        const slug = clean.toLowerCase().replace(/[^a-z0-9а-яё_-]+/gi, "-").replace(/^-+|-+$/g, "") || ("rice-" + Date.now());
        const scr = Niri.focusedOutput || (Quickshell.screens.length ? Quickshell.screens[0].name : "");
        const ws = Niri.activeWorkspace(scr);
        const curWall = scr ? Wallpapers.raw(scr, ws ? ws.idx : 1) : "";
        const data = {
            "name": clean,
            "slug": slug,
            "skin": Config.settingsUi.skin || "classic",
            "flavor": Config.appearance.flavor || "wallpaper",
            "customAccent": Config.appearance.customAccent || "#c77dff",
            "mode": Config.appearance.mode || "dark",
            "opacity": Config.appearance.opacity,
            "blur": !!Config.appearance.blur,
            "shadows": !!Config.appearance.shadows,
            "px": Config.appearance.px || 2,
            "fontScale": Config.appearance.fontScale || 1,
            "wallpaper": curWall
        };
        const payload = JSON.stringify(data, null, 2);
        saver.command = ["python3", "-c", "import os,sys; d=sys.argv[1]; os.makedirs(d,exist_ok=True); open(os.path.join(d,sys.argv[2]+'.json'),'w').write(sys.argv[3]); print('saved')", themesDir, slug, payload];
        saver.running = false;
        saver.running = true;
    }

    function applyPreset(p) {
        if (!p)
            return;
        if (p.skin)
            Config.settingsUi.skin = ["classic", "relic", "mephisto", "serp", "mosaic"].includes(p.skin) ? p.skin : "classic";
        if (p.mode)
            Config.appearance.mode = p.mode;
        if (p.customAccent)
            Config.appearance.customAccent = p.customAccent;
        if (p.flavor)
            Config.appearance.flavor = p.flavor;
        if (typeof p.opacity === "number")
            Config.appearance.opacity = p.opacity;
        if (p.blur !== undefined)
            Config.appearance.blur = !!p.blur;
        if (p.shadows !== undefined)
            Config.appearance.shadows = !!p.shadows;
        if (typeof p.px === "number" && p.px >= 1 && p.px <= 4)
            Config.appearance.px = p.px;
        if (typeof p.fontScale === "number" && p.fontScale >= 0.75 && p.fontScale <= 2)
            Config.appearance.fontScale = p.fontScale;
        if (p.wallpaper)
            Wallpapers.setEverywhere(p.wallpaper);
        statusMsg = I18n.t("Применён пресет: ", "Applied preset: ") + (p.name || p.slug);
        Sounds.play("toggle");
    }

    function deletePreset(slug) {
        if (!slug)
            return;
        saver.command = ["python3", "-c", "import os,sys; p=os.path.join(sys.argv[1],sys.argv[2]+'.json'); os.path.exists(p) and os.unlink(p); print('deleted')", themesDir, slug];
        saver.running = false;
        saver.running = true;
    }

    Process {
        id: lister
        command: ["python3", "-c", "import glob,json,os,sys; d=sys.argv[1]; out=[]\nfor f in sorted(glob.glob(os.path.join(d,'*.json'))):\n try:\n  j=json.load(open(f)); j.setdefault('slug',os.path.splitext(os.path.basename(f))[0]); out.append(j)\n except Exception: pass\nprint(json.dumps(out,ensure_ascii=False))", root.themesDir]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const arr = JSON.parse(text);
                    if (Array.isArray(arr))
                        root.presets = arr;
                } catch (e) {}
            }
        }
    }
    Process {
        id: saver
        stdout: StdioCollector {
            onStreamFinished: {
                const res = text.trim();
                root.statusMsg = res === "saved" ? I18n.t("Пресет сохранён", "Preset saved") : res === "deleted" ? I18n.t("Пресет удалён", "Preset deleted") : "";
                root.refresh();
            }
        }
    }
}

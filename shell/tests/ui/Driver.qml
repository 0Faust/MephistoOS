import QtQuick
import "../../modules/capture/ShotMarks.js" as ShotMarks
import "../../modules/capture/CropGeometry.js" as CropGeometry
import "../../services/CalcCore.js" as CalcCore
import "../../services/TimerCore.js" as TimerCore
import "../../widgets/MacIcons.js" as MacIcons
import "../../widgets/GemHeart.js" as GemHeart
import "../../plugins/mephistoos-typer/TyperDoc.js" as TyperDoc

// Offline QML/JS smoke-test driver (run via: QT_QPA_PLATFORM=offscreen qml6 tests/ui/Driver.qml).
// Exercises pure QML/JS core modules without needing a Wayland compositor or PanelWindow backend.
QtObject {
    id: driver

    Component.onCompleted: {
        let passed = 0;
        let failed = 0;

        function check(name, cond, detail) {
            if (cond) {
                passed++;
            } else {
                failed++;
                console.error("FAIL " + name + (detail ? ": " + detail : ""));
            }
        }

        // 1. ShotMarks: bounds, hit-testing, move, box, fitAspect
        const rectMark = { t: "rect", x: 10, y: 20, w: 100, h: 50, c: "#ff0000", lw: 4, fill: false };
        const b = ShotMarks.bounds(rectMark);
        check("ShotMarks.bounds(rect)", b.x === 10 && b.y === 20 && b.w === 100 && b.h === 50, JSON.stringify(b));
        check("ShotMarks.hit(inside)", ShotMarks.hit([rectMark], 50, 40, 4) === 0);
        check("ShotMarks.hit(outside)", ShotMarks.hit([rectMark], 500, 500, 4) === -1);
        const movedMark = ShotMarks.moved(rectMark, 15, -5);
        check("ShotMarks.moved(rect)", movedMark.x === 25 && movedMark.y === 15, JSON.stringify(movedMark));
        const sq = ShotMarks.box([10, 10], [50, 20], true);
        check("ShotMarks.box(square)", sq.w === sq.h && sq.w === 40, JSON.stringify(sq));
        const fit = ShotMarks.fitAspect(1920, 1080, 1);
        check("ShotMarks.fitAspect(1:1)", fit.w === 1080 && fit.h === 1080, JSON.stringify(fit));

        // 2. CropGeometry: normalized [0..1] selection clamping and aspect fit
        const sel = CropGeometry.select(-10, 5, 200, 300, 100, 100);
        check("CropGeometry.select(clamped)", sel.x === 0 && Math.abs(sel.y - 0.05) < 1e-6 && sel.w === 1 && Math.abs(sel.h - 0.95) < 1e-6, JSON.stringify(sel));
        const cfit = CropGeometry.fit(1920, 1080, 16 / 9);
        check("CropGeometry.fit(16:9)", cfit.w === 1920 && cfit.h === 1080, JSON.stringify(cfit));

        // 3. MacIcons: required Serpantinum & ShotEditor icons exist
        const requiredIcons = ["scissors", "app-window", "heart", "camera", "copy", "check", "clock", "bell"];
        const missingIcons = requiredIcons.filter(name => typeof MacIcons.icons[name] !== "string" || MacIcons.icons[name].length === 0);
        check("MacIcons.required", missingIcons.length === 0, "missing: " + missingIcons.join(", "));

        // 4. CalcCore: arithmetic & unit conversion
        const m = CalcCore.math("2 + 3 * 4");
        check("CalcCore.math(2+3*4)", !!m && m.value === 14, JSON.stringify(m));
        const c = CalcCore.convert("100 cm to m");
        check("CalcCore.convert(100 cm to m)", !!c && Math.abs(c.value - 1) < 1e-6, JSON.stringify(c));

        // 5. TimerCore: duration parsing, phrase parsing & clock formatting
        const dur = TimerCore.duration("2m 30s tea", false);
        check("TimerCore.duration(2m 30s tea)", Array.isArray(dur) && dur[0] === 150000 && dur[1] === "tea", JSON.stringify(dur));
        const parsed = TimerCore.parse("таймер 5m чай", false);
        check("TimerCore.parse(ru)", !!parsed && parsed.kind === "timer" && parsed.ms === 300000 && parsed.label === "чай", JSON.stringify(parsed));
        check("TimerCore.clock(90s)", TimerCore.clock(90000) === "1:30", TimerCore.clock(90000));

        // 6. TyperDoc: Markdown formatting, outline extraction, find & replace
        const wrapped = TyperDoc.wrapSelection("hello world", 6, 11, "**", "**", "bold");
        check("TyperDoc.wrapSelection", wrapped.text === "hello **world**" && wrapped.selStart === 8 && wrapped.selEnd === 13, JSON.stringify(wrapped));
        const prefixed = TyperDoc.prefixLine("line1\nline2", 8, "## ");
        check("TyperDoc.prefixLine", prefixed.text === "line1\n## line2", JSON.stringify(prefixed));
        const heads = TyperDoc.extractHeadings("# Title\ntext\n## Sub\n");
        check("TyperDoc.extractHeadings", heads.length === 2 && heads[0].level === 1 && heads[1].title === "Sub", JSON.stringify(heads));
        const hits = TyperDoc.findAll("Foo bar foo", "foo");
        check("TyperDoc.findAll", hits.length === 2 && hits[0] === 0 && hits[1] === 8, JSON.stringify(hits));
        const rep = TyperDoc.replaceAll("Foo bar foo", "foo", "baz");
        check("TyperDoc.replaceAll", rep.text === "baz bar baz" && rep.count === 2, JSON.stringify(rep));

        // 7. GemHeart: 15x14 16-bit faceted heart data and wallpaper-adaptive palettes
        check("GemHeart.rows", GemHeart.rows.length === 14 && GemHeart.rows.every(r => r.length === 15));
        const gemFull = GemHeart.fullPalette("#d64856");
        check("GemHeart.fullPalette", gemFull["m"] === "#d64856" && gemFull["W"] !== gemFull["m"] && gemFull["#"] !== gemFull["m"], JSON.stringify(gemFull));
        const gemCopper = GemHeart.fullPalette("#d9916e");
        check("GemHeart.adaptive", gemCopper["m"] === "#d9916e" && gemCopper["W"] !== gemFull["W"] && gemCopper["D"] !== gemFull["D"], JSON.stringify(gemCopper));
        check("GemHeart.emptyPalette", GemHeart.emptyPalette["m"] !== gemFull["m"] && GemHeart.emptyPalette["D"] !== gemFull["D"]);
        const gemChars = [...new Set(GemHeart.rows.join("").replace(/\./g, "").split(""))];
        const gemMissing = gemChars.filter(ch => !(ch in gemFull) || !(ch in GemHeart.emptyPalette));
        check("GemHeart.palette chars", gemMissing.length === 0, "missing: " + gemMissing.join(", "));

        console.log("UI_SMOKE_DONE passed=" + passed + " failed=" + failed);
        Qt.exit(failed === 0 ? 0 : 1);
    }
}

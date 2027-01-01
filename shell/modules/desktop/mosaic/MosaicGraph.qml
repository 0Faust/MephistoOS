import QtQuick
import qs.config

// The last minutes of a load as a smooth line over a fading fill, on a faint grid: the Classic
// widget's oscilloscope in the Mosaic look. Painted only when a reading comes (every 5 s).
Canvas {
    id: root

    property var values: []
    property int slots: 30                  // readings across the whole width
    property color line: Theme.accent
    property color grid: Qt.alpha(Theme.text, 0.07)
    property real round: Theme.radius       // the lower corners of the card it fills

    onValuesChanged: requestPaint()
    onLineChanged: requestPaint()
    onGridChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d"), w = width, h = height, r = round;
        ctx.reset();
        if (w <= 0 || h <= 0)
            return;
        ctx.beginPath();
        ctx.moveTo(0, 0);
        ctx.lineTo(w, 0);
        ctx.lineTo(w, h - r);
        ctx.quadraticCurveTo(w, h, w - r, h);
        ctx.lineTo(r, h);
        ctx.quadraticCurveTo(0, h, 0, h - r);
        ctx.closePath();
        ctx.clip();
        ctx.strokeStyle = grid;
        ctx.lineWidth = 1;
        ctx.beginPath();
        for (let i = 1; i < 4; i++) {
            const y = Math.round(h * i / 4) + 0.5;
            ctx.moveTo(0, y);
            ctx.lineTo(w, y);
        }
        for (let i = 1; i < 6; i++) {
            const x = Math.round(w * i / 6) + 0.5;
            ctx.moveTo(x, 0);
            ctx.lineTo(x, h);
        }
        ctx.stroke();

        const v = (values || []).slice(-slots);
        if (!v.length)
            return;
        // the top is the busiest moment on show (a quarter at least), so a quiet load has a shape
        const peak = Math.max(0.25, ...v), step = w / (slots - 1), bottom = h - 2;
        const pts = v.map((p, i) => [w - (v.length - 1 - i) * step, bottom - Math.max(0, p) / peak * (h - 6)]);
        if (pts.length === 1)
            pts.unshift([w - step, pts[0][1]]);
        const trace = () => {
            ctx.moveTo(pts[0][0], pts[0][1]);
            for (let i = 1; i < pts.length; i++) {
                const mid = (pts[i - 1][0] + pts[i][0]) / 2;
                ctx.bezierCurveTo(mid, pts[i - 1][1], mid, pts[i][1], pts[i][0], pts[i][1]);
            }
        };
        const fade = ctx.createLinearGradient(0, 0, 0, h);
        fade.addColorStop(0, Qt.alpha(line, 0.42));
        fade.addColorStop(1, Qt.alpha(line, 0.04));
        ctx.beginPath();
        trace();
        ctx.lineTo(w, h);
        ctx.lineTo(pts[0][0], h);
        ctx.closePath();
        ctx.fillStyle = fade;
        ctx.fill();
        ctx.beginPath();
        trace();
        ctx.strokeStyle = line;
        ctx.lineWidth = 2;
        ctx.lineJoin = "round";
        ctx.stroke();
    }
}

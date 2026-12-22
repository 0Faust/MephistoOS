pragma Singleton

import QtQuick
import Quickshell
import qs.config
import qs.widgets

// Daily app screen-time tracker fed by adapter/mephisto_adapter.py
// (~/.local/state/mephistoos/screentime.json) with zero extra polling.
Singleton {
    id: root

    property int todayTotalSec: 0
    property string todaySummary: ""
    property string todayTopJson: "[]"

    function formatDuration(sec) {
        const s = Math.max(0, Math.floor(Number(sec) || 0));
        const h = Math.floor(s / 3600);
        const m = Math.floor((s % 3600) / 60);
        if (h > 0)
            return h + I18n.t("ч ", "h ") + m + I18n.t("м", "m");
        if (m > 0)
            return m + I18n.t("м", "m");
        return "< 1" + I18n.t("м", "m");
    }

    function refresh() {
        store.reload();
    }

    function _parse(raw) {
        let obj = null; try { obj = JSON.parse(raw); } catch (e) { return; }
        const days = obj && obj.days ? obj.days : {};
        const today = Qt.formatDate(new Date(), "yyyy-MM-dd");
        const apps = days[today] || {};
        const rows = [];
        let total = 0;
        for (const k in apps) {
            const sec = Number(apps[k]) || 0;
            if (sec <= 0)
                continue;
            total += sec;
            const shortName = String(k).split(".").pop().replace(/-desktop$/i, "");
            rows.push({
                "app": k,
                "name": shortName,
                "sec": sec,
                "label": formatDuration(sec)
            });
        }
        rows.sort((a, b) => b.sec - a.sec);
        const top = rows.slice(0, 5);
        todayTotalSec = total;
        todayTopJson = JSON.stringify(top);
        if (total <= 0) {
            todaySummary = "";
            return;
        }
        const topNames = top.slice(0, 2).map(r => r.name).join(", ");
        todaySummary = formatDuration(total) + (topNames ? " · " + topNames : "");
    }

    Timer {
        interval: 60000
        repeat: true
        running: Quickshell.env("MEPHISTO_TEST") !== "1"
        onTriggered: root.refresh()
    }

    AsyncFile {
        id: store
        path: Config.stateDir + "/screentime.json"
        printErrors: false
        onLoaded: root._parse(text())
    }
}

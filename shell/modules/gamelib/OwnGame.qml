import QtQuick
import qs.config
import qs.services

// «Add your own»: a program of this computer, or a command typed by hand
Item {
    id: root

    property string query: ""
    property bool lettersShown: false
    function press(what) {
        if (lettersShown)
            board.press(what);
        else if (what === "y")
            lettersShown = true;
        else if (what === "back" && query)
            query = "";
        else
            sheet.press(what);
    }
    readonly property var apps: {
        const q = Search.norm(query), vs = q ? Search.variants(q) : [];
        const games = a => Array.from(a.categories || []).includes("Game");
        return StartApps.apps.filter(a => a.command && a.command.length && (!q || vs.some(v => Search.textScore(Search.norm(a.name), v) >= 0.6)))
            .sort((a, b) => games(b) - games(a));
    }
    GameSheet {
        id: sheet
        anchors.fill: parent
        wide: 760
        title: root.query ? "⌕ " + root.query : I18n.t("Добавить свою игру", "Add a game of your own")
        note: I18n.t("Выбери программу или напечатай команду, которой запускается игра.", "Pick a program or type the command that starts the game.")
        rows: root.apps.map(a => ({
                    "text": a.name,
                    "icon": a.icon,
                    "run": () => GameLibrary.addOwn(a.id, a.name, Array.from(a.runInTerminal ? Shell.terminalArgv(a.command) : a.command), a.workingDirectory, a.icon)
                })).concat(root.query.trim() ? [
            {
                "text": root.query.trim(),
                "sub": I18n.t("добавить как команду", "add as a command"),
                "run": () => {
                    const c = root.query.trim();
                    GameLibrary.addOwn(c, c.split(/\s+/)[0].split("/").pop(), ["sh", "-c", c], "", "");
                }
            }
        ] : [])
        onClosed: GameLibrary.layer = ""
    }
    GameKeyboard {
        id: board
        visible: root.lettersShown
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 30
        onTyped: t => root.query += t
        onErased: root.query = root.query.slice(0, -1)
        onClosed: root.lettersShown = false
    }
}

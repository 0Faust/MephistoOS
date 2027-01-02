pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets
import qs.modules.gametune

// The game library (Mod+Shift+G): over everything on one screen, a running game too. The theme
// gives the scene; the keys, the gamepad, the search and what opens over the scene are the same in
// all. The scene is drawn 1920×1080 and scaled to the screen, its longer side just gets more room.
Scope {
    Linger {
        id: keep
        when: GameLibrary.shown
        ms: 20000
    }
    LazyLoader {
        active: keep.alive

        PanelWindow {
            id: win

            screen: Shell.screenByName(GameLibrary.screenName) || Shell.focusedScreen
            visible: GameLibrary.shown
            onVisibleChanged: if (visible) {
                keys.forceActiveFocus();
                showAnim.restart();
            }
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "mephistoos-games"
            WlrLayershell.layer: WlrLayer.Overlay
            // takes input: the whole screen is the library while it is open
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            RightClickGuard {}
            NumberAnimation {
                id: showAnim
                target: stage
                property: "opacity"
                from: 0
                to: 1
                duration: Motion.ms(180)
            }
            Binding {
                target: GameLibrary
                property: "zoom"
                value: stage.zoom
            }

            // ---- what is pressed, on the keyboard or the gamepad ----
            function press(what) {
                const over = GameLibrary.launching ? launch.item : layer.item;
                if (over) {
                    over.press(what);
                    return;
                }
                const g = GameLibrary.current;
                if (["left", "right", "up", "down"].includes(what)) {
                    if (scene.item)
                        GameLibrary.cursor = scene.item.step(what);
                } else if (what === "ok")
                    GameLibrary.play(g);
                else if (what === "x")
                    GameLibrary.tune(g);
                else if (what === "y")
                    GameLibrary.layer = "keys";
                else if (what === "menu" && g)
                    GameLibrary.layer = "menu";
                else if (what === "menu" || what === "own")
                    GameLibrary.layer = "own";
                else if (what === "back")
                    GameLibrary.query ? GameLibrary.query = "" : GameLibrary.close();
            }
            function type(text) {
                if (GameLibrary.launching || GameLibrary.layer === "menu" || GameLibrary.layer === "tune")
                    return;
                if (GameLibrary.layer === "own")
                    layer.item.query += text;
                else
                    GameLibrary.query = (GameLibrary.query + text).replace(/^\s+/, "");
            }
            function erase() {
                if (GameLibrary.layer === "own")
                    layer.item.query = layer.item.query.slice(0, -1);
                else
                    GameLibrary.query = GameLibrary.query.slice(0, -1);
            }
            Connections {
                target: GameLibrary
                function onPressed(what) {
                    win.press(what);
                }
                function onLayerChanged() {
                    keys.forceActiveFocus();
                }
            }
            Item {
                id: keys
                focus: true
                Keys.onPressed: e => {
                    e.accepted = true;
                    GameLibrary.byPad = false;
                    const word = {
                        [Qt.Key_Left]: "left",
                        [Qt.Key_Right]: "right",
                        [Qt.Key_Up]: "up",
                        [Qt.Key_Down]: "down",
                        [Qt.Key_Return]: "ok",
                        [Qt.Key_Enter]: "ok",
                        [Qt.Key_Escape]: "back",
                        [Qt.Key_Tab]: "x",
                        [Qt.Key_F2]: "menu",
                        [Qt.Key_Menu]: "menu"
                    }[e.key];
                    const last = GameLibrary.items.length - 1;
                    if (word) {
                        if (!e.isAutoRepeat || ["left", "right", "up", "down"].includes(word))
                            win.press(word);
                    } else if (e.key === Qt.Key_Backspace)
                        win.erase();
                    else if (!GameLibrary.layer && [Qt.Key_Home, Qt.Key_End].includes(e.key))
                        GameLibrary.cursor = e.key === Qt.Key_Home ? 0 : Math.max(0, last);
                    else if (!GameLibrary.layer && [Qt.Key_PageUp, Qt.Key_PageDown].includes(e.key))
                        GameLibrary.cursor = Math.max(0, Math.min(last, GameLibrary.cursor + (e.key === Qt.Key_PageUp ? -8 : 8)));
                    else if (e.text === "+" && !GameLibrary.layer && !GameLibrary.query)
                        win.press("own");
                    else if (e.text.length === 1 && e.text >= " " && e.text !== "\x7f" && !(e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)))
                        win.type(e.text);
                    else
                        e.accepted = false;
                }
            }

            Item {
                id: stage
                readonly property real zoom: Math.max(0.2, Math.min(win.width / 1920, win.height / 1080))
                width: win.width / zoom
                height: win.height / zoom
                scale: zoom
                transformOrigin: Item.TopLeft

                Rectangle {
                    anchors.fill: parent
                    color: Theme.desk
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.AllButtons
                    }
                }
                Loader {
                    id: scene
                    anchors.fill: parent
                    active: !GameLibrary.launching
                    sourceComponent: Theme.mosaic ? mosaic : Theme.serp ? serp : Theme.relic ? relic : Theme.mephisto ? mephisto : classic
                }
                Component {
                    id: mosaic
                    MosaicScene {}
                }
                Component {
                    id: serp
                    SerpScene {}
                }
                Component {
                    id: classic
                    ClassicScene {}
                }
                Component {
                    id: relic
                    RelicScene {}
                }
                Component {
                    id: mephisto
                    MephistoScene {}
                }

                GameText {
                    visible: Theme.smooth && !GameLibrary.launching
                    x: 64
                    y: 36
                    role: "head"
                    text: I18n.t("Игротека", "Games")
                }
                GameSearch {
                    visible: !GameLibrary.launching
                    anchors.right: parent.right
                    anchors.rightMargin: 64
                    y: 28
                    always: Theme.smooth
                }
                Loader {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: GameLibrary.layer === "keys" ? -240 : 0
                    active: !GameLibrary.loading && !GameLibrary.launching && GameLibrary.items.length === 0
                    sourceComponent: nothing
                }
                Component {
                    id: nothing
                    PxBox {
                        readonly property bool searching: GameLibrary.query !== ""
                        width: words.width + 80
                        height: words.height + 64
                        corner: 20
                        color: Theme.face
                        Column {
                            id: words
                            anchors.centerIn: parent
                            spacing: 22
                            GameText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                role: "head"
                                text: searching ? I18n.t("Такой игры нет", "No such game") : I18n.t("Игр пока нет", "No games yet")
                            }
                            GameText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                dim: true
                                text: searching ? I18n.t("Ищу «", "Looking for “") + GameLibrary.query + I18n.t("»", "”") : I18n.t("Установи игру в Steam или Heroic, она появится здесь сама.", "Install a game in Steam or Heroic and it shows up here by itself.")
                            }
                            Row {
                                visible: !searching
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 12
                                Repeater {
                                    model: [["Steam", "steam"], ["Heroic", "com.heroicgameslauncher.hgl"], ["Heroic", "heroic"]].map(x => [x[0], DesktopEntries.byId(x[1])]).filter(x => !!x[1])
                                    GameButton {
                                        required property var modelData
                                        text: modelData[0]
                                        onClicked: {
                                            GameLibrary.close();
                                            StartApps.launch(modelData[1]);
                                        }
                                    }
                                }
                                GameButton {
                                    go: true
                                    text: I18n.t("Добавить свою", "Add your own")
                                    onClicked: GameLibrary.layer = "own"
                                }
                            }
                        }
                    }
                }

                // ---- over the scene ----
                Loader {
                    id: layer
                    anchors.fill: parent
                    active: GameLibrary.layer !== "" && !GameLibrary.launching
                    sourceComponent: ({
                            "menu": menu,
                            "own": own,
                            "tune": tune,
                            "keys": letters
                        })[GameLibrary.layer] || null
                }
                Component {
                    id: menu
                    GameSheet {
                        title: GameLibrary.current ? GameLibrary.current.name : ""
                        rows: GameLibrary.menu
                        onClosed: GameLibrary.layer = ""
                    }
                }
                Component {
                    id: own
                    OwnGame {}
                }
                Component {
                    id: letters
                    Item {
                        function press(what) {
                            board.press(what);
                        }
                        GameKeyboard {
                            id: board
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 80
                            onTyped: t => win.type(t)
                            onErased: win.erase()
                            onClosed: GameLibrary.layer = ""
                        }
                    }
                }
                Component {
                    id: tune
                    TunePage {}
                }
                Loader {
                    id: launch
                    anchors.fill: parent
                    active: !!GameLibrary.launching
                    sourceComponent: GameLaunch {}
                }
            }
        }
    }
}

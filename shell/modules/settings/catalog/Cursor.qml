// The settings once in CursorPage.qml (converted 23.10.2026 into the catalog, modules/settings/kit);
// from now on this file is where these settings live.
pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services
import qs.widgets
import qs.modules.settings.kit

// Pixel cursor themes: download/build, preview, apply everywhere.
CatPage {
    id: page
    heading: I18n.t("Курсор", "Cursor")
    subtitle: I18n.t("У каждой темы свой набор, и он меняется вместе с ней. Один и тот же во всех программах и играх.", "Every theme has its own set, and it changes with the theme. The same in every app and game.")
    Component.onCompleted: Cursors.refresh()
    readonly property int size: Config.cursor.size || 24
    // one theme: preview strip, about, licence and the buttons
    component CursorCard: PxBox {
        id: card
        required property var modelData
        property int columns: 1
        property real gap: 0
        readonly property bool current: Cursors.theme === modelData.theme
        readonly property bool working: Cursors.busy && (Cursors.working === modelData.id || Cursors.working === modelData.theme)
        width: (parent.width - (columns - 1) * gap) / columns
        height: cardCol.implicitHeight + Theme.u * 8
        sunken: current
        color: current ? Theme.mix(Theme.toneFor("face", parent), Theme.accent, 0.3) : Theme.toneFor("face", parent)
        Column {
            id: cardCol
            x: Theme.u * 4
            y: Theme.u * 4
            width: parent.width - Theme.u * 8
            spacing: Theme.u * 2
            PxText {
                text: (card.current ? "• " : "") + card.modelData.name
                font.bold: true
            }
            // preview strip: arrow, hand, text, wait, grab, forbidden
            Rectangle {
                width: parent.width
                height: Theme.u * (card.modelData.skin ? 32 : 22)
                color: card.modelData.skin ? (card.modelData.tone === "dark" ? "#8d93a3" : "#3a3d4a") : Theme.mosaic ? Theme.sunken : Theme.dark ? "#1b1d24" : "#e9e3ec"
                radius: Theme.radius
                border.width: Math.max(1, Theme.u / 2)
                border.color: Theme.toneFor("lo", parent)
                Image {
                    anchors.centerIn: parent
                    visible: (!!card.modelData.installed || !!card.modelData.skin) && source !== ""
                    // in the grimoire (or a dress): an engraving the right way round, not a negative
                    layer.enabled: Theme.inkWindows.length > 0 && Theme.inkWindows.includes(Window.window)
                    layer.effect: GrimoirePhoto {}
                    source: card.modelData.preview ? "file://" + card.modelData.preview + "?" + Cursors.catalog.length + (card.modelData.accent || "") : ""
                    cache: false
                    smooth: !!card.modelData.skin && height !== 48
                    // ours pixel for pixel, as big as on the screen: seven cells of 48 (scripts/cursors.py preview)
                    height: card.modelData.skin ? Math.min(48, Math.floor((parent.width - Theme.u * 4) / 7)) : parent.height - Theme.u * 4
                    fillMode: Image.PreserveAspectFit
                }
                PxText {
                    anchors.centerIn: parent
                    visible: !card.modelData.installed && !card.modelData.skin
                    text: I18n.t("ещё не скачан", "not downloaded yet")
                    kind: "tiny"
                    dim: true
                }
            }
            PxText {
                width: parent.width
                text: I18n.english ? card.modelData.about || "" : Cursors.aboutRu[card.modelData.skin ? "skin-" + card.modelData.skin : card.modelData.id] || card.modelData.about || ""
                kind: "tiny"
                dim: true
                wrapMode: Text.Wrap
            }
            PxText {
                width: parent.width
                text: "© " + card.modelData.license
                kind: "tiny"
                dim: true
                wrapMode: Text.Wrap
            }
            Flow {
                width: parent.width
                spacing: Theme.u * 2
                PxButton {
                    compact: true
                    visible: !card.modelData.installed
                    enabled: !Cursors.busy
                    icon: card.modelData.skin ? "cursor" : "download"
                    text: card.modelData.skin ? (card.working ? I18n.t("собираю…", "building…") : I18n.t("Включить", "Use")) : card.working ? I18n.t("качаю…", "downloading…") : I18n.t("Скачать и включить", "Get and use")
                    accent: true
                    onClicked: {
                        Config.cursor.bySkin = false;
                        Config.cursor.bySkinSettled = true;
                        Config.cursor.theme = card.modelData.theme;
                        Cursors.install(card.modelData.id, true);
                    }
                }
                PxButton {
                    compact: true
                    visible: !!card.modelData.installed && !card.current
                    enabled: !Cursors.busy
                    text: card.working ? I18n.t("применяю…", "applying…") : I18n.t("Включить", "Use")
                    accent: true
                    onClicked: Cursors.apply(card.modelData.theme, page.size)
                }
                PxButton {
                    compact: true
                    visible: card.modelData.id === "angelos" && !!card.modelData.installed
                    enabled: !Cursors.busy
                    icon: "palette"
                    text: I18n.t("Под акцент", "Match accent")
                    onClicked: {
                        if (card.current)
                            Cursors.recolor();
                        else
                            Cursors.install("angelos", false);
                    }
                }
            }
        }
    }
    CatGroup {
        name: "skin-sets"
        wide: true
        title: I18n.t("Курсоры тем", "The themes' own cursors")
        icon: "cursor"
        CatToggle {
            label: I18n.t("Свой курсор у каждой темы", "Every theme brings its own")
            hint: I18n.t("сменится тема — сменится и курсор; у Серпантинум и Мозаики он в цвет обоев. Выбранный ниже вручную набор остаётся при любой теме.", "the cursor changes with the theme; in Serpantinum and Mosaic it also takes the wallpaper's colour. A set picked by hand below stays in any theme.")
            checked: Cursors.bySkin
            onToggled: c => Cursors.setBySkin(c)
        }
        CatChoice {
            label: I18n.t("Светлый или тёмный", "Light or dark")
            hint: I18n.t("«Как оформление»: при тёмном оформлении курсор тёмный, при светлом — светлый", "As the appearance: a dark cursor in the dark one, a light cursor in the light one")
            model: [
                {
                    "label": I18n.t("Как оформление", "As the appearance"),
                    "value": "auto"
                },
                {
                    "label": I18n.t("Тёмный", "Dark"),
                    "value": "dark"
                },
                {
                    "label": I18n.t("Светлый", "Light"),
                    "value": "light"
                }
            ]
            currentValue: Config.cursor.tone || "auto"
            onActivated: v => Config.cursor.tone = v
        }
        CatCustom {
            wide: true
            CatBox {
                Grid {
                    id: skinGrid
                    width: parent.width
                    columns: Math.max(1, Math.floor(width / (Theme.u * 185)))
                    spacing: Theme.u * 3
                    Repeater {
                        model: Cursors.skinSets
                        CursorCard {
                            columns: skinGrid.columns
                            gap: skinGrid.spacing
                        }
                    }
                }
            }
        }
    }
    CatGroup {
        name: "pixel-themes"
        title: I18n.t("Другие наборы", "Other sets")
        icon: "cursor"
        CatCustom {
            wide: true
            CatBox {
                Grid {
                    id: heavenGrid
                    width: parent.width
                    columns: Math.max(1, Math.floor(width / (Theme.u * 150)))
                    spacing: Theme.u * 3
                    Repeater {
                        model: Cursors.heavenly
                        CursorCard {
                            columns: heavenGrid.columns
                            gap: heavenGrid.spacing
                        }
                    }
                }
            }
        }
    }
    // the camera that follows the pointer
    CatGroup {
        name: "camera"
        title: I18n.t("Камера за курсором", "Camera follows the pointer")
        icon: "search"
        CatToggle {
            label: I18n.t("Камера за курсором", "Follow the pointer")
            hint: !CursorShake.ownCamera ? I18n.t("нужна поддержка камеры за курсором", "needs pointer-camera support") : I18n.t("Super + Ctrl + Shift + U — экран приближается к курсору и плавно едет за ним, смазываясь в движении; ещё раз — назад. Курсор, клики и окна работают как обычно.", "Super + Ctrl + Shift + U — the screen zooms in on the pointer and glides after it, smearing as it moves; again — back out. The pointer, clicks and windows work as usual.")
            enabled: CursorShake.ownCamera
            checked: Config.cursor.camera && CursorShake.ownCamera
            onToggled: c => Config.cursor.camera = c
        }
        CatSlider {
            present: Config.cursor.camera && CursorShake.ownCamera
            label: I18n.t("Приближение", "Zoom")
            hint: I18n.t("во сколько раз крупнее", "how many times closer")
            from: 1.25
            to: 3.5
            stepSize: 0.05
            decimals: 2
            value: Config.cursor.cameraZoom ?? 1.8
            suffix: "×"
            onMoved: v => Config.cursor.cameraZoom = v
        }
        CatSlider {
            present: Config.cursor.camera && CursorShake.ownCamera
            label: I18n.t("Плавность", "Smoothness")
            hint: I18n.t("как мягко камера догоняет курсор", "how softly the camera catches up")
            from: 30
            to: 300
            stepSize: 10
            value: Math.round((Config.cursor.cameraSmooth ?? 1) * 100)
            suffix: "%"
            onMoved: v => Config.cursor.cameraSmooth = v / 100
        }
        CatSlider {
            present: Config.cursor.camera && CursorShake.ownCamera
            label: I18n.t("Размытие в движении", "Motion blur")
            hint: I18n.t("смаз экрана на быстром проезде и при приближении; 0 — без него", "the screen smears on a fast pan and while zooming; 0 — none")
            from: 0
            to: 300
            stepSize: 10
            value: Math.round((Config.cursor.cameraBlur ?? 1) * 100)
            suffix: "%"
            onMoved: v => Config.cursor.cameraBlur = v / 100
        }
        CatCustom {
            wide: true
            present: Config.cursor.camera && CursorShake.ownCamera
            CatBox {
                PxButton {
                    compact: true
                    icon: "sparkle"
                    text: I18n.t("Приблизить / назад", "Zoom in / back")
                    onClicked: CursorShake.cameraToggle()
                }
            }
        }
    }
    CatGroup {
        name: "shake-find-pointer"
        title: I18n.t("Найти курсор встряхиванием", "Shake to find the pointer")
        advanced: true
        icon: "search"
        CatToggle {
            label: I18n.t("Увеличивать при встряхивании", "Grow when shaken")
            hint: CursorShake.status === "noperm" ? I18n.t("нет доступа к мыши: нужна группа input (как для Win → «Пуск»), затем перезайди", "no access to the mouse: the input group is needed (like Win → Start), then log in again") : CursorShake.status === "noevdev" ? I18n.t("не нашлось ни мыши, ни тачпада", "no mouse or touchpad found") : I18n.t("потряси мышкой — курсор ненадолго станет большим, как в macOS. В играх на весь экран не срабатывает.", "shake the mouse and the pointer grows for a moment, like on macOS. Not in fullscreen games.")
            checked: Config.cursor.shake
            onToggled: c => Config.cursor.shake = c
        }
        CatChoice {
            present: Config.cursor.shake
            label: I18n.t("Чувствительность", "Sensitivity")
            hint: ({
                    "low": I18n.t("только размашистая тряска", "only a big, wide shake"),
                    "normal": I18n.t("несколько быстрых взмахов", "a few quick strokes"),
                    "high": I18n.t("хватит лёгкого покачивания", "a light wiggle is enough")
                })[Config.cursor.shakeSensitivity || "normal"] || ""
            model: [
                {
                    "label": I18n.t("Низкая", "Low"),
                    "value": "low"
                },
                {
                    "label": I18n.t("Обычная", "Normal"),
                    "value": "normal"
                },
                {
                    "label": I18n.t("Высокая", "High"),
                    "value": "high"
                }
            ]
            currentValue: Config.cursor.shakeSensitivity || "normal"
            onActivated: v => Config.cursor.shakeSensitivity = v
        }
        CatSlider {
            present: Config.cursor.shake
            label: I18n.t("Во сколько раз", "How big")
            hint: I18n.t("во сколько раз вырастает курсор", "how many times the pointer grows")
            from: 2
            to: 8
            stepSize: 1
            value: Config.cursor.shakeScale || 4
            suffix: "×"
            onReleased: v => Config.cursor.shakeScale = v
        }
        CatCustom {
            wide: true
            CatBox {
                PxButton {
                    visible: Config.cursor.shake
                    compact: true
                    icon: "sparkle"
                    text: I18n.t("Показать", "Show me")
                    onClicked: CursorShake.demo()
                }
            }
        }
    }
    CatGroup {
        name: "size-compatibility"
        title: I18n.t("Размер и совместимость", "Size and compatibility")
        advanced: true
        icon: "gear"
        CatChoice {
            label: I18n.t("Размер курсора", "Cursor size")
            hint: I18n.t("пиксельные темы MephistoOS чётче всего в 24, 36 и 48", "MephistoOS pixel themes are crispest at 24, 36 and 48")
            model: [24, 32, 36, 48].map(v => ({
                        "label": String(v),
                        "value": v
                    }))
            currentValue: page.size
            onActivated: v => {
                Cursors.resize(v);
            }
        }
        CatToggle {
            label: I18n.t("Flatpak-приложения", "Flatpak apps")
            hint: I18n.t("разрешить им читать темы курсоров (flatpak override --user)", "let them read cursor themes (flatpak override --user)")
            checked: Config.cursor.flatpak
            onToggled: c => Config.cursor.flatpak = c
        }
        CatChoice {
            present: Cursors.other.length > 0
            label: I18n.t("Другие темы в системе", "Other themes on the system")
            hint: I18n.t("например, вернуть прежний курсор", "for example, to go back to the old one")
            combo: true
            model: Cursors.other.map(n => ({
                        "label": n,
                        "value": n
                    }))
            currentValue: Cursors.other.includes(Cursors.theme) ? Cursors.theme : ""
            placeholder: I18n.t("выбрать…", "choose…")
            onActivated: v => Cursors.apply(v, page.size)
        }
        // where the theme is really set right now
        CatCustom {
            wide: true
            CatBox {
                // where the theme is really set right now
                Flow {
                    width: parent.width
                    spacing: Theme.u * 3
                    Repeater {
                        model: [
                            {
                                "k": "Umbriel",
                                "v": Cursors.status.niri ? Cursors.status.niri[0] : null
                            },
                            {
                                "k": "GTK 3",
                                "v": Cursors.status["gtk-3.0"]
                            },
                            {
                                "k": "GTK 4",
                                "v": Cursors.status["gtk-4.0"]
                            },
                            {
                                "k": "X11 / Steam",
                                "v": Cursors.status.x11
                            },
                            {
                                "k": "GNOME",
                                "v": Cursors.status.gsettings
                            }
                        ].filter(x => x.v !== undefined)
                        PxText {
                            required property var modelData
                            readonly property bool same: !!Cursors.theme && modelData.v === Cursors.theme
                            text: (same ? "✓ " : "✕ ") + modelData.k + ": " + (modelData.v || "—")
                            kind: "tiny"
                            color: same ? Theme.toneFor("ok", parent) : Theme.toneFor("textDim", parent)
                        }
                    }
                }
            }
        }
        CatNote {
            present: Cursors.log !== ""
            text: Cursors.log
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets

// Compact Quick Settings popup from the taskbar: volume, brightness, power profile,
// Do Not Disturb, and instant Umbriel 1.1 GPU effects (Night Light, Cinema, Border Glow, Blur).
BarPopup {
    id: root

    title: I18n.exe(I18n.t("быстро", "quick"))
    icon: "sparkle"
    contentWidth: Theme.u * 176
    contentHeight: col.implicitHeight

    Column {
        id: col
        width: parent.width
        spacing: Theme.u * 5

        // ---- Volume ----
        Column {
            width: parent.width
            spacing: Theme.u * 2
            PxText {
                kind: "tiny"
                dim: true
                text: I18n.t("Громкость", "Volume")
            }
            Row {
                width: parent.width
                height: Theme.u * 12
                spacing: Theme.u * 3
                PxButton {
                    compact: true
                    anchors.verticalCenter: parent.verticalCenter
                    icon: Audio.muted ? "speakerMute" : "speaker"
                    onClicked: Audio.toggleMute()
                }
                PxSlider {
                    width: parent.width - Theme.u * 18
                    anchors.verticalCenter: parent.verticalCenter
                    from: 0
                    to: 1.5
                    value: Audio.volume
                    valueScale: 100
                    suffix: "%"
                    onMoved: v => Audio.setVolume(v)
                }
            }
        }

        // ---- Brightness (laptops / DDC) ----
        Column {
            visible: Backlight.available
            width: parent.width
            spacing: Theme.u * 2
            PxText {
                kind: "tiny"
                dim: true
                text: I18n.t("Яркость экрана", "Brightness")
            }
            Row {
                width: parent.width
                height: Theme.u * 12
                spacing: Theme.u * 3
                PxIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "sun"
                }
                PxSlider {
                    width: parent.width - Theme.u * 14
                    anchors.verticalCenter: parent.verticalCenter
                    from: 0.05
                    to: 1.0
                    value: Backlight.level
                    valueScale: 100
                    suffix: "%"
                    onMoved: v => Backlight.set(v)
                }
            }
        }

        // ---- Power Profile & DND ----
        Column {
            width: parent.width
            spacing: Theme.u * 2
            PxText {
                kind: "tiny"
                dim: true
                text: I18n.t("Питание и уведомления", "Power & Notifications")
            }
            Flow {
                width: parent.width
                spacing: Theme.u * 2
                PxButton {
                    visible: Power.profilesAvailable
                    compact: true
                    checked: Power.profile === "power-saver"
                    text: I18n.t("Эко", "Eco")
                    onClicked: Power.setProfile("power-saver")
                }
                PxButton {
                    visible: Power.profilesAvailable
                    compact: true
                    checked: Power.profile === "balanced"
                    text: I18n.t("Баланс", "Balanced")
                    onClicked: Power.setProfile("balanced")
                }
                PxButton {
                    visible: Power.profilesAvailable
                    compact: true
                    checked: Power.profile === "performance"
                    text: I18n.t("Макс", "Perf")
                    onClicked: Power.setProfile("performance")
                }
                PxButton {
                    compact: true
                    checked: Config.notifications.dnd
                    icon: "bell"
                    text: I18n.t("Тишина", "DND")
                    onClicked: Config.notifications.dnd = !Config.notifications.dnd
                }
            }
        }

        // ---- Focus Pomodoro (integrated with Halo + auto DND) ----
        Column {
            width: parent.width
            spacing: Theme.u * 2
            PxText {
                kind: "tiny"
                dim: true
                text: Timers.focusActive ? I18n.t("Фокус-сессия активна (в Halo)", "Focus session active (in Halo)") : I18n.t("Фокус-таймер (Помодоро + Тишина)", "Focus Timer (Pomodoro + DND)")
            }
            Flow {
                width: parent.width
                spacing: Theme.u * 2
                PxButton {
                    compact: true
                    checked: Timers.focusActive
                    text: "25 / 5"
                    onClicked: Timers.startFocus(25, 5)
                }
                PxButton {
                    compact: true
                    text: "50 / 10"
                    onClicked: Timers.startFocus(50, 10)
                }
                PxButton {
                    visible: Timers.focusActive
                    compact: true
                    danger: true
                    text: I18n.t("Стоп", "Stop")
                    onClicked: Timers.stopFocus()
                }
                PxButton {
                    compact: true
                    icon: "window"
                    text: I18n.t("Наборы окон…", "Layouts…")
                    onClicked: {
                        root.close();
                        ProjectsHub.show();
                    }
                }
            }
        }

        // ---- 1-Click Modes ----
        Column {
            width: parent.width
            spacing: Theme.u * 2
            PxText {
                kind: "tiny"
                dim: true
                text: I18n.t("Режимы", "Modes")
            }
            Flow {
                width: parent.width
                spacing: Theme.u * 2
                PxButton {
                    compact: true
                    checked: Modes.activeId === "work"
                    text: I18n.t("Работа", "Work")
                    onClicked: Modes.apply("work")
                }
                PxButton {
                    compact: true
                    checked: Modes.activeId === "code"
                    text: I18n.t("Код", "Code")
                    onClicked: Modes.apply("code")
                }
                PxButton {
                    compact: true
                    checked: Modes.activeId === "night"
                    text: I18n.t("Ночь", "Night")
                    onClicked: Modes.apply("night")
                }
                PxButton {
                    compact: true
                    checked: Modes.activeId === "cinema"
                    text: I18n.t("Кино", "Cinema")
                    onClicked: Modes.apply("cinema")
                }
                PxButton {
                    compact: true
                    checked: Modes.activeId === "stream"
                    text: I18n.t("Стрим", "Stream")
                    onClicked: Modes.apply("stream")
                }
            }
        }

        // ---- Umbriel 1.1 GPU Screen Filter ----
        Column {
            width: parent.width
            spacing: Theme.u * 2
            PxText {
                kind: "tiny"
                dim: true
                text: I18n.t("Экран (GPU · 0% CPU)", "Screen filter (GPU · 0% CPU)")
            }
            Flow {
                width: parent.width
                spacing: Theme.u * 2
                PxButton {
                    compact: true
                    checked: Niri.activeScreenEffect === ""
                    text: I18n.t("Обычный", "Off")
                    onClicked: Niri.effectScreenReset()
                }
                PxButton {
                    compact: true
                    checked: Niri.activeScreenEffect === "mephisto_night"
                    text: I18n.t("Ночь", "Night")
                    onClicked: Niri.effectScreenSet("mephisto_night")
                }
                PxButton {
                    compact: true
                    checked: Niri.activeScreenEffect === "mephisto_cinema"
                    text: I18n.t("Кино", "Cinema")
                    onClicked: Niri.effectScreenSet("mephisto_cinema")
                }
                PxButton {
                    compact: true
                    checked: Niri.activeScreenEffect === "mephisto_crt"
                    text: "CRT"
                    onClicked: Niri.effectScreenSet("mephisto_crt")
                }
                PxButton {
                    compact: true
                    checked: Config.umbriel.autoNight
                    text: I18n.t("Авто-ночь", "Auto")
                    onClicked: {
                        Config.umbriel.autoNight = !Config.umbriel.autoNight;
                        Niri.syncAutoNight();
                    }
                }
            }
        }

        // ---- Border Glow & Blur ----
        Column {
            width: parent.width
            spacing: Theme.u * 2
            PxText {
                kind: "tiny"
                dim: true
                text: I18n.t("Рамка и размытие", "Border glow & Blur")
            }
            Flow {
                width: parent.width
                spacing: Theme.u * 2
                PxButton {
                    compact: true
                    checked: Niri.activeBorderEffect === "mephisto_border"
                    text: "Glow"
                    onClicked: Niri.activeBorderEffect === "mephisto_border" ? Niri.effectBorderReset() : Niri.effectBorderSet("mephisto_border")
                }
                PxButton {
                    compact: true
                    checked: Niri.activeBorderEffect === "mephisto_border_pulse"
                    text: I18n.t("Пульс", "Pulse")
                    onClicked: Niri.activeBorderEffect === "mephisto_border_pulse" ? Niri.effectBorderReset() : Niri.effectBorderSet("mephisto_border_pulse")
                }
                PxButton {
                    compact: true
                    checked: Niri.activeBlurPreset === "off"
                    text: I18n.t("Blur: Выкл", "Blur: Off")
                    onClicked: Niri.setBlurPreset("off")
                }
                PxButton {
                    compact: true
                    checked: Niri.activeBlurPreset === "standard"
                    text: I18n.t("Blur: Норм", "Blur: Std")
                    onClicked: Niri.setBlurPreset("standard")
                }
                PxButton {
                    compact: true
                    checked: Niri.activeBlurPreset === "strong"
                    text: I18n.t("Blur: Сильн", "Blur: Max")
                    onClicked: Niri.setBlurPreset("strong")
                }
            }
        }

        // ---- Footer ----
        Row {
            width: parent.width
            spacing: Theme.u * 2
            PxButton {
                compact: true
                icon: "gear"
                text: I18n.t("Настройки…", "Settings…")
                onClicked: {
                    root.close();
                    Shell.openSettings("windows");
                }
            }
            PxButton {
                compact: true
                text: I18n.t("Сброс FX", "Reset FX")
                onClicked: Niri.resetRuntimeConfig()
            }
        }
    }
}

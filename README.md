<div align="center">

<img src="docs/screenshots/banner.webp" alt="MephistoOS: Classic, Relic, Mephisto, Serpantinum, Mosaic" width="100%" />

### Оболочка рабочего стола с характером: пять тем, живая студия и обои под музыку

Для **Arch Linux** и **CachyOS**, на композиторе [Umbriel](https://github.com/noctalia-dev/umbriel) и [Quickshell](https://quickshell.outfoxxed.me/)

[![Release](https://img.shields.io/github/v/release/0Faust/MephistoOS?style=for-the-badge&label=%D1%80%D0%B5%D0%BB%D0%B8%D0%B7&color=ff6a2b&labelColor=14141c)](https://github.com/0Faust/MephistoOS/releases/latest)
[![CI](https://img.shields.io/github/actions/workflow/status/0Faust/MephistoOS/ci.yml?branch=main&style=for-the-badge&label=%D0%BF%D1%80%D0%BE%D0%B2%D0%B5%D1%80%D0%BA%D0%B8&labelColor=14141c)](https://github.com/0Faust/MephistoOS/actions/workflows/ci.yml)
[![Umbriel](https://img.shields.io/badge/Wayland-Umbriel_%E2%89%A5_1.1.0-a9a4e6?style=for-the-badge&labelColor=14141c)](https://github.com/noctalia-dev/umbriel)
[![Qt](https://img.shields.io/badge/Quickshell-Qt_6.10%E2%80%936.12-41cd52?style=for-the-badge&labelColor=14141c)](https://quickshell.outfoxxed.me/)
[![Arch](https://img.shields.io/badge/Arch_%7C_CachyOS-1793d1?style=for-the-badge&labelColor=14141c&logo=archlinux&logoColor=white)](#-установка)
[![License](https://img.shields.io/badge/MIT_%2F_AGPL--3.0-e3b04b?style=for-the-badge&label=%D0%BB%D0%B8%D1%86%D0%B5%D0%BD%D0%B7%D0%B8%D1%8F&labelColor=14141c)](#-лицензии)

**Русский** · [English](README.en.md)

[Новое в 1.2.0](#-новое-в-120) · [Темы](#-пять-тем) · [Студия](#-живая-студия) · [Обои](#-обои) · [Рабочий стол](#-рабочий-стол) · [**Установка**](#-установка) · [Клавиши](#-клавиши)

</div>

---

## ✨ Новое в 1.2.0

| | |
|---|---|
| 🧩 **Мозайка: стекло и свет** | Матовые панели, подсветка под указателем, плитки группами, новые живые плитки |
| 🎮 **Игровой режим** | Сам включается в игре и выключается после неё; панель поверх игры по `Mod+G` |
| 🕹️ **Игротека** | Все игры на одном экране по `Mod+Shift+G`, с геймпада тоже; в каждой теме своя |
| 🔋 **Экран от батареи** | 60 Гц и яркость ниже без розетки, с розеткой всё возвращается |
| 🌅 **Свой экран загрузки у каждой темы** | Здоровается по имени и напоминает о ближайшем деле |
| 🖱 **Свой курсор у каждой темы** | Светлый и тёмный, чёткий в любом размере |
| 🤖 **Центр ИИ** | Кто из агентов работает, кто закончил, а кто ждёт ответа |
| 🧹 **Меньше лишнего** | Убраны сюжет, osu!mini, мел, боковая панель и студия темы |

<img src="docs/screenshots/boot.webp" alt="Экраны загрузки: Serpantinum, Mosaic, Relic и Mephisto" width="100%" />

Полный список: [CHANGELOG.md](CHANGELOG.md).

---

## 🎭 Пять тем

У каждой темы свои панель, меню, окна, виджеты, экран блокировки и нимб (островок вверху экрана). Переключение: `Mod+Ctrl+T`.

### Classic · 32-битная студия

<img src="docs/screenshots/classic.webp" alt="Classic: пиксельная комната на закате, календарь и уведомления" width="100%" />

Латунь, лак и пиксели. За окном большой город, на столе рабочий монитор с музыкой и приборами.

### Relic · золото собора

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/relic.webp" alt="Relic: календарь и уведомления" width="100%" /></td>
    <td width="50%"><img src="docs/screenshots/relic-start.webp" alt="Relic: меню «Пуск»" width="100%" /></td>
  </tr>
</table>

Эмаль, позолота и готический шрифт. Нимб сделан как реликварий с рубинами, батарея показана звёздами.

### Mephisto · обсидиан и лава

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/mephisto.webp" alt="Mephisto: календарь и уведомления" width="100%" /></td>
    <td width="50%"><img src="docs/screenshots/mephisto-start.webp" alt="Mephisto: меню «Пуск»" width="100%" /></td>
  </tr>
</table>

Кованое железо, камень и огонь. Демон на нимбе следит глазами за курсором, а его горло разгорается под музыку.

### Serpantinum · стекло и змей

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/serpantinum.webp" alt="Serpantinum: быстрые настройки" width="100%" /></td>
    <td width="50%"><img src="docs/screenshots/serpantinum-start.webp" alt="Serpantinum: меню «Пуск»" width="100%" /></td>
  </tr>
</table>

Жидкое стекло с чешуёй. Цвета берутся из обоев и плавно меняются вместе с ними, змей переползает между столами на панели.

### Mosaic · плитки и тонкие линии

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/mosaic.webp" alt="Mosaic, тёмная: «Пуск» с живыми плитками" width="100%" /></td>
    <td width="50%"><img src="docs/screenshots/mosaic-light.webp" alt="Mosaic, светлая: календарь" width="100%" /></td>
  </tr>
</table>

Спокойная современная тема: скруглённые углы, линейные значки, поиск прямо на панели. Бывает светлой, тёмной или меняется сама по времени.

---

## 🌆 Живая студия

<div align="center">
<img src="docs/screenshots/studio-live.webp" alt="Студия Classic ночью под дождём, анимация" width="100%" />
</div>

Фон темы Classic живёт: за окном та же погода и то же время суток, что у вас. Идёт дождь или снег, в сумерках город зажигает окна, свет в комнате складывается из солнца, лампы, экранов и неона. Кот дышит во сне и просыпается, если его погладить. Шторы, лампа, магнитола и монитор откликаются на щелчок.

<table>
  <tr>
    <td width="33%"><img src="docs/screenshots/studio-day.webp" alt="День" width="100%" /><p align="center">День</p></td>
    <td width="33%"><img src="docs/screenshots/studio-sunset.webp" alt="Закат" width="100%" /><p align="center">Закат</p></td>
    <td width="33%"><img src="docs/screenshots/studio-night.webp" alt="Ночь" width="100%" /><p align="center">Ночь</p></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/studio-snow.webp" alt="Снег" width="100%" /><p align="center">Снег</p></td>
    <td><img src="docs/screenshots/studio-fog.webp" alt="Туман" width="100%" /><p align="center">Туман</p></td>
    <td><img src="docs/screenshots/studio-curtains.webp" alt="Шторы закрыты" width="100%" /><p align="center">Шторы закрыты</p></td>
  </tr>
</table>

---

## 🖼 Обои

Всё в одном окне: `Mod+Ctrl+W`.

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/wallhaven.webp" alt="Поиск Wallhaven внутри оболочки" width="100%" /><br/><b>Поиск на Wallhaven.</b> Фильтры, метки, картинка целиком. Ставится на все экраны, на один монитор или на один стол.</td>
    <td width="50%"><img src="docs/screenshots/live.webp" alt="Живые обои" width="100%" /><br/><b>Живые обои.</b> Мастерская Steam, MotionBGS, YouTube и свои видео. Звук и пауза под рукой.</td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/playlists.webp" alt="Плейлисты и время суток" width="100%" /><br/><b>Плейлисты и время суток.</b> Свои обои для утра, дня, вечера и ночи, и отдельные, пока играет музыка.</td>
    <td><img src="docs/screenshots/wallpapers.webp" alt="Свои картинки" width="100%" /><br/><b>Свои картинки.</b> Слайд-шоу, эффекты, отдельная картинка для экрана блокировки. Цвета темы подстраиваются.</td>
  </tr>
</table>

> [!NOTE]
> Живые обои показывает отдельная программа Frame Rust (GPL-3.0). Она не входит в MephistoOS и ставится отдельно в `~/.local/opt/frame-rust`. Сценам из Мастерской нужен ещё купленный Wallpaper Engine.

---

## 🖥 Рабочий стол

<img src="docs/screenshots/overview.webp" alt="Win+Tab: обзор столов" width="100%" />

**`Mod+Tab`: все столы сразу.** Текущий посередине, соседние сверху и снизу. Цвета берутся из темы.

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/widgets-mosaic.webp" alt="Виджеты в Mosaic" width="100%" /><br/><b>Виджеты.</b> Часы с погодой, музыка, диски, заметки, нагрузка процессора и видеокарты.</td>
    <td width="50%"><img src="docs/screenshots/widgets-mephisto.webp" alt="Виджеты и батарея в Mephisto" width="100%" /><br/><b>В каждой теме свои.</b> Те же виджеты в Mephisto, с панелью батареи.</td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/launcher.webp" alt="Лаунчер" width="100%" /><br/><b>Лаунчер.</b> Программы, настройки, окна, калькулятор, перевод и команды.</td>
    <td><img src="docs/screenshots/settings.webp" alt="Настройки" width="100%" /><br/><b>Настройки.</b> Одно окно на всё, с поиском, который подводит прямо к нужному пункту.</td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/desks.webp" alt="Обзор окон" width="100%" /><br/><b>Обзор окон, <code>F9</code>.</b> Поиск по окнам и перенос между столами с клавиатуры.</td>
    <td><img src="docs/screenshots/lock-relic.webp" alt="Экран блокировки Relic" width="100%" /><br/><b>Экран блокировки.</b> Может следовать теме, здесь Relic.</td>
  </tr>
</table>

<details>
<summary><b>Что ещё умеет оболочка</b></summary>

<br/>

**Текст и речь**
- **Голосовой ввод** (`Mod+Shift+V`): Voxtype работает без интернета, на видеокарте, и сам засыпает в простое.
- **Текст с экрана** (`Mod+Shift+O`): выделите область, и текст окажется в буфере (русский и английский).
- **Переводчик EN↔RU** (`Mod+Shift+Y`, с экрана `Mod+Alt+O`).
- **QR-коды**: создать из текста, прочитать с экрана (`Mod+Alt+Q`).
- **Заметки и дела** (`Mod+Alt+N`), **напоминания** (`напомни 20m снять чайник`), **сниппеты** (`;`).

**Лаунчер** (`Mod+Space`)
- Кроме программ: `kill`, `ports`, `svc`, `vpn`, `qr`, `uuid`, `pass`, `ts`, `b64`, `tr`, `напомни`, `#ff6a2b`.

**Система**
- VPN в один щелчок (профили NetworkManager), громкость и устройство вывода для каждой программы.
- Здоровье системы: самые тяжёлые программы, планировщик ядра `sched_ext`, службы.
- Уведомления с группами, поиском и «тихо на час» для отдельной программы.
- Правила окон Umbriel в настройках, без правки файлов.
- Палитра переходит в `kitty`, `foot`, `alacritty`, `ghostty`, GTK, `btop` и `cava`.
- Яркость внешних мониторов (DDC/CI), предел заряда батареи, тёплый экран по вечерам.

**Стримы и игры**
- Приватность (`Mod+Shift+X`): выбранные окна не видны в записи экрана, а вы их видите.
- В полноэкранной игре анимации и эффекты выключаются сами.

**Плагины**: [docs/PLUGINS.md](docs/PLUGINS.md).

</details>

---

## 🪄 Мастер настройки

<table>
  <tr>
    <td width="33%"><img src="docs/screenshots/wizard-theme.webp" alt="Мастер: выбор темы" width="100%" /></td>
    <td width="33%"><img src="docs/screenshots/wizard-walls.webp" alt="Мастер: обои" width="100%" /></td>
    <td width="33%"><img src="docs/screenshots/wizard-parts.webp" alt="Мастер: что нужно оболочке" width="100%" /></td>
  </tr>
</table>

Открывается при первом входе и проводит по теме, клавиатуре, окнам, обоям и батарее. В конце показывает, каких программ не хватает и зачем каждая, и ставит отмеченные с одним вводом пароля. Открыть снова: `mephisto ipc setup`.

---

## ⚡ Лёгкость

| | До оптимизации | Сейчас |
|---|:---:|:---:|
| Память оболочки | 546 МБ | **330–370 МБ** |
| Видеокарта у композитора, окна открыты | 15 % | **5 %** |
| Студия под музыку, процессор | 30 % | **18 %** |
| Студия под музыку, видеокарта | 23 % | **11 %** |

<sub>Замеры на одном ноутбуке, 1920×1080, 144 Гц. На другом железе цифры будут другими.</sub>

---

## 📦 Установка

Нужен **Arch Linux** или **CachyOS**. Одна команда ставит зависимости, шрифты, курсор и сеанс Wayland:

```bash
curl -fsSL https://raw.githubusercontent.com/0Faust/MephistoOS/main/install-one-command.sh | bash
```

После установки выберите **MephistoOS** на экране входа. Экран входа по умолчанию не меняется; чтобы включить SDDM, добавьте `--enable-sddm`. Установщик спросит, добавить ли вас в группу `input`: без неё Alt+Tab переключает окна по таймеру, а одиночное нажатие Win и жесты не работают.

<details>
<summary><b>Посмотреть, что будет сделано, ничего не меняя</b></summary>

```bash
git clone https://github.com/0Faust/MephistoOS.git ~/MephistoOS
cd ~/MephistoOS
bash install-one-command.sh --dry-run
```

Параметры: `--help`, `--dry-run`, `--skip-packages`, `--install-dir DIR`, `--no-session`, `--no-input-group`, `--enable-sddm`.

</details>

> [!IMPORTANT]
> **Обновление с 1.0.0.** В той версии старая программа обновления, поэтому один раз обновитесь вручную:
> ```bash
> git -C ~/MephistoOS pull && mephisto restart-all
> ```
> Дальше обновления ставятся из Настроек.

---

## ⌨ Клавиши

`Mod` — это `Super` (клавиша Windows). Полный список внутри оболочки: `Mod+/`.

| Клавиши | Действие |
|---|---|
| `Mod+Space` | Лаунчер |
| `Mod+S` | Настройки |
| `Mod+Return` · `Mod+T` | Терминал (`foot` · `kitty`) |
| `Mod+E` · `Mod+X` | Файлы · браузер |
| `Mod+Tab` · `Alt+Tab` · `F9` | Обзор столов · переключение окон · обзор окон |
| `Mod+Q` · `Mod+F` | Закрыть окно · во весь экран |
| `Mod+1…9` · `Mod+Shift+1…9` | Перейти на стол · перенести окно |
| `Mod+Ctrl+W` · `Mod+Ctrl+T` | Обои · темы |
| `Mod+V` · `Mod+Shift+C` | Буфер обмена · пипетка |
| `Mod+Shift+S` · `Mod+Shift+R` | Снимок · запись области |
| `Mod+Shift+V` · `Mod+Shift+O` | Голосовой ввод · текст с экрана |
| `Mod+~` | Карман для окон |
| `Mod+Alt+L` · `Mod+Shift+Q` | Блокировка · меню питания |
| `Mod+Ctrl+Shift+R` | Перезапустить оболочку, окна останутся |

---

## 🛠 Управление и устройство

```text
mephisto restart        перезапустить оболочку, окна останутся
mephisto reload         проверить и перечитать настройки Umbriel
mephisto doctor         найти, что не так
mephisto backup create  сохранить настройки (list, restore ФАЙЛ)
mephisto log            журнал оболочки
```

- **С композитором говорит одна программа**, [`adapter/mephisto_adapter.py`](adapter/mephisto_adapter.py); оболочка обращается только к ней.
- **Настройки не ломаются**: каждая запись проходит проверку Umbriel, есть резервная копия и откат ([`adapter/toml_txn.py`](adapter/toml_txn.py)).
- **Чужое не трогается**: всё своё лежит в `~/.config/mephistoos` и `~/.local/state/mephistoos`.

Подробнее: [плагины](docs/PLUGINS.md) · [сверка с исходным проектом](PARITY.md) · [журнал работ](PROGRESS.md).

## 📜 Лицензии

Основа под [MIT](LICENSE), модуль темы Serpantinum (`shell/modules/serp/`) под **AGPL-3.0**. MephistoOS выросла из другого проекта: он, все авторы и части перечислены в [CREDITS.md](CREDITS.md) и [THIRD-PARTY.md](THIRD-PARTY.md).

<div align="center">
<sub>Картинки на снимке поиска принадлежат их авторам на wallhaven.cc.</sub>
</div>

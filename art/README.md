# Исходники рисунков

Всё рисуется кодом; в `shell/` лежат готовые картинки, руками их не правят.

- `icons/masters.py` — значки по слоям, `icons/bake.py` красит их под Classic, Relic и Mephisto и пишет `shell/assets/icons/<тема>/<размер>/` и `shell/widgets/PaintedIcons.js`.
- `chrome/bake.py` — рамки, клавиши, поля, переключатели, ползунки трёх тем: `shell/assets/chrome/<тема>/` и `shell/widgets/Plates.js`. Рисует их `SkinPlate`, `SkinFrame`, `SkinMeter`.
- `halo/` — нимб Реликвии и Мефисто: `sculpt.py` лепит объёмные формы и освещает их, `demon.py`, `forge.py` и `shrine.py` — сами фигуры, `bake.py [часть имени]` пишет `shell/assets/{relic,mephisto}/halo_*.png`. Номера кадров демона — в конце `demon.py`, их же знает `HaloWindow.qml`.
- `cursors/` — курсоры пяти тем: `shapes.py` — общие очертания, `themes.py` и `mosaic.py` — что каждая тема из них делает, `bake.py [тема…]` пишет `shell/assets/cursors/` (несколько минут: крупные размеры считаются долго). В тему курсоров их собирает `shell/scripts/cursors.py`.
- `classic-studio/` — живая сцена Classic.
- `live/` — неподвижный кадр живых обоев «Сейчас играет» (`shell/assets/live/music.jpg`).

Serpantinum картинок не имеет: его стекло считает шейдер `shell/shaders/glass_plate.frag` (виджет `GlassPlate`), цвета — `shell/config/Glass.js`. После правки шейдера:

    /usr/lib/qt6/bin/qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o shell/shaders/glass_plate.frag.qsb shell/shaders/glass_plate.frag

Запуск `bake.py`: Python с Pillow и numpy.

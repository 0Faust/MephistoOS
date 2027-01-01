# Mosaic, шаг 1

**Goal:** тему можно выбрать и пользоваться панелью и «Пуском». **Spec:** `../specs/2027-01-01-mosaic-theme-design.md`

**Review focus:** цвет обоев серый, жёлтый или почти чёрный; светлый вид; пустой список плиток; маленький экран; возврат на прежнюю тему.

- [x] `config/Mosaic.js` `palette(accentHex, night) -> {desk, face, …, selectText}` + `tests/test_mosaic.py`: контраст ≥ 4.5 для text/face, textDim/face, textDim/faceAlt, selectText/accent на 40 цветах в двух видах; одинаковый набор ключей с `relicFor`.
- [x] Имя `mosaic` во всех списках тем (оболочка, адаптер, ctl, copy_config, doctor); тест сверяет, что нигде не забыто.
- [x] `Theme.mosaic`, `Theme.smooth`, шрифты; `PxIcon`, `PxBox`, `PxButton`, `PxWindow`.
- [x] Панель: `TaskbarWindow`, `StartButton` с поиском, `Tasks`.
- [x] `modules/bar/StartMosaic.qml`, стиль в `StartOverlay`.
- [x] Снимки в светлом и тёмном виде; обход окон; снимки четырёх старых тем до и после совпадают.

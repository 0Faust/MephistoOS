# Надёжность, этап 1: план реализации

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans. Steps use checkbox syntax.

**Goal:** закрыть 7 багов аудита и потерю последнего обновления, каждый с тестом.
**Architecture:** точечные правки адаптера, `toml_txn`, одного редактора правил и общего supervisor-скрипта сессии.
**Tech Stack:** Python 3 (stdlib), bash, QML.
**Spec:** `docs/superpowers/specs/2027-01-01-reliability-v1.1-design.md`

## Global Constraints
- Лимит строки IPC 16 МБ; 5 старых логов; пауза перезапуска 1…30 с, сброс после 60 с работы.
- Не терять правила и изменённые плагины пользователя. Не задевать незакоммиченный «Ретро-переулок».
- Тест сначала должен упасть. Один баг — один коммит, без push.

## Review Focus
- Сон ноутбука не попадает в экранное время (Task 2).
- `[[a]]` с комментарием в конце строки тоже граница секции (Task 3).
- Старое правило для приложения, у которого уже есть новое: новое побеждает (Task 4).
- SIGTERM во время паузы перезапуска завершает supervisor сразу (Task 5).
- Копия плагина с `__pycache__` считается неизменённой (Task 6).

## Tasks
- [ ] **1. Адаптер: IPC и рассылка.** `adapter/mephisto_adapter.py`, `shell/tests/test_adapter.py`. `IPC_LINE_LIMIT = 16 * 2**20`; `_ipc_loop` ловит `ValueError`; `_flush_later` повторяет `_publish`, пока есть `_dirty`. Тесты: `test_large_window_list_is_received`, `test_oversized_line_reconnects`, `test_change_during_publish_is_sent`.
- [ ] **2. Экранное время.** Те же файлы. `_tick_screentime(focused, force_save=False, now=None)` на `time.monotonic()`, остаток секунд в `_st_carry`, `SCREENTIME_TICK = 60`, `SCREENTIME_GAP = 300`, запись при остановке. Тесты: час тиками по 60 с = 3600; 1200 событий по 0,5 с = 600; разрыв 2 ч = 0.
- [ ] **3. Граница секции TOML.** `adapter/toml_txn.py`, `test_toml_txn.py`. Тесты: синтетический и реальный шаблон с `noise`/`saturation`.
- [ ] **4. Один редактор правил.** `umbriel-window-rules.py`: запись через `apply_config`, `_migrate_legacy(text) -> tuple[str, list[dict]]`; удалить `umbriel-rules.py`, группу QML и строку `tree.json`; предупреждение в `doctor.py`. Тест: `shell/tests/test_window_rules.py`.
- [ ] **5. Сессия.** Новый `session/supervise.sh NAME LOG -- CMD…`: ротация, пауза, передача SIGTERM ребёнку. Подключить в `mephistoos-session.sh`; ротация и в `shell/bin/mephisto`. Тест: `shell/tests/test_supervise.py`.
- [ ] **6. Плагины.** Новый `shell/scripts/plugin-copies.py` (`hash_tree`, `retire`, `--build-manifest`) и `shell/data/bundled-plugin-hashes.json`; убрать копирование в трёх местах; `chatScript` в celestia от папки плагина; проверка в `doctor.py`. Тест: `shell/tests/test_plugin_copies.py`.
- [ ] **7. Полная проверка** и команды для живой проверки у владельца.

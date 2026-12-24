<!-- entire-agent:begin -->
Read .entire/agent-guide.md for this repository's workflow, source inspection, and verification guidance.
@.entire/agent-guide.md
<!-- entire-agent:end -->

## Инструменты для MephistoOS

Перед задачей прочитай `.agents/skills/mephistoos/SKILL.md`.

Используй только эти скиллы:
- mephistoos: всегда
- qt-qml: написание и правка QML
- qt-qml-review: ревью QML
- systematic-debugging: любой баг, до правки
- verification-before-completion: перед словом «готово»
- security-review: установщик, плагины, сокеты, запуск команд
- install-check: зависимости
- plugin-dev: плагины
- session-debug: запуск и падения
- theme-dev: темы, палитры, внешний вид
- frontend-design: визуальное направление (без веб-советов)

MCP: только context7 (документация Quickshell и Qt) и github.
Не используй и не устанавливай другие скиллы, плагины и MCP без разрешения владельца.
Если инструмент недоступен, скажи об этом.
При противоречии правила проекта (mephistoos) важнее сторонних скиллов.
Темы mephisto и serp есть в Config.qml, хотя скилл mephistoos называет только classic и relic.
Не удаляй и не переписывай их без решения владельца.

# Настройка Antigravity для MephistoOS

Выполни по порядку из корня репозитория. При ошибке остановись и покажи её.
Без sudo, без глобальных установок, без запуска установщиков, без `git push`, без токенов в файлах.

1. `git status --short`. Чужие изменения не трогай. Создай ветку: `git switch -c chore/antigravity-setup`.
2. Установи сторонние скиллы:

```bash
npx -y skills add obra/superpowers --skill systematic-debugging -a antigravity -y
npx -y skills add obra/superpowers --skill verification-before-completion -a antigravity -y
npx -y skills add getsentry/skills --skill security-review -a antigravity -y
npx -y skills add anthropics/skills --skill frontend-design -a antigravity -y
```

3. Прочитай все их файлы, включая скрипты. Расскажи, что они запускают и куда ходят по сети. Подозрительное не оставляй без согласия владельца.
4. Добавь содержимое `antigravity/RULES.md` в конец `AGENTS.md`, после `<!-- entire-agent:end -->`. Не дублируй, если раздел уже есть.
5. Проверь:

```bash
ls .agents/skills        # 11 скиллов
python3 -m json.tool .agents/mcp_config.json
python3 -m unittest discover -s shell/tests -p 'test_*.py'
```

6. Попроси перезапустить Antigravity, перечисли видимые скиллы и MCP, через context7 найди `PanelWindow` из Quickshell.
7. Покажи изменения. Коммить только после согласия.

---
name: devx-repo-hygiene
description: Наводит порядок в репозитории DevX-Desk: проверяет битые симлинки в `~/.config/quickshell/scripts/`, находит неиспользуемые `.py`/`.sh` скрипты для переноса в `History/`, проверяет `git status` на мусор и актуализирует `ARCHITECTURE.md`. Активировать при запросах на уборку, аудит симлинков, архивацию старых скриптов или обновление `ARCHITECTURE.md`.
---

# DevX-Desk Repository Hygiene & Architecture Sync Skill

## 1. Правила безопасности и экономии токенов
- **НЕ удалять пользовательские скрипты безвозвратно** — устаревшие `.py`/`.sh` переносить в `quickshell/.config/quickshell/History/scripts/`, а перед удалением непонятных файлов сначала показать список.
- Исключать `History/` и `.git/` из всех `grep`-проверок.
- НЕ переписывать код модулей и НЕ создавать новые `.md` файлы помимо обновления `~/Projects/DevX-Desk/ARCHITECTURE.md`.

## 2. Чеклист аудита (выполнять прицельно)
1. **Симлинки и права (`~/.config/quickshell/scripts/`):**
   - Найти битые симлинки (`find -L ~/.config/quickshell/scripts -maxdepth 1 -type l`).
   - Проверить, что у всех скомпилированных `*_helper` в `quickshell/.config/quickshell/scripts/` есть живой симлинк в `~/.config/quickshell/scripts/` и флаг `+x`.
2. **Неиспользуемые `.py`/`.sh` скрипты:**
   - Для каждого `.py`/`.sh` в `quickshell/.config/quickshell/scripts/` выполнить точечный `grep -rn "<filename>" quickshell/.config/quickshell/ hypr/ --exclude-dir=History`.
   - Если ссылок 0 — перенести в `quickshell/.config/quickshell/History/scripts/` и удалить висящий симлинк из `~/.config/quickshell/scripts/`.
3. **Чистота `git status`:**
   - Выполнить `git status --short` в `~/Projects/DevX-Desk`.
   - Выявить случайный мусор (`*.tmp.*`, `*.bak`, `__pycache__`, логи, временные артефакты) — предложить/выполнить очистку или добавить паттерн в `.gitignore`.
4. **Синхронизация `ARCHITECTURE.md`:**
   - Актуализировать список оптимизированных модулей, C++20 бинарников и архивных скриптов `History/` кратко и структурно, без воды.

## 3. Формат отчёта
Короткая сводка по 4 пунктам: битые/починенные симлинки, перенесённые в `History/` скрипты, замечания по `git status`, что обновлено в `ARCHITECTURE.md`.

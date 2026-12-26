---
name: devx-cpp-helper
description: Создаёт, дорабатывает или переписывает с Python/Bash на нативный C++20 бэкенд-хелперы в `quickshell/.config/quickshell/scripts/` без трогания QML (кроме аргументов вызова при необходимости). Активировать при задачах на добавление подкоманды в `*_helper.cpp`, ускорение CLI/демона или перенос одиночного `.py`/`.sh` скрипта в C++20.
---

# DevX-Desk C++20 Backend Helper Skill

## 1. Область и экономия токенов
- НЕ сканируй весь репозиторий и НЕ читай несвязанные QML-файлы.
- Работай только с `quickshell/.config/quickshell/scripts/<name>_helper.cpp` (и исходным `.py`/`.sh` референсом контракта, если идёт перенос).
- Симлинк бинарника ВСЕГДА в `~/.config/quickshell/scripts/<name>_helper` + `chmod +x`.

## 2. Инженерный стандарт C++20 / POSIX
- Сборка: `g++ -O3 -march=native -flto -std=c++20 -Wall -Wextra -s <src> -o <bin>` (добавлять `-pthread`, `-lsqlite3`, `-lcurl` только если реально нужны).
- В начале `main()`: `std::ios::sync_with_stdio(false); std::cin.tie(nullptr); signal(SIGPIPE, SIG_IGN);`.
- Вывод: компактный JSON (`nlohmann::json::dump()`) + `'\n'` (не `std::endl`), строгая проверка `argc`, ненулевой exit code + `{"ok":false,"error":"..."}` при ошибках.
- Процессы: **ЗАПРЕЩЕНЫ `std::system()` и `popen()`**. Только `fork()` + `execvp()`, `pipe2(..., O_CLOEXEC)`, `setpgid(0, 0)`, `poll()` с жёстким таймаутом, `kill(-pid, SIGKILL)` и `waitpid()` (никаких зомби). Для фонового запуска (`wl-copy`, `mpv`, `notify-send`) — двойной `fork()` + `setsid()`.
- Поиск бинарников: `which_exists(std::string_view)` по `PATH` через `access(..., X_OK)` без `std::stringstream`.
- Большие JSON, тексты и пароли передавать строго через `--*-stdin` (не `argv`!), парсить через `json::parse(..., nullptr, false)`, пароли затирать (`explicit_bzero`) сразу после использования.
- Для частых опросов — режим `--daemon` (команды строками по `stdin`, ответы NDJSON + `fflush(stdout)`, 0 спавнов).
- Нативные Linux API вместо утилит: `/proc/*`, `/sys/*`, `statvfs()`, `getifaddrs()`, `uname()`, `gethostname()`, прямые UNIX-сокеты (Hyprland / `mpv`), `std::from_chars`, `std::string_view` (без `std::regex` и `std::stringstream` в горячих циклах).
- Файловая система: все вызовы `std::filesystem` с `std::error_code`; атомарная запись через `fs::weakly_canonical` + `create_directories` + `<path>.tmp.<pid>` + `fs::rename` под `flock()`.
- Для сканеров и сети: дисковый кэш в `~/.cache/devx-*.json` по `mtime`/TTL.

## 3. Обязательная проверка
1. Сборка с `0` warnings от `g++ -Wall -Wextra`.
2. Проброс и проверка симлинка: `ln -sf ~/Projects/DevX-Desk/quickshell/.config/quickshell/scripts/<bin> ~/.config/quickshell/scripts/<bin> && chmod +x ...`.
3. Smoke-тест каждой команды через `time` (до/после, если заменялся `.py`), временные файлы из `/tmp/devx_*` удалить.
4. Краткий отчёт: команды, замеры `time`, статус симлинка.

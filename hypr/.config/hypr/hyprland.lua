local home = os.getenv("HOME") or ""
local ok, colors = pcall(dofile, home .. "/.config/hypr/colors.lua")
if not ok or type(colors) ~= "table" then
    colors = {
        active_1 = "rgba(e3b7f4ee)",
        active_2 = "rgba(f5b8d0ee)",
        inactive = "rgba(4c444d88)",
    }
end

------------------
---- MONITORS ----
------------------
-- Автонастройка для любых мониторов и ноутбуков (настраивается через DevX Settings -> Display)
hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "1",
})

---------------------
---- MY PROGRAMS ----
---------------------
local terminal        = "kitty"
local fileManager     = "dolphin"
local fileOverlay     = "quickshell ipc call filemanager toggle"
local settingsOverlay = "quickshell ipc call settings toggle"
local menu            = "quickshell -p " .. home .. "/.config/quickshell/components/Launcher/AppLauncher.qml"
local editor          = os.getenv("EDITOR") or "nvim"

-------------------
---- AUTOSTART ----
-------------------
hl.on("hyprland.start", function ()
    hl.exec_cmd("sh -c 'WALL=$(cat \"$HOME/.cache/devx-current-wall\" 2>/dev/null); if [ ! -f \"$WALL\" ]; then WALL=$(find -L \"$HOME/Pictures/Wallpapers\" \"$HOME/Pictures/LiveWallpapers\" -maxdepth 1 -type f \\( -iname \"*.jpg\" -o -iname \"*.jpeg\" -o -iname \"*.png\" -o -iname \"*.webp\" -o -iname \"*.gif\" -o -iname \"*.mp4\" -o -iname \"*.webm\" -o -iname \"*.mkv\" -o -iname \"*.mov\" \\) 2>/dev/null | sort | head -n1); fi; [ -f \"$WALL\" ] && \"$HOME/.local/bin/devx-wall\" \"$WALL\"; pgrep -x quickshell >/dev/null || quickshell &'")
    hl.exec_cmd("sh -c 'systemctl --user start hyprpolkitagent 2>/dev/null || /usr/lib/hyprpolkitagent 2>/dev/null || /usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1 2>/dev/null || true'")
    hl.exec_cmd("hypridle")
    hl.exec_cmd(home .. "/.config/quickshell/components/Clipboard/clip_daemon --watch")
    hl.exec_cmd(home .. "/.config/quickshell/scripts/activity_helper --daemon")
end)

-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------
hl.env("XCURSOR_SIZE", "16")
hl.env("HYPRCURSOR_THEME", "Bibata-Modern-Classic")
hl.env("XCURSOR_THEME", "Bibata-Modern-Classic")
hl.env("HYPRCURSOR_SIZE", "16")
hl.env("TERMINAL", "kitty")
hl.env("PATH", home .. "/.local/bin:" .. (os.getenv("PATH") or "/usr/local/bin:/usr/bin"))

-----------------------
---- LOOK AND FEEL ----
-----------------------
hl.config({
    general = {
        gaps_in     = 5,
        gaps_out    = 14,
        border_size = 2,
        col = {
            active_border   = { colors = { colors.active_1, colors.active_2 }, angle = 45 },
            inactive_border = colors.inactive,
        },
        resize_on_border = false,
        allow_tearing    = false,
        layout           = "dwindle",
    },

    decoration = {
        rounding         = 10,
        rounding_power   = 2,
        active_opacity   = 1.0,
        inactive_opacity = 1.0,
        shadow = {
            enabled      = true,
            range        = 4,
            render_power = 3,
            color        = 0xee1a1a1a,
        },
        blur = {
            enabled  = true,
            size     = 8,
            passes   = 3,
            vibrancy = 0.1696,
        },
    },

    animations = {
        enabled = true,
    },

    dwindle = {
        preserve_split = true,
    },

    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
    },

    layers = {
        allow_new_top_layers_over_existing_fullscreen = true,
    },

    input = {
        kb_layout    = "us,ru",
        kb_options   = "grp:win_space_toggle",
        follow_mouse = 1,
        sensitivity  = 0,
        touchpad = {
            natural_scroll = false,
        },
    },
})

-- Анимации
hl.curve("jelly",        { type = "bezier", points = { {0.22, 1.24}, {0.36, 1.0} } })
hl.curve("easeOutQuint", { type = "bezier", points = { {0.23, 1}, {0.32, 1} } })
hl.curve("quick",        { type = "bezier", points = { {0.15, 0}, {0.1, 1}  } })
hl.curve("easy",         { type = "spring", mass = 1, stiffness = 238.12, damping = 24.21 })

hl.animation({ leaf = "global",     enabled = true, speed = 10,   bezier = "easeOutQuint" })
hl.animation({ leaf = "border",     enabled = true, speed = 5.39, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",    enabled = true, speed = 4.79, spring = "easy" })
hl.animation({ leaf = "windowsIn",  enabled = true, speed = 4.1,  spring = "easy",   style = "popin 87%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.49, bezier = "quick",  style = "popin 87%" })
hl.animation({ leaf = "fade",       enabled = true, speed = 3.03, bezier = "quick" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 4.0,  bezier = "jelly",  style = "slidevert" })

hl.gesture({
    fingers   = 3,
    direction = "horizontal",
    action    = "workspace",
})

---------------------
---- KEYBINDINGS ----
---------------------
local mainMod = "SUPER"

-- =====================================================================
-- 1. ЛЕВАЯ РУКА — ГОРЯЧИЕ И ЧАСТЫЕ (под правой рукой остаётся мышь)
-- =====================================================================

-- Верхний ряд (` Q W E R T)
hl.bind(mainMod .. " + grave",     hl.dsp.exec_cmd("quickshell ipc call agentdrawer toggle"))               -- AgentDrawer (Quake-консоль, Git)
hl.bind("CTRL + SHIFT + grave",    hl.dsp.exec_cmd("quickshell ipc call devx toggleDash"))                  -- Dashboard
hl.bind(mainMod .. " + Q",         hl.dsp.exec_cmd(terminal))                                               -- Терминал (kitty)
hl.bind(mainMod .. " + W",         hl.dsp.exec_cmd("quickshell ipc call devx toggleOverview"))              -- Обзор окон (Overview)
hl.bind(mainMod .. " + SHIFT + W", hl.dsp.exec_cmd("quickshell ipc call devx toggleWall"))                  -- Обои (Wallpapers)
hl.bind(mainMod .. " + E",         hl.dsp.exec_cmd(fileOverlay))                                            -- Файлы (overlay)
hl.bind(mainMod .. " + SHIFT + E", hl.dsp.exec_cmd(fileManager))                                            -- Dolphin
hl.bind(mainMod .. " + R",         hl.dsp.exec_cmd(menu))                                                   -- App Launcher
hl.bind(mainMod .. " + T",         hl.dsp.exec_cmd("quickshell ipc call editor toggle"))                    -- Редактор кода (overlay)
hl.bind(mainMod .. " + SHIFT + T", hl.dsp.exec_cmd("quickshell ipc call editor cycleSize"))                 -- Размер редактора

-- Средний ряд (A S D F G)
hl.bind(mainMod .. " + A",         hl.dsp.exec_cmd("quickshell ipc call devx toggleCc"))                    -- Control Center
hl.bind(mainMod .. " + SHIFT + A", hl.dsp.exec_cmd("quickshell ipc call audiomixer toggle"))                -- AudioMixer (PipeWire)
hl.bind(mainMod .. " + S",         hl.dsp.exec_cmd(settingsOverlay))                                        -- Settings
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd("sh -c '$HOME/.config/scripts/devx-screenshot.sh'"))      -- Скриншот области
hl.bind(mainMod .. " + ALT + R",   hl.dsp.exec_cmd(home .. "/.config/quickshell/scripts/screenshot_helper --replay-save")) -- Сохранить клип Replay Buffer 60s
hl.bind(mainMod .. " + D",         hl.dsp.exec_cmd("quickshell ipc call student toggle"))                   -- Student Menu
hl.bind(mainMod .. " + SHIFT + D", hl.dsp.exec_cmd(terminal .. " -e " .. editor))                           -- nvim в kitty
hl.bind(mainMod .. " + F",         hl.dsp.exec_cmd("hyprctl dispatch fullscreen 1"))                        -- Развернуть / вернуть (с сохранением бара)
hl.bind(mainMod .. " + SHIFT + F", hl.dsp.exec_cmd("quickshell ipc call devx toggleBar"))                   -- Скрыть / показать бар
hl.bind(mainMod .. " + G",         hl.dsp.exec_cmd("quickshell ipc call island toggle"))                    -- Dynamic Island (toggle)

-- Нижний ряд (Z X C V B)
hl.bind(mainMod .. " + Z",         hl.dsp.exec_cmd("hyprctl dispatch movetoworkspacesilent special:minimized")) -- Свернуть окно
hl.bind(mainMod .. " + X",         hl.dsp.exec_cmd("quickshell ipc call medialab toggle"))                  -- MediaLab (Video/Audio, Images, PDF/Docs, Downloader)
hl.bind(mainMod .. " + SHIFT + X", hl.dsp.exec_cmd("quickshell ipc call network toggle"))                   -- Сеть: Wi-Fi, QR, VPN, USB (также через Super + B)
hl.bind(mainMod .. " + C",         hl.dsp.window.close())                                                   -- Закрыть окно
hl.bind(mainMod .. " + SHIFT + C", hl.dsp.exec_cmd("quickshell ipc call screentools toggle"))               -- ScreenTools (пипетка, линейка, OCR)
hl.bind(mainMod .. " + V",         hl.dsp.exec_cmd("quickshell -p " .. home .. "/.config/quickshell/components/Clipboard/ClipboardHistory.qml")) -- Буфер обмена
hl.bind(mainMod .. " + SHIFT + V", hl.dsp.window.float({ action = "toggle" }))                              -- Float toggle
hl.bind(mainMod .. " + B",         hl.dsp.exec_cmd("quickshell ipc call blueteeth toggle"))                 -- Blueteeth
hl.bind(mainMod .. " + ALT + B",   hl.dsp.exec_cmd("quickshell ipc call studio toggleDock"))                -- Studio Dock
hl.bind(mainMod .. " + SHIFT + B", hl.dsp.exec_cmd("quickshell ipc call studio cycleSize"))                 -- Размер Studio

-- =====================================================================
-- 2. ПРАВАЯ РУКА — РЕДКИЕ, МЕДИА, DEV-УТИЛИТЫ И СИСТЕМА
-- =====================================================================

-- Верхний ряд (Y U [I свободно без ALT] O P)
hl.bind(mainMod .. " + Y",               hl.dsp.exec_cmd("quickshell ipc call youtube toggle"))             -- YouTube
hl.bind(mainMod .. " + U",               hl.dsp.exec_cmd("quickshell ipc call hardwarelab toggle"))         -- HardwareLab (Serial, батареи, слои)
hl.bind(mainMod .. " + I",               hl.dsp.exec_cmd("quickshell ipc call vaultlab toggle"))            -- VaultLab: генератор ключей, KeePassXC, TOTP, Audit
hl.bind(mainMod .. " + ALT + I",         hl.dsp.exec_cmd("quickshell ipc call dropshelf toggle"))           -- DropShelf: показать / скрыть полку
hl.bind(mainMod .. " + ALT + SHIFT + I", hl.dsp.exec_cmd("quickshell ipc call dropshelf addClipboard"))     -- DropShelf: быстро закинуть из буфера
hl.bind(mainMod .. " + O",               hl.dsp.exec_cmd("quickshell ipc call devports toggle"))            -- DevPorts (порты, Docker, systemd, логи)
hl.bind(mainMod .. " + P",               hl.dsp.exec_cmd("quickshell ipc call player toggle"))              -- Player

-- Средний ряд (H J K L)
hl.bind(mainMod .. " + H", hl.dsp.window.pseudo())                                                          -- Pseudo-tiling
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"))                                                    -- Toggle split
hl.bind(mainMod .. " + K", hl.dsp.exec_cmd("sh -c '\"$HOME/.local/bin/ffpick\"'"))                         -- Fastfetch logo picker
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("quickshell ipc call devx lock"))                                -- Lock screen

-- Нижний ряд (N M) и дубль терминала
hl.bind(mainMod .. " + N",         hl.dsp.exec_cmd("quickshell ipc call activitypulse toggle"))              -- ActivityPulse (трекер активности, батареи и фокуса)
hl.bind(mainMod .. " + SHIFT + N", hl.dsp.exec_cmd("quickshell ipc call devicebridge toggle"))               -- DeviceBridge (KDE Connect, LocalSend, scrcpy)
hl.bind(mainMod .. " + M",      hl.dsp.exec_cmd("quickshell ipc call devx togglePower"))                    -- Power Menu
hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(terminal))                                                  -- Дубль терминала под правую руку

-- =====================================================================
-- 3. DYNAMIC ISLAND — БЫСТРЫЙ ВЫЗОВ ВКЛАДОК И ЛИСТАНИЕ
-- =====================================================================
hl.bind(mainMod .. " + ALT + M", hl.dsp.exec_cmd("quickshell ipc call island open media"))
hl.bind(mainMod .. " + ALT + P", hl.dsp.exec_cmd("quickshell ipc call island open pomo"))
hl.bind(mainMod .. " + ALT + N", hl.dsp.exec_cmd("quickshell ipc call island open notifs"))
hl.bind(mainMod .. " + ALT + D", hl.dsp.exec_cmd("quickshell ipc call island open devx"))
hl.bind(mainMod .. " + ALT + F", hl.dsp.exec_cmd("quickshell ipc call island open feeds"))
hl.bind(mainMod .. " + ALT + W", hl.dsp.exec_cmd("quickshell ipc call island open weather"))

hl.bind(mainMod .. " + ALT + bracketright", hl.dsp.exec_cmd("quickshell ipc call island next"))
hl.bind(mainMod .. " + ALT + bracketleft",  hl.dsp.exec_cmd("quickshell ipc call island prev"))
hl.bind(mainMod .. " + ALT + Return",       hl.dsp.exec_cmd("quickshell ipc call island action"))

-- =====================================================================
-- 4. СКРИНШОТ ЭКРАНА, ОКНА, РАБОЧИЕ СТОЛЫ И МУЛЬТИМЕДИА
-- =====================================================================
hl.bind("Print", hl.dsp.exec_cmd("sh -c 'mkdir -p \"$HOME/Pictures/Screenshots\" && grim - | tee \"$HOME/Pictures/Screenshots/$(date +%Y-%m-%d_%H-%M-%S).png\" | wl-copy'"))

-- Навигация по окнам
hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }))

-- Рабочие столы [0-9]
for i = 1, 10 do
    local key = i % 10
    hl.bind(mainMod .. " + " .. key,         hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- Скролл рабочих столов и управление окнами мышью
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))
hl.bind(mainMod .. " + mouse:272",  hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273",  hl.dsp.window.resize(), { mouse = true })

-- Мультимедиа и яркость
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true, repeating = true })
hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"),                  { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"),                  { locked = true, repeating = true })
hl.bind("XF86AudioNext",         hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPause",        hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay",         hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev",         hl.dsp.exec_cmd("playerctl previous"),   { locked = true })

--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------
hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },
    no_focus = true,
})

hl.window_rule({
    name  = "float-polkit-and-utils",
    match = {
        class = "^(hyprpolkitagent|org\\.kde\\.polkit-kde-authentication-agent-1|pavucontrol|org\\.pulseaudio\\.pavucontrol|blueman-manager|nm-connection-editor|xdg-desktop-portal-gtk)$",
    },
    float  = true,
    center = true,
})

hl.window_rule({
    name  = "float-file-dialogs",
    match = {
        title = "^(Open File|Select a File|Choose wallpaper|Open Folder|Save As|Library|File Upload)(.*)$",
    },
    float  = true,
    center = true,
})

hl.window_rule({
    name  = "picture-in-picture",
    match = {
        title = "^(Picture-in-Picture|Картинка в картинке)$",
    },
    float             = true,
    pin               = true,
    keep_aspect_ratio = true,
})

hl.window_rule({
    name      = "kitty-motion",
    match     = { class = "^(kitty)$" },
    animation = "popin 92%",
    opacity   = "1.0 0.95",
})

-- Блюр для оверлеев Quickshell
hl.layer_rule({
    name  = "quickshell-blur",
    match = { namespace = "^(quickshell-launcher|quickshell-clipboard|devx-filemanager|devx-codeeditor|devx-studio|devx-studio-dock|devx-settings|devx-component-style|devx-youtube|devx-blueteeth|devx-student-companion|devx-power-console|devx-network|devx-audiomixer|devx-screentools|devx-devports|devx-hardwarelab|devx-agentdrawer|devx-devicebridge|devx-dropshelf|devx-medialab|devx-vaultlab|devx-activitypulse|devx-musicplayer|devx-overview|devx-shortcuts-dock)$" },
    blur  = true,
    ignore_alpha = 0.25,
})

-- Плавающее окно scrcpy для DeviceBridge
hl.window_rule({
    name   = "scrcpy-floating",
    match  = { class = "^(scrcpy)$" },
    float  = true,
    center = true,
})

-- YouTube mpv floating & PiP rules
hl.window_rule({
    name   = "mpv-floating",
    match  = { class = "^mpv$" },
    float  = true,
    center = true,
})

hl.window_rule({
    name              = "mpv-pip",
    match             = { class = "^mpv-pip$" },
    float             = true,
    pin               = true,
    keep_aspect_ratio = true,
    no_initial_focus  = true,
})

-------------------------------------------------------------------------
---- LEFT WINDOW CONTROLS FOR EXTERNAL WINDOWS (HYPRBARS — OPTIONAL) ----
-------------------------------------------------------------------------
-- Плагин hyprbars сейчас не установлен, поэтому блок безопасно выключен (ENABLE_HYPRBARS = false)
-- и не ломает запуск Hyprland 0.57.2.
--
-- Как включить после установки hyprbars (hyprpm add https://github.com/hyprwm/hyprland-plugins && hyprpm enable hyprbars):
--   1. Поставь ENABLE_HYPRBARS = true ниже.
--   2. Впиши нужные окна в HIDDEN_WINDOW_CONTROLS_CLASSES или HIDDEN_WINDOW_CONTROLS_TITLES,
--      чтобы 3 кнопки слева скрывались ТОЛЬКО в этих окнах (и оставались во всех остальных).
--
-- Эквивалент в классическом hyprland.conf (Hyprland >= 0.53, блочный синтаксис):
--   windowrule {
--       name = hide-controls-target-window
--       hyprbars:no_bar = true
--       match:class = ^(TARGET_WINDOW_CLASS)$
--   }
--   windowrule {
--       name = hide-controls-target-title
--       hyprbars:no_bar = true
--       match:title = ^(TARGET_WINDOW_TITLE)$
--   }
--   # Защита от двойных заголовков у CSD-окон (если сборка hyprbars поддерживает "csd"):
--   # hyprbars:no_bar = "csd"
-------------------------------------------------------------------------
local ENABLE_HYPRBARS = false

-- >>> ПРОПИШИ СЮДА class / title ОКОН, ГДЕ НУЖНО СКРЫВАТЬ КРАСНУЮ/ЖЁЛТУЮ/ЗЕЛЁНУЮ КНОПКИ СЛЕВА <<<
local HIDDEN_WINDOW_CONTROLS_CLASSES = {
    "TARGET_WINDOW_CLASS", -- <-- замени на реальный class окна (узнать: hyprctl clients | grep class)
    -- "firefox",          -- пример: добавить ещё одно окно
}
local HIDDEN_WINDOW_CONTROLS_TITLES = {
    "TARGET_WINDOW_TITLE", -- <-- опционально: скрыть по заголовку окна (match:title)
}
-- Известные CSD-приложения с собственными заголовками (защита от двойного titlebar)
local CSD_NO_BAR_CLASSES = "^(org\\.gnome\\..*|firefox|zen|chromium|google-chrome|brave-browser|org\\.telegram\\.desktop|discord|vesktop|code|code-oss|vscodium)$"

if ENABLE_HYPRBARS then
    hl.config({
        plugin = {
            hyprbars = {
                bar_height                 = 26,
                bar_color                  = "rgb(0f1014)",
                ["col.text"]               = "rgb(f2f2f5)",
                bar_text_size              = 10,
                bar_text_font              = "JetBrainsMono Nerd Font",
                bar_buttons_alignment      = "left",
                bar_part_of_window         = true,
                bar_precedence_over_border = true,
                bar_padding                = 10,
                bar_button_padding         = 7,
                -- Порядок слева направо: Красная (Закрыть), Жёлтая (Свернуть в special:minimized), Зелёная (Развернуть/Уменьшить)
                ["hyprbars-button"] = {
                    "rgb(ff3b5c), 13, ×, hyprctl dispatch closewindow address:[ADDRESS]",
                    "rgb(f5b700), 13, −, hyprctl dispatch movetoworkspacesilent special:minimized,address:[ADDRESS]",
                    "rgb(22c55e), 13, +, hyprctl dispatch fullscreen 1",
                },
            },
        },
    })

    -- Скрытие кнопок ТОЛЬКО в указанных окнах по class (Hyprland >= 0.53)
    local classList = {}
    for _, c in ipairs(HIDDEN_WINDOW_CONTROLS_CLASSES) do
        if c ~= "" and c ~= "TARGET_WINDOW_CLASS" then
            table.insert(classList, c)
        end
    end
    if #classList > 0 then
        hl.window_rule({
            name  = "hide-controls-target-window",
            match = { class = "^(" .. table.concat(classList, "|") .. ")$" },
            ["hyprbars:no_bar"] = true,
        })
    end

    -- Скрытие кнопок ТОЛЬКО в указанных окнах по title (match:title)
    local titleList = {}
    for _, t in ipairs(HIDDEN_WINDOW_CONTROLS_TITLES) do
        if t ~= "" and t ~= "TARGET_WINDOW_TITLE" then
            table.insert(titleList, t)
        end
    end
    if #titleList > 0 then
        hl.window_rule({
            name  = "hide-controls-target-title",
            match = { title = "^(" .. table.concat(titleList, "|") .. ")$" },
            ["hyprbars:no_bar"] = true,
        })
    end

    -- Защита от двойных заголовков у окон с собственными CSD-заголовками
    hl.window_rule({
        name  = "hide-controls-csd-apps",
        match = { class = CSD_NO_BAR_CLASSES },
        ["hyprbars:no_bar"] = true,
    })
end
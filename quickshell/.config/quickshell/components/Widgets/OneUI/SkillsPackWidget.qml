pragma ComponentBehavior: Bound

import QtQuick
import "../../../theme"

Item {
    id: root
    property string variant: "sk_cpp"
    property string styleMode: "auto"
    property real surfaceOpacity: 1.0
    property bool previewMode: false

    implicitWidth: 86
    implicitHeight: 86
    width: 86
    height: 86

    function isBright(c) { return (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) > 0.56 }
    readonly property color sysCard: Qt.rgba(Theme.uiCard.r, Theme.uiCard.g, Theme.uiCard.b, 1.0)
    readonly property color sysText: Qt.rgba(Theme.uiText.r, Theme.uiText.g, Theme.uiText.b, 1.0)
    readonly property color _sysAccRaw: Qt.rgba(Theme.uiAccent.r, Theme.uiAccent.g, Theme.uiAccent.b, 1.0)
    readonly property bool useDark: styleMode === "dark" || (styleMode === "auto" && !isBright(sysCard))
    readonly property color sysAcc: (!useDark && _sysAccRaw.hslLightness > 0.48)
        ? Qt.hsla(_sysAccRaw.hslHue, Math.min(1, _sysAccRaw.hslSaturation * 1.08), 0.40, 1.0)
        : _sysAccRaw
    readonly property color _bgCardRaw: styleMode === "auto" ? sysCard : (useDark ? "#1c1f26" : "#f7f8fa")
    readonly property color bgCard: root.surfaceOpacity <= 0.01 ? "transparent" : Qt.rgba(_bgCardRaw.r, _bgCardRaw.g, _bgCardRaw.b, root.surfaceOpacity)
    readonly property color fgPrimary: styleMode === "auto" ? sysText : (useDark ? "#f4f6fa" : "#15171c")

    readonly property var skillsMap: ({
        "sk_cpp":      { sym: "C++",  name: "C++",        bg: "#00599C", fg: "#ffffff" },
        "sk_python":   { sym: "Py",   name: "Python",     bg: "#263147", fg: "#ffd43b" },
        "sk_js":       { sym: "JS",   name: "JavaScript", bg: "#f7df1e", fg: "#111318" },
        "sk_html":     { sym: "5",    name: "HTML5",      bg: "#e34f26", fg: "#ffffff" },
        "sk_css":      { sym: "3",    name: "CSS3",       bg: "#1572b6", fg: "#ffffff" },
        "sk_tailwind": { sym: "≈",    name: "Tailwind",   bg: "#1e293b", fg: "#38bdf8" },
        "sk_sqlite":   { sym: "SQL",  name: "SQLite",     bg: "#0f80cc", fg: "#ffffff" },
        "sk_godot":    { sym: "GD",   name: "Godot",      bg: "#242938", fg: "#478cbf" },
        "sk_arch":     { sym: "Λ",    name: "Arch Linux", bg: "#1e2430", fg: "#1793d1" },
        "sk_linux":    { sym: "🐧",   name: "Linux",      bg: "#1f242d", fg: "#ffffff" },
        "sk_nvim":     { sym: "N",    name: "Neovim",     bg: "#1e2530", fg: "#57a143" },
        "sk_git":      { sym: "⑂",    name: "Git",        bg: "#f05032", fg: "#ffffff" },
        "sk_obsidian": { sym: "◆",    name: "Obsidian",   bg: "#1e1b2e", fg: "#a855f7" },
        "sk_ts":       { sym: "TS",   name: "TypeScript", bg: "#3178c6", fg: "#ffffff" },
        "sk_rust":     { sym: "Rs",   name: "Rust",       bg: "#1f1f1f", fg: "#dea584" },
        "sk_go":       { sym: "Go",   name: "Go",         bg: "#00add8", fg: "#ffffff" },
        "sk_c":        { sym: "C",    name: "C Lang",     bg: "#283593", fg: "#ffffff" },
        "sk_qt":       { sym: "Qt",   name: "Qt / QML",   bg: "#213829", fg: "#41cd52" },
        "sk_bash":     { sym: "$_",   name: "Bash",       bg: "#293138", fg: "#4eaa25" },
        "sk_react":    { sym: "⚛",    name: "React",      bg: "#1b2632", fg: "#61dafb" },
        "sk_next":     { sym: "N.",   name: "Next.js",    bg: "#111318", fg: "#ffffff" },
        "sk_vue":      { sym: "V",    name: "Vue.js",     bg: "#1d2d27", fg: "#42b883" },
        "sk_node":     { sym: "NJ",   name: "Node.js",    bg: "#1f2b1e", fg: "#68a063" },
        "sk_docker":   { sym: "🐳",   name: "Docker",     bg: "#0db7ed", fg: "#ffffff" },
        "sk_k8s":      { sym: "☸",    name: "Kubernetes", bg: "#326ce5", fg: "#ffffff" },
        "sk_pg":       { sym: "PG",   name: "PostgreSQL", bg: "#336791", fg: "#ffffff" },
        "sk_redis":    { sym: "Rd",   name: "Redis",      bg: "#2b1616", fg: "#dc382d" },
        "sk_hypr":     { sym: "Hy",   name: "Hyprland",   bg: "#16242b", fg: "#00d2ff" },
        "sk_wayland":  { sym: "W",    name: "Wayland",    bg: "#2b2518", fg: "#ffbc00" },
        "sk_cmake":    { sym: "CM",   name: "CMake",      bg: "#1e2736", fg: "#064f8c" },
        "sk_llvm":     { sym: "LL",   name: "LLVM",       bg: "#1e222a", fg: "#60a5fa" },
        "sk_verilog":  { sym: "HDL",  name: "Verilog",    bg: "#222938", fg: "#38bdf8" },
        "sk_matlab":   { sym: "M",    name: "MATLAB",     bg: "#2a1f1c", fg: "#e16737" },
        "sk_pytorch":  { sym: "PT",   name: "PyTorch",    bg: "#291c18", fg: "#ee4c2c" },
        "sk_tf":       { sym: "TF",   name: "TensorFlow", bg: "#2b2116", fg: "#ff6f00" },
        "sk_vite":     { sym: "⚡",   name: "Vite",       bg: "#251e38", fg: "#bd34fe" },
        "sk_svelte":   { sym: "S",    name: "Svelte",     bg: "#ff3e00", fg: "#ffffff" },
        "sk_graphql":  { sym: "◈",    name: "GraphQL",    bg: "#2b1929", fg: "#e535ab" },
        "sk_nginx":    { sym: "Nx",   name: "Nginx",      bg: "#172b1f", fg: "#009639" },
        "sk_figma":    { sym: "Fg",   name: "Figma",      bg: "#1e1e26", fg: "#f24e1e" },
        "sk_blender":  { sym: "3D",   name: "Blender",    bg: "#2b2016", fg: "#ea7600" },
        "sk_vscode":   { sym: "VS",   name: "VS Code",    bg: "#007acc", fg: "#ffffff" },
        "sk_gh":       { sym: "GH",   name: "GitHub",     bg: "#161b22", fg: "#ffffff" }
    })

    readonly property var info: skillsMap[variant] || skillsMap["sk_cpp"]

    Rectangle {
        anchors.fill: parent; radius: 22
        color: root.styleMode === "auto" ? root.bgCard : root.info.bg
        border.color: root.styleMode === "auto" ? Qt.rgba(root.sysAcc.r, root.sysAcc.g, root.sysAcc.b, 0.35) : Qt.rgba(1, 1, 1, 0.10)
        border.width: 1

        Text {
            anchors.centerIn: parent; anchors.verticalCenterOffset: -7; textFormat: Text.PlainText
            text: root.info.sym
            color: root.styleMode === "auto" ? root.sysAcc : root.info.fg
            font.pixelSize: root.info.sym.length >= 3 ? 20 : 28
            font.weight: Font.Black
        }
        Text {
            anchors.bottom: parent.bottom; anchors.bottomMargin: 8; anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width - 10; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; textFormat: Text.PlainText
            text: root.info.name
            color: root.styleMode === "auto" ? root.fgPrimary : root.info.fg
            opacity: root.styleMode === "auto" ? 0.85 : 0.92
            font.pixelSize: 9; font.weight: Font.Bold
        }
    }
}

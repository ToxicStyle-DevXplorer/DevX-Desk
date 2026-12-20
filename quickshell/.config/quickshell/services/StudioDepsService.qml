pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // =========================================================================
    // [Core Service] STUDIO DEPENDENCY PROBER (Async, Graceful Degradation)
    // Checks external CLI tools without blocking UI or breaking Quickshell.
    // =========================================================================

    property bool probed: false
    property var tools: ({
        sqlite3: false,
        python3: false,
        "7z": false,
        "7za": false,
        tar: false,
        zstd: false,
        unzip: false,
        unrar: false,
        mmdc: false,
        plantuml: false,
        dot: false,
        neato: false,
        fdp: false,
        circo: false,
        typst: false,
        latex: false,
        pdflatex: false,
        dvisvgm: false,
        "rsvg-convert": false,
        "wl-copy": false,
        file: false
    })

    function has(cmd) {
        return !!(tools && tools[cmd]);
    }

    function hasAny(cmds) {
        for (let i = 0; i < cmds.length; i++) {
            if (has(cmds[i])) return true;
        }
        return false;
    }

    function studioReady(studioId) {
        switch (studioId) {
            case "DataGrid":
            case "SchemaEditor":
                return has("python3");
            case "ArchiveStudio":
                return has("python3") && hasAny(["7z", "7za", "tar", "unzip"]);
            case "DiagramEditor":
                return hasAny(["dot", "mmdc", "plantuml"]);
            case "FormulaEditor":
                return has("typst") || (hasAny(["latex", "pdflatex"]) && has("dvisvgm"));
            case "LogicEditor":
            case "WidgetEditor":
                return true;
            default:
                return true;
        }
    }

    function engineMissingInfo(studioId, engineId) {
        if (!engineId) return missingInfo(studioId);
        if (studioId === "DiagramEditor") {
            if (engineId === "mermaid") {
                if (has("mmdc")) return { missing: false, title: "", cmd: "", note: "" };
                return {
                    missing: true,
                    title: "Движок Mermaid (mmdc) не установлен",
                    cmd: "npm i -g @mermaid-js/mermaid-cli",
                    note: "Вы можете продолжать редактировать DSL-код или переключиться на другой движок. После установки нажмите «Перепроверить»."
                };
            }
            if (engineId === "graphviz") {
                if (has("dot")) return { missing: false, title: "", cmd: "", note: "" };
                return {
                    missing: true,
                    title: "Движок Graphviz (dot/neato/fdp/circo) не установлен",
                    cmd: "sudo pacman -S graphviz",
                    note: "Самый лёгкий и быстрый движок графов (~15 МБ). DSL-текст можно редактировать и сохранять уже сейчас."
                };
            }
            if (engineId === "plantuml") {
                if (has("plantuml")) return { missing: false, title: "", cmd: "", note: "" };
                return {
                    missing: true,
                    title: "Движок PlantUML не установлен",
                    cmd: "sudo pacman -S plantuml graphviz",
                    note: "Требует JRE и Graphviz. Вы можете продолжать правку DSL или выбрать другой движок."
                };
            }
        }
        if (studioId === "FormulaEditor") {
            if (engineId === "typst") {
                if (has("typst")) return { missing: false, title: "", cmd: "", note: "" };
                return {
                    missing: true,
                    title: "Движок Typst не установлен",
                    cmd: "sudo pacman -S typst",
                    note: "Рекомендуем Typst как самый лёгкий и мгновенный рендерер формул (~30 МБ, без тяжёлого TeX Live)."
                };
            }
            if (engineId === "latex") {
                if (hasAny(["latex", "pdflatex"]) && has("dvisvgm")) return { missing: false, title: "", cmd: "", note: "" };
                return {
                    missing: true,
                    title: "Движок LaTeX + dvisvgm не установлен",
                    cmd: "sudo pacman -S typst",
                    note: "Совет: для формул проще и легче поставить Typst (sudo pacman -S typst). Для полноценного LaTeX: sudo pacman -S texlive-latex texlive-bin."
                };
            }
        }
        return missingInfo(studioId);
    }

    function missingInfo(studioId) {
        switch (studioId) {
            case "DataGrid":
            case "SchemaEditor":
                if (has("python3")) return { missing: false, title: "", cmd: "", note: "" };
                return {
                    missing: true,
                    title: "Требуется Python 3 / SQLite",
                    cmd: "sudo pacman -S python sqlite",
                    note: "Нужен для чтения и безопасного редактирования SQLite, CSV и JSON."
                };
            case "ArchiveStudio":
                if (has("python3") && hasAny(["7z", "7za", "tar", "unzip"])) {
                    return { missing: false, title: "", cmd: "", note: "" };
                }
                return {
                    missing: true,
                    title: "Не найдены утилиты архивации",
                    cmd: "sudo pacman -S 7zip tar zstd unzip unrar",
                    note: "Необходимы для просмотра, распаковки и создания архивов."
                };
            case "DiagramEditor":
                if (hasAny(["dot", "mmdc", "plantuml"])) {
                    return { missing: false, title: "", cmd: "", note: "" };
                }
                return {
                    missing: true,
                    title: "Не установлены движки рендера диаграмм",
                    cmd: "sudo pacman -S graphviz plantuml",
                    note: "Для Mermaid также доступен mermaid-cli (npm i -g @mermaid-js/mermaid-cli). После установки нажмите «Перепроверить»."
                };
            case "FormulaEditor":
                if (has("typst") || (hasAny(["latex", "pdflatex"]) && has("dvisvgm"))) {
                    return { missing: false, title: "", cmd: "", note: "" };
                }
                return {
                    missing: true,
                    title: "Не установлен рендерер формул (Typst или LaTeX)",
                    cmd: "sudo pacman -S typst",
                    note: "Typst — самый лёгкий и быстрый движок (~30 МБ). Для LaTeX: sudo pacman -S texlive-latex texlive-bin."
                };
            default:
                return { missing: false, title: "", cmd: "", note: "" };
        }
    }

    function engineBadges(studioId) {
        if (studioId === "DiagramEditor") {
            return [
                { name: "Graphviz (dot)", ok: has("dot") },
                { name: "Mermaid (mmdc)", ok: has("mmdc") },
                { name: "PlantUML", ok: has("plantuml") }
            ];
        }
        if (studioId === "FormulaEditor") {
            return [
                { name: "Typst", ok: has("typst") },
                { name: "LaTeX + dvisvgm", ok: hasAny(["latex", "pdflatex"]) && has("dvisvgm") },
                { name: "rsvg-convert", ok: has("rsvg-convert") }
            ];
        }
        if (studioId === "ArchiveStudio") {
            return [
                { name: "7z", ok: hasAny(["7z", "7za"]) },
                { name: "tar + zstd", ok: has("tar") && has("zstd") },
                { name: "unzip", ok: has("unzip") },
                { name: "unrar", ok: has("unrar") }
            ];
        }
        return [];
    }

    function refresh() {
        if (!probeProc.running) probeProc.running = true;
    }

    property Process probeProc: Process {
        command: [
            "python3", "-c",
            "import json, shutil\n" +
            "cmds = ['sqlite3','python3','7z','7za','tar','zstd','unzip','unrar','mmdc','plantuml','dot','neato','fdp','circo','typst','latex','pdflatex','dvisvgm','rsvg-convert','wl-copy','file']\n" +
            "print(json.dumps({c: bool(shutil.which(c)) for c in cmds}))"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let parsed = JSON.parse((text || "").trim() || "{}");
                    if (parsed && typeof parsed === "object") {
                        root.tools = parsed;
                        root.probed = true;
                    }
                } catch (e) {}
            }
        }
    }

    Component.onCompleted: refresh()
}

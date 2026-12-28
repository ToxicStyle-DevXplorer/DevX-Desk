.pragma library

// =========================================================================
// [Data/Lib] STUDENT COMPANION — Per-Subject Markdown Template Library
// Pure JS module: maps any subject name dynamically to a curated set of
// Obsidian Markdown templates & quick-fill micro-task generators.
// =========================================================================

var _DAY_RU = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"];
var _SLUG_RE = /[^a-z0-9а-яё]+/g;
var _SLUG_TRIM_RE = /^_+|_+$/g;
var _YAML_BS_RE = /\\/g;
var _YAML_Q_RE = /"/g;
var _YAML_NL_RE = /\r?\n/g;
var _CAT_MATH_RE = /(cal|math|алгебр|анализ|геом|мат)/;
var _CAT_PHYS_RE = /(^p1$|phys|физ|mech)/;
var _CAT_OOP_RE = /(oop|cpp|c\+\+|prog|algo|dev|код)/;
var _CAT_IT_RE = /(intro\s*it|\bit\b|\bcs\b|comp|inf|информ)/;
var _CAT_ENG_RE = /(ae1|aer|eng|ielts|writing|reading|англ)/;

function _val(vals, key, fallback) {
    if (vals && vals[key] !== undefined && vals[key] !== null) {
        var s = String(vals[key]).trim();
        if (s !== "") return s;
    }
    return fallback;
}

function _slugifyTag(value) {
    return String(value || "").toLowerCase().replace(_SLUG_RE, "_").replace(_SLUG_TRIM_RE, "");
}

function _yamlQuote(value) {
    var escaped = String(value || "").replace(_YAML_BS_RE, "\\\\").replace(_YAML_Q_RE, '\\"').replace(_YAML_NL_RE, " ");
    return '"' + escaped + '"';
}

function categoryForSubject(subjectName) {
    var s = String(subjectName || "").toLowerCase().trim();
    if (_CAT_MATH_RE.test(s)) return "math";
    if (_CAT_PHYS_RE.test(s)) return "physics";
    if (_CAT_OOP_RE.test(s)) return "oop";
    if (_CAT_IT_RE.test(s)) return "it";
    if (_CAT_ENG_RE.test(s)) return "english";
    return "general";
}

function templatesForSubject(subjectName) {
    var cat = categoryForSubject(subjectName);
    if (cat === "math") return _MATH_TEMPLATES;
    if (cat === "physics") return _PHYSICS_TEMPLATES;
    if (cat === "oop") return _OOP_TEMPLATES;
    if (cat === "it") return _IT_TEMPLATES;
    if (cat === "english") return _ENGLISH_TEMPLATES;
    return _GENERAL_TEMPLATES;
}

function renderTemplate(tpl, fieldValues) {
    if (!tpl || typeof tpl.build !== "function") return "";
    return tpl.build(fieldValues || {});
}

function buildFrontmatterPreview(cls, dateStr, noteTitle) {
    var subj = (cls && cls.subject) ? String(cls.subject).trim() : "Заметка";
    var lines = [
        "---",
        "subject: " + _yamlQuote(subj),
        "date: " + (dateStr || "")
    ];
    if (cls && cls.teacher) lines.push("professor: " + _yamlQuote(cls.teacher));
    if (cls && cls.room) lines.push("room: " + _yamlQuote(cls.room));
    if (cls && cls.type) lines.push("section: " + _yamlQuote(cls.type));
    if (cls && cls.weekday !== null && cls.weekday !== undefined) {
        var wd = Number(cls.weekday);
        if (wd >= 0 && wd < _DAY_RU.length) lines.push("day: " + _yamlQuote(_DAY_RU[wd]));
    }
    if (cls && cls.start) lines.push("time_start: " + _yamlQuote(cls.start));
    if (cls && cls.end) lines.push("time_end: " + _yamlQuote(cls.end));
    if (noteTitle && String(noteTitle).trim() !== "") {
        lines.push("title: " + _yamlQuote(String(noteTitle).trim()));
    }
    var tags = ["lecture", "university"];
    var slug = _slugifyTag(subj);
    if (slug && tags.indexOf(slug) === -1) tags.push(slug);
    lines.push("tags: [" + tags.join(", ") + "]");
    lines.push("---");
    return lines.join("\n") + "\n\n";
}

// -------------------------------------------------------------------------
// Calculus / Math
// -------------------------------------------------------------------------
var _MATH_TEMPLATES = [
    {
        id: "math_lecture",
        label: "Конспект",
        fields: [],
        build: function () {
            return "# Тема лекции\n\n"
                 + "## Определения\n- \n\n"
                 + "## Теоремы и свойства\n- \n\n"
                 + "## Примеры\n1. \n\n"
                 + "## Задачи на практику\n- [ ] \n";
        }
    },
    {
        id: "math_func",
        label: "Функция f(x)",
        fields: [
            { key: "y", label: "y", placeholder: "f(x)" },
            { key: "x", label: "x", placeholder: "x" },
            { key: "expr", label: "Выражение", placeholder: "x^2 + 2x + 1" }
        ],
        build: function (v) {
            var y = _val(v, "y", "f(x)");
            var x = _val(v, "x", "x");
            var expr = _val(v, "expr", "x^2 + 2x + 1");
            return "## Функция $" + y + "$\n\n"
                 + "$$" + y + " = " + expr + "$$\n\n"
                 + "- **Область определения $D(f)$:** \n"
                 + "- **Область значений $E(f)$:** \n"
                 + "- **Производная:** $$\\frac{d}{d" + x + "}\\left(" + expr + "\\right) = $$\n\n"
                 + "| $" + x + "$ | -2 | -1 | 0 | 1 | 2 |\n"
                 + "| --- | --- | --- | --- | --- | --- |\n"
                 + "| $" + y + "$ | | | | | |\n";
        }
    },
    {
        id: "math_matrix",
        label: "Матрица",
        fields: [
            { key: "name", label: "Имя", placeholder: "A" },
            { key: "rows", label: "Размер/эл.", placeholder: "2x2" }
        ],
        build: function (v) {
            var name = _val(v, "name", "A");
            var rowsSpec = _val(v, "rows", "2x2").toLowerCase();
            var body = "a & b \\\\ c & d";
            if (rowsSpec.indexOf("3") === 0) {
                body = "a_{11} & a_{12} & a_{13} \\\\ a_{21} & a_{22} & a_{23} \\\\ a_{31} & a_{32} & a_{33}";
            } else if (rowsSpec.indexOf(";") !== -1 || rowsSpec.indexOf(",") !== -1 || rowsSpec.indexOf(" ") !== -1 && rowsSpec.indexOf("x") === -1) {
                var parsedRows = rowsSpec.split(";").map(function (r) {
                    return r.trim().split(/[\s,]+/).filter(Boolean).join(" & ");
                }).filter(Boolean);
                if (parsedRows.length > 0) body = parsedRows.join(" \\\\ ");
            }
            return "## Матрица $" + name + "$ (" + rowsSpec + ")\n\n"
                 + "$$" + name + " = \\begin{pmatrix} " + body + " \\end{pmatrix}$$\n\n"
                 + "- **Определитель:** $\\det(" + name + ") = $\n"
                 + "- **Обратная:** $" + name + "^{-1} = $\n";
        }
    },
    {
        id: "math_deriv",
        label: "Произв. / Интеграл",
        fields: [
            { key: "expr", label: "Выражение", placeholder: "f(x)" },
            { key: "var", label: "Перем.", placeholder: "x" }
        ],
        build: function (v) {
            var expr = _val(v, "expr", "f(x)");
            var vr = _val(v, "var", "x");
            return "## Дифференцирование и интегрирование\n\n"
                 + "$$\\frac{d}{d" + vr + "}\\left[" + expr + "\\right] = $$\n\n"
                 + "$$\\int \\left(" + expr + "\\right)\\,d" + vr + " =  + C$$\n\n"
                 + "**Шаги решения:**\n1. \n";
        }
    },
    {
        id: "math_limit",
        label: "Предел",
        fields: [
            { key: "var", label: "Перем.", placeholder: "x" },
            { key: "to", label: "К чему", placeholder: "0" },
            { key: "expr", label: "Выражение", placeholder: "\\frac{\\sin x}{x}" }
        ],
        build: function (v) {
            var vr = _val(v, "var", "x");
            var to = _val(v, "to", "0");
            var expr = _val(v, "expr", "\\frac{\\sin x}{x}");
            return "## Предел\n\n"
                 + "$$\\lim_{" + vr + " \\to " + to + "} " + expr + " = $$\n\n"
                 + "- **Неопределённость:** \n"
                 + "- **Метод (Лопиталь / замена / разложение):** \n";
        }
    },
    {
        id: "math_problem",
        label: "Задача",
        fields: [],
        build: function () {
            return "## Задача\n\n"
                 + "**Дано:**\n- \n\n"
                 + "**Найти:**\n- \n\n"
                 + "**Решение:**\n1. \n\n"
                 + "**Ответ:** $\\boxed{\\phantom{x}}$\n";
        }
    }
];

// -------------------------------------------------------------------------
// Physics
// -------------------------------------------------------------------------
var _PHYSICS_TEMPLATES = [
    {
        id: "phys_lecture",
        label: "Конспект",
        fields: [],
        build: function () {
            return "# Тема (Physics)\n\n"
                 + "## Физическое явление\n- \n\n"
                 + "## Законы и формулы\n$$\n$$\n\n"
                 + "## Вывод / пояснение\n- \n";
        }
    },
    {
        id: "phys_problem",
        label: "Задача (СИ)",
        fields: [
            { key: "given", label: "Дано", placeholder: "v_0, t, a" },
            { key: "find", label: "Найти", placeholder: "S" }
        ],
        build: function (v) {
            var given = _val(v, "given", "v_0, t, a");
            var find = _val(v, "find", "S");
            return "## Задача\n\n"
                 + "| Дано | В СИ |\n| --- | --- |\n| $" + given + "$ | |\n\n"
                 + "**Найти:** $" + find + "$\n\n"
                 + "**Формулы:**\n$$" + find + " = $$\n\n"
                 + "**Расчёт:**\n- \n\n"
                 + "**Ответ:** $" + find + " = $\n";
        }
    },
    {
        id: "phys_vec",
        label: "Векторы / Оси",
        fields: [
            { key: "vec", label: "Вектор", placeholder: "\\vec{F}" },
            { key: "axes", label: "Оси", placeholder: "Ox, Oy" }
        ],
        build: function (v) {
            var vec = _val(v, "vec", "\\vec{F}");
            var axes = _val(v, "axes", "Ox, Oy");
            return "## Проекции вектора $" + vec + "$ (" + axes + ")\n\n"
                 + "- **$Ox$:** $" + vec + "_x = $\n"
                 + "- **$Oy$:** $" + vec + "_y = $\n"
                 + "- **Модуль:** $|" + vec + "| = \\sqrt{" + vec + "_x^2 + " + vec + "_y^2}$\n";
        }
    },
    {
        id: "phys_formula",
        label: "Формула",
        fields: [
            { key: "formula", label: "Формула", placeholder: "F = m \\cdot a" },
            { key: "units", label: "Единицы", placeholder: "Н = кг·м/с²" }
        ],
        build: function (v) {
            var formula = _val(v, "formula", "F = m \\cdot a");
            var units = _val(v, "units", "Н = кг·м/с²");
            return "$$\n" + formula + "\n$$\n"
                 + "- **Единицы измерения:** " + units + "\n"
                 + "- **Условия применимости:** \n";
        }
    },
    {
        id: "phys_lab",
        label: "Лабораторная",
        fields: [],
        build: function () {
            return "## Лабораторная работа\n\n"
                 + "**Цель:** \n\n"
                 + "| № | Величина 1 | Величина 2 | Результат |\n"
                 + "| --- | --- | --- | --- |\n"
                 + "| 1 | | | |\n\n"
                 + "**Погрешность:** $\\Delta = $\n\n"
                 + "**Вывод:** \n";
        }
    }
];

// -------------------------------------------------------------------------
// OOP / Programming
// -------------------------------------------------------------------------
var _OOP_TEMPLATES = [
    {
        id: "oop_lecture",
        label: "Конспект",
        fields: [],
        build: function () {
            return "# Тема (OOP)\n\n"
                 + "## Концепция\n- \n\n"
                 + "## Принципы\n- **Encapsulation:** \n- **Inheritance:** \n- **Polymorphism:** \n- **Abstraction:** \n\n"
                 + "## Замечания и частые ошибки\n- \n";
        }
    },
    {
        id: "oop_class",
        label: "Класс C++",
        fields: [
            { key: "cls", label: "Класс", placeholder: "Student" },
            { key: "fields", label: "Поля", placeholder: "string name; int age;" }
        ],
        build: function (v) {
            var cls = _val(v, "cls", "Student");
            var rawFields = _val(v, "fields", "std::string name; int age;");
            var fieldLines = rawFields.split(";").map(function (f) { return f.trim(); }).filter(Boolean).map(function (f) {
                return "    " + f + ";";
            }).join("\n");
            return "## Класс `" + cls + "`\n\n"
                 + "```cpp\n"
                 + "class " + cls + " {\n"
                 + "private:\n"
                 + (fieldLines || "    // fields") + "\n\n"
                 + "public:\n"
                 + "    " + cls + "() = default;\n"
                 + "    ~" + cls + "() = default;\n\n"
                 + "    // methods\n"
                 + "};\n"
                 + "```\n";
        }
    },
    {
        id: "oop_algo",
        label: "Код / Алгоритм",
        fields: [
            { key: "lang", label: "Язык", placeholder: "cpp" },
            { key: "topic", label: "Тема", placeholder: "Binary Search" }
        ],
        build: function (v) {
            var lang = _val(v, "lang", "cpp");
            var topic = _val(v, "topic", "Algorithm");
            return "## " + topic + "\n\n"
                 + "```" + lang + "\n// TODO: implementation\n```\n\n"
                 + "- **Time Complexity:** `O()`\n"
                 + "- **Space Complexity:** `O()`\n";
        }
    },
    {
        id: "oop_uml",
        label: "UML (Mermaid)",
        fields: [
            { key: "base", label: "База", placeholder: "Base" },
            { key: "child", label: "Потомок", placeholder: "Derived" }
        ],
        build: function (v) {
            var base = _val(v, "base", "Base");
            var child = _val(v, "child", "Derived");
            return "## UML диаграмма\n\n"
                 + "```mermaid\n"
                 + "classDiagram\n"
                 + "    " + base + " <|-- " + child + "\n"
                 + "    class " + base + " {\n"
                 + "        +method()\n"
                 + "    }\n"
                 + "    class " + child + " {\n"
                 + "        +override()\n"
                 + "    }\n"
                 + "```\n";
        }
    },
    {
        id: "oop_bug",
        label: "Баг / Разбор",
        fields: [],
        build: function () {
            return "## Разбор ошибки\n\n"
                 + "- **Проблема:** \n"
                 + "- **Причина:** \n"
                 + "- **Фикс:** \n";
        }
    }
];

// -------------------------------------------------------------------------
// Intro IT / CS
// -------------------------------------------------------------------------
var _IT_TEMPLATES = [
    {
        id: "it_lecture",
        label: "Конспект",
        fields: [],
        build: function () {
            return "# Тема (Intro IT)\n\n"
                 + "## Архитектура / идея\n- \n\n"
                 + "## Ключевые термины\n- \n\n"
                 + "## Итоги\n- \n";
        }
    },
    {
        id: "it_bases",
        label: "Системы счисления",
        fields: [
            { key: "val", label: "Число", placeholder: "42" }
        ],
        build: function (v) {
            var raw = _val(v, "val", "42");
            var num = parseInt(raw, 10);
            var bin = isNaN(num) ? "" : num.toString(2);
            var oct = isNaN(num) ? "" : num.toString(8);
            var hex = isNaN(num) ? "" : num.toString(16).toUpperCase();
            return "## Перевод числа `" + raw + "`\n\n"
                 + "| Dec (10) | Bin (2) | Oct (8) | Hex (16) |\n"
                 + "| --- | --- | --- | --- |\n"
                 + "| " + raw + " | " + (bin ? "`" + bin + "`" : "") + " | " + (oct ? "`" + oct + "`" : "") + " | " + (hex ? "`0x" + hex + "`" : "") + " |\n\n"
                 + "**Шаги перевода:**\n1. \n";
        }
    },
    {
        id: "it_logic",
        label: "Логика / Таблица",
        fields: [
            { key: "expr", label: "Выражение", placeholder: "A AND (NOT B)" }
        ],
        build: function (v) {
            var expr = _val(v, "expr", "A AND (NOT B)");
            return "## Таблица истинности: `" + expr + "`\n\n"
                 + "| A | B | Result |\n"
                 + "| --- | --- | --- |\n"
                 + "| 0 | 0 | |\n"
                 + "| 0 | 1 | |\n"
                 + "| 1 | 0 | |\n"
                 + "| 1 | 1 | |\n";
        }
    },
    {
        id: "it_flow",
        label: "Блок-схема",
        fields: [],
        build: function () {
            return "## Блок-схема\n\n"
                 + "```mermaid\n"
                 + "flowchart TD\n"
                 + "    A[Start] --> B{Condition}\n"
                 + "    B -- Yes --> C[Action]\n"
                 + "    B -- No --> D[End]\n"
                 + "```\n";
        }
    },
    {
        id: "it_glossary",
        label: "Глоссарий",
        fields: [
            { key: "term", label: "Термин", placeholder: "CPU" },
            { key: "def", label: "Определение", placeholder: "Central Processing Unit" }
        ],
        build: function (v) {
            var term = _val(v, "term", "CPU");
            var def = _val(v, "def", "Central Processing Unit");
            return "- **" + term + "** — " + def + "\n";
        }
    }
];

// -------------------------------------------------------------------------
// Academic English / Reading
// -------------------------------------------------------------------------
var _ENGLISH_TEMPLATES = [
    {
        id: "eng_lecture",
        label: "Конспект",
        fields: [],
        build: function () {
            return "# Topic\n\n"
                 + "## Main Points\n- \n\n"
                 + "## New Vocabulary\n- \n\n"
                 + "## Homework\n- [ ] \n";
        }
    },
    {
        id: "eng_vocab",
        label: "Vocabulary",
        fields: [
            { key: "word", label: "Word", placeholder: "ubiquitous" },
            { key: "meaning", label: "Meaning", placeholder: "повсеместный" }
        ],
        build: function (v) {
            var word = _val(v, "word", "ubiquitous");
            var meaning = _val(v, "meaning", "повсеместный");
            return "| Word | Meaning | Example |\n"
                 + "| --- | --- | --- |\n"
                 + "| **" + word + "** | " + meaning + " | |\n";
        }
    },
    {
        id: "eng_essay",
        label: "Essay Structure",
        fields: [
            { key: "thesis", label: "Thesis", placeholder: "Main argument..." }
        ],
        build: function (v) {
            var thesis = _val(v, "thesis", "Main argument...");
            return "## Essay Plan\n\n"
                 + "- **Hook:** \n"
                 + "- **Thesis:** " + thesis + "\n"
                 + "- **Body 1:** \n"
                 + "- **Body 2:** \n"
                 + "- **Conclusion:** \n";
        }
    },
    {
        id: "eng_reading",
        label: "Reading Summary",
        fields: [],
        build: function () {
            return "## Reading Summary\n\n"
                 + "- **Source:** \n"
                 + "- **Key Ideas:**\n  - \n"
                 + "- **Quotes:**\n  > \n"
                 + "- **Reflection:** \n";
        }
    },
    {
        id: "eng_grammar",
        label: "Grammar",
        fields: [],
        build: function () {
            return "## Grammar Rule\n\n"
                 + "- **Formula:** \n"
                 + "- **Examples:**\n  1. \n"
                 + "- **Exceptions:** \n";
        }
    }
];

// -------------------------------------------------------------------------
// General / Mental Education / PE / Any other subject
// -------------------------------------------------------------------------
var _GENERAL_TEMPLATES = [
    {
        id: "gen_lecture",
        label: "Конспект",
        fields: [],
        build: function () {
            return "# Тема занятия\n\n"
                 + "## Ключевые мысли\n- \n\n"
                 + "## Выводы\n- \n\n"
                 + "## План действий\n- [ ] \n";
        }
    },
    {
        id: "gen_case",
        label: "Кейс / Рефлексия",
        fields: [],
        build: function () {
            return "## Кейс\n\n"
                 + "- **Ситуация:** \n"
                 + "- **Анализ:** \n"
                 + "- **Вывод:** \n";
        }
    },
    {
        id: "gen_checklist",
        label: "Чек-лист",
        fields: [],
        build: function () {
            return "## Чек-лист\n\n"
                 + "- [ ] \n"
                 + "- [ ] \n"
                 + "- [ ] \n";
        }
    },
    {
        id: "gen_table",
        label: "Таблица сравнения",
        fields: [],
        build: function () {
            return "## Сравнение\n\n"
                 + "| Критерий | Вариант A | Вариант B |\n"
                 + "| --- | --- | --- |\n"
                 + "| | | |\n";
        }
    }
];

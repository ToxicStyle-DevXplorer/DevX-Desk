.pragma library

// =========================================================================
// [Lib] STUDENT COMPANION — Lightweight LaTeX to Qt RichText HTML Formatter
// Converts $...$ inline math and $$...$$ display math into crisp Unicode +
// HTML (<sup>, <sub>, italic single variables, clean fractions/roots/matrices)
// suitable for QML Text { textFormat: Text.RichText }.
// =========================================================================

var _SYMBOLS = {
    // Operators & calculus
    "\\iiint": "∭",
    "\\iint": "∬",
    "\\oint": "∮",
    "\\int": "∫",
    "\\sum": "∑",
    "\\prod": "∏",
    "\\partial": "∂",
    "\\nabla": "∇",
    "\\infty": "∞",
    // Arrows
    "\\Leftrightarrow": "⇔",
    "\\leftrightarrow": "↔",
    "\\Rightarrow": "⇒",
    "\\rightarrow": "→",
    "\\Leftarrow": "⇐",
    "\\leftarrow": "←",
    "\\implies": "⇒",
    "\\impliedby": "⇐",
    "\\mapsto": "↦",
    "\\iff": "⇔",
    "\\to": "→",
    // Relations & algebra
    "\\subseteq": "⊆",
    "\\supseteq": "⊇",
    "\\subset": "⊂",
    "\\supset": "⊃",
    "\\notin": "∉",
    "\\in": "∈",
    "\\emptyset": "∅",
    "\\varnothing": "∅",
    "\\forall": "∀",
    "\\exists": "∃",
    "\\neg": "¬",
    "\\lnot": "¬",
    "\\land": "∧",
    "\\wedge": "∧",
    "\\lor": "∨",
    "\\vee": "∨",
    "\\oplus": "⊕",
    "\\cup": "∪",
    "\\cap": "∩",
    "\\leq": "≤",
    "\\le": "≤",
    "\\geq": "≥",
    "\\ge": "≥",
    "\\neq": "≠",
    "\\ne": "≠",
    "\\approx": "≈",
    "\\equiv": "≡",
    "\\sim": "∼",
    "\\propto": "∝",
    "\\pm": "±",
    "\\mp": "∓",
    "\\times": "×",
    "\\cdot": "·",
    "\\div": "÷",
    "\\circ": "∘",
    "\\angle": "∠",
    "\\perp": "⊥",
    "\\parallel": "∥",
    "\\degree": "°",
    "\\ldots": "…",
    "\\cdots": "…",
    "\\vdots": "⋮",
    "\\ddots": "⋱",
    "\\dots": "…",
    "\\therefore": "∴",
    "\\because": "∵",
    // Greek uppercase
    "\\Gamma": "Γ",
    "\\Delta": "Δ",
    "\\Theta": "Θ",
    "\\Lambda": "Λ",
    "\\Xi": "Ξ",
    "\\Pi": "Π",
    "\\Sigma": "Σ",
    "\\Upsilon": "Υ",
    "\\Phi": "Φ",
    "\\Psi": "Ψ",
    "\\Omega": "Ω",
    // Greek lowercase
    "\\varepsilon": "ε",
    "\\vartheta": "ϑ",
    "\\varphi": "φ",
    "\\varrho": "ϱ",
    "\\varsigma": "ς",
    "\\alpha": "α",
    "\\beta": "β",
    "\\gamma": "γ",
    "\\delta": "δ",
    "\\epsilon": "ϵ",
    "\\zeta": "ζ",
    "\\eta": "η",
    "\\theta": "θ",
    "\\iota": "ι",
    "\\kappa": "κ",
    "\\lambda": "λ",
    "\\mu": "μ",
    "\\nu": "ν",
    "\\xi": "ξ",
    "\\pi": "π",
    "\\rho": "ρ",
    "\\sigma": "σ",
    "\\tau": "τ",
    "\\upsilon": "υ",
    "\\phi": "φ",
    "\\chi": "χ",
    "\\psi": "ψ",
    "\\omega": "ω",
    // Spacing & delimiters
    "\\qquad": "&nbsp;&nbsp;",
    "\\quad": "&nbsp;&nbsp;",
    "\\left": "",
    "\\right": "",
    "\\Bigg": "",
    "\\bigg": "",
    "\\Big": "",
    "\\big": "",
    "\\limits": "",
    "\\nolimits": ""
};

var _BLACKBOARD = {
    "R": "ℝ",
    "N": "ℕ",
    "Z": "ℤ",
    "Q": "ℚ",
    "C": "ℂ",
    "P": "ℙ",
    "E": "𝔼"
};

var _UPRIGHT_FUNCS = {
    "\\arcsin": "arcsin",
    "\\arccos": "arccos",
    "\\arctan": "arctan",
    "\\lim": "lim",
    "\\sin": "sin",
    "\\cos": "cos",
    "\\tan": "tan",
    "\\cot": "cot",
    "\\sec": "sec",
    "\\csc": "csc",
    "\\sinh": "sinh",
    "\\cosh": "cosh",
    "\\tanh": "tanh",
    "\\ln": "ln",
    "\\log": "log",
    "\\exp": "exp",
    "\\det": "det",
    "\\max": "max",
    "\\min": "min",
    "\\sup": "sup",
    "\\inf": "inf",
    "\\mod": "mod",
    "\\gcd": "gcd",
    "\\deg": "deg"
};

var _ACCENTS = {
    "\\vec": "\u20D7",
    "\\hat": "\u0302",
    "\\bar": "\u0304",
    "\\overline": "\u0304",
    "\\dot": "\u0307",
    "\\ddot": "\u0308",
    "\\tilde": "\u0303",
    "\\widetilde": "\u0303"
};

var _ENV_BRACKETS = {
    "pmatrix": ["(", ")"],
    "bmatrix": ["[", "]"],
    "vmatrix": ["|", "|"],
    "Vmatrix": ["‖", "‖"],
    "matrix": ["", ""],
    "cases": ["{ ", ""]
};

var _AMP_RE = /&/g;
var _LT_RE = /</g;
var _GT_RE = />/g;
var _HAS_LATEX_RE = /\$\$[\s\S]+?\$\$|(?<!\\)\$[^$\n]+\$|\\(?:frac|dfrac|tfrac|sqrt|int|sum|prod|lim|vec|alpha|beta|gamma|delta|theta|pi|sigma|omega|Delta|Sigma|Omega|cdot|times|leq|geq|neq|to|infty)/;
var _CMD_RE = /^\\[A-Za-z]+/;
var _ENTITY_RE = /&[a-zA-Z0-9#]+;/g;
var _TAG_RE = /<[^>]+>/g;
var _SIMPLE_ATOM_RE = /^[A-Za-z0-9α-ωΑ-Ω]{1,3}$/;
var _NL_RE = /\n/g;
var _RICH_CACHE = Object.create(null);
var _RICH_CACHE_KEYS = [];
var _RICH_CACHE_LIMIT = 128;

function _escapeHtml(str) {
    return String(str || "")
        .replace(_AMP_RE, "&amp;")
        .replace(_LT_RE, "&lt;")
        .replace(_GT_RE, "&gt;");
}

function hasLatex(rawText) {
    return _HAS_LATEX_RE.test(String(rawText || ""));
}

function _skipSpaces(s, idx) {
    while (idx < s.length && (s[idx] === " " || s[idx] === "\t" || s[idx] === "\n")) {
        idx++;
    }
    return idx;
}

function _readBraceArg(s, idx) {
    idx = _skipSpaces(s, idx);
    if (idx >= s.length) return { text: "", next: idx };
    if (s[idx] !== "{") {
        // Single macro or single char
        if (s[idx] === "\\") {
            var m = _CMD_RE.exec(s.slice(idx));
            if (m) return { text: m[0], next: idx + m[0].length };
            if (idx + 1 < s.length) return { text: s.slice(idx, idx + 2), next: idx + 2 };
        }
        return { text: s[idx], next: idx + 1 };
    }
    var depth = 0;
    var start = idx + 1;
    var i = idx;
    while (i < s.length) {
        if (s[i] === "\\" && i + 1 < s.length) {
            i += 2;
            continue;
        }
        if (s[i] === "{") depth++;
        else if (s[i] === "}") {
            depth--;
            if (depth === 0) {
                return { text: s.slice(start, i), next: i + 1 };
            }
        }
        i++;
    }
    return { text: s.slice(start), next: s.length };
}

function _readBracketArg(s, idx) {
    idx = _skipSpaces(s, idx);
    if (idx >= s.length || s[idx] !== "[") return null;
    var depth = 0;
    var start = idx + 1;
    var i = idx;
    while (i < s.length) {
        if (s[i] === "[") depth++;
        else if (s[i] === "]") {
            depth--;
            if (depth === 0) {
                return { text: s.slice(start, i), next: i + 1 };
            }
        }
        i++;
    }
    return null;
}

function _stripTagsLen(html) {
    return String(html || "")
        .replace(_ENTITY_RE, "X")
        .replace(_TAG_RE, "")
        .length;
}

function _isSimpleAtom(raw) {
    return _SIMPLE_ATOM_RE.test(String(raw || "").trim());
}

function _formatMatrixEnv(envName, body) {
    var br = _ENV_BRACKETS[envName] || ["(", ")"];
    var rows = String(body || "").split("\\\\");
    var formattedRows = [];
    for (var r = 0; r < rows.length; r++) {
        var rowRaw = rows[r].trim();
        if (!rowRaw) continue;
        var cols = rowRaw.split("&");
        var fCols = [];
        for (var c = 0; c < cols.length; c++) {
            fCols.push(_formatMath(cols[c].trim(), false));
        }
        formattedRows.push(fCols.join(", "));
    }
    return br[0] + formattedRows.join("; ") + br[1];
}

function _formatMath(expr, keepSpaces) {
    var s = String(expr || "");
    var out = "";
    var i = 0;
    var n = s.length;

    while (i < n) {
        var ch = s[i];

        // Escaped / LaTeX command
        if (ch === "\\") {
            if (i + 1 >= n) { i++; continue; }
            var nxt = s[i + 1];

            // Single-char escapes
            if (nxt === "{" || nxt === "}" || nxt === "%" || nxt === "_" || nxt === "$" || nxt === "&" || nxt === "#") {
                out += _escapeHtml(nxt);
                i += 2;
                continue;
            }
            if (nxt === "|") { out += "‖"; i += 2; continue; }
            if (nxt === "," || nxt === ":" || nxt === ";" || nxt === " ") { out += " "; i += 2; continue; }
            if (nxt === "!") { i += 2; continue; }
            if (nxt === "\\") { out += "<br/>"; i += 2; continue; }

            var mCmd = _CMD_RE.exec(s.slice(i));
            if (!mCmd) {
                out += _escapeHtml(nxt);
                i += 2;
                continue;
            }
            var cmd = mCmd[0];
            i += cmd.length;

            // \begin{env} ... \end{env}
            if (cmd === "\\begin") {
                var envArg = _readBraceArg(s, i);
                var envName = envArg.text.trim();
                var endToken = "\\end{" + envName + "}";
                var endIdx = s.indexOf(endToken, envArg.next);
                if (endIdx !== -1) {
                    var envBody = s.slice(envArg.next, endIdx);
                    out += _formatMatrixEnv(envName, envBody);
                    i = endIdx + endToken.length;
                    continue;
                }
                i = envArg.next;
                continue;
            }
            if (cmd === "\\end") {
                var skipEnd = _readBraceArg(s, i);
                i = skipEnd.next;
                continue;
            }

            // Fractions
            if (cmd === "\\frac" || cmd === "\\dfrac" || cmd === "\\tfrac") {
                var numArg = _readBraceArg(s, i);
                var denArg = _readBraceArg(s, numArg.next);
                var numHtml = _formatMath(numArg.text, false);
                var denHtml = _formatMath(denArg.text, false);
                if (_stripTagsLen(numHtml) <= 3 && _stripTagsLen(denHtml) <= 3) {
                    out += "<sup>" + numHtml + "</sup>&#8260;<sub>" + denHtml + "</sub>";
                } else {
                    var nWrap = (_isSimpleAtom(numArg.text) || _stripTagsLen(numHtml) <= 4) ? numHtml : ("(" + numHtml + ")");
                    var dWrap = (_isSimpleAtom(denArg.text) || _stripTagsLen(denHtml) <= 4) ? denHtml : ("(" + denHtml + ")");
                    out += nWrap + " / " + dWrap;
                }
                i = denArg.next;
                continue;
            }

            // Roots
            if (cmd === "\\sqrt") {
                var optRoot = _readBracketArg(s, i);
                var radArg = _readBraceArg(s, optRoot ? optRoot.next : i);
                var radHtml = _formatMath(radArg.text, false);
                var prefix = optRoot ? ("<sup>" + _formatMath(optRoot.text, false) + "</sup>") : "";
                if (_isSimpleAtom(radArg.text) || _stripTagsLen(radHtml) <= 2) {
                    out += prefix + "√" + radHtml;
                } else {
                    out += prefix + "√(" + radHtml + ")";
                }
                i = radArg.next;
                continue;
            }

            // Text / upright wrappers
            if (cmd === "\\text" || cmd === "\\mathrm" || cmd === "\\operatorname" || cmd === "\\textrm") {
                var tArg = _readBraceArg(s, i);
                out += _escapeHtml(tArg.text);
                i = tArg.next;
                continue;
            }
            if (cmd === "\\textbf" || cmd === "\\mathbf") {
                var bArg = _readBraceArg(s, i);
                out += "<b>" + _formatMath(bArg.text, true) + "</b>";
                i = bArg.next;
                continue;
            }
            if (cmd === "\\mathbb") {
                var bbArg = _readBraceArg(s, i);
                var bbKey = bbArg.text.trim();
                out += _BLACKBOARD[bbKey] ? _BLACKBOARD[bbKey] : _escapeHtml(bbKey);
                i = bbArg.next;
                continue;
            }
            if (cmd === "\\boxed") {
                var boxArg = _readBraceArg(s, i);
                out += "[ " + _formatMath(boxArg.text, false) + " ]";
                i = boxArg.next;
                continue;
            }
            if (cmd === "\\phantom") {
                var pArg = _readBraceArg(s, i);
                out += "&nbsp;";
                i = pArg.next;
                continue;
            }

            // Accents (\vec, \hat, \bar, \dot, \tilde...)
            if (_ACCENTS[cmd]) {
                var aArg = _readBraceArg(s, i);
                var aHtml = _formatMath(aArg.text, false);
                out += aHtml + _ACCENTS[cmd];
                i = aArg.next;
                continue;
            }

            // Upright math functions
            if (_UPRIGHT_FUNCS[cmd]) {
                out += _UPRIGHT_FUNCS[cmd];
                continue;
            }

            // Symbols table
            if (_SYMBOLS[cmd] !== undefined) {
                out += _SYMBOLS[cmd];
                continue;
            }

            // Unknown macro fallback: strip leading backslash cleanly
            out += _escapeHtml(cmd.slice(1));
            continue;
        }

        // Grouping braces
        if (ch === "{") {
            var grp = _readBraceArg(s, i);
            out += _formatMath(grp.text, keepSpaces);
            i = grp.next;
            continue;
        }
        if (ch === "}") {
            i++;
            continue;
        }

        // Superscript
        if (ch === "^") {
            var supArg = _readBraceArg(s, i + 1);
            var supRaw = supArg.text.trim();
            if (supRaw === "\\circ") {
                out += "°";
            } else {
                out += "<sup>" + _formatMath(supArg.text, false) + "</sup>";
            }
            i = supArg.next;
            continue;
        }

        // Subscript
        if (ch === "_") {
            var subArg = _readBraceArg(s, i + 1);
            out += "<sub>" + _formatMath(subArg.text, false) + "</sub>";
            i = subArg.next;
            continue;
        }

        // Prime
        if (ch === "'") {
            out += "′";
            i++;
            continue;
        }

        // ASCII letters: keep words upright, italicize single math variables & dx/dt differentials
        if ((ch >= "A" && ch <= "Z") || (ch >= "a" && ch <= "z")) {
            var startW = i;
            while (i < n && ((s[i] >= "A" && s[i] <= "Z") || (s[i] >= "a" && s[i] <= "z"))) {
                i++;
            }
            var word = s.slice(startW, i);
            if (word.length === 1) {
                out += "<i>" + word + "</i>";
            } else if (word.length === 2 && word[0] === "d" && (word[1] >= "a" && word[1] <= "z")) {
                out += "d<i>" + word[1] + "</i>";
            } else {
                out += word;
            }
            continue;
        }

        // Spaces
        if (ch === " " || ch === "\t" || ch === "\n") {
            if (keepSpaces) out += " ";
            else if (out.length > 0 && out[out.length - 1] !== " ") out += " ";
            i = _skipSpaces(s, i);
            continue;
        }

        // Unary minus / subtraction looks nicer as proper minus sign
        if (ch === "-") {
            out += "−";
            i++;
            continue;
        }

        out += _escapeHtml(ch);
        i++;
    }

    return out.trim();
}

function _formatPlainSegment(seg, dimHex) {
    var s = String(seg || "");
    var parts = s.split("`");
    var out = "";
    for (var i = 0; i < parts.length; i++) {
        var chunk = _escapeHtml(parts[i]);
        if (i % 2 === 1 && parts.length > 1) {
            var style = "font-family:'JetBrainsMono Nerd Font';";
            if (dimHex) style += " color:" + dimHex + ";";
            out += '<span style="' + style + '">' + chunk + "</span>";
        } else {
            out += chunk;
        }
    }
    return out.replace(_NL_RE, "<br/>");
}

function _cachePut(k, val) {
    if (_RICH_CACHE[k] === undefined) {
        if (_RICH_CACHE_KEYS.length >= _RICH_CACHE_LIMIT) {
            var old = _RICH_CACHE_KEYS.shift();
            delete _RICH_CACHE[old];
        }
        _RICH_CACHE_KEYS.push(k);
    }
    _RICH_CACHE[k] = val;
    return val;
}

function toRichHtml(rawText, accentHex, dimHex) {
    var input = String(rawText || "");
    if (!input) return "";

    var cacheKey = (accentHex || "") + "|" + (dimHex || "") + "|" + input;
    var cached = _RICH_CACHE[cacheKey];
    if (cached !== undefined) return cached;

    var trimmedAll = input.trim();
    var isOnlyDisplay = trimmedAll.startsWith("$$") && trimmedAll.endsWith("$$") && trimmedAll.indexOf("$$", 2) === trimmedAll.length - 2;
    if (isOnlyDisplay) {
        var innerOnly = trimmedAll.slice(2, trimmedAll.length - 2).trim();
        var dispStyle = "font-size:116%;";
        if (accentHex) dispStyle += " color:" + accentHex + ";";
        return _cachePut(cacheKey, '<span style="' + dispStyle + '">' + _formatMath(innerOnly, false) + "</span>");
    }

    var out = "";
    var i = 0;
    var n = input.length;
    var plainBuf = "";

    function flushPlain() {
        if (plainBuf.length > 0) {
            out += _formatPlainSegment(plainBuf, dimHex);
            plainBuf = "";
        }
    }

    while (i < n) {
        // Escaped dollar
        if (input[i] === "\\" && i + 1 < n && input[i + 1] === "$") {
            plainBuf += "$";
            i += 2;
            continue;
        }

        // Display math $$...$$
        if (input[i] === "$" && i + 1 < n && input[i + 1] === "$") {
            var closeDisp = input.indexOf("$$", i + 2);
            if (closeDisp !== -1) {
                flushPlain();
                var dExpr = input.slice(i + 2, closeDisp).trim();
                var dStyle = "font-size:114%;";
                if (out.length > 0 && !out.endsWith("<br/>")) out += "<br/>";
                out += '<span style="' + dStyle + '">' + _formatMath(dExpr, false) + "</span>";
                i = closeDisp + 2;
                if (i < n && input[i] !== "\n") out += "<br/>";
                continue;
            }
        }

        // Inline math $...$
        if (input[i] === "$") {
            var closeIn = -1;
            for (var k = i + 1; k < n; k++) {
                if (input[k] === "\n") break;
                if (input[k] === "$" && input[k - 1] !== "\\") {
                    closeIn = k;
                    break;
                }
            }
            if (closeIn !== -1 && closeIn > i + 1) {
                flushPlain();
                var iExpr = input.slice(i + 1, closeIn);
                out += _formatMath(iExpr, false);
                i = closeIn + 1;
                continue;
            }
        }

        plainBuf += input[i];
        i++;
    }
    flushPlain();
    return _cachePut(cacheKey, out);
}

.pragma library

const RAD_TO_DEG = 180.0 / Math.PI;
const INV_255 = 1.0 / 255.0;

function clamp(v, lo, hi) {
    return Math.max(lo, Math.min(hi, v));
}

function _hexNibble(c) {
    if (c >= 48 && c <= 57) return c - 48;
    if (c >= 65 && c <= 70) return c - 55;
    if (c >= 97 && c <= 102) return c - 87;
    return -1;
}

function parseHex(hex) {
    if (!hex) return null;
    const s = String(hex).trim();
    const off = (s.length > 0 && s.charCodeAt(0) === 35) ? 1 : 0;
    if (s.length - off !== 6) return null;

    const r1 = _hexNibble(s.charCodeAt(off));
    const r2 = _hexNibble(s.charCodeAt(off + 1));
    const g1 = _hexNibble(s.charCodeAt(off + 2));
    const g2 = _hexNibble(s.charCodeAt(off + 3));
    const b1 = _hexNibble(s.charCodeAt(off + 4));
    const b2 = _hexNibble(s.charCodeAt(off + 5));
    if ((r1 | r2 | g1 | g2 | b1 | b2) < 0) return null;

    return {
        r: (r1 << 4) | r2,
        g: (g1 << 4) | g2,
        b: (b1 << 4) | b2
    };
}

function srgbToLinear(c) {
    const s = c * INV_255;
    return s <= 0.04045 ? (s / 12.92) : Math.pow((s + 0.055) / 1.055, 2.4);
}

function _formatOklchFromRgb(rgb) {
    const r = srgbToLinear(rgb.r);
    const g = srgbToLinear(rgb.g);
    const b = srgbToLinear(rgb.b);

    const l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b;
    const m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b;
    const s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b;

    const l_ = Math.cbrt(l);
    const m_ = Math.cbrt(m);
    const s_ = Math.cbrt(s);

    const L = 0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_;
    const a = 1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_;
    const bv = 0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_;

    const C = Math.sqrt(a * a + bv * bv);
    let H = Math.atan2(bv, a) * RAD_TO_DEG;
    if (H < 0) H += 360.0;

    return "oklch(" + (L * 100.0).toFixed(1) + "% " + C.toFixed(3) + " " + (C < 0.0005 ? "0.0" : H.toFixed(1)) + ")";
}

function analyzeHex(hex) {
    const cleanHex = String(hex || "#000000").trim().toUpperCase();
    const rgb = parseHex(cleanHex);
    if (!rgb) {
        return {
            hex: cleanHex,
            rgb: "rgb(0, 0, 0)",
            oklch: "oklch(0% 0 0)",
            isLight: false
        };
    }
    return {
        hex: cleanHex.charCodeAt(0) === 35 ? cleanHex : ("#" + cleanHex),
        rgb: "rgb(" + rgb.r + ", " + rgb.g + ", " + rgb.b + ")",
        oklch: _formatOklchFromRgb(rgb),
        isLight: (0.299 * rgb.r + 0.587 * rgb.g + 0.114 * rgb.b) > 155
    };
}

function formatRgb(hex) {
    const rgb = parseHex(hex);
    if (!rgb) return "rgb(0, 0, 0)";
    return "rgb(" + rgb.r + ", " + rgb.g + ", " + rgb.b + ")";
}

function formatOklch(hex) {
    const rgb = parseHex(hex);
    if (!rgb) return "oklch(0% 0 0)";
    return _formatOklchFromRgb(rgb);
}

function isLightColor(hex) {
    const rgb = parseHex(hex);
    if (!rgb) return false;
    return (0.299 * rgb.r + 0.587 * rgb.g + 0.114 * rgb.b) > 155;
}

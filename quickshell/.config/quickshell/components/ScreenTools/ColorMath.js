.pragma library

function clamp(v, lo, hi) {
    return Math.max(lo, Math.min(hi, v));
}

function parseHex(hex) {
    const clean = String(hex || "").trim().replace(/^#/, "");
    if (!/^[0-9a-fA-F]{6}$/.test(clean)) return null;
    return {
        r: parseInt(clean.slice(0, 2), 16),
        g: parseInt(clean.slice(2, 4), 16),
        b: parseInt(clean.slice(4, 6), 16)
    };
}

function formatRgb(hex) {
    const rgb = parseHex(hex);
    if (!rgb) return "rgb(0, 0, 0)";
    return "rgb(" + rgb.r + ", " + rgb.g + ", " + rgb.b + ")";
}

function srgbToLinear(c) {
    const s = c / 255.0;
    return s <= 0.04045 ? (s / 12.92) : Math.pow((s + 0.055) / 1.055, 2.4);
}

// Accurate sRGB -> linear RGB -> LMS -> OKLab -> OKLCH conversion
function formatOklch(hex) {
    const rgb = parseHex(hex);
    if (!rgb) return "oklch(0% 0 0)";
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
    let H = Math.atan2(bv, a) * (180.0 / Math.PI);
    if (H < 0) H += 360.0;

    return "oklch(" + (L * 100.0).toFixed(1) + "% " + C.toFixed(3) + " " + (C < 0.0005 ? "0.0" : H.toFixed(1)) + ")";
}

function isLightColor(hex) {
    const rgb = parseHex(hex);
    if (!rgb) return false;
    return (0.299 * rgb.r + 0.587 * rgb.g + 0.114 * rgb.b) > 155;
}

.pragma library
// Usage estimates from the history the status line script writes. Pure functions (tested in test-usage.js).

// Lines of usage.jsonl -> array of {t, h5, r5, d7, r7}, oldest first.
function parse(text) {
    var out = [];
    text.split("\n").forEach(function (l) {
        try { var o = JSON.parse(l); if (o && o.t) out.push(o); } catch (e) {}
    });
    return out;
}

function dur(s) {
    s = Math.max(0, Math.round(s));
    if (s < 3600) return Math.max(1, Math.round(s / 60)) + "m";
    if (s < 86400) return Math.floor(s / 3600) + "h" + Math.floor(s % 3600 / 60) + "m";
    return Math.floor(s / 86400) + "d" + Math.floor(s % 86400 / 3600) + "h";
}

// One bar. key "h5"/"d7", rkey its reset field, win = burn-rate window in seconds.
// Returns {p, reset, eta} where eta is "full", "ok" (lasts until reset), "—" (not climbing / no data) or a duration.
function bar(hist, key, rkey, win, now) {
    var cur = hist.length ? hist[hist.length - 1] : null;
    if (!cur || typeof cur[key] !== "number") return { p: 0, reset: 0, eta: "—" };
    var p = cur[key], reset = cur[rkey] || 0;
    if (reset && now >= reset) return { p: 0, reset: 0, eta: "—" };   // window already reset since last reading
    if (p >= 100) return { p: 100, reset: reset, eta: "full" };

    // Baseline = usage at the start of the window: last sample before it, or the first one in this reset period.
    var base = null;
    for (var i = hist.length - 1; i >= 0; i--) {
        var s = hist[i];
        if (typeof s[key] !== "number" || Math.abs((s[rkey] || 0) - reset) > 120) break;   // previous period
        base = s;
        if (s.t <= now - win) break;
    }
    var elapsed = now - Math.max(base.t, now - win);
    var rate = elapsed >= 60 ? (p - base[key]) / elapsed : 0;   // % per second
    if (rate <= 0) return { p: p, reset: reset, eta: "—" };
    var left = (100 - p) / rate;
    return { p: p, reset: reset, eta: reset && now + left >= reset ? "ok" : dur(left) };
}

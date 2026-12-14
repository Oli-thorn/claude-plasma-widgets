// Self-check for usage.js:  node usage-plasmoid/test-usage.js
const fs = require("fs"), assert = require("assert");
const U = {};
new Function("exports", fs.readFileSync(__dirname + "/contents/ui/usage.js", "utf8")
  .replace(".pragma library", "") + "\nexports.parse=parse; exports.bar=bar; exports.dur=dur;")(U);

const now = 100000, R = now + 4 * 3600;   // resets in 4h
const s = (t, h5, r5 = R) => ({ t, h5, r5 });

assert.equal(U.bar([], "h5", "r5", 1800, now).eta, "—");
assert.equal(U.bar([s(now - 100, 100)], "h5", "r5", 1800, now).eta, "full");
// 10% over the last 30 min, at 50% -> 50% left -> 2.5h, before the 4h reset
assert.equal(U.bar([s(now - 3600, 40), s(now - 10, 50)], "h5", "r5", 1800, now).eta, "2h30m");
// slow: 1% in 30 min -> runs out long after reset
assert.equal(U.bar([s(now - 3600, 49), s(now - 10, 50)], "h5", "r5", 1800, now).eta, "ok");
// flat
assert.equal(U.bar([s(now - 3600, 50)], "h5", "r5", 1800, now).eta, "—");
// previous period's samples are ignored: new period started 10 min ago at 0
assert.equal(U.bar([s(now - 3600, 90, now - 700), s(now - 600, 0), s(now - 10, 20)], "h5", "r5", 1800, now).eta, "40m");
// reading is from a period that has already reset
assert.deepEqual(U.bar([s(now - 9000, 70, now - 5)], "h5", "r5", 1800, now), { p: 0, reset: 0, eta: "—" });
assert.equal(U.parse('{"t":1,"h5":2}\ngarbage\n\n').length, 1);
console.log("ok");

.pragma library
// 14x10 pixel crab. "O" = body, "." = transparent (eyes are holes).

var W = 14, H = 10;

var N = "..............", HEAD = "...OOOOOOOO...", EYES = "...O.OOOO.O...",
    BLNK = "...OOOOOOOO...", BODY = "...OOOOOOOO...", ARMS = ".OOOOOOOOOOOO.",
    LEGS = "...O.O..O.O...";

var frames = {
    rest:   [N, N, HEAD, EYES, BODY, ARMS, BODY, LEGS, LEGS, N],
    blink:  [N, N, HEAD, BLNK, BODY, ARMS, BODY, LEGS, LEGS, N],
    bob:    [N, N, N, HEAD, EYES, BODY, ARMS, BODY, LEGS, N],
    work1:  [N, N, HEAD, EYES, ".OOOOOOOOOO...", "...OOOOOOOOOO.", BODY, LEGS, "...O....O.....", N],
    work2:  [N, N, HEAD, EYES, "...OOOOOOOOOO.", ".OOOOOOOOOO...", BODY, LEGS, ".....O....O...", N],
    wave1:  [N, ".O..........O.", ".O.OOOOOOOO.O.", ".O.O.OOOO.O.O.", ".OOOOOOOOOOOO.", BODY, BODY, LEGS, LEGS, N],
    wave2:  [".O..........O.", ".O.OOOOOOOO.O.", ".O.O.OOOO.O.O.", ".OOOOOOOOOOOO.", BODY, BODY, LEGS, "..O..O..O..O..", N, N],
    crouch: [N, N, N, HEAD, EYES, BODY, ARMS, BODY, LEGS, N],
    hop:    [N, HEAD, EYES, BODY, ARMS, BODY, "..O.O....O.O..", "..O........O..", N, N],

    // ---- death ----
    twitch: [N, "..O.O....O.O..", "...O.O..O.O...", BODY, ARMS, BODY, EYES, HEAD, N, N],
    splat1: ["..O.......O...", "O...O..O....O.", "...OO.OO.O....", ".O.OOOOOOOO.O.", "..OOOOOOOOOO..",
             ".O.OOOOOOOO..O", "...OO.O.OO....", "O..O...O...O..", "....O.....O..O", "O.....O......."],
    splat2: ["O............O", "......O.......", "..O.........O.", N, "....O..O......", "......O...O...",
             ".O..O.OO.O....", "...OOOOOOOO.O.", "O.OOOOOOOOOO..", "....O..O.....O"],
    puddle: [N, N, N, N, N, N, N, "....O....O....", "..OOOOOOOOOO..", ".OOOOOOOOOOOO."],
    ghost1: [N, N, N, N, ".....OOOO.....", "....OO.O.O....", "....OOOOOO....", "....O.OO.O....", "..OOOOOOOOOO..", ".OOOOOOOOOOOO."],
    ghost2: [N, ".....OOOO.....", "....OO.O.O....", "....OOOOOO....", "....O.OO.O....", N, N, N, "..OOOOOOOOOO..", ".OOOOOOOOOOOO."],
    ghost3: ["....OO.O.O....", "....OOOOOO....", ".....O..O.....", N, N, N, N, N, "..OOOOOOOOOO..", ".OOOOOOOOOOOO."],
    tomb:   [".....OOOO.....", "....OOOOOO....", "....OOO.OO....", "....OO...O....", "....OOO.OO....",
             "....OOO.OO....", "....OOOOOO....", "....OOOOOO....", "..OOOOOOOOOO..", N],

    // ---- rare idle gags ----
    sleep1: [N, "............O.", N, N, HEAD, BLNK, BODY, ARMS, BODY, LEGS],
    sleep2: ["............O.", "...........O..", N, N, HEAD, BLNK, BODY, ARMS, BODY, LEGS],
    sleep3: ["...........O..", N, N, N, HEAD, BLNK, BODY, ARMS, BODY, LEGS],
    pinch:  ["O.O........O.O", ".O..........O.", ".O.OOOOOOOO.O.", ".O.O.OOOO.O.O.", ".OOOOOOOOOOOO.", BODY, BODY, LEGS, LEGS, N]
};

// Moved copy of a frame (dx: + right, dy: + down); pixels pushed off the edge are dropped.
function sh(f, dx, dy) {
    var rows = frames[f].map(function (r) {
        return dx >= 0 ? (N.slice(0, dx) + r).slice(0, W) : (r + N.slice(0, -dx)).slice(-dx);
    });
    for (var i = 0; i < Math.abs(dy); i++) dy > 0 ? (rows.pop(), rows.unshift(N)) : (rows.shift(), rows.push(N));
    return rows;
}
frames.flip = sh("twitch", 0, 0);   // belly-up, legs straight
frames.flip[1] = LEGS; frames.flip[2] = LEGS;
frames.danceL = sh("wave1", -1, 0); frames.danceR = sh("wave1", 1, 0);
frames.danceL2 = sh("wave2", -1, 0); frames.danceR2 = sh("wave2", 1, 0);
frames.sink1 = sh("rest", 0, 2); frames.sink2 = sh("rest", 0, 4); frames.sink3 = sh("blink", 0, 6);
frames.peek = sh("rest", 0, 6);   // just the eyes poking out
[-1, -2, -3, -2, -1, 0, 1, 2, 3, 2, 1].forEach(function (dx, i) { frames["walk" + i] = sh(i % 2 ? "work1" : "work2", dx, 0); });

// Per state: frame sequence + ms per frame.
var anims = {
    idle:    { ms: 350, seq: ["rest", "rest", "rest", "rest", "rest", "rest", "blink", "rest", "rest", "rest",
                              "bob", "rest", "bob", "rest", "rest", "rest", "rest", "blink", "rest", "blink"] },
    working: { ms: 140, seq: ["work1", "work2"] },
    testing: { ms: 140, seq: ["work1", "work2"] },
    input:   { ms: 260, seq: ["wave1", "wave2"] },
    done:    { ms: 180, seq: ["rest", "crouch", "hop", "hop", "crouch", "rest", "rest", "rest", "rest", "rest",
                              "rest", "rest", "rest", "rest", "rest"] },
    offline: { ms: 1000, seq: ["blink"] },
    // plays once (holds the last frame) when a session's terminal closes
    dead:    { ms: 170, once: true, seq: ["wave1", "hop", "flip", "twitch", "flip", "twitch", "flip", "flip",
                                          "splat1", "splat2", "puddle", "puddle", "ghost1", "ghost2", "ghost3",
                                          "puddle", "tomb"] }
};

// Rare one-off gags for idle crabs.
var specials = {
    dance:   { ms: 160, seq: ["danceL", "danceL2", "danceR", "danceR2", "danceL", "danceL2", "danceR", "danceR2", "hop", "rest"] },
    nap:     { ms: 400, seq: ["blink", "sleep1", "sleep2", "sleep3", "sleep1", "sleep2", "sleep3", "sleep1", "sleep2", "sleep3", "rest"] },
    dig:     { ms: 200, seq: ["crouch", "sink1", "sink2", "sink3", "peek", "sink3", "peek", "peek", "sink3", "sink2", "sink1", "hop", "rest"] },
    scuttle: { ms: 110, seq: ["walk0", "walk1", "walk2", "walk3", "walk4", "walk5", "walk6", "walk7", "walk8", "walk9", "walk10", "rest"] },
    pinch:   { ms: 150, seq: ["wave1", "pinch", "wave1", "pinch", "wave1", "pinch", "rest"] }
};
function pickSpecial() { var k = Object.keys(specials); return k[Math.floor(Math.random() * k.length)]; }

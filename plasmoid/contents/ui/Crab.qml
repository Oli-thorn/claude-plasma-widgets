import QtQuick
import "sprite.js" as Sprite

// Pixel crab. Size it by height; width follows the 14:10 grid with whole-pixel scaling.
Canvas {
    id: crab
    property string mood: "idle"          // idle | working | testing | input | done | offline | dead
    property color color: "#D97757"
    property int px: Math.max(1, Math.floor(height / Sprite.H))
    property int step: 0
    property string special: ""           // a rare gag currently playing (Sprite.specials key)

    implicitWidth: Sprite.W * px
    implicitHeight: Sprite.H * px
    opacity: mood === "offline" ? 0.45 : 1
    renderStrategy: Canvas.Cooperative

    readonly property var anim: special ? Sprite.specials[special] : (Sprite.anims[mood] || Sprite.anims.idle)
    readonly property string frame: anim.seq[step % anim.seq.length]

    onMoodChanged: { special = ""; step = 0 }
    onFrameChanged: requestPaint()
    onPxChanged: requestPaint()
    onColorChanged: requestPaint()
    onWidthChanged: requestPaint()

    Timer {
        interval: crab.anim.ms
        running: crab.visible && crab.anim.seq.length > 1 && !(crab.anim.once && crab.step >= crab.anim.seq.length - 1)
        repeat: true
        onTriggered: {
            if (crab.special && crab.step >= crab.anim.seq.length - 1) { crab.step = 0; crab.special = ""; }
            else crab.step++;
        }
    }

    // Every 25–75 s a crab that isn't busy does something silly.
    Timer {
        interval: 25000 + Math.random() * 50000
        running: crab.visible && ["idle", "done", "offline"].indexOf(crab.mood) >= 0 && !crab.special
        onTriggered: {
            interval = 25000 + Math.random() * 50000;
            crab.step = 0;
            crab.special = Sprite.pickSpecial();
        }
    }

    onPaint: {
        var ctx = getContext("2d");
        ctx.clearRect(0, 0, width, height);
        ctx.fillStyle = crab.color;
        var rows = Sprite.frames[frame];
        // center the grid in whatever box we were given
        var ox = Math.floor((width - Sprite.W * px) / 2), oy = Math.floor((height - Sprite.H * px) / 2);
        for (var y = 0; y < rows.length; y++)
            for (var x = 0; x < rows[y].length; x++)
                if (rows[y][x] === "O")
                    ctx.fillRect(ox + x * px, oy + y * px, px, px);
    }
}

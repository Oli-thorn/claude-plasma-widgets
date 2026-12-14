.pragma library

var verbs = [
    "Overthinking", "Consulting the rubber duck", "Bribing the compiler", "Reticulating semicolons",
    "Arguing with the linter", "Googling it (allegedly)", "Pretending to understand regex", "Herding pointers",
    "Sacrificing a stack frame", "Blaming DNS", "Unscrambling spaghetti", "Negotiating with dependencies",
    "Turning it off and on again", "Summoning the 10x engineer", "Asking the crab", "Nodding thoughtfully",
    "Vibing aggressively", "Reading the docs (finally)", "Untangling yarn", "Feeding the hamsters",
    "Counting to infinity (twice)", "Inventing new bugs", "Polishing pixels", "Panicking quietly",
    "Rubbing two bits together", "Dividing by zero carefully", "Whispering to the kernel",
    "Gaslighting the type checker", "Rewriting it in Rust (mentally)", "Staring into the void pointer",
    "Bargaining with the garbage collector", "Adding more cowbell", "Shaving a yak", "Defrosting the cache",
    "Tightening loose threads", "Promising it works on my machine", "Sweeping bugs under the rug",
    "Pondering the orb", "Consulting ancient Stack Overflow scrolls", "Doing crab things",
    "Scuttling sideways", "Sharpening the claws", "Juggling semicolons", "Microwaving the CPU",
    "Waking up the intern", "Hiding from merge conflicts", "Calibrating the vibes", "Feeding the off-by-one",
    "Teaching the bits to dance", "Overclocking the hamster wheel", "Inflating the buffer",
    "Refactoring the refactor", "Petting the server", "Untying the knotted closures",
    "Spinning up the spinner", "Ignoring the warnings", "Writing tests (lol)", "Organizing the chaos",
    "Assembling the bits", "Tasting the code", "Squinting at the stack trace", "Negotiating with the borrow checker"
];

var last = -1;
function pick() {
    var i;
    do { i = Math.floor(Math.random() * verbs.length); } while (i === last && verbs.length > 1);
    last = i;
    return verbs[i] + "…";
}

.pragma library

var housing = "#211e18";
var background = "#101011";
var host = "#ffc348";
var ink = "#6eeaff";
var paper = "#ffeac1";
var muted = "#d4c7b2";
var edge = "#655233";
var warning = "#ffb44b";
var danger = "#ff5865";
var violet = "#c3a0ff";

var daemonColors = [ink, "#bbacff", "#ff82c9"];
var deckGround = "#090f1f";
var terminal = {
    base: "#070d19",
    shade: "#121e33",
    rule: "#445475",
    dim: "#93afc5",
    text: "#e1f4ff"
};

var mono = "Session Stack Mono";
var display = "Chakra Petch";
var pixel = "Silkscreen";
var marker = "Permanent Marker";

// Blend two colours (either #rrggbb strings or Qt colour objects) by amount in [0, 1].
function tint(from, to, amount) {
    const a = typeof from === "string" ? parseHex(from) : from;
    const b = typeof to === "string" ? parseHex(to) : to;
    const red = Math.round((a.r * (1 - amount) + b.r * amount) * 255);
    const green = Math.round((a.g * (1 - amount) + b.g * amount) * 255);
    const blue = Math.round((a.b * (1 - amount) + b.b * amount) * 255);
    return "#"
        + red.toString(16).padStart(2, "0")
        + green.toString(16).padStart(2, "0")
        + blue.toString(16).padStart(2, "0");
}

function parseHex(hex) {
    return {
        r: parseInt(hex.slice(1, 3), 16) / 255,
        g: parseInt(hex.slice(3, 5), 16) / 255,
        b: parseInt(hex.slice(5, 7), 16) / 255
    };
}

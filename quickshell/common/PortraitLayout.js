.pragma library

// Keep the same virtual centre as the landscape board so the core, its
// pointer hit regions, and the victory crew share one coordinate system.
function layout(width, height) {
    const room = Math.max(0, Math.min(1, (height - 1650) / 400));
    const boardY = 12 + 45 * room;
    const rows = [527 + 52 * room, 696 + 90 * room];
    const accessY = boardY + rows[1] + 138 + 35 * room;
    const rail = accessY + 182;
    const deckY = rail + 31;
    const deck = {
        x: 349,
        y: deckY,
        sx: 1,
        sy: 1,
        height: height - deckY - 60
    };

    return {
        portrait: true,
        width: width,
        height: height,
        margin: (width - 1600) / 2,
        boardY: boardY,
        boardScale: 1,
        rows: rows,
        cards: [421, 900, 421, 900],
        accessY: accessY,
        accessScale: 1,
        rail: rail,
        deck: deck
    };
}

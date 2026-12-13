.pragma library

// 24 x 24 sprites. Each row describes the left half, mirrored around the nose.
// The face, shadows, midtones, shell and highlights are separate vector layers.
// Moving pieces (the lens, wing tips and fangs) live in CrimsonSprite.
const masks = [
    // Wraith — a split fox mask with long ears and a forked chin.
    [
        "............",
        ".H..........",
        ".HH.........",
        ".HCH........",
        ".HCCH.......",
        ".HC#CH....HH",
        ".HC##CH.HHCC",
        ".HC#MSCHCCMM",
        "..CM#MCCCM#C",
        "..HCCCCCM#CC",
        "...HCCHCCCMH",
        "..MCHC##HCCC",
        ".MHCC#####HC",
        "HCCM##HH###C",
        "..MCC###HH#C",
        ".MCCCH#####M",
        "..MS#MCCH##C",
        "...S.MCCMHC#",
        ".....SC#MCH#",
        "......C#S#CH",
        ".......S..#C",
        "..........#M",
        "............",
        "............"
    ],
    // Ghost — a deep cowl and a single moving optical sensor.
    [
        "............",
        ".........HHH",
        ".......HHCCC",
        "......HCCCCC",
        ".....HCCCMCC",
        "....HCCCMCCC",
        "....HCCMCMHH",
        "...HCCCMHH##",
        "...HCCMH####",
        "..HCCMH#####",
        "..HCCM######",
        "..HCCM######",
        "..HCCM######",
        "..HCCCM#####",
        "..HCCCCM####",
        "..HCCMCCMM##",
        "..HCCMMCCMMM",
        ".HCCCMSSMCCC",
        ".HCCMS##SMCC",
        "HCCMS####SMC",
        "..CM..#..#SM",
        "...S......#S",
        "............",
        "............"
    ],
    // Leech — bat ears, deep sockets and a hinged lower jaw.
    [
        "............",
        "............",
        "......H.....",
        "......HH....",
        "......HCH...",
        "......HCMHHH",
        "......H#MCCC",
        "......M#MCCM",
        ".....HCCCMMC",
        ".....HCCMCCC",
        ".....HC###MC",
        ".....MC####C",
        ".....MC####C",
        ".....SCC##MC",
        "......MCCCCC",
        "......SHC###",
        ".......M####",
        ".......S####",
        "........####",
        "............",
        "............",
        "............",
        "............",
        "............"
    ]
];

function layers(half) {
    const paths = { "#":"", S:"", M:"", C:"", H:"" };
    half.forEach((row, y) => {
        const pixels = row + row.split("").reverse().join("");
        for (let x=0; x<pixels.length;) {
            const color=pixels[x];
            const start=x++;
            while (x<pixels.length && pixels[x]===color) ++x;
            if (color!==".") {
                const n=x-start;
                paths[color]+="M"+start+" "+y+"h"+n+"v1h-"+n+"Z";
            }
        }
    });
    return Object.values(paths);
}

// Compiled once, shared by the cards, header takeovers and victory crew.
var portraits = masks.map(layers);

module Console = import "standard/1/Console.os";

// "GB" globals: same sizes and order as gb.os
let VRAM: u8[16384];
let WRAM: u8[32768];
let OAM: u8[160];
let HRAM: u8[128];
let IORAM: u8[128];
let FB: u8[23040];

// compiled while only the first VRAM and FB exist
function gbFill() => void {
    for (let i: int = 0; i < 16384; i = i + 1) { VRAM[i] = 11; }
    for (let i: int = 0; i < 32768; i = i + 1) { WRAM[i] = 12; }
    for (let i: int = 0; i < 160; i = i + 1) { OAM[i] = 13; }
    for (let i: int = 0; i < 128; i = i + 1) { HRAM[i] = 14; }
    for (let i: int = 0; i < 128; i = i + 1) { IORAM[i] = 15; }
    for (let i: int = 0; i < 23040; i = i + 1) { FB[i] = 16; }
}

function gbCheck(stage: char*) => void {
    let v: int = 0;
    let w: int = 0;
    let o: int = 0;
    let f: int = 0;
    for (let i: int = 0; i < 16384; i = i + 1) { if (VRAM[i] != 11) { v = v + 1; } }
    for (let i: int = 0; i < 32768; i = i + 1) { if (WRAM[i] != 12) { w = w + 1; } }
    for (let i: int = 0; i < 160; i = i + 1) { if (OAM[i] != 13) { o = o + 1; } }
    for (let i: int = 0; i < 128; i = i + 1) { if (HRAM[i] != 14) { o = o + 1; } }
    for (let i: int = 0; i < 128; i = i + 1) { if (IORAM[i] != 15) { o = o + 1; } }
    for (let i: int = 0; i < 23040; i = i + 1) { if (FB[i] != 16) { f = f + 1; } }
    Console.println(stage);
    Console.println(`  GB bad: VRAM=${v} WRAM=${w} OAM/HRAM/IORAM=${o} FB=${f}`);
}

// "PS1" globals: same names, bigger
let PSVRAM: u16[524288];
let PSFB: u8[1228800];

function psVramBad() => int {
    let bad: int = 0;
    for (let i: int = 0; i < 524288; i = i + 1) { if (PSVRAM[i] != 4369) { bad = bad + 1; } }
    return bad;
}

function main() => int {
    gbFill();
    gbCheck("1: after GB fill");

    Console.println("writing PS1 PSVRAM...");
    for (let i: int = 0; i < 524288; i = i + 1) { PSVRAM[i] = 4369; }   // 0x1111
    gbCheck("2: after PS1 PSVRAM write");
    Console.println(`  PS1 PSVRAM bad=${psVramBad()}`);

    Console.println("writing PS1 PSFB...");
    for (let i: int = 0; i < 1228800; i = i + 1) { PSFB[i] = 34; }
    gbCheck("3: after PS1 PSFB write");
    Console.println(`  PS1 PSVRAM bad=${psVramBad()}`);

    Console.println("done");
    return 0;
}
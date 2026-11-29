// docs/examples/gb/gba_watch.os
//   .\bin\Release-windows-x86_64\Osengine.exe docs/examples/gb/gba_watch.os
// Reports every change of gMain.callback2 during the first 30 frames.
module Console = import "standard/1/Console.os";
module IO = import "standard/1/IO.os";
module GBA = import "gba.os";

let ROM_PATH: char* = r"docs\examples\gb\roms\Pokemon_ FireRed Version\Pokemon - FireRed Version (USA, Europe) (Rev 1).gba";

function show(name: char*, v: i64) => void {
    Console.print(name);
    Console.println(v);
}

function main() => int {
    let adv: GBA.GameBoyAdvance;
    let f: IO.File;
    if (!f.open(ROM_PATH, IO.MODE_READ)) {
        Console.println("could not open ROM");
        return 1;
    }
    let sz: i64 = f.size();
    let got: u64 = f.readBytes(adv.romPtr() as void*, sz as u64);
    f.close();
    if (!adv.romReady(got as int)) {
        Console.println("romReady failed");
        return 1;
    }

    let spent: int = 0;
    let total: int = 280896 * 30;
    let last: i64 = 0;
    let now: i64 = 0;
    let pc: i64 = 0;
    let lr: i64 = 0;
    let hits: int = 0;
    let seen: bool = false;
    while (spent < total && hits < 20) {
        pc = adv.getPc();
        lr = adv.getReg(14);
        // main loop reached for the first time (the call to WaitForVBlank returns here)
        if (!seen && pc == 0x080004BE) {
            seen = true;
            show("main loop reached at clock ", spent as i64);
        }
        spent = spent + adv.step();
        now = adv.get32(0x030030F4);
        if (now != last) {
            show("--- change at clock ", spent as i64);
            show("pc ", pc);
            show("lr ", lr);
            show("old ", last);
            show("new ", now);
            last = now;
            hits = hits + 1;
        }
    }
    show("final ", last);
    show("changes ", hits as i64);
    return 0;
}

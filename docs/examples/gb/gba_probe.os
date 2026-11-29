// docs/examples/gb/gba_probe.os
// Headless GBA crash finder. Run from the project root:
//   .\bin\Release-windows-x86_64\Osengine.exe docs/examples/gb/gba_probe.os
module Console = import "standard/1/Console.os";
module IO = import "standard/1/IO.os";
module GBA = import "gba.os";

let ROM_PATH: char* = r"docs\examples\gb\roms\Pokemon_ FireRed Version\Pokemon - FireRed Version (USA, Europe) (Rev 1).gba";

function say(s: char*) => void {
    Console.println(s);
    Console.flush();
}

function main() => int {
    say("1 main started");
    let adv: GBA.GameBoyAdvance;
    say("2 core constructed");
    let f: IO.File;
    if (!f.open(ROM_PATH, IO.MODE_READ)) {
        say("could not open ROM");
        return 1;
    }
    let sz: i64 = f.size();
    if (sz <= 0 || sz > 33554432) {
        say("bad ROM size");
        f.close();
        return 1;
    }
    say("3 ROM opened");
    let got: u64 = f.readBytes(adv.romPtr() as void*, sz as u64);
    f.close();
    say("4 ROM read");
    if (!adv.romReady(got as int)) {
        say("romReady failed");
        return 1;
    }
    say("5 reset done");
    say(adv.title());
    for (let i: int = 0; i < 600; i = i + 1) {
        adv.runFrame(280896);
        if (i < 5 || i % 60 == 0) {
            Console.print("frame ");
            Console.println(i);
            Console.print("PC ");
            Console.println(adv.getPc());
            Console.flush();
        }
    }
    say("6 finished");
    Console.print("undefined instructions: ");
    Console.println(adv.badOps);
    Console.print("unimplemented BIOS calls: ");
    Console.println(adv.swiMiss);
    return 0;
}

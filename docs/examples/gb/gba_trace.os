// docs/examples/gb/gba_trace.os
// Diagnostic: prints PC, state and opcode before every instruction of frame 2.
//   .\bin\Release-windows-x86_64\Osengine.exe docs/examples/gb/gba_trace.os > trace.txt
//   Get-Content trace.txt -Tail 40
module Console = import "standard/1/Console.os";
module IO = import "standard/1/IO.os";
module GBA = import "gba.os";

let ROM_PATH: char* = r"docs\examples\gb\roms\Pokemon_ FireRed Version\Pokemon - FireRed Version (USA, Europe) (Rev 1).gba";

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
    adv.runFrame(280896);
    adv.runFrame(280896);

    let spent: int = 0;
    let pc: i64 = 0;
    while (spent < 280896) {
        pc = adv.getPc();
        Console.print("pc");
        Console.println(pc);
        if (adv.isThumb()) {
            Console.print("thumb");
            Console.println(adv.get16(pc) as i64);
        } else {
            Console.print("arm");
            Console.println(adv.get32(pc));
        }
        Console.flush();
        spent = spent + adv.step();
    }
    Console.println("frame 2 finished");
    return 0;
}

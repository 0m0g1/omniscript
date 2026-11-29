// docs/examples/gb/stm_probe.os
//   .\bin\Release-windows-x86_64\Osengine.exe docs/examples/gb/stm_probe.os
module Console = import "standard/1/Console.os";
module GBA = import "gba.os";

function say(s: char*) => void {
    Console.println(s);
    Console.flush();
}

function main() => int {
    let adv: GBA.GameBoyAdvance;
    adv.initTables();
    say("A wr32");
    adv.wr32(0x03007F00, 1);
    say("B stm, one register");
    adv.ldm(0xE92D0001);
    say("C stm, six registers");
    adv.ldm(0xE92D500F);
    say("D ldm, six registers");
    adv.ldm(0xE8BD500F);
    say("E all passed");
    return 0;
}

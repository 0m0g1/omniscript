// probe_limits.os - run: os probe_limits.os
// Expect every line to print "ok". Any FAIL = a compiler gap; send me the output.
module Console = import "standard/1/Console.os";

const REG_REQUEST: int = 3;
const REQ_BFRD: int = 0x80;

struct DbgCD {
    n: int = 0;
    last: i64 = 0;
}
let DBG: DbgCD;

function check(name: char*, got: i64, want: i64) => void {
    Console.print(name);
    if (got == want) {
        Console.println(" ok");
    } else {
        Console.println(" FAIL got:");
        Console.println(got);
        Console.println("want:");
        Console.println(want);
    }
}

function must(cond: bool, msg: char*) => void {
    if (!cond) {
        Console.println(msg);
    }
}

// --- unary minus (comment this function and its call out if it fails to parse) ---
function testNeg() => void {
    let a: i64 = -1;
    let b: i64 = 5;
    check("neg literal i64", a, 0 - 1);
    check("neg expr", -b, 0 - 5);
    check("sub neg", 3 - -4, 7);
}

// --- hex literals vs i64: sign-extension from the i8 literal start? ---
function testMasks() => void {
    let v: i64 = 0x1FF;
    let w: i64 = 0;
    let big: i64 = 0x123456789;
    check("i64 & 0x80", v & 0x80, 128);
    check("i64 & 0xE0", v & 0xE0, 224);
    check("i64 & 0xFF", v & 0xFF, 255);
    check("i64 | 0xE0", w | 0xE0, 224);
    check("i64 | REQ_BFRD", w | REQ_BFRD, 128);
    check("big >> 4", big >> 4, 0x12345678);
    check("big & 0xFF", big & 0xFF, 0x89);
}

// --- shift width ---
function testShift() => void {
    let one: i64 = 1;
    let u: u8 = 0x81;
    let r: i64 = (u as i64) << 24;
    check("i64 var << 40", one << 40, 1099511627776);
    check("literal 1 << 40", 1 << 40, 1099511627776);
    check("(u8 as i64) << 8", (u as i64) << 8, 33024);
    check("(u8 as int) << 24 -> i64", r, 2164260864);
}

// --- patterns the earlier notes called missing ---
function testSwitch(x: int) => int {
    switch (x) {
        case REQ_BFRD:
            return 1;
        case REG_REQUEST:
            return 2;
        default:
            return 0;
    }
    return 0;
}

function testDefer() => void {
    defer Console.println("defer ran (expect AFTER body)");
    Console.println("body");
}

function main() => int {
    testNeg();
    testMasks();
    testShift();
    check("switch const hex", testSwitch(0x80), 1);
    check("switch const dec", testSwitch(3), 2);
    check("switch default", testSwitch(9), 0);
    DBG.n = 5;
    DBG.last = 42;
    check("global struct", DBG.n + DBG.last, 47);
    testDefer();
    must(false, "must() fired (expected)");
    return 0;
}

function f() => int {
    let buf: u8[64] align(64);
    buf[0] = 1;
    return buf[0] as int;
}

let r: int = f();

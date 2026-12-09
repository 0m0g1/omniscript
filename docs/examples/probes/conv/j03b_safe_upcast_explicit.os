// patch/probes/iface/j03b_safe_upcast_explicit.os
// Explicit 'as Shape*' upcast inside safe. The safe rule 'pointer casts' rejects 'as T*' from any
// source except null; the interface upcast must be an exception. A failure here means the safe
// check runs before the interface-cast exception (needs a fix in the safe pointer-cast check).
// EXPECT-EXIT: 0
// EXPECT-OUT: 16
module Console = import "standard/1/Console.os";

interface Shape { area() => i64; }

class Circle can Shape {
    public r: i64;
    public area() => i64 { return this.r * this.r; }
}

safe function viaAs(c: Circle*) => i64 {
    let s = c as Shape*;
    return s.area();
}

let c = Circle { r: 4 };
Console.println(viaAs(&c));

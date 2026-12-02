/// FFI smoke test for the extern header importer.
/// Run from the project root (relative paths resolve from the launch dir):
///   .\bin\Release-windows-x86_64\Osengine.exe docs/examples/tests_ffi/ffi/ffitest.os
/// Needs docs/examples/tests_ffi/ffi/ffitest.dll: run docs/examples/tests_ffi/ffi/run.ps1 once, or build it with build.ps1.
/// Assumption: sizeof(T), `as`, struct literals and Console.println behave as in the syntax guide.
module Console = import "standard/1/Console.os";

extern "docs/examples/tests_ffi/ffi/ffitest.h", "docs/examples/tests_ffi/ffi/ffitest.dll" { }

let passed: int = 0;
let failed: int = 0;

function check(name: char*, ok: bool) => void {
    if (ok) {
        passed = passed + 1;
        Console.println(`PASS  ${name}`);
    } else {
        failed = failed + 1;
        Console.println(`FAIL  ${name}`);
    }
}

function main() => int {
    // ---- macro constants -------------------------------------------------------
    check("const FT_VERSION", FT_VERSION == 3);
    check("const FT_MASK (1 << 4)", FT_MASK == 16);
    check("const FT_BOTH (refers to earlier macros)", FT_BOTH == 19);
    check("const FT_NAME", FT_NAME == "ffitest");

    // ---- scalars, strings, variadics -----------------------------------------------
    check("ft_add", ft_add(2, 3) == 5);
    check("extern variable ft_counter", ft_counter > 0);
    check("ft_scale (double, float)", ft_scale(2.0, 1.5 as float) == 3.0);
    check("ft_greet (char* round trip)", ft_streq(ft_greet("omni"), "hello, omni") == 1);
    check("ft_sum_ints (variadic)", ft_sum_ints(3, 1, 2, 3) == 6);
    check("ft_keywords (keyword param names)", ft_keywords(1, 2, 3) == 6);

    // ---- enums ---------------------------------------------------------------------
    check("enum FT_MODE_D == 11", FT_MODE_D == 11);
    check("ft_next_mode", ft_next_mode(FT_MODE_A) == FT_MODE_B);

    // ---- opaque handle -----------------------------------------------------------------
    let h = ft_open();
    check("opaque handle", ft_opaque_value(h) == 42);
    ft_close(h);

    // ---- real structs: field access + by-value passing ----------------------------------
    let a = FtVec2 { x: 1.0 as float, y: 2.0 as float };
    let b = FtVec2 { x: 3.0 as float, y: 4.0 as float };
    let r = ft_vec2_add(a, b);
    check("struct by value (FtVec2)", r.x == 4.0 && r.y == 6.0);

    // Isolates where by-value passing breaks (see probe.os for printed values)
    check("struct in by value, scalar out (ft_vec2_sum)", ft_vec2_sum(a) == 3.0);
    let mk = ft_vec2_make(5.0 as float, 6.0 as float);
    check("scalars in, struct out (ft_vec2_make)", mk.x == 5.0 && mk.y == 6.0);

    let m: FtMixed;
    m.a = 1; m.b = 20; m.c = 300; m.d = 4000.0;
    check("struct with padding via pointer", ft_mixed_sum(&m) == 4321);

    let mv: FtMixed;
    mv.a = 1; mv.b = 20; mv.c = 300; mv.d = 4000.0;
    check("24-byte struct by value (ft_mixed_by_value)", ft_mixed_by_value(mv) == 4321);

    // ---- layout: OmniScript sizeof must equal the C sizeof ----------------------------
    check("sizeof FtVec2",    (sizeof(FtVec2)    as i64) == (ft_sizeof_vec2()    as i64));
    check("sizeof FtMixed",   (sizeof(FtMixed)   as i64) == (ft_sizeof_mixed()   as i64));
    check("sizeof FtNested",  (sizeof(FtNested)  as i64) == (ft_sizeof_nested()  as i64));
    check("sizeof FtPtrs",    (sizeof(FtPtrs)    as i64) == (ft_sizeof_ptrs()    as i64));
    check("sizeof FtPrivate", (sizeof(FtPrivate) as i64) == (ft_sizeof_private() as i64));

    // ---- layout safety net: these are emitted as byte blobs, sizes must still match ---------
    check("sizeof FtValue  (union blob)",     (sizeof(FtValue)  as i64) == (ft_sizeof_value()  as i64));
    check("sizeof FtFlags  (bitfield blob)",  (sizeof(FtFlags)  as i64) == (ft_sizeof_flags()  as i64));
    check("sizeof FtEvent  (anonymous union)",(sizeof(FtEvent)  as i64) == (ft_sizeof_event()  as i64));
    check("sizeof FtPacked (packed)",         (sizeof(FtPacked) as i64) == (ft_sizeof_packed() as i64));

    // A blob is usable behind a pointer: C fills it, C reads it back.
    let e: FtEvent;
    ft_fill_event(&e);
    check("blob filled and read by C (FtEvent)", ft_event_sum(&e) == 14);

    // ---- KNOWN GAP: callbacks are emitted as void*, not fn(int, void*) => void --------------
    // Uncomment to see how it behaves today:
    // function onValue(v: int, user: void*) => void { }
    // let arr: int[3];
    // ft_apply(arr, 3, onValue, nullptr);

    Console.println(`---- ${passed} passed, ${failed} failed`);
    return failed;
}

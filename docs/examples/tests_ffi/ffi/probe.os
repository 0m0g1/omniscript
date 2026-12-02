/// Prints raw values for the two checks that failed in ffitest.os.
///   .\bin\Release-windows-x86_64\Osengine.exe docs/examples/tests_ffi/ffi/probe.os
module Console = import "standard/1/Console.os";
extern "docs/examples/tests_ffi/ffi/ffitest.h", "docs/examples/tests_ffi/ffi/ffitest.dll" { }

function main() => int {
    // 1. char* return value
    let g = ft_greet("omni");
    Console.println("ft_greet returned:");
    Console.println(g);
    Console.println("  == \"hello, omni\" ?");
    Console.println(g == "hello, omni");

    // 2. struct by value
    let a = FtVec2 { x: 1.0 as float, y: 2.0 as float };
    let b = FtVec2 { x: 3.0 as float, y: 4.0 as float };
    Console.println(`a = (${a.x}, ${a.y})   b = (${b.x}, ${b.y})`);
    Console.println(`ft_vec2_sum(a) = ${ft_vec2_sum(a)}            expect 3`);
    let mk = ft_vec2_make(5.0 as float, 6.0 as float);
    Console.println(`ft_vec2_make(5,6) = (${mk.x}, ${mk.y})   expect (5, 6)`);
    let r = ft_vec2_add(a, b);
    Console.println(`ft_vec2_add(a,b) = (${r.x}, ${r.y})   expect (4, 6)`);

    let mv: FtMixed;
    mv.a = 1; mv.b = 20; mv.c = 300; mv.d = 4000.0;
    Console.println(`ft_mixed_by_value = ${ft_mixed_by_value(mv)}   expect 4321`);
    return 0;
}

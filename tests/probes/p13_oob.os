module Console = import "standard/1/Console.os";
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
let A: i64[4];
let Z: i64[4];
function main() => int {
    Z[0] = 5;
    A[4] = 99;
    Console.println("after A[4] = 99, Z[0] =");
    Console.println(Z[0]);
    Console.println("5 = no overlap or write guarded; 99 = adjacent overwrite; crash/error = bounds checked");
    return 0;
}

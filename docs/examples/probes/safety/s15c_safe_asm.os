// PROBE: inline asm is an error inside safe
// ASKS: asm("nop") in safe errors
// EXPECT-ERR: Inline 'asm' is not allowed
function main() => int {
    safe {
        asm("nop");
    }
    return 0;
}

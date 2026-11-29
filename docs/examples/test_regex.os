/// Regex.os: groups, alternation inside groups, {n,m}, POSIX classes, empty alternatives, validate().
/// Put it where "standard/1/Regex.os" resolves (or change the import path).

module Console = import "standard/1/Console.os";
module RX = import "standard/1/Regex.os";

let fails: int = 0;

function check(name: char*, ok: bool) => void {
    if (ok) {
        Console.print("PASS  ");
    } else {
        Console.print("FAIL  ");
        fails = fails + 1;
    }
    Console.println(name);
}

/// true if pat first matches text at index `start` with length `len`
function span(pat: char*, text: char*, start: u64, len: u64) => bool {
    let s: u64 = 0;
    let l: u64 = 0;
    let found: bool = RX.find(pat, text, &s, &l);
    return found && s == start && l == len;
}

function main() => int {
    // ---- the old feature set must still work ----
    check("literal", RX.test("abc", "xxabcxx"));
    check("star", span("ab*c", "xabbbc", 1, 5));
    check("anchors: ^ fails mid-text", !RX.test("^abc", "xabc"));
    check("anchors: $ fails mid-text", !RX.test("abc$", "abcx"));
    check("top-level alternation", RX.test("foo|aaa", "xxaaa"));
    check("class and range", span("[a-c]+", "xxabcabx", 2, 5));
    check("escapes", RX.test("\\d+", "ab12"));

    // ---- groups ----
    check("group + alternation + plus", span("(a|b)+c", "abbac", 0, 5));
    check("repeated group {2}", span("(ab){2}", "ababab", 0, 4));
    check("repeated group anchored", RX.test("^(ab){2}$", "abab") && !RX.test("^(ab){2}$", "ababab"));
    check("nested group repeat", span("((ab)+c)+", "abcababc", 0, 8));
    check("backtracking (a+)+b", span("(a+)+b", "aaab", 0, 4));
    check("no exponential blowup", !RX.test("^(a+)+b$", "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"));
    check("alternation inside group, longest", span("x(a|ab)c", "xabc", 0, 4));
    check("group then literal", RX.test("^(foo|bar)baz$", "barbaz"));
    check("escaped parens are literal", RX.test("\\(a\\)", "(a)"));
    check("optional group", span("a(bc)?d", "xabcd", 1, 4) && span("a(bc)?d", "xad", 1, 2));
    check("star of group may be empty", span("^(ab)*$", "", 0, 0));

    // ---- intervals ----
    check("a{3}: too short", !RX.test("^a{3}$", "aa"));
    check("a{3}: exact", RX.test("^a{3}$", "aaa"));
    check("a{2,3}: bounds", !RX.test("^a{2,3}$", "a") && RX.test("^a{2,3}$", "aa") && !RX.test("^a{2,3}$", "aaaa"));
    check("a{2,}: open end", RX.test("^a{2,}$", "aaaaa") && !RX.test("^a{2,}$", "a"));
    check("a{0}: matches empty", span("a{0}", "aaa", 0, 0));
    check("{ that is not an interval is literal", RX.test("a{", "a{") && RX.test("a{,3}", "a{,3}"));

    // ---- POSIX classes ----
    check("[[:digit:]]", span("[[:digit:]]+", "ab123c", 2, 3));
    check("[[:upper:]]", span("[[:upper:]]", "abC", 2, 1));
    check("[[:alpha:]]", span("[[:alpha:]]+", "12ab3", 2, 2));
    check("[[:space:]]", span("[[:space:]]", "a b", 1, 1));
    check("negated class", span("[^[:digit:]]+", "12ab3", 2, 2));
    check("class mixed with a range", span("[a-c[:digit:]]+", "xxa1b2zz", 2, 4));

    // ---- word assertions ----
    check("\\bcat\\b finds the word", span("\\bcat\\b", "a cat sat", 2, 3));
    check("\\bcat\\b ignores concat and cats", !RX.test("\\bcat\\b", "concat") && !RX.test("\\bcat\\b", "cats"));
    check("\\b at both ends of the text", RX.test("^\\bcat\\b$", "cat"));
    check("\\<cat\\>", span("\\<cat\\>", "a cat sat", 2, 3) && !RX.test("\\<cat\\>", "concat"));
    check("\\< and \\> are different sides", RX.test("\\<cat", "cats") && !RX.test("\\<cat", "xcat") &&
                                              RX.test("cat\\>", "xcat") && !RX.test("cat\\>", "cats"));
    check("\\B is the opposite", span("\\Bat", "cat", 1, 2) && !RX.test("\\Bat", "at"));
    check("assertion does not consume", span("\\b(cat|dog)\\b", "hot dog", 4, 3));

    // ---- empty alternatives ----
    check("trailing empty alternative", RX.test("a|", "xyz"));
    check("empty branch in a group", RX.test("^(a|)b$", "b") && RX.test("^(a|)b$", "ab") && !RX.test("^(a|)b$", "cb"));
    check("empty group", RX.test("^()a$", "a"));

    // ---- validate ----
    check("valid: (a|b)+", RX.validate("(a|b)+"));
    check("valid: [[:digit:]]", RX.validate("[[:digit:]]"));
    check("valid: a| and ()", RX.validate("a|") && RX.validate("()"));
    check("invalid: (ab (unclosed)", !RX.validate("(ab"));
    check("invalid: ab) (stray)", !RX.validate("ab)"));
    check("invalid: a{3,2}", !RX.validate("a{3,2}"));
    check("invalid: [[:nope:]]", !RX.validate("[[:nope:]]"));
    check("invalid: *a and (*a)", !RX.validate("*a") && !RX.validate("(*a)"));
    check("invalid: unclosed [", !RX.validate("[abc"));

    // ---- helpers ----
    check("countMatches over groups", RX.countMatches("(ab)+", "ab abab x ab") == 3);

    if (fails == 0) { Console.println("ALL PASS"); }
    return fails;
}

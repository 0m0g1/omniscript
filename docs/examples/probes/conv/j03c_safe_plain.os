// patch/probes/iface/j03c_safe_plain.os
// Control: a safe function with no interface use, called from top level. If this prints nothing, the
// problem is 'safe function + top-level call', not interfaces.
// EXPECT-EXIT: 0
// EXPECT-OUT: 7
module Console = import "standard/1/Console.os";

safe function seven() => i64 { return 7; }

Console.println(seven());

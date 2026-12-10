// "bad" does not declare json2, so this import must fail (a package sees only its own dependencies)
module J = import json2;
function f() => int { return J.version(); }

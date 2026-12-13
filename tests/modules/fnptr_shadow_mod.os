// tests/modules/fnptr_shadow_mod.os
// Helper for fnptr_shadow.os: same name as the importer's function, different parameter count.
function hit(a: void*) => int { return 1; }

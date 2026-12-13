// standard/1/c/surfacegen.os
// Desktop: the window surface never changes under the program. The Android overlay returns a counter that
// increases every time the system destroys or recreates the native window (Vulkan then rebuilds its surface).
function surfaceGen() => int { return 0; }

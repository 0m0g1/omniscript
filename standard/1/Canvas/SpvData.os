// standard/1/Canvas/SpvData.os
// Embedded SPIR-V for the 2D canvas pipeline. Desktop: nothing is embedded (null), so Pen2D loads
// canvas2d.vert.spv / canvas2d.frag.spv from the shader folder. The Android overlay embeds both, because an APK has
// no shader folder next to the program.
function vertWords(outBytes: u64*) => u32* { return nullptr; }
function fragWords(outBytes: u64*) => u32* { return nullptr; }

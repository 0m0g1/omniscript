// standard/1/platform/android/c/opengl.os  (Android overlay: OpenGL ES 3 from libGLESv2, chosen by the gl* prefix)
// Generated from standard/1/c/opengl.os: identical declarations. Same file, minus the desktop library names.
// was: standard/1/c/opengl.os  (OpenGL 1.1 symbols from opengl32; newer via glfwGetProcAddress, see OpenGL.os)
extern "C" fn glClearColor(r: float, g: float, b: float, a: float) => void;
extern "C" fn glClear(mask: u32) => void;
extern "C" fn glViewport(x: int, y: int, w: int, h: int) => void;
extern "C" fn glScissor(x: int, y: int, w: int, h: int) => void;
extern "C" fn glEnable(cap: u32) => void;
extern "C" fn glDisable(cap: u32) => void;
extern "C" fn glBlendFunc(s: u32, d: u32) => void;
extern "C" fn glCullFace(mode: u32) => void;
extern "C" fn glFrontFace(mode: u32) => void;
extern "C" fn glDepthFunc(f: u32) => void;
extern "C" fn glDepthMask(on: u8) => void;
extern "C" fn glPixelStorei(p: u32, v: int) => void;
extern "C" fn glReadPixels(x: int, y: int, w: int, h: int, fmt: u32, kind: u32, px: void*) => void;
extern "C" fn glDrawArrays(mode: u32, first: int, count: int) => void;
extern "C" fn glDrawElements(mode: u32, count: int, kind: u32, idx: void*) => void;
extern "C" fn glGenTextures(n: int, ids: u32*) => void;
extern "C" fn glDeleteTextures(n: int, ids: u32*) => void;
extern "C" fn glBindTexture(t: u32, id: u32) => void;
extern "C" fn glTexImage2D(t: u32, lvl: int, ifmt: int, w: int, h: int, border: int, fmt: u32, kind: u32, px: void*) => void;
extern "C" fn glTexSubImage2D(t: u32, lvl: int, x: int, y: int, w: int, h: int, fmt: u32, kind: u32, px: void*) => void;
extern "C" fn glTexParameteri(t: u32, p: u32, v: int) => void;
extern "C" fn glGetString(name: u32) => char*;
extern "C" fn glGetError() => u32;
extern "C" fn glFlush() => void;
// GL 2.0+ (shaders, buffers, VAOs, FBOs, glUniform*, glActiveTexture...): loaded in OpenGL.os via glfwGetProcAddress.

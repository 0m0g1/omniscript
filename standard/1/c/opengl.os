// standard/1/c/opengl.os  (OpenGL 1.1 symbols from opengl32; newer via glfwGetProcAddress, see OpenGL.os)
extern "C", "opengl32.dll", "libGL.so.1" fn glClearColor(r: float, g: float, b: float, a: float) => void;
extern "C", "opengl32.dll", "libGL.so.1" fn glClear(mask: u32) => void;
extern "C", "opengl32.dll", "libGL.so.1" fn glViewport(x: int, y: int, w: int, h: int) => void;
extern "C", "opengl32.dll", "libGL.so.1" fn glScissor(x: int, y: int, w: int, h: int) => void;
extern "C", "opengl32.dll", "libGL.so.1" fn glEnable(cap: u32) => void;
extern "C", "opengl32.dll", "libGL.so.1" fn glDisable(cap: u32) => void;
extern "C", "opengl32.dll", "libGL.so.1" fn glBlendFunc(s: u32, d: u32) => void;
extern "C", "opengl32.dll", "libGL.so.1" fn glCullFace(mode: u32) => void;
extern "C", "opengl32.dll", "libGL.so.1" fn glFrontFace(mode: u32) => void;
extern "C", "opengl32.dll", "libGL.so.1" fn glDepthFunc(f: u32) => void;
extern "C", "opengl32.dll", "libGL.so.1" fn glDepthMask(on: u8) => void;
extern "C", "opengl32.dll", "libGL.so.1" fn glPixelStorei(p: u32, v: int) => void;
extern "C", "opengl32.dll", "libGL.so.1" fn glReadPixels(x: int, y: int, w: int, h: int, fmt: u32, kind: u32, px: void*) => void;
extern "C", "opengl32.dll", "libGL.so.1" fn glDrawArrays(mode: u32, first: int, count: int) => void;
extern "C", "opengl32.dll", "libGL.so.1" fn glDrawElements(mode: u32, count: int, kind: u32, idx: void*) => void;
extern "C", "opengl32.dll", "libGL.so.1" fn glGenTextures(n: int, ids: u32*) => void;
extern "C", "opengl32.dll", "libGL.so.1" fn glDeleteTextures(n: int, ids: u32*) => void;
extern "C", "opengl32.dll", "libGL.so.1" fn glBindTexture(t: u32, id: u32) => void;
extern "C", "opengl32.dll", "libGL.so.1" fn glTexImage2D(t: u32, lvl: int, ifmt: int, w: int, h: int, border: int, fmt: u32, kind: u32, px: void*) => void;
extern "C", "opengl32.dll", "libGL.so.1" fn glTexSubImage2D(t: u32, lvl: int, x: int, y: int, w: int, h: int, fmt: u32, kind: u32, px: void*) => void;
extern "C", "opengl32.dll", "libGL.so.1" fn glTexParameteri(t: u32, p: u32, v: int) => void;
extern "C", "opengl32.dll", "libGL.so.1" fn glGetString(name: u32) => char*;
extern "C", "opengl32.dll", "libGL.so.1" fn glGetError() => u32;
extern "C", "opengl32.dll", "libGL.so.1" fn glFlush() => void;
// GL 2.0+ (shaders, buffers, VAOs, FBOs, glUniform*, glActiveTexture...): loaded in OpenGL.os via glfwGetProcAddress.

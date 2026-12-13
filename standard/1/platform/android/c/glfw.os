// standard/1/platform/android/c/glfw.os  (Android overlay of standard/1/c/glfw.os)
// GLFW-compatible windowing for Android: the same function names and signatures as the desktop binding, built on
//   * the NativeActivity window (Host.os, fed by App.os)   -> one window; createWindow waits for it
//   * EGL + OpenGL ES 3                                      -> GL and software (texture blit) Canvas windows
//   * vkCreateAndroidSurfaceKHR                              -> Vulkan Canvas windows
//   * touch -> mouse (one finger = left button, two fingers = right button), hardware keys -> GLFW key codes
// so Window.os, Vulkan.os, Canvas.os and everything above them run unchanged. Only one window exists: a second
// glfwCreateWindow returns nullptr. When Android takes the window away (app in background) the framebuffer size
// reads 0x0, which Canvas treats as "minimised"; the surface is rebuilt when the window comes back.
module H = import "standard/1/Host.os";
module T = import "standard/1/c/time.os";
module CMem = import "standard/1/c/mem.os";

extern "C" fn eglGetDisplay(d: void*) => void*;
extern "C" fn eglInitialize(d: void*, major: int*, minor: int*) => int;
extern "C" fn eglTerminate(d: void*) => int;
extern "C" fn eglChooseConfig(d: void*, attribs: int*, configs: void**, size: int, num: int*) => int;
extern "C" fn eglGetConfigAttrib(d: void*, cfg: void*, attr: int, value: int*) => int;
extern "C" fn eglCreateContext(d: void*, cfg: void*, share: void*, attribs: int*) => void*;
extern "C" fn eglDestroyContext(d: void*, ctx: void*) => int;
extern "C" fn eglCreateWindowSurface(d: void*, cfg: void*, win: void*, attribs: int*) => void*;
extern "C" fn eglDestroySurface(d: void*, s: void*) => int;
extern "C" fn eglMakeCurrent(d: void*, draw: void*, read: void*, ctx: void*) => int;
extern "C" fn eglSwapBuffers(d: void*, s: void*) => int;
extern "C" fn eglSwapInterval(d: void*, n: int) => int;
extern "C" fn eglGetProcAddress(name: char*) => void*;
extern "C" fn ANativeWindow_setBuffersGeometry(w: void*, width: int, height: int, format: int) => int;
extern "C" fn vkCreateAndroidSurfaceKHR(inst: void*, ci: void*, alloc: void*, surf: u64*) => int;
extern "C" fn usleep(us: uint) => int;

struct AndroidSurfaceInfo { sType: u32; pNext: void*; flags: u32; window: void*; }

let GLFW_CLIENT_API_HINT: int = 0x22001;
let GLFW_OPENGL_API_VALUE: int = 0x30001;

let clientApi: int = 0x30001;        // set by glfwWindowHint: GLFW_OPENGL_API (GL, software) or GLFW_NO_API (Vulkan)
let created: bool = false;
let closeFlag: int = 0;
let startT: i64 = 0;
let handleBytes: u8[16];             // the one window handle (its address)
let scrollCb: void* = nullptr;
let clipBuf: u8[1024];
let extNames: char** = nullptr;

// EGL state (GL / software windows)
let dpy: void* = nullptr;
let cfg: void* = nullptr;
let ctx: void* = nullptr;
let surf: void* = nullptr;
let boundGen: int = 0 - 1;           // window generation the current EGL surface belongs to
let isCur: bool = false;
let swapInt: int = 1;

function winHandle() => void* { return &handleBytes[0] as void*; }

function glfwInit() => int {
    T.QueryPerformanceCounter(&startT);
    return 1;
}

function glfwTerminate() => void { }

function glfwGetTime() => double {
    let now: i64 = 0;
    T.QueryPerformanceCounter(&now);
    return ((now - startT) as double) / 1000000000.0;
}

function glfwWindowHint(h: int, v: int) => void {
    if (h == GLFW_CLIENT_API_HINT) clientApi = v;
}

// ---- EGL ----
module Dbg = import "standard/1/c/console.os";
extern "C" fn eglGetError() => int;
extern "C" fn eglQuerySurface(d: void*, s: void*, attr: int, value: int*) => int;
extern "C" fn glGetError() => u32;
extern "C" fn glGetIntegerv(name: u32, v: int*) => void;

// ---- debug logging (tag "omniscript", lines start "dbg:") ----
let swaps: int = 0;
let wasDown: int = 0;
function logSizes(where: char*) => void {
    let sw: int = 0; let sh: int = 0;
    if (dpy != nullptr && surf != nullptr) {
        eglQuerySurface(dpy, surf, 0x3057, &sw);          // EGL_WIDTH
        eglQuerySurface(dpy, surf, 0x3056, &sh);          // EGL_HEIGHT
    }
    let vp: int[4];
    let glErr: int = 0;
    if (isCur) {
        glGetIntegerv(0x0BA2 as u32, &vp[0]);             // GL_VIEWPORT
        glErr = glGetError() as int;
    } else { vp[2] = 0; vp[3] = 0; }
    let line: [220]char;
    Dbg.snprintf(&line as char*, 220, "dbg: %s: window %dx%d, egl surface %dx%d, viewport %dx%d, glError 0x%x", where, H.sW(), H.sH(), sw, sh, vp[2], vp[3], glErr);
    Dbg.logWrite(4, "omniscript", &line as char*);
}
function dbg(step: char*) => void {
    let line: [160]char;
    Dbg.snprintf(&line as char*, 160, "egl: %s (error 0x%x)", step, eglGetError());
    Dbg.logWrite(4, "omniscript", &line as char*);
}

function eglSetup() => bool {
    dpy = eglGetDisplay(nullptr);
    if (dpy == nullptr) { dbg("no display"); return false; }
    let maj: int = 0; let mnr: int = 0;
    if (eglInitialize(dpy, &maj, &mnr) == 0) { dbg("initialize failed"); return false; }
    let n: int = 0;
    let depth: int = 24;
    let ok: bool = false;
    while (!ok && depth >= 0) {
        // RED 8, GREEN 8, BLUE 8, ALPHA 8, DEPTH, RENDERABLE_TYPE = OPENGL_ES3_BIT, SURFACE_TYPE = WINDOW_BIT, NONE
        let a: int[15] = [0x3024, 8, 0x3023, 8, 0x3022, 8, 0x3021, 8, 0x3025, depth, 0x3040, 0x40, 0x3033, 4, 0x3038];
        if (eglChooseConfig(dpy, &a[0], &cfg, 1, &n) != 0 && n > 0) { ok = true; } else { depth = depth - 8; }
    }
    if (!ok) { dbg("no matching config"); return false; }
    let ca: int[3] = [0x3098, 3, 0x3038];                // EGL_CONTEXT_CLIENT_VERSION 3
    ctx = eglCreateContext(dpy, cfg, nullptr, &ca[0]);
    if (ctx == nullptr) dbg("create context failed"); else dbg("context ok");
    return ctx != nullptr;
}

// (Re)creates the EGL surface for the current native window. Called on the program thread after the window changed.
function bindSurface() => void {
    let g: int = H.sGen();
    if (surf != nullptr) {
        eglMakeCurrent(dpy, nullptr, nullptr, nullptr);
        eglDestroySurface(dpy, surf);
        surf = nullptr; isCur = false;
    }
    boundGen = g;
    let w: void* = H.sWin();
    if (w != nullptr) {
        let fmt: int = 0;
        eglGetConfigAttrib(dpy, cfg, 0x302E, &fmt);      // EGL_NATIVE_VISUAL_ID
        let geo: int = ANativeWindow_setBuffersGeometry(w, H.bufferW(), H.bufferH(), fmt);   // smaller than the screen = bigger UI
        let gl: [160]char;
        Dbg.snprintf(&gl as char*, 160, "dbg: setBuffersGeometry asked %dx%d, returned %d", H.bufferW(), H.bufferH(), geo);
        Dbg.logWrite(4, "omniscript", &gl as char*);
        let info: [160]char;
        Dbg.snprintf(&info as char*, 160, "egl: window %p, size %d x %d, format %d", w, H.sW(), H.sH(), fmt);
        Dbg.logWrite(4, "omniscript", &info as char*);
        surf = eglCreateWindowSurface(dpy, cfg, w, nullptr);
        if (surf != nullptr) {
            eglMakeCurrent(dpy, surf, surf, ctx);
            isCur = true;
            eglSwapInterval(dpy, swapInt);
            dbg("surface ok");
            logSizes("after bind");
        } else dbg("create surface failed");
    }
    H.ack(g);                                            // the system is waiting for the old surface to go away
}

// ---- window ----
function glfwCreateWindow(w: int, h: int, title: char*, mon: void*, share: void*) => void* {
    if (created) return nullptr;
    if (!H.waitForWindow(15000)) { dbg("no native window"); return nullptr; }
    H.snapshot();
    closeFlag = 0;
    if (clientApi != GLFW_OPENGL_API_VALUE) dbg("client api is not OpenGL");
    if (clientApi == GLFW_OPENGL_API_VALUE) {
        if (!eglSetup()) return nullptr;
        bindSurface();
        if (surf == nullptr) return nullptr;
    }
    created = true;
    return winHandle();
}

function glfwDestroyWindow(w: void*) => void {
    if (!created) return;
    if (dpy != nullptr) {
        eglMakeCurrent(dpy, nullptr, nullptr, nullptr);
        if (surf != nullptr) { eglDestroySurface(dpy, surf); surf = nullptr; }
        if (ctx != nullptr) { eglDestroyContext(dpy, ctx); ctx = nullptr; }
        eglTerminate(dpy);
        dpy = nullptr;
    }
    isCur = false; created = false;
    H.ack(H.sGen());
}

function glfwMakeContextCurrent(w: void*) => void {
    if (dpy == nullptr || ctx == nullptr) return;
    if (w == nullptr) { eglMakeCurrent(dpy, nullptr, nullptr, nullptr); isCur = false; return; }
    if (isCur) return;
    eglMakeCurrent(dpy, surf, surf, ctx);                // surf may be null while in the background: surfaceless
    isCur = true;
}

function glfwSwapBuffers(w: void*) => void {
    if (surf != nullptr) {
        swaps = swaps + 1;
        let say: bool = swaps <= 5 || swaps % 120 == 0;
        if (say) logSizes("before swap");                  // viewport and errors left by this frame's drawing
        let ok: int = eglSwapBuffers(dpy, surf);
        if (say) {
            let line: [160]char;
            Dbg.snprintf(&line as char*, 160, "dbg: swap %d ok=%d (egl 0x%x)", swaps, ok, eglGetError());
            Dbg.logWrite(4, "omniscript", &line as char*);
        }
    }
    else { usleep(16000); }                              // no window: do not spin
}

function glfwSwapInterval(n: int) => void {
    swapInt = n;
    if (dpy != nullptr && surf != nullptr) eglSwapInterval(dpy, n);
}

function glfwPollEvents() => void {
    H.snapshot();
    if (H.sDown() != wasDown) {
        wasDown = H.sDown();
        if (wasDown != 0) {
            let line: [160]char;
            Dbg.snprintf(&line as char*, 160, "dbg: touch at %d,%d in a %dx%d window", H.sX() as int, H.sY() as int, H.sW(), H.sH());
            Dbg.logWrite(4, "omniscript", &line as char*);
        }
    }
    if (created) {
        if (clientApi == GLFW_OPENGL_API_VALUE) { if (H.sGen() != boundGen) bindSurface(); }
        else { H.ack(H.sGen()); }
    }
    let wx: float = H.sWheelX();
    let wy: float = H.sWheelY();
    if (scrollCb != nullptr && (wx != 0.0 || wy != 0.0)) {
        let f: fn(void*, double, double) => void = scrollCb as fn(void*, double, double) => void;
        f(winHandle(), wx as double, wy as double);
    }
    if (H.sWin() == nullptr) usleep(30000);              // background: wait for the system, do not spin
}

function glfwWindowShouldClose(w: void*) => int {
    if (closeFlag != 0 || H.sFinishing() != 0) return 1;
    return 0;
}
function glfwSetWindowShouldClose(w: void*, v: int) => void { closeFlag = v; }

function glfwGetWindowSize(w: void*, a: int*, b: int*) => void { *a = H.sW(); *b = H.sH(); }
function glfwGetFramebufferSize(w: void*, a: int*, b: int*) => void { *a = H.sW(); *b = H.sH(); }

function glfwGetProcAddress(name: char*) => void* { return eglGetProcAddress(name); }

// ---- input: touch is the mouse, hardware keys are keys ----
function glfwGetKey(w: void*, key: int) => int { return H.sKey(key); }
function glfwGetMouseButton(w: void*, b: int) => int {
    let r: int = 0;
    if (b == 0) r = H.sDown();
    else if (b == 1) { if (H.sCount() >= 2) r = 1; }
    return r;
}
function glfwGetCursorPos(w: void*, x: double*, y: double*) => void { *x = H.sX() as double; *y = H.sY() as double; }
function glfwSetScrollCallback(w: void*, cb: void*) => void { scrollCb = cb; }
function glfwSetWindowRefreshCallback(w: void*, cb: void*) => void { }
function glfwSetFramebufferSizeCallback(w: void*, cb: void*) => void { }

// ---- clipboard (inside the app only: the system clipboard needs JNI) ----
function glfwSetClipboardString(w: void*, s: char*) => void {
    let i: int = 0;
    while (i < 1023 && (s[i] as int) != 0) { clipBuf[i] = s[i] as u8; i = i + 1; }
    clipBuf[i] = 0 as u8;
}
function glfwGetClipboardString(w: void*) => char* {
    if (clipBuf[0] == 0) return nullptr;
    return &clipBuf[0] as char*;
}

// ---- Vulkan ----
function glfwVulkanSupported() => int { return 1; }
function glfwGetRequiredInstanceExtensions(n: u32*) => char** {
    if (extNames == nullptr) {
        extNames = CMem.malloc(16) as char**;
        extNames[0] = "VK_KHR_surface";
        extNames[1] = "VK_KHR_android_surface";
    }
    *n = 2 as u32;
    return extNames;
}
function glfwCreateWindowSurface(inst: void*, w: void*, alloc: void*, out: u64*) => int {
    let ci: AndroidSurfaceInfo;
    ci.sType = 1000008000 as u32;                        // VK_STRUCTURE_TYPE_ANDROID_SURFACE_CREATE_INFO_KHR
    ci.pNext = nullptr;
    ci.flags = 0 as u32;
    ci.window = H.sWin();
    if (ci.window == nullptr) return 0 - 1;
    return vkCreateAndroidSurfaceKHR(inst, &ci as void*, alloc, out);
}

// ---- things a phone has no use for: accepted and ignored ----
function glfwSetWindowTitle(w: void*, t: char*) => void { }
function glfwSetWindowSize(w: void*, a: int, b: int) => void { }
function glfwSetWindowIcon(w: void*, count: int, images: void*) => void { }
function glfwCreateStandardCursor(shape: int) => void* { return nullptr; }
function glfwSetCursor(w: void*, c: void*) => void { }
function glfwDestroyCursor(c: void*) => void { }
function glfwGetWindowPos(w: void*, x: int*, y: int*) => void { *x = 0; *y = 0; }
function glfwSetWindowPos(w: void*, x: int, y: int) => void { }
function glfwSetWindowAttrib(w: void*, attrib: int, value: int) => void { }
function glfwGetWindowAttrib(w: void*, attrib: int) => int { return 0; }
function glfwIconifyWindow(w: void*) => void { }
function glfwMaximizeWindow(w: void*) => void { }
function glfwRestoreWindow(w: void*) => void { }

// standard/1/Window.os
// Tier 5: window + GL context via GLFW. Call Window.init() once, then open() (or openGL/openVulkan),
// loop with shouldClose/poll/swap. Input: keyDown/mouseDown/cursor. All earlier calls are unchanged.
module G = import "standard/1/c/glfw.os";
module IMG = import "standard/1/Image.os";
module IC = import "standard/1/c/image.os";
module Console = import "standard/1/Console.os";

let GLFW_CLIENT_API: int = 0x22001;
let GLFW_NO_API: int = 0;
let GLFW_OPENGL_API: int = 0x30001;
let GLFW_CONTEXT_VERSION_MAJOR: int = 0x22002;
let GLFW_CONTEXT_VERSION_MINOR: int = 0x22003;
let GLFW_OPENGL_PROFILE: int = 0x22008;
let GLFW_OPENGL_CORE_PROFILE: int = 0x32001;
let GLFW_RESIZABLE: int = 0x20003;
let GLFW_VISIBLE: int = 0x20004;
let GLFW_DECORATED: int = 0x20005;
let GLFW_MAXIMIZED: int = 0x20008;

// keys (GLFW key codes) and mouse buttons
let KEY_SPACE: int = 32;
let KEY_0: int = 48;
let KEY_A: int = 65;
let KEY_D: int = 68;
let KEY_E: int = 69;
let KEY_Q: int = 81;
let KEY_R: int = 82;
let KEY_S: int = 83;
let KEY_W: int = 87;
let KEY_ESCAPE: int = 256;
let KEY_ENTER: int = 257;
let KEY_TAB: int = 258;
let KEY_BACKSPACE: int = 259;
let KEY_RIGHT: int = 262;
let KEY_LEFT: int = 263;
let KEY_DOWN: int = 264;
let KEY_UP: int = 265;
let KEY_LEFT_SHIFT: int = 340;
let KEY_LEFT_CONTROL: int = 341;
let MOUSE_LEFT: int = 0;
let MOUSE_RIGHT: int = 1;
let MOUSE_MIDDLE: int = 2;

// mouse cursor shapes for setCursor()
let CURSOR_ARROW: int = 0;
let CURSOR_IBEAM: int = 1;
let CURSOR_HAND: int = 2;
let CURSOR_HRESIZE: int = 3;
let CURSOR_VRESIZE: int = 4;
let CURSOR_CROSSHAIR: int = 5;

function init() => bool { return G.glfwInit() != 0; }
function terminate() => void { G.glfwTerminate(); }
function pollEvents() => void { G.glfwPollEvents(); }
function time() => double { return G.glfwGetTime(); }

// Call before open(). Applies to windows created afterwards.
function setResizable(on: bool) => void {
    if (on) G.glfwWindowHint(GLFW_RESIZABLE, 1); else G.glfwWindowHint(GLFW_RESIZABLE, 0);
}

let g_wheelWin: void* = nullptr;     // the window that receives scroll-wheel callbacks (the last one hooked)

struct GLFWimage { width: int; height: int; pixels: u8*; }

struct Window {
    h: void* = nullptr;
    shareWith: void* = nullptr;      // GLFWwindow* whose GL objects (textures, buffers) this window shares; set by openGLShared
    curIbeam: void* = nullptr; curHand: void* = nullptr; curHResize: void* = nullptr;   // standard cursors, created on first use
    curVResize: void* = nullptr; curCross: void* = nullptr;
    wheelAccX: double = 0.0;         // horizontal wheel / touchpad notches (+ = content moves left)
    wheelAcc: double = 0.0;          // scroll-wheel notches since the last takeWheel() (+ = wheel rolled away from you = scroll up)


    // opengl: true = GL 3.3 core context; false = no API (use for Vulkan)
    open(w: int, h: int, title: char*, opengl: bool) => bool {
        if (opengl) {
            // GLFW hints are sticky: a previous openVulkan() left CLIENT_API = NO_API, which would make
            // this window context-less. Always restore it.
            G.glfwWindowHint(GLFW_CLIENT_API, GLFW_OPENGL_API);
            G.glfwWindowHint(GLFW_CONTEXT_VERSION_MAJOR, 3);
            G.glfwWindowHint(GLFW_CONTEXT_VERSION_MINOR, 3);
            G.glfwWindowHint(GLFW_OPENGL_PROFILE, GLFW_OPENGL_CORE_PROFILE);
        } else G.glfwWindowHint(GLFW_CLIENT_API, GLFW_NO_API);
        this.h = G.glfwCreateWindow(w, h, title, nullptr, this.shareWith);
        if (this.h == nullptr) return false;
        if (opengl) G.glfwMakeContextCurrent(this.h);
        return true;
    }
    // GL 3.3 core window with the context current. Then call OpenGL.load().
    openGL(w: int, h: int, title: char*) => bool { return this.open(w, h, title, true); }
    // GL window sharing textures/buffers with `other` (VAOs/FBOs are never shared by GL).
    openGLShared(w: int, h: int, title: char*, other: Window*) => bool {
        this.shareWith = other.h;
        return this.open(w, h, title, true);
    }
    // No-API window for Vulkan: Vulkan.init(&win, name) or Vulkan.initEx(&win, name, true).
    openVulkan(w: int, h: int, title: char*) => bool { return this.open(w, h, title, false); }

    close() => void {
        if (this.h != nullptr) {
            G.glfwSetCursor(this.h, nullptr);
            G.glfwDestroyWindow(this.h); this.h = nullptr;
        }
        if (this.curIbeam != nullptr) { G.glfwDestroyCursor(this.curIbeam); this.curIbeam = nullptr; }
        if (this.curHand != nullptr) { G.glfwDestroyCursor(this.curHand); this.curHand = nullptr; }
        if (this.curHResize != nullptr) { G.glfwDestroyCursor(this.curHResize); this.curHResize = nullptr; }
        if (this.curVResize != nullptr) { G.glfwDestroyCursor(this.curVResize); this.curVResize = nullptr; }
        if (this.curCross != nullptr) { G.glfwDestroyCursor(this.curCross); this.curCross = nullptr; }
    }
    isOpen() => bool { return this.h != nullptr; }
    shouldClose() => bool { return G.glfwWindowShouldClose(this.h) != 0; }
    requestClose() => void { G.glfwSetWindowShouldClose(this.h, 1); }
    makeCurrent() => void { G.glfwMakeContextCurrent(this.h); }
    swap() => void { G.glfwSwapBuffers(this.h); }
    vsync(on: bool) => void { if (on) G.glfwSwapInterval(1); else G.glfwSwapInterval(0); }
    setTitle(t: char*) => void { G.glfwSetWindowTitle(this.h, t); }
    // Window/taskbar icon from RGBA8 pixels (GLFW copies them, so the buffer can be freed right after).
    setIcon(px: u8*, w: int, hh: int) => void {
        if (this.h == nullptr || px == nullptr || w <= 0 || hh <= 0) return;
        let gi: GLFWimage;
        gi.width = w; gi.height = hh; gi.pixels = px;
        G.glfwSetWindowIcon(this.h, 1, &gi as void*);
    }
    // Loads a png/jpg/bmp/tga and uses it as the icon. Returns false if the file could not be decoded.
    setIconFile(path: char*) => bool {
        let img: IMG.Image;
        img.pixels = nullptr; img.width = 0; img.height = 0;
        if (!img.load(path)) {
            Console.log("[icon] load failed for:");
            Console.log(path);
            Console.log(IC.stbi_failure_reason());
            return false;
        }
        this.setIcon(img.pixels, img.width, img.height);
        img.free();
        return true;
    }
    setSize(w: int, h: int) => void { G.glfwSetWindowSize(this.h, w, h); }
    size(w: int*, h: int*) => void { G.glfwGetWindowSize(this.h, w, h); }
    // frame / placement (screen coordinates)
    setDecorated(on: bool) => void { if (on) G.glfwSetWindowAttrib(this.h, GLFW_DECORATED, 1); else G.glfwSetWindowAttrib(this.h, GLFW_DECORATED, 0); }
    setPos(x: int, y: int) => void { G.glfwSetWindowPos(this.h, x, y); }
    minimize() => void { G.glfwIconifyWindow(this.h); }
    maximize() => void { G.glfwMaximizeWindow(this.h); }
    restore() => void { G.glfwRestoreWindow(this.h); }
    isMaximized() => bool { return G.glfwGetWindowAttrib(this.h, GLFW_MAXIMIZED) != 0; }
    framebufferSize(w: int*, h: int*) => void { G.glfwGetFramebufferSize(this.h, w, h); }

    // true while minimised (framebuffer 0x0): skip rendering this frame
    isMinimized() => bool {
        let w: int = 0; let hh: int = 0;
        G.glfwGetFramebufferSize(this.h, &w, &hh);
        return w == 0 || hh == 0;
    }
    // width / height of the framebuffer (1.0 when height is 0)
    aspect() => float {
        let w: int = 0; let hh: int = 0;
        G.glfwGetFramebufferSize(this.h, &w, &hh);
        if (hh == 0) return 1.0;
        return (w as float) / (hh as float);
    }

    // input: poll after pollEvents()
    keyDown(key: int) => bool { return G.glfwGetKey(this.h, key) != 0; }
    mouseDown(button: int) => bool { return G.glfwGetMouseButton(this.h, button) != 0; }
    cursor(x: double*, y: double*) => void { G.glfwGetCursorPos(this.h, x, y); }

    // GL function loader for OpenGL.load()-style code
    procAddress(name: char*) => void* { return G.glfwGetProcAddress(name); }

    // ---- mouse cursor ---- (CURSOR_* above; CURSOR_ARROW restores the default)
    setCursor(kind: int) => void {
        if (this.h == nullptr) return;
        let c: void* = nullptr;
        if (kind == CURSOR_IBEAM) { if (this.curIbeam == nullptr) this.curIbeam = G.glfwCreateStandardCursor(0x36002); c = this.curIbeam; }
        else if (kind == CURSOR_HAND) { if (this.curHand == nullptr) this.curHand = G.glfwCreateStandardCursor(0x36004); c = this.curHand; }
        else if (kind == CURSOR_HRESIZE) { if (this.curHResize == nullptr) this.curHResize = G.glfwCreateStandardCursor(0x36005); c = this.curHResize; }
        else if (kind == CURSOR_VRESIZE) { if (this.curVResize == nullptr) this.curVResize = G.glfwCreateStandardCursor(0x36006); c = this.curVResize; }
        else if (kind == CURSOR_CROSSHAIR) { if (this.curCross == nullptr) this.curCross = G.glfwCreateStandardCursor(0x36003); c = this.curCross; }
        G.glfwSetCursor(this.h, c);
    }

    // ---- scroll wheel ----
    // GLFW has no polling call for the wheel, only glfwSetScrollCallback, so the wheel needs one callback that
    // calls addWheel(). takeWheel() hands the sum back and resets it (Win.pollInput calls it once per frame).
    addWheel(dy: double) => void { this.wheelAcc = this.wheelAcc + dy; }
    addWheelX(dx: double) => void { this.wheelAccX = this.wheelAccX + dx; }
    takeWheelX() => double { let v: double = this.wheelAccX; this.wheelAccX = 0.0; return v; }
    takeWheel() => double { let v: double = this.wheelAcc; this.wheelAcc = 0.0; return v; }

    // Registers the GLFW scroll callback for this window. Call after open().
    hookWheel() => void {
        if (this.h == nullptr) return;
        g_wheelWin = this as void*;
        G.glfwSetScrollCallback(this.h, onScrollCb as void*);
    }
}

// GLFW scroll callback (same pattern as Http.onWrite: a plain function passed as `fn as void*`).
// dy > 0 = wheel rolled up / away from you; touchpads send fractions.
function onScrollCb(w: void*, dx: double, dy: double) => void {
    if (g_wheelWin == nullptr) return;
    let win: Window* = g_wheelWin as Window*;
    win.addWheel(dy);
    win.addWheelX(dx);
}

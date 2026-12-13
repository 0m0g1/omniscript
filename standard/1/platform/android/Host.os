// standard/1/platform/android/Host.os
// State shared by the two threads of an Android program:
//   * the Android UI thread runs the NativeActivity callbacks (App.os): window created / destroyed, input events,
//     pause / resume. It only WRITES this state.
//   * the program thread (main, the Canvas frame loop) calls snapshot() once per frame through glfwPollEvents()
//     (c/glfw.os) and reads the copy.
// Every access to the shared fields happens between lock() and unlock(). The lock is an atomic compare-exchange,
// which is also what keeps the optimiser from caching a field across the call.

intrinsic fn atomic_cmpxchg_i64(p: i64*, expected: i64, desired: i64) => i64;
intrinsic fn atomic_store_i64(p: i64*, v: i64) => void;
extern "C" fn usleep(us: uint) => int;
extern "C" fn ANativeWindow_getWidth(w: void*) => int;
extern "C" fn ANativeWindow_getHeight(w: void*) => int;
extern "C" fn AInputEvent_getType(e: void*) => int;
extern "C" fn AMotionEvent_getAction(e: void*) => int;
extern "C" fn AMotionEvent_getPointerCount(e: void*) => u64;
extern "C" fn AMotionEvent_getX(e: void*, idx: u64) => float;
extern "C" fn AMotionEvent_getY(e: void*, idx: u64) => float;
extern "C" fn AMotionEvent_getAxisValue(e: void*, axis: int, idx: u64) => float;
extern "C" fn AKeyEvent_getAction(e: void*) => int;
extern "C" fn AKeyEvent_getKeyCode(e: void*) => int;
extern "C" fn AKeyEvent_getMetaState(e: void*) => int;

let lockWord: i64 = 0;

// ---- shared (lock) ----
let curWin: void* = nullptr;      // ANativeWindow*, nullptr while the app has no window (background)
let gen: int = 0;                 // +1 every time the window is created or destroyed
let ackedGen: int = 0;            // highest generation the program thread has finished handling
let touchX: float = 0.0;
let touchY: float = 0.0;
let touchDown: int = 0;
let touchLatch: int = 0;          // a press happened since the last snapshot (even if it was released again)
let touchCount: int = 0;          // fingers on the screen
let wheelX: float = 0.0;
let wheelY: float = 0.0;
let kDown: u8[512];
let kLatch: u8[512];
let focusFlag: int = 0;
let resumedFlag: int = 0;
let finishing: int = 0;           // the activity is being destroyed for good
let running: int = 0;             // the program thread is alive

// ---- Java side, for JNI (Permissions.os, SoftKeyboard.os) ----
let vmPtr: void* = nullptr;       // JavaVM*
let actObj: void* = nullptr;      // global reference to the NativeActivity object
function setJava(vm: void*, activity: void*) => void { lock(); vmPtr = vm; actObj = activity; unlock(); }
function javaVm() => void* { lock(); let v: void* = vmPtr; unlock(); return v; }
function activityObject() => void* { lock(); let a: void* = actObj; unlock(); return a; }

// ---- UI scale ----
// The window is drawn at (screen size / RENDER_SCALE) and Android stretches it to the screen, so every widget, font
// and image is that many times bigger. 1 = native pixels. Touch positions are divided to match (see snapshot).
let RENDER_SCALE: int = 2;
let nativeW: int = 0;             // screen size of the window, read before the buffers are shrunk
let nativeH: int = 0;
// Buffer size for the current window. 0 (before a window exists) means "native size" to Android.
function bufferW() => int { return nativeW / RENDER_SCALE; }
function bufferH() => int { return nativeH / RENDER_SCALE; }

// ---- program thread only (filled by snapshot) ----
let snapWin: void* = nullptr;
let snapGen: int = 0;
let snapW: int = 0;
let snapH: int = 0;
let snapX: float = 0.0;
let snapY: float = 0.0;
let snapDown: int = 0;
let snapCount: int = 0;
let snapWheelX: float = 0.0;
let snapWheelY: float = 0.0;
let snapFinishing: int = 0;
let snapFocus: int = 0;
let snapResumed: int = 0;
let snapKeys: u8[512];

function lock() => void {
    while (atomic_cmpxchg_i64(&lockWord, 0 as i64, 1 as i64) != (0 as i64)) { usleep(20); }
}
function unlock() => void { atomic_store_i64(&lockWord, 0 as i64); }

// ---------------------------------------------------------------------------------------------
// UI thread side (called from App.os)
// ---------------------------------------------------------------------------------------------
function windowCreated(w: void*) => void {
    nativeW = ANativeWindow_getWidth(w);
    nativeH = ANativeWindow_getHeight(w);
    lock(); curWin = w; gen = gen + 1; unlock();
}

// Rotation / split-screen: the native window survives (configChanges in the manifest), so its size changes without windowCreated.
// Re-read the screen size and bump `gen`: the program thread then runs bindSurface(), which sets the buffer geometry for the new size.
// (Without this the old portrait-sized buffer is just stretched over the landscape screen.)
function windowResized(w: void*) => void {
    let nw: int = ANativeWindow_getWidth(w);
    let nh: int = ANativeWindow_getHeight(w);
    lock();
    if (nw != nativeW || nh != nativeH) { nativeW = nw; nativeH = nh; gen = gen + 1; }
    unlock();
}

// The system needs the window back as soon as this returns, so wait until the program thread has dropped its surface.
function windowDestroyed(w: void*) => void {
    lock(); curWin = nullptr; gen = gen + 1; let g: int = gen; let alive: int = running; unlock();
    let waited: int = 0;
    let done: bool = alive == 0;
    while (!done && waited < 1500) {
        lock(); if (ackedGen >= g) done = true; unlock();
        if (!done) { usleep(1000); waited = waited + 1; }
    }
}

function setFocus(v: int) => void { lock(); focusFlag = v; unlock(); }
function setResumed(v: int) => void { lock(); resumedFlag = v; unlock(); }
function activityCreated() => void { lock(); finishing = 0; unlock(); }
function activityDestroyed() => void { lock(); finishing = 1; unlock(); }

// 1 if a program thread is already running; otherwise marks it as running and returns 0 (the caller starts it).
function programStarting() => int {
    lock(); let r: int = running; if (running == 0) running = 1; unlock();
    return r;
}
function programFinished() => void { lock(); running = 0; unlock(); }

// Android key code -> GLFW key code (0 = not mapped). Letters and digits are the ones the Canvas text input uses.
function mapKey(c: int) => int {
    let r: int = 0;
    if (c >= 29 && c <= 54) r = 65 + (c - 29);          // A..Z
    else if (c >= 7 && c <= 16) r = 48 + (c - 7);       // 0..9
    else if (c == 62) r = 32;                           // space
    else if (c == 66) r = 257;                          // enter
    else if (c == 160) r = 335;                         // keypad enter
    else if (c == 61) r = 258;                          // tab
    else if (c == 67) r = 259;                          // backspace
    else if (c == 112) r = 261;                         // forward delete
    else if (c == 111) r = 256;                         // escape
    else if (c == 19) r = 265;                          // up
    else if (c == 20) r = 264;                          // down
    else if (c == 21) r = 263;                          // left
    else if (c == 22) r = 262;                          // right
    else if (c == 122) r = 268;                         // home
    else if (c == 123) r = 269;                         // end
    else if (c == 59) r = 340;                          // left shift
    else if (c == 60) r = 344;                          // right shift
    else if (c == 113) r = 341;                         // left ctrl
    else if (c == 114) r = 345;                         // right ctrl
    else if (c == 57) r = 342;                          // left alt
    else if (c == 58) r = 346;                          // right alt
    else if (c == 55) r = 44;                           // ,
    else if (c == 56) r = 46;                           // .
    else if (c == 69) r = 45;                           // -
    else if (c == 70) r = 61;                           // =
    else if (c == 71) r = 91;                           // [
    else if (c == 72) r = 93;                           // ]
    else if (c == 73) r = 92;                           // backslash
    else if (c == 74) r = 59;                           // ;
    else if (c == 75) r = 39;                           // '
    else if (c == 76) r = 47;                           // /
    else if (c == 68) r = 96;                           // `
    else if (c == 77) r = 50;                           // @  (sent with shift, see impliedShift)
    else if (c == 18) r = 51;                           // #
    else if (c == 17) r = 56;                           // *
    else if (c == 81) r = 61;                           // +
    return r;
}

// On-screen keyboards have their own key codes for some shifted characters.
function impliedShift(c: int) => bool { return c == 77 || c == 18 || c == 17 || c == 81; }

// Decodes one AInputEvent. Returns 1 when the event was used (finish it as handled), 0 to let the system have it
// (Back must stay unhandled so it still closes the activity).
function handleInput(e: void*) => int {
    let handled: int = 0;
    let t: int = AInputEvent_getType(e);
    if (t == 2) {                                                   // motion: touch, mouse, scroll
        let a: int = AMotionEvent_getAction(e) & 255;
        let x: float = AMotionEvent_getX(e, 0 as u64);
        let y: float = AMotionEvent_getY(e, 0 as u64);
        let n: int = AMotionEvent_getPointerCount(e) as int;
        let hs: float = 0.0; let vs: float = 0.0;
        if (a == 8) { hs = AMotionEvent_getAxisValue(e, 10, 0 as u64); vs = AMotionEvent_getAxisValue(e, 9, 0 as u64); }
        lock();
        touchX = x; touchY = y; touchCount = n;
        if (a == 0 || a == 5) { touchDown = 1; touchLatch = 1; }
        else if (a == 1 || a == 3) { touchDown = 0; touchCount = 0; }
        else if (a == 6) { if (n <= 1) { touchDown = 0; touchCount = 0; } else { touchCount = n - 1; } }
        else if (a == 8) { wheelX = wheelX + hs; wheelY = wheelY + vs; }
        unlock();
        handled = 1;
    } else if (t == 1) {                                            // key
        let act: int = AKeyEvent_getAction(e);
        let code: int = AKeyEvent_getKeyCode(e);
        let g: int = mapKey(code);
        // an on-screen keyboard may report shift only as a modifier, without a shift key event
        let shifted: bool = (AKeyEvent_getMetaState(e) & 1) != 0 || impliedShift(code);
        if (g > 0 && g < 512) {
            lock();
            if (act == 0) { kDown[g] = 1 as u8; kLatch[g] = 1 as u8; if (shifted) kLatch[340] = 1 as u8; }
            else if (act == 1) { kDown[g] = 0 as u8; }
            unlock();
            handled = 1;
        }
    }
    return handled;
}

// ---------------------------------------------------------------------------------------------
// program thread side (called from c/glfw.os)
// ---------------------------------------------------------------------------------------------
function generation() => int { lock(); let g: int = gen; unlock(); return g; }

function ack(g: int) => void { lock(); if (g > ackedGen) ackedGen = g; unlock(); }

// Blocks until the activity has a window (the program thread starts before the window exists).
function waitForWindow(ms: int) => bool {
    let waited: int = 0;
    let have: bool = false;
    while (!have && waited < ms) {
        lock(); if (curWin != nullptr) have = true; unlock();
        if (!have) { usleep(10000); waited = waited + 10; }
    }
    return have;
}

// Copies the shared state for this frame and clears what is "taken" (taps, wheel).
function snapshot() => void {
    lock();
    snapWin = curWin; snapGen = gen;
    snapX = touchX / (RENDER_SCALE as float); snapY = touchY / (RENDER_SCALE as float); snapCount = touchCount;
    snapDown = touchDown;
    if (touchLatch != 0) snapDown = 1;
    touchLatch = 0;
    snapWheelX = wheelX; snapWheelY = wheelY; wheelX = 0.0; wheelY = 0.0;
    snapFinishing = finishing; snapFocus = focusFlag; snapResumed = resumedFlag;
    let k: int = 0;
    while (k < 512) {
        snapKeys[k] = kDown[k];
        if (kLatch[k] != 0) { snapKeys[k] = 1 as u8; kLatch[k] = 0 as u8; }
        k = k + 1;
    }
    if (curWin != nullptr) { snapW = bufferW(); snapH = bufferH(); }   // not ANativeWindow_getWidth: it still reports the screen size
    else { snapW = 0; snapH = 0; }
    unlock();
}

function sWin() => void* { return snapWin; }
function sGen() => int { return snapGen; }
function sW() => int { return snapW; }
function sH() => int { return snapH; }
function sX() => float { return snapX; }
function sY() => float { return snapY; }
function sDown() => int { return snapDown; }
function sCount() => int { return snapCount; }
function sWheelX() => float { return snapWheelX; }
function sWheelY() => float { return snapWheelY; }
function sFinishing() => int { return snapFinishing; }
function sFocus() => int { return snapFocus; }
function sResumed() => int { return snapResumed; }
function sKey(k: int) => int { if (k < 0 || k >= 512) return 0; return snapKeys[k] as int; }

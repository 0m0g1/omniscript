// standard/1/platform/android/c/jni.os: the little of JNI that an app without Java code needs.
// The program thread is not a Java thread: start() attaches it, detach() must run before it ends (App.os does).
// JNI is a table of function pointers; the numbers below are the slots in jni.h.
// Object arguments are passed as an array of u64 (the jvalue union). Wrap work in push()/pop() so local
// references are freed: an attached native thread never returns to Java, so nothing else frees them.

let envPtr: void* = nullptr;

function slot(obj: void*, i: int) => void* {
    let table: void** = *(obj as void***);
    return table[i];
}

// vm = ANativeActivity.vm
function start(vm: void*) => bool {
    if (envPtr != nullptr) return true;
    if (vm == nullptr) return false;
    let f: fn(void*, void**, void*) => int = slot(vm, 4) as fn(void*, void**, void*) => int;
    if (f(vm, &envPtr, nullptr) != 0) envPtr = nullptr;
    return envPtr != nullptr;
}
function detach(vm: void*) => void {
    if (envPtr == nullptr || vm == nullptr) return;
    let f: fn(void*) => int = slot(vm, 5) as fn(void*) => int;
    f(vm);
    envPtr = nullptr;
}

// True if the last call threw; the exception is cleared so later calls work.
function failed() => bool {
    let check: fn(void*) => u8 = slot(envPtr, 228) as fn(void*) => u8;
    if (check(envPtr) == (0 as u8)) return false;
    let clr: fn(void*) => void = slot(envPtr, 17) as fn(void*) => void;
    clr(envPtr);
    return true;
}
function push() => void { let f: fn(void*, int) => int = slot(envPtr, 19) as fn(void*, int) => int; f(envPtr, 32); }
function pop() => void { let f: fn(void*, void*) => void* = slot(envPtr, 20) as fn(void*, void*) => void*; f(envPtr, nullptr); }

function findClass(name: char*) => void* {
    let f: fn(void*, char*) => void* = slot(envPtr, 6) as fn(void*, char*) => void*;
    let c: void* = f(envPtr, name);
    if (failed()) return nullptr;
    return c;
}
function str(s: char*) => void* {
    let f: fn(void*, char*) => void* = slot(envPtr, 167) as fn(void*, char*) => void*;
    return f(envPtr, s);
}
function objectArray(n: int, cls: void*) => void* {
    let f: fn(void*, int, void*, void*) => void* = slot(envPtr, 172) as fn(void*, int, void*, void*) => void*;
    return f(envPtr, n, cls, nullptr);
}
function setElement(arr: void*, i: int, v: void*) => void {
    let f: fn(void*, void*, int, void*) => void = slot(envPtr, 174) as fn(void*, void*, int, void*) => void;
    f(envPtr, arr, i, v);
}

function classOf(obj: void*) => void* {
    let f: fn(void*, void*) => void* = slot(envPtr, 31) as fn(void*, void*) => void*;
    return f(envPtr, obj);
}
function methodId(cls: void*, name: char*, sig: char*, isStatic: bool) => void* {
    let i: int = 33;
    if (isStatic) i = 113;
    let f: fn(void*, void*, char*, char*) => void* = slot(envPtr, i) as fn(void*, void*, char*, char*) => void*;
    let m: void* = f(envPtr, cls, name, sig);
    if (failed()) return nullptr;
    return m;
}

// Instance calls: look the method up on the object's class. A missing method or object gives nullptr / false.
function callObject(obj: void*, name: char*, sig: char*, args: u64*) => void* {
    if (obj == nullptr) return nullptr;
    let m: void* = methodId(classOf(obj), name, sig, false);
    if (m == nullptr) return nullptr;
    let f: fn(void*, void*, void*, u64*) => void* = slot(envPtr, 36) as fn(void*, void*, void*, u64*) => void*;
    let r: void* = f(envPtr, obj, m, args);
    if (failed()) return nullptr;
    return r;
}
function callInt(obj: void*, name: char*, sig: char*, args: u64*) => int {
    if (obj == nullptr) return 0 - 1;
    let m: void* = methodId(classOf(obj), name, sig, false);
    if (m == nullptr) return 0 - 1;
    let f: fn(void*, void*, void*, u64*) => int = slot(envPtr, 51) as fn(void*, void*, void*, u64*) => int;
    let r: int = f(envPtr, obj, m, args);
    if (failed()) return 0 - 1;
    return r;
}
function callBool(obj: void*, name: char*, sig: char*, args: u64*) => bool {
    if (obj == nullptr) return false;
    let m: void* = methodId(classOf(obj), name, sig, false);
    if (m == nullptr) return false;
    let f: fn(void*, void*, void*, u64*) => u8 = slot(envPtr, 39) as fn(void*, void*, void*, u64*) => u8;
    let r: u8 = f(envPtr, obj, m, args);
    if (failed()) return false;
    return r != (0 as u8);
}
// Returns true when the method ran without throwing.
function callVoid(obj: void*, name: char*, sig: char*, args: u64*) => bool {
    if (obj == nullptr) return false;
    let m: void* = methodId(classOf(obj), name, sig, false);
    if (m == nullptr) return false;
    let f: fn(void*, void*, void*, u64*) => void = slot(envPtr, 63) as fn(void*, void*, void*, u64*) => void;
    f(envPtr, obj, m, args);
    return !failed();
}

function staticObject(cls: void*, name: char*, sig: char*, args: u64*) => void* {
    if (cls == nullptr) return nullptr;
    let m: void* = methodId(cls, name, sig, true);
    if (m == nullptr) return nullptr;
    let f: fn(void*, void*, void*, u64*) => void* = slot(envPtr, 116) as fn(void*, void*, void*, u64*) => void*;
    let r: void* = f(envPtr, cls, m, args);
    if (failed()) return nullptr;
    return r;
}
function staticBool(cls: void*, name: char*, sig: char*, args: u64*) => bool {
    if (cls == nullptr) return false;
    let m: void* = methodId(cls, name, sig, true);
    if (m == nullptr) return false;
    let f: fn(void*, void*, void*, u64*) => u8 = slot(envPtr, 119) as fn(void*, void*, void*, u64*) => u8;
    let r: u8 = f(envPtr, cls, m, args);
    if (failed()) return false;
    return r != (0 as u8);
}
function staticIntField(cls: void*, name: char*) => int {
    if (cls == nullptr) return 0;
    let g: fn(void*, void*, char*, char*) => void* = slot(envPtr, 144) as fn(void*, void*, char*, char*) => void*;
    let id: void* = g(envPtr, cls, name, "I");
    if (failed() || id == nullptr) return 0;
    let f: fn(void*, void*, void*) => int = slot(envPtr, 150) as fn(void*, void*, void*) => int;
    return f(envPtr, cls, id);
}
function construct(cls: void*, sig: char*, args: u64*) => void* {
    if (cls == nullptr) return nullptr;
    let m: void* = methodId(cls, "<init>", sig, false);
    if (m == nullptr) return nullptr;
    let f: fn(void*, void*, void*, u64*) => void* = slot(envPtr, 30) as fn(void*, void*, void*, u64*) => void*;
    let r: void* = f(envPtr, cls, m, args);
    if (failed()) return nullptr;
    return r;
}

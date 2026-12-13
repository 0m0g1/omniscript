// standard/1/platform/android/App.os
// NativeActivity glue: Android loads the .so and calls ANativeActivity_onCreate. The program (its top-level
// code and main) then runs on its own thread, so the UI thread is never blocked.
//
// The callbacks below run on the UI thread and only record what happened in Host.os; the program thread picks it
// up through the GLFW-compatible layer (c/glfw.os), so Canvas, Window and Vulkan code is the same as on desktop.
//
//   module App = import "standard/1/App.os";   // in the entry file of an Android app

module H = import "standard/1/Host.os";

extern "C" fn pthread_create(thread: u64*, attr: void*, start: void*, arg: void*) => int;
extern "C" fn pthread_detach(thread: u64) => int;
extern "C" fn __omni_run_program() => void;    // filled in by the compiler: initialises globals, runs main

extern "C" fn ALooper_forThread() => void*;
extern "C" fn AInputQueue_attachLooper(queue: void*, looper: void*, ident: int, callback: void*, data: void*) => void;
extern "C" fn AInputQueue_detachLooper(queue: void*) => void;
extern "C" fn AInputQueue_getEvent(queue: void*, event: void**) => int;
extern "C" fn AInputQueue_preDispatchEvent(queue: void*, event: void*) => int;
extern "C" fn AInputQueue_finishEvent(queue: void*, event: void*, handled: int) => void;

// Layout of the NDK's ANativeActivityCallbacks: the order of the fields matters.
struct ActivityCallbacks {
    onStart: void*;
    onResume: void*;
    onSaveInstanceState: void*;
    onPause: void*;
    onStop: void*;
    onDestroy: void*;
    onWindowFocusChanged: void*;
    onNativeWindowCreated: void*;
    onNativeWindowResized: void*;
    onNativeWindowRedrawNeeded: void*;
    onNativeWindowDestroyed: void*;
    onInputQueueCreated: void*;
    onInputQueueDestroyed: void*;
    onContentRectChanged: void*;
    onConfigurationChanged: void*;
    onLowMemory: void*;
}

struct Activity {
    callbacks: ActivityCallbacks*;   // first field of ANativeActivity; the rest is not needed here
}

function runProgram(arg: void*) => void* {
    __omni_run_program();
    H.programFinished();
    return nullptr;
}

// Every input event must be finished, or Android reports "app isn't responding" after a touch.
// Handled events are consumed; the rest (Back, volume keys, unmapped keys) go back to the system.
function drainInput(fd: int, events: int, queue: void*) => int {
    let event: void* = nullptr;
    while (AInputQueue_getEvent(queue, &event) >= 0) {
        if (AInputQueue_preDispatchEvent(queue, event) == 0) {
            AInputQueue_finishEvent(queue, event, H.handleInput(event));
        }
    }
    return 1;   // keep listening
}

function cbInputCreated(activity: void*, queue: void*) => void {
    AInputQueue_attachLooper(queue, ALooper_forThread(), 1, drainInput as void*, queue);
}

function cbInputDestroyed(activity: void*, queue: void*) => void {
    AInputQueue_detachLooper(queue);
}

module Dbg = import "standard/1/c/console.os";
function cbWindowCreated(activity: void*, window: void*) => void {
    let info: [160]char;
    Dbg.snprintf(&info as char*, 160, "app: activity %p, window %p", activity, window);
    Dbg.logWrite(4, "omniscript", &info as char*);
    H.windowCreated(window);
}
function cbWindowResized(activity: void*, window: void*) => void { }      // the size is read from the window every frame
function cbWindowRedrawNeeded(activity: void*, window: void*) => void { }
function cbWindowDestroyed(activity: void*, window: void*) => void { H.windowDestroyed(window); }
function cbFocusChanged(activity: void*, focus: int) => void { H.setFocus(focus); }
function cbResumed(activity: void*) => void { H.setResumed(1); }
function cbPaused(activity: void*) => void { H.setResumed(0); }
function cbDestroyed(activity: void*) => void { H.activityDestroyed(); }

export "C" function ANativeActivity_onCreate(activity: Activity*, savedState: void*, savedSize: u64) => void {
    activity.callbacks.onInputQueueCreated = cbInputCreated as void*;
    activity.callbacks.onInputQueueDestroyed = cbInputDestroyed as void*;
    activity.callbacks.onNativeWindowCreated = cbWindowCreated as void*;
    activity.callbacks.onNativeWindowResized = cbWindowResized as void*;
    activity.callbacks.onNativeWindowRedrawNeeded = cbWindowRedrawNeeded as void*;
    activity.callbacks.onNativeWindowDestroyed = cbWindowDestroyed as void*;
    activity.callbacks.onWindowFocusChanged = cbFocusChanged as void*;
    activity.callbacks.onResume = cbResumed as void*;
    activity.callbacks.onPause = cbPaused as void*;
    activity.callbacks.onDestroy = cbDestroyed as void*;
    H.activityCreated();

    // Android can recreate the activity inside the same process: the program must run only once at a time.
    // (If it already ran to the end, a new launch starts it again.)
    if (H.programStarting() == 0) {
        let thread: u64 = 0 as u64;
        pthread_create(&thread, nullptr, runProgram as void*, nullptr);
        pthread_detach(thread);
    }
}

// standard/1/platform/android/App.os
// NativeActivity glue: Android loads the .so and calls ANativeActivity_onCreate. The program (its top-level
// code and main) then runs on its own thread, so the UI thread is never blocked.
//
//   module App = import "standard/1/App.os";   // in the entry file of an Android app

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

let started: bool = false;

function runProgram(arg: void*) => void* {
    __omni_run_program();
    return nullptr;
}

// Every input event must be finished, or Android reports "app isn't responding" after a touch.
function drainInput(fd: int, events: int, queue: void*) => int {
    let event: void* = nullptr;
    while (AInputQueue_getEvent(queue, &event) >= 0) {
        if (AInputQueue_preDispatchEvent(queue, event) == 0) {
            AInputQueue_finishEvent(queue, event, 0);   // 0: not handled, so Back still works
        }
    }
    return 1;   // keep listening
}

function inputCreated(activity: void*, queue: void*) => void {
    AInputQueue_attachLooper(queue, ALooper_forThread(), 1, drainInput as void*, queue);
}

function inputDestroyed(activity: void*, queue: void*) => void {
    AInputQueue_detachLooper(queue);
}

export "C" function ANativeActivity_onCreate(activity: Activity*, savedState: void*, savedSize: u64) => void {
    activity.callbacks.onInputQueueCreated = inputCreated as void*;
    activity.callbacks.onInputQueueDestroyed = inputDestroyed as void*;

    // Android can recreate the activity inside the same process: the program must start only once.
    if (!started) {
        started = true;
        let thread: u64 = 0 as u64;
        pthread_create(&thread, nullptr, runProgram as void*, nullptr);
        pthread_detach(thread);
    }
}

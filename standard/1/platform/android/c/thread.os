// standard/1/platform/android/c/thread.os
// Android overlay of standard/1/c/thread.os: the same Win32 names, implemented with pthreads (bionic, 64-bit).
// Thread.os is written against the Win32 shapes, so this file fakes them:
//   * Mutex.cs is [40]u8 = sizeof(pthread_mutex_t) on 64-bit bionic, so a recursive pthread mutex lives in it directly.
//   * Cond.cv is only [8]u8 but pthread_cond_t is 48 bytes, so InitializeConditionVariable allocates the real
//     pthread_cond_t on the heap and stores the pointer in the 8 bytes. Cond has no free(), so each Cond leaks 64 bytes.
//   * Thread handles are the pthread_t value itself; CloseHandle does nothing.
// GAP (see GAPS.md): the proper fix is a platform-split Thread.os with its own struct sizes, not a shim.

extern "C" fn pthread_create(thread: u64*, attr: void*, start: void*, arg: void*) => int;
extern "C" fn pthread_join(thread: u64, ret: void*) => int;
extern "C" fn pthread_mutexattr_init(a: void*) => int;
extern "C" fn pthread_mutexattr_settype(a: void*, kind: int) => int;
extern "C" fn pthread_mutexattr_destroy(a: void*) => int;
extern "C" fn pthread_mutex_init(m: void*, a: void*) => int;
extern "C" fn pthread_mutex_lock(m: void*) => int;
extern "C" fn pthread_mutex_trylock(m: void*) => int;
extern "C" fn pthread_mutex_unlock(m: void*) => int;
extern "C" fn pthread_mutex_destroy(m: void*) => int;
extern "C" fn pthread_cond_init(c: void*, a: void*) => int;
extern "C" fn pthread_cond_wait(c: void*, m: void*) => int;
extern "C" fn pthread_cond_timedwait(c: void*, m: void*, ts: i64*) => int;
extern "C" fn pthread_cond_signal(c: void*) => int;
extern "C" fn pthread_cond_broadcast(c: void*) => int;
extern "C" fn gettid() => int;
extern "C" fn sched_yield() => int;
extern "C" fn usleep(us: uint) => int;
extern "C" fn sysconf(name: int) => i64;
extern "C" fn clock_gettime(clock: int, ts: i64*) => int;
extern "C" fn malloc(size: u64) => void*;

function CreateThread(attr: void*, stack: u64, entry: void*, arg: void*, flags: u32, id: u32*) => void* {
    let t: u64 = 0 as u64;
    if (pthread_create(&t, nullptr, entry, arg) != 0) return nullptr;
    return t as void*;
}

// Only the infinite wait (join) is used by Thread.os. A finite wait is not supported: it reports WAIT_TIMEOUT.
function WaitForSingleObject(h: void*, ms: u32) => u32 {
    if ((ms as i64) == 4294967295) {
        pthread_join(h as u64, nullptr);
        return 0 as u32;
    }
    return 258 as u32;
}

function CloseHandle(h: void*) => int { return 1; }
function Sleep(ms: u32) => void { usleep(ms * 1000); }
function GetCurrentThreadId() => u32 { return gettid() as u32; }

// ---- critical section -> recursive pthread mutex (a Win32 critical section can be entered again by its owner) ----
function InitializeCriticalSection(cs: void*) => void {
    let a: [8]u8;                                        // pthread_mutexattr_t is 4 bytes
    pthread_mutexattr_init(&a as void*);
    pthread_mutexattr_settype(&a as void*, 1);           // PTHREAD_MUTEX_RECURSIVE
    pthread_mutex_init(cs, &a as void*);
    pthread_mutexattr_destroy(&a as void*);
}
function EnterCriticalSection(cs: void*) => void { pthread_mutex_lock(cs); }
function TryEnterCriticalSection(cs: void*) => int {
    if (pthread_mutex_trylock(cs) == 0) return 1;
    return 0;
}
function LeaveCriticalSection(cs: void*) => void { pthread_mutex_unlock(cs); }
function DeleteCriticalSection(cs: void*) => void { pthread_mutex_destroy(cs); }

// ---- condition variable: the 8 bytes hold a pointer to a heap pthread_cond_t ----
function condOf(cv: void*) => void* {
    let slot: u64* = cv as u64*;
    let p: u64 = *slot;
    return p as void*;
}
function InitializeConditionVariable(cv: void*) => void {
    let c: void* = malloc(64 as u64);
    pthread_cond_init(c, nullptr);
    let slot: u64* = cv as u64*;
    *slot = c as u64;
}
// ms = 0xFFFFFFFF waits forever. Returns 0 on timeout, 1 otherwise (Win32 convention).
function SleepConditionVariableCS(cv: void*, cs: void*, ms: u32) => int {
    let c: void* = condOf(cv);
    if ((ms as i64) == 4294967295) {
        pthread_cond_wait(c, cs);
        return 1;
    }
    let ts: i64[2];
    clock_gettime(0, &ts[0]);                            // CLOCK_REALTIME: bionic condition variables use it by default
    let wait: i64 = ms as i64;
    let ns: i64 = ts[1] + (wait % 1000) * 1000000;
    ts[0] = ts[0] + wait / 1000 + ns / 1000000000;
    ts[1] = ns % 1000000000;
    if (pthread_cond_timedwait(c, cs, &ts[0]) == 110) return 0;   // ETIMEDOUT
    return 1;
}
function WakeConditionVariable(cv: void*) => void { pthread_cond_signal(condOf(cv)); }
function WakeAllConditionVariable(cv: void*) => void { pthread_cond_broadcast(condOf(cv)); }

function SwitchToThread() => int { sched_yield(); return 1; }
function GetActiveProcessorCount(group: u16) => u32 { return sysconf(97) as u32; }   // bionic _SC_NPROCESSORS_ONLN

// Atomics are LLVM instructions, same as the Win32 file.
intrinsic fn atomic_add_i64(p: i64*, v: i64) => i64;
intrinsic fn atomic_xchg_i64(p: i64*, v: i64) => i64;
intrinsic fn atomic_cmpxchg_i64(p: i64*, expected: i64, desired: i64) => i64;
intrinsic fn atomic_load_i64(p: i64*) => i64;
intrinsic fn atomic_store_i64(p: i64*, v: i64) => void;

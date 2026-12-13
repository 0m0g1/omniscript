// standard/1/platform/android/SoftKeyboard.os (Android overlay of standard/1/SoftKeyboard.os)
// Shows / hides the on-screen keyboard through InputMethodManager. What is typed arrives as ordinary key events
// (Host.handleInput), so only characters that have a key code come through: plain ASCII.
module J = import "standard/1/c/jni.os";
module H = import "standard/1/Host.os";

function toggle(on: bool) => void {
    if (!J.start(H.javaVm())) return;
    J.push();
    let a: u64[2];
    a[0] = J.str("input_method") as u64;
    let imm: void* = J.callObject(H.activityObject(), "getSystemService", "(Ljava/lang/String;)Ljava/lang/Object;", &a[0]);
    let window: void* = J.callObject(H.activityObject(), "getWindow", "()Landroid/view/Window;", nullptr);
    let view: void* = J.callObject(window, "getDecorView", "()Landroid/view/View;", nullptr);
    if (imm != nullptr && view != nullptr) {
        if (on) {
            a[0] = view as u64;
            a[1] = 2 as u64;                            // SHOW_FORCED: there is no Java text field to attach to
            J.callBool(imm, "showSoftInput", "(Landroid/view/View;I)Z", &a[0]);
        } else {
            a[0] = J.callObject(view, "getWindowToken", "()Landroid/os/IBinder;", nullptr) as u64;
            a[1] = 0 as u64;
            J.callBool(imm, "hideSoftInputFromWindow", "(Landroid/os/IBinder;I)Z", &a[0]);
        }
    }
    J.pop();
}
function show() => void { toggle(true); }
function hide() => void { toggle(false); }

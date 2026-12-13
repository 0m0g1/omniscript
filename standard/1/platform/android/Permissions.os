// standard/1/platform/android/Permissions.os (Android overlay of standard/1/Permissions.os)
// Runtime permissions through JNI. Call from the program thread. Requests return at once: the user answers in a
// system dialog or settings page, so poll has() / hasStorage() afterwards.
// Only permissions listed in the APK manifest can be granted (the packager lists the storage ones).
module J = import "standard/1/c/jni.os";
module H = import "standard/1/Host.os";

function sdk() => int { return J.staticIntField(J.findClass("android/os/Build$VERSION"), "SDK_INT"); }

// name is the full Android name, such as "android.permission.READ_EXTERNAL_STORAGE".
function has(name: char*) => bool {
    if (!J.start(H.javaVm())) return false;
    J.push();
    let a: u64[1];
    a[0] = J.str(name) as u64;
    let r: int = J.callInt(H.activityObject(), "checkSelfPermission", "(Ljava/lang/String;)I", &a[0]);
    J.pop();
    return r == 0;
}

function request(name: char*) => void {
    if (!J.start(H.javaVm())) return;
    J.push();
    let list: void* = J.objectArray(1, J.findClass("java/lang/String"));
    J.setElement(list, 0, J.str(name));
    let a: u64[2];
    a[0] = list as u64;
    a[1] = 1 as u64;
    J.callVoid(H.activityObject(), "requestPermissions", "([Ljava/lang/String;I)V", &a[0]);
    J.pop();
}

// Reading and writing anywhere in shared storage. Android 11+: "All files access" (a settings page).
// Android 10: the ordinary storage permission dialog.
function hasStorage() => bool {
    if (!J.start(H.javaVm())) return false;
    J.push();
    let r: bool = false;
    if (sdk() >= 30) {
        r = J.staticBool(J.findClass("android/os/Environment"), "isExternalStorageManager", "()Z", nullptr);
    } else {
        r = has("android.permission.WRITE_EXTERNAL_STORAGE");
    }
    J.pop();
    return r;
}

function openSettings(action: char*) => bool {
    let pkg: void* = J.callObject(H.activityObject(), "getPackageName", "()Ljava/lang/String;", nullptr);
    let chars: void* = J.callObject(J.str("package:"), "concat", "(Ljava/lang/String;)Ljava/lang/String;", &pkg as u64*);
    let a: u64[2];
    a[0] = chars as u64;
    let uri: void* = J.staticObject(J.findClass("android/net/Uri"), "parse", "(Ljava/lang/String;)Landroid/net/Uri;", &a[0]);
    a[0] = J.str(action) as u64;
    a[1] = uri as u64;
    let intent: void* = J.construct(J.findClass("android/content/Intent"), "(Ljava/lang/String;Landroid/net/Uri;)V", &a[0]);
    if (intent == nullptr) return false;
    a[0] = intent as u64;
    return J.callVoid(H.activityObject(), "startActivity", "(Landroid/content/Intent;)V", &a[0]);
}

function requestStorage() => void {
    if (!J.start(H.javaVm())) return;
    J.push();
    if (sdk() >= 30) {
        openSettings("android.settings.MANAGE_APP_ALL_FILES_ACCESS_PERMISSION");
    } else {
        request("android.permission.WRITE_EXTERNAL_STORAGE");   // grants read as well
    }
    J.pop();
}

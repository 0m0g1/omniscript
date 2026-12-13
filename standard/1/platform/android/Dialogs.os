// standard/1/platform/android/Dialogs.os  (Android overlay of standard/1/Dialogs.os)
// The Win32 common dialogs do not exist on Android. Every call behaves as "the user cancelled" (returns "").
// A real picker needs the Storage Access Framework (a Java intent), which a NativeActivity cannot start without JNI.
// Until then put ROMs in a folder and set the ROM path / data folder in the program.

function openFile(title: char*, desc: char*, pattern: char*) => char* { return ""; }
function saveFile(title: char*, desc: char*, pattern: char*) => char* { return ""; }
function pickFolder(title: char*) => char* { return ""; }

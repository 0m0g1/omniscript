// standard/1/SoftKeyboard.os: the on-screen keyboard. Desktop systems have a real one, so this does nothing.
// Android has its own file (platform/android/SoftKeyboard.os). Canvas calls it for focused text boxes.
function show() => void { }
function hide() => void { }

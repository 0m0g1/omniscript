// examples/android/canvas_touch.os -- the desktop Canvas on a phone: draw rects, circles and text, follow the finger.
// The same code runs on Windows and Linux. Pick the backend with API: API_GL (OpenGL ES 3 on Android),
// API_SOFTWARE (CPU rasteriser shown through a GL texture) or API_VULKAN (embedded SPIR-V, no shaders folder needed).
//
//   Osengine examples/android/canvas_touch.os --target android -o canvas_touch.apk
//
// The APK build imports the Android entry glue (App.os) by itself. Not compiled or run yet.
module C = import "standard/1/Canvas.os";

function main() => int {
    let app: C.Canvas;
    if (!app.init()) return 1;
    let win: C.Win* = app.createWindowEx("Canvas on Android", 800, 600, C.API_GL);
    if (win == nullptr) return 2;
    let pen: C.Pen2D* = win.context2d();

    while (app.frame()) {
        let w: float = win.width() as float;
        let h: float = win.height() as float;
        if (win.active) {                                      // false while the app is in the background
            pen.fillRect(0.0, 0.0, w, 72.0, 0x2A2F3AFF);
            pen.text(16.0, 24.0, "touch the screen", 0xFFFFFFFF);
            if (win.mouseDown()) {                             // a finger is the left mouse button
                pen.circle(win.mx, win.my, 60.0, 0x4FC3F7FF);
            } else {
                pen.circle(win.mx, win.my, 24.0, 0x8888AAFF);
            }
            pen.fillRect(w - 96.0, h - 96.0, 80.0, 80.0, 0xFFB74DFF);
        }
        app.present();
    }
    app.quit();
    return 0;
}

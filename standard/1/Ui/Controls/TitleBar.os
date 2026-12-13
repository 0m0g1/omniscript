// standard/1/Ui/Controls/TitleBar.os  (included by Ui.os; use as Ui.TitleBar)
// A custom title bar made of Ui nodes, for a window without the OS frame.
//   let bar: UI.TitleBar;
//   bar.init(&ui, win, root, "My App");      // call BEFORE adding other children to root, so the bar is on top
//   bar.setMobile(true);                     // phones/tablets: no minimize/maximize/close, no drag or edge resize
//   ... bar.content is a flex row between the title and the caption buttons: put your own nodes in it
//   each frame, AFTER ui.frame():  bar.update();
// Dragging: press on any part of the bar that is not a control. Mark other clickable nodes with the attribute
// "data-nodrag". Double-click toggles maximize. The window edges resize.
// Limits: this does not provide the OS frame's snapping, shadow or system menu.

let TB_MARGIN: int = 6;          // resize grab zone, screen units
let TB_MIN_W: int = 400;
let TB_MIN_H: int = 300;
let TB_LEFT: int = 1;   let TB_RIGHT: int = 2;   let TB_TOP: int = 4;   let TB_BOTTOM: int = 8;

struct TitleBar {
    ui: Ui* = nullptr; win: C.Win* = nullptr;
    node: Node* = nullptr; title: Node* = nullptr; content: Node* = nullptr;
    minB: Node* = nullptr; maxB: Node* = nullptr; closeB: Node* = nullptr;
    moving: bool = false;
    mobile: bool = false;
    edges: int = 0;                           // edges being resized (TB_* bits), 0 = none
    grabX: int = 0; grabY: int = 0;           // move: cursor inside the window at press
    startX: int = 0; startY: int = 0; startW: int = 0; startH: int = 0;   // resize: window rect at press
    startCX: int = 0; startCY: int = 0;       // resize: cursor in desktop coordinates at press

    init(ui: Ui*, win: C.Win*, root: Node*, text: char*) => void {
        this.ui = ui; this.win = win;
        this.moving = false; this.edges = 0;
        win.setDecorated(false);

        ui.addCss(".tb { height: 36px; flex-shrink: 0; align-items: center; background-color: #181824; }");
        ui.addCss(".tb-title { margin: 0px 12px; color: #8FA8FF; font-weight: bold; white-space: nowrap; }");
        ui.addCss(".tb-btn { width: 46px; height: 36px; padding: 0px; flex-shrink: 0; background-color: #181824; color: #e8e8f0; }");
        ui.addCss(".tb-mobile { height: auto; min-height: 36px; flex-wrap: wrap; padding: 2px 6px; gap: 4px; }");
        ui.addCss(".tb-btn:hover { background-color: #2c2c42; }");
        ui.addCss(".tb-close:hover { background-color: #c42b1c; }");

        this.node = root.row();
        this.node.setAttr("class", "tb");
        this.title = this.node.label(text);
        this.title.setAttr("class", "tb-title");
        this.content = this.node.row();
        this.content.style("flex-grow: 1; min-width: 0px; overflow: hidden; align-items: center; gap: 6px; flex-wrap: wrap;");
        this.minB = this.node.button("_");
        this.minB.setAttr("class", "tb-btn");
        this.maxB = this.node.button("[ ]");
        this.maxB.setAttr("class", "tb-btn");
        this.closeB = this.node.button("X");
        this.closeB.setAttr("class", "tb-btn tb-close");
    }

    // Mobile mode: the OS owns the window, so hide the caption buttons (the tools get the room) and stop move/resize handling.
    setMobile(on: bool) => void {
        this.mobile = on;
        if (on) {
            this.minB.setAttr("hidden", "hidden"); this.maxB.setAttr("hidden", "hidden"); this.closeB.setAttr("hidden", "hidden");
            this.node.setAttr("class", "tb tb-mobile");
        } else {
            this.minB.removeAttr("hidden"); this.maxB.removeAttr("hidden"); this.closeB.removeAttr("hidden");
            this.node.setAttr("class", "tb");
        }
    }

    // Real height of the bar in px (grows past 36 when the tools wrap in mobile mode). Use it instead of a fixed 36 in layout maths.
    height() => int {
        let h: int = this.node.box.h as int;
        if (h < 36) h = 36;
        return h;
    }

    toggleMax() => void {
        if (this.win.isMaximized()) this.win.restore(); else this.win.maximize();
    }

    // true when the element under the mouse is part of the bar and nothing between it and the bar is interactive
    overDragArea() => bool {
        let n: Node* = this.ui.hovered();
        let blocked: bool = false;
        let inBar: bool = false;
        while (n != nullptr && !inBar) {
            if (n == this.node) inBar = true;
            else {
                if (n.ctl != CK_NONE || n.hasAttr("data-nodrag")) blocked = true;
                n = n.parent;
            }
        }
        return inBar && !blocked;
    }

    edgesAt(cx: int, cy: int) => int {
        if (this.win.isMaximized()) return 0;
        if (this.minB.hover || this.maxB.hover || this.closeB.hover) return 0;
        let w: int = this.win.screenW(); let h: int = this.win.screenH();
        if (cx < 0 || cy < 0 || cx >= w || cy >= h) return 0;
        let e: int = 0;
        if (cx < TB_MARGIN) e = e | TB_LEFT;
        if (cx >= w - TB_MARGIN) e = e | TB_RIGHT;
        if (cy < TB_MARGIN) e = e | TB_TOP;
        if (cy >= h - TB_MARGIN) e = e | TB_BOTTOM;
        return e;
    }

    resize(cx: int, cy: int) => void {
        let dx: int = this.win.posX() + cx - this.startCX;
        let dy: int = this.win.posY() + cy - this.startCY;
        let x: int = this.startX; let y: int = this.startY;
        let w: int = this.startW; let h: int = this.startH;
        if ((this.edges & TB_RIGHT) != 0) w = this.startW + dx;
        if ((this.edges & TB_LEFT) != 0) w = this.startW - dx;
        if ((this.edges & TB_BOTTOM) != 0) h = this.startH + dy;
        if ((this.edges & TB_TOP) != 0) h = this.startH - dy;
        if (w < TB_MIN_W) w = TB_MIN_W;
        if (h < TB_MIN_H) h = TB_MIN_H;
        if ((this.edges & TB_LEFT) != 0) x = this.startX + this.startW - w;     // keep the right edge still
        if ((this.edges & TB_TOP) != 0) y = this.startY + this.startH - h;      // keep the bottom edge still
        if (x != this.win.posX() || y != this.win.posY()) this.win.setPos(x, y);
        if (w != this.win.screenW() || h != this.win.screenH()) this.win.setSize(w, h);
    }

    update() => void {
        if (this.mobile) return;
        if (this.minB.pressed) this.win.minimize();
        if (this.maxB.pressed) this.toggleMax();
        if (this.closeB.pressed) this.win.close();

        let cx: int = 0; let cy: int = 0;
        this.win.cursorScreen(&cx, &cy);
        if (!this.win.mouseDown()) { this.moving = false; this.edges = 0; }

        if (this.win.mousePressed()) {
            let e: int = this.edgesAt(cx, cy);
            if (e != 0) {
                this.edges = e;
                this.startX = this.win.posX(); this.startY = this.win.posY();
                this.startW = this.win.screenW(); this.startH = this.win.screenH();
                this.startCX = this.startX + cx; this.startCY = this.startY + cy;
            }
            else if (this.overDragArea()) {
                if (this.win.doubleClicked()) this.toggleMax();
                else { this.moving = true; this.grabX = cx; this.grabY = cy; }
            }
        }

        if (this.edges != 0) this.resize(cx, cy);
        else if (this.moving && (cx != this.grabX || cy != this.grabY)) {
            if (this.win.isMaximized()) {
                // dragging a maximized window restores it, keeping the cursor at the same relative x
                let oldW: int = this.win.screenW();
                let deskX: int = this.win.posX() + cx;
                let deskY: int = this.win.posY() + cy;
                this.win.restore();
                if (oldW > 0) this.grabX = this.grabX * this.win.screenW() / oldW;
                this.win.setPos(deskX - this.grabX, deskY - this.grabY);
            } else {
                this.win.setPos(this.win.posX() + cx - this.grabX, this.win.posY() + cy - this.grabY);
            }
        }

        // resize cursor (corners use the horizontal one)
        let show: int = this.edges;
        if (show == 0) show = this.edgesAt(cx, cy);
        if ((show & (TB_LEFT | TB_RIGHT)) != 0) this.win.setCursor(3);
        else if (show != 0) this.win.setCursor(4);
    }
}

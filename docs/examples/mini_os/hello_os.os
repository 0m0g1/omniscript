// OmniOS stage 3: shell + memory map + graphics (UEFI Graphics Output Protocol)

struct InputKey {
    scan: u16;
    ch: u16;
}

struct TextIn {
    reset: void*;
    read_key: fn(void*, InputKey*) => u64;
}

struct TextOut {
    reset: void*;
    output_string: fn(void*, u16*) => u64;
    test_string: void*;
    query_mode: void*;
    set_mode: void*;
    set_attribute: void*;
    clear_screen: fn(void*) => u64;
}

struct MemDesc {
    kind: u32;
    pad: u32;
    phys: u64;
    virt: u64;
    pages: u64;
    attr: u64;
}

struct BootServices {
    hdr: u8[24];
    raise_tpl: void*;          // 24
    restore_tpl: void*;        // 32
    allocate_pages: void*;     // 40
    free_pages: void*;         // 48
    get_memory_map: fn(u64*, void*, u64*, u64*, u32*) => u64;   // 56
    allocate_pool: fn(u32, u64, u64*) => u64;                   // 64
    free_pool: fn(void*) => u64;                                // 72
    skipped: u8[240];                                           // 80 .. 319 (30 unused services)
    locate_protocol: fn(u8*, void*, u64*) => u64;               // 320
}

struct RuntimeServices {
    hdr: u8[24];
    get_time: void*;
    set_time: void*;
    get_wakeup: void*;
    set_wakeup: void*;
    set_virtual_map: void*;
    convert_pointer: void*;
    get_variable: void*;
    get_next_var: void*;
    set_variable: void*;
    get_next_count: void*;
    reset_system: fn(u32, u64, u64, void*) => u64;
}

struct SystemTable {
    hdr: u8[24];        // header (offset 0)
    vendor: void*;      // 24
    revision: u64;      // 32 (u32 plus padding)
    in_handle: void*;   // 40
    con_in: TextIn*;    // 48
    out_handle: void*;  // 56
    con_out: TextOut*;  // 64
    err_handle: void*;  // 72
    std_err: void*;     // 80
    runtime: RuntimeServices*;  // 88
    boot: BootServices*;        // 96
}

// Graphics Output Protocol (all fields are 4 or 8 bytes, naturally aligned)
struct GopInfo {
    version: u32;       // 0
    width: u32;         // 4
    height: u32;        // 8
    pixfmt: u32;        // 12: 0 = RGB, 1 = BGR, 2 = bitmask, 3 = no framebuffer
    red_mask: u32;      // 16
    green_mask: u32;    // 20
    blue_mask: u32;     // 24
    rsvd_mask: u32;     // 28
    stride: u32;        // 32 (pixels per scan line)
}

struct GopMode {
    max_mode: u32;      // 0
    cur_mode: u32;      // 4
    mode_info: GopInfo*;// 8
    info_size: u64;     // 16
    fb_base: u64;       // 24
    fb_size: u64;       // 32
}

struct GraphicsOutput {
    query_mode: void*;  // 0
    set_mode: void*;    // 8
    blt: void*;         // 16
    mode: GopMode*;     // 24
}

// Our own view of the screen.
struct Gfx {
    ok: u64;            // 1 when a framebuffer was found
    fb: u32*;
    width: u64;
    height: u64;
    stride: u64;
    pixfmt: u64;
    fb_size: u64;
}

// ---------------------------------------------------------------- text output

// Print one UTF-16 character.
function put(out: TextOut*, c: u16) {
    let buf: u16[2];
    buf[0] = c;
    buf[1] = 0;
    out.output_string(out as void*, buf);
}

// Print a zero-terminated ASCII string.
function print(out: TextOut*, s: u8*) {
    let i: u64 = 0;
    while (s[i] != 0) {
        if (s[i] == 10) { put(out, 13); }   // LF needs a CR first
        put(out, s[i] as u16);
        i = i + 1;
    }
}

// Print an unsigned number in decimal.
function print_num(out: TextOut*, v: u64) {
    let digits: u8[20];
    let n: u64 = 0;
    if (v == 0) { put(out, 48); return; }
    while (v > 0) {
        digits[n] = (48 + (v % 10)) as u8;
        v = v / 10;
        n = n + 1;
    }
    while (n > 0) {
        n = n - 1;
        put(out, digits[n] as u16);
    }
}

// Print an unsigned number in hexadecimal (no prefix).
function print_hex(out: TextOut*, v: u64) {
    let digits: u8[16];
    let n: u64 = 0;
    if (v == 0) { put(out, 48); return; }
    while (v > 0) {
        let d: u64 = v % 16;
        if (d < 10) {
            digits[n] = (48 + d) as u8;
        } else {
            digits[n] = (55 + d) as u8;     // 55 + 10 = 'A'
        }
        v = v / 16;
        n = n + 1;
    }
    while (n > 0) {
        n = n - 1;
        put(out, digits[n] as u16);
    }
}

function is(buf: u8*, len: u64, word: u8*) => bool {
    let i: u64 = 0;
    while (word[i] != 0) {
        if (i >= len) { return false; }
        if (buf[i] != word[i]) { return false; }
        i = i + 1;
    }
    return i == len;
}

// ------------------------------------------------------------------- memory

// Read the UEFI memory map and print free RAM and total RAM.
function cmd_mem(out: TextOut*, table: SystemTable*) {
    let size: u64 = 16384;
    let addr: u64 = 0;

    // The map buffer lives in firmware pool memory, not on the stack.
    let st: u64 = table.boot.allocate_pool(2, size, &addr);   // 2 = EfiLoaderData
    if (st != 0) {
        print(out, "allocate_pool failed, status ");
        print_num(out, st);
        print(out, "\n");
        return;
    }
    let buf: u8* = addr as u8*;

    let key: u64 = 0;
    let desc_size: u64 = 0;
    let desc_ver: u32 = 0;
    st = table.boot.get_memory_map(&size, buf as void*, &key, &desc_size, &desc_ver);
    if (st != 0) {
        print(out, "get_memory_map failed, status ");
        print_num(out, st);
        print(out, "\n");
        table.boot.free_pool(buf as void*);
        return;
    }

    let free_pages: u64 = 0;
    let ram_pages: u64 = 0;
    let off: u64 = 0;
    while (off + desc_size <= size) {
        let d: MemDesc* = (buf as u64 + off) as MemDesc*;
        let k: u32 = d.kind;
        // 1-7 = loader/boot/runtime code+data and free RAM, 9 = ACPI reclaim, 10 = ACPI NVS
        if (k >= 1 && k <= 7) { ram_pages = ram_pages + d.pages; }
        if (k == 9 || k == 10) { ram_pages = ram_pages + d.pages; }
        if (k == 7) { free_pages = free_pages + d.pages; }
        off = off + desc_size;
    }
    table.boot.free_pool(buf as void*);

    print(out, "free: ");
    print_num(out, free_pages * 4096 / 1048576);
    print(out, " MiB\nram:  ");
    print_num(out, ram_pages * 4096 / 1048576);
    print(out, " MiB\n");
}

// ----------------------------------------------------------------- graphics

// Find the Graphics Output Protocol and fill in our Gfx. Returns 0 on success.
function init_gfx(table: SystemTable*, g: Gfx*) => u64 {
    // EFI_GRAPHICS_OUTPUT_PROTOCOL_GUID 9042a9de-23dc-4a38-96fb-7aded080516a, in memory order
    let guid: u8[16];
    guid[0] = 222;    // DE
    guid[1] = 169;    // A9
    guid[2] = 66;     // 42
    guid[3] = 144;    // 90
    guid[4] = 220;    // DC
    guid[5] = 35;     // 23
    guid[6] = 56;     // 38
    guid[7] = 74;     // 4A
    guid[8] = 150;    // 96
    guid[9] = 251;    // FB
    guid[10] = 122;   // 7A
    guid[11] = 222;   // DE
    guid[12] = 208;   // D0
    guid[13] = 128;   // 80
    guid[14] = 81;    // 51
    guid[15] = 106;   // 6A

    let addr: u64 = 0;
    let st: u64 = table.boot.locate_protocol(&guid[0], 0 as void*, &addr);
    if (st != 0) { return st; }

    let gop: GraphicsOutput* = addr as GraphicsOutput*;
    let m: GopMode* = gop.mode;
    let inf: GopInfo* = m.mode_info;

    g.fb = m.fb_base as u32*;
    g.fb_size = m.fb_size;
    g.width = inf.width as u64;
    g.height = inf.height as u64;
    g.stride = inf.stride as u64;
    g.pixfmt = inf.pixfmt as u64;
    g.ok = 1;
    return 0;
}

// Pack a colour for this screen's pixel format.
function rgb(g: Gfx*, red: u64, grn: u64, blu: u64) => u32 {
    if (g.pixfmt == 0) {
        return (blu * 65536 + grn * 256 + red) as u32;   // RGB: red is the first byte
    }
    return (red * 65536 + grn * 256 + blu) as u32;      // BGR: blue is the first byte
}

// Fill a rectangle, clipped to the screen.
function fill_rect(g: Gfx*, x: u64, y: u64, w: u64, h: u64, c: u32) {
    if (x >= g.width) { return; }
    if (y >= g.height) { return; }
    let x2: u64 = x + w;
    let y2: u64 = y + h;
    if (x2 > g.width) { x2 = g.width; }
    if (y2 > g.height) { y2 = g.height; }

    let fb: u32* = g.fb;
    let py: u64 = y;
    while (py < y2) {
        let row: u64 = py * g.stride;
        let px: u64 = x;
        while (px < x2) {
            fb[row + px] = c;
            px = px + 1;
        }
        py = py + 1;
    }
}

function palette(g: Gfx*, i: u64) => u32 {
    if (i == 0) { return rgb(g, 255, 255, 255); }
    if (i == 1) { return rgb(g, 255, 255, 0); }
    if (i == 2) { return rgb(g, 0, 255, 255); }
    if (i == 3) { return rgb(g, 0, 255, 0); }
    if (i == 4) { return rgb(g, 255, 0, 255); }
    if (i == 5) { return rgb(g, 255, 0, 0); }
    if (i == 6) { return rgb(g, 0, 0, 255); }
    return rgb(g, 0, 0, 0);
}

function draw_demo(g: Gfx*) {
    let w: u64 = g.width;
    let h: u64 = g.height;

    // vertical gradient background
    let y: u64 = 0;
    while (y < h) {
        let shade: u64 = y * 255 / h;
        fill_rect(g, 0, y, w, 1, rgb(g, 0, shade / 2, 40 + shade / 2));
        y = y + 1;
    }

    // red, green, blue boxes (if "red" looks blue, the pixel format handling is wrong)
    let bs: u64 = h / 5;
    let by: u64 = h / 3;
    fill_rect(g, w / 8, by, bs, bs, rgb(g, 255, 0, 0));
    fill_rect(g, w / 2 - bs / 2, by, bs, bs, rgb(g, 0, 255, 0));
    fill_rect(g, w * 7 / 8 - bs, by, bs, bs, rgb(g, 0, 0, 255));

    // colour bars along the bottom
    let bar_w: u64 = w / 8;
    let i: u64 = 0;
    while (i < 8) {
        fill_rect(g, i * bar_w, h - h / 8, bar_w, h / 8, palette(g, i));
        i = i + 1;
    }

    // white border
    let white: u32 = rgb(g, 255, 255, 255);
    fill_rect(g, 0, 0, w, 4, white);
    fill_rect(g, 0, h - 4, w, 4, white);
    fill_rect(g, 0, 0, 4, h, white);
    fill_rect(g, w - 4, 0, 4, h, white);
}

function cmd_video(out: TextOut*, g: Gfx*) {
    if (g.ok == 0) {
        print(out, "no graphics output\n");
        return;
    }
    let base: u64 = g.fb as u64;
    print(out, "resolution:   ");
    print_num(out, g.width);
    print(out, "x");
    print_num(out, g.height);
    print(out, "\npixel format: ");
    print_num(out, g.pixfmt);
    print(out, " (0=RGB 1=BGR 2=mask 3=none)\nstride:       ");
    print_num(out, g.stride);
    print(out, " pixels\nframebuffer:  0x");
    print_hex(out, base);
    print(out, "\nfb size:      ");
    print_num(out, g.fb_size / 1024);
    print(out, " KiB\n");
}

// Draw the demo, wait for a key, then go back to the text shell.
function cmd_gfx(out: TextOut*, inp: TextIn*, g: Gfx*) {
    if (g.ok == 0) {
        print(out, "no graphics output\n");
        return;
    }
    draw_demo(g);

    let key: InputKey;
    let st: u64 = 1;
    while (st != 0) {
        st = inp.read_key(inp as void*, &key);
    }
    out.clear_screen(out as void*);
}

// --------------------------------------------------------------------- main

function efi_main(image: void*, table: SystemTable*) => u64 {
    let out: TextOut* = table.con_out;
    let inp: TextIn* = table.con_in;
    let line: u8[64];
    let n: u64 = 0;
    let key: InputKey;

    let g: Gfx;
    g.ok = 0;
    init_gfx(table, &g);

    print(out, "OmniOS shell. Type help.\n> ");

    while (true) {
        let status: u64 = inp.read_key(inp as void*, &key);
        if (status != 0) { continue; }       // no key waiting (EFI_NOT_READY)

        if (key.ch == 13) {                   // Enter
            print(out, "\n");
            if (is(&line[0], n, "help")) {
                print(out, "help clear mem video gfx reboot\n");
            } else if (is(&line[0], n, "clear")) {
                out.clear_screen(out as void*);
            } else if (is(&line[0], n, "mem")) {
                cmd_mem(out, table);
            } else if (is(&line[0], n, "video")) {
                cmd_video(out, &g);
            } else if (is(&line[0], n, "gfx")) {
                cmd_gfx(out, inp, &g);
            } else if (is(&line[0], n, "reboot")) {
                table.runtime.reset_system(0, 0, 0, 0 as void*);
            } else if (n > 0) {
                print(out, "unknown command\n");
            }
            n = 0;
            print(out, "> ");
        } else if (key.ch == 8) {             // Backspace
            if (n > 0) { n = n - 1; print(out, "\b \b"); }
        } else if (key.ch >= 32 && key.ch < 127 && n < 63) {
            line[n] = key.ch as u8;
            n = n + 1;
            put(out, key.ch);
        }
    }
    return 0;
}

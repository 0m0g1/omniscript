// standard/1/List.os
// Tier 2: growable array List<T>. Frees its buffer automatically when it goes out of scope.
// `let b = a;` makes a copy of the buffer. Elements are copied bit for bit and are NOT destroyed
// by the list: if T itself owns memory (e.g. String), free the elements yourself.
//
//   let xs: List.List<i32>;
//   xs += 20;                 // append  (same as xs.append(20) / xs.push(20))
//   xs.prepend(10);           // [10, 20]
//   let ys = xs + 30;         // new list [10, 20, 30]; xs is unchanged
//   xs -= 10;                 // removes the first 10
//   let zs = ys - 30;         // new list without the first 30
//
// `-`, `-=` and remove() compare elements with ==.

module Core = import "standard/1/Core.os";
module CMem = import "standard/1/c/mem.os";

// Cursor over a List's elements, for `for (x in xs.iter())`. Snapshot of data/len: do not push/free while iterating.
struct ListIter<T> {
    data: T* = nullptr;
    len: u64 = 0;
    pos: u64 = 0;
    cur: T;

    advance() => bool {
        if (this.pos >= this.len) return false;
        this.cur = this.data[this.pos];
        this.pos = this.pos + 1;
        return true;
    }
}

struct List<T> {
    data: T* = nullptr;
    len: u64 = 0;
    cap: u64 = 0;

    constructor() { }

    // Copy constructor: the new list gets its own buffer.
    constructor(o: List<T>&) {
        if (!this.reserve(o.len)) Core.panic("List: out of memory while copying");
        let i: u64 = 0;
        while (i < o.len) {
            this.data[i] = o.data[i];
            i = i + 1;
        }
        this.len = o.len;
    }

    ~destructor() {
        this.free();
    }

    reserve(n: u64) => bool {
        if (n <= this.cap) return true;
        let newCap: u64 = this.cap;
        if (newCap == 0) newCap = 8;
        while (newCap < n) newCap = newCap * 2;
        let p = CMem.realloc(this.data as void*, newCap * sizeof(T));
        if (p == nullptr) return false;
        this.data = p as T*;
        this.cap = newCap;
        return true;
    }

    free() => void {
        if (this.data != nullptr) CMem.free(this.data as void*);
        this.data = nullptr;
        this.len = 0;
        this.cap = 0;
    }

    iter() => ListIter<T> {
        let it: ListIter<T>;
        it.data = this.data;
        it.len = this.len;
        it.pos = 0;
        return it;
    }

    length() => u64 { return this.len; }
    isEmpty() => bool { return this.len == 0; }
    clear() => void { this.len = 0; }

    push(v: T) => bool {
        if (!this.reserve(this.len + 1)) return false;
        this.data[this.len] = v;
        this.len = this.len + 1;
        return true;
    }

    pop(out: T*) => bool {
        if (this.len == 0) return false;
        this.len = this.len - 1;
        out[0] = this.data[this.len];
        return true;
    }

    get(i: u64, out: T*) => bool {
        if (i >= this.len) return false;
        out[0] = this.data[i];
        return true;
    }

    // Panics when out of range. Use get() when the index is not trusted.
    at(i: u64) => T {
        if (i >= this.len) Core.panic("List.at: index out of range");
        return this.data[i];
    }

    set(i: u64, v: T) => bool {
        if (i >= this.len) return false;
        this.data[i] = v;
        return true;
    }

    // Pointer to element i, or nullptr. Invalid after the next push/insert/free.
    ptr(i: u64) => T* {
        if (i >= this.len) return nullptr;
        return &this.data[i];
    }

    insert(i: u64, v: T) => bool {
        if (i > this.len) return false;
        if (!this.reserve(this.len + 1)) return false;
        if (i < this.len) {
            CMem.memmove(&this.data[i + 1] as void*, &this.data[i] as void*, (this.len - i) * sizeof(T));
        }
        this.data[i] = v;
        this.len = this.len + 1;
        return true;
    }

    removeAt(i: u64) => bool {
        if (i >= this.len) return false;
        if (i + 1 < this.len) {
            CMem.memmove(&this.data[i] as void*, &this.data[i + 1] as void*, (this.len - i - 1) * sizeof(T));
        }
        this.len = this.len - 1;
        return true;
    }

    reverse() => void {
        if (this.len < 2) return;
        let i: u64 = 0;
        let j: u64 = this.len - 1;
        while (i < j) {
            Core.swapMem(&this.data[i] as void*, &this.data[j] as void*, sizeof(T));
            i = i + 1;
            j = j - 1;
        }
    }

    append(v: T) => bool { return this.push(v); }
    prepend(v: T) => bool { return this.insert(0, v); }

    // Removes the first element equal to v. Returns false if there is none.
    remove(v: T) => bool {
        let i: u64 = 0;
        while (i < this.len) {
            if (this.data[i] == v) return this.removeAt(i);
            i = i + 1;
        }
        return false;
    }

    // ---- operators ----

    can += (v: T) => void {
        if (!this.push(v)) Core.panic("List: out of memory");
    }

    can -= (v: T) => void { this.remove(v); }

    can + (v: T) => List<T> {
        let out: List<T>;
        if (!out.reserve(this.len + 1)) Core.panic("List: out of memory");
        let i: u64 = 0;
        while (i < this.len) {
            out.push(this.data[i]);
            i = i + 1;
        }
        out.push(v);
        return out;
    }

    can - (v: T) => List<T> {
        let out: List<T>;
        let skipped: bool = false;
        let i: u64 = 0;
        while (i < this.len) {
            if (!skipped && this.data[i] == v) {
                skipped = true;
            } else {
                out.push(this.data[i]);
            }
            i = i + 1;
        }
        return out;
    }

}

<!-- OMNISCRIPT_INTERFACES_AND_CAN_AS_GUIDE.md -->
# Interfaces and `can as`: a beginner's guide

> **Status (2026-12-09): approved, not built yet.** The compiler does not accept this code today, so do not try to run the examples below. Read it to learn the idea. When `OMNISCRIPT_SYNTAX_GUIDE.md` §16 stops listing these under "Not yet built", this guide becomes runnable.
>
> Labels used below: **(approved)** the author decided it. **(draft)** a spelling that may still change. **(open)** not decided yet, see section 6.

You need the basics first: functions, `let`, structs and classes (syntax guide §5 to §7). Nothing else.

---

## 1. The one idea: `can`

In OmniScript, `can` means **"this type is able to do this."**

You may already know one use of it, operator overloading, which is built and works today:

```omniscript
Num can * (o: Num*) => int { ... }     // a Num can be multiplied
```

That line teaches the compiler a new ability: after it, `a * b` works for `Num`.

This guide adds two more abilities:

| New thing | What it says | One-line example |
|---|---|---|
| `can as` | "this type can be turned into another type" | `Str.String can as i64 { ... }` |
| `interface` | "here is a list of abilities a type promises to have" | `interface Shape { area() => f64; }` |

---

## 2. `can as`: teaching a type to convert

### The problem

```omniscript
let a = Console.input("first number? ");   // a is text (a Str.String), not a number
let b = Console.input("second number? ");
add(a, b);                                  // add wants numbers, so the compiler refuses
```

`Console.input` returns text. The compiler has no idea how to turn text into a number, so it stops. Nothing in `Console.os` or the String type does that conversion for you today.

### The fix **(approved)**

You write the conversion once, next to the type, using `can as`:

```omniscript
Str.String can as i64 { return atoll(this.cstr()); }     // (draft: this exact form)
```

Read it out loud: *"A String can be used as an i64, and here is how."*

`atoll` is a C function that turns text into a number. You declare it once with `extern "C" fn atoll(s: char*) => i64;`, the same way `Console.os` declares `snprintf` (syntax guide §11).

### Using it, explicitly **(approved)**

```omniscript
let n = a as i64;      // you wrote `as`, so anyone reading the code can see a conversion happens
```

`as` already exists for built-in types (`x as int`). `can as` lets your own types and library types take part in the same operator.

### Letting the compiler pick it **(approved as an idea, details open)**

You already know how operator overloading feels: you write `a + b` and the compiler finds the matching `can +`. The same idea applies here: if you pass a String where an `i64` is expected, the compiler looks for a `can as i64` and uses it.

```omniscript
add(a, b);             // with the hook above, the compiler may convert for you
```

How far the compiler is allowed to go is not decided yet (section 6, questions 1 and 2). The reason for caution is simple: widening a small integer to a big one can never go wrong, but turning text into a number can. `"abc"` is not a number.

### Rules of thumb

- **While you are learning, write `as` yourself.** It shows you where conversions happen.
- **A conversion should do one obvious thing.** `String as i64` should mean "read the number in this text", not something clever.
- **Think about failure.** If the text is not a number, what should happen? That choice is still open for the language, so for now decide it in your own program and write it down in a comment.

### Another small example **(draft)**

```omniscript
struct Celsius { deg: f64; }

Celsius can as f64 { return this.deg; }

let t = Celsius { deg: 21.5 };
let x: f64 = t as f64;          // 21.5
```

---

## 3. Interfaces: a promise a type makes

### The problem

You have two kinds of shape, and both can tell you their area:

```omniscript
class Circle { ... area() => f64 { ... } }
class Rect   { ... area() => f64 { ... } }
```

You want ONE function that prints the area of either. Without a shared promise you would write `printCircleArea` and `printRectArea`.

### An interface is a promise **(approved)**

```omniscript
interface Shape {
    area() => f64;
}
```

This says: *"Anything that is a Shape has an `area()` method that returns an `f64`."* An interface has no data and no code of its own, only the list of promises.

### Keeping the promise **(draft)**

A class says it keeps the promise with `can`, then writes the method:

```omniscript
class Circle can Shape {
    r: f64 = 1.0;
    public area() => f64 { return 3.14159 * this.r * this.r; }
}

class Rect can Shape {
    w: f64 = 1.0;
    h: f64 = 1.0;
    public area() => f64 { return this.w * this.h; }
}
```

### Using it **(draft)**

```omniscript
function show(s: Shape*) => void {
    Console.println(s.area());        // works for Circle, Rect, or anything else that can Shape
}
```

`show` does not know or care which kind of shape it gets. It only knows the promise.

### Interface or parent class?

A class can have **one** parent (`class D : B`). A class should be able to keep **many** promises. That is the main reason interfaces exist: they let one type be "a Shape and Printable and Comparable" without needing several parents.

### What the compiler should check **(draft intent)**

If you write `class Circle can Shape` and forget `area`, you should get an error that names the missing method. The check must look at the method's name, its parameter types and its return type. (Today's `override` check only compares the name and the number of parameters, which is too loose for this.)

---

## 4. Which one do I want?

| I want to... | Use | Built today? |
|---|---|---|
| make `a + b` work on my own type | `can +` | yes |
| turn one type into another, like text into a number | `can as` | no |
| write one function that works with many types that share behavior | `interface` | no |
| give a class a parent and inherit its code | `class D : B` | yes |

---

## 5. How the pieces fit

All of these are the same family: **`can` followed by an ability.**

```
Num   can *            (o: Num*) => int { ... }    // built
Str.String can as i64                    { ... }    // approved, not built
Circle can Shape                                    // approved, not built
```

If you remember one thing: **`can` introduces something a type is able to do.**

---

## 6. Not decided yet **(open)**

These are design questions, not bugs. Do not assume an answer in your own code.

1. **Does every `can as` act on its own, or only ones you mark** (for example `can implicit as`)? A marker keeps surprising conversions out of your code.
2. **Can a conversion fail?** Text that is not a number: should the result be "empty" (`i64?`) or just `0`?
3. **Spelling of the return type.** `can as i64 { }` as shown here, or written like operators, `can as i64 () => i64 { }`. Also whether `this` can be used inside a conversion written outside the type.
4. **How `interface` relates to the older `trait` draft.** Keep both, merge them, or replace one. (`trait` has known defects and is not built.)
5. **What goes inside an interface.** Only method signatures, or also default method bodies. How `class C can A, B` combines with `class C : Parent`.
6. **How calls are resolved.** At compile time through a generic bound (`T can Shape`), at run time through a pointer to the interface (`Shape*`), or both.

---

## 7. Words used here

- **Conversion**: turning a value of one type into another type.
- **Explicit conversion**: you write `as` yourself.
- **Implicit conversion**: the compiler inserts it for you.
- **Hook**: the `can as` function you write that the compiler calls to do a conversion.
- **Interface**: a named list of methods a type promises to have.
- **Keeping the promise** (or *implementing* the interface): writing every method the interface lists.

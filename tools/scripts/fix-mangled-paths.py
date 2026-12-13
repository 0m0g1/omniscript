#!/usr/bin/env python3
"""Undo a bad search-and-replace that turned the words "scripts", "installer" and "resources"
into "tools/tools\\scripts", "tools/tools\\installer" and "tools/tools\\resources" (54 places, 27 files).

Run from the repository root:   python tools/scripts/fix-mangled-paths.py [--check]
--check only lists what would change. Safe to run twice. Works on raw bytes, so line endings and
encodings are left alone. Review the result with `git diff`.

Path uses become the real folders (tools/scripts/..., tools/installer/...); prose uses become the
plain word.
"""
import subprocess, sys

RULES = [  # (old, new), applied in this order
    (b"tools/tools\\installer\\omniscript.iss", b"tools/installer/omniscript.iss"),
    (b"tools/tools\\installer/omniscript.iss",  b"tools/installer/omniscript.iss"),
    (b"Building tools/tools\\installer",        b"Building the installer"),
    (b"tools/tools\\scripts/",                  b"tools/scripts/"),
    (b"tools/tools\\installer",                 b"installer"),
    (b"tools/tools\\resources",                 b"resources"),
    (b"tools/tools\\scripts",                   b"scripts"),
]

check = "--check" in sys.argv
files = subprocess.run(["git", "ls-files", "-z"], capture_output=True, check=True).stdout.split(b"\0")
changed = total = 0
for raw in files:
    if not raw:
        continue
    path = raw.decode("utf-8", "surrogateescape")
    try:
        data = open(path, "rb").read()
    except OSError:
        continue
    if b"tools/tools" not in data:
        continue
    new, n = data, 0
    for old, rep in RULES:
        n += new.count(old)
        new = new.replace(old, rep)
    if new != data:
        changed += 1
        total += n
        print(("would fix " if check else "fixed ") + f"{path}: {n}")
        if not check:
            open(path, "wb").write(new)
import os, re
pat = re.compile(rb"tools/tools\\(installer|scripts|resources)")
left = sum(len(pat.findall(open(p.decode("utf-8", "surrogateescape"), "rb").read()))
           for p in files if p and os.path.isfile(p.decode("utf-8", "surrogateescape")))
print(f"{total} replacements in {changed} files; {left} mangled occurrences remain.")
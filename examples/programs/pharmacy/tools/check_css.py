#!/usr/bin/env python3
"""Lint pharmacy CSS against OmniBrowser's Ui engine.
Usage (from repo root): python3 examples/programs/pharmacy/tools/check_css.py
Reads the supported property list straight from standard/1/Ui/Css/Properties/Property.os."""
import re, sys, pathlib
root = pathlib.Path(__file__).resolve().parents[4]
src = (root / "standard/1/Ui/Css/Properties/Property.os").read_text()
supported = set(re.search(r'return "([^"]+)";', src[src.index("cssSupportedProps"):]).group(1).split())
css = (pathlib.Path(__file__).resolve().parents[1] / "static/app.css").read_text()
css = re.sub(r"/\*.*?\*/", "", css, flags=re.S)
bad = {}
for m in re.finditer(r"([a-zA-Z-]+)\s*:\s*[^;{}]+;", css):
    p = m.group(1)
    if p.startswith("--") or p in supported: continue
    # selector text like "a:hover {" never ends in ';' so only declarations land here
    bad.setdefault(p, 0); bad[p] += 1
for sel in re.findall(r"([^{}]+)\{", css):
    if re.search(r"::|:not\(|:nth-|:is\(|:where\(|:has\(", sel):
        print("WARN unsupported selector:", sel.strip()); bad.setdefault("(selector)", 0)
if bad:
    for p, n in bad.items(): print("UNSUPPORTED property:", p, "x", n)
    sys.exit(1)
print("OK: every property in app.css is supported by OmniBrowser's Ui engine.")

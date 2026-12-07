"""Validate deck/: structure, wording rules, and every Lean theorem the speaker notes cite.

Run: python3 scripts/check_deck.py [--feln PATH]   (stdlib only; exit 1 on any failure)
A feln checkout is required: the notes cite its theorems, and they are checked in their modules.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DECK = ROOT / "deck"
# Words the deck must not use: unsupported claims, and private catalog names (public deck).
BANNED = [r"exponential", r"\bcisco", r"\bpaci\b", r'"confidence"']
THEOREM = re.compile(r"\b([a-z]+(?:_[a-z0-9]+){1,})\b")  # snake_case names in notes
# feln theorems the notes cite, and the module that must declare each one
FELN_CITED = {n: "Feln/Verdict.lean" for n in ("verdict_equiv", "verdict_subset", "verdict_superset")}
FELN_MODULES = ["Feln/Verdict.lean", "Feln/Guarantees.lean"]  # named in the prove notes


def declared(f: Path) -> set[str]:
    return set(re.findall(r"^theorem\s+(?:\S+\.)?(\w+)", f.read_text(), re.M))


def lean_names(d: Path) -> set[str]:
    return set().union(*(declared(f) for f in d.rglob("*.lean") if ".lake" not in f.parts))


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--feln", type=Path, default=ROOT.parent / "feln", help="feln checkout, for its theorem names")
    args = ap.parse_args()
    errors: list[str] = []
    deck = json.loads((DECK / "deck.json").read_text())
    files = {p.stem: p for p in (DECK / "slides").glob("*.html")}
    if set(deck["order"]) != set(files) or len(deck["order"]) != len(set(deck["order"])):
        errors.append(f"order vs files: {sorted(set(deck['order']) ^ set(files))}")
    known = lean_names(ROOT / "lean")
    feln_lean = args.feln / "lean"
    if not feln_lean.is_dir():
        errors.append(f"feln checkout missing at {args.feln}: its cited theorems cannot be checked")
    else:
        for mod in FELN_MODULES:
            if not (feln_lean / mod).is_file():
                errors.append(f"feln module {mod} missing (wrong feln revision?)")
        for name, mod in FELN_CITED.items():
            if (feln_lean / mod).is_file() and name not in declared(feln_lean / mod):
                errors.append(f"feln {mod} does not declare {name}")
        known |= lean_names(feln_lean)
    for sid, path in sorted(files.items()):
        html = path.read_text()
        if len(re.findall(r"<section\b", html)) != 1 or not html.lstrip().startswith(f'<section id="{sid}"'):
            errors.append(f"{sid}: needs exactly one <section id=\"{sid}\">")
        if html.count("<aside>") > 1 or ("<aside>" in html and not re.search(r"</aside>\s*</section>\s*$", html)):
            errors.append(f"{sid}: <aside> must be the last child, at most one")
        for pat in BANNED:
            if re.search(pat, html, re.I):
                errors.append(f"{sid}: banned word /{pat}/")
        for size in re.findall(r"font-size:\s*(\d+)px", html):
            if int(size) < 24:
                errors.append(f"{sid}: font-size {size}px < 24px")
        notes = "".join(re.findall(r"<aside>(.*?)</aside>", html, re.S))
        for name in THEOREM.findall(notes):
            if name not in known:  # every snake_case name in the notes is a theorem citation
                errors.append(f"{sid}: cites unknown theorem {name}")
    for e in errors:
        print("FAIL", e)
    print(f"{len(files)} slides, {len(known)} theorem names known, {len(errors)} failures")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())

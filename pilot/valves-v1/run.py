"""Score the synthetic valve pilot. Optional argument: candidate decisions CSV."""
import argparse
import csv
import math
import sqlite3
from contextlib import closing
from pathlib import Path

ROOT = Path(__file__).resolve().parent


def read_decisions(path):
    decisions = {}
    with path.open(newline="", encoding="utf-8") as stream:
        reader = csv.DictReader(stream)
        if reader.fieldnames != ["id", "outcome"]:
            raise ValueError(f"{path}: expected header id,outcome")
        for row in reader:
            key, outcome = row["id"], row["outcome"]
            if None in row or not key or key in decisions or outcome not in {"include", "exclude", "refer"}:
                raise ValueError(f"{path}:{reader.line_num}: invalid or duplicate decision")
            decisions[key] = outcome
    return decisions


def baseline(db):
    decisions = {}
    rows = db.execute("SELECT id, east_m, north_m, retired_on, last_inspected FROM valves ORDER BY id")
    while page := rows.fetchmany(2):
        for key, x, y, retired, inspected in page:
            active = retired is None or retired > "2026-12-01"
            outcome = "exclude"
            if active and math.hypot(x, y) <= 500:
                if inspected is None:
                    outcome = "refer"
                elif inspected < "2024-12-01":
                    outcome = "include"
            decisions[key] = outcome
    return decisions


def ratio(n, d):
    return f"{n}/{d} ({n / d:.1%})" if d else "undefined (0/0)"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("candidate", nargs="?", type=Path)
    args = parser.parse_args()
    try:
        expected = read_decisions(ROOT / "expected.csv")
        with closing(sqlite3.connect(":memory:")) as db:
            db.executescript((ROOT / "snapshot.sql").read_text())
            reference = dict(db.execute((ROOT / "reference.sql").read_text()))
            if reference != expected:
                raise ValueError("Reference query and frozen labels disagree")
            actual = read_decisions(args.candidate) if args.candidate else baseline(db)
    except (OSError, ValueError, csv.Error, sqlite3.Error) as exc:
        parser.exit(2, f"{exc}\n")

    wanted = {key for key in expected if expected[key] == "include"}
    found = {key for key in actual if actual[key] == "include"}
    hits = len(wanted & found)
    print("Candidate:", args.candidate or "deterministic paged baseline")
    print("Expected inspections:", ", ".join(sorted(wanted)))
    print("Returned inspections:", ", ".join(sorted(found)) or "(none)")
    print("Precision:", ratio(hits, len(found)), " Recall:", ratio(hits, len(wanted)))
    mismatches = 0
    for key in sorted(expected.keys() | actual.keys()):
        if expected.get(key) != actual.get(key):
            print(f"{key}: expected {expected.get(key, 'absent')}, returned {actual.get(key, 'missing')}")
            mismatches += 1
    print("Decision mismatches:", mismatches)
    return int(bool(mismatches))


if __name__ == "__main__":
    raise SystemExit(main())

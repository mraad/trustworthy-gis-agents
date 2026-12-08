"""Reproduce the synthetic district, data-vintage and trace-linkage checks."""
import argparse
from contextlib import closing
import sqlite3
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from run import ROOT, baseline, ratio, read_decisions


def metrics(keys, labels, answers):
    due = [k for k in keys if labels[k] == "include"]
    decided = [k for k in keys if answers.get(k) in {"include", "exclude"}]
    return (
        (sum(answers.get(k) != "include" for k in due), len(due)),
        (sum(answers.get(k) == "refer" for k in keys), len(keys)),
        (sum(answers[k] == labels[k] for k in decided), len(decided)),
        (sum(k not in answers for k in keys), len(keys)),
    )


def report(title, groups, labels, answers):
    print(f"\n{title}\nGroup | Missed due | Referred | Autonomous accuracy | Missing")
    for name, keys in groups.items():
        values = (ratio(n, d) for n, d in metrics(keys, labels, answers))
        print(" | ".join([name, *values]))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("candidate", type=Path, nargs="?", help="score a saved id,outcome CSV")
    args = parser.parse_args()
    with closing(sqlite3.connect(":memory:")) as db:
        db.execute("PRAGMA foreign_keys = ON")
        db.executescript((ROOT / "snapshot.sql").read_text())
        db.executescript((HERE / "holdout.sql").read_text())
        labels = read_decisions(ROOT / "expected.csv")
        west = read_decisions(HERE / "expected.csv")
        assert labels.keys().isdisjoint(west)
        labels.update(west)
        assert dict(db.execute((ROOT / "reference.sql").read_text())) == labels

        groups = {"All": list(labels)}
        for key, district, vintage in db.execute("SELECT * FROM inventory ORDER BY id"):
            for group in (district, str(vintage), f"{district}/{vintage}"):
                groups.setdefault(group, []).append(key)
        assert set(groups["West"]) == set(west)
        assert set(groups["Central"]) == labels.keys() - west.keys()

        if args.candidate:
            answers = read_decisions(args.candidate)
            unexpected = answers.keys() - labels.keys()
            if unexpected:
                parser.error(f"unknown feature IDs: {sorted(unexpected)}")
            report("Saved candidate response", groups, labels, answers)
            return int(answers != labels)

        complete = baseline(db)
        assert complete == labels
        assert baseline(db) == complete
        # The paraphrase fixture supplies an independently written, equivalent SQL plan.
        alternate = (HERE / "paraphrase.sql").read_text()
        assert dict(db.execute(alternate)) == complete
        partial = dict(db.execute(alternate).fetchmany(2))
        report("Full scan (original, repeat and paraphrase plan agree)", groups, labels, complete)
        report("Interrupted after page one", groups, labels, partial)
        assert metrics(groups["West"], labels, complete) == ((0, 2), (2, 6), (4, 4), (0, 6))
        assert metrics(groups["West"], labels, partial) == ((2, 2), (0, 6), (0, 0), (6, 6))
        assert metrics(["W-01"], labels, {"W-01": "exclude"})[2] == (0, 1)

        # Model a trace recipient who also has the synthetic coordinate lookup.
        db.execute("CREATE TABLE retained(id TEXT PRIMARY KEY)")
        db.executemany("INSERT INTO retained VALUES (?)", [(k,) for k in complete])
        linked, = db.execute("""SELECT count(*) FROM retained JOIN valves USING(id)
                                WHERE east_m IS NOT NULL AND north_m IS NOT NULL""").fetchone()
        assert linked == len(complete)
        print(f"\nStable trace IDs linked to exact fixture coordinates: {linked}/{len(complete)}")


if __name__ == "__main__":
    raise SystemExit(main())

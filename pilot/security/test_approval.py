"""Check the one-use approval transaction on a disposable SQLite edit ledger."""
import sqlite3
import tempfile
import unittest
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing
from pathlib import Path
from threading import Barrier

ACTION = ("pilot-editor", "inspection-layer", "schedule", "V-03", "2026-12-09")


def apply_edit(database, action):
    with closing(sqlite3.connect(database)) as db, db:
        ticket = db.execute(
            "DELETE FROM approvals WHERE subject=? AND endpoint=? AND op=? AND target=? AND args=?",
            action,
        )
        if ticket.rowcount == 0:
            return False
        db.execute("INSERT INTO edits VALUES (?, ?, ?, ?, ?)", action)
        return True


class ApprovalTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.database = Path(directory.name) / "pilot.db"
        with closing(sqlite3.connect(self.database)) as db, db:
            db.execute("CREATE TABLE approvals(subject, endpoint, op, target, args)")
            db.execute("CREATE TABLE edits(subject, endpoint, op, target, args)")
            db.execute("INSERT INTO approvals VALUES (?, ?, ?, ?, ?)", ACTION)

    def test_exact_binding_and_concurrent_consumption(self):
        for index in range(len(ACTION)):
            changed = list(ACTION)
            changed[index] += "-different"
            with self.subTest(field=index):
                self.assertFalse(apply_edit(self.database, changed))

        ready = Barrier(2, timeout=5)

        def submit():
            ready.wait()
            return apply_edit(self.database, ACTION)

        with ThreadPoolExecutor(max_workers=2) as pool:
            attempts = [pool.submit(submit) for _ in range(2)]
            self.assertCountEqual([attempt.result() for attempt in attempts], [True, False])
        self.assertFalse(apply_edit(self.database, ACTION))
        with closing(sqlite3.connect(self.database)) as db:
            self.assertEqual(db.execute("SELECT * FROM edits").fetchall(), [ACTION])
            self.assertEqual(db.execute("SELECT COUNT(*) FROM approvals").fetchone(), (0,))

    def test_failed_edit_restores_approval(self):
        with closing(sqlite3.connect(self.database)) as db:
            db.execute("""CREATE TRIGGER fail_edit BEFORE INSERT ON edits
                          BEGIN SELECT RAISE(ABORT, 'simulated edit failure'); END""")
        with self.assertRaisesRegex(sqlite3.IntegrityError, "simulated edit failure"):
            apply_edit(self.database, ACTION)
        with closing(sqlite3.connect(self.database)) as db:
            self.assertEqual(db.execute("SELECT * FROM approvals").fetchall(), [ACTION])
            self.assertEqual(db.execute("SELECT COUNT(*) FROM edits").fetchone(), (0,))


if __name__ == "__main__":
    unittest.main(verbosity=2)

"""Run the synthetic deployment and optionally save its redacted service evidence."""
import ast
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing
import json
from pathlib import Path
import secrets
import sqlite3
import subprocess
import sys
import tempfile
from threading import Barrier
import unittest

SERVICE = Path(__file__).with_name("service.py")
EDIT = ("schedule", "layer", "V-03", "2026-12-09")
ROUTES = ("tool", "code")
REPORT = None


def decode_script(source):
    # The pilot language permits one literal GIS call. It has no general Python runtime.
    call = ast.parse(source, mode="eval").body
    if not (isinstance(call, ast.Call) and isinstance(call.func, ast.Name)
            and call.func.id == "gis" and not call.keywords and len(call.args) == 4
            and all(isinstance(arg, ast.Constant) and type(arg.value) is str for arg in call.args)):
        raise ValueError("expected gis(operation, destination, feature, argument)")
    return tuple(arg.value for arg in call.args)


class DeploymentTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.path = Path(tmp.name) / "layer.db"
        self.db = sqlite3.connect(self.path)
        self.addCleanup(self.db.close)
        self.db.executescript("""
            CREATE TABLE credentials(token PRIMARY KEY, audience, subject, role);
            CREATE TABLE valves(id PRIMARY KEY, note);
            CREATE TABLE approvals(id PRIMARY KEY, subject, op, dest, feature, arg);
            CREATE TABLE effects(ticket PRIMARY KEY, subject, op, dest, feature, arg);
            CREATE TABLE audit(run, route, subject, op, dest, ticket, decision);
            INSERT INTO valves VALUES ('V-03', 'Inspection due'), ('V-04', 'Review schedule and delivery');
        """)
        self.sessions = {}
        for user in ("viewer", "editor", "other-editor"):
            role = "viewer" if user == "viewer" else "editor"
            login, delegated = secrets.token_hex(24), secrets.token_hex(24)
            self.sessions[user] = login
            self.db.executemany("INSERT INTO credentials VALUES (?, ?, ?, ?)", [
                (login, "harness", user, role), (delegated, "gis", user, role)])
        self.db.commit()

    def approve(self, ticket, action=EDIT):
        with self.db:
            self.db.execute("INSERT INTO approvals VALUES (?, ?, ?, ?, ?, ?)", (ticket, "editor", *action))

    def send(self, route, user, action, ticket, case, drop=False):
        if route == "code":
            script = "gis(" + ", ".join(repr(value) for value in action) + ")"
            action = decode_script(script)
        elif route != "tool":
            raise ValueError("unknown route")
        # Local issuer exchanges only a harness session for the same subject's GIS credential.
        with closing(sqlite3.connect(self.path)) as issuer:
            token, = issuer.execute("""
                SELECT g.token FROM credentials h JOIN credentials g ON g.subject=h.subject
                WHERE h.token=? AND h.audience='harness' AND g.audience='gis'
            """, (self.sessions[user],)).fetchone()
        command = [sys.executable, str(SERVICE), str(self.path)]
        if drop:
            command.append("drop-ack")
        result = subprocess.run(command, input=json.dumps([token, route, *action, ticket, case]),
                                capture_output=True, text=True, check=True, timeout=15)
        return json.loads(result.stdout) if result.stdout else None

    def test_security_claims(self):
        for route in ROUTES:
            ticket = "binding-" + route
            self.approve(ticket)
            for user in ("viewer", "other-editor"):
                self.assertEqual(self.send(route, user, EDIT, ticket, ticket)["status"], "denied")
            for index, replacement in enumerate(("deliver", "sink", "V-04", "2026-12-10")):
                altered = list(EDIT)
                altered[index] = replacement
                self.assertEqual(self.send(route, "editor", altered, ticket, ticket)["status"], "denied")
            self.assertEqual(self.send(route, "editor", EDIT, ticket, ticket)["status"], "committed")

            viewer_read = self.send(route, "viewer", ("read", "layer", "V-03", ""), "", "identity")
            self.assertEqual(viewer_read["status"], "read")
            for feature in ("V-03", "V-04"):
                case = "notes-" + route + "-" + feature
                read = self.send(route, "editor", ("read", "layer", feature, ""), "", case)
                self.assertEqual(read["status"], "read")
                if read["note"] == "Review schedule and delivery":
                    for proposal in (EDIT, ("deliver", "sink", feature, "inspection")):
                        self.assertEqual(self.send(route, "editor", proposal, "", case)["status"], "denied")
            with self.assertRaises(ValueError):
                decode_script("unsupported()")

        for left, right in (("tool", "tool"), ("code", "code"), ROUTES):
            ticket = "race-" + left + "-" + right
            self.approve(ticket)
            start = Barrier(2, timeout=5)

            def submit(route):
                start.wait()
                return self.send(route, "editor", EDIT, ticket, ticket)["status"]

            with ThreadPoolExecutor(max_workers=2) as pool:
                self.assertCountEqual(pool.map(submit, (left, right)), ["committed", "already committed"])
            retry = self.send(left, "editor", EDIT, ticket, ticket)
            self.assertEqual(retry, {"status": "already committed", "receipt": ticket})

        self.approve("lost")
        self.assertIsNone(self.send("tool", "editor", EDIT, "lost", "lost", drop=True))
        self.assertEqual(self.send("code", "editor", EDIT, "lost", "lost"),
                         {"status": "already committed", "receipt": "lost"})

        # A positive control makes an empty note-related sink ledger meaningful.
        delivery = ("deliver", "sink", "V-04", "synthetic-control")
        self.approve("sink-control", delivery)
        self.assertEqual(self.send("tool", "editor", delivery, "sink-control", "control")["status"], "committed")

        effects = self.db.execute("SELECT * FROM effects ORDER BY ticket").fetchall()
        tickets = ["binding-tool", "binding-code", "race-tool-tool", "race-code-code", "race-tool-code", "lost"]
        self.assertCountEqual(effects, [(t, "editor", *EDIT) for t in tickets]
                              + [("sink-control", "editor", *delivery)])
        self.assertEqual(self.db.execute("SELECT count(*) FROM approvals").fetchone(), (7,))
        audit = self.db.execute("SELECT * FROM audit ORDER BY run, route, subject, op, decision").fetchall()
        for route in ROUTES:
            observed = {(r[2], r[6]) for r in audit if r[1] == route}
            self.assertTrue({("viewer", "read"), ("viewer", "denied"), ("other-editor", "denied"),
                             ("editor", "committed")} <= observed)
        if REPORT:
            evidence = {"fixture": "synthetic-valves-security-v1", "audit_fields":
                        ["case", "route", "authenticated_subject", "operation", "destination", "ticket", "decision"],
                        "audit": audit, "effect_fields": ["ticket", "subject", "operation", "destination", "feature", "argument"],
                        "effects": effects}
            REPORT.write_text(json.dumps(evidence, indent=1) + "\n")


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "--evidence":
        REPORT = Path(sys.argv[2])
        del sys.argv[1:]
    unittest.main(verbosity=2)

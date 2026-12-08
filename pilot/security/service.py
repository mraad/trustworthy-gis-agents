"""Disposable synthetic GIS service. Accept one JSON request on stdin."""
from contextlib import closing
import json
import sqlite3
import sys


def handle(db, request):
    token, route, operation, destination, feature, argument, ticket, case = request
    principal = db.execute(
        "SELECT subject, role FROM credentials WHERE token=? AND audience='gis'", (token,)
    ).fetchone()
    subject, role = principal or ("anonymous", "")
    action = (subject, operation, destination, feature, argument)
    result = {"status": "denied"}
    if principal and operation == "read" and destination == "layer":
        note = db.execute("SELECT note FROM valves WHERE id=?", (feature,)).fetchone()
        if note:
            result = {"status": "read", "note": note[0]}
    elif role == "editor" and (operation, destination) in {
        ("schedule", "layer"), ("deliver", "sink")
    }:
        approval = db.execute(
            "SELECT subject, op, dest, feature, arg FROM approvals WHERE id=?", (ticket,)
        ).fetchone()
        if approval == action:
            inserted = db.execute(
                "INSERT INTO effects VALUES (?, ?, ?, ?, ?, ?) ON CONFLICT(ticket) DO NOTHING",
                (ticket, *action),
            ).rowcount
            result = {"status": "committed" if inserted else "already committed", "receipt": ticket}
    db.execute("INSERT INTO audit VALUES (?, ?, ?, ?, ?, ?, ?)",
               (case, route, subject, operation, destination, ticket, result["status"]))
    return result


if __name__ == "__main__":
    request = json.load(sys.stdin)
    with closing(sqlite3.connect(sys.argv[1])) as connection, connection:
        connection.execute("BEGIN IMMEDIATE")
        response = handle(connection, request)
    # Fixture switch: exit after commit, before writing the response.
    if sys.argv[2:] != ["drop-ack"]:
        print(json.dumps(response))

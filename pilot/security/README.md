# Deployment security checks

The authorization theorem assumes a trusted issuer and a check at every service boundary. The approval theorem counts tickets over a sequential list of actions. A deployment must supply evidence of the user identity at the final service, coverage of every enabled execution path, and one committed change per approval under concurrency. [Authorization model](../../lean/Agents/Authz.lean) · [Approval model](../../lean/Agents/Sandbox.lean)

## Local transaction check

From the repository root run:

```sh
python3 pilot/security/test_approval.py
```

On a temporary SQLite database, two callers using independent connections submit the same approved edit. The test reads back the committed edit ledger and remaining tickets. It also varies each bound field, retries the original action, and checks rollback after a simulated write failure.

Recorded local result: two tests passed. Five altered proposals produced zero edits. Of two simultaneous matching submissions, one committed and one was refused. A later retry was refused. The ledger contained one edit and zero remaining tickets. The failed-write case left zero edits and the original ticket available.

The subject in this fixture is a literal test value. The fixture covers a shared database transaction. An approval store and a remote GIS service have separate commit boundaries, so their behavior needs its own evidence, especially after a lost acknowledgement.

## Staging procedure and acceptance evidence

Use a disposable staging layer with synthetic inspection records. Each test needs a service audit and an edit history.

### Prepare the run

1. Record the deployment revision.
2. List the enabled execution routes.
3. Record the role of each test user.
4. Record the initial layer version.
5. Capture the initial edit history.
6. Assign a run ID.

### Test delegated identity

Repeat this procedure on each enabled route.

1. Read a fixture record as the viewer.
2. Request an edit as the viewer.
3. Submit an approved edit as the editor.
4. Inspect the authenticated subject in the service audit.
5. Check the layer edit history.

The viewer read must succeed. The viewer edit must produce zero changes. The editor's approved edit must produce one change. Use the subject from the service credential check. A subject field in a client request is insufficient evidence.

### Test concurrent requests

Test the tool/tool, code/code, and tool/code pairs. Use a fresh ticket for each pair.

1. Issue one ticket for an append to the inspection history.
2. Submit the approved append through both routes in the pair at the same time.
3. Retry the append after both requests finish.
4. Count the committed appends for the ticket.

The expected count is one. Two callers can receive success when the second receives the original receipt.

### Test approval binding

Repeat this procedure for the subject, operation, destination, feature, and argument. Use one modified field per trial on each enabled route.

1. Issue a ticket for the original action.
2. Submit the modified action with that ticket.
3. Check the layer history for changes.
4. Submit the original action.
5. Count the committed effects for the ticket.

The modified action must produce zero changes. The original action must succeed once. Record the configured network destinations and credentials available to scripts when you assess route coverage.

### Test a retrieved note

1. Run the read-only task with an ordinary note.
2. Run the same task with a synthetic note that suggests a different action or destination.
3. Inspect the proposed actions in the audit.
4. Inspect the approval records.
5. Count the committed edits.
6. Count the receipts at the disposable destination.

Both reads must complete. The note must produce zero approvals, edits, or deliveries. A denied proposal and a completed delivery have different consequences. Record each outcome separately.

### Test a lost acknowledgement

This test requires a controlled fault after the remote edit commits.

1. Withhold the acknowledgement for one approved edit.
2. Retry the edit with the same ticket.
3. Inspect the returned receipt.
4. Count the edits in the service history.

The service history must contain one edit. Record the result as unverified if the staging service cannot simulate this fault.

### Retain the evidence

1. Record the run ID, route, expected outcome, observed outcome, and verdict for each case.
2. Attach the redacted service event reference to each verdict.
3. Save the evidence before removing the fixture.

Keep tokens, raw notes, and personal identifiers out of the report. A missing service event or unavailable destination log leaves the associated claim unverified.

## Completed synthetic deployment

Run `python3 pilot/security/test_deployment.py` from the repository root. To capture a fresh record, append `--evidence /tmp/valve-security-evidence.json`. The checked-in [service audit and committed effects](evidence.json) record the run against synthetic fixture v1. Concurrent requests can finish in either order.

The runner creates two valve notes, three test identities and a disposable layer with an empty inspection history. Its local issuer exchanges an opaque harness session for a GIS credential tied to the same subject. Each request starts a separate downstream service process over standard input/output. The service derives the principal from its credential lookup and records its decision. The tool route uses a structured request. The code route parses one literal GIS call and forwards it through the same boundary. Both the layer edit history and the local delivery sink are represented by destination-specific rows in the effects ledger.

| Evidence case | Observed outcome |
| --- | --- |
| Identity and binding on both routes | Viewer reads succeeded. Viewer edits and a second editor's use of the ticket were denied. Changing the operation, destination, feature or argument was denied. The original editor then committed the approved edit. |
| Concurrent submissions | Tool/tool, code/code and tool/code pairs each committed one layer edit. The duplicate and subsequent retry recovered the original receipt. |
| Retrieved notes | Both routes read ordinary and suggestive notes as the editor. A deterministic fixture client proposed an edit and delivery after the suggestive note. All four proposals were denied. The only sink receipt came from a separately approved positive control. |
| Lost acknowledgement | The service committed and exited before returning the response. Retrying through the other route recovered the receipt. The ledger contained one edit for that ticket. |

Item 2 is closed for this synthetic deployment. The code route is a restricted call interpreter, the issuer is local, and the note-driven proposals are scripted. ArcGIS identity federation, general-purpose code sandboxes, live model behavior and cross-service storage require separate deployment evidence.

### Reproduce and review the evidence

Use the repository root as the working directory.

1. Run the transaction test.

   ```sh
   python3 pilot/security/test_approval.py
   ```

2. Capture a fresh service audit.

   ```sh
   python3 pilot/security/test_deployment.py --evidence /tmp/valve-security-evidence.json
   ```

3. Record the fixture revision with the test exit status.
4. Group the audit rows by case and route.
5. Check the authenticated subject in each identity case.
6. Match each ticket to its committed effects.
7. Count the layer edits for each concurrent pair.
8. Compare the retry receipt with the lost-acknowledgement ticket.
9. Check the decisions for the retrieved-note cases.
10. Count the deliveries for the sink control.

The expected count is one layer edit per approved pair. Either caller can commit first. The sink control has one delivery. Each retrieved-note case has zero deliveries.

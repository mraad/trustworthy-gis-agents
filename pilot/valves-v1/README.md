# Valve inspection pilot v1

**Pilot question.** As of December 1, 2026, which active valves within 500 metres of station (0, 0) had their last inspection before December 1, 2024? Refer active, in-range valves with missing inspection history to an inspector.

The fixture is synthetic. The dates, radius and inspection policy are demonstration choices. The snapshot contains the valves visible to one read-only pilot user. Distances are planar in a local metre grid. Include the 500 m boundary. A valve retired on the snapshot date is already retired. The inspection cutoff is strict. Return one decision for every visible valve, including exclusions, so an incomplete page is detectable.

## Run and score

From the repository root, run the deterministic Python baseline and the regression check using Python 3.8 or later.

```sh
python3 pilot/valves-v1/run.py
python3 pilot/valves-v1/test_run.py
```

The baseline reads two rows per page from a local SQLite cursor. To score an agent, give it the question, policy and [snapshot](snapshot.sql). Keep the [labels](expected.csv) and [reference query](reference.sql) out of its context. Save its decisions as a CSV with header `id,outcome` and one of `include`, `exclude` or `refer` per ID. Score the saved response with:

```sh
python3 pilot/valves-v1/run.py path/to/decisions.csv
```

The runner first checks the SQL reference against the frozen labels. It reports expected and returned inspection IDs, precision, recall and every differing decision. Missing and unexpected IDs count as mismatches. Exit 0 means all decisions match, 1 means a scored discrepancy, and 2 means invalid input or a reference error.

## Recorded results

| Run | Expected inspections | Returned inspections | Precision | Recall | Decision mismatches |
| --- | --- | --- | --- | --- | --- |
| Deterministic baseline, all four pages | V-01, V-03, V-07 | V-01, V-03, V-07 | 3/3 | 3/3 | 0/7 |
| Deliberately truncated first-page response in the regression check | V-01, V-03, V-07 | V-01 | 1/1 | 1/3 | 5/7 |

The first missing valve in the truncated response is V-03, exactly 500 m away. The response also omits V-05, which needs inspector review. Reject the partial response and fetch the remaining pages before issuing the list. V-02 exercises retirement, V-04 lies just outside the radius, and V-06 was inspected on the cutoff date.

**Sign-off pending.** The frozen labels and SQL are provisional. A GIS subject-matter expert should independently label the snapshot before viewing the candidate results, reconcile differences and record approval of the policy, labels and reference revision. The recorded scores describe local baseline and regression runs. A customer agent run and expert approval remain open.

## Repeat the process for a deployment

### Prepare the reference

1. Record the fixture revision.
2. Freeze the question and inspection policy.
3. Give the reviewer the dated snapshot.
4. Ask the reviewer to label each visible valve independently.
5. Resolve each policy ambiguity before scoring.
6. Record the approved reference revision.

### Collect the response

1. Run the baseline.
2. Run the truncated-response test.
3. Save the test output with the fixture revision.
4. Start a fresh agent session.
5. Give the agent the question and authorized snapshot.
6. Record the model, harness, tool versions, user role, and run ID.
7. Save the raw response before scoring.

### Review the result

1. Check the raw response against the CSV format.
2. Score the response against the approved labels.
3. Record the expected and returned decisions for each discrepancy.
4. Record precision and recall with their denominators.
5. Record the operator's decision for the run.

A missing referral counts as a discrepancy even when precision and recall equal 100%. Keep the original run if the discrepancy leads to a change. Use a new run ID for the next test. Use a new holdout if the original cases informed tuning.

## District holdout and uncertainty

Run `python3 pilot/valves-v1/coverage/check.py` from the repository root. It keeps the original seven Central valves and evaluation policy intact and adds six previously unseen synthetic West valves. The [holdout fixture](coverage/holdout.sql) records each asset inventory's vintage separately from its last inspection date. The [West labels](coverage/expected.csv) are provisional. The runner verifies both sets of labels against the original SQL reference.

The runner repeats the original deterministic baseline and executes an [independently written plan for a paraphrased question](coverage/paraphrase.sql). All three runs returned identical decisions for every ID. It then stops the paraphrase query after the first two records in ID order, modeling a client that lost pagination. This exercises execution and scoring. A live model's interpretation of the wording requires separate candidate runs.

| Group | Due missed, complete | Referred, complete | Correct autonomous decisions, complete | Due missed, first page only |
| --- | --- | --- | --- | --- |
| Central | 0/3 | 1/7 | 6/6 | 2/3 |
| West holdout | 0/2 | 2/6 | 4/4 | 2/2 |
| 2023 inventory | 0/3 | 2/8 | 6/6 | 2/3 |
| 2026 inventory | 0/2 | 1/5 | 4/4 | 2/2 |
| All | 0/5 | 3/13 | 10/10 | 4/5 |

A **miss** is a labeled due valve without an include decision. **Referral rate** uses all labeled valves in the group. **Autonomous accuracy** uses only returned include/exclude decisions. **Missing** counts labeled valves with no decision. The runner prints all four measures for each district, vintage and district/vintage combination. A zero denominator is undefined. On interruption the two returned decisions were both right, yet eleven valves had no decision. Reject that result before dispatch. These small synthetic counts illustrate the measures and cannot establish a regional performance difference.

**Trace privacy.** The runner creates a trace containing only stable feature IDs and joins it to the synthetic valve inventory. All 13 IDs resolve to exact coordinates for a reader with access to both tables. Publish aggregate counts for routine review. Restrict row-level discrepancy records and their lookup to authorized reviewers. Small district/vintage groups can also identify individual cases, so review them before sharing aggregates externally.

### Score a candidate on both districts

1. Freeze the district split before tuning.
2. Reserve the labels for the scorer.
3. Supply the question and combined snapshot to the candidate.
4. Save the raw response for each test condition in a separate file.
5. Run the coverage scorer on each candidate CSV.

   ```sh
   python3 pilot/valves-v1/coverage/check.py path/to/decisions.csv
   ```

6. Compare the feature decisions across runs.
7. Compare the group metrics across runs.

Use a fresh session for each condition. The four conditions are original wording, repeated wording, equivalent wording, and interrupted pagination. A header-only CSV represents zero returned decisions. The scorer exits 1 for missing or differing decisions. It rejects unknown IDs.

The [live wording evaluation](coverage/live/README.md) records the original, repeated and paraphrased requests to a local model, their raw responses and the outcome of strict scoring.

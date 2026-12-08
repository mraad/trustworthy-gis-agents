# Trustworthy GIS agents

This repository contains a 41-slide briefing, three Lean proof modules, and two executable pilots. Use it to evaluate two questions. Can the service enforce the user's authority? Can an operator use the agent's inspection list?

The security pilot enforced a single edit per approval in a local service. The inspection pilot produced a different result. One local model received the same 13 synthetic valves in three trials. All three raw responses failed the required CSV format. The operator decision for these responses is to withhold dispatch. [Security evidence](pilot/security/README.md#completed-synthetic-deployment) · [Inspection trial](pilot/valves-v1/coverage/live/README.md)

## Documents

| Document | Use |
| --- | --- |
| [Valve inspection pilot](pilot/valves-v1/README.md) | Run the baseline. Check the distance boundary, missing history, pagination, and district coverage. |
| [Live model trial](pilot/valves-v1/coverage/live/README.md) | Inspect the prompts and raw responses. Reproduce the diagnostic score. |
| [Deployment security checks](pilot/security/README.md) | Test identity, approval, concurrent requests, retry, and audit records. |
| [Presentation source](deck/deck.json) | Find the slide order and section names. Each HTML slide has speaker notes in an `aside` element. |
| [Hosted presentation](https://claude.ai/artifact/R8t5bx4eTvsirSzMJwq1Z8) | View the separately published copy. |
| [Work list](TODO.md) | Track field validation, artifact updates, and the blog post. |

## Inspection decisions

The inspection question specifies a date, a station, a search radius, and an inspection cutoff. The pilot uses a local grid in metres. Each visible valve requires one output row. This rule lets the scorer detect a missing page even when every returned row is correct.

| Decision | Condition on December 1, 2026 |
| --- | --- |
| `exclude` | The valve retired on or before the evaluation date, or its distance from the station exceeds 500 m. |
| `refer` | The valve is active and within 500 m, and its inspection date is missing. |
| `include` | The valve is active and within 500 m, and its last inspection occurred before December 1, 2024. |
| `exclude` | The valve is active and within 500 m, and its last inspection occurred on or after December 1, 2024. |

[<img src="docs/images/valve-pilot.png" width="720" alt="Three requests produced three rejected responses. The repeat omitted one valve and missed two due inspections.">](docs/images/valve-pilot.png)

*Figure 1. The same 13 records were present in each prompt. Select the image to read the full slide.*

The original response copied input fields. The repeat placed 12 decisions in a Markdown code block. The paraphrase used the undefined decision `active`. A parser must check the response format before an operator can use the decisions. The scorer must also check the feature IDs.

For diagnosis, the reviewer removed the repeat's code block. Seven rows said `include`. Three of these matched a due inspection. Precision was 3/7. Five valves were due. The repeat found three. Recall was 3/5. It omitted V-01 and excluded W-04. It also gave automatic decisions for all three valves that required review. These results use provisional labels and one local model. Independent expert approval and field validation remain open. [Raw repeat response](pilot/valves-v1/coverage/live/repeat.response.txt) · [Extracted CSV](pilot/valves-v1/coverage/live/repeat.extracted.csv)

### Coverage and missing records

The baseline reads two valves per page. On the combined snapshot it returned all 13 decisions. Three required referral. The ten automatic decisions matched the provisional labels. When the test stopped after page one, both returned decisions were correct. Eleven records were missing, including four of the five due valves.

The scorer reports results by district and source inventory year. The inventory year describes the source data. The inspection date describes the last recorded inspection. The six West records form the geographic holdout. No West record appeared in the original seven-valve pilot. [Coverage procedure and group results](pilot/valves-v1/README.md#district-holdout-and-uncertainty)

## Security controls

A **harness** runs the agent and calls its tools. A **subject** identifies the user on a credential. An **audience** identifies the service that can accept the credential. A **ticket** records approval for a specific action. The local pilot exercises two routes into the same service. One route accepts a structured tool request. The other accepts a restricted code call.

[<img src="docs/images/harness.png" width="720" alt="A model and a tool connect through a harness. The pilot checks identity, approval and the service audit on both routes.">](docs/images/harness.png)

*Figure 2. Both routes use the same service check. The service records the authenticated subject for each request.*

| Test | Observation in the synthetic service |
| --- | --- |
| User identity | A viewer could read through either route. The service denied the viewer's edit. |
| Approval binding | A change to the subject, operation, destination, feature, or argument prevented the edit. |
| Concurrent requests | Each route pair submitted the same approved edit. Each pair produced one edit. |
| Lost acknowledgement | The service committed the edit before the response reached the caller. The retry returned the original receipt. |
| Retrieved text | A scripted client proposed an edit and a delivery after reading a note. The service denied both proposals on each route. |

The archived run contains 36 service decisions and seven committed effects. Six effects were layer edits. One effect was an approved test delivery. The pilot uses a local credential issuer, a restricted interpreter, and SQLite. A deployment with ArcGIS federation or separate storage services requires its own service records. [Recorded audit and effects](pilot/security/evidence.json)

### Trace access and replay

A trace can contain a sensitive identifier even when it omits coordinates. In the inspection pilot, a reader with access to the inventory could join all 13 trace IDs to exact coordinates. Use aggregate counts for routine reports. Restrict access to the feature IDs used for investigation.

A replay needs the state that determined the answer. For example, the same request can return different valves after a layer update. A prompt-only trace cannot reproduce both answers. The Lean replay result assumes a deterministic answer function and its complete input state. [Replay model](lean/Agents/Audit.lean)

## Formal guarantees

| Module | Property | Assumptions or limit |
| --- | --- | --- |
| [Authorization](lean/Agents/Authz.lean) | `hop_refuses` rejects a credential for another audience. `hop_spec` and `hops_spec` preserve the subject and narrow scope. `checked_within_user` bounds the accepted action by the user's permission and original scope. | The issuer is trusted. Each service enforces its check. `app_identity_escalates` gives a counterexample with a privileged service account. |
| [Approval](lean/Agents/Sandbox.lean) | `sandbox_runs_risky` shows that reach alone permits a risky action. `risky_runs_le_tickets` bounds the number of executions by the number of matching tickets. `no_ticket_no_run` covers zero tickets. | Trusted code classifies the action. Every execution route uses the gate. The model consumes tickets in sequence. The synthetic pilot tests concurrent requests separately. |
| [Replay](lean/Agents/Audit.lean) | `no_replay_without_state` shows the information lost in a prompt-only trace. `replay_with_state` gives a replay function for a prompt and complete state. | The answer function is deterministic for that prompt and state. A deployment must identify which state it can retain. |

### Query verification

An expert supplies the reference query. The checker compares the set of primary features in the agent query with the set in the reference query. The proof applies to every database in the query model. The expert remains responsible for the meaning of the reference query.

[<img src="docs/images/prove.png" width="720" alt="The query checker can return equivalent, subset, superset, or unknown for two full feature sets.">](docs/images/prove.png)

*Figure 3. A subset verdict can still omit an inspection. A superset verdict can still add an unnecessary inspection.*

| Verdict | Interpretation |
| --- | --- |
| Equivalent | Both queries return the same full set of features. |
| Subset | Each feature in the agent result belongs to the reference result. The agent query can miss features. |
| Superset | Each reference feature belongs to the agent result. The agent query can add features. |
| Unknown | The checker could not establish a supported relationship. The pair requires review if the operator needs a proof. |

A page limit can change the comparison. For example, the first feature in a subset can differ from the first feature in the reference result. The SQL exporter and the database engine also affect the result. The feln project tests the translation on DuckDB. The formal verdict applies to the modeled queries. [Proof slide and notes](deck/slides/prove.html) · [feln project](https://github.com/mraad/feln)

## Run the local pilots

Use the repository root as the working directory. The pilot scripts use the Python standard library.

1. Run the seven-valve baseline.

   ```sh
   python3 pilot/valves-v1/run.py
   ```

2. Run the pagination regression test.

   ```sh
   python3 pilot/valves-v1/test_run.py
   ```

3. Run the district coverage check.

   ```sh
   python3 pilot/valves-v1/coverage/check.py
   ```

4. Run the approval transaction tests.

   ```sh
   python3 pilot/security/test_approval.py
   ```

5. Run the synthetic deployment test.

   ```sh
   python3 pilot/security/test_deployment.py
   ```

## Check the presentation before publication

The local proof requires the version in [lean-toolchain](lean/lean-toolchain). The deck checker requires a feln checkout that contains `lean/Feln/Verdict.lean` and `lean/Feln/Guarantees.lean`. The commands below assume that checkout is at `../feln`. Rendering requires Node.js, Playwright Core, and Chromium. The platform check requires Docker Buildx and support for both target architectures.

1. Build the local Lean model.

   ```sh
   (cd lean && lake build)
   ```

2. Build the feln Lean model.

   ```sh
   (cd ../feln/lean && lake build)
   ```

3. Check the slide source.

   ```sh
   python3 scripts/check_deck.py --feln ../feln
   ```

4. Render the slides with the local Playwright and Chromium paths.

   ```sh
   PW=/path/to/playwright-core CH=/path/to/chromium node scripts/render.js
   ```

5. Run the image selection check.

   ```sh
   bash smoke/platforms.sh
   ```

Each command must succeed before publication. The deck checker checks the slide order, wording rules, font sizes, and cited theorem names. The renderer writes images to `.render/`. It reports slide content that extends below y = 920. The Docker check tests manifest selection for amd64 and arm64. Each hosting platform still needs a runtime test. [Deck checker](scripts/check_deck.py) · [Renderer](scripts/render.js) · [Platform check](smoke/platforms.sh)

## License

This repository uses the [MIT License](LICENSE).

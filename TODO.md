# Trustworthiness review to-do list

1. [ ] **Make the valve-inspection pilot reproducible.**
   - [x] Freeze a dated synthetic snapshot, question, provisional decisions and executable reference query. Cover a retired valve, the distance boundary, pagination and missing history. Publish per-feature discrepancies, precision and recall for a baseline and a truncated response. [Pilot and recorded results](pilot/valves-v1/README.md) · [GISAgentBench](https://arxiv.org/abs/2608.01645)
   - [ ] Obtain independent GIS expert labels and approval before publishing a signed-off field result. The current briefing shows the provisional synthetic trial.
   - [ ] In the deployment run, check coordinate system, units and extent before spatial operations. [GeoAnalysisAgent](https://doi.org/10.1080/17538947.2026.2767354)
2. [x] **Check security claims in the synthetic deployment.** Record the subject seen by the downstream service. Submit one approved edit concurrently and verify a single service-side change. Exercise tools and code mode. Verify that retrieved notes cannot authorize a new action or destination. [Authorization proof](lean/Agents/Authz.lean) · [Approval proof](lean/Agents/Sandbox.lean) · [CaMeL](https://arxiv.org/abs/2503.18813)
   - [x] Document the [staging procedure and evidence criteria](pilot/security/README.md). Run the local transaction check for exact binding, concurrent consumption, retry and rollback.
   - [x] Exercised the synthetic layer through both enabled routes, including concurrent edits and recovery after a lost acknowledgement. [Results and deployment scope](pilot/security/README.md#completed-synthetic-deployment) · [Recorded downstream events and effects](pilot/security/evidence.json)
3. [x] **Measure uncertainty and geographic coverage in the synthetic pilot.** Hold out a district or later snapshot. Report misses with denominators by district and data vintage, referral rate and accuracy among autonomous answers. Repeat and paraphrase requests and interrupt pagination. Review whether retained feature IDs reveal sensitive locations through joins. [Agent reliability study](https://arxiv.org/abs/2602.16666) · [GIS governance review](https://doi.org/10.1111/tgis.70397)
   - [x] Scored a new West district with frozen v1 logic, compared repeat and paraphrase plans, measured pagination loss and verified stable-ID linkage. [Results, definitions and reproduction steps](pilot/valves-v1/README.md#district-holdout-and-uncertainty)
   - [x] Ran the original, repeat and paraphrase prompts through a live local model. Archived its [responses and scores](pilot/valves-v1/coverage/live/README.md). Field validation still requires independently labeled regional records.
4. [x] **Narrow the public claims to the evidence.** Name each proved property and its assumptions in the README. On the harness slide, list identity, approval and trace behavior observed for each tested harness. [Harness slide](deck/slides/harness.html) · [Query-proof slide](deck/slides/prove.html)
   - [x] Added the observed live-model failures after the query proof, labeled the teaching matrix as illustrative, and aligned the audit, approval, code-mode and platform claims with their checks. [Pilot slide](deck/slides/valve-pilot.html) · [Archived trial](pilot/valves-v1/coverage/live/README.md)

## Publication follow-up

### Presentation and supporting artifacts

- [ ] Run the publication checks in the [technical guide](README.md#check-the-presentation-before-publication).
- [ ] Refresh the presentation export from the [41-slide manifest](deck/deck.json).
- [ ] Refresh the supporting slide images from the same render.
- [ ] Update the hosted presentation with the verified export.
- [ ] Verify that the hosted valve trial follows “Sample, then prove.”
- [ ] Record the publication revision beside the hosted link.

### Blog post

- [ ] Update the article with the three observed outcomes from the [live trial](pilot/valves-v1/coverage/live/README.md).
- [ ] Identify the synthetic labels as provisional.
- [ ] Label the repeat score as a diagnostic result after removal of the Markdown fence.
- [ ] Describe the two tested security routes using the [service evidence](pilot/security/README.md#completed-synthetic-deployment).
- [ ] Include a medium-sized figure from the verified presentation export.
- [ ] Check the source links in the article.
- [ ] Record the article URL after publication.

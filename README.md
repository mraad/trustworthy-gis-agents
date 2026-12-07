# Trustworthy GIS agents

Source of the distributor briefing deck "Trustworthy GIS Agents"
(published as a claude.ai Slides artifact), with a Lean model that proves the
deck's security claims, and the checks that run before each publish.

## Layout

| Path | Content |
| --- | --- |
| `deck/deck.json` | Slide order, sections, fonts. |
| `deck/deck.css` | Shared styles. |
| `deck/slides/<id>.html` | One `<section>` per slide. `<aside>` holds the speaker notes. |
| `lean/Agents/Authz.lean` | Delegated tokens keep the agent inside the user's limits (`delegated_within_user`, `audience_bound`). A tool's own service account breaks this (`app_identity_escalates`). |
| `lean/Agents/Sandbox.lean` | A sandbox limits reach, not actions (`sandbox_runs_risky`). An approval gate in the tool blocks unapproved risky actions, whatever the model proposes (`gate_sound`, `gate_model_independent`). |
| `lean/Agents/Audit.lean` | A trace without data and model versions cannot replay an answer (`no_replay_without_state`). |
| `scripts/check_deck.py` | Structure, banned words, font sizes, and every theorem the notes cite. |
| `scripts/render.js` | Renders each slide to `.render/` and fails on content below y = 920. |
| `smoke/platforms.sh` | Platforms slide: an arm64-only image cannot serve an amd64 platform; a multi-architecture image runs on both. Needs Docker with buildx. |

The "Sample, then prove" slide cites the query-verdict theorems of the
open-source [feln](https://github.com/mraad/feln) project
(`lean/Feln/Verdict.lean`, `lean/Feln/Guarantees.lean`).

## Checks

1. Build the Lean model. It needs Lean 4.36.0 (`lean/lean-toolchain`).

   ```bash
   cd lean && lake build && cd ..
   ```

2. Check the deck. Point `--feln` at a feln checkout to check its theorem names too.

   ```bash
   python3 scripts/check_deck.py --feln ../feln
   ```

3. Render the slides. It needs a Playwright `playwright-core` and a Chromium binary.

   ```bash
   PW=/path/to/playwright-core CH=/path/to/chromium node scripts/render.js
   ```

4. Smoke-test the platforms claim. It needs Docker with buildx and emulation.

   ```bash
   bash smoke/platforms.sh
   ```

Each step must end without a failure before the deck is published.

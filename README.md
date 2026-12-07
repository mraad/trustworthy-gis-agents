# Trustworthy GIS agents

Source of the distributor briefing deck "Trustworthy GIS Agents", with a Lean model that proves the
deck's security claims, and the checks that run before each publish.

**View the presentation:** https://claude.ai/artifact/R8t5bx4eTvsirSzMJwq1Z8
(40 slides; speaker notes in each slide's `<aside>`).

## Layout

| Path | Content |
| --- | --- |
| `deck/deck.json` | Slide order, sections, fonts. |
| `deck/deck.css` | Shared styles. |
| `deck/slides/<id>.html` | One `<section>` per slide. `<aside>` holds the speaker notes. |
| `lean/Agents/Authz.lean` | Each hop refuses a token issued for another service (`hop_refuses`); a token that crossed any number of checked hops keeps the user and only loses scope (`hop_spec`, `hops_spec`); the last service accepts only what the user may do (`checked_within_user`). A tool's own service account breaks this (`app_identity_escalates`). Assumes a trusted issuer and that every path goes through a check. |
| `lean/Agents/Sandbox.lean` | A sandbox limits reach, not actions (`sandbox_runs_risky`). Approval is bound to the whole action (requester, operation, target, arguments) and used once: a risky action runs at most as often as a person approved exactly that action (`risky_runs_le_tickets`, `no_ticket_no_run`). Risk is classified by trusted code, a parameter of the gate, not a field the model sets. Assumes every path, scripts included, goes through the gate. |
| `lean/Agents/Audit.lean` | The prompt alone cannot replay a state-dependent answer (`no_replay_without_state`). |
| `scripts/check_deck.py` | Structure, banned words, font sizes, and every theorem the notes cite. Fails without a feln checkout that declares the cited feln theorems in their modules. |
| `scripts/render.js` | Renders each slide to `.render/` and fails on content below y = 920. |
| `smoke/platforms.sh` | Docker manifest-selection check for the platforms slide: a pull for amd64 of an arm64-only image yields arm64; a multi-architecture image gives each platform its own build. It does not test any platform's runtime contract. Needs Docker with buildx. |

The "Sample, then prove" slide cites the query-verdict theorems of the
open-source [feln](https://github.com/mraad/feln) project
(`lean/Feln/Verdict.lean`, `lean/Feln/Guarantees.lean`).

## Checks

1. Build the Lean model. It needs Lean 4.36.0 (`lean/lean-toolchain`).

   ```bash
   cd lean && lake build && cd ..
   ```

2. Check the deck. It needs a feln checkout (default `../feln`) at a revision that has
   `lean/Feln/Guarantees.lean`. Build its Lean model too (`cd ../feln/lean && lake build`).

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

## License

MIT. See [LICENSE](LICENSE).

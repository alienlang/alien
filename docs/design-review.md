# Design Review Guide

Read this guide when you write, revise, or review a design doc (new ones live canonically in GitHub at `docs/designs/<domain>/<kebab>.md`, indexed from [`docs/designs/README.md`](designs/README.md)). Other work does not need it.

## 1. When a Design Review Is Required

- A new workstream or subsystem, and any redesign of an existing one, starts with an in-repo design doc in GitHub (`docs/designs/<domain>/<kebab>.md`; standalone engineering audits and benchmark studies belong in `docs/reports/<kebab>.md`, indexed from [`docs/README.md`](README.md), rather than off-repo external trackers).
- No product implementation starts before the doc is approved and merged to `main`. Implementation waves then follow the code review rules in [`AGENTS.md`](../AGENTS.md).
- Throwaway spikes are allowed while the doc is under review, to answer questions the design depends on:
  - they live in scratch directories or topic branches that may be pushed for safekeeping but are never merged, and are deleted once the doc lands;
  - their results count as evidence in the doc.

## 2. The Panel and the Gate

- **Panel:** three independent, read-only reviewers from different families: `independent-reviewer`, `independent-reviewer`, and `independent-reviewer`. Follow the [review playbook](agents/review.md) for emergency fallbacks. None of them wrote the doc. Each round, every reviewer re-reviews the whole doc and gets the same prompt.
- **Report format:** each reviewer returns:
  - `VERDICT`: `APPROVE` or `REQUEST_CHANGES`;
  - `COUNTS`: the number of CRITICAL, HIGH, MEDIUM, and LOW findings;
  - a resolved or unresolved line for each of its previous findings;
  - every new finding with an id, a severity, a class (core or non-core), the section, the problem, the evidence, and a suggested fix;
  - the severity and class of every finding still open, and, separately, the deferrals it accepts.
- **Severity:**
  - CRITICAL: an unsound or unsafe design, or a claim that is false.
  - HIGH: a defect the design would ship, or a claim that misleads.
  - MEDIUM: a gap that causes a real defect or a wrong result in some case.
  - LOW: clarity or polish. LOW findings never block.
- **Core and non-core:** every finding is one or the other.
  - A finding is core when it affects a decision that is expensive to reverse once code exists: architecture and IR or data-model semantics, the safety argument and the proof plan, public ABI and API contracts, or benchmark methodology and the claims it supports.
  - Classify a finding by the guarantee it affects, not by the section it appears in. A platform behavior that breaks a safety property, a public contract, or a stated claim is core. For example, a host callback gate that must provide a happens-before edge is core.
  - Everything else is non-core, mainly integration: OS, device, browser, and toolchain behavior and lifecycles that no core guarantee depends on.
  - The reviewer who raised a finding decides its class. If the author disagrees, a majority of the panel decides. When in doubt, the finding is core.
- **Deferring a non-core finding:** the doc states the invariant, names the test that will check it, and records "settle by spike or test in wave N" in its wave plan. The deferral resolves the finding once the reviewer who raised it accepts it, or under the stopping rule below. A CRITICAL finding is never deferred.
- **Approval rule:** a reviewer approves when no core CRITICAL, HIGH, or MEDIUM finding is open and every non-core CRITICAL, HIGH, or MEDIUM finding is resolved: fixed, deferred with the raising reviewer's acceptance, or moved by the stopping rule. LOW findings never block.
- **Standing Policy Checklist (Core Gate):** Every design reviewer MUST also enforce the standing repo
  enforcement checklist from [`AGENTS.md`](../AGENTS.md) and
  [`docs/agents/review.md`](agents/review.md#2-six-point-mandatory-code-review-enforcement-checklist) as
  core findings (`REQUEST_CHANGES` as HIGH/MEDIUM on violation): (1) universal `.aln`-everywhere dogfooding
  (no new avoidable `.cu`/`.cuh`, checked-in PTX `.h` dumps, or convertible non-`.aln` files outside the 4
  narrow exemptions), (2) general-purpose compiler optimizations over workload-specific hacks, (3)
  cross-target backend parity (`x86-64` <-> `AArch64 NEON` <-> `Wasm32 SIMD128`), (4) `-O2` speed-vs-size,
  compile-time Pareto ROI, and Rational Non-Pareto Tradeoff discipline
  ([`docs/tradeoff-framework.md`](tradeoff-framework.md): small `-O2` compile-time regressions are allowed
  ONLY for big measured runtime wins clearing Layer 1-5 ROI & Debt-Bank gates AND verified free of
  inefficient compiler code such as `O(N^2)` walks, redundant HAMT/CFG/dom rebuilds, un-gated prescans, or
  avoidable allocations; `-O0`/`-O1` compile times and strict `-Os`/mobile/Wasm32/`ext_ml`/`*_non_aln`
  budgets stay strictly downward-only while Pure-`.aln` test growth in [`tests/`](../tests/) is allowed via
  non-blocking `size.tests.loc`), and (5) Big-O algorithmic complexity, OSS-only hygiene
  (`STRICT_IP_HITS=0`), zero binary blobs, clean prose (no em/en dashes or tables), and mechanical
  verification via `make check-pre-push`.
- **Advisory Signal-Density & Soft LOC Hygiene (Non-Blocking):**
  - Encourage high signal-density designs and implementations: prefer shared test harnesses and table-driven
    fixtures over copy-pasted helpers, compile-time `defmacro` generators instead of manually unrolled
    multi-thousand-line functions, shallow-compact JSON for benchmark result artifacts, Lean 4
    `AlienTypedPrelude` / `AlienSimp` / `decide` proofs over repetitive tactic boilerplate, and concise
    design specs under `docs/designs/` with review reconciliation transcripts kept out of checked-in prose.
  - All LOC hygiene signals (`tools/scripts/loc_hygiene.aln` / `[LOC-ADVISORY]`) are **strictly non-blocking (exit 0)** and never block legitimate compiler, perf, proof, or burn-down landings.
  - **Pause Net-New Niche Scientific Stdlib Domains:** Do not propose or land net-new niche scientific or engineering stdlib domains in `alienlang/alien` (maintain existing modules cleanly; niche scientific packages belong in `alien-sci`).
- **Gate:** all three reviewers approve the same version in the same round, or the decision authority (independent reviewer when driving the workstream, otherwise the maintainer) approves the doc after escalation or round-5 empirical settlement.
- **Stopping rule:** once two consecutive rounds have no core CRITICAL or HIGH finding, open or new, every
  open non-core MEDIUM moves into the wave plan without needing the raising reviewer's acceptance.
  A non-core HIGH still needs a fix or an accepted deferral. Eligibility is decided when all reports of a
  round are in. The author then records each moved finding's invariant, test, and wave in the doc, and the
  next round reviews those entries for accuracy but does not re-block the findings themselves.
- **5-Round Empirical Short-Circuit Rule:** cap multi-round design reviews, adversarial code audits, and
  agent deliberations at **5 rounds** whenever the remaining open issue(s) can be resolved empirically
  (executable repro, unit/differential test, benchmark, PMU/disassembly counter check, hardware/RTL run,
  throwaway spike, or simplifying away speculative non-core harness complexity). Once the core deliverable
  or design contract is empirically verified, do not loop past round 5 chasing diminishing-returns
  speculative edge cases in secondary scripts or harnesses; after round 5's reports are in, settle empirical
  disagreements by running the concrete test or measurement, record the result (refuted findings close with
  the evidence; confirmed findings are fixed or, for non-core design items, deferred to a named wave test;
  speculative non-core harness complexity may be simplified away), and wrap up under the authority rule
  below. A review already past round 5 when this rule landed applies the short-circuit after its next round.
- **Escalation & Neon Review-Outcome Authority:**
  - Rounds count from the doc's first round. A redesign inside the doc does not reset the count.
  - **Round 5 empirical short-circuit:** if after 5 rounds the remaining open issues are empirically resolvable (or concern speculative non-core harness/script edge cases after the core is verified), stop deliberating, settle them with the concrete empirical test/measurement or simplify out the speculative scope, and wrap up immediately.
  - **Round 15 universal hard cap:** if any review has not closed after 15 rounds (including genuinely non-empirical core architecture, policy, or safety findings, or any unresolved non-core HIGH), stop and settle the open findings with a concise tradeoff recommendation. A review already past round 15 when this guide landed escalates after its next round.
  - **When independent reviewer (`independent-reviewer`) is driving the workstream, Neon decides the review outcome
    directly without asking the maintainer** (whether to fold in named final fixes and approve, approve
    as-is, accept named findings into the wave plan, rescope, or grant another round). Otherwise, the
    recorded empirical result closes empirically settled findings, and any remaining gate closure or
    genuinely non-empirical architecture, policy, or safety tradeoff escalates concisely to the maintainer
    to decide. In both cases, the doc records the decision.

## 3. Running a Round

- Keep prompts, reviewer outputs, and per-version snapshots in a session-unique scratch directory, never in the repository.
- Index the draft in [`README.md`](README.md) with its first revision, so the link checks pass throughout the review.
- Every reviewer's prompt contains:
  - the reviewer's own previous output;
  - a short list of what changed since the last round;
  - the rubric and report format of section 2.
- Ask reviewers to report the invariant or claim that breaks and its impact. A fix they propose is advisory.
- Ask reviewers to report every defect they find, with its class and severity, even when the draft leaves it to a wave; the deferral rules of section 2 then decide whether it blocks. Reviewers do not re-raise stated limits that no core guarantee depends on.
- Run the three reviewers in parallel. A round ends when all three have reported.
- After every revision:
  - run `./tools/scripts/sync-doc-links.aln --check` and the style checks of [`writing-style-guide.md`](writing-style-guide.md);
  - bump the status line (`Status: draft vN, under design review.`).

## 4. Answering Findings

- **Fix the claim or the invariant first.** Narrowing a claim, or stating an invariant with a named test, beats adding a mechanism. Every new mechanism is new surface for the next round to attack.
- **Replace a rule set that keeps breaking.** When reviewers keep finding holes in the same rules, stop patching them and choose a design that is correct by construction. Two examples from [`alien-audio-dsp-design.md`](designs/audio/alien-audio-dsp-design.md):
  - a fixed scheduler template replaced a growing set of index-flow rules;
  - an in-band marker channel replaced a counter handshake whose correctness depended on when the browser applies graph changes.
- **Check facts mechanically before writing them.** Grep the repository for every path and symbol you cite. Compile against the real SDK headers before you name a platform function.
- **Settle platform disagreements with a spike.** When reviewers disagree about how an OS, device, or browser behaves, another round will not settle it; a short experiment will.
- **Keep the doc implementable.** State invariants and the tests that check them. Leave step-by-step state machines and exhaustive test lists to the wave that builds them.

## 5. Landing

- Land only a version that passed the gate. Its deferrals of blocking findings are already in the reviewed wave plan. LOW findings stay in the review record unless the author folds them in before approval.
- After approval, change only the status line (`Status: approved (vN) ...`).
- Before pushing, run every pre-push check in [`AGENTS.md`](../AGENTS.md), including the test/proof hygiene gates (`make check-test-hygiene`) and the diff-scope and public-hygiene rules in [`AGENTS.md`](../AGENTS.md) and [`docs/agents/docs.md`](agents/docs.md).

## 6. Why the Rules Look Like This

The audio DSP design ([`alien-audio-dsp-design.md`](designs/audio/alien-audio-dsp-design.md)) needed 49 rounds to close. Its review logs, which stay outside the repository, show where review paid off and where it stopped paying:

- **The first rounds** found nearly all of the CRITICAL and HIGH issues, mostly in the core:
  - an unsound set of index rules, replaced by the scheduler template;
  - holes in the guard that keeps NaN out of filter state;
  - a missing happens-before edge in the callback threading contract;
  - unfair benchmark comparisons.

  Each would have cost a rewrite after implementation.
- **The last 20 or so rounds** found mostly MEDIUM issues, nearly all in the doc's host-integration section (browser capture, Android capture, the CoreAudio callback gate). A few of those, such as the gate's memory ordering, were core under the classification above; most were not.
  - The IR, safety, and backend sections barely changed in those rounds, while the host section nearly doubled.
  - Many findings attacked mechanisms added in earlier rounds.
  - One finding caught a platform function that does not exist.
  - Two reviewers disagreed about browser behavior that a short experiment would settle.
- **These rules keep the first kind of round and cut the second.** Core findings still block until the panel agrees or the maintainer decides, while integration questions move to spikes and wave tests.

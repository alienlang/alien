# Rational Non-Pareto Tradeoff Framework

> **Related docs:** [Full Normative Spec Appendix](designs/compiler/tradeoff-framework-spec.md) | [Policy Config (`tradeoff.json`)](../bench/perf_guard/tradeoff.json) | [Perf-Guard](../bench/perf_guard/README.md) | [Bench History](../bench/history/README.md) | [Design Review](design-review.md)

Most strong compiler and runtime changes are **strictly Pareto**: they improve at least one metric without hurting any other. When a genuine optimization conflict remains after exhausting Pareto improvements, Alien enforces this deterministic 5-layer policy through `make score-tradeoff`, `bench_history.aln`, and `check_pre_push.aln`.

## 60-Second Summary

- **Layer 1 (Pareto First):** Remove avoidable compiler overhead (`O(N^2)` walks, redundant CFG/HAMT rebuilds, ungated prescans) before pricing any regression.
- **Layer 2 (Hard Red Lines):** Never break correctness, determinism, Rule 2a invariants, authoritative `#1` leads, fast-dev (`-O0`/`-O1`) compile speed, or strict footprint (`-Os`, mobile, Wasm32, `hello_*`).
- **Layer 3 (Log-Ratio ROI):** Score genuine positive-ratio tradeoffs on an additive log-ratio scale against profile hurdles; passing requires `ROI_norm >= 1.00n` (`>= 1.50n` for Tier A).
- **Layer 4 (Debt Bank):** Track cumulative drift against each metric's effective best across 6 buckets; `>= +6.0%` triggers `2x` Pay-Down Mode until paid under `< +2.0%`, and worsening a metric to `>= +8.0%` hits the hard Debt Cap (`ESCALATE_DEBT_CAP`).
- **Layer 5 (3-Tier Governance):** Route accepted tradeoffs to Tier A (Auto-Approve), Tier B (3-LLM Review + `Tradeoff-Rationale:`), or Tier C (Scoped `Maintainer-Approval:`).

## Layer 1: Exhaust Pareto Wins First

- Audit and eliminate avoidable compiler/runtime costs before claiming a tradeoff:
  - Replace `O(N^2)` block/instruction scans with linear dirty-set fixpoints.
  - Gate `-O2`-only passes completely off `-O0`/`-O1` and skip prescans when a function cannot benefit.
  - Reuse existing CFG, dominator, and HAMT structures rather than rebuilding them per pass.
- Genuine single-pass tradeoffs (for example a linear `-O2` loop pass improving runtime `-8%` while adding `+1%` `-O2` compile instructions) proceed to Layers 2-5.

## Layer 2: Non-Negotiable Red Lines

- **Absolute (never waivable, never exemptible):**
  - Correctness, IR/translation verification, Lean proofs, constant-time checks, and `Stage-2 == Stage-3` determinism.
  - Rule 2a ceiling invariants (zero regression at `0 bp` in Step 3, and Gate 2 ceiling `min(tolerance_adjusted_budget, budget + allowance)` where `rule2a_abs_limits` allowances above protected budget are `0` for `size.examples_non_aln.loc` / `size.tests_non_aln.loc` / `size.tools_non_aln.loc`, `1` for `size.ext_ml_{c,cu,h}.loc`, and `4096` for `size.codec_*_only_a64.bytes`).
  - Authoritative Wave 3 surrender of any incumbent `#1` lead in `rival_roster` (local Wave 2 instruction-only margin checks apply an advisory/blocking split; see [Full Normative Spec](designs/compiler/tradeoff-framework-spec.md)).
  - No workload-specific hacks, no bogus `Perf-Exempt:` claims, and no octopus merges (`> 2` parents).
- **Cross-profile red lines (waivable only via Tier C scoped `Maintainer-Approval:`):**
  - All `-O0`/`-O1` fast-dev compile guards (`Rule 3`, 23 metrics in `tradeoff.json`).
  - Strict downward-only footprint targets (`-Os`, mobile `*_a64`, Wasm32 `*_wasm32`, `hello_*`, `size.pc_lib_os.bytes`, `size.app_media_full_x64.bytes`, `size.ext_*.loc`).
  - CI-performance accounting (`ci-perf` is strictly CI-only and cannot buy `-O2` compile time or runtime): the hosted-time rule is in Layer 4 (CI classification). Sharding that shortens the critical path (`ci.workflow.linux_jobs` / `total_jobs`) incurs zero cost penalty, so Gate 2 ceilings still hold while the Debt Bank does not charge job-count growth.

## Layer 3: Profiles, Log-Ratio ROI & Hurdle Rates

Changes on positive ratio metrics are scored with exact additive log ratios (`g = ln(before / after)` for
gains, `c = ln(after / before)` for positive unwaived effective costs; zero effective cost takes `roi=inf`).
Effective cost ignores noise inside `epsilon_bp` (`0.10%` compile/runtime insns including `0.10%` (`10` bp) `ci_insns`, `0.50%` memory, `0%` exact bytes), aggregate gain requires a strict `> 0.10%` (`epsilon_gain_bp = 10`) threshold, and raw drift still
counts toward Debt-Bank replay. Wave 3 isolated CI additionally requires wall-time confirmation.

- **Formula:** `ROI_norm = (M * g_primary) / sum_B(H_B * dmult_B * max_cost_in_bucket_B)`
  - Scope multiplier `M`:
    - `general`: `1.0` (multi-target / broad workloads)
    - `single-target`: `0.5` (one backend or narrow domain)
    - `narrow`: `0.2` (single niche workload)
  - Pass threshold: `ROI_norm >= 1.00n` (`>= 1.50n` for Tier A).
- **Material `-O2` runtime-win floor:** Paying `-O2` compile time requires either:
  - At least `-1.0%` aggregate reduction on `runtime.o2_geomean.insns`, OR
  - A verified `-10.0%` single-row reduction that flips a benchmark to `#1` (Tier B minimum when relied on to clear the floor; when `scope=general` and `-O2` compile cost is `<= +1.5%`, it also adds a separate Tier B candidate at a `3.0x` compile hurdle without preempting an otherwise Tier A `4.0x` candidate).
- **Canonical profiles (`bench/perf_guard/tradeoff.json`):**
  - **`o2` (gain: `runtime.o2_geomean.insns`, Tier A allowed):**
    - `o2_compile_time`: `4.0x` hurdle, `3.0%` cap (`4.0%` borderline only with `>= 15.0%` aggregate runtime reduction or a verified `#1`-flip)
    - `o2_emitted_size`: `2.0x` hurdle, `8.0%` cap
    - `compiler_size`: `0.5x` hurdle, `2.0%` cap
    - `peak_rss`: `2.0x` hurdle, `3.0%` cap
    - `gc_alloc`: `2.0x` hurdle, `5.0%` cap
    - `runtime_tail`: `2.0x` hurdle, `2.0%` cap (`4.0%` borderline only when `M * g >= 3 * c_worst` and zero `#1` surrender)
    - `ci_perf`: `3.0x` hurdle, `2.0%` cap
  - **`fast-dev` (gain: `compile.o1_geomean.insns`, Tier A allowed):**
    - `o2_compile_time`: disallowed (`0%` cap)
    - `o2_emitted_size`: `2.0x` hurdle, `4.0%` cap
    - `compiler_size`: `0.5x` hurdle, `2.0%` cap
    - `peak_rss` / `gc_alloc`: `2.0x` hurdle, `3.0%` / `5.0%` caps
    - `runtime_tail`: `5.0x` hurdle, `3.0%` cap
    - `ci_perf`: `4.0x` hurdle, `2.0%` cap
  - **`footprint` (gain: `size.os_geomean.bytes`, Tier A allowed):**
    - `o2_compile_time`: disallowed (`0%` cap)
    - `o2_emitted_size`: `2.0x` hurdle, `4.0%` cap
    - `compiler_size`: `0.5x` hurdle, `2.0%` cap
    - `peak_rss` / `gc_alloc`: `4.0x` hurdle, `2.0%` / `3.0%` caps
    - `runtime_tail`: `4.0x` hurdle, `5.0%` cap
    - `ci_perf`: `4.0x` hurdle, `2.0%` cap
  - **`o2-paydown` (gain: `compile.o2_geomean.insns`, Tier B minimum):**
    - `o2_compile_time`: disallowed (`0%` cap)
    - `o2_emitted_size`: `2.0x` hurdle, `4.0%` cap
    - `compiler_size`: `0.5x` hurdle, `2.0%` cap
    - `peak_rss` / `gc_alloc`: `2.0x` hurdle, `3.0%` / `5.0%` caps
    - `runtime_tail`: `4.0x` hurdle, `1.0%` cap
    - `ci_perf`: `4.0x` hurdle, `1.0%` cap
  - **`ci-perf` (gain: `ci.geomean.insns`, Tier B minimum, strictly CI-only):**
    - `o2_compile_time`: disallowed (`0%` cap)
    - `o2_emitted_size`: disallowed (`0%` cap)
    - `compiler_size`: disallowed (`0%` cap)
    - `peak_rss` / `gc_alloc`: disallowed (`0%` caps)
    - `runtime_tail`: disallowed (`0%` cap)
    - `ci_perf`: `2.0x` hurdle, `4.0%` cap
- **Worked example (`o2` profile, `general` scope `M = 1.0`):**
  - Gain: `runtime.o2_geomean.insns` improves `-8.40%` (`g = ln(1 / 0.916) = 0.08774`).
  - Cost: `compile.mini_o2_x64.insns` grows `+1.20%` (`c = ln(1.012) = 0.01193`, hurdle `H = 4.0`, `dmult = 1`).
  - Score: `ROI_norm = 0.08774 / (4.0 * 0.01193) = 1.84n`. Because `1.84n >= 1.50n`, with zero budget raises, zero red-line waivers, `dmult = 1`, and final Gate 1/2 green, this qualifies for **Tier A (`AUTO_APPROVE`)**.

- **Metric domains and zero-capable rows:**
  - Report counts are exact JSON integer tokens. A fraction or exponent token (`1e-400`, `1000.00000000000001`, `1000.5`, `-0.0`) fails closed with exit `2` in the `--score-tradeoff` report loader, in Step 0, and in the compiler-size amendment.
  - `runtime.leaf_cabi.insns` is `nonneg_num` (zero-capable, because it records `max(0, Alien - C)`), so `0` is a valid value; every other `runtime_tail` row (`runtime.*.insns`) stays `pos_num`.
  - A zero-capable Rule 5 row rising from `0` has no finite log ratio and is never priced.
    `runtime.leaf_cabi.insns` `0 -> positive` is rejected in Step 2 and Step 3, even with a confirmed
    metric- or `runtime_tail`-scoped `Perf-Exempt:` (`0 -> 0` and `positive -> 0` pass). `mem.*.alloc_bytes`
    and `mem.*.peak_live_bytes` `0 -> positive` is a Step 1 Layer 2 `REJECT_RED_LINE`, exempted or not, and
    Step 3 rejects it too. Only `0 -> positive` `.loc` creation may pass Step 2, and only with a confirmed
    exemption.

## Layer 4: Cumulative Debt Bank (Anti-Boiling-Frog)

Small individually rational regressions cannot silently compound forever. `bench_history.aln` replays cumulative drift against each metric's effective best (`eff_best`) across 6 buckets (`o2_compile_time`, `compiler_size`, `o2_emitted_size`, `peak_rss`, `gc_alloc`, `ci_perf`):

- **Normal (`dmult = 1`):** No parent in Pay-Down Mode for that bucket and projected bucket drift stays `< +6.0%`.
- **Pay-Down Mode (`dmult = 2`, hysteretic `6% / 2%`):** Applies whenever any parent was already in Pay-Down Mode (stays active until dropping `< +2.0%`, including on the exit commit itself) OR any metric in the bucket projects `>= +6.0%`. Only buckets with **positive priced cost** (`c_B > 0`) trigger `dmult = 2` and block Tier A; a cost-free paying-down bucket never downgrades Tier A.
- **Hard Debt Cap (`>= +8.0%`, `ESCALATE_DEBT_CAP`):** Rejects any metric whose projected drift is `>= +8.0%` AND strictly worse than `max(parent_drifts)` (flat or improving over-cap rows may still pass). The live scorer stops at `ESCALATE_DEBT_CAP` before Step 3; pay down debt before adding cost (do not expect a Tier C `Tradeoff:` trailer to bypass `ESCALATE_DEBT_CAP`).
- **CI classification:** `ci.*` sample `.insns`, `ci.geomean.insns`, `ci.workflow.max_shard_cost` (and `lean_max_shard_cost`), and `ci.hosted.*` classify as Rule 5 `ci_perf` (`pos_num`, Debt Bank); sample `.secs` rows are Rule 4 companions to their `.insns` primary; `ci.invariant.*` is Rule 1 (`exact_zero`); `ci.workflow.linux_jobs` / `total_jobs` and known `.secs` companions are Rule 4 `excluded`; unknown `ci.*` names are Rule 6 `unmapped` fail-closed. Hosted times are scored only once `budgets.json` holds budgets for them, and it holds none today. A budgeted `ci.hosted.*` row may be absent from both reports (fewer than five green hosted runs give no value). Present in only one report, it is a Step 0 `ERROR`. A null, zero, negative, non-integer or above `2^53 - 1` value, a non-positive sample count, an unknown `ci.*` name and a nonzero `ci.invariant.*` value are errors too, for budgeted and unbudgeted rows, also when a row is marked `INFO`. `ci.workflow.linux_jobs` and `ci.workflow.total_jobs` are weighed conservatively/advisory outside the 8% Debt Bank (zero cost penalty), so sharding that shortens critical path incurs zero cost while Gate 2 ceilings still hold. `ci-perf` fires only when `ci.geomean.insns` has a protected budget; without it the row is unscored and `ci-perf` has zero gain. A policy that lacks `profiles.ci-perf` or the `ci_perf` bucket forms no `ci-perf` candidate and rejects a `profile=ci-perf` trailer.

## Layer 5: 3-Tier Governance

- **Tier A (`AUTO_APPROVE`):** `ROI_norm >= 1.50n`, within standard caps, zero budget raises, zero red-line waivers, no priced bucket with `dmult = 2`, and final Gate 1 + Gate 2 checks pass. Standard commit review applies.
- **Tier B (`REVIEW_BORDERLINE`):** `1.00n <= ROI_norm < 1.50n`, or raising a budget, using borderline caps, relying on a verified `#1`-flip (for the material-win floor, reduced `3.0x` hurdle, or compile borderline), using `o2-paydown` or `ci-perf`, or touching a priced bucket with `dmult = 2`. The private process requires a unanimous 3-LLM panel, and the commit carries a `Tradeoff-Rationale:` trailer tied to `subject=`.
- **Tier C (`MAINTAINER_OVERRIDE`):** Waiving a cross-profile red line (requires scoped `Maintainer-Approval:` plus any applicable Tier B obligations without forcing Tier B on waiver-only overrides). Policy loosening in `tradeoff.json`, widening `budgets.json` `tolerance_bp` (within hard code ceilings), or deleting protected `abs_limit_bytes` entries separately requires `Perf-Policy-Change: loosen`, a 3-LLM panel recorded privately, and scoped `Maintainer-Approval:`.

### What the Public Gate Checks, and What Stays Private

Public commits carry no review record, so it's worth being exact about which half of this policy a hook
can actually prove.

- **The repository pre-push gate mechanically enforces** the public shape: zero `Reviewed-By:`,
  `Author-Families:`, or `Provider-Block-Fallback:` trailers, well-formed `Perf-Exempt:` and matching
  `Perf-Exempt-Confirmed:` lines with no orphans, the required number of distinct anonymous seat IDs on a
  confirmation (a repeated ID doesn't count twice), and the policy, budget, and `subject=` bindings the
  trailers claim.
- **The private review process enforces** everything about people and models: real independent seats from
  distinct families, which family sat in `panel-a` through `panel-d`, and the verdict each seat returned.
  Seat IDs in a public trailer are labels, not proof, so an unknown or invented label doesn't satisfy the
  policy even when the public shape looks right. The gate can't tell who reviewed a change, and no doc
  should suggest it can.

## Compiler Code-Size Re-Baselining Policy (`compiler-size-policy`)

Live now for [`bench/perf_guard/budgets.json`](../bench/perf_guard/budgets.json) (to be mirrored in
`tradeoff.json`): **only** the eight compiler self-size and pure-`.aln` tools metrics (`size.src.loc`,
`size.compiler.{text,bytes,rodata,data,bss,dirty_pages}`, and pure-`.aln` `size.tools.loc`, where
`size.compiler.dirty_pages = ceil((data + bss) / 4096)` grows mechanically with `size.compiler.data`,
while `size.tools_non_aln.loc` and all emitted user-program sizes and `dirty_pages` remain strictly
excluded) may grow and be re-baselined in a **standalone re-baselining commit** (raising only those
eight metrics) via a 3-LLM-reviewed
`Perf-Budget-Raise: <metric> <old>-><new> compiler-size-policy: <evidence>` trailer when all three
conditions hold against each metric's **pre-growth baseline** (the commit where its budget was last
re-baselined, or matched per-commit deltas for the commits being re-baselined since then when unrelated
commits intervened):

- **No compile-time regression:** Zero `-O0`/`-O1` regression (Rule 3 holds) and `<= +0.10%` `-O2` compile-time regression introduced by those commits. Pre-existing unrelated Gate 2 compile-speed `FAIL`s stay untouched as visible `FAIL`s on their own budgets (provided their budgets are unchanged, Gate 1 passes, and they did not regress vs the matched baseline).
- **No runtime regression:** Zero `runtime.*.insns` regression and zero `#1` surrenders introduced by those commits.
- **No copy-pasta bloat:** Every `src/*.aln` and `tools/**/*.aln` module stays `<= 3,000` LOC, every function stays `<= 150` LOC, and `Stage-2 == Stage-3` holds.
- **Mechanical enforcement, split between two tools:** The private process requires the designated
  3-LLM panel for a `compiler-size-policy:` raise, and a local `--reviewed-by` argument is scoring input
  rather than a commit trailer. Neither tool can prove seat provenance from a public commit.
  - The **local tradeoff scorer** (`tools/scripts/check_perf_guard.aln --score-tradeoff --budget-raise`,
    with the checks in `tools/scripts/perf_guard/tradeoff_score.aln`) owns the standalone-carve-out
    proof, because only it receives the two measured reports. In non-advisory mode its preflight rejects
    the marker on a nonmember metric and rejects any ordinary raise beside a policy raise. It then locks
    the full protected-to-head `budgets.json` diff, so every other `sizes`, `abs_limit_bytes` (all 11
    Rule 2a ceilings plus any present `abs_limit_bytes` entry), `tolerance_bp`, and host-profile ceiling
    on every registered host (WARN-only rows included) stays present and doesn't rise. No key or profile
    is added or dropped, a duplicate host entry fails closed, and no effective `ratchet_floor_bp` rises
    (an omitted key counts as its category default). Pure-`.aln` `size.tools.loc` is governed under the
    `size_loc` tier, while ordinary non-CSP raises above the `compiler_size` cap still require
    `Tradeoff:`. The scorer's amendment check then requires the host profile's runtime, Rule 3, and
    `-O2` compile rows as exact integer counts in both reports and compares every valid pair, zeros
    included.
  - The **public pre-push hook** (`tools/scripts/check_pre_push.aln`, with
    `tools/scripts/pre_push/budget_rules.aln`) never sees those reports, so it doesn't rerun the
    standalone check, the diff lock, or the two-report comparison. What it does mechanically check is
    the pushed history: it replays every introduced commit's budget and policy transitions against its
    immediate parents under every active parent policy, requires an exact `Perf-Budget-Raise:` trailer
    or the governing policy change and approval for each actual raise, rejects unused raise trailers, confines the `compiler-size-policy:` marker to the
    eight member metrics, and enforces the protected rules, policy changes, maintainer approvals,
    tolerances, floors, deletions, host profiles, merge reconciliations, tradeoff trailer bindings, and
    zero forbidden review keys.
- **Strictly excluded from this carve-out:** `size.tools_non_aln.loc`, `size.tests_non_aln.loc`,
  `size.examples_non_aln.loc`, all emitted user-program sizes and `dirty_pages` (`-Os`, mobile `*_a64`,
  Wasm32 `*_wasm32`, `hello_*`, `-Os` `app_media_full_x64`, `-O2` `deltablue_*`/`symbolic_lisp_*`/`app_*_x64`,
  `size.rt_templates.bytes`), and all compile-time and runtime budgets
  (`-Os`/mobile/Wasm32/`hello_*`/`app_media_full_x64`, `*_non_aln`, and `-O0`/`-O1` compile remain strictly
  downward-only `+0`; `-O2` compile/runtime/emitted-size require an explicitly reviewed Layer 3 Tradeoff
  gate).

## Practical Developer Cheatsheet

### Commands

```sh
# 1. Run Perf-Guard and inspect budget status:
make check-perf-guard

# 2. Check Debt-Bank bucket drift (or emit JSON for --debt-json):
make check-bench-regressions
build/alien-run --lib-dir lib tools/scripts/history/bench_history.aln --check --json > /tmp/debt.json

# 3. Score two matched full v2 reports and print the canonical Tradeoff: trailer
#    (pass --debt-json for ledger replay, and --subject for a single-parent staged tree;
#     for a 2-parent merge pass "<p1_12>,<p2_12>:<tree12>"; without --subject it binds HEAD):
SUBJECT="$(git rev-parse HEAD | cut -c1-12):$(git write-tree | cut -c1-12)"
make score-tradeoff PERF_GUARD_ARGS="--tradeoff-base base.json --tradeoff-head head.json --debt-json /tmp/debt.json --subject $SUBJECT --scope general"

# 4. Validate trailers, policy-tamper checks, and all pre-push gates:
make check-pre-push
```

### Copy-Paste Commit Trailer Examples

- **Accepted Layer 3 tradeoff** (non-circular `subject=<parent12>:<tree12>`):
  ```text
  Tradeoff: profile=o2 | gain=runtime.o2_geomean.insns:-8.40% | cost=compile.mini_o2_x64.insns:+1.20% | roi=1.84n | scope=general | dmult=o2_compile_time:1 | debt=o2_compile_time:2.100% | subject=28f6f37a0411:9f8e7d6c5b4a | tier=A
  ```
- **Compiler code-size re-baselining in `budgets.json`** (hypothetical target above live `31600000` budget):
  ```text
  Perf-Budget-Raise: size.compiler.text 31600000->31900000 compiler-size-policy: 0 O0/O1 reg, <=+0.10% O2 reg, 0 runtime reg, 0 #1 surrenders, src<=3000 & fns<=150 LOC, S2==S3
  ```
- **Non-optimization exemption** (Gate 1 only, never masks Gate 2; the gate checks the matching target and distinct seat count, while the private record supplies who's behind `panel-a` to `panel-d`):
  ```text
  Perf-Exempt: size.hello_o1_x64.bytes correctness: bounds check added for malformed input header (+24 B)
  Perf-Exempt-Confirmed: size.hello_o1_x64.bytes panel-a, panel-b, panel-c
  ```

## Full Normative Specification & Implementation

- **Complete formal specification (exact formulas, 1071-metric partitioning, zero transitions, DAG ledger replay, and full trailer grammar):** [`docs/designs/compiler/tradeoff-framework-spec.md`](designs/compiler/tradeoff-framework-spec.md)
- **Live implementation & tests:** [`bench/perf_guard/tradeoff.json`](../bench/perf_guard/tradeoff.json) | [`tools/scripts/perf_guard_tradeoff.aln`](../tools/scripts/perf_guard_tradeoff.aln) | [`tools/scripts/perf_guard/tradeoff_score.aln`](../tools/scripts/perf_guard/tradeoff_score.aln) | [`tools/scripts/perf_guard/tradeoff_selftest.aln`](../tools/scripts/perf_guard/tradeoff_selftest.aln) | [`tools/scripts/history/bench_history_debt.aln`](../tools/scripts/history/bench_history_debt.aln)

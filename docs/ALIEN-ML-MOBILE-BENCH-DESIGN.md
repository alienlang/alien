# Alien ML Mobile Benchmark Verdict Protocol (Design)

- **Status**: Draft v1, under design review. It was split out of the [ML mobile runtime design](ALIEN-ML-MOBILE-DESIGN.md) (approved v38) on 2026-12-08 by maintainer decision after escalation under the [design review guide](DESIGN-REVIEW.md). It must pass its own three-reviewer gate before any wave publishes a comparison; the first such wave is Wave 2, with its Mac CPU rows.
- **Scope**: the rules that turn the measurements of Section 11 of the runtime design into verdicts, wins, headlines and the goal of its Section 1.1.
- **Not in scope**: what is measured and how (arms, configurations, timing boundaries, metrics, counters, the release matrix and the result records). Those stay in Section 11 of the runtime design.

## 1. Invariant

Until this document is approved, no verdict, headline or claim toward the goal of Section 1.1 of the runtime design is published, and benchmark results are recorded as raw measurements only. Approval follows the gate of the [design review guide](DESIGN-REVIEW.md).

## 2. Open Questions

The last rounds of the runtime design's review left four open questions in the rules of Section 3. A revision of this document must answer each one so that the stated invariant holds, preferably by narrowing the claim or by choosing a rule that is correct by construction rather than by adding mechanisms. Each question is settled with pilot data and spikes from Waves 1 and 2.

1. **Quality-gate statistics.**
   - **Invariant**: a quality gate certifies only what its sampling design and its statistic support.
     - A bound is valid for the actual sampling design. Otherwise the results are reported as fixed-suite results with no population claim.
     - No clipped or winsorized statistic is presented as a perplexity ratio.
     - Every stated minimum sample size is feasible under the chosen bound, at the stated margins.
     - Margins that differ by comparison class rest on recorded pilot data.
   - **Known defects of the draft**:
     - At the stated 512 parity excerpts the empirical Bernstein bounds cannot pass even with zero observed differences, and the decode gate would need thousands of documents.
     - Clipping per-token negative-log-likelihood differences at 4 nats can certify a large perplexity regression.
     - One excerpt per document is not by itself a random sampling design.
     - The system-pair margins have no pilot data behind them.
   - **Settle by**: a pilot in Wave 2 that measures discordance and negative-log-likelihood variance per comparison class, and a choice between a population claim with a valid design and a pinned fixed suite whose results are reported as such.
2. **Prefill and time-to-first-token quality evidence.**
   - **Invariant**: quality evidence for prefill and time to first token comes from the timed prefill path at the timed position (the first generated token), paired across engines on the same prompts and the same reference. Within-engine parity between the prefill and per-token paths is a diagnostic, not a substitute.
   - **Settle by**: the pilot above, sized for one scored position per prompt.
3. **Paging eligibility.**
   - **Invariant**: a warm timing keeps a verdict only if no weight paging could have entered its interval.
     - Triggers are normalized to the unique weight bytes resident, not to the bytes the interval traverses, which exceed the mapping in decode.
     - Refaulted bytes are measured directly, or corrected for fault-around on the kernel in use.
     - Platform counter semantics are stated (on Apple platforms, `faults` already includes copy-on-write faults).
     - Every fixture can be built.
   - **Settle by**: a Wave 2 spike that calibrates fault-around per kernel and checks the Apple counter semantics against the SDK.
4. **Shader-cache evidence.**
   - **Invariant**: a cold-cache claim, the cold gate's Metal evidence and the Metal allowance rest on independent evidence of the cache state, for each engine and each stage: source compilation, pipeline creation, and delegate caches such as Core ML's. Where the platform cannot establish the state, rows are reported as process-cold with the cache state unknown, and empty-cache verdicts stay incomplete.
   - **Settle by**: a spike in Wave 2, or Wave 4 for Metal, that establishes an observable cache-miss signal per OS build.

## 3. Draft Rules

These rules are the starting draft, carried over from the runtime design's last reviewed version (v37). The open questions of Section 2 apply to them. Section and appendix references in this section refer to the [runtime design](ALIEN-ML-MOBILE-DESIGN.md).

### 3.1 Verdicts

- **Verdicts.** Each comparison pairs one AMPK row with one comparator row on one metric and gets one verdict: win, loss, tie or insufficient evidence. Some rows get no verdict at all.
  - **Pairing keys.** Both rows of a pair share the model digest, the workload digest (prompt, continuation, or audio or image corpus and preprocessing), the trial mode, the comparison class of Section 11.1 (a format-matched pair also shares the GGUF file and the KV type), the device and the session.
    - A matched comparator row records `matched_to_row_id`, the AMPK row whose settings it copied: the same backend, weight residency, KV type, context, threads and placement label. The checker rejects a matched row with zero or several candidates. A paired system comparison (Section 11.2) records the same link plus `differing_settings`.
    - For best comparator rows, AMPK's best backend per device and metric is declared from separate tuning runs before the verdict runs. The selected pair is then measured in its own interleaved session. Best rows keep each comparator's fastest settings except context capacity, which is pinned to AMPK's `eff_ctx` for the workload, so every memory verdict, best rows included, compares equal usable context capacity (a fixture checks an unequal-capacity best row). Each row records its effective KV capacity.
    - Engines that grow their cache on demand (`mlx-lm`, `mlx-swift`) have no fixed capacity, so they count as equal in capacity when AMPK's `eff_ctx` equals the workload's prompt plus generated tokens, rounded up to the comparator's allocation step (256 tokens for `mlx-lm`'s cache), and their peak is measured at that length. Engines that pad a fixed context get an AMPK `eff_ctx` chosen per pairing to equal their effective capacity (for example 4,096 for llama.cpp pairs). A thread count is not applicable to a GPU-only arm and is never counted as a difference.
    - Memory trials and quality trials are separate, and no row borrows quality evidence from another capacity: the schedule-matched gate protocols below run at the measured capacity. The windowed metric of Section 11.3 is reported, not gated; for a pair whose capacity is below its 1,024-position window it uses windows equal to that capacity at a stride of half that capacity, under its own `protocol_id`.
    - Every required comparison of Section 11.5 is satisfied by the verdicts of its eligible rows, matched and best alike. For the system-class arms of Section 11.1 (MLX, ExecuTorch) that usually means their best rows, plus their matched rows where those can be formed. A fixture checks the release-completion decision for the MLX pairs.
    - Row ids are unique per file, and their naming convention includes the prompt length, KV type, configuration and placement.
  - **Metrics and their evidence.**
    - Free-running LLM decode: both rows' repetitions carry traces of every token's timed work (host preparation, the forward pass and sampling, Section 11.2). A row that is a system timing gives insufficient evidence.
    - Prefill and time to first token come from the no-lookahead trials, with displaced work 0.
    - Memory verdicts use only kernel high-water counters of comparable scope (`phys_footprint`'s peak, `VmHWM`, attributed browser processes). A sampled peak or an incomplete memory metric (Section 11.3) gives insufficient evidence.
    - Whisper verdicts use encoder time per window and decoder time per token from fixed-continuation rows. Each fixed-continuation Whisper row links, through its `quality_row_id`, to the natural-stopping row of the same engine, artifact and settings on the same audio corpus. The gate compares AMPK's natural-stopping word error rate with that of a whisper.cpp reference row on the same `ggml` file and corpus, with fallback off, which each verdict names in `gate_reference_row_id` for every comparator, `mlx-whisper` included; it must be within 0.5 points (Section 9.2). A reference row with a different artifact or corpus makes the verdict insufficient, which a test checks. The real-time factor gets no verdict.
    - Vision verdicts use embedding latency, with the cosine gate of Section 9.4 on the same image corpus and preprocessing.
    - LLM win claims carry a quality gate, declared before the runs. Each timed row links, through `quality_row_id`, to evidence of the same artifact, backend, effective fallback, KV representation and every other setting that affects logits; a mismatched link gives insufficient evidence.
      - **Gate corpus.** A pinned public-domain corpus, separate from the 4,096-token text whose windowed metric Section 11.3 reports (that metric is reported, never gated). Its excerpts come from distinct source documents, one excerpt per document, so the sampling units are independent. Each excerpt's first position holds the family's start token of Section 11.3, followed by text tokens. Its size is the larger of 150,000 tokens per tokenizer and what the power analysis below needs (`N * (L + 128)` tokens for each set), and the pilot, decode and parity sets are disjoint.
      - **Bounds.** Every gate bound is a one-sided 95% empirical Bernstein bound (Maurer and Pontil) on the mean of the per-excerpt paired differences, for variables of known range: top-1 agreement differences in `[-1, 1]`, and per-token negative-log-likelihood differences clipped to `[-4, 4]` nats. Unlike a bootstrap, the bound stays valid when no difference is observed and when errors concentrate in a few excerpts, and it never certifies a margin that the sample is too small to rule out (a zero-observed-loss fixture at too small an `N` stays insufficient). Both the lower and the upper bound are recorded.
      - **Decode noninferiority against the comparator**, at the measured capacity. Each excerpt gets a prefill of its first `L` positions (128 or 1,024), then 127 teacher-forced appends, the timed horizon. The gate scores the 126 logits for tokens 3 to 128 (appends 2 to 127), the steady-state decode window of Section 11.2. The bridge logit for token 2 is reported separately, and a fixture changes only the bridge and lookahead logits and checks that the verdict does not change. `L + 127` positions fit every measured capacity, the 256-token MLX pair included, whose release fixture runs this protocol, and both arms and the FP32 reference score the same positions.
        - The margins are 1 point of top-1 agreement with the FP32 reference and 2% in perplexity for format-matched pairs, and 3 points and 5% for system pairs, whose representations differ by design.
        - The gate passes when the lower bound of the top-1 difference (AMPK minus comparator) is above minus the margin and the upper bound of the log-perplexity difference is below the log of one plus its margin. It fails when the opposite bounds show AMPK worse by more than a margin, and otherwise gives insufficient evidence.
        - The number of excerpts `N` per comparison class and prompt length comes from a predeclared power analysis on pilot data, chosen so that an equal-quality pair passes with probability at least 0.8. Fixtures check that an equal-quality format-matched pair and a typical system pair pass at that `N`.
      - **Prefill-path parity within each engine.** Prefill and time to first token are timed on the batched prefill path, while the decode gate scores the per-token path, so each engine's prefill path must compute the same distribution as its own per-token path.
        - The check runs at least 512 parity excerpts of exactly `L` positions through the timed prefill path and chunk schedule, and compares the last-row logits with that engine's per-token path at the same position.
        - Near ties (a top-2 gap below 0.1, as in Sections 8.4 and 10.2) are exempt from the top-1 comparison and listed.
        - It passes when the upper bound on non-near-tie top-1 disagreement is at most 1% and the upper bound on the absolute negative-log-likelihood difference is at most 0.01 nats.
        - AMPK's CPU tiers meet it exactly, by the bit-exact equality of prefill and appends (Appendix B33 and Section 10.2); Metal and every comparator run it.
        - Prefill and time-to-first-token quality passes when the decode gate passes with its bounds clearing the margins by at least both arms' parity bounds. If AMPK fails its own parity check, those verdicts are a loss; if a comparator fails or cannot run it, they are insufficient evidence.

      Appendix C records, per quality row, the schedule, protocol id, `N`, the sampling unit, both bounds and, per arm, the parity results. LLM timed rows link their quality evidence per schedule (`decode`, and `prefill`, which points to the decode gate row together with both arms' parity rows and covers both time-to-first-token trials), and a Whisper fixed-continuation row links its single natural-stopping row (`natural_stop`). An arm that cannot supply that evidence gets insufficient evidence; its timing is published as a labeled system result and does not count toward the goal.
    - Missing gate evidence gives insufficient evidence. A failed gate is a loss whatever the speed, so a fast but inaccurate result always reaches the optimization loop.
    - Fixed-continuation LLM decode rows get no verdict.
  - **Ratio.** It is oriented so that `r > 1` favors AMPK: comparator time over AMPK time for timed metrics, comparator peak over AMPK peak for memory. For decode, displaced work bounds each repetition's equal-work time on both sides. With repetition window times `C_i` and `A_i` and displaced work `dC_i` and `dA_i`, the win ratio is `median(C_i - dC_i) / median(A_i + dA_i)` and the loss ratio is `median(C_i + dC_i) / median(A_i - dA_i)`, so neither verdict profits from the uncertainty. Other metrics use the unadjusted ratio of medians for both.
  - **Statistics.** Each ratio's 95% interval is a percentile bootstrap from 10,000 paired resamples of the interleaved run index, both rows' run `i` drawn together, with a recorded seed. The same estimator is used inside every resample.
  - **Outcomes**, in this order of precedence:
    - **Loss**: a quality gate failed and its gate evidence is valid, whatever else holds.
    - **Insufficient evidence**: as listed above, including missing or invalid gate evidence.
    - **Loss**: the loss ratio is at most `1 / 1.02` and its interval lies below 1.
    - **Win**: the win ratio is at least 1.02 and its interval lies above 1.
    - **Tie**: anything else.

    A fixture checks that a failed gate with a system-timing speed row is a loss.

    A fixture checks that a comparator at 100 ms with 5 ms of displaced work against AMPK at 98 ms is a tie.
  - **Goals.** A decode win against a comparator needs a win against every measured free-running schedule of it. The goal of Section 1.1 is met only by a win against every eligible row of every comparator (Section 11.5) under these pairings; that is what "the strongest comparator" means.
    - Section 11.6's optimization loop fires on any loss, and on any tie or insufficient evidence where the comparator's unadjusted median is better.
    - A measured ceiling never changes a verdict and never satisfies any goal of Section 1.1. A separately measured ceiling, in the metric's own units, can close a decode or prefill optimization investigation once AMPK reaches 90% of it. For decode it is the measured memory bandwidth divided by the bytes a token traverses (weights plus KV cache at the prompt length), in tokens per second. For prefill it is the measured peak throughput of the kernels' arithmetic, integer dot products on the CPU and binary32 matrix tiles on Metal, divided by the operations per token. Any exception to the goal is a maintainer waiver, recorded with its reason; a ceiling may justify one.
    - Appendix C records each verdict with the ids of both rows, the session and every input.

### 3.2 Paging Eligibility

- **Paging in warm intervals.** For every native row the harness records, inside each warm timed interval (prefill, warm time to first token, the bridge and decode), the process-wide paging counters of its platform: major and minor faults on Linux and Android, where a zram or swap read is a major fault; on Apple platforms, page-ins, the task's fault count (`task_events_info` `faults` and `cow_faults`, which include the soft faults of a mapped page still in the unified buffer cache), compressor decompressions and the change in compressed bytes; and everywhere the file reads and backend weight transfers. Cold metrics (cold time to first token, cold start, cold-cache rows) are labeled end-to-end and exempt, since making weights resident is part of what they measure. Counters are process-wide, a weight mapping's resident size can end where it started even after its pages were dropped and refaulted, and weights may also live in anonymous memory (copies and repacks) that can be swapped or compressed, so no fault is ever attributed.
  - **Scope.** When a trigger below fires in an interval, it demotes to system observations the timings of every metric whose consumed work ran in that interval (a bridge trigger demotes decode).
  - **Every pair.** Any major fault, page-in, swap-in, decompression, file read or backend weight transfer is a trigger. Minor faults are a trigger when their count times the page size reaches 1% of the weight bytes the interval traverses, which weight refaults reach and allocator faults stay far below. On Apple platforms the minor-fault class is the task's soft faults: `faults` minus `pageins`, plus `cow_faults`.
  - **Residency-mismatched pairs.** Any nonzero count at all, every minor fault and compressed-byte change included, is a trigger.
  - **Missing counters.** An adapter that cannot collect the counters gives those metrics insufficient evidence.
  - **Browsers.** Browser rows use the counters of their attributed processes where the platform exposes them (`/proc/<pid>/stat` on the Linux desktop). Where it does not (Chrome on Android hides other processes' entries), a residency-matched browser pair (matched or best), whose engines both keep their weights in linear memory, is exempt from the missing-counters rule and the every-pair rule, and the verdict records the paging as unmeasured.

  Fixtures run on Apple platforms as well as Linux and Android, except where a platform lacks the mechanism. Each checks a stated pairing:
  - page-table entries for at least 1% of the traversed weights dropped with the file cache still warm, once before a prefill and once before a decode that gathers embedding rows the warm-up never touched. This produces only minor faults (on Apple platforms the test first asserts that `faults` rose and `pageins` did not), and must demote both a map-against-copy and a map-against-map pair;
  - allocator-scale minor faults below the 1% threshold, which keep a matched pair eligible;
  - a helper thread that evicts part of the mapping from the file cache and refaults it during the timed interval, so its resident size ends where it started; the major faults or page-ins demote any pair;
  - a swapped-out anonymous weight copy (a repacked buffer) refaulted during decode, on Linux, Android and macOS, and a compressed-only variant under `memory_pressure` on Apple platforms (iOS has no swap); both demote any pair;
  - a lookahead pass that refaults weights from disk during the bridge, with every decode-window counter at zero; it demotes decode in any pair.

  Appendix C records the counters per interval.

### 3.3 Shader-Cache Evidence

- **Charged-memory gate.** The gate runs in a **cold, fresh process with an empty Metal shader cache**: the pre-open snapshot precedes the first Metal call, and the system's shader cache for the test app is reset (a fresh install of the test app on iOS; its per-user Metal cache directory removed on macOS). Removing files is not proof, so each device and OS build is qualified by observable evidence that the gate run compiled: its library compilation and pipeline creation must take at least five times as long as the same steps with a warm cache, measured in calibration. The Metal allowance is measured under the same verified state. A run without that evidence is reported as process-cold only, and the charged-memory gate stays incomplete until a verified run exists. The outcomes are explicit: a valid, verified cold run whose excursion exceeds `B` fails the gate, and a run whose baseline is invalid (the diagnostic below fails) is inconclusive.
- **Residue calibration.** The residue `R1` of the gate's baseline diagnostic is measured over several fresh calibration processes on the same device and OS build, each reset the same way (a fresh install on iOS, a cleared cache directory on macOS) so that calibration never primes the gate's shader cache.
- **Benchmark rows.** Cold time to first token and cold start are reported for an empty and for a warm system shader cache. The shader-cache state is a pairing key: the verdict metrics are `ttft_open_empty_cache` and `ttft_open_warm_cache`, and the empty-cache trial resets the cache, with the compile evidence of Section 7.4, before every measured repetition.

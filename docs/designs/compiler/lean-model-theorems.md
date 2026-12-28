# Theorems of the handwritten models, one by one

This lists every public theorem of seventeen handwritten models, with what checks the same thing on the shipped code.

The first six models are ready to delete, as their records in [the remediation
design](lean-coupling-remediation-design.md) say. For each group a fault was planted in the shipped source, and the
named test failed. A theorem that says something about the model only, or that is a step of a proof, is dropped with
the model, and the reason stands beside it.

The other eleven models stay for now. Of their 1,873 theorems 455 are covered, 28 are covered in part, 380 have a
reason, and 1,010 are open. [The parts file](lean-model-parts.tsv) says what covered means for each row:
- Covered: every part that the file lists for the theorem is checked. For each part it names the input of a probe, the
  planted fault and the test. The probe runs the shipped code on that input. On the clean code the premises and the
  part hold. With the fault the premises still hold, the statement doesn't, and the named test fails. A passing suite
  alone doesn't count.
- Covered in part: the same, but the statement has at least one more part, which the file names as "not checked".
- Reason: the theorem is about the model only, is a step of a proof, follows from its own premises, or says something
  that shipped code does differently on purpose or that nobody can observe.
- Open: no probe shows it, or the shipped code doesn't do what it says. That doesn't mean that the shipped code is
  wrong.

What this doesn't promise:
- One reader listed the parts, with a script that splits the statements. Reviewers compared a share of the rows with
  the Lean text, one of them 91 of the 472 that were covered then and the other at least 25. So a part that nobody
  noticed can be missing. When a row turns out to be incomplete later, it is corrected here like any other mistake.
  Parts that are known to be missing are in the file.
- A part is checked on the inputs that the file names, not on all inputs. For a statement about every reachable state
  these are the steps that are named there.
- Several parts can share one probe and one fault. The probe checks each of them, but the fault may break only one.
- A theorem of the form "accepted, so the input is good" is probed the other way round: the input is bad, which holds
  on the clean code and with the fault, and it has to be refused. Some of these probes don't also show that good input
  is still accepted; for that they rely on the named test.
- The probes run the copies of a rule that the entry names. Nobody has proved that lib/ has no other copy.
- Where a theorem is meant in a narrower reading than its text, the section says so.

The first version of this list said 498 covered, the second 485, the third 477, the fourth 472, the fifth 460. Each
time a review found rows that promised more than their probes showed. So the parts are written down now.

Models that aren't listed stay until somebody has gone through them in the same way. Their records name what is still
open.

## `acr/A64PreemptSafe.lean`

Test: `tests/acr/codegen/t102_acr_preempt_verify.aln`. It cuts the verifier, the rewriter, the poll, the switch and
the guard arithmetic out of the compiler's source and runs them on the host. `make test-acr-a64` runs the results
under QEMU, and the compiler's own `xa-acr-selftest-a64`, which has more programs for the verifier.

- `coldEntry_ok`, `scanCold_poison`, `scanCold_none`, `cold_stub_sound`: a slow stub counts only when it is defined
  once, calls the slow poll and jumps back to its own poll. Seeded programs with stubs that are wrong in one detail.
  Faults: a second definition accepted, another callee, another way back, far branches forgotten.
- `matchInline_iff`, `matchInline_rest`, `matchInline_none_of`, `matchInline_rejects_base`,
  `matchInline_rejects_offset`, `matchInline_rejects_imm`, `matchInline_rejects_cond`,
  `matchInline_rejects_missing_str`, `matchInline_rejects_addr_taken`, `matchInline_rejects_cold`,
  `matchInline_program_sound`: each poll that is wrong in one detail, alone in a loop and in 700 seeded programs.
  Faults: any base, amount or condition accepted, no store, any stub, a stub whose address was taken.
- `fastSeq_effect`, `fast_path_preserves`, `slow_path_enters_cold`, `diamond_bisim`,
  `diamond_preserves_callee_saved`, `NoOvf.i64`, `subsRes_of_gt`, `subs_overflow_witness`, `le_iff_exhausted`,
  `le_unique`, `mutated_cc_witness`: both polls run for budgets from -2^63 to 2^63 - 1, with every register and all
  memory compared. Faults: another condition, amount or offset, a budget that is not stored.
- `stepJtbl_reset`, `stepJtbl_wrong_base`, `stepJtbl_non_table`, `clobber_split_kind`, `jtbl_clobber_rejected`:
  every instruction that can come between the address of a table and the jump, other registers and other addresses.
  Faults: the table kept after any instruction, any base, any address, any register for the jump.
- `resolveJt_sound`, `resolveJt_nonlocal`, `resolve1_jtbl_nonlocal`, `jtbl_nonlocal_rejected`,
  `jtbl_nonlocal_witness`, `jtbl_empty_rejected`, `jtbl_edges`, `jtbl_loop_witness`, `jtbl_polled_accepted`,
  `jtbl_unpolled_tail_rejected`, `indirect_after_poll_accepted`: the verifier with the compiler's own map of tables:
  targets elsewhere, an empty table, a loop and a tail jump through each target, also through the function that the
  compiler calls. Faults: only the first target followed, a target elsewhere skipped, an empty or unknown table
  accepted, the map of tables not handed on.
- `jtbl_fallback_boundary`, `jtbl_uncovered_boundary`: dropped. They state a limit of the verifier and no guarantee:
  on AArch64 a block with the name of a table target that no table names is not followed. The shipped verifier has
  this limit too, and no test pins it, so that it may be lifted.
- `verify_sound`, `cycle_rejected`, `cycle_check_iff`, `acyclic_passes`, `tail_reach_rejected`,
  `jcc_unresolved_rejected`, `brInd_reach_rejected`: the verdict on 700 seeded programs equals that of a walk over
  single instructions. Faults: a tail jump, an indirect jump or an unknown branch let through, each kind of branch
  forgotten.
- `verify_latency`: the reported longest run without a poll equals that of the walk, and 100,001 instructions are
  refused. Fault: a higher limit.
- `rewriteAux_spec`, `rewrite_no_poll_left`, `rewrite_stub_count`, `pollCount_pos`: 150 seeded programs with called
  polls keep their verdict, no call of the poll is left, and each gave one stub. Faults: only the first poll
  rewritten, one label for all, another condition or amount written.
- `plain_poll_loop_accepted`, `inline_loop_accepted`, `skipped_poll_loop_rejected`, `site_loop_accepted`,
  `mutated_cond_loop_rejected`, `wrong_base_offset_rejected`, `wrong_imm_rejected`, `missing_str_rejected`,
  `cold_stub_mutations_rejected`, `unpolled_tail_rejected`, `polled_tail_accepted`, `mutated_cond_tail_rejected`,
  `address_taken_pad_rejected`, `dead_trampoline_accepted`, `trap_branch_accepted`: examples of the rules above. The
  seeded programs hold each kind, and the single cases of the test the rest: all six ways to take the address of a
  label, and a second entry of a function. Faults: each of the six forgotten, the second entry forgotten.
- `roundUp_ge`, `roundUp_dvd`, `guard_page_aligned`, `stack_page_aligned`, `guard_covers`: the two expressions of
  `rt_acr_init`, for every stack size and every frame of up to two pages. Faults: no room for the page without
  access, half a page, no room for the largest frame, rounding down or to 4 KiB, the margin of the other
  architecture.
- `guarded_frame_above_guard`: follows from the margin and from the check at the entry of a function.
  `t27_large_frame_stack_guard.aln` runs that check, also under QEMU: small frames stop inside the stack and large
  ones earlier. Faults: no check, another condition, no check in the prologue, a broken sum for large frames.
- `tst_mask`, `orr_tst_aligned`, `switchOk_iff`, `switch_sp_aligned`, `switch_rejects_misaligned`,
  `init_frame_aligned`, `stack_tops_aligned`: every misalignment of the stack pointers, the save slot and the
  context, and the frames that the shipped routines write. Faults: each check removed or weakened, a frame of
  another size, a stack top off by 8.
- `upd_same`, `upd_other`, `upd_upd`, `scanCold_nonlbl`, `defCount_nonlbl`, `PFWalk.start_lt`, `PFWalk.last_lt`,
  `lastOf_append`, `PFWalk.append`, `ExecWalk.toPF`, `npl_of_all`, `canWalk_succ_iff`, `canWalk_of_walk`,
  `canWalk_succ`, `canWalk_le`, `cycle_pump`, `noWalk_short`, `noWalk_acyclic`, `le_maxL`, `maxL_map_mono`,
  `best_eq`, `best_succ`, `best_le`, `walk_best`, `icnt_le_max`, `walk_le_width`, `tailDfs_sound`, `closed_walk`,
  `verifyGraph_sound`, `resolveAll_length`, `resolveAll_get`, `resolveAll_none_of_mem`, `mem_rootsAux`,
  `walk_of_canWalk`, `walk_prefix`, `cycle_of_dup`, `walk_nodup_len`: dropped as steps of the proof. They are facts
  about lists, walks and the model's own search, which the results above rest on.

## `acr/RaftSafety.lean`

Test: `tests/acr/net/distribution/t95_acr_raft_sim.aln`. It runs the shipped replica actors and checks every item
below after every message, tick, restart and compaction. The rules themselves are proved over the code for all
inputs in `bench/verify/acr/AcrRaftProof.lean`.

- `twiceMajorities`, `overlapOrBound`, `quorum_intersection`, `single_majority`: every count of votes for up to 12
  replicas and counts whose double does not fit, a majority behind every leader and every commit. Fault: half is
  enough.
- `election_safety`: one leader for each term, elected by a majority that voted in that term, one vote for each
  replica and term, also after a restart. Faults: votes of the term before still count, a refused vote counts, an
  election in the old term, no vote for itself, a restart that forgets the vote.
- `log_matching`: two logs that agree on the term of an index agree on everything before it. Faults: no check of the
  previous term, a conflicting entry kept.
- `leader_completeness`: a new leader holds every committed entry. Faults: a vote without comparing logs, a request
  for votes that claims the newest log or the candidate's own term.
- `committed_durable`: a replica that holds a committed entry keeps it, in its log or behind its snapshot. The model
  keeps it in the log for ever, which the code does not do, so the statement about the log is dropped. Faults: a
  suffix cut off by a late message, entries lost by a snapshot.
- `state_machine_safety`: no replica commits another entry at an index, and a leader commits only through an entry
  of its own term. Faults: an older term committed by counting, a follower that acknowledges its own last index.
- `snapshot_monotonic`, `snapshot_committed`: a snapshot never moves back and covers committed entries only. Faults:
  an old one installed, one past the applied state, one with a wrong term.
- `merge_cases`, `merge_entry`, `merge_sorted`, `merge_termLe`, `merge_gets`, `merge_keeps`, `sorted_append`: the
  log after new entries has no gap, its terms never go down, and it keeps what it shared. Faults as for log
  matching.
- `commit_reachable`: the test counts leaders, commits, cut logs, snapshots, confirmed writes and answered reads,
  and fails when a schedule does not reach enough of them.
- `inv_init`, `Inv.unique`, `Inv.matching`, `Inv.leaderHas`, `Inv.upToDateHas`, `Inv.keep`, `inv_startElection`,
  `inv_vote`, `inv_becomeLeader`, `inv_appendEntry`, `inv_deliver`, `inv_commit`, `inv_compact`, `inv_step`,
  `reachable_inv`: dropped as steps of the proof. They say that the six properties above survive each action, and
  the test checks these after each action.
- `upd_same`, `upd_ne`, `getElem?_lt`, `eq_of_take`, `prefix_getElem?`, `take_getElem?`, `append_one_getElem?`,
  `getElem?_some_of_lt`, `updVote_keep`, `updVote_cases`: dropped. They are facts about Lean lists and functions.

## `otel/OtelContextProofs.lean`

Test: `tests/otel/otel_domain_test.aln`.

- `lowerHexVal_hexNibbleByte`, `hexNibbleByte_lowerHexVal`, `lowerHexVal_rejects_uppercase`, `hex2_roundtrip`,
  `hex2ToByte_lt_256`: every byte at each of the 55 places of a header. Faults: capitals or `g` accepted.
- `decodeU32BE_encodeU32BE`, `ctxEncode_length`, `ctxDecode_ctxEncode_roundtrip`: headers and contexts with ids of
  one digit come back, local and remote. Each of the seven numbers of a context is tried on both sides of its range,
  and flags from -300 to 600 beside ids in digits: what does not fit, and an id of zeros, gives no context. Faults:
  two parts of an id exchanged, every context marked remote, each limit removed or one higher, flags of 256 cut to 0.
- `ctxDecode_rejects_bad_remote`: every last byte. Fault: any byte accepted.
- `parseTraceparent_rejects_short`, `parseTraceparent_rejects_version_ff`, `parseTraceparent_rejects_all_zero_tid`,
  `parseTraceparent_rejects_all_zero_sid`, `parseTraceparent_rejects_v00_trailing`: every prefix, all versions, ids
  of zeros and tails, for the plain parser and the table. Faults: each of the checks removed.
- `parseTraceparent_formatTraceparent_roundtrip`, `parseTraceparent_preserves_8bit_flags`: all versions and flags.
  Fault: only the lowest flag kept.
- `headerNoCtl_rejects_cr`, `headerNoCtl_rejects_lf`, `headerNoCtl_rejects_nul`, `parseTracestateBytes_rejects_ctl`:
  every byte in a key and a value of both lists. Faults: a control byte in the tail of a header, any byte in a key
  or a value.
- `noDupKeys_rejects_dup`: equal keys of every length at every pair of places, and keys that differ in one byte.
  Faults: each comparison that looks at a part of the key, and no comparison.
- `tsTruncate_member_bound`, `tsTruncate_byte_bound`: 1 to 140 members, 512 and 513 bytes. Faults: 33 members, 513
  bytes.
- `parseBaggageBytes_bounds`, `parseBaggageBytes_rejects_trailing_comma`: 64 and 65 members, 8,192 and 8,193 bytes,
  empty members. Eleven kinds of a last member behind up to four others, with seven ways to go wrong after it, for
  the list parser and for the fast path of the bundle, whose text is compared, with four kinds of blanks at the
  commas. Faults: each limit one higher, a comma at the end accepted, also behind a property, and a fourth member
  read by the fast path, which has room for three.
- `bundle_normalized_roundtrip`, `bundle_empty_tp_drops_tracestate`, `bundle_malformed_ts_keeps_valid_tp`: all three
  headers together, with blanks, repeated keys and a list that is no list. Faults: a malformed list passed on by
  each of the three ways through the parser, and a list kept without a trace.

## `otel/OtelProtoProofs.lean`

Tests: `tests/otel/otel_domain_test.aln` and `otel_core_test.aln`. The checks of the flag word and of the length are
also proved over the code in `bench/verify/otel/OtelRawGuardProofs.lean`.

- `flagsValid_rejects_remote_without_has`, `flagsValid_rejects_reserved_mid`, `flagsValid_rejects_reserved_hi1`,
  `flagsValid_rejects_reserved_hi2`, `flagsValid_rejects_bad_span_kind`, `flagsValid_rejects_bad_status_code`,
  `flagsValid_rejects_bad_inline_cnt`: every bit and every value of the flag word. Faults: each check removed.
- `headerValid_rejects_zero_tid`, `headerValid_rejects_zero_sid`, `headerValidBytes_accepts_concrete_root_span`,
  `headerValid_accepts_zero_parent_span_id`: ids of zeros, also in one half. Faults: a check removed or cut in half,
  a root span refused.
- `headerValid_rejects_length_mismatch`, `headerValid_total_size_bound`: every prefix, a record with bytes behind
  it, a byte too many inside a record of an attribute, and both sides of the limits of 1,024, 2,048 and 16,384 bytes.
  Faults: each limit removed, a longer or shorter record accepted, in-line and dynamic.
- `inlineTlvsValid_rejects_non04`, `stepDynTlv_preserves_caps`, `foldDynTlvs_enforces_caps`,
  `stepDynTlv_rejects_dup_status_msg`, `stepDynTlv_rejects_dup_tracestate`, `stepDynTlv_rejects_unknown_tag`,
  `decodeRecordTlvs_parity_and_combined_cap`: every tag in both parts, 128 and 129 of each kind, repeated tags and
  wrong counts. Faults: each limit one higher, a repeated tag taken.
- `bareAttrsValid_enforces_cap_and_exact_end`: 128 and 129 attributes of an event and of a link, and a byte behind
  them, also when there are none. Faults: the limit one higher, an early end accepted.
- `valTreeValid_enforces_bounds`, `valTreeValid_rejects_depth_gt_8`: depth 8 and 9, trees that branch with 256 and
  257 nodes, 4,096 bytes. Faults: a deeper array, nodes counted for one branch only.
- `encodeVarint_nonempty`, `decodeVarint_encodeVarint`, `decodeTag_encodeTag`, `frameSubmsg_length`,
  `unframeSubmsg_frameSubmsg`: a reader in the test finds integers around every power of two, strings of 1 to 16,400
  bytes and values of all seven kinds inside each other again, byte by byte and with exact lengths. Faults: the
  limits between lengths of integers and of frames, bytes in another order or repaired like text, a wrong field.
- `decodeVarint_rejects_11_bytes`: the reader of `lib/data/protobuf_wire.aln`, which reads the collector's answers,
  with varints of 1 to 12 bytes, every last byte and a cut before it, alone and as the number of refused spans. More
  than ten bytes or 64 bits are refused. `tests/stdlib/codec/protobuf_test.aln` checks it too. Faults: the tenth
  byte not looked at, or allowed to be 2, and a bit lost.
- `sanitizeUtf8_always_valid`, `sanitizeUtf8_idempotent`: all strings of one and two bytes, three and four bytes
  from both sides of every boundary, and a bad byte at every place of up to 40 bytes. Faults: each word that a fast
  path reads left out.

## `otel/OtelSamplerProofs.lean`

Tests: `tests/otel/otel_domain_test.aln` and `otel_core_test.aln`, which has ids at the exact threshold of the
smallest and of the largest ratio.

- `validateSamplerCfg_rejects_reserved_bits`, `validateSamplerCfg_rejects_ppm_gt_max`,
  `validateSamplerCfg_rejects_bad_kind`, `validateSamplerCfg_rejects_bad_arm0`: every word from -3 to 8,300. Faults:
  each limit one higher.
- `ratioThresholdU50_exact`, `ratioThresholdU50_overflow_free`, `ratioThresholdU50_endpoints`,
  `ratioThresholdU50_mono`: all 1,000,001 ratios against exact division. Faults: a shift by one less in either half.
- `evalRatio_zero_always_drops`, `evalRatio_max_always_samples`, `evalRatio_mono`: ids at and beside the threshold
  for every ratio tried. Faults: less or equal for less, one bit more of the id, the wrong part of the id.
- `packSamplerWord64_roundtrip`, `packSamplerWord64_injective`, `packSamplerSplit_eq_word64`,
  `packSamplerWord_fits_u64`: every valid word comes back, and the short ways to a word (none, all, a ratio, the
  answers of a parent) give the word of their parts. Faults: one bit less of the upper half, a ratio that takes all,
  all that takes none, two answers exchanged.
- `applyFlags_lt_256`, `applyFlags_preserves_upper_bits`, `applyFlags_sampled_bit`: numbers from -1,024 to 1,300 and
  far beyond 32 bits for every decision, and ten values of the flags, two of them no byte, for every valid word.
  Faults: an upper bit lost, the sampled bit kept, bits above the byte let through.
- `evalSamplerWord_valid_output`, `evalParentBased_all_five_arms`: all 1,620 valid words with every situation of the
  parent. Faults: two arms exchanged, the flags of a parent that is not there.
- `tailBufEmpty_inv`, `tailAdmitNew_preserves_inv`, `tailAdmitExisting_preserves_inv`, `tailEvictKey_preserves_inv`,
  `tailBuf_global_caps`: 100 seeded sequences against a list with all four limits, for policies with every
  combination of what they keep. Faults: each limit one higher or removed, bytes not given back.

## `web/AlienWebWave75Safety.lean`

Tests: `tests/web/pure/web_rules_test.aln` (rules), `tests/web/w75_transport_rfc_test.aln` (transport),
`tests/mvc/mvc_w75_range_head_test.aln` (stored files), `tests/web/pure/web_domain_test.aln` (hints),
`tests/web/pure/w7_compress_pure_test.aln` (compression). The servers' own suites check HEAD and the status too:
`tests/web/server/perf_http_alnr_test.aln` and `r101_web_typing_regress_test.aln`, with pages sent in parts.

- `respHeadLen_non_head_fails_closed`, `head_always_zero_body_bytes`, `head_zero_body_across_h1_h2_h3`,
  `respHeadLen_nonneg_emits_exact_cl`, `respHeadLen_neg_omits_cl`, `respHeadLen_204_omits_cl`,
  `respHeadLen_304_omits_cl`, `nonfinal_status_fails_closed`, `respHeadBody_bytes_cl_parity`,
  `respHeadLenOf_normalizes_neg`, `transport_parity_head_len`, `head_framing_witness`: statuses from 100 to 619 with
  each kind of body, in the serializer of HTTP/1.1 (rules), live over HTTP/2, and in the last step of HTTP/3
  (transport). HTTP/1.1, HTTPS/1.1, which has a loop of its own, and HTTP/3 are live for a few of them. Faults: each
  check removed in each of the four, a length for status 200 or for 2xx only, a body after HEAD for a page or from
  status 400 on, a status of 101 sent. The server's own errors to HEAD are an open question, see the record.
- `respHeadBody_deferred_never_fabricates_zero`: a page that is made while it is sent has no declared length
  (rules). Fault: a length of zero.
- `respHeadLen_is_bodyless_head`, `respHeadLen_no_synthetic_etag`, `respHeadLen_no_compression`: an answer that only
  declares a length (compression). Faults: it counts as an answer with a body, or as one of that many bytes.
- `duplicate_range_field_none`, `duplicate_range_headers_yield_full`, `weak_if_range_disables_partial`,
  `nonmatching_if_range_disables_partial`, `malformed_or_repeated_if_range_disables_partial`, `head_never_ranges`:
  every sign that a request wants no part (rules, stored files, and files of a bundle in the transport test). Faults:
  the first of two fields used, for stored files and for a bundle, a weak tag taken, a part for HEAD.
- `rangeResolve_slice_bounds`, `clampSlice_bounded_memory`, `zero_cap_fails_closed`, `rangeSpecCap_slice_bounded`,
  `empty_total_pos_suffix_yields_whole`, `zero_suffix_yields_unsat`, `start_ge_total_yields_unsat`: all ranges of up
  to 8 bytes with limits of up to 8 (rules and `tests/mvc/mvc_domain_test.aln`). Faults: each bound moved by one.
- `backend_range_parity`, `byte_range_witness`: the same requests to files, memory and a mock of S3 (stored files).
  Faults: the limit ignored in each of the three, and each check of the answer of S3 left out: its start, its end and
  its length.
- `valid_hint_bytes_in_range`, `valid_hint_no_cr`, `valid_hint_no_lf`, `valid_hint_no_nul`, `valid_hint_no_htab`,
  `valid_hint_no_ctl_or_del`, `valid_hint_no_trailing_sp`, `valid_hint_bounded_and_uri`,
  `emitted_103_injection_free`: every byte in a link, 2,048 and 2,049 bytes (hints). Faults: each check removed.
- `suppress_http10`, `suppress_http3`, `suppress_304`, `suppress_4xx`, `suppress_5xx`, `suppress_below_200`,
  `empty_hints_never_emit_103`, `over_max_hints_never_emit_103`, `early_hints_witness`: every status, no links, 16
  and 17 (rules), HTTP/1.0, every status live over HTTP/2, which has a rule of its own, and every status in the last
  step of HTTP/3 (transport). Faults: links before a status of 304, 400 or 4xx, 17 links, links for HTTP/1.0, and the
  reserved field left in an answer of HTTP/3.

## `acr/CrdtSec.lean`

Tests: `tests/acr/t40_acr_crdt_swim.aln`, which runs randomized histories for all five shipped types through the wire
format and then a live five-node cluster, and `tests/stdlib/text/rope_crdt_test.aln` for the second copy in
`lib/store/crdt.aln`. `bench/verify/acr/AcrCrdtProof.lean` proves the extracted register order and merge arithmetic.
Both copies now have an exhaustive small-domain sweep against an independent integer oracle. The ACR sweep covers
4,096 grow-only counter triples, 5,832 up/down triples, 5,832 register triples and 18,963 OR-set histories. The store
sweep covers 5,832 counter triples, 13,824 register triples including removals, and the same 18,963 OR-set histories.
Each history shares a base, branches by replica, merges in both orders and groupings, merges stale states again, and
adds after the merge. No theorem is open. Another lane is trying to prove these laws for the shipped code first, so
the file stays for now. Each covered theorem has a probe for every copy, part or protocol named here. All 36 have one
for each shipped copy, and the three delivery theorems one for each type in it.
- `merge_left_comm`, `merge_absorb_right`, `merge_absorb_left`, `merge_four_exchange`, `foldMerge_append`,
  `foldMerge_merge_init`: Reason. These are consequences of the abstract join-semilattice laws, so no shipped function
  decides them. A script shows that the right-absorption and fold lemmas are used by later theorems; the other three
  aren't used at all. The concrete laws they rest on are checked below.
- `sec_swap_updates`, `sec_dup_update`, `sec_reverse_updates`: Covered. For every randomized triple of every type, t40
  merges the history forwards, reversed and with deliveries repeated, then compares canonical states; a live cluster
  also converges. Faults, for grow-only and up/down counters, registers and sets in both copies: a merge that depends
  on the order, and one that counts or changes a repeated state.
- `GCounter.merge_comm`, `GCounter.merge_assoc`, `GCounter.merge_idem`, `GCounter.value_mono_left`,
  `GCounter.value_mono_right`, `GCounter.value_inc_mono`, `PNCounter.merge_comm`, `PNCounter.merge_assoc`,
  `PNCounter.merge_idem`: Covered. The sweeps check both counters' laws and exact values after increments and merges,
  including steps below one, which change nothing, and saturation at the fixnum cap. The store copy gets the same
  treatment in rope_crdt_test, whose 2,000 randomized runs require every replica to agree. Faults: shared counts that
  are overwritten, added, taken from the smaller side or one too high when they differ, and an increment that
  overwrites. The up/down counter has its own three, in its decrements or in how its halves meet, which the grow-only
  checks can't see.
- `listLt_irrefl`, `listLt_trans`, `listLt_trichotomy`: Reason. They build the model's order on Lean lists and are
  used only in its typeclass instance. Shipped code orders byte strings instead, and t40 sweeps the shipped comparison
  around word and tail boundaries in both directions.
- `LWWRegister.lt_trans`, `LWWRegister.lt_trichotomy`, `LWWRegister.lt_asymm`, `LWWRegister.merge_comm`,
  `LWWRegister.merge_assoc`, `LWWRegister.merge_idem`, `LWWRegister.tie_breaker_replica`: Covered. The register order
  is timestamp, replica and then value. t40 checks the laws and each tie, while AcrCrdtProof proves the extracted
  order and winner for all inputs. Faults: no order between two values of one stamp, timestamps in a cycle, both
  directions of two timestamps, the value considered before the replica, and an equal register that comes back newer.
- `ORSet.merge_comm`, `ORSet.merge_assoc`, `ORSet.merge_idem`, `ORSet.add_wins_over_concurrent_remove`: Reason.
  Shipped code has no clockless observed-remove set, and these laws and add-wins are checked on the clocked set below.
- `ORSet.remove_removes_observed`: Covered. t40 once only removed an element with one dot. It now removes an element
  carrying dots from two replicas and requires both contains and elements to hide it. Faults: only the first dot
  removed, and only the first removal carried out.
- `ORSetC.merge_comm`, `ORSetC.merge_assoc`, `ORSetC.merge_idem`, `ORSetC.empty_inv`, `ORSetC.freshDot_not_added`,
  `ORSetC.freshDot_not_tombstoned`, `ORSetC.freshDot_fresh`, `ORSetC.add_inv`, `ORSetC.remove_inv`,
  `ORSetC.merge_inv`, `ORSetC.add_contains`, `ORSetC.merge_then_add_contains`,
  `ORSetC.add_wins_over_concurrent_remove`: Covered. The clocked set in lib/acr_tls_mods/acr_crdt.aln mints a dot
  above the replica clock, tombstones observed dots, and its decoder refuses dots above their clock, a dot shared by
  two elements, and tombstones for dots it never saw. t40 checks the merge laws, add-wins, fresh dots, a merge with a
  stale snapshot followed by an add in both orders, wire round trips and the cap; rope_crdt_test independently checks
  the store copy's add-wins rule. One qualification matters: an add at the fixnum cap returns the state unchanged, so
  the add-contains claim isn't true of shipped code without saying that the clock is below the cap. Faults: tombstones
  or live elements of one side only, lost adds, added clocks, an empty set with a dot, a reused dot, a clock that
  doesn't advance, a removal that clears the clock, clocks merged by minimum, an element that can't come back after a
  removal, and a removal that wins.
- `LWWRegister.lt_irrefl`: Reason. The store comparison is pinned when identical registers compare unequal, but the
  private ACR `lww-lt` returning true for equal registers changes no merge result, so no live test can catch that
  fault. The bound proof covers the extracted ACR order; it does not cover the store copy as a whole.
- `OrdSum.merge_comm`, `OrdSum.merge_assoc`, `OrdSum.merge_idem`: Covered. t40 merges every pair and triple drawn from
  the five tagged types, where the higher rank wins across types. Faults in the tagged merge itself: the first
  argument wins, three ranks in a cycle, and a counter that grows when it meets itself.

## `acr/SessionSafety.lean`

Tests: `tests/acr/lifecycle/t42_acr_sessions.aln`, run by the ACR runners with a four-message mailbox, and
`bench/verify/acr/AcrSessionProof.lean` for the extracted batch arithmetic. New checks add an exhaustive protocol
sweep and capacity checks. The model still can't go, because nothing executes a protocol descriptor.
Each covered theorem has a probe for every copy, part or protocol named here. Real actors are
driven to one state, and one step is taken there. The probes found two faults that
t42 passed and five that only made it hang, and it fails for each of them within ten seconds now.
- `dualNode_involutive`, `dualGraph_involutive`, `DualCompatible.symm`, `dualGraph_compatible`: Covered. The new sweep
  compares `protocol-compatible-p` with an independent oracle over all 83,521 pairs of two-state graphs with two
  labels, and it compares `protocol-dual` for every one of those graphs. Bad edges in each state and on each side,
  empty graphs and capacities -1, 0 and 1 are checked exactly too. Faults: a dual with a lost target or swapped arms,
  a select refused against its offer but not the other way round, and a receive refused against its own dual.
- `graphOutput_compat`, `graphInput_det`, `graphOutput_input_disjoint`, `graphConsume_append`, `graphConsume_nil`,
  `graphConsume_cons`, `graphConsume_end_empty`, `Lane.balanced_bounded`, `Lane.push_balanced`, `Lane.pop_balanced`,
  `Lane.grant_balanced`, `Lane.empty_bounded`, `GraphConfig.flip_flip`, `GraphConfig.activeCompatible_flip`: Reason.
  These describe consumption in the model's unbatched lane and the bookkeeping needed to flip a configuration. A
  script shows that each one is used by a later graph theorem. Shipped lanes return credit in batches, so this lane
  isn't the shipped one.
- `initialGraph_safe`, `graphLeft_preservation`, `graph_preservation`, `graph_credit_bound`, `graph_progress_send`,
  `graphStep_flip`, `graph_progress_empty`, `graph_progress_active`, `graph_progress_or_cleanup`,
  `graph_terminated_empty`: Open. Nothing in lib/, examples/ or tools/ runs a descriptor: `protocol-deadlock-free-p`
  only checks exact duality and a positive capacity, while sessions and channels know nothing about graphs. The
  descriptors in lib/web/proto.aln are exercised only by tests. The checker and the credited lanes are each tested
  well, but their combination isn't, and that combination is what preservation and progress claim. This is the reason
  to keep the file, or to write an executor test that drives both endpoints from descriptors under tight mailboxes.
- `batchedLane_initial_balanced`, `batchedLane_preservation`: Covered in part. t42 runs exact-credit, half-duplex and
  tight-mailbox conversations, so a lane that sends without credit, doubles it, loses it or returns it late either
  drops a message or stalls. New checks refuse sessions and channels with capacity 0 or -1. Faults: one credit too
  many at the start for the owner or for the worker, data or a choice sent without credit, a received item not
  counted, and one credit too many returned. Not checked: the messages that carry the credit. The model counts each
  acknowledgement under way with the whole capacity, and the probes see only the sum of the credit. The batch-size
  arithmetic itself is proved over the extracted code, with its caller pinned. One fault did survive the test:
  returning channel credit one by one doesn't show, because no live test makes the coordinator collect enough credit
  messages to expose a batch of one.
- `chan_producer_crash_progress`: Covered in part, by the same test and faults as the next entry. Not checked: that the
  channel is closed once the consumer takes the abort. The probe sees the abort arrive with its reason. The coordinator
  stays until the consumer ends.
- `chan_finished_channels_hold_no_coordinator`, `chan_closing_progress`: Covered. t42
  closes full and empty channels, kills producers and consumers before and during close, and counts live slots after
  finished channels and after an owner that exits without closing. Faults: a coordinator that stays after its owner
  left, an abort that isn't sent with or without credit left, one that is read before the item in front of it, and an
  end that isn't reported.
- `chan_initial_valid`, `chan_crash_close_nonblocking`, `chan_closed_clean_nonblocking`,
  `chan_after_close_nonblocking`, `chan_owner_exit_terminates_closed`: Covered in part. t42 repeats sends and closes
  after close and after a crash, and lets an owner exit after its consumer crashed or inside a close. Faults: one
  credit too many at the start, success or silence after the consumer's crash, success or a wrong reason after close,
  a message left for the owner, and a coordinator that stays after each kind of end. Not checked: that no item and no
  credit message is left in the state. The probes see the answers, the actors that have ended and the owner's mailbox,
  and these stand for it.
- `chan_finishing_step_releases_coordinator`: Covered in part. The coordinator is gone after an abort, after a
  finished close and after a close behind a crash, and a close doesn't answer while an item is unread. Not checked:
  that an open channel, or one whose owner crashed before the abort is sent, isn't finished by any step, and that taking
  the abort finishes the channel. The coordinator ends when the consumer ends.
- `chan_start_no_orphan`, `chan_start_ready_handle`: Covered in part. t42 checks failed starts for orphans. Faults:
  readiness reported before the consumer exists, a consumer that isn't watched, and a coordinator that ends at the
  start. Not checked: that the coordinator watches the consumer before it reports ready. t42 fails when it starts to
  watch right after the report, but no probe looks at the order. For `chan_start_no_orphan` the converse isn't checked
  either, that a watched consumer lives.
- `chan_post_close_step`, `chan_repeated_after_close_nonblocking`: Covered in part. After a clean end and after an end
  by an error every send and close answers closed, the coordinator is gone, and the owner has no message left. Not
  checked: that the counts of items and credit in the state stay, because no actor is left that holds them.
- `chan_preservation`: Covered in part. While the channel is open, a send takes one credit and a receive gives one
  back. Not checked: the count inside each credit message, the number of such messages under way, the credit not yet
  reported after each step, and the sums and the number of credit messages while the channel closes, after a crash and
  after an end.
- `batchedLane_ack_mbox_bound`, `batchedLane_rx_mbox_bound`, `batchedLane_endpoint_mbox_bound`,
  `batchedLane_no_credit_deadlock`, `chan_abort_slot_when_credit_pos`, `chan_abort_slot_when_credit_delivered`:
  Reason. Each follows from the invariant. Whether the shipped code keeps it is the question of
  `batchedLane_preservation` and `chan_preservation`, which are both covered in part. No code fault can meet the
  invariant premise and make the conclusion false.
- `batch_credit_msgs_bound`: Open. Faults that break the bound, including a batch of one and rounding capacity/2 down,
  pass t42. The extracted batch arithmetic is proved, but no logged fault gate covers this row.
- `chan_closed_error_nonblocking`: Open. Post-close operations do answer, but dropping the coordinator reply when a
  consumer crashes while close waits for credit survived t42. The caller still gets an answer with the wrong reason,
  so this row needs that exact state.
- `CallerStep.deterministic`: Reason. It says the model's step relation has at most one successor, and the later
  caller theorems use that step. No shipped function decides a relation, while the live outcomes are checked below.
- `orphan_freedom`, `unanswered_exit_closes`: Covered in part. Calls in t42 get exactly one reply or one close,
  including when the worker crashes or exits without answering. Faults, with the notice of the exit delivered: a
  caller that ignores a quiet exit, one that waits for a second notice after its answer, and a lost crash reason. A
  worker gate that isn't retired by hand survived, but it monitors its owner and exits with it, so that fault changes
  nothing a caller can see. Not checked: the number of receives. The model allows two until the call ends, and one
  after an exit without an answer. A call that takes two more passes the probes and t42.

## `acr/QuicH2Safety.lean`

This section covers the ACR stack the model names, and no more. AlienOS QUIC, the sans-I/O HTTP/2 stack, OS HTTP/2 and
gRPC's separate flow control weren't tested here. The tests are t97, t_r82, t78 and t99 for QUIC, and t36, t_w9c, t79
and t98 for HTTP/2; AcrQuicRulesProof.lean and AcrH2FlowProof.lean prove the extracted arithmetic. Each covered
theorem has a probe for every copy, part or protocol named here. Trees are built node by node, and the HTTP/2 steps
are the writer's and the server's own.
- `QuicSentTree.rotR_meta`, `QuicSentTree.rotL_meta`, `QuicSentTree.rotR_bst`, `QuicSentTree.rotL_bst`,
  `QuicSentTree.rebalance_meta`, `QuicSentTree.rebalance_bst`, `QuicSentTree.rebalance_balanced`,
  `QuicSentTree.insert_metaValid`, `QuicSentTree.insert_bst`, `QuicSentTree.insert_avl`, `QuicSentTree.lookup_insert`,
  `QuicSentTree.insert_exactBytes_fresh`, `QuicSentTree.delete_bst`, `QuicSentTree.delete_metaValid`,
  `QuicSentTree.delete_avl`, `QuicSentTree.lookup_delete`, `QuicSentTree.delete_exactBytes_present`,
  `QuicSentTree.delete_exactBytes_absent`: Covered. t97 inserts six packets in every order and acknowledges every
  subset in every accepted split into ranges, then runs seeded inserts, deletes and replacements. After each
  operation, with no size exception, it walks the tree and checks order, balance and every cached number against a
  sorted list, which is also what makes the height bounds hold. Faults: each rotation with old cached numbers or with
  swapped subtrees, no rotation, a height or count of the left side only, inserts on the wrong side, that drop a side
  or keep the old packet, and deletes that swap or lose a side, keep the next packet or touch an absent one.
- `QuicSentTree.snAll_exact`, `QuicSentTree.snRangeDesc_exact`, `QuicSentTree.ackedPackets_exact`,
  `QuicSentTree.lostPackets_exact`, `QuicSentTree.deletePackets_avl_lookup`, `QuicSentTree.ackPackets_lookup_iff`,
  `QuicSentTree.detectLost_lookup_iff`: Covered. t97 compares whole and ranged walks and acknowledged packets with the
  list; t78 checks loss at the exact packet and time thresholds; t_r82 replays seeded ACK sequences, including
  non-canonical and overlapping ranges, against an independent set model. Faults: a walk without its root, ranges that
  miss either end, packets acknowledged twice, ranges in another order ignored, loss after four packets or not at the
  exact time, a cut taken early or not at the edge, and lost packets that stay in flight.
- `QuicSentTree.metaValid_exact`, `QuicSentTree.tmax_spec`, `QuicSentTree.avl_fib_size_bound`,
  `QuicSentTree.avl_log_height_bound`: Reason. Each follows from the invariant, whose preservation is covered by the
  insert, delete and rebalance rows above. A fault that corrupts metadata or balance breaks the premise, not the
  conclusion on a valid tree.
- `QuicSentTree.cong_reachable_inv`, `QuicSentTree.bif_exact_conservation`, `QuicSentTree.send_nonprobe_cwnd_bound`:
  Open. The congestion model is stale: it proves NewReno, while shipped connections use CUBIC and keep 0.7 of the
  window. Its `cwnd + 100` bound also assumes packets of at most 1,300 bytes, but configuration allows datagrams of
  1,452 and the gate reserves 1,200, so the bound isn't true as written. t99 does show that a sender without
  acknowledgements stops at its window. Exact bytes-in-flight conservation isn't checked as one whole either: t_r82
  differentially tests the application space and t78 checks key discard, but no test accounts for all three spaces
  together. That test is what's still needed.
- `QuicSentTree.cwnd_ge_min_cwnd`, `QuicSentTree.ack_unsent_pn_rejected`: Covered. New t78 cases put a loss on both
  sides of the 2,400-byte floor and again from the floor itself, and the test already pinned one cut per congestion
  event. t_r82 sends ACKs of unsent packets and requires the protocol error with the accounting unchanged. Faults: no
  floor, unsent ACKs accepted, and one that moves the largest acknowledged number. Bytes kept after loss, a probe or
  key discard are caught too. Dropping the probe exemption survived, because what a probe resends leaves the bytes in
  flight first.
- `H2Safety.FlowControl.sendData_nonneg_and_conserves`, `H2Safety.FlowControl.settings_initial_window_step_sound`,
  `H2Safety.FlowControl.connWindowUpdate_overflow_fails_closed`: Covered. t79 audits both directions with a scripted
  peer that keeps RFC 9113 books, including padding and bodies that fit one frame; t_w9c stops DATA exactly at a
  100-byte stream window and at the shared 65,535-byte connection window; t36 covers overflow and changed initial
  windows, including the largest of several values in one SETTINGS frame. The receive-window guard itself can't fire
  today, since frames are capped at 16,384 bytes and credit returns at that threshold. Faults, for DATA that fits both
  windows: the connection window not debited for a long or a short body, and the stream window not debited. For new
  settings: the change ignored for all streams or for one, and an overflow accepted, also by an earlier value in the
  frame. And connection overflow accepted.
- `H2Safety.FlowControl.fc_reachable_inv`: Covered in part. The send side is checked: the bounds of the windows, what
  was sent against what was granted, and no window after the end. Not checked: the bounds of the initial window and of
  the two receive windows. The guard behind the receive windows can't fire today, so a fault in it isn't caught.
- `H2Safety.SrvStream.dropped_stream_never_reopens`, `H2Safety.SrvStream.srv_idle_rejects_even_and_future`: Covered.
  t36 sends DATA, HEADERS, WINDOW_UPDATE and RST_STREAM on idle, even, future, finished and reopened streams, and it
  opens a stream again that was open and reset, without END_STREAM. A new client PUSH_PROMISE case covers a frame a
  fault showed no test had ever sent. Faults: a reset stream opened again, and even or future streams not taken for
  idle.
- `H2Safety.SrvStream.srv_stream_reachable_inv`: Covered in part. t36 has the same cases. Every open or active stream
  was opened, is odd and isn't above the last one, and a stream that was reset isn't opened again. Faults: even
  streams opened, a stream active that was never opened, and the last stream opened twice. Not checked: that every
  entry of the model's history of opened streams is odd, isn't above the last one and is there once. The shipped state
  keeps no history.
- `H2Safety.HpackTable.evictToFit_spec`, `H2Safety.HpackTable.insert_preserves_inv`,
  `H2Safety.HpackTable.decodeSizeUpdate_sound`, `H2Safety.HpackTable.setProtoMax_preserves_inv`,
  `H2Safety.HpackTable.insert_evicts_fifo_tail`, `H2Safety.HpackTable.hpack_reachable_inv`: Covered. t98 feeds seeded
  blocks written byte by byte to the decoder and compares the table with a newest-first list after every block, then
  has the encoder talk to a second decoder. Faults: eviction 32 bytes late, a 31-byte entry overhead, entries kept
  beside an oversized one, the newest evicted in place of the oldest, updates above the limit, and a lowered limit
  ignored. One forced-update check survived because the decoder refuses the same block again at its end.
- `QuicSentTree.cong_reachable_witness`, `H2Safety.FlowControl.fc_reachable_witness`,
  `H2Safety.SrvStream.srv_stream_reachable_witness`, `H2Safety.HpackTable.hpack_reachable_witness`: Reason. These only
  show that the model's own states can be reached. The live tests above reach the shipped equivalents and count what
  they did, so a witness about the model adds nothing.

## `acr/TreeShakePoolSafety.lean`

Two subjects share this file, and they're in very different shape. The HTTP pool is checked closely by
tests/acr/net/http/t_w13e_browser_pool.aln and t106_acr_pool_coord.aln; runtime pruning is checked only as whole
programs by tests/acr/codegen/t_w13b_tree_shake.aln. The extended `http-pool-request-pinned-ex` copy has its own
ticket stripping, Host handling and a cap up to 1 GiB, checked by its own suite rather than by these rows. The file
can't go yet. Each covered theorem has a probe for every copy, part or protocol named here. The pruning ones run
inside the compiler, on small call graphs, and what a pinned request offers is seen by a program in the place of the
pool's coordinator. Where a theorem starts from an accepted dial, the probe uses one valid dial and one that breaks
the conclusion.
- `upd_same`, `upd_other`, `upd_upd`, `upd_self`: Reason. Facts about updating a Lean function. A script shows that
  the coordinator proofs use all four.
- `TreeShakeSafety.feature_le_refl`, `TreeShakeSafety.feature_le_trans`, `TreeShakeSafety.feature_le_antisymm`,
  `TreeShakeSafety.feature_bot_le`, `TreeShakeSafety.feature_le_top`, `TreeShakeSafety.reachStep_extensive`,
  `TreeShakeSafety.reachStep_valid`, `TreeShakeSafety.reachStep_monotone`, `TreeShakeSafety.reachStep_top`,
  `TreeShakeSafety.featureReachFuel_extensive`, `TreeShakeSafety.featureReach_extensive`,
  `TreeShakeSafety.featureReach_is_fixedpoint`, `TreeShakeSafety.edgeGate_mono`, `TreeShakeSafety.concreteReach_mono`,
  `TreeShakeSafety.pruneAsm_empty`, `TreeShakeSafety.init_noReactorInv`, `TreeShakeSafety.init_noNodeInv`,
  `TreeShakeSafety.init_featureRtInv`, `TreeShakeSafety.obsEq_refl`: Reason. Lattice facts, one step of the model's
  search, search fuel, monotone edges, an empty assembly list, initial states and reflexivity of observation equality.
  Most are used by later theorems, which a script confirms; the lattice facts that aren't used still say nothing about
  shipped code. The shipped search in `xa-acr-feature-reach` also only adds features and rescans until nothing
  changes, and t_w13b catches a version that doesn't rescan.
- `TreeShakeSafety.valid_feature_trichotomy`, `TreeShakeSafety.initialFeature_valid`,
  `TreeShakeSafety.featureTarget_full_unchanged`, `TreeShakeSafety.featureTarget_actor_only`,
  `TreeShakeSafety.featureTarget_reactor_only`, `TreeShakeSafety.featureTarget_preserves_base`,
  `TreeShakeSafety.reachStep_terminates_in_2_rescans`, `TreeShakeSafety.featureReach_valid`,
  `TreeShakeSafety.featureReach_least_fixedpoint`, `TreeShakeSafety.concreteReach_featureReach_optimal`: Open. The
  model has three valid states, but shipped code tracks node, reactor, stash, links, spawn-link and monitors, so the
  trichotomy and the validity claims aren't true as written. Exact target chains aren't either, since a pruned chain
  also carries the stash, link and monitor arms, and five features can't be promised to settle in two rescans.
  Least-fixedpoint and optimality claims have no differential test: t_w13b checks the symbols and behaviour of chosen
  programs, not that no smaller feature set would have done.
- `TreeShakeSafety.featureTarget_no_reactor_mem`, `TreeShakeSafety.featureTarget_no_node_mem`,
  `TreeShakeSafety.featureReach_closed_reactor`: Covered. t_w13b compiles actor-only, TCP, distributed, dirty-I/O and
  no-peer programs, checks the text symbols each must and mustn't hold, and runs every one. Faults: either disabled
  arm omitted, and an empty reactor manifest.
- `TreeShakeSafety.stockNodeRef_initial_top`, `TreeShakeSafety.featureReach_closed_node`,
  `TreeShakeSafety.descriptor_featureReach_always_top`, `TreeShakeSafety.stockNodeRef_featureReach_top`,
  `TreeShakeSafety.featureReach_no_triggers_stays_bot`, `TreeShakeSafety.concreteReach_roots_mem`: Open. Shipped code
  follows these rules, so they aren't reasons. A stock node reference starts from the full runtime and node code
  forces the reactor, but removing either rule survived t_w13b because the rescan reaches the same routines. No
  fixture separates them, no program here starts with nothing tracked, roots aren't compared with an independent
  reachability walk, and the descriptor claim also names an exact target chain no test reads.
- `TreeShakeSafety.pruneAsm_drops_unvisited_leaf`, `TreeShakeSafety.pruneAsm_unvisited_leaf_absent`: Covered. t_w13b
  forbids unused syscall stubs and runs the programs. Pruning nothing failed by symbols.
- `TreeShakeSafety.pruneAsm_keeps_nonleaf`, `TreeShakeSafety.pruneAsm_sigreturn_local_inherits_keep`,
  `TreeShakeSafety.noReactor_never_derefs_null_slots`, `TreeShakeSafety.step_preserves_noNodeInv`,
  `TreeShakeSafety.step_preserves_noReactorInv`, `TreeShakeSafety.step_preserves_featureRtInv`,
  `TreeShakeSafety.reachable_featureRtInv`, `TreeShakeSafety.noReactor_invariants_reachable`,
  `TreeShakeSafety.noReactor_slots_unallocated_reachable`, `TreeShakeSafety.noNode_invariants_reachable`,
  `TreeShakeSafety.bisim_step`, `TreeShakeSafety.bisim_run_from`, `TreeShakeSafety.bisim_trace`,
  `TreeShakeSafety.bisim_trace_obs_eq`, `TreeShakeSafety.bisim_actor_only_trace`,
  `TreeShakeSafety.bisim_reactor_only_trace`, `TreeShakeSafety.bisim_full_unconditional`: Open. A non-leaf label that
  inherits the previous keep decision survived t_w13b, and the sigreturn label is only observed when its stub stays.
  Whole programs passing doesn't establish step-by-step bisimulation, and it doesn't inspect reactor slots, remote
  monitors or peer counters inside a pruned runtime. A differential harness would need to run the same action traces
  against pruned and full runtimes and compare observations after each step.
- `TreeShakeSafety.noNode_remote_send_portable_parity`, `TreeShakeSafety.noNode_remote_monitor_portable_parity`:
  Covered in part. The outcome is checked, the state is not. The no-peer fixture in t_w13b builds a foreign pid
  without starting transport, monitors it, requires the no-connection down message, and requires the send to fail with
  the no-connection error. That is the pruned runtime. For the full one t75 checks the monitor, and t76 now checks the
  send, which nothing did before. Another reason, and a send without an error, are caught in both. The theorems also
  say that the state of the runtime stays as it was, but for the next reference number, and no test looks at it.
- `TreeShakeSafety.noNode_demonitor_portable_parity`, `TreeShakeSafety.noNode_reap_cleanup_dead`,
  `TreeShakeSafety.noReactor_forceExitCancel_dead`, `TreeShakeSafety.noReactor_chooseSleep_always_futex`,
  `TreeShakeSafety.noReactor_foldPeerDl_parity`, `TreeShakeSafety.noReactor_claimWake_never_2`,
  `TreeShakeSafety.noReactor_signalWorker_never_kicks_reactor`, `TreeShakeSafety.noReactor_reclaim_epfd_and_yield`,
  `TreeShakeSafety.noReactor_worker_polls_dead`, `TreeShakeSafety.featureReach_actInSeen_implies_actReachable`,
  `TreeShakeSafety.featureReach_sound_bisim_trace`, `TreeShakeSafety.concreteReach_sound_bisim_trace`: Open.
  Demonitor, reap cleanup, the worker's choice of sleep, wake claiming, peer deadlines, epfd reclaim and polling are
  internal steps that no test observes directly. The manifest-completeness and soundness claims built on them are open
  for the same reason; t_w13b would catch many broken programs, but it can't say the manifest is complete.
- `TreeShakeSafety.mut1_model_control_omit_node_implies_reactor_hangs_delivery`,
  `TreeShakeSafety.mut1_model_control_omit_node_implies_reactor_breaks_inv`,
  `TreeShakeSafety.mut2_model_control_omit_nonprefix_node_trigger_leaks_on_exit`: Open. The real faults survived.
  Dropping node code as a reason to force the reactor changes nothing in t_w13b because the manifest reaches reactor
  routines anyway, and dropping the non-prefix node names changes nothing because they're currently reached through
  prefixed routines. A unit test over synthetic graphs would be needed.
- `HttpPoolIsolationSafety.collisionIn_mono`, `HttpPoolIsolationSafety.collisionIn_implies_global`,
  `HttpPoolIsolationSafety.every_fixedHash_collides`, `HttpPoolIsolationSafety.global_noCollision_unsat`,
  `HttpPoolIsolationSafety.fixedHash_inhabited`, `HttpPoolIsolationSafety.fixed_append_inj`,
  `HttpPoolIsolationSafety.fixed_append_inj_right`, `HttpPoolIsolationSafety.hash_eq_or_local_collision`,
  `HttpPoolIsolationSafety.hash_append_inj`, `HttpPoolIsolationSafety.hash_pair_list_inj`,
  `HttpPoolIsolationSafety.natDecRev_inj`, `HttpPoolIsolationSafety.natDec_inj`,
  `HttpPoolIsolationSafety.lookupOpt_delOpt_same`, `HttpPoolIsolationSafety.lookupOpt_delOpt_other`,
  `HttpPoolIsolationSafety.lookupOpt_putOpt_same`, `HttpPoolIsolationSafety.lookupOpt_putOpt_other`,
  `HttpPoolIsolationSafety.delOpt_idem`, `HttpPoolIsolationSafety.delOpt_putOpt_same`,
  `HttpPoolIsolationSafety.delOpt_comm`, `HttpPoolIsolationSafety.lookupOpt_canonize`,
  `HttpPoolIsolationSafety.tlsScopeDigest_fixedLen`: Reason. Hash collisions in the abstract, fixed-length appends,
  decimal encodings and the model's option map, plus the fact that a SHA-256 digest is 32 bytes. Several are used by
  the key proofs; none is a rule a live test could decide.
- `HttpPoolIsolationSafety.tlsScopeDigest_inj`, `HttpPoolIsolationSafety.dialOriginKey_inj`: Open. Live tests show
  that concrete changes give different connections, which isn't injectivity for all inputs. These two are good
  candidates for a bound proof over `tls-scope-digest` and `dial-origin-key`, stated modulo an explicit
  local-collision case, because the functions are pure and the encoding is the whole question.
- `HttpPoolIsolationSafety.normalizeTls_lookup_sni`, `HttpPoolIsolationSafety.normalizeTls_lookup_alpn`,
  `HttpPoolIsolationSafety.normalizeTls_lookup_insec`, `HttpPoolIsolationSafety.normalizeTls_lookup_security_opt`,
  `HttpPoolIsolationSafety.tlsScopeDigest_ignores_sessionTicket`,
  `HttpPoolIsolationSafety.tlsScopeDigest_ignores_timeoutMs`, `HttpPoolIsolationSafety.tlsScopeDigest_alpn_isolated`,
  `HttpPoolIsolationSafety.tlsScopeDigest_sni_isolated`, `HttpPoolIsolationSafety.tlsScopeDigest_pin_isolated`,
  `HttpPoolIsolationSafety.tlsScopeDigest_caPem_isolated`,
  `HttpPoolIsolationSafety.tlsScopeDigest_clientCert_isolated`,
  `HttpPoolIsolationSafety.dial_diff_partition_disjoint`, `HttpPoolIsolationSafety.dial_diff_authority_disjoint`,
  `HttpPoolIsolationSafety.dial_diff_ip_disjoint`, `HttpPoolIsolationSafety.dial_diff_port_disjoint`,
  `HttpPoolIsolationSafety.dial_diff_scheme_disjoint`, `HttpPoolIsolationSafety.dial_diff_cap_disjoint`,
  `HttpPoolIsolationSafety.dial_tls_diff_pin_disjoint`, `HttpPoolIsolationSafety.dial_tls_diff_caPem_disjoint`,
  `HttpPoolIsolationSafety.dial_tls_diff_clientCert_disjoint`,
  `HttpPoolIsolationSafety.pinned_strips_pool_and_dial_ticket`,
  `HttpPoolIsolationSafety.pinned_ticket_eq_cached_origin_slot`,
  `HttpPoolIsolationSafety.pinned_sets_sni_to_authority_host`, `HttpPoolIsolationSafety.stripHostHeaders_no_host`,
  `HttpPoolIsolationSafety.pinnedH1Headers_unique_host`, `HttpPoolIsolationSafety.authoritySplit_empty`,
  `HttpPoolIsolationSafety.dialError_ok_scheme`, `HttpPoolIsolationSafety.dialError_ok_port`,
  `HttpPoolIsolationSafety.dialError_ok_ipv4`, `HttpPoolIsolationSafety.dialError_ok_authority`,
  `HttpPoolIsolationSafety.dialError_ok_partition`, `HttpPoolIsolationSafety.dialError_ok_limit`,
  `HttpPoolIsolationSafety.dialError_tls_security_invariants`,
  `HttpPoolIsolationSafety.dialError_tls_rejects_bad_pin_even_with_ca`,
  `HttpPoolIsolationSafety.httpsFetchDial_rejects_empty_sni`,
  `HttpPoolIsolationSafety.httpsFetchDial_rejects_bad_request_target`,
  `HttpPoolIsolationSafety.tlsConnectSafe_never_unwinds`, `HttpPoolIsolationSafety.tlsConnectSafe_fail_is_nil`,
  `HttpPoolIsolationSafety.init_leaseConservationInv`, `HttpPoolIsolationSafety.init_originsDrainedP`: Covered. t106
  calls the shipped key functions and changes scheme, address, port, authority, partition, cap, SNI, ALPN, pin, CA,
  identity, insecure mode and an arbitrary option one at a time, removing every copy of a part when it faults one.
  t_w13e uses server accept counters to show that partition, authority, address, response limit, SNI, ALPN, pin, CA,
  client identity and every other option name and value separate connections, while tickets and time limits don't. It
  also checks one Host header, the authority host as SNI on the wire, caller and pool tickets stripped, and a ticket
  that resumes only in its own partition. New boundary cases cover every partition byte, 2,048 and 2,049 bytes, ports
  on both sides of 65,535, 262 and 263 authority bytes, each IPv4 octet, and bad schemes, methods and paths. The model
  accepts the authority `[1:2]`; shipped code refuses it, as it should. Faults: each key part dropped from every place
  it appears, a missing server name, a constant ALPN, tickets and time limits kept in the scope, a ticket or Host
  header of the caller kept, the stored ticket not offered, the address as SNI or Host, each check of a dial removed
  or moved by one, a connect that raises, and a new origin with a slot in use.
- `HttpPoolIsolationSafety.httpsFetchDial_ok_invariants`,
  `HttpPoolIsolationSafety.h2_safe_splitNil_caches_own_ticket_zero_leak`: Open. The one-shot dial's port bound can't
  be separated from the connector, which also refuses port 65536, so that compound invariant stays open even though
  insecure mode beside a pin now fails a live test; the TLS layer repeats the pin and trust checks before opening a
  socket. A TLS split that returns nil while carrying a ticket also isn't reachable from the live tests.
- `HttpPoolIsolationSafety.effectiveBodyCap_bounds`, `HttpPoolIsolationSafety.effectiveBodyCap_zero_default`,
  `HttpPoolIsolationSafety.coordCheckoutH1_preserves_inv`, `HttpPoolIsolationSafety.coordCheckoutH1_closing_denied`,
  `HttpPoolIsolationSafety.cacheNonEmptyTicket_empty_noop`, `HttpPoolIsolationSafety.coordReleaseH1_no_lease_noop`,
  `HttpPoolIsolationSafety.coordCheckoutH2Connect_preserves_inv`,
  `HttpPoolIsolationSafety.coordCheckoutH2Connect_closing_denied`,
  `HttpPoolIsolationSafety.coordH2Done_no_lease_noop`, `HttpPoolIsolationSafety.coordH2RegisterOpen_preserves_inv`,
  `HttpPoolIsolationSafety.stepCoord_preserves_leaseConservation`,
  `HttpPoolIsolationSafety.coordReachable_leaseConservationInv`,
  `HttpPoolIsolationSafety.runCoord_preserves_leaseConservation`,
  `HttpPoolIsolationSafety.h2_max_body_keeps_conn_healthy`,
  `HttpPoolIsolationSafety.h2_safe_fail_zero_leak`, `HttpPoolIsolationSafety.h2_safe_fail_no_ticket_exact`,
  `HttpPoolIsolationSafety.h2_safe_preserves_leaseConservation`,
  `HttpPoolIsolationSafety.h1_safe_preserves_originsDrainedP`,
  `HttpPoolIsolationSafety.h2_safe_preserves_originsDrainedP`, `HttpPoolIsolationSafety.cross_site_psk_never_shared`:
  Covered. t106 calls the shipped coordinator handlers on seeded schedules and checks after every step that slots,
  connects and streams equal the leases, limits hold, nobody waits while there's room, and dead or draining
  connections take no new stream. New cases add checkouts after close for both protocols, a held slot that keeps a
  closing pool undrained, and its release. t_w13e observes exactly 16 MiB and one byte more for a zero cap and a cap
  above the limit, and it covers failed handshakes, bad CAs and identities, empty tickets, body caps that keep the
  connection healthy, and tickets that never cross partitions. Faults: a slot, connect or stream counted twice or not
  given back, a release or an end without a lease, checkouts after close, a failed connect that stays counted, a
  failed HTTPS connect that keeps its slot, an HTTP/2 connect that raises, an empty ticket that replaces the stored
  one over either protocol, a ticket that isn't kept, a cap above 16 MiB or of 65,536 bytes, a stored ticket that a
  failed connect deletes, a long body that ends its connection, and one that is asked for a second time. Ticket age
  had a second guard in the TLS client.
- `HttpPoolIsolationSafety.h1_safe_fail_zero_leak`, `HttpPoolIsolationSafety.h1_safe_preserves_leaseConservation`:
  Covered in part, by the same tests as the entry before. The probes compare the whole state, but they give the slot
  back without a connection and mark it as connected. Not checked: the whole state in the case that isn't marked, as
  after a failed connect. t106 has this case, and its check "a failed connect keeps the cached ticket and gives the slot
  back" fails when the ticket is deleted or the slot is kept. It looks at nothing else.
- `HttpPoolIsolationSafety.mut1_unguarded_tls_leaks_h1_lease`,
  `HttpPoolIsolationSafety.mut1_unguarded_tls_leaks_h2_lease`,
  `HttpPoolIsolationSafety.mut2_omit_nonempty_sni_accepts_empty`,
  `HttpPoolIsolationSafety.mut3_omit_del_ticket_leaks_cross_site`,
  `TreeShakePoolWitnesses.wit_bad_ca_fail_closed_recovery`: Reason. They say what a variant of the model without one
  guard would do, so no fault in shipped code can make them false. The halves about the guarded code are the theorems
  above. For HTTP/1.1 the variant isn't even right: a worker of its own opens the connection there, and a raise in it
  leaves no lease behind.
- `TreeShakeSafety.descriptor_initial_top`, `TreeShakePoolWitnesses.wit_open_world_descriptor_never_prunes`,
  `TreeShakeSafety.pruneAsm_keeps_visited_leaf`, `HttpPoolIsolationSafety.dial_disjoint_from_legacy`,
  `HttpPoolIsolationSafety.h1_safe_updates_only_own_origin`,
  `HttpPoolIsolationSafety.h2_safe_updates_only_own_origin`: Open. Dropping the open-world rule for links, monitors or
  the receive stash survived t_w13b, because its library object uses those features itself. Pruning a visited leaf
  only made a program that would not build, which is not a caught fault. Dropping the dial prefix alone also survived,
  since the hash payload already differs, and no fault showed that a cycle leaves another origin untouched.
- `TreeShakePoolWitnesses.wit_actor_only_specialization`, `TreeShakePoolWitnesses.wit_tcp_reactor_specialization`,
  `TreeShakePoolWitnesses.wit_node_full_specialization`, `TreeShakePoolWitnesses.wit_asm_leaf_pruning_actor_only`,
  `TreeShakePoolWitnesses.wit_ipv4_literal_validation`, `TreeShakePoolWitnesses.wit_authority_split_cases`,
  `TreeShakePoolWitnesses.wit_dial_error_matrix`, `TreeShakePoolWitnesses.wit_site_a_vs_site_b_psk_isolation`,
  `TreeShakePoolWitnesses.wit_cross_site_psk_nonvacuous_instantiation`,
  `TreeShakePoolWitnesses.wit_interleaved_coord_lease_conservation`: Covered. These witnesses are concrete cases of
  the rules above, and the probes run each of them on the shipped functions: the three program shapes, for a program
  that also uses links, monitors and the receive stash, pruned stubs, address and authority cases, the dial-error
  matrix, partition-isolated tickets, and one interleaved coordinator schedule.
- `TreeShakePoolWitnesses.wit_strip_host_headers`: Covered in part. The three Host headers of the caller are gone, and
  the new Host `cdn.example:8443` is there once. Not checked: its place. The theorem has it in front. On the clean
  code it stands in front of `X-Trace` in this case too, but the probe compares only the number and the value.
- `TreeShakePoolWitnesses.wit_two_rescan_convergence`, `TreeShakePoolWitnesses.wit_actor_only_runtime_trace_bisim`,
  `TreeShakePoolWitnesses.wit_reactor_only_runtime_trace_bisim`,
  `TreeShakePoolWitnesses.wit_h2_failure_storm_zero_leak`: Open. Two rescans and runtime trace bisimulation are open
  for the reasons already given. The failure-storm witness includes the unreachable split-nil ticket.
- `TreeShakePoolWitnesses.wit_site_a_vs_site_b_no_local_collision`: Reason. The hash in it is the model's own. That
  two of its digests differ is arithmetic about the model and says nothing about SHA-256 in the shipped code.

## `db/AlienDbSafety.lean`

The database model is not ready to delete. Covered rows rest on faults in the exact decision, including both
shard-overlap orders and a lower branch LSN. Many distributed and storage rows stay open, because a passing large
suite isn't evidence for a particular rule and several plausible faults survived.

Count: 356 public theorems; 22 covered, 27 with a reason instead, and 307 open. All 22 covered rows rest on their own
caught fault, with one evidence line for each part or shipped copy that was faulted.

- `wal_fsm_rejects_nested_begin`, `ssi_pred_range_phantom_detected`, `ssi_pred_table_phantom_detected`,
  `pitr_restore_exact_target`, `pitr_restore_ts_excludes_post_disaster`: Covered.
  Test `tests/db/commit_decisions_test.aln`. The evidence names a fault that breaks each theorem itself, and only that
  test ran with only that fault.

- `si_fcw_overlap_rejected`, `si_schema_mismatch_rejected`: Covered. Test `tests/db/run_db_tests.aln`. The evidence
  names a fault that breaks each theorem itself, and only that test ran with only that fault.

- `graph_inverse_symmetric_same_shard`: Covered. Test `tests/db/graph_test.aln`. The evidence names a fault that
  breaks each theorem itself, and only that test ran with only that fault.

- `cidx_enc_int_strict_mono`, `cidx_escape_no_nul`, `cidx_escape_injective`, `cidx_float_finite_lt_nan`,
  `aql_inner_excludes_null_key`: Covered. Test `tests/db/aql_engine_w10_test.aln`. The evidence names a fault that
  breaks each theorem itself, and only that test ran with only that fault.

- `branch_commit_strictly_monotone_lsn`, `branch_as_of_exact`, `branch_merge_convergent_idempotent`,
  `branch_merge_conflict_zero_partial_mutation`: Covered. Test `tests/db/w11_opt_stream_branch_test.aln`. The evidence
  names a fault that breaks each theorem itself, and only that test ran with only that fault.

- `w13_wasm_wal_nonconsecutive_lsn_rejected`, `w13_wasm_wal_hdr_crc_corrupt_fails_closed`,
  `w13_wasm_wal_mid_stream_payload_crc_fails_closed`, `w13_wasm_wal_base_corrupt_fails_closed`: Covered. Test
  `tests/db/storage/w13_wasm_wal_test.aln`. The evidence names a fault that breaks each theorem itself, and only that
  test ran with only that fault.

- `w14_dist_htap_disjoint_ranges_no_pk_collision`: Covered. Test `tests/db/w14_dist_htap_backup_enc_test.aln`. The
  evidence names a fault that breaks each theorem itself, and only that test ran with only that fault.

- `replayFrames_append`, `replay_opFrames_accum`, `replay_encodeTxn_idle`, `replay_encodeTxns_idle`,
  `delta_apply_preserves_outside`, `diffKeys_mem_fst`, `delta_apply_covers_all_keys`, `ssi_potential_strict_mono`,
  `shard_partition_perm`, `dist_ssi_local_rw_lifts`, `aql_agg_merge_assoc`, `gc_transfer_conserves_balance`,
  `gc_transfer_batch_conserves_balance`, `pager_secidx_update_coherent`, `alnr_stage_group_linearizable`,
  `alnr_pipe_reply_preserves_budget`, `build_ord_pk_inorder_exact`, `gin_extract_monotone_contains`,
  `gin_zero_false_negatives`, `gin_fast_path_sound`, `gin_zero_false_positives`,
  `import_allowlist_transitive_closure`, `import_disallowed_heavy_unreachable`, `w13_aql_part_merge_comm`,
  `w13_aql_part_merge_empty_left`, `w13_aql_topk_two_way_merge_exact`: Reason. The extractor checked by script that
  another theorem uses each one.

- `ssi_dangerous_structure_aborts_pivot`: Reason. It follows from its own premise: a valid history is defined as one
  without a dangerous structure. The two rows about reads by range and by table check the shipped pivot rule.

- `graph_refill_fence_prevents_stale_cache`, `cidx_float_neg_zero_eq_pos_zero`, `cidx_prefix_bounds_include_matching`,
  `w13_htap_stale_lsn_fenced_unchanged`, `empty_wellKeyed`, `put_wellKeyed`, `del_wellKeyed`, `index_coherent_empty`,
  `index_coherent_del`, `index_coherent_put`, `index_coherent_apply_ops`, `wal_uncommitted_tail_preserves_committed`,
  `wal_torn_tail_preserves_committed`, `wal_recovery_atomic`, `wal_nonvacuity_torn_tail`, `filter_fusion_sound`,
  `filter_commute_sound`, `index_seek_sound`, `graphDelEdge_not_mem`, `graphDelEdge_len_absent`,
  `graph_count_exact_add_new`, `graph_count_exact_del`, `graph_count_exact_overwrite`,
  `graph_follower_invalidation_fresh`, `graph_flush_all_clears_cache`, `graph_post_flush_refill_fence_safe`,
  `wal_strict_fails_on_corrupt`, `mvcc_snapshot_immutable`: Open. These rows don't have a caught fault for every part
  and shipped copy. The in-memory WAL test cuts a transaction at every byte, but the file copy still lacks the same
  evidence, so WAL atomicity stays open. Optimizer `AqlGe` and `AqlLt` bound inversions, GIN verification, fast-WAL
  token and LSN checks, vacuum with a nonempty WAL and a shard key at the high end survived. Bound protocol, frame,
  page, PITR and SSI proofs don't prove their surrounding executors or protocols, and rows aren't counted without a
  recorded exact fault-gate line.

- `mvcc_read_monotonic`, `si_missing_lease_rejected`, `si_fcw_disjoint_preserves_both`,
  `graph_inverse_symmetric_self`, `graph_refill_fence_accepts_fresh`, `twopc_all_yes_required_for_commit`,
  `twopc_any_no_forces_abort`, `applyPartCmd_prepared_commit`, `applyPartCmd_prepared_abort`,
  `recoverCohort_commit_all_prepared`, `recoverCohort_no_decision_aborts`, `applyPartCmd_idempotent`,
  `applyDirToAll_idempotent`, `twopc_conservation_all_outcomes`, `twopc_recovery_conservation`,
  `recoverCohort_complete_noop`, `recoverCohort_preserves_length`, `mmap_handle_encode_decode_roundtrip`,
  `mmap_alloc_close_reuse_rejects_stale_handle`, `mmap_valid_read_within_st_size`,
  `mmap_finish_munmap_blocked_by_active_reader`, `mmap_begin_close_blocks_acquire_reader`,
  `mmap_release_restores_munmap_eligibility`, `delta_empty_identity`, `delta_apply_single`, `delta_apply_single_key`,
  `diffKeys_fst_eq`, `delta_plus_wal_replay_eq`: Open. No caught fault covers every part and shipped copy of these
  rules, so passing suites aren't counted as cover.

- `lz4_rejects_overcap`, `lz4_rejects_bad_crc`, `lz4_rejects_bad_xxh`, `lz4_accepts_valid`, `ssi_no_self_concurrent`,
  `ssi_rw_requires_concurrent`, `ssi_committed_rw_graph_no_3cycle`, `ssi_serializability_acyclic`,
  `ssi_gc_safe_no_concurrent_active`, `ssi_gc_preserves_sticky_out_conflict`, `bstar_shift_right_conserves_len`,
  `bstar_shift_right_conserves_mem`, `pitr_prefix_monotone`, `pitr_archive_contiguous_no_gap`,
  `pitr_corrupt_manifest_rejected`, `ssi_concurrent_symm`, `ssi_committed_before_snap_not_concurrent`,
  `ssi_write_skew_2txn_impossible`, `ssi_doctor_oncall_invariant_preserved`, `ssi_read_only_anomaly_prevented`,
  `ssi_fcw_ww_conflict_rejected`, `ssi_disjoint_single_key_zero_false_abort`, `ssi_one_way_rw_no_false_abort`,
  `bstar_shift_right_sorted`, `bstar_shift_left_sorted`, `bstar_shift_right_lookup_exact`,
  `pitr_restore_excludes_post_disaster`, `split_partition_disjoint`: Open. No caught fault covers every part and
  shipped copy of these rules, so passing suites aren't counted as cover.

- `split_dual_write_preserves_key`, `split_cutover_read_equivalence`, `split_epoch_strictly_monotone`,
  `split_stale_epoch_rejected`, `notify_no_premature_delivery`, `notify_rollback_silent`,
  `notify_commit_delivers_all`, `notify_unlisten_stops_delivery`, `notify_channel_isolation`, `dist_topk_eq_global`,
  `dist_topk_empty_shard_identity`, `dist_topk_reshard_invariant`, `dist_topk_sorted`, `dist_topk_length_and_sound`,
  `coloc_join_eq_global`, `coloc_left_join_eq_global`, `broadcast_inner_join_eq_global`,
  `broadcast_left_join_eq_global`, `left_join_null_padding_exact`, `dist_ssi_path_respects_order`,
  `dist_ssi_cross_shard_pivot_aborted`, `dist_ssi_cross_shard_write_skew_impossible`,
  `dist_ssi_disjoint_zero_false_abort`, `dist_ssi_local_check_insufficient`, `merge_conserves_all_keys`,
  `merge_cutover_read_equivalence`, `merge_epoch_monotone_stale_rejected`, `split_then_merge_roundtrip`: Open. No
  caught fault covers every part and shipped copy of these rules, so passing suites aren't counted as cover.

- `auto_rebalance_respects_bounds`, `cidx_tag_strict_order`, `cidx_enc_int_payload_fits_15hex`,
  `cidx_enc_int_injective`, `cidx_escape_lex_mono`, `cidx_escape_terminated_lex_mono`, `cidx_float_strict_order`,
  `cidx_prefix_bounds_exclude_nonmatching`, `aql_left_preserves_null_key`, `aql_hash_inner_eq_nl`,
  `aql_hash_left_eq_nl`, `aql_merge_inner_eq_nl`, `aql_filter_conj`, `aql_filter_map_commute`,
  `aql_col_sum_ge_eq_foldl`, `aql_agg_merge_comm`, `aql_agg_merge_homomorphism`,
  `aql_matview_stale_and_refresh_idempotent`, `adbw_header_fail_closed`, `gc_batch_apply_eq_sequential`,
  `gc_empty_batch_identity`, `gc_append_homomorphism`, `gc_transfer_wal_crash_conserves_balance`,
  `slotted_page_insert_wf`, `slotted_page_delete_and_compact_wf`, `pager_secidx_update_removes_old_key`,
  `pager_secidx_batch_put_update_del_coherent`, `alnr_commit_group_publish_linearizable`: Open. No caught fault covers
  every part and shipped copy of these rules, so passing suites aren't counted as cover.

- `alnr_commit_strict_durable_prefix`, `alnr_commit_io_err_fences_no_publish`,
  `alnr_commit_encode_err_no_publish_no_fence`, `alnr_fenced_rejects_all_subsequent_writes`,
  `alnr_pipeline_never_overflows_frame_limit`, `wal_writer_close_once_invalidates_all_copies`,
  `wal_writer_stale_token_rejected_on_reuse`, `wal_sync_always_zero_buffered_and_synced`,
  `wal_sync_buffered_flush_drains_all`, `wal_writer_offset_monotone`, `build_ord_pk_bst_and_log_height`,
  `bulk_put_rows_rejects_dup_and_preserves_meta`, `gc_batch_durability_all_or_nothing`,
  `gc_torn_tail_recovers_valid_prefix`, `apg1_empty_wf`, `apg1_w4_bounds_and_roundtrip`,
  `apg1_redist_right_preserves_wf_and_count`, `apg1_redist_left_preserves_wf_and_count`,
  `dan_resolve_unreachable_never_aborts`, `dan_resolve_committed_primary_never_aborts`,
  `dan_resolve_abort_requires_primary_confirmation`, `dan_quorum_strict_majority_intersection`,
  `dan_isolated_primary_never_acks_ok`, `dan_move_conserves_row_count`, `dan_move_conserves_balance_sum`,
  `dan_hybrid_empty_fts_preserves_vec_hits`, `opt_access_residual_filter_exact`, `opt_pk_aligned_seek_exact`: Open. No
  caught fault covers every part and shipped copy of these rules, so passing suites aren't counted as cover.

- `opt_hash_join_swap_preserves_rows`, `opt_source_order_restores_projection`, `opt_sort_merge_join_eq_nl_join`,
  `opt_histogram_bucket_count_conservation`, `branch_merge_disjoint_commutes`, `stream_count_delta_conservation`,
  `stream_sum_delta_conservation`, `stream_unsubscribe_lsn_barrier`, `wf_frame_offset_non_overlap`,
  `wf_disk_off_exact`, `wf_sync_durable_before_visible`, `wf_put_io_error_fences_and_no_publish`,
  `wf_retire_one_shot_prevents_double_close`, `wf_stale_token_rejected_after_reuse`, `wf_checkpoint_crash_equiv`,
  `gin_contains_exact_iff`, `gin_put_preserves_old_snapshot_and_coherence`,
  `gin_del_preserves_old_snapshot_and_removes_pk`, `cover_integral_float_canonical`,
  `cover_tuple_injective_up_to_numeric_canon`, `pipe_durable_read_never_exceeds_synced`,
  `pipe_held_released_only_after_synced`, `pipe_sync_error_fail_stop`, `commit_la_fenced_by_abort_tombstone`,
  `commit_la_commit_blocks_late_abort`, `paged_move_dirty_delta_exact`,
  `paged_move_mig_commit_conserves_rows_and_sum`, `rejoin_install_phase01_cannot_win_promotion`: Open. No caught fault
  covers every part and shipped copy of these rules, so passing suites aren't counted as cover.

- `tls_read_msg_none_closes_exactly_once`, `ai_mem_graph_namespace_meta_isolation`,
  `ai_mem_future_timestamp_clamped_zero`, `ai_mem_recency_decay_monotone`, `ai_mem_better_strict_total_order`,
  `ai_mem_fork_episode_isolated`, `ai_mem_commit_episode_conflict_no_partial_mutation`,
  `dw_partition_cover_and_disjoint`, `dw_validate_next_enforces_strict_lsn_tx_mono`,
  `dw_incremental_dirty_rebuild_exact_parity`, `import_acr_net_isolated_from_embedded`,
  `wasm_stage_overflow_poisons_and_aborts_commit`, `wasm_commit_dup_pk_atomic_abort`,
  `wasm_rollback_leaves_snap_identical`, `wasm_stage_row_rejects_null_misaligned_oob`,
  `wasm_stage_row_non_overlapping_24b`, `w13_wb_read_your_writes`, `w13_wb_put_other_key_preserved`,
  `w13_wb_flush_get_equiv`, `w13_wb_flush_clears_buffer`, `w13_wb_flush_idempotent`, `w13_wb_scan_range_flush_equiv`,
  `w13_nowal_fdatasync_err_short_circuits_wal`, `w13_nowal_fdatasync_err_preserves_pre_session_ckpt`,
  `w13_pager_mmap_get_err_fenced`, `w13_pager_wb_pool_budget`, `opt_bounds_sound_for_pred`,
  `branch_fork_commit_isolates_parent`: Open. No caught fault covers every part and shipped copy of these rules, so
  passing suites aren't counted as cover.

- `wf_torn_tail_recovers_exact_committed_prefix`, `wf_mid_log_corruption_fails_closed`,
  `w13_wasm_wal_torn_tail_recovers_exact_prefix`, `w13_wasm_wal_max_lsn_boundary_rejected`,
  `w13_wasm_wal_checkpoint_tail_equiv`, `w13_wasm_acc_insert_integer_row_preserves_parity`,
  `w13_wasm_acc_update_balance_row_preserves_parity`, `w13_wasm_acc_update_balance_same_code_reuses_indexes`,
  `w13_direct_items_pipelined_demote_blocks_put`, `w13_direct_items_pipelined_role_attach_never_skips_repl`,
  `w13_direct_items_demoted_never_commits_any_tail`, `w13_member_stale_epoch_fenced`,
  `w13_member_epoch_strictly_monotone`, `w13_member_repeat_idempotent`, `w13_member_quorum_majority_intersection`,
  `w13_snap_chunk_install_idempotent`, `w13_snap_install_phase01_seq_zero`, `w13_snap_half_installed_non_promotable`,
  `w13_aql_scan_neg_lo_clamp_equiv`, `w13_aql_scan_filter_union_equiv`, `w13_aql_part_merge_assoc`,
  `w13_aql_part_merge_homomorphism`, `w13_aql_topk_cardinality`, `w13_aql_rrf_rank_strict_antitone`,
  `w13_aql_rrf_tie_break_strict_total_order`, `w13_htap_collapse_last_write_wins`,
  `w13_htap_collapse_put_then_del_cancels`, `w13_htap_collapse_disjoint_fput_fdel`: Open. No caught fault covers every
  part and shipped copy of these rules, so passing suites aren't counted as cover.

- `w13_htap_stale_txid_fenced_unchanged`, `w13_htap_compact_preserves_sum_and_count`,
  `w14_vac_pre_rename_err_preserves_db_and_removes_vac`, `w14_vac_requires_empty_wal_before_rename`,
  `w14_vac_live_keys_conserved_no_resurrection`, `w14_vac_compact_zero_dead_pages`,
  `w14_vac_dead_pct_bounds_and_zero_after_compact`, `w14_vac_leaf_partition_covers_exact_m`,
  `w14_stage_blocks_eio_fails_closed`, `w14_stage_recs_flush_marker_resets_acc`,
  `w14_stage_replay_eio_sets_err_and_fences`, `w14_mins_replay_bounds_guard_rejects_malformed`,
  `w14_wasm_strip_preserves_magic_version`, `w14_wasm_strip_rejects_bad_header`,
  `w14_wasm_strip_preserves_all_non_debug_sections_verbatim`, `w14_wasm_strip_drops_only_debug_custom_sections`,
  `w14_wasm_strip_never_grows_size`, `w14_load_ordered_lanes_requires_empty_snap`,
  `w14_load_ordered_lanes_requires_strictly_ascending_pks`, `w14_load_ordered_lanes_matches_general_put`,
  `w14_fill_colseg_pks_length_exact`, `w14_fill_colseg_pks_preserves_sorted_order`,
  `w14_bjoin_inner_distributed_eq_oracle`, `w14_bjoin_left_distributed_eq_oracle`, `w14_bjoin_null_key_never_matches`,
  `w14_cjoin_copart_rows_eq_oracle`, `w14_cjoin_copart_agg_homomorphism`, `w14_sidx_scatter_gather_eq_exact`: Open. No
  caught fault covers every part and shipped copy of these rules, so passing suites aren't counted as cover.

- `w14_sidx_eq_is_singleton_range`, `w14_2pc_coalesce_commits_only_sets_deadline`,
  `w14_2pc_coalesce_holds_replies_until_nsynced`, `w14_2pc_coalesce_sync_err_fails_all_held`,
  `w14_stream_wm_monotone`, `w14_stream_wm_strict_advance_on_fresh`, `w14_stream_fresh_dedup_exact`,
  `w14_stream_cdc_non_primary_rejected`, `w14_stream_cdc_quorum_required_for_replicated`,
  `w14_stream_cdc_only_serves_committed_le_hw`, `w14_stream_cdc_gap_older_than_retained_fails_closed`,
  `w14_stream_cdc_gap_ahead_of_hw_fails_closed`, `w14_stream_missing_group_triggers_rediscover`,
  `w14_stream_rediscovery_resumes_from_preserved_wm`, `w14_dist_htap_disjoint_batches_commute`,
  `w14_dist_htap_stale_or_oob_rejected_unchanged`, `w14_dist_htap_union_rebuild_sum_count_parity`,
  `w14_adbe_suite_dispatch_only_1_or_2`, `w14_adbe_hkdf_info_header_domain_separation`,
  `w14_adbe_all_zero_key_or_salt_rejected`, `w14_adbe_open_length_preguard_prevents_wrap`,
  `w14_adbe_chunk_nonce_unique`, `w14_adbe_anti_rollback_fencing`, `w13_htap_zone_prune_suppress_exact`,
  `w13_htap_suppress_removes_all_sup_pks`, `w13_htap_upsert_no_double_count`, `w13_htap_delete_reinsert_exact`: Open.
  No caught fault covers every part and shipped copy of these rules, so passing suites aren't counted as cover.

## `dw/DwOptProofs.lean`

The warehouse file has 150 public theorems, not 87, and it is not ready to delete. A bound proof covers integer zone
pruning within its header limits. Exact test faults support the other covered rows. Parallel aggregation, snapshot
publication, the Raft catalog, Parquet pruning, HTAP compaction, top-k, physical column pruning, GPU kernels, spill
and unused filters remain open where the list says so.

Count: 150 public theorems; 35 covered, 18 with a reason instead, and 97 open. All 35 covered rows rest on their own
caught fault, with one evidence line for each part or shipped copy that was faulted.

- `filter_and_split_merge`, `filter_push_inner`, `filter_push_inner_right`, `bitset_probe_range_exact`,
  `asof_forward_causality`, `asof_tie_seq_det`, `asof_within_tol_exact`, `lakehouse_gc_protects_live_and_meta`,
  `hll_register_max_monoid`, `iceberg_truncate_euclid_exact`, `iceberg_bucket_in_range`,
  `iceberg_delete_seq_causality`, `set_union_comm_mem`, `window_rank_ge_dense_rank`, `join_2k_secondary_filter_sound`,
  `sql_render_quote_injective`: Covered. Test `tests/dw/dw_model_rules_test.aln`, and for the second part of
  `window_rank_ge_dense_rank` also `tests/dw/dw_r60_regress_test.aln`. The evidence names a fault that breaks each
  theorem itself, and only that test ran with only that fault.

- `align256_ge`, `packed_slab_contained`: Covered. Test `tests/dw/dw_gpu_dlpack_slab_test.aln`. The evidence names a
  fault that breaks each theorem itself, and only that test ran with only that fault.

- `nimble_rle_length_conservation`: Covered. Test `tests/dw/dw_nimble_codec_test.aln`. The evidence names a fault that
  breaks each theorem itself, and only that test ran with only that fault.

- `zm_skip_lt_notnull`, `zm_skip_le_notnull`, `zm_skip_eq_notnull`, `zm_skip_ge_notnull`, `zm_skip_gt_notnull`,
  `zm_skip_ne_notnull`, `zm_skip_between_notnull`, `zm_skip_lt_nullable`, `zm_skip_le_nullable`,
  `zm_skip_eq_nullable`, `zm_skip_ge_nullable`, `zm_skip_gt_nullable`, `zm_skip_ne_nullable`,
  `zm_skip_between_nullable`, `zm_skip_is_null`, `zm_skip_is_not_null`: Covered. Bound proof
  `bench/verify/dw/DwZonePruneProofs.lean`, claim `int_zone_prune_sound`. Its fault gate killed 40 of 40 faults,
  including the exact comparison and null-count edges named in the evidence. The proof covers integer zone decisions
  for covered rows and same-kind literals; it doesn't prove zone builders or the scan around them. Each row also has a
  probe on the shipped decision, and `tests/dw/dw_zone_prune_boundary_test.aln` fails for its fault.

- `agg_monoid_int_sum`, `agg_monoid_count`, `agg_monoid_avg_pair`, `agg_monoid_min`, `agg_monoid_max`,
  `bounds_sub_no_overflow`, `pages_non_overlap`, `rangeSum_split`, `range_pair_comm_sound`,
  `bitset_word_bit_bijective`, `direct_head_slot_injective`, `sumCaseInt_fold_shift`, `sumFilteredInt_fold_shift`,
  `iceberg_multi_file_row_count`, `streaming_rg_fold_equiv`, `multiway_semijoin_bitset_pushdown_sound`: Reason. The
  script checked rangeSum_split, sumCaseInt_fold_shift, sumFilteredInt_fold_shift and
  multiway_semijoin_bitset_pushdown_sound as proof steps. The other twelve are arithmetic or list statements and do
  not name a shipped decision.

- `pgwire_be32_roundtrip`: Reason. No warehouse PostgreSQL wire server exists. `server_wire.aln` says the server
  offers ALNR and HTTP, with no SQL or PGWire route.

- `iceberg_file_prune_sound`: Reason. The conditional statement assumes every row in a dropped file fails the
  predicate, which is what shipped pruning has to show. Tests of that premise check exact kept files, missing fields
  and transformed values in tests/dw/dw_model_rules_test.aln, but they do not falsify a theorem that assumes it.

- `filter_unsat_empty`, `left_null_reject_to_inner`, `bloom_left_anti_forbidden`, `bloom_insert_mono`,
  `packed_slab_pairwise_nonoverlap`, `stripe_simplify_conjunct_sound`, `filter_push_semi_anti`,
  `left_right_push_counterexample`, `project_prune_equiv`, `filter_push_project`, `agg_morsel_partition_equiv`,
  `bloom_inner_semi_sound`, `chunk_rows_partition`, `mvcc_snap_immutable_cond`, `mvcc_version_mono_cond`,
  `raft_catalog_cas_linearizable`, `raft_content_addressed_no_overwrite`, `van_herk_block_decomp_exact`,
  `bitset_semi_join_sound`, `asof_backward_avail_causality`, `mvcc_vacuum_consistent_cond`, `mvcc_lease_gc_safe_cond`,
  `mvcc_vacuum_reclaims_unreferenced`, `lakehouse_gc_prefix_disjoint`, `grace_hash_partition_exact`,
  `spill_hash_agg_partition_unique`, `kway_merge_preserves_sorted`, `gpu_radix_stripe_in_bounds`: Open. These rows
  don't have a caught fault for every part and shipped copy. Lease-aware vacuum with replaced stripes, reclamation,
  parallel aggregation, snapshot publication, the Raft catalog, Parquet, HTAP compaction, top-k, GPU work and physical
  pruning need decision-specific faults. Bound zone pruning doesn't prove zone builders, float comparison itself or
  the surrounding scan.

- `agg_cse_same_col_sound`, `star_direct_array_index_in_bounds`, `hash_pair_pack_injective`, `hash_pair_unpack_exact`,
  `parquet_rg_minmax_prune_sound`, `parquet_decomp_cap_guard_safe`, `parquet_col_proj_invariance`,
  `set_intersect_comm_mem`, `set_except_disjoint`, `set_union_all_length`, `window_row_number_strict_mono`,
  `cte_with_subst_equiv`, `pred_or_3vl_union_sound`, `pred_in_list_sound`, `parquet_footer_count_exact`,
  `gpu_hll_check_before_atomic_equiv`, `gpu_hillis_steele_prefix_exact`, `gpu_topk_threshold_complete`,
  `mgpu_oov_wave_sum_exact`, `bitset_anti_join_complement`, `build_range_pushdown_prune_sound`,
  `inner_join_flip_equiv`, `case_sum_filter_equiv`, `disjoint_stripe_keys_no_cross_merge`, `topn_desc_cutoff_sound`,
  `left_join_unique_key_count_exact`, `pack3_unpack_exact`, `pred_and_3vl_comm`: Open. No caught fault covers every
  part and shipped copy of these rules, so passing suites aren't counted as cover.

- `interior_rg_filter_elision_sound`, `thrift_zigzag_roundtrip`, `case_3vl_else_on_non_true`,
  `gpu_bitunpack_roundtrip`, `gpu_gather_bounds_safe`, `gpu_semi_anti_count_bounded`, `gpu_star3_join_probe_comm`,
  `gpu_case_ratio_num_le_den`, `ddp_allreduce_grad_split`, `htap_delta_compact_preserves_rows`,
  `probe_range_semi_prune_sound`, `probe_range_anti_bypass_sound`, `bitset_span_overflow_guard_sound`,
  `multiway_semijoin_fold_pushdown_sound`, `multiway_semijoin_bitset_intersect_exact`, `snappy_swar8_nonoverlap_safe`,
  `snappy_overlap_step_causal`, `parquet_fast_plain_bounds_no_overflow`, `hll_zero_count_bounded`,
  `hll_register_update_monotone_zeros`, `hll_linear_counting_ratio_mono`, `htap_multi_stripe_ingest_row_conservation`,
  `htap_compact_idempotent_rows`, `iceberg_schema_match_equiv`, `iceberg_multi_file_union_rows_conserved`,
  `htap_all_chunks_schema_compat_sound`, `topn_non_nan_total_order_trichotomy`, `topn_non_nan_cutoff_pruning_sound`:
  Open. No caught fault covers every part and shipped copy of these rules, so passing suites aren't counted as cover.

- `htap_delta_lsn_strict_mono`, `htap_batch_lsn_fence_strict_mono`, `align256_mod`, `packed_slab_aligned`,
  `slab_stride_aligned`, `nimble_zigzag_decode_encode`, `nimble_zigzag_encode_decode`, `nimble_delta_roundtrip`,
  `double_buffer_fits`, `csr_offsets_monotone`, `csr_neighbor_bounds`, `nimble_bitpack_width_mask_roundtrip`,
  `lite_hll_reg_rho_and_lc_safe`: Open. No caught fault covers every part and shipped copy of these rules, so passing
  suites aren't counted as cover.

## `mvc/AlienMvcSafety.lean`

The MVC model is not ready to delete. Exact faults now support the covered rows below, while a subscriber that stays
alive after revocation, the second job-fence copy, bearer trace and cookie use, masked-token shape, overflow state and
snapshot retries remain open. `path_shadows_insertions` is a reason rather than cover, because shipped code has
separate namespace accessors and no combined fallback resolver.

Count: 143 public theorems; 35 covered, one covered in part, 41 with a reason instead, and 66 open. Each covered row
rests on a caught fault, with one evidence line for each part or shipped copy that was faulted.

- `reachable_cap`, `open_at_raw_depth_limit`, `reachable_depth_cap`, `embed_internal_duplicates`, `embed_depth_sum`,
  `embed_doc_root_refused`, `embed_nested_form`, `embed_nested_anchor_or_button`, `embed_rcdata`,
  `embed_duplicate_id`, `json_duplicate`, `halt_short_circuits`, `halt_discards_suffix`,
  `override_only_session_post_form`, `override_never_safe`, `safe_request_not_overridden`,
  `coalesced_header_ambiguous`, `distinct_spellings_400`, `prefixed_and_plain_400`, `attenuate_never_widens`,
  `read_only_never_grants_touch_storage`, `touch_mask_bounded_by_host_policy`, `cross_platform_id_rejects_2_52`:
  Covered. Test `tests/mvc/mvc_state_rules_test.aln`. The two theorems about a halt have a probe for each place that
  runs actions, one that runs the next hook and one that runs the action, and there the tests are also
  `tests/mvc/mvc_core_test.aln`, `tests/mvc/mvc_w8_live_acr_test.aln` and `tests/mvc/mvc_w8_admin_acr_test.aln`. The
  evidence names a fault that breaks each theorem itself, and only that test ran with only that fault.
- `cs_chain_keeps_invalid`: Covered in part. An invalid changeset stays invalid after each of the checks and after an
  added error, in `tests/mvc/mvc_state_rules_test.aln`. Not checked: a change of the data, which the model has as a
  third kind of edit and the shipped module doesn't.

- `query_method_inert`, `bearer_parse_post_auth`: Covered. Test `tests/mvc/mvc_core_test.aln`. The evidence names a
  fault that breaks each theorem itself, and only that test ran with only that fault.

- `duplicate_control_400`: Covered. Test `tests/mvc/mvc_core_test.aln`, `tests/mvc/mvc_state_rules_test.aln`. The
  evidence names a fault that breaks each theorem itself, and only that test ran with only that fault.

- `migration_duplicate`, `migration_old_unseen`, `migration_drift`, `claim_increments_both`: Covered. Test
  `tests/mvc/mvc_p2a_test.aln`. The evidence names a fault that breaks each theorem itself, and only that test ran
  with only that fault.
- `claim_exhausted_dlq`: Open. The model marks the job and changes nothing else. The shipped code moves it to a table
  of its own, which has no lease and no attempt limit. That an exhausted job isn't claimed and arrives there is
  checked by `tests/mvc/mvc_p2a_test.aln`.

- `sweep_detects_missed_commit`, `duplicate_op_dropped`, `gap_sticky`, `attach_replays_exact_range`,
  `ahead_subscriber_skips_catchup`: Covered. The protocol has two copies. Test `tests/mvc/mvc_stream_test.aln`
  for the stream broker and `tests/mvc/mvc_universal_test.aln` for the sync broker. The evidence names a fault that
  breaks each theorem itself, and only that test ran with only that fault.

- `fresh_cap`, `seal_budget`, `emit_budget`, `write_cap`, `write_over_cap`, `close_budget`,
  `close_pops_even_overflowed`, `void_completion`, `open_cap`, `step_cap`, `seal_depth_le`, `start_depth`,
  `write_depth_cap`, `open_at_depth_limit`, `open_depth_cap`, `close_depth_le`, `step_depth_cap`, `embed_refusal`,
  `chain_append`, `prebody_no_action`, `cs_step_validity`, `cs_step_keeps_invalid`,
  `write_rejects_invalid_or_mismatched`, `fallback_safe`, `nonce_lex_order`, `reanchor_sync`, `receive_sync`,
  `sweep_sync`, `patch_only_contiguous_authorized`, `patch_delivery_fenced`, `attach_resync_if_outside_ring`,
  `attach_cases_exhaustive`, `resume_sync`, `stream_attach_sync`, `stream_revoke_sync`: Reason. The extractor checked
  by script that another theorem in the model uses each one, so none needs a test of its own.

- `safe_handlers_no_write`: Reason. The statement assumes an action contract that safe handlers do not write; shipped
  dispatch does not impose that contract on application code.

- `protected_absent`, `resolve_param_falls_back`: Reason. No shipped decision matches these statements. Permits have
  no deny list, and callers choose a namespace instead of using a combined fallback resolver.

- `gap_reanchors`: Reason. The model empties the ring at a gap. Shipped code keeps the operation that came after the
  gap in the ring, so the two states differ. That the gap is noticed and stays is covered by the rows above.

- `path_shadows_insertions`: Reason. Shipped code has separate namespace accessors, but no combined fallback resolver
  that could let a path value shadow insertions.

- `migration_batch_order`: Reason. Shipped migrate-up! sorts a batch first and applies versions 1 then 3 from input 3
  then 1, so the model refusal for an out-of-order batch is out of date.

- `fragment_admission`, `three_origin_checks`, `duplicate_header_ambiguous`, `conflicting_tokens_ambiguous`,
  `write_gate_sound`, `successful_batch_strictly_ascending`, `revoke_fences_inflight`, `start_budget`,
  `void_leaf_keeps_parent`, `leaf_depth_cap`, `close_cap_and_progress`, `embed_over_cap_keeps_state`,
  `refused_embed_keeps_pending_void`, `embed_at_depth_limit`, `json_reserved_live_root`, `all_continue_invokes_final`,
  `bearer_method`, `duplicate_form_ambiguous`, `ambiguous_mutating_400`, `session_gate_sound`,
  `session_action_passes_both`, `ambiguous_dispatch_400`, `masked_verification_sound`, `bearer_trace`,
  `bearer_never_reads_cookie`, `one_prefix`, `scalar_ambiguity_400`, `permitted_domain`: Open. These rows don't have a
  caught fault for every part and shipped copy. That includes overflow state, exact masked-token shape, bearer trace
  and cookie use, permit copies generated by `defschema`, snapshot retries, the job fence used by retry and
  dead-letter paths, and a live subscriber after revocation. Bound changeset, redirect, nonce and sync-cursor proofs
  exist in `bench/verify/mvc/MvcGuardProofs.lean` and `bench/verify/mvc/SyncCursorProofs.lean`, but rows aren't
  counted here without a recorded fault-gate line for the exact claim.

- `unpermitted_absent`, `permit_scalar_rejects_multiple`, `namespace_isolation`, `cast_validity`, `cs_chain_validity`,
  `invalid_chain_blocks_write`, `added_error_blocks_write`, `redirect_guard_sound`, `redirect_always_safe`,
  `encode_fits_96`, `nonce_no_collision`, `migration_rerun`, `contiguous_op_delivered_or_covered`, `attach_equal`,
  `attach_ahead`, `reachable_sub_sync`, `stale_epoch_denied`, `revoked_sid_denied`, `revoke_disconnects`,
  `stream_revoke_fences_patches`, `snapshot_retry_resumes_if_covered`, `resync_floor_advances`,
  `resync_retries_bounded`, `worker_write_fence`, `expired_worker_rejected`, `superseded_worker_rejected`,
  `attenuate_idempotent`, `attenuate_zero_denies_all`: Open. No caught fault covers every part and shipped copy of
  these rules, so passing suites aren't counted as cover.

- `cross_platform_id_within_js_and_imob`, `revoked_blocks_delta`, `revoked_blocks_snapshot`,
  `applied_delta_is_contiguous`, `duplicate_delta_dropped`, `corrupt_tail_does_not_stall_past_last_seq`,
  `live_resync_always_honored`, `snapshot_never_rolls_back_same_gen`, `reauth_monotonic`: Open. No caught fault covers
  every part and shipped copy of these rules, so passing suites aren't counted as cover.

## `web/AlienWebSafety.lean`

This file isn't ready to delete. It has 153 public theorems: 53 covered, 37 with a reason instead, and 63 open, and
every covered row has a probe for each part that it names. Some parts share a fault. The production static function is
`static-bundle-handle-req`, not the callerless `static-bundle-serve` alias. The JWT model also misses the profile
verifier's 30-second expiry leeway, while a second TLS close still isn't isolated.

`jwt_missing_exp_rejected` and `jwt_nonpositive_clock_rejected` are meant for `lib/web/auth.aln` and the profile
verifier in `lib/web/mw.aln`. The general verifier in `lib/secret_mods/webauth.aln` accepts a token without an expiry,
and clocks of zero and below.

- `escapeText_no_raw`, `escapeJsonScript_no_angle_or_amp`, `safeUrl_not_protocol_relative`,
  `routeLookup_noncanonical_is_404`, `escapeAttr_no_raw_specials`, `pkce_rejects_reserved`: Covered.
  `tests/web/pure/web_words_test.aln` fails for the fault of each part. Parts: `escapeText_no_raw` one-byte, entity,
  short-mask, long-loop; `escapeJsonScript_no_angle_or_amp` ampersand, angle; `safeUrl_not_protocol_relative` text,
  stream; `routeLookup_noncanonical_is_404` two-dots, slashes, one-text, tree, rest; `escapeAttr_no_raw_specials`
  short, words, long.
- `tls_nonce_unique`, `alnr_goaway_freezes_last_sid`: Covered. `tests/web/server/acr_web_test.aln` fails for the fault
  of each part. Parts: `tls_nonce_unique` answer, error-405, error-411; `alnr_goaway_freezes_last_sid` refused-stream,
  nothing after.
- `alnr_credit_conservation`: Covered. `tests/web/pure/web_domain_test.aln` fails for the fault of each part. Parts:
  client, client-early, server, grant.
- `dualGraph_involutive`: Covered. `tests/acr/lifecycle/t42_acr_sessions.aln` fails for the fault of each part. Parts:
  send, choice.
- `accepted_request_has_unique_body_length`: Covered. One test fails for the fault of each part.
  `tests/web/pure/h1_engine_test.aln`: two-lengths, both, bad-length, value, chunked-engine, two lengths handed on,
  both handed on, bad length handed on, value handed on. `tests/web/fuzz_smuggling_test.aln`: chunked-server.
  `tests/web/server/acr_web_test.aln`: chunked-tls.
- `accepted_header_val_valid`: Covered. `tests/web/pure/h1_engine_test.aln` fails for the fault of each part. Parts:
  word, word-del, tail, word handed on, word-del handed on, tail handed on.
- `encodeLen_canonical`, `reserved_opcodes_rejected`, `accepted_control_bounds`, `no_nested_data_start`,
  `orphan_continuation_rejected`, `reserved_close_codes_rejected`, `origin_gate_sound`, `origin_gate_empty_allowlist`,
  `origin_gate_rejects_duplicates`: Covered. `tests/web/fuzz/fuzz_ws_autobahn_test.aln` fails for the fault of each
  part. Parts: `encodeLen_canonical` sixteen-bit, seven-bit; `reserved_opcodes_rejected` low, high;
  `accepted_control_bounds` whole, size, close; `no_nested_data_start` step, header; `orphan_continuation_rejected`
  step, header; `reserved_close_codes_rejected` 1015, 5000.
- `safePath_sound`, `nosniff_on_every_branch`, `profileA_never_unsafe`, `strict_dynamic_requires_nonce`,
  `refill_capped`, `take_deny_conservative`: Covered. `tests/web/pure/web_rules_test.aln` fails for the fault of each
  part. Parts: `safePath_sound` dots, backslash, del, slash, nul; `nosniff_on_every_branch` 400, 404, 405, 304, 416,
  200; `profileA_never_unsafe` wasm-nonce, wasm-plain, default-nonce, default-plain; `strict_dynamic_requires_nonce`
  wasm, default; `refill_capped` long, step, capacity; `take_deny_conservative` bucket, retry, enough.
- `sw_files_no_cache`: Covered. `tests/web/pure/web_rules_test.aln` fails for the fault of each part. Parts: script,
  state.
- `host_allowed_is_loopback`, `origin_allowed_is_loopback`, `bad_port_rejects_everything`,
  `missing_subproto_rejected`, `publish_rev_monotonic`, `client_cap_respected`, `rx_cap_enforced`,
  `client_data_frames_closed`, `clean_shutdown_close_1000`: Covered. `tests/web/server/slice_w_dev_reload_test.aln`
  fails for the fault of each part. Parts: `host_allowed_is_loopback` list, number; `origin_allowed_is_loopback` port,
  number; `bad_port_rejects_everything` host, origin; `publish_rev_monotonic` publish, publish-error, others;
  `rx_cap_enforced` ping, pong, limit; `client_data_frames_closed` text, binary, continuation.
- `range_partial_valid`: Covered. One test fails for the fault of each part.
  `tests/web/pure/static_bundle_range_test.aln`: start, clamp, suffix. `tests/web/pure/web_rules_test.aln`: open.
- `jwt_alg_pinned`, `jwt_short_secret_rejected`, `jwt_empty_secret_rejected`, `ct_eq_sound`: Covered.
  `tests/web/pure/auth_test.aln` fails for the fault of each part. Parts: `jwt_alg_pinned` auth, library;
  `jwt_empty_secret_rejected` auth, shared.
- `jwt_nonpositive_clock_rejected`, `jwt_missing_exp_rejected`, `jwt_nbf_future_rejected`: Covered. One test fails for
  the fault of each part. `tests/web/pure/auth_test.aln`: `jwt_nonpositive_clock_rejected` auth;
  `jwt_missing_exp_rejected` auth. `tests/web/pure/pure_web_test.aln`: `jwt_nonpositive_clock_rejected` profile;
  `jwt_missing_exp_rejected` profile; `jwt_nbf_future_rejected` library. `tests/web/pure/web_rules_test.aln`:
  `jwt_nbf_future_rejected` auth.
- `multipart_no_close_fails_closed`, `multipart_total_bounded`, `multipart_parts_bounded`,
  `sanitize_no_separator_or_control`, `sanitize_bounded`: Covered. `tests/web/pure/upload_test.aln` fails for the
  fault of each part. Parts: `sanitize_no_separator_or_control` separator, control.
- `traceparent_ff_rejected`: Covered. `tests/otel/otel_domain_test.aln` fails for the fault of each part. Parts:
  parser, direct.
- `traceparent_v00_exact_length`, `all_zero_id_rejected`: Covered. `tests/otel/otel_domain_test.aln` fails for the
  fault of each part. Parts: `traceparent_v00_exact_length` parser, direct, short; `all_zero_id_rejected`
  parser-trace, parser-parent, direct-trace, direct-parent.
- `hasBadUrlByte_false_forall`, `html_escape_witness`: Reason. The first is a used proof step about its byte scan, while
  the witness only shows that its examples are not empty.
- `AlpnTlsSafety.init_inv`, `AlpnTlsSafety.step_inv`, `AlpnTlsSafety.reachable_inv`: Reason. These are used steps of the
  TLS invariant proof.
- `tls_crash_close_witness`: Reason. A model witness, so it adds no shipped rule.
- `AlnrStreamSafety.init_inv`, `AlnrStreamSafety.step_inv`, `AlnrStreamSafety.reachable_inv`: Reason. These are used
  steps of the ALNR invariant proof.
- `alnr_draining_early_witness`, `dualStep_involutive`: Reason. The first is a model witness. The second is the used
  one-step lemma behind the graph result.
- `LiveCdcFreshness.init_inv`, `LiveCdcFreshness.step_inv`, `LiveCdcFreshness.reachable_inv`,
  `ReaderFenceLease.init_inv`, `ReaderFenceLease.step_inv`, `ReaderFenceLease.reachable_inv`: Reason. These are used
  steps of the change-event and lease invariant proofs.
- `lease_multi_reader_fence_witness`: Reason. A model witness.
- `hasBadHdrValByte_false_forall`, `parseDecLoop_all_digits`, `parseDec_all_digits`, `parseDec_valid_hdr_val`,
  `chunkedValue_valid_hdr_val`, `cl_name_is_cl`, `cl_name_not_te`, `te_name_is_te`, `te_name_not_cl`,
  `Http1FramingSafety.init_inv`, `Http1FramingSafety.step_inv`, `Http1FramingSafety.reachable_inv`: Reason. Apart from
  the unused model constant te_name_is_te, the script found each name in a later proof; they're byte, decimal, name and
  invariant steps, not separate shipped decisions.
- `h1_framing_witness`, `pushTextLoop_eq_append`, `pushAttrLoop_eq_append`, `streaming_soundness_witness`: Reason. The
  framing and streaming witnesses show non-empty model cases. The two loop equations are used proof steps.
- `safeLoop_no_bad_byte`, `safeLoop_no_dotdot`: Reason. Used steps of the safe-path proof.
- `hub_inv`: Reason. The used hub invariant behind the revision and client-cap rows.
- `tls_close_once_and_single_budget`: Open. The tests catch leaked connections and budget counts, but a second close of
  a normally ended handle survived because the runtime ignores it. That doesn't show the exact close-once half of this
  row.
- `jwt_expired_rejected`: Open. The production profile verifier allows 30 seconds of leeway, so the model statement is
  not true of it as written.
- `elapsed_in_fixnum_range`: Open. The lower bound cannot be shown, because a negative elapsed time is treated as zero
  by refill and nothing visible breaks.
- `escapeByte_no_raw`, `safeUrl_no_controls_or_backslash`, `safeUrl_enforces_prefix_allowlist`,
  `safeUrl_blocks_javascript_and_tab`, `prefixUserId_never_starts_aw`, `tls_never_closes_while_half_alive`,
  `alnr_stream_ids_odd_unique`, `builtin_protocols_dual_involutive`, `cdc_monotonic_step`,
  `cdc_resync_reaches_advertised_head`, `lease_no_active_reader_after_pin_release`, `routeLookup_hit_implies_canonical`,
  `pushText_equiv_escapeText`, `pushText_no_raw_specials`, `pushText_buf_preserves_no_raw`, `pushAttr_equiv_escapeAttr`,
  `escapeAttrByte_no_raw_specials`, `pushAttr_no_raw_specials`, `pushAttr_buf_preserves_no_raw`, `safeUrlStream_safe`,
  `streaming_url_attr_safe`, `encodeLen_len`, `canonical_unique`, `header_len_by_payload`, `ext64_msb_clear`,
  `accepted_header_wellformed`, `accepted_mask_policy`, `control_preserves_fragment_state`, `fragment_state_closed`,
  `close_payload_never_reserved`, `mask_involutive`, `mask_length`, `manifest_keys_safe`, `resolve_in_manifest`,
  `traversal_never_resolves`, `profileA_empty_nonce`, `gzip_etag_distinct_from_raw`, `upgrade_ok_requires_all`,
  `subscriber_never_misses_revision`, `range_content_length_bounded`, `empty_resource_unsatisfiable`,
  `empty_resource_never_partial`, `oversized_suffix_is_whole`, `refill_monotone`, `take_allow_exact`,
  `bucket_inv_preserved`, `jwt_tamper_rejected`, `pkce_valid_sound`, `ct_eq_refl`, `ct_eq_symm`, `sanitize_no_dotdot`,
  `etag_variant_ne_identity`, `etag_br_ne_gzip`, `q0_never_selects_br`, `q0_never_selects_gzip`,
  `malformed_q_never_selects_br`, `star_q0_identity`, `traceparent_min_length`, `cost_clamp_no_overflow`,
  `oversized_cost_always_denied`: Open. Not every part is shown by a fault at this rule itself, with a premise-meeting
  input that makes the statement false and fails its named test. Some have evidence for a part; nearby faults and
  existing cases aren't complete evidence.

## `web/AlienWebWave6Safety.lean`

This file isn't ready to delete. A plain H1 acceptor can reach the direct-dispatch nonce slot (the crypto owner has
that fix), telemetry allows one more series than the model, and the dial and shutdown state machines expose more than
shipped tests can observe.

Each covered row has a probe, a working file outside this repository: a small program that calls the shipped code on
one input, or drives it to one state, and checks there each premise and the conclusion. Both hold on the clean code.
With the fault the premises still hold and the conclusion doesn't, and the named test fails. A rule of the form
"accepted, so the input is good" is checked the other way round: an input that isn't good has to be refused. When the
code checks a rule in several places, the fault is in all of them: overwrite-foreign and rotate-revoked in Wave 8.

`replay_rejected_after_accept` is meant within the retention time. After it the code forgets an ID on purpose.

- `ssrf_rejects_empty`, `ssrf_rejects_over_16`, `ssrf_any_blocked_fails`: Covered. `tests/web/webhook_pure_test.aln`
  fails for each of these faults alone: ssrf-17, ssrf-drop-blocked, ssrf-empty-ok.
- `classifyIn_sound`, `classifyIn_nonglobal`, `table_nonglobal`, `table_loopback_entries`, `classify_loopback`,
  `blocked_of_entry`, `loopback_blocked`, `unwrap_v4`, `unwrap_v6_of_not_mapped`, `unwrap_mapped`, `blocks_v4_entry`,
  `blocks_v6_entry`, `ssrf_all_or_fail_sound`, `dial_step_inv`, `dial_run_inv`, `dial_step_prov`, `dial_run_prov`:
  Reason. A script found another theorem using each one, and the shipped rules they support stand in the groups around
  them.
- `dial_refines_validated`, `no_second_dns`, `dial_witness`: Open. Shipped code resolves and checks again for a
  redirect hop, which is sensible but isn't the one-DNS-event run the model describes. The lane did not plant a live
  fault that swaps the dialed address after validation, so the pure resolution tests do not cover these.
- `decimal_digits`, `decimal_roundtrip`, `decimal_injective`, `decimal_no_dot`, `split_first_dot`, `validId_no_dot`,
  `foldl_or`, `eagerOr_iff`, `macHit_iff`, `mem_liveKeys`, `verify_implies_fresh_id_and_mac`: Reason. These are dropped as proof
  steps, with each use checked by script.
- `expired_always_rejected`, `future_skew_always_rejected`, `no_clock_rejected`,
  `duplicate_signature_header_rejected`, `retirement_after_expiry_soundness`, `replay_rejected_after_accept`: Covered.
  `tests/web/webhook_pure_test.aln` fails for each of these faults alone: wh-age, wh-dedup-replay, wh-dup-id,
  wh-dup-sig, wh-future, wh-no-clock, wh-prev-forever.
- `receive_requires_verify`: Open. This is not one shipped operation. Verification and dedup are separate public
  calls, and there is no combined receive function that could enforce this order for every caller.
- `raw_method_excluded`, `raw_status_excluded`, `raw_path_excluded`: Covered.
  `tests/mvc/mvc_w6_telemetry_pure_test.aln` fails for each of these faults alone: tel-method-raw, tel-route-raw,
  tel-status-raw.
- `mem_allMethods`, `mem_allStatus`, `allPairs_length`, `mem_allPairs`, `recordHttp_inv`, `normQueue_mem`,
  `domain_sizes`, `ins_nodup`, `ins_subset`, `AlienWebWave6Safety.TelemetryCardinalityBound.step_inv`,
  `inv_series_bounded`: Reason. These are dropped as proof steps, with each use checked by script. The queue and label domains
  themselves got shipped faults in the telemetry test.
- `global_series_bounded`, `catalog_sum`, `series_witness`: Open. The model is stale here. It allows 2,311 series,
  while shipped `TEL-GLOBAL-MAX-SERIES` is 2,312 because the code has another family. The test pins queue 33, the
  2,048 plus overflow edge, and unknown reason, repository, stream, outcome and revoke labels, but it doesn't prove
  the false global number.
- `printable_crlf_free`, `visible_crlf_free`, `wire_lf_count`, `foldByte_colon`, `no_bcc_prefix`,
  `fixed_headers_safe`, `lines_not_bcc`, `splitLines_crlf_free`, `dot_stuff_line_ne_dot`: Reason. These are dropped as proof
  steps, with each use checked by script.
- `date_crlf_free`, `msg_id_crlf_free`, `ehlo_domain_crlf_free`, `reserved_case_folded`, `bcc_never_in_data_headers`,
  `bcc_in_envelope`, `dot_stuff_transparency`: Covered. `tests/mvc/mvc_w6_mail_pure_test.aln` fails for each of these
  faults alone: date-cr, date-first-line, date-lf, date-nul, ehlo-cr, ehlo-lf, ehlo-nul, fix-mail-ehlo, mail-bare-cr,
  mail-bcc-no-envelope, mail-bcc-visible, mail-dot-first, mail-dot-none, mail-ehlo-space, mail-reserved-case,
  msgid-cr, msgid-first-line, msgid-lf, msgid-nul, msgid-space.
- `nsChar_safe`, `hex_ns`, `segSafe_of`, `split_sep`, `toHexN_length`, `toHexN_hex`, `toHexN_injective`,
  `hexDigit_inj`, `alloc_spec`, `alloc_fresh`, `minOr_le`: Reason. These are dropped as proof steps, with each use checked by
  script.
- `genId_ok`, `content_key_monotonic_nonreuse`: Covered. `tests/mvc/mvc_w6_storage_pure_test.aln` fails for each of
  these faults alone: fix-gen, st-gen-truncate.
- `create_never_overwrites`: Covered. `tests/mvc/mvc_w6_storage_mail_acr_test.aln` fails for this fault: acr-excl.
- `leaf_symlink_eloop`: Open. The theorem isn't true on Linux. It says that both opens of a symbolic link give ELOOP.
  The read does. The exclusive create gives EEXIST, because the kernel looks at that first. The link is refused either
  way, and `tests/mvc/mvc_w6_storage_mail_acr_test.aln` checks the read side.
- `local_fs_flags_enforce_nofollow_excl`: Open. The live tests show exclusivity and the leaf symlink result, but no
  test reads every flag of every local filesystem operation or the kernel flag translation the theorem names.
- `draining_rejects_503`, `phaseA_expiry_forces_deadline`: Covered. `tests/mvc/mvc_w6_transport_acr_test.aln` fails
  for this fault: acr-drain-admit. `tests/web/server/mvc_stop_program.aln` fails for this fault: acr-stop-drained.
- `stepA_after_running`, `caps_sum`, `runStep_bounds`, `runSteps_append`, `runSteps_steps`, `runSteps_bounds`,
  `allClosed_iff`, `phaseA_end`, `graceful_iff`, `step_entry_exists`, `entry_confirmed_ack`,
  `listeners_confirmed_owners_closed`, `confirmed_listeners_inactive`, `graceful_confirms_listeners`: Reason. These are dropped
  as proof steps, with each use checked by script.
- `inflight_monotone_draining`, `late_handoff_rejected`, `handoff_step_rejected`, `lifecycle_witness`,
  `caller_returns_bounded`, `teardown_within_shutdown_dl`, `repo_before_revoke`,
  `listeners_active_only_if_unconfirmed`, `graceful_closes_listeners`, `deadline_listeners_may_remain_active`,
  `later_timeout_keeps_listeners_closed`: Open. Shipped shutdown in `lib/mvc/app_unified.aln` has one shared deadline
  and returns only graceful or expired; it doesn't expose `listenersActive`, a step log, or the model caps as
  observable state. The live tests didn't get a late handoff in teardown or time every step, so these should not
  inherit coverage from the 503 and outcome cases.
- `upd_self`, `upd_other`, `init_inv`, `serve_inv`, `refill_inv`, `stop_inv`, `restart_inv`,
  `AlienWebWave6Safety.UnifiedNonceAllocatorDisjointness.step_inv`, `reachable_inv`, `nonce_ext`, `nodup_map_of_inj`:
  Reason. These are dropped as proof steps, with each use checked by script.
- `exhaustion_fail_closed`: Open. The theorem says that at the end of the numbers the whole state stays as it is. The
  shipped issuer answers with no number, as it should, and `tests/mvc/mvc_w6_transport_acr_test.aln` checks that. But
  it also drops the used block and asks for a new one, each time.
- `abandoned_tail_burned`, `no_restart_same_epoch`, `restart_never_reissues_expected`, `h1_slot_bound`,
  `slots_pairwise_disjoint`, `cross_protocol_disjoint`: Open. Shipped code breaks the slot rule, and the rest were not
  isolated live. `mvc-conn-nonce-slot` in `lib/mvc/ext_core.aln:417`, called from plain H1 serving in
  `lib/mvc/app.aln`, gives acceptor 15 slot 65535 at connection sequence 68,702,699,520, so sequence zero there makes
  the same 96-bit nonce as direct dispatch. A small program reproduces that; no failing suite test was added and production code was not changed.
- `unconfirmed_step_forces_deadline`, `unconfirmed_listener_close_forces_deadline`: Open. Removing listeners-ok or
  aux-ok from execute-drain-stop survives mvc_stop_program and the transport test, and repo, broker and
  drain-coordinator parts were not tested one by one. The SaaS test catches some listener and hook faults, but that does not
  cover every step.
- `orphan_sweep_happens_before_sound`, `encode_lt_2_96`, `encode_injective`, `unified_nonces_96_unique`: Open. The
  transport self-test never calls mvc-nonce-encode, so constant encoded nonces survive it. The sweep order and its
  second busy check also survive the live fixture.
- `blocks_loopback_v4`, `blocks_loopback_v6`, `blocks_this_network`, `blocks_rfc1918_10`, `blocks_rfc1918_172`,
  `blocks_rfc1918_192`, `blocks_cgnat`, `blocks_link_local_v4`, `blocks_link_local_v6`, `blocks_cloud_metadata`,
  `blocks_multicast_v4`, `blocks_multicast_v6`, `blocks_broadcast`, `blocks_reserved_v4`, `blocks_documentation_v4`,
  `blocks_documentation_v6`, `blocks_unspecified_v6`, `blocks_nat64`, `blocks_teredo`, `blocks_6to4`, `blocks_ula`,
  `blocks_site_local`, `allows_public_addresses`, `test_gate_unlocks_only_loopback`, `ssrf_ipv4_mapped_equiv`,
  `mapped_never_more_permissive`, `extra_blocked_cidrs_mapped_equiv`, `frame_injective`, `rotation_continuity`,
  `verify_witness`, `method_domain_size`, `status_domain_size`, `http_series_bounded`, `http_stream_bounded`,
  `sasl_crlf_nul_free`, `http_auth_header_safe`, `validated_email_crlf_free`,
  `render_one_lf_per_line`, `render_witness`, `content_key_no_traversal`, `alloc_inv`, `physical_path_injective`,
  `key_witness`, `sweep_reclaims_orphan`, `graceful_witness`, `nonce_unique`, `per_shard_monotonic`,
  `shards_pairwise_disjoint`, `issued_below_limit`, `wrong_epoch_tag_rejected`, `gate_cursor_monotone`,
  `issue_witness`: Open. No fault at this rule itself, killed by its named test, was recorded. Nearby faults and
  existing cases were not treated as evidence.
- `name_grammar`: Open. Removing the whole check of header names fails `tests/mvc/mvc_w6_mail_pure_test.aln`, but dropping
  `subject`, `date` or `message-id` from the reserved names does not.

## `web/AlienWebWave7Safety.lean`

This file isn't ready to delete either. Rate policies share a clock,
and a few universal cache and rate claims have no shipped test that can see them. The 94 generated vectors also do not
have the conformance runner their source claims, so each one is mapped below to a live family test or left open.

Each covered row has a probe, as described for Wave 6.

- `prefix_match_segment_boundary`, `floor_never_compressed`, `never_policy_never_compresses`,
  `unaudited_route_never_compressed`, `extra_blocked_never_compressed`, `range_never_compressed`: Covered.
  `tests/web/pure/w7_http_cond_pure_test.aln` fails for this fault: prefix-boundary.
  `tests/web/pure/w7_compress_pure_test.aln` fails for each of these faults alone: cmp-extra-blocked, cmp-floor,
  cmp-never, cmp-range. `tests/web/pure/web_domain_test.aln` fails for this fault: cmp-route-unaudited.
- `vary_merge_no_dup`, `vary_star_canonical`, `compressed_coding_accepted`: Covered.
  `tests/web/pure/w7_http_cond_pure_test.aln` fails for each of these faults alone: ae-any-offer, ae-lowest, ae-q0,
  vary-dup-far, vary-dup-near, vary-star.
- `vary_merge_no_drop`: Reason. A proof step used by `compressed_vary_covers_ae`; the shipped Vary result
  itself is checked directly.
- `decide_never_encodes`: Open. `tests/web/gates/w7_static_gates_test.aln` counts codec traces
  for decision, early 304 and a positive control, but it builds from the worktree `lib/` rather than the mutated copy
  the fault kit supplies. The test looks right, yet no run shows it catching an encoder call in the decision.
- `cgen_scope`, `compressed_vary_covers_ae`, `no_304_with_set_cookie`: Covered.
  `tests/web/pure/w7_http_cond_pure_test.aln` fails for each of these faults alone: cmp-cgen-204, cmp-cgen-status,
  tag-asset, tag-empty. `tests/web/pure/w7_compress_pure_test.aln` fails for each of these faults alone:
  cookie-header, cookie-trailer, vary-encoded.
- `token_count_gt1_rejected`, `unknown_rejected_415`, `input_cap_checked_first`: Covered.
  `tests/web/pure/w7_compress_req_pure_test.aln` fails for each of these faults alone: dec-input, dec-stacked,
  dec-unknown.
- `empty_encoded_body_rejected`: Open. The decoder itself refuses empty compressed input too, so
  removing the early check would not show that this layer owns the rule.
- `invalid_inputs_rejected`, `deny_is_noop`, `admit_iff_within_tau`, `retry_after_positive`, `hash_prefix_in_range`:
  Covered. `tests/web/pure/w7_cache_ratelimit_pure_test.aln` fails for each of these faults alone: gcra-cost-zero,
  gcra-deny-store, gcra-now, gcra-now-neg, gcra-retry, gcra-tat-neg, rate-hmac56. `tests/web/pure/web_domain_test.aln`
  fails for each of these faults alone: gcra-beyond, gcra-boundary, gcra-cost, gcra-tat.
- `idle_evict_lossless`, `admitted_cost_bounded`, `live_resident_never_evicted`, `shard_caps_sum_le`,
  `natToDecBytes_no_colon`, `natToDecBytes_inj`, `frameBytes_prefix_inj`, `frameList_inj`: Reason. These are dropped as proof
  steps, with each use checked by script.
- `intermediates_in_range`, `idle_eff_equiv`, `decision_tat_dominates`, `admitted_cost_bounded_any_residency`: Open.
  These are universal arithmetic and domination claims. Exact edges and spray tests catch the named guards, but
  no shipped sweep reaches every valid integer state or compares every residency path with a reference table. A bound
  proof over `gcra-decide` would suit the integer part better than more cases.
- `partition_bounded`, `tenant_cap_bounded`, `spray_preserves_live_keys`, `empty_peer_never_network_key`: Covered.
  `tests/web/pure/w7_cache_ratelimit_pure_test.aln` fails for each of these faults alone: rate-empty-peer,
  rate-part-cap, rate-reclaim-live, rate-tenant-cap.
- `policies_isolated`: Open. The model is stronger than the code. Shipped policies have separate partitions, but
  `rate-table-check` in `lib/web/ratelimit_core.aln:649` shares one high-water clock and aggregate counters, so
  checking one policy can change what a later backwards-clock call to another policy sees.
- `key_encode_injective`, `cacheKeyDecode_canonical`: Covered. `tests/web/pure/w7_cache_ratelimit_pure_test.aln` fails
  for each of these faults alone: cache-decode-trailing, cache-key-frame.
- `evictStep_preserves_inv`, `applyOp_preserves_inv`, `emptyState_inv`, `reachable_inv`, `step_decreases_potential`,
  `ghost_skipped_when_unfit`: Reason. These are dropped as proof steps, with each use checked by script.
- `evictLoop_preserves_inv`, `resident_slot_sound`, `namespace_records_exact`, `evict_terminates`: Open. Public stats and hits do not expose slot membership or every namespace record, and the budget tests do
  not show termination for every state. This is a good bound-proof candidate if the cache keeps changing, but none was
  written.
- `retained_bounded`, `entries_bounded`, `ghosts_bounded`, `ns_records_charged`, `oversize_rejected`,
  `bad_ttl_rejected`, `invalid_clock_noop`, `expired_never_hit`, `purged_never_hit`: Covered.
  `tests/web/pure/w7_cache_ratelimit_pure_test.aln` fails for each of these faults alone: cache-clock, cache-expired,
  cache-fits-bytes, cache-fits-entries, cache-ghost-trim, cache-ghost-unfit, cache-ns-charge, cache-oversize,
  cache-purge, cache-ttl.
- `strong_compare_rejects_weak`, `inm_match_unsafe_412`, `caller_pk_pins_tag_not_version`, `seq_pk_absent_rejected`,
  `seq_pk_absent_malformed_inm_400`, `head_hit_requires_head_equivalent_to_get`,
  `not_modified_keeps_validators_strips_body`: Covered. `tests/web/pure/web_domain_test.aln` fails for each of these
  faults alone: cond-strong-weak, cond-unsafe-304, write-malformed-400, write-pin-version, write-seq-404.
  `tests/web/pure/w7_cache_ratelimit_pure_test.aln` fails for this fault: http-head.
  `tests/web/pure/w7_compress_pure_test.aln` fails for each of these faults alone: 304-body, 304-drop-etag.
- `write_plan_binds_observed`: Reason. A proof step used by the caller-key result; the sweep checks the
  actual pins.
- `secret_not_in_response_schema`, `secret_not_in_request_schemas`, `security_matches_auth_mode`: Reason. These are dropped as
  proof steps, with each use checked by script. The dangling-reference case does show shipped validation
  runs, but it doesn't rescue the operation-id claim below.
- `private_not_in_response_schema`, `secret_not_in_generated`, `audit_ok_no_secret_in_projections_and_extras`,
  `audit_rejects_request_schema_as_response`, `generated_and_case_collisions_rejected`, `unsafe_session_never_public`,
  `unsafe_json_session_ops_require_csrf_header`: Covered. `tests/mvc/mvc_w7_openapi_pure_test.aln` fails for each of
  these faults alone: oa-csrf, oa-extra-secret, oa-private, oa-refs, oa-schema-case, oa-secret, oa-unsafe-public.
- `vec_12`, `vec_14`, `vec_15`: Covered. `tests/web/pure/w7_http_cond_pure_test.aln` fails for each of these faults
  alone: prefix-boundary, vary-dup-near, vary-star.
- `vec_26`, `vec_29`: Covered. `tests/web/pure/w7_compress_req_pure_test.aln` fails for each of these faults alone:
  dec-input, dec-stacked.
- `vec_28`: Open. The empty compressed body, for the redundant decoder check above.
- `vec_34`, `vec_37`, `vec_44`: Covered. `tests/web/pure/web_domain_test.aln` fails for this fault: gcra-cost.
  `tests/web/pure/w7_cache_ratelimit_pure_test.aln` fails for each of these faults alone: gcra-now, rate-empty-peer.
- `vec_48`, `vec_49`, `vec_50`, `vec_52`, `vec_53`, `vec_59`, `vec_83`, `vec_84`, `vec_94`: Covered.
  `tests/web/pure/w7_cache_ratelimit_pure_test.aln` fails for each of these faults alone: cache-budget, cache-clock,
  cache-decode-trailing, cache-expired, cache-fits-bytes, cache-fits-entries, cache-ghost-trim, cache-oversize,
  cache-purge, cache-ttl.
- `vec_93`: Covered in part. The steps of the vector give its result. Not checked: a budget of 0 for the two puts that
  don't evict, because the shipped cache has one budget for all puts, and it is 1 here.
  `tests/web/pure/w7_cache_ratelimit_pure_test.aln` fails for this fault: cache-budget.
- `vec_86`, `vec_87`, `vec_88`: Open. The configuration of these vectors has a far smaller key limit, so a ghost
  entry with a key of 464 or 465 bytes is not reachable with it. It is with a valid limit of 512 bytes. The live tests
  of trimming and of names that do not fit cover the reachable rule, not these exact direct calls.
- `vec_61`, `vec_63`, `vec_64`, `vec_65`, `vec_67`: Covered. `tests/web/pure/web_domain_test.aln` fails for each of
  these faults alone: cond-unsafe-304, write-malformed-400, write-pin-version, write-seq-404.
  `tests/web/pure/w7_http_cond_pure_test.aln` fails for this fault: write-err409.
- `vec_70`, `vec_72`, `vec_74`, `vec_76`, `vec_77`, `vec_79`, `vec_80`: Covered.
  `tests/mvc/mvc_w7_openapi_pure_test.aln` fails for each of these faults alone: oa-bearer-public, oa-extra-secret,
  oa-refs, oa-schema-case, oa-shape204, oa-unsafe-public.
- `legacy_sensitive_never_compressed`, `html_only_under_public`, `decoded_within_cap`,
  `reset_defined_on_both_branches`, `params_in_range`, `tenant_shards_sum_le`, `rate_key_encode_injective`,
  `rate_key_make_canonical`, `tenant_isolation`, `no_slot_implies_fits`, `fallback_when_preferred_empty`,
  `replace_never_self_evicts`: Open. Review faults at these rules themselves survived the tests previously named: full
  shard caps, canonical ids, parameter upper bounds, nearest-second reset, codec-specific ratio caps, both cache
  fallbacks, replace without delete, rate-key class, cross-tenant purge, login and cookie sensitivity, raw HTML and
  XHTML, and the unused no-slot result.
- `build_ok_implies_validate_ok`, `op_ids_unique`, `vec_75`: Open. The model asks for case-folded operation-id
  uniqueness. Shipped code allows Foo and foo, and Core calls those ids valid, so this is a model difference rather
  than a defect. Dangling references do show that validation runs.
- `tier2_requires_optin`, `unbound_route_never_compressed`, `head_with_body_same_as_get`,
  `head_bodyless_never_compressed`, `compress_witness`, `identity_fallback_policy`, `head_bodyless_no_generated_tag`,
  `head_bodyless_tag_kept_iff_certified_never`, `head_bodyless_unverified_no_conditional`, `single_owner_evaluates`,
  `cond_uses_selected_tag`, `inm_star_untagged_304`, `weaken_tag_independent_of_outcome`,
  `precondition_failed_keeps_cache_control_and_cookies`, `conditional_outcome_never_encoded`, `ratio_cap_le_2_30`,
  `identity_only_passes`, `decode_witness`, `invalid_is_noop`, `tat_monotone`, `fresh_burst_exact`, `gcra_witness`,
  `table_size_bounded`, `table_inv_preserved`, `reclaim_other_tenant_no_admit`, `shard_partition_min_one`,
  `raw_hashed_disjoint`, `cacheKeyDecode_encode`, `replace_raises_potential_le_5`,
  `busy_preserves_invariants`, `put_then_get_hit`, `round2_small_shard_512_skipped`, `cache_witness`,
  `weak_compare_symmetric`, `if_match_precedes_inm`, `if_match_mismatch_412`, `inm_match_get_304`,
  `inm_star_without_tag`, `malformed_inm_unsafe_400`, `no_header_no_precondition`, `error_status_exact`,
  `secret_not_in_api_fields`, `bearer_never_public`, `public_only_safe_allowlisted`, `resp_shape_preserved`,
  `shape_media_status_consistent`, `openapi_witness`, `vec_1`, `vec_2`, `vec_3`, `vec_4`, `vec_5`, `vec_6`, `vec_7`,
  `vec_8`, `vec_9`, `vec_10`, `vec_11`, `vec_13`, `vec_16`, `vec_17`, `vec_18`, `vec_89`, `vec_90`, `vec_91`,
  `vec_92`, `vec_19`, `vec_20`, `vec_21`, `vec_22`, `vec_23`, `vec_24`, `vec_25`, `vec_27`, `vec_30`, `vec_31`,
  `vec_32`, `vec_33`, `vec_35`, `vec_36`, `vec_38`, `vec_39`, `vec_40`, `vec_41`, `vec_42`, `vec_43`, `vec_45`,
  `vec_46`, `vec_47`, `vec_51`, `vec_54`, `vec_55`, `vec_56`, `vec_57`, `vec_58`, `vec_85`, `vec_60`, `vec_62`,
  `vec_66`, `vec_68`, `vec_69`, `vec_71`, `vec_73`, `vec_78`, `vec_81`, `vec_82`: Open. No fault at this rule itself,
  killed by its named test, was recorded. Nearby faults and existing cases were not treated as evidence.
- `http_key_injective`: Open. The model's key contains the method. The shipped key leaves it out on purpose, because a GET
  and a certified HEAD share an entry, and adds host, scheme, protocol, tenant and principal. Dropping the path or the
  query alone fails `tests/web/pure/w7_cache_ratelimit_pure_test.aln`. Dropping the values of the Vary headers does not.

## `web/AlienWebWave8Safety.lean`

This file isn't ready to delete. It has 294 public theorems: 53 covered, three covered in part, 61 with a reason
instead, and 177 open. The real admin adapter calls `admin-plan-check` and `admin-plan-finish`, and so do the probes;
`admin-plan-write` is only the convenience surface that pure tests exercise, and sidecar registration is reached
through exported wrappers without a library caller. The grammar and 65,536-byte patch limit are stale, compound login
and actor states survived exact faults, and no test replays the 44 vectors.

Each covered row has a probe, as described for Wave 6.

`cross_region_move_full_update` is meant for the patch before its budget: when one update of the container is too
large, the code answers with a resync, which the model has in `budgetPatch`. `tombstone_refuses_reserve` is meant for
a tombstone that hasn't expired.

- `structural_ids_exact`, `cross_region_move_full_update`, `respawn_fresh_channel`, `wrong_inst_no_effect`,
  `ev_seq_exact`, `aid_idempotent`: Covered. `tests/mvc/mvc_w8_live_pure_test.aln` fails for each of these faults
  alone: app-id-lv, event-behind, g-live-event-cache, g-live-event-inst, g-live-event-seq, g-live-move,
  keyed-no-prefix, r3-channel-const.
- `anon_never_blocks_auth`: Covered. `tests/mvc/mvc_w8_live_acr_test.aln` fails for this fault: r3-anon-users.
- `attach_ahead_resyncs`: Covered. `tests/mvc/mvc_w8_foundations_test.aln` fails for this fault: g-lane-attach-ahead.
- `begin_never_overwrites_foreign`: Covered. `tests/mvc/mvc_w8_auth_acr_test.aln` fails for each of these faults
  alone: overwrite-foreign, refused-begin-writes.
- `expired_rejected`, `stepup_marker_bound`, `commit_pins_authority`, `cursor_fair`: Covered.
  `tests/mvc/mvc_w8_auth_acr_test.aln` fails for each of these faults alone: absent-ok, g-dirty-cursor,
  r3-fresh-epoch, r3-fresh-exp, r3-fresh-level, r3-fresh-uid, r3-pin-epoch-copy, r3-pin-slot-neighbour, r4-pin-assert,
  r4-pin-margin, r4-pin-marker, rev-consume-expired, slot-no-sid.
- `totp_no_replay`, `counter_anti_clone`, `a1_excludes_regressed`, `table_two_needs_pair`, `stepup_never_oidc`,
  `signup_require_mfa`, `second_factor_independent`, `same_credential_never_completes`, `rotation_after_revoke_401`:
  Covered. `tests/mvc/mvc_w8_auth_pure_test.aln` fails for each of these faults alone: 8a-a1-regressed,
  8a-count-equal, 8a-pair-same-cred, 8a-stepup-oidc, 8a-totp-replay, pair-class, pair-first, pair-uv, r3-pair-level2,
  rotate-revoked, second-regressed, signup-mfa, stepup-any. `tests/mvc/mvc_w8_auth_acr_test.aln` fails for this fault:
  count-kept.
- `edit_touches_only_edit_cols`, `foreign_fields_rejected`, `framework_fields_exempt`,
  `write_pins_version_and_tenant`, `asserts_first`, `gate_fail_closed`, `out_of_scope_404_first`,
  `missing_if_match_428`, `if_star_rejected`, `stale_if_match_412`, `audit_read_scoped`,
  `tenant_list_reads_scope_only`, `keyset_complete`: Covered. `tests/mvc/mvc_w8_admin_pure_test.aln` fails for each of
  these faults alone: 8d-428, 8d-gate-role, 8d-gate-verified, 8d-scope-check, 8d-stale, 8d-tenant-pin,
  8d-unknown-field, g-ad-assert-order, g-ad-audit-scope, g-ad-cursor, g-ad-framework, g-ad-if-star2, g-ad-list-scope,
  r3-version-pin, r4-gate-none, rev-admin-delete-order, rev-admin-merge, scope-ok-none.
- `noop_edit_commits_nothing`: Covered in part. `tests/mvc/mvc_w8_admin_pure_test.aln` fails for this fault: 8d-noop.
  The content of every row and of the log stays, and the answer is that of no change. Not checked: that nothing is
  committed. The theorem speaks of the list of commits, and a commit that writes a row again with the same content
  passes the probe.
- `unsafe_cross_origin_refused`, `no_https_to_http`, `retry_only_idempotent`, `attempts_bounded`,
  `tls_failure_not_retried`, `redirects_bounded`, `open_rejects_until_cooldown`, `op_applied_once`, `scope_cap_holds`,
  `tombstone_refuses_reserve`, `free_dup_reacked`, `retire_replayed`: Covered.
  `tests/web/pure/w8_client_pure_test.aln` fails for each of these faults alone: 8c-cross-unsafe, 8c-max,
  8c-retry-method, completed, downgrade, o-retry-budget, o-retry-tls, op-twice, op-twice-wedged, r3-open-early,
  retire-again, scope-cap, tomb.
- `stale_outcome_ignored`: Covered. `tests/web/pure/w8_client_pure_test.aln` fails for this fault: r4-stale-ho.
  `tests/web/pure/web_domain_test.aln` fails for this fault: 8b-stale-gen.
- `stale_lease_ignored`: Covered. `tests/web/pure/w8_client_pure_test.aln` fails for each of these faults alone:
  hop-current, lease-gen.
- `output_cap`, `trailing_rejected`: Covered. `tests/web/pure/w8_brotli_pure_test.aln` fails for each of these faults
  alone: 8r-trailing, g-br-output.
- `finish_once`, `chained_digest_chunking`: Covered. `tests/web/pure/w8_compress_stream_pure_test.aln` fails for each
  of these faults alone: g-cs-digest-chunk, r3-finish.
- `live_witness_diff`, `live_witness_resync`, `live_witness_move`, `live_witness_attrs`, `live_witness_delivers`,
  `live_witness_retire`, `live_witness_fence`, `live_witness_replay`, `live_witness_attach`, `live_witness_registry`,
  `live_witness_anon`, `live_witness_credits`, `live_witness_timing`, `live_witness_event`, `live_witness_lost_publish`,
  `live_witness_lane`: Reason. Model witnesses. They show that hypotheses aren't empty; they don't add a shipped
  guarantee beyond the rule rows.
- `store_inv_preserved`: Reason. A used step of the auth store proof.
- `auth_witness_consume`, `auth_witness_aba`, `auth_witness_foreign`, `auth_witness_finish`, `auth_witness_pending`,
  `auth_witness_oidc`, `auth_witness_totp`, `auth_witness_mfa_trace`, `auth_witness_locked`, `auth_witness_retry`,
  `auth_witness_recovery`, `auth_witness_assert`, `auth_witness_complete`, `auth_witness_table`,
  `auth_witness_rotation`, `auth_witness_commit`, `auth_witness_stepup`, `auth_witness_priv`: Reason. Model witnesses
  for auth, not additional shipped rules.
- `admin_witness_gate`, `admin_witness_write`, `admin_witness_statuses`, `admin_witness_audit`,
  `admin_witness_noninterference`, `admin_witness_fields`, `admin_witness_noop`, `admin_witness_reads`: Reason. Model
  witnesses for admin.
- `client_witness_dial`, `client_witness_redirect`, `client_witness_retry`, `client_witness_too_large`,
  `client_witness_breaker`, `client_witness_gate`, `client_witness_redirect_refused`, `step_progress`,
  `fuel_sufficient`, `decode_matches_relation`: Reason. Client witnesses, plus two used Brotli proof steps
  (step_progress, decode_matches_relation) and one model-only fuel-termination lemma (fuel_sufficient), which no other
  theorem uses.
- `brotli_witness_ok`, `brotli_witness_faults`, `brotli_witness_valid_through`, `brotli_witness_stream`,
  `brotli_witness_sidecar`, `brotli_witness_digest`, `brotli_witness_chunks`, `brotli_witness_finish`: Reason. Brotli
  and sidecar model witnesses.
- `frag_tags_closed`: Open. The shipped grammar allows more tags than the list in the model, for example h3 and br.
  Tests and a probe show that script is refused.
- `stale_done_ignored`: Covered in part. The theorem says that the whole entry of the session stays when a report
  comes for another generation or for a call that isn't outstanding. The probes and
  `tests/mvc/mvc_w8_live_acr_test.aln` see that the open call stays open. Not checked: the other fields.
- `limits_first`: Covered in part. An output limit above 64 MiB, a window out of its range, and too many empty blocks
  or table entries are refused before anything is read, and `tests/web/pure/w8_brotli_pure_test.aln` fails without the
  check. Not checked: an input over 2^30 bytes.
- `framework_attr_in_schema`: Open. The model names eight wrapper tags. The shipped code also takes an event attribute
  on other wrappers, for example on a region that is a ul. A probe shows that a div in a slot body can't have one.
- `dropped_body_drops_body_headers`: Open. A redirect that drops a body drops the eight headers that describe it, and
  a probe and `tests/web/pure/w8_client_pure_test.aln` show that. The theorem also speaks of a request that never had
  a body. A GET with a Content-Type keeps it after a 302 to the same origin.
- `empty_push_noop`, `oversize_push_refused`: Open. The theorems are for every state. A finished stream answers both
  pushes with "finished", not with an empty result and "chunk-too-large". On a stream that isn't finished both hold,
  which probes and `tests/web/pure/w8_compress_stream_pure_test.aln` show.
- `attr_url_sink_ok`, `attr_never_reserved`, `children_canonical`, `patch_bounded`: Open. The model isn't true of the
  shipped code as written. Shipped URLs also allow forms such as mailto and relative dot paths, a div may sit under ul,
  and the patch limit is 262,144 bytes rather than 65,536. The tests do pin the shipped grammar and limits, including a
  div in a table or select, but they can't cover these narrower statements.
- `fence_timeout_not_retired`, `fence_joins_retirement`, `registry_inv_preserved`, `forward_fail_rolls_back`,
  `expired_call_no_effect`, `tick_not_starved`: Open. Removing the quiescence half of settlement, the expired-command
  gate, forward rollback, or the in-flight cap survived `mvc_w8_live_acr_test.aln`, and no test isolates the whole
  registry invariant or tick progress in the stated state.
- `delivery_requires_active_record`, `stream_revoke_quiesces`, `core_mailbox_bounded`, `lane_mailbox_bounded`,
  `lane_ack_recovers`, `inflight_covers_queue`, `session_mailbox_bounded`: Open. Attach binding alone is redundant with
  mint binding and grant retirement, while the mailbox rows only have configuration-estimate faults, not a full mailbox
  in the stated state. A stale lane probe also survived, and queued calls aren't isolated from the surviving in-flight
  cap.
- `unbound_child_exits`, `unknown_outcome_never_replayed`, `unknown_body_frozen`, `failed_commit_no_change`,
  `commit_err_keeps_session`, `lost_publish_repaired`: Open. The unbound-child timeout, browser queue behaviour, failed
  or erroneous commit state, and lost-publish sweep aren't shown in their exact states. New text checks do catch a
  changed frozen-body or unknown-outcome script, but text isn't a browser run, and removing the resync sweep survived
  the live suite.
- `chal_count_exact`, `locked_not_evaluated`, `charge_before_eval`, `evals_bounded_by_gcra`,
  `oidc_bad_callback_no_consume`, `oidc_expired_no_exchange`, `oidc_intent_bound`, `oidc_link_pinned_at_commit`,
  `paths_use_table`, `anon_oidc_no_early_uid`, `one_rotation_per_request`, `sensitive_needs_assurance_two`,
  `dirty_clear_generation_specific`: Open. These are compound flow rows. The suites reach nearby wrong-code, OIDC,
  rotation and dirty states, but no fault isolates every no-consume, intent, commit-pin, table-use, one-rotation,
  assurance, or generation-specific clear condition in its exact state; clearing another dirty generation survived.
- `cross_origin_invariant`, `every_dial_validated`, `every_dial_admitted`, `breaker_inv_preserved`: Open. These are
  whole-trace rows. Pure tests check redirect sanitising and every DNS answer, and live tests reach dials, but no trace
  test proves that each dial kept its admission lease and validated address together.
- `vec_1`, `vec_2`, `vec_3`, `vec_4`, `vec_5`, `vec_6`, `vec_7`, `vec_8`, `vec_9`, `vec_10`, `vec_11`, `vec_12`,
  `vec_13`, `vec_14`, `vec_15`, `vec_16`, `vec_17`, `vec_18`, `vec_19`, `vec_20`, `vec_21`, `vec_22`, `vec_23`,
  `vec_24`, `vec_25`, `vec_26`, `vec_27`, `vec_28`, `vec_29`, `vec_30`, `vec_31`, `vec_32`, `vec_33`, `vec_34`,
  `vec_35`, `vec_36`, `vec_37`, `vec_38`, `vec_39`, `vec_40`, `vec_41`, `vec_42`, `vec_43`, `vec_44`: Open. These 44
  generated vectors come from `tests/web/w8_vectors.sexp`, and no tree test replays that file on shipped code. Nearby
  rule tests don't make the vectors themselves covered, especially where the model grammar and limits are stale.
- `writer_scan_bounded`: Open. Replayed frames were not charged by a surviving fault.
- `control_coalesced`: Open. Sending the revoked notice again on every settle survived.
- `replay_within_credits`: Open. Replayed frames were not charged by a surviving fault.
- `mint_live_anchors`: Open. Minting without re-anchoring the channel survived.
- `sweep_pinned`: Open. Deleting expired challenges without pins, and switching the sweep off, both survived.
- `recovery_dead_without_factor`: Open. No test posts factor removal in the stated state.
- `registration_binds_raw_id`: Open. Storing counter 0 in register-commit survived.
- `oidc_binds_before_exchange`: Open. Skipping expiry or consumption before exchange survived.
- `completion_pins_verified_epoch`: Open. Using the current epoch for a pending login survived.
- `revoke_atomic`: Open. Leaving a marker or pending row behind was not isolated.
- `priv_change_dirty_fails_closed`: Open. Clearing dirty without raising the epoch was not isolated.
- `dirty_repaired_by_maintenance`: Open. Clearing dirty without raising the epoch was not isolated.
- `default_role_only_if_absent`: Open. Installing a plausible wrong role, and dropping the absence pin, survived.
- `set_role_pinned`: Open. Dropping the operator role pin survived.
- `set_role_refused_if_revoked`: Open. Dropping operator pins survived.
- `set_role_obligation_durable`: Open. Omitting the dirty generation survived.
- `wire_sends_bounded`: Open. The bounded helper has no caller, and live resend and no-reuse faults were not isolated
  here.
- `probe_released_on_expiry`: Open. The pure tick is tested, but removing both gate uses survived.
- `distance_ring_stream_wide`: Open. Resetting the ring after metadata or uncompressed blocks survived.
- `work_bounded`: Open. Doubling either work-budget coefficient survived.
- `sidecar_admission_sound`: Open. Removing the digest check survived; the CRC check is independently caught, so the
  checks are not mutually redundant.
- `sidecar_served_matches_identity`: Open. Removing the manifest digest key survived.
- `diff_ops_wellformed`, `attr_no_event_handler`, `diff_applies`, `diff_dom_equiv`, `no_replacement_while_retiring`,
  `retired_never_delivers`, `batch_fits_keeping_up`, `revoke_window_separate`, `attach_inactive_refused`,
  `generic_mint_refuses_live`, `no_aba_after_rebegin`, `pinned_delete_once`, `consume_binds_session`,
  `totp_step_strictly_increases`, `totp_gen_stable`, `totp_retry_fenced`, `recovery_retry_fenced`,
  `refund_first_try_only`, `retry_keeps_charge`, `recovery_single_use`, `recovery_at_most_ten`,
  `assertion_binds_rp_origin`, `counter_regression_flagged`, `pending_survives_wrong_code`,
  `password_stepup_is_level_one`, `regressed_needs_other_class`, `login_completion_rotates`, `writer_rejects_expired`,
  `rotation_requires_unrevoked`, `rotation_single_winner`, `sid_fence`, `priv_change_epoch_and_cookie`,
  `priv_change_keeps_writer_role`, `set_role_atomic`, `project_excludes_secrets`, `response_noninterference`,
  `validation_edit_only`, `mutations_seq_pk_only`, `seq_pk_never_reused`, `stale_version_412`, `expired_marker_403`,
  `error_mapping_exact`, `operator_revoked_403`, `audit_append_only`, `committed_iff_audited`, `too_large_not_retried`,
  `reservation_held_until_dequeue`, `wedged_permits_kept`, `cancel_unknown_tombstoned`, `reserve_handoff`,
  `cancel_acked`, `wedged_free_retires`, `wedged_counted_until_exit`, `reserve_timeout_cancels`, `caller_hands_off`,
  `worker_waits_free_ack`, `aux_bounded`, `aux_checked_before_alloc`, `window_checked_first`, `first_fault_wins`,
  `output_overflow_detected`, `stream_requires_public_and_floor`, `chunk_protocol_valid`, `sidecar_size_bound`,
  `generation_complete`, `variant_keeps_policy_headers`: Open. Not every part is shown by a fault at this rule itself,
  with a premise-meeting input that makes the statement false and fails its named test. Some have evidence for a part;
  nearby faults and existing cases aren't complete evidence.

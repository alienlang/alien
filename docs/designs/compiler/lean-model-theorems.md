# Theorems of the handwritten models that may go

This lists every public theorem of the six handwritten models that [the remediation
design](lean-coupling-remediation-design.md) calls ready to delete, with what checks the same thing on the shipped
code. For each group a fault was planted in the shipped source, and the named test failed.
A theorem that says something about the model only, or that is a step of a proof, is dropped with the model, and the
reason stands beside it.

The other models stay until somebody has gone through them in the same way. Their records name what is still open.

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

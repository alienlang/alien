#ifndef ALIEN_ML_RT_DIST_ONESHOT_PTX_H
#define ALIEN_ML_RT_DIST_ONESHOT_PTX_H

/* rt_dist_oneshot_ptx.h -- device side of the C4 one-shot small-message all-reduce (rt_dist_oneshot.h).
 * Kept in its own header (no daemon dependencies) so the out-of-daemon microbenchmark runs the exact
 * production kernels.
 *
 * One kernel launch = one all-reduce over a channel of W ranks. Every rank owns a REGION
 *   data:  [parity 0..1][writer rank 0..W-1][slot bytes]
 *   flags: at region + foff, u64 flag[parity][writer 0..7][block 0..63]
 * Writers store their payload at slot `rank` of every write target (p_w0..p_w7, p_nw of them), then one
 * u64 flag per target and block; readers spin on the flags of their read region (p_rbase) and reduce the
 * W slots (their own contribution comes straight from p_in) in fixed rank order 0..W-1.
 *   - P2P push (CUDA IPC): the write targets are the W-1 peers' regions in their device memory (posted
 *     PCIe writes); p_rbase is this rank's own region, so polling never crosses PCIe.
 *   - Host: one shared host-pinned region (POSIX shm, registered DEVICEMAP|PORTABLE) is both the single
 *     write target and the read region.
 *
 * Epoch protocol (one channel-wide epoch per op). The control block p_ctl (device memory, this rank only)
 * holds {u64 epoch, u32 done, u32 poison}. Thread 0 of every block reads the epoch at kernel start; the
 * last block to finish (atomic done counter) advances it, so every block of one launch uses the same
 * epoch whatever the block count, and launches on the channel are serialized by the capturing stream.
 * Flags carry the epoch value itself (u64, starts at 1, no wrap): stale flags of earlier ops never match.
 * Data and flags are double-buffered by parity = epoch & 1. Why that is enough (write-after-read):
 * a peer p can write op k+2's payload into the parity buffer of op k only after its op k+1 kernel
 * completed, which needed this rank's op k+1 flags (every block waits for every rank), which this rank
 * posts only from its op k+1 kernel, i.e. after its op k kernel (the last reader of op k's buffer)
 * completed in stream order. So a peer is at most one op ahead and then writes the OTHER parity. The same
 * argument covers the flags (a one-ahead peer writes flag[parity of k+1]) and different block counts
 * per op (flags are per block index but tagged with the channel epoch).
 *
 * Bounded spin (no SM ever spins forever). Every spin polls, every 16 flag polls, (1) the host-written
 * abort word p_hctl[0] (host-mapped), (2) the channel poison word, (3) a %globaltimer deadline of p_tmo
 * ns from the start of the wait. On any of them the block writes the error word p_hctl[1] (1 = host
 * abort, 2 = device deadline; 3 = channel poisoned is never written over the first error, which every
 * poisoning block stores before the poison word) and the poison word, SKIPS its reduction (its part
 * of the output is untouched) and exits. A launch on a poisoned channel exits at once.
 *
 * Publish-then-leave (persist-dist C4 review A CRITICAL-1 / CRITICAL-2). A rank posts its payload and flags BEFORE it
 * waits and never retracts them, so a late peer can complete a collective a failed rank already gave up on. Two rules
 * keep that from ever yielding a wrong OK: (1) thread 0 of block 0 loads the host abort word in the prologue and block 0
 * never posts a flag when it is set (a peer's launch needs every block's flags, so its whole launch then fails) (the host raises it before aborting any communicator, so a launch queued behind an aborted NCCL
 * op never publishes stale data); (2) every single-group graph with one-shot collectives ends with a one-shot barrier
 * (a launch with n = 0, rt_dist_graph_pre_end) and multi-group graphs end with a commit exchange: a failed rank's
 * channel is poisoned (or its abort word raised), so it never joins, and every peer that completed with its earlier
 * data fails that final step within the group timeout.
 *
 * Host progress words (persist-dist C4 coordinator: one-shot collectives carry no replay marks). Thread 0 of block 0
 * stores "entered" = epoch at p_hctl + 64 once the launch passed its poison check, and the last block stores
 * "done" = epoch at p_hctl + 72 after advancing the channel epoch (both relaxed.sys stores to host-mapped memory).
 * entered > done means a one-shot kernel of this channel is running: the replay wait clocks the group timeout from
 * the moment it first sees that state with a given entered value, exactly like a leading replay mark.
 *
 * Memory ordering: payload stores (all threads) -> bar.sync -> thread 0: fence.sc.sys, then relaxed.sys
 * flag stores (cumulativity through the barrier); readers: ld.acquire.sys flag polls (threads t < W) ->
 * bar.sync -> ld.volatile payload loads (never served from a stale L1/L2 line).
 *
 * Arithmetic: f32 sum = rank-order add.rn.f32 starting from rank 0's value (all ranks bit-identical);
 * bf16 sum accumulates in f32 with ONE final cvt.rn (round to nearest even); max is order-independent
 * (bit-identical to NCCL). In place (p_out == p_in) is fine: each thread reads its elements before
 * writing them. p_vec = 1 enables 16-byte vectors (in, out, slot and byte count 16-aligned), otherwise
 * everything takes the scalar path; the choice never depends on anything the peers do not also see
 * (the host passes vec from the agreed slot layout and this rank's pointers only change speed).
 *
 * Params: in, out, rbase, w0..w7, ctl, hctl, n (elements), slot (bytes), foff, tmo (ns),
 *         rank, W, nw, op (0 sum, 2 max), vec. Block size 256; grid <= 64. 0 stack, 0 spills. */

#define RT_OS_STR2(x) #x
#define RT_OS_STR(x) RT_OS_STR2(x)
#define RT_OS_MAXB 64u
#define RT_OS_FLAG_BYTES (2u * 8u * RT_OS_MAXB * 8u) /* [parity][writer 0..7][block 0..63] u64 */

/* Predicated store of the v4 payload to target d at offset %rd30 (relative to the target's region). */
#define RT_OS_WV(D) \
    "  @%pw" #D " add.u64 %rd31, %w" #D ", %rd30;\n" \
    "  @%pw" #D " st.global.v4.u32 [%rd31], {%v0, %v1, %v2, %v3};\n"
#define RT_OS_WS(D, ST) \
    "  @%pw" #D " add.u64 %rd31, %w" #D ", %rd30;\n" \
    "  @%pw" #D " " ST " [%rd31], %r30;\n"
#define RT_OS_WF(D) \
    "  @%pw" #D " add.u64 %rd31, %w" #D ", %rd30;\n" \
    "  @%pw" #D " st.relaxed.sys.global.u64 [%rd31], %rd9;\n"

/* Address of rank %r20's element block at byte offset %rd30: own input or slot (parity, q) of rbase.
 * Leaves the address in %rd31 and the predicate %p6 = own. */
#define RT_OS_QADDR \
    "  setp.eq.u32 %p6, %r20, %r0;\n" \
    "  @%p6 add.u64 %rd31, %rd0, %rd30;\n" \
    "  @!%p6 cvt.u64.u32 %rd32, %r20;\n" \
    "  @!%p6 mul.lo.u64 %rd32, %rd32, %rd6;\n" \
    "  @!%p6 add.u64 %rd32, %rd32, %rd11;\n" \
    "  @!%p6 add.u64 %rd32, %rd32, %rd30;\n" \
    "  @!%p6 add.u64 %rd31, %rd2, %rd32;\n"

/* Vector reduce bodies: %v0..%v3 = 16 bytes of rank %r20; accumulators %f0..%f7. */
#define RT_OS_F32_INIT \
    "  mov.b32 %f0, %v0;\n  mov.b32 %f1, %v1;\n  mov.b32 %f2, %v2;\n  mov.b32 %f3, %v3;\n"
#define RT_OS_F32_ACC \
    "  mov.b32 %f8, %v0;\n  mov.b32 %f9, %v1;\n  mov.b32 %f10, %v2;\n  mov.b32 %f11, %v3;\n" \
    "  @%p7 max.f32 %f0, %f0, %f8;\n  @%p7 max.f32 %f1, %f1, %f9;\n" \
    "  @%p7 max.f32 %f2, %f2, %f10;\n  @%p7 max.f32 %f3, %f3, %f11;\n" \
    "  @!%p7 add.rn.f32 %f0, %f0, %f8;\n  @!%p7 add.rn.f32 %f1, %f1, %f9;\n" \
    "  @!%p7 add.rn.f32 %f2, %f2, %f10;\n  @!%p7 add.rn.f32 %f3, %f3, %f11;\n"
#define RT_OS_F32_FIN \
    "  mov.b32 %v0, %f0;\n  mov.b32 %v1, %f1;\n  mov.b32 %v2, %f2;\n  mov.b32 %v3, %f3;\n"
#define RT_OS_BF_UNPACK(V, LO, HI) \
    "  shl.b32 %r31, " V ", 16;\n  mov.b32 " LO ", %r31;\n" \
    "  and.b32 %r31, " V ", -65536;\n  mov.b32 " HI ", %r31;\n"
#define RT_OS_BF16_INIT \
    RT_OS_BF_UNPACK("%v0", "%f0", "%f1") RT_OS_BF_UNPACK("%v1", "%f2", "%f3") \
    RT_OS_BF_UNPACK("%v2", "%f4", "%f5") RT_OS_BF_UNPACK("%v3", "%f6", "%f7")
#define RT_OS_BF_ACC2(V, A, B) \
    RT_OS_BF_UNPACK(V, "%f8", "%f9") \
    "  @%p7 max.f32 " A ", " A ", %f8;\n  @%p7 max.f32 " B ", " B ", %f9;\n" \
    "  @!%p7 add.rn.f32 " A ", " A ", %f8;\n  @!%p7 add.rn.f32 " B ", " B ", %f9;\n"
#define RT_OS_BF16_ACC \
    RT_OS_BF_ACC2("%v0", "%f0", "%f1") RT_OS_BF_ACC2("%v1", "%f2", "%f3") \
    RT_OS_BF_ACC2("%v2", "%f4", "%f5") RT_OS_BF_ACC2("%v3", "%f6", "%f7")
#define RT_OS_BF16_FIN \
    "  cvt.rn.bf16x2.f32 %v0, %f1, %f0;\n  cvt.rn.bf16x2.f32 %v1, %f3, %f2;\n" \
    "  cvt.rn.bf16x2.f32 %v2, %f5, %f4;\n  cvt.rn.bf16x2.f32 %v3, %f7, %f6;\n"

/* Scalar element bodies (%r30 = the raw element of rank %r20; accumulator %f0). */
#define RT_OS_F32_SINIT "  mov.b32 %f0, %r30;\n"
#define RT_OS_F32_SACC \
    "  mov.b32 %f8, %r30;\n  @%p7 max.f32 %f0, %f0, %f8;\n  @!%p7 add.rn.f32 %f0, %f0, %f8;\n"
#define RT_OS_F32_SFIN "  mov.b32 %r30, %f0;\n"
#define RT_OS_BF16_SINIT "  shl.b32 %r31, %r30, 16;\n  mov.b32 %f0, %r31;\n"
#define RT_OS_BF16_SACC \
    "  shl.b32 %r31, %r30, 16;\n  mov.b32 %f8, %r31;\n" \
    "  @%p7 max.f32 %f0, %f0, %f8;\n  @!%p7 add.rn.f32 %f0, %f0, %f8;\n"
#define RT_OS_BF16_SFIN "  cvt.rn.bf16x2.f32 %r30, %f0, %f0;\n  and.b32 %r30, %r30, 65535;\n"

#define RT_OS_KERNEL(NAME, ESH, PER16, SLD, SLDV, SST, VINIT, VACC, VFIN, SINIT, SACC, SFIN) \
    ".visible .entry " NAME "(\n" \
    "  .param .u64 p_in, .param .u64 p_out, .param .u64 p_rbase,\n" \
    "  .param .u64 p_w0, .param .u64 p_w1, .param .u64 p_w2, .param .u64 p_w3,\n" \
    "  .param .u64 p_w4, .param .u64 p_w5, .param .u64 p_w6, .param .u64 p_w7,\n" \
    "  .param .u64 p_ctl, .param .u64 p_hctl, .param .u64 p_n, .param .u64 p_slot,\n" \
    "  .param .u64 p_foff, .param .u64 p_tmo,\n" \
    "  .param .u32 p_rank, .param .u32 p_W, .param .u32 p_nw, .param .u32 p_op, .param .u32 p_vec\n" \
    ") {\n" \
    "  .reg .pred %p<8>;\n" \
    "  .reg .pred %pw<8>;\n" \
    "  .reg .b32 %r<32>;\n" \
    "  .reg .b64 %rd<40>;\n" \
    "  .reg .b64 %w<8>;\n" \
    "  .reg .b32 %v<4>;\n" \
    "  .reg .f32 %f<12>;\n" \
    "  .shared .align 8 .b64 s_ep;\n" \
    "  .shared .align 4 .b32 s_bad;\n" \
    "  ld.param.u64 %rd0, [p_in];\n" \
    "  ld.param.u64 %rd1, [p_out];\n" \
    "  ld.param.u64 %rd2, [p_rbase];\n" \
    "  ld.param.u64 %rd3, [p_ctl];\n" \
    "  ld.param.u64 %rd4, [p_hctl];\n" \
    "  ld.param.u64 %rd5, [p_n];\n" \
    "  ld.param.u64 %rd6, [p_slot];\n" \
    "  ld.param.u64 %rd7, [p_foff];\n" \
    "  ld.param.u64 %rd8, [p_tmo];\n" \
    "  ld.param.u32 %r0, [p_rank];\n" \
    "  ld.param.u32 %r1, [p_W];\n" \
    "  ld.param.u32 %r2, [p_nw];\n" \
    "  ld.param.u32 %r3, [p_op];\n" \
    "  ld.param.u32 %r4, [p_vec];\n" \
    "  mov.u32 %r5, %tid.x;\n" \
    "  mov.u32 %r6, %ctaid.x;\n" \
    "  mov.u32 %r7, %nctaid.x;\n" \
    "  mov.u32 %r8, %ntid.x;\n" \
    "  setp.eq.u32 %p7, %r3, 2;\n" \
    /* prologue: thread 0 reads poison + epoch, broadcasts through shared memory */ \
    "  setp.ne.u32 %p0, %r5, 0;\n" \
    "  @%p0 bra L_PRO;\n" \
    "  ld.relaxed.gpu.global.u32 %r9, [%rd3+12];\n" \
    "  ld.relaxed.gpu.global.u64 %rd9, [%rd3];\n" \
    /* host abort word, block 0 only (a host-mapped read per block serializes over this VM's PCIe path: +15 us at 16 \
     * blocks). Enough: a peer's launch completes only with every block's flags of every rank, so block 0 withholding \
     * its flags makes the late peer's whole launch fail even though other blocks published. */ \
    "  mov.u32 %r23, 0;\n" \
    "  setp.eq.u32 %p4, %r6, 0;\n" \
    "  @%p4 ld.relaxed.sys.global.u32 %r23, [%rd4];\n" \
    "  setp.ne.u32 %p1, %r9, 0;\n" \
    "  selp.u32 %r9, 3, 0, %p1;\n" \
    "  st.shared.u32 [s_bad], %r9;\n" \
    "  st.shared.u64 [s_ep], %rd9;\n" \
    "L_PRO:\n" \
    "  bar.sync 0;\n" \
    "  ld.shared.u64 %rd9, [s_ep];\n" \
    "  ld.shared.u32 %r9, [s_bad];\n" \
    "  setp.ne.u32 %p1, %r9, 0;\n" \
    "  @%p1 bra L_FAIL;\n" \
    /* host progress word: thread 0 of block 0 publishes "entered" = epoch (p_hctl + 64, host-mapped) */ \
    "  or.b32 %r22, %r5, %r6;\n" \
    "  setp.ne.u32 %p2, %r22, 0;\n" \
    "  @!%p2 st.relaxed.sys.global.u64 [%rd4+64], %rd9;\n" \
    /* write targets + predicates */ \
    "  ld.param.u64 %w0, [p_w0];\n  ld.param.u64 %w1, [p_w1];\n" \
    "  ld.param.u64 %w2, [p_w2];\n  ld.param.u64 %w3, [p_w3];\n" \
    "  ld.param.u64 %w4, [p_w4];\n  ld.param.u64 %w5, [p_w5];\n" \
    "  ld.param.u64 %w6, [p_w6];\n  ld.param.u64 %w7, [p_w7];\n" \
    "  setp.gt.u32 %pw0, %r2, 0;\n  setp.gt.u32 %pw1, %r2, 1;\n" \
    "  setp.gt.u32 %pw2, %r2, 2;\n  setp.gt.u32 %pw3, %r2, 3;\n" \
    "  setp.gt.u32 %pw4, %r2, 4;\n  setp.gt.u32 %pw5, %r2, 5;\n" \
    "  setp.gt.u32 %pw6, %r2, 6;\n  setp.gt.u32 %pw7, %r2, 7;\n" \
    /* parity base %rd11 = (epoch & 1) * W * slot; my slot offset %rd12 = %rd11 + rank * slot */ \
    "  and.b64 %rd10, %rd9, 1;\n" \
    "  cvt.u64.u32 %rd13, %r1;\n" \
    "  mul.lo.u64 %rd11, %rd13, %rd6;\n" \
    "  mul.lo.u64 %rd11, %rd11, %rd10;\n" \
    "  cvt.u64.u32 %rd13, %r0;\n" \
    "  mul.lo.u64 %rd12, %rd13, %rd6;\n" \
    "  add.u64 %rd12, %rd12, %rd11;\n" \
    /* units: U (%r10) = 16-byte vectors when vec, tail start element (%r11), n (%r12) */ \
    "  cvt.u32.u64 %r12, %rd5;\n" \
    "  shl.b32 %r10, %r12, " ESH ";\n" \
    "  shr.u32 %r10, %r10, 4;\n" \
    "  setp.eq.u32 %p1, %r4, 0;\n" \
    "  @%p1 mov.u32 %r10, 0;\n" \
    "  mul.lo.u32 %r11, %r10, " PER16 ";\n" \
    /* chunk [lo %r13, hi %r14) of this block */ \
    "  add.u32 %r15, %r10, %r7;\n" \
    "  sub.u32 %r15, %r15, 1;\n" \
    "  div.u32 %r15, %r15, %r7;\n" \
    "  mul.lo.u32 %r13, %r15, %r6;\n" \
    "  add.u32 %r14, %r13, %r15;\n" \
    "  min.u32 %r14, %r14, %r10;\n" \
    "  sub.u32 %r16, %r7, 1;\n" \
    "  setp.eq.u32 %p5, %r6, %r16;\n" /* %p5: this block also handles the scalar tail */ \
    /* ---- write phase ---- */ \
    "  add.u32 %r17, %r13, %r5;\n" \
    "L_WV:\n" \
    "  setp.ge.u32 %p1, %r17, %r14;\n" \
    "  @%p1 bra L_WVD;\n" \
    "  mul.wide.u32 %rd14, %r17, 16;\n" \
    "  add.u64 %rd15, %rd0, %rd14;\n" \
    "  ld.global.v4.u32 {%v0, %v1, %v2, %v3}, [%rd15];\n" \
    "  add.u64 %rd30, %rd12, %rd14;\n" \
    RT_OS_WV(0) RT_OS_WV(1) RT_OS_WV(2) RT_OS_WV(3) RT_OS_WV(4) RT_OS_WV(5) RT_OS_WV(6) RT_OS_WV(7) \
    "  add.u32 %r17, %r17, %r8;\n" \
    "  bra L_WV;\n" \
    "L_WVD:\n" \
    "  @!%p5 bra L_WSD;\n" \
    "  add.u32 %r17, %r11, %r5;\n" \
    "L_WS:\n" \
    "  setp.ge.u32 %p1, %r17, %r12;\n" \
    "  @%p1 bra L_WSD;\n" \
    "  mul.wide.u32 %rd14, %r17, " RT_OS_STR(1) ";\n" \
    "  shl.b64 %rd14, %rd14, " ESH ";\n" \
    "  add.u64 %rd15, %rd0, %rd14;\n" \
    "  " SLD " %r30, [%rd15];\n" \
    "  add.u64 %rd30, %rd12, %rd14;\n" \
    RT_OS_WS(0, SST) RT_OS_WS(1, SST) RT_OS_WS(2, SST) RT_OS_WS(3, SST) \
    RT_OS_WS(4, SST) RT_OS_WS(5, SST) RT_OS_WS(6, SST) RT_OS_WS(7, SST) \
    "  add.u32 %r17, %r17, %r8;\n" \
    "  bra L_WS;\n" \
    "L_WSD:\n" \
    "  bar.sync 0;\n" \
    /* ---- flags: thread 0, one per target: flag[parity][rank][block] = epoch ---- */ \
    "  @%p0 bra L_FLD;\n" \
    /* A launch that starts after the host raised the abort word (a failed replay: the host raises it BEFORE any \
     * communicator abort, so every kernel queued behind an aborted NCCL op sees it) never publishes its flags: \
     * its payload may be stale and a late peer must not complete with it. */ \
    "  setp.ne.u32 %p3, %r23, 0;\n" \
    "  @%p3 mov.u32 %r9, 1;\n" \
    "  @%p3 st.shared.u32 [s_bad], %r9;\n" \
    "  @%p3 bra L_WTD;\n" \
    "  fence.sc.sys;\n" \
    "  mul.lo.u64 %rd16, %rd10, 8;\n" \
    "  cvt.u64.u32 %rd17, %r0;\n" \
    "  add.u64 %rd16, %rd16, %rd17;\n" \
    "  mul.lo.u64 %rd16, %rd16, " RT_OS_STR(64) ";\n" \
    "  cvt.u64.u32 %rd17, %r6;\n" \
    "  add.u64 %rd16, %rd16, %rd17;\n" \
    "  shl.b64 %rd16, %rd16, 3;\n" \
    "  add.u64 %rd30, %rd16, %rd7;\n" \
    RT_OS_WF(0) RT_OS_WF(1) RT_OS_WF(2) RT_OS_WF(3) RT_OS_WF(4) RT_OS_WF(5) RT_OS_WF(6) RT_OS_WF(7) \
    "L_FLD:\n" \
    /* ---- bounded wait: threads t < W, t != rank, spin on flag[parity][t][block] of rbase ---- */ \
    "  setp.ge.u32 %p1, %r5, %r1;\n" \
    "  @%p1 bra L_WTD;\n" \
    "  setp.eq.u32 %p1, %r5, %r0;\n" \
    "  @%p1 bra L_WTD;\n" \
    "  mul.lo.u64 %rd16, %rd10, 8;\n" \
    "  cvt.u64.u32 %rd17, %r5;\n" \
    "  add.u64 %rd16, %rd16, %rd17;\n" \
    "  mul.lo.u64 %rd16, %rd16, " RT_OS_STR(64) ";\n" \
    "  cvt.u64.u32 %rd17, %r6;\n" \
    "  add.u64 %rd16, %rd16, %rd17;\n" \
    "  shl.b64 %rd16, %rd16, 3;\n" \
    "  add.u64 %rd16, %rd16, %rd7;\n" \
    "  add.u64 %rd16, %rd2, %rd16;\n" \
    "  mov.u32 %r18, 0;\n" \
    "  mov.u64 %rd18, %globaltimer;\n" \
    "L_SPIN:\n" \
    "  ld.acquire.sys.global.u64 %rd19, [%rd16];\n" \
    "  setp.eq.u64 %p1, %rd19, %rd9;\n" \
    "  @%p1 bra L_WTD;\n" \
    "  add.u32 %r18, %r18, 1;\n" \
    "  and.b32 %r19, %r18, 15;\n" \
    "  setp.ne.u32 %p1, %r19, 0;\n" \
    "  @%p1 bra L_SPIN;\n" \
    "  ld.relaxed.sys.global.u32 %r19, [%rd4];\n" \
    "  setp.ne.u32 %p1, %r19, 0;\n" \
    "  mov.u32 %r9, 1;\n" \
    "  @%p1 bra L_ABS;\n" \
    "  ld.relaxed.gpu.global.u32 %r19, [%rd3+12];\n" \
    "  setp.ne.u32 %p1, %r19, 0;\n" \
    "  mov.u32 %r9, 3;\n" \
    "  @%p1 bra L_ABS;\n" \
    "  mov.u64 %rd20, %globaltimer;\n" \
    "  sub.u64 %rd20, %rd20, %rd18;\n" \
    "  setp.le.u64 %p1, %rd20, %rd8;\n" \
    "  @%p1 bra L_SPIN;\n" \
    "  mov.u32 %r9, 2;\n" \
    "L_ABS:\n" \
    "  st.shared.u32 [s_bad], %r9;\n" \
    "L_WTD:\n" \
    "  bar.sync 0;\n" \
    "  ld.shared.u32 %r9, [s_bad];\n" \
    "  setp.ne.u32 %p1, %r9, 0;\n" \
    "  @%p1 bra L_FAIL;\n" \
    /* ---- reduce: vectors ---- */ \
    "  add.u32 %r17, %r13, %r5;\n" \
    "L_RV:\n" \
    "  setp.ge.u32 %p1, %r17, %r14;\n" \
    "  @%p1 bra L_RVD;\n" \
    "  mul.wide.u32 %rd30, %r17, 16;\n" \
    "  mov.u32 %r20, 0;\n" \
    RT_OS_QADDR \
    "  @%p6 ld.global.v4.u32 {%v0, %v1, %v2, %v3}, [%rd31];\n" \
    "  @!%p6 ld.volatile.global.v4.u32 {%v0, %v1, %v2, %v3}, [%rd31];\n" \
    VINIT \
    "  mov.u32 %r20, 1;\n" \
    "L_RVQ:\n" \
    "  setp.ge.u32 %p1, %r20, %r1;\n" \
    "  @%p1 bra L_RVF;\n" \
    RT_OS_QADDR \
    "  @%p6 ld.global.v4.u32 {%v0, %v1, %v2, %v3}, [%rd31];\n" \
    "  @!%p6 ld.volatile.global.v4.u32 {%v0, %v1, %v2, %v3}, [%rd31];\n" \
    VACC \
    "  add.u32 %r20, %r20, 1;\n" \
    "  bra L_RVQ;\n" \
    "L_RVF:\n" \
    VFIN \
    "  add.u64 %rd31, %rd1, %rd30;\n" \
    "  st.global.v4.u32 [%rd31], {%v0, %v1, %v2, %v3};\n" \
    "  add.u32 %r17, %r17, %r8;\n" \
    "  bra L_RV;\n" \
    "L_RVD:\n" \
    /* ---- reduce: scalar tail (last block) ---- */ \
    "  @!%p5 bra L_RSD;\n" \
    "  add.u32 %r17, %r11, %r5;\n" \
    "L_RS:\n" \
    "  setp.ge.u32 %p1, %r17, %r12;\n" \
    "  @%p1 bra L_RSD;\n" \
    "  mul.wide.u32 %rd30, %r17, 1;\n" \
    "  shl.b64 %rd30, %rd30, " ESH ";\n" \
    "  mov.u32 %r20, 0;\n" \
    RT_OS_QADDR \
    "  @%p6 " SLD " %r30, [%rd31];\n" \
    "  @!%p6 " SLDV " %r30, [%rd31];\n" \
    SINIT \
    "  mov.u32 %r20, 1;\n" \
    "L_RSQ:\n" \
    "  setp.ge.u32 %p1, %r20, %r1;\n" \
    "  @%p1 bra L_RSF;\n" \
    RT_OS_QADDR \
    "  @%p6 " SLD " %r30, [%rd31];\n" \
    "  @!%p6 " SLDV " %r30, [%rd31];\n" \
    SACC \
    "  add.u32 %r20, %r20, 1;\n" \
    "  bra L_RSQ;\n" \
    "L_RSF:\n" \
    SFIN \
    "  add.u64 %rd31, %rd1, %rd30;\n" \
    "  " SST " [%rd31], %r30;\n" \
    "  add.u32 %r17, %r17, %r8;\n" \
    "  bra L_RS;\n" \
    "L_RSD:\n" \
    /* ---- done counter: the last block advances the channel epoch ---- */ \
    "  @%p0 bra L_END;\n" \
    "  atom.relaxed.gpu.global.add.u32 %r21, [%rd3+8], 1;\n" \
    "  add.u32 %r21, %r21, 1;\n" \
    "  setp.ne.u32 %p1, %r21, %r7;\n" \
    "  @%p1 bra L_END;\n" \
    "  st.relaxed.gpu.global.u32 [%rd3+8], 0;\n" \
    "  add.u64 %rd21, %rd9, 1;\n" \
    "  st.relaxed.gpu.global.u64 [%rd3], %rd21;\n" \
    "  st.relaxed.sys.global.u64 [%rd4+72], %rd9;\n" /* host progress word "done" = epoch (p_hctl + 72) */ \
    "  bra L_END;\n" \
    "L_FAIL:\n" \
    "  @%p0 bra L_END;\n" \
    "  setp.eq.u32 %p1, %r9, 3;\n" /* poisoned: keep the first error (written before the poison word) */ \
    "  @!%p1 st.relaxed.sys.global.u32 [%rd4+4], %r9;\n" \
    "  mov.u32 %r21, 1;\n" \
    "  st.relaxed.gpu.global.u32 [%rd3+12], %r21;\n" \
    "L_END:\n" \
    "  ret;\n" \
    "}\n"

static const char RT_OS_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    RT_OS_KERNEL("alien_os_f32", "2", "4", "ld.global.u32", "ld.volatile.global.u32", "st.global.u32",
                 RT_OS_F32_INIT, RT_OS_F32_ACC, RT_OS_F32_FIN, RT_OS_F32_SINIT, RT_OS_F32_SACC, RT_OS_F32_SFIN)
    RT_OS_KERNEL("alien_os_bf16", "1", "8", "ld.global.u16", "ld.volatile.global.u16", "st.global.u16",
                 RT_OS_BF16_INIT, RT_OS_BF16_ACC, RT_OS_BF16_FIN, RT_OS_BF16_SINIT, RT_OS_BF16_SACC, RT_OS_BF16_SFIN);

#endif /* ALIEN_ML_RT_DIST_ONESHOT_PTX_H */

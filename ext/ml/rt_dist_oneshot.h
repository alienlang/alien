#ifndef ALIEN_ML_RT_DIST_ONESHOT_H
#define ALIEN_ML_RT_DIST_ONESHOT_H

/* rt_dist_oneshot.h -- one-shot small-message all-reduce inside CUDA Graphs (persist-dist C4, c4-oneshot).
 *
 * C3's graph-captured verified DIST_ALLREDUCEs replay at the NCCL SHM device floor (18-29 us at 4 B-16 KiB on
 * this 4x A100 PCIe box). A one-shot kernel (every rank publishes its payload, one bounded flag barrier, every
 * rank reduces all W payloads in rank order) replays faster below 64 KiB (out-of-daemon numbers in
 * docs/ML-GUIDE.md "One-Shot Small-Message Allreduce in Graphs"). This file productionizes it as an automatic,
 * thresholded fast path for graph-captured all-reduces of at most ALIEN_ML_DIST_ONESHOT_BYTES (default 65536;
 * 0 disables): f32 / bf16, sum (f32 accumulation, one final rounding) and max, in or out of place. Everything
 * else (mean, other dtypes, larger tensors, eager collectives) stays on NCCL. Device side: rt_dist_oneshot_ptx.h.
 *
 * Transports (ALIEN_ML_DIST_ONESHOT_TRANSPORT=auto|host|p2p|multimem, default auto):
 *  - multimem: NVSwitch-5 hardware multicast (cuMulticastCreate + PTX 8.x multimem.ld_reduce / multimem.red,
 *    Blackwell cc >= 10, default 512 KiB; falling back to p2p or host clamps back to 64 KiB).
 *  - host: one POSIX shm segment per group (created by rank 0, opened by name by every rank, registered
 *    DEVICEMAP|PORTABLE, unlinked once every rank reported its mapping), both write target and read region.
 *  - p2p: push model over CUDA IPC: every rank's region lives in its own device memory, peers write into it
 *    (posted writes) and every rank polls only its own flags. Measured safe after peer death:
 *    the driver keeps an exported allocation alive while it is imported (a SIGKILLed exporter's buffer stays
 *    writable by the importer, no Xid, a fresh process allocating on that GPU sees none of the writes).
 *  - auto = multimem when supported on Blackwell NVSwitch, then p2p (on NVLink Blackwell) or host (PCIe).
 *
 * Negotiation (agreed, never a local decision). Every exchange header (RtFxHdr, outside the device gate) carries
 * this rank's byte threshold (os_bytes), transport capability mask (os_tmask) and host identity (os_host = FNV of
 * boot_id + hostname). rt_fx_exchange folds them into pg->fx_os_bytes (minimum; 0 if any host id differs) and
 * pg->fx_os_tmask (intersection), identically on every rank. At the end of a verified exchange that left
 * fx_graph_ok == 1, fx_os_bytes > 0 and fx_os_tmask != 0 on a group whose channel was never set up, every rank
 * runs rt_os_setup inside that same RPC (never during a capture): (1) a bounded NCCL all-gather of a 256 B
 * record (shm name / IPC handle) on the session stream, (2) open the peers' buffers, (3) a second all-gather of
 * the per-rank success bits. The channel becomes ready only if every rank succeeded, identically everywhere;
 * otherwise every rank cleans up and the group stays on NCCL graphs (reason in INFO / DIST_PG_INFO). A setup
 * failure never fails the user's collective (an exchange timeout aborts the communicator like any NCCL op, so
 * the next collective reports it).
 *
 * Capture (rt_dg_enqueue_allreduce in rt_dist_graph.h). A collective takes the one-shot kernel iff the channel is
 * ready, bytes <= the agreed threshold, dtype f32/bf16 and op sum/max: all functions of agreed state and of the
 * verified record. The kind (0 NCCL, 1 one-shot) is folded into the capture hash, so a divergence fails at
 * CGRAPH_END before any kernel runs. The block count is a pure function of (bytes, transport), identical on every
 * rank (block b waits for every rank's block b).
 *
 * Bounds. Every spin polls the host abort word, the channel poison word and a %globaltimer deadline of the group
 * timeout + 1 s (ALIEN_ML_NCCL_LAUNCH_WAIT_MS for timeout 0). rt_dist_graph_wait polls the error word on every
 * check (and after the stream completes); on host expiry it raises the abort word BEFORE aborting the communicator
 * so the remaining one-shot kernels exit in microseconds (drain time in INFO dist_oneshot_drain_us). A channel
 * error poisons the channel for good: the group is aborted and must be destroyed and re-created.
 *
 * Teardown (rt_dist_close_group -> rt_os_close): the abort word is raised, then the buffers are released only when
 * the session stream and every comm lane are idle and the session is not poisoned (cuMemFree / unregister /
 * IPC close can synchronize the device); otherwise the channel is parked and reaped later (leaked at shutdown
 * if never idle). Zero /dev/shm residue: the segment name is unlinked at the end of setup. */

#include <sys/mman.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <poll.h>
#include <fcntl.h>
#include <errno.h>
#include "rt_dist_oneshot_ptx.h"
#include "rt_dist_twoshot_ptx.h"

/* NVSwitch-5 direct PTX 8.x multimem in-network AllReduce (sm_100+ / sm_103+). */
static const char RT_MM_PTX[] =
    ".version 8.5\n"
    ".target sm_90\n"
    ".address_size 64\n"
    "\n"
    ".visible .entry alien_mm_barrier(\n"
    "  .param .u64 p_uc, .param .u64 p_mc,\n"
    "  .param .u64 p_ctl, .param .u64 p_hctl,\n"
    "  .param .u64 p_foff, .param .u64 p_tmo, .param .u32 p_W\n"
    ")\n"
    ".maxntid 32, 1, 1\n"
    "{\n"
    "  .reg .pred %p<4>;\n"
    "  .reg .b32 %r<8>;\n"
    "  .reg .b64 %rd<16>;\n"
    "  mov.u32 %r0, %tid.x;\n"
    "  setp.ne.u32 %p0, %r0, 0;\n"
    "  @%p0 bra L_B_END;\n"
    "  ld.param.u64 %rd0, [p_uc];\n"
    "  ld.param.u64 %rd1, [p_mc];\n"
    "  ld.param.u64 %rd2, [p_ctl];\n"
    "  ld.param.u64 %rd3, [p_hctl];\n"
    "  ld.param.u64 %rd4, [p_foff];\n"
    "  ld.param.u64 %rd5, [p_tmo];\n"
    "  ld.param.u32 %r1, [p_W];\n"
    "  ld.relaxed.sys.global.u32 %r3, [%rd3];\n"
    "  ld.relaxed.gpu.global.u32 %r2, [%rd2+12];\n"
    "  ld.relaxed.gpu.global.u64 %rd6, [%rd2];\n"
    "  setp.ne.u32 %p1, %r2, 0;\n"
    "  @%p1 bra L_B_END;\n"
    "  setp.ne.u32 %p1, %r3, 0;\n"
    "  mov.u32 %r2, 1;\n"
    "  @%p1 bra L_B_FAIL;\n"
    "  st.relaxed.sys.global.u64 [%rd3+64], %rd6;\n"
    "  and.b64 %rd7, %rd6, 1;\n"
    "  shl.b64 %rd7, %rd7, 9;\n"
    "  add.u64 %rd7, %rd4, %rd7;\n"
    "  add.u64 %rd8, %rd0, %rd7;\n"
    "  add.u64 %rd9, %rd1, %rd7;\n"
    "  cvt.u64.u32 %rd10, %r1;\n"
    "  multimem.red.release.sys.global.add.u64 [%rd9], 1;\n"
    "  mov.u32 %r4, 0;\n"
    "  mov.u64 %rd11, %globaltimer;\n"
    "L_B_SPIN:\n"
    "  ld.acquire.sys.global.u64 %rd12, [%rd8];\n"
    "  setp.ge.u64 %p1, %rd12, %rd10;\n"
    "  @%p1 bra L_B_OK;\n"
    "  add.u32 %r4, %r4, 1;\n"
    "  and.b32 %r5, %r4, 255;\n"
    "  setp.ne.u32 %p1, %r5, 0;\n"
    "  @%p1 bra L_B_SPIN;\n"
    "  ld.relaxed.sys.global.u32 %r5, [%rd3];\n"
    "  setp.ne.u32 %p1, %r5, 0;\n"
    "  mov.u32 %r2, 1;\n"
    "  @%p1 bra L_B_FAIL;\n"
    "  ld.relaxed.gpu.global.u32 %r5, [%rd2+12];\n"
    "  setp.ne.u32 %p1, %r5, 0;\n"
    "  mov.u32 %r2, 3;\n"
    "  @%p1 bra L_B_FAIL;\n"
    "  mov.u64 %rd13, %globaltimer;\n"
    "  sub.u64 %rd13, %rd13, %rd11;\n"
    "  setp.le.u64 %p1, %rd13, %rd5;\n"
    "  @%p1 bra L_B_SPIN;\n"
    "  mov.u32 %r2, 2;\n"
    "L_B_FAIL:\n"
    "  setp.eq.u32 %p1, %r2, 3;\n"
    "  @!%p1 st.relaxed.sys.global.u32 [%rd3+4], %r2;\n"
    "  mov.u32 %r6, 1;\n"
    "  st.relaxed.gpu.global.u32 [%rd2+12], %r6;\n"
    "  bra L_B_END;\n"
    "L_B_OK:\n"
    "  mov.u64 %rd14, 0;\n"
    "  st.relaxed.sys.global.u64 [%rd8], %rd14;\n"
    "  add.u64 %rd15, %rd6, 1;\n"
    "  st.relaxed.gpu.global.u64 [%rd2], %rd15;\n"
    "  st.relaxed.sys.global.u64 [%rd3+72], %rd6;\n"
    "L_B_END:\n"
    "  ret;\n"
    "}\n"
    "\n"
    ".visible .entry alien_mm_bf16(\n"
    "  .param .u64 p_in, .param .u64 p_out, .param .u64 p_uc, .param .u64 p_mc,\n"
    "  .param .u64 p_ctl, .param .u64 p_hctl, .param .u64 p_n, .param .u64 p_slot,\n"
    "  .param .u64 p_foff, .param .u64 p_tmo, .param .u32 p_W, .param .u32 p_op\n"
    ")\n"
    ".maxntid 1024, 1, 1\n"
    "{\n"
    "  .reg .pred %p<10>;\n"
    "  .reg .b32 %r<26>;\n"
    "  .reg .b64 %rd<32>;\n"
    "  .reg .b32 %v<8>;\n"
    "  .shared .align 4 .b32 s_bad;\n"
    "  ld.param.u64 %rd0, [p_in];\n"
    "  ld.param.u64 %rd1, [p_out];\n"
    "  ld.param.u64 %rd2, [p_uc];\n"
    "  ld.param.u64 %rd3, [p_mc];\n"
    "  ld.param.u64 %rd4, [p_ctl];\n"
    "  ld.param.u64 %rd5, [p_hctl];\n"
    "  ld.param.u64 %rd6, [p_n];\n"
    "  ld.param.u64 %rd7, [p_slot];\n"
    "  ld.param.u64 %rd8, [p_foff];\n"
    "  ld.param.u64 %rd9, [p_tmo];\n"
    "  ld.param.u32 %r0, [p_W];\n"
    "  ld.param.u32 %r1, [p_op];\n"
    "  mov.u32 %r2, %tid.x;\n"
    "  mov.u32 %r3, %ctaid.x;\n"
    "  mov.u32 %r4, %nctaid.x;\n"
    "  mov.u32 %r5, %ntid.x;\n"
    "  setp.eq.u32 %p7, %r1, 2;\n"
    "  setp.eq.u32 %p8, %r4, 1;\n"
    "  setp.eq.u64 %p9, %rd6, 0;\n"
    "  setp.ne.u32 %p0, %r2, 0;\n"
    "  or.b32 %r7, %r2, %r3;\n"
    "  setp.eq.u32 %p2, %r7, 0;\n"
    "  mov.u32 %r21, 0;\n"
    "  @%p2 ld.relaxed.sys.global.u32 %r21, [%rd5];\n"
    "  ld.relaxed.gpu.global.u64 %rd10, [%rd4];\n"
    "  mov.u32 %r6, 0;\n"
    "  @!%p0 ld.relaxed.gpu.global.u32 %r6, [%rd4+12];\n"
    "  @!%p0 st.shared.u32 [s_bad], 0;\n"
    "  or.b32 %r7, %r7, %r6;\n"
    "  setp.eq.u32 %p2, %r7, 0;\n"
    "  @%p2 st.relaxed.sys.global.u64 [%rd5+64], %rd10;\n"
    "  and.b64 %rd11, %rd10, 1;\n"
    "  mul.lo.u64 %rd12, %rd11, %rd7;\n"
    "  shl.b64 %rd13, %rd11, 9;\n"
    "  cvt.u64.u32 %rd17, %r3;\n"
    "  shl.b64 %rd17, %rd17, 3;\n"
    "  add.u64 %rd13, %rd13, %rd17;\n"
    "  add.u64 %rd13, %rd8, %rd13;\n"
    "  add.u64 %rd14, %rd2, %rd13;\n"
    "  add.u64 %rd15, %rd3, %rd13;\n"
    "  cvt.u64.u32 %rd16, %r0;\n"
    "  @%p9 bra L_SSD;\n"
    "  cvt.u32.u64 %r8, %rd6;\n"
    "  shr.u32 %r9, %r8, 3;\n"
    "  shl.b32 %r10, %r9, 3;\n"
    "  mov.u32 %r12, 0;\n"
    "  mov.u32 %r13, %r9;\n"
    "  setp.eq.u32 %p5, %r3, 0;\n"
    "  @%p8 bra L_BF_RNG;\n"
    "  add.u32 %r11, %r9, %r4;\n"
    "  sub.u32 %r11, %r11, 1;\n"
    "  div.u32 %r11, %r11, %r4;\n"
    "  mul.lo.u32 %r12, %r11, %r3;\n"
    "  add.u32 %r13, %r12, %r11;\n"
    "  min.u32 %r13, %r13, %r9;\n"
    "  sub.u32 %r14, %r4, 1;\n"
    "  setp.eq.u32 %p5, %r3, %r14;\n"
    "L_BF_RNG:\n"
    "  add.u64 %rd18, %rd2, %rd12;\n"
    "  add.u64 %rd19, %rd3, %rd12;\n"
    "  add.u32 %r15, %r12, %r2;\n"
    "  shl.b32 %r24, %r5, 1;\n"
    "L_SV2:\n"
    "  add.u32 %r25, %r15, %r5;\n"
    "  setp.ge.u32 %p1, %r25, %r13;\n"
    "  @%p1 bra L_SV;\n"
    "  mul.wide.u32 %rd20, %r15, 16;\n"
    "  mul.wide.u32 %rd26, %r25, 16;\n"
    "  add.u64 %rd21, %rd0, %rd20;\n"
    "  add.u64 %rd27, %rd0, %rd26;\n"
    "  ld.global.v4.u32 {%v0, %v1, %v2, %v3}, [%rd21];\n"
    "  ld.global.v4.u32 {%v4, %v5, %v6, %v7}, [%rd27];\n"
    "  add.u64 %rd22, %rd18, %rd20;\n"
    "  add.u64 %rd28, %rd18, %rd26;\n"
    "  st.global.v4.u32 [%rd22], {%v0, %v1, %v2, %v3};\n"
    "  st.global.v4.u32 [%rd28], {%v4, %v5, %v6, %v7};\n"
    "  add.u32 %r15, %r15, %r24;\n"
    "  bra L_SV2;\n"
    "L_SV:\n"
    "  setp.ge.u32 %p1, %r15, %r13;\n"
    "  @%p1 bra L_SVD;\n"
    "  mul.wide.u32 %rd20, %r15, 16;\n"
    "  add.u64 %rd21, %rd0, %rd20;\n"
    "  ld.global.v4.u32 {%v0, %v1, %v2, %v3}, [%rd21];\n"
    "  add.u64 %rd22, %rd18, %rd20;\n"
    "  st.global.v4.u32 [%rd22], {%v0, %v1, %v2, %v3};\n"
    "  add.u32 %r15, %r15, %r5;\n"
    "  bra L_SV;\n"
    "L_SVD:\n"
    "  @!%p5 bra L_SSD;\n"
    "  sub.u32 %r16, %r8, %r10;\n"
    "  add.u32 %r16, %r16, 1;\n"
    "  shr.u32 %r16, %r16, 1;\n"
    "  setp.ge.u32 %p1, %r2, %r16;\n"
    "  @%p1 bra L_SSD;\n"
    "  shl.b32 %r17, %r2, 1;\n"
    "  add.u32 %r17, %r10, %r17;\n"
    "  add.u32 %r18, %r17, 1;\n"
    "  setp.lt.u32 %p2, %r18, %r8;\n"
    "  mul.wide.u32 %rd20, %r17, 2;\n"
    "  add.u64 %rd21, %rd0, %rd20;\n"
    "  add.u64 %rd22, %rd18, %rd20;\n"
    "  @%p2 ld.global.u32 %r19, [%rd21];\n"
    "  @!%p2 ld.global.u16 %r19, [%rd21];\n"
    "  @!%p2 and.b32 %r19, %r19, 65535;\n"
    "  st.global.u32 [%rd22], %r19;\n"
    "L_SSD:\n"
    "  bar.sync 0;\n"
    "  @%p0 bra L_WTD;\n"
    "  setp.ne.u32 %p4, %r6, 0;\n"
    "  @%p4 mov.u32 %r6, 3;\n"
    "  @%p4 st.shared.u32 [s_bad], %r6;\n"
    "  @%p4 bra L_WTD;\n"
    "  setp.ne.u32 %p4, %r21, 0;\n"
    "  @%p4 mov.u32 %r6, 1;\n"
    "  @%p4 st.shared.u32 [s_bad], %r6;\n"
    "  @%p4 bra L_WTD;\n"
    "  multimem.red.release.sys.global.add.u64 [%rd15], 1;\n"
    "  mov.u32 %r22, 0;\n"
    "  mov.u64 %rd23, %globaltimer;\n"
    "L_SPIN:\n"
    "  ld.acquire.sys.global.u64 %rd24, [%rd14];\n"
    "  setp.ge.u64 %p1, %rd24, %rd16;\n"
    "  @%p1 bra L_WTD;\n"
    "  add.u32 %r22, %r22, 1;\n"
    "  and.b32 %r23, %r22, 255;\n"
    "  setp.ne.u32 %p1, %r23, 0;\n"
    "  @%p1 bra L_SPIN;\n"
    "  ld.relaxed.sys.global.u32 %r23, [%rd5];\n"
    "  setp.ne.u32 %p1, %r23, 0;\n"
    "  mov.u32 %r6, 1;\n"
    "  @%p1 bra L_ABS;\n"
    "  ld.relaxed.gpu.global.u32 %r23, [%rd4+12];\n"
    "  setp.ne.u32 %p1, %r23, 0;\n"
    "  mov.u32 %r6, 3;\n"
    "  @%p1 bra L_ABS;\n"
    "  mov.u64 %rd25, %globaltimer;\n"
    "  sub.u64 %rd25, %rd25, %rd23;\n"
    "  setp.le.u64 %p1, %rd25, %rd9;\n"
    "  @%p1 bra L_SPIN;\n"
    "  mov.u32 %r6, 2;\n"
    "L_ABS:\n"
    "  st.shared.u32 [s_bad], %r6;\n"
    "L_WTD:\n"
    "  bar.sync 0;\n"
    "  ld.shared.u32 %r6, [s_bad];\n"
    "  setp.ne.u32 %p1, %r6, 0;\n"
    "  @%p1 bra L_FAIL;\n"
    "  @!%p0 st.relaxed.sys.global.u64 [%rd14], 0;\n"
    "  @%p9 bra L_SKIP_RED;\n"
    "  add.u32 %r15, %r12, %r2;\n"
    "L_RV2:\n"
    "  add.u32 %r25, %r15, %r5;\n"
    "  setp.ge.u32 %p1, %r25, %r13;\n"
    "  @%p1 bra L_RV;\n"
    "  mul.wide.u32 %rd20, %r15, 16;\n"
    "  mul.wide.u32 %rd26, %r25, 16;\n"
    "  add.u64 %rd21, %rd19, %rd20;\n"
    "  add.u64 %rd27, %rd19, %rd26;\n"
    "  @!%p7 multimem.ld_reduce.relaxed.sys.global.add.acc::f32.v4.bf16x2 {%v0, %v1, %v2, %v3}, [%rd21];\n"
    "  @!%p7 multimem.ld_reduce.relaxed.sys.global.add.acc::f32.v4.bf16x2 {%v4, %v5, %v6, %v7}, [%rd27];\n"
    "  @%p7  multimem.ld_reduce.relaxed.sys.global.max.v4.bf16x2 {%v0, %v1, %v2, %v3}, [%rd21];\n"
    "  @%p7  multimem.ld_reduce.relaxed.sys.global.max.v4.bf16x2 {%v4, %v5, %v6, %v7}, [%rd27];\n"
    "  add.u64 %rd22, %rd1, %rd20;\n"
    "  add.u64 %rd28, %rd1, %rd26;\n"
    "  st.global.v4.u32 [%rd22], {%v0, %v1, %v2, %v3};\n"
    "  st.global.v4.u32 [%rd28], {%v4, %v5, %v6, %v7};\n"
    "  add.u32 %r15, %r15, %r24;\n"
    "  bra L_RV2;\n"
    "L_RV:\n"
    "  setp.ge.u32 %p1, %r15, %r13;\n"
    "  @%p1 bra L_RVD;\n"
    "  mul.wide.u32 %rd20, %r15, 16;\n"
    "  add.u64 %rd21, %rd19, %rd20;\n"
    "  @!%p7 multimem.ld_reduce.relaxed.sys.global.add.acc::f32.v4.bf16x2 {%v0, %v1, %v2, %v3}, [%rd21];\n"
    "  @%p7  multimem.ld_reduce.relaxed.sys.global.max.v4.bf16x2 {%v0, %v1, %v2, %v3}, [%rd21];\n"
    "  add.u64 %rd22, %rd1, %rd20;\n"
    "  st.global.v4.u32 [%rd22], {%v0, %v1, %v2, %v3};\n"
    "  add.u32 %r15, %r15, %r5;\n"
    "  bra L_RV;\n"
    "L_RVD:\n"
    "  @!%p5 bra L_RSD;\n"
    "  sub.u32 %r16, %r8, %r10;\n"
    "  add.u32 %r16, %r16, 1;\n"
    "  shr.u32 %r16, %r16, 1;\n"
    "  setp.ge.u32 %p1, %r2, %r16;\n"
    "  @%p1 bra L_RSD;\n"
    "  shl.b32 %r17, %r2, 1;\n"
    "  add.u32 %r17, %r10, %r17;\n"
    "  add.u32 %r18, %r17, 1;\n"
    "  setp.lt.u32 %p2, %r18, %r8;\n"
    "  mul.wide.u32 %rd20, %r17, 2;\n"
    "  add.u64 %rd21, %rd19, %rd20;\n"
    "  add.u64 %rd22, %rd1, %rd20;\n"
    "  @!%p7 multimem.ld_reduce.relaxed.sys.global.add.acc::f32.bf16x2 %v0, [%rd21];\n"
    "  @%p7  multimem.ld_reduce.relaxed.sys.global.max.bf16x2 %v0, [%rd21];\n"
    "  @%p2  st.global.u32 [%rd22], %v0;\n"
    "  @!%p2 st.global.u16 [%rd22], %v0;\n"
    "L_RSD:\n"
    "  bar.sync 0;\n"
    "L_SKIP_RED:\n"
    "  @%p0 bra L_END;\n"
    "  @%p8 bra L_ADV;\n"
    "  atom.relaxed.gpu.global.add.u32 %r20, [%rd4+8], 1;\n"
    "  add.u32 %r20, %r20, 1;\n"
    "  setp.ne.u32 %p1, %r20, %r4;\n"
    "  @%p1 bra L_END;\n"
    "  st.relaxed.gpu.global.u32 [%rd4+8], 0;\n"
    "L_ADV:\n"
    "  add.u64 %rd26, %rd10, 1;\n"
    "  st.relaxed.gpu.global.u64 [%rd4], %rd26;\n"
    "  st.relaxed.sys.global.u64 [%rd5+72], %rd10;\n"
    "  bra L_END;\n"
    "L_FAIL:\n"
    "  @%p0 bra L_END;\n"
    "  setp.eq.u32 %p1, %r6, 3;\n"
    "  @!%p1 st.relaxed.sys.global.u32 [%rd5+4], %r6;\n"
    "  mov.u32 %r20, 1;\n"
    "  st.relaxed.gpu.global.u32 [%rd4+12], %r20;\n"
    "L_END:\n"
    "  ret;\n"
    "}\n"
    "\n"
    ".visible .entry alien_mm_f32(\n"
    "  .param .u64 p_in, .param .u64 p_out, .param .u64 p_uc, .param .u64 p_mc,\n"
    "  .param .u64 p_ctl, .param .u64 p_hctl, .param .u64 p_n, .param .u64 p_slot,\n"
    "  .param .u64 p_foff, .param .u64 p_tmo, .param .u32 p_W, .param .u32 p_op\n"
    ")\n"
    ".maxntid 1024, 1, 1\n"
    "{\n"
    "  .reg .pred %p<10>;\n"
    "  .reg .b32 %r<26>;\n"
    "  .reg .b64 %rd<32>;\n"
    "  .reg .b32 %v<8>;\n"
    "  .reg .f32 %f<8>;\n"
    "  .shared .align 4 .b32 s_bad;\n"
    "  ld.param.u64 %rd0, [p_in];\n"
    "  ld.param.u64 %rd1, [p_out];\n"
    "  ld.param.u64 %rd2, [p_uc];\n"
    "  ld.param.u64 %rd3, [p_mc];\n"
    "  ld.param.u64 %rd4, [p_ctl];\n"
    "  ld.param.u64 %rd5, [p_hctl];\n"
    "  ld.param.u64 %rd6, [p_n];\n"
    "  ld.param.u64 %rd7, [p_slot];\n"
    "  ld.param.u64 %rd8, [p_foff];\n"
    "  ld.param.u64 %rd9, [p_tmo];\n"
    "  ld.param.u32 %r0, [p_W];\n"
    "  ld.param.u32 %r1, [p_op];\n"
    "  mov.u32 %r2, %tid.x;\n"
    "  mov.u32 %r3, %ctaid.x;\n"
    "  mov.u32 %r4, %nctaid.x;\n"
    "  mov.u32 %r5, %ntid.x;\n"
    "  setp.eq.u32 %p8, %r4, 1;\n"
    "  setp.eq.u64 %p9, %rd6, 0;\n"
    "  setp.ne.u32 %p0, %r2, 0;\n"
    "  or.b32 %r7, %r2, %r3;\n"
    "  setp.eq.u32 %p2, %r7, 0;\n"
    "  mov.u32 %r21, 0;\n"
    "  @%p2 ld.relaxed.sys.global.u32 %r21, [%rd5];\n"
    "  ld.relaxed.gpu.global.u64 %rd10, [%rd4];\n"
    "  mov.u32 %r6, 0;\n"
    "  @!%p0 ld.relaxed.gpu.global.u32 %r6, [%rd4+12];\n"
    "  @!%p0 st.shared.u32 [s_bad], 0;\n"
    "  or.b32 %r7, %r7, %r6;\n"
    "  setp.eq.u32 %p2, %r7, 0;\n"
    "  @%p2 st.relaxed.sys.global.u64 [%rd5+64], %rd10;\n"
    "  and.b64 %rd11, %rd10, 1;\n"
    "  mul.lo.u64 %rd12, %rd11, %rd7;\n"
    "  shl.b64 %rd13, %rd11, 9;\n"
    "  cvt.u64.u32 %rd17, %r3;\n"
    "  shl.b64 %rd17, %rd17, 3;\n"
    "  add.u64 %rd13, %rd13, %rd17;\n"
    "  add.u64 %rd13, %rd8, %rd13;\n"
    "  add.u64 %rd14, %rd2, %rd13;\n"
    "  add.u64 %rd15, %rd3, %rd13;\n"
    "  cvt.u64.u32 %rd16, %r0;\n"
    "  @%p9 bra L_SSD;\n"
    "  cvt.u32.u64 %r8, %rd6;\n"
    "  shr.u32 %r9, %r8, 2;\n"
    "  shl.b32 %r10, %r9, 2;\n"
    "  mov.u32 %r12, 0;\n"
    "  mov.u32 %r13, %r9;\n"
    "  setp.eq.u32 %p5, %r3, 0;\n"
    "  @%p8 bra L_F32_RNG;\n"
    "  add.u32 %r11, %r9, %r4;\n"
    "  sub.u32 %r11, %r11, 1;\n"
    "  div.u32 %r11, %r11, %r4;\n"
    "  mul.lo.u32 %r12, %r11, %r3;\n"
    "  add.u32 %r13, %r12, %r11;\n"
    "  min.u32 %r13, %r13, %r9;\n"
    "  sub.u32 %r14, %r4, 1;\n"
    "  setp.eq.u32 %p5, %r3, %r14;\n"
    "L_F32_RNG:\n"
    "  add.u64 %rd18, %rd2, %rd12;\n"
    "  add.u64 %rd19, %rd3, %rd12;\n"
    "  add.u32 %r15, %r12, %r2;\n"
    "  shl.b32 %r24, %r5, 1;\n"
    "L_SV2:\n"
    "  add.u32 %r25, %r15, %r5;\n"
    "  setp.ge.u32 %p1, %r25, %r13;\n"
    "  @%p1 bra L_SV;\n"
    "  mul.wide.u32 %rd20, %r15, 16;\n"
    "  mul.wide.u32 %rd26, %r25, 16;\n"
    "  add.u64 %rd21, %rd0, %rd20;\n"
    "  add.u64 %rd27, %rd0, %rd26;\n"
    "  ld.global.v4.u32 {%v0, %v1, %v2, %v3}, [%rd21];\n"
    "  ld.global.v4.u32 {%v4, %v5, %v6, %v7}, [%rd27];\n"
    "  add.u64 %rd22, %rd18, %rd20;\n"
    "  add.u64 %rd28, %rd18, %rd26;\n"
    "  st.global.v4.u32 [%rd22], {%v0, %v1, %v2, %v3};\n"
    "  st.global.v4.u32 [%rd28], {%v4, %v5, %v6, %v7};\n"
    "  add.u32 %r15, %r15, %r24;\n"
    "  bra L_SV2;\n"
    "L_SV:\n"
    "  setp.ge.u32 %p1, %r15, %r13;\n"
    "  @%p1 bra L_SVD;\n"
    "  mul.wide.u32 %rd20, %r15, 16;\n"
    "  add.u64 %rd21, %rd0, %rd20;\n"
    "  ld.global.v4.u32 {%v0, %v1, %v2, %v3}, [%rd21];\n"
    "  add.u64 %rd22, %rd18, %rd20;\n"
    "  st.global.v4.u32 [%rd22], {%v0, %v1, %v2, %v3};\n"
    "  add.u32 %r15, %r15, %r5;\n"
    "  bra L_SV;\n"
    "L_SVD:\n"
    "  @!%p5 bra L_SSD;\n"
    "  add.u32 %r17, %r10, %r2;\n"
    "  setp.ge.u32 %p1, %r17, %r8;\n"
    "  @%p1 bra L_SSD;\n"
    "  mul.wide.u32 %rd20, %r17, 4;\n"
    "  add.u64 %rd21, %rd0, %rd20;\n"
    "  add.u64 %rd22, %rd18, %rd20;\n"
    "  ld.global.u32 %r19, [%rd21];\n"
    "  st.global.u32 [%rd22], %r19;\n"
    "L_SSD:\n"
    "  bar.sync 0;\n"
    "  @%p0 bra L_WTD;\n"
    "  setp.ne.u32 %p4, %r6, 0;\n"
    "  @%p4 mov.u32 %r6, 3;\n"
    "  @%p4 st.shared.u32 [s_bad], %r6;\n"
    "  @%p4 bra L_WTD;\n"
    "  setp.ne.u32 %p4, %r21, 0;\n"
    "  @%p4 mov.u32 %r6, 1;\n"
    "  @%p4 st.shared.u32 [s_bad], %r6;\n"
    "  @%p4 bra L_WTD;\n"
    "  multimem.red.release.sys.global.add.u64 [%rd15], 1;\n"
    "  mov.u32 %r22, 0;\n"
    "  mov.u64 %rd23, %globaltimer;\n"
    "L_SPIN:\n"
    "  ld.acquire.sys.global.u64 %rd24, [%rd14];\n"
    "  setp.ge.u64 %p1, %rd24, %rd16;\n"
    "  @%p1 bra L_WTD;\n"
    "  add.u32 %r22, %r22, 1;\n"
    "  and.b32 %r23, %r22, 255;\n"
    "  setp.ne.u32 %p1, %r23, 0;\n"
    "  @%p1 bra L_SPIN;\n"
    "  ld.relaxed.sys.global.u32 %r23, [%rd5];\n"
    "  setp.ne.u32 %p1, %r23, 0;\n"
    "  mov.u32 %r6, 1;\n"
    "  @%p1 bra L_ABS;\n"
    "  ld.relaxed.gpu.global.u32 %r23, [%rd4+12];\n"
    "  setp.ne.u32 %p1, %r23, 0;\n"
    "  mov.u32 %r6, 3;\n"
    "  @%p1 bra L_ABS;\n"
    "  mov.u64 %rd25, %globaltimer;\n"
    "  sub.u64 %rd25, %rd25, %rd23;\n"
    "  setp.le.u64 %p1, %rd25, %rd9;\n"
    "  @%p1 bra L_SPIN;\n"
    "  mov.u32 %r6, 2;\n"
    "L_ABS:\n"
    "  st.shared.u32 [s_bad], %r6;\n"
    "L_WTD:\n"
    "  bar.sync 0;\n"
    "  ld.shared.u32 %r6, [s_bad];\n"
    "  setp.ne.u32 %p1, %r6, 0;\n"
    "  @%p1 bra L_FAIL;\n"
    "  @!%p0 st.relaxed.sys.global.u64 [%rd14], 0;\n"
    "  @%p9 bra L_SKIP_RED;\n"
    "  add.u32 %r15, %r12, %r2;\n"
    "L_RV2:\n"
    "  add.u32 %r25, %r15, %r5;\n"
    "  setp.ge.u32 %p1, %r25, %r13;\n"
    "  @%p1 bra L_RV;\n"
    "  mul.wide.u32 %rd20, %r15, 16;\n"
    "  mul.wide.u32 %rd26, %r25, 16;\n"
    "  add.u64 %rd21, %rd19, %rd20;\n"
    "  add.u64 %rd27, %rd19, %rd26;\n"
    "  multimem.ld_reduce.relaxed.sys.global.add.v4.f32 {%f0, %f1, %f2, %f3}, [%rd21];\n"
    "  multimem.ld_reduce.relaxed.sys.global.add.v4.f32 {%f4, %f5, %f6, %f7}, [%rd27];\n"
    "  add.u64 %rd22, %rd1, %rd20;\n"
    "  add.u64 %rd28, %rd1, %rd26;\n"
    "  st.global.v4.f32 [%rd22], {%f0, %f1, %f2, %f3};\n"
    "  st.global.v4.f32 [%rd28], {%f4, %f5, %f6, %f7};\n"
    "  add.u32 %r15, %r15, %r24;\n"
    "  bra L_RV2;\n"
    "L_RV:\n"
    "  setp.ge.u32 %p1, %r15, %r13;\n"
    "  @%p1 bra L_RVD;\n"
    "  mul.wide.u32 %rd20, %r15, 16;\n"
    "  add.u64 %rd21, %rd19, %rd20;\n"
    "  multimem.ld_reduce.relaxed.sys.global.add.v4.f32 {%f0, %f1, %f2, %f3}, [%rd21];\n"
    "  add.u64 %rd22, %rd1, %rd20;\n"
    "  st.global.v4.f32 [%rd22], {%f0, %f1, %f2, %f3};\n"
    "  add.u32 %r15, %r15, %r5;\n"
    "  bra L_RV;\n"
    "L_RVD:\n"
    "  @!%p5 bra L_RSD;\n"
    "  add.u32 %r17, %r10, %r2;\n"
    "  setp.ge.u32 %p1, %r17, %r8;\n"
    "  @%p1 bra L_RSD;\n"
    "  mul.wide.u32 %rd20, %r17, 4;\n"
    "  add.u64 %rd21, %rd19, %rd20;\n"
    "  add.u64 %rd22, %rd1, %rd20;\n"
    "  multimem.ld_reduce.relaxed.sys.global.add.f32 %f0, [%rd21];\n"
    "  st.global.f32 [%rd22], %f0;\n"
    "L_RSD:\n"
    "  bar.sync 0;\n"
    "L_SKIP_RED:\n"
    "  @%p0 bra L_END;\n"
    "  @%p8 bra L_ADV;\n"
    "  atom.relaxed.gpu.global.add.u32 %r20, [%rd4+8], 1;\n"
    "  add.u32 %r20, %r20, 1;\n"
    "  setp.ne.u32 %p1, %r20, %r4;\n"
    "  @%p1 bra L_END;\n"
    "  st.relaxed.gpu.global.u32 [%rd4+8], 0;\n"
    "L_ADV:\n"
    "  add.u64 %rd26, %rd10, 1;\n"
    "  st.relaxed.gpu.global.u64 [%rd4], %rd26;\n"
    "  st.relaxed.sys.global.u64 [%rd5+72], %rd10;\n"
    "  bra L_END;\n"
    "L_FAIL:\n"
    "  @%p0 bra L_END;\n"
    "  setp.eq.u32 %p1, %r6, 3;\n"
    "  @!%p1 st.relaxed.sys.global.u32 [%rd5+4], %r6;\n"
    "  mov.u32 %r20, 1;\n"
    "  st.relaxed.gpu.global.u32 [%rd4+12], %r20;\n"
    "L_END:\n"
    "  ret;\n"
    "}\n";

/* Wave 6 two-shot (rt_dist_twoshot_ptx.h). On the host transport of a ready channel with W >= 3 ranks, a captured
 * all-reduce of at least the two-shot crossover (and at most the agreed one-shot threshold, a multiple of 16 bytes)
 * takes the reduce-scatter + all-gather kernel instead of the one-shot kernel: about 2 x bytes of host reads per rank
 * instead of W x bytes. Same channel, epoch, flags, bounds, progress words and final barrier; results bit-identical to
 * the one-shot path. The crossover is a pure function of W (rt_ts_default_bytes: 4 KiB at W = 8, 16 KiB at W = 6-7,
 * 32 KiB at W = 3-5), overridable per rank with ALIEN_ML_DIST_TWOSHOT_BYTES (0 = never) or per group with DIST_TWOSHOT.
 * The kind (2) is folded into the capture hash, so ranks configured differently fail at CGRAPH_END before any kernel
 * runs. INFO reports dist_oneshot_twoshot_colls (captured) and dist_oneshot_twoshot_bytes (the env override, 0 = the
 * W table). */
#define RT_TS_DEFAULT_BYTES 0u /* 0 in the env slot = use rt_ts_default_bytes(W) */

#define RT_OS_DEFAULT_BYTES 65536u
#define RT_OS_MULTIMEM_DEFAULT_BYTES 524288u
#define RT_OS_LIMIT_BYTES (1u << 20)
#define RT_OS_MAX_WORLD 8
#define RT_OS_T_HOST 1u
#define RT_OS_T_P2P 2u
#define RT_OS_T_MULTIMEM 4u
#define RT_OS_REC 256u
#define RT_OS_MAGIC 0x3153534fu /* "OSS1" */
#define RT_OS_MAX_PARKED 16
#define RT_OS_HCTL_BYTES 4096u
#define RT_OS_HCTL_SEND 256u    /* setup staging inside the host control page */
#define RT_OS_HCTL_RECV 512u

enum { RT_OS_NONE = 0, RT_OS_READY = 1, RT_OS_FAILED = 2 };

typedef struct { char reserved[64]; } RtCuIpcMemHandle;
typedef unsigned long long RtCuMemHandle;

typedef struct {
    int type; /* 1 = CU_MEM_LOCATION_TYPE_DEVICE */
    int id;
} RtCuMemLocation;

typedef struct {
    int type;                 /* 1 = CU_MEM_ALLOCATION_TYPE_PINNED */
    int requestedHandleTypes; /* 0x1 = POSIX_FD, 0x8 = FABRIC */
    RtCuMemLocation location;
    void *win32HandleMetaData;
    struct {
        unsigned char compressionType;
        unsigned char gpuDirectRDMACapable;
        unsigned short usage;
        unsigned char reserved[4];
    } allocFlags;
} RtCuMemAllocProp;

typedef struct {
    unsigned int numDevices;
    size_t size;
    unsigned long long handleTypes;
    unsigned long long flags;
} RtCuMulticastProp;

typedef struct {
    RtCuMemLocation location;
    int flags; /* 3 = CU_MEM_ACCESS_FLAGS_PROT_READWRITE */
} RtCuMemAccessDesc;

typedef struct {
    int state;
    uint64_t gen;            /* g_dist_close_gen[pg] at setup */
    uint32_t transport;      /* RT_OS_T_* in use (READY) */
    uint32_t bytes;          /* agreed threshold the channel was built for */
    uint64_t slot;           /* slot stride (>= bytes, 256-aligned) */
    int W, rank;
    char reason[64];
    /* host transport */
    char shm_name[64];
    void *shm_map;
    size_t shm_bytes;
    bool shm_reg;
    bool shm_linked;         /* rank 0: name still linked in /dev/shm */
    CUdeviceptr shm_dev;
    /* p2p transport */
    CUdeviceptr preg;
    size_t preg_bytes;
    CUdeviceptr peer[RT_OS_MAX_WORLD];
    /* multimem transport (NVSwitch-5 cuMulticastCreate + PTX 8.x multimem) */
    RtCuMemHandle mc_h, mc_phys_h;
    CUdeviceptr uc_va, mc_va;
    size_t mc_bytes;
    CUdevice mc_dev;
    bool mc_bound;
    uint32_t mc_htype;       /* 0x1 = POSIX_FD, 0x8 = FABRIC */
    int mc_sock_fd1;         /* fd + 1 (0 = none) for rank-0 abstract Unix socket during setup */
    int mc_exp_fd1;          /* fd + 1 (0 = none) for rank-0 exported POSIX fd during setup */
    /* common */
    CUdeviceptr ctl;         /* device: u64 epoch, u32 done, u32 poison, u32 arrived */
    void *hctl;              /* host-mapped: u32 abort, u32 error; setup staging */
    CUdeviceptr hctl_dev;
    /* kernel params */
    CUdeviceptr rbase, w[8];
    uint32_t nw;
    uint64_t foff;
    uint32_t two;            /* W5: agreed two-shot minimum bytes this channel was built with (0 = one-shot only) */
    /* Wave 6 two-shot area of the host region: reduced chunks at roff ([parity][owner][cslot]), flag2 at f2off, the
     * setup nonce at nonce_off. */
    uint64_t cslot, roff, f2off, nonce_off;
} RtOsChan;

typedef struct {
    bool tried, enabled;
    bool env_bytes_explicit;
    uint32_t env_bytes, env_mask;
    uint64_t host_id;
    RtState *st;
    CUmodule mod;
    CUfunction fn_f32, fn_bf16;
    CUmodule ts_mod;                 /* Wave 6 two-shot kernels (loaded with the one-shot module, or not at all) */
    CUfunction ts_f32, ts_bf16;
    CUmodule mm_mod;                 /* NVSwitch-5 PTX 8.x multimem kernels (loaded on cc >= 10 when multicast ok) */
    CUfunction mm_f32, mm_bf16, mm_bar;
    bool mm_avail, mm_has_posix, mm_has_fabric;
    uint32_t ts_env_bytes;           /* two-shot crossover (ALIEN_ML_DIST_TWOSHOT_BYTES, default RT_TS_DEFAULT_BYTES) */
    uint64_t n_ts_captured;
    bool mod_tried;
    /* Setup all-gather buffers shared by every channel setup (setups are serialized on the RPC thread), allocated
     * with the module: a rank that has them can always join both setup exchanges, so a later per-channel allocation
     * failure only votes "not ok" (review LOW-2) instead of aborting the group. */
    CUdeviceptr gscratch;   /* RT_OS_REC * (RT_OS_MAX_WORLD + 1) */
    void *gstage;           /* pinned host staging, RT_OS_HCTL_BYTES */
    CUresult (*cuMemHostAlloc)(void **, size_t, unsigned int);
    CUresult (*cuMemFreeHost)(void *);
    CUresult (*cuMemHostGetDevicePointer)(CUdeviceptr *, void *, unsigned int);
    CUresult (*cuMemHostRegister)(void *, size_t, unsigned int);
    CUresult (*cuMemHostUnregister)(void *);
    CUresult (*cuIpcGetMemHandle)(RtCuIpcMemHandle *, CUdeviceptr);
    CUresult (*cuIpcOpenMemHandle)(CUdeviceptr *, RtCuIpcMemHandle, unsigned int);
    CUresult (*cuIpcCloseMemHandle)(CUdeviceptr);
    /* VMM + Multicast driver symbols (optional, CUDA 12.1+) */
    CUresult (*cuMulticastCreate)(RtCuMemHandle *, const RtCuMulticastProp *);
    CUresult (*cuMulticastAddDevice)(RtCuMemHandle, CUdevice);
    CUresult (*cuMulticastBindMem)(RtCuMemHandle, size_t, RtCuMemHandle, size_t, size_t, unsigned long long);
    CUresult (*cuMulticastUnbind)(RtCuMemHandle, CUdevice, size_t, size_t);
    CUresult (*cuMulticastGetGranularity)(size_t *, const RtCuMulticastProp *, int);
    CUresult (*cuMemCreate)(RtCuMemHandle *, size_t, const RtCuMemAllocProp *, unsigned long long);
    CUresult (*cuMemRelease)(RtCuMemHandle);
    CUresult (*cuMemAddressReserve)(CUdeviceptr *, size_t, size_t, CUdeviceptr, unsigned long long);
    CUresult (*cuMemAddressFree)(CUdeviceptr, size_t);
    CUresult (*cuMemMap)(CUdeviceptr, size_t, size_t, RtCuMemHandle, unsigned long long);
    CUresult (*cuMemUnmap)(CUdeviceptr, size_t);
    CUresult (*cuMemSetAccess)(CUdeviceptr, size_t, const RtCuMemAccessDesc *, size_t);
    CUresult (*cuMemExportToShareableHandle)(void *, RtCuMemHandle, int, unsigned long long);
    CUresult (*cuMemImportFromShareableHandle)(RtCuMemHandle *, void *, int);
    CUresult (*cuMemGetAllocationGranularity)(size_t *, const RtCuMemAllocProp *, int);
    /* INFO */
    uint64_t n_captured, n_replay_colls, n_errors, last_drain_us, n_setups, n_parked, n_leaked;
    uint32_t last_transport;
    char last_reason[64];
    int8_t p2p_pref;     /* cached rt_os_prefer_p2p(): 0 = unqueried, 1 = no, 2 = yes (per p2p_pref_dev) */
    CUdevice p2p_pref_dev;
} RtOsState;

static RtOsState g_osg;
static RtOsChan g_os[RT_MAX_DIST_GROUPS];
static RtOsChan g_os_parked[RT_OS_MAX_PARKED];
static int g_os_n_parked;
static uint32_t g_os_gcolls[RT_MAX_CGRAPHS];   /* one-shot collectives captured per graph */
/* Per-group overrides (DIST_ONESHOT verb): -1 = follow the env. Kept outside RtDistGroup (memset at INIT). */
static int64_t g_os_req_bytes[RT_MAX_DIST_GROUPS];
static int32_t g_os_req_mask[RT_MAX_DIST_GROUPS];
static uint64_t g_os_req_gen[RT_MAX_DIST_GROUPS];
/* Wave 6: per-group two-shot crossover override (DIST_TWOSHOT pg bytes|-1), valid while g_ts_req_gen == close gen + 1. */
static int64_t g_ts_req_bytes[RT_MAX_DIST_GROUPS];
static uint64_t g_ts_req_gen[RT_MAX_DIST_GROUPS];

static uint32_t rt_os_parse_mask(const char *v) {
    if (!v || !*v || strcmp(v, "auto") == 0) return RT_OS_T_HOST | RT_OS_T_P2P | RT_OS_T_MULTIMEM;
    if (strcmp(v, "multimem") == 0) return RT_OS_T_MULTIMEM;
    if (strcmp(v, "host") == 0) return RT_OS_T_HOST;
    if (strcmp(v, "p2p") == 0) return RT_OS_T_P2P;
    return 0;
}

static const char *rt_os_tname(uint32_t t) {
    if (t == RT_OS_T_MULTIMEM) return "multimem";
    return t == RT_OS_T_HOST ? "host" : (t == RT_OS_T_P2P ? "p2p" : "none");
}

/* M6: Prefer NVLink P2P over host-SHM ONLY on Blackwell (cc >= 10) with native peer atomics,
 * keeping H100/A100 defaults and the 64 KiB one-shot threshold (where NCCL wins > 64 KiB) intact. */
static bool rt_os_prefer_p2p_query(RtState *st) {
    int maj = 0;
    if (!st->cu.cuDeviceGetAttribute ||
        st->cu.cuDeviceGetAttribute(&maj, 75, st->cu.dev) != CUDA_SUCCESS || maj < 10) return false;
    int n_dev = 0;
    if (!st->cu.cuDeviceGetCount || st->cu.cuDeviceGetCount(&n_dev) != CUDA_SUCCESS || n_dev < 2) return false;
    typedef CUresult (*FnP2pAttr)(int *, int, CUdevice, CUdevice);
    FnP2pAttr fn_p2p = (FnP2pAttr)dlsym(st->cu.dl_handle, "cuDeviceGetP2PAttribute");
    CUdevice d0 = 0, d1 = 0;
    if (!fn_p2p || !st->cu.cuDeviceGet ||
        st->cu.cuDeviceGet(&d0, 0) != CUDA_SUCCESS || st->cu.cuDeviceGet(&d1, 1) != CUDA_SUCCESS) return false;
    int access = 0, atomic = 0;
    /* CU_DEVICE_P2P_ATTRIBUTE_ACCESS_SUPPORTED = 2, NATIVE_ATOMIC_SUPPORTED = 3 */
    return fn_p2p(&access, 2, d0, d1) == CUDA_SUCCESS && access != 0 &&
           fn_p2p(&atomic, 3, d0, d1) == CUDA_SUCCESS && atomic != 0;
}

/* Cached once per device so eager all-reduces do not re-query the driver on every call. */
static bool rt_os_prefer_p2p(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock || !st->cu.dl_handle) return false;
    if (g_osg.p2p_pref != 0 && g_osg.p2p_pref_dev == st->cu.dev) return g_osg.p2p_pref == 2;
    bool r = rt_os_prefer_p2p_query(st);
    g_osg.p2p_pref = r ? 2 : 1;
    g_osg.p2p_pref_dev = st->cu.dev;
    return r;
}

static void rt_os_resolve(RtState *st) {
    if (g_osg.tried || !st || !st->is_cuda || !st->cu.loaded) return;
    g_osg.tried = true;
    snprintf(g_osg.last_reason, sizeof(g_osg.last_reason), "none");
    const char *env_b = getenv("ALIEN_ML_DIST_ONESHOT_BYTES");
    g_osg.env_bytes_explicit = (env_b && *env_b);
    g_osg.env_bytes = rt_fx_env_u32("ALIEN_ML_DIST_ONESHOT_BYTES", RT_OS_DEFAULT_BYTES, RT_OS_LIMIT_BYTES);
    g_osg.env_mask = rt_os_parse_mask(getenv("ALIEN_ML_DIST_ONESHOT_TRANSPORT"));
    g_osg.ts_env_bytes = rt_fx_env_u32("ALIEN_ML_DIST_TWOSHOT_BYTES", RT_TS_DEFAULT_BYTES, RT_OS_LIMIT_BYTES + 1u);
    if (st->cu.is_mock || !st->cu.dl_handle) return; /* optional symbols stay optional (mock libs) */
    void *h = st->cu.dl_handle, *s;
#define RT_OS_SYM(field, name) do { s = dlsym(h, name); if (s) memcpy(&g_osg.field, &s, sizeof(s)); } while (0)
    RT_OS_SYM(cuMemHostAlloc, "cuMemHostAlloc");
    RT_OS_SYM(cuMemFreeHost, "cuMemFreeHost");
    RT_OS_SYM(cuMemHostGetDevicePointer, "cuMemHostGetDevicePointer_v2");
    RT_OS_SYM(cuMemHostRegister, "cuMemHostRegister_v2");
    RT_OS_SYM(cuMemHostUnregister, "cuMemHostUnregister");
    RT_OS_SYM(cuIpcGetMemHandle, "cuIpcGetMemHandle");
    RT_OS_SYM(cuIpcOpenMemHandle, "cuIpcOpenMemHandle_v2");
    if (!g_osg.cuIpcOpenMemHandle) RT_OS_SYM(cuIpcOpenMemHandle, "cuIpcOpenMemHandle");
    RT_OS_SYM(cuIpcCloseMemHandle, "cuIpcCloseMemHandle");
    RT_OS_SYM(cuMulticastCreate, "cuMulticastCreate");
    RT_OS_SYM(cuMulticastAddDevice, "cuMulticastAddDevice");
    RT_OS_SYM(cuMulticastBindMem, "cuMulticastBindMem");
    RT_OS_SYM(cuMulticastUnbind, "cuMulticastUnbind");
    RT_OS_SYM(cuMulticastGetGranularity, "cuMulticastGetGranularity");
    RT_OS_SYM(cuMemCreate, "cuMemCreate");
    RT_OS_SYM(cuMemRelease, "cuMemRelease");
    RT_OS_SYM(cuMemAddressReserve, "cuMemAddressReserve");
    RT_OS_SYM(cuMemAddressFree, "cuMemAddressFree");
    RT_OS_SYM(cuMemMap, "cuMemMap");
    RT_OS_SYM(cuMemUnmap, "cuMemUnmap");
    RT_OS_SYM(cuMemSetAccess, "cuMemSetAccess");
    RT_OS_SYM(cuMemExportToShareableHandle, "cuMemExportToShareableHandle");
    RT_OS_SYM(cuMemImportFromShareableHandle, "cuMemImportFromShareableHandle");
    RT_OS_SYM(cuMemGetAllocationGranularity, "cuMemGetAllocationGranularity");
#undef RT_OS_SYM
    if (!g_osg.cuMemHostAlloc || !g_osg.cuMemFreeHost || !g_osg.cuMemHostGetDevicePointer) return;
    if (!g_osg.cuMemHostRegister || !g_osg.cuMemHostUnregister) g_osg.env_mask &= ~RT_OS_T_HOST;
    if (!g_osg.cuIpcGetMemHandle || !g_osg.cuIpcOpenMemHandle || !g_osg.cuIpcCloseMemHandle) g_osg.env_mask &= ~RT_OS_T_P2P;
    /* Probe NVSwitch-5 multicast support on Blackwell (cc >= 10) with >= 64 SMs so nb <= 64 is deadlock-free. */
    const char *mm_dis = getenv("ALIEN_ML_DIST_MULTIMEM");
    bool mm_syms = g_osg.cuMulticastCreate && g_osg.cuMulticastAddDevice && g_osg.cuMulticastBindMem &&
                   g_osg.cuMulticastUnbind && g_osg.cuMulticastGetGranularity && g_osg.cuMemCreate &&
                   g_osg.cuMemRelease && g_osg.cuMemAddressReserve && g_osg.cuMemAddressFree &&
                   g_osg.cuMemMap && g_osg.cuMemUnmap && g_osg.cuMemSetAccess &&
                   g_osg.cuMemExportToShareableHandle && g_osg.cuMemImportFromShareableHandle &&
                   g_osg.cuMemGetAllocationGranularity;
    if (!(mm_dis && strcmp(mm_dis, "0") == 0) && mm_syms && st->cu.cuDeviceGetAttribute) {
        int maj = 0, mc = 0, vmm = 0, sms = 0, h_posix = 0, h_fab = 0;
        (void)st->cu.cuDeviceGetAttribute(&maj, 75, st->cu.dev);
        (void)st->cu.cuDeviceGetAttribute(&mc, 132, st->cu.dev);
        (void)st->cu.cuDeviceGetAttribute(&vmm, 102, st->cu.dev);
        (void)st->cu.cuDeviceGetAttribute(&sms, 16, st->cu.dev);
        (void)st->cu.cuDeviceGetAttribute(&h_posix, 103, st->cu.dev);
        (void)st->cu.cuDeviceGetAttribute(&h_fab, 128, st->cu.dev);
        if (maj >= 10 && mc != 0 && vmm != 0 && sms >= 64 && (h_posix != 0 || h_fab != 0)) {
            g_osg.mm_avail = true;
            g_osg.mm_has_posix = (h_posix != 0);
            g_osg.mm_has_fabric = (h_fab != 0);
        }
    }
    if (!g_osg.mm_avail) {
        g_osg.env_mask &= ~RT_OS_T_MULTIMEM;
    } else if (!g_osg.env_bytes_explicit && (g_osg.env_mask & RT_OS_T_MULTIMEM)) {
        /* NVSwitch-5 hardware multimem defaults to 512 KiB; fallback to P2P or host clamps back to 64 KiB. */
        g_osg.env_bytes = RT_OS_MULTIMEM_DEFAULT_BYTES;
    }
    /* Host identity: boot_id + hostname (ranks must share one host and one boot). */
    uint64_t hid = 1469598103934665603ULL;
    char buf[256] = {0};
    FILE *f = fopen("/proc/sys/kernel/random/boot_id", "r");
    if (f) {
        size_t n = fread(buf, 1, sizeof(buf) - 1, f);
        fclose(f);
        hid = rt_fx_fnv(buf, n, hid);
    }
    memset(buf, 0, sizeof(buf));
    if (gethostname(buf, sizeof(buf) - 1) == 0) hid = rt_fx_fnv(buf, strlen(buf), hid);
    g_osg.host_id = hid ? hid : 1;
    g_osg.enabled = true;
}

static bool rt_os_load_module(RtState *st) {
    if (g_osg.mod) return true;
    if (g_osg.mod_tried) return false;
    g_osg.mod_tried = true;
    if (!st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction || !st->cu.cuLaunchKernel) return false;
    CUmodule mod = NULL, ts = NULL;
    if (st->cu.cuModuleLoadDataEx(&mod, RT_OS_PTX, 0, NULL, NULL) != CUDA_SUCCESS || !mod) return false;
    /* Wave 6: the two-shot module loads with it or the whole channel stays off on this rank (it then advertises 0, so
     * the group agrees on "off"): a rank can never run one-shot where its peers run two-shot. */
    if (st->cu.cuModuleGetFunction(&g_osg.fn_f32, mod, "alien_os_f32") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&g_osg.fn_bf16, mod, "alien_os_bf16") != CUDA_SUCCESS ||
        st->cu.cuModuleLoadDataEx(&ts, RT_TS_PTX, 0, NULL, NULL) != CUDA_SUCCESS || !ts ||
        st->cu.cuModuleGetFunction(&g_osg.ts_f32, ts, "alien_ts_f32") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&g_osg.ts_bf16, ts, "alien_ts_bf16") != CUDA_SUCCESS) {
        if (st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mod);
        if (ts && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(ts);
        return false;
    }
    if (st->cu.cuMemAlloc_v2(&g_osg.gscratch, (size_t)RT_OS_REC * (RT_OS_MAX_WORLD + 1)) != CUDA_SUCCESS || !g_osg.gscratch ||
        g_osg.cuMemHostAlloc(&g_osg.gstage, RT_OS_HCTL_BYTES, 0) != CUDA_SUCCESS || !g_osg.gstage) {
        if (g_osg.gscratch && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(g_osg.gscratch);
        g_osg.gscratch = 0;
        g_osg.gstage = NULL;
        if (st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mod);
        if (st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(ts);
        return false;
    }
    g_osg.mod = mod;
    g_osg.ts_mod = ts;
    if (g_osg.mm_avail) {
        CUmodule mm = NULL;
        if (st->cu.cuModuleLoadDataEx(&mm, RT_MM_PTX, 0, NULL, NULL) == CUDA_SUCCESS && mm &&
            st->cu.cuModuleGetFunction(&g_osg.mm_f32, mm, "alien_mm_f32") == CUDA_SUCCESS &&
            st->cu.cuModuleGetFunction(&g_osg.mm_bf16, mm, "alien_mm_bf16") == CUDA_SUCCESS &&
            st->cu.cuModuleGetFunction(&g_osg.mm_bar, mm, "alien_mm_barrier") == CUDA_SUCCESS) {
            g_osg.mm_mod = mm;
        } else {
            if (mm && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mm);
            g_osg.mm_avail = false;
            g_osg.env_mask &= ~RT_OS_T_MULTIMEM;
            if (!g_osg.env_bytes_explicit) g_osg.env_bytes = RT_OS_DEFAULT_BYTES;
        }
    }
    return true;
}

/* Does this rank's group-pg override still apply (it is reset when the group is re-created)? */
static bool rt_os_override(const RtDistGroup *pg) {
    int id = pg->pg_id;
    return id >= 0 && id < RT_MAX_DIST_GROUPS && g_os_req_gen[id] == g_dist_close_gen[id] + 1u;
}

/* This rank's configured threshold for pg (env / DIST_ONESHOT), without loading anything. */
static uint32_t rt_os_cfg_bytes(RtState *st, const RtDistGroup *pg) {
    rt_os_resolve(st);
    if (!g_osg.enabled || !pg || !pg->is_nccl || pg->world_size < 2 || pg->world_size > RT_OS_MAX_WORLD) return 0;
    uint32_t b = g_osg.env_bytes;
    if (rt_os_override(pg) && g_os_req_bytes[pg->pg_id] >= 0) {
        int64_t v = g_os_req_bytes[pg->pg_id];
        b = v > (int64_t)RT_OS_LIMIT_BYTES ? RT_OS_LIMIT_BYTES : (uint32_t)v;
    } else if (!g_osg.env_bytes_explicit && rt_os_override(pg) && g_os_req_mask[pg->pg_id] >= 0 &&
               !((uint32_t)g_os_req_mask[pg->pg_id] & RT_OS_T_MULTIMEM) && b > RT_OS_DEFAULT_BYTES) {
        b = RT_OS_DEFAULT_BYTES;
    }
    return b;
}

/* RtFxHdr.os_bytes: this rank's byte threshold for pg (0 = off / unsupported here). The module (and the shared setup
 * buffers) load only for groups that opted in to graph collectives, and never during a capture (review LOW-5); a rank
 * that cannot load them advertises 0, so the group agrees on "off". */
static uint32_t rt_os_req_bytes(RtState *st, const RtDistGroup *pg) {
    if (rt_os_cfg_bytes(st, pg) == 0 || rt_dist_graph_req(st, pg) == 0) return 0;
    if (!g_osg.mod && (st->cu.is_capturing || !rt_os_load_module(st))) return 0;
    /* Re-read after rt_os_load_module in case multimem PTX failed to load and downgraded env_bytes to 64 KiB. */
    return rt_os_cfg_bytes(st, pg);
}

/* Wave 6 default crossover by world size, measured on the 8x A100 PCIe host. */
static int64_t rt_ts_default_bytes(int W) {
    return W >= 8 ? 4096 : (W >= 6 ? 16384 : (W >= 3 ? 32768 : 0));
}

/* RtFxHdr.os_two (W5+W6 unified): this rank's two-shot crossover for pg, 0 when one-shot is off, host transport is
 * not offered, W < 3, or the two-shot module did not load. */
static uint32_t rt_os_req_mask(RtState *st, const RtDistGroup *pg);
static uint32_t rt_os_req_two(RtState *st, const RtDistGroup *pg) {
    if (rt_os_req_bytes(st, pg) == 0 || !(rt_os_req_mask(st, pg) & RT_OS_T_HOST) || !g_osg.ts_mod || pg->world_size < 3)
        return 0;
    int id = pg->pg_id;
    if (id >= 0 && id < RT_MAX_DIST_GROUPS && g_ts_req_gen[id] == g_dist_close_gen[id] + 1u && g_ts_req_bytes[id] >= 0) {
        int64_t v = g_ts_req_bytes[id];
        return v > (int64_t)RT_OS_LIMIT_BYTES + 1 ? RT_OS_LIMIT_BYTES + 1u : (uint32_t)v;
    }
    const char *env = getenv("ALIEN_ML_DIST_TWOSHOT_BYTES");
    if (env && *env) return g_osg.ts_env_bytes;
    return (uint32_t)rt_ts_default_bytes(pg->world_size);
}

/* RtFxHdr.os_tmask: transports this rank can provide for pg. */
static uint32_t rt_os_req_mask(RtState *st, const RtDistGroup *pg) {
    rt_os_resolve(st);
    if (!g_osg.enabled || !pg) return 0;
    uint32_t m = g_osg.env_mask;
    if (rt_os_override(pg) && g_os_req_mask[pg->pg_id] >= 0) m = (uint32_t)g_os_req_mask[pg->pg_id] & g_osg.env_mask;
    return m;
}

static uint64_t rt_os_host(RtState *st) {
    rt_os_resolve(st);
    return g_osg.enabled ? g_osg.host_id : 0;
}

/* The live, ready channel of pg (NULL otherwise). */
static RtOsChan *rt_os_chan(const RtDistGroup *pg) {
    if (!pg || pg->pg_id < 0 || pg->pg_id >= RT_MAX_DIST_GROUPS) return NULL;
    RtOsChan *c = &g_os[pg->pg_id];
    if (c->state != RT_OS_READY || c->gen != g_dist_close_gen[pg->pg_id]) return NULL;
    return c;
}

static volatile uint32_t *rt_os_hwords(const RtOsChan *c) {
    return (volatile uint32_t *)c->hctl;
}

/* Releases every resource of c (the caller made sure nothing can still run on it). */
static void rt_os_free(RtState *st, RtOsChan *c) {
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    bool cuda_ok = st && st->is_cuda && st->cu.loaded && !st->poisoned && !cap_blocked;
    for (int q = 0; q < RT_OS_MAX_WORLD; ++q) {
        if (c->peer[q] && cuda_ok && g_osg.cuIpcCloseMemHandle) (void)g_osg.cuIpcCloseMemHandle(c->peer[q]);
        c->peer[q] = 0;
    }
    if (c->preg && cuda_ok && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(c->preg);
    c->preg = 0;
    if (c->mc_sock_fd1 > 0) { close(c->mc_sock_fd1 - 1); c->mc_sock_fd1 = 0; }
    if (c->mc_exp_fd1 > 0) { close(c->mc_exp_fd1 - 1); c->mc_exp_fd1 = 0; }
    if (c->mc_va && cuda_ok) {
        if (g_osg.cuMemUnmap) (void)g_osg.cuMemUnmap(c->mc_va, c->mc_bytes);
        if (g_osg.cuMemAddressFree) (void)g_osg.cuMemAddressFree(c->mc_va, c->mc_bytes);
    }
    c->mc_va = 0;
    if (c->uc_va && cuda_ok) {
        if (g_osg.cuMemUnmap) (void)g_osg.cuMemUnmap(c->uc_va, c->mc_bytes);
        if (g_osg.cuMemAddressFree) (void)g_osg.cuMemAddressFree(c->uc_va, c->mc_bytes);
    }
    c->uc_va = 0;
    if (c->mc_bound && c->mc_h && cuda_ok && g_osg.cuMulticastUnbind)
        (void)g_osg.cuMulticastUnbind(c->mc_h, c->mc_dev, 0, c->mc_bytes);
    c->mc_bound = false;
    if (c->mc_phys_h && cuda_ok && g_osg.cuMemRelease) (void)g_osg.cuMemRelease(c->mc_phys_h);
    c->mc_phys_h = 0;
    if (c->mc_h && cuda_ok && g_osg.cuMemRelease) (void)g_osg.cuMemRelease(c->mc_h);
    c->mc_h = 0;
    if (c->shm_reg && cuda_ok && g_osg.cuMemHostUnregister) (void)g_osg.cuMemHostUnregister(c->shm_map);
    /* Keep still-CUDA-registered host mappings mapped under stuck capture to avoid GPU DMA page faults. */
    if (c->shm_map && (!c->shm_reg || !cap_blocked)) munmap(c->shm_map, c->shm_bytes);
    c->shm_reg = false;
    c->shm_map = NULL;
    if (c->shm_linked) shm_unlink(c->shm_name);
    c->shm_linked = false;
    if (c->ctl && cuda_ok && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(c->ctl);
    c->ctl = 0;
    if (c->hctl) {
        if (g_osg.cuMemFreeHost && cuda_ok) (void)g_osg.cuMemFreeHost(c->hctl);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle(c->hctl);
    }
    c->hctl = NULL;
    c->hctl_dev = 0;
}

static bool rt_os_quiet(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->poisoned) return false;
    if (st->cu.is_capturing || st->cu.capture_stuck) return false; /* querying the capturing stream would invalidate the capture (LOW-4) */
    rt_nccl_p2p_resolve(st); /* before the comm-lane probe, which needs cuStreamQuery */
    if (rt_streams_comm_wedged() || !rt_streams_comm_idle(st)) return false;
    if (g_nccl_p2p.cuStreamQuery && g_nccl_p2p.cuStreamQuery(st->cu.stream) != CUDA_SUCCESS) return false;
    return true;
}

/* Frees parked channels once nothing can run on them any more. */
static void rt_os_reap(RtState *st) {
    if (g_os_n_parked == 0 || !rt_os_quiet(st)) return;
    for (int i = 0; i < g_os_n_parked; ++i) rt_os_free(st, &g_os_parked[i]);
    g_os_n_parked = 0;
}

/* Frees c now when nothing can be running (session stream and comm lanes idle), else parks it for rt_os_reap
 * (cuMemFree / unregister / IPC close can synchronize the device: never behind a possibly stuck kernel). */
static void rt_os_park_or_free(RtState *st, RtOsChan *c) {
    if (c->shm_linked) { /* host-only resources never touch device state: release now across all paths (LOW-7/L2) */
        shm_unlink(c->shm_name);
        c->shm_linked = false;
    }
    if (c->mc_sock_fd1 > 0) { close(c->mc_sock_fd1 - 1); c->mc_sock_fd1 = 0; }
    if (c->mc_exp_fd1 > 0) { close(c->mc_exp_fd1 - 1); c->mc_exp_fd1 = 0; }
    if (rt_os_quiet(st)) {
        rt_os_free(st, c);
    } else if (g_os_n_parked < RT_OS_MAX_PARKED) {
        g_os_parked[g_os_n_parked++] = *c;
        g_osg.n_parked++;
    } else {
        bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
        if (c->shm_linked) shm_unlink(c->shm_name);
        /* Keep still-CUDA-registered host mappings mapped under stuck capture to avoid GPU DMA page faults. */
        if (c->shm_map && (!c->shm_reg || !cap_blocked)) munmap(c->shm_map, c->shm_bytes);
        if (c->hctl && cap_blocked) (void)rt_cublas_defer_stuck_handle(c->hctl);
        g_osg.n_leaked++;
    }
    memset(c, 0, sizeof(*c));
}

/* Closes pg's channel (group close / failed setup). Raises the abort word first so an in-flight kernel exits. */
static void rt_os_close_chan(RtState *st, RtOsChan *c) {
    bool any = c->hctl || c->shm_map || c->preg || c->ctl || c->mc_va || c->uc_va || c->mc_h || c->mc_phys_h || c->mc_sock_fd1 || c->mc_exp_fd1;
    for (int q = 0; q < RT_OS_MAX_WORLD && !any; ++q) any = c->peer[q] != 0;
    if (!any) {
        memset(c, 0, sizeof(*c));
        return;
    }
    if (c->hctl) rt_os_hwords(c)[0] = 1u;
    rt_os_park_or_free(st, c);
}

/* rt_dist_close_group hook. */
static void rt_os_group_closing(int pg_id) {
    if (pg_id < 0 || pg_id >= RT_MAX_DIST_GROUPS) return;
    RtState *st = g_osg.st;
    rt_os_close_chan(st, &g_os[pg_id]);
    rt_os_reap(st);
}

static void rt_os_cleanup_all(RtState *st) {
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) rt_os_close_chan(st, &g_os[i]);
    rt_os_reap(st);
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    if (g_os_n_parked > 0) {
        for (int i = 0; i < g_os_n_parked; ++i) {
            if (g_os_parked[i].shm_linked) shm_unlink(g_os_parked[i].shm_name);
            /* Keep still-CUDA-registered host mappings mapped under stuck capture to avoid GPU DMA page faults. */
            if (g_os_parked[i].shm_map && (!g_os_parked[i].shm_reg || !cap_blocked))
                munmap(g_os_parked[i].shm_map, g_os_parked[i].shm_bytes);
            if (g_os_parked[i].hctl && cap_blocked)
                (void)rt_cublas_defer_stuck_handle(g_os_parked[i].hctl);
        }
        g_osg.n_leaked += (uint64_t)g_os_n_parked;
        g_os_n_parked = 0;
    }
    bool q = rt_os_quiet(st);
    if (g_osg.gscratch && q && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(g_osg.gscratch);
    g_osg.gscratch = 0;
    if (g_osg.gstage) {
        if (q && g_osg.cuMemFreeHost) (void)g_osg.cuMemFreeHost(g_osg.gstage);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle(g_osg.gstage);
    }
    g_osg.gstage = NULL;
    if (g_osg.mod) {
        if (st && st->cu.cuModuleUnload && q) (void)st->cu.cuModuleUnload(g_osg.mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)g_osg.mod);
    }
    if (g_osg.ts_mod) {
        if (st && st->cu.cuModuleUnload && q) (void)st->cu.cuModuleUnload(g_osg.ts_mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)g_osg.ts_mod);
    }
    if (g_osg.mm_mod) {
        if (st && st->cu.cuModuleUnload && q) (void)st->cu.cuModuleUnload(g_osg.mm_mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)g_osg.mm_mod);
    }
    g_osg.mod = NULL;
    g_osg.ts_mod = NULL;
    g_osg.mm_mod = NULL;
    g_osg.mm_f32 = NULL;
    g_osg.mm_bf16 = NULL;
    g_osg.mm_bar = NULL;
    g_osg.mod_tried = false;
}

/* One bounded setup all-gather of RT_OS_REC bytes per rank through the group communicator. */
static bool rt_os_allgather(RtState *st, RtDistGroup *pg, const void *rec, char *errcode, char *errbuf, size_t errsz) {
    uint8_t *h = (uint8_t *)g_osg.gstage;
    CUdeviceptr scratch = g_osg.gscratch;
    memcpy(h + RT_OS_HCTL_SEND, rec, RT_OS_REC);
    CUstream s = st->cu.stream;
    if (st->cu.cuMemcpyHtoDAsync_v2(scratch, h + RT_OS_HCTL_SEND, RT_OS_REC, s) != CUDA_SUCCESS) {
        /* Peers block in this all-gather: abort like a failed exchange staging copy. */
        rt_nccl_abort_comm(pg);
        rt_dist_abort_group(pg);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "one-shot setup staging copy failed");
        return false;
    }
    rt_nccl_mark_launch(st);
    if (g_nccl.ncclAllGather((const void *)(uintptr_t)scratch, (void *)(uintptr_t)(scratch + RT_OS_REC),
                             RT_OS_REC, ncclUint8, pg->nccl_comm, s) != ncclSuccess) {
        rt_nccl_abort_comm(pg);
        rt_dist_abort_group(pg);
        strcpy(errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "one-shot setup all-gather failed");
        return false;
    }
    if (st->cu.cuMemcpyDtoHAsync_v2(h + RT_OS_HCTL_RECV, scratch + RT_OS_REC, (size_t)RT_OS_REC * (size_t)pg->world_size,
                                    s) != CUDA_SUCCESS) {
        /* The peers continue the setup sequence on this communicator: abort it, like rt_fx_exchange (LOW-3). */
        rt_nccl_abort_comm(pg);
        rt_dist_abort_group(pg);
        if (!st->poisoned && rt_cuda_sync(st) != CUDA_SUCCESS) st->poisoned = true;
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "one-shot setup readback enqueue failed; communicator aborted");
        return false;
    }
    return rt_nccl_wait(st, pg, "one-shot channel setup", errcode, errbuf, errsz);
}

typedef struct {
    uint32_t magic;
    int32_t rank;
    uint32_t transport;
    uint32_t ok;            /* exchange 2: local success bit */
    uint64_t gen_tag;       /* agreed setup id (pg, threshold, transport): sanity */
    char shm_name[64];
    RtCuIpcMemHandle ipc;
    uint64_t nonce;         /* host transport: random token rank 0 also wrote into the segment (checked after mmap) */
    int32_t pid;            /* OS pid for SO_PEERCRED authentication on SCM_RIGHTS multicast fd transfer */
    uint8_t pad[RT_OS_REC - 88 - 64 - 8 - 4];
} RtOsRec;

_Static_assert(sizeof(RtOsRec) == RT_OS_REC, "RtOsRec wire size");
_Static_assert(RT_OS_HCTL_RECV + RT_OS_REC * RT_OS_MAX_WORLD <= RT_OS_HCTL_BYTES, "setup staging fits the control page");

static void rt_os_reason(RtOsChan *c, const char *r) {
    snprintf(c->reason, sizeof(c->reason), "%s", r);
    snprintf(g_osg.last_reason, sizeof(g_osg.last_reason), "%s", r);
}

/* Local preparation of transport t before exchange 1 (rank 0 creates the host segment). */
static bool rt_os_prepare(RtState *st, RtDistGroup *pg, RtOsChan *c, uint32_t t, RtOsRec *rec) {
    size_t data = 2u * (size_t)c->W * (size_t)c->slot;
    size_t region = data + 2u * RT_OS_FLAG_BYTES; /* one-shot / phase-1 flags, then the W5 two-shot phase-2 flags */
    c->foff = data;
    if (t == RT_OS_T_HOST) {
        /* Wave 6: two-shot reduced chunks (one 256-aligned slot per owner and parity, >= ceil(slot / W) + 16 bytes)
         * and their flags follow the one-shot flags; the nonce word moves to the end. */
        c->cslot = ((c->slot / (uint64_t)c->W) + 16u + 255u) & ~(uint64_t)255u;
        c->roff = region;
        c->f2off = c->roff + 2u * (uint64_t)c->W * c->cslot;
        region = (size_t)(c->f2off + RT_OS_FLAG_BYTES);
        c->nonce_off = region;
        c->shm_bytes = (region + 64u + 4095u) & ~(size_t)4095u; /* + the nonce word after the flags */
        if (pg->rank != 0) return true;
        static _Atomic uint32_t ctr = 0;
        uint32_t id = atomic_fetch_add_explicit(&ctr, 1u, memory_order_relaxed) + 1u;
        snprintf(c->shm_name, sizeof(c->shm_name), "/alien-os-%d-%d-%" PRIu64 "-%u", (int)getpid(), pg->pg_id,
                 g_dist_close_gen[pg->pg_id], id);
        int fd = shm_open(c->shm_name, O_RDWR | O_CREAT | O_EXCL, 0600);
        if (fd < 0) return false;
        c->shm_linked = true;
        bool ok = ftruncate(fd, (off_t)c->shm_bytes) == 0;
        if (ok) {
            void *m = mmap(NULL, c->shm_bytes, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
            if (m == MAP_FAILED) ok = false;
            else c->shm_map = m;
        }
        close(fd);
        if (ok) {
            uint64_t nonce = 0;
            FILE *ur = fopen("/dev/urandom", "rb");
            if (!ur || fread(&nonce, sizeof(nonce), 1, ur) != 1) nonce = (uint64_t)rt_fx_now_ns() ^ ((uint64_t)getpid() << 32);
            if (ur) fclose(ur);
            nonce |= 1u;
            memcpy((uint8_t *)c->shm_map + region, &nonce, sizeof(nonce));
            rec->nonce = nonce;
            snprintf(rec->shm_name, sizeof(rec->shm_name), "%s", c->shm_name);
        }
        return ok;
    }
    /* p2p: own region in device memory, zeroed, exported */
    c->preg_bytes = region;
    if (st->cu.cuMemAlloc_v2(&c->preg, region) != CUDA_SUCCESS || !c->preg) {
        c->preg = 0;
        return false;
    }
    if (st->cu.cuMemsetD8Async(c->preg, 0, region, st->cu.stream) != CUDA_SUCCESS) return false;
    if (st->cu.cuStreamSynchronize(st->cu.stream) != CUDA_SUCCESS) return false; /* local memset only: the stream is idle */
    return g_osg.cuIpcGetMemHandle(&rec->ipc, c->preg) == CUDA_SUCCESS;
}

/* After exchange 1: map the peers' buffers. */
static bool rt_os_open(RtOsChan *c, uint32_t t, const RtOsRec *all, int rank) {
    if (t == RT_OS_T_HOST) {
        if (rank != 0) {
            if (all[0].shm_name[0] != '/' || all[0].shm_name[1] == '\0' ||
                memchr(all[0].shm_name, '\0', sizeof(all[0].shm_name)) == NULL ||
                strchr(all[0].shm_name + 1, '/') != NULL) return false;
            snprintf(c->shm_name, sizeof(c->shm_name), "%s", all[0].shm_name);
            int sflags = O_RDWR;
#ifdef O_NOFOLLOW
            sflags |= O_NOFOLLOW;
#endif
            int fd = shm_open(c->shm_name, sflags, 0600);
            if (fd < 0) return false;
            struct stat sb;
            bool ok = fstat(fd, &sb) == 0 && S_ISREG(sb.st_mode) && sb.st_uid == geteuid() &&
                      (sb.st_mode & 0077) == 0 && sb.st_size >= 0 && (size_t)sb.st_size == c->shm_bytes;
            if (ok) {
                void *m = mmap(NULL, c->shm_bytes, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
                if (m == MAP_FAILED) ok = false;
                else c->shm_map = m;
            }
            close(fd);
            if (!ok) return false;
            uint64_t tok = 0;
            memcpy(&tok, (uint8_t *)c->shm_map + c->nonce_off, sizeof(tok));
            if (tok == 0 || tok != all[0].nonce) return false; /* not the segment rank 0 just created */
        }
        if (!c->shm_map || g_osg.cuMemHostRegister(c->shm_map, c->shm_bytes, 0x1u | 0x2u) != CUDA_SUCCESS) return false;
        c->shm_reg = true;
        if (g_osg.cuMemHostGetDevicePointer(&c->shm_dev, c->shm_map, 0) != CUDA_SUCCESS || !c->shm_dev) return false;
        c->rbase = c->shm_dev;
        c->w[0] = c->shm_dev;
        c->nw = 1;
        return true;
    }
    c->rbase = c->preg;
    c->nw = 0;
    for (int q = 0; q < c->W; ++q) {
        if (q == rank) continue;
        CUdeviceptr p = 0;
        if (g_osg.cuIpcOpenMemHandle(&p, all[q].ipc, 1u /* LAZY_ENABLE_PEER_ACCESS */) != CUDA_SUCCESS || !p) return false;
        c->peer[q] = p;
        c->w[c->nw++] = p;
    }
    return true;
}

/* Undoes a failed transport attempt (both exchanges completed on every rank, so no peer still opens our buffers
 * except through mappings it closes itself). */
static void rt_os_unprepare(RtState *st, RtOsChan *c) {
    RtOsChan t;
    memset(&t, 0, sizeof(t));
    memcpy(t.peer, c->peer, sizeof(t.peer));
    t.preg = c->preg;
    t.shm_map = c->shm_map;
    t.shm_bytes = c->shm_bytes;
    t.shm_reg = c->shm_reg;
    t.shm_linked = c->shm_linked;
    memcpy(t.shm_name, c->shm_name, sizeof(t.shm_name));
    t.mc_h = c->mc_h;
    t.mc_phys_h = c->mc_phys_h;
    t.uc_va = c->uc_va;
    t.mc_va = c->mc_va;
    t.mc_bytes = c->mc_bytes;
    t.mc_dev = c->mc_dev;
    t.mc_bound = c->mc_bound;
    t.mc_sock_fd1 = c->mc_sock_fd1;
    t.mc_exp_fd1 = c->mc_exp_fd1;
    memset(c->peer, 0, sizeof(c->peer));
    c->preg = 0;
    c->shm_map = NULL;
    c->shm_reg = false;
    c->shm_linked = false;
    c->shm_dev = 0;
    c->mc_h = 0;
    c->mc_phys_h = 0;
    c->uc_va = 0;
    c->mc_va = 0;
    c->mc_bytes = 0;
    c->mc_bound = false;
    c->mc_htype = 0;
    c->mc_sock_fd1 = 0;
    c->mc_exp_fd1 = 0;
    memset(c->w, 0, sizeof(c->w));
    c->nw = 0;
    c->rbase = 0;
    bool any = t.preg || t.shm_map || t.shm_linked || t.mc_va || t.uc_va || t.mc_h || t.mc_phys_h ||
               t.mc_sock_fd1 || t.mc_exp_fd1;
    for (int q = 0; q < RT_OS_MAX_WORLD && !any; ++q) any = t.peer[q] != 0;
    if (any) rt_os_park_or_free(st, &t); /* never a cuMemFree behind a busy lane (another group's async work) */
}

/* Abstract Unix socket SCM_RIGHTS fd transfer for single-node CUDA multicast POSIX_FD handles (0 /tmp residue). */
static bool rt_os_mm_send_fd(int sock, int fd) {
    char b = 'M';
    struct iovec iov = { &b, 1 };
    union { char buf[CMSG_SPACE(sizeof(int))]; struct cmsghdr align; } u;
    memset(&u, 0, sizeof(u));
    struct msghdr msg;
    memset(&msg, 0, sizeof(msg));
    msg.msg_iov = &iov;
    msg.msg_iovlen = 1;
    msg.msg_control = u.buf;
    msg.msg_controllen = sizeof(u.buf);
    struct cmsghdr *cm = CMSG_FIRSTHDR(&msg);
    cm->cmsg_level = SOL_SOCKET;
    cm->cmsg_type = SCM_RIGHTS;
    cm->cmsg_len = CMSG_LEN(sizeof(int));
    memcpy(CMSG_DATA(cm), &fd, sizeof(int));
    return sendmsg(sock, &msg, MSG_NOSIGNAL) == 1;
}

static int rt_os_mm_recv_fd(int sock) {
    char b = 0;
    struct iovec iov = { &b, 1 };
    union { char buf[CMSG_SPACE(sizeof(int))]; struct cmsghdr align; } u;
    memset(&u, 0, sizeof(u));
    struct msghdr msg;
    memset(&msg, 0, sizeof(msg));
    msg.msg_iov = &iov;
    msg.msg_iovlen = 1;
    msg.msg_control = u.buf;
    msg.msg_controllen = sizeof(u.buf);
    if (recvmsg(sock, &msg, 0) != 1) return -1;
    struct cmsghdr *cm = CMSG_FIRSTHDR(&msg);
    if (!cm || cm->cmsg_level != SOL_SOCKET || cm->cmsg_type != SCM_RIGHTS || cm->cmsg_len != CMSG_LEN(sizeof(int)))
        return -1;
    int fd = -1;
    memcpy(&fd, CMSG_DATA(cm), sizeof(int));
    return fd;
}

static size_t rt_os_align_sz(size_t n, size_t g) {
    return g > 1u ? ((n + g - 1u) / g) * g : n;
}

/* Multicast phase 1 (before Exchange 1): rank 0 creates cuMulticastCreate, exports shareable handle, adds dev 0. */
static bool rt_os_mm_prepare(RtState *st, RtDistGroup *pg, RtOsChan *c, RtOsRec *rec) {
    if (!g_osg.mm_avail || !g_osg.mm_mod) return false;
    c->foff = 2u * c->slot;
    c->mc_dev = st->cu.dev;
    if (pg->rank != 0) return true;
    uint32_t try_ht[2];
    int ntry = 0;
    /* Single-node POSIX_FD needs no IMEX daemon; fall back to FABRIC if POSIX_FD is unsupported. */
    if (g_osg.mm_has_posix) try_ht[ntry++] = 0x1u;
    if (g_osg.mm_has_fabric) try_ht[ntry++] = 0x8u;
    size_t min_bytes = (size_t)c->foff + 1024u;
    for (int hi = 0; hi < ntry; ++hi) {
        uint32_t ht = try_ht[hi];
        RtCuMulticastProp mp;
        memset(&mp, 0, sizeof(mp));
        mp.numDevices = (unsigned int)c->W;
        mp.size = min_bytes;
        mp.handleTypes = (unsigned long long)ht;
        size_t g_min = 0, g_mem = 0;
        /* Use CU_MULTICAST_GRANULARITY_MINIMUM (0) and CU_MEM_ALLOC_GRANULARITY_MINIMUM (0) to avoid multi-100 MiB bloat. */
        if (g_osg.cuMulticastGetGranularity(&g_min, &mp, 0) != CUDA_SUCCESS || g_min == 0) continue;
        RtCuMemAllocProp ap;
        memset(&ap, 0, sizeof(ap));
        ap.type = 1;
        ap.requestedHandleTypes = (int)ht;
        ap.location.type = 1;
        ap.location.id = (int)st->cu.dev;
        if (g_osg.cuMemGetAllocationGranularity(&g_mem, &ap, 0) != CUDA_SUCCESS || g_mem == 0) g_mem = g_min;
        size_t gran = g_min > g_mem ? g_min : g_mem;
        mp.size = rt_os_align_sz(min_bytes, gran);
        RtCuMemHandle mh = 0;
        if (g_osg.cuMulticastCreate(&mh, &mp) != CUDA_SUCCESS || !mh) continue;
        if (g_osg.cuMulticastAddDevice(mh, st->cu.dev) != CUDA_SUCCESS) {
            (void)g_osg.cuMemRelease(mh);
            continue;
        }
        if (ht == 0x8u) {
            char fbuf[64];
            memset(fbuf, 0, sizeof(fbuf));
            if (g_osg.cuMemExportToShareableHandle(fbuf, mh, 0x8, 0) != CUDA_SUCCESS) {
                (void)g_osg.cuMemRelease(mh);
                continue;
            }
            memcpy(rec->ipc.reserved, fbuf, 64);
        } else {
            int exp_fd = -1;
            if (g_osg.cuMemExportToShareableHandle(&exp_fd, mh, 0x1, 0) != CUDA_SUCCESS || exp_fd < 0) {
                (void)g_osg.cuMemRelease(mh);
                continue;
            }
            int ls = socket(AF_UNIX, SOCK_STREAM, 0);
            if (ls < 0) {
                close(exp_fd);
                (void)g_osg.cuMemRelease(mh);
                continue;
            }
            static _Atomic uint32_t mm_ctr = 0;
            uint32_t mm_id = atomic_fetch_add_explicit(&mm_ctr, 1u, memory_order_relaxed) + 1u;
            char sname[64];
            snprintf(sname, sizeof(sname), "alien-mm-%d-%d-%" PRIu64 "-%u",
                     (int)getpid(), pg->pg_id, g_dist_close_gen[pg->pg_id], mm_id);
            struct sockaddr_un sa;
            memset(&sa, 0, sizeof(sa));
            sa.sun_family = AF_UNIX;
            sa.sun_path[0] = '\0'; /* abstract namespace: zero filesystem files */
            size_t slen = strlen(sname);
            memcpy(sa.sun_path + 1, sname, slen);
            socklen_t alen = (socklen_t)(offsetof(struct sockaddr_un, sun_path) + 1 + slen);
            if (bind(ls, (struct sockaddr *)&sa, alen) != 0 || listen(ls, 16) != 0) {
                close(ls);
                close(exp_fd);
                (void)g_osg.cuMemRelease(mh);
                continue;
            }
            c->mc_sock_fd1 = ls + 1;
            c->mc_exp_fd1 = exp_fd + 1;
            snprintf(rec->shm_name, sizeof(rec->shm_name), "%s", sname);
        }
        c->mc_h = mh;
        c->mc_bytes = mp.size;
        c->mc_htype = ht;
        rec->nonce = ((uint64_t)mp.size & 0x00ffffffffffffffULL) | ((uint64_t)ht << 56);
        return true;
    }
    return false;
}

/* Multicast phase 1.5 (after Exchange 1, before Exchange 1.5): import handle, add every device, allocate physical mem. */
static bool rt_os_mm_add_and_alloc(RtState *st, RtOsChan *c, const RtOsRec *all, int rank) {
    uint32_t ht = (uint32_t)(all[0].nonce >> 56);
    size_t sz = (size_t)(all[0].nonce & 0x00ffffffffffffffULL);
    if ((ht != 0x1u && ht != 0x8u) || sz < (size_t)c->foff + 1024u) return false;
    c->mc_bytes = sz;
    c->mc_htype = ht;
    c->mc_dev = st->cu.dev;
    if (ht == 0x1u) {
        if (rank == 0) {
            int ls = c->mc_sock_fd1 - 1, exp_fd = c->mc_exp_fd1 - 1;
            bool ok = (ls >= 0 && exp_fd >= 0);
            int served = 0;
#if defined(__linux__)
            uint32_t served_mask = 0u;
#endif
            uid_t my_uid = getuid();
            int64_t dl = rt_fx_now_ns() + 3000000000LL;
            while (ok && served < c->W - 1) {
                int64_t rem = (dl - rt_fx_now_ns()) / 1000000LL;
                if (rem <= 0) { ok = false; break; }
                struct pollfd pfd = { ls, POLLIN, 0 };
                int pr = poll(&pfd, 1, (int)(rem > 500 ? 500 : rem));
                if (pr <= 0) continue;
                int cs = accept(ls, NULL, NULL);
                if (cs < 0) continue;
                int matched_rank = -1;
#if defined(__linux__)
                struct ucred cred;
                socklen_t clen = sizeof(cred);
                if (getsockopt(cs, SOL_SOCKET, SO_PEERCRED, &cred, &clen) == 0 && clen == sizeof(cred) &&
                    cred.uid == my_uid && cred.pid > 0) {
                    for (int q = 1; q < c->W; ++q) {
                        if (!(served_mask & (1u << q)) && all[q].pid == (int32_t)cred.pid) {
                            matched_rank = q;
                            break;
                        }
                    }
                }
#else
                (void)my_uid;
                /* Non-Linux lacks SO_PEERCRED: fail closed so unauthenticated peers never receive fds. */
                ok = false;
#endif
                if (matched_rank < 0) {
                    close(cs);
                    continue;
                }
                bool sent = rt_os_mm_send_fd(cs, exp_fd);
                close(cs);
                if (!sent) { ok = false; break; }
#if defined(__linux__)
                served_mask |= (1u << matched_rank);
#endif
                served++;
            }
            if (c->mc_sock_fd1 > 0) { close(c->mc_sock_fd1 - 1); c->mc_sock_fd1 = 0; }
            if (c->mc_exp_fd1 > 0) { close(c->mc_exp_fd1 - 1); c->mc_exp_fd1 = 0; }
            if (!ok) return false;
        } else {
            if (!all[0].shm_name[0] || memchr(all[0].shm_name, '\0', sizeof(all[0].shm_name)) == NULL) return false;
            if (all[0].pid <= 0) return false;
            struct sockaddr_un sa;
            memset(&sa, 0, sizeof(sa));
            sa.sun_family = AF_UNIX;
            sa.sun_path[0] = '\0';
            size_t slen = strlen(all[0].shm_name);
            if (slen >= sizeof(sa.sun_path) - 1) return false;
            memcpy(sa.sun_path + 1, all[0].shm_name, slen);
            socklen_t alen = (socklen_t)(offsetof(struct sockaddr_un, sun_path) + 1 + slen);
            int cs = socket(AF_UNIX, SOCK_STREAM, 0);
            if (cs < 0) return false;
            struct timeval tv = { 2, 0 };
            (void)setsockopt(cs, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
            bool conn = false;
            for (int tries = 0; tries < 200; ++tries) {
                if (connect(cs, (struct sockaddr *)&sa, alen) == 0) { conn = true; break; }
                struct timespec sl = { 0, 10000000L };
                nanosleep(&sl, NULL);
            }
            bool peer_ok = false;
#if defined(__linux__)
            if (conn) {
                struct ucred cred;
                socklen_t clen = sizeof(cred);
                if (getsockopt(cs, SOL_SOCKET, SO_PEERCRED, &cred, &clen) == 0 && clen == sizeof(cred) &&
                    cred.uid == getuid() && (int32_t)cred.pid == all[0].pid) {
                    peer_ok = true;
                }
            }
#else
            (void)conn;
            /* Non-Linux lacks SO_PEERCRED: fail closed on POSIX fd multicast import. */
#endif
            int imp_fd = peer_ok ? rt_os_mm_recv_fd(cs) : -1;
            close(cs);
            if (imp_fd < 0) return false;
            CUresult cr = g_osg.cuMemImportFromShareableHandle(&c->mc_h, (void *)(uintptr_t)(unsigned int)imp_fd, 0x1);
            close(imp_fd);
            if (cr != CUDA_SUCCESS || !c->mc_h) { c->mc_h = 0; return false; }
            if (g_osg.cuMulticastAddDevice(c->mc_h, st->cu.dev) != CUDA_SUCCESS) return false;
        }
    } else {
        if (rank != 0) {
            char fbuf[64];
            memcpy(fbuf, all[0].ipc.reserved, 64);
            if (g_osg.cuMemImportFromShareableHandle(&c->mc_h, (void *)fbuf, 0x8) != CUDA_SUCCESS || !c->mc_h) {
                c->mc_h = 0;
                return false;
            }
            if (g_osg.cuMulticastAddDevice(c->mc_h, st->cu.dev) != CUDA_SUCCESS) return false;
        }
    }
    RtCuMemAllocProp ap;
    memset(&ap, 0, sizeof(ap));
    ap.type = 1;
    ap.requestedHandleTypes = (int)ht;
    ap.location.type = 1;
    ap.location.id = (int)st->cu.dev;
    if (g_osg.cuMemCreate(&c->mc_phys_h, c->mc_bytes, &ap, 0) != CUDA_SUCCESS || !c->mc_phys_h) {
        c->mc_phys_h = 0;
        return false;
    }
    return true;
}

/* Multicast phase 2 (only after Exchange 1.5 proved ALL W devices were added): bind physical mem, map UC & MC VAs, zero. */
static bool rt_os_mm_bind_and_map(RtState *st, RtOsChan *c) {
    if (g_osg.cuMulticastBindMem(c->mc_h, 0, c->mc_phys_h, 0, c->mc_bytes, 0) != CUDA_SUCCESS) return false;
    c->mc_bound = true;
    size_t g_min = 0, g_mem = 0;
    RtCuMulticastProp mp;
    memset(&mp, 0, sizeof(mp));
    mp.numDevices = (unsigned int)c->W;
    mp.size = c->mc_bytes;
    mp.handleTypes = (unsigned long long)c->mc_htype;
    (void)g_osg.cuMulticastGetGranularity(&g_min, &mp, 0);
    RtCuMemAllocProp ap;
    memset(&ap, 0, sizeof(ap));
    ap.type = 1;
    ap.requestedHandleTypes = (int)c->mc_htype;
    ap.location.type = 1;
    ap.location.id = (int)st->cu.dev;
    (void)g_osg.cuMemGetAllocationGranularity(&g_mem, &ap, 0);
    size_t gran = g_min > g_mem ? g_min : g_mem;
    if (gran == 0) gran = 2u * 1024u * 1024u;
    RtCuMemAccessDesc desc;
    memset(&desc, 0, sizeof(desc));
    desc.location.type = 1;
    desc.location.id = (int)st->cu.dev;
    desc.flags = 3;
    if (g_osg.cuMemAddressReserve(&c->uc_va, c->mc_bytes, gran, 0, 0) != CUDA_SUCCESS || !c->uc_va) {
        c->uc_va = 0;
        return false;
    }
    if (g_osg.cuMemMap(c->uc_va, c->mc_bytes, 0, c->mc_phys_h, 0) != CUDA_SUCCESS) {
        (void)g_osg.cuMemAddressFree(c->uc_va, c->mc_bytes);
        c->uc_va = 0;
        return false;
    }
    if (g_osg.cuMemSetAccess(c->uc_va, c->mc_bytes, &desc, 1) != CUDA_SUCCESS) return false;
    if (g_osg.cuMemAddressReserve(&c->mc_va, c->mc_bytes, gran, 0, 0) != CUDA_SUCCESS || !c->mc_va) {
        c->mc_va = 0;
        return false;
    }
    if (g_osg.cuMemMap(c->mc_va, c->mc_bytes, 0, c->mc_h, 0) != CUDA_SUCCESS) {
        (void)g_osg.cuMemAddressFree(c->mc_va, c->mc_bytes);
        c->mc_va = 0;
        return false;
    }
    if (g_osg.cuMemSetAccess(c->mc_va, c->mc_bytes, &desc, 1) != CUDA_SUCCESS) return false;
    if (st->cu.cuMemsetD8Async(c->uc_va, 0, c->mc_bytes, st->cu.stream) != CUDA_SUCCESS) return false;
    if (st->cu.cuStreamSynchronize(st->cu.stream) != CUDA_SUCCESS) return false;
    return true;
}

/* Collective channel setup (see the header comment). Never fails the caller: errors only disable the path. */
static void rt_os_setup(RtState *st, RtDistGroup *pg, char *errcode, char *errbuf, size_t errsz) {
    RtOsChan *c = &g_os[pg->pg_id];
    if (c->state != RT_OS_NONE || c->hctl) rt_os_close_chan(st, c);
    memset(c, 0, sizeof(*c));
    c->state = RT_OS_FAILED;
    c->gen = g_dist_close_gen[pg->pg_id];
    c->W = pg->world_size;
    c->rank = pg->rank;
    c->bytes = pg->fx_os_bytes;
    c->slot = ((uint64_t)c->bytes + 255u) & ~(uint64_t)255u;
    g_osg.st = st;
    g_osg.n_setups++;
    if (rt_dist_fault_take(RT_DIST_FAULT_ONESHOT_SETUP_SKIP, pg->rank)) {
        /* Test only: this rank dies in the setup (its communicator goes away, no exchange joined). */
        rt_os_reason(c, "fault");
        rt_nccl_abort_comm(pg);
        rt_dist_abort_group(pg);
        if (errcode && errbuf) {
            snprintf(errcode, 64, "ERR_DIST_FAULT_INJECTED");
            snprintf(errbuf, errsz, "injected: crashed out of the one-shot channel setup (DIST_FAULT oneshot_setup_skip)");
        }
        return;
    }
    char ec[64] = {0}, eb[256] = {0};
    /* Per-channel control words; a local failure still joins both exchanges (through the shared setup buffers that
     * advertising a non-zero threshold required) and votes ok = 0, so every rank agrees on the outcome. */
    bool common = g_osg.gscratch && g_osg.gstage &&
                  st->cu.cuMemAlloc_v2(&c->ctl, 256) == CUDA_SUCCESS && c->ctl &&
                  g_osg.cuMemHostAlloc(&c->hctl, RT_OS_HCTL_BYTES, 0x2u /* DEVICEMAP */) == CUDA_SUCCESS && c->hctl &&
                  g_osg.cuMemHostGetDevicePointer(&c->hctl_dev, c->hctl, 0) == CUDA_SUCCESS;
    if (!g_osg.gscratch || !g_osg.gstage) {
        /* Unreachable: a rank advertises a non-zero threshold only with the shared buffers allocated. */
        rt_os_reason(c, "alloc");
        rt_os_close_chan(st, c);
        c->state = RT_OS_FAILED;
        c->gen = g_dist_close_gen[pg->pg_id];
        return;
    }
    if (c->hctl) memset(c->hctl, 0, RT_OS_HCTL_BYTES);
    static const uint64_t ctl0[8] = { 1u, 0u, 0u, 0u, 0u, 0u, 0u, 0u }; /* epoch 1, done 0, poison 0, arrived 0 */
    bool ctl_ok = common && st->cu.cuMemcpyHtoDAsync_v2(c->ctl, ctl0, sizeof(ctl0), st->cu.stream) == CUDA_SUCCESS;
    uint32_t cand[3];
    int ncand = 0;
    uint32_t mask = pg->fx_os_tmask;
    if (mask & RT_OS_T_MULTIMEM) cand[ncand++] = RT_OS_T_MULTIMEM;
    if (rt_os_prefer_p2p(st)) {
        if (mask & RT_OS_T_P2P) cand[ncand++] = RT_OS_T_P2P;
        if (mask & RT_OS_T_HOST) cand[ncand++] = RT_OS_T_HOST;
    } else {
        if (mask & RT_OS_T_HOST) cand[ncand++] = RT_OS_T_HOST;
        if (mask & RT_OS_T_P2P) cand[ncand++] = RT_OS_T_P2P;
    }
    const char *why = "transport";
    for (int ci = 0; ci < ncand; ++ci) {
        uint32_t t = cand[ci];
        /* Agreed 64 KiB cutoff on non-multimem fallback (P2P or host) when multimem was negotiated (> 64 KiB). */
        if (t != RT_OS_T_MULTIMEM && (mask & RT_OS_T_MULTIMEM) && c->bytes > RT_OS_DEFAULT_BYTES) {
            c->bytes = RT_OS_DEFAULT_BYTES;
            c->slot = ((uint64_t)c->bytes + 255u) & ~(uint64_t)255u;
        }
        RtOsRec rec;
        memset(&rec, 0, sizeof(rec));
        rec.magic = RT_OS_MAGIC;
        rec.rank = pg->rank;
        rec.transport = t;
        rec.gen_tag = ((uint64_t)c->bytes << 8) ^ t;
        rec.pid = (int32_t)getpid();
        bool fault = ci == 0 && rt_dist_fault_take(RT_DIST_FAULT_ONESHOT_SETUP, pg->rank); /* test only */
        bool lok = ctl_ok && !fault &&
                   (t == RT_OS_T_MULTIMEM ? rt_os_mm_prepare(st, pg, c, &rec) : rt_os_prepare(st, pg, c, t, &rec));
        rec.ok = lok ? 1u : 0u;
        if (!rt_os_allgather(st, pg, &rec, ec, eb, sizeof(eb))) {
            why = "exchange";
            rt_os_unprepare(st, c);
            break;
        }
        const RtOsRec *all = (const RtOsRec *)((uint8_t *)g_osg.gstage + RT_OS_HCTL_RECV);
        RtOsRec *copy = (RtOsRec *)malloc(sizeof(RtOsRec) * (size_t)c->W);
        if (copy) memcpy(copy, all, sizeof(RtOsRec) * (size_t)c->W);
        bool sane = copy != NULL;
        for (int j = 0; sane && j < c->W; ++j) {
            if (copy[j].magic != RT_OS_MAGIC || copy[j].rank != j || copy[j].transport != t ||
                copy[j].gen_tag != rec.gen_tag) sane = false;
        }
        bool all1 = sane;
        for (int j = 0; all1 && j < c->W; ++j) all1 = copy[j].ok != 0;
        bool oko = false;
        if (t == RT_OS_T_MULTIMEM) {
            bool add_ok = all1 && rt_os_mm_add_and_alloc(st, c, copy, pg->rank);
            free(copy);
            /* Exchange 1.5: verify every rank added its device before any rank calls cuMulticastBindMem / cuMemMap. */
            RtOsRec r15;
            memset(&r15, 0, sizeof(r15));
            r15.magic = RT_OS_MAGIC;
            r15.rank = pg->rank;
            r15.transport = t;
            r15.gen_tag = rec.gen_tag;
            r15.ok = add_ok ? 1u : 0u;
            if (!rt_os_allgather(st, pg, &r15, ec, eb, sizeof(eb))) {
                why = "exchange";
                rt_os_unprepare(st, c);
                break;
            }
            const RtOsRec *all15 = (const RtOsRec *)((uint8_t *)g_osg.gstage + RT_OS_HCTL_RECV);
            bool all_added = true;
            for (int j = 0; j < c->W; ++j) {
                if (all15[j].magic != RT_OS_MAGIC || all15[j].rank != j || all15[j].ok == 0) all_added = false;
            }
            oko = all_added && rt_os_mm_bind_and_map(st, c);
        } else {
            oko = all1 && rt_os_open(c, t, copy, pg->rank);
            free(copy);
        }
        /* Exchange 2: every rank's mapping result. */
        RtOsRec r2;
        memset(&r2, 0, sizeof(r2));
        r2.magic = RT_OS_MAGIC;
        r2.rank = pg->rank;
        r2.transport = t;
        r2.gen_tag = rec.gen_tag;
        r2.ok = oko ? 1u : 0u;
        if (!rt_os_allgather(st, pg, &r2, ec, eb, sizeof(eb))) {
            why = "exchange";
            rt_os_unprepare(st, c);
            break;
        }
        const RtOsRec *all2 = (const RtOsRec *)((uint8_t *)g_osg.gstage + RT_OS_HCTL_RECV);
        bool every = true;
        for (int j = 0; j < c->W; ++j) {
            if (all2[j].magic != RT_OS_MAGIC || all2[j].rank != j || all2[j].ok == 0) every = false;
        }
        /* Every rank has mapped the segment now (or failed): rank 0 unlinks the name either way. */
        if (c->shm_linked) {
            shm_unlink(c->shm_name);
            c->shm_linked = false;
        }
        if (every) {
            c->transport = t;
            c->two = t == RT_OS_T_HOST ? pg->fx_os_two : 0u; /* agreed state at this verified exchange */
            c->state = RT_OS_READY;
            g_osg.last_transport = t;
            rt_os_reason(c, "none");
            return;
        }
        why = (t == RT_OS_T_MULTIMEM) ? (!all1 ? "mm_prepare" : "mm_map")
              : (!all1 ? (t == RT_OS_T_HOST ? "host_prepare" : "p2p_prepare")
                       : (t == RT_OS_T_HOST ? "host_map" : "p2p_open"));
        rt_os_unprepare(st, c);
    }
    rt_os_reason(c, ncand == 0 ? "transport" : why);
    rt_os_close_chan(st, c);
    c->state = RT_OS_FAILED;
    c->gen = g_dist_close_gen[pg->pg_id];
    snprintf(c->reason, sizeof(c->reason), "%s", g_osg.last_reason);
    if (ec[0] && errcode && errbuf) { /* a setup exchange failed: its communicator is aborted (see rt_os_after_exchange) */
        snprintf(errcode, 64, "%s", ec);
        snprintf(errbuf, errsz, "one-shot channel setup (pg %d): %s", pg->pg_id, eb);
    }
}

/* rt_fx_exchange hook, at the end of a verified exchange (agreed state just updated identically everywhere). Never in
 * a graph header exchange (CGRAPH_END verification / CGRAPH_RUN: the op code is verified identical, so every rank
 * skips together): a setup failure there must not reach a graph launch. Returns false iff the setup aborted the
 * group's communicator (a setup all-gather failed): the caller's exchange then fails with that error, so no caller
 * goes on to use the aborted communicator (review HIGH-1). */
static bool rt_os_after_exchange(RtState *st, RtDistGroup *pg, int op_code, char *errcode, char *errbuf, size_t errsz) {
    if (!pg || pg->pg_id < 0 || pg->pg_id >= RT_MAX_DIST_GROUPS || pg->aborted || !pg->nccl_comm) return true;
    if (op_code == RT_DIST_OP_GRAPH_RUN || op_code == RT_DIST_OP_GRAPH_CAPTURE || op_code == RT_DIST_OP_GRAPH_COMMIT) return true;
    if (pg->fx_graph_ok != 1u || pg->fx_os_bytes == 0 || pg->fx_os_tmask == 0) return true;
    if (pg->world_size < 2 || pg->world_size > RT_OS_MAX_WORLD || st->cu.is_capturing) return true;
    RtOsChan *c = &g_os[pg->pg_id];
    if (c->gen == g_dist_close_gen[pg->pg_id] && c->state != RT_OS_NONE) return true;
    rt_os_setup(st, pg, errcode, errbuf, errsz);
    if (pg->aborted || !pg->nccl_comm) {
        if (errcode && !errcode[0]) {
            strcpy(errcode, "ERR_DIST_GROUP_ABORTED");
            snprintf(errbuf, errsz, "one-shot channel setup aborted the communicator of pg %d", pg->pg_id);
        }
        return false;
    }
    return true;
}

/* Block count of a one-shot launch: a pure function of (bytes, transport), identical on every rank. */
static unsigned rt_os_blocks(uint32_t transport, size_t bytes) {
    if (bytes == 0) return 1u;
    if (transport == RT_OS_T_MULTIMEM) {
        /* NVSwitch-5 multimem geometry (1024 threads/CTA = 1 v4/thread across 1/4/16/32 SMs):
         * 1 CTA at <=16 KiB (0 tail atomics, 1 NVSwitch flag), 4 at <=64 KiB, 16 at <=256 KiB, 32 at 512 KiB. */
        if (bytes <= 16384u) return 1u;
        if (bytes <= 65536u) return 4u;
        if (bytes <= 262144u) return 16u;
        return 32u;
    }
    size_t nb = bytes / 4096u;
    size_t cap = transport == RT_OS_T_P2P ? (bytes >= 65536u ? 32u : 8u) : 16u;
    if (nb < 1) nb = 1;
    if (nb > cap) nb = cap;
    return (unsigned)nb;
}

/* Thread count for NVSwitch-5 multimem launches (pure function of bytes, identical on every rank). */
static unsigned rt_os_mm_threads(size_t bytes) {
    (void)bytes;
    return 1024u;
}

/* True iff a captured all-reduce of (bytes, dtype, op) takes the one-shot / multimem kernel on this group.
 * Agreed inputs only (channel state, threshold, the verified record); pointer alignment is always 256 B. */
static RtOsChan *rt_os_eligible(const RtDistGroup *pg, size_t bytes, int alien_dtype, int red_op,
                                CUdeviceptr in, CUdeviceptr out) {
    RtOsChan *c = rt_os_chan(pg);
    if (!c || bytes == 0 || bytes > (size_t)c->bytes) return NULL;
    if (alien_dtype != (int)DT_F32 && alien_dtype != (int)DT_BF16) return NULL;
    if (red_op != 0 && red_op != 2) return NULL;
    /* NVSwitch hardware SHARP supports add/max on bf16x2 and add on f32 (not f32 max). */
    if (c->transport == RT_OS_T_MULTIMEM && alien_dtype == (int)DT_F32 && red_op == 2) return NULL;
    if (((in | out) & 15u) != 0) return NULL;
    return c;
}

/* Device deadline of one spin: the group timeout + 1 s (the launch-wait cap for timeout 0). */
static int64_t rt_dg_timeout_ms(const RtDistGroup *pg); /* rt_dist_graph.h */
static uint64_t rt_os_tmo_ns(const RtDistGroup *pg) {
    int64_t t = rt_dg_timeout_ms(pg);
    if (t <= 0) t = rt_nccl_launch_wait_ms();
    if (t <= 0) t = 60000;
    if (t > 2592000000LL) t = 2592000000LL; /* 30 days: (t + 1000) * 1e6 must not wrap (review A LOW-2) */
    return (uint64_t)(t + 1000) * 1000000ull;
}

/* Unified W5+W6: true iff a one-shot-eligible all-reduce of `bytes` takes the two-shot kernel: host transport,
 * W >= 3, a whole number of 16-byte units, at least the agreed channel crossover c->two (negotiated via RtFxHdr.os_two
 * from DIST_TWOSHOT / ALIEN_ML_DIST_TWOSHOT_BYTES / rt_ts_default_bytes). */
static bool rt_os_twoshot(const RtDistGroup *pg, const RtOsChan *c, size_t bytes) {
    (void)pg;
    return c && c->transport == RT_OS_T_HOST && c->W >= 3 && c->cslot > 0 && g_osg.ts_f32 && g_osg.ts_bf16 &&
           c->two != 0u && bytes >= (size_t)c->two && bytes % 16u == 0 && bytes <= (size_t)c->bytes;
}

/* Wave 6 / W7 R2: block count of a two-shot launch, a pure function of bytes (and of the session's agreed ts_cap,
 * 0 = default 32): one block per 16 KiB, 1 to cap. A narrow grid keeps an all-reduce that runs concurrently with
 * GEMMs (Llama-3 mb=2 comm branch) from stalling them; the capture folds ts_cap into RtDgRec.aux, and keeping it on
 * RtState avoids cross-session data races when multiple contexts capture concurrently. */
static unsigned rt_ts_blocks(size_t bytes, unsigned ts_cap) {
    size_t nb = bytes / 16384u, cap = ts_cap ? ts_cap : 32u;
    if (nb < 1) nb = 1;
    if (nb > cap) nb = cap;
    return (unsigned)nb;
}

/* Wave 6: enqueues one two-shot all-reduce on stream s (capture). */
static bool rt_ts_launch(RtState *st, const RtDistGroup *pg, RtOsChan *c, CUdeviceptr in, CUdeviceptr out,
                         size_t bytes, int alien_dtype, int red_op, CUstream s) {
    CUfunction fn = alien_dtype == (int)DT_BF16 ? g_osg.ts_bf16 : g_osg.ts_f32;
    if (!fn) return false;
    uint32_t units = (uint32_t)(bytes / 16u), rank = (uint32_t)c->rank, W = (uint32_t)c->W, op = (uint32_t)red_op;
    uint64_t slot = c->slot, cslot = c->cslot, foff = c->foff, roff = c->roff, f2off = c->f2off, tmo = rt_os_tmo_ns(pg);
    CUdeviceptr base = c->shm_dev, ctl = c->ctl, hctl = c->hctl_dev;
    void *params[15] = { &in, &out, &base, &ctl, &hctl, &units, &slot, &cslot, &foff, &roff, &f2off, &tmo,
                         &rank, &W, &op };
    if (st->cu.cuLaunchKernel(fn, rt_ts_blocks(bytes, st->cu.ts_cap), 1u, 1u, 256u, 1u, 1u, 0, s, params, NULL) != CUDA_SUCCESS)
        return false;
    g_osg.n_ts_captured++;
    return true;
}

/* Enqueues one one-shot or NVSwitch-5 multimem all-reduce on stream s (capture). */
static bool rt_os_launch(RtState *st, const RtDistGroup *pg, RtOsChan *c, CUdeviceptr in, CUdeviceptr out,
                         size_t numel, int alien_dtype, int red_op, CUstream s) {
    if (c->transport == RT_OS_T_MULTIMEM) {
        uint64_t foff = c->foff, tmo = rt_os_tmo_ns(pg);
        uint32_t W = (uint32_t)c->W;
        CUdeviceptr uc = c->uc_va, mc = c->mc_va, ctl = c->ctl, hctl = c->hctl_dev;
        if (numel == 0) {
            if (!g_osg.mm_bar) return false;
            void *bp[7] = { &uc, &mc, &ctl, &hctl, &foff, &tmo, &W };
            return st->cu.cuLaunchKernel(g_osg.mm_bar, 1u, 1u, 1u, 1u, 1u, 1u, 0, s, bp, NULL) == CUDA_SUCCESS;
        }
        CUfunction mm_fn = alien_dtype == (int)DT_BF16 ? g_osg.mm_bf16 : g_osg.mm_f32;
        if (!mm_fn) return false;
        size_t bytes = numel * (alien_dtype == (int)DT_BF16 ? 2u : 4u);
        uint64_t n = (uint64_t)numel, slot = c->slot;
        uint32_t op = (uint32_t)red_op;
        void *mp[12] = { &in, &out, &uc, &mc, &ctl, &hctl, &n, &slot, &foff, &tmo, &W, &op };
        unsigned nb = rt_os_blocks(RT_OS_T_MULTIMEM, bytes);
        unsigned nth = rt_os_mm_threads(bytes);
        return st->cu.cuLaunchKernel(mm_fn, nb, 1u, 1u, nth, 1u, 1u, 0, s, mp, NULL) == CUDA_SUCCESS;
    }
    CUfunction fn = alien_dtype == (int)DT_BF16 ? g_osg.fn_bf16 : g_osg.fn_f32;
    if (!fn) return false;
    size_t bytes = numel * (alien_dtype == (int)DT_BF16 ? 2u : 4u);
    uint64_t n = (uint64_t)numel, slot = c->slot, foff = c->foff, tmo = rt_os_tmo_ns(pg);
    uint32_t rank = (uint32_t)c->rank, W = (uint32_t)c->W, nw = c->nw, op = (uint32_t)red_op, vec = 1u;
    CUdeviceptr ctl = c->ctl, hctl = c->hctl_dev, rbase = c->rbase;
    CUdeviceptr w[8];
    memcpy(w, c->w, sizeof(w));
    void *params[22] = { &in, &out, &rbase, &w[0], &w[1], &w[2], &w[3], &w[4], &w[5], &w[6], &w[7],
                         &ctl, &hctl, &n, &slot, &foff, &tmo, &rank, &W, &nw, &op, &vec };
    unsigned nb = rt_os_blocks(c->transport, bytes);
    return st->cu.cuLaunchKernel(fn, nb, 1u, 1u, 256u, 1u, 1u, 0, s, params, NULL) == CUDA_SUCCESS;
}

/* rt_dist_graph_wait hooks. Error word of pg's channel (0 = none). */
static uint32_t rt_os_error(const RtDistGroup *pg) {
    const RtOsChan *c = rt_os_chan(pg);
    return c ? rt_os_hwords(c)[1] : 0u;
}

static void rt_os_raise_abort(const RtDistGroup *pg) {
    const RtOsChan *c = rt_os_chan(pg);
    if (c) rt_os_hwords(c)[0] = 1u;
}

/* C4 coordinator: host progress words of pg's channel (rt_dist_oneshot_ptx.h): *entered / *done = epoch of the last
 * one-shot launch that passed its poison check / that completed. Returns false without a channel. */
static bool rt_os_progress(const RtDistGroup *pg, uint64_t *entered, uint64_t *done) {
    const RtOsChan *c = rt_os_chan(pg);
    if (!c || !c->hctl) return false;
    const volatile uint64_t *w = (const volatile uint64_t *)((const uint8_t *)c->hctl + 64);
    *entered = w[0];
    *done = w[1];
    return true;
}

/* ALIEN_ML_DIST_ONESHOT_MARKS=1 keeps the two replay marks around captured one-shot collectives (C3 clocking, for
 * A/B measurement); by default they carry none and the replay wait clocks them from the host progress words. Local
 * (it changes no kernel and no record). */
static bool rt_os_marks_env(void) {
    static _Atomic int v = -1;
    int cur = atomic_load_explicit(&v, memory_order_relaxed);
    if (cur < 0) {
        const char *e = getenv("ALIEN_ML_DIST_ONESHOT_MARKS");
        cur = (e && strcmp(e, "1") == 0) ? 1 : 0;
        atomic_store_explicit(&v, cur, memory_order_relaxed);
    }
    return cur == 1;
}

static const char *rt_os_errname(uint32_t e) {
    return e == 1u ? "host abort" : (e == 2u ? "device deadline" : (e == 3u ? "channel poisoned" : "error"));
}

static void rt_os_graph_reset(int gid) {
    if (gid > 0 && gid < RT_MAX_CGRAPHS) g_os_gcolls[gid] = 0;
}

static inline int rt_os_ready_groups(void) {
    int n = 0;
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        if (g_os[i].state == RT_OS_READY && g_os[i].gen == g_dist_close_gen[i] && rt_dist_group_live(i)) n++;
    }
    return n;
}

/* DIST_PG_INFO fields. */
static void rt_os_pg_info(RtState *st, const RtDistGroup *pg, char *buf, size_t sz) {
    const RtOsChan *c = &g_os[pg->pg_id];
    bool live = c->gen == g_dist_close_gen[pg->pg_id];
    /* Never set up: say why (agreed values, identical on every rank). */
    const char *why = pg->fx_graph_ok != 1u ? "graph_off"
                      : (pg->fx_os_bytes == 0 ? "off_or_hosts_differ"
                                              : (pg->fx_os_tmask == 0 ? "transport_mismatch" : "pending"));
    snprintf(buf, sz, " oneshot=%d oneshot_bytes=%u oneshot_req=%u oneshot_tmask=%u oneshot_transport=%s oneshot_reason=%s"
             " twoshot_bytes=%u mc_bytes=%zu",
             (live && c->state == RT_OS_READY) ? 1 : 0,
             (live && c->state == RT_OS_READY) ? c->bytes : pg->fx_os_bytes,
             rt_os_cfg_bytes(st, pg), pg->fx_os_tmask,
             (live && c->state == RT_OS_READY) ? rt_os_tname(c->transport) : "none",
             (live && c->state != RT_OS_NONE && c->reason[0]) ? c->reason : (live && c->state != RT_OS_NONE ? "none" : why),
             (live && c->state == RT_OS_READY) ? c->two : 0u,
             (live && c->state == RT_OS_READY) ? c->mc_bytes : (size_t)0);
}

/* persist-dist C5: a native engine's default threshold for a group it drives (the TP=4 Llama-3 whole-step graph),
 * applied exactly like DIST_ONESHOT <pg> <bytes>, but only while it can still take effect and nothing was configured:
 * no ALIEN_ML_DIST_ONESHOT_BYTES in the environment, no DIST_ONESHOT override for this group, and no channel set up (or
 * failed) for it yet. Local: it is negotiated (minimum over ranks) at the next verified exchange like any override, so
 * the group always agrees. Returns true if applied. */
static bool rt_os_engine_default(RtState *st, const RtDistGroup *pg, int64_t bytes) {
    if (!pg || pg->pg_id < 0 || pg->pg_id >= RT_MAX_DIST_GROUPS || bytes <= 0) return false;
    const char *env = getenv("ALIEN_ML_DIST_ONESHOT_BYTES"); /* empty = unset, as for the agreed default */
    if ((env && *env) || rt_os_override(pg)) return false;
    const RtOsChan *c = &g_os[pg->pg_id];
    if (c->gen == g_dist_close_gen[pg->pg_id] && c->state != RT_OS_NONE) return false;
    rt_os_resolve(st);
    g_os_req_bytes[pg->pg_id] = bytes > (int64_t)RT_OS_LIMIT_BYTES ? (int64_t)RT_OS_LIMIT_BYTES : bytes;
    g_os_req_mask[pg->pg_id] = -1;
    g_os_req_gen[pg->pg_id] = g_dist_close_gen[pg->pg_id] + 1u;
    return true;
}

/* DIST_ONESHOT <pg> <bytes|-1> [auto|host|p2p|multimem]: this rank's per-group threshold / transport override (negotiated
 * at the next verified exchange; -1 = follow ALIEN_ML_DIST_ONESHOT_BYTES). Must come before the channel is set up
 * (the first verified exchange after graph collectives are negotiated); later changes only affect the advertised
 * value. Payload: the DIST_PG_INFO one-shot fields. */
static int rt_os_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload, size_t payload_sz,
                              char *errcode, char *errbuf, size_t errsz) {
    if (strcmp(verb, "DIST_TS_CAP") == 0) {
        int cap = 0;
        if (ntoks != 4 || !rt_parse_int(toks[3], &cap) || cap < 0 || cap > 32) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "DIST_TS_CAP expects cap in 0..32");
            return -1;
        }
        st->cu.ts_cap = (unsigned)cap;
        snprintf(payload, payload_sz, "%u", st->cu.ts_cap);
        return 1;
    }
    if (strcmp(verb, "DIST_TWOSHOT") == 0) {
        /* Wave 6: DIST_TWOSHOT <pg> <bytes|-1>: this rank's two-shot crossover for pg (0 = never, -1 = follow
         * ALIEN_ML_DIST_TWOSHOT_BYTES). Takes effect at the next capture; ranks that disagree fail CGRAPH_END. */
        int id = 0;
        char *e2 = NULL;
        long long v = ntoks == 5 ? strtoll(toks[4], &e2, 10) : 0;
        if (ntoks != 5 || !rt_parse_int(toks[3], &id) || !e2 || *e2 != '\0' || v < -1 || v > (long long)RT_OS_LIMIT_BYTES + 1) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "DIST_TWOSHOT expects pg bytes|-1");
            return -1;
        }
        if (!rt_dist_group_live(id)) { /* another in-process context's group reads as inactive */
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "invalid or inactive pg_id %d", id);
            return -1;
        }
        rt_os_resolve(st);
        g_ts_req_bytes[id] = v;
        g_ts_req_gen[id] = g_dist_close_gen[id] + 1u;
        rt_os_pg_info(st, &g_dist_groups[id], payload, payload_sz);
        if (payload[0] == ' ') memmove(payload, payload + 1, strlen(payload));
        return 1;
    }
    if (strcmp(verb, "DIST_ONESHOT") != 0) return 0;
    int pg_id = 0;
    long long bytes = 0;
    char *end = NULL;
    if ((ntoks != 5 && ntoks != 6) || !rt_parse_int(toks[3], &pg_id)) {
        strcpy(errcode, "ERR_PARSE");
        snprintf(errbuf, errsz, "DIST_ONESHOT expects pg bytes|-1 [auto|host|p2p|multimem]");
        return -1;
    }
    bytes = strtoll(toks[4], &end, 10);
    uint32_t m = ntoks == 6 ? rt_os_parse_mask(toks[5]) : (RT_OS_T_HOST | RT_OS_T_P2P | RT_OS_T_MULTIMEM);
    if (!end || *end != '\0' || bytes < -1 || (ntoks == 6 && m == 0)) {
        strcpy(errcode, "ERR_PARSE");
        snprintf(errbuf, errsz, "DIST_ONESHOT expects pg bytes|-1 [auto|host|p2p|multimem]");
        return -1;
    }
    if (!rt_dist_group_live(pg_id)) { /* another in-process context's group reads as inactive */
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid or inactive pg_id %d", pg_id);
        return -1;
    }
    g_os_req_bytes[pg_id] = bytes;
    g_os_req_mask[pg_id] = ntoks == 6 ? (int32_t)m : -1;
    g_os_req_gen[pg_id] = g_dist_close_gen[pg_id] + 1u;
    rt_os_pg_info(st, &g_dist_groups[pg_id], payload, payload_sz);
    if (payload[0] == ' ') memmove(payload, payload + 1, strlen(payload));
    return 1;
}

#include "rt_dist_hostred.h" /* Wave 7: host-reduced eager all-reduce (opt-in) */

#endif /* ALIEN_ML_RT_DIST_ONESHOT_H */

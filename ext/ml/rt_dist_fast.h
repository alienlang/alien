#ifndef ALIEN_ML_RT_DIST_FAST_H
#define ALIEN_ML_RT_DIST_FAST_H

/* rt_dist_fast.h -- one-op schedule exchange for small NCCL collectives (persist-dist C2).
 *
 * C1's S7 preflight cost every synchronous NCCL collective a second, blocking NCCL op: a slot
 * allocation, a synchronous HtoD of the 32 B record, an all-gather, a bounded wait and a synchronous
 * DtoH. On this 4x A100 PCIe box that is ~42 us of NCCL + host time against ~28 us for a 4 B
 * all-reduce itself, so small-message TP collectives paid for two NCCL ops.
 *
 * The exchange keeps the C1 safety model (every rank verifies every rank's schedule record before
 * any result is used; mismatches abort the group; one rank's local rejection fails every rank and
 * keeps the group healthy) but makes it cheaper and lets small payloads ride along:
 *
 *  - Every NCCL-group collective starts with ONE fixed-count ncclAllGather of a block of
 *    RT_FX_HDR + pg->fx_mode_cap bytes per rank. fx_mode_cap is group state updated identically on
 *    every rank from the verified records of the previous exchange (it tracks the payload size of
 *    the last inline-eligible collective), so all ranks always issue the same NCCL count: schedule
 *    mismatches and poisoned (locally rejected) records are detected exactly as before, and a
 *    rejecting rank that does not even know the tensor size can still join.
 *  - Inline path: an ALLREDUCE (sum/mean/max on f32/f64/f16/bf16/i32/i64) or ALLTOALL whose payload
 *    fits in fx_mode_cap travels inside the block. The result is produced on device right after the
 *    all-gather (a PTX reduce kernel over the W blocks, or a 2D copy picking this rank's chunk), and
 *    is only handed back once the records verified. One NCCL op instead of two. C3 adds equal-count
 *    ALLGATHER (every block's payload, in rank order) and BROADCAST (the root block's payload; other
 *    blocks carry only the header), both through the same gated chunk-pick kernel.
 *  - C3 deferred schedule audit of the S11 async collectives (see the section before the end of this
 *    file): their records are folded into a per-group running hash compared at the next verified
 *    exchange, plus a lane audit on the group's comm stream every ALIEN_ML_DIST_ASYNC_AUDIT (16) async
 *    collectives, read at the next comm-lane host sync.
 *  - Large path: header-only block, then the real NCCL op, exactly like C1 but without the
 *    synchronous copies or slot churn (pinned header staging, persistent device blocks).
 *  - Opt-in trusted path (ALIEN_ML_DIST_TRUSTED_BYTES=n, default 0 = off): ALLREDUCE / ALLTOALL of
 *    at most n bytes skip the exchange entirely. Each rank folds the skipped schedule records into
 *    a running hash that the next verified exchange compares (forced at least every
 *    RT_FX_AUDIT_EVERY trusted collectives), so a diverged schedule is still reported
 *    (ERR_DIST_SCHEDULE_MISMATCH, group aborted). The thresholds are negotiated (minimum over
 *    ranks) through the verified records, so an inconsistent environment cannot desynchronize
 *    NCCL counts. Trade-off, documented in docs/ML-GUIDE.md: a mismatched trusted collective can
 *    hang until the group timeout (bounded, then aborted), and a rank that rejects a trusted
 *    collective locally makes its peers time out instead of failing together.
 *
 * Knobs (read once): ALIEN_ML_DIST_FAST_EXCHANGE=0 restores the C1 preflight (every rank must agree;
 * a mixed group fails its first collective with ERR_DIST_SCHEDULE_MISMATCH or ERR_DIST_TIMEOUT and
 * aborts), ALIEN_ML_DIST_INLINE_BYTES (default 32768, 0 disables inline payloads, max 1 MiB),
 * ALIEN_ML_DIST_TRUSTED_BYTES (default 0), ALIEN_ML_DIST_ASYNC_AUDIT (default 16, 0 = no lane audits;
 * negotiated at the group's first verified exchange, the default before that).
 *
 * Included by rt_dist.h after the group/record definitions. */

#include <stddef.h>

#define RT_FX_MAGIC 0x31584641u /* "AFX1" */
#define RT_FX_HDR 128u
#define RT_FX_INLINE_DEFAULT 32768u
#define RT_FX_INLINE_LIMIT (1u << 20)
#define RT_FX_TRUST_LIMIT (1u << 30)
#define RT_FX_AUDIT_EVERY 64u
#define RT_FX_INLINE_BUDGET ((size_t)128u << 10)
#define RT_FX_MIN_BLOCKS 9 /* device blocks sized for at least W = 8 so small groups never regrow */
#define RT_FX_FLAG_INLINE 1u
#define RT_FX_FLAG_LANE_AUDIT 2u /* a lane-audit exchange block (header only, on a group's comm lane) */

/* Deferred schedule audit of collectives that run WITHOUT a verified exchange (persist-dist C3): the
 * S11 async verbs and the fused async bucket. Record kinds are disjoint from the synchronous op codes. */
#define RT_FX_AUDIT_ASYNC 0x100   /* + NCCL kind: 1 allreduce, 2 allgather, 3 reducescatter, 4 broadcast */
#define RT_FX_AUDIT_BUCKET 0x110  /* fused NCCL_BUCKET_ALLREDUCE(_OUT)_ASYNC */
#define RT_FX_OP_LANE_AUDIT 0x120 /* DistPreflight.op_code of a lane-audit block */
#define RT_FX_LANE_AUDIT_DEFAULT 16u /* lane audit ahead of every 16th async collective of a group */
#define RT_FX_LANE_AUDIT_LIMIT (1u << 20)

/* One rank's block header (the first RT_FX_HDR bytes of its all-gather block). */
typedef struct {
    uint32_t magic;
    int32_t rank;          /* sender's rank in the group */
    uint32_t block_cap;    /* payload capacity this exchange was issued with (the agreed fx_mode_cap) */
    uint32_t flags;        /* RT_FX_FLAG_INLINE: the payload follows the header */
    DistPreflight pf;      /* schedule record (op_code < 0 = poisoned / rejected locally) */
    uint64_t trust_hash;   /* running hash of trusted collectives since the last verified exchange */
    uint32_t trust_n;      /* number of such collectives */
    uint32_t inline_req;   /* sender's inline-payload limit (negotiated: minimum over ranks) */
    uint32_t trust_req;    /* sender's trusted-path limit (negotiated: minimum over ranks) */
    uint32_t audit_n;      /* deferred-audit records (S11 async collectives) since the last verified exchange */
    uint64_t audit_hash;   /* running hash of those records (rt_fx_audit_note) */
    uint32_t audit_req;    /* sender's lane-audit interval (negotiated: minimum over ranks) */
    uint32_t graph_req;    /* C3: sender allows graph-captured collectives on this group (negotiated: minimum;
                            * not part of the device gate, ranks may differ) */
    uint32_t os_bytes;     /* C4: sender's one-shot all-reduce threshold (negotiated: minimum; outside the gate) */
    uint32_t os_tmask;     /* C4: sender's one-shot transports (RT_OS_T_*; negotiated: intersection) */
    uint64_t os_host;      /* C4: sender's host identity (boot_id + hostname); one-shot needs all equal */
    uint32_t os_two;       /* W5: sender's two-shot minimum bytes (negotiated: 0 if any rank is 0, else maximum) */
    uint32_t os_two_pad;
    uint8_t pad[RT_FX_HDR - 120];
    uint64_t check;        /* FNV-1a over the bytes before this field */
} RtFxHdr;

_Static_assert(sizeof(DistPreflight) == 32, "DistPreflight wire size");
_Static_assert(sizeof(RtFxHdr) == RT_FX_HDR && offsetof(RtFxHdr, check) == RT_FX_HDR - 8 &&
               offsetof(RtFxHdr, audit_n) == 68 && offsetof(RtFxHdr, audit_hash) == 72 &&
               offsetof(RtFxHdr, audit_req) == 80 && offsetof(RtFxHdr, os_bytes) == 88 &&
               offsetof(RtFxHdr, os_host) == 96 && offsetof(RtFxHdr, os_two) == 104, "RtFxHdr wire layout (the PTX gate / audit kernels hard-code it)");

/* Driver CUDA_MEMCPY2D (cuda.h layout; CUmemorytype is a 4-byte enum). */
typedef struct {
    size_t srcXInBytes, srcY;
    int srcMemoryType;
    const void *srcHost;
    CUdeviceptr srcDevice;
    void *srcArray;
    size_t srcPitch;
    size_t dstXInBytes, dstY;
    int dstMemoryType;
    void *dstHost;
    CUdeviceptr dstDevice;
    void *dstArray;
    size_t dstPitch;
    size_t WidthInBytes, Height;
} RtFxMemcpy2D;

#define RT_FX_MEM_HOST 1
#define RT_FX_MEM_DEVICE 2

/* Inline payload of one exchange and the device post-op that consumes the gathered blocks. */
#define RT_FX_KIND_ALLREDUCE 1 /* reduce kernel over the W payloads */
#define RT_FX_KIND_ALLTOALL 2  /* chunk pick: chunk `rank` of every block, in rank order */
#define RT_FX_KIND_ALLGATHER 3 /* chunk pick: every block's whole payload, in rank order (equal counts) */
#define RT_FX_KIND_BROADCAST 4 /* chunk pick: the root block's payload (only the root stages one) */
typedef struct {
    int kind;              /* RT_FX_KIND_* */
    CUdeviceptr src;       /* payload source (copied into this rank's send block; unused off-root for broadcast) */
    size_t nbytes;         /* payload bytes of one block (all-gather: this rank's input) */
    CUdeviceptr dst;       /* result destination */
    RtDtype dt;
    int64_t numel;
    int red_op;            /* all-reduce: 0 sum, 1 mean, 2 max */
    int root;              /* broadcast: source rank */
} RtFxInline;

/* One deferred-audit record (rt_fx_audit_note): what the collective moved, in per-rank program order. */
typedef struct {
    int32_t pg_id;
    int32_t kind;          /* RT_FX_AUDIT_* */
    int64_t numel;         /* elements (all-gather: per rank; reduce-scatter: input; bucket: total) */
    int32_t dtype;
    int32_t op;            /* reduce op, broadcast root, or 0 */
    uint64_t layout;       /* bucket: FNV-1a over (non-empty tensor count, their numels); 0 otherwise */
} RtFxAuditRec;

_Static_assert(sizeof(RtFxAuditRec) == 32, "RtFxAuditRec hash layout");

/* Sticky device verdict of a group's lane audits, in device-mapped pinned memory (64 B per group): written
 * by alien_fx_audit when a gathered lane-audit header differs from this rank's, read by the host at the
 * next comm sync. tag = (generation << 32) | (1 + first diverging rank); 0 or a stale generation = clean. */
typedef struct {
    uint64_t tag;
    uint32_t idx;          /* lane audit (per group, 0-based) that found the divergence */
    uint32_t their_n;
    uint64_t their_hash;
    uint32_t my_n;
    uint32_t pad0;
    uint64_t my_hash;
    uint64_t pad1[3];
} RtFxVerdict;

_Static_assert(sizeof(RtFxVerdict) == 64 && offsetof(RtFxVerdict, their_hash) == 16 &&
               offsetof(RtFxVerdict, my_hash) == 32, "RtFxVerdict layout (alien_fx_audit hard-codes it)");

typedef struct {
    int enabled;           /* -1 unknown, 0 off, 1 on */
    uint32_t inline_env;
    uint32_t trust_env;
    bool syms;
    CUresult (*cuMemHostAlloc)(void **, size_t, unsigned int);
    CUresult (*cuMemFreeHost)(void *);
    CUresult (*cuMemcpy2DAsync)(const RtFxMemcpy2D *, CUstream);
    CUresult (*cuMemHostGetDevicePointer)(CUdeviceptr *, void *, unsigned int);
    uint8_t *hbuf;         /* send header + RT_DIST_MAX_WORLD received headers */
    bool hbuf_pinned;
    bool hbuf_mapped;      /* hbuf is device-mapped: the post kernel writes the headers into it */
    CUdeviceptr hbuf_dev;
    CUdeviceptr dbuf;      /* send block + received blocks */
    size_t dbuf_bytes;
    CUdeviceptr retired[8]; /* outgrown dbufs, freed at teardown */
    int n_retired;
    CUdeviceptr preconn;   /* persistent P2P pre-connection scratch (reserved before every READY vote) */
    CUmodule mod;
    bool mod_tried;
    CUfunction fn_f32, fn_f64, fn_half, fn_i32, fn_i64, fn_stage, fn_pick, fn_audit;
    /* Lane audits (persist-dist C3): per-group device exchange blocks (send + RT_DIST_MAX_WORLD received
     * headers each) and the mapped verdict array (RtFxVerdict per group). */
    uint32_t audit_env;    /* ALIEN_ML_DIST_ASYNC_AUDIT (lane-audit interval; 0 = no lane audits) */
    CUdeviceptr adbuf;
    RtFxVerdict *vd_host;
    CUdeviceptr vd_dev;
    uint32_t lane_gen;     /* last verdict generation handed to a group */
    /* Telemetry (INFO): synchronous collectives timed between dist_begin/end_collective. */
    int64_t t0_ns;
    uint64_t colls, coll_ns, n_inline, n_trusted, n_hdr, n_audit_notes, n_lane_audits;
} RtFxState;

static RtFxState g_fx = { .enabled = -1 };

/* persist-dist C3 (rt_dist_graph.h): this rank's graph-collective opt-in for pg, advertised in every
 * exchange header and negotiated like inline_req / trust_req. */
static uint32_t rt_dist_graph_req(RtState *st, const RtDistGroup *pg);

/* persist-dist C4 (rt_dist_oneshot.h): one-shot graph all-reduce opt-in fields and the setup hook run at the end of
 * a verified exchange. */
static uint32_t rt_os_req_bytes(RtState *st, const RtDistGroup *pg);
static uint32_t rt_os_req_mask(RtState *st, const RtDistGroup *pg);
static uint64_t rt_os_host(RtState *st);
static uint32_t rt_os_req_two(RtState *st, const RtDistGroup *pg);
static bool rt_os_after_exchange(RtState *st, RtDistGroup *pg, int op_code, char *errcode, char *errbuf, size_t errsz);
static void rt_os_pg_info(RtState *st, const RtDistGroup *pg, char *buf, size_t sz);

static int64_t rt_fx_now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (int64_t)ts.tv_sec * 1000000000LL + ts.tv_nsec;
}

static uint32_t rt_fx_env_u32(const char *name, uint32_t dflt, uint32_t maxv) {
    const char *v = getenv(name);
    if (!v || !*v || v[0] == '-' || v[0] == '+') return dflt;
    char *end = NULL;
    unsigned long long x = strtoull(v, &end, 10);
    if (!end || *end != '\0') return dflt;
    return x > maxv ? maxv : (uint32_t)x;
}

/* W5 two-shot negotiation over the gathered headers: off unless every rank asks for it and the host transport is
 * common to all, else the largest minimum (identical on every rank: the same records). */
static uint32_t rt_fx_fold_two(const RtFxHdr *all, int W, uint32_t os_min, uint32_t os_mask) {
    uint32_t two = 0;
    for (int j = 0; j < W; ++j) {
        if (all[j].os_two == 0) return 0u;
        if (all[j].os_two > two) two = all[j].os_two;
    }
    return (os_min && (os_mask & 1u /* RT_OS_T_HOST */)) ? two : 0u;
}

static uint64_t rt_fx_fnv(const void *p, size_t n, uint64_t h) {
    const uint8_t *b = (const uint8_t *)p;
    for (size_t i = 0; i < n; ++i) {
        h ^= b[i];
        h *= 1099511628211ULL;
    }
    return h;
}

/* -------------------------------------------------------------------------
 * PTX 7.0 inline all-reduce kernels: out[i] = op over the W gathered blocks (rank order 0..W-1, so
 * every rank computes bit-identical results). f16/bf16 accumulate in f32 and round once; mean on
 * floats pre-multiplies by 1/W like NCCL's ncclAvg, on integers it sums then divides (truncating).
 * Params: out, in (= first block payload), block stride (bytes), W, n, op (0 sum 1 mean 2 max),
 * flag (half kernel: 1 = bf16), scale (f64 1/W). 0 spills on sm_80 and sm_90.
 * ------------------------------------------------------------------------- */

#define RT_FX_RED_KERNEL(NAME, SHIFT, LOAD0, LOADR, ADD, MAXOP, POST, STORE) \
    ".visible .entry " NAME "(\n" \
    "  .param .u64 p_out, .param .u64 p_in, .param .u64 p_stride, .param .u32 p_w,\n" \
    "  .param .u64 p_n, .param .u32 p_op, .param .u32 p_flag, .param .f64 p_scale,\n" \
    "  .param .u64 p_hsrc, .param .u64 p_hdst, .param .u32 p_rank\n" \
    ") {\n" \
    "  .reg .pred %p<6>;\n" \
    "  .reg .b16 %h<2>;\n" \
    "  .reg .b32 %g<4>;\n" \
    "  .reg .b64 %rg<2>;\n" \
    "  .shared .align 4 .u32 s_bad;\n" \
    "  .reg .b32 %u<10>;\n" \
    "  .reg .b32 %r<3>;\n" \
    "  .reg .b64 %l<3>;\n" \
    "  .reg .b64 %rd<10>;\n" \
    "  .reg .f32 %f<4>;\n" \
    "  .reg .f64 %d<4>;\n" \
    "  .reg .b64 %rh<7>;\n" \
    "  ld.param.u64 %rd0, [p_out];\n" \
    "  ld.param.u64 %rd1, [p_in];\n" \
    "  ld.param.u64 %rd2, [p_stride];\n" \
    "  ld.param.u32 %u0, [p_w];\n" \
    "  ld.param.u64 %rd3, [p_n];\n" \
    "  ld.param.u32 %u1, [p_op];\n" \
    "  ld.param.u32 %u2, [p_flag];\n" \
    "  ld.param.f64 %d3, [p_scale];\n" \
    "  cvt.rn.f32.f64 %f3, %d3;\n" \
    "  mov.b32 %r2, %u0;\n" \
    "  cvt.u64.u32 %l2, %u0;\n" \
    "  setp.eq.u32 %p1, %u1, 1;\n" \
    "  setp.eq.u32 %p2, %u1, 2;\n" \
    "  setp.ne.u32 %p4, %u2, 0;\n" \
    "  mov.u32 %u3, %ctaid.x;\n" \
    "  mov.u32 %u4, %ntid.x;\n" \
    "  mov.u32 %u5, %tid.x;\n" \
    "  mov.u32 %u6, %nctaid.x;\n" \
    "  mul.wide.u32 %rd4, %u3, %u4;\n" \
    "  cvt.u64.u32 %rd5, %u5;\n" \
    "  add.u64 %rd4, %rd4, %rd5;\n" \
    "  mul.wide.u32 %rd6, %u6, %u4;\n" \
    RT_FX_HDR_WB("%u3") \
    RT_FX_GATE \
    "L_LOOP:\n" \
    "  setp.ge.u64 %p0, %rd4, %rd3;\n" \
    "  @%p0 bra L_END;\n" \
    "  shl.b64 %rd7, %rd4, " SHIFT ";\n" \
    "  add.u64 %rd8, %rd1, %rd7;\n" \
    LOAD0 \
    "  mov.u32 %u7, 1;\n" \
    "L_R:\n" \
    "  setp.ge.u32 %p3, %u7, %u0;\n" \
    "  @%p3 bra L_ST;\n" \
    "  add.u64 %rd8, %rd8, %rd2;\n" \
    LOADR \
    "  @%p2 bra L_MAX;\n" \
    ADD \
    "  bra L_NX;\n" \
    "L_MAX:\n" \
    MAXOP \
    "L_NX:\n" \
    "  add.u32 %u7, %u7, 1;\n" \
    "  bra L_R;\n" \
    "L_ST:\n" \
    POST \
    "  add.u64 %rd9, %rd0, %rd7;\n" \
    STORE \
    "  add.u64 %rd4, %rd4, %rd6;\n" \
    "  bra L_LOOP;\n" \
    "L_END:\n" \
    "  ret;\n" \
    "}\n"

/* Device-side verdict gate shared by the post kernels (persist-dist C2 review H1): every block
 * compares the schedule words of each gathered header (magic, block_cap, flags, the DistPreflight
 * record, trust hash / count: u32 words 0 and 2..14; C3: the deferred-audit count / hash, words 17..19)
 * with this rank's own gathered header and, on any
 * difference (a poisoned record from a locally rejecting rank, a schedule mismatch, a garbled block),
 * skips every store, so a failed exchange never writes the caller's output (which may be the input
 * of an in-place DIST_ALLREDUCE). The host verification stays authoritative. Expects %u0 = W,
 * %u5 = tid.x, %rd2 = stride, %rh0 = gathered blocks; all threads of the block execute it. */
#define RT_FX_GW(OFF) \
    "  ld.global.nc.u32 %g1, [%rg0+" RT_FX_STR(OFF) "];\n" \
    "  ld.global.nc.u32 %g2, [%rg1+" RT_FX_STR(OFF) "];\n" \
    "  xor.b32 %g1, %g1, %g2;\n" \
    "  or.b32 %g3, %g3, %g1;\n"
#define RT_FX_GATE \
    "  ld.param.u32 %g0, [p_rank];\n" \
    "  setp.ne.u32 %p5, %u5, 0;\n" \
    "  mov.u32 %g3, 0;\n" \
    "  @!%p5 st.shared.u32 [s_bad], %g3;\n" \
    "  bar.sync 0;\n" \
    "  setp.ge.u32 %p5, %u5, %u0;\n" \
    "  @%p5 bra L_GW;\n" \
    "  cvt.u64.u32 %rg0, %g0;\n" \
    "  mul.lo.u64 %rg0, %rg0, %rd2;\n" \
    "  add.u64 %rg0, %rh0, %rg0;\n" \
    "  cvt.u64.u32 %rg1, %u5;\n" \
    "  mul.lo.u64 %rg1, %rg1, %rd2;\n" \
    "  add.u64 %rg1, %rh0, %rg1;\n" \
    RT_FX_GW(0) RT_FX_GW(8) RT_FX_GW(12) RT_FX_GW(16) RT_FX_GW(20) RT_FX_GW(24) RT_FX_GW(28) \
    RT_FX_GW(32) RT_FX_GW(36) RT_FX_GW(40) RT_FX_GW(44) RT_FX_GW(48) RT_FX_GW(52) RT_FX_GW(56) \
    RT_FX_GW(68) RT_FX_GW(72) RT_FX_GW(76) \
    "  setp.ne.u32 %p5, %g3, 0;\n" \
    "  mov.u32 %g3, 1;\n" \
    "  @%p5 st.shared.u32 [s_bad], %g3;\n" \
    "L_GW:\n" \
    "  bar.sync 0;\n" \
    "  ld.shared.u32 %g3, [s_bad];\n" \
    "  setp.ne.u32 %p5, %g3, 0;\n" \
    "  @%p5 bra L_END;\n"

/* Header write-back shared by the post kernels: when p_hdst != 0, threads t < W of block 0 (CTAID_X
 * == 0, and blockIdx.y == 0 for the pick kernel) copy the 128-byte header of gathered block t (p_hsrc +
 * t * stride) into mapped host memory p_hdst + t * 128, so the host verifies without a DtoH copy.
 * Expects %u0 = W, %u5 = tid.x, %rd2 = stride. */
#define RT_FX_HDR_WB(CTAID_X) \
    "  ld.param.u64 %rh0, [p_hsrc];\n" \
    "  ld.param.u64 %rh1, [p_hdst];\n" \
    "  setp.eq.u64 %p5, %rh1, 0;\n" \
    "  @%p5 bra L_HWB;\n" \
    "  setp.ne.u32 %p5, " CTAID_X ", 0;\n" \
    "  @%p5 bra L_HWB;\n" \
    "  setp.ge.u32 %p5, %u5, %u0;\n" \
    "  @%p5 bra L_HWB;\n" \
    "  cvt.u64.u32 %rh2, %u5;\n" \
    "  mul.lo.u64 %rh3, %rh2, %rd2;\n" \
    "  add.u64 %rh3, %rh0, %rh3;\n" \
    "  shl.b64 %rh4, %rh2, 7;\n" \
    "  add.u64 %rh4, %rh1, %rh4;\n" \
    RT_FX_WB16(0) RT_FX_WB16(16) RT_FX_WB16(32) RT_FX_WB16(48) \
    RT_FX_WB16(64) RT_FX_WB16(80) RT_FX_WB16(96) RT_FX_WB16(112) \
    "L_HWB:\n"

#define RT_FX_STR2(x) #x
#define RT_FX_STR(x) RT_FX_STR2(x)
#define RT_FX_WB16(OFF) \
    "  ld.global.nc.v2.u64 {%rh5, %rh6}, [%rh3+" RT_FX_STR(OFF) "];\n" \
    "  st.global.v2.u64 [%rh4+" RT_FX_STR(OFF) "], {%rh5, %rh6};\n"

/* f16 / bf16 element at [%rd8] -> f32 register DST (bf16 when %p4). */
#define RT_FX_HALF_LOAD(DST) \
    "  ld.global.nc.u16 %u8, [%rd8];\n" \
    "  shl.b32 %u9, %u8, 16;\n" \
    "  mov.b32 " DST ", %u9;\n" \
    "  cvt.u16.u32 %h0, %u8;\n" \
    "  @!%p4 cvt.f32.f16 " DST ", %h0;\n" \
    "  @%p1 mul.rn.f32 " DST ", " DST ", %f3;\n"

/* Lane-audit word compare: %u4 |= own[OFF] ^ hdr_t[OFF] (own header %rd1, header t %rd2). */
#define RT_FX_AW(OFF) \
    "  ld.global.nc.u32 %u5, [%rd1+" RT_FX_STR(OFF) "];\n" \
    "  ld.global.nc.u32 %u6, [%rd2+" RT_FX_STR(OFF) "];\n" \
    "  xor.b32 %u5, %u5, %u6;\n" \
    "  or.b32 %u4, %u4, %u5;\n"

#define RT_FX_STAGE_H(I) \
    "  ld.param.u64 %rd3, [p_h" #I "];\n" \
    "  st.global.u64 [%rd0+" RT_FX_STR(RT_FX_OFF_##I) "], %rd3;\n"
#define RT_FX_OFF_0 0
#define RT_FX_OFF_1 8
#define RT_FX_OFF_2 16
#define RT_FX_OFF_3 24
#define RT_FX_OFF_4 32
#define RT_FX_OFF_5 40
#define RT_FX_OFF_6 48
#define RT_FX_OFF_7 56
#define RT_FX_OFF_8 64
#define RT_FX_OFF_9 72
#define RT_FX_OFF_10 80
#define RT_FX_OFF_11 88
#define RT_FX_OFF_12 96
#define RT_FX_OFF_13 104
#define RT_FX_OFF_14 112
#define RT_FX_OFF_15 120

static const char RT_FX_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n\n"
    RT_FX_RED_KERNEL("alien_fx_reduce_f32", "2",
        "  ld.global.nc.f32 %f0, [%rd8];\n  @%p1 mul.rn.f32 %f0, %f0, %f3;\n",
        "  ld.global.nc.f32 %f1, [%rd8];\n  @%p1 mul.rn.f32 %f1, %f1, %f3;\n",
        "  add.rn.f32 %f0, %f0, %f1;\n",
        "  max.f32 %f0, %f0, %f1;\n",
        "",
        "  st.global.f32 [%rd9], %f0;\n")
    RT_FX_RED_KERNEL("alien_fx_reduce_f64", "3",
        "  ld.global.nc.f64 %d0, [%rd8];\n  @%p1 mul.rn.f64 %d0, %d0, %d3;\n",
        "  ld.global.nc.f64 %d1, [%rd8];\n  @%p1 mul.rn.f64 %d1, %d1, %d3;\n",
        "  add.rn.f64 %d0, %d0, %d1;\n",
        "  max.f64 %d0, %d0, %d1;\n",
        "",
        "  st.global.f64 [%rd9], %d0;\n")
    RT_FX_RED_KERNEL("alien_fx_reduce_half", "1",
        RT_FX_HALF_LOAD("%f0"),
        RT_FX_HALF_LOAD("%f1"),
        "  add.rn.f32 %f0, %f0, %f1;\n",
        "  max.f32 %f0, %f0, %f1;\n",
        "",
        "  @%p4 cvt.rn.bf16.f32 %h1, %f0;\n  @!%p4 cvt.rn.f16.f32 %h1, %f0;\n  st.global.b16 [%rd9], %h1;\n")
    RT_FX_RED_KERNEL("alien_fx_reduce_i32", "2",
        "  ld.global.nc.s32 %r0, [%rd8];\n",
        "  ld.global.nc.s32 %r1, [%rd8];\n",
        "  add.s32 %r0, %r0, %r1;\n",
        "  max.s32 %r0, %r0, %r1;\n",
        "  @%p1 div.s32 %r0, %r0, %r2;\n",
        "  st.global.s32 [%rd9], %r0;\n")
    RT_FX_RED_KERNEL("alien_fx_reduce_i64", "3",
        "  ld.global.nc.s64 %l0, [%rd8];\n",
        "  ld.global.nc.s64 %l1, [%rd8];\n",
        "  add.s64 %l0, %l0, %l1;\n",
        "  max.s64 %l0, %l0, %l1;\n",
        "  @%p1 div.s64 %l0, %l0, %l2;\n",
        "  st.global.s64 [%rd9], %l0;\n")
    /* Stage: block 0 / thread 0 writes the 128-byte header (16 u64 kernel params) at p_dst and all
     * threads copy the nbytes payload from p_src to p_dst + 128 (u32 words, then a byte tail). */
    ".visible .entry alien_fx_stage(\n"
    "  .param .u64 p_dst, .param .u64 p_src, .param .u64 p_nbytes,\n"
    "  .param .u64 p_h0, .param .u64 p_h1, .param .u64 p_h2, .param .u64 p_h3,\n"
    "  .param .u64 p_h4, .param .u64 p_h5, .param .u64 p_h6, .param .u64 p_h7,\n"
    "  .param .u64 p_h8, .param .u64 p_h9, .param .u64 p_h10, .param .u64 p_h11,\n"
    "  .param .u64 p_h12, .param .u64 p_h13, .param .u64 p_h14, .param .u64 p_h15\n"
    ") {\n"
    "  .reg .pred %p<3>;\n"
    "  .reg .b32 %u<7>;\n"
    "  .reg .b64 %rd<13>;\n"
    "  ld.param.u64 %rd0, [p_dst];\n"
    "  ld.param.u64 %rd1, [p_src];\n"
    "  ld.param.u64 %rd2, [p_nbytes];\n"
    "  mov.u32 %u0, %ctaid.x;\n"
    "  mov.u32 %u1, %ntid.x;\n"
    "  mov.u32 %u2, %tid.x;\n"
    "  mov.u32 %u3, %nctaid.x;\n"
    "  or.b32 %u4, %u0, %u2;\n"
    "  setp.ne.u32 %p0, %u4, 0;\n"
    "  @%p0 bra L_PAY;\n"
    RT_FX_STAGE_H(0) RT_FX_STAGE_H(1) RT_FX_STAGE_H(2) RT_FX_STAGE_H(3)
    RT_FX_STAGE_H(4) RT_FX_STAGE_H(5) RT_FX_STAGE_H(6) RT_FX_STAGE_H(7)
    RT_FX_STAGE_H(8) RT_FX_STAGE_H(9) RT_FX_STAGE_H(10) RT_FX_STAGE_H(11)
    RT_FX_STAGE_H(12) RT_FX_STAGE_H(13) RT_FX_STAGE_H(14) RT_FX_STAGE_H(15)
    "L_PAY:\n"
    "  shr.u64 %rd4, %rd2, 2;\n"
    "  mul.wide.u32 %rd5, %u0, %u1;\n"
    "  cvt.u64.u32 %rd6, %u2;\n"
    "  add.u64 %rd5, %rd5, %rd6;\n"
    "  mul.wide.u32 %rd7, %u3, %u1;\n"
    "  add.u64 %rd8, %rd0, 128;\n"
    "L_W:\n"
    "  setp.ge.u64 %p1, %rd5, %rd4;\n"
    "  @%p1 bra L_TAIL;\n"
    "  shl.b64 %rd9, %rd5, 2;\n"
    "  add.u64 %rd10, %rd1, %rd9;\n"
    "  ld.global.nc.u32 %u5, [%rd10];\n"
    "  add.u64 %rd11, %rd8, %rd9;\n"
    "  st.global.u32 [%rd11], %u5;\n"
    "  add.u64 %rd5, %rd5, %rd7;\n"
    "  bra L_W;\n"
    "L_TAIL:\n"
    "  @%p0 bra L_END;\n"
    "  shl.b64 %rd9, %rd4, 2;\n"
    "L_T:\n"
    "  setp.ge.u64 %p1, %rd9, %rd2;\n"
    "  @%p1 bra L_END;\n"
    "  add.u64 %rd10, %rd1, %rd9;\n"
    "  ld.global.nc.u8 %u6, [%rd10];\n"
    "  add.u64 %rd11, %rd8, %rd9;\n"
    "  st.global.u8 [%rd11], %u6;\n"
    "  add.u64 %rd9, %rd9, 1;\n"
    "  bra L_T;\n"
    "L_END:\n"
    "  ret;\n"
    "}\n"
    /* Pick (all-to-all post-op + header-only post-op): block (x, j) copies cb bytes of gathered block
     * j (p_in + j * stride, already offset to this rank's chunk) to p_out + j * cb (u32 words when cb
     * is a multiple of 4, else bytes); block (0, 0) also writes the headers back (RT_FX_HDR_WB). */
    ".visible .entry alien_fx_pick(\n"
    "  .param .u64 p_out, .param .u64 p_in, .param .u64 p_stride, .param .u32 p_w,\n"
    "  .param .u64 p_cb, .param .u64 p_hsrc, .param .u64 p_hdst, .param .u32 p_rank\n"
    ") {\n"
    "  .reg .pred %p<6>;\n"
    "  .reg .b32 %u<10>;\n"
    "  .reg .b64 %rd<14>;\n"
    "  .reg .b64 %rh<7>;\n"
    "  .reg .b32 %g<4>;\n"
    "  .reg .b64 %rg<2>;\n"
    "  .shared .align 4 .u32 s_bad;\n"
    "  ld.param.u64 %rd0, [p_out];\n"
    "  ld.param.u64 %rd1, [p_in];\n"
    "  ld.param.u64 %rd2, [p_stride];\n"
    "  ld.param.u32 %u0, [p_w];\n"
    "  ld.param.u64 %rd3, [p_cb];\n"
    "  mov.u32 %u3, %ctaid.x;\n"
    "  mov.u32 %u4, %ntid.x;\n"
    "  mov.u32 %u5, %tid.x;\n"
    "  mov.u32 %u6, %nctaid.x;\n"
    "  mov.u32 %u7, %ctaid.y;\n"
    "  or.b32 %u8, %u3, %u7;\n"
    RT_FX_HDR_WB("%u8")
    RT_FX_GATE
    "  cvt.u64.u32 %rd4, %u7;\n"
    "  mul.lo.u64 %rd5, %rd4, %rd2;\n"
    "  add.u64 %rd5, %rd1, %rd5;\n"
    "  mul.lo.u64 %rd6, %rd4, %rd3;\n"
    "  add.u64 %rd6, %rd0, %rd6;\n"
    "  mul.wide.u32 %rd7, %u3, %u4;\n"
    "  cvt.u64.u32 %rd8, %u5;\n"
    "  add.u64 %rd7, %rd7, %rd8;\n"
    "  mul.wide.u32 %rd8, %u6, %u4;\n"
    "  and.b64 %rd9, %rd3, 3;\n"
    "  setp.ne.u64 %p1, %rd9, 0;\n"
    "  @%p1 bra L_BYTES;\n"
    "  shr.u64 %rd9, %rd3, 2;\n"
    "L_PW:\n"
    "  setp.ge.u64 %p2, %rd7, %rd9;\n"
    "  @%p2 bra L_END;\n"
    "  shl.b64 %rd10, %rd7, 2;\n"
    "  add.u64 %rd11, %rd5, %rd10;\n"
    "  ld.global.nc.u32 %u9, [%rd11];\n"
    "  add.u64 %rd12, %rd6, %rd10;\n"
    "  st.global.u32 [%rd12], %u9;\n"
    "  add.u64 %rd7, %rd7, %rd8;\n"
    "  bra L_PW;\n"
    "L_BYTES:\n"
    "  setp.ge.u64 %p2, %rd7, %rd3;\n"
    "  @%p2 bra L_END;\n"
    "  add.u64 %rd11, %rd5, %rd7;\n"
    "  ld.global.nc.u8 %u9, [%rd11];\n"
    "  add.u64 %rd12, %rd6, %rd7;\n"
    "  st.global.u8 [%rd12], %u9;\n"
    "  add.u64 %rd7, %rd7, %rd8;\n"
    "  bra L_BYTES;\n"
    "L_END:\n"
    "  ret;\n"
    "}\n"
    /* Lane audit (persist-dist C3), one block of >= W threads: thread t compares the schedule words of
     * gathered lane-audit header t (p_blk + 128 t: magic, block_cap, flags, DistPreflight record, audit
     * count / hash, and rank == t) with this rank's own; thread 0 then records the first diverging rank
     * and both ranks' audit count / hash in the mapped RtFxVerdict p_vd (details first, membar.sys, then
     * the tag), unless a divergence of the same generation p_gen is already recorded (sticky). */
    ".visible .entry alien_fx_audit(\n"
    "  .param .u64 p_blk, .param .u32 p_w, .param .u32 p_rank, .param .u64 p_vd,\n"
    "  .param .u32 p_gen, .param .u32 p_idx\n"
    ") {\n"
    "  .reg .pred %p<4>;\n"
    "  .reg .b32 %u<14>;\n"
    "  .reg .b64 %rd<12>;\n"
    "  .shared .align 4 .u32 s_min;\n"
    "  ld.param.u64 %rd0, [p_blk];\n"
    "  ld.param.u32 %u0, [p_w];\n"
    "  ld.param.u32 %u1, [p_rank];\n"
    "  mov.u32 %u2, %tid.x;\n"
    "  setp.ne.u32 %p0, %u2, 0;\n"
    "  mov.u32 %u3, 0xFFFFFFFF;\n"
    "  @!%p0 st.shared.u32 [s_min], %u3;\n"
    "  bar.sync 0;\n"
    "  setp.ge.u32 %p1, %u2, %u0;\n"
    "  @%p1 bra L_RED;\n"
    "  mul.wide.u32 %rd1, %u1, 128;\n"
    "  add.u64 %rd1, %rd0, %rd1;\n"
    "  mul.wide.u32 %rd2, %u2, 128;\n"
    "  add.u64 %rd2, %rd0, %rd2;\n"
    "  ld.global.nc.u32 %u4, [%rd2+4];\n"
    "  xor.b32 %u4, %u4, %u2;\n"
    RT_FX_AW(0) RT_FX_AW(8) RT_FX_AW(12) RT_FX_AW(16) RT_FX_AW(20) RT_FX_AW(24) RT_FX_AW(28)
    RT_FX_AW(32) RT_FX_AW(36) RT_FX_AW(40) RT_FX_AW(44) RT_FX_AW(68) RT_FX_AW(72) RT_FX_AW(76)
    "  setp.ne.u32 %p2, %u4, 0;\n"
    "  @%p2 atom.shared.min.u32 %u5, [s_min], %u2;\n"
    "L_RED:\n"
    "  bar.sync 0;\n"
    "  @%p0 bra L_END;\n"
    "  ld.shared.u32 %u7, [s_min];\n"
    "  setp.eq.u32 %p3, %u7, 0xFFFFFFFF;\n"
    "  @%p3 bra L_END;\n"
    "  ld.param.u64 %rd3, [p_vd];\n"
    "  ld.param.u32 %u8, [p_gen];\n"
    "  ld.volatile.global.u64 %rd4, [%rd3];\n"
    "  shr.u64 %rd5, %rd4, 32;\n"
    "  cvt.u32.u64 %u9, %rd5;\n"
    "  cvt.u32.u64 %u10, %rd4;\n"
    "  setp.ne.u32 %p3, %u9, %u8;\n"
    "  @%p3 bra L_WR;\n"
    "  setp.ne.u32 %p3, %u10, 0;\n"
    "  @%p3 bra L_END;\n"
    "L_WR:\n"
    "  ld.param.u32 %u11, [p_idx];\n"
    "  st.volatile.global.u32 [%rd3+8], %u11;\n"
    "  mul.wide.u32 %rd6, %u7, 128;\n"
    "  add.u64 %rd6, %rd0, %rd6;\n"
    "  ld.global.nc.u32 %u12, [%rd6+68];\n"
    "  st.volatile.global.u32 [%rd3+12], %u12;\n"
    "  ld.global.nc.u64 %rd7, [%rd6+72];\n"
    "  st.volatile.global.u64 [%rd3+16], %rd7;\n"
    "  mul.wide.u32 %rd8, %u1, 128;\n"
    "  add.u64 %rd8, %rd0, %rd8;\n"
    "  ld.global.nc.u32 %u12, [%rd8+68];\n"
    "  st.volatile.global.u32 [%rd3+24], %u12;\n"
    "  ld.global.nc.u64 %rd7, [%rd8+72];\n"
    "  st.volatile.global.u64 [%rd3+32], %rd7;\n"
    "  membar.sys;\n"
    "  cvt.u64.u32 %rd9, %u8;\n"
    "  shl.b64 %rd9, %rd9, 32;\n"
    "  add.u32 %u13, %u7, 1;\n"
    "  cvt.u64.u32 %rd10, %u13;\n"
    "  or.b64 %rd9, %rd9, %rd10;\n"
    "  st.volatile.global.u64 [%rd3], %rd9;\n"
    "L_END:\n"
    "  ret;\n"
    "}\n";

/* -------------------------------------------------------------------------
 * Resources & configuration
 * ------------------------------------------------------------------------- */

/* Loads the optional driver entry points and the reduce module once (failure only disables the
 * inline all-reduce, advertised to peers as a zero inline limit so every rank agrees). */
static void rt_fx_init_syms(RtState *st) {
    if (g_fx.syms) return;
    g_fx.syms = true;
    if (st->cu.dl_handle) {
        void *s = dlsym(st->cu.dl_handle, "cuMemHostAlloc");
        if (s) memcpy(&g_fx.cuMemHostAlloc, &s, sizeof(s));
        s = dlsym(st->cu.dl_handle, "cuMemFreeHost");
        if (s) memcpy(&g_fx.cuMemFreeHost, &s, sizeof(s));
        s = dlsym(st->cu.dl_handle, "cuMemcpy2DAsync_v2");
        if (s) memcpy(&g_fx.cuMemcpy2DAsync, &s, sizeof(s));
        s = dlsym(st->cu.dl_handle, "cuMemHostGetDevicePointer_v2");
        if (s) memcpy(&g_fx.cuMemHostGetDevicePointer, &s, sizeof(s));
    }
}

static bool rt_fx_load_module(RtState *st) {
    if (g_fx.mod) return true;
    if (g_fx.mod_tried) return false;
    g_fx.mod_tried = true;
    if (!st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction || !st->cu.cuLaunchKernel) return false;
    CUmodule mod = NULL;
    if (st->cu.cuModuleLoadDataEx(&mod, RT_FX_PTX, 0, NULL, NULL) != CUDA_SUCCESS || !mod) return false;
    bool ok = st->cu.cuModuleGetFunction(&g_fx.fn_f32, mod, "alien_fx_reduce_f32") == CUDA_SUCCESS &&
              st->cu.cuModuleGetFunction(&g_fx.fn_f64, mod, "alien_fx_reduce_f64") == CUDA_SUCCESS &&
              st->cu.cuModuleGetFunction(&g_fx.fn_half, mod, "alien_fx_reduce_half") == CUDA_SUCCESS &&
              st->cu.cuModuleGetFunction(&g_fx.fn_i32, mod, "alien_fx_reduce_i32") == CUDA_SUCCESS &&
              st->cu.cuModuleGetFunction(&g_fx.fn_i64, mod, "alien_fx_reduce_i64") == CUDA_SUCCESS &&
              st->cu.cuModuleGetFunction(&g_fx.fn_stage, mod, "alien_fx_stage") == CUDA_SUCCESS &&
              st->cu.cuModuleGetFunction(&g_fx.fn_pick, mod, "alien_fx_pick") == CUDA_SUCCESS &&
              st->cu.cuModuleGetFunction(&g_fx.fn_audit, mod, "alien_fx_audit") == CUDA_SUCCESS;
    if (!ok) {
        if (st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mod);
        return false;
    }
    g_fx.mod = mod;
    return true;
}

/* True when this session uses the fast exchange (real CUDA, async copies, not disabled by env). */
static bool rt_fx_enabled(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock) return false;
    if (!st->cu.cuMemcpyHtoDAsync_v2 || !st->cu.cuMemcpyDtoHAsync_v2 || !st->cu.cuMemcpyDtoDAsync_v2) return false;
    if (g_fx.enabled < 0) {
        const char *e = getenv("ALIEN_ML_DIST_FAST_EXCHANGE");
        g_fx.enabled = (e && strcmp(e, "0") == 0) ? 0 : 1;
        g_fx.inline_env = rt_fx_env_u32("ALIEN_ML_DIST_INLINE_BYTES", RT_FX_INLINE_DEFAULT, RT_FX_INLINE_LIMIT) & ~255u;
        g_fx.trust_env = rt_fx_env_u32("ALIEN_ML_DIST_TRUSTED_BYTES", 0, RT_FX_TRUST_LIMIT);
        g_fx.audit_env = rt_fx_env_u32("ALIEN_ML_DIST_ASYNC_AUDIT", RT_FX_LANE_AUDIT_DEFAULT, RT_FX_LANE_AUDIT_LIMIT);
    }
    return g_fx.enabled == 1;
}

/* This rank's advertised inline limit: 0 when the reduce module is unavailable. */
static uint32_t rt_fx_inline_req(RtState *st) {
    if (g_fx.inline_env == 0) return 0;
    return rt_fx_load_module(st) ? g_fx.inline_env : 0;
}

/* Ensures the pinned header staging and device blocks for a W-rank exchange (persistent; the
 * previous exchange always completed or poisoned the session before we get here again). */
static bool rt_fx_ensure_buffers(RtState *st, int W, char *errcode, char *errbuf, size_t errsz) {
    rt_fx_init_syms(st);
    if (!g_fx.hbuf) {
        size_t hb = (size_t)(RT_DIST_MAX_WORLD + 1) * RT_FX_HDR;
        void *p = NULL;
        /* Device-mapped pinned staging (CU_MEMHOSTALLOC_PORTABLE | DEVICEMAP): the post kernel writes
         * the gathered headers straight into it. Plain pinned (then pageable) memory otherwise. */
        if (g_fx.cuMemHostAlloc && g_fx.cuMemHostGetDevicePointer &&
            g_fx.cuMemHostAlloc(&p, hb, 0x01u | 0x02u) == CUDA_SUCCESS && p) {
            CUdeviceptr dp = 0;
            g_fx.hbuf_pinned = true;
            if (g_fx.cuMemHostGetDevicePointer(&dp, p, 0) == CUDA_SUCCESS && dp) {
                g_fx.hbuf_mapped = true;
                g_fx.hbuf_dev = dp;
            }
        } else if (g_fx.cuMemHostAlloc && g_fx.cuMemHostAlloc(&p, hb, 0) == CUDA_SUCCESS && p) {
            g_fx.hbuf_pinned = true;
        } else {
            p = malloc(hb);
            g_fx.hbuf_pinned = false;
        }
        if (!p) {
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "schedule exchange header staging allocation failed");
            return false;
        }
        g_fx.hbuf = (uint8_t *)p;
    }
    int blocks = (W + 1 > RT_FX_MIN_BLOCKS) ? W + 1 : RT_FX_MIN_BLOCKS;
    size_t need = (size_t)blocks * (RT_FX_HDR + (size_t)g_fx.inline_env);
    if (g_fx.dbuf && g_fx.dbuf_bytes >= need) return true;
    if (g_fx.dbuf) {
        /* cuMemFree implicitly synchronizes the device and could block behind an async comm kernel a
         * peer has not matched yet (review M2): retire the old blocks until session teardown. */
        if (g_fx.n_retired < (int)(sizeof(g_fx.retired) / sizeof(g_fx.retired[0]))) {
            g_fx.retired[g_fx.n_retired++] = g_fx.dbuf;
        }
        g_fx.dbuf = 0;
        g_fx.dbuf_bytes = 0;
    }
    CUdeviceptr d = 0;
    if (st->cu.cuMemAlloc_v2(&d, need) != CUDA_SUCCESS || !d) {
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "schedule exchange device blocks (%zu B) allocation failed", need);
        return false;
    }
    g_fx.dbuf = d;
    g_fx.dbuf_bytes = need;
    return true;
}

/* Reserves the persistent P2P pre-connection scratch (C2 review-2 M1). rt_nccl_preconnect runs AFTER
 * the two-phase commit of DIST_INIT / DIST_SPLIT; a scratch allocation failing there (OOM) left the
 * peers blocked forever in ncclGroupEnd's untimed lazy connect. Reserving it inside every rank's READY
 * check folds that failure into the vote, so every rank fails together before ncclCommInitRank. */
static inline bool rt_fx_reserve_preconnect(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock || g_fx.preconn) return true;
    CUdeviceptr d = 0;
    if (!st->cu.cuMemAlloc_v2 || st->cu.cuMemAlloc_v2(&d, (size_t)(RT_DIST_MAX_WORLD + 1) * sizeof(int32_t)) != CUDA_SUCCESS || !d) {
        return false;
    }
    g_fx.preconn = d;
    return true;
}

/* persist-dist C5: loads the fast-exchange PTX module (exchange, reduce and lane-audit kernels) at DIST_INIT /
 * DIST_SPLIT (every rank's READY check, context current), i.e. before the client allocates its working set,
 * captures CUDA Graphs and starts overlapping async collectives with compute. Loaded lazily by the first async
 * collective instead (rt_fx_lane_resources, for the lane audits), the same module measurably slowed every later
 * compute-overlapped step: GPT-12L DDP 108.0 -> 111.8 ms and Llama-350M DDP 264 -> 278 ms per step on 4x A100
 * (PCIe, NCCL SHM), with the comm-only and compute-only passes unchanged; the lane-audit buffers themselves were
 * ruled out by A/B. A failure is ignored here: the lazy paths see it (mod_tried) and fall back exactly as before. */
static inline void rt_fx_preload(RtState *st) {
    if (!rt_fx_enabled(st)) return;
    rt_fx_init_syms(st);
    (void)rt_fx_load_module(st);
}

/* Session teardown: frees the staging buffers and the module (called with the context current). */
static void rt_fx_shutdown(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded) return;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    bool can_cu = !st->poisoned && !cap_blocked;
    if (g_fx.dbuf && st->cu.cuMemFree_v2 && can_cu) (void)st->cu.cuMemFree_v2(g_fx.dbuf);
    for (int i = 0; i < g_fx.n_retired; ++i) {
        if (g_fx.retired[i] && st->cu.cuMemFree_v2 && can_cu) (void)st->cu.cuMemFree_v2(g_fx.retired[i]);
        g_fx.retired[i] = 0;
    }
    g_fx.n_retired = 0;
    if (g_fx.preconn && st->cu.cuMemFree_v2 && can_cu) (void)st->cu.cuMemFree_v2(g_fx.preconn);
    g_fx.preconn = 0;
    if (g_fx.adbuf && st->cu.cuMemFree_v2 && can_cu) (void)st->cu.cuMemFree_v2(g_fx.adbuf);
    g_fx.adbuf = 0;
    if (g_fx.vd_host) {
        if (g_fx.cuMemFreeHost && can_cu) (void)g_fx.cuMemFreeHost(g_fx.vd_host);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle(g_fx.vd_host);
    }
    g_fx.vd_host = NULL;
    g_fx.vd_dev = 0;
    g_fx.dbuf = 0;
    g_fx.dbuf_bytes = 0;
    if (g_fx.hbuf) {
        if (g_fx.hbuf_pinned) {
            if (g_fx.cuMemFreeHost && can_cu) (void)g_fx.cuMemFreeHost(g_fx.hbuf);
            else if (cap_blocked) (void)rt_cublas_defer_stuck_handle(g_fx.hbuf);
        } else {
            free(g_fx.hbuf);
        }
        g_fx.hbuf = NULL;
    }
    g_fx.hbuf_mapped = false;
    g_fx.hbuf_dev = 0;
    if (g_fx.mod) {
        if (st->cu.cuModuleUnload && can_cu) (void)st->cu.cuModuleUnload(g_fx.mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)g_fx.mod);
    }
    g_fx.mod = NULL;
    g_fx.mod_tried = false;
}

/* -------------------------------------------------------------------------
 * Agreed group policy (pure functions of verified records and agreed state)
 * ------------------------------------------------------------------------- */

/* Payload bytes described by a schedule record (saturating; 0 for poisoned records). */
static size_t rt_fx_pf_bytes(const DistPreflight *p) {
    if (p->op_code < 0 || p->meta1 <= 0 || p->meta2 < 0) return 0;
    size_t es = rt_dtype_size((RtDtype)p->meta2);
    size_t b = 0;
    if (__builtin_mul_overflow((size_t)p->meta1, es, &b)) return SIZE_MAX;
    return b;
}

/* True iff the collective described by p can carry its payload inside an exchange block of at most
 * inline_max bytes (W ranks). The payload of one block is pf_bytes(p) for every inline op: the all-reduce /
 * all-to-all input, this rank's all-gather input (meta1 is per rank), or the broadcast tensor (it rides in
 * the root's block only, but every rank's record carries the same count). */
static bool rt_fx_inline_eligible(const DistPreflight *p, int W, uint32_t inline_max) {
    /* An agreed limit of 0 means no inline at all, even for 0-byte payloads: a rank advertising 0
     * (ALIEN_ML_DIST_INLINE_BYTES=0, or no module) never loads the kernels the inline paths need, so a
     * 0-byte "inline" decision would depend on rank-local module state (review-1 LOW-1). With a limit > 0
     * every rank advertised a loaded module (rt_fx_inline_req), which stays loaded until teardown. */
    if (inline_max == 0) return false;
    if (p->op_code < 0 || p->meta1 < 0 || rt_fx_pf_bytes(p) > (size_t)inline_max) return false;
    ncclDataType_t ndt;
    if (p->op_code == 1) {
        RtDtype dt = (RtDtype)p->meta2;
        bool dt_ok = dt == DT_F32 || dt == DT_F64 || dt == DT_F16 || dt == DT_BF16 || dt == DT_I32 || dt == DT_I64;
        return dt_ok && p->meta3 >= 0 && p->meta3 <= 2;
    }
    if (p->op_code == 7) {
        return W > 0 && (p->meta1 % W) == 0 && rt_dtype_to_nccl((RtDtype)p->meta2, &ndt);
    }
    if (p->op_code == 2) return rt_dtype_to_nccl((RtDtype)p->meta2, &ndt);
    if (p->op_code == 4) return p->meta3 >= 0 && p->meta3 < W && rt_dtype_to_nccl((RtDtype)p->meta2, &ndt);
    return false;
}

static uint32_t rt_fx_round_cap(size_t b, uint32_t limit) {
    size_t r = (b + 255u) & ~(size_t)255u;
    return r > limit ? limit : (uint32_t)r;
}

/* Trusted path admission for a locally known schedule record. */
/* C5 (review L2): set by a verb that relies on reject-together across several collectives inside one RPC
 * (MOE_EP_FORWARD): its collectives never take the opt-in trusted path, so a rank that failed locally can always
 * join their exchange poisoned. Identical on every rank (the verb sets it for its whole run), so the trusted vs
 * verified decision stays agreed. */
static bool g_fx_force_verified;

static bool rt_fx_trusted_ok(const RtDistGroup *pg, const DistPreflight *p) {
    if (g_fx_force_verified) return false;
    if (pg->fx_trust_cap == 0 || pg->fx_trust_n >= RT_FX_AUDIT_EVERY || pg->world_size <= 1) return false;
    if (p->op_code != 1 && p->op_code != 7) return false;
    if (p->op_code == 7 && (p->meta1 % pg->world_size) != 0) return false;
    return rt_fx_pf_bytes(p) <= (size_t)pg->fx_trust_cap;
}

/* Folds a trusted collective's record into the group's running audit hash. */
static void rt_fx_trust_note(RtDistGroup *pg, const DistPreflight *p) {
    uint64_t h = pg->fx_trust_hash ? pg->fx_trust_hash : 1469598103934665603ULL;
    pg->fx_trust_hash = rt_fx_fnv(p, sizeof(*p), h);
    pg->fx_trust_n++;
}

/* -------------------------------------------------------------------------
 * The exchange
 * ------------------------------------------------------------------------- */

static void rt_fx_fail(RtDistGroup *pg, bool abort_group, char *errcode, const char *code) {
    if (abort_group) rt_dist_abort_group(pg);
    strcpy(errcode, code);
}

/* Enqueues the post-op reading the gathered blocks: the inline reduce kernel or chunk pick, and/or the
 * header write-back into mapped host memory (hdst != 0). With inl == NULL only the headers are copied.
 * Falls back to driver copies when the kernels are unavailable (hdst is then 0). */
static bool rt_fx_post_op(RtState *st, const RtFxInline *inl, CUdeviceptr recv, size_t stride, int W, int rank,
                          CUdeviceptr hdst, CUstream stream) {
    uint64_t stride64 = (uint64_t)stride;
    uint32_t w = (uint32_t)W, rank32 = (uint32_t)rank;
    CUdeviceptr hsrc = recv;
    if (inl && inl->kind == 1) {
        CUfunction fn = NULL;
        uint32_t flag = 0;
        switch (inl->dt) {
            case DT_F32: fn = g_fx.fn_f32; break;
            case DT_F64: fn = g_fx.fn_f64; break;
            case DT_F16: fn = g_fx.fn_half; break;
            case DT_BF16: fn = g_fx.fn_half; flag = 1; break;
            case DT_I32: fn = g_fx.fn_i32; break;
            case DT_I64: fn = g_fx.fn_i64; break;
            default: return false;
        }
        if (!fn) return false;
        if (inl->numel <= 0 && hdst == 0) return true;
        CUdeviceptr out = inl->dst, in = recv + RT_FX_HDR;
        uint64_t n = inl->numel > 0 ? (uint64_t)inl->numel : 0;
        uint32_t op = (uint32_t)inl->red_op;
        double scale = 1.0 / (double)W;
        void *params[11] = { &out, &in, &stride64, &w, &n, &op, &flag, &scale, &hsrc, &hdst, &rank32 };
        uint64_t blocks = (n + 255u) / 256u;
        if (blocks < 1u) blocks = 1u;
        if (blocks > 1024u) blocks = 1024u;
        if (st->cu.cuLaunchKernel(fn, (unsigned int)blocks, 1u, 1u, 256u, 1u, 1u, 0, stream, params, NULL) != CUDA_SUCCESS) {
            return false;
        }
        st->cuda_launches++;
        return true;
    }
    /* Chunk pick (alien_fx_pick: block (x, j) copies cb bytes of gathered block j, read at `in` + j * stride,
     * to out + j * cb, behind the device verdict gate). All-to-all: chunk `rank` of every block, in rank
     * order. All-gather: every block's whole payload, in rank order. Broadcast: one row, the root block's
     * payload. Header-only: cb 0. */
    uint64_t cb = 0;
    CUdeviceptr in = recv + RT_FX_HDR;
    unsigned int rows = (unsigned int)W;
    if (inl && inl->kind == RT_FX_KIND_ALLTOALL) {
        cb = (uint64_t)(inl->nbytes / (size_t)W);
        in += (CUdeviceptr)(cb * (uint64_t)rank);
    } else if (inl && inl->kind == RT_FX_KIND_ALLGATHER) {
        cb = (uint64_t)inl->nbytes;
    } else if (inl && inl->kind == RT_FX_KIND_BROADCAST) {
        cb = (uint64_t)inl->nbytes;
        in += (CUdeviceptr)((uint64_t)stride * (uint64_t)inl->root);
        rows = 1u;
    }
    if (g_fx.fn_pick && (cb > 0 || hdst != 0)) {
        CUdeviceptr out = inl ? inl->dst : 0;
        void *params[8] = { &out, &in, &stride64, &w, &cb, &hsrc, &hdst, &rank32 };
        uint64_t bx = (cb + 1023u) / 1024u;
        if (bx < 1u) bx = 1u;
        if (bx > 64u) bx = 64u;
        if (st->cu.cuLaunchKernel(g_fx.fn_pick, (unsigned int)bx, rows, 1u, 256u, 1u, 1u, 0, stream, params,
                                  NULL) != CUDA_SUCCESS) {
            return false;
        }
        st->cuda_launches++;
        return true;
    }
    if (cb == 0) return true;
    /* Driver-copy fallback (no verdict gate): only the all-to-all may get here, and only without the module,
     * in which case every rank advertises a zero inline limit (rt_fx_inline_req) and nothing rides inline. */
    if (inl->kind != RT_FX_KIND_ALLTOALL) return false;
    if (g_fx.cuMemcpy2DAsync) {
        RtFxMemcpy2D c;
        memset(&c, 0, sizeof(c));
        c.srcMemoryType = RT_FX_MEM_DEVICE;
        c.srcDevice = recv + RT_FX_HDR + (CUdeviceptr)(cb * (uint64_t)rank);
        c.srcPitch = stride;
        c.dstMemoryType = RT_FX_MEM_DEVICE;
        c.dstDevice = inl->dst;
        c.dstPitch = (size_t)cb;
        c.WidthInBytes = (size_t)cb;
        c.Height = (size_t)W;
        return g_fx.cuMemcpy2DAsync(&c, stream) == CUDA_SUCCESS;
    }
    for (int j = 0; j < W; ++j) {
        if (st->cu.cuMemcpyDtoDAsync_v2(inl->dst + (CUdeviceptr)(cb * (uint64_t)j),
                                        recv + stride * (size_t)j + RT_FX_HDR + (CUdeviceptr)(cb * (uint64_t)rank),
                                        (size_t)cb, stream) != CUDA_SUCCESS) return false;
    }
    return true;
}

/* Lane-audit interval of group pg: the compile-time default until the first verified exchange negotiated
 * one (minimum over ranks of ALIEN_ML_DIST_ASYNC_AUDIT), so a mixed environment can never make ranks
 * enqueue lane audits at different points. 0 = no lane audits (records are still folded and compared). */
static uint32_t rt_fx_lane_every(const RtDistGroup *pg) {
    return pg->fx_negotiated ? pg->fx_lane_every : RT_FX_LANE_AUDIT_DEFAULT;
}

/* One schedule exchange on NCCL group pg (see the header comment). `inl` (optional) is an inline
 * payload: the caller has already decided it fits the agreed fx_mode_cap. On success out_numels (optional)
 * holds every rank's meta1 and *rode (optional) tells whether the inline result was written: always for
 * all-reduce / all-to-all / broadcast (their records and inline decisions are verified identical), and for
 * an all-gather only when every rank rode inline with the same count (uneven counts or a rank that could
 * not ride: the caller runs the NCCL all-gather; the device gate kept every store off). Failure semantics
 * are C1's: ERR_DIST_PEER_REJECTED (a rank joined poisoned; group healthy), ERR_DIST_SCHEDULE_MISMATCH
 * (group aborted), or the bounded wait's timeout / NCCL errors (communicator aborted). */
static bool rt_fx_exchange(RtState *st, RtDistGroup *pg, const DistPreflight *local, bool check_meta1,
                           int64_t *out_numels, const RtFxInline *inl, bool *rode,
                           char *errcode, char *errbuf, size_t errsz) {
    int W = pg->world_size;
    uint32_t cap = pg->fx_mode_cap;
    if (rode) *rode = false;
    if (!rt_fx_ensure_buffers(st, W, errcode, errbuf, errsz)) {
        /* Local resource failure before the exchange: peers would block in it, so abort like C1. */
        rt_dist_abort_group(pg);
        return false;
    }
    if (inl && (inl->nbytes > cap || (inl->kind != RT_FX_KIND_ALLTOALL && !g_fx.mod))) {
        rt_fx_fail(pg, true, errcode, "ERR_INTERNAL");
        snprintf(errbuf, errsz, "inline payload does not fit the agreed exchange block");
        return false;
    }
    /* Payload this rank stages into its own block: none off-root for a broadcast. */
    size_t stage_nb = inl ? inl->nbytes : 0;
    if (inl && inl->kind == RT_FX_KIND_BROADCAST && pg->rank != inl->root) stage_nb = 0;
    const size_t stride = RT_FX_HDR + (size_t)cap;
    CUstream stream = st->cu.stream;
    CUdeviceptr dsend = g_fx.dbuf, drecv = g_fx.dbuf + stride;
    RtFxHdr *hs = (RtFxHdr *)g_fx.hbuf;
    uint8_t *hr = g_fx.hbuf + RT_FX_HDR;
    memset(hs, 0, sizeof(*hs));
    hs->magic = RT_FX_MAGIC;
    hs->rank = pg->rank;
    hs->block_cap = cap;
    hs->flags = inl ? RT_FX_FLAG_INLINE : 0u;
    hs->pf = *local;
    hs->trust_hash = pg->fx_trust_hash;
    hs->trust_n = pg->fx_trust_n;
    hs->inline_req = rt_fx_inline_req(st);
    hs->trust_req = g_fx.trust_env;
    hs->audit_n = pg->fx_audit_n;
    hs->audit_hash = pg->fx_audit_hash;
    hs->audit_req = g_fx.audit_env;
    hs->graph_req = rt_dist_graph_req(st, pg);
    hs->os_bytes = rt_os_req_bytes(st, pg);
    hs->os_tmask = rt_os_req_mask(st, pg);
    hs->os_host = rt_os_host(st);
    hs->os_two = rt_os_req_two(st, pg);
    hs->check = rt_fx_fnv(hs, offsetof(RtFxHdr, check), 1469598103934665603ULL);

    /* Kernel path (3 stream ops: stage, all-gather, post with header write-back into mapped memory)
     * when the module and a mapped staging buffer exist; driver copies otherwise (5 ops). */
    const bool kpath = g_fx.mod && g_fx.fn_stage && g_fx.hbuf_mapped;
    bool ok;
    if (kpath) {
        uint64_t hw[16];
        memcpy(hw, hs, sizeof(hw));
        CUdeviceptr src = stage_nb ? inl->src : 0;
        uint64_t nb = (uint64_t)stage_nb;
        void *params[19] = { &dsend, &src, &nb, &hw[0], &hw[1], &hw[2], &hw[3], &hw[4], &hw[5], &hw[6], &hw[7],
                             &hw[8], &hw[9], &hw[10], &hw[11], &hw[12], &hw[13], &hw[14], &hw[15] };
        uint64_t blocks = (nb / 4u + 255u) / 256u;
        if (blocks < 1u) blocks = 1u;
        if (blocks > 64u) blocks = 64u;
        ok = st->cu.cuLaunchKernel(g_fx.fn_stage, (unsigned int)blocks, 1u, 1u, 256u, 1u, 1u, 0, stream, params,
                                   NULL) == CUDA_SUCCESS;
        if (ok) st->cuda_launches++;
    } else {
        ok = st->cu.cuMemcpyHtoDAsync_v2(dsend, hs, RT_FX_HDR, stream) == CUDA_SUCCESS;
        if (ok && stage_nb > 0) {
            ok = st->cu.cuMemcpyDtoDAsync_v2(dsend + RT_FX_HDR, inl->src, stage_nb, stream) == CUDA_SUCCESS;
        }
    }
    if (!ok) {
        rt_fx_fail(pg, true, errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "schedule exchange staging copy failed");
        return false;
    }
    rt_nccl_mark_launch(st); /* M5: the group timeout starts when the stream reaches the all-gather */
    if (g_nccl.ncclAllGather((const void *)(uintptr_t)dsend, (void *)(uintptr_t)drecv, stride, ncclUint8,
                             pg->nccl_comm, stream) != ncclSuccess) {
        rt_fx_fail(pg, true, errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "NCCL schedule exchange all-gather failed");
        return false;
    }
    /* From here on peers may complete: failures abort this rank's communicator (they then fail at
     * their bounded wait or next collective) exactly like C1's post-preflight failures. */
    if (kpath) {
        ok = rt_fx_post_op(st, inl, drecv, stride, W, pg->rank, g_fx.hbuf_dev + RT_FX_HDR, stream);
    } else if (inl && !rt_fx_post_op(st, inl, drecv, stride, W, pg->rank, 0, stream)) {
        ok = false;
    }
    if (ok && !kpath) {
        if (g_fx.cuMemcpy2DAsync) {
            RtFxMemcpy2D c;
            memset(&c, 0, sizeof(c));
            c.srcMemoryType = RT_FX_MEM_DEVICE;
            c.srcDevice = drecv;
            c.srcPitch = stride;
            c.dstMemoryType = RT_FX_MEM_HOST;
            c.dstHost = hr;
            c.dstPitch = RT_FX_HDR;
            c.WidthInBytes = RT_FX_HDR;
            c.Height = (size_t)W;
            ok = g_fx.cuMemcpy2DAsync(&c, stream) == CUDA_SUCCESS;
        } else {
            for (int j = 0; j < W && ok; ++j) {
                ok = st->cu.cuMemcpyDtoHAsync_v2(hr + (size_t)j * RT_FX_HDR, drecv + stride * (size_t)j, RT_FX_HDR,
                                                 stream) == CUDA_SUCCESS;
            }
        }
    }
    if (!ok) {
        rt_nccl_abort_comm(pg);
        if (!st->poisoned && rt_cuda_sync(st) != CUDA_SUCCESS) st->poisoned = true;
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA");
        snprintf(errbuf, errsz, "schedule exchange post-op launch failed");
        return false;
    }
    if (!rt_nccl_wait(st, pg, "NCCL schedule exchange", errcode, errbuf, errsz)) return false;
    if (inl) g_fx.n_inline++;
    else g_fx.n_hdr++;

    /* Verify: 1) every block is a well-formed header from rank j issued with the agreed capacity. */
    const RtFxHdr *all = (const RtFxHdr *)hr;
    for (int j = 0; j < W; ++j) {
        const RtFxHdr *h = &all[j];
        if (h->magic != RT_FX_MAGIC || h->rank != j || h->block_cap != cap ||
            h->check != rt_fx_fnv(h, offsetof(RtFxHdr, check), 1469598103934665603ULL)) {
            rt_dist_abort_group_consistent(pg);
            strcpy(errcode, "ERR_DIST_SCHEDULE_MISMATCH");
            snprintf(errbuf, errsz, "schedule exchange block from rank %d is malformed (magic %#x, rank %d, block %u vs %u); "
                     "mixed daemon versions or ALIEN_ML_DIST_FAST_EXCHANGE differs across ranks", j, h->magic, h->rank,
                     h->block_cap, cap);
            return false;
        }
    }
    /* 2) the trusted collectives and (C3) the async collectives since the last exchange were identical
     * everywhere: both are folded in per-rank program order, so equal schedules give equal records. */
    for (int j = 0; j < W; ++j) {
        if (all[j].trust_n != pg->fx_trust_n || all[j].trust_hash != pg->fx_trust_hash) {
            rt_dist_abort_group_consistent(pg);
            strcpy(errcode, "ERR_DIST_SCHEDULE_MISMATCH");
            snprintf(errbuf, errsz, "trusted fast-path schedule diverged: rank %d ran %u trusted collectives (hash %016" PRIx64
                     ") vs %u (%016" PRIx64 ") here since the last verified exchange", j, all[j].trust_n,
                     all[j].trust_hash, pg->fx_trust_n, pg->fx_trust_hash);
            return false;
        }
    }
    for (int j = 0; j < W; ++j) {
        if (all[j].audit_n != pg->fx_audit_n || all[j].audit_hash != pg->fx_audit_hash) {
            rt_dist_abort_group_consistent(pg);
            strcpy(errcode, "ERR_DIST_SCHEDULE_MISMATCH");
            snprintf(errbuf, errsz, "async collective schedule diverged: rank %d enqueued %u async collectives (hash %016"
                     PRIx64 ") vs %u (%016" PRIx64 ") here since the last verified exchange on group %d", j,
                     all[j].audit_n, all[j].audit_hash, pg->fx_audit_n, pg->fx_audit_hash, pg->pg_id);
            return false;
        }
    }
    /* Negotiated limits (identical on every rank: same records). */
    uint32_t inl_max = UINT32_MAX, tr_max = UINT32_MAX, au_every = UINT32_MAX, gr_min = UINT32_MAX;
    for (int j = 0; j < W; ++j) {
        if (all[j].inline_req < inl_max) inl_max = all[j].inline_req;
        if (all[j].trust_req < tr_max) tr_max = all[j].trust_req;
        if (all[j].audit_req < au_every) au_every = all[j].audit_req;
        if (all[j].graph_req < gr_min) gr_min = all[j].graph_req;
    }
    pg->fx_graph_ok = gr_min ? 1u : 0u;
    /* C4 one-shot: minimum threshold, transport intersection, and every rank on one host (else off). */
    uint32_t os_min = UINT32_MAX, os_mask = UINT32_MAX;
    for (int j = 0; j < W; ++j) {
        if (all[j].os_bytes < os_min) os_min = all[j].os_bytes;
        os_mask &= all[j].os_tmask;
        if (all[j].os_host == 0 || all[j].os_host != all[0].os_host) os_min = 0;
    }
    pg->fx_os_bytes = os_min;
    pg->fx_os_tmask = os_min ? os_mask : 0u; /* 0 = no common transport (the channel needs both non-zero) */
    pg->fx_os_two = rt_fx_fold_two(all, W, os_min, os_mask);
    if (inl_max > g_fx.inline_env) inl_max = g_fx.inline_env; /* defensive: never above local capacity */
    /* Inline traffic is W x payload: cap it at RT_FX_INLINE_BUDGET / W (32 KiB at W = 4), and keep the
     * block stride 256-aligned whatever a peer advertised (review L4 / L6). */
    if ((size_t)inl_max > RT_FX_INLINE_BUDGET / (size_t)W) inl_max = (uint32_t)(RT_FX_INLINE_BUDGET / (size_t)W);
    inl_max &= ~255u;
    pg->fx_inline_max = inl_max;
    pg->fx_trust_cap = tr_max;
    pg->fx_trust_n = 0;
    pg->fx_trust_hash = 0;
    pg->fx_audit_n = 0;
    pg->fx_audit_hash = 0;
    if (au_every > RT_FX_LANE_AUDIT_LIMIT) au_every = RT_FX_LANE_AUDIT_LIMIT;
    if (!pg->fx_negotiated || pg->fx_lane_every != au_every) {
        pg->fx_lane_every = au_every;
        pg->fx_lane_cnt = 0; /* restart the lane-audit countdown at the same program point everywhere */
    }
    pg->fx_negotiated = true;
    if (pg->fx_mode_cap > inl_max) pg->fx_mode_cap = inl_max;
    /* 3) a rank that rejected locally joined with a poisoned record: fail together, group healthy. */
    for (int j = 0; j < W; ++j) {
        if (all[j].pf.op_code < 0) {
            strcpy(errcode, "ERR_DIST_PEER_REJECTED");
            snprintf(errbuf, errsz, "rank %d rejected collective seq=%" PRId64 " locally (bad argument or "
                     "local failure); group stays healthy", j, all[j].pf.seq_num);
            return false;
        }
    }
    /* 4) identical schedules (C1 rules) and identical inline decisions. An all-gather may legitimately
     * have per-rank counts (check_meta1 false) and hence per-rank inline decisions: its result rode only
     * when every rank rode with the same count, a pure function of the gathered headers (see *rode). */
    const bool per_rank_counts = local->op_code == 2;
    size_t max_b = 0;
    bool all_elig = true, all_rode = true;
    for (int j = 0; j < W; ++j) {
        const DistPreflight *p = &all[j].pf;
        if (p->pg_id != local->pg_id || p->seq_num != local->seq_num || p->op_code != local->op_code ||
            p->meta2 != local->meta2 || p->meta3 != local->meta3 || p->meta1 < 0 ||
            (check_meta1 && p->meta1 != local->meta1) || (!per_rank_counts && all[j].flags != hs->flags)) {
            rt_dist_abort_group_consistent(pg);
            strcpy(errcode, "ERR_DIST_SCHEDULE_MISMATCH");
            snprintf(errbuf, errsz, "collective schedule mismatch with rank %d (seq=%" PRId64 " vs %" PRId64
                     ", op=%d vs %d, numel=%" PRId64 " vs %" PRId64 ", dtype=%d vs %d, arg=%d vs %d)", j,
                     local->seq_num, p->seq_num, local->op_code, p->op_code, local->meta1, p->meta1, local->meta2,
                     p->meta2, local->meta3, p->meta3);
            return false;
        }
        size_t b = rt_fx_pf_bytes(p);
        if (b > max_b) max_b = b;
        if (!rt_fx_inline_eligible(p, W, inl_max)) all_elig = false;
        if (all[j].flags != RT_FX_FLAG_INLINE || p->meta1 != local->meta1) all_rode = false;
        if (out_numels) out_numels[j] = p->meta1;
    }
    if (rode) *rode = inl != NULL && (!per_rank_counts || all_rode);
    /* Next block capacity (agreed: a function of the verified records only, never of this rank's own record,
     * which for an all-gather may differ from its peers'): the largest payload of this collective when every
     * record could ride inline, header-only after one too large to ever ride inline, unchanged otherwise
     * (barriers, reduce-scatters). */
    if (all_elig) pg->fx_mode_cap = rt_fx_round_cap(max_b, inl_max);
    else if (max_b > (size_t)inl_max) pg->fx_mode_cap = 0;
    /* C4: first verified exchange that allows the one-shot channel sets it up on every rank (agreed trigger). A setup
     * whose all-gather failed aborted the communicator: report it here rather than let the caller use it. */
    return rt_os_after_exchange(st, pg, local->op_code, errcode, errbuf, errsz);
}

/* -------------------------------------------------------------------------
 * Collective fast paths (return 1 = done, -1 = failed with errcode set, 0 = not taken: the caller
 * runs the ordinary header exchange + NCCL op)
 * ------------------------------------------------------------------------- */

/* Shared trusted path: folds the record into the audit hash and runs `launch` with no exchange. */
static int rt_fx_trusted_finish(RtState *st, RtDistGroup *pg, bool launched, const char *what,
                                char *errcode, char *errbuf, size_t errsz) {
    if (!launched) {
        rt_dist_abort_group(pg);
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "%s (trusted fast path) launch failed", what);
        return -1;
    }
    if (!rt_nccl_wait(st, pg, what, errcode, errbuf, errsz)) return -1;
    g_fx.n_trusted++;
    return 1;
}

/* ALLREDUCE fast paths: trusted (opt-in) or inline. `out` may alias `in`. */
static int rt_fx_allreduce(RtState *st, RtDistGroup *pg, const DistPreflight *npf, RtSlot *in, RtSlot *out,
                           ncclDataType_t ndt, ncclRedOp_t nop, char *errcode, char *errbuf, size_t errsz) {
    if (pg->world_size <= 1 || !rt_fx_enabled(st) || !in->is_cuda || !out->is_cuda) return 0;
    if (rt_fx_trusted_ok(pg, npf)) {
        g_dist_preflight_entered = true; /* past the point where a poisoned join could help */
        rt_fx_trust_note(pg, npf);
        rt_nccl_mark_launch(st);
        bool launched = in->numel == 0 ||
                        g_nccl.ncclAllReduce((const void *)(uintptr_t)in->dev_ptr, (void *)(uintptr_t)out->dev_ptr,
                                             (size_t)in->numel, ndt, nop, pg->nccl_comm, st->cu.stream) == ncclSuccess;
        return rt_fx_trusted_finish(st, pg, launched, "ncclAllReduce", errcode, errbuf, errsz);
    }
    if (rt_fx_inline_eligible(npf, pg->world_size, pg->fx_inline_max) && in->nbytes <= (size_t)pg->fx_mode_cap &&
        g_fx.mod) {
        g_dist_preflight_entered = true;
        RtFxInline inl = { RT_FX_KIND_ALLREDUCE, in->dev_ptr, in->nbytes, out->dev_ptr, in->dtype, in->numel,
                           (int)npf->meta3, 0 };
        return rt_fx_exchange(st, pg, npf, true, NULL, &inl, NULL, errcode, errbuf, errsz) ? 1 : -1;
    }
    return 0;
}

/* ALLTOALL fast paths into a pre-allocated `out` (numel divisible by W already checked by caller
 * for the inline path via eligibility). */
static inline int rt_fx_alltoall(RtState *st, RtDistGroup *pg, const DistPreflight *npf, RtSlot *in, RtSlot *out,
                          ncclDataType_t ndt, char *errcode, char *errbuf, size_t errsz) {
    if (pg->world_size <= 1 || !rt_fx_enabled(st) || !in->is_cuda || !out->is_cuda) return 0;
    if (rt_fx_inline_eligible(npf, pg->world_size, pg->fx_inline_max) && in->nbytes <= (size_t)pg->fx_mode_cap) {
        g_dist_preflight_entered = true;
        RtFxInline inl = { RT_FX_KIND_ALLTOALL, in->dev_ptr, in->nbytes, out->dev_ptr, in->dtype, in->numel, 0, 0 };
        return rt_fx_exchange(st, pg, npf, true, NULL, &inl, NULL, errcode, errbuf, errsz) ? 1 : -1;
    }
    (void)ndt;
    return 0;
}

/* True when this rank's ALLGATHER of `in` (record npf) can ride inline in the next exchange: agreed inline
 * limit and block capacity, chunk-pick kernel loaded. Purely local: with per-rank counts peers may decide
 * differently, which rt_fx_allgather resolves identically on every rank from the gathered headers. The
 * caller then allocates the W x numel output BEFORE the exchange, so an OOM is a reject-together failure. */
static inline bool rt_fx_allgather_inline_ok(RtState *st, const RtDistGroup *pg, const DistPreflight *npf, const RtSlot *in) {
    return pg->world_size > 1 && rt_fx_enabled(st) && in->is_cuda && g_fx.fn_pick &&
           rt_fx_inline_eligible(npf, pg->world_size, pg->fx_inline_max) && in->nbytes <= (size_t)pg->fx_mode_cap;
}

/* ALLGATHER inline exchange into the pre-allocated CUDA `out` (W x in->numel elements). Returns 1 = done
 * (every rank rode with the same count: the pick kernel wrote the W payloads in rank order), 2 = the records
 * verified (every rank's count in numels) but the result did not ride (uneven counts, or a rank that could
 * not inline; `out` untouched): the caller runs the NCCL all-gather, -1 = failed (errcode set). */
static inline int rt_fx_allgather(RtState *st, RtDistGroup *pg, const DistPreflight *npf, RtSlot *in, RtSlot *out,
                           int64_t *numels, char *errcode, char *errbuf, size_t errsz) {
    g_dist_preflight_entered = true;
    RtFxInline inl = { RT_FX_KIND_ALLGATHER, in->dev_ptr, in->nbytes, out->dev_ptr, in->dtype, in->numel, 0, 0 };
    bool rode = false;
    if (!rt_fx_exchange(st, pg, npf, false, numels, &inl, &rode, errcode, errbuf, errsz)) return -1;
    return rode ? 1 : 2;
}

/* BROADCAST inline path into `out` (may alias `in`; numel / dtype equal): the root's payload rides in its
 * block, every other block carries only the header, and the pick kernel copies the root block's payload to
 * `out` on every rank (the root included, so in place and out of place behave alike). Returns 1 = done,
 * -1 = failed, 0 = not taken (the caller runs the header exchange + ncclBroadcast). */
static inline int rt_fx_broadcast(RtState *st, RtDistGroup *pg, const DistPreflight *npf, RtSlot *in, RtSlot *out,
                           char *errcode, char *errbuf, size_t errsz) {
    if (pg->world_size <= 1 || !rt_fx_enabled(st) || !in->is_cuda || !out->is_cuda || !g_fx.fn_pick) return 0;
    if (!rt_fx_inline_eligible(npf, pg->world_size, pg->fx_inline_max) || in->nbytes > (size_t)pg->fx_mode_cap) return 0;
    g_dist_preflight_entered = true;
    RtFxInline inl = { RT_FX_KIND_BROADCAST, in->dev_ptr, in->nbytes, out->dev_ptr, in->dtype, in->numel, 0,
                       (int)npf->meta3 };
    return rt_fx_exchange(st, pg, npf, true, NULL, &inl, NULL, errcode, errbuf, errsz) ? 1 : -1;
}

/* -------------------------------------------------------------------------
 * Deferred schedule audit of async collectives (persist-dist C3)
 *
 * The S11 async verbs (NCCL_*_ASYNC) and the fused async bucket run on a group's comm lane with no schedule
 * check, so divergent async schedules used to return wrong data silently (same NCCL count, e.g. a different
 * bucket partition with the same total) or hang until a bounded wait timed out (different counts). Now:
 *
 *  1. Every async collective's record (RtFxAuditRec: kind, dtype, numel, reduce op / root, bucket layout)
 *     is folded into the group's running (count, hash) at enqueue time, in per-rank program order
 *     (rt_fx_audit_note). The next verified exchange on the group compares it like the trusted-path hash
 *     (ERR_DIST_SCHEDULE_MISMATCH "async collective schedule diverged", group aborted consistently).
 *  2. Groups that only ever run async work (DP gradient buckets) get a deferred verification point on the
 *     lane itself: ahead of every rt_fx_lane_every(pg)-th async collective of the group (default 16;
 *     ALIEN_ML_DIST_ASYNC_AUDIT=n, negotiated) a lane audit is enqueued: the stage kernel writes a header
 *     carrying the record snapshot (this collective included), one 128 B per rank all-gather, and
 *     alien_fx_audit compares the W headers on device into a sticky verdict in mapped host memory. No host
 *     wait is added: the verdict is read at the next host sync that joins the lane (NCCL_COMM_SYNC,
 *     EVENT_SYNC, STREAM_SYNC -1; rt_fx_lane_check), where every rank reports ERR_DIST_SCHEDULE_MISMATCH. An
 *     audit placed ahead of a count-divergent collective completes before that collective hangs, so the
 *     bounded wait's ERR_DIST_TIMEOUT is reported as the mismatch it is.
 *     Cost (4x A100, SHM): ~15-20 us of lane time per audit between small collectives, ~66 us between
 *     back-to-back 4 MiB ones (the all-gather is a rank barrier: the ring drain of one big collective no
 *     longer overlaps the next), i.e. ~0.3% at the default interval for 4 MiB collectives.
 *
 * The lane-audit trigger is a function of the folded record count and agreed state only, so ranks whose
 * schedules agree enqueue identical NCCL sequences. Residuals (docs/ML-GUIDE.md): divergent async results
 * may be consumed before the audit point (up to 16 collectives later, then the next lane sync); a count
 * divergence that hangs NCCL before the next lane audit still ends in the bounded ERR_DIST_TIMEOUT
 * (ALIEN_ML_DIST_ASYNC_AUDIT=1 audits ahead of every async collective); ALIEN_ML_DIST_FAST_EXCHANGE=0 (C1
 * preflight) skips the audit entirely.
 * ------------------------------------------------------------------------- */

/* Folds one collective that ran WITHOUT a verified exchange into group pg's deferred-audit record. Callers
 * fold only once the collective passed every local check (a locally rejected collective enqueues nothing
 * and is not folded). Also the hook for other unverified collectives (e.g. CUDA-graph-captured ones). */
static void rt_fx_audit_note(RtDistGroup *pg, const RtFxAuditRec *r) {
    uint64_t h = pg->fx_audit_n ? pg->fx_audit_hash : 1469598103934665603ULL;
    pg->fx_audit_hash = rt_fx_fnv(r, sizeof(*r), h);
    pg->fx_audit_n++;
    g_fx.n_audit_notes++;
}

/* FNV-1a bucket layout digest: the non-empty tensor count, then each non-empty numel in order. */
static inline uint64_t rt_fx_layout_hash(uint64_t h, int64_t v) {
    return rt_fx_fnv(&v, sizeof(v), h ? h : 1469598103934665603ULL);
}

/* Lane-audit resources (module, per-group device blocks, mapped verdicts); allocated once. */
static bool rt_fx_lane_resources(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (g_fx.adbuf && g_fx.vd_host) return true;
    rt_fx_init_syms(st);
    if (!rt_fx_load_module(st) || !g_fx.fn_audit || !g_fx.fn_stage) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "async schedule-audit kernels unavailable (PTX module load failed)");
        return false;
    }
    if (!g_fx.vd_host) {
        void *p = NULL;
        CUdeviceptr dp = 0;
        size_t vb = sizeof(RtFxVerdict) * RT_MAX_DIST_GROUPS;
        if (!g_fx.cuMemHostAlloc || !g_fx.cuMemHostGetDevicePointer || !g_fx.cuMemFreeHost ||
            g_fx.cuMemHostAlloc(&p, vb, 0x01u | 0x02u) != CUDA_SUCCESS || !p) {
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "async schedule-audit verdict (mapped pinned) allocation failed");
            return false;
        }
        if (g_fx.cuMemHostGetDevicePointer(&dp, p, 0) != CUDA_SUCCESS || !dp) {
            (void)g_fx.cuMemFreeHost(p);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "async schedule-audit verdict cannot be device-mapped");
            return false;
        }
        memset(p, 0, vb);
        g_fx.vd_host = (RtFxVerdict *)p;
        g_fx.vd_dev = dp;
    }
    if (!g_fx.adbuf) {
        size_t need = (size_t)RT_MAX_DIST_GROUPS * (RT_DIST_MAX_WORLD + 1) * RT_FX_HDR;
        CUdeviceptr d = 0;
        if (st->cu.cuMemAlloc_v2(&d, need) != CUDA_SUCCESS || !d) {
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "async schedule-audit device blocks (%zu B) allocation failed", need);
            return false;
        }
        g_fx.adbuf = d;
    }
    return true;
}

/* Called by the async enqueue paths after every local check and BEFORE their submission counters advance:
 * false (errcode set; nothing folded or enqueued, i.e. a plain local rejection) when lane audits are on for
 * pg but their resources are unavailable. */
static inline bool rt_fx_audit_prepare(RtState *st, const RtDistGroup *pg, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_fx_enabled(st) || pg->world_size <= 1 || rt_fx_lane_every(pg) == 0) return true;
    return rt_fx_lane_resources(st, errcode, errbuf, errsz);
}

/* Enqueues lane audit #pg->fx_lane_k on `lane` (see the section comment). */
static bool rt_fx_lane_audit(RtState *st, RtDistGroup *pg, CUstream lane, char *errcode, char *errbuf, size_t errsz) {
    int li = (int)(pg - g_dist_groups);
    if (pg->fx_lane_gen == 0) {
        if (++g_fx.lane_gen == 0) ++g_fx.lane_gen;
        pg->fx_lane_gen = g_fx.lane_gen;
    }
    RtFxHdr h;
    memset(&h, 0, sizeof(h));
    h.magic = RT_FX_MAGIC;
    h.rank = pg->rank;
    h.flags = RT_FX_FLAG_LANE_AUDIT;
    h.pf.pg_id = pg->pg_id;
    h.pf.op_code = RT_FX_OP_LANE_AUDIT;
    h.pf.seq_num = (int64_t)pg->fx_lane_k;
    h.audit_n = pg->fx_audit_n;
    h.audit_hash = pg->fx_audit_hash;
    h.check = rt_fx_fnv(&h, offsetof(RtFxHdr, check), 1469598103934665603ULL);
    uint64_t hw[16];
    memcpy(hw, &h, sizeof(hw));
    CUdeviceptr dsend = g_fx.adbuf + (CUdeviceptr)((size_t)li * (RT_DIST_MAX_WORLD + 1) * RT_FX_HDR);
    CUdeviceptr drecv = dsend + RT_FX_HDR, src = 0;
    uint64_t nb = 0;
    void *sp[19] = { &dsend, &src, &nb, &hw[0], &hw[1], &hw[2], &hw[3], &hw[4], &hw[5], &hw[6], &hw[7],
                     &hw[8], &hw[9], &hw[10], &hw[11], &hw[12], &hw[13], &hw[14], &hw[15] };
    CUdeviceptr vd = g_fx.vd_dev + (CUdeviceptr)((size_t)li * sizeof(RtFxVerdict));
    uint32_t w32 = (uint32_t)pg->world_size, r32 = (uint32_t)pg->rank, gen = pg->fx_lane_gen, idx = pg->fx_lane_k;
    void *ap[6] = { &drecv, &w32, &r32, &vd, &gen, &idx };
    bool ok = st->cu.cuLaunchKernel(g_fx.fn_stage, 1u, 1u, 1u, 32u, 1u, 1u, 0, lane, sp, NULL) == CUDA_SUCCESS;
    ok = ok && g_nccl.ncclAllGather((const void *)(uintptr_t)dsend, (void *)(uintptr_t)drecv, RT_FX_HDR, ncclUint8,
                                    pg->nccl_comm, lane) == ncclSuccess;
    ok = ok && st->cu.cuLaunchKernel(g_fx.fn_audit, 1u, 1u, 1u, 256u, 1u, 1u, 0, lane, ap, NULL) == CUDA_SUCCESS;
    if (!ok) {
        rt_dist_abort_group(pg);
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "async schedule lane audit launch failed on group %d", pg->pg_id);
        return false;
    }
    st->cuda_launches += 2;
    pg->fx_lane_k++;
    g_fx.n_lane_audits++;
    return true;
}

/* Async-collective hook, called right before the collective's first enqueue on its comm lane (after
 * rt_fx_audit_prepare and the submission counters): folds the record and, ahead of every
 * rt_fx_lane_every(pg)-th async collective of the group, enqueues a lane audit. False only when the audit
 * launch failed (errcode set, group aborted). No-op without the fast exchange. */
static inline bool rt_fx_audit_async(RtState *st, RtDistGroup *pg, CUstream lane, const RtFxAuditRec *r,
                              char *errcode, char *errbuf, size_t errsz) {
    if (!rt_fx_enabled(st) || pg->world_size <= 1) return true;
    rt_fx_audit_note(pg, r);
    uint32_t every = rt_fx_lane_every(pg);
    if (every == 0 || !g_fx.adbuf || !g_fx.vd_host) return true;
    if (++pg->fx_lane_cnt < every) return true;
    pg->fx_lane_cnt = 0;
    return rt_fx_lane_audit(st, pg, lane, errcode, errbuf, errsz);
}

/* Lane-audit verdicts at a host sync point that joined comm lanes (non-blocking reads of mapped memory):
 * false with ERR_DIST_SCHEDULE_MISMATCH (replacing any errcode, e.g. the ERR_DIST_TIMEOUT of a collective
 * that hung behind the divergence) when a completed lane audit of a group in scope (RT_LANE_ALL = -1: every
 * group) found a divergence. That group is aborted, gracefully when `drained` (its lane is idle, so its
 * communicator is consistent everywhere). Each divergence is reported once (a verified exchange that already
 * reported one for the group, via rt_dist_abort_group_consistent, suppresses it). */
static inline bool rt_fx_lane_check(int scope, bool drained, char *errcode, char *errbuf, size_t errsz) {
    if (!g_fx.vd_host) return true;
    bool ok = true;
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        if (scope >= 0 && i != scope) continue;
        RtDistGroup *pg = &g_dist_groups[i];
        if (!pg->active || pg->fx_lane_k == 0 || pg->fx_lane_reported || rt_dist_group_foreign(i)) continue;
        uint64_t tag = __atomic_load_n(&g_fx.vd_host[i].tag, __ATOMIC_ACQUIRE);
        if ((uint32_t)(tag >> 32) != pg->fx_lane_gen || (uint32_t)tag == 0) continue;
        const volatile RtFxVerdict *v = &g_fx.vd_host[i];
        int j = (int)(uint32_t)tag - 1;
        pg->fx_lane_reported = true;
        if (drained) rt_dist_abort_group_consistent(pg);
        else rt_dist_abort_group(pg);
        if (ok) {
            strcpy(errcode, "ERR_DIST_SCHEDULE_MISMATCH");
            snprintf(errbuf, errsz, "async collective schedule diverged on group %d (lane audit #%u): rank %d had "
                     "enqueued %u async collectives (hash %016" PRIx64 ") vs %u (%016" PRIx64 ") here since the last "
                     "verified exchange; group aborted", pg->pg_id, v->idx, j, v->their_n, v->their_hash, v->my_n,
                     v->my_hash);
        }
        ok = false;
    }
    return ok;
}

#endif

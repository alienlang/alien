/* CR5-W1: deterministic block-tiled CUDA column reduction.
 *
 * Sums axis 1 of a contiguous [outer, alen, inner] tensor into [outer, inner] (axis 0 of an
 * [M, N] matrix when outer == 1): the bias and LayerNorm parameter gradients of every training
 * step. The generated per-output kernels (cuda_op_reduce_sum_* in lib/ml/cuda_ops.aln) give
 * each output column one thread (or one block reading a single strided column) that walks all
 * alen rows serially, so a [16648, 256] reduction keeps one SM busy for milliseconds.
 *
 * The alien_colred_* kernels run 32 x 8 thread blocks: the 32 lanes of a warp read 32 adjacent
 * columns of one row (one coalesced 128/256-byte transaction), the 8 warps take interleaved
 * rows, and grid.y splits the rows into `split` contiguous chunks so every SM streams memory.
 * Each thread keeps four independent accumulators over a fixed row order, the block combines
 * its 8 row lanes in a fixed tree, and when split > 1 a second launch of the same kernel sums
 * the [outer, split, inner] partial buffer in a fixed order as well. No atomics: the result is
 * a pure function of the shape, so eager runs, captures and every CUDA Graph replay agree bit
 * for bit. The geometry depends only on the shape (never on the device's SM count or on
 * allocation pressure: a reduction whose partial buffer cannot be obtained fails instead of
 * switching to another summation order).
 *
 * Accumulator type: the generated warp and block sums and every f64 sum accumulate in their
 * dtype, and so do alien_colred_{f32,f64}. The generic f32 sum (cuda_op_reduce_sum_f32, tagged
 * RT_COLRED_ACC64) widens every element to f64 and rounds once at its store, matching the pure
 * f32 sum; alien_colred_w32* do the same (exact widening loads, f64 lanes, trees and partials,
 * one cvt.rn.f32.f64 at the final store), so rerouting it never loses binary32 accuracy.
 * cuda_op_reduce_wide_sum_f32 (a full reduction to one f32, launched with inner == 1) is never
 * rerouted: it has no columns to tile and already runs one 128-lane f64 tree.
 *
 * Numerical contract (relative to the generated kernel the launch named):
 *  - a finite tiled result is returned as is: the sum of the same values in a fixed pairwise
 *    order, so it can differ from the generated order by rounding only, and is finite only if
 *    every input is finite;
 *  - a non-finite tiled result (an Inf or NaN input, an intermediate overflow, or for ACC64 an
 *    f64 sum beyond the binary32 range) is recomputed by the finishing thread in the generated
 *    kernel's own order and accumulator type (sequential f64 from +0, rounded once, for the
 *    generic f32 kernel; sequential from +0 for the generic f64 kernel; the 32- or 128-lane
 *    strided partials and the warp-shuffle or shared-memory tree of the warp and block
 *    kernels), so it is bit-identical to the generated kernel. A finite exact sum therefore
 *    never turns into NaN or Inf through reassociation; only where the generated order itself
 *    overflows on finite data can the tiled result be the finite, more accurate sum instead
 *    (never for ACC64, whose f64 partial sums of binary32 data cannot overflow);
 *  - an exact zero has the generated kernel's sign: the generic kernel starts at +0 (so -0
 *    inputs sum to +0), the warp and block kernels start at their first element (so a column of
 *    -0 sums to -0, which the tiled kernel reproduces by accumulating from -0).
 *
 * rt_kernel_load tags a kernel for rerouting only when its PTX is byte-for-byte one of the
 * generated sum kernels (SHA-256 of everything after the emitter's fixed .version/.target
 * header, see RT_COLRED_TRUSTED) with the generated block shape and no alias declarations:
 * a user kernel that merely shares a name always runs as loaded. rt_kernel_launch then reroutes
 * a launch only when its arguments prove the generated kernel would compute exactly this
 * reduction (see rt_colred_try_route). ALIEN_ML_COLRED=0 at kernel load disables the rerouting.
 */
#ifndef ALIEN_ML_RT_CUDA_COLRED_H
#define ALIEN_ML_RT_CUDA_COLRED_H

#ifndef ALIEN_ML_HAVE_C9A_LEAVES
#error "rt_cuda_colred.h requires ALIEN_ML_HAVE_C9A_LEAVES and rt_c9a_cuda_leaves.o"
#endif

/* One kernel per (input, accumulator, output) type triple. Parameters (all u64): in, out, alen,
 * inner, rows per block, src, salen, mode. Block (32, 8, 1); grid (ceil(inner / 32), split,
 * outer). Block (bx, by, bz) sums rows [by * rpb, min(alen, (by + 1) * rpb)) of columns
 * bx * 32 + [0, 32) of outer slice bz and stores out[(bz * split + by) * inner + col]. The
 * accumulators start at -0 when mode & 8, else at +0 (an empty row range stores that
 * identity). When mode & 7 names a fixup order (RT_COLRED_FIX_*) and the stored sum is not
 * finite, the storing thread instead recomputes the column of the original [outer, salen,
 * inner] tensor src in that order. Inputs (LDI), src elements (LDS) and the result (STO,
 * checked by FIN after any narrowing) may be f32 around an f64 accumulator TA, whose element
 * shift ES_ACC sizes the shared tile (SMEM, row offsets O1..O7); ES_IN, ES_OUT and ES_SRC are
 * the element shifts of in, out and src, and STEP_SH is ES_IN + 3 (8 rows per step). */
/* Pure-Alien PTX emitted into build-time overlay rt_cuda_colred_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_colred.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_colred_ptx.h"
#else
__attribute__((unused)) static const char RT_CUDA_COLRED_PTX[] = "";
__attribute__((unused)) static const char *const RT_COLRED_PTX_HEADERS[1] = { NULL };
#endif
/* fn_colred slots: f32 and f64 sums in their own type, and the three f32 kernels accumulating in
 * f64 (one pass; pass 1 into f64 partials; pass 2 from f64 partials, fixing up from f32 src). */
enum { RT_COLRED_FN_F32 = 0, RT_COLRED_FN_F64 = 1, RT_COLRED_FN_W = 2, RT_COLRED_FN_W1 = 3, RT_COLRED_FN_W2 = 4,
       RT_COLRED_NFN = 5 };
static const char *const RT_COLRED_FN_NAMES[RT_COLRED_NFN] = {
    "alien_colred_f32", "alien_colred_f64", "alien_colred_w32", "alien_colred_w32p", "alien_colred_w32f",
};


/* Rerouted kernel families: the generated kernel's grid contract and minimum axis length, its
 * dtype, and ACC64 for f32 kernels that accumulate in f64 and round once at the store. */
enum { RT_COLRED_NONE = 0, RT_COLRED_AXIS = 1, RT_COLRED_WARP = 2, RT_COLRED_BLK = 3, RT_COLRED_F64 = 4,
       RT_COLRED_ACC64 = 8 };

/* Kernel mode bits: the fixup order of a non-finite result (low 3 bits) and the -0 identity. */
enum {
    RT_COLRED_FIX_SERIAL = 1,   /* generic kernel: k = 0 .. alen-1 from +0 */
    RT_COLRED_FIX_TREE32 = 2,   /* warp kernels: 32 strided partials, tree 16, 8, 4, 2, 1 */
    RT_COLRED_FIX_TREE128 = 3,  /* block f64: 128 strided partials, tree 64, 32, ..., 1 */
    RT_COLRED_FIX_TREE128W = 4, /* block f32: per-warp tree 16 .. 1, then (w0 + w1) + (w2 + w3) */
    RT_COLRED_NEG_ZERO = 8
};

/* The generated sum kernels (unchecked, then checked with the extra error-flag parameter): entry
 * name, PTX parameter count, block x, family tag and SHA-256 of the PTX after the header.
 * tests/ml/m13_cr5_cgraph_colred_test.aln regenerates every variant and fails when a digest is
 * stale (an emitter or cuda_ops.aln change then only disables rerouting until it is refreshed). */
typedef struct {
    const char *name;
    int nparams;
    unsigned bx;
    unsigned char tag;
    const char *sha256;
} RtColredTrusted;

static const RtColredTrusted RT_COLRED_TRUSTED[] = {
    {"cuda_op_reduce_sum_f32", 7, 64, RT_COLRED_AXIS | RT_COLRED_ACC64,
     "c57c074ce9e0a4b74aac3cec5ac37005b55f3670431d5a1c2e0f1ee2e855f22e"},
    {"cuda_op_reduce_sum_f64", 7, 64, RT_COLRED_AXIS | RT_COLRED_F64,
     "d504317c10c648f3d6baa28367e82194e971e379de6a60671a76e12a982fddf5"},
    {"cuda_op_reduce_warp_sum_f32", 7, 32, RT_COLRED_WARP,
     "0a690576e70f3533fea68cdbe889b87f35ed21870937af5139556bf411332162"},
    {"cuda_op_reduce_warp_sum_f64", 7, 32, RT_COLRED_WARP | RT_COLRED_F64,
     "dfeab37400b8316d48990654fc684940971ad20e459f47c7baa9aafc38ec1ded"},
    {"cuda_op_reduce_blk_sum_f32", 7, 128, RT_COLRED_BLK,
     "627f0a3d871b9322d10c29ac4fae0d9aa5ebf0227a95c71b584b7f644e74b04a"},
    {"cuda_op_reduce_blk_sum_f64", 7, 128, RT_COLRED_BLK | RT_COLRED_F64,
     "4a06f39453cd4ccccd0901c6083ebc02ccc3f06febf0b3b435fe49e3ec19f851"},
    {"cuda_op_reduce_sum_f32", 8, 64, RT_COLRED_AXIS | RT_COLRED_ACC64,
     "3e12410a64e71eb52cb14aa8ecb75f478c880b4f5b3dc00a842636945964a49e"},
    {"cuda_op_reduce_sum_f64", 8, 64, RT_COLRED_AXIS | RT_COLRED_F64,
     "e89b186cae912eb491cac40abbdb9feffce91cdc693ea385a2c6f041113a5846"},
    {"cuda_op_reduce_warp_sum_f32", 8, 32, RT_COLRED_WARP,
     "00fb9d48808c84fb7cb5ed3b9cfcbede1e2ea613b4143ba3cf9d481c94efd9c6"},
    {"cuda_op_reduce_warp_sum_f64", 8, 32, RT_COLRED_WARP | RT_COLRED_F64,
     "49f4e695e6f105005939108b974ea19a057bab39278fccec1ae92a52e1a71f33"},
    {"cuda_op_reduce_blk_sum_f32", 8, 128, RT_COLRED_BLK,
     "953ab6f8779d9f91391ece7e853afa532e6076960a3b5cafb72bb0aa76c25362"},
    {"cuda_op_reduce_blk_sum_f64", 8, 128, RT_COLRED_BLK | RT_COLRED_F64,
     "03bfe00fc76e188aa7d55e7d790e73e473f7656d4cb71577c3ff137fa891dac4"},
};

#ifndef RT_CUDA_COLRED_PTX_ONLY

/* Shorter axes stay on the generated kernel: it finishes in a few dependent loads per thread,
 * while the tiled kernel adds a block barrier and a 256-thread tile per 32 columns. A100 sweep of
 * f32 [alen, 1024] (bench_cr5_cgraph_colred.aln marginal graph-replay cost, generated -> tiled):
 * alen 1: 5.45 -> 5.65 us (0.96x), 2: 1.03x, 4: 1.05x, 8: 6.33 -> 4.96 us (1.28x), 16: 1.49x,
 * 32: 2.04x, 64: 3.07x; so axes of 8 rows or more are routed. */
#ifndef RT_COLRED_MIN_ROUTE_ALEN
#define RT_COLRED_MIN_ROUTE_ALEN 8
#endif
/* Smallest session partial buffer (fewer regrowths; the largest split needs < 256 KiB). */
#define RT_COLRED_SESSION_MIN_BYTES ((size_t)64 * 1024)
/* Driver result codes this file reports itself (CUDA_ERROR_INVALID_VALUE, CUDA_ERROR_OUT_OF_MEMORY). */
#define RT_COLRED_CU_INVALID 1
#define RT_COLRED_CU_OOM 2

static void rt_cgraph_mark_failed(RtState *st); /* rt_cuda_graph.h */

/* Launch geometry of one reduction; need is the partial buffer size in bytes (0 for one pass). */
typedef struct {
    uint64_t gx, split, gz, rpb, need, mode, k1, kp, k2, partial_mode;
} RtColredGeom;
_Static_assert(sizeof(RtColredGeom) == 80 && offsetof(RtColredGeom, gx) == 0 && offsetof(RtColredGeom, split) == 8 &&
               offsetof(RtColredGeom, gz) == 16 && offsetof(RtColredGeom, rpb) == 24 && offsetof(RtColredGeom, need) == 32 &&
               offsetof(RtColredGeom, mode) == 40 && offsetof(RtColredGeom, k1) == 48 && offsetof(RtColredGeom, kp) == 56 &&
               offsetof(RtColredGeom, k2) == 64 && offsetof(RtColredGeom, partial_mode) == 72, "colred plan ABI");
_Static_assert(sizeof(AlienArg) == 32 && offsetof(AlienArg, kind) == 0 && offsetof(AlienArg, dtype) == 4 &&
               offsetof(AlienArg, ptr) == 8 && offsetof(AlienArg, len) == 16 && offsetof(AlienArg, val.i64) == 24,
               "colred argument ABI");
_Static_assert(RT_COLRED_AXIS == 1 && RT_COLRED_WARP == 2 && RT_COLRED_BLK == 3 && RT_COLRED_F64 == 4 &&
               RT_COLRED_ACC64 == 8 && RT_COLRED_FN_F32 == 0 && RT_COLRED_FN_F64 == 1 && RT_COLRED_FN_W == 2 &&
               RT_COLRED_FN_W1 == 3 && RT_COLRED_FN_W2 == 4 && RT_COLRED_NFN == 5 && RT_COLRED_FIX_SERIAL == 1 &&
               RT_COLRED_FIX_TREE32 == 2 && RT_COLRED_FIX_TREE128 == 3 && RT_COLRED_FIX_TREE128W == 4 &&
               RT_COLRED_NEG_ZERO == 8 && RT_COLRED_CU_OOM == 2, "colred family, kernel and mode ABI");
extern int64_t c9a_colred(int64_t, int64_t, int64_t, int64_t, void *, int64_t);
extern int64_t c9a_route(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, const void *, int64_t,
                         int64_t, int64_t, int64_t, int64_t, void *, int64_t);
extern int64_t c9a_match(const void *, int64_t, const void *, int64_t, int64_t);
extern int64_t c9a_candidate(const void *, int64_t, const void *, int64_t, int64_t, int64_t, int64_t,
                             int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t c9a_workspace(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t c9a_failure(int64_t, int64_t);

/* Partial-buffer bytes a reduction of this shape and family needs (0: single pass or unsupported). */
static size_t rt_colred_scratch_bytes(int64_t outer, int64_t alen, int64_t inner, unsigned char tag) {
    RtColredGeom g = {0};
    return c9a_colred(outer, alen, inner, tag, &g, sizeof(g)) ? g.need : 0;
}

/* Loads the kernels once, outside any capture (module loads are illegal while capturing). */
static bool rt_cuda_ensure_colred_mod(RtState *st) {
    if (st->cu.colred_mod) return true;
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_capturing) return false;
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    return false;
#else
    CUmodule mod = NULL;
    if (st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_COLRED_PTX, 0, NULL, NULL) != CUDA_SUCCESS || !mod) return false;
    CUfunction fns[RT_COLRED_NFN] = {NULL};
    for (int i = 0; i < RT_COLRED_NFN; ++i) {
        if (st->cu.cuModuleGetFunction(&fns[i], mod, RT_COLRED_FN_NAMES[i]) != CUDA_SUCCESS || !fns[i]) {
            st->cu.cuModuleUnload(mod);
            return false;
        }
    }
    st->cu.colred_mod = mod;
    memcpy(st->cu.fn_colred, fns, sizeof(fns));
    return true;
#endif
}

/* Releases the session partial buffer, its event and the module at CUDA shutdown (after every
 * graph that may reference the module is gone; no graph ever references the session buffer). */
static void rt_cuda_colred_teardown(RtState *st) {
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (!cap_blocked && st->colred_ev_pending && st->colred_ev && st->cu.cuEventSynchronize)
        (void)st->cu.cuEventSynchronize(st->colred_ev);
    st->colred_ev_pending = false;
    if (!cap_blocked && st->colred_eager_ws && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(st->colred_eager_ws);
    st->colred_eager_ws = 0;
    st->colred_eager_bytes = st->colred_eager_alloc = 0;
    if (st->colred_ev) {
        if (!cap_blocked && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(st->colred_ev);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)st->colred_ev);
    }
    st->colred_ev = NULL;
    if (st->cu.colred_mod) {
        if (!cap_blocked && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(st->cu.colred_mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)st->cu.colred_mod);
    }
    st->cu.colred_mod = NULL;
    memset(st->cu.fn_colred, 0, sizeof(st->cu.fn_colred));
}

/* Classifies a freshly loaded PTX kernel: RT_COLRED_TRUSTED's tag when the code is exactly one
 * of the generated sum kernels (emitter header, then a body whose SHA-256 is listed for this
 * entry name and parameter count), loaded with the generated block shape and no alias
 * declarations. Anything else, or ALIEN_ML_COLRED=0, yields RT_COLRED_NONE. */
static unsigned char rt_colred_kernel_tag(const uint8_t *code, size_t len, const char *name, int nparams,
                                          uint32_t bx, uint32_t by, uint32_t bz, int naliases) {
    if (!code || !name) return RT_COLRED_NONE;
    int mode = rt_c9a_mode("ALIEN_ML_COLRED");
    size_t skip = 0;
    /* After the fixed emit-ptx header the body is identical for both targets,
     * so the same trusted digest covers every emitted variant. */
    for (size_t i = 0; i < sizeof(RT_COLRED_PTX_HEADERS) / sizeof(RT_COLRED_PTX_HEADERS[0]) && !skip; ++i) {
        if (!RT_COLRED_PTX_HEADERS[i]) continue;
        size_t hl = strlen(RT_COLRED_PTX_HEADERS[i]);
        if (c9a_match(code, len, RT_COLRED_PTX_HEADERS[i], hl, 1)) skip = hl;
    }
    if (!skip) return RT_COLRED_NONE;
    char hex[65] = {0};
    bool hashed = false;
    for (size_t i = 0; i < sizeof(RT_COLRED_TRUSTED) / sizeof(RT_COLRED_TRUSTED[0]); ++i) {
        const RtColredTrusted *e = &RT_COLRED_TRUSTED[i];
        if (!c9a_candidate(name, strnlen(name, 64), e->name, strlen(e->name), nparams, e->nparams,
                           bx, e->bx, by, bz, naliases, mode)) continue;
        if (!hashed) {
            RtSha256 ctx = {0};
            rt_sha256_init(&ctx);
            rt_sha256_update(&ctx, code + skip, len - skip);
            rt_sha256_hex(&ctx, hex);
            hashed = true;
        }
        if (c9a_match(hex, 64, e->sha256, strlen(e->sha256), 0)) return e->tag;
    }
    return RT_COLRED_NONE;
}

/* One launch of the tiled kernel over [outer, alen, inner] with the given rows per block. */
static CUresult rt_colred_launch1(RtState *st, CUfunction fn, CUdeviceptr in, CUdeviceptr out,
                                  uint64_t alen, uint64_t inner, uint64_t rpb, CUdeviceptr src,
                                  uint64_t salen, uint64_t mode, uint32_t gx, uint32_t split, uint32_t gz) {
    void *params[8] = { &in, &out, &alen, &inner, &rpb, &src, &salen, &mode };
    CUresult r = st->cu.cuLaunchKernel(fn, gx, split, gz, 32u, 8u, 1u, 0, st->cu.stream, params, NULL);
    if (r == CUDA_SUCCESS) st->cuda_launches++;
    return r;
}

/* The session partial buffer for an eager reduction: waits for its last writer when that ran
 * on another stream (STREAM_SET, the comm stream) or before replacing a too small buffer, so a
 * buffer is never written by two streams at once and is only ever pooled once idle. */
static CUresult rt_colred_session_ws(RtState *st, size_t need, CUdeviceptr *out) {
    if (st->colred_ev_pending && (st->colred_ev_stream != st->cu.stream || st->colred_eager_bytes < need)) {
        CUresult r = st->cu.cuEventSynchronize(st->colred_ev);
        if (r != CUDA_SUCCESS) {
            st->poisoned = true;
            return r;
        }
        st->colred_ev_pending = false;
    }
    if (st->colred_eager_bytes < need) {
        if (st->colred_eager_ws) rt_cuda_free_dev(st, st->colred_eager_ws, st->colred_eager_alloc);
        st->colred_eager_ws = 0;
        st->colred_eager_bytes = st->colred_eager_alloc = 0;
        size_t want = need < RT_COLRED_SESSION_MIN_BYTES ? RT_COLRED_SESSION_MIN_BYTES : need;
        CUdeviceptr p = 0;
        size_t alloc = 0;
        if (!rt_cuda_alloc_dev(st, want, &p, &alloc)) return RT_COLRED_CU_OOM;
        st->colred_eager_ws = p;
        st->colred_eager_bytes = want;
        st->colred_eager_alloc = alloc;
    }
    *out = st->colred_eager_ws;
    return CUDA_SUCCESS;
}

/* Marks the session buffer busy until the work just enqueued on st->cu.stream completes. Without
 * an event the writer is drained here instead (a failed drain poisons the session, which keeps
 * the buffer out of every later use until shutdown). */
static CUresult rt_colred_session_retire(RtState *st) {
    if (!st->colred_ev && st->cu.cuEventCreate &&
        st->cu.cuEventCreate(&st->colred_ev, 0x2u /* CU_EVENT_DISABLE_TIMING */) != CUDA_SUCCESS)
        st->colred_ev = NULL;
    if (st->colred_ev && st->cu.cuEventRecord && st->cu.cuEventSynchronize &&
        st->cu.cuEventRecord(st->colred_ev, st->cu.stream) == CUDA_SUCCESS) {
        st->colred_ev_pending = true;
        st->colred_ev_stream = st->cu.stream;
        return CUDA_SUCCESS;
    }
    st->colred_ev_pending = false;
    return rt_cuda_sync(st);
}

/* Finds the partial buffer of a two-pass reduction: plan-owned scratch ws when large enough, the
 * session buffer for eager work, or a pooled block inside a caller's CGRAPH capture (freed back
 * during the capture, so CGRAPH_END pins it to the graph). A plan's own capture must have been
 * lent its scratch before capture; otherwise this fails, so the summation order never depends on
 * whether memory was available. */
static CUresult rt_colred_partials(RtState *st, size_t need, CUdeviceptr ws, size_t ws_bytes,
                                   CUdeviceptr *part, size_t *pooled_alloc, bool *session) {
    *part = 0;
    *pooled_alloc = 0;
    *session = false;
    int policy = (int)c9a_workspace(ws, ws_bytes, need, st->cu.is_capturing, st->plan_own_capture,
                                    st->cu.capturing_gid, RT_MAX_CGRAPHS);
    if (policy == 1) {
        *part = ws;
        return CUDA_SUCCESS;
    }
    if (policy == 2) {
        CUresult r = rt_colred_session_ws(st, need, part);
        *session = r == CUDA_SUCCESS;
        return r;
    }
    if (policy != 3)
        return RT_COLRED_CU_OOM;
    return rt_cuda_alloc_dev(st, need, part, pooled_alloc) ? CUDA_SUCCESS : RT_COLRED_CU_OOM;
}

/* Sums axis 1 of [outer, alen, inner] into out on st->cu.stream with the family's mode (tag).
 * *submitted reports whether any launch was enqueued, even when a later one failed. */
static CUresult rt_cuda_colred_sum(RtState *st, unsigned char tag, CUdeviceptr in, CUdeviceptr out,
                                   int64_t outer, int64_t alen, int64_t inner,
                                   CUdeviceptr ws, size_t ws_bytes, bool *submitted) {
    /* One pass, pass 1 (into partials) and pass 2 (partials into out): the same kernel except for
     * ACC64 f32 sums, whose partials are f64 so the whole sum rounds to binary32 only once. */
    RtColredGeom g = {0};
    *submitted = false;
    if (!c9a_colred(outer, alen, inner, tag, &g, sizeof(g)) || !st->cu.fn_colred[g.k1] ||
        !st->cu.fn_colred[g.kp] || !st->cu.fn_colred[g.k2]) return RT_COLRED_CU_INVALID;
    size_t need = g.need;
    CUdeviceptr part = 0;
    size_t pooled_alloc = 0;
    bool session = false;
    CUresult r = need > 0 ? rt_colred_partials(st, need, ws, ws_bytes, &part, &pooled_alloc, &session)
                          : CUDA_SUCCESS;
    if (r != CUDA_SUCCESS) return r;
    r = rt_colred_launch1(st, st->cu.fn_colred[need ? g.kp : g.k1], in, need ? part : out, alen, inner,
                          g.rpb, in, alen, need ? g.partial_mode : g.mode, g.gx, g.split, g.gz);
    *submitted = r == CUDA_SUCCESS;
    if (need && *submitted)
        r = rt_colred_launch1(st, st->cu.fn_colred[g.k2], part, out, g.split, inner, g.split,
                              in, alen, g.mode, g.gx, 1, g.gz);
    if (session && *submitted) {
        CUresult q = rt_colred_session_retire(st);
        if (r == CUDA_SUCCESS) r = q;
    }
    /* Only inside a caller's capture: nothing ran yet, the block is pinned by CGRAPH_END, and an
     * error marks the capture failed (rt_colred_kernel_hook) so the graph is never published. */
    if (pooled_alloc) rt_cuda_free_dev(st, part, pooled_alloc);
    if (r == CUDA_SUCCESS) st->colred_launches++;
    return r;
}

/* Proves a generated-kernel launch is exactly "out[o, i] = sum_k in[o, k, i]" over valid,
 * distinct buffers, with a grid covering every output, so rerouting it cannot change which
 * outputs are written. Fills the shape and buffers; false keeps the generated kernel. */
static bool rt_colred_try_route(const RtKernel *k, uint32_t gx, uint32_t gy, uint32_t gz, int nargs,
                                const AlienArg *args, RtSlot *const *slots, int64_t dims[3],
                                CUdeviceptr *in, CUdeviceptr *out) {
    if (!k->colred || nargs != 5 || !args || !slots || !slots[0] || !slots[1]) return false;
    /* The warp and block kernels store nothing for shorter axes (and their fixup needs every lane). */
    if (!c9a_route(k->colred, gx, gy, gz, k->bx, RT_COLRED_MIN_ROUTE_ALEN, args, 5 * sizeof(*args),
                   slots[0]->numel, slots[1]->numel, slots[0]->dev_ptr, slots[1]->dev_ptr, dims, 3 * sizeof(*dims)))
        return false;
    *in = slots[0]->dev_ptr;
    *out = slots[1]->dev_ptr;
    return true;
}

/* rt_kernel_launch hook: returns true when the launch was rerouted (its outcome in *ok, with
 * the checked error flag 0 since every access was bounds-proven), false to run the kernel. A
 * failure after a submitted launch still honours the requested sync, and inside a caller's
 * capture marks it failed so a half-recorded reduction is never published. */
static bool rt_colred_kernel_hook(RtState *st, const RtKernel *k, uint32_t gx, uint32_t gy, uint32_t gz,
                                  bool checked, bool sync_after, int nargs, const AlienArg *args,
                                  RtSlot *const *slots, bool *submitted, bool *ok,
                                  char *errcode, char *errbuf, size_t errsz) {
    int64_t dims[3] = {0};
    CUdeviceptr in = 0, out = 0;
    if (!rt_colred_try_route(k, gx, gy, gz, nargs, args, slots, dims, &in, &out)) return false;
    if (!rt_cuda_ensure_colred_mod(st)) return false;
    bool sub = false;
    CUresult r = rt_cuda_colred_sum(st, k->colred, in, out, dims[0], dims[1], dims[2],
                                    st->colred_ws, st->colred_ws_bytes, &sub);
    if (sub && submitted) *submitted = true;
    if (sub && (checked || sync_after) && !st->cu.is_capturing) {
        CUresult q = rt_cuda_sync(st);
        if (r == CUDA_SUCCESS) r = q;
    }
    if (r != CUDA_SUCCESS) rt_cgraph_mark_failed(st);
    *ok = (r == CUDA_SUCCESS && !st->poisoned);
    if (!*ok) {
        int id = (int)c9a_failure(st->poisoned, r);
        rt_c9a_error(id, NULL, r, errcode, errbuf, errsz);
    }
    return true;
}

#endif /* !RT_CUDA_COLRED_PTX_ONLY */
#endif /* ALIEN_ML_RT_CUDA_COLRED_H */

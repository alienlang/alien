#ifndef ALIEN_ML_RT_NCCL_P2P_H
#define ALIEN_ML_RT_NCCL_P2P_H

/* rt_nccl_p2p.h -- NCCL point-to-point and multi-group extensions for alien-ml-rt.
 *
 *  - DIST_SEND / DIST_RECV / DIST_SENDRECV: ncclSend/ncclRecv always issued inside
 *    ncclGroupStart/ncclGroupEnd, so simultaneous bidirectional exchanges (1F1B
 *    pipeline steady state, ring shifts) can never deadlock on stream ordering.
 *  - DIST_ALLTOALL: grouped all-to-all (W-1 send/recv pairs + local self copy).
 *  - DIST_SPLIT: 2D-mesh sub-communicators.  ncclCommSplit only exists in
 *    NCCL >= 2.18, so the split is emulated over the parent communicator: an
 *    in-place ncclAllGather of (color, key), then of each sub-group leader's
 *    ncclUniqueId, then one ncclCommInitRank per rank.  No extra TCP ports.
 *  - Uneven-count NCCL ALLGATHER / REDUCESCATTER (floor shards used by ZeRO-1 and
 *    FSDP when numel % W != 0) via grouped ncclBroadcast / ncclReduce.
 *  - Bounded NCCL completion waits: cuStreamQuery polling with the group timeout
 *    plus ncclCommGetAsyncError; on expiry the communicator is aborted with
 *    ncclCommAbort and the RPC fails with ERR_DIST_TIMEOUT instead of hanging.
 *    Like the TCP backend, DIST_INIT timeout_ms bounds every collective of the group;
 *    ALIEN_ML_NCCL_TIMEOUT_MS overrides it for NCCL waits (0 = unbounded, legacy).
 *  - Eager P2P pre-connection: NCCL 2.10 connects send/recv lazily inside the
 *    host-blocking ncclGroupEnd, which no stream wait can bound.  Groups of up to
 *    RT_NCCL_PRECONNECT_MAX_WORLD ranks therefore exchange one element with every
 *    peer right after ncclCommInitRank (all ranks are known present then), so later
 *    P2P and all-to-all calls only ever block on the stream, where the timeout applies.
 *
 * All optional NCCL entry points are resolved lazily from the already-loaded
 * libnccl handle, so older/mock NCCL libraries keep working for the base verbs.
 * Included at the end of rt_dist.h (the guard makes direct inclusion safe too). */

#include "rt_dist.h"
#include <stddef.h>

#define NCCL_P2P_SEND_RECV 1
#define NCCL_ALL_TO_ALL 1
#define RT_NCCL_SPLIT_NOCOLOR (-1)
#define RT_CUDA_ERROR_NOT_READY 600
#define RT_NCCL_UID_BYTES ((int64_t)sizeof(ncclUniqueId))
#define RT_NCCL_PRECONNECT_MAX_WORLD 16

#define RT_P2P_AR_CTAS 8u
#define RT_P2P_AR_THREADS 256u
#define RT_P2P_AR_HDR_BYTES 4096u
#define RT_P2P_AR_DEFAULT_BYTES (512u * 1024u)
#define RT_P2P_AR_MIN_BYTES 4096u
#define RT_P2P_AR_HARD_MAX_BYTES (4u * 1024u * 1024u)
#define RT_CU_IPC_MEM_LAZY_ENABLE_PEER_ACCESS 0x1u
#define RT_CU_P2P_ATTR_NATIVE_ATOMIC 3
#define RT_CU_MEMHOSTREGISTER_DEVICEMAP 0x2u

typedef struct {
    int64_t ptr, numel, nbytes, dtype, is_cuda, flags, present, slot_id;
} RtP2pSlotDesc;
_Static_assert(sizeof(RtP2pSlotDesc) == 64 && offsetof(RtP2pSlotDesc, slot_id) == 56, "RtP2pSlotDesc layout");
typedef struct {
    int64_t nm, sub_rank, leader_rank, bad_peer;
    int32_t members[RT_DIST_MAX_WORLD];
    int32_t tmp[RT_DIST_MAX_WORLD];
} RtP2pSplitBuf;
_Static_assert(sizeof(RtP2pSplitBuf) == 2080 && offsetof(RtP2pSplitBuf, members) == 32 &&
                   offsetof(RtP2pSplitBuf, tmp) == 1056,
               "RtP2pSplitBuf layout");
typedef struct {
    int64_t total, uniform, bad_rank;
} RtP2pAgOut;
_Static_assert(sizeof(RtP2pAgOut) == 24 && offsetof(RtP2pAgOut, bad_rank) == 16, "RtP2pAgOut layout");
typedef struct {
    int64_t req_max_bytes, cta_stride, sender_stride, total_bytes, shm_bytes;
} RtP2pArGeom;
_Static_assert(sizeof(RtP2pArGeom) == 40 && offsetof(RtP2pArGeom, shm_bytes) == 32, "RtP2pArGeom layout");
typedef struct {
    int64_t all_api_ok, all_already_ready, err_code, err_rank;
    int32_t all_devs[RT_DIST_MAX_WORLD];
} RtP2pArAgreeBuf;
_Static_assert(sizeof(RtP2pArAgreeBuf) == 1056 && offsetof(RtP2pArAgreeBuf, all_devs) == 32, "RtP2pArAgreeBuf layout");
typedef struct {
    int64_t all_topo_ok, all_nvlink, use_shm, pad0;
} RtP2pArTopoOut;
_Static_assert(sizeof(RtP2pArTopoOut) == 32 && offsetof(RtP2pArTopoOut, use_shm) == 16, "RtP2pArTopoOut layout");
typedef struct {
    int64_t p2p_ready, is_shm, world, rank, dtype, red_op, in_cuda, numel, nbytes, max_bytes;
} RtP2pArPlanIn;
_Static_assert(sizeof(RtP2pArPlanIn) == 80 && offsetof(RtP2pArPlanIn, max_bytes) == 72, "RtP2pArPlanIn layout");
typedef struct {
    int64_t is_shm, world, dtype, red_op, numel, nbytes, cta_stride, in_ptr, out_ptr;
} RtP2pArLaunchIn;
_Static_assert(sizeof(RtP2pArLaunchIn) == 72 && offsetof(RtP2pArLaunchIn, out_ptr) == 64, "RtP2pArLaunchIn layout");
typedef struct {
    int64_t fn_id, nctas, nthreads, cshift, nv_or_n, is_generic;
} RtP2pArLaunchOut;
_Static_assert(sizeof(RtP2pArLaunchOut) == 48 && offsetof(RtP2pArLaunchOut, is_generic) == 40,
               "RtP2pArLaunchOut layout");
typedef struct {
    int64_t kind, world, rank, arg_world, ev_slot, wire_bf16, p2p_ok, has_d2d_async, st_is_cuda, in_h, out_h;
} RtP2pCommIn;
_Static_assert(sizeof(RtP2pCommIn) == 88 && offsetof(RtP2pCommIn, out_h) == 80, "RtP2pCommIn layout");
typedef struct {
    int64_t err_code, err_aux, ndt, do_cast, need_p2p, send_tot, recv_tot, stage_bytes;
} RtP2pCommOut;
_Static_assert(sizeof(RtP2pCommOut) == 64 && offsetof(RtP2pCommOut, stage_bytes) == 56, "RtP2pCommOut layout");
typedef struct {
    RtP2pCommIn in;
    RtP2pSlotDesc slots[2];
} RtP2pA2avIn;
_Static_assert(sizeof(RtP2pA2avIn) == 216 && offsetof(RtP2pA2avIn, slots) == 88, "RtP2pA2avIn layout");
typedef struct {
    RtP2pCommOut out;
    int64_t send_off[RT_DIST_MAX_WORLD];
    int64_t recv_off[RT_DIST_MAX_WORLD];
} RtP2pA2avOut;
_Static_assert(sizeof(RtP2pA2avOut) == 4160 && offsetof(RtP2pA2avOut, send_off) == 64 &&
                   offsetof(RtP2pA2avOut, recv_off) == 2112,
               "RtP2pA2avOut layout");

#ifndef ALIEN_ML_HAVE_W3C_LEAVES
#error "rt_nccl_p2p.h requires -DALIEN_ML_HAVE_W3C_LEAVES + rt_nccl_p2p_leaves.o"
#endif
extern int64_t p2p_as_parse_timeout_ms(const uint8_t *s, int64_t n, int64_t dflt);
extern int64_t p2p_as_wait_decision(int64_t elapsed, int64_t timeout, int64_t err_since, int64_t now,
                                    int64_t async_err);
extern int64_t p2p_as_ag_validate_counts(const uint8_t *counts, int64_t cn, int64_t w_rank, int64_t mine, uint8_t *out,
                                         int64_t on);
extern int64_t p2p_as_rs_chunk_bounds(int64_t numel, int64_t j, int64_t w, uint8_t *out, int64_t on);
extern int64_t p2p_as_sendrecv_validate(int64_t w_rank, int64_t sp, int64_t rp, int64_t sdt_rdt, int64_t rnumel);
extern int64_t p2p_as_split_local_validate(int64_t parent_id, int64_t new_id, int64_t color, int64_t new_active);
extern int64_t p2p_as_split_plan(const uint8_t *kv, int64_t kvn, int64_t w_pr, int64_t color, uint8_t *buf, int64_t bn);
extern int64_t p2p_as_uid_is_zero(const uint8_t *uid, int64_t un);
extern int64_t p2p_as_find_not_ready(const uint8_t *readies, int64_t rn, int64_t w);
extern int64_t p2p_as_dev_ranges_overlap(int64_t a0, int64_t an, int64_t b0, int64_t bn);
extern int64_t p2p_as_shm_path_ok(const uint8_t *path, int64_t pn);
extern int64_t p2p_as_align_up_256(int64_t n);
extern int64_t p2p_as_ar_clamp_geom(int64_t req_max_bytes, int64_t w, uint8_t *out, int64_t on);
extern int64_t p2p_as_ar_agree_check(const uint8_t *agree, int64_t an, int64_t w, uint8_t *buf, int64_t bn);
extern int64_t p2p_as_ar_topo_decide(const uint8_t *topo, int64_t tn, int64_t w, uint8_t *out, int64_t on);
extern int64_t p2p_as_ar_all_ok(const uint8_t *buf, int64_t bn, int64_t w, int64_t stride);
extern int64_t p2p_as_ar_eligible(const uint8_t *in, int64_t in_n);
extern int64_t p2p_as_ar_launch_plan(const uint8_t *in, int64_t in_n, uint8_t *out, int64_t on);
extern int64_t p2p_as_parse_redop(const uint8_t *s, int64_t n);
extern int64_t p2p_as_parse_wire_prec(const uint8_t *s, int64_t n);
extern int64_t p2p_as_cast_grid(int64_t src, int64_t dst, int64_t n);
extern int64_t p2p_as_wait_slot_has(const uint8_t *streams, int64_t sn, int64_t nstreams, int64_t mask_bit,
                                    int64_t stream_ptr);
extern int64_t p2p_as_wait_slot_add(uint8_t *streams, int64_t sn, int64_t nstreams, int64_t mask_and_write,
                                    int64_t stream_ptr);
extern int64_t p2p_as_comm_plan(const uint8_t *in, int64_t in_n, const uint8_t *slots, int64_t sln, uint8_t *out,
                                int64_t on);
extern int64_t p2p_as_comm_a2av_plan(const uint8_t *ins, int64_t inn, const uint8_t *sp, int64_t spn, uint8_t *oo,
                                     int64_t oon);

static inline void rt_p2p_fill_slot(RtP2pSlotDesc *d, const RtSlot *s) {
    memset(d, 0, sizeof(*d));
    if (!s) return;
    d->ptr = s->is_cuda ? (int64_t)(uint64_t)s->dev_ptr : (int64_t)(uintptr_t)s->host_ptr;
    d->numel = s->numel;
    d->nbytes = (int64_t)(uint64_t)s->nbytes;
    d->dtype = (int64_t)s->dtype;
    d->is_cuda = s->is_cuda ? 1 : 0;
    d->flags = (s->is_mmap ? 1 : 0) | (s->is_kv_pool ? 2 : 0);
    d->present = 1;
    d->slot_id = (int64_t)(uintptr_t)s;
}

typedef struct {
    char reserved[64];
} RtCUipcMemHandle;

typedef struct {
    bool tried;
    bool p2p_ok;
    int version;
    ncclResult_t (*ncclSend)(const void *, size_t, ncclDataType_t, int, ncclComm_t, CUstream);
    ncclResult_t (*ncclRecv)(void *, size_t, ncclDataType_t, int, ncclComm_t, CUstream);
    ncclResult_t (*ncclGroupStart)(void);
    ncclResult_t (*ncclGroupEnd)(void);
    ncclResult_t (*ncclReduce)(const void *, void *, size_t, ncclDataType_t, ncclRedOp_t, int,
                               ncclComm_t, CUstream);
    ncclResult_t (*ncclCommAbort)(ncclComm_t);
    ncclResult_t (*ncclCommGetAsyncError)(ncclComm_t, ncclResult_t *);
    ncclResult_t (*ncclGetVersion)(int *);
    bool cu_tried;
    void *cu_dl_handle;
    CUresult (*cuStreamQuery)(CUstream);
    CUresult (*cuEventQuery)(CUevent);
    CUresult (*cuStreamWaitEvent)(CUstream, CUevent, unsigned int);
    CUresult (*cuDeviceCanAccessPeer)(int *, CUdevice, CUdevice);
    CUresult (*cuDeviceGetP2PAttribute)(int *, int, CUdevice, CUdevice);
    CUresult (*cuIpcGetMemHandle)(RtCUipcMemHandle *, CUdeviceptr);
    CUresult (*cuIpcOpenMemHandle)(CUdeviceptr *, RtCUipcMemHandle, unsigned int);
    CUresult (*cuIpcCloseMemHandle)(CUdeviceptr);
    CUresult (*cuMemHostRegister)(void *, size_t, unsigned int);
    CUresult (*cuMemHostGetDevicePointer)(CUdeviceptr *, void *, unsigned int);
    CUresult (*cuMemHostUnregister)(void *);
    CUresult (*cuMemHostAlloc)(void **, size_t, unsigned int);
    CUresult (*cuMemFreeHost)(void *);
    CUresult (*cuCtxGetStreamPriorityRange)(int *, int *);
    CUresult (*cuStreamCreateWithPriority)(CUstream *, unsigned int, int);
    /* Persistent per-PG host-mapped control blocks: [0]=active_gen, [1]=timeout_hit, [2]=stale_hit
     * plus a GPU-local L2-cached active_gen mirror for zero-PCIe-overhead entry guard checks. */
    uint32_t *ctrl_host[RT_MAX_DIST_GROUPS];
    CUdeviceptr ctrl_dev[RT_MAX_DIST_GROUPS];
    CUdeviceptr dev_gen[RT_MAX_DIST_GROUPS];
    uint32_t next_gen;
    /* Cached PTX 7.0 direct P2P & Zero-Copy SHM one-shot AllReduce module & entrypoints */
    CUmodule p2p_mod;
    CUfunction fn_f32_w2_v4;
    CUfunction fn_f32_w4_v4;
    CUfunction fn_bf16_w2_v4;
    CUfunction fn_bf16_w4_v4;
    CUfunction fn_f32_generic;
    CUfunction fn_bf16_generic;
    CUfunction fn_shm_f32_w2_v4;
    CUfunction fn_shm_bf16_w2_v4;
    CUfunction fn_shm_f32_w4_v4;
    CUfunction fn_shm_bf16_w4_v4;
    CUfunction fn_shm_f32_generic;
    CUfunction fn_shm_bf16_generic;
    /* Cached PTX 7.0 BF16 wire-compression cast module & entrypoints */
    CUmodule bf16_cast_mod;
    CUfunction fn_f32_to_bf16;
    CUfunction fn_bf16_to_f32;
} RtNcclP2pApi;

static RtNcclP2pApi g_nccl_p2p;

/* -------------------------------------------------------------------------
 * Built-in PTX 7.0 Direct NVLink/PCIe Push-Based One-Shot AllReduce Kernels
 *
 * Each CTA b in 0..7 pushes its local input slice via 128-bit posted writes
 * into every peer's local inbox[slot][rank], syncs CTA-to-CTA via device-resident
 * monotonic generation flags (zero host sync, 100% CUDA Graph capture+replay safe),
 * and reduces exclusively from local HBM2e (zero remote PCIe reads!).
 * Every kernel compiles with 0 B stack and 0 B spills on sm_80/sm_90.
 * ------------------------------------------------------------------------- */

/* Pure-Alien PTX emitted into build-time overlay rt_nccl_p2p_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_nccl_p2p.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_nccl_p2p_ptx.h"
#endif

/* Clears all cached optional CUDA driver symbols (used on dlclose and before switching driver DSOs). */
static void rt_nccl_p2p_clear_cuda_syms(void) {
    g_nccl_p2p.cu_tried = false;
    g_nccl_p2p.cu_dl_handle = NULL;
    g_nccl_p2p.cuStreamQuery = NULL;
    g_nccl_p2p.cuEventQuery = NULL;
    g_nccl_p2p.cuStreamWaitEvent = NULL;
    g_nccl_p2p.cuDeviceCanAccessPeer = NULL;
    g_nccl_p2p.cuDeviceGetP2PAttribute = NULL;
    g_nccl_p2p.cuIpcGetMemHandle = NULL;
    g_nccl_p2p.cuIpcOpenMemHandle = NULL;
    g_nccl_p2p.cuIpcCloseMemHandle = NULL;
    g_nccl_p2p.cuMemHostRegister = NULL;
    g_nccl_p2p.cuMemHostGetDevicePointer = NULL;
    g_nccl_p2p.cuMemHostUnregister = NULL;
    g_nccl_p2p.cuMemHostAlloc = NULL;
    g_nccl_p2p.cuMemFreeHost = NULL;
    g_nccl_p2p.cuCtxGetStreamPriorityRange = NULL;
    g_nccl_p2p.cuStreamCreateWithPriority = NULL;
}

static void rt_nccl_p2p_on_cuda_dlclose(void *dl_handle) {
    if (!dl_handle || g_nccl_p2p.cu_dl_handle != dl_handle) return;
    rt_nccl_p2p_clear_cuda_syms();
}

/* Resolves optional NCCL/CUDA entry points once per loaded DSO; never fails the base NCCL load. */
static void rt_nccl_p2p_resolve(RtState *st) {
    if (!g_nccl_p2p.tried && g_nccl.loaded && g_nccl.dl_handle) {
        void *h = g_nccl.dl_handle;
        g_nccl_p2p.tried = true;
        bool ok = true;
        ok = rt_nccl_load_sym(h, "ncclSend", &g_nccl_p2p.ncclSend) && ok;
        ok = rt_nccl_load_sym(h, "ncclRecv", &g_nccl_p2p.ncclRecv) && ok;
        ok = rt_nccl_load_sym(h, "ncclGroupStart", &g_nccl_p2p.ncclGroupStart) && ok;
        ok = rt_nccl_load_sym(h, "ncclGroupEnd", &g_nccl_p2p.ncclGroupEnd) && ok;
        g_nccl_p2p.p2p_ok = ok;
        (void)rt_nccl_load_sym(h, "ncclReduce", &g_nccl_p2p.ncclReduce);
        (void)rt_nccl_load_sym(h, "ncclCommAbort", &g_nccl_p2p.ncclCommAbort);
        (void)rt_nccl_load_sym(h, "ncclCommGetAsyncError", &g_nccl_p2p.ncclCommGetAsyncError);
        (void)rt_nccl_load_sym(h, "ncclGetVersion", &g_nccl_p2p.ncclGetVersion);
        if (g_nccl_p2p.ncclGetVersion) {
            int v = 0;
            if (g_nccl_p2p.ncclGetVersion(&v) == ncclSuccess) g_nccl_p2p.version = v;
        }
    }
    if (st && st->is_cuda && st->cu.loaded && st->cu.dl_handle &&
        (!g_nccl_p2p.cu_tried || g_nccl_p2p.cu_dl_handle != st->cu.dl_handle)) {
        rt_nccl_p2p_clear_cuda_syms();
        g_nccl_p2p.cu_tried = true;
        g_nccl_p2p.cu_dl_handle = st->cu.dl_handle;
        void *dl = st->cu.dl_handle, *sym;
#define RT_P2P_CU_SYM(field, n1)                                                                                       \
    do {                                                                                                               \
        sym = dlsym(dl, n1);                                                                                           \
        if (sym) memcpy(&g_nccl_p2p.field, &sym, sizeof(sym));                                                         \
    } while (0)
#define RT_P2P_CU_SYM2(field, n1, n2)                                                                                  \
    do {                                                                                                               \
        sym = dlsym(dl, n1);                                                                                           \
        if (!sym) sym = dlsym(dl, n2);                                                                                 \
        if (sym) memcpy(&g_nccl_p2p.field, &sym, sizeof(sym));                                                         \
    } while (0)
        RT_P2P_CU_SYM(cuStreamQuery, "cuStreamQuery");
        RT_P2P_CU_SYM(cuEventQuery, "cuEventQuery");
        RT_P2P_CU_SYM(cuStreamWaitEvent, "cuStreamWaitEvent");
        RT_P2P_CU_SYM(cuDeviceCanAccessPeer, "cuDeviceCanAccessPeer");
        RT_P2P_CU_SYM(cuDeviceGetP2PAttribute, "cuDeviceGetP2PAttribute");
        RT_P2P_CU_SYM(cuIpcGetMemHandle, "cuIpcGetMemHandle");
        RT_P2P_CU_SYM2(cuIpcOpenMemHandle, "cuIpcOpenMemHandle_v2", "cuIpcOpenMemHandle");
        RT_P2P_CU_SYM(cuIpcCloseMemHandle, "cuIpcCloseMemHandle");
        RT_P2P_CU_SYM2(cuMemHostRegister, "cuMemHostRegister_v2", "cuMemHostRegister");
        RT_P2P_CU_SYM2(cuMemHostGetDevicePointer, "cuMemHostGetDevicePointer_v2", "cuMemHostGetDevicePointer");
        RT_P2P_CU_SYM(cuMemHostUnregister, "cuMemHostUnregister");
        RT_P2P_CU_SYM(cuMemHostAlloc, "cuMemHostAlloc");
        RT_P2P_CU_SYM(cuMemFreeHost, "cuMemFreeHost");
        RT_P2P_CU_SYM(cuCtxGetStreamPriorityRange, "cuCtxGetStreamPriorityRange");
        RT_P2P_CU_SYM(cuStreamCreateWithPriority, "cuStreamCreateWithPriority");
#undef RT_P2P_CU_SYM
#undef RT_P2P_CU_SYM2
    }
}

static inline void *rt_p2p_slot_ptr(const RtSlot *s) {
    return s->is_cuda ? (void *)(uintptr_t)s->dev_ptr : s->host_ptr;
}

static inline void *rt_p2p_ptr_off(void *base, size_t off) {
    return (void *)((uint8_t *)base + off);
}

/* Aborts (not destroys) a group's NCCL communicator: safe with operations in flight.
 * The group stays allocated (aborted) until DIST_DESTROY or session cleanup. */
static ncclResult_t (*rt_nccl_p2p_abort_fn(bool resolve))(ncclComm_t) {
    if (resolve && !g_nccl_p2p.ncclCommAbort) rt_nccl_p2p_resolve(NULL);
    return g_nccl_p2p.ncclCommAbort;
}

static void rt_nccl_abort_comm(RtDistGroup *pg) {
    if (!pg) return;
    rt_nccl_p2p_resolve(NULL);
    rt_dist_abort_group(pg);
    if (pg->is_nccl && pg->nccl_comm) {
        if (g_nccl_p2p.ncclCommAbort) (void)g_nccl_p2p.ncclCommAbort(pg->nccl_comm);
        else if (g_nccl.ncclCommDestroy) (void)g_nccl.ncclCommDestroy(pg->nccl_comm);
        pg->nccl_comm = NULL;
    }
}

/* Aborts pg after an NCCL call failed part-way (a failing ncclGroupEnd may already have
 * launched some kernels), then drains the session stream, bounded, so callers never return
 * buffers those kernels still touch to the device pool. A stream that does not drain poisons. */
static void rt_nccl_abort_drain(RtState *st, RtDistGroup *pg) {
    rt_nccl_abort_comm(pg);
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_capturing || st->poisoned) return;
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.cuStreamQuery) {
        (void)rt_cuda_sync(st); /* Aborted NCCL kernels exit; a failed sync poisons. */
        return;
    }
    int64_t started = dist_now_ms();
    for (;;) {
        CUresult q = g_nccl_p2p.cuStreamQuery(st->cu.stream);
        if (q == CUDA_SUCCESS) return;
        if (q != RT_CUDA_ERROR_NOT_READY || dist_now_ms() - started >= 10000) {
            st->poisoned = true;
            return;
        }
        struct timespec sl = { 0, 100000L };
        nanosleep(&sl, NULL);
    }
}

/* Parses ALIEN_ML_NCCL_TIMEOUT_MS (0 = unbounded); malformed or out-of-range values keep dflt. */
static int64_t rt_nccl_timeout_override(int64_t dflt) {
    const char *ov = getenv("ALIEN_ML_NCCL_TIMEOUT_MS");
    return p2p_as_parse_timeout_ms((const uint8_t *)(ov ? ov : ""), ov ? (int64_t)strlen(ov) : 0, dflt);
}

/* Waits for the session stream with the group's timeout instead of an unbounded
 * cuStreamSynchronize.  A peer that never posts its matching operation (schedule
 * mismatch, crashed rank) aborts the communicator and yields ERR_DIST_TIMEOUT. */
static bool rt_nccl_wait(RtState *st, RtDistGroup *pg, const char *what,
                         char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda) return true;
    if (st->cu.is_capturing) {
        /* Waiting on a capturing stream is illegal; refuse without poisoning (S7 rt_cuda_sync). */
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "%s: NCCL wait is not allowed during CUDA Graph capture", what);
    }
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.cuStreamQuery) {
        if (rt_cuda_sync(st) != CUDA_SUCCESS) {
            rt_dist_abort_group(pg);
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "cuStreamSynchronize failed after %s", what);
        }
        return true;
    }
    int64_t timeout = rt_nccl_timeout_override((pg && pg->timeout_ms > 0) ? (int64_t)pg->timeout_ms : 5000);
    /* Elapsed-time comparison: now + timeout would overflow int64 for a huge override. */
    int64_t started = dist_now_ms();
    int64_t err_since = -1;
    for (uint64_t it = 0;; ++it) {
        CUresult r = g_nccl_p2p.cuStreamQuery(st->cu.stream);
        if (r == CUDA_SUCCESS) {
            st->cuda_syncs++;
            return true;
        }
        if (r != RT_CUDA_ERROR_NOT_READY) {
            st->poisoned = true;
            rt_dist_abort_group(pg);
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "CUDA stream fault (%d) during %s", (int)r, what);
        }
        if ((it & 63) != 63) {
            if (it > 4096) {
                struct timespec sl = { 0, 20000L };
                nanosleep(&sl, NULL);
            }
            continue;
        }
        ncclResult_t ae = ncclSuccess;
        bool async_err = pg && pg->nccl_comm && g_nccl_p2p.ncclCommGetAsyncError &&
                         g_nccl_p2p.ncclCommGetAsyncError(pg->nccl_comm, &ae) == ncclSuccess &&
                         ae != ncclSuccess;
        int64_t now = dist_now_ms();
        int64_t dec = p2p_as_wait_decision(now - started, timeout, err_since, now, async_err ? 1 : 0);
        if (dec == 1) err_since = now;
        if (dec <= 1) continue;
        bool is_ae = (dec == 3);
        rt_nccl_abort_drain(st, pg);
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : (is_ae ? "ERR_DIST_NCCL" : "ERR_DIST_TIMEOUT"));
        snprintf(errbuf, errsz, "%s %s after %" PRId64 " ms; communicator aborted", what,
                 is_ae ? "hit an NCCL async error" : "timed out (peer never matched)", now - started);
        return false;
    }
}

/* Resolves an active NCCL group with P2P entry points, rejecting TCP groups and capture. */
static RtDistGroup *rt_p2p_group(RtState *st, int pg_id, char *errcode, char *errbuf, size_t errsz) {
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return NULL;
    if (!pg->is_nccl) { rt_op_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "P2P/all-to-all/split require a nccl process group (pg %d is tcp)", pg_id); return NULL; }
    if (!pg->nccl_comm) { rt_op_errf(errcode, errbuf, errsz, "ERR_DIST_GROUP_ABORTED", "process group %d has no live NCCL communicator", pg_id); return NULL; }
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.p2p_ok) { rt_op_errf(errcode, errbuf, errsz, "ERR_DIST_NCCL", "NCCL library lacks ncclSend/ncclRecv/ncclGroupStart/ncclGroupEnd"); return NULL; }
    if (st && st->is_cuda && st->cu.is_capturing) { rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "NCCL P2P is not allowed during CUDA graph capture"); return NULL; }
    return pg;
}

/* Allocates a scratch slot and fills it from host memory (device or host session). */
static int rt_p2p_scratch(RtState *st, RtDtype dt, int64_t numel, const void *init, size_t init_off,
                          size_t init_bytes, char *errcode, char *errbuf, size_t errsz) {
    uint64_t h = 0;
    int slot = rt_alloc_slot(st, dt, numel, &h, errbuf, errsz);
    if (slot < 0) {
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return -1;
    }
    RtSlot *s = &st->slots[slot];
    if (init && init_bytes > 0) {
        if (s->is_cuda) {
            /* A pageable legacy-stream HtoD can return before its DMA lands, and a non-blocking
             * session stream (STREAM_SET) does not wait for it: order the upload on that stream. */
            CUresult cr = st->cu.cuMemcpyHtoDAsync_v2
                ? st->cu.cuMemcpyHtoDAsync_v2(s->dev_ptr + init_off, init, init_bytes, st->cu.stream)
                : st->cu.cuMemcpyHtoD_v2(s->dev_ptr + init_off, init, init_bytes);
            if (cr != CUDA_SUCCESS) {
                rt_free_slot_idx(st, slot);
                rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "cuMemcpyHtoD_v2 failed for NCCL scratch"); return -1;
            }
        } else {
            memcpy((uint8_t *)s->host_ptr + init_off, init, init_bytes);
        }
    }
    return slot;
}

/* Copies a (synchronized) scratch slot back to host memory. */
static bool rt_p2p_scratch_read(RtState *st, int slot, void *dst, size_t nbytes,
                                char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s = &st->slots[slot];
    if (nbytes == 0) return true;
    if (s->is_cuda) {
        if (st->cu.cuMemcpyDtoH_v2(dst, s->dev_ptr, nbytes) != CUDA_SUCCESS) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "cuMemcpyDtoH_v2 failed for NCCL scratch");
    } else {
        memcpy(dst, s->host_ptr, nbytes);
    }
    return true;
}

/* In-place ncclAllGather of `per_rank` elements per rank over pg into host `out`
 * (W * per_rank * es bytes), with this rank's contribution taken from `mine`. */
static bool rt_nccl_host_allgather(RtState *st, RtDistGroup *pg, RtDtype dt, ncclDataType_t ndt,
                                   int64_t per_rank, const void *mine, void *out,
                                   char *errcode, char *errbuf, size_t errsz) {
    int W = pg->world_size;
    size_t es = rt_dtype_size(dt);
    size_t chunk = (size_t)per_rank * es;
    int slot = rt_p2p_scratch(st, dt, per_rank * (int64_t)W, mine, chunk * (size_t)pg->rank, chunk,
                              errcode, errbuf, errsz);
    if (slot < 0) {
        /* Peers are entering this collective: abort so this rank's comm cannot drift out of step. */
        rt_nccl_abort_comm(pg);
        return false;
    }
    void *base = rt_p2p_slot_ptr(&st->slots[slot]);
    CUstream stream = (st && st->is_cuda) ? st->cu.stream : NULL;
    if (g_nccl.ncclAllGather(rt_p2p_ptr_off(base, chunk * (size_t)pg->rank), base, (size_t)per_rank,
                             ndt, pg->nccl_comm, stream) != ncclSuccess) {
        rt_nccl_abort_drain(st, pg);
        rt_free_slot_idx(st, slot);
        return rt_dist_errf(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL", "ncclAllGather (metadata exchange) failed");
    }
    if (!rt_nccl_wait(st, pg, "ncclAllGather metadata exchange", errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, slot);
        return false;
    }
    bool ok = rt_p2p_scratch_read(st, slot, out, chunk * (size_t)W, errcode, errbuf, errsz);
    rt_free_slot_idx(st, slot);
    return ok;
}

/* -------------------------------------------------------------------------
 * Uneven-count NCCL collectives (called from rt_dist.h NCCL branches)
 * ------------------------------------------------------------------------- */

/* Rank-order NCCL all-gather that tolerates different per-rank counts. The caller has
 * already exchanged every rank's count (rt_dist_allgather's NCCL schedule preflight, which
 * also checks seq/op/dtype agreement); uses ncclAllGather when uniform, else grouped
 * ncclBroadcast. */
static bool rt_nccl_allgather_counts(RtState *st, RtDistGroup *pg, RtSlot *in, ncclDataType_t ndt,
                                     const int64_t *counts, uint64_t *out_h,
                                     char *errcode, char *errbuf, size_t errsz) {
    int W = pg->world_size;
    int r = pg->rank;
    size_t es = rt_dtype_size(in->dtype);
    int64_t mine = in->numel;
    rt_nccl_p2p_resolve(st);
    RtP2pAgOut ago = {0};
    int64_t agrc =
        p2p_as_ag_validate_counts((const uint8_t *)counts, (int64_t)((size_t)W * sizeof(int64_t)),
                                  (int64_t)W | ((int64_t)r << 16), mine, (uint8_t *)&ago, (int64_t)sizeof(ago));
    if (agrc == -1) {
        rt_nccl_abort_comm(pg);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_SCHEDULE_MISMATCH",
                            "allgather peer count invalid (rank %" PRId64 ")", ago.bad_rank);
    }
    if (agrc == -2) {
        rt_nccl_abort_comm(pg);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_SCHEDULE_MISMATCH", "allgather count exchange corrupted");
    }
    int64_t total = ago.total;
    bool uniform = ago.uniform != 0;
    if (!uniform && (!g_nccl_p2p.p2p_ok || !g_nccl.ncclBroadcast)) {
        rt_nccl_abort_comm(pg);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_NCCL", "uneven NCCL allgather needs ncclGroupStart/ncclGroupEnd");
    }
    int out_slot = rt_alloc_slot(st, in->dtype, total, out_h, errbuf, errsz);
    if (out_slot < 0) {
        /* Peers already passed the count exchange and are entering the data phase. */
        rt_nccl_abort_comm(pg);
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return false;
    }
    RtSlot *out = &st->slots[out_slot];
    const void *sb = rt_p2p_slot_ptr(in);
    void *rb = rt_p2p_slot_ptr(out);
    CUstream stream = (st && st->is_cuda) ? st->cu.stream : NULL;
    bool ok = true;
    if (uniform) {
        ok = g_nccl.ncclAllGather(sb, rb, (size_t)mine, ndt, pg->nccl_comm, stream) == ncclSuccess;
    } else {
        ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess;
        if (ok) {
            size_t off = 0;
            for (int j = 0; j < W; ++j) {
                void *dst = rt_p2p_ptr_off(rb, off);
                if (counts[j] > 0) {
                    const void *src = (j == r) ? sb : dst;
                    if (g_nccl.ncclBroadcast(src, dst, (size_t)counts[j], ndt, j, pg->nccl_comm, stream) != ncclSuccess) {
                        ok = false;
                    }
                }
                off += (size_t)counts[j] * es;
            }
            if (g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
        }
    }
    if (!ok) {
        rt_nccl_abort_drain(st, pg);
        rt_free_slot_idx(st, out_slot);
        return rt_dist_errf(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL", uniform ? "ncclAllGather failed" : "grouped ncclBroadcast allgather failed");
    }
    if (!rt_nccl_wait(st, pg, uniform ? "ncclAllGather" : "uneven allgather", errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, out_slot);
        return false;
    }
    return true;
}

/* NCCL reduce-scatter onto floor shards [r*N/W, (r+1)*N/W) when N % W != 0:
 * one grouped ncclReduce per destination rank (same bytes as a ring RS). */
static bool rt_nccl_reducescatter_uneven(RtState *st, RtDistGroup *pg, RtSlot *in, RtSlot *out,
                                         ncclDataType_t ndt, ncclRedOp_t nop,
                                         char *errcode, char *errbuf, size_t errsz) {
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.p2p_ok || !g_nccl_p2p.ncclReduce) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "NCCL reducescatter with numel %% world_size != 0 needs ncclReduce + groups");
    int W = pg->world_size;
    int r = pg->rank;
    size_t es = rt_dtype_size(in->dtype);
    void *sb = rt_p2p_slot_ptr(in);
    void *rb = rt_p2p_slot_ptr(out);
    CUstream stream = (st && st->is_cuda) ? st->cu.stream : NULL;
    bool ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess;
    if (ok) {
        for (int j = 0; j < W; ++j) {
            int64_t sn[2] = {0, 0};
            (void)p2p_as_rs_chunk_bounds(in->numel, j, W, (uint8_t *)sn, 16);
            if (sn[1] <= 0) continue;
            void *src = rt_p2p_ptr_off(sb, (size_t)sn[0] * es);
            void *dst = (j == r) ? rb : src;
            if (g_nccl_p2p.ncclReduce(src, dst, (size_t)sn[1], ndt, nop, j, pg->nccl_comm, stream) != ncclSuccess)
                ok = false;
        }
        if (g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
    }
    if (!ok) {
        rt_nccl_abort_drain(st, pg); /* The caller frees out next. */
        return rt_dist_errf(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL", "grouped ncclReduce reducescatter failed");
    }
    return rt_nccl_wait(st, pg, "uneven reducescatter", errcode, errbuf, errsz);
}

/* -------------------------------------------------------------------------
 * P2P SEND / RECV / SENDRECV and grouped ALL-TO-ALL
 * ------------------------------------------------------------------------- */

/* Grouped send to send_peer and/or receive from recv_peer (-1 disables a side). */
static bool rt_nccl_sendrecv(RtState *st, int pg_id, int send_peer, uint64_t in_h,
                             int recv_peer, RtDtype rdt, int64_t rnumel, uint64_t *out_h,
                             char *errcode, char *errbuf, size_t errsz) {
    *out_h = 0;
    RtDistGroup *pg = rt_p2p_group(st, pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!rt_nccl_comm_order_sync_op(st, pg, errcode, errbuf, errsz)) return false;
    int W = pg->world_size;
    RtSlot *in = send_peer >= 0 ? rt_lookup_handle(st, in_h) : NULL;
    int64_t sv = p2p_as_sendrecv_validate((int64_t)W | ((int64_t)pg->rank << 16), send_peer, recv_peer,
                                          (in ? (int64_t)in->dtype : (int64_t)DT_BOOL) | ((int64_t)rdt << 16), rnumel);
    if (sv == -1)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                            "invalid P2P peers send=%d recv=%d (rank %d of %d)", send_peer, recv_peer, pg->rank, W);
    if (send_peer >= 0 && !in) return rt_dist_errf(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale send handle");
    if (sv < 0)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                            "unsupported NCCL P2P dtype or negative recv numel");
    ncclDataType_t sdt = (ncclDataType_t)(sv & 65535), ndt = (ncclDataType_t)(sv >> 16);
    int out_slot = -1;
    RtSlot *out = NULL;
    if (recv_peer >= 0) {
        out_slot = rt_alloc_slot(st, rdt, rnumel, out_h, errbuf, errsz);
        if (out_slot < 0) {
            *out_h = 0;
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
            return false;
        }
        out = &st->slots[out_slot];
    }
    CUstream stream = (st && st->is_cuda) ? st->cu.stream : NULL;
    bool ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess;
    if (ok) {
        if (in && g_nccl_p2p.ncclSend(rt_p2p_slot_ptr(in), (size_t)in->numel, sdt, send_peer,
                                      pg->nccl_comm, stream) != ncclSuccess) {
            ok = false;
        }
        if (out && g_nccl_p2p.ncclRecv(rt_p2p_slot_ptr(out), (size_t)rnumel, ndt, recv_peer,
                                       pg->nccl_comm, stream) != ncclSuccess) {
            ok = false;
        }
        if (g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
    }
    if (!ok) {
        rt_nccl_abort_drain(st, pg);
        if (out_slot >= 0) rt_free_slot_idx(st, out_slot);
        *out_h = 0;
        return rt_dist_errf(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL", "grouped ncclSend/ncclRecv failed");
    }
    if (!rt_nccl_wait(st, pg, "ncclSend/ncclRecv", errcode, errbuf, errsz)) {
        if (out_slot >= 0) rt_free_slot_idx(st, out_slot);
        *out_h = 0;
        return false;
    }
    return true;
}

/* Grouped all-to-all: chunk p of the input goes to rank p, chunk p of the output
 * comes from rank p (numel must be divisible by world_size). When dst_h != 0, writes
 * directly into caller-owned distinct buffer dst_h (for CUDA Graph consumers). */
static bool rt_nccl_alltoall(RtState *st, int pg_id, int64_t seq, uint64_t in_h, uint64_t dst_h, uint64_t *out_h,
                             char *errcode, char *errbuf, size_t errsz) {
    *out_h = 0;
    RtDistGroup *pg = rt_p2p_group(st, pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!rt_nccl_comm_order_sync_op(st, pg, errcode, errbuf, errsz)) return false;
    int W = pg->world_size, r = pg->rank;
    RtSlot *in = rt_lookup_handle(st, in_h);
    RtSlot *out = dst_h != 0 ? rt_lookup_handle(st, dst_h) : NULL;
    RtP2pSlotDesc ds[2];
    rt_p2p_fill_slot(&ds[0], in);
    rt_p2p_fill_slot(&ds[1], out);
    RtP2pCommIn cin = {1, W, r, W, 0, 0, 1, 1, st->is_cuda ? 1 : 0, (int64_t)in_h, (int64_t)dst_h};
    RtP2pCommOut cout = {0};
    int64_t prc = p2p_as_comm_plan((const uint8_t *)&cin, (int64_t)sizeof(cin), (const uint8_t *)ds,
                                   (int64_t)sizeof(ds), (uint8_t *)&cout, (int64_t)sizeof(cout));
    if (prc == -1 || prc == -5)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale all-to-all handle");
    if (prc < 0)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                            "invalid all-to-all dtype, shape, device, or overlapping buffers");
    ncclDataType_t ndt = (ncclDataType_t)cout.ndt;
    DistPreflight npf = { pg_id, 7, seq, in->numel, (int32_t)in->dtype, 0 };
    if (!dist_nccl_preflight(st, pg, &npf, true, NULL, errcode, errbuf, errsz)) {
        if (st->poisoned) strcpy(errcode, "ERR_SESSION_POISONED");
        return false;
    }
    int64_t chunk = cout.send_tot;
    size_t cbytes = (size_t)cout.stage_bytes;
    int owned_slot = -1;
    if (dst_h != 0) {
        *out_h = dst_h;
    } else {
        owned_slot = rt_alloc_slot(st, in->dtype, in->numel, out_h, errbuf, errsz);
        if (owned_slot < 0) {
            if (W > 1) rt_nccl_abort_comm(pg);
            *out_h = 0;
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
            return false;
        }
        out = &st->slots[owned_slot];
    }
    void *sb = rt_p2p_slot_ptr(in);
    void *rb = rt_p2p_slot_ptr(out);
    CUstream stream = (st && st->is_cuda) ? st->cu.stream : NULL;
    /* Local chunk: device-to-device copy on the session stream (ordered before NCCL). */
    if (cbytes > 0) {
        if (out->is_cuda) {
            CUresult cr = (CUresult)1; /* CUDA_ERROR_INVALID_VALUE */
            CUdeviceptr d = out->dev_ptr + cbytes * (size_t)r;
            CUdeviceptr s = in->dev_ptr + cbytes * (size_t)r;
            if (st->cu.cuMemcpyDtoDAsync_v2) cr = st->cu.cuMemcpyDtoDAsync_v2(d, s, cbytes, stream);
            else if (st->cu.cuMemcpyDtoD_v2) cr = st->cu.cuMemcpyDtoD_v2(d, s, cbytes);
            if (cr != CUDA_SUCCESS) {
                if (W > 1) rt_nccl_abort_comm(pg);
                if (owned_slot >= 0) rt_free_slot_idx(st, owned_slot);
                *out_h = 0;
                return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "all-to-all self-chunk copy failed: %d", (int)cr);
            }
        } else {
            memcpy(rt_p2p_ptr_off(rb, cbytes * (size_t)r), rt_p2p_ptr_off(sb, cbytes * (size_t)r), cbytes);
        }
    }
    bool ok = true;
    if (W > 1) {
        ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess;
        if (ok) {
            for (int k = 1; k < W; ++k) {
                int to = (r + k) % W;
                int from = (r - k + W) % W;
                if (g_nccl_p2p.ncclSend(rt_p2p_ptr_off(sb, cbytes * (size_t)to), (size_t)chunk, ndt, to,
                                        pg->nccl_comm, stream) != ncclSuccess) ok = false;
                if (g_nccl_p2p.ncclRecv(rt_p2p_ptr_off(rb, cbytes * (size_t)from), (size_t)chunk, ndt, from,
                                        pg->nccl_comm, stream) != ncclSuccess) ok = false;
            }
            if (g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
        }
    }
    if (!ok) {
        rt_nccl_abort_drain(st, pg);
        if (owned_slot >= 0) rt_free_slot_idx(st, owned_slot);
        *out_h = 0;
        return rt_dist_errf(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL", "grouped all-to-all ncclSend/ncclRecv failed");
    }
    if (!rt_nccl_wait(st, pg, "all-to-all", errcode, errbuf, errsz)) {
        if (owned_slot >= 0) rt_free_slot_idx(st, owned_slot);
        *out_h = 0;
        return false;
    }
    return true;
}

/* -------------------------------------------------------------------------
 * DIST_SPLIT: 2D-mesh sub-communicators over a parent NCCL group
 * ------------------------------------------------------------------------- */

/* Eagerly connects P2P channels to every peer (one grouped 1-element exchange) so that
 * NCCL's lazy, host-blocking connection setup happens while all ranks are present. */
static bool rt_nccl_preconnect(RtState *st, RtDistGroup *pg, char *errcode, char *errbuf, size_t errsz) {
    rt_nccl_p2p_resolve(st);
    int W = pg->world_size;
    if (W <= 1 || W > RT_NCCL_PRECONNECT_MAX_WORLD || !g_nccl_p2p.p2p_ok || !pg->nccl_comm) return true;
    int32_t one = pg->rank;
    int slot = rt_p2p_scratch(st, DT_I32, (int64_t)W + 1, &one, 0, sizeof(one), errcode, errbuf, errsz);
    if (slot < 0) return false;
    void *base = rt_p2p_slot_ptr(&st->slots[slot]);
    CUstream stream = (st && st->is_cuda) ? st->cu.stream : NULL;
    bool ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess;
    if (ok) {
        for (int k = 1; k < W; ++k) {
            int to = (pg->rank + k) % W;
            int from = (pg->rank - k + W) % W;
            if (g_nccl_p2p.ncclSend(base, 1, ncclInt32, to, pg->nccl_comm, stream) != ncclSuccess) ok = false;
            if (g_nccl_p2p.ncclRecv(rt_p2p_ptr_off(base, sizeof(int32_t) * (size_t)(1 + from)), 1, ncclInt32, from,
                                    pg->nccl_comm, stream) != ncclSuccess) ok = false;
        }
        if (g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
    }
    if (!ok) {
        /* Abort and drain before the scratch slot returns to the pool. */
        rt_nccl_abort_drain(st, pg);
        rt_free_slot_idx(st, slot);
        return rt_dist_errf(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL", "NCCL P2P pre-connection failed");
    }
    bool waited = rt_nccl_wait(st, pg, "NCCL P2P pre-connection", errcode, errbuf, errsz);
    rt_free_slot_idx(st, slot);
    return waited;
}

/* Collective over parent_id: ranks with equal color >= 0 form new group new_id,
 * ordered by (key, parent rank).  color -1 participates but joins no group.  Every
 * local failure that can happen before ncclCommInitRank is detected first and folded
 * into the (color, key) exchange as color -2, so all ranks fail together instead of
 * leaving peers blocked in the exchange or in ncclCommInitRank. */
static bool rt_nccl_split(RtState *st, int parent_id, int new_id, int color, int key,
                          int *out_rank, int *out_world,
                          char *errcode, char *errbuf, size_t errsz) {
    *out_rank = -1;
    *out_world = 0;
    RtDistGroup *parent = rt_p2p_group(st, parent_id, errcode, errbuf, errsz);
    if (!parent) return false;
    const int32_t bad_color = RT_NCCL_SPLIT_NOCOLOR - 1;
    char local_err[160] = {0};
    int64_t lrc = p2p_as_split_local_validate(
        parent_id, new_id, color, (new_id >= 0 && new_id < RT_MAX_DIST_GROUPS && g_dist_groups[new_id].active) ? 1 : 0);
    if (lrc == -1)
        snprintf(local_err, sizeof(local_err), "split new_pg %d out of range 0..%d or equal to parent", new_id,
                 RT_MAX_DIST_GROUPS - 1);
    else if (lrc == -2)
        snprintf(local_err, sizeof(local_err), "split color must be >= -1");
    else if (lrc == -3)
        snprintf(local_err, sizeof(local_err), "split new_pg %d already active", new_id);
    else if (color >= 0 && st && st->is_cuda && st->cu.loaded && st->cu.cuCtxSetCurrent && st->cu.ctx &&
             st->cu.cuCtxSetCurrent(st->cu.ctx) != CUDA_SUCCESS)
        snprintf(local_err, sizeof(local_err), "cuCtxSetCurrent failed before split");
    int W = parent->world_size, pr = parent->rank;
    uint8_t *uids = (uint8_t *)malloc((size_t)W * sizeof(ncclUniqueId));
    if (!uids && !local_err[0]) snprintf(local_err, sizeof(local_err), "split uid buffer alloc failed");
    int32_t kv_mine[2] = { local_err[0] ? bad_color : (int32_t)color, (int32_t)key };
    int32_t kv[2 * RT_DIST_MAX_WORLD];
    if (!rt_nccl_host_allgather(st, parent, DT_I32, ncclInt32, 2, kv_mine, kv, errcode, errbuf, errsz)) {
        free(uids);
        return false;
    }
    if (local_err[0]) {
        free(uids);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "%s", local_err);
    }
    RtP2pSplitBuf sbuf;
    memset(&sbuf, 0, sizeof(sbuf));
    int64_t sprc = p2p_as_split_plan((const uint8_t *)kv, (int64_t)((size_t)(2 * W) * sizeof(int32_t)),
                                     (int64_t)W | ((int64_t)pr << 16), color, (uint8_t *)&sbuf, (int64_t)sizeof(sbuf));
    if (sprc == -1) {
        free(uids);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_SCHEDULE_MISMATCH",
                            "parent rank %" PRId64 " rejected DIST_SPLIT (bad argument or local failure)",
                            sbuf.bad_peer);
    }
    if (sprc == -2) {
        free(uids);
        rt_nccl_abort_comm(parent);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_SCHEDULE_MISMATCH", "split exchange lost this rank's color");
    }
    int nm = (int)sbuf.nm, sub_rank = (int)sbuf.sub_rank, leader_rank = (int)sbuf.leader_rank;
    bool leader = (color >= 0 && sub_rank == 0);
    ncclUniqueId my_uid;
    memset(&my_uid, 0, sizeof(my_uid));
    if (leader && g_nccl.ncclGetUniqueId(&my_uid) != ncclSuccess) memset(&my_uid, 0, sizeof(my_uid));
    if (!rt_nccl_host_allgather(st, parent, DT_U8, ncclUint8, RT_NCCL_UID_BYTES, &my_uid, uids, errcode, errbuf,
                                errsz)) {
        free(uids);
        return false;
    }
    if (color < 0) {
        free(uids);
        return true;
    }
    ncclUniqueId uid;
    memcpy(&uid, uids + (size_t)leader_rank * sizeof(ncclUniqueId), sizeof(uid));
    free(uids);
    int32_t ready = 1;
    char nr_code[32] = {0}, nr_msg[160] = {0};
    if (p2p_as_uid_is_zero((const uint8_t *)&uid, (int64_t)sizeof(uid))) {
        ready = 0;
        strcpy(nr_code, "ERR_DIST_NCCL");
        snprintf(nr_msg, sizeof(nr_msg), "sub-group leader (parent rank %d) failed ncclGetUniqueId", leader_rank);
    } else if (rt_dist_fault_take(RT_DIST_FAULT_UID_DROP, pr)) {
        ready = 0;
        memset(&uid, 0, sizeof(uid));
        strcpy(nr_code, "ERR_DIST_FAULT_INJECTED");
        snprintf(nr_msg, sizeof(nr_msg), "fault injected (uid_drop): parent rank %d dropped its sub-group uid", pr);
    }
    int32_t readies[RT_DIST_MAX_WORLD];
    if (!rt_nccl_host_allgather(st, parent, DT_I32, ncclInt32, 1, &ready, readies, errcode, errbuf, errsz))
        return false;
    int not_ready = (int)p2p_as_find_not_ready((const uint8_t *)readies, (int64_t)((size_t)W * sizeof(int32_t)), W);
    if (not_ready >= 0) {
        if (nr_code[0]) {
            strcpy(errcode, nr_code);
            snprintf(errbuf, errsz, "%s", nr_msg);
        } else {
            strcpy(errcode, "ERR_DIST_PEER_REJECTED");
            snprintf(errbuf, errsz, "parent rank %d did not confirm its sub-group uid; DIST_SPLIT aborted cleanly", not_ready);
        }
        return false;
    }
    if (rt_dist_fault_take(RT_DIST_FAULT_GO_SKIP, pr)) return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_FAULT_INJECTED", "fault injected (go_skip): parent rank %d skipped split ncclCommInitRank", pr);
    ncclComm_t comm = NULL;
    if (g_nccl.ncclCommInitRank(&comm, nm, uid, sub_rank) != ncclSuccess || !comm) {
        /* A failed init can still hand back a partially built communicator. */
        if (comm) {
            rt_nccl_p2p_resolve(st);
            if (g_nccl_p2p.ncclCommAbort) (void)g_nccl_p2p.ncclCommAbort(comm);
            else if (g_nccl.ncclCommDestroy) (void)g_nccl.ncclCommDestroy(comm);
        }
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_NCCL", "split ncclCommInitRank(%d ranks, sub-rank %d) failed", nm, sub_rank);
    }
    RtDistGroup *pg = &g_dist_groups[new_id];
    memset(pg, 0, sizeof(*pg));
    pg->owner = g_rt_reg_owner;
    pg->pg_id = new_id;
    pg->rank = sub_rank;
    pg->world_size = nm;
    pg->timeout_ms = parent->timeout_ms;
    pg->is_nccl = true;
    pg->send_fd = -1;
    pg->recv_fd = -1;
    pg->nccl_comm = comm;
    pg->ptx_group_caps = parent->ptx_group_caps;
    if (st && st->cu.dist_bf16_cast_mod) {
        pg->fn_f32_to_bf16 = st->cu.dist_fn_f32_to_bf16;
        pg->fn_bf16_to_f32 = st->cu.dist_fn_bf16_to_f32;
    }
    memcpy(pg->auth_token, parent->auth_token, sizeof(pg->auth_token));
    if (!rt_nccl_preconnect(st, pg, errcode, errbuf, errsz)) {
        rt_nccl_abort_comm(pg);
        return false;
    }
    pg->active = true;
    *out_rank = sub_rank;
    *out_world = nm;
    return true;
}

/* -------------------------------------------------------------------------
 * Direct NVLink/PCIe P2P One-Shot Small-Message AllReduce Runtime
 * ------------------------------------------------------------------------- */

static bool rt_p2p_ar_ensure_mod(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (g_nccl_p2p.p2p_mod) return true;
    if (!st || !st->is_cuda || !st->cu.loaded || !st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction) return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "CUDA module API unavailable for P2P AllReduce");
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "P2P AllReduce: built without generated PTX overlay");
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_P2P_AR_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "failed to load P2P AllReduce PTX module: %d", (int)r);
    static const char *const knames[12] = {
        "alien_p2p_ar_f32_w2_v4",      "alien_p2p_ar_f32_w4_v4",       "alien_p2p_ar_bf16_w2_v4",
        "alien_p2p_ar_bf16_w4_v4",     "alien_p2p_ar_f32_generic",     "alien_p2p_ar_bf16_generic",
        "alien_p2p_ar_shm_f32_w2_v4",  "alien_p2p_ar_shm_bf16_w2_v4",  "alien_p2p_ar_shm_f32_w4_v4",
        "alien_p2p_ar_shm_bf16_w4_v4", "alien_p2p_ar_shm_f32_generic", "alien_p2p_ar_shm_bf16_generic"};
    CUfunction *kdst[12] = {
        &g_nccl_p2p.fn_f32_w2_v4,      &g_nccl_p2p.fn_f32_w4_v4,       &g_nccl_p2p.fn_bf16_w2_v4,
        &g_nccl_p2p.fn_bf16_w4_v4,     &g_nccl_p2p.fn_f32_generic,     &g_nccl_p2p.fn_bf16_generic,
        &g_nccl_p2p.fn_shm_f32_w2_v4,  &g_nccl_p2p.fn_shm_bf16_w2_v4,  &g_nccl_p2p.fn_shm_f32_w4_v4,
        &g_nccl_p2p.fn_shm_bf16_w4_v4, &g_nccl_p2p.fn_shm_f32_generic, &g_nccl_p2p.fn_shm_bf16_generic};
    bool ok = true;
    for (int i = 0; ok && i < 12; ++i)
        ok = (st->cu.cuModuleGetFunction(kdst[i], mod, knames[i]) == CUDA_SUCCESS);
    if (!ok) {
        if (st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mod);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "failed to resolve P2P AllReduce PTX entrypoints");
    }
    g_nccl_p2p.p2p_mod = mod;
    return true;
#endif
}

static bool rt_p2p_ar_ensure_ctrl(RtState *st, int pg_id) {
    if (pg_id < 0 || pg_id >= RT_MAX_DIST_GROUPS) return false;
    if (g_nccl_p2p.ctrl_host[pg_id] && g_nccl_p2p.ctrl_dev[pg_id] && g_nccl_p2p.dev_gen[pg_id]) return true;
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.cuMemHostAlloc || !g_nccl_p2p.cuMemHostGetDevicePointer || !g_nccl_p2p.cuMemFreeHost ||
        !st || !st->cu.cuMemAlloc_v2 || !st->cu.cuMemFree_v2 || !st->cu.cuMemsetD32Async) {
        return false;
    }
    void *hp = NULL;
    CUdeviceptr dp = 0, dg = 0;
    if (g_nccl_p2p.cuMemHostAlloc(&hp, 64u, RT_CU_MEMHOSTREGISTER_DEVICEMAP) != CUDA_SUCCESS || !hp) {
        return false;
    }
    memset(hp, 0, 64u);
    if (g_nccl_p2p.cuMemHostGetDevicePointer(&dp, hp, 0u) != CUDA_SUCCESS || !dp ||
        st->cu.cuMemAlloc_v2(&dg, 64u) != CUDA_SUCCESS || !dg) {
        if (dg) (void)st->cu.cuMemFree_v2(dg);
        (void)g_nccl_p2p.cuMemFreeHost(hp);
        return false;
    }
    (void)st->cu.cuMemsetD32Async(dg, 0u, 16u, st->cu.stream);
    g_nccl_p2p.ctrl_host[pg_id] = (uint32_t *)hp;
    g_nccl_p2p.ctrl_dev[pg_id] = dp;
    g_nccl_p2p.dev_gen[pg_id] = dg;
    return true;
}

static void rt_p2p_ar_signal_abort(int pg_id) {
    if (pg_id >= 0 && pg_id < RT_MAX_DIST_GROUPS && g_nccl_p2p.ctrl_host[pg_id]) {
        __atomic_store_n(&g_nccl_p2p.ctrl_host[pg_id][0], 0u, __ATOMIC_RELEASE);
    }
}

static void rt_p2p_ar_clear_ctrl(int pg_id) {
    if (pg_id >= 0 && pg_id < RT_MAX_DIST_GROUPS && g_nccl_p2p.ctrl_host[pg_id]) {
        __atomic_store_n(&g_nccl_p2p.ctrl_host[pg_id][1], 0u, __ATOMIC_RELEASE);
        __atomic_store_n(&g_nccl_p2p.ctrl_host[pg_id][2], 0u, __ATOMIC_RELEASE);
    }
}

static void rt_p2p_ar_on_stream_free(CUstream stream) {
    if (!stream) return;
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        if (g_dist_groups[i].p2p_last_stream == stream && !rt_dist_group_foreign(i)) {
            g_dist_groups[i].p2p_last_stream = NULL;
            g_dist_groups[i].p2p_has_last_stream = false;
        }
    }
}

static void rt_p2p_ar_on_stream_sync(CUstream stream) {
    /* rt_streams_sync_handle treats NULL (legacy stream 0) as a no-op; never clear stream-0 P2P tracking here. */
    if (!stream) return;
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        if (g_dist_groups[i].p2p_last_stream == stream && !rt_dist_group_foreign(i)) {
            g_dist_groups[i].p2p_last_stream = NULL;
            g_dist_groups[i].p2p_has_last_stream = false;
        }
    }
}

/* Ensures any prior eager P2P AllReduce on a different stream completes before a graph replay on stream. */
static bool rt_p2p_ar_order_before_graph(RtState *st, CUstream stream, char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_capturing) return true;
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        RtDistGroup *pg = &g_dist_groups[i];
        if (!pg->active || !pg->p2p_ar_ready || rt_dist_group_foreign(i)) continue;
        if (pg->p2p_has_last_stream && pg->p2p_last_stream != stream) {
            CUresult (*wait_fn)(CUstream, CUevent, unsigned int) =
                st->cu.cuStreamWaitEvent ? st->cu.cuStreamWaitEvent : g_nccl_p2p.cuStreamWaitEvent;
            if (!pg->p2p_order_ev || !st->cu.cuEventRecord || !wait_fn) return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "CUDA event wait unavailable to order prior P2P stream");
            if (st->cu.cuEventRecord(pg->p2p_order_ev, pg->p2p_last_stream) != CUDA_SUCCESS ||
                wait_fn(stream, pg->p2p_order_ev, 0u) != CUDA_SUCCESS)
                return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "failed to order prior P2P stream before CUDA Graph replay");
        }
        pg->p2p_last_stream = stream;
        pg->p2p_has_last_stream = true;
    }
    return true;
}

/* Scans all P2P control blocks for GPU watchdog timeout or stale CUDA Graph replay so
 * CGRAPH_RUN/CGRAPH_RUN_MANY/SYNC/STREAM_SYNC never return silent OK after an abort or stale replay. */
static bool rt_p2p_ar_check_poison(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    (void)st;
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        uint32_t *ch = g_nccl_p2p.ctrl_host[i];
        if (!ch || rt_dist_group_foreign(i)) continue; /* another in-process context's group */
        if (__atomic_load_n(&ch[1], __ATOMIC_ACQUIRE) != 0u) {
            if (g_dist_groups[i].active) rt_nccl_abort_comm(&g_dist_groups[i]);
            if (errcode) strcpy(errcode, "ERR_DIST_TIMEOUT");
            if (errbuf && errsz > 0) {
                snprintf(errbuf, errsz, "P2P one-shot AllReduce GPU watchdog timed out on pg %d (peer absent or stalled)", i);
            }
            return false;
        }
    }
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        uint32_t *ch = g_nccl_p2p.ctrl_host[i];
        if (!ch || rt_dist_group_foreign(i)) continue;
        if (__atomic_load_n(&ch[2], __ATOMIC_ACQUIRE) != 0u) {
            if (errcode) strcpy(errcode, "ERR_DIST_INVALID");
            if (errbuf && errsz > 0) {
                snprintf(errbuf, errsz, "stale CUDA Graph replay rejected after P2P arena teardown on pg %d", i);
            }
            return false;
        }
    }
    return true;
}

static bool rt_p2p_ar_check_ctrl_error(RtDistGroup *pg, char *errcode, char *errbuf, size_t errsz) {
    if (!pg || pg->pg_id < 0 || pg->pg_id >= RT_MAX_DIST_GROUPS) return true;
    uint32_t *ch = g_nccl_p2p.ctrl_host[pg->pg_id];
    if (!ch) return true;
    if (__atomic_load_n(&ch[1], __ATOMIC_ACQUIRE) != 0u) {
        rt_nccl_abort_comm(pg);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_TIMEOUT", "P2P one-shot AllReduce GPU watchdog timed out (peer absent or stalled)");
    }
    if (__atomic_load_n(&ch[2], __ATOMIC_ACQUIRE) != 0u) return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_INVALID", "stale CUDA Graph replay detected on pg %d", pg->pg_id);
    return true;
}

static void rt_p2p_ar_unload_mod(RtState *st) {
    bool can_cu = st && st->is_cuda && st->cu.loaded && !st->poisoned &&
                  !st->cu.is_capturing && !st->cu.capture_stuck;
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        if (g_nccl_p2p.dev_gen[i]) {
            if (can_cu && st->cu.cuMemFree_v2) {
                (void)st->cu.cuMemFree_v2(g_nccl_p2p.dev_gen[i]);
            }
            g_nccl_p2p.dev_gen[i] = 0;
        }
        if (g_nccl_p2p.ctrl_host[i]) {
            __atomic_store_n(&g_nccl_p2p.ctrl_host[i][0], 0u, __ATOMIC_RELEASE);
            if (can_cu && g_nccl_p2p.cuMemFreeHost) {
                (void)g_nccl_p2p.cuMemFreeHost(g_nccl_p2p.ctrl_host[i]);
            } else if (st && (st->cu.is_capturing || st->cu.capture_stuck)) {
                (void)rt_cublas_defer_stuck_handle((void *)g_nccl_p2p.ctrl_host[i]);
            }
            g_nccl_p2p.ctrl_host[i] = NULL;
            g_nccl_p2p.ctrl_dev[i] = 0;
        }
    }
    if (g_nccl_p2p.p2p_mod) {
        if (can_cu && st->cu.cuModuleUnload) {
            (void)st->cu.cuModuleUnload(g_nccl_p2p.p2p_mod);
        } else if (st && (st->cu.is_capturing || st->cu.capture_stuck)) {
            (void)rt_cublas_defer_stuck_handle((void *)g_nccl_p2p.p2p_mod);
        }
        g_nccl_p2p.p2p_mod = NULL;
    }
    g_nccl_p2p.fn_f32_w2_v4 = NULL;
    g_nccl_p2p.fn_f32_w4_v4 = NULL;
    g_nccl_p2p.fn_bf16_w2_v4 = NULL;
    g_nccl_p2p.fn_bf16_w4_v4 = NULL;
    g_nccl_p2p.fn_f32_generic = NULL;
    g_nccl_p2p.fn_bf16_generic = NULL;
    g_nccl_p2p.fn_shm_f32_w2_v4 = NULL;
    g_nccl_p2p.fn_shm_bf16_w2_v4 = NULL;
    g_nccl_p2p.fn_shm_f32_w4_v4 = NULL;
    g_nccl_p2p.fn_shm_bf16_w4_v4 = NULL;
    g_nccl_p2p.fn_shm_f32_generic = NULL;
    g_nccl_p2p.fn_shm_bf16_generic = NULL;
    if (g_nccl_p2p.bf16_cast_mod) {
        if (can_cu && st->cu.cuModuleUnload) {
            (void)st->cu.cuModuleUnload(g_nccl_p2p.bf16_cast_mod);
        } else if (st && (st->cu.is_capturing || st->cu.capture_stuck)) {
            (void)rt_cublas_defer_stuck_handle((void *)g_nccl_p2p.bf16_cast_mod);
        }
        g_nccl_p2p.bf16_cast_mod = NULL;
    }
    g_nccl_p2p.fn_f32_to_bf16 = NULL;
    g_nccl_p2p.fn_bf16_to_f32 = NULL;
}

static void rt_cuda_streams_sync_comm(RtState *st);

/* Bounded stream drain that honors timeout_ms and signals the GPU-visible P2P abort flag on expiry. */
static bool rt_p2p_ar_drain_stream_bounded(RtState *st, RtDistGroup *pg, CUstream stream, int64_t timeout_ms,
                                           char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->poisoned || st->cu.is_capturing) return true;
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.cuStreamQuery) {
        if (st->cu.cuStreamSynchronize && st->cu.cuStreamSynchronize(stream) != CUDA_SUCCESS) {
            st->poisoned = true;
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "CUDA stream sync failed during P2P teardown");
        }
        return true;
    }
    int64_t started = dist_now_ms();
    for (uint64_t it = 0;; ++it) {
        CUresult q = g_nccl_p2p.cuStreamQuery(stream);
        if (q == CUDA_SUCCESS) return true;
        if (q != RT_CUDA_ERROR_NOT_READY) {
            st->poisoned = true;
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "CUDA stream fault (%d) during P2P drain", (int)q);
        }
        if (timeout_ms > 0 && dist_now_ms() - started >= timeout_ms) {
            rt_p2p_ar_signal_abort(pg ? pg->pg_id : -1);
            int64_t ab_start = dist_now_ms();
            for (;;) {
                CUresult aq = g_nccl_p2p.cuStreamQuery(stream);
                if (aq == CUDA_SUCCESS) break;
                if (aq != RT_CUDA_ERROR_NOT_READY || dist_now_ms() - ab_start >= 5000) {
                    st->poisoned = true;
                    break;
                }
                struct timespec sl = { 0, 100000L };
                nanosleep(&sl, NULL);
            }
            if (pg) rt_nccl_abort_comm(pg);
            return rt_dist_errf(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT", "P2P AllReduce drain timed out after %" PRId64 " ms", dist_now_ms() - started);
        }
        if (it > 1024) {
            struct timespec sl = { 0, 50000L };
            nanosleep(&sl, NULL);
        }
    }
}

/* Releases IPC handles / zero-copy SHM mapping and local symmetric arena of pg after draining work. */
static void rt_p2p_ar_teardown(RtState *st, RtDistGroup *pg) {
    if (!pg) return;
    /* Invalidate arena generation first so any stale CUDA Graph replay fails closed immediately. */
    rt_p2p_ar_signal_abort(pg->pg_id);
    bool had_any = pg->p2p_ar_ready || pg->p2p_self_ptr != 0 || pg->p2p_shm_host != NULL;
    for (int i = 0; !had_any && i < RT_P2P_AR_MAX_WORLD; ++i) {
        if (pg->p2p_peer_ptrs[i] != 0) had_any = true;
    }
    if (!had_any) return;
    bool can_cu = st && st->is_cuda && st->cu.loaded && !st->poisoned &&
                  !st->cu.is_capturing && !st->cu.capture_stuck;
    if (can_cu) {
        char ec[64] = {0}, eb[256] = {0};
        int64_t tmo = rt_nccl_timeout_override((pg->timeout_ms > 0) ? (int64_t)pg->timeout_ms : 5000);
        if (tmo <= 0 || tmo > 5000) tmo = 5000;
        if (pg->p2p_has_last_stream && pg->p2p_last_stream != st->cu.stream) {
            (void)rt_p2p_ar_drain_stream_bounded(st, pg, pg->p2p_last_stream, tmo, ec, eb, sizeof(eb));
        }
        (void)rt_p2p_ar_drain_stream_bounded(st, pg, st->cu.stream, tmo, ec, eb, sizeof(eb));
        if (!st->poisoned && g_nccl_p2p.dev_gen[pg->pg_id] && st->cu.cuMemsetD32Async) {
            (void)st->cu.cuMemsetD32Async(g_nccl_p2p.dev_gen[pg->pg_id], 0u, 1u, st->cu.stream);
            (void)rt_cuda_sync(st);
        }
    }
    can_cu = st && st->is_cuda && st->cu.loaded && !st->poisoned &&
             !st->cu.is_capturing && !st->cu.capture_stuck;
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    if (pg->p2p_order_ev) {
        if (can_cu && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(pg->p2p_order_ev);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)pg->p2p_order_ev);
    }
    pg->p2p_order_ev = NULL;
    pg->p2p_last_stream = NULL;
    pg->p2p_has_last_stream = false;
    if (pg->p2p_is_shm) {
        if (pg->p2p_shm_host) {
            if (can_cu && g_nccl_p2p.cuMemHostUnregister) {
                (void)g_nccl_p2p.cuMemHostUnregister(pg->p2p_shm_host);
            }
            /* The mapping stays CUDA-registered when the unregister was skipped: keep it mapped so a
             * device-mapped access can never fault on a released page. */
            if (can_cu && pg->p2p_shm_bytes > 0) (void)munmap(pg->p2p_shm_host, pg->p2p_shm_bytes);
            pg->p2p_shm_host = NULL;
            pg->p2p_shm_bytes = 0;
        }
    } else if (can_cu) {
        for (int i = 0; i < RT_P2P_AR_MAX_WORLD; ++i) {
            if (i != pg->rank && pg->p2p_peer_ptrs[i] != 0 && g_nccl_p2p.cuIpcCloseMemHandle) {
                (void)g_nccl_p2p.cuIpcCloseMemHandle(pg->p2p_peer_ptrs[i]);
            }
        }
        if (pg->p2p_self_ptr != 0 && st->cu.cuMemFree_v2) {
            (void)st->cu.cuMemFree_v2(pg->p2p_self_ptr);
        }
    }
    pg->p2p_ar_ready = false;
    pg->p2p_is_shm = false;
    pg->p2p_gen = 0;
    pg->p2p_max_bytes = 0;
    pg->p2p_slot_stride = 0;
    pg->p2p_cta_stride = 0;
    pg->p2p_self_ptr = 0;
    memset(pg->p2p_peer_ptrs, 0, sizeof(pg->p2p_peer_ptrs));
}

/* Unified bounded drain + peer barrier + generation invalidation + arena teardown for
 * DIST_P2P_AR_FREE, DIST_DESTROY, and rt_dist_cleanup_all. */
static bool rt_p2p_ar_free_group(RtState *st, RtDistGroup *pg, bool do_barrier, int64_t barrier_cap_ms,
                                 char *errcode, char *errbuf, size_t errsz) {
    if (!pg) return true;
    bool ok = true;
    if (pg->p2p_ar_ready && st && st->is_cuda && st->cu.loaded && !st->poisoned &&
        !st->cu.is_capturing && !st->cu.capture_stuck) {
        int64_t tmo = rt_nccl_timeout_override((pg->timeout_ms > 0) ? (int64_t)pg->timeout_ms : 5000);
        if (barrier_cap_ms > 0 && (tmo <= 0 || tmo > barrier_cap_ms)) tmo = barrier_cap_ms;
        if (pg->p2p_has_last_stream && pg->p2p_last_stream != st->cu.stream) {
            if (!rt_p2p_ar_drain_stream_bounded(st, pg, pg->p2p_last_stream, tmo, errcode, errbuf, errsz)) {
                ok = false;
            }
        }
        if (ok && !rt_p2p_ar_drain_stream_bounded(st, pg, st->cu.stream, tmo, errcode, errbuf, errsz)) {
            ok = false;
        }
        if (ok && !rt_p2p_ar_check_ctrl_error(pg, errcode, errbuf, errsz)) {
            ok = false;
        }
        if (ok && !st->poisoned) rt_cuda_streams_sync_comm(st);
        if (ok && do_barrier && pg->is_nccl && pg->nccl_comm && !pg->aborted &&
            !st->poisoned && pg->world_size >= 2) {
            int saved_tmo = pg->timeout_ms;
            if (barrier_cap_ms > 0 && (pg->timeout_ms <= 0 || pg->timeout_ms > (int)barrier_cap_ms)) {
                pg->timeout_ms = (int)barrier_cap_ms;
            }
            int32_t done_v = 1;
            int32_t all_done[RT_DIST_MAX_WORLD];
            if (!rt_nccl_host_allgather(st, pg, DT_I32, ncclInt32, 1, &done_v, all_done,
                                        errcode, errbuf, errsz)) {
                ok = false;
            }
            pg->timeout_ms = saved_tmo;
        }
    }
    rt_p2p_ar_teardown(st, pg);
    return ok;
}

/* Collective initialization of Zero-Copy Host-SHM (DDIO) arena for W >= 3 PCIe PHB topologies.
 * Returns false only on fatal collective transport failure; sets *out_enabled=true on success. */
static bool rt_p2p_ar_try_init_shm(RtState *st, RtDistGroup *pg, size_t req_max_bytes,
                                   size_t cta_stride, size_t sender_stride, size_t total_bytes,
                                   bool *out_enabled, char *errcode, char *errbuf, size_t errsz) {
    *out_enabled = false;
    if (!g_nccl_p2p.cuMemHostRegister || !g_nccl_p2p.cuMemHostGetDevicePointer ||
        !g_nccl_p2p.cuMemHostUnregister) {
        return true;
    }
    int W = pg->world_size;
    int r = pg->rank;
    size_t shm_bytes = (total_bytes + 4095u) & ~(size_t)4095u;
    typedef struct {
        int32_t ok;
        char path[64];
    } ShmNameRec;
    ShmNameRec mine;
    memset(&mine, 0, sizeof(mine));
    if (r == 0) {
        uint64_t rnd = 0;
        if (getentropy(&rnd, sizeof(rnd)) != 0) rnd = (uint64_t)dist_now_ms() ^ ((uint64_t)getpid() << 16);
        snprintf(mine.path, sizeof(mine.path), "/dev/shm/aln_p2p_%d_%d_%016" PRIx64,
                 (int)getpid(), pg->pg_id, rnd);
        int fd = open(mine.path, O_CREAT | O_EXCL | O_RDWR | O_NOFOLLOW | O_CLOEXEC, 0600);
        if (fd >= 0) {
            if (ftruncate(fd, (off_t)shm_bytes) == 0) {
                mine.ok = 1;
            } else {
                (void)unlink(mine.path);
            }
            close(fd);
        }
    }
    ShmNameRec all_names[RT_P2P_AR_MAX_WORLD];
    memset(all_names, 0, sizeof(all_names));
    if (!rt_nccl_host_allgather(st, pg, DT_U8, ncclUint8, (int64_t)sizeof(ShmNameRec),
                                &mine, all_names, errcode, errbuf, errsz)) {
        if (r == 0 && mine.ok) (void)unlink(mine.path);
        return false;
    }
    if (!all_names[0].ok ||
        !p2p_as_shm_path_ok((const uint8_t *)all_names[0].path, (int64_t)sizeof(all_names[0].path))) {
        if (r == 0 && mine.ok) (void)unlink(mine.path);
        return true;
    }

    void *host_p = NULL;
    CUdeviceptr dev_p = 0;
    bool host_reg = false;
    int32_t map_ok = 0;
    int fd = open(all_names[0].path, O_RDWR | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK);
    if (fd >= 0) {
        struct stat sb;
        void *mp = MAP_FAILED;
        if (fstat(fd, &sb) == 0 && S_ISREG(sb.st_mode) && sb.st_uid == geteuid() &&
            (sb.st_mode & 0077) == 0 && sb.st_size >= 0 && (size_t)sb.st_size >= shm_bytes) {
            mp = mmap(NULL, shm_bytes, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
        }
        close(fd);
        if (mp != MAP_FAILED && mp != NULL) {
            host_p = mp;
            if (g_nccl_p2p.cuMemHostRegister(host_p, shm_bytes, RT_CU_MEMHOSTREGISTER_DEVICEMAP) == CUDA_SUCCESS) {
                host_reg = true;
                if (g_nccl_p2p.cuMemHostGetDevicePointer(&dev_p, host_p, 0u) == CUDA_SUCCESS && dev_p != 0) {
                    map_ok = 1;
                }
            }
        }
    }
    int32_t all_map[RT_DIST_MAX_WORLD];
    memset(all_map, 0, sizeof(all_map));
    if (!rt_nccl_host_allgather(st, pg, DT_I32, ncclInt32, 1, &map_ok, all_map, errcode, errbuf, errsz)) {
        if (r == 0) (void)unlink(all_names[0].path);
        if (host_reg && !st->poisoned) (void)g_nccl_p2p.cuMemHostUnregister(host_p);
        if (host_p) (void)munmap(host_p, shm_bytes);
        return false;
    }
    /* Every rank has now mmap'd the file (or failed): unlink immediately so zero stale files remain. */
    if (r == 0) (void)unlink(all_names[0].path);

    bool ready = p2p_as_ar_all_ok((const uint8_t *)all_map, (int64_t)((size_t)W * sizeof(int32_t)), W,
                                  (int64_t)sizeof(int32_t)) != 0;
    if (!ready) {
        if (host_reg && !st->poisoned) (void)g_nccl_p2p.cuMemHostUnregister(host_p);
        if (host_p) (void)munmap(host_p, shm_bytes);
        return true;
    }

    pg->p2p_ar_ready = true;
    pg->p2p_is_shm = true;
    pg->p2p_max_bytes = req_max_bytes;
    pg->p2p_slot_stride = sender_stride;
    pg->p2p_cta_stride = cta_stride;
    pg->p2p_self_ptr = dev_p;
    pg->p2p_peer_ptrs[0] = dev_p;
    pg->p2p_shm_host = host_p;
    pg->p2p_shm_bytes = shm_bytes;
    *out_enabled = true;
    return true;
}

static void rt_p2p_ar_activate_ctrl(RtState *st, RtDistGroup *pg) {
    uint32_t gen = ++g_nccl_p2p.next_gen;
    if (gen == 0u) gen = ++g_nccl_p2p.next_gen;
    pg->p2p_gen = gen;
    pg->p2p_last_stream = NULL;
    pg->p2p_has_last_stream = false;
    if (!pg->p2p_order_ev && st && st->is_cuda && st->cu.loaded && !st->poisoned && st->cu.cuEventCreate) {
        (void)st->cu.cuEventCreate(&pg->p2p_order_ev, 2u /* CU_EVENT_DISABLE_TIMING */);
    }
    uint32_t *ch = g_nccl_p2p.ctrl_host[pg->pg_id];
    if (ch) {
        __atomic_store_n(&ch[1], 0u, __ATOMIC_RELAXED);
        __atomic_store_n(&ch[2], 0u, __ATOMIC_RELAXED);
        __atomic_store_n(&ch[0], gen, __ATOMIC_RELEASE);
    }
    if (st && st->is_cuda && st->cu.loaded && !st->poisoned &&
        g_nccl_p2p.dev_gen[pg->pg_id] && st->cu.cuMemsetD32Async) {
        (void)st->cu.cuMemsetD32Async(g_nccl_p2p.dev_gen[pg->pg_id], gen, 1u, st->cu.stream);
        (void)rt_cuda_sync(st);
    }
}

/* Collective initialization of the symmetric CUDA IPC P2P AllReduce arena over pg.
 * Agrees readiness, max_bytes, and transport across all ranks; fails closed on mismatches.
 * Gracefully falls back to NCCL (p2p=0) on single-GPU, non-CUDA, mock, or non-P2P topologies. */
static bool rt_p2p_ar_init(RtState *st, int pg_id, size_t req_max_bytes,
                           char *payload, size_t payload_sz,
                           char *errcode, char *errbuf, size_t errsz) {
    if (dist_reject_capture(st, errcode, errbuf, errsz)) return false;
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    int W = pg->world_size;
    int r = pg->rank;
    if (!pg->is_nccl || !pg->nccl_comm || !st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock ||
        W < 2 || W > RT_P2P_AR_MAX_WORLD) {
        snprintf(payload, payload_sz, "p2p=0 world=%d max_bytes=0 fallback=%s",
                 W, pg->is_nccl ? "nccl" : "tcp");
        return true;
    }
    rt_nccl_p2p_resolve(st);
    RtP2pArGeom gm = {0};
    (void)p2p_as_ar_clamp_geom((int64_t)req_max_bytes, W, (uint8_t *)&gm, (int64_t)sizeof(gm));
    req_max_bytes = (size_t)gm.req_max_bytes;

    int64_t api_ok = (g_nccl_p2p.cuDeviceCanAccessPeer && g_nccl_p2p.cuIpcGetMemHandle &&
                      g_nccl_p2p.cuIpcOpenMemHandle && g_nccl_p2p.cuIpcCloseMemHandle &&
                      st->cu.cuDeviceGet && st->cu.cuMemAlloc_v2 && st->cu.cuMemFree_v2 &&
                      st->cu.cuMemsetD32Async && rt_p2p_ar_ensure_ctrl(st, pg_id)) ? 1 : 0;

    int64_t agree_mine[4] = { api_ok, (int64_t)req_max_bytes, (int64_t)st->device_id, pg->p2p_ar_ready ? 1 : 0 };
    int64_t agree_all[4 * RT_DIST_MAX_WORLD];
    memset(agree_all, 0, sizeof(agree_all));
    if (!rt_nccl_host_allgather(st, pg, DT_I64, ncclInt64, 4, agree_mine, agree_all, errcode, errbuf, errsz))
        return false;
    RtP2pArAgreeBuf abuf;
    memset(&abuf, 0, sizeof(abuf));
    int64_t agrc = p2p_as_ar_agree_check((const uint8_t *)agree_all, (int64_t)((size_t)(4 * W) * sizeof(int64_t)), W,
                                         (uint8_t *)&abuf, (int64_t)sizeof(abuf));
    if (agrc == -1)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_SCHEDULE_MISMATCH",
                            "DIST_P2P_AR_INIT readiness mismatch across ranks (rank %" PRId64 ")", abuf.err_rank);
    if (agrc == -2)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_SCHEDULE_MISMATCH",
                            "DIST_P2P_AR_INIT max_bytes mismatch across ranks (rank %" PRId64 ")", abuf.err_rank);
    if (abuf.all_already_ready) {
        if (!rt_p2p_ar_check_ctrl_error(pg, errcode, errbuf, errsz)) return false;
        snprintf(payload, payload_sz, "p2p=1 mode=%s world=%d max_bytes=%zu ctas=%u nvlink=%d",
                 pg->p2p_is_shm ? "shm" : "ipc", pg->world_size, pg->p2p_max_bytes, RT_P2P_AR_CTAS,
                 pg->p2p_all_nvlink ? 1 : 0);
        return true;
    }
    if (!abuf.all_api_ok) {
        snprintf(payload, payload_sz, "p2p=0 world=%d max_bytes=0 fallback=nccl", W);
        return true;
    }
    int32_t *all_devs = abuf.all_devs;
    size_t cta_stride = (size_t)gm.cta_stride, sender_stride = (size_t)gm.sender_stride,
           total_bytes = (size_t)gm.total_bytes;

    int32_t local_ok = 1;
    int32_t local_nvlink = 1;
    CUdevice self_cu = 0;
    bool self_cu_ok = (st->cu.cuDeviceGet(&self_cu, st->device_id) == CUDA_SUCCESS);
    if (!self_cu_ok) {
        local_ok = 0;
        local_nvlink = 0;
    }
    for (int p = 0; local_ok && p < W; ++p) {
        if (p == r) continue;
        if (all_devs[p] == st->device_id) {
            local_ok = 0;
            local_nvlink = 0;
            break;
        }
        CUdevice peer_cu = 0;
        int can = 0;
        if (st->cu.cuDeviceGet(&peer_cu, all_devs[p]) != CUDA_SUCCESS ||
            g_nccl_p2p.cuDeviceCanAccessPeer(&can, self_cu, peer_cu) != CUDA_SUCCESS || !can) {
            local_ok = 0;
            local_nvlink = 0;
            break;
        } else if (g_nccl_p2p.cuDeviceGetP2PAttribute) {
            int nat = 0;
            if (g_nccl_p2p.cuDeviceGetP2PAttribute(&nat, RT_CU_P2P_ATTR_NATIVE_ATOMIC, self_cu, peer_cu) != CUDA_SUCCESS || !nat) {
                local_nvlink = 0;
            }
        } else {
            local_nvlink = 0;
        }
    }
    if (local_ok && !rt_p2p_ar_ensure_mod(st, errcode, errbuf, errsz)) {
        local_ok = 0;
    }

    /* On PCIe PHB topologies (native_atomic == 0):
     * - For W >= 3 GPUs, all-to-all GPU->GPU PCIe P2P saturates the CPU root complex, so
     *   Zero-Copy Host-Pinned SHM (DEVICEMAP/DDIO) wins.
     * - For W == 2 GPUs with cuDeviceCanAccessPeer == 1, direct PCIe IPC push (1 posted write,
     *   0 remote reads) beats Host-SHM by 7..32 us across 4KB..512KB; fall back to SHM w2_v4 when
     *   canAccessPeer == 0 or ALIEN_ML_P2P_SHM_W2=1 is explicitly requested. */
    const char *env_shm_w2 = getenv("ALIEN_ML_P2P_SHM_W2");
    int32_t local_shm_ok = (!local_nvlink && W >= 2 && self_cu_ok && rt_p2p_ar_ensure_mod(st, errcode, errbuf, errsz)) ? 1 : 0;
    int32_t local_prefer_shm = (local_shm_ok && (W >= 3 || (W == 2 && env_shm_w2 && strcmp(env_shm_w2, "1") == 0))) ? 1 : 0;
    int32_t topo_mine[3] = { local_ok, local_nvlink, local_prefer_shm ? 2 : (local_shm_ok ? 1 : 0) };
    int32_t topo_all[3 * RT_DIST_MAX_WORLD];
    memset(topo_all, 0, sizeof(topo_all));
    if (!rt_nccl_host_allgather(st, pg, DT_I32, ncclInt32, 3, topo_mine, topo_all, errcode, errbuf, errsz)) {
        return false;
    }
    RtP2pArTopoOut tout = {0};
    (void)p2p_as_ar_topo_decide((const uint8_t *)topo_all, (int64_t)((size_t)(3 * W) * sizeof(int32_t)), W,
                                (uint8_t *)&tout, (int64_t)sizeof(tout));
    bool all_nvlink = tout.all_nvlink != 0;
    if (tout.use_shm) {
        bool shm_ok = false;
        if (!rt_p2p_ar_try_init_shm(st, pg, req_max_bytes, cta_stride, sender_stride, total_bytes,
                                    &shm_ok, errcode, errbuf, errsz)) {
            return false;
        }
        if (shm_ok) {
            pg->p2p_all_nvlink = false;
            rt_p2p_ar_activate_ctrl(st, pg);
            snprintf(payload, payload_sz, "p2p=1 mode=shm world=%d max_bytes=%zu ctas=%u nvlink=0",
                     W, pg->p2p_max_bytes, RT_P2P_AR_CTAS);
            return true;
        }
    }

    CUdeviceptr self_ptr = 0;
    RtCUipcMemHandle my_ipc;
    memset(&my_ipc, 0, sizeof(my_ipc));
    if (local_ok) {
        if (st->cu.cuMemAlloc_v2(&self_ptr, total_bytes) != CUDA_SUCCESS || !self_ptr) {
            local_ok = 0;
        } else if (st->cu.cuMemsetD32Async(self_ptr, 0u, total_bytes / 4u, st->cu.stream) != CUDA_SUCCESS ||
                   rt_cuda_sync(st) != CUDA_SUCCESS ||
                   g_nccl_p2p.cuIpcGetMemHandle(&my_ipc, self_ptr) != CUDA_SUCCESS) {
            if (!st->poisoned) (void)st->cu.cuMemFree_v2(self_ptr);
            self_ptr = 0;
            local_ok = 0;
        }
    }

    /* Step 2: Gather readiness + IPC handles across all ranks in one collective agreement. */
    typedef struct {
        int32_t ok;
        int32_t pad;
        RtCUipcMemHandle ipc;
    } P2pInitRec;
    P2pInitRec mine;
    memset(&mine, 0, sizeof(mine));
    mine.ok = local_ok;
    mine.ipc = my_ipc;
    P2pInitRec all_rec[RT_P2P_AR_MAX_WORLD];
    memset(all_rec, 0, sizeof(all_rec));
    if (!rt_nccl_host_allgather(st, pg, DT_U8, ncclUint8, (int64_t)sizeof(P2pInitRec),
                                &mine, all_rec, errcode, errbuf, errsz)) {
        if (self_ptr && !st->poisoned) (void)st->cu.cuMemFree_v2(self_ptr);
        return false;
    }
    bool all_ok = p2p_as_ar_all_ok((const uint8_t *)all_rec, (int64_t)((size_t)W * sizeof(P2pInitRec)), W,
                                   (int64_t)sizeof(P2pInitRec)) != 0;

    CUdeviceptr peers[RT_P2P_AR_MAX_WORLD];
    memset(peers, 0, sizeof(peers));
    int32_t open_ok = all_ok ? 1 : 0;
    if (open_ok) {
        peers[r] = self_ptr;
        for (int p = 0; p < W; ++p) {
            if (p == r) continue;
            if (g_nccl_p2p.cuIpcOpenMemHandle(&peers[p], all_rec[p].ipc,
                                              RT_CU_IPC_MEM_LAZY_ENABLE_PEER_ACCESS) != CUDA_SUCCESS ||
                !peers[p]) {
                open_ok = 0;
                break;
            }
        }
    }

    /* Step 3: Barrier + confirm every rank opened every peer IPC handle before enabling P2P. */
    int32_t all_open[RT_DIST_MAX_WORLD];
    memset(all_open, 0, sizeof(all_open));
    if (!rt_nccl_host_allgather(st, pg, DT_I32, ncclInt32, 1, &open_ok, all_open, errcode, errbuf, errsz)) {
        for (int p = 0; p < W; ++p) {
            if (p != r && peers[p] && !st->poisoned) (void)g_nccl_p2p.cuIpcCloseMemHandle(peers[p]);
        }
        if (self_ptr && !st->poisoned) (void)st->cu.cuMemFree_v2(self_ptr);
        return false;
    }
    bool ready = p2p_as_ar_all_ok((const uint8_t *)all_open, (int64_t)((size_t)W * sizeof(int32_t)), W,
                                  (int64_t)sizeof(int32_t)) != 0;
    if (!ready) {
        for (int p = 0; p < W; ++p) {
            if (p != r && peers[p] && !st->poisoned) (void)g_nccl_p2p.cuIpcCloseMemHandle(peers[p]);
        }
        if (self_ptr && !st->poisoned) (void)st->cu.cuMemFree_v2(self_ptr);
        snprintf(payload, payload_sz, "p2p=0 world=%d max_bytes=0 fallback=nccl", W);
        return true;
    }

    pg->p2p_ar_ready = true;
    pg->p2p_is_shm = false;
    pg->p2p_all_nvlink = all_nvlink;
    pg->p2p_max_bytes = req_max_bytes;
    pg->p2p_slot_stride = sender_stride;
    pg->p2p_cta_stride = cta_stride;
    pg->p2p_self_ptr = self_ptr;
    for (int p = 0; p < W; ++p) pg->p2p_peer_ptrs[p] = peers[p];
    rt_p2p_ar_activate_ctrl(st, pg);
    snprintf(payload, payload_sz, "p2p=1 mode=ipc world=%d max_bytes=%zu ctas=%u nvlink=%d",
             W, pg->p2p_max_bytes, RT_P2P_AR_CTAS, all_nvlink ? 1 : 0);
    return true;
}

/* True iff pg can execute this AllReduce on the direct P2P one-shot PTX fast path. */
static bool rt_p2p_ar_eligible(const RtDistGroup *pg, const RtSlot *in, int red_op) {
    if (!pg || !in) return false;
    RtP2pArPlanIn q = {pg->p2p_ar_ready ? 1 : 0, pg->p2p_is_shm ? 1 : 0,
                       pg->world_size,           pg->rank,
                       (int64_t)in->dtype,       red_op,
                       in->is_cuda ? 1 : 0,      in->numel,
                       (int64_t)in->nbytes,      (int64_t)pg->p2p_max_bytes};
    return p2p_as_ar_eligible((const uint8_t *)&q, (int64_t)sizeof(q)) != 0;
}

/* Launches the direct P2P one-shot AllReduce PTX kernel on stream (zero host sync,
 * 100% CUDA Graph capture+replay safe, bounded by device watchdog + mapped abort ctrl). */
static bool rt_p2p_ar_launch_on_stream(RtState *st, RtDistGroup *pg,
                                       const RtSlot *in, RtSlot *out, int red_op, CUstream stream,
                                       char *errcode, char *errbuf, size_t errsz) {
    if (in->numel <= 0) return true;
    if (!rt_p2p_ar_check_ctrl_error(pg, errcode, errbuf, errsz)) return false;
    if (!g_nccl_p2p.p2p_mod && !rt_p2p_ar_ensure_mod(st, errcode, errbuf, errsz)) return false;

    CUdeviceptr in_p = in->dev_ptr, out_p = out->dev_ptr;
    RtP2pArLaunchIn lin = {
        pg->p2p_is_shm ? 1 : 0,      pg->world_size, (int64_t)in->dtype, red_op, in->numel, (int64_t)in->nbytes,
        (int64_t)pg->p2p_cta_stride, (int64_t)in_p,  (int64_t)out_p};
    RtP2pArLaunchOut lo = {0};
    if (p2p_as_ar_launch_plan((const uint8_t *)&lin, (int64_t)sizeof(lin), (uint8_t *)&lo, (int64_t)sizeof(lo)) != 0)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                            "P2P one-shot AllReduce requires 16-byte aligned CUDA device slots");
    if (pg->p2p_has_last_stream && pg->p2p_last_stream != stream) {
        if (st->cu.is_capturing) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "sync prior P2P stream before capturing P2P AllReduce on a different stream");
        CUresult (*wait_fn)(CUstream, CUevent, unsigned int) =
            st->cu.cuStreamWaitEvent ? st->cu.cuStreamWaitEvent : g_nccl_p2p.cuStreamWaitEvent;
        if (!pg->p2p_order_ev || !st->cu.cuEventRecord || !wait_fn) return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "CUDA event wait unavailable to serialize cross-stream P2P AllReduce");
        if (st->cu.cuEventRecord(pg->p2p_order_ev, pg->p2p_last_stream) != CUDA_SUCCESS ||
            wait_fn(stream, pg->p2p_order_ev, 0u) != CUDA_SUCCESS)
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "failed to serialize cross-stream P2P AllReduce");
    }
    CUfunction fns[12] = {g_nccl_p2p.fn_shm_f32_w2_v4,  g_nccl_p2p.fn_shm_f32_w4_v4,   g_nccl_p2p.fn_shm_bf16_w2_v4,
                          g_nccl_p2p.fn_shm_bf16_w4_v4, g_nccl_p2p.fn_shm_f32_generic, g_nccl_p2p.fn_shm_bf16_generic,
                          g_nccl_p2p.fn_f32_w2_v4,      g_nccl_p2p.fn_f32_w4_v4,       g_nccl_p2p.fn_bf16_w2_v4,
                          g_nccl_p2p.fn_bf16_w4_v4,     g_nccl_p2p.fn_f32_generic,     g_nccl_p2p.fn_bf16_generic};
    CUfunction fn = fns[lo.fn_id];
    CUdeviceptr ctrl_p = g_nccl_p2p.ctrl_dev[pg->pg_id], dgen_p = g_nccl_p2p.dev_gen[pg->pg_id];
    int64_t tmo_ms = rt_nccl_timeout_override((pg->timeout_ms > 0) ? (int64_t)pg->timeout_ms : 5000);
    uint64_t tmo_ns = (tmo_ms > 0) ? (uint64_t)tmo_ms * 1000000ULL : 0ULL;
    uint32_t agen = pg->p2p_gen, rank = (uint32_t)pg->rank, world = (uint32_t)pg->world_size,
             cshift = (uint32_t)lo.cshift;
    uint64_t ss = (uint64_t)pg->p2p_slot_stride, cs = (uint64_t)pg->p2p_cta_stride, nv = (uint64_t)lo.nv_or_n;
    int32_t op32 = (int32_t)red_op;
    float sc = (red_op == 1) ? (1.0f / (float)world) : 1.0f;
    CUresult lr = CUDA_SUCCESS;
    if (pg->p2p_is_shm) {
        CUdeviceptr shm_p = pg->p2p_self_ptr;
        if (!lo.is_generic) {
            void *params[12] = { &in_p, &out_p, &shm_p, &ss, &cs, &nv, &rank, &cshift, &ctrl_p, &dgen_p, &tmo_ns, &agen };
            lr = st->cu.cuLaunchKernel(fn, (unsigned)lo.nctas, 1u, 1u, (unsigned)lo.nthreads, 1u, 1u, 0, stream, params,
                                       NULL);
        } else {
            void *params[14] = {&in_p,  &out_p, &shm_p, &ss,     &cs,     &nv,     &rank,
                                &world, &op32,  &sc,    &ctrl_p, &dgen_p, &tmo_ns, &agen};
            lr = st->cu.cuLaunchKernel(fn, (unsigned)lo.nctas, 1u, 1u, (unsigned)lo.nthreads, 1u, 1u, 0, stream, params,
                                       NULL);
        }
    } else if (!lo.is_generic && world == 2u) {
        CUdeviceptr p0 = pg->p2p_peer_ptrs[0], p1 = pg->p2p_peer_ptrs[1];
        void *params[13] = {&in_p, &out_p, &p0, &p1, &ss, &cs, &nv, &rank, &cshift, &ctrl_p, &dgen_p, &tmo_ns, &agen};
        lr = st->cu.cuLaunchKernel(fn, (unsigned)lo.nctas, 1u, 1u, (unsigned)lo.nthreads, 1u, 1u, 0, stream, params,
                                   NULL);
    } else if (!lo.is_generic) {
        CUdeviceptr p0 = pg->p2p_peer_ptrs[0], p1 = pg->p2p_peer_ptrs[1], p2 = pg->p2p_peer_ptrs[2],
                    p3 = pg->p2p_peer_ptrs[3];
        void *params[14] = {&in_p, &out_p, &p0, &p1, &p2, &p3, &ss, &cs, &nv, &rank, &ctrl_p, &dgen_p, &tmo_ns, &agen};
        lr = st->cu.cuLaunchKernel(fn, (unsigned)lo.nctas, 1u, 1u, (unsigned)lo.nthreads, 1u, 1u, 0, stream, params,
                                   NULL);
    } else {
        CUdeviceptr ps[RT_P2P_AR_MAX_WORLD];
        for (int i = 0; i < RT_P2P_AR_MAX_WORLD; ++i)
            ps[i] = (i < pg->world_size) ? pg->p2p_peer_ptrs[i] : 0;
        void *params[21] = {&in_p, &out_p, &ps[0], &ps[1], &ps[2], &ps[3], &ps[4],  &ps[5],  &ps[6],  &ps[7], &ss,
                            &cs,   &nv,    &rank,  &world, &op32,  &sc,    &ctrl_p, &dgen_p, &tmo_ns, &agen};
        lr = st->cu.cuLaunchKernel(fn, (unsigned)lo.nctas, 1u, 1u, (unsigned)lo.nthreads, 1u, 1u, 0, stream, params,
                                   NULL);
    }
    if (lr != CUDA_SUCCESS) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "P2P one-shot AllReduce kernel launch failed: %d", (int)lr);
    if (!st->cu.is_capturing) {
        pg->p2p_last_stream = stream;
        pg->p2p_has_last_stream = true;
    }
    st->cuda_launches++;
    return true;
}

/* Capture-safe, zero-host-sync AllReduce on active compute stream st->cu.stream.
 * Uses direct P2P one-shot PTX for small eligible payloads and falls back seamlessly to NCCL. */
static bool rt_p2p_allreduce_stream(RtState *st, int pg_id, uint64_t in_h, uint64_t out_h,
                                    const char *op_str, char *payload, size_t payload_sz,
                                    char *errcode, char *errbuf, size_t errsz) {
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded) return rt_dist_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "DIST_P2P_ALLREDUCE requires an active nccl process group");
    if (!st || !st->is_cuda || !st->cu.loaded) return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "DIST_P2P_ALLREDUCE requires --backend cuda");
    int64_t rop_p = p2p_as_parse_redop((const uint8_t *)(op_str ? op_str : ""), op_str ? (int64_t)strlen(op_str) : 0);
    if (rop_p < 0)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "unsupported P2P allreduce op: %s", op_str);
    int red_op = (int)(rop_p & 255);
    ncclRedOp_t nop = (ncclRedOp_t)(rop_p >> 8);
    RtSlot *in = rt_lookup_handle(st, in_h);
    RtSlot *out = rt_lookup_handle(st, out_h);
    if (!in || !out) return rt_dist_errf(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale handle in DIST_P2P_ALLREDUCE");
    if (!in->is_cuda || !out->is_cuda || in->dtype != out->dtype || in->numel != out->numel) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "DIST_P2P_ALLREDUCE requires matching CUDA slots");
    ncclDataType_t ndt = ncclFloat32;
    if (!rt_dtype_to_nccl(in->dtype, &ndt)) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "unsupported dtype in DIST_P2P_ALLREDUCE");
    CUstream stream = st->cu.stream;
    if (in->numel == 0) {
        snprintf(payload, payload_sz, "noop");
        return true;
    }
    if (pg->world_size == 1) {
        if (in->dev_ptr != out->dev_ptr) {
            CUresult cr = st->cu.cuMemcpyDtoDAsync_v2
                ? st->cu.cuMemcpyDtoDAsync_v2(out->dev_ptr, in->dev_ptr, in->nbytes, stream)
                : (st->cu.cuMemcpyDtoD_v2 ? st->cu.cuMemcpyDtoD_v2(out->dev_ptr, in->dev_ptr, in->nbytes) : CUDA_SUCCESS);
            if (cr != CUDA_SUCCESS) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "local copy failed in DIST_P2P_ALLREDUCE: %d", (int)cr);
        }
        snprintf(payload, payload_sz, "local");
        return true;
    }
    if (rt_p2p_ar_eligible(pg, in, red_op)) {
        if (!rt_p2p_ar_launch_on_stream(st, pg, in, out, red_op, stream, errcode, errbuf, errsz)) {
            return false;
        }
        snprintf(payload, payload_sz, "p2p");
        return true;
    }
    const void *sb = (const void *)(uintptr_t)in->dev_ptr;
    void *rb = (void *)(uintptr_t)out->dev_ptr;
    if (g_nccl.ncclAllReduce(sb, rb, (size_t)in->numel, ndt, nop, pg->nccl_comm, stream) != ncclSuccess) {
        if (!st->cu.is_capturing) rt_nccl_abort_comm(pg);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_NCCL", "ncclAllReduce fallback failed in DIST_P2P_ALLREDUCE");
    }
    snprintf(payload, payload_sz, "nccl");
    return true;
}

/* -------------------------------------------------------------------------
 * Dedicated NCCL Communication Stream, Event Handoff & BF16 Wire Compression
 * ------------------------------------------------------------------------- */

/* RT_CUDA_DIST_BF16_CAST_PTX is emitted alongside RT_CUDA_P2P_AR_PTX in rt_nccl_p2p_ptx.h. */

/* Ensures the context-owned BF16 wire cast PTX module is loaded once per RtState CUDA context
 * and binds its entrypoints onto pg (so DIST_SPLIT children reuse the already-loaded module without
 * any second cuModuleLoadDataEx that could fail locally on a subset of ranks). */
static bool rt_nccl_comm_ensure_bf16_mod(RtState *st, RtDistGroup *pg,
                                         char *errcode, char *errbuf, size_t errsz) {
    if (!pg) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "BF16 wire cast requires a live process group");
    if (!st || !st->is_cuda || !st->cu.loaded || !st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction) return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "CUDA module API unavailable for BF16 wire cast");
    if (st->cu.dist_bf16_cast_mod && st->cu.dist_fn_f32_to_bf16 && st->cu.dist_fn_bf16_to_f32) {
        pg->fn_f32_to_bf16 = st->cu.dist_fn_f32_to_bf16;
        pg->fn_bf16_to_f32 = st->cu.dist_fn_bf16_to_f32;
        return true;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "BF16 wire cast: built without generated PTX overlay");
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_DIST_BF16_CAST_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "failed to load BF16 wire cast PTX module: %d", (int)r);
    CUfunction fn_to = NULL, fn_from = NULL;
    bool ok = (st->cu.cuModuleGetFunction(&fn_to, mod, "alien_dist_f32_to_bf16") == CUDA_SUCCESS) &&
              (st->cu.cuModuleGetFunction(&fn_from, mod, "alien_dist_bf16_to_f32") == CUDA_SUCCESS);
    if (!ok) {
        if (st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mod);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "failed to resolve BF16 wire cast PTX entrypoints");
    }
    st->cu.dist_bf16_cast_mod = mod;
    st->cu.dist_fn_f32_to_bf16 = fn_to;
    st->cu.dist_fn_bf16_to_f32 = fn_from;
    pg->fn_f32_to_bf16 = fn_to;
    pg->fn_bf16_to_f32 = fn_from;
    return true;
#endif
}

/* Fail-closed group-agreed BF16 wire cast gate for async collectives.
 * Group-wide capability agreement (pg->ptx_group_caps) is established during the bounded DIST_INIT
 * handshake so mixed-overlay ranks never diverge or block inside an extra collective. */
static bool rt_nccl_comm_require_bf16_group(RtState *st, RtDistGroup *pg,
                                            char *errcode, char *errbuf, size_t errsz) {
    if (!pg || (pg->is_nccl && (pg->ptx_group_caps & RT_DIST_CAP_BF16_CAST) == 0u)) return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "BF16 wire cast unavailable on one or more ranks in process group");
    return rt_nccl_comm_ensure_bf16_mod(st, pg, errcode, errbuf, errsz);
}

static int g_nccl_comm_stream_active = 0;

/* Bounded drain of pg->nccl_comm_stream.
 * Polls cuStreamQuery up to timeout_ms (honoring ALIEN_ML_NCCL_TIMEOUT_MS if positive).
 * On timeout: if abort_on_timeout, aborts pg's NCCL communicator first so in-flight NCCL
 * kernels exit, then polls up to 5000 ms for the stream to finish (poisoning st only if the
 * stream still fails to drain after abort). Returns true iff the stream is idle. */
static bool rt_nccl_comm_drain_bounded_ex(RtState *st, RtDistGroup *pg, int64_t timeout_ms,
                                          bool abort_on_timeout, bool *out_idle,
                                          char *errcode, char *errbuf, size_t errsz) {
    if (out_idle) *out_idle = false;
    if (!pg || !pg->nccl_comm_stream) {
        if (out_idle) *out_idle = true;
        return true;
    }
    if (!st || !st->is_cuda || !st->cu.loaded || st->poisoned || st->cu.is_capturing) return false;
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.cuStreamQuery) {
        if (errcode) strcpy(errcode, "ERR_NO_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "bounded nccl_comm_stream drain requires cuStreamQuery");
        return false;
    }
    int64_t tmo = rt_nccl_timeout_override(timeout_ms);
    if (tmo <= 0) tmo = timeout_ms;
    int64_t started = dist_now_ms();
    for (uint64_t it = 0;; ++it) {
        CUresult q = g_nccl_p2p.cuStreamQuery(pg->nccl_comm_stream);
        if (q == CUDA_SUCCESS) {
            pg->nccl_compute_waited = false;
            pg->nccl_waited_mask = 0u;
            if (out_idle) *out_idle = true;
            return true;
        }
        if (q != RT_CUDA_ERROR_NOT_READY) {
            st->poisoned = true;
            if (errcode) strcpy(errcode, "ERR_SESSION_POISONED");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "nccl_comm_stream fault (%d)", (int)q);
            return false;
        }
        if (tmo > 0 && dist_now_ms() - started >= tmo) {
            if (abort_on_timeout) {
                rt_nccl_abort_comm(pg);
                int64_t ab_start = dist_now_ms();
                for (;;) {
                    CUresult aq = g_nccl_p2p.cuStreamQuery(pg->nccl_comm_stream);
                    if (aq == CUDA_SUCCESS) {
                        pg->nccl_compute_waited = false;
                        pg->nccl_waited_mask = 0u;
                        if (out_idle) *out_idle = true;
                        break;
                    }
                    if (aq != RT_CUDA_ERROR_NOT_READY || dist_now_ms() - ab_start >= 5000) {
                        st->poisoned = true;
                        break;
                    }
                    struct timespec sl = { 0, 100000L };
                    nanosleep(&sl, NULL);
                }
            }
            if (errcode) strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT");
            if (errbuf && errsz > 0) {
                snprintf(errbuf, errsz, "nccl_comm_stream drain timed out after %" PRId64 " ms",
                         dist_now_ms() - started);
            }
            return false;
        }
        if (it > 1024) {
            struct timespec sl = { 0, 50000L };
            nanosleep(&sl, NULL);
        }
    }
}

static bool rt_nccl_comm_drain_bounded(RtState *st, RtDistGroup *pg, int64_t timeout_ms,
                                       bool abort_on_timeout,
                                       char *errcode, char *errbuf, size_t errsz) {
    return rt_nccl_comm_drain_bounded_ex(st, pg, timeout_ms, abort_on_timeout, NULL, errcode, errbuf, errsz);
}

/* Aborts pg after a partial async failure and drains pg->nccl_comm_stream boundedly so
 * half-launched NCCL kernels exit before callers reuse or free send/recv buffers. */
static void rt_nccl_comm_abort_drain(RtState *st, RtDistGroup *pg) {
    rt_nccl_abort_comm(pg);
    if (!pg || !pg->nccl_comm_stream || !st || !st->is_cuda || !st->cu.loaded || st->poisoned) return;
    if (!rt_nccl_comm_drain_bounded(st, pg, 5000, false, NULL, NULL, 0)) {
        st->poisoned = true;
    }
}

/* Returns true if `stream` can be recorded into slot's waited-stream table (already present or < 16). */
static inline bool rt_nccl_slot_can_track_stream(const RtDistGroup *pg, int slot, CUstream stream,
                                                 char *errcode, char *errbuf, size_t errsz) {
    uint8_t bit = (uint8_t)(1u << slot);
    if (p2p_as_wait_slot_add((uint8_t *)pg->nccl_waited_streams[slot], 128, pg->nccl_waited_nstreams[slot],
                             (int64_t)(pg->nccl_waited_mask & bit), (int64_t)(uintptr_t)stream) < 0) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "too many distinct streams waiting on comm slot %d (max 16)", slot);
        return false;
    }
    return true;
}

/* Records that compute stream `stream` now depends on comm_done event `slot` (exact per-stream tracking). */
static inline bool rt_nccl_mark_slot_waited(RtDistGroup *pg, int slot, CUstream stream,
                                            char *errcode, char *errbuf, size_t errsz) {
    uint8_t bit = (uint8_t)(1u << slot);
    int64_t n = p2p_as_wait_slot_add((uint8_t *)pg->nccl_waited_streams[slot], 128, pg->nccl_waited_nstreams[slot],
                                     (int64_t)(pg->nccl_waited_mask & bit) | (1LL << 16), (int64_t)(uintptr_t)stream);
    if (n < 0) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0)
            snprintf(errbuf, errsz, "too many distinct streams waiting on comm slot %d (max 16)", slot);
        return false;
    }
    pg->nccl_waited_nstreams[slot] = (uint8_t)n;
    pg->nccl_waited_mask |= bit;
    pg->nccl_compute_waited = true;
    return true;
}

/* Returns true iff `stream` explicitly waited on comm_done event `slot`. */
static inline bool rt_nccl_slot_waited_by_stream(const RtDistGroup *pg, int slot, CUstream stream) {
    return p2p_as_wait_slot_has((const uint8_t *)pg->nccl_waited_streams[slot], 128, pg->nccl_waited_nstreams[slot],
                                (int64_t)(pg->nccl_waited_mask & (uint8_t)(1u << slot)),
                                (int64_t)(uintptr_t)stream) != 0;
}

/* Bounded wait for one recorded comm_done event slot (does not wait on later unwaited ops). */
static bool rt_nccl_comm_wait_event_bounded(RtState *st, RtDistGroup *pg, int ev_slot, int64_t timeout_ms,
                                            bool abort_on_timeout,
                                            char *errcode, char *errbuf, size_t errsz) {
    if (!pg || ev_slot < 0 || ev_slot >= RT_NCCL_COMM_EV_SLOTS || !pg->nccl_ev_done[ev_slot]) return true;
    if (!g_nccl_p2p.cuEventQuery) {
        if (errcode) strcpy(errcode, "ERR_NO_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "bounded event wait requires cuEventQuery");
        return false;
    }
    int64_t tmo = rt_nccl_timeout_override(timeout_ms);
    if (tmo <= 0) tmo = timeout_ms;
    int64_t started = dist_now_ms();
    for (uint64_t it = 0;; ++it) {
        CUresult q = g_nccl_p2p.cuEventQuery(pg->nccl_ev_done[ev_slot]);
        if (q == CUDA_SUCCESS) return true;
        if (q != (CUresult)RT_CUDA_ERROR_NOT_READY) {
            st->poisoned = true;
            if (errcode) strcpy(errcode, "ERR_SESSION_POISONED");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "nccl_comm event[%d] fault (%d)", ev_slot, (int)q);
            return false;
        }
        if (dist_now_ms() - started >= tmo) {
            if (abort_on_timeout) {
                rt_nccl_abort_comm(pg);
                int64_t ab_start = dist_now_ms();
                for (;;) {
                    CUresult aq = g_nccl_p2p.cuEventQuery(pg->nccl_ev_done[ev_slot]);
                    if (aq == CUDA_SUCCESS) break;
                    if (aq != (CUresult)RT_CUDA_ERROR_NOT_READY || dist_now_ms() - ab_start >= 5000) {
                        st->poisoned = true;
                        break;
                    }
                    struct timespec sl = { 0, 100000L };
                    nanosleep(&sl, NULL);
                }
            }
            if (errcode) strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "nccl_comm event[%d] timed out after %" PRId64 " ms", ev_slot, tmo);
            return false;
        }
        if (it > 1024) {
            struct timespec sl = { 0, 50000L };
            nanosleep(&sl, NULL);
        }
    }
}

/* Bounded drain of active per-PG nccl_comm_stream(s) honoring pg->timeout_ms.
 * When only_waited is true (used by rt_cuda_sync), waits only on the specific comm_done event slot(s)
 * that st->cu.stream actually waited on (never blocking on later unwaited collectives on comm_stream). */
static bool rt_dist_sync_comm_streams(RtState *st, bool abort_on_timeout, bool only_waited,
                                      char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_capturing || g_nccl_comm_stream_active <= 0) {
        return true;
    }
    if (st->poisoned) {
        if (errcode) strcpy(errcode, "ERR_SESSION_POISONED");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "session is poisoned");
        return false;
    }
    rt_nccl_p2p_resolve(st);
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        RtDistGroup *pg = &g_dist_groups[i];
        /* Another in-process context's comm stream (possibly on another CUDA context) is never drained or aborted. */
        if (!pg->active || !pg->nccl_comm_stream || rt_dist_group_foreign(i)) continue;
        if (only_waited && !pg->nccl_compute_waited && pg->nccl_waited_mask == 0u) continue;
        int64_t cap = pg->timeout_ms > 0 ? (int64_t)pg->timeout_ms : 30000;
        if (only_waited) {
            if (pg->nccl_waited_mask == 0u) continue;
            for (int s = 0; s < RT_NCCL_COMM_EV_SLOTS; ++s) {
                /* Skip slots not waited on by st->cu.stream so unrelated streams never abort collectives. */
                if (!rt_nccl_slot_waited_by_stream(pg, s, st->cu.stream)) continue;
                if (!rt_nccl_comm_wait_event_bounded(st, pg, s, cap, abort_on_timeout, errcode, errbuf, errsz)) {
                    return false;
                }
                pg->nccl_waited_mask &= (uint8_t)~(1u << s);
                pg->nccl_waited_nstreams[s] = 0u;
            }
            if (pg->nccl_waited_mask == 0u) pg->nccl_compute_waited = false;
        } else {
            if (!rt_nccl_comm_drain_bounded(st, pg, cap, abort_on_timeout, errcode, errbuf, errsz)) {
                return false;
            }
            pg->nccl_waited_mask = 0u;
            memset(pg->nccl_waited_nstreams, 0, sizeof(pg->nccl_waited_nstreams));
        }
    }
    return true;
}

/* Orders a blocking collective on st->cu.stream after any in-flight async op on pg->nccl_comm_stream. */
static bool rt_nccl_comm_order_sync_op(RtState *st, RtDistGroup *pg,
                                       char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_capturing || !pg || !pg->nccl_comm_stream) {
        return true;
    }
    int s1 = pg->nccl_last_done_slot_plus1;
    if (s1 >= 1 && s1 <= RT_NCCL_COMM_EV_SLOTS) {
        int slot = s1 - 1;
        if (pg->nccl_ev_done[slot] && pg->nccl_ev_done_recorded[slot] && st->cu.cuStreamWaitEvent) {
            if (!rt_nccl_slot_can_track_stream(pg, slot, st->cu.stream, errcode, errbuf, errsz)) return false;
            CUresult er = st->cu.cuStreamWaitEvent(st->cu.stream, pg->nccl_ev_done[slot], 0u);
            if (er != CUDA_SUCCESS) {
                if (errcode) strcpy(errcode, "ERR_CUDA");
                if (errbuf && errsz > 0) {
                    snprintf(errbuf, errsz, "cuStreamWaitEvent ordering sync collective failed (%d)", (int)er);
                }
                return false;
            }
            if (!rt_nccl_mark_slot_waited(pg, slot, st->cu.stream, errcode, errbuf, errsz)) return false;
        }
    }
    return true;
}

static void rt_nccl_comm_free_group(RtState *st, RtDistGroup *pg) {
    if (!pg) return;
    bool can_cu = st && st->is_cuda && st->cu.loaded && !st->poisoned &&
                  !st->cu.is_capturing && !st->cu.capture_stuck;
    bool drained = true;
    if (pg->nccl_comm_stream && can_cu) {
        if (pg->aborted) {
            if (pg->nccl_comm) rt_nccl_abort_comm(pg);
            drained = rt_nccl_comm_drain_bounded(st, pg, 5000, false, NULL, NULL, 0);
            if (!drained) st->poisoned = true;
        } else {
            int64_t cap = pg->timeout_ms > 0 ? (int64_t)pg->timeout_ms : 30000;
            bool idle = false;
            (void)rt_nccl_comm_drain_bounded_ex(st, pg, cap, true, &idle, NULL, NULL, 0);
            drained = idle && !st->poisoned;
        }
    }
    bool free_ok = can_cu && drained && !st->poisoned;
    if (pg->bf16_send_buf) {
        if (free_ok && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(pg->bf16_send_buf);
        pg->bf16_send_buf = 0;
        pg->bf16_send_cap = 0;
    }
    if (pg->bf16_recv_buf) {
        if (free_ok && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(pg->bf16_recv_buf);
        pg->bf16_recv_buf = 0;
        pg->bf16_recv_cap = 0;
    }
    /* Context-owned st->cu.dist_bf16_cast_mod stays resident until rt_cuda_destroy. */
    pg->fn_f32_to_bf16 = NULL;
    pg->fn_bf16_to_f32 = NULL;
    if (pg->nccl_ev_compute_ready) {
        if (free_ok && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(pg->nccl_ev_compute_ready);
        pg->nccl_ev_compute_ready = NULL;
    }
    for (int i = 0; i < RT_NCCL_COMM_EV_SLOTS; ++i) {
        if (pg->nccl_ev_done[i]) {
            if (free_ok && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(pg->nccl_ev_done[i]);
            pg->nccl_ev_done[i] = NULL;
        }
        pg->nccl_ev_done_recorded[i] = false;
    }
    if (pg->nccl_comm_stream) {
        if (free_ok && st->cu.cuStreamDestroy_v2) (void)st->cu.cuStreamDestroy_v2(pg->nccl_comm_stream);
        pg->nccl_comm_stream = NULL;
        if (g_nccl_comm_stream_active > 0) g_nccl_comm_stream_active--;
    }
    pg->nccl_last_done_slot_plus1 = 0;
    pg->nccl_compute_waited = false;
    pg->nccl_waited_mask = 0u;
}

static bool rt_nccl_comm_ensure_stream(RtState *st, RtDistGroup *pg,
                                       char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || !pg || !pg->is_nccl) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "dedicated NCCL comm stream requires a CUDA NCCL process group");
    if (!st->cu.cuStreamCreate || !st->cu.cuEventCreate || !st->cu.cuEventRecord || !st->cu.cuStreamWaitEvent) return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "CUDA stream/event driver symbols unavailable");
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.cuStreamQuery || !g_nccl_p2p.cuEventQuery) return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "dedicated NCCL comm stream requires cuStreamQuery and cuEventQuery");
    if (!pg->nccl_comm_stream) {
        CUresult sr = (CUresult)999;
        if (g_nccl_p2p.cuCtxGetStreamPriorityRange && g_nccl_p2p.cuStreamCreateWithPriority) {
            int least_p = 0, greatest_p = 0;
            if (g_nccl_p2p.cuCtxGetStreamPriorityRange(&least_p, &greatest_p) == CUDA_SUCCESS) {
                sr = g_nccl_p2p.cuStreamCreateWithPriority(&pg->nccl_comm_stream, 1u /* CU_STREAM_NON_BLOCKING */,
                                                           greatest_p);
            }
        }
        if (sr != CUDA_SUCCESS || !pg->nccl_comm_stream) {
            sr = st->cu.cuStreamCreate(&pg->nccl_comm_stream, 1u /* CU_STREAM_NON_BLOCKING */);
        }
        if (sr != CUDA_SUCCESS || !pg->nccl_comm_stream) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "failed to create dedicated nccl_comm_stream (%d)", (int)sr);
        g_nccl_comm_stream_active++;
        g_rt_dist_sync_comm_fn = rt_dist_sync_comm_streams;
    }
    if (!pg->nccl_ev_compute_ready) {
        CUresult er = st->cu.cuEventCreate(&pg->nccl_ev_compute_ready, 2u /* CU_EVENT_DISABLE_TIMING */);
        if (er != CUDA_SUCCESS || !pg->nccl_ev_compute_ready) {
            rt_nccl_comm_free_group(st, pg);
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "failed to create compute_ready event (%d)", (int)er);
        }
    }
    for (int i = 0; i < RT_NCCL_COMM_EV_SLOTS; ++i) {
        if (!pg->nccl_ev_done[i]) {
            CUresult er = st->cu.cuEventCreate(&pg->nccl_ev_done[i], 2u /* CU_EVENT_DISABLE_TIMING */);
            if (er != CUDA_SUCCESS || !pg->nccl_ev_done[i]) {
                rt_nccl_comm_free_group(st, pg);
                return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "failed to create comm_done event %d (%d)", i, (int)er);
            }
            pg->nccl_ev_done_recorded[i] = false;
        }
    }
    return true;
}

static bool rt_nccl_comm_ensure_bf16_bufs(RtState *st, RtDistGroup *pg, size_t need_bytes,
                                          char *errcode, char *errbuf, size_t errsz) {
    if (need_bytes == 0) return true;
    int64_t a64 = p2p_as_align_up_256((int64_t)need_bytes);
    if (a64 < 0) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "BF16 comm staging size overflow");
    size_t aligned = (size_t)a64;
    if (pg->bf16_send_cap >= aligned && pg->bf16_recv_cap >= aligned) return true;
    if (!st->cu.cuMemAlloc_v2 || !st->cu.cuMemFree_v2) return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "cuMemAlloc_v2 unavailable for BF16 comm staging");
    /* Bounded drain before releasing old staging buffers so no in-flight kernel aliases them
     * and a dead/unmatched peer cannot hang resize. */
    if (pg->nccl_comm_stream && (pg->bf16_send_buf || pg->bf16_recv_buf)) {
        int64_t cap = pg->timeout_ms > 0 ? (int64_t)pg->timeout_ms : 30000;
        if (!rt_nccl_comm_drain_bounded(st, pg, cap, true, errcode, errbuf, errsz)) {
            return false;
        }
    }
    if (pg->bf16_send_buf) {
        (void)st->cu.cuMemFree_v2(pg->bf16_send_buf);
        pg->bf16_send_buf = 0;
        pg->bf16_send_cap = 0;
    }
    if (pg->bf16_recv_buf) {
        (void)st->cu.cuMemFree_v2(pg->bf16_recv_buf);
        pg->bf16_recv_buf = 0;
        pg->bf16_recv_cap = 0;
    }
    CUdeviceptr sb = 0, rb = 0;
    if (st->cu.cuMemAlloc_v2(&sb, aligned) != CUDA_SUCCESS || !sb) return rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "OOM allocating BF16 comm send buffer (%zu bytes)", aligned);
    if (st->cu.cuMemAlloc_v2(&rb, aligned) != CUDA_SUCCESS || !rb) {
        (void)st->cu.cuMemFree_v2(sb);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "OOM allocating BF16 comm recv buffer (%zu bytes)", aligned);
    }
    pg->bf16_send_buf = sb;
    pg->bf16_send_cap = aligned;
    pg->bf16_recv_buf = rb;
    pg->bf16_recv_cap = aligned;
    return true;
}

static bool rt_nccl_comm_launch_cast(RtState *st, CUfunction fn, CUdeviceptr src, CUdeviceptr dst,
                                     uint64_t n, CUstream stream,
                                     char *errcode, char *errbuf, size_t errsz) {
    if (n == 0) return true;
    unsigned int blocks = (unsigned int)p2p_as_cast_grid((int64_t)src, (int64_t)dst, (int64_t)n);
    void *params[3] = { &src, &dst, &n };
    CUresult r = st->cu.cuLaunchKernel(fn, blocks, 1u, 1u, 256u, 1u, 1u, 0u, stream, params, NULL);
    if (r != CUDA_SUCCESS) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "BF16 wire cast kernel launch failed (%d)", (int)r);
    return true;
}

static bool rt_nccl_comm_parse_wire_prec(const char *s, bool *out_bf16,
                                         char *errcode, char *errbuf, size_t errsz) {
    int64_t r = p2p_as_parse_wire_prec((const uint8_t *)(s ? s : ""), s ? (int64_t)strlen(s) : 0);
    if (r < 0)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                            "invalid wire precision '%s' (expected f32, native, or bf16)", s);
    *out_bf16 = (r != 0);
    return true;
}

static bool rt_nccl_comm_sync(RtState *st, int pg_id, char *errcode, char *errbuf, size_t errsz) {
    if (dist_reject_capture(st, errcode, errbuf, errsz)) return false;
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!pg->nccl_comm_stream) return true;
    int64_t cap = pg->timeout_ms > 0 ? (int64_t)pg->timeout_ms : 30000;
    return rt_nccl_comm_drain_bounded(st, pg, cap, true, errcode, errbuf, errsz);
}

static bool rt_nccl_comm_wait(RtState *st, int pg_id, int ev_slot,
                              char *errcode, char *errbuf, size_t errsz) {
    if (dist_reject_capture(st, errcode, errbuf, errsz)) return false;
    if (ev_slot < 0 || ev_slot >= RT_NCCL_COMM_EV_SLOTS) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "ev_slot %d out of range [0, %d)", ev_slot, RT_NCCL_COMM_EV_SLOTS);
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!pg->nccl_comm_stream || !pg->nccl_ev_done[ev_slot] || !pg->nccl_ev_done_recorded[ev_slot]) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "DIST_COMM_WAIT: event slot %d has no recorded async op", ev_slot);
    if (!rt_nccl_slot_can_track_stream(pg, ev_slot, st->cu.stream, errcode, errbuf, errsz)) return false;
    CUresult r = st->cu.cuStreamWaitEvent(st->cu.stream, pg->nccl_ev_done[ev_slot], 0u);
    if (r != CUDA_SUCCESS) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "cuStreamWaitEvent on comm_done[%d] failed (%d)", ev_slot, (int)r);
    if (!rt_nccl_mark_slot_waited(pg, ev_slot, st->cu.stream, errcode, errbuf, errsz)) return false;
    return true;
}

/* Returns true if two non-empty CUDA device byte ranges [a0, a0+an) and [b0, b0+bn) overlap. */
static inline bool rt_nccl_dev_ranges_overlap(CUdeviceptr a0, size_t an, CUdeviceptr b0, size_t bn) {
    return p2p_as_dev_ranges_overlap((int64_t)a0, (int64_t)an, (int64_t)b0, (int64_t)bn) != 0;
}

/* Maps p2p_as_comm_plan / p2p_as_comm_a2av_plan negative error codes to exact runtime errcode/errbuf. */
static bool rt_nccl_comm_plan_fail(int64_t rc, const char *verb, char *errcode, char *errbuf, size_t errsz) {
    if (rc == -1) return rt_dist_errf(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "%s stale handle", verb);
    if (rc == -11 || rc == -12 || rc == -24)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_SHAPE", "%s shape or split total mismatch", verb);
    if (rc == -21) return rt_dist_errf(errcode, errbuf, errsz, "ERR_DTYPE", "%s input/output dtype mismatch", verb);
    if (rc == -13) return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "%s requires cuMemcpyDtoDAsync_v2", verb);
    if (rc == -15)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "%s requires world_size <= %d", verb,
                            RT_NCCL_PRECONNECT_MAX_WORLD);
    if (rc == -16)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_NCCL", "NCCL P2P symbols unavailable for %s", verb);
    return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                        "%s invalid arguments, dtype, or overlapping buffers", verb);
}

/* Shared compute->comm GPU event handoff + ev_slot reset for async comm-stream collectives. */
static bool rt_nccl_comm_begin_op(RtState *st, RtDistGroup *pg, int ev_slot, char *errcode, char *errbuf,
                                  size_t errsz) {
    CUresult er = st->cu.cuEventRecord(pg->nccl_ev_compute_ready, st->cu.stream);
    if (er != CUDA_SUCCESS) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "cuEventRecord compute_ready failed (%d)", (int)er);
    er = st->cu.cuStreamWaitEvent(pg->nccl_comm_stream, pg->nccl_ev_compute_ready, 0u);
    if (er != CUDA_SUCCESS) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "cuStreamWaitEvent compute_ready failed (%d)", (int)er);
    if ((pg->nccl_waited_mask & (uint8_t)(1u << ev_slot)) != 0u) {
        int64_t cap = pg->timeout_ms > 0 ? (int64_t)pg->timeout_ms : 30000;
        if (!rt_nccl_comm_wait_event_bounded(st, pg, ev_slot, cap, true, errcode, errbuf, errsz)) return false;
        pg->nccl_waited_mask &= (uint8_t)~(1u << ev_slot);
        pg->nccl_waited_nstreams[ev_slot] = 0u;
        if (pg->nccl_waited_mask == 0u) pg->nccl_compute_waited = false;
    }
    pg->nccl_ev_done_recorded[ev_slot] = false;
    if (pg->nccl_last_done_slot_plus1 == ev_slot + 1) pg->nccl_last_done_slot_plus1 = 0;
    return true;
}

static bool rt_nccl_comm_end_op(RtState *st, RtDistGroup *pg, int ev_slot, char *errcode, char *errbuf, size_t errsz) {
    CUresult er = st->cu.cuEventRecord(pg->nccl_ev_done[ev_slot], pg->nccl_comm_stream);
    if (er != CUDA_SUCCESS) {
        rt_nccl_comm_abort_drain(st, pg);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "cuEventRecord comm_done[%d] failed (%d)", ev_slot,
                            (int)er);
    }
    pg->nccl_ev_done_recorded[ev_slot] = true;
    pg->nccl_last_done_slot_plus1 = ev_slot + 1;
    return true;
}

static bool rt_nccl_comm_alltoall_async(RtState *st, int pg_id, uint64_t in_h, uint64_t out_h, bool wire_bf16,
                                        int ev_slot, char *errcode, char *errbuf, size_t errsz) {
    if (dist_reject_capture(st, errcode, errbuf, errsz)) return false;
    if (ev_slot < 0 || ev_slot >= RT_NCCL_COMM_EV_SLOTS)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "ev_slot %d out of range [0, %d)", ev_slot,
                            RT_NCCL_COMM_EV_SLOTS);
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg || !rt_nccl_comm_ensure_stream(st, pg, errcode, errbuf, errsz)) return false;
    RtSlot *in = rt_lookup_handle(st, in_h), *out = rt_lookup_handle(st, out_h);
    RtP2pSlotDesc ds[2];
    rt_p2p_fill_slot(&ds[0], in);
    rt_p2p_fill_slot(&ds[1], out);
    RtP2pCommIn cin = {2,
                       pg->world_size,
                       pg->rank,
                       pg->world_size,
                       ev_slot,
                       wire_bf16 ? 1 : 0,
                       g_nccl_p2p.p2p_ok ? 1 : 0,
                       st->cu.cuMemcpyDtoDAsync_v2 ? 1 : 0,
                       1,
                       (int64_t)in_h,
                       (int64_t)out_h};
    RtP2pCommOut cout = {0};
    int64_t rc = p2p_as_comm_plan((const uint8_t *)&cin, (int64_t)sizeof(cin), (const uint8_t *)ds, (int64_t)sizeof(ds),
                                  (uint8_t *)&cout, (int64_t)sizeof(cout));
    if (rc < 0) return rt_nccl_comm_plan_fail(rc, "DIST_ALLTOALL_ASYNC", errcode, errbuf, errsz);
    bool do_cast = cout.do_cast != 0;
    ncclDataType_t ndt = (ncclDataType_t)cout.ndt;
    if (do_cast && cout.stage_bytes > 0) {
        if (!rt_nccl_comm_require_bf16_group(st, pg, errcode, errbuf, errsz) ||
            !rt_nccl_comm_ensure_bf16_bufs(st, pg, (size_t)cout.stage_bytes, errcode, errbuf, errsz))
            return false;
    }
    if (!rt_nccl_comm_begin_op(st, pg, ev_slot, errcode, errbuf, errsz)) return false;
    CUstream cs = pg->nccl_comm_stream;
    int W = pg->world_size;
    if (in->numel > 0) {
        CUdeviceptr sb = do_cast ? pg->bf16_send_buf : in->dev_ptr, rb = do_cast ? pg->bf16_recv_buf : out->dev_ptr;
        ncclDataType_t wire_ndt = do_cast ? ncclBfloat16 : ndt;
        size_t elem_sz = do_cast ? 2u : rt_dtype_size(in->dtype);
        int64_t chunk = in->numel / (int64_t)W;
        size_t cbytes = (size_t)chunk * elem_sz;
        if (do_cast && !rt_nccl_comm_launch_cast(st, pg->fn_f32_to_bf16, in->dev_ptr, sb, (uint64_t)in->numel, cs,
                                                 errcode, errbuf, errsz)) {
            rt_nccl_comm_abort_drain(st, pg);
            return false;
        }
        CUresult cr = st->cu.cuMemcpyDtoDAsync_v2(rb + (CUdeviceptr)((size_t)pg->rank * cbytes),
                                                  sb + (CUdeviceptr)((size_t)pg->rank * cbytes), cbytes, cs);
        if (cr != CUDA_SUCCESS) {
            rt_nccl_comm_abort_drain(st, pg);
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "DIST_ALLTOALL_ASYNC local copy failed (%d)",
                                (int)cr);
        }
        if (W > 1) {
            bool ok = (g_nccl_p2p.ncclGroupStart() == ncclSuccess);
            if (ok) {
                for (int p = 0; ok && p < W; ++p) {
                    if (p == pg->rank) continue;
                    const void *sp = (const void *)(uintptr_t)(sb + (CUdeviceptr)((size_t)p * cbytes));
                    void *rp = (void *)(uintptr_t)(rb + (CUdeviceptr)((size_t)p * cbytes));
                    if (g_nccl_p2p.ncclSend(sp, (size_t)chunk, wire_ndt, p, pg->nccl_comm, cs) != ncclSuccess) ok = false;
                    if (ok && g_nccl_p2p.ncclRecv(rp, (size_t)chunk, wire_ndt, p, pg->nccl_comm, cs) != ncclSuccess) ok = false;
                }
                if (g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
            }
            if (!ok) {
                rt_nccl_comm_abort_drain(st, pg);
                return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_NCCL",
                                    "DIST_ALLTOALL_ASYNC NCCL grouped send/recv failed");
            }
        }
        if (do_cast && !rt_nccl_comm_launch_cast(st, pg->fn_bf16_to_f32, rb, out->dev_ptr, (uint64_t)in->numel, cs,
                                                 errcode, errbuf, errsz)) {
            rt_nccl_comm_abort_drain(st, pg);
            return false;
        }
    }
    return rt_nccl_comm_end_op(st, pg, ev_slot, errcode, errbuf, errsz);
}

/* Generic variable-size NCCL AllToAllv on the dedicated async comm stream:
 *   - Enforces CUDA Graph capture safety (dist_reject_capture).
 *   - Uses compute->comm event handoff (nccl_ev_compute_ready) and records nccl_ev_done[ev_slot].
 *   - Performs stream-ordered local self-slice D2D copy and grouped ncclSend/ncclRecv for remote peers.
 *   - Collective contract: callers must ensure pairwise split/dtype symmetry across all ranks. */
static inline bool rt_nccl_comm_alltoallv_async(RtState *st, int pg_id, uint64_t in_h, uint64_t out_h,
                                                int world_size, const int64_t *send_splits, const int64_t *recv_splits,
                                                bool wire_bf16, int ev_slot,
                                                char *errcode, char *errbuf, size_t errsz) {
    if (dist_reject_capture(st, errcode, errbuf, errsz)) return false;
    if (ev_slot < 0 || ev_slot >= RT_NCCL_COMM_EV_SLOTS) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "ev_slot %d out of range [0, %d)", ev_slot, RT_NCCL_COMM_EV_SLOTS);
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg || !rt_nccl_comm_ensure_stream(st, pg, errcode, errbuf, errsz)) return false;
    int W = pg->world_size, r = pg->rank;
    if (!send_splits || !recv_splits || world_size != W || W <= 0 || W > RT_DIST_MAX_WORLD)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                            "DIST_ALLTOALLV_ASYNC invalid world_size=%d or NULL splits", world_size);

    RtSlot *in = rt_lookup_handle(st, in_h), *out = rt_lookup_handle(st, out_h);
    RtP2pA2avIn ain;
    ain.in = (RtP2pCommIn){3,
                           W,
                           r,
                           world_size,
                           ev_slot,
                           wire_bf16 ? 1 : 0,
                           g_nccl_p2p.p2p_ok ? 1 : 0,
                           st->cu.cuMemcpyDtoDAsync_v2 ? 1 : 0,
                           1,
                           (int64_t)in_h,
                           (int64_t)out_h};
    rt_p2p_fill_slot(&ain.slots[0], in);
    rt_p2p_fill_slot(&ain.slots[1], out);
    int64_t spbuf[2 * RT_DIST_MAX_WORLD];
    memcpy(spbuf, send_splits, (size_t)W * sizeof(int64_t));
    memcpy(spbuf + W, recv_splits, (size_t)W * sizeof(int64_t));
    RtP2pA2avOut aout;
    memset(&aout, 0, sizeof(aout));
    int64_t rc =
        p2p_as_comm_a2av_plan((const uint8_t *)&ain, (int64_t)sizeof(ain), (const uint8_t *)spbuf,
                              (int64_t)((size_t)(2 * W) * sizeof(int64_t)), (uint8_t *)&aout, (int64_t)sizeof(aout));
    if (rc < 0) return rt_nccl_comm_plan_fail(rc, "DIST_ALLTOALLV_ASYNC", errcode, errbuf, errsz);
    bool do_cast = aout.out.do_cast != 0, need_p2p = aout.out.need_p2p != 0;
    ncclDataType_t ndt = (ncclDataType_t)aout.out.ndt;
    int64_t send_tot = aout.out.send_tot, recv_tot = aout.out.recv_tot;
    if (do_cast && aout.out.stage_bytes > 0) {
        if (!rt_nccl_comm_require_bf16_group(st, pg, errcode, errbuf, errsz) ||
            !rt_nccl_comm_ensure_bf16_bufs(st, pg, (size_t)(uint64_t)aout.out.stage_bytes, errcode, errbuf, errsz))
            return false;
    }
    if (!rt_nccl_comm_begin_op(st, pg, ev_slot, errcode, errbuf, errsz)) return false;
    CUstream cs = pg->nccl_comm_stream;
    if (send_tot > 0 || recv_tot > 0) {
        CUdeviceptr sb = do_cast ? pg->bf16_send_buf : in->dev_ptr, rb = do_cast ? pg->bf16_recv_buf : out->dev_ptr;
        ncclDataType_t wire_ndt = do_cast ? ncclBfloat16 : ndt;
        size_t elem_sz = do_cast ? 2u : rt_dtype_size(in->dtype);
        if (do_cast && send_tot > 0 &&
            !rt_nccl_comm_launch_cast(st, pg->fn_f32_to_bf16, in->dev_ptr, sb, (uint64_t)send_tot, cs, errcode, errbuf,
                                      errsz)) {
            rt_nccl_comm_abort_drain(st, pg);
            return false;
        }
        if (send_splits[r] > 0) {
            CUresult cr = st->cu.cuMemcpyDtoDAsync_v2(rb + (CUdeviceptr)((size_t)aout.recv_off[r] * elem_sz),
                                                      sb + (CUdeviceptr)((size_t)aout.send_off[r] * elem_sz),
                                                      (size_t)send_splits[r] * elem_sz, cs);
            if (cr != CUDA_SUCCESS) {
                rt_nccl_comm_abort_drain(st, pg);
                return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "DIST_ALLTOALLV_ASYNC local copy failed (%d)",
                                    (int)cr);
            }
        }
        if (need_p2p) {
            bool ok = (g_nccl_p2p.ncclGroupStart() == ncclSuccess);
            if (ok) {
                for (int p = 0; ok && p < W; ++p) {
                    if (p == r) continue;
                    if (send_splits[p] > 0 &&
                        g_nccl_p2p.ncclSend(
                            (const void *)(uintptr_t)(sb + (CUdeviceptr)((size_t)aout.send_off[p] * elem_sz)),
                            (size_t)send_splits[p], wire_ndt, p, pg->nccl_comm, cs) != ncclSuccess)
                        ok = false;
                    if (ok && recv_splits[p] > 0 &&
                        g_nccl_p2p.ncclRecv((void *)(uintptr_t)(rb + (CUdeviceptr)((size_t)aout.recv_off[p] * elem_sz)),
                                            (size_t)recv_splits[p], wire_ndt, p, pg->nccl_comm, cs) != ncclSuccess)
                        ok = false;
                }
                if (g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
            }
            if (!ok) {
                rt_nccl_comm_abort_drain(st, pg);
                return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_NCCL",
                                    "DIST_ALLTOALLV_ASYNC NCCL grouped send/recv failed");
            }
        }
        if (do_cast && recv_tot > 0 &&
            !rt_nccl_comm_launch_cast(st, pg->fn_bf16_to_f32, rb, out->dev_ptr, (uint64_t)recv_tot, cs, errcode, errbuf,
                                      errsz)) {
            rt_nccl_comm_abort_drain(st, pg);
            return false;
        }
    }
    return rt_nccl_comm_end_op(st, pg, ev_slot, errcode, errbuf, errsz);
}

static bool rt_nccl_comm_allreduce_async(RtState *st, int pg_id, const char *op_str,
                                         uint64_t in_h, uint64_t out_h, bool wire_bf16, int ev_slot,
                                         char *errcode, char *errbuf, size_t errsz) {
    if (dist_reject_capture(st, errcode, errbuf, errsz)) return false;
    if (ev_slot < 0 || ev_slot >= RT_NCCL_COMM_EV_SLOTS) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "ev_slot %d out of range [0, %d)", ev_slot, RT_NCCL_COMM_EV_SLOTS);
    int64_t rop_p = p2p_as_parse_redop((const uint8_t *)(op_str ? op_str : ""), op_str ? (int64_t)strlen(op_str) : 0);
    if (rop_p < 0)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "DIST_ALLREDUCE_ASYNC invalid op '%s'", op_str);
    ncclRedOp_t nop = (ncclRedOp_t)(rop_p >> 8);
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg || !rt_nccl_comm_ensure_stream(st, pg, errcode, errbuf, errsz)) return false;
    RtSlot *in = rt_lookup_handle(st, in_h), *out = rt_lookup_handle(st, out_h);
    RtP2pSlotDesc ds[2];
    rt_p2p_fill_slot(&ds[0], in);
    rt_p2p_fill_slot(&ds[1], out);
    RtP2pCommIn cin = {4, pg->world_size, pg->rank,      pg->world_size, ev_slot, wire_bf16 ? 1 : 0, 1, 1,
                       1, (int64_t)in_h,  (int64_t)out_h};
    RtP2pCommOut cout = {0};
    int64_t rc = p2p_as_comm_plan((const uint8_t *)&cin, (int64_t)sizeof(cin), (const uint8_t *)ds, (int64_t)sizeof(ds),
                                  (uint8_t *)&cout, (int64_t)sizeof(cout));
    if (rc < 0) return rt_nccl_comm_plan_fail(rc, "DIST_ALLREDUCE_ASYNC", errcode, errbuf, errsz);
    bool do_cast = cout.do_cast != 0;
    ncclDataType_t ndt = (ncclDataType_t)cout.ndt;
    if (do_cast && cout.stage_bytes > 0) {
        if (!rt_nccl_comm_require_bf16_group(st, pg, errcode, errbuf, errsz) ||
            !rt_nccl_comm_ensure_bf16_bufs(st, pg, (size_t)cout.stage_bytes, errcode, errbuf, errsz))
            return false;
    }
    if (!rt_nccl_comm_begin_op(st, pg, ev_slot, errcode, errbuf, errsz)) return false;
    CUstream cs = pg->nccl_comm_stream;
    if (in->numel > 0) {
        CUdeviceptr sb = do_cast ? pg->bf16_send_buf : in->dev_ptr, rb = do_cast ? pg->bf16_recv_buf : out->dev_ptr;
        ncclDataType_t wire_ndt = do_cast ? ncclBfloat16 : ndt;
        if (do_cast && !rt_nccl_comm_launch_cast(st, pg->fn_f32_to_bf16, in->dev_ptr, sb, (uint64_t)in->numel, cs,
                                                 errcode, errbuf, errsz)) {
            rt_nccl_comm_abort_drain(st, pg);
            return false;
        }
        if (pg->world_size == 1) {
            if (sb != rb) {
                size_t nbytes = do_cast ? (size_t)in->numel * 2u : in->nbytes;
                CUresult cr = CUDA_SUCCESS;
                if (st->cu.cuMemcpyDtoDAsync_v2)
                    cr = st->cu.cuMemcpyDtoDAsync_v2(rb, sb, nbytes, cs);
                else if (st->cu.cuMemcpyDtoD_v2) {
                    int64_t cap = pg->timeout_ms > 0 ? (int64_t)pg->timeout_ms : 30000;
                    if (!rt_nccl_comm_drain_bounded(st, pg, cap, true, errcode, errbuf, errsz)) return false;
                    cr = st->cu.cuMemcpyDtoD_v2(rb, sb, nbytes);
                } else {
                    rt_nccl_comm_abort_drain(st, pg);
                    return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA",
                                        "DIST_ALLREDUCE_ASYNC requires cuMemcpyDtoDAsync_v2");
                }
                if (cr != CUDA_SUCCESS) {
                    rt_nccl_comm_abort_drain(st, pg);
                    return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "DIST_ALLREDUCE_ASYNC W=1 copy failed (%d)",
                                        (int)cr);
                }
            }
        } else {
            ncclResult_t nr = g_nccl.ncclAllReduce((const void *)(uintptr_t)sb, (void *)(uintptr_t)rb,
                                                   (size_t)in->numel, wire_ndt, nop, pg->nccl_comm, cs);
            if (nr != ncclSuccess) {
                rt_nccl_comm_abort_drain(st, pg);
                return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_NCCL",
                                    "DIST_ALLREDUCE_ASYNC ncclAllReduce failed (%d)", (int)nr);
            }
        }
        if (do_cast && !rt_nccl_comm_launch_cast(st, pg->fn_bf16_to_f32, rb, out->dev_ptr, (uint64_t)in->numel, cs,
                                                 errcode, errbuf, errsz)) {
            rt_nccl_comm_abort_drain(st, pg);
            return false;
        }
    }
    return rt_nccl_comm_end_op(st, pg, ev_slot, errcode, errbuf, errsz);
}

/* -------------------------------------------------------------------------
 * Wire dispatch (0 = not a P2P verb, 1 = OK with payload, -1 = error)
 * ------------------------------------------------------------------------- */

RT_NOINLINE static int rt_nccl_p2p_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                    char *payload, size_t payload_sz,
                                    char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "DIST_", 5) != 0) return 0;
    payload[0] = '\0';
    int pg_id = 0;
    int64_t seq = 0;
    uint64_t out_h = 0;
    if (strcmp(verb, "DIST_SEND") == 0) {
        int peer = 0;
        uint64_t in_h = 0;
        if (ntoks != 7 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_i64(toks[4], &seq) ||
            !rt_parse_int(toks[5], &peer) || !rt_parse_u64(toks[6], &in_h) || peer < 0) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DIST_SEND expects pg seq peer in_h"); return -1;
        }
        if (!rt_nccl_sendrecv(st, pg_id, peer, in_h, -1, DT_F32, 0, &out_h, errcode, errbuf, errsz)) return -1;
        snprintf(payload, payload_sz, "0");
        return 1;
    }
    if (strcmp(verb, "DIST_RECV") == 0) {
        int peer = 0;
        int64_t numel = 0;
        RtDtype dt;
        if (ntoks != 8 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_i64(toks[4], &seq) ||
            !rt_parse_int(toks[5], &peer) || !rt_parse_dtype(toks[6], &dt) ||
            !rt_parse_i64(toks[7], &numel) || peer < 0) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DIST_RECV expects pg seq peer dtype numel"); return -1;
        }
        if (!rt_nccl_sendrecv(st, pg_id, -1, 0, peer, dt, numel, &out_h, errcode, errbuf, errsz)) return -1;
        snprintf(payload, payload_sz, "%" PRIu64, out_h);
        return 1;
    }
    if (strcmp(verb, "DIST_SENDRECV") == 0) {
        int sp = 0, rp = 0;
        uint64_t in_h = 0;
        int64_t numel = 0;
        RtDtype dt;
        if (ntoks != 10 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_i64(toks[4], &seq) ||
            !rt_parse_int(toks[5], &sp) || !rt_parse_u64(toks[6], &in_h) ||
            !rt_parse_int(toks[7], &rp) || !rt_parse_dtype(toks[8], &dt) ||
            !rt_parse_i64(toks[9], &numel)) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DIST_SENDRECV expects pg seq send_peer in_h recv_peer dtype numel"); return -1;
        }
        if (!rt_nccl_sendrecv(st, pg_id, sp, in_h, rp, dt, numel, &out_h, errcode, errbuf, errsz)) return -1;
        snprintf(payload, payload_sz, "%" PRIu64, out_h);
        return 1;
    }
    if (strcmp(verb, "DIST_ALLTOALL") == 0) {
        uint64_t in_h = 0, dst_h = 0;
        if ((ntoks != 6 && ntoks != 7) || !rt_parse_int(toks[3], &pg_id) || !rt_parse_i64(toks[4], &seq) ||
            !rt_parse_u64(toks[5], &in_h) || (ntoks == 7 && (!rt_parse_u64(toks[6], &dst_h) || dst_h == 0))) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DIST_ALLTOALL expects pg seq in_h [dst_h]"); return -1;
        }
        if (!rt_nccl_alltoall(st, pg_id, seq, in_h, dst_h, &out_h, errcode, errbuf, errsz)) return -1;
        snprintf(payload, payload_sz, "%" PRIu64, out_h);
        return 1;
    }
    if (strcmp(verb, "DIST_SPLIT") == 0) {
        int new_id = 0, color = 0, key = 0, sub_rank = -1, sub_world = 0;
        if (ntoks != 7 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_int(toks[4], &new_id) ||
            !rt_parse_int(toks[5], &color) || !rt_parse_int(toks[6], &key)) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DIST_SPLIT expects parent_pg new_pg color key"); return -1;
        }
        if (!rt_nccl_split(st, pg_id, new_id, color, key, &sub_rank, &sub_world, errcode, errbuf, errsz)) {
            return -1;
        }
        snprintf(payload, payload_sz, "%d %d %d", sub_rank >= 0 ? new_id : -1, sub_rank, sub_world);
        return 1;
    }
    if (strcmp(verb, "DIST_P2P_AR_INIT") == 0) {
        uint64_t max_b = 0;
        if ((ntoks != 4 && ntoks != 5) || !rt_parse_int(toks[3], &pg_id) ||
            (ntoks == 5 && !rt_parse_u64(toks[4], &max_b))) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DIST_P2P_AR_INIT expects pg [max_bytes]"); return -1;
        }
        return rt_p2p_ar_init(st, pg_id, (size_t)max_b, payload, payload_sz, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "DIST_P2P_AR_INFO") == 0) {
        if (ntoks != 4 || !rt_parse_int(toks[3], &pg_id)) { rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DIST_P2P_AR_INFO expects pg"); return -1; }
        if (!rt_dist_group_live(pg_id)) { rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid or inactive pg_id %d", pg_id); return -1; }
        const RtDistGroup *pg = &g_dist_groups[pg_id];
        uint32_t tmo_hit = g_nccl_p2p.ctrl_host[pg_id] ? __atomic_load_n(&g_nccl_p2p.ctrl_host[pg_id][1], __ATOMIC_ACQUIRE) : 0u;
        uint32_t stale_hit = g_nccl_p2p.ctrl_host[pg_id] ? __atomic_load_n(&g_nccl_p2p.ctrl_host[pg_id][2], __ATOMIC_ACQUIRE) : 0u;
        snprintf(payload, payload_sz, "p2p=%d mode=%s world=%d rank=%d max_bytes=%zu ctas=%u timeout_hit=%u stale_replays=%u",
                 pg->p2p_ar_ready ? 1 : 0, pg->p2p_ar_ready ? (pg->p2p_is_shm ? "shm" : "ipc") : "none",
                 pg->world_size, pg->rank, pg->p2p_max_bytes, RT_P2P_AR_CTAS, tmo_hit, stale_hit);
        return 1;
    }
    if (strcmp(verb, "DIST_P2P_ALLREDUCE") == 0) {
        uint64_t in_h = 0, dst_h = 0;
        if (ntoks != 7 || !rt_parse_int(toks[3], &pg_id) ||
            !rt_parse_u64(toks[4], &in_h) || !rt_parse_u64(toks[5], &dst_h)) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DIST_P2P_ALLREDUCE expects pg in_h out_h op"); return -1;
        }
        return rt_p2p_allreduce_stream(st, pg_id, in_h, dst_h, toks[6], payload, payload_sz,
                                       errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "DIST_P2P_AR_FREE") == 0) {
        if (ntoks != 4 || !rt_parse_int(toks[3], &pg_id)) { rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DIST_P2P_AR_FREE expects pg"); return -1; }
        if (dist_reject_capture(st, errcode, errbuf, errsz)) return -1;
        RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
        if (!pg) return -1;
        if (!rt_p2p_ar_free_group(st, pg, true, 0, errcode, errbuf, errsz)) {
            return -1;
        }
        snprintf(payload, payload_sz, "0");
        return 1;
    }
    if (strcmp(verb, "DIST_FAULT") == 0) {
        int kind = RT_DIST_FAULT_NONE, frank = -1;
        if (ntoks != 4 || !rt_dist_fault_parse(toks[3], &kind, &frank)) { rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DIST_FAULT expects valid fault spec"); return -1; }
        g_dist_fault.armed_kind = kind;
        g_dist_fault.armed_rank = frank;
        snprintf(payload, payload_sz, "armed=%s", toks[3]);
        return 1;
    }
    if (strcmp(verb, "DIST_COMM_STREAM_INIT") == 0) {
        if (ntoks != 4 || !rt_parse_int(toks[3], &pg_id)) { rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DIST_COMM_STREAM_INIT expects pg"); return -1; }
        if (dist_reject_capture(st, errcode, errbuf, errsz)) return -1;
        RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
        if (!pg) return -1;
        if (!rt_nccl_comm_ensure_stream(st, pg, errcode, errbuf, errsz)) return -1;
        bool bf16_ok = (!pg->is_nccl || (pg->ptx_group_caps & RT_DIST_CAP_BF16_CAST) != 0u);
        if (bf16_ok) {
            char ec[32], eb[128];
            bf16_ok = rt_nccl_comm_ensure_bf16_mod(st, pg, ec, eb, sizeof(eb));
        }
        snprintf(payload, payload_sz, "ready=1 bf16=%d", bf16_ok ? 1 : 0);
        return 1;
    }
    if (strcmp(verb, "DIST_ALLTOALL_ASYNC") == 0) {
        uint64_t in_h = 0, dst_h = 0;
        bool wire_bf16 = false;
        int ev_slot = 0;
        if ((ntoks < 6 || ntoks > 8) || !rt_parse_int(toks[3], &pg_id) ||
            !rt_parse_u64(toks[4], &in_h) || !rt_parse_u64(toks[5], &dst_h)) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DIST_ALLTOALL_ASYNC expects pg in_h out_h [wire_prec] [ev_slot]"); return -1;
        }
        if (ntoks >= 7 && !rt_nccl_comm_parse_wire_prec(toks[6], &wire_bf16, errcode, errbuf, errsz)) return -1;
        if (ntoks == 8 && !rt_parse_int(toks[7], &ev_slot)) { rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DIST_ALLTOALL_ASYNC invalid ev_slot"); return -1; }
        if (!rt_nccl_comm_alltoall_async(st, pg_id, in_h, dst_h, wire_bf16, ev_slot, errcode, errbuf, errsz)) return -1;
        snprintf(payload, payload_sz, "0");
        return 1;
    }
    if (strcmp(verb, "DIST_ALLREDUCE_ASYNC") == 0) {
        uint64_t in_h = 0, dst_h = 0;
        bool wire_bf16 = false;
        int ev_slot = 0;
        if ((ntoks < 7 || ntoks > 9) || !rt_parse_int(toks[3], &pg_id) ||
            !rt_parse_u64(toks[5], &in_h) || !rt_parse_u64(toks[6], &dst_h)) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DIST_ALLREDUCE_ASYNC expects pg op in_h out_h [wire_prec] [ev_slot]"); return -1;
        }
        if (ntoks >= 8 && !rt_nccl_comm_parse_wire_prec(toks[7], &wire_bf16, errcode, errbuf, errsz)) return -1;
        if (ntoks == 9 && !rt_parse_int(toks[8], &ev_slot)) { rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DIST_ALLREDUCE_ASYNC invalid ev_slot"); return -1; }
        if (!rt_nccl_comm_allreduce_async(st, pg_id, toks[4], in_h, dst_h, wire_bf16, ev_slot,
                                          errcode, errbuf, errsz)) {
            return -1;
        }
        snprintf(payload, payload_sz, "0");
        return 1;
    }
    if (strcmp(verb, "DIST_COMM_WAIT") == 0) {
        int ev_slot = 0;
        if ((ntoks != 4 && ntoks != 5) || !rt_parse_int(toks[3], &pg_id) ||
            (ntoks == 5 && !rt_parse_int(toks[4], &ev_slot))) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DIST_COMM_WAIT expects pg [ev_slot]"); return -1;
        }
        if (!rt_nccl_comm_wait(st, pg_id, ev_slot, errcode, errbuf, errsz)) return -1;
        snprintf(payload, payload_sz, "0");
        return 1;
    }
    if (strcmp(verb, "DIST_COMM_SYNC") == 0) {
        if (ntoks != 4 || !rt_parse_int(toks[3], &pg_id)) { rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DIST_COMM_SYNC expects pg"); return -1; }
        if (!rt_nccl_comm_sync(st, pg_id, errcode, errbuf, errsz)) return -1;
        snprintf(payload, payload_sz, "0");
        return 1;
    }
    if (strcmp(verb, "DIST_PG_INFO") == 0) {
        if (ntoks != 4 || !rt_parse_int(toks[3], &pg_id)) { rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DIST_PG_INFO expects pg"); return -1; }
        if (!rt_dist_group_live(pg_id)) { rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid or inactive pg_id %d", pg_id); return -1; }
        const RtDistGroup *pg = &g_dist_groups[pg_id];
        rt_nccl_p2p_resolve(st);
        int live = 0;
        for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) live += rt_dist_group_live(i) ? 1 : 0;
        char osb[320] = {0};
        rt_os_pg_info(st, pg, osb, sizeof(osb));
        snprintf(payload, payload_sz, "rank=%d world=%d backend=%s aborted=%d nccl_version=%d p2p=%d live_groups=%d"
                 " comm_stream=%d graph_ok=%u%s", pg->rank, pg->world_size, pg->is_nccl ? "nccl" : "tcp",
                 pg->aborted ? 1 : 0, g_nccl_p2p.version, g_nccl_p2p.p2p_ok ? 1 : 0, live,
                 pg->nccl_comm_stream ? 1 : 0, pg->fx_graph_ok, osb);
        return 1;
    }
    return 0;
}

#endif /* ALIEN_ML_RT_NCCL_P2P_H */

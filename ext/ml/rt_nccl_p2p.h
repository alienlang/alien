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
_Static_assert(sizeof(RtP2pSlotDesc) == 64 && offsetof(RtP2pSlotDesc, ptr) == 0 &&
                   offsetof(RtP2pSlotDesc, numel) == 8 && offsetof(RtP2pSlotDesc, nbytes) == 16 &&
                   offsetof(RtP2pSlotDesc, dtype) == 24 && offsetof(RtP2pSlotDesc, is_cuda) == 32 &&
                   offsetof(RtP2pSlotDesc, flags) == 40 && offsetof(RtP2pSlotDesc, present) == 48 &&
                   offsetof(RtP2pSlotDesc, slot_id) == 56,
               "RtP2pSlotDesc layout");
typedef struct {
    int64_t nm, sub_rank, leader_rank, bad_peer;
    int32_t members[RT_DIST_MAX_WORLD];
    int32_t tmp[RT_DIST_MAX_WORLD];
} RtP2pSplitBuf;
_Static_assert(sizeof(RtP2pSplitBuf) == 2080 && offsetof(RtP2pSplitBuf, nm) == 0 &&
                   offsetof(RtP2pSplitBuf, sub_rank) == 8 && offsetof(RtP2pSplitBuf, leader_rank) == 16 &&
                   offsetof(RtP2pSplitBuf, bad_peer) == 24 && offsetof(RtP2pSplitBuf, members) == 32 &&
                   offsetof(RtP2pSplitBuf, tmp) == 1056,
               "RtP2pSplitBuf layout");
typedef struct {
    int64_t total, uniform, bad_rank;
} RtP2pAgOut;
_Static_assert(sizeof(RtP2pAgOut) == 24 && offsetof(RtP2pAgOut, total) == 0 && offsetof(RtP2pAgOut, uniform) == 8 &&
                   offsetof(RtP2pAgOut, bad_rank) == 16,
               "RtP2pAgOut layout");
typedef struct {
    int64_t req_max_bytes, cta_stride, sender_stride, total_bytes, shm_bytes;
} RtP2pArGeom;
_Static_assert(sizeof(RtP2pArGeom) == 40 && offsetof(RtP2pArGeom, req_max_bytes) == 0 &&
                   offsetof(RtP2pArGeom, cta_stride) == 8 && offsetof(RtP2pArGeom, sender_stride) == 16 &&
                   offsetof(RtP2pArGeom, total_bytes) == 24 && offsetof(RtP2pArGeom, shm_bytes) == 32,
               "RtP2pArGeom layout");
typedef struct {
    int64_t all_api_ok, all_already_ready, err_code, err_rank;
    int32_t all_devs[RT_DIST_MAX_WORLD];
} RtP2pArAgreeBuf;
_Static_assert(sizeof(RtP2pArAgreeBuf) == 1056 && offsetof(RtP2pArAgreeBuf, all_api_ok) == 0 &&
                   offsetof(RtP2pArAgreeBuf, all_already_ready) == 8 && offsetof(RtP2pArAgreeBuf, err_code) == 16 &&
                   offsetof(RtP2pArAgreeBuf, err_rank) == 24 && offsetof(RtP2pArAgreeBuf, all_devs) == 32,
               "RtP2pArAgreeBuf layout");
typedef struct {
    int64_t all_topo_ok, all_nvlink, use_shm, pad0;
} RtP2pArTopoOut;
_Static_assert(sizeof(RtP2pArTopoOut) == 32 && offsetof(RtP2pArTopoOut, all_topo_ok) == 0 &&
                   offsetof(RtP2pArTopoOut, all_nvlink) == 8 && offsetof(RtP2pArTopoOut, use_shm) == 16 &&
                   offsetof(RtP2pArTopoOut, pad0) == 24,
               "RtP2pArTopoOut layout");
typedef struct {
    int64_t p2p_ready, is_shm, world, rank, dtype, red_op, in_cuda, numel, nbytes, max_bytes;
} RtP2pArPlanIn;
_Static_assert(sizeof(RtP2pArPlanIn) == 80 && offsetof(RtP2pArPlanIn, p2p_ready) == 0 &&
                   offsetof(RtP2pArPlanIn, is_shm) == 8 && offsetof(RtP2pArPlanIn, world) == 16 &&
                   offsetof(RtP2pArPlanIn, rank) == 24 && offsetof(RtP2pArPlanIn, dtype) == 32 &&
                   offsetof(RtP2pArPlanIn, red_op) == 40 && offsetof(RtP2pArPlanIn, in_cuda) == 48 &&
                   offsetof(RtP2pArPlanIn, numel) == 56 && offsetof(RtP2pArPlanIn, nbytes) == 64 &&
                   offsetof(RtP2pArPlanIn, max_bytes) == 72,
               "RtP2pArPlanIn layout");
typedef struct {
    int64_t is_shm, world, dtype, red_op, numel, nbytes, cta_stride, in_ptr, out_ptr;
} RtP2pArLaunchIn;
_Static_assert(sizeof(RtP2pArLaunchIn) == 72 && offsetof(RtP2pArLaunchIn, is_shm) == 0 &&
                   offsetof(RtP2pArLaunchIn, world) == 8 && offsetof(RtP2pArLaunchIn, dtype) == 16 &&
                   offsetof(RtP2pArLaunchIn, red_op) == 24 && offsetof(RtP2pArLaunchIn, numel) == 32 &&
                   offsetof(RtP2pArLaunchIn, nbytes) == 40 && offsetof(RtP2pArLaunchIn, cta_stride) == 48 &&
                   offsetof(RtP2pArLaunchIn, in_ptr) == 56 && offsetof(RtP2pArLaunchIn, out_ptr) == 64,
               "RtP2pArLaunchIn layout");
typedef struct {
    int64_t fn_id, nctas, nthreads, cshift, nv_or_n, is_generic;
} RtP2pArLaunchOut;
_Static_assert(sizeof(RtP2pArLaunchOut) == 48 && offsetof(RtP2pArLaunchOut, fn_id) == 0 &&
                   offsetof(RtP2pArLaunchOut, nctas) == 8 && offsetof(RtP2pArLaunchOut, nthreads) == 16 &&
                   offsetof(RtP2pArLaunchOut, cshift) == 24 && offsetof(RtP2pArLaunchOut, nv_or_n) == 32 &&
                   offsetof(RtP2pArLaunchOut, is_generic) == 40,
               "RtP2pArLaunchOut layout");
typedef struct {
    int64_t kind, world, rank, arg_world, ev_slot, wire_bf16, p2p_ok, has_d2d_async, st_is_cuda, in_h, out_h;
} RtP2pCommIn;
_Static_assert(sizeof(RtP2pCommIn) == 88 && offsetof(RtP2pCommIn, kind) == 0 && offsetof(RtP2pCommIn, world) == 8 &&
                   offsetof(RtP2pCommIn, rank) == 16 && offsetof(RtP2pCommIn, arg_world) == 24 &&
                   offsetof(RtP2pCommIn, ev_slot) == 32 && offsetof(RtP2pCommIn, wire_bf16) == 40 &&
                   offsetof(RtP2pCommIn, p2p_ok) == 48 && offsetof(RtP2pCommIn, has_d2d_async) == 56 &&
                   offsetof(RtP2pCommIn, st_is_cuda) == 64 && offsetof(RtP2pCommIn, in_h) == 72 &&
                   offsetof(RtP2pCommIn, out_h) == 80,
               "RtP2pCommIn layout");
typedef struct {
    int64_t err_code, err_aux, ndt, do_cast, need_p2p, send_tot, recv_tot, stage_bytes;
} RtP2pCommOut;
_Static_assert(sizeof(RtP2pCommOut) == 64 && offsetof(RtP2pCommOut, err_code) == 0 &&
                   offsetof(RtP2pCommOut, err_aux) == 8 && offsetof(RtP2pCommOut, ndt) == 16 &&
                   offsetof(RtP2pCommOut, do_cast) == 24 && offsetof(RtP2pCommOut, need_p2p) == 32 &&
                   offsetof(RtP2pCommOut, send_tot) == 40 && offsetof(RtP2pCommOut, recv_tot) == 48 &&
                   offsetof(RtP2pCommOut, stage_bytes) == 56,
               "RtP2pCommOut layout");
typedef struct {
    RtP2pCommIn in;
    RtP2pSlotDesc slots[2];
} RtP2pA2avIn;
_Static_assert(sizeof(RtP2pA2avIn) == 216 && offsetof(RtP2pA2avIn, in) == 0 && offsetof(RtP2pA2avIn, slots) == 88,
               "RtP2pA2avIn layout");
typedef struct {
    RtP2pCommOut out;
    int64_t send_off[RT_DIST_MAX_WORLD];
    int64_t recv_off[RT_DIST_MAX_WORLD];
} RtP2pA2avOut;
_Static_assert(sizeof(RtP2pA2avOut) == 4160 && offsetof(RtP2pA2avOut, out) == 0 &&
                   offsetof(RtP2pA2avOut, send_off) == 64 && offsetof(RtP2pA2avOut, recv_off) == 2112,
               "RtP2pA2avOut layout");

#ifndef ALIEN_ML_HAVE_W8D_NCCL_TP_EP_LEAVES
#error "rt_nccl_p2p.h requires -DALIEN_ML_HAVE_W8D_NCCL_TP_EP_LEAVES + rt_w8d_nccl_tp_ep_leaves_a.o"
#endif

#ifndef ALIEN_ML_RT_W8D_SPAN_DEFINED
#define ALIEN_ML_RT_W8D_SPAN_DEFINED 1
typedef struct {
    uint32_t off, slen;
} RtW8dSpan;
_Static_assert(sizeof(RtW8dSpan) == 8 && offsetof(RtW8dSpan, off) == 0 && offsetof(RtW8dSpan, slen) == 4,
               "RtW8dSpan layout");
#endif

typedef struct {
    int64_t vid, pg_id, seq, a0, a1, a2, h0, h1, aux0, aux1, ntoks, err_code;
} RtW8dP2pReq;
typedef struct {
    int64_t flags, timeout_ms;
    uint64_t last_stream, order_ev, shm_host, shm_bytes, self_ptr;
    int64_t n_peers;
    uint64_t peers[RT_P2P_AR_MAX_WORLD];
} RtW8dP2pTear;
typedef struct {
    uint64_t p2p_mod, bf16_cast_mod, dev_gen[RT_MAX_DIST_GROUPS], ctrl_host[RT_MAX_DIST_GROUPS];
    int64_t n_dev, n_ctrl;
} RtW8dP2pUnload;
typedef struct {
    uint64_t bf16_send, bf16_recv, ev_ready, comm_stream;
    int64_t had_stream, aborted, timeout_ms, n_done;
    uint64_t ev_done[RT_NCCL_COMM_EV_SLOTS];
} RtW8dP2pCommFree;
typedef struct {
    int64_t peer;
    uint64_t send_ptr;
    int64_t send_cnt;
    uint64_t recv_ptr;
    int64_t recv_cnt;
} RtW8dP2pXfer;

_Static_assert(sizeof(RtW8dP2pReq) == 96 && offsetof(RtW8dP2pReq, vid) == 0 && offsetof(RtW8dP2pReq, pg_id) == 8 &&
                   offsetof(RtW8dP2pReq, seq) == 16 && offsetof(RtW8dP2pReq, a0) == 24 &&
                   offsetof(RtW8dP2pReq, a1) == 32 && offsetof(RtW8dP2pReq, a2) == 40 &&
                   offsetof(RtW8dP2pReq, h0) == 48 && offsetof(RtW8dP2pReq, h1) == 56 &&
                   offsetof(RtW8dP2pReq, aux0) == 64 && offsetof(RtW8dP2pReq, aux1) == 72 &&
                   offsetof(RtW8dP2pReq, ntoks) == 80 && offsetof(RtW8dP2pReq, err_code) == 88 &&
                   sizeof(RtW8dP2pTear) == 128 && offsetof(RtW8dP2pTear, flags) == 0 &&
                   offsetof(RtW8dP2pTear, timeout_ms) == 8 && offsetof(RtW8dP2pTear, last_stream) == 16 &&
                   offsetof(RtW8dP2pTear, order_ev) == 24 && offsetof(RtW8dP2pTear, shm_host) == 32 &&
                   offsetof(RtW8dP2pTear, shm_bytes) == 40 && offsetof(RtW8dP2pTear, self_ptr) == 48 &&
                   offsetof(RtW8dP2pTear, n_peers) == 56 && offsetof(RtW8dP2pTear, peers) == 64 &&
                   sizeof(RtW8dP2pUnload) == 288 && offsetof(RtW8dP2pUnload, p2p_mod) == 0 &&
                   offsetof(RtW8dP2pUnload, bf16_cast_mod) == 8 && offsetof(RtW8dP2pUnload, dev_gen) == 16 &&
                   offsetof(RtW8dP2pUnload, ctrl_host) == 144 && offsetof(RtW8dP2pUnload, n_dev) == 272 &&
                   offsetof(RtW8dP2pUnload, n_ctrl) == 280 && sizeof(RtW8dP2pCommFree) == 128 &&
                   offsetof(RtW8dP2pCommFree, bf16_send) == 0 && offsetof(RtW8dP2pCommFree, bf16_recv) == 8 &&
                   offsetof(RtW8dP2pCommFree, ev_ready) == 16 && offsetof(RtW8dP2pCommFree, comm_stream) == 24 &&
                   offsetof(RtW8dP2pCommFree, had_stream) == 32 && offsetof(RtW8dP2pCommFree, aborted) == 40 &&
                   offsetof(RtW8dP2pCommFree, timeout_ms) == 48 && offsetof(RtW8dP2pCommFree, n_done) == 56 &&
                   offsetof(RtW8dP2pCommFree, ev_done) == 64 && sizeof(RtW8dP2pXfer) == 40 &&
                   offsetof(RtW8dP2pXfer, peer) == 0 && offsetof(RtW8dP2pXfer, send_ptr) == 8 &&
                   offsetof(RtW8dP2pXfer, send_cnt) == 16 && offsetof(RtW8dP2pXfer, recv_ptr) == 24 &&
                   offsetof(RtW8dP2pXfer, recv_cnt) == 32,
               "W8D P2P flat struct layout mismatch");
_Static_assert(sizeof(RtDistGroup) == 1600 && sizeof(g_dist_groups) == 25600 && offsetof(RtDistGroup, active) == 0 &&
                   offsetof(RtDistGroup, aborted) == 1 && offsetof(RtDistGroup, is_nccl) == 2 &&
                   offsetof(RtDistGroup, pg_id) == 4 && offsetof(RtDistGroup, rank) == 8 &&
                   offsetof(RtDistGroup, world_size) == 12 && offsetof(RtDistGroup, timeout_ms) == 16 &&
                   offsetof(RtDistGroup, auth_token) == 20 && sizeof(((RtDistGroup *)0)->auth_token) == 128 &&
                   offsetof(RtDistGroup, send_fd) == 148 && offsetof(RtDistGroup, recv_fd) == 152 &&
                   offsetof(RtDistGroup, nccl_comm) == 160 && offsetof(RtDistGroup, p2p_ar_ready) == 168 &&
                   offsetof(RtDistGroup, p2p_is_shm) == 169 && offsetof(RtDistGroup, p2p_all_nvlink) == 170 &&
                   offsetof(RtDistGroup, p2p_gen) == 172 && offsetof(RtDistGroup, p2p_max_bytes) == 176 &&
                   offsetof(RtDistGroup, p2p_slot_stride) == 184 && offsetof(RtDistGroup, p2p_cta_stride) == 192 &&
                   offsetof(RtDistGroup, p2p_self_ptr) == 200 && offsetof(RtDistGroup, p2p_peer_ptrs) == 208 &&
                   offsetof(RtDistGroup, p2p_shm_host) == 272 && offsetof(RtDistGroup, p2p_shm_bytes) == 280 &&
                   offsetof(RtDistGroup, p2p_last_stream) == 288 && offsetof(RtDistGroup, p2p_has_last_stream) == 296 &&
                   offsetof(RtDistGroup, p2p_order_ev) == 304 && offsetof(RtDistGroup, owner) == 376 &&
                   offsetof(RtDistGroup, nccl_comm_stream) == 416 &&
                   offsetof(RtDistGroup, nccl_ev_compute_ready) == 424 && offsetof(RtDistGroup, nccl_ev_done) == 432 &&
                   offsetof(RtDistGroup, nccl_ev_done_recorded) == 496 &&
                   offsetof(RtDistGroup, nccl_last_done_slot_plus1) == 504 &&
                   offsetof(RtDistGroup, nccl_compute_waited) == 508 && offsetof(RtDistGroup, nccl_waited_mask) == 509 &&
                   offsetof(RtDistGroup, nccl_waited_streams) == 512 &&
                   sizeof(((RtDistGroup *)0)->nccl_waited_streams[0]) == 128 &&
                   offsetof(RtDistGroup, nccl_waited_nstreams) == 1536 &&
                   offsetof(RtDistGroup, bf16_send_buf) == 1544 && offsetof(RtDistGroup, bf16_send_cap) == 1552 &&
                   offsetof(RtDistGroup, bf16_recv_buf) == 1560 && offsetof(RtDistGroup, bf16_recv_cap) == 1568 &&
                   offsetof(RtDistGroup, fn_f32_to_bf16) == 1576 && offsetof(RtDistGroup, fn_bf16_to_f32) == 1584 &&
                   offsetof(RtDistGroup, ptx_group_caps) == 1592 && RT_MAX_DIST_GROUPS == 16 &&
                   RT_DIST_MAX_WORLD == 256 && RT_P2P_AR_MAX_WORLD == 8 && RT_P2P_AR_CTAS == 8u &&
                   RT_NCCL_COMM_EV_SLOTS == 8 && RT_CUDA_ERROR_NOT_READY == 600 && DT_F32 == 0 && DT_F64 == 1 &&
                   DT_I32 == 2 && DT_U32 == 3 && DT_I64 == 4 && DT_U64 == 5 && DT_BOOL == 6 && DT_F16 == 7 &&
                   DT_BF16 == 8 && DT_U8 == 9 && ncclUint8 == 1 && ncclInt32 == 2 && ncclUint32 == 3 &&
                   ncclInt64 == 4 && ncclUint64 == 5 && ncclFloat16 == 6 && ncclFloat32 == 7 && ncclFloat64 == 8 &&
                   ncclBfloat16 == 9,
               "W8D RtDistGroup layout and constants mismatch");

extern int64_t w8d_p2p_parse_dispatch(const uint8_t *flat, int64_t flen, const uint8_t *spans, int64_t slen,
                                      uint8_t *req, int64_t rlen);
extern int64_t w8d_p2p_poll_step(int64_t cu_res, int64_t elapsed, int64_t timeout, int64_t it, int64_t mode);
extern int64_t w8d_p2p_clear_cuda_syms(uint8_t *api, int64_t alen);
extern int64_t w8d_p2p_clear_last_stream(uint8_t *groups, int64_t glen, int64_t owner_ptr, int64_t stream_ptr);
extern int64_t w8d_p2p_order_before_graph(const uint8_t *groups, int64_t glen, int64_t owner_ptr, int64_t stream_ptr,
                                          uint8_t *out_evs, int64_t elen);
extern int64_t w8d_p2p_ar_collect_teardown(uint8_t *pg, int64_t plen, int64_t phase_flags, uint8_t *out, int64_t olen);
extern int64_t w8d_p2p_unload_collect(uint8_t *api, int64_t alen, uint8_t *out, int64_t olen);
extern int64_t w8d_p2p_ar_commit_group(uint8_t *pg, int64_t plen, const uint8_t *cfg, int64_t clen,
                                       const uint8_t *peers, int64_t prlen);
extern int64_t w8d_p2p_ar_pack_params(const uint8_t *pg, int64_t plen, const uint8_t *lo, int64_t lolen,
                                      const uint8_t *meta, int64_t mlen, uint8_t *out_args, int64_t olen);
extern int64_t w8d_p2p_ar_stream_plan(const uint8_t *pg, int64_t plen, const uint8_t *slots, int64_t slen,
                                      uint8_t *out, int64_t olen);
extern int64_t w8d_p2p_comm_collect_free(uint8_t *pg, int64_t plen, int64_t phase, uint8_t *out, int64_t olen);
extern int64_t w8d_p2p_comm_sync_plan(const uint8_t *groups, int64_t glen, int64_t owner_ptr, int64_t cur_stream,
                                      int64_t flags, uint8_t *out, int64_t olen);
extern int64_t w8d_p2p_build_a2a_ops(const uint8_t *meta, int64_t mlen, const uint8_t *splits_offs, int64_t solen,
                                     uint8_t *out, int64_t olen);
extern int64_t w8d_p2p_split_init_group(uint8_t *dst_pg, int64_t dlen, const uint8_t *src_pg, int64_t slen,
                                        const uint8_t *meta, int64_t mlen);
extern int64_t w8d_p2p_fmt_info(int64_t kind, const uint8_t *args, int64_t alen, const uint8_t *extra, int64_t elen,
                                uint8_t *out, int64_t olen);
extern int64_t w8d_p2p_comm_slot_ctrl(uint8_t *pg, int64_t plen, int64_t slot, int64_t mode);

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
    /* Cached PTX 7.0 direct P2P & Zero-Copy SHM one-shot AllReduce module & entrypoints (0..5 SHM, 6..11 IPC). */
    CUmodule p2p_mod;
    CUfunction ar_fns[12];
    /* Cached PTX 7.0 BF16 wire-compression cast module & entrypoints */
    CUmodule bf16_cast_mod;
    CUfunction fn_f32_to_bf16;
    CUfunction fn_bf16_to_f32;
} RtNcclP2pApi;

static RtNcclP2pApi g_nccl_p2p;
_Static_assert(sizeof(RtNcclP2pApi) == 728 && offsetof(RtNcclP2pApi, cu_tried) == 72 &&
                   offsetof(RtNcclP2pApi, cu_dl_handle) == 80 && offsetof(RtNcclP2pApi, ctrl_host) == 208 &&
                   offsetof(RtNcclP2pApi, ctrl_dev) == 336 && offsetof(RtNcclP2pApi, dev_gen) == 464 &&
                   offsetof(RtNcclP2pApi, p2p_mod) == 600 && offsetof(RtNcclP2pApi, ar_fns) == 608 &&
                   offsetof(RtNcclP2pApi, bf16_cast_mod) == 704 && offsetof(RtNcclP2pApi, fn_f32_to_bf16) == 712 &&
                   offsetof(RtNcclP2pApi, fn_bf16_to_f32) == 720,
               "W8D RtNcclP2pApi layout mismatch");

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
    (void)w8d_p2p_clear_cuda_syms((uint8_t *)&g_nccl_p2p, (int64_t)sizeof(g_nccl_p2p));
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
        static const struct {
            const char *name;
            size_t off;
            bool req;
        } nsyms[8] = {{"ncclSend", offsetof(RtNcclP2pApi, ncclSend), true},
                      {"ncclRecv", offsetof(RtNcclP2pApi, ncclRecv), true},
                      {"ncclGroupStart", offsetof(RtNcclP2pApi, ncclGroupStart), true},
                      {"ncclGroupEnd", offsetof(RtNcclP2pApi, ncclGroupEnd), true},
                      {"ncclReduce", offsetof(RtNcclP2pApi, ncclReduce), false},
                      {"ncclCommAbort", offsetof(RtNcclP2pApi, ncclCommAbort), false},
                      {"ncclCommGetAsyncError", offsetof(RtNcclP2pApi, ncclCommGetAsyncError), false},
                      {"ncclGetVersion", offsetof(RtNcclP2pApi, ncclGetVersion), false}};
        bool ok = true;
        for (size_t i = 0; i < 8; ++i) {
            bool got = rt_nccl_load_sym(h, nsyms[i].name, (uint8_t *)&g_nccl_p2p + nsyms[i].off);
            if (nsyms[i].req) ok = ok && got;
        }
        g_nccl_p2p.p2p_ok = ok;
        int v = 0;
        if (g_nccl_p2p.ncclGetVersion && g_nccl_p2p.ncclGetVersion(&v) == ncclSuccess) g_nccl_p2p.version = v;
    }
    if (st && st->is_cuda && st->cu.loaded && st->cu.dl_handle &&
        (!g_nccl_p2p.cu_tried || g_nccl_p2p.cu_dl_handle != st->cu.dl_handle)) {
        rt_nccl_p2p_clear_cuda_syms();
        g_nccl_p2p.cu_tried = true;
        g_nccl_p2p.cu_dl_handle = st->cu.dl_handle;
        static const struct {
            const char *n1, *n2;
            size_t off;
        } csyms[15] = {{"cuStreamQuery", NULL, offsetof(RtNcclP2pApi, cuStreamQuery)},
                       {"cuEventQuery", NULL, offsetof(RtNcclP2pApi, cuEventQuery)},
                       {"cuStreamWaitEvent", NULL, offsetof(RtNcclP2pApi, cuStreamWaitEvent)},
                       {"cuDeviceCanAccessPeer", NULL, offsetof(RtNcclP2pApi, cuDeviceCanAccessPeer)},
                       {"cuDeviceGetP2PAttribute", NULL, offsetof(RtNcclP2pApi, cuDeviceGetP2PAttribute)},
                       {"cuIpcGetMemHandle", NULL, offsetof(RtNcclP2pApi, cuIpcGetMemHandle)},
                       {"cuIpcOpenMemHandle_v2", "cuIpcOpenMemHandle", offsetof(RtNcclP2pApi, cuIpcOpenMemHandle)},
                       {"cuIpcCloseMemHandle", NULL, offsetof(RtNcclP2pApi, cuIpcCloseMemHandle)},
                       {"cuMemHostRegister_v2", "cuMemHostRegister", offsetof(RtNcclP2pApi, cuMemHostRegister)},
                       {"cuMemHostGetDevicePointer_v2", "cuMemHostGetDevicePointer",
                        offsetof(RtNcclP2pApi, cuMemHostGetDevicePointer)},
                       {"cuMemHostUnregister", NULL, offsetof(RtNcclP2pApi, cuMemHostUnregister)},
                       {"cuMemHostAlloc", NULL, offsetof(RtNcclP2pApi, cuMemHostAlloc)},
                       {"cuMemFreeHost", NULL, offsetof(RtNcclP2pApi, cuMemFreeHost)},
                       {"cuCtxGetStreamPriorityRange", NULL, offsetof(RtNcclP2pApi, cuCtxGetStreamPriorityRange)},
                       {"cuStreamCreateWithPriority", NULL, offsetof(RtNcclP2pApi, cuStreamCreateWithPriority)}};
        for (size_t i = 0; i < 15; ++i) {
            void *sym = dlsym(st->cu.dl_handle, csyms[i].n1);
            if (!sym && csyms[i].n2) sym = dlsym(st->cu.dl_handle, csyms[i].n2);
            if (sym) memcpy((uint8_t *)&g_nccl_p2p + csyms[i].off, &sym, sizeof(sym));
        }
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
        ncclResult_t (*fn_abort)(ncclComm_t) =
            g_nccl_p2p.ncclCommAbort ? g_nccl_p2p.ncclCommAbort : g_nccl.ncclCommAbort;
        if (fn_abort) (void)fn_abort(pg->nccl_comm);
        else (void)rt_cublas_defer_stuck_handle((void *)pg->nccl_comm);
        pg->nccl_comm = NULL;
    }
}

/* Bounded CUDA stream/event polling loop driven by w8d_p2p_poll_step.
 * Returns 0 on CUDA_SUCCESS, -1 on driver fault (sets *out_cu), -2 on timeout (*out_elapsed set). */
static int rt_p2p_poll_cu(CUstream stream, CUevent ev, int64_t timeout_ms, int mode, int *out_cu,
                          int64_t *out_elapsed) {
    int64_t started = dist_now_ms();
    for (uint64_t it = 0;; ++it) {
        CUresult q = ev ? g_nccl_p2p.cuEventQuery(ev) : g_nccl_p2p.cuStreamQuery(stream);
        int64_t el = dist_now_ms() - started;
        int64_t st = w8d_p2p_poll_step((int64_t)q, el, timeout_ms, (int64_t)it, mode);
        if (st == 0) return 0;
        if (st < 0) {
            if (out_cu) *out_cu = (int)q;
            if (out_elapsed) *out_elapsed = el;
            return (int)st;
        }
        if (st == 2 || st == 3) {
            struct timespec sl = {0, st == 3 ? 100000L : 50000L};
            nanosleep(&sl, NULL);
        }
    }
}

static int64_t g_rt_teardown_deadline_ms = 0; /* >0: single absolute deadline (dist_now_ms) across teardown */

/* Aborts pg after an NCCL call failed part-way (a failing ncclGroupEnd may already have
 * launched some kernels), then drains the session stream, bounded, so callers never return
 * buffers those kernels still touch to the device pool. A stream that does not drain poisons. */
static void rt_nccl_abort_drain(RtState *st, RtDistGroup *pg) {
    rt_nccl_abort_comm(pg);
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_capturing || st->poisoned) return;
    rt_nccl_p2p_resolve(st);
    if (g_rt_teardown_deadline_ms > 0) {
        int64_t rem = g_rt_teardown_deadline_ms - dist_now_ms();
        if (!g_nccl_p2p.cuStreamQuery || rem <= 0 ||
            rt_p2p_poll_cu(st->cu.stream, NULL, rem, 1, NULL, NULL) != 0)
            st->poisoned = true;
        return;
    }
    if (!g_nccl_p2p.cuStreamQuery) {
        (void)rt_cuda_sync(st); /* Aborted NCCL kernels exit; a failed sync poisons. */
        return;
    }
    if (rt_p2p_poll_cu(st->cu.stream, NULL, 10000, 1, NULL, NULL) != 0) st->poisoned = true;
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
    int64_t dl = g_rt_teardown_deadline_ms;
    if (!g_nccl_p2p.cuStreamQuery) {
        if (dl > 0) {
            st->poisoned = true;
            rt_dist_abort_group(pg);
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "bounded %s requires cuStreamQuery", what);
        }
        if (rt_cuda_sync(st) != CUDA_SUCCESS) {
            rt_dist_abort_group(pg);
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "cuStreamSynchronize failed after %s", what);
        }
        return true;
    }
    /* Elapsed-time comparison: now + timeout would overflow int64 for a huge override. */
    int64_t started = dist_now_ms(), timeout = 0, p1_dl = 0;
    if (dl > 0) {
        int64_t rem = dl - started;
        int64_t grace_ms = (rem <= 1) ? 0 : (rem >= 200 ? rem / 5 : rem / 2);
        if (rem > 1 && grace_ms < 1) grace_ms = 1;
        int64_t p1_ms = (rem > 0) ? (rem - grace_ms) : 0;
        p1_dl = started + p1_ms;
        timeout = p1_ms;
    } else {
        timeout = rt_nccl_timeout_override((pg && pg->timeout_ms > 0) ? (int64_t)pg->timeout_ms : 5000);
    }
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
        if (dl > 0) {
            int64_t now = dist_now_ms();
            if (now >= p1_dl) {
                ncclResult_t ae = ncclSuccess;
                bool is_ae = pg && pg->nccl_comm && g_nccl_p2p.ncclCommGetAsyncError &&
                             g_nccl_p2p.ncclCommGetAsyncError(pg->nccl_comm, &ae) == ncclSuccess && ae != ncclSuccess;
                rt_nccl_abort_drain(st, pg);
                strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : (is_ae ? "ERR_DIST_NCCL" : "ERR_DIST_TIMEOUT"));
                snprintf(errbuf, errsz, "%s %s after %" PRId64 " ms; communicator aborted", what,
                         is_ae ? "hit an NCCL async error" : "timed out (peer never matched)", now - started);
                return false;
            }
            if ((it & 63) != 63) {
                if (it > 4096) {
                    struct timespec sl = { 0, 20000L };
                    nanosleep(&sl, NULL);
                }
                continue;
            }
        } else if ((it & 63) != 63) {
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
static inline CUresult rt_p2p_d2d(RtState *st, CUdeviceptr dst, CUdeviceptr src, size_t nbytes, CUstream stream) {
    if (st->cu.cuMemcpyDtoDAsync_v2) return st->cu.cuMemcpyDtoDAsync_v2(dst, src, nbytes, stream);
    return st->cu.cuMemcpyDtoD_v2 ? st->cu.cuMemcpyDtoD_v2(dst, src, nbytes) : (CUresult)1;
}

static bool rt_nccl_allgather_counts(RtState *st, RtDistGroup *pg, RtSlot *in, ncclDataType_t ndt,
                                     const int64_t *counts, uint64_t *out_h,
                                     char *errcode, char *errbuf, size_t errsz) {
    int W = pg->world_size, r = pg->rank;
    size_t es = rt_dtype_size(in->dtype);
    rt_nccl_p2p_resolve(st);
    RtP2pAgOut ago = {0};
    int64_t agrc = p2p_as_ag_validate_counts((const uint8_t *)counts, (int64_t)((size_t)W * sizeof(int64_t)),
                                             (int64_t)W | ((int64_t)r << 16), in->numel, (uint8_t *)&ago,
                                             (int64_t)sizeof(ago));
    if (agrc < 0) {
        rt_nccl_abort_comm(pg);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_SCHEDULE_MISMATCH",
                            agrc == -1 ? "allgather peer count invalid (rank %" PRId64 ")"
                                       : "allgather count exchange corrupted",
                            ago.bad_rank);
    }
    bool uniform = ago.uniform != 0;
    if (!uniform && (!g_nccl_p2p.p2p_ok || !g_nccl.ncclBroadcast)) {
        rt_nccl_abort_comm(pg);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_NCCL",
                            "uneven NCCL allgather needs ncclGroupStart/ncclGroupEnd");
    }
    int out_slot = rt_alloc_slot(st, in->dtype, ago.total, out_h, errbuf, errsz);
    if (out_slot < 0) {
        /* Peers already passed the count exchange and are entering the data phase. */
        rt_nccl_abort_comm(pg);
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return false;
    }
    const void *sb = rt_p2p_slot_ptr(in);
    void *rb = rt_p2p_slot_ptr(&st->slots[out_slot]);
    CUstream stream = (st && st->is_cuda) ? st->cu.stream : NULL;
    bool ok = uniform ? (g_nccl.ncclAllGather(sb, rb, (size_t)in->numel, ndt, pg->nccl_comm, stream) == ncclSuccess)
                      : (g_nccl_p2p.ncclGroupStart() == ncclSuccess);
    if (!uniform && ok) {
        size_t off = 0;
        for (int j = 0; j < W; ++j) {
            void *dst = rt_p2p_ptr_off(rb, off);
            if (counts[j] > 0 &&
                g_nccl.ncclBroadcast((j == r) ? sb : dst, dst, (size_t)counts[j], ndt, j, pg->nccl_comm, stream) !=
                    ncclSuccess)
                ok = false;
            off += (size_t)counts[j] * es;
        }
        if (g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
    }
    if (!ok) {
        rt_nccl_abort_drain(st, pg);
        rt_free_slot_idx(st, out_slot);
        return rt_dist_errf(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL",
                            uniform ? "ncclAllGather failed" : "grouped ncclBroadcast allgather failed");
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

/* Executes a w8d_p2p_build_a2a_ops transfer schedule (grouped ncclSend/ncclRecv).
 * Returns true on ncclSuccess across all peers, false on any NCCL failure. */
static bool rt_p2p_exec_nccl_xfers(RtDistGroup *pg, const RtW8dP2pXfer *ops, int64_t n_ops, ncclDataType_t ndt,
                                   CUstream stream, bool split_to_from) {
    if (n_ops <= 0) return true;
    bool ok = (g_nccl_p2p.ncclGroupStart() == ncclSuccess);
    if (ok) {
        for (int64_t i = 0; ok && i < n_ops; ++i) {
            int to = split_to_from ? (int)(ops[i].peer & 65535) : (int)ops[i].peer;
            int fr = split_to_from ? (int)(ops[i].peer >> 16) : (int)ops[i].peer;
            if (ops[i].send_cnt > 0 &&
                g_nccl_p2p.ncclSend((const void *)(uintptr_t)ops[i].send_ptr, (size_t)ops[i].send_cnt, ndt, to,
                                    pg->nccl_comm, stream) != ncclSuccess)
                ok = false;
            if (ok && ops[i].recv_cnt > 0 &&
                g_nccl_p2p.ncclRecv((void *)(uintptr_t)ops[i].recv_ptr, (size_t)ops[i].recv_cnt, ndt, fr,
                                    pg->nccl_comm, stream) != ncclSuccess)
                ok = false;
        }
        if (g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
    }
    return ok;
}

/* Grouped all-to-all: chunk p of the input goes to rank p, chunk p of the output
 * comes from rank p (numel must be divisible by world_size). When dst_h != 0, writes
 * directly into caller-owned distinct buffer dst_h (for CUDA Graph consumers). */
static bool rt_nccl_alltoall(RtState *st, int pg_id, int64_t seq, uint64_t in_h, uint64_t dst_h, uint64_t *out_h,
                             char *errcode, char *errbuf, size_t errsz) {
    *out_h = 0;
    RtDistGroup *pg = rt_p2p_group(st, pg_id, errcode, errbuf, errsz);
    if (!pg || !rt_nccl_comm_order_sync_op(st, pg, errcode, errbuf, errsz)) return false;
    int W = pg->world_size, r = pg->rank, owned_slot = -1;
    RtSlot *in = rt_lookup_handle(st, in_h), *out = dst_h != 0 ? rt_lookup_handle(st, dst_h) : NULL;
    RtP2pSlotDesc ds[2];
    rt_p2p_fill_slot(&ds[0], in);
    rt_p2p_fill_slot(&ds[1], out);
    RtP2pCommIn cin = {1, W, r, W, 0, 0, 1, 1, st->is_cuda ? 1 : 0, (int64_t)in_h, (int64_t)dst_h};
    RtP2pCommOut cout = {0};
    int64_t prc = p2p_as_comm_plan((const uint8_t *)&cin, (int64_t)sizeof(cin), (const uint8_t *)ds,
                                   (int64_t)sizeof(ds), (uint8_t *)&cout, (int64_t)sizeof(cout));
    if (prc < 0)
        return rt_dist_errf(errcode, errbuf, errsz,
                            (prc == -1 || prc == -5) ? "ERR_STALE_HANDLE" : "ERR_INVALID_ARG",
                            (prc == -1 || prc == -5) ? "stale all-to-all handle"
                                                     : "invalid all-to-all dtype, shape, device, or overlap");
    DistPreflight npf = {pg_id, 7, seq, in->numel, (int32_t)in->dtype, 0};
    if (!dist_nccl_preflight(st, pg, &npf, true, NULL, errcode, errbuf, errsz)) {
        if (st->poisoned) strcpy(errcode, "ERR_SESSION_POISONED");
        return false;
    }
    if (dst_h != 0)
        *out_h = dst_h;
    else {
        owned_slot = rt_alloc_slot(st, in->dtype, in->numel, out_h, errbuf, errsz);
        if (owned_slot < 0) {
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
            goto fail_abort;
        }
        out = &st->slots[owned_slot];
    }
    struct {
        uint64_t hdr[4];
        RtW8dP2pXfer ops[RT_DIST_MAX_WORLD];
    } plan;
    uint64_t meta[8] = {0,
                        (uint64_t)W,
                        (uint64_t)r,
                        (uint64_t)(uintptr_t)rt_p2p_slot_ptr(in),
                        (uint64_t)(uintptr_t)rt_p2p_slot_ptr(out),
                        (uint64_t)rt_dtype_size(in->dtype),
                        (uint64_t)cout.send_tot,
                        0};
    if (w8d_p2p_build_a2a_ops((const uint8_t *)meta, 64, NULL, 0, (uint8_t *)&plan, (int64_t)sizeof(plan)) < 0) {
        rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "all-to-all transfer plan overflow");
        goto fail_abort;
    }
    CUstream stream = (st && st->is_cuda) ? st->cu.stream : NULL;
    /* Local chunk: device-to-device copy on the session stream (ordered before NCCL). */
    if (plan.hdr[2] > 0) {
        if (out->is_cuda) {
            CUresult cr = rt_p2p_d2d(st, (CUdeviceptr)plan.hdr[0], (CUdeviceptr)plan.hdr[1], (size_t)plan.hdr[2], stream);
            if (cr != CUDA_SUCCESS) {
                rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "all-to-all self-chunk copy failed: %d", (int)cr);
                goto fail_abort;
            }
        } else
            memcpy((void *)(uintptr_t)plan.hdr[0], (const void *)(uintptr_t)plan.hdr[1], (size_t)plan.hdr[2]);
    }
    if (W > 1 && !rt_p2p_exec_nccl_xfers(pg, plan.ops, (int64_t)plan.hdr[3], (ncclDataType_t)cout.ndt, stream, true)) {
        rt_nccl_abort_drain(st, pg);
        rt_dist_errf(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL",
                     "grouped all-to-all ncclSend/ncclRecv failed");
        goto fail_free;
    }
    if (!rt_nccl_wait(st, pg, "all-to-all", errcode, errbuf, errsz)) goto fail_free;
    return true;
fail_abort:
    if (W > 1) rt_nccl_abort_comm(pg);
fail_free:
    if (owned_slot >= 0) rt_free_slot_idx(st, owned_slot);
    *out_h = 0;
    return false;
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
    uint64_t base = (uint64_t)(uintptr_t)rt_p2p_slot_ptr(&st->slots[slot]);
    struct {
        uint64_t hdr[4];
        RtW8dP2pXfer ops[RT_NCCL_PRECONNECT_MAX_WORLD];
    } plan;
    uint64_t meta[8] = {2, (uint64_t)W, (uint64_t)pg->rank, base, base, 4, 1, 0};
    CUstream stream = (st && st->is_cuda) ? st->cu.stream : NULL;
    bool ok = w8d_p2p_build_a2a_ops((const uint8_t *)meta, 64, NULL, 0, (uint8_t *)&plan, (int64_t)sizeof(plan)) >= 0 &&
              rt_p2p_exec_nccl_xfers(pg, plan.ops, (int64_t)plan.hdr[3], ncclInt32, stream, true);
    if (!ok) {
        /* Abort and drain before the scratch slot returns to the pool. */
        rt_nccl_abort_drain(st, pg);
        rt_free_slot_idx(st, slot);
        return rt_dist_errf(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL",
                            "NCCL P2P pre-connection failed");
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
    int W = parent->world_size, pr = parent->rank;
    char local_err[160] = {0};
    int64_t lrc = p2p_as_split_local_validate(
        parent_id, new_id, color, (new_id >= 0 && new_id < RT_MAX_DIST_GROUPS && g_dist_groups[new_id].active) ? 1 : 0);
    if (lrc < 0)
        snprintf(local_err, sizeof(local_err),
                 lrc == -1 ? "split new_pg %d out of range or equal to parent"
                           : (lrc == -2 ? "split color must be >= -1" : "split new_pg %d already active"),
                 new_id);
    else if (color >= 0 && st && st->is_cuda && st->cu.loaded && st->cu.cuCtxSetCurrent && st->cu.ctx &&
             st->cu.cuCtxSetCurrent(st->cu.ctx) != CUDA_SUCCESS)
        snprintf(local_err, sizeof(local_err), "cuCtxSetCurrent failed before split");
    uint8_t *uids = (uint8_t *)malloc((size_t)W * sizeof(ncclUniqueId));
    if (!uids && !local_err[0]) snprintf(local_err, sizeof(local_err), "split uid buffer alloc failed");
    int32_t kv_mine[2] = {local_err[0] ? (RT_NCCL_SPLIT_NOCOLOR - 1) : (int32_t)color, (int32_t)key};
    int32_t kv[2 * RT_DIST_MAX_WORLD];
    if (!rt_nccl_host_allgather(st, parent, DT_I32, ncclInt32, 2, kv_mine, kv, errcode, errbuf, errsz)) {
        free(uids);
        return false;
    }
    if (local_err[0]) {
        free(uids);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "%s", local_err);
    }
    RtP2pSplitBuf sbuf = {0};
    int64_t sprc = p2p_as_split_plan((const uint8_t *)kv, (int64_t)((size_t)(2 * W) * sizeof(int32_t)),
                                     (int64_t)W | ((int64_t)pr << 16), color, (uint8_t *)&sbuf, (int64_t)sizeof(sbuf));
    if (sprc < 0) {
        free(uids);
        if (sprc == -2) rt_nccl_abort_comm(parent);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_SCHEDULE_MISMATCH",
                            sprc == -1 ? "parent rank %" PRId64 " rejected DIST_SPLIT"
                                       : "split exchange lost this rank's color",
                            sbuf.bad_peer);
    }
    int nm = (int)sbuf.nm, sub_rank = (int)sbuf.sub_rank, leader_rank = (int)sbuf.leader_rank;
    ncclUniqueId my_uid = {0}, uid = {0};
    if (color >= 0 && sub_rank == 0 && g_nccl.ncclGetUniqueId(&my_uid) != ncclSuccess) memset(&my_uid, 0, sizeof(my_uid));
    if (!rt_nccl_host_allgather(st, parent, DT_U8, ncclUint8, RT_NCCL_UID_BYTES, &my_uid, uids, errcode, errbuf,
                                errsz)) {
        free(uids);
        return false;
    }
    if (color < 0) {
        free(uids);
        return true;
    }
    memcpy(&uid, uids + (size_t)leader_rank * sizeof(ncclUniqueId), sizeof(uid));
    free(uids);
    int32_t ready = 1, readies[RT_DIST_MAX_WORLD];
    const char *nr_code = NULL;
    char nr_msg[160] = {0};
    if (p2p_as_uid_is_zero((const uint8_t *)&uid, (int64_t)sizeof(uid))) {
        ready = 0;
        nr_code = "ERR_DIST_NCCL";
        snprintf(nr_msg, sizeof(nr_msg), "sub-group leader (parent rank %d) failed ncclGetUniqueId", leader_rank);
    } else if (rt_dist_fault_take(RT_DIST_FAULT_UID_DROP, pr)) {
        ready = 0;
        memset(&uid, 0, sizeof(uid));
        nr_code = "ERR_DIST_FAULT_INJECTED";
        snprintf(nr_msg, sizeof(nr_msg), "fault injected (uid_drop): parent rank %d dropped its sub-group uid", pr);
    }
    if (!rt_nccl_host_allgather(st, parent, DT_I32, ncclInt32, 1, &ready, readies, errcode, errbuf, errsz)) return false;
    int not_ready = (int)p2p_as_find_not_ready((const uint8_t *)readies, (int64_t)((size_t)W * sizeof(int32_t)), W);
    if (not_ready >= 0) {
        if (nr_code) return rt_dist_errf(errcode, errbuf, errsz, nr_code, "%s", nr_msg);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_PEER_REJECTED",
                            "parent rank %d did not confirm its sub-group uid; DIST_SPLIT aborted cleanly", not_ready);
    }
    if (rt_dist_fault_take(RT_DIST_FAULT_GO_SKIP, pr))
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_FAULT_INJECTED",
                            "fault injected (go_skip): parent rank %d skipped split ncclCommInitRank", pr);
    ncclComm_t comm = NULL;
    if (g_nccl.ncclCommInitRank(&comm, nm, uid, sub_rank) != ncclSuccess || !comm) {
        /* A failed init can still hand back a partially built communicator. */
        if (comm) {
            rt_nccl_p2p_resolve(st);
            if (g_nccl_p2p.ncclCommAbort) (void)g_nccl_p2p.ncclCommAbort(comm);
            else if (g_nccl.ncclCommDestroy) (void)g_nccl.ncclCommDestroy(comm);
        }
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_NCCL",
                            "split ncclCommInitRank(%d ranks, sub-rank %d) failed", nm, sub_rank);
    }
    RtDistGroup *pg = &g_dist_groups[new_id];
    uint64_t smeta[7] = {(uint64_t)(uintptr_t)g_rt_reg_owner,
                         (uint64_t)new_id,
                         (uint64_t)sub_rank,
                         (uint64_t)nm,
                         (uint64_t)(uintptr_t)comm,
                         (st && st->cu.dist_bf16_cast_mod) ? (uint64_t)(uintptr_t)st->cu.dist_fn_f32_to_bf16 : 0,
                         (st && st->cu.dist_bf16_cast_mod) ? (uint64_t)(uintptr_t)st->cu.dist_fn_bf16_to_f32 : 0};
    (void)w8d_p2p_split_init_group((uint8_t *)pg, (int64_t)sizeof(*pg), (const uint8_t *)parent,
                                   (int64_t)sizeof(*parent), (const uint8_t *)smeta, 56);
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
    /* Order matches p2p_as_ar_launch_plan lo.fn_id: 0..5 SHM, 6..11 direct IPC. */
    static const char *const knames[12] = {
        "alien_p2p_ar_shm_f32_w2_v4", "alien_p2p_ar_shm_f32_w4_v4",  "alien_p2p_ar_shm_bf16_w2_v4",
        "alien_p2p_ar_shm_bf16_w4_v4", "alien_p2p_ar_shm_f32_generic", "alien_p2p_ar_shm_bf16_generic",
        "alien_p2p_ar_f32_w2_v4",     "alien_p2p_ar_f32_w4_v4",      "alien_p2p_ar_bf16_w2_v4",
        "alien_p2p_ar_bf16_w4_v4",    "alien_p2p_ar_f32_generic",    "alien_p2p_ar_bf16_generic"};
    for (int i = 0; i < 12; ++i) {
        if (st->cu.cuModuleGetFunction(&g_nccl_p2p.ar_fns[i], mod, knames[i]) != CUDA_SUCCESS) {
            if (st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mod);
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "failed to resolve P2P AllReduce PTX entrypoints");
        }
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
    (void)w8d_p2p_clear_last_stream((uint8_t *)g_dist_groups, (int64_t)sizeof(g_dist_groups),
                                    (int64_t)(uintptr_t)g_rt_reg_owner, (int64_t)(uintptr_t)stream);
}

static void rt_p2p_ar_on_stream_sync(CUstream stream) { rt_p2p_ar_on_stream_free(stream); }

/* Ensures any prior eager P2P AllReduce on a different stream completes before a graph replay on stream.
 * Never mutates p2p_last_stream / p2p_has_last_stream before all required CUDA event record/wait calls succeed. */
static bool rt_p2p_ar_order_before_graph(RtState *st, CUstream stream, char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_capturing) return true;
    uint64_t items[RT_MAX_DIST_GROUPS][3];
    int64_t n = w8d_p2p_order_before_graph((const uint8_t *)g_dist_groups, (int64_t)sizeof(g_dist_groups),
                                           (int64_t)(uintptr_t)g_rt_reg_owner, (int64_t)(uintptr_t)stream,
                                           (uint8_t *)items, (int64_t)sizeof(items));
    if (n < 0)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA",
                            "CUDA event wait unavailable to order prior P2P stream");
    CUresult (*wait_fn)(CUstream, CUevent, unsigned int) =
        st->cu.cuStreamWaitEvent ? st->cu.cuStreamWaitEvent : g_nccl_p2p.cuStreamWaitEvent;
    for (int64_t i = 0; i < n; ++i) {
        if (items[i][1] != 0) {
            if (!st->cu.cuEventRecord || !wait_fn)
                return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA",
                                    "CUDA event wait unavailable to order prior P2P stream");
            if (st->cu.cuEventRecord((CUevent)(uintptr_t)items[i][1], (CUstream)(uintptr_t)items[i][2]) !=
                    CUDA_SUCCESS ||
                wait_fn(stream, (CUevent)(uintptr_t)items[i][1], 0u) != CUDA_SUCCESS)
                return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA",
                                    "failed to order prior P2P stream before CUDA Graph replay");
        }
    }
    for (int64_t i = 0; i < n; ++i) {
        RtDistGroup *pg = &g_dist_groups[items[i][0]];
        pg->p2p_last_stream = stream;
        pg->p2p_has_last_stream = true;
    }
    return true;
}

/* Checks P2P control block word `w` (1=watchdog timeout, 2=stale graph replay) for one group id. */
static bool rt_p2p_ar_check_ctrl_word(int pg_id, int w, char *errcode, char *errbuf, size_t errsz) {
    uint32_t *ch = (pg_id >= 0 && pg_id < RT_MAX_DIST_GROUPS) ? g_nccl_p2p.ctrl_host[pg_id] : NULL;
    if (!ch || __atomic_load_n(&ch[w], __ATOMIC_ACQUIRE) == 0u) return true;
    if (w == 1) {
        if (g_dist_groups[pg_id].active) rt_nccl_abort_comm(&g_dist_groups[pg_id]);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_TIMEOUT",
                            "P2P one-shot AllReduce GPU watchdog timed out on pg %d (peer absent or stalled)", pg_id);
    }
    return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_INVALID",
                        "stale CUDA Graph replay rejected after P2P arena teardown on pg %d", pg_id);
}

/* Scans all P2P control blocks for GPU watchdog timeout or stale CUDA Graph replay so
 * CGRAPH_RUN/CGRAPH_RUN_MANY/SYNC/STREAM_SYNC never return silent OK after an abort or stale replay. */
static bool rt_p2p_ar_check_poison(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    (void)st;
    for (int w = 1; w <= 2; ++w)
        for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i)
            if (!rt_dist_group_foreign(i) && !rt_p2p_ar_check_ctrl_word(i, w, errcode, errbuf, errsz)) return false;
    return true;
}

static bool rt_p2p_ar_check_ctrl_error(RtDistGroup *pg, char *errcode, char *errbuf, size_t errsz) {
    if (!pg) return true;
    return rt_p2p_ar_check_ctrl_word(pg->pg_id, 1, errcode, errbuf, errsz) &&
           rt_p2p_ar_check_ctrl_word(pg->pg_id, 2, errcode, errbuf, errsz);
}

static void rt_p2p_ar_unload_mod(RtState *st) {
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    bool can_cu = st && st->is_cuda && st->cu.loaded && !st->poisoned && !cap_blocked;
    RtW8dP2pUnload ul;
    (void)w8d_p2p_unload_collect((uint8_t *)&g_nccl_p2p, (int64_t)sizeof(g_nccl_p2p), (uint8_t *)&ul,
                                 (int64_t)sizeof(ul));
    for (int64_t i = 0; i < ul.n_dev; ++i)
        if (can_cu && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2((CUdeviceptr)ul.dev_gen[i]);
    for (int64_t i = 0; i < ul.n_ctrl; ++i) {
        uint32_t *ch = (uint32_t *)(uintptr_t)ul.ctrl_host[i];
        __atomic_store_n(&ch[0], 0u, __ATOMIC_RELEASE);
        if (can_cu && g_nccl_p2p.cuMemFreeHost) (void)g_nccl_p2p.cuMemFreeHost(ch);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)ch);
    }
    CUmodule mods[2] = {(CUmodule)(uintptr_t)ul.p2p_mod, (CUmodule)(uintptr_t)ul.bf16_cast_mod};
    for (int i = 0; i < 2; ++i) {
        if (!mods[i]) continue;
        if (can_cu && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mods[i]);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)mods[i]);
    }
}

static int64_t g_rt_sync_comm_budget_ms = 0; /* >0: hard total cap for rt_streams_wait_comm; <0: exhausted */
static int g_rt_sync_comm_status = 0;        /* 0: ok, 1: timed out/aborted, 2: poisoned */
static void rt_cuda_streams_sync_comm(RtState *st);

/* Unified bounded stream/event wait honoring caller-supplied timeout_ms directly (never re-applying
 * rt_nccl_timeout_override so pre-clamped teardown/barrier timeouts stay strictly bounded).
 * flags: bit0=abort_on_timeout, bit1=signal_p2p_abort, bit2=clear_comm_waited, bit3=fallback_sync,
 *        bit4=already_aborted (no-grace single-phase teardown), bit5=hard_total_cap (p1+grace <= timeout_ms). */
static bool rt_p2p_bounded_wait(RtState *st, RtDistGroup *pg, CUstream stream, CUevent ev, int64_t timeout_ms,
                                int flags, bool *out_idle, const char *what, char *errcode, char *errbuf,
                                size_t errsz) {
    if (out_idle) *out_idle = false;
    if (!st || !st->is_cuda || !st->cu.loaded || st->poisoned || st->cu.is_capturing) return (flags & 8) != 0;
    rt_nccl_p2p_resolve(st);
    if (ev ? !g_nccl_p2p.cuEventQuery : !g_nccl_p2p.cuStreamQuery) {
        if (!ev && (flags & 8) && g_rt_teardown_deadline_ms <= 0) {
            if (st->cu.cuStreamSynchronize && st->cu.cuStreamSynchronize(stream) != CUDA_SUCCESS) {
                st->poisoned = true;
                return rt_dist_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "CUDA stream sync failed during %s",
                                    what);
            }
            if (out_idle) *out_idle = true;
            return true;
        }
        if (g_rt_teardown_deadline_ms > 0) {
            st->poisoned = true;
            if (pg) rt_nccl_abort_comm(pg);
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "bounded %s requires CUDA query API",
                                what);
        }
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "bounded %s requires CUDA query API", what);
    }
    int cu_err = 0;
    int64_t elapsed = 0, p1_ms = timeout_ms, grace_ms = 5000;
    if ((flags & 32) && (flags & (1 | 2)) && !(flags & 16) && timeout_ms != 0) {
        grace_ms = (timeout_ms <= 1) ? 0 : (timeout_ms >= 200 ? timeout_ms / 5 : timeout_ms / 2);
        if (grace_ms > 5000) grace_ms = 5000;
        if (timeout_ms > 1 && grace_ms < 1) grace_ms = 1;
        p1_ms = timeout_ms - grace_ms;
    }
    int rc = rt_p2p_poll_cu(stream, ev, p1_ms, (flags & 16) ? 1 : 0, &cu_err, &elapsed);
    if (rc == 0) {
        if ((flags & 4) && pg) (void)w8d_p2p_comm_slot_ctrl((uint8_t *)pg, (int64_t)sizeof(*pg), 0, 1);
        if (out_idle) *out_idle = true;
        return true;
    }
    if (rc == -1) {
        st->poisoned = true;
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "%s fault (%d)", what, cu_err);
    }
    if (flags & 16) {
        st->poisoned = true;
        if (pg) rt_nccl_abort_comm(pg);
    } else if (flags & 2) {
        rt_p2p_ar_signal_abort(pg ? pg->pg_id : -1);
        if (grace_ms <= 0 || rt_p2p_poll_cu(stream, ev, grace_ms, 1, NULL, NULL) != 0) st->poisoned = true;
        if (pg) rt_nccl_abort_comm(pg);
    } else if (flags & 1) {
        rt_nccl_abort_comm(pg);
        if (grace_ms > 0 && rt_p2p_poll_cu(stream, ev, grace_ms, 1, NULL, NULL) == 0) {
            if ((flags & 4) && pg) (void)w8d_p2p_comm_slot_ctrl((uint8_t *)pg, (int64_t)sizeof(*pg), 0, 1);
            if (out_idle) *out_idle = true;
        } else
            st->poisoned = true;
    }
    return rt_dist_errf(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT",
                        "%s timed out after %" PRId64 " ms", what, elapsed);
}

/* Bounded stream drain sharing a single total budget <= tmo across last_stream and st->cu.stream. */
static bool rt_p2p_ar_drain_both(RtState *st, RtDistGroup *pg, CUstream ls, bool has_ls, int64_t tmo,
                                 bool already_aborted, char *ec, char *eb, size_t es) {
    int fl = (already_aborted ? 16 : (2 | 32)) | 8;
    int64_t start_ms = dist_now_ms();
    if (has_ls && ls != st->cu.stream) {
        if (!rt_p2p_bounded_wait(st, pg, ls, NULL, tmo, fl, NULL, "P2P drain", ec, eb, es)) return false;
        if (tmo > 0) {
            int64_t rem = tmo - (dist_now_ms() - start_ms);
            tmo = rem > 0 ? rem : -1;
        }
    }
    return rt_p2p_bounded_wait(st, pg, st->cu.stream, NULL, tmo, fl, NULL, "P2P drain", ec, eb, es);
}

/* Releases IPC handles / zero-copy SHM mapping and symmetric arena of pg after bounded drain. */
static void rt_p2p_ar_teardown_ex(RtState *st, RtDistGroup *pg, int64_t budget_ms) {
    if (!pg) return;
    /* Invalidate arena generation first so any stale CUDA Graph replay fails closed immediately. */
    rt_p2p_ar_signal_abort(pg->pg_id);
    RtW8dP2pTear td;
    if (w8d_p2p_ar_collect_teardown((uint8_t *)pg, (int64_t)sizeof(*pg), 0, (uint8_t *)&td, (int64_t)sizeof(td)) <= 0)
        return;
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    bool can_cu = st && st->is_cuda && st->cu.loaded && !st->poisoned && !cap_blocked;
    if (can_cu) {
        char ec[64] = {0}, eb[256] = {0};
        int64_t t0 = dist_now_ms();
        int64_t tmo = budget_ms ? (budget_ms > 5000 ? 5000 : budget_ms)
                                : rt_nccl_timeout_override((td.timeout_ms > 0) ? td.timeout_ms : 5000);
        if (tmo == 0 || tmo > 5000) tmo = 5000;
        if (g_rt_teardown_deadline_ms > 0) {
            int64_t rem = g_rt_teardown_deadline_ms - t0;
            tmo = rem > 0 ? (rem < tmo ? rem : tmo) : -1;
        }
        if (tmo < 0 && !g_nccl_p2p.cuStreamQuery) {
            st->poisoned = true;
            rt_nccl_abort_comm(pg);
        } else {
            (void)rt_p2p_ar_drain_both(st, pg, (CUstream)(uintptr_t)td.last_stream, (td.flags & 4) != 0, tmo, true, ec,
                                       eb, sizeof(eb));
        }
        int64_t g_rem = g_rt_teardown_deadline_ms > 0 ? (g_rt_teardown_deadline_ms - dist_now_ms())
                                                      : (tmo - (dist_now_ms() - t0));
        if (tmo > 0 && !st->poisoned && g_rem > 0 && g_nccl_p2p.dev_gen[pg->pg_id] && st->cu.cuMemsetD32Async) {
            if (st->cu.cuMemsetD32Async(g_nccl_p2p.dev_gen[pg->pg_id], 0u, 1u, st->cu.stream) != CUDA_SUCCESS) {
                st->poisoned = true;
            } else if (g_rt_teardown_deadline_ms > 0) {
                rt_nccl_p2p_resolve(st);
                int64_t s_rem = g_rt_teardown_deadline_ms - dist_now_ms();
                if (!g_nccl_p2p.cuStreamQuery || s_rem <= 0 ||
                    rt_p2p_poll_cu(st->cu.stream, NULL, s_rem, 1, NULL, NULL) != 0)
                    st->poisoned = true;
                else
                    st->cuda_syncs++;
            } else {
                (void)rt_cuda_sync(st);
            }
        }
    }
    can_cu = st && st->is_cuda && st->cu.loaded && !st->poisoned && !cap_blocked;
    (void)w8d_p2p_ar_collect_teardown((uint8_t *)pg, (int64_t)sizeof(*pg), 1, (uint8_t *)&td, (int64_t)sizeof(td));
    if (td.order_ev) {
        if (can_cu && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2((CUevent)(uintptr_t)td.order_ev);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)(uintptr_t)td.order_ev);
    }
    if (td.flags & 2) {
        if (td.shm_host) {
            /* The mapping stays CUDA-registered when the unregister was skipped: keep it mapped so a
             * device-mapped access can never fault on a released page. */
            if (can_cu && g_nccl_p2p.cuMemHostUnregister)
                (void)g_nccl_p2p.cuMemHostUnregister((void *)(uintptr_t)td.shm_host);
            if (can_cu && td.shm_bytes > 0) (void)munmap((void *)(uintptr_t)td.shm_host, (size_t)td.shm_bytes);
        }
    } else if (can_cu) {
        for (int64_t i = 0; i < td.n_peers; ++i)
            if (g_nccl_p2p.cuIpcCloseMemHandle) (void)g_nccl_p2p.cuIpcCloseMemHandle((CUdeviceptr)td.peers[i]);
        if (td.self_ptr && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2((CUdeviceptr)td.self_ptr);
    }
}

static void rt_p2p_ar_teardown(RtState *st, RtDistGroup *pg) { rt_p2p_ar_teardown_ex(st, pg, 0); }

/* Unified bounded drain + peer barrier + generation invalidation + arena teardown for
 * DIST_P2P_AR_FREE, DIST_DESTROY, and rt_dist_cleanup_all, sharing one combined budget across drain + teardown. */
static bool rt_p2p_ar_free_group(RtState *st, RtDistGroup *pg, bool do_barrier, int64_t barrier_cap_ms,
                                 char *errcode, char *errbuf, size_t errsz) {
    if (!pg) return true;
    bool ok = true;
    int64_t t0 = dist_now_ms(), total_cap = 0, prev_dl = g_rt_teardown_deadline_ms;
    if (pg->p2p_ar_ready && st && st->is_cuda && st->cu.loaded && !st->poisoned && !st->cu.is_capturing &&
        !st->cu.capture_stuck) {
        int64_t tmo = rt_nccl_timeout_override((pg->timeout_ms > 0) ? (int64_t)pg->timeout_ms : 5000);
        if (tmo <= 0) tmo = 5000;
        if (barrier_cap_ms > 0 && tmo > barrier_cap_ms) tmo = barrier_cap_ms;
        total_cap = (tmo < 5000) ? tmo : 5000;
        g_rt_teardown_deadline_ms = (t0 + total_cap > 0) ? (t0 + total_cap) : 1;
        ok = rt_p2p_ar_drain_both(st, pg, pg->p2p_last_stream, pg->p2p_has_last_stream, total_cap, false, errcode,
                                  errbuf, errsz) &&
             rt_p2p_ar_check_ctrl_error(pg, errcode, errbuf, errsz);
        if (ok && !st->poisoned) {
            int64_t rem = g_rt_teardown_deadline_ms - dist_now_ms();
            if (rem <= 0) {
                st->poisoned = true;
                rt_nccl_abort_comm(pg);
                ok = rt_dist_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED",
                                  "P2P teardown budget exhausted before comm sync");
            } else {
                bool was_aborted = pg->aborted;
                g_rt_sync_comm_budget_ms = rem;
                g_rt_sync_comm_status = 0;
                rt_cuda_streams_sync_comm(st);
                int sc_st = g_rt_sync_comm_status;
                g_rt_sync_comm_budget_ms = 0;
                g_rt_sync_comm_status = 0;
                if (sc_st != 0 || st->poisoned || (!was_aborted && pg->aborted))
                    ok = rt_dist_errf(errcode, errbuf, errsz,
                                      st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT",
                                      "P2P teardown comm sync timed out or aborted");
            }
        }
        if (ok && do_barrier && pg->is_nccl && pg->nccl_comm && !pg->aborted && !st->poisoned && pg->world_size >= 2) {
            int64_t rem = g_rt_teardown_deadline_ms - dist_now_ms();
            if (rem <= 0) {
                st->poisoned = true;
                rt_nccl_abort_comm(pg);
                ok = rt_dist_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED",
                                  "P2P teardown budget exhausted before peer barrier");
            } else {
                int saved_tmo = pg->timeout_ms;
                pg->timeout_ms = (int)rem;
                int32_t done_v = 1, all_done[RT_DIST_MAX_WORLD];
                ok = rt_nccl_host_allgather(st, pg, DT_I32, ncclInt32, 1, &done_v, all_done, errcode, errbuf, errsz);
                pg->timeout_ms = saved_tmo;
            }
        }
    }
    int64_t rem = total_cap - (dist_now_ms() - t0);
    int64_t td_b = total_cap > 0 ? (rem > 0 ? rem : -1) : (barrier_cap_ms > 0 ? barrier_cap_ms : 0);
    if (td_b) rt_p2p_ar_teardown_ex(st, pg, td_b);
    else rt_p2p_ar_teardown(st, pg);
    g_rt_teardown_deadline_ms = prev_dl;
    if (ok && st && st->poisoned)
        ok = rt_dist_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "P2P teardown poisoned session");
    return ok;
}

/* Collective initialization of Zero-Copy Host-SHM (DDIO) arena for W >= 3 PCIe PHB topologies.
 * Returns false only on fatal collective transport failure; sets *out_enabled=true on success. */
static bool rt_p2p_ar_try_init_shm(RtState *st, RtDistGroup *pg, size_t req_max_bytes,
                                   size_t cta_stride, size_t sender_stride, size_t total_bytes,
                                   bool *out_enabled, char *errcode, char *errbuf, size_t errsz) {
    *out_enabled = false;
    if (!g_nccl_p2p.cuMemHostRegister || !g_nccl_p2p.cuMemHostGetDevicePointer || !g_nccl_p2p.cuMemHostUnregister)
        return true;
    int W = pg->world_size, r = pg->rank;
    size_t shm_bytes = (total_bytes + 4095u) & ~(size_t)4095u;
    typedef struct { int32_t ok; char path[64]; } ShmNameRec;
    ShmNameRec mine = {0}, all_names[RT_P2P_AR_MAX_WORLD] = {0};
    if (r == 0) {
        uint64_t rnd = 0;
        if (getentropy(&rnd, sizeof(rnd)) != 0) rnd = (uint64_t)dist_now_ms() ^ ((uint64_t)getpid() << 16);
        snprintf(mine.path, sizeof(mine.path), "/dev/shm/aln_p2p_%d_%d_%016" PRIx64, (int)getpid(), pg->pg_id, rnd);
        int fd = open(mine.path, O_CREAT | O_EXCL | O_RDWR | O_NOFOLLOW | O_CLOEXEC, 0600);
        if (fd >= 0) {
            if (ftruncate(fd, (off_t)shm_bytes) == 0) mine.ok = 1;
            else (void)unlink(mine.path);
            close(fd);
        }
    }
    if (!rt_nccl_host_allgather(st, pg, DT_U8, ncclUint8, (int64_t)sizeof(ShmNameRec), &mine, all_names, errcode,
                                errbuf, errsz)) {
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
    bool host_reg = false, ret = true;
    int32_t map_ok = 0, all_map[RT_DIST_MAX_WORLD] = {0};
    int fd = open(all_names[0].path, O_RDWR | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK);
    if (fd >= 0) {
        struct stat sb;
        void *mp = (fstat(fd, &sb) == 0 && S_ISREG(sb.st_mode) && sb.st_uid == geteuid() && (sb.st_mode & 0077) == 0 &&
                    sb.st_size >= 0 && (size_t)sb.st_size >= shm_bytes)
                       ? mmap(NULL, shm_bytes, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0)
                       : MAP_FAILED;
        close(fd);
        if (mp != MAP_FAILED && mp != NULL) {
            host_p = mp;
            if (g_nccl_p2p.cuMemHostRegister(host_p, shm_bytes, RT_CU_MEMHOSTREGISTER_DEVICEMAP) == CUDA_SUCCESS) {
                host_reg = true;
                if (g_nccl_p2p.cuMemHostGetDevicePointer(&dev_p, host_p, 0u) == CUDA_SUCCESS && dev_p != 0) map_ok = 1;
            }
        }
    }
    ret = rt_nccl_host_allgather(st, pg, DT_I32, ncclInt32, 1, &map_ok, all_map, errcode, errbuf, errsz);
    /* Every rank has now mmap'd the file (or failed): unlink immediately so zero stale files remain. */
    if (r == 0) (void)unlink(all_names[0].path);
    if (!ret || !p2p_as_ar_all_ok((const uint8_t *)all_map, (int64_t)((size_t)W * sizeof(int32_t)), W,
                                  (int64_t)sizeof(int32_t))) {
        if (host_reg && !st->poisoned) (void)g_nccl_p2p.cuMemHostUnregister(host_p);
        if (host_p) (void)munmap(host_p, shm_bytes);
        return ret;
    }
    uint64_t cm[8] = {1,
                      0,
                      (uint64_t)W,
                      (uint64_t)req_max_bytes,
                      (uint64_t)sender_stride,
                      (uint64_t)cta_stride,
                      (uint64_t)dev_p,
                      (uint64_t)(uintptr_t)host_p};
    uint64_t sb_u64 = (uint64_t)shm_bytes;
    (void)w8d_p2p_ar_commit_group((uint8_t *)pg, (int64_t)sizeof(*pg), (const uint8_t *)cm, 64,
                                  (const uint8_t *)&sb_u64, 8);
    *out_enabled = true;
    return true;
}

static void rt_p2p_ar_activate_ctrl(RtState *st, RtDistGroup *pg) {
    uint32_t gen = ++g_nccl_p2p.next_gen;
    if (gen == 0u) gen = ++g_nccl_p2p.next_gen;
    pg->p2p_gen = gen;
    pg->p2p_last_stream = NULL;
    pg->p2p_has_last_stream = false;
    if (!pg->p2p_order_ev && st && st->is_cuda && st->cu.loaded && !st->poisoned && st->cu.cuEventCreate)
        (void)st->cu.cuEventCreate(&pg->p2p_order_ev, 2u);
    uint32_t *ch = g_nccl_p2p.ctrl_host[pg->pg_id];
    if (ch) {
        __atomic_store_n(&ch[1], 0u, __ATOMIC_RELAXED);
        __atomic_store_n(&ch[2], 0u, __ATOMIC_RELAXED);
        __atomic_store_n(&ch[0], gen, __ATOMIC_RELEASE);
    }
    if (st && st->is_cuda && st->cu.loaded && !st->poisoned && g_nccl_p2p.dev_gen[pg->pg_id] &&
        st->cu.cuMemsetD32Async) {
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
    int W = pg->world_size, r = pg->rank;
    if (!pg->is_nccl || !pg->nccl_comm || !st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock || W < 2 ||
        W > RT_P2P_AR_MAX_WORLD)
        goto fallback;
    rt_nccl_p2p_resolve(st);
    RtP2pArGeom gm = {0};
    (void)p2p_as_ar_clamp_geom((int64_t)req_max_bytes, W, (uint8_t *)&gm, (int64_t)sizeof(gm));
    req_max_bytes = (size_t)gm.req_max_bytes;
    int64_t api_ok = (g_nccl_p2p.cuDeviceCanAccessPeer && g_nccl_p2p.cuIpcGetMemHandle &&
                      g_nccl_p2p.cuIpcOpenMemHandle && g_nccl_p2p.cuIpcCloseMemHandle && st->cu.cuDeviceGet &&
                      st->cu.cuMemAlloc_v2 && st->cu.cuMemFree_v2 && st->cu.cuMemsetD32Async &&
                      rt_p2p_ar_ensure_ctrl(st, pg_id))
                         ? 1
                         : 0;
    int64_t agree_mine[4] = {api_ok, (int64_t)req_max_bytes, (int64_t)st->device_id, pg->p2p_ar_ready ? 1 : 0};
    int64_t agree_all[4 * RT_DIST_MAX_WORLD] = {0};
    if (!rt_nccl_host_allgather(st, pg, DT_I64, ncclInt64, 4, agree_mine, agree_all, errcode, errbuf, errsz))
        return false;
    RtP2pArAgreeBuf abuf = {0};
    int64_t agrc = p2p_as_ar_agree_check((const uint8_t *)agree_all, (int64_t)((size_t)(4 * W) * sizeof(int64_t)), W,
                                         (uint8_t *)&abuf, (int64_t)sizeof(abuf));
    if (agrc < 0)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_SCHEDULE_MISMATCH",
                            agrc == -1 ? "DIST_P2P_AR_INIT readiness mismatch across ranks (rank %" PRId64 ")"
                                       : "DIST_P2P_AR_INIT max_bytes mismatch across ranks (rank %" PRId64 ")",
                            abuf.err_rank);
    if (abuf.all_already_ready) {
        if (!rt_p2p_ar_check_ctrl_error(pg, errcode, errbuf, errsz)) return false;
        goto ready_fmt;
    }
    if (!abuf.all_api_ok) goto fallback;
    size_t cta_stride = (size_t)gm.cta_stride, sender_stride = (size_t)gm.sender_stride,
           total_bytes = (size_t)gm.total_bytes;
    CUdevice self_cu = 0;
    bool self_cu_ok = (st->cu.cuDeviceGet(&self_cu, st->device_id) == CUDA_SUCCESS);
    int32_t local_ok = self_cu_ok ? 1 : 0, local_nvlink = local_ok;
    for (int p = 0; local_ok && p < W; ++p) {
        if (p == r) continue;
        CUdevice peer_cu = 0;
        int can = 0, nat = 0;
        if (abuf.all_devs[p] == st->device_id || st->cu.cuDeviceGet(&peer_cu, abuf.all_devs[p]) != CUDA_SUCCESS ||
            g_nccl_p2p.cuDeviceCanAccessPeer(&can, self_cu, peer_cu) != CUDA_SUCCESS || !can) {
            local_ok = local_nvlink = 0;
            break;
        }
        if (!g_nccl_p2p.cuDeviceGetP2PAttribute ||
            g_nccl_p2p.cuDeviceGetP2PAttribute(&nat, RT_CU_P2P_ATTR_NATIVE_ATOMIC, self_cu, peer_cu) != CUDA_SUCCESS ||
            !nat)
            local_nvlink = 0;
    }
    if (local_ok && !rt_p2p_ar_ensure_mod(st, errcode, errbuf, errsz)) local_ok = 0;
    /* On PCIe PHB topologies (native_atomic == 0):
     * - For W >= 3 GPUs, all-to-all GPU->GPU PCIe P2P saturates the CPU root complex, so
     *   Zero-Copy Host-Pinned SHM (DEVICEMAP/DDIO) wins.
     * - For W == 2 GPUs with cuDeviceCanAccessPeer == 1, direct PCIe IPC push (1 posted write,
     *   0 remote reads) beats Host-SHM by 7..32 us across 4KB..512KB; fall back to SHM w2_v4 when
     *   canAccessPeer == 0 or ALIEN_ML_P2P_SHM_W2=1 is explicitly requested. */
    const char *env_shm_w2 = getenv("ALIEN_ML_P2P_SHM_W2");
    int32_t shm_ok_l = (!local_nvlink && W >= 2 && self_cu_ok && rt_p2p_ar_ensure_mod(st, errcode, errbuf, errsz)) ? 1 : 0;
    int32_t pref_shm = (shm_ok_l && (W >= 3 || (W == 2 && env_shm_w2 && strcmp(env_shm_w2, "1") == 0))) ? 1 : 0;
    int32_t topo_mine[3] = {local_ok, local_nvlink, pref_shm ? 2 : shm_ok_l}, topo_all[3 * RT_DIST_MAX_WORLD] = {0};
    if (!rt_nccl_host_allgather(st, pg, DT_I32, ncclInt32, 3, topo_mine, topo_all, errcode, errbuf, errsz)) return false;
    RtP2pArTopoOut tout = {0};
    (void)p2p_as_ar_topo_decide((const uint8_t *)topo_all, (int64_t)((size_t)(3 * W) * sizeof(int32_t)), W,
                                (uint8_t *)&tout, (int64_t)sizeof(tout));
    if (tout.use_shm) {
        bool shm_ok = false;
        if (!rt_p2p_ar_try_init_shm(st, pg, req_max_bytes, cta_stride, sender_stride, total_bytes, &shm_ok, errcode,
                                    errbuf, errsz))
            return false;
        if (shm_ok) {
            pg->p2p_all_nvlink = false;
            rt_p2p_ar_activate_ctrl(st, pg);
            goto ready_fmt;
        }
    }
    CUdeviceptr self_ptr = 0, peers[RT_P2P_AR_MAX_WORLD] = {0};
    typedef struct { int32_t ok, pad; RtCUipcMemHandle ipc; } P2pInitRec;
    P2pInitRec mine = {0}, all_rec[RT_P2P_AR_MAX_WORLD] = {0};
    if (local_ok &&
        (st->cu.cuMemAlloc_v2(&self_ptr, total_bytes) != CUDA_SUCCESS || !self_ptr ||
         st->cu.cuMemsetD32Async(self_ptr, 0u, total_bytes / 4u, st->cu.stream) != CUDA_SUCCESS ||
         rt_cuda_sync(st) != CUDA_SUCCESS || g_nccl_p2p.cuIpcGetMemHandle(&mine.ipc, self_ptr) != CUDA_SUCCESS)) {
        if (self_ptr && !st->poisoned) (void)st->cu.cuMemFree_v2(self_ptr);
        self_ptr = 0;
        local_ok = 0;
    }
    mine.ok = local_ok;
    /* Step 2: Gather readiness + IPC handles across all ranks in one collective agreement. */
    if (!rt_nccl_host_allgather(st, pg, DT_U8, ncclUint8, (int64_t)sizeof(P2pInitRec), &mine, all_rec, errcode, errbuf,
                                errsz)) {
        if (self_ptr && !st->poisoned) (void)st->cu.cuMemFree_v2(self_ptr);
        return false;
    }
    int32_t open_ok = p2p_as_ar_all_ok((const uint8_t *)all_rec, (int64_t)((size_t)W * sizeof(P2pInitRec)), W,
                                       (int64_t)sizeof(P2pInitRec))
                          ? 1
                          : 0;
    if (open_ok) {
        peers[r] = self_ptr;
        for (int p = 0; p < W; ++p)
            if (p != r && (g_nccl_p2p.cuIpcOpenMemHandle(&peers[p], all_rec[p].ipc,
                                                         RT_CU_IPC_MEM_LAZY_ENABLE_PEER_ACCESS) != CUDA_SUCCESS ||
                           !peers[p])) {
                open_ok = 0;
                break;
            }
    }
    /* Step 3: Barrier + confirm every rank opened every peer IPC handle before enabling P2P. */
    int32_t all_open[RT_DIST_MAX_WORLD] = {0};
    bool gathered = rt_nccl_host_allgather(st, pg, DT_I32, ncclInt32, 1, &open_ok, all_open, errcode, errbuf, errsz);
    if (!gathered || !p2p_as_ar_all_ok((const uint8_t *)all_open, (int64_t)((size_t)W * sizeof(int32_t)), W,
                                       (int64_t)sizeof(int32_t))) {
        for (int p = 0; p < W; ++p)
            if (p != r && peers[p] && !st->poisoned) (void)g_nccl_p2p.cuIpcCloseMemHandle(peers[p]);
        if (self_ptr && !st->poisoned) (void)st->cu.cuMemFree_v2(self_ptr);
        if (!gathered) return false;
        goto fallback;
    }
    uint64_t cm[8] = {0,
                      tout.all_nvlink ? 1u : 0u,
                      (uint64_t)W,
                      (uint64_t)req_max_bytes,
                      (uint64_t)sender_stride,
                      (uint64_t)cta_stride,
                      (uint64_t)self_ptr,
                      0};
    (void)w8d_p2p_ar_commit_group((uint8_t *)pg, (int64_t)sizeof(*pg), (const uint8_t *)cm, 64,
                                  (const uint8_t *)peers, (int64_t)sizeof(peers));
    rt_p2p_ar_activate_ctrl(st, pg);
ready_fmt: {
    int64_t fa[8] = {pg->p2p_is_shm ? 1 : 0, pg->world_size, (int64_t)pg->p2p_max_bytes,
                     pg->p2p_all_nvlink ? 1 : 0, 0, 0, 0, 0};
    (void)w8d_p2p_fmt_info(1, (const uint8_t *)fa, 64, NULL, 0, (uint8_t *)payload, (int64_t)payload_sz);
    return true;
}
fallback: {
    int64_t fa[8] = {W, pg->is_nccl ? 1 : 0, 0, 0, 0, 0, 0, 0};
    (void)w8d_p2p_fmt_info(0, (const uint8_t *)fa, 64, NULL, 0, (uint8_t *)payload, (int64_t)payload_sz);
    return true;
}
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
    int64_t tmo_ms = rt_nccl_timeout_override((pg->timeout_ms > 0) ? (int64_t)pg->timeout_ms : 5000);
    float sc_f = (red_op == 1) ? (1.0f / (float)pg->world_size) : 1.0f;
    uint32_t sc_bits = 0;
    memcpy(&sc_bits, &sc_f, sizeof(sc_bits));
    uint64_t meta[8] = {(uint64_t)in_p,
                        (uint64_t)out_p,
                        (uint64_t)g_nccl_p2p.ctrl_dev[pg->pg_id],
                        (uint64_t)g_nccl_p2p.dev_gen[pg->pg_id],
                        (tmo_ms > 0) ? (uint64_t)tmo_ms * 1000000ULL : 0ULL,
                        (uint64_t)(uint32_t)red_op,
                        (uint64_t)sc_bits,
                        0};
    uint64_t kargs[21] = {0};
    int64_t nargs = w8d_p2p_ar_pack_params((const uint8_t *)pg, (int64_t)sizeof(*pg), (const uint8_t *)&lo,
                                           (int64_t)sizeof(lo), (const uint8_t *)meta, (int64_t)sizeof(meta),
                                           (uint8_t *)kargs, (int64_t)sizeof(kargs));
    if (nargs < 0)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "P2P AllReduce param pack failed");
    void *params[21];
    for (int64_t i = 0; i < nargs; ++i) params[i] = &kargs[i];
    CUresult lr = st->cu.cuLaunchKernel(g_nccl_p2p.ar_fns[lo.fn_id], (unsigned)lo.nctas, 1u, 1u, (unsigned)lo.nthreads,
                                        1u, 1u, 0, stream, params, NULL);
    if (lr != CUDA_SUCCESS)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "P2P one-shot AllReduce kernel launch failed: %d",
                            (int)lr);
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
    if (!g_nccl.loaded)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED",
                            "DIST_P2P_ALLREDUCE requires an active nccl process group");
    if (!st || !st->is_cuda || !st->cu.loaded)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "DIST_P2P_ALLREDUCE requires --backend cuda");
    int64_t rop_p = p2p_as_parse_redop((const uint8_t *)(op_str ? op_str : ""), op_str ? (int64_t)strlen(op_str) : 0);
    if (rop_p < 0)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "unsupported P2P allreduce op: %s", op_str);
    int red_op = (int)(rop_p & 255);
    ncclRedOp_t nop = (ncclRedOp_t)(rop_p >> 8);
    RtSlot *in = rt_lookup_handle(st, in_h), *out = rt_lookup_handle(st, out_h);
    RtP2pSlotDesc ds[2];
    rt_p2p_fill_slot(&ds[0], in);
    rt_p2p_fill_slot(&ds[1], out);
    int64_t rt_pl[4] = {0};
    int64_t prc = w8d_p2p_ar_stream_plan((const uint8_t *)pg, (int64_t)sizeof(*pg), (const uint8_t *)ds,
                                         (int64_t)sizeof(ds), (uint8_t *)rt_pl, 32);
    if (prc == -1)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED",
                            "DIST_P2P_ALLREDUCE requires an active nccl process group");
    if (prc == -2) return rt_dist_errf(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale handle in DIST_P2P_ALLREDUCE");
    if (prc < 0)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                            prc == -4 ? "unsupported dtype in DIST_P2P_ALLREDUCE"
                                      : "DIST_P2P_ALLREDUCE requires matching CUDA slots");
    CUstream stream = st->cu.stream;
    if (rt_pl[0] == 0) {
        snprintf(payload, payload_sz, "noop");
        return true;
    }
    if (rt_pl[0] == 1 || rt_pl[0] == 2) {
        if (rt_pl[0] == 1 && (st->cu.cuMemcpyDtoDAsync_v2 || st->cu.cuMemcpyDtoD_v2)) {
            CUresult cr = rt_p2p_d2d(st, out->dev_ptr, in->dev_ptr, (size_t)rt_pl[2], stream);
            if (cr != CUDA_SUCCESS)
                return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "local copy failed in DIST_P2P_ALLREDUCE: %d",
                                    (int)cr);
        }
        snprintf(payload, payload_sz, "local");
        return true;
    }
    if (rt_p2p_ar_eligible(pg, in, red_op)) {
        if (!rt_p2p_ar_launch_on_stream(st, pg, in, out, red_op, stream, errcode, errbuf, errsz)) return false;
        snprintf(payload, payload_sz, "p2p");
        return true;
    }
    if (g_nccl.ncclAllReduce((const void *)(uintptr_t)in->dev_ptr, (void *)(uintptr_t)out->dev_ptr, (size_t)in->numel,
                             (ncclDataType_t)rt_pl[1], nop, pg->nccl_comm, stream) != ncclSuccess) {
        if (!st->cu.is_capturing) rt_nccl_abort_comm(pg);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_NCCL",
                            "ncclAllReduce fallback failed in DIST_P2P_ALLREDUCE");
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

/* Bounded drain of pg->nccl_comm_stream up to timeout_ms (+5000 ms abort grace if abort_on_timeout). */
static bool rt_nccl_comm_drain_bounded_ex(RtState *st, RtDistGroup *pg, int64_t timeout_ms, bool abort_on_timeout,
                                          bool *out_idle, char *errcode, char *errbuf, size_t errsz) {
    if (!pg || !pg->nccl_comm_stream) {
        if (out_idle) *out_idle = true;
        return true;
    }
    int64_t tmo = rt_nccl_timeout_override(timeout_ms);
    if (tmo <= 0) tmo = timeout_ms;
    return rt_p2p_bounded_wait(st, pg, pg->nccl_comm_stream, NULL, tmo, (abort_on_timeout ? 1 : 0) | 4, out_idle,
                               "nccl_comm_stream drain", errcode, errbuf, errsz);
}

static bool rt_nccl_comm_drain_bounded(RtState *st, RtDistGroup *pg, int64_t timeout_ms, bool abort_on_timeout,
                                       char *errcode, char *errbuf, size_t errsz) {
    return rt_nccl_comm_drain_bounded_ex(st, pg, timeout_ms, abort_on_timeout, NULL, errcode, errbuf, errsz);
}

/* Aborts pg after a partial async failure and drains pg->nccl_comm_stream boundedly so
 * half-launched NCCL kernels exit before callers reuse or free send/recv buffers. */
static void rt_nccl_comm_abort_drain(RtState *st, RtDistGroup *pg) {
    rt_nccl_abort_comm(pg);
    if (!pg || !pg->nccl_comm_stream || !st || !st->is_cuda || !st->cu.loaded || st->poisoned) return;
    if (!rt_nccl_comm_drain_bounded(st, pg, 5000, false, NULL, NULL, 0)) st->poisoned = true;
}

/* Returns true if `stream` can be recorded into slot's waited-stream table (already present or < 16),
 * and when do_write is true records exact per-stream wait tracking on comm_done event `slot`. */
static inline bool rt_nccl_slot_track_stream(RtDistGroup *pg, int slot, CUstream stream, bool do_write, char *errcode,
                                             char *errbuf, size_t errsz) {
    uint8_t bit = (uint8_t)(1u << slot);
    int64_t n = p2p_as_wait_slot_add((uint8_t *)pg->nccl_waited_streams[slot], 128, pg->nccl_waited_nstreams[slot],
                                     (int64_t)(pg->nccl_waited_mask & bit) | (do_write ? (1LL << 16) : 0),
                                     (int64_t)(uintptr_t)stream);
    if (n < 0)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                            "too many distinct streams waiting on comm slot %d (max 16)", slot);
    if (do_write) {
        pg->nccl_waited_nstreams[slot] = (uint8_t)n;
        pg->nccl_waited_mask |= bit;
        pg->nccl_compute_waited = true;
    }
    return true;
}

static inline bool rt_nccl_slot_can_track_stream(const RtDistGroup *pg, int slot, CUstream stream, char *ec, char *eb,
                                                 size_t es) {
    return rt_nccl_slot_track_stream((RtDistGroup *)pg, slot, stream, false, ec, eb, es);
}

static inline bool rt_nccl_mark_slot_waited(RtDistGroup *pg, int slot, CUstream stream, char *ec, char *eb, size_t es) {
    return rt_nccl_slot_track_stream(pg, slot, stream, true, ec, eb, es);
}

/* Returns true iff `stream` explicitly waited on comm_done event `slot`. */
static inline bool rt_nccl_slot_waited_by_stream(const RtDistGroup *pg, int slot, CUstream stream) {
    return p2p_as_wait_slot_has((const uint8_t *)pg->nccl_waited_streams[slot], 128, pg->nccl_waited_nstreams[slot],
                                (int64_t)(pg->nccl_waited_mask & (uint8_t)(1u << slot)),
                                (int64_t)(uintptr_t)stream) != 0;
}

/* Bounded wait for one recorded comm_done event slot (does not wait on later unwaited ops). */
static bool rt_nccl_comm_wait_event_bounded(RtState *st, RtDistGroup *pg, int ev_slot, int64_t timeout_ms,
                                            bool abort_on_timeout, char *errcode, char *errbuf, size_t errsz) {
    if (!pg || ev_slot < 0 || ev_slot >= RT_NCCL_COMM_EV_SLOTS || !pg->nccl_ev_done[ev_slot]) return true;
    int64_t tmo = rt_nccl_timeout_override(timeout_ms);
    if (tmo <= 0) tmo = timeout_ms;
    return rt_p2p_bounded_wait(st, pg, NULL, pg->nccl_ev_done[ev_slot], tmo, abort_on_timeout ? 1 : 0, NULL,
                               "nccl_comm event wait", errcode, errbuf, errsz);
}

/* Bounded drain of active per-PG nccl_comm_stream(s) honoring pg->timeout_ms.
 * Another in-process context's comm stream (possibly on another CUDA context) is never drained or aborted.
 * When only_waited is true (used by rt_cuda_sync), waits only on the specific comm_done event slot(s)
 * that st->cu.stream actually waited on (never blocking on later unwaited collectives on comm_stream). */
static bool rt_dist_sync_comm_streams(RtState *st, bool abort_on_timeout, bool only_waited,
                                      char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_capturing || g_nccl_comm_stream_active <= 0) return true;
    if (st->poisoned) return rt_dist_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "session is poisoned");
    rt_nccl_p2p_resolve(st);
    int64_t items[RT_MAX_DIST_GROUPS * RT_NCCL_COMM_EV_SLOTS][3];
    int64_t n = w8d_p2p_comm_sync_plan((const uint8_t *)g_dist_groups, (int64_t)sizeof(g_dist_groups),
                                       (int64_t)(uintptr_t)g_rt_reg_owner, (int64_t)(uintptr_t)st->cu.stream,
                                       only_waited ? 1 : 0, (uint8_t *)items, (int64_t)sizeof(items));
    for (int64_t k = 0; k < n; ++k) {
        RtDistGroup *pg = &g_dist_groups[items[k][0]];
        int s = (int)items[k][1];
        if (s >= 0) {
            /* Skip slots not waited on by st->cu.stream so unrelated streams never abort collectives. */
            if (!rt_nccl_slot_waited_by_stream(pg, s, st->cu.stream)) continue;
            if (!rt_nccl_comm_wait_event_bounded(st, pg, s, items[k][2], abort_on_timeout, errcode, errbuf, errsz))
                return false;
            (void)w8d_p2p_comm_slot_ctrl((uint8_t *)pg, (int64_t)sizeof(*pg), s, 0);
        } else {
            if (!rt_nccl_comm_drain_bounded(st, pg, items[k][2], abort_on_timeout, errcode, errbuf, errsz))
                return false;
            (void)w8d_p2p_comm_slot_ctrl((uint8_t *)pg, (int64_t)sizeof(*pg), 0, 1);
        }
    }
    return true;
}

/* Orders a blocking collective on st->cu.stream after any in-flight async op on pg->nccl_comm_stream. */
static bool rt_nccl_comm_order_sync_op(RtState *st, RtDistGroup *pg, char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_capturing || !pg || !pg->nccl_comm_stream) return true;
    int64_t slot = w8d_p2p_comm_slot_ctrl((uint8_t *)pg, (int64_t)sizeof(*pg), 0, 4);
    if (slot < 0 || !st->cu.cuStreamWaitEvent) return true;
    if (!rt_nccl_slot_track_stream(pg, (int)slot, st->cu.stream, false, errcode, errbuf, errsz)) return false;
    CUresult er = st->cu.cuStreamWaitEvent(st->cu.stream, pg->nccl_ev_done[slot], 0u);
    if (er != CUDA_SUCCESS)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "cuStreamWaitEvent ordering sync collective failed (%d)",
                            (int)er);
    return rt_nccl_slot_track_stream(pg, (int)slot, st->cu.stream, true, errcode, errbuf, errsz);
}

static void rt_nccl_comm_free_group(RtState *st, RtDistGroup *pg) {
    if (!pg) return;
    bool can_cu = st && st->is_cuda && st->cu.loaded && !st->poisoned && !st->cu.is_capturing && !st->cu.capture_stuck;
    RtW8dP2pCommFree cf;
    (void)w8d_p2p_comm_collect_free((uint8_t *)pg, (int64_t)sizeof(*pg), 0, (uint8_t *)&cf, (int64_t)sizeof(cf));
    bool drained = true;
    if (cf.had_stream && can_cu) {
        if (cf.aborted) {
            if (pg->nccl_comm) rt_nccl_abort_comm(pg);
            int64_t tmo = rt_nccl_timeout_override(5000);
            if (tmo <= 0 || tmo > 5000) tmo = 5000;
            drained = rt_p2p_bounded_wait(st, pg, pg->nccl_comm_stream, NULL, tmo, 4, NULL, "nccl_comm_stream drain",
                                          NULL, NULL, 0);
            if (!drained) st->poisoned = true;
        } else {
            bool idle = false;
            (void)rt_nccl_comm_drain_bounded_ex(st, pg, cf.timeout_ms, true, &idle, NULL, NULL, 0);
            drained = idle && !st->poisoned;
        }
    }
    bool free_ok = can_cu && drained && !st->poisoned;
    (void)w8d_p2p_comm_collect_free((uint8_t *)pg, (int64_t)sizeof(*pg), 1, (uint8_t *)&cf, (int64_t)sizeof(cf));
    if (free_ok && st->cu.cuMemFree_v2) {
        if (cf.bf16_send) (void)st->cu.cuMemFree_v2((CUdeviceptr)cf.bf16_send);
        if (cf.bf16_recv) (void)st->cu.cuMemFree_v2((CUdeviceptr)cf.bf16_recv);
    }
    /* Context-owned st->cu.dist_bf16_cast_mod stays resident until rt_cuda_destroy. */
    if (free_ok && st->cu.cuEventDestroy_v2) {
        if (cf.ev_ready) (void)st->cu.cuEventDestroy_v2((CUevent)(uintptr_t)cf.ev_ready);
        for (int64_t i = 0; i < cf.n_done; ++i)
            (void)st->cu.cuEventDestroy_v2((CUevent)(uintptr_t)cf.ev_done[i]);
    }
    if (cf.comm_stream) {
        if (free_ok && st->cu.cuStreamDestroy_v2) (void)st->cu.cuStreamDestroy_v2((CUstream)(uintptr_t)cf.comm_stream);
        if (g_nccl_comm_stream_active > 0) g_nccl_comm_stream_active--;
    }
}

static bool rt_nccl_comm_ensure_stream(RtState *st, RtDistGroup *pg, char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || !pg || !pg->is_nccl)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                            "dedicated NCCL comm stream requires a CUDA NCCL process group");
    if (!st->cu.cuStreamCreate || !st->cu.cuEventCreate || !st->cu.cuEventRecord || !st->cu.cuStreamWaitEvent)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "CUDA stream/event driver symbols unavailable");
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.cuStreamQuery || !g_nccl_p2p.cuEventQuery)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA",
                            "dedicated NCCL comm stream requires cuStreamQuery and cuEventQuery");
    if (!pg->nccl_comm_stream) {
        CUresult sr = (CUresult)999;
        int lp = 0, gp = 0;
        if (g_nccl_p2p.cuCtxGetStreamPriorityRange && g_nccl_p2p.cuStreamCreateWithPriority &&
            g_nccl_p2p.cuCtxGetStreamPriorityRange(&lp, &gp) == CUDA_SUCCESS)
            sr = g_nccl_p2p.cuStreamCreateWithPriority(&pg->nccl_comm_stream, 1u, gp);
        if (sr != CUDA_SUCCESS || !pg->nccl_comm_stream) sr = st->cu.cuStreamCreate(&pg->nccl_comm_stream, 1u);
        if (sr != CUDA_SUCCESS || !pg->nccl_comm_stream)
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "failed to create nccl_comm_stream (%d)", (int)sr);
        g_nccl_comm_stream_active++;
        g_rt_dist_sync_comm_fn = rt_dist_sync_comm_streams;
    }
    CUevent *evs[RT_NCCL_COMM_EV_SLOTS + 1] = {&pg->nccl_ev_compute_ready};
    for (int i = 0; i < RT_NCCL_COMM_EV_SLOTS; ++i) evs[i + 1] = &pg->nccl_ev_done[i];
    for (int i = 0; i < RT_NCCL_COMM_EV_SLOTS + 1; ++i) {
        if (*evs[i]) continue;
        CUresult er = st->cu.cuEventCreate(evs[i], 2u);
        if (er != CUDA_SUCCESS || !*evs[i]) {
            rt_nccl_comm_free_group(st, pg);
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "failed to create comm event %d (%d)", i, (int)er);
        }
        if (i > 0) pg->nccl_ev_done_recorded[i - 1] = false;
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
    if (!st->cu.cuMemAlloc_v2 || !st->cu.cuMemFree_v2)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "cuMemAlloc_v2 unavailable for BF16 comm staging");
    /* Bounded drain before releasing old staging buffers so no in-flight kernel aliases them
     * and a dead/unmatched peer cannot hang resize. */
    if (pg->nccl_comm_stream && (pg->bf16_send_buf || pg->bf16_recv_buf) &&
        !rt_nccl_comm_drain_bounded(st, pg, pg->timeout_ms > 0 ? (int64_t)pg->timeout_ms : 30000, true, errcode, errbuf,
                                    errsz))
        return false;
    CUdeviceptr *bs[2] = {&pg->bf16_send_buf, &pg->bf16_recv_buf};
    size_t *cs[2] = {&pg->bf16_send_cap, &pg->bf16_recv_cap};
    for (int i = 0; i < 2; ++i) {
        if (*bs[i]) (void)st->cu.cuMemFree_v2(*bs[i]);
        *bs[i] = 0;
        *cs[i] = 0;
    }
    CUdeviceptr nb[2] = {0, 0};
    if (st->cu.cuMemAlloc_v2(&nb[0], aligned) != CUDA_SUCCESS || !nb[0] ||
        st->cu.cuMemAlloc_v2(&nb[1], aligned) != CUDA_SUCCESS || !nb[1]) {
        if (nb[0]) (void)st->cu.cuMemFree_v2(nb[0]);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "OOM allocating BF16 comm staging (%zu bytes)", aligned);
    }
    for (int i = 0; i < 2; ++i) {
        *bs[i] = nb[i];
        *cs[i] = aligned;
    }
    return true;
}

static bool rt_nccl_comm_launch_cast(RtState *st, CUfunction fn, CUdeviceptr src, CUdeviceptr dst,
                                     uint64_t n, CUstream stream,
                                     char *errcode, char *errbuf, size_t errsz) {
    if (n == 0) return true;
    unsigned int blocks = (unsigned int)p2p_as_cast_grid((int64_t)src, (int64_t)dst, (int64_t)n);
    void *params[3] = {&src, &dst, &n};
    CUresult r = st->cu.cuLaunchKernel(fn, blocks, 1u, 1u, 256u, 1u, 1u, 0u, stream, params, NULL);
    if (r != CUDA_SUCCESS)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "BF16 wire cast kernel launch failed (%d)", (int)r);
    return true;
}

static bool rt_nccl_comm_parse_wire_prec(const char *s, bool *out_bf16, char *errcode, char *errbuf, size_t errsz) {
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
    return pg && (!pg->nccl_comm_stream ||
                  rt_nccl_comm_drain_bounded(st, pg, pg->timeout_ms > 0 ? (int64_t)pg->timeout_ms : 30000, true,
                                             errcode, errbuf, errsz));
}

static bool rt_nccl_comm_wait(RtState *st, int pg_id, int ev_slot, char *errcode, char *errbuf, size_t errsz) {
    if (dist_reject_capture(st, errcode, errbuf, errsz)) return false;
    if (ev_slot < 0 || ev_slot >= RT_NCCL_COMM_EV_SLOTS)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "ev_slot %d out of range [0, %d)", ev_slot,
                            RT_NCCL_COMM_EV_SLOTS);
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!pg->nccl_comm_stream || !pg->nccl_ev_done[ev_slot] || !pg->nccl_ev_done_recorded[ev_slot])
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                            "DIST_COMM_WAIT: event slot %d has no recorded async op", ev_slot);
    if (!rt_nccl_slot_track_stream(pg, ev_slot, st->cu.stream, false, errcode, errbuf, errsz)) return false;
    CUresult r = st->cu.cuStreamWaitEvent(st->cu.stream, pg->nccl_ev_done[ev_slot], 0u);
    if (r != CUDA_SUCCESS)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "cuStreamWaitEvent on comm_done[%d] failed (%d)",
                            ev_slot, (int)r);
    return rt_nccl_slot_track_stream(pg, ev_slot, st->cu.stream, true, errcode, errbuf, errsz);
}

/* Returns true if two non-empty CUDA device byte ranges [a0, a0+an) and [b0, b0+bn) overlap. */
static inline bool rt_nccl_dev_ranges_overlap(CUdeviceptr a0, size_t an, CUdeviceptr b0, size_t bn) {
    return p2p_as_dev_ranges_overlap((int64_t)a0, (int64_t)an, (int64_t)b0, (int64_t)bn) != 0;
}

/* Maps p2p_as_comm_plan / p2p_as_comm_a2av_plan negative error codes to exact runtime errcode/errbuf. */
static bool rt_nccl_comm_plan_fail(int64_t rc, const char *verb, char *errcode, char *errbuf, size_t errsz) {
    const char *ec = rc == -1 ? "ERR_STALE_HANDLE"
                              : ((rc == -11 || rc == -12 || rc == -24)
                                     ? "ERR_SHAPE"
                                     : (rc == -21 ? "ERR_DTYPE"
                                                  : (rc == -13 ? "ERR_NO_CUDA"
                                                               : (rc == -15 ? "ERR_UNSUPPORTED"
                                                                            : (rc == -16 ? "ERR_DIST_NCCL"
                                                                                         : "ERR_INVALID_ARG")))));
    return rt_dist_errf(errcode, errbuf, errsz, ec, "%s validation failed (%" PRId64 ")", verb, rc);
}

/* Shared preamble + execution for ALLTOALL_ASYNC (kind=2), ALLTOALLV_ASYNC (kind=3), ALLREDUCE_ASYNC (kind=4):
 *   - Enforces CUDA Graph capture safety (dist_reject_capture).
 *   - Uses compute->comm GPU event handoff (nccl_ev_compute_ready), ev_slot reset, and records nccl_ev_done[ev_slot].
 *   - Performs stream-ordered local self-slice D2D copy and grouped ncclSend/ncclRecv for remote peers.
 *   - Collective contract: callers must ensure pairwise split/dtype symmetry across all ranks. */
static bool rt_nccl_comm_run_async(RtState *st, int pg_id, int kind, const char *verb, uint64_t in_h, uint64_t out_h,
                                   int world_size, const int64_t *send_splits, const int64_t *recv_splits,
                                   ncclRedOp_t nop, bool wire_bf16, int ev_slot, char *errcode, char *errbuf,
                                   size_t errsz) {
    if (dist_reject_capture(st, errcode, errbuf, errsz)) return false;
    if (ev_slot < 0 || ev_slot >= RT_NCCL_COMM_EV_SLOTS)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "ev_slot %d out of range [0, %d)", ev_slot,
                            RT_NCCL_COMM_EV_SLOTS);
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg || !rt_nccl_comm_ensure_stream(st, pg, errcode, errbuf, errsz)) return false;
    int W = pg->world_size;
    if (kind == 3 && (!send_splits || !recv_splits || world_size != W || W <= 0 || W > RT_DIST_MAX_WORLD))
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "%s invalid world_size or NULL splits", verb);
    RtSlot *in = rt_lookup_handle(st, in_h), *out = rt_lookup_handle(st, out_h);
    RtP2pA2avIn ain = {.in = {kind, W, pg->rank, W, ev_slot, wire_bf16 ? 1 : 0,
                              kind == 4 ? 1 : (g_nccl_p2p.p2p_ok ? 1 : 0),
                              kind == 4 ? 1 : (st->cu.cuMemcpyDtoDAsync_v2 ? 1 : 0), 1, (int64_t)in_h, (int64_t)out_h}};
    rt_p2p_fill_slot(&ain.slots[0], in);
    rt_p2p_fill_slot(&ain.slots[1], out);
    int64_t so_pack[4 * RT_DIST_MAX_WORLD];
    RtP2pA2avOut aout = {0};
    int64_t rc;
    if (kind == 3) {
        memcpy(so_pack, send_splits, (size_t)W * sizeof(int64_t));
        memcpy(so_pack + W, recv_splits, (size_t)W * sizeof(int64_t));
        rc = p2p_as_comm_a2av_plan((const uint8_t *)&ain, (int64_t)sizeof(ain), (const uint8_t *)so_pack,
                                   (int64_t)((size_t)(2 * W) * sizeof(int64_t)), (uint8_t *)&aout,
                                   (int64_t)sizeof(aout));
        memcpy(so_pack + 2 * W, aout.send_off, (size_t)W * sizeof(int64_t));
        memcpy(so_pack + 3 * W, aout.recv_off, (size_t)W * sizeof(int64_t));
    } else
        rc = p2p_as_comm_plan((const uint8_t *)&ain.in, (int64_t)sizeof(ain.in), (const uint8_t *)ain.slots,
                              (int64_t)sizeof(ain.slots), (uint8_t *)&aout.out, (int64_t)sizeof(aout.out));
    if (rc < 0) return rt_nccl_comm_plan_fail(rc, verb, errcode, errbuf, errsz);
    const RtP2pCommOut *cout = &aout.out;
    bool do_cast = cout->do_cast != 0;
    if (do_cast && cout->stage_bytes > 0 &&
        (!rt_nccl_comm_require_bf16_group(st, pg, errcode, errbuf, errsz) ||
         !rt_nccl_comm_ensure_bf16_bufs(st, pg, (size_t)(uint64_t)cout->stage_bytes, errcode, errbuf, errsz)))
        return false;
    CUstream cs = pg->nccl_comm_stream;
    if (st->cu.cuEventRecord(pg->nccl_ev_compute_ready, st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuStreamWaitEvent(cs, pg->nccl_ev_compute_ready, 0u) != CUDA_SUCCESS)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "%s compute_ready handoff failed", verb);
    if (w8d_p2p_comm_slot_ctrl((uint8_t *)pg, (int64_t)sizeof(*pg), ev_slot, 2) > 0) {
        if (!rt_nccl_comm_wait_event_bounded(st, pg, ev_slot, pg->timeout_ms > 0 ? (int64_t)pg->timeout_ms : 30000,
                                             true, errcode, errbuf, errsz))
            return false;
        (void)w8d_p2p_comm_slot_ctrl((uint8_t *)pg, (int64_t)sizeof(*pg), ev_slot, 0);
    }
    int64_t stot = cout->send_tot, rtot = cout->recv_tot;
    if (stot > 0 || rtot > 0) {
        CUdeviceptr sb = do_cast ? pg->bf16_send_buf : in->dev_ptr, rb = do_cast ? pg->bf16_recv_buf : out->dev_ptr;
        ncclDataType_t wndt = do_cast ? ncclBfloat16 : (ncclDataType_t)cout->ndt;
        int64_t es = do_cast ? 2 : (int64_t)rt_dtype_size(in->dtype);
        if (do_cast && stot > 0 &&
            !rt_nccl_comm_launch_cast(st, pg->fn_f32_to_bf16, in->dev_ptr, sb, (uint64_t)stot, cs, errcode, errbuf,
                                      errsz))
            goto fail;
        if (kind == 4) {
            if (W == 1) {
                if (sb != rb) {
                    size_t nb = do_cast ? (size_t)stot * 2u : in->nbytes;
                    CUresult cr = CUDA_SUCCESS;
                    if (st->cu.cuMemcpyDtoDAsync_v2) {
                        cr = st->cu.cuMemcpyDtoDAsync_v2(rb, sb, nb, cs);
                    } else if (st->cu.cuMemcpyDtoD_v2) {
                        int64_t cap = pg->timeout_ms > 0 ? (int64_t)pg->timeout_ms : 30000;
                        if (!rt_nccl_comm_drain_bounded(st, pg, cap, true, errcode, errbuf, errsz)) return false;
                        cr = st->cu.cuMemcpyDtoD_v2(rb, sb, nb);
                    } else {
                        rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "%s requires cuMemcpyDtoDAsync_v2", verb);
                        goto fail;
                    }
                    if (cr != CUDA_SUCCESS) {
                        rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "%s W=1 copy failed (%d)", verb, (int)cr);
                        goto fail;
                    }
                }
            } else if (g_nccl.ncclAllReduce((const void *)(uintptr_t)sb, (void *)(uintptr_t)rb, (size_t)stot, wndt, nop,
                                            pg->nccl_comm, cs) != ncclSuccess) {
                rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_NCCL", "%s ncclAllReduce failed", verb);
                goto fail;
            }
        } else {
            struct {
                uint64_t hdr[4];
                RtW8dP2pXfer ops[RT_DIST_MAX_WORLD];
            } plan;
            uint64_t meta[8] = {(uint64_t)(kind == 3 ? 3 : 1),
                                (uint64_t)W,
                                (uint64_t)pg->rank,
                                (uint64_t)sb,
                                (uint64_t)rb,
                                (uint64_t)es,
                                (uint64_t)(kind == 3 ? 0 : stot / (int64_t)W),
                                0};
            if (w8d_p2p_build_a2a_ops((const uint8_t *)meta, 64, (const uint8_t *)so_pack,
                                      kind == 3 ? (int64_t)((size_t)(4 * W) * sizeof(int64_t)) : 0, (uint8_t *)&plan,
                                      (int64_t)sizeof(plan)) < 0)
                goto fail;
            if (plan.hdr[2] > 0 &&
                st->cu.cuMemcpyDtoDAsync_v2((CUdeviceptr)plan.hdr[0], (CUdeviceptr)plan.hdr[1], (size_t)plan.hdr[2],
                                            cs) != CUDA_SUCCESS) {
                rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "%s local copy failed", verb);
                goto fail;
            }
            if ((kind == 3 ? cout->need_p2p != 0 : W > 1) &&
                !rt_p2p_exec_nccl_xfers(pg, plan.ops, (int64_t)plan.hdr[3], wndt, cs, kind != 3)) {
                rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_NCCL", "%s NCCL grouped send/recv failed", verb);
                goto fail;
            }
        }
        if (do_cast && rtot > 0 &&
            !rt_nccl_comm_launch_cast(st, pg->fn_bf16_to_f32, rb, out->dev_ptr, (uint64_t)rtot, cs, errcode, errbuf,
                                      errsz))
            goto fail;
    }
    if (st->cu.cuEventRecord(pg->nccl_ev_done[ev_slot], cs) != CUDA_SUCCESS) {
        rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "cuEventRecord comm_done[%d] failed", ev_slot);
        goto fail;
    }
    (void)w8d_p2p_comm_slot_ctrl((uint8_t *)pg, (int64_t)sizeof(*pg), ev_slot, 3);
    return true;
fail:
    rt_nccl_comm_abort_drain(st, pg);
    return false;
}

static inline bool rt_nccl_comm_alltoall_async(RtState *st, int pg_id, uint64_t in_h, uint64_t out_h, bool wire_bf16,
                                               int ev_slot, char *errcode, char *errbuf, size_t errsz) {
    return rt_nccl_comm_run_async(st, pg_id, 2, "DIST_ALLTOALL_ASYNC", in_h, out_h, 0, NULL, NULL, ncclSum, wire_bf16,
                                  ev_slot, errcode, errbuf, errsz);
}

static inline bool rt_nccl_comm_alltoallv_async(RtState *st, int pg_id, uint64_t in_h, uint64_t out_h,
                                                int world_size, const int64_t *send_splits, const int64_t *recv_splits,
                                                bool wire_bf16, int ev_slot, char *errcode, char *errbuf,
                                                size_t errsz) {
    return rt_nccl_comm_run_async(st, pg_id, 3, "DIST_ALLTOALLV_ASYNC", in_h, out_h, world_size, send_splits,
                                  recv_splits, ncclSum, wire_bf16, ev_slot, errcode, errbuf, errsz);
}

/* Packs verb + toks[3..ntoks-1] into a flat stack buffer + RtW8dSpan table for Alien-S dispatch parsing. */
static size_t rt_w8d_pack_toks(const char *verb, char **toks, int ntoks, int max_toks, uint8_t *flat, size_t fcap,
                               RtW8dSpan *spans) {
    size_t pos = 0;
    int cnt = 1 + (ntoks > 3 ? ntoks - 3 : 0);
    if (cnt > max_toks) cnt = max_toks;
    for (int i = 0; i < cnt; ++i) {
        const char *s = (i == 0) ? verb : toks[2 + i];
        size_t sl = s ? strlen(s) : 0;
        if (sl > 31 || pos + sl > fcap) {
            spans[i] = (RtW8dSpan){(uint32_t)pos, (pos < fcap) ? 1u : 0u};
            if (pos < fcap) flat[pos++] = (uint8_t)'!';
        } else {
            spans[i] = (RtW8dSpan){(uint32_t)pos, (uint32_t)sl};
            if (sl > 0) memcpy(flat + pos, s, sl);
            pos += sl;
        }
    }
    return pos;
}

/* -------------------------------------------------------------------------
 * Wire dispatch (0 = not a P2P verb, 1 = OK with payload, -1 = error)
 * ------------------------------------------------------------------------- */

RT_NOINLINE static int rt_nccl_p2p_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                                char *payload, size_t payload_sz, char *errcode, char *errbuf,
                                                size_t errsz) {
    if (strncmp(verb, "DIST_", 5) != 0) return 0;
    payload[0] = '\0';
    uint8_t flat[384];
    RtW8dSpan spans[12] = {0};
    size_t flen = rt_w8d_pack_toks(verb, toks, ntoks, 12, flat, sizeof(flat), spans);
    RtW8dP2pReq req = {.ntoks = ntoks};
    int64_t vid = w8d_p2p_parse_dispatch(flat, (int64_t)flen, (const uint8_t *)spans, (int64_t)sizeof(spans),
                                         (uint8_t *)&req, (int64_t)sizeof(req));
    if (vid == 0) return 0;
    if (vid < 0) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "%s invalid argument count or format", verb);
        return -1;
    }
    int pg_id = (int)req.pg_id;
    uint64_t out_h = 0;
    switch ((int)vid) {
    case 1:
    case 2:
    case 3:
        if (!rt_nccl_sendrecv(st, pg_id, vid == 2 ? -1 : (int)req.a0, vid == 2 ? 0 : (uint64_t)req.h0,
                              vid == 1 ? -1 : (int)(vid == 2 ? req.a0 : req.a1),
                              vid == 1 ? DT_F32 : (RtDtype)req.a2, vid == 1 ? 0 : (vid == 2 ? req.a1 : req.aux0),
                              &out_h, errcode, errbuf, errsz))
            return -1;
        snprintf(payload, payload_sz, "%" PRIu64, vid == 1 ? UINT64_C(0) : out_h);
        return 1;
    case 4:
        if (!rt_nccl_alltoall(st, pg_id, req.seq, (uint64_t)req.h0, (uint64_t)req.h1, &out_h, errcode, errbuf, errsz))
            return -1;
        snprintf(payload, payload_sz, "%" PRIu64, out_h);
        return 1;
    case 5: {
        int sub_rank = -1, sub_world = 0;
        if (!rt_nccl_split(st, pg_id, (int)req.a0, (int)req.a1, (int)req.a2, &sub_rank, &sub_world, errcode, errbuf,
                           errsz))
            return -1;
        snprintf(payload, payload_sz, "%d %d %d", sub_rank >= 0 ? (int)req.a0 : -1, sub_rank, sub_world);
        return 1;
    }
    case 6:
        return rt_p2p_ar_init(st, pg_id, (size_t)(uint64_t)req.a0, payload, payload_sz, errcode, errbuf, errsz) ? 1 : -1;
    case 7:
    case 16: {
        if (!rt_dist_group_live(pg_id)) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid or inactive pg_id %d", pg_id);
            return -1;
        }
        const RtDistGroup *pg = &g_dist_groups[pg_id];
        if (vid == 7) {
            uint32_t *ch = g_nccl_p2p.ctrl_host[pg_id];
            int64_t fa[8] = {pg->p2p_ar_ready ? 1 : 0, pg->p2p_ar_ready ? (pg->p2p_is_shm ? 2 : 1) : 0, pg->world_size,
                             pg->rank, (int64_t)pg->p2p_max_bytes,
                             ch ? (int64_t)__atomic_load_n(&ch[1], __ATOMIC_ACQUIRE) : 0,
                             ch ? (int64_t)__atomic_load_n(&ch[2], __ATOMIC_ACQUIRE) : 0, 0};
            (void)w8d_p2p_fmt_info(2, (const uint8_t *)fa, 64, NULL, 0, (uint8_t *)payload, (int64_t)payload_sz);
        } else {
            rt_nccl_p2p_resolve(st);
            int live = 0;
            for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) live += rt_dist_group_live(i) ? 1 : 0;
            char osb[320] = {0};
            rt_os_pg_info(st, pg, osb, sizeof(osb));
            int64_t fa[8] = {pg->rank, pg->world_size, pg->is_nccl ? 1 : 0, pg->aborted ? 1 : 0, g_nccl_p2p.version,
                             g_nccl_p2p.p2p_ok ? 1 : 0, live,
                             (int64_t)((uint64_t)(pg->nccl_comm_stream ? 1u : 0u) | ((uint64_t)pg->fx_graph_ok << 32))};
            (void)w8d_p2p_fmt_info(3, (const uint8_t *)fa, 64, (const uint8_t *)osb, (int64_t)strlen(osb),
                                   (uint8_t *)payload, (int64_t)payload_sz);
        }
        return 1;
    }
    case 8:
        return rt_p2p_allreduce_stream(st, pg_id, (uint64_t)req.h0, (uint64_t)req.h1, toks[6], payload, payload_sz,
                                       errcode, errbuf, errsz)
                   ? 1
                   : -1;
    case 10: {
        int kind = RT_DIST_FAULT_NONE, frank = -1;
        if (!rt_dist_fault_parse(toks[3], &kind, &frank)) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DIST_FAULT expects valid fault spec");
            return -1;
        }
        g_dist_fault.armed_kind = kind;
        g_dist_fault.armed_rank = frank;
        snprintf(payload, payload_sz, "armed=%s", toks[3]);
        return 1;
    }
    case 11: {
        if (dist_reject_capture(st, errcode, errbuf, errsz)) return -1;
        RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
        if (!pg || !rt_nccl_comm_ensure_stream(st, pg, errcode, errbuf, errsz)) return -1;
        char ec[32], eb[128];
        bool bf16_ok = (!pg->is_nccl || (pg->ptx_group_caps & RT_DIST_CAP_BF16_CAST) != 0u) &&
                       rt_nccl_comm_ensure_bf16_mod(st, pg, ec, eb, sizeof(eb));
        snprintf(payload, payload_sz, "ready=1 bf16=%d", bf16_ok ? 1 : 0);
        return 1;
    }
    case 12:
    case 13: {
        bool wire_bf16 = false;
        if (req.aux0 && !rt_nccl_comm_parse_wire_prec(toks[vid == 12 ? 6 : 7], &wire_bf16, errcode, errbuf, errsz))
            return -1;
        ncclRedOp_t nop = ncclSum;
        if (vid == 13) {
            int64_t rop = p2p_as_parse_redop((const uint8_t *)toks[4], (int64_t)strlen(toks[4]));
            if (rop < 0) {
                rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "DIST_ALLREDUCE_ASYNC invalid op '%s'", toks[4]);
                return -1;
            }
            nop = (ncclRedOp_t)(rop >> 8);
        }
        if (!rt_nccl_comm_run_async(st, pg_id, vid == 12 ? 2 : 4, verb, (uint64_t)req.h0, (uint64_t)req.h1, 0, NULL,
                                    NULL, nop, wire_bf16, (int)req.a0, errcode, errbuf, errsz))
            return -1;
        snprintf(payload, payload_sz, "0");
        return 1;
    }
    case 9:
    case 14:
    case 15: {
        bool ok = false;
        if (vid == 9) {
            RtDistGroup *pg = dist_reject_capture(st, errcode, errbuf, errsz)
                                  ? NULL
                                  : rt_dist_get_group(pg_id, errcode, errbuf, errsz);
            ok = pg && rt_p2p_ar_free_group(st, pg, true, 0, errcode, errbuf, errsz);
        } else
            ok = vid == 14 ? rt_nccl_comm_wait(st, pg_id, (int)req.a0, errcode, errbuf, errsz)
                           : rt_nccl_comm_sync(st, pg_id, errcode, errbuf, errsz);
        if (!ok) return -1;
        snprintf(payload, payload_sz, "0");
        return 1;
    }
    default:
        return 0;
    }
}

#endif /* ALIEN_ML_RT_NCCL_P2P_H */

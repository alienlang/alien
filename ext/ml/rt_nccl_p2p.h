#ifndef ALIEN_ML_RT_NCCL_P2P_H
#define ALIEN_ML_RT_NCCL_P2P_H

/* NCCL P2P and mesh collectives. W3C validates and plans; W8D lowers transfers,
 * parses verbs and snapshots resources. Keep ownership, driver calls and fences here.
 * Group send/recv pairs to avoid stream-order deadlock. Preconnect small groups
 * at init: a stream watchdog cannot bound lazy setup inside ncclGroupEnd. */
#include "rt_dist.h"
#include <stddef.h>

#ifndef ALIEN_ML_HAVE_W8D_NCCL_TP_EP_LEAVES
#error "rt_nccl_p2p.h requires -DALIEN_ML_HAVE_W8D_NCCL_TP_EP_LEAVES + rt_w8d_nccl_tp_ep_leaves_a.o"
#endif
#ifndef ALIEN_ML_HAVE_W3C_LEAVES
#error "rt_nccl_p2p.h requires -DALIEN_ML_HAVE_W3C_LEAVES + rt_nccl_p2p_leaves.o"
#endif
#define NCCL_P2P_SEND_RECV 1
#define NCCL_ALL_TO_ALL 1
#define RT_NCCL_SPLIT_NOCOLOR (-1)
#define RT_CUDA_ERROR_NOT_READY 600
#define RT_NCCL_UID_BYTES ((int64_t)sizeof(ncclUniqueId))
#define RT_NCCL_PRECONNECT_MAX_WORLD 16
#define RT_P2P_AR_CTAS 8u
#define RT_CU_IPC_MEM_LAZY_ENABLE_PEER_ACCESS 0x1u
#define RT_CU_P2P_ATTR_NATIVE_ATOMIC 3
#define RT_CU_MEMHOSTREGISTER_DEVICEMAP 0x2u

/* Pin the size and each field, including unused fields between consumed offsets. */
#define P2P_SIZE(t,n) _Static_assert(sizeof(t) == (n), #t " size")
#define P2P_AT(t,f,n) (offsetof(t,f) == (n))
#define P2P_LAYOUT(t,n,...) _Static_assert(sizeof(t) == (n) && (__VA_ARGS__), #t " layout")
#define P2P_IN(x) (const uint8_t *)&(x), (int64_t)sizeof(x)
#define P2P_OUT(x) (uint8_t *)&(x), (int64_t)sizeof(x)
#define P2P_STR(x) (const uint8_t *)(x), (int64_t)((x) ? strlen(x) : 0)

typedef struct { int64_t ptr, numel, nbytes, dtype, is_cuda, flags, present, slot_id; } RtP2pSlotDesc;
typedef struct { int64_t nm, sub_rank, leader_rank, bad_peer; int32_t members[256], tmp[256]; } RtP2pSplitBuf;
typedef struct { int64_t total, uniform, bad_rank; } RtP2pAgOut;
typedef struct { int64_t req_max_bytes, cta_stride, sender_stride, total_bytes, shm_bytes; } RtP2pArGeom;
typedef struct { int64_t all_api_ok, all_already_ready, err_code, err_rank; int32_t all_devs[256]; } RtP2pArAgreeBuf;
typedef struct { int64_t all_topo_ok, all_nvlink, use_shm, pad0; } RtP2pArTopoOut;
typedef struct { int64_t p2p_ready, is_shm, world, rank, dtype, red_op, in_cuda, numel, nbytes, max_bytes; } RtP2pArPlanIn;
typedef struct { int64_t is_shm, world, dtype, red_op, numel, nbytes, cta_stride, in_ptr, out_ptr; } RtP2pArLaunchIn;
typedef struct { int64_t fn_id, nctas, nthreads, cshift, nv_or_n, is_generic; } RtP2pArLaunchOut;
typedef struct { int64_t kind, world, rank, arg_world, ev_slot, wire_bf16, p2p_ok, has_d2d_async, st_is_cuda, in_h, out_h; } RtP2pCommIn;
typedef struct { int64_t err_code, err_aux, ndt, do_cast, need_p2p, send_tot, recv_tot, stage_bytes; } RtP2pCommOut;
typedef struct { RtP2pCommIn in; RtP2pSlotDesc slots[2]; } RtP2pA2avIn;
typedef struct { RtP2pCommOut out; uint64_t meta[8]; int64_t splits[4 * RT_DIST_MAX_WORLD]; } RtP2pWire;
typedef struct { int64_t root; uint64_t offset, count; } RtP2pShard;
typedef struct { int64_t numel; uint64_t offset, chunk, bytes; } RtP2pGather;
#ifndef ALIEN_ML_RT_W8D_SPAN_DEFINED
#define ALIEN_ML_RT_W8D_SPAN_DEFINED 1
typedef struct { uint32_t off, slen; } RtW8dSpan;
#endif
typedef struct { int64_t vid, pg_id, seq, a0, a1, a2, h0, h1, aux0, aux1, ntoks, err_code; } RtW8dP2pReq;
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
typedef struct { int64_t peer; uint64_t send_ptr; int64_t send_cnt; uint64_t recv_ptr; int64_t recv_cnt; } RtW8dP2pXfer;
typedef struct { uint64_t dst, src, bytes, n; RtW8dP2pXfer ops[RT_DIST_MAX_WORLD]; } RtP2pTransfers;

/* A short field notation keeps the byte offsets next to the target type. */
#define P(t,f,n) P2P_AT(RtP2p##t,f,n)
P2P_LAYOUT(RtP2pSlotDesc,64, P(SlotDesc,ptr,0) && P(SlotDesc,numel,8) && P(SlotDesc,nbytes,16) && P(SlotDesc,dtype,24) &&
    P(SlotDesc,is_cuda,32) && P(SlotDesc,flags,40) && P(SlotDesc,present,48) && P(SlotDesc,slot_id,56));
P2P_LAYOUT(RtP2pSplitBuf,2080, P(SplitBuf,nm,0) && P(SplitBuf,sub_rank,8) && P(SplitBuf,leader_rank,16) &&
    P(SplitBuf,bad_peer,24) && P(SplitBuf,members,32) && P(SplitBuf,tmp,1056));
P2P_LAYOUT(RtP2pAgOut,24, P(AgOut,total,0) && P(AgOut,uniform,8) && P(AgOut,bad_rank,16));
P2P_LAYOUT(RtP2pArGeom,40, P(ArGeom,req_max_bytes,0) && P(ArGeom,cta_stride,8) && P(ArGeom,sender_stride,16) &&
    P(ArGeom,total_bytes,24) && P(ArGeom,shm_bytes,32));
P2P_LAYOUT(RtP2pArAgreeBuf,1056, P(ArAgreeBuf,all_api_ok,0) && P(ArAgreeBuf,all_already_ready,8) &&
    P(ArAgreeBuf,err_code,16) && P(ArAgreeBuf,err_rank,24) && P(ArAgreeBuf,all_devs,32));
P2P_LAYOUT(RtP2pArTopoOut,32, P(ArTopoOut,all_topo_ok,0) && P(ArTopoOut,all_nvlink,8) && P(ArTopoOut,use_shm,16) && P(ArTopoOut,pad0,24));
P2P_LAYOUT(RtP2pArPlanIn,80, P(ArPlanIn,p2p_ready,0) && P(ArPlanIn,is_shm,8) && P(ArPlanIn,world,16) && P(ArPlanIn,rank,24) &&
    P(ArPlanIn,dtype,32) && P(ArPlanIn,red_op,40) && P(ArPlanIn,in_cuda,48) && P(ArPlanIn,numel,56) && P(ArPlanIn,nbytes,64) && P(ArPlanIn,max_bytes,72));
P2P_LAYOUT(RtP2pArLaunchIn,72, P(ArLaunchIn,is_shm,0) && P(ArLaunchIn,world,8) && P(ArLaunchIn,dtype,16) && P(ArLaunchIn,red_op,24) &&
    P(ArLaunchIn,numel,32) && P(ArLaunchIn,nbytes,40) && P(ArLaunchIn,cta_stride,48) && P(ArLaunchIn,in_ptr,56) && P(ArLaunchIn,out_ptr,64));
P2P_LAYOUT(RtP2pArLaunchOut,48, P(ArLaunchOut,fn_id,0) && P(ArLaunchOut,nctas,8) && P(ArLaunchOut,nthreads,16) &&
    P(ArLaunchOut,cshift,24) && P(ArLaunchOut,nv_or_n,32) && P(ArLaunchOut,is_generic,40));
P2P_LAYOUT(RtP2pCommIn,88, P(CommIn,kind,0) && P(CommIn,world,8) && P(CommIn,rank,16) && P(CommIn,arg_world,24) &&
    P(CommIn,ev_slot,32) && P(CommIn,wire_bf16,40) && P(CommIn,p2p_ok,48) && P(CommIn,has_d2d_async,56) &&
    P(CommIn,st_is_cuda,64) && P(CommIn,in_h,72) && P(CommIn,out_h,80));
P2P_LAYOUT(RtP2pCommOut,64, P(CommOut,err_code,0) && P(CommOut,err_aux,8) && P(CommOut,ndt,16) && P(CommOut,do_cast,24) &&
    P(CommOut,need_p2p,32) && P(CommOut,send_tot,40) && P(CommOut,recv_tot,48) && P(CommOut,stage_bytes,56));
P2P_LAYOUT(RtP2pA2avIn,216, P(A2avIn,in,0) && P(A2avIn,slots,88));
P2P_LAYOUT(RtP2pWire,8320, P(Wire,out,0) && P(Wire,meta,64) && P(Wire,splits,128));
P2P_LAYOUT(RtP2pShard,24, P(Shard,root,0) && P(Shard,offset,8) && P(Shard,count,16));
P2P_LAYOUT(RtP2pGather,32, P(Gather,numel,0) && P(Gather,offset,8) && P(Gather,chunk,16) && P(Gather,bytes,24));
P2P_LAYOUT(RtP2pTransfers,10272, P(Transfers,dst,0) && P(Transfers,src,8) && P(Transfers,bytes,16) && P(Transfers,n,24) && P(Transfers,ops,32));
#undef P
P2P_SIZE(ncclUniqueId,128);
P2P_LAYOUT(RtW8dSpan,8, P2P_AT(RtW8dSpan,off,0) && P2P_AT(RtW8dSpan,slen,4));
#define F(t,f,n) P2P_AT(RtW8dP2p##t,f,n)
P2P_LAYOUT(RtW8dP2pReq,96, F(Req,vid,0) && F(Req,pg_id,8) && F(Req,seq,16) && F(Req,a0,24) && F(Req,a1,32) && F(Req,a2,40) &&
    F(Req,h0,48) && F(Req,h1,56) && F(Req,aux0,64) && F(Req,aux1,72) && F(Req,ntoks,80) && F(Req,err_code,88));
P2P_LAYOUT(RtW8dP2pTear,128, F(Tear,flags,0) && F(Tear,timeout_ms,8) && F(Tear,last_stream,16) && F(Tear,order_ev,24) &&
    F(Tear,shm_host,32) && F(Tear,shm_bytes,40) && F(Tear,self_ptr,48) && F(Tear,n_peers,56) && F(Tear,peers,64));
P2P_LAYOUT(RtW8dP2pUnload,288, F(Unload,p2p_mod,0) && F(Unload,bf16_cast_mod,8) && F(Unload,dev_gen,16) &&
    F(Unload,ctrl_host,144) && F(Unload,n_dev,272) && F(Unload,n_ctrl,280));
P2P_LAYOUT(RtW8dP2pCommFree,128, F(CommFree,bf16_send,0) && F(CommFree,bf16_recv,8) && F(CommFree,ev_ready,16) &&
    F(CommFree,comm_stream,24) && F(CommFree,had_stream,32) && F(CommFree,aborted,40) && F(CommFree,timeout_ms,48) &&
    F(CommFree,n_done,56) && F(CommFree,ev_done,64));
P2P_LAYOUT(RtW8dP2pXfer,40, F(Xfer,peer,0) && F(Xfer,send_ptr,8) && F(Xfer,send_cnt,16) && F(Xfer,recv_ptr,24) && F(Xfer,recv_cnt,32));
#undef F
#define G(f,n) P2P_AT(RtDistGroup,f,n)
P2P_LAYOUT(RtDistGroup,1600, sizeof(g_dist_groups) == 25600 && G(active,0) && G(aborted,1) && G(is_nccl,2) && G(pg_id,4) &&
    G(rank,8) && G(world_size,12) && G(timeout_ms,16) && G(auth_token,20) && sizeof(((RtDistGroup *)0)->auth_token) == 128 &&
    G(send_fd,148) && G(recv_fd,152) && G(nccl_comm,160) && G(p2p_ar_ready,168) && G(p2p_is_shm,169) && G(p2p_all_nvlink,170) &&
    G(p2p_gen,172) && G(p2p_max_bytes,176) && G(p2p_slot_stride,184) && G(p2p_cta_stride,192) && G(p2p_self_ptr,200) &&
    G(p2p_peer_ptrs,208) && G(p2p_shm_host,272) && G(p2p_shm_bytes,280) && G(p2p_last_stream,288) && G(p2p_has_last_stream,296) &&
    G(p2p_order_ev,304) && G(owner,376) && G(fx_graph_ok,388) && G(nccl_comm_stream,416) && G(nccl_ev_compute_ready,424) &&
    G(nccl_ev_done,432) && G(nccl_ev_done_recorded,496) && G(nccl_last_done_slot_plus1,504) && G(nccl_compute_waited,508) &&
    G(nccl_waited_mask,509) && G(nccl_waited_streams,512) && sizeof(((RtDistGroup *)0)->nccl_waited_streams[0]) == 128 &&
    G(nccl_waited_nstreams,1536) && G(bf16_send_buf,1544) && G(bf16_send_cap,1552) && G(bf16_recv_buf,1560) && G(bf16_recv_cap,1568) &&
    G(fn_f32_to_bf16,1576) && G(fn_bf16_to_f32,1584) && G(ptx_group_caps,1592) && G(fallback_streams,1596));
#undef G
#undef P2P_SIZE
#undef P2P_LAYOUT
#undef P2P_AT
_Static_assert(RT_MAX_DIST_GROUPS == 16 && RT_DIST_MAX_WORLD == 256 && RT_P2P_AR_MAX_WORLD == 8 && RT_P2P_AR_CTAS == 8u &&
    RT_NCCL_COMM_EV_SLOTS == 8 && RT_CUDA_ERROR_NOT_READY == 600 && DT_F32 == 0 && DT_F64 == 1 && DT_I32 == 2 && DT_U32 == 3 &&
    DT_I64 == 4 && DT_U64 == 5 && DT_BOOL == 6 && DT_F16 == 7 && DT_BF16 == 8 && DT_U8 == 9 && ncclUint8 == 1 && ncclInt32 == 2 &&
    ncclUint32 == 3 && ncclInt64 == 4 && ncclUint64 == 5 && ncclFloat16 == 6 && ncclFloat32 == 7 && ncclFloat64 == 8 &&
    ncclBfloat16 == 9, "W3C/W8D constants");

/* Each slice flattens to two ABI words. */
#define P2P_RO const uint8_t *, int64_t
#define P2P_RW uint8_t *, int64_t
extern int64_t w8d_p2p_parse_dispatch(P2P_RO, P2P_RO, P2P_RW);
extern int64_t w8d_p2p_poll_step(int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t w8d_p2p_clear_cuda_syms(P2P_RW);
extern int64_t w8d_p2p_clear_last_stream(P2P_RW, int64_t, int64_t);
extern int64_t w8d_p2p_order_before_graph(P2P_RO, int64_t, int64_t, P2P_RW);
extern int64_t w8d_p2p_ar_collect_teardown(P2P_RW, int64_t, P2P_RW);
extern int64_t w8d_p2p_unload_collect(P2P_RW, P2P_RW);
extern int64_t w8d_p2p_ar_commit_group(P2P_RW, P2P_RO, P2P_RO);
extern int64_t w8d_p2p_ar_pack_params(P2P_RO, P2P_RO, P2P_RO, P2P_RW);
extern int64_t w8d_p2p_ar_stream_plan(P2P_RO, P2P_RO, P2P_RW);
extern int64_t w8d_p2p_comm_collect_free(P2P_RW, int64_t, P2P_RW);
extern int64_t w8d_p2p_comm_sync_plan(P2P_RO, int64_t, int64_t, int64_t, P2P_RW);
extern int64_t w8d_p2p_build_a2a_ops(P2P_RO, P2P_RO, P2P_RW);
extern int64_t w8d_p2p_split_init_group(P2P_RW, P2P_RO, P2P_RO);
extern int64_t w8d_p2p_fmt_info(int64_t, P2P_RO, P2P_RO, P2P_RW);
extern int64_t w8d_p2p_comm_slot_ctrl(P2P_RW, int64_t, int64_t);
extern int64_t p2p_as_parse_timeout_ms(P2P_RO, int64_t);
extern int64_t p2p_as_wait_decision(int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t p2p_as_ag_validate_counts(P2P_RO, int64_t, int64_t, P2P_RW);
extern int64_t p2p_as_sendrecv_validate(int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t p2p_as_split_local_validate(int64_t, int64_t, int64_t, int64_t);
extern int64_t p2p_as_split_plan(P2P_RO, int64_t, int64_t, P2P_RW);
extern int64_t p2p_as_uid_is_zero(P2P_RO);
extern int64_t p2p_as_find_not_ready(P2P_RO, int64_t);
extern int64_t p2p_as_dev_ranges_overlap(int64_t, int64_t, int64_t, int64_t);
extern int64_t p2p_as_shm_path_ok(P2P_RO);
extern int64_t p2p_as_align_up_256(int64_t);
extern int64_t p2p_as_ar_clamp_geom(int64_t, int64_t, P2P_RW);
extern int64_t p2p_as_ar_agree_check(P2P_RO, int64_t, P2P_RW);
extern int64_t p2p_as_ar_topo_decide(P2P_RO, int64_t, P2P_RW);
extern int64_t p2p_as_ar_all_ok(P2P_RO, int64_t, int64_t);
extern int64_t p2p_as_ar_eligible(P2P_RO);
extern int64_t p2p_as_ar_launch_plan(P2P_RO, P2P_RW);
extern int64_t p2p_as_parse_redop(P2P_RO);
extern int64_t p2p_as_parse_wire_prec(P2P_RO);
extern int64_t p2p_as_cast_grid(int64_t, int64_t, int64_t);
extern int64_t p2p_as_wait_slot_has(P2P_RO, int64_t, int64_t, int64_t);
extern int64_t p2p_as_wait_slot_add(P2P_RW, int64_t, int64_t, int64_t);
extern int64_t p2p_as_comm_plan(P2P_RO, P2P_RO, P2P_RW);
extern int64_t p2p_as_split_uid(P2P_RO, int64_t, int64_t, P2P_RW);
extern int64_t p2p_as_gather_geometry(int64_t, int64_t, int64_t, int64_t, P2P_RW);
extern int64_t p2p_as_shards(P2P_RO, int64_t, int64_t, int64_t, int64_t, P2P_RW);
extern int64_t p2p_as_grace(int64_t, int64_t);
extern int64_t p2p_as_topo_vote(int64_t, int64_t, int64_t, P2P_RO);
extern int64_t p2p_as_route(P2P_RW, P2P_RO, P2P_RO);
extern int64_t p2p_as_info(P2P_RO, int64_t, int64_t, int64_t, int64_t, P2P_RW);
extern int64_t p2p_as_track(P2P_RW, int64_t, int64_t, int64_t);
extern int64_t p2p_as_resize(int64_t, int64_t, int64_t);
extern int64_t p2p_as_async_plan(P2P_RO, P2P_RO, P2P_RO, P2P_RW);
#undef P2P_RO
#undef P2P_RW

static inline void *rt_p2p_slot_ptr(const RtSlot *s) {
    return s->is_cuda ? (void *)(uintptr_t)s->dev_ptr : s->host_ptr;
}

static inline RtP2pSlotDesc rt_p2p_slot(const RtSlot *s) {
    if (!s) return (RtP2pSlotDesc){0};
    return (RtP2pSlotDesc){(intptr_t)rt_p2p_slot_ptr(s), s->numel, (int64_t)s->nbytes, s->dtype, s->is_cuda,
                           s->is_mmap | (s->is_kv_pool << 1), 1, (intptr_t)s};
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

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_nccl_p2p_ptx.h"
#endif

/* Clears all cached optional CUDA driver symbols (used on dlclose and before switching driver DSOs). */
static void rt_nccl_p2p_clear_cuda_syms(void) {
    (void)w8d_p2p_clear_cuda_syms(P2P_OUT(g_nccl_p2p));
}

static void rt_nccl_p2p_on_cuda_dlclose(void *dl_handle) {
    if (!dl_handle || g_nccl_p2p.cu_dl_handle != dl_handle) return;
    rt_nccl_p2p_clear_cuda_syms();
}

/* Resolves optional NCCL/CUDA entry points once per loaded DSO; never fails the base NCCL load. */
static void rt_nccl_p2p_resolve(RtState *st) {
#define P2P_SYM(fn) {&g_nccl_p2p.fn, #fn, NULL}
#define P2P_V2(fn) {&g_nccl_p2p.fn, #fn "_v2", #fn}
    if (!g_nccl_p2p.tried && g_nccl.loaded && g_nccl.dl_handle) {
        void *h = g_nccl.dl_handle;
        g_nccl_p2p.tried = true;
        static const RtDistDlSym nsyms[] = {
            P2P_SYM(ncclSend), P2P_SYM(ncclRecv), P2P_SYM(ncclGroupStart), P2P_SYM(ncclGroupEnd),
            P2P_SYM(ncclReduce), P2P_SYM(ncclCommAbort), P2P_SYM(ncclCommGetAsyncError), P2P_SYM(ncclGetVersion)};
        /* Only Send, Recv, GroupStart and GroupEnd are required. */
        g_nccl_p2p.p2p_ok = (rt_dist_dl_load(h, nsyms, sizeof(nsyms) / sizeof(*nsyms)) & 15u) == 15u;
        int v = 0;
        if (g_nccl_p2p.ncclGetVersion && g_nccl_p2p.ncclGetVersion(&v) == ncclSuccess) g_nccl_p2p.version = v;
    }
    if (st && st->is_cuda && st->cu.loaded && st->cu.dl_handle &&
        (!g_nccl_p2p.cu_tried || g_nccl_p2p.cu_dl_handle != st->cu.dl_handle)) {
        rt_nccl_p2p_clear_cuda_syms();
        g_nccl_p2p.cu_tried = true;
        g_nccl_p2p.cu_dl_handle = st->cu.dl_handle;
        static const RtDistDlSym csyms[] = {
            P2P_SYM(cuStreamQuery), P2P_SYM(cuEventQuery), P2P_SYM(cuStreamWaitEvent), P2P_SYM(cuDeviceCanAccessPeer),
            P2P_SYM(cuDeviceGetP2PAttribute), P2P_SYM(cuIpcGetMemHandle), P2P_V2(cuIpcOpenMemHandle),
            P2P_SYM(cuIpcCloseMemHandle), P2P_V2(cuMemHostRegister), P2P_V2(cuMemHostGetDevicePointer),
            P2P_SYM(cuMemHostUnregister), P2P_SYM(cuMemHostAlloc), P2P_SYM(cuMemFreeHost),
            P2P_SYM(cuCtxGetStreamPriorityRange), P2P_SYM(cuStreamCreateWithPriority)};
#undef P2P_SYM
#undef P2P_V2
        (void)rt_dist_dl_load(st->cu.dl_handle, csyms, sizeof(csyms) / sizeof(*csyms));
    }
}

/* Aborts (not destroys) a group's NCCL communicator: safe with operations in flight.
 * The group stays allocated (aborted) until DIST_DESTROY or session cleanup. */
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

static _Thread_local int64_t g_rt_teardown_deadline_ms; /* One absolute deadline across all teardown phases. */

static int64_t rt_teardown_remaining(void) {
    int64_t rem = g_rt_teardown_deadline_ms - dist_now_ms();
    return rem > 0 ? rem : -1; /* The poll leaf treats zero as unbounded. */
}

/* Leave abort grace inside the same deadline for both the drain and peer barrier. */
static int64_t rt_abort_grace(int64_t ms) {
    return p2p_as_grace(ms, 32);
}

/* Bounded CUDA stream/event polling loop driven by w8d_p2p_poll_step.
 * Returns 0 on CUDA_SUCCESS, -1 on driver fault (sets *out_cu), -2 on timeout (*out_elapsed set). */
static int rt_p2p_poll_cu(CUstream stream, CUevent ev, int64_t timeout_ms, int mode, int *out_cu,
                          int64_t *out_elapsed) {
    if (ev ? !g_nccl_p2p.cuEventQuery : !g_nccl_p2p.cuStreamQuery) return -1;
    int64_t started = dist_now_ms();
    for (uint64_t it = 0;; ++it) {
        CUresult q = ev ? g_nccl_p2p.cuEventQuery(ev) : g_nccl_p2p.cuStreamQuery(stream);
        int64_t now = dist_now_ms(), el = now - started;
        if (g_rt_teardown_deadline_ms && now >= g_rt_teardown_deadline_ms) timeout_ms = -1;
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

static bool rt_can_drain(RtState *st) {
    return st && st->is_cuda && st->cu.loaded && !st->poisoned && !st->cu.is_capturing && !st->cu.capture_stuck;
}

/* A null stream here is CUDA's default stream, not an absent channel. Never block under a deadline. */
static bool rt_dist_fence(RtState *st, CUstream s, CUevent ev) {
    if (g_rt_teardown_deadline_ms) {
        rt_nccl_p2p_resolve(st);
        if (!rt_p2p_poll_cu(s, ev, rt_teardown_remaining(), 1, NULL, NULL)) return true;
    } else if (ev ? st->cu.cuEventSynchronize && st->cu.cuEventSynchronize(ev) == CUDA_SUCCESS
                  : st->cu.cuStreamSynchronize && st->cu.cuStreamSynchronize(s) == CUDA_SUCCESS) return true;
    st->poisoned = true;
    return false;
}

/* Aborts pg after an NCCL call failed part-way (a failing ncclGroupEnd may already have
 * launched some kernels), then drains the session stream, bounded, so callers never return
 * buffers those kernels still touch to the device pool. A stream that does not drain poisons. */
static void rt_nccl_abort_drain_ex(RtState *st, RtDistGroup *pg, bool bounded) {
    rt_nccl_abort_comm(pg);
    if (!rt_can_drain(st)) {
        if (bounded && st) st->poisoned = true;
        return;
    }
    rt_nccl_p2p_resolve(st);
    int64_t ms = g_rt_teardown_deadline_ms ? rt_teardown_remaining() : 10000;
    if (!g_nccl_p2p.cuStreamQuery && !bounded && !g_rt_teardown_deadline_ms)
        (void)rt_cuda_sync(st);
    else if (ms < 0 || rt_p2p_poll_cu(st->cu.stream, NULL, ms, 1, NULL, NULL))
        st->poisoned = true;
}

static void rt_nccl_abort_drain(RtState *st, RtDistGroup *pg) {
    rt_nccl_abort_drain_ex(st, pg, false);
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
    int64_t started = dist_now_ms(), p1_dl = dl - rt_abort_grace(dl - started);
    int64_t timeout = dl ? p1_dl - started : rt_nccl_timeout_override(pg && pg->timeout_ms > 0 ? pg->timeout_ms : 5000);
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
        if ((it & 63) != 63 && (!dl || dist_now_ms() < p1_dl)) {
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
        int64_t dec = dl && now >= p1_dl ? (async_err ? 3 : 2)
                                         : p2p_as_wait_decision(now - started, timeout, err_since, now, async_err ? 1 : 0);
        if (dec == 1) err_since = now;
        if (dec <= 1) continue;
        bool is_ae = (dec == 3);
        rt_nccl_abort_drain(st, pg);
        const char *code = is_ae ? "ERR_DIST_NCCL" : "ERR_DIST_TIMEOUT";
        return rt_dist_errf(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : code,
                            "%s %s after %" PRId64 " ms; communicator aborted", what,
                            is_ae ? "hit an NCCL async error" : "timed out (peer never matched)", now - started);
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

/* A failed enqueue may have submitted work. Drain before returning any owned slot;
 * a failed wait has already applied the appropriate abort/poison policy. */
static bool rt_p2p_finish(RtState *st, RtDistGroup *pg, bool launched, const char *what, const char *failure,
                          int slot, uint64_t *out, char *ec, char *eb, size_t cap) {
    if (!launched) rt_nccl_abort_drain(st, pg);
    else if (rt_nccl_wait(st, pg, what, ec, eb, cap)) return true;
    if (slot >= 0) rt_free_slot_idx(st, slot);
    if (out) *out = 0;
    return !launched && rt_dist_errf(ec, eb, cap, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL", "%s", failure);
}

static int rt_p2p_alloc(RtState *st, RtDtype dt, int64_t n, uint64_t *out, char *ec, char *eb, size_t cap) {
    int slot = rt_alloc_slot(st, dt, n, out, eb, cap);
    if (slot < 0) strcpy(ec, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
    return slot;
}

/* Order pageable uploads on the session stream: a nonblocking stream need not wait for legacy HtoD. */
static int rt_p2p_scratch(RtState *st, RtDtype dt, int64_t n, const void *src, size_t off, size_t bytes,
                          char *ec, char *eb, size_t cap) {
    int slot = rt_p2p_alloc(st, dt, n, NULL, ec, eb, cap);
    if (slot < 0 || !src || !bytes) return slot;
    RtSlot *s = &st->slots[slot];
    if (!s->is_cuda) memcpy((uint8_t *)s->host_ptr + off, src, bytes);
    else if ((st->cu.cuMemcpyHtoDAsync_v2 ? st->cu.cuMemcpyHtoDAsync_v2(s->dev_ptr + off, src, bytes, st->cu.stream)
                                          : st->cu.cuMemcpyHtoD_v2(s->dev_ptr + off, src, bytes)) != CUDA_SUCCESS) {
        rt_free_slot_idx(st, slot);
        rt_op_errf(ec, eb, cap, "ERR_CUDA", "cuMemcpyHtoD_v2 failed for NCCL scratch");
        return -1;
    }
    return slot;
}

static inline CUstream rt_p2p_stream(RtState *st) { return st && st->is_cuda ? st->cu.stream : NULL; }

/* In-place metadata exchange. Peers are already entering the collective on local allocation failure. */
static bool rt_nccl_host_allgather(RtState *st, RtDistGroup *pg, RtDtype dt, ncclDataType_t ndt,
                                   int64_t n, const void *mine, void *out, char *ec, char *eb, size_t cap) {
    RtP2pGather g;
    if (p2p_as_gather_geometry(pg->world_size, pg->rank, n, dt, P2P_OUT(g))) {
        rt_nccl_abort_comm(pg);
        return rt_dist_errf(ec, eb, cap, "ERR_INVALID_ARG", "NCCL metadata size overflow");
    }
    int slot = rt_p2p_scratch(st, dt, g.numel, mine, g.offset, g.chunk, ec, eb, cap);
    if (slot < 0) { rt_nccl_abort_comm(pg); return false; }
    RtSlot *s = &st->slots[slot];
    uint8_t *base = rt_p2p_slot_ptr(s);
    bool ok = g_nccl.ncclAllGather(base + g.offset, base, n, ndt, pg->nccl_comm, rt_p2p_stream(st)) == ncclSuccess;
    if (!rt_p2p_finish(st, pg, ok, "ncclAllGather metadata exchange", "ncclAllGather (metadata exchange) failed",
                       slot, NULL, ec, eb, cap)) return false;
    if (g.bytes && !s->is_cuda) memcpy(out, base, g.bytes);
    else if (g.bytes && st->cu.cuMemcpyDtoH_v2(out, s->dev_ptr, g.bytes) != CUDA_SUCCESS)
        ok = rt_dist_errf(ec, eb, cap, "ERR_CUDA", "cuMemcpyDtoH_v2 failed for NCCL scratch");
    rt_free_slot_idx(st, slot);
    return ok;
}

static inline CUresult rt_p2p_d2d(RtState *st, CUdeviceptr dst, CUdeviceptr src, size_t nbytes, CUstream stream) {
    if (st->cu.cuMemcpyDtoDAsync_v2) return st->cu.cuMemcpyDtoDAsync_v2(dst, src, nbytes, stream);
    return st->cu.cuMemcpyDtoD_v2 ? st->cu.cuMemcpyDtoD_v2(dst, src, nbytes) : (CUresult)1;
}

/* Both uneven collectives visit all nonempty roots even after a driver error. Always close a started group. */
static bool rt_p2p_shards(RtState *st, RtDistGroup *pg, RtSlot *in, RtSlot *out, ncclDataType_t dt,
                          ncclRedOp_t op, const int64_t *counts) {
    RtP2pShard rows[RT_DIST_MAX_WORLD];
    int w = pg->world_size;
    int64_t n = p2p_as_shards((const uint8_t *)counts, counts ? (int64_t)w * 8 : 0, w,
                              counts ? out->numel : in->numel, in->dtype, !counts, P2P_OUT(rows));
    if (n < 0 || g_nccl_p2p.ncclGroupStart() != ncclSuccess) return false;
    CUstream stream = rt_p2p_stream(st);
    uint8_t *base = rt_p2p_slot_ptr(counts ? out : in), *local = rt_p2p_slot_ptr(counts ? in : out);
    bool ok = true;
    for (int64_t i = 0; i < n; ++i) {
        int root = (int)rows[i].root;
        void *p = base + rows[i].offset, *q = root == pg->rank ? local : p;
        ncclResult_t rc = counts ? g_nccl.ncclBroadcast(q, p, rows[i].count, dt, root, pg->nccl_comm, stream)
                                 : g_nccl_p2p.ncclReduce(p, q, rows[i].count, dt, op, root, pg->nccl_comm, stream);
        if (rc != ncclSuccess) ok = false;
    }
    return g_nccl_p2p.ncclGroupEnd() == ncclSuccess && ok;
}

static bool rt_nccl_allgather_counts(RtState *st, RtDistGroup *pg, RtSlot *in, ncclDataType_t dt,
                                     const int64_t *counts, uint64_t *out, char *ec, char *eb, size_t cap) {
    rt_nccl_p2p_resolve(st);
    RtP2pAgOut a = {0};
    int w = pg->world_size;
    int64_t rc = p2p_as_ag_validate_counts((const uint8_t *)counts, (int64_t)w * 8,
                                           w | ((uint64_t)pg->rank << 16), in->numel, P2P_OUT(a));
    if (rc < 0 || (!a.uniform && (!g_nccl_p2p.p2p_ok || !g_nccl.ncclBroadcast))) {
        rt_nccl_abort_comm(pg);
        if (rc < 0) return rt_dist_errf(ec, eb, cap, "ERR_DIST_SCHEDULE_MISMATCH",
            rc == -1 ? "allgather peer count invalid (rank %" PRId64 ")" : "allgather count exchange corrupted", a.bad_rank);
        return rt_dist_errf(ec, eb, cap, "ERR_DIST_NCCL", "uneven NCCL allgather needs ncclGroupStart/ncclGroupEnd");
    }
    int slot = rt_p2p_alloc(st, in->dtype, a.total, out, ec, eb, cap);
    if (slot < 0) { rt_nccl_abort_comm(pg); return false; }
    RtSlot *dst = &st->slots[slot];
    bool ok = a.uniform ? g_nccl.ncclAllGather(rt_p2p_slot_ptr(in), rt_p2p_slot_ptr(dst), in->numel, dt,
                                               pg->nccl_comm, rt_p2p_stream(st)) == ncclSuccess
                        : rt_p2p_shards(st, pg, in, dst, dt, ncclSum, counts);
    return rt_p2p_finish(st, pg, ok, a.uniform ? "ncclAllGather" : "uneven allgather",
                         a.uniform ? "ncclAllGather failed" : "grouped ncclBroadcast allgather failed", slot, NULL, ec, eb, cap);
}

static bool rt_nccl_reducescatter_uneven(RtState *st, RtDistGroup *pg, RtSlot *in, RtSlot *out,
                                         ncclDataType_t dt, ncclRedOp_t op, char *ec, char *eb, size_t cap) {
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.p2p_ok || !g_nccl_p2p.ncclReduce)
        return rt_dist_errf(ec, eb, cap, "ERR_INVALID_ARG", "NCCL reducescatter with numel %% world_size != 0 needs ncclReduce + groups");
    return rt_p2p_finish(st, pg, rt_p2p_shards(st, pg, in, out, dt, op, NULL), "uneven reducescatter",
                         "grouped ncclReduce reducescatter failed", -1, NULL, ec, eb, cap);
}

/* -1 disables one direction. Unlike an all-to-all, still attempt the receive after a failed send. */
static bool rt_nccl_sendrecv(RtState *st, int id, int sp, uint64_t h, int rp, RtDtype dt, int64_t n,
                             uint64_t *out, char *ec, char *eb, size_t cap) {
    *out = 0;
    RtDistGroup *pg = rt_p2p_group(st, id, ec, eb, cap);
    if (!pg || !rt_nccl_comm_order_sync_op(st, pg, ec, eb, cap)) return false;
    RtSlot *in = sp >= 0 ? rt_lookup_handle(st, h) : NULL;
    int64_t types = p2p_as_sendrecv_validate(pg->world_size | ((uint64_t)pg->rank << 16), sp, rp,
                                             (in ? in->dtype : DT_BOOL) | ((uint64_t)dt << 16), n);
    if (types == -1) return rt_dist_errf(ec, eb, cap, "ERR_INVALID_ARG", "invalid P2P peers send=%d recv=%d (rank %d of %d)",
                                        sp, rp, pg->rank, pg->world_size);
    if (sp >= 0 && !in) return rt_dist_errf(ec, eb, cap, "ERR_STALE_HANDLE", "stale send handle");
    if (types < 0) return rt_dist_errf(ec, eb, cap, "ERR_INVALID_ARG", "unsupported NCCL P2P dtype or negative recv numel");
    int slot = rp < 0 ? -1 : rt_p2p_alloc(st, dt, n, out, ec, eb, cap);
    if (rp >= 0 && slot < 0) { *out = 0; return false; }
    CUstream stream = rt_p2p_stream(st);
    bool ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess;
    if (ok) {
        if (in && g_nccl_p2p.ncclSend(rt_p2p_slot_ptr(in), in->numel, (ncclDataType_t)(types & 65535), sp,
                                      pg->nccl_comm, stream) != ncclSuccess) ok = false;
        if (rp >= 0 && g_nccl_p2p.ncclRecv(rt_p2p_slot_ptr(&st->slots[slot]), n, (ncclDataType_t)(types >> 16), rp,
                                           pg->nccl_comm, stream) != ncclSuccess) ok = false;
        if (g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
    }
    return rt_p2p_finish(st, pg, ok, "ncclSend/ncclRecv", "grouped ncclSend/ncclRecv failed", slot, out, ec, eb, cap);
}

/* W8D packs the ring's distinct send and receive peers into one word. Variable splits use the same peer. */
static bool rt_p2p_xfers(RtDistGroup *pg, const RtW8dP2pXfer *ops, uint64_t n, ncclDataType_t dt, CUstream s, bool variable) {
    if (!n) return true;
    if (g_nccl_p2p.ncclGroupStart() != ncclSuccess) return false;
    bool ok = true;
    for (uint64_t i = 0; ok && i < n; ++i) {
        const RtW8dP2pXfer *x = &ops[i];
        int to = x->peer & 65535, from = variable ? to : (int)(x->peer >> 16);
        if (x->send_cnt > 0 && g_nccl_p2p.ncclSend((void *)(uintptr_t)x->send_ptr, x->send_cnt, dt, to, pg->nccl_comm, s) != ncclSuccess) ok = false;
        if (ok && x->recv_cnt > 0 && g_nccl_p2p.ncclRecv((void *)(uintptr_t)x->recv_ptr, x->recv_cnt, dt, from, pg->nccl_comm, s) != ncclSuccess) ok = false;
    }
    return g_nccl_p2p.ncclGroupEnd() == ncclSuccess && ok;
}

/* A borrowed destination must never be freed, even when a partially submitted exchange fails. */
static bool rt_nccl_alltoall(RtState *st, int id, int64_t seq, uint64_t h, uint64_t dst, uint64_t *result,
                             char *ec, char *eb, size_t cap) {
    *result = 0;
    RtDistGroup *pg = rt_p2p_group(st, id, ec, eb, cap);
    if (!pg || !rt_nccl_comm_order_sync_op(st, pg, ec, eb, cap)) return false;
    int w = pg->world_size, slot = -1;
    RtSlot *in = rt_lookup_handle(st, h), *out = dst ? rt_lookup_handle(st, dst) : NULL;
    RtP2pSlotDesc ds[] = {rt_p2p_slot(in), rt_p2p_slot(out)};
    RtP2pCommIn q = {1, w, pg->rank, w, 0, 0, 1, 1, st->is_cuda, (int64_t)h, (int64_t)dst};
    RtP2pCommOut a;
    int64_t rc = p2p_as_comm_plan(P2P_IN(q), P2P_IN(ds), P2P_OUT(a));
    if (rc == -1 || rc == -5) return rt_dist_errf(ec, eb, cap, "ERR_STALE_HANDLE", "stale all-to-all handle");
    if (rc < 0) return rt_dist_errf(ec, eb, cap, "ERR_INVALID_ARG", "invalid all-to-all dtype, shape, device, or overlap");
    DistPreflight pf = {id, 7, seq, in->numel, (int32_t)in->dtype, 0};
    if (!dist_nccl_preflight(st, pg, &pf, true, NULL, ec, eb, cap)) {
        if (st->poisoned) strcpy(ec, "ERR_SESSION_POISONED");
        return false;
    }
    if (dst) *result = dst;
    else {
        slot = rt_p2p_alloc(st, in->dtype, in->numel, result, ec, eb, cap);
        if (slot < 0) goto abort;
        out = &st->slots[slot];
    }
    RtP2pTransfers p;
    uint64_t meta[8] = {0, w, pg->rank, (uintptr_t)rt_p2p_slot_ptr(in), (uintptr_t)rt_p2p_slot_ptr(out),
                        rt_dtype_size(in->dtype), a.send_tot, 0};
    if (w8d_p2p_build_a2a_ops(P2P_IN(meta), NULL, 0, P2P_OUT(p)) < 0) {
        rt_dist_errf(ec, eb, cap, "ERR_INVALID_ARG", "all-to-all transfer plan overflow");
        goto abort;
    }
    CUstream s = rt_p2p_stream(st);
    if (p.bytes && !out->is_cuda) memcpy((void *)(uintptr_t)p.dst, (void *)(uintptr_t)p.src, p.bytes);
    else if (p.bytes) {
        CUresult cr = rt_p2p_d2d(st, p.dst, p.src, p.bytes, s);
        if (cr != CUDA_SUCCESS) {
            rt_dist_errf(ec, eb, cap, "ERR_CUDA", "all-to-all self-chunk copy failed: %d", (int)cr);
            goto abort;
        }
    }
    return rt_p2p_finish(st, pg, rt_p2p_xfers(pg, p.ops, p.n, (ncclDataType_t)a.ndt, s, false), "all-to-all",
                         "grouped all-to-all ncclSend/ncclRecv failed", slot, result, ec, eb, cap);
abort:
    if (w > 1) rt_nccl_abort_comm(pg);
    if (slot >= 0) rt_free_slot_idx(st, slot);
    *result = 0;
    return false;
}

static bool rt_nccl_preconnect(RtState *st, RtDistGroup *pg, char *ec, char *eb, size_t cap) {
    rt_nccl_p2p_resolve(st);
    int w = pg->world_size;
    if (w <= 1 || w > RT_NCCL_PRECONNECT_MAX_WORLD || !g_nccl_p2p.p2p_ok || !pg->nccl_comm) return true;
    int32_t rank = pg->rank;
    int slot = rt_p2p_scratch(st, DT_I32, w + 1, &rank, 0, sizeof(rank), ec, eb, cap);
    if (slot < 0) return false;
    uintptr_t base = (uintptr_t)rt_p2p_slot_ptr(&st->slots[slot]);
    uint64_t meta[8] = {2, w, rank, base, base, 4, 1, 0};
    struct { uint64_t hdr[4]; RtW8dP2pXfer ops[RT_NCCL_PRECONNECT_MAX_WORLD]; } p;
    bool ok = w8d_p2p_build_a2a_ops(P2P_IN(meta), NULL, 0, P2P_OUT(p)) >= 0 &&
              rt_p2p_xfers(pg, p.ops, p.hdr[3], ncclInt32, rt_p2p_stream(st), false);
    if (!rt_p2p_finish(st, pg, ok, "NCCL P2P pre-connection", "NCCL P2P pre-connection failed", slot, NULL, ec, eb, cap)) return false;
    rt_free_slot_idx(st, slot);
    return true;
}

/* All ranks exchange local failures as color -2 before attempting communicator creation. */
static bool rt_nccl_split(RtState *st, int parent_id, int id, int color, int key, int *rank, int *world,
                          char *ec, char *eb, size_t cap) {
    *rank = -1;
    *world = 0;
    RtDistGroup *parent = rt_p2p_group(st, parent_id, ec, eb, cap);
    if (!parent) return false;
    int w = parent->world_size, pr = parent->rank;
    int64_t rc = p2p_as_split_local_validate(parent_id, id, color, rt_dist_slot_taken(id));
    const char *local = rc == -1 ? "split new_pg %d out of range or equal to parent" :
                        rc == -2 ? "split color must be >= -1" : rc < 0 ? "split new_pg %d already active" : NULL;
    if (!local && color >= 0 && st && st->is_cuda && st->cu.loaded && st->cu.cuCtxSetCurrent && st->cu.ctx &&
        st->cu.cuCtxSetCurrent(st->cu.ctx) != CUDA_SUCCESS) local = "cuCtxSetCurrent failed before split";
    ncclUniqueId *uids = malloc((size_t)w * sizeof(*uids));
    if (!uids && !local) local = "split uid buffer alloc failed";
    int32_t mine[2] = {local ? RT_NCCL_SPLIT_NOCOLOR - 1 : color, key}, kv[2 * RT_DIST_MAX_WORLD];
    bool ok = rt_nccl_host_allgather(st, parent, DT_I32, ncclInt32, 2, mine, kv, ec, eb, cap);
    if (!ok || local) {
        free(uids);
        return ok && rt_dist_errf(ec, eb, cap, "ERR_INVALID_ARG", local, id);
    }
    RtP2pSplitBuf plan = {0};
    rc = p2p_as_split_plan(P2P_IN(kv), w | ((uint64_t)pr << 16), color, P2P_OUT(plan));
    if (rc < 0) {
        free(uids);
        if (rc == -2) rt_nccl_abort_comm(parent);
        return rt_dist_errf(ec, eb, cap, "ERR_DIST_SCHEDULE_MISMATCH", rc == -1 ? "parent rank %" PRId64 " rejected DIST_SPLIT"
                                                                                 : "split exchange lost this rank's color", plan.bad_peer);
    }
    ncclUniqueId my_uid = {0}, uid = {0};
    if (plan.sub_rank == 0 && g_nccl.ncclGetUniqueId(&my_uid) != ncclSuccess) memset(&my_uid, 0, sizeof(my_uid));
    ok = rt_nccl_host_allgather(st, parent, DT_U8, ncclUint8, RT_NCCL_UID_BYTES, &my_uid, uids, ec, eb, cap);
    int32_t ready = 1, readies[RT_DIST_MAX_WORLD];
    if (ok && color >= 0) ready = p2p_as_split_uid((const uint8_t *)uids, w * RT_NCCL_UID_BYTES, w, plan.leader_rank, P2P_OUT(uid)) == 1;
    free(uids);
    if (!ok) return false;
    bool dropped = color >= 0 && ready && rt_dist_fault_take(RT_DIST_FAULT_UID_DROP, pr);
    if (dropped) { ready = 0; memset(&uid, 0, sizeof(uid)); }
    /* Even nonmembers must join the parent's final readiness vote. */
    if (!rt_nccl_host_allgather(st, parent, DT_I32, ncclInt32, 1, &ready, readies, ec, eb, cap)) return false;
    int bad = (int)p2p_as_find_not_ready(P2P_IN(readies), w);
    if (!ready || bad >= 0) {
        if (dropped) return rt_dist_errf(ec, eb, cap, "ERR_DIST_FAULT_INJECTED",
            "fault injected (uid_drop): parent rank %d dropped its sub-group uid", pr);
        if (!ready) return rt_dist_errf(ec, eb, cap, "ERR_DIST_NCCL",
            "sub-group leader (parent rank %d) failed ncclGetUniqueId", (int)plan.leader_rank);
        return rt_dist_errf(ec, eb, cap, "ERR_DIST_PEER_REJECTED",
            "parent rank %d did not confirm its sub-group uid; DIST_SPLIT aborted cleanly", bad);
    }
    if (color < 0) return true;
    if (rt_dist_fault_take(RT_DIST_FAULT_GO_SKIP, pr)) return rt_dist_errf(ec, eb, cap, "ERR_DIST_FAULT_INJECTED",
        "fault injected (go_skip): parent rank %d skipped split ncclCommInitRank", pr);
    ncclComm_t comm = NULL;
    int nm = (int)plan.nm, r = (int)plan.sub_rank;
    if (g_nccl.ncclCommInitRank(&comm, nm, uid, r) != ncclSuccess || !comm) {
        if (comm) {
            rt_nccl_p2p_resolve(st);
            if (g_nccl_p2p.ncclCommAbort) (void)g_nccl_p2p.ncclCommAbort(comm);
            else if (g_nccl.ncclCommDestroy) (void)g_nccl.ncclCommDestroy(comm);
        }
        return rt_dist_errf(ec, eb, cap, "ERR_DIST_NCCL", "split ncclCommInitRank(%d ranks, sub-rank %d) failed", nm, r);
    }
    RtDistGroup *pg = &g_dist_groups[id];
    bool cast = st && st->cu.dist_bf16_cast_mod;
    uint64_t meta[] = {(uintptr_t)g_rt_reg_owner, id, r, nm, (uintptr_t)comm,
                       cast ? (uintptr_t)st->cu.dist_fn_f32_to_bf16 : 0, cast ? (uintptr_t)st->cu.dist_fn_bf16_to_f32 : 0};
    (void)w8d_p2p_split_init_group(P2P_OUT(*pg), P2P_IN(*parent), P2P_IN(meta));
    if (!rt_nccl_preconnect(st, pg, ec, eb, cap)) { rt_nccl_abort_comm(pg); return false; }
    pg->active = true;
    *rank = r;
    *world = nm;
    return true;
}

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
static bool rt_p2p_load_mod(RtState *st, const char *what, const char *ptx, const char *const *knames,
                            int count, CUfunction *fns, CUmodule *out, char *errcode, char *errbuf, size_t errsz) {
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, ptx, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "failed to load %s PTX module: %d", what, (int)r);
    for (int i = 0; i < count; ++i) {
        if (st->cu.cuModuleGetFunction(&fns[i], mod, knames[i]) != CUDA_SUCCESS) {
            if (st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mod);
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "failed to resolve %s PTX entrypoints", what);
        }
    }
    *out = mod;
    return true;
}
#endif

static bool rt_p2p_ar_ensure_mod(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (g_nccl_p2p.p2p_mod) return true;
    if (!st || !st->is_cuda || !st->cu.loaded || !st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction) return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "CUDA module API unavailable for P2P AllReduce");
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "P2P AllReduce: built without generated PTX overlay");
#else
    /* Order matches p2p_as_ar_launch_plan lo.fn_id: 0..5 SHM, 6..11 direct IPC. */
    static const char *const knames[12] = {
        "alien_p2p_ar_shm_f32_w2_v4", "alien_p2p_ar_shm_f32_w4_v4",  "alien_p2p_ar_shm_bf16_w2_v4",
        "alien_p2p_ar_shm_bf16_w4_v4", "alien_p2p_ar_shm_f32_generic", "alien_p2p_ar_shm_bf16_generic",
        "alien_p2p_ar_f32_w2_v4",     "alien_p2p_ar_f32_w4_v4",      "alien_p2p_ar_bf16_w2_v4",
        "alien_p2p_ar_bf16_w4_v4",    "alien_p2p_ar_f32_generic",    "alien_p2p_ar_bf16_generic"};
    return rt_p2p_load_mod(st, "P2P AllReduce", RT_CUDA_P2P_AR_PTX, knames, 12, g_nccl_p2p.ar_fns,
                           &g_nccl_p2p.p2p_mod, errcode, errbuf, errsz);
#endif
}

static bool rt_p2p_ar_ensure_ctrl(RtState *st, int pg_id) {
    if (pg_id < 0 || pg_id >= RT_MAX_DIST_GROUPS) return false;
    if (g_nccl_p2p.ctrl_host[pg_id] && g_nccl_p2p.ctrl_dev[pg_id] && g_nccl_p2p.dev_gen[pg_id]) return true;
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.cuMemHostAlloc || !g_nccl_p2p.cuMemHostGetDevicePointer || !g_nccl_p2p.cuMemFreeHost ||
        !st || !st->cu.cuMemAlloc_v2 || !st->cu.cuMemFree_v2 || !st->cu.cuMemsetD32Async)
        return false;
    void *hp = NULL;
    CUdeviceptr dp = 0, dg = 0;
    if (g_nccl_p2p.cuMemHostAlloc(&hp, 64u, RT_CU_MEMHOSTREGISTER_DEVICEMAP) != CUDA_SUCCESS || !hp) return false;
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
    if (pg_id >= 0 && pg_id < RT_MAX_DIST_GROUPS && g_nccl_p2p.ctrl_host[pg_id])
        __atomic_store_n(&g_nccl_p2p.ctrl_host[pg_id][0], 0u, __ATOMIC_RELEASE);
}

static void rt_p2p_ar_clear_ctrl(int pg_id) {
    if (pg_id >= 0 && pg_id < RT_MAX_DIST_GROUPS && g_nccl_p2p.ctrl_host[pg_id]) {
        __atomic_store_n(&g_nccl_p2p.ctrl_host[pg_id][1], 0u, __ATOMIC_RELEASE);
        __atomic_store_n(&g_nccl_p2p.ctrl_host[pg_id][2], 0u, __ATOMIC_RELEASE);
    }
}

/* A group's pending launches on one stream: pre marks the tail ahead of the first, done the tail after the last,
 * NULL until recorded. Callers can destroy adopted streams, so only events are safe to query later. */
typedef struct {
    CUstream stream;
    CUevent pre, done, spare; /* pre and spare own their events, reused until the group closes. */
} RtWork;

#define RT_MAX_DEPS (31 + 5)
/* RtDistGroup.fallback_streams alone says which entries are live. */
static RtWork g_fallback[RT_MAX_DIST_GROUPS][31];

static RtWork *rt_fallback_bits(RtDistGroup *pg, CUstream s) {
    if ((unsigned)pg->pg_id >= RT_MAX_DIST_GROUPS) return NULL;
    for (unsigned m = pg->fallback_streams & INT32_MAX; m; m &= m - 1)
        if (g_fallback[pg->pg_id][__builtin_ctz(m)].stream == s) return &g_fallback[pg->pg_id][__builtin_ctz(m)];
    return NULL;
}

static bool rt_has_events(RtState *st) {
    return st->cu.cuEventCreate && st->cu.cuEventRecord && g_nccl_p2p.cuEventQuery;
}

static bool rt_dg_create_events_relaxed(RtState *, CUevent *, int);

/* Gives n entries both events or neither. A retry fills only the gaps. */
static bool rt_track_reserve(RtState *st, RtWork *w, int n) {
    rt_nccl_p2p_resolve(st);
    for (CUevent ev[2]; n-- && rt_has_events(st); ++w) {
        if (w->spare) continue;
        if (!rt_dg_create_events_relaxed(st, ev, 2)) return false;
        w->pre = ev[0];
        w->spare = ev[1];
    }
    return true;
}

static RtWork *rt_track_prepare(RtState *, RtDistGroup *, CUstream);
static void rt_track_commit(RtState *, RtDistGroup *, CUstream, RtWork *);
static void rt_track_stream(RtState *st, RtDistGroup *pg, CUstream s);
static void rt_nccl_track_fallback(RtState *st, RtDistGroup *pg) { rt_track_stream(st, pg, st->cu.stream); }
static void rt_track_done(RtState *st, CUstream s);

static bool rt_p2p_handoff(RtState *st, RtDistGroup *pg, CUstream stream, char *ec, char *eb, size_t es) {
    CUresult (*wait)(CUstream, CUevent, unsigned) =
        st->cu.cuStreamWaitEvent ? st->cu.cuStreamWaitEvent : g_nccl_p2p.cuStreamWaitEvent;
    RtWork *w = rt_fallback_bits(pg, pg->p2p_last_stream);
    if (pg->fallback_streams >> 31)
        return rt_dist_errf(ec, eb, es, "ERR_CUDA", "prior P2P stream could not be fenced");
    if (!w && rt_has_events(st)) return true; /* Nothing of this group is left on it. */
    CUevent ev = w && w->done ? w->done : pg->p2p_order_ev;
    if (!ev || !st->cu.cuEventRecord || !wait)
        return rt_dist_errf(ec, eb, es, "ERR_NO_CUDA", "CUDA event wait unavailable to order prior P2P stream");
    if ((ev == pg->p2p_order_ev && st->cu.cuEventRecord(ev, pg->p2p_last_stream) != CUDA_SUCCESS) ||
        wait(stream, ev, 0u) != CUDA_SUCCESS)
        return rt_dist_errf(ec, eb, es, "ERR_CUDA", "failed to serialize cross-stream P2P AllReduce");
    return true;
}

/* Ensures any prior eager P2P AllReduce on a different stream completes before a graph replay on stream.
 * A wait alone never transfers arena ownership. Only a validated replay that uses this arena does. */
static bool rt_p2p_ar_order_before_graph(RtState *st, CUstream stream, char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_capturing) return true;
    uint64_t items[RT_MAX_DIST_GROUPS][3];
    int64_t n = w8d_p2p_order_before_graph(P2P_IN(g_dist_groups), (intptr_t)g_rt_reg_owner, (intptr_t)stream, P2P_OUT(items));
    if (n < 0)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA",
                            "CUDA event wait unavailable to order prior P2P stream");
    for (int64_t i = 0; i < n; ++i)
        if (items[i][1] && !rt_p2p_handoff(st, &g_dist_groups[items[i][0]], stream, errcode, errbuf, errsz))
            return false;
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
    bool can_cu = rt_can_drain(st);
    RtW8dP2pUnload ul;
    (void)w8d_p2p_unload_collect(P2P_OUT(g_nccl_p2p), P2P_OUT(ul));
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

static bool rt_streams_drain_group(RtState *st, RtDistGroup *pg, char *ec, char *eb, size_t es);
static bool rt_streams_shared(RtState *, RtDistGroup *, CUstream);
static bool rt_peer_busy(RtState *, RtDistGroup *);
static bool rt_streams_sync_handle(RtState *, CUstream, char *, char *, size_t);

/* Unified bounded stream/event wait honoring caller-supplied timeout_ms directly (never re-applying
 * rt_nccl_timeout_override so pre-clamped teardown/barrier timeouts stay strictly bounded).
 * flags: bit0=abort_on_timeout, bit1=signal_p2p_abort, bit2=clear_comm_waited, bit3=isolated NCCL,
 *        bit4=already_aborted (no-grace single-phase teardown), bit5=hard_total_cap (p1+grace <= timeout_ms). */
static bool rt_p2p_bounded_wait(RtState *st, RtDistGroup *pg, CUstream stream, CUevent ev, int64_t timeout_ms,
                                int flags, bool *out_idle, const char *what, char *errcode, char *errbuf,
                                size_t errsz) {
    if (out_idle) *out_idle = false;
    if (!rt_can_drain(st)) return false;
    rt_nccl_p2p_resolve(st);
    if (!g_rt_teardown_deadline_ms && (ev ? !g_nccl_p2p.cuEventQuery : !g_nccl_p2p.cuStreamQuery))
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "bounded %s requires CUDA query API", what);
    int cu_err = 0;
    int64_t elapsed = 0, grace_ms = p2p_as_grace(timeout_ms, flags);
    int64_t p1_ms = (flags & 32) ? timeout_ms - grace_ms : timeout_ms;
    int rc = rt_p2p_poll_cu(stream, ev, p1_ms, (flags & 16) ? 1 : 0, &cu_err, &elapsed);
    if (rc == -1) {
        st->poisoned = true;
        if (g_rt_teardown_deadline_ms) rt_nccl_abort_comm(pg);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "%s fault or missing query (%d)", what, cu_err);
    }
    bool idle = rc == 0;
    if (!idle && (flags & (1 | 2 | 16))) {
        /* Either a P2P kernel or an NCCL wait can block the same stream. Wake both before polling grace. */
        if (flags & 2) rt_p2p_ar_signal_abort(pg ? pg->pg_id : -1);
        rt_nccl_abort_comm(pg);
        idle = !(flags & 16) && grace_ms > 0 && !rt_p2p_poll_cu(stream, ev, grace_ms, 1, NULL, NULL);
        if (!idle) st->poisoned = true;
    }
    if (idle && (flags & 4) && pg) (void)w8d_p2p_comm_slot_ctrl((uint8_t *)pg, (int64_t)sizeof(*pg), 0, 1);
    if (out_idle) *out_idle = idle;
    if (!rc) return true;
    return rt_dist_errf(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT",
                        "%s timed out after %" PRId64 " ms", what, elapsed);
}

/* A teardown override can shorten the group budget, never enlarge it or turn off the watchdog. */
static int64_t rt_teardown_budget(const RtDistGroup *pg) {
    int64_t ms = pg->timeout_ms > 0 && pg->timeout_ms < 5000 ? pg->timeout_ms : 5000;
    int64_t ov = rt_nccl_timeout_override(ms);
    return ov > 0 && ov < ms ? ov : ms;
}

static int64_t rt_teardown_begin(const RtDistGroup *pg, int64_t cap) {
    int64_t prev = g_rt_teardown_deadline_ms;
    if (prev && cap < 0) return prev; /* A cleanup subphase inherits the enclosing deadline. */
    int64_t ms = rt_teardown_budget(pg);
    int64_t end = dist_now_ms() + (cap > 0 && cap < ms ? cap : ms);
    g_rt_teardown_deadline_ms = prev && prev < end ? prev : end;
    return prev;
}

/* Group IDs are process-exclusive under g_ffi_mu or the serial daemon loop. Each bit is
 * valid only for its active owner's graph with the matching high bit. First capture of
 * that group initializes it, even after fork. Release only drops the local high bit. */
static uint16_t g_p2p_cap[RT_MAX_CGRAPHS];

static bool rt_capture_owned(const RtState *st, unsigned i) {
    if (!st || i >= RT_MAX_DIST_GROUPS) return false;
    const RtDistGroup *pg = &g_dist_groups[i];
    return pg->active && (pg->owner ? pg->owner == st : g_wire_st == st);
}

static bool rt_capture_live(const RtState *st, unsigned i) {
    return rt_capture_owned(st, i) && g_dist_groups[i].owner == g_rt_reg_owner && !g_dist_groups[i].aborted;
}

/* Low 16 bits name DMA generations, high 16 name captured NCCL/P2P groups. Revoke in the
 * owning session before reuse: a present DMA bit with generation zero is permanently stale. */
static void rt_revoke_captures_ex(RtState *st, unsigned i, bool p2p_only) {
    if (!st || i >= RT_MAX_DIST_GROUPS || (p2p_only && !rt_capture_owned(st, i))) return;
    uint16_t bit = 1u << i;
    for (int slot = 1; slot < RT_MAX_CGRAPHS; ++slot) {
        RtCudaGraph *g = &st->cgraphs[slot];
        if (!(g->dma_pg_mask & (1u << (16 + i)))) continue;
        if (p2p_only && !(g_p2p_cap[slot] & bit)) continue;
        g->dma_pg_mask |= bit;
        g->dma_gen[i] = 0;
    }
}

static void rt_revoke_captures(RtState *st, unsigned i) { rt_revoke_captures_ex(st, i, false); }

/* Releases IPC handles / zero-copy SHM mapping and symmetric arena of pg after bounded drain. */
static void rt_p2p_ar_teardown_ex(RtState *st, RtDistGroup *pg, bool peers_idle) {
    if (!pg) return;
    /* Invalidate arena generation first so any stale CUDA Graph replay fails closed immediately. */
    rt_p2p_ar_signal_abort(pg->pg_id);
    rt_revoke_captures_ex(st, (unsigned)pg->pg_id, true);
    RtW8dP2pTear td;
    if (w8d_p2p_ar_collect_teardown((uint8_t *)pg, (int64_t)sizeof(*pg), 0, (uint8_t *)&td, (int64_t)sizeof(td)) <= 0)
        return;
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    bool can_cu = rt_can_drain(st);
    if (can_cu) {
        /* The drain joined every launch. Recheck the session stream, which carried the peer barrier. */
        CUdeviceptr gen = g_nccl_p2p.dev_gen[pg->pg_id];
        if (rt_dist_fence(st, st->cu.stream, NULL) && gen) {
            if (rt_teardown_remaining() < 0 || !st->cu.cuMemsetD32Async ||
                st->cu.cuMemsetD32Async(gen, 0u, 1u, st->cu.stream) != CUDA_SUCCESS)
                st->poisoned = true;
            else
                rt_streams_sync_handle(st, st->cu.stream, NULL, NULL, 0);
        }
    }
    /* A local drain alone cannot prove that a remote kernel has stopped using the arena. */
    can_cu = can_cu && !st->poisoned && peers_idle;
    (void)w8d_p2p_ar_collect_teardown((uint8_t *)pg, (int64_t)sizeof(*pg), 1, (uint8_t *)&td, (int64_t)sizeof(td));
    if (td.order_ev) {
        if (can_cu && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2((CUevent)(uintptr_t)td.order_ev);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)(uintptr_t)td.order_ev);
    }
    if (td.flags & 2) {
        if (td.shm_host) {
            /* The mapping stays CUDA-registered when the unregister was skipped: keep it mapped so a
             * device-mapped access can never fault on a released page. */
            if (can_cu && g_nccl_p2p.cuMemHostUnregister &&
                g_nccl_p2p.cuMemHostUnregister((void *)(uintptr_t)td.shm_host) == CUDA_SUCCESS && td.shm_bytes > 0)
                (void)munmap((void *)(uintptr_t)td.shm_host, (size_t)td.shm_bytes);
        }
    } else if (can_cu) {
        for (int64_t i = 0; i < td.n_peers; ++i)
            if (g_nccl_p2p.cuIpcCloseMemHandle) (void)g_nccl_p2p.cuIpcCloseMemHandle((CUdeviceptr)td.peers[i]);
        if (td.self_ptr && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2((CUdeviceptr)td.self_ptr);
    }
}

static void rt_p2p_ar_teardown(RtState *st, RtDistGroup *pg) {
    if (!pg) return;
    int64_t prev = rt_teardown_begin(pg, -1);
    rt_p2p_ar_teardown_ex(st, pg, true);
    g_rt_teardown_deadline_ms = prev;
}

/* A teardown barrier only needs completion, not a host readback. Keep its scratch out of the session pool:
 * eviction can join unrelated streams, and a failed drain must not recycle an in-flight buffer. */
static bool rt_nccl_teardown_barrier(RtState *st, RtDistGroup *pg, char *ec, char *eb, size_t es) {
    CUdeviceptr buf = 0;
    static const int32_t done = 1;
    if (!st->cu.cuMemAlloc_v2 || !st->cu.cuMemcpyHtoDAsync_v2 || !st->cu.cuMemFree_v2 ||
        st->cu.cuMemAlloc_v2(&buf, pg->world_size * sizeof(done)) != CUDA_SUCCESS) {
        rt_nccl_abort_comm(pg);
        return rt_dist_errf(ec, eb, es, "ERR_OOM", "P2P teardown barrier scratch unavailable");
    }
    CUdeviceptr src = buf + pg->rank * sizeof(done);
    bool ok;
    if (st->cu.cuMemcpyHtoDAsync_v2(src, &done, sizeof(done), st->cu.stream) != CUDA_SUCCESS ||
        g_nccl.ncclAllGather((void *)(uintptr_t)src, (void *)(uintptr_t)buf, 1, ncclInt32, pg->nccl_comm,
                             st->cu.stream) != ncclSuccess) {
        rt_nccl_abort_drain(st, pg);
        ok = rt_dist_errf(ec, eb, es, "ERR_DIST_NCCL", "P2P teardown barrier launch failed");
    } else {
        ok = rt_nccl_wait(st, pg, "P2P teardown barrier", ec, eb, es);
    }
    if (!st->poisoned) (void)st->cu.cuMemFree_v2(buf);
    return ok;
}

/* Unified bounded drain + peer barrier + generation invalidation + arena teardown for
 * DIST_P2P_AR_FREE, DIST_DESTROY, and rt_dist_cleanup_all, sharing one combined budget across drain + teardown. */
static bool rt_nccl_teardown_group(RtState *st, RtDistGroup *pg, bool close_group, bool barrier, int64_t cap_ms,
                                   char *ec, char *eb, size_t es) {
    if (!pg) return true;
    bool was_aborted = pg->aborted, ok = true;
    bool peers_idle = !pg->p2p_ar_ready || !pg->is_nccl || pg->world_size < 2;
    int64_t prev = rt_teardown_begin(pg, cap_ms);
    bool drain = pg->p2p_ar_ready || (close_group && (pg->is_nccl || pg->nccl_comm_stream));
    /* The barrier and reset must not queue behind unrelated session work. */
    CUstream cur = st ? st->cu.stream : NULL, quiet = NULL;
    if (pg->p2p_ar_ready && rt_can_drain(st) && st->cu.cuStreamCreate &&
        st->cu.cuStreamCreate(&quiet, 1u) == CUDA_SUCCESS) st->cu.stream = quiet;
    if (drain && rt_can_drain(st)) {
        if (pg->aborted) {
            if (pg->p2p_ar_ready) rt_p2p_ar_signal_abort(pg->pg_id);
            if (pg->nccl_comm) rt_nccl_abort_comm(pg);
        }
        ok = rt_streams_drain_group(st, pg, ec, eb, es);
        if (ok && pg->p2p_ar_ready) ok = rt_p2p_ar_check_ctrl_error(pg, ec, eb, es);
        if (ok && !peers_idle && barrier && pg->nccl_comm && !pg->aborted) {
            if (rt_teardown_remaining() < 0) {
                rt_nccl_abort_comm(pg);
                ok = rt_dist_errf(ec, eb, es, "ERR_DIST_TIMEOUT", "P2P teardown exhausted before peer barrier");
            } else {
                peers_idle = ok = rt_nccl_teardown_barrier(st, pg, ec, eb, es);
            }
        }
    }
    if (peers_idle) rt_p2p_ar_teardown(st, pg);
    else rt_p2p_ar_teardown_ex(st, pg, false);
    if (st) st->cu.stream = cur;
    if (quiet && !st->poisoned) rt_cuda_destroy_stream_safe(st, &quiet);
    if (st && st->poisoned && pg->nccl_comm) rt_nccl_abort_comm(pg);
    if (close_group) rt_nccl_comm_free_group(st, pg);
    bool aborted = !was_aborted && pg->aborted;
    int crc = close_group ? rt_dist_close_group_rc(st, pg, !ok || !rt_can_drain(st)) : 0;
    g_rt_teardown_deadline_ms = prev;
    if (st && st->poisoned) return rt_dist_errf(ec, eb, es, "ERR_SESSION_POISONED", "group teardown poisoned session");
    if (ok && (aborted || crc < 0))
        return rt_dist_errf(ec, eb, es, "ERR_DIST_TIMEOUT",
                            crc < 0 ? "channel fault during group teardown" : "group teardown aborted");
    if (ok && crc > 0) return rt_dist_errf(ec, eb, es, "ERR_DIST_NCCL", "ncclCommDestroy failed (%d)", crc);
    return ok;
}

static bool rt_p2p_ar_free_group(RtState *st, RtDistGroup *pg, bool barrier, int64_t cap_ms,
                                 char *ec, char *eb, size_t es) {
    return rt_nccl_teardown_group(st, pg, false, barrier, cap_ms, ec, eb, es);
}

static bool rt_p2p_ar_all_ok(const void *records, int W, size_t stride) {
    return p2p_as_ar_all_ok(records, W * stride, W, stride) != 0;
}

/* Collective initialization of Zero-Copy Host-SHM (DDIO) arena for W >= 3 PCIe PHB topologies.
 * Returns false only on fatal collective transport failure; sets *out_enabled=true on success. */
static bool rt_p2p_ar_try_init_shm(RtState *st, RtDistGroup *pg, const RtP2pArGeom *gm,
                                   bool *out_enabled, char *errcode, char *errbuf, size_t errsz) {
    *out_enabled = false;
    if (!g_nccl_p2p.cuMemHostRegister || !g_nccl_p2p.cuMemHostGetDevicePointer || !g_nccl_p2p.cuMemHostUnregister)
        return true;
    int W = pg->world_size, r = pg->rank;
    size_t shm_bytes = (size_t)gm->shm_bytes;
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
    bool ret = rt_nccl_host_allgather(st, pg, DT_U8, ncclUint8, sizeof(mine), &mine, all_names, errcode, errbuf, errsz);
    if (!ret || !all_names[0].ok || !p2p_as_shm_path_ok((const uint8_t *)all_names[0].path, sizeof(mine.path))) {
        if (r == 0 && mine.ok) (void)unlink(mine.path);
        return ret;
    }
    void *host_p = NULL;
    CUdeviceptr dev_p = 0;
    bool host_reg = false;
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
    if (!ret || !rt_p2p_ar_all_ok(all_map, W, sizeof(map_ok))) {
        if (host_reg && !st->poisoned) (void)g_nccl_p2p.cuMemHostUnregister(host_p);
        if (host_p) (void)munmap(host_p, shm_bytes);
        return ret;
    }
    uint64_t cm[8] = {1, 0, W, gm->req_max_bytes, gm->sender_stride, gm->cta_stride, dev_p, (uintptr_t)host_p};
    uint64_t sb_u64 = shm_bytes;
    (void)w8d_p2p_ar_commit_group((uint8_t *)pg, sizeof(*pg), (const uint8_t *)cm, 64, (const uint8_t *)&sb_u64, 8);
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

/* Assemble diagnostic inputs without reading another owner's control block. */
static bool rt_p2p_info(RtState *st, int id, int kind, char *payload, size_t size) {
    const RtDistGroup *pg = &g_dist_groups[id];
    int64_t args[8], a = 0, b = 0, live = 0;
    char extra[320];
    size_t n = 0;
    if (kind == 2) {
        uint32_t *ch = g_nccl_p2p.ctrl_host[id];
        if (ch) {
            a = __atomic_load_n(&ch[1], __ATOMIC_ACQUIRE);
            b = __atomic_load_n(&ch[2], __ATOMIC_ACQUIRE);
        }
    } else if (kind == 3) {
        rt_nccl_p2p_resolve(st);
        a = g_nccl_p2p.version;
        b = g_nccl_p2p.p2p_ok;
        for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) live += rt_dist_group_live(i);
        memset(extra, 0, sizeof(extra));
        rt_os_pg_info(st, pg, extra, sizeof(extra));
        n = strlen(extra);
    }
    if (p2p_as_info(P2P_IN(*pg), kind, a, b, live, P2P_OUT(args)) < 0) return false;
    (void)w8d_p2p_fmt_info(kind, P2P_IN(args), (const uint8_t *)extra, n, (uint8_t *)payload, size);
    return true;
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
    (void)p2p_as_ar_clamp_geom((int64_t)req_max_bytes, W, (uint8_t *)&gm, sizeof(gm));
    int64_t api_ok = g_nccl_p2p.cuDeviceCanAccessPeer && g_nccl_p2p.cuIpcGetMemHandle &&
                     g_nccl_p2p.cuIpcOpenMemHandle && g_nccl_p2p.cuIpcCloseMemHandle && st->cu.cuDeviceGet &&
                     st->cu.cuMemAlloc_v2 && st->cu.cuMemFree_v2 && st->cu.cuMemsetD32Async &&
                     rt_p2p_ar_ensure_ctrl(st, pg_id);
    int64_t agree_mine[4] = {api_ok, gm.req_max_bytes, st->device_id, pg->p2p_ar_ready ? 1 : 0};
    int64_t agree_all[4 * RT_DIST_MAX_WORLD] = {0};
    if (!rt_nccl_host_allgather(st, pg, DT_I64, ncclInt64, 4, agree_mine, agree_all, errcode, errbuf, errsz))
        return false;
    RtP2pArAgreeBuf abuf = {0};
    int64_t agrc = p2p_as_ar_agree_check((const uint8_t *)agree_all, W * sizeof(agree_mine), W,
                                         (uint8_t *)&abuf, sizeof(abuf));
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
    size_t total_bytes = (size_t)gm.total_bytes;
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
    const char *opt = getenv("ALIEN_ML_P2P_SHM_W2");
    bool shm = !local_nvlink && self_cu_ok && rt_p2p_ar_ensure_mod(st, errcode, errbuf, errsz);
    int32_t topo_mine[] = {local_ok, local_nvlink, (int32_t)p2p_as_topo_vote(W, local_nvlink, shm, P2P_STR(opt))};
    int32_t topo_all[3 * RT_P2P_AR_MAX_WORLD];
    if (!rt_nccl_host_allgather(st, pg, DT_I32, ncclInt32, 3, topo_mine, topo_all, errcode, errbuf, errsz)) return false;
    RtP2pArTopoOut tout = {0};
    (void)p2p_as_ar_topo_decide((const uint8_t *)topo_all, W * sizeof(topo_mine), W, (uint8_t *)&tout, sizeof(tout));
    if (tout.use_shm) {
        bool shm_ok = false;
        if (!rt_p2p_ar_try_init_shm(st, pg, &gm, &shm_ok, errcode, errbuf, errsz))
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
    if (!rt_nccl_host_allgather(st, pg, DT_U8, ncclUint8, sizeof(mine), &mine, all_rec, errcode, errbuf, errsz)) {
        if (self_ptr && !st->poisoned) (void)st->cu.cuMemFree_v2(self_ptr);
        return false;
    }
    int32_t open_ok = rt_p2p_ar_all_ok(all_rec, W, sizeof(mine));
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
    if (!gathered || !rt_p2p_ar_all_ok(all_open, W, sizeof(open_ok))) {
        for (int p = 0; p < W; ++p)
            if (p != r && peers[p] && !st->poisoned) (void)g_nccl_p2p.cuIpcCloseMemHandle(peers[p]);
        if (self_ptr && !st->poisoned) (void)st->cu.cuMemFree_v2(self_ptr);
        if (!gathered) return false;
        goto fallback;
    }
    uint64_t cm[8] = {0, tout.all_nvlink != 0, W, gm.req_max_bytes, gm.sender_stride, gm.cta_stride, self_ptr, 0};
    (void)w8d_p2p_ar_commit_group((uint8_t *)pg, sizeof(*pg), (const uint8_t *)cm, 64,
                                  (const uint8_t *)peers, sizeof(peers));
    rt_p2p_ar_activate_ctrl(st, pg);
ready_fmt:
    return rt_p2p_info(st, pg_id, 1, payload, payload_sz);
fallback:
    return rt_p2p_info(st, pg_id, 0, payload, payload_sz);
}

/* True iff pg can execute this AllReduce on the direct P2P one-shot PTX fast path. */
static bool rt_p2p_ar_eligible(const RtDistGroup *pg, const RtSlot *in, int red_op) {
    if (!pg || !in) return false;
    RtP2pArPlanIn q = {pg->p2p_ar_ready, pg->p2p_is_shm, pg->world_size, pg->rank, in->dtype, red_op,
                       in->is_cuda, in->numel, (int64_t)in->nbytes, (int64_t)pg->p2p_max_bytes};
    return p2p_as_ar_eligible(P2P_IN(q)) != 0;
}

static bool rt_capture_group(RtState *st, unsigned i, uint64_t gen, bool p2p, char *ec, char *eb, size_t es) {
    int slot = st && st->cu.is_capturing ? st->cu.capturing_gid : 0;
    if (slot <= 0 || slot >= RT_MAX_CGRAPHS || !rt_capture_live(st, i) ||
        (!gen && !g_dist_groups[i].is_nccl) || (p2p && (gen || !g_dist_groups[i].p2p_ar_ready)) ||
        /* Replay can pick any stream but must not allocate. */
        (!gen && !rt_track_reserve(st, g_fallback[i], 31)))
        return rt_dist_errf(ec, eb, es, "ERR_CAPTURE", "invalid graph or group slot, or no replay events");
    RtCudaGraph *g = &st->cgraphs[slot];
    unsigned bit = 1u << i;
    /* Never replace a prior generation, including a revocation during capture. */
    if (gen && !(g->dma_pg_mask & bit)) g->dma_gen[i] = gen;
    if (p2p) g_p2p_cap[slot] |= bit;
    else if (!gen && !(g->dma_pg_mask & (bit << 16))) g_p2p_cap[slot] &= ~bit;
    g->dma_pg_mask |= gen ? bit : bit << 16;
    return true;
}

/* Launches the direct P2P one-shot AllReduce PTX kernel on stream (zero host sync,
 * 100% CUDA Graph capture+replay safe, bounded by device watchdog + mapped abort ctrl). */
static bool rt_p2p_ar_launch_on_stream(RtState *st, RtDistGroup *pg,
                                       const RtSlot *in, RtSlot *out, int red_op, CUstream stream,
                                       char *errcode, char *errbuf, size_t errsz) {
    if (!pg || !rt_capture_live(st, pg->pg_id) || pg != &g_dist_groups[pg->pg_id])
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid P2P group");
    if (in->numel <= 0) return true;
    if (!rt_p2p_ar_check_ctrl_error(pg, errcode, errbuf, errsz)) return false;
    if (!g_nccl_p2p.p2p_mod && !rt_p2p_ar_ensure_mod(st, errcode, errbuf, errsz)) return false;
    CUdeviceptr in_p = in->dev_ptr, out_p = out->dev_ptr;
    RtP2pArLaunchIn lin = {pg->p2p_is_shm, pg->world_size, in->dtype, red_op, in->numel, (int64_t)in->nbytes,
                           (int64_t)pg->p2p_cta_stride, (int64_t)in_p, (int64_t)out_p};
    RtP2pArLaunchOut lo;
    if (p2p_as_ar_launch_plan(P2P_IN(lin), P2P_OUT(lo)))
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                            "P2P one-shot AllReduce requires 16-byte aligned CUDA device slots");
    if (st->cu.is_capturing && pg->p2p_has_last_stream && pg->p2p_last_stream != stream)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "sync prior P2P stream before capturing P2P AllReduce on a different stream");
    int64_t tmo_ms = rt_nccl_timeout_override((pg->timeout_ms > 0) ? (int64_t)pg->timeout_ms : 5000);
    float sc_f = (red_op == 1) ? (1.0f / (float)pg->world_size) : 1.0f;
    uint32_t sc_bits = 0;
    memcpy(&sc_bits, &sc_f, sizeof(sc_bits));
    uint64_t meta[8] = {(uint64_t)in_p, (uint64_t)out_p, (uint64_t)g_nccl_p2p.ctrl_dev[pg->pg_id],
                        (uint64_t)g_nccl_p2p.dev_gen[pg->pg_id],
                        (tmo_ms > 0) ? (uint64_t)tmo_ms * 1000000ULL : 0ULL,
                        (uint64_t)(uint32_t)red_op, (uint64_t)sc_bits, 0};
    uint64_t kargs[21] = {0};
    int64_t nargs = w8d_p2p_ar_pack_params(P2P_IN(*pg), P2P_IN(lo), P2P_IN(meta), P2P_OUT(kargs));
    if (nargs < 0)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "P2P AllReduce param pack failed");
    void *params[21];
    for (int64_t i = 0; i < nargs; ++i) params[i] = &kargs[i];
    if (st->cu.is_capturing) {
        if (!rt_capture_group(st, pg->pg_id, 0, true, errcode, errbuf, errsz)) return false;
    } else {
        RtWork *w = rt_track_prepare(st, pg, stream);
        if (!w) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "cannot track P2P stream");
        if (pg->p2p_has_last_stream && pg->p2p_last_stream != stream && !rt_p2p_handoff(st, pg, stream, errcode, errbuf, errsz)) return false;
        rt_track_commit(st, pg, stream, w);
        pg->p2p_last_stream = stream;
        pg->p2p_has_last_stream = true;
    }
    CUresult lr = st->cu.cuLaunchKernel(g_nccl_p2p.ar_fns[lo.fn_id], (unsigned)lo.nctas, 1u, 1u, (unsigned)lo.nthreads,
                                        1u, 1u, 0, stream, params, NULL);
    rt_track_done(st, stream);
    if (lr != CUDA_SUCCESS)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "P2P one-shot AllReduce kernel launch failed: %d",
                            (int)lr);
    st->cuda_launches++;
    return true;
}

/* Capture records a graph, not pending eager work. */
static bool rt_nccl_before_launch(RtState *st, RtDistGroup *pg, char *ec, char *eb, size_t es) {
    if (st->cu.is_capturing) return rt_capture_group(st, pg->pg_id, 0, false, ec, eb, es);
    rt_nccl_track_fallback(st, pg);
    return true;
}

/* Capture-safe on the active compute stream. Never fall back after an attempted launch. */
static bool rt_p2p_allreduce_stream(RtState *st, int id, uint64_t ih, uint64_t oh, const char *op,
                                    char *payload, size_t size, char *ec, char *eb, size_t cap) {
    RtDistGroup *pg = rt_dist_get_group(id, ec, eb, cap);
    if (!pg) return false;
    const char *unsupported = "DIST_P2P_ALLREDUCE requires an active nccl process group";
    if (!g_nccl.loaded) return rt_dist_errf(ec, eb, cap, "ERR_UNSUPPORTED", "%s", unsupported);
    if (!st || !st->is_cuda || !st->cu.loaded)
        return rt_dist_errf(ec, eb, cap, "ERR_NO_CUDA", "DIST_P2P_ALLREDUCE requires --backend cuda");
    int64_t rop = p2p_as_parse_redop(P2P_STR(op));
    if (rop < 0) return rt_dist_errf(ec, eb, cap, "ERR_INVALID_ARG", "unsupported P2P allreduce op: %s", op);
    RtSlot *in = rt_lookup_handle(st, ih), *out = rt_lookup_handle(st, oh);
    RtP2pSlotDesc ds[] = {rt_p2p_slot(in), rt_p2p_slot(out)};
    int64_t plan[4];
    int64_t rc = w8d_p2p_ar_stream_plan(P2P_IN(*pg), P2P_IN(ds), P2P_OUT(plan));
    if (rc == -1) return rt_dist_errf(ec, eb, cap, "ERR_UNSUPPORTED", "%s", unsupported);
    if (rc == -2) return rt_dist_errf(ec, eb, cap, "ERR_STALE_HANDLE", "stale handle in DIST_P2P_ALLREDUCE");
    if (rc < 0) return rt_dist_errf(ec, eb, cap, "ERR_INVALID_ARG", rc == -4 ? "unsupported dtype in DIST_P2P_ALLREDUCE"
                                                                           : "DIST_P2P_ALLREDUCE requires matching CUDA slots");
    CUstream s = st->cu.stream;
    const char *route = plan[0] ? "local" : "noop";
    if (plan[0] == 1 && (st->cu.cuMemcpyDtoDAsync_v2 || st->cu.cuMemcpyDtoD_v2)) {
        CUresult cr = rt_p2p_d2d(st, out->dev_ptr, in->dev_ptr, plan[2], s);
        if (cr != CUDA_SUCCESS) return rt_dist_errf(ec, eb, cap, "ERR_CUDA", "local copy failed in DIST_P2P_ALLREDUCE: %d", (int)cr);
    } else if (plan[0] == 3 && rt_p2p_ar_eligible(pg, in, rop & 255)) {
        if (!rt_p2p_ar_launch_on_stream(st, pg, in, out, rop & 255, s, ec, eb, cap)) return false;
        route = "p2p";
    } else if (plan[0] == 3) {
        if (!rt_nccl_before_launch(st, pg, ec, eb, cap)) return false;
        ncclResult_t nr = g_nccl.ncclAllReduce(rt_p2p_slot_ptr(in), rt_p2p_slot_ptr(out), in->numel,
                                               (ncclDataType_t)plan[1], (ncclRedOp_t)(rop >> 8), pg->nccl_comm, s);
        rt_track_done(st, s);
        if (nr != ncclSuccess) {
            if (!st->cu.is_capturing) rt_nccl_abort_comm(pg);
            return rt_dist_errf(ec, eb, cap, "ERR_DIST_NCCL", "ncclAllReduce fallback failed in DIST_P2P_ALLREDUCE");
        }
        route = "nccl";
    }
    snprintf(payload, size, "%s", route);
    return true;
}

/* Bind the context-owned BF16 module once; split children reuse it without another fallible load. */
static bool rt_nccl_comm_ensure_bf16_mod(RtState *st, RtDistGroup *pg,
                                         char *errcode, char *errbuf, size_t errsz) {
    if (!pg) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "BF16 wire cast requires a live process group");
    if (!st || !st->is_cuda || !st->cu.loaded || !st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction) return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "CUDA module API unavailable for BF16 wire cast");
    if (!st->cu.dist_bf16_cast_mod || !st->cu.dist_fn_f32_to_bf16 || !st->cu.dist_fn_bf16_to_f32) {
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "BF16 wire cast: built without generated PTX overlay");
#else
        static const char *const knames[] = {"alien_dist_f32_to_bf16", "alien_dist_bf16_to_f32"};
        CUfunction fns[2] = {NULL, NULL};
        if (!rt_p2p_load_mod(st, "BF16 wire cast", RT_CUDA_DIST_BF16_CAST_PTX, knames, 2, fns,
                             &st->cu.dist_bf16_cast_mod, errcode, errbuf, errsz)) return false;
        st->cu.dist_fn_f32_to_bf16 = fns[0];
        st->cu.dist_fn_bf16_to_f32 = fns[1];
#endif
    }
    pg->fn_f32_to_bf16 = st->cu.dist_fn_f32_to_bf16;
    pg->fn_bf16_to_f32 = st->cu.dist_fn_bf16_to_f32;
    return true;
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

/* Bound a comm_done slot without joining later ops, or drain the stream (-1). Only a full drain
 * clears all waited slots. Ordinary waits allow 5000 ms abort grace outside teardown. */
static bool rt_comm_wait(RtState *st, RtDistGroup *pg, int slot, int64_t ms, bool abort_on_timeout,
                         char *ec, char *eb, size_t es) {
    if (slot >= RT_NCCL_COMM_EV_SLOTS) return false;
    CUevent ev = slot < 0 ? NULL : pg->nccl_ev_done[slot];
    if (slot < 0 ? !pg->nccl_comm_stream : !ev) return true;
    int64_t tmo = rt_nccl_timeout_override(ms);
    return rt_p2p_bounded_wait(st, pg, pg->nccl_comm_stream, ev, tmo > 0 ? tmo : ms,
                               abort_on_timeout | (ev ? 0 : 4), NULL,
                               ev ? "nccl_comm event wait" : "nccl_comm_stream drain", ec, eb, es);
}

static bool rt_nccl_comm_drain_bounded(RtState *st, RtDistGroup *pg, int64_t ms, bool abort_on_timeout,
                                       char *ec, char *eb, size_t es) {
    return !pg || rt_comm_wait(st, pg, -1, ms, abort_on_timeout, ec, eb, es);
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
    return p2p_as_track(P2P_OUT(*pg), slot, (intptr_t)stream, do_write ? 2 : 1) >= 0 ||
           rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "too many distinct streams waiting on comm slot %d (max 16)", slot);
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
    return p2p_as_track(P2P_OUT(*pg), slot, (intptr_t)stream, 0) == 1;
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
    int64_t n = w8d_p2p_comm_sync_plan(P2P_IN(g_dist_groups), (intptr_t)g_rt_reg_owner, (intptr_t)st->cu.stream,
                                       only_waited, P2P_OUT(items));
    for (int64_t k = 0; k < n; ++k) {
        RtDistGroup *pg = &g_dist_groups[items[k][0]];
        int s = (int)items[k][1];
        /* Skip slots not waited on by st->cu.stream so unrelated streams never abort collectives. */
        if (s >= 0 && !rt_nccl_slot_waited_by_stream(pg, s, st->cu.stream)) continue;
        if (!rt_comm_wait(st, pg, s, items[k][2], abort_on_timeout, errcode, errbuf, errsz)) return false;
        if (s >= 0) (void)w8d_p2p_comm_slot_ctrl((uint8_t *)pg, (int64_t)sizeof(*pg), s, 0);
    }
    return true;
}

static bool rt_wait_done(RtState *st, RtDistGroup *pg, int slot, char *ec, char *eb, size_t es) {
    if (!rt_nccl_slot_track_stream(pg, slot, st->cu.stream, false, ec, eb, es)) return false;
    CUresult r = st->cu.cuStreamWaitEvent(st->cu.stream, pg->nccl_ev_done[slot], 0u);
    if (r != CUDA_SUCCESS)
        return rt_dist_errf(ec, eb, es, "ERR_CUDA", "cuStreamWaitEvent on comm_done[%d] failed (%d)", slot, (int)r);
    return rt_nccl_slot_track_stream(pg, slot, st->cu.stream, true, ec, eb, es);
}

/* Orders a blocking collective on st->cu.stream after any in-flight async op on pg->nccl_comm_stream. */
static bool rt_nccl_comm_order_sync_op(RtState *st, RtDistGroup *pg, char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_capturing || !pg || !pg->nccl_comm_stream) return true;
    int64_t slot = w8d_p2p_comm_slot_ctrl((uint8_t *)pg, (int64_t)sizeof(*pg), 0, 4);
    if (slot < 0 || !st->cu.cuStreamWaitEvent) return true;
    return rt_wait_done(st, pg, (int)slot, errcode, errbuf, errsz);
}

static void rt_nccl_comm_free_group(RtState *st, RtDistGroup *pg) {
    if (!pg) return;
    bool free_ok = rt_can_drain(st);
    CUstream stream = pg->nccl_comm_stream;
    bool own_stream = free_ok && stream && !rt_streams_shared(st, pg, stream);
    if (stream && free_ok) {
        /* Also bound standalone cleanup, but never reset an enclosing destroy deadline or its abort grace. */
        int64_t prev = rt_teardown_begin(pg, -1);
        if (pg->aborted) rt_nccl_abort_comm(pg);
        int flags = pg->aborted ? 16 : (own_stream ? 1 | 32 : 1);
        rt_p2p_bounded_wait(st, pg, stream, NULL, rt_teardown_remaining(), flags, &free_ok,
                            "nccl_comm_stream drain", NULL, NULL, 0);
        g_rt_teardown_deadline_ms = prev;
    }
    RtW8dP2pCommFree cf;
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
    if (stream) {
        if (free_ok && own_stream && st->cu.cuStreamDestroy_v2) (void)st->cu.cuStreamDestroy_v2(stream);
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
    int64_t a64 = p2p_as_resize(need_bytes, pg->bf16_send_cap, pg->bf16_recv_cap);
    if (!a64) return true;
    if (a64 < 0) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "BF16 comm staging size overflow");
    size_t aligned = (size_t)a64;
    if (!st->cu.cuMemAlloc_v2 || !st->cu.cuMemFree_v2)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "cuMemAlloc_v2 unavailable for BF16 comm staging");
    /* Bounded drain before releasing old staging buffers so no in-flight kernel aliases them
     * and a dead/unmatched peer cannot hang resize. */
    if (pg->nccl_comm_stream && (pg->bf16_send_buf || pg->bf16_recv_buf) &&
        !rt_nccl_comm_drain_bounded(st, pg, pg->timeout_ms > 0 ? (int64_t)pg->timeout_ms : 30000, true, errcode, errbuf,
                                    errsz))
        return false;
    if (pg->bf16_send_buf) (void)st->cu.cuMemFree_v2(pg->bf16_send_buf);
    if (pg->bf16_recv_buf) (void)st->cu.cuMemFree_v2(pg->bf16_recv_buf);
    pg->bf16_send_buf = pg->bf16_recv_buf = 0;
    pg->bf16_send_cap = pg->bf16_recv_cap = 0;
    CUdeviceptr nb[2] = {0, 0};
    if (st->cu.cuMemAlloc_v2(&nb[0], aligned) != CUDA_SUCCESS || !nb[0] ||
        st->cu.cuMemAlloc_v2(&nb[1], aligned) != CUDA_SUCCESS || !nb[1]) {
        if (nb[0]) (void)st->cu.cuMemFree_v2(nb[0]);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "OOM allocating BF16 comm staging (%zu bytes)", aligned);
    }
    pg->bf16_send_buf = nb[0];
    pg->bf16_recv_buf = nb[1];
    pg->bf16_send_cap = pg->bf16_recv_cap = aligned;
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

static bool rt_nccl_comm_sync(RtState *st, int pg_id, char *errcode, char *errbuf, size_t errsz) {
    if (dist_reject_capture(st, errcode, errbuf, errsz)) return false;
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    return pg && (!pg->nccl_comm_stream ||
                  rt_nccl_comm_drain_bounded(st, pg, pg->timeout_ms > 0 ? (int64_t)pg->timeout_ms : 30000, true,
                                             errcode, errbuf, errsz));
}

static RtDistGroup *rt_comm_slot(RtState *st, int id, int slot, char *ec, char *eb, size_t es) {
    if (dist_reject_capture(st, ec, eb, es)) return NULL;
    if ((unsigned)slot < RT_NCCL_COMM_EV_SLOTS) return rt_dist_get_group(id, ec, eb, es);
    rt_dist_errf(ec, eb, es, "ERR_INVALID_ARG", "ev_slot %d out of range [0, %d)", slot, RT_NCCL_COMM_EV_SLOTS);
    return NULL;
}

static bool rt_nccl_comm_wait(RtState *st, int pg_id, int ev_slot, char *errcode, char *errbuf, size_t errsz) {
    RtDistGroup *pg = rt_comm_slot(st, pg_id, ev_slot, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!pg->nccl_comm_stream || !pg->nccl_ev_done[ev_slot] || !pg->nccl_ev_done_recorded[ev_slot])
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                            "DIST_COMM_WAIT: event slot %d has no recorded async op", ev_slot);
    return rt_wait_done(st, pg, ev_slot, errcode, errbuf, errsz);
}

/* Returns true if two non-empty CUDA device byte ranges [a0, a0+an) and [b0, b0+bn) overlap. */
static inline bool rt_nccl_dev_ranges_overlap(CUdeviceptr a0, size_t an, CUdeviceptr b0, size_t bn) {
    return p2p_as_dev_ranges_overlap((int64_t)a0, (int64_t)an, (int64_t)b0, (int64_t)bn) != 0;
}

/* Map asynchronous planner failures to runtime error classes. */
static bool rt_nccl_comm_plan_fail(int64_t rc, const char *verb, char *errcode, char *errbuf, size_t errsz) {
    static const char *const codes[25] = {
        [1] = "ERR_STALE_HANDLE", [11] = "ERR_SHAPE", [12] = "ERR_SHAPE", [13] = "ERR_NO_CUDA",
        [15] = "ERR_UNSUPPORTED", [16] = "ERR_DIST_NCCL", [21] = "ERR_DTYPE", [24] = "ERR_SHAPE"};
    const char *ec = rc < 0 && rc >= -24 && codes[-rc] ? codes[-rc] : "ERR_INVALID_ARG";
    return rt_dist_errf(errcode, errbuf, errsz, ec, "%s validation failed (%" PRId64 ")", verb, rc);
}

/* The compute handoff and old slot retirement must precede any work on the dedicated stream.
 * Every failure after submission drains that stream before returning to the caller. */
static bool rt_nccl_comm_run_async(RtState *st, int pg_id, int kind, const char *verb, uint64_t in_h, uint64_t out_h,
                                   int world, const int64_t *send, const int64_t *recv, ncclRedOp_t op, bool bf16,
                                   int slot, char *ec, char *eb, size_t cap) {
    RtDistGroup *pg = rt_comm_slot(st, pg_id, slot, ec, eb, cap);
    if (!pg || !rt_nccl_comm_ensure_stream(st, pg, ec, eb, cap)) return false;
    RtSlot *in = rt_lookup_handle(st, in_h), *out = rt_lookup_handle(st, out_h);
    int w = pg->world_size;
    RtP2pA2avIn q = {{kind, w, pg->rank, world, slot, bf16, g_nccl_p2p.p2p_ok, !!st->cu.cuMemcpyDtoDAsync_v2,
                       1, (int64_t)in_h, (int64_t)out_h}, {rt_p2p_slot(in), rt_p2p_slot(out)}};
    RtP2pWire a;
    int64_t bytes = (int64_t)world * 8;
    int64_t len = p2p_as_async_plan(P2P_IN(q), (const uint8_t *)send, bytes, (const uint8_t *)recv, bytes, P2P_OUT(a));
    if (len == -20) return rt_dist_errf(ec, eb, cap, "ERR_INVALID_ARG", "%s invalid world_size or NULL splits", verb);
    if (len < 0) return rt_nccl_comm_plan_fail(len, verb, ec, eb, cap);
    if (a.out.stage_bytes) {
        if (!rt_nccl_comm_require_bf16_group(st, pg, ec, eb, cap) ||
            !rt_nccl_comm_ensure_bf16_bufs(st, pg, a.out.stage_bytes, ec, eb, cap)) return false;
        a.meta[3] = pg->bf16_send_buf;
        a.meta[4] = pg->bf16_recv_buf;
    }
    CUstream cs = pg->nccl_comm_stream;
    if (st->cu.cuEventRecord(pg->nccl_ev_compute_ready, st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuStreamWaitEvent(cs, pg->nccl_ev_compute_ready, 0u) != CUDA_SUCCESS)
        return rt_dist_errf(ec, eb, cap, "ERR_CUDA", "%s compute_ready handoff failed", verb);
    int64_t ms = pg->timeout_ms > 0 ? pg->timeout_ms : 30000;
    if (w8d_p2p_comm_slot_ctrl(P2P_OUT(*pg), slot, 2) > 0) {
        if (!rt_comm_wait(st, pg, slot, ms, true, ec, eb, cap)) return false;
        (void)w8d_p2p_comm_slot_ctrl(P2P_OUT(*pg), slot, 0);
    }
    uint64_t n = a.out.send_tot, m = a.out.recv_tot;
    CUdeviceptr sb = a.meta[3], rb = a.meta[4];
    ncclDataType_t dt = (ncclDataType_t)a.out.ndt;
    if (a.out.do_cast && n && !rt_nccl_comm_launch_cast(st, pg->fn_f32_to_bf16, in->dev_ptr, sb, n, cs, ec, eb, cap)) goto fail;
    if (kind != 4 && (n || m)) {
        RtP2pTransfers p;
        if (w8d_p2p_build_a2a_ops(P2P_IN(a.meta), (const uint8_t *)a.splits, len, P2P_OUT(p)) < 0) {
            rt_dist_errf(ec, eb, cap, "ERR_INVALID_ARG", "%s transfer plan overflow", verb);
            goto fail;
        }
        if (p.bytes && st->cu.cuMemcpyDtoDAsync_v2(p.dst, p.src, p.bytes, cs) != CUDA_SUCCESS) {
            rt_dist_errf(ec, eb, cap, "ERR_CUDA", "%s local copy failed", verb);
            goto fail;
        }
        if (!rt_p2p_xfers(pg, p.ops, p.n, dt, cs, kind == 3)) {
            rt_dist_errf(ec, eb, cap, "ERR_DIST_NCCL", "%s NCCL grouped send/recv failed", verb);
            goto fail;
        }
    } else if (n && w == 1 && sb != rb) {
        if (!st->cu.cuMemcpyDtoDAsync_v2) {
            if (!st->cu.cuMemcpyDtoD_v2) {
                rt_dist_errf(ec, eb, cap, "ERR_NO_CUDA", "%s requires cuMemcpyDtoDAsync_v2", verb);
                goto fail;
            }
            if (!rt_nccl_comm_drain_bounded(st, pg, ms, true, ec, eb, cap)) return false;
        }
        CUresult cr = rt_p2p_d2d(st, rb, sb, a.meta[7], cs);
        if (cr != CUDA_SUCCESS) {
            rt_dist_errf(ec, eb, cap, "ERR_CUDA", "%s W=1 copy failed (%d)", verb, (int)cr);
            goto fail;
        }
    } else if (n && w > 1 && g_nccl.ncclAllReduce((void *)(uintptr_t)sb, (void *)(uintptr_t)rb, n, dt, op,
                                                  pg->nccl_comm, cs) != ncclSuccess) {
        rt_dist_errf(ec, eb, cap, "ERR_DIST_NCCL", "%s ncclAllReduce failed", verb);
        goto fail;
    }
    if (a.out.do_cast && m && !rt_nccl_comm_launch_cast(st, pg->fn_bf16_to_f32, rb, out->dev_ptr, m, cs, ec, eb, cap)) goto fail;
    if (st->cu.cuEventRecord(pg->nccl_ev_done[slot], cs) != CUDA_SUCCESS) {
        rt_dist_errf(ec, eb, cap, "ERR_CUDA", "cuEventRecord comm_done[%d] failed", slot);
        goto fail;
    }
    (void)w8d_p2p_comm_slot_ctrl(P2P_OUT(*pg), slot, 3);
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

/* W8D checks arity before optional token access. Unknown verbs fall through to the next dispatcher. */
RT_NOINLINE static int rt_nccl_p2p_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                                char *payload, size_t size, char *ec, char *eb, size_t cap) {
    if (strncmp(verb, "DIST_", 5)) return 0;
    payload[0] = '\0';
    uint8_t flat[384];
    RtW8dSpan spans[12] = {0};
    size_t n = rt_w8d_pack_toks(verb, toks, ntoks, 12, flat, sizeof(flat), spans);
    RtW8dP2pReq q = {.ntoks = ntoks};
    int v = (int)w8d_p2p_parse_dispatch(flat, n, P2P_IN(spans), P2P_OUT(q));
    if (!v) return 0;
    if (v < 0) {
        rt_op_errf(ec, eb, cap, "ERR_PARSE", "%s invalid argument count or format", verb);
        return -1;
    }
    int id = (int)q.pg_id;
    uint64_t h = 0;
    RtDistGroup *pg;
    switch (v) {
    case 1: case 2: case 3:
        if (p2p_as_route(P2P_OUT(q), NULL, 0, NULL, 0) < 0 ||
            !rt_nccl_sendrecv(st, id, q.a0, q.h0, q.a1, (RtDtype)q.a2, q.aux0, &h, ec, eb, cap)) return -1;
        break;
    case 4:
        if (!rt_nccl_alltoall(st, id, q.seq, q.h0, q.h1, &h, ec, eb, cap)) return -1;
        break;
    case 5: {
        int rank, world;
        if (!rt_nccl_split(st, id, q.a0, q.a1, q.a2, &rank, &world, ec, eb, cap)) return -1;
        snprintf(payload, size, "%d %d %d", rank >= 0 ? (int)q.a0 : -1, rank, world);
        return 1;
    }
    case 6: return rt_p2p_ar_init(st, id, (size_t)q.a0, payload, size, ec, eb, cap) ? 1 : -1;
    case 7: case 16:
        if (!rt_dist_group_live(id)) {
            rt_op_errf(ec, eb, cap, "ERR_INVALID_ARG", "invalid or inactive pg_id %d", id);
            return -1;
        }
        return rt_p2p_info(st, id, v == 7 ? 2 : 3, payload, size) ? 1 : -1;
    case 8: return rt_p2p_allreduce_stream(st, id, q.h0, q.h1, toks[6], payload, size, ec, eb, cap) ? 1 : -1;
    case 9: case 11:
        if (dist_reject_capture(st, ec, eb, cap) || !(pg = rt_dist_get_group(id, ec, eb, cap))) return -1;
        if (v == 9) {
            if (!rt_p2p_ar_free_group(st, pg, true, 0, ec, eb, cap)) return -1;
            break;
        }
        if (!rt_nccl_comm_ensure_stream(st, pg, ec, eb, cap)) return -1;
        {
            char code[32], msg[128];
            bool bf = rt_nccl_comm_require_bf16_group(st, pg, code, msg, sizeof(msg));
            snprintf(payload, size, "ready=1 bf16=%d", bf);
            return 1;
        }
    case 10: {
        int kind = RT_DIST_FAULT_NONE, rank = -1;
        if (!rt_dist_fault_parse(toks[3], &kind, &rank)) {
            rt_op_errf(ec, eb, cap, "ERR_PARSE", "DIST_FAULT expects valid fault spec");
            return -1;
        }
        g_dist_fault.armed_kind = kind;
        g_dist_fault.armed_rank = rank;
        snprintf(payload, size, "armed=%s", toks[3]);
        return 1;
    }
    case 12: case 13: {
        const char *wire = q.aux0 ? toks[v == 12 ? 6 : 7] : "", *op = v == 13 ? toks[4] : "";
        int64_t rc = p2p_as_route(P2P_OUT(q), P2P_STR(wire), P2P_STR(op));
        if (rc < 0) {
            rt_op_errf(ec, eb, cap, "ERR_INVALID_ARG", rc == -1 ? "invalid wire precision '%s' (expected f32, native, or bf16)"
                                                               : "DIST_ALLREDUCE_ASYNC invalid op '%s'", rc == -1 ? wire : op);
            return -1;
        }
        if (!rt_nccl_comm_run_async(st, id, q.a1, verb, q.h0, q.h1, 0, NULL, NULL, (ncclRedOp_t)q.aux1,
                                    q.a2 != 0, q.a0, ec, eb, cap)) return -1;
        break;
    }
    case 14: if (!rt_nccl_comm_wait(st, id, q.a0, ec, eb, cap)) return -1; break;
    case 15: if (!rt_nccl_comm_sync(st, id, ec, eb, cap)) return -1; break;
    default: return 0;
    }
    snprintf(payload, size, "%" PRIu64, h);
    return 1;
}

#undef P2P_STR
#undef P2P_IN
#undef P2P_OUT
#endif /* ALIEN_ML_RT_NCCL_P2P_H */

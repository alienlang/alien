#ifndef ALIEN_ML_RT_DW_STREAM_CUDA_H
#define ALIEN_ML_RT_DW_STREAM_CUDA_H

/* CUDA driver adapter for rt_dw_stream.c. The copy stream serializes use of
 * the reusable device input staging region independently of slab leases. */
static int dw_cuda_open(DwCuda *cu) {
    cu->lib = dlopen("libcuda.so.1", RTLD_NOW | RTLD_LOCAL);
    if (!cu->lib) return RT_DW_UNAVAILABLE;
#define DW_LOAD(field, symbol, args) do { \
        void *p = dlsym(cu->lib, #symbol); \
        _Static_assert(sizeof(cu->field) == sizeof(p), "CUDA function pointer size"); \
        if (!p) goto unavailable; \
        memcpy(&cu->field, &p, sizeof(p)); \
    } while (0);
    DW_CUDA_SYMBOLS(DW_LOAD)
#undef DW_LOAD
    CUdevice device;
    int major;
    if (!dw_little_endian() || cu->cuInit(0) || cu->cuCtxGetCurrent(&cu->ctx) || !cu->ctx ||
        cu->cuCtxGetDevice(&device) || cu->cuDeviceGetAttribute(&major, CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MAJOR,
                                                             device) || major < 8) goto unavailable;
    return RT_DW_OK;
unavailable:
    dlclose(cu->lib);
    memset(cu, 0, sizeof(*cu));
    return RT_DW_UNAVAILABLE;
}

static CUresult dw_cuda_module(DwCuda *cu) {
    /* Adjacent source sections avoid a single oversized C string literal. */
    char ptx[sizeof(dw_ptx_header) + sizeof(dw_ptx_dense) + sizeof(dw_ptx_hash) + sizeof(dw_ptx_uhm) - 3];
    char *p = ptx;
    memcpy(p, dw_ptx_header, sizeof(dw_ptx_header) - 1); p += sizeof(dw_ptx_header) - 1;
    memcpy(p, dw_ptx_dense, sizeof(dw_ptx_dense) - 1); p += sizeof(dw_ptx_dense) - 1;
    memcpy(p, dw_ptx_hash, sizeof(dw_ptx_hash) - 1); p += sizeof(dw_ptx_hash) - 1;
    memcpy(p, dw_ptx_uhm, sizeof(dw_ptx_uhm));
    CUresult rc = cu->cuModuleLoadDataEx(&cu->module, ptx, 0, NULL, NULL);
    if (!rc) rc = cu->cuModuleGetFunction(&cu->dense, cu->module, "dw_stream_dense_preproc_bf16");
    if (!rc) rc = cu->cuModuleGetFunction(&cu->hash, cu->module, "dw_stream_jagged_hash_mod");
    if (!rc) rc = cu->cuModuleGetFunction(&cu->uhm, cu->module, "dw_stream_uhm_trunc_pad");
    return rc;
}

static int dw_cuda_setup(rt_dw_stream_t *st) {
    enum { CU_MEMHOSTALLOC_PORTABLE = 1, CU_MEMHOSTALLOC_WRITECOMBINED = 4,
           CU_STREAM_NON_BLOCKING = 1, CU_EVENT_DISABLE_TIMING = 2 };
    DwCuda *cu = &st->cu;
    size_t options = dw_options_bytes(st);
    if (dw_cuda_module(cu)) return RT_DW_CUDA_ERROR;
    if (cu->cuMemHostAlloc(&st->host_ring, st->input_layout.bytes * RT_DW_HOST_SLOTS,
                           CU_MEMHOSTALLOC_PORTABLE | CU_MEMHOSTALLOC_WRITECOMBINED) ||
        cu->cuMemAlloc(&cu->slabs, st->output_layout.bytes * RT_DW_SLAB_SLOTS) ||
        cu->cuMemAlloc(&cu->stage, st->stage_layout.bytes) ||
        (options && cu->cuMemAlloc(&cu->options, options))) return RT_DW_CUDA_ERROR;
    if ((cu->slabs % DW_ALIGN) ||
        (options && cu->cuMemcpyHtoD(cu->options, st->options, options)) ||
        cu->cuStreamCreate(&cu->copy, CU_STREAM_NON_BLOCKING) ||
        cu->cuEventCreate(&cu->input_done, CU_EVENT_DISABLE_TIMING)) return RT_DW_CUDA_ERROR;
    for (unsigned i = 0; i < RT_DW_SLAB_SLOTS; ++i) {
        DwOutput *o = &st->output[i];
        if (cu->cuEventCreate(&o->ready, CU_EVENT_DISABLE_TIMING) ||
            cu->cuEventCreate(&o->consumed, CU_EVENT_DISABLE_TIMING)) return RT_DW_CUDA_ERROR;
    }
    return RT_DW_OK;
}

static void dw_cuda_free(rt_dw_stream_t *st) {
    DwCuda *cu = &st->cu;
    for (unsigned i = 0; i < RT_DW_SLAB_SLOTS; ++i) {
        if (st->output[i].ready) cu->cuEventDestroy(st->output[i].ready);
        if (st->output[i].consumed) cu->cuEventDestroy(st->output[i].consumed);
    }
    if (cu->input_done) cu->cuEventDestroy(cu->input_done);
    if (cu->copy) cu->cuStreamDestroy(cu->copy);
    if (cu->options) cu->cuMemFree(cu->options);
    if (cu->stage) cu->cuMemFree(cu->stage);
    if (cu->slabs) cu->cuMemFree(cu->slabs);
    if (st->host_ring) cu->cuMemFreeHost(st->host_ring);
    if (cu->module) cu->cuModuleUnload(cu->module);
    dlclose(cu->lib);
}

static int dw_cuda_drain(rt_dw_stream_t *st) {
    DwCuda *cu = &st->cu;
    int rc = cu->cuStreamSynchronize(cu->copy) ? RT_DW_CUDA_ERROR : RT_DW_OK;
    for (unsigned i = 0; i < RT_DW_SLAB_SLOTS; ++i)
        if (st->output[i].released && cu->cuEventSynchronize(st->output[i].consumed)) rc = RT_DW_CUDA_ERROR;
    return rc;
}

static CUresult dw_cuda_launch(DwCuda *cu, CUfunction kernel, size_t work, void **args) {
    if (!work) return CUDA_SUCCESS;
    size_t blocks = (work + 255) / 256;
    if (blocks > 65535) blocks = 65535;
    return cu->cuLaunchKernel(kernel, (unsigned)blocks, 1, 1, 256, 1, 1, 0, cu->copy, args, NULL);
}

static CUresult dw_cuda_dense(rt_dw_stream_t *st, const rt_dw_gpu_slab_t *v) {
    DwCuda *cu = &st->cu;
    CUdeviceptr x = cu->stage + st->stage_layout.at[RT_DW_DENSE];
    CUdeviceptr mean = cu->options, inv = mean + (size_t)st->cfg.d_dense * 4;
    CUdeviceptr out = v->d_dense_bf16, fault = 0;
    int64_t numel = (int64_t)st->dense, cols = st->cfg.d_dense;
    void *args[] = {&x, &numel, &mean, &cols, &inv, &cols, &out, &numel, &fault};
    return dw_cuda_launch(cu, cu->dense, (st->dense + 3) / 4, args);
}

static CUresult dw_cuda_hash(rt_dw_stream_t *st, const DwHost *h, const rt_dw_gpu_slab_t *v) {
    DwCuda *cu = &st->cu;
    CUdeviceptr ids = cu->stage + st->stage_layout.at[RT_DW_SPARSE_IDS];
    CUdeviceptr offsets = v->d_sparse_offsets, rows = cu->options + (size_t)st->cfg.d_dense * 8;
    CUdeviceptr out = v->d_sparse_ids, fault = 0;
    int64_t nnz = (int64_t)h->sparse_ids, offs = (int64_t)st->sparse_rows + 1;
    int64_t tables = st->cfg.n_tables, batch = st->cfg.batch_size;
    uint64_t seed = st->cfg.hash_seed;
    uint32_t wide = st->offset_width == 8;
    void *args[] = {&ids, &nnz, &offsets, &offs, &rows, &tables, &out, &nnz, &batch, &seed, &wide, &fault};
    return dw_cuda_launch(cu, cu->hash, h->sparse_ids, args);
}

static CUresult dw_cuda_uhm(rt_dw_stream_t *st, const DwHost *h, const rt_dw_gpu_slab_t *v) {
    DwCuda *cu = &st->cu;
    CUdeviceptr offsets = cu->stage + st->stage_layout.at[RT_DW_UHM_LENGTHS];
    CUdeviceptr ids = cu->stage + st->stage_layout.at[RT_DW_UHM_IDS];
    CUdeviceptr out = v->d_uhm_ids, fault = 0;
    int64_t offs = (int64_t)st->uhm_rows + 1, nnz = (int64_t)h->uhm_ids;
    int64_t cells = (int64_t)st->uhm_cells, len = st->cfg.uhm_max_len;
    void *args[] = {&offsets, &offs, &ids, &nnz, &out, &cells, &len, &fault};
    return dw_cuda_launch(cu, cu->uhm, st->uhm_cells, args);
}

static int dw_cuda_submit(rt_dw_stream_t *st, const DwHost *h, DwOutput *o) {
    DwCuda *cu = &st->cu;
    const rt_dw_gpu_slab_t *v = &o->view;
    if (o->released && cu->cuStreamWaitEvent(cu->copy, o->consumed, 0)) return RT_DW_CUDA_ERROR;
    const CUdeviceptr dst[] = {
        cu->stage + st->stage_layout.at[RT_DW_DENSE], v->d_sparse_offsets,
        cu->stage + st->stage_layout.at[RT_DW_SPARSE_IDS], cu->stage + st->stage_layout.at[RT_DW_UHM_LENGTHS],
        cu->stage + st->stage_layout.at[RT_DW_UHM_IDS], v->d_labels, v->d_weights
    };
    const size_t bytes[] = {st->dense * 4, (st->sparse_rows + 1) * st->offset_width, h->sparse_ids * 8,
                            st->uhm_cells ? (st->uhm_rows + 1) * 8 : 0, st->uhm_cells ? h->uhm_ids * 8 : 0,
                            st->labels * 4, st->labels * 4};
    for (unsigned i = 0; i < RT_DW_COLUMNS; ++i)
        if (bytes[i] && cu->cuMemcpyHtoDAsync(dst[i], dw_input(st, h, i), bytes[i], cu->copy)) return RT_DW_CUDA_ERROR;
    if (cu->cuEventRecord(cu->input_done, cu->copy) || dw_cuda_dense(st, v) || dw_cuda_hash(st, h, v) ||
        dw_cuda_uhm(st, h, v) || cu->cuEventRecord(o->ready, cu->copy)) return RT_DW_CUDA_ERROR;
    return RT_DW_OK;
}
#endif

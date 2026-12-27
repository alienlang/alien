#ifndef ALIEN_ML_RT_DW_STREAM_CUDA_H
#define ALIEN_ML_RT_DW_STREAM_CUDA_H

/* Typed CUDA driver calls for rt_dw_stream.c. The copy stream serializes use of
 * the reusable device input staging region independently of slab leases. All
 * driver symbols are loaded or none, so a live handle implies its calls exist. */
static int dw_cuda_open(DwCuda *cu) {
    void *p = NULL;
    CUdevice device;
    int major;
    const uint32_t one = 1;
    cu->lib = dlopen("libcuda.so.1", RTLD_NOW | RTLD_LOCAL);
    if (!cu->lib) return RT_DW_UNAVAILABLE;
#define DW_LOAD(field, symbol, args) \
    _Static_assert(sizeof(cu->field) == sizeof(p), "CUDA function pointer size"); \
    if (!(p = dlsym(cu->lib, #symbol))) goto unavailable; \
    memcpy(&cu->field, &p, sizeof(p));
    DW_CUDA_SYMBOLS(DW_LOAD)
#undef DW_LOAD
    if (!cu->cuInit(0) && !cu->cuCtxGetCurrent(&cu->ctx) && cu->ctx && !cu->cuCtxGetDevice(&device) &&
        !cu->cuDeviceGetAttribute(&major, CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MAJOR, device) &&
        dw_fs_cuda_caps_ok(&one, (uintptr_t)cu->ctx, major)) return RT_DW_OK;
unavailable:
    dlclose(cu->lib);
    memset(cu, 0, sizeof(*cu));
    return RT_DW_UNAVAILABLE;
}

static int dw_cuda_setup(rt_dw_stream_t *st, const DwAllocSizes *sz) {
    enum { CU_MEMHOSTALLOC_PORTABLE = 1, CU_MEMHOSTALLOC_WRITECOMBINED = 4,
           CU_STREAM_NON_BLOCKING = 1, CU_EVENT_DISABLE_TIMING = 2 };
    static const char *const kernels[3] = {"dw_stream_dense_preproc_bf16", "dw_stream_jagged_hash_mod", "dw_stream_uhm_trunc_pad"};
    DwCuda *cu = &st->cu;
    CUresult rc = cu->cuModuleLoadDataEx(&cu->module, dw_stream_ptx, 0, NULL, NULL);
    for (unsigned i = 0; i < 3 && !rc; ++i) rc = cu->cuModuleGetFunction(&cu->fn[i], cu->module, kernels[i]);
    if (rc || cu->cuMemHostAlloc(&st->host_ring, (size_t)sz->host_ring, CU_MEMHOSTALLOC_PORTABLE | CU_MEMHOSTALLOC_WRITECOMBINED) ||
        cu->cuMemAlloc(&cu->slabs, (size_t)sz->slab_ring) || cu->cuMemAlloc(&cu->stage, (size_t)sz->stage) ||
        (sz->options && cu->cuMemAlloc(&cu->options, (size_t)sz->options)) || (cu->slabs % DW_ALIGN) ||
        (sz->options && cu->cuMemcpyHtoD(cu->options, st->options, (size_t)sz->options)) ||
        cu->cuStreamCreate(&cu->copy, CU_STREAM_NON_BLOCKING) ||
        cu->cuEventCreate(&cu->input_done, CU_EVENT_DISABLE_TIMING)) return RT_DW_CUDA_ERROR;
    for (DwOutput *o = st->output; o < st->output + RT_DW_SLAB_SLOTS; ++o)
        if (cu->cuEventCreate(&o->ready, CU_EVENT_DISABLE_TIMING) || cu->cuEventCreate(&o->consumed, CU_EVENT_DISABLE_TIMING))
            return RT_DW_CUDA_ERROR;
    return RT_DW_OK;
}

/* On a faulted stream frees nothing unless the copy stream drained, and then
 * keeps the slabs and events of any output its compute stream may still use. */
static void dw_cuda_free(rt_dw_stream_t *st, bool copy_drained) {
    DwCuda *cu = &st->cu;
    const bool faulted = st->cuda_faulted;
    if (!faulted || copy_drained) {
        bool slabs_in_flight = false;
        for (DwOutput *o = st->output; o < st->output + RT_DW_SLAB_SLOTS; ++o) {
            if (faulted && (o->state == OUT_FAULTED || (o->released && o->consumed && cu->cuEventSynchronize(o->consumed)))) {
                slabs_in_flight = true;
                continue;
            }
            if (o->ready) cu->cuEventDestroy(o->ready);
            if (o->consumed) cu->cuEventDestroy(o->consumed);
        }
        if (cu->input_done) cu->cuEventDestroy(cu->input_done);
        if (cu->copy) cu->cuStreamDestroy(cu->copy);
        if (cu->options) cu->cuMemFree(cu->options);
        if (cu->stage) cu->cuMemFree(cu->stage);
        if (cu->slabs && !slabs_in_flight) cu->cuMemFree(cu->slabs);
        if (st->host_ring) cu->cuMemFreeHost(st->host_ring);
        if (cu->module) cu->cuModuleUnload(cu->module);
    }
    dlclose(cu->lib);
}

static int dw_cuda_drain(rt_dw_stream_t *st) {
    DwCuda *cu = &st->cu;
    CUresult rc = cu->cuStreamSynchronize(cu->copy);
    for (DwOutput *o = st->output; o < st->output + RT_DW_SLAB_SLOTS; ++o)
        if (o->released && cu->cuEventSynchronize(o->consumed)) rc = 1;
    return rc ? RT_DW_CUDA_ERROR : RT_DW_OK;
}

static int dw_cuda_submit(rt_dw_stream_t *st, const DwHost *h, DwOutput *o) {
    DwCuda *cu = &st->cu;
    DwCudaSubmitPlan p;
    (void)dw_fs_cuda_submit_plan(&st->plan, &st->cfg, cu->stage, cu->options, h, &o->view, &p);
    CUresult rc = o->released ? cu->cuStreamWaitEvent(cu->copy, o->consumed, 0) : CUDA_SUCCESS;
    for (unsigned i = 0; i < RT_DW_COLUMNS && !rc; ++i)
        if (p.copy[2][i]) rc = cu->cuMemcpyHtoDAsync(p.copy[0][i], (const void *)(uintptr_t)p.copy[1][i], (size_t)p.copy[2][i], cu->copy);
    if (!rc) rc = cu->cuEventRecord(cu->input_done, cu->copy);
    for (unsigned i = 0; i < 3 && !rc; ++i)
        if (p.blk[i]) rc = cu->cuLaunchKernel(cu->fn[i], p.blk[i], 1, 1, 256, 1, 1, 0, cu->copy, p.args[i], NULL);
    return rc || cu->cuEventRecord(o->ready, cu->copy) ? RT_DW_CUDA_ERROR : RT_DW_OK;
}
#endif

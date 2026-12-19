/* AlienVLM Split Allocation-Kind Span Authorization (<= 350 lines). */
#ifndef ALIEN_VLM_SPAN_AUTH_CUH
#define ALIEN_VLM_SPAN_AUTH_CUH

static inline int vlm_spans_overlap(const VlmBufSpan *a, uint64_t a_bytes,
                                    const VlmBufSpan *b, uint64_t b_bytes) {
    if (!a || !b || !a_bytes || !b_bytes) return 0;
    if (a->mem_domain != b->mem_domain) return 0;
    uintptr_t a0 = (uintptr_t)a->ptr, b0 = (uintptr_t)b->ptr;
    uintptr_t a1 = a0 + (uintptr_t)a_bytes, b1 = b0 + (uintptr_t)b_bytes;
    return (a0 < b1) && (b0 < a1);
}

/* Split allocation-kind span validator (Section 6, Draft v16). */
static inline int vlm_validate_span(const VlmEngine *eng, const VlmBufSpan *sp,
                                    uint64_t req_bytes, int writable, VlmError *err) {
    if (!sp || sp->reserved != 0u) {
        vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "invalid VlmBufSpan descriptor");
        return VLM_ERR_INVALID_ARG;
    }
    if (sp->mem_domain != VLM_MEM_HOST && sp->mem_domain != VLM_MEM_DEVICE) {
        vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "unsupported mem_domain %u", sp->mem_domain);
        return VLM_ERR_INVALID_ARG;
    }
    if (req_bytes > (uint64_t)sp->capacity_bytes) {
        vlm_set_err(err, VLM_ERR_BOUNDS, VLM_DMA_DRAINED, "span capacity %zu < required %llu",
                    sp->capacity_bytes, (unsigned long long)req_bytes);
        return VLM_ERR_BOUNDS;
    }
    if (req_bytes == 0ULL) return VLM_OK;
    if (!sp->ptr || (uintptr_t)sp->ptr > UINTPTR_MAX - (uintptr_t)req_bytes) {
        vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "null or wrapping span pointer");
        return VLM_ERR_INVALID_ARG;
    }
    if (sp->mem_domain == VLM_MEM_HOST) {
        cudaPointerAttributes attr;
        cudaError_t ce = cudaPointerGetAttributes(&attr, sp->ptr);
        if (ce == cudaSuccess && (attr.type == cudaMemoryTypeDevice || attr.type == cudaMemoryTypeManaged)) {
            vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "device or managed pointer tagged VLM_MEM_HOST");
            return VLM_ERR_INVALID_ARG;
        }
        (void)cudaGetLastError();
        return VLM_OK;
    }
    if (((uintptr_t)sp->ptr & 15u) != 0u) {
        vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "device span not 16-byte aligned");
        return VLM_ERR_INVALID_ARG;
    }
    cudaPointerAttributes attr;
    if (cudaPointerGetAttributes(&attr, sp->ptr) != cudaSuccess ||
        attr.type != cudaMemoryTypeDevice || attr.device != eng->device_id) {
        (void)cudaGetLastError();
        vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "device span not on engine device");
        return VLM_ERR_INVALID_ARG;
    }
    unsigned int is_managed = 0u;
    CUcontext pctx = nullptr;
    CUmemoryPool pool = nullptr;
    CUdeviceptr dptr = (CUdeviceptr)(uintptr_t)sp->ptr;
    if (cuPointerGetAttribute(&is_managed, CU_POINTER_ATTRIBUTE_IS_MANAGED, dptr) != CUDA_SUCCESS || is_managed) {
        vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "managed or invalid device pointer");
        return VLM_ERR_INVALID_ARG;
    }
    CUresult cr_ctx = cuPointerGetAttribute(&pctx, CU_POINTER_ATTRIBUTE_CONTEXT, dptr);
    if (cr_ctx != CUDA_SUCCESS && cr_ctx != CUDA_ERROR_INVALID_VALUE) {
        ((VlmEngine *)eng)->poisoned = 1u;
        vlm_set_err(err, VLM_ERR_CUDA, VLM_DMA_DRAINED, "cuPointerGetAttribute(CONTEXT) failed");
        return VLM_ERR_CUDA;
    }
    CUresult cr_pool = cuPointerGetAttribute(&pool, CU_POINTER_ATTRIBUTE_MEMPOOL_HANDLE, dptr);
    if (cr_pool != CUDA_SUCCESS && cr_pool != CUDA_ERROR_INVALID_VALUE) {
        ((VlmEngine *)eng)->poisoned = 1u;
        vlm_set_err(err, VLM_ERR_CUDA, VLM_DMA_DRAINED, "cuPointerGetAttribute(MEMPOOL) failed");
        return VLM_ERR_CUDA;
    }
    CUmemLocation loc;
    loc.type = CU_MEM_LOCATION_TYPE_DEVICE;
    loc.id = eng->device_id;
    if (pctx != nullptr && pool == nullptr) {
        if (pctx != eng->cu_ctx) {
            vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "device span owned by foreign context");
            return VLM_ERR_INVALID_ARG;
        }
        CUdeviceptr base = 0; size_t alloc_sz = 0;
        if (cuMemGetAddressRange(&base, &alloc_sz, dptr) != CUDA_SUCCESS ||
            dptr < base || (uint64_t)(dptr - base) + req_bytes > (uint64_t)alloc_sz) {
            vlm_set_err(err, VLM_ERR_BOUNDS, VLM_DMA_DRAINED, "device span exceeds backing allocation");
            return VLM_ERR_BOUNDS;
        }
        return VLM_OK;
    }
    if (pool != nullptr) {
        CUdeviceptr rstart = 0; size_t rsize = 0;
        CUmemAccess_flags flags = CU_MEM_ACCESS_FLAGS_PROT_NONE;
        if (cuPointerGetAttribute(&rstart, CU_POINTER_ATTRIBUTE_RANGE_START_ADDR, dptr) != CUDA_SUCCESS ||
            cuPointerGetAttribute(&rsize, CU_POINTER_ATTRIBUTE_RANGE_SIZE, dptr) != CUDA_SUCCESS ||
            dptr < rstart || (uint64_t)(dptr - rstart) + req_bytes > (uint64_t)rsize) {
            vlm_set_err(err, VLM_ERR_BOUNDS, VLM_DMA_DRAINED, "pool span exceeds UVA range");
            return VLM_ERR_BOUNDS;
        }
        if (cuMemPoolGetAccess(&flags, pool, &loc) != CUDA_SUCCESS ||
            flags != CU_MEM_ACCESS_FLAGS_PROT_READWRITE) {
            vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "pool span lacks READWRITE access");
            return VLM_ERR_INVALID_ARG;
        }
        return VLM_OK;
    }
    /* VMM branch (pctx == nullptr && pool == nullptr): read-only inputs only in v1! */
    if (writable) {
        vlm_set_err(err, VLM_ERR_UNSUPPORTED, VLM_DMA_DRAINED,
                    "writable VMM output spans unsupported in v1; use cudaMalloc, cudaMallocAsync, or VLM_MEM_HOST");
        return VLM_ERR_UNSUPPORTED;
    }
    CUmemAllocationProp prop;
    memset(&prop, 0, sizeof(prop));
    prop.type = CU_MEM_ALLOCATION_TYPE_PINNED;
    prop.location = loc;
    size_t gran = 0;
    if (cuMemGetAllocationGranularity(&gran, &prop, CU_MEM_ALLOC_GRANULARITY_MINIMUM) != CUDA_SUCCESS || gran == 0) {
        vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "failed to query VMM granularity");
        return VLM_ERR_INVALID_ARG;
    }
    CUdeviceptr cur = dptr, end = dptr + (CUdeviceptr)req_bytes;
    while (cur < end) {
        CUdeviceptr sb = 0; size_t ss = 0;
        if (cuPointerGetAttribute(&sb, CU_POINTER_ATTRIBUTE_RANGE_START_ADDR, cur) != CUDA_SUCCESS ||
            cuPointerGetAttribute(&ss, CU_POINTER_ATTRIBUTE_RANGE_SIZE, cur) != CUDA_SUCCESS ||
            ss == 0 || cur < sb || sb + (CUdeviceptr)ss <= cur) {
            vlm_set_err(err, VLM_ERR_BOUNDS, VLM_DMA_DRAINED, "VMM span unmapped or non-progressing");
            return VLM_ERR_BOUNDS;
        }
        CUdeviceptr seg_end = (sb + (CUdeviceptr)ss < end) ? (sb + (CUdeviceptr)ss) : end;
        unsigned long long flags = 0;
        if (cuMemGetAccess(&flags, &loc, cur) != CUDA_SUCCESS ||
            flags != (unsigned long long)CU_MEM_ACCESS_FLAGS_PROT_READWRITE) {
            vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "VMM input span lacks READWRITE at start");
            return VLM_ERR_INVALID_ARG;
        }
        if (cur <= UINT64_MAX - (CUdeviceptr)gran) {
            CUdeviceptr g = ((cur + (CUdeviceptr)gran) / (CUdeviceptr)gran) * (CUdeviceptr)gran;
            while (g < seg_end) {
                flags = 0;
                if (cuMemGetAccess(&flags, &loc, g) != CUDA_SUCCESS ||
                    flags != (unsigned long long)CU_MEM_ACCESS_FLAGS_PROT_READWRITE) {
                    vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "VMM input span lacks READWRITE at granule");
                    return VLM_ERR_INVALID_ARG;
                }
                if (g > UINT64_MAX - (CUdeviceptr)gran) break;
                g += (CUdeviceptr)gran;
            }
        }
        cur = seg_end;
    }
    return VLM_OK;
}

static inline uint8_t *vlm_carve_ptr(uint8_t **cur, uint64_t raw_bytes) {
    uint64_t a = ((raw_bytes + 255ULL) / 256ULL) * 256ULL;
    uint8_t *ret = *cur;
    *cur += a;
    return ret;
}

#endif /* ALIEN_VLM_SPAN_AUTH_CUH */

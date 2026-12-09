#ifndef ALIEN_ML_RT_FFI_QUANT_H
#define ALIEN_ML_RT_FFI_QUANT_H

/* In-process C ABI binding for generic INT8 quantized inference matmul (ext/ml/rt_quant_matmul.h):
 *   - alien_ml_ffi_quant_matmul (W8A16 per-channel weight-only, W8A8 static, W8A8 dynamic per-token)
 *
 * Included by ext/ml/alien_ml_rt_lib.c after ffi_enter/ffi_leave/ffi_fail/ffi_check_poison/
 * ffi_join_async_if_pending/ffi_gpu_code_status.
 */

static bool ffi_quant_slot_valid(const RtSlot *s, const char *name, char *errbuf, size_t errsz) {
    if (!s) {
        snprintf(errbuf, errsz, "QUANT_MATMUL stale %s handle", name);
        return false;
    }
    if (s->is_mmap || s->is_kv_pool || s->is_metal) {
        snprintf(errbuf, errsz, "QUANT_MATMUL %s cannot be mmap, kv_pool, or Metal tensor", name);
        return false;
    }
    return true;
}

RT_FFI_API int32_t alien_ml_ffi_quant_matmul(RtFfiState *handle, uint32_t mode,
                                             uint64_t a_h, uint64_t w_h,
                                             uint64_t w_scale_h, uint64_t a_scale_h,
                                             uint64_t bias_h,
                                             int64_t m, int64_t n, int64_t k,
                                             int32_t out_dtype, uint64_t *out_h) {
    if (out_h == NULL) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL out_h");
    }
    *out_h = 0;
    if (out_dtype < 0 || out_dtype > RT_FFI_U8) {
        return ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE unknown out_dtype %d", (int)out_dtype);
    }
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    if (st->is_cuda && !rt_qm_stream_is_capturing(st) && !ffi_join_async_if_pending(st)) {
        return ffi_leave(ffi_fail(RT_FFI_E_POISONED,
                                  "ERR_SESSION_POISONED async plan join failed before quant_matmul"));
    }

    char errcode[64] = {0}, errbuf[256] = {0};
    RtSlot *sa = rt_lookup_handle(st, a_h);
    RtSlot *sw = rt_lookup_handle(st, w_h);
    RtSlot *sws = rt_lookup_handle(st, w_scale_h);
    RtSlot *sas = (a_scale_h != 0) ? rt_lookup_handle(st, a_scale_h) : NULL;
    RtSlot *sbias = (bias_h != 0) ? rt_lookup_handle(st, bias_h) : NULL;

    if (!sa || !sw || !sws || (a_scale_h != 0 && !sas) || (bias_h != 0 && !sbias)) {
        return ffi_leave(ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE stale tensor handle in quant_matmul"));
    }
    if (!ffi_quant_slot_valid(sa, "A", errbuf, sizeof(errbuf)) ||
        !ffi_quant_slot_valid(sw, "W", errbuf, sizeof(errbuf)) ||
        !ffi_quant_slot_valid(sws, "w_scale", errbuf, sizeof(errbuf)) ||
        (sas && !ffi_quant_slot_valid(sas, "a_scale", errbuf, sizeof(errbuf))) ||
        (sbias && !ffi_quant_slot_valid(sbias, "bias", errbuf, sizeof(errbuf)))) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG %s", errbuf));
    }

    uint64_t res_h = 0;
    if (!rt_op_quant_matmul(st, mode, sa, sw, sws, sas, sbias, m, n, k, (RtDtype)out_dtype,
                            &res_h, errcode, errbuf, sizeof(errbuf))) {
        const char *code = st->poisoned ? "ERR_SESSION_POISONED" : (errcode[0] ? errcode : "ERR_INTERNAL");
        int32_t st_code = RT_FFI_E_RPC;
        if (strcmp(code, "ERR_SESSION_POISONED") == 0) st_code = RT_FFI_E_POISONED;
        else if (strcmp(code, "ERR_STALE_HANDLE") == 0) st_code = RT_FFI_E_STALE;
        else if (strcmp(code, "ERR_DTYPE") == 0 || strcmp(code, "ERR_BAD_DTYPE") == 0) st_code = RT_FFI_E_DTYPE;
        else if (strcmp(code, "ERR_OOM") == 0) st_code = RT_FFI_E_OOM;
        else if (strcmp(code, "ERR_CUDA") == 0) st_code = RT_FFI_E_CUDA;
        else if (strcmp(code, "ERR_CAPTURE") == 0 || strcmp(code, "ERR_UNSUPPORTED") == 0) st_code = RT_FFI_E_UNSUPPORTED;
        else if (strcmp(code, "ERR_INVALID_ARG") == 0 || strcmp(code, "ERR_SHAPE") == 0) st_code = RT_FFI_E_INVAL;
        else st_code = ffi_gpu_code_status(code);
        return ffi_leave(ffi_fail(st_code, "%s %s", code, errbuf));
    }

    *out_h = res_h;
    return ffi_leave(RT_FFI_OK);
}

#endif /* ALIEN_ML_RT_FFI_QUANT_H */

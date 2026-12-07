/* tests/ml/fixtures/m13_bp_bug25_driver.c -- BP-Bug25 in-process runtime probes, built and run by
 * tests/ml/m13_bp_bug25_recsys_test.aln once per compiler and ISA tier.
 *
 *   driver [case ...]      (no case runs all of them)
 *
 * Each case prints "[PASS] <case>", "[SKIP] <case>: ..." or "[FAIL] <case>: ..."; the exit status is 0 iff no
 * case failed, and the last line is M13_BP_BUG25_DRIVER_OK on success.
 *
 *   ffi-write-wpack   alien_ml_ffi_write, alien_ml_ffi_upload_direct and alien_ml_ffi_upload_multi_into rewrote a
 *                     CPU weight in place without retiring its CPU_WPACK snapshot, so the next GEMM silently
 *                     returned products of the old weights (the daemon's in-place bulk uploads and
 *                     SAFETENSORS_LOAD_INTO already retire it).
 *   wpack-scale-aba   a q4_g32 CPU_WPACK bakes its scales in, but lookups matched the scale tensor by host
 *                     pointer only: freeing the scales and uploading new ones into the recycled host block made
 *                     QGEMM reuse the pack with the old scales.
 *   dlpack-align      alien_ml_dlpack_plan_run_ptrs accepted CPU buffers that are not aligned to their element
 *                     size (from_dlpack refuses them) and ran typed kernels through them (UBSan: load of
 *                     misaligned address in EW_UNARY).
 */
#include "alien_ml_rt_lib.c"

#include <stdio.h>

static int bp25_failures;

static void bp25_fail(const char *cs, const char *what) {
    printf("[FAIL] %s: %s (%s)\n", cs, what, alien_ml_ffi_last_error());
    bp25_failures++;
}

/* Sends one V1 command and returns the first integer of an OK payload, or 0 (copying the reply line). */
static uint64_t bp25_rpc(RtFfiState *s, const char *body, char *reply, size_t cap) {
    char cmd[512], out[512];
    uint64_t n = 0;
    snprintf(cmd, sizeof(cmd), "V1 25 %s", body);
    if (alien_ml_ffi_rpc(s, cmd, strlen(cmd), out, sizeof(out), &n) != RT_FFI_OK) n = 0;
    out[n < sizeof(out) ? n : sizeof(out) - 1] = '\0';
    if (reply) snprintf(reply, cap, "%s", out);
    unsigned long long h = 0;
    return sscanf(out, "OK 25 %llu", &h) == 1 ? (uint64_t)h : 0;
}

/* GEMM x[16, 32] (all ones) by w^T and returns y[0] (32 * the uniform weight value), or -1 on failure. */
static float bp25_gemm0(RtFfiState *s, uint64_t hx, uint64_t hw) {
    char body[160];
    snprintf(body, sizeof(body), "GEMM %llu %llu 16 32 32 0 1", (unsigned long long)hx, (unsigned long long)hw);
    uint64_t g = bp25_rpc(s, body, NULL, 0);
    float y[512];
    if (!g || alien_ml_ffi_download_f32(s, g, y, 512, NULL) != RT_FFI_OK) return -1.0f;
    (void)alien_ml_ffi_free(s, g);
    return y[0];
}

/* Fills n floats with v. */
static void bp25_fill(float *p, int n, float v) {
    for (int i = 0; i < n; ++i) p[i] = v;
}

static void case_ffi_write_wpack(void) {
    const char *cs = "ffi-write-wpack";
    RtFfiState *s = alien_ml_ffi_create("cpu", 2);
    if (!s) { bp25_fail(cs, "create"); return; }
    float w[1024], x[512];
    bp25_fill(w, 1024, 1.0f);
    bp25_fill(x, 512, 1.0f);
    uint64_t hw = 0, hx = 0;
    if (alien_ml_ffi_upload_f32(s, w, 1024, &hw) != RT_FFI_OK || alien_ml_ffi_upload_f32(s, x, 512, &hx) != RT_FFI_OK) {
        bp25_fail(cs, "upload");
        (void)alien_ml_ffi_destroy(s);
        return;
    }
    char body[160], reply[512];
    snprintf(body, sizeof(body), "CPU_WPACK f32 %llu 0 32 32", (unsigned long long)hw);
    uint64_t hp = bp25_rpc(s, body, reply, sizeof(reply));
    if (!hp) {
        printf("[SKIP] %s: CPU_WPACK f32 unavailable in this build (%.80s)\n", cs, reply);
        (void)alien_ml_ffi_destroy(s);
        return;
    }
    int bad = 0;
    if (bp25_gemm0(s, hx, hw) != 32.0f) { bp25_fail(cs, "packed GEMM before any write"); bad++; }
    /* 1: alien_ml_ffi_write */
    bp25_fill(w, 1024, 2.0f);
    if (alien_ml_ffi_write(s, hw, w, sizeof(w)) != RT_FFI_OK) { bp25_fail(cs, "write"); bad++; }
    float y = bp25_gemm0(s, hx, hw);
    if (y != 64.0f) { printf("  write: y[0]=%g, expected 64\n", (double)y); bp25_fail(cs, "stale pack after ffi_write"); bad++; }
    /* 2: alien_ml_ffi_upload_direct, after re-packing the new values */
    snprintf(body, sizeof(body), "CPU_WPACK f32 %llu 0 32 32", (unsigned long long)hw);
    uint64_t hp2 = bp25_rpc(s, body, NULL, 0);
    bp25_fill(w, 1024, 3.0f);
    if (alien_ml_ffi_upload_direct(s, hw, w, sizeof(w)) != RT_FFI_OK) { bp25_fail(cs, "upload_direct"); bad++; }
    y = bp25_gemm0(s, hx, hw);
    if (y != 96.0f) { printf("  upload_direct: y[0]=%g, expected 96\n", (double)y); bp25_fail(cs, "stale pack after upload_direct"); bad++; }
    /* 3: alien_ml_ffi_upload_multi_into */
    snprintf(body, sizeof(body), "CPU_WPACK f32 %llu 0 32 32", (unsigned long long)hw);
    uint64_t hp3 = bp25_rpc(s, body, NULL, 0);
    bp25_fill(w, 1024, 4.0f);
    const void *ptrs[1] = { w };
    uint64_t nbytes[1] = { sizeof(w) };
    if (alien_ml_ffi_upload_multi_into(s, 1, &hw, ptrs, nbytes) != RT_FFI_OK) { bp25_fail(cs, "upload_multi_into"); bad++; }
    y = bp25_gemm0(s, hx, hw);
    if (y != 128.0f) { printf("  upload_multi_into: y[0]=%g, expected 128\n", (double)y); bp25_fail(cs, "stale pack after upload_multi_into"); bad++; }
    uint64_t packs[3] = { hp, hp2, hp3 };
    for (int i = 0; i < 3; ++i) if (packs[i]) (void)alien_ml_ffi_free(s, packs[i]);
    (void)alien_ml_ffi_free(s, hw);
    (void)alien_ml_ffi_free(s, hx);
    int64_t live = -1;
    (void)alien_ml_ffi_stats(s, &live, NULL, NULL);
    if (live != 0) { bp25_fail(cs, "leaked handles"); bad++; }
    (void)alien_ml_ffi_destroy(s);
    if (!bad) printf("[PASS] %s\n", cs);
}

/* Runs QGEMM q4_g32 x[4, 64] by (qw, sc) and downloads y[4, 32]; false on failure. */
static bool bp25_qgemm(RtFfiState *s, uint64_t hx, uint64_t qw, uint64_t sc, float *y) {
    char body[200];
    snprintf(body, sizeof(body), "QGEMM q4_g32 %llu %llu %llu 4 32 64", (unsigned long long)hx,
             (unsigned long long)qw, (unsigned long long)sc);
    uint64_t g = bp25_rpc(s, body, NULL, 0);
    bool ok = g && alien_ml_ffi_download_f32(s, g, y, 128, NULL) == RT_FFI_OK;
    if (g) (void)alien_ml_ffi_free(s, g);
    return ok;
}

static void case_wpack_scale_aba(void) {
    const char *cs = "wpack-scale-aba";
    RtFfiState *s = alien_ml_ffi_create("cpu", 2);
    if (!s) { bp25_fail(cs, "create"); return; }
    enum { N = 32, K = 64, M = 4, NS = N * K / 32 };
    float w[N * K], x[M * K], sc[NS], y1[M * N], y2[M * N], yref[M * N];
    for (int i = 0; i < N * K; ++i) w[i] = (float)((i * 37) % 17 - 8) * 0.25f;
    for (int i = 0; i < M * K; ++i) x[i] = (float)((i * 11) % 7 - 3) * 0.5f;
    uint64_t hw = 0, hx = 0;
    (void)alien_ml_ffi_upload_f32(s, w, N * K, &hw);
    (void)alien_ml_ffi_upload_f32(s, x, M * K, &hx);
    char body[200], reply[512];
    snprintf(body, sizeof(body), "QUANT_PACK_W q4_g32 %llu %d %d 32", (unsigned long long)hw, N, K);
    uint64_t qw = bp25_rpc(s, body, NULL, 0);
    snprintf(body, sizeof(body), "QUANT_PACK_S q4_g32 %llu %d %d 32", (unsigned long long)hw, N, K);
    uint64_t s1 = bp25_rpc(s, body, NULL, 0);
    snprintf(body, sizeof(body), "CPU_WPACK q4_g32 %llu %llu %d %d", (unsigned long long)qw, (unsigned long long)s1, N, K);
    uint64_t hp = bp25_rpc(s, body, reply, sizeof(reply));
    if (!qw || !s1 || !hp) {
        if (qw && s1) printf("[SKIP] %s: CPU_WPACK q4_g32 unavailable in this build or CPU (%.80s)\n", cs, reply);
        else bp25_fail(cs, "quantize");
        (void)alien_ml_ffi_destroy(s);
        return;
    }
    int bad = 0;
    if (!bp25_qgemm(s, hx, qw, s1, y1)) { bp25_fail(cs, "packed QGEMM"); bad++; }
    (void)alien_ml_ffi_download_f32(s, s1, sc, NS, NULL);
    const void *p1 = alien_ml_ffi_tensor_ptr(s, s1, NULL, NULL);
    (void)alien_ml_ffi_free(s, s1);
    for (int i = 0; i < NS; ++i) sc[i] *= 2.0f;
    uint64_t s2 = 0, qw2 = 0;
    (void)alien_ml_ffi_upload_f32(s, sc, NS, &s2);
    const void *p2 = alien_ml_ffi_tensor_ptr(s, s2, NULL, NULL);
    printf("  scale host block reused: %s\n", p1 == p2 ? "yes" : "no");
    /* Reference: the same codes in a fresh, unpacked weight tensor with the new scales. */
    uint8_t codes[N * K / 2];
    uint64_t got = 0;
    (void)alien_ml_ffi_download(s, qw, codes, sizeof(codes), &got);
    (void)alien_ml_ffi_upload(s, RT_FFI_U8, codes, (int64_t)sizeof(codes), &qw2);
    if (!bp25_qgemm(s, hx, qw, s2, y2) || !bp25_qgemm(s, hx, qw2, s2, yref)) { bp25_fail(cs, "QGEMM after rescale"); bad++; }
    int diff = 0, same_as_old = 0;
    for (int i = 0; i < M * N; ++i) {
        diff += memcmp(&y2[i], &yref[i], sizeof(float)) != 0;
        same_as_old += memcmp(&y2[i], &y1[i], sizeof(float)) == 0;
    }
    if (diff) {
        printf("  y2[0]=%g reference=%g old=%g (%d/%d outputs equal the old-scale product)\n", (double)y2[0],
               (double)yref[0], (double)y1[0], same_as_old, M * N);
        bp25_fail(cs, "QGEMM reused a pack whose baked-in scales were freed");
        bad++;
    }
    uint64_t hs[5] = { hp, qw, qw2, s2, hw };
    for (int i = 0; i < 5; ++i) (void)alien_ml_ffi_free(s, hs[i]);
    (void)alien_ml_ffi_free(s, hx);
    (void)alien_ml_ffi_destroy(s);
    if (!bad) printf("[PASS] %s\n", cs);
}

static void case_dlpack_align(void) {
    const char *cs = "dlpack-align";
    RtFfiState *s = alien_ml_ffi_create("cpu", 1);
    if (!s) { bp25_fail(cs, "create"); return; }
    uint64_t pid = bp25_rpc(s, "PLAN_CREATE_INLINE INPUTS 1;OUTPUTS 1 0;NOPS 1;EW_UNARY neg p:0", NULL, 0);
    static _Alignas(64) unsigned char in_buf[128], out_buf[128];
    for (int i = 0; i < 16; ++i) {
        float f = (float)(i + 1);
        memcpy(in_buf + 4 * i, &f, 4);
    }
    int bad = 0;
    RtDlPtrArg in_ok = { (uint64_t)(uintptr_t)in_buf, 16, RT_FFI_F32, 0 };
    RtDlPtrArg out_ok = { (uint64_t)(uintptr_t)out_buf, 16, RT_FFI_F32, 0 };
    if (alien_ml_dlpack_plan_run_ptrs(s, (int64_t)pid, 0, 1, &in_ok, 1, &out_ok, 0) != RT_FFI_OK) {
        bp25_fail(cs, "aligned run");
        bad++;
    } else {
        float f = 0.0f;
        memcpy(&f, out_buf + 12, 4);
        if (f != -4.0f) { bp25_fail(cs, "aligned run value"); bad++; }
    }
    RtDlPtrArg in_bad = { (uint64_t)(uintptr_t)(in_buf + 1), 16, RT_FFI_F32, 0 };
    if (alien_ml_dlpack_plan_run_ptrs(s, (int64_t)pid, 0, 1, &in_bad, 1, &out_ok, 0) != RT_FFI_E_INVAL) {
        bp25_fail(cs, "misaligned input was not refused");
        bad++;
    }
    RtDlPtrArg out_bad = { (uint64_t)(uintptr_t)(out_buf + 2), 16, RT_FFI_F32, 0 };
    if (alien_ml_dlpack_plan_run_ptrs(s, (int64_t)pid, 0, 1, &in_ok, 1, &out_bad, 0) != RT_FFI_E_INVAL) {
        bp25_fail(cs, "misaligned output was not refused");
        bad++;
    }
    /* Byte tensors have no alignment requirement, and empty tensors carry no address. */
    uint64_t pid8 = bp25_rpc(s, "PLAN_CREATE_INLINE INPUTS 1;OUTPUTS 1 0;NOPS 1;CAST p:0 f32", NULL, 0);
    RtDlPtrArg in_u8 = { (uint64_t)(uintptr_t)(in_buf + 3), 4, RT_FFI_U8, 0 };
    if (pid8 && alien_ml_dlpack_plan_run_ptrs(s, (int64_t)pid8, 0, 1, &in_u8, 1, &out_ok, 0) == RT_FFI_E_INVAL &&
        strstr(alien_ml_ffi_last_error(), "misaligned")) {
        bp25_fail(cs, "u8 input refused as misaligned");
        bad++;
    }
    RtDLManagedTensor mt;
    memset(&mt, 0, sizeof(mt));
    int64_t shape[1] = { 4 };
    mt.dl_tensor.data = in_buf + 1;
    mt.dl_tensor.device.device_type = RT_FFI_DEVICE_CPU;
    mt.dl_tensor.ndim = 1;
    mt.dl_tensor.dtype = (RtDLDataType){ 2, 32, 1 };
    mt.dl_tensor.shape = shape;
    uint64_t hd = 0;
    if (alien_ml_dlpack_from_dlpack(s, &mt, 0, &hd) != RT_FFI_E_INVAL) { bp25_fail(cs, "misaligned from_dlpack"); bad++; }
    char body[64];
    snprintf(body, sizeof(body), "PLAN_FREE %llu", (unsigned long long)pid);
    (void)bp25_rpc(s, body, NULL, 0);
    snprintf(body, sizeof(body), "PLAN_FREE %llu", (unsigned long long)pid8);
    if (pid8) (void)bp25_rpc(s, body, NULL, 0);
    (void)alien_ml_ffi_destroy(s);
    if (!bad) printf("[PASS] %s\n", cs);
}

int main(int argc, char **argv) {
    static const struct { const char *name; void (*fn)(void); } cases[] = {
        { "ffi-write-wpack", case_ffi_write_wpack },
        { "wpack-scale-aba", case_wpack_scale_aba },
        { "dlpack-align", case_dlpack_align },
    };
    const int ncases = (int)(sizeof(cases) / sizeof(cases[0]));
    for (int i = 0; i < ncases; ++i) {
        bool want = argc <= 1;
        for (int a = 1; a < argc && !want; ++a) want = strcmp(argv[a], cases[i].name) == 0;
        if (want) cases[i].fn();
    }
    if (bp25_failures) {
        printf("M13_BP_BUG25_DRIVER_FAILED %d\n", bp25_failures);
        return 1;
    }
    printf("M13_BP_BUG25_DRIVER_OK\n");
    return 0;
}

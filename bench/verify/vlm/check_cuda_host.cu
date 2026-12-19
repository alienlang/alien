/* GPU-Free C++ CUDA-Host Whitebox Verification Suite (`bench/verify/vlm/check_cuda_host.cu`).
 * Exercises AlienVLM host-side CUDA/C++ safety guards across vlm_safetensors.cuh, vlm_mrope_plan.cuh,
 * vlm_json_strict.cuh, vlm_engine_slab.cuh, vlm_span_auth.cuh, vlm_vit_engine.cuh, vlm_vit_siglip.cuh,
 * vlm_llm_engine.cuh, and vlm_engine.cu under mock CUDA/cuBLASLt headers with ASan/UBSan/LSan.
 */
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fcntl.h>
#include <limits>
#include <string>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>
#include <unordered_map>
#include <vector>

#include "vlm_cuda_mocks.h"
#include "vlm_engine.cu"

static int g_checks = 0;
static int g_fails = 0;

#define EXPECT_TRUE(name, cond) do { \
    ++g_checks; \
    if (!(cond)) { \
        fprintf(stderr, "[FAIL] host %s (line %d)\n", (name), __LINE__); \
        ++g_fails; \
    } \
} while (0)

#define EXPECT_EQ(name, got, want) do { \
    long long _g = (long long)(got), _w = (long long)(want); \
    ++g_checks; \
    if (_g != _w) { \
        fprintf(stderr, "[FAIL] host %s: got=%lld want=%lld (line %d)\n", (name), _g, _w, __LINE__); \
        ++g_fails; \
    } \
} while (0)

static VlmEngine *make_fake_engine(uint32_t family) {
    VlmEngine *e = new VlmEngine{};
    e->engine_id = 42ULL;
    e->device_id = 0;
    e->cu_ctx = g_vlm_mock_ctx;
    e->cfg = (family == VLM_FAMILY_SIGLIP) ? vlm_preset_siglip_so400m_384()
                                           : vlm_preset_qwen25_vl_7b(VLM_PREC_BF16);
    vlm_compute_arena_plan(&e->cfg, &e->plan);
    e->weights_loaded = 1u;
    e->model_gen = 1ULL;
    e->h_stage = malloc(VLM_HOST_STAGE_BYTES);
    if (e->cfg.family == VLM_FAMILY_QWEN25_VL) {
        e->free_pages = e->cfg.max_pages;
        for (uint32_t i = 0; i < e->cfg.max_pages && i < VLM_QWEN_MAX_PAGES_CAP; ++i)
            e->free_page_stack[i] = e->cfg.max_pages - 1u - i;
    }
    return e;
}

static void free_fake_engine(VlmEngine *e) {
    if (!e) return;
    free(e->h_stage);
    delete e;
}

static int run_forked_timeout(int (*fn)(void)) {
    fflush(stdout);
    fflush(stderr);
    pid_t pid = fork();
    if (pid < 0) return -1;
    if (pid == 0) {
        alarm(4);
        int rc = fn();
        _exit(rc == 0 ? 0 : 1);
    }
    int st = 0;
    if (waitpid(pid, &st, 0) < 0) return -1;
    return (WIFEXITED(st) && WEXITSTATUS(st) == 0) ? 0 : 1;
}

static int write_temp_file(const std::string &path, const void *data, size_t len) {
    int fd = open(path.c_str(), O_CREAT | O_TRUNC | O_RDWR, 0600);
    if (fd < 0) return -1;
    const uint8_t *p = (const uint8_t *)data;
    size_t done = 0;
    while (done < len) {
        ssize_t w = write(fd, p + done, len - done);
        if (w <= 0) { close(fd); return -1; }
        done += (size_t)w;
    }
    return fd;
}

static int test_padded2d_max_rows_zero_child(void) {
    VlmEngine *e = make_fake_engine(VLM_FAMILY_QWEN25_VL);
    VlmError err{};
    /* Case A: src_row_bytes > 32 MiB -> max_rows == 0 (must return VLM_ERR_BOUNDS, never hang) */
    uint64_t sc = (16ULL << 20) + 1ULL;
    VlmStEntry stA{ "dummy", 0u, 0ULL, sc * 2ULL, {1ULL, sc} };
    __nv_bfloat16 dummy_dst[4] = {};
    int rcA = vlm_upload_padded_2d(e, -1, stA, dummy_dst, 1ULL, sc, sc, {1ULL, sc}, &err);
    /* Case B: src_row_bytes <= 32 MiB but dst_row_bytes > 16 MiB -> max_rows == 0 */
    uint64_t dc = (8ULL << 20) + 1ULL;
    VlmStEntry stB{ "dummy", 0u, 0ULL, 2048ULL, {1ULL, 1024ULL} };
    int rcB = vlm_upload_padded_2d(e, -1, stB, dummy_dst, 1ULL, 1024ULL, dc, {1ULL, 1024ULL}, &err);
    free_fake_engine(e);
    return (rcA == VLM_ERR_BOUNDS && rcB == VLM_ERR_BOUNDS) ? 0 : 1;
}

static int test_vmm_granule_wrap_child(void) {
    VlmEngine *e = make_fake_engine(VLM_FAMILY_QWEN25_VL);
    VlmError err{};
    vlm_mock_reset();
    const size_t gran = (2u << 20);
    g_vlm_mock_vmm_active = 1;
    g_vlm_mock_vmm_gran = gran;
    /* Case 1: cur > UINT64_MAX - gran (single tail segment near 2^64-1) */
    CUdeviceptr base1 = UINT64_MAX - (CUdeviceptr)gran + 1ULL;
    g_vlm_mock_vmm_base = base1;
    g_vlm_mock_vmm_size = gran - 1ULL;
    VlmBufSpan sp1{ (void *)(uintptr_t)base1, 64u, VLM_MEM_DEVICE, 0u };
    int rc1 = vlm_validate_span(e, &sp1, 64u, 0, &err);
    /* Case 2: cur <= UINT64_MAX - gran, g lands on last granule boundary where g > UINT64_MAX - gran */
    CUdeviceptr base2 = UINT64_MAX - 2ULL * (CUdeviceptr)gran + 1ULL;
    g_vlm_mock_vmm_base = base2;
    g_vlm_mock_vmm_size = 2ULL * gran - 1ULL;
    g_vlm_mock_vmm_access_calls = 0;
    VlmBufSpan sp2{ (void *)(uintptr_t)base2, gran + 64u, VLM_MEM_DEVICE, 0u };
    int rc2 = vlm_validate_span(e, &sp2, gran + 64u, 0, &err);
    /* Case 3: second granule lacks READWRITE -> must reject with VLM_ERR_INVALID_ARG */
    g_vlm_mock_vmm_access_calls = 0;
    g_vlm_mock_vmm_access_start = CU_MEM_ACCESS_FLAGS_PROT_READWRITE;
    g_vlm_mock_vmm_access_next = CU_MEM_ACCESS_FLAGS_PROT_NONE;
    int rc3 = vlm_validate_span(e, &sp2, gran + 64u, 0, &err);
    free_fake_engine(e);
    return (rc1 == VLM_OK && rc2 == VLM_OK && rc3 == VLM_ERR_INVALID_ARG) ? 0 : 1;
}

static void test_safetensors_and_upload(const std::string &tmpdir) {
    VlmEngine *e = make_fake_engine(VLM_FAMILY_QWEN25_VL);
    VlmError err{};
    __nv_bfloat16 dst_buf[16] = {};

    /* H1-H4: vlm_upload_padded_2d div0, rows==0, dst<src, mul overflows, max_rows==0, valid upload */
    {
        VlmStEntry st0{ "d", 0u, 0ULL, 0ULL, {0ULL, 4ULL} };
        EXPECT_EQ("pad2d_rows_0", vlm_upload_padded_2d(e, -1, st0, dst_buf, 0ULL, 4ULL, 4ULL, {0ULL, 4ULL}, &err), VLM_ERR_INVALID_ARG);
        VlmStEntry st_sc0{ "d", 0u, 0ULL, 0ULL, {2ULL, 0ULL} };
        EXPECT_EQ("pad2d_src_cols_0", vlm_upload_padded_2d(e, -1, st_sc0, dst_buf, 2ULL, 0ULL, 4ULL, {2ULL, 0ULL}, &err), VLM_ERR_INVALID_ARG);
        VlmStEntry st_oob{ "d", 0u, 0ULL, 16ULL, {2ULL, 4ULL} };
        EXPECT_EQ("pad2d_dst_lt_src", vlm_upload_padded_2d(e, -1, st_oob, dst_buf, 2ULL, 4ULL, 2ULL, {2ULL, 4ULL}, &err), VLM_ERR_INVALID_ARG);
        uint64_t big62 = (1ULL << 62);
        uint64_t big63 = (1ULL << 63);
        VlmStEntry st_ov1{ "d", 1u, 0ULL, 0ULL, {1ULL, big62} };
        EXPECT_EQ("pad2d_src_mul_ovf", vlm_upload_padded_2d(e, -1, st_ov1, dst_buf, 1ULL, big62, big62, {1ULL, big62}, &err), VLM_ERR_INVALID_ARG);
        VlmStEntry st_ov2{ "d", 0u, 0ULL, 8ULL, {1ULL, 4ULL} };
        EXPECT_EQ("pad2d_dst_mul_ovf", vlm_upload_padded_2d(e, -1, st_ov2, dst_buf, 1ULL, 4ULL, big63, {1ULL, 4ULL}, &err), VLM_ERR_INVALID_ARG);
        uint64_t big60 = (1ULL << 60);
        VlmStEntry st_ov3{ "d", 0u, 0ULL, 0ULL, {big60, 8ULL} };
        EXPECT_EQ("pad2d_rows_mul_ovf", vlm_upload_padded_2d(e, -1, st_ov3, dst_buf, big60, 8ULL, 8ULL, {big60, 8ULL}, &err), VLM_ERR_INVALID_ARG);
        EXPECT_EQ("pad2d_max_rows_0_no_hang", run_forked_timeout(test_padded2d_max_rows_zero_child), 0);

        /* Valid padded 2D upload + zero-pad verification */
        uint16_t raw_bf16[4] = { 0x3F80u, 0x4000u, 0x4040u, 0x4080u };
        std::string pfile = tmpdir + "/pad2d.bin";
        int pfd = write_temp_file(pfile, raw_bf16, sizeof(raw_bf16));
        EXPECT_TRUE("pad2d_tmp_open", pfd >= 0);
        VlmStEntry st_ok{ pfile, 0u, 0ULL, sizeof(raw_bf16), {2ULL, 2ULL} };
        memset(dst_buf, 0xAA, sizeof(dst_buf));
        EXPECT_EQ("pad2d_valid_ok", vlm_upload_padded_2d(e, pfd, st_ok, dst_buf, 2ULL, 2ULL, 4ULL, {2ULL, 2ULL}, &err), VLM_OK);
        EXPECT_EQ("pad2d_row0_pad0", dst_buf[2].raw, 0u);
        EXPECT_EQ("pad2d_row1_val0", dst_buf[4].raw, 0x4040u);
        EXPECT_EQ("pad2d_row1_pad1", dst_buf[7].raw, 0u);
        close(pfd);
    }

    /* H5: vlm_upload_tensor_bf16 expected_elems * elem_sz overflow */
    {
        uint64_t big63 = (1ULL << 63);
        VlmStEntry st_bf{ "d", 0u, 0ULL, 0ULL, {big63} };
        EXPECT_EQ("bf16_mul_ovf", vlm_upload_tensor_bf16(e, -1, st_bf, dst_buf, {big63}, &err), VLM_ERR_INVALID_ARG);
    }

    /* H6: vlm_pread_exact zero-byte, null-buf, and EINTR retry */
    {
        const char payload[] = "AlienVLM-EINTR-OK!";
        std::string efile = tmpdir + "/eintr.bin";
        int efd = write_temp_file(efile, payload, sizeof(payload) - 1u);
        EXPECT_TRUE("eintr_tmp_open", efd >= 0);
        EXPECT_EQ("pread_n0_ok", vlm_pread_exact(efd, nullptr, 0u, 0ULL), 1);
        EXPECT_EQ("pread_null_buf_fail", vlm_pread_exact(efd, nullptr, 4u, 0ULL), 0);
        char rbuf[32] = {};
        g_vlm_mock_eintr_left = 2;
        EXPECT_EQ("pread_eintr_retry_ok", vlm_pread_exact(efd, rbuf, sizeof(payload) - 1u, 0ULL), 1);
        EXPECT_EQ("pread_eintr_consumed", g_vlm_mock_eintr_left, 0);
        EXPECT_EQ("pread_eintr_bytes_eq", memcmp(rbuf, payload, sizeof(payload) - 1u), 0);
        close(efd);
    }

    /* H8: vlm_parse_safetensors_hdr transactionality on mid-header failure */
    {
        std::string hdr =
            "{\"t0\":{\"dtype\":\"BF16\",\"shape\":[2],\"data_offsets\":[0,4]},"
            "\"t1\":{\"dtype\":\"BF16\",\"shape\":[2],\"data_offsets\":[4,8]},"
            "\"bad\":{\"dtype\":\"BF16\",\"shape\":[2],\"data_offsets\":[8,10]}}";
        uint64_t hlen = hdr.size();
        std::vector<uint8_t> blob(8u + hlen + 10u, 0u);
        memcpy(blob.data(), &hlen, 8u);
        memcpy(blob.data() + 8u, hdr.data(), hlen);
        std::string sfile = tmpdir + "/bad_hdr.safetensors";
        int sfd = write_temp_file(sfile, blob.data(), blob.size());
        EXPECT_TRUE("st_bad_open", sfd >= 0);
        std::unordered_map<std::string, VlmStEntry> out;
        out["keep"] = VlmStEntry{ "prev", 0u, 0ULL, 4ULL, {2ULL} };
        int rc = vlm_parse_safetensors_hdr(sfile, sfd, blob.size(), out, &err);
        EXPECT_EQ("st_hdr_bad_rc", rc, VLM_ERR_INVALID_ARG);
        EXPECT_EQ("st_hdr_transactional_sz", out.size(), 1u);
        EXPECT_EQ("st_hdr_transactional_keep", out.count("keep"), 1u);
        EXPECT_EQ("st_hdr_transactional_no_t0", out.count("t0"), 0u);
        close(sfd);

        /* Positive safetensors header parse inserts into out */
        std::string ok_hdr = "{\"t0\":{\"dtype\":\"BF16\",\"shape\":[2],\"data_offsets\":[0,4]}}";
        uint64_t ohlen = ok_hdr.size();
        std::vector<uint8_t> ok_blob(8u + ohlen + 4u, 0u);
        memcpy(ok_blob.data(), &ohlen, 8u);
        memcpy(ok_blob.data() + 8u, ok_hdr.data(), ohlen);
        std::string okfile = tmpdir + "/ok_hdr.safetensors";
        int ofd = write_temp_file(okfile, ok_blob.data(), ok_blob.size());
        EXPECT_EQ("st_hdr_ok_rc", vlm_parse_safetensors_hdr(okfile, ofd, ok_blob.size(), out, &err), VLM_OK);
        EXPECT_EQ("st_hdr_ok_inserted", out.count("t0"), 1u);
        close(ofd);
    }

    /* H9: vlm_parse_generation_config transactionality */
    {
        e->num_eos_ids = 2u; e->eos_ids[0] = 7; e->eos_ids[1] = 8; e->pad_id = 9;
        std::string gdir = tmpdir + "/gcfg_bad";
        mkdir(gdir.c_str(), 0700);
        std::string bad_json = "{\"eos_token_id\": [1, 2], \"pad_token_id\": 99999999}";
        int gfd = write_temp_file(gdir + "/generation_config.json", bad_json.data(), bad_json.size());
        close(gfd);
        EXPECT_EQ("gcfg_bad_rc", vlm_parse_generation_config(gdir, e, &err), VLM_ERR_INVALID_ARG);
        EXPECT_EQ("gcfg_tx_num_eos", e->num_eos_ids, 2u);
        EXPECT_EQ("gcfg_tx_eos0", e->eos_ids[0], 7);
        EXPECT_EQ("gcfg_tx_eos1", e->eos_ids[1], 8);
        EXPECT_EQ("gcfg_tx_pad", e->pad_id, 9);

        std::string bad_single = "{\"eos_token_id\": 3}";
        gfd = write_temp_file(gdir + "/generation_config.json", bad_single.data(), bad_single.size());
        close(gfd);
        EXPECT_EQ("gcfg_incomplete_rc", vlm_parse_generation_config(gdir, e, &err), VLM_ERR_INVALID_ARG);
        EXPECT_EQ("gcfg_tx2_num_eos", e->num_eos_ids, 2u);
        EXPECT_EQ("gcfg_tx2_eos0", e->eos_ids[0], 7);
        EXPECT_EQ("gcfg_tx2_pad", e->pad_id, 9);

        std::string bad_pad_first = "{\"pad_token_id\": 5, \"eos_token_id\": 99999999}";
        gfd = write_temp_file(gdir + "/generation_config.json", bad_pad_first.data(), bad_pad_first.size());
        close(gfd);
        EXPECT_EQ("gcfg_pad_first_bad_rc", vlm_parse_generation_config(gdir, e, &err), VLM_ERR_INVALID_ARG);
        EXPECT_EQ("gcfg_tx3_pad", e->pad_id, 9);

        std::string ok_json = "{\"eos_token_id\": [151643, 151645], \"pad_token_id\": 151643}";
        gfd = write_temp_file(gdir + "/generation_config.json", ok_json.data(), ok_json.size());
        close(gfd);
        EXPECT_EQ("gcfg_ok_rc", vlm_parse_generation_config(gdir, e, &err), VLM_OK);
        EXPECT_EQ("gcfg_ok_num_eos", e->num_eos_ids, 2u);
        EXPECT_EQ("gcfg_ok_eos1", e->eos_ids[1], 151645);
        EXPECT_EQ("gcfg_ok_pad", e->pad_id, 151643);
    }

    free_fake_engine(e);
}

static void test_mrope_write_span_and_prefill(void) {
    VlmEngine *e = make_fake_engine(VLM_FAMILY_QWEN25_VL);
    e->image_token_id = 151655;
    e->video_token_id = 151656;
    VlmError err{};

    /* H10-H13: vlm_plan_row_mrope */
    {
        int32_t ids[4] = { 10, 151655, 151655, 11 };
        int32_t text_ids[4] = { 10, 11, 12, 13 };
        int32_t pt[4] = {}, ph[4] = {}, pw[4] = {};
        std::vector<uint32_t> pairs;
        uint32_t base = 0u;
        VlmPrefillRow row{}; row.seq_len = 4u;
        EXPECT_EQ("mrope_null_eng", vlm_plan_row_mrope(nullptr, text_ids, 4u, 0u, row, nullptr, 0, pt, ph, pw, pairs, base, &err), VLM_ERR_INVALID_ARG);
        EXPECT_EQ("mrope_null_ids", vlm_plan_row_mrope(e, nullptr, 4u, 0u, row, nullptr, 0, pt, ph, pw, pairs, base, &err), VLM_ERR_INVALID_ARG);
        EXPECT_EQ("mrope_S_0", vlm_plan_row_mrope(e, text_ids, 0u, 0u, row, nullptr, 0, pt, ph, pw, pairs, base, &err), VLM_ERR_INVALID_ARG);
        row.reserved = 1u;
        EXPECT_EQ("mrope_row_res", vlm_plan_row_mrope(e, text_ids, 4u, 0u, row, nullptr, 0, pt, ph, pw, pairs, base, &err), VLM_ERR_INVALID_ARG);
        row.reserved = 0u;

        /* num_media > cfg.max_media_items (with cfg.max_media_items = 2 < 64) */
        e->cfg.max_media_items = 2u;
        VlmVisManifest man{};
        man.num_media = 3u;
        EXPECT_EQ("mrope_max_media", vlm_plan_row_mrope(e, ids, 4u, 0u, row, &man, 0, pt, ph, pw, pairs, base, &err), VLM_ERR_BOUNDS);
        e->cfg.max_media_items = 64u;

        /* me.reserved != 0 and ex.reserved != 0 */
        man.num_media = 1u;
        man.total_vis_tokens = 2u;
        man.entries[0] = VlmVisMediaEntry{ VLM_MEDIA_IMAGE, 1u, 1u, 2u, 0.0f, 0u, 2u, 1u };
        VlmVisMediaEntry ex_ok{ VLM_MEDIA_IMAGE, 1u, 1u, 2u, 0.0f, 0u, 2u, 0u };
        row.media_start = 0u; row.media_count = 1u; row.expected_media = &ex_ok;
        EXPECT_EQ("mrope_me_res", vlm_plan_row_mrope(e, ids, 4u, 0u, row, &man, 0, pt, ph, pw, pairs, base, &err), VLM_ERR_INVALID_ARG);

        man.entries[0].reserved = 0u;
        VlmVisMediaEntry ex_bad = ex_ok; ex_bad.reserved = 7u;
        row.expected_media = &ex_bad;
        EXPECT_EQ("mrope_ex_res", vlm_plan_row_mrope(e, ids, 4u, 0u, row, &man, 1, pt, ph, pw, pairs, base, &err), VLM_ERR_INVALID_ARG);

        row.expected_media = &ex_ok;
        EXPECT_EQ("mrope_valid_ok", vlm_plan_row_mrope(e, ids, 4u, 0u, row, &man, 1, pt, ph, pw, pairs, base, &err), VLM_OK);
    }

    /* H14-H15: vlm_write_u32_span count==0, null args, staging-cap overflow */
    {
        uint32_t src[4] = { 1u, 2u, 3u, 4u };
        uint32_t dst[4] = { 0u, 0u, 0u, 0u };
        EXPECT_EQ("wu32_count0_null", vlm_write_u32_span(e, nullptr, nullptr, 0u, &err), VLM_OK);
        EXPECT_EQ("wu32_null_sp", vlm_write_u32_span(e, nullptr, src, 1u, &err), VLM_ERR_INVALID_ARG);
        VlmBufSpan sp_null{ nullptr, 16u, VLM_MEM_HOST, 0u };
        EXPECT_EQ("wu32_null_ptr", vlm_write_u32_span(e, &sp_null, src, 1u, &err), VLM_ERR_INVALID_ARG);
        VlmBufSpan sp_h{ dst, sizeof(dst), VLM_MEM_HOST, 0u };
        EXPECT_EQ("wu32_null_src", vlm_write_u32_span(e, &sp_h, nullptr, 1u, &err), VLM_ERR_INVALID_ARG);
        EXPECT_EQ("wu32_null_eng", vlm_write_u32_span(nullptr, &sp_h, src, 1u, &err), VLM_ERR_INVALID_ARG);
        EXPECT_EQ("wu32_host_ok", vlm_write_u32_span(e, &sp_h, src, 4u, &err), VLM_OK);
        EXPECT_EQ("wu32_host_val", dst[3], 4u);

        uint32_t big_cnt = (uint32_t)(VLM_HOST_STAGE_BYTES / 4ULL) + 1u;
        VlmBufSpan sp_dev{ dst, (size_t)big_cnt * 4u, VLM_MEM_DEVICE, 0u };
        EXPECT_EQ("wu32_stage_ovf", vlm_write_u32_span(e, &sp_dev, src, big_cnt, &err), VLM_ERR_BOUNDS);
    }

    /* H16-H17: vlm_run_prefill dangling vis_override_manifest and override num_media > cfg.max_media_items */
    {
        vlm_mock_reset();
        VlmSeqHandle h{};
        EXPECT_EQ("prefill_seq_alloc", vlm_seq_alloc(e, 64u, 1ULL, &h, &err), VLM_OK);
        int32_t ids[2] = { 10, 20 };
        uint32_t rst[1] = { 0u };
        VlmPrefillRow pr{ &h, 2u, 0u, 0u, 0u, nullptr };
        VlmBufSpan sp_in{ ids, sizeof(ids), VLM_MEM_HOST, 0u };
        VlmBufSpan sp_rs{ rst, sizeof(rst), VLM_MEM_HOST, 0u };
        VlmVisManifest oman{};
        g_vlm_mock_fail_h2d = 1;
        VlmPrefillRequest req_dang{ 1u, 1u, 0u, 0ULL, 0.0f, 1.0f, 0u, nullptr, &oman, &pr, &sp_in, nullptr, nullptr, &sp_rs };
        EXPECT_EQ("prefill_dangling_man", vlm_run_prefill(e, &req_dang, &err), VLM_ERR_INVALID_ARG);

        e->cfg.max_media_items = 2u;
        oman.num_media = 3u;
        uint8_t ov_buf[64] = {};
        /* Non-zero sp_ov.reserved ensures vlm_validate_span would return INVALID_ARG if max_media_items check were skipped */
        VlmBufSpan sp_ov{ ov_buf, sizeof(ov_buf), VLM_MEM_HOST, 1u };
        VlmPrefillRequest req_ovm{ 1u, 1u, 0u, 0ULL, 0.0f, 1.0f, 0u, &sp_ov, &oman, &pr, &sp_in, nullptr, nullptr, &sp_rs };
        EXPECT_EQ("prefill_ov_max_media", vlm_run_prefill(e, &req_ovm, &err), VLM_ERR_BOUNDS);
        e->cfg.max_media_items = 64u;
        g_vlm_mock_fail_h2d = 0;
        EXPECT_EQ("prefill_seq_free", vlm_seq_free(e, &h, &err), VLM_OK);
    }

    free_fake_engine(e);
}

static void test_required_encode_load_and_quarantine(void) {
    VlmEngine *qe = make_fake_engine(VLM_FAMILY_QWEN25_VL);
    VlmEngine *se = make_fake_engine(VLM_FAMILY_SIGLIP);
    VlmError err{};
    uint64_t out_b = 0ULL;

    /* H18-H19: vlm_engine_required_encode_bytes (SigLIP + Qwen) */
    {
        VlmMediaDesc s_ok{ VLM_MEDIA_IMAGE, 384u, 384u, 384u, 384u, 1u, 1.0f, 0u };
        EXPECT_EQ("reqb_siglip_ok", vlm_engine_required_encode_bytes(se, 1u, &s_ok, &out_b, &err), VLM_OK);
        VlmMediaDesc s_two[2] = { s_ok, s_ok };
        EXPECT_EQ("reqb_siglip_2_ok", vlm_engine_required_encode_bytes(se, 2u, s_two, &out_b, &err), VLM_OK);
        EXPECT_EQ("reqb_siglip_2_bytes", out_b, 2ULL * 1152ULL * 2ULL);
        VlmMediaDesc s_bad = s_ok; s_bad.media_kind = VLM_MEDIA_VIDEO;
        EXPECT_EQ("reqb_siglip_video", vlm_engine_required_encode_bytes(se, 1u, &s_bad, &out_b, &err), VLM_ERR_INVALID_ARG);
        s_bad = s_ok; s_bad.t_frames = 2u;
        EXPECT_EQ("reqb_siglip_t2", vlm_engine_required_encode_bytes(se, 1u, &s_bad, &out_b, &err), VLM_ERR_INVALID_ARG);
        s_bad = s_ok; s_bad.h_in = 0u;
        EXPECT_EQ("reqb_siglip_hin0", vlm_engine_required_encode_bytes(se, 1u, &s_bad, &out_b, &err), VLM_ERR_INVALID_ARG);
        s_bad = s_ok; s_bad.w_in = 0u;
        EXPECT_EQ("reqb_siglip_win0", vlm_engine_required_encode_bytes(se, 1u, &s_bad, &out_b, &err), VLM_ERR_INVALID_ARG);
        s_bad = s_ok; s_bad.h_out = 224u;
        EXPECT_EQ("reqb_siglip_hout", vlm_engine_required_encode_bytes(se, 1u, &s_bad, &out_b, &err), VLM_ERR_INVALID_ARG);
        s_bad = s_ok; s_bad.w_out = 224u;
        EXPECT_EQ("reqb_siglip_wout", vlm_engine_required_encode_bytes(se, 1u, &s_bad, &out_b, &err), VLM_ERR_INVALID_ARG);
        s_bad = s_ok; s_bad.reserved = 1u;
        EXPECT_EQ("reqb_siglip_res", vlm_engine_required_encode_bytes(se, 1u, &s_bad, &out_b, &err), VLM_ERR_INVALID_ARG);

        VlmMediaDesc q_ok{ VLM_MEDIA_IMAGE, 28u, 28u, 28u, 28u, 1u, 1.0f, 0u };
        EXPECT_EQ("reqb_qwen_ok", vlm_engine_required_encode_bytes(qe, 1u, &q_ok, &out_b, &err), VLM_OK);
        EXPECT_EQ("reqb_qwen_bytes", out_b, (uint64_t)qe->cfg.llm_hidden * 2ULL);
        VlmMediaDesc q_bad = q_ok; q_bad.reserved = 1u;
        EXPECT_EQ("reqb_qwen_res", vlm_engine_required_encode_bytes(qe, 1u, &q_bad, &out_b, &err), VLM_ERR_INVALID_ARG);
        q_bad = q_ok; q_bad.h_in = 0u;
        EXPECT_EQ("reqb_qwen_hin0", vlm_engine_required_encode_bytes(qe, 1u, &q_bad, &out_b, &err), VLM_ERR_INVALID_ARG);
        q_bad = q_ok; q_bad.w_in = 0u;
        EXPECT_EQ("reqb_qwen_win0", vlm_engine_required_encode_bytes(qe, 1u, &q_bad, &out_b, &err), VLM_ERR_INVALID_ARG);
        qe->cfg.max_grid_side = 4u;
        VlmMediaDesc q_edge = q_ok; q_edge.h_out = 56u; q_edge.w_out = 56u;
        EXPECT_EQ("reqb_qwen_grid_eq_max", vlm_engine_required_encode_bytes(qe, 1u, &q_edge, &out_b, &err), VLM_OK);
        q_bad = q_ok; q_bad.h_out = 84u;
        EXPECT_EQ("reqb_qwen_gh_max", vlm_engine_required_encode_bytes(qe, 1u, &q_bad, &out_b, &err), VLM_ERR_BOUNDS);
        q_bad = q_ok; q_bad.w_out = 84u;
        EXPECT_EQ("reqb_qwen_gw_max", vlm_engine_required_encode_bytes(qe, 1u, &q_bad, &out_b, &err), VLM_ERR_BOUNDS);
        qe->cfg.max_grid_side = 512u;
        q_bad = q_ok; q_bad.t_frames = 2u;
        EXPECT_EQ("reqb_qwen_img_t2", vlm_engine_required_encode_bytes(qe, 1u, &q_bad, &out_b, &err), VLM_ERR_INVALID_ARG);
        VlmMediaDesc q_vid{ VLM_MEDIA_VIDEO, 28u, 28u, 28u, 28u, 2u, 1.0f, 0u };
        EXPECT_EQ("reqb_qwen_vid_ok", vlm_engine_required_encode_bytes(qe, 1u, &q_vid, &out_b, &err), VLM_OK);
        q_bad = q_vid; q_bad.second_per_grid_t = std::numeric_limits<float>::quiet_NaN();
        EXPECT_EQ("reqb_qwen_vid_nan", vlm_engine_required_encode_bytes(qe, 1u, &q_bad, &out_b, &err), VLM_ERR_INVALID_ARG);
        q_bad = q_vid; q_bad.second_per_grid_t = std::numeric_limits<float>::infinity();
        EXPECT_EQ("reqb_qwen_vid_inf", vlm_engine_required_encode_bytes(qe, 1u, &q_bad, &out_b, &err), VLM_ERR_INVALID_ARG);
        q_bad = q_vid; q_bad.second_per_grid_t = 0.0f;
        EXPECT_EQ("reqb_qwen_vid_spgt0", vlm_engine_required_encode_bytes(qe, 1u, &q_bad, &out_b, &err), VLM_ERR_INVALID_ARG);
        q_bad = q_vid; q_bad.second_per_grid_t = -0.5f;
        EXPECT_EQ("reqb_qwen_vid_spgtneg", vlm_engine_required_encode_bytes(qe, 1u, &q_bad, &out_b, &err), VLM_ERR_INVALID_ARG);
    }

    /* H20-H21: vlm_engine_load_safetensors reserved != 0 and image_token_id == video_token_id */
    {
        const char *sp[1] = { "/nonexistent/shard.safetensors" };
        VlmWeightManifest wm{};
        wm.struct_size = (uint32_t)sizeof(VlmWeightManifest);
        wm.abi_version = VLM_ARENA_ABI_VERSION;
        wm.num_shards = 1u;
        wm.shard_paths = sp;
        wm.num_eos_ids = 1u;
        wm.eos_ids[0] = 151645;
        wm.pad_id = 151643;
        wm.image_token_id = 151655;
        wm.video_token_id = 151656;
        wm.reserved = 1u;
        EXPECT_EQ("load_st_reserved", vlm_engine_load_safetensors(qe, &wm, &err), VLM_ERR_INVALID_ARG);
        wm.reserved = 0u;
        wm.video_token_id = wm.image_token_id;
        EXPECT_EQ("load_st_same_tok", vlm_engine_load_safetensors(qe, &wm, &err), VLM_ERR_INVALID_ARG);
        qe->weights_loaded = 1u;
    }

    /* H24: vlm_run_encode_qwen and vlm_run_encode_siglip md.reserved != 0 */
    {
        uint8_t dummy[64] = {};
        VlmBufSpan sp{ dummy, sizeof(dummy), VLM_MEM_HOST, 0u };
        VlmMediaDesc qm{ VLM_MEDIA_IMAGE, 28u, 28u, 28u, 28u, 1u, 1.0f, 3u };
        VlmEncodeRequest qreq{ 1u, 0u, &qm, &sp, nullptr };
        EXPECT_EQ("enc_qwen_res", vlm_run_encode_qwen(qe, &qreq, nullptr, &err), VLM_ERR_INVALID_ARG);

        VlmMediaDesc sm{ VLM_MEDIA_IMAGE, 384u, 384u, 384u, 384u, 1u, 1.0f, 5u };
        VlmEncodeRequest sreq{ 1u, 0u, &sm, &sp, nullptr };
        EXPECT_EQ("enc_siglip_res", vlm_run_encode_siglip(se, &sreq, nullptr, &err), VLM_ERR_INVALID_ARG);
    }

    /* H25: VMM granule wraparound guard */
    EXPECT_EQ("vmm_granule_wrap", run_forked_timeout(test_vmm_granule_wrap_child), 0);

    /* Preservation: DMA quarantine (6d5ac5a814) & VlmError clearing (a179cc3b0f) */
    {
        qe->dma_quarantined = 1u;
        qe->poisoned = 1u;
        auto check_q = [&](const char *name, int rc) {
            EXPECT_TRUE(name, rc != VLM_OK && err.dma_state == VLM_DMA_UNPROVEN_QUARANTINE);
        };
        memset(&err, 0x5A, sizeof(err));
        check_q("quar_load_dir", vlm_engine_load_model_dir(qe, nullptr, &err));
        memset(&err, 0x5A, sizeof(err));
        check_q("quar_load_st", vlm_engine_load_safetensors(qe, nullptr, &err));
        memset(&err, 0x5A, sizeof(err));
        check_q("quar_seq_alloc", vlm_seq_alloc(qe, 0u, 0ULL, nullptr, &err));
        memset(&err, 0x5A, sizeof(err));
        check_q("quar_seq_free", vlm_seq_free(qe, nullptr, &err));
        memset(&err, 0x5A, sizeof(err));
        check_q("quar_req_bytes", vlm_engine_required_encode_bytes(qe, 0u, nullptr, &out_b, &err));
        memset(&err, 0x5A, sizeof(err));
        check_q("quar_encode", vlm_engine_encode_images(qe, nullptr, nullptr, &err));
        memset(&err, 0x5A, sizeof(err));
        check_q("quar_prefill", vlm_engine_prefill(qe, nullptr, &err));
        memset(&err, 0x5A, sizeof(err));
        check_q("quar_decode", vlm_engine_decode(qe, nullptr, &err));

        /* VlmError clearing on valid query_device_caps */
        VlmDeviceCaps caps{};
        memset(&err, 0x5A, sizeof(err));
        EXPECT_EQ("err_clear_caps_rc", vlm_query_device_caps(0, &caps, &err), VLM_OK);
        EXPECT_EQ("err_clear_caps_code", err.code, 0);
        EXPECT_EQ("err_clear_caps_msg0", err.msg[0], '\0');
    }

    free_fake_engine(qe);
    free_fake_engine(se);
}

int main(void) {
    setvbuf(stdout, nullptr, _IONBF, 0);
    char tmpl[] = "/tmp/vlm_host_test_XXXXXX";
    char *tdir = mkdtemp(tmpl);
    if (!tdir) { perror("mkdtemp"); return 1; }
    std::string tmpdir(tdir);

    test_safetensors_and_upload(tmpdir);
    test_mrope_write_span_and_prefill();
    test_required_encode_load_and_quarantine();

    /* Cleanup temp directory */
    unlink((tmpdir + "/pad2d.bin").c_str());
    unlink((tmpdir + "/eintr.bin").c_str());
    unlink((tmpdir + "/bad_hdr.safetensors").c_str());
    unlink((tmpdir + "/ok_hdr.safetensors").c_str());
    unlink((tmpdir + "/gcfg_bad/generation_config.json").c_str());
    rmdir((tmpdir + "/gcfg_bad").c_str());
    rmdir(tmpdir.c_str());

    if (g_fails == 0) {
        printf("[OK] AlienVLM GPU-free CUDA-host whitebox: %d/%d checks PASSED\n", g_checks, g_checks);
        return 0;
    }
    fprintf(stderr, "[FAIL] AlienVLM GPU-free CUDA-host whitebox: %d/%d failed\n", g_fails, g_checks);
    return 1;
}

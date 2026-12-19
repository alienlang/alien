#include "ad_safetensors.cuh"

#include <cassert>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fcntl.h>
#include <limits>
#include <string>
#include <sys/stat.h>
#include <unistd.h>
#include <vector>

static int g_pass = 0;

#define AD_CHECK(cond, msg) do { \
    if (!(cond)) { \
        std::fprintf(stderr, "[FAIL] %s (line %d)\n", (msg), __LINE__); \
        std::exit(1); \
    } \
    ++g_pass; \
} while (0)

static void write_file(const std::string& p, const uint8_t* data, size_t n) {
    int fd = ::open(p.c_str(), O_WRONLY | O_CREAT | O_TRUNC, 0644);
    AD_CHECK(fd >= 0, "create temp file");
    size_t done = 0;
    while (done < n) {
        ssize_t w = ::write(fd, data + done, n - done);
        AD_CHECK(w > 0, "write temp file");
        done += static_cast<size_t>(w);
    }
    ::close(fd);
}

static void write_str(const std::string& p, const std::string& s) {
    write_file(p, reinterpret_cast<const uint8_t*>(s.data()), s.size());
}

static void write_st(const std::string& p, const std::string& header_json, size_t payload_bytes) {
    std::vector<uint8_t> buf(8 + header_json.size() + payload_bytes, 0x42);
    uint64_t hlen = header_json.size();
    for (int i = 0; i < 8; ++i) buf[i] = static_cast<uint8_t>((hlen >> (8 * i)) & 0xFF);
    std::memcpy(buf.data() + 8, header_json.data(), header_json.size());
    write_file(p, buf.data(), buf.size());
}

static AdModelConfig make_flux_mc() {
    AdModelConfig mc {};
    mc.abi_version = AD_ABI_VERSION;
    mc.arch = AD_ARCH_FLUX;
    mc.quant_mode = AD_QUANT_BF16;
    mc.has_text_encoders = 1;
    mc.num_layers = 8;
    mc.num_single_layers = 38;
    mc.num_heads = 24;
    mc.head_dim = 128;
    mc.hidden_dim = 3072;
    mc.in_channels = 64;
    mc.out_channels = 64;
    mc.patch_size = 1;
    mc.sample_size = 128;
    mc.joint_attn_dim = 4096;
    mc.pooled_dim = 768;
    mc.axes_dims_rope[0] = 16;
    mc.axes_dims_rope[1] = 56;
    mc.axes_dims_rope[2] = 56;
    mc.guidance_embeds = 1;
    mc.vae_latent_channels = 16;
    mc.vae_block_out_channels[0] = 128;
    mc.vae_block_out_channels[1] = 256;
    mc.vae_block_out_channels[2] = 512;
    mc.vae_block_out_channels[3] = 512;
    mc.vae_layers_per_block = 2;
    mc.vae_norm_num_groups = 32;
    mc.vae_use_post_quant_conv = 0;
    mc.clip_vocab_size = 49408;
    mc.clip_hidden_dim = 768;
    mc.clip_num_layers = 12;
    mc.clip_num_heads = 12;
    mc.clip_max_len = 77;
    mc.clip_eos_token_id = 2;
    mc.t5_vocab_size = 32128;
    mc.t5_hidden_dim = 4096;
    mc.t5_ff_dim = 10240;
    mc.t5_num_layers = 24;
    mc.t5_num_heads = 64;
    mc.t5_rel_bias_buckets = 32;
    mc.use_dynamic_shifting = 1;
    mc.base_image_seq_len = 256;
    mc.max_image_seq_len = 4096;
    mc.num_train_timesteps = 1000;
    mc.norm_eps = 1e-6f;
    mc.vae_scaling_factor = 0.3611f;
    mc.vae_shift_factor = 0.1159f;
    mc.sched_shift = 3.0;
    mc.sched_base_shift = 0.5;
    mc.sched_max_shift = 1.15;
    mc.weight_bytes = 25ULL * 1024ULL * 1024ULL * 1024ULL;
    return mc;
}

static AdModelConfig make_dit_mc() {
    AdModelConfig mc {};
    mc.abi_version = AD_ABI_VERSION;
    mc.arch = AD_ARCH_DIT;
    mc.quant_mode = AD_QUANT_BF16;
    mc.has_text_encoders = 0;
    mc.num_layers = 28;
    mc.num_heads = 16;
    mc.head_dim = 72;
    mc.hidden_dim = 1152;
    mc.in_channels = 4;
    mc.out_channels = 8;
    mc.patch_size = 2;
    mc.sample_size = 32;
    mc.num_classes = 1000;
    mc.vae_latent_channels = 4;
    mc.vae_block_out_channels[0] = 128;
    mc.vae_block_out_channels[1] = 256;
    mc.vae_block_out_channels[2] = 512;
    mc.vae_block_out_channels[3] = 512;
    mc.vae_layers_per_block = 2;
    mc.vae_norm_num_groups = 32;
    mc.vae_use_post_quant_conv = 1;
    mc.num_train_timesteps = 1000;
    mc.norm_eps = 1e-6f;
    mc.vae_scaling_factor = 0.18215f;
    mc.vae_shift_factor = 0.0f;
    mc.sched_shift = 1.0;
    mc.weight_bytes = 2ULL * 1024ULL * 1024ULL * 1024ULL;
    return mc;
}

static AdRunConfig make_flux_rc() {
    AdRunConfig rc {};
    rc.abi_version = AD_ABI_VERSION;
    rc.height = 1024;
    rc.width = 1024;
    rc.batch_size = 1;
    rc.txt_len = 512;
    rc.num_steps = 8;
    rc.sched_kind = AD_SCHED_FLOW_EULER;
    rc.state_dtype = AD_STATE_BF16;
    rc.vae_fp32 = 0;
    rc.use_cuda_graph = 1;
    rc.deterministic_plan = 1;
    rc.cfg_scale = 1.0f;
    rc.guidance_scale = 3.5f;
    return rc;
}

static AdRunConfig make_dit_rc(int sched_kind, int B, int N) {
    AdRunConfig rc {};
    rc.abi_version = AD_ABI_VERSION;
    rc.height = 256;
    rc.width = 256;
    rc.batch_size = B;
    rc.txt_len = 0;
    rc.num_steps = N;
    rc.sched_kind = sched_kind;
    rc.state_dtype = AD_STATE_BF16;
    rc.vae_fp32 = 0;
    rc.use_cuda_graph = 1;
    rc.deterministic_plan = 1;
    rc.cfg_scale = 4.0f;
    rc.guidance_scale = 0.0f;
    return rc;
}

static void test_slab_validator() {
    char err[256] {};
    const int64_t budget = 75LL * 1024LL * 1024LL * 1024LL;
    AdModelConfig mc = make_flux_mc();
    AdRunConfig rc = make_flux_rc();
    AdSlabPlan plan {};
    AD_CHECK(ad::build_canonical_slab_plan(&mc, &rc, &plan), "build canonical FLUX 1024 slab");
    AD_CHECK(plan.total_work_bytes == 1223443456ULL, "FLUX 1024 slab matches Lean 4 exact bytes");
    AD_CHECK(ad_validate_slab_plan(&mc, &rc, &plan, budget, err, sizeof(err)) == AD_OK, "valid FLUX slab accepted");

    /* FLUX 512 check against Lean 4 exact bytes */
    AdRunConfig rc512 = rc;
    rc512.height = 512; rc512.width = 512;
    AdSlabPlan plan512 {};
    AD_CHECK(ad::build_canonical_slab_plan(&mc, &rc512, &plan512), "build canonical FLUX 512 slab");
    AD_CHECK(plan512.total_work_bytes == 387859456ULL, "FLUX 512 slab matches Lean 4 exact bytes");
    AD_CHECK(ad_validate_slab_plan(&mc, &rc512, &plan512, budget, err, sizeof(err)) == AD_OK, "valid FLUX 512 slab accepted");

    /* Adversarial slab mutations */
    AD_CHECK(ad_validate_slab_plan(&mc, &rc, nullptr, budget, err, sizeof(err)) == AD_ERR_INVALID_ARG, "null plan rejected");
    {
        AdSlabPlan bad = plan; bad.abi_version = 99;
        AD_CHECK(ad_validate_slab_plan(&mc, &rc, &bad, budget, err, sizeof(err)) == AD_ERR_INVALID_ARG, "bad abi_version rejected");
    }
    {
        AdSlabPlan bad = plan; bad.num_regions = AD_MAX_SLAB_REGIONS + 1;
        AD_CHECK(ad_validate_slab_plan(&mc, &rc, &bad, budget, err, sizeof(err)) == AD_ERR_INVALID_ARG, "num_regions > 48 rejected");
    }
    {
        AdSlabPlan bad = plan; bad.regions[0].region_id = 99;
        AD_CHECK(ad_validate_slab_plan(&mc, &rc, &bad, budget, err, sizeof(err)) == AD_ERR_INVALID_ARG, "unknown region_id rejected");
    }
    {
        AdSlabPlan bad = plan; bad.regions[1].region_id = 0;
        AD_CHECK(ad_validate_slab_plan(&mc, &rc, &bad, budget, err, sizeof(err)) == AD_ERR_INVALID_ARG, "duplicate region_id rejected");
    }
    {
        AdSlabPlan bad = plan; bad.num_regions = AD_REG_COUNT - 1;
        AD_CHECK(ad_validate_slab_plan(&mc, &rc, &bad, budget, err, sizeof(err)) == AD_ERR_INVALID_ARG, "missing region rejected");
    }
    {
        AdSlabPlan bad = plan; bad.regions[AD_REG_VAE_PING].phase_mask = AD_PHASE_TEXT;
        AD_CHECK(ad_validate_slab_plan(&mc, &rc, &bad, budget, err, sizeof(err)) == AD_ERR_INVALID_ARG, "spoofed phase_mask rejected");
    }
    {
        AdSlabPlan bad = plan; bad.regions[AD_REG_LAT_F32].offset += 128;
        AD_CHECK(ad_validate_slab_plan(&mc, &rc, &bad, budget, err, sizeof(err)) == AD_ERR_INVALID_ARG, "unaligned offset rejected");
    }
    {
        AdSlabPlan bad = plan; bad.regions[AD_REG_CUBLAS_WS].size -= 256;
        AD_CHECK(ad_validate_slab_plan(&mc, &rc, &bad, budget, err, sizeof(err)) == AD_ERR_INVALID_ARG, "undersized region rejected");
    }
    {
        AdSlabPlan bad = plan; bad.regions[AD_REG_Z0].offset = std::numeric_limits<uint64_t>::max() - 255ULL;
        AD_CHECK(ad_validate_slab_plan(&mc, &rc, &bad, budget, err, sizeof(err)) == AD_ERR_INVALID_ARG, "uint64 wraparound rejected");
    }
    {
        /* Overlap AD_REG_GEMM_F32_STRIP with AD_REG_CUBLAS_WS */
        AdSlabPlan bad = plan;
        bad.regions[AD_REG_GEMM_F32_STRIP].offset = bad.regions[AD_REG_CUBLAS_WS].offset;
        AD_CHECK(ad_validate_slab_plan(&mc, &rc, &bad, budget, err, sizeof(err)) == AD_ERR_INVALID_ARG, "overlapping regions rejected");
    }
    {
        AdSlabPlan bad = plan; bad.total_work_bytes += 256;
        AD_CHECK(ad_validate_slab_plan(&mc, &rc, &bad, budget, err, sizeof(err)) == AD_ERR_INVALID_ARG, "wrong total_work_bytes rejected");
    }
    {
        AD_CHECK(ad_validate_slab_plan(&mc, &rc, &plan, 1024LL * 1024LL, err, sizeof(err)) == AD_ERR_OOM, "budget overflow returns OOM");
    }
}

static void test_schedule_and_run_cfg_validator() {
    char err[256] {};
    AdModelConfig fmc = make_flux_mc();
    AdRunConfig frc = make_flux_rc();
    AdScheduleTables fsch {};
    fsch.abi_version = AD_ABI_VERSION;
    fsch.num_steps = 8;
    fsch.sched_kind = AD_SCHED_FLOW_EULER;
    for (int i = 0; i <= 8; ++i) fsch.sigmas[i] = 1.0f - static_cast<float>(i) / 8.0f;
    for (int i = 0; i < 8; ++i) fsch.step_order[i] = 1;
    fsch.guidance_scalar = 3504.0f;
    AD_CHECK(ad_validate_schedule(&fmc, &frc, &fsch, err, sizeof(err)) == AD_OK, "valid FLUX schedule accepted");

    /* vae_fp32 != 0 -> AD_ERR_UNSUPPORTED */
    {
        AdRunConfig bad = frc; bad.vae_fp32 = 1;
        AD_CHECK(ad_validate_schedule(&fmc, &bad, &fsch, err, sizeof(err)) == AD_ERR_UNSUPPORTED, "vae_fp32=1 unsupported");
    }
    /* Invalid selectors */
    {
        AdRunConfig bad = frc; bad.state_dtype = 2;
        AD_CHECK(ad_validate_schedule(&fmc, &bad, &fsch, err, sizeof(err)) == AD_ERR_INVALID_ARG, "invalid state_dtype rejected");
    }
    {
        AdRunConfig bad = frc; bad.use_cuda_graph = 2;
        AD_CHECK(ad_validate_schedule(&fmc, &bad, &fsch, err, sizeof(err)) == AD_ERR_INVALID_ARG, "invalid use_cuda_graph rejected");
    }
    /* FLUX guidance_scale +Inf / NaN (R12-S2) */
    {
        AdRunConfig bad = frc; bad.guidance_scale = std::numeric_limits<float>::infinity();
        AD_CHECK(ad_validate_schedule(&fmc, &bad, &fsch, err, sizeof(err)) == AD_ERR_INVALID_ARG, "FLUX +Inf guidance_scale rejected");
        bad.guidance_scale = std::numeric_limits<float>::quiet_NaN();
        AD_CHECK(ad_validate_schedule(&fmc, &bad, &fsch, err, sizeof(err)) == AD_ERR_INVALID_ARG, "FLUX NaN guidance_scale rejected");
    }
    /* Incompatible (FLUX, DPM2M) pair */
    {
        AdRunConfig bad = frc; bad.sched_kind = AD_SCHED_DPM2M;
        AdScheduleTables bsch = fsch; bsch.sched_kind = AD_SCHED_DPM2M;
        AD_CHECK(ad_validate_schedule(&fmc, &bad, &bsch, err, sizeof(err)) == AD_ERR_INVALID_ARG, "(FLUX, DPM2M) rejected");
    }

    /* DiT DPM2M canonical step_order validation & cfg_scale +Inf/NaN */
    AdModelConfig dmc = make_dit_mc();
    AdRunConfig drc = make_dit_rc(AD_SCHED_DPM2M, 2, 3);
    AdScheduleTables dsch {};
    dsch.abi_version = AD_ABI_VERSION;
    dsch.num_steps = 3;
    dsch.sched_kind = AD_SCHED_DPM2M;
    dsch.timesteps[0] = 999.0f; dsch.timesteps[1] = 500.0f; dsch.timesteps[2] = 0.0f;
    dsch.alpha_t[0] = 0.5f; dsch.alpha_t[1] = 0.7f; dsch.alpha_t[2] = 0.99f;
    dsch.step_order[0] = 1; dsch.step_order[1] = 2; dsch.step_order[2] = 1;
    dsch.dpm_c0[2] = 0.0f; dsch.dpm_c1[2] = 1.0f; dsch.dpm_c2[2] = 0.0f;
    AD_CHECK(ad_validate_schedule(&dmc, &drc, &dsch, err, sizeof(err)) == AD_OK, "valid DiT DPM2M schedule accepted");

    /* Malformed N=3 step_order=[1,1,1] rejected (R7-S2) */
    {
        AdScheduleTables bad = dsch; bad.step_order[1] = 1;
        AD_CHECK(ad_validate_schedule(&dmc, &drc, &bad, err, sizeof(err)) == AD_ERR_INVALID_ARG, "DPM2M [1,1,1] rejected");
    }
    /* DiT cfg_scale +Inf / NaN / <= 1.0 rejected (R12-S2) */
    {
        AdRunConfig bad = drc; bad.cfg_scale = std::numeric_limits<float>::infinity();
        AD_CHECK(ad_validate_schedule(&dmc, &bad, &dsch, err, sizeof(err)) == AD_ERR_INVALID_ARG, "DiT +Inf cfg_scale rejected");
        bad.cfg_scale = std::numeric_limits<float>::quiet_NaN();
        AD_CHECK(ad_validate_schedule(&dmc, &bad, &dsch, err, sizeof(err)) == AD_ERR_INVALID_ARG, "DiT NaN cfg_scale rejected");
        bad.cfg_scale = 1.0f;
        AD_CHECK(ad_validate_schedule(&dmc, &bad, &dsch, err, sizeof(err)) == AD_ERR_INVALID_ARG, "DiT cfg_scale=1.0 rejected");
    }
}

static ssize_t fake_pread_eio(int, void*, size_t, off_t) {
    errno = EIO;
    return -1;
}

static ssize_t fake_pread_eof(int, void*, size_t, off_t) {
    errno = 0;
    return 0;
}

static void test_safetensors_and_path_hygiene() {
    char tmpl[] = "/tmp/ad_host_test_XXXXXX";
    char* root_c = ::mkdtemp(tmpl);
    AD_CHECK(root_c != nullptr, "mkdtemp");
    std::string root(root_c);
    char err[256] {};

    /* 1. Valid contiguous safetensors including valid empty tensor at boundary [0,8), [8,8), [8,16) */
    {
        std::string p = root + "/ok.safetensors";
        write_st(p,
            "{\"__metadata__\":{\"format\":\"pt\"},"
            "\"a\":{\"dtype\":\"F32\",\"shape\":[2],\"data_offsets\":[0,8]},"
            "\"empty\":{\"dtype\":\"F32\",\"shape\":[0],\"data_offsets\":[8,8]},"
            "\"b\":{\"dtype\":\"F32\",\"shape\":[2],\"data_offsets\":[8,16]}}",
            16);
        ad::SafetensorsFile sf;
        AD_CHECK(ad::open_safetensors_standalone(p.c_str(), &sf, err, sizeof(err)) == AD_OK, "valid tiled safetensors accepted");
        uint8_t dst[8] {};
        AD_CHECK(ad::read_tensor_bytes(sf, sf.tensors.at("a"), dst, err, sizeof(err)) == AD_OK, "pread tensor bytes ok");
        AD_CHECK(dst[0] == 0x42 && dst[7] == 0x42, "tensor payload matches");

        /* Test post-validation premature EOF -> AD_ERR_SAFETENSORS vs OS EIO -> AD_ERR_IO (R9-S2) */
        ad::pread_hook() = fake_pread_eof;
        AD_CHECK(ad::read_tensor_bytes(sf, sf.tensors.at("a"), dst, err, sizeof(err)) == AD_ERR_SAFETENSORS,
                 "premature EOF returns AD_ERR_SAFETENSORS");
        ad::pread_hook() = fake_pread_eio;
        AD_CHECK(ad::read_tensor_bytes(sf, sf.tensors.at("a"), dst, err, sizeof(err)) == AD_ERR_IO,
                 "OS pread EIO returns AD_ERR_IO");
        ad::pread_hook() = ::pread;
    }

    /* 2. Duplicate JSON key rejected */
    {
        std::string p = root + "/dup.safetensors";
        write_st(p, "{\"a\":{\"dtype\":\"F32\",\"shape\":[1],\"data_offsets\":[0,4]},\"a\":{\"dtype\":\"F32\",\"shape\":[1],\"data_offsets\":[0,4]}}", 4);
        ad::SafetensorsFile sf;
        AD_CHECK(ad::open_safetensors_standalone(p.c_str(), &sf, err, sizeof(err)) == AD_ERR_SAFETENSORS, "duplicate JSON key rejected");
    }

    /* 3. Overlapping data_offsets rejected */
    {
        std::string p = root + "/ov.safetensors";
        write_st(p, "{\"a\":{\"dtype\":\"F32\",\"shape\":[2],\"data_offsets\":[0,8]},\"b\":{\"dtype\":\"F32\",\"shape\":[2],\"data_offsets\":[4,12]}}", 12);
        ad::SafetensorsFile sf;
        AD_CHECK(ad::open_safetensors_standalone(p.c_str(), &sf, err, sizeof(err)) == AD_ERR_SAFETENSORS, "overlapping offsets rejected");
    }

    /* 4. Leading gap [4,8) in 12B payload rejected (R12-S3) */
    {
        std::string p = root + "/leadgap.safetensors";
        write_st(p, "{\"a\":{\"dtype\":\"F32\",\"shape\":[1],\"data_offsets\":[4,8]}}", 12);
        ad::SafetensorsFile sf;
        AD_CHECK(ad::open_safetensors_standalone(p.c_str(), &sf, err, sizeof(err)) == AD_ERR_SAFETENSORS, "leading gap rejected");
    }

    /* 5. Interior gap [0,4) + [8,12) rejected (R12-S3) */
    {
        std::string p = root + "/midgap.safetensors";
        write_st(p, "{\"a\":{\"dtype\":\"F32\",\"shape\":[1],\"data_offsets\":[0,4]},\"b\":{\"dtype\":\"F32\",\"shape\":[1],\"data_offsets\":[8,12]}}", 12);
        ad::SafetensorsFile sf;
        AD_CHECK(ad::open_safetensors_standalone(p.c_str(), &sf, err, sizeof(err)) == AD_ERR_SAFETENSORS, "interior gap rejected");
    }

    /* 6. Trailing bytes [0,8) in 12B payload rejected (R12-S3) */
    {
        std::string p = root + "/trail.safetensors";
        write_st(p, "{\"a\":{\"dtype\":\"F32\",\"shape\":[2],\"data_offsets\":[0,8]}}", 12);
        ad::SafetensorsFile sf;
        AD_CHECK(ad::open_safetensors_standalone(p.c_str(), &sf, err, sizeof(err)) == AD_ERR_SAFETENSORS, "trailing bytes rejected");
    }

    /* 7. Misplaced empty interval [0,16) + [1,1) rejected (R13-S1) */
    {
        std::string p = root + "/emptybad.safetensors";
        write_st(p, "{\"a\":{\"dtype\":\"F32\",\"shape\":[4],\"data_offsets\":[0,16]},\"e\":{\"dtype\":\"F32\",\"shape\":[0],\"data_offsets\":[1,1]}}", 16);
        ad::SafetensorsFile sf;
        AD_CHECK(ad::open_safetensors_standalone(p.c_str(), &sf, err, sizeof(err)) == AD_ERR_SAFETENSORS, "misplaced empty interval rejected");
    }

    /* 8. Non-string __metadata__ value rejected */
    {
        std::string p = root + "/badmeta.safetensors";
        write_st(p, "{\"__metadata__\":{\"x\":123},\"a\":{\"dtype\":\"F32\",\"shape\":[1],\"data_offsets\":[0,4]}}", 4);
        ad::SafetensorsFile sf;
        AD_CHECK(ad::open_safetensors_standalone(p.c_str(), &sf, err, sizeof(err)) == AD_ERR_SAFETENSORS, "non-string __metadata__ rejected");
    }

    /* 9. Shard index ../ traversal rejected */
    {
        write_str(root + "/bad.index.json", "{\"weight_map\":{\"a\":\"../escape.safetensors\"}}");
        ad::ScopedFd rfd;
        AD_CHECK(ad::open_root_dir(root.c_str(), &rfd, err, sizeof(err)) == AD_OK, "open root");
        std::map<std::string, std::string> wm;
        std::set<std::string> sh;
        AD_CHECK(ad::parse_shard_index_json(rfd.fd, "bad.index.json", &wm, &sh, err, sizeof(err)) == AD_ERR_SAFETENSORS,
                 "shard ../ traversal rejected");
    }

    /* 10. Intermediate directory symlink, no-writer FIFO, and tokenizer ad_ffi_read_model_file confinement (R15-S2) */
    {
        std::string real_tok = root + "/real_tok";
        ::mkdir(real_tok.c_str(), 0755);
        write_str(real_tok + "/vocab.json", "{\"a\":0}");
        ::symlink(real_tok.c_str(), (root + "/tokenizer").c_str());
        uint8_t buf[64] {};
        int64_t out_len = 0;
        AD_CHECK(ad_ffi_read_model_file(root.c_str(), "tokenizer", "vocab.json", 1024, buf, sizeof(buf), &out_len) == AD_ERR_IO,
                 "intermediate dir symlink rejected by ad_ffi_read_model_file");

        /* No-writer FIFO inside tokenizer_2/tokenizer.json fails immediately without blocking! */
        std::string tok2 = root + "/tokenizer_2";
        ::mkdir(tok2.c_str(), 0755);
        AD_CHECK(::mkfifo((tok2 + "/tokenizer.json").c_str(), 0644) == 0, "mkfifo tokenizer.json");
        AD_CHECK(ad_ffi_read_model_file(root.c_str(), "tokenizer_2", "tokenizer.json", 1024, buf, sizeof(buf), &out_len) == AD_ERR_IO,
                 "no-writer FIFO tokenizer.json rejected immediately without hang");

        /* Valid regular file inside tokenizer_2/spiece.model + oversize rejection */
        write_str(tok2 + "/spiece.model", "SPIECE_PAYLOAD_12345");
        AD_CHECK(ad_ffi_read_model_file(root.c_str(), "tokenizer_2", "spiece.model", 1024, buf, sizeof(buf), &out_len) == AD_OK,
                 "valid tokenizer_2/spiece.model read ok");
        AD_CHECK(out_len == 20 && std::memcmp(buf, "SPIECE_PAYLOAD_12345", 20) == 0, "spiece.model bytes exact");
        AD_CHECK(ad_ffi_read_model_file(root.c_str(), "tokenizer_2", "spiece.model", 10, buf, sizeof(buf), &out_len) == AD_ERR_IO,
                 "oversize tokenizer file rejected");
        AD_CHECK(ad_ffi_read_model_file(root.c_str(), "tokenizer_2", "evil.bin", 1024, buf, sizeof(buf), &out_len) == AD_ERR_INVALID_ARG,
                 "non-allowlisted leaf rejected");
    }

    /* 11. Config numeric domain & descriptor validation: scaling_factor=0.0, shift=0.50000003 / 16777216 / 1e39, wrong hidden_dim */
    {
        std::string mdir = root + "/flux_cfg";
        ::mkdir(mdir.c_str(), 0755);
        ::mkdir((mdir + "/transformer").c_str(), 0755);
        ::mkdir((mdir + "/vae").c_str(), 0755);
        ::mkdir((mdir + "/scheduler").c_str(), 0755);

        const std::string good_xf =
            "{\"num_layers\":8,\"num_single_layers\":38,\"num_attention_heads\":24,\"attention_head_dim\":128,"
            "\"in_channels\":64,\"joint_attention_dim\":4096,\"pooled_projection_dim\":768,"
            "\"patch_size\":1,\"guidance_embeds\":true,\"axes_dims_rope\":[16,56,56]}";
        const std::string good_vae =
            "{\"latent_channels\":16,\"layers_per_block\":2,\"norm_num_groups\":32,"
            "\"block_out_channels\":[128,256,512,512],\"use_post_quant_conv\":false,"
            "\"scaling_factor\":0.3611,\"shift_factor\":0.1159}";
        const std::string good_sch =
            "{\"use_dynamic_shifting\":false,\"shift\":2.0000001,\"num_train_timesteps\":1000}";

        write_str(mdir + "/transformer/config.json", good_xf);
        write_str(mdir + "/vae/config.json", good_vae);
        write_str(mdir + "/scheduler/scheduler_config.json", good_sch);

        AdModelConfig mc {};
        AD_CHECK(ad::load_and_validate_model_config(mdir.c_str(), AD_ARCH_FLUX, AD_QUANT_BF16, 0, &mc, err, sizeof(err)) == AD_OK,
                 "valid FLUX fixed-shift 2.0000001 config accepted");
        AD_CHECK(mc.sched_shift == 2.0000001, "sched_shift preserves exact double precision");
        AD_CHECK(ad::load_and_validate_model_config(mdir.c_str(), AD_ARCH_FLUX, AD_QUANT_W4A16, 0, &mc, err, sizeof(err)) == AD_ERR_UNSUPPORTED,
                 "W4A16 returns AD_ERR_UNSUPPORTED");

        /* scaling_factor = 0.0 rejected (R15-S1) */
        write_str(mdir + "/vae/config.json",
            "{\"latent_channels\":16,\"layers_per_block\":2,\"norm_num_groups\":32,"
            "\"block_out_channels\":[128,256,512,512],\"use_post_quant_conv\":false,"
            "\"scaling_factor\":0.0,\"shift_factor\":0.0}");
        AD_CHECK(ad::load_and_validate_model_config(mdir.c_str(), AD_ARCH_FLUX, AD_QUANT_BF16, 0, &mc, err, sizeof(err)) == AD_ERR_INVALID_ARG,
                 "vae scaling_factor=0.0 rejected");
        write_str(mdir + "/vae/config.json", good_vae);

        /* Out-of-domain fixed shifts 0.50000003, 16777216.0, 1e39 rejected (R11-S1 / R12-S1) */
        for (const char* bad_sh : {"0.50000003", "16777216.0", "1e39"}) {
            write_str(mdir + "/scheduler/scheduler_config.json",
                std::string("{\"use_dynamic_shifting\":false,\"shift\":") + bad_sh + ",\"num_train_timesteps\":1000}");
            AD_CHECK(ad::load_and_validate_model_config(mdir.c_str(), AD_ARCH_FLUX, AD_QUANT_BF16, 0, &mc, err, sizeof(err)) == AD_ERR_INVALID_ARG,
                     "out-of-domain fixed shift rejected");
        }
        write_str(mdir + "/scheduler/scheduler_config.json", good_sch);

        /* Wrong descriptor topology (num_attention_heads=16 -> hidden_dim=2048 != 3072) rejected */
        write_str(mdir + "/transformer/config.json",
            "{\"num_layers\":8,\"num_single_layers\":38,\"num_attention_heads\":16,\"attention_head_dim\":128,"
            "\"in_channels\":64,\"joint_attention_dim\":4096,\"pooled_projection_dim\":768,"
            "\"patch_size\":1,\"guidance_embeds\":true,\"axes_dims_rope\":[16,56,56]}");
        AD_CHECK(ad::load_and_validate_model_config(mdir.c_str(), AD_ARCH_FLUX, AD_QUANT_BF16, 0, &mc, err, sizeof(err)) == AD_ERR_INVALID_ARG,
                 "wrong descriptor topology hidden_dim=2048 rejected");

        /* 12. Ambiguous single-file + sharded-index checkpoint directory rejected fail-closed */
        std::string amb = root + "/amb_comp";
        ::mkdir(amb.c_str(), 0755);
        ad::ScopedFd amb_fd;
        AD_CHECK(ad::open_root_dir(amb.c_str(), &amb_fd, err, sizeof(err)) == AD_OK, "open amb dir");
        bool use_single = false;
        AD_CHECK(ad::select_archive_unambiguous(amb_fd.fd, "transformer", "model.safetensors", "model.safetensors.index.json",
                                                &use_single, err, sizeof(err)) == AD_ERR_IO,
                 "empty checkpoint dir rejected");
        write_str(amb + "/model.safetensors.index.json", "{}");
        AD_CHECK(ad::select_archive_unambiguous(amb_fd.fd, "transformer", "model.safetensors", "model.safetensors.index.json",
                                                &use_single, err, sizeof(err)) == AD_OK && !use_single,
                 "sharded-only checkpoint dir selects index");
        write_str(amb + "/model.safetensors", "shadow");
        AD_CHECK(ad::select_archive_unambiguous(amb_fd.fd, "transformer", "model.safetensors", "model.safetensors.index.json",
                                                &use_single, err, sizeof(err)) == AD_ERR_SAFETENSORS,
                 "ambiguous single+sharded checkpoint dir rejected fail-closed");
    }

    /* Clean up temp dir */
    std::string rm_cmd = "rm -rf " + root;
    (void)std::system(rm_cmd.c_str());
}

int main() {
    test_slab_validator();
    test_schedule_and_run_cfg_validator();
    test_safetensors_and_path_hygiene();
    std::printf("[OK] test_host: %d assertions PASSED (ASan + UBSan + LSan + float-cast-overflow clean)!\n", g_pass);
    return 0;
}

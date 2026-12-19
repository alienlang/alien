#ifndef AD_WEIGHTS_CUH
#define AD_WEIGHTS_CUH

#include "ad_safetensors.cuh"

#include <cstdint>
#include <cstring>
#include <cuda_bf16.h>
#include <cuda_runtime.h>
#include <map>
#include <memory>
#include <string>
#include <vector>

namespace ad {

/* ==========================================================================
 * Weight Pointer Tables (all point inside immutable d_weight_slab)
 * ========================================================================== */

struct LinearW {
    const __nv_bfloat16* w = nullptr;
    const __nv_bfloat16* b = nullptr;
};

struct NormW {
    const __nv_bfloat16* w = nullptr;
    const __nv_bfloat16* b = nullptr;
};

struct FluxDoubleBlockW {
    LinearW norm1_lin, norm1_ctx_lin;     /* [18432, 3072] */
    LinearW qkv_img, qkv_txt;             /* fused [9216, 3072] */
    const __nv_bfloat16* norm_q = nullptr;
    const __nv_bfloat16* norm_k = nullptr;
    const __nv_bfloat16* norm_added_q = nullptr;
    const __nv_bfloat16* norm_added_k = nullptr;
    LinearW to_out, to_add_out;           /* [3072, 3072] */
    LinearW ff0, ff2;                     /* [12288, 3072], [3072, 12288] */
    LinearW ff_ctx0, ff_ctx2;             /* [12288, 3072], [3072, 12288] */
};

struct FluxSingleBlockW {
    LinearW norm_lin;                     /* [9216, 3072] */
    LinearW qkv_mlp;                      /* fused [21504, 3072] */
    const __nv_bfloat16* norm_q = nullptr;
    const __nv_bfloat16* norm_k = nullptr;
    LinearW proj_out_attn;                /* [3072, 3072] + bias[3072] */
    LinearW proj_out_mlp;                 /* [3072, 12288], no bias (accumulated with beta=1) */
};

struct FluxWeights {
    LinearW time_lin1, time_lin2;
    LinearW guid_lin1, guid_lin2;
    LinearW text_lin1, text_lin2;
    LinearW x_emb;                        /* [3072, 64] */
    LinearW ctx_emb;                      /* [3072, 4096] */
    std::vector<FluxDoubleBlockW> dbl;
    std::vector<FluxSingleBlockW> sgl;
    LinearW norm_out_lin;                 /* [6144, 3072] */
    LinearW proj_out;                     /* [64, 3072] */
};

struct DitBlockW {
    LinearW time_lin1, time_lin2;         /* [1152, 256], [1152, 1152] */
    const __nv_bfloat16* class_emb = nullptr; /* [1001, 1152] */
    LinearW norm1_lin;                    /* [6912, 1152] */
    LinearW qkv;                          /* fused [3456, 1152] */
    LinearW to_out;                       /* [1152, 1152] */
    LinearW ff0, ff2;                     /* [4608, 1152], [1152, 4608] */
};

struct DitWeights {
    LinearW pos_emb_proj;                 /* [1152, 16] */
    std::vector<DitBlockW> blocks;
    LinearW proj_out_1;                   /* [2304, 1152] */
    LinearW proj_out_2;                   /* [32, 1152] */
};

struct VaeResnetW {
    NormW norm1, norm2;
    LinearW conv1, conv2;                 /* packed [C_out, 9 * C_in] */
    LinearW shortcut;                     /* [C_out, C_in] if C_in != C_out */
    bool has_shortcut = false;
    int32_t c_in = 0, c_out = 0;
};

struct VaeMidAttnW {
    NormW group_norm;
    LinearW qkv;                          /* fused [1536, 512] */
    LinearW to_out;                       /* [512, 512] */
};

struct VaeUpBlockW {
    VaeResnetW resnets[3];
    LinearW upsample_conv;                /* [C, 9 * C] if has_upsample */
    bool has_upsample = false;
    int32_t out_ch = 0;
};

struct VaeWeights {
    bool use_post_quant_conv = false;
    LinearW post_quant_conv;              /* [C_lat, C_lat] */
    LinearW conv_in;                      /* [512, 9 * C_lat] */
    VaeResnetW mid_res[2];
    VaeMidAttnW mid_attn;
    VaeUpBlockW up_blocks[4];
    NormW conv_norm_out;
    LinearW conv_out;                     /* [3, 9 * 128] */
};

struct ClipLayerW {
    NormW ln1, ln2;
    LinearW qkv;                          /* fused [2304, 768] */
    LinearW out_proj;                     /* [768, 768] */
    LinearW fc1, fc2;                     /* [3072, 768], [768, 3072] */
};

struct ClipWeights {
    const __nv_bfloat16* tok_emb = nullptr; /* [49408, 768] */
    const __nv_bfloat16* pos_emb = nullptr; /* [77, 768] */
    std::vector<ClipLayerW> layers;
    NormW final_ln;
};

struct T5LayerW {
    const __nv_bfloat16* attn_ln = nullptr; /* [4096] */
    LinearW qkv;                            /* fused [12288, 4096], no bias */
    LinearW o_proj;                         /* [4096, 4096], no bias */
    const __nv_bfloat16* ff_ln = nullptr;   /* [4096] */
    LinearW wi_0, wi_1, wo;                 /* [10240, 4096], [10240, 4096], [4096, 10240] */
};

struct T5Weights {
    const __nv_bfloat16* shared = nullptr;  /* [32128, 4096] */
    const __nv_bfloat16* rel_bias = nullptr;/* [32, 64] */
    std::vector<T5LayerW> layers;
    const __nv_bfloat16* final_ln = nullptr;/* [4096] */
};

/* ==========================================================================
 * Multi-Shard Component Reader + Two-Pass Immutable Slab Allocator
 * ========================================================================== */

struct ComponentArchive {
    std::vector<std::unique_ptr<SafetensorsFile>> shards;
    std::map<std::string, std::pair<size_t, const StTensorEntry*>> index;

    int32_t open(int root_fd, const char* subdir, const char* single_leaf, const char* index_leaf, char* err, int64_t cap) {
        ScopedFd comp_fd;
        int32_t rc = open_subdir_nofollow(root_fd, subdir, &comp_fd, err, cap);
        if (rc != AD_OK) return rc;

        /* Fail-closed archive selection: reject ambiguous dirs with both single-file and sharded index */
        bool use_single = false;
        rc = select_archive_unambiguous(comp_fd.fd, subdir, single_leaf, index_leaf, &use_single, err, cap);
        if (rc != AD_OK) return rc;
        if (use_single) {
            auto sf = std::make_unique<SafetensorsFile>();
            rc = open_safetensors_in_dir(comp_fd.fd, single_leaf, sf.get(), err, cap);
            if (rc != AD_OK) return rc;
            for (const auto& kv : sf->tensors) {
                index.emplace(kv.first, std::make_pair(size_t(0), &kv.second));
            }
            shards.push_back(std::move(sf));
            return AD_OK;
        }
        std::map<std::string, std::string> wmap;
        std::set<std::string> shard_names;
        rc = parse_shard_index_json(comp_fd.fd, index_leaf, &wmap, &shard_names, err, cap);
        if (rc != AD_OK) return rc;

        std::map<std::string, size_t> shard_id_map;
        for (const auto& sname : shard_names) {
            auto sf = std::make_unique<SafetensorsFile>();
            rc = open_safetensors_in_dir(comp_fd.fd, sname.c_str(), sf.get(), err, cap);
            if (rc != AD_OK) return rc;
            size_t sid = shards.size();
            shard_id_map.emplace(sname, sid);
            shards.push_back(std::move(sf));
        }
        for (const auto& kv : wmap) {
            size_t sid = shard_id_map.at(kv.second);
            auto it = shards[sid]->tensors.find(kv.first);
            if (it == shards[sid]->tensors.end()) {
                set_err(err, cap, "tensor '%s' listed in index missing from shard '%s'", kv.first.c_str(), kv.second.c_str());
                return AD_ERR_SAFETENSORS;
            }
            index.emplace(kv.first, std::make_pair(sid, &it->second));
        }
        return AD_OK;
    }

    bool has(const std::string& name) const {
        return index.find(name) != index.end();
    }

    int32_t read_bf16(const std::string& name, const std::vector<uint64_t>& expected_shape,
                      std::vector<uint16_t>* out_bf16, char* err, int64_t cap) const {
        auto it = index.find(name);
        if (it == index.end()) {
            set_err(err, cap, "missing required tensor '%s'", name.c_str());
            return AD_ERR_SAFETENSORS;
        }
        const SafetensorsFile& sf = *shards[it->second.first];
        const StTensorEntry& e = *it->second.second;
        if (e.shape != expected_shape) {
            set_err(err, cap, "tensor '%s' shape mismatch", name.c_str());
            return AD_ERR_SAFETENSORS;
        }
        uint64_t nelems = 1;
        for (uint64_t d : expected_shape) nelems *= d;
        out_bf16->resize(static_cast<size_t>(nelems));

        if (e.dtype == StDtype::BF16) {
            return read_tensor_bytes(sf, e, reinterpret_cast<uint8_t*>(out_bf16->data()), err, cap);
        } else if (e.dtype == StDtype::F32) {
            std::vector<float> tmp(static_cast<size_t>(nelems));
            int32_t rc = read_tensor_bytes(sf, e, reinterpret_cast<uint8_t*>(tmp.data()), err, cap);
            if (rc != AD_OK) return rc;
            for (size_t i = 0; i < tmp.size(); ++i) {
                __nv_bfloat16 b = __float2bfloat16_rn(tmp[i]);
                std::memcpy(&(*out_bf16)[i], &b, sizeof(uint16_t));
            }
            return AD_OK;
        }
        set_err(err, cap, "tensor '%s' unsupported weight dtype (expected BF16 or F32)", name.c_str());
        return AD_ERR_SAFETENSORS;
    }
};

/* Bump-allocator staging host-packed BF16 weights before a single H2D into d_weight_slab */
struct WeightSlabBuilder {
    struct CopyOp {
        uint64_t dst_off;
        std::vector<uint16_t> data;
    };
    uint64_t cursor = 0;
    uint8_t* base_dev = nullptr;
    std::vector<CopyOp> ops;

    uint64_t reserve_bytes(uint64_t nbytes) {
        uint64_t off = align_up_256(cursor);
        cursor = off + align_up_256(nbytes);
        return off;
    }

    int32_t add_tensor(const ComponentArchive& ar, const std::string& name,
                       const std::vector<uint64_t>& shape,
                       const __nv_bfloat16** dst_ptr_slot,
                       std::vector<std::pair<const __nv_bfloat16**, uint64_t>>& fixups,
                       char* err, int64_t cap) {
        std::vector<uint16_t> buf;
        int32_t rc = ar.read_bf16(name, shape, &buf, err, cap);
        if (rc != AD_OK) return rc;
        uint64_t off = reserve_bytes(buf.size() * sizeof(uint16_t));
        ops.push_back({off, std::move(buf)});
        fixups.push_back({dst_ptr_slot, off});
        return AD_OK;
    }

    /* Fuse 3 or 4 row-major [N_i, K] weight matrices vertically along N */
    int32_t add_fused_rows(const ComponentArchive& ar,
                           const std::vector<std::string>& names,
                           const std::vector<std::vector<uint64_t>>& shapes,
                           const __nv_bfloat16** dst_ptr_slot,
                           std::vector<std::pair<const __nv_bfloat16**, uint64_t>>& fixups,
                           char* err, int64_t cap) {
        std::vector<uint16_t> cat;
        for (size_t i = 0; i < names.size(); ++i) {
            std::vector<uint16_t> part;
            int32_t rc = ar.read_bf16(names[i], shapes[i], &part, err, cap);
            if (rc != AD_OK) return rc;
            cat.insert(cat.end(), part.begin(), part.end());
        }
        uint64_t off = reserve_bytes(cat.size() * sizeof(uint16_t));
        ops.push_back({off, std::move(cat)});
        fixups.push_back({dst_ptr_slot, off});
        return AD_OK;
    }

    /* Split row-major [rows, cols_a + cols_b] horizontally into two contiguous slabs */
    int32_t add_split_cols(const ComponentArchive& ar, const std::string& name,
                           uint64_t rows, uint64_t cols_a, uint64_t cols_b,
                           const __nv_bfloat16** dst_a, const __nv_bfloat16** dst_b,
                           std::vector<std::pair<const __nv_bfloat16**, uint64_t>>& fixups,
                           char* err, int64_t cap) {
        std::vector<uint16_t> full;
        int32_t rc = ar.read_bf16(name, {rows, cols_a + cols_b}, &full, err, cap);
        if (rc != AD_OK) return rc;
        std::vector<uint16_t> a(static_cast<size_t>(rows * cols_a));
        std::vector<uint16_t> b(static_cast<size_t>(rows * cols_b));
        uint64_t tot = cols_a + cols_b;
        for (uint64_t r = 0; r < rows; ++r) {
            std::memcpy(&a[static_cast<size_t>(r * cols_a)], &full[static_cast<size_t>(r * tot)], static_cast<size_t>(cols_a * 2));
            std::memcpy(&b[static_cast<size_t>(r * cols_b)], &full[static_cast<size_t>(r * tot + cols_a)], static_cast<size_t>(cols_b * 2));
        }
        uint64_t off_a = reserve_bytes(a.size() * sizeof(uint16_t));
        ops.push_back({off_a, std::move(a)});
        fixups.push_back({dst_a, off_a});
        uint64_t off_b = reserve_bytes(b.size() * sizeof(uint16_t));
        ops.push_back({off_b, std::move(b)});
        fixups.push_back({dst_b, off_b});
        return AD_OK;
    }

    /* Transpose Conv2d weight [C_out, C_in, Kh, Kw] -> [C_out, Kh * Kw * C_in]
     * Order along K: ((ky * Kw + kx) * C_in + c_in), matching ad_nhwc_im2col_3x3_strip_kernel! */
    int32_t add_conv2d_nhwc(const ComponentArchive& ar, const std::string& name,
                            uint64_t c_out, uint64_t c_in, uint64_t kh, uint64_t kw,
                            const __nv_bfloat16** dst_ptr_slot,
                            std::vector<std::pair<const __nv_bfloat16**, uint64_t>>& fixups,
                            char* err, int64_t cap) {
        std::vector<uint16_t> raw;
        int32_t rc = ar.read_bf16(name, {c_out, c_in, kh, kw}, &raw, err, cap);
        if (rc != AD_OK) return rc;
        uint64_t k_dim = kh * kw * c_in;
        std::vector<uint16_t> packed(static_cast<size_t>(c_out * k_dim));
        for (uint64_t co = 0; co < c_out; ++co) {
            for (uint64_t ky = 0; ky < kh; ++ky) {
                for (uint64_t kx = 0; kx < kw; ++kx) {
                    for (uint64_t ci = 0; ci < c_in; ++ci) {
                        uint64_t src_i = (((co * c_in + ci) * kh + ky) * kw) + kx;
                        uint64_t dst_i = co * k_dim + ((ky * kw + kx) * c_in + ci);
                        packed[static_cast<size_t>(dst_i)] = raw[static_cast<size_t>(src_i)];
                    }
                }
            }
        }
        uint64_t off = reserve_bytes(packed.size() * sizeof(uint16_t));
        ops.push_back({off, std::move(packed)});
        fixups.push_back({dst_ptr_slot, off});
        return AD_OK;
    }

    int32_t commit_to_gpu(uint8_t** out_dev_slab, int64_t* out_bytes,
                          int64_t vram_budget_bytes,
                          const std::vector<std::pair<const __nv_bfloat16**, uint64_t>>& fixups,
                          char* err, int64_t cap) {
        uint64_t total = align_up_256(cursor);
        if (static_cast<int64_t>(total) > vram_budget_bytes) {
            set_err(err, cap, "weight slab %llu bytes exceeds vram budget %lld",
                    static_cast<unsigned long long>(total), static_cast<long long>(vram_budget_bytes));
            return AD_ERR_OOM;
        }
        uint8_t* dev = nullptr;
        cudaError_t ce = cudaMalloc(&dev, total);
        if (ce != cudaSuccess) {
            set_err(err, cap, "cudaMalloc weight slab (%llu B) failed: %s",
                    static_cast<unsigned long long>(total), cudaGetErrorString(ce));
            return AD_ERR_OOM;
        }
        for (const auto& op : ops) {
            ce = cudaMemcpy(dev + op.dst_off, op.data.data(), op.data.size() * sizeof(uint16_t), cudaMemcpyHostToDevice);
            if (ce != cudaSuccess) {
                cudaFree(dev);
                set_err(err, cap, "cudaMemcpy weight slab failed: %s", cudaGetErrorString(ce));
                return AD_ERR_CUDA;
            }
        }
        for (const auto& fx : fixups) {
            *fx.first = reinterpret_cast<const __nv_bfloat16*>(dev + fx.second);
        }
        *out_dev_slab = dev;
        *out_bytes = static_cast<int64_t>(total);
        return AD_OK;
    }
};

/* Load VAE decoder weights (shared by both 16-ch FLUX and 4-ch DiT SD VAE) */
static inline int32_t load_vae_weights(
    const ComponentArchive& ar,
    const AdModelConfig& mc,
    VaeWeights* vw,
    WeightSlabBuilder& wb,
    std::vector<std::pair<const __nv_bfloat16**, uint64_t>>& fixups,
    char* err, int64_t cap) {
    int32_t rc = AD_OK;
    const uint64_t clat = static_cast<uint64_t>(mc.vae_latent_channels);
    vw->use_post_quant_conv = (mc.vae_use_post_quant_conv != 0);
    if (vw->use_post_quant_conv) {
        rc = wb.add_conv2d_nhwc(ar, "post_quant_conv.weight", clat, clat, 1, 1, &vw->post_quant_conv.w, fixups, err, cap);
        if (rc != AD_OK) return rc;
        rc = wb.add_tensor(ar, "post_quant_conv.bias", {clat}, &vw->post_quant_conv.b, fixups, err, cap);
        if (rc != AD_OK) return rc;
    }
    rc = wb.add_conv2d_nhwc(ar, "decoder.conv_in.weight", 512, clat, 3, 3, &vw->conv_in.w, fixups, err, cap);
    if (rc != AD_OK) return rc;
    rc = wb.add_tensor(ar, "decoder.conv_in.bias", {512}, &vw->conv_in.b, fixups, err, cap);
    if (rc != AD_OK) return rc;

    auto load_resnet = [&](const std::string& pfx, uint64_t cin, uint64_t cout, VaeResnetW* r) -> int32_t {
        r->c_in = static_cast<int32_t>(cin);
        r->c_out = static_cast<int32_t>(cout);
        r->has_shortcut = (cin != cout);
        int32_t s = wb.add_tensor(ar, pfx + ".norm1.weight", {cin}, &r->norm1.w, fixups, err, cap);
        if (s != AD_OK) return s;
        s = wb.add_tensor(ar, pfx + ".norm1.bias", {cin}, &r->norm1.b, fixups, err, cap);
        if (s != AD_OK) return s;
        s = wb.add_conv2d_nhwc(ar, pfx + ".conv1.weight", cout, cin, 3, 3, &r->conv1.w, fixups, err, cap);
        if (s != AD_OK) return s;
        s = wb.add_tensor(ar, pfx + ".conv1.bias", {cout}, &r->conv1.b, fixups, err, cap);
        if (s != AD_OK) return s;
        s = wb.add_tensor(ar, pfx + ".norm2.weight", {cout}, &r->norm2.w, fixups, err, cap);
        if (s != AD_OK) return s;
        s = wb.add_tensor(ar, pfx + ".norm2.bias", {cout}, &r->norm2.b, fixups, err, cap);
        if (s != AD_OK) return s;
        s = wb.add_conv2d_nhwc(ar, pfx + ".conv2.weight", cout, cout, 3, 3, &r->conv2.w, fixups, err, cap);
        if (s != AD_OK) return s;
        s = wb.add_tensor(ar, pfx + ".conv2.bias", {cout}, &r->conv2.b, fixups, err, cap);
        if (s != AD_OK) return s;
        if (r->has_shortcut) {
            s = wb.add_conv2d_nhwc(ar, pfx + ".conv_shortcut.weight", cout, cin, 1, 1, &r->shortcut.w, fixups, err, cap);
            if (s != AD_OK) return s;
            s = wb.add_tensor(ar, pfx + ".conv_shortcut.bias", {cout}, &r->shortcut.b, fixups, err, cap);
            if (s != AD_OK) return s;
        }
        return AD_OK;
    };

    for (int i = 0; i < 2; ++i) {
        rc = load_resnet("decoder.mid_block.resnets." + std::to_string(i), 512, 512, &vw->mid_res[i]);
        if (rc != AD_OK) return rc;
    }

    /* Mid-block attention: accept both modern (to_q/k/v/to_out.0) and legacy (query/key/value/proj_attn) */
    const std::string ap = "decoder.mid_block.attentions.0.";
    rc = wb.add_tensor(ar, ap + "group_norm.weight", {512}, &vw->mid_attn.group_norm.w, fixups, err, cap);
    if (rc != AD_OK) return rc;
    rc = wb.add_tensor(ar, ap + "group_norm.bias", {512}, &vw->mid_attn.group_norm.b, fixups, err, cap);
    if (rc != AD_OK) return rc;
    bool modern = ar.has(ap + "to_q.weight");
    std::string kq = ap + (modern ? "to_q" : "query");
    std::string kk = ap + (modern ? "to_k" : "key");
    std::string kv = ap + (modern ? "to_v" : "value");
    std::string ko = ap + (modern ? "to_out.0" : "proj_attn");
    rc = wb.add_fused_rows(ar, {kq + ".weight", kk + ".weight", kv + ".weight"},
                           {{512, 512}, {512, 512}, {512, 512}}, &vw->mid_attn.qkv.w, fixups, err, cap);
    if (rc != AD_OK) return rc;
    rc = wb.add_fused_rows(ar, {kq + ".bias", kk + ".bias", kv + ".bias"},
                           {{512}, {512}, {512}}, &vw->mid_attn.qkv.b, fixups, err, cap);
    if (rc != AD_OK) return rc;
    rc = wb.add_tensor(ar, ko + ".weight", {512, 512}, &vw->mid_attn.to_out.w, fixups, err, cap);
    if (rc != AD_OK) return rc;
    rc = wb.add_tensor(ar, ko + ".bias", {512}, &vw->mid_attn.to_out.b, fixups, err, cap);
    if (rc != AD_OK) return rc;

    /* Up blocks: reversed block_out_channels = [512, 512, 256, 128] */
    const uint64_t up_ch[4] = {512, 512, 256, 128};
    uint64_t prev_ch = 512;
    for (int u = 0; u < 4; ++u) {
        vw->up_blocks[u].out_ch = static_cast<int32_t>(up_ch[u]);
        for (int r = 0; r < 3; ++r) {
            uint64_t cin = (r == 0) ? prev_ch : up_ch[u];
            rc = load_resnet("decoder.up_blocks." + std::to_string(u) + ".resnets." + std::to_string(r),
                             cin, up_ch[u], &vw->up_blocks[u].resnets[r]);
            if (rc != AD_OK) return rc;
        }
        prev_ch = up_ch[u];
        vw->up_blocks[u].has_upsample = (u < 3);
        if (u < 3) {
            std::string up = "decoder.up_blocks." + std::to_string(u) + ".upsamplers.0.conv";
            rc = wb.add_conv2d_nhwc(ar, up + ".weight", up_ch[u], up_ch[u], 3, 3,
                                    &vw->up_blocks[u].upsample_conv.w, fixups, err, cap);
            if (rc != AD_OK) return rc;
            rc = wb.add_tensor(ar, up + ".bias", {up_ch[u]}, &vw->up_blocks[u].upsample_conv.b, fixups, err, cap);
            if (rc != AD_OK) return rc;
        }
    }

    rc = wb.add_tensor(ar, "decoder.conv_norm_out.weight", {128}, &vw->conv_norm_out.w, fixups, err, cap);
    if (rc != AD_OK) return rc;
    rc = wb.add_tensor(ar, "decoder.conv_norm_out.bias", {128}, &vw->conv_norm_out.b, fixups, err, cap);
    if (rc != AD_OK) return rc;
    rc = wb.add_conv2d_nhwc(ar, "decoder.conv_out.weight", 3, 128, 3, 3, &vw->conv_out.w, fixups, err, cap);
    if (rc != AD_OK) return rc;
    rc = wb.add_tensor(ar, "decoder.conv_out.bias", {3}, &vw->conv_out.b, fixups, err, cap);
    return rc;
}

} /* namespace ad */

#endif /* AD_WEIGHTS_CUH */

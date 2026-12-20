/*
 * ag_safetensors.cuh -- Single-Pass Zero-TOCTOU Streaming Safetensors Loader & Digest Verifier.
 * Reads every byte once into A_host_stage, hashes the exact bytes uploaded to VRAM,
 * and validates exact (ndim, shape) across all 1,259 Whisper-large-v3 tensors in O(1)/tensor.
 */
#ifndef AG_SAFETENSORS_CUH
#define AG_SAFETENSORS_CUH

#include "ag_st_json.cuh"
#include <cerrno>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>

#define AG_ST_TABLE_OFF (16ULL * 1024ULL * 1024ULL)
#define AG_ST_IO_OFF (32ULL * 1024ULL * 1024ULL)
#define AG_ST_IO_CHUNK (32ULL * 1024ULL * 1024ULL)

static inline bool ag_pread_exact(int fd, uint8_t* buf, size_t n, uint64_t off) {
  size_t done = 0;
  while (done < n) {
    off_t po = 0;
    if (!ag_narrow_off_t(off + (uint64_t)done, &po)) return false;
    ssize_t r = pread(fd, buf + done, n - done, po);
    if (r < 0) {
      if (errno == EINTR) continue;
      return false;
    }
    if (r == 0) return false;
    done += (size_t)r;
  }
  return true;
}

static inline bool ag_st_bind_tensor(AgStIndex* idx, const char* name, half* dst_dev,
                                     int ndim, uint64_t d0, uint64_t d1, uint64_t d2,
                                     uint32_t* bound_cnt) {
  int32_t ei = ag_st_hash_find(idx, name);
  if (ei < 0) return false;
  AgStEntry& e = idx->tbl[ei];
  if (e.dst_dev != nullptr || e.ndim != ndim) return false;
  if (ndim >= 1 && e.shape[0] != d0) return false;
  if (ndim >= 2 && e.shape[1] != d1) return false;
  if (ndim >= 3 && e.shape[2] != d2) return false;
  uint64_t elems = (ndim >= 1 ? d0 : 1ULL) * (ndim >= 2 ? d1 : 1ULL) * (ndim >= 3 ? d2 : 1ULL);
  if (e.off1 - e.off0 != elems * 2ULL) return false;
  e.dst_dev = dst_dev;
  *bound_cnt += 1u;
  return true;
}

static inline int32_t ag_load_safetensors_streaming(
    AgEngine* eng, const AgModelLoadReq* req, bool* out_c_verified, cudaError_t* out_ce) {
  *out_c_verified = false;
  if (out_ce) *out_ce = cudaSuccess;
  const char* pbytes = reinterpret_cast<const char*>(req->safetensors_path_utf8.ptr);
  size_t plen = (size_t)req->safetensors_path_utf8.bytes;
  if (plen == 0 || plen >= 4096) return AG_ERR_INVALID_ARG;
  for (size_t i = 0; i < plen; ++i) {
    if (pbytes[i] == '\0') return AG_ERR_INVALID_ARG;
  }
  char path_cstr[4096];
  std::memcpy(path_cstr, pbytes, plen);
  path_cstr[plen] = '\0';

  const bool req_ver = (req->load_flags & AG_LOAD_REQUIRE_VERIFIED_MANIFEST) != 0u;
  const bool req_cus = (req->load_flags & AG_LOAD_CUSTOM_PINNED) != 0u;
  if (req_ver) {
    if (req->suppress_token_ids_i32.bytes != AG_WHISPER_NUM_SUPPRESS_TOKENS * 4ULL) {
      return AG_ERR_DIGEST_MISMATCH;
    }
    int32_t tmp_sup[AG_WHISPER_NUM_SUPPRESS_TOKENS];
    std::memcpy(tmp_sup, req->suppress_token_ids_i32.ptr, sizeof(tmp_sup));
    if (std::memcmp(tmp_sup, AG_PINNED_SUPPRESS_TOKENS, sizeof(tmp_sup)) != 0) {
      return AG_ERR_DIGEST_MISMATCH;
    }
  }

  int fd = open(path_cstr, O_RDONLY | O_CLOEXEC | O_NONBLOCK | O_NOFOLLOW);
  if (fd < 0) return AG_ERR_IO;
  struct stat st;
  if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < 16) {
    close(fd); return AG_ERR_IO;
  }
  const uint64_t fsize = (uint64_t)st.st_size;

  /* Single-pass SHA-256 over the exact bytes read for header + tensor payloads */
  AgSha256Ctx sha;
  ag_sha256_init(&sha);

  uint8_t hdr_le[8];
  if (!ag_pread_exact(fd, hdr_le, 8, 0)) { close(fd); return AG_ERR_IO; }
  ag_sha256_update(&sha, hdr_le, 8);
  uint64_t hdr_len = 0ULL;
  for (int i = 0; i < 8; ++i) hdr_len |= ((uint64_t)hdr_le[i]) << (8 * i);
  if (hdr_len == 0 || hdr_len > AG_ST_TABLE_OFF || 8ULL + hdr_len > fsize) {
    close(fd); return AG_ERR_SAFETENSORS;
  }
  if (!ag_pread_exact(fd, eng->host_stage, (size_t)hdr_len, 8ULL)) { close(fd); return AG_ERR_IO; }
  ag_sha256_update(&sha, eng->host_stage, (size_t)hdr_len);

  const uint64_t data_base = 8ULL + hdr_len;
  const uint64_t data_bytes = fsize - data_base;
  AgStIndex* idx = reinterpret_cast<AgStIndex*>(eng->host_stage + AG_ST_TABLE_OFF);
  uint32_t cnt = 0;
  if (!ag_st_parse_zero_alloc(reinterpret_cast<const char*>(eng->host_stage),
                              (size_t)hdr_len, data_bytes, idx, &cnt)) {
    close(fd); return AG_ERR_SAFETENSORS;
  }

  /* Bind all 1,259 tensors with exact (ndim, shape) validation before touching VRAM */
  uint32_t bound = 0u;
  auto& w = eng->w;
  auto b1 = [&](const char* nm, half* d, uint64_t s0) {
    return ag_st_bind_tensor(idx, nm, d, 1, s0, 0, 0, &bound);
  };
  auto b2 = [&](const char* nm, half* d, uint64_t s0, uint64_t s1) {
    return ag_st_bind_tensor(idx, nm, d, 2, s0, s1, 0, &bound);
  };
  auto b3 = [&](const char* nm, half* d, uint64_t s0, uint64_t s1, uint64_t s2) {
    return ag_st_bind_tensor(idx, nm, d, 3, s0, s1, s2, &bound);
  };
  bool ok =
      b3("model.encoder.conv1.weight", w.conv1_w, 1280, 128, 3) &&
      b1("model.encoder.conv1.bias", w.conv1_b, 1280) &&
      b3("model.encoder.conv2.weight", w.conv2_w, 1280, 1280, 3) &&
      b1("model.encoder.conv2.bias", w.conv2_b, 1280) &&
      b2("model.encoder.embed_positions.weight", w.enc_pos_emb, 1500, 1280) &&
      b1("model.encoder.layer_norm.weight", w.enc_ln_w, 1280) &&
      b1("model.encoder.layer_norm.bias", w.enc_ln_b, 1280) &&
      b2("model.decoder.embed_tokens.weight", w.dec_tok_emb, 51866, 1280) &&
      b2("model.decoder.embed_positions.weight", w.dec_pos_emb, 448, 1280) &&
      b1("model.decoder.layer_norm.weight", w.dec_ln_w, 1280) &&
      b1("model.decoder.layer_norm.bias", w.dec_ln_b, 1280);
  char nm[AG_ST_MAX_NAME];
  for (int l = 0; ok && l < 32; ++l) {
    auto& e = w.enc[l];
    auto e1 = [&](const char* s, half* d, uint64_t n) {
      std::snprintf(nm, sizeof(nm), "model.encoder.layers.%d.%s", l, s);
      return b1(nm, d, n);
    };
    auto e2 = [&](const char* s, half* d, uint64_t r, uint64_t c) {
      std::snprintf(nm, sizeof(nm), "model.encoder.layers.%d.%s", l, s);
      return b2(nm, d, r, c);
    };
    ok = e1("self_attn_layer_norm.weight", e.ln1_w, 1280) &&
         e1("self_attn_layer_norm.bias", e.ln1_b, 1280) &&
         e2("self_attn.q_proj.weight", e.qkv_w, 1280, 1280) &&
         e2("self_attn.k_proj.weight", e.qkv_w + 1280ULL * 1280ULL, 1280, 1280) &&
         e2("self_attn.v_proj.weight", e.qkv_w + 2ULL * 1280ULL * 1280ULL, 1280, 1280) &&
         e1("self_attn.q_proj.bias", e.qkv_b, 1280) &&
         e1("self_attn.v_proj.bias", e.qkv_b + 2560, 1280) &&
         e2("self_attn.out_proj.weight", e.out_w, 1280, 1280) &&
         e1("self_attn.out_proj.bias", e.out_b, 1280) &&
         e1("final_layer_norm.weight", e.ln2_w, 1280) &&
         e1("final_layer_norm.bias", e.ln2_b, 1280) &&
         e2("fc1.weight", e.fc1_w, 5120, 1280) &&
         e1("fc1.bias", e.fc1_b, 5120) &&
         e2("fc2.weight", e.fc2_w, 1280, 5120) &&
         e1("fc2.bias", e.fc2_b, 1280);
  }
  for (int l = 0; ok && l < 32; ++l) {
    auto& d = w.dec[l];
    auto d1 = [&](const char* s, half* dst, uint64_t n) {
      std::snprintf(nm, sizeof(nm), "model.decoder.layers.%d.%s", l, s);
      return b1(nm, dst, n);
    };
    auto d2 = [&](const char* s, half* dst, uint64_t r, uint64_t c) {
      std::snprintf(nm, sizeof(nm), "model.decoder.layers.%d.%s", l, s);
      return b2(nm, dst, r, c);
    };
    ok = d1("self_attn_layer_norm.weight", d.ln1_w, 1280) &&
         d1("self_attn_layer_norm.bias", d.ln1_b, 1280) &&
         d2("self_attn.q_proj.weight", d.sa_qkv_w, 1280, 1280) &&
         d2("self_attn.k_proj.weight", d.sa_qkv_w + 1280ULL * 1280ULL, 1280, 1280) &&
         d2("self_attn.v_proj.weight", d.sa_qkv_w + 2ULL * 1280ULL * 1280ULL, 1280, 1280) &&
         d1("self_attn.q_proj.bias", d.sa_qkv_b, 1280) &&
         d1("self_attn.v_proj.bias", d.sa_qkv_b + 2560, 1280) &&
         d2("self_attn.out_proj.weight", d.sa_out_w, 1280, 1280) &&
         d1("self_attn.out_proj.bias", d.sa_out_b, 1280) &&
         d1("encoder_attn_layer_norm.weight", d.ln2_w, 1280) &&
         d1("encoder_attn_layer_norm.bias", d.ln2_b, 1280) &&
         d2("encoder_attn.q_proj.weight", d.xa_q_w, 1280, 1280) &&
         d1("encoder_attn.q_proj.bias", d.xa_q_b, 1280) &&
         d2("encoder_attn.k_proj.weight", d.xa_kv_w, 1280, 1280) &&
         d2("encoder_attn.v_proj.weight", d.xa_kv_w + 1280ULL * 1280ULL, 1280, 1280) &&
         d1("encoder_attn.v_proj.bias", d.xa_kv_b + 1280, 1280) &&
         d2("encoder_attn.out_proj.weight", d.xa_out_w, 1280, 1280) &&
         d1("encoder_attn.out_proj.bias", d.xa_out_b, 1280) &&
         d1("final_layer_norm.weight", d.ln3_w, 1280) &&
         d1("final_layer_norm.bias", d.ln3_b, 1280) &&
         d2("fc1.weight", d.fc1_w, 5120, 1280) &&
         d1("fc1.bias", d.fc1_b, 5120) &&
         d2("fc2.weight", d.fc2_w, 1280, 5120) &&
         d1("fc2.bias", d.fc2_b, 1280);
  }
  if (!ok || bound != cnt) { close(fd); return AG_ERR_SAFETENSORS; }

  /* Clear weights slab (caller already cleared eng->loaded & c_weights_verified) */
  eng->dma_state = AG_DMA_IN_FLIGHT;
  cudaError_t ce = cudaMemsetAsync(eng->slab + eng->plan.weights_off, 0,
                                   (size_t)eng->plan.weights_bytes, eng->stream);
  if (ce == cudaSuccess) ce = cudaStreamSynchronize(eng->stream);
  if (ce != cudaSuccess) {
    if (out_ce) *out_ce = ce;
    close(fd); return AG_ERR_CUDA;
  }
  eng->dma_state = AG_DMA_DRAINED;

  /* Stream payload ONCE in ascending file-offset order: hash == exact uploaded bytes */
  uint8_t* io_buf = eng->host_stage + AG_ST_IO_OFF;
  for (uint32_t i = 0; i < cnt; ++i) {
    const AgStEntry& e = idx->tbl[i];
    uint64_t remain = e.off1 - e.off0;
    uint64_t src_off = data_base + e.off0;
    uint8_t* dst = reinterpret_cast<uint8_t*>(e.dst_dev);
    while (remain > 0ULL) {
      uint64_t chunk = ag_min_u64(remain, AG_ST_IO_CHUNK);
      if (!ag_pread_exact(fd, io_buf, (size_t)chunk, src_off)) { close(fd); return AG_ERR_IO; }
      ag_sha256_update(&sha, io_buf, (size_t)chunk);
      eng->dma_state = AG_DMA_IN_FLIGHT;
      ce = cudaMemcpyAsync(dst, io_buf, (size_t)chunk,
                           cudaMemcpyHostToDevice, eng->stream);
      if (ce == cudaSuccess) ce = cudaStreamSynchronize(eng->stream);
      if (ce != cudaSuccess) {
        if (out_ce) *out_ce = ce;
        close(fd); return AG_ERR_CUDA;
      }
      eng->dma_state = AG_DMA_DRAINED;
      src_off += chunk;
      dst += chunk;
      remain -= chunk;
    }
  }
  close(fd);

  if (req_ver || req_cus) {
    uint8_t digest[32];
    ag_sha256_final(&sha, digest);
    const uint8_t* want = req_ver ? AG_PINNED_MODEL_SHA256 : req->expected_model_sha256;
    if (std::memcmp(digest, want, 32) != 0) return AG_ERR_DIGEST_MISMATCH;
    if (req_ver) *out_c_verified = true;
  }
  return AG_OK;
}

#endif /* AG_SAFETENSORS_CUH */

/*
 * ag_sparse_ckpt_helper.h -- Creates a valid 1,259-tensor sparse Whisper-large-v3
 * FP16 .safetensors file via ftruncate (0 disk blocks, < 2 ms) for live Gate S
 * (compute-sanitizer) and Gate Z (zero-alloc post-READY) production load/reload/
 * transcribe testing.
 */
#ifndef AG_SPARSE_CKPT_HELPER_H
#define AG_SPARSE_CKPT_HELPER_H

#include <cstdint>
#include <cstdio>
#include <cstring>
#include <fcntl.h>
#include <string>
#include <unistd.h>

static inline bool ag_write_sparse_whisper_v3_safetensors(const char* path) {
  std::string hdr = "{";
  uint64_t off = 0;
  bool first = true;
  auto add = [&](const std::string& name, const char* shape, uint64_t n_elems) {
    uint64_t bytes = n_elems * 2ULL;
    if (!first) hdr += ",";
    first = false;
    hdr += "\"" + name + "\":{\"dtype\":\"F16\",\"shape\":[" + shape +
           "],\"data_offsets\":[" + std::to_string(off) + "," +
           std::to_string(off + bytes) + "]}";
    off += bytes;
  };
  add("model.encoder.conv1.weight", "1280,128,3", 1280ULL * 128ULL * 3ULL);
  add("model.encoder.conv1.bias", "1280", 1280ULL);
  add("model.encoder.conv2.weight", "1280,1280,3", 1280ULL * 1280ULL * 3ULL);
  add("model.encoder.conv2.bias", "1280", 1280ULL);
  add("model.encoder.embed_positions.weight", "1500,1280", 1500ULL * 1280ULL);
  for (int l = 0; l < 32; ++l) {
    std::string p = "model.encoder.layers." + std::to_string(l) + ".";
    add(p + "self_attn_layer_norm.weight", "1280", 1280ULL);
    add(p + "self_attn_layer_norm.bias", "1280", 1280ULL);
    add(p + "self_attn.q_proj.weight", "1280,1280", 1280ULL * 1280ULL);
    add(p + "self_attn.q_proj.bias", "1280", 1280ULL);
    add(p + "self_attn.k_proj.weight", "1280,1280", 1280ULL * 1280ULL);
    add(p + "self_attn.v_proj.weight", "1280,1280", 1280ULL * 1280ULL);
    add(p + "self_attn.v_proj.bias", "1280", 1280ULL);
    add(p + "self_attn.out_proj.weight", "1280,1280", 1280ULL * 1280ULL);
    add(p + "self_attn.out_proj.bias", "1280", 1280ULL);
    add(p + "final_layer_norm.weight", "1280", 1280ULL);
    add(p + "final_layer_norm.bias", "1280", 1280ULL);
    add(p + "fc1.weight", "5120,1280", 5120ULL * 1280ULL);
    add(p + "fc1.bias", "5120", 5120ULL);
    add(p + "fc2.weight", "1280,5120", 1280ULL * 5120ULL);
    add(p + "fc2.bias", "1280", 1280ULL);
  }
  add("model.encoder.layer_norm.weight", "1280", 1280ULL);
  add("model.encoder.layer_norm.bias", "1280", 1280ULL);
  add("model.decoder.embed_tokens.weight", "51866,1280", 51866ULL * 1280ULL);
  add("model.decoder.embed_positions.weight", "448,1280", 448ULL * 1280ULL);
  for (int l = 0; l < 32; ++l) {
    std::string p = "model.decoder.layers." + std::to_string(l) + ".";
    add(p + "self_attn_layer_norm.weight", "1280", 1280ULL);
    add(p + "self_attn_layer_norm.bias", "1280", 1280ULL);
    add(p + "self_attn.q_proj.weight", "1280,1280", 1280ULL * 1280ULL);
    add(p + "self_attn.q_proj.bias", "1280", 1280ULL);
    add(p + "self_attn.k_proj.weight", "1280,1280", 1280ULL * 1280ULL);
    add(p + "self_attn.v_proj.weight", "1280,1280", 1280ULL * 1280ULL);
    add(p + "self_attn.v_proj.bias", "1280", 1280ULL);
    add(p + "self_attn.out_proj.weight", "1280,1280", 1280ULL * 1280ULL);
    add(p + "self_attn.out_proj.bias", "1280", 1280ULL);
    add(p + "encoder_attn_layer_norm.weight", "1280", 1280ULL);
    add(p + "encoder_attn_layer_norm.bias", "1280", 1280ULL);
    add(p + "encoder_attn.q_proj.weight", "1280,1280", 1280ULL * 1280ULL);
    add(p + "encoder_attn.q_proj.bias", "1280", 1280ULL);
    add(p + "encoder_attn.k_proj.weight", "1280,1280", 1280ULL * 1280ULL);
    add(p + "encoder_attn.v_proj.weight", "1280,1280", 1280ULL * 1280ULL);
    add(p + "encoder_attn.v_proj.bias", "1280", 1280ULL);
    add(p + "encoder_attn.out_proj.weight", "1280,1280", 1280ULL * 1280ULL);
    add(p + "encoder_attn.out_proj.bias", "1280", 1280ULL);
    add(p + "final_layer_norm.weight", "1280", 1280ULL);
    add(p + "final_layer_norm.bias", "1280", 1280ULL);
    add(p + "fc1.weight", "5120,1280", 5120ULL * 1280ULL);
    add(p + "fc1.bias", "5120", 5120ULL);
    add(p + "fc2.weight", "1280,5120", 1280ULL * 5120ULL);
    add(p + "fc2.bias", "1280", 1280ULL);
  }
  add("model.decoder.layer_norm.weight", "1280", 1280ULL);
  add("model.decoder.layer_norm.bias", "1280", 1280ULL);
  hdr += "}";

  int fd = open(path, O_WRONLY | O_CREAT | O_TRUNC, 0600);
  if (fd < 0) return false;
  uint64_t hlen = hdr.size();
  bool ok = (write(fd, &hlen, 8) == 8) &&
            (write(fd, hdr.data(), hlen) == (ssize_t)hlen) &&
            (ftruncate(fd, (off_t)(8ULL + hlen + off)) == 0);
  close(fd);
  return ok;
}

#endif /* AG_SPARSE_CKPT_HELPER_H */

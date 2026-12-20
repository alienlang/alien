/*
 * ag_st_json.cuh -- Zero-Alloc O(N log N) Safetensors JSON Header Parser & Hash Index.
 */
#ifndef AG_ST_JSON_CUH
#define AG_ST_JSON_CUH

#include "ag_internal.cuh"
#include <algorithm>

#define AG_ST_MAX_TENSORS 1300u
#define AG_ST_HASH_CAP 2048u
#define AG_ST_MAX_NAME 96u

struct AgStEntry {
  char name[AG_ST_MAX_NAME];
  uint64_t off0;
  uint64_t off1;
  uint64_t shape[3];
  int ndim;
  half* dst_dev;
};

struct AgStIndex {
  AgStEntry tbl[AG_ST_MAX_TENSORS];
  int32_t htab[AG_ST_HASH_CAP];
};

static inline uint32_t ag_st_fnv1a(const char* s) {
  uint32_t h = 2166136261u;
  while (*s) {
    h ^= (uint8_t)(*s++);
    h *= 16777619u;
  }
  return h;
}

static inline int32_t ag_st_hash_find(const AgStIndex* idx, const char* name) {
  uint32_t slot = ag_st_fnv1a(name) & (AG_ST_HASH_CAP - 1u);
  for (uint32_t p = 0; p < AG_ST_HASH_CAP; ++p) {
    int32_t e = idx->htab[(slot + p) & (AG_ST_HASH_CAP - 1u)];
    if (e < 0) return -1;
    if (std::strcmp(idx->tbl[e].name, name) == 0) return e;
  }
  return -1;
}

static inline bool ag_st_hash_insert(AgStIndex* idx, uint32_t entry_i) {
  uint32_t slot = ag_st_fnv1a(idx->tbl[entry_i].name) & (AG_ST_HASH_CAP - 1u);
  for (uint32_t p = 0; p < AG_ST_HASH_CAP; ++p) {
    uint32_t s = (slot + p) & (AG_ST_HASH_CAP - 1u);
    int32_t cur = idx->htab[s];
    if (cur < 0) {
      idx->htab[s] = (int32_t)entry_i;
      return true;
    }
    if (std::strcmp(idx->tbl[cur].name, idx->tbl[entry_i].name) == 0) return false;
  }
  return false;
}

struct AgJsonScan {
  const char* s;
  size_t len;
  size_t pos;

  void skip_ws() {
    while (pos < len && (s[pos] == ' ' || s[pos] == '\t' || s[pos] == '\n' || s[pos] == '\r'))
      ++pos;
  }
  bool consume(char c) {
    skip_ws();
    if (pos < len && s[pos] == c) { ++pos; return true; }
    return false;
  }
  bool parse_str(char* dst, size_t cap) {
    skip_ws();
    if (pos >= len || s[pos] != '"') return false;
    ++pos;
    size_t out_n = 0;
    while (pos < len) {
      char c = s[pos++];
      unsigned char uc = static_cast<unsigned char>(c);
      if (uc < 0x20u) return false; /* RFC 8259: reject unescaped control characters */
      if (c == '"') {
        if (dst != nullptr && cap > 0) dst[out_n < cap ? out_n : cap - 1] = '\0';
        return true;
      }
      if (c == '\\') {
        if (pos >= len) return false;
        char e = s[pos++];
        if (e == '"' || e == '\\' || e == '/') c = e;
        else if (e == 'n') c = '\n';
        else if (e == 't') c = '\t';
        else if (e == 'r') c = '\r';
        else return false;
      }
      if (dst != nullptr) {
        if (out_n + 1 >= cap) return false;
        dst[out_n++] = c;
      }
    }
    return false;
  }
  bool parse_u64(uint64_t* out) {
    skip_ws();
    if (pos >= len || s[pos] < '0' || s[pos] > '9') return false;
    uint64_t v = 0;
    while (pos < len && s[pos] >= '0' && s[pos] <= '9') {
      uint64_t d = (uint64_t)(s[pos++] - '0');
      if (v > (UINT64_MAX - d) / 10ULL) return false;
      v = v * 10ULL + d;
    }
    *out = v;
    return true;
  }
  bool parse_metadata_obj() {
    if (!consume('{')) return false;
    if (consume('}')) return true;
    while (true) {
      if (!parse_str(nullptr, 0) || !consume(':') || !parse_str(nullptr, 0)) return false;
      if (consume('}')) return true;
      if (!consume(',')) return false;
    }
  }
};

static inline bool ag_st_parse_zero_alloc(const char* hdr, size_t hdr_len,
                                          uint64_t data_bytes,
                                          AgStIndex* idx, uint32_t* out_cnt) {
  for (uint32_t i = 0; i < AG_ST_HASH_CAP; ++i) idx->htab[i] = -1;
  AgJsonScan js{hdr, hdr_len, 0};
  if (!js.consume('{')) return false;
  uint32_t cnt = 0;
  bool seen_meta = false;
  if (!js.consume('}')) {
    while (true) {
      char key[AG_ST_MAX_NAME];
      if (!js.parse_str(key, sizeof(key)) || !js.consume(':')) return false;
      if (std::strcmp(key, "__metadata__") == 0) {
        if (seen_meta) return false;
        seen_meta = true;
        if (!js.parse_metadata_obj()) return false;
      } else {
        if (cnt >= AG_ST_MAX_TENSORS) return false;
        if (!js.consume('{')) return false;
        AgStEntry& e = idx->tbl[cnt];
        std::memset(&e, 0, sizeof(e));
        std::snprintf(e.name, sizeof(e.name), "%s", key);
        if (!ag_st_hash_insert(idx, cnt)) return false; /* O(1) duplicate-key check */
        bool got_dt = false, got_sh = false, got_off = false, is_f16 = false;
        if (!js.consume('}')) {
          while (true) {
            char fk[32];
            if (!js.parse_str(fk, sizeof(fk)) || !js.consume(':')) return false;
            if (std::strcmp(fk, "dtype") == 0) {
              char dt[16];
              if (got_dt || !js.parse_str(dt, sizeof(dt))) return false;
              is_f16 = (std::strcmp(dt, "F16") == 0);
              got_dt = true;
            } else if (std::strcmp(fk, "shape") == 0) {
              if (got_sh || !js.consume('[')) return false;
              e.ndim = 0;
              if (!js.consume(']')) {
                while (true) {
                  uint64_t d = 0;
                  if (e.ndim >= 3 || !js.parse_u64(&d)) return false;
                  e.shape[e.ndim++] = d;
                  if (js.consume(']')) break;
                  if (!js.consume(',')) return false;
                }
              }
              got_sh = true;
            } else if (std::strcmp(fk, "data_offsets") == 0) {
              if (got_off || !js.consume('[')) return false;
              if (!js.parse_u64(&e.off0) || !js.consume(',') ||
                  !js.parse_u64(&e.off1) || !js.consume(']')) return false;
              got_off = true;
            } else {
              return false;
            }
            if (js.consume('}')) break;
            if (!js.consume(',')) return false;
          }
        }
        if (!got_dt || !got_sh || !got_off || !is_f16) return false;
        if (e.off0 > e.off1 || e.off1 > data_bytes) return false;
        ++cnt;
      }
      if (js.consume('}')) break;
      if (!js.consume(',')) return false;
    }
  }
  js.skip_ws();
  if (js.pos != hdr_len || cnt != 1259u) return false;

  /* O(N log N) sort by ascending data offset, then rebuild hash index */
  std::sort(idx->tbl, idx->tbl + cnt,
            [](const AgStEntry& a, const AgStEntry& b) { return a.off0 < b.off0; });
  uint64_t cursor = 0ULL;
  for (uint32_t i = 0; i < AG_ST_HASH_CAP; ++i) idx->htab[i] = -1;
  for (uint32_t i = 0; i < cnt; ++i) {
    if (idx->tbl[i].off0 != cursor) return false;
    cursor = idx->tbl[i].off1;
    if (!ag_st_hash_insert(idx, i)) return false;
  }
  if (cursor != data_bytes || cursor != 3086981120ULL) return false;
  *out_cnt = cnt;
  return true;
}

#endif /* AG_ST_JSON_CUH */

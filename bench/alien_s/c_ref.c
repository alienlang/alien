/* Matched C11 freestanding reference implementations of the 5 canonical bare-metal leaves. */
#include <stdint.h>

static inline uint64_t load_u64(const uint8_t *p) {
  uint64_t v;
  __builtin_memcpy(&v, p, sizeof(v));
  return v;
}

static inline uint32_t load_u32(const uint8_t *p) {
  uint32_t v;
  __builtin_memcpy(&v, p, sizeof(v));
  return v;
}

static inline uint16_t load_u16(const uint8_t *p) {
  uint16_t v;
  __builtin_memcpy(&v, p, sizeof(v));
  return v;
}

int64_t c_cmp_bytes(const uint8_t *a, int64_t la, const uint8_t *b, int64_t lb) {
  int64_t lim = (la < lb) ? la : lb;
  int64_t tie = (la < lb) ? -1 : ((la > lb) ? 1 : 0);
  int64_t i = 0;

  if (lim >= 8) {
    int64_t last = lim - 8;
    while (i < last) {
      if (load_u64(a + i) != load_u64(b + i)) {
        break;
      }
      i += 8;
    }
    if (i > last) {
      i = last;
    }
    uint64_t wa = load_u64(a + i);
    uint64_t wb = load_u64(b + i);
    uint64_t x = wa ^ wb;
    if (x != 0) {
      const uint64_t low7 = 0x7f7f7f7f7f7f7f7fULL;
      uint64_t y = (((x & low7) + low7) | x) & ~low7;
      uint64_t f = y & (0ULL - y);
      uint64_t m = (f << 1) - 1ULL;
      return ((wa & m) < (wb & m)) ? -1 : 1;
    }
    return tie;
  }

  if (lim >= 4 && load_u32(a) == load_u32(b)) {
    i = 4;
  }
  while (i < lim) {
    uint8_t ca = a[i];
    uint8_t cb = b[i];
    if (ca != cb) {
      return (ca < cb) ? -1 : 1;
    }
    i += 1;
  }
  return tie;
}

int64_t c_eq_bytes(const uint8_t *a, int64_t la, const uint8_t *b, int64_t lb) {
  if (la != lb) {
    return 0;
  }
  int64_t n = la;
  int64_t i = 0;
  if (n >= 8) {
    int64_t last = n - 8;
    while (i < last) {
      if (load_u64(a + i) != load_u64(b + i)) {
        return 0;
      }
      i += 8;
    }
    return (load_u64(a + last) == load_u64(b + last)) ? 1 : 0;
  }
  if (n >= 4) {
    return (load_u32(a) == load_u32(b) && load_u32(a + (n - 4)) == load_u32(b + (n - 4))) ? 1 : 0;
  }
  if (n >= 2) {
    return (load_u16(a) == load_u16(b) && load_u16(a + (n - 2)) == load_u16(b + (n - 2))) ? 1 : 0;
  }
  if (n == 1) {
    return (a[0] == b[0]) ? 1 : 0;
  }
  return 1;
}

int64_t c_find_byte(const uint8_t *bytes, int64_t n, int64_t start, int64_t target) {
  int64_t i = (start < 0) ? 0 : start;
  if ((uint64_t)target > 255ULL) {
    return -1;
  }
  if (n >= 8) {
    int64_t last = n - 8;
    const uint64_t ones = 0x0101010101010101ULL;
    const uint64_t highs = 0x8080808080808080ULL;
    uint64_t pat = (uint64_t)target * ones;
    while (i <= last) {
      uint64_t x = load_u64(bytes + i) ^ pat;
      uint64_t hit = ((x - ones) & ~x) & highs;
      if (hit != 0) {
        return i + (int64_t)((uint64_t)__builtin_ctzll(hit) >> 3);
      }
      i += 8;
    }
  }
  while (i < n) {
    if (bytes[i] == (uint8_t)target) {
      return i;
    }
    i += 1;
  }
  return -1;
}

int64_t c_scan_dec_exp(const uint8_t *s, int64_t n, int64_t pos) {
  int64_t i = pos;
  int64_t e_val = 0;
  int64_t e_neg = 0;

  if (i < 0 || i >= n) {
    return 0;
  }
  uint8_t ce = s[i];
  if (ce != 101 && ce != 69) {
    return 0;
  }
  i += 1;
  if (i < n) {
    uint8_t ce1 = s[i];
    if (ce1 == 45) {
      e_neg = 1;
      i += 1;
    } else if (ce1 == 43) {
      i += 1;
    }
  }
  while (i < n) {
    uint64_t d = (uint64_t)((int64_t)s[i] - 48);
    if (d > 9ULL) {
      return (e_neg != 0) ? -e_val : e_val;
    }
    if (e_val <= 100000000000000LL) {
      e_val = e_val * 10 + (int64_t)d;
    }
    i += 1;
  }
  return (e_neg != 0) ? -e_val : e_val;
}

int64_t c_crc32c_sw(const uint8_t *buf, int64_t n) {
  uint64_t crc = 0xffffffffULL;
  for (int64_t i = 0; i < n; i += 1) {
    crc ^= (uint64_t)buf[i];
    for (int k = 0; k < 8; k += 1) {
      crc = (crc >> 1) ^ (0x82f63b78ULL & (0ULL - (crc & 1ULL)));
    }
  }
  return (int64_t)(crc ^ 0xffffffffULL);
}

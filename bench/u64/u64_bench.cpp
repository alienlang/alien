// Reproducible C++20 reference matching bench/u64/u64_bench.aln bit-for-bit.
// Public-domain algorithm references: SplitMix64 (Steele/Lea/Flood 2014), Thomas Wang 64-bit mix,
// MurmurHash64A (Austin Appleby), xxHash64 (Yann Collet, BSD-2-Clause spec).
#include <bit>
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <string>
#include <vector>

static __attribute__((noinline)) uint64_t sm64_loop(uint64_t n, uint64_t s, uint64_t acc) {
  for (uint64_t i = 0; i < n; ++i) {
    s += 11400714819323198485ULL;
    uint64_t z = s;
    z = (z ^ (z >> 30)) * 13787848793156543929ULL;
    z = (z ^ (z >> 27)) * 10723151780598845931ULL;
    z = z ^ (z >> 31);
    acc ^= z;
  }
  return acc;
}

static __attribute__((noinline)) uint64_t twang_loop(uint64_t n, uint64_t k) {
  for (uint64_t i = 0; i < n; ++i) {
    k = (~k) + (k << 21);
    k = k ^ (k >> 24);
    k = (k + (k << 3)) + (k << 8);
    k = k ^ (k >> 14);
    k = (k + (k << 2)) + (k << 4);
    k = k ^ (k >> 28);
    k = k + (k << 31);
  }
  return k;
}

static __attribute__((noinline)) uint64_t murmur_loop(const uint8_t* data, size_t len, uint64_t h) {
  constexpr uint64_t m = 14313749767032793493ULL;
  for (size_t i = 0; i < len; i += 8) {
    uint64_t k;
    std::memcpy(&k, data + i, 8);
    k *= m;
    k ^= k >> 47;
    k *= m;
    h ^= k;
    h *= m;
  }
  return h;
}

static inline uint64_t xxh_round(uint64_t acc, uint64_t lane) {
  constexpr uint64_t p1 = 11400714785074694791ULL;
  constexpr uint64_t p2 = 14029467366897019727ULL;
  acc += lane * p2;
  acc = std::rotl(acc, 31);
  return acc * p1;
}

static inline uint64_t xxh_merge(uint64_t h, uint64_t v) {
  constexpr uint64_t p1 = 11400714785074694791ULL;
  constexpr uint64_t p4 = 9650029242287828579ULL;
  h ^= xxh_round(0, v);
  return h * p1 + p4;
}

static __attribute__((noinline)) uint64_t xxh64_stripes(const uint8_t* data, size_t len) {
  constexpr uint64_t p1 = 11400714785074694791ULL;
  constexpr uint64_t p2 = 14029467366897019727ULL;
  constexpr uint64_t p3 = 1609587929392839161ULL;
  uint64_t v1 = p1 + p2, v2 = p2, v3 = 0, v4 = 0ULL - p1;
  for (size_t i = 0; i < len; i += 32) {
    uint64_t d1, d2, d3, d4;
    std::memcpy(&d1, data + i, 8);
    std::memcpy(&d2, data + i + 8, 8);
    std::memcpy(&d3, data + i + 16, 8);
    std::memcpy(&d4, data + i + 24, 8);
    v1 = xxh_round(v1, d1);
    v2 = xxh_round(v2, d2);
    v3 = xxh_round(v3, d3);
    v4 = xxh_round(v4, d4);
  }
  uint64_t h = std::rotl(v1, 1) + std::rotl(v2, 7) + std::rotl(v3, 12) + std::rotl(v4, 18);
  h = xxh_merge(h, v1);
  h = xxh_merge(h, v2);
  h = xxh_merge(h, v3);
  h = xxh_merge(h, v4);
  h += len;
  h = (h ^ (h >> 33)) * p2;
  h = (h ^ (h >> 29)) * p3;
  return h ^ (h >> 32);
}

static __attribute__((noinline)) uint64_t mul128_loop(uint64_t n, uint64_t a, uint64_t b) {
  unsigned __int128 sum = 0;
  for (uint64_t i = 0; i < n; ++i) {
    sum += (unsigned __int128)a * (unsigned __int128)b;
    a += 11400714819323198485ULL;
    b ^= 13787848793156543929ULL;
  }
  return (uint64_t)sum ^ (uint64_t)(sum >> 64);
}

static __attribute__((noinline)) uint64_t pair_loop(uint64_t n, uint64_t lo, uint64_t hi) {
  for (uint64_t i = 0; i < n; ++i) {
    lo += 11400714819323198485ULL;
    hi ^= std::rotl(lo, 31);
  }
  return lo ^ hi;
}

static std::vector<uint8_t> make_buf_64m() {
  std::vector<uint8_t> buf(64ULL * 1024 * 1024);
  for (size_t i = 0; i < 1024; ++i) buf[i] = static_cast<uint8_t>((i * 131 + 17) & 255);
  for (size_t s = 1024; s < buf.size(); s *= 2) std::memcpy(buf.data() + s, buf.data(), s);
  return buf;
}

int main(int argc, char** argv) {
  if (argc < 2) return 2;
  std::string name = argv[1];
  using clk = std::chrono::steady_clock;
  volatile uint64_t sink = 0;
  uint64_t res = 0;
  double ms = 0.0;
  if (name == "sm64") {
    auto t0 = clk::now();
    res = sm64_loop(100000000ULL, 1ULL, 0ULL);
    auto t1 = clk::now();
    ms = std::chrono::duration<double, std::milli>(t1 - t0).count();
  } else if (name == "twang") {
    auto t0 = clk::now();
    res = twang_loop(100000000ULL, 123456789ULL);
    auto t1 = clk::now();
    ms = std::chrono::duration<double, std::milli>(t1 - t0).count();
  } else if (name == "murmur") {
    auto buf = make_buf_64m();
    auto t0 = clk::now();
    res = murmur_loop(buf.data(), buf.size(), 16909060ULL);
    auto t1 = clk::now();
    ms = std::chrono::duration<double, std::milli>(t1 - t0).count();
  } else if (name == "xxh64") {
    auto buf = make_buf_64m();
    auto t0 = clk::now();
    res = xxh64_stripes(buf.data(), buf.size());
    auto t1 = clk::now();
    ms = std::chrono::duration<double, std::milli>(t1 - t0).count();
  } else if (name == "mul128") {
    auto t0 = clk::now();
    res = mul128_loop(100000000ULL, 1ULL, 2ULL);
    auto t1 = clk::now();
    ms = std::chrono::duration<double, std::milli>(t1 - t0).count();
  } else if (name == "pair") {
    auto t0 = clk::now();
    res = pair_loop(20000000ULL, 1ULL, 2ULL);
    auto t1 = clk::now();
    ms = std::chrono::duration<double, std::milli>(t1 - t0).count();
  } else {
    return 2;
  }
  sink = res;
  std::printf("(\"%s\" %llu %.6f)\n", name.c_str(), (unsigned long long)sink, ms);
  return 0;
}

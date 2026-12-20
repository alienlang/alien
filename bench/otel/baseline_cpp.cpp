// bench/otel/baseline_cpp.cpp -- Matched idiomatic C++20 (-O3 -march=native -pthread) OpenTelemetry benchmark baseline
// Covers all 7 workloads:
//   w1_disabled / w1_uninst : compile with -DOTEL_DISABLED vs uninstrumented -DOTEL_UNINST
//   w2a                     : SDK-disabled (no active provider) span loop
//   w2b                     : Active provider, AlwaysOff sampler, full W3C context propagation, 0 heap allocs
//   w3a_1t / w3a_8t         : Lossless 1M sampled-in spans (1T & 8T), 16 MiB total SPSC ring budget, owned-batch drain
//   w3b_sat                 : Saturation drop-on-full producer hot path
//   w4                      : W3C traceparent + tracestate + baggage parse/validate/format round-trip
//   w5                      : OTLP/Protobuf v1.3.2 encode of 1,000 x 512 spans (byte-identical to Alien)
//   w6_server               : Multi-threaded SO_REUSEPORT HTTP/1.1 keep-alive server (off / ratio1 / all)
//   w7a                     : 100,000 suspended C++20 coroutines holding 26-byte OtelCtx (VmRSS + wake latency)
//   w7b                     : 10,000 suspended C++20 coroutines holding open recording spans (VmRSS + resume latency)

#include <arpa/inet.h>
#include <malloc.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <sys/epoll.h>
#include <sys/socket.h>
#include <unistd.h>

#include <algorithm>
#include <array>
#include <atomic>
#include <chrono>
#include <coroutine>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <mutex>
#include <new>
#include <string>
#include <string_view>
#include <thread>
#include <unordered_map>
#include <vector>

#if !defined(OTEL_UNINST) && !defined(OTEL_DISABLED)
// Cumulative heap-allocation byte counter for W2b (captures transient allocations missed by mallinfo2 net live delta).
static std::atomic<bool> g_alloc_track{false};
static std::atomic<uint64_t> g_alloc_bytes_total{0};

void* operator new(std::size_t sz) {
  if (g_alloc_track.load(std::memory_order_relaxed)) {
    g_alloc_bytes_total.fetch_add(static_cast<uint64_t>(sz), std::memory_order_relaxed);
  }
  void* p = std::malloc(sz ? sz : 1);
  if (!p) throw std::bad_alloc();
  return p;
}
void* operator new[](std::size_t sz) {
  if (g_alloc_track.load(std::memory_order_relaxed)) {
    g_alloc_bytes_total.fetch_add(static_cast<uint64_t>(sz), std::memory_order_relaxed);
  }
  void* p = std::malloc(sz ? sz : 1);
  if (!p) throw std::bad_alloc();
  return p;
}
void operator delete(void* p) noexcept { std::free(p); }
void operator delete[](void* p) noexcept { std::free(p); }
void operator delete(void* p, std::size_t) noexcept { std::free(p); }
void operator delete[](void* p, std::size_t) noexcept { std::free(p); }
#endif

// ---------------------------------------------------------------------------
// Shared Timing, RSS, FNV-1a, and xoshiro256** PRNG
// ---------------------------------------------------------------------------

static inline int64_t mono_ns() {
  timespec ts{};
  ::clock_gettime(CLOCK_MONOTONIC, &ts);
  return static_cast<int64_t>(ts.tv_sec) * 1000000000LL + ts.tv_nsec;
}

static int64_t read_vm_rss_kib() {
  std::ifstream f("/proc/self/status");
  std::string line;
  while (std::getline(f, line)) {
    if (line.rfind("VmRSS:", 0) == 0) {
      const char* p = line.c_str() + 6;
      while (*p == ' ' || *p == '\t') ++p;
      return std::strtoll(p, nullptr, 10);
    }
  }
  return 0;
}

static uint32_t fnv1a_32(const uint8_t* data, size_t n) {
  uint32_t h = 2166136261U;
  for (size_t i = 0; i < n; ++i) {
    h ^= data[i];
    h *= 16777619U;
  }
  return h;
}

struct Xoshiro256 {
  uint64_t s[4];
  explicit Xoshiro256(uint64_t seed = 0x9e3779b97f4a7c15ULL) {
    auto sm = [](uint64_t& x) {
      uint64_t z = (x += 0x9e3779b97f4a7c15ULL);
      z = (z ^ (z >> 30)) * 0xbf58476d1ce4e5b9ULL;
      z = (z ^ (z >> 27)) * 0x94d049bb133111ebULL;
      return z ^ (z >> 31);
    };
    for (int i = 0; i < 4; ++i) s[i] = sm(seed);
  }
  inline uint64_t next() {
    uint64_t p = s[1] * 5ULL;
    uint64_t res = ((p << 7) | (p >> 57)) * 9ULL;
    uint64_t t = s[1] << 17;
    s[2] ^= s[0];
    s[3] ^= s[1];
    s[1] ^= s[2];
    s[0] ^= s[3];
    s[2] ^= t;
    s[3] = (s[3] << 45) | (s[3] >> 19);
    return res;
  }
};

// ---------------------------------------------------------------------------
// Matched OTel Hot-Path Runtime (Single-Word Sampler, 192B Frame, SPSC Ring)
// ---------------------------------------------------------------------------

struct OtelCtx26 {
  uint64_t tid_hi = 0;
  uint64_t tid_lo = 0;
  uint64_t span_id = 0;
  uint8_t flags = 0;
  uint8_t remote = 0;
  bool valid = false;
  std::string_view tracestate{};
  std::string_view baggage{};
};

struct alignas(64) OtelFrame192 {
  uint64_t prev_tid_hi;
  uint64_t prev_tid_lo;
  uint64_t prev_span_id;
  uint64_t prev_meta;
  int64_t start_ns;
  uint8_t span_kind;
  uint8_t sampled;
  uint8_t parent_remote;
  uint8_t http_attrs;
  uint32_t name_len;
  uint32_t attr_i64_present;
  int64_t attr_i64_val;
  char name_buf[112];
};
static_assert(sizeof(OtelFrame192) == 192, "192B frame");

struct alignas(64) RawSpanRecord128 {
  uint64_t tid_hi;
  uint64_t tid_lo;
  uint64_t span_id;
  uint64_t parent_span_id;
  int64_t start_ns;
  int64_t end_ns;
  uint32_t flags_u32;
  uint32_t name_len;
  uint32_t payload_len;
  uint32_t pad0;
  char inline_payload[128];
};
static_assert(sizeof(RawSpanRecord128) == 192, "192B record");

struct alignas(64) SpscShard {
  alignas(64) std::atomic<uint64_t> tail{0};
  alignas(64) std::atomic<uint64_t> head{0};
  alignas(64) std::atomic<uint64_t> dropped{0};
  uint64_t mask = 0;
  std::vector<RawSpanRecord128> slots;

  explicit SpscShard(size_t cap_pow2) : mask(cap_pow2 - 1), slots(cap_pow2) {}

  inline bool push(const RawSpanRecord128& rec) {
    uint64_t t = tail.load(std::memory_order_relaxed);
    uint64_t h = head.load(std::memory_order_acquire);
    if (t - h > mask) {
      dropped.fetch_add(1, std::memory_order_relaxed);
      return false;
    }
    slots[t & mask] = rec;
    tail.store(t + 1, std::memory_order_release);
    return true;
  }

  size_t drain_owned(std::vector<std::string>& out, size_t max_n) {
    uint64_t h = head.load(std::memory_order_relaxed);
    uint64_t t = tail.load(std::memory_order_acquire);
    size_t avail = static_cast<size_t>(t - h);
    size_t take = std::min(avail, max_n);
    out.clear();
    out.reserve(take);
    for (size_t i = 0; i < take; ++i) {
      const RawSpanRecord128& r = slots[(h + i) & mask];
      size_t total = 80 + r.name_len + r.payload_len;
      std::string bin(total, '\0');
      std::memcpy(bin.data(), "OTR1", 4);
      std::memcpy(bin.data() + 4, &r.flags_u32, 4);
      uint64_t be_th = __builtin_bswap64(r.tid_hi);
      uint64_t be_tl = __builtin_bswap64(r.tid_lo);
      uint64_t be_sid = __builtin_bswap64(r.span_id);
      uint64_t be_pid = __builtin_bswap64(r.parent_span_id);
      std::memcpy(bin.data() + 8, &be_th, 8);
      std::memcpy(bin.data() + 16, &be_tl, 8);
      std::memcpy(bin.data() + 24, &be_sid, 8);
      std::memcpy(bin.data() + 32, &be_pid, 8);
      std::memcpy(bin.data() + 40, &r.start_ns, 8);
      std::memcpy(bin.data() + 48, &r.end_ns, 8);
      std::memcpy(bin.data() + 64, &r.name_len, 4);
      std::memcpy(bin.data() + 72, &r.payload_len, 4);
      std::memcpy(bin.data() + 80, r.inline_payload, r.name_len + r.payload_len);
      out.push_back(std::move(bin));
    }
    if (take > 0) {
      head.store(h + take, std::memory_order_release);
    }
    return take;
  }
};

// Global OTel runtime state (mirrors Alien's single-word lifecycle & sampler word)
static std::atomic<uint64_t> g_provider_state{0};   // 0=OFF, 1=ACTIVE
static std::atomic<uint64_t> g_sampler_word{0};     // bits 51..53 = kind (0=Off,1=On,2=Ratio), bits 0..50 = thr50
static thread_local OtelCtx26 tls_ctx{};
static thread_local Xoshiro256 tls_rng{0x123456789abcdef1ULL};
static thread_local OtelFrame192 tls_frames[64];
static thread_local uint32_t tls_depth = 0;
static thread_local SpscShard* tls_shard = nullptr;

static inline uint64_t pack_sampler_word(uint32_t kind, uint32_t ratio_ppm) {
  uint64_t hi = static_cast<uint64_t>(ratio_ppm) << 30;
  uint64_t q_hi = hi / 1000000ULL;
  uint64_t r_hi = hi % 1000000ULL;
  uint64_t thr = (q_hi << 20) + ((r_hi << 20) / 1000000ULL);
  return (static_cast<uint64_t>(kind & 7U) << 51) | thr;
}

struct SpanGuard {
  uint8_t mode = 0;
  uint32_t depth_idx = 0;

  inline SpanGuard(const char* name, uint32_t name_len, uint8_t kind, bool has_attr, int64_t attr_val,
                   bool is_http = false) {
    if (g_provider_state.load(std::memory_order_acquire) == 0) {
      mode = 0;
      return;
    }
    if (tls_depth >= 64) {
      mode = 0;
      return;
    }
    depth_idx = tls_depth++;
    OtelFrame192& fr = tls_frames[depth_idx];
    fr.prev_tid_hi = tls_ctx.tid_hi;
    fr.prev_tid_lo = tls_ctx.tid_lo;
    fr.prev_span_id = tls_ctx.span_id;
    fr.prev_meta = static_cast<uint64_t>(tls_ctx.flags) | (static_cast<uint64_t>(tls_ctx.remote) << 8) |
                   (tls_ctx.valid ? 512ULL : 0ULL);
    if (!tls_ctx.valid) {
      tls_ctx.tid_hi = tls_rng.next();
      tls_ctx.tid_lo = tls_rng.next();
      if ((tls_ctx.tid_hi | tls_ctx.tid_lo) == 0) tls_ctx.tid_lo = 1;
    }
    uint64_t sid = tls_rng.next();
    if (sid == 0) sid = 1;
    uint64_t sw = g_sampler_word.load(std::memory_order_acquire);
    uint32_t skind = static_cast<uint32_t>((sw >> 51) & 7U);
    uint64_t thr = sw & ((1ULL << 51) - 1ULL);
    bool sampled = false;
    if (skind == 1) {
      sampled = true;
    } else if (skind == 2) {
      sampled = ((tls_ctx.tid_lo & ((1ULL << 50) - 1ULL)) < thr);
    }
    tls_ctx.span_id = sid;
    tls_ctx.flags = static_cast<uint8_t>((tls_ctx.flags & 0xFEU) | (sampled ? 1U : 0U));
    tls_ctx.remote = 0;
    tls_ctx.valid = true;

    if (!sampled) {
      mode = 1;
      return;
    }
    mode = 2;
    fr.start_ns = mono_ns();
    fr.span_kind = kind;
    fr.sampled = 1;
    fr.parent_remote = static_cast<uint8_t>((fr.prev_meta >> 8) & 1U);
    fr.http_attrs = is_http ? 1U : 0U;
    uint32_t nl = name_len > 48 ? 48 : name_len;
    fr.name_len = nl;
    std::memcpy(fr.name_buf, name, nl);
    fr.attr_i64_present = has_attr ? 1U : 0U;
    fr.attr_i64_val = attr_val;
  }

  static inline uint8_t* put_str_attr(uint8_t* p, const char* k, uint16_t kl, const char* v, uint32_t vl) {
    p[0] = 0x04;
    uint32_t alen = 2U + kl + 1U + 4U + vl;
    std::memcpy(p + 1, &alen, 4);
    std::memcpy(p + 5, &kl, 2);
    std::memcpy(p + 7, k, kl);
    p[7 + kl] = 0x04;
    std::memcpy(p + 8 + kl, &vl, 4);
    std::memcpy(p + 12 + kl, v, vl);
    return p + 5 + alen;
  }

  static inline uint8_t* put_i64_attr(uint8_t* p, const char* k, uint16_t kl, int64_t val) {
    p[0] = 0x04;
    uint32_t alen = 2U + kl + 1U + 8U;
    std::memcpy(p + 1, &alen, 4);
    std::memcpy(p + 5, &kl, 2);
    std::memcpy(p + 7, k, kl);
    p[7 + kl] = 0x01;
    std::memcpy(p + 8 + kl, &val, 8);
    return p + 5 + alen;
  }

  inline ~SpanGuard() {
    if (mode == 0) return;
    OtelFrame192& fr = tls_frames[depth_idx];
    if (mode == 2 && tls_shard != nullptr) {
      int64_t end_ns = mono_ns();
      RawSpanRecord128 rec{};
      rec.tid_hi = tls_ctx.tid_hi;
      rec.tid_lo = tls_ctx.tid_lo;
      rec.span_id = tls_ctx.span_id;
      rec.parent_span_id = fr.prev_span_id;
      rec.start_ns = fr.start_ns;
      rec.end_ns = end_ns >= fr.start_ns ? end_ns : fr.start_ns;
      rec.flags_u32 = static_cast<uint32_t>(tls_ctx.flags) |
                      (fr.prev_span_id != 0 ? (256U | (fr.parent_remote ? 512U : 0U)) : 0U) |
                      (static_cast<uint32_t>(fr.span_kind) << 16);
      rec.name_len = fr.name_len;
      std::memcpy(rec.inline_payload, fr.name_buf, fr.name_len);
      uint8_t* dst0 = reinterpret_cast<uint8_t*>(rec.inline_payload + fr.name_len);
      uint8_t* dst = dst0;
      if (fr.http_attrs) {
        dst = put_str_attr(dst, "http.request.method", 19, "GET", 3);
        dst = put_str_attr(dst, "url.path", 8, "/bench", 6);
        dst = put_i64_attr(dst, "http.response.status_code", 25, fr.attr_i64_val);
        rec.payload_len = static_cast<uint32_t>(dst - dst0);
      } else if (fr.attr_i64_present) {
        dst = put_i64_attr(dst, "seq", 3, fr.attr_i64_val);
        rec.payload_len = static_cast<uint32_t>(dst - dst0);
      }
      tls_shard->push(rec);
    }
    tls_ctx.tid_hi = fr.prev_tid_hi;
    tls_ctx.tid_lo = fr.prev_tid_lo;
    tls_ctx.span_id = fr.prev_span_id;
    tls_ctx.flags = static_cast<uint8_t>(fr.prev_meta & 0xFFU);
    tls_ctx.remote = static_cast<uint8_t>((fr.prev_meta >> 8) & 1U);
    tls_ctx.valid = ((fr.prev_meta & 512ULL) != 0);
    tls_depth = depth_idx;
  }
};

// ---------------------------------------------------------------------------
// W1: Compile-Time Disabled vs Uninstrumented
// ---------------------------------------------------------------------------

#ifdef OTEL_DISABLED
#define WITH_SPAN_W1(name, val, expr) (expr)
#elif defined(OTEL_UNINST)
#define WITH_SPAN_W1(name, val, expr) (expr)
#else
#define WITH_SPAN_W1(name, val, expr) \
  ([&]() {                            \
    SpanGuard _sg(name, 7, 1, true, val); \
    return (expr);                    \
  }())
#endif

static int cmd_w1(int argc, char** argv) {
  int64_t n = (argc > 2) ? std::strtoll(argv[2], nullptr, 10) : 50000000LL;
  int64_t t0 = mono_ns();
  int64_t acc = 17;
  for (int64_t i = 0; i < n; ++i) {
    acc = WITH_SPAN_W1("w1.work", i, (((acc * 1103515245LL + 12345LL) ^ i) & 536870911LL));
  }
  int64_t t1 = mono_ns();
  int64_t dt = (t1 > t0) ? (t1 - t0) : 1;
#ifdef OTEL_UNINST
  const char* wl = "w1_uninst";
#else
  const char* wl = "w1_disabled";
#endif
  std::printf("RESULT workload=%s iters=%lld elapsed_ns=%lld checksum=%lld\n",
              wl, static_cast<long long>(n), static_cast<long long>(dt), static_cast<long long>(acc));
  return 0;
}

#if !defined(OTEL_UNINST) && !defined(OTEL_DISABLED)

// ---------------------------------------------------------------------------
// W2a & W2b
// ---------------------------------------------------------------------------

static int cmd_w2a(int argc, char** argv) {
  int64_t n = (argc > 2) ? std::strtoll(argv[2], nullptr, 10) : 10000000LL;
  g_provider_state.store(0, std::memory_order_release);
  volatile int64_t sink = 0;
  int64_t acc = 0;
  for (int64_t i = 0; i < 10000; ++i) {
    SpanGuard sg("w2a.op", 6, 1, false, 0);
    acc += 1;
  }
  acc = 0;
  int64_t t0 = mono_ns();
  for (int64_t i = 0; i < n; ++i) {
    SpanGuard sg("w2a.op", 6, 1, false, 0);
    acc += 1;
  }
  int64_t t1 = mono_ns();
  sink = acc;
  (void)sink;
  int64_t dt = (t1 > t0) ? (t1 - t0) : 1;
  std::printf("RESULT workload=w2a iters=%lld elapsed_ns=%lld checksum=%lld\n",
              static_cast<long long>(n), static_cast<long long>(dt), static_cast<long long>(acc));
  return 0;
}

static bool parse_traceparent(std::string_view h, std::array<uint8_t, 26>& ctx, bool remote);

static int cmd_w2b(int argc, char** argv) {
  int64_t n = (argc > 2) ? std::strtoll(argv[2], nullptr, 10) : 10000000LL;
  g_sampler_word.store(pack_sampler_word(0, 0), std::memory_order_release);
  g_provider_state.store(1, std::memory_order_release);
  std::array<uint8_t, 26> pctx{};
  if (!parse_traceparent("00-4bf92f3577b34da6a3ce929d0e0e4736-00f067aa0ba902b7-01", pctx, true)) return 1;
  uint64_t th = 0, tl = 0, ps = 0;
  std::memcpy(&th, pctx.data(), 8);
  std::memcpy(&tl, pctx.data() + 8, 8);
  std::memcpy(&ps, pctx.data() + 16, 8);
  tls_ctx.tid_hi = __builtin_bswap64(th);
  tls_ctx.tid_lo = __builtin_bswap64(tl);
  tls_ctx.span_id = __builtin_bswap64(ps);
  tls_ctx.flags = pctx[24];
  tls_ctx.remote = pctx[25];
  tls_ctx.valid = true;
  tls_ctx.tracestate = "congo=t61rcWkgMzE";
  tls_ctx.baggage = "user=42";

  int64_t acc = 0;
  for (int64_t i = 0; i < 10000; ++i) {
    SpanGuard sg("w2b.op", 6, 1, true, i);
    acc += 1;
  }
  g_alloc_bytes_total.store(0, std::memory_order_relaxed);
  g_alloc_track.store(true, std::memory_order_release);
  acc = 0;
  int64_t t0 = mono_ns();
  for (int64_t i = 0; i < n; ++i) {
    SpanGuard sg("w2b.op", 6, 1, true, i);
    acc += 1;
  }
  int64_t t1 = mono_ns();
  g_alloc_track.store(false, std::memory_order_release);
  uint64_t alloc_bytes = g_alloc_bytes_total.load(std::memory_order_acquire);
  g_provider_state.store(0, std::memory_order_release);
  int64_t dt = (t1 > t0) ? (t1 - t0) : 1;
  double bytes_per_span = static_cast<double>(alloc_bytes) / static_cast<double>(n);
  std::printf("RESULT workload=w2b iters=%lld elapsed_ns=%lld drained=0 dropped=0 heap_bytes_per_span=%.4f checksum=%lld\n",
              static_cast<long long>(n), static_cast<long long>(dt), bytes_per_span, static_cast<long long>(acc));
  return 0;
}

// ---------------------------------------------------------------------------
// W3a-1T, W3a-8T, W3b-sat
// ---------------------------------------------------------------------------

static int cmd_w3a(const char* label, int n_prods, int64_t total, int64_t pace_ns = 0) {
  int64_t per_prod = total / n_prods;
  int64_t actual_total = per_prod * n_prods;
  // Equal <= 16 MiB total ring byte budget across shards (192 B/slot -> 65536 total slots = 12.58 MiB <= 16 MiB;
  // 65536 for 1T, 8192 x 8 for 8T).
  size_t shard_slots = static_cast<size_t>(65536 / n_prods);
  std::vector<std::unique_ptr<SpscShard>> shards;
  shards.reserve(n_prods);
  for (int i = 0; i < n_prods; ++i) shards.push_back(std::make_unique<SpscShard>(shard_slots));

  g_sampler_word.store(pack_sampler_word(1, 0), std::memory_order_release);
  g_provider_state.store(1, std::memory_order_release);

  std::atomic<int> ready{0};
  std::atomic<bool> go{false};
  std::atomic<int> prods_done{0};

  std::vector<std::thread> producers;
  producers.reserve(n_prods);
  for (int p = 0; p < n_prods; ++p) {
    producers.emplace_back([&, p]() {
      tls_shard = shards[p].get();
      tls_rng = Xoshiro256(0x100000001b3ULL * static_cast<uint64_t>(p + 1));
      ready.fetch_add(1, std::memory_order_release);
      while (!go.load(std::memory_order_acquire)) std::this_thread::yield();
      int64_t base = static_cast<int64_t>(p) * per_prod;
      int64_t pt0 = (pace_ns > 0) ? mono_ns() : 0;
      for (int64_t i = 0; i < per_prod; ++i) {
        if (pace_ns > 0 && (i & 63) == 0 && i > 0) {
          int64_t dl = pt0 + i * pace_ns;
          while (mono_ns() < dl) {}
        }
        // Non-blocking drop-on-full producer semantics matching Alien & Go (no ring-full spin-wait).
        SpanGuard sg("w3.span", 7, 1, true, base + i);
      }
      prods_done.fetch_add(1, std::memory_order_release);
      tls_shard = nullptr;
    });
  }

  uint64_t total_drained = 0;
  uint64_t total_raw_bytes = 0;
  std::thread consumer([&]() {
    std::vector<std::string> batch;
    batch.reserve(256);
    while (!go.load(std::memory_order_acquire)) std::this_thread::yield();
    for (;;) {
      size_t got = 0;
      for (int p = 0; p < n_prods; ++p) {
        size_t n = shards[p]->drain_owned(batch, 256);
        if (n > 0) {
          total_drained += n;
          total_raw_bytes += n * batch[0].size();
          got += n;
        }
      }
      if (got == 0) {
        if (prods_done.load(std::memory_order_acquire) == n_prods) {
          bool any = false;
          for (int p = 0; p < n_prods; ++p) {
            size_t n = shards[p]->drain_owned(batch, 256);
            while (n > 0) {
              any = true;
              total_drained += n;
              total_raw_bytes += n * batch[0].size();
              n = shards[p]->drain_owned(batch, 256);
            }
          }
          if (!any) break;
        }
      }
    }
  });

  while (ready.load(std::memory_order_acquire) < n_prods) std::this_thread::yield();
  int64_t t0 = mono_ns();
  go.store(true, std::memory_order_release);
  for (auto& th : producers) th.join();
  consumer.join();
  int64_t t1 = mono_ns();
  g_provider_state.store(0, std::memory_order_release);

  uint64_t total_dropped = 0;
  for (int p = 0; p < n_prods; ++p) total_dropped += shards[p]->dropped.load(std::memory_order_relaxed);
  int64_t dt = (t1 > t0) ? (t1 - t0) : 1;
  int lossless = (total_dropped == 0 && total_drained == static_cast<uint64_t>(actual_total)) ? 1 : 0;
  std::printf("RESULT workload=%s producers=%d target=%lld drained=%llu dropped=%llu lossless=%d raw_bytes=%llu elapsed_ns=%lld\n",
              label, n_prods, static_cast<long long>(actual_total),
              static_cast<unsigned long long>(total_drained),
              static_cast<unsigned long long>(total_dropped),
              lossless,
              static_cast<unsigned long long>(total_raw_bytes),
              static_cast<long long>(dt));
  return 0;
}

static int cmd_w3b_sat(int argc, char** argv) {
  int64_t n = (argc > 2) ? std::strtoll(argv[2], nullptr, 10) : 1000000LL;
  SpscShard shard(1024);
  tls_shard = &shard;
  g_sampler_word.store(pack_sampler_word(1, 0), std::memory_order_release);
  g_provider_state.store(1, std::memory_order_release);
  for (int64_t i = 0; i < 2048; ++i) {
    SpanGuard sg("w3.span", 7, 1, true, i);
  }
  uint64_t drop0 = shard.dropped.load(std::memory_order_relaxed);
  int64_t acc = 0;
  int64_t t0 = mono_ns();
  for (int64_t i = 0; i < n; ++i) {
    SpanGuard sg("w3.span", 7, 1, true, i);
    acc += 1;
  }
  int64_t t1 = mono_ns();
  uint64_t dropped = shard.dropped.load(std::memory_order_relaxed) - drop0;
  tls_shard = nullptr;
  g_provider_state.store(0, std::memory_order_release);
  int64_t dt = (t1 > t0) ? (t1 - t0) : 1;
  std::printf("RESULT workload=w3b_sat iters=%lld elapsed_ns=%lld dropped=%llu checksum=%lld\n",
              static_cast<long long>(n), static_cast<long long>(dt),
              static_cast<unsigned long long>(dropped), static_cast<long long>(acc));
  return 0;
}

// ---------------------------------------------------------------------------
// W4: W3C traceparent + tracestate + baggage Round-Trip
// ---------------------------------------------------------------------------

static inline int lower_hex_val(unsigned char c) {
  if (c >= '0' && c <= '9') return c - '0';
  if (c >= 'a' && c <= 'f') return c - 'a' + 10;
  return -1;
}

static bool parse_traceparent(std::string_view h, std::array<uint8_t, 26>& ctx, bool remote) {
  if (h.size() < 55 || h[2] != '-' || h[35] != '-' || h[52] != '-') return false;
  int v0 = lower_hex_val(static_cast<unsigned char>(h[0]));
  int v1 = lower_hex_val(static_cast<unsigned char>(h[1]));
  if (v0 < 0 || v1 < 0) return false;
  int ver = (v0 << 4) | v1;
  if (ver == 0xff) return false;
  if (ver == 0 && h.size() != 55) return false;
  uint8_t tid_or = 0;
  for (int i = 0; i < 16; ++i) {
    int a = lower_hex_val(static_cast<unsigned char>(h[3 + i * 2]));
    int b = lower_hex_val(static_cast<unsigned char>(h[4 + i * 2]));
    if (a < 0 || b < 0) return false;
    ctx[i] = static_cast<uint8_t>((a << 4) | b);
    tid_or |= ctx[i];
  }
  if (tid_or == 0) return false;
  uint8_t sid_or = 0;
  for (int i = 0; i < 8; ++i) {
    int a = lower_hex_val(static_cast<unsigned char>(h[36 + i * 2]));
    int b = lower_hex_val(static_cast<unsigned char>(h[37 + i * 2]));
    if (a < 0 || b < 0) return false;
    ctx[16 + i] = static_cast<uint8_t>((a << 4) | b);
    sid_or |= ctx[16 + i];
  }
  if (sid_or == 0) return false;
  int f0 = lower_hex_val(static_cast<unsigned char>(h[53]));
  int f1 = lower_hex_val(static_cast<unsigned char>(h[54]));
  if (f0 < 0 || f1 < 0) return false;
  ctx[24] = static_cast<uint8_t>((f0 << 4) | f1);
  ctx[25] = remote ? 1 : 0;
  return true;
}

static void format_traceparent(const std::array<uint8_t, 26>& ctx, std::string& out) {
  static constexpr char hex[] = "0123456789abcdef";
  out.resize(55);
  out[0] = '0'; out[1] = '0'; out[2] = '-';
  for (int i = 0; i < 16; ++i) {
    out[3 + i * 2] = hex[ctx[i] >> 4];
    out[4 + i * 2] = hex[ctx[i] & 0xf];
  }
  out[35] = '-';
  for (int i = 0; i < 8; ++i) {
    out[36 + i * 2] = hex[ctx[16 + i] >> 4];
    out[37 + i * 2] = hex[ctx[16 + i] & 0xf];
  }
  out[52] = '-';
  out[53] = hex[ctx[24] >> 4];
  out[54] = hex[ctx[24] & 0xf];
}

static bool ts_key_part_ok(std::string_view s, size_t cap, bool digit_ok) {
  if (s.empty() || s.size() > cap) return false;
  unsigned char c0 = static_cast<unsigned char>(s[0]);
  if (!((c0 >= 'a' && c0 <= 'z') || (digit_ok && c0 >= '0' && c0 <= '9'))) return false;
  for (unsigned char c : s) {
    if (!((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '_' || c == '-' || c == '*' || c == '/'))
      return false;
  }
  return true;
}

static inline bool is_hex_any(unsigned char c) {
  return (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f') || (c >= 'A' && c <= 'F');
}

static bool ts_canonical_fast(std::string_view s) {
  if (s.empty() || s.size() > 512) return false;
  std::string_view keys[32];
  size_t n_ent = 0;
  size_t i = 0;
  const size_t n = s.size();
  while (i < n) {
    if (n_ent >= 32) return false;
    size_t kstart = i;
    size_t at_pos = std::string_view::npos;
    unsigned char c0 = static_cast<unsigned char>(s[i]);
    if (!((c0 >= 'a' && c0 <= 'z') || (c0 >= '0' && c0 <= '9'))) return false;
    while (i < n && s[i] != '=') {
      unsigned char c = static_cast<unsigned char>(s[i]);
      if (c == '@') {
        if (at_pos != std::string_view::npos) return false;
        at_pos = i;
      } else if (!((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '_' || c == '-' || c == '*' || c == '/')) {
        return false;
      }
      ++i;
    }
    if (i == n || i == kstart) return false;
    std::string_view k = s.substr(kstart, i - kstart);
    if (at_pos == std::string_view::npos) {
      if (c0 < 'a' || c0 > 'z' || k.size() > 256) return false;
    } else {
      size_t tl = at_pos - kstart;
      size_t sl = i - at_pos - 1;
      if (tl == 0 || tl > 241 || sl == 0 || sl > 14) return false;
      unsigned char s0 = static_cast<unsigned char>(s[at_pos + 1]);
      if (s0 < 'a' || s0 > 'z') return false;
    }
    for (size_t j = 0; j < n_ent; ++j) {
      if (keys[j] == k) return false;
    }
    keys[n_ent++] = k;
    ++i;  // skip '='
    size_t vstart = i;
    while (i < n && s[i] != ',') {
      unsigned char c = static_cast<unsigned char>(s[i]);
      if (c < 0x20 || c > 0x7e || c == '=') return false;
      ++i;
    }
    size_t vlen = i - vstart;
    if (vlen == 0 || vlen > 256 || s[i - 1] == ' ') return false;
    if (i < n) {
      ++i;
      if (i == n) return false;
    }
  }
  return true;
}

static bool propagate_tracestate(std::string_view s, std::string& out) {
  if (s.empty()) {
    out.clear();
    return true;
  }
  if (ts_canonical_fast(s)) {
    out.assign(s.data(), s.size());
    return true;
  }
  out.clear();
  std::pair<std::string_view, std::string_view> entries[32];
  size_t n_ent = 0;
  size_t pos = 0;
  while (pos < s.size()) {
    size_t end = s.find(',', pos);
    if (end == std::string_view::npos) end = s.size();
    size_t a = pos, b = end;
    while (a < b && (s[a] == ' ' || s[a] == '\t')) ++a;
    while (b > a && (s[b - 1] == ' ' || s[b - 1] == '\t')) --b;
    if (a < b) {
      if (n_ent >= 32) return false;
      size_t eq = s.find('=', a);
      if (eq == std::string_view::npos || eq >= b || eq == a) return false;
      std::string_view k = s.substr(a, eq - a);
      std::string_view v = s.substr(eq + 1, b - (eq + 1));
      size_t at = k.find('@');
      if (at == std::string_view::npos) {
        if (!ts_key_part_ok(k, 256, false)) return false;
      } else {
        if (!ts_key_part_ok(k.substr(0, at), 241, true) || !ts_key_part_ok(k.substr(at + 1), 14, false))
          return false;
      }
      if (v.empty() || v.size() > 256 || v.back() == ' ') return false;
      for (unsigned char c : v) {
        if (c < 0x20 || c > 0x7e || c == ',' || c == '=') return false;
      }
      for (size_t j = 0; j < n_ent; ++j) {
        if (entries[j].first == k) return false;
      }
      entries[n_ent++] = {k, v};
    }
    pos = (end < s.size()) ? end + 1 : s.size();
  }
  for (size_t i = 0; i < n_ent; ++i) {
    if (i > 0) out.push_back(',');
    out.append(entries[i].first);
    out.push_back('=');
    out.append(entries[i].second);
  }
  return out.size() <= 512;
}

static bool bag_val_valid(std::string_view v) {
  size_t semi = v.find(';');
  std::string_view base = (semi == std::string_view::npos) ? v : v.substr(0, semi);
  for (size_t i = 0; i < base.size(); ++i) {
    unsigned char c = static_cast<unsigned char>(base[i]);
    if (c <= 0x20 || c >= 0x7f || c == ',' || c == ';' || c == '"' || c == '\\') return false;
    if (c == '%') {
      if (i + 2 >= base.size() || !is_hex_any(static_cast<unsigned char>(base[i + 1])) ||
          !is_hex_any(static_cast<unsigned char>(base[i + 2])))
        return false;
      i += 2;
    }
  }
  if (semi == std::string_view::npos) return true;
  size_t p = semi + 1;
  while (p <= v.size()) {
    size_t nx = v.find(';', p);
    if (nx == std::string_view::npos) nx = v.size();
    std::string_view prop = v.substr(p, nx - p);
    if (prop.empty()) return false;
    size_t peq = prop.find('=');
    std::string_view pk = (peq == std::string_view::npos) ? prop : prop.substr(0, peq);
    if (pk.empty()) return false;
    for (unsigned char c : pk) {
      if (c <= 0x20 || c >= 0x7f || c == ',' || c == ';' || c == '=' || c == '"' || c == '\\') return false;
    }
    if (peq != std::string_view::npos) {
      std::string_view pv = prop.substr(peq + 1);
      if (pv.empty()) return false;
      for (unsigned char c : pv) {
        if (c <= 0x20 || c >= 0x7f || c == ',' || c == ';' || c == '"' || c == '\\') return false;
      }
    }
    if (nx == v.size()) break;
    p = nx + 1;
  }
  return true;
}

static bool bag_canonical_fast(std::string_view s) {
  if (s.empty()) return true;
  if (s.size() > 8192) return false;
  std::string_view keys[64];
  size_t n_it = 0;
  size_t i = 0;
  const size_t n = s.size();
  while (i < n) {
    if (n_it >= 64) return false;
    size_t kstart = i;
    while (i < n && s[i] != '=') {
      unsigned char c = static_cast<unsigned char>(s[i]);
      if (c <= 0x20 || c >= 0x7f || c == ',' || c == ';' || c == '"' || c == '\\') return false;
      ++i;
    }
    if (i == n || i == kstart) return false;
    std::string_view k = s.substr(kstart, i - kstart);
    for (size_t j = 0; j < n_it; ++j) {
      if (keys[j] == k) return false;
    }
    keys[n_it++] = k;
    ++i;  // skip '='
    size_t vstart = i;
    while (i < n && s[i] != ',') {
      unsigned char c = static_cast<unsigned char>(s[i]);
      if (c <= 0x20 || c >= 0x7f || c == '"' || c == '\\') return false;
      if (c == ';') return false;
      if (c == '%') {
        if (i + 2 >= n || !is_hex_any(static_cast<unsigned char>(s[i + 1])) ||
            !is_hex_any(static_cast<unsigned char>(s[i + 2])))
          return false;
        i += 2;
      }
      ++i;
    }
    (void)vstart;
    if (i < n) {
      ++i;
      if (i == n) return false;
    }
  }
  return true;
}

static bool parse_and_format_baggage(std::string_view s, std::string& out) {
  if (s.empty()) {
    out.clear();
    return true;
  }
  if (s.size() > 8192) return false;
  if (bag_canonical_fast(s)) {
    out.assign(s.data(), s.size());
    return true;
  }
  out.clear();
  std::pair<std::string_view, std::string_view> items[64];
  size_t n_it = 0;
  size_t pos = 0;
  while (pos < s.size()) {
    size_t end = s.find(',', pos);
    if (end == std::string_view::npos) end = s.size();
    size_t a = pos, b = end;
    while (a < b && (s[a] == ' ' || s[a] == '\t')) ++a;
    while (b > a && (s[b - 1] == ' ' || s[b - 1] == '\t')) --b;
    if (a == b) return false;
    if (n_it >= 64) return false;
    size_t eq = s.find('=', a);
    if (eq == std::string_view::npos || eq >= b || eq == a) return false;
    std::string_view k = s.substr(a, eq - a);
    std::string_view v = s.substr(eq + 1, b - (eq + 1));
    while (!k.empty() && (k.back() == ' ' || k.back() == '\t')) k.remove_suffix(1);
    while (!v.empty() && (v.front() == ' ' || v.front() == '\t')) v.remove_prefix(1);
    if (k.empty()) return false;
    for (unsigned char c : k) {
      if (c <= 0x20 || c >= 0x7f || c == ',' || c == ';' || c == '=' || c == '"' || c == '\\') return false;
    }
    if (!bag_val_valid(v)) return false;
    // Last-wins duplicate-key dedup preserving last occurrence position.
    for (size_t j = 0; j < n_it; ++j) {
      if (items[j].first == k) {
        for (size_t m = j + 1; m < n_it; ++m) items[m - 1] = items[m];
        --n_it;
        break;
      }
    }
    items[n_it++] = {k, v};
    if (end < s.size()) {
      pos = end + 1;
      if (pos == s.size()) return false;
    } else {
      pos = s.size();
    }
  }
  for (size_t i = 0; i < n_it; ++i) {
    if (i > 0) out.push_back(',');
    out.append(items[i].first);
    out.push_back('=');
    out.append(items[i].second);
  }
  return out.size() <= 8192;
}

static inline int64_t w4_mix(const std::string& tp, const std::string& ts, const std::string& bag) {
  int64_t n0 = static_cast<int64_t>(tp.size());
  int64_t n1 = static_cast<int64_t>(ts.size());
  int64_t n2 = static_cast<int64_t>(bag.size());
  int64_t b0 = n0 > 0 ? static_cast<unsigned char>(tp[n0 - 1]) : 0;
  int64_t b1 = n1 > 0 ? static_cast<unsigned char>(ts[0]) : 0;
  int64_t b2 = n2 > 0 ? static_cast<unsigned char>(bag[n2 - 1]) : 0;
  return (n0 + n1 + n2) + (b0 ^ b1 ^ b2);
}

static int cmd_w4(int argc, char** argv) {
  int64_t n = (argc > 2) ? std::strtoll(argv[2], nullptr, 10) : 1000000LL;
  static constexpr std::string_view kTp[4] = {
      "00-4bf92f3577b34da6a3ce929d0e0e4736-00f067aa0ba902b7-01",
      "00-0af7651916cd43dd8448eb211c80319c-b7ad6b7169203331-00",
      "00-4bf92f3577b34da6a3ce929d0e0e4736-00f067aa0ba902b7-01",
      "00-0af7651916cd43dd8448eb211c80319c-b7ad6b7169203331-00",
  };
  static constexpr std::string_view kTs[4] = {
      "rojo=00f067aa0ba902b7,congo=t61rcWkgMzE",
      "vendor1=val1,vendor2=val2,vendor3=val3",
      " rojo=00f067aa0ba902b7 , congo=t61rcWkgMzE ",
      "congo=t61rcWkgMzE",
  };
  static constexpr std::string_view kBag[4] = {
      "userId=alice,serverNode=DF%2028,isProduction=false",
      "tenant=acme,region=us-west,tier=gold",
      "env=dev, userId=alice, env=prod",
      " k1 = v1%20a;prop=1 , k2 = v2 ",
  };
  std::array<uint8_t, 26> ctx{};
  std::string out_tp, out_ts, out_bag;
  std::string all_fix;
  for (int f = 0; f < 4; ++f) {
    if (!parse_traceparent(kTp[f], ctx, true) || !propagate_tracestate(kTs[f], out_ts) ||
        !parse_and_format_baggage(kBag[f], out_bag))
      return 1;
    format_traceparent(ctx, out_tp);
    if (f > 0) all_fix.push_back('\n');
    all_fix.append(out_tp).append("|").append(out_ts).append("|").append(out_bag);
  }
  uint32_t fix_h32 = fnv1a_32(reinterpret_cast<const uint8_t*>(all_fix.data()), all_fix.size());
  int64_t acc = 0;
  for (int64_t i = 0; i < 2000; ++i) {
    size_t idx = static_cast<size_t>(i & 3);
    if (!parse_traceparent(kTp[idx], ctx, true) || !propagate_tracestate(kTs[idx], out_ts) ||
        !parse_and_format_baggage(kBag[idx], out_bag))
      return 1;
    format_traceparent(ctx, out_tp);
    acc += w4_mix(out_tp, out_ts, out_bag);
  }
  acc = 0;
  int64_t t0 = mono_ns();
  for (int64_t i = 0; i < n; ++i) {
    size_t idx = static_cast<size_t>(i & 3);
    if (!parse_traceparent(kTp[idx], ctx, true) || !propagate_tracestate(kTs[idx], out_ts) ||
        !parse_and_format_baggage(kBag[idx], out_bag))
      return 1;
    format_traceparent(ctx, out_tp);
    acc += w4_mix(out_tp, out_ts, out_bag);
  }
  int64_t t1 = mono_ns();
  int64_t dt = (t1 > t0) ? (t1 - t0) : 1;
  std::printf("RESULT workload=w4 iters=%lld elapsed_ns=%lld fixtures_fnv1a=%u checksum=%lld\n",
              static_cast<long long>(n), static_cast<long long>(dt), fix_h32, static_cast<long long>(acc));
  return 0;
}

// ---------------------------------------------------------------------------
// W5: OTLP/Protobuf v1.3.2 Batch Encode (Byte-Identical to Alien)
// ---------------------------------------------------------------------------

struct PbAttr {
  std::string key;
  bool is_str;
  std::string sval;
  int64_t ival;
};

struct PbSpan {
  uint8_t trace_id[16];
  uint8_t span_id[8];
  uint8_t parent_span_id[8];
  bool has_parent;
  uint32_t trace_flags;
  bool has_is_remote;
  bool is_remote;
  uint32_t kind;
  uint32_t status_code;
  std::string tracestate;
  std::string name;
  uint64_t start_ns;
  uint64_t end_ns;
  std::vector<PbAttr> attrs;
};

static inline size_t pb_varint_size(uint64_t v) {
  size_t s = 1;
  while (v >= 0x80) { v >>= 7; ++s; }
  return s;
}

static inline uint8_t* pbp_varint(uint8_t* p, uint64_t v) {
  while (v >= 0x80) {
    *p++ = static_cast<uint8_t>((v & 0x7f) | 0x80);
    v >>= 7;
  }
  *p++ = static_cast<uint8_t>(v);
  return p;
}

static inline uint8_t* pbp_tag(uint8_t* p, uint32_t field, uint32_t wire) {
  return pbp_varint(p, (static_cast<uint64_t>(field) << 3) | wire);
}

static inline uint8_t* pbp_bytes(uint8_t* p, uint32_t field, const void* data, size_t n) {
  p = pbp_tag(p, field, 2);
  p = pbp_varint(p, n);
  std::memcpy(p, data, n);
  return p + n;
}

static inline uint8_t* pbp_str_nz(uint8_t* p, uint32_t field, const std::string& s) {
  return s.empty() ? p : pbp_bytes(p, field, s.data(), s.size());
}

static inline size_t pb_ld_size(size_t body) {
  return 1 + pb_varint_size(body) + body;
}

static inline size_t pb_attrs_size(const std::vector<PbAttr>& attrs) {
  size_t total = 0;
  for (const auto& a : attrs) {
    size_t vlen = a.is_str ? (1 + pb_varint_size(a.sval.size()) + a.sval.size())
                           : (1 + pb_varint_size(static_cast<uint64_t>(a.ival)));
    size_t klen = (a.key.empty() ? 0 : (1 + pb_varint_size(a.key.size()) + a.key.size())) +
                  (1 + pb_varint_size(vlen) + vlen);
    total += 1 + pb_varint_size(klen) + klen;
  }
  return total;
}

static inline uint8_t* pbp_attrs(uint8_t* p, const std::vector<PbAttr>& attrs, uint32_t fnum) {
  for (const auto& a : attrs) {
    size_t vlen = a.is_str ? (1 + pb_varint_size(a.sval.size()) + a.sval.size())
                           : (1 + pb_varint_size(static_cast<uint64_t>(a.ival)));
    size_t klen = (a.key.empty() ? 0 : (1 + pb_varint_size(a.key.size()) + a.key.size())) +
                  (1 + pb_varint_size(vlen) + vlen);
    p = pbp_tag(p, fnum, 2);
    p = pbp_varint(p, klen);
    if (!a.key.empty()) p = pbp_bytes(p, 1, a.key.data(), a.key.size());
    p = pbp_tag(p, 2, 2);
    p = pbp_varint(p, vlen);
    if (a.is_str) {
      p = pbp_bytes(p, 1, a.sval.data(), a.sval.size());
    } else {
      *p++ = 0x18;
      p = pbp_varint(p, static_cast<uint64_t>(a.ival));
    }
  }
  return p;
}

static inline size_t pb_span_body_size(const PbSpan& sp) {
  size_t sz = 18 + 10;  // trace_id (1+1+16) + span_id (1+1+8)
  if (!sp.tracestate.empty()) sz += pb_ld_size(sp.tracestate.size());
  if (sp.has_parent) sz += 10;
  if (!sp.name.empty()) sz += pb_ld_size(sp.name.size());
  if (sp.kind != 0) sz += 1 + pb_varint_size(sp.kind);
  sz += 9 + 9;  // start_ns (fixed64) + end_ns (fixed64)
  sz += pb_attrs_size(sp.attrs);
  if (sp.status_code != 0) {
    size_t st_sz = 1 + pb_varint_size(sp.status_code);
    sz += 1 + pb_varint_size(st_sz) + st_sz;
  }
  uint32_t sflags = (sp.trace_flags & 255U) | (sp.has_is_remote ? 256U : 0U) | (sp.is_remote ? 512U : 0U);
  if (sflags != 0) sz += 2 + 4;  // field 16 tag is 2 bytes (0x85 0x01) + fixed32
  return sz;
}

// Idiomatic zero-intermediate-copy C++20 single-buffer flat protobuf encoder (exact byte parity with Alien & Go).
static std::vector<uint8_t> encode_trace_request(
    const std::vector<PbAttr>& res_attrs, const std::string& sc_name, const std::string& sc_ver,
    const std::vector<PbSpan>& spans, const std::string& schema_url) {
  size_t res_sz = pb_attrs_size(res_attrs);
  size_t sc_sz = (sc_name.empty() ? 0 : pb_ld_size(sc_name.size())) +
                 (sc_ver.empty() ? 0 : pb_ld_size(sc_ver.size()));
  size_t spans_sz = 0;
  std::array<uint32_t, 512> sp_sizes_stack{};
  std::vector<uint32_t> sp_sizes_heap;
  uint32_t* sp_sizes = sp_sizes_stack.data();
  if (spans.size() > sp_sizes_stack.size()) {
    sp_sizes_heap.resize(spans.size());
    sp_sizes = sp_sizes_heap.data();
  }
  for (size_t i = 0; i < spans.size(); ++i) {
    size_t s = pb_span_body_size(spans[i]);
    sp_sizes[i] = static_cast<uint32_t>(s);
    spans_sz += 1 + pb_varint_size(s) + s;
  }
  size_t schema_ld = schema_url.empty() ? 0 : pb_ld_size(schema_url.size());
  size_t ss_sz = pb_ld_size(sc_sz) + spans_sz + schema_ld;
  size_t rs_sz = pb_ld_size(res_sz) + pb_ld_size(ss_sz) + schema_ld;
  size_t total_sz = pb_ld_size(rs_sz);

  std::vector<uint8_t> req(total_sz);
  uint8_t* p = req.data();
  p = pbp_tag(p, 1, 2);
  p = pbp_varint(p, rs_sz);
  // Resource
  p = pbp_tag(p, 1, 2);
  p = pbp_varint(p, res_sz);
  p = pbp_attrs(p, res_attrs, 1);
  // ScopeSpans
  p = pbp_tag(p, 2, 2);
  p = pbp_varint(p, ss_sz);
  p = pbp_tag(p, 1, 2);
  p = pbp_varint(p, sc_sz);
  p = pbp_str_nz(p, 1, sc_name);
  p = pbp_str_nz(p, 2, sc_ver);
  for (size_t i = 0; i < spans.size(); ++i) {
    const auto& sp = spans[i];
    p = pbp_tag(p, 2, 2);
    p = pbp_varint(p, sp_sizes[i]);
    *p++ = 0x0a; *p++ = 16;
    std::memcpy(p, sp.trace_id, 16); p += 16;
    *p++ = 0x12; *p++ = 8;
    std::memcpy(p, sp.span_id, 8); p += 8;
    p = pbp_str_nz(p, 3, sp.tracestate);
    if (sp.has_parent) {
      *p++ = 0x22; *p++ = 8;
      std::memcpy(p, sp.parent_span_id, 8); p += 8;
    }
    p = pbp_str_nz(p, 5, sp.name);
    if (sp.kind != 0) {
      *p++ = 0x30;
      p = pbp_varint(p, sp.kind);
    }
    *p++ = 0x39;
    std::memcpy(p, &sp.start_ns, 8); p += 8;
    *p++ = 0x41;
    std::memcpy(p, &sp.end_ns, 8); p += 8;
    p = pbp_attrs(p, sp.attrs, 9);
    if (sp.status_code != 0) {
      size_t st_sz = 1 + pb_varint_size(sp.status_code);
      *p++ = 0x7a;
      p = pbp_varint(p, st_sz);
      *p++ = 0x18;
      p = pbp_varint(p, sp.status_code);
    }
    uint32_t sflags = (sp.trace_flags & 255U) | (sp.has_is_remote ? 256U : 0U) | (sp.is_remote ? 512U : 0U);
    if (sflags != 0) {
      *p++ = 0x85; *p++ = 0x01;
      std::memcpy(p, &sflags, 4); p += 4;
    }
  }
  p = pbp_str_nz(p, 3, schema_url);
  p = pbp_str_nz(p, 3, schema_url);
  return req;
}

static int cmd_w5(int argc, char** argv) {
  int64_t batches = (argc > 2) ? std::strtoll(argv[2], nullptr, 10) : 1000LL;
  const char* dump_path = (argc > 3) ? argv[3] : nullptr;
  std::vector<PbAttr> res_attrs = {
      {"service.name", true, "otel-bench-svc", 0},
      {"service.version", true, "1.0.0", 0},
      {"deployment.environment", true, "production", 0},
  };
  std::string sc_name = "alien.otel.bench";
  std::string sc_ver = "1.3.2";
  std::string schema = "https://opentelemetry.io/schemas/1.26.0";
  std::vector<PbSpan> spans;
  spans.reserve(512);
  for (int i = 0; i < 512; ++i) {
    PbSpan sp{};
    for (int j = 0; j < 14; ++j) sp.trace_id[j] = static_cast<uint8_t>(j + 1);
    sp.trace_id[14] = static_cast<uint8_t>((i >> 8) & 0xff);
    sp.trace_id[15] = static_cast<uint8_t>(i & 0xff);
    for (int j = 0; j < 6; ++j) sp.span_id[j] = static_cast<uint8_t>((j + 1) * 16);
    sp.span_id[6] = static_cast<uint8_t>(((i >> 8) + 1) & 0xff);
    sp.span_id[7] = static_cast<uint8_t>(i & 0xff);
    sp.has_parent = (i != 0);
    if (i != 0) {
      uint8_t pid[8] = {0xa0, 0xb0, 0xc0, 0xd0, 0xe0, 0xf0, 0x00, 0x01};
      std::memcpy(sp.parent_span_id, pid, 8);
    }
    sp.trace_flags = 1;
    sp.has_is_remote = true;
    sp.is_remote = ((i & 1) == 1);
    sp.kind = 2;
    sp.status_code = 1;
    sp.tracestate = "congo=t61rcWkgMzE";
    sp.name = "GET /api/v1/orders";
    sp.start_ns = 1700000000000000000ULL + static_cast<uint64_t>(i) * 1000ULL;
    sp.end_ns = sp.start_ns + 250000ULL;
    sp.attrs = {
        {"http.request.method", true, "GET", 0},
        {"url.path", true, "/api/v1/orders", 0},
        {"http.response.status_code", false, "", 200},
        {"net.peer.port", false, "", 443 + (i & 63)},
    };
    spans.push_back(std::move(sp));
  }

  auto sample = encode_trace_request(res_attrs, sc_name, sc_ver, spans, schema);
  if (dump_path != nullptr && dump_path[0] != '\0') {
    std::ofstream df(dump_path, std::ios::binary);
    df.write(reinterpret_cast<const char*>(sample.data()), static_cast<std::streamsize>(sample.size()));
  }
  uint32_t h32 = fnv1a_32(sample.data(), sample.size());
  size_t blen = sample.size();

  int64_t tot = 0;
  for (int i = 0; i < 5; ++i) {
    auto w = encode_trace_request(res_attrs, sc_name, sc_ver, spans, schema);
    tot += static_cast<int64_t>(w.size());
  }
  tot = 0;
  int64_t t0 = mono_ns();
  for (int64_t i = 0; i < batches; ++i) {
    auto w = encode_trace_request(res_attrs, sc_name, sc_ver, spans, schema);
    tot += static_cast<int64_t>(w.size());
  }
  int64_t t1 = mono_ns();
  int64_t dt = (t1 > t0) ? (t1 - t0) : 1;
  std::printf("RESULT workload=w5 batches=%lld spans_per_batch=512 elapsed_ns=%lld batch_bytes=%zu fnv1a_32=%u total_bytes=%lld\n",
              static_cast<long long>(batches), static_cast<long long>(dt), blen, h32, static_cast<long long>(tot));
  return 0;
}

// ---------------------------------------------------------------------------
// W6: Multi-Threaded SO_REUSEPORT POSIX HTTP/1.1 Keep-Alive Server
// ---------------------------------------------------------------------------

static int make_listen_sock(uint16_t port, uint16_t& bound_port) {
  int fd = ::socket(AF_INET, SOCK_STREAM | SOCK_NONBLOCK, 0);
  if (fd < 0) return -1;
  int one = 1;
  ::setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof(one));
  ::setsockopt(fd, SOL_SOCKET, SO_REUSEPORT, &one, sizeof(one));
  sockaddr_in addr{};
  addr.sin_family = AF_INET;
  addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
  addr.sin_port = htons(port);
  if (::bind(fd, reinterpret_cast<sockaddr*>(&addr), sizeof(addr)) != 0 || ::listen(fd, 1024) != 0) {
    ::close(fd);
    return -1;
  }
  socklen_t alen = sizeof(addr);
  ::getsockname(fd, reinterpret_cast<sockaddr*>(&addr), &alen);
  bound_port = ntohs(addr.sin_port);
  return fd;
}

static int cmd_w6_server(int argc, char** argv) {
  std::string mode = (argc > 2) ? argv[2] : "off";
  uint16_t port = (argc > 3) ? static_cast<uint16_t>(std::atoi(argv[3])) : 0;
  bool otel_on = (mode != "off");

  constexpr int n_workers = 4;
  std::vector<std::unique_ptr<SpscShard>> shards;
  if (otel_on) {
    for (int i = 0; i < n_workers; ++i) shards.push_back(std::make_unique<SpscShard>(16384));
    if (mode == "ratio1") {
      g_sampler_word.store(pack_sampler_word(2, 10000), std::memory_order_release);
    } else {
      g_sampler_word.store(pack_sampler_word(1, 0), std::memory_order_release);
    }
    g_provider_state.store(1, std::memory_order_release);
  } else {
    g_provider_state.store(0, std::memory_order_release);
  }

  uint16_t bound_port = 0;
  int lfd0 = make_listen_sock(port, bound_port);
  if (lfd0 < 0) return 1;

  std::vector<int> lfds(n_workers, -1);
  lfds[0] = lfd0;
  for (int i = 1; i < n_workers; ++i) {
    uint16_t bp = 0;
    lfds[i] = make_listen_sock(bound_port, bp);
    if (lfds[i] < 0) return 1;
  }

  std::thread bg_drain;
  if (otel_on) {
    bg_drain = std::thread([&]() {
      std::vector<std::string> batch;
      batch.reserve(128);
      for (;;) {
        size_t got = 0;
        for (int i = 0; i < n_workers; ++i) got += shards[i]->drain_owned(batch, 128);
        if (got == 0) std::this_thread::sleep_for(std::chrono::milliseconds(1));
      }
    });
    bg_drain.detach();
  }

  static const char kRespOff[] =
      "HTTP/1.1 200 OK\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: 34\r\nConnection: keep-alive\r\n\r\n"
      "{\"ok\":true,\"service\":\"otel_bench\"}";

  std::vector<std::thread> workers;
  for (int w = 0; w < n_workers; ++w) {
    workers.emplace_back([&, w]() {
      if (otel_on) tls_shard = shards[w].get();
      tls_rng = Xoshiro256(0x9e3779b97f4a7c15ULL * static_cast<uint64_t>(w + 1));
      int ep = ::epoll_create1(0);
      epoll_event ev{};
      ev.events = EPOLLIN;
      ev.data.fd = lfds[w];
      ::epoll_ctl(ep, EPOLL_CTL_ADD, lfds[w], &ev);

      std::unordered_map<int, std::string> bufs;
      epoll_event events[64];
      char rtmp[4096];
      char outbuf[256];
      std::string out_tp;

      for (;;) {
        int n = ::epoll_wait(ep, events, 64, -1);
        for (int i = 0; i < n; ++i) {
          int fd = events[i].data.fd;
          if (fd == lfds[w]) {
            for (;;) {
              int cfd = ::accept4(lfds[w], nullptr, nullptr, SOCK_NONBLOCK);
              if (cfd < 0) break;
              int one = 1;
              ::setsockopt(cfd, IPPROTO_TCP, TCP_NODELAY, &one, sizeof(one));
              epoll_event cev{};
              cev.events = EPOLLIN;
              cev.data.fd = cfd;
              ::epoll_ctl(ep, EPOLL_CTL_ADD, cfd, &cev);
              bufs[cfd].reserve(1024);
            }
          } else {
            ssize_t r = ::recv(fd, rtmp, sizeof(rtmp), 0);
            if (r <= 0) {
              ::epoll_ctl(ep, EPOLL_CTL_DEL, fd, nullptr);
              ::close(fd);
              bufs.erase(fd);
              continue;
            }
            auto& buf = bufs[fd];
            buf.append(rtmp, static_cast<size_t>(r));
            size_t pos = 0;
            size_t hend = std::string::npos;
            while ((hend = buf.find("\r\n\r\n", pos)) != std::string::npos) {
              std::string_view req_view(buf.data() + pos, hend - pos);
              size_t rl_end = req_view.find("\r\n");
              std::string_view rline = (rl_end == std::string_view::npos) ? req_view : req_view.substr(0, rl_end);
              // Explicit HTTP/1.1 request-line parsing matching Alien & Go: GET /bench or GET /bench?... HTTP/1.1
              size_t sp1 = rline.find(' ');
              size_t sp2 = (sp1 != std::string_view::npos) ? rline.find(' ', sp1 + 1) : std::string_view::npos;
              std::string_view target = (sp1 != std::string_view::npos && sp2 != std::string_view::npos)
                                            ? rline.substr(sp1 + 1, sp2 - sp1 - 1)
                                            : std::string_view{};
              size_t qpos = target.find('?');
              std::string_view rpath = (qpos == std::string_view::npos) ? target : target.substr(0, qpos);
              bool route_ok = (sp1 != std::string_view::npos && sp2 != std::string_view::npos &&
                               rline.substr(0, sp1) == "GET" && rpath == "/bench");
              if (!route_ok) {
                static const char kResp404[] =
                    "HTTP/1.1 404 Not Found\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: 21\r\nConnection: keep-alive\r\n\r\n"
                    "{\"error\":\"not_found\"}";
                ssize_t s = ::send(fd, kResp404, sizeof(kResp404) - 1, MSG_NOSIGNAL);
                (void)s;
              } else if (!otel_on) {
                ssize_t s = ::send(fd, kRespOff, sizeof(kRespOff) - 1, MSG_NOSIGNAL);
                (void)s;
              } else {
                // Extract traceparent and tracestate headers
                std::string_view hdrs = (rl_end == std::string_view::npos) ? std::string_view{} : req_view.substr(rl_end + 2);
                std::array<uint8_t, 26> pctx{};
                bool has_p = false;
                size_t tp_pos = hdrs.find("traceparent:");
                if (tp_pos == std::string_view::npos) tp_pos = hdrs.find("Traceparent:");
                if (tp_pos != std::string_view::npos) {
                  size_t vs = tp_pos + 12;
                  while (vs < hdrs.size() && (hdrs[vs] == ' ' || hdrs[vs] == '\t')) ++vs;
                  size_t ve = hdrs.find("\r\n", vs);
                  if (ve == std::string_view::npos) ve = hdrs.size();
                  has_p = parse_traceparent(hdrs.substr(vs, ve - vs), pctx, true);
                }
                std::string_view ts_val{};
                size_t ts_pos = hdrs.find("tracestate:");
                if (ts_pos == std::string_view::npos) ts_pos = hdrs.find("Tracestate:");
                if (ts_pos != std::string_view::npos) {
                  size_t vs = ts_pos + 11;
                  while (vs < hdrs.size() && (hdrs[vs] == ' ' || hdrs[vs] == '\t')) ++vs;
                  size_t ve = hdrs.find("\r\n", vs);
                  if (ve == std::string_view::npos) ve = hdrs.size();
                  ts_val = hdrs.substr(vs, ve - vs);
                }
                OtelCtx26 saved = tls_ctx;
                if (has_p) {
                  uint64_t th = 0, tl = 0, ps = 0;
                  std::memcpy(&th, pctx.data(), 8);
                  std::memcpy(&tl, pctx.data() + 8, 8);
                  std::memcpy(&ps, pctx.data() + 16, 8);
                  tls_ctx.tid_hi = __builtin_bswap64(th);
                  tls_ctx.tid_lo = __builtin_bswap64(tl);
                  tls_ctx.span_id = __builtin_bswap64(ps);
                  tls_ctx.flags = pctx[24];
                  tls_ctx.remote = 1;
                  tls_ctx.valid = true;
                  tls_ctx.tracestate = ts_val;
                }
                {
                  // Record all 3 HTTP span attributes matching Alien & Go: http.request.method, url.path, http.response.status_code.
                  SpanGuard sg("GET /bench", 10, 2, true, 200, true);
                  std::array<uint8_t, 26> cctx{};
                  uint64_t bth = __builtin_bswap64(tls_ctx.tid_hi);
                  uint64_t btl = __builtin_bswap64(tls_ctx.tid_lo);
                  uint64_t bsid = __builtin_bswap64(tls_ctx.span_id);
                  std::memcpy(cctx.data(), &bth, 8);
                  std::memcpy(cctx.data() + 8, &btl, 8);
                  std::memcpy(cctx.data() + 16, &bsid, 8);
                  cctx[24] = tls_ctx.flags;
                  cctx[25] = 0;
                  format_traceparent(cctx, out_tp);
                }
                tls_ctx = saved;
                int olen = std::snprintf(
                    outbuf, sizeof(outbuf),
                    "HTTP/1.1 200 OK\r\nContent-Type: application/json; charset=utf-8\r\ntraceparent: %s\r\nContent-Length: 34\r\nConnection: keep-alive\r\n\r\n{\"ok\":true,\"service\":\"otel_bench\"}",
                    out_tp.c_str());
                ssize_t s = ::send(fd, outbuf, static_cast<size_t>(olen), MSG_NOSIGNAL);
                (void)s;
              }
              pos = hend + 4;
            }
            if (pos > 0) buf.erase(0, pos);
          }
        }
      }
    });
  }

  std::printf("READY %u\n", static_cast<unsigned>(bound_port));
  std::fflush(stdout);
  for (auto& th : workers) th.join();
  return 0;
}

// ---------------------------------------------------------------------------
// W7a & W7b: Parked C++20 Stackless Coroutines (100k Contexts / 10k Open Spans)
// ---------------------------------------------------------------------------

struct ParkedTask {
  struct promise_type {
    ParkedTask get_return_object() { return {std::coroutine_handle<promise_type>::from_promise(*this)}; }
    std::suspend_never initial_suspend() noexcept { return {}; }
    std::suspend_always final_suspend() noexcept { return {}; }
    void return_void() noexcept {}
    void unhandled_exception() noexcept { std::terminate(); }
  };
  std::coroutine_handle<promise_type> h;
};

static ParkedTask w7a_coro(OtelCtx26 ctx, int64_t* ok_cnt) {
  co_await std::suspend_always{};
  if (ctx.valid && (ctx.tid_hi | ctx.tid_lo) != 0 && ctx.span_id != 0) {
    (*ok_cnt) += 1;
  }
}

static int cmd_w7a(int argc, char** argv) {
  int64_t n = (argc > 2) ? std::strtoll(argv[2], nullptr, 10) : 100000LL;
  OtelCtx26 root{};
  root.tid_hi = 0x4bf92f3577b34da6ULL;
  root.tid_lo = 0xa3ce929d0e0e4736ULL;
  root.span_id = 0x00f067aa0ba902b7ULL;
  root.flags = 1;
  root.remote = 1;
  root.valid = true;

  int64_t rss_before = read_vm_rss_kib();
  int64_t ok_cnt = 0;
  std::vector<ParkedTask> tasks;
  tasks.reserve(static_cast<size_t>(n));
  for (int64_t i = 0; i < n; ++i) {
    tasks.push_back(w7a_coro(root, &ok_cnt));
  }
  int64_t rss_parked = read_vm_rss_kib();

  int64_t t0 = mono_ns();
  for (auto& t : tasks) t.h.resume();
  int64_t t1 = mono_ns();
  for (auto& t : tasks) t.h.destroy();
  int64_t dt = (t1 > t0) ? (t1 - t0) : 1;
  int64_t delta = (rss_parked > rss_before) ? (rss_parked - rss_before) : 0;
  std::printf("RESULT workload=w7a actors=%lld ok_ctx=%lld rss_before_kib=%lld rss_parked_kib=%lld rss_delta_kib=%lld wake_elapsed_ns=%lld scope_oom_drops=0 overflow_spans=0\n",
              static_cast<long long>(n), static_cast<long long>(ok_cnt),
              static_cast<long long>(rss_before), static_cast<long long>(rss_parked),
              static_cast<long long>(delta), static_cast<long long>(dt));
  return 0;
}

static ParkedTask w7b_coro(SpscShard* shard, int64_t idx, int64_t* ok_cnt) {
  OtelFrame192 fr{};
  fr.start_ns = mono_ns();
  fr.span_kind = 1;
  fr.sampled = 1;
  fr.name_len = 8;
  std::memcpy(fr.name_buf, "w7b.open", 8);
  uint64_t tid_hi = 0x4bf92f3577b34da6ULL;
  uint64_t tid_lo = 0xa3ce929d0e0e0001ULL + static_cast<uint64_t>(idx);
  uint64_t sid = 0x00f067aa00000001ULL + static_cast<uint64_t>(idx);

  co_await std::suspend_always{};

  int64_t end_ns = mono_ns();
  RawSpanRecord128 rec{};
  rec.tid_hi = tid_hi;
  rec.tid_lo = tid_lo;
  rec.span_id = sid;
  rec.start_ns = fr.start_ns;
  rec.end_ns = end_ns >= fr.start_ns ? end_ns : fr.start_ns;
  rec.flags_u32 = 1U | (1U << 16);
  rec.name_len = fr.name_len;
  std::memcpy(rec.inline_payload, fr.name_buf, fr.name_len);
  shard->push(rec);
  (*ok_cnt) += 1;
}

static int cmd_w7b(int argc, char** argv) {
  int64_t n = (argc > 2) ? std::strtoll(argv[2], nullptr, 10) : 10000LL;
  SpscShard shard(16384);
  int64_t rss_before = read_vm_rss_kib();
  int64_t ok_cnt = 0;
  std::vector<ParkedTask> tasks;
  tasks.reserve(static_cast<size_t>(n));
  for (int64_t i = 0; i < n; ++i) {
    tasks.push_back(w7b_coro(&shard, i, &ok_cnt));
  }
  int64_t rss_parked = read_vm_rss_kib();

  int64_t t0 = mono_ns();
  for (auto& t : tasks) t.h.resume();
  int64_t t1 = mono_ns();
  for (auto& t : tasks) t.h.destroy();

  std::vector<std::string> batch;
  uint64_t drained = 0;
  while (size_t k = shard.drain_owned(batch, 128)) drained += k;
  int64_t dt = (t1 > t0) ? (t1 - t0) : 1;
  int64_t delta = (rss_parked > rss_before) ? (rss_parked - rss_before) : 0;
  std::printf("RESULT workload=w7b actors=%lld ok_resumed=%lld recorded_spans=%llu ring_dropped=%llu rss_before_kib=%lld rss_parked_kib=%lld rss_delta_kib=%lld resume_elapsed_ns=%lld scope_oom_drops=0 overflow_spans=0\n",
              static_cast<long long>(n), static_cast<long long>(ok_cnt),
              static_cast<unsigned long long>(drained),
              static_cast<unsigned long long>(shard.dropped.load()),
              static_cast<long long>(rss_before), static_cast<long long>(rss_parked),
              static_cast<long long>(delta), static_cast<long long>(dt));
  return 0;
}

#endif

int main(int argc, char** argv) {
  if (argc < 2) {
    std::fprintf(stderr, "Usage: baseline_cpp <w1|w2a|w2b|w3a_1t|w3a_8t|w3b_sat|w4|w5|w6_server|w7a|w7b> [args]\n");
    return 2;
  }
  std::string cmd = argv[1];
  if (cmd == "w1") return cmd_w1(argc, argv);
#if !defined(OTEL_UNINST) && !defined(OTEL_DISABLED)
  if (cmd == "w2a") return cmd_w2a(argc, argv);
  if (cmd == "w2b") return cmd_w2b(argc, argv);
  if (cmd == "w3a_1t") return cmd_w3a("w3a_1t", 1, (argc > 2) ? std::strtoll(argv[2], nullptr, 10) : 1000000LL, (argc > 3) ? std::strtoll(argv[3], nullptr, 10) : 0LL);
  if (cmd == "w3a_8t") return cmd_w3a("w3a_8t", 8, (argc > 2) ? std::strtoll(argv[2], nullptr, 10) : 1000000LL, (argc > 3) ? std::strtoll(argv[3], nullptr, 10) : 0LL);
  if (cmd == "w3b_sat") return cmd_w3b_sat(argc, argv);
  if (cmd == "w4") return cmd_w4(argc, argv);
  if (cmd == "w5") return cmd_w5(argc, argv);
  if (cmd == "w6_server") return cmd_w6_server(argc, argv);
  if (cmd == "w7a") return cmd_w7a(argc, argv);
  if (cmd == "w7b") return cmd_w7b(argc, argv);
#endif
  std::fprintf(stderr, "Unknown command: %s\n", cmd.c_str());
  return 2;
}

// bench/otel/w6_loadgen.cpp -- Shared high-speed HTTP/1.1 keep-alive + W3C traceparent load generator
// Drives Alien ACR HTTP, C++ POSIX HTTP/1.1, and Go net/http servers with identical loopback traffic.
// Usage: w6_loadgen <port> <expect_tp:0|1> [clients=16] [reqs_per_client=2500] [warmup=200]

#include <arpa/inet.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <sys/socket.h>
#include <unistd.h>

#include <algorithm>
#include <atomic>
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <thread>
#include <vector>

static bool send_all(int fd, const char* buf, size_t n) {
  size_t off = 0;
  while (off < n) {
    ssize_t w = ::send(fd, buf + off, n - off, MSG_NOSIGNAL);
    if (w <= 0) return false;
    off += static_cast<size_t>(w);
  }
  return true;
}

static bool read_http_response(int fd, std::string& buf, size_t& consumed,
                               int& status_code, std::string& out_tp, size_t& body_len) {
  out_tp.clear();
  status_code = 0;
  body_len = 0;
  char tmp[4096];
  size_t hdr_end = std::string::npos;
  while ((hdr_end = buf.find("\r\n\r\n", consumed)) == std::string::npos) {
    ssize_t r = ::recv(fd, tmp, sizeof(tmp), 0);
    if (r <= 0) return false;
    buf.append(tmp, static_cast<size_t>(r));
  }
  size_t pos = consumed;
  // Parse status line: HTTP/1.1 200 OK
  size_t sp1 = buf.find(' ', pos);
  if (sp1 == std::string::npos || sp1 >= hdr_end) return false;
  status_code = std::atoi(buf.c_str() + sp1 + 1);
  size_t line = buf.find("\r\n", pos);
  if (line == std::string::npos) return false;
  pos = line + 2;
  size_t content_len = 0;
  while (pos < hdr_end) {
    size_t nl = buf.find("\r\n", pos);
    if (nl == std::string::npos || nl > hdr_end) break;
    size_t colon = buf.find(':', pos);
    if (colon != std::string::npos && colon < nl) {
      size_t klen = colon - pos;
      size_t vstart = colon + 1;
      while (vstart < nl && (buf[vstart] == ' ' || buf[vstart] == '\t')) ++vstart;
      size_t vend = nl;
      while (vend > vstart && (buf[vend - 1] == ' ' || buf[vend - 1] == '\t')) --vend;
      if (klen == 14 && strncasecmp(buf.data() + pos, "content-length", 14) == 0) {
        content_len = static_cast<size_t>(std::strtoull(buf.c_str() + vstart, nullptr, 10));
      } else if (klen == 11 && strncasecmp(buf.data() + pos, "traceparent", 11) == 0) {
        out_tp.assign(buf.data() + vstart, vend - vstart);
      }
    }
    pos = nl + 2;
  }
  size_t body_start = hdr_end + 4;
  size_t total_need = body_start + content_len;
  while (buf.size() < total_need) {
    ssize_t r = ::recv(fd, tmp, sizeof(tmp), 0);
    if (r <= 0) return false;
    buf.append(tmp, static_cast<size_t>(r));
  }
  body_len = content_len;
  consumed = total_need;
  if (consumed == buf.size()) {
    buf.clear();
    consumed = 0;
  } else if (consumed > 4096) {
    buf.erase(0, consumed);
    consumed = 0;
  }
  return true;
}

static int connect_loopback(int port) {
  sockaddr_in addr{};
  addr.sin_family = AF_INET;
  addr.sin_port = htons(static_cast<uint16_t>(port));
  addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
  for (int attempt = 0; attempt < 50; ++attempt) {
    int fd = ::socket(AF_INET, SOCK_STREAM, 0);
    if (fd < 0) return -1;
    int one = 1;
    ::setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &one, sizeof(one));
    if (::connect(fd, reinterpret_cast<sockaddr*>(&addr), sizeof(addr)) == 0) {
      return fd;
    }
    ::close(fd);
    std::this_thread::sleep_for(std::chrono::milliseconds(10));
  }
  return -1;
}

int main(int argc, char** argv) {
  if (argc < 3) {
    std::fprintf(stderr, "Usage: w6_loadgen <port> <expect_tp:0|1> [clients=16] [reqs=2500] [warmup=200]\n");
    return 2;
  }
  int port = std::atoi(argv[1]);
  bool expect_tp = std::atoi(argv[2]) != 0;
  int clients = (argc > 3) ? std::atoi(argv[3]) : 16;
  int reqs_per_client = (argc > 4) ? std::atoi(argv[4]) : 2500;
  int warmup_per_client = (argc > 5) ? std::atoi(argv[5]) : 200;

  std::vector<int> fds(clients, -1);
  for (int i = 0; i < clients; ++i) {
    fds[i] = connect_loopback(port);
    if (fds[i] < 0) {
      std::fprintf(stderr, "w6_loadgen: connect failed for client %d\n", i);
      return 1;
    }
  }

  std::atomic<int> ready{0};
  std::atomic<bool> go{false};
  std::atomic<int> errors{0};
  std::vector<std::vector<int64_t>> all_lats(clients);
  std::vector<std::thread> threads;
  threads.reserve(clients);

  for (int c = 0; c < clients; ++c) {
    threads.emplace_back([&, c]() {
      int fd = fds[c];
      int total = warmup_per_client + reqs_per_client;
      std::vector<std::string> wires;
      std::vector<std::string> tids;
      std::vector<std::string> sids;
      wires.reserve(total);
      tids.reserve(total);
      sids.reserve(total);
      char hdrbuf[256];
      for (int r = 0; r < total; ++r) {
        uint64_t hi = 0x4bf92f3577b34da6ULL ^ (static_cast<uint64_t>(c + 1) << 32);
        uint64_t lo = (static_cast<uint64_t>(c) << 40) + static_cast<uint64_t>(r + 1) * 0x9e3779b97f4a7c15ULL;
        if (lo == 0) lo = 1;
        uint64_t sid = 0x00f067aa0ba90001ULL + static_cast<uint64_t>(c) * 100000ULL + static_cast<uint64_t>(r);
        char tid_hex[33], sid_hex[17];
        std::snprintf(tid_hex, sizeof(tid_hex), "%016llx%016llx",
                      static_cast<unsigned long long>(hi), static_cast<unsigned long long>(lo));
        std::snprintf(sid_hex, sizeof(sid_hex), "%016llx", static_cast<unsigned long long>(sid));
        tids.emplace_back(tid_hex, 32);
        sids.emplace_back(sid_hex, 16);
        int n = std::snprintf(
            hdrbuf, sizeof(hdrbuf),
            "GET /bench HTTP/1.1\r\nHost: 127.0.0.1:%d\r\ntraceparent: 00-%s-%s-00\r\ntracestate: vendor=abc,congo=t61rcWkgMzE\r\nConnection: keep-alive\r\n\r\n",
            port, tid_hex, sid_hex);
        wires.emplace_back(hdrbuf, static_cast<size_t>(n));
      }

      std::string rbuf;
      rbuf.reserve(4096);
      size_t consumed = 0;
      int status = 0;
      std::string out_tp;
      size_t blen = 0;

      // Warmup before barrier
      for (int r = 0; r < warmup_per_client; ++r) {
        if (!send_all(fd, wires[r].data(), wires[r].size()) ||
            !read_http_response(fd, rbuf, consumed, status, out_tp, blen) || status != 200) {
          errors.fetch_add(1, std::memory_order_relaxed);
          break;
        }
      }

      all_lats[c].resize(reqs_per_client);
      ready.fetch_add(1, std::memory_order_release);
      while (!go.load(std::memory_order_acquire)) {
        std::this_thread::yield();
      }

      for (int r = 0; r < reqs_per_client; ++r) {
        int idx = warmup_per_client + r;
        auto t0 = std::chrono::steady_clock::now();
        bool ok = send_all(fd, wires[idx].data(), wires[idx].size()) &&
                  read_http_response(fd, rbuf, consumed, status, out_tp, blen) &&
                  status == 200 && blen > 0;
        auto t1 = std::chrono::steady_clock::now();
        if (ok && expect_tp) {
          if (out_tp.size() != 55 || out_tp.compare(3, 32, tids[idx]) != 0 ||
              out_tp.compare(36, 16, sids[idx]) == 0) {
            ok = false;
          }
        }
        if (!ok) {
          errors.fetch_add(1, std::memory_order_relaxed);
          break;
        }
        all_lats[c][r] = std::chrono::duration_cast<std::chrono::nanoseconds>(t1 - t0).count();
      }
      ::close(fd);
    });
  }

  while (ready.load(std::memory_order_acquire) < clients) {
    std::this_thread::yield();
  }
  auto t_start = std::chrono::steady_clock::now();
  go.store(true, std::memory_order_release);
  for (auto& th : threads) th.join();
  auto t_end = std::chrono::steady_clock::now();

  if (errors.load() != 0) {
    std::fprintf(stderr, "w6_loadgen FAIL: %d errors\n", errors.load());
    return 1;
  }

  int64_t total_ns = std::chrono::duration_cast<std::chrono::nanoseconds>(t_end - t_start).count();
  if (total_ns <= 0) total_ns = 1;
  int64_t total_reqs = static_cast<int64_t>(clients) * reqs_per_client;
  std::vector<int64_t> flat;
  flat.reserve(static_cast<size_t>(total_reqs));
  for (const auto& v : all_lats) flat.insert(flat.end(), v.begin(), v.end());
  std::sort(flat.begin(), flat.end());
  int64_t p50_ns = flat[flat.size() / 2];
  int64_t p99_ns = flat[(flat.size() * 99) / 100];
  double rps = static_cast<double>(total_reqs) * 1e9 / static_cast<double>(total_ns);
  std::printf("RESULT workload=w6_loadgen reqs=%lld elapsed_ns=%lld rps=%.2f p50_us=%.2f p99_us=%.2f\n",
              static_cast<long long>(total_reqs),
              static_cast<long long>(total_ns),
              rps,
              static_cast<double>(p50_ns) / 1000.0,
              static_cast<double>(p99_ns) / 1000.0);
  return 0;
}

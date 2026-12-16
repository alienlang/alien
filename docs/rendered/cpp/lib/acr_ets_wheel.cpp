// [Alien pure view (cpp) | 51 fns, 0 structs | 0 effectful]

#include <any>
#include <cstddef>
#include <cstdint>
#include <functional>
#include <memory>
#include <optional>
#include <stdexcept>
#include <string>
#include <string_view>
#include <tuple>
#include <type_traits>
#include <unordered_map>
#include <utility>
#include <variant>
#include <vector>

// Alien C++20 lightweight runtime declarations
struct AlVal {
  enum class Kind : uint8_t { Nil, Bool, Int, F64, Str, Sym, Other } kind = Kind::Nil;
  int64_t iv = 0;
  double fv = 0.0;
  std::string sv{};
  std::any ov{};
  AlVal() = default;
  AlVal(std::nullptr_t) : kind(Kind::Nil) {}
  AlVal(bool b) : kind(b ? Kind::Bool : Kind::Nil), iv(b ? 1 : 0) {}
  template <typename T, std::enable_if_t<std::is_integral_v<std::decay_t<T>> && !std::is_same_v<std::decay_t<T>, bool>, int> = 0>
  AlVal(T x) : kind(Kind::Int), iv(static_cast<int64_t>(x)) {}
  template <typename T, std::enable_if_t<std::is_floating_point_v<std::decay_t<T>>, int> = 0>
  AlVal(T x) : kind(Kind::F64), fv(static_cast<double>(x)) {}
  AlVal(std::string s) : kind(Kind::Str), sv(std::move(s)) {}
  AlVal(const char* s) : kind(s ? Kind::Str : Kind::Nil), sv(s ? s : "") {}
  AlVal(const AlVal&) = default;
  AlVal(AlVal&&) = default;
  AlVal& operator=(const AlVal&) = default;
  AlVal& operator=(AlVal&&) = default;
  template <typename T, std::enable_if_t<
    !std::is_same_v<std::decay_t<T>, AlVal> &&
    !std::is_same_v<std::decay_t<T>, std::nullptr_t> &&
    !std::is_same_v<std::decay_t<T>, bool> &&
    !std::is_integral_v<std::decay_t<T>> &&
    !std::is_floating_point_v<std::decay_t<T>> &&
    !std::is_same_v<std::decay_t<T>, std::string> &&
    !std::is_same_v<std::decay_t<T>, const char*> &&
    !std::is_same_v<std::decay_t<T>, char*>, int> = 0>
  AlVal(T&& x) : kind(Kind::Other) {
    if constexpr (requires { x.name; requires std::is_same_v<std::decay_t<decltype(x.name)>, std::string>; }) {
      kind = Kind::Sym; sv = x.name;
    } else if constexpr (requires { x.has_value(); *x; }) {
      if (x.has_value()) *this = AlVal(*x);
      else kind = Kind::Nil;
    } else if constexpr (std::is_copy_constructible_v<std::decay_t<T>>) { ov = std::forward<T>(x); }
    else { (void)x; }
  }
  bool is_null() const { return kind == Kind::Nil; }
  bool is_int() const { return kind == Kind::Int; }
  bool is_f64() const { return kind == Kind::F64; }
  bool is_str() const { return kind == Kind::Str; }
  bool is_sym() const { return kind == Kind::Sym; }
  explicit operator bool() const { return !is_null(); }
  operator int64_t() const { return kind == Kind::Int ? iv : (kind == Kind::F64 ? static_cast<int64_t>(fv) : 0); }
  explicit operator double() const { return kind == Kind::F64 ? fv : (kind == Kind::Int ? static_cast<double>(iv) : 0.0); }
  operator std::string() const { return sv; }
  template <typename T> operator std::vector<T>() const { if (const auto* p = std::any_cast<std::vector<T>>(&ov)) return *p; return {}; }
  template <typename K, typename V> operator std::unordered_map<K, V>() const { if (const auto* p = std::any_cast<std::unordered_map<K, V>>(&ov)) return *p; return {}; }
  template <typename A, typename B> operator std::pair<A, B>() const { if (const auto* p = std::any_cast<std::pair<A, B>>(&ov)) return *p; return {}; }
  template <typename... Ts> operator std::tuple<Ts...>() const { if (const auto* p = std::any_cast<std::tuple<Ts...>>(&ov)) return *p; return {}; }
  template <typename T> const T* try_as() const { return std::any_cast<T>(&ov); }
  template <typename... Args> AlVal operator()(Args&&...) const { return {}; }
  AlVal operator-() const {
    if (kind == Kind::Int) return AlVal(static_cast<int64_t>(0ULL - static_cast<uint64_t>(iv)));
    if (kind == Kind::F64) return AlVal(-fv);
    return {};
  }
  AlVal operator~() const { return kind == Kind::Int ? AlVal(~iv) : AlVal{}; }
  bool operator!() const { return is_null(); }
  template <typename T> static constexpr bool is_mix_v = std::is_arithmetic_v<std::decay_t<T>> || std::is_same_v<std::decay_t<T>, std::nullptr_t> || std::is_same_v<std::decay_t<T>, std::string> || std::is_same_v<std::decay_t<T>, const char*>;
  template <typename A, typename B> static constexpr bool is_mixed_pair_v = (std::is_same_v<std::decay_t<A>, AlVal> && is_mix_v<B>) || (is_mix_v<A> && std::is_same_v<std::decay_t<B>, AlVal>);
  friend AlVal operator+(const AlVal& a, const AlVal& b) {
    if (a.kind == Kind::Int && b.kind == Kind::Int) return AlVal(static_cast<int64_t>(static_cast<uint64_t>(a.iv) + static_cast<uint64_t>(b.iv)));
    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv + b.fv);
    if ((a.kind == Kind::Int && b.kind == Kind::F64) || (a.kind == Kind::F64 && b.kind == Kind::Int)) throw std::domain_error("Alien arithmetic: cannot mix int and f64 (Alien raises a type error)");
    return {};
  }
  friend AlVal operator-(const AlVal& a, const AlVal& b) {
    if (a.kind == Kind::Int && b.kind == Kind::Int) return AlVal(static_cast<int64_t>(static_cast<uint64_t>(a.iv) - static_cast<uint64_t>(b.iv)));
    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv - b.fv);
    if ((a.kind == Kind::Int && b.kind == Kind::F64) || (a.kind == Kind::F64 && b.kind == Kind::Int)) throw std::domain_error("Alien arithmetic: cannot mix int and f64 (Alien raises a type error)");
    return {};
  }
  friend AlVal operator*(const AlVal& a, const AlVal& b) {
    if (a.kind == Kind::Int && b.kind == Kind::Int) return AlVal(static_cast<int64_t>(static_cast<uint64_t>(a.iv) * static_cast<uint64_t>(b.iv)));
    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv * b.fv);
    if ((a.kind == Kind::Int && b.kind == Kind::F64) || (a.kind == Kind::F64 && b.kind == Kind::Int)) throw std::domain_error("Alien arithmetic: cannot mix int and f64 (Alien raises a type error)");
    return {};
  }
  friend AlVal operator/(const AlVal& a, const AlVal& b) {
    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv / b.fv);
    return {};
  }
  friend AlVal operator%(const AlVal&, const AlVal&) { return {}; }
  friend AlVal operator<<(const AlVal&, const AlVal&) { return {}; }
  friend AlVal operator>>(const AlVal&, const AlVal&) { return {}; }
  friend AlVal operator&(const AlVal& a, const AlVal& b) { return (a.kind == Kind::Int && b.kind == Kind::Int) ? AlVal(a.iv & b.iv) : AlVal{}; }
  friend AlVal operator|(const AlVal& a, const AlVal& b) { return (a.kind == Kind::Int && b.kind == Kind::Int) ? AlVal(a.iv | b.iv) : AlVal{}; }
  friend AlVal operator^(const AlVal& a, const AlVal& b) { return (a.kind == Kind::Int && b.kind == Kind::Int) ? AlVal(a.iv ^ b.iv) : AlVal{}; }
  friend bool operator==(const AlVal& a, const AlVal& b) {
    if (a.kind != b.kind) return false;
    switch (a.kind) {
      case Kind::Nil: return true;
      case Kind::Bool:
      case Kind::Int: return a.iv == b.iv;
      case Kind::F64: return a.fv == b.fv;
      case Kind::Str:
      case Kind::Sym: return a.sv == b.sv;
      default: return false;
    }
  }
  friend bool operator<(const AlVal& a, const AlVal& b) {
    if (a.kind == Kind::Int && b.kind == Kind::Int) return a.iv < b.iv;
    if (a.kind == Kind::F64 && b.kind == Kind::F64) return a.fv < b.fv;
    return false;
  }
  friend bool operator<=(const AlVal& a, const AlVal& b) {
    if (a.kind == Kind::Int && b.kind == Kind::Int) return a.iv <= b.iv;
    if (a.kind == Kind::F64 && b.kind == Kind::F64) return a.fv <= b.fv;
    return false;
  }
  friend bool operator>(const AlVal& a, const AlVal& b) { return b < a; }
  friend bool operator>=(const AlVal& a, const AlVal& b) { return b <= a; }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator+(const A& a, const B& b) { return AlVal(a) + AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator-(const A& a, const B& b) { return AlVal(a) - AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator*(const A& a, const B& b) { return AlVal(a) * AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator/(const A& a, const B& b) { return AlVal(a) / AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator%(const A& a, const B& b) { return AlVal(a) % AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator&(const A& a, const B& b) { return AlVal(a) & AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator|(const A& a, const B& b) { return AlVal(a) | AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator^(const A& a, const B& b) { return AlVal(a) ^ AlVal(b); }
  template <typename A, typename B, std::enable_if_t<std::is_same_v<std::decay_t<A>, AlVal> && is_mix_v<B>, int> = 0> friend bool operator==(const A& a, const B& b) { return a == AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator<(const A& a, const B& b) { return AlVal(a) < AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator<=(const A& a, const B& b) { return AlVal(a) <= AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator>(const A& a, const B& b) { return AlVal(b) < AlVal(a); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator>=(const A& a, const B& b) { return AlVal(b) <= AlVal(a); }
};
template <> struct std::hash<AlVal> {
  std::size_t operator()(const AlVal& v) const noexcept {
    return std::hash<int64_t>{}(v.iv) ^ std::hash<std::string>{}(v.sv);
  }
};

template <typename T> inline bool al_is_null(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_same_v<D, std::nullptr_t>) { (void)x; return true; }
  else if constexpr (std::is_same_v<D, bool>) return !x;
  else if constexpr (requires { x.is_null(); }) return x.is_null();
  else if constexpr (requires { x.has_value(); *x; }) return !x.has_value() || al_is_null(*x);
  else if constexpr (requires { x.has_value(); }) return !x.has_value();
  else if constexpr (std::is_pointer_v<std::remove_cv_t<std::remove_reference_t<T>>>) return x == nullptr;
  else { (void)x; return false; }
}
template <typename T> inline bool al_truthy(const T& x) { return !al_is_null(x); }
template <typename F1, typename F2> inline auto al_if(bool c, F1&& a, F2&& b) {
  using R1 = std::decay_t<std::invoke_result_t<F1>>;
  using R2 = std::decay_t<std::invoke_result_t<F2>>;
  if constexpr (std::is_same_v<R1, R2>) {
    return c ? a() : b();
  } else if constexpr ((std::is_same_v<R1, std::string> && !std::is_same_v<R2, std::nullptr_t> && std::is_convertible_v<R2, std::string_view>) ||
                       (std::is_same_v<R2, std::string> && !std::is_same_v<R1, std::nullptr_t> && std::is_convertible_v<R1, std::string_view>)) {
    return c ? std::string(a()) : std::string(b());
  } else if constexpr (std::is_integral_v<R1> && !std::is_same_v<R1, bool> &&
                       std::is_integral_v<R2> && !std::is_same_v<R2, bool>) {
    return c ? static_cast<int64_t>(a()) : static_cast<int64_t>(b());
  } else {
    return c ? AlVal(a()) : AlVal(b());
  }
}
inline int64_t al_fx_wrap(uint64_t u) { return static_cast<int64_t>(u << 3) >> 3; }
template <typename A, typename B> inline auto al_shl(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) << (static_cast<uint64_t>(static_cast<int64_t>(b)) & 63ULL));
  } else { (void)a; (void)b; return AlVal{}; }
}
template <typename A, typename B> inline auto al_shr(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a))) >> (static_cast<uint64_t>(static_cast<int64_t>(b)) & 63ULL);
  } else { (void)a; (void)b; return AlVal{}; }
}
template <typename A, typename B> inline auto al_fx_add(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) + static_cast<uint64_t>(static_cast<int64_t>(b)));
  } else { return AlVal(a) + AlVal(b); }
}
template <typename A, typename B> inline auto al_fx_sub(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) - static_cast<uint64_t>(static_cast<int64_t>(b)));
  } else { return AlVal(a) - AlVal(b); }
}
template <typename A, typename B> inline auto al_fx_mul(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) * static_cast<uint64_t>(static_cast<int64_t>(b)));
  } else { return AlVal(a) * AlVal(b); }
}
template <typename T> inline int64_t al_int(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) return static_cast<int64_t>(x);
  else if constexpr (std::is_floating_point_v<D>) return static_cast<int64_t>(x);
  else if constexpr (std::is_same_v<D, std::string>) return x.empty() ? int64_t{0} : static_cast<int64_t>(std::stoll(x));
  else if constexpr (std::is_same_v<D, AlVal>) return x.is_str() ? (x.sv.empty() ? int64_t{0} : static_cast<int64_t>(std::stoll(x.sv))) : static_cast<int64_t>(x);
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_int(*x) : 0;
  else { (void)x; return 0; }
}
template <typename T> inline double al_f64(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_arithmetic_v<D> && !std::is_same_v<D, bool>) return static_cast<double>(x);
  else if constexpr (std::is_same_v<D, AlVal>) return static_cast<double>(x);
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_f64(*x) : 0.0;
  else { (void)x; return 0.0; }
}
template <typename T> inline std::string al_str(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_same_v<D, std::string>) return x;
  else if constexpr (std::is_array_v<std::remove_reference_t<T>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<T>>>, char>) return std::string(x);
  else if constexpr (std::is_same_v<D, const char*> || std::is_same_v<D, char*>) return x ? std::string(x) : std::string{};
  else if constexpr (std::is_same_v<D, std::string_view>) return std::string(x);
  else if constexpr (std::is_same_v<D, bool>) return x ? "t" : "nil";
  else if constexpr (std::is_integral_v<D>) return std::to_string(static_cast<int64_t>(x));
  else if constexpr (std::is_floating_point_v<D>) return std::to_string(static_cast<double>(x));
  else if constexpr (requires { x.name; requires std::is_same_v<std::decay_t<decltype(x.name)>, std::string>; }) return x.name;
  else if constexpr (std::is_same_v<D, AlVal>) return x.is_int() ? std::to_string(x.iv) : (x.is_f64() ? std::to_string(x.fv) : (x.kind == AlVal::Kind::Bool ? std::string("t") : (x.is_null() ? std::string("nil") : x.sv)));
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_str(*x) : std::string("nil");
  else { (void)x; return {}; }
}
template <typename C, typename I> inline auto al_at(const C& c, const I& idx) {
  using D = std::decay_t<C>;
  const int64_t raw = al_int(idx);
  if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, std::string_view>) {
    const int64_t n = static_cast<int64_t>(c.size());
    const int64_t k = raw < 0 ? raw + n : raw;
    if (k < 0 || k >= n) throw std::out_of_range("al_at");
    return static_cast<int64_t>(static_cast<unsigned char>(c[static_cast<std::size_t>(k)]));
  } else if constexpr (requires { c.size(); c[std::size_t{0}]; typename D::value_type; }) {
    const int64_t n = static_cast<int64_t>(c.size());
    const int64_t k = raw < 0 ? raw + n : raw;
    if (k < 0 || k >= n) throw std::out_of_range("al_at");
    return c[static_cast<std::size_t>(k)];
  } else { (void)c; (void)raw; return AlVal{}; }
}
template <typename C, typename I> inline auto al_vec_ref(const C& c, const I& i) { return al_at(c, i); }
inline std::vector<int64_t> al_i64_vec_make(int64_t n, int64_t v) { return std::vector<int64_t>(static_cast<std::size_t>(n > 0 ? n : 0), v); }
template <typename C, typename I, typename V> inline C al_vec_set(C c, const I& idx, const V& v) {
  if constexpr (requires { c.size(); c[std::size_t{0}]; typename C::value_type; }) {
    using E = typename C::value_type;
    const int64_t k = al_int(idx);
    if (k >= 0 && k < static_cast<int64_t>(c.size())) {
      if constexpr (std::is_integral_v<E> && !std::is_same_v<E, bool>) c[static_cast<std::size_t>(k)] = static_cast<E>(al_int(v));
      else if constexpr (std::is_floating_point_v<E>) c[static_cast<std::size_t>(k)] = static_cast<E>(al_f64(v));
      else c[static_cast<std::size_t>(k)] = static_cast<E>(v);
    }
  } else { (void)idx; (void)v; }
  return c;
}

namespace acr_ets_wheel {

// export: wheel-new, wheel-cur, wheel-live, wheel-ret0, wheel-ret1, wheel-exp-cnt, wheel-exp-head, wheel-can-alloc-p, wheel-node-exp, wheel-node-ht, wheel-set-ht, wheel-schedule, wheel-cancel, wheel-advance, wheel-pop-expired

/// Arena header offset: current monotonic tick cursor.
// local
[[nodiscard]] int64_t w_off_cur() {
  return int64_t{0};
}

/// Arena header offset: active scheduled TTL node count.
// local
[[nodiscard]] int64_t w_off_live() {
  return int64_t{1};
}

/// Arena header offset: allocated node pool capacity.
// local
[[nodiscard]] int64_t w_off_pcap() {
  return int64_t{2};
}

/// Arena header offset: bump high-water mark of pool nodes.
// local
[[nodiscard]] int64_t w_off_plen() {
  return int64_t{3};
}

/// Arena header offset: freelist head node id (-1 if empty).
// local
[[nodiscard]] int64_t w_off_free() {
  return int64_t{4};
}

/// Arena header offset: Level 0 occupancy bitmap (Levels 0..4 occupy 5..9).
// local
[[nodiscard]] int64_t w_off_bm0() {
  return int64_t{5};
}

/// Arena header offset: scratch return slot 0.
// local
[[nodiscard]] int64_t w_off_ret0() {
  return int64_t{10};
}

/// Arena header offset: scratch return slot 1.
// local
[[nodiscard]] int64_t w_off_ret1() {
  return int64_t{11};
}

/// Arena header offset: head of pending expired node list (-1 if empty).
// local
[[nodiscard]] int64_t w_off_exp_head() {
  return int64_t{12};
}

/// Arena header offset: count of nodes waiting on the expired list.
// local
[[nodiscard]] int64_t w_off_exp_cnt() {
  return int64_t{13};
}

/// Arena offset: start of the 161 bucket head pointers (5*32 + 1 overflow).
// local
[[nodiscard]] int64_t w_off_buckets() {
  return int64_t{16};
}

/// Arena offset: start of the 4-word-per-node pool.
// local
[[nodiscard]] int64_t w_off_pool() {
  return int64_t{177};
}

/// Bucket index for overflow entries (>= 2^25 ticks ahead).
// local
[[nodiscard]] int64_t w_bkt_ovf() {
  return int64_t{160};
}

/// Sentinel bucket id marking a node queued on the expired list.
// local
[[nodiscard]] int64_t w_bkt_exp() {
  return int64_t{254};
}

/// Sentinel bucket id marking a detached or free node.
// local
[[nodiscard]] int64_t w_bkt_none() {
  return int64_t{255};
}

/// Hard maximum pool node count per wheel (177 + 4*4194304 <= 33554432).
// local
[[nodiscard]] int64_t w_max_pcap() {
  return int64_t{4194304};
}

/// Round n up to a power of two in [16, w-max-pcap].
// local
[[nodiscard]] int64_t next_pow2(int64_t n, int64_t p) {
  if ((p >= n) || (p >= w_max_pcap())) {
    return p;
  } else if (n >= w_max_pcap()) {
    return w_max_pcap();
  } else {
    return al_shl(int64_t{1}, al_fx_sub(int64_t{64}, i64_clz(al_fx_sub(n, int64_t{1}))));
  }
}

/// Initialize all 161 bucket heads to -1 (empty).
// local
// !unique: w: !i64-vec, -> !i64-vec
[[nodiscard]] std::vector<int64_t> init_buckets(std::vector<int64_t> w, int64_t i) {
  if (i >= int64_t{161}) {
    return w;
  } else {
    return init_buckets(
      al_vec_set(w, al_fx_add(w_off_buckets(), i), int64_t{-1}),
      al_fx_add(i, int64_t{1})
    );
  }
}

/// Create a fresh timing wheel at start-tick with initial pool capacity init-cap.
// !unique: -> !i64-vec
[[nodiscard]] std::vector<int64_t> wheel_new(int64_t start_tick, int64_t init_cap) {
  const auto pcap = next_pow2(((init_cap < int64_t{16}) ? int64_t{16} : init_cap), int64_t{16});
  const std::vector<int64_t> w0 = al_i64_vec_make(al_fx_add(w_off_pool(), al_shl(pcap, int64_t{2})), int64_t{0}); // !unique
  const std::vector<int64_t> w1 = al_vec_set(al_vec_set(al_vec_set(w0, w_off_cur(), start_tick), w_off_pcap(), pcap), w_off_free(), int64_t{-1}); // !unique
  const std::vector<int64_t> w2 = al_vec_set(w1, w_off_exp_head(), int64_t{-1}); // !unique
  return init_buckets(w2, int64_t{0});
}

/// Return the wheel's current tick cursor.
[[nodiscard]] int64_t wheel_cur(const std::vector<int64_t>& w) {
  return al_vec_ref(w, w_off_cur());
}

/// Return the count of active scheduled TTL nodes.
[[nodiscard]] int64_t wheel_live(const std::vector<int64_t>& w) {
  return al_vec_ref(w, w_off_live());
}

/// Read scratch return slot 0 (allocated node id or popped ht-slot).
[[nodiscard]] int64_t wheel_ret0(const std::vector<int64_t>& w) {
  return al_vec_ref(w, w_off_ret0());
}

/// Read scratch return slot 1 (popped node id or metadata).
[[nodiscard]] int64_t wheel_ret1(const std::vector<int64_t>& w) {
  return al_vec_ref(w, w_off_ret1());
}

/// Return the number of due nodes waiting on the expired list.
[[nodiscard]] int64_t wheel_exp_cnt(const std::vector<int64_t>& w) {
  return al_vec_ref(w, w_off_exp_cnt());
}

/// Return the head node id of the pending expired list (-1 if empty).
[[nodiscard]] int64_t wheel_exp_head(const std::vector<int64_t>& w) {
  return al_vec_ref(w, w_off_exp_head());
}

/// True iff allocating one new wheel node will succeed without hitting the 4,194,304-node cap.
[[nodiscard]] bool wheel_can_alloc_p(const std::vector<int64_t>& w) {
  return ((al_vec_ref(w, w_off_free()) >= int64_t{0}) ||
    (al_vec_ref(w, w_off_plen()) < al_vec_ref(w, w_off_pcap())) ||
    (al_vec_ref(w, w_off_pcap()) < w_max_pcap()));
}

/// Base word index of node nid inside the wheel arena.
// local
[[nodiscard]] int64_t node_base(int64_t nid) {
  return al_fx_add(w_off_pool(), al_shl(nid, int64_t{2}));
}

/// Pack bucket id (0..255) and hash-table slot (-2..2^28) into one positive fixnum.
// local
[[nodiscard]] int64_t pack_meta(int64_t bkt, int64_t ht) {
  return (al_shl((bkt & int64_t{255}), int64_t{32}) | (al_fx_add(ht, int64_t{4}) & int64_t{4294967295LL}));
}

/// Extract bucket id from packed node metadata.
// local
[[nodiscard]] int64_t meta_bkt(int64_t m) {
  return (al_shr(m, int64_t{32}) & int64_t{255});
}

/// Extract hash-table slot from packed node metadata.
// local
[[nodiscard]] int64_t meta_ht(int64_t m) {
  return al_fx_sub((m & int64_t{4294967295LL}), int64_t{4});
}

/// True iff nid is an allocated node index in [0, plen).
// local
[[nodiscard]] bool valid_nid_p(const std::vector<int64_t>& w, int64_t nid) {
  return ((nid >= int64_t{0}) && (nid < al_vec_ref(w, w_off_plen())));
}

/// Return the exact expiration tick stored for node nid, or 0 when nid is out of bounds or unallocated.
[[nodiscard]] int64_t wheel_node_exp(const std::vector<int64_t>& w, int64_t nid) {
  if (valid_nid_p(w, nid)) {
    return al_vec_ref(w, node_base(nid));
  } else {
    return int64_t{0};
  }
}

/// Return the hash-table slot back-pointer stored for node nid, or -1 when nid is out of bounds or unallocated.
[[nodiscard]] int64_t wheel_node_ht(const std::vector<int64_t>& w, int64_t nid) {
  if (valid_nid_p(w, nid)) {
    return meta_ht(al_vec_ref(w, al_fx_add(node_base(nid), int64_t{3})));
  } else {
    return int64_t{-1};
  }
}

/// Update only the hash-table slot back-pointer of node nid after a shift or rehash.
// !unique: w: !i64-vec, -> !i64-vec
[[nodiscard]] std::vector<int64_t> wheel_set_ht(std::vector<int64_t> w, int64_t nid, int64_t new_ht) {
  if (!(valid_nid_p(w, nid))) {
    return w;
  } else {
    const auto off = al_fx_add(node_base(nid), int64_t{3});
    const auto bkt = meta_bkt(al_vec_ref(w, off));
    return al_vec_set(w, off, pack_meta(bkt, new_ht));
  }
}

/// Compute target bucket index (0..160) for exp across the 5 wheel levels + overflow (handles exp <= cur & 61-bit delta overflow).
// local
[[nodiscard]] int64_t bucket_for(int64_t cur, int64_t exp_) {
  if (exp_ <= cur) {
    return (al_fx_add(cur, int64_t{1}) & int64_t{31});
  } else if ((cur < int64_t{0}) && (exp_ > al_fx_add(int64_t{1152921504606846975LL}, cur))) {
    return w_bkt_ovf();
  } else {
    const auto d = al_fx_sub(exp_, cur);
    if (d < int64_t{32}) {
      return (exp_ & int64_t{31});
    } else if (d < int64_t{1024}) {
      return al_fx_add(int64_t{32}, (al_shr(exp_, int64_t{5}) & int64_t{31}));
    } else if (d < int64_t{32768}) {
      return al_fx_add(int64_t{64}, (al_shr(exp_, int64_t{10}) & int64_t{31}));
    } else if (d < int64_t{1048576}) {
      return al_fx_add(int64_t{96}, (al_shr(exp_, int64_t{15}) & int64_t{31}));
    } else if (d < int64_t{33554432}) {
      return al_fx_add(int64_t{128}, (al_shr(exp_, int64_t{20}) & int64_t{31}));
    } else {
      return w_bkt_ovf();
    }
  }
}

/// Copy n words from src into dst in place.
// local
// !unique: dst: !i64-vec, -> !i64-vec
[[nodiscard]] std::vector<int64_t> copy_words(const std::vector<int64_t>& src, std::vector<int64_t> dst, int64_t i, int64_t n) {
  if (i >= n) {
    return dst;
  } else {
    return copy_words(src, al_vec_set(dst, i, al_vec_ref(src, i)), al_fx_add(i, int64_t{1}), n);
  }
}

/// Double the timing-wheel node pool capacity while preserving all live bucket links and indices.
// local
// !unique: w: !i64-vec, -> !i64-vec
[[nodiscard]] std::vector<int64_t> wheel_grow(std::vector<int64_t> w) {
  const auto pcap = al_vec_ref(w, w_off_pcap());
  if (pcap >= w_max_pcap()) {
    throw std::runtime_error(al_str("acr_ets_wheel: pool capacity exceeded"));
  } else {
    const auto ncap = al_shl(pcap, int64_t{1});
    const auto old_words = al_fx_add(w_off_pool(), al_shl(pcap, int64_t{2}));
    const std::vector<int64_t> nw = copy_words(
      w,
      al_i64_vec_make(al_fx_add(w_off_pool(), al_shl(ncap, int64_t{2})), int64_t{0}),
      int64_t{0},
      old_words
    ); // !unique
    return al_vec_set(nw, w_off_pcap(), ncap);
  }
}

/// Link node nid at the head of bucket bkt and mark its level occupancy bitmap bit.
// local
// !unique: w: !i64-vec, -> !i64-vec
[[nodiscard]] std::vector<int64_t> wheel_link(std::vector<int64_t> w, int64_t nid, int64_t bkt, int64_t ht, int64_t exp_) {
  const auto b_off = al_fx_add(w_off_buckets(), bkt);
  const auto old_head = al_vec_ref(w, b_off);
  const auto nb = node_base(nid);
  const std::vector<int64_t> w1 = al_vec_set(al_vec_set(al_vec_set(al_vec_set(w, nb, exp_), al_fx_add(nb, int64_t{1}), int64_t{-1}), al_fx_add(nb, int64_t{2}), old_head), al_fx_add(nb, int64_t{3}), pack_meta(bkt, ht)); // !unique
  const std::vector<int64_t> w2 = al_if((old_head >= int64_t{0}), [&]() { return al_vec_set(w1, al_fx_add(node_base(old_head), int64_t{1}), nid); }, [&]() { return w1; }); // !unique
  const std::vector<int64_t> w3 = al_vec_set(w2, b_off, nid); // !unique
  if ((bkt < w_bkt_ovf()) && (old_head < int64_t{0})) {
    const auto bm_off = al_fx_add(w_off_bm0(), al_shr(bkt, int64_t{5}));
    const auto bit = al_shl(int64_t{1}, (bkt & int64_t{31}));
    const auto old_bm = al_vec_ref(w3, bm_off);
    return al_vec_set(w3, bm_off, (old_bm | bit));
  } else {
    return w3;
  }
}

/// Unlink node nid from its current bucket in O(1), clearing the bitmap bit if the bucket empties.
// local
// !unique: w: !i64-vec, -> !i64-vec
[[nodiscard]] std::vector<int64_t> wheel_unlink(std::vector<int64_t> w, int64_t nid) {
  const auto nb = node_base(nid);
  const auto meta = al_vec_ref(w, al_fx_add(nb, int64_t{3}));
  const auto bkt = meta_bkt(meta);
  if (bkt >= int64_t{161}) {
    return w;
  } else {
    const auto prev = al_vec_ref(w, al_fx_add(nb, int64_t{1}));
    const auto nxt = al_vec_ref(w, al_fx_add(nb, int64_t{2}));
    const std::vector<int64_t> w1 = [&]() -> AlVal {
      if (prev >= int64_t{0}) {
        return al_vec_set(w, al_fx_add(node_base(prev), int64_t{2}), nxt);
      } else {
        const auto b_off = al_fx_add(w_off_buckets(), bkt);
        const std::vector<int64_t> wa = al_vec_set(w, b_off, nxt); // !unique
        if ((nxt < int64_t{0}) && (bkt < w_bkt_ovf())) {
          const auto bm_off = al_fx_add(w_off_bm0(), al_shr(bkt, int64_t{5}));
          const auto bit = al_shl(int64_t{1}, (bkt & int64_t{31}));
          const auto old_bm = al_vec_ref(wa, bm_off);
          return al_vec_set(wa, bm_off, (old_bm & (int64_t{4294967295LL} ^ bit)));
        } else {
          return wa;
        }
      }
    }(); // !unique
    const std::vector<int64_t> w2 = al_if((nxt >= int64_t{0}), [&]() { return al_vec_set(w1, al_fx_add(node_base(nxt), int64_t{1}), prev); }, [&]() { return w1; }); // !unique
    return al_vec_set(w2, al_fx_add(nb, int64_t{3}), pack_meta(w_bkt_none(), meta_ht(meta)));
  }
}

/// Allocate a node id from the freelist or pool bump pointer, storing the id in W-RET0.
// local
// !unique: w: !i64-vec, -> !i64-vec
[[nodiscard]] std::vector<int64_t> wheel_alloc_node(std::vector<int64_t> w) {
  const auto fh = al_vec_ref(w, w_off_free());
  if (fh >= int64_t{0}) {
    const auto nf = al_vec_ref(w, al_fx_add(node_base(fh), int64_t{2}));
    return al_vec_set(al_vec_set(w, w_off_free(), nf), w_off_ret0(), fh);
  } else {
    const auto plen = al_vec_ref(w, w_off_plen());
    const auto pcap = al_vec_ref(w, w_off_pcap());
    const std::vector<int64_t> w1 = al_if((plen >= pcap), [&]() { return wheel_grow(w); }, [&]() { return w; }); // !unique
    return al_vec_set(al_vec_set(w1, w_off_plen(), al_fx_add(plen, int64_t{1})), w_off_ret0(), plen);
  }
}

/// Push detached node nid onto the freelist.
// local
// !unique: w: !i64-vec, -> !i64-vec
[[nodiscard]] std::vector<int64_t> wheel_free_node(std::vector<int64_t> w, int64_t nid) {
  const auto fh = al_vec_ref(w, w_off_free());
  const auto nb = node_base(nid);
  return al_vec_set(al_vec_set(al_vec_set(w, al_fx_add(nb, int64_t{2}), fh), al_fx_add(nb, int64_t{3}), pack_meta(w_bkt_none(), int64_t{-1})), w_off_free(), nid);
}

/// Unlink a pending expired node nid from the doubly-linked W-EXP-HEAD list in O(1).
// local
// !unique: w: !i64-vec, -> !i64-vec
[[nodiscard]] std::vector<int64_t> wheel_unlink_exp(std::vector<int64_t> w, int64_t nid) {
  const auto nb = node_base(nid);
  const auto prev = al_vec_ref(w, al_fx_add(nb, int64_t{1}));
  const auto nxt = al_vec_ref(w, al_fx_add(nb, int64_t{2}));
  const auto meta = al_vec_ref(w, al_fx_add(nb, int64_t{3}));
  const auto ec = al_vec_ref(w, w_off_exp_cnt());
  const std::vector<int64_t> w1 = al_if((prev >= int64_t{0}), [&]() { return al_vec_set(w, al_fx_add(node_base(prev), int64_t{2}), nxt); }, [&]() { return al_vec_set(w, w_off_exp_head(), nxt); }); // !unique
  const std::vector<int64_t> w2 = al_if((nxt >= int64_t{0}), [&]() { return al_vec_set(w1, al_fx_add(node_base(nxt), int64_t{1}), prev); }, [&]() { return w1; }); // !unique
  return al_vec_set(al_vec_set(w2, w_off_exp_cnt(), al_if((ec > int64_t{0}), [&]() { return al_fx_sub(ec, int64_t{1}); }, [&]() { return int64_t{0}; })), al_fx_add(nb, int64_t{3}), pack_meta(w_bkt_none(), meta_ht(meta)));
}

/// Schedule or refresh a TTL for ht-slot; returns new/reused nid in wheel-ret0.
// !unique: w: !i64-vec, -> !i64-vec
[[nodiscard]] std::vector<int64_t> wheel_schedule(std::vector<int64_t> w, int64_t old_nid, int64_t ht, int64_t exp_) {
  const auto cur = al_vec_ref(w, w_off_cur());
  const auto bkt = bucket_for(cur, exp_);
  const auto obkt = al_if(valid_nid_p(w, old_nid), [&]() { return meta_bkt(al_vec_ref(w, al_fx_add(node_base(old_nid), int64_t{3}))); }, [&]() { return w_bkt_none(); });
  if (obkt < int64_t{161}) {
    const std::vector<int64_t> w1 = wheel_unlink(w, old_nid); // !unique
    const std::vector<int64_t> w2 = wheel_link(w1, old_nid, bkt, ht, exp_); // !unique
    return al_vec_set(w2, w_off_ret0(), old_nid);
  } else if (obkt == w_bkt_exp()) {
    const std::vector<int64_t> w1 = wheel_unlink_exp(w, old_nid); // !unique
    const std::vector<int64_t> w2 = wheel_link(w1, old_nid, bkt, ht, exp_); // !unique
    const auto live = al_vec_ref(w2, w_off_live());
    return al_vec_set(al_vec_set(w2, w_off_live(), al_fx_add(live, int64_t{1})), w_off_ret0(), old_nid);
  } else {
    const std::vector<int64_t> w1 = wheel_alloc_node(w); // !unique
    const auto nid = al_vec_ref(w1, w_off_ret0());
    const std::vector<int64_t> w2 = wheel_link(w1, nid, bkt, ht, exp_); // !unique
    const auto live = al_vec_ref(w2, w_off_live());
    return al_vec_set(al_vec_set(w2, w_off_live(), al_fx_add(live, int64_t{1})), w_off_ret0(), nid);
  }
}

/// Cancel an active or pending-expired TTL node in O(1) and return it to the freelist (idempotent on free/unallocated nodes).
// !unique: w: !i64-vec, -> !i64-vec
[[nodiscard]] std::vector<int64_t> wheel_cancel(std::vector<int64_t> w, int64_t nid) {
  if (!(valid_nid_p(w, nid))) {
    return w;
  } else {
    const auto bkt = meta_bkt(al_vec_ref(w, al_fx_add(node_base(nid), int64_t{3})));
    if (bkt == w_bkt_none()) {
      return w;
    } else if (bkt == w_bkt_exp()) {
      return wheel_free_node(wheel_unlink_exp(w, nid), nid);
    } else {
      const std::vector<int64_t> w1 = wheel_unlink(w, nid); // !unique
      const std::vector<int64_t> w2 = wheel_free_node(w1, nid); // !unique
      const auto live = al_vec_ref(w2, w_off_live());
      return al_vec_set(w2, w_off_live(), al_if((live > int64_t{0}), [&]() { return al_fx_sub(live, int64_t{1}); }, [&]() { return int64_t{0}; }));
    }
  }
}

/// Build a 32-bit cyclic inclusive mask over buckets [lo..hi] modulo 32.
// local
[[nodiscard]] int64_t range_mask32(int64_t lo, int64_t hi) {
  if (lo <= hi) {
    return al_shl(al_fx_sub(al_shl(int64_t{1}, al_fx_add(al_fx_sub(hi, lo), int64_t{1})), int64_t{1}), lo);
  } else {
    const auto hi_mask = al_shl(al_fx_sub(al_shl(int64_t{1}, al_fx_sub(int64_t{32}, lo)), int64_t{1}), lo);
    const auto lo_mask = al_fx_sub(al_shl(int64_t{1}, al_fx_add(hi, int64_t{1})), int64_t{1});
    return (hi_mask | lo_mask);
  }
}

/// Walk a detached bucket chain: queue exp <= now nodes on doubly-linked W-EXP-HEAD and re-insert survivors at now.
// local
// !unique: w: !i64-vec, -> !i64-vec
[[nodiscard]] std::vector<int64_t> drain_chain(std::vector<int64_t> w, int64_t nid, int64_t now) {
  if (nid < int64_t{0}) {
    return w;
  } else {
    const auto nb = node_base(nid);
    const auto exp_ = al_vec_ref(w, nb);
    const auto nxt = al_vec_ref(w, al_fx_add(nb, int64_t{2}));
    const auto ht = meta_ht(al_vec_ref(w, al_fx_add(nb, int64_t{3})));
    if (exp_ <= now) {
      const auto eh = al_vec_ref(w, w_off_exp_head());
      const auto ec = al_vec_ref(w, w_off_exp_cnt());
      const auto live = al_vec_ref(w, w_off_live());
      const std::vector<int64_t> w1 = al_vec_set(al_vec_set(al_vec_set(w, al_fx_add(nb, int64_t{1}), int64_t{-1}), al_fx_add(nb, int64_t{2}), eh), al_fx_add(nb, int64_t{3}), pack_meta(w_bkt_exp(), ht)); // !unique
      const std::vector<int64_t> w1b = al_if((eh >= int64_t{0}), [&]() { return al_vec_set(w1, al_fx_add(node_base(eh), int64_t{1}), nid); }, [&]() { return w1; }); // !unique
      const std::vector<int64_t> w2 = al_vec_set(al_vec_set(al_vec_set(w1b, w_off_exp_head(), nid), w_off_exp_cnt(), al_fx_add(ec, int64_t{1})), w_off_live(), al_if((live > int64_t{0}), [&]() { return al_fx_sub(live, int64_t{1}); }, [&]() { return int64_t{0}; })); // !unique
      return drain_chain(w2, nxt, now);
    } else {
      const auto bkt = bucket_for(now, exp_);
      const std::vector<int64_t> w1 = wheel_link(w, nid, bkt, ht, exp_); // !unique
      return drain_chain(w1, nxt, now);
    }
  }
}

/// Drain all non-empty buckets indicated by bitmask todo within wheel level lvl.
// local
// !unique: w: !i64-vec, -> !i64-vec
[[nodiscard]] std::vector<int64_t> sweep_mask(std::vector<int64_t> w, int64_t lvl, int64_t todo, int64_t now) {
  if (todo == int64_t{0}) {
    return w;
  } else {
    const auto bit_idx = i64_ctz(todo);
    const auto bkt = al_fx_add(al_shl(lvl, int64_t{5}), bit_idx);
    const auto b_off = al_fx_add(w_off_buckets(), bkt);
    const auto head = al_vec_ref(w, b_off);
    const auto bm_off = al_fx_add(w_off_bm0(), lvl);
    const auto bm = (al_vec_ref(w, bm_off) & (int64_t{4294967295LL} ^ al_shl(int64_t{1}, bit_idx)));
    const std::vector<int64_t> w1 = al_vec_set(al_vec_set(w, b_off, int64_t{-1}), bm_off, bm); // !unique
    const std::vector<int64_t> w2 = drain_chain(w1, head, now); // !unique
    return sweep_mask(w2, lvl, (todo & al_fx_sub(todo, int64_t{1})), now);
  }
}

/// Sweep one wheel level (0..4) across all slots crossed when advancing from cur to now.
// local
// !unique: w: !i64-vec, -> !i64-vec
[[nodiscard]] std::vector<int64_t> sweep_level(std::vector<int64_t> w, int64_t lvl, int64_t cur, int64_t now) {
  const auto shift = al_fx_mul(lvl, int64_t{5});
  const auto c_lo = al_shr(cur, shift);
  const auto c_hi = al_shr(now, shift);
  if (c_hi <= c_lo) {
    return w;
  } else {
    const auto bm = al_vec_ref(w, al_fx_add(w_off_bm0(), lvl));
    if (bm == int64_t{0}) {
      return w;
    } else {
      const auto ovf = ((c_lo < int64_t{0}) && (c_hi > al_fx_add(int64_t{1152921504606846975LL}, c_lo)));
      const auto todo = al_if((al_truthy(ovf) || (al_fx_sub(c_hi, c_lo) >= int64_t{32})), [&]() { return bm; }, [&]() { return (bm & range_mask32((al_fx_add(c_lo, int64_t{1}) & int64_t{31}), (c_hi & int64_t{31}))); });
      return sweep_mask(w, lvl, todo, now);
    }
  }
}

/// Sweep the overflow bucket whenever now crosses a 2^25-tick boundary beyond cur.
// local
// !unique: w: !i64-vec, -> !i64-vec
[[nodiscard]] std::vector<int64_t> sweep_overflow(std::vector<int64_t> w, int64_t cur, int64_t now) {
  if (al_shr(now, int64_t{25}) <= al_shr(cur, int64_t{25})) {
    return w;
  } else {
    const auto b_off = al_fx_add(w_off_buckets(), w_bkt_ovf());
    const auto head = al_vec_ref(w, b_off);
    if (head < int64_t{0}) {
      return w;
    } else {
      return drain_chain(al_vec_set(w, b_off, int64_t{-1}), head, now);
    }
  }
}

/// Advance the timing wheel to now, queuing all due entries onto W-EXP-HEAD in O(1) idle / O(K) due.
// !unique: w: !i64-vec, -> !i64-vec
[[nodiscard]] std::vector<int64_t> wheel_advance(std::vector<int64_t> w, int64_t now) {
  const auto cur = al_vec_ref(w, w_off_cur());
  if (now <= cur) {
    return w;
  } else if (al_vec_ref(w, w_off_live()) == int64_t{0}) {
    return al_vec_set(w, w_off_cur(), now);
  } else {
    const std::vector<int64_t> w0 = sweep_level(w, int64_t{0}, cur, now); // !unique
    const std::vector<int64_t> w1 = sweep_level(w0, int64_t{1}, cur, now); // !unique
    const std::vector<int64_t> w2 = sweep_level(w1, int64_t{2}, cur, now); // !unique
    const std::vector<int64_t> w3 = sweep_level(w2, int64_t{3}, cur, now); // !unique
    const std::vector<int64_t> w4 = sweep_level(w3, int64_t{4}, cur, now); // !unique
    const std::vector<int64_t> w5 = sweep_overflow(w4, cur, now); // !unique
    return al_vec_set(w5, w_off_cur(), now);
  }
}

/// Pop one expired node from W-EXP-HEAD, free it, and return (ht-slot in ret0, nid in ret1; -1 when empty).
// !unique: w: !i64-vec, -> !i64-vec
[[nodiscard]] std::vector<int64_t> wheel_pop_expired(std::vector<int64_t> w) {
  const auto eh = al_vec_ref(w, w_off_exp_head());
  if (eh < int64_t{0}) {
    return al_vec_set(al_vec_set(w, w_off_ret0(), int64_t{-1}), w_off_ret1(), int64_t{-1});
  } else {
    const auto nb = node_base(eh);
    const auto nxt = al_vec_ref(w, al_fx_add(nb, int64_t{2}));
    const auto ht = meta_ht(al_vec_ref(w, al_fx_add(nb, int64_t{3})));
    const auto ec = al_vec_ref(w, w_off_exp_cnt());
    const std::vector<int64_t> w0 = al_if((nxt >= int64_t{0}), [&]() { return al_vec_set(w, al_fx_add(node_base(nxt), int64_t{1}), int64_t{-1}); }, [&]() { return w; }); // !unique
    const std::vector<int64_t> w1 = al_vec_set(al_vec_set(w0, w_off_exp_head(), nxt), w_off_exp_cnt(), al_if((ec > int64_t{0}), [&]() { return al_fx_sub(ec, int64_t{1}); }, [&]() { return int64_t{0}; })); // !unique
    const std::vector<int64_t> w2 = wheel_free_node(w1, eh); // !unique
    return al_vec_set(al_vec_set(w2, w_off_ret0(), ht), w_off_ret1(), eh);
  }
}

}  // namespace acr_ets_wheel


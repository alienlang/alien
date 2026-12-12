// [Alien pure view (cpp) | 47 fns, 0 structs | 0 effectful]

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

struct AlPair {
  AlVal head;
  AlVal tail;
  template <typename A, typename B>
  operator std::pair<A, B>() const { return {static_cast<A>(head), static_cast<B>(tail)}; }
};

template <typename... Args> inline AlVal sexp(Args&&...) { return {}; }
template <typename T> using al_list_decay_t = std::conditional_t<std::is_same_v<std::decay_t<T>, const char*>, std::string, std::decay_t<T>>;
template <typename... Args> struct al_list_elem { using type = void; };
template <typename T, typename... Rest> struct al_list_elem<T, Rest...> { using type = std::conditional_t<(std::is_same_v<al_list_decay_t<T>, al_list_decay_t<Rest>> && ...), al_list_decay_t<T>, void>; };
template <typename... Args> inline auto al_list(Args&&... xs) {  // same-typed elements build a real vector
  using E = typename al_list_elem<Args...>::type;
  if constexpr (std::is_void_v<E>) { ((void)xs, ...); return AlVal{}; }
  else return std::vector<E>{E(std::forward<Args>(xs))...};
}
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
template <typename A, typename B> inline auto al_mod(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    const int64_t x = static_cast<int64_t>(a), y = static_cast<int64_t>(b);
    if (y == 0) throw std::runtime_error("modulo by zero");
    if (x == (-9223372036854775807LL - 1) && y == -1) return int64_t{0};
    const int64_t m = x % y;
    return (m != 0 && ((m < 0) != (y < 0))) ? (m + y) : m;
  } else { (void)a; (void)b; return AlVal{}; }
}
template <typename A, typename B> inline bool al_equal(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_same_v<DA, std::nullptr_t> && std::is_same_v<DB, std::nullptr_t>) { (void)a; (void)b; return true; }
  else if constexpr (std::is_same_v<DA, std::nullptr_t> || std::is_same_v<DB, std::nullptr_t>) {
    if constexpr (std::is_same_v<DA, bool>) { (void)b; return !a; }
    else if constexpr (std::is_same_v<DB, bool>) { (void)a; return !b; }
    else if constexpr (requires { a.is_null(); }) { (void)b; return a.is_null(); }
    else if constexpr (requires { b.is_null(); }) { (void)a; return b.is_null(); }
    else if constexpr (requires { a.has_value(); }) { (void)b; return !a.has_value(); }
    else if constexpr (requires { b.has_value(); }) { (void)a; return !b.has_value(); }
    else { (void)a; (void)b; return false; }
  } else if constexpr (std::is_same_v<DA, bool> && std::is_same_v<DB, bool>) return a == b;
  else if constexpr (std::is_floating_point_v<DA> && std::is_floating_point_v<DB>) {
    return static_cast<double>(a) == static_cast<double>(b);
  } else if constexpr (std::is_convertible_v<DA, std::string_view> && std::is_convertible_v<DB, std::string_view>) {
    return std::string_view(a) == std::string_view(b);
  } else if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) return static_cast<int64_t>(a) == static_cast<int64_t>(b);
  else if constexpr (std::is_same_v<DA, DB> && requires { a == b; }) return a == b;
  else if constexpr (std::is_same_v<DA, AlVal> || std::is_same_v<DB, AlVal>) return AlVal(a) == AlVal(b);
  else { (void)a; (void)b; return false; }
}
template <typename H, typename T> inline auto al_cons(H&& h, const T& t) {
  using DT = std::decay_t<T>;
  if constexpr (requires { t.begin(); t.end(); t.size(); typename DT::value_type; requires !std::is_same_v<DT, std::string>; }) {
    using E = typename DT::value_type;
    if constexpr (std::is_constructible_v<E, H>) {
      DT r; r.reserve(t.size() + 1); r.push_back(E(std::forward<H>(h))); r.insert(r.end(), t.begin(), t.end()); return r;
    } else if constexpr (requires { h.has_value(); *h; requires std::is_constructible_v<E, decltype(*h)>; }) {
      DT r; r.reserve(t.size() + 1); r.push_back(h.has_value() ? E(*h) : E{}); r.insert(r.end(), t.begin(), t.end()); return r;
    } else { return AlPair{AlVal(std::forward<H>(h)), AlVal(t)}; }
  } else { return AlPair{AlVal(std::forward<H>(h)), AlVal(t)}; }
}
template <typename C> inline auto al_head(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.first; xs.second; }) return xs.first;
  else if constexpr (requires { xs.head; }) return xs.head;
  else if constexpr (requires { xs.front(); xs.empty(); } && !std::is_same_v<D, std::string>) return xs.empty() ? typename D::value_type{} : static_cast<typename D::value_type>(xs.front());
  else { (void)xs; return AlVal{}; }
}
template <typename C> inline auto al_tail(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.first; xs.second; }) return xs.second;
  else if constexpr (requires { xs.tail; }) return xs.tail;
  else if constexpr (requires { xs.begin(); xs.end(); xs.empty(); } && !std::is_same_v<D, std::string>) {
    if (xs.empty()) return D{};
    auto it = xs.begin(); ++it;
    return D(it, xs.end());
  } else { (void)xs; return AlVal{}; }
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
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
template <typename C> inline std::string al_bytes_concat(const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; for (const auto& s : xs) out += al_str(s); return out;
  } else { (void)xs; return {}; }
}
inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }

[[nodiscard]] AlVal xa_r4x_eq_bytes_avx_val_ir();

/// Pack a list of byte integers into a raw byte string.
// local
[[nodiscard]] AlVal xa_r4x_bytes(auto bs, auto acc) {
  if (al_is_null(bs)) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    return xa_r4x_bytes(al_tail(bs), al_cons(al_bytes_byte(al_head(bs)), acc));
  }
}

/// Emit raw x86-64 machine-code bytes onto an `xa-asm` accumulator.
// local
[[nodiscard]] AlVal xa_r4x_raw(auto acc, auto bs) {
  return xa_asm(acc, ascii(xa_r4x_bytes(bs, nullptr)));
}

/// Store a list of 32-bit words to `[rsp + off]` using scratch GPR `tmp`.
// local
[[nodiscard]] AlVal xa_r4x_st32s(auto acc, auto tmp, auto off, auto ws) {
  if (al_is_null(ws)) {
    return acc;
  } else {
    return xa_r4x_st32s(
      xa_asm(acc, mov_ri(tmp, al_head(ws)), mov_mr32(int64_t{4}, off, tmp)),
      tmp,
      (off + int64_t{4}),
      al_tail(ws)
    );
  }
}

/// Materialize a 128-bit constant on `[rsp + off]` and load into `xmm` (legacy SSE movdqu).
// local
[[nodiscard]] AlVal xa_r4x_ld128(auto acc, auto xmm, auto tmp, auto off, auto ws) {
  return xa_asm(xa_r4x_st32s(acc, tmp, off, ws), movdqu_xm(xmm, int64_t{4}, off));
}

/// Compute optional REX prefix (0 if unneeded) for (reg, rm).
// local
[[nodiscard]] AlVal xa_r4x_rex(auto reg, auto rm) {
  const auto r = ((reg >= int64_t{8}) ? int64_t{4} : int64_t{0});
  const auto b = ((rm >= int64_t{8}) ? int64_t{1} : int64_t{0});
  if ((r == int64_t{0}) && (b == int64_t{0})) {
    return int64_t{0};
  } else {
    return (int64_t{64} + r + b);
  }
}

/// Compute reg-reg ModRM byte.
// local
[[nodiscard]] AlVal xa_r4x_mrm(auto reg, auto rm) {
  return (int64_t{192} + (al_mod(reg, int64_t{8}) * int64_t{8}) + al_mod(rm, int64_t{8}));
}

/// Emit legacy `66 [REX] 0F opc dst, src`.
// local
[[nodiscard]] AlVal xa_r4x_sse2(auto acc, auto opc, auto dst, auto src) {
  const auto rex = xa_r4x_rex(dst, src);
  const auto m = xa_r4x_mrm(dst, src);
  return xa_r4x_raw(
    acc,
    al_if((rex == int64_t{0}), [&]() { return al_list(int64_t{102}, int64_t{15}, opc, m); }, [&]() { return al_list(int64_t{102}, rex, int64_t{15}, opc, m); })
  );
}

/// Emit legacy `66 [REX] 0F 38 opc dst, src` (e.g. pshufb = 0).
// local
[[nodiscard]] AlVal xa_r4x_sse38(auto acc, auto opc, auto dst, auto src) {
  const auto rex = xa_r4x_rex(dst, src);
  const auto m = xa_r4x_mrm(dst, src);
  return xa_r4x_raw(
    acc,
    al_if((rex == int64_t{0}), [&]() { return al_list(int64_t{102}, int64_t{15}, int64_t{56}, opc, m); }, [&]() { return al_list(int64_t{102}, rex, int64_t{15}, int64_t{56}, opc, m); })
  );
}

/// Emit legacy `66 [REX.B] 0F opc /ext dst, imm8`.
// local
[[nodiscard]] AlVal xa_r4x_sse_imm(auto acc, auto opc, auto ext, auto dst, auto imm) {
  const auto rex = xa_r4x_rex(int64_t{0}, dst);
  const auto m = xa_r4x_mrm(ext, dst);
  return xa_r4x_raw(
    acc,
    al_if((rex == int64_t{0}), [&]() { return al_list(int64_t{102}, int64_t{15}, opc, m, imm); }, [&]() { return al_list(int64_t{102}, rex, int64_t{15}, opc, m, imm); })
  );
}

/// Emit 3-byte VEX reg-reg instruction (`pp=66` by default; `imm < 0` omits imm8).
// local
[[nodiscard]] AlVal xa_r4x_vex(auto acc, auto mmmmm, auto w, auto l, auto vvvv, auto opc, auto reg, auto rm, auto imm) {
  const auto r_inv = ((reg >= int64_t{8}) ? int64_t{0} : int64_t{128});
  const auto b_inv = ((rm >= int64_t{8}) ? int64_t{0} : int64_t{32});
  const auto b1 = (r_inv + int64_t{64} + b_inv + mmmmm);
  const auto b2 = ((w * int64_t{128}) + ((int64_t{15} - vvvv) * int64_t{8}) + (l * int64_t{4}) + int64_t{1});
  const auto m = xa_r4x_mrm(reg, rm);
  return xa_r4x_raw(
    acc,
    al_if((imm < int64_t{0}), [&]() { return al_list(int64_t{196}, b1, b2, opc, m); }, [&]() { return al_list(int64_t{196}, b1, b2, opc, m, imm); })
  );
}

/// Emit 3-byte VEX `vmovdqu` load/store for XMM (`L=0, pp=F3(2)`) at `[base + disp8]` (base != rsp/r12).
// local
[[nodiscard]] AlVal xa_r4x_vxmm_mem(auto acc, auto store_p, auto xmm, auto base, auto disp) {
  const auto r_inv = ((xmm >= int64_t{8}) ? int64_t{0} : int64_t{128});
  const auto b_inv = ((base >= int64_t{8}) ? int64_t{0} : int64_t{32});
  const auto b1 = (r_inv + int64_t{64} + b_inv + int64_t{1});
  const auto b2 = (int64_t{120} + int64_t{2});
  const auto opc = (al_truthy(store_p) ? int64_t{127} : int64_t{111});
  const auto d = al_mod((disp + int64_t{256}), int64_t{256});
  if (al_mod(base, int64_t{8}) == int64_t{4}) {
    return xa_r4x_raw(
      acc,
      al_list(
        int64_t{196},
        b1,
        b2,
        opc,
        (int64_t{64} + (al_mod(xmm, int64_t{8}) * int64_t{8}) + int64_t{4}),
        int64_t{36},
        d
      )
    );
  } else {
    return xa_r4x_raw(
      acc,
      al_list(
        int64_t{196},
        b1,
        b2,
        opc,
        (int64_t{64} + (al_mod(xmm, int64_t{8}) * int64_t{8}) + al_mod(base, int64_t{8})),
        d
      )
    );
  }
}

/// Emit VEX `vmovd xmm, [base]` (0F 6E, pp=66, L=0, W=0, base != rsp/rbp/r12/r13).
// local
[[nodiscard]] AlVal xa_r4x_vmovd_xm(auto acc, auto xmm, auto base) {
  const auto r_inv = ((xmm >= int64_t{8}) ? int64_t{0} : int64_t{128});
  const auto b_inv = ((base >= int64_t{8}) ? int64_t{0} : int64_t{32});
  const auto b1 = (r_inv + int64_t{64} + b_inv + int64_t{1});
  return xa_r4x_raw(
    acc,
    al_list(
      int64_t{196},
      b1,
      int64_t{121},
      int64_t{110},
      ((al_mod(xmm, int64_t{8}) * int64_t{8}) + al_mod(base, int64_t{8}))
    )
  );
}

/// Emit VEX `vmovq xmm, [base]` (F3 0F 7E, L=0, W=0, base != rsp/rbp/r12/r13).
// local
[[nodiscard]] AlVal xa_r4x_vmovq_xm(auto acc, auto xmm, auto base) {
  const auto r_inv = ((xmm >= int64_t{8}) ? int64_t{0} : int64_t{128});
  const auto b_inv = ((base >= int64_t{8}) ? int64_t{0} : int64_t{32});
  const auto b1 = (r_inv + int64_t{64} + b_inv + int64_t{1});
  return xa_r4x_raw(
    acc,
    al_list(
      int64_t{196},
      b1,
      int64_t{122},
      int64_t{126},
      ((al_mod(xmm, int64_t{8}) * int64_t{8}) + al_mod(base, int64_t{8}))
    )
  );
}

/// Emit VEX `vmovq xmm, r64` (`66 W=1 0F 6E`).
// local
[[nodiscard]] AlVal xa_r4x_vmovq_xr(auto acc, auto xmm, auto r64) {
  return xa_r4x_vex(
    acc,
    int64_t{1},
    int64_t{1},
    int64_t{0},
    int64_t{0},
    int64_t{110},
    xmm,
    r64,
    int64_t{-1}
  );
}

/// Emit VEX `vmovq [base], xmm` (`66 0F D6`, L=0, base != rsp/rbp/r12/r13).
// local
[[nodiscard]] AlVal xa_r4x_vmovq_mx(auto acc, auto base, auto xmm) {
  const auto r_inv = ((xmm >= int64_t{8}) ? int64_t{0} : int64_t{128});
  const auto b_inv = ((base >= int64_t{8}) ? int64_t{0} : int64_t{32});
  const auto b1 = (r_inv + int64_t{64} + b_inv + int64_t{1});
  return xa_r4x_raw(
    acc,
    al_list(
      int64_t{196},
      b1,
      int64_t{121},
      int64_t{214},
      ((al_mod(xmm, int64_t{8}) * int64_t{8}) + al_mod(base, int64_t{8}))
    )
  );
}

/// Emit legacy `movq xmm, [base]` (`F3 [REX] 0F 7E`, base != rsp/rbp/r12/r13).
// local
[[nodiscard]] AlVal xa_r4x_movq_xm(auto acc, auto xmm, auto base) {
  const auto rex = xa_r4x_rex(xmm, base);
  const auto m = ((al_mod(xmm, int64_t{8}) * int64_t{8}) + al_mod(base, int64_t{8}));
  return xa_r4x_raw(
    acc,
    al_if((rex == int64_t{0}), [&]() { return al_list(int64_t{243}, int64_t{15}, int64_t{126}, m); }, [&]() { return al_list(int64_t{243}, rex, int64_t{15}, int64_t{126}, m); })
  );
}

/// Emit legacy `movq [base], xmm` (`66 [REX] 0F D6`, base != rsp/rbp/r12/r13).
// local
[[nodiscard]] AlVal xa_r4x_movq_mx(auto acc, auto base, auto xmm) {
  const auto rex = xa_r4x_rex(xmm, base);
  const auto m = ((al_mod(xmm, int64_t{8}) * int64_t{8}) + al_mod(base, int64_t{8}));
  return xa_r4x_raw(
    acc,
    al_if((rex == int64_t{0}), [&]() { return al_list(int64_t{102}, int64_t{15}, int64_t{214}, m); }, [&]() { return al_list(int64_t{102}, rex, int64_t{15}, int64_t{214}, m); })
  );
}

/// Emit one AVX2 byte-op loop (32B/iter) for `op` at label `lbl`: r6=dst, r2=a, r1=b, r8=cnt32 > 0.
// local
[[nodiscard]] AlVal xa_r4x_byte_op_avx_arm(auto acc, auto lbl, auto op) {
  const auto a0 = xa_asm(
    acc,
    label(lbl),
    vmovdqu_ym(int64_t{0}, int64_t{2}, int64_t{0}),
    vmovdqu_ym(int64_t{1}, int64_t{1}, int64_t{0})
  );
  const auto a1 = [&]() -> AlVal {
    if (op == int64_t{0}) {
      return xa_r4x_vex(
        a0,
        int64_t{1},
        int64_t{0},
        int64_t{1},
        int64_t{0},
        int64_t{252},
        int64_t{0},
        int64_t{1},
        int64_t{-1}
      );
    } else if (op == int64_t{1}) {
      return xa_r4x_vex(
        a0,
        int64_t{1},
        int64_t{0},
        int64_t{1},
        int64_t{0},
        int64_t{248},
        int64_t{0},
        int64_t{1},
        int64_t{-1}
      );
    } else if (op == int64_t{2}) {
      const auto b0 = xa_r4x_vex(
        a0,
        int64_t{1},
        int64_t{0},
        int64_t{1},
        int64_t{0},
        int64_t{224},
        int64_t{2},
        int64_t{1},
        int64_t{-1}
      );
      const auto b1 = xa_r4x_vex(
        b0,
        int64_t{1},
        int64_t{0},
        int64_t{1},
        int64_t{0},
        int64_t{239},
        int64_t{0},
        int64_t{1},
        int64_t{-1}
      );
      const auto b2 = xa_r4x_vex(
        b1,
        int64_t{1},
        int64_t{0},
        int64_t{1},
        int64_t{0},
        int64_t{219},
        int64_t{0},
        int64_t{3},
        int64_t{-1}
      );
      return xa_r4x_vex(
        b2,
        int64_t{1},
        int64_t{0},
        int64_t{1},
        int64_t{2},
        int64_t{248},
        int64_t{0},
        int64_t{0},
        int64_t{-1}
      );
    } else if (op == int64_t{3}) {
      const auto b0 = xa_r4x_vex(
        a0,
        int64_t{1},
        int64_t{0},
        int64_t{1},
        int64_t{0},
        int64_t{216},
        int64_t{2},
        int64_t{1},
        int64_t{-1}
      );
      const auto b1 = xa_r4x_vex(
        b0,
        int64_t{1},
        int64_t{0},
        int64_t{1},
        int64_t{1},
        int64_t{216},
        int64_t{1},
        int64_t{0},
        int64_t{-1}
      );
      return xa_r4x_vex(
        b1,
        int64_t{1},
        int64_t{0},
        int64_t{1},
        int64_t{2},
        int64_t{235},
        int64_t{0},
        int64_t{1},
        int64_t{-1}
      );
    } else if (op == int64_t{4}) {
      return xa_r4x_vex(
        a0,
        int64_t{1},
        int64_t{0},
        int64_t{1},
        int64_t{0},
        int64_t{218},
        int64_t{0},
        int64_t{1},
        int64_t{-1}
      );
    } else {
      return xa_r4x_vex(
        a0,
        int64_t{1},
        int64_t{0},
        int64_t{1},
        int64_t{0},
        int64_t{222},
        int64_t{0},
        int64_t{1},
        int64_t{-1}
      );
    }
  }();
  return xa_asm(
    a1,
    vmovdqu_my(int64_t{6}, int64_t{0}, int64_t{0}),
    add_ri(int64_t{6}, int64_t{32}),
    add_ri(int64_t{2}, int64_t{32}),
    add_ri(int64_t{1}, int64_t{32}),
    sub_ri(int64_t{8}, int64_t{32}),
    jcc("ne", lbl),
    vzeroupper(),
    jmp(int64_t{29})
  );
}

/// Emit one SSE2 byte-op loop (16B/iter) for `op` at label `lbl`: r6=dst, r2=a, r1=b, r8=cnt16 > 0.
// local
[[nodiscard]] AlVal xa_r4x_byte_op_sse_arm(auto acc, auto lbl, auto op) {
  const auto a0 = xa_asm(
    acc,
    label(lbl),
    movdqu_xm(int64_t{0}, int64_t{2}, int64_t{0}),
    movdqu_xm(int64_t{1}, int64_t{1}, int64_t{0})
  );
  const auto a1 = [&]() -> AlVal {
    if (op == int64_t{0}) {
      return xa_r4x_sse2(a0, int64_t{252}, int64_t{0}, int64_t{1});
    } else if (op == int64_t{1}) {
      return xa_r4x_sse2(a0, int64_t{248}, int64_t{0}, int64_t{1});
    } else if (op == int64_t{2}) {
      const auto b0 = xa_asm(a0, movdqa_xx(int64_t{2}, int64_t{0}));
      const auto b1 = xa_r4x_sse2(b0, int64_t{224}, int64_t{2}, int64_t{1});
      const auto b2 = xa_r4x_sse2(
        xa_r4x_sse2(b1, int64_t{239}, int64_t{0}, int64_t{1}),
        int64_t{219},
        int64_t{0},
        int64_t{3}
      );
      return xa_asm(
        xa_r4x_sse2(b2, int64_t{248}, int64_t{2}, int64_t{0}),
        movdqa_xx(int64_t{0}, int64_t{2})
      );
    } else if (op == int64_t{3}) {
      const auto b0 = xa_asm(a0, movdqa_xx(int64_t{2}, int64_t{0}));
      const auto b1 = xa_r4x_sse2(b0, int64_t{216}, int64_t{2}, int64_t{1});
      const auto b2 = xa_r4x_sse2(b1, int64_t{216}, int64_t{1}, int64_t{0});
      return xa_asm(
        xa_r4x_sse2(b2, int64_t{235}, int64_t{2}, int64_t{1}),
        movdqa_xx(int64_t{0}, int64_t{2})
      );
    } else if (op == int64_t{4}) {
      return xa_r4x_sse2(a0, int64_t{218}, int64_t{0}, int64_t{1});
    } else {
      return xa_r4x_sse2(a0, int64_t{222}, int64_t{0}, int64_t{1});
    }
  }();
  return xa_asm(
    a1,
    movdqu_mx(int64_t{6}, int64_t{0}, int64_t{0}),
    add_ri(int64_t{6}, int64_t{16}),
    add_ri(int64_t{2}, int64_t{16}),
    add_ri(int64_t{1}, int64_t{16}),
    sub_ri(int64_t{8}, int64_t{16}),
    jcc("ne", lbl),
    jmp(int64_t{29})
  );
}

/// Emit `rt_r4_byte_op_hw(rdi=op, rsi=dst, rdx=a, rcx=b, r8=cnt, r9=mode) -> rax=0`.
// local
[[nodiscard]] AlVal xa_r4x_byte_op_ir() {
  const auto a0 = xa_asm(
    nullptr,
    label("rt_r4_byte_op_hw"),
    sub_ri(int64_t{4}, int64_t{24}),
    cmp_ri(int64_t{9}, int64_t{2}),
    jcc("ne", int64_t{10}),
    mov_ri(int64_t{0}, int64_t{16843009})
  );
  const auto a1 = xa_r4x_vex(
    xa_r4x_vmovq_xr(a0, int64_t{3}, int64_t{0}),
    int64_t{2},
    int64_t{0},
    int64_t{1},
    int64_t{0},
    int64_t{88},
    int64_t{3},
    int64_t{3},
    int64_t{-1}
  );
  const auto a2 = xa_asm(
    a1,
    cmp_ri(int64_t{7}, int64_t{0}),
    jcc("e", int64_t{1}),
    cmp_ri(int64_t{7}, int64_t{1}),
    jcc("e", int64_t{2}),
    cmp_ri(int64_t{7}, int64_t{2}),
    jcc("e", int64_t{3}),
    cmp_ri(int64_t{7}, int64_t{3}),
    jcc("e", int64_t{4}),
    cmp_ri(int64_t{7}, int64_t{4}),
    jcc("e", int64_t{5}),
    jmp(int64_t{6})
  );
  const auto a3 = xa_r4x_byte_op_avx_arm(
    xa_r4x_byte_op_avx_arm(
      xa_r4x_byte_op_avx_arm(
        xa_r4x_byte_op_avx_arm(
          xa_r4x_byte_op_avx_arm(
            xa_r4x_byte_op_avx_arm(a2, int64_t{1}, int64_t{0}),
            int64_t{2},
            int64_t{1}
          ),
          int64_t{3},
          int64_t{2}
        ),
        int64_t{4},
        int64_t{3}
      ),
      int64_t{5},
      int64_t{4}
    ),
    int64_t{6},
    int64_t{5}
  );
  const auto a4 = xa_r4x_ld128(
    xa_asm(a3, label(int64_t{10})),
    int64_t{3},
    int64_t{0},
    int64_t{0},
    sexp(int64_t{16843009}, int64_t{16843009}, int64_t{16843009}, int64_t{16843009})
  );
  const auto a5 = xa_asm(
    a4,
    cmp_ri(int64_t{7}, int64_t{0}),
    jcc("e", int64_t{11}),
    cmp_ri(int64_t{7}, int64_t{1}),
    jcc("e", int64_t{12}),
    cmp_ri(int64_t{7}, int64_t{2}),
    jcc("e", int64_t{13}),
    cmp_ri(int64_t{7}, int64_t{3}),
    jcc("e", int64_t{14}),
    cmp_ri(int64_t{7}, int64_t{4}),
    jcc("e", int64_t{15}),
    jmp(int64_t{16})
  );
  const auto a6 = xa_r4x_byte_op_sse_arm(
    xa_r4x_byte_op_sse_arm(
      xa_r4x_byte_op_sse_arm(
        xa_r4x_byte_op_sse_arm(
          xa_r4x_byte_op_sse_arm(
            xa_r4x_byte_op_sse_arm(a5, int64_t{11}, int64_t{0}),
            int64_t{12},
            int64_t{1}
          ),
          int64_t{13},
          int64_t{2}
        ),
        int64_t{14},
        int64_t{3}
      ),
      int64_t{15},
      int64_t{4}
    ),
    int64_t{16},
    int64_t{5}
  );
  return al_reverse(xa_asm(
    a6,
    label(int64_t{29}),
    xor_rr(int64_t{0}, int64_t{0}),
    add_ri(int64_t{4}, int64_t{24}),
    ret()
  ));
}

/// Emit `rt_r4_swizzle4_hw(rdi=dst, rsi=src, rdx=perm, rcx=cnt_px, r8=mode) -> rax=0`.
/// Builds 16B shuffle + OR-0xff masks on `[rsp..rsp+31]`, then runs AVX2 8px/iter or SSSE3 4px/iter.
// local
[[nodiscard]] AlVal xa_r4x_swizzle4_ir() {
  const auto a0 = xa_asm(
    nullptr,
    label("rt_r4_swizzle4_hw"),
    sub_ri(int64_t{4}, int64_t{56}),
    xor_rr(int64_t{9}, int64_t{9}),
    label(int64_t{1}),
    mov_rr(int64_t{10}, int64_t{9}),
    and_ri(int64_t{10}, int64_t{3}),
    mov_rr(int64_t{11}, int64_t{10}),
    add_rr(int64_t{11}, int64_t{11}),
    add_rr(int64_t{11}, int64_t{10}),
    mov_rr(int64_t{0}, int64_t{2}),
    mov_rr(int64_t{1}, int64_t{1}),
    mov_mr(int64_t{4}, int64_t{32}, int64_t{1}),
    mov_rr(int64_t{1}, int64_t{11}),
    shr_rcl(int64_t{0}),
    and_ri(int64_t{0}, int64_t{7}),
    mov_rm(int64_t{1}, int64_t{4}, int64_t{32}),
    mov_rr(int64_t{10}, int64_t{9}),
    and_ri(int64_t{10}, int64_t{-4}),
    cmp_ri(int64_t{0}, int64_t{4}),
    jcc("ge", int64_t{2}),
    add_rr(int64_t{0}, int64_t{10}),
    mov_mr8(int64_t{4}, int64_t{0}, int64_t{0}),
    xor_rr(int64_t{0}, int64_t{0}),
    mov_mr8(int64_t{4}, int64_t{16}, int64_t{0}),
    jmp(int64_t{3}),
    label(int64_t{2}),
    mov_ri(int64_t{10}, int64_t{128}),
    mov_mr8(int64_t{4}, int64_t{0}, int64_t{10}),
    cmp_ri(int64_t{0}, int64_t{5}),
    mov_ri(int64_t{10}, int64_t{0}),
    mov_ri(int64_t{11}, int64_t{255}),
    cmovcc("e", int64_t{10}, int64_t{11}),
    mov_mr8(int64_t{4}, int64_t{16}, int64_t{10}),
    label(int64_t{3}),
    add_ri(int64_t{4}, int64_t{1}),
    add_ri(int64_t{9}, int64_t{1}),
    cmp_ri(int64_t{9}, int64_t{16}),
    jcc("b", int64_t{1}),
    sub_ri(int64_t{4}, int64_t{16}),
    cmp_ri(int64_t{8}, int64_t{2}),
    jcc("ne", int64_t{5})
  );
  const auto a1 = xa_r4x_vxmm_mem(
    xa_r4x_vxmm_mem(a0, nullptr, int64_t{1}, int64_t{4}, int64_t{0}),
    nullptr,
    int64_t{2},
    int64_t{4},
    int64_t{16}
  );
  const auto a2 = xa_r4x_vex(
    xa_r4x_vex(
      a1,
      int64_t{3},
      int64_t{0},
      int64_t{1},
      int64_t{1},
      int64_t{56},
      int64_t{1},
      int64_t{1},
      int64_t{1}
    ),
    int64_t{3},
    int64_t{0},
    int64_t{1},
    int64_t{2},
    int64_t{56},
    int64_t{2},
    int64_t{2},
    int64_t{1}
  );
  const auto a3 = xa_asm(a2, label(int64_t{4}), vmovdqu_ym(int64_t{0}, int64_t{6}, int64_t{0}));
  const auto a4 = xa_r4x_vex(
    xa_r4x_vex(
      a3,
      int64_t{2},
      int64_t{0},
      int64_t{1},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{1},
      int64_t{-1}
    ),
    int64_t{1},
    int64_t{0},
    int64_t{1},
    int64_t{0},
    int64_t{235},
    int64_t{0},
    int64_t{2},
    int64_t{-1}
  );
  const auto a5 = xa_asm(
    a4,
    vmovdqu_my(int64_t{7}, int64_t{0}, int64_t{0}),
    add_ri(int64_t{7}, int64_t{32}),
    add_ri(int64_t{6}, int64_t{32}),
    sub_ri(int64_t{1}, int64_t{8}),
    jcc("ne", int64_t{4}),
    vzeroupper(),
    jmp(int64_t{9}),
    label(int64_t{5}),
    movdqu_xm(int64_t{1}, int64_t{4}, int64_t{0}),
    movdqu_xm(int64_t{2}, int64_t{4}, int64_t{16}),
    label(int64_t{6}),
    movdqu_xm(int64_t{0}, int64_t{6}, int64_t{0})
  );
  const auto a6 = xa_r4x_sse2(
    xa_r4x_sse38(a5, int64_t{0}, int64_t{0}, int64_t{1}),
    int64_t{235},
    int64_t{0},
    int64_t{2}
  );
  return al_reverse(xa_asm(
    a6,
    movdqu_mx(int64_t{7}, int64_t{0}, int64_t{0}),
    add_ri(int64_t{7}, int64_t{16}),
    add_ri(int64_t{6}, int64_t{16}),
    sub_ri(int64_t{1}, int64_t{4}),
    jcc("ne", int64_t{6}),
    label(int64_t{9}),
    xor_rr(int64_t{0}, int64_t{0}),
    add_ri(int64_t{4}, int64_t{56}),
    ret()
  ));
}

/// Emit `rt_r4_deinterleave_hw(rdi=dst, rsi=dstr, rdx=src, rcx=ch, r8=cnt16, r9=mode) -> rax=0`.
/// SSSE3 16 pixels/iter for ch in {2, 3, 4} (dst planes at rdi + c*rsi).
// local
[[nodiscard]] AlVal xa_r4x_deinterleave_ir() {
  const auto a0 = xa_asm(
    nullptr,
    label("rt_r4_deinterleave_hw"),
    sub_ri(int64_t{4}, int64_t{104}),
    mov_rr(int64_t{10}, int64_t{7}),
    add_rr(int64_t{10}, int64_t{6}),
    mov_rr(int64_t{11}, int64_t{10}),
    add_rr(int64_t{11}, int64_t{6}),
    mov_rr(int64_t{9}, int64_t{11}),
    add_rr(int64_t{9}, int64_t{6}),
    cmp_ri(int64_t{1}, int64_t{2}),
    jcc("e", int64_t{1}),
    cmp_ri(int64_t{1}, int64_t{4}),
    jcc("e", int64_t{4}),
    jmp(int64_t{7})
  );
  const auto a1 = xa_r4x_ld128(
    xa_asm(a0, label(int64_t{1})),
    int64_t{5},
    int64_t{0},
    int64_t{0},
    sexp(int64_t{100925952}, int64_t{235670024}, int64_t{117768961}, int64_t{252513033})
  );
  const auto a2 = xa_asm(
    a1,
    label(int64_t{2}),
    movdqu_xm(int64_t{0}, int64_t{2}, int64_t{0}),
    movdqu_xm(int64_t{1}, int64_t{2}, int64_t{16})
  );
  const auto a3 = xa_r4x_sse38(
    xa_r4x_sse38(a2, int64_t{0}, int64_t{0}, int64_t{5}),
    int64_t{0},
    int64_t{1},
    int64_t{5}
  );
  const auto a4 = xa_r4x_sse2(
    xa_r4x_sse2(
      xa_asm(a3, movdqa_xx(int64_t{2}, int64_t{0})),
      int64_t{108},
      int64_t{0},
      int64_t{1}
    ),
    int64_t{109},
    int64_t{2},
    int64_t{1}
  );
  const auto a5 = xa_asm(
    a4,
    movdqu_mx(int64_t{7}, int64_t{0}, int64_t{0}),
    movdqu_mx(int64_t{10}, int64_t{0}, int64_t{2}),
    add_ri(int64_t{7}, int64_t{16}),
    add_ri(int64_t{10}, int64_t{16}),
    add_ri(int64_t{2}, int64_t{32}),
    sub_ri(int64_t{8}, int64_t{16}),
    jcc("ne", int64_t{2}),
    jmp(int64_t{9})
  );
  const auto a6 = xa_r4x_ld128(
    xa_asm(a5, label(int64_t{4})),
    int64_t{5},
    int64_t{0},
    int64_t{0},
    sexp(int64_t{201851904}, int64_t{218694913}, int64_t{235537922}, int64_t{252380931})
  );
  const auto a7 = xa_asm(
    a6,
    label(int64_t{5}),
    movdqu_xm(int64_t{0}, int64_t{2}, int64_t{0}),
    movdqu_xm(int64_t{1}, int64_t{2}, int64_t{16}),
    movdqu_xm(int64_t{2}, int64_t{2}, int64_t{32}),
    movdqu_xm(int64_t{3}, int64_t{2}, int64_t{48})
  );
  const auto a8 = xa_r4x_sse38(
    xa_r4x_sse38(
      xa_r4x_sse38(
        xa_r4x_sse38(a7, int64_t{0}, int64_t{0}, int64_t{5}),
        int64_t{0},
        int64_t{1},
        int64_t{5}
      ),
      int64_t{0},
      int64_t{2},
      int64_t{5}
    ),
    int64_t{0},
    int64_t{3},
    int64_t{5}
  );
  const auto a9 = xa_r4x_sse2(
    xa_r4x_sse2(
      xa_asm(a8, movdqa_xx(int64_t{4}, int64_t{0}), movdqa_xx(int64_t{6}, int64_t{2})),
      int64_t{98},
      int64_t{0},
      int64_t{1}
    ),
    int64_t{106},
    int64_t{4},
    int64_t{1}
  );
  const auto aa = xa_r4x_sse2(
    xa_r4x_sse2(a9, int64_t{98}, int64_t{2}, int64_t{3}),
    int64_t{106},
    int64_t{6},
    int64_t{3}
  );
  const auto ab = xa_r4x_sse2(
    xa_r4x_sse2(
      xa_asm(aa, movdqa_xx(int64_t{1}, int64_t{0}), movdqa_xx(int64_t{3}, int64_t{4})),
      int64_t{108},
      int64_t{0},
      int64_t{2}
    ),
    int64_t{109},
    int64_t{1},
    int64_t{2}
  );
  const auto ac = xa_r4x_sse2(
    xa_r4x_sse2(ab, int64_t{108}, int64_t{4}, int64_t{6}),
    int64_t{109},
    int64_t{3},
    int64_t{6}
  );
  const auto ad = xa_asm(
    ac,
    movdqu_mx(int64_t{7}, int64_t{0}, int64_t{0}),
    movdqu_mx(int64_t{10}, int64_t{0}, int64_t{1}),
    movdqu_mx(int64_t{11}, int64_t{0}, int64_t{4}),
    movdqu_mx(int64_t{9}, int64_t{0}, int64_t{3}),
    add_ri(int64_t{7}, int64_t{16}),
    add_ri(int64_t{10}, int64_t{16}),
    add_ri(int64_t{11}, int64_t{16}),
    add_ri(int64_t{9}, int64_t{16}),
    add_ri(int64_t{2}, int64_t{64}),
    sub_ri(int64_t{8}, int64_t{16}),
    jcc("ne", int64_t{5}),
    jmp(int64_t{9})
  );
  const auto am = xa_asm(
    ad,
    label(int64_t{7}),
    label(int64_t{8}),
    xor_rr(int64_t{0}, int64_t{0}),
    label(int64_t{6}),
    movzx_rm8(int64_t{1}, int64_t{2}, int64_t{0}),
    mov_mr8(int64_t{7}, int64_t{0}, int64_t{1}),
    movzx_rm8(int64_t{1}, int64_t{2}, int64_t{1}),
    mov_mr8(int64_t{10}, int64_t{0}, int64_t{1}),
    movzx_rm8(int64_t{1}, int64_t{2}, int64_t{2}),
    mov_mr8(int64_t{11}, int64_t{0}, int64_t{1}),
    add_ri(int64_t{2}, int64_t{3}),
    add_ri(int64_t{7}, int64_t{1}),
    add_ri(int64_t{10}, int64_t{1}),
    add_ri(int64_t{11}, int64_t{1}),
    add_ri(int64_t{0}, int64_t{1}),
    cmp_ri(int64_t{0}, int64_t{16}),
    jcc("b", int64_t{6}),
    sub_ri(int64_t{8}, int64_t{16}),
    jcc("ne", int64_t{8})
  );
  return al_reverse(xa_asm(
    am,
    label(int64_t{9}),
    xor_rr(int64_t{0}, int64_t{0}),
    add_ri(int64_t{4}, int64_t{104}),
    ret()
  ));
}

/// Emit `rt_r4_interleave_hw(rdi=dst, rsi=src, rdx=sstr, rcx=ch, r8=cnt16, r9=mode) -> rax=0`.
/// SSSE3 16 pixels/iter for ch in {2, 3, 4} (src planes at rsi + c*rdx).
// local
[[nodiscard]] AlVal xa_r4x_interleave_ir() {
  const auto a0 = xa_asm(
    nullptr,
    label("rt_r4_interleave_hw"),
    mov_rr(int64_t{10}, int64_t{6}),
    add_rr(int64_t{10}, int64_t{2}),
    mov_rr(int64_t{11}, int64_t{10}),
    add_rr(int64_t{11}, int64_t{2}),
    mov_rr(int64_t{9}, int64_t{11}),
    add_rr(int64_t{9}, int64_t{2}),
    cmp_ri(int64_t{1}, int64_t{2}),
    jcc("e", int64_t{1}),
    cmp_ri(int64_t{1}, int64_t{4}),
    jcc("e", int64_t{4}),
    jmp(int64_t{7})
  );
  const auto a1 = xa_asm(
    a0,
    label(int64_t{1}),
    movdqu_xm(int64_t{0}, int64_t{6}, int64_t{0}),
    movdqu_xm(int64_t{1}, int64_t{10}, int64_t{0}),
    movdqa_xx(int64_t{2}, int64_t{0})
  );
  const auto a2 = xa_r4x_sse2(
    xa_r4x_sse2(a1, int64_t{96}, int64_t{0}, int64_t{1}),
    int64_t{104},
    int64_t{2},
    int64_t{1}
  );
  const auto a3 = xa_asm(
    a2,
    movdqu_mx(int64_t{7}, int64_t{0}, int64_t{0}),
    movdqu_mx(int64_t{7}, int64_t{16}, int64_t{2}),
    add_ri(int64_t{7}, int64_t{32}),
    add_ri(int64_t{6}, int64_t{16}),
    add_ri(int64_t{10}, int64_t{16}),
    sub_ri(int64_t{8}, int64_t{16}),
    jcc("ne", int64_t{1}),
    jmp(int64_t{9})
  );
  const auto a4 = xa_asm(
    a3,
    label(int64_t{4}),
    movdqu_xm(int64_t{0}, int64_t{6}, int64_t{0}),
    movdqu_xm(int64_t{1}, int64_t{10}, int64_t{0}),
    movdqu_xm(int64_t{2}, int64_t{11}, int64_t{0}),
    movdqu_xm(int64_t{3}, int64_t{9}, int64_t{0}),
    movdqa_xx(int64_t{4}, int64_t{0}),
    movdqa_xx(int64_t{5}, int64_t{2})
  );
  const auto a5 = xa_r4x_sse2(
    xa_r4x_sse2(
      xa_r4x_sse2(
        xa_r4x_sse2(a4, int64_t{96}, int64_t{0}, int64_t{1}),
        int64_t{104},
        int64_t{4},
        int64_t{1}
      ),
      int64_t{96},
      int64_t{2},
      int64_t{3}
    ),
    int64_t{104},
    int64_t{5},
    int64_t{3}
  );
  const auto a6 = xa_r4x_sse2(
    xa_r4x_sse2(
      xa_asm(a5, movdqa_xx(int64_t{1}, int64_t{0}), movdqa_xx(int64_t{3}, int64_t{4})),
      int64_t{97},
      int64_t{0},
      int64_t{2}
    ),
    int64_t{105},
    int64_t{1},
    int64_t{2}
  );
  const auto a7 = xa_r4x_sse2(
    xa_r4x_sse2(a6, int64_t{97}, int64_t{4}, int64_t{5}),
    int64_t{105},
    int64_t{3},
    int64_t{5}
  );
  const auto a8 = xa_asm(
    a7,
    movdqu_mx(int64_t{7}, int64_t{0}, int64_t{0}),
    movdqu_mx(int64_t{7}, int64_t{16}, int64_t{1}),
    movdqu_mx(int64_t{7}, int64_t{32}, int64_t{4}),
    movdqu_mx(int64_t{7}, int64_t{48}, int64_t{3}),
    add_ri(int64_t{7}, int64_t{64}),
    add_ri(int64_t{6}, int64_t{16}),
    add_ri(int64_t{10}, int64_t{16}),
    add_ri(int64_t{11}, int64_t{16}),
    add_ri(int64_t{9}, int64_t{16}),
    sub_ri(int64_t{8}, int64_t{16}),
    jcc("ne", int64_t{4}),
    jmp(int64_t{9})
  );
  const auto a9 = xa_asm(
    a8,
    label(int64_t{7}),
    xor_rr(int64_t{0}, int64_t{0}),
    label(int64_t{6}),
    movzx_rm8(int64_t{1}, int64_t{6}, int64_t{0}),
    mov_mr8(int64_t{7}, int64_t{0}, int64_t{1}),
    movzx_rm8(int64_t{1}, int64_t{10}, int64_t{0}),
    mov_mr8(int64_t{7}, int64_t{1}, int64_t{1}),
    movzx_rm8(int64_t{1}, int64_t{11}, int64_t{0}),
    mov_mr8(int64_t{7}, int64_t{2}, int64_t{1}),
    add_ri(int64_t{7}, int64_t{3}),
    add_ri(int64_t{6}, int64_t{1}),
    add_ri(int64_t{10}, int64_t{1}),
    add_ri(int64_t{11}, int64_t{1}),
    add_ri(int64_t{0}, int64_t{1}),
    cmp_ri(int64_t{0}, int64_t{16}),
    jcc("b", int64_t{6}),
    sub_ri(int64_t{8}, int64_t{16}),
    jcc("ne", int64_t{7})
  );
  return al_reverse(xa_asm(a9, label(int64_t{9}), xor_rr(int64_t{0}, int64_t{0}), ret()));
}

/// Emit VEX lane-loader for `rt_r4_macc_u8_hw` AVX2 path: loads 16 u8s from `[r11]` with stride `r10` into `xmm2`,
/// using masks in `xmm6` (even), `xmm7` (dup-even), `xmm8` (stride-4) and clobbering `rax, xmm3, xmm4, xmm5`.
// local
[[nodiscard]] AlVal xa_r4x_macc_load_avx(auto acc) {
  const auto a0 = xa_asm(
    acc,
    cmp_ri(int64_t{10}, int64_t{1}),
    jcc("e", int64_t{11}),
    cmp_ri(int64_t{10}, int64_t{-4}),
    jcc("e", int64_t{12}),
    cmp_ri(int64_t{10}, int64_t{-2}),
    jcc("e", int64_t{13}),
    cmp_ri(int64_t{10}, int64_t{0}),
    jcc("e", int64_t{14}),
    cmp_ri(int64_t{10}, int64_t{2}),
    jcc("e", int64_t{15}),
    cmp_ri(int64_t{10}, int64_t{4}),
    jcc("e", int64_t{16}),
    jmp(int64_t{17})
  );
  const auto a1 = xa_asm(
    xa_r4x_vxmm_mem(
      xa_asm(a0, label(int64_t{11})),
      nullptr,
      int64_t{2},
      int64_t{11},
      int64_t{0}
    ),
    add_ri(int64_t{11}, int64_t{16}),
    jmp(int64_t{18})
  );
  const auto a2 = xa_asm(
    xa_r4x_vex(
      xa_r4x_vxmm_mem(
        xa_asm(a1, label(int64_t{12})),
        nullptr,
        int64_t{2},
        int64_t{11},
        int64_t{0}
      ),
      int64_t{2},
      int64_t{0},
      int64_t{0},
      int64_t{2},
      int64_t{0},
      int64_t{2},
      int64_t{7},
      int64_t{-1}
    ),
    add_ri(int64_t{11}, int64_t{16}),
    jmp(int64_t{18})
  );
  const auto a3 = xa_asm(
    xa_r4x_vex(
      xa_r4x_vmovq_xm(xa_asm(a2, label(int64_t{13})), int64_t{2}, int64_t{11}),
      int64_t{1},
      int64_t{0},
      int64_t{0},
      int64_t{2},
      int64_t{96},
      int64_t{2},
      int64_t{2},
      int64_t{-1}
    ),
    add_ri(int64_t{11}, int64_t{8}),
    jmp(int64_t{18})
  );
  const auto a4 = xa_asm(
    xa_r4x_vex(
      xa_r4x_vmovq_xr(
        xa_asm(a3, label(int64_t{14}), movzx_rm8(int64_t{0}, int64_t{11}, int64_t{0})),
        int64_t{2},
        int64_t{0}
      ),
      int64_t{2},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{120},
      int64_t{2},
      int64_t{2},
      int64_t{-1}
    ),
    jmp(int64_t{18})
  );
  const auto a5 = xa_r4x_vex(
    xa_r4x_vex(
      xa_r4x_vxmm_mem(
        xa_r4x_vxmm_mem(
          xa_asm(a4, label(int64_t{15})),
          nullptr,
          int64_t{2},
          int64_t{11},
          int64_t{0}
        ),
        nullptr,
        int64_t{3},
        int64_t{11},
        int64_t{16}
      ),
      int64_t{2},
      int64_t{0},
      int64_t{0},
      int64_t{2},
      int64_t{0},
      int64_t{2},
      int64_t{6},
      int64_t{-1}
    ),
    int64_t{2},
    int64_t{0},
    int64_t{0},
    int64_t{3},
    int64_t{0},
    int64_t{3},
    int64_t{6},
    int64_t{-1}
  );
  const auto a6 = xa_asm(
    xa_r4x_vex(
      a5,
      int64_t{1},
      int64_t{0},
      int64_t{0},
      int64_t{2},
      int64_t{108},
      int64_t{2},
      int64_t{3},
      int64_t{-1}
    ),
    add_ri(int64_t{11}, int64_t{32}),
    jmp(int64_t{18})
  );
  const auto a7 = xa_r4x_vxmm_mem(
    xa_r4x_vxmm_mem(
      xa_r4x_vxmm_mem(
        xa_r4x_vxmm_mem(
          xa_asm(a6, label(int64_t{16})),
          nullptr,
          int64_t{2},
          int64_t{11},
          int64_t{0}
        ),
        nullptr,
        int64_t{3},
        int64_t{11},
        int64_t{16}
      ),
      nullptr,
      int64_t{4},
      int64_t{11},
      int64_t{32}
    ),
    nullptr,
    int64_t{5},
    int64_t{11},
    int64_t{48}
  );
  const auto a8 = xa_r4x_vex(
    xa_r4x_vex(
      xa_r4x_vex(
        xa_r4x_vex(
          a7,
          int64_t{2},
          int64_t{0},
          int64_t{0},
          int64_t{2},
          int64_t{0},
          int64_t{2},
          int64_t{8},
          int64_t{-1}
        ),
        int64_t{2},
        int64_t{0},
        int64_t{0},
        int64_t{3},
        int64_t{0},
        int64_t{3},
        int64_t{8},
        int64_t{-1}
      ),
      int64_t{2},
      int64_t{0},
      int64_t{0},
      int64_t{4},
      int64_t{0},
      int64_t{4},
      int64_t{8},
      int64_t{-1}
    ),
    int64_t{2},
    int64_t{0},
    int64_t{0},
    int64_t{5},
    int64_t{0},
    int64_t{5},
    int64_t{8},
    int64_t{-1}
  );
  const auto a9 = xa_asm(
    xa_r4x_vex(
      xa_r4x_vex(
        xa_r4x_vex(
          a8,
          int64_t{1},
          int64_t{0},
          int64_t{0},
          int64_t{2},
          int64_t{98},
          int64_t{2},
          int64_t{3},
          int64_t{-1}
        ),
        int64_t{1},
        int64_t{0},
        int64_t{0},
        int64_t{4},
        int64_t{98},
        int64_t{4},
        int64_t{5},
        int64_t{-1}
      ),
      int64_t{1},
      int64_t{0},
      int64_t{0},
      int64_t{2},
      int64_t{108},
      int64_t{2},
      int64_t{4},
      int64_t{-1}
    ),
    add_ri(int64_t{11}, int64_t{64}),
    jmp(int64_t{18})
  );
  const auto aa = xa_asm(
    a9,
    label(int64_t{17}),
    xor_rr(int64_t{0}, int64_t{0}),
    label(int64_t{19}),
    movzx_rm8(int64_t{3}, int64_t{11}, int64_t{0}),
    mov_mr8(int64_t{4}, int64_t{64}, int64_t{3}),
    add_ri(int64_t{4}, int64_t{1}),
    add_ri(int64_t{11}, int64_t{3}),
    add_ri(int64_t{0}, int64_t{1}),
    cmp_ri(int64_t{0}, int64_t{16}),
    jcc("b", int64_t{19}),
    sub_ri(int64_t{4}, int64_t{16})
  );
  return xa_asm(
    xa_r4x_vxmm_mem(aa, nullptr, int64_t{2}, int64_t{4}, int64_t{64}),
    label(int64_t{18})
  );
}

/// Emit one contiguous stride-1 lane accumulation for `rt_r4_macc_u8_hw` AVX2 fast path (16 u8s from [preg] * cymm).
// local
[[nodiscard]] AlVal xa_r4x_macc_st1_lane(auto acc, auto preg, auto cymm) {
  const auto a0 = xa_asm(
    xa_r4x_vxmm_mem(acc, nullptr, int64_t{2}, preg, int64_t{0}),
    add_ri(preg, int64_t{16})
  );
  const auto a1 = xa_r4x_vex(
    xa_r4x_vex(
      xa_r4x_vex(
        a0,
        int64_t{2},
        int64_t{0},
        int64_t{1},
        int64_t{0},
        int64_t{49},
        int64_t{3},
        int64_t{2},
        int64_t{-1}
      ),
      int64_t{2},
      int64_t{0},
      int64_t{1},
      int64_t{3},
      int64_t{64},
      int64_t{3},
      cymm,
      int64_t{-1}
    ),
    int64_t{1},
    int64_t{0},
    int64_t{1},
    int64_t{0},
    int64_t{254},
    int64_t{0},
    int64_t{3},
    int64_t{-1}
  );
  return xa_r4x_vex(
    xa_r4x_vex(
      xa_r4x_vex(
        xa_r4x_vex(
          a1,
          int64_t{1},
          int64_t{0},
          int64_t{0},
          int64_t{4},
          int64_t{115},
          int64_t{3},
          int64_t{2},
          int64_t{8}
        ),
        int64_t{2},
        int64_t{0},
        int64_t{1},
        int64_t{0},
        int64_t{49},
        int64_t{4},
        int64_t{4},
        int64_t{-1}
      ),
      int64_t{2},
      int64_t{0},
      int64_t{1},
      int64_t{4},
      int64_t{64},
      int64_t{4},
      cymm,
      int64_t{-1}
    ),
    int64_t{1},
    int64_t{0},
    int64_t{1},
    int64_t{1},
    int64_t{254},
    int64_t{1},
    int64_t{4},
    int64_t{-1}
  );
}

/// Emit register-resident all-stride-1 AVX2 fast path for `rt_r4_macc_u8_hw` (nl in 2..4, zero stack/branch loop).
/// Guards ptrs[2..3]/spec[32..40] loads behind nl>=3 and nl==4 so callers need only provide active lane slots.
// local
[[nodiscard]] AlVal xa_r4x_macc_avx_st1(auto acc) {
  const auto a0 = xa_asm(
    acc,
    mov_rm(int64_t{3}, int64_t{2}, int64_t{0}),
    cmp_ri(int64_t{3}, int64_t{2}),
    jcc("b", int64_t{34}),
    cmp_ri(int64_t{3}, int64_t{4}),
    jcc("a", int64_t{34}),
    mov_rm(int64_t{0}, int64_t{2}, int64_t{48}),
    cmp_ri(int64_t{0}, int64_t{1}),
    jcc("ne", int64_t{34}),
    mov_rm(int64_t{0}, int64_t{2}, int64_t{56}),
    cmp_ri(int64_t{0}, int64_t{1}),
    jcc("ne", int64_t{34}),
    cmp_ri(int64_t{3}, int64_t{3}),
    jcc("b", int64_t{35}),
    mov_rm(int64_t{0}, int64_t{2}, int64_t{64}),
    cmp_ri(int64_t{0}, int64_t{1}),
    jcc("ne", int64_t{34}),
    cmp_ri(int64_t{3}, int64_t{4}),
    jcc("b", int64_t{35}),
    mov_rm(int64_t{0}, int64_t{2}, int64_t{72}),
    cmp_ri(int64_t{0}, int64_t{1}),
    jcc("ne", int64_t{34}),
    label(int64_t{35}),
    mov_rm(int64_t{8}, int64_t{6}, int64_t{0}),
    mov_rm(int64_t{9}, int64_t{6}, int64_t{8})
  );
  const auto a1 = xa_r4x_vex(
    xa_r4x_vmovq_xr(
      xa_asm(a0, mov_rm(int64_t{0}, int64_t{2}, int64_t{16})),
      int64_t{11},
      int64_t{0}
    ),
    int64_t{2},
    int64_t{0},
    int64_t{1},
    int64_t{0},
    int64_t{88},
    int64_t{11},
    int64_t{11},
    int64_t{-1}
  );
  const auto a2 = xa_r4x_vex(
    xa_r4x_vmovq_xr(
      xa_asm(a1, mov_rm(int64_t{0}, int64_t{2}, int64_t{24})),
      int64_t{12},
      int64_t{0}
    ),
    int64_t{2},
    int64_t{0},
    int64_t{1},
    int64_t{0},
    int64_t{88},
    int64_t{12},
    int64_t{12},
    int64_t{-1}
  );
  const auto a3 = xa_r4x_vex(
    xa_r4x_vmovq_xr(
      xa_asm(
        a2,
        cmp_ri(int64_t{3}, int64_t{3}),
        jcc("b", int64_t{31}),
        mov_rm(int64_t{10}, int64_t{6}, int64_t{16}),
        mov_rm(int64_t{0}, int64_t{2}, int64_t{32})
      ),
      int64_t{13},
      int64_t{0}
    ),
    int64_t{2},
    int64_t{0},
    int64_t{1},
    int64_t{0},
    int64_t{88},
    int64_t{13},
    int64_t{13},
    int64_t{-1}
  );
  const auto a4 = xa_r4x_vex(
    xa_r4x_vmovq_xr(
      xa_asm(
        a3,
        cmp_ri(int64_t{3}, int64_t{4}),
        jcc("b", int64_t{31}),
        mov_rm(int64_t{11}, int64_t{6}, int64_t{24}),
        mov_rm(int64_t{0}, int64_t{2}, int64_t{40})
      ),
      int64_t{14},
      int64_t{0}
    ),
    int64_t{2},
    int64_t{0},
    int64_t{1},
    int64_t{0},
    int64_t{88},
    int64_t{14},
    int64_t{14},
    int64_t{-1}
  );
  const auto a5 = xa_r4x_vex(
    xa_r4x_vex(
      xa_asm(a4, label(int64_t{31})),
      int64_t{1},
      int64_t{0},
      int64_t{1},
      int64_t{0},
      int64_t{111},
      int64_t{0},
      int64_t{9},
      int64_t{-1}
    ),
    int64_t{1},
    int64_t{0},
    int64_t{1},
    int64_t{0},
    int64_t{111},
    int64_t{1},
    int64_t{9},
    int64_t{-1}
  );
  const auto a6 = xa_r4x_macc_st1_lane(
    xa_r4x_macc_st1_lane(a5, int64_t{8}, int64_t{11}),
    int64_t{9},
    int64_t{12}
  );
  const auto a7 = xa_r4x_macc_st1_lane(
    xa_asm(a6, cmp_ri(int64_t{3}, int64_t{2}), jcc("e", int64_t{33})),
    int64_t{10},
    int64_t{13}
  );
  const auto a8 = xa_r4x_macc_st1_lane(
    xa_asm(a7, cmp_ri(int64_t{3}, int64_t{3}), jcc("e", int64_t{33})),
    int64_t{11},
    int64_t{14}
  );
  const auto a9 = xa_r4x_vex(
    xa_r4x_vex(
      xa_r4x_vex(
        xa_r4x_vex(
          xa_r4x_vex(
            xa_r4x_vex(
              xa_asm(a8, label(int64_t{33})),
              int64_t{1},
              int64_t{0},
              int64_t{1},
              int64_t{0},
              int64_t{226},
              int64_t{0},
              int64_t{10},
              int64_t{-1}
            ),
            int64_t{1},
            int64_t{0},
            int64_t{1},
            int64_t{1},
            int64_t{226},
            int64_t{1},
            int64_t{10},
            int64_t{-1}
          ),
          int64_t{1},
          int64_t{0},
          int64_t{1},
          int64_t{0},
          int64_t{107},
          int64_t{0},
          int64_t{1},
          int64_t{-1}
        ),
        int64_t{3},
        int64_t{1},
        int64_t{1},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{216}
      ),
      int64_t{1},
      int64_t{0},
      int64_t{1},
      int64_t{0},
      int64_t{103},
      int64_t{0},
      int64_t{0},
      int64_t{-1}
    ),
    int64_t{3},
    int64_t{1},
    int64_t{1},
    int64_t{0},
    int64_t{0},
    int64_t{0},
    int64_t{0},
    int64_t{216}
  );
  return xa_asm(
    xa_r4x_vxmm_mem(a9, true, int64_t{0}, int64_t{7}, int64_t{0}),
    add_ri(int64_t{7}, int64_t{16}),
    sub_ri(int64_t{1}, int64_t{16}),
    jcc("ne", int64_t{31}),
    vzeroupper(),
    jmp(int64_t{29}),
    label(int64_t{34})
  );
}

/// Emit `rt_r4_macc_u8_hw(rdi=dst, rsi=ptrs, rdx=spec, rcx=cnt16, r8=mode) -> rax=0`.
/// AVX2 (mode==2): unified 32-bit `vpmulld` handling all |c_k| <= 65535 at 16 B/iter (plus stride-1 fast path).
/// SSSE3 (mode==1): narrow |c_k| <= 32767 via 16-bit `pmaddwd` at 8 B/iter (looped 2x = 16 B/iter).
// local
[[nodiscard]] AlVal xa_r4x_macc_avx_body(auto acc) {
  const auto a3 = xa_r4x_vmovq_xr(
    xa_asm(
      xa_r4x_vex(
        xa_r4x_vmovq_xr(
          xa_asm(acc, mov_rm(int64_t{0}, int64_t{2}, int64_t{80})),
          int64_t{9},
          int64_t{0}
        ),
        int64_t{2},
        int64_t{0},
        int64_t{1},
        int64_t{0},
        int64_t{88},
        int64_t{9},
        int64_t{9},
        int64_t{-1}
      ),
      mov_rm(int64_t{0}, int64_t{2}, int64_t{88})
    ),
    int64_t{10},
    int64_t{0}
  );
  const auto as = xa_r4x_macc_avx_st1(a3);
  const auto a0 = xa_r4x_st32s(
    xa_r4x_st32s(
      xa_r4x_st32s(
        as,
        int64_t{0},
        int64_t{0},
        sexp(int64_t{100925952}, int64_t{235670024}, int64_t{-2139062144}, int64_t{-2139062144})
      ),
      int64_t{0},
      int64_t{16},
      sexp(int64_t{33685504}, int64_t{101057540}, int64_t{168429576}, int64_t{235801612})
    ),
    int64_t{0},
    int64_t{32},
    sexp(
      int64_t{201851904},
      int64_t{-2139062144},
      int64_t{-2139062144},
      int64_t{-2139062144}
    )
  );
  const auto a1 = xa_r4x_vxmm_mem(
    xa_r4x_vxmm_mem(
      xa_r4x_vxmm_mem(a0, nullptr, int64_t{6}, int64_t{4}, int64_t{0}),
      nullptr,
      int64_t{7},
      int64_t{4},
      int64_t{16}
    ),
    nullptr,
    int64_t{8},
    int64_t{4},
    int64_t{32}
  );
  const auto a4 = xa_asm(
    xa_r4x_vex(
      xa_r4x_vex(
        xa_asm(
          a1,
          mov_rm(int64_t{0}, int64_t{6}, int64_t{0}),
          mov_mr(int64_t{4}, int64_t{80}, int64_t{0}),
          mov_rm(int64_t{0}, int64_t{6}, int64_t{8}),
          mov_mr(int64_t{4}, int64_t{88}, int64_t{0}),
          mov_rm(int64_t{0}, int64_t{6}, int64_t{16}),
          mov_mr(int64_t{4}, int64_t{96}, int64_t{0}),
          mov_rm(int64_t{0}, int64_t{6}, int64_t{24}),
          mov_mr(int64_t{4}, int64_t{104}, int64_t{0}),
          label(int64_t{1})
        ),
        int64_t{1},
        int64_t{0},
        int64_t{1},
        int64_t{0},
        int64_t{111},
        int64_t{0},
        int64_t{9},
        int64_t{-1}
      ),
      int64_t{1},
      int64_t{0},
      int64_t{1},
      int64_t{0},
      int64_t{111},
      int64_t{1},
      int64_t{9},
      int64_t{-1}
    ),
    xor_rr(int64_t{9}, int64_t{9}),
    label(int64_t{2}),
    mov_rr(int64_t{0}, int64_t{9}),
    shl_ri(int64_t{0}, int64_t{3}),
    add_rr(int64_t{0}, int64_t{4}),
    mov_rm(int64_t{11}, int64_t{0}, int64_t{80}),
    mov_rr(int64_t{0}, int64_t{9}),
    shl_ri(int64_t{0}, int64_t{3}),
    add_rr(int64_t{0}, int64_t{2}),
    mov_rm(int64_t{10}, int64_t{0}, int64_t{48})
  );
  const auto a5 = xa_r4x_macc_load_avx(a4);
  const auto a6 = xa_asm(
    a5,
    mov_rr(int64_t{0}, int64_t{9}),
    shl_ri(int64_t{0}, int64_t{3}),
    add_rr(int64_t{0}, int64_t{4}),
    mov_mr(int64_t{0}, int64_t{80}, int64_t{11}),
    mov_rr(int64_t{0}, int64_t{9}),
    shl_ri(int64_t{0}, int64_t{3}),
    add_rr(int64_t{0}, int64_t{2}),
    mov_rm(int64_t{0}, int64_t{0}, int64_t{16})
  );
  const auto a7 = xa_r4x_vex(
    xa_r4x_vmovq_xr(a6, int64_t{5}, int64_t{0}),
    int64_t{2},
    int64_t{0},
    int64_t{1},
    int64_t{0},
    int64_t{88},
    int64_t{5},
    int64_t{5},
    int64_t{-1}
  );
  const auto a8 = xa_r4x_vex(
    xa_r4x_vex(
      xa_r4x_vex(
        a7,
        int64_t{2},
        int64_t{0},
        int64_t{1},
        int64_t{0},
        int64_t{49},
        int64_t{3},
        int64_t{2},
        int64_t{-1}
      ),
      int64_t{2},
      int64_t{0},
      int64_t{1},
      int64_t{3},
      int64_t{64},
      int64_t{3},
      int64_t{5},
      int64_t{-1}
    ),
    int64_t{1},
    int64_t{0},
    int64_t{1},
    int64_t{0},
    int64_t{254},
    int64_t{0},
    int64_t{3},
    int64_t{-1}
  );
  const auto a9 = xa_r4x_vex(
    xa_r4x_vex(
      xa_r4x_vex(
        xa_r4x_vex(
          a8,
          int64_t{1},
          int64_t{0},
          int64_t{0},
          int64_t{4},
          int64_t{115},
          int64_t{3},
          int64_t{2},
          int64_t{8}
        ),
        int64_t{2},
        int64_t{0},
        int64_t{1},
        int64_t{0},
        int64_t{49},
        int64_t{4},
        int64_t{4},
        int64_t{-1}
      ),
      int64_t{2},
      int64_t{0},
      int64_t{1},
      int64_t{4},
      int64_t{64},
      int64_t{4},
      int64_t{5},
      int64_t{-1}
    ),
    int64_t{1},
    int64_t{0},
    int64_t{1},
    int64_t{1},
    int64_t{254},
    int64_t{1},
    int64_t{4},
    int64_t{-1}
  );
  const auto aa = xa_asm(
    a9,
    add_ri(int64_t{9}, int64_t{1}),
    mov_rm(int64_t{0}, int64_t{2}, int64_t{0}),
    cmp_rr(int64_t{9}, int64_t{0}),
    jcc("b", int64_t{2})
  );
  const auto ab = xa_r4x_vex(
    xa_r4x_vex(
      xa_r4x_vex(
        xa_r4x_vex(
          xa_r4x_vex(
            xa_r4x_vex(
              aa,
              int64_t{1},
              int64_t{0},
              int64_t{1},
              int64_t{0},
              int64_t{226},
              int64_t{0},
              int64_t{10},
              int64_t{-1}
            ),
            int64_t{1},
            int64_t{0},
            int64_t{1},
            int64_t{1},
            int64_t{226},
            int64_t{1},
            int64_t{10},
            int64_t{-1}
          ),
          int64_t{1},
          int64_t{0},
          int64_t{1},
          int64_t{0},
          int64_t{107},
          int64_t{0},
          int64_t{1},
          int64_t{-1}
        ),
        int64_t{3},
        int64_t{1},
        int64_t{1},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{216}
      ),
      int64_t{1},
      int64_t{0},
      int64_t{1},
      int64_t{0},
      int64_t{103},
      int64_t{0},
      int64_t{0},
      int64_t{-1}
    ),
    int64_t{3},
    int64_t{1},
    int64_t{1},
    int64_t{0},
    int64_t{0},
    int64_t{0},
    int64_t{0},
    int64_t{216}
  );
  return xa_asm(
    xa_r4x_vxmm_mem(ab, true, int64_t{0}, int64_t{7}, int64_t{0}),
    add_ri(int64_t{7}, int64_t{16}),
    sub_ri(int64_t{1}, int64_t{16}),
    jcc("ne", int64_t{1}),
    vzeroupper(),
    jmp(int64_t{29})
  );
}

/// Emit SSSE3 narrow-coeff body for `rt_r4_macc_u8_hw` (mode==1, |c_k| <= 32767, 16 B/iter via 2x8B pmaddwd).
// local
[[nodiscard]] AlVal xa_r4x_macc_sse_body(auto acc) {
  const auto a0 = xa_asm(
    acc,
    label(int64_t{20}),
    mov_rm(int64_t{0}, int64_t{6}, int64_t{0}),
    mov_mr(int64_t{4}, int64_t{80}, int64_t{0}),
    mov_rm(int64_t{0}, int64_t{6}, int64_t{8}),
    mov_mr(int64_t{4}, int64_t{88}, int64_t{0}),
    mov_rm(int64_t{0}, int64_t{6}, int64_t{16}),
    mov_mr(int64_t{4}, int64_t{96}, int64_t{0}),
    mov_rm(int64_t{0}, int64_t{6}, int64_t{24}),
    mov_mr(int64_t{4}, int64_t{104}, int64_t{0}),
    mov_rm(int64_t{0}, int64_t{2}, int64_t{80}),
    movq_xr(int64_t{9}, int64_t{0}),
    pshufd_xxi(int64_t{9}, int64_t{9}, int64_t{0}),
    mov_rm(int64_t{0}, int64_t{2}, int64_t{88}),
    movq_xr(int64_t{10}, int64_t{0}),
    pxor_xx(int64_t{11}, int64_t{11}),
    label(int64_t{21}),
    movdqa_xx(int64_t{0}, int64_t{9}),
    movdqa_xx(int64_t{1}, int64_t{9}),
    xor_rr(int64_t{9}, int64_t{9}),
    label(int64_t{22}),
    mov_rr(int64_t{0}, int64_t{9}),
    shl_ri(int64_t{0}, int64_t{3}),
    add_rr(int64_t{0}, int64_t{4}),
    mov_rm(int64_t{11}, int64_t{0}, int64_t{80}),
    mov_rr(int64_t{0}, int64_t{9}),
    shl_ri(int64_t{0}, int64_t{3}),
    add_rr(int64_t{0}, int64_t{2}),
    mov_rm(int64_t{10}, int64_t{0}, int64_t{48}),
    xor_rr(int64_t{0}, int64_t{0}),
    label(int64_t{23}),
    cmp_ri(int64_t{10}, int64_t{0}),
    jcc("e", int64_t{24}),
    cmp_ri(int64_t{10}, int64_t{0}),
    jcc("g", int64_t{25}),
    mov_rr(int64_t{3}, int64_t{0}),
    shr_ri(int64_t{3}, int64_t{1}),
    cmp_ri(int64_t{10}, int64_t{-4}),
    jcc("ne", int64_t{26}),
    add_rr(int64_t{3}, int64_t{3}),
    jmp(int64_t{26}),
    label(int64_t{24}),
    xor_rr(int64_t{3}, int64_t{3}),
    jmp(int64_t{26}),
    label(int64_t{25}),
    mov_rr(int64_t{3}, int64_t{0}),
    imul_rr(int64_t{3}, int64_t{10}),
    label(int64_t{26}),
    add_rr(int64_t{3}, int64_t{11}),
    movzx_rm8(int64_t{3}, int64_t{3}, int64_t{0}),
    mov_mr8(int64_t{4}, int64_t{64}, int64_t{3}),
    add_ri(int64_t{4}, int64_t{1}),
    add_ri(int64_t{0}, int64_t{1}),
    cmp_ri(int64_t{0}, int64_t{8}),
    jcc("b", int64_t{23}),
    sub_ri(int64_t{4}, int64_t{8}),
    cmp_ri(int64_t{10}, int64_t{0}),
    jcc("e", int64_t{27}),
    cmp_ri(int64_t{10}, int64_t{0}),
    jcc("g", int64_t{28}),
    mov_ri(int64_t{3}, int64_t{4}),
    cmp_ri(int64_t{10}, int64_t{-4}),
    jcc("ne", int64_t{30}),
    mov_ri(int64_t{3}, int64_t{8}),
    label(int64_t{30}),
    add_rr(int64_t{11}, int64_t{3}),
    jmp(int64_t{27}),
    label(int64_t{28}),
    mov_rr(int64_t{3}, int64_t{10}),
    shl_ri(int64_t{3}, int64_t{3}),
    add_rr(int64_t{11}, int64_t{3}),
    label(int64_t{27}),
    mov_rr(int64_t{0}, int64_t{9}),
    shl_ri(int64_t{0}, int64_t{3}),
    add_rr(int64_t{0}, int64_t{4}),
    mov_mr(int64_t{0}, int64_t{80}, int64_t{11}),
    mov_rr(int64_t{0}, int64_t{9}),
    shl_ri(int64_t{0}, int64_t{3}),
    add_rr(int64_t{0}, int64_t{2}),
    mov_rm(int64_t{0}, int64_t{0}, int64_t{16}),
    and_ri(int64_t{0}, int64_t{65535}),
    movq_xr(int64_t{5}, int64_t{0}),
    pshufd_xxi(int64_t{5}, int64_t{5}, int64_t{0})
  );
  const auto a2 = xa_r4x_sse2(
    xa_asm(a0, movdqu_xm(int64_t{2}, int64_t{4}, int64_t{64})),
    int64_t{96},
    int64_t{2},
    int64_t{11}
  );
  const auto a3 = xa_r4x_sse2(
    xa_r4x_sse2(
      xa_r4x_sse2(
        xa_asm(a2, movdqa_xx(int64_t{3}, int64_t{2})),
        int64_t{97},
        int64_t{3},
        int64_t{11}
      ),
      int64_t{245},
      int64_t{3},
      int64_t{5}
    ),
    int64_t{254},
    int64_t{0},
    int64_t{3}
  );
  const auto a4 = xa_r4x_sse2(
    xa_r4x_sse2(
      xa_r4x_sse2(a3, int64_t{105}, int64_t{2}, int64_t{11}),
      int64_t{245},
      int64_t{2},
      int64_t{5}
    ),
    int64_t{254},
    int64_t{1},
    int64_t{2}
  );
  const auto a5 = xa_asm(
    a4,
    add_ri(int64_t{9}, int64_t{1}),
    mov_rm(int64_t{0}, int64_t{2}, int64_t{0}),
    cmp_rr(int64_t{9}, int64_t{0}),
    jcc("b", int64_t{22})
  );
  const auto a6 = xa_r4x_sse2(
    xa_r4x_sse2(
      xa_r4x_sse2(
        xa_r4x_sse2(a5, int64_t{226}, int64_t{0}, int64_t{10}),
        int64_t{226},
        int64_t{1},
        int64_t{10}
      ),
      int64_t{107},
      int64_t{0},
      int64_t{1}
    ),
    int64_t{103},
    int64_t{0},
    int64_t{0}
  );
  return xa_asm(
    xa_r4x_movq_mx(a6, int64_t{7}, int64_t{0}),
    add_ri(int64_t{7}, int64_t{8}),
    sub_ri(int64_t{1}, int64_t{8}),
    jcc("ne", int64_t{21})
  );
}

/// Emit `rt_r4_macc_u8_hw(rdi=dst, rsi=ptrs, rdx=spec, rcx=cnt16, r8=mode) -> rax=0`.
// local
[[nodiscard]] AlVal xa_r4x_macc_u8_ir() {
  const auto a0 = xa_asm(
    nullptr,
    label("rt_r4_macc_u8_hw"),
    push(int64_t{3}),
    sub_ri(int64_t{4}, int64_t{120}),
    cmp_ri(int64_t{8}, int64_t{2}),
    jcc("ne", int64_t{20})
  );
  const auto a1 = xa_r4x_macc_sse_body(xa_r4x_macc_avx_body(a0));
  return al_reverse(xa_asm(
    a1,
    label(int64_t{29}),
    xor_rr(int64_t{0}, int64_t{0}),
    add_ri(int64_t{4}, int64_t{120}),
    pop(int64_t{3}),
    ret()
  ));
}

/// Emit `rt_r4_resample_h_hw(rdi=dst16, rsi=src, rdx=tidx, rcx=tw, r8=toff, r9=params) -> rax=0`.
/// AVX2 ch==4 horizontal resampler with exact 64-bit `vpmuldq`/`vpaddq` accumulators + deterministic clamp_i32.
// local
[[nodiscard]] AlVal xa_r4x_resample_h_ir() {
  const auto a0 = xa_asm(
    nullptr,
    label("rt_r4_resample_h_hw"),
    push(int64_t{3}),
    push(int64_t{12}),
    push(int64_t{13}),
    push(int64_t{14}),
    push(int64_t{15}),
    sub_ri(int64_t{4}, int64_t{40}),
    mov_rr(int64_t{12}, int64_t{7}),
    mov_rr(int64_t{13}, int64_t{6}),
    mov_rr(int64_t{14}, int64_t{2}),
    mov_rr(int64_t{15}, int64_t{1}),
    mov_rr(int64_t{3}, int64_t{9}),
    xor_rr(int64_t{10}, int64_t{10}),
    label(int64_t{1}),
    mov_rm(int64_t{0}, int64_t{3}, int64_t{0}),
    cmp_rr(int64_t{10}, int64_t{0}),
    jcc("ae", int64_t{9}),
    mov_rr(int64_t{0}, int64_t{10}),
    shl_ri(int64_t{0}, int64_t{3}),
    add_rr(int64_t{0}, int64_t{8}),
    mov_rm(int64_t{11}, int64_t{0}, int64_t{0}),
    mov_rm(int64_t{9}, int64_t{0}, int64_t{8})
  );
  const auto a1 = xa_asm(
    xa_r4x_vex(
      a0,
      int64_t{1},
      int64_t{0},
      int64_t{1},
      int64_t{0},
      int64_t{239},
      int64_t{0},
      int64_t{0},
      int64_t{-1}
    ),
    label(int64_t{2}),
    cmp_rr(int64_t{11}, int64_t{9}),
    jcc("ae", int64_t{3}),
    mov_rr(int64_t{0}, int64_t{11}),
    shl_ri(int64_t{0}, int64_t{3}),
    add_rr(int64_t{0}, int64_t{14}),
    mov_rm(int64_t{0}, int64_t{0}, int64_t{0}),
    shl_ri(int64_t{0}, int64_t{2}),
    add_rr(int64_t{0}, int64_t{13})
  );
  const auto a2 = xa_r4x_vex(
    xa_r4x_vex(
      xa_r4x_vmovd_xm(a1, int64_t{1}, int64_t{0}),
      int64_t{2},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{49},
      int64_t{1},
      int64_t{1},
      int64_t{-1}
    ),
    int64_t{2},
    int64_t{0},
    int64_t{1},
    int64_t{0},
    int64_t{37},
    int64_t{1},
    int64_t{1},
    int64_t{-1}
  );
  const auto a3 = xa_asm(
    a2,
    mov_rr(int64_t{0}, int64_t{11}),
    shl_ri(int64_t{0}, int64_t{3}),
    add_rr(int64_t{0}, int64_t{15}),
    mov_rm(int64_t{0}, int64_t{0}, int64_t{0})
  );
  const auto a4 = xa_r4x_vex(
    xa_r4x_vex(
      xa_r4x_vex(
        xa_r4x_vmovq_xr(a3, int64_t{2}, int64_t{0}),
        int64_t{2},
        int64_t{0},
        int64_t{1},
        int64_t{0},
        int64_t{89},
        int64_t{2},
        int64_t{2},
        int64_t{-1}
      ),
      int64_t{2},
      int64_t{0},
      int64_t{1},
      int64_t{1},
      int64_t{40},
      int64_t{1},
      int64_t{2},
      int64_t{-1}
    ),
    int64_t{1},
    int64_t{0},
    int64_t{1},
    int64_t{0},
    int64_t{212},
    int64_t{0},
    int64_t{1},
    int64_t{-1}
  );
  const auto a5 = xa_asm(
    a4,
    add_ri(int64_t{11}, int64_t{1}),
    jmp(int64_t{2}),
    label(int64_t{3}),
    vmovdqu_my(int64_t{4}, int64_t{0}, int64_t{0}),
    xor_rr(int64_t{11}, int64_t{11}),
    label(int64_t{4}),
    mov_rr(int64_t{0}, int64_t{11}),
    shl_ri(int64_t{0}, int64_t{3}),
    add_rr(int64_t{0}, int64_t{4}),
    mov_rm(int64_t{0}, int64_t{0}, int64_t{0}),
    mov_rm(int64_t{1}, int64_t{3}, int64_t{16}),
    cmp_ri(int64_t{1}, int64_t{0}),
    jcc("ne", int64_t{5}),
    mov_rm(int64_t{1}, int64_t{3}, int64_t{24}),
    add_rr(int64_t{0}, int64_t{1}),
    mov_rm(int64_t{1}, int64_t{3}, int64_t{32}),
    sar_rcl(int64_t{0}),
    jmp(int64_t{6}),
    label(int64_t{5}),
    shl_ri(int64_t{0}, int64_t{8}),
    mov_rm(int64_t{1}, int64_t{3}, int64_t{24}),
    add_rr(int64_t{0}, int64_t{1}),
    xor_rr(int64_t{2}, int64_t{2}),
    mov_rm(int64_t{1}, int64_t{3}, int64_t{32}),
    div_r(int64_t{1}),
    label(int64_t{6}),
    mov_ri(int64_t{1}, int64_t{-2147483648}),
    cmp_rr(int64_t{0}, int64_t{1}),
    cmovcc("l", int64_t{0}, int64_t{1}),
    mov_ri(int64_t{1}, int64_t{2147483647}),
    cmp_rr(int64_t{0}, int64_t{1}),
    cmovcc("g", int64_t{0}, int64_t{1}),
    mov_rr(int64_t{1}, int64_t{10}),
    shl_ri(int64_t{1}, int64_t{2}),
    add_rr(int64_t{1}, int64_t{11}),
    shl_ri(int64_t{1}, int64_t{2}),
    add_rr(int64_t{1}, int64_t{12}),
    mov_mr32(int64_t{1}, int64_t{0}, int64_t{0}),
    add_ri(int64_t{11}, int64_t{1}),
    cmp_ri(int64_t{11}, int64_t{4}),
    jcc("b", int64_t{4}),
    add_ri(int64_t{10}, int64_t{1}),
    jmp(int64_t{1})
  );
  return al_reverse(xa_asm(
    a5,
    label(int64_t{9}),
    vzeroupper(),
    xor_rr(int64_t{0}, int64_t{0}),
    add_ri(int64_t{4}, int64_t{40}),
    pop(int64_t{15}),
    pop(int64_t{14}),
    pop(int64_t{13}),
    pop(int64_t{12}),
    pop(int64_t{3}),
    ret()
  ));
}

/// Emit `rt_r4_resample_v16_hw(rdi=dst, rsi=hbuf, rdx=hstr, rcx=tidx, r8=tw, r9=desc) -> rax=0`.
/// AVX2 vertical resampler with exact 64-bit `vpmovsxdq`+`vpmuldq`+`vpaddq` accumulators for all i32 hbuf values.
// local
[[nodiscard]] AlVal xa_r4x_resample_v16_ir() {
  const auto a0 = xa_asm(
    nullptr,
    label("rt_r4_resample_v16_hw"),
    push(int64_t{3}),
    push(int64_t{12}),
    push(int64_t{13}),
    push(int64_t{14}),
    push(int64_t{15}),
    sub_ri(int64_t{4}, int64_t{40}),
    mov_rr(int64_t{12}, int64_t{7}),
    mov_rr(int64_t{13}, int64_t{6}),
    mov_rr(int64_t{14}, int64_t{1}),
    mov_rr(int64_t{15}, int64_t{8}),
    mov_rr(int64_t{3}, int64_t{9}),
    mov_mr(int64_t{4}, int64_t{32}, int64_t{2}),
    xor_rr(int64_t{10}, int64_t{10}),
    label(int64_t{1}),
    mov_rm(int64_t{0}, int64_t{3}, int64_t{8}),
    cmp_rr(int64_t{10}, int64_t{0}),
    jcc("ae", int64_t{9}),
    mov_rm(int64_t{11}, int64_t{3}, int64_t{16}),
    mov_rm(int64_t{9}, int64_t{3}, int64_t{24})
  );
  const auto a1 = xa_asm(
    xa_r4x_vex(
      a0,
      int64_t{1},
      int64_t{0},
      int64_t{1},
      int64_t{0},
      int64_t{239},
      int64_t{0},
      int64_t{0},
      int64_t{-1}
    ),
    label(int64_t{2}),
    cmp_rr(int64_t{11}, int64_t{9}),
    jcc("ae", int64_t{3}),
    mov_rr(int64_t{0}, int64_t{11}),
    shl_ri(int64_t{0}, int64_t{3}),
    add_rr(int64_t{0}, int64_t{14}),
    mov_rm(int64_t{0}, int64_t{0}, int64_t{0}),
    mov_rm(int64_t{1}, int64_t{3}, int64_t{32}),
    sub_rr(int64_t{0}, int64_t{1}),
    mov_rm(int64_t{1}, int64_t{4}, int64_t{32}),
    imul_rr(int64_t{0}, int64_t{1}),
    add_rr(int64_t{0}, int64_t{10}),
    shl_ri(int64_t{0}, int64_t{2}),
    add_rr(int64_t{0}, int64_t{13})
  );
  const auto a2 = xa_r4x_vex(
    xa_r4x_vxmm_mem(a1, nullptr, int64_t{1}, int64_t{0}, int64_t{0}),
    int64_t{2},
    int64_t{0},
    int64_t{1},
    int64_t{0},
    int64_t{37},
    int64_t{1},
    int64_t{1},
    int64_t{-1}
  );
  const auto a3 = xa_asm(
    a2,
    mov_rr(int64_t{0}, int64_t{11}),
    shl_ri(int64_t{0}, int64_t{3}),
    add_rr(int64_t{0}, int64_t{15}),
    mov_rm(int64_t{0}, int64_t{0}, int64_t{0})
  );
  const auto a4 = xa_r4x_vex(
    xa_r4x_vex(
      xa_r4x_vex(
        xa_r4x_vmovq_xr(a3, int64_t{2}, int64_t{0}),
        int64_t{2},
        int64_t{0},
        int64_t{1},
        int64_t{0},
        int64_t{89},
        int64_t{2},
        int64_t{2},
        int64_t{-1}
      ),
      int64_t{2},
      int64_t{0},
      int64_t{1},
      int64_t{1},
      int64_t{40},
      int64_t{1},
      int64_t{2},
      int64_t{-1}
    ),
    int64_t{1},
    int64_t{0},
    int64_t{1},
    int64_t{0},
    int64_t{212},
    int64_t{0},
    int64_t{1},
    int64_t{-1}
  );
  const auto a5 = xa_asm(
    a4,
    add_ri(int64_t{11}, int64_t{1}),
    jmp(int64_t{2}),
    label(int64_t{3}),
    vmovdqu_my(int64_t{4}, int64_t{0}, int64_t{0}),
    xor_rr(int64_t{11}, int64_t{11}),
    label(int64_t{4}),
    mov_rr(int64_t{0}, int64_t{11}),
    shl_ri(int64_t{0}, int64_t{3}),
    add_rr(int64_t{0}, int64_t{4}),
    mov_rm(int64_t{0}, int64_t{0}, int64_t{0}),
    mov_rm(int64_t{1}, int64_t{3}, int64_t{48}),
    add_rr(int64_t{0}, int64_t{1}),
    mov_rm(int64_t{1}, int64_t{3}, int64_t{40}),
    cmp_ri(int64_t{1}, int64_t{0}),
    jcc("ne", int64_t{5}),
    mov_rm(int64_t{1}, int64_t{3}, int64_t{56}),
    sar_rcl(int64_t{0}),
    jmp(int64_t{7}),
    label(int64_t{5}),
    cmp_ri(int64_t{0}, int64_t{0}),
    jcc("g", int64_t{6}),
    xor_rr(int64_t{0}, int64_t{0}),
    jmp(int64_t{7}),
    label(int64_t{6}),
    xor_rr(int64_t{2}, int64_t{2}),
    mov_rm(int64_t{1}, int64_t{3}, int64_t{56}),
    div_r(int64_t{1}),
    label(int64_t{7}),
    xor_rr(int64_t{1}, int64_t{1}),
    cmp_ri(int64_t{0}, int64_t{0}),
    cmovcc("l", int64_t{0}, int64_t{1}),
    mov_ri(int64_t{1}, int64_t{255}),
    cmp_ri(int64_t{0}, int64_t{255}),
    cmovcc("g", int64_t{0}, int64_t{1}),
    mov_rr(int64_t{1}, int64_t{10}),
    add_rr(int64_t{1}, int64_t{11}),
    add_rr(int64_t{1}, int64_t{12}),
    mov_mr8(int64_t{1}, int64_t{0}, int64_t{0}),
    add_ri(int64_t{11}, int64_t{1}),
    cmp_ri(int64_t{11}, int64_t{4}),
    jcc("b", int64_t{4}),
    add_ri(int64_t{10}, int64_t{4}),
    jmp(int64_t{1})
  );
  return al_reverse(xa_asm(
    a5,
    label(int64_t{9}),
    vzeroupper(),
    xor_rr(int64_t{0}, int64_t{0}),
    add_ri(int64_t{4}, int64_t{40}),
    pop(int64_t{15}),
    pop(int64_t{14}),
    pop(int64_t{13}),
    pop(int64_t{12}),
    pop(int64_t{3}),
    ret()
  ));
}

/// Dispatch R4 hand-assembled x86-64 SysV `x64-hw-leaf` routines by name (returns nil if not an R4 leaf).
[[nodiscard]] AlVal xa_x64_r4_media_leaf_ir(auto fname) {
  if (al_equal(fname, "rt_r4_byte_op_hw")) {
    return xa_r4x_byte_op_ir();
  } else if (al_equal(fname, "rt_r4_swizzle4_hw")) {
    return xa_r4x_swizzle4_ir();
  } else if (al_equal(fname, "rt_r4_deinterleave_hw")) {
    return xa_r4x_deinterleave_ir();
  } else if (al_equal(fname, "rt_r4_interleave_hw")) {
    return xa_r4x_interleave_ir();
  } else if (al_equal(fname, "rt_r4_macc_u8_hw")) {
    return xa_r4x_macc_u8_ir();
  } else if (al_equal(fname, "rt_r4_resample_h_hw")) {
    return xa_r4x_resample_h_ir();
  } else if (al_equal(fname, "rt_r4_resample_v16_hw")) {
    return xa_r4x_resample_v16_ir();
  } else if (al_equal(fname, "rt_w1x_eq_bytes_avx_val")) {
    return xa_r4x_eq_bytes_avx_val_ir();
  } else {
    return xa_x64_r5_media_leaf_ir(fname);
  }
}

/// Emit legacy `pclmulqdq dst, src, imm8` (`66 [REX] 0F 3A 44 ModRM imm8`).
// local
[[nodiscard]] AlVal xa_crcx_pclmul(auto acc, auto dst, auto src, auto imm) {
  const auto rex = xa_r4x_rex(dst, src);
  const auto m = xa_r4x_mrm(dst, src);
  return xa_r4x_raw(
    acc,
    al_if((rex == int64_t{0}), [&]() { return al_list(int64_t{102}, int64_t{15}, int64_t{58}, int64_t{68}, m, imm); }, [&]() { return al_list(int64_t{102}, rex, int64_t{15}, int64_t{58}, int64_t{68}, m, imm); })
  );
}

/// Emit 3-byte VEX `vpclmulqdq dst, src1, src2, imm8` (`l = 0` for XMM, `l = 1` for YMM).
// local
[[nodiscard]] AlVal xa_crcx_vpclmul(auto acc, auto l, auto dst, auto src1, auto src2, auto imm) {
  return xa_r4x_vex(acc, int64_t{3}, int64_t{0}, l, src1, int64_t{68}, dst, src2, imm);
}

/// Emit 3-byte VEX `vpxor ymm_dst, ymm_src, [base + disp]` (`base` != rsp/rbp/r12/r13, `-128 <= disp <= 127`).
// local
[[nodiscard]] AlVal xa_crcx_vpxor_ym(auto acc, auto dst, auto src, auto base, auto disp) {
  const auto r_inv = ((dst >= int64_t{8}) ? int64_t{0} : int64_t{128});
  const auto b_inv = ((base >= int64_t{8}) ? int64_t{0} : int64_t{32});
  const auto b1 = (r_inv + int64_t{64} + b_inv + int64_t{1});
  const auto b2 = (((int64_t{15} - src) * int64_t{8}) + int64_t{5});
  if (disp == int64_t{0}) {
    return xa_r4x_raw(
      acc,
      al_list(
        int64_t{196},
        b1,
        b2,
        int64_t{239},
        ((al_mod(dst, int64_t{8}) * int64_t{8}) + al_mod(base, int64_t{8}))
      )
    );
  } else {
    return xa_r4x_raw(
      acc,
      al_list(
        int64_t{196},
        b1,
        b2,
        int64_t{239},
        (int64_t{64} + (al_mod(dst, int64_t{8}) * int64_t{8}) + al_mod(base, int64_t{8})),
        al_mod((disp + int64_t{256}), int64_t{256})
      )
    );
  }
}

/// Emit 3-byte VEX `vptest ymm_a, ymm_b` (`ZF=1` iff `(ymm_a & ymm_b) == 0`; `mmmmm=0F38(2), W=0, L=1, pp=66(1)`).
// local
[[nodiscard]] AlVal xa_r4x_vptest_yy(auto acc, auto a, auto b) {
  return xa_r4x_vex(
    acc,
    int64_t{2},
    int64_t{0},
    int64_t{1},
    int64_t{0},
    int64_t{23},
    a,
    b,
    int64_t{-1}
  );
}

/// Emit `rt_w1x_eq_bytes_avx_val(rdi=a, rsi=b, rdx=n >= 64) -> rax=rt_val_t/7` (SysV x86-64 `x64-hw-leaf`).
/// Zero-peel fast entry when `a` is 32B-aligned and `n >= 256` with exact-multiple early exit; otherwise checks head 32B,
/// aligns `a` to 32B, streams 256B/iter memory-fused 8x `vpxor` + `vptest`, then straight-line 128B/64B/32B + final 32B tail.
// local
[[nodiscard]] AlVal xa_r4x_eq_bytes_avx_val_ir() {
  const auto a0 = xa_asm(
    nullptr,
    align16(),
    label("rt_w1x_eq_bytes_avx_val"),
    test_ri(int64_t{7}, int64_t{31}),
    jcc("ne", int64_t{9}),
    cmp_ri(int64_t{2}, int64_t{256}),
    jcc("b", int64_t{9}),
    add_ri(int64_t{7}, int64_t{128}),
    add_ri(int64_t{6}, int64_t{128})
  );
  const auto a1 = xa_asm(
    al_cons(sexp(int64_t{191}), a0),
    label(int64_t{1}),
    vmovdqu_ym(int64_t{1}, int64_t{7}, int64_t{-128})
  );
  const auto a2 = xa_asm(
    xa_crcx_vpxor_ym(a1, int64_t{1}, int64_t{1}, int64_t{6}, int64_t{-128}),
    vmovdqu_ym(int64_t{2}, int64_t{7}, int64_t{-96})
  );
  const auto a3 = xa_asm(
    xa_crcx_vpxor_ym(a2, int64_t{2}, int64_t{2}, int64_t{6}, int64_t{-96}),
    vpor_yyy(int64_t{1}, int64_t{1}, int64_t{2}),
    vmovdqu_ym(int64_t{2}, int64_t{7}, int64_t{-64})
  );
  const auto a4 = xa_asm(
    xa_crcx_vpxor_ym(a3, int64_t{2}, int64_t{2}, int64_t{6}, int64_t{-64}),
    vmovdqu_ym(int64_t{3}, int64_t{7}, int64_t{-32})
  );
  const auto a5 = xa_asm(
    xa_crcx_vpxor_ym(a4, int64_t{3}, int64_t{3}, int64_t{6}, int64_t{-32}),
    vpor_yyy(int64_t{2}, int64_t{2}, int64_t{3}),
    vpor_yyy(int64_t{1}, int64_t{1}, int64_t{2}),
    vmovdqu_ym(int64_t{2}, int64_t{7}, int64_t{0})
  );
  const auto a6 = xa_asm(
    xa_crcx_vpxor_ym(a5, int64_t{2}, int64_t{2}, int64_t{6}, int64_t{0}),
    vmovdqu_ym(int64_t{3}, int64_t{7}, int64_t{32})
  );
  const auto a7 = xa_asm(
    xa_crcx_vpxor_ym(a6, int64_t{3}, int64_t{3}, int64_t{6}, int64_t{32}),
    vpor_yyy(int64_t{2}, int64_t{2}, int64_t{3}),
    vmovdqu_ym(int64_t{3}, int64_t{7}, int64_t{64})
  );
  const auto a8 = xa_asm(
    xa_crcx_vpxor_ym(a7, int64_t{3}, int64_t{3}, int64_t{6}, int64_t{64}),
    vmovdqu_ym(int64_t{4}, int64_t{7}, int64_t{96})
  );
  const auto a9a = xa_asm(
    xa_r4x_vptest_yy(
      xa_asm(
        xa_crcx_vpxor_ym(a8, int64_t{4}, int64_t{4}, int64_t{6}, int64_t{96}),
        vpor_yyy(int64_t{3}, int64_t{3}, int64_t{4}),
        vpor_yyy(int64_t{2}, int64_t{2}, int64_t{3}),
        vpor_yyy(int64_t{1}, int64_t{1}, int64_t{2})
      ),
      int64_t{1},
      int64_t{1}
    ),
    jcc("ne", int64_t{5}),
    add_ri(int64_t{7}, int64_t{256}),
    add_ri(int64_t{6}, int64_t{256}),
    sub_ri(int64_t{2}, int64_t{256}),
    cmp_ri(int64_t{2}, int64_t{256}),
    jcc("ae", int64_t{1}),
    test_rr(int64_t{2}, int64_t{2}),
    jcc("e", int64_t{6}),
    sub_ri(int64_t{7}, int64_t{128}),
    sub_ri(int64_t{6}, int64_t{128}),
    jmp(int64_t{3}),
    label(int64_t{9}),
    vmovdqu_ym(int64_t{1}, int64_t{7}, int64_t{0})
  );
  const auto a9 = xa_asm(
    xa_r4x_vptest_yy(
      xa_crcx_vpxor_ym(a9a, int64_t{1}, int64_t{1}, int64_t{6}, int64_t{0}),
      int64_t{1},
      int64_t{1}
    ),
    jcc("ne", int64_t{5}),
    mov_rr(int64_t{1}, int64_t{7}),
    and_ri(int64_t{1}, int64_t{31}),
    mov_ri(int64_t{10}, int64_t{32}),
    sub_rr(int64_t{10}, int64_t{1}),
    add_rr(int64_t{7}, int64_t{10}),
    add_rr(int64_t{6}, int64_t{10}),
    sub_rr(int64_t{2}, int64_t{10}),
    cmp_ri(int64_t{2}, int64_t{256}),
    jcc("b", int64_t{3}),
    add_ri(int64_t{7}, int64_t{128}),
    add_ri(int64_t{6}, int64_t{128}),
    jmp(int64_t{1}),
    label(int64_t{3}),
    mov_rr(int64_t{8}, int64_t{7}),
    add_rr(int64_t{8}, int64_t{2}),
    sub_ri(int64_t{8}, int64_t{32}),
    mov_rr(int64_t{9}, int64_t{6}),
    add_rr(int64_t{9}, int64_t{2}),
    sub_ri(int64_t{9}, int64_t{32}),
    cmp_ri(int64_t{2}, int64_t{128}),
    jcc("b", int64_t{7}),
    vmovdqu_ym(int64_t{1}, int64_t{7}, int64_t{0})
  );
  const auto a10 = xa_asm(
    xa_crcx_vpxor_ym(a9, int64_t{1}, int64_t{1}, int64_t{6}, int64_t{0}),
    vmovdqu_ym(int64_t{2}, int64_t{7}, int64_t{32})
  );
  const auto a11 = xa_asm(
    xa_crcx_vpxor_ym(a10, int64_t{2}, int64_t{2}, int64_t{6}, int64_t{32}),
    vpor_yyy(int64_t{1}, int64_t{1}, int64_t{2}),
    vmovdqu_ym(int64_t{2}, int64_t{7}, int64_t{64})
  );
  const auto a12 = xa_asm(
    xa_crcx_vpxor_ym(a11, int64_t{2}, int64_t{2}, int64_t{6}, int64_t{64}),
    vmovdqu_ym(int64_t{3}, int64_t{7}, int64_t{96})
  );
  const auto a13 = xa_asm(
    xa_r4x_vptest_yy(
      xa_asm(
        xa_crcx_vpxor_ym(a12, int64_t{3}, int64_t{3}, int64_t{6}, int64_t{96}),
        vpor_yyy(int64_t{2}, int64_t{2}, int64_t{3}),
        vpor_yyy(int64_t{1}, int64_t{1}, int64_t{2})
      ),
      int64_t{1},
      int64_t{1}
    ),
    jcc("ne", int64_t{5}),
    add_ri(int64_t{7}, int64_t{128}),
    add_ri(int64_t{6}, int64_t{128}),
    sub_ri(int64_t{2}, int64_t{128}),
    label(int64_t{7}),
    cmp_ri(int64_t{2}, int64_t{64}),
    jcc("b", int64_t{8}),
    vmovdqu_ym(int64_t{1}, int64_t{7}, int64_t{0})
  );
  const auto a14 = xa_asm(
    xa_crcx_vpxor_ym(a13, int64_t{1}, int64_t{1}, int64_t{6}, int64_t{0}),
    vmovdqu_ym(int64_t{2}, int64_t{7}, int64_t{32})
  );
  const auto a15 = xa_asm(
    xa_r4x_vptest_yy(
      xa_asm(
        xa_crcx_vpxor_ym(a14, int64_t{2}, int64_t{2}, int64_t{6}, int64_t{32}),
        vpor_yyy(int64_t{1}, int64_t{1}, int64_t{2})
      ),
      int64_t{1},
      int64_t{1}
    ),
    jcc("ne", int64_t{5}),
    add_ri(int64_t{7}, int64_t{64}),
    add_ri(int64_t{6}, int64_t{64}),
    sub_ri(int64_t{2}, int64_t{64}),
    label(int64_t{8}),
    cmp_ri(int64_t{2}, int64_t{32}),
    jcc("b", int64_t{4}),
    vmovdqu_ym(int64_t{1}, int64_t{7}, int64_t{0})
  );
  const auto aa = xa_asm(
    xa_r4x_vptest_yy(
      xa_crcx_vpxor_ym(a15, int64_t{1}, int64_t{1}, int64_t{6}, int64_t{0}),
      int64_t{1},
      int64_t{1}
    ),
    jcc("ne", int64_t{5}),
    sub_ri(int64_t{2}, int64_t{32}),
    label(int64_t{4}),
    test_rr(int64_t{2}, int64_t{2}),
    jcc("e", int64_t{6}),
    vmovdqu_ym(int64_t{1}, int64_t{8}, int64_t{0})
  );
  const auto ab = xa_asm(
    xa_r4x_vptest_yy(
      xa_crcx_vpxor_ym(aa, int64_t{1}, int64_t{1}, int64_t{9}, int64_t{0}),
      int64_t{1},
      int64_t{1}
    ),
    jcc("ne", int64_t{5}),
    label(int64_t{6}),
    vzeroupper(),
    mov_rrip(int64_t{0}, "rt_val_t"),
    mov_gsi64(int64_t{224}, int64_t{0}),
    ret(),
    label(int64_t{5}),
    vzeroupper(),
    mov_ri(int64_t{0}, int64_t{7}),
    mov_gsi64(int64_t{224}, int64_t{0}),
    ret()
  );
  return al_reverse(ab);
}

/// Load 128-bit `{lo64, hi64}` into legacy `xmm` via pure GPR moves + `punpcklqdq` (zero STLF; clobbers r9, tmp).
// local
[[nodiscard]] AlVal xa_crcx_load_xmm_q(auto acc, auto xmm, auto tmp, auto lo64, auto hi64) {
  return xa_asm(
    acc,
    mov_ri(int64_t{9}, lo64),
    movq_xr(xmm, int64_t{9}),
    mov_ri(int64_t{9}, hi64),
    movq_xr(tmp, int64_t{9}),
    punpcklqdq_xx(xmm, tmp)
  );
}

/// Broadcast 128-bit `{lo64, hi64}` into both lanes of `ymm` via VEX `vmovq` + `vpunpcklqdq` + `vinserti128` (clobbers r9, tmp).
// local
[[nodiscard]] AlVal xa_crcx_load_ymm_bcast(auto acc, auto ymm, auto tmp, auto lo64, auto hi64) {
  const auto a0 = xa_r4x_vmovq_xr(xa_asm(acc, mov_ri(int64_t{9}, lo64)), ymm, int64_t{9});
  const auto a1 = xa_r4x_vmovq_xr(xa_asm(a0, mov_ri(int64_t{9}, hi64)), tmp, int64_t{9});
  const auto a2 = xa_r4x_vex(
    a1,
    int64_t{1},
    int64_t{0},
    int64_t{0},
    ymm,
    int64_t{108},
    ymm,
    tmp,
    int64_t{-1}
  );
  return xa_r4x_vex(
    a2,
    int64_t{3},
    int64_t{0},
    int64_t{1},
    ymm,
    int64_t{56},
    ymm,
    ymm,
    int64_t{1}
  );
}

/// Fold legacy XMM `reg` by `key` (`[k_lo, k_hi]`) and XOR with `[rsi + off]` (clobbers xmm4, xmm7).
// local
[[nodiscard]] AlVal xa_crcx_sse_fold_mem(auto acc, auto reg, auto key, auto off) {
  const auto a0 = xa_asm(acc, movdqa_xx(int64_t{4}, reg));
  const auto a1 = xa_crcx_pclmul(xa_crcx_pclmul(a0, reg, key, int64_t{0}), int64_t{4}, key, int64_t{17});
  return xa_asm(
    a1,
    movdqu_xm(int64_t{7}, int64_t{6}, off),
    pxor_xx(reg, int64_t{4}),
    pxor_xx(reg, int64_t{7})
  );
}

/// Fold two independent 256-bit YMM accumulators (`r0`, `r1`) by `key` (`ymm5`) and XOR with `[rsi + o0/o1]`.
// local
[[nodiscard]] AlVal xa_crcx_vfold2_mem(auto acc, auto r0, auto r1, auto o0, auto o1) {
  const auto a0 = xa_crcx_vpclmul(
    xa_crcx_vpclmul(acc, int64_t{1}, int64_t{4}, r0, int64_t{5}, int64_t{0}),
    int64_t{1},
    r0,
    r0,
    int64_t{5},
    int64_t{17}
  );
  const auto a1 = xa_crcx_vpclmul(
    xa_crcx_vpclmul(a0, int64_t{1}, int64_t{6}, r1, int64_t{5}, int64_t{0}),
    int64_t{1},
    r1,
    r1,
    int64_t{5},
    int64_t{17}
  );
  const auto a2 = xa_asm(a1, vpxor_yyy(r0, r0, int64_t{4}), vpxor_yyy(r1, r1, int64_t{6}));
  return xa_crcx_vpxor_ym(xa_crcx_vpxor_ym(a2, r0, r0, int64_t{6}, o0), r1, r1, int64_t{6}, o1);
}

/// Emit the 256-bit AVX2 + VPCLMULQDQ path (`label 1` entry when `len >= 128`, gated on bit 4 of `rcx`).
/// Runs 128 B/iter 4-YMM fold, 64B->32B->16B tree-fold, 32 B/iter tail, `vzeroupper`, then jumps to `label 3`.
// local
[[nodiscard]] AlVal xa_crcx_vpclmul_onto(auto acc) {
  const auto a0 = xa_asm(
    acc,
    label(int64_t{1}),
    test_ri(int64_t{1}, int64_t{16}),
    jcc("e", int64_t{6}),
    vmovdqu_ym(int64_t{0}, int64_t{6}, int64_t{0}),
    vmovdqu_ym(int64_t{1}, int64_t{6}, int64_t{32}),
    vmovdqu_ym(int64_t{2}, int64_t{6}, int64_t{64}),
    vmovdqu_ym(int64_t{3}, int64_t{6}, int64_t{96})
  );
  const auto a1 = xa_asm(
    xa_r4x_vmovq_xr(a0, int64_t{4}, int64_t{0}),
    vpxor_yyy(int64_t{0}, int64_t{0}, int64_t{4}),
    add_ri(int64_t{6}, int64_t{128}),
    sub_ri(int64_t{2}, int64_t{128}),
    cmp_ri(int64_t{2}, int64_t{128}),
    jcc("b", int64_t{2})
  );
  const auto a2 = xa_asm(
    xa_crcx_load_ymm_bcast(
      a1,
      int64_t{5},
      int64_t{6},
      int64_t{8196649842LL},
      int64_t{5544863872LL}
    ),
    label(int64_t{11})
  );
  const auto a3 = xa_asm(
    xa_crcx_vfold2_mem(
      xa_crcx_vfold2_mem(a2, int64_t{0}, int64_t{1}, int64_t{0}, int64_t{32}),
      int64_t{2},
      int64_t{3},
      int64_t{64},
      int64_t{96}
    ),
    add_ri(int64_t{6}, int64_t{128}),
    sub_ri(int64_t{2}, int64_t{128}),
    cmp_ri(int64_t{2}, int64_t{128}),
    jcc("ae", int64_t{11}),
    label(int64_t{2})
  );
  const auto a4 = xa_crcx_load_ymm_bcast(
    a3,
    int64_t{5},
    int64_t{6},
    int64_t{5708721108LL},
    int64_t{7631803798LL}
  );
  const auto a5 = xa_crcx_vpclmul(
    xa_crcx_vpclmul(
      xa_crcx_vpclmul(
        xa_crcx_vpclmul(a4, int64_t{1}, int64_t{4}, int64_t{0}, int64_t{5}, int64_t{0}),
        int64_t{1},
        int64_t{0},
        int64_t{0},
        int64_t{5},
        int64_t{17}
      ),
      int64_t{1},
      int64_t{6},
      int64_t{1},
      int64_t{5},
      int64_t{0}
    ),
    int64_t{1},
    int64_t{1},
    int64_t{1},
    int64_t{5},
    int64_t{17}
  );
  const auto a6 = xa_asm(
    a5,
    vpxor_yyy(int64_t{2}, int64_t{2}, int64_t{4}),
    vpxor_yyy(int64_t{2}, int64_t{2}, int64_t{0}),
    vpxor_yyy(int64_t{3}, int64_t{3}, int64_t{6}),
    vpxor_yyy(int64_t{3}, int64_t{3}, int64_t{1})
  );
  const auto a7 = xa_crcx_load_ymm_bcast(
    a6,
    int64_t{5},
    int64_t{6},
    int64_t{4057597354LL},
    int64_t{5810447206LL}
  );
  const auto a8 = xa_asm(
    xa_crcx_vpclmul(
      xa_crcx_vpclmul(a7, int64_t{1}, int64_t{4}, int64_t{2}, int64_t{5}, int64_t{0}),
      int64_t{1},
      int64_t{2},
      int64_t{2},
      int64_t{5},
      int64_t{17}
    ),
    vpxor_yyy(int64_t{3}, int64_t{3}, int64_t{4}),
    vpxor_yyy(int64_t{3}, int64_t{3}, int64_t{2}),
    label(int64_t{12}),
    cmp_ri(int64_t{2}, int64_t{32}),
    jcc("b", int64_t{13})
  );
  const auto a9 = xa_asm(
    xa_crcx_vpxor_ym(
      xa_asm(
        xa_crcx_vpclmul(
          xa_crcx_vpclmul(a8, int64_t{1}, int64_t{4}, int64_t{3}, int64_t{5}, int64_t{0}),
          int64_t{1},
          int64_t{3},
          int64_t{3},
          int64_t{5},
          int64_t{17}
        ),
        vpxor_yyy(int64_t{3}, int64_t{3}, int64_t{4})
      ),
      int64_t{3},
      int64_t{3},
      int64_t{6},
      int64_t{0}
    ),
    add_ri(int64_t{6}, int64_t{32}),
    sub_ri(int64_t{2}, int64_t{32}),
    jmp(int64_t{12}),
    label(int64_t{13})
  );
  const auto a10 = xa_r4x_vex(
    a9,
    int64_t{3},
    int64_t{0},
    int64_t{1},
    int64_t{0},
    int64_t{57},
    int64_t{3},
    int64_t{0},
    int64_t{1}
  );
  const auto a11 = xa_r4x_vex(
    xa_r4x_vmovq_xr(
      xa_asm(
        xa_r4x_vmovq_xr(
          xa_asm(a10, mov_ri(int64_t{9}, int64_t{6259578832LL})),
          int64_t{6},
          int64_t{9}
        ),
        mov_ri(int64_t{9}, int64_t{3433693342LL})
      ),
      int64_t{7},
      int64_t{9}
    ),
    int64_t{1},
    int64_t{0},
    int64_t{0},
    int64_t{6},
    int64_t{108},
    int64_t{6},
    int64_t{7},
    int64_t{-1}
  );
  const auto a12 = xa_crcx_vpclmul(
    xa_crcx_vpclmul(a11, int64_t{0}, int64_t{4}, int64_t{3}, int64_t{6}, int64_t{0}),
    int64_t{0},
    int64_t{3},
    int64_t{3},
    int64_t{6},
    int64_t{17}
  );
  return xa_asm(
    xa_r4x_vex(
      xa_r4x_vex(
        a12,
        int64_t{1},
        int64_t{0},
        int64_t{0},
        int64_t{3},
        int64_t{239},
        int64_t{3},
        int64_t{4},
        int64_t{-1}
      ),
      int64_t{1},
      int64_t{0},
      int64_t{0},
      int64_t{3},
      int64_t{239},
      int64_t{3},
      int64_t{0},
      int64_t{-1}
    ),
    vzeroupper(),
    jmp(int64_t{3})
  );
}

/// Emit the 4-way 64B SSE PCLMULQDQ path (`label 6` entry for 64..127 B or non-VPCLMULQDQ CPUs >= 128 B).
/// Uses a 2-step parallel tree-fold (xmm0->xmm2, xmm1->xmm3 by k256; xmm2->xmm3 by k128), then jumps to `label 3`.
// local
[[nodiscard]] AlVal xa_crcx_sse64_onto(auto acc) {
  const auto a0 = xa_asm(
    acc,
    label(int64_t{6}),
    movdqu_xm(int64_t{0}, int64_t{6}, int64_t{0}),
    movdqu_xm(int64_t{1}, int64_t{6}, int64_t{16}),
    movdqu_xm(int64_t{2}, int64_t{6}, int64_t{32}),
    movdqu_xm(int64_t{3}, int64_t{6}, int64_t{48}),
    movq_xr(int64_t{4}, int64_t{0}),
    pxor_xx(int64_t{0}, int64_t{4}),
    add_ri(int64_t{6}, int64_t{64}),
    sub_ri(int64_t{2}, int64_t{64}),
    cmp_ri(int64_t{2}, int64_t{64}),
    jcc("b", int64_t{8})
  );
  const auto a1 = xa_asm(
    xa_crcx_load_xmm_q(
      a0,
      int64_t{5},
      int64_t{6},
      int64_t{5708721108LL},
      int64_t{7631803798LL}
    ),
    label(int64_t{7})
  );
  const auto a2 = xa_crcx_sse_fold_mem(
    xa_crcx_sse_fold_mem(
      xa_crcx_sse_fold_mem(
        xa_crcx_sse_fold_mem(a1, int64_t{0}, int64_t{5}, int64_t{0}),
        int64_t{1},
        int64_t{5},
        int64_t{16}
      ),
      int64_t{2},
      int64_t{5},
      int64_t{32}
    ),
    int64_t{3},
    int64_t{5},
    int64_t{48}
  );
  const auto a3 = xa_crcx_load_xmm_q(
    xa_asm(
      a2,
      add_ri(int64_t{6}, int64_t{64}),
      sub_ri(int64_t{2}, int64_t{64}),
      cmp_ri(int64_t{2}, int64_t{64}),
      jcc("ae", int64_t{7}),
      label(int64_t{8})
    ),
    int64_t{5},
    int64_t{7},
    int64_t{4057597354LL},
    int64_t{5810447206LL}
  );
  const auto a4 = xa_crcx_pclmul(
    xa_crcx_pclmul(
      xa_asm(a3, movdqa_xx(int64_t{4}, int64_t{0})),
      int64_t{0},
      int64_t{5},
      int64_t{0}
    ),
    int64_t{4},
    int64_t{5},
    int64_t{17}
  );
  const auto a5 = xa_crcx_pclmul(
    xa_crcx_pclmul(
      xa_asm(a4, movdqa_xx(int64_t{7}, int64_t{1})),
      int64_t{1},
      int64_t{5},
      int64_t{0}
    ),
    int64_t{7},
    int64_t{5},
    int64_t{17}
  );
  const auto a6 = xa_crcx_load_xmm_q(
    xa_asm(
      a5,
      pxor_xx(int64_t{2}, int64_t{0}),
      pxor_xx(int64_t{2}, int64_t{4}),
      pxor_xx(int64_t{3}, int64_t{1}),
      pxor_xx(int64_t{3}, int64_t{7})
    ),
    int64_t{6},
    int64_t{7},
    int64_t{6259578832LL},
    int64_t{3433693342LL}
  );
  const auto a7 = xa_crcx_pclmul(
    xa_crcx_pclmul(
      xa_asm(a6, movdqa_xx(int64_t{4}, int64_t{2})),
      int64_t{2},
      int64_t{6},
      int64_t{0}
    ),
    int64_t{4},
    int64_t{6},
    int64_t{17}
  );
  return xa_asm(
    a7,
    pxor_xx(int64_t{3}, int64_t{2}),
    pxor_xx(int64_t{3}, int64_t{4}),
    jmp(int64_t{3})
  );
}

/// Emit shared 16B fold loop (`label 3`), zero-memory overlapping pshufb tail (`label 4`), and Barrett (`label 5`).
/// Expects `xmm3` = 128-bit folded state, `xmm6` = k128, `rsi` = remaining ptr, `rdx` = remaining len (`0..63`).
// local
[[nodiscard]] AlVal xa_crcx_tail_barrett_onto(auto acc) {
  const auto a0 = xa_asm(
    xa_crcx_sse_fold_mem(
      xa_asm(acc, label(int64_t{3}), cmp_ri(int64_t{2}, int64_t{16}), jcc("b", int64_t{4})),
      int64_t{3},
      int64_t{6},
      int64_t{0}
    ),
    add_ri(int64_t{6}, int64_t{16}),
    sub_ri(int64_t{2}, int64_t{16}),
    jmp(int64_t{3}),
    label(int64_t{4}),
    cmp_ri(int64_t{2}, int64_t{0}),
    jcc("e", int64_t{5}),
    mov_rr(int64_t{9}, int64_t{6}),
    add_rr(int64_t{9}, int64_t{2}),
    sub_ri(int64_t{9}, int64_t{16}),
    movdqu_xm(int64_t{7}, int64_t{9}, int64_t{0})
  );
  const auto a1 = xa_crcx_load_xmm_q(
    a0,
    int64_t{5},
    int64_t{4},
    int64_t{506097522914230528LL},
    int64_t{1084818905618843912LL}
  );
  const auto a2 = xa_asm(
    a1,
    mov_rr(int64_t{9}, int64_t{2}),
    add_ri(int64_t{9}, int64_t{112}),
    movq_xr(int64_t{4}, int64_t{9}),
    pxor_xx(int64_t{0}, int64_t{0}),
    pshufb_xx(int64_t{4}, int64_t{0}),
    paddb_xx(int64_t{5}, int64_t{4}),
    mov_ri(int64_t{9}, int64_t{2155905152LL}),
    movq_xr(int64_t{1}, int64_t{9}),
    pshufd_xxi(int64_t{1}, int64_t{1}, int64_t{0}),
    pxor_xx(int64_t{1}, int64_t{5}),
    movdqa_xx(int64_t{2}, int64_t{3}),
    pshufb_xx(int64_t{2}, int64_t{1}),
    pshufb_xx(int64_t{3}, int64_t{5}),
    pcmpgtb_xx(int64_t{0}, int64_t{1}),
    pandn_xx(int64_t{0}, int64_t{7}),
    pxor_xx(int64_t{3}, int64_t{0}),
    movdqa_xx(int64_t{4}, int64_t{2})
  );
  const auto a3 = xa_asm(
    xa_crcx_pclmul(
      xa_crcx_pclmul(a2, int64_t{2}, int64_t{6}, int64_t{0}),
      int64_t{4},
      int64_t{6},
      int64_t{17}
    ),
    pxor_xx(int64_t{3}, int64_t{2}),
    pxor_xx(int64_t{3}, int64_t{4}),
    label(int64_t{5}),
    movdqa_xx(int64_t{4}, int64_t{3})
  );
  const auto a4 = xa_asm(
    xa_crcx_pclmul(
      xa_r4x_sse_imm(a3, int64_t{115}, int64_t{3}, int64_t{4}, int64_t{8}),
      int64_t{3},
      int64_t{6},
      int64_t{16}
    ),
    pxor_xx(int64_t{3}, int64_t{4}),
    movq_xr(int64_t{7}, int64_t{8}),
    mov_ri(int64_t{9}, int64_t{5969371428LL}),
    movq_xr(int64_t{5}, int64_t{9}),
    movdqa_xx(int64_t{4}, int64_t{3})
  );
  const auto a5 = xa_asm(
    xa_crcx_pclmul(
      xa_r4x_sse2(
        xa_r4x_sse_imm(a4, int64_t{115}, int64_t{3}, int64_t{4}, int64_t{4}),
        int64_t{219},
        int64_t{3},
        int64_t{7}
      ),
      int64_t{3},
      int64_t{5},
      int64_t{0}
    ),
    pxor_xx(int64_t{3}, int64_t{4})
  );
  const auto a6 = xa_crcx_load_xmm_q(
    a5,
    int64_t{5},
    int64_t{4},
    int64_t{8439010881LL},
    int64_t{7976584769LL}
  );
  const auto a7 = xa_crcx_pclmul(
    xa_r4x_sse2(
      xa_crcx_pclmul(
        xa_r4x_sse2(
          xa_asm(a6, movdqa_xx(int64_t{4}, int64_t{3})),
          int64_t{219},
          int64_t{3},
          int64_t{7}
        ),
        int64_t{3},
        int64_t{5},
        int64_t{0}
      ),
      int64_t{219},
      int64_t{3},
      int64_t{7}
    ),
    int64_t{3},
    int64_t{5},
    int64_t{16}
  );
  return xa_asm(
    a7,
    pxor_xx(int64_t{3}, int64_t{4}),
    movq_rx(int64_t{0}, int64_t{3}),
    shr_ri(int64_t{0}, int64_t{32}),
    xor_rr(int64_t{0}, int64_t{8}),
    ret()
  );
}

/// Emit the parallel 48..63 B 2-way SSE PCLMULQDQ path (`label 9`): folds block0 by k256 and block1 by k128
/// into block2 in one latency step, then jumps straight to `label 4` (`0 <= rem <= 15`).
// local
[[nodiscard]] AlVal xa_crcx_sse48_onto(auto acc) {
  const auto a0 = xa_asm(
    acc,
    label(int64_t{9}),
    movdqu_xm(int64_t{0}, int64_t{6}, int64_t{0}),
    movdqu_xm(int64_t{1}, int64_t{6}, int64_t{16}),
    movdqu_xm(int64_t{3}, int64_t{6}, int64_t{32}),
    movq_xr(int64_t{4}, int64_t{0}),
    pxor_xx(int64_t{0}, int64_t{4}),
    add_ri(int64_t{6}, int64_t{48}),
    sub_ri(int64_t{2}, int64_t{48})
  );
  const auto a1 = xa_crcx_load_xmm_q(
    a0,
    int64_t{5},
    int64_t{7},
    int64_t{4057597354LL},
    int64_t{5810447206LL}
  );
  const auto a2 = xa_crcx_load_xmm_q(
    a1,
    int64_t{6},
    int64_t{7},
    int64_t{6259578832LL},
    int64_t{3433693342LL}
  );
  const auto a3 = xa_crcx_pclmul(
    xa_crcx_pclmul(
      xa_asm(a2, movdqa_xx(int64_t{4}, int64_t{0})),
      int64_t{0},
      int64_t{5},
      int64_t{0}
    ),
    int64_t{4},
    int64_t{5},
    int64_t{17}
  );
  const auto a4 = xa_crcx_pclmul(
    xa_crcx_pclmul(
      xa_asm(a3, movdqa_xx(int64_t{7}, int64_t{1})),
      int64_t{1},
      int64_t{6},
      int64_t{0}
    ),
    int64_t{7},
    int64_t{6},
    int64_t{17}
  );
  return xa_asm(
    a4,
    pxor_xx(int64_t{3}, int64_t{0}),
    pxor_xx(int64_t{3}, int64_t{4}),
    pxor_xx(int64_t{3}, int64_t{1}),
    pxor_xx(int64_t{3}, int64_t{7}),
    jmp(int64_t{4})
  );
}

/// Emit 256-bit AVX2+VPCLMULQDQ (`len >= 128`, gated on bit 2 of `rt_has_sse42`) and 128-bit SSE4.2+PCLMULQDQ
/// (`len >= 64`, gated on bit 1 of `rt_has_sse42`) Castagnoli CRC32C folding paths for `rt_crc32c_hw`.
/// Expects `rax` = zero-extended `~seed`, `rsi` = ptr, `rdx` = len, `r10` = `rt_has_sse42`; folds into `xmm3` and
/// reduces those 16 bytes via two `crc32q` instructions before falling into `.Lrt_crc32c_hw_1w`.
[[nodiscard]] AlVal xa_rt_crc32c_fast_onto(auto acc) {
  const auto a0 = xa_asm(
    acc,
    cmp_ri(int64_t{2}, int64_t{64}),
    jcc("b", ".Lrt_crc32c_hw_1w"),
    mov_rrip(int64_t{10}, "rt_has_sse42"),
    cmp_ri(int64_t{2}, int64_t{128}),
    jcc("b", ".Lrt_crc32c_hw_chk_sse"),
    test_ri(int64_t{10}, int64_t{4}),
    jcc("e", ".Lrt_crc32c_hw_chk_sse"),
    vmovdqu_ym(int64_t{0}, int64_t{6}, int64_t{0}),
    vmovdqu_ym(int64_t{1}, int64_t{6}, int64_t{32}),
    vmovdqu_ym(int64_t{2}, int64_t{6}, int64_t{64}),
    vmovdqu_ym(int64_t{3}, int64_t{6}, int64_t{96})
  );
  const auto a1 = xa_asm(
    xa_r4x_vmovq_xr(a0, int64_t{4}, int64_t{0}),
    vpxor_yyy(int64_t{0}, int64_t{0}, int64_t{4}),
    add_ri(int64_t{6}, int64_t{128}),
    sub_ri(int64_t{2}, int64_t{128}),
    cmp_ri(int64_t{2}, int64_t{128}),
    jcc("b", ".Lrt_crc32c_vp_f64")
  );
  const auto a2 = xa_asm(
    xa_crcx_load_ymm_bcast(
      a1,
      int64_t{5},
      int64_t{6},
      int64_t{1771228834},
      int64_t{221995154}
    ),
    label(".Lrt_crc32c_vp_lp")
  );
  const auto a3 = xa_asm(
    xa_crcx_vfold2_mem(
      xa_crcx_vfold2_mem(a2, int64_t{0}, int64_t{1}, int64_t{0}, int64_t{32}),
      int64_t{2},
      int64_t{3},
      int64_t{64},
      int64_t{96}
    ),
    add_ri(int64_t{6}, int64_t{128}),
    sub_ri(int64_t{2}, int64_t{128}),
    cmp_ri(int64_t{2}, int64_t{128}),
    jcc("ae", ".Lrt_crc32c_vp_lp"),
    label(".Lrt_crc32c_vp_f64")
  );
  const auto a4 = xa_crcx_load_ymm_bcast(
    a3,
    int64_t{5},
    int64_t{6},
    int64_t{1947135746},
    int64_t{2655706616LL}
  );
  const auto a5 = xa_crcx_vpclmul(
    xa_crcx_vpclmul(
      xa_crcx_vpclmul(
        xa_crcx_vpclmul(a4, int64_t{1}, int64_t{4}, int64_t{0}, int64_t{5}, int64_t{0}),
        int64_t{1},
        int64_t{0},
        int64_t{0},
        int64_t{5},
        int64_t{17}
      ),
      int64_t{1},
      int64_t{6},
      int64_t{1},
      int64_t{5},
      int64_t{0}
    ),
    int64_t{1},
    int64_t{1},
    int64_t{1},
    int64_t{5},
    int64_t{17}
  );
  const auto a6 = xa_asm(
    a5,
    vpxor_yyy(int64_t{2}, int64_t{2}, int64_t{4}),
    vpxor_yyy(int64_t{2}, int64_t{2}, int64_t{0}),
    vpxor_yyy(int64_t{3}, int64_t{3}, int64_t{6}),
    vpxor_yyy(int64_t{3}, int64_t{3}, int64_t{1})
  );
  const auto a7 = xa_crcx_load_ymm_bcast(
    a6,
    int64_t{5},
    int64_t{6},
    int64_t{5239383610LL},
    int64_t{3125789326LL}
  );
  const auto a8 = xa_asm(
    xa_crcx_vpclmul(
      xa_crcx_vpclmul(a7, int64_t{1}, int64_t{4}, int64_t{2}, int64_t{5}, int64_t{0}),
      int64_t{1},
      int64_t{2},
      int64_t{2},
      int64_t{5},
      int64_t{17}
    ),
    vpxor_yyy(int64_t{3}, int64_t{3}, int64_t{4}),
    vpxor_yyy(int64_t{3}, int64_t{3}, int64_t{2}),
    label(".Lrt_crc32c_vp_32"),
    cmp_ri(int64_t{2}, int64_t{32}),
    jcc("b", ".Lrt_crc32c_vp_16")
  );
  const auto a9 = xa_asm(
    xa_crcx_vpxor_ym(
      xa_asm(
        xa_crcx_vpclmul(
          xa_crcx_vpclmul(a8, int64_t{1}, int64_t{4}, int64_t{3}, int64_t{5}, int64_t{0}),
          int64_t{1},
          int64_t{3},
          int64_t{3},
          int64_t{5},
          int64_t{17}
        ),
        vpxor_yyy(int64_t{3}, int64_t{3}, int64_t{4})
      ),
      int64_t{3},
      int64_t{3},
      int64_t{6},
      int64_t{0}
    ),
    add_ri(int64_t{6}, int64_t{32}),
    sub_ri(int64_t{2}, int64_t{32}),
    jmp(".Lrt_crc32c_vp_32"),
    label(".Lrt_crc32c_vp_16")
  );
  const auto a10 = xa_r4x_vex(
    a9,
    int64_t{3},
    int64_t{0},
    int64_t{1},
    int64_t{0},
    int64_t{57},
    int64_t{3},
    int64_t{0},
    int64_t{1}
  );
  const auto a11 = xa_r4x_vex(
    xa_r4x_vmovq_xr(
      xa_asm(
        xa_r4x_vmovq_xr(
          xa_asm(a10, mov_ri(int64_t{9}, int64_t{4060876286LL})),
          int64_t{6},
          int64_t{9}
        ),
        mov_ri(int64_t{9}, int64_t{5583670230LL})
      ),
      int64_t{7},
      int64_t{9}
    ),
    int64_t{1},
    int64_t{0},
    int64_t{0},
    int64_t{6},
    int64_t{108},
    int64_t{6},
    int64_t{7},
    int64_t{-1}
  );
  const auto a12 = xa_crcx_vpclmul(
    xa_crcx_vpclmul(a11, int64_t{0}, int64_t{4}, int64_t{3}, int64_t{6}, int64_t{0}),
    int64_t{0},
    int64_t{3},
    int64_t{3},
    int64_t{6},
    int64_t{17}
  );
  const auto a13 = xa_asm(
    xa_r4x_vex(
      xa_r4x_vex(
        a12,
        int64_t{1},
        int64_t{0},
        int64_t{0},
        int64_t{3},
        int64_t{239},
        int64_t{3},
        int64_t{4},
        int64_t{-1}
      ),
      int64_t{1},
      int64_t{0},
      int64_t{0},
      int64_t{3},
      int64_t{239},
      int64_t{3},
      int64_t{0},
      int64_t{-1}
    ),
    vzeroupper(),
    jmp(".Lrt_crc32c_hw_fin16"),
    label(".Lrt_crc32c_hw_chk_sse"),
    test_ri(int64_t{10}, int64_t{2}),
    jcc("e", ".Lrt_crc32c_hw_1w"),
    movdqu_xm(int64_t{0}, int64_t{6}, int64_t{0}),
    movdqu_xm(int64_t{1}, int64_t{6}, int64_t{16}),
    movdqu_xm(int64_t{2}, int64_t{6}, int64_t{32}),
    movdqu_xm(int64_t{3}, int64_t{6}, int64_t{48}),
    movq_xr(int64_t{4}, int64_t{0}),
    pxor_xx(int64_t{0}, int64_t{4}),
    add_ri(int64_t{6}, int64_t{64}),
    sub_ri(int64_t{2}, int64_t{64}),
    cmp_ri(int64_t{2}, int64_t{64}),
    jcc("b", ".Lrt_crc32c_sse_f32")
  );
  const auto a14 = xa_asm(
    xa_crcx_load_xmm_q(
      a13,
      int64_t{5},
      int64_t{6},
      int64_t{1947135746},
      int64_t{2655706616LL}
    ),
    label(".Lrt_crc32c_sse_lp")
  );
  const auto a15 = xa_crcx_sse_fold_mem(
    xa_crcx_sse_fold_mem(
      xa_crcx_sse_fold_mem(
        xa_crcx_sse_fold_mem(a14, int64_t{0}, int64_t{5}, int64_t{0}),
        int64_t{1},
        int64_t{5},
        int64_t{16}
      ),
      int64_t{2},
      int64_t{5},
      int64_t{32}
    ),
    int64_t{3},
    int64_t{5},
    int64_t{48}
  );
  const auto a16 = xa_crcx_load_xmm_q(
    xa_asm(
      a15,
      add_ri(int64_t{6}, int64_t{64}),
      sub_ri(int64_t{2}, int64_t{64}),
      cmp_ri(int64_t{2}, int64_t{64}),
      jcc("ae", ".Lrt_crc32c_sse_lp"),
      label(".Lrt_crc32c_sse_f32")
    ),
    int64_t{5},
    int64_t{7},
    int64_t{5239383610LL},
    int64_t{3125789326LL}
  );
  const auto a17 = xa_crcx_pclmul(
    xa_crcx_pclmul(
      xa_asm(a16, movdqa_xx(int64_t{4}, int64_t{0})),
      int64_t{0},
      int64_t{5},
      int64_t{0}
    ),
    int64_t{4},
    int64_t{5},
    int64_t{17}
  );
  const auto a18 = xa_crcx_pclmul(
    xa_crcx_pclmul(
      xa_asm(a17, movdqa_xx(int64_t{7}, int64_t{1})),
      int64_t{1},
      int64_t{5},
      int64_t{0}
    ),
    int64_t{7},
    int64_t{5},
    int64_t{17}
  );
  const auto a19 = xa_crcx_load_xmm_q(
    xa_asm(
      a18,
      pxor_xx(int64_t{2}, int64_t{0}),
      pxor_xx(int64_t{2}, int64_t{4}),
      pxor_xx(int64_t{3}, int64_t{1}),
      pxor_xx(int64_t{3}, int64_t{7})
    ),
    int64_t{6},
    int64_t{7},
    int64_t{4060876286LL},
    int64_t{5583670230LL}
  );
  const auto a20 = xa_crcx_pclmul(
    xa_crcx_pclmul(
      xa_asm(a19, movdqa_xx(int64_t{4}, int64_t{2})),
      int64_t{2},
      int64_t{6},
      int64_t{0}
    ),
    int64_t{4},
    int64_t{6},
    int64_t{17}
  );
  const auto a21 = xa_asm(
    a20,
    pxor_xx(int64_t{3}, int64_t{2}),
    pxor_xx(int64_t{3}, int64_t{4}),
    label(".Lrt_crc32c_hw_fin16"),
    movq_rx(int64_t{10}, int64_t{3})
  );
  const auto a22 = xa_asm(
    xa_r4x_sse_imm(a21, int64_t{115}, int64_t{3}, int64_t{3}, int64_t{8}),
    movq_rx(int64_t{11}, int64_t{3}),
    xor_rr(int64_t{0}, int64_t{0})
  );
  return xa_r4x_raw(
    a22,
    al_list(
      int64_t{242},
      int64_t{73},
      int64_t{15},
      int64_t{56},
      int64_t{241},
      int64_t{194},
      int64_t{242},
      int64_t{73},
      int64_t{15},
      int64_t{56},
      int64_t{241},
      int64_t{195}
    )
  );
}

/// Emit frameless `rt_crc32_ieee_hw(rdi=seed_u32, rsi=ptr, rdx=len, rcx=flags) -> rax=crc_u32` (`len >= 16`).
/// 16..47 B uses 16B PCLMULQDQ + pshufb tail; 48..63 B uses parallel 2-way fold; >= 64 B uses 4-way SSE64;
/// >= 128 B uses 256-bit AVX2 VPCLMULQDQ (128 B/iter + tree-fold + vzeroupper) when bit 4 of `flags` is set.
[[nodiscard]] AlVal xa_x64_crc32_ieee_ir() {
  const auto a0 = xa_asm(
    nullptr,
    label("rt_crc32_ieee_hw"),
    mov_rr32(int64_t{0}, int64_t{7}),
    mov_ri(int64_t{8}, int64_t{4294967295LL}),
    xor_rr(int64_t{0}, int64_t{8}),
    cmp_ri(int64_t{2}, int64_t{128}),
    jcc("ae", int64_t{1}),
    cmp_ri(int64_t{2}, int64_t{64}),
    jcc("ae", int64_t{6}),
    cmp_ri(int64_t{2}, int64_t{48}),
    jcc("ae", int64_t{9}),
    movdqu_xm(int64_t{3}, int64_t{6}, int64_t{0}),
    movq_xr(int64_t{4}, int64_t{0}),
    pxor_xx(int64_t{3}, int64_t{4}),
    add_ri(int64_t{6}, int64_t{16}),
    sub_ri(int64_t{2}, int64_t{16})
  );
  [[maybe_unused]] const auto _x_th_1 = xa_crcx_load_xmm_q(
    a0,
    int64_t{6},
    int64_t{7},
    int64_t{6259578832LL},
    int64_t{3433693342LL}
  );
  [[maybe_unused]] const auto _x_th_2 = xa_crcx_tail_barrett_onto(_x_th_1);
  [[maybe_unused]] const auto _x_th_3 = xa_crcx_sse48_onto(_x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_crcx_sse64_onto(_x_th_3);
  [[maybe_unused]] const auto _x_th_5 = xa_crcx_vpclmul_onto(_x_th_4);
  return al_reverse(_x_th_5);
}


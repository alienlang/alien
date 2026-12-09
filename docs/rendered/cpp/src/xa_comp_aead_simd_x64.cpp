// [Alien pure view (cpp) | 140 fns, 0 structs | 0 effectful]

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
inline int64_t al_fx_wrap(uint64_t u) { return static_cast<int64_t>(u << 3) >> 3; }
template <typename A, typename B> inline auto al_div(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_floating_point_v<DA> && std::is_floating_point_v<DB>) {
    return static_cast<double>(a) / static_cast<double>(b);
  } else if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    const int64_t x = static_cast<int64_t>(a), y = static_cast<int64_t>(b);
    if (y == 0) throw std::runtime_error("division by zero");
    if (x == (-9223372036854775807LL - 1) && y == -1) return static_cast<int64_t>(-9223372036854775807LL - 1);
    const int64_t q = x / y, r = x % y;
    return (r != 0 && ((x < 0) != (y < 0))) ? (q - 1) : q;
  } else { (void)a; (void)b; return AlVal{}; }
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
template <typename A, typename B> inline auto al_shr(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a))) >> (static_cast<uint64_t>(static_cast<int64_t>(b)) & 63ULL);
  } else { (void)a; (void)b; return AlVal{}; }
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
template <typename T> inline int64_t al_int(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) return static_cast<int64_t>(x);
  else if constexpr (std::is_floating_point_v<D>) return static_cast<int64_t>(x);
  else if constexpr (std::is_same_v<D, std::string>) return x.empty() ? int64_t{0} : static_cast<int64_t>(std::stoll(x));
  else if constexpr (std::is_same_v<D, AlVal>) return x.is_str() ? (x.sv.empty() ? int64_t{0} : static_cast<int64_t>(std::stoll(x.sv))) : static_cast<int64_t>(x);
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_int(*x) : 0;
  else { (void)x; return 0; }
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
template <typename C, typename I> inline auto al_nth(const C& c, const I& i) { return al_at(c, i); }
template <typename C1, typename C2> inline auto al_append(C1 a, const C2& b) {
  if constexpr (requires { a.insert(a.end(), b.begin(), b.end()); }) a.insert(a.end(), b.begin(), b.end());
  else { (void)b; }
  return a;
}
template <typename... Args> inline std::string al_cat(const Args&... args) {
  std::string out;
  (out.append(al_str(args)), ...);
  return out;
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

[[nodiscard]] AlVal xa_simd_p5_bcast_r8(auto acc, auto li);
[[nodiscard]] AlVal xa_simd_p5_bcast_s8(auto acc, auto li);
[[nodiscard]] AlVal xa_simd_p5_ld_r1(auto acc, auto li);

// local
[[nodiscard]] AlVal xa_simd_bytes_loop(auto bs, auto acc) {
  if (al_is_null(bs)) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    return xa_simd_bytes_loop(al_tail(bs), al_cons(al_bytes_byte(al_head(bs)), acc));
  }
}

// local
[[nodiscard]] AlVal xa_simd_emit(auto acc, auto bs) {
  return xa_asm(acc, ascii(xa_simd_bytes_loop(bs, nullptr)));
}

// local
[[nodiscard]] AlVal xa_simd_le_loop(auto v, auto n, auto acc) {
  if (n == int64_t{0}) {
    return al_reverse(acc);
  } else {
    return xa_simd_le_loop(
      al_shr(v, int64_t{8}),
      (n - int64_t{1}),
      al_cons((v & int64_t{255}), acc)
    );
  }
}

// local
[[nodiscard]] AlVal xa_simd_le(auto v, auto n) {
  return xa_simd_le_loop(v, n, nullptr);
}

// local
[[nodiscard]] AlVal xa_simd_modrm(auto reg, auto rm) {
  return (int64_t{192} + (al_mod(reg, int64_t{8}) * int64_t{8}) + al_mod(rm, int64_t{8}));
}

// local
[[nodiscard]] AlVal xa_simd_memopn(auto reg, auto base, auto disp, auto sc) {
  const auto r = al_mod(reg, int64_t{8});
  const auto b = al_mod(base, int64_t{8});
  const auto sib = al_if((b == int64_t{4}), [&]() { return sexp(int64_t{36}); }, [&]() { return nullptr; });
  const auto sd = al_div(disp, sc);
  if ((disp == int64_t{0}) && (!(b == int64_t{5}))) {
    return al_cons(((r * int64_t{8}) + b), sib);
  } else if (((sd * sc) == disp) && (sd >= int64_t{-128}) && (sd <= int64_t{127})) {
    return al_cons((int64_t{64} + (r * int64_t{8}) + b), al_append(sib, al_list((sd & int64_t{255}))));
  } else {
    return al_cons((int64_t{128} + (r * int64_t{8}) + b), al_append(sib, xa_simd_le(disp, int64_t{4})));
  }
}

// local
[[nodiscard]] AlVal xa_simd_memop(auto reg, auto base, auto disp) {
  return xa_simd_memopn(reg, base, disp, int64_t{1});
}

// local
[[nodiscard]] AlVal xa_simd_rex(auto reg, auto rm) {
  return (int64_t{64} + ((reg >= int64_t{8}) ? int64_t{4} : int64_t{0}) + ((rm >= int64_t{8}) ? int64_t{1} : int64_t{0}));
}

// local
[[nodiscard]] AlVal xa_simd_gm(auto acc, auto opcs, auto reg, auto base, auto disp, auto tail) {
  const auto rx = (int64_t{72} + ((reg >= int64_t{8}) ? int64_t{4} : int64_t{0}) + ((base >= int64_t{8}) ? int64_t{1} : int64_t{0}));
  return xa_simd_emit(
    acc,
    al_cons(rx, al_append(opcs, al_append(xa_simd_memop(reg, base, disp), tail)))
  );
}

// local
[[nodiscard]] AlVal xa_simd_ldq(auto acc, auto r, auto base, auto disp) {
  return xa_simd_gm(acc, sexp(int64_t{139}), r, base, disp, nullptr);
}

// local
[[nodiscard]] AlVal xa_simd_stq(auto acc, auto base, auto disp, auto r) {
  return xa_simd_gm(acc, sexp(int64_t{137}), r, base, disp, nullptr);
}

// local
[[nodiscard]] AlVal xa_simd_addq_m(auto acc, auto r, auto base, auto disp) {
  return xa_simd_gm(acc, sexp(int64_t{3}), r, base, disp, nullptr);
}

// local
[[nodiscard]] AlVal xa_simd_adcq_m(auto acc, auto r, auto base, auto disp) {
  return xa_simd_gm(acc, sexp(int64_t{19}), r, base, disp, nullptr);
}

// local
[[nodiscard]] AlVal xa_simd_xorq_m(auto acc, auto r, auto base, auto disp) {
  return xa_simd_gm(acc, sexp(int64_t{51}), r, base, disp, nullptr);
}

// local
[[nodiscard]] AlVal xa_simd_imulq_m(auto acc, auto r, auto base, auto disp) {
  return xa_simd_gm(acc, sexp(int64_t{15}, int64_t{175}), r, base, disp, nullptr);
}

// local
[[nodiscard]] AlVal xa_simd_adc_ri8(auto acc, auto r, auto imm) {
  return xa_simd_emit(
    acc,
    al_list(
      (int64_t{72} + ((r >= int64_t{8}) ? int64_t{1} : int64_t{0})),
      int64_t{131},
      (int64_t{208} + al_mod(r, int64_t{8})),
      (imm & int64_t{255})
    )
  );
}

// local
[[nodiscard]] AlVal xa_simd_store_u32s(auto acc, auto tmp, auto off, auto ws) {
  if (al_is_null(ws)) {
    return acc;
  } else {
    return xa_simd_store_u32s(
      xa_asm(acc, mov_ri(tmp, al_head(ws)), mov_mr32(int64_t{4}, off, tmp)),
      tmp,
      (off + int64_t{4}),
      al_tail(ws)
    );
  }
}

/// EVEX prefix bytes (62 P0 P1 P2, unmasked, no broadcast) for vector length `ll` (0 xmm, 1 ymm, 2 zmm).
// local
[[nodiscard]] AlVal xa_simd_evp(auto ll, auto pp, auto mm, auto w, auto v, auto reg, auto rm, auto mem) {
  return al_list(
    int64_t{98},
    ((((reg & int64_t{8}) == int64_t{0}) ? int64_t{128} : int64_t{0}) + ((al_truthy(mem) || (rm < int64_t{16})) ? int64_t{64} : int64_t{0}) + (((rm & int64_t{8}) == int64_t{0}) ? int64_t{32} : int64_t{0}) + ((reg < int64_t{16}) ? int64_t{16} : int64_t{0}) + mm),
    ((w * int64_t{128}) + ((int64_t{15} - (v & int64_t{15})) * int64_t{8}) + int64_t{4} + pp),
    ((ll * int64_t{32}) + ((v < int64_t{16}) ? int64_t{8} : int64_t{0}))
  );
}

// local
[[nodiscard]] AlVal xa_simd_ev(auto acc, auto ll, auto pp, auto mm, auto w, auto v, auto opc, auto reg, auto rm, auto imm) {
  return xa_simd_emit(
    acc,
    al_append(xa_simd_evp(ll, pp, mm, w, v, reg, rm, nullptr), al_cons(opc, al_cons(xa_simd_modrm(reg, rm), al_if((imm < int64_t{0}), [&]() { return nullptr; }, [&]() { return al_list(imm); }))))
  );
}

// local
[[nodiscard]] AlVal xa_simd_evm(auto acc, auto ll, auto pp, auto mm, auto w, auto v, auto opc, auto reg, auto base, auto disp, auto n, auto imm) {
  return xa_simd_emit(
    acc,
    al_append(xa_simd_evp(ll, pp, mm, w, v, reg, base, true), al_cons(opc, al_append(xa_simd_memopn(reg, base, disp, n), al_if((imm < int64_t{0}), [&]() { return nullptr; }, [&]() { return al_list(imm); }))))
  );
}

/// ZMM (512-bit) EVEX helpers.
// local
[[nodiscard]] AlVal xa_simd_z3(auto acc, auto mm, auto w, auto opc, auto dst, auto a, auto b, auto imm) {
  return xa_simd_ev(acc, int64_t{2}, int64_t{1}, mm, w, a, opc, dst, b, imm);
}

// local
[[nodiscard]] AlVal xa_simd_zld(auto acc, auto z, auto base, auto disp) {
  return xa_simd_evm(
    acc,
    int64_t{2},
    int64_t{2},
    int64_t{1},
    int64_t{1},
    int64_t{0},
    int64_t{111},
    z,
    base,
    disp,
    int64_t{64},
    int64_t{-1}
  );
}

// local
[[nodiscard]] AlVal xa_simd_zst(auto acc, auto base, auto disp, auto z) {
  return xa_simd_evm(
    acc,
    int64_t{2},
    int64_t{2},
    int64_t{1},
    int64_t{1},
    int64_t{0},
    int64_t{127},
    z,
    base,
    disp,
    int64_t{64},
    int64_t{-1}
  );
}

// local
[[nodiscard]] AlVal xa_simd_zxor(auto acc, auto dst, auto a, auto b) {
  return xa_simd_z3(acc, int64_t{1}, int64_t{0}, int64_t{239}, dst, a, b, int64_t{-1});
}

// local
[[nodiscard]] AlVal xa_simd_zxorm(auto acc, auto dst, auto a, auto base, auto disp) {
  return xa_simd_evm(
    acc,
    int64_t{2},
    int64_t{1},
    int64_t{1},
    int64_t{0},
    a,
    int64_t{239},
    dst,
    base,
    disp,
    int64_t{64},
    int64_t{-1}
  );
}

// local
[[nodiscard]] AlVal xa_simd_zaddd(auto acc, auto dst, auto a, auto b) {
  return xa_simd_z3(acc, int64_t{1}, int64_t{0}, int64_t{254}, dst, a, b, int64_t{-1});
}

// local
[[nodiscard]] AlVal xa_simd_zprold(auto acc, auto dst, auto src, auto imm) {
  return xa_simd_ev(
    acc,
    int64_t{2},
    int64_t{1},
    int64_t{1},
    int64_t{0},
    dst,
    int64_t{114},
    int64_t{1},
    src,
    imm
  );
}

// local
[[nodiscard]] AlVal xa_simd_zpshufd(auto acc, auto dst, auto src, auto imm) {
  return xa_simd_ev(
    acc,
    int64_t{2},
    int64_t{1},
    int64_t{1},
    int64_t{0},
    int64_t{0},
    int64_t{112},
    dst,
    src,
    imm
  );
}

// local
[[nodiscard]] AlVal xa_simd_zshuf64(auto acc, auto dst, auto a, auto b, auto imm) {
  return xa_simd_z3(acc, int64_t{3}, int64_t{1}, int64_t{67}, dst, a, b, imm);
}

// local
[[nodiscard]] AlVal xa_simd_zbcast(auto acc, auto z, auto base, auto disp) {
  return xa_simd_evm(
    acc,
    int64_t{2},
    int64_t{1},
    int64_t{2},
    int64_t{0},
    int64_t{0},
    int64_t{90},
    z,
    base,
    disp,
    int64_t{16},
    int64_t{-1}
  );
}

// local
[[nodiscard]] AlVal xa_simd_zclmul(auto acc, auto dst, auto a, auto b, auto imm) {
  return xa_simd_z3(acc, int64_t{3}, int64_t{0}, int64_t{68}, dst, a, b, imm);
}

// local
[[nodiscard]] AlVal xa_simd_ztern(auto acc, auto dst, auto a, auto b, auto imm) {
  return xa_simd_z3(acc, int64_t{3}, int64_t{1}, int64_t{37}, dst, a, b, imm);
}

// local
[[nodiscard]] AlVal xa_simd_zslldq(auto acc, auto dst, auto src, auto imm) {
  return xa_simd_ev(
    acc,
    int64_t{2},
    int64_t{1},
    int64_t{1},
    int64_t{0},
    dst,
    int64_t{115},
    int64_t{7},
    src,
    imm
  );
}

// local
[[nodiscard]] AlVal xa_simd_zsrldq(auto acc, auto dst, auto src, auto imm) {
  return xa_simd_ev(
    acc,
    int64_t{2},
    int64_t{1},
    int64_t{1},
    int64_t{0},
    dst,
    int64_t{115},
    int64_t{3},
    src,
    imm
  );
}

// local
[[nodiscard]] AlVal xa_simd_xxor(auto acc, auto dst, auto a, auto b) {
  return xa_simd_ev(
    acc,
    int64_t{0},
    int64_t{1},
    int64_t{1},
    int64_t{0},
    a,
    int64_t{239},
    dst,
    b,
    int64_t{-1}
  );
}

// local
[[nodiscard]] AlVal xa_simd_zaesenc(auto acc, auto dst, auto a, auto b, auto last) {
  return xa_simd_z3(
    acc,
    int64_t{2},
    int64_t{0},
    (al_truthy(last) ? int64_t{221} : int64_t{220}),
    dst,
    a,
    b,
    int64_t{-1}
  );
}

// local
[[nodiscard]] AlVal xa_simd_p5_unpckl(auto acc, auto dst, auto a, auto b) {
  return xa_simd_ev(
    acc,
    int64_t{2},
    int64_t{1},
    int64_t{1},
    int64_t{1},
    a,
    int64_t{108},
    dst,
    b,
    int64_t{-1}
  );
}

// local
[[nodiscard]] AlVal xa_simd_p5_unpckh(auto acc, auto dst, auto a, auto b) {
  return xa_simd_ev(
    acc,
    int64_t{2},
    int64_t{1},
    int64_t{1},
    int64_t{1},
    a,
    int64_t{109},
    dst,
    b,
    int64_t{-1}
  );
}

// local
[[nodiscard]] AlVal xa_simd_p5_mulq(auto acc, auto ll, auto dst, auto a, auto b) {
  return xa_simd_ev(
    acc,
    ll,
    int64_t{1},
    int64_t{1},
    int64_t{1},
    a,
    int64_t{244},
    dst,
    b,
    int64_t{-1}
  );
}

// local
[[nodiscard]] AlVal xa_simd_p5_addq(auto acc, auto ll, auto dst, auto a, auto b) {
  return xa_simd_ev(
    acc,
    ll,
    int64_t{1},
    int64_t{1},
    int64_t{1},
    a,
    int64_t{212},
    dst,
    b,
    int64_t{-1}
  );
}

// local
[[nodiscard]] AlVal xa_simd_p5_andq(auto acc, auto ll, auto dst, auto a, auto b) {
  return xa_simd_ev(
    acc,
    ll,
    int64_t{1},
    int64_t{1},
    int64_t{1},
    a,
    int64_t{219},
    dst,
    b,
    int64_t{-1}
  );
}

// local
[[nodiscard]] AlVal xa_simd_p5_orq(auto acc, auto ll, auto dst, auto a, auto b) {
  return xa_simd_ev(
    acc,
    ll,
    int64_t{1},
    int64_t{1},
    int64_t{1},
    a,
    int64_t{235},
    dst,
    b,
    int64_t{-1}
  );
}

// local
[[nodiscard]] AlVal xa_simd_p5_srlq(auto acc, auto ll, auto dst, auto src, auto imm) {
  return xa_simd_ev(
    acc,
    ll,
    int64_t{1},
    int64_t{1},
    int64_t{1},
    dst,
    int64_t{115},
    int64_t{2},
    src,
    imm
  );
}

// local
[[nodiscard]] AlVal xa_simd_p5_sllq(auto acc, auto ll, auto dst, auto src, auto imm) {
  return xa_simd_ev(
    acc,
    ll,
    int64_t{1},
    int64_t{1},
    int64_t{1},
    dst,
    int64_t{115},
    int64_t{6},
    src,
    imm
  );
}

// local
[[nodiscard]] AlVal xa_simd_xld64(auto acc, auto x, auto base, auto disp) {
  return xa_simd_evm(
    acc,
    int64_t{0},
    int64_t{2},
    int64_t{1},
    int64_t{1},
    int64_t{0},
    int64_t{111},
    x,
    base,
    disp,
    int64_t{16},
    int64_t{-1}
  );
}

// local
[[nodiscard]] AlVal xa_simd_xst64(auto acc, auto base, auto disp, auto x) {
  return xa_simd_evm(
    acc,
    int64_t{0},
    int64_t{2},
    int64_t{1},
    int64_t{1},
    int64_t{0},
    int64_t{127},
    x,
    base,
    disp,
    int64_t{16},
    int64_t{-1}
  );
}

/// YMM/XMM EVEX helpers (for 4-word AVX-512VL SHA-512).
// local
[[nodiscard]] AlVal xa_simd_yld64(auto acc, auto y, auto base, auto disp) {
  return xa_simd_evm(
    acc,
    int64_t{1},
    int64_t{2},
    int64_t{1},
    int64_t{1},
    int64_t{0},
    int64_t{111},
    y,
    base,
    disp,
    int64_t{32},
    int64_t{-1}
  );
}

// local
[[nodiscard]] AlVal xa_simd_yst64(auto acc, auto base, auto disp, auto y) {
  return xa_simd_evm(
    acc,
    int64_t{1},
    int64_t{2},
    int64_t{1},
    int64_t{1},
    int64_t{0},
    int64_t{127},
    y,
    base,
    disp,
    int64_t{32},
    int64_t{-1}
  );
}

// local
[[nodiscard]] AlVal xa_simd_ypshufb(auto acc, auto dst, auto a, auto b) {
  return xa_simd_ev(
    acc,
    int64_t{1},
    int64_t{1},
    int64_t{2},
    int64_t{0},
    a,
    int64_t{0},
    dst,
    b,
    int64_t{-1}
  );
}

// local
[[nodiscard]] AlVal xa_simd_ypaddq(auto acc, auto dst, auto a, auto b) {
  return xa_simd_ev(
    acc,
    int64_t{1},
    int64_t{1},
    int64_t{1},
    int64_t{1},
    a,
    int64_t{212},
    dst,
    b,
    int64_t{-1}
  );
}

// local
[[nodiscard]] AlVal xa_simd_ypaddqm(auto acc, auto dst, auto a, auto base, auto disp) {
  return xa_simd_evm(
    acc,
    int64_t{1},
    int64_t{1},
    int64_t{1},
    int64_t{1},
    a,
    int64_t{212},
    dst,
    base,
    disp,
    int64_t{32},
    int64_t{-1}
  );
}

// local
[[nodiscard]] AlVal xa_simd_xpaddq(auto acc, auto dst, auto a, auto b) {
  return xa_simd_ev(
    acc,
    int64_t{0},
    int64_t{1},
    int64_t{1},
    int64_t{1},
    a,
    int64_t{212},
    dst,
    b,
    int64_t{-1}
  );
}

// local
[[nodiscard]] AlVal xa_simd_yprorq(auto acc, auto ll, auto dst, auto src, auto imm) {
  return xa_simd_ev(
    acc,
    ll,
    int64_t{1},
    int64_t{1},
    int64_t{1},
    dst,
    int64_t{114},
    int64_t{0},
    src,
    imm
  );
}

// local
[[nodiscard]] AlVal xa_simd_ysrlq(auto acc, auto ll, auto dst, auto src, auto imm) {
  return xa_simd_ev(
    acc,
    ll,
    int64_t{1},
    int64_t{1},
    int64_t{1},
    dst,
    int64_t{115},
    int64_t{2},
    src,
    imm
  );
}

// local
[[nodiscard]] AlVal xa_simd_ytern(auto acc, auto ll, auto dst, auto a, auto b, auto imm) {
  return xa_simd_ev(acc, ll, int64_t{1}, int64_t{3}, int64_t{1}, a, int64_t{37}, dst, b, imm);
}

// local
[[nodiscard]] AlVal xa_simd_yalignq(auto acc, auto dst, auto a, auto b, auto imm) {
  return xa_simd_ev(
    acc,
    int64_t{1},
    int64_t{1},
    int64_t{3},
    int64_t{1},
    a,
    int64_t{3},
    dst,
    b,
    imm
  );
}

// local
[[nodiscard]] AlVal xa_simd_yext128(auto acc, auto dst, auto src, auto imm) {
  return xa_simd_ev(
    acc,
    int64_t{1},
    int64_t{1},
    int64_t{3},
    int64_t{1},
    int64_t{0},
    int64_t{57},
    src,
    dst,
    imm
  );
}

// local
[[nodiscard]] AlVal xa_simd_yins128(auto acc, auto dst, auto a, auto b, auto imm) {
  return xa_simd_ev(
    acc,
    int64_t{1},
    int64_t{1},
    int64_t{3},
    int64_t{1},
    a,
    int64_t{56},
    dst,
    b,
    imm
  );
}

/// Legacy SSE AES-NI / PCLMULQDQ / BMI1 / BMI2 helpers.
// local
[[nodiscard]] AlVal xa_simd_sse2(auto acc, auto opc2, auto dst, auto src) {
  const auto rx = xa_simd_rex(dst, src);
  return xa_simd_emit(
    acc,
    al_append(al_if((rx == int64_t{64}), [&]() { return sexp(int64_t{102}, int64_t{15}); }, [&]() { return al_list(int64_t{102}, rx, int64_t{15}); }), al_list(opc2, xa_simd_modrm(dst, src)))
  );
}

// local
[[nodiscard]] AlVal xa_simd_sse38(auto acc, auto opc3, auto dst, auto src) {
  const auto rx = xa_simd_rex(dst, src);
  return xa_simd_emit(
    acc,
    al_append(al_if((rx == int64_t{64}), [&]() { return sexp(int64_t{102}, int64_t{15}, int64_t{56}); }, [&]() { return al_list(int64_t{102}, rx, int64_t{15}, int64_t{56}); }), al_list(opc3, xa_simd_modrm(dst, src)))
  );
}

// local
[[nodiscard]] AlVal xa_simd_sse3a(auto acc, auto opc3, auto dst, auto src, auto imm) {
  const auto rx = xa_simd_rex(dst, src);
  return xa_simd_emit(
    acc,
    al_append(al_if((rx == int64_t{64}), [&]() { return sexp(int64_t{102}, int64_t{15}, int64_t{58}); }, [&]() { return al_list(int64_t{102}, rx, int64_t{15}, int64_t{58}); }), al_list(opc3, xa_simd_modrm(dst, src), imm))
  );
}

// local
[[nodiscard]] AlVal xa_simd_aesenc(auto acc, auto dst, auto src) {
  return xa_simd_sse38(acc, int64_t{220}, dst, src);
}

// local
[[nodiscard]] AlVal xa_simd_aesenclast(auto acc, auto dst, auto src) {
  return xa_simd_sse38(acc, int64_t{221}, dst, src);
}

// local
[[nodiscard]] AlVal xa_simd_aeskeygen(auto acc, auto dst, auto src, auto imm) {
  return xa_simd_sse3a(acc, int64_t{223}, dst, src, imm);
}

// local
[[nodiscard]] AlVal xa_simd_pclmul(auto acc, auto dst, auto src, auto imm) {
  return xa_simd_sse3a(acc, int64_t{68}, dst, src, imm);
}

// local
[[nodiscard]] AlVal xa_simd_pslldq(auto acc, auto dst, auto imm) {
  const auto rx = xa_simd_rex(int64_t{0}, dst);
  return xa_simd_emit(
    acc,
    al_append(al_if((rx == int64_t{64}), [&]() { return sexp(int64_t{102}, int64_t{15}); }, [&]() { return al_list(int64_t{102}, rx, int64_t{15}); }), al_list(int64_t{115}, xa_simd_modrm(int64_t{7}, dst), imm))
  );
}

// local
[[nodiscard]] AlVal xa_simd_pand(auto acc, auto dst, auto src) {
  return xa_simd_sse2(acc, int64_t{219}, dst, src);
}

// local
[[nodiscard]] AlVal xa_simd_por(auto acc, auto dst, auto src) {
  return xa_simd_sse2(acc, int64_t{235}, dst, src);
}

// local
[[nodiscard]] AlVal xa_simd_punpcklqdq(auto acc, auto dst, auto src) {
  return xa_simd_sse2(acc, int64_t{108}, dst, src);
}

// local
[[nodiscard]] AlVal xa_simd_paddd(auto acc, auto dst, auto src) {
  return xa_simd_sse2(acc, int64_t{254}, dst, src);
}

// local
[[nodiscard]] AlVal xa_simd_rorx(auto acc, auto dst, auto src, auto imm) {
  return xa_simd_emit(
    acc,
    al_list(
      int64_t{196},
      (((dst >= int64_t{8}) ? int64_t{0} : int64_t{128}) + int64_t{64} + ((src >= int64_t{8}) ? int64_t{0} : int64_t{32}) + int64_t{3}),
      int64_t{251},
      int64_t{240},
      xa_simd_modrm(dst, src),
      imm
    )
  );
}

// local
[[nodiscard]] AlVal xa_simd_andn(auto acc, auto dst, auto a, auto b) {
  return xa_simd_emit(
    acc,
    al_list(
      int64_t{196},
      (((dst >= int64_t{8}) ? int64_t{0} : int64_t{128}) + int64_t{64} + ((b >= int64_t{8}) ? int64_t{0} : int64_t{32}) + int64_t{2}),
      (int64_t{128} + ((int64_t{15} - a) * int64_t{8})),
      int64_t{242},
      xa_simd_modrm(dst, b)
    )
  );
}

// local
[[nodiscard]] AlVal xa_simd_mulx(auto acc, auto hi, auto lo, auto src) {
  return xa_simd_emit(
    acc,
    al_list(
      int64_t{196},
      (((hi >= int64_t{8}) ? int64_t{0} : int64_t{128}) + int64_t{64} + ((src >= int64_t{8}) ? int64_t{0} : int64_t{32}) + int64_t{2}),
      (int64_t{128} + ((int64_t{15} - lo) * int64_t{8}) + int64_t{3}),
      int64_t{246},
      xa_simd_modrm(hi, src)
    )
  );
}

// local
[[nodiscard]] AlVal xa_simd_mulx_m(auto acc, auto hi, auto lo, auto base, auto disp) {
  return xa_simd_emit(
    acc,
    al_cons(int64_t{196}, al_cons((((hi >= int64_t{8}) ? int64_t{0} : int64_t{128}) + int64_t{64} + ((base >= int64_t{8}) ? int64_t{0} : int64_t{32}) + int64_t{2}), al_cons((int64_t{128} + ((int64_t{15} - lo) * int64_t{8}) + int64_t{3}), al_cons(int64_t{246}, xa_simd_memop(hi, base, disp)))))
  );
}

// local
[[nodiscard]] AlVal xa_simd_vzeroall(auto acc) {
  return xa_simd_emit(acc, sexp(int64_t{197}, int64_t{252}, int64_t{119}));
}

// local
[[nodiscard]] AlVal xa_simd_vzeroupper(auto acc) {
  return xa_simd_emit(acc, sexp(int64_t{197}, int64_t{248}, int64_t{119}));
}

// local
[[nodiscard]] AlVal xa_simd_zero_hi_zmms(auto acc, auto i, auto end) {
  if (i > end) {
    return acc;
  } else {
    return xa_simd_zero_hi_zmms(xa_simd_zxor(acc, i, i, i), (i + int64_t{1}), end);
  }
}

// local
[[nodiscard]] AlVal xa_simd_wipe64(auto acc, auto off, auto n) {
  if (n == int64_t{0}) {
    return acc;
  } else {
    return xa_simd_wipe64(
      xa_simd_zst(acc, int64_t{4}, off, int64_t{0}),
      (off + int64_t{64}),
      (n - int64_t{1})
    );
  }
}

// local
[[nodiscard]] AlVal xa_simd_wipe16(auto acc, auto off, auto n) {
  if (n == int64_t{0}) {
    return acc;
  } else {
    return xa_simd_wipe16(
      xa_asm(acc, movdqu_mx(int64_t{4}, off, int64_t{1})),
      (off + int64_t{16}),
      (n - int64_t{1})
    );
  }
}

// local
[[nodiscard]] AlVal xa_simd_zero_xmms(auto acc, auto i) {
  if (i > int64_t{15}) {
    return acc;
  } else {
    return xa_simd_zero_xmms(xa_asm(acc, pxor_xx(i, i)), (i + int64_t{1}));
  }
}

/// Accumulate 5-term Poly1305 dot product into `dst` (clobbers 29).
// local
[[nodiscard]] AlVal xa_simd_p5_dot(auto acc, auto ll, auto dst, auto b0, auto b1, auto b2, auto b3, auto b4) {
  const auto a0 = xa_simd_p5_mulq(acc, ll, dst, int64_t{0}, b0);
  const auto a1 = xa_simd_p5_addq(
    xa_simd_p5_mulq(a0, ll, int64_t{29}, int64_t{1}, b1),
    ll,
    dst,
    dst,
    int64_t{29}
  );
  const auto a2 = xa_simd_p5_addq(
    xa_simd_p5_mulq(a1, ll, int64_t{29}, int64_t{2}, b2),
    ll,
    dst,
    dst,
    int64_t{29}
  );
  const auto a3 = xa_simd_p5_addq(
    xa_simd_p5_mulq(a2, ll, int64_t{29}, int64_t{3}, b3),
    ll,
    dst,
    dst,
    int64_t{29}
  );
  return xa_simd_p5_addq(
    xa_simd_p5_mulq(a3, ll, int64_t{29}, int64_t{4}, b4),
    ll,
    dst,
    dst,
    int64_t{29}
  );
}

/// Multiply 5-limb radix-2^26 H (regs 0..4) by R (regs 5..9) and S=5*R[1..4] (regs 10..13), mask 0x3FFFFFF in 14.
/// Works identically at ll=0 (scalar XMM r^k setup) and ll=2 (8-way ZMM bulk). Clobbers 24..29.
// local
[[nodiscard]] AlVal xa_simd_p5_mul(auto acc, auto ll) {
  const auto a0 = xa_simd_p5_dot(
    acc,
    ll,
    int64_t{24},
    int64_t{5},
    int64_t{13},
    int64_t{12},
    int64_t{11},
    int64_t{10}
  );
  const auto a1 = xa_simd_p5_dot(
    a0,
    ll,
    int64_t{25},
    int64_t{6},
    int64_t{5},
    int64_t{13},
    int64_t{12},
    int64_t{11}
  );
  const auto a2 = xa_simd_p5_dot(
    a1,
    ll,
    int64_t{26},
    int64_t{7},
    int64_t{6},
    int64_t{5},
    int64_t{13},
    int64_t{12}
  );
  const auto a3 = xa_simd_p5_dot(
    a2,
    ll,
    int64_t{27},
    int64_t{8},
    int64_t{7},
    int64_t{6},
    int64_t{5},
    int64_t{13}
  );
  const auto a4 = xa_simd_p5_dot(
    a3,
    ll,
    int64_t{28},
    int64_t{9},
    int64_t{8},
    int64_t{7},
    int64_t{6},
    int64_t{5}
  );
  const auto a5 = xa_simd_p5_addq(
    xa_simd_p5_andq(
      xa_simd_p5_srlq(a4, ll, int64_t{29}, int64_t{24}, int64_t{26}),
      ll,
      int64_t{0},
      int64_t{24},
      int64_t{14}
    ),
    ll,
    int64_t{25},
    int64_t{25},
    int64_t{29}
  );
  const auto a6 = xa_simd_p5_addq(
    xa_simd_p5_andq(
      xa_simd_p5_srlq(a5, ll, int64_t{29}, int64_t{25}, int64_t{26}),
      ll,
      int64_t{1},
      int64_t{25},
      int64_t{14}
    ),
    ll,
    int64_t{26},
    int64_t{26},
    int64_t{29}
  );
  const auto a7 = xa_simd_p5_addq(
    xa_simd_p5_andq(
      xa_simd_p5_srlq(a6, ll, int64_t{29}, int64_t{26}, int64_t{26}),
      ll,
      int64_t{2},
      int64_t{26},
      int64_t{14}
    ),
    ll,
    int64_t{27},
    int64_t{27},
    int64_t{29}
  );
  const auto a8 = xa_simd_p5_addq(
    xa_simd_p5_andq(
      xa_simd_p5_srlq(a7, ll, int64_t{29}, int64_t{27}, int64_t{26}),
      ll,
      int64_t{3},
      int64_t{27},
      int64_t{14}
    ),
    ll,
    int64_t{28},
    int64_t{28},
    int64_t{29}
  );
  const auto a9 = xa_simd_p5_addq(
    xa_simd_p5_andq(
      xa_simd_p5_srlq(a8, ll, int64_t{29}, int64_t{28}, int64_t{26}),
      ll,
      int64_t{4},
      int64_t{28},
      int64_t{14}
    ),
    ll,
    int64_t{0},
    int64_t{0},
    int64_t{29}
  );
  const auto a10 = xa_simd_p5_addq(
    xa_simd_p5_sllq(a9, ll, int64_t{29}, int64_t{29}, int64_t{2}),
    ll,
    int64_t{0},
    int64_t{0},
    int64_t{29}
  );
  return xa_simd_p5_addq(
    xa_simd_p5_andq(
      xa_simd_p5_srlq(a10, ll, int64_t{29}, int64_t{0}, int64_t{26}),
      ll,
      int64_t{0},
      int64_t{0},
      int64_t{14}
    ),
    ll,
    int64_t{1},
    int64_t{1},
    int64_t{29}
  );
}

/// Unpack 8 x 16-byte ciphertext blocks at [rcx + 0..127] (advancing rcx += 128) in lane order (0,4,1,5,2,6,3,7)
/// and add them (+2^128 pad bit in zmm15) into ZMM limbs 0..4 (clobbers 24, 25, 29, 30).
// local
[[nodiscard]] AlVal xa_simd_p5_addchunk(auto acc) {
  const auto a0 = xa_simd_p5_unpckh(
    xa_simd_p5_unpckl(
      xa_simd_zld(
        xa_simd_zld(acc, int64_t{24}, int64_t{1}, int64_t{0}),
        int64_t{25},
        int64_t{1},
        int64_t{64}
      ),
      int64_t{29},
      int64_t{24},
      int64_t{25}
    ),
    int64_t{30},
    int64_t{24},
    int64_t{25}
  );
  const auto a1 = xa_simd_p5_addq(
    xa_simd_p5_andq(a0, int64_t{2}, int64_t{24}, int64_t{29}, int64_t{14}),
    int64_t{2},
    int64_t{0},
    int64_t{0},
    int64_t{24}
  );
  const auto a2 = xa_simd_p5_addq(
    xa_simd_p5_andq(
      xa_simd_p5_srlq(a1, int64_t{2}, int64_t{24}, int64_t{29}, int64_t{26}),
      int64_t{2},
      int64_t{24},
      int64_t{24},
      int64_t{14}
    ),
    int64_t{2},
    int64_t{1},
    int64_t{1},
    int64_t{24}
  );
  const auto a3 = xa_simd_p5_addq(
    xa_simd_p5_andq(
      xa_simd_p5_orq(
        xa_simd_p5_sllq(
          xa_simd_p5_srlq(a2, int64_t{2}, int64_t{24}, int64_t{29}, int64_t{52}),
          int64_t{2},
          int64_t{25},
          int64_t{30},
          int64_t{12}
        ),
        int64_t{2},
        int64_t{24},
        int64_t{24},
        int64_t{25}
      ),
      int64_t{2},
      int64_t{24},
      int64_t{24},
      int64_t{14}
    ),
    int64_t{2},
    int64_t{2},
    int64_t{2},
    int64_t{24}
  );
  const auto a4 = xa_simd_p5_addq(
    xa_simd_p5_andq(
      xa_simd_p5_srlq(a3, int64_t{2}, int64_t{24}, int64_t{30}, int64_t{14}),
      int64_t{2},
      int64_t{24},
      int64_t{24},
      int64_t{14}
    ),
    int64_t{2},
    int64_t{3},
    int64_t{3},
    int64_t{24}
  );
  const auto a5 = xa_simd_p5_addq(
    xa_simd_p5_orq(
      xa_simd_p5_srlq(a4, int64_t{2}, int64_t{24}, int64_t{30}, int64_t{40}),
      int64_t{2},
      int64_t{24},
      int64_t{24},
      int64_t{15}
    ),
    int64_t{2},
    int64_t{4},
    int64_t{4},
    int64_t{24}
  );
  return xa_asm(a5, add_ri(int64_t{1}, int64_t{128}));
}

/// Store low 64 bits of xmm(li) (li=0..4) into lane `ln` of R_comb ([rsp+1536+64*li+8*ln]) and 5x into S_comb (li>=1).
// local
[[nodiscard]] AlVal xa_simd_p5_stlane(auto acc, auto li, auto ln) {
  if (li > int64_t{4}) {
    return acc;
  } else {
    const auto a0 = xa_asm(
      xa_simd_xst64(acc, int64_t{4}, int64_t{2720}, li),
      mov_rm(int64_t{0}, int64_t{4}, int64_t{2720}),
      mov_mr(int64_t{4}, (int64_t{1536} + (int64_t{64} * li) + (int64_t{8} * ln)), int64_t{0})
    );
    const auto a1 = [&]() -> AlVal {
      if (li > int64_t{0}) {
        return xa_asm(
          a0,
          mov_rr(int64_t{8}, int64_t{0}),
          shl_ri(int64_t{8}, int64_t{2}),
          add_rr(int64_t{8}, int64_t{0}),
          mov_mr(
            int64_t{4},
            (int64_t{1856} + (int64_t{64} * (li - int64_t{1})) + (int64_t{8} * ln)),
            int64_t{8}
          )
        );
      } else {
        return a0;
      }
    }();
    return xa_simd_p5_stlane(a1, (li + int64_t{1}), ln);
  }
}

/// Precompute r^1..r^8 into R_comb/S_comb (lanes 7,5,3,1,6,4,2,0 for k=1..8) and broadcast r^8 into R8/S8.
// local
[[nodiscard]] AlVal xa_simd_p5_pows(auto acc, auto lanes) {
  const auto ln = al_head(lanes);
  const auto a0 = xa_simd_p5_stlane(acc, int64_t{0}, ln);
  if (al_is_null(al_tail(lanes))) {
    const auto b0 = xa_simd_p5_bcast_r8(a0, int64_t{0});
    const auto b1 = xa_simd_p5_bcast_s8(b0, int64_t{1});
    return b1;
  } else {
    return xa_simd_p5_pows(xa_simd_p5_mul(a0, int64_t{0}), al_tail(lanes));
  }
}

// local
[[nodiscard]] AlVal xa_simd_p5_bcast_r8(auto acc, auto li) {
  if (li > int64_t{4}) {
    return acc;
  } else {
    const auto a0 = xa_asm(
      xa_simd_xst64(acc, int64_t{4}, int64_t{2720}, li),
      mov_rm(int64_t{0}, int64_t{4}, int64_t{2720}),
      mov_mr(int64_t{4}, int64_t{2728}, int64_t{0})
    );
    const auto a1 = xa_simd_zst(
      xa_simd_zbcast(a0, int64_t{24}, int64_t{4}, int64_t{2720}),
      int64_t{4},
      (int64_t{2112} + (int64_t{64} * li)),
      int64_t{24}
    );
    return xa_simd_p5_bcast_r8(a1, (li + int64_t{1}));
  }
}

// local
[[nodiscard]] AlVal xa_simd_p5_bcast_s8(auto acc, auto li) {
  if (li > int64_t{4}) {
    return acc;
  } else {
    const auto a0 = xa_asm(
      xa_simd_xst64(acc, int64_t{4}, int64_t{2720}, li),
      mov_rm(int64_t{0}, int64_t{4}, int64_t{2720}),
      mov_rr(int64_t{8}, int64_t{0}),
      shl_ri(int64_t{8}, int64_t{2}),
      add_rr(int64_t{8}, int64_t{0}),
      mov_mr(int64_t{4}, int64_t{2720}, int64_t{8}),
      mov_mr(int64_t{4}, int64_t{2728}, int64_t{8})
    );
    const auto a1 = xa_simd_zst(
      xa_simd_zbcast(a0, int64_t{24}, int64_t{4}, int64_t{2720}),
      int64_t{4},
      (int64_t{2432} + (int64_t{64} * (li - int64_t{1}))),
      int64_t{24}
    );
    return xa_simd_p5_bcast_s8(a1, (li + int64_t{1}));
  }
}

/// Initialize 8-way Poly1305 tables (R_comb, S_comb, R8, S8) + constants M26/PAD24, unpack scalar h_aad into H lane 0.
// local
[[nodiscard]] AlVal xa_simd_p5_init(auto acc) {
  const auto a0 = xa_simd_xld64(
    xa_asm(
      acc,
      mov_ri(int64_t{10}, int64_t{67108863}),
      mov_rr(int64_t{0}, int64_t{11}),
      and_rr(int64_t{0}, int64_t{10}),
      mov_mr(int64_t{4}, int64_t{1168}, int64_t{0}),
      mov_rr(int64_t{0}, int64_t{11}),
      shr_ri(int64_t{0}, int64_t{26}),
      and_rr(int64_t{0}, int64_t{10}),
      mov_mr(int64_t{4}, int64_t{1176}, int64_t{0}),
      mov_rm(int64_t{8}, int64_t{4}, int64_t{1064}),
      mov_rr(int64_t{0}, int64_t{11}),
      shr_ri(int64_t{0}, int64_t{52}),
      mov_rr(int64_t{9}, int64_t{8}),
      shl_ri(int64_t{9}, int64_t{12}),
      or_rr(int64_t{0}, int64_t{9}),
      and_rr(int64_t{0}, int64_t{10}),
      mov_mr(int64_t{4}, int64_t{1184}, int64_t{0}),
      mov_rr(int64_t{0}, int64_t{8}),
      shr_ri(int64_t{0}, int64_t{14}),
      and_rr(int64_t{0}, int64_t{10}),
      mov_mr(int64_t{4}, int64_t{1192}, int64_t{0}),
      mov_rr(int64_t{0}, int64_t{8}),
      shr_ri(int64_t{0}, int64_t{40}),
      mov_mr(int64_t{4}, int64_t{1200}, int64_t{0}),
      mov_mr(int64_t{4}, int64_t{2688}, int64_t{10}),
      mov_mr(int64_t{4}, int64_t{2696}, int64_t{10}),
      mov_ri(int64_t{0}, int64_t{16777216}),
      mov_mr(int64_t{4}, int64_t{2704}, int64_t{0}),
      mov_mr(int64_t{4}, int64_t{2712}, int64_t{0})
    ),
    int64_t{14},
    int64_t{4},
    int64_t{2688}
  );
  const auto a1 = xa_simd_p5_ld_r1(a0, int64_t{0});
  const auto a2 = xa_simd_p5_pows(
    a1,
    sexp(
      int64_t{7},
      int64_t{5},
      int64_t{3},
      int64_t{1},
      int64_t{6},
      int64_t{4},
      int64_t{2},
      int64_t{0}
    )
  );
  const auto a3 = xa_simd_wipe64(
    xa_simd_zxor(a2, int64_t{0}, int64_t{0}, int64_t{0}),
    int64_t{1216},
    int64_t{5}
  );
  const auto a4 = xa_asm(
    a3,
    mov_ri(int64_t{10}, int64_t{67108863}),
    mov_rr(int64_t{0}, int64_t{14}),
    and_rr(int64_t{0}, int64_t{10}),
    mov_mr(int64_t{4}, int64_t{1216}, int64_t{0}),
    mov_rr(int64_t{0}, int64_t{14}),
    shr_ri(int64_t{0}, int64_t{26}),
    and_rr(int64_t{0}, int64_t{10}),
    mov_mr(int64_t{4}, int64_t{1280}, int64_t{0}),
    mov_rr(int64_t{0}, int64_t{14}),
    shr_ri(int64_t{0}, int64_t{52}),
    mov_rr(int64_t{9}, int64_t{3}),
    shl_ri(int64_t{9}, int64_t{12}),
    or_rr(int64_t{0}, int64_t{9}),
    and_rr(int64_t{0}, int64_t{10}),
    mov_mr(int64_t{4}, int64_t{1344}, int64_t{0}),
    mov_rr(int64_t{0}, int64_t{3}),
    shr_ri(int64_t{0}, int64_t{14}),
    and_rr(int64_t{0}, int64_t{10}),
    mov_mr(int64_t{4}, int64_t{1408}, int64_t{0}),
    mov_rr(int64_t{0}, int64_t{3}),
    shr_ri(int64_t{0}, int64_t{40}),
    mov_rr(int64_t{9}, int64_t{5}),
    shl_ri(int64_t{9}, int64_t{24}),
    or_rr(int64_t{0}, int64_t{9}),
    mov_mr(int64_t{4}, int64_t{1472}, int64_t{0})
  );
  return a4;
}

// local
[[nodiscard]] AlVal xa_simd_p5_ld_r1(auto acc, auto li) {
  if (li > int64_t{4}) {
    return acc;
  } else {
    const auto a0 = xa_simd_xld64(
      xa_simd_xld64(
        xa_asm(
          acc,
          mov_rm(int64_t{0}, int64_t{4}, (int64_t{1168} + (int64_t{8} * li))),
          mov_mr(int64_t{4}, int64_t{2720}, int64_t{0}),
          xor_rr(int64_t{8}, int64_t{8}),
          mov_mr(int64_t{4}, int64_t{2728}, int64_t{8})
        ),
        li,
        int64_t{4},
        int64_t{2720}
      ),
      (li + int64_t{5}),
      int64_t{4},
      int64_t{2720}
    );
    const auto a1 = [&]() -> AlVal {
      if (li > int64_t{0}) {
        return xa_simd_p5_addq(
          xa_simd_p5_sllq(a0, int64_t{0}, (li + int64_t{9}), li, int64_t{2}),
          int64_t{0},
          (li + int64_t{9}),
          (li + int64_t{9}),
          li
        );
      } else {
        return a0;
      }
    }();
    return xa_simd_p5_ld_r1(a1, (li + int64_t{1}));
  }
}

/// Load ZMM Poly1305 state (H in 0..4, R in 5..9, S in 10..13, M26 in 14, PAD24 in 15) from stack offsets `roff`/`soff`.
// local
[[nodiscard]] AlVal xa_simd_p5_load_state(auto acc, auto roff, auto soff) {
  const auto a0 = xa_simd_zld(
    xa_simd_zld(
      xa_simd_zld(
        xa_simd_zld(
          xa_simd_zld(acc, int64_t{0}, int64_t{4}, int64_t{1216}),
          int64_t{1},
          int64_t{4},
          int64_t{1280}
        ),
        int64_t{2},
        int64_t{4},
        int64_t{1344}
      ),
      int64_t{3},
      int64_t{4},
      int64_t{1408}
    ),
    int64_t{4},
    int64_t{4},
    int64_t{1472}
  );
  const auto a1 = xa_simd_zld(
    xa_simd_zld(
      xa_simd_zld(
        xa_simd_zld(
          xa_simd_zld(a0, int64_t{5}, int64_t{4}, roff),
          int64_t{6},
          int64_t{4},
          (roff + int64_t{64})
        ),
        int64_t{7},
        int64_t{4},
        (roff + int64_t{128})
      ),
      int64_t{8},
      int64_t{4},
      (roff + int64_t{192})
    ),
    int64_t{9},
    int64_t{4},
    (roff + int64_t{256})
  );
  const auto a2 = xa_simd_zld(
    xa_simd_zld(
      xa_simd_zld(
        xa_simd_zld(a1, int64_t{10}, int64_t{4}, soff),
        int64_t{11},
        int64_t{4},
        (soff + int64_t{64})
      ),
      int64_t{12},
      int64_t{4},
      (soff + int64_t{128})
    ),
    int64_t{13},
    int64_t{4},
    (soff + int64_t{192})
  );
  return xa_simd_zbcast(
    xa_simd_zbcast(a2, int64_t{14}, int64_t{4}, int64_t{2688}),
    int64_t{15},
    int64_t{4},
    int64_t{2704}
  );
}

// local
[[nodiscard]] AlVal xa_simd_p5_store_h(auto acc) {
  return xa_simd_zst(
    xa_simd_zst(
      xa_simd_zst(
        xa_simd_zst(
          xa_simd_zst(acc, int64_t{4}, int64_t{1216}, int64_t{0}),
          int64_t{4},
          int64_t{1280},
          int64_t{1}
        ),
        int64_t{4},
        int64_t{1344},
        int64_t{2}
      ),
      int64_t{4},
      int64_t{1408},
      int64_t{3}
    ),
    int64_t{4},
    int64_t{1472},
    int64_t{4}
  );
}

/// Run `cnt` iterations of `H = mul5(H, R8) + chunk` (each chunk = 128 B).
// local
[[nodiscard]] AlVal xa_simd_p5_steps(auto acc, auto cnt) {
  if (cnt == int64_t{0}) {
    return acc;
  } else {
    return xa_simd_p5_steps(
      xa_simd_p5_addchunk(xa_simd_p5_mul(acc, int64_t{2})),
      (cnt - int64_t{1})
    );
  }
}

/// Horizontally sum all 8 qwords of zmm(li) (li=0..4) and store low 64 bits to [rsp + 1168 + 8*li] (uses 24).
// local
[[nodiscard]] AlVal xa_simd_p5_hsum(auto acc, auto li) {
  if (li > int64_t{4}) {
    return acc;
  } else {
    const auto a0 = xa_simd_p5_addq(
      xa_simd_zshuf64(acc, int64_t{24}, li, li, int64_t{238}),
      int64_t{2},
      li,
      li,
      int64_t{24}
    );
    const auto a1 = xa_simd_p5_addq(
      xa_simd_zshuf64(a0, int64_t{24}, li, li, int64_t{85}),
      int64_t{2},
      li,
      li,
      int64_t{24}
    );
    const auto a2 = xa_simd_p5_addq(
      xa_simd_zpshufd(a1, int64_t{24}, li, int64_t{78}),
      int64_t{2},
      li,
      li,
      int64_t{24}
    );
    const auto a3 = xa_asm(
      xa_simd_xst64(a2, int64_t{4}, int64_t{2720}, li),
      mov_rm(int64_t{0}, int64_t{4}, int64_t{2720}),
      mov_mr(int64_t{4}, (int64_t{1168} + (int64_t{8} * li)), int64_t{0})
    );
    return xa_simd_p5_hsum(a3, (li + int64_t{1}));
  }
}

/// Finalize 8-way ZMM Poly1305: multiply H by R_comb, horizontal sum, carry-propagate 5 limbs -> scalar (r14, rbx=3, rbp=5).
// local
[[nodiscard]] AlVal xa_simd_p5_finish(auto acc) {
  const auto a0 = xa_simd_p5_hsum(
    xa_simd_p5_mul(xa_simd_p5_load_state(acc, int64_t{1536}, int64_t{1856}), int64_t{2}),
    int64_t{0}
  );
  return xa_asm(
    a0,
    mov_rm(int64_t{8}, int64_t{4}, int64_t{1168}),
    mov_rm(int64_t{9}, int64_t{4}, int64_t{1176}),
    mov_rm(int64_t{10}, int64_t{4}, int64_t{1184}),
    mov_rm(int64_t{2}, int64_t{4}, int64_t{1192}),
    mov_rm(int64_t{0}, int64_t{4}, int64_t{1200}),
    mov_ri(int64_t{14}, int64_t{67108863}),
    mov_rr(int64_t{3}, int64_t{8}),
    shr_ri(int64_t{3}, int64_t{26}),
    and_rr(int64_t{8}, int64_t{14}),
    add_rr(int64_t{9}, int64_t{3}),
    mov_rr(int64_t{3}, int64_t{9}),
    shr_ri(int64_t{3}, int64_t{26}),
    and_rr(int64_t{9}, int64_t{14}),
    add_rr(int64_t{10}, int64_t{3}),
    mov_rr(int64_t{3}, int64_t{10}),
    shr_ri(int64_t{3}, int64_t{26}),
    and_rr(int64_t{10}, int64_t{14}),
    add_rr(int64_t{2}, int64_t{3}),
    mov_rr(int64_t{3}, int64_t{2}),
    shr_ri(int64_t{3}, int64_t{26}),
    and_rr(int64_t{2}, int64_t{14}),
    add_rr(int64_t{0}, int64_t{3}),
    mov_rr(int64_t{3}, int64_t{0}),
    shr_ri(int64_t{3}, int64_t{26}),
    and_rr(int64_t{0}, int64_t{14}),
    add_rr(int64_t{8}, int64_t{3}),
    shl_ri(int64_t{3}, int64_t{2}),
    add_rr(int64_t{8}, int64_t{3}),
    mov_rr(int64_t{3}, int64_t{8}),
    shr_ri(int64_t{3}, int64_t{26}),
    and_rr(int64_t{8}, int64_t{14}),
    add_rr(int64_t{9}, int64_t{3}),
    mov_rr(int64_t{3}, int64_t{9}),
    shr_ri(int64_t{3}, int64_t{26}),
    and_rr(int64_t{9}, int64_t{14}),
    add_rr(int64_t{10}, int64_t{3}),
    mov_rr(int64_t{3}, int64_t{10}),
    shr_ri(int64_t{3}, int64_t{26}),
    and_rr(int64_t{10}, int64_t{14}),
    add_rr(int64_t{2}, int64_t{3}),
    mov_rr(int64_t{3}, int64_t{2}),
    shr_ri(int64_t{3}, int64_t{26}),
    and_rr(int64_t{2}, int64_t{14}),
    add_rr(int64_t{0}, int64_t{3}),
    mov_rr(int64_t{14}, int64_t{9}),
    shl_ri(int64_t{14}, int64_t{26}),
    or_rr(int64_t{14}, int64_t{8}),
    mov_rr(int64_t{3}, int64_t{10}),
    shl_ri(int64_t{3}, int64_t{52}),
    or_rr(int64_t{14}, int64_t{3}),
    mov_rr(int64_t{3}, int64_t{10}),
    shr_ri(int64_t{3}, int64_t{12}),
    shl_ri(int64_t{2}, int64_t{14}),
    or_rr(int64_t{3}, int64_t{2}),
    mov_rr(int64_t{5}, int64_t{0}),
    shl_ri(int64_t{5}, int64_t{40}),
    or_rr(int64_t{3}, int64_t{5}),
    mov_rr(int64_t{5}, int64_t{0}),
    shr_ri(int64_t{5}, int64_t{24})
  );
}

// local
[[nodiscard]] AlVal xa_simd_poly_blk(auto acc, auto base, auto disp) {
  const auto a0 = xa_simd_adc_ri8(
    xa_simd_adcq_m(
      xa_simd_addq_m(acc, int64_t{14}, base, disp),
      int64_t{3},
      base,
      (disp + int64_t{8})
    ),
    int64_t{5},
    int64_t{1}
  );
  const auto a1 = xa_simd_mulx_m(
    xa_simd_mulx(
      xa_asm(a0, mov_rr(int64_t{2}, int64_t{14})),
      int64_t{8},
      int64_t{14},
      int64_t{11}
    ),
    int64_t{10},
    int64_t{9},
    int64_t{4},
    int64_t{1064}
  );
  const auto a2 = xa_simd_mulx_m(
    xa_asm(a1, mov_rr(int64_t{2}, int64_t{3})),
    int64_t{3},
    int64_t{0},
    int64_t{4},
    int64_t{1072}
  );
  const auto a3 = xa_asm(
    xa_simd_mulx(
      xa_asm(a2, add_rr(int64_t{14}, int64_t{0}), adc_rr(int64_t{8}, int64_t{3})),
      int64_t{3},
      int64_t{0},
      int64_t{11}
    ),
    add_rr(int64_t{9}, int64_t{0}),
    adc_rr(int64_t{10}, int64_t{3})
  );
  const auto a4 = xa_simd_adc_ri8(
    xa_asm(
      xa_simd_imulq_m(
        xa_asm(a3, mov_rr(int64_t{3}, int64_t{5})),
        int64_t{3},
        int64_t{4},
        int64_t{1072}
      ),
      add_rr(int64_t{9}, int64_t{3}),
      mov_rr(int64_t{3}, int64_t{8})
    ),
    int64_t{10},
    int64_t{0}
  );
  return xa_simd_adc_ri8(
    xa_simd_adc_ri8(
      xa_asm(
        a4,
        imul_rr(int64_t{5}, int64_t{11}),
        add_rr(int64_t{3}, int64_t{9}),
        mov_ri(int64_t{0}, int64_t{-4}),
        adc_rr(int64_t{10}, int64_t{5}),
        and_rr(int64_t{0}, int64_t{10}),
        mov_rr(int64_t{5}, int64_t{10}),
        shr_ri(int64_t{10}, int64_t{2}),
        and_ri(int64_t{5}, int64_t{3}),
        add_rr(int64_t{0}, int64_t{10}),
        add_rr(int64_t{14}, int64_t{0})
      ),
      int64_t{3},
      int64_t{0}
    ),
    int64_t{5},
    int64_t{0}
  );
}

// local
[[nodiscard]] AlVal xa_simd_poly_buf(auto acc, auto p) {
  const auto a0 = xa_asm(
    acc,
    label(al_cat(p, "_16")),
    cmp_ri(int64_t{6}, int64_t{16}),
    jcc("b", al_cat(p, "_rem"))
  );
  const auto a1 = xa_asm(
    xa_simd_poly_blk(a0, int64_t{1}, int64_t{0}),
    add_ri(int64_t{1}, int64_t{16}),
    sub_ri(int64_t{6}, int64_t{16}),
    jmp(al_cat(p, "_16")),
    label(al_cat(p, "_rem")),
    cmp_ri(int64_t{6}, int64_t{0}),
    jcc("e", al_cat(p, "_done")),
    xor_rr(int64_t{0}, int64_t{0})
  );
  const auto a2 = xa_asm(
    xa_simd_stq(
      xa_simd_stq(a1, int64_t{4}, int64_t{1024}, int64_t{0}),
      int64_t{4},
      int64_t{1032},
      int64_t{0}
    ),
    xor_rr(int64_t{7}, int64_t{7}),
    label(al_cat(p, "_cp")),
    movzx_rm8(int64_t{0}, int64_t{1}, int64_t{0}),
    mov_rr(int64_t{8}, int64_t{4}),
    add_ri(int64_t{8}, int64_t{1024}),
    add_rr(int64_t{8}, int64_t{7}),
    mov_mr8(int64_t{8}, int64_t{0}, int64_t{0}),
    add_ri(int64_t{1}, int64_t{1}),
    add_ri(int64_t{7}, int64_t{1}),
    cmp_rr(int64_t{7}, int64_t{6}),
    jcc("b", al_cat(p, "_cp"))
  );
  return xa_asm(xa_simd_poly_blk(a2, int64_t{4}, int64_t{1024}), label(al_cat(p, "_done")));
}

// local
[[nodiscard]] AlVal xa_simd_cc16_ad(auto acc, auto rot) {
  const auto a0 = xa_simd_zaddd(
    xa_simd_zaddd(
      xa_simd_zaddd(
        xa_simd_zaddd(acc, int64_t{0}, int64_t{0}, int64_t{1}),
        int64_t{4},
        int64_t{4},
        int64_t{5}
      ),
      int64_t{8},
      int64_t{8},
      int64_t{9}
    ),
    int64_t{12},
    int64_t{12},
    int64_t{13}
  );
  const auto a1 = xa_simd_zxor(
    xa_simd_zxor(
      xa_simd_zxor(
        xa_simd_zxor(a0, int64_t{3}, int64_t{3}, int64_t{0}),
        int64_t{7},
        int64_t{7},
        int64_t{4}
      ),
      int64_t{11},
      int64_t{11},
      int64_t{8}
    ),
    int64_t{15},
    int64_t{15},
    int64_t{12}
  );
  return xa_simd_zprold(
    xa_simd_zprold(
      xa_simd_zprold(
        xa_simd_zprold(a1, int64_t{3}, int64_t{3}, rot),
        int64_t{7},
        int64_t{7},
        rot
      ),
      int64_t{11},
      int64_t{11},
      rot
    ),
    int64_t{15},
    int64_t{15},
    rot
  );
}

// local
[[nodiscard]] AlVal xa_simd_cc16_cb(auto acc, auto rot) {
  const auto a0 = xa_simd_zaddd(
    xa_simd_zaddd(
      xa_simd_zaddd(
        xa_simd_zaddd(acc, int64_t{2}, int64_t{2}, int64_t{3}),
        int64_t{6},
        int64_t{6},
        int64_t{7}
      ),
      int64_t{10},
      int64_t{10},
      int64_t{11}
    ),
    int64_t{14},
    int64_t{14},
    int64_t{15}
  );
  const auto a1 = xa_simd_zxor(
    xa_simd_zxor(
      xa_simd_zxor(
        xa_simd_zxor(a0, int64_t{1}, int64_t{1}, int64_t{2}),
        int64_t{5},
        int64_t{5},
        int64_t{6}
      ),
      int64_t{9},
      int64_t{9},
      int64_t{10}
    ),
    int64_t{13},
    int64_t{13},
    int64_t{14}
  );
  return xa_simd_zprold(
    xa_simd_zprold(
      xa_simd_zprold(
        xa_simd_zprold(a1, int64_t{1}, int64_t{1}, rot),
        int64_t{5},
        int64_t{5},
        rot
      ),
      int64_t{9},
      int64_t{9},
      rot
    ),
    int64_t{13},
    int64_t{13},
    rot
  );
}

// local
[[nodiscard]] AlVal xa_simd_cc16_shuf(auto acc, auto ib, auto ic, auto id) {
  const auto a0 = xa_simd_zpshufd(
    xa_simd_zpshufd(
      xa_simd_zpshufd(
        xa_simd_zpshufd(acc, int64_t{1}, int64_t{1}, ib),
        int64_t{5},
        int64_t{5},
        ib
      ),
      int64_t{9},
      int64_t{9},
      ib
    ),
    int64_t{13},
    int64_t{13},
    ib
  );
  const auto a1 = xa_simd_zpshufd(
    xa_simd_zpshufd(
      xa_simd_zpshufd(
        xa_simd_zpshufd(a0, int64_t{2}, int64_t{2}, ic),
        int64_t{6},
        int64_t{6},
        ic
      ),
      int64_t{10},
      int64_t{10},
      ic
    ),
    int64_t{14},
    int64_t{14},
    ic
  );
  return xa_simd_zpshufd(
    xa_simd_zpshufd(
      xa_simd_zpshufd(
        xa_simd_zpshufd(a1, int64_t{3}, int64_t{3}, id),
        int64_t{7},
        int64_t{7},
        id
      ),
      int64_t{11},
      int64_t{11},
      id
    ),
    int64_t{15},
    int64_t{15},
    id
  );
}

/// Pure 16-block ZMM ChaCha20 double round (full 4-IPC vector speed, zero scalar stalls).
// local
[[nodiscard]] AlVal xa_simd_cc16_dround(auto acc) {
  const auto a0 = xa_simd_cc16_cb(xa_simd_cc16_ad(acc, int64_t{16}), int64_t{12});
  const auto a1 = xa_simd_cc16_cb(xa_simd_cc16_ad(a0, int64_t{8}), int64_t{7});
  const auto a2 = xa_simd_cc16_cb(
    xa_simd_cc16_ad(
      xa_simd_cc16_shuf(a1, int64_t{57}, int64_t{78}, int64_t{147}),
      int64_t{16}
    ),
    int64_t{12}
  );
  const auto a3 = xa_simd_cc16_cb(xa_simd_cc16_ad(a2, int64_t{8}), int64_t{7});
  return xa_simd_cc16_shuf(a3, int64_t{147}, int64_t{78}, int64_t{57});
}

/// Feed-forward + 4x4 128-bit transpose of group `g` (4 blocks = 256 B) using zmm24..27; XOR into [rdi] or store tail.
// local
[[nodiscard]] AlVal xa_simd_cc16_out(auto acc, auto g, auto ks) {
  const auto a = (int64_t{4} * g);
  const auto b = (a + int64_t{1});
  const auto c = (a + int64_t{2});
  const auto d = (a + int64_t{3});
  const auto off = (int64_t{256} * g);
  const auto a0 = xa_simd_zaddd(
    xa_simd_zaddd(
      xa_simd_zaddd(xa_simd_zaddd(acc, a, a, int64_t{16}), b, b, int64_t{17}),
      c,
      c,
      int64_t{18}
    ),
    d,
    d,
    (int64_t{19} + g)
  );
  const auto a1 = xa_simd_zshuf64(
    xa_simd_zshuf64(
      xa_simd_zshuf64(
        xa_simd_zshuf64(a0, int64_t{24}, a, b, int64_t{68}),
        int64_t{25},
        a,
        b,
        int64_t{238}
      ),
      int64_t{26},
      c,
      d,
      int64_t{68}
    ),
    int64_t{27},
    c,
    d,
    int64_t{238}
  );
  const auto a2 = xa_simd_zshuf64(
    xa_simd_zshuf64(
      xa_simd_zshuf64(
        xa_simd_zshuf64(a1, a, int64_t{24}, int64_t{26}, int64_t{136}),
        b,
        int64_t{24},
        int64_t{26},
        int64_t{221}
      ),
      c,
      int64_t{25},
      int64_t{27},
      int64_t{136}
    ),
    d,
    int64_t{25},
    int64_t{27},
    int64_t{221}
  );
  if (al_truthy(ks)) {
    return xa_simd_zst(
      xa_simd_zst(
        xa_simd_zst(xa_simd_zst(a2, int64_t{4}, off, a), int64_t{4}, (off + int64_t{64}), b),
        int64_t{4},
        (off + int64_t{128}),
        c
      ),
      int64_t{4},
      (off + int64_t{192}),
      d
    );
  } else {
    const auto x0 = xa_simd_zst(xa_simd_zxorm(a2, a, a, int64_t{6}, off), int64_t{7}, off, a);
    const auto x1 = xa_simd_zst(
      xa_simd_zxorm(x0, b, b, int64_t{6}, (off + int64_t{64})),
      int64_t{7},
      (off + int64_t{64}),
      b
    );
    const auto x2 = xa_simd_zst(
      xa_simd_zxorm(x1, c, c, int64_t{6}, (off + int64_t{128})),
      int64_t{7},
      (off + int64_t{128}),
      c
    );
    return xa_simd_zst(
      xa_simd_zxorm(x2, d, d, int64_t{6}, (off + int64_t{192})),
      int64_t{7},
      (off + int64_t{192}),
      d
    );
  }
}

/// Load 16 blocks from zmm16..22, run 10 double rounds, output, step zmm19..22 += zmm23.
// local
[[nodiscard]] AlVal xa_simd_cc16_batch(auto acc, auto p, auto ks) {
  const auto a0 = xa_simd_zxor(
    xa_simd_zxor(
      xa_simd_zxor(
        xa_simd_zxor(
          xa_simd_zxor(acc, int64_t{27}, int64_t{27}, int64_t{27}),
          int64_t{0},
          int64_t{16},
          int64_t{27}
        ),
        int64_t{1},
        int64_t{17},
        int64_t{27}
      ),
      int64_t{2},
      int64_t{18},
      int64_t{27}
    ),
    int64_t{3},
    int64_t{19},
    int64_t{27}
  );
  const auto a1 = xa_simd_zxor(
    xa_simd_zxor(
      xa_simd_zxor(
        xa_simd_zxor(a0, int64_t{4}, int64_t{16}, int64_t{27}),
        int64_t{5},
        int64_t{17},
        int64_t{27}
      ),
      int64_t{6},
      int64_t{18},
      int64_t{27}
    ),
    int64_t{7},
    int64_t{20},
    int64_t{27}
  );
  const auto a2 = xa_simd_zxor(
    xa_simd_zxor(
      xa_simd_zxor(
        xa_simd_zxor(a1, int64_t{8}, int64_t{16}, int64_t{27}),
        int64_t{9},
        int64_t{17},
        int64_t{27}
      ),
      int64_t{10},
      int64_t{18},
      int64_t{27}
    ),
    int64_t{11},
    int64_t{21},
    int64_t{27}
  );
  const auto a3 = xa_simd_zxor(
    xa_simd_zxor(
      xa_simd_zxor(
        xa_simd_zxor(a2, int64_t{12}, int64_t{16}, int64_t{27}),
        int64_t{13},
        int64_t{17},
        int64_t{27}
      ),
      int64_t{14},
      int64_t{18},
      int64_t{27}
    ),
    int64_t{15},
    int64_t{22},
    int64_t{27}
  );
  const auto a4 = xa_simd_cc16_dround(
    xa_asm(
      xa_simd_stq(
        xa_asm(a3, mov_ri(int64_t{0}, int64_t{10})),
        int64_t{4},
        int64_t{1088},
        int64_t{0}
      ),
      label(al_cat(p, "_r"))
    )
  );
  const auto a5 = xa_simd_stq(
    xa_asm(
      xa_simd_ldq(a4, int64_t{0}, int64_t{4}, int64_t{1088}),
      sub_ri(int64_t{0}, int64_t{1})
    ),
    int64_t{4},
    int64_t{1088},
    int64_t{0}
  );
  const auto a6 = xa_asm(a5, jcc("ne", al_cat(p, "_r")));
  const auto a8 = xa_simd_cc16_out(
    xa_simd_cc16_out(
      xa_simd_cc16_out(xa_simd_cc16_out(a6, int64_t{0}, ks), int64_t{1}, ks),
      int64_t{2},
      ks
    ),
    int64_t{3},
    ks
  );
  return xa_simd_zaddd(
    xa_simd_zaddd(
      xa_simd_zaddd(
        xa_simd_zaddd(a8, int64_t{19}, int64_t{19}, int64_t{23}),
        int64_t{20},
        int64_t{20},
        int64_t{23}
      ),
      int64_t{21},
      int64_t{21},
      int64_t{23}
    ),
    int64_t{22},
    int64_t{22},
    int64_t{23}
  );
}

// local
[[nodiscard]] AlVal xa_simd_cc16_setup(auto acc) {
  const auto a0 = xa_simd_stq(
    xa_asm(
      acc,
      label("rt_aead_chacha20_avx512"),
      push(int64_t{3}),
      push(int64_t{5}),
      push(int64_t{14}),
      sub_ri(int64_t{4}, int64_t{2752})
    ),
    int64_t{4},
    int64_t{1056},
    int64_t{7}
  );
  const auto a1 = xa_simd_zbcast(
    xa_simd_store_u32s(
      a0,
      int64_t{0},
      int64_t{1104},
      sexp(int64_t{1634760805}, int64_t{857760878}, int64_t{2036477234}, int64_t{1797285236})
    ),
    int64_t{16},
    int64_t{4},
    int64_t{1104}
  );
  const auto a2 = xa_simd_zbcast(
    xa_simd_zbcast(
      xa_simd_ldq(a1, int64_t{0}, int64_t{7}, int64_t{0}),
      int64_t{17},
      int64_t{0},
      int64_t{0}
    ),
    int64_t{18},
    int64_t{0},
    int64_t{16}
  );
  const auto a3 = xa_asm(
    xa_simd_ldq(a2, int64_t{6}, int64_t{7}, int64_t{8}),
    mov_ri(int64_t{0}, int64_t{1}),
    mov_mr32(int64_t{4}, int64_t{1024}, int64_t{0}),
    mov_rm32(int64_t{0}, int64_t{6}, int64_t{0}),
    mov_mr32(int64_t{4}, int64_t{1028}, int64_t{0}),
    mov_rm32(int64_t{0}, int64_t{6}, int64_t{4}),
    mov_mr32(int64_t{4}, int64_t{1032}, int64_t{0}),
    mov_rm32(int64_t{0}, int64_t{6}, int64_t{8}),
    mov_mr32(int64_t{4}, int64_t{1036}, int64_t{0})
  );
  const auto a4 = xa_simd_zld(
    xa_simd_store_u32s(
      xa_simd_zbcast(a3, int64_t{19}, int64_t{4}, int64_t{1024}),
      int64_t{0},
      int64_t{1104},
      sexp(
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{1},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{2},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{3},
        int64_t{0},
        int64_t{0},
        int64_t{0}
      )
    ),
    int64_t{24},
    int64_t{4},
    int64_t{1104}
  );
  const auto a5 = xa_simd_zbcast(
    xa_simd_store_u32s(
      xa_simd_zaddd(a4, int64_t{19}, int64_t{19}, int64_t{24}),
      int64_t{0},
      int64_t{1104},
      sexp(int64_t{4}, int64_t{0}, int64_t{0}, int64_t{0})
    ),
    int64_t{24},
    int64_t{4},
    int64_t{1104}
  );
  const auto a6 = xa_simd_zaddd(
    xa_simd_zaddd(
      xa_simd_zaddd(a5, int64_t{20}, int64_t{19}, int64_t{24}),
      int64_t{21},
      int64_t{20},
      int64_t{24}
    ),
    int64_t{22},
    int64_t{21},
    int64_t{24}
  );
  const auto a7 = xa_simd_zxor(
    xa_simd_zbcast(
      xa_simd_store_u32s(
        a6,
        int64_t{0},
        int64_t{1104},
        sexp(int64_t{16}, int64_t{0}, int64_t{0}, int64_t{0})
      ),
      int64_t{23},
      int64_t{4},
      int64_t{1104}
    ),
    int64_t{27},
    int64_t{27},
    int64_t{27}
  );
  const auto a8 = xa_simd_ldq(
    xa_simd_ldq(a7, int64_t{0}, int64_t{7}, int64_t{72}),
    int64_t{11},
    int64_t{0},
    int64_t{0}
  );
  const auto a9 = xa_simd_ldq(
    xa_asm(
      a8,
      mov_ri(int64_t{8}, int64_t{1152921487695413247LL}),
      and_rr(int64_t{11}, int64_t{8})
    ),
    int64_t{9},
    int64_t{0},
    int64_t{8}
  );
  const auto a10 = xa_simd_stq(
    xa_asm(
      a9,
      mov_ri(int64_t{8}, int64_t{1152921487695413244LL}),
      and_rr(int64_t{9}, int64_t{8})
    ),
    int64_t{4},
    int64_t{1064},
    int64_t{9}
  );
  const auto a11 = xa_simd_stq(
    xa_asm(
      a10,
      mov_rr(int64_t{10}, int64_t{9}),
      shr_ri(int64_t{10}, int64_t{2}),
      add_rr(int64_t{10}, int64_t{9})
    ),
    int64_t{4},
    int64_t{1072},
    int64_t{10}
  );
  const auto a12 = xa_simd_stq(
    xa_simd_ldq(
      xa_simd_stq(
        xa_simd_ldq(a11, int64_t{8}, int64_t{0}, int64_t{16}),
        int64_t{4},
        int64_t{1040},
        int64_t{8}
      ),
      int64_t{8},
      int64_t{0},
      int64_t{24}
    ),
    int64_t{4},
    int64_t{1048},
    int64_t{8}
  );
  return xa_asm(
    a12,
    xor_rr(int64_t{14}, int64_t{14}),
    xor_rr(int64_t{3}, int64_t{3}),
    xor_rr(int64_t{5}, int64_t{5})
  );
}

// local
[[nodiscard]] AlVal xa_simd_cc16_adv(auto acc) {
  return xa_simd_stq(
    xa_asm(
      xa_simd_ldq(
        xa_asm(acc, add_ri(int64_t{6}, int64_t{1024}), add_ri(int64_t{7}, int64_t{1024})),
        int64_t{0},
        int64_t{4},
        int64_t{1080}
      ),
      sub_ri(int64_t{0}, int64_t{1024})
    ),
    int64_t{4},
    int64_t{1080},
    int64_t{0}
  );
}

// local
[[nodiscard]] AlVal xa_simd_cc16_body(auto acc) {
  const auto a0 = xa_simd_ldq(
    xa_simd_ldq(acc, int64_t{1}, int64_t{7}, int64_t{16}),
    int64_t{6},
    int64_t{7},
    int64_t{24}
  );
  const auto a1 = xa_simd_ldq(xa_simd_poly_buf(a0, ".Lcz16_aad"), int64_t{0}, int64_t{4}, int64_t{1056});
  const auto a2 = xa_simd_ldq(
    xa_simd_ldq(
      xa_simd_ldq(a1, int64_t{6}, int64_t{0}, int64_t{32}),
      int64_t{7},
      int64_t{0},
      int64_t{48}
    ),
    int64_t{8},
    int64_t{0},
    int64_t{40}
  );
  const auto a3 = xa_simd_stq(
    xa_asm(
      xa_simd_ldq(
        xa_asm(
          xa_simd_stq(a2, int64_t{4}, int64_t{1080}, int64_t{8}),
          mov_rr(int64_t{1}, int64_t{7})
        ),
        int64_t{8},
        int64_t{0},
        int64_t{64}
      ),
      test_rr(int64_t{8}, int64_t{8}),
      cmovcc("ne", int64_t{1}, int64_t{6})
    ),
    int64_t{4},
    int64_t{1096},
    int64_t{1}
  );
  const auto a4 = xa_asm(
    xa_simd_ldq(a3, int64_t{0}, int64_t{4}, int64_t{1080}),
    cmp_ri(int64_t{0}, int64_t{1024}),
    jcc("b", ".Lcz16_tail")
  );
  const auto a5 = xa_simd_p5_store_h(
    xa_simd_p5_steps(
      xa_simd_p5_addchunk(
        xa_simd_p5_load_state(
          xa_simd_p5_init(xa_simd_cc16_adv(xa_simd_cc16_batch(a4, ".Lcz16_b0", nullptr))),
          int64_t{2112},
          int64_t{2432}
        )
      ),
      int64_t{7}
    )
  );
  const auto a6 = xa_asm(
    xa_simd_ldq(xa_asm(a5, label(".Lcz16_lp")), int64_t{0}, int64_t{4}, int64_t{1080}),
    cmp_ri(int64_t{0}, int64_t{1024}),
    jcc("b", ".Lcz16_pfin")
  );
  const auto a7 = xa_asm(
    xa_simd_p5_store_h(
      xa_simd_p5_steps(
        xa_simd_p5_load_state(
          xa_simd_cc16_adv(xa_simd_cc16_batch(a6, ".Lcz16_b1", nullptr)),
          int64_t{2112},
          int64_t{2432}
        ),
        int64_t{8}
      )
    ),
    jmp(".Lcz16_lp")
  );
  const auto a7b = xa_simd_p5_finish(xa_asm(a7, label(".Lcz16_pfin")));
  const auto a8 = xa_asm(
    xa_simd_ldq(xa_asm(a7b, label(".Lcz16_tail")), int64_t{0}, int64_t{4}, int64_t{1080}),
    cmp_ri(int64_t{0}, int64_t{0}),
    jcc("e", ".Lcz16_hr")
  );
  const auto a9 = xa_asm(
    xa_simd_ldq(
      xa_simd_cc16_batch(a8, ".Lcz16_bt", true),
      int64_t{0},
      int64_t{4},
      int64_t{1080}
    ),
    mov_rr(int64_t{9}, int64_t{4}),
    label(".Lcz16_t8"),
    cmp_ri(int64_t{0}, int64_t{8}),
    jcc("b", ".Lcz16_t1"),
    mov_rm(int64_t{10}, int64_t{6}, int64_t{0})
  );
  const auto a10 = xa_asm(
    xa_simd_xorq_m(a9, int64_t{10}, int64_t{9}, int64_t{0}),
    mov_mr(int64_t{7}, int64_t{0}, int64_t{10}),
    add_ri(int64_t{6}, int64_t{8}),
    add_ri(int64_t{7}, int64_t{8}),
    add_ri(int64_t{9}, int64_t{8}),
    sub_ri(int64_t{0}, int64_t{8}),
    jmp(".Lcz16_t8"),
    label(".Lcz16_t1"),
    cmp_ri(int64_t{0}, int64_t{0}),
    jcc("e", ".Lcz16_hr"),
    label(".Lcz16_t1l"),
    movzx_rm8(int64_t{10}, int64_t{6}, int64_t{0}),
    movzx_rm8(int64_t{2}, int64_t{9}, int64_t{0}),
    xor_rr(int64_t{10}, int64_t{2}),
    mov_mr8(int64_t{7}, int64_t{0}, int64_t{10}),
    add_ri(int64_t{6}, int64_t{1}),
    add_ri(int64_t{7}, int64_t{1}),
    add_ri(int64_t{9}, int64_t{1}),
    sub_ri(int64_t{0}, int64_t{1}),
    jcc("ne", ".Lcz16_t1l"),
    label(".Lcz16_hr")
  );
  const auto a11 = xa_simd_ldq(
    xa_simd_addq_m(
      xa_simd_ldq(
        xa_simd_ldq(a10, int64_t{0}, int64_t{4}, int64_t{1056}),
        int64_t{6},
        int64_t{0},
        int64_t{40}
      ),
      int64_t{6},
      int64_t{4},
      int64_t{1096}
    ),
    int64_t{0},
    int64_t{4},
    int64_t{1056}
  );
  const auto a12 = xa_simd_poly_buf(xa_asm(a11, sub_rr(int64_t{6}, int64_t{1})), ".Lcz16_ct");
  const auto a13 = xa_simd_ldq(
    xa_simd_stq(
      xa_simd_ldq(
        xa_simd_ldq(a12, int64_t{0}, int64_t{4}, int64_t{1056}),
        int64_t{8},
        int64_t{0},
        int64_t{24}
      ),
      int64_t{4},
      int64_t{1024},
      int64_t{8}
    ),
    int64_t{8},
    int64_t{0},
    int64_t{40}
  );
  return xa_simd_poly_blk(
    xa_simd_stq(a13, int64_t{4}, int64_t{1032}, int64_t{8}),
    int64_t{4},
    int64_t{1024}
  );
}

// local
[[nodiscard]] AlVal xa_rt_aead_chacha20_avx512_onto(auto acc) {
  const auto a0 = xa_simd_cc16_body(xa_simd_cc16_setup(acc));
  const auto a1 = xa_simd_adc_ri8(
    xa_asm(
      a0,
      mov_rr(int64_t{8}, int64_t{14}),
      add_ri(int64_t{8}, int64_t{5}),
      mov_rr(int64_t{9}, int64_t{3})
    ),
    int64_t{9},
    int64_t{0}
  );
  const auto a2 = xa_asm(
    xa_simd_adc_ri8(a1, int64_t{5}, int64_t{0}),
    shr_ri(int64_t{5}, int64_t{2}),
    cmovcc("ne", int64_t{14}, int64_t{8}),
    cmovcc("ne", int64_t{3}, int64_t{9})
  );
  const auto a3 = xa_simd_adcq_m(
    xa_simd_addq_m(a2, int64_t{14}, int64_t{4}, int64_t{1040}),
    int64_t{3},
    int64_t{4},
    int64_t{1048}
  );
  const auto a4 = xa_simd_ldq(
    xa_simd_ldq(
      xa_simd_ldq(a3, int64_t{0}, int64_t{4}, int64_t{1056}),
      int64_t{2},
      int64_t{0},
      int64_t{56}
    ),
    int64_t{8},
    int64_t{0},
    int64_t{64}
  );
  const auto a5 = xa_asm(
    xa_simd_stq(
      xa_simd_stq(
        xa_asm(a4, test_rr(int64_t{8}, int64_t{8}), jcc("ne", ".Lcz16_chk")),
        int64_t{2},
        int64_t{0},
        int64_t{14}
      ),
      int64_t{2},
      int64_t{8},
      int64_t{3}
    ),
    mov_ri(int64_t{8}, int64_t{1}),
    jmp(".Lcz16_ex"),
    label(".Lcz16_chk")
  );
  const auto a6 = xa_asm(
    xa_simd_xorq_m(
      xa_simd_xorq_m(a5, int64_t{14}, int64_t{2}, int64_t{0}),
      int64_t{3},
      int64_t{2},
      int64_t{8}
    ),
    mov_ri(int64_t{8}, int64_t{1}),
    or_rr(int64_t{14}, int64_t{3}),
    jcc("e", ".Lcz16_ex")
  );
  const auto a7 = xa_asm(
    xa_simd_ldq(
      xa_simd_ldq(a6, int64_t{1}, int64_t{0}, int64_t{40}),
      int64_t{7},
      int64_t{0},
      int64_t{48}
    ),
    xor_rr(int64_t{0}, int64_t{0})
  );
  const auto a8 = xa_simd_wipe64(
    xa_simd_zxor(
      xa_asm(
        xa_simd_emit(a7, sexp(int64_t{243}, int64_t{170})),
        xor_rr(int64_t{8}, int64_t{8}),
        label(".Lcz16_ex")
      ),
      int64_t{0},
      int64_t{0},
      int64_t{0}
    ),
    int64_t{0},
    int64_t{43}
  );
  const auto a9 = xa_simd_zero_hi_zmms(xa_simd_vzeroall(a8), int64_t{16}, int64_t{30});
  return xa_asm(
    a9,
    mov_rr(int64_t{0}, int64_t{8}),
    xor_rr(int64_t{11}, int64_t{11}),
    xor_rr(int64_t{10}, int64_t{10}),
    xor_rr(int64_t{9}, int64_t{9}),
    xor_rr(int64_t{8}, int64_t{8}),
    xor_rr(int64_t{2}, int64_t{2}),
    xor_rr(int64_t{1}, int64_t{1}),
    xor_rr(int64_t{6}, int64_t{6}),
    xor_rr(int64_t{7}, int64_t{7}),
    add_ri(int64_t{4}, int64_t{2752}),
    pop(int64_t{14}),
    pop(int64_t{5}),
    pop(int64_t{3}),
    ret()
  );
}

// local
[[nodiscard]] AlVal xa_simd_sha512_load(auto acc, auto i) {
  if (i > int64_t{3}) {
    return acc;
  } else {
    const auto off = (int64_t{32} * i);
    const auto a0 = xa_simd_ypshufb(xa_simd_yld64(acc, i, int64_t{6}, off), i, i, int64_t{15});
    const auto a1 = xa_simd_yst64(
      xa_simd_ypaddqm(a0, int64_t{4}, i, int64_t{15}, off),
      int64_t{4},
      off,
      int64_t{4}
    );
    return xa_simd_sha512_load(a1, (i + int64_t{1}));
  }
}

/// Emit 4-word schedule step `s` (0..15) for words 4s+16..4s+19 into ring ymm(s mod 4), storing W+K at [rsp+128+32s].
// local
[[nodiscard]] AlVal xa_simd_sha512_sched4(auto acc, auto s) {
  const auto y0 = al_mod(s, int64_t{4});
  const auto y1 = al_mod((s + int64_t{1}), int64_t{4});
  const auto y2 = al_mod((s + int64_t{2}), int64_t{4});
  const auto y3 = al_mod((s + int64_t{3}), int64_t{4});
  const auto off = (int64_t{128} + (int64_t{32} * s));
  const auto a0 = xa_simd_yalignq(
    xa_simd_yalignq(acc, int64_t{4}, y1, y0, int64_t{1}),
    int64_t{5},
    y3,
    y2,
    int64_t{1}
  );
  const auto a1 = xa_simd_ytern(
    xa_simd_ysrlq(
      xa_simd_yprorq(
        xa_simd_yprorq(a0, int64_t{1}, int64_t{6}, int64_t{4}, int64_t{1}),
        int64_t{1},
        int64_t{7},
        int64_t{4},
        int64_t{8}
      ),
      int64_t{1},
      int64_t{8},
      int64_t{4},
      int64_t{7}
    ),
    int64_t{1},
    int64_t{6},
    int64_t{7},
    int64_t{8},
    int64_t{150}
  );
  const auto a2 = xa_simd_ypaddq(xa_simd_ypaddq(a1, y0, y0, int64_t{5}), y0, y0, int64_t{6});
  const auto a3 = xa_simd_yext128(a2, int64_t{4}, y3, int64_t{1});
  const auto a4 = xa_simd_xpaddq(
    xa_simd_ytern(
      xa_simd_ysrlq(
        xa_simd_yprorq(
          xa_simd_yprorq(a3, int64_t{0}, int64_t{6}, int64_t{4}, int64_t{19}),
          int64_t{0},
          int64_t{7},
          int64_t{4},
          int64_t{61}
        ),
        int64_t{0},
        int64_t{8},
        int64_t{4},
        int64_t{6}
      ),
      int64_t{0},
      int64_t{6},
      int64_t{7},
      int64_t{8},
      int64_t{150}
    ),
    int64_t{6},
    int64_t{6},
    y0
  );
  const auto a5 = xa_simd_yext128(
    xa_simd_ytern(
      xa_simd_ysrlq(
        xa_simd_yprorq(
          xa_simd_yprorq(a4, int64_t{0}, int64_t{7}, int64_t{6}, int64_t{19}),
          int64_t{0},
          int64_t{8},
          int64_t{6},
          int64_t{61}
        ),
        int64_t{0},
        int64_t{9},
        int64_t{6},
        int64_t{6}
      ),
      int64_t{0},
      int64_t{7},
      int64_t{8},
      int64_t{9},
      int64_t{150}
    ),
    int64_t{5},
    y0,
    int64_t{1}
  );
  const auto a6 = xa_simd_yins128(
    xa_simd_xpaddq(a5, int64_t{7}, int64_t{7}, int64_t{5}),
    y0,
    int64_t{6},
    int64_t{7},
    int64_t{1}
  );
  return xa_simd_yst64(
    xa_simd_ypaddqm(a6, int64_t{4}, y0, int64_t{15}, off),
    int64_t{4},
    off,
    int64_t{4}
  );
}

/// Critical-path-minimal SHA-512 round: Ch(e,f,g) = ((f^g)&e)^g and T2 = Sigma0(a) + Maj(a,b,c) run in parallel
/// with Sigma1(e) so both e->new_e and a->new_a take only 5 cycles instead of 8.
// local
[[nodiscard]] AlVal xa_simd_sha512_rnd(auto acc, auto t, auto sv, auto bc, auto ab) {
  const auto a = al_nth(int64_t{0}, sv);
  const auto b = al_nth(int64_t{1}, sv);
  const auto c = al_nth(int64_t{2}, sv);
  const auto d = al_nth(int64_t{3}, sv);
  const auto e = al_nth(int64_t{4}, sv);
  const auto f = al_nth(int64_t{5}, sv);
  const auto g = al_nth(int64_t{6}, sv);
  const auto h = al_nth(int64_t{7}, sv);
  const auto a0 = xa_asm(
    xa_simd_addq_m(acc, h, int64_t{4}, (int64_t{8} * t)),
    mov_rr(ab, f),
    xor_rr(ab, g)
  );
  const auto a1 = xa_simd_rorx(xa_simd_rorx(a0, int64_t{10}, e, int64_t{14}), int64_t{11}, e, int64_t{18});
  const auto a2 = xa_asm(a1, and_rr(ab, e), xor_rr(int64_t{10}, int64_t{11}));
  const auto a3 = xa_asm(
    xa_simd_rorx(a2, int64_t{11}, e, int64_t{41}),
    xor_rr(ab, g),
    xor_rr(int64_t{10}, int64_t{11}),
    add_rr(h, ab),
    add_rr(h, int64_t{10}),
    add_rr(d, h)
  );
  const auto a4 = xa_simd_rorx(xa_simd_rorx(a3, int64_t{10}, a, int64_t{28}), int64_t{11}, a, int64_t{34});
  const auto a5 = xa_asm(a4, mov_rr(ab, a), xor_rr(ab, b), xor_rr(int64_t{10}, int64_t{11}));
  const auto a6 = xa_asm(
    xa_simd_rorx(a5, int64_t{11}, a, int64_t{39}),
    and_rr(bc, ab),
    xor_rr(int64_t{10}, int64_t{11}),
    xor_rr(bc, b),
    add_rr(int64_t{10}, bc),
    add_rr(h, int64_t{10})
  );
  return a6;
}

// local
[[nodiscard]] AlVal xa_simd_sha512_rot(auto sv) {
  return al_list(
    al_nth(int64_t{7}, sv),
    al_nth(int64_t{0}, sv),
    al_nth(int64_t{1}, sv),
    al_nth(int64_t{2}, sv),
    al_nth(int64_t{3}, sv),
    al_nth(int64_t{4}, sv),
    al_nth(int64_t{5}, sv),
    al_nth(int64_t{6}, sv)
  );
}

// local
[[nodiscard]] AlVal xa_simd_push_n(auto acc, auto xs, auto n) {
  if ((n == int64_t{0}) || al_is_null(xs)) {
    return al_cons(acc, xs);
  } else {
    return xa_simd_push_n(al_cons(al_head(xs), acc), al_tail(xs), (n - int64_t{1}));
  }
}

// local
[[nodiscard]] AlVal xa_simd_interleave(auto acc, auto r, auto v) {
  if (al_is_null(r) && al_is_null(v)) {
    return acc;
  } else {
    const auto pr = xa_simd_push_n(acc, r, int64_t{3});
    const auto pv = xa_simd_push_n(al_head(pr), v, int64_t{1});
    return xa_simd_interleave(al_head(pv), al_tail(pr), al_tail(pv));
  }
}

// local
[[nodiscard]] AlVal xa_simd_sha512_rounds(auto acc, auto t, auto sv, auto bc, auto ab) {
  if (t > int64_t{79}) {
    return acc;
  } else {
    const auto sv1 = xa_simd_sha512_rot(sv);
    const auto sv2 = xa_simd_sha512_rot(sv1);
    const auto sv3 = xa_simd_sha512_rot(sv2);
    const auto sv4 = xa_simd_sha512_rot(sv3);
    const auto r = al_reverse(xa_simd_sha512_rnd(
      xa_simd_sha512_rnd(
        xa_simd_sha512_rnd(
          xa_simd_sha512_rnd(nullptr, t, sv, bc, ab),
          (t + int64_t{1}),
          sv1,
          ab,
          bc
        ),
        (t + int64_t{2}),
        sv2,
        bc,
        ab
      ),
      (t + int64_t{3}),
      sv3,
      ab,
      bc
    ));
    const auto v = al_if((t < int64_t{64}), [&]() { return al_reverse(xa_simd_sha512_sched4(nullptr, al_div(t, int64_t{4}))); }, [&]() { return nullptr; });
    return xa_simd_sha512_rounds(xa_simd_interleave(acc, r, v), (t + int64_t{4}), sv4, bc, ab);
  }
}

// local
[[nodiscard]] AlVal xa_simd_sha512_loadst(auto acc, auto regs, auto i) {
  if (al_is_null(regs)) {
    return acc;
  } else {
    return xa_simd_sha512_loadst(
      xa_simd_ldq(acc, al_head(regs), int64_t{14}, (int64_t{8} * i)),
      al_tail(regs),
      (i + int64_t{1})
    );
  }
}

// local
[[nodiscard]] AlVal xa_simd_sha512_addback(auto acc, auto regs, auto i) {
  if (al_is_null(regs)) {
    return acc;
  } else {
    return xa_simd_sha512_addback(
      xa_simd_gm(acc, sexp(int64_t{1}), al_head(regs), int64_t{14}, (int64_t{8} * i), nullptr),
      al_tail(regs),
      (i + int64_t{1})
    );
  }
}

// local
[[nodiscard]] AlVal xa_simd_wipe32(auto acc, auto off, auto n) {
  if (n == int64_t{0}) {
    return acc;
  } else {
    return xa_simd_wipe32(
      xa_simd_yst64(acc, int64_t{4}, off, int64_t{0}),
      (off + int64_t{32}),
      (n - int64_t{1})
    );
  }
}

// local
[[nodiscard]] AlVal xa_rt_sha512_avx512_onto(auto acc) {
  const auto sv = sexp(
    int64_t{0},
    int64_t{3},
    int64_t{1},
    int64_t{2},
    int64_t{6},
    int64_t{7},
    int64_t{8},
    int64_t{9}
  );
  const auto a0 = xa_asm(
    acc,
    label("rt_sha512_blocks_avx512"),
    push(int64_t{3}),
    push(int64_t{5}),
    push(int64_t{14}),
    push(int64_t{15}),
    sub_ri(int64_t{4}, int64_t{712}),
    mov_rr(int64_t{15}, int64_t{1})
  );
  const auto a1 = xa_simd_stq(
    xa_simd_stq(
      xa_simd_stq(a0, int64_t{4}, int64_t{672}, int64_t{7}),
      int64_t{4},
      int64_t{680},
      int64_t{6}
    ),
    int64_t{4},
    int64_t{688},
    int64_t{2}
  );
  const auto a2 = xa_simd_yld64(
    xa_simd_store_u32s(
      a1,
      int64_t{0},
      int64_t{640},
      sexp(
        int64_t{67438087},
        int64_t{66051},
        int64_t{202182159},
        int64_t{134810123},
        int64_t{67438087},
        int64_t{66051},
        int64_t{202182159},
        int64_t{134810123}
      )
    ),
    int64_t{15},
    int64_t{4},
    int64_t{640}
  );
  const auto a3 = xa_asm(a2, label(".Lsha512z_blk"), mov_rm(int64_t{6}, int64_t{4}, int64_t{680}));
  const auto a4 = xa_simd_sha512_loadst(
    xa_asm(
      xa_simd_sha512_load(a3, int64_t{0}),
      mov_rm(int64_t{14}, int64_t{4}, int64_t{672})
    ),
    sv,
    int64_t{0}
  );
  const auto a5 = xa_simd_sha512_rounds(
    xa_asm(a4, mov_rr(int64_t{5}, int64_t{3}), xor_rr(int64_t{5}, int64_t{1})),
    int64_t{0},
    sv,
    int64_t{5},
    int64_t{14}
  );
  const auto a6 = xa_simd_sha512_addback(
    xa_asm(a5, mov_rm(int64_t{14}, int64_t{4}, int64_t{672})),
    sv,
    int64_t{0}
  );
  const auto a7 = xa_asm(
    a6,
    mov_rm(int64_t{0}, int64_t{4}, int64_t{680}),
    add_ri(int64_t{0}, int64_t{128}),
    mov_mr(int64_t{4}, int64_t{680}, int64_t{0}),
    mov_rm(int64_t{0}, int64_t{4}, int64_t{688}),
    sub_ri(int64_t{0}, int64_t{1}),
    mov_mr(int64_t{4}, int64_t{688}, int64_t{0}),
    jcc("ne", ".Lsha512z_blk"),
    vpxor_yyy(int64_t{0}, int64_t{0}, int64_t{0})
  );
  return xa_asm(
    xa_simd_vzeroall(xa_simd_wipe32(a7, int64_t{0}, int64_t{22})),
    xor_rr(int64_t{10}, int64_t{10}),
    xor_rr(int64_t{11}, int64_t{11}),
    xor_rr(int64_t{9}, int64_t{9}),
    xor_rr(int64_t{8}, int64_t{8}),
    xor_rr(int64_t{7}, int64_t{7}),
    xor_rr(int64_t{6}, int64_t{6}),
    xor_rr(int64_t{2}, int64_t{2}),
    xor_rr(int64_t{1}, int64_t{1}),
    mov_ri(int64_t{0}, int64_t{1}),
    add_ri(int64_t{4}, int64_t{712}),
    pop(int64_t{15}),
    pop(int64_t{14}),
    pop(int64_t{5}),
    pop(int64_t{3}),
    ret()
  );
}

// local
[[nodiscard]] AlVal xa_simd_rk_step(auto acc, auto dst, auto src, auto rcon, auto shuf, auto off) {
  const auto a1 = xa_simd_aeskeygen(acc, int64_t{1}, src, rcon);
  const auto a2 = xa_asm(a1, pshufd_xxi(int64_t{1}, int64_t{1}, shuf), movdqa_xx(int64_t{2}, dst));
  const auto a3 = xa_asm(xa_simd_pslldq(a2, int64_t{2}, int64_t{4}), pxor_xx(dst, int64_t{2}));
  const auto a4 = xa_asm(xa_simd_pslldq(a3, int64_t{2}, int64_t{4}), pxor_xx(dst, int64_t{2}));
  return xa_asm(
    xa_simd_pslldq(a4, int64_t{2}, int64_t{4}),
    pxor_xx(dst, int64_t{2}),
    pxor_xx(dst, int64_t{1}),
    movdqu_mx(int64_t{4}, off, dst)
  );
}

// local
[[nodiscard]] AlVal xa_simd_aes256_exp_lp(auto acc, auto rcons, auto off) {
  const auto a1 = xa_simd_rk_step(acc, int64_t{0}, int64_t{3}, al_head(rcons), int64_t{255}, off);
  if (al_is_null(al_tail(rcons))) {
    return a1;
  } else {
    return xa_simd_aes256_exp_lp(
      xa_simd_rk_step(
        a1,
        int64_t{3},
        int64_t{0},
        int64_t{0},
        int64_t{170},
        (off + int64_t{16})
      ),
      al_tail(rcons),
      (off + int64_t{32})
    );
  }
}

/// Expand AES-256 key at `[base + disp]` into `[rsp + 0..239]`.
// local
[[nodiscard]] AlVal xa_simd_aes256_expand(auto acc, auto base, auto disp) {
  return xa_simd_aes256_exp_lp(
    xa_asm(
      acc,
      movdqu_xm(int64_t{0}, base, disp),
      movdqu_xm(int64_t{3}, base, (disp + int64_t{16})),
      movdqu_mx(int64_t{4}, int64_t{0}, int64_t{0}),
      movdqu_mx(int64_t{4}, int64_t{16}, int64_t{3})
    ),
    sexp(
      int64_t{1},
      int64_t{2},
      int64_t{4},
      int64_t{8},
      int64_t{16},
      int64_t{32},
      int64_t{64}
    ),
    int64_t{32}
  );
}

// local
[[nodiscard]] AlVal xa_simd_enc1_lp(auto acc, auto blk, auto off) {
  if (off == int64_t{224}) {
    return xa_simd_aesenclast(
      xa_asm(acc, movdqu_xm(int64_t{15}, int64_t{4}, int64_t{224})),
      blk,
      int64_t{15}
    );
  } else {
    return xa_simd_enc1_lp(
      xa_simd_aesenc(xa_asm(acc, movdqu_xm(int64_t{15}, int64_t{4}, off)), blk, int64_t{15}),
      blk,
      (off + int64_t{16})
    );
  }
}

// local
[[nodiscard]] AlVal xa_simd_enc1(auto acc, auto blk) {
  return xa_simd_enc1_lp(
    xa_asm(acc, movdqu_xm(int64_t{15}, int64_t{4}, int64_t{0}), pxor_xx(blk, int64_t{15})),
    blk,
    int64_t{16}
  );
}

// local
[[nodiscard]] AlVal xa_simd_enc4_lp(auto acc, auto off) {
  if (off == int64_t{224}) {
    const auto a0 = xa_asm(acc, movdqu_xm(int64_t{15}, int64_t{4}, int64_t{224}));
    const auto a1 = xa_simd_aesenclast(
      xa_simd_aesenclast(a0, int64_t{0}, int64_t{15}),
      int64_t{1},
      int64_t{15}
    );
    return xa_simd_aesenclast(
      xa_simd_aesenclast(a1, int64_t{2}, int64_t{15}),
      int64_t{3},
      int64_t{15}
    );
  } else {
    const auto a0 = xa_asm(acc, movdqu_xm(int64_t{15}, int64_t{4}, off));
    const auto a1 = xa_simd_aesenc(xa_simd_aesenc(a0, int64_t{0}, int64_t{15}), int64_t{1}, int64_t{15});
    return xa_simd_enc4_lp(
      xa_simd_aesenc(xa_simd_aesenc(a1, int64_t{2}, int64_t{15}), int64_t{3}, int64_t{15}),
      (off + int64_t{16})
    );
  }
}

// local
[[nodiscard]] AlVal xa_simd_enc4(auto acc) {
  return xa_simd_enc4_lp(
    xa_asm(
      acc,
      movdqu_xm(int64_t{15}, int64_t{4}, int64_t{0}),
      pxor_xx(int64_t{0}, int64_t{15}),
      pxor_xx(int64_t{1}, int64_t{15}),
      pxor_xx(int64_t{2}, int64_t{15}),
      pxor_xx(int64_t{3}, int64_t{15})
    ),
    int64_t{16}
  );
}

/// Two-step Montgomery POLYVAL reduction: dst = mont_red(lo, hi) with POLY at xmm7 (`low64 = 0xC200000000000000`).
/// Clobbers lo, hi, t.
// local
[[nodiscard]] AlVal xa_simd_pv_red(auto acc, auto dst, auto lo, auto hi, auto t) {
  const auto a0 = xa_simd_pclmul(xa_asm(acc, movdqa_xx(t, lo)), t, int64_t{7}, int64_t{0});
  const auto a1 = xa_asm(a0, pshufd_xxi(lo, lo, int64_t{78}), pxor_xx(lo, t));
  const auto a2 = xa_simd_pclmul(xa_asm(a1, movdqa_xx(t, lo)), t, int64_t{7}, int64_t{0});
  return xa_asm(
    a2,
    pshufd_xxi(lo, lo, int64_t{78}),
    pxor_xx(hi, lo),
    pxor_xx(hi, t),
    movdqa_xx(dst, hi)
  );
}

/// Single-block POLYVAL multiply: dst = polyval_mul(a, b) (xmm7 = POLY, clobbers xmm0..xmm4).
// local
[[nodiscard]] AlVal xa_simd_pv_mul(auto acc, auto dst, auto a, auto b) {
  const auto a0 = xa_simd_pclmul(xa_asm(acc, movdqa_xx(int64_t{0}, a)), int64_t{0}, b, int64_t{0});
  const auto a1 = xa_simd_pclmul(xa_asm(a0, movdqa_xx(int64_t{1}, a)), int64_t{1}, b, int64_t{17});
  const auto a2 = xa_simd_pclmul(
    xa_asm(
      a1,
      pshufd_xxi(int64_t{2}, a, int64_t{78}),
      pxor_xx(int64_t{2}, a),
      pshufd_xxi(int64_t{3}, b, int64_t{78}),
      pxor_xx(int64_t{3}, b)
    ),
    int64_t{2},
    int64_t{3},
    int64_t{0}
  );
  const auto a3 = xa_asm(
    a2,
    pxor_xx(int64_t{2}, int64_t{0}),
    pxor_xx(int64_t{2}, int64_t{1}),
    movdqa_xx(int64_t{3}, int64_t{2})
  );
  const auto a4 = xa_asm(xa_simd_pslldq(a3, int64_t{3}, int64_t{8}), pxor_xx(int64_t{0}, int64_t{3}));
  const auto a5 = xa_asm(
    xa_simd_emit(
      a4,
      sexp(int64_t{102}, int64_t{15}, int64_t{115}, int64_t{218}, int64_t{8})
    ),
    pxor_xx(int64_t{1}, int64_t{2})
  );
  return xa_simd_pv_red(a5, dst, int64_t{0}, int64_t{1}, int64_t{4});
}

/// Accumulate one Karatsuba term `(blk * [rsp+hoff])` into lo=xmm12, hi=xmm13, mid=xmm14 (`first` initializes).
// local
[[nodiscard]] AlVal xa_simd_pv_acc(auto acc, auto blk, auto hoff, auto moff, auto first) {
  const auto a0 = xa_simd_pclmul(
    xa_asm(acc, movdqu_xm(int64_t{4}, int64_t{4}, hoff), movdqa_xx(int64_t{5}, blk)),
    int64_t{5},
    int64_t{4},
    int64_t{0}
  );
  const auto a1 = xa_simd_pclmul(
    xa_asm(a0, movdqa_xx(int64_t{6}, blk)),
    int64_t{6},
    int64_t{4},
    int64_t{17}
  );
  const auto a2 = xa_simd_pclmul(
    xa_asm(
      a1,
      movdqu_xm(int64_t{4}, int64_t{4}, moff),
      pshufd_xxi(int64_t{15}, blk, int64_t{78}),
      pxor_xx(int64_t{15}, blk)
    ),
    int64_t{15},
    int64_t{4},
    int64_t{0}
  );
  if (al_truthy(first)) {
    return xa_asm(
      a2,
      movdqa_xx(int64_t{12}, int64_t{5}),
      movdqa_xx(int64_t{13}, int64_t{6}),
      movdqa_xx(int64_t{14}, int64_t{15})
    );
  } else {
    return xa_asm(
      a2,
      pxor_xx(int64_t{12}, int64_t{5}),
      pxor_xx(int64_t{13}, int64_t{6}),
      pxor_xx(int64_t{14}, int64_t{15})
    );
  }
}

/// Finish Karatsuba fold of xmm12/13/14 and 2-step Montgomery reduction into xmm10.
// local
[[nodiscard]] AlVal xa_simd_pv_fold4(auto acc) {
  const auto a0 = xa_asm(
    acc,
    pxor_xx(int64_t{14}, int64_t{12}),
    pxor_xx(int64_t{14}, int64_t{13}),
    movdqa_xx(int64_t{4}, int64_t{14})
  );
  const auto a1 = xa_asm(xa_simd_pslldq(a0, int64_t{4}, int64_t{8}), pxor_xx(int64_t{12}, int64_t{4}));
  const auto a2 = xa_asm(
    xa_simd_emit(
      a1,
      sexp(int64_t{102}, int64_t{65}, int64_t{15}, int64_t{115}, int64_t{222}, int64_t{8})
    ),
    pxor_xx(int64_t{13}, int64_t{14})
  );
  return xa_simd_pv_red(a2, int64_t{10}, int64_t{12}, int64_t{13}, int64_t{4});
}

/// 4-lane ZMM POLYVAL multiply-accumulate of `src` by H-quad `qreg` into lo=zmm8, hi=zmm9, mid=zmm14 (`first` initializes).
// local
[[nodiscard]] AlVal xa_simd_zpv_acc(auto acc, auto src, auto qreg, auto first) {
  if (al_truthy(first)) {
    const auto a0 = xa_simd_zclmul(
      xa_simd_zclmul(acc, int64_t{8}, src, qreg, int64_t{0}),
      int64_t{9},
      src,
      qreg,
      int64_t{17}
    );
    const auto a1 = xa_simd_zclmul(
      xa_simd_zclmul(a0, int64_t{14}, src, qreg, int64_t{1}),
      int64_t{12},
      src,
      qreg,
      int64_t{16}
    );
    return xa_simd_zxor(a1, int64_t{14}, int64_t{14}, int64_t{12});
  } else {
    const auto a0 = xa_simd_zclmul(
      xa_simd_zclmul(acc, int64_t{11}, src, qreg, int64_t{0}),
      int64_t{12},
      src,
      qreg,
      int64_t{17}
    );
    const auto a1 = xa_simd_zxor(
      xa_simd_zxor(a0, int64_t{8}, int64_t{8}, int64_t{11}),
      int64_t{9},
      int64_t{9},
      int64_t{12}
    );
    const auto a2 = xa_simd_zclmul(
      xa_simd_zclmul(a1, int64_t{11}, src, qreg, int64_t{1}),
      int64_t{12},
      src,
      qreg,
      int64_t{16}
    );
    return xa_simd_ztern(a2, int64_t{14}, int64_t{11}, int64_t{12}, int64_t{150});
  }
}

/// Fold zmm14 into zmm8/zmm9, 2-step ZMM Montgomery reduce by zmm26 (POLY), horizontal XOR 4 lanes into xmm10.
// local
[[nodiscard]] AlVal xa_simd_zpv_fold(auto acc) {
  const auto a0 = xa_simd_zsrldq(
    xa_simd_zslldq(acc, int64_t{12}, int64_t{14}, int64_t{8}),
    int64_t{14},
    int64_t{14},
    int64_t{8}
  );
  const auto a1 = xa_simd_zxor(
    xa_simd_zxor(a0, int64_t{8}, int64_t{8}, int64_t{12}),
    int64_t{9},
    int64_t{9},
    int64_t{14}
  );
  const auto a2 = xa_simd_zxor(
    xa_simd_zpshufd(
      xa_simd_zclmul(a1, int64_t{12}, int64_t{8}, int64_t{26}, int64_t{0}),
      int64_t{8},
      int64_t{8},
      int64_t{78}
    ),
    int64_t{8},
    int64_t{8},
    int64_t{12}
  );
  const auto a3 = xa_simd_ztern(
    xa_simd_zpshufd(
      xa_simd_zclmul(a2, int64_t{12}, int64_t{8}, int64_t{26}, int64_t{0}),
      int64_t{8},
      int64_t{8},
      int64_t{78}
    ),
    int64_t{9},
    int64_t{8},
    int64_t{12},
    int64_t{150}
  );
  const auto a4 = xa_simd_zxor(
    xa_simd_zshuf64(a3, int64_t{12}, int64_t{9}, int64_t{9}, int64_t{238}),
    int64_t{9},
    int64_t{9},
    int64_t{12}
  );
  const auto a5 = xa_simd_zxor(
    xa_simd_zshuf64(a4, int64_t{12}, int64_t{9}, int64_t{9}, int64_t{85}),
    int64_t{9},
    int64_t{9},
    int64_t{12}
  );
  const auto a6 = xa_simd_zxor(a5, int64_t{14}, int64_t{14}, int64_t{14});
  return xa_simd_xxor(a6, int64_t{10}, int64_t{9}, int64_t{14});
}

/// ZMM lane-wise `dst = a * h` (dst != a, h; h in all lanes, POLY in zmm26; clobbers zmm11, zmm12, zmm14).
// local
[[nodiscard]] AlVal xa_simd_zpv_mul(auto acc, auto dst, auto a, auto h) {
  const auto a0 = xa_simd_zclmul(
    xa_simd_zclmul(acc, int64_t{11}, a, h, int64_t{0}),
    dst,
    a,
    h,
    int64_t{17}
  );
  const auto a1 = xa_simd_zxor(
    xa_simd_zclmul(
      xa_simd_zclmul(a0, int64_t{14}, a, h, int64_t{1}),
      int64_t{12},
      a,
      h,
      int64_t{16}
    ),
    int64_t{14},
    int64_t{14},
    int64_t{12}
  );
  const auto a2 = xa_simd_zxor(
    xa_simd_zxor(
      xa_simd_zsrldq(
        xa_simd_zslldq(a1, int64_t{12}, int64_t{14}, int64_t{8}),
        int64_t{14},
        int64_t{14},
        int64_t{8}
      ),
      int64_t{11},
      int64_t{11},
      int64_t{12}
    ),
    dst,
    dst,
    int64_t{14}
  );
  const auto a3 = xa_simd_zxor(
    xa_simd_zpshufd(
      xa_simd_zclmul(a2, int64_t{12}, int64_t{11}, int64_t{26}, int64_t{0}),
      int64_t{11},
      int64_t{11},
      int64_t{78}
    ),
    int64_t{11},
    int64_t{11},
    int64_t{12}
  );
  return xa_simd_ztern(
    xa_simd_zpshufd(
      xa_simd_zclmul(a3, int64_t{12}, int64_t{11}, int64_t{26}, int64_t{0}),
      int64_t{11},
      int64_t{11},
      int64_t{78}
    ),
    dst,
    int64_t{11},
    int64_t{12},
    int64_t{150}
  );
}

/// Emit POLYVAL pass over `rcx` bytes at `rsi` into `xmm10`: 16-block ZMM VPCLMULQDQ when flags&64 and len>=256,
/// then 4-block XMM PCLMULQDQ, 1-block XMM, and 1..15 zero-padded tail.
// local
[[nodiscard]] AlVal xa_simd_pv_buf(auto acc, auto p) {
  const auto z0 = xa_asm(
    xa_simd_ldq(
      xa_simd_ldq(acc, int64_t{0}, int64_t{4}, int64_t{464}),
      int64_t{0},
      int64_t{0},
      int64_t{72}
    ),
    test_ri(int64_t{0}, int64_t{64}),
    jcc("e", al_cat(p, "_64")),
    cmp_ri(int64_t{1}, int64_t{256}),
    jcc("b", al_cat(p, "_64")),
    movdqu_xm(int64_t{0}, int64_t{4}, int64_t{368}),
    movdqu_mx(int64_t{4}, int64_t{736}, int64_t{0}),
    movdqu_xm(int64_t{0}, int64_t{4}, int64_t{352}),
    movdqu_mx(int64_t{4}, int64_t{752}, int64_t{0}),
    movdqu_xm(int64_t{0}, int64_t{4}, int64_t{336}),
    movdqu_mx(int64_t{4}, int64_t{768}, int64_t{0}),
    movdqu_xm(int64_t{0}, int64_t{4}, int64_t{320}),
    movdqu_mx(int64_t{4}, int64_t{784}, int64_t{0})
  );
  const auto z1 = xa_simd_zld(
    xa_simd_zbcast(
      xa_simd_zbcast(z0, int64_t{26}, int64_t{4}, int64_t{304}),
      int64_t{25},
      int64_t{4},
      int64_t{368}
    ),
    int64_t{30},
    int64_t{4},
    int64_t{736}
  );
  const auto z2 = xa_simd_zpv_mul(
    xa_simd_zpv_mul(
      xa_simd_zpv_mul(z1, int64_t{29}, int64_t{30}, int64_t{25}),
      int64_t{28},
      int64_t{29},
      int64_t{25}
    ),
    int64_t{27},
    int64_t{28},
    int64_t{25}
  );
  const auto z3 = xa_simd_xxor(
    xa_simd_zxor(z2, int64_t{14}, int64_t{14}, int64_t{14}),
    int64_t{10},
    int64_t{10},
    int64_t{14}
  );
  const auto z4 = xa_asm(
    z3,
    label(al_cat(p, "_z256")),
    cmp_ri(int64_t{1}, int64_t{256}),
    jcc("b", al_cat(p, "_zdn"))
  );
  const auto z5 = xa_simd_zld(
    xa_simd_zld(
      xa_simd_zld(
        xa_simd_zxor(
          xa_simd_zld(z4, int64_t{0}, int64_t{6}, int64_t{0}),
          int64_t{0},
          int64_t{0},
          int64_t{10}
        ),
        int64_t{1},
        int64_t{6},
        int64_t{64}
      ),
      int64_t{2},
      int64_t{6},
      int64_t{128}
    ),
    int64_t{3},
    int64_t{6},
    int64_t{192}
  );
  const auto z6 = xa_simd_zpv_fold(
    xa_simd_zpv_acc(
      xa_simd_zpv_acc(
        xa_simd_zpv_acc(
          xa_simd_zpv_acc(z5, int64_t{0}, int64_t{27}, true),
          int64_t{1},
          int64_t{28},
          nullptr
        ),
        int64_t{2},
        int64_t{29},
        nullptr
      ),
      int64_t{3},
      int64_t{30},
      nullptr
    )
  );
  const auto z7 = xa_asm(
    xa_simd_vzeroupper(
      xa_simd_zero_hi_zmms(
        xa_asm(
          z6,
          add_ri(int64_t{6}, int64_t{256}),
          sub_ri(int64_t{1}, int64_t{256}),
          jmp(al_cat(p, "_z256")),
          label(al_cat(p, "_zdn"))
        ),
        int64_t{25},
        int64_t{30}
      )
    ),
    movdqu_xm(int64_t{7}, int64_t{4}, int64_t{304}),
    movdqu_xm(int64_t{8}, int64_t{4}, int64_t{240})
  );
  const auto a0 = xa_asm(
    z7,
    label(al_cat(p, "_64")),
    cmp_ri(int64_t{1}, int64_t{64}),
    jcc("b", al_cat(p, "_16")),
    movdqu_xm(int64_t{0}, int64_t{6}, int64_t{0}),
    pxor_xx(int64_t{0}, int64_t{10}),
    movdqu_xm(int64_t{1}, int64_t{6}, int64_t{16}),
    movdqu_xm(int64_t{2}, int64_t{6}, int64_t{32}),
    movdqu_xm(int64_t{3}, int64_t{6}, int64_t{48})
  );
  const auto a1 = xa_simd_pv_acc(
    xa_simd_pv_acc(
      xa_simd_pv_acc(
        xa_simd_pv_acc(a0, int64_t{0}, int64_t{368}, int64_t{432}, true),
        int64_t{1},
        int64_t{352},
        int64_t{416},
        nullptr
      ),
      int64_t{2},
      int64_t{336},
      int64_t{400},
      nullptr
    ),
    int64_t{3},
    int64_t{320},
    int64_t{384},
    nullptr
  );
  const auto a2 = xa_asm(
    xa_simd_pv_fold4(a1),
    add_ri(int64_t{6}, int64_t{64}),
    sub_ri(int64_t{1}, int64_t{64}),
    jmp(al_cat(p, "_64")),
    label(al_cat(p, "_16")),
    cmp_ri(int64_t{1}, int64_t{16}),
    jcc("b", al_cat(p, "_rem")),
    movdqu_xm(int64_t{0}, int64_t{6}, int64_t{0}),
    pxor_xx(int64_t{10}, int64_t{0})
  );
  const auto a3 = xa_asm(
    xa_simd_pv_mul(a2, int64_t{10}, int64_t{10}, int64_t{8}),
    add_ri(int64_t{6}, int64_t{16}),
    sub_ri(int64_t{1}, int64_t{16}),
    jmp(al_cat(p, "_16")),
    label(al_cat(p, "_rem")),
    cmp_ri(int64_t{1}, int64_t{0}),
    jcc("e", al_cat(p, "_done")),
    xor_rr(int64_t{0}, int64_t{0})
  );
  const auto a4 = xa_asm(
    xa_simd_stq(
      xa_simd_stq(a3, int64_t{4}, int64_t{288}, int64_t{0}),
      int64_t{4},
      int64_t{296},
      int64_t{0}
    ),
    xor_rr(int64_t{9}, int64_t{9}),
    label(al_cat(p, "_cp")),
    movzx_rm8(int64_t{0}, int64_t{6}, int64_t{0}),
    mov_rr(int64_t{10}, int64_t{4}),
    add_ri(int64_t{10}, int64_t{288}),
    add_rr(int64_t{10}, int64_t{9}),
    mov_mr8(int64_t{10}, int64_t{0}, int64_t{0}),
    add_ri(int64_t{6}, int64_t{1}),
    add_ri(int64_t{9}, int64_t{1}),
    cmp_rr(int64_t{9}, int64_t{1}),
    jcc("b", al_cat(p, "_cp")),
    movdqu_xm(int64_t{0}, int64_t{4}, int64_t{288}),
    pxor_xx(int64_t{10}, int64_t{0})
  );
  return xa_asm(
    xa_simd_pv_mul(a4, int64_t{10}, int64_t{10}, int64_t{8}),
    label(al_cat(p, "_done"))
  );
}

/// Broadcast AES-256 round keys [rsp + 0..239] into zmm16..zmm30 (15 round keys).
// local
[[nodiscard]] AlVal xa_simd_z_load_rks(auto acc, auto r) {
  if (r > int64_t{14}) {
    return acc;
  } else {
    return xa_simd_z_load_rks(
      xa_simd_zbcast(acc, (int64_t{16} + r), int64_t{4}, (int64_t{16} * r)),
      (r + int64_t{1})
    );
  }
}

/// Emit 14 AES-256 rounds on zmm0..zmm3 using zmm16..zmm30.
// local
[[nodiscard]] AlVal xa_simd_z_enc16_lp(auto acc, auto r) {
  if (r == int64_t{14}) {
    return xa_simd_zaesenc(
      xa_simd_zaesenc(
        xa_simd_zaesenc(
          xa_simd_zaesenc(acc, int64_t{0}, int64_t{0}, int64_t{30}, true),
          int64_t{1},
          int64_t{1},
          int64_t{30},
          true
        ),
        int64_t{2},
        int64_t{2},
        int64_t{30},
        true
      ),
      int64_t{3},
      int64_t{3},
      int64_t{30},
      true
    );
  } else {
    return xa_simd_z_enc16_lp(
      xa_simd_zaesenc(
        xa_simd_zaesenc(
          xa_simd_zaesenc(
            xa_simd_zaesenc(acc, int64_t{0}, int64_t{0}, (int64_t{16} + r), nullptr),
            int64_t{1},
            int64_t{1},
            (int64_t{16} + r),
            nullptr
          ),
          int64_t{2},
          int64_t{2},
          (int64_t{16} + r),
          nullptr
        ),
        int64_t{3},
        int64_t{3},
        (int64_t{16} + r),
        nullptr
      ),
      (r + int64_t{1})
    );
  }
}

// local
[[nodiscard]] AlVal xa_simd_z_enc16(auto acc) {
  return xa_simd_z_enc16_lp(
    xa_simd_zxor(
      xa_simd_zxor(
        xa_simd_zxor(
          xa_simd_zxor(acc, int64_t{0}, int64_t{0}, int64_t{16}),
          int64_t{1},
          int64_t{1},
          int64_t{16}
        ),
        int64_t{2},
        int64_t{2},
        int64_t{16}
      ),
      int64_t{3},
      int64_t{3},
      int64_t{16}
    ),
    int64_t{1}
  );
}

/// Emit CTR-LE pass over `rcx` bytes from `rsi` -> `rdi` using counter in `xmm11` (ZMM 16-block when flags&64, else 4-block AES-NI).
// local
[[nodiscard]] AlVal xa_simd_siv_ctr(auto acc, auto p) {
  const auto a0 = xa_asm(
    xa_simd_ldq(
      xa_simd_ldq(acc, int64_t{0}, int64_t{4}, int64_t{464}),
      int64_t{0},
      int64_t{0},
      int64_t{72}
    ),
    test_ri(int64_t{0}, int64_t{64}),
    jcc("e", al_cat(p, "_a4")),
    cmp_ri(int64_t{1}, int64_t{256}),
    jcc("b", al_cat(p, "_a4")),
    movdqu_mx(int64_t{4}, int64_t{288}, int64_t{11})
  );
  const auto a1 = xa_simd_z_load_rks(a0, int64_t{0});
  const auto a2 = xa_simd_zld(
    xa_simd_store_u32s(
      xa_simd_zbcast(a1, int64_t{13}, int64_t{4}, int64_t{288}),
      int64_t{0},
      int64_t{480},
      sexp(
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{1},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{2},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{3},
        int64_t{0},
        int64_t{0},
        int64_t{0}
      )
    ),
    int64_t{14},
    int64_t{4},
    int64_t{480}
  );
  const auto a3 = xa_simd_zbcast(
    xa_simd_store_u32s(
      xa_simd_zaddd(a2, int64_t{13}, int64_t{13}, int64_t{14}),
      int64_t{0},
      int64_t{480},
      sexp(int64_t{4}, int64_t{0}, int64_t{0}, int64_t{0})
    ),
    int64_t{15},
    int64_t{4},
    int64_t{480}
  );
  const auto a4 = xa_asm(
    a3,
    label(al_cat(p, "_z16")),
    cmp_ri(int64_t{1}, int64_t{256}),
    jcc("b", al_cat(p, "_zdn"))
  );
  const auto a5 = xa_simd_zaddd(
    xa_simd_zaddd(
      xa_simd_zaddd(
        xa_simd_zaddd(
          xa_simd_zxor(
            xa_simd_zxor(a4, int64_t{14}, int64_t{14}, int64_t{14}),
            int64_t{0},
            int64_t{13},
            int64_t{14}
          ),
          int64_t{1},
          int64_t{0},
          int64_t{15}
        ),
        int64_t{2},
        int64_t{1},
        int64_t{15}
      ),
      int64_t{3},
      int64_t{2},
      int64_t{15}
    ),
    int64_t{13},
    int64_t{3},
    int64_t{15}
  );
  const auto a6 = xa_simd_z_enc16(a5);
  const auto a7 = xa_simd_zst(
    xa_simd_zxorm(
      xa_simd_zst(
        xa_simd_zxorm(
          xa_simd_zst(
            xa_simd_zxorm(
              xa_simd_zst(
                xa_simd_zxorm(a6, int64_t{0}, int64_t{0}, int64_t{6}, int64_t{0}),
                int64_t{7},
                int64_t{0},
                int64_t{0}
              ),
              int64_t{1},
              int64_t{1},
              int64_t{6},
              int64_t{64}
            ),
            int64_t{7},
            int64_t{64},
            int64_t{1}
          ),
          int64_t{2},
          int64_t{2},
          int64_t{6},
          int64_t{128}
        ),
        int64_t{7},
        int64_t{128},
        int64_t{2}
      ),
      int64_t{3},
      int64_t{3},
      int64_t{6},
      int64_t{192}
    ),
    int64_t{7},
    int64_t{192},
    int64_t{3}
  );
  const auto a8 = xa_asm(
    xa_simd_vzeroupper(
      xa_simd_zero_hi_zmms(
        xa_asm(
          a7,
          add_ri(int64_t{6}, int64_t{256}),
          add_ri(int64_t{7}, int64_t{256}),
          sub_ri(int64_t{1}, int64_t{256}),
          jmp(al_cat(p, "_z16")),
          label(al_cat(p, "_zdn"))
        ),
        int64_t{16},
        int64_t{30}
      )
    ),
    movdqa_xx(int64_t{11}, int64_t{13})
  );
  const auto a9 = xa_asm(
    a8,
    label(al_cat(p, "_a4")),
    movdqu_xm(int64_t{5}, int64_t{4}, int64_t{448}),
    label(al_cat(p, "_64")),
    cmp_ri(int64_t{1}, int64_t{64}),
    jcc("b", al_cat(p, "_16")),
    movdqa_xx(int64_t{0}, int64_t{11})
  );
  const auto a10 = xa_simd_paddd(
    xa_asm(
      xa_simd_paddd(
        xa_asm(
          xa_simd_paddd(
            xa_asm(xa_simd_paddd(a9, int64_t{11}, int64_t{5}), movdqa_xx(int64_t{1}, int64_t{11})),
            int64_t{11},
            int64_t{5}
          ),
          movdqa_xx(int64_t{2}, int64_t{11})
        ),
        int64_t{11},
        int64_t{5}
      ),
      movdqa_xx(int64_t{3}, int64_t{11})
    ),
    int64_t{11},
    int64_t{5}
  );
  const auto a11 = xa_asm(
    xa_simd_enc4(a10),
    movdqu_xm(int64_t{4}, int64_t{6}, int64_t{0}),
    pxor_xx(int64_t{0}, int64_t{4}),
    movdqu_mx(int64_t{7}, int64_t{0}, int64_t{0}),
    movdqu_xm(int64_t{4}, int64_t{6}, int64_t{16}),
    pxor_xx(int64_t{1}, int64_t{4}),
    movdqu_mx(int64_t{7}, int64_t{16}, int64_t{1}),
    movdqu_xm(int64_t{4}, int64_t{6}, int64_t{32}),
    pxor_xx(int64_t{2}, int64_t{4}),
    movdqu_mx(int64_t{7}, int64_t{32}, int64_t{2}),
    movdqu_xm(int64_t{4}, int64_t{6}, int64_t{48}),
    pxor_xx(int64_t{3}, int64_t{4}),
    movdqu_mx(int64_t{7}, int64_t{48}, int64_t{3}),
    add_ri(int64_t{6}, int64_t{64}),
    add_ri(int64_t{7}, int64_t{64}),
    sub_ri(int64_t{1}, int64_t{64}),
    jmp(al_cat(p, "_64")),
    label(al_cat(p, "_16")),
    cmp_ri(int64_t{1}, int64_t{16}),
    jcc("b", al_cat(p, "_rem")),
    movdqa_xx(int64_t{0}, int64_t{11})
  );
  const auto a12 = xa_asm(
    xa_simd_enc1(xa_simd_paddd(a11, int64_t{11}, int64_t{5}), int64_t{0}),
    movdqu_xm(int64_t{4}, int64_t{6}, int64_t{0}),
    pxor_xx(int64_t{0}, int64_t{4}),
    movdqu_mx(int64_t{7}, int64_t{0}, int64_t{0}),
    add_ri(int64_t{6}, int64_t{16}),
    add_ri(int64_t{7}, int64_t{16}),
    sub_ri(int64_t{1}, int64_t{16}),
    jmp(al_cat(p, "_16")),
    label(al_cat(p, "_rem")),
    cmp_ri(int64_t{1}, int64_t{0}),
    jcc("e", al_cat(p, "_done")),
    movdqa_xx(int64_t{0}, int64_t{11})
  );
  const auto a13 = xa_asm(
    xa_simd_enc1(a12, int64_t{0}),
    movdqu_mx(int64_t{4}, int64_t{288}, int64_t{0}),
    xor_rr(int64_t{9}, int64_t{9}),
    label(al_cat(p, "_cp")),
    movzx_rm8(int64_t{0}, int64_t{6}, int64_t{0}),
    mov_rr(int64_t{10}, int64_t{4}),
    add_ri(int64_t{10}, int64_t{288}),
    add_rr(int64_t{10}, int64_t{9}),
    movzx_rm8(int64_t{2}, int64_t{10}, int64_t{0}),
    xor_rr(int64_t{0}, int64_t{2}),
    mov_mr8(int64_t{7}, int64_t{0}, int64_t{0}),
    add_ri(int64_t{6}, int64_t{1}),
    add_ri(int64_t{7}, int64_t{1}),
    add_ri(int64_t{9}, int64_t{1}),
    cmp_rr(int64_t{9}, int64_t{1}),
    jcc("b", al_cat(p, "_cp")),
    label(al_cat(p, "_done"))
  );
  return a13;
}

/// Derive auth_key ([rsp+240], xmm8) and enc_key ([rsp+256..287]) from key_gen_key + nonce, then expand enc_key and H^1..H^4.
// local
[[nodiscard]] AlVal xa_simd_siv_setup(auto acc) {
  const auto a0 = xa_simd_stq(
    xa_asm(
      acc,
      label("rt_aead_aes256_gcm_siv_hw"),
      push(int64_t{3}),
      push(int64_t{5}),
      push(int64_t{14}),
      sub_ri(int64_t{4}, int64_t{1120})
    ),
    int64_t{4},
    int64_t{464},
    int64_t{7}
  );
  const auto a1 = xa_simd_aes256_expand(
    xa_simd_ldq(a0, int64_t{7}, int64_t{7}, int64_t{0}),
    int64_t{7},
    int64_t{0}
  );
  const auto a2 = xa_asm(
    xa_simd_ldq(
      xa_simd_ldq(a1, int64_t{0}, int64_t{4}, int64_t{464}),
      int64_t{6},
      int64_t{0},
      int64_t{8}
    ),
    xor_rr(int64_t{0}, int64_t{0}),
    mov_mr32(int64_t{4}, int64_t{288}, int64_t{0}),
    mov_rm32(int64_t{0}, int64_t{6}, int64_t{0}),
    mov_mr32(int64_t{4}, int64_t{292}, int64_t{0}),
    mov_rm32(int64_t{0}, int64_t{6}, int64_t{4}),
    mov_mr32(int64_t{4}, int64_t{296}, int64_t{0}),
    mov_rm32(int64_t{0}, int64_t{6}, int64_t{8}),
    mov_mr32(int64_t{4}, int64_t{300}, int64_t{0})
  );
  const auto a3 = xa_asm(
    xa_simd_store_u32s(
      a2,
      int64_t{0},
      int64_t{448},
      sexp(int64_t{1}, int64_t{0}, int64_t{0}, int64_t{0})
    ),
    movdqu_xm(int64_t{5}, int64_t{4}, int64_t{448}),
    movdqu_xm(int64_t{0}, int64_t{4}, int64_t{288}),
    movdqa_xx(int64_t{1}, int64_t{0})
  );
  const auto a4 = xa_simd_paddd(
    xa_asm(
      xa_simd_paddd(
        xa_asm(xa_simd_paddd(a3, int64_t{1}, int64_t{5}), movdqa_xx(int64_t{2}, int64_t{1})),
        int64_t{2},
        int64_t{5}
      ),
      movdqa_xx(int64_t{3}, int64_t{2})
    ),
    int64_t{3},
    int64_t{5}
  );
  const auto a5 = xa_simd_paddd(
    xa_asm(
      xa_simd_paddd(xa_asm(a4, movdqa_xx(int64_t{8}, int64_t{3})), int64_t{8}, int64_t{5}),
      movdqa_xx(int64_t{9}, int64_t{8})
    ),
    int64_t{9},
    int64_t{5}
  );
  const auto a6 = xa_simd_enc1(xa_simd_enc1(xa_simd_enc4(a5), int64_t{8}), int64_t{9});
  const auto a7 = xa_asm(
    xa_simd_punpcklqdq(
      xa_simd_punpcklqdq(
        xa_simd_punpcklqdq(a6, int64_t{0}, int64_t{1}),
        int64_t{2},
        int64_t{3}
      ),
      int64_t{8},
      int64_t{9}
    ),
    movdqu_mx(int64_t{4}, int64_t{240}, int64_t{0}),
    movdqu_mx(int64_t{4}, int64_t{256}, int64_t{2}),
    movdqu_mx(int64_t{4}, int64_t{272}, int64_t{8})
  );
  const auto a8 = xa_simd_aes256_expand(a7, int64_t{4}, int64_t{256});
  const auto a9 = xa_asm(
    xa_simd_store_u32s(
      a8,
      int64_t{0},
      int64_t{304},
      sexp(int64_t{0}, int64_t{-1040187392}, int64_t{0}, int64_t{0})
    ),
    movdqu_xm(int64_t{7}, int64_t{4}, int64_t{304}),
    movdqu_xm(int64_t{8}, int64_t{4}, int64_t{240}),
    movdqu_mx(int64_t{4}, int64_t{320}, int64_t{8}),
    pshufd_xxi(int64_t{0}, int64_t{8}, int64_t{78}),
    pxor_xx(int64_t{0}, int64_t{8}),
    movdqu_mx(int64_t{4}, int64_t{384}, int64_t{0})
  );
  const auto a10 = xa_asm(
    xa_simd_pv_mul(a9, int64_t{9}, int64_t{8}, int64_t{8}),
    movdqu_mx(int64_t{4}, int64_t{336}, int64_t{9}),
    pshufd_xxi(int64_t{0}, int64_t{9}, int64_t{78}),
    pxor_xx(int64_t{0}, int64_t{9}),
    movdqu_mx(int64_t{4}, int64_t{400}, int64_t{0})
  );
  const auto a11 = xa_asm(
    xa_simd_pv_mul(a10, int64_t{9}, int64_t{9}, int64_t{8}),
    movdqu_mx(int64_t{4}, int64_t{352}, int64_t{9}),
    pshufd_xxi(int64_t{0}, int64_t{9}, int64_t{78}),
    pxor_xx(int64_t{0}, int64_t{9}),
    movdqu_mx(int64_t{4}, int64_t{416}, int64_t{0})
  );
  const auto a12 = xa_asm(
    xa_simd_pv_mul(a11, int64_t{9}, int64_t{9}, int64_t{8}),
    movdqu_mx(int64_t{4}, int64_t{368}, int64_t{9}),
    pshufd_xxi(int64_t{0}, int64_t{9}, int64_t{78}),
    pxor_xx(int64_t{0}, int64_t{9}),
    movdqu_mx(int64_t{4}, int64_t{432}, int64_t{0})
  );
  return xa_asm(a12, pxor_xx(int64_t{10}, int64_t{10}));
}

/// Finalize POLYVAL length block, XOR nonce, mask bit 127, and encrypt under rk_enc into xmm10.
// local
[[nodiscard]] AlVal xa_simd_siv_tag(auto acc) {
  const auto a0 = xa_simd_ldq(
    xa_simd_ldq(
      xa_simd_ldq(acc, int64_t{0}, int64_t{4}, int64_t{464}),
      int64_t{8},
      int64_t{0},
      int64_t{24}
    ),
    int64_t{9},
    int64_t{0},
    int64_t{40}
  );
  const auto a1 = xa_asm(a0, shl_ri(int64_t{8}, int64_t{3}), shl_ri(int64_t{9}, int64_t{3}));
  const auto a2 = xa_asm(
    xa_simd_stq(
      xa_simd_stq(a1, int64_t{4}, int64_t{288}, int64_t{8}),
      int64_t{4},
      int64_t{296},
      int64_t{9}
    ),
    movdqu_xm(int64_t{0}, int64_t{4}, int64_t{288}),
    pxor_xx(int64_t{10}, int64_t{0})
  );
  const auto a3 = xa_simd_pv_mul(a2, int64_t{10}, int64_t{10}, int64_t{8});
  const auto a4 = xa_asm(
    xa_simd_ldq(
      xa_simd_ldq(a3, int64_t{0}, int64_t{4}, int64_t{464}),
      int64_t{6},
      int64_t{0},
      int64_t{8}
    ),
    mov_rm(int64_t{8}, int64_t{6}, int64_t{0}),
    mov_mr(int64_t{4}, int64_t{288}, int64_t{8}),
    mov_rm32(int64_t{8}, int64_t{6}, int64_t{8}),
    mov_mr(int64_t{4}, int64_t{296}, int64_t{8}),
    movdqu_xm(int64_t{0}, int64_t{4}, int64_t{288}),
    pxor_xx(int64_t{10}, int64_t{0})
  );
  const auto a5 = xa_simd_pand(
    xa_asm(
      xa_simd_store_u32s(
        a4,
        int64_t{0},
        int64_t{288},
        sexp(int64_t{-1}, int64_t{-1}, int64_t{-1}, int64_t{2147483647})
      ),
      movdqu_xm(int64_t{0}, int64_t{4}, int64_t{288})
    ),
    int64_t{10},
    int64_t{0}
  );
  return xa_simd_enc1(a5, int64_t{10});
}

/// Emit `rt_aead_aes256_gcm_siv_hw(rdi = ctx) -> rax = 1 ok / 0 tag mismatch`.
// local
[[nodiscard]] AlVal xa_rt_aead_siv_onto(auto acc) {
  const auto a0 = xa_simd_siv_setup(acc);
  const auto a1 = xa_asm(
    xa_simd_ldq(
      xa_simd_ldq(a0, int64_t{0}, int64_t{4}, int64_t{464}),
      int64_t{8},
      int64_t{0},
      int64_t{64}
    ),
    test_rr(int64_t{8}, int64_t{8}),
    jcc("ne", ".Lsiv_open")
  );
  const auto a2 = xa_simd_pv_buf(
    xa_simd_ldq(
      xa_simd_ldq(
        xa_simd_ldq(a1, int64_t{0}, int64_t{4}, int64_t{464}),
        int64_t{6},
        int64_t{0},
        int64_t{16}
      ),
      int64_t{1},
      int64_t{0},
      int64_t{24}
    ),
    ".Lsiv_sa"
  );
  const auto a3 = xa_simd_pv_buf(
    xa_simd_ldq(
      xa_simd_ldq(
        xa_simd_ldq(a2, int64_t{0}, int64_t{4}, int64_t{464}),
        int64_t{6},
        int64_t{0},
        int64_t{32}
      ),
      int64_t{1},
      int64_t{0},
      int64_t{40}
    ),
    ".Lsiv_sp"
  );
  const auto a4 = xa_asm(
    xa_simd_siv_tag(a3),
    mov_rm(int64_t{0}, int64_t{4}, int64_t{464}),
    mov_rm(int64_t{2}, int64_t{0}, int64_t{56}),
    movdqu_mx(int64_t{2}, int64_t{0}, int64_t{10})
  );
  const auto a5 = xa_simd_por(
    xa_asm(
      xa_simd_store_u32s(
        a4,
        int64_t{0},
        int64_t{288},
        sexp(int64_t{0}, int64_t{0}, int64_t{0}, int64_t{-2147483648})
      ),
      movdqa_xx(int64_t{11}, int64_t{10}),
      movdqu_xm(int64_t{0}, int64_t{4}, int64_t{288})
    ),
    int64_t{11},
    int64_t{0}
  );
  const auto a6 = xa_simd_siv_ctr(
    xa_simd_ldq(
      xa_simd_ldq(
        xa_simd_ldq(
          xa_simd_ldq(a5, int64_t{0}, int64_t{4}, int64_t{464}),
          int64_t{6},
          int64_t{0},
          int64_t{32}
        ),
        int64_t{1},
        int64_t{0},
        int64_t{40}
      ),
      int64_t{7},
      int64_t{0},
      int64_t{48}
    ),
    ".Lsiv_sc"
  );
  const auto a7 = xa_asm(a6, mov_ri(int64_t{8}, int64_t{1}), jmp(".Lsiv_exit"));
  const auto a8 = xa_asm(
    xa_simd_ldq(
      xa_simd_ldq(xa_asm(a7, label(".Lsiv_open")), int64_t{0}, int64_t{4}, int64_t{464}),
      int64_t{2},
      int64_t{0},
      int64_t{56}
    ),
    movdqu_xm(int64_t{11}, int64_t{2}, int64_t{0})
  );
  const auto a9 = xa_simd_por(
    xa_asm(
      xa_simd_store_u32s(
        a8,
        int64_t{0},
        int64_t{288},
        sexp(int64_t{0}, int64_t{0}, int64_t{0}, int64_t{-2147483648})
      ),
      movdqu_xm(int64_t{0}, int64_t{4}, int64_t{288})
    ),
    int64_t{11},
    int64_t{0}
  );
  const auto a10 = xa_simd_siv_ctr(
    xa_simd_ldq(
      xa_simd_ldq(
        xa_simd_ldq(
          xa_simd_ldq(a9, int64_t{0}, int64_t{4}, int64_t{464}),
          int64_t{6},
          int64_t{0},
          int64_t{32}
        ),
        int64_t{1},
        int64_t{0},
        int64_t{40}
      ),
      int64_t{7},
      int64_t{0},
      int64_t{48}
    ),
    ".Lsiv_oc"
  );
  const auto a11 = xa_simd_pv_buf(
    xa_asm(
      xa_simd_ldq(
        xa_simd_ldq(
          xa_simd_ldq(a10, int64_t{0}, int64_t{4}, int64_t{464}),
          int64_t{6},
          int64_t{0},
          int64_t{16}
        ),
        int64_t{1},
        int64_t{0},
        int64_t{24}
      ),
      pxor_xx(int64_t{10}, int64_t{10})
    ),
    ".Lsiv_oa"
  );
  const auto a12 = xa_simd_pv_buf(
    xa_simd_ldq(
      xa_simd_ldq(
        xa_simd_ldq(a11, int64_t{0}, int64_t{4}, int64_t{464}),
        int64_t{6},
        int64_t{0},
        int64_t{48}
      ),
      int64_t{1},
      int64_t{0},
      int64_t{40}
    ),
    ".Lsiv_op"
  );
  const auto a13 = xa_asm(
    xa_simd_siv_tag(a12),
    movdqu_mx(int64_t{4}, int64_t{288}, int64_t{10}),
    mov_rm(int64_t{0}, int64_t{4}, int64_t{464}),
    mov_rm(int64_t{2}, int64_t{0}, int64_t{56}),
    mov_rm(int64_t{14}, int64_t{4}, int64_t{288}),
    mov_rm(int64_t{3}, int64_t{4}, int64_t{296})
  );
  const auto a14 = xa_asm(
    xa_simd_xorq_m(
      xa_simd_xorq_m(a13, int64_t{14}, int64_t{2}, int64_t{0}),
      int64_t{3},
      int64_t{2},
      int64_t{8}
    ),
    mov_ri(int64_t{8}, int64_t{1}),
    or_rr(int64_t{14}, int64_t{3}),
    jcc("e", ".Lsiv_exit")
  );
  const auto a15 = xa_asm(
    xa_simd_ldq(
      xa_simd_ldq(a14, int64_t{1}, int64_t{0}, int64_t{40}),
      int64_t{7},
      int64_t{0},
      int64_t{48}
    ),
    xor_rr(int64_t{0}, int64_t{0})
  );
  const auto a16 = xa_asm(
    xa_simd_emit(a15, sexp(int64_t{243}, int64_t{170})),
    xor_rr(int64_t{8}, int64_t{8}),
    label(".Lsiv_exit")
  );
  const auto a17 = xa_simd_zero_xmms(
    xa_simd_wipe16(xa_asm(a16, pxor_xx(int64_t{1}, int64_t{1})), int64_t{0}, int64_t{70}),
    int64_t{0}
  );
  return xa_asm(
    a17,
    mov_rr(int64_t{0}, int64_t{8}),
    xor_rr(int64_t{11}, int64_t{11}),
    xor_rr(int64_t{10}, int64_t{10}),
    xor_rr(int64_t{9}, int64_t{9}),
    xor_rr(int64_t{8}, int64_t{8}),
    xor_rr(int64_t{2}, int64_t{2}),
    xor_rr(int64_t{1}, int64_t{1}),
    xor_rr(int64_t{6}, int64_t{6}),
    xor_rr(int64_t{7}, int64_t{7}),
    add_ri(int64_t{4}, int64_t{1120}),
    pop(int64_t{14}),
    pop(int64_t{5}),
    pop(int64_t{3}),
    ret()
  );
}

[[nodiscard]] AlVal xa_rt_aead_simd_x64_ir() {
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = nullptr;
    [[maybe_unused]] const auto _x_th_2 = xa_rt_aead_chacha20_avx512_onto(_x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_rt_sha512_avx512_onto(_x_th_2);
    return xa_rt_aead_siv_onto(_x_th_3);
  }());
}


// [Alien pure view (cpp) | 13 fns, 1 structs | 0 effectful]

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
static_assert(sizeof(std::size_t) >= 8, "Alien C++20 render prelude requires a 64-bit target");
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
template <typename T> inline int64_t al_int(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) return static_cast<int64_t>(x);
  else if constexpr (std::is_floating_point_v<D>) return static_cast<int64_t>(x);
  else if constexpr (std::is_array_v<std::remove_reference_t<T>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<T>>>, char>)
    return al_int(std::string_view(x, sizeof(x) - 1));
  else if constexpr (std::is_same_v<D, const char*> || std::is_same_v<D, char*>) return al_int(std::string_view(x ? x : ""));
  else if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, std::string_view>) {
    std::size_t i = 0;
    while (i < x.size() && (x[i] == ' ' || x[i] == '\t' || x[i] == '\n' || x[i] == '\r')) ++i;
    const bool neg = i < x.size() && x[i] == '-';
    if (i < x.size() && (x[i] == '+' || x[i] == '-')) ++i;
    const uint64_t lim = neg ? 9223372036854775808ULL : 9223372036854775807ULL;
    uint64_t acc = 0;
    for (; i < x.size() && x[i] >= '0' && x[i] <= '9'; ++i) {
      const uint64_t d = static_cast<uint64_t>(x[i] - '0');
      if (acc > (lim - d) / 10) throw std::overflow_error("al_int: integer exceeds the C++20 view's 64-bit range");
      acc = acc * 10 + d;
    }
    return static_cast<int64_t>(neg ? 0ULL - acc : acc);
  }
  else if constexpr (std::is_same_v<D, AlVal>) return x.is_str() ? al_int(x.sv) : static_cast<int64_t>(x);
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
template <typename C, typename I> inline auto al_at(const C& c, const I& idx) {
  using D = std::decay_t<C>;
  const int64_t raw = al_int(idx);
  if constexpr (std::is_array_v<std::remove_reference_t<C>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<C>>>, char>)
    return al_at(std::string_view(c, sizeof(c) - 1), raw);
  else if constexpr (std::is_same_v<D, const char*> || std::is_same_v<D, char*>)
    return al_at(std::string_view(c ? c : ""), raw);
  else if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, std::string_view>) {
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
template <std::size_t I, typename C> inline auto al_at_c(const C& c) {
  using D = std::decay_t<C>;
  if constexpr (requires { std::tuple_size<D>::value; }) {
    if constexpr (I < std::tuple_size_v<D>) return std::get<I>(c);
    else return AlVal{};
  } else { return al_at(c, static_cast<int64_t>(I)); }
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
template <typename C, typename V> inline C al_vec_push(C c, const V& v) {
  using DC = std::decay_t<C>;
  if constexpr (requires { typename DC::value_type; c.size(); c.push_back(std::declval<typename DC::value_type>()); } && !std::is_same_v<DC, std::string>) {
    using E = typename DC::value_type;
    using DV = std::decay_t<V>;
    constexpr std::size_t max_len = std::is_same_v<E, uint8_t> ? 268435456u : ((std::is_same_v<E, int32_t> || std::is_same_v<E, float>) ? 134217724u : 33554432u);
    if constexpr (std::is_same_v<E, uint8_t>) {
      if constexpr (!std::is_integral_v<DV> || std::is_same_v<DV, bool>) throw std::runtime_error("u8-vec: expected integer");
      const int64_t iv = static_cast<int64_t>(v);
      if (iv < 0 || iv > 255) throw std::runtime_error("u8 out of range");
      if (c.size() >= max_len) throw std::out_of_range("vector size limit exceeded");
      c.push_back(static_cast<uint8_t>(iv));
    } else if constexpr (std::is_same_v<E, int32_t>) {
      if constexpr (!std::is_integral_v<DV> || std::is_same_v<DV, bool>) throw std::runtime_error("i32-vec: expected integer");
      const int64_t iv = static_cast<int64_t>(v);
      if (iv < -2147483648LL || iv > 2147483647LL) throw std::runtime_error("i32 out of range");
      if (c.size() >= max_len) throw std::out_of_range("vector size limit exceeded");
      c.push_back(static_cast<int32_t>(iv));
    } else if constexpr (std::is_same_v<E, int64_t>) {
      if constexpr (!std::is_integral_v<DV> || std::is_same_v<DV, bool>) throw std::runtime_error("i64-vec: expected integer");
      if (c.size() >= max_len) throw std::out_of_range("vector size limit exceeded");
      c.push_back(static_cast<int64_t>(v));
    } else if constexpr (std::is_same_v<E, float> || std::is_same_v<E, double>) {
      if constexpr (!std::is_arithmetic_v<DV> || std::is_same_v<DV, bool>) throw std::runtime_error("float-vec: expected number");
      if (c.size() >= max_len) throw std::out_of_range("vector size limit exceeded");
      c.push_back(static_cast<E>(v));
    } else {
      if (c.size() >= max_len) throw std::out_of_range("vector size limit exceeded");
      c.push_back(static_cast<E>(v));
    }
    return c;
  } else { (void)v; throw std::runtime_error("vec-push: expected vector"); }
}
template <typename C> inline int64_t al_len(const C& c) {
  using D = std::decay_t<C>;
  if constexpr (requires { c.size(); }) return static_cast<int64_t>(c.size());
  else if constexpr (requires { c.is_str(); requires std::is_same_v<std::decay_t<decltype(c.sv)>, std::string>; }) {
    if (c.is_str()) return static_cast<int64_t>(c.sv.size());
    if (const auto* vp = c.template try_as<std::vector<D>>()) return static_cast<int64_t>(vp->size());
    if (const auto* mp = c.template try_as<std::unordered_map<D, D>>()) return static_cast<int64_t>(mp->size());
    return 0;
  }
  else if constexpr (requires { c.has_value(); *c; }) return c.has_value() ? al_len(*c) : int64_t{0};
  else if constexpr (requires { std::tuple_size<D>::value; }) { (void)c; return static_cast<int64_t>(std::tuple_size_v<D>); }
  else if constexpr (std::is_array_v<std::remove_reference_t<C>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<C>>>, char>) return static_cast<int64_t>(std::string_view(c).size());
  else if constexpr (std::is_same_v<D, const char*> || std::is_same_v<D, char*>) return c ? static_cast<int64_t>(std::string_view(c).size()) : 0;
  else { (void)c; return 0; }
}
inline void al_assert(bool ok, const char* kind) { if (!ok) throw std::runtime_error(kind); }
template <typename E> inline std::vector<E> al_vec_append(const std::vector<E>& a, const std::vector<E>& b) {
  constexpr std::size_t max_len = std::is_same_v<E, uint8_t> ? 268435456u : ((std::is_same_v<E, int32_t> || std::is_same_v<E, float>) ? 134217724u : 33554432u);
  if (a.size() > max_len || b.size() > max_len - a.size()) throw std::out_of_range("vector size limit exceeded");
  std::vector<E> out; out.reserve(a.size() + b.size());
  out.insert(out.end(), a.begin(), a.end());
  out.insert(out.end(), b.begin(), b.end());
  return out;
}
template <typename E> inline std::vector<E> al_vec_sub(const std::vector<E>& v, int64_t lo, int64_t hi) {
  if (lo < 0 || hi < lo || static_cast<std::size_t>(hi) > v.size()) throw std::out_of_range("Index out of bounds");
  return std::vector<E>(v.begin() + lo, v.begin() + hi);
}
template <typename E> inline std::vector<E> al_vec_take(const std::vector<E>& v, int64_t k) { return al_vec_sub(v, 0, k); }
template <typename E> inline std::vector<E> al_vec_drop(const std::vector<E>& v, int64_t k) { return al_vec_sub(v, k, static_cast<int64_t>(v.size())); }
template <typename E> inline std::vector<E> al_vec_tail(const std::vector<E>& v) { return al_vec_sub(v, 1, static_cast<int64_t>(v.size())); }

// Alien `int` is an exact integer; this C++20 view spells it as 64-bit AlInt: int arithmetic is checked and
// throws std::overflow_error past the int64_t range, as does evaluating an integer literal beyond it.
using AlInt = int64_t;
[[nodiscard]] inline AlInt al_int_add(AlInt a, AlInt b) {
  AlInt r;
  if (__builtin_add_overflow(a, b, &r)) throw std::overflow_error("Alien int overflow: exceeds the C++20 view's 64-bit range");
  return r;
}
[[nodiscard]] inline AlInt al_int_sub(AlInt a, AlInt b) {
  AlInt r;
  if (__builtin_sub_overflow(a, b, &r)) throw std::overflow_error("Alien int overflow: exceeds the C++20 view's 64-bit range");
  return r;
}
[[nodiscard]] inline AlInt al_int_mul(AlInt a, AlInt b) {
  AlInt r;
  if (__builtin_mul_overflow(a, b, &r)) throw std::overflow_error("Alien int overflow: exceeds the C++20 view's 64-bit range");
  return r;
}

/// Structured summary returned by main so both compiled modes and Lean 4 share a typed result.
struct LinearReport {
  int64_t joined_len;
  int64_t tail_len;
  int64_t left_len;
  int64_t right_len;
  int64_t mid_len;
  AlInt mid_head;
  int64_t rejoin_len;
  AlInt shifted_tail;
  int64_t double_len;
  AlInt fbip_total;
};

[[nodiscard]] inline LinearReport make_linearreport(int64_t joined_len, int64_t tail_len, int64_t left_len, int64_t right_len, int64_t mid_len, AlInt mid_head, int64_t rejoin_len, AlInt shifted_tail, int64_t double_len, AlInt fbip_total) {
  return LinearReport{std::move(joined_len), std::move(tail_len), std::move(left_len), std::move(right_len), std::move(mid_len), std::move(mid_head), std::move(rejoin_len), std::move(shifted_tail), std::move(double_len), std::move(fbip_total)};
}

/// Concatenates two length-indexed i64 vectors into one of exact static length (+ M N).
[[nodiscard]] std::vector<int64_t> /* len=(+ M N) */ join_tracks(std::vector<int64_t> /* len=M */ a, std::vector<int64_t> /* len=N */ b) {
  al_assert(((al_len(a) + al_len(b)) <= int64_t{33554432}), "requires");
  return al_vec_append(a, b);
}

/// Appends one sample to a length-N vector, producing exact static length (+ N 1).
[[nodiscard]] std::vector<int64_t> /* len=(+ N 1) */ push_sample(std::vector<int64_t> /* len=N */ v, int64_t x) {
  al_assert((al_len(v) < int64_t{33554432}), "requires");
  return al_vec_push(v, x);
}

/// Drops the leading element of a length-N vector, producing exact static length (- N 1).
[[nodiscard]] std::vector<int64_t> /* len=(- N 1) */ drop_first(std::vector<int64_t> /* len=N */ v) {
  return al_vec_tail(v);
}

/// Extracts the left length-M prefix from a combined (+ M N) vector via vec-take.
[[nodiscard]] std::vector<int64_t> /* len=M */ split_left(std::vector<int64_t> /* len=(+ M N) */ ab, std::vector<int64_t> /* len=M */ a, [[maybe_unused]] std::vector<int64_t> /* len=N */ b) {
  return al_vec_take(ab, al_len(a));
}

/// Extracts the right length-N suffix from a combined (+ M N) vector via vec-drop.
[[nodiscard]] std::vector<int64_t> /* len=N */ split_right(std::vector<int64_t> /* len=(+ M N) */ ab, std::vector<int64_t> /* len=M */ a, [[maybe_unused]] std::vector<int64_t> /* len=N */ b) {
  return al_vec_drop(ab, al_len(a));
}

/// Extracts an interior length-N window from a (+ M N 2) buffer via vec-sub.
[[nodiscard]] std::vector<int64_t> /* len=N */ window_mid(std::vector<int64_t> /* len=(+ M N 2) */ v, std::vector<int64_t> /* len=M */ a, std::vector<int64_t> /* len=N */ b) {
  return al_vec_sub(v, (al_len(a) + int64_t{1}), ((al_len(a) + al_len(b)) + int64_t{1}));
}

/// Splits a combined (+ M N) vector at (len a) and rejoins both halves, preserving (+ M N).
[[nodiscard]] std::vector<int64_t> /* len=(+ M N) */ split_rejoin(std::vector<int64_t> /* len=(+ M N) */ ab, std::vector<int64_t> /* len=M */ a, std::vector<int64_t> /* len=N */ b) {
  al_assert(((al_len(a) + al_len(b)) <= int64_t{33554432}), "requires");
  return al_vec_append(al_vec_take(ab, al_len(a)), al_vec_drop(ab, al_len(a)));
}

/// Pushes one value and drops the head, statically returning to length N.
[[nodiscard]] std::vector<int64_t> /* len=N */ shift_window(std::vector<int64_t> /* len=N */ v, int64_t x) {
  al_assert((al_len(v) < int64_t{33554432}), "requires");
  return al_vec_tail(al_vec_push(v, x));
}

/// Verifies a 2*N length relationship anchored by parameter a of length N.
[[nodiscard]] int64_t double_len_check(std::vector<int64_t> /* len=N */ a, std::vector<int64_t> /* len=(* 2 N) */ b) {
  const int64_t result = al_len(b);
  al_assert((result == (int64_t{2} * al_len(a))), "ensures");
  return result;
}

/// Sums positive elements in [i, i+rem) of a borrowed &i64-vec, proving non-negativity and termination.
// local
[[nodiscard]] AlInt sum_pos_range(const std::vector<int64_t>& v, int64_t i, int64_t rem, AlInt acc) {
  // decreases: rem
  al_assert(((i >= int64_t{0}) &&
  (rem >= int64_t{0}) &&
  ((i + rem) <= al_len(v)) &&
  ((i + rem) <= int64_t{33554432}) &&
  (acc >= int64_t{0})), "requires");
  const AlInt result = [&]() -> AlInt {
    if (rem <= int64_t{0}) {
      return acc;
    } else if (i < al_len(v)) {
      const auto x = al_vec_ref(v, i);
      if (x > int64_t{0}) {
        return sum_pos_range(v, (i + int64_t{1}), (rem - int64_t{1}), al_int_add(acc, x));
      } else {
        return sum_pos_range(v, (i + int64_t{1}), (rem - int64_t{1}), acc);
      }
    } else {
      return acc;
    }
  }();
  al_assert((result >= int64_t{0}), "ensures");
  return result;
}

/// Reads both halves of a borrowed &i64-vec concurrently inside pure par-let without copying.
[[nodiscard]] AlInt par_sum_borrowed(const std::vector<int64_t>& v) {
  const auto n = al_len(v);
  if (n <= int64_t{33554432}) {
    const auto mid = al_div(n, int64_t{2});
    // par-let
    const auto lo = sum_pos_range(v, int64_t{0}, mid, int64_t{0});
    const auto hi = sum_pos_range(v, mid, (n - mid), int64_t{0});
    return al_int_add(lo, hi);
  } else {
    return int64_t{0};
  }
}

/// Borrows a unique !i64-vec concurrently in par-let, updates slot idx in place via FBIP, and re-sums in parallel.
// !unique: v: !i64-vec
[[nodiscard]] AlInt par_borrow_fbip(std::vector<int64_t> v, int64_t idx, int64_t val) {
  al_assert(((idx >= int64_t{0}) && (idx < al_len(v)) && (al_len(v) <= int64_t{33554432})), "requires");
  const auto n = al_len(v);
  const auto before = [&]() -> AlVal {
    // par-let
    const auto s = sum_pos_range(v, int64_t{0}, n, int64_t{0});
    const auto cur = al_vec_ref(v, idx);
    return al_int_add(s, cur);
  }();
  const std::vector<int64_t> v2 = al_vec_set(v, idx, val); // !unique
  const auto after = par_sum_borrowed(v2);
  return al_int_add(before, after);
}

/// Runs the linear-length vector algebra and zero-copy par-let borrow + FBIP reuse showcase.
[[nodiscard]] LinearReport main_() {
  const auto a = al_vec_set(al_i64_vec_make(int64_t{2}, int64_t{10}), int64_t{1}, int64_t{20});
  const auto b = al_vec_set(al_vec_set(al_i64_vec_make(int64_t{3}, int64_t{30}), int64_t{1}, int64_t{40}), int64_t{2}, int64_t{50});
  const auto ab = join_tracks(a, b);
  const auto ab_p = push_sample(ab, int64_t{60});
  const auto tail_v = drop_first(ab_p);
  const auto left_v = split_left(ab, a, b);
  const auto right_v = split_right(ab, a, b);
  const auto padded = push_sample(push_sample(ab, int64_t{70}), int64_t{80});
  const auto mid_v = window_mid(padded, a, b);
  const auto rejoined = split_rejoin(ab, a, b);
  const auto shifted = shift_window(a, int64_t{99});
  const auto dbl_n = double_len_check(a, join_tracks(a, a));
  const std::vector<int64_t> u0 = al_i64_vec_make(int64_t{6}, int64_t{1}); // !unique
  const std::vector<int64_t> u1 = al_vec_set(al_vec_set(al_vec_set(u0, int64_t{1}, int64_t{2}), int64_t{2}, int64_t{3}), int64_t{3}, int64_t{4}); // !unique
  const std::vector<int64_t> uniq = al_vec_set(al_vec_set(u1, int64_t{4}, int64_t{5}), int64_t{5}, int64_t{6}); // !unique
  const auto fbip_total = par_borrow_fbip(uniq, int64_t{2}, int64_t{13});
  return make_linearreport(
    al_len(ab),
    al_len(tail_v),
    al_len(left_v),
    al_len(right_v),
    al_len(mid_v),
    al_if((al_len(mid_v) > int64_t{0}), [&]() { return al_at_c<0>(mid_v); }, [&]() { return int64_t{0}; }),
    al_len(rejoined),
    al_if((al_len(shifted) > int64_t{1}), [&]() { return al_at_c<1>(shifted); }, [&]() { return int64_t{0}; }),
    dbl_n,
    fbip_total
  );
}


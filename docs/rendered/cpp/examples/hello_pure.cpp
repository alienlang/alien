// [Alien pure view (cpp) | 23 fns, 3 structs | 1 effectful]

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
struct AlSym {
  std::string name;
  bool operator==(const AlSym&) const = default;
};
template <> struct std::hash<AlSym> {
  std::size_t operator()(const AlSym& s) const noexcept { return std::hash<std::string>{}(s.name); }
};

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
  operator AlSym() const { return AlSym{sv}; }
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

inline AlSym al_sym(std::string s) { return AlSym{std::move(s)}; }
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
template <typename C, typename I, typename D> inline auto al_vec_get_or(const C& c, const I& idx, const D& d) {
  using DC = std::decay_t<C>;
  if constexpr (requires { c.size(); c[std::size_t{0}]; } && !std::is_same_v<DC, std::string>) {
    using E = typename DC::value_type;
    const int64_t n = static_cast<int64_t>(c.size()), raw = al_int(idx), k = raw < 0 ? raw + n : raw;
    return (k >= 0 && k < n) ? c[static_cast<std::size_t>(k)] : static_cast<E>(d);
  } else { (void)c; (void)idx; return AlVal(d); }
}
template <typename C> inline auto al_vec_sum(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.begin(); xs.end(); typename D::value_type; requires !std::is_same_v<D, std::string> && std::is_arithmetic_v<typename D::value_type>; }) {
    using R = std::conditional_t<std::is_floating_point_v<typename D::value_type>, double, int64_t>;
    R acc = 0; for (const auto& v : xs) acc += static_cast<R>(v); return acc;
  } else { (void)xs; return int64_t{0}; }
}
inline std::vector<int32_t> al_i32_vec_make(int64_t n, int64_t v) { return std::vector<int32_t>(static_cast<std::size_t>(n > 0 ? n : 0), static_cast<int32_t>(v)); }
inline std::vector<uint8_t> al_u8_vec_make(int64_t n, int64_t v) { return std::vector<uint8_t>(static_cast<std::size_t>(n > 0 ? n : 0), static_cast<uint8_t>(v)); }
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
template <typename C> inline auto al_vec_dot(const C& a, const C& b) {
  using E = typename std::decay_t<C>::value_type;
  using R = std::conditional_t<std::is_floating_point_v<E>, double, int64_t>;
  R acc = 0; const std::size_t n = a.size() < b.size() ? a.size() : b.size();
  for (std::size_t i = 0; i < n; ++i) acc += static_cast<R>(a[i]) * static_cast<R>(b[i]);
  return acc;
}
template <typename C> inline int64_t al_u8_vec_find(const C& v, int64_t byte_val, int64_t start) {
  for (int64_t i = start < 0 ? 0 : start; i < static_cast<int64_t>(v.size()); ++i) {
    if (static_cast<int64_t>(v[static_cast<std::size_t>(i)]) == byte_val) return i;
  }
  return -1;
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
template <template <typename...> class V, typename T> struct al_is_spec_of : std::false_type {};
template <template <typename...> class V, typename... Args> struct al_is_spec_of<V, V<Args...>> : std::true_type {};
template <template <typename...> class V, typename... Alts> struct al_find_spec { using type = void; };
template <template <typename...> class V, typename Head, typename... Tail>
struct al_find_spec<V, Head, Tail...> {
  using type = std::conditional_t<al_is_spec_of<V, Head>::value, Head, typename al_find_spec<V, Tail...>::type>;
};
template <typename T, typename U> inline const T* al_get_if(const U& x) {
  using D = std::decay_t<U>;
  if constexpr (std::is_same_v<D, T>) return &x;
  else if constexpr (requires { std::get_if<T>(&x); }) return std::get_if<T>(&x);
  else if constexpr (requires { x.ptr; std::get_if<T>(x.ptr.get()); }) return x.ptr ? std::get_if<T>(x.ptr.get()) : nullptr;
  else if constexpr (requires { x.ptr; requires std::is_same_v<decltype(x.ptr), std::shared_ptr<T>>; }) return x.ptr.get();
  else if constexpr (requires { x.template try_as<T>(); }) return x.template try_as<T>();
  else { (void)x; return nullptr; }
}
template <template <typename...> class V, typename... Alts>
inline auto al_get_if(const std::variant<Alts...>& x) {
  using Match = typename al_find_spec<V, Alts...>::type;
  if constexpr (std::is_void_v<Match>) return static_cast<const V<>*>(nullptr);
  else return std::get_if<Match>(&x);
}
template <template <typename...> class V, typename U>
inline auto al_get_if(const U& x) {
  using D = std::decay_t<U>;
  if constexpr (al_is_spec_of<V, D>::value) return &x;
  else if constexpr (requires { x.ptr; al_get_if<V>(*x.ptr); }) {
    return x.ptr ? al_get_if<V>(*x.ptr) : static_cast<decltype(al_get_if<V>(*x.ptr))>(nullptr);
  } else if constexpr (requires { x.template try_as<V<>>(); }) return x.template try_as<V<>>();
  else { (void)x; return static_cast<const V<>*>(nullptr); }
}

namespace adt::core {

// export: option, none, some, option-p, none-p, some-p, some-val, result, ok, err, result-p, ok-p, err-p, ok-val, err-msg, box, make-box, box-p, box-val, box-with-val, unwrap-or, score-result

/// Optional value ADT representing either absence (`None`) or a present payload (`Some`).
template <typename A = AlVal>
struct None {};

template <typename A = AlVal>
struct Some {
  A val;
};

template <typename A = AlVal>
using Option = std::variant<None<A>, Some<A>>;

/// Fallible outcome ADT representing either a success value (`Ok`) or an error message (`Err`).
template <typename OkT = AlVal, typename ErrT = AlVal>
struct Ok {
  OkT val;
};

template <typename OkT = AlVal, typename ErrT = AlVal>
struct Err {
  ErrT msg;
};

template <typename OkT = AlVal, typename ErrT = AlVal>
using Result = std::variant<Ok<OkT, ErrT>, Err<OkT, ErrT>>;

/// Generic single-field immutable wrapper struct.
template <typename A = AlVal>
struct Box {
  A val;
};

template <typename A>
[[nodiscard]] inline Box<A> make_box(A val) {
  return Box<A>{std::move(val)};
}

/// Extracts a positive Some payload or falls back to preserve the >= 0 refinement postcondition.
[[nodiscard]] int64_t unwrap_or(Option<int64_t> opt, int64_t fallback) {
  al_assert((fallback >= int64_t{0}), "requires");
  const int64_t result = [&]() -> int64_t {
    const auto xar_m = opt;
    if (const auto* xar_v = std::get_if<None<int64_t>>(&xar_m)) {
      (void)xar_v;
      return fallback;
    }
    if (const auto* xar_v = std::get_if<Some<int64_t>>(&xar_m)) {
      const auto v = xar_v->val;
      if (v > int64_t{0}) {
        return v;
      }
    }
    if (const auto* xar_v = std::get_if<Some<int64_t>>(&xar_m)) {
      (void)xar_v;
      return fallback;
    }
    return {};
  }();
  al_assert((result >= int64_t{0}), "ensures");
  return result;
}

/// Demonstrates nested Option/Result pattern matching with :when guards and a non-negative refinement.
[[nodiscard]] int64_t score_result(Option<Result<int64_t, std::string>> opt) {
  const int64_t result = [&]() -> int64_t {
    const auto xar_m = opt;
    if (const auto* xar_v = std::get_if<None<Result<int64_t, std::string>>>(&xar_m)) {
      (void)xar_v;
      return int64_t{0};
    }
    if (const auto* xar_v = std::get_if<Some<Result<int64_t, std::string>>>(&xar_m)) {
      const auto res = xar_v->val;
      const auto xar_m_2 = res;
      if (const auto* xar_v_2 = al_get_if<Ok>(xar_m_2)) {
        const auto n = xar_v_2->val;
        if ((n > int64_t{10}) && (n <= int64_t{1000000})) {
          return (n * int64_t{2});
        }
      }
      if (const auto* xar_v_2 = al_get_if<Ok>(xar_m_2)) {
        const auto n = xar_v_2->val;
        if (n > int64_t{0}) {
          return n;
        }
      }
      if (const auto* xar_v_2 = al_get_if<Ok>(xar_m_2)) {
        (void)xar_v_2;
        return int64_t{0};
      }
      if (const auto* xar_v_2 = al_get_if<Err>(xar_m_2)) {
        [[maybe_unused]] const auto _msg = xar_v_2->msg;
        return int64_t{0};
      }
      return {};
    }
    return {};
  }();
  al_assert((result >= int64_t{0}), "ensures");
  return result;
}

}  // namespace adt::core

// namespace adt = adt::core  (import adt.core)

/// Non-negative 61-bit integer refinement alias.
using NonNegI64 = int64_t /* refine n: (>= n 0) */;

/// Strictly positive 61-bit integer refinement alias.
using PosI64 = int64_t /* refine n: (> n 0) */;

/// Closed singleton symbol union tagging the outcome of demo.
using PureStatus = AlSym /* 'pure-ok | 'pure-degraded */;

/// Optional integer score returning nil outside the supported tier range.
using OptScore = std::optional<int64_t>;

/// Fixed 2-tuple pairing quotient and remainder scores.
using ScorePair = std::tuple<int64_t, int64_t>;

/// Fixed 6-tuple carrying budget, entry, and ADT scores produced inside the arena pass.
using ArenaReport = std::tuple<int64_t, int64_t, int64_t, int64_t, int64_t, int64_t>;

/// Fixed 4-tuple summarizing arena budget quotient, remainder, entry id, and squared id.
using ArenaStats = std::tuple<int64_t, int64_t, int64_t, int64_t>;

/// Fixed 2-tuple pairing scored Some/Ok and None fallback ADT outcomes.
using AdtStats = std::tuple<int64_t, int64_t>;

/// Fixed 4-tuple summarizing packed i32-vec and u8-vec SIMD dot, sum, and find results.
using SimdStats = std::tuple<int64_t, int64_t, int64_t, int64_t>;

/// Fixed 3-tuple packing magic tag, version number, and payload value.
using HeaderInfo = std::tuple<std::string, int64_t, int64_t>;

/// Top-level result tuple returned by demo combining status, arena, ADT, SIMD, and header summaries.
using DemoResult = std::tuple<AlSym, ArenaStats, AdtStats, SimdStats, HeaderInfo>;

/// Generic polymorphic tuple swap demonstrating explicit function-level type parameters.
template <typename A = AlVal, typename B = AlVal>
[[nodiscard]] std::tuple<B, A> swap(std::tuple<A, B> p) {
  return std::make_tuple(al_at_c<1>(p), al_at_c<0>(p));
}

/// Computes an optional tier bonus returning nil outside the supported 1..100 range.
// local
[[nodiscard]] OptScore lookup_bonus(int64_t tier) {
  if ((tier > int64_t{0}) && (tier <= int64_t{100})) {
    return (tier * int64_t{7});
  } else {
    return std::nullopt;
  }
}

/// Unwraps a nullable score via flow-sensitive narrowing to a guaranteed i64.
[[nodiscard]] int64_t score_or(OptScore opt, int64_t fallback) {
  if (!al_is_null(opt)) {
    return (*opt);
  } else {
    return fallback;
  }
}

/// Accepts any effect-annotated endomorphism and returns its seed value while preserving effect !e.
// effects: !e
template <typename A = AlVal>
[[nodiscard]] A keep_seed([[maybe_unused]] std::type_identity_t<std::function<A(A)>> _f, A x) {
  return x;
}

/// Caps a refined positive integer at 100 while preserving the >= 0 postcondition.
// local
[[nodiscard]] NonNegI64 clamp_pos(PosI64 x) {
  if (x > int64_t{100}) {
    return int64_t{100};
  } else {
    return x;
  }
}

/// Maps a closed PureStatus tag to its status code via exhaustive bare-key case (no catch-all arm).
// local
[[nodiscard]] int64_t status_code(PureStatus st) {
  const auto xar_case_k = st;
  if (al_equal(xar_case_k, al_sym("pure-ok"))) {
    return int64_t{1};
  } else if (al_equal(xar_case_k, al_sym("pure-degraded"))) {
    return int64_t{0};
  } else {
    return {};
  }
}

/// Computes a boxed, clamped, and scored ADT value from a seed integer with verified refinements.
// local
[[nodiscard]] int64_t compute_adt_score(int64_t seed) {
  const auto clamped = al_if((seed > int64_t{0}), [&]() { return clamp_pos(seed); }, [&]() { return int64_t{0}; });
  const auto boxed = adt::core::make_box(clamped);
  return adt::core::score_result(adt::core::Some<adt::core::Result<int64_t, std::string>>{adt::core::Ok<int64_t, std::string>{boxed.val}});
}

/// Unwraps an empty Option against a non-negative fallback with verified refinements.
// local
[[nodiscard]] int64_t compute_adt_none(int64_t fallback) {
  return adt::core::unwrap_or(
    adt::core::None<int64_t>{},
    ((fallback >= int64_t{0}) ? fallback : int64_t{0})
  );
}

/// Increments elements [0, rem) of a linear 4-lane !i32-vec in place with verified bounds and termination.
// local
[[nodiscard]] std::vector<int32_t> /* len=4 */ bump_i32(std::vector<int32_t> /* len=4 */ iv, NonNegI64 rem) {
  // decreases: rem
  if (rem <= int64_t{0}) {
    return iv;
  } else {
    const auto idx = (rem - int64_t{1});
    if ((idx >= int64_t{0}) && (idx < al_len(iv))) {
      const auto cur = al_vec_ref(iv, idx);
      return bump_i32(
        al_vec_set(iv, idx, al_if(((cur >= int64_t{-1000000}) && (cur <= int64_t{1000000})), [&]() { return (cur + int64_t{1}); }, [&]() { return cur; })),
        idx
      );
    } else {
      return iv;
    }
  }
}

/// Polymorphic bounded dot product requiring both packed i32 vectors to share the same static length N.
// local
[[nodiscard]] NonNegI64 dot_i32(std::vector<int32_t> /* len=N */ a, std::vector<int32_t> /* len=N */ b) {
  const auto raw = al_vec_dot(a, b);
  if ((raw >= int64_t{0}) && (raw <= int64_t{1000000})) {
    return raw;
  } else {
    return int64_t{0};
  }
}

/// Allocates a 4-element !i32-vec initialized to 10 and increments every slot in place.
// local
[[nodiscard]] std::vector<int32_t> /* len=4 */ make_bumped_i32() {
  return bump_i32(al_i32_vec_make(int64_t{4}, int64_t{10}), int64_t{4});
}

/// Allocates the 4-lane packed i32 weight vector consumed by the dot product.
// local
[[nodiscard]] std::vector<int32_t> /* len=4 */ make_weights_i32() {
  return al_i32_vec_make(int64_t{4}, int64_t{2});
}

/// Builds the 5-byte u8 tag buffer carrying a marker byte at index 2.
// local
[[nodiscard]] std::vector<uint8_t> /* len=5 */ make_tags_u8() {
  return al_vec_set(al_u8_vec_make(int64_t{5}, int64_t{65}), int64_t{2}, int64_t{73});
}

/// Exercises packed length-indexed !i32-vec and u8-vec SIMD primitives and returns a fixed-arity SimdStats tuple.
// local
[[nodiscard]] SimdStats simd_summary() {
  const auto w0 = make_weights_i32();
  const auto iv1 = make_bumped_i32();
  const auto idot = dot_i32(w0, iv1);
  const auto isum_raw = al_vec_sum(iv1);
  const auto isum = al_if(((isum_raw >= int64_t{0}) && (isum_raw <= int64_t{1000000})), [&]() { return isum_raw; }, [&]() { return int64_t{0}; });
  const auto uv1 = make_tags_u8();
  const auto uidx_raw = al_u8_vec_find(uv1, int64_t{73}, int64_t{0});
  const auto uidx = al_if(((uidx_raw >= int64_t{-1}) && (uidx_raw <= int64_t{1000000})), [&]() { return uidx_raw; }, [&]() { return int64_t{-1}; });
  const auto usum_raw = al_vec_sum(uv1);
  const auto usum = al_if(((usum_raw >= int64_t{0}) && (usum_raw <= int64_t{1000000})), [&]() { return usum_raw; }, [&]() { return int64_t{0}; });
  return std::make_tuple(idot, isum, uidx, usum);
}

/// Packs a fixed-arity heterogeneous header record as (tuple str i64 i64).
// local
[[nodiscard]] HeaderInfo make_header(std::string magic, int64_t ver, int64_t val) {
  return std::make_tuple(magic, ver, val);
}

/// Returns a pure typed closure incrementing bounded integers by 2.
// local
[[nodiscard]] std::function<int64_t(int64_t)> make_stepper() {
  return [=](int64_t n) -> int64_t {
    if ((n >= int64_t{-1000}) && (n <= int64_t{1000})) {
      return (n + int64_t{2});
    } else {
      return int64_t{0};
    }
  };
}

/// Splits a bounded total into quotient and remainder via typed bind over (values ...).
// local
[[nodiscard]] ScorePair split_budget(int64_t total) {
  if ((total >= int64_t{0}) && (total <= int64_t{10000})) {
    const auto q = al_div(total, int64_t{4});
    const auto r = al_mod(total, int64_t{4});
    return std::make_tuple(q, r);
  } else {
    return std::make_tuple(int64_t{0}, int64_t{0});
  }
}

/// Builds a 2-element length-indexed (vec i64 2) holding (id, id^2) for bounded id values.
// local
[[nodiscard]] std::vector<int64_t> /* len=2 */ make_entry(int64_t id) {
  if ((id >= int64_t{0}) && (id <= int64_t{100000})) {
    return std::vector<int64_t> /* len=2 */{id, (id * id)};
  } else {
    return std::vector<int64_t> /* len=2 */{int64_t{0}, int64_t{0}};
  }
}

/// Packs the 6 arena-pass integers into a fixed-arity ArenaReport tuple.
// local
[[nodiscard]] ArenaReport pack_arena_report(int64_t q, int64_t r, int64_t id, int64_t sq, int64_t s_score, int64_t s_none) {
  return std::make_tuple(q, r, id, sq, s_score, s_none);
}

/// Runs the arena-scoped budget split, ADT scoring, and entry lookup, returning an ArenaReport tuple.
// local
[[nodiscard]] ArenaReport run_arena_pass(int64_t seed_val, int64_t fallback) {
  // with-arena
  const auto budget = split_budget(int64_t{170});
  const auto s_score = compute_adt_score(seed_val);
  const auto s_none = compute_adt_none(fallback);
  const auto entry = make_entry(int64_t{42});
  const auto q = al_at_c<0>(budget);
  const auto r = al_at_c<1>(budget);
  const auto id = al_vec_get_or(entry, int64_t{0}, int64_t{0});
  const auto sq = al_vec_get_or(entry, int64_t{1}, int64_t{0});
  return pack_arena_report(q, r, id, sq, s_score, s_none);
}

/// End-to-end pure showcase combining qualified ADTs, strict types, nullable narrowing,
/// heterogeneous tuples, typed bind/lambda, effect polymorphism, arenas, and SIMD vecs.
[[nodiscard]] DemoResult demo() {
  const auto seed_pair = swap(std::make_tuple(int64_t{0}, int64_t{19}));
  [[maybe_unused]] const auto _stepper = make_stepper();
  const auto s0 = al_at_c<0>(seed_pair);
  const auto seed_val = al_if(((s0 > int64_t{0}) && (s0 <= int64_t{1000})), [&]() { return (s0 + int64_t{2}); }, [&]() { return int64_t{1}; });
  const auto fallback = score_or(lookup_bonus(int64_t{1}), int64_t{0});
  const auto arena_res = run_arena_pass(seed_val, fallback);
  const auto simd = simd_summary();
  const auto hdr = make_header("ALIEN", int64_t{2}, al_at_c<2>(arena_res));
  const auto st = ((status_code(al_sym("pure-ok")) == int64_t{1}) ? al_sym("pure-ok") : al_sym("pure-degraded"));
  return std::make_tuple(
    st,
    std::make_tuple(
      al_at_c<0>(arena_res),
      al_at_c<1>(arena_res),
      al_at_c<2>(arena_res),
      al_at_c<3>(arena_res)
    ),
    std::make_tuple(al_at_c<4>(arena_res), al_at_c<5>(arena_res)),
    simd,
    hdr
  );
}


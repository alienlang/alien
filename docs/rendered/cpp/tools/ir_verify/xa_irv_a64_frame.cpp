// [Alien pure view (cpp) | 17 fns, 0 structs | 0 effectful]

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

using AlMap = std::unordered_map<AlVal, AlVal>;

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
template <typename A, typename B> inline auto al_fx_add(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) + static_cast<uint64_t>(static_cast<int64_t>(b)));
  } else { return AlVal(a) + AlVal(b); }
}
template <typename A, typename B> inline auto al_fx_mul(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) * static_cast<uint64_t>(static_cast<int64_t>(b)));
  } else { return AlVal(a) * AlVal(b); }
}
template <typename A, typename B> inline bool al_eq(const A& a, const B& b) {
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
  else if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) return static_cast<int64_t>(a) == static_cast<int64_t>(b);
  else if constexpr (std::is_floating_point_v<DA> && std::is_floating_point_v<DB>) return static_cast<double>(a) == static_cast<double>(b);
  else if constexpr (std::is_convertible_v<DA, std::string_view> && std::is_convertible_v<DB, std::string_view>) return std::string_view(a) == std::string_view(b);
  else if constexpr (std::is_same_v<DA, DB> && requires { a == b; }) return a == b;
  else if constexpr (std::is_same_v<DA, AlVal> || std::is_same_v<DB, AlVal>) return AlVal(a) == AlVal(b);
  else { (void)a; (void)b; return false; }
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
    const double x = static_cast<double>(a), y = static_cast<double>(b);
    return ((x != x) && (y != y)) || x == y;
  } else if constexpr (std::is_convertible_v<DA, std::string_view> && std::is_convertible_v<DB, std::string_view>) {
    return std::string_view(a) == std::string_view(b);
  } else if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) return static_cast<int64_t>(a) == static_cast<int64_t>(b);
  else if constexpr (std::is_same_v<DA, DB> && requires { a == b; }) return a == b;
  else if constexpr (std::is_same_v<DA, AlVal> || std::is_same_v<DB, AlVal>) return AlVal(a) == AlVal(b);
  else { (void)a; (void)b; return false; }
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
template <typename T> inline bool al_is_pair(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (requires { x.head; x.tail; } || requires { x.first; x.second; }) { (void)x; return true; }
  else if constexpr (requires { x.empty(); } && !std::is_same_v<D, std::string>) return !x.empty();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_pair(*x);
  else { (void)x; return false; }
}
template <typename T> inline bool al_is_str(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, const char*> || std::is_same_v<D, std::string_view>) { (void)x; return true; }
  else if constexpr (requires { x.is_str(); }) return x.is_str();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_str(*x);
  else { (void)x; return false; }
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
template <std::size_t I, typename C> inline auto al_at_c(const C& c) {
  using D = std::decay_t<C>;
  if constexpr (requires { std::tuple_size<D>::value; }) {
    if constexpr (I < std::tuple_size_v<D>) return std::get<I>(c);
    else return AlVal{};
  } else { return al_at(c, static_cast<int64_t>(I)); }
}
template <typename C, typename I> inline auto al_nth(const C& c, const I& i) { return al_at(c, i); }
template <typename... Args> inline std::string al_cat(const Args&... args) {
  std::string out;
  (out.append(al_str(args)), ...);
  return out;
}
template <typename M, typename K, typename V> inline auto al_put(const M& m, const K& k, const V& v) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {
    DM r = m; r[static_cast<typename DM::key_type>(k)] = static_cast<typename DM::mapped_type>(v); return r;
  } else if constexpr (std::is_same_v<DM, AlVal>) {
    if (const auto* mp = m.template try_as<std::unordered_map<AlVal, AlVal>>()) return al_put(*mp, k, v);
    return AlMap{{AlVal(k), AlVal(v)}};
  } else if constexpr (requires { m.size(); m[std::size_t{0}]; typename DM::value_type; } && !std::is_same_v<DM, std::string>) {
    DM r = m; const int64_t idx = al_int(k);
    if (idx >= 0 && idx < static_cast<int64_t>(r.size())) r[static_cast<std::size_t>(idx)] = static_cast<typename DM::value_type>(v);
    return r;
  } else { (void)m; (void)k; (void)v; return AlMap{}; }
}
template <typename M, typename K> inline bool al_has(const M& m, const K& k) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; m.find(static_cast<typename DM::key_type>(k)); }) {
    return m.find(static_cast<typename DM::key_type>(k)) != m.end();
  } else if constexpr (std::is_same_v<DM, AlVal>) {
    if (const auto* mp = m.template try_as<std::unordered_map<AlVal, AlVal>>()) return al_has(*mp, k);
    return false;
  } else { (void)m; (void)k; return false; }
}

/// True when GPR `r` (0..30) holds a frame, TC or catch-record pointer of unknown offset (`unk-m`, `ctop-m`, `ccand-m`,
/// `crec-m`).
// local
[[nodiscard]] bool xav_a64_unk_ptr_reg_p(int64_t r, std::vector<AlVal> st) {
  return ((r >= int64_t{0}) &&
    (r < int64_t{31}) &&
    (!(((al_at_c<16>(st) | (al_at_c<17>(st) | (al_at_c<18>(st) | al_at_c<19>(st)))) & xav_bit(r)) == int64_t{0})));
}

/// True when GPR `r` is the TC register x28 or an exact TC pointer (`tc-ptrs`).
// local
[[nodiscard]] bool xav_a64_tc_reg_p(int64_t r, std::vector<AlVal> st) {
  return ((r == int64_t{28}) || al_has(al_at_c<14>(st), r));
}

/// True when register-offset address register `r` points into a frame (sp, x29 or an exact stack pointer) or the thread
/// context (x28 or an exact TC pointer), or is an unknown-offset frame, TC or catch-record pointer: the word such a load
/// reads is unknown, so it may hold a saved frame link or a private TC word.
// local
[[nodiscard]] bool xav_a64_frame_addr_reg_p(int64_t r, std::vector<AlVal> st) {
  return ((r == int64_t{31}) ||
    (r == int64_t{29}) ||
    xav_a64_tc_reg_p(r, st) ||
    al_has(al_at_c<15>(st), r) ||
    xav_a64_unk_ptr_reg_p(r, st));
}

/// True when TC bytes `[lo, hi)` lie inside one plain-data range of the thread context, which never holds an address:
/// the GC counters [144, 176), extra-argc [200, 208), mv-count [216, 224), mv-roots [232, 264), the sandbox mode, fuel
/// and memory budget [320, 344), the capability mask [496, 504), extra-args [512, 8704) and the arena depth
/// [65496, 65504). Every other byte may hold a pointer: the TC base 0, the catch top 208, the multi-value marker 224
/// (the caller's frame pointer), the xa-try / sandbox unwind record [344, 400) (the host x29, sp and catch address),
/// the stack limit 504, the catch-record and arena stacks.
// local
[[nodiscard]] bool xav_a64_tc_plain_span_p(int64_t lo, int64_t hi) {
  return ((lo < hi) &&
    (((lo >= int64_t{144}) && (hi <= int64_t{176})) ||
      ((lo >= int64_t{200}) && (hi <= int64_t{208})) ||
      ((lo >= int64_t{216}) && (hi <= int64_t{224})) ||
      ((lo >= int64_t{232}) && (hi <= int64_t{264})) ||
      ((lo >= int64_t{320}) && (hi <= int64_t{344})) ||
      ((lo >= int64_t{496}) && (hi <= int64_t{504})) ||
      ((lo >= int64_t{512}) && (hi <= int64_t{8704})) ||
      ((lo >= int64_t{65496}) && (hi <= int64_t{65504}))));
}

/// True when immediate-offset load `ins` (GPR or FP/SIMD, single, pair or acquire) through a TC base at exact offset
/// `toff` reads only plain-data TC bytes over its whole width (xav-a64-tc-plain-span-p).
// local
[[nodiscard]] bool xav_a64_tc_plain_load_p(std::vector<AlVal> ins, int64_t toff) {
  const auto lo = al_fx_add(toff, xav_a64_load_off(ins));
  return xav_a64_tc_plain_span_p(lo, al_fx_add(lo, xav_a64_load_width(al_head(ins))));
}

/// Return incoming Tier-2 stack-argument byte count `8 * M-IN` for MIR entry `fent` when `lmod` is present (so
/// `xav-tier2-verify-mod` validates `M-IN` against the bound AIR-L signature and every caller's out-slot stores),
/// or 0 otherwise.
[[nodiscard]] int64_t xav_t2_fn_in_bytes(auto fent, auto lmod) {
  if (al_is_null(lmod) || (!(al_is_pair(fent) && (xav_list_len(fent) == int64_t{7})))) {
    return int64_t{0};
  } else {
    const auto t2 = xav_t2_find_section(al_nth(int64_t{6}, fent));
    if (al_is_pair(t2) &&
      (xav_list_len(t2) == int64_t{7}) &&
      al_truthy(fixnump(al_nth(int64_t{3}, t2))) &&
      (al_nth(int64_t{3}, t2) > int64_t{0}) &&
      (al_nth(int64_t{3}, t2) <= int64_t{4096})) {
      return al_fx_mul(int64_t{8}, al_nth(int64_t{3}, t2));
    } else {
      return int64_t{0};
    }
  }
}

/// Build `fn-name -> t2-in-bytes` map across MIR entries `fents` when `lmod` is present (empty map otherwise).
[[nodiscard]] AlVal xav_t2_in_bytes_map(auto fents, auto lmod, auto acc) {
  if (al_is_null(lmod) || (!al_is_pair(fents))) {
    return acc;
  } else {
    const auto fe = al_head(fents);
    const auto nb = xav_t2_fn_in_bytes(fe, lmod);
    return xav_t2_in_bytes_map(
      al_tail(fents),
      lmod,
      al_if(((nb > int64_t{0}) && al_is_str(al_nth(int64_t{0}, fe))), [&]() { return al_put(acc, al_nth(int64_t{0}, fe), nb); }, [&]() { return acc; })
    );
  }
}

/// Why load `ins` (GPR or FP/SIMD, single, pair, register-offset or acquire) may read an address that no register map
/// follows: 1 a saved frame link (the own saved x29 `[fp, fp+8)` while the frame record is pushed, any word of the
/// caller's frame at or above the entry sp outside the verified `[0, t2-in-b)` Tier-2 incoming stack-argument window,
/// a stale word below sp, where a returned callee's frame record holds this function's x29, any word through x29 of an
/// unframed function, the caller's frame record, or through an unknown-offset frame, TC or catch-record pointer, or a
/// register-offset load with a frame base or index); 2 a private thread-context word (TC bytes outside the plain-data
/// ranges of xav-a64-tc-plain-span-p, such as the multi-value marker [x28 + 224] that holds the caller's frame pointer,
/// or a register-offset load with an x28 or TC pointer base or index); 0 neither.
// local
[[nodiscard]] int64_t xav_a64_link_load_kind(std::vector<AlVal> ins, std::vector<AlVal> st, int64_t t2_in_b) {
  const auto op = al_head(ins);
  const auto w = xav_a64_load_width(op);
  const auto di = xav_a64_dyn_index(ins);
  if (w == int64_t{0}) {
    return int64_t{0};
  } else if (di >= int64_t{0}) {
    const auto b = xav_i2(ins);
    const auto ix = al_if((di < int64_t{31}), [&]() { return di; }, [&]() { return int64_t{-1}; });
    if (xav_a64_tc_reg_p(b, st) || ((ix >= int64_t{0}) && xav_a64_tc_reg_p(ix, st))) {
      return int64_t{2};
    } else if (xav_a64_frame_addr_reg_p(b, st) ||
      ((ix >= int64_t{0}) && xav_a64_frame_addr_reg_p(ix, st))) {
      return int64_t{1};
    } else {
      return int64_t{0};
    }
  } else {
    const auto b = [&]() -> AlVal {
      if (al_eq(op, al_sym("ldp-off")) ||
        al_eq(op, al_sym("ldp-post")) ||
        al_eq(op, al_sym("ldp-d-off")) ||
        al_eq(op, al_sym("ldp-q-off"))) {
        return xav_i3(ins);
      } else {
        return xav_i2(ins);
      }
    }();
    const auto off = xav_a64_load_off(ins);
    const auto [is_stk, boff] = xav_a64_stk_base_off(b, st);
    const auto [is_tc, toff] = xav_a64_tc_base_off(b, al_at_c<14>(st));
    if (al_truthy(is_stk)) {
      const auto lo = al_fx_add(boff, off);
      const auto hi = al_fx_add(lo, w);
      if (((hi > int64_t{0}) && ((lo < int64_t{0}) || (hi > t2_in_b))) ||
        (lo < al_at_c<0>(st)) ||
        (al_truthy(al_at_c<2>(st)) &&
          (lo < al_fx_add(al_at_c<3>(st), int64_t{8})) &&
          (hi > al_at_c<3>(st)))) {
        return int64_t{1};
      } else {
        return int64_t{0};
      }
    } else if (al_truthy(is_tc)) {
      if (xav_a64_tc_plain_load_p(ins, toff)) {
        return int64_t{0};
      } else {
        return int64_t{2};
      }
    } else if ((b == int64_t{29}) || xav_a64_unk_ptr_reg_p(b, st)) {
      return int64_t{1};
    } else {
      return int64_t{0};
    }
  }
}

/// True when load `ins` may read a saved frame link or a private thread-context word (xav-a64-link-load-kind), a stack,
/// frame or TC address that no register map follows.
[[nodiscard]] bool xav_a64_link_load_p(std::vector<AlVal> ins, std::vector<AlVal> st, int64_t t2_in_b) {
  return (!(xav_a64_link_load_kind(ins, st, t2_in_b) == int64_t{0}));
}

/// GPR mask (x0..x28) that the frame-link taint marks as unknown-offset frame pointers after `ins`, or 0: every GPR a
/// load that may read a saved frame link or a private TC word (xav-a64-link-load-p) writes, so the loaded word can be
/// neither written through, stored, moved into an FP/SIMD register nor returned.
[[nodiscard]] int64_t xav_a64_link_taint_mask(std::vector<AlVal> ins, std::vector<AlVal> st, int64_t wmask, int64_t t2_in_b) {
  if ((!((wmask & int64_t{536870911}) == int64_t{0})) && xav_a64_link_load_p(ins, st, t2_in_b)) {
    return (wmask & int64_t{536870911});
  } else {
    return int64_t{0};
  }
}

/// True when `op` loads an FP/SIMD register (single, pair or register-offset).
// local
[[nodiscard]] bool xav_a64_fp_load_op_p(auto op) {
  const auto xar_case_k = op;
  if (al_equal(xar_case_k, al_sym("ldr-d")) || al_equal(xar_case_k, al_sym("ldur-d")) || al_equal(xar_case_k, al_sym("ldr-s")) || al_equal(xar_case_k, al_sym("ldur-s")) || al_equal(xar_case_k, al_sym("ldr-q")) || al_equal(xar_case_k, al_sym("ldur-q")) || al_equal(xar_case_k, al_sym("ldr-rd")) || al_equal(xar_case_k, al_sym("ldr-rs")) || al_equal(xar_case_k, al_sym("ldr-rq")) || al_equal(xar_case_k, al_sym("ldp-d-off")) || al_equal(xar_case_k, al_sym("ldp-q-off"))) {
    return true;
  } else {
    return false;
  }
}

/// Return true when `op` is a D4a privileged AArch64 ISA instruction allowed in non-strict MIR and rejected under `--strict-unpriv`.
[[nodiscard]] bool xav_a64_d4a_priv_op_p(auto op) {
  const auto xar_case_k = op;
  if (al_equal(xar_case_k, al_sym("mrs-sysreg")) || al_equal(xar_case_k, al_sym("msr-sysreg")) || al_equal(xar_case_k, al_sym("hvc")) || al_equal(xar_case_k, al_sym("smc")) || al_equal(xar_case_k, al_sym("wfi")) || al_equal(xar_case_k, al_sym("dc-cvac")) || al_equal(xar_case_k, al_sym("dc-civac")) || al_equal(xar_case_k, al_sym("dc-ivac")) || al_equal(xar_case_k, al_sym("ic-ivau"))) {
    return true;
  } else {
    return false;
  }
}

/// True when 15-bit AArch64 sysreg encoding `enc` is in the 27-entry D4a allowlist with read (`ro` or `rw`) access.
// local
[[nodiscard]] bool xav_a64_sysreg_readable_p(int64_t enc) {
  const auto xar_case_k = enc;
  switch (al_int(xar_case_k)) {
    case int64_t{16389}:
    case int64_t{16432}:
    case int64_t{16944}:
    case int64_t{17984}:
    case int64_t{17986}:
    case int64_t{17987}:
    case int64_t{18011}:
    case int64_t{18016}:
    case int64_t{18018}:
    case int64_t{18019}:
    case int64_t{18020}:
    case int64_t{18021}:
    case int64_t{18022}:
    case int64_t{18023}:
    case int64_t{22816}:
    case int64_t{22817}:
    case int64_t{24320}:
    case int64_t{24322}:
    case int64_t{24344}:
    case int64_t{24345}:
    case int64_t{24346}:
    {
      return true;
    }
    default: {
      return false;
    }
  }
}

/// True when 15-bit AArch64 sysreg encoding `enc` is in the 27-entry D4a allowlist with write (`wo` or `rw`) access.
// local
[[nodiscard]] bool xav_a64_sysreg_writable_p(int64_t enc) {
  const auto xar_case_k = enc;
  switch (al_int(xar_case_k)) {
    case int64_t{16944}:
    case int64_t{17985}:
    case int64_t{17987}:
    case int64_t{18009}:
    case int64_t{18013}:
    case int64_t{18014}:
    case int64_t{18015}:
    case int64_t{18017}:
    case int64_t{18019}:
    case int64_t{18020}:
    case int64_t{18021}:
    case int64_t{18022}:
    case int64_t{18023}:
    case int64_t{24344}:
    case int64_t{24345}:
    case int64_t{24346}:
    {
      return true;
    }
    default: {
      return false;
    }
  }
}

/// Validate operand shape, bounds, sysreg allowlist, read/write direction, and x28 exclusion for a D4a AArch64 op.
[[nodiscard]] std::string xav_a64_chk_d4a_op(std::vector<AlVal> ins, std::string fn_name, int64_t idx) {
  const auto op = al_head(ins);
  const auto n = xav_list_len(ins);
  const auto xar_case_k = op;
  if (al_equal(xar_case_k, al_sym("mrs-sysreg"))) {
    if (!((n == int64_t{3}) &&
      al_truthy(xav_a64_gpr30_p(xav_i1(ins))) &&
      al_truthy(xav_a64_fx_p(xav_i2(ins))) &&
      (xav_i2(ins) >= int64_t{0}) &&
      (xav_i2(ins) <= int64_t{65535}))) {
      return al_cat(fn_name, "@", al_str(idx), ": invalid mrs-sysreg operands");
    } else if (!xav_a64_sysreg_readable_p(xav_i2(ins))) {
      return al_cat(fn_name, "@", al_str(idx), ": disallowed mrs-sysreg encoding: ", al_str(xav_i2(ins)));
    } else {
      return "";
    }
  } else if (al_equal(xar_case_k, al_sym("msr-sysreg"))) {
    if (!((n == int64_t{3}) &&
      al_truthy(xav_a64_reg31_p(xav_i1(ins))) &&
      al_truthy(xav_a64_fx_p(xav_i2(ins))) &&
      (xav_i2(ins) >= int64_t{0}) &&
      (xav_i2(ins) <= int64_t{65535}))) {
      return al_cat(fn_name, "@", al_str(idx), ": invalid msr-sysreg operands");
    } else if (xav_i1(ins) == int64_t{28}) {
      return al_cat(fn_name, "@", al_str(idx), ": forbidden msr-sysreg from x28");
    } else if (!xav_a64_sysreg_writable_p(xav_i2(ins))) {
      return al_cat(fn_name, "@", al_str(idx), ": disallowed msr-sysreg encoding: ", al_str(xav_i2(ins)));
    } else {
      return "";
    }
  } else if (al_equal(xar_case_k, al_sym("hvc")) || al_equal(xar_case_k, al_sym("smc"))) {
    if ((n == int64_t{2}) &&
      al_truthy(xav_a64_fx_p(xav_i1(ins))) &&
      (xav_i1(ins) >= int64_t{0}) &&
      (xav_i1(ins) <= int64_t{65535})) {
      return "";
    } else {
      return al_cat(fn_name, "@", al_str(idx), ": invalid ", al_str(op), " immediate");
    }
  } else if (al_equal(xar_case_k, al_sym("wfi"))) {
    if (n == int64_t{1}) {
      return "";
    } else {
      return al_cat(fn_name, "@", al_str(idx), ": unexpected operand on wfi");
    }
  } else if (al_equal(xar_case_k, al_sym("dc-cvac")) || al_equal(xar_case_k, al_sym("dc-civac")) || al_equal(xar_case_k, al_sym("dc-ivac")) || al_equal(xar_case_k, al_sym("ic-ivau"))) {
    if ((n == int64_t{2}) && al_truthy(xav_a64_gpr30_p(xav_i1(ins)))) {
      return "";
    } else {
      return al_cat(fn_name, "@", al_str(idx), ": invalid ", al_str(op), " register operand");
    }
  } else {
    return al_cat(fn_name, "@", al_str(idx), ": unknown D4a privileged opcode: ", al_str(op));
  }
}

/// Per-instruction policy of the AArch64 step: reject D4a privileged ops under `--strict-unpriv`, refuse any FP/SIMD
/// load that may read a saved frame link or a private TC word, then run `xav-a64-check-inst-policy`. "" or why.
[[nodiscard]] std::string xav_a64_inst_policy_err(std::vector<AlVal> ins, std::vector<AlVal> st, XaiStrSet fn_entries, XaiStrSet local_lbls, bool strict_p, std::string fn_name, int64_t idx, int64_t t2_in_b) {
  const auto k = al_if(xav_a64_fp_load_op_p(al_head(ins)), [&]() { return xav_a64_link_load_kind(ins, st, t2_in_b); }, [&]() { return int64_t{0}; });
  if (strict_p && xav_a64_d4a_priv_op_p(al_head(ins))) {
    return al_cat(fn_name, "@", al_str(idx), ": forbidden privileged/system instruction under --strict-unpriv: ", al_str(al_head(ins)));
  } else if (k == int64_t{1}) {
    return al_cat(fn_name, "@", al_str(idx), ": saved frame link escapes into an FP/SIMD register");
  } else if (k == int64_t{2}) {
    return al_cat(fn_name, "@", al_str(idx), ": private thread-context word escapes into an FP/SIMD register");
  } else {
    return xav_a64_check_inst_policy(ins, st, fn_entries, local_lbls, strict_p, fn_name, idx);
  }
}

/// Result check at a function exit `what`: at `ret` the result x0 may not hold a frame, stack, TC or catch-record pointer,
/// which its caller would take as a plain value and could write through (its own frame record and saved x30 included).
/// Tail branches pass x0..x7 as arguments, which no call checks (no arity is known here), and compiled code leaves dead
/// catch-chain and stack addresses in x1..x17 at its exits. "" or why.
[[nodiscard]] std::string xav_a64_exit_ptr_err(std::vector<AlVal> st, std::string what) {
  if (al_equal(what, "ret") && (!((int64_t{1} & xav_a64_all_ptr_mask(st)) == int64_t{0}))) {
    return al_cat(what, " returns a frame/stack/TC pointer in x0");
  } else {
    return "";
  }
}


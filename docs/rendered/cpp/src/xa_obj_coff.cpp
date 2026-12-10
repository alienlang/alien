// [Alien pure view (cpp) | 48 fns, 0 structs | 2 effectful]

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

struct AlPair {
  AlVal head;
  AlVal tail;
  template <typename A, typename B>
  operator std::pair<A, B>() const { return {static_cast<A>(head), static_cast<B>(tail)}; }
};

using AlMap = std::unordered_map<AlVal, AlVal>;

inline AlSym al_sym(std::string s) { return AlSym{std::move(s)}; }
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
template <typename T> inline bool al_is_vec(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (requires { x.size(); x.data(); } && !std::is_same_v<D, std::string>) { (void)x; return true; }
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_vec(*x);
  else { (void)x; return false; }
}
template <typename T> inline bool al_is_str(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, const char*> || std::is_same_v<D, std::string_view>) { (void)x; return true; }
  else if constexpr (requires { x.is_str(); }) return x.is_str();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_str(*x);
  else { (void)x; return false; }
}
template <typename T> inline bool al_is_int(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) { (void)x; return true; }
  else if constexpr (requires { x.is_int(); }) return x.is_int();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_int(*x);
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
template <typename C1, typename C2> inline auto al_append(C1 a, const C2& b) {
  if constexpr (requires { a.insert(a.end(), b.begin(), b.end()); }) a.insert(a.end(), b.begin(), b.end());
  else { (void)b; }
  return a;
}
template <typename C> inline int64_t al_len(const C& c) {
  using D = std::decay_t<C>;
  if constexpr (requires { c.size(); }) return static_cast<int64_t>(c.size());
  else if constexpr (requires { c.is_str(); requires std::is_same_v<std::decay_t<decltype(c.sv)>, std::string>; }) return c.is_str() ? static_cast<int64_t>(c.sv.size()) : 0;
  else if constexpr (requires { c.has_value(); *c; }) return c.has_value() ? al_len(*c) : int64_t{0};
  else if constexpr (requires { std::tuple_size<D>::value; }) { (void)c; return static_cast<int64_t>(std::tuple_size_v<D>); }
  else if constexpr (std::is_array_v<std::remove_reference_t<C>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<C>>>, char>) return static_cast<int64_t>(std::string_view(c).size());
  else if constexpr (std::is_same_v<D, const char*> || std::is_same_v<D, char*>) return c ? static_cast<int64_t>(std::string_view(c).size()) : 0;
  else { (void)c; return 0; }
}
template <typename... Args> inline std::string al_cat(const Args&... args) {
  std::string out;
  (out.append(al_str(args)), ...);
  return out;
}
template <typename M, typename K> inline auto al_get(const M& m, const K& k) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {
    auto it = m.find(static_cast<typename DM::key_type>(k));
    return it != m.end() ? it->second : typename DM::mapped_type{};
  } else if constexpr (std::is_same_v<DM, AlVal>) {
    if (const auto* mp = m.template try_as<std::unordered_map<AlVal, AlVal>>()) return al_get(*mp, k);
    return AlVal{};
  } else { (void)m; (void)k; return AlVal{}; }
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
template <typename M> inline auto al_map_keys(const M& m) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; }) {
    std::vector<typename DM::key_type> out; out.reserve(m.size());
    for (const auto& kv : m) out.push_back(kv.first);
    return out;
  } else { (void)m; return std::vector<AlVal>{}; }
}
[[noreturn]] inline AlVal al_big_int(const char* s) { throw std::overflow_error(std::string("Alien integer literal ") + s + " exceeds the C++20 view's 64-bit range"); }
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

[[nodiscard]] AlVal xa_obj_coff_push_dw_syms(auto dsecs, auto secn, auto str_rev, auto str_off, auto acc, auto names_rev);
[[nodiscard]] AlVal xa_obj_coff_layout_dw(auto dsecs, auto pos, auto acc);
[[nodiscard]] AlVal xa_obj_coff_push_dw_shdrs(auto names, auto lays, auto acc);
[[nodiscard]] AlVal xa_obj_coff_push_dw_bodies(auto dsecs, auto lays, auto acc);

/// Return byte length of a raw section payload (list of byte ints or binary string).
[[nodiscard]] AlVal xa_obj_coff_payload_len(auto payload) {
  if (al_is_str(payload)) {
    return al_len(payload);
  } else {
    return xa_list_len(payload);
  }
}

/// Record a little-endian 32-bit inline relocation patch into byte patch-map m at offset off.
[[nodiscard]] AlVal xa_obj_coff_patch_u32(auto m, auto off, auto val) {
  const auto u = al_if((val < int64_t{0}), [&]() { return (val + int64_t{4294967296LL}); }, [&]() { return val; });
  const auto m0 = al_put(m, off, (u & int64_t{255}));
  const auto m1 = al_put(m0, al_fx_add(off, int64_t{1}), (al_shr(u, int64_t{8}) & int64_t{255}));
  const auto m2 = al_put(m1, al_fx_add(off, int64_t{2}), (al_shr(u, int64_t{16}) & int64_t{255}));
  return al_put(m2, al_fx_add(off, int64_t{3}), (al_shr(u, int64_t{24}) & int64_t{255}));
}

/// Record a little-endian 64-bit inline relocation patch into byte patch-map m at offset off.
[[nodiscard]] AlVal xa_obj_coff_patch_u64(auto m, auto off, auto val) {
  const auto u = al_if((val < int64_t{0}), [&]() { return (val + al_big_int("18446744073709551616")); }, [&]() { return val; });
  const auto lo = al_mod(u, int64_t{4294967296LL});
  const auto hi = al_mod(al_div((u - lo), int64_t{4294967296LL}), int64_t{4294967296LL});
  const auto m1 = xa_obj_coff_patch_u32(m, off, lo);
  return xa_obj_coff_patch_u32(m1, al_fx_add(off, int64_t{4}), hi);
}

/// Stream list-of-ints payload onto reversed byte accumulator, applying inline patches from patch-m.
[[nodiscard]] AlVal xa_obj_coff_push_list_patched(auto xs, auto i, auto patch_m, auto acc) {
  if (al_is_null(xs)) {
    return acc;
  } else {
    const auto b = al_if(al_has(patch_m, i), [&]() { return al_get(patch_m, i); }, [&]() { return (al_head(xs) & int64_t{255}); });
    return xa_obj_coff_push_list_patched(
      al_tail(xs),
      al_fx_add(i, int64_t{1}),
      patch_m,
      al_cons(b, acc)
    );
  }
}

/// Stream binary string payload onto reversed byte accumulator, applying inline patches from patch-m.
[[nodiscard]] AlVal xa_obj_coff_push_str_patched(auto s, auto i, auto n, auto patch_m, auto acc) {
  if (i >= n) {
    return acc;
  } else {
    const auto b = al_if(al_has(patch_m, i), [&]() { return al_get(patch_m, i); }, [&]() { return al_at(s, i); });
    return xa_obj_coff_push_str_patched(s, al_fx_add(i, int64_t{1}), n, patch_m, al_cons(b, acc));
  }
}

/// Stream section payload (list or string) onto reversed byte accumulator with inline reloc patches applied.
[[nodiscard]] AlVal xa_obj_coff_push_payload_patched(auto payload, auto patch_m, auto acc) {
  if (al_is_str(payload)) {
    return xa_obj_coff_push_str_patched(payload, int64_t{0}, al_len(payload), patch_m, acc);
  } else {
    return xa_obj_coff_push_list_patched(payload, int64_t{0}, patch_m, acc);
  }
}

/// Push an 8-byte NUL-padded ASCII section or short symbol name onto reversed byte accumulator.
[[nodiscard]] AlVal xa_obj_coff_push_name8(auto s, auto acc) {
  const auto n = al_len(s);
  const auto k = al_if((n > int64_t{8}), [&]() { return int64_t{8}; }, [&]() { return n; });
  const auto a1 = xa_obj_elf_push_str_loop(s, int64_t{0}, k, acc);
  return xa_obj_elf_push_zeros(al_fx_sub(int64_t{8}, k), a1);
}

/// Intern symbol name into COFF string table if len > 8, returning (inline-p off str-rev str-off).
[[nodiscard]] AlVal xa_obj_coff_intern_str(auto name, auto str_rev, auto str_off) {
  if (al_len(name) <= int64_t{8}) {
    return al_list(true, int64_t{0}, str_rev, str_off);
  } else {
    const auto n = al_len(name);
    const auto s1 = al_cons(int64_t{0}, xa_obj_elf_push_str_loop(name, int64_t{0}, n, str_rev));
    return al_list(nullptr, str_off, s1, al_fx_add(str_off, al_fx_add(n, int64_t{1})));
  }
}

/// Push one 18-byte COFF symbol table entry onto reversed byte accumulator.
[[nodiscard]] AlVal xa_obj_coff_push_sym(auto name, auto val, auto sec_num, auto sym_type, auto sclass, auto naux, auto str_rev, auto str_off, auto acc) {
  const auto ir = xa_obj_coff_intern_str(name, str_rev, str_off);
  const auto inline_p = al_nth(int64_t{0}, ir);
  const auto soff = al_nth(int64_t{1}, ir);
  const auto nstr_rev = al_nth(int64_t{2}, ir);
  const auto nstr_off = al_nth(int64_t{3}, ir);
  const auto a1 = al_if(al_truthy(inline_p), [&]() { return xa_obj_coff_push_name8(name, acc); }, [&]() { return xa_obj_elf_push_u32(soff, xa_obj_elf_push_u32(int64_t{0}, acc)); });
  const auto a2 = xa_obj_elf_push_u32(val, a1);
  const auto a3 = xa_obj_elf_push_u16((sec_num & int64_t{65535}), a2);
  const auto a4 = xa_obj_elf_push_u16(sym_type, a3);
  const auto a5 = al_cons((naux & int64_t{255}), al_cons((sclass & int64_t{255}), a4));
  return al_list(a5, nstr_rev, nstr_off);
}

/// Push one 18-byte COFF Auxiliary Section Definition record (IMAGE_AUX_SYMBOL_SECTION).
[[nodiscard]] AlVal xa_obj_coff_push_aux_sec(auto sec_len, auto nrelocs, auto sec_num, auto acc) {
  const auto nr16 = al_if((nrelocs >= int64_t{65535}), [&]() { return int64_t{65535}; }, [&]() { return nrelocs; });
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_obj_elf_push_u32(sec_len, _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = xa_obj_elf_push_u16(nr16, _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_obj_elf_push_u16(int64_t{0}, _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = xa_obj_elf_push_u32(int64_t{0}, _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = xa_obj_elf_push_u16(sec_num, _x_th_5);
  return xa_obj_elf_push_zeros(int64_t{4}, _x_th_6);
}

/// Push one 10-byte COFF relocation entry (VirtualAddress:u32, SymbolTableIndex:u32, Type:u16).
[[nodiscard]] AlVal xa_obj_coff_push_reloc(auto vaddr, auto sym_idx, auto rtype, auto acc) {
  return xa_obj_elf_push_u16(
    rtype,
    xa_obj_elf_push_u32(sym_idx, xa_obj_elf_push_u32(vaddr, acc))
  );
}

/// Push a 20-byte COFF File Header (IMAGE_FILE_MACHINE_AMD64 = 0x8664, TimeDateStamp = 0).
[[nodiscard]] AlVal xa_obj_coff_push_fhdr(auto nsec, auto sym_off, auto nsyms, auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_obj_elf_push_u16(int64_t{34404}, _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = xa_obj_elf_push_u16(nsec, _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_obj_elf_push_u32(int64_t{0}, _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = xa_obj_elf_push_u32(sym_off, _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = xa_obj_elf_push_u32(nsyms, _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = xa_obj_elf_push_u16(int64_t{0}, _x_th_6);
  return xa_obj_elf_push_u16(int64_t{0}, _x_th_7);
}

/// Push a 40-byte COFF Section Header, setting IMAGE_SCN_LNK_NRELOC_OVFL when nrelocs >= 65535.
[[nodiscard]] AlVal xa_obj_coff_push_shdr(auto name, auto raw_sz, auto raw_ptr, auto rel_ptr, auto nrelocs, auto chars, auto acc) {
  const auto ovfl_p = (nrelocs >= int64_t{65535});
  const auto nr16 = al_if(al_truthy(ovfl_p), [&]() { return int64_t{65535}; }, [&]() { return nrelocs; });
  const auto ch = al_if(al_truthy(ovfl_p), [&]() { return (chars + int64_t{16777216}); }, [&]() { return chars; });
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_obj_coff_push_name8(name, _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = xa_obj_elf_push_u32(int64_t{0}, _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_obj_elf_push_u32(int64_t{0}, _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = xa_obj_elf_push_u32(raw_sz, _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = xa_obj_elf_push_u32(raw_ptr, _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = xa_obj_elf_push_u32(rel_ptr, _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = xa_obj_elf_push_u32(int64_t{0}, _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = xa_obj_elf_push_u16(nr16, _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = xa_obj_elf_push_u16(int64_t{0}, _x_th_9);
  return xa_obj_elf_push_u32(ch, _x_th_10);
}

/// Return true if ops-asc has any push-nonvol or alloc after a set-fpreg (making FrameRegister unsafe).
[[nodiscard]] AlVal xa_obj_coff_has_post_fp_rsp_p(auto ops, auto seen_fp) {
  if (al_is_null(ops)) {
    return nullptr;
  } else {
    const auto kind = al_nth(int64_t{0}, al_head(ops));
    if (al_eq(kind, al_sym("set-fpreg"))) {
      return xa_obj_coff_has_post_fp_rsp_p(al_tail(ops), true);
    } else if (al_truthy(seen_fp) && (al_eq(kind, al_sym("push-nonvol")) || al_eq(kind, al_sym("alloc")))) {
      return true;
    } else {
      return xa_obj_coff_has_post_fp_rsp_p(al_tail(ops), seen_fp);
    }
  }
}

/// Extract (frame-reg . frame-off) from ops-asc if set-fpreg is unambiguous, else (0 . 0).
[[nodiscard]] AlVal xa_obj_coff_pick_fpreg_loop(auto ops) {
  if (al_is_null(ops)) {
    return al_cons(int64_t{0}, int64_t{0});
  } else {
    const auto op = al_head(ops);
    if (al_eq(al_nth(int64_t{0}, op), al_sym("set-fpreg"))) {
      return al_cons(al_nth(int64_t{2}, op), al_nth(int64_t{3}, op));
    } else {
      return xa_obj_coff_pick_fpreg_loop(al_tail(ops));
    }
  }
}

/// Determine (frame-reg . frame-off) for a function's UNWIND_INFO header.
[[nodiscard]] AlVal xa_obj_coff_pick_fpreg(auto ops_asc) {
  if (al_truthy(xa_obj_coff_has_post_fp_rsp_p(ops_asc, nullptr))) {
    return al_cons(int64_t{0}, int64_t{0});
  } else {
    return xa_obj_coff_pick_fpreg_loop(ops_asc);
  }
}

/// Encode one prologue op into reversed 16-bit UNWIND_CODE slot list (in execution-order slots, to be reversed).
[[nodiscard]] AlVal xa_obj_coff_encode_uop(auto op, auto use_fp_p, auto slots_rev) {
  const auto kind = al_nth(int64_t{0}, op);
  const auto off = (al_nth(int64_t{1}, op) & int64_t{255});
  if (al_eq(kind, al_sym("push-nonvol"))) {
    const auto reg = (al_nth(int64_t{2}, op) & int64_t{15});
    return al_cons((off | al_shl((int64_t{0} | al_shl(reg, int64_t{4})), int64_t{8})), slots_rev);
  } else if (al_eq(kind, al_sym("set-fpreg"))) {
    if (al_truthy(use_fp_p)) {
      return al_cons((off | al_shl(int64_t{3}, int64_t{8})), slots_rev);
    } else {
      return slots_rev;
    }
  } else if (al_eq(kind, al_sym("alloc"))) {
    const auto sz = al_nth(int64_t{2}, op);
    if ((sz >= int64_t{8}) && (sz <= int64_t{128}) && ((sz & int64_t{7}) == int64_t{0})) {
      const auto info = al_fx_sub(al_shr(sz, int64_t{3}), int64_t{1});
      return al_cons((off | al_shl((int64_t{2} | al_shl(info, int64_t{4})), int64_t{8})), slots_rev);
    } else if ((sz > int64_t{128}) && (sz <= int64_t{524280}) && ((sz & int64_t{7}) == int64_t{0})) {
      const auto s0 = (off | al_shl(int64_t{1}, int64_t{8}));
      const auto s1 = al_shr(sz, int64_t{3});
      return al_cons(s1, al_cons(s0, slots_rev));
    } else {
      const auto s0 = (off | al_shl((int64_t{1} | al_shl(int64_t{1}, int64_t{4})), int64_t{8}));
      const auto s1 = (sz & int64_t{65535});
      const auto s2 = (al_shr(sz, int64_t{16}) & int64_t{65535});
      return al_cons(s2, al_cons(s1, al_cons(s0, slots_rev)));
    }
  } else if (al_eq(kind, al_sym("save-xmm128"))) {
    const auto xmm = (al_nth(int64_t{2}, op) & int64_t{15});
    const auto disp = al_nth(int64_t{3}, op);
    const auto scaled = al_shr(disp, int64_t{4});
    if (scaled <= int64_t{65535}) {
      const auto s0 = (off | al_shl((int64_t{8} | al_shl(xmm, int64_t{4})), int64_t{8}));
      return al_cons(scaled, al_cons(s0, slots_rev));
    } else {
      const auto s0 = (off | al_shl((int64_t{9} | al_shl(xmm, int64_t{4})), int64_t{8}));
      const auto s1 = (disp & int64_t{65535});
      const auto s2 = (al_shr(disp, int64_t{16}) & int64_t{65535});
      return al_cons(s2, al_cons(s1, al_cons(s0, slots_rev)));
    }
  } else {
    return slots_rev;
  }
}

/// Encode descending-offset prologue ops into forward list of 16-bit UNWIND_CODE slots.
[[nodiscard]] AlVal xa_obj_coff_encode_uops_loop(auto ops_desc, auto use_fp_p, auto slots_rev) {
  if (al_is_null(ops_desc)) {
    return al_reverse(slots_rev);
  } else {
    return xa_obj_coff_encode_uops_loop(
      al_tail(ops_desc),
      use_fp_p,
      xa_obj_coff_encode_uop(al_head(ops_desc), use_fp_p, slots_rev)
    );
  }
}

/// Push a list of 16-bit UNWIND_CODE slots onto reversed byte accumulator.
[[nodiscard]] AlVal xa_obj_coff_push_u16_list(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return acc;
  } else {
    return xa_obj_coff_push_u16_list(al_tail(xs), xa_obj_elf_push_u16(al_head(xs), acc));
  }
}

/// True when every prologue op of `ops` sits at an offset inside the prolog `[0, pro-sz]` (an UNWIND_CODE offset byte).
[[nodiscard]] AlVal xa_obj_coff_uop_offs_ok_p(auto ops, auto pro_sz) {
  if (al_is_null(ops)) {
    return true;
  } else if (al_truthy([&]() -> AlVal {
    const auto o = al_nth(int64_t{1}, al_head(ops));
    return (al_is_int(o) && (o >= int64_t{0}) && (o <= pro_sz));
  }())) {
    return xa_obj_coff_uop_offs_ok_p(al_tail(ops), pro_sz);
  } else {
    return nullptr;
  }
}

/// Fail closed unless the Win64 unwind entries describe ascending, disjoint, non-empty `.text` ranges whose prolog
/// (size, op offsets and UNWIND_CODE count) fits the one-byte UNWIND_INFO fields; returns t. A corrupt entry would
/// otherwise make the OS unwinder misread every frame of that function.
[[nodiscard]] AlVal xa_obj_coff_check_unwind(auto entries, auto prev_end, auto text_sz) {
  if (al_is_null(entries)) {
    return true;
  } else {
    const auto e = al_head(entries);
    const auto st = al_nth(int64_t{1}, e);
    const auto en = al_nth(int64_t{2}, e);
    const auto pro = al_nth(int64_t{3}, e);
    const auto ops = al_nth(int64_t{4}, e);
    const auto nm = al_str(al_nth(int64_t{0}, e));
    if (!(al_is_int(st) && al_is_int(en) && (st >= prev_end) && (st < en) && (en <= text_sz))) {
      throw std::runtime_error(al_str(al_cat("xa-obj-coff-emit: Win64 unwind range out of order or out of .text bounds: ", nm)));
    } else if (!(al_is_int(pro) &&
      (pro >= int64_t{0}) &&
      (pro <= int64_t{255}) &&
      (pro <= al_fx_sub(en, st)) &&
      al_truthy(xa_obj_coff_uop_offs_ok_p(ops, pro)))) {
      throw std::runtime_error(al_str(al_cat("xa-obj-coff-emit: Win64 unwind prolog exceeds UNWIND_INFO limits: ", nm)));
    } else if (xa_list_len(xa_obj_coff_encode_uops_loop(al_reverse(ops), true, nullptr)) > int64_t{255}) {
      throw std::runtime_error(al_str(al_cat("xa-obj-coff-emit: Win64 unwind code count exceeds 255: ", nm)));
    } else {
      return xa_obj_coff_check_unwind(al_tail(entries), en, text_sz);
    }
  }
}

/// Build .xdata bytes, .pdata bytes, and .pdata relocations from Win64 unwind entries.
/// Section symbol indices: .text = 0, .xdata = 8.
[[nodiscard]] AlVal xa_obj_coff_build_unwind_loop(auto entries, auto xrev, auto xoff, auto prev, auto poff, auto prel_rev) {
  if (al_is_null(entries)) {
    return al_list(al_reverse(xrev), xoff, al_reverse(prev), poff, al_reverse(prel_rev));
  } else {
    const auto ent = al_head(entries);
    const auto fn_start = al_nth(int64_t{1}, ent);
    const auto fn_end = al_nth(int64_t{2}, ent);
    const auto pro_sz = al_nth(int64_t{3}, ent);
    const auto ops_asc = al_nth(int64_t{4}, ent);
    const auto fp_pr = xa_obj_coff_pick_fpreg(ops_asc);
    const auto freg = al_head(fp_pr);
    const auto foff = al_tail(fp_pr);
    const auto use_fp_p = (!(freg == int64_t{0}));
    const auto slots = xa_obj_coff_encode_uops_loop(al_reverse(ops_asc), use_fp_p, nullptr);
    const auto ncodes = xa_list_len(slots);
    const auto odd_p = ((ncodes & int64_t{1}) == int64_t{1});
    const auto uinfo_sz = al_fx_add(int64_t{4}, al_fx_mul(al_if(al_truthy(odd_p), [&]() { return al_fx_add(ncodes, int64_t{1}); }, [&]() { return ncodes; }), int64_t{2}));
    const auto x1 = [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = xrev;
      [[maybe_unused]] const auto _x_th_2 = al_cons(int64_t{1}, _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = al_cons((pro_sz & int64_t{255}), _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = al_cons((ncodes & int64_t{255}), _x_th_3);
      [[maybe_unused]] const auto _x_th_5 = al_cons(((freg & int64_t{15}) | al_shl((foff & int64_t{15}), int64_t{4})), _x_th_4);
      return xa_obj_coff_push_u16_list(slots, _x_th_5);
    }();
    const auto x2 = al_if(al_truthy(odd_p), [&]() { return xa_obj_elf_push_u16(int64_t{0}, x1); }, [&]() { return x1; });
    const auto p1 = [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = prev;
      [[maybe_unused]] const auto _x_th_2 = xa_obj_elf_push_u32(fn_start, _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_obj_elf_push_u32(fn_end, _x_th_2);
      return xa_obj_elf_push_u32(xoff, _x_th_3);
    }();
    [[maybe_unused]] const auto _x_th_1 = prel_rev;
    [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(poff, int64_t{0}, int64_t{3}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_fx_add(poff, int64_t{4}), int64_t{0}, int64_t{3}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(al_list(al_fx_add(poff, int64_t{8}), int64_t{8}, int64_t{3}), _x_th_3);
    return xa_obj_coff_build_unwind_loop(
      al_tail(entries),
      x2,
      al_fx_add(xoff, uinfo_sz),
      p1,
      al_fx_add(poff, int64_t{12}),
      _x_th_4
    );
  }
}

/// Map logical section symbol (text/data/bss) to COFF section number (1=.text, 3=.data, 4=.bss).
[[nodiscard]] AlVal xa_obj_coff_sec_num(auto sec) {
  if (al_eq(sec, al_sym("text")) || al_equal(sec, "text")) {
    return int64_t{1};
  } else if (al_eq(sec, al_sym("data")) || al_equal(sec, "data")) {
    return int64_t{3};
  } else if (al_eq(sec, al_sym("bss")) || al_equal(sec, "bss")) {
    return int64_t{4};
  } else {
    return int64_t{1};
  }
}

/// Map logical section symbol (text/data/bss) to its COFF section symbol table index (0, 4, 6).
[[nodiscard]] AlVal xa_obj_coff_sec_sym_idx(auto sec) {
  if (al_eq(sec, al_sym("text")) || al_equal(sec, "text")) {
    return int64_t{0};
  } else if (al_eq(sec, al_sym("data")) || al_equal(sec, "data")) {
    return int64_t{4};
  } else if (al_eq(sec, al_sym("bss")) || al_equal(sec, "bss")) {
    return int64_t{6};
  } else {
    throw std::runtime_error(al_str(al_cat("xa-obj-coff-emit: unknown section kind: ", al_str(sec))));
  }
}

/// Build a map of symbol-name -> t from global symbol definition records.
[[nodiscard]] AlVal xa_obj_coff_global_set(auto gdefs, auto m) {
  if (al_is_null(gdefs)) {
    return m;
  } else {
    return xa_obj_coff_global_set(al_tail(gdefs), al_put(m, xa_obj_sym_name(al_head(gdefs)), true));
  }
}

/// Index local symbol definitions (name -> (sec-sym-idx . offset)) for resolving internal relocations.
[[nodiscard]] AlVal xa_obj_coff_index_locals(auto locals, auto m) {
  if (al_is_null(locals)) {
    return m;
  } else {
    const auto s = al_head(locals);
    const auto nm = xa_obj_sym_name(s);
    const auto sidx = xa_obj_coff_sec_sym_idx(xa_obj_sym_sec(s));
    const auto off = xa_obj_sym_off(s);
    return xa_obj_coff_index_locals(al_tail(locals), al_put(m, nm, al_cons(sidx, off)));
  }
}

/// Filter local non-dot symbols that are not already in gset.
[[nodiscard]] AlVal xa_obj_coff_filter_locals(auto locals, auto gset, auto acc) {
  if (al_is_null(locals)) {
    return al_reverse(acc);
  } else {
    const auto s = al_head(locals);
    const auto nm = xa_obj_sym_name(s);
    if (al_truthy(xa_obj_dot_lbl_p(nm)) || al_has(gset, nm)) {
      return xa_obj_coff_filter_locals(al_tail(locals), gset, acc);
    } else {
      return xa_obj_coff_filter_locals(al_tail(locals), gset, al_cons(s, acc));
    }
  }
}

/// Emit symbol table entries for a list of defined symbols (locals or globals).
[[nodiscard]] AlVal xa_obj_coff_emit_def_syms(auto syms, auto sclass, auto idx, auto str_rev, auto str_off, auto acc) {
  if (al_is_null(syms)) {
    return al_list(idx, str_rev, str_off, acc);
  } else {
    const auto s = al_head(syms);
    const auto nm = xa_obj_sym_name(s);
    const auto secn = xa_obj_coff_sec_num(xa_obj_sym_sec(s));
    const auto off = xa_obj_sym_off(s);
    const auto kind = xa_obj_sym_kind(s);
    const auto sty = ((al_eq(kind, al_sym("func")) || al_equal(kind, "func")) ? int64_t{32} : int64_t{0});
    const auto r = xa_obj_coff_push_sym(nm, off, secn, sty, sclass, int64_t{0}, str_rev, str_off, acc);
    return xa_obj_coff_emit_def_syms(
      al_tail(syms),
      sclass,
      al_fx_add(idx, int64_t{1}),
      al_nth(int64_t{1}, r),
      al_nth(int64_t{2}, r),
      al_nth(int64_t{0}, r)
    );
  }
}

/// Emit symbol table entries for external undefined symbols and populate ext-idx-m (name -> sym-idx).
[[nodiscard]] AlVal xa_obj_coff_emit_ext_syms(auto exts, auto idx, auto ext_m, auto str_rev, auto str_off, auto acc) {
  if (al_is_null(exts)) {
    return al_list(idx, ext_m, str_rev, str_off, acc);
  } else {
    const auto nm = al_head(exts);
    if (al_has(ext_m, nm)) {
      return xa_obj_coff_emit_ext_syms(al_tail(exts), idx, ext_m, str_rev, str_off, acc);
    } else {
      const auto r = xa_obj_coff_push_sym(
        nm,
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{2},
        int64_t{0},
        str_rev,
        str_off,
        acc
      );
      return xa_obj_coff_emit_ext_syms(
        al_tail(exts),
        al_fx_add(idx, int64_t{1}),
        al_put(ext_m, nm, idx),
        al_nth(int64_t{1}, r),
        al_nth(int64_t{2}, r),
        al_nth(int64_t{0}, r)
      );
    }
  }
}

/// Resolve .text relocations into (relocs . patch-map) for inline COFF REL32* patching.
[[nodiscard]] AlVal xa_obj_coff_proc_trelocs(auto trelocs, auto text_sz, auto local_m, auto ext_m, auto patch_m, auto acc) {
  if (al_is_null(trelocs)) {
    return al_cons(al_reverse(acc), patch_m);
  } else {
    const auto r = al_head(trelocs);
    const auto off = xa_obj_tr_off(r);
    const auto skind = xa_obj_tr_skind(r);
    const auto sname = xa_obj_tr_sname(r);
    const auto addend = xa_obj_tr_addend(r);
    const auto nextoff = xa_obj_tr_nextoff(r);
    const auto delta = al_if((nextoff > off), [&]() { return al_fx_sub(nextoff, off); }, [&]() { return int64_t{4}; });
    const auto trailing = al_fx_sub(delta, int64_t{4});
    if ((off < int64_t{0}) || ((off + int64_t{4}) > text_sz)) {
      throw std::runtime_error(al_str(al_cat("xa-obj-coff-emit: .text reloc offset out of bounds: ", al_str(off))));
    } else if ((trailing < int64_t{0}) || (trailing > int64_t{5})) {
      throw std::runtime_error(al_str(al_cat("xa-obj-coff-emit: unsupported COFF REL32 trailing byte count: ", al_str(trailing))));
    } else {
      const auto rtype = al_fx_add(int64_t{4}, trailing);
      if (al_eq(skind, al_sym("ext")) || al_equal(skind, "ext")) {
        const auto sidx = al_get(ext_m, sname);
        if (al_is_null(sidx)) {
          throw std::runtime_error(al_str(al_cat("xa-obj-coff-emit: undefined external symbol: ", sname)));
        } else {
          const auto pm1 = al_if((!(addend == int64_t{0})), [&]() { return xa_obj_coff_patch_u32(patch_m, off, addend); }, [&]() { return patch_m; });
          return xa_obj_coff_proc_trelocs(
            al_tail(trelocs),
            text_sz,
            local_m,
            ext_m,
            pm1,
            al_cons(al_list(off, sidx, rtype), acc)
          );
        }
      } else {
        const auto hit = al_get(local_m, sname);
        if (al_is_null(hit)) {
          throw std::runtime_error(al_str(al_cat("xa-obj-coff-emit: undefined local symbol: ", sname)));
        } else {
          const auto sidx = al_head(hit);
          const auto inl = (al_tail(hit) + addend);
          const auto pm1 = xa_obj_coff_patch_u32(patch_m, off, inl);
          return xa_obj_coff_proc_trelocs(
            al_tail(trelocs),
            text_sz,
            local_m,
            ext_m,
            pm1,
            al_cons(al_list(off, sidx, rtype), acc)
          );
        }
      }
    }
  }
}

/// Resolve .data 64-bit relocations into (relocs . patch-map) for inline COFF ADDR64 patching.
[[nodiscard]] AlVal xa_obj_coff_proc_drelocs(auto drelocs, auto data_sz, auto local_m, auto ext_m, auto patch_m, auto acc) {
  if (al_is_null(drelocs)) {
    return al_cons(al_reverse(acc), patch_m);
  } else {
    const auto r = al_head(drelocs);
    const auto off = xa_obj_dr_off(r);
    const auto skind = xa_obj_dr_skind(r);
    const auto sname = xa_obj_dr_sname(r);
    const auto addend = xa_obj_dr_addend(r);
    if ((off < int64_t{0}) || ((off + int64_t{8}) > data_sz)) {
      throw std::runtime_error(al_str(al_cat("xa-obj-coff-emit: .data reloc offset out of bounds: ", al_str(off))));
    } else if (al_eq(skind, al_sym("ext")) || al_equal(skind, "ext")) {
      const auto sidx = al_get(ext_m, sname);
      if (al_is_null(sidx)) {
        throw std::runtime_error(al_str(al_cat("xa-obj-coff-emit: undefined external .data symbol: ", sname)));
      } else {
        const auto pm1 = xa_obj_coff_patch_u64(patch_m, off, addend);
        return xa_obj_coff_proc_drelocs(
          al_tail(drelocs),
          data_sz,
          local_m,
          ext_m,
          pm1,
          al_cons(al_list(off, sidx, int64_t{1}), acc)
        );
      }
    } else {
      const auto hit = al_get(local_m, sname);
      if (al_is_null(hit)) {
        throw std::runtime_error(al_str(al_cat("xa-obj-coff-emit: undefined local .data symbol: ", sname)));
      } else {
        const auto sidx = al_head(hit);
        const auto inl = (al_tail(hit) + addend);
        const auto pm1 = xa_obj_coff_patch_u64(patch_m, off, inl);
        return xa_obj_coff_proc_drelocs(
          al_tail(drelocs),
          data_sz,
          local_m,
          ext_m,
          pm1,
          al_cons(al_list(off, sidx, int64_t{1}), acc)
        );
      }
    }
  }
}

/// Emit a COFF relocation table (prepending NRELOC_OVFL sentinel when count >= 65535).
[[nodiscard]] AlVal xa_obj_coff_push_relocs_loop(auto rels, auto acc) {
  if (al_is_null(rels)) {
    return acc;
  } else {
    const auto r = al_head(rels);
    return xa_obj_coff_push_relocs_loop(
      al_tail(rels),
      xa_obj_coff_push_reloc(
        al_nth(int64_t{0}, r),
        al_nth(int64_t{1}, r),
        al_nth(int64_t{2}, r),
        acc
      )
    );
  }
}

/// Emit a full COFF section relocation table with NRELOC_OVFL support.
[[nodiscard]] AlVal xa_obj_coff_push_reloc_tbl(auto rels, auto nrels, auto acc) {
  const auto a1 = al_if((nrels >= int64_t{65535}), [&]() { return xa_obj_coff_push_reloc(al_fx_add(nrels, int64_t{1}), int64_t{0}, int64_t{0}, acc); }, [&]() { return acc; });
  return xa_obj_coff_push_relocs_loop(rels, a1);
}

/// Return total byte size of a COFF relocation table (including optional NRELOC_OVFL sentinel).
[[nodiscard]] AlVal xa_obj_coff_reloc_tbl_sz(auto nrels) {
  if (nrels == int64_t{0}) {
    return int64_t{0};
  } else {
    return al_fx_mul(al_if((nrels >= int64_t{65535}), [&]() { return al_fx_add(nrels, int64_t{1}); }, [&]() { return nrels; }), int64_t{10});
  }
}

/// Emit a complete PE/COFF AMD64 .obj byte list from an already-pruned x86-64 ObjBundle and optional DWARF 4 section
/// list `dsecs`. Keeps `.text`, `.rdata`, `.data`, `.bss`, `.xdata`, and `.pdata` section bytes identical whether
/// `dsecs` is nil or not.
// local
[[nodiscard]] AlVal xa_obj_coff_emit_with_dsecs(auto bundle, auto dsecs) {
  const auto text_payload = xa_obj_b_text(bundle);
  const auto text_sz = xa_obj_coff_payload_len(text_payload);
  const auto data_payload = xa_obj_b_data(bundle);
  const auto data_sz = xa_obj_coff_payload_len(data_payload);
  const auto bss_sz = xa_obj_b_bss(bundle);
  const auto trelocs_in = xa_obj_b_trelocs(bundle);
  const auto drelocs_in = xa_obj_b_drelocs(bundle);
  const auto locals_in = xa_obj_b_locals(bundle);
  const auto globals_in = xa_obj_b_globals(bundle);
  const auto exts_in = xa_obj_b_exts(bundle);
  const auto unw_in = al_if((xa_list_len(bundle) > int64_t{15}), [&]() { return al_nth(int64_t{15}, bundle); }, [&]() { return nullptr; });
  (void)(xa_obj_coff_check_unwind(unw_in, int64_t{0}, text_sz));
  const auto unw_res = xa_obj_coff_build_unwind_loop(unw_in, nullptr, int64_t{0}, nullptr, int64_t{0}, nullptr);
  const auto xdata_bytes = al_nth(int64_t{0}, unw_res);
  const auto xdata_sz = al_nth(int64_t{1}, unw_res);
  const auto pdata_bytes = al_nth(int64_t{2}, unw_res);
  const auto pdata_sz = al_nth(int64_t{3}, unw_res);
  const auto prelocs = al_nth(int64_t{4}, unw_res);
  const auto np_rels = xa_list_len(prelocs);
  const auto ndw = xa_list_len(dsecs);
  const auto nsec = al_fx_add(int64_t{6}, ndw);
  const auto gset = xa_obj_coff_global_set(globals_in, AlMap{});
  const auto local_m = xa_obj_coff_index_locals(locals_in, AlMap{});
  const auto flocals = xa_obj_coff_filter_locals(locals_in, gset, nullptr);
  const auto nt_rels = xa_list_len(trelocs_in);
  const auto nd_rels = xa_list_len(drelocs_in);
  const auto sr0 = xa_obj_coff_push_sym(
    ".text",
    int64_t{0},
    int64_t{1},
    int64_t{0},
    int64_t{3},
    int64_t{1},
    nullptr,
    int64_t{4},
    nullptr
  );
  const auto sa0 = xa_obj_coff_push_aux_sec(text_sz, nt_rels, int64_t{1}, al_nth(int64_t{0}, sr0));
  const auto sr1 = xa_obj_coff_push_sym(
    ".rdata",
    int64_t{0},
    int64_t{2},
    int64_t{0},
    int64_t{3},
    int64_t{1},
    al_nth(int64_t{1}, sr0),
    al_nth(int64_t{2}, sr0),
    sa0
  );
  const auto sa1 = xa_obj_coff_push_aux_sec(int64_t{0}, int64_t{0}, int64_t{2}, al_nth(int64_t{0}, sr1));
  const auto sr2 = xa_obj_coff_push_sym(
    ".data",
    int64_t{0},
    int64_t{3},
    int64_t{0},
    int64_t{3},
    int64_t{1},
    al_nth(int64_t{1}, sr1),
    al_nth(int64_t{2}, sr1),
    sa1
  );
  const auto sa2 = xa_obj_coff_push_aux_sec(data_sz, nd_rels, int64_t{3}, al_nth(int64_t{0}, sr2));
  const auto sr3 = xa_obj_coff_push_sym(
    ".bss",
    int64_t{0},
    int64_t{4},
    int64_t{0},
    int64_t{3},
    int64_t{1},
    al_nth(int64_t{1}, sr2),
    al_nth(int64_t{2}, sr2),
    sa2
  );
  const auto sa3 = xa_obj_coff_push_aux_sec(bss_sz, int64_t{0}, int64_t{4}, al_nth(int64_t{0}, sr3));
  const auto sr4 = xa_obj_coff_push_sym(
    ".xdata",
    int64_t{0},
    int64_t{5},
    int64_t{0},
    int64_t{3},
    int64_t{1},
    al_nth(int64_t{1}, sr3),
    al_nth(int64_t{2}, sr3),
    sa3
  );
  const auto sa4 = xa_obj_coff_push_aux_sec(xdata_sz, int64_t{0}, int64_t{5}, al_nth(int64_t{0}, sr4));
  const auto sr5 = xa_obj_coff_push_sym(
    ".pdata",
    int64_t{0},
    int64_t{6},
    int64_t{0},
    int64_t{3},
    int64_t{1},
    al_nth(int64_t{1}, sr4),
    al_nth(int64_t{2}, sr4),
    sa4
  );
  const auto sa5 = xa_obj_coff_push_aux_sec(pdata_sz, np_rels, int64_t{6}, al_nth(int64_t{0}, sr5));
  const auto sdw = xa_obj_coff_push_dw_syms(
    dsecs,
    int64_t{7},
    al_nth(int64_t{1}, sr5),
    al_nth(int64_t{2}, sr5),
    sa5,
    nullptr
  );
  const auto dw_shnames = al_nth(int64_t{3}, sdw);
  const auto srf = xa_obj_coff_push_sym(
    "@feat.00",
    int64_t{0},
    int64_t{-1},
    int64_t{0},
    int64_t{3},
    int64_t{0},
    al_nth(int64_t{0}, sdw),
    al_nth(int64_t{1}, sdw),
    al_nth(int64_t{2}, sdw)
  );
  const auto sl = xa_obj_coff_emit_def_syms(
    flocals,
    int64_t{3},
    al_fx_add(int64_t{13}, al_fx_mul(int64_t{2}, ndw)),
    al_nth(int64_t{1}, srf),
    al_nth(int64_t{2}, srf),
    al_nth(int64_t{0}, srf)
  );
  const auto sg = xa_obj_coff_emit_def_syms(
    globals_in,
    int64_t{2},
    al_nth(int64_t{0}, sl),
    al_nth(int64_t{1}, sl),
    al_nth(int64_t{2}, sl),
    al_nth(int64_t{3}, sl)
  );
  const auto se = xa_obj_coff_emit_ext_syms(
    exts_in,
    al_nth(int64_t{0}, sg),
    AlMap{},
    al_nth(int64_t{1}, sg),
    al_nth(int64_t{2}, sg),
    al_nth(int64_t{3}, sg)
  );
  const auto nsyms = al_nth(int64_t{0}, se);
  const auto ext_m = al_nth(int64_t{1}, se);
  const auto str_rev = al_nth(int64_t{2}, se);
  const auto str_sz = al_nth(int64_t{3}, se);
  const auto sym_bytes = al_reverse(al_nth(int64_t{4}, se));
  const auto tr_pair = xa_obj_coff_proc_trelocs(trelocs_in, text_sz, local_m, ext_m, AlMap{}, nullptr);
  const auto trelocs = al_head(tr_pair);
  const auto tpatch_m = al_tail(tr_pair);
  const auto dr_pair = xa_obj_coff_proc_drelocs(drelocs_in, data_sz, local_m, ext_m, AlMap{}, nullptr);
  const auto drelocs = al_head(dr_pair);
  const auto dpatch_m = al_tail(dr_pair);
  const auto hdr_end = al_fx_add(int64_t{20}, al_fx_mul(nsec, int64_t{40}));
  const auto text_ptr = al_if((text_sz > int64_t{0}), [&]() { return hdr_end; }, [&]() { return int64_t{0}; });
  const auto after_text = al_fx_add(hdr_end, text_sz);
  const auto trel_ptr = al_if((nt_rels > int64_t{0}), [&]() { return after_text; }, [&]() { return int64_t{0}; });
  const auto after_trel = al_fx_add(after_text, xa_obj_coff_reloc_tbl_sz(nt_rels));
  const auto data_off = xa_obj_elf_align(after_trel, int64_t{4});
  const auto pad_data = al_fx_sub(data_off, after_trel);
  const auto data_ptr = al_if((data_sz > int64_t{0}), [&]() { return data_off; }, [&]() { return int64_t{0}; });
  const auto after_data = al_fx_add(data_off, data_sz);
  const auto drel_ptr = al_if((nd_rels > int64_t{0}), [&]() { return after_data; }, [&]() { return int64_t{0}; });
  const auto after_drel = al_fx_add(after_data, xa_obj_coff_reloc_tbl_sz(nd_rels));
  const auto xdata_off = xa_obj_elf_align(after_drel, int64_t{4});
  const auto pad_xdata = al_fx_sub(xdata_off, after_drel);
  const auto xdata_ptr = al_if((xdata_sz > int64_t{0}), [&]() { return xdata_off; }, [&]() { return int64_t{0}; });
  const auto after_xdata = al_fx_add(xdata_off, xdata_sz);
  const auto pdata_off = xa_obj_elf_align(after_xdata, int64_t{4});
  const auto pad_pdata = al_fx_sub(pdata_off, after_xdata);
  const auto pdata_ptr = al_if((pdata_sz > int64_t{0}), [&]() { return pdata_off; }, [&]() { return int64_t{0}; });
  const auto after_pdata = al_fx_add(pdata_off, pdata_sz);
  const auto prel_ptr = al_if((np_rels > int64_t{0}), [&]() { return after_pdata; }, [&]() { return int64_t{0}; });
  const auto after_prel = al_fx_add(after_pdata, xa_obj_coff_reloc_tbl_sz(np_rels));
  const auto dw_lay_res = xa_obj_coff_layout_dw(dsecs, after_prel, nullptr);
  const auto sym_ptr = al_head(dw_lay_res);
  const auto dw_lays = al_tail(dw_lay_res);
  const auto out_rev = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = nullptr;
    [[maybe_unused]] const auto _x_th_2 = xa_obj_coff_push_fhdr(nsec, sym_ptr, nsyms, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_obj_coff_push_shdr(
      ".text",
      text_sz,
      text_ptr,
      trel_ptr,
      nt_rels,
      int64_t{1615855648},
      _x_th_2
    );
    [[maybe_unused]] const auto _x_th_4 = xa_obj_coff_push_shdr(
      ".rdata",
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{1077936192},
      _x_th_3
    );
    [[maybe_unused]] const auto _x_th_5 = xa_obj_coff_push_shdr(
      ".data",
      data_sz,
      data_ptr,
      drel_ptr,
      nd_rels,
      int64_t{3226468416LL},
      _x_th_4
    );
    [[maybe_unused]] const auto _x_th_6 = xa_obj_coff_push_shdr(
      ".bss",
      bss_sz,
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{3226468480LL},
      _x_th_5
    );
    [[maybe_unused]] const auto _x_th_7 = xa_obj_coff_push_shdr(
      ".xdata",
      xdata_sz,
      xdata_ptr,
      int64_t{0},
      int64_t{0},
      int64_t{1076887616},
      _x_th_6
    );
    [[maybe_unused]] const auto _x_th_8 = xa_obj_coff_push_shdr(
      ".pdata",
      pdata_sz,
      pdata_ptr,
      prel_ptr,
      np_rels,
      int64_t{1076887616},
      _x_th_7
    );
    [[maybe_unused]] const auto _x_th_9 = xa_obj_coff_push_dw_shdrs(dw_shnames, dw_lays, _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = xa_obj_coff_push_payload_patched(text_payload, tpatch_m, _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = xa_obj_coff_push_reloc_tbl(trelocs, nt_rels, _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = xa_obj_elf_push_zeros(pad_data, _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = xa_obj_coff_push_payload_patched(data_payload, dpatch_m, _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = xa_obj_coff_push_reloc_tbl(drelocs, nd_rels, _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = xa_obj_elf_push_zeros(pad_xdata, _x_th_14);
    [[maybe_unused]] const auto _x_th_16 = xa_obj_elf_push_bytes_list(xdata_bytes, _x_th_15);
    [[maybe_unused]] const auto _x_th_17 = xa_obj_elf_push_zeros(pad_pdata, _x_th_16);
    [[maybe_unused]] const auto _x_th_18 = xa_obj_elf_push_bytes_list(pdata_bytes, _x_th_17);
    [[maybe_unused]] const auto _x_th_19 = xa_obj_coff_push_reloc_tbl(prelocs, np_rels, _x_th_18);
    [[maybe_unused]] const auto _x_th_20 = xa_obj_coff_push_dw_bodies(dsecs, dw_lays, _x_th_19);
    [[maybe_unused]] const auto _x_th_21 = xa_obj_elf_push_bytes_list(sym_bytes, _x_th_20);
    [[maybe_unused]] const auto _x_th_22 = xa_obj_elf_push_u32(str_sz, _x_th_21);
    return xa_obj_elf_push_bytes_list(al_reverse(str_rev), _x_th_22);
  }();
  return al_reverse(out_rev);
}

/// Emit a complete PE/COFF AMD64 .obj byte list from an x86-64 ObjBundle (with optional 16th unwind field).
[[nodiscard]] AlVal xa_obj_coff_emit(auto bundle0) {
  return xa_obj_coff_emit_with_dsecs(xa_obj_prune_bss_bundle(bundle0), nullptr);
}

/// Win64-safe `xa_qs_chk` / `xa_qs_slow` / `xa_qs_fix` routines (forward IR): pure user-space x86-64 with
/// `lock cmpxchg` + `pause` spinwait, zero `gs:` TLS accesses, zero Linux syscalls, preserving RFLAGS and every
/// register. Both `xa_qs_chk` and `xa_qs_slow` open with `push rbp; mov rbp, rsp` (which leaves RFLAGS untouched)
/// so the SEH unwind collector emits exact `SET_FPREG` + `PUSH_NONVOL` records; `xa_qs_fix` is a frameless leaf.
[[nodiscard]] AlVal xa_obj_coff_qs_routines_ir() {
  const auto pushfq = al_bytes_byte(int64_t{156});
  const auto popfq = al_bytes_byte(int64_t{157});
  const auto a0 = xa_asm(
    nullptr,
    label("xa_qs_chk"),
    push(int64_t{5}),
    mov_rr(int64_t{5}, int64_t{4}),
    ascii(pushfq),
    push(int64_t{0}),
    mov_rrip(int64_t{0}, "xa_qs_state"),
    test_rr(int64_t{0}, int64_t{0}),
    jcc("e", ".Lxa_qs_call_slow"),
    label(".Lxa_qs_ret"),
    pop(int64_t{0}),
    ascii(popfq),
    pop(int64_t{5}),
    ret(),
    label(".Lxa_qs_call_slow"),
    call("xa_qs_slow"),
    jmp(".Lxa_qs_ret"),
    label("xa_qs_slow"),
    push(int64_t{5}),
    mov_rr(int64_t{5}, int64_t{4}),
    push(int64_t{3}),
    push(int64_t{6}),
    push(int64_t{7}),
    push(int64_t{1}),
    push(int64_t{2}),
    push(int64_t{8}),
    push(int64_t{9}),
    push(int64_t{10}),
    push(int64_t{11}),
    lea_rip(int64_t{3}, "xa_qs_state"),
    label(".Lxa_qs_retry"),
    mov_rm(int64_t{0}, int64_t{3}, int64_t{0}),
    test_rr(int64_t{0}, int64_t{0}),
    jcc("ne", ".Lxa_qs_out"),
    mov_ri(int64_t{0}, int64_t{0}),
    mov_ri(int64_t{1}, int64_t{1}),
    lock_cmpxchg_mr(int64_t{3}, int64_t{8}, int64_t{1}),
    jcc("ne", ".Lxa_qs_spin"),
    mov_rm(int64_t{0}, int64_t{3}, int64_t{0}),
    test_rr(int64_t{0}, int64_t{0}),
    jcc("ne", ".Lxa_qs_unlock"),
    call("xa_qs_fix"),
    mov_ri(int64_t{0}, int64_t{1}),
    mov_mr(int64_t{3}, int64_t{0}, int64_t{0}),
    label(".Lxa_qs_unlock"),
    mov_ri(int64_t{0}, int64_t{0}),
    mov_mr(int64_t{3}, int64_t{8}, int64_t{0}),
    jmp(".Lxa_qs_out"),
    label(".Lxa_qs_spin"),
    pause(),
    jmp(".Lxa_qs_retry"),
    label(".Lxa_qs_out"),
    pop(int64_t{11}),
    pop(int64_t{10}),
    pop(int64_t{9}),
    pop(int64_t{8}),
    pop(int64_t{2}),
    pop(int64_t{1}),
    pop(int64_t{7}),
    pop(int64_t{6}),
    pop(int64_t{3}),
    pop(int64_t{5}),
    ret()
  );
  return xa_qs_fix_ir(a0);
}

/// Emit Win64 `xa_init_program` plus lazy 8B/cell global-DAG static quote data (`xqp_all`, `.bss` `xa_qs_cells`)
/// and `xa_qs_chk`/`xa_qs_slow`/`xa_qs_fix`, returning `(modf init-ir qs-data)` (zero overhead when no static quotes).
[[nodiscard]] AlVal xa_obj_coff_init_program_ir_qs(auto cmod, auto top_fn, auto tc_r15_p) {
  const auto qmod0 = xa_cmod_upd(cmod, al_sym(":code"), nullptr, al_sym(":cold"), nullptr);
  const auto sq = al_if(al_truthy(xa_cmod_sandbox_p(qmod0)), [&]() { return nullptr; }, [&]() { return xa_qs_static_quos(al_reverse(xa_cmod_xcmquos(qmod0)), nullptr); });
  if (al_is_null(sq)) {
    const auto ipr = xa_obj_x64_init_program_ir_opts(cmod, top_fn, tc_r15_p);
    return al_list(al_head(ipr), al_tail(ipr), nullptr);
  } else {
    const auto st0 = std::vector<AlVal>{
      qmod0,
      AlMap{},
      nullptr,
      int64_t{0},
      AlMap{},
      nullptr,
      int64_t{0},
      AlMap{},
      AlMap{},
      nullptr,
      int64_t{0},
    };
    const auto ir = xa_qs_images_loop(sq, nullptr, st0);
    const auto st1 = al_at_c<1>(ir);
    const auto qmod1 = al_at_c<0>(st1);
    const auto ncells = al_at_c<10>(st1);
    const auto eager = xa_qs_eager_quos(
      al_reverse(xa_cmod_xcmquos(qmod1)),
      xa_qs_qid_set(sq, AlMap{}),
      nullptr
    );
    const auto ipr = xa_obj_x64_init_program_ir_for(qmod1, eager, top_fn, tc_r15_p);
    const auto packed = al_bytes_concat(al_reverse(al_at_c<9>(st1)));
    const auto qsd = xa_qs_data(
      al_at_c<0>(ir),
      al_at_c<5>(st1),
      al_reverse(al_at_c<2>(st1)),
      packed,
      ncells,
      qmod1
    );
    return al_list(al_head(ipr), xa_append_fast(al_tail(ipr), xa_obj_coff_qs_routines_ir()), qsd);
  }
}

/// Convert a section payload (binary string or list of byte ints) to a binary string.
// local
[[nodiscard]] AlVal xa_obj_coff_as_str(auto payload) {
  if (al_is_str(payload)) {
    return payload;
  } else {
    return xa_dwc_bytes(al_reverse(payload));
  }
}

/// Map logical DWARF relocation target symbol to its COFF section symbol table index (sections 7..14 = syms 12..26).
// local
[[nodiscard]] AlVal xa_obj_coff_dw_target_sym(auto k) {
  if (al_eq(k, al_sym("text"))) {
    return int64_t{0};
  } else if (al_eq(k, al_sym("abbrev"))) {
    return int64_t{12};
  } else if (al_eq(k, al_sym("info"))) {
    return int64_t{14};
  } else if (al_eq(k, al_sym("line"))) {
    return int64_t{16};
  } else if (al_eq(k, al_sym("ranges"))) {
    return int64_t{18};
  } else if (al_eq(k, al_sym("frame"))) {
    return int64_t{22};
  } else if (al_eq(k, al_sym("loc"))) {
    return int64_t{24};
  } else if (al_eq(k, al_sym("str"))) {
    return int64_t{26};
  } else {
    throw std::runtime_error(al_str(al_cat("xa-obj-coff-emit-dbg: unknown DWARF reloc target: ", al_str(k))));
  }
}

/// Convert DWARF relocs `(off ty tgt addend)` into `(coff-rels . patch-map)` using ADDR64 (1) and SECREL (11),
/// failing closed if a relocation type is unknown or its patched bytes fall outside `[0, sec-sz]`.
// local
[[nodiscard]] AlVal xa_obj_coff_proc_dw_rels(auto rels, auto sec_sz, auto patch_m, auto acc) {
  if (al_is_null(rels)) {
    return al_cons(al_reverse(acc), patch_m);
  } else {
    const auto r = al_head(rels);
    const auto off = al_nth(int64_t{0}, r);
    const auto ty = al_nth(int64_t{1}, r);
    const auto sidx = xa_obj_coff_dw_target_sym(al_nth(int64_t{2}, r));
    const auto add = al_nth(int64_t{3}, r);
    const auto w = [&]() -> AlVal {
      if (ty == int64_t{1}) {
        return int64_t{8};
      } else if (ty == int64_t{10}) {
        return int64_t{4};
      } else {
        throw std::runtime_error(al_str(al_cat("xa-obj-coff-emit-dbg: unsupported DWARF reloc type: ", al_str(ty))));
      }
    }();
    [[maybe_unused]] const auto _bchk = [&]() -> AlVal {
      if (al_is_int(off) && (off >= int64_t{0}) && (off <= al_fx_sub(sec_sz, w))) {
        return true;
      } else {
        throw std::runtime_error(al_str(al_cat("xa-obj-coff-emit-dbg: DWARF reloc offset out of bounds: ", al_str(off))));
      }
    }();
    const auto rtype = ((ty == int64_t{1}) ? int64_t{1} : int64_t{11});
    const auto pm1 = al_if((ty == int64_t{1}), [&]() { return xa_obj_coff_patch_u64(patch_m, off, add); }, [&]() { return xa_obj_coff_patch_u32(patch_m, off, add); });
    return xa_obj_coff_proc_dw_rels(
      al_tail(rels),
      sec_sz,
      pm1,
      al_cons(al_list(off, sidx, rtype), acc)
    );
  }
}

/// Public entry point for validating and lowering DWARF relocations `(off ty tgt addend)` against section size `sec-sz`.
[[nodiscard]] AlVal xa_obj_coff_dw_rels_check(auto rels, auto sec_sz) {
  return xa_obj_coff_proc_dw_rels(rels, sec_sz, AlMap{}, nullptr);
}

/// Build all 8 DWARF 4 section records for Win64 COFF from assembled `.text`/`.data`, ObjBundle symbols, `-g` spec
/// and optional `extra` (`#(xdbg-tbl dctx funs ftypes)` for locals, statement lines, inlined frames and structs).
/// Returns a list of 8 records `(name payload patch-map relocs align-chars)` for `.debug_abbrev`..`.debug_str`.
// local
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xa_obj_coff_build_dwarf(auto text_s, auto data_s, auto locals, auto globals, auto dbg, auto extra) {
  const auto bs = xa_dwo_m_bundle_syms(al_append(locals, globals), data_s, AlMap{}, AlMap{}, nullptr);
  const auto lmap = al_at_c<0>(bs);
  const auto usrcs = al_nth(int64_t{1}, dbg);
  const auto rsrcs = al_nth(int64_t{2}, dbg);
  const auto sc = xa_dw_scan_sources(usrcs);
  const auto ctx = std::vector<AlVal>{
    lmap,
    al_at_c<1>(bs),
    xa_dw_lam_owners(al_at_c<2>(bs), AlMap{}),
    al_at_c<0>(sc),
    al_at_c<1>(sc),
    xa_dw_scan_rt_sources(rsrcs, int64_t{1}, AlMap{}, nullptr),
    al_fx_add(al_len(rsrcs), int64_t{1}),
  };
  const auto fs = xa_dw_fill_lines(
    xa_dw_fn_records(xa_dwc_isort(al_map_keys(lmap)), al_len(text_s), ctx, nullptr),
    al_at_c<2>(sc)
  );
  const auto ufs = xa_dw_filter_user(fs, true, nullptr);
  const auto rfs = xa_dw_filter_user(fs, nullptr, nullptr);
  const auto disp = xa_dw_display(dbg);
  const auto ex = xa_dwo_build_extra(ufs, text_s, sc, extra, nullptr, nullptr, xa_dw_scan_structs(usrcs));
  const auto uss = al_head(ex);
  const auto uext = al_tail(ex);
  const auto loc_s = al_if(al_is_vec(uext), [&]() { return al_at_c<4>(uext); }, [&]() { return ""; });
  const auto l1 = xa_dwo_line(ufs, al_at_c<1>(disp), uss, int64_t{0});
  const auto l1b = xa_dwo_bytes(l1);
  const auto l2 = xa_dwo_line(
    rfs,
    al_append(al_at_c<3>(disp), al_list("<alien-runtime>")),
    nullptr,
    al_len(l1b)
  );
  const auto line_s = al_cat(l1b, xa_dwo_bytes(l2));
  const auto rg1 = xa_dw_ranges(xa_dwo_rel_runs(ufs), nullptr);
  const auto rg_s = al_cat(rg1, xa_dw_ranges(xa_dwo_rel_runs(rfs), nullptr));
  const auto i1 = xa_dwo_cu_info(
    ufs,
    al_if(al_is_null(al_at_c<1>(disp)), [&]() { return "<unknown>"; }, [&]() { return al_head(al_at_c<1>(disp)); }),
    al_at_c<0>(disp),
    int64_t{0},
    int64_t{0},
    int64_t{0},
    uext,
    xa_dw_strtab_new()
  );
  const auto i1b = al_at_c<0>(i1);
  const auto i2 = xa_dwo_cu_info(
    rfs,
    "<alien-runtime>",
    al_at_c<2>(disp),
    al_len(rg1),
    al_len(l1b),
    al_len(i1b),
    nullptr,
    al_at_c<1>(i1)
  );
  const auto info_s = al_cat(i1b, al_at_c<0>(i2));
  const auto str_s = xa_dw_strtab_bytes(al_at_c<1>(i2));
  const auto a1 = xa_dwo_aranges(xa_dw_runs(ufs, int64_t{0}, nullptr, nullptr), int64_t{0}, int64_t{0});
  const auto a1b = xa_dwo_bytes(a1);
  const auto a2 = xa_dwo_aranges(xa_dw_runs(rfs, int64_t{0}, nullptr, nullptr), al_len(i1b), al_len(a1b));
  const auto ar_s = al_cat(a1b, xa_dwo_bytes(a2));
  const auto fr = xa_dwc_debug_frame(
    text_s,
    int64_t{0},
    xa_dw_cfi_funcs(fs, int64_t{0}, nullptr),
    nullptr
  );
  const auto fr_s = al_at_c<0>(fr);
  const auto ir = xa_obj_coff_proc_dw_rels(
    al_append(al_at_c<2>(i1), al_at_c<2>(i2)),
    al_len(info_s),
    AlMap{},
    nullptr
  );
  const auto lr = xa_obj_coff_proc_dw_rels(
    al_append(al_tail(l1), al_tail(l2)),
    al_len(line_s),
    AlMap{},
    nullptr
  );
  const auto ar = xa_obj_coff_proc_dw_rels(
    al_append(al_tail(a1), al_tail(a2)),
    al_len(ar_s),
    AlMap{},
    nullptr
  );
  const auto frr = xa_obj_coff_proc_dw_rels(
    xa_dwo_frame_rel(al_at_c<3>(fr), nullptr),
    al_len(fr_s),
    AlMap{},
    nullptr
  );
  const auto c1 = int64_t{1108344896};
  const auto c8 = int64_t{1111490624};
  return al_list(
    al_list(".debug_abbrev", xa_dw_abbrev(), AlMap{}, nullptr, c1),
    al_list(".debug_info", info_s, al_tail(ir), al_head(ir), c1),
    al_list(".debug_line", line_s, al_tail(lr), al_head(lr), c1),
    al_list(".debug_ranges", rg_s, AlMap{}, nullptr, c1),
    al_list(".debug_aranges", ar_s, al_tail(ar), al_head(ar), c1),
    al_list(".debug_frame", fr_s, al_tail(frr), al_head(frr), c8),
    al_list(".debug_loc", loc_s, AlMap{}, nullptr, c1),
    al_list(".debug_str", str_s, AlMap{}, nullptr, c1)
  );
}

/// Emit COFF section + aux symbol entries for DWARF sections `dsecs` from section number `secn`, returning
/// `(str-rev str-off acc shdr-names)` with inline names for <= 8 bytes or `"/<str-table-offset>"` for > 8 bytes.
// local
[[nodiscard]] AlVal xa_obj_coff_push_dw_syms(auto dsecs, auto secn, auto str_rev, auto str_off, auto acc, auto names_rev) {
  if (al_is_null(dsecs)) {
    return al_list(str_rev, str_off, acc, al_reverse(names_rev));
  } else {
    const auto ds = al_head(dsecs);
    const auto nm = al_nth(int64_t{0}, ds);
    const auto sz = al_len(al_nth(int64_t{1}, ds));
    const auto nr = xa_list_len(al_nth(int64_t{3}, ds));
    const auto shname = al_if((al_len(nm) <= int64_t{8}), [&]() { return nm; }, [&]() { return al_cat("/", al_str(str_off)); });
    [[maybe_unused]] const auto _nchk = [&]() -> AlVal {
      if (al_len(shname) <= int64_t{8}) {
        return true;
      } else {
        throw std::runtime_error(al_str(al_cat("xa-obj-coff-emit-dbg: COFF /offset section name exceeds 8 bytes: ", shname)));
      }
    }();
    const auto sr = xa_obj_coff_push_sym(
      nm,
      int64_t{0},
      secn,
      int64_t{0},
      int64_t{3},
      int64_t{1},
      str_rev,
      str_off,
      acc
    );
    const auto sa = xa_obj_coff_push_aux_sec(sz, nr, secn, al_nth(int64_t{0}, sr));
    return xa_obj_coff_push_dw_syms(
      al_tail(dsecs),
      al_fx_add(secn, int64_t{1}),
      al_nth(int64_t{1}, sr),
      al_nth(int64_t{2}, sr),
      sa,
      al_cons(shname, names_rev)
    );
  }
}

/// Compute `(file-off raw-ptr rel-ptr nrels pad)` layout tuples for DWARF sections `dsecs` starting at `pos`.
// local
[[nodiscard]] AlVal xa_obj_coff_layout_dw(auto dsecs, auto pos, auto acc) {
  if (al_is_null(dsecs)) {
    return al_cons(pos, al_reverse(acc));
  } else {
    const auto ds = al_head(dsecs);
    const auto sz = al_len(al_nth(int64_t{1}, ds));
    const auto nr = xa_list_len(al_nth(int64_t{3}, ds));
    const auto al = ((al_nth(int64_t{4}, ds) == int64_t{1111490624}) ? int64_t{8} : int64_t{4});
    const auto off = xa_obj_elf_align(pos, al);
    const auto pad = al_fx_sub(off, pos);
    const auto rptr = al_if((sz > int64_t{0}), [&]() { return off; }, [&]() { return int64_t{0}; });
    const auto after_d = al_fx_add(off, sz);
    const auto rel_ptr = al_if((nr > int64_t{0}), [&]() { return after_d; }, [&]() { return int64_t{0}; });
    const auto rel_sz = xa_obj_coff_reloc_tbl_sz(nr);
    return xa_obj_coff_layout_dw(
      al_tail(dsecs),
      al_fx_add(after_d, rel_sz),
      al_cons(al_list(sz, rptr, rel_ptr, nr, pad, al_nth(int64_t{4}, ds)), acc)
    );
  }
}

/// Push 40-byte COFF section headers for DWARF sections using their `/offset` string-table names.
// local
[[nodiscard]] AlVal xa_obj_coff_push_dw_shdrs(auto names, auto lays, auto acc) {
  if (al_is_null(names)) {
    return acc;
  } else {
    const auto l = al_head(lays);
    return xa_obj_coff_push_dw_shdrs(
      al_tail(names),
      al_tail(lays),
      xa_obj_coff_push_shdr(
        al_head(names),
        al_nth(int64_t{0}, l),
        al_nth(int64_t{1}, l),
        al_nth(int64_t{2}, l),
        al_nth(int64_t{3}, l),
        al_nth(int64_t{5}, l),
        acc
      )
    );
  }
}

/// Push raw payloads (with inline reloc patches) and relocation tables for DWARF sections `dsecs`.
// local
[[nodiscard]] AlVal xa_obj_coff_push_dw_bodies(auto dsecs, auto lays, auto acc) {
  if (al_is_null(dsecs)) {
    return acc;
  } else {
    const auto ds = al_head(dsecs);
    const auto l = al_head(lays);
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = xa_obj_elf_push_zeros(al_nth(int64_t{4}, l), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_obj_coff_push_payload_patched(
      al_nth(int64_t{1}, ds),
      al_nth(int64_t{2}, ds),
      _x_th_2
    );
    [[maybe_unused]] const auto _x_th_4 = xa_obj_coff_push_reloc_tbl(al_nth(int64_t{3}, ds), al_nth(int64_t{3}, l), _x_th_3);
    return xa_obj_coff_push_dw_bodies(al_tail(dsecs), al_tail(lays), _x_th_4);
  }
}

/// Emit a PE/COFF AMD64 .obj byte list with DWARF 4 debug sections (`.debug_abbrev`..`.debug_str`) and 0-byte
/// `.text`/`.data`/`.bss`/`.xdata`/`.pdata` section drift vs `xa-obj-coff-emit`.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xa_obj_coff_emit_dbg(auto bundle0, auto dbg, auto extra) {
  const auto bundle = xa_obj_prune_bss_bundle(bundle0);
  const auto dsecs = xa_obj_coff_build_dwarf(
    xa_obj_coff_as_str(xa_obj_b_text(bundle)),
    xa_obj_coff_as_str(xa_obj_b_data(bundle)),
    xa_obj_b_locals(bundle),
    xa_obj_b_globals(bundle),
    dbg,
    extra
  );
  return xa_obj_coff_emit_with_dsecs(bundle, dsecs);
}


// [Alien pure view (cpp) | 241 fns, 0 structs | 0 effectful]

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
template <typename T> inline bool al_list_empty(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (requires { x.has_value(); *x; }) return !x.has_value() || al_list_empty(*x);
  else if constexpr (!std::is_same_v<D, std::string> &&
                     requires { typename D::value_type; x.empty(); std::declval<D&>().push_back(std::declval<typename D::value_type>()); }) return x.empty();
  else return al_is_null(x);
}
template <typename T> inline bool al_truthy(const T& x) { return !al_is_null(x); }
template <typename R, typename T> inline R al_narrow(T&& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_same_v<D, R>) return static_cast<T&&>(x);
  else if constexpr (std::is_same_v<D, std::nullptr_t>) { (void)x; return R{}; }
  else if constexpr (requires { typename R::value_type; std::declval<const R&>().has_value(); *std::declval<const R&>(); }) {
    if constexpr (requires { x.is_null(); }) return x.is_null() ? R{} : R(al_narrow<typename R::value_type>(static_cast<T&&>(x)));
    else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? R(al_narrow<typename R::value_type>(*x)) : R{};
    else return R(al_narrow<typename R::value_type>(static_cast<T&&>(x)));
  } else if constexpr (requires { x.template try_as<R>(); }) {
    if (const auto* p = x.template try_as<R>()) return *p;
    if constexpr (requires { R(static_cast<T&&>(x)); }) return R(static_cast<T&&>(x));
    else return R{};
  } else if constexpr (requires { R(static_cast<T&&>(x)); }) return R(static_cast<T&&>(x));
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_narrow<R>(*x) : R{};
  else if constexpr (!std::is_pointer_v<D> && requires { static_cast<bool>(x); *x; }) return static_cast<bool>(x) ? al_narrow<R>(*x) : R{};
  else if constexpr (!std::is_same_v<R, std::string> && !std::is_same_v<D, std::string> &&
                     requires { typename R::value_type; std::declval<R&>().push_back(std::declval<typename R::value_type>()); } &&
                     requires { x.begin(); x.end(); x.size(); }) {
    R out;
    if constexpr (requires { out.reserve(x.size()); }) out.reserve(x.size());
    for (const auto& e : x) out.push_back(al_narrow<typename R::value_type>(e));
    return out;
  } else { (void)x; return R{}; }
}
template <typename A, typename F> inline AlVal al_and(const A& a, F&& b) { return al_truthy(a) ? AlVal(b()) : AlVal(nullptr); }
template <typename A, typename F> inline AlVal al_or(const A& a, F&& b) { return al_truthy(a) ? AlVal(a) : AlVal(b()); }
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
template <typename A, typename B> inline auto al_fx_div(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(al_div(a, b)));
  } else { return al_div(a, b); }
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
template <typename T> inline bool al_is_pair(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (requires { x.head; x.tail; } || requires { x.first; x.second; }) { (void)x; return true; }
  else if constexpr (requires { x.empty(); } && !std::is_same_v<D, std::string>) return !x.empty();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_pair(*x);
  else { (void)x; return false; }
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
template <typename T> inline bool al_is_f64(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_floating_point_v<D>) { (void)x; return true; }
  else if constexpr (requires { x.is_f64(); }) return x.is_f64();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_f64(*x);
  else { (void)x; return false; }
}
template <typename T> inline bool al_is_map(const T& x) {
  if constexpr (requires { typename std::decay_t<T>::mapped_type; }) { (void)x; return true; }
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_map(*x);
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
template <std::size_t I, typename C> inline auto al_at_c(const C& c) {
  using D = std::decay_t<C>;
  if constexpr (requires { std::tuple_size<D>::value; }) {
    if constexpr (I < std::tuple_size_v<D>) return std::get<I>(c);
    else return AlVal{};
  } else { return al_at(c, static_cast<int64_t>(I)); }
}
template <typename C, typename I> inline auto al_nth(const C& c, const I& i) { return al_at(c, i); }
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
template <typename M, typename K> inline auto al_del(const M& m, const K& k) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {
    DM r = m; r.erase(static_cast<typename DM::key_type>(k)); return r;
  } else if constexpr (std::is_same_v<DM, AlVal>) {
    if (const auto* mp = m.template try_as<std::unordered_map<AlVal, AlVal>>()) return al_del(*mp, k);
    return AlMap{};
  } else { (void)m; (void)k; return AlMap{}; }
}
template <typename M> inline auto al_map_keys(const M& m) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; }) {
    std::vector<typename DM::key_type> out; out.reserve(m.size());
    for (const auto& kv : m) out.push_back(kv.first);
    return out;
  } else { (void)m; return std::vector<AlVal>{}; }
}
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}

/// List of integer basic-block IDs (e.g., RPO orderings and CFG successor lists).
using XaAirOptIntList = std::vector<int64_t>;

/// List of SSA variable names used across DCE and fact-propagation passes.
using XaAirOptStrList = std::vector<std::string>;

/// SSA variable live use-count map (`vname -> refcount`) for backward DCE.
using XaAirOptUseMap = std::unordered_map<std::string, int64_t>;

/// String/SSA-name membership set used by persistent-LCA join intersections.
using XaAirOptStrSet = std::unordered_map<std::string, bool>;

/// Basic-block ID membership set used by RPO and CFG reachability traversals.
using XaAirOptIntSet = std::unordered_map<int64_t, bool>;

/// String-to-string lookup map alias for optimizer metadata passes.
using XaAirOptStrMap = std::unordered_map<std::string, std::string>;

[[nodiscard]] std::vector<AlVal> xa_air_opt_pmap_add(std::vector<AlVal> pm, std::string k, auto v);
[[nodiscard]] AlVal xa_air_opt_subst_ops_if_changed(auto ops, auto orig, auto subst);
[[nodiscard]] AlVal xa_air_opt_subst_ops(auto ops, auto subst, auto acc);
[[nodiscard]] AlVal xa_air_opt_subst_params_loop(auto ps, auto subst, auto acc);
[[nodiscard]] AlVal xa_air_opt_efp_bidx(auto blocks, auto b, auto nb, auto acc);
[[nodiscard]] AlVal xa_air_opt_efp_bail_p(auto blocks, auto b, auto nb);
[[nodiscard]] AlVal xa_air_opt_efp_catch_p(auto ins, auto i);
[[nodiscard]] AlVal xa_air_opt_efp_cands(auto rpo, auto blocks, auto ok, auto acc);
[[nodiscard]] AlVal xa_air_opt_efp_cand_ps(auto ps, auto ok, auto acc);
[[nodiscard]] AlVal xa_air_opt_efp_incoming(auto rpo, auto blocks, auto bps, auto acc);
[[nodiscard]] AlVal xa_air_opt_efp_ops(auto ops, auto bps, auto acc);
[[nodiscard]] AlVal xa_air_opt_efp_edge(auto args, auto ps, auto acc);
[[nodiscard]] AlVal xa_air_opt_efp_fix(auto ks, auto cs, auto inc, auto ok, auto chg);
[[nodiscard]] AlVal xa_air_opt_efp_merge(auto ks, auto cs, auto ok);
[[nodiscard]] AlVal xa_air_opt_has_handler_p(auto blocks, auto b, auto nb);
[[nodiscard]] AlVal xa_air_opt_blk_succs_gen(auto blk, auto blkidx, auto scan_insts_p);
[[nodiscard]] int64_t xa_air_opt_dense_cap();
[[nodiscard]] AlVal xa_air_opt_rpo_dense(auto blocks, auto blkidx, auto scan_insts_p, auto succs);
[[nodiscard]] bool xa_air_opt_all_dsts_unused_p(std::vector<AlVal> dsts, XaAirOptUseMap uses_m);
[[nodiscard]] std::vector<AlVal> xa_air_opt_dce_copy_suffix(std::vector<AlVal> insts, int64_t start, int64_t i, std::vector<AlVal> acc);
[[nodiscard]] AlVal xa_air_opt_l_fmm_lin_m(auto op, auto blocks, auto blkidx, auto valtbl, int64_t fuel, auto memo);
[[nodiscard]] AlVal xa_air_opt_l_fmm_lin_memo(auto n, auto blocks, auto blkidx, auto valtbl, int64_t fuel, auto memo);
[[nodiscard]] AlVal xa_air_opt_l_fmm_lin_name(auto n, auto blocks, auto blkidx, auto valtbl, int64_t fuel, auto memo);
[[nodiscard]] AlVal xa_air_opt_l_fmm_lin_bin(auto o, auto a, auto blocks, auto blkidx, auto valtbl, int64_t fuel, auto memo);
[[nodiscard]] AlVal xa_air_opt_l_fmm_lin_ok(auto l);
[[nodiscard]] AlVal xa_air_opt_l_fmm_lin_arith(auto o, auto p, auto q);
[[nodiscard]] AlVal xa_air_opt_l_fmm_lin_sum(auto p, auto q, int64_t s);
[[nodiscard]] AlVal xa_air_opt_l_fmm_lin_param(auto n, auto blocks, auto blkidx, auto valtbl, int64_t fuel, auto memo);
[[nodiscard]] AlVal xa_air_opt_l_fmm_lin_in(auto blocks, int64_t b, int64_t nb, auto tb, auto n, auto blkidx, auto valtbl, int64_t fuel, auto st);
[[nodiscard]] AlVal xa_air_opt_l_fmm_lin_join(auto ops, auto blocks, auto blkidx, auto valtbl, int64_t fuel, auto st);
[[nodiscard]] int64_t xa_air_opt_l_fmm_param_pos(auto ps, auto n, int64_t i);
[[nodiscard]] AlVal xa_air_opt_l_fmm_edge_args(auto ops, auto name, int64_t k, auto acc);
[[nodiscard]] AlVal xa_air_opt_l_fmm_all_in(auto blocks, int64_t b, int64_t nb, auto name, int64_t k, auto acc);
[[nodiscard]] AlVal xa_air_opt_l_fmm_steps(auto ops, auto r, int64_t k0, auto blocks, auto blkidx, auto valtbl, auto acc);
[[nodiscard]] AlVal xa_air_opt_l_fmm_var_names(auto ops, auto acc);

/// Wraps an integer modulo 2^61 into the signed 61-bit fixnum range [-2^60, 2^60-1].
/// Used by AIR-H constant folding to preserve wrapping h.fx.* arithmetic semantics.
[[nodiscard]] int64_t xa_air_opt_fx_wrap(auto n) {
  if (al_truthy(xa_air_l_fixnum_fits(n))) {
    return al_narrow<int64_t>(n);
  } else {
    const auto m = int64_t{2305843009213693952LL};
    const auto r = al_mod(n, m);
    if (r >= int64_t{1152921504606846976LL}) {
      return (r - m);
    } else {
      return r;
    }
  }
}

/// Tail-recursive helper searching for an exact power-of-two exponent in 1..60, or -1.
[[nodiscard]] int64_t xa_air_opt_pow2_exp_loop(auto n, auto p, int64_t k) {
  if (k > int64_t{60}) {
    return int64_t{-1};
  } else if (n == p) {
    return k;
  } else if (n < p) {
    return int64_t{-1};
  } else {
    return xa_air_opt_pow2_exp_loop(n, (p * int64_t{2}), al_fx_add(k, int64_t{1}));
  }
}

/// Returns the base-2 exponent for exact powers of two up to 2^60, or -1 otherwise.
/// Used by AIR-L strength reduction to lower constant l.mul into l.shl.
[[nodiscard]] int64_t xa_air_opt_pow2_exp(auto n) {
  if ((!al_is_int(n)) || (n < int64_t{2})) {
    return int64_t{-1};
  } else {
    return xa_air_opt_pow2_exp_loop(n, int64_t{2}, int64_t{1});
  }
}

/// Computes 2^k via tail-recursive doubling for AIR-L constant left-shift folding.
[[nodiscard]] AlVal xa_air_opt_pow2_val(int64_t k, auto acc) {
  if (k <= int64_t{0}) {
    return acc;
  } else {
    return xa_air_opt_pow2_val(al_fx_sub(k, int64_t{1}), (acc * int64_t{2}));
  }
}

/// Unsigned 64-bit less-than comparison on signed two's-complement integers.
/// Used to constant-fold AIR-L unsigned comparisons (l.ult/l.ule/l.ugt/l.uge).
[[nodiscard]] bool xa_air_opt_u64_lt(auto a, auto b) {
  if ((a >= int64_t{0}) && (b < int64_t{0})) {
    return true;
  } else if ((a < int64_t{0}) && (b >= int64_t{0})) {
    return false;
  } else {
    return (a < b);
  }
}

/// Structural (equal) membership check over a list for fact deduplication and CFG queries.
[[nodiscard]] bool xa_air_opt_list_has_eq_p(std::vector<AlVal> xs, auto item) {
  if (al_list_empty(xs)) {
    return false;
  } else if (al_equal(al_head(xs), item)) {
    return true;
  } else {
    return xa_air_opt_list_has_eq_p(al_tail(xs), item);
  }
}

/// Inserts a non-nil fact into a deduplicated fact list, leaving duplicates unchanged.
[[nodiscard]] std::vector<AlVal> xa_air_opt_facts_add(std::vector<AlVal> facts, auto f) {
  if (al_is_null(f)) {
    return facts;
  } else if (xa_air_opt_list_has_eq_p(facts, f)) {
    return facts;
  } else {
    return al_cons(f, facts);
  }
}

/// Unions two fact lists into a single deduplicated fact list.
[[nodiscard]] std::vector<AlVal> xa_air_opt_facts_merge(std::vector<AlVal> base, std::vector<AlVal> extra) {
  if (al_list_empty(extra)) {
    return base;
  } else {
    return xa_air_opt_facts_merge(xa_air_opt_facts_add(base, al_head(extra)), al_tail(extra));
  }
}

/// Tail-recursive filter removing attribute or fact entries matching a key (bare or pair).
[[nodiscard]] std::vector<AlVal> xa_air_opt_attrs_del_loop(std::vector<AlVal> attrs, std::string key, std::vector<AlVal> acc) {
  if (al_list_empty(attrs)) {
    return al_reverse(acc);
  } else {
    const auto it = al_head(attrs);
    if (al_truthy([&]() -> AlVal {
      if (al_is_pair(it)) {
        return al_or(
          al_equal(al_str(al_head(it)), key),
          [&]() -> AlVal {
            return al_and(
              (al_len(key) > int64_t{0}),
              [&]() -> AlVal {
                return al_and(
                  [&]() -> AlVal {
                    const auto c = al_at_c<0>(key);
                    return ((c == int64_t{40}) || (c == int64_t{39}));
                  }(),
                  [&]() -> AlVal {
                    return al_equal(al_str(it), key);
                  }
                );
              }
            );
          }
        );
      } else {
        return al_equal(al_str(it), key);
      }
    }())) {
      return xa_air_opt_attrs_del_loop(al_tail(attrs), key, acc);
    } else {
      return xa_air_opt_attrs_del_loop(al_tail(attrs), key, al_cons(it, acc));
    }
  }
}

/// Replaces or prepends a (key val) entry in an attribute list, dropping any prior binding.
[[nodiscard]] std::vector<AlVal> xa_air_opt_attrs_set(std::vector<AlVal> attrs, std::string key, auto val) {
  return al_cons(al_list(key, val), xa_air_opt_attrs_del_loop(attrs, key, {}));
}

/// Deletes all entries matching a key from an instruction or block attribute list.
[[nodiscard]] std::vector<AlVal> xa_air_opt_attrs_del(std::vector<AlVal> attrs, std::string key) {
  return xa_air_opt_attrs_del_loop(attrs, key, {});
}

/// Persistent-LCA fact-map: (vec hamt log depth)
/// log node: (vec key hamt-at-node prev-log) or nil when depth == 0.
/// Strictly monotonic updates allow O(|delta1| + |delta2|) exact join-point intersection.
[[nodiscard]] std::vector<AlVal> xa_air_opt_fmap_empty() {
  return std::vector<AlVal>{AlMap{}, nullptr, int64_t{0}};
}

/// Looks up the proven fact list recorded for an SSA value name in a fact-map.
[[nodiscard]] std::vector<AlVal> xa_air_opt_fmap_get(std::vector<AlVal> fm, std::string vn) {
  return al_narrow<std::vector<AlVal>>(al_get(al_at_c<0>(fm), vn));
}

/// Stores a non-empty fact list in a fact-map while maintaining deterministic key order.
[[nodiscard]] std::vector<AlVal> xa_air_opt_fmap_put(std::vector<AlVal> fm, std::string vn, std::vector<AlVal> flist) {
  if (al_list_empty(flist)) {
    return fm;
  } else {
    const auto m = al_at_c<0>(fm);
    const auto nm = al_put(m, vn, flist);
    const auto nlog = std::vector<AlVal>{vn, nm, al_at_c<1>(fm)};
    return std::vector<AlVal>{nm, nlog, al_fx_add(al_at_c<2>(fm), int64_t{1})};
  }
}

/// Records a non-empty fact list for an SSA value only if no entry already exists.
[[nodiscard]] std::vector<AlVal> xa_air_opt_fmap_put_once(std::vector<AlVal> fm, std::string vn, std::vector<AlVal> flist) {
  if (al_list_empty(flist) || al_has(al_at_c<0>(fm), vn)) {
    return fm;
  } else {
    return xa_air_opt_fmap_put(fm, vn, flist);
  }
}

/// Adds a single fact to an SSA value's entry in a fact-map without introducing duplicates.
[[nodiscard]] std::vector<AlVal> xa_air_opt_fmap_add(std::vector<AlVal> fm, auto vn, auto f) {
  if (al_is_null(vn) || al_is_null(f)) {
    return fm;
  } else {
    const auto cur = xa_air_opt_fmap_get(fm, al_narrow<std::string>(vn));
    const auto nfl = xa_air_opt_facts_add(cur, f);
    if (al_eq(nfl, cur)) {
      return fm;
    } else {
      return xa_air_opt_fmap_put(fm, al_narrow<std::string>(vn), nfl);
    }
  }
}

/// Merges every fact from a list into an SSA value's entry in a fact-map.
[[nodiscard]] std::vector<AlVal> xa_air_opt_fmap_add_list(std::vector<AlVal> fm, auto vn, std::vector<AlVal> flist) {
  if (al_list_empty(flist)) {
    return fm;
  } else {
    return xa_air_opt_fmap_add_list(
      xa_air_opt_fmap_add(fm, vn, al_head(flist)),
      vn,
      al_tail(flist)
    );
  }
}

/// Computes the set intersection of two fact lists for conservative CFG join-point merging.
[[nodiscard]] std::vector<AlVal> xa_air_opt_facts_inter_loop(std::vector<AlVal> fl1, std::vector<AlVal> fl2, std::vector<AlVal> acc) {
  if (al_list_empty(fl1)) {
    return al_reverse(acc);
  } else {
    const auto f = al_head(fl1);
    if (xa_air_opt_list_has_eq_p(fl2, f)) {
      return xa_air_opt_facts_inter_loop(al_tail(fl1), fl2, al_cons(f, acc));
    } else {
      return xa_air_opt_facts_inter_loop(al_tail(fl1), fl2, acc);
    }
  }
}

/// Walks keys in deterministic order to intersect fact lists common to both predecessor maps.
[[nodiscard]] std::vector<AlVal> xa_air_opt_fmap_inter_loop(XaAirOptStrList keys, AlMap m1, AlMap m2, std::vector<AlVal> acc) {
  if (al_list_empty(keys)) {
    return acc;
  } else {
    const auto vn = al_head(keys);
    const auto fl1 = al_get(m1, vn);
    const auto fl2 = al_get(m2, vn);
    if (al_is_null(fl1) || al_is_null(fl2)) {
      return xa_air_opt_fmap_inter_loop(al_tail(keys), m1, m2, acc);
    } else {
      const auto common = xa_air_opt_facts_inter_loop(fl1, fl2, {});
      return xa_air_opt_fmap_inter_loop(
        al_tail(keys),
        m1,
        m2,
        al_if(al_list_empty(common), [&]() { return acc; }, [&]() { return xa_air_opt_fmap_put(acc, vn, common); })
      );
    }
  }
}

/// Walk two persistent update logs down to their lowest common ancestor (bounded step cap), collecting `l2` keys in a
/// plain list to avoid HAMT allocations on ancestor or tiny-delta joins.
[[nodiscard]] std::vector<AlVal> xa_air_opt_lca_walk(auto l1, int64_t d1, auto l2, int64_t d2, XaAirOptStrList k1s, XaAirOptStrList k2s, int64_t steps) {
  if (al_eq(l1, l2)) {
    return std::vector<AlVal>{true, l1, d1, k1s, k2s};
  } else if (steps >= int64_t{512}) {
    return std::vector<AlVal>{nullptr, nullptr, int64_t{0}, nullptr, nullptr};
  } else if (d1 > d2) {
    return xa_air_opt_lca_walk(
      al_at_c<2>(l1),
      al_fx_sub(d1, int64_t{1}),
      l2,
      d2,
      al_cons(al_at_c<0>(l1), k1s),
      k2s,
      al_fx_add(steps, int64_t{1})
    );
  } else if (d2 > d1) {
    return xa_air_opt_lca_walk(
      l1,
      d1,
      al_at_c<2>(l2),
      al_fx_sub(d2, int64_t{1}),
      k1s,
      al_cons(al_at_c<0>(l2), k2s),
      al_fx_add(steps, int64_t{1})
    );
  } else {
    return xa_air_opt_lca_walk(
      al_at_c<2>(l1),
      al_fx_sub(d1, int64_t{1}),
      al_at_c<2>(l2),
      al_fx_sub(d2, int64_t{1}),
      al_cons(al_at_c<0>(l1), k1s),
      al_cons(al_at_c<0>(l2), k2s),
      al_fx_add(steps, int64_t{1})
    );
  }
}

/// Linear membership test for tiny LCA delta lists (<= 4 keys), avoiding map allocation on common if/else joins.
// local
[[nodiscard]] bool xa_air_opt_lca_mem_p(std::string k, auto xs) {
  if (al_is_null(xs)) {
    return false;
  } else if (al_equal(al_head(xs), k)) {
    return true;
  } else {
    return xa_air_opt_lca_mem_p(k, al_tail(xs));
  }
}

/// Builds a `!map` membership set from `xs` in place when an LCA delta list exceeds the linear scan threshold.
// local
// !unique: acc: !map, -> !map
[[nodiscard]] AlMap xa_air_opt_lca_to_set(auto xs, AlMap acc) {
  if (al_is_null(xs)) {
    return acc;
  } else {
    return xa_air_opt_lca_to_set(al_tail(xs), al_put(acc, al_head(xs), true));
  }
}

/// Returns `k2s` unchanged for <= 4 keys (linear scan), else a `!map` set for O(1) lookup.
// local
[[nodiscard]] AlVal xa_air_opt_lca_k2(auto k2s) {
  const auto t1 = al_if(al_is_pair(k2s), [&]() { return al_tail(k2s); }, [&]() { return nullptr; });
  const auto t2 = al_if(al_is_pair(t1), [&]() { return al_tail(t1); }, [&]() { return nullptr; });
  const auto t3 = al_if(al_is_pair(t2), [&]() { return al_tail(t2); }, [&]() { return nullptr; });
  const auto t4 = al_if(al_is_pair(t3), [&]() { return al_tail(t3); }, [&]() { return nullptr; });
  if (al_is_null(t4)) {
    return k2s;
  } else {
    return xa_air_opt_lca_to_set(k2s, {});
  }
}

/// Membership test against either a tiny delta list or a hash set produced by `xa-air-opt-lca-k2`.
// local
[[nodiscard]] bool xa_air_opt_lca_has_p(std::string k, auto k2) {
  if (al_is_map(k2)) {
    return al_has(k2, k);
  } else {
    return xa_air_opt_lca_mem_p(k, k2);
  }
}

/// Intersects only the delta keys modified since the LCA of two persistent fact-maps.
// !unique: seen: !map
[[nodiscard]] std::vector<AlVal> xa_air_opt_fmap_inter_delta(XaAirOptStrList k1s, auto k2, AlMap seen, AlMap m1, AlMap m2, std::vector<AlVal> acc) {
  if (al_list_empty(k1s)) {
    return acc;
  } else {
    const auto vn = al_head(k1s);
    if ((!(xa_air_opt_lca_has_p(vn, k2))) || al_has(seen, vn)) {
      return xa_air_opt_fmap_inter_delta(al_tail(k1s), k2, seen, m1, m2, acc);
    } else {
      const auto fl1 = al_get(m1, vn);
      const auto fl2 = al_get(m2, vn);
      if (al_is_null(fl1) || al_is_null(fl2)) {
        return xa_air_opt_fmap_inter_delta(al_tail(k1s), k2, al_put(seen, vn, true), m1, m2, acc);
      } else {
        const auto common = xa_air_opt_facts_inter_loop(fl1, fl2, {});
        const auto cur = xa_air_opt_fmap_get(acc, vn);
        if (al_list_empty(common) || al_equal(common, cur)) {
          return xa_air_opt_fmap_inter_delta(al_tail(k1s), k2, al_put(seen, vn, true), m1, m2, acc);
        } else {
          return xa_air_opt_fmap_inter_delta(
            al_tail(k1s),
            k2,
            al_put(seen, vn, true),
            m1,
            m2,
            xa_air_opt_fmap_put(acc, vn, common)
          );
        }
      }
    }
  }
}

/// Fallback cap only when two maps share no common ancestor within 512 log steps.
[[nodiscard]] int64_t xa_air_opt_join_limit() {
  return int64_t{1536};
}

/// Intersects two predecessor fact-maps at a CFG join, dropping all facts above xa-air-opt-join-limit.
[[nodiscard]] std::vector<AlVal> xa_air_opt_fmap_inter(std::vector<AlVal> fm1, std::vector<AlVal> fm2) {
  if (al_eq(fm1, fm2)) {
    return fm1;
  } else {
    const auto d1 = al_at_c<2>(fm1);
    const auto d2 = al_at_c<2>(fm2);
    if ((d1 == int64_t{0}) || (d2 == int64_t{0})) {
      return xa_air_opt_fmap_empty();
    } else {
      const auto m1 = al_at_c<0>(fm1);
      const auto m2 = al_at_c<0>(fm2);
      if (al_eq(m1, m2)) {
        return fm1;
      } else {
        const auto lca = xa_air_opt_lca_walk(al_at_c<1>(fm1), d1, al_at_c<1>(fm2), d2, {}, {}, int64_t{0});
        if (al_truthy(al_nth(int64_t{0}, lca))) {
          const auto blog = al_nth(int64_t{1}, lca);
          const auto bd = al_nth(int64_t{2}, lca);
          const auto k1s = al_nth(int64_t{3}, lca);
          const auto k2s = al_nth(int64_t{4}, lca);
          if (al_is_null(k1s) && al_eq(blog, al_at_c<1>(fm1))) {
            return fm1;
          } else if (al_is_null(k2s) && al_eq(blog, al_at_c<1>(fm2))) {
            return fm2;
          } else if (al_is_null(k1s) || al_is_null(k2s)) {
            if (al_is_null(blog)) {
              return xa_air_opt_fmap_empty();
            } else {
              return std::vector<AlVal>{al_at_c<1>(blog), blog, bd};
            }
          } else if (al_is_null(al_tail(k1s))) {
            const auto k = al_head(k1s);
            const auto base = al_if(al_is_null(blog), [&]() { return xa_air_opt_fmap_empty(); }, [&]() { return std::vector<AlVal>{al_at_c<1>(blog), blog, bd}; });
            if (xa_air_opt_lca_mem_p(k, k2s)) {
              const auto fl1 = al_get(m1, k);
              const auto fl2 = al_get(m2, k);
              if (al_is_null(fl1) || al_is_null(fl2)) {
                return base;
              } else {
                const auto common = xa_air_opt_facts_inter_loop(fl1, fl2, {});
                if (al_list_empty(common) || al_equal(common, xa_air_opt_fmap_get(base, k))) {
                  return base;
                } else {
                  return xa_air_opt_fmap_put(base, k, common);
                }
              }
            } else {
              return base;
            }
          } else {
            return xa_air_opt_fmap_inter_delta(
              k1s,
              xa_air_opt_lca_k2(k2s),
              {},
              m1,
              m2,
              al_if(al_is_null(blog), [&]() { return xa_air_opt_fmap_empty(); }, [&]() { return std::vector<AlVal>{al_at_c<1>(blog), blog, bd}; })
            );
          }
        } else {
          const auto n1 = al_len(m1);
          const auto n2 = al_len(m2);
          if ((n1 > xa_air_opt_join_limit()) || (n2 > xa_air_opt_join_limit())) {
            return xa_air_opt_fmap_empty();
          } else if (n1 <= n2) {
            return xa_air_opt_fmap_inter_loop(al_map_keys(m1), m1, m2, xa_air_opt_fmap_empty());
          } else {
            return xa_air_opt_fmap_inter_loop(al_map_keys(m2), m2, m1, xa_air_opt_fmap_empty());
          }
        }
      }
    }
  }
}

/// Persistent-LCA scalar map (for cint-m / shr1-m SSA metadata)
[[nodiscard]] std::vector<AlVal> xa_air_opt_pmap_empty() {
  return std::vector<AlVal>{AlMap{}, nullptr, int64_t{0}};
}

/// Looks up a key in a persistent-LCA scalar map, returning `(t . val)` or `nil`.
[[nodiscard]] AlVal xa_air_opt_pmap_get(std::vector<AlVal> pm, std::string k) {
  return xa_sb_get(k, al_at_c<0>(pm));
}

/// Tests whether a key is bound in a persistent-LCA scalar map.
[[nodiscard]] bool xa_air_opt_pmap_has_p(std::vector<AlVal> pm, std::string k) {
  return al_has(al_at_c<0>(pm), k);
}

/// Inserts a key-value entry into a persistent-LCA scalar map if absent, recording a log node.
[[nodiscard]] std::vector<AlVal> xa_air_opt_pmap_put(std::vector<AlVal> pm, std::string k, auto v) {
  if (al_has(al_at_c<0>(pm), k)) {
    return pm;
  } else {
    return xa_air_opt_pmap_add(pm, k, v);
  }
}

/// Extends a persistent scalar map when the caller already proved the key absent.
[[nodiscard]] std::vector<AlVal> xa_air_opt_pmap_add(std::vector<AlVal> pm, std::string k, auto v) {
  const auto nm = al_put(al_at_c<0>(pm), k, v);
  const auto nlog = std::vector<AlVal>{k, nm, al_at_c<1>(pm)};
  return std::vector<AlVal>{nm, nlog, al_fx_add(al_at_c<2>(pm), int64_t{1})};
}

/// Intersects delta keys modified since the LCA of two persistent scalar maps.
// !unique: seen: !map
[[nodiscard]] std::vector<AlVal> xa_air_opt_pmap_inter_delta(XaAirOptStrList k1s, auto k2, AlMap seen, AlMap m1, AlMap m2, std::vector<AlVal> acc) {
  if (al_list_empty(k1s)) {
    return acc;
  } else {
    const auto k = al_head(k1s);
    if ((!(xa_air_opt_lca_has_p(k, k2))) || al_has(seen, k)) {
      return xa_air_opt_pmap_inter_delta(al_tail(k1s), k2, seen, m1, m2, acc);
    } else {
      const auto h1 = xa_sb_get(k, m1);
      const auto h2 = xa_sb_get(k, m2);
      if ((!al_is_null(h1)) && (!al_is_null(h2)) && al_equal(al_tail(h1), al_tail(h2))) {
        return xa_air_opt_pmap_inter_delta(
          al_tail(k1s),
          k2,
          al_put(seen, k, true),
          m1,
          m2,
          xa_air_opt_pmap_put(acc, k, al_tail(h1))
        );
      } else {
        return xa_air_opt_pmap_inter_delta(al_tail(k1s), k2, al_put(seen, k, true), m1, m2, acc);
      }
    }
  }
}

/// Intersects two scalar maps over an explicit key list when LCA fallback triggers.
[[nodiscard]] std::vector<AlVal> xa_air_opt_pmap_inter_keys(XaAirOptStrList keys, AlMap m1, AlMap m2, std::vector<AlVal> acc) {
  if (al_list_empty(keys)) {
    return acc;
  } else {
    const auto k = al_head(keys);
    const auto h1 = xa_sb_get(k, m1);
    const auto h2 = xa_sb_get(k, m2);
    if ((!al_is_null(h1)) && (!al_is_null(h2)) && al_equal(al_tail(h1), al_tail(h2))) {
      return xa_air_opt_pmap_inter_keys(
        al_tail(keys),
        m1,
        m2,
        xa_air_opt_pmap_put(acc, k, al_tail(h1))
      );
    } else {
      return xa_air_opt_pmap_inter_keys(al_tail(keys), m1, m2, acc);
    }
  }
}

/// Intersects two persistent-LCA scalar maps at a CFG join point.
[[nodiscard]] std::vector<AlVal> xa_air_opt_pmap_inter(std::vector<AlVal> pm1, std::vector<AlVal> pm2) {
  if (al_eq(pm1, pm2)) {
    return pm1;
  } else {
    const auto d1 = al_at_c<2>(pm1);
    const auto d2 = al_at_c<2>(pm2);
    if ((d1 == int64_t{0}) || (d2 == int64_t{0})) {
      return xa_air_opt_pmap_empty();
    } else {
      const auto m1 = al_at_c<0>(pm1);
      const auto m2 = al_at_c<0>(pm2);
      if (al_eq(m1, m2)) {
        return pm1;
      } else {
        const auto lca = xa_air_opt_lca_walk(al_at_c<1>(pm1), d1, al_at_c<1>(pm2), d2, {}, {}, int64_t{0});
        if (al_truthy(al_nth(int64_t{0}, lca))) {
          const auto blog = al_nth(int64_t{1}, lca);
          const auto bd = al_nth(int64_t{2}, lca);
          const auto k1s = al_nth(int64_t{3}, lca);
          const auto k2s = al_nth(int64_t{4}, lca);
          if (al_is_null(k1s) && al_eq(blog, al_at_c<1>(pm1))) {
            return pm1;
          } else if (al_is_null(k2s) && al_eq(blog, al_at_c<1>(pm2))) {
            return pm2;
          } else if (al_is_null(k1s) || al_is_null(k2s)) {
            if (al_is_null(blog)) {
              return xa_air_opt_pmap_empty();
            } else {
              return std::vector<AlVal>{al_at_c<1>(blog), blog, bd};
            }
          } else if (al_is_null(al_tail(k1s))) {
            const auto k = al_head(k1s);
            const auto base = al_if(al_is_null(blog), [&]() { return xa_air_opt_pmap_empty(); }, [&]() { return std::vector<AlVal>{al_at_c<1>(blog), blog, bd}; });
            if (xa_air_opt_lca_mem_p(k, k2s)) {
              const auto v1 = al_get(m1, k);
              if (al_equal(v1, al_get(m2, k))) {
                return xa_air_opt_pmap_add(base, k, v1);
              } else {
                return base;
              }
            } else {
              return base;
            }
          } else {
            return xa_air_opt_pmap_inter_delta(
              k1s,
              xa_air_opt_lca_k2(k2s),
              {},
              m1,
              m2,
              al_if(al_is_null(blog), [&]() { return xa_air_opt_pmap_empty(); }, [&]() { return std::vector<AlVal>{al_at_c<1>(blog), blog, bd}; })
            );
          }
        } else {
          const auto n1 = al_len(m1);
          const auto n2 = al_len(m2);
          if ((n1 > xa_air_opt_join_limit()) || (n2 > xa_air_opt_join_limit())) {
            return xa_air_opt_pmap_empty();
          } else if (n1 <= n2) {
            return xa_air_opt_pmap_inter_keys(al_map_keys(m1), m1, m2, xa_air_opt_pmap_empty());
          } else {
            return xa_air_opt_pmap_inter_keys(al_map_keys(m2), m2, m1, xa_air_opt_pmap_empty());
          }
        }
      }
    }
  }
}

/// Generic operand substitution (subst maps vname -> operand)
/// Transitively resolves a 'var operand through a substitution map (capped at 64 hops against cycles).
[[nodiscard]] AlVal xa_air_opt_subst_resolve(auto opnd, auto subst, auto steps) {
  if ((steps >= int64_t{64}) || (!al_is_pair(opnd)) || (!(al_eq(al_head(opnd), al_sym("var"))))) {
    return opnd;
  } else {
    const auto rep = al_get(subst, al_nth(int64_t{1}, opnd));
    if (al_is_null(rep)) {
      return opnd;
    } else {
      return xa_air_opt_subst_resolve(rep, subst, al_fx_add(steps, int64_t{1}));
    }
  }
}

/// Rewrites a target's edge arguments only when an actual copy substitution is present.
[[nodiscard]] AlVal xa_air_opt_subst_blkref(auto opnd, auto subst) {
  if (al_is_pair(opnd) && al_eq(al_head(opnd), al_sym("blk-ref"))) {
    const auto args = al_nth(int64_t{2}, opnd);
    const auto nargs = xa_air_opt_subst_ops_if_changed(args, args, subst);
    if (al_eq(args, nargs)) {
      return opnd;
    } else {
      return al_list(al_sym("blk-ref"), al_nth(int64_t{1}, opnd), nargs);
    }
  } else {
    return opnd;
  }
}

/// Rewrites a single operand ('var, 'blk-ref, or 'sw-arm) through a value-substitution map.
[[nodiscard]] AlVal xa_air_opt_subst_op(auto opnd, auto subst) {
  if (!al_is_pair(opnd)) {
    return opnd;
  } else {
    const auto tag = al_head(opnd);
    if (al_eq(tag, al_sym("var"))) {
      return xa_air_opt_subst_resolve(opnd, subst, int64_t{0});
    } else if (al_eq(tag, al_sym("blk-ref"))) {
      return xa_air_opt_subst_blkref(opnd, subst);
    } else if (al_eq(tag, al_sym("sw-arm"))) {
      const auto r0 = xa_air_opt_subst_blkref(al_nth(int64_t{2}, opnd), subst);
      if (al_eq(r0, al_nth(int64_t{2}, opnd))) {
        return opnd;
      } else {
        return al_list(al_sym("sw-arm"), al_nth(int64_t{1}, opnd), r0);
      }
    } else {
      return opnd;
    }
  }
}

/// Copies the known-unchanged prefix onto a reversed operand accumulator without looking up any substitutions.
// local
[[nodiscard]] AlVal xa_air_opt_subst_ops_prefix_rev(auto ops, auto until, auto acc) {
  if (al_eq(ops, until)) {
    return acc;
  } else {
    return xa_air_opt_subst_ops_prefix_rev(al_tail(ops), until, al_cons(al_head(ops), acc));
  }
}

/// Reuses unchanged operands, copying the prefix only at the first replacement.
// local
[[nodiscard]] AlVal xa_air_opt_subst_ops_if_changed(auto ops, auto orig, auto subst) {
  if (al_is_null(ops)) {
    return orig;
  } else {
    const auto op = al_head(ops);
    const auto next = xa_air_opt_subst_op(op, subst);
    if (al_eq(op, next)) {
      return xa_air_opt_subst_ops_if_changed(al_tail(ops), orig, subst);
    } else {
      return xa_air_opt_subst_ops(
        al_tail(ops),
        subst,
        al_cons(next, xa_air_opt_subst_ops_prefix_rev(orig, ops, nullptr))
      );
    }
  }
}

/// Applies operand substitution across an instruction or terminator operand list in order.
[[nodiscard]] AlVal xa_air_opt_subst_ops(auto ops, auto subst, auto acc) {
  if (al_is_null(ops)) {
    return al_reverse(acc);
  } else {
    return xa_air_opt_subst_ops(
      al_tail(ops),
      subst,
      al_cons(xa_air_opt_subst_op(al_head(ops), subst), acc)
    );
  }
}

/// Checks whether any fact in a list is a ("len-of" v) whose referenced variable appears in subst.
[[nodiscard]] AlVal xa_air_opt_subst_facts_need_p(auto facts, auto subst) {
  if (al_is_null(facts)) {
    return nullptr;
  } else if (al_is_pair(al_head(facts)) &&
    al_equal(al_head(al_head(facts)), "len-of") &&
    al_is_pair(al_tail(al_head(facts))) &&
    al_has(subst, al_nth(int64_t{1}, al_head(facts)))) {
    return true;
  } else {
    return xa_air_opt_subst_facts_need_p(al_tail(facts), subst);
  }
}

/// Rewrites ("len-of" v) variable references inside an instruction's fact list through subst (dropping non-var rewrites).
[[nodiscard]] AlVal xa_air_opt_subst_facts(auto facts, auto subst, auto acc) {
  if (al_is_null(facts)) {
    return al_reverse(acc);
  } else {
    const auto f = al_head(facts);
    if (al_is_pair(f) &&
      al_equal(al_head(f), "len-of") &&
      al_is_pair(al_tail(f)) &&
      al_has(subst, al_nth(int64_t{1}, f))) {
      const auto rep = xa_air_opt_subst_resolve(
        al_list(al_sym("var"), al_nth(int64_t{1}, f)),
        subst,
        int64_t{0}
      );
      return xa_air_opt_subst_facts(
        al_tail(facts),
        subst,
        al_if((al_is_pair(rep) && al_eq(al_head(rep), al_sym("var"))), [&]() { return al_cons(al_list("len-of", al_head(al_tail(rep))), acc); }, [&]() { return acc; })
      );
    } else {
      return xa_air_opt_subst_facts(al_tail(facts), subst, al_cons(f, acc));
    }
  }
}

/// Rewrites an instruction's operands and ("len-of" v) facts via a substitution map, keeping h.refine's first arg a 'var
/// so verifier invariants hold when a refined value folds to a constant.
[[nodiscard]] AlVal xa_air_opt_subst_inst(auto ins, auto subst) {
  if (al_len(subst) == int64_t{0}) {
    return ins;
  } else {
    const auto args = xa_air_inst_args(ins);
    const auto facts = xa_air_inst_facts(ins);
    const auto nargs = xa_air_opt_subst_ops_if_changed(args, args, subst);
    const auto nfacts = al_if((al_is_pair(facts) && al_truthy(xa_air_opt_subst_facts_need_p(facts, subst))), [&]() { return xa_air_opt_subst_facts(facts, subst, nullptr); }, [&]() { return facts; });
    if (al_eq(nargs, args) && al_eq(nfacts, facts)) {
      return ins;
    } else {
      const auto op = xa_air_inst_op(ins);
      const auto kept_args = [&]() -> AlVal {
        if ((!(al_eq(args, nargs))) &&
          al_is_pair(nargs) &&
          (al_equal(op, "h.refine") || al_eq(op, al_sym("h.refine"))) &&
          (!(al_eq(xa_air_v_op_tag(al_head(nargs)), al_sym("var"))))) {
          return al_cons(al_head(args), al_tail(nargs));
        } else {
          return nargs;
        }
      }();
      return xa_air_mk_inst(
        xa_air_inst_dsts(ins),
        op,
        kept_args,
        nfacts,
        xa_air_inst_src(ins),
        xa_air_inst_attrs(ins)
      );
    }
  }
}

/// Applies operand substitution to every instruction in a block's instruction vector.
[[nodiscard]] AlVal xa_air_opt_subst_insts_loop(auto insts, auto i, auto n, auto subst, auto acc) {
  if (i >= n) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    return xa_air_opt_subst_insts_loop(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      subst,
      al_cons(xa_air_opt_subst_inst(al_vec_ref(insts, i), subst), acc)
    );
  }
}

/// Applies operand substitution to all operands and block-reference args of a block terminator.
[[nodiscard]] AlVal xa_air_opt_subst_term(auto term, auto subst) {
  if (al_is_null(term) || (al_len(subst) == int64_t{0})) {
    return term;
  } else {
    const auto args = xa_air_term_args(term);
    const auto nargs = xa_air_opt_subst_ops_if_changed(args, args, subst);
    if (al_eq(nargs, args)) {
      return term;
    } else {
      return xa_air_mk_term(
        xa_air_term_op(term),
        nargs,
        xa_air_term_src(term),
        xa_air_term_attrs(term)
      );
    }
  }
}

/// Reuses unchanged instruction vectors without re-analyzing the unchanged prefix when an edit is found.
[[nodiscard]] AlVal xa_air_opt_subst_insts_if_changed(std::vector<AlVal> insts, int64_t i, int64_t n, auto subst) {
  if (i >= n) {
    return insts;
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto next = xa_air_opt_subst_inst(ins, subst);
    if (al_eq(ins, next)) {
      return xa_air_opt_subst_insts_if_changed(insts, al_fx_add(i, int64_t{1}), n, subst);
    } else {
      return xa_air_opt_subst_insts_loop(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        subst,
        al_cons(next, xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr))
      );
    }
  }
}

/// True when some block parameter carries a `len-of` fact naming a substituted value.
[[nodiscard]] AlVal xa_air_opt_subst_params_need_p(auto ps, auto subst) {
  if (al_is_null(ps)) {
    return nullptr;
  } else if (al_is_pair(al_head(ps)) &&
    al_is_pair(al_tail(al_head(ps))) &&
    al_is_pair(al_tail(al_tail(al_head(ps)))) &&
    al_truthy(xa_air_opt_subst_facts_need_p(al_nth(int64_t{2}, al_head(ps)), subst))) {
    return true;
  } else {
    return xa_air_opt_subst_params_need_p(al_tail(ps), subst);
  }
}

/// Block parameters with their `len-of` facts rewritten through subst (the same list when none needs it), so an
/// eliminated or renamed referent never leaves a dangling parameter fact.
[[nodiscard]] AlVal xa_air_opt_subst_params(auto ps, auto subst) {
  if (!(al_truthy(xa_air_opt_subst_params_need_p(ps, subst)))) {
    return ps;
  } else {
    return xa_air_opt_subst_params_loop(ps, subst, nullptr);
  }
}

/// Tail-recursive list loop backing xa-air-opt-subst-params.
[[nodiscard]] AlVal xa_air_opt_subst_params_loop(auto ps, auto subst, auto acc) {
  if (al_is_null(ps)) {
    return al_reverse(acc);
  } else {
    const auto p = al_head(ps);
    return xa_air_opt_subst_params_loop(
      al_tail(ps),
      subst,
      al_cons([&]() -> AlVal {
        if (al_is_pair(p) && al_is_pair(al_tail(p)) && al_is_pair(al_tail(al_tail(p)))) {
          return al_list(
            al_nth(int64_t{0}, p),
            al_nth(int64_t{1}, p),
            xa_air_opt_subst_facts(al_nth(int64_t{2}, p), subst, nullptr)
          );
        } else {
          return p;
        }
      }(), acc)
    );
  }
}

/// Finalizes deferred copy/elision substitutions across every instruction, terminator and block-parameter `len-of`
/// fact in a block vector.
[[nodiscard]] AlVal xa_air_opt_apply_subst_blks(auto blocks, auto b, auto nb, auto subst, auto acc) {
  if (b >= nb) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto insts = xa_air_blk_insts(blk);
    const auto term = xa_air_blk_term(blk);
    const auto ninsts = xa_air_opt_subst_insts_if_changed(insts, int64_t{0}, al_len(insts), subst);
    const auto nterm = xa_air_opt_subst_term(term, subst);
    const auto params = xa_air_blk_params(blk);
    const auto nparams = xa_air_opt_subst_params(params, subst);
    const auto nblk = [&]() -> AlVal {
      if (al_eq(ninsts, insts) && al_eq(nterm, term) && al_eq(nparams, params)) {
        return blk;
      } else {
        return xa_air_mk_blk(
          xa_air_blk_id(blk),
          xa_air_blk_name(blk),
          nparams,
          ninsts,
          nterm,
          xa_air_blk_attrs(blk)
        );
      }
    }();
    return xa_air_opt_apply_subst_blks(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      subst,
      al_cons(nblk, acc)
    );
  }
}

/// Copies all entries of `src` (key list `ks`) into a fresh unique `!map` `dst`.
// !unique: dst: !map, -> !map
[[nodiscard]] AlMap xa_air_copy_to_umap(auto ks, auto src, AlMap dst) {
  if (al_is_null(ks)) {
    return dst;
  } else {
    return xa_air_copy_to_umap(
      al_tail(ks),
      src,
      al_put(dst, al_head(ks), al_get(src, al_head(ks)))
    );
  }
}

/// Unified in-place `!map` builder for `xa-air-opt-rebuild-blks-loop` and `xa-air-opt-rebuild-vt-loop` (`full-p`:
/// renumber blocks + build `blkidx`, else check `bid == b` and return `(valtbl valord)` or `nil`).
// local
// !unique: valtbl: !map, blkidx: !map
[[nodiscard]] AlVal xa_air_opt_rebuild_u(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto full_p, auto blk_acc, auto bparams, int64_t cur_b, auto insts, int64_t i, int64_t ni, auto dsts, auto iop, auto ifacts, AlMap valtbl, auto valord_rev, int64_t vid, AlMap blkidx) {
  if (al_is_pair(dsts)) {
    const auto d = al_head(dsts);
    return xa_air_opt_rebuild_u(
      blocks,
      b,
      nb,
      full_p,
      blk_acc,
      nullptr,
      cur_b,
      insts,
      i,
      ni,
      al_tail(dsts),
      iop,
      ifacts,
      al_put(valtbl, al_head(d), al_list(vid, al_head(al_tail(d)), ifacts, cur_b, al_fx_sub(i, int64_t{1}), iop)),
      al_cons(al_head(d), valord_rev),
      al_fx_add(vid, int64_t{1}),
      blkidx
    );
  } else if (al_is_pair(bparams)) {
    const auto p = al_head(bparams);
    return xa_air_opt_rebuild_u(
      blocks,
      b,
      nb,
      full_p,
      blk_acc,
      al_tail(bparams),
      cur_b,
      insts,
      i,
      ni,
      nullptr,
      nullptr,
      nullptr,
      al_put(valtbl, al_head(p), al_list(vid, al_head(al_tail(p)), al_nth(int64_t{2}, p), cur_b, int64_t{-1}, "param")),
      al_cons(al_head(p), valord_rev),
      al_fx_add(vid, int64_t{1}),
      blkidx
    );
  } else if (i < ni) {
    const auto ins = al_vec_ref(insts, i);
    const auto ds = xa_air_inst_dsts(ins);
    if (al_is_null(ds)) {
      return xa_air_opt_rebuild_u(
        blocks,
        b,
        nb,
        full_p,
        blk_acc,
        nullptr,
        cur_b,
        insts,
        al_fx_add(i, int64_t{1}),
        ni,
        nullptr,
        nullptr,
        nullptr,
        valtbl,
        valord_rev,
        vid,
        blkidx
      );
    } else {
      const auto op = xa_air_inst_op(ins);
      const auto facts = xa_air_inst_facts(ins);
      const auto d0 = al_head(ds);
      if (al_is_null(al_tail(ds))) {
        return xa_air_opt_rebuild_u(
          blocks,
          b,
          nb,
          full_p,
          blk_acc,
          nullptr,
          cur_b,
          insts,
          al_fx_add(i, int64_t{1}),
          ni,
          nullptr,
          nullptr,
          nullptr,
          al_put(valtbl, al_head(d0), al_list(vid, al_head(al_tail(d0)), facts, cur_b, i, op)),
          al_cons(al_head(d0), valord_rev),
          al_fx_add(vid, int64_t{1}),
          blkidx
        );
      } else {
        return xa_air_opt_rebuild_u(
          blocks,
          b,
          nb,
          full_p,
          blk_acc,
          nullptr,
          cur_b,
          insts,
          al_fx_add(i, int64_t{1}),
          ni,
          ds,
          op,
          facts,
          valtbl,
          valord_rev,
          vid,
          blkidx
        );
      }
    }
  } else if (b >= nb) {
    if (al_truthy(full_p)) {
      return al_list(xa_air_list_to_vec(al_reverse(blk_acc)), valtbl, al_reverse(valord_rev), blkidx);
    } else {
      return al_list(valtbl, al_reverse(valord_rev));
    }
  } else {
    const auto blk0 = al_vec_ref(blocks, b);
    const auto bid = xa_air_blk_id(blk0);
    if ((!al_truthy(full_p)) && (!(al_equal(bid, b)))) {
      return nullptr;
    } else {
      const auto bname = xa_air_blk_name(blk0);
      const auto bps = xa_air_blk_params(blk0);
      const auto is = xa_air_blk_insts(blk0);
      const auto nblk = al_if(((!al_truthy(full_p)) || (bid == b)), [&]() { return blk0; }, [&]() { return xa_air_mk_blk(b, bname, bps, is, xa_air_blk_term(blk0), xa_air_blk_attrs(blk0)); });
      return xa_air_opt_rebuild_u(
        blocks,
        al_fx_add(b, int64_t{1}),
        nb,
        full_p,
        al_if(al_truthy(full_p), [&]() { return al_cons(nblk, blk_acc); }, [&]() { return nullptr; }),
        bps,
        b,
        is,
        int64_t{0},
        al_len(is),
        nullptr,
        nullptr,
        nullptr,
        valtbl,
        valord_rev,
        vid,
        al_if(al_truthy(full_p), [&]() { return al_put(blkidx, bname, b); }, [&]() { return blkidx; })
      );
    }
  }
}

/// Renumbers blocks contiguously from 0 while rebuilding blkidx, valtbl, and valord.
[[nodiscard]] AlVal xa_air_opt_rebuild_blks_loop(auto blocks, auto b, auto nb, auto blk_acc, auto valtbl, auto valord_rev, auto vid, auto blkidx) {
  return xa_air_opt_rebuild_u(
    al_narrow<std::vector<AlVal>>(blocks),
    al_narrow<int64_t>(b),
    al_narrow<int64_t>(nb),
    true,
    blk_acc,
    nullptr,
    al_narrow<int64_t>(b),
    nullptr,
    int64_t{0},
    int64_t{0},
    nullptr,
    nullptr,
    nullptr,
    al_if((al_len(valtbl) == int64_t{0}), [&]() { return AlMap{}; }, [&]() { return xa_air_copy_to_umap(al_map_keys(valtbl), valtbl, {}); }),
    valord_rev,
    al_narrow<int64_t>(vid),
    al_if((al_len(blkidx) == int64_t{0}), [&]() { return AlMap{}; }, [&]() { return xa_air_copy_to_umap(al_map_keys(blkidx), blkidx, {}); })
  );
}

/// Reconstructs an AIR function record with fresh valtbl, valord, and blkidx after IR rewrites.
[[nodiscard]] AlVal xa_air_opt_rebuild_fn(auto fn, auto blocks) {
  const auto bi = xa_air_opt_rebuild_u(
    al_narrow<std::vector<AlVal>>(blocks),
    int64_t{0},
    al_len(blocks),
    true,
    nullptr,
    nullptr,
    int64_t{0},
    nullptr,
    int64_t{0},
    int64_t{0},
    nullptr,
    nullptr,
    nullptr,
    {},
    nullptr,
    int64_t{0},
    {}
  );
  return xa_air_mk_fn(
    xa_air_fn_name(fn),
    xa_air_fn_params(fn),
    xa_air_fn_rets(fn),
    xa_air_fn_effects(fn),
    xa_air_fn_caps(fn),
    al_nth(int64_t{0}, bi),
    al_nth(int64_t{1}, bi),
    al_nth(int64_t{2}, bi),
    al_nth(int64_t{3}, bi),
    xa_air_fn_attrs(fn)
  );
}

/// The valtbl and valord walk of xa-air-opt-rebuild-blks-loop for blocks already numbered by position; returns
/// `(valtbl valord)`, or nil as soon as a block's id differs from its index.
[[nodiscard]] AlVal xa_air_opt_rebuild_vt_loop(auto blocks, int64_t b, int64_t nb, auto valtbl, auto valord_rev, int64_t vid) {
  return xa_air_opt_rebuild_u(
    al_narrow<std::vector<AlVal>>(blocks),
    b,
    nb,
    nullptr,
    nullptr,
    nullptr,
    b,
    nullptr,
    int64_t{0},
    int64_t{0},
    nullptr,
    nullptr,
    nullptr,
    al_if((al_len(valtbl) == int64_t{0}), [&]() { return AlMap{}; }, [&]() { return xa_air_copy_to_umap(al_map_keys(valtbl), valtbl, {}); }),
    valord_rev,
    vid,
    {}
  );
}

/// xa-air-opt-rebuild-fn for blocks whose `blkidx` (name -> index) is already known, as after pruning: rebuilds only
/// valtbl and valord, falling back to the full rebuild when a block id does not match its position.
[[nodiscard]] AlVal xa_air_opt_rebuild_fn_bi(auto fn, auto blocks, auto blkidx) {
  const auto vr = xa_air_opt_rebuild_u(
    al_narrow<std::vector<AlVal>>(blocks),
    int64_t{0},
    al_len(blocks),
    nullptr,
    nullptr,
    nullptr,
    int64_t{0},
    nullptr,
    int64_t{0},
    int64_t{0},
    nullptr,
    nullptr,
    nullptr,
    {},
    nullptr,
    int64_t{0},
    {}
  );
  if (al_is_null(vr)) {
    return xa_air_opt_rebuild_fn(fn, blocks);
  } else {
    return xa_air_mk_fn(
      xa_air_fn_name(fn),
      xa_air_fn_params(fn),
      xa_air_fn_rets(fn),
      xa_air_fn_effects(fn),
      xa_air_fn_caps(fn),
      blocks,
      al_nth(int64_t{0}, vr),
      al_nth(int64_t{1}, vr),
      blkidx,
      xa_air_fn_attrs(fn)
    );
  }
}

/// Fast RPO-only CFG helper (skips preds, in-edges, htargets, and idom)
/// Fast fixnum membership check over a short list of block IDs.
[[nodiscard]] AlVal xa_air_opt_int_in_list_p(auto x, auto xs) {
  if (al_is_null(xs)) {
    return nullptr;
  } else if (al_head(xs) == x) {
    return true;
  } else {
    return xa_air_opt_int_in_list_p(x, al_tail(xs));
  }
}

/// Populates a hash set from a list of block IDs when a block exceeds the linear dedup threshold.
[[nodiscard]] AlVal xa_air_opt_ints_to_map(auto xs, auto m) {
  if (al_is_null(xs)) {
    return m;
  } else {
    return xa_air_opt_ints_to_map(al_tail(xs), al_put(m, al_head(xs), true));
  }
}

/// Scans terminator or h.catch.enter operands for blk-ref and sw-arm targets, deduplicating in first-seen order.
[[nodiscard]] AlVal xa_air_opt_blk_succs_args(auto args, auto blkidx, auto acc, auto seen, auto cnt) {
  if (al_is_null(args)) {
    return al_list(acc, seen, cnt);
  } else {
    const auto a = al_head(args);
    const auto tag = al_if(al_is_pair(a), [&]() { return al_head(a); }, [&]() { return nullptr; });
    const auto bid = [&]() -> AlVal {
      if (al_eq(tag, al_sym("blk-ref"))) {
        return al_get(blkidx, al_nth(int64_t{1}, a));
      } else if (al_eq(tag, al_sym("sw-arm"))) {
        const auto bref = al_nth(int64_t{2}, a);
        if (al_is_pair(bref) && al_eq(al_head(bref), al_sym("blk-ref"))) {
          return al_get(blkidx, al_nth(int64_t{1}, bref));
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(bid)) {
      return xa_air_opt_blk_succs_args(al_tail(args), blkidx, acc, seen, cnt);
    } else if (al_is_null(seen)) {
      if (al_truthy(xa_air_opt_int_in_list_p(bid, acc))) {
        return xa_air_opt_blk_succs_args(al_tail(args), blkidx, acc, nullptr, cnt);
      } else {
        const auto nacc = al_cons(bid, acc);
        const auto ncnt = al_fx_add(cnt, int64_t{1});
        const auto nseen = al_if((ncnt >= int64_t{8}), [&]() { return xa_air_opt_ints_to_map(nacc, AlMap{}); }, [&]() { return nullptr; });
        return xa_air_opt_blk_succs_args(al_tail(args), blkidx, nacc, nseen, ncnt);
      }
    } else if (al_has(seen, bid)) {
      return xa_air_opt_blk_succs_args(al_tail(args), blkidx, acc, seen, cnt);
    } else {
      return xa_air_opt_blk_succs_args(
        al_tail(args),
        blkidx,
        al_cons(bid, acc),
        al_put(seen, bid, true),
        al_fx_add(cnt, int64_t{1})
      );
    }
  }
}

/// Scans block instructions for h.catch.enter and h.case targets without allocating per-block maps.
[[nodiscard]] AlVal xa_air_opt_blk_succs_insts(auto insts, auto i, auto n, auto blkidx, auto acc, auto seen, auto cnt) {
  if (i >= n) {
    return acc;
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op = xa_air_inst_op(ins);
    if (al_equal(op, "h.catch.enter") ||
      al_eq(op, al_sym("h.catch.enter")) ||
      al_equal(op, "h.case") ||
      al_eq(op, al_sym("h.case"))) {
      const auto res = xa_air_opt_blk_succs_args(xa_air_inst_args(ins), blkidx, acc, seen, cnt);
      return xa_air_opt_blk_succs_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        blkidx,
        al_nth(int64_t{0}, res),
        al_nth(int64_t{1}, res),
        al_nth(int64_t{2}, res)
      );
    } else {
      return xa_air_opt_blk_succs_insts(insts, al_fx_add(i, int64_t{1}), n, blkidx, acc, seen, cnt);
    }
  }
}

/// Checks whether any instruction in insts[i..n) is an h.case body-level dispatch.
// local
[[nodiscard]] bool xa_air_opt_insts_has_hcase_p(std::vector<AlVal> insts, int64_t i, int64_t n) {
  if (i >= n) {
    return false;
  } else {
    const auto op = xa_air_inst_op(al_vec_ref(insts, i));
    if (al_equal(op, "h.case") || al_eq(op, al_sym("h.case"))) {
      return true;
    } else {
      return xa_air_opt_insts_has_hcase_p(insts, al_fx_add(i, int64_t{1}), n);
    }
  }
}

/// Checks whether any block in `rpo` contains an h.case instruction whose arm targets must remain live.
[[nodiscard]] bool xa_air_opt_rpo_has_hcase_p(auto rpo, std::vector<AlVal> blocks) {
  if (al_is_null(rpo)) {
    return false;
  } else {
    const auto insts = xa_air_blk_insts(al_vec_ref(blocks, al_head(rpo)));
    if (xa_air_opt_insts_has_hcase_p(insts, int64_t{0}, al_len(insts))) {
      return true;
    } else {
      return xa_air_opt_rpo_has_hcase_p(al_tail(rpo), blocks);
    }
  }
}

/// True for a packed `f64` / `f32` vector setter routine (in place or copying): it reads only the `f64` payload of its
/// lane value (the third argument) and stores it raw.
[[nodiscard]] AlVal xa_air_opt_fset_rt_p(auto rtn) {
  return (al_equal(rtn, "rt_fbip_f64_vec_set") ||
    al_equal(rtn, "rt_b_f64_vec_set") ||
    al_equal(rtn, "rt_fbip_f32_vec_set") ||
    al_equal(rtn, "rt_b_f32_vec_set") ||
    al_equal(rtn, "rt_ffi_write_f64") ||
    al_equal(rtn, "rt_ffi_write_f32"));
}

/// The set `ok` of value names plus every `val` parameter of a reachable non-entry block that each reachable incoming
/// terminator edge feeds a name of the result: the greatest fixpoint over the reachable parameter graph, so a
/// loop-carried parameter fed only by itself and `ok` names joins it while unreachable blocks and dead cycles never do.
/// `bps` maps block names to parameter lists. A function with an `h.case` or `h.catch.enter` (whose targets take values
/// outside terminator edges) or a `handler` block gets `ok` unchanged.
[[nodiscard]] AlVal xa_air_opt_edge_fed_params(auto blocks, auto nb, auto bps, auto ok) {
  if ((nb <= int64_t{1}) ||
    al_truthy(xa_air_opt_efp_bail_p(blocks, int64_t{0}, nb)) ||
    al_truthy(xa_air_opt_has_handler_p(blocks, int64_t{0}, nb))) {
    return ok;
  } else {
    const auto rpo = xa_air_opt_rpo_dense(
      blocks,
      xa_air_opt_efp_bidx(blocks, int64_t{0}, nb, AlMap{}),
      nullptr,
      nullptr
    );
    const auto cs = xa_air_opt_efp_cands(rpo, blocks, ok, AlMap{});
    if (al_len(cs) == int64_t{0}) {
      return ok;
    } else {
      const auto inc = xa_air_opt_efp_incoming(rpo, blocks, bps, AlMap{});
      return xa_air_opt_efp_merge(
        al_map_keys(cs),
        xa_air_opt_efp_fix(al_map_keys(cs), cs, inc, ok, nullptr),
        ok
      );
    }
  }
}

/// Block-name to index map over `blocks` from `b` to `nb`.
// local
[[nodiscard]] AlVal xa_air_opt_efp_bidx(auto blocks, auto b, auto nb, auto acc) {
  if (b >= nb) {
    return acc;
  } else {
    return xa_air_opt_efp_bidx(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      al_put(acc, xa_air_blk_name(al_vec_ref(blocks, b)), b)
    );
  }
}

/// True when a block of `blocks` from `b` holds an `h.case` or `h.catch.enter`.
// local
[[nodiscard]] AlVal xa_air_opt_efp_bail_p(auto blocks, auto b, auto nb) {
  if (b >= nb) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto ins = xa_air_blk_insts(al_vec_ref(blocks, b));
    return al_or(
      xa_air_opt_insts_has_hcase_p(ins, int64_t{0}, al_len(ins)),
      [&]() -> AlVal {
        return xa_air_opt_efp_catch_p(ins, int64_t{0});
      }
    );
  }())) {
    return true;
  } else {
    return xa_air_opt_efp_bail_p(blocks, al_fx_add(b, int64_t{1}), nb);
  }
}

/// True when an instruction of `ins` from `i` is an `h.catch.enter`.
// local
[[nodiscard]] AlVal xa_air_opt_efp_catch_p(auto ins, auto i) {
  if (i >= al_len(ins)) {
    return nullptr;
  } else if (al_equal(al_str(xa_air_inst_op(al_vec_ref(ins, i))), "h.catch.enter")) {
    return true;
  } else {
    return xa_air_opt_efp_catch_p(ins, al_fx_add(i, int64_t{1}));
  }
}

/// The `val` parameters of reachable non-entry blocks in `rpo` not in `ok`, as a set.
// local
[[nodiscard]] AlVal xa_air_opt_efp_cands(auto rpo, auto blocks, auto ok, auto acc) {
  if (al_is_null(rpo)) {
    return acc;
  } else if (al_head(rpo) == int64_t{0}) {
    return xa_air_opt_efp_cands(al_tail(rpo), blocks, ok, acc);
  } else {
    return xa_air_opt_efp_cands(
      al_tail(rpo),
      blocks,
      ok,
      xa_air_opt_efp_cand_ps(xa_air_blk_params(al_vec_ref(blocks, al_head(rpo))), ok, acc)
    );
  }
}

/// xa-air-opt-efp-cands over one parameter list.
// local
[[nodiscard]] AlVal xa_air_opt_efp_cand_ps(auto ps, auto ok, auto acc) {
  if (al_is_null(ps)) {
    return acc;
  } else if (al_equal(al_str(al_nth(int64_t{1}, al_head(ps))), "val") &&
    (!(al_has(ok, al_nth(int64_t{0}, al_head(ps)))))) {
    return xa_air_opt_efp_cand_ps(
      al_tail(ps),
      ok,
      al_put(acc, al_nth(int64_t{0}, al_head(ps)), true)
    );
  } else {
    return xa_air_opt_efp_cand_ps(al_tail(ps), ok, acc);
  }
}

/// Map of each parameter to the operands the terminator edges of reachable blocks `rpo` pass it (`bps`: block parameters).
// local
[[nodiscard]] AlVal xa_air_opt_efp_incoming(auto rpo, auto blocks, auto bps, auto acc) {
  if (al_is_null(rpo)) {
    return acc;
  } else {
    const auto term = xa_air_blk_term(al_vec_ref(blocks, al_head(rpo)));
    return xa_air_opt_efp_incoming(
      al_tail(rpo),
      blocks,
      bps,
      al_if(al_is_null(term), [&]() { return acc; }, [&]() { return xa_air_opt_efp_ops(xa_air_term_args(term), bps, acc); })
    );
  }
}

/// Adds the edges of a terminator operand list `ops` (`blk-ref`, also inside `sw-arm`) to the incoming map `acc`.
// local
[[nodiscard]] AlVal xa_air_opt_efp_ops(auto ops, auto bps, auto acc) {
  if (al_is_null(ops)) {
    return acc;
  } else {
    const auto o = al_head(ops);
    if (al_is_pair(o) && al_eq(al_head(o), al_sym("blk-ref"))) {
      return xa_air_opt_efp_ops(
        al_tail(ops),
        bps,
        xa_air_opt_efp_edge(al_nth(int64_t{2}, o), al_get(bps, al_nth(int64_t{1}, o)), acc)
      );
    } else if (al_is_pair(o) && al_eq(al_head(o), al_sym("sw-arm"))) {
      return xa_air_opt_efp_ops(al_cons(al_nth(int64_t{2}, o), al_tail(ops)), bps, acc);
    } else {
      return xa_air_opt_efp_ops(al_tail(ops), bps, acc);
    }
  }
}

/// Adds each edge argument of `args` to the incoming operands of its parameter in `ps`; a parameter left without an
/// argument gets a nil operand, which no name matches.
// local
[[nodiscard]] AlVal xa_air_opt_efp_edge(auto args, auto ps, auto acc) {
  if (!al_is_pair(ps)) {
    return acc;
  } else {
    const auto p = al_nth(int64_t{0}, al_head(ps));
    return xa_air_opt_efp_edge(
      al_if(al_is_pair(args), [&]() { return al_tail(args); }, [&]() { return nullptr; }),
      al_tail(ps),
      al_put(acc, p, al_cons(al_if(al_is_pair(args), [&]() { return al_head(args); }, [&]() { return nullptr; }), al_get(acc, p)))
    );
  }
}

/// True when every operand of `ops` is a variable named in `ok` or in the candidate set `cs`.
// local
[[nodiscard]] AlVal xa_air_opt_efp_all_p(auto ops, auto cs, auto ok) {
  if (al_is_null(ops)) {
    return true;
  } else if (al_is_pair(al_head(ops)) &&
    al_eq(al_head(al_head(ops)), al_sym("var")) &&
    (al_has(ok, al_nth(int64_t{1}, al_head(ops))) ||
      al_has(cs, al_nth(int64_t{1}, al_head(ops))))) {
    return xa_air_opt_efp_all_p(al_tail(ops), cs, ok);
  } else {
    return nullptr;
  }
}

/// Greatest fixpoint: drops from `cs` each candidate of `ks` without incoming edges or with an incoming operand outside
/// `ok` and `cs`, rescanning until a pass drops nothing (`chg`). Returns the final candidate set.
// local
[[nodiscard]] AlVal xa_air_opt_efp_fix(auto ks, auto cs, auto inc, auto ok, auto chg) {
  if (al_is_null(ks)) {
    if (al_truthy(chg)) {
      return xa_air_opt_efp_fix(al_map_keys(cs), cs, inc, ok, nullptr);
    } else {
      return cs;
    }
  } else if (al_truthy([&]() -> AlVal {
    const auto ops = al_get(inc, al_head(ks));
    return al_and(al_is_pair(ops), [&]() -> AlVal { return xa_air_opt_efp_all_p(ops, cs, ok); });
  }())) {
    return xa_air_opt_efp_fix(al_tail(ks), cs, inc, ok, chg);
  } else {
    return xa_air_opt_efp_fix(al_tail(ks), al_del(cs, al_head(ks)), inc, ok, true);
  }
}

/// `ok` plus the names of `ks` that the final candidate set `cs` holds.
// local
[[nodiscard]] AlVal xa_air_opt_efp_merge(auto ks, auto cs, auto ok) {
  if (al_is_null(ks)) {
    return ok;
  } else if (al_has(cs, al_head(ks))) {
    return xa_air_opt_efp_merge(al_tail(ks), cs, al_put(ok, al_head(ks), true));
  } else {
    return xa_air_opt_efp_merge(al_tail(ks), cs, ok);
  }
}

/// Checks in O(B) whether any block carries the "handler" attribute (required for h.catch.enter targets).
[[nodiscard]] AlVal xa_air_opt_has_handler_p(auto blocks, auto b, auto nb) {
  if (b >= nb) {
    return nullptr;
  } else if (al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(al_vec_ref(blocks, b)), "handler"))) {
    return true;
  } else {
    return xa_air_opt_has_handler_p(blocks, al_fx_add(b, int64_t{1}), nb);
  }
}

/// Successor IDs of terminator operands with at most two distinct `blk-ref` targets (the `jump` / `br` shapes),
/// exactly as xa-air-opt-blk-succs-args lists them, without its bookkeeping tuple; 'slow for a `sw-arm` or a third
/// distinct target.
[[nodiscard]] AlVal xa_air_opt_blk_succs_2(auto args, auto blkidx, auto s1, auto s2) {
  if (al_is_null(args)) {
    if (al_is_null(s1)) {
      return nullptr;
    } else if (al_is_null(s2)) {
      return al_list(s1);
    } else {
      return al_list(s1, s2);
    }
  } else {
    const auto a = al_head(args);
    const auto tag = al_if(al_is_pair(a), [&]() { return al_head(a); }, [&]() { return nullptr; });
    if (al_eq(tag, al_sym("blk-ref"))) {
      const auto bid = al_get(blkidx, al_nth(int64_t{1}, a));
      if (al_is_null(bid)) {
        return xa_air_opt_blk_succs_2(al_tail(args), blkidx, s1, s2);
      } else if (al_is_null(s1)) {
        return xa_air_opt_blk_succs_2(al_tail(args), blkidx, bid, nullptr);
      } else if (bid == s1) {
        return xa_air_opt_blk_succs_2(al_tail(args), blkidx, s1, s2);
      } else if (al_is_null(s2)) {
        return xa_air_opt_blk_succs_2(al_tail(args), blkidx, s1, bid);
      } else if (bid == s2) {
        return xa_air_opt_blk_succs_2(al_tail(args), blkidx, s1, s2);
      } else {
        return al_sym("slow");
      }
    } else if (al_eq(tag, al_sym("sw-arm"))) {
      return al_sym("slow");
    } else {
      return xa_air_opt_blk_succs_2(al_tail(args), blkidx, s1, s2);
    }
  }
}

/// Collects a block's deduplicated successor IDs from its terminator and (only when scan-insts-p) h.catch.enter ops.
[[nodiscard]] AlVal xa_air_opt_blk_succs_opt(auto blk, auto blkidx, auto scan_insts_p) {
  const auto term = al_if(al_truthy(scan_insts_p), [&]() { return nullptr; }, [&]() { return xa_air_blk_term(blk); });
  const auto fast = al_if((al_truthy(scan_insts_p) || al_is_null(blkidx) || al_is_null(term)), [&]() { return al_sym("slow"); }, [&]() { return xa_air_opt_blk_succs_2(xa_air_term_args(term), blkidx, nullptr, nullptr); });
  if (!(al_eq(fast, al_sym("slow")))) {
    return fast;
  } else {
    return xa_air_opt_blk_succs_gen(blk, blkidx, scan_insts_p);
  }
}

/// General case of xa-air-opt-blk-succs-opt.
[[nodiscard]] AlVal xa_air_opt_blk_succs_gen(auto blk, auto blkidx, auto scan_insts_p) {
  if (al_is_null(blkidx)) {
    return nullptr;
  } else {
    const auto term = xa_air_blk_term(blk);
    const auto tres = al_if(al_is_null(term), [&]() { return nullptr; }, [&]() { return xa_air_opt_blk_succs_args(xa_air_term_args(term), blkidx, nullptr, nullptr, int64_t{0}); });
    const auto acc0 = al_if(al_is_null(tres), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{0}, tres); });
    const auto seen0 = al_if(al_is_null(tres), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{1}, tres); });
    const auto cnt0 = al_if(al_is_null(tres), [&]() { return int64_t{0}; }, [&]() { return al_nth(int64_t{2}, tres); });
    const auto acc = [&]() -> AlVal {
      if (al_truthy(scan_insts_p)) {
        const auto insts = xa_air_blk_insts(blk);
        return xa_air_opt_blk_succs_insts(insts, int64_t{0}, al_len(insts), blkidx, acc0, seen0, cnt0);
      } else {
        return acc0;
      }
    }();
    if (al_is_null(acc) || al_is_null(al_tail(acc))) {
      return acc;
    } else {
      return al_reverse(acc);
    }
  }
}

/// Collects a block's deduplicated successor IDs directly from its terminator and any h.catch.enter ops.
[[nodiscard]] AlVal xa_air_opt_blk_succs(auto blk, auto blkidx) {
  return xa_air_opt_blk_succs_opt(blk, blkidx, true);
}

/// Maps each reachable block ID in an RPO list to its 0-based RPO rank using direct map updates.
// !unique: m: !map, -> !map
[[nodiscard]] AlMap xa_air_opt_build_rpo_num(auto rpo, auto idx, AlMap m) {
  if (al_is_null(rpo)) {
    return m;
  } else {
    return xa_air_opt_build_rpo_num(
      al_tail(rpo),
      al_fx_add(idx, int64_t{1}),
      al_put(m, al_head(rpo), idx)
    );
  }
}

/// Fills a dense RPO rank table in place: slot `b` holds block `b`'s rank (-1 when unreachable) and the last slot the
/// number of reachable blocks.
// local
// !unique: v: !i64-vec, -> !i64-vec
[[nodiscard]] std::vector<int64_t> xa_air_opt_rn_fill(auto rpo, int64_t idx, std::vector<int64_t> v) {
  if (al_is_null(rpo)) {
    return al_vec_set(v, al_fx_sub(al_len(v), int64_t{1}), idx);
  } else {
    return xa_air_opt_rn_fill(
      al_tail(rpo),
      al_fx_add(idx, int64_t{1}),
      al_vec_set(v, al_head(rpo), idx)
    );
  }
}

/// RPO rank table of the reachable blocks `rpo` of an `nb`-block CFG: the dense table of xa-air-opt-rn-fill up to the
/// dense cap, else the block -> rank map. Read it only through xa-air-opt-rn-get, -has and -count.
[[nodiscard]] AlVal xa_air_opt_rpo_rank(auto rpo, int64_t nb) {
  if (nb <= xa_air_opt_dense_cap()) {
    return xa_air_opt_rn_fill(
      rpo,
      int64_t{0},
      al_i64_vec_make(al_fx_add(nb, int64_t{1}), int64_t{-1})
    );
  } else {
    return xa_air_opt_build_rpo_num(rpo, int64_t{0}, {});
  }
}

/// RPO rank of block `b` in a rank table, or nil when `b` is unreachable or not a block of the table's CFG.
[[nodiscard]] AlVal xa_air_opt_rn_get(auto rn, auto b) {
  if (al_is_vec(rn)) {
    if (al_is_int(b) && (b >= int64_t{0}) && (b < al_fx_sub(al_len(rn), int64_t{1}))) {
      const auto r = al_vec_ref(rn, b);
      if (r < int64_t{0}) {
        return nullptr;
      } else {
        return r;
      }
    } else {
      return nullptr;
    }
  } else {
    return al_get(rn, b);
  }
}

/// True when block `b` is reachable in a rank table.
[[nodiscard]] AlVal xa_air_opt_rn_has(auto rn, auto b) {
  if (al_is_vec(rn)) {
    return (!(al_is_null(xa_air_opt_rn_get(rn, b))));
  } else {
    return al_has(rn, b);
  }
}

/// Number of reachable blocks recorded in a rank table.
[[nodiscard]] AlVal xa_air_opt_rn_count(auto rn) {
  if (al_is_vec(rn)) {
    return al_vec_ref(rn, al_fx_sub(al_len(rn), int64_t{1}));
  } else {
    return al_len(rn);
  }
}

/// The block -> rank map of a rank table, for consumers outside this module (dominator construction).
[[nodiscard]] AlVal xa_air_opt_rn_map(auto rpo, auto rn) {
  if (al_is_vec(rn)) {
    return xa_air_opt_build_rpo_num(rpo, int64_t{0}, {});
  } else {
    return rn;
  }
}

/// Successor list of block `s`: computed from the block when `succs` is nil, else read from the precomputed table (a
/// vector of successor lists indexed by block id, or a block -> successors map).
[[nodiscard]] AlVal xa_air_opt_succs_at(auto succs, auto s, auto blocks, auto blkidx, auto scan_insts_p) {
  if (al_is_null(succs)) {
    return xa_air_opt_blk_succs_opt(al_vec_ref(blocks, s), blkidx, scan_insts_p);
  } else if (al_is_vec(succs)) {
    return al_vec_ref(succs, s);
  } else {
    return al_get(succs, s);
  }
}

/// Iterative postorder DFS with dense visitation marks. The current cursor stays in arguments;
/// a saved frame whose last successor is being visited needs only its block ID.
// local
// !unique: seen: !i64-vec
[[nodiscard]] AlVal xa_air_opt_rpo_dfs_dense(auto b, auto edges, auto parents, std::vector<int64_t> seen, auto post, auto blocks, auto blkidx, auto scan_insts_p, auto succs) {
  if (al_is_null(edges)) {
    const auto next = al_cons(b, post);
    if (al_is_null(parents)) {
      return next;
    } else {
      const auto frame = al_head(parents);
      if (al_is_pair(frame)) {
        return xa_air_opt_rpo_dfs_dense(
          al_head(frame),
          al_tail(frame),
          al_tail(parents),
          seen,
          next,
          blocks,
          blkidx,
          scan_insts_p,
          succs
        );
      } else {
        return xa_air_opt_rpo_dfs_dense(
          frame,
          nullptr,
          al_tail(parents),
          seen,
          next,
          blocks,
          blkidx,
          scan_insts_p,
          succs
        );
      }
    }
  } else {
    const auto s = al_head(edges);
    const auto more = al_tail(edges);
    if (al_vec_ref(seen, s) == int64_t{0}) {
      const auto ss = xa_air_opt_succs_at(succs, s, blocks, blkidx, scan_insts_p);
      return xa_air_opt_rpo_dfs_dense(
        s,
        ss,
        al_cons(al_if(al_is_null(more), [&]() { return b; }, [&]() { return al_cons(b, more); }), parents),
        al_vec_set(seen, s, int64_t{1}),
        post,
        blocks,
        blkidx,
        scan_insts_p,
        succs
      );
    } else {
      return xa_air_opt_rpo_dfs_dense(
        b,
        more,
        parents,
        seen,
        post,
        blocks,
        blkidx,
        scan_insts_p,
        succs
      );
    }
  }
}

/// For large CFGs, build a sparse successor table instead of copying a large visitation vector in Stage 0.
// local
[[nodiscard]] AlVal xa_air_opt_rpo_succs(auto blocks, auto b, auto nb, auto blkidx, auto scan_insts_p, auto acc) {
  if (b >= nb) {
    return acc;
  } else {
    const auto ss = xa_air_opt_blk_succs_opt(al_vec_ref(blocks, b), blkidx, scan_insts_p);
    return xa_air_opt_rpo_succs(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      blkidx,
      scan_insts_p,
      al_if(al_is_null(ss), [&]() { return acc; }, [&]() { return al_put(acc, b, ss); })
    );
  }
}

/// Largest block or value count given a dense in-place `!i64-vec` scratch table: 4000 slots (32000 bytes) stay below the
/// 32 KiB young-generation object limit, and bound the whole-vector copy each `i64-vec-set` makes in the Stage-0 VM.
[[nodiscard]] int64_t xa_air_opt_dense_cap() {
  return int64_t{4000};
}

/// Start RPO at entry, with bounded dense scratch space and a sparse fallback for larger CFGs.
[[nodiscard]] AlVal xa_air_opt_rpo_dense(auto blocks, auto blkidx, auto scan_insts_p, auto succs) {
  const auto nb = al_len(blocks);
  if (nb <= int64_t{0}) {
    return nullptr;
  } else {
    const auto s0 = xa_air_opt_succs_at(succs, int64_t{0}, blocks, blkidx, scan_insts_p);
    if (al_is_null(s0)) {
      return al_list(int64_t{0});
    } else if (nb <= xa_air_opt_dense_cap()) {
      return xa_air_opt_rpo_dfs_dense(
        int64_t{0},
        s0,
        nullptr,
        al_vec_set(al_i64_vec_make(nb, int64_t{0}), int64_t{0}, int64_t{1}),
        nullptr,
        blocks,
        blkidx,
        scan_insts_p,
        succs
      );
    } else {
      const auto sm = [&]() -> AlVal {
        if (al_is_null(succs)) {
          return xa_air_opt_rpo_succs(
            blocks,
            int64_t{1},
            nb,
            blkidx,
            scan_insts_p,
            al_put(AlMap{}, int64_t{0}, s0)
          );
        } else {
          return succs;
        }
      }();
      return xa_air_v_dfs_rpo_loop(
        al_list(al_cons(int64_t{0}, s0)),
        al_put(AlMap{}, int64_t{0}, true),
        nullptr,
        sm
      );
    }
  }
}

/// Computes reachable RPO ordering and block-to-RPO-rank map from entry block 0, skipping instruction scans when no handler exists.
[[nodiscard]] AlVal xa_air_opt_blks_rpo_opt(auto blocks, auto blkidx, auto has_hnd) {
  const auto rpo = xa_air_opt_rpo_dense(blocks, blkidx, has_hnd, nullptr);
  return al_cons(rpo, xa_air_opt_rpo_rank(rpo, al_len(blocks)));
}

/// Computes reachable RPO ordering and block-to-RPO-rank map from entry block 0 without full CFG/idom.
[[nodiscard]] AlVal xa_air_opt_blks_rpo(auto blocks, auto blkidx) {
  const auto has_hnd = xa_air_opt_has_handler_p(blocks, int64_t{0}, al_len(blocks));
  return xa_air_opt_blks_rpo_opt(blocks, blkidx, has_hnd);
}

/// Returns the reachable RPO block list and RPO rank map for an AIR function.
[[nodiscard]] AlVal xa_air_opt_fn_rpo(auto fn) {
  return xa_air_opt_blks_rpo(xa_air_fn_blocks(fn), xa_air_fn_blkidx(fn));
}

/// Builds full CFG tables (succs, preds, in-edges), reachable RPO order, and immediate dominators.
[[nodiscard]] AlVal xa_air_opt_blks_cfg_rpo(auto blocks, auto blkidx) {
  const auto nb = al_len(blocks);
  const auto cfg = xa_air_v_build_cfg_loop(
    blocks,
    int64_t{0},
    nb,
    blkidx,
    AlMap{},
    AlMap{},
    AlMap{},
    AlMap{},
    AlMap{}
  );
  const auto succs_m = al_nth(int64_t{1}, cfg);
  const auto preds_m = al_nth(int64_t{2}, cfg);
  const auto s0 = al_get(succs_m, int64_t{0});
  const auto rpo = xa_air_v_dfs_rpo_loop(
    al_list(al_cons(int64_t{0}, s0)),
    al_put(AlMap{}, int64_t{0}, true),
    nullptr,
    succs_m
  );
  const auto rpo_num = xa_air_opt_build_rpo_num(rpo, int64_t{0}, {});
  const auto idom = xa_air_v_compute_idom_loop(
    rpo,
    preds_m,
    al_put(AlMap{}, int64_t{0}, int64_t{0}),
    rpo_num
  );
  return al_list(cfg, rpo, rpo_num, idom);
}

/// Successor-list vector and predecessor map of blocks `b` down to 0 using `!map`, skipping catch scans without handlers.
// !unique: preds_m: !map
[[nodiscard]] AlVal xa_air_opt_pri_loop(auto blocks, int64_t b, auto blkidx, auto has_hnd, auto succ_acc, AlMap preds_m) {
  if (b < int64_t{0}) {
    return al_cons(xa_air_list_to_vec(succ_acc), preds_m);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto term = xa_air_blk_term(blk);
    const auto tedges = al_if(al_is_null(term), [&]() { return nullptr; }, [&]() { return xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, nullptr); });
    const auto alledges = [&]() -> AlVal {
      if (al_truthy(has_hnd)) {
        const auto insts = xa_air_blk_insts(blk);
        const auto cres = xa_air_v_catch_edges_insts(
          insts,
          int64_t{0},
          xa_air_v_ninsts(insts),
          blkidx,
          nullptr,
          nullptr
        );
        if (al_is_null(cres)) {
          return tedges;
        } else {
          return xa_append_fast(tedges, al_head(cres));
        }
      } else {
        return tedges;
      }
    }();
    const auto succs = xa_air_v_edges_to_succs(alledges, nullptr);
    return xa_air_opt_pri_loop(
      blocks,
      al_fx_sub(b, int64_t{1}),
      blkidx,
      has_hnd,
      al_cons(succs, succ_acc),
      xa_air_opt_add_preds_u(b, succs, preds_m)
    );
  }
}

/// `(preds-m rpo idom)` of xa-air-opt-blks-cfg-rpo (its `(nth 2 (nth 0 r))`, `(nth 1 r)` and `(nth 3 r)`), without the
/// edge, incoming-edge and handler-target tables, and with a dense RPO walk up to the dense cap.
[[nodiscard]] AlVal xa_air_opt_blks_pri(auto blocks, auto blkidx) {
  const auto nb = al_len(blocks);
  if (nb > xa_air_opt_dense_cap()) {
    const auto cr = xa_air_opt_blks_cfg_rpo(blocks, blkidx);
    return al_list(
      al_nth(int64_t{2}, al_nth(int64_t{0}, cr)),
      al_nth(int64_t{1}, cr),
      al_nth(int64_t{3}, cr)
    );
  } else {
    const auto has_hnd = xa_air_opt_has_handler_p(blocks, int64_t{0}, nb);
    const auto sp = xa_air_opt_pri_loop(blocks, al_fx_sub(nb, int64_t{1}), blkidx, has_hnd, nullptr, {});
    const auto preds_m = al_tail(sp);
    const auto rpo = xa_air_opt_rpo_dense(blocks, blkidx, has_hnd, al_head(sp));
    const auto idom = xa_air_opt_idom_dense(rpo, preds_m, nb, xa_air_opt_rpo_rank(rpo, nb));
    return al_list(preds_m, rpo, idom);
  }
}

/// Returns full CFG, RPO, and immediate-dominator tables for an AIR function.
[[nodiscard]] AlVal xa_air_opt_fn_cfg_rpo(auto fn) {
  return xa_air_opt_blks_cfg_rpo(xa_air_fn_blocks(fn), xa_air_fn_blkidx(fn));
}

/// Remaps an RPO list of old block IDs through an old-to-new ID table (a map, or the dense table of
/// xa-air-opt-idm-fill), dropping omitted blocks in O(B).
[[nodiscard]] AlVal xa_air_opt_remap_rpo(auto rpo, auto id_map, auto acc) {
  if (al_is_null(rpo)) {
    return al_reverse(acc);
  } else if (al_is_vec(id_map)) {
    const auto nid = al_vec_ref(id_map, al_head(rpo));
    return xa_air_opt_remap_rpo(
      al_tail(rpo),
      id_map,
      al_if((nid < int64_t{0}), [&]() { return acc; }, [&]() { return al_cons(nid, acc); })
    );
  } else {
    const auto nid = al_get(id_map, al_head(rpo));
    return xa_air_opt_remap_rpo(
      al_tail(rpo),
      id_map,
      al_if(al_is_null(nid), [&]() { return acc; }, [&]() { return al_cons(nid, acc); })
    );
  }
}

/// Fills the dense old -> new block ID table of a compaction that keeps block 0 and every reachable block not in
/// `absorbed` (nil for none), numbering kept blocks contiguously in index order; -1 marks a dropped block.
// local
// !unique: v: !i64-vec, -> !i64-vec
[[nodiscard]] std::vector<int64_t> xa_air_opt_idm_fill(int64_t b, int64_t nb, auto rpo_num, auto absorbed, int64_t next, std::vector<int64_t> v) {
  if (b >= nb) {
    return v;
  } else if (((b == int64_t{0}) || al_truthy(xa_air_opt_rn_has(rpo_num, b))) &&
    (al_is_null(absorbed) || (!(al_has(absorbed, b))))) {
    return xa_air_opt_idm_fill(
      al_fx_add(b, int64_t{1}),
      nb,
      rpo_num,
      absorbed,
      al_fx_add(next, int64_t{1}),
      al_vec_set(v, b, next)
    );
  } else {
    return xa_air_opt_idm_fill(al_fx_add(b, int64_t{1}), nb, rpo_num, absorbed, next, v);
  }
}

/// Old -> new block ID table for a compaction (see xa-air-opt-idm-fill): dense up to the dense cap, else the map the
/// renumbering loop built.
[[nodiscard]] AlVal xa_air_opt_idm_table(int64_t nb, auto rpo_num, auto absorbed, auto id_map) {
  if (nb <= xa_air_opt_dense_cap()) {
    return xa_air_opt_idm_fill(
      int64_t{0},
      nb,
      rpo_num,
      absorbed,
      int64_t{0},
      al_i64_vec_make(nb, int64_t{-1})
    );
  } else {
    return id_map;
  }
}

/// Initial old -> new ID map of a renumbering loop: none when xa-air-opt-idm-table rebuilds a dense table afterwards.
[[nodiscard]] AlVal xa_air_opt_idm_init(int64_t nb) {
  if (nb <= xa_air_opt_dense_cap()) {
    return nullptr;
  } else {
    return AlMap{};
  }
}

/// Retains entry block 0 and reachable blocks while renumbering contiguously and recording old-to-new IDs in one pass
/// (only into a non-nil `id-map`).
[[nodiscard]] AlVal xa_air_opt_prune_renum_loop(auto blocks, auto b, auto nb, auto rpo_num, auto next_id, auto blk_acc, auto blkidx, auto id_map) {
  if (b >= nb) {
    return al_list(xa_air_list_to_vec(al_reverse(blk_acc)), blkidx, id_map);
  } else if ((b == int64_t{0}) || al_truthy(xa_air_opt_rn_has(rpo_num, b))) {
    const auto blk0 = al_vec_ref(blocks, b);
    const auto bname = xa_air_blk_name(blk0);
    const auto nblk = [&]() -> AlVal {
      if (b == next_id) {
        return blk0;
      } else {
        return xa_air_mk_blk(
          next_id,
          bname,
          xa_air_blk_params(blk0),
          xa_air_blk_insts(blk0),
          xa_air_blk_term(blk0),
          xa_air_blk_attrs(blk0)
        );
      }
    }();
    return xa_air_opt_prune_renum_loop(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      rpo_num,
      al_fx_add(next_id, int64_t{1}),
      al_cons(nblk, blk_acc),
      al_put(blkidx, bname, next_id),
      al_if(al_is_null(id_map), [&]() { return nullptr; }, [&]() { return al_put(id_map, b, next_id); })
    );
  } else {
    return xa_air_opt_prune_renum_loop(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      rpo_num,
      next_id,
      blk_acc,
      blkidx,
      id_map
    );
  }
}

/// Drops CFG-unreachable blocks via RPO reachability and renumbers surviving blocks in-place, preserving mapped RPO.
[[nodiscard]] AlVal xa_air_opt_prune_unreachable_with_rpo(auto blocks, auto blkidx, auto rr_opt) {
  const auto nb = al_len(blocks);
  if (nb <= int64_t{1}) {
    return al_list(
      blocks,
      blkidx,
      nullptr,
      al_if((nb == int64_t{1}), [&]() { return al_list(int64_t{0}); }, [&]() { return nullptr; })
    );
  } else {
    const auto rr0 = al_if(al_is_null(rr_opt), [&]() { return xa_air_opt_blks_rpo(blocks, blkidx); }, [&]() { return rr_opt; });
    const auto rr = [&]() -> AlVal {
      if ((xa_air_opt_rn_count(al_tail(rr0)) < nb) &&
        xa_air_opt_rpo_has_hcase_p(al_head(rr0), al_narrow<std::vector<AlVal>>(blocks))) {
        return xa_air_opt_blks_rpo_opt(blocks, blkidx, true);
      } else {
        return rr0;
      }
    }();
    const auto rpo = al_head(rr);
    const auto rpo_num = al_tail(rr);
    if (xa_air_opt_rn_count(rpo_num) == nb) {
      return al_list(blocks, blkidx, nullptr, rpo);
    } else {
      const auto pr = xa_air_opt_prune_renum_loop(
        blocks,
        int64_t{0},
        nb,
        rpo_num,
        int64_t{0},
        nullptr,
        AlMap{},
        xa_air_opt_idm_init(nb)
      );
      const auto nrpo = xa_air_opt_remap_rpo(
        rpo,
        xa_air_opt_idm_table(nb, rpo_num, nullptr, al_nth(int64_t{2}, pr)),
        nullptr
      );
      return al_list(al_nth(int64_t{0}, pr), al_nth(int64_t{1}, pr), true, nrpo);
    }
  }
}

/// Prunes unreachable blocks without a precomputed RPO, returning `(blocks blkidx changed-p)`.
[[nodiscard]] AlVal xa_air_opt_prune_unreachable_core(auto blocks, auto blkidx) {
  const auto pr = xa_air_opt_prune_unreachable_with_rpo(blocks, blkidx, nullptr);
  return al_list(al_nth(int64_t{0}, pr), al_nth(int64_t{1}, pr), al_nth(int64_t{2}, pr));
}

/// Prunes unreachable blocks from an AIR function and rebuilds metadata when blocks are removed.
[[nodiscard]] AlVal xa_air_opt_prune_unreachable(auto fn) {
  const auto blocks = xa_air_fn_blocks(fn);
  const auto pr = xa_air_opt_prune_unreachable_core(blocks, xa_air_fn_blkidx(fn));
  if (al_is_null(al_nth(int64_t{2}, pr))) {
    return fn;
  } else {
    return xa_air_opt_rebuild_fn(fn, al_nth(int64_t{0}, pr));
  }
}

/// Effect-safe DCE (shared between H and L)
/// Computes an instruction's effects using the descriptor already looked up by the caller.
[[nodiscard]] int64_t xa_air_opt_inst_eff_with_info(auto inst, std::vector<AlVal> info) {
  const auto attrs = xa_air_inst_attrs(inst);
  const auto op_eff = xa_air_v_op_eff(info);
  if (al_is_null(attrs)) {
    return op_eff;
  } else {
    return (op_eff | al_tail(xa_air_v_attr_eff_mask(attrs, int64_t{0}, nullptr)));
  }
}

/// Computes base and explicit effects; unknown opcodes conservatively have every effect.
[[nodiscard]] int64_t xa_air_opt_inst_eff_mask(auto inst) {
  const auto info = xa_air_op_info(xa_air_inst_op(inst));
  if (al_is_null(info)) {
    return int64_t{511};
  } else {
    return xa_air_opt_inst_eff_with_info(inst, info);
  }
}

/// Identifies scoping/tagging ops (l.tag, catch/arena enter/exit, h.fuel) that DCE must never remove.
[[nodiscard]] bool xa_air_opt_protected_op_p(std::string opstr) {
  return (al_equal(opstr, "l.tag") ||
    al_equal(opstr, "h.catch.enter") ||
    al_equal(opstr, "h.catch.exit") ||
    al_equal(opstr, "h.arena.enter") ||
    al_equal(opstr, "h.arena.exit") ||
    al_equal(opstr, "h.fuel"));
}

/// Fast-path predicate for 0-effect, non-protected AIR-H/AIR-L ops that DCE may drop when unused and unattributed.
[[nodiscard]] AlVal xa_air_opt_dce_pure_fast_p(auto opstr) {
  if (al_len(opstr) < int64_t{3}) {
    return nullptr;
  } else {
    const auto c0 = al_at_c<0>(opstr);
    const auto c2 = al_at_c<2>(opstr);
    if (c0 == int64_t{104}) {
      return (((c2 == int64_t{99}) && al_equal(opstr, "h.const")) ||
        ((c2 == int64_t{105}) && al_equal(opstr, "h.is")) ||
        ((c2 == int64_t{110}) && al_equal(opstr, "h.null?")));
    } else if (!(c0 == int64_t{108})) {
      return nullptr;
    } else if (c2 == int64_t{97}) {
      return (al_equal(opstr, "l.add") || al_equal(opstr, "l.and"));
    } else if (c2 == int64_t{101}) {
      return al_equal(opstr, "l.eq");
    } else if (c2 == int64_t{102}) {
      return al_equal(opstr, "l.fix.word");
    } else if (c2 == int64_t{103}) {
      return (al_equal(opstr, "l.gt") || al_equal(opstr, "l.ge"));
    } else if (c2 == int64_t{108}) {
      return (al_equal(opstr, "l.lt") || al_equal(opstr, "l.le"));
    } else if (c2 == int64_t{109}) {
      return al_equal(opstr, "l.mul");
    } else if (c2 == int64_t{110}) {
      return (al_equal(opstr, "l.ne") || al_equal(opstr, "l.neg") || al_equal(opstr, "l.not"));
    } else if (c2 == int64_t{111}) {
      return al_equal(opstr, "l.or");
    } else if (c2 == int64_t{115}) {
      return (al_equal(opstr, "l.sub") ||
        al_equal(opstr, "l.shl") ||
        al_equal(opstr, "l.shr") ||
        al_equal(opstr, "l.sar") ||
        al_equal(opstr, "l.select") ||
        al_equal(opstr, "l.sext"));
    } else if (c2 == int64_t{117}) {
      return (al_equal(opstr, "l.ult") ||
        al_equal(opstr, "l.ule") ||
        al_equal(opstr, "l.ugt") ||
        al_equal(opstr, "l.uge"));
    } else if (c2 == int64_t{118}) {
      return al_equal(opstr, "l.val.bits");
    } else if (c2 == int64_t{120}) {
      return al_equal(opstr, "l.xor");
    } else if (c2 == int64_t{122}) {
      return al_equal(opstr, "l.zext");
    } else {
      return nullptr;
    }
  }
}

/// Tests effects only after all destinations are known dead; retain every original DCE exclusion.
// local
[[nodiscard]] AlVal xa_air_opt_dce_dead_effects_p(auto inst, auto single) {
  const auto op = xa_air_inst_op(inst);
  const auto opstr = al_if(al_is_str(op), [&]() { return op; }, [&]() { return al_str(op); });
  return al_or(
    al_and(
      single,
      [&]() -> AlVal {
        return al_and(
          al_is_null(xa_air_inst_attrs(inst)),
          [&]() -> AlVal {
            return xa_air_opt_dce_pure_fast_p(opstr);
          }
        );
      }
    ),
    [&]() -> AlVal {
      return ((!xa_air_opt_protected_op_p(opstr)) &&
        ((xa_air_opt_inst_eff_mask(inst) & int64_t{510}) == int64_t{0}));
    }
  );
}

/// Checks whether an instruction is dead and effect-safe to drop: non-protected, no non-read
/// effects (mask & 510 == 0), at least one destination, and zero remaining destination uses.
[[nodiscard]] bool xa_air_opt_dce_droppable_p(auto inst, XaAirOptUseMap uses_m) {
  const auto dsts = xa_air_inst_dsts(inst);
  if (al_is_null(dsts)) {
    return false;
  } else if (al_is_null(al_tail(dsts))) {
    return ((!(al_has(uses_m, al_head(al_head(dsts))))) &&
      al_truthy(xa_air_opt_dce_dead_effects_p(inst, true)));
  } else {
    return (xa_air_opt_all_dsts_unused_p(dsts, uses_m) &&
      al_truthy(xa_air_opt_dce_dead_effects_p(inst, nullptr)));
  }
}

/// Verifies that none of an instruction's destination SSA names appear in the live use-count map.
[[nodiscard]] bool xa_air_opt_all_dsts_unused_p(std::vector<AlVal> dsts, XaAirOptUseMap uses_m) {
  if (al_list_empty(dsts)) {
    return true;
  } else if (al_has(uses_m, xa_air_v_dst_name(al_head(dsts)))) {
    return false;
  } else {
    return xa_air_opt_all_dsts_unused_p(al_tail(dsts), uses_m);
  }
}

/// Counts uses directly from a worklist, without projecting a second list of SSA names.
[[nodiscard]] XaAirOptUseMap xa_air_opt_count_uses_ops(std::vector<AlVal> wl, XaAirOptUseMap uses_m) {
  if (al_list_empty(wl)) {
    return uses_m;
  } else {
    const auto op = al_head(wl);
    const auto rem = al_tail(wl);
    if (!al_is_pair(op)) {
      return xa_air_opt_count_uses_ops(rem, uses_m);
    } else {
      const auto tag = al_head(op);
      if (al_eq(tag, al_sym("var"))) {
        const auto v = al_head(al_tail(op));
        const auto c0 = al_get(uses_m, v);
        return xa_air_opt_count_uses_ops(
          rem,
          al_put(uses_m, v, al_if(al_is_null(c0), [&]() { return int64_t{1}; }, [&]() { return al_fx_add(c0, int64_t{1}); }))
        );
      } else if (al_eq(tag, al_sym("blk-ref"))) {
        const auto args = al_nth(int64_t{2}, op);
        return xa_air_opt_count_uses_ops(
          al_if(al_list_empty(rem), [&]() { return args; }, [&]() { return xa_rev_prepend(args, rem); }),
          uses_m
        );
      } else if (al_eq(tag, al_sym("sw-arm"))) {
        const auto bref = al_nth(int64_t{2}, op);
        if (al_is_pair(bref) && al_eq(al_head(bref), al_sym("blk-ref"))) {
          const auto args = al_nth(int64_t{2}, bref);
          return xa_air_opt_count_uses_ops(
            al_if(al_list_empty(rem), [&]() { return args; }, [&]() { return xa_rev_prepend(args, rem); }),
            uses_m
          );
        } else {
          return xa_air_opt_count_uses_ops(rem, uses_m);
        }
      } else {
        return xa_air_opt_count_uses_ops(rem, uses_m);
      }
    }
  }
}

/// Increments use counts in the live use-count map for each SSA variable referenced by an op.
[[nodiscard]] XaAirOptUseMap xa_air_opt_inc_vars_uses(XaAirOptStrList vars, XaAirOptUseMap uses_m) {
  if (al_list_empty(vars)) {
    return uses_m;
  } else {
    const auto v = al_head(vars);
    const auto c0 = al_get(uses_m, v);
    const auto c = al_if(al_is_null(c0), [&]() { return int64_t{1}; }, [&]() { return al_fx_add(c0, int64_t{1}); });
    return xa_air_opt_inc_vars_uses(al_tail(vars), al_put(uses_m, v, c));
  }
}

/// Decrements operand use counts when DCE drops an instruction, deleting entries that hit zero
/// so newly dead upstream definitions are exposed within the same backward sweep.
[[nodiscard]] XaAirOptUseMap xa_air_opt_dec_vars_uses(XaAirOptStrList vars, XaAirOptUseMap uses_m) {
  if (al_list_empty(vars)) {
    return uses_m;
  } else {
    const auto v = al_head(vars);
    const auto c = al_get(uses_m, v);
    if (al_is_null(c)) {
      return xa_air_opt_dec_vars_uses(al_tail(vars), uses_m);
    } else {
      return xa_air_opt_dec_vars_uses(
        al_tail(vars),
        al_if((c <= int64_t{1}), [&]() { return al_del(uses_m, v); }, [&]() { return al_put(uses_m, v, al_fx_sub(c, int64_t{1})); })
      );
    }
  }
}

/// Accumulates SSA variable use counts across all instructions in a basic block without intermediate list allocation.
[[nodiscard]] XaAirOptUseMap xa_air_opt_count_uses_insts(std::vector<AlVal> insts, int64_t i, int64_t n, XaAirOptUseMap uses_m) {
  if (i >= n) {
    return uses_m;
  } else {
    return xa_air_opt_count_uses_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      xa_air_opt_count_uses_ops(xa_air_inst_args(al_vec_ref(insts, i)), uses_m)
    );
  }
}

/// Computes whole-function SSA variable use counts across all instructions and terminators.
[[nodiscard]] XaAirOptUseMap xa_air_opt_count_uses_blks(std::vector<AlVal> blocks, int64_t b, int64_t nb, XaAirOptUseMap uses_m) {
  if (b >= nb) {
    return uses_m;
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto insts = xa_air_blk_insts(blk);
    const auto term = xa_air_blk_term(blk);
    const auto u1 = xa_air_opt_count_uses_insts(insts, int64_t{0}, al_len(insts), uses_m);
    const auto u2 = al_if(al_is_null(term), [&]() { return u1; }, [&]() { return xa_air_opt_count_uses_ops(xa_air_term_args(term), u1); });
    return xa_air_opt_count_uses_blks(blocks, al_fx_add(b, int64_t{1}), nb, u2);
  }
}

/// Decrements SSA variable use counts directly from an operand worklist (descending into blk-ref and sw-arm args)
/// without allocating an intermediate var list, deleting entries that hit zero to expose upstream dead ops immediately.
[[nodiscard]] XaAirOptUseMap xa_air_opt_dec_uses_ops(std::vector<AlVal> wl, XaAirOptUseMap uses_m) {
  if (al_list_empty(wl)) {
    return uses_m;
  } else {
    const auto op = al_head(wl);
    const auto rem = al_tail(wl);
    if (!al_is_pair(op)) {
      return xa_air_opt_dec_uses_ops(rem, uses_m);
    } else {
      const auto tag = al_head(op);
      if (al_eq(tag, al_sym("var"))) {
        const auto v = al_head(al_tail(op));
        const auto c = al_get(uses_m, v);
        if (al_is_null(c)) {
          return xa_air_opt_dec_uses_ops(rem, uses_m);
        } else {
          return xa_air_opt_dec_uses_ops(
            rem,
            al_if((c <= int64_t{1}), [&]() { return al_del(uses_m, v); }, [&]() { return al_put(uses_m, v, al_fx_sub(c, int64_t{1})); })
          );
        }
      } else if (al_eq(tag, al_sym("blk-ref"))) {
        const auto args = al_nth(int64_t{2}, op);
        return xa_air_opt_dec_uses_ops(
          al_if(al_list_empty(rem), [&]() { return args; }, [&]() { return xa_rev_prepend(args, rem); }),
          uses_m
        );
      } else if (al_eq(tag, al_sym("sw-arm"))) {
        const auto bref = al_nth(int64_t{2}, op);
        if (al_is_pair(bref) && al_eq(al_head(bref), al_sym("blk-ref"))) {
          const auto args = al_nth(int64_t{2}, bref);
          return xa_air_opt_dec_uses_ops(
            al_if(al_list_empty(rem), [&]() { return args; }, [&]() { return xa_rev_prepend(args, rem); }),
            uses_m
          );
        } else {
          return xa_air_opt_dec_uses_ops(rem, uses_m);
        }
      } else {
        return xa_air_opt_dec_uses_ops(rem, uses_m);
      }
    }
  }
}

/// Sweeps a block's instructions backwards, deleting dead effect-safe ops and updating use counts.
/// Skips the untouched suffix until the first deletion, then builds only the shortened vector.
[[nodiscard]] std::vector<AlVal> xa_air_opt_dce_filter_rev(std::vector<AlVal> insts, int64_t i, XaAirOptUseMap uses_m, std::vector<AlVal> acc, bool changed) {
  if (i < int64_t{0}) {
    return std::vector<AlVal>{
      al_if(changed, [&]() { return xa_air_list_to_vec(acc); }, [&]() { return insts; }),
      uses_m,
      changed,
    };
  } else {
    const auto ins = al_vec_ref(insts, i);
    if (xa_air_opt_dce_droppable_p(ins, uses_m)) {
      return xa_air_opt_dce_filter_rev(
        insts,
        al_fx_sub(i, int64_t{1}),
        xa_air_opt_dec_uses_ops(xa_air_inst_args(ins), uses_m),
        [&]() -> AlVal {
          if (changed) {
            return acc;
          } else {
            return xa_air_opt_dce_copy_suffix(
              insts,
              al_fx_add(i, int64_t{1}),
              al_fx_sub(al_len(insts), int64_t{1}),
              {}
            );
          }
        }(),
        true
      );
    } else {
      return xa_air_opt_dce_filter_rev(
        insts,
        al_fx_sub(i, int64_t{1}),
        uses_m,
        al_if(changed, [&]() { return al_cons(ins, acc); }, [&]() { return nullptr; }),
        changed
      );
    }
  }
}

/// Copies the already-checked suffix only when a DCE deletion requires a new vector.
[[nodiscard]] std::vector<AlVal> xa_air_opt_dce_copy_suffix(std::vector<AlVal> insts, int64_t start, int64_t i, std::vector<AlVal> acc) {
  if (i < start) {
    return acc;
  } else {
    return xa_air_opt_dce_copy_suffix(
      insts,
      start,
      al_fx_sub(i, int64_t{1}),
      al_cons(al_vec_ref(insts, i), acc)
    );
  }
}

/// Runs one reverse-RPO backward DCE sweep over blocks so cascading dead chains collapse in one pass.
[[nodiscard]] std::vector<AlVal> xa_air_opt_dce_rev_rpo_blks(XaAirOptIntList rev_rpo, std::vector<AlVal> blocks, XaAirOptUseMap uses_m, AlMap blks_m, bool changed) {
  if (al_list_empty(rev_rpo)) {
    return std::vector<AlVal>{blks_m, uses_m, changed};
  } else {
    const auto b = al_head(rev_rpo);
    const auto blk = al_vec_ref(blocks, b);
    const auto insts = xa_air_blk_insts(blk);
    const auto n = al_len(insts);
    if (n == int64_t{0}) {
      return xa_air_opt_dce_rev_rpo_blks(al_tail(rev_rpo), blocks, uses_m, blks_m, changed);
    } else {
      const auto fr = xa_air_opt_dce_filter_rev(insts, al_fx_sub(n, int64_t{1}), uses_m, {}, false);
      const auto ninsts = al_nth(int64_t{0}, fr);
      const auto uses1 = al_nth(int64_t{1}, fr);
      const auto bchg = al_nth(int64_t{2}, fr);
      const auto nblks_m = [&]() -> AlVal {
        if (al_is_null(bchg)) {
          return blks_m;
        } else {
          return al_put(blks_m, b, xa_air_mk_blk(
            xa_air_blk_id(blk),
            xa_air_blk_name(blk),
            xa_air_blk_params(blk),
            ninsts,
            xa_air_blk_term(blk),
            xa_air_blk_attrs(blk)
          ));
        }
      }();
      return xa_air_opt_dce_rev_rpo_blks(
        al_tail(rev_rpo),
        blocks,
        uses1,
        nblks_m,
        (changed || al_truthy(bchg))
      );
    }
  }
}

/// Runs one backward DCE sweep in reverse block-index order, rebuilding the block vector directly.
[[nodiscard]] AlPair xa_air_opt_dce_rev_idx_blks(std::vector<AlVal> blocks, int64_t b, XaAirOptUseMap uses_m, std::vector<AlVal> acc, bool changed) {
  if (b < int64_t{0}) {
    return al_cons(xa_air_list_to_vec(acc), changed);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto insts = xa_air_blk_insts(blk);
    const auto n = al_len(insts);
    if (n == int64_t{0}) {
      return xa_air_opt_dce_rev_idx_blks(
        blocks,
        al_fx_sub(b, int64_t{1}),
        uses_m,
        al_cons(blk, acc),
        changed
      );
    } else {
      const auto fr = xa_air_opt_dce_filter_rev(insts, al_fx_sub(n, int64_t{1}), uses_m, {}, false);
      const auto ninsts = al_nth(int64_t{0}, fr);
      const auto uses1 = al_nth(int64_t{1}, fr);
      const auto bchg = al_nth(int64_t{2}, fr);
      const auto nblk = [&]() -> AlVal {
        if (al_is_null(bchg)) {
          return blk;
        } else {
          return xa_air_mk_blk(
            xa_air_blk_id(blk),
            xa_air_blk_name(blk),
            xa_air_blk_params(blk),
            ninsts,
            xa_air_blk_term(blk),
            xa_air_blk_attrs(blk)
          );
        }
      }();
      return xa_air_opt_dce_rev_idx_blks(
        blocks,
        al_fx_sub(b, int64_t{1}),
        uses1,
        al_cons(nblk, acc),
        (changed || al_truthy(bchg))
      );
    }
  }
}

/// Iterates reverse-index DCE up to a fixed pass limit until reaching a fixed point.
[[nodiscard]] AlPair xa_air_opt_dce_loop_st(std::vector<AlVal> blocks, int64_t rem_iters, bool any_changed) {
  if (rem_iters <= int64_t{0}) {
    return al_cons(blocks, any_changed);
  } else {
    const auto nb = al_len(blocks);
    const auto uses_m = xa_air_opt_count_uses_blks(blocks, int64_t{0}, nb, {});
    const auto pr = xa_air_opt_dce_rev_idx_blks(blocks, al_fx_sub(nb, int64_t{1}), uses_m, {}, false);
    if (al_is_null(al_tail(pr))) {
      return al_cons(blocks, any_changed);
    } else {
      return xa_air_opt_dce_loop_st(al_head(pr), al_fx_sub(rem_iters, int64_t{1}), true);
    }
  }
}

/// Runs bounded reverse-index DCE and returns only the resulting block vector.
[[nodiscard]] std::vector<AlVal> xa_air_opt_dce_loop(std::vector<AlVal> blocks, int64_t rem_iters) {
  return al_head(xa_air_opt_dce_loop_st(blocks, rem_iters, false));
}

/// Fact matching & disjointness helpers shared by AIR-H, GVN and AIR-L.
/// Converts an AIR-H check kind name into its canonical fact form ("fix" or ("kind" k)).
[[nodiscard]] AlVal xa_air_opt_h_kind_to_fact(auto k) {
  if (al_equal(k, "fix")) {
    return "fix";
  } else if (!al_is_null(xa_air_kind_info(k))) {
    return al_list("kind", k);
  } else {
    return nullptr;
  }
}

/// Extracts the low-3-bit runtime value tag (0..7) implied by a single fact, or -1 if unknown.
[[nodiscard]] AlVal xa_air_opt_h_fact_tag(auto f) {
  if (al_equal(f, "fix")) {
    return int64_t{0};
  } else if (al_is_pair(f) && al_equal(al_head(f), "tag")) {
    return al_nth(int64_t{1}, f);
  } else if (al_is_pair(f) && al_equal(al_head(f), "kind")) {
    const auto ki = xa_air_kind_info(al_nth(int64_t{1}, f));
    if (al_is_null(ki)) {
      return int64_t{-1};
    } else {
      return al_nth(int64_t{1}, ki);
    }
  } else {
    return int64_t{-1};
  }
}

/// Returns the first concrete runtime value tag implied by a fact list, or -1 if none.
[[nodiscard]] AlVal xa_air_opt_h_facts_known_tag(auto flist) {
  if (al_is_null(flist)) {
    return int64_t{-1};
  } else {
    const auto tg = xa_air_opt_h_fact_tag(al_head(flist));
    if (tg >= int64_t{0}) {
      return tg;
    } else {
      return xa_air_opt_h_facts_known_tag(al_tail(flist));
    }
  }
}

/// Extracts the first explicit ("kind" k) entry from a fact list, or nil if absent.
[[nodiscard]] AlVal xa_air_opt_h_facts_known_kind(auto flist) {
  if (al_is_null(flist)) {
    return nullptr;
  } else {
    const auto f = al_head(flist);
    if (al_is_pair(f) && al_equal(al_head(f), "kind")) {
      return al_nth(int64_t{1}, f);
    } else {
      return xa_air_opt_h_facts_known_kind(al_tail(flist));
    }
  }
}

/// Normalizes shorthand AIR-H kind aliases (str/sym/clo/struct) to canonical kind names.
[[nodiscard]] AlVal xa_air_opt_h_kind_norm(auto k) {
  if (al_equal(k, "str")) {
    return "string";
  } else if (al_equal(k, "sym")) {
    return "symbol";
  } else if (al_equal(k, "clo")) {
    return "closure";
  } else if (al_equal(k, "struct")) {
    return "vec";
  } else {
    return k;
  }
}

/// Checks whether a kind belongs to the vec family (vec, raw-f64-struct, or raw-i64-struct).
[[nodiscard]] AlVal xa_air_opt_h_vec_subkind_p(auto k) {
  const auto kn = xa_air_opt_h_kind_norm(k);
  return (al_equal(kn, "vec") || al_equal(kn, "raw-f64-struct") || al_equal(kn, "raw-i64-struct"));
}

/// Maps a normalized AIR-H kind name to its runtime 3-bit value tag, or -1 if union/unknown.
[[nodiscard]] AlVal xa_air_opt_h_kind_tag(auto k) {
  const auto kn = xa_air_opt_h_kind_norm(k);
  if (al_equal(kn, "fix")) {
    return int64_t{0};
  } else if (al_equal(kn, "nil")) {
    return int64_t{7};
  } else {
    const auto ki = xa_air_kind_info(kn);
    if (al_is_null(ki)) {
      return int64_t{-1};
    } else {
      return al_nth(int64_t{1}, ki);
    }
  }
}

/// Verifies that a kind name is recognized (concrete tag or number/list union) before claiming disjointness.
[[nodiscard]] AlVal xa_air_opt_h_known_kind_p(auto k) {
  const auto kn = xa_air_opt_h_kind_norm(k);
  return (al_equal(kn, "number") ||
    al_equal(kn, "list") ||
    (xa_air_opt_h_kind_tag(kn) >= int64_t{0}));
}

/// Tests whether a proven kind satisfies a target kind check, respecting vec/list/number subkinds.
[[nodiscard]] AlVal xa_air_opt_h_kind_satisfy_p(auto kk, auto kind) {
  const auto k1 = xa_air_opt_h_kind_norm(kk);
  const auto k2 = xa_air_opt_h_kind_norm(kind);
  if (al_equal(k1, k2)) {
    return true;
  } else if (al_equal(k2, "vec")) {
    return xa_air_opt_h_vec_subkind_p(k1);
  } else if (al_equal(k2, "list")) {
    return (al_equal(k1, "pair") || al_equal(k1, "nil"));
  } else if (al_equal(k2, "number")) {
    return (al_equal(k1, "fix") || al_equal(k1, "bigint") || al_equal(k1, "f64"));
  } else {
    return nullptr;
  }
}

/// Tests whether a single proven fact ("fix", tag, or kind) entails a target kind check.
[[nodiscard]] AlVal xa_air_opt_h_fact_satisfy_p(auto f, auto kind) {
  const auto k2 = xa_air_opt_h_kind_norm(kind);
  if (al_equal(f, "fix")) {
    return (al_equal(k2, "fix") || al_equal(k2, "number"));
  } else if (al_is_pair(f) && al_equal(al_head(f), "tag")) {
    const auto tg = al_nth(int64_t{1}, f);
    if (tg == int64_t{0}) {
      return (al_equal(k2, "fix") || al_equal(k2, "number"));
    } else if (tg == int64_t{1}) {
      return (al_equal(k2, "pair") || al_equal(k2, "list"));
    } else if (tg == int64_t{2}) {
      return al_equal(k2, "string");
    } else if (tg == int64_t{3}) {
      return al_equal(k2, "symbol");
    } else if (tg == int64_t{4}) {
      return al_equal(k2, "closure");
    } else if (tg == int64_t{6}) {
      return (al_equal(k2, "bigint") || al_equal(k2, "number"));
    } else if (tg == int64_t{7}) {
      return (al_equal(k2, "list") || al_equal(k2, "nil"));
    } else {
      return nullptr;
    }
  } else if (al_is_pair(f) && al_equal(al_head(f), "kind")) {
    return xa_air_opt_h_kind_satisfy_p(al_nth(int64_t{1}, f), k2);
  } else {
    return nullptr;
  }
}

/// Checks if any fact on a value proves a target kind, enabling h.check elision and h.is true-folding.
[[nodiscard]] AlVal xa_air_opt_h_facts_satisfy_p(auto flist, auto kind) {
  if (al_is_null(flist)) {
    return nullptr;
  } else if (al_truthy(xa_air_opt_h_fact_satisfy_p(al_head(flist), kind))) {
    return true;
  } else {
    return xa_air_opt_h_facts_satisfy_p(al_tail(flist), kind);
  }
}

/// Tests whether two recognized AIR-H kinds are provably disjoint (handling union kinds and tag-5 subkinds)
/// so h.is can safely fold to false.
[[nodiscard]] AlVal xa_air_opt_h_kind_disjoint_p(auto kk, auto kind) {
  const auto k1 = xa_air_opt_h_kind_norm(kk);
  const auto k2 = xa_air_opt_h_kind_norm(kind);
  if ((!al_truthy(xa_air_opt_h_known_kind_p(k1))) || (!al_truthy(xa_air_opt_h_known_kind_p(k2)))) {
    return nullptr;
  } else if (al_equal(k1, k2)) {
    return nullptr;
  } else if (al_equal(k2, "vec")) {
    return (!al_truthy(xa_air_opt_h_vec_subkind_p(k1)));
  } else if (al_equal(k1, "vec")) {
    return (!al_truthy(xa_air_opt_h_vec_subkind_p(k2)));
  } else if (al_equal(k2, "number")) {
    return (!(al_equal(k1, "fix") || al_equal(k1, "bigint") || al_equal(k1, "f64")));
  } else if (al_equal(k1, "number")) {
    return (!(al_equal(k2, "fix") || al_equal(k2, "bigint") || al_equal(k2, "f64")));
  } else if (al_equal(k2, "list")) {
    return (!(al_equal(k1, "pair") || al_equal(k1, "nil")));
  } else if (al_equal(k1, "list")) {
    return (!(al_equal(k2, "pair") || al_equal(k2, "nil")));
  } else {
    const auto tg1 = xa_air_opt_h_kind_tag(k1);
    const auto tg2 = xa_air_opt_h_kind_tag(k2);
    if ((tg1 < int64_t{0}) || (tg2 < int64_t{0})) {
      return nullptr;
    } else if (!(tg1 == tg2)) {
      return true;
    } else if (tg1 == int64_t{5}) {
      return (!(al_equal(k1, k2)));
    } else {
      return nullptr;
    }
  }
}

/// Tests whether a single fact rules out a queried kind while keeping generic tag-5 heap objects conservative.
[[nodiscard]] AlVal xa_air_opt_h_fact_disjoint_p(auto f, auto kind) {
  const auto k2 = xa_air_opt_h_kind_norm(kind);
  if (al_equal(f, "fix")) {
    return xa_air_opt_h_kind_disjoint_p("fix", k2);
  } else if (al_is_pair(f) && al_equal(al_head(f), "kind")) {
    return xa_air_opt_h_kind_disjoint_p(al_nth(int64_t{1}, f), k2);
  } else if (al_is_pair(f) && al_equal(al_head(f), "tag")) {
    const auto tg = al_nth(int64_t{1}, f);
    if (tg == int64_t{0}) {
      return xa_air_opt_h_kind_disjoint_p("fix", k2);
    } else if (tg == int64_t{1}) {
      return xa_air_opt_h_kind_disjoint_p("pair", k2);
    } else if (tg == int64_t{2}) {
      return xa_air_opt_h_kind_disjoint_p("string", k2);
    } else if (tg == int64_t{3}) {
      return xa_air_opt_h_kind_disjoint_p("symbol", k2);
    } else if (tg == int64_t{4}) {
      return xa_air_opt_h_kind_disjoint_p("closure", k2);
    } else if (tg == int64_t{6}) {
      return xa_air_opt_h_kind_disjoint_p("bigint", k2);
    } else if (tg == int64_t{7}) {
      return xa_air_opt_h_kind_disjoint_p("nil", k2);
    } else if (tg == int64_t{5}) {
      if (al_equal(k2, "list")) {
        return true;
      } else if (al_equal(k2, "number")) {
        return nullptr;
      } else {
        const auto ktg = xa_air_opt_h_kind_tag(k2);
        return ((ktg >= int64_t{0}) && (!(ktg == int64_t{5})));
      }
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Checks if any fact on a value is provably disjoint from a queried kind to fold h.is to false.
[[nodiscard]] AlVal xa_air_opt_h_facts_disjoint_p(auto flist, auto kind) {
  if (al_is_null(flist)) {
    return nullptr;
  } else if (al_truthy(xa_air_opt_h_fact_disjoint_p(al_head(flist), kind))) {
    return true;
  } else {
    return xa_air_opt_h_facts_disjoint_p(al_tail(flist), kind);
  }
}

/// Checks whether a fact list proves tag 7 (nil), allowing h.null? to fold to true.
[[nodiscard]] AlVal xa_air_opt_h_facts_is_nil_p(auto flist) {
  return (xa_air_opt_h_facts_known_tag(flist) == int64_t{7});
}

/// Checks whether a fact list proves a concrete non-7 tag or internal non-nil fact, allowing h.null? to fold to false.
[[nodiscard]] AlVal xa_air_opt_h_facts_non_nil_p(auto flist) {
  return al_or(
    xa_air_opt_list_has_eq_p(al_narrow<std::vector<AlVal>>(flist), "non-nil"),
    [&]() -> AlVal {
      return [&]() -> AlVal {
        const auto tg = xa_air_opt_h_facts_known_tag(flist);
        return ((tg >= int64_t{0}) && (!(tg == int64_t{7})));
      }();
    }
  );
}

/// Records the branch-condition descriptors the AIR-H fact pass reads from `cond-m`, keyed by each result's SSA name:
/// `h.eq` as `('eq a b)` (its true edge shares the operands' facts), and the raw low-tag chain of the `case` type
/// dispatch, `(l.val.bits x)` as `('bits x-op)` and `(l.and bits 7)` as `('lowtag x-op)`, so a test of that tag folds.
[[nodiscard]] AlVal xa_air_opt_h_note_cond_src(auto cond_m, auto opstr, auto d0, auto args) {
  if (!(al_is_str(d0) && al_is_pair(args))) {
    return cond_m;
  } else {
    const auto n = al_len(opstr);
    if ((n == int64_t{4}) &&
      al_equal(opstr, "h.eq") &&
      al_is_pair(al_tail(args)) &&
      (al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, args)), al_sym("var")) ||
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, args)), al_sym("var")))) {
      return al_put(cond_m, d0, al_list(al_sym("eq"), al_nth(int64_t{0}, args), al_nth(int64_t{1}, args)));
    } else if ((n == int64_t{10}) && al_equal(opstr, "l.val.bits") && al_is_null(al_tail(args))) {
      return al_put(cond_m, d0, al_list(al_sym("bits"), al_head(args)));
    } else if ((n == int64_t{5}) && al_equal(opstr, "l.and")) {
      const auto vk = xa_air_opt_l_kgf_var_imm(args);
      const auto src = al_if((al_is_pair(vk) && al_equal(al_tail(vk), int64_t{7})), [&]() { return al_get(cond_m, al_head(vk)); }, [&]() { return nullptr; });
      if (al_is_pair(src) && al_eq(al_head(src), al_sym("bits"))) {
        return al_put(cond_m, d0, al_list(al_sym("lowtag"), al_nth(int64_t{1}, src)));
      } else {
        return cond_m;
      }
    } else {
      return cond_m;
    }
  }
}

/// `(x-op . k)` for an `l.eq` / `l.ne` comparing the low tag recorded for `x-op` with the constant `k`, else nil.
[[nodiscard]] AlVal xa_air_opt_h_lowtag_test(auto cond_m, auto args) {
  const auto vk = xa_air_opt_l_kgf_var_imm(args);
  const auto src = al_if(al_is_pair(vk), [&]() { return al_get(cond_m, al_head(vk)); }, [&]() { return nullptr; });
  if (al_is_pair(src) && al_eq(al_head(src), al_sym("lowtag"))) {
    return al_cons(al_nth(int64_t{1}, src), al_tail(vk));
  } else {
    return nullptr;
  }
}

/// Classifies the tests the AIR-H fact pass can decide, only when their operand spines support the specialized
/// paths: `h.check`, `h.is`, `h.null?`, and a raw low-tag `l.eq` / `l.ne` (xa-air-opt-h-lowtag-test).
[[nodiscard]] AlVal xa_air_opt_h_facts_inst_class(auto opstr, auto dsts, auto args, auto cond_m) {
  if (!(al_is_pair(dsts) && al_is_pair(args))) {
    return nullptr;
  } else if (al_equal(opstr, "h.check") && al_is_pair(al_tail(args))) {
    return al_sym("check");
  } else if (al_equal(opstr, "h.is") && al_is_pair(al_tail(args))) {
    return al_sym("is");
  } else if (al_equal(opstr, "h.null?")) {
    return al_sym("null");
  } else if ((al_equal(opstr, "l.eq") || al_equal(opstr, "l.ne")) &&
    al_is_pair(xa_air_opt_h_lowtag_test(cond_m, args))) {
    return al_sym("lowtag");
  } else {
    return nullptr;
  }
}

/// `(x-op . kind)` of a classified test: the tested operand with the queried kind (`h.is`), nil (`h.null?`), or for a
/// raw low-tag test the pair `(k . eq-p)` of the constant compared against and whether the test is an `l.eq`.
[[nodiscard]] AlVal xa_air_opt_h_facts_test_spec(auto class_, auto opstr, auto args, auto cond_m) {
  if (al_eq(class_, al_sym("is"))) {
    return al_cons(al_nth(int64_t{1}, args), xa_air_v_op_arg1(al_nth(int64_t{0}, args)));
  } else if (al_eq(class_, al_sym("lowtag"))) {
    const auto lt = xa_air_opt_h_lowtag_test(cond_m, args);
    return al_cons(al_head(lt), al_cons(al_tail(lt), al_equal(opstr, "l.eq")));
  } else {
    return al_cons(al_nth(int64_t{0}, args), nullptr);
  }
}

/// Returns a predicate's proven boolean result, or 'unknown when the facts cannot fold it. A raw low-tag test folds
/// either way once the facts name the operand's tag (xa-air-opt-h-facts-known-tag), as a decided `h.is` does.
[[nodiscard]] AlVal xa_air_opt_h_facts_test_truth(auto class_, auto xf, auto kind) {
  if (al_eq(class_, al_sym("is"))) {
    if (al_truthy(xa_air_opt_h_facts_satisfy_p(xf, kind))) {
      return true;
    } else if (al_truthy(xa_air_opt_h_facts_disjoint_p(xf, kind))) {
      return nullptr;
    } else {
      return al_sym("unknown");
    }
  } else if (al_eq(class_, al_sym("lowtag"))) {
    const auto tg = xa_air_opt_h_facts_known_tag(xf);
    if (tg < int64_t{0}) {
      return al_sym("unknown");
    } else if (al_truthy(al_tail(kind))) {
      return al_equal(tg, al_head(kind));
    } else {
      return (!(al_equal(tg, al_head(kind))));
    }
  } else if (al_truthy(xa_air_opt_h_facts_is_nil_p(xf))) {
    return true;
  } else if (al_truthy(xa_air_opt_h_facts_non_nil_p(xf))) {
    return nullptr;
  } else {
    return al_sym("unknown");
  }
}

/// Records the variable tested by an unfolded `h.is` or `h.null?` so its outgoing edges can learn different facts; an
/// unfolded raw low-tag test records nothing.
[[nodiscard]] AlVal xa_air_opt_h_facts_test_source(auto class_, auto cond_m, auto d0, auto x_op, auto kind) {
  if (!(al_eq(xa_air_v_op_tag(x_op), al_sym("var")))) {
    return cond_m;
  } else if (al_eq(class_, al_sym("is"))) {
    return al_put(cond_m, d0, al_list(al_sym("is"), kind, xa_air_v_op_arg1(x_op)));
  } else if (al_eq(class_, al_sym("null"))) {
    return al_put(cond_m, d0, al_list(al_sym("null"), xa_air_v_op_arg1(x_op)));
  } else {
    return cond_m;
  }
}

/// Single-pass reverse-RPO use-count DCE (max 2 passes if loop-carried; reuses updated uses-m)
[[nodiscard]] AlVal xa_air_opt_dce_rpo_loop_u(auto blocks, auto rev_rpo, auto uses_m, auto rem_iters, auto any_changed) {
  if (rem_iters <= int64_t{0}) {
    return al_cons(blocks, any_changed);
  } else {
    const auto nb = al_len(blocks);
    const auto res = xa_air_opt_dce_rev_rpo_blks(
      al_narrow<XaAirOptIntList>(rev_rpo),
      al_narrow<std::vector<AlVal>>(blocks),
      al_narrow<XaAirOptUseMap>(uses_m),
      {},
      false
    );
    const auto blks_m = al_nth(int64_t{0}, res);
    const auto uses1 = al_nth(int64_t{1}, res);
    const auto chg = al_nth(int64_t{2}, res);
    if (al_is_null(chg)) {
      return al_cons(blocks, any_changed);
    } else {
      const auto nblocks = xa_air_opt_h_merge_blks(blocks, int64_t{0}, nb, blks_m, nullptr);
      if ((nb <= int64_t{1}) || (rem_iters <= int64_t{1})) {
        return al_cons(nblocks, true);
      } else {
        return xa_air_opt_dce_rpo_loop_u(
          nblocks,
          rev_rpo,
          uses1,
          al_fx_sub(rem_iters, int64_t{1}),
          true
        );
      }
    }
  }
}

/// Counts initial uses and runs the bounded reverse-RPO DCE fixpoint loop.
[[nodiscard]] AlVal xa_air_opt_dce_rpo_loop(auto blocks, auto rev_rpo, auto rem_iters, auto any_changed) {
  if (rem_iters <= int64_t{0}) {
    return al_cons(blocks, any_changed);
  } else {
    const auto uses_m = xa_air_opt_count_uses_blks(
      al_narrow<std::vector<AlVal>>(blocks),
      int64_t{0},
      al_len(blocks),
      {}
    );
    return xa_air_opt_dce_rpo_loop_u(blocks, rev_rpo, uses_m, rem_iters, any_changed);
  }
}

/// Runs single-pass reverse-RPO effect-safe DCE (in SSA every def dominates its uses so one reverse-RPO sweep
/// with incremental use-count decrements collapses all dead instruction chains) reusing an optional RPO order.
[[nodiscard]] AlVal xa_air_opt_dce_with_rpo(auto blocks, auto blkidx, auto rpo_opt) {
  const auto nb = al_len(blocks);
  if (nb <= int64_t{0}) {
    return al_cons(blocks, nullptr);
  } else {
    const auto rev_rpo = [&]() -> AlVal {
      if (nb == int64_t{1}) {
        return al_list(int64_t{0});
      } else if (!al_is_null(rpo_opt)) {
        return al_reverse(rpo_opt);
      } else {
        return al_reverse(al_head(xa_air_opt_blks_rpo(blocks, blkidx)));
      }
    }();
    const auto dr = xa_air_opt_dce_rpo_loop(blocks, rev_rpo, int64_t{1}, nullptr);
    if (al_is_null(al_tail(dr))) {
      return al_cons(blocks, nullptr);
    } else {
      return al_cons(al_head(dr), true);
    }
  }
}

/// Mark operands of a retained instruction or terminator in the reverse-SSA sweep. The set is local to this sweep.
// local
// !unique: live: !map, -> !map
[[nodiscard]] AlMap xa_air_opt_dce_live_ops(auto wl, AlMap live) {
  if (al_is_null(wl)) {
    return live;
  } else {
    const auto op = al_head(wl);
    const auto rem = al_tail(wl);
    if (!al_is_pair(op)) {
      return xa_air_opt_dce_live_ops(rem, live);
    } else {
      const auto tag = al_head(op);
      if (al_eq(tag, al_sym("var"))) {
        return xa_air_opt_dce_live_ops(rem, al_put(live, al_head(al_tail(op)), int64_t{1}));
      } else if (al_eq(tag, al_sym("blk-ref"))) {
        const auto args = al_nth(int64_t{2}, op);
        return xa_air_opt_dce_live_ops(
          al_if(al_is_null(rem), [&]() { return args; }, [&]() { return xa_rev_prepend(args, rem); }),
          live
        );
      } else if (al_eq(tag, al_sym("sw-arm"))) {
        const auto bref = al_nth(int64_t{2}, op);
        if (al_is_pair(bref) && al_eq(al_head(bref), al_sym("blk-ref"))) {
          const auto args = al_nth(int64_t{2}, bref);
          return xa_air_opt_dce_live_ops(
            al_if(al_is_null(rem), [&]() { return args; }, [&]() { return xa_rev_prepend(args, rem); }),
            live
          );
        } else {
          return xa_air_opt_dce_live_ops(rem, live);
        }
      } else {
        return xa_air_opt_dce_live_ops(rem, live);
      }
    }
  }
}

/// Sweep one block backwards, retaining a unique mark set across both instructions and block boundaries.
/// In reverse RPO of reachable SSA, all uses of a result have already been seen at its def, including edge arguments.
// local
// !unique: live: !map
[[nodiscard]] AlVal xa_air_opt_dce_live_sweep(auto blocks, auto todo, AlMap live, auto edits, auto b, auto insts, auto i, auto acc, auto changed, auto dst_tail) {
  if (i >= int64_t{0}) {
    const auto ins = al_vec_ref(insts, i);
    const auto first = al_eq(dst_tail, al_sym("start"));
    const auto dsts = al_if(al_truthy(first), [&]() { return xa_air_inst_dsts(ins); }, [&]() { return dst_tail; });
    const auto unused = (al_is_pair(dsts) && (!(al_has(live, al_head(al_head(dsts))))));
    if (al_truthy(unused) && al_is_pair(al_tail(dsts))) {
      return xa_air_opt_dce_live_sweep(
        blocks,
        todo,
        live,
        edits,
        b,
        insts,
        i,
        acc,
        changed,
        al_tail(dsts)
      );
    } else if (al_truthy(unused) && al_truthy(xa_air_opt_dce_dead_effects_p(ins, first))) {
      return xa_air_opt_dce_live_sweep(
        blocks,
        todo,
        live,
        edits,
        b,
        insts,
        al_fx_sub(i, int64_t{1}),
        [&]() -> AlVal {
          if (al_truthy(changed)) {
            return acc;
          } else {
            return xa_air_opt_dce_copy_suffix(
              al_narrow<std::vector<AlVal>>(insts),
              al_fx_add(i, int64_t{1}),
              al_fx_sub(al_len(insts), int64_t{1}),
              {}
            );
          }
        }(),
        true,
        al_sym("start")
      );
    } else {
      return xa_air_opt_dce_live_sweep(
        blocks,
        todo,
        xa_air_opt_dce_live_ops(xa_air_inst_args(ins), live),
        edits,
        b,
        insts,
        al_fx_sub(i, int64_t{1}),
        al_if(al_truthy(changed), [&]() { return al_cons(ins, acc); }, [&]() { return nullptr; }),
        changed,
        al_sym("start")
      );
    }
  } else {
    const auto next_edits = [&]() -> AlVal {
      if (al_truthy(changed)) {
        const auto blk = al_vec_ref(blocks, b);
        return al_put(edits, b, xa_air_mk_blk(
          xa_air_blk_id(blk),
          xa_air_blk_name(blk),
          xa_air_blk_params(blk),
          xa_air_list_to_vec(acc),
          xa_air_blk_term(blk),
          xa_air_blk_attrs(blk)
        ));
      } else {
        return edits;
      }
    }();
    if (al_is_null(todo)) {
      if (al_len(next_edits) == int64_t{0}) {
        return al_cons(blocks, nullptr);
      } else {
        return al_cons(xa_air_opt_h_merge_blks(blocks, int64_t{0}, al_len(blocks), next_edits, nullptr), true);
      }
    } else {
      const auto next_b = al_head(todo);
      const auto blk = al_vec_ref(blocks, next_b);
      const auto next_insts = xa_air_blk_insts(blk);
      const auto term = xa_air_blk_term(blk);
      return xa_air_opt_dce_live_sweep(
        blocks,
        al_tail(todo),
        al_if(al_is_null(term), [&]() { return live; }, [&]() { return xa_air_opt_dce_live_ops(xa_air_term_args(term), live); }),
        next_edits,
        next_b,
        next_insts,
        al_fx_sub(al_len(next_insts), int64_t{1}),
        nullptr,
        nullptr,
        al_sym("start")
      );
    }
  }
}

/// Start the reverse SSA sweep with no open block and a private mark set.
// local
[[nodiscard]] AlVal xa_air_opt_dce_live_blks(auto rev_rpo, auto blocks) {
  return xa_air_opt_dce_live_sweep(
    blocks,
    rev_rpo,
    {},
    AlMap{},
    int64_t{-1},
    nullptr,
    int64_t{-1},
    nullptr,
    nullptr,
    al_sym("start")
  );
}

/// DCE after unreachable pruning. Keep use-count semantics on exceptional CFGs, or if no full RPO is available.
[[nodiscard]] AlVal xa_air_opt_dce_after_prune(auto pr, auto exceptional) {
  const auto blocks = al_nth(int64_t{0}, pr);
  const auto nb = al_len(blocks);
  const auto rpo = al_nth(int64_t{3}, pr);
  if ((!al_truthy(exceptional)) && (nb == int64_t{1})) {
    return xa_air_opt_dce_live_blks(al_list(int64_t{0}), blocks);
  } else if ((!al_truthy(exceptional)) && al_is_pair(rpo) && (xa_list_len(rpo) == nb)) {
    return xa_air_opt_dce_live_blks(al_reverse(rpo), blocks);
  } else {
    return xa_air_opt_dce_with_rpo(blocks, al_nth(int64_t{1}, pr), rpo);
  }
}

/// Runs reverse-RPO effect-safe DCE without a cached RPO, returning `(blocks . changed-p)`.
[[nodiscard]] AlVal xa_air_opt_dce_core(auto blocks, auto blkidx) {
  return xa_air_opt_dce_with_rpo(blocks, blkidx, nullptr);
}

/// Standalone reverse-RPO effect-safe DCE pass on an AIR function, rebuilding metadata if modified.
[[nodiscard]] AlVal xa_air_opt_dce_fn(auto fn) {
  const auto dr = xa_air_opt_dce_core(xa_air_fn_blocks(fn), xa_air_fn_blkidx(fn));
  if (al_is_null(al_tail(dr))) {
    return fn;
  } else {
    return xa_air_opt_rebuild_fn(fn, al_head(dr));
  }
}

/// Canonical ordered strict predicate of an `l.fcmp` operand list, "olt" or "ogt" (aliases included), else nil.
[[nodiscard]] AlVal xa_air_opt_l_fmm_pred(auto args) {
  const auto p = al_if((al_is_pair(args) && al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-sym"))), [&]() { return al_str(xa_air_v_op_arg1(al_head(args))); }, [&]() { return ""; });
  if (al_equal(p, "olt") || al_equal(p, "lt") || al_equal(p, "<")) {
    return "olt";
  } else if (al_equal(p, "ogt") || al_equal(p, "gt") || al_equal(p, ">")) {
    return "ogt";
  } else {
    return nullptr;
  }
}

/// The `l.fcmp` instruction of `insts` that defines `c` (scanning back from index `i`), or nil.
[[nodiscard]] AlVal xa_air_opt_l_fmm_def(auto insts, int64_t i, auto c) {
  if (i < int64_t{0}) {
    return nullptr;
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto ds = xa_air_inst_dsts(ins);
    if (al_is_pair(ds) && al_equal(al_str(al_head(al_head(ds))), al_str(c))) {
      if (al_equal(al_str(xa_air_inst_op(ins)), "l.fcmp")) {
        return ins;
      } else {
        return nullptr;
      }
    } else {
      return xa_air_opt_l_fmm_def(insts, al_fx_sub(i, int64_t{1}), c);
    }
  }
}

/// Index of the only position where operand lists `xs` and `ys` (equal length) differ, else -1.
[[nodiscard]] int64_t xa_air_opt_l_fmm_diff(auto xs, auto ys, int64_t i, int64_t k) {
  if (al_is_null(xs) && al_is_null(ys)) {
    return k;
  } else if (al_is_null(xs) || al_is_null(ys)) {
    return int64_t{-1};
  } else if (al_equal(al_head(xs), al_head(ys))) {
    return xa_air_opt_l_fmm_diff(al_tail(xs), al_tail(ys), al_fx_add(i, int64_t{1}), k);
  } else if (k >= int64_t{0}) {
    return int64_t{-1};
  } else {
    return xa_air_opt_l_fmm_diff(al_tail(xs), al_tail(ys), al_fx_add(i, int64_t{1}), i);
  }
}

/// `(op p q)` computing what a `br` on `l.fcmp pred x y` passes (`tv` when true, `fv` when false), or nil.
[[nodiscard]] AlVal xa_air_opt_l_fmm_sel(auto pred, auto x, auto y, auto tv, auto fv) {
  if (al_equal(tv, x) && al_equal(fv, y)) {
    return al_list((al_equal(pred, "olt") ? "l.fmin" : "l.fmax"), x, y);
  } else if (al_equal(tv, y) && al_equal(fv, x)) {
    return al_list((al_equal(pred, "olt") ? "l.fmax" : "l.fmin"), y, x);
  } else {
    return nullptr;
  }
}

/// Copy of operand list `xs` with position `k` replaced by `op`.
[[nodiscard]] AlVal xa_air_opt_l_fmm_put(auto xs, int64_t k, auto op, int64_t i, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    return xa_air_opt_l_fmm_put(
      al_tail(xs),
      k,
      op,
      al_fx_add(i, int64_t{1}),
      al_cons(al_if((i == k), [&]() { return op; }, [&]() { return al_head(xs); }), acc)
    );
  }
}

/// `(args k1 k2)` locating the one differing operand of two operand lists: top-level position k1 (k2 = -1), or
/// position k2 inside the `blk-ref` both lists hold at k1 (same target). Nil unless exactly one operand differs.
[[nodiscard]] AlVal xa_air_opt_l_fmm_path(auto xs, auto ys) {
  const auto k1 = xa_air_opt_l_fmm_diff(xs, ys, int64_t{0}, int64_t{-1});
  if (k1 < int64_t{0}) {
    return nullptr;
  } else {
    const auto a = al_nth(k1, xs);
    const auto b = al_nth(k1, ys);
    if (al_eq(xa_air_v_op_tag(a), al_sym("blk-ref")) &&
      al_eq(xa_air_v_op_tag(b), al_sym("blk-ref")) &&
      al_equal(xa_air_v_op_arg1(a), xa_air_v_op_arg1(b))) {
      const auto k2 = xa_air_opt_l_fmm_diff(xa_air_v_op_arg2(a), xa_air_v_op_arg2(b), int64_t{0}, int64_t{-1});
      if (k2 < int64_t{0}) {
        return nullptr;
      } else {
        return al_list(xs, k1, k2);
      }
    } else {
      return al_list(xs, k1, int64_t{-1});
    }
  }
}

/// The operand at path `p` (xa-air-opt-l-fmm-path) of operand list `xs`.
[[nodiscard]] AlVal xa_air_opt_l_fmm_at(auto xs, auto p) {
  if (al_nth(int64_t{2}, p) < int64_t{0}) {
    return al_nth(al_nth(int64_t{1}, p), xs);
  } else {
    return al_nth(al_nth(int64_t{2}, p), xa_air_v_op_arg2(al_nth(al_nth(int64_t{1}, p), xs)));
  }
}

/// Operand list `xs` with the operand at path `p` replaced by `op`.
[[nodiscard]] AlVal xa_air_opt_l_fmm_set(auto xs, auto p, auto op) {
  const auto k1 = al_nth(int64_t{1}, p);
  const auto k2 = al_nth(int64_t{2}, p);
  if (k2 < int64_t{0}) {
    return xa_air_opt_l_fmm_put(xs, k1, op, int64_t{0}, nullptr);
  } else {
    const auto r = al_nth(k1, xs);
    return xa_air_opt_l_fmm_put(
      xs,
      k1,
      al_list(
        al_sym("blk-ref"),
        xa_air_v_op_arg1(r),
        xa_air_opt_l_fmm_put(xa_air_v_op_arg2(r), k2, op, int64_t{0}, nullptr)
      ),
      int64_t{0},
      nullptr
    );
  }
}

/// The empty, parameterless and attribute-free block the argument-free target `r` names, or nil.
[[nodiscard]] AlVal xa_air_opt_l_fmm_arm(auto r, auto blocks, auto blkidx) {
  const auto bi = al_if(al_is_null(xa_air_v_op_arg2(r)), [&]() { return al_get(blkidx, xa_air_v_op_arg1(r)); }, [&]() { return nullptr; });
  if (al_is_null(bi)) {
    return nullptr;
  } else {
    const auto b = al_vec_ref(blocks, bi);
    if (al_is_null(xa_air_blk_params(b)) &&
      (al_len(xa_air_blk_insts(b)) == int64_t{0}) &&
      al_is_null(xa_air_blk_attrs(b)) &&
      (!al_is_null(xa_air_blk_term(b)))) {
      return b;
    } else {
      return nullptr;
    }
  }
}

/// `(term-op attrs src t-args f-args path)` of the select a `br` with targets `r1` / `r2` performs (see the section
/// comment), or nil: one block J reached with different arguments, or two empty arms with matching terminators.
[[nodiscard]] AlVal xa_air_opt_l_fmm_shape(auto r1, auto r2, auto term, auto blocks, auto blkidx) {
  if (al_equal(xa_air_v_op_arg1(r1), xa_air_v_op_arg1(r2))) {
    const auto p = xa_air_opt_l_fmm_path(al_list(r1), al_list(r2));
    if (al_is_null(p)) {
      return nullptr;
    } else {
      return al_list("jump", nullptr, xa_air_term_src(term), al_list(r1), al_list(r2), p);
    }
  } else {
    const auto b1 = xa_air_opt_l_fmm_arm(r1, blocks, blkidx);
    const auto b2 = al_if(al_is_null(b1), [&]() { return nullptr; }, [&]() { return xa_air_opt_l_fmm_arm(r2, blocks, blkidx); });
    const auto t1 = al_if(al_is_null(b2), [&]() { return nullptr; }, [&]() { return xa_air_blk_term(b1); });
    const auto t2 = al_if(al_is_null(b2), [&]() { return nullptr; }, [&]() { return xa_air_blk_term(b2); });
    const auto op = al_if(al_is_null(b2), [&]() { return ""; }, [&]() { return al_str(xa_air_term_op(t1)); });
    if ((!al_is_null(b2)) &&
      al_equal(op, al_str(xa_air_term_op(t2))) &&
      (al_equal(op, "ret") ||
        al_equal(op, "jump") ||
        al_equal(op, "tailcall") ||
        al_equal(op, "tailcall.u")) &&
      al_equal(xa_air_term_attrs(t1), xa_air_term_attrs(t2))) {
      const auto p = xa_air_opt_l_fmm_path(xa_air_term_args(t1), xa_air_term_args(t2));
      if (al_is_null(p)) {
        return nullptr;
      } else {
        return al_list(
          op,
          xa_air_term_attrs(t1),
          xa_air_term_src(t1),
          xa_air_term_args(t1),
          xa_air_term_args(t2),
          p
        );
      }
    } else {
      return nullptr;
    }
  }
}

/// Name of the block parameter receiving the selected value at path `p` of operand list `xs` (the parameter of the
/// `blk-ref` target at the inner position), or nil when the value leaves through a `ret` / `tailcall` operand.
[[nodiscard]] AlVal xa_air_opt_l_fmm_dest(auto xs, auto p, auto blocks, auto blkidx) {
  if (al_nth(int64_t{2}, p) < int64_t{0}) {
    return nullptr;
  } else {
    const auto bi = al_get(blkidx, xa_air_v_op_arg1(al_nth(al_nth(int64_t{1}, p), xs)));
    if (al_is_null(bi)) {
      return nullptr;
    } else {
      return xa_air_v_param_name(al_nth(al_nth(int64_t{2}, p), xa_air_blk_params(al_vec_ref(blocks, bi))));
    }
  }
}

/// Pushes onto `acc` the names of the parameters of `tparams` that edge arguments `as` pass `(var n)` to.
[[nodiscard]] AlVal xa_air_opt_l_fmm_flow_args(auto as, auto tparams, auto n, auto acc) {
  if ((!al_is_pair(as)) || (!al_is_pair(tparams))) {
    return acc;
  } else {
    return xa_air_opt_l_fmm_flow_args(
      al_tail(as),
      al_tail(tparams),
      n,
      [&]() -> AlVal {
        if (al_eq(xa_air_v_op_tag(al_head(as)), al_sym("var")) &&
          al_equal(xa_air_v_op_arg1(al_head(as)), n)) {
          return al_cons(xa_air_v_param_name(al_head(tparams)), acc);
        } else {
          return acc;
        }
      }()
    );
  }
}

/// Pushes onto `acc` the parameters that the `blk-ref` operands among `ops` pass `(var n)` to.
[[nodiscard]] AlVal xa_air_opt_l_fmm_flow_refs(auto ops, auto n, auto blocks, auto blkidx, auto acc) {
  if (!al_is_pair(ops)) {
    return acc;
  } else {
    const auto o = al_head(ops);
    const auto bi = al_if(al_eq(xa_air_v_op_tag(o), al_sym("blk-ref")), [&]() { return al_get(blkidx, xa_air_v_op_arg1(o)); }, [&]() { return nullptr; });
    return xa_air_opt_l_fmm_flow_refs(
      al_tail(ops),
      n,
      blocks,
      blkidx,
      [&]() -> AlVal {
        if (al_is_null(bi)) {
          return acc;
        } else {
          return xa_air_opt_l_fmm_flow_args(
            xa_air_v_op_arg2(o),
            xa_air_blk_params(al_vec_ref(blocks, bi)),
            n,
            acc
          );
        }
      }()
    );
  }
}

/// Pushes onto `acc` every block parameter some terminator of blocks b..nb-1 passes `(var n)` to.
[[nodiscard]] AlVal xa_air_opt_l_fmm_flows(auto blocks, int64_t b, int64_t nb, auto n, auto blkidx, auto acc) {
  if (b >= nb) {
    return acc;
  } else {
    const auto tm = xa_air_blk_term(al_vec_ref(blocks, b));
    return xa_air_opt_l_fmm_flows(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      n,
      blkidx,
      al_if(al_is_null(tm), [&]() { return acc; }, [&]() { return xa_air_opt_l_fmm_flow_refs(xa_air_term_args(tm), n, blocks, blkidx, acc); })
    );
  }
}

/// True when a name of worklist `wl` reaches, through block-parameter edges, operand name `xn` or `yn`: the select is
/// a loop-carried reduction. A walk past `fuel` names counts as one (keeping the branch is always correct).
[[nodiscard]] AlVal xa_air_opt_l_fmm_carried_p(auto wl, auto seen, auto blocks, auto blkidx, auto xn, auto yn, int64_t fuel) {
  if (al_is_null(wl)) {
    return nullptr;
  } else if (al_has(seen, al_head(wl))) {
    return xa_air_opt_l_fmm_carried_p(al_tail(wl), seen, blocks, blkidx, xn, yn, fuel);
  } else if (al_equal(al_head(wl), xn) || al_equal(al_head(wl), yn) || (fuel <= int64_t{0})) {
    return true;
  } else {
    return xa_air_opt_l_fmm_carried_p(
      xa_air_opt_l_fmm_flows(
        blocks,
        int64_t{0},
        al_len(blocks),
        al_head(wl),
        blkidx,
        al_tail(wl)
      ),
      al_put(seen, al_head(wl), true),
      blocks,
      blkidx,
      xn,
      yn,
      al_fx_sub(fuel, int64_t{1})
    );
  }
}

/// Set of the names worklist `wl` reaches through block-parameter edges (at most `fuel` names): where the selected
/// value travels once its `br` becomes a select.
[[nodiscard]] AlVal xa_air_opt_l_fmm_reach(auto wl, auto seen, auto blocks, auto blkidx, int64_t fuel) {
  if (al_is_null(wl) || (fuel <= int64_t{0})) {
    return seen;
  } else if (al_has(seen, al_head(wl))) {
    return xa_air_opt_l_fmm_reach(al_tail(wl), seen, blocks, blkidx, fuel);
  } else {
    return xa_air_opt_l_fmm_reach(
      xa_air_opt_l_fmm_flows(
        blocks,
        int64_t{0},
        al_len(blocks),
        al_head(wl),
        blkidx,
        al_tail(wl)
      ),
      al_put(seen, al_head(wl), true),
      blocks,
      blkidx,
      al_fx_sub(fuel, int64_t{1})
    );
  }
}

/// The instruction defining SSA name `n` according to `valtbl` (checked against `blocks`), or nil for a block
/// parameter, an unknown name or a stale entry.
[[nodiscard]] AlVal xa_air_opt_l_fmm_def_inst(auto n, auto blocks, auto valtbl) {
  const auto ve = al_get(valtbl, n);
  const auto bi = al_if(al_is_pair(ve), [&]() { return al_nth(int64_t{3}, ve); }, [&]() { return nullptr; });
  const auto ii = al_if(al_is_pair(ve), [&]() { return al_nth(int64_t{4}, ve); }, [&]() { return nullptr; });
  const auto insts = [&]() -> AlVal {
    if (al_is_int(bi) &&
      al_is_int(ii) &&
      (bi >= int64_t{0}) &&
      (bi < al_len(blocks)) &&
      (ii >= int64_t{0})) {
      return xa_air_blk_insts(al_vec_ref(blocks, bi));
    } else {
      return nullptr;
    }
  }();
  const auto ins = al_if(((!al_is_null(insts)) && (ii < al_len(insts))), [&]() { return al_vec_ref(insts, ii); }, [&]() { return nullptr; });
  const auto ds = al_if(al_is_null(ins), [&]() { return nullptr; }, [&]() { return xa_air_inst_dsts(ins); });
  if (al_is_pair(ds) && al_equal(al_str(al_head(al_head(ds))), al_str(n))) {
    return ins;
  } else {
    return nullptr;
  }
}

/// Base name `n` with `h.refine` / `l.copy` renamings peeled (at most `k` steps), so one vector has one name.
[[nodiscard]] AlVal xa_air_opt_l_fmm_base(auto n, auto blocks, auto valtbl, int64_t k) {
  const auto ins = al_if((k > int64_t{0}), [&]() { return xa_air_opt_l_fmm_def_inst(n, blocks, valtbl); }, [&]() { return nullptr; });
  const auto op = al_if(al_is_null(ins), [&]() { return ""; }, [&]() { return al_str(xa_air_inst_op(ins)); });
  const auto a = al_if(al_is_null(ins), [&]() { return nullptr; }, [&]() { return xa_air_inst_args(ins); });
  if ((al_equal(op, "h.refine") || al_equal(op, "l.copy")) &&
    al_is_pair(a) &&
    al_eq(xa_air_v_op_tag(al_head(a)), al_sym("var"))) {
    return xa_air_opt_l_fmm_base(
      xa_air_v_op_arg1(al_head(a)),
      blocks,
      valtbl,
      al_fx_sub(k, int64_t{1})
    );
  } else {
    return n;
  }
}

/// Integer of immediate operand `op` when its magnitude is below 2^28, or nil: with every affine coefficient and
/// constant also kept below 2^28 (xa-air-opt-l-fmm-lin-ok), no product of two of them reaches the 61-bit fixnum range.
[[nodiscard]] AlVal xa_air_opt_l_fmm_imm(auto op) {
  const auto v = al_if((al_is_pair(op) && al_eq(xa_air_v_op_tag(op), al_sym("imm-i"))), [&]() { return xa_air_v_op_arg1(op); }, [&]() { return nullptr; });
  if (al_is_int(v) && (v < int64_t{268435456}) && (v > int64_t{-268435456})) {
    return v;
  } else {
    return nullptr;
  }
}

/// Affine form `(root k c)` of integer operand `op`: its word is `k * U(root) + c`, U(root) the integer of a fixnum val
/// root (word `8 * U`) or the word of an i64 root, through `l.val.bits`, `l.fix.word`, `h.refine`, `l.add` / `l.sub`,
/// constant `l.mul` / `l.shl`, exact `l.sar`, and join parameters (xa-air-opt-l-fmm-lin-param). `(nil 0 c)` is a
/// constant, nil unknown (past `fuel` levels or terms beyond 2^28). One query memoizes every name it reaches
/// (xa-air-opt-l-fmm-lin-m), so a shared operand DAG costs time linear in its size.
[[nodiscard]] AlVal xa_air_opt_l_fmm_lin(auto op, auto blocks, auto blkidx, auto valtbl, int64_t fuel) {
  return al_head(xa_air_opt_l_fmm_lin_m(op, blocks, blkidx, valtbl, fuel, AlMap{}));
}

/// xa-air-opt-l-fmm-lin as `(form . memo)`, where `memo` maps each SSA name already analyzed to its form ('none for
/// unknown).
[[nodiscard]] AlVal xa_air_opt_l_fmm_lin_m(auto op, auto blocks, auto blkidx, auto valtbl, int64_t fuel, auto memo) {
  const auto c = xa_air_opt_l_fmm_imm(op);
  if (!al_is_null(c)) {
    return al_cons(al_list(nullptr, int64_t{0}, c), memo);
  } else if ((fuel <= int64_t{0}) ||
    (!al_is_pair(op)) ||
    (!(al_eq(xa_air_v_op_tag(op), al_sym("var"))))) {
    return al_cons(nullptr, memo);
  } else {
    return xa_air_opt_l_fmm_lin_memo(xa_air_v_op_arg1(op), blocks, blkidx, valtbl, fuel, memo);
  }
}

/// `(form . memo)` of SSA name `n`: its memo entry, or xa-air-opt-l-fmm-lin-name's result recorded under `n`. The name
/// is marked 'none while it is being analyzed, so a cycle through join parameters reads it as unknown.
[[nodiscard]] AlVal xa_air_opt_l_fmm_lin_memo(auto n, auto blocks, auto blkidx, auto valtbl, int64_t fuel, auto memo) {
  const auto hit = al_get(memo, n);
  if (!al_is_null(hit)) {
    return al_cons(al_if(al_eq(hit, al_sym("none")), [&]() { return nullptr; }, [&]() { return hit; }), memo);
  } else {
    const auto r = xa_air_opt_l_fmm_lin_name(
      n,
      blocks,
      blkidx,
      valtbl,
      al_fx_sub(fuel, int64_t{1}),
      al_put(memo, n, al_sym("none"))
    );
    return al_cons(al_head(r), al_put(al_tail(r), n, al_if(al_is_null(al_head(r)), [&]() { return al_sym("none"); }, [&]() { return al_head(r); })));
  }
}

/// `(form . memo)` of SSA name `n` from its defining instruction, or as a block parameter (xa-air-opt-l-fmm-lin-param).
[[nodiscard]] AlVal xa_air_opt_l_fmm_lin_name(auto n, auto blocks, auto blkidx, auto valtbl, int64_t fuel, auto memo) {
  const auto ins = xa_air_opt_l_fmm_def_inst(n, blocks, valtbl);
  const auto o = al_if(al_is_null(ins), [&]() { return ""; }, [&]() { return al_str(xa_air_inst_op(ins)); });
  const auto a = al_if(al_is_null(ins), [&]() { return nullptr; }, [&]() { return xa_air_inst_args(ins); });
  if (al_is_null(ins)) {
    return xa_air_opt_l_fmm_lin_param(n, blocks, blkidx, valtbl, fuel, memo);
  } else if (al_equal(o, "l.val.bits") ||
    al_equal(o, "l.fix.word") ||
    al_equal(o, "h.refine") ||
    al_equal(o, "l.copy")) {
    return xa_air_opt_l_fmm_lin_m(al_head(a), blocks, blkidx, valtbl, fuel, memo);
  } else if (al_equal(o, "h.const")) {
    const auto k = xa_air_opt_l_fmm_imm(al_head(a));
    return al_cons(al_if(al_is_null(k), [&]() { return nullptr; }, [&]() { return xa_air_opt_l_fmm_lin_ok(al_list(nullptr, int64_t{0}, al_fx_mul(int64_t{8}, k))); }), memo);
  } else if (al_equal(o, "l.add") ||
    al_equal(o, "l.sub") ||
    al_equal(o, "l.mul") ||
    al_equal(o, "l.shl") ||
    al_equal(o, "l.sar")) {
    return xa_air_opt_l_fmm_lin_bin(o, a, blocks, blkidx, valtbl, fuel, memo);
  } else {
    return al_cons(nullptr, memo);
  }
}

/// `(form . memo)` of binary AIR-L integer op `o` on operand list `a` (xa-air-opt-l-fmm-lin-arith of both forms).
[[nodiscard]] AlVal xa_air_opt_l_fmm_lin_bin(auto o, auto a, auto blocks, auto blkidx, auto valtbl, int64_t fuel, auto memo) {
  const auto p = xa_air_opt_l_fmm_lin_m(al_head(a), blocks, blkidx, valtbl, fuel, memo);
  const auto q = xa_air_opt_l_fmm_lin_m(al_nth(int64_t{1}, a), blocks, blkidx, valtbl, fuel, al_tail(p));
  return al_cons(xa_air_opt_l_fmm_lin_ok(xa_air_opt_l_fmm_lin_arith(o, al_head(p), al_head(q))), al_tail(q));
}

/// Affine form `l` when its coefficient and constant stay below 2^28 (so a product of two terms stays below 2^56),
/// else nil.
[[nodiscard]] AlVal xa_air_opt_l_fmm_lin_ok(auto l) {
  if (al_is_pair(l) &&
    (al_nth(int64_t{1}, l) < int64_t{268435456}) &&
    (al_nth(int64_t{1}, l) > int64_t{-268435456}) &&
    (al_nth(int64_t{2}, l) < int64_t{268435456}) &&
    (al_nth(int64_t{2}, l) > int64_t{-268435456})) {
    return l;
  } else {
    return nullptr;
  }
}

/// Affine form of AIR-L integer op `o` (l.add, l.sub, l.mul, l.shl, l.sar) of affine operands `p` and `q`, or nil:
/// products and shifts need a constant factor (shifts by at most 28), and a right shift only applies when it divides
/// both terms exactly.
[[nodiscard]] AlVal xa_air_opt_l_fmm_lin_arith(auto o, auto p, auto q) {
  if (al_is_null(p) || al_is_null(q)) {
    return nullptr;
  } else if (al_equal(o, "l.add")) {
    return xa_air_opt_l_fmm_lin_sum(p, q, int64_t{1});
  } else if (al_equal(o, "l.sub")) {
    return xa_air_opt_l_fmm_lin_sum(p, q, int64_t{-1});
  } else if (al_equal(o, "l.mul") && al_is_null(al_head(q))) {
    return al_list(
      al_head(p),
      al_fx_mul(al_nth(int64_t{1}, p), al_nth(int64_t{2}, q)),
      al_fx_mul(al_nth(int64_t{2}, p), al_nth(int64_t{2}, q))
    );
  } else if (al_equal(o, "l.mul") && al_is_null(al_head(p))) {
    return al_list(
      al_head(q),
      al_fx_mul(al_nth(int64_t{1}, q), al_nth(int64_t{2}, p)),
      al_fx_mul(al_nth(int64_t{2}, q), al_nth(int64_t{2}, p))
    );
  } else if ((!al_is_null(al_head(q))) ||
    (al_nth(int64_t{2}, q) < int64_t{0}) ||
    (al_nth(int64_t{2}, q) > int64_t{28})) {
    return nullptr;
  } else if (al_equal(o, "l.shl")) {
    return al_list(
      al_head(p),
      al_fx_mul(al_nth(int64_t{1}, p), al_shl(int64_t{1}, al_nth(int64_t{2}, q))),
      al_fx_mul(al_nth(int64_t{2}, p), al_shl(int64_t{1}, al_nth(int64_t{2}, q)))
    );
  } else if (al_equal(o, "l.sar") &&
    (al_mod(al_nth(int64_t{1}, p), al_shl(int64_t{1}, al_nth(int64_t{2}, q))) == int64_t{0}) &&
    (al_mod(al_nth(int64_t{2}, p), al_shl(int64_t{1}, al_nth(int64_t{2}, q))) == int64_t{0})) {
    return al_list(
      al_head(p),
      al_fx_div(al_nth(int64_t{1}, p), al_shl(int64_t{1}, al_nth(int64_t{2}, q))),
      al_fx_div(al_nth(int64_t{2}, p), al_shl(int64_t{1}, al_nth(int64_t{2}, q)))
    );
  } else {
    return nullptr;
  }
}

/// Affine `p + s * q` (s = 1 or -1) when the operands share their root or one is a constant, else nil.
[[nodiscard]] AlVal xa_air_opt_l_fmm_lin_sum(auto p, auto q, int64_t s) {
  if (al_is_null(al_head(q))) {
    return al_list(
      al_head(p),
      al_nth(int64_t{1}, p),
      al_fx_add(al_nth(int64_t{2}, p), al_fx_mul(s, al_nth(int64_t{2}, q)))
    );
  } else if (al_is_null(al_head(p))) {
    return al_list(
      al_head(q),
      al_fx_mul(s, al_nth(int64_t{1}, q)),
      al_fx_add(al_nth(int64_t{2}, p), al_fx_mul(s, al_nth(int64_t{2}, q)))
    );
  } else if (al_equal(al_head(p), al_head(q))) {
    const auto k = al_fx_add(al_nth(int64_t{1}, p), al_fx_mul(s, al_nth(int64_t{1}, q)));
    return al_list(
      al_if((k == int64_t{0}), [&]() { return nullptr; }, [&]() { return al_head(p); }),
      k,
      al_fx_add(al_nth(int64_t{2}, p), al_fx_mul(s, al_nth(int64_t{2}, q)))
    );
  } else {
    return nullptr;
  }
}

/// `(form . memo)` of block parameter `n`: itself as a root (`k` 8 for a val, 1 for an i64) in a loop header, an entry
/// block or when its incoming values disagree, else the common form of the values its non-cold predecessors pass.
[[nodiscard]] AlVal xa_air_opt_l_fmm_lin_param(auto n, auto blocks, auto blkidx, auto valtbl, int64_t fuel, auto memo) {
  const auto ve = al_get(valtbl, n);
  const auto bi = al_if(al_is_pair(ve), [&]() { return al_nth(int64_t{3}, ve); }, [&]() { return nullptr; });
  const auto root = al_list(
    n,
    ((al_is_pair(ve) && al_truthy(xa_air_v_type_is_p(al_nth(int64_t{1}, ve), "val"))) ? int64_t{8} : int64_t{1}),
    int64_t{0}
  );
  const auto tb = al_if((al_is_int(bi) && (bi >= int64_t{0}) && (bi < al_len(blocks))), [&]() { return al_vec_ref(blocks, bi); }, [&]() { return nullptr; });
  if (al_is_null(tb) || al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(tb), "loop-header"))) {
    return al_cons(root, memo);
  } else {
    const auto u = xa_air_opt_l_fmm_lin_in(
      blocks,
      int64_t{0},
      al_len(blocks),
      tb,
      n,
      blkidx,
      valtbl,
      fuel,
      al_cons(al_sym("none"), memo)
    );
    return al_cons(al_if((al_eq(al_head(u), al_sym("none")) || al_eq(al_head(u), al_sym("mixed"))), [&]() { return root; }, [&]() { return al_head(u); }), al_tail(u));
  }
}

/// Unifies the affine forms of the values the terminators of the non-cold blocks b..nb-1 pass to parameter `n` of
/// block `tb`, from state `st` = `(acc . memo)`: `acc` is `'none` before any value, then their common form, or `'mixed`
/// once one differs.
[[nodiscard]] AlVal xa_air_opt_l_fmm_lin_in(auto blocks, int64_t b, int64_t nb, auto tb, auto n, auto blkidx, auto valtbl, int64_t fuel, auto st) {
  if ((b >= nb) || al_eq(al_head(st), al_sym("mixed"))) {
    return st;
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto tm = xa_air_blk_term(blk);
    const auto ops = [&]() -> AlVal {
      if (al_is_null(tm) || al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "cold"))) {
        return nullptr;
      } else {
        return xa_air_opt_l_fmm_edge_args(
          xa_air_term_args(tm),
          xa_air_blk_name(tb),
          xa_air_opt_l_fmm_param_pos(xa_air_blk_params(tb), n, int64_t{0}),
          nullptr
        );
      }
    }();
    return xa_air_opt_l_fmm_lin_in(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      tb,
      n,
      blkidx,
      valtbl,
      fuel,
      xa_air_opt_l_fmm_lin_join(ops, blocks, blkidx, valtbl, fuel, st)
    );
  }
}

/// Folds the affine forms of operands `ops` into unification state `st` (see xa-air-opt-l-fmm-lin-in).
[[nodiscard]] AlVal xa_air_opt_l_fmm_lin_join(auto ops, auto blocks, auto blkidx, auto valtbl, int64_t fuel, auto st) {
  if ((!al_is_pair(ops)) || al_eq(al_head(st), al_sym("mixed"))) {
    return st;
  } else {
    const auto r = xa_air_opt_l_fmm_lin_m(al_head(ops), blocks, blkidx, valtbl, fuel, al_tail(st));
    const auto l = al_head(r);
    const auto acc = al_head(st);
    return xa_air_opt_l_fmm_lin_join(
      al_tail(ops),
      blocks,
      blkidx,
      valtbl,
      fuel,
      al_cons([&]() -> AlVal {
        if (al_is_null(l)) {
          return al_sym("mixed");
        } else if (al_eq(acc, al_sym("none"))) {
          return l;
        } else if (al_equal(acc, l)) {
          return acc;
        } else {
          return al_sym("mixed");
        }
      }(), al_tail(r))
    );
  }
}

/// Index of the parameter named `n` in block parameter list `ps` (from `i`), or -1.
[[nodiscard]] int64_t xa_air_opt_l_fmm_param_pos(auto ps, auto n, int64_t i) {
  if (!al_is_pair(ps)) {
    return int64_t{-1};
  } else if (al_equal(xa_air_v_param_name(al_head(ps)), n)) {
    return i;
  } else {
    return xa_air_opt_l_fmm_param_pos(al_tail(ps), n, al_fx_add(i, int64_t{1}));
  }
}

/// Pushes onto `acc` the operand at position `k` of every `blk-ref` to block `name` among terminator operands `ops`.
[[nodiscard]] AlVal xa_air_opt_l_fmm_edge_args(auto ops, auto name, int64_t k, auto acc) {
  if ((!al_is_pair(ops)) || (k < int64_t{0})) {
    return acc;
  } else if (al_eq(xa_air_v_op_tag(al_head(ops)), al_sym("blk-ref")) &&
    al_equal(xa_air_v_op_arg1(al_head(ops)), name) &&
    (k < xa_list_len(xa_air_v_op_arg2(al_head(ops))))) {
    return xa_air_opt_l_fmm_edge_args(
      al_tail(ops),
      name,
      k,
      al_cons(al_nth(k, xa_air_v_op_arg2(al_head(ops))), acc)
    );
  } else {
    return xa_air_opt_l_fmm_edge_args(al_tail(ops), name, k, acc);
  }
}

/// Per-iteration step of induction root `r` in U(r) units: the common `c / k0` of the incoming values of `r` affine in
/// `r` itself (`(r k0 c)`, a latch's update), or nil when there is none, they differ or the step is 0.
[[nodiscard]] AlVal xa_air_opt_l_fmm_iv_step(auto r, int64_t k0, auto blocks, auto blkidx, auto valtbl) {
  const auto ve = al_get(valtbl, r);
  const auto bi = al_if(al_is_pair(ve), [&]() { return al_nth(int64_t{3}, ve); }, [&]() { return nullptr; });
  const auto tb = al_if((al_is_int(bi) && (bi >= int64_t{0}) && (bi < al_len(blocks))), [&]() { return al_vec_ref(blocks, bi); }, [&]() { return nullptr; });
  const auto pos = al_if(al_is_null(tb), [&]() { return int64_t{-1}; }, [&]() { return xa_air_opt_l_fmm_param_pos(xa_air_blk_params(tb), r, int64_t{0}); });
  const auto ins = [&]() -> AlVal {
    if (pos < int64_t{0}) {
      return nullptr;
    } else {
      return xa_air_opt_l_fmm_all_in(
        blocks,
        int64_t{0},
        al_len(blocks),
        xa_air_blk_name(tb),
        pos,
        nullptr
      );
    }
  }();
  const auto st = xa_air_opt_l_fmm_steps(ins, r, k0, blocks, blkidx, valtbl, al_sym("none"));
  if (al_eq(st, al_sym("none")) || al_eq(st, al_sym("mixed")) || (st == int64_t{0})) {
    return nullptr;
  } else {
    return st;
  }
}

/// Every operand the terminators of blocks b..nb-1 pass at position `k` to block `name`.
[[nodiscard]] AlVal xa_air_opt_l_fmm_all_in(auto blocks, int64_t b, int64_t nb, auto name, int64_t k, auto acc) {
  if (b >= nb) {
    return acc;
  } else {
    const auto tm = xa_air_blk_term(al_vec_ref(blocks, b));
    return xa_air_opt_l_fmm_all_in(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      name,
      k,
      al_if(al_is_null(tm), [&]() { return acc; }, [&]() { return xa_air_opt_l_fmm_edge_args(xa_air_term_args(tm), name, k, acc); })
    );
  }
}

/// Folds the steps of the incoming values `ops` of root `r` (xa-air-opt-l-fmm-iv-step) into `acc`.
[[nodiscard]] AlVal xa_air_opt_l_fmm_steps(auto ops, auto r, int64_t k0, auto blocks, auto blkidx, auto valtbl, auto acc) {
  if ((!al_is_pair(ops)) || al_eq(acc, al_sym("mixed"))) {
    return acc;
  } else {
    const auto l = xa_air_opt_l_fmm_lin(al_head(ops), blocks, blkidx, valtbl, int64_t{24});
    return xa_air_opt_l_fmm_steps(
      al_tail(ops),
      r,
      k0,
      blocks,
      blkidx,
      valtbl,
      [&]() -> AlVal {
        if (al_is_null(l) || (!(al_equal(al_head(l), r)))) {
          return acc;
        } else if ((!(al_nth(int64_t{1}, l) == k0)) || (!(al_mod(al_nth(int64_t{2}, l), k0) == int64_t{0}))) {
          return al_sym("mixed");
        } else if (al_eq(acc, al_sym("none")) || (acc == al_fx_div(al_nth(int64_t{2}, l), k0))) {
          return al_fx_div(al_nth(int64_t{2}, l), k0);
        } else {
          return al_sym("mixed");
        }
      }()
    );
  }
}

/// Affine byte offset `(root k c)` of memory instruction `ins` (`disp` for l.load / l.store, `idx * scale + disp` for
/// l.loadx / l.storex), or nil.
[[nodiscard]] AlVal xa_air_opt_l_fmm_addr(auto ins, auto blocks, auto blkidx, auto valtbl) {
  const auto o = al_str(xa_air_inst_op(ins));
  const auto a = xa_air_inst_args(ins);
  if ((al_equal(o, "l.load") || al_equal(o, "l.store")) &&
    (!(al_is_null(xa_air_opt_l_fmm_imm(al_nth(int64_t{2}, a)))))) {
    return al_list(nullptr, int64_t{0}, xa_air_opt_l_fmm_imm(al_nth(int64_t{2}, a)));
  } else if (al_equal(o, "l.loadx") || al_equal(o, "l.storex")) {
    const auto l = xa_air_opt_l_fmm_lin(al_nth(int64_t{2}, a), blocks, blkidx, valtbl, int64_t{24});
    const auto s = xa_air_opt_l_fmm_imm(al_nth(int64_t{3}, a));
    const auto d = xa_air_opt_l_fmm_imm(al_nth(int64_t{4}, a));
    if (al_is_null(l) || al_is_null(s) || al_is_null(d)) {
      return nullptr;
    } else {
      return xa_air_opt_l_fmm_lin_ok(
        al_list(
          al_head(l),
          al_fx_mul(al_nth(int64_t{1}, l), s),
          al_fx_add(al_fx_mul(al_nth(int64_t{2}, l), s), d)
        )
      );
    }
  } else {
    return nullptr;
  }
}

/// Pushes onto `acc` `(base addr)` (canonical base, xa-air-opt-l-fmm-addr) for every `l.store` / `l.storex` of `insts`
/// from index `i` whose stored value (its last operand) is a name of set `vals`.
[[nodiscard]] AlVal xa_air_opt_l_fmm_blk_stores(std::vector<AlVal> insts, int64_t i, auto blocks, auto blkidx, auto vals, auto valtbl, auto acc) {
  if (i >= al_len(insts)) {
    return acc;
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto a = xa_air_inst_args(ins);
    const auto v = [&]() -> AlVal {
      if ((al_equal(op, "l.store") || al_equal(op, "l.storex")) &&
        al_is_pair(a) &&
        al_is_pair(al_tail(a))) {
        return al_head(al_reverse(a));
      } else {
        return nullptr;
      }
    }();
    return xa_air_opt_l_fmm_blk_stores(
      insts,
      al_fx_add(i, int64_t{1}),
      blocks,
      blkidx,
      vals,
      valtbl,
      [&]() -> AlVal {
        if ((!al_is_null(v)) &&
          al_eq(xa_air_v_op_tag(v), al_sym("var")) &&
          al_has(vals, xa_air_v_op_arg1(v)) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a)), al_sym("var"))) {
          return al_cons(al_list(
            xa_air_opt_l_fmm_base(
              xa_air_v_op_arg1(al_nth(int64_t{1}, a)),
              blocks,
              valtbl,
              int64_t{8}
            ),
            xa_air_opt_l_fmm_addr(ins, blocks, blkidx, valtbl)
          ), acc);
        } else {
          return acc;
        }
      }()
    );
  }
}

/// xa-air-opt-l-fmm-blk-stores over blocks b..nb-1.
[[nodiscard]] AlVal xa_air_opt_l_fmm_mem_scan(auto blocks, int64_t b, int64_t nb, auto blkidx, auto vals, auto valtbl, auto acc) {
  if (b >= nb) {
    return acc;
  } else {
    return xa_air_opt_l_fmm_mem_scan(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      blkidx,
      vals,
      valtbl,
      xa_air_opt_l_fmm_blk_stores(
        xa_air_blk_insts(al_vec_ref(blocks, b)),
        int64_t{0},
        blocks,
        blkidx,
        vals,
        valtbl,
        acc
      )
    );
  }
}

/// `(base addr)` of every `l.load` / `l.loadx` that names of worklist `wl` are, or are computed from through
/// instruction operands (at most `fuel` names, block parameters ending a path), pushed onto `acc`.
[[nodiscard]] AlVal xa_air_opt_l_fmm_loads(auto wl, auto seen, auto blocks, auto blkidx, auto valtbl, int64_t fuel, auto acc) {
  if (al_is_null(wl) || (fuel <= int64_t{0})) {
    return acc;
  } else if (al_is_null(al_head(wl)) || al_has(seen, al_head(wl))) {
    return xa_air_opt_l_fmm_loads(al_tail(wl), seen, blocks, blkidx, valtbl, fuel, acc);
  } else {
    const auto ins = xa_air_opt_l_fmm_def_inst(al_head(wl), blocks, valtbl);
    const auto op = al_if(al_is_null(ins), [&]() { return ""; }, [&]() { return al_str(xa_air_inst_op(ins)); });
    const auto a = al_if(al_is_null(ins), [&]() { return nullptr; }, [&]() { return xa_air_inst_args(ins); });
    const auto ld = ((al_equal(op, "l.load") || al_equal(op, "l.loadx")) &&
      al_is_pair(al_tail(a)) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a)), al_sym("var")));
    return xa_air_opt_l_fmm_loads(
      xa_air_opt_l_fmm_var_names(a, al_tail(wl)),
      al_put(seen, al_head(wl), true),
      blocks,
      blkidx,
      valtbl,
      al_fx_sub(fuel, int64_t{1}),
      [&]() -> AlVal {
        if (al_truthy(ld)) {
          return al_cons(al_list(
            xa_air_opt_l_fmm_base(
              xa_air_v_op_arg1(al_nth(int64_t{1}, a)),
              blocks,
              valtbl,
              int64_t{8}
            ),
            xa_air_opt_l_fmm_addr(ins, blocks, blkidx, valtbl)
          ), acc);
        } else {
          return acc;
        }
      }()
    );
  }
}

/// Pushes onto `acc` the names of the `(var n)` operands of operand list `ops`.
[[nodiscard]] AlVal xa_air_opt_l_fmm_var_names(auto ops, auto acc) {
  if (!al_is_pair(ops)) {
    return acc;
  } else if (al_eq(xa_air_v_op_tag(al_head(ops)), al_sym("var"))) {
    return xa_air_opt_l_fmm_var_names(al_tail(ops), al_cons(xa_air_v_op_arg1(al_head(ops)), acc));
  } else {
    return xa_air_opt_l_fmm_var_names(al_tail(ops), acc);
  }
}

/// True when load `ld` reads, a whole positive number of iterations later, the element store `st` writes (both
/// `(base addr)`): one base and root, one nonzero coefficient `k`, and `(c_st - c_ld) / (k * step)` an integer >= 1.
[[nodiscard]] AlVal xa_air_opt_l_fmm_lag_p(auto st, auto ld, auto blocks, auto blkidx, auto valtbl) {
  const auto sa = al_nth(int64_t{1}, st);
  const auto la = al_nth(int64_t{1}, ld);
  const auto r = al_if(al_is_pair(sa), [&]() { return al_head(sa); }, [&]() { return nullptr; });
  const auto k = al_if(al_is_pair(sa), [&]() { return al_nth(int64_t{1}, sa); }, [&]() { return int64_t{0}; });
  const auto ve = al_if(al_is_null(r), [&]() { return nullptr; }, [&]() { return al_get(valtbl, r); });
  const auto dlt = [&]() -> AlVal {
    if ((!al_is_null(r)) &&
      al_equal(al_head(st), al_head(ld)) &&
      al_is_pair(la) &&
      al_equal(al_head(la), r) &&
      (al_nth(int64_t{1}, la) == k) &&
      (!(k == int64_t{0}))) {
      return xa_air_opt_l_fmm_iv_step(
        r,
        ((al_is_pair(ve) && al_truthy(xa_air_v_type_is_p(al_nth(int64_t{1}, ve), "val"))) ? int64_t{8} : int64_t{1}),
        blocks,
        blkidx,
        valtbl
      );
    } else {
      return nullptr;
    }
  }();
  const auto u = al_if(al_is_null(dlt), [&]() { return int64_t{0}; }, [&]() { return al_fx_mul(k, dlt); });
  const auto d = al_if(al_is_null(dlt), [&]() { return int64_t{0}; }, [&]() { return al_fx_sub(al_nth(int64_t{2}, sa), al_nth(int64_t{2}, la)); });
  return ((!(u == int64_t{0})) && (al_mod(d, u) == int64_t{0}) && (al_fx_div(d, u) >= int64_t{1}));
}

/// True when some store of `sts` and load of `lds` satisfy xa-air-opt-l-fmm-lag-p.
[[nodiscard]] AlVal xa_air_opt_l_fmm_any_lag_p(auto sts, auto lds, auto all_lds, auto blocks, auto blkidx, auto valtbl) {
  if (!al_is_pair(sts)) {
    return nullptr;
  } else if (!al_is_pair(lds)) {
    return xa_air_opt_l_fmm_any_lag_p(al_tail(sts), all_lds, all_lds, blocks, blkidx, valtbl);
  } else if (al_truthy(xa_air_opt_l_fmm_lag_p(al_head(sts), al_head(lds), blocks, blkidx, valtbl))) {
    return true;
  } else {
    return xa_air_opt_l_fmm_any_lag_p(sts, al_tail(lds), all_lds, blocks, blkidx, valtbl);
  }
}

/// True when the select is carried through memory: a value it reaches (xa-air-opt-l-fmm-reach from `dst`) is stored to
/// an element that a load feeding operand `x` or `y` reads on a later iteration of the store's induction variable
/// (xa-air-opt-l-fmm-lag-p: a projected Gauss-Seidel sweep reads v[i-1] after writing v[i] = max(...) on the iteration
/// before). A select would put its latency on that recurrence every iteration, while a predicted branch whose taken arm
/// is a fresh load breaks the chain; an in-place v[i] = min(v[i], d) or a store to other elements keeps its select.
[[nodiscard]] AlVal xa_air_opt_l_fmm_mem_carried_p(auto blocks, auto blkidx, auto valtbl, auto dst, auto x, auto y) {
  const auto vals = xa_air_opt_l_fmm_reach(al_list(dst), AlMap{}, blocks, blkidx, int64_t{64});
  const auto sts = xa_air_opt_l_fmm_mem_scan(
    blocks,
    int64_t{0},
    al_len(blocks),
    blkidx,
    vals,
    valtbl,
    nullptr
  );
  const auto lds = [&]() -> AlVal {
    if (al_is_pair(sts)) {
      return xa_air_opt_l_fmm_loads(
        xa_air_opt_l_fmm_var_names(al_list(x, y), nullptr),
        AlMap{},
        blocks,
        blkidx,
        valtbl,
        int64_t{96},
        nullptr
      );
    } else {
      return nullptr;
    }
  }();
  return xa_air_opt_l_fmm_any_lag_p(sts, lds, lds, blocks, blkidx, valtbl);
}

/// `(sel shape fcmp-inst)` when block `blk` ends in a fusable min/max `br` (see the section comment), else nil.
[[nodiscard]] AlVal xa_air_opt_l_fmm_match(auto blk, auto blocks, auto blkidx, auto valtbl) {
  const auto term = xa_air_blk_term(blk);
  const auto targs = al_if(((!al_is_null(term)) && al_equal(al_str(xa_air_term_op(term)), "br")), [&]() { return xa_air_term_args(term); }, [&]() { return nullptr; });
  const auto shp = [&]() -> AlVal {
    if (al_is_pair(targs) &&
      (xa_list_len(targs) == int64_t{3}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, targs)), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, targs)), al_sym("blk-ref")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, targs)), al_sym("blk-ref"))) {
      return xa_air_opt_l_fmm_shape(
        al_nth(int64_t{1}, targs),
        al_nth(int64_t{2}, targs),
        term,
        blocks,
        blkidx
      );
    } else {
      return nullptr;
    }
  }();
  const auto insts = xa_air_blk_insts(blk);
  const auto ci = [&]() -> AlVal {
    if (al_is_null(shp)) {
      return nullptr;
    } else {
      return xa_air_opt_l_fmm_def(
        insts,
        al_fx_sub(al_len(insts), int64_t{1}),
        xa_air_v_op_arg1(al_nth(int64_t{0}, targs))
      );
    }
  }();
  const auto cargs = al_if(al_is_null(ci), [&]() { return nullptr; }, [&]() { return xa_air_inst_args(ci); });
  const auto pred = al_if((al_is_null(ci) || (!(xa_list_len(cargs) == int64_t{3}))), [&]() { return nullptr; }, [&]() { return xa_air_opt_l_fmm_pred(cargs); });
  const auto tv = al_if(al_is_null(pred), [&]() { return nullptr; }, [&]() { return xa_air_opt_l_fmm_at(al_nth(int64_t{3}, shp), al_nth(int64_t{5}, shp)); });
  const auto fv = al_if(al_is_null(pred), [&]() { return nullptr; }, [&]() { return xa_air_opt_l_fmm_at(al_nth(int64_t{4}, shp), al_nth(int64_t{5}, shp)); });
  if ((!al_is_null(pred)) &&
    al_eq(xa_air_v_op_tag(tv), al_sym("var")) &&
    al_eq(xa_air_v_op_tag(fv), al_sym("var")) &&
    al_truthy(xa_air_v_type_is_p(xa_air_v_op_type(tv, valtbl), "f64")) &&
    al_truthy(xa_air_v_type_is_p(xa_air_v_op_type(fv, valtbl), "f64"))) {
    const auto sel = xa_air_opt_l_fmm_sel(pred, al_nth(int64_t{1}, cargs), al_nth(int64_t{2}, cargs), tv, fv);
    const auto dst = al_if(al_is_null(sel), [&]() { return nullptr; }, [&]() { return xa_air_opt_l_fmm_dest(al_nth(int64_t{3}, shp), al_nth(int64_t{5}, shp), blocks, blkidx); });
    if (al_is_null(sel)) {
      return nullptr;
    } else if ((!al_is_null(dst)) &&
      al_truthy(xa_air_opt_l_fmm_carried_p(
        al_list(dst),
        AlMap{},
        blocks,
        blkidx,
        xa_air_v_op_arg1(al_nth(int64_t{1}, cargs)),
        xa_air_v_op_arg1(al_nth(int64_t{2}, cargs)),
        int64_t{64}
      ))) {
      return nullptr;
    } else if ((!al_is_null(dst)) &&
      al_truthy(xa_air_opt_l_fmm_mem_carried_p(
        blocks,
        blkidx,
        valtbl,
        dst,
        al_nth(int64_t{1}, cargs),
        al_nth(int64_t{2}, cargs)
      ))) {
      return nullptr;
    } else {
      return al_list(sel, shp, ci);
    }
  } else {
    return nullptr;
  }
}

/// Block `blk` rewritten for match `m` (xa-air-opt-l-fmm-match): the select appended as `(= (nm f64) (op p q))` and
/// the `br` replaced by the arms' common terminator taking `nm` at the differing operand.
[[nodiscard]] AlVal xa_air_opt_l_fmm_rewrite(auto blk, auto m, auto nm) {
  const auto sel = al_nth(int64_t{0}, m);
  const auto shp = al_nth(int64_t{1}, m);
  const auto insts = xa_air_blk_insts(blk);
  const auto si = xa_air_mk_inst(
    al_list(al_list(nm, "f64")),
    al_nth(int64_t{0}, sel),
    al_list(al_nth(int64_t{1}, sel), al_nth(int64_t{2}, sel)),
    nullptr,
    xa_air_inst_src(al_nth(int64_t{2}, m)),
    nullptr
  );
  return xa_air_mk_blk(
    xa_air_blk_id(blk),
    xa_air_blk_name(blk),
    xa_air_blk_params(blk),
    xa_air_opt_licm_vec_append(insts, int64_t{0}, al_len(insts), al_list(si), nullptr),
    xa_air_mk_term(
      al_nth(int64_t{0}, shp),
      xa_air_opt_l_fmm_set(
        al_nth(int64_t{3}, shp),
        al_nth(int64_t{5}, shp),
        al_list(al_sym("var"), nm)
      ),
      al_nth(int64_t{2}, shp),
      al_nth(int64_t{1}, shp)
    ),
    xa_air_blk_attrs(blk)
  );
}

/// First `(name . n)` with name `fmm_<n>` (n counting up) unused by the value table and the block index.
[[nodiscard]] AlVal xa_air_opt_l_fmm_fresh(int64_t n, auto valtbl, auto blkidx) {
  const auto nm = al_cat("fmm_", al_str(n));
  if ((!(al_is_null(al_get(valtbl, nm)))) || (!(al_is_null(al_get(blkidx, nm))))) {
    return xa_air_opt_l_fmm_fresh(al_fx_add(n, int64_t{1}), valtbl, blkidx);
  } else {
    return al_cons(nm, n);
  }
}

/// Rewrites every fusable block from index `b` on: `(blocks-in-order . changed)`.
[[nodiscard]] AlVal xa_air_opt_l_fmm_scan(auto blocks, int64_t b, int64_t nb, auto valtbl, auto blkidx, int64_t n, auto acc, auto changed) {
  if (b >= nb) {
    return al_cons(al_reverse(acc), changed);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto m = xa_air_opt_l_fmm_match(blk, blocks, blkidx, valtbl);
    if (al_is_null(m)) {
      return xa_air_opt_l_fmm_scan(
        blocks,
        al_fx_add(b, int64_t{1}),
        nb,
        valtbl,
        blkidx,
        n,
        al_cons(blk, acc),
        changed
      );
    } else {
      const auto nr = xa_air_opt_l_fmm_fresh(n, valtbl, blkidx);
      return xa_air_opt_l_fmm_scan(
        blocks,
        al_fx_add(b, int64_t{1}),
        nb,
        valtbl,
        blkidx,
        al_fx_add(al_tail(nr), int64_t{1}),
        al_cons(xa_air_opt_l_fmm_rewrite(blk, m, al_head(nr)), acc),
        true
      );
    }
  }
}

/// Fuses every branchy f64 min/max `br` of `fn` into l.fmin / l.fmax. It runs on the cleaned CFG (after
/// xa-air-opt-l-fn-core: threaded joins, no dead arm code); a rewrite only drops edges (a duplicate one, or the edges to
/// two arms the block replicates), so block ids stay valid. Arms left without a predecessor are pruned, and DCE drops
/// each `l.fcmp` the `br` was its only use of.
[[nodiscard]] AlVal xa_air_opt_l_fminmax_fn(auto fn) {
  const auto blocks = xa_air_fn_blocks(fn);
  if (al_len(blocks) <= int64_t{1}) {
    return fn;
  } else {
    const auto r = xa_air_opt_l_fmm_scan(
      blocks,
      int64_t{0},
      al_len(blocks),
      xa_air_fn_valtbl(fn),
      xa_air_fn_blkidx(fn),
      int64_t{0},
      nullptr,
      nullptr
    );
    if (al_is_null(al_tail(r))) {
      return fn;
    } else {
      return xa_air_opt_dce_fn(xa_air_opt_prune_unreachable(xa_air_opt_rebuild_fn_bi(fn, xa_air_list_to_vec(al_head(r)), xa_air_fn_blkidx(fn))));
    }
  }
}

/// Counts incoming edges into `!map` `pm` for every `blk-ref` operand in `args`, including the target each `sw-arm` wraps.
// !unique: pm: !map, -> !map
[[nodiscard]] AlMap xa_air_opt_l_dp_count_ops(auto args, auto blkidx, AlMap pm) {
  if (!al_is_pair(args)) {
    return pm;
  } else {
    const auto o = al_head(args);
    const auto tag = xa_air_v_op_tag(o);
    const auto bref = al_if(al_eq(tag, al_sym("sw-arm")), [&]() { return xa_air_v_op_arg2(o); }, [&]() { return o; });
    const auto tname = al_if((al_is_pair(bref) && al_eq(xa_air_v_op_tag(bref), al_sym("blk-ref"))), [&]() { return xa_air_v_op_arg1(bref); }, [&]() { return nullptr; });
    const auto tid = al_if(al_is_null(tname), [&]() { return nullptr; }, [&]() { return al_get(blkidx, tname); });
    return xa_air_opt_l_dp_count_ops(
      al_tail(args),
      blkidx,
      [&]() -> AlVal {
        if (al_is_null(tid)) {
          return pm;
        } else {
          const auto c = al_get(pm, tid);
          return al_put(pm, tid, al_fx_add(al_if(al_is_null(c), [&]() { return int64_t{0}; }, [&]() { return c; }), int64_t{1}));
        }
      }()
    );
  }
}

/// Scans instructions i..n-1 of a block to count abnormal edges (`h.case`/`h.catch.enter`) into `!map` `pm`.
// !unique: pm: !map, -> !map
[[nodiscard]] AlMap xa_air_opt_l_dp_count_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto blkidx, AlMap pm) {
  if (i >= n) {
    return pm;
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op0 = xa_air_inst_op(ins);
    const auto op = al_if(al_is_str(op0), [&]() { return op0; }, [&]() { return al_str(op0); });
    return xa_air_opt_l_dp_count_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      blkidx,
      [&]() -> AlVal {
        if ((al_len(op) > int64_t{1}) &&
          (al_at_c<0>(op) == int64_t{104}) &&
          (al_equal(op, "h.case") || al_equal(op, "h.catch.enter"))) {
          return xa_air_opt_l_dp_count_ops(xa_air_inst_args(ins), blkidx, pm);
        } else {
          return pm;
        }
      }()
    );
  }
}

/// Counts all incoming CFG edges for blocks b..nb-1 into `!map` `pm`; entry (0) and handler blocks are pinned to >= 2.
// !unique: pm: !map, -> !map
[[nodiscard]] AlMap xa_air_opt_l_dp_pred_counts(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto blkidx, AlMap pm) {
  if (b >= nb) {
    return pm;
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto insts = xa_air_blk_insts(blk);
    const auto tm = xa_air_blk_term(blk);
    const AlMap pm1 = xa_air_opt_l_dp_count_insts(
      insts,
      int64_t{0},
      al_len(insts),
      blkidx,
      al_if(((b == int64_t{0}) || al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(blk), "handler"))), [&]() { return al_put(pm, b, int64_t{2}); }, [&]() { return pm; })
    ); // !unique
    return xa_air_opt_l_dp_pred_counts(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      blkidx,
      al_if(al_is_null(tm), [&]() { return pm1; }, [&]() { return xa_air_opt_l_dp_count_ops(xa_air_term_args(tm), blkidx, pm1); })
    );
  }
}

/// True when SSA var `vx` is defined strictly after `vy` in RPO/instruction order (so `vy` dominates `vx`).
[[nodiscard]] AlVal xa_air_opt_l_dp_after_p(auto vx, auto vy, auto valtbl, auto rpo_pos) {
  const auto ex = xa_air_v_val_entry(vx, valtbl);
  const auto ey = xa_air_v_val_entry(vy, valtbl);
  if (al_is_null(ex) || al_is_null(ey)) {
    return nullptr;
  } else {
    const auto rx = xa_air_opt_rn_get(rpo_pos, al_nth(int64_t{3}, ex));
    const auto ry = xa_air_opt_rn_get(rpo_pos, al_nth(int64_t{3}, ey));
    return ((!al_is_null(rx)) &&
      (!al_is_null(ry)) &&
      ((rx > ry) || ((rx == ry) && (al_nth(int64_t{4}, ex) > al_nth(int64_t{4}, ey)))));
  }
}

/// True when SSA var `v` has plain `i64` type and no special refinement facts.
[[nodiscard]] AlVal xa_air_opt_l_dp_plain_i64_p(auto v, auto valtbl) {
  const auto e = xa_air_v_val_entry(v, valtbl);
  return al_and(
    (!al_is_null(e)),
    [&]() -> AlVal {
      return al_and(
        xa_air_v_type_is_p(al_nth(int64_t{1}, e), "i64"),
        [&]() -> AlVal {
          return al_is_null(al_nth(int64_t{2}, e));
        }
      );
    }
  );
}

/// Chooses `(from-var . rep-opnd)` for an `a == b` branch predicate on plain `i64` operands, else nil.
[[nodiscard]] AlVal xa_air_opt_l_dp_eq_pair(auto a, auto b, auto valtbl, auto rpo_pos) {
  const auto ta = xa_air_v_op_tag(a);
  const auto tb = xa_air_v_op_tag(b);
  if (al_eq(ta, al_sym("var")) &&
    al_eq(tb, al_sym("imm-i")) &&
    al_truthy([&]() -> AlVal {
      const auto k = xa_air_v_op_arg1(b);
      return al_and(
        al_is_int(k),
        [&]() -> AlVal {
          return al_and((!al_is_f64(k)), [&]() -> AlVal { return xa_air_l_fixnum_fits(k); });
        }
      );
    }()) &&
    al_truthy(xa_air_opt_l_dp_plain_i64_p(xa_air_v_op_arg1(a), valtbl))) {
    return al_cons(xa_air_v_op_arg1(a), b);
  } else if (al_eq(tb, al_sym("var")) &&
    al_eq(ta, al_sym("imm-i")) &&
    al_truthy([&]() -> AlVal {
      const auto k = xa_air_v_op_arg1(a);
      return al_and(
        al_is_int(k),
        [&]() -> AlVal {
          return al_and((!al_is_f64(k)), [&]() -> AlVal { return xa_air_l_fixnum_fits(k); });
        }
      );
    }()) &&
    al_truthy(xa_air_opt_l_dp_plain_i64_p(xa_air_v_op_arg1(b), valtbl))) {
    return al_cons(xa_air_v_op_arg1(b), a);
  } else if (al_eq(ta, al_sym("var")) &&
    al_eq(tb, al_sym("var")) &&
    al_truthy([&]() -> AlVal {
      const auto va = xa_air_v_op_arg1(a);
      const auto vb = xa_air_v_op_arg1(b);
      return al_and(
        (!(al_equal(va, vb))),
        [&]() -> AlVal {
          return al_and(
            xa_air_opt_l_dp_plain_i64_p(va, valtbl),
            [&]() -> AlVal {
              return xa_air_opt_l_dp_plain_i64_p(vb, valtbl);
            }
          );
        }
      );
    }())) {
    const auto va = xa_air_v_op_arg1(a);
    const auto vb = xa_air_v_op_arg1(b);
    if (al_truthy(xa_air_opt_l_dp_after_p(va, vb, valtbl, rpo_pos))) {
      return al_cons(va, b);
    } else if (al_truthy(xa_air_opt_l_dp_after_p(vb, va, valtbl, rpo_pos))) {
      return al_cons(vb, a);
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// True when instruction `(op attrs)` is an AIR-L/SIMD non-call op that cannot trigger GC (plain ALU, load, store, etc.).
[[nodiscard]] AlVal xa_air_opt_l_dp_noncall_nogc_p(auto op, auto attrs) {
  return al_and(
    (!al_truthy(xa_air_opt_gvn_special_attrs_p(attrs))),
    [&]() -> AlVal {
      return al_and(
        (al_len(op) >= int64_t{3}),
        [&]() -> AlVal {
          return al_and(
            ((al_at_c<0>(op) == int64_t{108}) || (al_at_c<0>(op) == int64_t{118})),
            [&]() -> AlVal {
              return al_and(
                (al_at_c<1>(op) == int64_t{46}),
                [&]() -> AlVal {
                  return [&]() -> AlVal {
                    const auto info = xa_air_op_info(op);
                    return ((!al_is_null(info)) &&
                      al_equal(al_nth(int64_t{0}, info), "l") &&
                      ((al_nth(int64_t{4}, info) & int64_t{156}) == int64_t{0}) &&
                      ((al_nth(int64_t{5}, info) & int64_t{193}) == int64_t{0}) &&
                      (!(al_equal(op, "l.gc.check"))) &&
                      (!(al_equal(op, "l.store.wb"))) &&
                      (!(al_equal(op, "l.sys"))));
                  }();
                }
              );
            }
          );
        }
      );
    }
  );
}

/// True when `call.rt` has explicit `("nogc" t)`, zero GC/alloc/io effects, and no safepoint attribute.
[[nodiscard]] AlVal xa_air_opt_l_dp_nogc_call_p(auto op, auto attrs) {
  return al_and(
    al_equal(op, "call.rt"),
    [&]() -> AlVal {
      return al_and(
        al_is_pair(attrs),
        [&]() -> AlVal {
          return al_and(
            [&]() -> AlVal {
              const auto ng = xa_air_v_get_attr(attrs, "nogc");
              return ((!al_is_null(ng)) && (!al_is_null(al_tail(ng))));
            }(),
            [&]() -> AlVal {
              return (((al_tail(xa_air_v_attr_eff_mask(attrs, int64_t{0}, nullptr)) & int64_t{28}) == int64_t{0}) &&
                (!(al_truthy(xa_air_v_has_attr_p(attrs, "safepoint")))));
            }
          );
        }
      );
    }
  );
}

/// Key for pure `l.ptr.add` (base var + offset var/imm) or nil.
[[nodiscard]] AlVal xa_air_opt_l_dp_ptr_key(auto args) {
  if (!(al_is_pair(args) && al_is_pair(al_tail(args)))) {
    return nullptr;
  } else {
    const auto a = al_head(args);
    const auto b = al_nth(int64_t{1}, args);
    if (!(al_eq(xa_air_v_op_tag(a), al_sym("var")))) {
      return nullptr;
    } else {
      const auto bn = xa_air_v_op_arg1(a);
      const auto tb = xa_air_v_op_tag(b);
      if (al_eq(tb, al_sym("var"))) {
        return al_cat("v", al_str(al_len(bn)), ":", bn, xa_air_v_op_arg1(b));
      } else if (al_eq(tb, al_sym("imm-i"))) {
        return al_cat("i", al_str(xa_air_v_op_arg1(b)), ":", bn);
      } else {
        return nullptr;
      }
    }
  }
}

/// Key for pure `l.add` of an `i64` var and a small integer immediate, else nil.
[[nodiscard]] AlVal xa_air_opt_l_dp_add_key(auto args) {
  if (!(al_is_pair(args) && al_is_pair(al_tail(args)))) {
    return nullptr;
  } else {
    const auto a = al_head(args);
    const auto b = al_nth(int64_t{1}, args);
    if (al_eq(xa_air_v_op_tag(a), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(b), al_sym("imm-i")) &&
      al_is_int(xa_air_v_op_arg1(b)) &&
      (!al_is_f64(xa_air_v_op_arg1(b)))) {
      return al_cat(al_str(xa_air_v_op_arg1(b)), ":", xa_air_v_op_arg1(a));
    } else if (al_eq(xa_air_v_op_tag(b), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(a), al_sym("imm-i")) &&
      al_is_int(xa_air_v_op_arg1(a)) &&
      (!al_is_f64(xa_air_v_op_arg1(a)))) {
      return al_cat(al_str(xa_air_v_op_arg1(a)), ":", xa_air_v_op_arg1(b));
    } else {
      return nullptr;
    }
  }
}

/// Applies both global CSE substitutions (`gsubst`) and local path-conditioned substitutions (`lsubst`) to `ins`.
[[nodiscard]] AlVal xa_air_opt_l_dp_subst_inst(auto ins, auto gsubst, auto lsubst) {
  const auto i1 = al_if((al_len(gsubst) == int64_t{0}), [&]() { return ins; }, [&]() { return xa_air_opt_subst_inst(ins, gsubst); });
  if (al_len(lsubst) == int64_t{0}) {
    return i1;
  } else {
    return xa_air_opt_subst_inst(i1, lsubst);
  }
}

/// Applies both `gsubst` and `lsubst` to terminator `term`.
[[nodiscard]] AlVal xa_air_opt_l_dp_subst_term(auto term, auto gsubst, auto lsubst) {
  const auto t1 = al_if((al_len(gsubst) == int64_t{0}), [&]() { return term; }, [&]() { return xa_air_opt_subst_term(term, gsubst); });
  if (al_len(lsubst) == int64_t{0}) {
    return t1;
  } else {
    return xa_air_opt_subst_term(t1, lsubst);
  }
}

/// Records `ubnd` and `add1-of-zext32` metadata for a kept `l.add` instruction on `i64`.
[[nodiscard]] AlVal xa_air_opt_l_dp_add_meta(auto d0, auto args, auto ubnd, auto zext32, auto add1) {
  const auto a = al_head(args);
  const auto b = al_nth(int64_t{1}, args);
  const auto av = al_if(al_eq(xa_air_v_op_tag(a), al_sym("var")), [&]() { return xa_air_v_op_arg1(a); }, [&]() { return nullptr; });
  const auto bv = al_if(al_eq(xa_air_v_op_tag(b), al_sym("var")), [&]() { return xa_air_v_op_arg1(b); }, [&]() { return nullptr; });
  const auto ai = al_if(al_eq(xa_air_v_op_tag(a), al_sym("imm-i")), [&]() { return xa_air_v_op_arg1(a); }, [&]() { return nullptr; });
  const auto bi = al_if(al_eq(xa_air_v_op_tag(b), al_sym("imm-i")), [&]() { return xa_air_v_op_arg1(b); }, [&]() { return nullptr; });
  const auto base_v = [&]() -> AlVal {
    if ((!al_is_null(av)) && al_is_int(bi) && (!al_is_f64(bi))) {
      return av;
    } else if ((!al_is_null(bv)) && al_is_int(ai) && (!al_is_f64(ai))) {
      return bv;
    } else {
      return nullptr;
    }
  }();
  const auto c_imm = [&]() -> AlVal {
    if ((!al_is_null(av)) && al_is_int(bi) && (!al_is_f64(bi))) {
      return bi;
    } else if ((!al_is_null(bv)) && al_is_int(ai) && (!al_is_f64(ai))) {
      return ai;
    } else {
      return nullptr;
    }
  }();
  const auto ub0 = al_if(al_is_null(base_v), [&]() { return nullptr; }, [&]() { return al_get(ubnd, base_v); });
  const auto ubnd1 = al_if(((!al_is_null(ub0)) && (c_imm >= int64_t{0}) && ((ub0 + c_imm) <= int64_t{4294967295LL})), [&]() { return al_put(ubnd, d0, (ub0 + c_imm)); }, [&]() { return ubnd; });
  const auto add1_1 = al_if(((!al_is_null(base_v)) && (c_imm == int64_t{1}) && al_has(zext32, base_v)), [&]() { return al_put(add1, d0, base_v); }, [&]() { return add1; });
  return al_cons(ubnd1, add1_1);
}

/// True when `(op args)` produces a value proven in `[0, 4294967295]` (u32-bounded).
[[nodiscard]] AlVal xa_air_opt_l_dp_u32_op_p(auto op, auto args, auto valtbl) {
  return al_or(
    al_and(
      al_equal(op, "l.zext"),
      [&]() -> AlVal {
        return al_and(
          al_is_pair(args),
          [&]() -> AlVal {
            return al_and(
              al_is_pair(al_tail(args)),
              [&]() -> AlVal {
                return [&]() -> AlVal {
                  const auto sty = al_str(xa_air_v_op_type(al_nth(int64_t{1}, args), valtbl));
                  return (al_equal(sty, "i32") || al_equal(sty, "i16") || al_equal(sty, "i8") || al_equal(sty, "b1"));
                }();
              }
            );
          }
        );
      }
    ),
    [&]() -> AlVal {
      return al_and(
        al_equal(op, "l.and"),
        [&]() -> AlVal {
          return al_and(
            al_is_pair(args),
            [&]() -> AlVal {
              return al_and(
                al_is_pair(al_tail(args)),
                [&]() -> AlVal {
                  return [&]() -> AlVal {
                    const auto b = al_nth(int64_t{1}, args);
                    return (al_eq(xa_air_v_op_tag(b), al_sym("imm-i")) &&
                      al_is_int(xa_air_v_op_arg1(b)) &&
                      (!al_is_f64(xa_air_v_op_arg1(b))) &&
                      (xa_air_v_op_arg1(b) >= int64_t{0}) &&
                      (xa_air_v_op_arg1(b) <= int64_t{4294967295LL}));
                  }();
                }
              );
            }
          );
        }
      );
    }
  );
}

/// Empty 8-slot dom-prop state `#(lsubst ubnd zext32 add1 ptr-m add-m cmp-m srng)`.
// local
[[nodiscard]] AlVal xa_air_opt_l_dp_empty_st() {
  return std::vector<AlVal>{
    AlMap{},
    AlMap{},
    AlMap{},
    AlMap{},
    AlMap{},
    AlMap{},
    AlMap{},
    AlMap{},
  };
}

/// True when no instruction in `insts[i..n)` can trigger GC or a safepoint (allows preserving `ptr-m` across `idom`).
// local
[[nodiscard]] AlVal xa_air_opt_l_dp_blk_nogc_p(std::vector<AlVal> insts, int64_t i, int64_t n) {
  if (i >= n) {
    return true;
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto attrs = xa_air_inst_attrs(ins);
    if (al_truthy(xa_air_opt_l_dp_noncall_nogc_p(op, attrs)) ||
      al_truthy(xa_air_opt_l_dp_nogc_call_p(op, attrs))) {
      return xa_air_opt_l_dp_blk_nogc_p(insts, al_fx_add(i, int64_t{1}), n);
    } else {
      return nullptr;
    }
  }
}

/// True when every block in `blocks[b..nb)` is completely GC-free (no safepoints, allocs, or GC calls).
// local
[[nodiscard]] AlVal xa_air_opt_l_dp_fn_nogc_p(std::vector<AlVal> blocks, int64_t b, int64_t nb) {
  if (b >= nb) {
    return true;
  } else {
    const auto insts = xa_air_blk_insts(al_vec_ref(blocks, b));
    if (al_truthy(xa_air_opt_l_dp_blk_nogc_p(insts, int64_t{0}, al_len(insts)))) {
      return xa_air_opt_l_dp_fn_nogc_p(blocks, al_fx_add(b, int64_t{1}), nb);
    } else {
      return nullptr;
    }
  }
}

/// Strips mutable CSE maps from `st`; keeps pure `ptr-m`/`add-m` across `idom`/loops only in GC-free `no-tc` functions.
// local
[[nodiscard]] AlVal xa_air_opt_l_dp_pure_st(auto st, auto nogc_notc_p) {
  return std::vector<AlVal>{
    al_at_c<0>(st),
    al_at_c<1>(st),
    al_at_c<2>(st),
    al_at_c<3>(st),
    al_if(al_truthy(nogc_notc_p), [&]() { return al_at_c<4>(st); }, [&]() { return AlMap{}; }),
    al_if(al_truthy(nogc_notc_p), [&]() { return al_at_c<5>(st); }, [&]() { return AlMap{}; }),
    al_at_c<6>(st),
    al_at_c<7>(st),
  };
}

/// True when `opnd` is an `i64` SSA variable or signed 64-bit integer immediate.
[[nodiscard]] AlVal xa_air_opt_l_dp_i64_op_p(auto opnd, auto valtbl) {
  const auto tg = xa_air_v_op_tag(opnd);
  if (al_eq(tg, al_sym("imm-i"))) {
    return xa_air_opt_kb_word_p(xa_air_v_op_arg1(opnd));
  } else if (al_eq(tg, al_sym("var"))) {
    return xa_air_v_type_is_p(xa_air_v_val_type(xa_air_v_op_arg1(opnd), valtbl), "i64");
  } else {
    return nullptr;
  }
}

/// Signed interval `(lo . hi)` (nil = unbounded) for an `i64` operand under `srng`, else nil.
[[nodiscard]] AlVal xa_air_opt_l_dp_op_srng(auto opnd, auto srng) {
  const auto tg = xa_air_v_op_tag(opnd);
  if (al_eq(tg, al_sym("imm-i"))) {
    const auto k = xa_air_v_op_arg1(opnd);
    if (al_truthy(xa_air_opt_kb_word_p(k))) {
      return al_cons(k, k);
    } else {
      return nullptr;
    }
  } else if (al_eq(tg, al_sym("var"))) {
    return al_get(srng, xa_air_v_op_arg1(opnd));
  } else {
    return nullptr;
  }
}

/// Intersects `[nlo, nhi]` into `srng[vn]` (ignoring contradictory intervals where `lo > hi`).
[[nodiscard]] AlVal xa_air_opt_l_dp_srng_tighten(auto srng, auto vn, auto nlo, auto nhi) {
  if (al_is_null(nlo) && al_is_null(nhi)) {
    return srng;
  } else {
    const auto old = al_get(srng, vn);
    const auto olo = al_if(al_is_null(old), [&]() { return nullptr; }, [&]() { return al_head(old); });
    const auto ohi = al_if(al_is_null(old), [&]() { return nullptr; }, [&]() { return al_tail(old); });
    const auto lo = [&]() -> AlVal {
      if (al_is_null(olo)) {
        return nlo;
      } else if (al_is_null(nlo)) {
        return olo;
      } else if (nlo > olo) {
        return nlo;
      } else {
        return olo;
      }
    }();
    const auto hi = [&]() -> AlVal {
      if (al_is_null(ohi)) {
        return nhi;
      } else if (al_is_null(nhi)) {
        return ohi;
      } else if (nhi < ohi) {
        return nhi;
      } else {
        return ohi;
      }
    }();
    if ((!al_is_null(lo)) && (!al_is_null(hi)) && (lo > hi)) {
      return srng;
    } else {
      return al_put(srng, vn, al_cons(lo, hi));
    }
  }
}

/// Wrapping-safe signed interval shift by constant `delta` (`var + delta` on 64-bit signed i64).
/// Pre-checks operand bounds before adding so intermediate sums never exceed signed 64-bit range.
// local
[[nodiscard]] AlVal xa_air_opt_l_dp_srng_shift(auto old, auto delta) {
  if (al_is_null(old) || (!al_truthy(xa_air_opt_kb_word_p(delta)))) {
    return nullptr;
  } else {
    const auto olo = al_head(old);
    const auto ohi = al_tail(old);
    if (((!al_is_null(olo)) && (!al_truthy(xa_air_opt_kb_word_p(olo)))) ||
      ((!al_is_null(ohi)) && (!al_truthy(xa_air_opt_kb_word_p(ohi)))) ||
      ((!al_is_null(olo)) && (!al_is_null(ohi)) && (olo > ohi))) {
      return nullptr;
    } else if (delta == int64_t{0}) {
      return old;
    } else if (delta < int64_t{0}) {
      if ((!al_is_null(olo)) && (olo >= (int64_t{-9223372036854775807LL-1} - delta))) {
        const auto lo = (olo + delta);
        const auto hi = al_if(al_is_null(ohi), [&]() { return (int64_t{9223372036854775807LL} + delta); }, [&]() { return (ohi + delta); });
        if (lo <= hi) {
          return al_cons(lo, hi);
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    } else {
      if ((!al_is_null(ohi)) && (ohi <= (int64_t{9223372036854775807LL} - delta))) {
        const auto lo = al_if(al_is_null(olo), [&]() { return (int64_t{-9223372036854775807LL-1} + delta); }, [&]() { return (olo + delta); });
        const auto hi = (ohi + delta);
        if (lo <= hi) {
          return al_cons(lo, hi);
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    }
  }
}

/// Updates `srng` for one `i64`-producing instruction (`l.add`/`l.sub`/`l.and`/`l.zext`/`l.shl`/`l.shr`/`l.ctz`/`l.clz`/`l.popcnt`).
[[nodiscard]] AlVal xa_air_opt_l_dp_srng_inst(auto d0, auto op, auto args, auto valtbl, auto srng) {
  const auto c2 = [&]() -> AlVal {
    if ((al_len(op) >= int64_t{5}) &&
      (al_at_c<0>(op) == int64_t{108}) &&
      (al_at_c<1>(op) == int64_t{46})) {
      return al_at_c<2>(op);
    } else {
      return int64_t{0};
    }
  }();
  if (!((c2 == int64_t{97}) ||
    (c2 == int64_t{115}) ||
    (c2 == int64_t{122}) ||
    (c2 == int64_t{99}) ||
    (c2 == int64_t{112}) ||
    (c2 == int64_t{110}) ||
    (c2 == int64_t{118}))) {
    return srng;
  } else if (al_equal(op, "l.val.bits")) {
    if (al_is_pair(args) && al_eq(xa_air_v_op_tag(al_head(args)), al_sym("var"))) {
      const auto vn = xa_air_v_op_arg1(al_head(args));
      const auto fs = xa_air_v_val_facts(vn, valtbl);
      const auto rg = al_if(al_truthy(xa_air_v_has_fact_p(fs, "fix")), [&]() { return xa_air_opt_kb_param_rng(fs); }, [&]() { return nullptr; });
      if ((!al_is_null(rg)) &&
        ((al_head(rg) * int64_t{8}) >= int64_t{-9223372036854775807LL-1}) &&
        ((al_tail(rg) * int64_t{8}) <= int64_t{9223372036854775807LL})) {
        return al_put(srng, d0, al_cons((al_head(rg) * int64_t{8}), (al_tail(rg) * int64_t{8})));
      } else {
        return srng;
      }
    } else {
      return srng;
    }
  } else if (al_equal(op, "l.ctz") || al_equal(op, "l.clz") || al_equal(op, "l.popcnt")) {
    return al_put(srng, d0, al_cons(int64_t{0}, int64_t{64}));
  } else if (al_equal(op, "l.neg") && al_is_pair(args)) {
    const auto old = xa_air_opt_l_dp_op_srng(al_head(args), srng);
    if ((!al_is_null(old)) &&
      (!al_is_null(al_head(old))) &&
      (!al_is_null(al_tail(old))) &&
      (al_head(old) > int64_t{-9223372036854775807LL-1})) {
      return al_put(srng, d0, al_cons((int64_t{0} - al_tail(old)), (int64_t{0} - al_head(old))));
    } else {
      return srng;
    }
  } else if (!(al_is_pair(args) && al_is_pair(al_tail(args)))) {
    return srng;
  } else if (al_equal(op, "l.add") || al_equal(op, "l.sub")) {
    const auto a = al_head(args);
    const auto b = al_nth(int64_t{1}, args);
    const auto sub_p = al_equal(op, "l.sub");
    const auto ta = xa_air_v_op_tag(a);
    const auto tb = xa_air_v_op_tag(b);
    if (al_eq(ta, al_sym("imm-i")) &&
      al_eq(tb, al_sym("imm-i")) &&
      al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(a))) &&
      al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(b)))) {
      const auto v = xa_air_opt_kb_wrap(al_if(al_truthy(sub_p), [&]() { return (xa_air_v_op_arg1(a) - xa_air_v_op_arg1(b)); }, [&]() { return (xa_air_v_op_arg1(a) + xa_air_v_op_arg1(b)); }));
      return al_put(srng, d0, al_cons(v, v));
    } else if (al_eq(ta, al_sym("var")) &&
      al_eq(tb, al_sym("imm-i")) &&
      al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(b)))) {
      const auto k = xa_air_v_op_arg1(b);
      const auto r = [&]() -> AlVal {
        if (al_truthy(sub_p) && (k == int64_t{-9223372036854775807LL-1})) {
          return nullptr;
        } else {
          return xa_air_opt_l_dp_srng_shift(
            al_get(srng, xa_air_v_op_arg1(a)),
            al_if(al_truthy(sub_p), [&]() { return (int64_t{0} - k); }, [&]() { return k; })
          );
        }
      }();
      if (al_is_null(r)) {
        return srng;
      } else {
        return al_put(srng, d0, r);
      }
    } else if ((!al_truthy(sub_p)) &&
      al_eq(tb, al_sym("var")) &&
      al_eq(ta, al_sym("imm-i")) &&
      al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(a)))) {
      const auto r = xa_air_opt_l_dp_srng_shift(al_get(srng, xa_air_v_op_arg1(b)), xa_air_v_op_arg1(a));
      if (al_is_null(r)) {
        return srng;
      } else {
        return al_put(srng, d0, r);
      }
    } else if (al_eq(ta, al_sym("var")) && al_eq(tb, al_sym("var"))) {
      const auto r = xa_air_opt_l_dp_srng_binop(
        sub_p,
        al_get(srng, xa_air_v_op_arg1(a)),
        al_get(srng, xa_air_v_op_arg1(b))
      );
      if (al_is_null(r)) {
        return srng;
      } else {
        return al_put(srng, d0, r);
      }
    } else {
      return srng;
    }
  } else if (al_equal(op, "l.and")) {
    const auto a = al_head(args);
    const auto b = al_nth(int64_t{1}, args);
    const auto k = [&]() -> AlVal {
      if (al_eq(xa_air_v_op_tag(b), al_sym("imm-i")) &&
        al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(b))) &&
        (xa_air_v_op_arg1(b) >= int64_t{0})) {
        return xa_air_v_op_arg1(b);
      } else if (al_eq(xa_air_v_op_tag(a), al_sym("imm-i")) &&
        al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(a))) &&
        (xa_air_v_op_arg1(a) >= int64_t{0})) {
        return xa_air_v_op_arg1(a);
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(k)) {
      return srng;
    } else {
      return al_put(srng, d0, al_cons(int64_t{0}, k));
    }
  } else if (al_equal(op, "l.zext")) {
    const auto w = xa_air_opt_kb_width(xa_air_v_op_type(al_nth(int64_t{1}, args), valtbl));
    if (w > int64_t{0}) {
      return al_put(srng, d0, al_cons(int64_t{0}, (xa_air_opt_kb_pow2(w) - int64_t{1})));
    } else {
      return srng;
    }
  } else if (al_equal(op, "l.sext")) {
    const auto w = xa_air_opt_kb_width(xa_air_v_op_type(al_nth(int64_t{1}, args), valtbl));
    if (w > int64_t{0}) {
      const auto h = xa_air_opt_kb_pow2(al_fx_sub(w, int64_t{1}));
      return al_put(srng, d0, al_cons((int64_t{0} - h), (h - int64_t{1})));
    } else {
      return srng;
    }
  } else if (al_equal(op, "l.shl") &&
    al_eq(xa_air_v_op_tag(al_head(args)), al_sym("var")) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, args)), al_sym("imm-i")) &&
    al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(al_nth(int64_t{1}, args))))) {
    const auto k = xa_air_opt_kb_shcount(xa_air_v_op_arg1(al_nth(int64_t{1}, args)));
    const auto old = al_get(srng, xa_air_v_op_arg1(al_head(args)));
    if ((!al_is_null(old)) &&
      (!al_is_null(al_head(old))) &&
      (!al_is_null(al_tail(old))) &&
      (k <= int64_t{62})) {
      const auto p2 = xa_air_opt_kb_pow2(k);
      const auto lo = (al_head(old) * p2);
      const auto hi = (al_tail(old) * p2);
      if ((lo >= int64_t{-9223372036854775807LL-1}) && (hi <= int64_t{9223372036854775807LL})) {
        return al_put(srng, d0, al_cons(lo, hi));
      } else {
        return srng;
      }
    } else {
      return srng;
    }
  } else if (al_equal(op, "l.sar") &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, args)), al_sym("imm-i")) &&
    al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(al_nth(int64_t{1}, args))))) {
    const auto k = xa_air_opt_kb_shcount(xa_air_v_op_arg1(al_nth(int64_t{1}, args)));
    const auto old = xa_air_opt_l_dp_op_srng(al_head(args), srng);
    const auto lo0 = al_if(((!al_is_null(old)) && (!al_is_null(al_head(old)))), [&]() { return al_head(old); }, [&]() { return int64_t{-9223372036854775807LL-1}; });
    const auto hi0 = al_if(((!al_is_null(old)) && (!al_is_null(al_tail(old)))), [&]() { return al_tail(old); }, [&]() { return int64_t{9223372036854775807LL}; });
    return al_put(srng, d0, al_cons(xa_air_dp_sar_exact(lo0, k), xa_air_dp_sar_exact(hi0, k)));
  } else if (al_equal(op, "l.shr") &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, args)), al_sym("imm-i")) &&
    al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(al_nth(int64_t{1}, args))))) {
    const auto k = xa_air_opt_kb_shcount(xa_air_v_op_arg1(al_nth(int64_t{1}, args)));
    if (k >= int64_t{1}) {
      const auto old = xa_air_opt_l_dp_op_srng(al_head(args), srng);
      const auto nn = ((!al_is_null(old)) && (!al_is_null(al_head(old))) && (al_head(old) >= int64_t{0}));
      const auto nlo = al_if(al_truthy(nn), [&]() { return xa_air_opt_kb_shr(al_head(old), k); }, [&]() { return int64_t{0}; });
      const auto nhi = al_if((al_truthy(nn) && (!al_is_null(al_tail(old)))), [&]() { return xa_air_opt_kb_shr(al_tail(old), k); }, [&]() { return (xa_air_opt_kb_pow2(al_fx_sub(int64_t{64}, k)) - int64_t{1}); });
      return al_put(srng, d0, al_cons(nlo, nhi));
    } else {
      return srng;
    }
  } else {
    return srng;
  }
}

/// Evaluates an `i64` comparison `op` on intervals `ra`/`rb`; returns `'true`, `'false`, or nil.
[[nodiscard]] AlVal xa_air_opt_l_dp_eval_srng_cmp(auto op, auto a, auto b, auto srng) {
  const auto ra = xa_air_opt_l_dp_op_srng(a, srng);
  const auto rb = xa_air_opt_l_dp_op_srng(b, srng);
  if (al_is_null(ra) && al_is_null(rb)) {
    return nullptr;
  } else {
    const auto alo = al_if(al_is_null(ra), [&]() { return nullptr; }, [&]() { return al_head(ra); });
    const auto ahi = al_if(al_is_null(ra), [&]() { return nullptr; }, [&]() { return al_tail(ra); });
    const auto blo = al_if(al_is_null(rb), [&]() { return nullptr; }, [&]() { return al_head(rb); });
    const auto bhi = al_if(al_is_null(rb), [&]() { return nullptr; }, [&]() { return al_tail(rb); });
    const auto nn = ((!al_is_null(alo)) && (alo >= int64_t{0}) && (!al_is_null(blo)) && (blo >= int64_t{0}));
    const auto sop = [&]() -> AlVal {
      if (al_truthy(nn) && al_equal(op, "l.ult")) {
        return "l.lt";
      } else if (al_truthy(nn) && al_equal(op, "l.ule")) {
        return "l.le";
      } else if (al_truthy(nn) && al_equal(op, "l.ugt")) {
        return "l.gt";
      } else if (al_truthy(nn) && al_equal(op, "l.uge")) {
        return "l.ge";
      } else {
        return op;
      }
    }();
    if (al_equal(sop, "l.lt")) {
      if ((!al_is_null(ahi)) && (!al_is_null(blo)) && (ahi < blo)) {
        return al_sym("true");
      } else if ((!al_is_null(alo)) && (!al_is_null(bhi)) && (alo >= bhi)) {
        return al_sym("false");
      } else {
        return nullptr;
      }
    } else if (al_equal(sop, "l.le")) {
      if ((!al_is_null(ahi)) && (!al_is_null(blo)) && (ahi <= blo)) {
        return al_sym("true");
      } else if ((!al_is_null(alo)) && (!al_is_null(bhi)) && (alo > bhi)) {
        return al_sym("false");
      } else {
        return nullptr;
      }
    } else if (al_equal(sop, "l.gt")) {
      if ((!al_is_null(alo)) && (!al_is_null(bhi)) && (alo > bhi)) {
        return al_sym("true");
      } else if ((!al_is_null(ahi)) && (!al_is_null(blo)) && (ahi <= blo)) {
        return al_sym("false");
      } else {
        return nullptr;
      }
    } else if (al_equal(sop, "l.ge")) {
      if ((!al_is_null(alo)) && (!al_is_null(bhi)) && (alo >= bhi)) {
        return al_sym("true");
      } else if ((!al_is_null(ahi)) && (!al_is_null(blo)) && (ahi < blo)) {
        return al_sym("false");
      } else {
        return nullptr;
      }
    } else if (al_equal(sop, "l.eq") || al_equal(sop, "l.ne")) {
      const auto eqp = al_equal(sop, "l.eq");
      if ((!al_is_null(alo)) &&
        (!al_is_null(ahi)) &&
        (!al_is_null(blo)) &&
        (!al_is_null(bhi)) &&
        (alo == ahi) &&
        (blo == bhi) &&
        (alo == blo)) {
        if (al_truthy(eqp)) {
          return al_sym("true");
        } else {
          return al_sym("false");
        }
      } else if (((!al_is_null(ahi)) && (!al_is_null(blo)) && (ahi < blo)) ||
        ((!al_is_null(bhi)) && (!al_is_null(alo)) && (bhi < alo))) {
        if (al_truthy(eqp)) {
          return al_sym("false");
        } else {
          return al_sym("true");
        }
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// Logical negation of a comparison opcode string for false-edge refinement.
// local
[[nodiscard]] AlVal xa_air_opt_l_dp_neg_cmp(auto op) {
  if (al_equal(op, "l.lt")) {
    return "l.ge";
  } else if (al_equal(op, "l.ge")) {
    return "l.lt";
  } else if (al_equal(op, "l.le")) {
    return "l.gt";
  } else if (al_equal(op, "l.gt")) {
    return "l.le";
  } else if (al_equal(op, "l.ult")) {
    return "l.uge";
  } else if (al_equal(op, "l.uge")) {
    return "l.ult";
  } else if (al_equal(op, "l.ule")) {
    return "l.ugt";
  } else if (al_equal(op, "l.ugt")) {
    return "l.ule";
  } else if (al_equal(op, "l.eq")) {
    return "l.ne";
  } else if (al_equal(op, "l.ne")) {
    return "l.eq";
  } else {
    return "";
  }
}

/// Refines `srng` from an `i64` comparison `(op a b)` holding with polarity `pol`.
[[nodiscard]] AlVal xa_air_opt_l_dp_srng_edge(auto cinfo, auto pol, auto valtbl, auto srng) {
  const auto op0 = al_head(cinfo);
  const auto op = al_if(al_truthy(pol), [&]() { return op0; }, [&]() { return xa_air_opt_l_dp_neg_cmp(op0); });
  const auto a = al_nth(int64_t{1}, cinfo);
  const auto b = al_nth(int64_t{2}, cinfo);
  if (!(al_truthy(xa_air_opt_l_dp_i64_op_p(a, valtbl)) &&
    al_truthy(xa_air_opt_l_dp_i64_op_p(b, valtbl)))) {
    return srng;
  } else {
    const auto ra = xa_air_opt_l_dp_op_srng(a, srng);
    const auto rb = xa_air_opt_l_dp_op_srng(b, srng);
    const auto av = [&]() -> AlVal {
      if (al_eq(xa_air_v_op_tag(a), al_sym("var")) &&
        al_truthy(xa_air_opt_l_dp_plain_i64_p(xa_air_v_op_arg1(a), valtbl))) {
        return xa_air_v_op_arg1(a);
      } else {
        return nullptr;
      }
    }();
    const auto bv = [&]() -> AlVal {
      if (al_eq(xa_air_v_op_tag(b), al_sym("var")) &&
        al_truthy(xa_air_opt_l_dp_plain_i64_p(xa_air_v_op_arg1(b), valtbl))) {
        return xa_air_v_op_arg1(b);
      } else {
        return nullptr;
      }
    }();
    const auto alo = al_if(al_is_null(ra), [&]() { return nullptr; }, [&]() { return al_head(ra); });
    const auto ahi = al_if(al_is_null(ra), [&]() { return nullptr; }, [&]() { return al_tail(ra); });
    const auto blo = al_if(al_is_null(rb), [&]() { return nullptr; }, [&]() { return al_head(rb); });
    const auto bhi = al_if(al_is_null(rb), [&]() { return nullptr; }, [&]() { return al_tail(rb); });
    if (al_equal(op, "l.lt")) {
      const auto s1 = al_if((al_truthy(av) && (!al_is_null(bhi)) && (bhi > int64_t{-9223372036854775807LL-1})), [&]() { return xa_air_opt_l_dp_srng_tighten(srng, av, nullptr, (bhi - int64_t{1})); }, [&]() { return srng; });
      if (al_truthy(bv) && (!al_is_null(alo)) && (alo < int64_t{9223372036854775807LL})) {
        return xa_air_opt_l_dp_srng_tighten(s1, bv, (alo + int64_t{1}), nullptr);
      } else {
        return s1;
      }
    } else if (al_equal(op, "l.le")) {
      const auto s1 = al_if((al_truthy(av) && (!al_is_null(bhi))), [&]() { return xa_air_opt_l_dp_srng_tighten(srng, av, nullptr, bhi); }, [&]() { return srng; });
      if (al_truthy(bv) && (!al_is_null(alo))) {
        return xa_air_opt_l_dp_srng_tighten(s1, bv, alo, nullptr);
      } else {
        return s1;
      }
    } else if (al_equal(op, "l.gt")) {
      return xa_air_opt_l_dp_srng_edge(al_list("l.lt", b, a), true, valtbl, srng);
    } else if (al_equal(op, "l.ge")) {
      return xa_air_opt_l_dp_srng_edge(al_list("l.le", b, a), true, valtbl, srng);
    } else if (al_equal(op, "l.ult")) {
      const auto s1 = [&]() -> AlVal {
        if (al_truthy(av) &&
          (!al_is_null(blo)) &&
          (blo >= int64_t{0}) &&
          (!al_is_null(bhi)) &&
          (bhi >= int64_t{1}) &&
          (bhi <= int64_t{9223372036854775807LL})) {
          return xa_air_opt_l_dp_srng_tighten(srng, av, int64_t{0}, (bhi - int64_t{1}));
        } else {
          return srng;
        }
      }();
      if (al_truthy(bv) &&
        (!al_is_null(alo)) &&
        (alo >= int64_t{0}) &&
        (!al_is_null(blo)) &&
        (blo >= int64_t{0}) &&
        (alo < int64_t{9223372036854775807LL})) {
        return xa_air_opt_l_dp_srng_tighten(s1, bv, (alo + int64_t{1}), nullptr);
      } else {
        return s1;
      }
    } else if (al_equal(op, "l.ule")) {
      const auto s1 = [&]() -> AlVal {
        if (al_truthy(av) &&
          (!al_is_null(blo)) &&
          (blo >= int64_t{0}) &&
          (!al_is_null(bhi)) &&
          (bhi >= int64_t{0}) &&
          (bhi <= int64_t{9223372036854775807LL})) {
          return xa_air_opt_l_dp_srng_tighten(srng, av, int64_t{0}, bhi);
        } else {
          return srng;
        }
      }();
      if (al_truthy(bv) &&
        (!al_is_null(alo)) &&
        (alo >= int64_t{0}) &&
        (!al_is_null(blo)) &&
        (blo >= int64_t{0})) {
        return xa_air_opt_l_dp_srng_tighten(s1, bv, alo, nullptr);
      } else {
        return s1;
      }
    } else if (al_equal(op, "l.ugt")) {
      const auto s1 = [&]() -> AlVal {
        if (al_truthy(bv) &&
          (!al_is_null(alo)) &&
          (alo >= int64_t{0}) &&
          (!al_is_null(ahi)) &&
          (ahi >= int64_t{1}) &&
          (ahi <= int64_t{9223372036854775807LL})) {
          return xa_air_opt_l_dp_srng_tighten(srng, bv, int64_t{0}, (ahi - int64_t{1}));
        } else {
          return srng;
        }
      }();
      if (al_truthy(av) &&
        (!al_is_null(alo)) &&
        (alo >= int64_t{0}) &&
        (!al_is_null(blo)) &&
        (blo >= int64_t{0}) &&
        (blo < int64_t{9223372036854775807LL})) {
        return xa_air_opt_l_dp_srng_tighten(s1, av, (blo + int64_t{1}), nullptr);
      } else {
        return s1;
      }
    } else if (al_equal(op, "l.uge")) {
      const auto s1 = [&]() -> AlVal {
        if (al_truthy(bv) &&
          (!al_is_null(alo)) &&
          (alo >= int64_t{0}) &&
          (!al_is_null(ahi)) &&
          (ahi >= int64_t{0}) &&
          (ahi <= int64_t{9223372036854775807LL})) {
          return xa_air_opt_l_dp_srng_tighten(srng, bv, int64_t{0}, ahi);
        } else {
          return srng;
        }
      }();
      if (al_truthy(av) &&
        (!al_is_null(alo)) &&
        (alo >= int64_t{0}) &&
        (!al_is_null(blo)) &&
        (blo >= int64_t{0})) {
        return xa_air_opt_l_dp_srng_tighten(s1, av, blo, nullptr);
      } else {
        return s1;
      }
    } else if (al_equal(op, "l.eq")) {
      const auto s1 = al_if((al_truthy(av) && (!al_is_null(rb))), [&]() { return xa_air_opt_l_dp_srng_tighten(srng, av, blo, bhi); }, [&]() { return srng; });
      if (al_truthy(bv) && (!al_is_null(ra))) {
        return xa_air_opt_l_dp_srng_tighten(s1, bv, alo, ahi);
      } else {
        return s1;
      }
    } else {
      return srng;
    }
  }
}

/// Key for pure `l.add`/`l.sub` of an `i64` var and an integer immediate, normalized to `delta:var`.
// local
[[nodiscard]] AlVal xa_air_opt_l_dp_sub_key(auto args) {
  if (al_is_pair(args) &&
    al_is_pair(al_tail(args)) &&
    al_eq(xa_air_v_op_tag(al_head(args)), al_sym("var")) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, args)), al_sym("imm-i"))) {
    const auto k = xa_air_v_op_arg1(al_nth(int64_t{1}, args));
    if (al_truthy(xa_air_opt_kb_word_p(k)) && (k > int64_t{-9223372036854775807LL-1})) {
      return al_cat(al_str((int64_t{0} - k)), ":", xa_air_v_op_arg1(al_head(args)));
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// True when every predecessor of `tid` in `ps` is either `from-b` or dominated by `tid` (backedge).
// local
[[nodiscard]] AlVal xa_air_opt_l_dp_all_entry_or_be_p(auto ps, auto from_b, auto tid, auto idom) {
  if (al_is_null(ps)) {
    return true;
  } else if ((al_head(ps) == from_b) || al_truthy(xa_air_v_dom_p(tid, al_head(ps), idom))) {
    return xa_air_opt_l_dp_all_entry_or_be_p(al_tail(ps), from_b, tid, idom);
  } else {
    return nullptr;
  }
}

/// True when `from-b -> tid` is the unique non-backedge entry into natural loop header `tid`.
[[nodiscard]] AlVal xa_air_opt_l_dp_loop_entry_p(auto from_b, auto tid, auto preds_m, auto idom) {
  const auto ps = al_get(preds_m, tid);
  return al_and(
    al_is_pair(ps),
    [&]() -> AlVal {
      return al_and(
        (!(al_truthy(xa_air_v_dom_p(tid, from_b, idom)))),
        [&]() -> AlVal {
          return xa_air_opt_l_dp_all_entry_or_be_p(ps, from_b, tid, idom);
        }
      );
    }
  );
}

/// Walks instructions i..n-1 of one block updating local state `st = #(lsubst ubnd zext32 add1 ptr-m add-m cmp-m srng)`
/// and global CSE map `gsubst`. Returns `(new-insts st1 gsubst1 chg)`.
[[nodiscard]] AlVal xa_air_opt_l_dp_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto st, auto gsubst, auto valtbl, auto no_tc_p, auto blocks, auto acc, auto chg) {
  if (i >= n) {
    return al_list(
      al_if(al_truthy(chg), [&]() { return xa_air_list_to_vec(al_reverse(acc)); }, [&]() { return insts; }),
      st,
      gsubst,
      chg
    );
  } else {
    const auto lsubst = al_at_c<0>(st);
    const auto ubnd = al_at_c<1>(st);
    const auto zext32 = al_at_c<2>(st);
    const auto add1 = al_at_c<3>(st);
    const auto ptr_m = al_at_c<4>(st);
    const auto add_m = al_at_c<5>(st);
    const auto cmp_m = al_at_c<6>(st);
    const auto srng = al_at_c<7>(st);
    const auto orig = al_vec_ref(insts, i);
    const auto ins = xa_air_opt_l_dp_subst_inst(orig, gsubst, lsubst);
    const auto sub_chg = al_or(chg, [&]() -> AlVal { return (!(al_eq(orig, ins))); });
    const auto dsts = xa_air_inst_dsts(ins);
    const auto one = (al_is_pair(dsts) && al_is_null(al_tail(dsts)));
    const auto d0 = al_if(al_truthy(one), [&]() { return xa_air_v_dst_name(al_head(dsts)); }, [&]() { return nullptr; });
    const auto dty0 = al_if(al_truthy(one), [&]() { return xa_air_v_dst_type(al_head(dsts)); }, [&]() { return ""; });
    const auto dty = al_if(al_is_str(dty0), [&]() { return dty0; }, [&]() { return al_str(dty0); });
    const auto op0 = xa_air_inst_op(ins);
    const auto op = al_if(al_is_str(op0), [&]() { return op0; }, [&]() { return al_str(op0); });
    const auto args = xa_air_inst_args(ins);
    const auto attrs = xa_air_inst_attrs(ins);
    const auto facts = xa_air_inst_facts(ins);
    const auto has_ptr = (al_len(ptr_m) > int64_t{0});
    const auto has_add = (al_len(add_m) > int64_t{0});
    const auto keep_ptr = al_if((al_truthy(has_ptr) || al_truthy(has_add)), [&]() { return xa_air_opt_l_dp_noncall_nogc_p(op, attrs); }, [&]() { return true; });
    const auto keep_add = al_or(
      keep_ptr,
      [&]() -> AlVal {
        return al_and(no_tc_p, [&]() -> AlVal { return xa_air_opt_l_dp_nogc_call_p(op, attrs); });
      }
    );
    const auto ptr_m0 = al_if(((!al_truthy(has_ptr)) || al_truthy(keep_ptr)), [&]() { return ptr_m; }, [&]() { return AlMap{}; });
    const auto add_m0 = al_if(((!al_truthy(has_add)) || al_truthy(keep_add)), [&]() { return add_m; }, [&]() { return AlMap{}; });
    const auto srng1 = al_if((al_truthy(one) && al_equal(dty, "i64")), [&]() { return xa_air_opt_l_dp_srng_inst(d0, op, args, valtbl, srng); }, [&]() { return srng; });
    const auto dp_ex = al_if((al_truthy(one) && al_equal(dty, "i64")), [&]() { return xa_air_opt_dp_track_i64(d0, op, args, valtbl, ptr_m0, srng1); }, [&]() { return nullptr; });
    const auto ptr_m1 = al_if(al_is_null(dp_ex), [&]() { return ptr_m0; }, [&]() { return al_head(dp_ex); });
    const auto srng2 = al_if(al_is_null(dp_ex), [&]() { return srng1; }, [&]() { return al_tail(dp_ex); });
    const auto keep_acc = [&]() -> AlVal {
      if (al_truthy(chg)) {
        return al_cons(ins, acc);
      } else if (al_truthy(sub_chg)) {
        return al_cons(ins, xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr));
      } else {
        return nullptr;
      }
    }();
    if (al_truthy(one) &&
      al_equal(op, "l.i64.to.ptr") &&
      al_equal(dty, "ptr") &&
      al_is_null(facts) &&
      al_is_null(attrs) &&
      al_is_pair(args) &&
      al_eq(xa_air_v_op_tag(al_head(args)), al_sym("var"))) {
      const auto pk = al_cat("pfi:", xa_air_v_op_arg1(al_head(args)));
      const auto hit = al_get(ptr_m1, pk);
      if (!al_is_null(hit)) {
        return xa_air_opt_l_dp_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          std::vector<AlVal>{lsubst, ubnd, zext32, add1, ptr_m1, add_m0, cmp_m, srng},
          al_put(gsubst, d0, al_list(al_sym("var"), hit)),
          valtbl,
          no_tc_p,
          blocks,
          al_if(al_truthy(chg), [&]() { return acc; }, [&]() { return xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr); }),
          true
        );
      } else {
        return xa_air_opt_l_dp_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          std::vector<AlVal>{
            lsubst,
            ubnd,
            zext32,
            add1,
            al_put(ptr_m1, pk, d0),
            add_m0,
            cmp_m,
            srng,
          },
          gsubst,
          valtbl,
          no_tc_p,
          blocks,
          keep_acc,
          sub_chg
        );
      }
    } else if (al_truthy(one) &&
      al_equal(op, "l.ptr.add") &&
      al_equal(dty, "ptr") &&
      al_is_null(facts) &&
      al_is_null(attrs)) {
      const auto pk = xa_air_opt_l_dp_ptr_key(args);
      const auto hit = al_if(al_is_null(pk), [&]() { return nullptr; }, [&]() { return al_get(ptr_m1, pk); });
      if (!al_is_null(hit)) {
        return xa_air_opt_l_dp_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          std::vector<AlVal>{lsubst, ubnd, zext32, add1, ptr_m1, add_m0, cmp_m, srng},
          al_put(gsubst, d0, al_list(al_sym("var"), hit)),
          valtbl,
          no_tc_p,
          blocks,
          al_if(al_truthy(chg), [&]() { return acc; }, [&]() { return xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr); }),
          true
        );
      } else {
        return xa_air_opt_l_dp_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          std::vector<AlVal>{
            lsubst,
            ubnd,
            zext32,
            add1,
            al_if(al_is_null(pk), [&]() { return ptr_m1; }, [&]() { return al_put(ptr_m1, pk, d0); }),
            add_m0,
            cmp_m,
            srng,
          },
          gsubst,
          valtbl,
          no_tc_p,
          blocks,
          keep_acc,
          sub_chg
        );
      }
    } else if (al_truthy(one) &&
      (al_equal(op, "l.add") || al_equal(op, "l.sub")) &&
      al_equal(dty, "i64") &&
      al_is_null(facts) &&
      al_is_null(attrs)) {
      const auto ak = al_if(al_equal(op, "l.add"), [&]() { return xa_air_opt_l_dp_add_key(args); }, [&]() { return xa_air_opt_l_dp_sub_key(args); });
      const auto hit = al_if(al_is_null(ak), [&]() { return nullptr; }, [&]() { return al_get(add_m0, ak); });
      if (!al_is_null(hit)) {
        return xa_air_opt_l_dp_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          std::vector<AlVal>{lsubst, ubnd, zext32, add1, ptr_m1, add_m0, cmp_m, srng2},
          al_put(gsubst, d0, al_list(al_sym("var"), hit)),
          valtbl,
          no_tc_p,
          blocks,
          al_if(al_truthy(chg), [&]() { return acc; }, [&]() { return xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr); }),
          true
        );
      } else {
        const auto am = al_if(al_equal(op, "l.add"), [&]() { return xa_air_opt_l_dp_add_meta(d0, args, ubnd, zext32, add1); }, [&]() { return al_cons(ubnd, add1); });
        return xa_air_opt_l_dp_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          std::vector<AlVal>{
            lsubst,
            al_head(am),
            zext32,
            al_tail(am),
            ptr_m1,
            al_if(al_is_null(ak), [&]() { return add_m0; }, [&]() { return al_put(add_m0, ak, d0); }),
            cmp_m,
            srng2,
          },
          gsubst,
          valtbl,
          no_tc_p,
          blocks,
          keep_acc,
          sub_chg
        );
      }
    } else if (al_truthy(one) &&
      al_equal(dty, "i64") &&
      al_truthy(xa_air_opt_l_dp_u32_op_p(op, args, valtbl))) {
      return xa_air_opt_l_dp_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        std::vector<AlVal>{
          lsubst,
          ubnd,
          al_put(zext32, d0, true),
          add1,
          ptr_m1,
          add_m0,
          cmp_m,
          srng2,
        },
        gsubst,
        valtbl,
        no_tc_p,
        blocks,
        keep_acc,
        sub_chg
      );
    } else if (al_truthy(one) && al_equal(dty, "b1") && al_is_pair(args) && al_is_pair(al_tail(args))) {
      const auto a0 = al_head(args);
      const auto a1 = al_nth(int64_t{1}, args);
      const auto ub_hit = al_and(
        (al_len(ubnd) > int64_t{0}),
        [&]() -> AlVal {
          return al_and(
            (al_equal(op, "l.ugt") || al_equal(op, "l.ule")),
            [&]() -> AlVal {
              return al_and(
                al_eq(xa_air_v_op_tag(a0), al_sym("var")),
                [&]() -> AlVal {
                  return al_and(
                    al_eq(xa_air_v_op_tag(a1), al_sym("imm-i")),
                    [&]() -> AlVal {
                      return [&]() -> AlVal {
                        const auto u = al_get(ubnd, xa_air_v_op_arg1(a0));
                        const auto m = xa_air_v_op_arg1(a1);
                        return ((!al_is_null(u)) && al_is_int(m) && (!al_is_f64(m)) && (m >= u));
                      }();
                    }
                  );
                }
              );
            }
          );
        }
      );
      const auto i64_cmp = al_and(
        (!al_truthy(ub_hit)),
        [&]() -> AlVal {
          return al_and(
            al_is_null(attrs),
            [&]() -> AlVal {
              return al_and(
                xa_air_opt_l_cmp_op_p(op),
                [&]() -> AlVal {
                  return al_and(
                    xa_air_opt_l_dp_i64_op_p(a0, valtbl),
                    [&]() -> AlVal {
                      return xa_air_opt_l_dp_i64_op_p(a1, valtbl);
                    }
                  );
                }
              );
            }
          );
        }
      );
      const auto sev0 = [&]() -> AlVal {
        if (al_truthy(i64_cmp) &&
          ((al_len(srng) > int64_t{0}) ||
            (al_eq(xa_air_v_op_tag(a0), al_sym("imm-i")) && al_eq(xa_air_v_op_tag(a1), al_sym("imm-i"))))) {
          return xa_air_opt_l_dp_eval_srng_cmp(op, a0, a1, srng);
        } else {
          return nullptr;
        }
      }();
      const auto sev = [&]() -> AlVal {
        if (al_is_null(sev0) &&
          al_truthy(i64_cmp) &&
          al_equal(op, "l.ult") &&
          (al_len(srng) > int64_t{0}) &&
          al_truthy(xa_air_dp_ult_nonneg_add_p(a0, a1, srng, blocks, valtbl))) {
          return al_sym("false");
        } else {
          return sev0;
        }
      }();
      const auto shl3_rw = al_if((al_truthy(ub_hit) || (!al_is_null(sev))), [&]() { return nullptr; }, [&]() { return xa_air_opt_dp_cmp_shl3(op, a0, a1, attrs, ptr_m1, blocks); });
      if (al_truthy(ub_hit)) {
        const auto truth = al_equal(op, "l.ule");
        const auto nins = xa_air_opt_l_b1_fold_inst(dsts, xa_air_inst_src(ins), attrs, truth);
        return xa_air_opt_l_dp_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          std::vector<AlVal>{
            lsubst,
            ubnd,
            zext32,
            add1,
            ptr_m1,
            add_m0,
            al_put(cmp_m, d0, al_cons(al_sym("const"), truth)),
            srng,
          },
          gsubst,
          valtbl,
          no_tc_p,
          blocks,
          al_cons(nins, al_if(al_truthy(chg), [&]() { return acc; }, [&]() { return xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr); })),
          true
        );
      } else if (!al_is_null(sev)) {
        const auto truth = al_eq(sev, al_sym("true"));
        const auto nins = xa_air_opt_l_b1_fold_inst(dsts, xa_air_inst_src(ins), attrs, truth);
        return xa_air_opt_l_dp_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          std::vector<AlVal>{
            lsubst,
            ubnd,
            zext32,
            add1,
            ptr_m1,
            add_m0,
            al_put(cmp_m, d0, al_cons(al_sym("const"), truth)),
            srng,
          },
          gsubst,
          valtbl,
          no_tc_p,
          blocks,
          al_cons(nins, al_if(al_truthy(chg), [&]() { return acc; }, [&]() { return xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr); })),
          true
        );
      } else if (!al_is_null(shl3_rw)) {
        const auto nins = xa_air_mk_inst(
          dsts,
          al_nth(int64_t{0}, shl3_rw),
          al_list(al_nth(int64_t{1}, shl3_rw), al_nth(int64_t{2}, shl3_rw)),
          facts,
          xa_air_inst_src(ins),
          nullptr
        );
        return xa_air_opt_l_dp_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          std::vector<AlVal>{
            lsubst,
            ubnd,
            zext32,
            add1,
            ptr_m1,
            add_m0,
            al_put(cmp_m, d0, shl3_rw),
            srng,
          },
          gsubst,
          valtbl,
          no_tc_p,
          blocks,
          al_cons(nins, al_if(al_truthy(chg), [&]() { return acc; }, [&]() { return xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr); })),
          true
        );
      } else if ((al_len(add1) > int64_t{0}) &&
        (al_equal(op, "l.ge") || al_equal(op, "l.lt")) &&
        al_is_null(attrs) &&
        al_eq(xa_air_v_op_tag(a1), al_sym("var")) &&
        al_has(add1, xa_air_v_op_arg1(a1))) {
        const auto yv = al_get(add1, xa_air_v_op_arg1(a1));
        const auto nop = (al_equal(op, "l.ge") ? "l.gt" : "l.le");
        const auto nins = xa_air_mk_inst(
          dsts,
          nop,
          al_list(a0, al_list(al_sym("var"), yv)),
          facts,
          xa_air_inst_src(ins),
          attrs
        );
        return xa_air_opt_l_dp_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          std::vector<AlVal>{
            lsubst,
            ubnd,
            zext32,
            add1,
            ptr_m1,
            add_m0,
            al_put(cmp_m, d0, al_list(nop, a0, al_list(al_sym("var"), yv))),
            srng,
          },
          gsubst,
          valtbl,
          no_tc_p,
          blocks,
          al_cons(nins, al_if(al_truthy(chg), [&]() { return acc; }, [&]() { return xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr); })),
          true
        );
      } else if (al_truthy(i64_cmp)) {
        return xa_air_opt_l_dp_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          std::vector<AlVal>{
            lsubst,
            ubnd,
            zext32,
            add1,
            ptr_m1,
            add_m0,
            al_put(cmp_m, d0, al_list(op, a0, a1)),
            srng,
          },
          gsubst,
          valtbl,
          no_tc_p,
          blocks,
          keep_acc,
          sub_chg
        );
      } else {
        const auto st1 = al_if((al_eq(ptr_m1, ptr_m) && al_eq(add_m0, add_m) && al_eq(srng2, srng)), [&]() { return st; }, [&]() { return std::vector<AlVal>{lsubst, ubnd, zext32, add1, ptr_m1, add_m0, cmp_m, srng2}; });
        return xa_air_opt_l_dp_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          st1,
          gsubst,
          valtbl,
          no_tc_p,
          blocks,
          keep_acc,
          sub_chg
        );
      }
    } else {
      const auto st1 = al_if((al_eq(ptr_m1, ptr_m) && al_eq(add_m0, add_m) && al_eq(srng2, srng)), [&]() { return st; }, [&]() { return std::vector<AlVal>{lsubst, ubnd, zext32, add1, ptr_m1, add_m0, cmp_m, srng2}; });
      return xa_air_opt_l_dp_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        st1,
        gsubst,
        valtbl,
        no_tc_p,
        blocks,
        keep_acc,
        sub_chg
      );
    }
  }
}

/// Substitutes `(var from) -> rep` inside one `blk-ref` operand's edge arguments.
[[nodiscard]] AlVal xa_air_opt_l_dp_subst_bref(auto bref, auto from, auto rep) {
  if (al_is_null(from) ||
    (!(al_eq(xa_air_v_op_tag(bref), al_sym("blk-ref")))) ||
    al_is_null(xa_air_v_op_arg2(bref))) {
    return bref;
  } else {
    const auto sm = al_put(AlMap{}, from, rep);
    const auto oargs = xa_air_v_op_arg2(bref);
    const auto nargs = xa_air_opt_subst_ops(oargs, sm, nullptr);
    if (al_equal(nargs, oargs)) {
      return bref;
    } else {
      return al_list(al_sym("blk-ref"), xa_air_v_op_arg1(bref), nargs);
    }
  }
}

/// Records edge-refined state for target `bref` when its target has 1 pred (binding param intervals from edge args),
/// or is a natural loop header whose sole non-backedge pred is `from-b` (seeding proven inductive IV intervals).
[[nodiscard]] AlVal xa_air_opt_l_dp_push_edge(auto from_b, auto bref, auto cfg, auto st, auto in_m) {
  const auto blocks = al_at_c<0>(cfg);
  const auto blkidx = al_at_c<1>(cfg);
  const auto pred_cnt = al_at_c<2>(cfg);
  const auto preds_m = al_at_c<3>(cfg);
  const auto idom = al_at_c<4>(cfg);
  const auto has_hnd = al_at_c<7>(cfg);
  const auto tname = xa_air_v_op_arg1(bref);
  const auto tid = al_get(blkidx, tname);
  const auto pc = al_if(al_is_null(tid), [&]() { return nullptr; }, [&]() { return al_get(pred_cnt, tid); });
  if ((!al_is_null(pc)) && (pc == int64_t{1})) {
    const auto ps = xa_air_blk_params(al_vec_ref(blocks, tid));
    const auto ea = xa_air_v_op_arg2(bref);
    const auto st1 = al_if((al_is_pair(ps) && al_is_pair(ea)), [&]() { return al_vec_set(st, int64_t{7}, xa_air_opt_l_dp_bind_params(ps, ea, al_at_c<7>(st), al_at_c<7>(st))); }, [&]() { return st; });
    return al_put(in_m, tid, st1);
  } else if ((!al_truthy(has_hnd)) &&
    (!al_is_null(tid)) &&
    (tid > int64_t{0}) &&
    (!(al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(al_vec_ref(blocks, tid)), "handler")))) &&
    al_truthy(xa_air_opt_l_dp_loop_entry_p(from_b, tid, preds_m, idom))) {
    const auto pst = xa_air_opt_l_dp_pure_st(st, al_at_c<9>(cfg));
    const auto lsrng = xa_air_opt_l_dp_loop_srng(from_b, tid, cfg, al_at_c<7>(pst), al_at_c<6>(pst));
    return al_put(in_m, tid, al_vec_set(pst, int64_t{7}, lsrng));
  } else {
    return in_m;
  }
}

/// Applies branch predicate facts to `term` (folding constant branches, substituting equalities into edge args,
/// and pushing refined states to single-entry successors). Returns `(nterm in-m1 term-chg)`.
[[nodiscard]] AlVal xa_air_opt_l_dp_term(auto from_b, auto term0, auto st, auto gsubst, auto cfg, auto in_m) {
  if (al_is_null(term0)) {
    return al_list(term0, in_m, nullptr);
  } else {
    const auto lsubst = al_at_c<0>(st);
    const auto srng = al_at_c<7>(st);
    const auto valtbl = al_at_c<5>(cfg);
    const auto rpo_pos = al_at_c<6>(cfg);
    const auto term = xa_air_opt_l_dp_subst_term(term0, gsubst, lsubst);
    const auto op = al_str(xa_air_term_op(term));
    const auto args = xa_air_term_args(term);
    const auto tchg0 = (!(al_eq(term, term0)));
    if (al_equal(op, "jump") &&
      al_is_pair(args) &&
      al_eq(xa_air_v_op_tag(al_head(args)), al_sym("blk-ref"))) {
      return al_list(term, xa_air_opt_l_dp_push_edge(from_b, al_head(args), cfg, st, in_m), tchg0);
    } else if (al_equal(op, "br") &&
      al_is_pair(args) &&
      al_is_pair(al_tail(args)) &&
      al_is_pair(al_tail(al_tail(args))) &&
      al_eq(xa_air_v_op_tag(al_head(args)), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, args)), al_sym("blk-ref")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, args)), al_sym("blk-ref"))) {
      const auto cn = xa_air_v_op_arg1(al_head(args));
      const auto cinfo = al_get(al_at_c<6>(st), cn);
      const auto tref = al_nth(int64_t{1}, args);
      const auto fref = al_nth(int64_t{2}, args);
      const auto tn = xa_air_v_op_arg1(tref);
      const auto fn = xa_air_v_op_arg1(fref);
      if (al_is_pair(cinfo) && al_eq(al_head(cinfo), al_sym("const"))) {
        const auto picked = al_if(al_truthy(al_tail(cinfo)), [&]() { return tref; }, [&]() { return fref; });
        const auto nt = xa_air_mk_term("jump", al_list(picked), xa_air_term_src(term), xa_air_term_attrs(term));
        return al_list(nt, xa_air_opt_l_dp_push_edge(from_b, picked, cfg, st, in_m), true);
      } else if (al_equal(tn, fn)) {
        if (al_equal(xa_air_v_op_arg2(tref), xa_air_v_op_arg2(fref))) {
          const auto nt = xa_air_mk_term("jump", al_list(tref), xa_air_term_src(term), xa_air_term_attrs(term));
          return al_list(nt, xa_air_opt_l_dp_push_edge(from_b, tref, cfg, st, in_m), true);
        } else {
          return al_list(
            term,
            xa_air_opt_l_dp_push_edge(
              from_b,
              al_list(al_sym("blk-ref"), tn, nullptr),
              cfg,
              st,
              in_m
            ),
            tchg0
          );
        }
      } else if (al_is_pair(cinfo) &&
        (al_equal(al_head(cinfo), "l.eq") || al_equal(al_head(cinfo), "l.ne"))) {
        const auto eq_on_true = al_equal(al_head(cinfo), "l.eq");
        const auto ep = xa_air_opt_l_dp_eq_pair(
          al_nth(int64_t{1}, cinfo),
          al_nth(int64_t{2}, cinfo),
          valtbl,
          rpo_pos
        );
        const auto sr_t = xa_air_opt_l_dp_srng_edge(cinfo, true, valtbl, srng);
        const auto sr_f = xa_air_opt_l_dp_srng_edge(cinfo, nullptr, valtbl, srng);
        const auto pm104 = xa_air_opt_dp_sub104_edge(cinfo, al_at_c<4>(st));
        const auto st_t0 = [&]() -> AlVal {
          const auto s0 = al_vec_set(st, int64_t{7}, sr_t);
          if (al_truthy(eq_on_true) && (!(al_eq(pm104, al_at_c<4>(st))))) {
            return al_vec_set(s0, int64_t{4}, pm104);
          } else {
            return s0;
          }
        }();
        const auto st_f0 = [&]() -> AlVal {
          const auto s0 = al_vec_set(st, int64_t{7}, sr_f);
          if ((!al_truthy(eq_on_true)) && (!(al_eq(pm104, al_at_c<4>(st))))) {
            return al_vec_set(s0, int64_t{4}, pm104);
          } else {
            return s0;
          }
        }();
        const auto st_t = al_if((al_truthy(eq_on_true) && (!al_is_null(ep))), [&]() { return al_vec_set(st_t0, int64_t{0}, al_put(lsubst, al_head(ep), al_tail(ep))); }, [&]() { return st_t0; });
        const auto st_f = al_if(((!al_truthy(eq_on_true)) && (!al_is_null(ep))), [&]() { return al_vec_set(st_f0, int64_t{0}, al_put(lsubst, al_head(ep), al_tail(ep))); }, [&]() { return st_f0; });
        const auto ntref = al_if((al_truthy(eq_on_true) && (!al_is_null(ep))), [&]() { return xa_air_opt_l_dp_subst_bref(tref, al_head(ep), al_tail(ep)); }, [&]() { return tref; });
        const auto nfref = al_if(((!al_truthy(eq_on_true)) && (!al_is_null(ep))), [&]() { return xa_air_opt_l_dp_subst_bref(fref, al_head(ep), al_tail(ep)); }, [&]() { return fref; });
        const auto nt = [&]() -> AlVal {
          if (al_eq(ntref, tref) && al_eq(nfref, fref)) {
            return term;
          } else {
            return xa_air_mk_term(
              "br",
              al_list(al_head(args), ntref, nfref),
              xa_air_term_src(term),
              xa_air_term_attrs(term)
            );
          }
        }();
        const auto in1 = xa_air_opt_l_dp_push_edge(from_b, ntref, cfg, st_t, in_m);
        const auto in2 = xa_air_opt_l_dp_push_edge(from_b, nfref, cfg, st_f, in1);
        return al_list(nt, in2, al_or(tchg0, [&]() -> AlVal { return (!(al_eq(nt, term))); }));
      } else if (al_is_pair(cinfo)) {
        const auto sr_t = xa_air_opt_l_dp_srng_edge(cinfo, true, valtbl, srng);
        const auto sr_f = xa_air_opt_l_dp_srng_edge(cinfo, nullptr, valtbl, srng);
        const auto ub_t = [&]() -> AlVal {
          if ((al_equal(al_head(cinfo), "l.ult") || al_equal(al_head(cinfo), "l.ule")) &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, cinfo)), al_sym("var")) &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, cinfo)), al_sym("imm-i")) &&
            al_truthy(xa_air_opt_l_dp_plain_i64_p(xa_air_v_op_arg1(al_nth(int64_t{1}, cinfo)), valtbl))) {
            const auto vn = xa_air_v_op_arg1(al_nth(int64_t{1}, cinfo));
            const auto k = xa_air_v_op_arg1(al_nth(int64_t{2}, cinfo));
            const auto u = [&]() -> AlVal {
              if (al_equal(al_head(cinfo), "l.ult") &&
                al_is_int(k) &&
                (!al_is_f64(k)) &&
                (k >= int64_t{1}) &&
                (k <= int64_t{4294967295LL})) {
                return (k - int64_t{1});
              } else if (al_equal(al_head(cinfo), "l.ule") &&
                al_is_int(k) &&
                (!al_is_f64(k)) &&
                (k >= int64_t{0}) &&
                (k <= int64_t{4294967294LL})) {
                return k;
              } else {
                return int64_t{-1};
              }
            }();
            if (u >= int64_t{0}) {
              return al_put(al_at_c<1>(st), vn, u);
            } else {
              return al_at_c<1>(st);
            }
          } else {
            return al_at_c<1>(st);
          }
        }();
        const auto st_t = std::vector<AlVal>{
          al_at_c<0>(st),
          ub_t,
          al_at_c<2>(st),
          al_at_c<3>(st),
          al_at_c<4>(st),
          al_at_c<5>(st),
          al_at_c<6>(st),
          sr_t,
        };
        const auto st_f = al_vec_set(st, int64_t{7}, sr_f);
        const auto in1 = xa_air_opt_l_dp_push_edge(from_b, tref, cfg, st_t, in_m);
        const auto in2 = xa_air_opt_l_dp_push_edge(from_b, fref, cfg, st_f, in1);
        return al_list(term, in2, tchg0);
      } else {
        const auto in1 = xa_air_opt_l_dp_push_edge(from_b, tref, cfg, st, in_m);
        const auto in2 = xa_air_opt_l_dp_push_edge(from_b, fref, cfg, st, in1);
        return al_list(term, in2, tchg0);
      }
    } else {
      return al_list(term, in_m, tchg0);
    }
  }
}

/// RPO block walk for `xa-air-opt-l-dom-prop-fn` with dominator-tree (`idom`) pure-fact inheritance.
[[nodiscard]] AlVal xa_air_opt_l_dp_rpo(auto rpo, auto cfg, auto in_m, auto exit_m, auto gsubst, auto edits, auto cfg_chg) {
  if (al_is_null(rpo)) {
    return al_list(edits, cfg_chg);
  } else {
    const auto b = al_head(rpo);
    const auto blocks = al_at_c<0>(cfg);
    const auto idom = al_at_c<4>(cfg);
    const auto valtbl = al_at_c<5>(cfg);
    const auto no_tc_p = al_at_c<8>(cfg);
    const auto blk = al_vec_ref(blocks, b);
    const auto st00 = al_get(in_m, b);
    const auto st0 = [&]() -> AlVal {
      if (!al_is_null(st00)) {
        return st00;
      } else if ((b > int64_t{0}) &&
        (!al_truthy(al_at_c<7>(cfg))) &&
        (!(al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(blk), "handler"))))) {
        const auto id = al_get(idom, b);
        const auto pst = al_if(al_is_null(id), [&]() { return nullptr; }, [&]() { return al_get(exit_m, id); });
        if (al_is_null(pst)) {
          return xa_air_opt_l_dp_empty_st();
        } else {
          return xa_air_opt_l_dp_pure_st(pst, al_at_c<9>(cfg));
        }
      } else {
        return xa_air_opt_l_dp_empty_st();
      }
    }();
    const auto insts = xa_air_blk_insts(blk);
    const auto ir = xa_air_opt_l_dp_insts(
      insts,
      int64_t{0},
      al_len(insts),
      st0,
      gsubst,
      valtbl,
      no_tc_p,
      blocks,
      nullptr,
      nullptr
    );
    const auto st1 = al_nth(int64_t{1}, ir);
    const auto gsubst1 = al_nth(int64_t{2}, ir);
    const auto tr = xa_air_opt_l_dp_term(b, xa_air_blk_term(blk), st1, gsubst1, cfg, in_m);
    const auto bchg = al_or(al_nth(int64_t{3}, ir), [&]() -> AlVal { return al_nth(int64_t{2}, tr); });
    const auto nt = al_nth(int64_t{0}, tr);
    const auto fc = ((!al_is_null(xa_air_blk_term(blk))) &&
      (!(al_equal(al_str(xa_air_term_op(xa_air_blk_term(blk))), al_str(xa_air_term_op(nt))))));
    const auto nedits = [&]() -> AlVal {
      if (al_truthy(bchg)) {
        return al_put(edits, b, xa_air_mk_blk(
          b,
          xa_air_blk_name(blk),
          xa_air_blk_params(blk),
          al_nth(int64_t{0}, ir),
          nt,
          xa_air_blk_attrs(blk)
        ));
      } else {
        return edits;
      }
    }();
    return xa_air_opt_l_dp_rpo(
      al_tail(rpo),
      cfg,
      al_nth(int64_t{1}, tr),
      al_put(exit_m, b, st1),
      gsubst1,
      nedits,
      al_or(cfg_chg, [&]() -> AlVal { return fc; })
    );
  }
}

/// AIR-L dominating predicated value propagation, signed/unsigned interval folding, and pure CSE (`-O2`/`no-tc`/`noguard`).
[[nodiscard]] AlVal xa_air_opt_l_dom_prop_fn(auto fn) {
  const auto attrs = xa_air_fn_attrs(fn);
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = al_len(blocks);
  if ((nb == int64_t{0}) ||
    ((nb == int64_t{1}) && (al_len(xa_air_blk_insts(al_at_c<0>(blocks))) < int64_t{2})) ||
    (!(al_truthy(xa_air_v_has_attr_p(attrs, "loop-opt")) ||
      al_truthy(xa_air_v_has_attr_p(attrs, "no-tc")) ||
      al_truthy(xa_air_v_has_attr_p(attrs, "noguard"))))) {
    return fn;
  } else {
    const auto blkidx = xa_air_fn_blkidx(fn);
    const auto valtbl = xa_air_fn_valtbl(fn);
    const auto has_hnd = al_if((nb <= int64_t{1}), [&]() { return nullptr; }, [&]() { return xa_air_opt_has_handler_p(blocks, int64_t{0}, nb); });
    const auto pri = al_if((nb <= int64_t{1}), [&]() { return al_list(AlMap{}, al_list(int64_t{0}), al_put(AlMap{}, int64_t{0}, int64_t{0})); }, [&]() { return xa_air_opt_blks_pri(blocks, blkidx); });
    const auto preds_m = al_nth(int64_t{0}, pri);
    const auto rpo = al_nth(int64_t{1}, pri);
    const auto idom = al_nth(int64_t{2}, pri);
    const auto rpo_pos = xa_air_opt_build_rpo_num(rpo, int64_t{0}, {});
    const auto pred_cnt = xa_air_opt_l_dp_pred_counts(blocks, int64_t{0}, nb, blkidx, {});
    const auto no_tc_p = xa_air_v_has_attr_p(attrs, "no-tc");
    const auto nogc_notc_p = al_and(
      no_tc_p,
      [&]() -> AlVal {
        return xa_air_opt_l_dp_fn_nogc_p(blocks, int64_t{0}, nb);
      }
    );
    const auto cfg = std::vector<AlVal>{
      blocks,
      blkidx,
      pred_cnt,
      preds_m,
      idom,
      valtbl,
      rpo_pos,
      has_hnd,
      no_tc_p,
      nogc_notc_p,
    };
    const auto res = xa_air_opt_l_dp_rpo(rpo, cfg, AlMap{}, AlMap{}, AlMap{}, AlMap{}, nullptr);
    const auto edits = al_nth(int64_t{0}, res);
    if (al_len(edits) == int64_t{0}) {
      return fn;
    } else {
      const auto nfn = xa_air_opt_rebuild_fn_bi(
        fn,
        xa_air_opt_h_merge_blks(blocks, int64_t{0}, nb, edits, nullptr),
        blkidx
      );
      if (al_truthy(al_nth(int64_t{1}, res))) {
        return xa_air_opt_l_cfg_dce(nfn);
      } else {
        return nfn;
      }
    }
  }
}


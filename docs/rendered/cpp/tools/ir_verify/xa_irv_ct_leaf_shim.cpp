// [Alien pure view (cpp) | 73 fns, 0 structs | 0 effectful]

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
template <typename C, typename I1, typename I2> inline auto al_sub(const C& c, const I1& a, const I2& b) {
  using D = std::decay_t<C>;
  const int64_t lo0 = al_int(a), hi0 = al_int(b);
  if constexpr (std::is_same_v<D, std::string>) {
    const int64_t n = static_cast<int64_t>(c.size());
    const int64_t lo = lo0 < 0 ? 0 : (lo0 > n ? n : lo0);
    const int64_t hi = hi0 < lo ? lo : (hi0 > n ? n : hi0);
    return c.substr(static_cast<std::size_t>(lo), static_cast<std::size_t>(hi - lo));
  } else if constexpr (requires { c.begin(); c.size(); }) {
    const int64_t n = static_cast<int64_t>(c.size());
    const int64_t lo = lo0 < 0 ? 0 : (lo0 > n ? n : lo0);
    const int64_t hi = hi0 < lo ? lo : (hi0 > n ? n : hi0);
    return D(c.begin() + lo, c.begin() + hi);
  } else { (void)c; (void)lo0; (void)hi0; return AlVal{}; }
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
template <typename M, typename K, typename D> inline auto al_map_get_or(const M& m, const K& k, const D& d) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {
    auto it = m.find(static_cast<typename DM::key_type>(k));
    return it != m.end() ? it->second : static_cast<typename DM::mapped_type>(d);
  } else if constexpr (std::is_same_v<DM, AlVal>) {
    if (const auto* mp = m.template try_as<std::unordered_map<AlVal, AlVal>>()) return al_map_get_or(*mp, k, d);
    return AlVal(d);
  } else { (void)m; (void)k; return AlVal(d); }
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
template <typename F, typename A, typename M> inline auto al_map_fold(F&& fn, A acc, const M& m) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {
    for (const auto& kv : m) acc = fn(acc, kv.first, kv.second);
    return acc;
  } else if constexpr (std::is_same_v<DM, AlVal>) {
    if (const auto* mp = m.template try_as<std::unordered_map<AlVal, AlVal>>()) return al_map_fold(std::forward<F>(fn), std::move(acc), *mp);
    throw std::runtime_error("Expected map");
  } else { (void)fn; (void)acc; (void)m; throw std::runtime_error("Expected map"); }
}
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
template <typename C> inline std::string al_string_join(const C& xs, const std::string& sep) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; bool first = true;
    for (const auto& s : xs) { if (!first) out += sep; first = false; out += al_str(s); }
    return out;
  } else { (void)xs; (void)sep; return {}; }
}
inline int64_t al_bytes_u32_at(const std::string& s, int64_t i) {
  if (i < 0 || static_cast<std::size_t>(i) + 4 > s.size()) return 0;
  const auto k = static_cast<std::size_t>(i);
  return static_cast<int64_t>(static_cast<uint32_t>(static_cast<unsigned char>(s[k])) |
    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 1])) << 8) |
    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 2])) << 16) |
    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 3])) << 24));
}

[[nodiscard]] AlVal xcl_shim_cs_bad(auto st, auto ks, auto acc);
[[nodiscard]] AlVal xcl_shim_known_loop(auto rows, auto acc);
[[nodiscard]] bool xcl_global_p(int64_t v);
[[nodiscard]] AlVal xcl_elf_sec_relas_loop(std::string s, int64_t shoff, int64_t shnum, int64_t sym_idx, int64_t i, auto acc);
[[nodiscard]] AlVal xcl_elf_rela_loop(std::string s, int64_t roff, int64_t rn, int64_t soff, int64_t sn, int64_t i, auto acc);
[[nodiscard]] AlVal xcl_shim_rela_loop(auto relas, int64_t text_idx, auto im, auto om, int64_t n, int64_t addr, int64_t end, std::string arch, int64_t pk, auto asym, auto cm, auto lset, auto leaders, auto errs);
[[nodiscard]] bool xcl_int_in_p(int64_t x, auto xs);
[[nodiscard]] bool xcl_shim_dsts_p7_ok(auto ds);
[[nodiscard]] bool xcl_shim_dsts_p8e_ok(auto ds);
[[nodiscard]] AlVal xcl_shim_step_a64_pair(auto st, auto ins, auto pol, std::string arch);

/// Table of all 38 zero-copy C-ABI crypto exports: (c-sym fast-rt alien-export nargs).
[[nodiscard]] AlVal xcl_shim_ops() {
  return sexp(
    sexp(
      "alien_aes128_gcm_seal",
      "rt_zc_aes128_gcm_seal_ctx",
      "crypto_cabi/alien-aes128-gcm-seal",
      int64_t{12}
    ),
    sexp(
      "alien_aes128_gcm_open",
      "rt_zc_aes128_gcm_open_ctx",
      "crypto_cabi/alien-aes128-gcm-open",
      int64_t{12}
    ),
    sexp(
      "alien_aes128_gcm_open_noclobb",
      "rt_zc_aes128_gcm_open_noclobb_ctx",
      "crypto_cabi/alien-aes128-gcm-open-noclobb",
      int64_t{12}
    ),
    sexp(
      "alien_aes256_gcm_seal",
      "rt_zc_aes256_gcm_seal_ctx",
      "crypto_cabi/alien-aes256-gcm-seal",
      int64_t{12}
    ),
    sexp(
      "alien_aes256_gcm_open",
      "rt_zc_aes256_gcm_open_ctx",
      "crypto_cabi/alien-aes256-gcm-open",
      int64_t{12}
    ),
    sexp(
      "alien_aes256_gcm_open_noclobb",
      "rt_zc_aes256_gcm_open_noclobb_ctx",
      "crypto_cabi/alien-aes256-gcm-open-noclobb",
      int64_t{12}
    ),
    sexp(
      "alien_chacha20_poly1305_seal",
      "rt_zc_chacha20_poly1305_seal_ctx",
      "crypto_cabi/alien-chacha20-poly1305-seal",
      int64_t{12}
    ),
    sexp(
      "alien_chacha20_poly1305_open",
      "rt_zc_chacha20_poly1305_open_ctx",
      "crypto_cabi/alien-chacha20-poly1305-open",
      int64_t{12}
    ),
    sexp(
      "alien_chacha20_poly1305_open_noclobb",
      "rt_zc_chacha20_poly1305_open_noclobb_ctx",
      "crypto_cabi/alien-chacha20-poly1305-open-noclobb",
      int64_t{12}
    ),
    sexp("alien_sha256", "rt_zc_sha256_raw", "crypto_cabi/alien-sha256", int64_t{4}),
    sexp(
      "alien_hmac_sha256",
      "rt_zc_hmac_sha256_raw",
      "crypto_cabi/alien-hmac-sha256",
      int64_t{6}
    ),
    sexp(
      "alien_hmac_sha256_trunc",
      "rt_zc_hmac_sha256_trunc_raw",
      "crypto_cabi/alien-hmac-sha256-trunc",
      int64_t{6}
    ),
    sexp(
      "alien_aes128_ecb_block",
      "rt_zc_aes128_ecb_block_raw",
      "crypto_cabi/alien-aes128-ecb-block",
      int64_t{6}
    ),
    sexp(
      "alien_aes256_ecb_block",
      "rt_zc_aes256_ecb_block_raw",
      "crypto_cabi/alien-aes256-ecb-block",
      int64_t{6}
    ),
    sexp(
      "alien_chacha20_block",
      "rt_zc_chacha20_block_raw",
      "crypto_cabi/alien-chacha20-block",
      int64_t{7}
    ),
    sexp(
      "alien_chacha20_hp_mask",
      "rt_zc_chacha20_hp_mask_raw",
      "crypto_cabi/alien-chacha20-hp-mask",
      int64_t{6}
    ),
    sexp(
      "alien_chacha20_xor",
      "rt_zc_chacha20_xor_raw",
      "crypto_cabi/alien-chacha20-xor",
      int64_t{9}
    ),
    sexp(
      "alien_aes128_ecb_ctx_init",
      "rt_zc_aes128_ecb_ctx_init",
      "crypto_cabi/alien-aes128-ecb-ctx-init",
      int64_t{3}
    ),
    sexp(
      "alien_aes128_ecb_ctx_encrypt_block",
      "rt_zc_aes128_ecb_ctx_encrypt_block",
      "crypto_cabi/alien-aes128-ecb-ctx-encrypt-block",
      int64_t{5}
    ),
    sexp(
      "alien_aes128_ecb_ctx_hp_mask",
      "rt_zc_aes128_ecb_ctx_hp_mask",
      "crypto_cabi/alien-aes128-ecb-ctx-hp-mask",
      int64_t{5}
    ),
    sexp(
      "alien_aes128_ecb_ctx_wipe",
      "rt_zc_aes128_ecb_ctx_wipe",
      "crypto_cabi/alien-aes128-ecb-ctx-wipe",
      int64_t{1}
    ),
    sexp(
      "alien_aes256_ecb_ctx_init",
      "rt_zc_aes256_ecb_ctx_init",
      "crypto_cabi/alien-aes256-ecb-ctx-init",
      int64_t{3}
    ),
    sexp(
      "alien_aes256_ecb_ctx_encrypt_block",
      "rt_zc_aes256_ecb_ctx_encrypt_block",
      "crypto_cabi/alien-aes256-ecb-ctx-encrypt-block",
      int64_t{5}
    ),
    sexp(
      "alien_aes256_ecb_ctx_hp_mask",
      "rt_zc_aes256_ecb_ctx_hp_mask",
      "crypto_cabi/alien-aes256-ecb-ctx-hp-mask",
      int64_t{5}
    ),
    sexp(
      "alien_aes256_ecb_ctx_wipe",
      "rt_zc_aes256_ecb_ctx_wipe",
      "crypto_cabi/alien-aes256-ecb-ctx-wipe",
      int64_t{1}
    ),
    sexp(
      "alien_aes128_gcm_ctx_init",
      "rt_zc_aes128_gcm_ctx_init",
      "crypto_cabi/alien-aes128-gcm-ctx-init",
      int64_t{3}
    ),
    sexp(
      "alien_aes128_gcm_ctx_seal",
      "rt_zc_aes128_gcm_ctx_seal_ctx",
      "crypto_cabi/alien-aes128-gcm-ctx-seal",
      int64_t{11}
    ),
    sexp(
      "alien_aes128_gcm_ctx_open",
      "rt_zc_aes128_gcm_ctx_open_ctx",
      "crypto_cabi/alien-aes128-gcm-ctx-open",
      int64_t{11}
    ),
    sexp(
      "alien_aes128_gcm_ctx_open_noclobb",
      "rt_zc_aes128_gcm_ctx_open_noclobb_ctx",
      "crypto_cabi/alien-aes128-gcm-ctx-open-noclobb",
      int64_t{11}
    ),
    sexp(
      "alien_aes128_gcm_ctx_wipe",
      "rt_zc_aes128_gcm_ctx_wipe",
      "crypto_cabi/alien-aes128-gcm-ctx-wipe",
      int64_t{1}
    ),
    sexp(
      "alien_aes256_gcm_ctx_init",
      "rt_zc_aes256_gcm_ctx_init",
      "crypto_cabi/alien-aes256-gcm-ctx-init",
      int64_t{3}
    ),
    sexp(
      "alien_aes256_gcm_ctx_seal",
      "rt_zc_aes256_gcm_ctx_seal_ctx",
      "crypto_cabi/alien-aes256-gcm-ctx-seal",
      int64_t{11}
    ),
    sexp(
      "alien_aes256_gcm_ctx_open",
      "rt_zc_aes256_gcm_ctx_open_ctx",
      "crypto_cabi/alien-aes256-gcm-ctx-open",
      int64_t{11}
    ),
    sexp(
      "alien_aes256_gcm_ctx_open_noclobb",
      "rt_zc_aes256_gcm_ctx_open_noclobb_ctx",
      "crypto_cabi/alien-aes256-gcm-ctx-open-noclobb",
      int64_t{11}
    ),
    sexp(
      "alien_aes256_gcm_ctx_wipe",
      "rt_zc_aes256_gcm_ctx_wipe",
      "crypto_cabi/alien-aes256-gcm-ctx-wipe",
      int64_t{1}
    ),
    sexp(
      "alien_hkdf_sha256_extract",
      "rt_zc_hkdf_sha256_extract_raw",
      "crypto_cabi/alien-hkdf-sha256-extract",
      int64_t{6}
    ),
    sexp(
      "alien_hkdf_sha256_expand",
      "rt_zc_hkdf_sha256_expand_raw",
      "crypto_cabi/alien-hkdf-sha256-expand",
      int64_t{6}
    ),
    sexp(
      "alien_hkdf_sha256_expand_label",
      "rt_zc_hkdf_sha256_expand_label_raw",
      "crypto_cabi/alien-hkdf-sha256-expand-label",
      int64_t{8}
    )
  );
}

/// Build single-source-of-truth HAMT map `base-c-sym -> op-row` directly from `xcl-shim-ops` (O(1) per lookup, zero duplication).
[[nodiscard]] AlMap xcl_shim_ops_map() {
  return xav_list_fold(
    [=](AlMap m, auto row) -> AlMap {
      return al_put(m, al_head(row), row);
    },
    AlMap{},
    xcl_shim_ops()
  );
}

/// Linear fallback lookup for an entry in `xcl-shim-ops` by base C symbol name.
// local
[[nodiscard]] AlVal xcl_shim_op_find_in(auto rows, std::string base) {
  if (al_is_null(rows)) {
    return nullptr;
  } else if (al_equal(al_head(al_head(rows)), base)) {
    return al_head(rows);
  } else {
    return xcl_shim_op_find_in(al_tail(rows), base);
  }
}

/// Resolve `base` against precomputed `xcl-shim-ops-map` `smap` (O(1)) or directly from `xcl-shim-ops` (single source of truth).
// local
[[nodiscard]] AlVal xcl_shim_op_lookup(std::string base, auto smap) {
  if (al_is_map(smap)) {
    return al_get(smap, base);
  } else {
    return xcl_shim_op_find_in(xcl_shim_ops(), base);
  }
}

/// True when `v` is an incoming callee-saved register / link-register identity (`k == 7`, `v >= 23`).
[[nodiscard]] bool xcl_cs_p(int64_t v) {
  return (((v & int64_t{7}) == int64_t{7}) && (v >= int64_t{23}));
}

/// Encode incoming identity for register key `r`.
[[nodiscard]] int64_t xcl_cs_id(int64_t r) {
  return al_fx_add(int64_t{23}, al_fx_mul(int64_t{8}, r));
}

/// True when `v` is a verdict-tainted scalar (`22` raw or `30` tagged-fixnum).
[[nodiscard]] bool xcl_verdict_p(int64_t v) {
  return ((v == int64_t{22}) || (v == int64_t{30}));
}

/// True when `v` is a `TCB_HI` pointer (plain `51` or offset-tagged `51 + 64*(off+1)`).
[[nodiscard]] bool xcl_tcb_hi_p(int64_t v) {
  return ((v & int64_t{63}) == int64_t{51});
}

/// Tag `TCB_HI` with exact byte offset `off >= 0`.
[[nodiscard]] int64_t xcl_tcb_hi_with_off(int64_t off) {
  return al_fx_add(int64_t{51}, al_fx_mul(int64_t{64}, al_fx_add(off, int64_t{1})));
}

/// Extract exact TCB base offset from `TCB_HI(off)`, or -1 if untagged.
[[nodiscard]] int64_t xcl_tcb_hi_off(int64_t v) {
  if (xcl_tcb_hi_p(v) && (v > int64_t{51})) {
    return al_fx_sub(al_shr(v, int64_t{6}), int64_t{1});
  } else {
    return int64_t{-1};
  }
}

/// Exact byte offset into TCB for effective address `ea` (`sub == 11` or offset-tagged `TCB_HI`), or -1.
[[nodiscard]] int64_t xcl_ea_tcb_off(auto ea) {
  if (al_is_null(ea) || (!(al_at_c<0>(ea) == int64_t{2}))) {
    return int64_t{-1};
  } else {
    const auto d = al_at_c<1>(ea);
    const auto sub = al_at_c<2>(ea);
    if (sub == int64_t{11}) {
      return d;
    } else if (xcl_tcb_hi_p(sub)) {
      const auto bo = xcl_tcb_hi_off(sub);
      if (bo >= int64_t{0}) {
        return al_fx_add(bo, d);
      } else {
        return int64_t{-1};
      }
    } else {
      return int64_t{-1};
    }
  }
}

/// Canonical 15-slot AArch64 `TC_SAVE_BUF` slot index (`0..14`, `buf_off = 8*slot`) -> exact TCB byte offset, or -1.
[[nodiscard]] int64_t xcl_a64_tc_slot_tcb(int64_t slot) {
  const auto xar_case_k = slot;
  switch (al_int(xar_case_k)) {
    case int64_t{0}:
    {
      return int64_t{208};
    }
    case int64_t{1}:
    {
      return int64_t{63392};
    }
    case int64_t{2}:
    {
      return int64_t{320};
    }
    case int64_t{3}:
    {
      return int64_t{504};
    }
    case int64_t{4}:
    {
      return int64_t{344};
    }
    case int64_t{5}:
    {
      return int64_t{352};
    }
    case int64_t{6}:
    {
      return int64_t{360};
    }
    case int64_t{7}:
    {
      return int64_t{376};
    }
    case int64_t{8}:
    {
      return int64_t{384};
    }
    case int64_t{9}:
    {
      return int64_t{392};
    }
    case int64_t{10}:
    {
      return int64_t{65496};
    }
    case int64_t{11}:
    {
      return int64_t{200};
    }
    case int64_t{12}:
    {
      return int64_t{216};
    }
    case int64_t{13}:
    {
      return int64_t{224};
    }
    case int64_t{14}:
    {
      return int64_t{70064};
    }
    default: {
      return int64_t{-1};
    }
  }
}

/// Inverse of `xcl-a64-tc-slot-tcb`: exact TCB byte offset -> canonical `TC_SAVE_BUF` slot index `0..14`, or -1.
[[nodiscard]] int64_t xcl_a64_tcb_to_slot(int64_t tcb_off) {
  const auto xar_case_k = tcb_off;
  switch (al_int(xar_case_k)) {
    case int64_t{208}:
    {
      return int64_t{0};
    }
    case int64_t{63392}:
    {
      return int64_t{1};
    }
    case int64_t{320}:
    {
      return int64_t{2};
    }
    case int64_t{504}:
    {
      return int64_t{3};
    }
    case int64_t{344}:
    {
      return int64_t{4};
    }
    case int64_t{352}:
    {
      return int64_t{5};
    }
    case int64_t{360}:
    {
      return int64_t{6};
    }
    case int64_t{376}:
    {
      return int64_t{7};
    }
    case int64_t{384}:
    {
      return int64_t{8};
    }
    case int64_t{392}:
    {
      return int64_t{9};
    }
    case int64_t{65496}:
    {
      return int64_t{10};
    }
    case int64_t{200}:
    {
      return int64_t{11};
    }
    case int64_t{216}:
    {
      return int64_t{12};
    }
    case int64_t{224}:
    {
      return int64_t{13};
    }
    case int64_t{70064}:
    {
      return int64_t{14};
    }
    default: {
      return int64_t{-1};
    }
  }
}

/// True when `d` is one of the 5 fast-path `TC_SAVE_BUF` byte offsets written unconditionally by `__xa_a64_tramp_entry`.
[[nodiscard]] bool xcl_a64_fast_save_off_p(int64_t d) {
  return ((d == int64_t{16}) ||
    (d == int64_t{24}) ||
    (d == int64_t{80}) ||
    (d == int64_t{96}) ||
    (d == int64_t{128}));
}

/// Callee-saved register keys tracked for identity preservation on shim policy `pol` (excluding `x28=TCB` on `pk >= 7`,
/// `x29` caller FP on `pk == 8`, and `x19..x22` GC nil-cleared by `catch-f`/`catch-r`).
[[nodiscard]] AlVal xcl_shim_cs_regs(std::string arch, auto pol) {
  const auto pk = al_at_c<0>(pol);
  const auto sub = al_if((al_len(pol) > int64_t{2}), [&]() { return al_at_c<2>(pol); }, [&]() { return nullptr; });
  if (pk < int64_t{4}) {
    return nullptr;
  } else if (al_equal(arch, "aarch64")) {
    if (pk == int64_t{7}) {
      return sexp(
        int64_t{19},
        int64_t{20},
        int64_t{21},
        int64_t{22},
        int64_t{23},
        int64_t{24},
        int64_t{25},
        int64_t{26},
        int64_t{27},
        int64_t{29},
        int64_t{30},
        int64_t{40},
        int64_t{41},
        int64_t{42},
        int64_t{43},
        int64_t{44},
        int64_t{45},
        int64_t{46},
        int64_t{47}
      );
    } else if ((pk == int64_t{8}) && (al_eq(sub, al_sym("catch-f")) || al_eq(sub, al_sym("catch-r")))) {
      return sexp(
        int64_t{23},
        int64_t{24},
        int64_t{25},
        int64_t{26},
        int64_t{27},
        int64_t{30},
        int64_t{40},
        int64_t{41},
        int64_t{42},
        int64_t{43},
        int64_t{44},
        int64_t{45},
        int64_t{46},
        int64_t{47}
      );
    } else if (pk == int64_t{8}) {
      return sexp(
        int64_t{19},
        int64_t{20},
        int64_t{21},
        int64_t{22},
        int64_t{23},
        int64_t{24},
        int64_t{25},
        int64_t{26},
        int64_t{27},
        int64_t{30},
        int64_t{40},
        int64_t{41},
        int64_t{42},
        int64_t{43},
        int64_t{44},
        int64_t{45},
        int64_t{46},
        int64_t{47}
      );
    } else {
      return sexp(
        int64_t{19},
        int64_t{20},
        int64_t{21},
        int64_t{22},
        int64_t{23},
        int64_t{24},
        int64_t{25},
        int64_t{26},
        int64_t{27},
        int64_t{28},
        int64_t{29},
        int64_t{30},
        int64_t{40},
        int64_t{41},
        int64_t{42},
        int64_t{43},
        int64_t{44},
        int64_t{45},
        int64_t{46},
        int64_t{47}
      );
    }
  } else {
    return sexp(int64_t{3}, int64_t{5}, int64_t{12}, int64_t{13}, int64_t{14}, int64_t{15});
  }
}

/// Initial `(key . cs-id)` entry bindings for shim policy `pol`.
[[nodiscard]] AlVal xcl_shim_cs_init(std::string arch, auto pol) {
  return xcl_mapl(
    [=](auto r) -> AlVal {
      return al_cons(r, xcl_cs_id(al_narrow<int64_t>(r)));
    },
    xcl_shim_cs_regs(arch, pol)
  );
}

/// Verify every callee-saved register (and `x30`, plus special pointer identities `x28`/`x29`/`x9` on AArch64
/// `pk 7..8` helpers) still holds its exact incoming identity at exit.
[[nodiscard]] AlVal xcl_shim_cs_check(auto cx, int64_t i, auto st) {
  const auto pol = al_get(cx, "pol");
  const auto pk = al_at_c<0>(pol);
  const auto bad = xcl_shim_cs_bad(
    st,
    xcl_shim_cs_regs(al_narrow<std::string>(al_get(cx, "arch")), pol),
    nullptr
  );
  const auto cx1 = [&]() -> AlVal {
    if (al_is_null(bad)) {
      return cx;
    } else {
      return xcl_err_k(
        cx,
        i,
        "cs-id",
        al_cat("callee-saved/link register not preserved at shim exit: ", al_string_join(xcl_mapl(
          [=](auto k) -> AlVal {
            return xcl_kname(cx, k);
          },
          bad
        ), ","))
      );
    }
  }();
  if ((pk == int64_t{7}) &&
    ((!(xcl_rv(st, int64_t{28}) == int64_t{11})) || (!(xcl_rv(st, int64_t{9}) == int64_t{35})))) {
    return xcl_err_k(
      cx1,
      i,
      "cs-sp",
      "special pointer register (x28/x9) not preserved at TC helper exit"
    );
  } else if ((pk == int64_t{8}) &&
    ((!(xcl_rv(st, int64_t{28}) == int64_t{11})) || (!(xcl_rv(st, int64_t{29}) == int64_t{59})))) {
    return xcl_err_k(
      cx1,
      i,
      "cs-sp",
      "special pointer register (x28/x29) not preserved at outlined helper exit"
    );
  } else {
    return cx1;
  }
}

/// Accumulate register keys in `ks` whose value in `st` does not equal `xcl-cs-id(k)`.
// local
[[nodiscard]] AlVal xcl_shim_cs_bad(auto st, auto ks, auto acc) {
  if (al_is_null(ks)) {
    return al_reverse(acc);
  } else if (xcl_rv(st, al_head(ks)) == xcl_cs_id(al_head(ks))) {
    return xcl_shim_cs_bad(st, al_tail(ks), acc);
  } else {
    return xcl_shim_cs_bad(st, al_tail(ks), al_cons(al_head(ks), acc));
  }
}

/// Track exact canonical 15-slot `(buf_off, tcb_off)` transfers in `pk == 7` (`__xa_a64_tramp_tc_{save,rest}`):
/// `st[88]` holds the exact loaded canonical slot index `0..14` in `x16`; `st[87]` sets bit `s` ONLY when `x16`
/// is stored to the matching destination offset (`xcl-a64-tc-slot-tcb(s)` / `8*s`). Swapping any two slots fails.
[[nodiscard]] AlVal xcl_shim_tc_helper_track(auto st_pre, auto st_post, auto ins, std::string sym) {
  const auto mem = al_at_c<4>(ins);
  const auto dsts = al_at_c<2>(ins);
  const auto zd = al_if(al_is_null(al_at_c<8>(ins)), [&]() { return nullptr; }, [&]() { return al_at_c<8>(ins); });
  const auto srcs = al_at_c<3>(ins);
  const auto ea = al_if(al_is_null(mem), [&]() { return nullptr; }, [&]() { return xcl_ea(st_pre, mem); });
  const auto save_p = al_equal(sym, "__xa_a64_tramp_tc_save");
  const auto rest_p = al_equal(sym, "__xa_a64_tramp_tc_rest");
  if ((!al_is_null(ea)) &&
    (al_at_c<0>(ea) == int64_t{2}) &&
    (al_at_c<4>(mem) == int64_t{1}) &&
    (al_at_c<3>(mem) == int64_t{8}) &&
    al_equal(dsts, sexp(int64_t{16}))) {
    const auto sub = al_at_c<2>(ea);
    const auto d = al_at_c<1>(ea);
    if (al_truthy(save_p) && ((sub == int64_t{11}) || xcl_tcb_hi_p(sub))) {
      return xcl_set(st_post, int64_t{88}, xcl_a64_tcb_to_slot(xcl_ea_tcb_off(ea)));
    } else if (al_truthy(rest_p) &&
      (sub == int64_t{35}) &&
      (d >= int64_t{0}) &&
      (d < int64_t{120}) &&
      ((d & int64_t{7}) == int64_t{0})) {
      return xcl_set(st_post, int64_t{88}, al_shr(d, int64_t{3}));
    } else {
      return xcl_set(st_post, int64_t{88}, int64_t{-1});
    }
  } else if ((!al_is_null(ea)) &&
    (al_at_c<0>(ea) == int64_t{2}) &&
    (al_at_c<4>(mem) == int64_t{2}) &&
    (al_at_c<3>(mem) == int64_t{8}) &&
    al_equal(srcs, sexp(int64_t{16}))) {
    const auto sub = al_at_c<2>(ea);
    const auto d = al_at_c<1>(ea);
    const auto tag = xcl_rv(st_pre, int64_t{88});
    if (al_truthy(save_p) &&
      (sub == int64_t{35}) &&
      (d >= int64_t{0}) &&
      (d < int64_t{120}) &&
      ((d & int64_t{7}) == int64_t{0}) &&
      (tag == al_shr(d, int64_t{3}))) {
      return xcl_set(st_post, int64_t{87}, (xcl_rv(st_post, int64_t{87}) | al_shl(int64_t{1}, tag)));
    } else if (al_truthy(rest_p) &&
      ((sub == int64_t{11}) || xcl_tcb_hi_p(sub)) &&
      (tag >= int64_t{0}) &&
      (tag < int64_t{15}) &&
      (xcl_ea_tcb_off(ea) == xcl_a64_tc_slot_tcb(tag))) {
      return xcl_set(st_post, int64_t{87}, (xcl_rv(st_post, int64_t{87}) | al_shl(int64_t{1}, tag)));
    } else {
      return st_post;
    }
  } else if (xcl_int_in_p(int64_t{16}, dsts) || xcl_int_in_p(int64_t{16}, zd)) {
    return xcl_set(st_post, int64_t{88}, int64_t{-1});
  } else {
    return st_post;
  }
}

/// Required `st[87]` progress bitmask at `ret` for each AArch64 `pk == 8` outlined trampoline helper subkind.
/// Bits 0..14: exact TC slot transfers; 16: x9[128]; 17: TCB[70040]; 18: TCB[344/70016]; 19: TCB[352/70024];
/// 20: TCB[360/70048]; 21: TCB[208]; 22: restore-complete; 23: entry-save-complete; 24..26: err/arena/unw cleanup.
[[nodiscard]] int64_t xcl_shim_p8_req_mask(auto sub) {
  if (al_eq(sub, al_sym("entry"))) {
    return int64_t{12522508};
  } else if (al_eq(sub, al_sym("exit"))) {
    return int64_t{5111808};
  } else if (al_eq(sub, al_sym("catch-f"))) {
    return int64_t{120460300};
  } else if (al_eq(sub, al_sym("catch-r"))) {
    return int64_t{123600896};
  } else {
    return int64_t{-1};
  }
}

/// Clear bitmask `bits` from `m`.
// local
[[nodiscard]] int64_t xcl_bit_clr(int64_t m, int64_t bits) {
  return (m & (int64_t{-1} ^ bits));
}

/// Invalidate the active `'tramp-entry` save-buffer token in cell `-3` if `[lo, end)` overlaps `[blo, blo+120)` or `[blo+128, blo+136)`.
[[nodiscard]] AlVal xcl_shim_inval_sb_tok(auto st, int64_t lo, int64_t end) {
  const auto bv3 = al_map_get_or(al_at_c<1>(st), int64_t{-3}, int64_t{-1});
  const auto hit = al_and(
    (xcl_k(bv3) == int64_t{5}),
    [&]() -> AlVal {
      return [&]() -> AlVal {
        const auto blo = xcl_splo(bv3);
        return (((lo < al_fx_add(blo, int64_t{120})) && (end > blo)) ||
          ((lo < al_fx_add(blo, int64_t{136})) && (end > al_fx_add(blo, int64_t{128}))));
      }();
    }
  );
  if (al_truthy(hit)) {
    return std::vector<AlVal>{al_at_c<0>(st), al_del(al_at_c<1>(st), int64_t{-3})};
  } else {
    return st;
  }
}

/// Validate a load of width `w` at byte offset `d` from `TC_SAVE_BUF (35)` under `pol`, returning an error string or nil.
[[nodiscard]] AlVal xcl_shim_p8_buf_load_err(auto st, auto pol, int64_t d, int64_t w) {
  const auto pk = al_if(al_is_null(pol), [&]() { return int64_t{0}; }, [&]() { return al_at_c<0>(pol); });
  const auto sub = al_if(((!al_is_null(pol)) && (al_len(pol) > int64_t{2})), [&]() { return al_at_c<2>(pol); }, [&]() { return nullptr; });
  if (pk == int64_t{7}) {
    if ((d >= int64_t{0}) && (al_fx_add(d, w) <= int64_t{120})) {
      return nullptr;
    } else {
      return "TC save buffer load outside valid range";
    }
  } else if (!(pk == int64_t{8})) {
    return "TC save buffer load outside valid range";
  } else if (al_eq(sub, al_sym("entry"))) {
    return "TC save buffer load forbidden in outlined entry helper";
  } else if (!(((d >= int64_t{0}) && (al_fx_add(d, w) <= int64_t{120})) ||
    ((d >= int64_t{128}) && (al_fx_add(d, w) <= int64_t{136})))) {
    return "TC save buffer load outside valid range";
  } else if (al_eq(sub, al_sym("catch-f")) ||
    (al_eq(sub, al_sym("exit")) && (!(xcl_rv(st, int64_t{85}) == int64_t{1})))) {
    const auto fast_ok = al_or(
      ((w == int64_t{8}) && xcl_a64_fast_save_off_p(d)),
      [&]() -> AlVal {
        return ((w == int64_t{16}) &&
          xcl_a64_fast_save_off_p(d) &&
          xcl_a64_fast_save_off_p(al_fx_add(d, int64_t{8})));
      }
    );
    if (al_truthy(fast_ok)) {
      return nullptr;
    } else if (al_eq(sub, al_sym("exit"))) {
      return "non-fast-slot TC save buffer load without proven buf[128] != 0";
    } else {
      return "TC save buffer load outside fast-path slots in catch_f";
    }
  } else {
    return nullptr;
  }
}

/// Validate a `pk == 8` `'entry` store overlapping `[TCB+360..368)` (`TCB_TRAP_IP`): requires exact 8B `x11` (`catch_f`)
/// when `buf[128] == 0` (after 4 fast slots) and exact 8B `x12` (`catch_r`) when `buf[128] != 0` (after all 15 slots).
[[nodiscard]] AlVal xcl_shim_p8_tcb360_store(auto st, int64_t d, int64_t w, int64_t v) {
  const auto fl = xcl_rv(st, int64_t{85});
  const auto m = xcl_rv(st, int64_t{87});
  if (!((d == int64_t{360}) && (w == int64_t{8}))) {
    return al_cons(st, "partial or misaligned store to TCB trap IP [TCB+360]");
  } else if (fl == int64_t{3}) {
    if (!(v == int64_t{155})) {
      return al_cons(st, "outlined entry fast path (buf[128]==0) must store incoming x11 (catch_f) to TCB[360]");
    } else if (!((m & int64_t{5132}) == int64_t{5132})) {
      return al_cons(st, "outlined entry fast path must save all 4 fast TC slots before storing x11 (catch_f) to TCB[360]");
    } else {
      return al_cons(xcl_set(st, int64_t{87}, (m | int64_t{1048576})), nullptr);
    }
  } else if (fl == int64_t{1}) {
    if (!(v == int64_t{219})) {
      return al_cons(st, "outlined entry reentrant path (buf[128]!=0) must store incoming x12 (catch_r) to TCB[360]");
    } else if (!((m & int64_t{32767}) == int64_t{32767})) {
      return al_cons(st, "outlined entry reentrant path must save all 15 TC slots before storing x12 (catch_r) to TCB[360]");
    } else {
      return al_cons(xcl_set(st, int64_t{87}, (m | int64_t{1048576})), nullptr);
    }
  } else {
    return al_cons(st, "outlined entry must write buf[128] (0 or !=0) before storing catch handler to TCB[360]");
  }
}

/// Validate a `pk == 8` store to `TC_SAVE_BUF (35)`: allowed only in `'entry`, tracking exact `buf[128]` (`st[85]`)
/// and clearing overwritten slot bits (so only matching `xcl-shim-p8-track` TCB->buf transfers re-set them).
[[nodiscard]] AlVal xcl_shim_p8_buf_store(auto st, int64_t d, int64_t w, int64_t v, bool pub_sc, auto sub) {
  const auto m0 = xcl_rv(st, int64_t{87});
  const auto fl = xcl_rv(st, int64_t{85});
  if (!(al_eq(sub, al_sym("entry")))) {
    return al_cons(st, "TC save buffer store forbidden outside outlined entry helper");
  } else if ((d == int64_t{128}) && (w == int64_t{8})) {
    if (v == xcl_pv(int64_t{0})) {
      return al_cons(xcl_set(
        xcl_set(st, int64_t{85}, int64_t{3}),
        int64_t{87},
        (xcl_bit_clr(m0, int64_t{1048576}) | int64_t{8454144})
      ), nullptr);
    } else if ((v == int64_t{6}) || (v == int64_t{14})) {
      const auto m1 = (xcl_bit_clr(m0, int64_t{9437184}) | int64_t{65536});
      const auto m2 = al_if(((m1 & int64_t{32767}) == int64_t{32767}), [&]() { return (m1 | int64_t{8388608}); }, [&]() { return m1; });
      return al_cons(xcl_set(xcl_set(st, int64_t{85}, int64_t{1}), int64_t{87}, m2), nullptr);
    } else {
      return al_cons(xcl_set(
        xcl_set(st, int64_t{85}, int64_t{2}),
        int64_t{87},
        xcl_bit_clr(m0, int64_t{9502720})
      ), "outlined entry buf[128] store must be an 8-byte exact 0 or nonzero flag");
    }
  } else if ((d < int64_t{136}) && (al_fx_add(d, w) > int64_t{128})) {
    return al_cons(st, "outlined entry buf[128] store must be an 8-byte exact 0 or nonzero flag");
  } else if (!((d >= int64_t{0}) && (al_fx_add(d, w) <= int64_t{120}))) {
    return al_cons(st, "TC save buffer store outside valid range");
  } else if (!(((d == int64_t{0}) && ((v == int64_t{19}) || pub_sc)) ||
    ((d == int64_t{48}) && (xcl_global_p(v) || pub_sc)) ||
    pub_sc)) {
    return al_cons(st, "invalid value stored to TC save buffer");
  } else {
    const auto s0 = al_shr(d, int64_t{3});
    const auto s1 = al_shr(al_fx_add(d, al_fx_sub(w, int64_t{1})), int64_t{3});
    const auto smask = al_fx_sub(al_shl(int64_t{1}, al_fx_add(s1, int64_t{1})), al_shl(int64_t{1}, s0));
    const auto clr = al_if((fl == int64_t{1}), [&]() { return (smask | int64_t{9437184}); }, [&]() { return smask; });
    return al_cons(xcl_set(st, int64_t{87}, xcl_bit_clr(m0, clr)), nullptr);
  }
}

/// Map an exact TCB control-store offset to its `pk == 8` progress bit for helper subkind `sub`, or 0.
// local
[[nodiscard]] int64_t xcl_shim_p8_tcb_bit(auto sub, int64_t to) {
  if (to == int64_t{70040}) {
    return int64_t{131072};
  } else if (to == int64_t{208}) {
    if (al_eq(sub, al_sym("catch-r"))) {
      return int64_t{0};
    } else {
      return int64_t{2097152};
    }
  } else if (al_eq(sub, al_sym("entry"))) {
    if (to == int64_t{344}) {
      return int64_t{262144};
    } else if (to == int64_t{352}) {
      return int64_t{524288};
    } else {
      return int64_t{0};
    }
  } else {
    if (to == int64_t{70016}) {
      return int64_t{262144};
    } else if (to == int64_t{70024}) {
      return int64_t{524288};
    } else if (al_eq(sub, al_sym("catch-r")) && (to == int64_t{70048})) {
      return int64_t{1048576};
    } else {
      return int64_t{0};
    }
  }
}

/// Track exact `TC_SAVE_BUF` slot transfers and TCB control stores in `pk == 8` (`__xa_a64_tramp_{entry,exit,catch_*}`).
[[nodiscard]] AlVal xcl_shim_p8_track(auto st_pre, auto st_post, auto ins, auto sub) {
  const auto mem = al_at_c<4>(ins);
  const auto dsts = al_at_c<2>(ins);
  const auto zd = al_if(al_is_null(al_at_c<8>(ins)), [&]() { return nullptr; }, [&]() { return al_at_c<8>(ins); });
  const auto srcs = al_at_c<3>(ins);
  const auto ea = al_if(al_is_null(mem), [&]() { return nullptr; }, [&]() { return xcl_ea(st_pre, mem); });
  const auto ent_p = al_eq(sub, al_sym("entry"));
  const auto rst_p = (al_eq(sub, al_sym("exit")) || al_eq(sub, al_sym("catch-f")));
  if ((!al_is_null(ea)) &&
    (al_at_c<0>(ea) == int64_t{2}) &&
    (al_at_c<4>(mem) == int64_t{1}) &&
    (al_at_c<3>(mem) == int64_t{8}) &&
    al_equal(dsts, sexp(int64_t{16}))) {
    const auto s = al_at_c<2>(ea);
    const auto d = al_at_c<1>(ea);
    if (al_truthy(ent_p) && ((s == int64_t{11}) || xcl_tcb_hi_p(s))) {
      return xcl_set(st_post, int64_t{88}, xcl_a64_tcb_to_slot(xcl_ea_tcb_off(ea)));
    } else if (al_truthy(rst_p) &&
      (s == int64_t{35}) &&
      (d >= int64_t{0}) &&
      (d < int64_t{120}) &&
      ((d & int64_t{7}) == int64_t{0})) {
      return xcl_set(st_post, int64_t{88}, al_shr(d, int64_t{3}));
    } else {
      return xcl_set(st_post, int64_t{88}, int64_t{-1});
    }
  } else if ((!al_is_null(ea)) &&
    (al_at_c<0>(ea) == int64_t{2}) &&
    (al_at_c<4>(mem) == int64_t{2}) &&
    (al_at_c<3>(mem) == int64_t{8})) {
    const auto s = al_at_c<2>(ea);
    const auto d = al_at_c<1>(ea);
    const auto tag = xcl_rv(st_pre, int64_t{88});
    const auto m0 = xcl_rv(st_post, int64_t{87});
    if (al_truthy(ent_p) &&
      (s == int64_t{35}) &&
      (d >= int64_t{0}) &&
      (d < int64_t{120}) &&
      ((d & int64_t{7}) == int64_t{0}) &&
      al_equal(srcs, sexp(int64_t{16})) &&
      (tag == al_shr(d, int64_t{3}))) {
      const auto m1 = (m0 | al_shl(int64_t{1}, tag));
      return xcl_set(
        st_post,
        int64_t{87},
        al_if(((m1 & int64_t{32767}) == int64_t{32767}), [&]() { return (m1 | int64_t{8388608}); }, [&]() { return m1; })
      );
    } else if ((s == int64_t{11}) || xcl_tcb_hi_p(s)) {
      const auto to = xcl_ea_tcb_off(ea);
      const auto cb = xcl_shim_p8_tcb_bit(sub, to);
      const auto sb = [&]() -> AlVal {
        if (al_truthy(rst_p) &&
          al_equal(srcs, sexp(int64_t{16})) &&
          (tag >= int64_t{0}) &&
          (tag < int64_t{15}) &&
          (to == xcl_a64_tc_slot_tcb(tag))) {
          return al_shl(int64_t{1}, tag);
        } else {
          return int64_t{0};
        }
      }();
      const auto m1 = (m0 | (cb | sb));
      const auto m2 = [&]() -> AlVal {
        if (al_eq(sub, al_sym("exit")) &&
          (xcl_rv(st_pre, int64_t{85}) == int64_t{3}) &&
          ((m1 & int64_t{2102284}) == int64_t{2102284})) {
          return (m1 | int64_t{4194304});
        } else {
          return m1;
        }
      }();
      if (m2 == m0) {
        return st_post;
      } else {
        return xcl_set(st_post, int64_t{87}, m2);
      }
    } else {
      return st_post;
    }
  } else if (xcl_int_in_p(int64_t{16}, dsts) || xcl_int_in_p(int64_t{16}, zd)) {
    return xcl_set(st_post, int64_t{88}, int64_t{-1});
  } else {
    return st_post;
  }
}

/// True when decoded instruction map `im[0..n)` contains an allowlisted call with tag `want-ck`.
[[nodiscard]] bool xcl_shim_has_call_kind_p(auto im, int64_t i, int64_t n, auto want_ck) {
  if (i >= n) {
    return false;
  } else if (al_truthy([&]() -> AlVal {
    const auto ins = al_get(im, i);
    return ((!al_is_null(ins)) && (al_at_c<1>(ins) == int64_t{18}) && al_eq(al_at_c<10>(ins), want_ck));
  }())) {
    return true;
  } else {
    return xcl_shim_has_call_kind_p(im, al_fx_add(i, int64_t{1}), n, want_ck);
  }
}

/// Resolve shim policy (vec pk 0 op-row) using optional precomputed `smap` (`xcl-shim-ops-map`), or nil.
[[nodiscard]] AlVal xcl_shim_policy_with(std::string arch, std::string name, auto smap) {
  if (al_equal(arch, "aarch64") &&
    (al_equal(name, "__xa_a64_tramp_tc_save") || al_equal(name, "__xa_a64_tramp_tc_rest"))) {
    return std::vector<AlVal>{int64_t{7}, int64_t{0}, nullptr};
  } else if (al_equal(arch, "aarch64") && al_equal(name, "__xa_a64_tramp_entry")) {
    return std::vector<AlVal>{int64_t{8}, int64_t{0}, al_sym("entry")};
  } else if (al_equal(arch, "aarch64") && al_equal(name, "__xa_a64_tramp_exit")) {
    return std::vector<AlVal>{int64_t{8}, int64_t{0}, al_sym("exit")};
  } else if (al_equal(arch, "aarch64") && al_equal(name, "__xa_a64_tramp_catch_f")) {
    return std::vector<AlVal>{int64_t{8}, int64_t{0}, al_sym("catch-f")};
  } else if (al_equal(arch, "aarch64") && al_equal(name, "__xa_a64_tramp_catch_r")) {
    return std::vector<AlVal>{int64_t{8}, int64_t{0}, al_sym("catch-r")};
  } else if ((al_len(name) > int64_t{11}) &&
    al_equal(al_sub(name, int64_t{0}, int64_t{11}), "xa_lf_fast_")) {
    const auto row = xcl_shim_op_lookup(al_sub(name, int64_t{11}, al_len(name)), smap);
    if (al_is_null(row)) {
      return nullptr;
    } else {
      return std::vector<AlVal>{int64_t{5}, int64_t{0}, row};
    }
  } else if ((al_len(name) > int64_t{11}) &&
    al_equal(al_sub(name, int64_t{0}, int64_t{11}), "xa_lf_slow_")) {
    const auto row = xcl_shim_op_lookup(al_sub(name, int64_t{11}, al_len(name)), smap);
    if (al_is_null(row)) {
      return nullptr;
    } else {
      return std::vector<AlVal>{int64_t{6}, int64_t{0}, row};
    }
  } else {
    const auto row = xcl_shim_op_lookup(name, smap);
    if (al_is_null(row)) {
      return nullptr;
    } else {
      return std::vector<AlVal>{int64_t{4}, int64_t{0}, row};
    }
  }
}

/// Resolve shim policy (vec pk 0 op-row) for a C-ABI shim or AArch64 TC/outlined trampoline helper, or nil.
[[nodiscard]] AlVal xcl_shim_policy(std::string arch, std::string name) {
  return xcl_shim_policy_with(arch, name, nullptr);
}

/// List of all C-ABI shim symbol names (plus AArch64 TC and outlined trampoline helpers) for default `--ct-leaf` discovery.
[[nodiscard]] AlVal xcl_shim_known_names(std::string arch) {
  return xcl_shim_known_loop(
    xcl_shim_ops(),
    [&]() -> AlVal {
      if (al_equal(arch, "aarch64")) {
        return sexp(
          "__xa_a64_tramp_entry",
          "__xa_a64_tramp_exit",
          "__xa_a64_tramp_catch_f",
          "__xa_a64_tramp_catch_r",
          "__xa_a64_tramp_tc_save",
          "__xa_a64_tramp_tc_rest"
        );
      } else {
        return nullptr;
      }
    }()
  );
}

/// Accumulate `(base xa_lf_fast_<base> xa_lf_slow_<base>)` for every row of `xcl-shim-ops`.
// local
[[nodiscard]] AlVal xcl_shim_known_loop(auto rows, auto acc) {
  if (al_is_null(rows)) {
    return acc;
  } else {
    const auto b = al_head(al_head(rows));
    return xcl_shim_known_loop(
      al_tail(rows),
      al_cons(b, al_cons(al_cat("xa_lf_fast_", b), al_cons(al_cat("xa_lf_slow_", b), acc)))
    );
  }
}

/// True when `v` is a `GLOBAL` pointer (plain `27` or catch-tagged `27 + 64*(ci+1)`).
[[nodiscard]] bool xcl_global_p(int64_t v) {
  return ((v & int64_t{63}) == int64_t{27});
}

/// Extract catch-handler instruction index from a catch-tagged `GLOBAL(ci)`, or -1 if untagged.
[[nodiscard]] int64_t xcl_global_ci(int64_t v) {
  if (xcl_global_p(v) && (v > int64_t{27})) {
    return al_fx_sub(al_shr(v, int64_t{6}), int64_t{1});
  } else {
    return int64_t{-1};
  }
}

/// Tag `GLOBAL` with catch-handler instruction index `ci` (`ci >= 0`).
[[nodiscard]] int64_t xcl_global_with_ci(int64_t ci) {
  return al_fx_add(int64_t{27}, al_fx_mul(int64_t{64}, al_fx_add(ci, int64_t{1})));
}

/// Build a section-scoped reverse map `(addr -> sym-name | 'dup)` over executable symbols in section `want-shndx`
/// (or all executable sections when `want-shndx < 0` on linked ELFs). Collisions record `'dup` fail-closed.
[[nodiscard]] AlVal xcl_addr_sym_map_sec(auto syms, int64_t want_shndx) {
  return al_map_fold([=](auto acc, auto nm, auto e) -> AlVal {
    if (al_is_vec(e) &&
      ((want_shndx < int64_t{0}) || ((al_len(e) > int64_t{3}) && (al_at_c<3>(e) == want_shndx)))) {
      const auto a = al_at_c<1>(e);
      const auto prev = al_get(acc, a);
      const auto nv = [&]() -> AlVal {
        if (al_is_null(prev)) {
          return nm;
        } else if (al_equal(prev, nm)) {
          return nm;
        } else {
          return al_sym("dup");
        }
      }();
      return al_put(acc, a, nv);
    } else {
      return acc;
    }
  }, AlMap{}, syms);
}

/// Backwards-compatible wrapper over `xcl-addr-sym-map-sec` without section filtering.
[[nodiscard]] AlVal xcl_addr_sym_map(auto syms) {
  return xcl_addr_sym_map_sec(syms, int64_t{-1});
}

/// Find section index matching `name` in ELF section header string table with strict bounds checking, or -1.
// local
[[nodiscard]] int64_t xcl_find_sec_named(std::string s, int64_t shoff, int64_t shnum, int64_t shstr_off, int64_t i, std::string name) {
  if (i >= shnum) {
    return int64_t{-1};
  } else {
    const auto noff = al_bytes_u32_at(s, al_fx_add(shoff, al_fx_mul(i, int64_t{64})));
    const auto p = al_fx_add(shstr_off, noff);
    if ((noff >= int64_t{0}) && (p < al_len(s)) && al_equal(xcl_cstr(s, p), name)) {
      return i;
    } else {
      return xcl_find_sec_named(s, shoff, shnum, shstr_off, al_fx_add(i, int64_t{1}), name);
    }
  }
}

/// Collect ALL `SHT_RELA` (and fail-closed `SHT_REL`) sections by their `sh_info` target section index, resolving
/// each `SHT_RELA` section via its own validated `sh_link` `SHT_SYMTAB` and validating all `sh_entsize == 24` fields.
/// Returns `(vec etype sec-map)` where `sec-map[shndx]` is the relocation list, `'bad`, or `'rel-bad`.
[[nodiscard]] AlVal xcl_elf_text_relas(std::string s, int64_t shoff, int64_t shnum, int64_t etype) {
  const auto sym_idx = xcl_find_symtab(s, shoff, int64_t{0}, shnum);
  if (sym_idx < int64_t{0}) {
    return std::vector<AlVal>{etype, AlMap{}};
  } else {
    const auto ssh = xcl_shdr(s, shoff, sym_idx);
    const auto soff = al_at_c<3>(ssh);
    const auto ssz = al_at_c<4>(ssh);
    const auto sent = al_at_c<7>(ssh);
    if ((soff < int64_t{0}) ||
      (ssz < int64_t{0}) ||
      (!(sent == int64_t{24})) ||
      (!(al_mod(ssz, int64_t{24}) == int64_t{0})) ||
      (al_fx_add(soff, ssz) > al_len(s))) {
      return std::vector<AlVal>{etype, al_sym("bad")};
    } else {
      return std::vector<AlVal>{
        etype,
        xcl_elf_sec_relas_loop(s, shoff, shnum, sym_idx, int64_t{0}, AlMap{}),
      };
    }
  }
}

/// Walk all section headers 0..shnum-1, indexing every `SHT_RELA (4)` / `SHT_REL (9)` section by `sh_info` and
/// validating each `SHT_RELA`'s own `sh_link` symbol table and `sh_entsize == 24`.
// local
[[nodiscard]] AlVal xcl_elf_sec_relas_loop(std::string s, int64_t shoff, int64_t shnum, int64_t sym_idx, int64_t i, auto acc) {
  if (i >= shnum) {
    return acc;
  } else {
    const auto sh = xcl_shdr(s, shoff, i);
    const auto sty = al_at_c<0>(sh);
    const auto roff = al_at_c<3>(sh);
    const auto rsz = al_at_c<4>(sh);
    const auto lk = al_at_c<5>(sh);
    const auto info = al_at_c<6>(sh);
    const auto rent = al_at_c<7>(sh);
    if (sty == int64_t{9}) {
      return xcl_elf_sec_relas_loop(
        s,
        shoff,
        shnum,
        sym_idx,
        al_fx_add(i, int64_t{1}),
        al_put(acc, info, al_sym("rel-bad"))
      );
    } else if (sty == int64_t{4}) {
      const auto prev = al_get(acc, info);
      const auto lk_ok = ((lk >= int64_t{0}) && (lk < shnum) && (lk == sym_idx));
      const auto lsh = al_if(al_truthy(lk_ok), [&]() { return xcl_shdr(s, shoff, lk); }, [&]() { return nullptr; });
      const auto l_ok = al_and(
        lk_ok,
        [&]() -> AlVal {
          return ((al_at_c<0>(lsh) == int64_t{2}) &&
            (al_at_c<7>(lsh) == int64_t{24}) &&
            (al_at_c<3>(lsh) >= int64_t{0}) &&
            (al_at_c<4>(lsh) >= int64_t{0}) &&
            (al_mod(al_at_c<4>(lsh), int64_t{24}) == int64_t{0}) &&
            (al_fx_add(al_at_c<3>(lsh), al_at_c<4>(lsh)) <= al_len(s)));
        }
      );
      const auto r_ok = ((rent == int64_t{24}) &&
        (roff >= int64_t{0}) &&
        (rsz >= int64_t{0}) &&
        (al_mod(rsz, int64_t{24}) == int64_t{0}) &&
        (al_fx_add(roff, rsz) <= al_len(s)));
      if (al_eq(prev, al_sym("bad")) ||
        al_eq(prev, al_sym("rel-bad")) ||
        (!al_truthy(l_ok)) ||
        (!al_truthy(r_ok))) {
        return xcl_elf_sec_relas_loop(
          s,
          shoff,
          shnum,
          sym_idx,
          al_fx_add(i, int64_t{1}),
          al_put(acc, info, al_sym("bad"))
        );
      } else {
        const auto rs = xcl_elf_rela_loop(
          s,
          roff,
          al_fx_div(rsz, int64_t{24}),
          al_at_c<3>(lsh),
          al_fx_div(al_at_c<4>(lsh), int64_t{24}),
          int64_t{0},
          nullptr
        );
        return xcl_elf_sec_relas_loop(
          s,
          shoff,
          shnum,
          sym_idx,
          al_fx_add(i, int64_t{1}),
          al_put(acc, info, al_if(al_is_null(prev), [&]() { return rs; }, [&]() { return xav_append_fast(prev, rs); }))
        );
      }
    } else {
      return xcl_elf_sec_relas_loop(s, shoff, shnum, sym_idx, al_fx_add(i, int64_t{1}), acc);
    }
  }
}

/// Scan every `.rela.text` entry safely using `bytes-u32-at` (`r_type`, `r_sym`) and signed `bytes-i64-at` (`r_addend`).
// local
[[nodiscard]] AlVal xcl_elf_rela_loop(std::string s, int64_t roff, int64_t rn, int64_t soff, int64_t sn, int64_t i, auto acc) {
  if (i >= rn) {
    return al_reverse(acc);
  } else {
    const auto e = al_fx_add(roff, al_fx_mul(i, int64_t{24}));
    const auto off = bytes_u64_at(s, e);
    const auto rt = al_bytes_u32_at(s, al_fx_add(e, int64_t{8}));
    const auto si = al_bytes_u32_at(s, al_fx_add(e, int64_t{12}));
    const auto addend = bytes_i64_at(s, al_fx_add(e, int64_t{16}));
    if (!(al_truthy(fixnump(off)) &&
      al_truthy(fixnump(addend)) &&
      (off >= int64_t{0}) &&
      (si >= int64_t{0}) &&
      (si < sn))) {
      return xcl_elf_rela_loop(
        s,
        roff,
        rn,
        soff,
        sn,
        al_fx_add(i, int64_t{1}),
        al_cons(std::vector<AlVal>{int64_t{-1}, rt, int64_t{-1}, int64_t{-1}, int64_t{0}, int64_t{0}}, acc)
      );
    } else {
      const auto se = al_fx_add(soff, al_fx_mul(si, int64_t{24}));
      const auto st_type = (al_at(s, al_fx_add(se, int64_t{4})) & int64_t{15});
      const auto st_shndx = bytes_u16_at(s, al_fx_add(se, int64_t{6}));
      const auto st_val = bytes_u64_at(s, al_fx_add(se, int64_t{8}));
      if (!al_truthy(fixnump(st_val))) {
        return xcl_elf_rela_loop(
          s,
          roff,
          rn,
          soff,
          sn,
          al_fx_add(i, int64_t{1}),
          al_cons(std::vector<AlVal>{off, rt, int64_t{-1}, int64_t{-1}, int64_t{0}, int64_t{0}}, acc)
        );
      } else {
        return xcl_elf_rela_loop(
          s,
          roff,
          rn,
          soff,
          sn,
          al_fx_add(i, int64_t{1}),
          al_cons(std::vector<AlVal>{off, rt, st_type, st_shndx, st_val, addend}, acc)
        );
      }
    }
  }
}

/// Binary search `im[lo..hi]` (strictly sorted by byte offset `ins[11]`) for instruction containing `rel-off`, or -1.
// local
[[nodiscard]] int64_t xcl_find_ins_bsearch(auto im, int64_t lo, int64_t hi, int64_t rel_off) {
  if (lo > hi) {
    return int64_t{-1};
  } else {
    const auto mid = al_shr(al_fx_add(lo, hi), int64_t{1});
    const auto ins = al_get(im, mid);
    const auto ioff = al_at_c<11>(ins);
    const auto ilen = al_at_c<0>(ins);
    if (rel_off < ioff) {
      return xcl_find_ins_bsearch(im, lo, al_fx_sub(mid, int64_t{1}), rel_off);
    } else if (rel_off >= al_fx_add(ioff, ilen)) {
      return xcl_find_ins_bsearch(im, al_fx_add(mid, int64_t{1}), hi, rel_off);
    } else {
      return mid;
    }
  }
}

/// Find the instruction index containing byte offset `rel-off` (`0 <= rel-off < size`) in O(1) exact / O(log N) interior, or -1.
// local
[[nodiscard]] int64_t xcl_find_ins_at_off(auto im, auto om, int64_t n, int64_t rel_off) {
  const auto exact = al_get(om, rel_off);
  if (al_truthy(fixnump(exact))) {
    return exact;
  } else {
    return xcl_find_ins_bsearch(im, int64_t{0}, al_fx_sub(n, int64_t{1}), rel_off);
  }
}

/// Validate EVERY `SHT_RELA` relocation targeting `sym-shndx` overlapping `[addr, addr + size)` in an `ET_REL` object
/// (fail closed on any branch/call relocation, `SHT_REL`, symbol-targeted relocation, or unexpected type) and extract
/// intra-function catch leaders for slow shims (`pk == 6`). Returns `(vec catch-map catch-leaders errs)`.
[[nodiscard]] AlVal xcl_shim_check_relas(auto rel_info, int64_t sym_shndx, auto im, auto om, int64_t n, int64_t addr, int64_t size, std::string arch, int64_t pk, auto asym) {
  if (al_is_null(rel_info) || (!al_is_vec(rel_info))) {
    return std::vector<AlVal>{AlMap{}, nullptr, nullptr};
  } else {
    const auto etype = al_at_c<0>(rel_info);
    const auto sec_map = al_at_c<1>(rel_info);
    if (!(etype == int64_t{1})) {
      return std::vector<AlVal>{AlMap{}, nullptr, nullptr};
    } else if (al_eq(sec_map, al_sym("bad"))) {
      return std::vector<AlVal>{
        AlMap{},
        nullptr,
        al_list(": corrupt relocation/symtab section in ET_REL object"),
      };
    } else if (sym_shndx < int64_t{0}) {
      return std::vector<AlVal>{AlMap{}, nullptr, nullptr};
    } else {
      const auto relas = al_get(sec_map, sym_shndx);
      if (al_eq(relas, al_sym("bad"))) {
        return std::vector<AlVal>{
          AlMap{},
          nullptr,
          al_list(": corrupt SHT_RELA section in ET_REL object"),
        };
      } else if (al_eq(relas, al_sym("rel-bad"))) {
        return std::vector<AlVal>{
          AlMap{},
          nullptr,
          al_list(": unsupported SHT_REL section targeting shim section (fail closed)"),
        };
      } else {
        return xcl_shim_rela_loop(
          relas,
          sym_shndx,
          im,
          om,
          n,
          addr,
          al_fx_add(addr, size),
          arch,
          pk,
          asym,
          AlMap{},
          AlMap{},
          nullptr,
          nullptr
        );
      }
    }
  }
}

/// Conservative byte width patched by ELF64 relocation type `rt` on `arch` (used for boundary-overlap detection).
// local
[[nodiscard]] int64_t xcl_rela_patch_width(std::string arch, int64_t rt) {
  if (rt == int64_t{0}) {
    return int64_t{0};
  } else if (al_equal(arch, "aarch64")) {
    if ((rt == int64_t{258}) ||
      (rt == int64_t{262}) ||
      ((rt >= int64_t{273}) && (rt <= int64_t{313}))) {
      return int64_t{4};
    } else {
      return int64_t{8};
    }
  } else if ((rt == int64_t{14}) || (rt == int64_t{15})) {
    return int64_t{1};
  } else if ((rt == int64_t{12}) || (rt == int64_t{13})) {
    return int64_t{2};
  } else if ((rt == int64_t{2}) ||
    (rt == int64_t{3}) ||
    (rt == int64_t{4}) ||
    (rt == int64_t{9}) ||
    (rt == int64_t{10}) ||
    (rt == int64_t{11}) ||
    (rt == int64_t{41}) ||
    (rt == int64_t{42})) {
    return int64_t{4};
  } else {
    return int64_t{8};
  }
}

/// True when relocation `(rt, st-ty, st-sh)` at symbol-relative offset `rel-off` patches the exact allowed operand field
/// of decoded instruction `ins` (`ioff..ioff+ilen`) without straddling instructions or touching opcodes.
// local
[[nodiscard]] bool xcl_shim_rela_field_ok_p(bool a64, int64_t rt, int64_t st_ty, int64_t st_sh, int64_t text_idx, int64_t rel_off, int64_t pwid, auto ins) {
  if (al_is_null(ins) || (!(st_ty == int64_t{3}))) {
    return false;
  } else {
    const auto op = al_at_c<1>(ins);
    const auto mem = al_at_c<4>(ins);
    const auto txt = al_at_c<6>(ins);
    const auto ioff = al_at_c<11>(ins);
    const auto ilen = al_at_c<0>(ins);
    return ((rel_off >= ioff) &&
      (al_fx_add(rel_off, pwid) <= al_fx_add(ioff, ilen)) &&
      al_truthy([&]() -> AlVal {
        if (a64) {
          return ((rel_off == ioff) &&
            (ilen == int64_t{4}) &&
            (((rt == int64_t{275}) && (op == int64_t{12}) && al_equal(txt, "adrp")) ||
              ((rt == int64_t{277}) && (op == int64_t{11}) && al_equal(txt, "add"))));
        } else {
          return ((rt == int64_t{2}) &&
            (pwid == int64_t{4}) &&
            (rel_off == al_fx_sub(al_fx_add(ioff, ilen), int64_t{4})) &&
            (!al_is_null(mem)) &&
            (al_at_c<0>(mem) == int64_t{-2}) &&
            ((op == int64_t{12}) || (op == int64_t{1}) || ((op == int64_t{0}) && al_equal(txt, "mov"))) &&
            ((!(st_sh == text_idx)) || (op == int64_t{12})));
        }
      }()));
  }
}

/// Fold `SHT_RELA` records whose patch span `[roff, roff+pwid)` overlaps `[addr, end)`, validating each relocation.
// local
[[nodiscard]] AlVal xcl_shim_rela_loop(auto relas, int64_t text_idx, auto im, auto om, int64_t n, int64_t addr, int64_t end, std::string arch, int64_t pk, auto asym, auto cm, auto lset, auto leaders, auto errs) {
  if (al_is_null(relas)) {
    return std::vector<AlVal>{cm, leaders, al_reverse(errs)};
  } else {
    const auto r = al_head(relas);
    const auto roff = al_at_c<0>(r);
    const auto rt = al_at_c<1>(r);
    const auto st_ty = al_at_c<2>(r);
    const auto st_sh = al_at_c<3>(r);
    const auto st_val = al_at_c<4>(r);
    const auto addend = al_at_c<5>(r);
    const auto pwid = xcl_rela_patch_width(arch, rt);
    const auto rend = al_if((roff < int64_t{0}), [&]() { return int64_t{-1}; }, [&]() { return al_fx_add(roff, pwid); });
    if (roff < int64_t{0}) {
      return xcl_shim_rela_loop(
        al_tail(relas),
        text_idx,
        im,
        om,
        n,
        addr,
        end,
        arch,
        pk,
        asym,
        cm,
        lset,
        leaders,
        al_cons(": malformed SHT_RELA entry (out-of-range offset/sym/addend)", errs)
      );
    } else if ((pwid <= int64_t{0}) || (roff >= end) || (rend <= addr)) {
      return xcl_shim_rela_loop(
        al_tail(relas),
        text_idx,
        im,
        om,
        n,
        addr,
        end,
        arch,
        pk,
        asym,
        cm,
        lset,
        leaders,
        errs
      );
    } else if ((roff < addr) || (rend > end)) {
      return xcl_shim_rela_loop(
        al_tail(relas),
        text_idx,
        im,
        om,
        n,
        addr,
        end,
        arch,
        pk,
        asym,
        cm,
        lset,
        leaders,
        al_cons(al_cat(": SHT_RELA patch span [0x", xcl_hex(roff), "..0x", xcl_hex(rend), ") partially overlaps audited symbol boundary"), errs)
      );
    } else {
      const auto rel_off = al_fx_sub(roff, addr);
      const auto ii = xcl_find_ins_at_off(im, om, n, rel_off);
      const auto ins = al_if((ii >= int64_t{0}), [&]() { return al_get(im, ii); }, [&]() { return nullptr; });
      const auto op = al_if(al_is_null(ins), [&]() { return int64_t{-1}; }, [&]() { return al_at_c<1>(ins); });
      const auto a64 = al_equal(arch, "aarch64");
      const auto kind_ok = xcl_shim_rela_field_ok_p(al_truthy(a64), rt, st_ty, st_sh, text_idx, rel_off, pwid, ins);
      if (!al_truthy(kind_ok)) {
        return xcl_shim_rela_loop(
          al_tail(relas),
          text_idx,
          im,
          om,
          n,
          addr,
          end,
          arch,
          pk,
          asym,
          cm,
          lset,
          leaders,
          al_cons(al_cat("+0x", xcl_hex(rel_off), ": forbidden or unmodeled SHT_RELA relocation (type ", al_str(rt), ", sym-type ", al_str(st_ty), ") on op ", al_str(op)), errs)
        );
      } else if (st_sh == text_idx) {
        const auto tgt = al_if(al_truthy(a64), [&]() { return al_fx_add(st_val, addend); }, [&]() { return al_fx_add(al_fx_add(st_val, addend), int64_t{4}); });
        const auto tnm = al_if(al_is_null(asym), [&]() { return nullptr; }, [&]() { return al_get(asym, tgt); });
        const auto in_fn = ((tgt > addr) && (tgt < end));
        const auto ti = al_if(al_truthy(in_fn), [&]() { return al_get(om, al_fx_sub(tgt, addr)); }, [&]() { return nullptr; });
        if (!((pk == int64_t{6}) || (pk == int64_t{8}))) {
          return xcl_shim_rela_loop(
            al_tail(relas),
            text_idx,
            im,
            om,
            n,
            addr,
            end,
            arch,
            pk,
            asym,
            cm,
            lset,
            leaders,
            al_cons(al_cat("+0x", xcl_hex(rel_off), ": .text relocation forbidden outside slow shim"), errs)
          );
        } else if (al_truthy(in_fn) && (!al_is_null(ti))) {
          const auto seen_p = al_has(lset, ti);
          return xcl_shim_rela_loop(
            al_tail(relas),
            text_idx,
            im,
            om,
            n,
            addr,
            end,
            arch,
            pk,
            asym,
            al_put(cm, ii, ti),
            al_if(al_truthy(seen_p), [&]() { return lset; }, [&]() { return al_put(lset, ti, true); }),
            al_if(al_truthy(seen_p), [&]() { return leaders; }, [&]() { return al_cons(ti, leaders); }),
            errs
          );
        } else if (al_equal(tnm, "rt_bad_ret")) {
          return xcl_shim_rela_loop(
            al_tail(relas),
            text_idx,
            im,
            om,
            n,
            addr,
            end,
            arch,
            pk,
            asym,
            cm,
            lset,
            leaders,
            errs
          );
        } else {
          return xcl_shim_rela_loop(
            al_tail(relas),
            text_idx,
            im,
            om,
            n,
            addr,
            end,
            arch,
            pk,
            asym,
            cm,
            lset,
            leaders,
            al_cons(al_cat("+0x", xcl_hex(rel_off), ": unallowlisted .text relocation target 0x", xcl_hex(tgt)), errs)
          );
        }
      } else {
        return xcl_shim_rela_loop(
          al_tail(relas),
          text_idx,
          im,
          om,
          n,
          addr,
          end,
          arch,
          pk,
          asym,
          cm,
          lset,
          leaders,
          errs
        );
      }
    }
  }
}

/// Arity (`nargs` in {1, 3, 4, 5, 6, 7, 8, 9, 11, 12}) of a fast or slow C-ABI crypto shim policy `pol`, or 0.
[[nodiscard]] int64_t xcl_shim_nargs(auto pol) {
  const auto pk = al_at_c<0>(pol);
  if (((pk == int64_t{5}) || (pk == int64_t{6})) &&
    (al_len(pol) > int64_t{2}) &&
    (!al_is_null(al_at_c<2>(pol)))) {
    return al_nth(int64_t{3}, al_at_c<2>(pol));
  } else {
    return int64_t{0};
  }
}

/// True when an incoming stack-arg read over `[lo, end)` is inside the exact caller stack-arg window for `pol`.
[[nodiscard]] bool xcl_shim_stack_arg_ok_p(std::string arch, auto pol, int64_t lo, int64_t end) {
  const auto na = xcl_shim_nargs(pol);
  if (al_equal(arch, "aarch64")) {
    return ((na > int64_t{8}) &&
      (lo >= int64_t{0}) &&
      (end <= al_fx_mul(int64_t{8}, al_fx_sub(na, int64_t{8}))) &&
      ((lo & int64_t{7}) == int64_t{0}) &&
      ((al_fx_sub(end, lo) == int64_t{8}) || (al_fx_sub(end, lo) == int64_t{16})));
  } else {
    return ((na > int64_t{6}) &&
      (lo >= int64_t{8}) &&
      (end <= al_fx_add(int64_t{8}, al_fx_mul(int64_t{8}, al_fx_sub(na, int64_t{6})))) &&
      ((lo & int64_t{7}) == int64_t{0}) &&
      (al_fx_sub(end, lo) == int64_t{8}));
  }
}

/// Check whether an external branch (`op` in 3..5) to symbol `tnm` is exact-allowlisted for `pol`.
/// Returns -2 (allowed external transfer checking balanced sp + zero secrets), -3 (noreturn trap), or -1 (reject).
[[nodiscard]] int64_t xcl_shim_ext_branch_kind(auto pol, int64_t op, auto tnm) {
  const auto pk = al_at_c<0>(pol);
  const auto row = al_if((al_len(pol) > int64_t{2}), [&]() { return al_at_c<2>(pol); }, [&]() { return nullptr; });
  if (al_is_null(tnm) || (!al_is_str(tnm)) || (pk < int64_t{4})) {
    return int64_t{-1};
  } else if ((pk == int64_t{4}) &&
    ((op == int64_t{3}) || (op == int64_t{4})) &&
    (!al_is_null(row)) &&
    al_equal(tnm, al_cat("xa_lf_slow_", al_nth(int64_t{0}, row)))) {
    return int64_t{-2};
  } else if ((pk == int64_t{5}) &&
    (op == int64_t{5}) &&
    (!al_is_null(row)) &&
    (al_nth(int64_t{3}, row) <= int64_t{6}) &&
    al_equal(tnm, al_nth(int64_t{1}, row))) {
    return int64_t{-2};
  } else if (((pk == int64_t{6}) || (pk == int64_t{8})) && al_equal(tnm, "rt_err_catch_depth")) {
    return int64_t{-3};
  } else {
    return int64_t{-1};
  }
}

/// Check whether a direct `call`/`bl` to symbol `tnm` is exact-allowlisted for `pol`, returning its summary tag or nil.
/// Distinguishes AEAD `*_open` exports (`'export-open`), integer unboxing (`'ffi-unbox`), and AArch64 outlined helpers.
[[nodiscard]] AlVal xcl_shim_call_kind(std::string arch, auto pol, auto tnm) {
  const auto pk = al_at_c<0>(pol);
  const auto row = al_if((al_len(pol) > int64_t{2}), [&]() { return al_at_c<2>(pol); }, [&]() { return nullptr; });
  if (al_is_null(tnm) || (!al_is_str(tnm))) {
    return nullptr;
  } else if ((pk == int64_t{5}) &&
    (!al_is_null(row)) &&
    (al_nth(int64_t{3}, row) > int64_t{6}) &&
    al_equal(tnm, al_nth(int64_t{1}, row))) {
    return al_sym("rt-zc");
  } else if ((pk == int64_t{8}) && al_equal(arch, "aarch64")) {
    const auto sub = al_if((al_len(pol) > int64_t{2}), [&]() { return al_at_c<2>(pol); }, [&]() { return nullptr; });
    if (al_eq(sub, al_sym("entry"))) {
      return nullptr;
    } else if (al_equal(tnm, "__xa_a64_tramp_tc_rest") &&
      (al_eq(sub, al_sym("exit")) || al_eq(sub, al_sym("catch-r")))) {
      return al_sym("tc-rest");
    } else if ((al_equal(tnm, "rt_ffi_set_last_err_val") || al_equal(tnm, "rt_ffi_set_last_err_val_h")) &&
      (al_eq(sub, al_sym("catch-f")) || al_eq(sub, al_sym("catch-r")))) {
      return al_sym("cleanup-err");
    } else if (al_equal(tnm, "rt_arena_unwind_to_depth") &&
      (al_eq(sub, al_sym("catch-f")) || al_eq(sub, al_sym("catch-r")))) {
      return al_sym("cleanup-arena");
    } else if (al_equal(tnm, "rt_ffi_cleanup_unwind")) {
      return al_sym("cleanup-unw");
    } else if (al_equal(tnm, "rt_lib_exit_maybe_trim") && al_eq(sub, al_sym("exit"))) {
      return al_sym("cleanup-trim");
    } else {
      return nullptr;
    }
  } else if (!(pk == int64_t{6})) {
    return nullptr;
  } else if (al_equal(tnm, "rt_lib_enter") || al_equal(tnm, "rt_lib_attach_tc")) {
    return al_sym("tc-init");
  } else if (al_equal(arch, "aarch64") && al_equal(tnm, "__xa_a64_tramp_tc_save")) {
    return al_sym("tc-save");
  } else if (al_equal(arch, "aarch64") && al_equal(tnm, "__xa_a64_tramp_tc_rest")) {
    return al_sym("tc-rest");
  } else if (al_equal(arch, "aarch64") && al_equal(tnm, "__xa_a64_tramp_entry")) {
    return al_sym("tramp-entry");
  } else if (al_equal(arch, "aarch64") && al_equal(tnm, "__xa_a64_tramp_exit")) {
    return al_sym("tramp-exit");
  } else if (al_equal(arch, "aarch64") && al_equal(tnm, "__xa_a64_tramp_catch_f")) {
    return al_sym("tramp-catch-f");
  } else if (al_equal(arch, "aarch64") && al_equal(tnm, "__xa_a64_tramp_catch_r")) {
    return al_sym("tramp-catch-r");
  } else if (al_equal(tnm, "rt_ffi_u64_to_val") || al_equal(tnm, "rt_ffi_i64_to_val")) {
    return al_sym("ffi-box");
  } else if (al_equal(tnm, "rt_ffi_val_to_i64")) {
    return al_sym("ffi-unbox");
  } else if ((!al_is_null(row)) && al_equal(tnm, al_nth(int64_t{2}, row))) {
    if (al_truthy(xav_str_ends_with_p(tnm, "-open")) ||
      al_truthy(xav_str_ends_with_p(tnm, "-open-noclobb"))) {
      return al_sym("export-open");
    } else {
      return al_sym("export");
    }
  } else if (al_equal(tnm, "rt_ffi_set_last_err_val") || al_equal(tnm, "rt_ffi_set_last_err_val_h")) {
    return al_sym("cleanup-err");
  } else if (al_equal(tnm, "rt_arena_unwind_to_depth")) {
    return al_sym("cleanup-arena");
  } else if (al_equal(tnm, "rt_ffi_cleanup_unwind")) {
    return al_sym("cleanup-unw");
  } else {
    return nullptr;
  }
}

/// Fast integer membership in short register-key list `xs` (zero generic `equal` dispatch).
[[nodiscard]] bool xcl_int_in_p(int64_t x, auto xs) {
  if (al_is_null(xs)) {
    return false;
  } else if (al_head(xs) == x) {
    return true;
  } else {
    return xcl_int_in_p(x, al_tail(xs));
  }
}

/// True when any element of `xs` equals `a` or `b`.
// local
[[nodiscard]] bool xcl_int_in2_p(int64_t a, int64_t b, auto xs) {
  if (al_is_null(xs)) {
    return false;
  } else if ((al_head(xs) == a) || (al_head(xs) == b)) {
    return true;
  } else {
    return xcl_int_in2_p(a, b, al_tail(xs));
  }
}

/// Check TC-free register discipline on `pk in {4, 5}`: forbid ALL reads, writes, or memory references of
/// `r15` (x86-64) or `x28`/`x18` (AArch64) with zero temporary list allocation.
[[nodiscard]] AlVal xcl_shim_tc_reg_err(std::string arch, int64_t pk, auto ins) {
  if (!((pk == int64_t{4}) || (pk == int64_t{5}))) {
    return nullptr;
  } else {
    const auto mem = al_at_c<4>(ins);
    const auto ds = al_at_c<2>(ins);
    const auto ss = al_at_c<3>(ins);
    if (al_equal(arch, "aarch64")) {
      if (xcl_int_in2_p(int64_t{28}, int64_t{18}, ds) ||
        xcl_int_in2_p(int64_t{28}, int64_t{18}, ss) ||
        ((!al_is_null(mem)) &&
          ((al_at_c<0>(mem) == int64_t{28}) ||
            (al_at_c<0>(mem) == int64_t{18}) ||
            (al_at_c<1>(mem) == int64_t{28}) ||
            (al_at_c<1>(mem) == int64_t{18})))) {
        return "TC-free shim must not read or write x28/x18";
      } else {
        return nullptr;
      }
    } else if (xcl_int_in_p(int64_t{15}, ds) ||
      xcl_int_in_p(int64_t{15}, ss) ||
      ((!al_is_null(mem)) &&
        ((al_at_c<0>(mem) == int64_t{15}) || (al_at_c<1>(mem) == int64_t{15})))) {
      return "TC-free shim must not read or write r15";
    } else {
      return nullptr;
    }
  }
}

/// Check register-preservation write-set contract on `pk == 7` (`x16/x17/flags`) and `pk == 8` `'entry`
/// (`x9..x12/x16/x17/flags`, matching caller `'tramp-entry` clobber summary) with zero list allocation.
[[nodiscard]] AlVal xcl_shim_tc_helper_err(auto pol, auto ins) {
  const auto pk = al_at_c<0>(pol);
  const auto sub = al_if((al_len(pol) > int64_t{2}), [&]() { return al_at_c<2>(pol); }, [&]() { return nullptr; });
  const auto ds = al_at_c<2>(ins);
  const auto zd = al_if(al_is_null(al_at_c<8>(ins)), [&]() { return nullptr; }, [&]() { return al_at_c<8>(ins); });
  if (pk == int64_t{7}) {
    if (xcl_shim_dsts_p7_ok(ds) && xcl_shim_dsts_p7_ok(zd)) {
      return nullptr;
    } else {
      return "TC save/restore helper must only write x16/x17/flags";
    }
  } else if ((pk == int64_t{8}) && al_eq(sub, al_sym("entry"))) {
    if (xcl_shim_dsts_p8e_ok(ds) && xcl_shim_dsts_p8e_ok(zd)) {
      return nullptr;
    } else {
      return "outlined tramp entry helper must only write x9..x12/x16/x17/flags";
    }
  } else {
    return nullptr;
  }
}

/// True when every destination key in `ds` is in `{16, 17, 80}`.
// local
[[nodiscard]] bool xcl_shim_dsts_p7_ok(auto ds) {
  if (al_is_null(ds)) {
    return true;
  } else if (al_truthy([&]() -> AlVal {
    const auto k = al_head(ds);
    return ((k == int64_t{16}) || (k == int64_t{17}) || (k == int64_t{80}));
  }())) {
    return xcl_shim_dsts_p7_ok(al_tail(ds));
  } else {
    return false;
  }
}

/// True when every destination key in `ds` is in `{9, 10, 11, 12, 16, 17, 80}`.
// local
[[nodiscard]] bool xcl_shim_dsts_p8e_ok(auto ds) {
  if (al_is_null(ds)) {
    return true;
  } else if (al_truthy([&]() -> AlVal {
    const auto k = al_head(ds);
    return (((k >= int64_t{9}) && (k <= int64_t{12})) ||
      (k == int64_t{16}) ||
      (k == int64_t{17}) ||
      (k == int64_t{80}));
  }())) {
    return xcl_shim_dsts_p8e_ok(al_tail(ds));
  } else {
    return false;
  }
}

/// Check whether falling off the end of symbol `sym` at `addr + size` is allowed (only `alien_<op>` -> `xa_lf_fast_<op>`).
[[nodiscard]] bool xcl_shim_fallthrough_ok_p(auto cx) {
  const auto pol = al_get(cx, "pol");
  const auto pk = al_at_c<0>(pol);
  const auto row = al_if((al_len(pol) > int64_t{2}), [&]() { return al_at_c<2>(pol); }, [&]() { return nullptr; });
  const auto asym = al_get(cx, "asym");
  return ((pk == int64_t{4}) &&
    (!al_is_null(row)) &&
    (al_is_null(asym) ||
      al_equal(al_get(asym, al_fx_add(al_get(cx, "addr"), al_get(cx, "size"))), al_cat("xa_lf_fast_", al_nth(int64_t{0}, row)))));
}

/// Apply a caller-saved register clobber set (setting each key to `15` = UNDEF/clobbered) after an allowlisted call.
// local
[[nodiscard]] AlVal xcl_shim_clobber(auto st, auto ks) {
  if (al_is_null(ks)) {
    return st;
  } else {
    return xcl_shim_clobber(xcl_set(st, al_head(ks), int64_t{15}), al_tail(ks));
  }
}

/// Check that none of `ks` hold a secret (`2`), clobbered (`15`), or (unless allowed) verdict (`22`/`30`) before a call.
// local
[[nodiscard]] bool xcl_shim_arg_bad_p(auto st, auto ks, bool allow_vd) {
  if (al_is_null(ks)) {
    return false;
  } else if (al_truthy([&]() -> AlVal {
    const auto v = xcl_rv(st, al_head(ks));
    return al_or(
      (v == int64_t{2}),
      [&]() -> AlVal {
        return al_or((v == int64_t{15}), [&]() -> AlVal { return ((!allow_vd) && xcl_verdict_p(v)); });
      }
    );
  }())) {
    return true;
  } else {
    return xcl_shim_arg_bad_p(st, al_tail(ks), allow_vd);
  }
}

/// All caller-saved GPRs + vector registers + flags for SysV x86-64 or AAPCS64.
// local
[[nodiscard]] AlVal xcl_shim_call_clob(bool a64) {
  if (a64) {
    return xav_append_fast(
      sexp(
        int64_t{0},
        int64_t{1},
        int64_t{2},
        int64_t{3},
        int64_t{4},
        int64_t{5},
        int64_t{6},
        int64_t{7},
        int64_t{8},
        int64_t{9},
        int64_t{10},
        int64_t{11},
        int64_t{12},
        int64_t{13},
        int64_t{14},
        int64_t{15},
        int64_t{16},
        int64_t{17},
        int64_t{30},
        int64_t{80}
      ),
      xav_append_fast(
        xcl_range(int64_t{32}, int64_t{40}, nullptr),
        xcl_range(int64_t{48}, int64_t{64}, nullptr)
      )
    );
  } else {
    return xav_append_fast(
      sexp(
        int64_t{0},
        int64_t{1},
        int64_t{2},
        int64_t{6},
        int64_t{7},
        int64_t{8},
        int64_t{9},
        int64_t{10},
        int64_t{11},
        int64_t{80}
      ),
      xcl_range(int64_t{16}, int64_t{80}, nullptr)
    );
  }
}

/// Invalidate all frame cells (`c >= 0`) strictly below `sp-off` across a call (no red zone survives a call;
/// when `sp-ok` is false, drop all frame cells `c >= 0`). Preserves negative metadata cells `-1..-3` unless `-3` is below SP.
// local
[[nodiscard]] AlVal xcl_shim_kill_below_sp(auto st, bool sp_ok, int64_t sp_off) {
  const auto cm = al_at_c<1>(st);
  const auto cm1 = [&]() -> AlVal {
    if (al_len(cm) == int64_t{0}) {
      return cm;
    } else {
      return al_map_fold([=](auto acc, int64_t c, int64_t v) -> AlVal {
        if ((c >= int64_t{0}) && ((!sp_ok) || (xcl_coff(c) < sp_off))) {
          return al_del(acc, c);
        } else if ((c == int64_t{-3}) && ((!sp_ok) || ((xcl_k(v) == int64_t{5}) && (xcl_splo(v) < sp_off)))) {
          return al_del(acc, int64_t{-3});
        } else {
          return acc;
        }
      }, cm, cm);
    }
  }();
  return std::vector<AlVal>{al_at_c<0>(st), cm1};
}

/// Exact argument register keys read by a C-ABI export (`nargs` in {1, 3, 4, 5, 6, 7, 8, 9, 11, 12}).
// local
[[nodiscard]] AlVal xcl_shim_export_arg_regs(bool a64, auto pol) {
  const auto na = xcl_shim_nargs(pol);
  if (na == int64_t{1}) {
    if (a64) {
      return sexp(int64_t{0});
    } else {
      return sexp(int64_t{7});
    }
  } else if (na == int64_t{3}) {
    if (a64) {
      return sexp(int64_t{0}, int64_t{1}, int64_t{2});
    } else {
      return sexp(int64_t{7}, int64_t{6}, int64_t{2});
    }
  } else if (na == int64_t{4}) {
    if (a64) {
      return sexp(int64_t{0}, int64_t{1}, int64_t{2}, int64_t{3});
    } else {
      return sexp(int64_t{7}, int64_t{6}, int64_t{2}, int64_t{1});
    }
  } else if (na == int64_t{5}) {
    if (a64) {
      return sexp(int64_t{0}, int64_t{1}, int64_t{2}, int64_t{3}, int64_t{4});
    } else {
      return sexp(int64_t{7}, int64_t{6}, int64_t{2}, int64_t{1}, int64_t{8});
    }
  } else if (na == int64_t{6}) {
    if (a64) {
      return sexp(int64_t{0}, int64_t{1}, int64_t{2}, int64_t{3}, int64_t{4}, int64_t{5});
    } else {
      return sexp(int64_t{7}, int64_t{6}, int64_t{2}, int64_t{1}, int64_t{8}, int64_t{9});
    }
  } else if (na == int64_t{7}) {
    if (a64) {
      return sexp(int64_t{0}, int64_t{1}, int64_t{2}, int64_t{3}, int64_t{4}, int64_t{5}, int64_t{6});
    } else {
      return sexp(int64_t{7}, int64_t{6}, int64_t{2}, int64_t{1}, int64_t{8}, int64_t{9});
    }
  } else {
    if (a64) {
      return sexp(
        int64_t{0},
        int64_t{1},
        int64_t{2},
        int64_t{3},
        int64_t{4},
        int64_t{5},
        int64_t{6},
        int64_t{7}
      );
    } else {
      return sexp(int64_t{7}, int64_t{6}, int64_t{2}, int64_t{1}, int64_t{8}, int64_t{9});
    }
  }
}

/// Mark ONLY the 5 fast-path slots `{16, 24, 80, 96, 128}` of `TC_SAVE_BUF` `[lo, lo+136)` public `1` and record
/// the entry-called save-buffer base token in cell `-3` (leaving the 96 unwritten bytes absent/secret fail-closed).
// local
[[nodiscard]] AlVal xcl_shim_tramp_entry_st(auto st, int64_t lo, int64_t fpv, int64_t sp, int64_t ci_f, int64_t ci_r) {
  const auto st0 = xav_list_fold(
    [=](auto acc, int64_t off) -> AlVal {
      const auto a = al_fx_add(lo, off);
      return xcl_cstore(
        acc,
        xcl_ckey(a),
        xcl_ckey(al_fx_add(a, int64_t{7})),
        a,
        al_fx_add(a, int64_t{8}),
        int64_t{1},
        true
      );
    },
    st,
    sexp(int64_t{16}, int64_t{24}, int64_t{80}, int64_t{96}, int64_t{128})
  );
  const auto st1 = xcl_cput(
    xcl_cput(xcl_cput(st0, int64_t{-1}, fpv), int64_t{-2}, sp),
    int64_t{-3},
    xcl_spv(lo, lo)
  );
  return xcl_set(xcl_set(st1, int64_t{86}, ci_f), int64_t{88}, ci_r);
}

/// True when `[lo, lo+120)` and `[lo+128, lo+136)` (excluding caller's `ret_off` at `[lo+120, lo+128)`) match the
/// active `'tramp-entry` token in cell `-3`, have all 5 fast-path slots public, and hold no secret/clobbered/verdict cells.
// local
[[nodiscard]] bool xcl_shim_tramp_exit_ok(auto st, int64_t lo) {
  return ((al_map_get_or(al_at_c<1>(st), int64_t{-3}, int64_t{-1}) == xcl_spv(lo, lo)) &&
    al_truthy(xav_list_all_p(
      [=](int64_t off) -> bool {
        const auto cj = xcl_cjoin_range(
          st,
          xcl_ckey(al_fx_add(lo, off)),
          xcl_ckey(al_fx_add(lo, al_fx_add(off, int64_t{7}))),
          int64_t{1}
        );
        return ((!(cj == int64_t{2})) && (!(cj == int64_t{15})) && (!xcl_verdict_p(cj)));
      },
      sexp(int64_t{16}, int64_t{24}, int64_t{80}, int64_t{96}, int64_t{128})
    )) &&
    al_truthy(al_map_fold([=](bool ok, int64_t c, int64_t v) -> bool {
      return (ok &&
        al_truthy([&]() -> AlVal {
          if (((c >= xcl_ckey(lo)) && (c <= xcl_ckey(al_fx_add(lo, int64_t{119})))) ||
            ((c >= xcl_ckey(al_fx_add(lo, int64_t{128}))) &&
              (c <= xcl_ckey(al_fx_add(lo, int64_t{135}))))) {
            return ((!(v == int64_t{2})) && (!(v == int64_t{15})) && (!xcl_verdict_p(v)));
          } else {
            return true;
          }
        }()));
    }, true, al_at_c<1>(st))));
}

/// Execute an allowlisted direct `call`/`bl` (`op == 18`) inside a fast or slow shim: returns `(cons st1 errs)`.
/// Invalidates caller stack cells below call-site SP, sets clobbered caller-saved regs to `15` (UNDEF), preserves
/// secret verdict taint (`30`->`22`) across `'export-open`/`'ffi-unbox`, enforces exact args & `st[87]` progress.
[[nodiscard]] AlVal xcl_shim_step_call(auto st, auto ins, auto cx) {
  const auto arch = al_get(cx, "arch");
  const auto a64 = al_equal(arch, "aarch64");
  const auto pol = al_get(cx, "pol");
  const auto pk = al_at_c<0>(pol);
  const auto ck = al_at_c<10>(ins);
  const auto clob = xcl_shim_call_clob(al_truthy(a64));
  const auto sp_k = (al_truthy(a64) ? int64_t{31} : int64_t{4});
  const auto sp = xcl_rv(st, sp_k);
  const auto sp_off = al_if((xcl_k(sp) == int64_t{5}), [&]() { return xcl_splo(sp); }, [&]() { return int64_t{1}; });
  const auto sp_ok = ((xcl_k(sp) == int64_t{5}) &&
    (sp_off == xcl_sphi(sp)) &&
    (sp_off <= int64_t{0}) &&
    ((sp_off & int64_t{15}) == (al_truthy(a64) ? int64_t{0} : int64_t{8})));
  const auto cs = xcl_sec_cells(st);
  const auto vec_ks = xcl_sec_keys(st, al_at_c<2>(al_get(cx, "av")), nullptr);
  const auto gpr_ks = xcl_sec_keys(
    st,
    xcl_range(
      int64_t{0},
      (al_truthy(a64) ? int64_t{31} : int64_t{16}),
      al_list(int64_t{80})
    ),
    nullptr
  );
  const auto e0 = [&]() -> AlVal {
    if (!al_truthy(sp_ok)) {
      return al_list("call with untracked, positive, or misaligned stack pointer");
    } else if (!al_is_null(cs)) {
      return al_list("secret left on stack across shim call");
    } else if (!al_is_null(vec_ks)) {
      return al_list("secret left in vector register across shim call");
    } else if (!al_is_null(gpr_ks)) {
      return al_list("secret left in GPR/flags across shim call");
    } else {
      return nullptr;
    }
  }();
  const auto st_k = xcl_shim_kill_below_sp(st, al_truthy(sp_ok), sp_off);
  if (al_eq(ck, al_sym("rt-zc"))) {
    const auto argk = (al_truthy(a64) ? int64_t{0} : int64_t{7});
    const auto av = xcl_rv(st, argk);
    const auto lo = al_if((xcl_k(av) == int64_t{5}), [&]() { return xcl_splo(av); }, [&]() { return int64_t{1}; });
    const auto csz = al_fx_mul(int64_t{8}, xcl_shim_nargs(pol));
    const auto ctx_ok = al_and(
      (csz > int64_t{0}),
      [&]() -> AlVal {
        return al_and(
          (xcl_k(av) == int64_t{5}),
          [&]() -> AlVal {
            return al_and(
              (xcl_splo(av) == xcl_sphi(av)),
              [&]() -> AlVal {
                return al_and(
                  sp_ok,
                  [&]() -> AlVal {
                    return ((lo >= sp_off) &&
                      (al_fx_add(lo, csz) <= int64_t{0}) &&
                      ((lo & int64_t{3}) == int64_t{0}) &&
                      (xcl_k(
                        xcl_cjoin_range(
                          st_k,
                          xcl_ckey(lo),
                          xcl_ckey(al_fx_add(lo, al_fx_sub(csz, int64_t{1}))),
                          int64_t{1}
                        )
                      ) == int64_t{1}));
                  }
                );
              }
            );
          }
        );
      }
    );
    const auto e1 = al_if(al_truthy(ctx_ok), [&]() { return e0; }, [&]() { return al_cons(al_cat("untracked, out-of-frame, frame-aliasing, or uninitialized/secret ", al_str(csz), "B ctx passed to rt_zc_*"), e0); });
    const auto rv = [&]() -> AlVal {
      if ((al_len(pol) > int64_t{2}) &&
        (!al_is_null(al_at_c<2>(pol))) &&
        (al_truthy(xav_str_ends_with_p(al_nth(int64_t{2}, al_at_c<2>(pol)), "-open")) ||
          al_truthy(xav_str_ends_with_p(al_nth(int64_t{2}, al_at_c<2>(pol)), "-open-noclobb")))) {
        return int64_t{22};
      } else {
        return int64_t{1};
      }
    }();
    const auto st1 = xcl_set(xcl_set(xcl_shim_clobber(st_k, clob), int64_t{0}, rv), int64_t{87}, int64_t{1});
    return al_cons(xcl_set(st1, int64_t{81}, int64_t{-1}), e1);
  } else if (al_eq(ck, al_sym("tc-init"))) {
    const auto st0 = xcl_set(
      xcl_set(xcl_shim_clobber(st_k, clob), int64_t{0}, int64_t{11}),
      int64_t{87},
      int64_t{1}
    );
    const auto st1 = al_if(al_truthy(a64), [&]() { return st0; }, [&]() { return xcl_set(xcl_set(st0, int64_t{2}, int64_t{43}), int64_t{85}, int64_t{1}); });
    return al_cons(xcl_set(st1, int64_t{81}, int64_t{-1}), e0);
  } else if (al_eq(ck, al_sym("tc-save")) || al_eq(ck, al_sym("tc-rest"))) {
    const auto sv = xcl_rv(st, int64_t{9});
    const auto sub = al_if((al_len(pol) > int64_t{2}), [&]() { return al_at_c<2>(pol); }, [&]() { return nullptr; });
    const auto is_p8_buf = ((pk == int64_t{8}) &&
      al_eq(ck, al_sym("tc-rest")) &&
      (sv == int64_t{35}) &&
      (al_eq(sub, al_sym("exit")) || al_eq(sub, al_sym("catch-r"))));
    const auto p8_reent_ok = ((!al_truthy(is_p8_buf)) ||
      (!(al_eq(sub, al_sym("exit")))) ||
      (xcl_rv(st, int64_t{85}) == int64_t{1}));
    const auto lo = al_if((xcl_k(sv) == int64_t{5}), [&]() { return xcl_splo(sv); }, [&]() { return int64_t{1}; });
    const auto buf_ok = al_and(
      (xcl_rv(st, int64_t{28}) == int64_t{11}),
      [&]() -> AlVal {
        return al_or(
          is_p8_buf,
          [&]() -> AlVal {
            return al_and(
              (xcl_k(sv) == int64_t{5}),
              [&]() -> AlVal {
                return al_and(
                  (xcl_splo(sv) == xcl_sphi(sv)),
                  [&]() -> AlVal {
                    return al_and(
                      sp_ok,
                      [&]() -> AlVal {
                        return ((lo >= sp_off) &&
                          (al_fx_add(lo, int64_t{120}) <= int64_t{0}) &&
                          ((lo & int64_t{7}) == int64_t{0}));
                      }
                    );
                  }
                );
              }
            );
          }
        );
      }
    );
    const auto rest_ok = al_or(
      al_eq(ck, al_sym("tc-save")),
      [&]() -> AlVal {
        return al_or(
          is_p8_buf,
          [&]() -> AlVal {
            return al_and(
              buf_ok,
              [&]() -> AlVal {
                return [&]() -> AlVal {
                  const auto cj = xcl_cjoin_range(st_k, xcl_ckey(lo), xcl_ckey(al_fx_add(lo, int64_t{119})), int64_t{1});
                  return ((!(cj == int64_t{2})) && (!(cj == int64_t{15})));
                }();
              }
            );
          }
        );
      }
    );
    const auto e1 = [&]() -> AlVal {
      if (!al_truthy(buf_ok)) {
        return al_cons("invalid x28 (must be TCB) or out-of-frame/unaligned x9 save buffer", e0);
      } else if (!al_truthy(p8_reent_ok)) {
        return al_cons("__xa_a64_tramp_tc_rest called in __xa_a64_tramp_exit without proven buf[128] != 0", e0);
      } else if (!al_truthy(rest_ok)) {
        return al_cons("uninitialized or secret save buffer passed to __xa_a64_tramp_tc_rest", e0);
      } else {
        return e0;
      }
    }();
    const auto st0 = [&]() -> AlVal {
      if (al_eq(ck, al_sym("tc-save")) && al_truthy(buf_ok) && (!al_truthy(is_p8_buf))) {
        return xcl_shim_inval_sb_tok(
          xcl_cstore(
            st_k,
            xcl_ckey(lo),
            xcl_ckey(al_fx_add(lo, int64_t{119})),
            lo,
            al_fx_add(lo, int64_t{120}),
            int64_t{1},
            true
          ),
          lo,
          al_fx_add(lo, int64_t{120})
        );
      } else {
        return st_k;
      }
    }();
    const auto st0b = al_if((al_truthy(is_p8_buf) && al_truthy(p8_reent_ok)), [&]() { return xcl_set(st0, int64_t{87}, (xcl_rv(st0, int64_t{87}) | int64_t{4194304})); }, [&]() { return st0; });
    const auto st1 = xcl_shim_clobber(st0b, sexp(int64_t{16}, int64_t{17}, int64_t{30}, int64_t{80}));
    return al_cons(xcl_set(st1, int64_t{81}, int64_t{-1}), e1);
  } else if (al_eq(ck, al_sym("tramp-entry"))) {
    const auto sv = xcl_rv(st, int64_t{9});
    const auto fpv = xcl_rv(st, int64_t{29});
    const auto v11 = xcl_rv(st, int64_t{11});
    const auto v12 = xcl_rv(st, int64_t{12});
    const auto ci_f = xcl_global_ci(v11);
    const auto ci_r = xcl_global_ci(v12);
    const auto lo = al_if((xcl_k(sv) == int64_t{5}), [&]() { return xcl_splo(sv); }, [&]() { return int64_t{1}; });
    const auto ok = al_and(
      (xcl_rv(st, int64_t{28}) == int64_t{11}),
      [&]() -> AlVal {
        return al_and(
          (xcl_k(fpv) == int64_t{5}),
          [&]() -> AlVal {
            return al_and(
              (xcl_k(sv) == int64_t{5}),
              [&]() -> AlVal {
                return al_and(
                  (xcl_splo(sv) == xcl_sphi(sv)),
                  [&]() -> AlVal {
                    return al_and(
                      sp_ok,
                      [&]() -> AlVal {
                        return ((lo >= sp_off) &&
                          (al_fx_add(lo, int64_t{136}) <= int64_t{0}) &&
                          ((lo & int64_t{7}) == int64_t{0}) &&
                          (ci_f >= int64_t{0}) &&
                          (ci_r >= int64_t{0}));
                      }
                    );
                  }
                );
              }
            );
          }
        );
      }
    );
    const auto e1 = al_if(al_truthy(ok), [&]() { return e0; }, [&]() { return al_cons("invalid TCB/save-buf/catch-target args to __xa_a64_tramp_entry", e0); });
    const auto st2 = al_if(al_truthy(ok), [&]() { return xcl_shim_tramp_entry_st(st_k, lo, fpv, sp, ci_f, ci_r); }, [&]() { return st_k; });
    return al_cons(xcl_set(
      xcl_shim_clobber(
        st2,
        sexp(
          int64_t{9},
          int64_t{10},
          int64_t{11},
          int64_t{12},
          int64_t{16},
          int64_t{17},
          int64_t{30},
          int64_t{80}
        )
      ),
      int64_t{81},
      int64_t{-1}
    ), e1);
  } else if (al_eq(ck, al_sym("tramp-exit")) ||
    al_eq(ck, al_sym("tramp-catch-f")) ||
    al_eq(ck, al_sym("tramp-catch-r"))) {
    const auto sv = xcl_rv(st, int64_t{9});
    const auto lo = al_if((xcl_k(sv) == int64_t{5}), [&]() { return xcl_splo(sv); }, [&]() { return int64_t{1}; });
    const auto buf_ok = al_and(
      (xcl_rv(st, int64_t{28}) == int64_t{11}),
      [&]() -> AlVal {
        return al_and(
          (xcl_k(sv) == int64_t{5}),
          [&]() -> AlVal {
            return al_and(
              (xcl_splo(sv) == xcl_sphi(sv)),
              [&]() -> AlVal {
                return al_and(
                  sp_ok,
                  [&]() -> AlVal {
                    return ((lo >= sp_off) &&
                      (al_fx_add(lo, int64_t{136}) <= int64_t{0}) &&
                      ((lo & int64_t{7}) == int64_t{0}) &&
                      xcl_shim_tramp_exit_ok(st_k, lo));
                  }
                );
              }
            );
          }
        );
      }
    );
    const auto arg_bad = ((!(al_eq(ck, al_sym("tramp-exit")))) && xcl_shim_arg_bad_p(st, sexp(int64_t{0}), false));
    const auto e1 = [&]() -> AlVal {
      if (!al_truthy(buf_ok)) {
        return al_cons("invalid TCB or uninitialized/corrupted save buffer passed to __xa_a64_tramp_exit/catch", e0);
      } else if (al_truthy(arg_bad)) {
        return al_cons("secret verdict or clobbered arg passed to __xa_a64_tramp_catch", e0);
      } else {
        return e0;
      }
    }();
    const auto clob2 = al_if(al_eq(ck, al_sym("tramp-exit")), [&]() { return clob; }, [&]() { return xav_append_fast(sexp(int64_t{19}, int64_t{20}, int64_t{21}, int64_t{22}), clob); });
    return al_cons(xcl_set(xcl_shim_clobber(st_k, clob2), int64_t{81}, int64_t{-1}), e1);
  } else if (al_eq(ck, al_sym("ffi-unbox"))) {
    const auto argk = (al_truthy(a64) ? int64_t{0} : int64_t{7});
    const auto av = xcl_rv(st, argk);
    const auto e1 = al_if((av == int64_t{15}), [&]() { return al_cons("call-clobbered value passed to rt_ffi_val_to_i64", e0); }, [&]() { return e0; });
    const auto rv = ((xcl_verdict_p(av) || (av == int64_t{2})) ? int64_t{22} : int64_t{1});
    return al_cons(xcl_set(xcl_set(xcl_shim_clobber(st_k, clob), int64_t{0}, rv), int64_t{81}, int64_t{-1}), e1);
  } else if (al_eq(ck, al_sym("export-open")) || al_eq(ck, al_sym("export"))) {
    const auto e1 = al_if(xcl_shim_arg_bad_p(st, xcl_shim_export_arg_regs(al_truthy(a64), pol), false), [&]() { return al_cons("secret verdict or clobbered arg passed to crypto export call", e0); }, [&]() { return e0; });
    const auto rv = (al_eq(ck, al_sym("export-open")) ? int64_t{30} : int64_t{1});
    return al_cons(xcl_set(xcl_set(xcl_shim_clobber(st_k, clob), int64_t{0}, rv), int64_t{81}, int64_t{-1}), e1);
  } else if (al_eq(ck, al_sym("ffi-box"))) {
    const auto e1 = [&]() -> AlVal {
      if (xcl_shim_arg_bad_p(
        st,
        al_if(al_truthy(a64), [&]() { return sexp(int64_t{0}); }, [&]() { return sexp(int64_t{7}); }),
        false
      )) {
        return al_cons("secret verdict or clobbered arg passed to public call", e0);
      } else {
        return e0;
      }
    }();
    return al_cons(xcl_set(
      xcl_set(xcl_shim_clobber(st_k, clob), int64_t{0}, int64_t{1}),
      int64_t{81},
      int64_t{-1}
    ), e1);
  } else if (al_eq(ck, al_sym("cleanup-err")) ||
    al_eq(ck, al_sym("cleanup-arena")) ||
    al_eq(ck, al_sym("cleanup-unw")) ||
    al_eq(ck, al_sym("cleanup-trim"))) {
    const auto aks = [&]() -> AlVal {
      if (al_eq(ck, al_sym("cleanup-trim"))) {
        return nullptr;
      } else if (al_eq(ck, al_sym("cleanup-arena"))) {
        if (al_truthy(a64)) {
          return sexp(int64_t{0}, int64_t{1});
        } else {
          return sexp(int64_t{7}, int64_t{6});
        }
      } else {
        if (al_truthy(a64)) {
          return sexp(int64_t{0});
        } else {
          return sexp(int64_t{7});
        }
      }
    }();
    const auto e1 = al_if(xcl_shim_arg_bad_p(st, aks, false), [&]() { return al_cons("secret verdict or clobbered arg passed to cleanup call", e0); }, [&]() { return e0; });
    const auto bit = [&]() -> AlVal {
      if (al_eq(ck, al_sym("cleanup-err"))) {
        return int64_t{16777216};
      } else if (al_eq(ck, al_sym("cleanup-arena"))) {
        return int64_t{33554432};
      } else if (al_eq(ck, al_sym("cleanup-unw"))) {
        return int64_t{67108864};
      } else {
        return int64_t{0};
      }
    }();
    const auto st1 = xcl_shim_clobber(st_k, clob);
    const auto st2 = al_if(((pk == int64_t{8}) && (bit > int64_t{0})), [&]() { return xcl_set(st1, int64_t{87}, (xcl_rv(st1, int64_t{87}) | bit)); }, [&]() { return st1; });
    return al_cons(xcl_set(st2, int64_t{81}, int64_t{-1}), e1);
  } else {
    return al_cons(st_k, al_cons("unallowlisted call target in shim", e0));
  }
}

/// Propagate post-call throwing state to active slow-shim catch handler(s) in `st[86]` (and `st[88]` for A64 outlined entry).
[[nodiscard]] AlVal xcl_shim_prop_catch(auto cx, int64_t i, auto ins, auto st_post) {
  const auto pol = al_get(cx, "pol");
  const auto pk = al_at_c<0>(pol);
  const auto ck = al_at_c<10>(ins);
  const auto ci = xcl_rv(st_post, int64_t{86});
  const auto ci2 = xcl_rv(st_post, int64_t{88});
  if (!((pk == int64_t{6}) &&
    al_truthy([&]() -> AlVal {
      const auto xar_case_k = ck;
      if (al_equal(xar_case_k, al_sym("ffi-box")) || al_equal(xar_case_k, al_sym("ffi-unbox")) || al_equal(xar_case_k, al_sym("export")) || al_equal(xar_case_k, al_sym("export-open")) || al_equal(xar_case_k, al_sym("cleanup-err")) || al_equal(xar_case_k, al_sym("cleanup-arena")) || al_equal(xar_case_k, al_sym("cleanup-unw"))) {
        return true;
      } else {
        return nullptr;
      }
    }()) &&
    (ci >= int64_t{0}))) {
    return cx;
  } else {
    const auto a64 = al_equal(al_get(cx, "arch"), "aarch64");
    const auto tfp = al_map_get_or(al_at_c<1>(st_post), int64_t{-1}, int64_t{1});
    const auto tsp = al_map_get_or(al_at_c<1>(st_post), int64_t{-2}, int64_t{1});
    if (!((xcl_k(tfp) == int64_t{5}) && (xcl_k(tsp) == int64_t{5}))) {
      return xcl_err(cx, i, "throwing call with untracked TCB_TRAP_FP/SP for catch handler");
    } else {
      const auto st0 = xcl_set(xcl_set(st_post, int64_t{0}, int64_t{1}), int64_t{81}, int64_t{-1});
      const auto st1 = al_if(al_truthy(a64), [&]() { return st0; }, [&]() { return xcl_set(xcl_set(st0, int64_t{5}, tfp), int64_t{4}, tsp); });
      const auto cx1 = xcl_prop(cx, ci, st1);
      if (al_truthy(a64) && (ci2 >= int64_t{0}) && (!(ci2 == ci))) {
        return xcl_prop(cx1, ci2, st1);
      } else {
        return cx1;
      }
    }
  }
}

/// Verify the exact 3-instruction linear `arch_prctl(ARCH_SET_GS, old_gs)` syscall sequence at index `i`:
/// `mov $0x9e, %eax; mov $0x1001, %edi; syscall` with `rsi == OLD_GS (43)` and zero secrets.
// local
[[nodiscard]] AlVal xcl_shim_step_syscall(auto st, int64_t i, auto cx) {
  const auto im = al_get(cx, "ins");
  const auto lead = al_get(cx, "lead");
  const auto i1 = al_if((i >= int64_t{1}), [&]() { return al_get(im, al_fx_sub(i, int64_t{1})); }, [&]() { return nullptr; });
  const auto i2 = al_if((i >= int64_t{2}), [&]() { return al_get(im, al_fx_sub(i, int64_t{2})); }, [&]() { return nullptr; });
  const auto seq_ok = ((!al_is_null(i1)) &&
    (!al_is_null(i2)) &&
    (!(al_has(lead, i))) &&
    (!(al_has(lead, al_fx_sub(i, int64_t{1})))) &&
    (al_at_c<1>(i2) == int64_t{2}) &&
    al_equal(al_at_c<2>(i2), sexp(int64_t{0})) &&
    (al_at_c<9>(i2) == int64_t{158}) &&
    (al_at_c<1>(i1) == int64_t{2}) &&
    al_equal(al_at_c<2>(i1), sexp(int64_t{7})) &&
    (al_at_c<9>(i1) == int64_t{4097}) &&
    (xcl_rv(st, int64_t{6}) == int64_t{43}));
  const auto cs = xcl_sec_cells(st);
  const auto vs = xcl_sec_keys(st, al_at_c<2>(al_get(cx, "av")), nullptr);
  const auto gs = xcl_sec_keys(st, xcl_range(int64_t{0}, int64_t{16}, al_list(int64_t{80})), nullptr);
  const auto st1 = xcl_set(
    xcl_shim_clobber(st, sexp(int64_t{0}, int64_t{1}, int64_t{11}, int64_t{80})),
    int64_t{85},
    (al_truthy(seq_ok) ? int64_t{0} : int64_t{2})
  );
  if (!al_truthy(seq_ok)) {
    return al_cons(st1, al_list("syscall must be exact linear arch_prctl(ARCH_SET_GS, old_gs)"));
  } else if ((!al_is_null(cs)) || (!al_is_null(vs)) || (!al_is_null(gs))) {
    return al_cons(st1, al_list("secret live across arch_prctl syscall"));
  } else {
    return al_cons(xcl_set(st1, int64_t{81}, int64_t{-1}), nullptr);
  }
}

/// Execute a validated `%gs:[disp32]` load or store (`op == 20`) inside a slow trampoline (`pk == 6`).
// local
[[nodiscard]] AlVal xcl_shim_step_gs(auto st, auto ins, auto av) {
  const auto mem = al_at_c<4>(ins);
  const auto dir = al_at_c<4>(mem);
  const auto disp = al_at_c<2>(mem);
  const auto ss = al_at_c<3>(ins);
  if (!(xcl_rv(st, int64_t{85}) == int64_t{1})) {
    return al_cons(st, al_list("%gs: access when %gs.base is not proven to be TCB"));
  } else if (dir == int64_t{1}) {
    const auto lv = [&]() -> AlVal {
      if (disp == int64_t{0}) {
        return int64_t{11};
      } else if (disp == int64_t{208}) {
        return int64_t{19};
      } else if (disp == int64_t{344}) {
        return al_map_get_or(al_at_c<1>(st), int64_t{-1}, int64_t{1});
      } else if (disp == int64_t{352}) {
        return al_map_get_or(al_at_c<1>(st), int64_t{-2}, int64_t{1});
      } else if (disp == int64_t{360}) {
        return int64_t{27};
      } else if (disp == int64_t{70032}) {
        return int64_t{43};
      } else {
        return int64_t{1};
      }
    }();
    return xcl_finish(st, al_vec_set(ins, int64_t{4}, nullptr), lv, av, nullptr);
  } else {
    const auto sv = al_if(al_is_null(ss), [&]() { return xcl_pv(al_at_c<9>(ins)); }, [&]() { return xcl_jkeys(st, ss, int64_t{-1}); });
    const auto r = xcl_store_ex(
      st,
      std::vector<AlVal>{int64_t{2}, disp, int64_t{11}},
      int64_t{8},
      sv,
      xcl_rv(st, int64_t{4}),
      int64_t{6}
    );
    return al_cons(al_head(r), al_if(al_is_null(al_tail(r)), [&]() { return nullptr; }, [&]() { return al_list(al_tail(r)); }));
  }
}

/// Execute shim-only ops `19..24` (`push imm8`, `%gs:` mov, `wrgsbase`/`syscall`/`lock xadd`, AArch64 `stp-pre`/`ldp-post`,
/// `ldaxr`/`stlxr`, `ldar`/`ldarb`). Fails closed whenever `pk` does not admit the opcode.
[[nodiscard]] AlVal xcl_shim_step_op(auto st, auto ins, int64_t i, auto cx) {
  const auto op = al_at_c<1>(ins);
  const auto pol = al_get(cx, "pol");
  const auto pk = al_at_c<0>(pol);
  const auto av = al_get(cx, "av");
  const auto arch = al_get(cx, "arch");
  const auto txt = al_at_c<6>(ins);
  if (op == int64_t{19}) {
    if (!(pk == int64_t{6})) {
      return al_cons(st, al_list("push imm8 is only permitted in slow trampolines"));
    } else {
      const auto sp = xcl_rv(st, int64_t{4});
      if (!((xcl_k(sp) == int64_t{5}) && (xcl_splo(sp) == xcl_sphi(sp)))) {
        return al_cons(st, al_list("push imm8 with untracked stack pointer"));
      } else {
        const auto o = al_fx_sub(xcl_splo(sp), int64_t{8});
        return xcl_finish(
          xcl_set(st, int64_t{4}, xcl_spv(o, o)),
          std::vector<AlVal>{
            int64_t{0},
            int64_t{0},
            nullptr,
            nullptr,
            std::vector<AlVal>{
              int64_t{4},
              int64_t{-1},
              int64_t{0},
              int64_t{8},
              int64_t{2},
              int64_t{1},
            },
            int64_t{-1},
            "",
            nullptr,
            nullptr,
            int64_t{0},
            nullptr,
            int64_t{0},
          },
          xcl_pv(al_at_c<9>(ins)),
          av,
          nullptr
        );
      }
    }
  } else if (op == int64_t{20}) {
    if (!(pk == int64_t{6})) {
      return al_cons(st, al_list("TC-free shim must not access %gs:"));
    } else {
      return xcl_shim_step_gs(st, ins, av);
    }
  } else if (op == int64_t{21}) {
    if (!(pk == int64_t{6})) {
      return al_cons(st, al_list("TC-free shim must not execute wrgsbase/syscall/lock"));
    } else if (al_equal(txt, "syscall")) {
      return xcl_shim_step_syscall(st, i, cx);
    } else if (al_equal(txt, "wrgsbase")) {
      const auto sv = xcl_rv(st, al_head(al_at_c<3>(ins)));
      if (!(sv == int64_t{43})) {
        return al_cons(xcl_set(st, int64_t{85}, int64_t{2}), al_list("wrgsbase requires OLD_GS provenance from rt_lib_enter"));
      } else {
        return al_cons(xcl_set(st, int64_t{85}, int64_t{0}), nullptr);
      }
    } else if (al_equal(txt, "rdgsbase")) {
      if (!(xcl_rv(st, int64_t{85}) == int64_t{0})) {
        return al_cons(st, al_list("rdgsbase forbidden while Alien TCB is active or mixed on %gs.base (cannot forge OLD_GS)"));
      } else {
        return xcl_finish(st, al_vec_set(ins, int64_t{4}, nullptr), int64_t{43}, av, nullptr);
      }
    } else if (al_equal(txt, "lock xadd")) {
      const auto mem = al_at_c<4>(ins);
      const auto ea = xcl_ea(st, mem);
      const auto sv = xcl_rv(st, al_head(al_at_c<3>(ins)));
      const auto ok_m = ((al_at_c<0>(ea) == int64_t{2}) &&
        xcl_global_p(al_at_c<2>(ea)) &&
        (al_at_c<1>(ea) == int64_t{0}));
      const auto ok_v = ((!xcl_verdict_p(sv)) &&
        (!(sv == int64_t{15})) &&
        ((xcl_k(sv) == int64_t{1}) ||
          (sv == int64_t{6}) ||
          (sv == int64_t{14}) ||
          (sv == int64_t{38})));
      if (!al_truthy(ok_m)) {
        return al_cons(st, al_list("lock xadd must target a public GLOBAL address"));
      } else if (!al_truthy(ok_v)) {
        return al_cons(st, al_list("lock xadd operand must be a public scalar"));
      } else {
        return xcl_finish(st, al_vec_set(ins, int64_t{4}, nullptr), int64_t{1}, av, nullptr);
      }
    } else {
      return al_cons(st, al_list(al_cat("unmodeled op 21: ", txt)));
    }
  } else if (op == int64_t{22}) {
    if (!((pk == int64_t{5}) || (pk == int64_t{6}) || (pk == int64_t{8}))) {
      return al_cons(st, al_list("writeback stp/ldp is only permitted in shims"));
    } else {
      return xcl_shim_step_a64_pair(st, ins, pol, arch);
    }
  } else if (op == int64_t{23}) {
    if (!((pk == int64_t{6}) || (pk == int64_t{8}))) {
      return al_cons(st, al_list("ldaxr/stlxr is only permitted in slow trampolines"));
    } else {
      const auto rn = al_head(al_at_c<3>(ins));
      const auto bv = xcl_rv(st, rn);
      const auto sv = al_if(al_is_pair(al_tail(al_at_c<3>(ins))), [&]() { return xcl_rv(st, al_head(al_tail(al_at_c<3>(ins)))); }, [&]() { return int64_t{1}; });
      const auto ok_v = ((!xcl_verdict_p(sv)) &&
        (!(sv == int64_t{15})) &&
        ((xcl_k(sv) == int64_t{1}) ||
          (sv == int64_t{6}) ||
          (sv == int64_t{14}) ||
          (sv == int64_t{38})));
      if (!xcl_global_p(bv)) {
        return al_cons(st, al_list("ldaxr/stlxr must target a public GLOBAL address"));
      } else if (!al_truthy(ok_v)) {
        return al_cons(st, al_list("stlxr operand must be a public scalar"));
      } else {
        return xcl_finish(st, al_vec_set(ins, int64_t{4}, nullptr), int64_t{1}, av, nullptr);
      }
    }
  } else if (op == int64_t{24}) {
    if (pk < int64_t{4}) {
      return al_cons(st, al_list("ldar/ldarb is only permitted in shims"));
    } else {
      const auto fe = xcl_a64_frame_err(st, ins, av);
      const auto ml = xcl_mload_ex(st, ins, nullptr, pol, arch);
      const auto lv = al_head(ml);
      const auto err = al_or(fe, [&]() -> AlVal { return al_tail(ml); });
      const auto e0 = al_if(al_is_null(err), [&]() { return nullptr; }, [&]() { return al_list(err); });
      return xcl_finish(
        st,
        al_vec_set(ins, int64_t{4}, nullptr),
        al_if((lv == int64_t{-1}), [&]() { return int64_t{1}; }, [&]() { return lv; }),
        av,
        e0
      );
    }
  } else {
    return al_cons(st, al_list(al_cat("unmodeled shim op ", al_str(op))));
  }
}

/// Execute AArch64 64-bit GPR `stp-pre` (dir=2) or `ldp-post` (dir=1) using exact raw `(vec rt rt2)` in `ins[10]`,
/// enforcing 16-byte SP alignment, exact `xzr` (`31`) slot mapping, and frame / caller-stack-arg bounds.
// local
[[nodiscard]] AlVal xcl_shim_step_a64_pair(auto st, auto ins, auto pol, std::string arch) {
  const auto mem = al_at_c<4>(ins);
  const auto dir = al_at_c<4>(mem);
  const auto imm = al_at_c<9>(ins);
  const auto pair = al_at_c<10>(ins);
  const auto pk = al_at_c<0>(pol);
  const auto sp = xcl_rv(st, int64_t{31});
  if (!(al_is_vec(pair) &&
    (al_at_c<0>(mem) == int64_t{31}) &&
    (xcl_k(sp) == int64_t{5}) &&
    (xcl_splo(sp) == xcl_sphi(sp)))) {
    return al_cons(st, al_list("writeback stp/ldp with non-sp or untracked stack pointer"));
  } else {
    const auto cur = xcl_splo(sp);
    const auto nlo = al_fx_add(cur, imm);
    const auto rt = al_at_c<0>(pair);
    const auto rt2 = al_at_c<1>(pair);
    if (!(((cur & int64_t{15}) == int64_t{0}) &&
      ((nlo & int64_t{15}) == int64_t{0}) &&
      (nlo <= int64_t{0}))) {
      return al_cons(st, al_list("writeback stp/ldp violates 16-byte SP alignment or entry_sp bound"));
    } else if (dir == int64_t{2}) {
      if (imm >= int64_t{0}) {
        return al_cons(st, al_list("stp-pre must decrement sp"));
      } else {
        const auto st1 = xcl_set(st, int64_t{31}, xcl_spv(nlo, nlo));
        const auto v0 = al_if((rt == int64_t{31}), [&]() { return xcl_pv(int64_t{0}); }, [&]() { return xcl_rv(st1, rt); });
        const auto v1 = al_if((rt2 == int64_t{31}), [&]() { return xcl_pv(int64_t{0}); }, [&]() { return xcl_rv(st1, rt2); });
        const auto r0 = xcl_store_pol(
          st1,
          std::vector<AlVal>{int64_t{0}, nlo, nlo},
          int64_t{8},
          v0,
          xcl_spv(nlo, nlo),
          pol
        );
        const auto r1 = xcl_store_pol(
          al_head(r0),
          std::vector<AlVal>{int64_t{0}, al_fx_add(nlo, int64_t{8}), al_fx_add(nlo, int64_t{8})},
          int64_t{8},
          v1,
          xcl_spv(nlo, nlo),
          pol
        );
        const auto e0 = al_if(al_is_null(al_tail(r0)), [&]() { return nullptr; }, [&]() { return al_list(al_tail(r0)); });
        const auto e1 = al_if(al_is_null(al_tail(r1)), [&]() { return e0; }, [&]() { return al_cons(al_tail(r1), e0); });
        return al_cons(al_head(r1), e1);
      }
    } else {
      const auto rd_ok = al_and(
        (imm > int64_t{0}),
        [&]() -> AlVal {
          return ((al_fx_add(cur, int64_t{16}) <= int64_t{0}) ||
            xcl_shim_stack_arg_ok_p(arch, pol, cur, al_fx_add(cur, int64_t{16})));
        }
      );
      if (!al_truthy(rd_ok)) {
        return al_cons(st, al_list("ldp-post reads outside frame/stack-arg window or has non-positive imm"));
      } else {
        const auto in_arg = (al_fx_add(cur, int64_t{16}) > int64_t{0});
        const auto v0a = al_if(al_truthy(in_arg), [&]() { return int64_t{1}; }, [&]() { return xcl_load_ex(st, std::vector<AlVal>{int64_t{0}, cur, cur}, int64_t{8}, nullptr, pk); });
        const auto v1a = [&]() -> AlVal {
          if (al_truthy(in_arg)) {
            return int64_t{1};
          } else {
            return xcl_load_ex(
              st,
              std::vector<AlVal>{int64_t{0}, al_fx_add(cur, int64_t{8}), al_fx_add(cur, int64_t{8})},
              int64_t{8},
              nullptr,
              pk
            );
          }
        }();
        const auto v0 = al_if(((v0a == int64_t{6}) && (!(pk == int64_t{6}))), [&]() { return int64_t{1}; }, [&]() { return v0a; });
        const auto v1 = al_if(((v1a == int64_t{6}) && (!(pk == int64_t{6}))), [&]() { return int64_t{1}; }, [&]() { return v1a; });
        const auto st1 = al_if((rt == int64_t{31}), [&]() { return st; }, [&]() { return xcl_set(st, rt, v0); });
        const auto st2 = al_if((rt2 == int64_t{31}), [&]() { return st1; }, [&]() { return xcl_set(st1, rt2, v1); });
        return al_cons(xcl_set(xcl_set(st2, int64_t{31}, xcl_spv(nlo, nlo)), int64_t{81}, int64_t{-1}), nullptr);
      }
    }
  }
}

/// Decode x86-64 `%gs:`-prefixed 64-bit `[disp32]` `mov` / `movq` (`89`, `8b`, `c7`) as shim op `20`, or fail closed.
/// Rejects `0x66`/`0xF0`/`0xF2`/`0xF3` prefixes, non-REX.W partial-width forms, and any register base/index.
[[nodiscard]] AlVal xcl_x86_gs_dec(std::string code, int64_t p0, int64_t q, int64_t end, int64_t pf, int64_t rex, int64_t b) {
  if (!(pf == int64_t{8})) {
    return xcl_bad(al_fx_add(al_fx_sub(q, p0), int64_t{1}), "forbidden extra prefix with %gs:");
  } else if ((rex & int64_t{8}) == int64_t{0}) {
    return xcl_bad(al_fx_add(al_fx_sub(q, p0), int64_t{1}), "non-64-bit %gs: mov (REX.W required)");
  } else if (!((b == int64_t{137}) || (b == int64_t{139}) || (b == int64_t{199}))) {
    return xcl_bad(al_fx_add(al_fx_sub(q, p0), int64_t{1}), "unmodeled %gs:-prefixed instruction");
  } else {
    const auto mr = xcl_modrm(code, al_fx_add(q, int64_t{1}), end, rex);
    if (al_is_null(mr) || (al_at_c<1>(mr) == int64_t{3})) {
      return xcl_bad(int64_t{0}, "truncated or register %gs: mov");
    } else {
      const auto isz = ((b == int64_t{199}) ? int64_t{4} : int64_t{0});
      const auto ip = al_fx_add(al_fx_add(q, int64_t{1}), al_at_c<0>(mr));
      const auto n = al_fx_add(al_fx_sub(ip, p0), isz);
      const auto gk = al_at_c<2>(mr);
      const auto m = al_at_c<4>(mr);
      if (al_fx_add(ip, isz) > end) {
        return xcl_bad(int64_t{0}, "truncated");
      } else if (!((al_at_c<0>(m) == int64_t{-1}) && (al_at_c<1>(m) == int64_t{-1}))) {
        return xcl_bad(n, "%gs: mov must use absolute [disp32] addressing");
      } else if ((b == int64_t{199}) && (!((gk & int64_t{7}) == int64_t{0}))) {
        return xcl_bad(n, "unmodeled %gs: C7");
      } else if (b == int64_t{139}) {
        return xcl_ins(
          n,
          int64_t{20},
          al_list(gk),
          nullptr,
          xcl_memw(m, int64_t{8}, int64_t{1}),
          int64_t{-1},
          "mov %gs:,r"
        );
      } else if (b == int64_t{137}) {
        return xcl_ins(
          n,
          int64_t{20},
          nullptr,
          al_list(gk),
          xcl_memw(m, int64_t{8}, int64_t{2}),
          int64_t{-1},
          "mov r,%gs:"
        );
      } else {
        return al_vec_set(xcl_ins(
          n,
          int64_t{20},
          nullptr,
          nullptr,
          xcl_memw(m, int64_t{8}, int64_t{2}),
          int64_t{-1},
          "movq imm,%gs:"
        ), int64_t{9}, xcl_s32(code, ip));
      }
    }
  }
}

/// Decode x86-64 64-bit `lock xadd` (`f0 REX.W 0f c1 /r`) as shim op `21`, or fail closed.
[[nodiscard]] AlVal xcl_x86_lock_dec(std::string code, int64_t p0, int64_t q, int64_t end, int64_t pf, int64_t rex) {
  if (!(pf == int64_t{16})) {
    return xcl_bad(al_fx_add(al_fx_sub(q, p0), int64_t{1}), "forbidden extra prefix with lock");
  } else if ((rex & int64_t{8}) == int64_t{0}) {
    return xcl_bad(
      al_fx_add(al_fx_sub(q, p0), int64_t{1}),
      "non-64-bit lock xadd (REX.W required)"
    );
  } else if ((al_fx_add(q, int64_t{1}) >= end) ||
    (!(al_at(code, q) == int64_t{15})) ||
    (!(al_at(code, al_fx_add(q, int64_t{1})) == int64_t{193}))) {
    return xcl_bad(al_fx_add(al_fx_sub(q, p0), int64_t{1}), "unmodeled lock-prefixed instruction");
  } else {
    const auto mr = xcl_modrm(code, al_fx_add(q, int64_t{2}), end, rex);
    if (al_is_null(mr) || (al_at_c<1>(mr) == int64_t{3})) {
      return xcl_bad(int64_t{0}, "truncated or register lock xadd");
    } else {
      const auto n = al_fx_add(al_fx_sub(q, p0), al_fx_add(int64_t{2}, al_at_c<0>(mr)));
      const auto gk = al_at_c<2>(mr);
      const auto m = al_at_c<4>(mr);
      return xcl_ins(
        n,
        int64_t{21},
        al_list(gk, int64_t{80}),
        al_cons(gk, xcl_mregs(m)),
        xcl_memw(m, int64_t{8}, int64_t{0}),
        int64_t{-1},
        "lock xadd"
      );
    }
  }
}


// [Alien pure view (cpp) | 124 fns, 0 structs | 0 effectful]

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
template <typename T> inline bool al_is_sym(const T& x) {
  if constexpr (requires { x.is_sym(); }) return x.is_sym();
  else if constexpr (requires { x.name; requires std::is_same_v<std::decay_t<decltype(x.name)>, std::string>; }) { (void)x; return true; }
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_sym(*x);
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
inline std::string al_string_downcase(std::string s) {
  for (char& c : s) { if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32); }
  return s;
}
template <typename C> inline std::string al_bytes_concat(const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; for (const auto& s : xs) out += al_str(s); return out;
  } else { (void)xs; return {}; }
}
inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }
inline std::string al_bytes_u32(int64_t) { return std::string(4, '\0'); }
inline std::string al_bytes_u64(int64_t) { return std::string(8, '\0'); }
inline std::vector<AlVal> al_pmap(const AlVal&, const AlVal&) { return {}; }

[[nodiscard]] AlVal xa_qs_fix_ir(auto a0);
[[nodiscard]] AlVal xa_air_m4b_init_program_core(auto qmod0, auto rquos, auto top_fn, auto sst, auto pre_ir);
[[nodiscard]] AlVal xa_air_m4b_export_p(auto cmod, auto nm);
[[nodiscard]] AlVal xa_air_m4b_inline_private(auto names, auto locals, auto exports, auto acc);
[[nodiscard]] AlVal xa_air_m4b_inline_data_ok_p(auto args, auto kinds);
[[nodiscard]] AlVal xa_air_m4b_inline_call_facts(auto sig, auto nrets, auto tret);
[[nodiscard]] AlVal xa_air_m4b_inline_results(auto rets, auto used, auto next, auto acc);
[[nodiscard]] AlVal xa_air_m4b_inline_result_ops(auto dsts, auto acc);
[[nodiscard]] AlVal xa_air_m4b_inline_capfree_p(auto fn, auto fmap);
[[nodiscard]] AlVal xa_air_m4b_inline_clones(auto blks, auto i, auto n, auto acc);
[[nodiscard]] AlVal xa_air_m4b_inline_post_params(auto dsts, auto facts, auto acc);
[[nodiscard]] AlVal xa_air_m4b_inline_air_fns(auto fns, auto candidates, auto thin, auto acc);
[[nodiscard]] AlVal xa_air_m4b_mj_mem_p(auto x, auto xs);
[[nodiscard]] AlVal xa_air_m4b_merge_jumps(auto fn);
[[nodiscard]] AlVal xa_air_mk_lower_tasks(auto chunks, auto idx, auto sigs, auto top_fn, auto pure_clo, auto acc);

/// Smallest cons-cell count shipped as a global-DAG static image; 16 packs medium quoted lists off the startup heap.
[[nodiscard]] AlVal xa_qs_min_cells() {
  return int64_t{16};
}

/// Whether the global static quote DAG totals 64Ki+ cells, the compiler-sized case `xa-qs-prefault-ir` serves.
[[nodiscard]] AlVal xa_qs_prefault_p(auto ncells) {
  return (ncells >= int64_t{65536});
}

/// Count the cons cells of the quoted data on the work stack `stk` while every atom has a static encoding (nil,
/// numbers, strings, symbols); -1 at the first vector or map literal or other value.
[[nodiscard]] AlVal xa_qs_cells_loop(auto stk, auto n) {
  if (al_is_null(stk)) {
    return n;
  } else {
    const auto x = al_head(stk);
    const auto rem = al_tail(stk);
    if (al_is_null(x)) {
      return xa_qs_cells_loop(rem, n);
    } else if (al_is_pair(x)) {
      if (al_truthy(xa_qs_marker_p(al_head(x)))) {
        return int64_t{-1};
      } else {
        return xa_qs_cells_loop(
          al_cons(al_head(x), al_cons(al_tail(x), rem)),
          al_fx_add(n, int64_t{1})
        );
      }
    } else if (al_is_int(x) || al_is_f64(x) || al_is_str(x) || al_is_sym(x)) {
      return xa_qs_cells_loop(rem, n);
    } else {
      return int64_t{-1};
    }
  }
}

/// True when quoted datum `qv` ships as a lazily unpacked static image: an encodable pair of at least
/// `xa-qs-min-cells` cells.
[[nodiscard]] AlVal xa_qs_static_p(auto qv) {
  return (al_is_pair(qv) && (xa_qs_cells_loop(al_list(qv), int64_t{0}) >= xa_qs_min_cells()));
}

/// Static quote slot labels added to the quote list `qs` in front of the pre-compile list `old`.
[[nodiscard]] AlVal xa_qs_new_lbls(auto qs, auto old, auto mod, auto acc) {
  if (al_is_null(qs) || al_eq(qs, old)) {
    return acc;
  } else {
    const auto ent = al_head(qs);
    return xa_qs_new_lbls(
      al_tail(qs),
      old,
      mod,
      al_if(al_truthy(xa_qs_static_p(al_tail(ent))), [&]() { return al_cons(xa_obj_sym("xq_", al_head(ent), mod), acc); }, [&]() { return acc; })
    );
  }
}

/// True when slot label `s` appears in `lbls`.
[[nodiscard]] AlVal xa_qs_lbl_in_p(auto s, auto lbls) {
  if (al_is_null(lbls)) {
    return nullptr;
  } else if (al_equal(s, al_head(lbls))) {
    return true;
  } else {
    return xa_qs_lbl_in_p(s, al_tail(lbls));
  }
}

/// True when an instruction's operand list `ops` references any static quote slot in `lbls`.
[[nodiscard]] AlVal xa_qs_ins_has_p(auto ops, auto lbls) {
  if (!al_is_pair(ops)) {
    return nullptr;
  } else if (al_is_str(al_head(ops)) && al_truthy(xa_qs_lbl_in_p(al_head(ops), lbls))) {
    return true;
  } else {
    return xa_qs_ins_has_p(al_tail(ops), lbls);
  }
}

/// Rewrite one function's final IR so every instruction touching a static quote slot first runs `call xa_qs_chk`,
/// which leaves the flags and all registers intact.
[[nodiscard]] AlVal xa_qs_rewrite_ir(auto ir, auto lbls, auto acc) {
  if (al_is_null(ir)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(ir);
    const auto hit = al_and(al_is_pair(ins), [&]() -> AlVal { return xa_qs_ins_has_p(al_tail(ins), lbls); });
    return xa_qs_rewrite_ir(
      al_tail(ir),
      lbls,
      al_cons(ins, al_if(al_truthy(hit), [&]() { return al_cons(al_list(int64_t{9}, "xa_qs_chk"), acc); }, [&]() { return acc; }))
    );
  }
}

/// Resolve non-pair, non-nil, non-small-fixnum atom `x` to `(list lbl tag qmod1 wide-m1 wide-rev1 nwide1)` for `xa-qs-hc-u`.
// local
[[nodiscard]] AlVal xa_qs_atom_info(auto x, auto qmod, auto wide_m, auto wide_rev, auto nwide) {
  if (al_is_f64(x)) {
    const auto pr = xa_cmod_add_quote(x, qmod);
    return al_list(
      xa_obj_sym("xq_", al_head(pr), al_tail(pr)),
      int64_t{2},
      al_tail(pr),
      wide_m,
      wide_rev,
      nwide
    );
  } else if (al_is_int(x)) {
    if (al_truthy(xa_fixnum_fits(x))) {
      const auto hit = al_get(wide_m, x);
      if (!al_is_null(hit)) {
        return al_list(hit, int64_t{2}, qmod, wide_m, wide_rev, nwide);
      } else {
        const auto lbl = xa_obj_sym("xqw_", nwide, qmod);
        return al_list(
          lbl,
          int64_t{2},
          qmod,
          al_put(wide_m, x, lbl),
          al_cons(al_cons(lbl, (x * int64_t{8})), wide_rev),
          al_fx_add(nwide, int64_t{1})
        );
      }
    } else {
      const auto pr = xa_cmod_intern_big(al_str(x), qmod);
      return al_list(
        xa_obj_sym("xbig_", al_head(pr), al_tail(pr)),
        int64_t{2},
        al_tail(pr),
        wide_m,
        wide_rev,
        nwide
      );
    }
  } else if (al_is_str(x)) {
    if (al_len(x) == int64_t{0}) {
      return al_list("rt_val_empty_str", int64_t{2}, qmod, wide_m, wide_rev, nwide);
    } else {
      const auto pr = xa_cmod_intern_str(x, qmod);
      return al_list(
        xa_obj_sym("xstr_", al_head(pr), al_tail(pr)),
        int64_t{4},
        al_tail(pr),
        wide_m,
        wide_rev,
        nwide
      );
    }
  } else {
    const auto low = al_string_downcase(al_str(x));
    if (al_equal(low, "t")) {
      return al_list("rt_val_t", int64_t{2}, qmod, wide_m, wide_rev, nwide);
    } else {
      const auto pr = xa_cmod_intern_sym(low, qmod);
      return al_list(
        xa_obj_sym("xsym_", al_head(pr), al_tail(pr)),
        int64_t{2},
        al_tail(pr),
        wide_m,
        wide_rev,
        nwide
      );
    }
  }
}

/// Little-endian 8-byte image word for wide fixnum `w` (may exceed fixnum range, split into two 32-bit halves).
[[nodiscard]] AlVal xa_qs_word_bytes(auto w) {
  if ((w >= int64_t{-1152921504606846976LL}) && (w <= int64_t{1152921504606846975LL})) {
    return al_bytes_u64(w);
  } else {
    const auto lo = al_mod(w, int64_t{4294967296LL});
    const auto hi = al_mod(al_div((w - lo), int64_t{4294967296LL}), int64_t{4294967296LL});
    return al_bytes_concat(al_list(al_bytes_u32(lo), al_bytes_u32(hi)));
  }
}

/// Append packed 8-byte little-endian `[car-w LE32][cdr-w LE32]` onto reversed chunk list `acc`.
// local
[[nodiscard]] AlVal xa_qs_push_cell(auto car_w, auto cdr_w, auto acc) {
  if (cdr_w < int64_t{268435456}) {
    return al_cons(al_bytes_u64((car_w | al_shl(cdr_w, int64_t{32}))), acc);
  } else {
    return al_cons(al_bytes_u32(cdr_w), al_cons(al_bytes_u32(car_w), acc));
  }
}

/// Fused in-place `!map`/`!vec` bottom-up DAG hash-conser for static quotes using unique `(vec)` sentinel `mark`
/// (collision-free since `xa-qs-static-p` rejects vectors), eliminating per-pair vector/HAMT copies and tag conses.
// local
// !unique: src_m: !map, hc_f: !map, hc_s: !map, misc: !vec
[[nodiscard]] AlVal xa_qs_hc_u(auto sq, auto roots_rev, auto qid, auto stk, auto w_stk, auto mark, AlMap src_m, AlMap hc_f, AlMap hc_s, std::vector<AlVal> misc, auto bytes_rev, int64_t ncells) {
  if (al_is_null(stk)) {
    const auto roots1 = al_cons(al_cons(qid, al_shr(al_head(w_stk), int64_t{3})), roots_rev);
    if (al_is_null(sq)) {
      return std::vector<AlVal>{
        al_reverse(roots1),
        std::vector<AlVal>{
          al_at_c<0>(misc),
          src_m,
          al_at_c<1>(misc),
          al_at_c<2>(misc),
          al_at_c<3>(misc),
          al_at_c<4>(misc),
          al_at_c<5>(misc),
          hc_f,
          hc_s,
          bytes_rev,
          ncells,
        },
      };
    } else {
      const auto ent = al_head(sq);
      return xa_qs_hc_u(
        al_tail(sq),
        roots1,
        al_head(ent),
        al_list(al_tail(ent)),
        nullptr,
        mark,
        src_m,
        hc_f,
        hc_s,
        misc,
        bytes_rev,
        ncells
      );
    }
  } else {
    const auto top = al_head(stk);
    const auto rem = al_tail(stk);
    if (al_eq(top, mark)) {
      const auto cdr_w = al_head(w_stk);
      const auto w1 = al_tail(w_stk);
      const auto car_w = al_head(w1);
      const auto w2 = al_tail(w1);
      const auto fast_p = ((car_w < int64_t{1073741824}) && (cdr_w < int64_t{1073741824}));
      const auto k = al_if(al_truthy(fast_p), [&]() { return (al_shl(car_w, int64_t{30}) | cdr_w); }, [&]() { return ((car_w * int64_t{4294967296LL}) + cdr_w); });
      const auto hit = al_if(al_truthy(fast_p), [&]() { return al_get(hc_f, k); }, [&]() { return al_get(hc_s, k); });
      if (!al_is_null(hit)) {
        return xa_qs_hc_u(
          sq,
          roots_rev,
          qid,
          rem,
          al_cons((al_shl(hit, int64_t{3}) | int64_t{1}), w2),
          mark,
          src_m,
          hc_f,
          hc_s,
          misc,
          bytes_rev,
          ncells
        );
      } else {
        [[maybe_unused]] const auto _chk = [&]() -> AlVal {
          if (ncells >= int64_t{536870912}) {
            throw std::runtime_error(al_str("xa-qs-intern-pair: DAG cell index overflow"));
          } else {
            return nullptr;
          }
        }();
        return xa_qs_hc_u(
          sq,
          roots_rev,
          qid,
          rem,
          al_cons((al_shl(ncells, int64_t{3}) | int64_t{1}), w2),
          mark,
          src_m,
          al_if(al_truthy(fast_p), [&]() { return al_put(hc_f, k, ncells); }, [&]() { return hc_f; }),
          al_if(al_truthy(fast_p), [&]() { return hc_s; }, [&]() { return al_put(hc_s, k, ncells); }),
          misc,
          xa_qs_push_cell(car_w, cdr_w, bytes_rev),
          al_fx_add(ncells, int64_t{1})
        );
      }
    } else if (al_is_pair(top)) {
      return xa_qs_hc_u(
        sq,
        roots_rev,
        qid,
        al_cons(al_head(top), al_cons(al_tail(top), al_cons(mark, rem))),
        w_stk,
        mark,
        src_m,
        hc_f,
        hc_s,
        misc,
        bytes_rev,
        ncells
      );
    } else if (al_is_null(top)) {
      return xa_qs_hc_u(
        sq,
        roots_rev,
        qid,
        rem,
        al_cons(int64_t{7}, w_stk),
        mark,
        src_m,
        hc_f,
        hc_s,
        misc,
        bytes_rev,
        ncells
      );
    } else if (al_is_int(top) &&
      (!al_is_f64(top)) &&
      (top >= int64_t{-268435456}) &&
      (top <= int64_t{268435455})) {
      const auto w0 = al_fx_mul(top, int64_t{8});
      return xa_qs_hc_u(
        sq,
        roots_rev,
        qid,
        rem,
        al_cons(al_if((w0 < int64_t{0}), [&]() { return (w0 + int64_t{4294967296LL}); }, [&]() { return w0; }), w_stk),
        mark,
        src_m,
        hc_f,
        hc_s,
        misc,
        bytes_rev,
        ncells
      );
    } else {
      const auto info = xa_qs_atom_info(
        top,
        al_at_c<0>(misc),
        al_at_c<3>(misc),
        al_at_c<4>(misc),
        al_at_c<5>(misc)
      );
      const auto lbl = al_nth(int64_t{0}, info);
      const auto tag = al_nth(int64_t{1}, info);
      const std::vector<AlVal> m1 = al_vec_set(al_vec_set(al_vec_set(al_vec_set(misc, int64_t{0}, al_nth(int64_t{2}, info)), int64_t{3}, al_nth(int64_t{3}, info)), int64_t{4}, al_nth(int64_t{4}, info)), int64_t{5}, al_nth(int64_t{5}, info)); // !unique
      const auto hit = al_get(src_m, lbl);
      if (!al_is_null(hit)) {
        return xa_qs_hc_u(
          sq,
          roots_rev,
          qid,
          rem,
          al_cons((al_shl(hit, int64_t{3}) | tag), w_stk),
          mark,
          src_m,
          hc_f,
          hc_s,
          m1,
          bytes_rev,
          ncells
        );
      } else {
        const auto idx = al_at_c<2>(m1);
        [[maybe_unused]] const auto _chk = [&]() -> AlVal {
          if (idx >= int64_t{536870912}) {
            throw std::runtime_error(al_str("xa-qs-src-word: source table index overflow"));
          } else {
            return nullptr;
          }
        }();
        const std::vector<AlVal> m2 = al_vec_set(al_vec_set(m1, int64_t{1}, al_cons(lbl, al_at_c<1>(m1))), int64_t{2}, al_fx_add(idx, int64_t{1})); // !unique
        return xa_qs_hc_u(
          sq,
          roots_rev,
          qid,
          rem,
          al_cons((al_shl(idx, int64_t{3}) | tag), w_stk),
          mark,
          al_put(src_m, lbl, idx),
          hc_f,
          hc_s,
          m2,
          bytes_rev,
          ncells
        );
      }
    }
  }
}

/// Hash-cons every static quote of `sq` (`(qid . datum)` entries) into one shared DAG; returns `#(roots-fwd st)`.
[[nodiscard]] AlVal xa_qs_images_loop(auto sq, auto roots_rev, auto st) {
  if (al_is_null(sq)) {
    return std::vector<AlVal>{al_reverse(roots_rev), st};
  } else {
    const auto ent = al_head(sq);
    const auto s1 = al_at_c<1>(st);
    const auto s7 = al_at_c<7>(st);
    const auto s8 = al_at_c<8>(st);
    const AlMap src_m = al_if((al_len(s1) == int64_t{0}), [&]() { return AlMap{}; }, [&]() { return xa_air_copy_to_umap(al_map_keys(s1), s1, AlMap{}); }); // !unique
    const AlMap hc_f = al_if((al_len(s7) == int64_t{0}), [&]() { return AlMap{}; }, [&]() { return xa_air_copy_to_umap(al_map_keys(s7), s7, AlMap{}); }); // !unique
    const AlMap hc_s = al_if((al_len(s8) == int64_t{0}), [&]() { return AlMap{}; }, [&]() { return xa_air_copy_to_umap(al_map_keys(s8), s8, AlMap{}); }); // !unique
    const std::vector<AlVal> misc = std::vector<AlVal>{
      al_at_c<0>(st),
      al_at_c<2>(st),
      al_at_c<3>(st),
      al_at_c<4>(st),
      al_at_c<5>(st),
      al_at_c<6>(st),
    }; // !unique
    return xa_qs_hc_u(
      al_tail(sq),
      roots_rev,
      al_head(ent),
      al_list(al_tail(ent)),
      nullptr,
      std::vector<AlVal>{},
      src_m,
      hc_f,
      hc_s,
      misc,
      al_at_c<9>(st),
      al_at_c<10>(st)
    );
  }
}

/// Static quote entries of the emission-ordered quote list `rquos`, kept in order.
[[nodiscard]] AlVal xa_qs_static_quos(auto rquos, auto acc) {
  if (al_is_null(rquos)) {
    return al_reverse(acc);
  } else if (al_truthy(xa_qs_static_p(al_tail(al_head(rquos))))) {
    return xa_qs_static_quos(al_tail(rquos), al_cons(al_head(rquos), acc));
  } else {
    return xa_qs_static_quos(al_tail(rquos), acc);
  }
}

/// Build a map of static quote IDs for O(1) filtering in `xa-qs-eager-quos`.
[[nodiscard]] AlVal xa_qs_qid_set(auto sq, auto m) {
  if (al_is_null(sq)) {
    return m;
  } else {
    return xa_qs_qid_set(al_tail(sq), al_put(m, al_head(al_head(sq)), true));
  }
}

/// The emission-ordered quote list `rquos` without the static entries in `sq-m`: the quotes `xa_init_program` builds.
[[nodiscard]] AlVal xa_qs_eager_quos(auto rquos, auto sq_m, auto acc) {
  if (al_is_null(rquos)) {
    return al_reverse(acc);
  } else if (al_has(sq_m, al_head(al_head(rquos)))) {
    return xa_qs_eager_quos(al_tail(rquos), sq_m, acc);
  } else {
    return xa_qs_eager_quos(al_tail(rquos), sq_m, al_cons(al_head(rquos), acc));
  }
}

/// Prepend wide-fixnum 8-byte data slots onto reversed data accumulator `acc`.
// local
[[nodiscard]] AlVal xa_qs_wide_items(auto ws, auto acc) {
  if (al_is_null(ws)) {
    return acc;
  } else {
    const auto w = al_head(ws);
    return xa_qs_wide_items(
      al_tail(ws),
      al_cons(al_list(int64_t{48}, xa_qs_word_bytes(al_tail(w))), al_cons(al_list(int64_t{0}, al_head(w)), acc))
    );
  }
}

/// Prepend `(root-byte-off+1, &xq_<qid>)` pairs for each static quote onto reversed data accumulator `acc`.
// local
[[nodiscard]] AlVal xa_qs_root_items(auto roots, auto mod, auto acc) {
  if (al_is_null(roots)) {
    return acc;
  } else {
    const auto r = al_head(roots);
    return xa_qs_root_items(
      al_tail(roots),
      mod,
      al_cons(al_list(int64_t{47}, xa_obj_sym("xq_", al_head(r), mod)), al_cons(al_list(int64_t{46}, al_fx_add(al_fx_mul(al_tail(r), int64_t{24}), int64_t{1})), acc))
    );
  }
}

/// Prepend the source table entries (labels in index order) onto `acc`.
[[nodiscard]] AlVal xa_qs_src_items(auto lbls, auto acc) {
  if (al_is_null(lbls)) {
    return acc;
  } else {
    return xa_qs_src_items(al_tail(lbls), al_cons(al_list(int64_t{47}, al_head(lbls)), acc));
  }
}

/// User-data records for the compact global DAG (`xa_qs_state`, wide fixnums, `xa_qs_src`, `xa_qs_roots`, `xqp_all`)
/// followed by the 16-aligned `.bss` target buffer `xa_qs_cells` (moved to NOBITS by `xa-rt-bss-split`).
[[nodiscard]] AlVal xa_qs_data(auto roots, auto wide_rev, auto srcs, auto packed_bytes, auto ncells, auto mod) {
  const auto bss_bytes = (al_fx_add(al_fx_mul(ncells, int64_t{24}), int64_t{15}) & int64_t{-16});
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(
      al_list(int64_t{46}, bss_bytes),
      al_list(int64_t{46}, xa_list_len(roots)),
      al_list(int64_t{46}, ncells),
      al_list(int64_t{46}, int64_t{0}),
      al_list(int64_t{46}, int64_t{0}),
      al_list(int64_t{46}, int64_t{0}),
      al_list(int64_t{0}, "xa_qs_state"),
      al_list(int64_t{50})
    );
    [[maybe_unused]] const auto _x_th_2 = xa_qs_wide_items(al_reverse(wide_rev), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(int64_t{0}, "xa_qs_src"), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_qs_src_items(srcs, _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(al_list(int64_t{0}, "xa_qs_roots"), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = xa_qs_root_items(roots, mod, _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(al_list(int64_t{0}, "xqp_all"), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(al_list(int64_t{48}, packed_bytes), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(al_list(int64_t{51}), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(al_list(int64_t{0}, "xa_qs_cells"), _x_th_9);
    return al_cons(al_list(int64_t{49}, bss_bytes), _x_th_10);
  }());
}

/// Append one field unpack of `xa_qs_fix`: load u32 `[rdi+src-off]`, decode tag 1 (DAG cell), 2 (source slot),
/// 4 (static string), or sign-extended small fixnum / nil (7), and store the 64-bit value at `[rdx+dst-off]`.
[[nodiscard]] AlVal xa_qs_fix_field_ir(auto src_off, auto dst_off, auto sfx, auto acc) {
  const auto la = al_cat(".Lxa_qs_fa", sfx);
  const auto lb = al_cat(".Lxa_qs_fb", sfx);
  const auto lc = al_cat(".Lxa_qs_fc", sfx);
  const auto le = al_cat(".Lxa_qs_fe", sfx);
  return xa_asm(
    acc,
    mov_rm32(int64_t{0}, int64_t{7}, src_off),
    mov_rr(int64_t{9}, int64_t{0}),
    and_ri(int64_t{9}, int64_t{7}),
    cmp_ri(int64_t{9}, int64_t{1}),
    jcc("ne", la),
    shr_ri(int64_t{0}, int64_t{3}),
    imul_rri(int64_t{0}, int64_t{0}, int64_t{24}),
    add_rr(int64_t{0}, int64_t{6}),
    add_ri(int64_t{0}, int64_t{1}),
    jmp(le),
    label(la),
    cmp_ri(int64_t{9}, int64_t{2}),
    jcc("ne", lb),
    shr_ri(int64_t{0}, int64_t{3}),
    mov_rx64(int64_t{0}, int64_t{8}, int64_t{0}),
    mov_rm(int64_t{0}, int64_t{0}, int64_t{0}),
    jmp(le),
    label(lb),
    cmp_ri(int64_t{9}, int64_t{4}),
    jcc("ne", lc),
    shr_ri(int64_t{0}, int64_t{3}),
    mov_rx64(int64_t{0}, int64_t{8}, int64_t{0}),
    add_ri(int64_t{0}, int64_t{2}),
    jmp(le),
    label(lc),
    shl_ri(int64_t{0}, int64_t{32}),
    sar_ri(int64_t{0}, int64_t{32}),
    label(le),
    mov_mr(int64_t{2}, dst_off, int64_t{0})
  );
}

/// Raw `xa_qs_chk` / `xa_qs_fix` routines (forward IR). `xa_qs_chk` returns immediately when `[xa_qs_state]` is set;
/// otherwise it takes the spin lock at `[xa_qs_state+8]`, optionally kicks `rt_w2s_qs_pf_kick` on `xa_qs_cells`,
/// runs `xa_qs_fix` to unpack `xqp_all` into `.bss` `xa_qs_cells` and populate all `xq_*` root slots, publishes the
/// flag and unlocks while preserving flags and every register.
[[nodiscard]] AlVal xa_qs_routines_ir() {
  const auto pushfq = al_bytes_byte(int64_t{156});
  const auto popfq = al_bytes_byte(int64_t{157});
  const auto a0 = xa_asm(
    nullptr,
    label("xa_qs_chk"),
    ascii(pushfq),
    push(int64_t{0}),
    mov_rrip(int64_t{0}, "xa_qs_state"),
    test_rr(int64_t{0}, int64_t{0}),
    jcc("e", ".Lxa_qs_slow"),
    pop(int64_t{0}),
    ascii(popfq),
    ret(),
    label(".Lxa_qs_slow"),
    push(int64_t{3}),
    push(int64_t{1}),
    push(int64_t{2}),
    push(int64_t{6}),
    push(int64_t{7}),
    push(int64_t{8}),
    push(int64_t{9}),
    push(int64_t{10}),
    push(int64_t{11}),
    lea_rip(int64_t{3}, "xa_qs_state"),
    mov_rm(int64_t{0}, int64_t{3}, int64_t{16}),
    cmp_ri(int64_t{0}, int64_t{1}),
    jcc("ne", ".Lxa_qs_retry"),
    mov_rgs(int64_t{0}, int64_t{224}),
    push(int64_t{0}),
    mov_rr(int64_t{3}, int64_t{4}),
    and_ri(int64_t{4}, int64_t{-16}),
    lea_rip(int64_t{7}, "xa_qs_state"),
    add_ri(int64_t{7}, int64_t{16}),
    lea_rip(int64_t{6}, "xa_qs_cells"),
    mov_rm(int64_t{2}, int64_t{7}, int64_t{24}),
    add_rr(int64_t{2}, int64_t{6}),
    call("rt_w2s_qs_pf_kick"),
    mov_rr(int64_t{4}, int64_t{3}),
    pop(int64_t{0}),
    mov_gsr(int64_t{224}, int64_t{0}),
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
    pop(int64_t{7}),
    pop(int64_t{6}),
    pop(int64_t{2}),
    pop(int64_t{1}),
    pop(int64_t{3}),
    pop(int64_t{0}),
    ascii(popfq),
    ret()
  );
  return xa_qs_fix_ir(a0);
}

/// Append leaf `xa_qs_fix` IR onto reversed accumulator `a0` and return the combined forward IR list.
/// Unpacks `xqp_all` into `.bss` `xa_qs_cells` and populates `xa_qs_roots` without touching `rsp`/`rbp`/XMM.
[[nodiscard]] AlVal xa_qs_fix_ir(auto a0) {
  const auto a1 = xa_asm(
    a0,
    label("xa_qs_fix"),
    lea_rip(int64_t{6}, "xa_qs_cells"),
    mov_rr(int64_t{2}, int64_t{6}),
    lea_rip(int64_t{7}, "xqp_all"),
    mov_rm(int64_t{1}, int64_t{3}, int64_t{24}),
    lea_rip(int64_t{8}, "xa_qs_src"),
    mov_ri(int64_t{11}, int64_t{6152}),
    label(".Lxa_qs_cell"),
    test_rr(int64_t{1}, int64_t{1}),
    jcc("e", ".Lxa_qs_roots"),
    mov_mr(int64_t{2}, int64_t{0}, int64_t{11})
  );
  const auto a2 = xa_qs_fix_field_ir(
    int64_t{4},
    int64_t{16},
    "d",
    xa_qs_fix_field_ir(int64_t{0}, int64_t{8}, "a", a1)
  );
  return al_reverse(xa_asm(
    a2,
    add_ri(int64_t{7}, int64_t{8}),
    add_ri(int64_t{2}, int64_t{24}),
    sub_ri(int64_t{1}, int64_t{1}),
    jmp(".Lxa_qs_cell"),
    label(".Lxa_qs_roots"),
    lea_rip(int64_t{7}, "xa_qs_roots"),
    mov_rm(int64_t{1}, int64_t{3}, int64_t{32}),
    label(".Lxa_qs_rloop"),
    test_rr(int64_t{1}, int64_t{1}),
    jcc("e", ".Lxa_qs_done"),
    mov_rm(int64_t{0}, int64_t{7}, int64_t{0}),
    add_rr(int64_t{0}, int64_t{6}),
    mov_rm(int64_t{9}, int64_t{7}, int64_t{8}),
    mov_mr(int64_t{9}, int64_t{0}, int64_t{0}),
    add_ri(int64_t{7}, int64_t{16}),
    sub_ri(int64_t{1}, int64_t{1}),
    jmp(".Lxa_qs_rloop"),
    label(".Lxa_qs_done"),
    ret()
  ));
}

/// Startup IR run first in `xa_init_program` when the global DAG has 64Ki+ cells: it calls `rt_w2s_qs_prefault`
/// over the `.bss` cell buffer `[xa_qs_cells, xa_qs_cells + bss_bytes)`.
[[nodiscard]] AlVal xa_qs_prefault_ir() {
  return al_reverse(xa_asm(
    nullptr,
    lea_rip(int64_t{7}, "xa_qs_state"),
    add_ri(int64_t{7}, int64_t{16}),
    lea_rip(int64_t{6}, "xa_qs_cells"),
    mov_rm(int64_t{2}, int64_t{7}, int64_t{24}),
    add_rr(int64_t{2}, int64_t{6}),
    call("rt_w2s_qs_prefault")
  ));
}

/// `xa-air-m4b-compile-init-program` for the par-fused M4b paths, whose workers rewrote every static quote slot load
/// (`xa-qs-rewrite-ir`). Returns `((cmod . sst) . qs-data)`: static quotes are hash-consed into one compact global
/// DAG unpacked lazily into `.bss` `xa_qs_cells`, while small quotes stay in `xa_init_program`.
[[nodiscard]] AlVal xa_air_m4b_compile_init_program_qs(auto cmod, auto top_fn, auto sst) {
  const auto qmod0 = xa_cmod_upd(cmod, al_sym(":code"), nullptr, al_sym(":cold"), nullptr);
  const auto sq = xa_qs_static_quos(al_reverse(xa_cmod_xcmquos(qmod0)), nullptr);
  if (al_is_null(sq)) {
    return al_cons(xa_air_m4b_init_program_core(
      qmod0,
      al_reverse(xa_cmod_xcmquos(qmod0)),
      top_fn,
      sst,
      nullptr
    ), nullptr);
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
    const auto pre_ir = al_if(al_truthy(xa_qs_prefault_p(ncells)), [&]() { return xa_qs_prefault_ir(); }, [&]() { return nullptr; });
    const auto eager = xa_qs_eager_quos(
      al_reverse(xa_cmod_xcmquos(qmod1)),
      xa_qs_qid_set(sq, AlMap{}),
      nullptr
    );
    const auto ipr = xa_air_m4b_init_program_core(qmod1, eager, top_fn, sst, pre_ir);
    const auto sst2 = xa_stream_add_ir(xa_qs_routines_ir(), int64_t{4194304}, al_tail(ipr));
    const auto packed = al_bytes_concat(al_reverse(al_at_c<9>(st1)));
    return al_cons(al_cons(al_head(ipr), sst2), xa_qs_data(
      al_at_c<0>(ir),
      al_at_c<5>(st1),
      al_reverse(al_at_c<2>(st1)),
      packed,
      ncells,
      qmod1
    ));
  }
}

/// Build pooled AOT data, then append the separately laid-out static quote images when present.
[[nodiscard]] AlVal xa_air_m4b_user_data_qs(auto mod, auto qsd) {
  const auto data = xa_build_user_data_pooled(mod);
  if (al_is_null(qsd)) {
    return data;
  } else {
    return xa_append_fast(data, qsd);
  }
}

/// Compile `xa_init_program` for M4b ELF binaries, honoring `rt_opt_sbworker` skip and 16-byte stack alignment.
[[nodiscard]] AlVal xa_air_m4b_compile_init_program(auto cmod, auto top_fn, auto sst) {
  const auto qmod0 = xa_cmod_upd(cmod, al_sym(":code"), nullptr, al_sym(":cold"), nullptr);
  return xa_air_m4b_init_program_core(
    qmod0,
    al_reverse(xa_cmod_xcmquos(qmod0)),
    top_fn,
    sst,
    nullptr
  );
}

/// Init program body over the code-reset module `qmod0`, building the emission-ordered quotes `rquos`; the forward
/// IR `pre-ir` runs right after the prologue, before symbol interning.
[[nodiscard]] AlVal xa_air_m4b_init_program_core(auto qmod0, auto rquos, auto top_fn, auto sst, auto pre_ir) {
  const auto initregs = al_list(int64_t{3}, int64_t{14}, int64_t{15});
  const auto ctx0 = make_xa_fnctx(
    "",
    "",
    nullptr,
    nullptr,
    int64_t{0},
    int64_t{0},
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    initregs,
    int64_t{0},
    nullptr
  );
  if (xa_list_len(rquos) >= int64_t{16}) {
    const auto pi = xa_init_preintern_quotes(rquos, int64_t{0}, int64_t{0}, int64_t{0}, nullptr, qmod0);
    const auto maxs = al_nth(int64_t{0}, pi);
    const auto totw = al_nth(int64_t{1}, pi);
    const auto wquos = al_nth(int64_t{2}, pi);
    const auto smod2 = al_nth(int64_t{3}, pi);
    const auto nslots0 = (int64_t{3} + maxs);
    const auto nslots = al_if(((nslots0 & int64_t{1}) == int64_t{0}), [&]() { return al_fx_add(nslots0, int64_t{1}); }, [&]() { return nslots0; });
    const auto objpfx = xa_cmod_xcmobjpfx(smod2);
    const auto pbuf0 = xa_asm(nullptr, label("xa_init_program"));
    const auto pbuf1 = xa_rt_pro_with(nslots, int64_t{0}, pbuf0);
    const auto pbuf2 = xa_init_syms_buf(
      al_reverse(xa_cmod_xcmsymord(smod2)),
      objpfx,
      xa_rev_prepend(pre_ir, pbuf1)
    );
    const auto pbuf3 = xa_init_bigs_buf(al_reverse(xa_cmod_xcmbigord(smod2)), objpfx, pbuf2);
    const auto sst1 = xa_stream_add_ir(xa_peephole_for_mod(al_reverse(pbuf3), smod2), int64_t{4194304}, sst);
    const auto sst2 = xa_init_stream_par_quotes(
      wquos,
      rquos,
      totw,
      int64_t{0},
      xa_cmod_o2_p(smod2),
      smod2,
      int64_t{4194304},
      sst1
    );
    const auto fbuf = xa_asm(nullptr, call("rt_freeze_const_globals"));
    const auto topcode = al_if(al_is_null(xa_cmod_xcmtops(smod2)), [&]() { return nullptr; }, [&]() { return xa_asm(nullptr, call(al_cat("xfn_", top_fn))); });
    const auto tpr = xa_emit_init_topcode(topcode, true, smod2, fbuf);
    const auto smod2b = al_tail(tpr);
    const auto tbuf = xa_rt_epi_onto(al_head(tpr));
    const auto sst3 = xa_stream_add_ir(xa_peephole_for_mod(al_reverse(tbuf), smod2b), int64_t{4194304}, sst2);
    const auto smod3 = xa_cmod_upd(smod2b, al_sym(":code"), nullptr);
    return al_cons(smod3, sst3);
  } else {
    const auto rq = xa_init_quotes_loop(rquos, ctx0, qmod0);
    const auto ctx2 = al_head(rq);
    const auto qmod1 = al_tail(rq);
    const auto quocode = al_reverse(xa_cmod_xcmcode(qmod1));
    const auto smod2 = xa_cmod_upd(qmod1, al_sym(":code"), nullptr);
    const auto objpfx = xa_cmod_xcmobjpfx(smod2);
    const auto nslots0 = (int64_t{3} + xa_fnctx_xfcmaxslot(ctx2));
    const auto nslots = al_if(((nslots0 & int64_t{1}) == int64_t{0}), [&]() { return al_fx_add(nslots0, int64_t{1}); }, [&]() { return nslots0; });
    const auto buf = xa_asm(nullptr, label("xa_init_program"));
    const auto buf_2 = xa_rt_pro_with(nslots, int64_t{0}, buf);
    const auto buf_3 = xa_init_syms_buf(
      al_reverse(xa_cmod_xcmsymord(smod2)),
      objpfx,
      xa_rev_prepend(pre_ir, buf_2)
    );
    const auto buf_4 = xa_init_bigs_buf(al_reverse(xa_cmod_xcmbigord(smod2)), objpfx, buf_3);
    const auto buf_5 = xa_rev_prepend(quocode, buf_4);
    const auto buf_6 = xa_asm(buf_5, call("rt_freeze_const_globals"));
    const auto topcode = al_if(al_is_null(xa_cmod_xcmtops(smod2)), [&]() { return nullptr; }, [&]() { return xa_asm(nullptr, call(al_cat("xfn_", top_fn))); });
    const auto tpr = xa_emit_init_topcode(topcode, true, smod2, buf_6);
    const auto smod2b = al_tail(tpr);
    const auto buf_7 = xa_rt_epi_onto(al_head(tpr));
    const auto opt = xa_peephole_for_mod(al_reverse(buf_7), smod2b);
    const auto sst2 = xa_stream_add_ir(opt, int64_t{4194304}, sst);
    const auto smod3 = xa_cmod_upd(smod2b, al_sym(":code"), nullptr);
    return al_cons(smod3, sst2);
  }
}

/// Resolve referenced builtin closure labels (`rt_clo_*`) to their underlying runtime function names as tree-shaking roots.
[[nodiscard]] AlVal xa_air_m4b_bclo_target_fns(auto refs, auto tbl, auto acc) {
  if (al_is_null(refs)) {
    return acc;
  } else {
    const auto hit = xa_sb_get(al_head(refs), tbl);
    if (al_is_null(hit)) {
      return xa_air_m4b_bclo_target_fns(al_tail(refs), tbl, acc);
    } else {
      return xa_air_m4b_bclo_target_fns(
        al_tail(refs),
        tbl,
        al_cons(al_nth(int64_t{0}, al_tail(hit)), acc)
      );
    }
  }
}

/// Deduplicate a concatenated list of builtin closure label names while preserving first-seen order.
[[nodiscard]] AlVal xa_air_m4b_merge_bclos_loop(auto xs, auto seen, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto x = al_head(xs);
    if (al_is_null(xa_sb_get(x, seen))) {
      return xa_air_m4b_merge_bclos_loop(al_tail(xs), xa_sb_put(x, true, seen), al_cons(x, acc));
    } else {
      return xa_air_m4b_merge_bclos_loop(al_tail(xs), seen, acc);
    }
  }
}

/// Merge two builtin-closure reference lists without duplicates.
[[nodiscard]] AlVal xa_air_m4b_merge_bclos(auto a, auto b) {
  return xa_air_m4b_merge_bclos_loop(xa_append_fast(a, b), AlMap{}, nullptr);
}

/// Runtime functions the fixed M4b trampolines, startup and CLI paths call in every static ELF, whatever the program.
[[nodiscard]] AlVal xa_air_m4b_static_rt_roots() {
  return al_list(
    "rt_gc_run",
    "rt_intern_buf",
    "rt_err_notfn",
    "rt_err_arity",
    "rt_err_arity_clo",
    "rt_err_type",
    "rt_err_i64_val",
    "rt_err_catch_depth",
    "rt_fatal_str",
    "rt_b_vec",
    "rt_arena_unwind_to",
    "rt_arena_unwind_to_depth",
    "rt_sigaction_ign_pipe",
    "rt_init_main_stk",
    "rt_w1s_init_heap",
    "rt_freeze_const_globals",
    "rt_find_export",
    "rt_write_cstr",
    "rt_write_all",
    "rt_w1s_str_from_cstr",
    "rt_b_cons",
    "rt_b_reverse",
    "rt_prim_oob",
    "rt_sb_stack_err",
    "rt_alloc",
    "rt_alloc_slow",
    "rt_rem_slot",
    "rt_cli_env_telemetry",
    "rt_print_profile"
  );
}

/// Minimal startup roots for compact shaken static ELFs (`dd-p` adds `m4b_parse_cli_dashdash` deps when `cli-args` is live).
[[nodiscard]] AlVal xa_air_m4b_static_rt_roots_compact(auto dd_p) {
  const auto base = al_list(
    "rt_intern_buf",
    "rt_freeze_const_globals",
    "rt_sigaction_ign_pipe",
    "rt_init_main_stk",
    "rt_w1s_init_heap",
    "rt_find_export",
    "rt_write_cstr",
    "rt_write_all",
    "rt_cli_env_telemetry",
    "rt_print_profile",
    "rt_fatal_str",
    "rt_call_clo"
  );
  if (al_truthy(dd_p)) {
    return al_cons("rt_w1s_str_from_cstr", al_cons("rt_b_cons", base));
  } else {
    return base;
  }
}

/// Runtime calls only the generic startup dispatcher emits; an exported xa-cli-main already owns argument handling.
[[nodiscard]] AlVal xa_air_m4b_generic_cli_roots() {
  return al_list(
    "rt_cstr_to_num",
    "rt_b_parse_lisp",
    "rt_cli_args_list",
    "rt_apply_list",
    "rt_w1s_str_from_cstr",
    "rt_b_cons",
    "rt_b_reverse",
    "rt_cli_file_arg",
    "rt_cli_aln_file_arg",
    "rt_cli_aln_manifest",
    "rt_cli_validate_flags",
    "rt_cli_run_repl",
    "rt_cli_run_comp_daemon",
    "rt_cli_emit_result"
  );
}

/// Check every exported function in `names` against `funs`: mode `'zero` requires arity == 0, `'repl` checks arity == 2 or -1.
// local
[[nodiscard]] AlVal xa_air_m4b_exports_arity_loop(auto names, auto cmod, auto funs, auto mode) {
  if (al_is_null(names)) {
    return al_eq(mode, al_sym("zero"));
  } else {
    const auto nm = al_head(names);
    if (!(al_truthy(xa_air_m4b_export_p(cmod, nm)))) {
      return xa_air_m4b_exports_arity_loop(al_tail(names), cmod, funs, mode);
    } else {
      const auto rec = xa_sb_get_val(nm, funs);
      const auto ar = al_if(al_is_pair(rec), [&]() { return al_nth(int64_t{1}, rec); }, [&]() { return int64_t{-1}; });
      if (al_eq(mode, al_sym("zero"))) {
        if (al_is_int(ar) && (ar == int64_t{0})) {
          return xa_air_m4b_exports_arity_loop(al_tail(names), cmod, funs, mode);
        } else {
          return nullptr;
        }
      } else if (al_is_int(ar) && ((ar == int64_t{2}) || (ar == int64_t{-1}))) {
        return true;
      } else {
        return xa_air_m4b_exports_arity_loop(al_tail(names), cmod, funs, mode);
      }
    }
  }
}

/// True when every exported function in `cmod` has fixed arity 0 (so CLI argument flags cannot invoke any export).
[[nodiscard]] AlVal xa_air_m4b_exports_all_zero_p(auto cmod) {
  return al_and(
    (!al_is_null(cmod)),
    [&]() -> AlVal {
      return xa_air_m4b_exports_arity_loop(
        xa_cmod_xcmfunord(cmod),
        cmod,
        xa_cmod_xcmfuns(cmod),
        al_sym("zero")
      );
    }
  );
}

/// True when at least one exported function in `cmod` can serve as a 2-arg `--repl-step` handler (arity 2 or variadic).
[[nodiscard]] AlVal xa_air_m4b_exports_has_repl_step_p(auto cmod) {
  return al_and(
    (!al_is_null(cmod)),
    [&]() -> AlVal {
      return xa_air_m4b_exports_arity_loop(
        xa_cmod_xcmfunord(cmod),
        cmod,
        xa_cmod_xcmfuns(cmod),
        al_sym("repl")
      );
    }
  );
}

/// Compute the shaken x86-64 trampoline bitmask from `cli-main-p`, kept runtime set `rt-kept`, `u-refs`, and `bclo-refs0`.
[[nodiscard]] AlVal xa_air_m4b_tramp_mask_from_kept(auto cli_main_p, auto rt_kept, auto u_refs, auto bclo_refs0) {
  const auto m0 = (al_truthy(cli_main_p) ? int64_t{1} : int64_t{0});
  const auto m1 = al_if(al_truthy(xa_sb_has_p("rt_gc_run", rt_kept)), [&]() { return (m0 | int64_t{2}); }, [&]() { return m0; });
  const auto try_p = al_or(
    xa_sb_has_p("rt_b_xa_try", rt_kept),
    [&]() -> AlVal {
      return al_or(
        xa_air_rt_refs_use_try_p(u_refs),
        [&]() -> AlVal {
          return al_or(
            xa_sb_has_p("rt_w2p_try_fresh_arena", rt_kept),
            [&]() -> AlVal {
              return xa_sb_has_p("rt_w2p_exec_future_inline_try", rt_kept);
            }
          );
        }
      );
    }
  );
  const auto catch_p = al_and(
    (!al_truthy(try_p)),
    [&]() -> AlVal {
      return al_or(
        xa_sb_has_p("rt_catch_barrier", rt_kept),
        [&]() -> AlVal {
          return al_or(
            xa_sb_has_p("rt_unwind_return", rt_kept),
            [&]() -> AlVal {
              return al_or(
                xa_sb_has_p("rt_bad_ret", rt_kept),
                [&]() -> AlVal {
                  return al_or(
                    xa_sb_has_p("rt_w2p_call_clo_barrier", rt_kept),
                    [&]() -> AlVal {
                      return al_or(
                        xa_air_rt_in_list_p("rt_catch_barrier", u_refs),
                        [&]() -> AlVal {
                          return xa_air_rt_in_list_p("rt_unwind_return", u_refs);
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
    }
  );
  const auto m2 = [&]() -> AlVal {
    if (al_truthy(try_p)) {
      return (m1 | int64_t{4});
    } else if (al_truthy(catch_p)) {
      return (m1 | int64_t{1024});
    } else {
      return m1;
    }
  }();
  const auto m3 = [&]() -> AlVal {
    if (al_truthy(xa_sb_has_p("rt_clone_thread", rt_kept)) ||
      al_truthy(xa_sb_has_p("rt_pal_spawn_thread", rt_kept)) ||
      al_truthy(xa_sb_has_p("rt_pal_thread_spawn", rt_kept))) {
      return (m2 | int64_t{8});
    } else {
      return m2;
    }
  }();
  const auto m4 = [&]() -> AlVal {
    if (al_truthy(xa_sb_has_p("rt_tail_guard", rt_kept)) ||
      al_truthy(xa_sb_has_p("rt_tail_guard_chk", rt_kept)) ||
      al_truthy(xa_air_rt_in_list_p("rt_tail_guard", u_refs))) {
      return (m3 | int64_t{32});
    } else {
      return m3;
    }
  }();
  const auto m5 = [&]() -> AlVal {
    if (al_truthy(xa_sb_has_p("rt_call_clo_vec", rt_kept)) ||
      al_truthy(xa_sb_has_p("rt_b_apply", rt_kept)) ||
      al_truthy(xa_sb_has_p("rt_w1s_apply", rt_kept)) ||
      al_truthy(xa_sb_has_p("rt_apply_list", rt_kept)) ||
      al_truthy(xa_sb_has_p("rt_apply_list_plain", rt_kept)) ||
      al_truthy(xa_sb_has_p("rt_w2p_task_vec_entry", rt_kept)) ||
      al_truthy(xa_sb_has_p("rt_call_clo_task_vec", rt_kept))) {
      return (m4 | int64_t{64});
    } else {
      return m4;
    }
  }();
  const auto m6 = [&]() -> AlVal {
    if (al_truthy(xa_sb_has_p("rt_b_cli_args", rt_kept)) ||
      al_truthy(xa_air_rt_in_list_p("rt_b_cli_args", u_refs)) ||
      al_truthy(xa_air_rt_in_list_p("rt_clo_cli_args", bclo_refs0))) {
      return (m5 | int64_t{128});
    } else {
      return m5;
    }
  }();
  const auto sblj_p = al_or(
    try_p,
    [&]() -> AlVal {
      return al_or(
        xa_sb_has_p("rt_fatal_str", rt_kept),
        [&]() -> AlVal {
          return al_or(
            xa_sb_has_p("rt_b_error", rt_kept),
            [&]() -> AlVal {
              return al_or(
                xa_sb_has_p("rt_w2s_error_uncaught", rt_kept),
                [&]() -> AlVal {
                  return al_or(
                    xa_sb_has_p("rt_sb_longjmp", rt_kept),
                    [&]() -> AlVal {
                      return al_or(
                        xa_sb_has_p("rt_jit_invoke_tramp", rt_kept),
                        [&]() -> AlVal {
                          return xa_sb_has_p("rt_w2p_actor_catch", rt_kept);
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
    }
  );
  const auto m7 = al_if(al_truthy(sblj_p), [&]() { return (m6 | int64_t{256}); }, [&]() { return m6; });
  if (al_truthy(xa_sb_has_p("rt_crc32c_raw", rt_kept)) ||
    al_truthy(xa_sb_has_p("rt_crc32c_hw", rt_kept))) {
    return (m7 | int64_t{512});
  } else {
    return m7;
  }
}

/// Prove the startup lookup for export name `nm` succeeds using the exact export rules of `xa-build-user-data`.
[[nodiscard]] AlVal xa_air_m4b_export_p(auto cmod, auto nm) {
  return al_and(
    xa_sb_has_p(nm, xa_cmod_xcmfuns(cmod)),
    [&]() -> AlVal {
      return al_and(
        xa_str_in_list_p(nm, xa_cmod_xcmfunord(cmod)),
        [&]() -> AlVal {
          return [&]() -> AlVal {
            const auto exps = xa_cmod_xcmexports(cmod);
            if (al_is_null(exps)) {
              return al_is_null(xa_sb_get_val(nm, xa_cmod_xcmlocals(cmod)));
            } else {
              return xa_str_in_list_p(nm, exps);
            }
          }();
        }
      );
    }
  );
}

/// Prove the startup lookup succeeds using the same export rules as xa-build-user-data, not mere name presence.
[[nodiscard]] AlVal xa_air_m4b_main_export_p(auto cmod) {
  return xa_air_m4b_export_p(cmod, "xa-cli-main");
}

/// True when `cmod` exports both `--compile-daemon` hooks (`xa-daemon-prefix` and `xa-daemon-compile`).
[[nodiscard]] AlVal xa_air_m4b_daemon_export_p(auto cmod) {
  return al_and(
    xa_air_m4b_export_p(cmod, "xa-daemon-prefix"),
    [&]() -> AlVal {
      return xa_air_m4b_export_p(cmod, "xa-daemon-compile");
    }
  );
}

/// Build the set of runtime functions directly called by M4b trampolines, quote/bignum init, and builtin closures for RT tree-shaking.
[[nodiscard]] AlVal xa_air_m4b_extra_roots_opts(auto cmod, auto bclo_refs, auto bclo_tbl, auto uses_jit_p) {
  const auto base = xa_air_m4b_static_rt_roots();
  const auto r0a = al_if(al_truthy(xa_air_m4b_main_export_p(cmod)), [&]() { return base; }, [&]() { return xa_rev_prepend(xa_air_m4b_generic_cli_roots(), base); });
  const auto r0 = al_if(al_truthy(uses_jit_p), [&]() { return al_cons("rt_sandbox_worker_main", al_cons("rt_w2s_jit_cli_exec", al_cons("rt_w2s_jit_cli_cleanup", r0a))); }, [&]() { return r0a; });
  [[maybe_unused]] const auto _x_th_1 = al_if(al_is_null(xa_cmod_xcmbigord(cmod)), [&]() { return r0; }, [&]() { return al_cons("rt_cstr_to_num", r0); });
  [[maybe_unused]] const auto _x_th_2 = xa_air_rt_scan_quos_roots(xa_cmod_xcmquos(cmod), nullptr, _x_th_1);
  return xa_air_m4b_bclo_target_fns(bclo_refs, bclo_tbl, _x_th_2);
}

/// True when the shaken runtime retains any SHA-256 routine that calls `rt_sha256_blocks_shani`.
// local
[[nodiscard]] AlVal xa_rt_shani_needed_p(auto rt_names) {
  return xa_air_m4b_rt_shani_needed_p(rt_names);
}

/// Emit minimal fallback stubs for shaken-out JIT/sandbox CLI entrypoints (`rt_sandbox_worker_main`, `rt_w2s_jit_cli_*`) in non-JIT M4b builds.
/// `rt-names` is the name -> t membership map of the kept runtime routines.
[[nodiscard]] AlVal xa_air_m4b_nonjit_stubs_ir(auto rt_names) {
  const auto a0 = nullptr;
  const auto a1 = [&]() -> AlVal {
    if (al_is_null(xa_sb_has_p("rt_sandbox_worker_main", rt_names))) {
      return xa_asm(
        a0,
        label("rt_sandbox_worker_main"),
        mov_ri(int64_t{7}, int64_t{1}),
        mov_ri(int64_t{0}, int64_t{231}),
        syscall()
      );
    } else {
      return a0;
    }
  }();
  const auto a2 = [&]() -> AlVal {
    if (!(al_truthy(xa_sb_has_p("rt_w2s_jit_cli_exec", rt_names)) ||
      al_truthy(xa_sb_has_p("rt_aot_jit_cli_exec", rt_names)))) {
      return xa_asm(
        a1,
        label("rt_w2s_jit_cli_exec"),
        mov_ri(int64_t{7}, int64_t{1}),
        mov_ri(int64_t{0}, int64_t{231}),
        syscall()
      );
    } else {
      return a1;
    }
  }();
  const auto a3 = al_if(al_is_null(xa_sb_has_p("rt_w2s_jit_cli_cleanup", rt_names)), [&]() { return xa_asm(a2, label("rt_w2s_jit_cli_cleanup"), ret()); }, [&]() { return a2; });
  const auto base = al_reverse(xa_air_m4b_standalone_jit_stubs(xa_air_rt_standalone_jit_alts(), rt_names, a3));
  const auto with_shani = al_if(al_truthy(xa_rt_shani_needed_p(rt_names)), [&]() { return xa_append_fast(base, al_reverse(xa_air_m4b_tramp_shani_only_ir(nullptr))); }, [&]() { return base; });
  const auto with_aead = al_if(al_truthy(xa_rt_aead_needed_p(rt_names)), [&]() { return xa_append_fast(with_shani, xa_rt_aead_x64_ir()); }, [&]() { return with_shani; });
  const auto with_ecc = al_if(al_truthy(xa_rt_ecc_needed_p(rt_names)), [&]() { return xa_append_fast(with_aead, xa_rt_ecc_x64_ir()); }, [&]() { return with_aead; });
  const auto with_modexp = al_if(al_truthy(xa_rt_modexp_needed_p(rt_names)), [&]() { return xa_append_fast(with_ecc, xa_rt_modexp_x64_ir()); }, [&]() { return with_ecc; });
  if (al_truthy(xa_rt_ffi_bmi2_needed_p(rt_names))) {
    return xa_append_fast(with_modexp, xa_rt_ffi_bmi2_x64_ir());
  } else {
    return with_modexp;
  }
}

/// Emit the 16 `rt_err_i64_r0..15` compatibility stubs jumping to `rt_err_not_num` for JIT-emitted code in M4b binaries.
[[nodiscard]] AlVal xa_air_m4b_jit_err_i64_stubs(auto i, auto acc) {
  if (i > int64_t{15}) {
    return acc;
  } else {
    return xa_air_m4b_jit_err_i64_stubs(
      (i + int64_t{1}),
      xa_asm(acc, label(al_cat("rt_err_i64_r", al_str(i))), jmp("rt_err_not_num"))
    );
  }
}

/// Emit JIT runtime compatibility bridges (`rt_bytes_notstr`, `rt_cons_slow`, `rt_f64_xmm0_to_int`, `rt_err_i64_r*`) and AEAD + ECC HW leaves for M4b.
[[nodiscard]] AlVal xa_air_m4b_jit_compat_ir() {
  return xa_append_fast(
    al_reverse(xa_air_m4b_jit_err_i64_stubs(
      int64_t{0},
      xa_asm(
        nullptr,
        label("rt_bytes_notstr"),
        jmp("rt_err_not_str"),
        label("rt_f64_xmm0_to_int"),
        movq_rx(int64_t{1}, int64_t{0}),
        shr_ri(int64_t{1}, int64_t{52}),
        and_ri(int64_t{1}, int64_t{2047}),
        cmp_ri(int64_t{1}, int64_t{2047}),
        jcc("e", "rt_err_type"),
        cvttsd2si_rx(int64_t{7}, int64_t{0}),
        mov_ri(int64_t{1}, int64_t{1}),
        shl_ri(int64_t{1}, int64_t{63}),
        cmp_rr(int64_t{7}, int64_t{1}),
        jcc("ne", "rt_i64_to_val"),
        movq_rx(int64_t{1}, int64_t{0}),
        mov_ri(int64_t{2}, int64_t{50144}),
        shl_ri(int64_t{2}, int64_t{48}),
        cmp_rr(int64_t{1}, int64_t{2}),
        jcc("ne", "rt_err_type"),
        jmp("rt_i64_to_val")
      )
    )),
    xa_append_fast(
      al_reverse(xa_air_m4b_tramp_shani_only_ir(nullptr)),
      xa_append_fast(
        xa_rt_aead_x64_ir(),
        xa_append_fast(
          xa_rt_ecc_x64_ir(),
          xa_append_fast(xa_rt_modexp_x64_ir(), xa_rt_ffi_bmi2_x64_ir())
        )
      )
    )
  );
}

/// Append unseen string references from `xs` into `acc` while updating the deduplication map `seen`.
[[nodiscard]] AlVal xa_air_m4b_dedup_refs_loop(auto xs, auto seen, auto acc) {
  if (al_is_null(xs)) {
    return al_cons(seen, acc);
  } else {
    const auto x = al_head(xs);
    if (al_is_str(x) && al_is_null(xa_sb_get(x, seen))) {
      return xa_air_m4b_dedup_refs_loop(al_tail(xs), xa_sb_put(x, true, seen), al_cons(x, acc));
    } else {
      return xa_air_m4b_dedup_refs_loop(al_tail(xs), seen, acc);
    }
  }
}

/// Scan newly prepended prefix `[cur .. stop)` of a bclo accumulator for full-runtime references in O(delta).
// local
[[nodiscard]] AlVal xa_air_m4b_any_full_rt_until_p(auto cur, auto stop) {
  if (al_is_null(cur) || al_eq(cur, stop)) {
    return nullptr;
  } else if (al_truthy(xa_air_m4b_full_runtime_ref_p(al_head(cur)))) {
    return true;
  } else {
    return xa_air_m4b_any_full_rt_until_p(al_tail(cur), stop);
  }
}

/// Lower one fused worker chunk `hfuncs` through H-opt -> H2L -> L-opt -> optional `--profile` fid tag,
/// collecting runtime-shaker refs, builtin-closure refs, and JIT usage while returning `(list lfuncs jit bseen bacc rt-acc)`.
// local
[[nodiscard]] AlVal xa_air_m4b_par_fused_lower_loop(auto hfuncs, auto data_kinds, auto bclo_tbl, auto jit_p, auto bclo_seen, auto bclo_acc, auto rt_seen, auto rt_acc, auto pctx, auto kd_ctx, auto acc) {
  if (al_is_null(hfuncs)) {
    return al_list(al_reverse(acc), jit_p, bclo_seen, bclo_acc, rt_acc);
  } else {
    const auto it = al_head(hfuncs);
    const auto afn3 = [&]() -> AlVal {
      if (al_eq(al_head(it), al_sym("ptw-l"))) {
        return xa_air_opt_l_fn_post(xa_air_opt_kd_apply_one(al_tail(it), kd_ctx));
      } else {
        return xa_air_opt_l_fn(
          xa_air_opt_kd_apply_one(
            xa_air_h2l_fn_with_data(xa_air_opt_h_fn_dk(it, data_kinds), data_kinds),
            kd_ctx
          )
        );
      }
    }();
    const auto afn4 = al_if(al_is_null(pctx), [&]() { return afn3; }, [&]() { return xa_air_attach_prof_fid_one(afn3, al_head(pctx), al_tail(pctx)); });
    const auto blks = xa_air_fn_blocks(afn3);
    const auto nb = xa_air_v_nblks(blks);
    const auto fn_refs = al_if(al_truthy(jit_p), [&]() { return nullptr; }, [&]() { return xa_air_rt_shake_scan_blks(blks, int64_t{0}, nb, nullptr); });
    const auto br = al_if(al_truthy(jit_p), [&]() { return al_cons(bclo_seen, bclo_acc); }, [&]() { return xa_air_rt_collect_blks_bclos(blks, int64_t{0}, nb, bclo_tbl, bclo_seen, bclo_acc); });
    const auto nb_seen = al_head(br);
    const auto nb_acc = al_tail(br);
    const auto jit1 = al_or(
      jit_p,
      [&]() -> AlVal {
        return al_or(
          xa_air_rt_jit_fn_name_p(xa_air_fn_name(afn3)),
          [&]() -> AlVal {
            return al_or(
              xa_air_m4b_any_full_runtime_ref_p(fn_refs),
              [&]() -> AlVal {
                return xa_air_m4b_any_full_rt_until_p(nb_acc, bclo_acc);
              }
            );
          }
        );
      }
    );
    const auto rr = al_if(al_truthy(jit1), [&]() { return al_cons(rt_seen, rt_acc); }, [&]() { return xa_air_m4b_dedup_refs_loop(fn_refs, rt_seen, rt_acc); });
    return xa_air_m4b_par_fused_lower_loop(
      al_tail(hfuncs),
      data_kinds,
      bclo_tbl,
      jit1,
      nb_seen,
      nb_acc,
      al_head(rr),
      al_tail(rr),
      pctx,
      kd_ctx,
      al_cons(afn4, acc)
    );
  }
}

/// Compile and stream already-lowered chunk `lfuncs` with chunk-wide GC and no-heap-regs facts.
// local
[[nodiscard]] AlVal xa_air_m4b_par_fused_be_loop(auto lfuncs, auto fn_lbl_map, auto data_map, auto mod, auto sst, auto sdefs, auto target, auto nogc_fns, auto nhr_ctx) {
  if (al_is_null(lfuncs)) {
    return al_list(mod, sst, sdefs);
  } else {
    const auto res = xa_be_x64_compile_fn_with_facts_nhr(
      al_head(lfuncs),
      fn_lbl_map,
      data_map,
      mod,
      nullptr,
      nullptr,
      target,
      nullptr,
      nogc_fns,
      nhr_ctx
    );
    if (al_truthy(xa_air_err_p(res))) {
      throw std::runtime_error(al_str(al_tail(res)));
    } else {
      const auto payload = al_tail(res);
      const auto ir_list = al_nth(int64_t{0}, payload);
      const auto new_mod = al_nth(int64_t{1}, payload);
      const auto opt0 = xa_peephole_o2(ir_list);
      const auto qsl = xa_qs_new_lbls(xa_cmod_xcmquos(new_mod), xa_cmod_xcmquos(mod), new_mod, nullptr);
      const auto opt = al_if(al_is_null(qsl), [&]() { return opt0; }, [&]() { return xa_qs_rewrite_ir(opt0, qsl, nullptr); });
      const auto streamed = xa_par_stream_fn(opt, sst, sdefs);
      const auto nsst = al_head(streamed);
      const auto nsdefs = al_tail(streamed);
      return xa_air_m4b_par_fused_be_loop(
        al_tail(lfuncs),
        fn_lbl_map,
        data_map,
        xa_par_reset_code(new_mod),
        nsst,
        nsdefs,
        target,
        nogc_fns,
        nhr_ctx
      );
    }
  }
}

/// Streaming 1-pass fused M4b worker loop for large chunks (>32 fns): drops each AIR-L function immediately after
/// codegen so nursery/GC pressure stays O(1), while still unlocking local no-heap-regs via a hoisted target descriptor.
// local
[[nodiscard]] AlVal xa_air_m4b_par_fused_stream_loop(auto hfuncs, auto data_kinds, auto fn_lbl_map, auto data_map, auto bclo_tbl, auto mod, auto sst, auto sdefs, auto target, auto nhr_ctx, auto jit_p, auto bclo_seen, auto bclo_acc, auto rt_seen, auto rt_acc, auto pctx, auto kd_ctx) {
  if (al_is_null(hfuncs)) {
    return al_list(mod, sst, sdefs, jit_p, bclo_seen, bclo_acc, rt_acc);
  } else {
    const auto it = al_head(hfuncs);
    const auto afn3 = [&]() -> AlVal {
      if (al_eq(al_head(it), al_sym("ptw-l"))) {
        return xa_air_opt_l_fn_post(xa_air_opt_kd_apply_one(al_tail(it), kd_ctx));
      } else {
        return xa_air_opt_l_fn(
          xa_air_opt_kd_apply_one(
            xa_air_h2l_fn_with_data(xa_air_opt_h_fn_dk(it, data_kinds), data_kinds),
            kd_ctx
          )
        );
      }
    }();
    const auto afn4 = al_if(al_is_null(pctx), [&]() { return afn3; }, [&]() { return xa_air_attach_prof_fid_one(afn3, al_head(pctx), al_tail(pctx)); });
    const auto blks = xa_air_fn_blocks(afn3);
    const auto nb = xa_air_v_nblks(blks);
    const auto fn_refs = al_if(al_truthy(jit_p), [&]() { return nullptr; }, [&]() { return xa_air_rt_shake_scan_blks(blks, int64_t{0}, nb, nullptr); });
    const auto br = al_if(al_truthy(jit_p), [&]() { return al_cons(bclo_seen, bclo_acc); }, [&]() { return xa_air_rt_collect_blks_bclos(blks, int64_t{0}, nb, bclo_tbl, bclo_seen, bclo_acc); });
    const auto nb_seen = al_head(br);
    const auto nb_acc = al_tail(br);
    const auto jit1 = al_or(
      jit_p,
      [&]() -> AlVal {
        return al_or(
          xa_air_rt_jit_fn_name_p(xa_air_fn_name(afn3)),
          [&]() -> AlVal {
            return al_or(
              xa_air_m4b_any_full_runtime_ref_p(fn_refs),
              [&]() -> AlVal {
                return xa_air_m4b_any_full_rt_until_p(nb_acc, bclo_acc);
              }
            );
          }
        );
      }
    );
    const auto rr = al_if(al_truthy(jit1), [&]() { return al_cons(rt_seen, rt_acc); }, [&]() { return xa_air_m4b_dedup_refs_loop(fn_refs, rt_seen, rt_acc); });
    const auto res = xa_be_x64_compile_fn_with_facts_nhr(
      afn4,
      fn_lbl_map,
      data_map,
      mod,
      nullptr,
      nullptr,
      target,
      nullptr,
      nullptr,
      nhr_ctx
    );
    if (al_truthy(xa_air_err_p(res))) {
      throw std::runtime_error(al_str(al_tail(res)));
    } else {
      const auto payload = al_tail(res);
      const auto ir_list = al_nth(int64_t{0}, payload);
      const auto new_mod = al_nth(int64_t{1}, payload);
      const auto opt0 = xa_peephole_o2(ir_list);
      const auto qsl = xa_qs_new_lbls(xa_cmod_xcmquos(new_mod), xa_cmod_xcmquos(mod), new_mod, nullptr);
      const auto opt = al_if(al_is_null(qsl), [&]() { return opt0; }, [&]() { return xa_qs_rewrite_ir(opt0, qsl, nullptr); });
      const auto streamed = xa_par_stream_fn(opt, sst, sdefs);
      const auto nsst = al_head(streamed);
      const auto nsdefs = al_tail(streamed);
      return xa_air_m4b_par_fused_stream_loop(
        al_tail(hfuncs),
        data_kinds,
        fn_lbl_map,
        data_map,
        bclo_tbl,
        xa_par_reset_code(new_mod),
        nsst,
        nsdefs,
        target,
        nhr_ctx,
        jit1,
        nb_seen,
        nb_acc,
        al_head(rr),
        al_tail(rr),
        pctx,
        kd_ctx
      );
    }
  }
}

/// Fused M4b worker inner loop: uses 2-pass chunk-wide nogc/no-heap-regs GFP for small chunks (<=32 fns) and
/// 1-pass zero-retention streaming with hoisted local no-heap-regs for large chunks.
[[nodiscard]] AlVal xa_air_m4b_par_fused_chunk_loop(auto hfuncs, auto data_kinds, auto fn_lbl_map, auto data_map, auto bclo_tbl, auto mod, auto sst, auto sdefs, auto target, auto jit_p, auto bclo_seen, auto bclo_acc, auto rt_seen, auto rt_acc, auto pctx, auto kd_ctx) {
  if (xa_list_len(hfuncs) > int64_t{32}) {
    return xa_air_m4b_par_fused_stream_loop(
      hfuncs,
      data_kinds,
      fn_lbl_map,
      data_map,
      bclo_tbl,
      mod,
      sst,
      sdefs,
      target,
      al_cons(al_sym("local"), xa_air_ra_target_x64_for_nhr(target)),
      jit_p,
      bclo_seen,
      bclo_acc,
      rt_seen,
      rt_acc,
      pctx,
      kd_ctx
    );
  } else {
    const auto lr = xa_air_m4b_par_fused_lower_loop(
      hfuncs,
      data_kinds,
      bclo_tbl,
      jit_p,
      bclo_seen,
      bclo_acc,
      rt_seen,
      rt_acc,
      pctx,
      kd_ctx,
      nullptr
    );
    const auto lfuncs = al_nth(int64_t{0}, lr);
    const auto nogc_fns = xa_be_x64_compute_nogc_fns(lfuncs);
    const auto nhr_ctx = xa_be_x64_mk_nhr_ctx(lfuncs, target);
    const auto br = xa_air_m4b_par_fused_be_loop(
      lfuncs,
      fn_lbl_map,
      data_map,
      mod,
      sst,
      sdefs,
      target,
      nogc_fns,
      nhr_ctx
    );
    return al_list(
      al_nth(int64_t{0}, br),
      al_nth(int64_t{1}, br),
      al_nth(int64_t{2}, br),
      al_nth(int64_t{1}, lr),
      al_nth(int64_t{2}, lr),
      al_nth(int64_t{3}, lr),
      al_nth(int64_t{4}, lr)
    );
  }
}

/// Whether source-level instrumentation requires preserving M4b calls as written.
[[nodiscard]] AlVal xa_air_m4b_no_inline_p(auto cmod, auto prof) {
  return al_or(
    prof,
    [&]() -> AlVal {
      return al_or(xa_cmod_trace_fn(cmod), [&]() -> AlVal { return xa_cmod_contracts_p(cmod); });
    }
  );
}

/// Find private inlinees using the -O2 inliner's 95-node AST screen, without admitting a self-recursive peel.
[[nodiscard]] AlVal xa_air_m4b_inline_candidates(auto names, auto funs, auto counts, auto utbl, auto acc) {
  if (al_is_null(names)) {
    return acc;
  } else {
    const auto name = al_head(names);
    const auto count = xa_o2_cc_get(name, counts);
    const auto rec = xa_sb_get_val(name, funs);
    const auto body = al_nth(int64_t{3}, rec);
    const auto uniq = al_tail(xa_uq_utbl_get(name, utbl));
    const auto cost = [&]() -> AlVal {
      if ((count > int64_t{0}) &&
        (count <= int64_t{3}) &&
        (al_nth(int64_t{1}, rec) <= int64_t{6}) &&
        al_is_pair(body) &&
        al_is_null(al_tail(body)) &&
        al_is_null(uniq)) {
        return xa_o2_inline_ast_loop(body, name, funs, int64_t{0}, int64_t{0}, int64_t{0});
      } else {
        return nullptr;
      }
    }();
    return xa_air_m4b_inline_candidates(
      al_tail(names),
      funs,
      counts,
      utbl,
      [&]() -> AlVal {
        if (al_truthy(cost) &&
          (al_nth(int64_t{1}, cost) == int64_t{0}) &&
          ((count == int64_t{1}) || (al_head(cost) <= int64_t{35}))) {
          return al_put(acc, name, count);
        } else {
          return acc;
        }
      }()
    );
  }
}

/// Thin inlinee screen over every definition the private screen did not pick: called at least once, non-recursive, at
/// most 8 parameters, none unique, and a single-form body of at most 16 AST nodes (accessor-style getters and the thin
/// wrappers a module exports over its private kernels). Maps a private name to 0 and any other name to -1; the lowered
/// body must still fit the thin AIR budget (`xa-air-m4b-thin-fits-p`).
// local
[[nodiscard]] AlVal xa_air_m4b_inline_thin_cands(auto names, auto funs, auto counts, auto utbl, auto privs, auto acc) {
  if (al_is_null(names)) {
    return acc;
  } else {
    const auto name = al_head(names);
    const auto rec = xa_sb_get_val(name, funs);
    const auto body = al_nth(int64_t{3}, rec);
    const auto cost = [&]() -> AlVal {
      if ((!(al_has(acc, name))) &&
        (xa_o2_cc_get(name, counts) > int64_t{0}) &&
        al_is_int(al_nth(int64_t{1}, rec)) &&
        (al_nth(int64_t{1}, rec) <= int64_t{8}) &&
        al_is_pair(body) &&
        al_is_null(al_tail(body)) &&
        al_is_null(al_tail(xa_uq_utbl_get(name, utbl)))) {
        return xa_o2_inline_ast_loop(body, name, funs, int64_t{0}, int64_t{0}, int64_t{0});
      } else {
        return nullptr;
      }
    }();
    return xa_air_m4b_inline_thin_cands(
      al_tail(names),
      funs,
      counts,
      utbl,
      privs,
      [&]() -> AlVal {
        if (al_truthy(cost) &&
          (al_nth(int64_t{1}, cost) == int64_t{0}) &&
          (al_head(cost) <= (al_truthy(xa_sb_has_p(name, privs)) ? int64_t{28} : int64_t{16}))) {
          return al_put(acc, name, (al_truthy(xa_sb_has_p(name, privs)) ? int64_t{0} : int64_t{-1}));
        } else {
          return acc;
        }
      }()
    );
  }
}

/// Reuse the -O2 inliner's call-site cost estimate for private callees (count >= 1) and add the thin screen's entries
/// (0 for private, -1 for exported names). Dead-definition removal separately proves there are no references.
[[nodiscard]] AlVal xa_air_m4b_inline_plan(auto cmod) {
  const auto locals = xa_cmod_xcmlocals(cmod);
  const auto names = xa_cmod_xcmfunord(cmod);
  const auto exports = xa_build_name_set(xa_cmod_xcmexports(cmod), nullptr);
  const auto private_ = xa_air_m4b_inline_private(names, locals, exports, nullptr);
  const auto funs = xa_cmod_xcmfuns(cmod);
  const auto utbl = xa_cmod_utbl(cmod);
  const auto counts = xa_o2_cc_defuns(names, funs, xa_o2_cc_scan(xa_cmod_xcmtops(cmod), "", funs, AlMap{}));
  return xa_air_m4b_inline_thin_cands(
    names,
    funs,
    counts,
    utbl,
    xa_build_name_set(private_, nullptr),
    al_if(al_is_null(private_), [&]() { return AlMap{}; }, [&]() { return xa_air_m4b_inline_candidates(private_, funs, counts, utbl, AlMap{}); })
  );
}

/// Collect only private definitions which are not named in an explicit export list.
[[nodiscard]] AlVal xa_air_m4b_inline_private(auto names, auto locals, auto exports, auto acc) {
  if (al_is_null(names)) {
    return al_reverse(acc);
  } else {
    const auto name = al_head(names);
    return xa_air_m4b_inline_private(
      al_tail(names),
      locals,
      exports,
      al_if((al_truthy(xa_sb_get_val(name, locals)) && (!(al_truthy(xa_sb_has_p(name, exports))))), [&]() { return al_cons(name, acc); }, [&]() { return acc; })
    );
  }
}

/// Reject context-sensitive ops and ownership facts before reusing the AIR-H instruction cloner.
[[nodiscard]] AlVal xa_air_m4b_inline_safe_insts(auto insts, auto i, auto n, auto vt, auto kinds) {
  if (i >= n) {
    return true;
  } else {
    const auto ins = al_at(insts, i);
    const auto op = xa_air_inst_op(ins);
    return al_and(
      (!(al_equal(op, "h.catch.enter") ||
        al_equal(op, "h.catch.exit") ||
        al_equal(op, "h.arena.enter") ||
        al_equal(op, "h.arena.exit") ||
        al_equal(op, "h.clo.new") ||
        al_equal(op, "h.case") ||
        al_equal(op, "call.clo") ||
        al_equal(op, "h.mv.call") ||
        (al_equal(op, "call.rt") &&
          al_truthy(xa_air_v_fbip_rt_p(xa_air_v_callee_name(xa_air_inst_args(ins))))))),
      [&]() -> AlVal {
        return al_and(
          (!al_truthy(xa_air_v_is_consuming_p(ins))),
          [&]() -> AlVal {
            return al_and(
              (!(al_truthy(xa_air_v_has_fact_p(xa_air_inst_facts(ins), "unique")))),
              [&]() -> AlVal {
                return al_and(
                  (!(al_truthy(xa_air_opt_h_inline_dsts_unique_p(xa_air_inst_dsts(ins), vt)))),
                  [&]() -> AlVal {
                    return al_and(
                      xa_air_m4b_inline_data_ok_p(xa_air_inst_args(ins), kinds),
                      [&]() -> AlVal {
                        return xa_air_m4b_inline_safe_insts(insts, al_fx_add(i, int64_t{1}), n, vt, kinds);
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
  }
}

/// `xa-air-opt-h-inline-data-ok-p` that also admits a boxed `f64` literal (immutable shared data, as the single M4b data
/// list makes every label module-wide), so an `f64` kernel comparing against `0.0` stays inlinable.
// local
[[nodiscard]] AlVal xa_air_m4b_inline_data_ok_p(auto args, auto kinds) {
  if (al_is_null(args)) {
    return true;
  } else if (al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-data")) &&
    al_equal(al_get(kinds, al_str(xa_air_v_op_arg1(al_head(args)))), "f64")) {
    return xa_air_m4b_inline_data_ok_p(al_tail(args), kinds);
  } else if (al_truthy(xa_air_opt_h_inline_data_ok_p(al_list(al_head(args)), kinds))) {
    return xa_air_m4b_inline_data_ok_p(al_tail(args), kinds);
  } else {
    return nullptr;
  }
}

/// Normalize a fixed-width forwarding tail call so each cloned exit can jump to the caller's continuation.
[[nodiscard]] AlVal xa_air_m4b_inline_returning_block(auto blk, auto sigs, auto nrets, auto rets, auto used, auto next) {
  const auto term = xa_air_blk_term(blk);
  const auto args = xa_air_term_args(term);
  const auto op = xa_air_term_op(term);
  const auto sig = al_if(al_equal(op, "tailcall"), [&]() { return xa_sb_get_val(xa_air_v_callee_name(args), sigs); }, [&]() { return nullptr; });
  const auto tret = al_if((al_truthy(sig) && (xa_list_len(sig) > int64_t{5}) && al_is_pair(al_nth(int64_t{5}, sig))), [&]() { return al_tail(al_nth(int64_t{5}, sig)); }, [&]() { return "val"; });
  if (!al_truthy(xa_air_v_tailcall_op_p(op))) {
    return al_cons(blk, next);
  } else if (al_truthy(sig) &&
    al_is_null(xa_air_term_attrs(term)) &&
    (al_nth(int64_t{1}, sig) == nrets) &&
    (((nrets == int64_t{1}) && al_equal(tret, al_head(rets))) ||
      ((nrets > int64_t{1}) && al_truthy(al_nth(int64_t{4}, sig))))) {
    const auto fr = xa_air_m4b_inline_results(rets, used, next, nullptr);
    const auto dsts = al_head(fr);
    const auto c = xa_air_mk_inst(
      dsts,
      "call",
      args,
      xa_air_m4b_inline_call_facts(sig, nrets, tret),
      xa_air_term_src(term),
      al_if((nrets > int64_t{1}), [&]() { return al_list(al_list("mv-exact", true)); }, [&]() { return nullptr; })
    );
    const auto insts = xa_air_blk_insts(blk);
    const auto ni = xa_air_list_to_vec(al_reverse(al_cons(c, xa_air_opt_vec_to_rev_list(insts, int64_t{0}, al_len(insts), nullptr))));
    const auto ret = xa_air_mk_term(
      "ret",
      xa_air_m4b_inline_result_ops(dsts, nullptr),
      xa_air_term_src(term),
      nullptr
    );
    return al_cons(xa_air_mk_blk(
      xa_air_blk_id(blk),
      xa_air_blk_name(blk),
      xa_air_blk_params(blk),
      ni,
      ret,
      xa_air_blk_attrs(blk)
    ), al_tail(fr));
  } else {
    return nullptr;
  }
}

/// The fact a normalized single-value `val` tail call's result carries: the one its target's single return guard proves
/// (as `xa-air-l-emit-call1` gives every direct call), so a join of an inlined chain keeps the result's `f64` kind.
// local
[[nodiscard]] AlVal xa_air_m4b_inline_call_facts(auto sig, auto nrets, auto tret) {
  const auto rg = al_if(((nrets == int64_t{1}) && al_equal(tret, "val")), [&]() { return al_nth(int64_t{3}, sig); }, [&]() { return nullptr; });
  const auto f = al_if((al_is_pair(rg) && al_is_null(al_tail(rg))), [&]() { return xa_air_l_retguard_fact(al_head(rg)); }, [&]() { return nullptr; });
  if (al_is_null(f)) {
    return nullptr;
  } else {
    return al_list(f);
  }
}

/// Make collision-free AIR destinations preserving exact return types for a fixed-width tail call.
[[nodiscard]] AlVal xa_air_m4b_inline_results(auto rets, auto used, auto next, auto acc) {
  if (al_is_null(rets)) {
    return al_cons(al_reverse(acc), next);
  } else {
    const auto fr = xa_air_opt_fresh_var("inlret", next, used);
    return xa_air_m4b_inline_results(
      al_tail(rets),
      used,
      al_tail(fr),
      al_cons(al_list(al_head(fr), al_head(rets)), acc)
    );
  }
}

/// Project SSA variables from a fixed-width result list.
[[nodiscard]] AlVal xa_air_m4b_inline_result_ops(auto dsts, auto acc) {
  if (al_is_null(dsts)) {
    return al_reverse(acc);
  } else {
    return xa_air_m4b_inline_result_ops(
      al_tail(dsts),
      al_cons(al_list(al_sym("var"), al_head(al_head(dsts))), acc)
    );
  }
}

/// Validate an acyclic lowered body and normalize its fixed-width exits for the existing AIR cloner.
[[nodiscard]] AlVal xa_air_m4b_inline_callee_blocks(auto blocks, auto i, auto n, auto vt, auto kinds, auto sigs, auto nrets, auto rets, auto next, auto acc) {
  if (i >= n) {
    return al_reverse(acc);
  } else {
    const auto blk = al_at(blocks, i);
    const auto ins = xa_air_blk_insts(blk);
    const auto term = xa_air_blk_term(blk);
    const auto op = xa_air_term_op(term);
    if ((!(al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")))) &&
      al_truthy(xa_air_opt_h_inline_params_ok_p(xa_air_blk_params(blk), vt)) &&
      al_truthy(xa_air_m4b_inline_safe_insts(ins, int64_t{0}, al_len(ins), vt, kinds)) &&
      al_truthy([&]() -> AlVal {
        if (al_equal(op, "ret")) {
          return (al_is_null(xa_air_term_attrs(term)) && (xa_list_len(xa_air_term_args(term)) == nrets));
        } else {
          return al_or(
            al_equal(op, "jump"),
            [&]() -> AlVal {
              return al_or(
                al_equal(op, "br"),
                [&]() -> AlVal {
                  return al_or(
                    al_equal(op, "switch"),
                    [&]() -> AlVal {
                      return al_or(al_equal(op, "trap"), [&]() -> AlVal { return xa_air_v_tailcall_op_p(op); });
                    }
                  );
                }
              );
            }
          );
        }
      }())) {
      const auto r = xa_air_m4b_inline_returning_block(blk, sigs, nrets, rets, vt, next);
      if (al_truthy(r)) {
        return xa_air_m4b_inline_callee_blocks(
          blocks,
          al_fx_add(i, int64_t{1}),
          n,
          vt,
          kinds,
          sigs,
          nrets,
          rets,
          al_tail(r),
          al_cons(al_head(r), acc)
        );
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// Index private fixed-width callees with bounded, acyclic AIR bodies; keep all of their lowered type checks. A callee
/// must also pass xa-air-m4b-inline-capfree-p (`fmap` maps names to functions), so a clone never moves a capability.
[[nodiscard]] AlVal xa_air_m4b_inline_air_candidates(auto fns, auto plan, auto sigs, auto kinds, auto fmap, auto acc) {
  if (al_is_null(fns)) {
    return acc;
  } else {
    const auto fn = al_head(fns);
    const auto name = xa_air_fn_name(fn);
    const auto sig = al_if(al_has(plan, name), [&]() { return xa_sb_get_val(name, sigs); }, [&]() { return nullptr; });
    const auto blocks = xa_air_fn_blocks(fn);
    const auto nb = al_len(blocks);
    const auto rets = xa_air_fn_rets(fn);
    const auto nrets = al_if(al_truthy(sig), [&]() { return al_nth(int64_t{1}, sig); }, [&]() { return int64_t{0}; });
    const auto new_ = [&]() -> AlVal {
      if (al_truthy(sig) &&
        (nrets > int64_t{0}) &&
        (xa_list_len(rets) == nrets) &&
        ((nrets == int64_t{1}) || al_truthy(al_nth(int64_t{4}, sig))) &&
        (nb <= int64_t{16}) &&
        (xa_air_fn_caps(fn) == int64_t{0}) &&
        (!al_truthy(xa_air_opt_h_inline_fn_forbidden_attr_p(fn))) &&
        al_truthy(xa_air_opt_h_inline_acyclic_p(blocks, xa_air_fn_blkidx(fn))) &&
        al_truthy(xa_air_m4b_inline_capfree_p(fn, fmap))) {
        return xa_air_m4b_inline_callee_blocks(
          blocks,
          int64_t{0},
          nb,
          xa_air_fn_valtbl(fn),
          kinds,
          sigs,
          nrets,
          rets,
          int64_t{0},
          nullptr
        );
      } else {
        return nullptr;
      }
    }();
    return xa_air_m4b_inline_air_candidates(
      al_tail(fns),
      plan,
      sigs,
      kinds,
      fmap,
      al_if(al_truthy(new_), [&]() { return al_put(acc, name, xa_air_opt_rebuild_fn(fn, xa_air_list_to_vec(new_))); }, [&]() { return acc; })
    );
  }
}

/// True when `fn` is pure under an empty capability grant: the AIR verifier's capability walk (xa-air-v-caps-eff-blks,
/// zero caps, unprivileged) finds no `(cap ...)` / `(caps ...)` attribute, privileged op, unproven-pure dynamic call or
/// call of a function holding a capability (`fmap` maps names to functions). Inlining such a body into any caller,
/// under any `--caps` grant, adds no capability use to it.
// local
[[nodiscard]] AlVal xa_air_m4b_inline_capfree_p(auto fn, auto fmap) {
  const auto bs = xa_air_fn_blocks(fn);
  return al_is_null(al_tail(xa_air_v_caps_eff_blks(
    bs,
    int64_t{0},
    al_len(bs),
    nullptr,
    int64_t{0},
    fmap,
    xa_air_fn_name(fn),
    int64_t{0},
    nullptr
  )));
}

/// The inline plan `acc` with the raw worker of each dual-entry function among `names` (the xa-air-l-dual-target of its
/// signature in `sigs`) given its wrapper's plan entry: every direct call of the function enters the worker, so the
/// inliner takes the worker there, and a call site it skips still passes `f64` arguments unboxed.
// local
[[nodiscard]] AlVal xa_air_m4b_inline_plan_duals(auto names, auto sigs, auto acc) {
  if (al_is_null(names)) {
    return acc;
  } else {
    const auto w = xa_air_l_dual_target(xa_sb_get_val(al_head(names), sigs));
    return xa_air_m4b_inline_plan_duals(
      al_tail(names),
      sigs,
      al_if(al_is_str(w), [&]() { return al_put(acc, w, al_get(acc, al_head(names))); }, [&]() { return acc; })
    );
  }
}

/// Thin AIR budget: a normalized private `def-` inlinee of at most 20 instructions over at most 10 blocks (or an
/// exported cross-module thin callee of at most 8 instructions over at most 8 blocks).
// local
[[nodiscard]] AlVal xa_air_m4b_thin_fits_p(auto fn, auto priv_p) {
  const auto blocks = xa_air_fn_blocks(fn);
  return ((al_len(blocks) <= (al_truthy(priv_p) ? int64_t{10} : int64_t{8})) &&
    (xa_air_opt_h_inline_count_insts_blks(blocks, int64_t{0}, al_len(blocks), int64_t{0}) <= (al_truthy(priv_p) ? int64_t{20} : int64_t{8})));
}

/// Split the normalized candidates `cands` (names `names`): thin ones join the thin set and inline under the per-caller
/// thin cap, other ones stay only when the private screen picked them (plan count >= 1). Returns `(cands . thin)`.
// local
[[nodiscard]] AlVal xa_air_m4b_inline_thin_split(auto names, auto cands, auto plan, auto acc, auto thin) {
  if (al_is_null(names)) {
    return al_cons(acc, thin);
  } else {
    const auto nm = al_head(names);
    const auto fn = al_get(cands, nm);
    const auto pv = al_get(plan, nm);
    const auto tp = xa_air_m4b_thin_fits_p(fn, (al_is_int(pv) && (pv >= int64_t{0})));
    return xa_air_m4b_inline_thin_split(
      al_tail(names),
      cands,
      plan,
      al_if((al_truthy(tp) || (al_is_int(pv) && (pv > int64_t{0}))), [&]() { return al_put(acc, nm, fn); }, [&]() { return acc; }),
      al_if(al_truthy(tp), [&]() { return al_put(thin, nm, true); }, [&]() { return thin; })
    );
  }
}

/// The entries of map `m` whose names `keep` holds.
// local
[[nodiscard]] AlVal xa_air_m4b_inline_sub_map(auto names, auto m, auto keep, auto acc) {
  if (al_is_null(names)) {
    return acc;
  } else if (al_has(keep, al_head(names))) {
    return xa_air_m4b_inline_sub_map(
      al_tail(names),
      m,
      keep,
      al_put(acc, al_head(names), al_get(m, al_head(names)))
    );
  } else {
    return xa_air_m4b_inline_sub_map(al_tail(names), m, keep, acc);
  }
}

/// Collapse thin-to-thin chains once, keeping an expanded body within the private (28/14) or exported (16/12) cap.
// local
[[nodiscard]] AlVal xa_air_m4b_inline_thin_chain(auto names, auto cands, auto thin, auto tcands, auto plan, auto acc) {
  if (al_is_null(names)) {
    return acc;
  } else {
    const auto nm = al_head(names);
    const auto fn = al_get(cands, nm);
    const auto pv = al_get(plan, nm);
    const auto priv_p = (al_is_int(pv) && (pv >= int64_t{0}));
    const auto nf = al_if(al_has(thin, nm), [&]() { return al_head(xa_air_m4b_inline_air_fns(al_list(fn), tcands, thin, nullptr)); }, [&]() { return fn; });
    const auto nbs = xa_air_fn_blocks(nf);
    return xa_air_m4b_inline_thin_chain(
      al_tail(names),
      cands,
      thin,
      tcands,
      plan,
      al_put(acc, nm, [&]() -> AlVal {
        if ((!(al_eq(nf, fn))) &&
          (al_len(nbs) <= (al_truthy(priv_p) ? int64_t{14} : int64_t{12})) &&
          (xa_air_opt_h_inline_count_insts_blks(nbs, int64_t{0}, al_len(nbs), int64_t{0}) <= (al_truthy(priv_p) ? int64_t{28} : int64_t{16}))) {
          return nf;
        } else {
          return fn;
        }
      }())
    );
  }
}

/// Final candidate set for one compile: the private picks plus thin callees with their thin chains collapsed.
/// Returns `(cands . thin)`.
// local
[[nodiscard]] AlVal xa_air_m4b_inline_final_cands(auto cands0, auto plan) {
  const auto ct = xa_air_m4b_inline_thin_split(al_map_keys(cands0), cands0, plan, AlMap{}, AlMap{});
  const auto cands = al_head(ct);
  const auto thin = al_tail(ct);
  if (al_len(thin) == int64_t{0}) {
    return ct;
  } else {
    return al_cons(xa_air_m4b_inline_thin_chain(
      al_map_keys(cands),
      cands,
      thin,
      xa_air_m4b_inline_sub_map(al_map_keys(cands), cands, thin, AlMap{}),
      plan,
      AlMap{}
    ), thin);
  }
}

/// Pick an ordinary direct call whose result ABI agrees exactly with the normalized inlinee.
[[nodiscard]] AlVal xa_air_m4b_inline_call_candidate(auto ins, auto caller, auto candidates) {
  const auto args = xa_air_inst_args(ins);
  const auto name = al_if(al_equal(xa_air_inst_op(ins), "call"), [&]() { return xa_air_v_callee_name(args); }, [&]() { return nullptr; });
  const auto cand = al_if((al_truthy(name) && (!(al_equal(name, xa_air_fn_name(caller))))), [&]() { return al_get(candidates, name); }, [&]() { return nullptr; });
  const auto attrs = xa_air_inst_attrs(ins);
  const auto dsts = xa_air_inst_dsts(ins);
  const auto vt = xa_air_fn_valtbl(caller);
  if (al_truthy(cand) &&
    (al_is_null(attrs) || al_equal(attrs, sexp(sexp("mv-exact", true)))) &&
    (!(al_truthy(xa_air_v_has_fact_p(xa_air_inst_facts(ins), "unique")))) &&
    (!(al_truthy(xa_air_opt_h_inline_dsts_unique_p(dsts, vt)))) &&
    al_truthy(xa_air_opt_h_inline_dsts_match_p(dsts, xa_air_fn_rets(cand))) &&
    al_truthy(xa_air_opt_h_inline_args_match_p(al_tail(args), xa_air_fn_params(cand), vt))) {
    return cand;
  } else {
    return nullptr;
  }
}

/// Split the original block once per selected call. Never rescan a cloned body, including mutual recursion.
/// `ctx` is `(vt cnt used-bnames b-cnt out n-private thin n-thin cold)`: at most 3 private and 16 thin sites per caller,
/// and no thin site in a cold block (`cold` marks the original block being scanned), where inlining buys nothing.
[[nodiscard]] AlVal xa_air_m4b_inline_block(auto ins, auto i, auto n, auto cur_name, auto params, auto attrs, auto term, auto caller, auto candidates, auto acc, auto ctx) {
  if (i >= n) {
    return al_list(
      al_cons(xa_air_mk_blk(
        int64_t{0},
        cur_name,
        params,
        xa_air_list_to_vec(al_reverse(acc)),
        term,
        attrs
      ), al_nth(int64_t{4}, ctx)),
      al_nth(int64_t{0}, ctx),
      al_nth(int64_t{1}, ctx),
      al_nth(int64_t{2}, ctx),
      al_nth(int64_t{3}, ctx),
      al_nth(int64_t{5}, ctx),
      al_nth(int64_t{7}, ctx)
    );
  } else {
    const auto site = al_at(ins, i);
    const auto cand0 = xa_air_m4b_inline_call_candidate(site, caller, candidates);
    const auto thin_p = al_and(
      cand0,
      [&]() -> AlVal {
        return al_has(al_nth(int64_t{6}, ctx), xa_air_fn_name(cand0));
      }
    );
    const auto cand = [&]() -> AlVal {
      if (al_is_null(cand0)) {
        return nullptr;
      } else if (al_truthy(thin_p)) {
        if ((al_nth(int64_t{7}, ctx) < int64_t{16}) && (!(al_truthy(al_nth(int64_t{8}, ctx))))) {
          return cand0;
        } else {
          return nullptr;
        }
      } else if (al_nth(int64_t{5}, ctx) < int64_t{3}) {
        return cand0;
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(cand)) {
      return xa_air_m4b_inline_block(
        ins,
        al_fx_add(i, int64_t{1}),
        n,
        cur_name,
        params,
        attrs,
        term,
        caller,
        candidates,
        al_cons(site, acc),
        ctx
      );
    } else {
      const auto blocks = xa_air_fn_blocks(cand);
      const auto src = xa_air_inst_src(site);
      const auto abn = xa_air_opt_h_inline_alloc_bnames(
        blocks,
        int64_t{0},
        al_len(blocks),
        al_nth(int64_t{2}, ctx),
        al_nth(int64_t{3}, ctx),
        AlMap{}
      );
      const auto bmap = al_nth(int64_t{2}, abn);
      const auto post = xa_air_opt_fresh_var("inljoin", al_nth(int64_t{1}, abn), al_nth(int64_t{0}, abn));
      const auto entry = al_get(bmap, xa_air_blk_name(al_at_c<0>(blocks)));
      const auto args = al_tail(xa_air_inst_args(site));
      const auto bp = xa_air_opt_h_inline_bind_params(
        xa_air_fn_params(cand),
        args,
        src,
        al_nth(int64_t{0}, ctx),
        xa_air_fn_valtbl(caller),
        al_nth(int64_t{1}, ctx),
        AlMap{},
        acc,
        int64_t{0}
      );
      const auto jmp = xa_air_mk_term(
        "jump",
        al_list(al_list(al_sym("blk-ref"), entry, nullptr)),
        src,
        nullptr
      );
      const auto pre = xa_air_mk_blk(
        int64_t{0},
        cur_name,
        params,
        xa_air_list_to_vec(al_reverse(al_nth(int64_t{4}, bp))),
        jmp,
        attrs
      );
      const auto crpo = al_head(xa_air_opt_blks_rpo(blocks, xa_air_fn_blkidx(cand)));
      const auto cl = xa_air_opt_h_inline_clone_blks_rpo(
        crpo,
        blocks,
        bmap,
        al_head(post),
        xa_dws_inl_ctx(src, xa_air_fn_name(cand), al_head(post)),
        al_nth(int64_t{0}, bp),
        al_nth(int64_t{1}, bp),
        al_nth(int64_t{2}, bp),
        al_nth(int64_t{3}, bp),
        int64_t{0},
        AlMap{}
      );
      const auto out = xa_air_m4b_inline_clones(
        al_nth(int64_t{5}, cl),
        int64_t{0},
        al_nth(int64_t{4}, cl),
        al_cons(pre, al_nth(int64_t{4}, ctx))
      );
      const auto post_params = xa_air_m4b_inline_post_params(xa_air_inst_dsts(site), xa_air_inst_facts(site), nullptr);
      const auto next = al_list(
        al_nth(int64_t{0}, cl),
        al_nth(int64_t{2}, cl),
        al_put(al_nth(int64_t{0}, abn), al_head(post), true),
        al_tail(post),
        out,
        al_if(al_truthy(thin_p), [&]() { return al_nth(int64_t{5}, ctx); }, [&]() { return al_fx_add(al_nth(int64_t{5}, ctx), int64_t{1}); }),
        al_nth(int64_t{6}, ctx),
        al_if(al_truthy(thin_p), [&]() { return al_fx_add(al_nth(int64_t{7}, ctx), int64_t{1}); }, [&]() { return al_nth(int64_t{7}, ctx); }),
        al_nth(int64_t{8}, ctx)
      );
      return xa_air_m4b_inline_block(
        ins,
        al_fx_add(i, int64_t{1}),
        n,
        al_head(post),
        post_params,
        nullptr,
        term,
        caller,
        candidates,
        nullptr,
        next
      );
    }
  }
}

/// Append cloned CFG blocks in RPO to the reversed output; rebuild assigns the final block IDs.
[[nodiscard]] AlVal xa_air_m4b_inline_clones(auto blks, auto i, auto n, auto acc) {
  if (i >= n) {
    return acc;
  } else {
    return xa_air_m4b_inline_clones(
      blks,
      al_fx_add(i, int64_t{1}),
      n,
      al_cons(al_get(blks, i), acc)
    );
  }
}

/// Bind the original call result names, including all MV slots, on the continuation block.
[[nodiscard]] AlVal xa_air_m4b_inline_post_params(auto dsts, auto facts, auto acc) {
  if (al_is_null(dsts)) {
    return al_reverse(acc);
  } else {
    const auto d = al_head(dsts);
    return xa_air_m4b_inline_post_params(
      al_tail(dsts),
      facts,
      al_cons(al_list(xa_air_v_dst_name(d), xa_air_v_dst_type(d), facts), acc)
    );
  }
}

/// Walk only original blocks and preserve the original function when no call was changed.
[[nodiscard]] AlVal xa_air_m4b_inline_blocks(auto blocks, auto i, auto n, auto caller, auto candidates, auto ctx) {
  if (i >= n) {
    if ((al_nth(int64_t{5}, ctx) == int64_t{0}) && (al_nth(int64_t{7}, ctx) == int64_t{0})) {
      return caller;
    } else {
      return xa_air_opt_rebuild_fn(caller, xa_air_list_to_vec(al_reverse(al_nth(int64_t{4}, ctx))));
    }
  } else {
    const auto blk = al_at(blocks, i);
    const auto ins = xa_air_blk_insts(blk);
    const auto r = xa_air_m4b_inline_block(
      ins,
      int64_t{0},
      al_len(ins),
      xa_air_blk_name(blk),
      xa_air_blk_params(blk),
      xa_air_blk_attrs(blk),
      xa_air_blk_term(blk),
      caller,
      candidates,
      nullptr,
      ctx
    );
    return xa_air_m4b_inline_blocks(
      blocks,
      al_fx_add(i, int64_t{1}),
      n,
      caller,
      candidates,
      al_list(
        al_nth(int64_t{1}, r),
        al_nth(int64_t{2}, r),
        al_nth(int64_t{3}, r),
        al_nth(int64_t{4}, r),
        al_nth(int64_t{0}, r),
        al_nth(int64_t{5}, r),
        al_nth(int64_t{6}, ctx),
        al_nth(int64_t{6}, r),
        al_and(
          (al_fx_add(i, int64_t{1}) < n),
          [&]() -> AlVal {
            return xa_air_v_has_attr_p(xa_air_blk_attrs(al_at(blocks, al_fx_add(i, int64_t{1}))), "cold");
          }
        )
      )
    );
  }
}

/// Rewrite one caller with a small per-function expansion budget (`thin` names thin callees) and jump merging,
/// skipping callers with zero matching `call` sites before allocating block-name maps.
[[nodiscard]] AlVal xa_air_m4b_inline_air_one(auto fn, auto candidates, auto thin) {
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = al_len(blocks);
  if ((nb <= int64_t{0}) ||
    (!(al_truthy(xa_air_opt_h_inline_has_site_p(blocks, int64_t{0}, nb, candidates, xa_air_fn_name(fn)))))) {
    return fn;
  } else {
    const auto nf = xa_air_m4b_inline_blocks(
      blocks,
      int64_t{0},
      nb,
      fn,
      candidates,
      al_list(
        xa_air_fn_valtbl(fn),
        int64_t{0},
        xa_air_opt_h_inline_seed_bnames(blocks, int64_t{0}, nb, AlMap{}),
        int64_t{0},
        nullptr,
        int64_t{0},
        thin,
        int64_t{0},
        xa_air_v_has_attr_p(xa_air_blk_attrs(al_at_c<0>(blocks)), "cold")
      )
    );
    if (al_eq(nf, fn)) {
      return fn;
    } else {
      return xa_air_m4b_merge_jumps(nf);
    }
  }
}

/// Rewrite callers with a small per-function expansion budget (`thin` names the thin callees), retaining original
/// exported definitions.
[[nodiscard]] AlVal xa_air_m4b_inline_air_fns(auto fns, auto candidates, auto thin, auto acc) {
  if (al_is_null(fns)) {
    return al_reverse(acc);
  } else {
    return xa_air_m4b_inline_air_fns(
      al_tail(fns),
      candidates,
      thin,
      al_cons(xa_air_m4b_inline_air_one(al_head(fns), candidates, thin), acc)
    );
  }
}

/// Count each terminator edge into a block (`blk-ref`, also inside `sw-arm`) in `cnt`.
// local
[[nodiscard]] AlVal xa_air_m4b_mj_count(auto ops, auto cnt) {
  if (al_is_null(ops)) {
    return cnt;
  } else if (al_is_pair(al_head(ops)) && al_eq(al_head(al_head(ops)), al_sym("blk-ref"))) {
    const auto o = al_get(cnt, al_nth(int64_t{1}, al_head(ops)));
    return xa_air_m4b_mj_count(
      al_tail(ops),
      al_put(cnt, al_nth(int64_t{1}, al_head(ops)), al_if(al_is_null(o), [&]() { return int64_t{1}; }, [&]() { return al_fx_add(o, int64_t{1}); }))
    );
  } else if (al_is_pair(al_head(ops)) && al_eq(al_head(al_head(ops)), al_sym("sw-arm"))) {
    return xa_air_m4b_mj_count(al_cons(al_nth(int64_t{2}, al_head(ops)), al_tail(ops)), cnt);
  } else {
    return xa_air_m4b_mj_count(al_tail(ops), cnt);
  }
}

/// True when an instruction of `insts` from `i` on opens or closes a catch or arena region or names a block (`h.case`).
// local
[[nodiscard]] AlVal xa_air_m4b_mj_region_p(auto insts, auto i, auto n) {
  if (i >= n) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto op = al_str(xa_air_inst_op(al_vec_ref(insts, i)));
    return (al_equal(op, "h.catch.enter") ||
      al_equal(op, "h.catch.exit") ||
      al_equal(op, "h.arena.enter") ||
      al_equal(op, "h.arena.exit") ||
      al_equal(op, "h.case"));
  }())) {
    return true;
  } else {
    return xa_air_m4b_mj_region_p(insts, al_fx_add(i, int64_t{1}), n);
  }
}

/// True when no instruction of `insts` from `i` on is pinned (`h.refine` or a flag-4 op): the AIR verifier keeps those
/// in the leading prefix of their own block, justified by its entry edge.
// local
[[nodiscard]] AlVal xa_air_m4b_mj_unpinned_p(auto insts, auto i, auto n) {
  if (i >= n) {
    return true;
  } else if (al_truthy([&]() -> AlVal {
    const auto op = xa_air_inst_op(al_vec_ref(insts, i));
    const auto info = xa_air_op_info(op);
    return (al_is_null(info) ||
      al_equal(al_str(op), "h.refine") ||
      (!((xa_air_v_op_flags(info) & int64_t{4}) == int64_t{0})));
  }())) {
    return nullptr;
  } else {
    return xa_air_m4b_mj_unpinned_p(insts, al_fx_add(i, int64_t{1}), n);
  }
}

/// Predecessor-edge count of every block name, and whether some instruction opens a region or names a block (such a
/// function is left alone). Returns `(cnt . region)`.
// local
[[nodiscard]] AlVal xa_air_m4b_mj_scan(auto blocks, auto b, auto nb, auto cnt, auto region) {
  if (b >= nb) {
    return al_cons(cnt, region);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto term = xa_air_blk_term(blk);
    const auto insts = xa_air_blk_insts(blk);
    return xa_air_m4b_mj_scan(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      al_if(al_is_null(term), [&]() { return cnt; }, [&]() { return xa_air_m4b_mj_count(xa_air_term_args(term), cnt); }),
      al_or(
        region,
        [&]() -> AlVal {
          return xa_air_m4b_mj_region_p(insts, int64_t{0}, al_len(insts));
        }
      )
    );
  }
}

/// True when every fact of `pfs` (a block parameter's facts) is `equal` to one of `afs` (its argument's facts).
// local
[[nodiscard]] AlVal xa_air_m4b_mj_facts_in_p(auto pfs, auto afs) {
  if (al_is_null(pfs)) {
    return true;
  } else if (al_truthy(xa_air_m4b_mj_mem_p(al_head(pfs), afs))) {
    return xa_air_m4b_mj_facts_in_p(al_tail(pfs), afs);
  } else {
    return nullptr;
  }
}

/// True when `x` is `equal` to an element of `xs`.
// local
[[nodiscard]] AlVal xa_air_m4b_mj_mem_p(auto x, auto xs) {
  if (al_is_null(xs)) {
    return nullptr;
  } else if (al_equal(x, al_head(xs))) {
    return true;
  } else {
    return xa_air_m4b_mj_mem_p(x, al_tail(xs));
  }
}

/// Facts value `nm` is known to carry: its value-table facts, plus the kind an `h.check` defining it proves (the check
/// traps otherwise), which AIR-H facts only record later.
// local
[[nodiscard]] AlVal xa_air_m4b_mj_arg_facts(auto nm, auto vt, auto blocks) {
  const auto ve = xa_air_v_val_entry(nm, vt);
  const auto fs = al_nth(int64_t{2}, ve);
  const auto ins = [&]() -> AlVal {
    if (al_is_pair(ve) &&
      al_equal(al_nth(int64_t{5}, ve), "h.check") &&
      al_is_int(al_nth(int64_t{3}, ve)) &&
      al_is_int(al_nth(int64_t{4}, ve))) {
      return al_vec_ref(xa_air_blk_insts(al_vec_ref(blocks, al_nth(int64_t{3}, ve))), al_nth(int64_t{4}, ve));
    } else {
      return nullptr;
    }
  }();
  const auto a0 = al_if(al_is_null(ins), [&]() { return nullptr; }, [&]() { return al_head(xa_air_inst_args(ins)); });
  const auto k = al_if((al_is_pair(a0) && al_eq(xa_air_v_op_tag(a0), al_sym("imm-kind"))), [&]() { return al_str(xa_air_v_op_arg1(a0)); }, [&]() { return nullptr; });
  if (al_is_null(k)) {
    return fs;
  } else if (al_equal(k, "fix")) {
    return al_cons("fix", fs);
  } else {
    return al_cons(al_list("kind", k), fs);
  }
}

/// Bind the parameters `ps` of a block being absorbed to its edge arguments `args` (resolved through the substitution
/// built so far) in `subst`; nil when an argument is not a variable or is not known (`xa-air-m4b-mj-arg-facts`) to carry
/// a fact its parameter carries, so no fact is ever lost.
// local
[[nodiscard]] AlVal xa_air_m4b_mj_bind(auto ps, auto args, auto vt, auto blocks, auto subst) {
  const auto a = al_if(al_is_pair(args), [&]() { return xa_air_opt_subst_resolve(al_head(args), subst, int64_t{0}); }, [&]() { return nullptr; });
  if (al_is_null(ps) && al_is_null(args)) {
    return subst;
  } else if (al_is_null(ps) || al_is_null(args)) {
    return nullptr;
  } else if (!(al_eq(xa_air_v_op_tag(a), al_sym("var")))) {
    return nullptr;
  } else if (!(al_truthy(xa_air_m4b_mj_facts_in_p(
    al_nth(int64_t{2}, al_head(ps)),
    xa_air_m4b_mj_arg_facts(xa_air_v_op_arg1(a), vt, blocks)
  )))) {
    return nullptr;
  } else {
    return xa_air_m4b_mj_bind(
      al_tail(ps),
      al_tail(args),
      vt,
      blocks,
      al_put(subst, al_nth(int64_t{0}, al_head(ps)), a)
    );
  }
}

/// Index of the block that terminator `term` of block `self` may absorb: the target of an unconditional `jump` that no
/// other edge enters, holding no pinned instruction, and neither the entry, a handler nor a loop header; else nil.
// local
[[nodiscard]] AlVal xa_air_m4b_mj_target(auto term, auto self, auto entry, auto blocks, auto blkidx, auto cnt, auto absorbed) {
  const auto targs = al_if(((!al_is_null(term)) && al_equal(al_str(xa_air_term_op(term)), "jump")), [&]() { return xa_air_term_args(term); }, [&]() { return nullptr; });
  const auto r = [&]() -> AlVal {
    if (al_is_pair(targs) &&
      al_is_null(al_tail(targs)) &&
      al_is_pair(al_head(targs)) &&
      al_eq(al_head(al_head(targs)), al_sym("blk-ref"))) {
      return al_head(targs);
    } else {
      return nullptr;
    }
  }();
  const auto nm = al_if(al_is_null(r), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{1}, r); });
  const auto ci = al_if(al_is_null(nm), [&]() { return nullptr; }, [&]() { return al_get(blkidx, nm); });
  const auto c = al_if(al_is_null(ci), [&]() { return nullptr; }, [&]() { return al_vec_ref(blocks, ci); });
  if ((!al_is_null(c)) &&
    (!(al_equal(nm, self))) &&
    (!(al_equal(nm, entry))) &&
    al_equal(al_get(cnt, nm), int64_t{1}) &&
    (!(al_has(absorbed, ci))) &&
    (!(al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(c), "handler")))) &&
    (!(al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(c), "loop-header")))) &&
    al_truthy(xa_air_m4b_mj_unpinned_p(xa_air_blk_insts(c), int64_t{0}, al_len(xa_air_blk_insts(c))))) {
    return ci;
  } else {
    return nullptr;
  }
}

/// Absorb the chain of single-entry jump targets that follows block `self` (reversed instructions `insts-rev`, current
/// terminator `term`), at most `fuel` blocks. Returns `(insts-rev term absorbed subst)`.
// local
[[nodiscard]] AlVal xa_air_m4b_mj_chain(auto self, auto insts_rev, auto term, auto blocks, auto blkidx, auto entry, auto cnt, auto vt, auto absorbed, auto subst, auto fuel) {
  const auto ci = al_if((fuel <= int64_t{0}), [&]() { return nullptr; }, [&]() { return xa_air_m4b_mj_target(term, self, entry, blocks, blkidx, cnt, absorbed); });
  const auto c = al_if(al_is_null(ci), [&]() { return nullptr; }, [&]() { return al_vec_ref(blocks, ci); });
  const auto s2 = [&]() -> AlVal {
    if (al_is_null(c)) {
      return nullptr;
    } else {
      return xa_air_m4b_mj_bind(
        xa_air_blk_params(c),
        al_nth(int64_t{2}, al_head(xa_air_term_args(term))),
        vt,
        blocks,
        subst
      );
    }
  }();
  if (al_is_null(s2)) {
    return al_list(insts_rev, term, absorbed, subst);
  } else {
    return xa_air_m4b_mj_chain(
      self,
      xa_air_opt_vec_to_rev_list(
        xa_air_blk_insts(c),
        int64_t{0},
        al_len(xa_air_blk_insts(c)),
        insts_rev
      ),
      xa_air_blk_term(c),
      blocks,
      blkidx,
      entry,
      cnt,
      vt,
      al_put(absorbed, ci, true),
      s2,
      al_fx_sub(fuel, int64_t{1})
    );
  }
}

/// Visit the blocks of `rpo` in order, each absorbing its chain (absorbed blocks are skipped; a block's only
/// predecessor precedes it in RPO). Returns `(rewritten-map absorbed subst)`.
// local
[[nodiscard]] AlVal xa_air_m4b_mj_loop(auto rpo, auto blocks, auto blkidx, auto entry, auto cnt, auto vt, auto out, auto absorbed, auto subst) {
  if (al_is_null(rpo)) {
    return al_list(out, absorbed, subst);
  } else if (al_has(absorbed, al_head(rpo))) {
    return xa_air_m4b_mj_loop(al_tail(rpo), blocks, blkidx, entry, cnt, vt, out, absorbed, subst);
  } else {
    const auto b = al_head(rpo);
    const auto blk = al_vec_ref(blocks, b);
    const auto insts = xa_air_blk_insts(blk);
    const auto r = xa_air_m4b_mj_chain(
      xa_air_blk_name(blk),
      xa_air_opt_vec_to_rev_list(insts, int64_t{0}, al_len(insts), nullptr),
      xa_air_blk_term(blk),
      blocks,
      blkidx,
      entry,
      cnt,
      vt,
      absorbed,
      subst,
      int64_t{64}
    );
    return xa_air_m4b_mj_loop(
      al_tail(rpo),
      blocks,
      blkidx,
      entry,
      cnt,
      vt,
      [&]() -> AlVal {
        if (al_eq(al_nth(int64_t{1}, r), xa_air_blk_term(blk))) {
          return out;
        } else {
          return al_put(out, b, xa_air_mk_blk(
            b,
            xa_air_blk_name(blk),
            xa_air_blk_params(blk),
            xa_air_list_to_vec(al_reverse(al_nth(int64_t{0}, r))),
            al_nth(int64_t{1}, r),
            xa_air_blk_attrs(blk)
          ));
        }
      }(),
      al_nth(int64_t{2}, r),
      al_nth(int64_t{3}, r)
    );
  }
}

/// Blocks `b`..`nb`-1 with the rewritten ones of `out`, dropping the absorbed ones.
// local
[[nodiscard]] AlVal xa_air_m4b_mj_keep(auto blocks, auto b, auto nb, auto out, auto absorbed, auto acc) {
  if (b >= nb) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else if (al_has(absorbed, b)) {
    return xa_air_m4b_mj_keep(blocks, al_fx_add(b, int64_t{1}), nb, out, absorbed, acc);
  } else {
    return xa_air_m4b_mj_keep(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      out,
      absorbed,
      al_cons([&]() -> AlVal {
        const auto o = al_get(out, b);
        if (al_is_null(o)) {
          return al_vec_ref(blocks, b);
        } else {
          return o;
        }
      }(), acc)
    );
  }
}

/// In a function the M4b inliner rewrote, merge every block that a single unconditional `jump` enters into the block
/// ending in that jump, binding its parameters to the edge arguments. Inlining splits the caller around each clone; this
/// removes the split, the clone's entry-to-body hand-off and a single-return continuation, so the f64 join analysis
/// (`xa-air-h2l-fp-select`) sees no single-entry parameter that would keep an inlined helper's float boxed. A function
/// with a catch, arena or `h.case` region is left unchanged.
// local
[[nodiscard]] AlVal xa_air_m4b_merge_jumps(auto fn) {
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = al_len(blocks);
  const auto blkidx = xa_air_fn_blkidx(fn);
  const auto sc = xa_air_m4b_mj_scan(blocks, int64_t{0}, nb, AlMap{}, nullptr);
  const auto r = [&]() -> AlVal {
    if (al_truthy(al_tail(sc))) {
      return al_list(nullptr, AlMap{}, nullptr);
    } else {
      return xa_air_m4b_mj_loop(
        al_head(xa_air_opt_blks_rpo(blocks, blkidx)),
        blocks,
        blkidx,
        xa_air_blk_name(al_at_c<0>(blocks)),
        al_head(sc),
        xa_air_fn_valtbl(fn),
        AlMap{},
        AlMap{},
        AlMap{}
      );
    }
  }();
  if (al_len(al_nth(int64_t{1}, r)) == int64_t{0}) {
    return fn;
  } else {
    const auto kept = xa_air_m4b_mj_keep(
      blocks,
      int64_t{0},
      nb,
      al_nth(int64_t{0}, r),
      al_nth(int64_t{1}, r),
      nullptr
    );
    return xa_air_opt_rebuild_fn(
      fn,
      xa_air_opt_apply_subst_blks(
        kept,
        int64_t{0},
        al_len(kept),
        al_nth(int64_t{2}, r),
        nullptr
      )
    );
  }
}

/// Direct-spine AST node weight walker skipping atoms and single-tail pushes, capping at `lim`.
// local
[[nodiscard]] int64_t xa_air_expr_weight_walk(auto x, auto stk, int64_t w, int64_t lim) {
  if (w >= lim) {
    return w;
  } else if (al_is_pair(x)) {
    const auto hd = al_head(x);
    const auto tl = al_tail(x);
    if (al_eq(hd, al_sym("quote"))) {
      const auto w2 = al_fx_add(w, int64_t{2});
      if ((w2 >= lim) || al_is_null(stk)) {
        return w2;
      } else {
        return xa_air_expr_weight_walk(al_head(stk), al_tail(stk), w2, lim);
      }
    } else if (al_is_pair(hd)) {
      return xa_air_expr_weight_walk(
        hd,
        al_if(al_is_pair(tl), [&]() { return al_cons(tl, stk); }, [&]() { return stk; }),
        al_fx_add(w, int64_t{1}),
        lim
      );
    } else if (al_is_pair(tl)) {
      return xa_air_expr_weight_walk(tl, stk, al_fx_add(w, int64_t{1}), lim);
    } else if (al_is_null(stk)) {
      return al_fx_add(w, int64_t{1});
    } else {
      return xa_air_expr_weight_walk(al_head(stk), al_tail(stk), al_fx_add(w, int64_t{1}), lim);
    }
  } else if (al_is_null(stk)) {
    return w;
  } else {
    return xa_air_expr_weight_walk(al_head(stk), al_tail(stk), w, lim);
  }
}

/// Estimate unquoted AST node weight of an expression, skipping inside `(quote ...)` and capping at `lim`.
[[nodiscard]] AlVal xa_air_expr_weight_loop(auto stk, auto w, auto lim) {
  if (al_is_null(stk) || (w >= lim)) {
    return w;
  } else {
    return xa_air_expr_weight_walk(
      al_head(stk),
      al_tail(stk),
      al_narrow<int64_t>(w),
      al_narrow<int64_t>(lim)
    );
  }
}

/// Compute unquoted AST compilation weight for a scanned definition record `(fname params retcnt caps body ...)`.
[[nodiscard]] AlVal xa_air_def_weight(auto d) {
  return xa_air_expr_weight_loop(al_list(al_nth(int64_t{4}, d)), int64_t{1}, int64_t{2500});
}

/// Sum AIR block instruction counts across a function's block vector to weight parallel compilation chunks.
[[nodiscard]] AlVal xa_air_hfn_blks_weight(auto blks, auto i, auto n, auto acc) {
  if (i >= n) {
    return acc;
  } else {
    return xa_air_hfn_blks_weight(
      blks,
      al_fx_add(i, int64_t{1}),
      n,
      al_fx_add(acc, al_fx_add(int64_t{2}, al_len(xa_air_blk_insts(al_at(blks, i)))))
    );
  }
}

/// Compute total AIR instruction weight for an already-lowered AIR-H function (or `'ptw-l` pre-lowered entry).
[[nodiscard]] AlVal xa_air_hfn_weight(auto afn) {
  const auto blks = xa_air_fn_blocks(al_if(al_eq(al_head(afn), al_sym("ptw-l")), [&]() { return al_tail(afn); }, [&]() { return afn; }));
  return xa_air_hfn_blks_weight(blks, int64_t{0}, al_len(blks), int64_t{1});
}

/// Sum total AIR-H instruction counts across a list of lowered functions for O(n) inline size guarding.
[[nodiscard]] AlVal xa_air_m4b_count_fns_insts(auto fns, auto acc) {
  if (al_is_null(fns)) {
    return acc;
  } else {
    return xa_air_m4b_count_fns_insts(
      al_tail(fns),
      al_fx_add(acc, xa_air_hfn_weight(al_head(fns)))
    );
  }
}

/// Stable descending merge of two `(weight . item)` lists sorted by non-increasing fixnum weight.
[[nodiscard]] AlVal xa_air_wmerge_desc(auto a, auto b, auto acc) {
  if (al_is_null(a)) {
    return xa_rev_prepend(acc, b);
  } else if (al_is_null(b)) {
    return xa_rev_prepend(acc, a);
  } else if (al_head(al_head(a)) >= al_head(al_head(b))) {
    return xa_air_wmerge_desc(al_tail(a), b, al_cons(al_head(a), acc));
  } else {
    return xa_air_wmerge_desc(a, al_tail(b), al_cons(al_head(b), acc));
  }
}

/// Merge adjacent pairs of descending sorted runs into a single pass of bottom-up merge sort.
[[nodiscard]] AlVal xa_air_wmerge_pass_desc(auto runs, auto acc) {
  if (al_is_null(runs)) {
    return al_reverse(acc);
  } else if (al_is_null(al_tail(runs))) {
    return al_reverse(al_cons(al_head(runs), acc));
  } else {
    return xa_air_wmerge_pass_desc(
      al_tail(al_tail(runs)),
      al_cons(xa_air_wmerge_desc(al_head(runs), al_nth(int64_t{1}, runs), nullptr), acc)
    );
  }
}

/// Split `(weight . item)` pairs into maximal non-increasing runs for bottom-up natural merge sort.
[[nodiscard]] AlVal xa_air_wruns_desc(auto xs, auto cur_rev, auto runs) {
  if (al_is_null(xs)) {
    return al_reverse(al_if(al_is_null(cur_rev), [&]() { return runs; }, [&]() { return al_cons(al_reverse(cur_rev), runs); }));
  } else if (al_is_null(cur_rev) || (al_head(al_head(cur_rev)) >= al_head(al_head(xs)))) {
    return xa_air_wruns_desc(al_tail(xs), al_cons(al_head(xs), cur_rev), runs);
  } else {
    return xa_air_wruns_desc(al_tail(xs), al_list(al_head(xs)), al_cons(al_reverse(cur_rev), runs));
  }
}

/// Repeatedly merge descending run lists until a single globally sorted list remains.
[[nodiscard]] AlVal xa_air_wmsort_runs_desc(auto runs) {
  if (al_is_null(runs)) {
    return nullptr;
  } else if (al_is_null(al_tail(runs))) {
    return al_head(runs);
  } else {
    return xa_air_wmsort_runs_desc(xa_air_wmerge_pass_desc(runs, nullptr));
  }
}

/// Deterministically sort `(weight . item)` pairs by non-increasing fixnum weight (preserving input order on ties).
[[nodiscard]] AlVal xa_air_wsort_desc(auto xs) {
  return xa_air_wmsort_runs_desc(xa_air_wruns_desc(xs, nullptr, nullptr));
}

/// Attach unquoted AST weights to scanned defs in module order.
[[nodiscard]] AlVal xa_air_weight_defs_loop(auto defs, auto acc) {
  if (al_is_null(defs)) {
    return al_reverse(acc);
  } else {
    const auto d = al_head(defs);
    return xa_air_weight_defs_loop(al_tail(defs), al_cons(al_cons(xa_air_def_weight(d), d), acc));
  }
}

/// Attach AIR instruction weights to lowered AIR-H functions in module order.
[[nodiscard]] AlVal xa_air_weight_hfns_loop(auto hfns, auto acc) {
  if (al_is_null(hfns)) {
    return al_reverse(acc);
  } else {
    const auto f = al_head(hfns);
    return xa_air_weight_hfns_loop(al_tail(hfns), al_cons(al_cons(xa_air_hfn_weight(f), f), acc));
  }
}

/// Maps each pre-certification function name to its original weight so LPT chunking preserves exact baseline layout.
// local
// !unique: acc: !map, -> !map
[[nodiscard]] AlMap xa_air_hfn_weight_map(auto hfns, AlMap acc) {
  if (al_is_null(hfns)) {
    return acc;
  } else {
    const auto f = al_head(hfns);
    return xa_air_hfn_weight_map(
      al_tail(hfns),
      al_put(acc, xa_air_fn_name(f), xa_air_hfn_weight(f))
    );
  }
}

/// Pairs each function in `hfns` with its pre-certification weight from `wmap` (falling back to current weight).
// local
[[nodiscard]] AlVal xa_air_weight_hfns_orig_loop(auto hfns, auto wmap, auto acc) {
  if (al_is_null(hfns)) {
    return al_reverse(acc);
  } else {
    const auto f = al_head(hfns);
    const auto af = al_if(al_eq(al_head(f), al_sym("ptw-l")), [&]() { return al_tail(f); }, [&]() { return f; });
    const auto w0 = al_get(wmap, xa_air_fn_name(af));
    return xa_air_weight_hfns_orig_loop(
      al_tail(hfns),
      wmap,
      al_cons(al_cons(al_if(al_is_null(w0), [&]() { return xa_air_hfn_weight(af); }, [&]() { return w0; }), f), acc)
    );
  }
}

/// Find the bucket index in `[0, k)` with minimum current load (breaking ties by smallest index).
[[nodiscard]] AlVal xa_air_lpt_min_idx(auto loads, auto i, auto k, auto best_i, auto best_v) {
  if (i >= k) {
    return best_i;
  } else {
    const auto v = al_vec_ref(loads, i);
    if (v < best_v) {
      return xa_air_lpt_min_idx(loads, al_fx_add(i, int64_t{1}), k, i, v);
    } else {
      return xa_air_lpt_min_idx(loads, al_fx_add(i, int64_t{1}), k, best_i, best_v);
    }
  }
}

/// Greedily assign descending weighted items to the lightest of `k` buckets (deterministic LPT scheduling).
[[nodiscard]] AlVal xa_air_lpt_assign(auto witems, auto loads, auto bmap, auto k) {
  if (al_is_null(witems)) {
    return al_cons(loads, bmap);
  } else {
    const auto wi = al_head(witems);
    const auto w = al_head(wi);
    const auto it = al_tail(wi);
    const auto bi = xa_air_lpt_min_idx(loads, int64_t{1}, k, int64_t{0}, al_at_c<0>(loads));
    const auto nloads = al_vec_set(loads, bi, al_fx_add(al_vec_ref(loads, bi), w));
    const auto cur = xa_sb_get_val(bi, bmap);
    const auto nbmap = xa_sb_put(bi, al_cons(it, cur), bmap);
    return xa_air_lpt_assign(al_tail(witems), nloads, nbmap, k);
  }
}

/// Collect non-empty LPT buckets as `(load . forward-items)` pairs for heaviest-first work-stealing ordering.
[[nodiscard]] AlVal xa_air_lpt_collect(auto loads, auto bmap, auto i, auto k, auto acc) {
  if (i >= k) {
    return al_reverse(acc);
  } else {
    const auto rev = xa_sb_get_val(i, bmap);
    if (al_is_null(rev)) {
      return xa_air_lpt_collect(loads, bmap, al_fx_add(i, int64_t{1}), k, acc);
    } else {
      return xa_air_lpt_collect(
        loads,
        bmap,
        al_fx_add(i, int64_t{1}),
        k,
        al_cons(al_cons(al_vec_ref(loads, i), al_reverse(rev)), acc)
      );
    }
  }
}

/// Strip total-load keys from sorted LPT buckets to produce the final chunk list (heaviest chunk first).
[[nodiscard]] AlVal xa_air_lpt_strip_loads(auto wbuckets, auto acc) {
  if (al_is_null(wbuckets)) {
    return al_reverse(acc);
  } else {
    return xa_air_lpt_strip_loads(al_tail(wbuckets), al_cons(al_tail(al_head(wbuckets)), acc));
  }
}

/// Partition weighted items into up to `nchunks` deterministic LPT buckets ordered heaviest-first for `pmap-vec`.
[[nodiscard]] AlVal xa_air_lpt_partition(auto witems, auto nchunks) {
  if (al_is_null(witems)) {
    return nullptr;
  } else {
    const auto n = xa_list_len(witems);
    const auto k = al_if((n < nchunks), [&]() { return n; }, [&]() { return nchunks; });
    const auto sorted = xa_air_wsort_desc(witems);
    const auto res = xa_air_lpt_assign(sorted, al_i64_vec_make(k, int64_t{0}), AlMap{}, k);
    const auto raw_b = xa_air_lpt_collect(al_head(res), al_tail(res), int64_t{0}, k, nullptr);
    return xa_air_lpt_strip_loads(xa_air_wsort_desc(raw_b), nullptr);
  }
}

/// Choose deterministic user chunk count fitting per-chunk allocations inside the 16 MiB worker nursery.
[[nodiscard]] AlVal xa_air_choose_nchunks(auto n, auto unified_jit_p) {
  if (n >= int64_t{256}) {
    return int64_t{16};
  } else if (n >= int64_t{48}) {
    if (al_truthy(unified_jit_p)) {
      return int64_t{11};
    } else {
      return int64_t{12};
    }
  } else if (al_truthy(unified_jit_p)) {
    return int64_t{7};
  } else {
    return int64_t{8};
  }
}

/// Lower a list of scanned definitions to AIR-H, using LPT-balanced parallel chunks from 64 defs on.
[[nodiscard]] AlVal xa_air_m4b_lower_defs_par(auto defs, auto sigs, auto top_fn, auto pure_clo) {
  const auto n = xa_list_len(defs);
  if (n >= int64_t{64}) {
    const auto k = ((n >= int64_t{160}) ? int64_t{16} : int64_t{8});
    const auto chunks = xa_air_lpt_partition(xa_air_weight_defs_loop(defs, nullptr), k);
    const auto tasks = xa_air_mk_lower_tasks(chunks, int64_t{0}, sigs, top_fn, pure_clo, nullptr);
    return xa_air_merge_lower_chunks(
      al_pmap(xa_air_par_lower_chunk, tasks),
      int64_t{0},
      nullptr,
      nullptr
    );
  } else {
    const auto r = xa_air_par_lower_chunk(al_list(int64_t{0}, defs, sigs, top_fn, pure_clo));
    if (al_truthy(xa_air_err_p(r))) {
      throw std::runtime_error(al_str(al_tail(r)));
    } else {
      return al_tail(r);
    }
  }
}

/// Pack LPT def chunks into a vector of `xa-air-par-lower-chunk` tasks with disjoint data-label base IDs.
[[nodiscard]] AlVal xa_air_mk_lower_tasks(auto chunks, auto idx, auto sigs, auto top_fn, auto pure_clo, auto acc) {
  if (al_is_null(chunks)) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    return xa_air_mk_lower_tasks(
      al_tail(chunks),
      al_fx_add(idx, int64_t{1}),
      sigs,
      top_fn,
      pure_clo,
      al_cons(al_list(
        (al_fx_add(idx, int64_t{1}) * int64_t{1000000}),
        al_head(chunks),
        sigs,
        top_fn,
        pure_clo
      ), acc)
    );
  }
}

/// Prove a private definition has no remaining direct call, tail call, or closure reference.
[[nodiscard]] AlVal xa_air_m4b_inline_live_name(auto op, auto args, auto candidates, auto live) {
  if (al_truthy(xa_air_v_call_op_p(op)) || al_equal(op, "h.clo.new")) {
    const auto name = xa_air_v_callee_name(args);
    if (al_has(candidates, name)) {
      return al_put(live, name, true);
    } else {
      return live;
    }
  } else {
    return live;
  }
}

/// Accumulate candidate references in one lowered instruction vector.
[[nodiscard]] AlVal xa_air_m4b_inline_live_insts(auto ins, auto i, auto n, auto candidates, auto live) {
  if (i >= n) {
    return live;
  } else {
    const auto in = al_at(ins, i);
    return xa_air_m4b_inline_live_insts(
      ins,
      al_fx_add(i, int64_t{1}),
      n,
      candidates,
      xa_air_m4b_inline_live_name(xa_air_inst_op(in), xa_air_inst_args(in), candidates, live)
    );
  }
}

/// Include terminators so a surviving tail call keeps its target and closure metadata.
[[nodiscard]] AlVal xa_air_m4b_inline_live_blocks(auto blocks, auto i, auto n, auto candidates, auto live) {
  if (i >= n) {
    return live;
  } else {
    const auto b = al_at(blocks, i);
    const auto ins = xa_air_blk_insts(b);
    const auto term = xa_air_blk_term(b);
    const auto next = xa_air_m4b_inline_live_name(
      xa_air_term_op(term),
      xa_air_term_args(term),
      candidates,
      live
    );
    return xa_air_m4b_inline_live_blocks(
      blocks,
      al_fx_add(i, int64_t{1}),
      n,
      candidates,
      xa_air_m4b_inline_live_insts(ins, int64_t{0}, al_len(ins), candidates, next)
    );
  }
}

/// Scan all rewritten functions, including top-level and lifted closures, before filtering any definitions.
[[nodiscard]] AlVal xa_air_m4b_inline_live_fns(auto fns, auto candidates, auto live) {
  if (al_is_null(fns)) {
    return live;
  } else {
    const auto blocks = xa_air_fn_blocks(al_head(fns));
    return xa_air_m4b_inline_live_fns(
      al_tail(fns),
      candidates,
      xa_air_m4b_inline_live_blocks(blocks, int64_t{0}, al_len(blocks), candidates, live)
    );
  }
}

/// Keep emitted code in order; retain runtime hooks even when they have no source-level callers.
[[nodiscard]] AlVal xa_air_m4b_inline_shake_fns(auto fns, auto candidates, auto live, auto dead, auto kept) {
  if (al_is_null(fns)) {
    return al_cons(al_reverse(kept), dead);
  } else {
    const auto fn = al_head(fns);
    const auto name = xa_air_fn_name(fn);
    if (al_has(candidates, name) &&
      (!(al_has(live, name))) &&
      (!al_truthy(xa_fp_std_hook_p(name))) &&
      (!al_truthy(xa_air_rt_jit_fn_name_p(name)))) {
      return xa_air_m4b_inline_shake_fns(
        al_tail(fns),
        candidates,
        live,
        al_put(dead, name, true),
        kept
      );
    } else {
      return xa_air_m4b_inline_shake_fns(al_tail(fns), candidates, live, dead, al_cons(fn, kept));
    }
  }
}

/// Drop closure and backtrace data for the private definitions removed from codegen.
[[nodiscard]] AlVal xa_air_m4b_inline_keep_ord(auto names, auto dead, auto acc) {
  if (al_is_null(names)) {
    return al_reverse(acc);
  } else {
    return xa_air_m4b_inline_keep_ord(
      al_tail(names),
      dead,
      al_if(al_has(dead, al_head(names)), [&]() { return acc; }, [&]() { return al_cons(al_head(names), acc); })
    );
  }
}

/// Keep just the codegen flags and literal IDs that M4b fused workers consume; the parent retains analysis state.
[[nodiscard]] AlVal xa_air_m4b_worker_cmod(auto mod, auto prof) {
  return make_xa_cmod(
    nullptr,
    nullptr,
    xa_cmod_xcmid(mod),
    al_if(al_truthy(prof), [&]() { return xa_cmod_xcmfuns(mod); }, [&]() { return nullptr; }),
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    xa_cmod_xcmsyms(mod),
    nullptr,
    xa_cmod_xcmstrs(mod),
    nullptr,
    xa_cmod_xcmbigs(mod),
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    xa_cmod_xcmprof(mod),
    xa_cmod_xcmobjpfx(mod),
    xa_cmod_xcmpure(mod),
    xa_cmod_o2_p(mod),
    xa_cmod_xcmqlbls(mod),
    xa_cmod_xcmdbg(mod)
  );
}

/// Fused M4b parallel worker: lowers a slice of defs to AIR, specializes known local closures when inline-p is set,
/// registers lifted lambdas, and compiles each function into a packed x86-64 chunk.
[[nodiscard]] AlVal xa_air_m4b_par_fused_chunk(auto task) {
  const auto k = al_nth(int64_t{0}, task);
  const auto base_id = al_nth(int64_t{1}, task);
  const auto base_did = al_nth(int64_t{2}, task);
  const auto chunk_defs = al_nth(int64_t{3}, task);
  const auto cmodp = al_nth(int64_t{4}, task);
  const auto fn_sigs = al_nth(int64_t{5}, task);
  const auto flm_in = al_nth(int64_t{6}, task);
  const auto fn_lbl_map0 = al_if(((!al_is_null(flm_in)) && al_has(flm_in, al_sym("xa-fpx-preconditions"))), [&]() { return flm_in; }, [&]() { return xa_be_x64_fpx_label_map(flm_in); });
  const auto top_fn = al_nth(int64_t{7}, task);
  const auto wopts = al_nth(int64_t{8}, task);
  const auto init_jit_p = al_nth(int64_t{0}, wopts);
  const auto prof = al_nth(int64_t{1}, wopts);
  const auto inline_p = al_nth(int64_t{2}, wopts);
  const auto pure_clo = al_nth(int64_t{3}, wopts);
  const auto wt4 = al_tail(al_tail(al_tail(al_tail(wopts))));
  const auto hoist_bclo = al_if(al_is_pair(wt4), [&]() { return al_head(wt4); }, [&]() { return nullptr; });
  const auto hoist_tgt = al_if((al_is_pair(wt4) && al_is_pair(al_tail(wt4))), [&]() { return al_head(al_tail(wt4)); }, [&]() { return nullptr; });
  const auto st0 = xa_air_l_mk_st(fn_sigs, AlMap{}, nullptr, base_did);
  const auto st0a = xa_air_l_st_set_opts(st0, pure_clo, nullptr, nullptr, top_fn);
  const auto lr = xa_air_l_lower_defs_loop(chunk_defs, st0a, nullptr);
  if (al_truthy(xa_air_err_p(lr))) {
    throw std::runtime_error(al_str(al_tail(lr)));
  } else {
    const auto hfuncs = al_head(al_tail(lr));
    const auto chunk_data = al_tail(al_tail(lr));
    const auto data_map = xa_air_build_data_map_loop(chunk_data, AlMap{});
    const auto data_kinds = xa_air_h2l_build_data_kinds(chunk_data, AlMap{});
    const auto hfuncs1 = al_if(al_truthy(inline_p), [&]() { return xa_air_opt_h_known_clo_local(hfuncs); }, [&]() { return hfuncs; });
    const auto objpfx = xa_cat3("_c", al_str(k), "_");
    const auto fn_lbl_map = xa_air_reg_lifted_lams_pfx_loop(hfuncs1, fn_lbl_map0, objpfx, int64_t{0});
    const auto m0 = xa_cmod_upd(
      cmodp,
      al_sym(":code"),
      nullptr,
      al_sym(":cold"),
      nullptr,
      al_sym(":id"),
      base_id,
      al_sym(":lams"),
      nullptr,
      al_sym(":symord"),
      nullptr,
      al_sym(":strord"),
      nullptr,
      al_sym(":bigord"),
      nullptr,
      al_sym(":quos"),
      nullptr,
      al_sym(":data"),
      xa_air_emit_lam_clos_loop(hfuncs1, fn_lbl_map, top_fn, fn_lbl_map0, nullptr),
      al_sym(":dbg"),
      xa_dws_dbg_worker(xa_cmod_xcmdbg(cmodp), base_id)
    );
    const auto bclo_tbl = [&]() -> AlVal {
      if (al_truthy(init_jit_p)) {
        return AlMap{};
      } else if (!al_is_null(hoist_bclo)) {
        return hoist_bclo;
      } else {
        return xa_air_rt_bclo_table();
      }
    }();
    const auto target = al_if(al_is_null(hoist_tgt), [&]() { return xa_air_ra_target_x64(); }, [&]() { return hoist_tgt; });
    const auto pctx = al_if(al_is_null(prof), [&]() { return nullptr; }, [&]() { return al_cons(xa_cmod_xcmfuns(m0), top_fn); });
    const auto res = xa_air_m4b_par_fused_chunk_loop(
      hfuncs1,
      data_kinds,
      fn_lbl_map,
      data_map,
      bclo_tbl,
      m0,
      xa_stream_new(int64_t{0}, nullptr),
      nullptr,
      target,
      init_jit_p,
      AlMap{},
      nullptr,
      AlMap{},
      nullptr,
      pctx,
      nullptr
    );
    const auto mf = al_nth(int64_t{0}, res);
    const auto csst = al_nth(int64_t{1}, res);
    const auto sdefs = al_nth(int64_t{2}, res);
    const auto jit0 = al_nth(int64_t{3}, res);
    const auto bseen0 = al_nth(int64_t{4}, res);
    const auto bacc0 = al_nth(int64_t{5}, res);
    const auto rt_refs = al_nth(int64_t{6}, res);
    const auto b1 = al_if((al_truthy(jit0) || al_is_null(chunk_data)), [&]() { return al_cons(bseen0, bacc0); }, [&]() { return xa_air_rt_scan_sexp_bclos(chunk_data, bclo_tbl, bseen0, bacc0); });
    const auto mfd = xa_cmod_xcmdata(mf);
    const auto mfq = xa_cmod_xcmquos(mf);
    const auto b2 = al_if((al_truthy(jit0) || al_is_null(mfd)), [&]() { return b1; }, [&]() { return xa_air_rt_scan_sexp_bclos(mfd, bclo_tbl, al_head(b1), al_tail(b1)); });
    const auto b3 = al_if((al_truthy(jit0) || al_is_null(mfq)), [&]() { return b2; }, [&]() { return xa_air_rt_scan_sexp_bclos(mfq, bclo_tbl, al_head(b2), al_tail(b2)); });
    const auto bclos = al_if(al_truthy(jit0), [&]() { return nullptr; }, [&]() { return al_reverse(al_tail(b3)); });
    const auto jit_f = al_or(jit0, [&]() -> AlVal { return xa_air_m4b_any_full_runtime_ref_p(bclos); });
    const auto cpos0 = al_head(csst);
    const auto cpad = xa_align16_pad(cpos0);
    const auto cpos = al_fx_add(cpos0, cpad);
    const auto cacc = xa_push_nops(cpad, al_nth(int64_t{2}, csst));
    const auto packed = xa_par_pack_cacc(cacc, int64_t{0}, nullptr, nullptr);
    const auto pchunk = al_list(
      cpos,
      al_nth(int64_t{0}, packed),
      al_nth(int64_t{1}, packed),
      al_nth(int64_t{2}, packed),
      sdefs,
      xa_cmod_xcmcold(mf),
      xa_cmod_xcmsymord(mf),
      xa_cmod_xcmstrord(mf),
      xa_cmod_xcmbigord(mf),
      mfq,
      mfd,
      xa_cmod_xcmdbg(mf)
    );
    return al_list(
      pchunk,
      jit_f,
      bclos,
      al_if(al_truthy(jit_f), [&]() { return nullptr; }, [&]() { return rt_refs; })
    );
  }
}

/// Sum cons-cell counts of all static quote images (`>= xa-qs-min-cells` cells) in `(qid . qv)` list `quos`.
// local
[[nodiscard]] AlVal xa_air_m4b_qs_cells_sum(auto quos, auto acc) {
  if (al_is_null(quos)) {
    return acc;
  } else {
    const auto qv = al_tail(al_head(quos));
    const auto n = al_if(al_is_pair(qv), [&]() { return xa_qs_cells_loop(al_list(qv), int64_t{0}); }, [&]() { return int64_t{-1}; });
    return xa_air_m4b_qs_cells_sum(
      al_tail(quos),
      al_if((n >= xa_qs_min_cells()), [&]() { return al_fx_add(acc, n); }, [&]() { return acc; })
    );
  }
}


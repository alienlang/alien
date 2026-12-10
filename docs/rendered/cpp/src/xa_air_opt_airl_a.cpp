// [Alien pure view (cpp) | 150 fns, 0 structs | 0 effectful]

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
[[noreturn]] inline AlVal al_big_int(const char* s) { throw std::overflow_error(std::string("Alien integer literal ") + s + " exceeds the C++20 view's 64-bit range"); }
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline bool al_string_eq_at(const std::string& s, int64_t pos, const std::string& pat) {
  if (pos < 0 || static_cast<std::size_t>(pos) + pat.size() > s.size()) return false;
  return s.compare(static_cast<std::size_t>(pos), pat.size(), pat) == 0;
}

[[nodiscard]] AlVal xa_air_opt_l_sr_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext, auto tmp_id, auto acc, auto chg);
[[nodiscard]] AlVal xa_air_opt_l_sr_high(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext1, auto tmp_id, auto acc, auto chg, auto acc_keep, auto nchg_keep, auto d0, auto dsts, auto op, auto opstr, auto c2, auto args, auto facts, auto isrc, auto attrs, auto ins, auto sub_chg, auto fit61_m, auto alloc_m, auto fstore1);
[[nodiscard]] AlVal xa_air_opt_l_sr_val_bits(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext1, auto tmp_id, auto acc, auto chg, auto acc_keep, auto nchg_keep, auto d0, auto dsts, auto args, auto facts, auto isrc, auto attrs, auto ins, auto fit61_m, auto alloc_m, auto fstore1);
[[nodiscard]] AlVal xa_air_opt_l_sr_fix_word(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext1, auto tmp_id, auto acc, auto chg, auto acc_keep, auto nchg_keep, auto d0, auto dsts, auto op, auto args, auto facts, auto isrc, auto attrs, auto ins, auto sub_chg, auto fit61_m);
[[nodiscard]] AlVal xa_air_opt_l_sr_f64_load(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext1, auto tmp_id, auto acc, auto chg, auto acc_keep, auto nchg_keep, auto d0, auto args, auto ins, auto fit61_m, auto fstore1);
[[nodiscard]] AlVal xa_air_opt_l_sr_unsigned_divrem(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext1, auto tmp_id, auto acc, auto chg, auto acc_keep, auto nchg_keep, auto d0, auto dsts, auto opstr, auto args, auto facts, auto isrc, auto attrs, auto fit61_m, auto alloc_m, auto fstore1);
[[nodiscard]] AlVal xa_air_opt_l_sr_signed_divrem(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext1, auto tmp_id, auto acc, auto chg, auto acc_keep, auto nchg_keep, auto d0, auto dsts, auto opstr, auto args, auto facts, auto isrc, auto attrs, auto fit61_m, auto alloc_m, auto fstore1);
[[nodiscard]] AlVal xa_air_opt_l_sr_binop(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext1, auto tmp_id, auto acc, auto chg, auto acc_keep, auto nchg_keep, auto d0, auto dsts, auto opstr, auto args, auto facts, auto isrc, auto attrs, auto ins, auto fit61_m, auto alloc_m, auto fstore1);
[[nodiscard]] AlVal xa_air_opt_l_sr_compare(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext1, auto tmp_id, auto acc, auto chg, auto acc_keep, auto nchg_keep, auto d0, auto dsts, auto opstr, auto args, auto isrc, auto attrs, auto ins, auto fit61_m);
[[nodiscard]] AlVal xa_air_opt_l_sr_select(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext1, auto tmp_id, auto acc, auto chg, auto acc_keep, auto nchg_keep, auto d0, auto dsts, auto args, auto ins, auto fit61_m, auto alloc_m, auto fstore1);
[[nodiscard]] AlVal xa_air_opt_l_sr_zext(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext1, auto tmp_id, auto acc, auto chg, auto acc_keep, auto nchg_keep, auto d0, auto dsts, auto args, auto facts, auto isrc, auto attrs, auto fit61_m, auto alloc_m, auto fstore1);
[[nodiscard]] AlVal xa_air_opt_l_sr_sext(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext1, auto tmp_id, auto acc_keep, auto nchg_keep, auto d0, auto args, auto fit61_m, auto alloc_m, auto fstore1);
[[nodiscard]] AlVal xa_air_opt_l_flush_members(auto members, auto batch_map);
[[nodiscard]] AlVal xa_air_opt_l_cbr_want_names(auto names, auto want, int64_t nw);

/// Tag-0 & constant-i64 helpers
/// Checks whether an i64 operand is provably a multiple of 8 (low 3 tag bits == 0) for tag0/mask optimizations.
[[nodiscard]] AlVal xa_air_opt_l_op_tag0_p(auto opnd, auto tag0_m) {
  if (!al_is_pair(opnd)) {
    return nullptr;
  } else {
    const auto tag = al_head(opnd);
    if (al_eq(tag, al_sym("imm-i"))) {
      return (al_mod(al_nth(int64_t{1}, opnd), int64_t{8}) == int64_t{0});
    } else if (al_eq(tag, al_sym("var"))) {
      return al_has(tag0_m, al_nth(int64_t{1}, opnd));
    } else {
      return nullptr;
    }
  }
}

/// Tail-recursive helper searching for an unsigned 64-bit power-of-two exponent in 1..63, or -1.
[[nodiscard]] AlVal xa_air_opt_u64_pow2_exp_loop(auto n, auto p, auto k) {
  if (k > int64_t{63}) {
    return int64_t{-1};
  } else if (n == p) {
    return k;
  } else if (n < p) {
    return int64_t{-1};
  } else {
    return xa_air_opt_u64_pow2_exp_loop(n, (p * int64_t{2}), al_fx_add(k, int64_t{1}));
  }
}

/// Returns the base-2 exponent for powers of two in 2..2^63, or -1; used by constant div/rem strength reduction.
[[nodiscard]] AlVal xa_air_opt_u64_pow2_exp(auto n) {
  if ((!al_is_int(n)) || al_is_f64(n) || (n < int64_t{2})) {
    return int64_t{-1};
  } else {
    return xa_air_opt_u64_pow2_exp_loop(n, int64_t{2}, int64_t{1});
  }
}

/// Computes (ceil(log2(d)) . 2^ceil(log2(d))) for Granlund-Montgomery unsigned division magic synthesis.
[[nodiscard]] AlVal xa_air_opt_ceil_log2_pair(auto d, auto p, auto k) {
  if (d < p) {
    return al_cons(k, p);
  } else {
    return xa_air_opt_ceil_log2_pair(d, (p * int64_t{2}), al_fx_add(k, int64_t{1}));
  }
}

/// Reinterprets a signed 64-bit integer as its unsigned [0, 2^64-1] value for udiv/urem constant folding.
[[nodiscard]] AlVal xa_air_opt_u64_wrap(auto n) {
  if (n < int64_t{0}) {
    return (n + al_big_int("18446744073709551616"));
  } else {
    return n;
  }
}

/// Wraps an unsigned 64-bit value [0, 2^64-1] back into signed two's-complement 64-bit range.
[[nodiscard]] AlVal xa_air_opt_i64_wrap(auto n) {
  if (n >= al_big_int("9223372036854775808")) {
    return (n - al_big_int("18446744073709551616"));
  } else {
    return n;
  }
}

/// Allocates a fresh suffixed SSA or block name that does not collide with existing keys in valtbl.
[[nodiscard]] AlVal xa_air_opt_fresh_var(auto pfx, auto id, auto valtbl) {
  const auto cand = al_cat(pfx, al_str(id));
  if ((!al_is_null(valtbl)) && al_has(valtbl, cand)) {
    return xa_air_opt_fresh_var(pfx, al_fx_add(id, int64_t{1}), valtbl);
  } else {
    return al_cons(cand, al_fx_add(id, int64_t{1}));
  }
}

/// Classifies an AIR-L val operand as statically 'k-nil or 'k-non-nil to detect boolean l.select patterns.
[[nodiscard]] AlVal xa_air_opt_val_kind(auto opnd, auto def_m) {
  if (!al_is_pair(opnd)) {
    return nullptr;
  } else {
    const auto tag = al_head(opnd);
    if (al_eq(tag, al_sym("imm-nil"))) {
      return al_sym("k-nil");
    } else if (al_eq(tag, al_sym("imm-t")) ||
      al_eq(tag, al_sym("imm-sym")) ||
      al_eq(tag, al_sym("imm-i")) ||
      al_eq(tag, al_sym("imm-f")) ||
      al_eq(tag, al_sym("imm-str")) ||
      al_eq(tag, al_sym("imm-data"))) {
      return al_sym("k-non-nil");
    } else if (al_eq(tag, al_sym("var"))) {
      const auto d = al_get(def_m, al_nth(int64_t{1}, opnd));
      if (al_is_null(d)) {
        return nullptr;
      } else if (al_eq(al_head(d), al_sym("const-nil"))) {
        return al_sym("k-nil");
      } else if (al_eq(al_head(d), al_sym("const-fix")) ||
        al_eq(al_head(d), al_sym("const-non-nil")) ||
        al_eq(al_head(d), al_sym("fix-word"))) {
        return al_sym("k-non-nil");
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// Matches (l.eq v 7) or (l.ne v 7) (either argument order) representing a runtime nil-tag test.
[[nodiscard]] AlVal xa_air_opt_match_eq7_var(auto opstr, auto args) {
  if ((al_equal(opstr, "l.eq") || al_equal(opstr, "l.ne")) &&
    al_is_pair(args) &&
    al_is_pair(al_tail(args)) &&
    al_is_null(al_tail(al_tail(args)))) {
    const auto a0 = al_nth(int64_t{0}, args);
    const auto a1 = al_nth(int64_t{1}, args);
    if (al_eq(xa_air_v_op_tag(a0), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(a1), al_sym("imm-i")) &&
      (xa_air_v_op_arg1(a1) == int64_t{7})) {
      return xa_air_v_op_arg1(a0);
    } else if (al_eq(xa_air_v_op_tag(a1), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(a0), al_sym("imm-i")) &&
      (xa_air_v_op_arg1(a0) == int64_t{7})) {
      return xa_air_v_op_arg1(a1);
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Resolves an AIR-L i64 operand to a known integer constant from 'imm-i or the propagated ci64-m map.
[[nodiscard]] AlVal xa_air_opt_l_op_const_i64(auto opnd, auto ci64_m) {
  if (!al_is_pair(opnd)) {
    return nullptr;
  } else {
    const auto tag = al_head(opnd);
    if (al_eq(tag, al_sym("imm-i"))) {
      return al_cons(true, al_nth(int64_t{1}, opnd));
    } else if (al_eq(tag, al_sym("var"))) {
      return xa_sb_get(al_nth(int64_t{1}, opnd), ci64_m);
    } else {
      return nullptr;
    }
  }
}

/// Constant-folds AIR-L binary i64 arithmetic/bitwise/shift ops (61-bit fast path + full 64-bit bitwise/shift).
[[nodiscard]] AlVal xa_air_opt_l_eval_bin(auto opstr, auto a, auto b) {
  if (!(al_truthy(xa_air_l_fixnum_fits(a)) && al_truthy(xa_air_l_fixnum_fits(b)))) {
    return xa_air_opt_l_eval_bin64(opstr, a, b);
  } else if (al_equal(opstr, "l.add")) {
    const auto r = (a + b);
    if (al_truthy(xa_air_l_fixnum_fits(r))) {
      return al_cons(true, r);
    } else {
      return nullptr;
    }
  } else if (al_equal(opstr, "l.sub")) {
    const auto r = (a - b);
    if (al_truthy(xa_air_l_fixnum_fits(r))) {
      return al_cons(true, r);
    } else {
      return nullptr;
    }
  } else if (al_equal(opstr, "l.mul")) {
    const auto r = (a * b);
    if (al_truthy(xa_air_l_fixnum_fits(r))) {
      return al_cons(true, r);
    } else {
      return nullptr;
    }
  } else if (al_equal(opstr, "l.and")) {
    return al_cons(true, (a & b));
  } else if (al_equal(opstr, "l.or")) {
    return al_cons(true, (a | b));
  } else if (al_equal(opstr, "l.xor")) {
    return al_cons(true, (a ^ b));
  } else if (al_equal(opstr, "l.sar")) {
    return al_cons(true, al_shr(a, (b & int64_t{63})));
  } else if (al_equal(opstr, "l.shr")) {
    if (a >= int64_t{0}) {
      return al_cons(true, al_shr(a, (b & int64_t{63})));
    } else {
      return xa_air_opt_l_eval_bin64(opstr, a, b);
    }
  } else if (al_equal(opstr, "l.shl")) {
    const auto s = (b & int64_t{63});
    if (s == int64_t{0}) {
      return al_cons(true, a);
    } else if (a == int64_t{0}) {
      return al_cons(true, int64_t{0});
    } else if (s > int64_t{60}) {
      return xa_air_opt_l_eval_bin64(opstr, a, b);
    } else {
      const auto r = (a * xa_air_opt_pow2_val(s, int64_t{1}));
      if (al_truthy(xa_air_l_fixnum_fits(r))) {
        return al_cons(true, r);
      } else {
        return xa_air_opt_l_eval_bin64(opstr, a, b);
      }
    }
  } else {
    return nullptr;
  }
}

/// Constant-folds signed and unsigned AIR-L integer comparisons (l.eq..l.uge) on two integer constants.
[[nodiscard]] AlVal xa_air_opt_l_eval_cmp(auto opstr, auto a, auto b) {
  if (al_equal(opstr, "l.eq")) {
    return al_cons(true, (a == b));
  } else if (al_equal(opstr, "l.ne")) {
    return al_cons(true, (!(a == b)));
  } else if (al_equal(opstr, "l.lt")) {
    return al_cons(true, (a < b));
  } else if (al_equal(opstr, "l.le")) {
    return al_cons(true, (a <= b));
  } else if (al_equal(opstr, "l.gt")) {
    return al_cons(true, (a > b));
  } else if (al_equal(opstr, "l.ge")) {
    return al_cons(true, (a >= b));
  } else if (al_equal(opstr, "l.ult")) {
    return al_cons(true, xa_air_opt_u64_lt(a, b));
  } else if (al_equal(opstr, "l.ule")) {
    return al_cons(true, al_or((a == b), [&]() -> AlVal { return xa_air_opt_u64_lt(a, b); }));
  } else if (al_equal(opstr, "l.ugt")) {
    return al_cons(true, xa_air_opt_u64_lt(b, a));
  } else if (al_equal(opstr, "l.uge")) {
    return al_cons(true, al_or((a == b), [&]() -> AlVal { return xa_air_opt_u64_lt(b, a); }));
  } else {
    return nullptr;
  }
}

/// Returns the static boolean truth value for reflexive integer comparisons (x op x).
[[nodiscard]] AlVal xa_air_opt_l_same_cmp_truth(auto opstr) {
  if (al_equal(opstr, "l.eq") ||
    al_equal(opstr, "l.le") ||
    al_equal(opstr, "l.ge") ||
    al_equal(opstr, "l.ule") ||
    al_equal(opstr, "l.uge")) {
    return al_cons(true, true);
  } else if (al_equal(opstr, "l.ne") ||
    al_equal(opstr, "l.lt") ||
    al_equal(opstr, "l.gt") ||
    al_equal(opstr, "l.ult") ||
    al_equal(opstr, "l.ugt")) {
    return al_cons(true, nullptr);
  } else {
    return nullptr;
  }
}

/// Materializes a folded AIR-L b1 constant as (l.eq 0 0) for true or (l.eq 0 1) for false.
[[nodiscard]] AlVal xa_air_opt_l_b1_fold_inst(auto dsts, auto src, auto attrs, auto truth_p) {
  const auto rhs = al_if(al_truthy(truth_p), [&]() { return al_list(al_list(al_sym("imm-i"), int64_t{0}), al_list(al_sym("imm-i"), int64_t{0})); }, [&]() { return al_list(al_list(al_sym("imm-i"), int64_t{0}), al_list(al_sym("imm-i"), int64_t{1})); });
  return xa_air_mk_inst(dsts, "l.eq", rhs, nullptr, src, attrs);
}

/// Recognizes values that have a fixnum fact or are made by l.fix.word, which masks off the tag bits.
[[nodiscard]] AlVal xa_air_opt_l_val_has_fix_p(auto opnd, auto valtbl, auto blocks) {
  if (!(al_eq(xa_air_v_op_tag(opnd), al_sym("var")))) {
    return nullptr;
  } else {
    const auto vn = xa_air_v_op_arg1(opnd);
    const auto ent = xa_air_v_val_entry(vn, valtbl);
    if (al_is_null(ent)) {
      return nullptr;
    } else if (al_truthy(xa_air_v_has_fact_p(al_nth(int64_t{2}, ent), "fix"))) {
      return true;
    } else {
      const auto op0 = al_nth(int64_t{5}, ent);
      const auto op = al_if(al_is_str(op0), [&]() { return op0; }, [&]() { return al_str(op0); });
      return al_or(
        al_equal(op, "l.fix.word"),
        [&]() -> AlVal {
          return al_and(
            (al_equal(op, "h.refine") || al_equal(op, "h.check")),
            [&]() -> AlVal {
              return xa_air_v_chain_has_fact_loop(vn, "fix", valtbl, blocks, AlMap{}, int64_t{0});
            }
          );
        }
      );
    }
  }
}

/// Predicate matching the AIR-L binary i64 arithmetic, bitwise, and shift opcodes handled by strength reduction.
[[nodiscard]] AlVal xa_air_opt_l_bin_op_p(auto opstr) {
  if ((al_len(opstr) < int64_t{3}) || (!(al_at_c<0>(opstr) == int64_t{108}))) {
    return nullptr;
  } else {
    const auto c2 = al_at_c<2>(opstr);
    if (c2 == int64_t{97}) {
      return (al_equal(opstr, "l.add") || al_equal(opstr, "l.and"));
    } else if (c2 == int64_t{109}) {
      return al_equal(opstr, "l.mul");
    } else if (c2 == int64_t{111}) {
      return al_equal(opstr, "l.or");
    } else if (c2 == int64_t{115}) {
      return (al_equal(opstr, "l.sub") ||
        al_equal(opstr, "l.shl") ||
        al_equal(opstr, "l.sar") ||
        al_equal(opstr, "l.shr"));
    } else if (c2 == int64_t{120}) {
      return al_equal(opstr, "l.xor");
    } else {
      return nullptr;
    }
  }
}

/// Predicate matching the ten signed and unsigned AIR-L integer comparison opcodes.
[[nodiscard]] AlVal xa_air_opt_l_cmp_op_p(auto opstr) {
  if ((al_len(opstr) < int64_t{3}) || (!(al_at_c<0>(opstr) == int64_t{108}))) {
    return nullptr;
  } else {
    const auto c2 = al_at_c<2>(opstr);
    if (c2 == int64_t{101}) {
      return al_equal(opstr, "l.eq");
    } else if (c2 == int64_t{103}) {
      return (al_equal(opstr, "l.gt") || al_equal(opstr, "l.ge"));
    } else if (c2 == int64_t{108}) {
      return (al_equal(opstr, "l.lt") || al_equal(opstr, "l.le"));
    } else if (c2 == int64_t{110}) {
      return al_equal(opstr, "l.ne");
    } else if (c2 == int64_t{117}) {
      return (al_equal(opstr, "l.ult") ||
        al_equal(opstr, "l.ule") ||
        al_equal(opstr, "l.ugt") ||
        al_equal(opstr, "l.uge"));
    } else {
      return nullptr;
    }
  }
}

/// Identify comparison results that the native backends already materialize as full-width 0 or 1.
[[nodiscard]] AlVal xa_air_opt_l_cmp_result_p(auto op, auto valtbl) {
  return al_and(
    al_eq(xa_air_v_op_tag(op), al_sym("var")),
    [&]() -> AlVal {
      return [&]() -> AlVal {
        const auto def_op = al_str(al_nth(int64_t{5}, xa_air_v_val_entry(xa_air_v_op_arg1(op), valtbl)));
        return al_or(xa_air_opt_l_cmp_op_p(def_op), [&]() -> AlVal { return al_equal(def_op, "l.fcmp"); });
      }();
    }
  );
}

/// Bypass an SSA count mask at the shift use. AIR reduces every shift count modulo 64,
/// including shifts of narrow integers. Normal DCE handles an otherwise unused mask.
[[nodiscard]] AlVal xa_air_opt_l_unmask_shift_count(auto op, auto valtbl, auto blocks) {
  if (!(al_eq(xa_air_v_op_tag(op), al_sym("var")))) {
    return op;
  } else {
    const auto ent = xa_air_v_val_entry(xa_air_v_op_arg1(op), valtbl);
    if (!(al_equal(al_str(al_nth(int64_t{5}, ent)), "l.and"))) {
      return op;
    } else {
      const auto blk = xa_air_v_blk_at(blocks, al_nth(int64_t{3}, ent));
      const auto ins = xa_air_v_inst_at(xa_air_blk_insts(blk), al_nth(int64_t{4}, ent));
      const auto args = xa_air_inst_args(ins);
      const auto a = al_nth(int64_t{0}, args);
      const auto b = al_nth(int64_t{1}, args);
      if (al_equal(a, sexp(al_sym("imm-i"), int64_t{63}))) {
        return b;
      } else if (al_equal(b, sexp(al_sym("imm-i"), int64_t{63}))) {
        return a;
      } else {
        return op;
      }
    }
  }
}

/// Remove a nearby block from the remaining layout, rebuilding only the short prefix scanned.
[[nodiscard]] AlVal xa_air_opt_remove_nearby_block(auto ord, auto bid, auto budget, auto prefix) {
  if (al_is_null(ord) || (budget == int64_t{0})) {
    return nullptr;
  } else if (al_head(ord) == bid) {
    return al_cons(true, xa_rev_prepend(prefix, al_tail(ord)));
  } else {
    return xa_air_opt_remove_nearby_block(
      al_tail(ord),
      bid,
      al_fx_sub(budget, int64_t{1}),
      al_cons(al_head(ord), prefix)
    );
  }
}

/// Recognize a hot single-block loop whose body can fall through to the condition.
/// Leave the exit immediately after the condition so the only loop branch is the backedge.
[[nodiscard]] AlVal xa_air_opt_loop_layout_body(auto head, auto ord, auto blks, auto bmap) {
  const auto term = xa_air_blk_term(head);
  const auto args = xa_air_term_args(term);
  const auto take = al_nth(int64_t{1}, args);
  if (al_equal(al_str(xa_air_term_op(term)), "br") && al_is_null(xa_air_v_op_arg2(take))) {
    const auto body_id = al_get(bmap, xa_air_v_op_arg1(take));
    const auto exit_id = al_get(bmap, xa_air_v_op_arg1(al_nth(int64_t{2}, args)));
    const auto rest = al_if((al_is_null(body_id) || (body_id == int64_t{0})), [&]() { return nullptr; }, [&]() { return xa_air_opt_remove_nearby_block(ord, body_id, int64_t{8}, nullptr); });
    if (al_is_pair(al_tail(rest)) && al_equal(al_head(al_tail(rest)), exit_id)) {
      const auto body = xa_air_v_blk_at(blks, body_id);
      const auto attrs = xa_air_blk_attrs(body);
      const auto back = xa_air_blk_term(body);
      if (al_is_null(xa_air_blk_params(body)) &&
        (!(al_truthy(xa_air_v_has_attr_p(attrs, "cold")))) &&
        (!(al_truthy(xa_air_v_has_attr_p(attrs, "handler")))) &&
        (!(al_truthy(xa_air_v_has_attr_p(attrs, "loop-header")))) &&
        al_equal(al_str(xa_air_term_op(back)), "jump") &&
        al_equal(xa_air_v_op_arg1(al_head(xa_air_term_args(back))), xa_air_blk_name(head))) {
        return al_cons(body_id, al_tail(rest));
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Rotate native block layout while leaving every CFG edge and its copies in place.
/// Record new loop-body alignment in the returned map for the x86-64 emitter.
[[nodiscard]] AlVal xa_air_opt_loop_layout(auto ord, auto blks, auto bmap, auto acc, auto align_m) {
  if (al_is_null(ord)) {
    return al_cons(al_reverse(acc), align_m);
  } else {
    const auto bid = al_head(ord);
    const auto blk = xa_air_v_blk_at(blks, bid);
    const auto attrs = xa_air_blk_attrs(blk);
    const auto rot = [&]() -> AlVal {
      if ((bid > int64_t{0}) &&
        al_is_pair(attrs) &&
        al_truthy(xa_air_v_has_attr_p(attrs, "loop-header")) &&
        (!(al_truthy(xa_air_v_has_attr_p(attrs, "cold")))) &&
        (!(al_truthy(xa_air_v_has_attr_p(attrs, "handler"))))) {
        return xa_air_opt_loop_layout_body(blk, al_tail(ord), blks, bmap);
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(rot)) {
      return xa_air_opt_loop_layout(al_tail(ord), blks, bmap, al_cons(bid, acc), align_m);
    } else {
      const auto m = al_if(al_is_null(align_m), [&]() { return AlMap{}; }, [&]() { return align_m; });
      return xa_air_opt_loop_layout(
        al_tail(rot),
        blks,
        bmap,
        al_cons(bid, al_cons(al_head(rot), acc)),
        al_put(al_put(m, bid, al_sym("head")), al_head(rot), al_sym("body"))
      );
    }
  }
}

/// Checks whether a single fact ("fix" or fixnum-bounded range) proves an i64 value fits in signed 61 bits.
[[nodiscard]] AlVal xa_air_opt_l_fact_fit61_p(auto f) {
  if (al_equal(f, "fix")) {
    return true;
  } else if (al_is_pair(f) &&
    al_equal(al_head(f), "range") &&
    al_is_pair(al_tail(f)) &&
    al_is_pair(al_tail(al_tail(f)))) {
    return al_and(
      xa_air_l_fixnum_fits(al_nth(int64_t{1}, f)),
      [&]() -> AlVal {
        return xa_air_l_fixnum_fits(al_nth(int64_t{2}, f));
      }
    );
  } else {
    return nullptr;
  }
}

/// Checks whether any fact in a list proves an i64 value fits in signed 61 bits.
[[nodiscard]] AlVal xa_air_opt_l_facts_fit61_p(auto flist) {
  if (al_is_null(flist)) {
    return nullptr;
  } else if (al_truthy(xa_air_opt_l_fact_fit61_p(al_head(flist)))) {
    return true;
  } else {
    return xa_air_opt_l_facts_fit61_p(al_tail(flist));
  }
}

/// Tests whether an i64 operand is provably signed 61-bit so (l.sar (l.shl x 3) 3) can safely fold to x.
[[nodiscard]] AlVal xa_air_opt_l_op_fit61_p(auto opnd, auto fit61_m, auto valtbl) {
  if (!al_is_pair(opnd)) {
    return nullptr;
  } else {
    const auto tag = al_head(opnd);
    if (al_eq(tag, al_sym("imm-i"))) {
      return xa_air_l_fixnum_fits(al_nth(int64_t{1}, opnd));
    } else if (al_eq(tag, al_sym("var"))) {
      const auto vn = al_nth(int64_t{1}, opnd);
      return al_or(
        al_has(fit61_m, vn),
        [&]() -> AlVal {
          return xa_air_opt_l_facts_fit61_p(xa_air_v_val_facts(vn, valtbl));
        }
      );
    } else {
      return nullptr;
    }
  }
}

/// Identifies instructions that may mutate heap memory or trigger GC/calls, invalidating intra-block f64 forwarding.
[[nodiscard]] AlVal xa_air_opt_l_sr_kills_mem_p(auto ins) {
  const auto op = xa_air_inst_op(ins);
  const auto opstr = al_str(op);
  const auto info = xa_air_op_info(op);
  if (al_is_null(info)) {
    return true;
  } else {
    const auto eff = xa_air_opt_inst_eff_with_info(ins, info);
    return al_or(
      xa_air_v_any_call_op_p(opstr),
      [&]() -> AlVal {
        return (al_equal(opstr, "h.mv.call") ||
          al_equal(opstr, "l.alloc.fill") ||
          al_equal(opstr, "l.store") ||
          al_equal(opstr, "l.storex") ||
          al_equal(opstr, "l.store.wb") ||
          al_equal(opstr, "l.store.rel") ||
          al_equal(opstr, "l.store.sc") ||
          al_equal(opstr, "l.memcpy") ||
          al_equal(opstr, "l.memset") ||
          al_equal(opstr, "l.tc.store") ||
          al_equal(opstr, "v.store") ||
          al_equal(opstr, "l.cas") ||
          al_equal(opstr, "l.xchg") ||
          al_equal(opstr, "l.xadd") ||
          al_equal(opstr, "l.sys") ||
          al_equal(opstr, "h.arena.enter") ||
          al_equal(opstr, "h.arena.exit") ||
          al_equal(opstr, "h.catch.enter") ||
          al_equal(opstr, "h.catch.exit") ||
          ((!(al_equal(opstr, "l.alloc"))) && (!((eff & int64_t{130}) == int64_t{0}))));
      }
    );
  }
}

/// Matches (l.val.bits (l.tag p k)) via def-m and returns tag k so (l.and ... 7) folds to a constant.
[[nodiscard]] AlVal xa_air_opt_l_match_tag_valbits(auto x_op, auto def_m) {
  if (!(al_eq(xa_air_v_op_tag(x_op), al_sym("var")))) {
    return nullptr;
  } else {
    const auto dx = al_get(def_m, xa_air_v_op_arg1(x_op));
    if ((!al_is_null(dx)) &&
      al_eq(al_head(dx), al_sym("val-bits")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, dx)), al_sym("var"))) {
      const auto dv = al_get(def_m, xa_air_v_op_arg1(al_nth(int64_t{1}, dx)));
      if ((!al_is_null(dv)) && al_eq(al_head(dv), al_sym("tag"))) {
        return al_cons(true, al_nth(int64_t{2}, dv));
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// Matches chained wrapping i64 l.add/l.sub with constants via def-m, returning (base-op combined-imm) when signed 32-bit.
[[nodiscard]] AlVal xa_air_opt_l_match_add_imm(auto opstr, auto a0, auto a1, auto ca, auto cb, auto def_m) {
  if ((al_equal(opstr, "l.add") || al_equal(opstr, "l.sub")) &&
    al_eq(xa_air_v_op_tag(a0), al_sym("var")) &&
    (!al_is_null(cb)) &&
    al_is_int(al_tail(cb)) &&
    (!al_is_f64(al_tail(cb)))) {
    const auto da = al_get(def_m, xa_air_v_op_arg1(a0));
    if ((!al_is_null(da)) && al_eq(al_head(da), al_sym("add-imm"))) {
      const auto d1 = al_nth(int64_t{2}, da);
      const auto k2 = al_tail(cb);
      const auto comb = al_if(al_equal(opstr, "l.add"), [&]() { return (d1 + k2); }, [&]() { return (d1 - k2); });
      if ((comb >= int64_t{-2147483648}) && (comb <= int64_t{2147483647})) {
        return al_list(al_nth(int64_t{1}, da), comb);
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  } else if (al_equal(opstr, "l.add") &&
    al_eq(xa_air_v_op_tag(a1), al_sym("var")) &&
    (!al_is_null(ca)) &&
    al_is_int(al_tail(ca)) &&
    (!al_is_f64(al_tail(ca)))) {
    const auto db = al_get(def_m, xa_air_v_op_arg1(a1));
    if ((!al_is_null(db)) && al_eq(al_head(db), al_sym("add-imm"))) {
      const auto comb = (al_nth(int64_t{2}, db) + al_tail(ca));
      if ((comb >= int64_t{-2147483648}) && (comb <= int64_t{2147483647})) {
        return al_list(al_nth(int64_t{1}, db), comb);
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Matches an f64 l.load against a tracked f64 store to a fresh l.alloc (directly or via l.tag) for box forwarding.
[[nodiscard]] AlVal xa_air_opt_l_match_f64_load(auto args, [[maybe_unused]] auto valtbl, auto def_m, auto fstore_m) {
  const auto mops = xa_air_v_mem_operands(args);
  const auto mty = al_nth(int64_t{0}, mops);
  const auto base_op = al_nth(int64_t{1}, mops);
  const auto off_op = al_nth(int64_t{2}, mops);
  if ((al_is_null(mty) || al_equal(al_str(mty), "f64")) &&
    al_eq(xa_air_v_op_tag(base_op), al_sym("var")) &&
    al_eq(xa_air_v_op_tag(off_op), al_sym("imm-i"))) {
    const auto bname = xa_air_v_op_arg1(base_op);
    const auto loff = xa_air_v_op_arg1(off_op);
    const auto dh = al_get(fstore_m, bname);
    if ((!al_is_null(dh)) && (loff == al_head(dh))) {
      return al_tail(dh);
    } else {
      const auto dv = al_get(def_m, bname);
      if ((!al_is_null(dv)) &&
        al_eq(al_head(dv), al_sym("tag")) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, dv)), al_sym("var"))) {
        const auto th = al_get(fstore_m, xa_air_v_op_arg1(al_nth(int64_t{1}, dv)));
        if ((!al_is_null(th)) && ((loff + al_nth(int64_t{2}, dv)) == al_head(th))) {
          return al_tail(th);
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    }
  } else {
    return nullptr;
  }
}

/// Tracks a single-entry f64 store to a freshly allocated l.alloc base at a constant offset for load forwarding.
[[nodiscard]] AlVal xa_air_opt_l_update_fstore(auto args, auto valtbl, auto alloc_m) {
  if (al_is_null(alloc_m)) {
    return nullptr;
  } else {
    const auto mops = xa_air_v_mem_operands(args);
    const auto mty = al_nth(int64_t{0}, mops);
    const auto base_op = al_nth(int64_t{1}, mops);
    const auto off_op = al_nth(int64_t{2}, mops);
    const auto val_op = al_nth(int64_t{3}, mops);
    if ((al_is_null(mty) || al_equal(al_str(mty), "f64")) &&
      (!al_is_null(val_op)) &&
      al_equal(al_str(xa_air_v_op_type(val_op, valtbl)), "f64") &&
      al_eq(xa_air_v_op_tag(base_op), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(off_op), al_sym("imm-i")) &&
      al_has(alloc_m, xa_air_v_op_arg1(base_op))) {
      return al_put(AlMap{}, xa_air_v_op_arg1(base_op), al_cons(xa_air_v_op_arg1(off_op), val_op));
    } else {
      return nullptr;
    }
  }
}

/// Records a type-safe copy/immediate replacement in subst and propagates tag0, ci64, def, and fit61 metadata.
[[nodiscard]] AlVal xa_air_opt_l_copy_to_op(auto d0, auto rep_op, auto d0ty, auto valtbl, auto tag0_m, auto ci64_m, auto def_m, auto fit61_m, auto subst) {
  const auto is_var = al_eq(xa_air_v_op_tag(rep_op), al_sym("var"));
  const auto same_ty = al_and(
    is_var,
    [&]() -> AlVal {
      return al_equal(al_str(xa_air_v_op_type(rep_op, valtbl)), d0ty);
    }
  );
  const auto is_i64_imm = (al_equal(d0ty, "i64") && al_eq(xa_air_v_op_tag(rep_op), al_sym("imm-i")));
  const auto is_f64_imm = (al_equal(d0ty, "f64") && al_eq(xa_air_v_op_tag(rep_op), al_sym("imm-f")));
  const auto can_subst = al_or(
    same_ty,
    [&]() -> AlVal {
      return al_or(is_i64_imm, [&]() -> AlVal { return is_f64_imm; });
    }
  );
  const auto nsubst = al_if(al_truthy(can_subst), [&]() { return al_put(subst, d0, rep_op); }, [&]() { return subst; });
  const auto ntag0 = al_if((al_equal(d0ty, "i64") && al_truthy(xa_air_opt_l_op_tag0_p(rep_op, tag0_m))), [&]() { return al_put(tag0_m, d0, true); }, [&]() { return tag0_m; });
  const auto rc = xa_air_opt_l_op_const_i64(rep_op, ci64_m);
  const auto nci64 = al_if((al_equal(d0ty, "i64") && (!al_is_null(rc))), [&]() { return al_put(ci64_m, d0, al_tail(rc)); }, [&]() { return ci64_m; });
  const auto ndef = [&]() -> AlVal {
    if (al_truthy(is_var)) {
      const auto d = al_get(def_m, xa_air_v_op_arg1(rep_op));
      if (al_is_null(d)) {
        return def_m;
      } else {
        return al_put(def_m, d0, d);
      }
    } else {
      return def_m;
    }
  }();
  const auto nfit = al_if((al_equal(d0ty, "i64") && al_truthy(xa_air_opt_l_op_fit61_p(rep_op, fit61_m, valtbl))), [&]() { return al_put(fit61_m, d0, true); }, [&]() { return fit61_m; });
  return al_list(nsubst, ntag0, nci64, ndef, nfit);
}

/// Strength-reduces unsigned l.udiv/l.urem by constant d>1 into shift/mask (pow2) or Granlund-Montgomery
/// l.umulh multiply-shift sequences (with a - q*d subtraction for remainder).
[[nodiscard]] AlVal xa_air_opt_l_emit_udivrem_sr(auto is_rem, auto dsts, auto a0, auto d, auto facts, auto src, auto attrs, auto valtbl, auto tmp_id, auto acc) {
  const auto p2k = xa_air_opt_u64_pow2_exp(d);
  if (p2k >= int64_t{1}) {
    const auto nins = [&]() -> AlVal {
      if (al_truthy(is_rem)) {
        return xa_air_mk_inst(
          dsts,
          "l.and",
          al_list(a0, al_list(al_sym("imm-i"), (d - int64_t{1}))),
          facts,
          src,
          attrs
        );
      } else {
        return xa_air_mk_inst(
          dsts,
          "l.shr",
          al_list(a0, al_list(al_sym("imm-i"), p2k)),
          facts,
          src,
          attrs
        );
      }
    }();
    return al_cons(al_cons(nins, acc), tmp_id);
  } else {
    const auto lp = xa_air_opt_ceil_log2_pair(d, int64_t{2}, int64_t{1});
    const auto l = al_head(lp);
    const auto p_l = al_tail(lp);
    const auto s = al_fx_sub(l, int64_t{1});
    const auto p_s = al_div(p_l, int64_t{2});
    const auto w64 = al_big_int("18446744073709551616");
    const auto p64s = (w64 * p_s);
    const auto r2 = (d - al_mod(p64s, d));
    const auto nworst = ((w64 - int64_t{1}) - al_mod(w64, d));
    const auto use_2op = ((nworst * r2) < p64s);
    const auto qr = al_if(al_truthy(is_rem), [&]() { return xa_air_opt_fresh_var("_sr_q_", tmp_id, valtbl); }, [&]() { return al_cons(nullptr, tmp_id); });
    const auto qv = al_head(qr);
    const auto id1 = al_tail(qr);
    const auto q_dsts = al_if(al_truthy(is_rem), [&]() { return al_list(al_list(qv, "i64")); }, [&]() { return dsts; });
    const auto q_facts = al_if(al_truthy(is_rem), [&]() { return nullptr; }, [&]() { return facts; });
    const auto q_attrs = al_if(al_truthy(is_rem), [&]() { return nullptr; }, [&]() { return attrs; });
    const auto qres = [&]() -> AlVal {
      if (al_truthy(use_2op)) {
        const auto m2 = (al_div(p64s, d) + int64_t{1});
        const auto tr1 = xa_air_opt_fresh_var("_sr_t_", id1, valtbl);
        const auto t1 = al_head(tr1);
        const auto id2 = al_tail(tr1);
        const auto i1 = xa_air_mk_inst(
          al_list(al_list(t1, "i64")),
          "l.umulh",
          al_list(a0, al_list(al_sym("imm-i"), m2)),
          nullptr,
          src,
          nullptr
        );
        const auto i2 = xa_air_mk_inst(
          q_dsts,
          "l.shr",
          al_list(al_list(al_sym("var"), t1), al_list(al_sym("imm-i"), s)),
          q_facts,
          src,
          q_attrs
        );
        return al_cons(al_cons(i2, al_cons(i1, acc)), id2);
      } else {
        const auto m1 = (al_div((w64 * (p_l - d)), d) + int64_t{1});
        const auto tr1 = xa_air_opt_fresh_var("_sr_t_", id1, valtbl);
        const auto t1 = al_head(tr1);
        const auto tr2 = xa_air_opt_fresh_var("_sr_t_", al_tail(tr1), valtbl);
        const auto t2 = al_head(tr2);
        const auto tr3 = xa_air_opt_fresh_var("_sr_t_", al_tail(tr2), valtbl);
        const auto t3 = al_head(tr3);
        const auto tr4 = xa_air_opt_fresh_var("_sr_t_", al_tail(tr3), valtbl);
        const auto t4 = al_head(tr4);
        const auto id2 = al_tail(tr4);
        const auto i1 = xa_air_mk_inst(
          al_list(al_list(t1, "i64")),
          "l.umulh",
          al_list(a0, al_list(al_sym("imm-i"), m1)),
          nullptr,
          src,
          nullptr
        );
        const auto i2 = xa_air_mk_inst(
          al_list(al_list(t2, "i64")),
          "l.sub",
          al_list(a0, al_list(al_sym("var"), t1)),
          nullptr,
          src,
          nullptr
        );
        const auto i3 = xa_air_mk_inst(
          al_list(al_list(t3, "i64")),
          "l.shr",
          al_list(al_list(al_sym("var"), t2), al_list(al_sym("imm-i"), int64_t{1})),
          nullptr,
          src,
          nullptr
        );
        const auto i4 = xa_air_mk_inst(
          al_list(al_list(t4, "i64")),
          "l.add",
          al_list(al_list(al_sym("var"), t1), al_list(al_sym("var"), t3)),
          nullptr,
          src,
          nullptr
        );
        const auto i5 = xa_air_mk_inst(
          q_dsts,
          "l.shr",
          al_list(al_list(al_sym("var"), t4), al_list(al_sym("imm-i"), s)),
          q_facts,
          src,
          q_attrs
        );
        return al_cons(al_cons(i5, al_cons(i4, al_cons(i3, al_cons(i2, al_cons(i1, acc))))), id2);
      }
    }();
    if (!al_truthy(is_rem)) {
      return qres;
    } else {
      const auto qdr = xa_air_opt_fresh_var("_sr_qd_", al_tail(qres), valtbl);
      const auto qd = al_head(qdr);
      const auto ir1 = xa_air_mk_inst(
        al_list(al_list(qd, "i64")),
        "l.mul",
        al_list(al_list(al_sym("var"), qv), al_list(al_sym("imm-i"), d)),
        nullptr,
        src,
        nullptr
      );
      const auto ir2 = xa_air_mk_inst(
        dsts,
        "l.sub",
        al_list(a0, al_list(al_sym("var"), qd)),
        facts,
        src,
        attrs
      );
      return al_cons(al_cons(ir2, al_cons(ir1, al_head(qres))), al_tail(qdr));
    }
  }
}

/// Searches for the minimal shift and magic multiplier (s . m) for signed 64-bit division by constant d.
[[nodiscard]] AlVal xa_air_opt_sdiv_magic_loop(auto d, auto anc, auto p, auto p2) {
  const auto r = al_mod(p2, d);
  const auto e = (d - r);
  if ((p >= int64_t{127}) || ((e * anc) < p2)) {
    return al_cons(al_fx_sub(p, int64_t{64}), al_div((p2 + e), d));
  } else {
    return xa_air_opt_sdiv_magic_loop(d, anc, al_fx_add(p, int64_t{1}), (p2 * int64_t{2}));
  }
}

/// Computes Hacker's Delight signed 64-bit division magic parameters for a positive constant divisor.
[[nodiscard]] AlVal xa_air_opt_sdiv_magic(auto d) {
  const auto h = al_big_int("9223372036854775808");
  const auto anc = ((h - int64_t{1}) - al_mod(h, d));
  return xa_air_opt_sdiv_magic_loop(d, anc, int64_t{64}, al_big_int("18446744073709551616"));
}

/// Truncate-toward-zero signed integer division matching x86-64 idiv semantics for l.sdiv constant folding.
[[nodiscard]] AlVal xa_air_opt_trunc_sdiv(auto a, auto d) {
  if (a >= int64_t{0}) {
    return al_div(a, d);
  } else {
    return (int64_t{0} - al_div((int64_t{0} - a), d));
  }
}

/// Truncate-toward-zero signed remainder matching x86-64 idiv semantics for l.srem constant folding.
[[nodiscard]] AlVal xa_air_opt_trunc_srem(auto a, auto d) {
  if (a >= int64_t{0}) {
    return al_mod(a, d);
  } else {
    return (int64_t{0} - al_mod((int64_t{0} - a), d));
  }
}

/// Strength-reduces signed l.sdiv/l.srem by constant d>1 into sign-biased shifts (pow2) or l.mulh plus
/// sign-correction sequences (with a - q*d subtraction for remainder).
[[nodiscard]] AlVal xa_air_opt_l_emit_sdivrem_sr(auto is_rem, auto dsts, auto a0, auto d, auto facts, auto src, auto attrs, auto valtbl, auto tmp_id, auto acc) {
  const auto p2k = xa_air_opt_u64_pow2_exp(d);
  const auto qr = al_if(al_truthy(is_rem), [&]() { return xa_air_opt_fresh_var("_sr_sq_", tmp_id, valtbl); }, [&]() { return al_cons(nullptr, tmp_id); });
  const auto qv = al_head(qr);
  const auto id1 = al_tail(qr);
  const auto q_dsts = al_if(al_truthy(is_rem), [&]() { return al_list(al_list(qv, "i64")); }, [&]() { return dsts; });
  const auto q_facts = al_if(al_truthy(is_rem), [&]() { return nullptr; }, [&]() { return facts; });
  const auto q_attrs = al_if(al_truthy(is_rem), [&]() { return nullptr; }, [&]() { return attrs; });
  if (p2k >= int64_t{1}) {
    const auto qres = [&]() -> AlVal {
      if (p2k == int64_t{1}) {
        const auto tr1 = xa_air_opt_fresh_var("_sr_st_", id1, valtbl);
        const auto t1 = al_head(tr1);
        const auto tr2 = xa_air_opt_fresh_var("_sr_st_", al_tail(tr1), valtbl);
        const auto t2 = al_head(tr2);
        const auto id2 = al_tail(tr2);
        const auto i1 = xa_air_mk_inst(
          al_list(al_list(t1, "i64")),
          "l.shr",
          al_list(a0, al_list(al_sym("imm-i"), int64_t{63})),
          nullptr,
          src,
          nullptr
        );
        const auto i2 = xa_air_mk_inst(
          al_list(al_list(t2, "i64")),
          "l.add",
          al_list(a0, al_list(al_sym("var"), t1)),
          nullptr,
          src,
          nullptr
        );
        const auto i3 = xa_air_mk_inst(
          q_dsts,
          "l.sar",
          al_list(al_list(al_sym("var"), t2), al_list(al_sym("imm-i"), int64_t{1})),
          q_facts,
          src,
          q_attrs
        );
        return al_cons(al_cons(i3, al_cons(i2, al_cons(i1, acc))), id2);
      } else {
        const auto tr1 = xa_air_opt_fresh_var("_sr_st_", id1, valtbl);
        const auto t1 = al_head(tr1);
        const auto tr2 = xa_air_opt_fresh_var("_sr_st_", al_tail(tr1), valtbl);
        const auto t2 = al_head(tr2);
        const auto tr3 = xa_air_opt_fresh_var("_sr_st_", al_tail(tr2), valtbl);
        const auto t3 = al_head(tr3);
        const auto id2 = al_tail(tr3);
        const auto i1 = xa_air_mk_inst(
          al_list(al_list(t1, "i64")),
          "l.sar",
          al_list(a0, al_list(al_sym("imm-i"), int64_t{63})),
          nullptr,
          src,
          nullptr
        );
        const auto i2 = xa_air_mk_inst(
          al_list(al_list(t2, "i64")),
          "l.shr",
          al_list(
            al_list(al_sym("var"), t1),
            al_list(al_sym("imm-i"), al_fx_sub(int64_t{64}, p2k))
          ),
          nullptr,
          src,
          nullptr
        );
        const auto i3 = xa_air_mk_inst(
          al_list(al_list(t3, "i64")),
          "l.add",
          al_list(a0, al_list(al_sym("var"), t2)),
          nullptr,
          src,
          nullptr
        );
        const auto i4 = xa_air_mk_inst(
          q_dsts,
          "l.sar",
          al_list(al_list(al_sym("var"), t3), al_list(al_sym("imm-i"), p2k)),
          q_facts,
          src,
          q_attrs
        );
        return al_cons(al_cons(i4, al_cons(i3, al_cons(i2, al_cons(i1, acc)))), id2);
      }
    }();
    if (!al_truthy(is_rem)) {
      return qres;
    } else {
      const auto qdr = xa_air_opt_fresh_var("_sr_sqd_", al_tail(qres), valtbl);
      const auto qd = al_head(qdr);
      const auto ir1 = xa_air_mk_inst(
        al_list(al_list(qd, "i64")),
        "l.shl",
        al_list(al_list(al_sym("var"), qv), al_list(al_sym("imm-i"), p2k)),
        nullptr,
        src,
        nullptr
      );
      const auto ir2 = xa_air_mk_inst(
        dsts,
        "l.sub",
        al_list(a0, al_list(al_sym("var"), qd)),
        facts,
        src,
        attrs
      );
      return al_cons(al_cons(ir2, al_cons(ir1, al_head(qres))), al_tail(qdr));
    }
  } else {
    const auto mg = xa_air_opt_sdiv_magic(d);
    const auto s = al_head(mg);
    const auto ms = xa_air_opt_i64_wrap(al_tail(mg));
    const auto tr0 = xa_air_opt_fresh_var("_sr_sm_", id1, valtbl);
    const auto t0 = al_head(tr0);
    const auto id2 = al_tail(tr0);
    const auto i0 = xa_air_mk_inst(
      al_list(al_list(t0, "i64")),
      "l.mulh",
      al_list(a0, al_list(al_sym("imm-i"), ms)),
      nullptr,
      src,
      nullptr
    );
    const auto acc0 = al_cons(i0, acc);
    const auto fix_pair = [&]() -> AlVal {
      if (ms < int64_t{0}) {
        const auto tr1 = xa_air_opt_fresh_var("_sr_sm_", id2, valtbl);
        const auto t1 = al_head(tr1);
        const auto ia = xa_air_mk_inst(
          al_list(al_list(t1, "i64")),
          "l.add",
          al_list(al_list(al_sym("var"), t0), a0),
          nullptr,
          src,
          nullptr
        );
        return al_list(t1, al_cons(ia, acc0), al_tail(tr1));
      } else {
        return al_list(t0, acc0, id2);
      }
    }();
    const auto v1 = al_nth(int64_t{0}, fix_pair);
    const auto acc1 = al_nth(int64_t{1}, fix_pair);
    const auto id3 = al_nth(int64_t{2}, fix_pair);
    const auto sh_pair = [&]() -> AlVal {
      if (s > int64_t{0}) {
        const auto tr2 = xa_air_opt_fresh_var("_sr_sm_", id3, valtbl);
        const auto t2 = al_head(tr2);
        const auto ish = xa_air_mk_inst(
          al_list(al_list(t2, "i64")),
          "l.sar",
          al_list(al_list(al_sym("var"), v1), al_list(al_sym("imm-i"), s)),
          nullptr,
          src,
          nullptr
        );
        return al_list(t2, al_cons(ish, acc1), al_tail(tr2));
      } else {
        return al_list(v1, acc1, id3);
      }
    }();
    const auto v2 = al_nth(int64_t{0}, sh_pair);
    const auto acc2 = al_nth(int64_t{1}, sh_pair);
    const auto id4 = al_nth(int64_t{2}, sh_pair);
    const auto trs = xa_air_opt_fresh_var("_sr_ss_", id4, valtbl);
    const auto ts = al_head(trs);
    const auto id5 = al_tail(trs);
    const auto isgn = xa_air_mk_inst(
      al_list(al_list(ts, "i64")),
      "l.shr",
      al_list(a0, al_list(al_sym("imm-i"), int64_t{63})),
      nullptr,
      src,
      nullptr
    );
    const auto iq = xa_air_mk_inst(
      q_dsts,
      "l.add",
      al_list(al_list(al_sym("var"), v2), al_list(al_sym("var"), ts)),
      q_facts,
      src,
      q_attrs
    );
    const auto qres = al_cons(al_cons(iq, al_cons(isgn, acc2)), id5);
    if (!al_truthy(is_rem)) {
      return qres;
    } else {
      const auto qdr = xa_air_opt_fresh_var("_sr_sqd_", al_tail(qres), valtbl);
      const auto qd = al_head(qdr);
      const auto ir1 = xa_air_mk_inst(
        al_list(al_list(qd, "i64")),
        "l.mul",
        al_list(al_list(al_sym("var"), qv), al_list(al_sym("imm-i"), d)),
        nullptr,
        src,
        nullptr
      );
      const auto ir2 = xa_air_mk_inst(
        dsts,
        "l.sub",
        al_list(a0, al_list(al_sym("var"), qd)),
        facts,
        src,
        attrs
      );
      return al_cons(al_cons(ir2, al_cons(ir1, al_head(qres))), al_tail(qdr));
    }
  }
}

/// Finds the b1 underlying an i64 zero-extension tested against a bit constant.
[[nodiscard]] AlVal xa_air_opt_l_match_zext_b1(auto op, auto a, auto b, auto ca, auto cb, auto def_m) {
  if (al_equal(op, "l.eq") || al_equal(op, "l.ne")) {
    const auto rhs_const = ((!al_is_null(cb)) && al_eq(xa_air_v_op_tag(a), al_sym("var")));
    const auto lhs_const = ((!al_is_null(ca)) && al_eq(xa_air_v_op_tag(b), al_sym("var")));
    const auto d = [&]() -> AlVal {
      if (al_truthy(rhs_const)) {
        return al_get(def_m, xa_air_v_op_arg1(a));
      } else if (al_truthy(lhs_const)) {
        return al_get(def_m, xa_air_v_op_arg1(b));
      } else {
        return nullptr;
      }
    }();
    const auto k = al_if(al_truthy(rhs_const), [&]() { return cb; }, [&]() { return ca; });
    if (al_is_pair(d) &&
      al_eq(al_head(d), al_sym("zext-b1")) &&
      (!al_is_null(k)) &&
      ((al_tail(k) == int64_t{0}) || (al_tail(k) == int64_t{1}))) {
      return al_cons(al_nth(int64_t{1}, d), al_eq(al_equal(op, "l.eq"), (al_tail(k) == int64_t{1})));
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Appends an instruction into the lazy-copied block accumulator, materializing the prefix only on first edit.
[[nodiscard]] AlVal xa_air_opt_l_sr_acc(auto insts, auto i, auto ins, auto acc, auto chg, auto new_chg) {
  if (al_truthy(chg)) {
    return al_cons(ins, acc);
  } else if (al_truthy(new_chg)) {
    return al_cons(ins, xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr));
  } else {
    return nullptr;
  }
}

/// Carries tag0 through overflow arithmetic without rewriting the instruction.
// local
[[nodiscard]] AlVal xa_air_opt_l_sr_overflow(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext1, auto tmp_id, auto acc_keep, auto nchg_keep, auto opstr, auto args, auto d0) {
  const auto t0_a = xa_air_opt_l_op_tag0_p(al_nth(int64_t{0}, args), tag0_m);
  const auto t0_b = xa_air_opt_l_op_tag0_p(al_nth(int64_t{1}, args), tag0_m);
  const auto is_t0 = al_if(al_equal(opstr, "l.mul.ovf"), [&]() { return al_or(t0_a, [&]() -> AlVal { return t0_b; }); }, [&]() { return al_and(t0_a, [&]() -> AlVal { return t0_b; }); });
  const auto ntag0 = al_if(al_truthy(is_t0), [&]() { return al_put(tag0_m, d0, true); }, [&]() { return tag0_m; });
  return xa_air_opt_l_sr_insts(
    insts,
    al_fx_add(i, int64_t{1}),
    n,
    valtbl,
    blocks,
    ntag0,
    ci64_m,
    cb1_m,
    not_b1_m,
    def_m,
    subst,
    ext1,
    tmp_id,
    acc_keep,
    nchg_keep
  );
}

/// Intra-block AIR-L strength reduction and simplification: constant folding, algebraic identities, tag0/fit61
/// tracking, val.bits/fix.word and sar/shl round-trips, add/sub reassociation, f64 box forwarding, and div/rem lowering.
[[nodiscard]] AlVal xa_air_opt_l_sr_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext, auto tmp_id, auto acc, auto chg) {
  if (i >= n) {
    return al_list(
      al_if(al_truthy(chg), [&]() { return xa_air_list_to_vec(al_reverse(acc)); }, [&]() { return insts; }),
      tag0_m,
      ci64_m,
      cb1_m,
      not_b1_m,
      def_m,
      subst,
      al_nth(int64_t{0}, ext),
      tmp_id,
      chg,
      ((!(al_is_null(al_nth(int64_t{1}, ext)))) && al_has(al_nth(int64_t{1}, ext), "__hcase__"))
    );
  } else {
    const auto orig = al_vec_ref(insts, i);
    const auto ins = al_if((al_len(subst) == int64_t{0}), [&]() { return orig; }, [&]() { return xa_air_opt_subst_inst(orig, subst); });
    const auto sub_chg = (!(al_eq(ins, orig)));
    const auto dsts = xa_air_inst_dsts(ins);
    const auto iop = xa_air_inst_op(ins);
    const auto iargs = xa_air_inst_args(ins);
    const auto ifacts = xa_air_inst_facts(ins);
    const auto isrc = xa_air_inst_src(ins);
    const auto iattrs = xa_air_inst_attrs(ins);
    const auto d0 = al_if(al_is_pair(dsts), [&]() { return xa_air_v_dst_name(al_head(dsts)); }, [&]() { return nullptr; });
    const auto fit61_m = al_nth(int64_t{0}, ext);
    const auto alloc_m = al_nth(int64_t{1}, ext);
    const auto fstore_m = al_nth(int64_t{2}, ext);
    if (!al_is_str(d0)) {
      return xa_air_opt_l_sr_void_inst(
        insts,
        i,
        n,
        valtbl,
        blocks,
        tag0_m,
        ci64_m,
        cb1_m,
        not_b1_m,
        def_m,
        subst,
        ext,
        tmp_id,
        acc,
        chg,
        iop,
        iargs,
        ifacts,
        isrc,
        iattrs,
        ins,
        sub_chg,
        fit61_m,
        alloc_m,
        fstore_m
      );
    } else {
      const auto op = iop;
      const auto opstr = al_if(al_is_str(op), [&]() { return op; }, [&]() { return al_str(op); });
      const auto olen = al_len(opstr);
      const auto c0 = al_if((olen >= int64_t{3}), [&]() { return al_at_c<0>(opstr); }, [&]() { return int64_t{0}; });
      const auto c2 = al_if((olen >= int64_t{3}), [&]() { return al_at_c<2>(opstr); }, [&]() { return int64_t{0}; });
      const auto args0 = iargs;
      const auto count0 = [&]() -> AlVal {
        if ((c0 == int64_t{108}) &&
          (c2 == int64_t{115}) &&
          (al_equal(opstr, "l.shl") || al_equal(opstr, "l.shr") || al_equal(opstr, "l.sar"))) {
          return al_nth(int64_t{1}, args0);
        } else {
          return nullptr;
        }
      }();
      const auto count1 = al_if(al_is_null(count0), [&]() { return nullptr; }, [&]() { return xa_air_opt_l_unmask_shift_count(count0, valtbl, blocks); });
      const auto args = al_if(al_eq(count0, count1), [&]() { return args0; }, [&]() { return al_list(al_head(args0), xa_air_opt_subst_op(count1, subst)); });
      const auto facts = ifacts;
      const auto attrs = iattrs;
      const auto sub_chg_2 = al_or(sub_chg, [&]() -> AlVal { return (!(al_eq(args, args0))); });
      const auto ins_2 = al_if(al_eq(args, args0), [&]() { return ins; }, [&]() { return xa_air_mk_inst(dsts, op, args, facts, isrc, attrs); });
      const auto fstore1 = al_if(((!al_is_null(fstore_m)) && al_truthy(xa_air_opt_l_sr_kills_mem_p(ins_2))), [&]() { return nullptr; }, [&]() { return fstore_m; });
      const auto ext1 = al_if(al_eq(fstore1, fstore_m), [&]() { return ext; }, [&]() { return al_list(fit61_m, alloc_m, fstore1); });
      const auto acc_keep = xa_air_opt_l_sr_acc(insts, i, ins_2, acc, chg, sub_chg_2);
      const auto nchg_keep = al_or(chg, [&]() -> AlVal { return sub_chg_2; });
      if (c0 == int64_t{104}) {
        return xa_air_opt_l_sr_high(
          insts,
          i,
          n,
          valtbl,
          blocks,
          tag0_m,
          ci64_m,
          cb1_m,
          not_b1_m,
          def_m,
          subst,
          ext1,
          tmp_id,
          acc,
          chg,
          acc_keep,
          nchg_keep,
          d0,
          dsts,
          op,
          opstr,
          c2,
          args,
          facts,
          isrc,
          attrs,
          ins_2,
          sub_chg_2,
          fit61_m,
          alloc_m,
          fstore1
        );
      } else if (!(c0 == int64_t{108})) {
        return xa_air_opt_l_sr_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          valtbl,
          blocks,
          tag0_m,
          ci64_m,
          cb1_m,
          not_b1_m,
          def_m,
          subst,
          ext1,
          tmp_id,
          acc_keep,
          nchg_keep
        );
      } else if ((c2 == int64_t{118}) && al_equal(opstr, "l.val.bits") && al_is_pair(args)) {
        return xa_air_opt_l_sr_val_bits(
          insts,
          i,
          n,
          valtbl,
          blocks,
          tag0_m,
          ci64_m,
          cb1_m,
          not_b1_m,
          def_m,
          subst,
          ext1,
          tmp_id,
          acc,
          chg,
          acc_keep,
          nchg_keep,
          d0,
          dsts,
          args,
          facts,
          isrc,
          attrs,
          ins_2,
          fit61_m,
          alloc_m,
          fstore1
        );
      } else if ((c2 == int64_t{102}) && al_equal(opstr, "l.fix.word") && al_is_pair(args)) {
        return xa_air_opt_l_sr_fix_word(
          insts,
          i,
          n,
          valtbl,
          blocks,
          tag0_m,
          ci64_m,
          cb1_m,
          not_b1_m,
          def_m,
          subst,
          ext1,
          tmp_id,
          acc,
          chg,
          acc_keep,
          nchg_keep,
          d0,
          dsts,
          op,
          args,
          facts,
          isrc,
          attrs,
          ins_2,
          sub_chg_2,
          fit61_m
        );
      } else if ((c2 == int64_t{97}) && al_equal(opstr, "l.alloc")) {
        return xa_air_opt_l_sr_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          valtbl,
          blocks,
          tag0_m,
          ci64_m,
          cb1_m,
          not_b1_m,
          def_m,
          subst,
          al_list(
            fit61_m,
            al_put(al_if(al_is_null(alloc_m), [&]() { return AlMap{}; }, [&]() { return alloc_m; }), d0, true),
            fstore1
          ),
          tmp_id,
          acc_keep,
          nchg_keep
        );
      } else if ((c2 == int64_t{116}) &&
        al_equal(opstr, "l.tag") &&
        al_is_pair(args) &&
        al_is_pair(al_tail(args)) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, args)), al_sym("imm-i"))) {
        const auto ndef = al_put(def_m, d0, al_list(
          al_sym("tag"),
          al_nth(int64_t{0}, args),
          xa_air_v_op_arg1(al_nth(int64_t{1}, args))
        ));
        return xa_air_opt_l_sr_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          valtbl,
          blocks,
          tag0_m,
          ci64_m,
          cb1_m,
          not_b1_m,
          ndef,
          subst,
          ext1,
          tmp_id,
          acc_keep,
          nchg_keep
        );
      } else if ((c2 == int64_t{108}) &&
        al_equal(opstr, "l.load") &&
        (!al_is_null(fstore1)) &&
        al_equal(al_str(xa_air_v_dst_type(al_head(dsts))), "f64") &&
        al_is_pair(args)) {
        return xa_air_opt_l_sr_f64_load(
          insts,
          i,
          n,
          valtbl,
          blocks,
          tag0_m,
          ci64_m,
          cb1_m,
          not_b1_m,
          def_m,
          subst,
          ext1,
          tmp_id,
          acc,
          chg,
          acc_keep,
          nchg_keep,
          d0,
          args,
          ins_2,
          fit61_m,
          fstore1
        );
      } else if ((c2 == int64_t{108}) &&
        al_equal(opstr, "l.load") &&
        al_truthy(xa_air_v_type_is_p(xa_air_v_dst_type(al_head(dsts)), "i64")) &&
        al_is_pair(al_tail(al_tail(args))) &&
        al_truthy(xa_air_opt_l_sr_len_load_fit61_p(args, valtbl))) {
        return xa_air_opt_l_sr_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          valtbl,
          blocks,
          tag0_m,
          ci64_m,
          cb1_m,
          not_b1_m,
          def_m,
          subst,
          al_list(al_put(fit61_m, d0, true), alloc_m, fstore1),
          tmp_id,
          acc_keep,
          nchg_keep
        );
      } else if ((c2 == int64_t{108}) && al_equal(opstr, "l.loadx") && al_is_pair(args)) {
        const auto lxf = xa_air_opt_l_fold_loadx_inst(dsts, args, facts, isrc, attrs, ci64_m);
        return xa_air_opt_l_sr_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          valtbl,
          blocks,
          tag0_m,
          ci64_m,
          cb1_m,
          not_b1_m,
          def_m,
          subst,
          ext1,
          tmp_id,
          al_if(al_is_null(lxf), [&]() { return acc_keep; }, [&]() { return xa_air_opt_l_sr_acc(insts, i, lxf, acc, chg, true); }),
          al_or(nchg_keep, [&]() -> AlVal { return (!al_is_null(lxf)); })
        );
      } else if ((c2 == int64_t{117}) &&
        al_equal(al_str(xa_air_v_dst_type(al_head(dsts))), "i64") &&
        (al_equal(opstr, "l.udiv") || al_equal(opstr, "l.urem")) &&
        al_is_pair(args) &&
        al_is_pair(al_tail(args)) &&
        al_equal(al_str(xa_air_v_op_type(al_nth(int64_t{0}, args), valtbl)), "i64")) {
        return xa_air_opt_l_sr_unsigned_divrem(
          insts,
          i,
          n,
          valtbl,
          blocks,
          tag0_m,
          ci64_m,
          cb1_m,
          not_b1_m,
          def_m,
          subst,
          ext1,
          tmp_id,
          acc,
          chg,
          acc_keep,
          nchg_keep,
          d0,
          dsts,
          opstr,
          args,
          facts,
          isrc,
          attrs,
          fit61_m,
          alloc_m,
          fstore1
        );
      } else if ((c2 == int64_t{115}) &&
        al_equal(al_str(xa_air_v_dst_type(al_head(dsts))), "i64") &&
        (al_equal(opstr, "l.sdiv") || al_equal(opstr, "l.srem")) &&
        al_is_pair(args) &&
        al_is_pair(al_tail(args)) &&
        al_equal(al_str(xa_air_v_op_type(al_nth(int64_t{0}, args), valtbl)), "i64")) {
        return xa_air_opt_l_sr_signed_divrem(
          insts,
          i,
          n,
          valtbl,
          blocks,
          tag0_m,
          ci64_m,
          cb1_m,
          not_b1_m,
          def_m,
          subst,
          ext1,
          tmp_id,
          acc,
          chg,
          acc_keep,
          nchg_keep,
          d0,
          dsts,
          opstr,
          args,
          facts,
          isrc,
          attrs,
          fit61_m,
          alloc_m,
          fstore1
        );
      } else if (al_equal(al_str(xa_air_v_dst_type(al_head(dsts))), "i64") &&
        al_is_pair(args) &&
        al_is_pair(al_tail(args)) &&
        al_truthy(xa_air_opt_l_bin_op_p(opstr))) {
        return xa_air_opt_l_sr_binop(
          insts,
          i,
          n,
          valtbl,
          blocks,
          tag0_m,
          ci64_m,
          cb1_m,
          not_b1_m,
          def_m,
          subst,
          ext1,
          tmp_id,
          acc,
          chg,
          acc_keep,
          nchg_keep,
          d0,
          dsts,
          opstr,
          args,
          facts,
          isrc,
          attrs,
          ins_2,
          fit61_m,
          alloc_m,
          fstore1
        );
      } else if ((al_equal(opstr, "l.add.ovf") ||
          al_equal(opstr, "l.sub.ovf") ||
          al_equal(opstr, "l.mul.ovf")) &&
        al_is_pair(args) &&
        al_is_pair(al_tail(args))) {
        return xa_air_opt_l_sr_overflow(
          insts,
          i,
          n,
          valtbl,
          blocks,
          tag0_m,
          ci64_m,
          cb1_m,
          not_b1_m,
          def_m,
          subst,
          ext1,
          tmp_id,
          acc_keep,
          nchg_keep,
          opstr,
          args,
          d0
        );
      } else if (al_is_pair(args) && al_is_pair(al_tail(args)) && al_truthy(xa_air_opt_l_cmp_op_p(opstr))) {
        return xa_air_opt_l_sr_compare(
          insts,
          i,
          n,
          valtbl,
          blocks,
          tag0_m,
          ci64_m,
          cb1_m,
          not_b1_m,
          def_m,
          subst,
          ext1,
          tmp_id,
          acc,
          chg,
          acc_keep,
          nchg_keep,
          d0,
          dsts,
          opstr,
          args,
          isrc,
          attrs,
          ins_2,
          fit61_m
        );
      } else if ((c2 == int64_t{115}) &&
        al_equal(opstr, "l.select") &&
        al_is_pair(args) &&
        al_is_pair(al_tail(args)) &&
        al_is_pair(al_tail(al_tail(args)))) {
        return xa_air_opt_l_sr_select(
          insts,
          i,
          n,
          valtbl,
          blocks,
          tag0_m,
          ci64_m,
          cb1_m,
          not_b1_m,
          def_m,
          subst,
          ext1,
          tmp_id,
          acc,
          chg,
          acc_keep,
          nchg_keep,
          d0,
          dsts,
          args,
          ins_2,
          fit61_m,
          alloc_m,
          fstore1
        );
      } else if ((c2 == int64_t{122}) &&
        al_equal(opstr, "l.zext") &&
        al_equal(al_str(xa_air_v_dst_type(al_head(dsts))), "i64") &&
        al_is_pair(args)) {
        return xa_air_opt_l_sr_zext(
          insts,
          i,
          n,
          valtbl,
          blocks,
          tag0_m,
          ci64_m,
          cb1_m,
          not_b1_m,
          def_m,
          subst,
          ext1,
          tmp_id,
          acc,
          chg,
          acc_keep,
          nchg_keep,
          d0,
          dsts,
          args,
          facts,
          isrc,
          attrs,
          fit61_m,
          alloc_m,
          fstore1
        );
      } else if ((c2 == int64_t{115}) &&
        al_equal(opstr, "l.sext") &&
        al_equal(al_str(xa_air_v_dst_type(al_head(dsts))), "i64") &&
        al_is_pair(args)) {
        return xa_air_opt_l_sr_sext(
          insts,
          i,
          n,
          valtbl,
          blocks,
          tag0_m,
          ci64_m,
          cb1_m,
          not_b1_m,
          def_m,
          subst,
          ext1,
          tmp_id,
          acc_keep,
          nchg_keep,
          d0,
          args,
          fit61_m,
          alloc_m,
          fstore1
        );
      } else if (al_equal(al_str(xa_air_v_dst_type(al_head(dsts))), "i64") &&
        al_is_pair(args) &&
        (al_equal(opstr, "l.ctz") || al_equal(opstr, "l.not"))) {
        return xa_air_opt_l_sr_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          valtbl,
          blocks,
          tag0_m,
          ci64_m,
          cb1_m,
          not_b1_m,
          al_put(def_m, d0, al_list(
            (al_equal(opstr, "l.ctz") ? al_sym("ctz") : al_sym("not")),
            al_nth(int64_t{0}, args)
          )),
          subst,
          ext1,
          tmp_id,
          acc_keep,
          nchg_keep
        );
      } else {
        return xa_air_opt_l_sr_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          valtbl,
          blocks,
          tag0_m,
          ci64_m,
          cb1_m,
          not_b1_m,
          def_m,
          subst,
          ext1,
          tmp_id,
          acc_keep,
          nchg_keep
        );
      }
    }
  }
}

/// Records high-level constant definitions and marks blocks containing h.case.
// local
[[nodiscard]] AlVal xa_air_opt_l_sr_high(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext1, auto tmp_id, auto acc, auto chg, auto acc_keep, auto nchg_keep, auto d0, auto dsts, auto op, auto opstr, auto c2, auto args, auto facts, auto isrc, auto attrs, auto ins, auto sub_chg, auto fit61_m, auto alloc_m, auto fstore1) {
  if ((c2 == int64_t{99}) && al_equal(opstr, "h.const") && al_is_pair(args)) {
    const auto a0 = al_nth(int64_t{0}, args);
    const auto atag = xa_air_v_op_tag(a0);
    if (al_eq(atag, al_sym("imm-i")) && al_truthy(xa_air_l_fixnum_fits(xa_air_v_op_arg1(a0)))) {
      const auto nval = xa_air_v_op_arg1(a0);
      const auto nfacts = xa_air_opt_facts_add(facts, "fix");
      const auto fchg = (!(al_equal(nfacts, facts)));
      const auto nins = al_if(al_truthy(fchg), [&]() { return xa_air_mk_inst(dsts, op, args, nfacts, isrc, attrs); }, [&]() { return ins; });
      const auto ndef = al_put(def_m, d0, al_list(al_sym("const-fix"), nval));
      return xa_air_opt_l_sr_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        valtbl,
        blocks,
        tag0_m,
        ci64_m,
        cb1_m,
        not_b1_m,
        ndef,
        subst,
        ext1,
        tmp_id,
        xa_air_opt_l_sr_acc(
          insts,
          i,
          nins,
          acc,
          chg,
          al_or(sub_chg, [&]() -> AlVal { return fchg; })
        ),
        al_or(nchg_keep, [&]() -> AlVal { return fchg; })
      );
    } else if (al_eq(atag, al_sym("imm-nil"))) {
      const auto ndef = al_put(def_m, d0, al_list(al_sym("const-nil")));
      return xa_air_opt_l_sr_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        valtbl,
        blocks,
        tag0_m,
        ci64_m,
        cb1_m,
        not_b1_m,
        ndef,
        subst,
        ext1,
        tmp_id,
        acc_keep,
        nchg_keep
      );
    } else if (al_eq(atag, al_sym("imm-t")) ||
      al_eq(atag, al_sym("imm-sym")) ||
      al_eq(atag, al_sym("imm-i")) ||
      al_eq(atag, al_sym("imm-f")) ||
      al_eq(atag, al_sym("imm-str")) ||
      al_eq(atag, al_sym("imm-data"))) {
      const auto ndef = al_put(def_m, d0, al_list(al_sym("const-non-nil")));
      return xa_air_opt_l_sr_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        valtbl,
        blocks,
        tag0_m,
        ci64_m,
        cb1_m,
        not_b1_m,
        ndef,
        subst,
        ext1,
        tmp_id,
        acc_keep,
        nchg_keep
      );
    } else {
      return xa_air_opt_l_sr_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        valtbl,
        blocks,
        tag0_m,
        ci64_m,
        cb1_m,
        not_b1_m,
        def_m,
        subst,
        ext1,
        tmp_id,
        acc_keep,
        nchg_keep
      );
    }
  } else if ((c2 == int64_t{99}) && al_equal(opstr, "h.case")) {
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      tag0_m,
      ci64_m,
      cb1_m,
      not_b1_m,
      def_m,
      subst,
      al_list(
        fit61_m,
        al_put(al_if(al_is_null(alloc_m), [&]() { return AlMap{}; }, [&]() { return alloc_m; }), "__hcase__", true),
        fstore1
      ),
      tmp_id,
      acc_keep,
      nchg_keep
    );
  } else {
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      tag0_m,
      ci64_m,
      cb1_m,
      not_b1_m,
      def_m,
      subst,
      ext1,
      tmp_id,
      acc_keep,
      nchg_keep
    );
  }
}

/// Folds fixnum and nil bit patterns and records facts for remaining l.val.bits.
// local
[[nodiscard]] AlVal xa_air_opt_l_sr_val_bits(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext1, auto tmp_id, auto acc, auto chg, auto acc_keep, auto nchg_keep, auto d0, auto dsts, auto args, auto facts, auto isrc, auto attrs, auto ins, auto fit61_m, auto alloc_m, auto fstore1) {
  const auto a0 = al_nth(int64_t{0}, args);
  const auto a0_is_var = al_eq(xa_air_v_op_tag(a0), al_sym("var"));
  const auto d = al_if(al_truthy(a0_is_var), [&]() { return al_get(def_m, xa_air_v_op_arg1(a0)); }, [&]() { return nullptr; });
  if ((!al_is_null(d)) && al_eq(al_head(d), al_sym("fix-word"))) {
    const auto w_op = al_nth(int64_t{1}, d);
    if (al_truthy(xa_air_opt_l_op_tag0_p(w_op, tag0_m))) {
      const auto cr = xa_air_opt_l_copy_to_op(d0, w_op, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
      const auto next = al_list(al_nth(int64_t{4}, cr), alloc_m, fstore1);
      return xa_air_opt_l_sr_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        valtbl,
        blocks,
        al_nth(int64_t{1}, cr),
        al_nth(int64_t{2}, cr),
        cb1_m,
        not_b1_m,
        al_nth(int64_t{3}, cr),
        al_nth(int64_t{0}, cr),
        next,
        tmp_id,
        xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, true),
        true
      );
    } else {
      return xa_air_opt_l_sr_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        valtbl,
        blocks,
        al_put(tag0_m, d0, true),
        ci64_m,
        cb1_m,
        not_b1_m,
        al_put(def_m, d0, al_list(al_sym("val-bits"), a0)),
        subst,
        ext1,
        tmp_id,
        acc_keep,
        nchg_keep
      );
    }
  } else if ((!al_is_null(d)) && al_eq(al_head(d), al_sym("const-fix"))) {
    const auto w = (al_nth(int64_t{1}, d) * int64_t{8});
    const auto nins = xa_air_mk_inst(
      dsts,
      "l.add",
      al_list(al_list(al_sym("imm-i"), w), al_list(al_sym("imm-i"), int64_t{0})),
      facts,
      isrc,
      attrs
    );
    const auto nsubst = al_put(subst, d0, al_list(al_sym("imm-i"), w));
    const auto nci64 = al_put(ci64_m, d0, w);
    const auto ntag0 = al_put(tag0_m, d0, true);
    const auto nfit = al_if(al_truthy(xa_air_l_fixnum_fits(w)), [&]() { return al_put(fit61_m, d0, true); }, [&]() { return fit61_m; });
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      ntag0,
      nci64,
      cb1_m,
      not_b1_m,
      def_m,
      nsubst,
      al_list(nfit, alloc_m, fstore1),
      tmp_id,
      xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true),
      true
    );
  } else if (al_eq(xa_air_v_op_tag(a0), al_sym("imm-nil")) ||
    ((!al_is_null(d)) && al_eq(al_head(d), al_sym("const-nil")))) {
    const auto nins = xa_air_mk_inst(
      dsts,
      "l.add",
      al_list(al_list(al_sym("imm-i"), int64_t{7}), al_list(al_sym("imm-i"), int64_t{0})),
      facts,
      isrc,
      attrs
    );
    const auto nsubst = al_put(subst, d0, al_list(al_sym("imm-i"), int64_t{7}));
    const auto nci64 = al_put(ci64_m, d0, int64_t{7});
    const auto nfit = al_put(fit61_m, d0, true);
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      tag0_m,
      nci64,
      cb1_m,
      not_b1_m,
      def_m,
      nsubst,
      al_list(nfit, alloc_m, fstore1),
      tmp_id,
      xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true),
      true
    );
  } else if (al_truthy(xa_air_opt_l_val_has_fix_p(a0, valtbl, blocks))) {
    const auto ntag0 = al_put(tag0_m, d0, true);
    const auto ndef = al_put(def_m, d0, al_list(al_sym("val-bits"), a0));
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      ntag0,
      ci64_m,
      cb1_m,
      not_b1_m,
      ndef,
      subst,
      ext1,
      tmp_id,
      acc_keep,
      nchg_keep
    );
  } else {
    const auto ndef = al_put(def_m, d0, al_list(al_sym("val-bits"), a0));
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      tag0_m,
      ci64_m,
      cb1_m,
      not_b1_m,
      ndef,
      subst,
      ext1,
      tmp_id,
      acc_keep,
      nchg_keep
    );
  }
}

/// Cancels a proven fixnum bit round-trip or records the l.fix.word definition.
// local
[[nodiscard]] AlVal xa_air_opt_l_sr_fix_word(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext1, auto tmp_id, auto acc, auto chg, auto acc_keep, auto nchg_keep, auto d0, auto dsts, auto op, auto args, auto facts, auto isrc, auto attrs, auto ins, auto sub_chg, auto fit61_m) {
  const auto a0 = al_nth(int64_t{0}, args);
  const auto a0_is_var = al_eq(xa_air_v_op_tag(a0), al_sym("var"));
  const auto d = al_if(al_truthy(a0_is_var), [&]() { return al_get(def_m, xa_air_v_op_arg1(a0)); }, [&]() { return nullptr; });
  if ((!al_is_null(d)) &&
    al_eq(al_head(d), al_sym("val-bits")) &&
    al_truthy(xa_air_opt_l_val_has_fix_p(al_nth(int64_t{1}, d), valtbl, blocks))) {
    const auto x_op = al_nth(int64_t{1}, d);
    const auto cr = xa_air_opt_l_copy_to_op(d0, x_op, "val", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      al_nth(int64_t{1}, cr),
      al_nth(int64_t{2}, cr),
      cb1_m,
      not_b1_m,
      al_nth(int64_t{3}, cr),
      al_nth(int64_t{0}, cr),
      ext1,
      tmp_id,
      xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, true),
      true
    );
  } else if (al_truthy(xa_air_opt_l_op_tag0_p(a0, tag0_m))) {
    const auto has_t0 = xa_air_opt_tags_has_p(attrs, "tag0");
    const auto nattrs = al_if(al_truthy(has_t0), [&]() { return attrs; }, [&]() { return xa_air_opt_attrs_set(attrs, "tag0", true); });
    const auto nins = al_if(al_truthy(has_t0), [&]() { return ins; }, [&]() { return xa_air_mk_inst(dsts, op, args, facts, isrc, nattrs); });
    const auto ndef = al_put(def_m, d0, al_list(al_sym("fix-word"), a0));
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      tag0_m,
      ci64_m,
      cb1_m,
      not_b1_m,
      ndef,
      subst,
      ext1,
      tmp_id,
      xa_air_opt_l_sr_acc(
        insts,
        i,
        nins,
        acc,
        chg,
        al_or(sub_chg, [&]() -> AlVal { return (!al_truthy(has_t0)); })
      ),
      al_or(nchg_keep, [&]() -> AlVal { return (!al_truthy(has_t0)); })
    );
  } else {
    const auto ndef = al_put(def_m, d0, al_list(al_sym("fix-word"), a0));
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      tag0_m,
      ci64_m,
      cb1_m,
      not_b1_m,
      ndef,
      subst,
      ext1,
      tmp_id,
      acc_keep,
      nchg_keep
    );
  }
}

/// Forwards a tracked f64 box store to a matching load when available.
// local
[[nodiscard]] AlVal xa_air_opt_l_sr_f64_load(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext1, auto tmp_id, auto acc, auto chg, auto acc_keep, auto nchg_keep, auto d0, auto args, auto ins, auto fit61_m, auto fstore1) {
  const auto fwd = xa_air_opt_l_match_f64_load(args, valtbl, def_m, fstore1);
  if (al_is_null(fwd)) {
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      tag0_m,
      ci64_m,
      cb1_m,
      not_b1_m,
      def_m,
      subst,
      ext1,
      tmp_id,
      acc_keep,
      nchg_keep
    );
  } else {
    const auto cr = xa_air_opt_l_copy_to_op(d0, fwd, "f64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      al_nth(int64_t{1}, cr),
      al_nth(int64_t{2}, cr),
      cb1_m,
      not_b1_m,
      al_nth(int64_t{3}, cr),
      al_nth(int64_t{0}, cr),
      ext1,
      tmp_id,
      xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, true),
      true
    );
  }
}

/// Folds or lowers unsigned division and remainder by supported positive constants.
// local
[[nodiscard]] AlVal xa_air_opt_l_sr_unsigned_divrem(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext1, auto tmp_id, auto acc, auto chg, auto acc_keep, auto nchg_keep, auto d0, auto dsts, auto opstr, auto args, auto facts, auto isrc, auto attrs, auto fit61_m, auto alloc_m, auto fstore1) {
  const auto a0 = al_nth(int64_t{0}, args);
  const auto a1 = al_nth(int64_t{1}, args);
  const auto ca = xa_air_opt_l_op_const_i64(a0, ci64_m);
  const auto cb = xa_air_opt_l_op_const_i64(a1, ci64_m);
  const auto d = al_if(al_is_null(cb), [&]() { return nullptr; }, [&]() { return al_tail(cb); });
  const auto d_ok = ((!al_is_null(d)) &&
    al_is_int(d) &&
    (!al_is_f64(d)) &&
    (d > int64_t{0}) &&
    (d < al_big_int("18446744073709551616")));
  const auto is_rem = al_equal(opstr, "l.urem");
  if (!al_truthy(d_ok)) {
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      tag0_m,
      ci64_m,
      cb1_m,
      not_b1_m,
      def_m,
      subst,
      ext1,
      tmp_id,
      acc_keep,
      nchg_keep
    );
  } else if ((!al_is_null(ca)) &&
    al_is_int(al_tail(ca)) &&
    (!al_is_f64(al_tail(ca))) &&
    (xa_air_opt_u64_wrap(al_tail(ca)) >= int64_t{0}) &&
    (xa_air_opt_u64_wrap(al_tail(ca)) < al_big_int("18446744073709551616"))) {
    const auto ua = xa_air_opt_u64_wrap(al_tail(ca));
    const auto urv = al_if(al_truthy(is_rem), [&]() { return al_mod(ua, d); }, [&]() { return al_div(ua, d); });
    const auto rv = xa_air_opt_i64_wrap(urv);
    const auto nins = xa_air_mk_inst(
      dsts,
      "l.add",
      al_list(al_list(al_sym("imm-i"), rv), al_list(al_sym("imm-i"), int64_t{0})),
      facts,
      isrc,
      attrs
    );
    const auto nsubst = al_put(subst, d0, al_list(al_sym("imm-i"), rv));
    const auto nci64 = al_put(ci64_m, d0, rv);
    const auto ntag0 = al_if((al_mod(rv, int64_t{8}) == int64_t{0}), [&]() { return al_put(tag0_m, d0, true); }, [&]() { return tag0_m; });
    const auto nfit = al_if(al_truthy(xa_air_l_fixnum_fits(rv)), [&]() { return al_put(fit61_m, d0, true); }, [&]() { return fit61_m; });
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      ntag0,
      nci64,
      cb1_m,
      not_b1_m,
      def_m,
      nsubst,
      al_list(nfit, alloc_m, fstore1),
      tmp_id,
      xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true),
      true
    );
  } else if (d == int64_t{1}) {
    if (al_truthy(is_rem)) {
      const auto nins = xa_air_mk_inst(
        dsts,
        "l.add",
        al_list(al_list(al_sym("imm-i"), int64_t{0}), al_list(al_sym("imm-i"), int64_t{0})),
        facts,
        isrc,
        attrs
      );
      const auto nsubst = al_put(subst, d0, al_list(al_sym("imm-i"), int64_t{0}));
      const auto nci64 = al_put(ci64_m, d0, int64_t{0});
      const auto ntag0 = al_put(tag0_m, d0, true);
      const auto nfit = al_put(fit61_m, d0, true);
      return xa_air_opt_l_sr_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        valtbl,
        blocks,
        ntag0,
        nci64,
        cb1_m,
        not_b1_m,
        def_m,
        nsubst,
        al_list(nfit, alloc_m, fstore1),
        tmp_id,
        xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true),
        true
      );
    } else {
      const auto nins = xa_air_mk_inst(
        dsts,
        "l.add",
        al_list(a0, al_list(al_sym("imm-i"), int64_t{0})),
        facts,
        isrc,
        attrs
      );
      const auto cr = xa_air_opt_l_copy_to_op(d0, a0, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
      return xa_air_opt_l_sr_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        valtbl,
        blocks,
        al_nth(int64_t{1}, cr),
        al_nth(int64_t{2}, cr),
        cb1_m,
        not_b1_m,
        al_nth(int64_t{3}, cr),
        al_nth(int64_t{0}, cr),
        al_list(al_nth(int64_t{4}, cr), alloc_m, fstore1),
        tmp_id,
        xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true),
        true
      );
    }
  } else {
    const auto acc0 = al_if(al_truthy(chg), [&]() { return acc; }, [&]() { return xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr); });
    const auto sr = xa_air_opt_l_emit_udivrem_sr(
      is_rem,
      dsts,
      a0,
      d,
      facts,
      isrc,
      attrs,
      valtbl,
      tmp_id,
      acc0
    );
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      tag0_m,
      ci64_m,
      cb1_m,
      not_b1_m,
      def_m,
      subst,
      ext1,
      al_tail(sr),
      al_head(sr),
      true
    );
  }
}

/// Folds or lowers signed division and remainder by supported positive constants.
// local
[[nodiscard]] AlVal xa_air_opt_l_sr_signed_divrem(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext1, auto tmp_id, auto acc, auto chg, auto acc_keep, auto nchg_keep, auto d0, auto dsts, auto opstr, auto args, auto facts, auto isrc, auto attrs, auto fit61_m, auto alloc_m, auto fstore1) {
  const auto a0 = al_nth(int64_t{0}, args);
  const auto a1 = al_nth(int64_t{1}, args);
  const auto ca = xa_air_opt_l_op_const_i64(a0, ci64_m);
  const auto cb = xa_air_opt_l_op_const_i64(a1, ci64_m);
  const auto d = al_if(al_is_null(cb), [&]() { return nullptr; }, [&]() { return xa_air_opt_i64_wrap(al_tail(cb)); });
  const auto d_ok = ((!al_is_null(d)) &&
    al_is_int(d) &&
    (!al_is_f64(d)) &&
    (d > int64_t{0}) &&
    (d < al_big_int("9223372036854775808")));
  const auto is_rem = al_equal(opstr, "l.srem");
  if (!al_truthy(d_ok)) {
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      tag0_m,
      ci64_m,
      cb1_m,
      not_b1_m,
      def_m,
      subst,
      ext1,
      tmp_id,
      acc_keep,
      nchg_keep
    );
  } else if ((!al_is_null(ca)) && al_is_int(al_tail(ca)) && (!al_is_f64(al_tail(ca)))) {
    const auto sa = xa_air_opt_i64_wrap(al_tail(ca));
    const auto rv = al_if(al_truthy(is_rem), [&]() { return xa_air_opt_trunc_srem(sa, d); }, [&]() { return xa_air_opt_trunc_sdiv(sa, d); });
    const auto nins = xa_air_mk_inst(
      dsts,
      "l.add",
      al_list(al_list(al_sym("imm-i"), rv), al_list(al_sym("imm-i"), int64_t{0})),
      facts,
      isrc,
      attrs
    );
    const auto nsubst = al_put(subst, d0, al_list(al_sym("imm-i"), rv));
    const auto nci64 = al_put(ci64_m, d0, rv);
    const auto ntag0 = al_if((al_mod(rv, int64_t{8}) == int64_t{0}), [&]() { return al_put(tag0_m, d0, true); }, [&]() { return tag0_m; });
    const auto nfit = al_if(al_truthy(xa_air_l_fixnum_fits(rv)), [&]() { return al_put(fit61_m, d0, true); }, [&]() { return fit61_m; });
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      ntag0,
      nci64,
      cb1_m,
      not_b1_m,
      def_m,
      nsubst,
      al_list(nfit, alloc_m, fstore1),
      tmp_id,
      xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true),
      true
    );
  } else if (d == int64_t{1}) {
    if (al_truthy(is_rem)) {
      const auto nins = xa_air_mk_inst(
        dsts,
        "l.add",
        al_list(al_list(al_sym("imm-i"), int64_t{0}), al_list(al_sym("imm-i"), int64_t{0})),
        facts,
        isrc,
        attrs
      );
      const auto nsubst = al_put(subst, d0, al_list(al_sym("imm-i"), int64_t{0}));
      const auto nci64 = al_put(ci64_m, d0, int64_t{0});
      const auto ntag0 = al_put(tag0_m, d0, true);
      const auto nfit = al_put(fit61_m, d0, true);
      return xa_air_opt_l_sr_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        valtbl,
        blocks,
        ntag0,
        nci64,
        cb1_m,
        not_b1_m,
        def_m,
        nsubst,
        al_list(nfit, alloc_m, fstore1),
        tmp_id,
        xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true),
        true
      );
    } else {
      const auto nins = xa_air_mk_inst(
        dsts,
        "l.add",
        al_list(a0, al_list(al_sym("imm-i"), int64_t{0})),
        facts,
        isrc,
        attrs
      );
      const auto cr = xa_air_opt_l_copy_to_op(d0, a0, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
      return xa_air_opt_l_sr_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        valtbl,
        blocks,
        al_nth(int64_t{1}, cr),
        al_nth(int64_t{2}, cr),
        cb1_m,
        not_b1_m,
        al_nth(int64_t{3}, cr),
        al_nth(int64_t{0}, cr),
        al_list(al_nth(int64_t{4}, cr), alloc_m, fstore1),
        tmp_id,
        xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true),
        true
      );
    }
  } else {
    const auto acc0 = al_if(al_truthy(chg), [&]() { return acc; }, [&]() { return xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr); });
    const auto sr = xa_air_opt_l_emit_sdivrem_sr(
      is_rem,
      dsts,
      a0,
      d,
      facts,
      isrc,
      attrs,
      valtbl,
      tmp_id,
      acc0
    );
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      tag0_m,
      ci64_m,
      cb1_m,
      not_b1_m,
      def_m,
      subst,
      ext1,
      al_tail(sr),
      al_head(sr),
      true
    );
  }
}

/// Tracks tag0, defining operations, and fit61 on binops left unchanged.
// local
[[nodiscard]] AlVal xa_air_opt_l_sr_binop_facts(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext1, auto tmp_id, auto acc_keep, auto nchg_keep, auto d0, auto opstr, auto fit61_m, auto alloc_m, auto fstore1, auto a0, auto a1, auto ca, auto cb) {
  const auto is_t0 = [&]() -> AlVal {
    if (al_equal(opstr, "l.shl")) {
      return al_or(
        al_and(
          (!al_is_null(cb)),
          [&]() -> AlVal {
            return al_and(
              xa_air_l_fixnum_fits(al_tail(cb)),
              [&]() -> AlVal {
                return ((al_tail(cb) & int64_t{63}) >= int64_t{3});
              }
            );
          }
        ),
        [&]() -> AlVal {
          return xa_air_opt_l_op_tag0_p(a0, tag0_m);
        }
      );
    } else if (al_equal(opstr, "l.mul") || al_equal(opstr, "l.and")) {
      return al_or(
        xa_air_opt_l_op_tag0_p(a0, tag0_m),
        [&]() -> AlVal {
          return al_or(
            xa_air_opt_l_op_tag0_p(a1, tag0_m),
            [&]() -> AlVal {
              return (((!al_is_null(ca)) && (al_mod(al_tail(ca), int64_t{8}) == int64_t{0})) ||
                ((!al_is_null(cb)) && (al_mod(al_tail(cb), int64_t{8}) == int64_t{0})));
            }
          );
        }
      );
    } else if (al_equal(opstr, "l.add") ||
      al_equal(opstr, "l.sub") ||
      al_equal(opstr, "l.or") ||
      al_equal(opstr, "l.xor")) {
      return al_and(
        xa_air_opt_l_op_tag0_p(a0, tag0_m),
        [&]() -> AlVal {
          return xa_air_opt_l_op_tag0_p(a1, tag0_m);
        }
      );
    } else {
      return nullptr;
    }
  }();
  const auto ntag0 = al_if(al_truthy(is_t0), [&]() { return al_put(tag0_m, d0, true); }, [&]() { return tag0_m; });
  const auto ndef = [&]() -> AlVal {
    if (al_equal(opstr, "l.shl") &&
      (!al_is_null(cb)) &&
      al_truthy(xa_air_l_fixnum_fits(al_tail(cb)))) {
      const auto sh = (al_tail(cb) & int64_t{63});
      if (sh == int64_t{3}) {
        return al_put(al_put(def_m, d0, al_list(al_sym("shl"), a0, sh)), "!s3!", true);
      } else {
        return al_put(def_m, d0, al_list(al_sym("shl"), a0, sh));
      }
    } else if (al_equal(opstr, "l.add") &&
      al_eq(xa_air_v_op_tag(a0), al_sym("var")) &&
      (!al_is_null(cb)) &&
      al_is_int(al_tail(cb)) &&
      (!al_is_f64(al_tail(cb))) &&
      al_equal(al_str(xa_air_v_op_type(a0, valtbl)), "i64")) {
      return al_put(def_m, d0, al_list(al_sym("add-imm"), a0, al_tail(cb)));
    } else if (al_equal(opstr, "l.add") &&
      al_eq(xa_air_v_op_tag(a1), al_sym("var")) &&
      (!al_is_null(ca)) &&
      al_is_int(al_tail(ca)) &&
      (!al_is_f64(al_tail(ca))) &&
      al_equal(al_str(xa_air_v_op_type(a1, valtbl)), "i64")) {
      return al_put(def_m, d0, al_list(al_sym("add-imm"), a1, al_tail(ca)));
    } else if (al_equal(opstr, "l.sub") &&
      al_eq(xa_air_v_op_tag(a0), al_sym("var")) &&
      (!al_is_null(cb)) &&
      al_is_int(al_tail(cb)) &&
      (!al_is_f64(al_tail(cb))) &&
      al_equal(al_str(xa_air_v_op_type(a0, valtbl)), "i64")) {
      return al_put(def_m, d0, al_list(al_sym("add-imm"), a0, (int64_t{0} - al_tail(cb))));
    } else {
      return xa_air_opt_l_sr_record_bit_def(def_m, d0, opstr, a0, a1, ca, cb, valtbl);
    }
  }();
  const auto is_f61 = [&]() -> AlVal {
    if (al_equal(opstr, "l.sar")) {
      return al_and(
        (!al_is_null(cb)),
        [&]() -> AlVal {
          return al_and(
            xa_air_l_fixnum_fits(al_tail(cb)),
            [&]() -> AlVal {
              return ((al_tail(cb) & int64_t{63}) >= int64_t{3});
            }
          );
        }
      );
    } else if (al_equal(opstr, "l.shr")) {
      return al_and(
        (!al_is_null(cb)),
        [&]() -> AlVal {
          return al_and(
            xa_air_l_fixnum_fits(al_tail(cb)),
            [&]() -> AlVal {
              return ((al_tail(cb) & int64_t{63}) >= int64_t{4});
            }
          );
        }
      );
    } else if (al_equal(opstr, "l.and")) {
      return al_or(
        ((!al_is_null(ca)) &&
          (al_tail(ca) >= int64_t{0}) &&
          (al_tail(ca) <= int64_t{1152921504606846975LL})),
        [&]() -> AlVal {
          return al_or(
            ((!al_is_null(cb)) &&
              (al_tail(cb) >= int64_t{0}) &&
              (al_tail(cb) <= int64_t{1152921504606846975LL})),
            [&]() -> AlVal {
              return al_and(
                xa_air_opt_l_op_fit61_p(a0, fit61_m, valtbl),
                [&]() -> AlVal {
                  return xa_air_opt_l_op_fit61_p(a1, fit61_m, valtbl);
                }
              );
            }
          );
        }
      );
    } else if (al_equal(opstr, "l.or") || al_equal(opstr, "l.xor")) {
      return al_and(
        xa_air_opt_l_op_fit61_p(a0, fit61_m, valtbl),
        [&]() -> AlVal {
          return xa_air_opt_l_op_fit61_p(a1, fit61_m, valtbl);
        }
      );
    } else {
      return nullptr;
    }
  }();
  const auto nfit = al_if(al_truthy(is_f61), [&]() { return al_put(fit61_m, d0, true); }, [&]() { return fit61_m; });
  const auto next = al_if(al_eq(nfit, fit61_m), [&]() { return ext1; }, [&]() { return al_list(nfit, alloc_m, fstore1); });
  return xa_air_opt_l_sr_insts(
    insts,
    al_fx_add(i, int64_t{1}),
    n,
    valtbl,
    blocks,
    ntag0,
    ci64_m,
    cb1_m,
    not_b1_m,
    ndef,
    subst,
    next,
    tmp_id,
    acc_keep,
    nchg_keep
  );
}

/// Applies tag and shift rewrites before falling back to binop fact tracking.
// local
[[nodiscard]] AlVal xa_air_opt_l_sr_binop_bits(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext1, auto tmp_id, auto acc, auto chg, auto acc_keep, auto nchg_keep, auto d0, auto dsts, auto opstr, auto facts, auto isrc, auto attrs, auto ins, auto fit61_m, auto alloc_m, auto fstore1, auto a0, auto a1, auto ca, auto cb) {
  if (al_equal(opstr, "l.and") &&
    (((!al_is_null(cb)) &&
        (al_tail(cb) == int64_t{7}) &&
        (!(al_is_null(xa_air_opt_l_match_tag_valbits(a0, def_m))))) ||
      ((!al_is_null(ca)) &&
        (al_tail(ca) == int64_t{7}) &&
        (!(al_is_null(xa_air_opt_l_match_tag_valbits(a1, def_m))))))) {
    const auto tv = al_if(((!al_is_null(cb)) && (al_tail(cb) == int64_t{7})), [&]() { return xa_air_opt_l_match_tag_valbits(a0, def_m); }, [&]() { return xa_air_opt_l_match_tag_valbits(a1, def_m); });
    const auto rv = al_tail(tv);
    const auto nins = xa_air_mk_inst(
      dsts,
      "l.add",
      al_list(al_list(al_sym("imm-i"), rv), al_list(al_sym("imm-i"), int64_t{0})),
      facts,
      isrc,
      attrs
    );
    const auto nsubst = al_put(subst, d0, al_list(al_sym("imm-i"), rv));
    const auto nci64 = al_put(ci64_m, d0, rv);
    const auto nfit = al_put(fit61_m, d0, true);
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      tag0_m,
      nci64,
      cb1_m,
      not_b1_m,
      def_m,
      nsubst,
      al_list(nfit, alloc_m, fstore1),
      tmp_id,
      xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true),
      true
    );
  } else if (al_equal(opstr, "l.and") &&
    (((!al_is_null(cb)) &&
        (al_tail(cb) >= int64_t{0}) &&
        (al_tail(cb) <= int64_t{7}) &&
        al_truthy(xa_air_opt_l_op_tag0_p(a0, tag0_m))) ||
      ((!al_is_null(ca)) &&
        (al_tail(ca) >= int64_t{0}) &&
        (al_tail(ca) <= int64_t{7}) &&
        al_truthy(xa_air_opt_l_op_tag0_p(a1, tag0_m))))) {
    const auto nins = xa_air_mk_inst(
      dsts,
      "l.add",
      al_list(al_list(al_sym("imm-i"), int64_t{0}), al_list(al_sym("imm-i"), int64_t{0})),
      facts,
      isrc,
      attrs
    );
    const auto nsubst = al_put(subst, d0, al_list(al_sym("imm-i"), int64_t{0}));
    const auto nci64 = al_put(ci64_m, d0, int64_t{0});
    const auto ntag0 = al_put(tag0_m, d0, true);
    const auto nfit = al_put(fit61_m, d0, true);
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      ntag0,
      nci64,
      cb1_m,
      not_b1_m,
      def_m,
      nsubst,
      al_list(nfit, alloc_m, fstore1),
      tmp_id,
      xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true),
      true
    );
  } else if (al_equal(opstr, "l.sar") &&
    (!al_is_null(cb)) &&
    (al_tail(cb) == int64_t{3}) &&
    al_eq(xa_air_v_op_tag(a0), al_sym("var")) &&
    al_truthy([&]() -> AlVal {
      const auto da0 = al_get(def_m, xa_air_v_op_arg1(a0));
      return al_and(
        (!al_is_null(da0)),
        [&]() -> AlVal {
          return al_and(
            al_eq(al_head(da0), al_sym("shl")),
            [&]() -> AlVal {
              return al_and(
                (al_nth(int64_t{2}, da0) == int64_t{3}),
                [&]() -> AlVal {
                  return xa_air_opt_l_op_fit61_p(al_nth(int64_t{1}, da0), fit61_m, valtbl);
                }
              );
            }
          );
        }
      );
    }())) {
    const auto x_op = al_nth(int64_t{1}, al_get(def_m, xa_air_v_op_arg1(a0)));
    const auto cr = xa_air_opt_l_copy_to_op(d0, x_op, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      al_nth(int64_t{1}, cr),
      al_nth(int64_t{2}, cr),
      cb1_m,
      not_b1_m,
      al_nth(int64_t{3}, cr),
      al_nth(int64_t{0}, cr),
      al_list(al_nth(int64_t{4}, cr), alloc_m, fstore1),
      tmp_id,
      xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, true),
      true
    );
  } else if (al_equal(opstr, "l.mul") &&
    (((!al_is_null(cb)) && (xa_air_opt_pow2_exp(al_tail(cb)) >= int64_t{1})) ||
      ((!al_is_null(ca)) && (xa_air_opt_pow2_exp(al_tail(ca)) >= int64_t{1})))) {
    const auto right_p = ((!al_is_null(cb)) && (xa_air_opt_pow2_exp(al_tail(cb)) >= int64_t{1}));
    const auto x_op = al_if(al_truthy(right_p), [&]() { return a0; }, [&]() { return a1; });
    const auto k = xa_air_opt_pow2_exp(al_if(al_truthy(right_p), [&]() { return al_tail(cb); }, [&]() { return al_tail(ca); }));
    const auto nins = xa_air_mk_inst(
      dsts,
      "l.shl",
      al_list(x_op, al_list(al_sym("imm-i"), k)),
      facts,
      isrc,
      attrs
    );
    const auto is_t0 = al_or((k >= int64_t{3}), [&]() -> AlVal { return xa_air_opt_l_op_tag0_p(x_op, tag0_m); });
    const auto ntag0 = al_if(al_truthy(is_t0), [&]() { return al_put(tag0_m, d0, true); }, [&]() { return tag0_m; });
    const auto ndef = al_put(def_m, d0, al_list(al_sym("shl"), x_op, k));
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      ntag0,
      ci64_m,
      cb1_m,
      not_b1_m,
      ndef,
      subst,
      ext1,
      tmp_id,
      xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true),
      true
    );
  } else if (!(al_is_null(xa_air_opt_l_match_mul_k(opstr, a0, a1, ca, cb, def_m, tag0_m)))) {
    return xa_air_opt_l_sr_mul_k(
      insts,
      i,
      n,
      valtbl,
      blocks,
      tag0_m,
      ci64_m,
      cb1_m,
      not_b1_m,
      def_m,
      subst,
      ext1,
      tmp_id,
      acc,
      chg,
      d0,
      dsts,
      facts,
      isrc,
      attrs,
      xa_air_opt_l_match_mul_k(opstr, a0, a1, ca, cb, def_m, tag0_m)
    );
  } else if (!(al_is_null(xa_air_opt_l_match_bit_reassoc(opstr, a0, a1, ca, cb, def_m, tag0_m)))) {
    const auto br = xa_air_opt_l_match_bit_reassoc(opstr, a0, a1, ca, cb, def_m, tag0_m);
    const auto bk = al_head(br);
    const auto bx = al_nth(int64_t{1}, br);
    const auto bv = al_nth(int64_t{2}, br);
    if (al_eq(bk, al_sym("const"))) {
      const auto nins = xa_air_mk_inst(
        dsts,
        "l.add",
        al_list(al_list(al_sym("imm-i"), bv), al_list(al_sym("imm-i"), int64_t{0})),
        facts,
        isrc,
        attrs
      );
      return xa_air_opt_l_sr_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        valtbl,
        blocks,
        al_if((al_mod(bv, int64_t{8}) == int64_t{0}), [&]() { return al_put(tag0_m, d0, true); }, [&]() { return tag0_m; }),
        al_put(ci64_m, d0, bv),
        cb1_m,
        not_b1_m,
        def_m,
        al_put(subst, d0, al_list(al_sym("imm-i"), bv)),
        al_list(
          al_if(al_truthy(xa_air_l_fixnum_fits(bv)), [&]() { return al_put(fit61_m, d0, true); }, [&]() { return fit61_m; }),
          alloc_m,
          fstore1
        ),
        tmp_id,
        xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true),
        true
      );
    } else if (al_eq(bk, al_sym("copy"))) {
      const auto cr = xa_air_opt_l_copy_to_op(d0, bx, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
      return xa_air_opt_l_sr_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        valtbl,
        blocks,
        al_nth(int64_t{1}, cr),
        al_nth(int64_t{2}, cr),
        cb1_m,
        not_b1_m,
        al_nth(int64_t{3}, cr),
        al_nth(int64_t{0}, cr),
        al_list(al_nth(int64_t{4}, cr), alloc_m, fstore1),
        tmp_id,
        xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, true),
        true
      );
    } else {
      const auto nins = xa_air_mk_inst(
        dsts,
        opstr,
        al_list(bx, al_list(al_sym("imm-i"), bv)),
        facts,
        isrc,
        attrs
      );
      const auto ndef = xa_air_opt_l_sr_record_bit_def(
        def_m,
        d0,
        opstr,
        bx,
        al_list(al_sym("imm-i"), bv),
        nullptr,
        al_cons(true, bv),
        valtbl
      );
      const auto nt0 = [&]() -> AlVal {
        if ((al_equal(opstr, "l.shl") && (bv >= int64_t{3})) ||
          (al_equal(opstr, "l.and") && (al_mod(bv, int64_t{8}) == int64_t{0}))) {
          return al_put(tag0_m, d0, true);
        } else {
          return tag0_m;
        }
      }();
      return xa_air_opt_l_sr_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        valtbl,
        blocks,
        nt0,
        ci64_m,
        cb1_m,
        not_b1_m,
        ndef,
        subst,
        ext1,
        tmp_id,
        xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true),
        true
      );
    }
  } else if (!(al_is_null(xa_air_opt_l_match_ctz_bit(opstr, a0, a1, def_m, valtbl)))) {
    const auto cm = xa_air_opt_l_match_ctz_bit(opstr, a0, a1, def_m, valtbl);
    const auto w_op = al_tail(cm);
    const auto tr = xa_air_opt_fresh_var("_sr_bt_", tmp_id, valtbl);
    const auto tv = al_head(tr);
    const auto i1 = xa_air_mk_inst(
      al_list(al_list(tv, "i64")),
      (al_eq(al_head(cm), al_sym("set-low0")) ? "l.add" : "l.sub"),
      al_list(w_op, al_list(al_sym("imm-i"), int64_t{1})),
      nullptr,
      isrc,
      nullptr
    );
    const auto i2 = xa_air_mk_inst(
      dsts,
      opstr,
      al_list(w_op, al_list(al_sym("var"), tv)),
      facts,
      isrc,
      attrs
    );
    const auto acc0 = al_if(al_truthy(chg), [&]() { return acc; }, [&]() { return xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr); });
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      tag0_m,
      ci64_m,
      cb1_m,
      not_b1_m,
      def_m,
      subst,
      ext1,
      al_tail(tr),
      al_cons(i2, al_cons(i1, acc0)),
      true
    );
  } else {
    return xa_air_opt_l_sr_binop_facts(
      insts,
      i,
      n,
      valtbl,
      blocks,
      tag0_m,
      ci64_m,
      cb1_m,
      not_b1_m,
      def_m,
      subst,
      ext1,
      tmp_id,
      acc_keep,
      nchg_keep,
      d0,
      opstr,
      fit61_m,
      alloc_m,
      fstore1,
      a0,
      a1,
      ca,
      cb
    );
  }
}

/// Folds raw integer binops and applies algebraic identities and reassociation first.
// local
[[nodiscard]] AlVal xa_air_opt_l_sr_binop(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext1, auto tmp_id, auto acc, auto chg, auto acc_keep, auto nchg_keep, auto d0, auto dsts, auto opstr, auto args, auto facts, auto isrc, auto attrs, auto ins, auto fit61_m, auto alloc_m, auto fstore1) {
  const auto a0 = al_nth(int64_t{0}, args);
  const auto a1 = al_nth(int64_t{1}, args);
  const auto ca = xa_air_opt_l_op_const_i64(a0, ci64_m);
  const auto cb = xa_air_opt_l_op_const_i64(a1, ci64_m);
  const auto cfold = al_if(((!al_is_null(ca)) && (!al_is_null(cb))), [&]() { return xa_air_opt_l_eval_bin(opstr, al_tail(ca), al_tail(cb)); }, [&]() { return nullptr; });
  const auto add_re = al_if((al_is_null(cfold) && (al_equal(opstr, "l.add") || al_equal(opstr, "l.sub"))), [&]() { return xa_air_opt_l_match_add_imm(opstr, a0, a1, ca, cb, def_m); }, [&]() { return nullptr; });
  if (!al_is_null(cfold)) {
    const auto rv = al_tail(cfold);
    const auto nins = xa_air_mk_inst(
      dsts,
      "l.add",
      al_list(al_list(al_sym("imm-i"), rv), al_list(al_sym("imm-i"), int64_t{0})),
      facts,
      isrc,
      attrs
    );
    const auto nsubst = al_put(subst, d0, al_list(al_sym("imm-i"), rv));
    const auto nci64 = al_put(ci64_m, d0, rv);
    const auto ntag0 = al_if((al_mod(rv, int64_t{8}) == int64_t{0}), [&]() { return al_put(tag0_m, d0, true); }, [&]() { return tag0_m; });
    const auto nfit = al_if(al_truthy(xa_air_l_fixnum_fits(rv)), [&]() { return al_put(fit61_m, d0, true); }, [&]() { return fit61_m; });
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      ntag0,
      nci64,
      cb1_m,
      not_b1_m,
      def_m,
      nsubst,
      al_list(nfit, alloc_m, fstore1),
      tmp_id,
      xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true),
      true
    );
  } else if ((al_equal(opstr, "l.mul") &&
      (((!al_is_null(ca)) && (al_tail(ca) == int64_t{0})) ||
        ((!al_is_null(cb)) && (al_tail(cb) == int64_t{0})))) ||
    (al_equal(opstr, "l.and") &&
      (((!al_is_null(ca)) && (al_tail(ca) == int64_t{0})) ||
        ((!al_is_null(cb)) && (al_tail(cb) == int64_t{0})))) ||
    ((al_equal(opstr, "l.sub") || al_equal(opstr, "l.xor")) &&
      al_eq(xa_air_v_op_tag(a0), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(a1), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(a0), xa_air_v_op_arg1(a1)))) {
    const auto nins = xa_air_mk_inst(
      dsts,
      "l.add",
      al_list(al_list(al_sym("imm-i"), int64_t{0}), al_list(al_sym("imm-i"), int64_t{0})),
      facts,
      isrc,
      attrs
    );
    const auto nsubst = al_put(subst, d0, al_list(al_sym("imm-i"), int64_t{0}));
    const auto nci64 = al_put(ci64_m, d0, int64_t{0});
    const auto ntag0 = al_put(tag0_m, d0, true);
    const auto nfit = al_put(fit61_m, d0, true);
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      ntag0,
      nci64,
      cb1_m,
      not_b1_m,
      def_m,
      nsubst,
      al_list(nfit, alloc_m, fstore1),
      tmp_id,
      xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true),
      true
    );
  } else if (((al_equal(opstr, "l.add") ||
        al_equal(opstr, "l.sub") ||
        al_equal(opstr, "l.or") ||
        al_equal(opstr, "l.xor")) &&
      (!al_is_null(cb)) &&
      (al_tail(cb) == int64_t{0})) ||
    ((al_equal(opstr, "l.shl") || al_equal(opstr, "l.sar") || al_equal(opstr, "l.shr")) &&
      (!al_is_null(cb)) &&
      al_truthy(xa_air_l_fixnum_fits(al_tail(cb))) &&
      ((al_tail(cb) & int64_t{63}) == int64_t{0})) ||
    (al_equal(opstr, "l.mul") && (!al_is_null(cb)) && (al_tail(cb) == int64_t{1})) ||
    (al_equal(opstr, "l.and") && (!al_is_null(cb)) && (al_tail(cb) == int64_t{-1})) ||
    ((al_equal(opstr, "l.and") || al_equal(opstr, "l.or")) &&
      al_eq(xa_air_v_op_tag(a0), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(a1), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(a0), xa_air_v_op_arg1(a1)))) {
    const auto cr = xa_air_opt_l_copy_to_op(d0, a0, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      al_nth(int64_t{1}, cr),
      al_nth(int64_t{2}, cr),
      cb1_m,
      not_b1_m,
      al_nth(int64_t{3}, cr),
      al_nth(int64_t{0}, cr),
      al_list(al_nth(int64_t{4}, cr), alloc_m, fstore1),
      tmp_id,
      xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, true),
      true
    );
  } else if (((al_equal(opstr, "l.add") || al_equal(opstr, "l.or") || al_equal(opstr, "l.xor")) &&
      (!al_is_null(ca)) &&
      (al_tail(ca) == int64_t{0})) ||
    (al_equal(opstr, "l.mul") && (!al_is_null(ca)) && (al_tail(ca) == int64_t{1})) ||
    (al_equal(opstr, "l.and") && (!al_is_null(ca)) && (al_tail(ca) == int64_t{-1}))) {
    const auto cr = xa_air_opt_l_copy_to_op(d0, a1, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      al_nth(int64_t{1}, cr),
      al_nth(int64_t{2}, cr),
      cb1_m,
      not_b1_m,
      al_nth(int64_t{3}, cr),
      al_nth(int64_t{0}, cr),
      al_list(al_nth(int64_t{4}, cr), alloc_m, fstore1),
      tmp_id,
      xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, true),
      true
    );
  } else if (!al_is_null(add_re)) {
    const auto x_op = al_nth(int64_t{0}, add_re);
    const auto comb = al_nth(int64_t{1}, add_re);
    if (comb == int64_t{0}) {
      const auto cr = xa_air_opt_l_copy_to_op(d0, x_op, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
      return xa_air_opt_l_sr_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        valtbl,
        blocks,
        al_nth(int64_t{1}, cr),
        al_nth(int64_t{2}, cr),
        cb1_m,
        not_b1_m,
        al_nth(int64_t{3}, cr),
        al_nth(int64_t{0}, cr),
        al_list(al_nth(int64_t{4}, cr), alloc_m, fstore1),
        tmp_id,
        xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, true),
        true
      );
    } else {
      const auto use_sub = ((comb < int64_t{0}) && (comb >= int64_t{-2147483647}));
      const auto nins = [&]() -> AlVal {
        if (al_truthy(use_sub)) {
          return xa_air_mk_inst(
            dsts,
            "l.sub",
            al_list(x_op, al_list(al_sym("imm-i"), (int64_t{0} - comb))),
            facts,
            isrc,
            attrs
          );
        } else {
          return xa_air_mk_inst(
            dsts,
            "l.add",
            al_list(x_op, al_list(al_sym("imm-i"), comb)),
            facts,
            isrc,
            attrs
          );
        }
      }();
      const auto is_t0 = al_and(
        xa_air_opt_l_op_tag0_p(x_op, tag0_m),
        [&]() -> AlVal {
          return (al_mod(comb, int64_t{8}) == int64_t{0});
        }
      );
      const auto ntag0 = al_if(al_truthy(is_t0), [&]() { return al_put(tag0_m, d0, true); }, [&]() { return tag0_m; });
      const auto ndef = al_put(def_m, d0, al_list(al_sym("add-imm"), x_op, comb));
      return xa_air_opt_l_sr_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        valtbl,
        blocks,
        ntag0,
        ci64_m,
        cb1_m,
        not_b1_m,
        ndef,
        subst,
        ext1,
        tmp_id,
        xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true),
        true
      );
    }
  } else {
    return xa_air_opt_l_sr_binop_bits(
      insts,
      i,
      n,
      valtbl,
      blocks,
      tag0_m,
      ci64_m,
      cb1_m,
      not_b1_m,
      def_m,
      subst,
      ext1,
      tmp_id,
      acc,
      chg,
      acc_keep,
      nchg_keep,
      d0,
      dsts,
      opstr,
      facts,
      isrc,
      attrs,
      ins,
      fit61_m,
      alloc_m,
      fstore1,
      a0,
      a1,
      ca,
      cb
    );
  }
}

/// Folds integer comparisons and tracks direct or negated b1 equivalents.
// local
[[nodiscard]] AlVal xa_air_opt_l_sr_compare(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext1, auto tmp_id, auto acc, auto chg, auto acc_keep, auto nchg_keep, auto d0, auto dsts, auto opstr, auto args, auto isrc, auto attrs, auto ins, auto fit61_m) {
  const auto a0 = al_nth(int64_t{0}, args);
  const auto a1 = al_nth(int64_t{1}, args);
  const auto ca = xa_air_opt_l_op_const_i64(a0, ci64_m);
  const auto cb = xa_air_opt_l_op_const_i64(a1, ci64_m);
  const auto res = [&]() -> AlVal {
    if (al_eq(xa_air_v_op_tag(a0), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(a1), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(a0), xa_air_v_op_arg1(a1))) {
      return xa_air_opt_l_same_cmp_truth(opstr);
    } else if ((!al_is_null(ca)) &&
      (!al_is_null(cb)) &&
      al_truthy(xa_air_l_fixnum_fits(al_tail(ca))) &&
      al_truthy(xa_air_l_fixnum_fits(al_tail(cb)))) {
      return xa_air_opt_l_eval_cmp(opstr, al_tail(ca), al_tail(cb));
    } else {
      return nullptr;
    }
  }();
  if (!al_is_null(res)) {
    const auto truth = al_tail(res);
    const auto nins = xa_air_opt_l_b1_fold_inst(dsts, isrc, attrs, truth);
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      tag0_m,
      ci64_m,
      al_put(cb1_m, d0, (al_truthy(truth) ? al_sym("true") : al_sym("false"))),
      not_b1_m,
      def_m,
      subst,
      ext1,
      tmp_id,
      xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true),
      true
    );
  } else {
    const auto zb = xa_air_opt_l_match_zext_b1(opstr, a0, a1, ca, cb, def_m);
    const auto eq7v = al_if(al_is_null(zb), [&]() { return xa_air_opt_match_eq7_var(opstr, args); }, [&]() { return nullptr; });
    const auto vb = al_if(al_is_null(eq7v), [&]() { return nullptr; }, [&]() { return al_get(def_m, eq7v); });
    const auto sel_op = [&]() -> AlVal {
      if ((!al_is_null(vb)) &&
        al_eq(al_head(vb), al_sym("val-bits")) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, vb)), al_sym("var"))) {
        return al_get(def_m, xa_air_v_op_arg1(al_nth(int64_t{1}, vb)));
      } else {
        return nullptr;
      }
    }();
    const auto shl3_r = [&]() -> AlVal {
      if (al_is_null(zb) &&
        al_is_null(sel_op) &&
        (al_len(opstr) == int64_t{4}) &&
        al_has(def_m, "!s3!")) {
        return xa_air_opt_l_sr_cmp_shl3(opstr, a0, a1, ca, cb, attrs, def_m, fit61_m, valtbl, blocks);
      } else {
        return nullptr;
      }
    }();
    const auto def_m1 = al_if(al_is_pair(shl3_r), [&]() { return al_head(shl3_r); }, [&]() { return def_m; });
    const auto shl3 = al_if(al_is_pair(shl3_r), [&]() { return al_tail(shl3_r); }, [&]() { return nullptr; });
    if (al_is_pair(zb) && al_truthy(al_tail(zb))) {
      return xa_air_opt_l_sr_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        valtbl,
        blocks,
        tag0_m,
        ci64_m,
        cb1_m,
        not_b1_m,
        def_m,
        al_put(subst, d0, al_head(zb)),
        ext1,
        tmp_id,
        xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, true),
        true
      );
    } else if (al_is_pair(zb)) {
      return xa_air_opt_l_sr_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        valtbl,
        blocks,
        tag0_m,
        ci64_m,
        cb1_m,
        al_put(not_b1_m, d0, al_head(zb)),
        def_m,
        subst,
        ext1,
        tmp_id,
        acc_keep,
        nchg_keep
      );
    } else if ((!al_is_null(sel_op)) &&
      al_eq(al_head(sel_op), al_sym("select-bool")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, sel_op)), al_sym("var"))) {
      const auto flag_op = al_nth(int64_t{1}, sel_op);
      const auto t_is_nil = al_nth(int64_t{2}, sel_op);
      const auto is_eq = al_equal(opstr, "l.eq");
      if (al_eq(is_eq, t_is_nil)) {
        const auto cr = xa_air_opt_l_copy_to_op(
          d0,
          flag_op,
          "b1",
          valtbl,
          tag0_m,
          ci64_m,
          def_m,
          fit61_m,
          subst
        );
        return xa_air_opt_l_sr_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          valtbl,
          blocks,
          al_nth(int64_t{1}, cr),
          al_nth(int64_t{2}, cr),
          cb1_m,
          not_b1_m,
          al_nth(int64_t{3}, cr),
          al_nth(int64_t{0}, cr),
          ext1,
          tmp_id,
          xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, true),
          true
        );
      } else {
        return xa_air_opt_l_sr_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          valtbl,
          blocks,
          tag0_m,
          ci64_m,
          cb1_m,
          al_put(not_b1_m, d0, flag_op),
          def_m,
          subst,
          ext1,
          tmp_id,
          acc_keep,
          nchg_keep
        );
      }
    } else if (al_is_pair(shl3) && al_eq(al_head(shl3), al_sym("const"))) {
      return xa_air_opt_l_sr_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        valtbl,
        blocks,
        tag0_m,
        ci64_m,
        al_put(cb1_m, d0, (al_truthy(al_tail(shl3)) ? al_sym("true") : al_sym("false"))),
        not_b1_m,
        def_m1,
        subst,
        ext1,
        tmp_id,
        xa_air_opt_l_sr_acc(
          insts,
          i,
          xa_air_opt_l_b1_fold_inst(dsts, isrc, nullptr, al_tail(shl3)),
          acc,
          chg,
          true
        ),
        true
      );
    } else if (al_is_pair(shl3) && al_eq(al_head(shl3), al_sym("cmp"))) {
      return xa_air_opt_l_sr_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        valtbl,
        blocks,
        tag0_m,
        ci64_m,
        cb1_m,
        not_b1_m,
        def_m1,
        subst,
        ext1,
        tmp_id,
        xa_air_opt_l_sr_acc(
          insts,
          i,
          xa_air_mk_inst(
            dsts,
            al_nth(int64_t{1}, shl3),
            al_list(al_nth(int64_t{2}, shl3), al_nth(int64_t{3}, shl3)),
            nullptr,
            isrc,
            nullptr
          ),
          acc,
          chg,
          true
        ),
        true
      );
    } else {
      return xa_air_opt_l_sr_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        valtbl,
        blocks,
        tag0_m,
        ci64_m,
        cb1_m,
        not_b1_m,
        def_m1,
        subst,
        ext1,
        tmp_id,
        acc_keep,
        nchg_keep
      );
    }
  }
}

/// Eliminates constant selects or records boolean and fit61 facts about their arms.
// local
[[nodiscard]] AlVal xa_air_opt_l_sr_select(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext1, auto tmp_id, auto acc, auto chg, auto acc_keep, auto nchg_keep, auto d0, auto dsts, auto args, auto ins, auto fit61_m, auto alloc_m, auto fstore1) {
  const auto c_op = al_nth(int64_t{0}, args);
  const auto cv = al_if(al_eq(xa_air_v_op_tag(c_op), al_sym("var")), [&]() { return al_get(cb1_m, xa_air_v_op_arg1(c_op)); }, [&]() { return nullptr; });
  if (!al_is_null(cv)) {
    const auto arm = al_if(al_eq(cv, al_sym("true")), [&]() { return al_nth(int64_t{1}, args); }, [&]() { return al_nth(int64_t{2}, args); });
    const auto cr = xa_air_opt_l_copy_to_op(
      d0,
      arm,
      al_str(xa_air_v_dst_type(al_head(dsts))),
      valtbl,
      tag0_m,
      ci64_m,
      def_m,
      fit61_m,
      subst
    );
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      al_nth(int64_t{1}, cr),
      al_nth(int64_t{2}, cr),
      cb1_m,
      not_b1_m,
      al_nth(int64_t{3}, cr),
      al_nth(int64_t{0}, cr),
      al_list(al_nth(int64_t{4}, cr), alloc_m, fstore1),
      tmp_id,
      xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, true),
      true
    );
  } else {
    const auto tk = xa_air_opt_val_kind(al_nth(int64_t{1}, args), def_m);
    const auto fk = xa_air_opt_val_kind(al_nth(int64_t{2}, args), def_m);
    const auto ndef = al_if(((!al_is_null(tk)) && (!al_is_null(fk)) && (!(al_eq(tk, fk)))), [&]() { return al_put(def_m, d0, al_list(al_sym("select-bool"), c_op, al_eq(tk, al_sym("k-nil")))); }, [&]() { return def_m; });
    const auto nfit = [&]() -> AlVal {
      if (al_equal(al_str(xa_air_v_dst_type(al_head(dsts))), "i64") &&
        al_truthy(xa_air_opt_l_op_fit61_p(al_nth(int64_t{1}, args), fit61_m, valtbl)) &&
        al_truthy(xa_air_opt_l_op_fit61_p(al_nth(int64_t{2}, args), fit61_m, valtbl))) {
        return al_put(fit61_m, d0, true);
      } else {
        return fit61_m;
      }
    }();
    const auto next = al_if(al_eq(nfit, fit61_m), [&]() { return ext1; }, [&]() { return al_list(nfit, alloc_m, fstore1); });
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      tag0_m,
      ci64_m,
      cb1_m,
      not_b1_m,
      ndef,
      subst,
      next,
      tmp_id,
      acc_keep,
      nchg_keep
    );
  }
}

/// Folds zero-extended b1 constants and tracks the width of narrow extensions.
// local
[[nodiscard]] AlVal xa_air_opt_l_sr_zext(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext1, auto tmp_id, auto acc, auto chg, auto acc_keep, auto nchg_keep, auto d0, auto dsts, auto args, auto facts, auto isrc, auto attrs, auto fit61_m, auto alloc_m, auto fstore1) {
  const auto s_op = al_if(al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-type")), [&]() { return al_nth(int64_t{1}, args); }, [&]() { return al_head(args); });
  const auto cv = al_if(((!al_is_null(s_op)) && al_eq(xa_air_v_op_tag(s_op), al_sym("var"))), [&]() { return al_get(cb1_m, xa_air_v_op_arg1(s_op)); }, [&]() { return nullptr; });
  if (al_is_null(cv)) {
    const auto sty = al_if(al_is_null(s_op), [&]() { return nullptr; }, [&]() { return al_str(xa_air_v_op_type(s_op, valtbl)); });
    const auto is_small = (al_equal(sty, "b1") || al_equal(sty, "i8") || al_equal(sty, "i16") || al_equal(sty, "i32"));
    const auto nfit = al_if(al_truthy(is_small), [&]() { return al_put(fit61_m, d0, true); }, [&]() { return fit61_m; });
    const auto ndef = al_if((al_equal(sty, "b1") && al_eq(xa_air_v_op_tag(s_op), al_sym("var"))), [&]() { return al_put(def_m, d0, al_list(al_sym("zext-b1"), s_op)); }, [&]() { return def_m; });
    const auto next = al_if(al_eq(nfit, fit61_m), [&]() { return ext1; }, [&]() { return al_list(nfit, alloc_m, fstore1); });
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      tag0_m,
      ci64_m,
      cb1_m,
      not_b1_m,
      ndef,
      subst,
      next,
      tmp_id,
      acc_keep,
      nchg_keep
    );
  } else {
    const auto rv = (al_eq(cv, al_sym("true")) ? int64_t{1} : int64_t{0});
    const auto nins = xa_air_mk_inst(
      dsts,
      "l.add",
      al_list(al_list(al_sym("imm-i"), rv), al_list(al_sym("imm-i"), int64_t{0})),
      facts,
      isrc,
      attrs
    );
    const auto nsubst = al_put(subst, d0, al_list(al_sym("imm-i"), rv));
    const auto nci64 = al_put(ci64_m, d0, rv);
    const auto nfit = al_put(fit61_m, d0, true);
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      tag0_m,
      nci64,
      cb1_m,
      not_b1_m,
      def_m,
      nsubst,
      al_list(nfit, alloc_m, fstore1),
      tmp_id,
      xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true),
      true
    );
  }
}

/// Marks narrow sign extensions as fitting within a signed fixnum.
// local
[[nodiscard]] AlVal xa_air_opt_l_sr_sext(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext1, auto tmp_id, auto acc_keep, auto nchg_keep, auto d0, auto args, auto fit61_m, auto alloc_m, auto fstore1) {
  const auto s_op = al_if(al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-type")), [&]() { return al_nth(int64_t{1}, args); }, [&]() { return al_head(args); });
  const auto sty = al_if(al_is_null(s_op), [&]() { return nullptr; }, [&]() { return al_str(xa_air_v_op_type(s_op, valtbl)); });
  const auto is_small = (al_equal(sty, "i8") || al_equal(sty, "i16") || al_equal(sty, "i32"));
  const auto nfit = al_if(al_truthy(is_small), [&]() { return al_put(fit61_m, d0, true); }, [&]() { return fit61_m; });
  const auto next = al_if(al_eq(nfit, fit61_m), [&]() { return ext1; }, [&]() { return al_list(nfit, alloc_m, fstore1); });
  return xa_air_opt_l_sr_insts(
    insts,
    al_fx_add(i, int64_t{1}),
    n,
    valtbl,
    blocks,
    tag0_m,
    ci64_m,
    cb1_m,
    not_b1_m,
    def_m,
    subst,
    next,
    tmp_id,
    acc_keep,
    nchg_keep
  );
}

/// Inverts br targets when branching on a tracked negated b1, then folds constant branches into jumps.
[[nodiscard]] AlVal xa_air_opt_l_sr_term(auto term, auto not_b1_m, auto cb1_m) {
  const auto t1 = [&]() -> AlVal {
    if ((!al_is_null(term)) &&
      al_equal(al_str(xa_air_term_op(term)), "br") &&
      (al_len(not_b1_m) > int64_t{0})) {
      const auto args = xa_air_term_args(term);
      const auto c_op = al_nth(int64_t{0}, args);
      if (al_eq(xa_air_v_op_tag(c_op), al_sym("var"))) {
        const auto orig_c = al_get(not_b1_m, xa_air_v_op_arg1(c_op));
        if (al_is_null(orig_c)) {
          return term;
        } else {
          return xa_air_mk_term(
            "br",
            al_list(orig_c, al_nth(int64_t{2}, args), al_nth(int64_t{1}, args)),
            xa_air_term_src(term),
            xa_air_term_attrs(term)
          );
        }
      } else {
        return term;
      }
    } else {
      return term;
    }
  }();
  return xa_air_opt_cfold_term(t1, cb1_m);
}

/// Drives AIR-L strength reduction across blocks in RPO order while keeping alloc/fstore tracking block-local.
[[nodiscard]] AlVal xa_air_opt_l_sr_rpo_loop(auto rpo, auto blocks, auto valtbl, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto fit61_m, auto subst, auto tmp_id, auto blks_m, auto cfg_chg, auto has_hcase) {
  if (al_is_null(rpo)) {
    return al_list(subst, blks_m, cfg_chg, has_hcase);
  } else {
    const auto b = al_head(rpo);
    const auto blk = al_vec_ref(blocks, b);
    const auto bname = xa_air_blk_name(blk);
    const auto bparams = xa_air_blk_params(blk);
    const auto insts = xa_air_blk_insts(blk);
    const auto orig_term = xa_air_blk_term(blk);
    const auto battrs = xa_air_blk_attrs(blk);
    const auto ir = xa_air_opt_l_sr_insts(
      insts,
      int64_t{0},
      al_len(insts),
      valtbl,
      blocks,
      tag0_m,
      ci64_m,
      cb1_m,
      not_b1_m,
      def_m,
      subst,
      al_list(fit61_m, nullptr, nullptr),
      tmp_id,
      nullptr,
      nullptr
    );
    const auto ir1 = al_tail(ir);
    const auto nt0 = al_head(ir1);
    const auto ir2 = al_tail(ir1);
    const auto nci = al_head(ir2);
    const auto ir3 = al_tail(ir2);
    const auto ncb1 = al_head(ir3);
    const auto ir4 = al_tail(ir3);
    const auto nnotb1 = al_head(ir4);
    const auto ir5 = al_tail(ir4);
    const auto ndef = al_head(ir5);
    const auto ir6 = al_tail(ir5);
    const auto nsubst = al_head(ir6);
    const auto ir7 = al_tail(ir6);
    const auto nfit = al_head(ir7);
    const auto ir8 = al_tail(ir7);
    const auto ntmp = al_head(ir8);
    const auto ir9 = al_tail(ir8);
    const auto ichg = al_head(ir9);
    const auto nhcase = al_or(has_hcase, [&]() -> AlVal { return al_head(al_tail(ir9)); });
    const auto term0 = al_if((al_len(nsubst) == int64_t{0}), [&]() { return orig_term; }, [&]() { return xa_air_opt_subst_term(orig_term, nsubst); });
    const auto nterm = xa_air_opt_l_sr_term(term0, nnotb1, ncb1);
    const auto tchg = (!(al_eq(nterm, term0)));
    const auto bchg = al_or(ichg, [&]() -> AlVal { return (!(al_eq(nterm, orig_term))); });
    const auto nblks_m = al_if(al_truthy(bchg), [&]() { return al_put(blks_m, b, xa_air_mk_blk(b, bname, bparams, al_nth(int64_t{0}, ir), nterm, battrs)); }, [&]() { return blks_m; });
    return xa_air_opt_l_sr_rpo_loop(
      al_tail(rpo),
      blocks,
      valtbl,
      nt0,
      nci,
      ncb1,
      nnotb1,
      ndef,
      nfit,
      nsubst,
      ntmp,
      nblks_m,
      al_or(cfg_chg, [&]() -> AlVal { return tchg; }),
      nhcase
    );
  }
}

/// Runs AIR-L strength reduction with a precomputed has-hnd flag so RPO avoids re-scanning handler attrs.
/// Returns (blocks changed rpo-pair has-hcase).
[[nodiscard]] AlVal xa_air_opt_l_sr_with_rpo_opt(auto blocks, auto valtbl, auto blkidx, auto has_hnd) {
  const auto nb = al_len(blocks);
  if (nb <= int64_t{0}) {
    return al_list(blocks, nullptr, nullptr, nullptr);
  } else {
    const auto rpo_pair = al_if((nb == int64_t{1}), [&]() { return al_cons(al_list(int64_t{0}), al_put(AlMap{}, int64_t{0}, int64_t{0})); }, [&]() { return xa_air_opt_blks_rpo_opt(blocks, blkidx, has_hnd); });
    const auto rpo = al_head(rpo_pair);
    const auto rr = xa_air_opt_l_sr_rpo_loop(
      rpo,
      blocks,
      valtbl,
      AlMap{},
      AlMap{},
      AlMap{},
      AlMap{},
      AlMap{},
      AlMap{},
      AlMap{},
      int64_t{0},
      AlMap{},
      nullptr,
      nullptr
    );
    const auto subst = al_nth(int64_t{0}, rr);
    const auto blks_m = al_nth(int64_t{1}, rr);
    const auto cfg_chg = al_nth(int64_t{2}, rr);
    const auto has_hcase = al_nth(int64_t{3}, rr);
    if ((al_len(blks_m) == int64_t{0}) && (al_len(subst) == int64_t{0})) {
      return al_list(blocks, nullptr, rpo_pair, has_hcase);
    } else {
      const auto blks0 = al_if((al_len(blks_m) == int64_t{0}), [&]() { return blocks; }, [&]() { return xa_air_opt_h_merge_blks(blocks, int64_t{0}, nb, blks_m, nullptr); });
      const auto all_vis = (xa_air_opt_rn_count(al_tail(rpo_pair)) == nb);
      const auto blks1 = al_if(((al_len(subst) == int64_t{0}) || al_truthy(all_vis)), [&]() { return blks0; }, [&]() { return xa_air_opt_apply_subst_blks(blks0, int64_t{0}, al_len(blks0), subst, nullptr); });
      return al_list(
        blks1,
        true,
        al_if(al_truthy(cfg_chg), [&]() { return nullptr; }, [&]() { return rpo_pair; }),
        has_hcase
      );
    }
  }
}

/// Runs AIR-L strength reduction over a block vector, merges edited blocks, and applies deferred substitutions.
[[nodiscard]] AlVal xa_air_opt_l_sr_with_rpo(auto blocks, auto valtbl, auto blkidx) {
  const auto nb = al_len(blocks);
  return xa_air_opt_l_sr_with_rpo_opt(
    blocks,
    valtbl,
    blkidx,
    al_if((nb <= int64_t{1}), [&]() { return nullptr; }, [&]() { return xa_air_opt_has_handler_p(blocks, int64_t{0}, nb); })
  );
}

/// Runs AIR-L strength reduction and algebraic simplification over raw block arrays, returning `(blocks . changed-p)`.
[[nodiscard]] AlVal xa_air_opt_l_sr_core(auto blocks, auto valtbl, auto blkidx) {
  const auto sr = xa_air_opt_l_sr_with_rpo(blocks, valtbl, blkidx);
  return al_cons(al_nth(int64_t{0}, sr), al_nth(int64_t{1}, sr));
}

/// Standalone AIR-L strength-reduction and algebraic-simplification pass on a function.
[[nodiscard]] AlVal xa_air_opt_l_sr(auto fn) {
  const auto sr = xa_air_opt_l_sr_core(xa_air_fn_blocks(fn), xa_air_fn_valtbl(fn), xa_air_fn_blkidx(fn));
  if (al_is_null(al_tail(sr))) {
    return fn;
  } else {
    return xa_air_opt_rebuild_fn(fn, al_head(sr));
  }
}

/// Allocation Coalescing (straight-line barrier-free runs, total <= YOUNG_MAX=32768)
/// Extracts the constant 8-byte-aligned size (8..YOUNG_MAX) of an l.alloc eligible for coalescing, or -1.
[[nodiscard]] AlVal xa_air_opt_l_const_alloc_size(auto ins) {
  const auto op = xa_air_inst_op(ins);
  if (al_equal(al_if(al_is_str(op), [&]() { return op; }, [&]() { return al_str(op); }), "l.alloc")) {
    const auto args = xa_air_inst_args(ins);
    if (al_is_pair(args) &&
      al_is_pair(al_tail(args)) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, args)), al_sym("imm-i")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, args)), al_sym("imm-i"))) {
      const auto sz = xa_air_v_op_arg1(al_nth(int64_t{0}, args));
      if ((sz >= int64_t{8}) && (sz <= xa_air_young_max()) && (al_mod(sz, int64_t{8}) == int64_t{0})) {
        return sz;
      } else {
        return int64_t{-1};
      }
    } else {
      return int64_t{-1};
    }
  } else {
    return int64_t{-1};
  }
}

/// Identifies instructions that may GC, trap, call, or write-barrier, terminating an allocation-coalescing run.
[[nodiscard]] AlVal xa_air_opt_l_coalesce_barrier_p(auto ins) {
  const auto op = xa_air_inst_op(ins);
  const auto opstr = al_str(op);
  const auto info = xa_air_op_info(op);
  if (al_is_null(info)) {
    return true;
  } else {
    const auto flags = xa_air_v_op_flags(info);
    const auto eff = xa_air_opt_inst_eff_with_info(ins, info);
    return al_or(
      (!((eff & int64_t{508}) == int64_t{0})),
      [&]() -> AlVal {
        return al_or(
          (!((flags & int64_t{1001}) == int64_t{0})),
          [&]() -> AlVal {
            return al_or(
              xa_air_v_any_call_op_p(opstr),
              [&]() -> AlVal {
                return (al_equal(opstr, "h.mv.call") ||
                  al_equal(opstr, "l.alloc") ||
                  al_equal(opstr, "l.alloc.fill") ||
                  al_equal(opstr, "l.store.wb") ||
                  al_equal(opstr, "l.memcpy") ||
                  al_equal(opstr, "l.memset") ||
                  al_equal(opstr, "l.tc.store") ||
                  al_equal(opstr, "l.sys") ||
                  al_equal(opstr, "h.arena.enter") ||
                  al_equal(opstr, "h.arena.exit") ||
                  al_equal(opstr, "h.catch.enter") ||
                  al_equal(opstr, "h.catch.exit") ||
                  al_equal(opstr, "h.fuel"));
              }
            );
          }
        );
      }
    );
  }
}

/// Strips prior alloc-batch-total and alloc-batch-member attributes so coalescing annotation stays idempotent.
[[nodiscard]] AlVal xa_air_opt_l_strip_batch_attrs(auto attrs) {
  return xa_air_opt_attrs_del(
    xa_air_opt_attrs_del(attrs, "alloc-batch-total"),
    "alloc-batch-member"
  );
}

/// Clears stale allocation-coalescing attributes from an l.alloc instruction before re-marking.
[[nodiscard]] AlVal xa_air_opt_l_clear_batch_inst(auto ins) {
  if (al_equal(al_str(xa_air_inst_op(ins)), "l.alloc")) {
    return xa_air_mk_inst(
      xa_air_inst_dsts(ins),
      xa_air_inst_op(ins),
      xa_air_inst_args(ins),
      xa_air_inst_facts(ins),
      xa_air_inst_src(ins),
      xa_air_opt_l_strip_batch_attrs(xa_air_inst_attrs(ins))
    );
  } else {
    return ins;
  }
}

/// Rewrites a block's instructions to stamp coalesced l.alloc leaders with alloc-batch-total and followers with alloc-batch-member.
[[nodiscard]] AlVal xa_air_opt_l_mark_batch_insts(auto insts, auto i, auto n, auto batch_map, auto acc) {
  if (i >= n) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    const auto ins = xa_air_opt_l_clear_batch_inst(al_vec_ref(insts, i));
    const auto bval = al_get(batch_map, i);
    const auto nins = [&]() -> AlVal {
      if (al_is_null(bval)) {
        return ins;
      } else {
        const auto nattrs = al_if(al_eq(bval, al_sym("member")), [&]() { return xa_air_opt_attrs_set(xa_air_inst_attrs(ins), "alloc-batch-member", true); }, [&]() { return xa_air_opt_attrs_set(xa_air_inst_attrs(ins), "alloc-batch-total", bval); });
        return xa_air_mk_inst(
          xa_air_inst_dsts(ins),
          xa_air_inst_op(ins),
          xa_air_inst_args(ins),
          xa_air_inst_facts(ins),
          xa_air_inst_src(ins),
          nattrs
        );
      }
    }();
    return xa_air_opt_l_mark_batch_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      batch_map,
      al_cons(nins, acc)
    );
  }
}

/// Records a completed run of 2+ barrier-free l.alloc instructions into the batch-annotation map.
[[nodiscard]] AlVal xa_air_opt_l_flush_batch(auto leader_idx, auto members, auto total, auto batch_map) {
  if ((leader_idx < int64_t{0}) || al_is_null(members)) {
    return batch_map;
  } else {
    return xa_air_opt_l_flush_members(
      members,
      al_put(al_if(al_is_null(batch_map), [&]() { return AlMap{}; }, [&]() { return batch_map; }), leader_idx, total)
    );
  }
}

/// Marks every follower instruction index of a coalesced allocation batch as 'member.
[[nodiscard]] AlVal xa_air_opt_l_flush_members(auto members, auto batch_map) {
  if (al_is_null(members)) {
    return batch_map;
  } else {
    return xa_air_opt_l_flush_members(
      al_tail(members),
      al_put(batch_map, al_head(members), al_sym("member"))
    );
  }
}

/// Scans a block linearly to partition barrier-free constant l.alloc runs whose total size fits in YOUNG_MAX.
[[nodiscard]] AlVal xa_air_opt_l_scan_coalesce(auto insts, auto i, auto n, auto leader_idx, auto members, auto total, auto batch_map) {
  if (i >= n) {
    return xa_air_opt_l_flush_batch(leader_idx, members, total, batch_map);
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto sz = xa_air_opt_l_const_alloc_size(ins);
    if (sz > int64_t{0}) {
      if ((leader_idx >= int64_t{0}) && ((total + sz) <= xa_air_young_max())) {
        return xa_air_opt_l_scan_coalesce(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          leader_idx,
          al_cons(i, members),
          (total + sz),
          batch_map
        );
      } else {
        const auto bm1 = xa_air_opt_l_flush_batch(leader_idx, members, total, batch_map);
        return xa_air_opt_l_scan_coalesce(insts, al_fx_add(i, int64_t{1}), n, i, nullptr, sz, bm1);
      }
    } else if ((leader_idx >= int64_t{0}) && al_truthy(xa_air_opt_l_coalesce_barrier_p(ins))) {
      const auto bm1 = xa_air_opt_l_flush_batch(leader_idx, members, total, batch_map);
      return xa_air_opt_l_scan_coalesce(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        int64_t{-1},
        nullptr,
        int64_t{0},
        bm1
      );
    } else {
      return xa_air_opt_l_scan_coalesce(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        leader_idx,
        members,
        total,
        batch_map
      );
    }
  }
}

/// Annotates coalesced allocation batches within a single basic block.
[[nodiscard]] AlVal xa_air_opt_l_coalesce_blk(auto blk) {
  const auto insts = xa_air_blk_insts(blk);
  const auto n = al_len(insts);
  if (n < int64_t{2}) {
    return al_cons(blk, nullptr);
  } else {
    const auto bm = xa_air_opt_l_scan_coalesce(
      insts,
      int64_t{0},
      n,
      int64_t{-1},
      nullptr,
      int64_t{0},
      nullptr
    );
    if (al_is_null(bm)) {
      return al_cons(blk, nullptr);
    } else {
      const auto ninsts = xa_air_opt_l_mark_batch_insts(insts, int64_t{0}, n, bm, nullptr);
      return al_cons(xa_air_mk_blk(
        xa_air_blk_id(blk),
        xa_air_blk_name(blk),
        xa_air_blk_params(blk),
        ninsts,
        xa_air_blk_term(blk),
        xa_air_blk_attrs(blk)
      ), true);
    }
  }
}

/// Runs allocation-coalescing batch annotation across every block in a block vector.
[[nodiscard]] AlVal xa_air_opt_l_coalesce_blks(auto blocks, auto b, auto nb, auto acc, auto changed) {
  if (b >= nb) {
    if (al_is_null(changed)) {
      return al_cons(blocks, nullptr);
    } else {
      return al_cons(xa_air_list_to_vec(al_reverse(acc)), true);
    }
  } else {
    const auto br = xa_air_opt_l_coalesce_blk(al_vec_ref(blocks, b));
    return xa_air_opt_l_coalesce_blks(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      al_cons(al_head(br), acc),
      al_or(changed, [&]() -> AlVal { return al_tail(br); })
    );
  }
}

/// Standalone AIR-L allocation-coalescing pass on a function (preserves valtbl/valord/blkidx).
[[nodiscard]] AlVal xa_air_opt_l_coalesce(auto fn) {
  const auto blocks = xa_air_fn_blocks(fn);
  const auto cr = xa_air_opt_l_coalesce_blks(blocks, int64_t{0}, al_len(blocks), nullptr, nullptr);
  if (al_is_null(al_tail(cr))) {
    return fn;
  } else {
    return xa_air_mk_fn(
      xa_air_fn_name(fn),
      xa_air_fn_params(fn),
      xa_air_fn_rets(fn),
      xa_air_fn_effects(fn),
      xa_air_fn_caps(fn),
      al_head(cr),
      xa_air_fn_valtbl(fn),
      xa_air_fn_valord(fn),
      xa_air_fn_blkidx(fn),
      xa_air_fn_attrs(fn)
    );
  }
}

/// L-level Jump Threading, Unreachable Block Pruning & Effect-Safe DCE
/// Detects an empty, parameterless, non-entry/non-handler/non-loop-header jump-only block and returns its target 'blk-ref.
[[nodiscard]] AlVal xa_air_opt_l_passthru_target(auto blk) {
  const auto bparams = xa_air_blk_params(blk);
  const auto binsts = xa_air_blk_insts(blk);
  if ((xa_air_blk_id(blk) == int64_t{0}) ||
    al_is_pair(bparams) ||
    (!(al_len(binsts) == int64_t{0}))) {
    return nullptr;
  } else {
    const auto term = xa_air_blk_term(blk);
    const auto battrs = xa_air_blk_attrs(blk);
    const auto targs = al_if(al_is_null(term), [&]() { return nullptr; }, [&]() { return xa_air_term_args(term); });
    if ((!al_is_null(term)) &&
      al_truthy([&]() -> AlVal {
        const auto top = xa_air_term_op(term);
        return al_equal(al_if(al_is_str(top), [&]() { return top; }, [&]() { return al_str(top); }), "jump");
      }()) &&
      al_is_pair(targs) &&
      (!(al_truthy(xa_air_opt_tags_has_p(battrs, "handler")))) &&
      (!(al_truthy(xa_air_opt_tags_has_p(battrs, "loop-header"))))) {
      const auto tgt = al_head(targs);
      if (al_eq(xa_air_v_op_tag(tgt), al_sym("blk-ref")) &&
        (!(al_equal(xa_air_v_op_arg1(tgt), xa_air_blk_name(blk))))) {
        return tgt;
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// Finds a branch-join shape and its required single-use names before scanning any uses.
[[nodiscard]] AlVal xa_air_opt_l_cbr_candidate(auto blk) {
  const auto bparams = xa_air_blk_params(blk);
  const auto insts = xa_air_blk_insts(blk);
  if ((xa_air_blk_id(blk) == int64_t{0}) ||
    (!al_is_pair(bparams)) ||
    al_is_pair(al_tail(bparams)) ||
    (al_len(insts) > int64_t{2})) {
    return nullptr;
  } else {
    const auto bname = xa_air_blk_name(blk);
    const auto battrs = xa_air_blk_attrs(blk);
    const auto term = xa_air_blk_term(blk);
    if ((!al_is_null(term)) &&
      al_truthy([&]() -> AlVal {
        const auto top = xa_air_term_op(term);
        return al_equal(al_if(al_is_str(top), [&]() { return top; }, [&]() { return al_str(top); }), "br");
      }()) &&
      al_is_pair(xa_air_term_args(term)) &&
      al_is_pair(al_tail(xa_air_term_args(term))) &&
      al_is_pair(al_tail(al_tail(xa_air_term_args(term)))) &&
      (!(al_truthy(xa_air_opt_tags_has_p(battrs, "handler")))) &&
      (!(al_truthy(xa_air_opt_tags_has_p(battrs, "loop-header"))))) {
      const auto targs = xa_air_term_args(term);
      const auto c_op = al_nth(int64_t{0}, targs);
      const auto t_ref = al_nth(int64_t{1}, targs);
      const auto f_ref = al_nth(int64_t{2}, targs);
      if (al_eq(xa_air_v_op_tag(c_op), al_sym("var")) &&
        al_eq(xa_air_v_op_tag(t_ref), al_sym("blk-ref")) &&
        al_eq(xa_air_v_op_tag(f_ref), al_sym("blk-ref")) &&
        (!(al_equal(xa_air_v_op_arg1(t_ref), bname))) &&
        (!(al_equal(xa_air_v_op_arg1(f_ref), bname)))) {
        const auto p = xa_air_v_param_name(al_head(bparams));
        const auto pty = al_str(xa_air_v_param_type(al_head(bparams)));
        const auto cname = xa_air_v_op_arg1(c_op);
        const auto ni = al_len(insts);
        if ((ni == int64_t{0}) && al_equal(pty, "b1") && al_equal(cname, p)) {
          return al_cons(al_list(al_sym("b1-direct"), t_ref, f_ref), al_list(p));
        } else if ((ni == int64_t{2}) && al_equal(pty, "val")) {
          const auto i0 = al_at_c<0>(insts);
          const auto i1 = al_at_c<1>(insts);
          const auto d0s = xa_air_inst_dsts(i0);
          const auto d1s = xa_air_inst_dsts(i1);
          if (al_equal(al_str(xa_air_inst_op(i0)), "l.val.bits") &&
            al_is_pair(d0s) &&
            al_is_null(al_tail(d0s)) &&
            al_equal(al_str(xa_air_v_dst_type(al_head(d0s))), "i64") &&
            al_equal(xa_air_inst_args(i0), al_list(al_list(al_sym("var"), p))) &&
            al_is_pair(d1s) &&
            al_is_null(al_tail(d1s)) &&
            al_equal(xa_air_v_dst_name(al_head(d1s)), cname)) {
            const auto v1 = xa_air_v_dst_name(al_head(d0s));
            const auto op1 = al_str(xa_air_inst_op(i1));
            const auto eq7v = xa_air_opt_match_eq7_var(op1, xa_air_inst_args(i1));
            if (al_equal(eq7v, v1)) {
              return al_cons(al_list(
                (al_equal(op1, "l.eq") ? al_sym("val-is-nil") : al_sym("val-not-nil")),
                t_ref,
                f_ref
              ), al_list(p, v1, cname));
            } else {
              return nullptr;
            }
          } else {
            return nullptr;
          }
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// Tests only the SSA names whose single-use status matters for a threading candidate.
[[nodiscard]] AlVal xa_air_opt_l_cbr_single_uses_p(auto names, auto uses_m) {
  return al_or(
    al_is_null(names),
    [&]() -> AlVal {
      return al_and(
        al_equal(al_get(uses_m, al_head(names)), int64_t{1}),
        [&]() -> AlVal {
          return xa_air_opt_l_cbr_single_uses_p(al_tail(names), uses_m);
        }
      );
    }
  );
}

/// Shares a whole-function use count lazily across the structurally eligible branch joins.
[[nodiscard]] AlVal xa_air_opt_l_build_pt_cbr_maps(auto blocks, auto b, auto nb, auto uses_m, auto pt_m, auto cbr_m) {
  if (b >= nb) {
    return al_cons(pt_m, cbr_m);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto bname = xa_air_blk_name(blk);
    const auto pt = xa_air_opt_l_passthru_target(blk);
    const auto npt = al_if(al_is_null(pt), [&]() { return pt_m; }, [&]() { return al_put(pt_m, bname, pt); });
    const auto cand = al_if(al_is_null(pt), [&]() { return xa_air_opt_l_cbr_candidate(blk); }, [&]() { return nullptr; });
    const auto nu = al_if(((!al_is_null(cand)) && al_is_null(uses_m)), [&]() { return xa_air_opt_count_uses_blks(blocks, int64_t{0}, nb, AlMap{}); }, [&]() { return uses_m; });
    const auto ncbr = al_if(((!al_is_null(cand)) && al_truthy(xa_air_opt_l_cbr_single_uses_p(al_tail(cand), nu))), [&]() { return al_put(cbr_m, bname, al_head(cand)); }, [&]() { return cbr_m; });
    return xa_air_opt_l_build_pt_cbr_maps(blocks, al_fx_add(b, int64_t{1}), nb, nu, npt, ncbr);
  }
}

/// First pass of xa-air-opt-l-pt-cbr-maps: the passthrough map plus the threading candidates in block order, each
/// `(bname shape . names)`, with `want` giving every candidate name a distinct counter slot below `nw`.
/// Returns `(pt-m cands-rev want nw)`.
[[nodiscard]] AlVal xa_air_opt_l_pt_cbr_scan(auto blocks, auto b, auto nb, auto pt_m, auto cands, auto want, int64_t nw) {
  if (b >= nb) {
    return al_list(pt_m, cands, want, nw);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto bname = xa_air_blk_name(blk);
    const auto pt = xa_air_opt_l_passthru_target(blk);
    const auto cand = al_if(al_is_null(pt), [&]() { return xa_air_opt_l_cbr_candidate(blk); }, [&]() { return nullptr; });
    if (!al_is_null(pt)) {
      return xa_air_opt_l_pt_cbr_scan(
        blocks,
        al_fx_add(b, int64_t{1}),
        nb,
        al_put(pt_m, bname, pt),
        cands,
        want,
        nw
      );
    } else if (al_is_null(cand)) {
      return xa_air_opt_l_pt_cbr_scan(blocks, al_fx_add(b, int64_t{1}), nb, pt_m, cands, want, nw);
    } else {
      const auto wr = xa_air_opt_l_cbr_want_names(al_tail(cand), want, nw);
      return xa_air_opt_l_pt_cbr_scan(
        blocks,
        al_fx_add(b, int64_t{1}),
        nb,
        pt_m,
        al_cons(al_cons(bname, cand), cands),
        al_head(wr),
        al_tail(wr)
      );
    }
  }
}

/// Gives each not yet wanted name a fresh counter slot; returns `(want . nw)`.
[[nodiscard]] AlVal xa_air_opt_l_cbr_want_names(auto names, auto want, int64_t nw) {
  if (al_is_null(names)) {
    return al_cons(want, nw);
  } else if (al_has(want, al_head(names))) {
    return xa_air_opt_l_cbr_want_names(al_tail(names), want, nw);
  } else {
    return xa_air_opt_l_cbr_want_names(
      al_tail(names),
      al_put(want, al_head(names), nw),
      al_fx_add(nw, int64_t{1})
    );
  }
}

/// Counts the uses of wanted names into their slots of `cnt` in place, walking operands exactly like
/// xa-air-opt-count-uses-ops (edge arguments of `blk-ref` and `sw-arm` operands included).
// local
// !unique: cnt: !i64-vec, -> !i64-vec
[[nodiscard]] std::vector<int64_t> xa_air_opt_l_cbr_count_ops(auto wl, auto want, std::vector<int64_t> cnt) {
  if (al_is_null(wl)) {
    return cnt;
  } else {
    const auto op = al_head(wl);
    const auto rem = al_tail(wl);
    if (!al_is_pair(op)) {
      return xa_air_opt_l_cbr_count_ops(rem, want, cnt);
    } else {
      const auto tag = al_head(op);
      if (al_eq(tag, al_sym("var"))) {
        const auto k = al_get(want, al_head(al_tail(op)));
        if (al_is_null(k)) {
          return xa_air_opt_l_cbr_count_ops(rem, want, cnt);
        } else {
          return xa_air_opt_l_cbr_count_ops(
            rem,
            want,
            al_vec_set(cnt, k, al_fx_add(al_vec_ref(cnt, k), int64_t{1}))
          );
        }
      } else if (al_eq(tag, al_sym("blk-ref"))) {
        const auto args = al_nth(int64_t{2}, op);
        return xa_air_opt_l_cbr_count_ops(
          al_if(al_is_null(rem), [&]() { return args; }, [&]() { return xa_rev_prepend(args, rem); }),
          want,
          cnt
        );
      } else if (al_eq(tag, al_sym("sw-arm"))) {
        const auto bref = al_nth(int64_t{2}, op);
        if (al_is_pair(bref) && al_eq(al_head(bref), al_sym("blk-ref"))) {
          const auto args = al_nth(int64_t{2}, bref);
          return xa_air_opt_l_cbr_count_ops(
            al_if(al_is_null(rem), [&]() { return args; }, [&]() { return xa_rev_prepend(args, rem); }),
            want,
            cnt
          );
        } else {
          return xa_air_opt_l_cbr_count_ops(rem, want, cnt);
        }
      } else {
        return xa_air_opt_l_cbr_count_ops(rem, want, cnt);
      }
    }
  }
}

/// Counts wanted-name uses over one block's instruction arguments.
// local
// !unique: cnt: !i64-vec, -> !i64-vec
[[nodiscard]] std::vector<int64_t> xa_air_opt_l_cbr_count_insts(auto insts, int64_t i, int64_t n, auto want, std::vector<int64_t> cnt) {
  if (i >= n) {
    return cnt;
  } else {
    return xa_air_opt_l_cbr_count_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      want,
      xa_air_opt_l_cbr_count_ops(xa_air_inst_args(al_vec_ref(insts, i)), want, cnt)
    );
  }
}

/// Counts wanted-name uses over every block's instructions and terminator, like xa-air-opt-count-uses-blks.
// local
// !unique: cnt: !i64-vec, -> !i64-vec
[[nodiscard]] std::vector<int64_t> xa_air_opt_l_cbr_count_blks(auto blocks, int64_t b, int64_t nb, auto want, std::vector<int64_t> cnt) {
  if (b >= nb) {
    return cnt;
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto insts = xa_air_blk_insts(blk);
    const auto term = xa_air_blk_term(blk);
    return xa_air_opt_l_cbr_count_blks(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      want,
      xa_air_opt_l_cbr_count_ops(
        al_if(al_is_null(term), [&]() { return nullptr; }, [&]() { return xa_air_term_args(term); }),
        want,
        xa_air_opt_l_cbr_count_insts(insts, int64_t{0}, al_len(insts), want, cnt)
      )
    );
  }
}

/// True when every name of a candidate has exactly one use in the counter slots.
[[nodiscard]] AlVal xa_air_opt_l_cbr_single_slots_p(auto names, auto want, auto cnt) {
  return al_or(
    al_is_null(names),
    [&]() -> AlVal {
      return al_and(
        (al_vec_ref(cnt, al_get(want, al_head(names))) == int64_t{1}),
        [&]() -> AlVal {
          return xa_air_opt_l_cbr_single_slots_p(al_tail(names), want, cnt);
        }
      );
    }
  );
}

/// Records each candidate whose names are all single-use (one candidate per block, so the visiting order is free).
[[nodiscard]] AlVal xa_air_opt_l_cbr_collect(auto cands_rev, auto want, auto cnt, auto cbr_m) {
  if (al_is_null(cands_rev)) {
    return cbr_m;
  } else {
    const auto c = al_head(cands_rev);
    return xa_air_opt_l_cbr_collect(
      al_tail(cands_rev),
      want,
      cnt,
      al_if(al_truthy(xa_air_opt_l_cbr_single_slots_p(al_tail(al_tail(c)), want, cnt)), [&]() { return al_put(cbr_m, al_head(c), al_head(al_tail(c))); }, [&]() { return cbr_m; })
    );
  }
}

/// Passthrough and boolean-select threading maps `(pt-m . cbr-m)`, equal to xa-air-opt-l-build-pt-cbr-maps' but counting
/// only the uses of the candidates' single-use names (in a dense counter vector) instead of every SSA name.
[[nodiscard]] AlVal xa_air_opt_l_pt_cbr_maps(auto blocks, int64_t nb) {
  const auto sc = xa_air_opt_l_pt_cbr_scan(blocks, int64_t{0}, nb, AlMap{}, nullptr, AlMap{}, int64_t{0});
  const auto cands = al_nth(int64_t{1}, sc);
  const auto nw = al_nth(int64_t{3}, sc);
  if (al_is_null(cands)) {
    return al_cons(al_nth(int64_t{0}, sc), AlMap{});
  } else if (nw > xa_air_opt_dense_cap()) {
    return xa_air_opt_l_build_pt_cbr_maps(blocks, int64_t{0}, nb, nullptr, AlMap{}, AlMap{});
  } else {
    const auto cnt = xa_air_opt_l_cbr_count_blks(
      blocks,
      int64_t{0},
      nb,
      al_nth(int64_t{2}, sc),
      al_i64_vec_make(al_if((nw == int64_t{0}), [&]() { return int64_t{1}; }, [&]() { return nw; }), int64_t{0})
    );
    return al_cons(al_nth(int64_t{0}, sc), xa_air_opt_l_cbr_collect(cands, al_nth(int64_t{2}, sc), cnt, AlMap{}));
  }
}

/// Scans a predecessor for selected booleans and local constants; resolves the truth of the given edge argument.
[[nodiscard]] AlVal xa_air_opt_l_scan_pred_selects(auto insts, auto i, auto n, auto def_m, auto sel_m, auto arg_op) {
  if (i >= n) {
    const auto kind = xa_air_opt_val_kind(arg_op, def_m);
    if (al_eq(kind, al_sym("k-nil"))) {
      return al_sym("nil-val");
    } else if (al_eq(kind, al_sym("k-non-nil"))) {
      return al_sym("non-nil-val");
    } else {
      return al_get(sel_m, xa_air_v_op_arg1(arg_op));
    }
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op = xa_air_inst_op(ins);
    const auto opstr = al_if(al_is_str(op), [&]() { return op; }, [&]() { return al_str(op); });
    const auto dsts = xa_air_inst_dsts(ins);
    const auto args = xa_air_inst_args(ins);
    const auto d0 = al_if(al_is_pair(dsts), [&]() { return xa_air_v_dst_name(al_head(dsts)); }, [&]() { return nullptr; });
    if (!al_is_str(d0)) {
      return xa_air_opt_l_scan_pred_selects(insts, al_fx_add(i, int64_t{1}), n, def_m, sel_m, arg_op);
    } else if (al_equal(opstr, "h.const") && al_is_pair(args)) {
      const auto atag = xa_air_v_op_tag(al_nth(int64_t{0}, args));
      if (al_eq(atag, al_sym("imm-nil"))) {
        return xa_air_opt_l_scan_pred_selects(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          al_put(def_m, d0, al_list(al_sym("const-nil"))),
          sel_m,
          arg_op
        );
      } else if (al_eq(atag, al_sym("imm-t")) ||
        al_eq(atag, al_sym("imm-sym")) ||
        al_eq(atag, al_sym("imm-i")) ||
        al_eq(atag, al_sym("imm-f")) ||
        al_eq(atag, al_sym("imm-str")) ||
        al_eq(atag, al_sym("imm-data"))) {
        return xa_air_opt_l_scan_pred_selects(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          al_put(def_m, d0, al_list(al_sym("const-non-nil"))),
          sel_m,
          arg_op
        );
      } else {
        return xa_air_opt_l_scan_pred_selects(insts, al_fx_add(i, int64_t{1}), n, def_m, sel_m, arg_op);
      }
    } else if (al_equal(opstr, "l.tag")) {
      return xa_air_opt_l_scan_pred_selects(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        al_put(def_m, d0, al_list(al_sym("const-non-nil"))),
        sel_m,
        arg_op
      );
    } else if (al_equal(opstr, "l.select") &&
      al_is_pair(args) &&
      al_is_pair(al_tail(args)) &&
      al_is_pair(al_tail(al_tail(args)))) {
      const auto c_op = al_nth(int64_t{0}, args);
      const auto tk = xa_air_opt_val_kind(al_nth(int64_t{1}, args), def_m);
      const auto fk = xa_air_opt_val_kind(al_nth(int64_t{2}, args), def_m);
      const auto nsel = [&]() -> AlVal {
        if (al_eq(xa_air_v_op_tag(c_op), al_sym("var")) &&
          (!al_is_null(tk)) &&
          (!al_is_null(fk)) &&
          (!(al_eq(tk, fk)))) {
          return al_put(sel_m, d0, al_list(c_op, al_eq(tk, al_sym("k-non-nil"))));
        } else {
          return sel_m;
        }
      }();
      return xa_air_opt_l_scan_pred_selects(insts, al_fx_add(i, int64_t{1}), n, def_m, nsel, arg_op);
    } else {
      return xa_air_opt_l_scan_pred_selects(insts, al_fx_add(i, int64_t{1}), n, def_m, sel_m, arg_op);
    }
  }
}

/// Follows chains of parameterless passthrough-jump blocks (up to 32 hops, cycle-guarded) to the final 'blk-ref.
[[nodiscard]] AlVal xa_air_opt_l_resolve_blkref(auto bref, auto pt_m, auto visited, auto steps) {
  if ((steps >= int64_t{32}) || (!(al_is_pair(bref) && al_eq(al_head(bref), al_sym("blk-ref"))))) {
    return bref;
  } else {
    const auto bname = al_nth(int64_t{1}, bref);
    const auto bargs = al_nth(int64_t{2}, bref);
    if ((!al_is_null(bargs)) || al_has(visited, bname)) {
      return bref;
    } else {
      const auto tgt = al_get(pt_m, bname);
      if (al_is_null(tgt)) {
        return bref;
      } else {
        return xa_air_opt_l_resolve_blkref(
          tgt,
          pt_m,
          al_put(visited, bname, true),
          al_fx_add(steps, int64_t{1})
        );
      }
    }
  }
}

/// Threads passthrough targets inside a single 'blk-ref or 'sw-arm operand.
[[nodiscard]] AlVal xa_air_opt_l_thread_op(auto opnd, auto pt_m) {
  if (!al_is_pair(opnd)) {
    return al_cons(opnd, nullptr);
  } else {
    const auto tag = al_head(opnd);
    if (al_eq(tag, al_sym("blk-ref"))) {
      const auto res = xa_air_opt_l_resolve_blkref(opnd, pt_m, AlMap{}, int64_t{0});
      return al_cons(res, (!(al_eq(res, opnd))));
    } else if (al_eq(tag, al_sym("sw-arm"))) {
      const auto bref = al_nth(int64_t{2}, opnd);
      const auto res = xa_air_opt_l_resolve_blkref(bref, pt_m, AlMap{}, int64_t{0});
      if (al_eq(res, bref)) {
        return al_cons(opnd, nullptr);
      } else {
        return al_cons(al_list(al_sym("sw-arm"), al_nth(int64_t{1}, opnd), res), true);
      }
    } else {
      return al_cons(opnd, nullptr);
    }
  }
}

/// Threads passthrough targets across an operand list for terminators or h.case instructions.
[[nodiscard]] AlVal xa_air_opt_l_thread_ops(auto ops, auto pt_m, auto acc, auto chg) {
  if (al_is_null(ops)) {
    return al_cons(al_reverse(acc), chg);
  } else {
    const auto r = xa_air_opt_l_thread_op(al_head(ops), pt_m);
    return xa_air_opt_l_thread_ops(
      al_tail(ops),
      pt_m,
      al_cons(al_head(r), acc),
      al_or(chg, [&]() -> AlVal { return al_tail(r); })
    );
  }
}

/// Threads one `br` arm passing branch condition `cname` (known `truth-p` on this arm) into a `b1-direct` cbr block.
[[nodiscard]] AlVal xa_air_opt_l_thread_br_arm(auto bref, auto cname, auto truth_p, auto pt_m, auto cbr_m) {
  if (!(al_eq(xa_air_v_op_tag(bref), al_sym("blk-ref")))) {
    return al_cons(bref, nullptr);
  } else {
    const auto bname = xa_air_v_op_arg1(bref);
    const auto bargs = xa_air_v_op_arg2(bref);
    if (al_is_pair(bargs) &&
      al_is_null(al_tail(bargs)) &&
      al_eq(xa_air_v_op_tag(al_head(bargs)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_head(bargs)), cname)) {
      const auto cbr = al_get(cbr_m, bname);
      if ((!al_is_null(cbr)) && al_eq(al_nth(int64_t{0}, cbr), al_sym("b1-direct"))) {
        const auto raw = al_if(al_truthy(truth_p), [&]() { return al_nth(int64_t{1}, cbr); }, [&]() { return al_nth(int64_t{2}, cbr); });
        const auto res = al_if((al_len(pt_m) == int64_t{0}), [&]() { return raw; }, [&]() { return xa_air_opt_l_resolve_blkref(raw, pt_m, AlMap{}, int64_t{0}); });
        return al_cons(res, true);
      } else {
        return al_cons(bref, nullptr);
      }
    } else {
      return al_cons(bref, nullptr);
    }
  }
}

/// Rewrites a jump passing a b1 or boolean-selected val, or a br arm passing its own condition, into a cbr-m join block.
[[nodiscard]] AlVal xa_air_opt_l_thread_cbr_term(auto term, auto insts, auto pt_m, auto cbr_m) {
  if (al_is_null(term) || (al_len(cbr_m) == int64_t{0})) {
    return al_cons(term, nullptr);
  } else {
    const auto top = al_str(xa_air_term_op(term));
    const auto targs = xa_air_term_args(term);
    if (al_equal(top, "br") &&
      al_is_pair(targs) &&
      al_is_pair(al_tail(targs)) &&
      al_is_pair(al_tail(al_tail(targs))) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, targs)), al_sym("var"))) {
      const auto cname = xa_air_v_op_arg1(al_nth(int64_t{0}, targs));
      const auto tr = xa_air_opt_l_thread_br_arm(al_nth(int64_t{1}, targs), cname, true, pt_m, cbr_m);
      const auto fr = xa_air_opt_l_thread_br_arm(al_nth(int64_t{2}, targs), cname, nullptr, pt_m, cbr_m);
      if (al_truthy(al_tail(tr)) || al_truthy(al_tail(fr))) {
        return al_cons(xa_air_mk_term(
          "br",
          al_list(al_nth(int64_t{0}, targs), al_head(tr), al_head(fr)),
          xa_air_term_src(term),
          xa_air_term_attrs(term)
        ), true);
      } else {
        return al_cons(term, nullptr);
      }
    } else if (!(al_equal(top, "jump") &&
      al_is_pair(targs) &&
      al_is_null(al_tail(targs)) &&
      al_eq(xa_air_v_op_tag(al_head(targs)), al_sym("blk-ref")))) {
      return al_cons(term, nullptr);
    } else {
      const auto bref = al_head(targs);
      const auto bname = xa_air_v_op_arg1(bref);
      const auto bargs = xa_air_v_op_arg2(bref);
      const auto cbr = al_if((al_is_pair(bargs) && al_is_null(al_tail(bargs))), [&]() { return al_get(cbr_m, bname); }, [&]() { return nullptr; });
      if (al_is_null(cbr)) {
        return al_cons(term, nullptr);
      } else {
        const auto arg_op = al_head(bargs);
        const auto ckind = al_nth(int64_t{0}, cbr);
        const auto t_ref0 = al_nth(int64_t{1}, cbr);
        const auto f_ref0 = al_nth(int64_t{2}, cbr);
        const auto t_ref = al_if((al_len(pt_m) == int64_t{0}), [&]() { return t_ref0; }, [&]() { return xa_air_opt_l_resolve_blkref(t_ref0, pt_m, AlMap{}, int64_t{0}); });
        const auto f_ref = al_if((al_len(pt_m) == int64_t{0}), [&]() { return f_ref0; }, [&]() { return xa_air_opt_l_resolve_blkref(f_ref0, pt_m, AlMap{}, int64_t{0}); });
        if (!(al_eq(xa_air_v_op_tag(arg_op), al_sym("var")))) {
          return al_cons(term, nullptr);
        } else if (al_eq(ckind, al_sym("b1-direct"))) {
          return al_cons(xa_air_mk_term(
            "br",
            al_list(arg_op, t_ref, f_ref),
            xa_air_term_src(term),
            xa_air_term_attrs(term)
          ), true);
        } else {
          const auto si = xa_air_opt_l_scan_pred_selects(
            insts,
            int64_t{0},
            al_len(insts),
            AlMap{},
            AlMap{},
            arg_op
          );
          const auto want_non_nil_for_t = al_eq(ckind, al_sym("val-not-nil"));
          if (al_is_null(si)) {
            return al_cons(term, nullptr);
          } else if (al_eq(si, al_sym("nil-val")) || al_eq(si, al_sym("non-nil-val"))) {
            const auto target = al_if(al_eq(al_eq(si, al_sym("non-nil-val")), want_non_nil_for_t), [&]() { return t_ref; }, [&]() { return f_ref; });
            return al_cons(xa_air_mk_term("jump", al_list(target), xa_air_term_src(term), xa_air_term_attrs(term)), true);
          } else {
            const auto flag_op = al_nth(int64_t{0}, si);
            const auto flag_to_t = al_eq(al_nth(int64_t{1}, si), want_non_nil_for_t);
            return al_cons(xa_air_mk_term(
              "br",
              al_list(
                flag_op,
                al_if(al_truthy(flag_to_t), [&]() { return t_ref; }, [&]() { return f_ref; }),
                al_if(al_truthy(flag_to_t), [&]() { return f_ref; }, [&]() { return t_ref; })
              ),
              xa_air_term_src(term),
              xa_air_term_attrs(term)
            ), true);
          }
        }
      }
    }
  }
}

/// Applies conditional-branch threading first and falls back to passthrough threading on jump/br/switch terminators.
[[nodiscard]] AlVal xa_air_opt_l_thread_term(auto term, auto insts, auto pt_m, auto cbr_m) {
  if (al_is_null(term)) {
    return al_cons(nullptr, nullptr);
  } else {
    const auto cr = xa_air_opt_l_thread_cbr_term(term, insts, pt_m, cbr_m);
    const auto t1 = al_head(cr);
    const auto cchg = al_tail(cr);
    if (!al_is_null(cchg)) {
      return al_cons(xa_air_opt_collapse_same_br(t1), true);
    } else {
      const auto opstr = al_str(xa_air_term_op(t1));
      if ((al_len(pt_m) > int64_t{0}) &&
        (al_equal(opstr, "jump") || al_equal(opstr, "br") || al_equal(opstr, "switch"))) {
        const auto r = xa_air_opt_l_thread_ops(xa_air_term_args(t1), pt_m, nullptr, nullptr);
        if (al_is_null(al_tail(r))) {
          return al_cons(t1, nullptr);
        } else {
          const auto nt = xa_air_mk_term(
            xa_air_term_op(t1),
            al_head(r),
            xa_air_term_src(t1),
            xa_air_term_attrs(t1)
          );
          return al_cons(al_if(al_equal(opstr, "br"), [&]() { return xa_air_opt_collapse_same_br(nt); }, [&]() { return nt; }), true);
        }
      } else {
        return al_cons(t1, nullptr);
      }
    }
  }
}

/// Threads passthrough block references embedded inside h.case instructions within a block.
[[nodiscard]] AlVal xa_air_opt_l_thread_insts(auto insts, auto i, auto n, auto pt_m, auto acc, auto chg) {
  if ((i >= n) || (al_len(pt_m) == int64_t{0})) {
    if (al_is_null(chg) || (al_len(pt_m) == int64_t{0})) {
      return al_cons(insts, nullptr);
    } else {
      return al_cons(xa_air_list_to_vec(al_reverse(acc)), chg);
    }
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op = xa_air_inst_op(ins);
    const auto ir = [&]() -> AlVal {
      if (al_equal(op, "h.case") || al_eq(op, al_sym("h.case"))) {
        const auto r = xa_air_opt_l_thread_ops(xa_air_inst_args(ins), pt_m, nullptr, nullptr);
        if (al_is_null(al_tail(r))) {
          return al_cons(ins, nullptr);
        } else {
          return al_cons(xa_air_mk_inst(
            xa_air_inst_dsts(ins),
            op,
            al_head(r),
            xa_air_inst_facts(ins),
            xa_air_inst_src(ins),
            xa_air_inst_attrs(ins)
          ), true);
        }
      } else {
        return al_cons(ins, nullptr);
      }
    }();
    return xa_air_opt_l_thread_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      pt_m,
      al_cons(al_head(ir), acc),
      al_or(chg, [&]() -> AlVal { return al_tail(ir); })
    );
  }
}

/// Applies instruction (optional h.case scan) and terminator jump threading across every block in a function.
[[nodiscard]] AlVal xa_air_opt_l_thread_blks_opt(auto blocks, auto b, auto nb, auto pt_m, auto cbr_m, auto scan_insts_p, auto acc, auto chg) {
  if (b >= nb) {
    return al_cons(xa_air_list_to_vec(al_reverse(acc)), chg);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto insts = xa_air_blk_insts(blk);
    const auto ir = al_if(al_truthy(scan_insts_p), [&]() { return xa_air_opt_l_thread_insts(insts, int64_t{0}, al_len(insts), pt_m, nullptr, nullptr); }, [&]() { return al_cons(insts, nullptr); });
    const auto tr = xa_air_opt_l_thread_term(xa_air_blk_term(blk), insts, pt_m, cbr_m);
    const auto bchg = al_or(al_tail(ir), [&]() -> AlVal { return al_tail(tr); });
    const auto nblk = [&]() -> AlVal {
      if (al_is_null(bchg)) {
        return blk;
      } else {
        return xa_air_mk_blk(
          xa_air_blk_id(blk),
          xa_air_blk_name(blk),
          xa_air_blk_params(blk),
          al_head(ir),
          al_head(tr),
          xa_air_blk_attrs(blk)
        );
      }
    }();
    return xa_air_opt_l_thread_blks_opt(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      pt_m,
      cbr_m,
      scan_insts_p,
      al_cons(nblk, acc),
      al_or(chg, [&]() -> AlVal { return bchg; })
    );
  }
}

/// Applies instruction and terminator jump threading across every block in a function.
[[nodiscard]] AlVal xa_air_opt_l_thread_blks(auto blocks, auto b, auto nb, auto pt_m, auto cbr_m, auto acc, auto chg) {
  return xa_air_opt_l_thread_blks_opt(blocks, b, nb, pt_m, cbr_m, true, acc, chg);
}

/// Orchestrates AIR-L passthrough and boolean-select conditional jump threading, optionally skipping h.case scans.
[[nodiscard]] AlVal xa_air_opt_l_jump_thread_core_opt(auto blocks, auto scan_insts_p) {
  const auto nb = al_len(blocks);
  const auto maps = xa_air_opt_l_pt_cbr_maps(blocks, nb);
  const auto pt_m = al_head(maps);
  const auto cbr_m = al_tail(maps);
  if ((al_len(pt_m) == int64_t{0}) && (al_len(cbr_m) == int64_t{0})) {
    return al_cons(blocks, nullptr);
  } else {
    return xa_air_opt_l_thread_blks_opt(
      blocks,
      int64_t{0},
      nb,
      pt_m,
      cbr_m,
      scan_insts_p,
      nullptr,
      nullptr
    );
  }
}

/// Orchestrates AIR-L passthrough and boolean-select conditional jump threading over a block vector.
[[nodiscard]] AlVal xa_air_opt_l_jump_thread_core(auto blocks) {
  return xa_air_opt_l_jump_thread_core_opt(blocks, true);
}

/// Standalone AIR-L jump-threading pass on a function.
[[nodiscard]] AlVal xa_air_opt_l_jump_thread(auto fn) {
  const auto tr = xa_air_opt_l_jump_thread_core(xa_air_fn_blocks(fn));
  if (al_is_null(al_tail(tr))) {
    return fn;
  } else {
    return xa_air_opt_rebuild_fn(fn, al_head(tr));
  }
}

/// Combined AIR-L CFG cleanup pass: jump threading -> unreachable block pruning -> reverse-RPO DCE.
[[nodiscard]] AlVal xa_air_opt_l_cfg_dce(auto fn) {
  const auto blocks0 = xa_air_fn_blocks(fn);
  const auto blkidx0 = xa_air_fn_blkidx(fn);
  const auto tr = xa_air_opt_l_jump_thread_core(blocks0);
  const auto pr = xa_air_opt_prune_unreachable_core(al_head(tr), blkidx0);
  const auto dr = xa_air_opt_dce_core(al_nth(int64_t{0}, pr), al_nth(int64_t{1}, pr));
  if (al_truthy(al_tail(tr)) || al_truthy(al_nth(int64_t{2}, pr)) || al_truthy(al_tail(dr))) {
    return xa_air_opt_rebuild_fn(fn, al_head(dr));
  } else {
    return fn;
  }
}

/// True for FFI runtime calls that enforce the Tier-1 `sandbox == 2` trap on entry and never mutate TC[sandbox].
[[nodiscard]] AlVal xa_air_opt_l_sbpos_rt_gated_p(auto rtn) {
  return (al_equal(rtn, "rt_ffi_find_json_special") ||
    al_equal(rtn, "rt_ffi_skip_json_ws") ||
    al_equal(rtn, "rt_ffi_span_eq") ||
    al_equal(rtn, "rt_ffi_memeq") ||
    al_equal(rtn, "rt_ffi_copy_at") ||
    al_equal(rtn, "rt_ffi_memcpy") ||
    al_equal(rtn, "rt_ffi_memset") ||
    al_equal(rtn, "rt_ffi_read_u8") ||
    al_equal(rtn, "rt_ffi_write_u8") ||
    al_equal(rtn, "rt_ffi_read_i64") ||
    al_equal(rtn, "rt_ffi_read_i64_fx") ||
    al_equal(rtn, "rt_ffi_write_i64") ||
    al_equal(rtn, "rt_ffi_read_i32") ||
    al_equal(rtn, "rt_ffi_read_u32") ||
    al_equal(rtn, "rt_ffi_write_i32") ||
    al_equal(rtn, "rt_ffi_read_u32_be") ||
    al_equal(rtn, "rt_ffi_write_u32_be") ||
    al_equal(rtn, "rt_ffi_read_u64_be") ||
    al_equal(rtn, "rt_ffi_write_u64_be") ||
    al_equal(rtn, "rt_ffi_read_f64") ||
    al_equal(rtn, "rt_ffi_write_f64") ||
    al_equal(rtn, "rt_ffi_read_f32") ||
    al_equal(rtn, "rt_ffi_write_f32") ||
    al_equal(rtn, "rt_ffi_f64_dot_ptr_u") ||
    al_equal(rtn, "rt_ffi_parse_f64_to") ||
    al_equal(rtn, "rt_ffi_scan_copy_json_str") ||
    al_equal(rtn, "rt_ffi_parse_i64_to") ||
    al_equal(rtn, "rt_ffi_read_leb128_to") ||
    al_equal(rtn, "rt_ffi_read_zigzag_to") ||
    al_equal(rtn, "rt_ffi_read_zigzag_array") ||
    al_equal(rtn, "rt_ffi_write_leb128") ||
    al_equal(rtn, "rt_ffi_write_zigzag") ||
    al_equal(rtn, "rt_ffi_write_zigzag_from") ||
    al_equal(rtn, "rt_ffi_write_zigzag_array") ||
    al_equal(rtn, "rt_ffi_write_bytes") ||
    al_equal(rtn, "rt_ffi_write_i64_dec"));
}

/// True for verified call.rt targets that cannot mutate TC[sandbox] (Tier-1 FFI, read-only scan/string, pure numeric).
[[nodiscard]] AlVal xa_air_opt_l_sbpos_rt_pure_p(auto rtn) {
  return al_or(
    xa_air_opt_l_sbpos_rt_gated_p(rtn),
    [&]() -> AlVal {
      return (al_equal(rtn, "rt_b_bytes_find_json_special") ||
        al_equal(rtn, "rt_b_bytes_skip_json_ws") ||
        al_equal(rtn, "rt_b_bytes_find_byte") ||
        al_equal(rtn, "rt_b_bytes_find_byte_in") ||
        al_equal(rtn, "rt_b_bytes_find_html_special") ||
        al_equal(rtn, "rt_b_bytes_u32_at") ||
        al_equal(rtn, "rt_b_string_eq_at") ||
        al_equal(rtn, "rt_b_char_code_at") ||
        al_equal(rtn, "rt_add2") ||
        al_equal(rtn, "rt_sub2") ||
        al_equal(rtn, "rt_mul2") ||
        al_equal(rtn, "rt_add2_fold") ||
        al_equal(rtn, "rt_sub2_fold") ||
        al_equal(rtn, "rt_mul2_fold") ||
        al_equal(rtn, "rt_b_lt") ||
        al_equal(rtn, "rt_b_le") ||
        al_equal(rtn, "rt_b_gt") ||
        al_equal(rtn, "rt_b_ge") ||
        al_equal(rtn, "rt_b_eq") ||
        al_equal(rtn, "rt_f64_unbox"));
    }
  );
}

/// Allowlist of non-call AIR-L/AIR-H instructions that cannot mutate TC[sandbox] (all stores/calls clear by default).
[[nodiscard]] AlVal xa_air_opt_l_sbpos_safe_op_p(auto op) {
  if (al_len(op) < int64_t{3}) {
    return nullptr;
  } else {
    const auto c0 = al_at_c<0>(op);
    const auto c2 = al_at_c<2>(op);
    if (c0 == int64_t{104}) {
      return (al_equal(op, "h.const") ||
        al_equal(op, "h.refine") ||
        al_equal(op, "h.check") ||
        al_equal(op, "h.is") ||
        al_equal(op, "h.copy"));
    } else if (!(c0 == int64_t{108})) {
      return nullptr;
    } else if (c2 == int64_t{97}) {
      return (al_equal(op, "l.add") || al_equal(op, "l.add.ovf") || al_equal(op, "l.and"));
    } else if (c2 == int64_t{98}) {
      return (al_equal(op, "l.bits.f64") || al_equal(op, "l.bitcast") || al_equal(op, "l.bswap"));
    } else if (c2 == int64_t{99}) {
      return (al_equal(op, "l.copy") ||
        al_equal(op, "l.clz") ||
        al_equal(op, "l.ctz") ||
        al_equal(op, "l.cvt.f64.f32") ||
        al_equal(op, "l.cvt.f32.f64") ||
        al_equal(op, "l.cvt.f64.i64") ||
        al_equal(op, "l.cvt.i64.f64"));
    } else if (c2 == int64_t{101}) {
      return al_equal(op, "l.eq");
    } else if (c2 == int64_t{102}) {
      return (al_equal(op, "l.fix.word") ||
        al_equal(op, "l.fadd") ||
        al_equal(op, "l.fsub") ||
        al_equal(op, "l.fmul") ||
        al_equal(op, "l.fdiv") ||
        al_equal(op, "l.feq") ||
        al_equal(op, "l.flt") ||
        al_equal(op, "l.fle") ||
        al_equal(op, "l.fgt") ||
        al_equal(op, "l.fge") ||
        al_equal(op, "l.fne") ||
        al_equal(op, "l.f64.to.i64") ||
        al_equal(op, "l.f64.bits") ||
        al_equal(op, "l.fmin") ||
        al_equal(op, "l.fmax") ||
        al_equal(op, "l.fcmp") ||
        al_equal(op, "l.fsqrt") ||
        al_equal(op, "l.fma") ||
        al_equal(op, "l.fmsub"));
    } else if (c2 == int64_t{103}) {
      return (al_equal(op, "l.gt") || al_equal(op, "l.ge"));
    } else if (c2 == int64_t{105}) {
      return (al_equal(op, "l.i64.to.ptr") || al_equal(op, "l.i64.to.f64"));
    } else if (c2 == int64_t{108}) {
      return (al_equal(op, "l.load") ||
        al_equal(op, "l.loadx") ||
        al_equal(op, "l.load.imm") ||
        al_equal(op, "l.lt") ||
        al_equal(op, "l.le"));
    } else if (c2 == int64_t{109}) {
      return (al_equal(op, "l.mul") || al_equal(op, "l.mul.ovf") || al_equal(op, "l.memcpy"));
    } else if (c2 == int64_t{110}) {
      return (al_equal(op, "l.ne") ||
        al_equal(op, "l.neg") ||
        al_equal(op, "l.not") ||
        al_equal(op, "l.nop"));
    } else if (c2 == int64_t{111}) {
      return al_equal(op, "l.or");
    } else if (c2 == int64_t{112}) {
      return (al_equal(op, "l.ptr.to.i64") || al_equal(op, "l.popcnt"));
    } else if (c2 == int64_t{115}) {
      return (al_equal(op, "l.sub") ||
        al_equal(op, "l.sub.ovf") ||
        al_equal(op, "l.shl") ||
        al_equal(op, "l.shr") ||
        al_equal(op, "l.sar") ||
        al_equal(op, "l.select") ||
        al_equal(op, "l.sext") ||
        al_equal(op, "l.store") ||
        al_equal(op, "l.storex"));
    } else if (c2 == int64_t{116}) {
      return (al_equal(op, "l.tag") || al_equal(op, "l.tc.load") || al_equal(op, "l.trunc"));
    } else if (c2 == int64_t{117}) {
      return (al_equal(op, "l.untag") ||
        al_equal(op, "l.ult") ||
        al_equal(op, "l.ule") ||
        al_equal(op, "l.ugt") ||
        al_equal(op, "l.uge"));
    } else if (c2 == int64_t{118}) {
      return al_equal(op, "l.val.bits");
    } else if (c2 == int64_t{120}) {
      return al_equal(op, "l.xor");
    } else if (c2 == int64_t{122}) {
      return al_equal(op, "l.zext");
    } else {
      return nullptr;
    }
  }
}

/// True when an instruction is a canonical unindexed `(l.tc.load (type i64) (sym sandbox))` with no special attrs.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_tc_sb_p(auto op, auto args, auto attrs) {
  return (al_equal(op, "l.tc.load") &&
    al_is_null(attrs) &&
    al_is_pair(args) &&
    al_is_pair(al_tail(args)) &&
    al_is_null(al_tail(al_tail(args))) &&
    al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-type")) &&
    al_equal(al_str(xa_air_v_op_arg1(al_head(args))), "i64") &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, args)), al_sym("imm-sym")) &&
    al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{1}, args))), "sandbox"));
}

/// Returns the SSA var name when `args` holds one `'var` and one `(imm-i want)` in either order, else nil.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_var_imm(auto args, auto want) {
  if (al_is_pair(args) && al_is_pair(al_tail(args)) && al_is_null(al_tail(al_tail(args)))) {
    const auto a = al_head(args);
    const auto b = al_nth(int64_t{1}, args);
    if (al_eq(xa_air_v_op_tag(a), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(b), al_sym("imm-i")) &&
      al_equal(xa_air_v_op_arg1(b), want)) {
      return xa_air_v_op_arg1(a);
    } else if (al_eq(xa_air_v_op_tag(b), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(a), al_sym("imm-i")) &&
      al_equal(xa_air_v_op_arg1(a), want)) {
      return xa_air_v_op_arg1(b);
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Returns the SSA var name `v` for `(l.gt v (i 0))` or `(l.lt (i 0) v)`, else nil.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_gt0_var(auto op, auto args) {
  if (al_is_pair(args) && al_is_pair(al_tail(args)) && al_is_null(al_tail(al_tail(args)))) {
    const auto a = al_head(args);
    const auto b = al_nth(int64_t{1}, args);
    if (al_equal(op, "l.gt") &&
      al_eq(xa_air_v_op_tag(a), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(b), al_sym("imm-i")) &&
      al_equal(xa_air_v_op_arg1(b), int64_t{0})) {
      return xa_air_v_op_arg1(a);
    } else if (al_equal(op, "l.lt") &&
      al_eq(xa_air_v_op_tag(a), al_sym("imm-i")) &&
      al_equal(xa_air_v_op_arg1(a), int64_t{0}) &&
      al_eq(xa_air_v_op_tag(b), al_sym("var"))) {
      return xa_air_v_op_arg1(b);
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Extracts an SSA var name from `(nth k args)` when the operand is `'var`, else nil. Used to record proven
/// non-null pointer slots on return from verified FFI runtime calls.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_nth_var_name(auto args, auto k) {
  const auto n = xa_list_len(args);
  if (k < n) {
    const auto a = al_nth(k, args);
    if ((!al_is_null(a)) && al_eq(xa_air_v_op_tag(a), al_sym("var"))) {
      return xa_air_v_op_arg1(a);
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Puts `v` into `m` when `v` is non-nil; returns `m` unchanged otherwise.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_maybe_put(auto m, auto v) {
  if (al_is_null(v)) {
    return m;
  } else {
    return al_put(m, v, true);
  }
}

/// Records proven (val.bits p) > 0 on canonical user-space platforms (< 2^63); never populate with weaker !=0 facts pointer arguments guaranteed on normal return from verified FFI runtime calls.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_rt_nz_args(auto rtn, auto args, [[maybe_unused]] auto zero_m, auto nz_m) {
  const auto a1 = al_if(al_is_pair(al_tail(args)), [&]() { return al_nth(int64_t{1}, args); }, [&]() { return nullptr; });
  const auto p1 = al_if(((!al_is_null(a1)) && al_eq(xa_air_v_op_tag(a1), al_sym("var"))), [&]() { return xa_air_v_op_arg1(a1); }, [&]() { return nullptr; });
  if (al_is_null(p1)) {
    return nz_m;
  } else if (al_equal(rtn, "rt_ffi_find_json_special") ||
    al_equal(rtn, "rt_ffi_skip_json_ws") ||
    al_equal(rtn, "rt_ffi_span_eq") ||
    al_equal(rtn, "rt_ffi_memset")) {
    return al_put(nz_m, p1, true);
  } else if (al_equal(rtn, "rt_ffi_memcpy")) {
    const auto m1 = al_put(nz_m, p1, true);
    const auto a2 = al_if(al_is_pair(al_tail(al_tail(args))), [&]() { return al_nth(int64_t{2}, args); }, [&]() { return nullptr; });
    if ((!al_is_null(a2)) && al_eq(xa_air_v_op_tag(a2), al_sym("var"))) {
      return al_put(m1, xa_air_v_op_arg1(a2), true);
    } else {
      return m1;
    }
  } else if (al_equal(rtn, "rt_ffi_copy_at") ||
    al_equal(rtn, "rt_ffi_memeq") ||
    al_equal(rtn, "rt_ffi_write_zigzag_from") ||
    al_equal(rtn, "rt_ffi_write_zigzag_array")) {
    const auto m1 = al_put(nz_m, p1, true);
    const auto a3 = al_if((al_is_pair(al_tail(al_tail(args))) && al_is_pair(al_tail(al_tail(al_tail(args))))), [&]() { return al_nth(int64_t{3}, args); }, [&]() { return nullptr; });
    if ((!al_is_null(a3)) && al_eq(xa_air_v_op_tag(a3), al_sym("var"))) {
      return al_put(m1, xa_air_v_op_arg1(a3), true);
    } else {
      return m1;
    }
  } else if (al_equal(rtn, "rt_ffi_scan_copy_json_str") ||
    al_equal(rtn, "rt_ffi_parse_i64_to") ||
    al_equal(rtn, "rt_ffi_parse_f64_to") ||
    al_equal(rtn, "rt_ffi_read_leb128_to") ||
    al_equal(rtn, "rt_ffi_read_zigzag_to") ||
    al_equal(rtn, "rt_ffi_read_zigzag_array")) {
    const auto m1 = al_put(nz_m, p1, true);
    return xa_air_opt_l_sbpos_maybe_put(m1, xa_air_opt_l_sbpos_nth_var_name(args, int64_t{4}));
  } else if (al_equal(rtn, "rt_ffi_read_u8") ||
    al_equal(rtn, "rt_ffi_write_u8") ||
    al_equal(rtn, "rt_ffi_read_i64") ||
    al_equal(rtn, "rt_ffi_read_i64_fx") ||
    al_equal(rtn, "rt_ffi_write_i64") ||
    al_equal(rtn, "rt_ffi_read_i32") ||
    al_equal(rtn, "rt_ffi_read_u32") ||
    al_equal(rtn, "rt_ffi_write_i32") ||
    al_equal(rtn, "rt_ffi_read_u32_be") ||
    al_equal(rtn, "rt_ffi_write_u32_be") ||
    al_equal(rtn, "rt_ffi_read_u64_be") ||
    al_equal(rtn, "rt_ffi_write_u64_be") ||
    al_equal(rtn, "rt_ffi_read_f64") ||
    al_equal(rtn, "rt_ffi_write_f64") ||
    al_equal(rtn, "rt_ffi_read_f32") ||
    al_equal(rtn, "rt_ffi_write_f32") ||
    al_equal(rtn, "rt_ffi_write_leb128") ||
    al_equal(rtn, "rt_ffi_write_zigzag") ||
    al_equal(rtn, "rt_ffi_write_bytes") ||
    al_equal(rtn, "rt_ffi_write_i64_dec") ||
    al_equal(rtn, "rt_ffi_ptr_add")) {
    return al_put(nz_m, p1, true);
  } else {
    return nz_m;
  }
}

/// True when a `call.rt` target is verified to return a tagged fixnum on every normal-return path.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_rt_fix_ret_p(auto rtn) {
  return (al_equal(rtn, "rt_ffi_read_u8") ||
    al_equal(rtn, "rt_ffi_read_i64_fx") ||
    al_equal(rtn, "rt_ffi_read_i32") ||
    al_equal(rtn, "rt_ffi_read_u32") ||
    al_equal(rtn, "rt_ffi_read_u32_be") ||
    al_equal(rtn, "rt_ffi_scan_copy_json_str") ||
    al_equal(rtn, "rt_ffi_parse_i64_to") ||
    al_equal(rtn, "rt_ffi_parse_f64_to") ||
    al_equal(rtn, "rt_ffi_read_leb128_to") ||
    al_equal(rtn, "rt_ffi_read_zigzag_to") ||
    al_equal(rtn, "rt_ffi_read_zigzag_array") ||
    al_equal(rtn, "rt_ffi_write_leb128") ||
    al_equal(rtn, "rt_ffi_write_zigzag") ||
    al_equal(rtn, "rt_ffi_write_zigzag_from") ||
    al_equal(rtn, "rt_ffi_write_zigzag_array") ||
    al_equal(rtn, "rt_ffi_write_bytes") ||
    al_equal(rtn, "rt_ffi_write_i64_dec") ||
    al_equal(rtn, "rt_ffi_find_json_special") ||
    al_equal(rtn, "rt_ffi_skip_json_ws"));
}

/// True when operand `opnd` is a proven fixnum SSA variable under `fix-v` (raw `'imm-i` immediates are never
/// treated as tagged `val` fixnums, preventing any unboxed-immediate confusion on `l.select` or block edges).
[[nodiscard]] AlVal xa_air_opt_l_sbpos_op_is_fix_p(auto opnd, [[maybe_unused]] auto ptype, auto fix_v) {
  return (al_eq(xa_air_v_op_tag(opnd), al_sym("var")) && al_has(fix_v, xa_air_v_op_arg1(opnd)));
}

/// True for instruction forms that introduce a fresh provably-fix-tagged value: `l.fix.word`, any
/// instruction whose refinement facts already carry the "fix" bit, fixnum `h.const` / copy / refine / select,
/// or single-dst `call.rt` to a runtime routine proven to always return a tagged fixnum on normal return.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_def_adds_fix_p(auto op, auto ins, auto fix_v) {
  if (al_equal(op, "l.fix.word")) {
    return true;
  } else if (al_truthy(xa_air_v_has_fact_p(xa_air_inst_facts(ins), "fix"))) {
    return true;
  } else if (al_equal(op, "h.const")) {
    const auto dsts = xa_air_inst_dsts(ins);
    const auto args = xa_air_inst_args(ins);
    return al_and(
      al_is_pair(dsts),
      [&]() -> AlVal {
        return al_and(
          al_is_null(al_tail(dsts)),
          [&]() -> AlVal {
            return al_and(
              al_is_pair(args),
              [&]() -> AlVal {
                return al_and(
                  al_is_null(al_tail(args)),
                  [&]() -> AlVal {
                    return al_and(
                      al_equal(al_str(xa_air_v_dst_type(al_head(dsts))), "val"),
                      [&]() -> AlVal {
                        return al_and(
                          al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-i")),
                          [&]() -> AlVal {
                            return xa_air_l_fixnum_fits(xa_air_v_op_arg1(al_head(args)));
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
  } else if (al_equal(op, "h.refine") || al_equal(op, "h.copy") || al_equal(op, "l.copy")) {
    const auto args = xa_air_inst_args(ins);
    return (al_is_pair(args) &&
      al_eq(xa_air_v_op_tag(al_head(args)), al_sym("var")) &&
      al_has(fix_v, xa_air_v_op_arg1(al_head(args))));
  } else if (al_equal(op, "l.select")) {
    const auto dsts = xa_air_inst_dsts(ins);
    const auto args = xa_air_inst_args(ins);
    return al_and(
      al_is_pair(dsts),
      [&]() -> AlVal {
        return al_and(
          al_is_null(al_tail(dsts)),
          [&]() -> AlVal {
            return al_and(
              al_is_pair(args),
              [&]() -> AlVal {
                return al_and(
                  al_is_pair(al_tail(args)),
                  [&]() -> AlVal {
                    return al_and(
                      al_is_pair(al_tail(al_tail(args))),
                      [&]() -> AlVal {
                        return [&]() -> AlVal {
                          const auto dty = xa_air_v_dst_type(al_head(dsts));
                          return al_and(
                            al_equal(al_str(dty), "val"),
                            [&]() -> AlVal {
                              return al_and(
                                xa_air_opt_l_sbpos_op_is_fix_p(al_nth(int64_t{1}, args), dty, fix_v),
                                [&]() -> AlVal {
                                  return xa_air_opt_l_sbpos_op_is_fix_p(al_nth(int64_t{2}, args), dty, fix_v);
                                }
                              );
                            }
                          );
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
    );
  } else if (al_equal(op, "call.rt")) {
    const auto args = xa_air_inst_args(ins);
    const auto a0 = al_if(al_is_pair(args), [&]() { return al_head(args); }, [&]() { return nullptr; });
    return al_and(
      (!al_is_null(a0)),
      [&]() -> AlVal {
        return al_and(
          al_eq(xa_air_v_op_tag(a0), al_sym("imm-sym")),
          [&]() -> AlVal {
            return xa_air_opt_l_sbpos_rt_fix_ret_p(al_str(xa_air_v_op_arg1(a0)));
          }
        );
      }
    );
  } else {
    return nullptr;
  }
}

/// Seeds the entry fix-v set from function parameters (block 0's params) that carry the "fix" refinement fact,
/// so closed-world guard-elided `i64`/fixnum params participate in the `(l.gt (l.val.bits p) 0)` fold.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_init_fix_v_params(auto params, auto acc) {
  if (al_is_null(params)) {
    return acc;
  } else {
    const auto p = al_head(params);
    return xa_air_opt_l_sbpos_init_fix_v_params(
      al_tail(params),
      al_if(al_truthy(xa_air_v_has_fact_p(xa_air_v_param_facts(p), "fix")), [&]() { return al_put(acc, xa_air_v_param_name(p), true); }, [&]() { return acc; })
    );
  }
}

/// Unified in-place `!map` prescan over reachable blocks in RPO order, tracking `has-cand` and `has-sb` (`l.tc.load sandbox`).
// local
// !unique: zero_m: !map, vb_m: !map, a7_m: !map, fix_m: !map, nfix_m: !map, gt0_m: !map
[[nodiscard]] AlVal xa_air_opt_l_sbpos_prescan_u(auto rpo, std::vector<AlVal> blocks, auto insts, int64_t i, int64_t ni, auto has_cand, auto has_sb, AlMap zero_m, AlMap vb_m, AlMap a7_m, AlMap fix_m, AlMap nfix_m, AlMap gt0_m) {
  if (i < ni) {
    const auto ins = al_vec_ref(insts, i);
    const auto op0 = xa_air_inst_op(ins);
    const auto op = al_if(al_is_str(op0), [&]() { return op0; }, [&]() { return al_str(op0); });
    const auto c0 = al_if((al_len(op) > int64_t{2}), [&]() { return al_at_c<0>(op); }, [&]() { return int64_t{0}; });
    const auto c2 = al_if((al_len(op) > int64_t{2}), [&]() { return al_at_c<2>(op); }, [&]() { return int64_t{0}; });
    if (!(((c0 == int64_t{104}) && (c2 == int64_t{99})) ||
      ((c0 == int64_t{108}) &&
        ((c2 == int64_t{118}) ||
          (c2 == int64_t{97}) ||
          (c2 == int64_t{101}) ||
          (c2 == int64_t{110}) ||
          (c2 == int64_t{103}) ||
          (c2 == int64_t{108}) ||
          (c2 == int64_t{116}))))) {
      return xa_air_opt_l_sbpos_prescan_u(
        rpo,
        blocks,
        insts,
        al_fx_add(i, int64_t{1}),
        ni,
        has_cand,
        has_sb,
        zero_m,
        vb_m,
        a7_m,
        fix_m,
        nfix_m,
        gt0_m
      );
    } else {
      const auto dsts = xa_air_inst_dsts(ins);
      const auto d0 = al_if((al_is_pair(dsts) && al_is_null(al_tail(dsts))), [&]() { return xa_air_v_dst_name(al_head(dsts)); }, [&]() { return nullptr; });
      const auto args = xa_air_inst_args(ins);
      const auto z_hit = ((!al_is_null(d0)) &&
        (c0 == int64_t{104}) &&
        al_equal(op, "h.const") &&
        al_is_pair(args) &&
        al_is_null(al_tail(args)) &&
        al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-i")) &&
        al_equal(xa_air_v_op_arg1(al_head(args)), int64_t{0}));
      const auto vb_hit = ((!al_is_null(d0)) &&
        (c2 == int64_t{118}) &&
        al_equal(op, "l.val.bits") &&
        al_is_pair(args) &&
        al_is_null(al_tail(args)) &&
        al_eq(xa_air_v_op_tag(al_head(args)), al_sym("var")));
      const AlMap vb1 = al_if(al_truthy(vb_hit), [&]() { return al_put(vb_m, d0, xa_air_v_op_arg1(al_head(args))); }, [&]() { return vb_m; }); // !unique
      const auto a7v = al_if(((!al_is_null(d0)) && (c2 == int64_t{97}) && al_equal(op, "l.and")), [&]() { return xa_air_opt_l_sbpos_var_imm(args, int64_t{7}); }, [&]() { return nullptr; });
      const AlMap a71 = al_if(((!al_is_null(a7v)) && al_has(vb1, a7v)), [&]() { return al_put(a7_m, d0, al_get(vb1, a7v)); }, [&]() { return a7_m; }); // !unique
      const auto eq0v = al_if(((!al_is_null(d0)) && (c2 == int64_t{101}) && al_equal(op, "l.eq")), [&]() { return xa_air_opt_l_sbpos_var_imm(args, int64_t{0}); }, [&]() { return nullptr; });
      const auto fix_val = al_if((!al_is_null(eq0v)), [&]() { return al_get(a71, eq0v); }, [&]() { return nullptr; });
      const auto fix_hit = (!al_is_null(fix_val));
      const auto ne0v = al_if(((!al_is_null(d0)) && (c2 == int64_t{110}) && al_equal(op, "l.ne")), [&]() { return xa_air_opt_l_sbpos_var_imm(args, int64_t{0}); }, [&]() { return nullptr; });
      const auto nfix_val = al_if((!al_is_null(ne0v)), [&]() { return al_get(a71, ne0v); }, [&]() { return nullptr; });
      const auto nfix_hit = (!al_is_null(nfix_val));
      const auto gtv = al_if((((c2 == int64_t{103}) || (c2 == int64_t{108})) && (!al_is_null(d0))), [&]() { return xa_air_opt_l_sbpos_gt0_var(op, args); }, [&]() { return nullptr; });
      const auto sb_hit = al_and(
        (c2 == int64_t{116}),
        [&]() -> AlVal {
          return xa_air_opt_l_sbpos_tc_sb_p(op, args, xa_air_inst_attrs(ins));
        }
      );
      return xa_air_opt_l_sbpos_prescan_u(
        rpo,
        blocks,
        insts,
        al_fx_add(i, int64_t{1}),
        ni,
        al_or(
          has_cand,
          [&]() -> AlVal {
            return al_or(
              sb_hit,
              [&]() -> AlVal {
                return al_or(
                  (!al_is_null(gtv)),
                  [&]() -> AlVal {
                    return al_or(fix_hit, [&]() -> AlVal { return nfix_hit; });
                  }
                );
              }
            );
          }
        ),
        al_or(has_sb, [&]() -> AlVal { return sb_hit; }),
        al_if(al_truthy(z_hit), [&]() { return al_put(zero_m, d0, true); }, [&]() { return zero_m; }),
        vb1,
        a71,
        al_if(al_truthy(fix_hit), [&]() { return al_put(fix_m, d0, fix_val); }, [&]() { return fix_m; }),
        al_if(al_truthy(nfix_hit), [&]() { return al_put(nfix_m, d0, nfix_val); }, [&]() { return nfix_m; }),
        al_if((!al_is_null(gtv)), [&]() { return al_put(gt0_m, d0, gtv); }, [&]() { return gt0_m; })
      );
    }
  } else if (al_is_null(rpo)) {
    return al_list(has_cand, zero_m, vb_m, fix_m, nfix_m, gt0_m, has_sb);
  } else {
    const auto nis = xa_air_blk_insts(al_vec_ref(blocks, al_head(rpo)));
    return xa_air_opt_l_sbpos_prescan_u(
      al_tail(rpo),
      blocks,
      nis,
      int64_t{0},
      al_len(nis),
      has_cand,
      has_sb,
      zero_m,
      vb_m,
      a7_m,
      fix_m,
      nfix_m,
      gt0_m
    );
  }
}

/// Prescans all reachable blocks in RPO order using in-place `!map`s so every SSA def is seen before its uses.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_prescan_rpo(auto rpo, auto blocks, auto has_cand, [[maybe_unused]] auto zero_m, [[maybe_unused]] auto vb_m, [[maybe_unused]] auto a7_m, [[maybe_unused]] auto fix_m, [[maybe_unused]] auto nfix_m, [[maybe_unused]] auto gt0_m) {
  return xa_air_opt_l_sbpos_prescan_u(
    rpo,
    al_narrow<std::vector<AlVal>>(blocks),
    nullptr,
    int64_t{0},
    int64_t{0},
    has_cand,
    nullptr,
    {},
    {},
    {},
    {},
    {},
    {}
  );
}

/// Intersects keys of `ks` against `other`, accumulating matching entries into `acc`.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_map_inter_loop(auto ks, auto other, auto acc) {
  if (al_is_null(ks)) {
    return acc;
  } else {
    const auto k = al_head(ks);
    return xa_air_opt_l_sbpos_map_inter_loop(
      al_tail(ks),
      other,
      al_if(al_has(other, k), [&]() { return al_put(acc, k, true); }, [&]() { return acc; })
    );
  }
}

/// True when every key of the boolean fact map `m1` is in `m2`: one native unsorted merge, no sorted `map-keys`.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_sub_p(auto m1, auto m2) {
  return (al_eq(m1, m2) || (al_len(map_merge(m2, m1)) == al_len(m2)));
}

/// Computes the key intersection of two boolean fact maps (every value is `t`): an operand contained in the other is
/// the result as is; otherwise the smaller map's keys are scanned.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_map_inter(auto m1, auto m2) {
  const auto n1 = al_len(m1);
  const auto n2 = al_len(m2);
  if (al_eq(m1, m2)) {
    return m1;
  } else if ((n1 == int64_t{0}) || (n2 == int64_t{0})) {
    return AlMap{};
  } else if (n1 <= n2) {
    if (al_truthy(xa_air_opt_l_sbpos_sub_p(m1, m2))) {
      return m1;
    } else {
      return xa_air_opt_l_sbpos_map_inter_loop(al_map_keys(m1), m2, AlMap{});
    }
  } else if (al_truthy(xa_air_opt_l_sbpos_sub_p(m2, m1))) {
    return m2;
  } else {
    return xa_air_opt_l_sbpos_map_inter_loop(al_map_keys(m2), m1, AlMap{});
  }
}

/// True when two boolean fact maps contain the exact same key set.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_map_eq_p(auto m1, auto m2) {
  return al_and(
    (al_len(m1) == al_len(m2)),
    [&]() -> AlVal {
      return xa_air_opt_l_sbpos_sub_p(m1, m2);
    }
  );
}

/// Lattice bottom state: nothing known about TC[sandbox] or positive/fixnum SSA values.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_bot() {
  return al_list(nullptr, AlMap{}, AlMap{}, AlMap{}, AlMap{});
}

/// Lattice meet of two dataflow states (`'top` is the identity element).
[[nodiscard]] AlVal xa_air_opt_l_sbpos_meet(auto s1, auto s2) {
  if (al_eq(s1, al_sym("top")) || al_eq(s1, s2)) {
    return s2;
  } else if (al_eq(s2, al_sym("top"))) {
    return s1;
  } else {
    return al_list(
      al_and(al_nth(int64_t{0}, s1), [&]() -> AlVal { return al_nth(int64_t{0}, s2); }),
      xa_air_opt_l_sbpos_map_inter(al_nth(int64_t{1}, s1), al_nth(int64_t{1}, s2)),
      xa_air_opt_l_sbpos_map_inter(al_nth(int64_t{2}, s1), al_nth(int64_t{2}, s2)),
      xa_air_opt_l_sbpos_map_inter(al_nth(int64_t{3}, s1), al_nth(int64_t{3}, s2)),
      xa_air_opt_l_sbpos_map_inter(al_nth(int64_t{4}, s1), al_nth(int64_t{4}, s2))
    );
  }
}

/// Exact structural equality on two concrete dataflow states (for fixpoint convergence).
[[nodiscard]] AlVal xa_air_opt_l_sbpos_state_eq_p(auto s1, auto s2) {
  if (al_eq(s1, s2)) {
    return true;
  } else if (al_eq(s1, al_sym("top")) || al_eq(s2, al_sym("top"))) {
    return nullptr;
  } else {
    return al_and(
      al_eq(al_nth(int64_t{0}, s1), al_nth(int64_t{0}, s2)),
      [&]() -> AlVal {
        return al_and(
          xa_air_opt_l_sbpos_map_eq_p(al_nth(int64_t{1}, s1), al_nth(int64_t{1}, s2)),
          [&]() -> AlVal {
            return al_and(
              xa_air_opt_l_sbpos_map_eq_p(al_nth(int64_t{2}, s1), al_nth(int64_t{2}, s2)),
              [&]() -> AlVal {
                return al_and(
                  xa_air_opt_l_sbpos_map_eq_p(al_nth(int64_t{3}, s1), al_nth(int64_t{3}, s2)),
                  [&]() -> AlVal {
                    return xa_air_opt_l_sbpos_map_eq_p(al_nth(int64_t{4}, s1), al_nth(int64_t{4}, s2));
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

/// Transfers `(sb-not2 pos-m pos-v nz-v fix-v)` plus intra-block `sb-loads`/`sb-eq2s` across one block's instructions.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_xfer_insts(auto insts, auto i, auto n, auto sb, auto pos_m, auto pos_v, auto nz_v, auto fix_v, auto sb_loads, auto sb_eq2s, auto zero_m) {
  if (i >= n) {
    return al_cons(al_list(sb, pos_m, pos_v, nz_v, fix_v), sb_eq2s);
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op0 = xa_air_inst_op(ins);
    const auto op = al_if(al_is_str(op0), [&]() { return op0; }, [&]() { return al_str(op0); });
    const auto dsts = xa_air_inst_dsts(ins);
    const auto d0 = al_if((al_is_pair(dsts) && al_is_null(al_tail(dsts))), [&]() { return xa_air_v_dst_name(al_head(dsts)); }, [&]() { return nullptr; });
    const auto args = xa_air_inst_args(ins);
    const auto attrs = xa_air_inst_attrs(ins);
    const auto fix_v_2 = al_if(((!al_is_null(d0)) && al_truthy(xa_air_opt_l_sbpos_def_adds_fix_p(op, ins, fix_v))), [&]() { return al_put(fix_v, d0, true); }, [&]() { return fix_v; });
    if ((!al_is_null(d0)) &&
      al_equal(op, "call.rt") &&
      al_is_pair(args) &&
      al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-sym"))) {
      const auto rtn = al_str(xa_air_v_op_arg1(al_head(args)));
      const auto nz1 = xa_air_opt_l_sbpos_rt_nz_args(rtn, args, zero_m, nz_v);
      if (al_truthy(xa_air_opt_l_sbpos_rt_gated_p(rtn))) {
        return xa_air_opt_l_sbpos_xfer_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          true,
          pos_m,
          pos_v,
          nz1,
          fix_v_2,
          sb_loads,
          sb_eq2s,
          zero_m
        );
      } else if (al_truthy(xa_air_opt_l_sbpos_rt_pure_p(rtn))) {
        return xa_air_opt_l_sbpos_xfer_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          sb,
          pos_m,
          pos_v,
          nz1,
          fix_v_2,
          sb_loads,
          sb_eq2s,
          zero_m
        );
      } else {
        return xa_air_opt_l_sbpos_xfer_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          nullptr,
          pos_m,
          pos_v,
          nz1,
          fix_v_2,
          AlMap{},
          AlMap{},
          zero_m
        );
      }
    } else if ((!al_is_null(d0)) && al_truthy(xa_air_opt_l_sbpos_tc_sb_p(op, args, attrs))) {
      return xa_air_opt_l_sbpos_xfer_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        sb,
        pos_m,
        pos_v,
        nz_v,
        fix_v_2,
        al_put(sb_loads, d0, true),
        sb_eq2s,
        zero_m
      );
    } else if ((!al_is_null(d0)) && al_equal(op, "l.eq")) {
      const auto sbm = xa_air_opt_l_sbpos_var_imm(args, int64_t{2});
      const auto eq1 = al_if(((!al_is_null(sbm)) && al_has(sb_loads, sbm)), [&]() { return al_put(sb_eq2s, d0, true); }, [&]() { return sb_eq2s; });
      return xa_air_opt_l_sbpos_xfer_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        sb,
        pos_m,
        pos_v,
        nz_v,
        fix_v_2,
        sb_loads,
        eq1,
        zero_m
      );
    } else if (al_truthy(xa_air_opt_l_sbpos_safe_op_p(op))) {
      return xa_air_opt_l_sbpos_xfer_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        sb,
        pos_m,
        pos_v,
        nz_v,
        fix_v_2,
        sb_loads,
        sb_eq2s,
        zero_m
      );
    } else {
      return xa_air_opt_l_sbpos_xfer_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        nullptr,
        pos_m,
        pos_v,
        nz_v,
        fix_v_2,
        AlMap{},
        AlMap{},
        zero_m
      );
    }
  }
}

/// Removes all block-parameter names in `params` from `fix-v` (conservative fallback for unmatched/mismatched edges).
[[nodiscard]] AlVal xa_air_opt_l_sbpos_del_params(auto params, auto fix_v) {
  if (al_is_null(params)) {
    return fix_v;
  } else {
    const auto pn = xa_air_v_param_name(al_head(params));
    return xa_air_opt_l_sbpos_del_params(
      al_tail(params),
      al_if(al_has(fix_v, pn), [&]() { return al_del(fix_v, pn); }, [&]() { return fix_v; })
    );
  }
}

/// Simultaneously binds `params` from incoming `eargs` against snapshot `old-fix`, setting proven-fix params and
/// clearing non-fix params so backedges cannot retain stale loop-header facts from prior fixpoint iterations.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_bind_params_loop(auto params, auto eargs, auto old_fix, auto cur_fix) {
  if (al_is_null(params)) {
    return cur_fix;
  } else {
    const auto p = al_head(params);
    const auto pn = xa_air_v_param_name(p);
    const auto pt = xa_air_v_param_type(p);
    const auto ok = al_or(
      xa_air_v_has_fact_p(xa_air_v_param_facts(p), "fix"),
      [&]() -> AlVal {
        return xa_air_opt_l_sbpos_op_is_fix_p(al_head(eargs), pt, old_fix);
      }
    );
    const auto nf = [&]() -> AlVal {
      if (al_truthy(ok)) {
        return al_put(cur_fix, pn, true);
      } else if (al_has(cur_fix, pn)) {
        return al_del(cur_fix, pn);
      } else {
        return cur_fix;
      }
    }();
    return xa_air_opt_l_sbpos_bind_params_loop(al_tail(params), al_tail(eargs), old_fix, nf);
  }
}

/// Applies incoming edge argument list `eargs` to target block parameters `bparams` on state `st`.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_with_edge_params(auto st, auto bparams, auto eargs) {
  if (al_is_null(bparams)) {
    return st;
  } else {
    const auto old_fx = al_nth(int64_t{4}, st);
    const auto new_fx = al_if((xa_list_len(bparams) == xa_list_len(eargs)), [&]() { return xa_air_opt_l_sbpos_bind_params_loop(bparams, eargs, old_fx, old_fx); }, [&]() { return xa_air_opt_l_sbpos_del_params(bparams, old_fx); });
    return al_list(
      al_nth(int64_t{0}, st),
      al_nth(int64_t{1}, st),
      al_nth(int64_t{2}, st),
      al_nth(int64_t{3}, st),
      new_fx
    );
  }
}

/// Conservatively clears all `bparams` from `st`'s `fix-v` when no matching edge-argument list is available.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_clear_edge_params(auto st, auto bparams) {
  if (al_is_null(bparams)) {
    return st;
  } else {
    return al_list(
      al_nth(int64_t{0}, st),
      al_nth(int64_t{1}, st),
      al_nth(int64_t{2}, st),
      al_nth(int64_t{3}, st),
      xa_air_opt_l_sbpos_del_params(bparams, al_nth(int64_t{4}, st))
    );
  }
}

/// Refines a `br` predecessor's exit state for its true (`is-true-p=t`) or false arm when `bt != bf`.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_br_arm_state(auto out_pair, auto c_op, auto is_true_p, auto bt, auto bf, auto info) {
  const auto st = al_head(out_pair);
  const auto sb_eq2s = al_tail(out_pair);
  if ((!(al_eq(xa_air_v_op_tag(c_op), al_sym("var")))) ||
    al_is_null(bt) ||
    al_is_null(bf) ||
    (bt == bf)) {
    return st;
  } else {
    const auto cn = xa_air_v_op_arg1(c_op);
    const auto sb = al_nth(int64_t{0}, st);
    const auto pos_m = al_nth(int64_t{1}, st);
    const auto pos_v = al_nth(int64_t{2}, st);
    const auto nz_v = al_nth(int64_t{3}, st);
    const auto fix_v = al_nth(int64_t{4}, st);
    const auto vb_m = al_nth(int64_t{2}, info);
    const auto fix_m = al_nth(int64_t{3}, info);
    const auto gt0_m = al_nth(int64_t{5}, info);
    if (!al_truthy(is_true_p)) {
      if (al_has(sb_eq2s, cn)) {
        return al_list(true, pos_m, pos_v, nz_v, fix_v);
      } else {
        return st;
      }
    } else {
      const auto gv = al_get(gt0_m, cn);
      const auto gp = al_if(al_is_null(gv), [&]() { return nullptr; }, [&]() { return al_get(vb_m, gv); });
      const auto pos1 = al_if(al_is_null(gv), [&]() { return pos_m; }, [&]() { return al_put(pos_m, gv, true); });
      const auto pv1 = al_if(al_is_null(gp), [&]() { return pos_v; }, [&]() { return al_put(pos_v, gp, true); });
      const auto nz1 = al_if(al_is_null(gp), [&]() { return nz_v; }, [&]() { return al_put(nz_v, gp, true); });
      const auto fp = al_get(fix_m, cn);
      const auto fx1 = al_if(al_is_null(fp), [&]() { return fix_v; }, [&]() { return al_put(fix_v, fp, true); });
      return al_list(sb, pos1, pv1, nz1, fx1);
    }
  }
}

/// Meets all `switch` outgoing arms targeting `dst-b` (with their edge argument lists) into `acc`, returning `(cons acc hit-p)`.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_meet_sw_edges(auto sargs, auto st, auto blkidx, auto dst_b, auto bparams, auto acc, auto hit_p) {
  if (al_is_null(sargs)) {
    return al_cons(acc, hit_p);
  } else {
    const auto a = al_head(sargs);
    const auto tag = xa_air_v_op_tag(a);
    const auto bref = [&]() -> AlVal {
      if (al_eq(tag, al_sym("blk-ref"))) {
        return a;
      } else if (al_eq(tag, al_sym("sw-arm"))) {
        return xa_air_v_op_arg2(a);
      } else {
        return nullptr;
      }
    }();
    if ((!al_is_null(bref)) &&
      al_eq(xa_air_v_op_tag(bref), al_sym("blk-ref")) &&
      al_equal(al_get(blkidx, xa_air_v_op_arg1(bref)), dst_b)) {
      return xa_air_opt_l_sbpos_meet_sw_edges(
        al_tail(sargs),
        st,
        blkidx,
        dst_b,
        bparams,
        xa_air_opt_l_sbpos_meet(
          acc,
          xa_air_opt_l_sbpos_with_edge_params(st, bparams, xa_air_v_op_arg2(bref))
        ),
        true
      );
    } else {
      return xa_air_opt_l_sbpos_meet_sw_edges(al_tail(sargs), st, blkidx, dst_b, bparams, acc, hit_p);
    }
  }
}

/// Meets every outgoing CFG edge from one predecessor `term` targeting `dst-b`, refining branch guards before
/// binding `bparams` from each edge's argument list (handling multi-edge `br`/`switch` joins soundly).
[[nodiscard]] AlVal xa_air_opt_l_sbpos_meet_pred_edges(auto out_pair, auto term, auto blkidx, auto info, auto dst_b, auto bparams, auto acc) {
  const auto st = al_head(out_pair);
  const auto top = al_if(al_is_null(term), [&]() { return ""; }, [&]() { return al_str(xa_air_term_op(term)); });
  const auto targs = al_if(al_is_null(term), [&]() { return nullptr; }, [&]() { return xa_air_term_args(term); });
  if (al_equal(top, "jump") &&
    al_is_pair(targs) &&
    al_eq(xa_air_v_op_tag(al_head(targs)), al_sym("blk-ref")) &&
    al_equal(al_get(blkidx, xa_air_v_op_arg1(al_head(targs))), dst_b)) {
    return xa_air_opt_l_sbpos_meet(
      acc,
      xa_air_opt_l_sbpos_with_edge_params(st, bparams, xa_air_v_op_arg2(al_head(targs)))
    );
  } else if (al_equal(top, "br") &&
    al_is_pair(targs) &&
    al_is_pair(al_tail(targs)) &&
    al_is_pair(al_tail(al_tail(targs)))) {
    const auto c_op = al_nth(int64_t{0}, targs);
    const auto bt_op = al_nth(int64_t{1}, targs);
    const auto bf_op = al_nth(int64_t{2}, targs);
    const auto bt = al_if(al_eq(xa_air_v_op_tag(bt_op), al_sym("blk-ref")), [&]() { return al_get(blkidx, xa_air_v_op_arg1(bt_op)); }, [&]() { return nullptr; });
    const auto bf = al_if(al_eq(xa_air_v_op_tag(bf_op), al_sym("blk-ref")), [&]() { return al_get(blkidx, xa_air_v_op_arg1(bf_op)); }, [&]() { return nullptr; });
    const auto hit_t = al_equal(bt, dst_b);
    const auto hit_f = al_equal(bf, dst_b);
    const auto acc1 = [&]() -> AlVal {
      if (al_truthy(hit_t)) {
        return xa_air_opt_l_sbpos_meet(
          acc,
          xa_air_opt_l_sbpos_with_edge_params(
            xa_air_opt_l_sbpos_br_arm_state(out_pair, c_op, true, bt, bf, info),
            bparams,
            xa_air_v_op_arg2(bt_op)
          )
        );
      } else {
        return acc;
      }
    }();
    const auto acc2 = [&]() -> AlVal {
      if (al_truthy(hit_f)) {
        return xa_air_opt_l_sbpos_meet(
          acc1,
          xa_air_opt_l_sbpos_with_edge_params(
            xa_air_opt_l_sbpos_br_arm_state(out_pair, c_op, nullptr, bt, bf, info),
            bparams,
            xa_air_v_op_arg2(bf_op)
          )
        );
      } else {
        return acc1;
      }
    }();
    if (al_truthy(hit_t) || al_truthy(hit_f)) {
      return acc2;
    } else {
      return xa_air_opt_l_sbpos_meet(acc, xa_air_opt_l_sbpos_clear_edge_params(st, bparams));
    }
  } else if (al_equal(top, "switch") && al_is_pair(targs)) {
    const auto r = xa_air_opt_l_sbpos_meet_sw_edges(
      al_tail(targs),
      st,
      blkidx,
      dst_b,
      bparams,
      acc,
      nullptr
    );
    if (al_truthy(al_tail(r))) {
      return al_head(r);
    } else {
      return xa_air_opt_l_sbpos_meet(acc, xa_air_opt_l_sbpos_clear_edge_params(st, bparams));
    }
  } else {
    return xa_air_opt_l_sbpos_meet(acc, xa_air_opt_l_sbpos_clear_edge_params(st, bparams));
  }
}

/// Meets incoming edge states from predecessor list `ps` into accumulator `acc` (`'top` until a visited pred is seen).
[[nodiscard]] AlVal xa_air_opt_l_sbpos_meet_preds(auto ps, auto dst_b, auto bparams, auto blocks, auto out_m, auto blkidx, auto info, auto acc) {
  if (al_is_null(ps)) {
    return acc;
  } else {
    const auto p = al_head(ps);
    const auto op = al_get(out_m, p);
    if (al_is_null(op)) {
      return xa_air_opt_l_sbpos_meet_preds(
        al_tail(ps),
        dst_b,
        bparams,
        blocks,
        out_m,
        blkidx,
        info,
        acc
      );
    } else {
      return xa_air_opt_l_sbpos_meet_preds(
        al_tail(ps),
        dst_b,
        bparams,
        blocks,
        out_m,
        blkidx,
        info,
        xa_air_opt_l_sbpos_meet_pred_edges(
          op,
          xa_air_blk_term(al_vec_ref(blocks, p)),
          blkidx,
          info,
          dst_b,
          bparams,
          acc
        )
      );
    }
  }
}

/// Entry/handler/unreachable fallback: carries the per-fn `init-fix-v` seeded from (facts fix) params so
/// immutable parameter facts hold on every reachable block including handlers.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_bot_init(auto init_fix_v) {
  return al_list(nullptr, AlMap{}, AlMap{}, AlMap{}, init_fix_v);
}

/// Fast transfer over one block when `has-sb == nil` and `gt0-m` is empty: only tracks `fix-v` additions (zero map allocs).
// local
[[nodiscard]] AlVal xa_air_opt_l_sbpos_xfer_fix_only(auto insts, int64_t i, int64_t n, auto fix_v) {
  if (i >= n) {
    return fix_v;
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto dsts = xa_air_inst_dsts(ins);
    const auto d0 = al_if((al_is_pair(dsts) && al_is_null(al_tail(dsts))), [&]() { return xa_air_v_dst_name(al_head(dsts)); }, [&]() { return nullptr; });
    if (al_is_null(d0)) {
      return xa_air_opt_l_sbpos_xfer_fix_only(insts, al_fx_add(i, int64_t{1}), n, fix_v);
    } else {
      const auto op0 = xa_air_inst_op(ins);
      const auto op = al_if(al_is_str(op0), [&]() { return op0; }, [&]() { return al_str(op0); });
      return xa_air_opt_l_sbpos_xfer_fix_only(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        al_if(al_truthy(xa_air_opt_l_sbpos_def_adds_fix_p(op, ins, fix_v)), [&]() { return al_put(fix_v, d0, true); }, [&]() { return fix_v; })
      );
    }
  }
}

/// Fused `!map` (`in-m`) bounded optimistic fixpoint solver (up to `max-iter` RPO sweeps).
// local
// !unique: in_m: !map
[[nodiscard]] AlVal xa_air_opt_l_sbpos_fix_u(auto iter, auto max_iter, auto full_rpo, auto rpo, auto blocks, auto preds, auto blkidx, auto info, auto init_bot, AlMap in_m, auto out_m, auto chg) {
  if (al_is_null(rpo)) {
    if (!al_truthy(chg)) {
      return al_cons(in_m, out_m);
    } else if (al_fx_add(iter, int64_t{1}) >= max_iter) {
      return nullptr;
    } else {
      return xa_air_opt_l_sbpos_fix_u(
        al_fx_add(iter, int64_t{1}),
        max_iter,
        full_rpo,
        full_rpo,
        blocks,
        preds,
        blkidx,
        info,
        init_bot,
        in_m,
        out_m,
        nullptr
      );
    }
  } else {
    const auto b = al_head(rpo);
    const auto ps = al_get(preds, b);
    const auto bparams = al_if((b == int64_t{0}), [&]() { return nullptr; }, [&]() { return xa_air_blk_params(al_vec_ref(blocks, b)); });
    const auto st_in0 = [&]() -> AlVal {
      if ((b == int64_t{0}) || al_eq(ps, al_sym("handler")) || al_is_null(ps)) {
        return init_bot;
      } else {
        const auto m = xa_air_opt_l_sbpos_meet_preds(
          ps,
          b,
          bparams,
          blocks,
          out_m,
          blkidx,
          info,
          al_sym("top")
        );
        if (al_eq(m, al_sym("top"))) {
          return init_bot;
        } else {
          return m;
        }
      }
    }();
    const auto st_in = [&]() -> AlVal {
      if (al_is_null(bparams)) {
        return st_in0;
      } else {
        return al_list(
          al_nth(int64_t{0}, st_in0),
          al_nth(int64_t{1}, st_in0),
          al_nth(int64_t{2}, st_in0),
          al_nth(int64_t{3}, st_in0),
          xa_air_opt_l_sbpos_init_fix_v_params(bparams, al_nth(int64_t{4}, st_in0))
        );
      }
    }();
    const auto prev_in = al_get(in_m, b);
    const auto bchg = (al_is_null(prev_in) || (!(al_truthy(xa_air_opt_l_sbpos_state_eq_p(prev_in, st_in)))));
    const auto insts = xa_air_blk_insts(al_vec_ref(blocks, b));
    const auto fix_only = ((!(al_truthy(al_nth(int64_t{6}, info)))) &&
      (al_len(al_nth(int64_t{5}, info)) == int64_t{0}));
    const auto out_pair = [&]() -> AlVal {
      if (al_truthy(bchg) || al_is_null(al_get(out_m, b))) {
        if (al_truthy(fix_only)) {
          const auto fx1 = xa_air_opt_l_sbpos_xfer_fix_only(
            insts,
            int64_t{0},
            al_len(insts),
            al_nth(int64_t{4}, st_in)
          );
          return al_cons([&]() -> AlVal {
            if (al_eq(fx1, al_nth(int64_t{4}, st_in))) {
              return st_in;
            } else {
              return al_list(
                nullptr,
                al_nth(int64_t{1}, st_in),
                al_nth(int64_t{2}, st_in),
                al_nth(int64_t{3}, st_in),
                fx1
              );
            }
          }(), AlMap{});
        } else {
          return xa_air_opt_l_sbpos_xfer_insts(
            insts,
            int64_t{0},
            al_len(insts),
            al_nth(int64_t{0}, st_in),
            al_nth(int64_t{1}, st_in),
            al_nth(int64_t{2}, st_in),
            al_nth(int64_t{3}, st_in),
            al_nth(int64_t{4}, st_in),
            AlMap{},
            AlMap{},
            al_nth(int64_t{1}, info)
          );
        }
      } else {
        return al_get(out_m, b);
      }
    }();
    return xa_air_opt_l_sbpos_fix_u(
      iter,
      max_iter,
      full_rpo,
      al_tail(rpo),
      blocks,
      preds,
      blkidx,
      info,
      init_bot,
      al_if(al_truthy(bchg), [&]() { return al_put(in_m, b, st_in); }, [&]() { return in_m; }),
      al_if(al_truthy(bchg), [&]() { return al_put(out_m, b, out_pair); }, [&]() { return out_m; }),
      al_or(chg, [&]() -> AlVal { return bchg; })
    );
  }
}

/// Bounded optimistic fixpoint solver (up to `max-iter` RPO sweeps); returns `(cons in-m out-m)` or nil.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_fixpoint(auto iter, auto max_iter, auto rpo, auto blocks, auto preds, auto blkidx, auto info, auto init_bot, auto in_m, auto out_m) {
  if (iter >= max_iter) {
    return nullptr;
  } else {
    return xa_air_opt_l_sbpos_fix_u(
      iter,
      max_iter,
      rpo,
      rpo,
      blocks,
      preds,
      blkidx,
      info,
      init_bot,
      al_if((al_len(in_m) == int64_t{0}), [&]() { return AlMap{}; }, [&]() { return xa_air_copy_to_umap(al_map_keys(in_m), in_m, AlMap{}); }),
      out_m,
      nullptr
    );
  }
}

/// True when `(signed-i64 v) > 0` is guaranteed by `pos-m`, `pos-v`, or `nz-v` + `fix-v`.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_pos_proven_p(auto v, auto pos_m, auto pos_v, auto nz_v, auto fix_v, auto vb_m) {
  if (al_has(pos_m, v)) {
    return true;
  } else {
    const auto p = al_get(vb_m, v);
    if (al_is_null(p)) {
      return nullptr;
    } else {
      return (al_has(pos_v, p) || (al_has(nz_v, p) && al_has(fix_v, p)));
    }
  }
}

/// Rewrites one block's instructions using the converged entry state, folding proven `sandbox == 2` and `v > 0` tests.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_rw_insts(auto insts, auto i, auto n, auto sb, auto pos_m, auto pos_v, auto nz_v, auto fix_v, auto sb_loads, auto info, auto folded_b1, auto acc, auto chg) {
  if (i >= n) {
    return al_list(
      al_if(al_truthy(chg), [&]() { return xa_air_list_to_vec(al_reverse(acc)); }, [&]() { return insts; }),
      folded_b1,
      chg
    );
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op0 = xa_air_inst_op(ins);
    const auto op = al_if(al_is_str(op0), [&]() { return op0; }, [&]() { return al_str(op0); });
    const auto dsts = xa_air_inst_dsts(ins);
    const auto d0 = al_if((al_is_pair(dsts) && al_is_null(al_tail(dsts))), [&]() { return xa_air_v_dst_name(al_head(dsts)); }, [&]() { return nullptr; });
    const auto args = xa_air_inst_args(ins);
    const auto attrs = xa_air_inst_attrs(ins);
    const auto zero_m = al_nth(int64_t{1}, info);
    const auto vb_m = al_nth(int64_t{2}, info);
    const auto fix_v_2 = al_if(((!al_is_null(d0)) && al_truthy(xa_air_opt_l_sbpos_def_adds_fix_p(op, ins, fix_v))), [&]() { return al_put(fix_v, d0, true); }, [&]() { return fix_v; });
    if ((!al_is_null(d0)) &&
      al_truthy(sb) &&
      al_equal(op, "l.eq") &&
      al_truthy([&]() -> AlVal {
        const auto sbm = xa_air_opt_l_sbpos_var_imm(args, int64_t{2});
        return ((!al_is_null(sbm)) && al_has(sb_loads, sbm));
      }())) {
      const auto acc0 = al_if(al_truthy(chg), [&]() { return acc; }, [&]() { return xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr); });
      const auto nins = xa_air_opt_l_b1_fold_inst(dsts, xa_air_inst_src(ins), attrs, nullptr);
      return xa_air_opt_l_sbpos_rw_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        sb,
        pos_m,
        pos_v,
        nz_v,
        fix_v_2,
        sb_loads,
        info,
        al_put(folded_b1, d0, al_sym("false")),
        al_cons(nins, acc0),
        true
      );
    } else if ((!al_is_null(d0)) &&
      al_truthy([&]() -> AlVal {
        const auto gv = xa_air_opt_l_sbpos_gt0_var(op, args);
        return al_and(
          (!al_is_null(gv)),
          [&]() -> AlVal {
            return xa_air_opt_l_sbpos_pos_proven_p(gv, pos_m, pos_v, nz_v, fix_v_2, vb_m);
          }
        );
      }())) {
      const auto acc0 = al_if(al_truthy(chg), [&]() { return acc; }, [&]() { return xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr); });
      const auto nins = xa_air_opt_l_b1_fold_inst(dsts, xa_air_inst_src(ins), attrs, true);
      return xa_air_opt_l_sbpos_rw_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        sb,
        pos_m,
        pos_v,
        nz_v,
        fix_v_2,
        sb_loads,
        info,
        al_put(folded_b1, d0, al_sym("true")),
        al_cons(nins, acc0),
        true
      );
    } else if ((!al_is_null(d0)) &&
      al_truthy([&]() -> AlVal {
        const auto fix_m = al_nth(int64_t{3}, info);
        const auto fv = al_get(fix_m, d0);
        return ((!al_is_null(fv)) && al_has(fix_v_2, fv));
      }())) {
      const auto acc0 = al_if(al_truthy(chg), [&]() { return acc; }, [&]() { return xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr); });
      const auto nins = xa_air_opt_l_b1_fold_inst(dsts, xa_air_inst_src(ins), attrs, true);
      return xa_air_opt_l_sbpos_rw_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        sb,
        pos_m,
        pos_v,
        nz_v,
        fix_v_2,
        sb_loads,
        info,
        al_put(folded_b1, d0, al_sym("true")),
        al_cons(nins, acc0),
        true
      );
    } else if ((!al_is_null(d0)) &&
      al_truthy([&]() -> AlVal {
        const auto nfix_m = al_nth(int64_t{4}, info);
        const auto nfv = al_get(nfix_m, d0);
        return ((!al_is_null(nfv)) && al_has(fix_v_2, nfv));
      }())) {
      const auto acc0 = al_if(al_truthy(chg), [&]() { return acc; }, [&]() { return xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr); });
      const auto nins = xa_air_opt_l_b1_fold_inst(dsts, xa_air_inst_src(ins), attrs, nullptr);
      return xa_air_opt_l_sbpos_rw_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        sb,
        pos_m,
        pos_v,
        nz_v,
        fix_v_2,
        sb_loads,
        info,
        al_put(folded_b1, d0, al_sym("false")),
        al_cons(nins, acc0),
        true
      );
    } else if ((!al_is_null(d0)) &&
      al_equal(op, "call.rt") &&
      al_is_pair(args) &&
      al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-sym"))) {
      const auto rtn = al_str(xa_air_v_op_arg1(al_head(args)));
      const auto nz1 = xa_air_opt_l_sbpos_rt_nz_args(rtn, args, zero_m, nz_v);
      const auto sb1 = [&]() -> AlVal {
        if (al_truthy(xa_air_opt_l_sbpos_rt_gated_p(rtn))) {
          return true;
        } else if (al_truthy(xa_air_opt_l_sbpos_rt_pure_p(rtn))) {
          return sb;
        } else {
          return nullptr;
        }
      }();
      const auto sl1 = al_if(al_truthy(xa_air_opt_l_sbpos_rt_pure_p(rtn)), [&]() { return sb_loads; }, [&]() { return AlMap{}; });
      return xa_air_opt_l_sbpos_rw_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        sb1,
        pos_m,
        pos_v,
        nz1,
        fix_v_2,
        sl1,
        info,
        folded_b1,
        al_if(al_truthy(chg), [&]() { return al_cons(ins, acc); }, [&]() { return acc; }),
        chg
      );
    } else if ((!al_is_null(d0)) && al_truthy(xa_air_opt_l_sbpos_tc_sb_p(op, args, attrs))) {
      return xa_air_opt_l_sbpos_rw_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        sb,
        pos_m,
        pos_v,
        nz_v,
        fix_v_2,
        al_put(sb_loads, d0, true),
        info,
        folded_b1,
        al_if(al_truthy(chg), [&]() { return al_cons(ins, acc); }, [&]() { return acc; }),
        chg
      );
    } else if (al_truthy(xa_air_opt_l_sbpos_safe_op_p(op))) {
      return xa_air_opt_l_sbpos_rw_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        sb,
        pos_m,
        pos_v,
        nz_v,
        fix_v_2,
        sb_loads,
        info,
        folded_b1,
        al_if(al_truthy(chg), [&]() { return al_cons(ins, acc); }, [&]() { return acc; }),
        chg
      );
    } else {
      return xa_air_opt_l_sbpos_rw_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        nullptr,
        pos_m,
        pos_v,
        nz_v,
        fix_v_2,
        AlMap{},
        info,
        folded_b1,
        al_if(al_truthy(chg), [&]() { return al_cons(ins, acc); }, [&]() { return acc; }),
        chg
      );
    }
  }
}

/// Rewrites all reachable blocks in RPO order using the converged dataflow states and folds `br` on folded b1s.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_rw_rpo(auto rpo, auto blocks, auto in_m, auto info, auto folded_b1, auto blks_m) {
  if (al_is_null(rpo)) {
    return blks_m;
  } else {
    const auto b = al_head(rpo);
    const auto blk = al_vec_ref(blocks, b);
    const auto st = al_get(in_m, b);
    const auto insts = xa_air_blk_insts(blk);
    const auto rr = xa_air_opt_l_sbpos_rw_insts(
      insts,
      int64_t{0},
      al_len(insts),
      al_nth(int64_t{0}, st),
      al_nth(int64_t{1}, st),
      al_nth(int64_t{2}, st),
      al_nth(int64_t{3}, st),
      al_nth(int64_t{4}, st),
      AlMap{},
      info,
      folded_b1,
      nullptr,
      nullptr
    );
    const auto ninsts = al_nth(int64_t{0}, rr);
    const auto fb1 = al_nth(int64_t{1}, rr);
    const auto ichg = al_nth(int64_t{2}, rr);
    const auto term = xa_air_blk_term(blk);
    const auto nterm = al_if((al_len(fb1) == int64_t{0}), [&]() { return term; }, [&]() { return xa_air_opt_cfold_term(term, fb1); });
    const auto tchg = (!(al_eq(nterm, term)));
    const auto bm1 = [&]() -> AlVal {
      if (al_truthy(ichg) || al_truthy(tchg)) {
        return al_put(blks_m, b, xa_air_mk_blk(
          xa_air_blk_id(blk),
          xa_air_blk_name(blk),
          xa_air_blk_params(blk),
          ninsts,
          nterm,
          xa_air_blk_attrs(blk)
        ));
      } else {
        return blks_m;
      }
    }();
    return xa_air_opt_l_sbpos_rw_rpo(al_tail(rpo), blocks, in_m, info, fb1, bm1);
  }
}

/// Builds a block-name -> block-index map across `blocks[i..n)`.
[[nodiscard]] AlVal xa_air_opt_l_build_blkidx(auto blocks, auto i, auto n, auto acc) {
  if (i >= n) {
    return acc;
  } else {
    return xa_air_opt_l_build_blkidx(
      blocks,
      al_fx_add(i, int64_t{1}),
      n,
      al_put(acc, xa_air_blk_name(al_vec_ref(blocks, i)), i)
    );
  }
}

/// Copies `blocks[0..nb)` into a list with `extra` appended.
[[nodiscard]] AlVal xa_air_opt_l_append_blks(auto blocks, auto i, auto nb, auto extra, auto acc) {
  if (i >= nb) {
    return xa_air_list_to_vec(xa_append_fast(al_reverse(acc), extra));
  } else {
    return xa_air_opt_l_append_blks(
      blocks,
      al_fx_add(i, int64_t{1}),
      nb,
      extra,
      al_cons(al_vec_ref(blocks, i), acc)
    );
  }
}

/// True when operand list `ops` references SSA name `v1` or `v2` (strictly tail-recursive worklist).
[[nodiscard]] AlVal xa_air_opt_l_sbpos_ops_use2_p(auto ops, auto v1, auto v2) {
  if (al_is_null(ops)) {
    return nullptr;
  } else {
    const auto o = al_head(ops);
    const auto tg = xa_air_v_op_tag(o);
    if (al_eq(tg, al_sym("var")) &&
      al_truthy([&]() -> AlVal {
        const auto nm = xa_air_v_op_arg1(o);
        return (al_equal(nm, v1) || al_equal(nm, v2));
      }())) {
      return true;
    } else if (al_eq(tg, al_sym("blk-ref"))) {
      return xa_air_opt_l_sbpos_ops_use2_p(xa_append_fast(xa_air_v_op_arg2(o), al_tail(ops)), v1, v2);
    } else if (al_eq(tg, al_sym("sw-arm"))) {
      return xa_air_opt_l_sbpos_ops_use2_p(al_cons(xa_air_v_op_arg2(o), al_tail(ops)), v1, v2);
    } else {
      return xa_air_opt_l_sbpos_ops_use2_p(al_tail(ops), v1, v2);
    }
  }
}

/// True when any instruction in `insts[i..n)` references SSA name `v1` or `v2`.
// local
[[nodiscard]] AlVal xa_air_opt_l_sbpos_insts_use2_p(auto insts, auto i, auto n, auto v1, auto v2) {
  if (i >= n) {
    return nullptr;
  } else if (al_truthy(xa_air_opt_l_sbpos_ops_use2_p(xa_air_inst_args(al_vec_ref(insts, i)), v1, v2))) {
    return true;
  } else {
    return xa_air_opt_l_sbpos_insts_use2_p(insts, al_fx_add(i, int64_t{1}), n, v1, v2);
  }
}

/// True when any name in `(name ...)` entry list `es` starts with `pfx` or equals `v1` or `v2` (allocation-free prefix
/// test: this scan runs over every SSA definition once per sandbox-peeling candidate header).
// local
[[nodiscard]] AlVal xa_air_opt_l_sbpos_entries_hit_p(auto es, auto pfx, auto pn, auto v1, auto v2) {
  if (al_is_null(es)) {
    return nullptr;
  } else {
    const auto nm = al_head(al_head(es));
    if (al_equal(nm, v1) ||
      al_equal(nm, v2) ||
      (al_is_str(nm) && (al_len(nm) >= pn) && al_string_eq_at(nm, int64_t{0}, pfx))) {
      return true;
    } else {
      return xa_air_opt_l_sbpos_entries_hit_p(al_tail(es), pfx, pn, v1, v2);
    }
  }
}

/// True when any instruction in `insts[i..n)` defines a name hitting `pfx`/`v1`/`v2`.
// local
[[nodiscard]] AlVal xa_air_opt_l_sbpos_insts_def_hit_p(auto insts, auto i, auto n, auto pfx, auto pn, auto v1, auto v2) {
  if (i >= n) {
    return nullptr;
  } else if (al_truthy(xa_air_opt_l_sbpos_entries_hit_p(
    xa_air_inst_dsts(al_vec_ref(insts, i)),
    pfx,
    pn,
    v1,
    v2
  ))) {
    return true;
  } else {
    return xa_air_opt_l_sbpos_insts_def_hit_p(insts, al_fx_add(i, int64_t{1}), n, pfx, pn, v1, v2);
  }
}

/// True when any block in `blocks[i..nb)` defines an SSA param/dst colliding with `pfx`/`v1`/`v2`.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_ssa_clash_p(auto blocks, auto i, auto nb, auto pfx, auto pn, auto v1, auto v2) {
  if (i >= nb) {
    return nullptr;
  } else {
    const auto blk = al_vec_ref(blocks, i);
    const auto insts = xa_air_blk_insts(blk);
    if (al_truthy(xa_air_opt_l_sbpos_entries_hit_p(xa_air_blk_params(blk), pfx, pn, v1, v2)) ||
      al_truthy(xa_air_opt_l_sbpos_insts_def_hit_p(insts, int64_t{0}, al_len(insts), pfx, pn, v1, v2))) {
      return true;
    } else {
      return xa_air_opt_l_sbpos_ssa_clash_p(blocks, al_fx_add(i, int64_t{1}), nb, pfx, pn, v1, v2);
    }
  }
}

/// True when any block other than `skip-b` references `v1` or `v2`.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_used_other_p(auto blocks, auto i, auto nb, auto skip_b, auto v1, auto v2) {
  if (i >= nb) {
    return nullptr;
  } else if (i == skip_b) {
    return xa_air_opt_l_sbpos_used_other_p(blocks, al_fx_add(i, int64_t{1}), nb, skip_b, v1, v2);
  } else {
    const auto blk = al_vec_ref(blocks, i);
    const auto insts = xa_air_blk_insts(blk);
    const auto term = xa_air_blk_term(blk);
    if (al_truthy(xa_air_opt_l_sbpos_insts_use2_p(insts, int64_t{0}, al_len(insts), v1, v2)) ||
      ((!al_is_null(term)) &&
        al_truthy(xa_air_opt_l_sbpos_ops_use2_p(xa_air_term_args(term), v1, v2)))) {
      return true;
    } else {
      return xa_air_opt_l_sbpos_used_other_p(blocks, al_fx_add(i, int64_t{1}), nb, skip_b, v1, v2);
    }
  }
}

/// Scans `insts[i..n)` skipping pure ops (`xa-air-opt-l-sbpos-safe-op-p`) for a leading sandbox-gated `call.rt`.
// local
[[nodiscard]] AlVal xa_air_opt_l_sbpos_lead_gated_call_p(auto insts, auto i, auto n) {
  if (i >= n) {
    return nullptr;
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto args = xa_air_inst_args(ins);
    if ((al_equal(op, "call.rt") || al_equal(op, "tailcall.rt")) &&
      al_is_pair(args) &&
      al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-sym"))) {
      return xa_air_opt_l_sbpos_rt_gated_p(al_str(xa_air_v_op_arg1(al_head(args))));
    } else if (al_truthy(xa_air_opt_l_sbpos_safe_op_p(op))) {
      return xa_air_opt_l_sbpos_lead_gated_call_p(insts, al_fx_add(i, int64_t{1}), n);
    } else {
      return nullptr;
    }
  }
}

/// True when block `lt-idx` unconditionally raises a Tier-1 sandbox capability trap when `sandbox == 2`.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_is_sbtrap_blk_p(auto blocks, auto lt_idx) {
  if (al_is_null(lt_idx)) {
    return nullptr;
  } else {
    const auto blk = al_vec_ref(blocks, lt_idx);
    const auto insts = xa_air_blk_insts(blk);
    const auto n = al_len(insts);
    const auto term = xa_air_blk_term(blk);
    if ((n == int64_t{0}) &&
      (!al_is_null(term)) &&
      al_equal(al_str(xa_air_term_op(term)), "trap") &&
      al_is_pair(xa_air_term_args(term)) &&
      al_eq(xa_air_v_op_tag(al_head(xa_air_term_args(term))), al_sym("imm-sym")) &&
      al_equal(al_str(xa_air_v_op_arg1(al_head(xa_air_term_args(term)))), "cap")) {
      return true;
    } else if (n >= int64_t{1}) {
      return xa_air_opt_l_sbpos_lead_gated_call_p(insts, int64_t{0}, n);
    } else {
      return nullptr;
    }
  }
}

/// Inspects all incoming edges from `ps` into `dst-b`: returns `(cons has-t has-nil)` if every edge is `jump`/`br`
/// with computed exit state, else `nil`.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_pred_sb_mix(auto ps, auto dst_b, auto blocks, auto out_m, auto blkidx, auto info, auto has_t, auto has_nil) {
  if (al_is_null(ps)) {
    if (al_truthy(has_t) && al_truthy(has_nil)) {
      return al_cons(has_t, has_nil);
    } else {
      return nullptr;
    }
  } else {
    const auto p = al_head(ps);
    const auto op = al_get(out_m, p);
    const auto term = xa_air_blk_term(al_vec_ref(blocks, p));
    const auto top = al_if(al_is_null(term), [&]() { return ""; }, [&]() { return al_str(xa_air_term_op(term)); });
    const auto targs = al_if(al_is_null(term), [&]() { return nullptr; }, [&]() { return xa_air_term_args(term); });
    if (al_is_null(op)) {
      return nullptr;
    } else if (al_equal(top, "jump") &&
      al_is_pair(targs) &&
      al_eq(xa_air_v_op_tag(al_head(targs)), al_sym("blk-ref")) &&
      al_equal(al_get(blkidx, xa_air_v_op_arg1(al_head(targs))), dst_b)) {
      const auto sb = al_nth(int64_t{0}, al_head(op));
      return xa_air_opt_l_sbpos_pred_sb_mix(
        al_tail(ps),
        dst_b,
        blocks,
        out_m,
        blkidx,
        info,
        al_or(has_t, [&]() -> AlVal { return sb; }),
        al_or(has_nil, [&]() -> AlVal { return (!al_truthy(sb)); })
      );
    } else if (al_equal(top, "br") &&
      al_is_pair(targs) &&
      al_is_pair(al_tail(targs)) &&
      al_is_pair(al_tail(al_tail(targs)))) {
      const auto c_op = al_nth(int64_t{0}, targs);
      const auto bt = al_if(al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, targs)), al_sym("blk-ref")), [&]() { return al_get(blkidx, xa_air_v_op_arg1(al_nth(int64_t{1}, targs))); }, [&]() { return nullptr; });
      const auto bf = al_if(al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, targs)), al_sym("blk-ref")), [&]() { return al_get(blkidx, xa_air_v_op_arg1(al_nth(int64_t{2}, targs))); }, [&]() { return nullptr; });
      const auto ht = al_equal(bt, dst_b);
      const auto hf = al_equal(bf, dst_b);
      const auto sbt = al_if(al_truthy(ht), [&]() { return al_nth(int64_t{0}, xa_air_opt_l_sbpos_br_arm_state(op, c_op, true, bt, bf, info)); }, [&]() { return nullptr; });
      const auto sbf = al_if(al_truthy(hf), [&]() { return al_nth(int64_t{0}, xa_air_opt_l_sbpos_br_arm_state(op, c_op, nullptr, bt, bf, info)); }, [&]() { return nullptr; });
      if (!(al_truthy(ht) || al_truthy(hf))) {
        return nullptr;
      } else {
        return xa_air_opt_l_sbpos_pred_sb_mix(
          al_tail(ps),
          dst_b,
          blocks,
          out_m,
          blkidx,
          info,
          al_or(
            has_t,
            [&]() -> AlVal {
              return al_or(
                al_and(ht, [&]() -> AlVal { return sbt; }),
                [&]() -> AlVal {
                  return al_and(hf, [&]() -> AlVal { return sbf; });
                }
              );
            }
          ),
          al_or(
            has_nil,
            [&]() -> AlVal {
              return al_or(
                al_and(ht, [&]() -> AlVal { return (!al_truthy(sbt)); }),
                [&]() -> AlVal {
                  return al_and(hf, [&]() -> AlVal { return (!al_truthy(sbf)); });
                }
              );
            }
          )
        );
      }
    } else {
      return nullptr;
    }
  }
}

/// Builds fresh pre-check block params and forwarding var args mirroring `bparams`.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_mk_pre_params(auto bparams, auto pfx, auto k, auto pacc, auto aacc) {
  if (al_is_null(bparams)) {
    return al_cons(al_reverse(pacc), al_reverse(aacc));
  } else {
    const auto p = al_head(bparams);
    const auto qnm = al_cat(pfx, al_str(k));
    const auto pt = xa_air_v_param_type(p);
    const auto pf = xa_air_v_param_facts(p);
    const auto qp = al_if(al_is_null(pf), [&]() { return al_list(qnm, pt); }, [&]() { return al_list(qnm, pt, pf); });
    return xa_air_opt_l_sbpos_mk_pre_params(
      al_tail(bparams),
      pfx,
      al_fx_add(k, int64_t{1}),
      al_cons(qp, pacc),
      al_cons(al_list(al_sym("var"), qnm), aacc)
    );
  }
}

/// Redirects `sb == nil` edges targeting `dst-b` inside predecessor `p` to `pre-name`.
[[nodiscard]] AlVal xa_air_opt_l_sbpos_redir_preds(auto ps, auto dst_b, auto pre_name, auto blocks, auto out_m, auto blkidx, auto info, auto blks_m) {
  if (al_is_null(ps)) {
    return blks_m;
  } else {
    const auto p = al_head(ps);
    const auto blk = [&]() -> AlVal {
      const auto m = al_get(blks_m, p);
      if (al_is_null(m)) {
        return al_vec_ref(blocks, p);
      } else {
        return m;
      }
    }();
    const auto op = al_get(out_m, p);
    const auto term = xa_air_blk_term(blk);
    const auto top = al_str(xa_air_term_op(term));
    const auto targs = xa_air_term_args(term);
    const auto nterm = [&]() -> AlVal {
      if (al_equal(top, "jump")) {
        if (al_truthy(al_nth(int64_t{0}, al_head(op))) ||
          (!(al_is_pair(targs) &&
            al_eq(xa_air_v_op_tag(al_head(targs)), al_sym("blk-ref")) &&
            al_equal(al_get(blkidx, xa_air_v_op_arg1(al_head(targs))), dst_b)))) {
          return term;
        } else {
          return xa_air_mk_term(
            "jump",
            al_list(al_list(al_sym("blk-ref"), pre_name, xa_air_v_op_arg2(al_head(targs)))),
            xa_air_term_src(term),
            xa_air_term_attrs(term)
          );
        }
      } else if (al_equal(top, "br")) {
        const auto c_op = al_nth(int64_t{0}, targs);
        const auto bt_op = al_nth(int64_t{1}, targs);
        const auto bf_op = al_nth(int64_t{2}, targs);
        const auto bt = al_get(blkidx, xa_air_v_op_arg1(bt_op));
        const auto bf = al_get(blkidx, xa_air_v_op_arg1(bf_op));
        const auto rt = (al_equal(bt, dst_b) &&
          (!(al_truthy(al_nth(int64_t{0}, xa_air_opt_l_sbpos_br_arm_state(op, c_op, true, bt, bf, info))))));
        const auto rf = (al_equal(bf, dst_b) &&
          (!(al_truthy(al_nth(int64_t{0}, xa_air_opt_l_sbpos_br_arm_state(op, c_op, nullptr, bt, bf, info))))));
        if (al_truthy(rt) || al_truthy(rf)) {
          return xa_air_mk_term(
            "br",
            al_list(
              c_op,
              al_if(al_truthy(rt), [&]() { return al_list(al_sym("blk-ref"), pre_name, xa_air_v_op_arg2(bt_op)); }, [&]() { return bt_op; }),
              al_if(al_truthy(rf), [&]() { return al_list(al_sym("blk-ref"), pre_name, xa_air_v_op_arg2(bf_op)); }, [&]() { return bf_op; })
            ),
            xa_air_term_src(term),
            xa_air_term_attrs(term)
          );
        } else {
          return term;
        }
      } else {
        return term;
      }
    }();
    return xa_air_opt_l_sbpos_redir_preds(
      al_tail(ps),
      dst_b,
      pre_name,
      blocks,
      out_m,
      blkidx,
      info,
      [&]() -> AlVal {
        if (al_eq(nterm, term)) {
          return blks_m;
        } else {
          return al_put(blks_m, p, xa_air_mk_blk(
            xa_air_blk_id(blk),
            xa_air_blk_name(blk),
            xa_air_blk_params(blk),
            xa_air_blk_insts(blk),
            nterm,
            xa_air_blk_attrs(blk)
          ));
        }
      }()
    );
  }
}

/// Finds the first loop-header sandbox-check block with mixed `sb == nil` (entry) and `sb == t` (back-edge)
/// predecessors and peels a pre-check block on entry edges so back-edges skip `tc.load sandbox` (W12C).
// local
[[nodiscard]] AlVal xa_air_opt_l_sbpos_try_split_loop(auto rpo, auto blocks, auto preds, auto in_m, auto out_m, auto blkidx, auto info, auto nb) {
  if (al_is_null(rpo)) {
    return nullptr;
  } else {
    const auto b = al_head(rpo);
    const auto st = al_get(in_m, b);
    const auto ps = al_get(preds, b);
    if ((b == int64_t{0}) ||
      al_is_null(st) ||
      al_truthy(al_nth(int64_t{0}, st)) ||
      al_eq(ps, al_sym("handler")) ||
      (!al_is_pair(ps)) ||
      (!al_is_pair(al_tail(ps)))) {
      return xa_air_opt_l_sbpos_try_split_loop(
        al_tail(rpo),
        blocks,
        preds,
        in_m,
        out_m,
        blkidx,
        info,
        nb
      );
    } else {
      const auto blk = al_vec_ref(blocks, b);
      const auto bn = xa_air_blk_name(blk);
      const auto insts = xa_air_blk_insts(blk);
      const auto term = xa_air_blk_term(blk);
      const auto pre_name = al_cat("__sbpre_", al_str(nb));
      const auto trp_name = al_cat("__sbtrp_", al_str(nb));
      const auto ppfx = al_cat("__sbp_", al_str(nb), "_");
      const auto v_sb2 = al_cat("__sbv_", al_str(nb));
      const auto v_eq2 = al_cat("__sbe_", al_str(nb));
      if ((!(al_len(insts) == int64_t{2})) ||
        al_is_null(term) ||
        (!(al_equal(al_str(xa_air_term_op(term)), "br"))) ||
        al_has(blkidx, pre_name) ||
        al_has(blkidx, trp_name)) {
        return xa_air_opt_l_sbpos_try_split_loop(
          al_tail(rpo),
          blocks,
          preds,
          in_m,
          out_m,
          blkidx,
          info,
          nb
        );
      } else {
        const auto i0 = al_at_c<0>(insts);
        const auto i1 = al_at_c<1>(insts);
        const auto d0s = xa_air_inst_dsts(i0);
        const auto d1s = xa_air_inst_dsts(i1);
        const auto vsb = al_if((al_is_pair(d0s) && al_is_null(al_tail(d0s))), [&]() { return xa_air_v_dst_name(al_head(d0s)); }, [&]() { return nullptr; });
        const auto veq = al_if((al_is_pair(d1s) && al_is_null(al_tail(d1s))), [&]() { return xa_air_v_dst_name(al_head(d1s)); }, [&]() { return nullptr; });
        const auto targs = xa_air_term_args(term);
        const auto c_op = al_nth(int64_t{0}, targs);
        const auto bt_op = al_nth(int64_t{1}, targs);
        const auto bf_op = al_nth(int64_t{2}, targs);
        if ((!al_is_null(vsb)) &&
          (!al_is_null(veq)) &&
          al_truthy(xa_air_opt_l_sbpos_tc_sb_p(
            al_str(xa_air_inst_op(i0)),
            xa_air_inst_args(i0),
            xa_air_inst_attrs(i0)
          )) &&
          al_equal(al_str(xa_air_inst_op(i1)), "l.eq") &&
          al_equal(xa_air_opt_l_sbpos_var_imm(xa_air_inst_args(i1), int64_t{2}), vsb) &&
          al_eq(xa_air_v_op_tag(c_op), al_sym("var")) &&
          al_equal(xa_air_v_op_arg1(c_op), veq) &&
          al_eq(xa_air_v_op_tag(bt_op), al_sym("blk-ref")) &&
          al_eq(xa_air_v_op_tag(bf_op), al_sym("blk-ref")) &&
          (!(al_equal(xa_air_v_op_arg1(bt_op), bn))) &&
          (!(al_equal(xa_air_v_op_arg1(bf_op), bn))) &&
          (!(al_equal(xa_air_v_op_arg1(bt_op), xa_air_v_op_arg1(bf_op)))) &&
          al_truthy(xa_air_opt_l_sbpos_is_sbtrap_blk_p(blocks, al_get(blkidx, xa_air_v_op_arg1(bt_op)))) &&
          (!(al_truthy(xa_air_opt_l_sbpos_ops_use2_p(xa_air_v_op_arg2(bt_op), vsb, veq)))) &&
          (!(al_truthy(xa_air_opt_l_sbpos_ops_use2_p(xa_air_v_op_arg2(bf_op), vsb, veq)))) &&
          (!(al_truthy(xa_air_opt_l_sbpos_used_other_p(blocks, int64_t{0}, nb, b, vsb, veq)))) &&
          (!(al_is_null(xa_air_opt_l_sbpos_pred_sb_mix(ps, b, blocks, out_m, blkidx, info, nullptr, nullptr)))) &&
          (!(al_truthy(xa_air_opt_l_sbpos_ssa_clash_p(blocks, int64_t{0}, nb, ppfx, al_len(ppfx), v_sb2, v_eq2))))) {
          const auto pp = xa_air_opt_l_sbpos_mk_pre_params(
            xa_air_blk_params(blk),
            ppfx,
            int64_t{0},
            nullptr,
            nullptr
          );
          const auto pi0 = xa_air_mk_inst(
            al_list(al_list(v_sb2, "i64")),
            "l.tc.load",
            al_list(al_list(al_sym("imm-type"), "i64"), al_list(al_sym("imm-sym"), "sandbox")),
            nullptr,
            nullptr,
            nullptr
          );
          const auto pi1 = xa_air_mk_inst(
            al_list(al_list(v_eq2, "b1")),
            "l.eq",
            al_list(al_list(al_sym("var"), v_sb2), al_list(al_sym("imm-i"), int64_t{2})),
            nullptr,
            nullptr,
            nullptr
          );
          const auto pterm = xa_air_mk_term(
            "br",
            al_list(
              al_list(al_sym("var"), v_eq2),
              al_list(al_sym("blk-ref"), trp_name, nullptr),
              al_list(al_sym("blk-ref"), bn, al_tail(pp))
            ),
            nullptr,
            nullptr
          );
          const auto b_pre = xa_air_mk_blk(
            nb,
            pre_name,
            al_head(pp),
            xa_air_list_to_vec(al_list(pi0, pi1)),
            pterm,
            nullptr
          );
          const auto b_trp = xa_air_mk_blk(
            al_fx_add(nb, int64_t{1}),
            trp_name,
            nullptr,
            xa_air_list_to_vec(nullptr),
            xa_air_mk_term("trap", al_list(al_list(al_sym("imm-sym"), "cap")), nullptr, nullptr),
            al_list("cold")
          );
          const auto b_new = xa_air_mk_blk(
            xa_air_blk_id(blk),
            bn,
            xa_air_blk_params(blk),
            xa_air_list_to_vec(nullptr),
            xa_air_mk_term("jump", al_list(bf_op), xa_air_term_src(term), xa_air_term_attrs(term)),
            xa_air_blk_attrs(blk)
          );
          const auto bm0 = xa_air_opt_l_sbpos_redir_preds(
            ps,
            b,
            pre_name,
            blocks,
            out_m,
            blkidx,
            info,
            al_put(AlMap{}, b, b_new)
          );
          const auto merged = xa_air_opt_h_merge_blks(blocks, int64_t{0}, nb, bm0, nullptr);
          return xa_air_opt_l_append_blks(merged, int64_t{0}, nb, al_list(b_pre, b_trp), nullptr);
        } else {
          return xa_air_opt_l_sbpos_try_split_loop(
            al_tail(rpo),
            blocks,
            preds,
            in_m,
            out_m,
            blkidx,
            info,
            nb
          );
        }
      }
    }
  }
}

/// Forward dataflow pass folding dominated `sandbox == 2` and `wp > 0` guards to compile-time b1 constants,
/// plus W12C loop-header sandbox pre-check peeling when entry has `sb=nil` and back-edges prove `sb=t`.
[[nodiscard]] AlVal xa_air_opt_l_sb_pos_core(auto blocks, auto blkidx, auto rr_opt, auto has_hnd, auto has_hcase) {
  const auto nb = al_len(blocks);
  if ((nb <= int64_t{1}) || al_truthy(has_hcase)) {
    return al_cons(blocks, nullptr);
  } else {
    const auto rr = al_if(al_is_null(rr_opt), [&]() { return xa_air_opt_blks_rpo_opt(blocks, blkidx, has_hnd); }, [&]() { return rr_opt; });
    const auto rpo = al_head(rr);
    const auto info = xa_air_opt_l_sbpos_prescan_rpo(
      rpo,
      blocks,
      nullptr,
      AlMap{},
      AlMap{},
      AlMap{},
      AlMap{},
      AlMap{},
      AlMap{}
    );
    if (!(al_truthy(al_nth(int64_t{0}, info)))) {
      return al_cons(blocks, nullptr);
    } else {
      const auto preds = xa_air_opt_gvn_preds_opt(
        rpo,
        blocks,
        blkidx,
        AlMap{},
        al_or(has_hnd, [&]() -> AlVal { return has_hcase; })
      );
      if (al_is_null(preds)) {
        return al_cons(blocks, nullptr);
      } else {
        const auto init_fix_v = xa_air_opt_l_sbpos_init_fix_v_params(xa_air_blk_params(al_at_c<0>(blocks)), AlMap{});
        const auto init_bot = xa_air_opt_l_sbpos_bot_init(init_fix_v);
        const auto fxp = xa_air_opt_l_sbpos_fixpoint(
          int64_t{0},
          int64_t{12},
          rpo,
          blocks,
          preds,
          blkidx,
          info,
          init_bot,
          AlMap{},
          AlMap{}
        );
        if (al_is_null(fxp)) {
          return al_cons(blocks, nullptr);
        } else {
          const auto in_m = al_head(fxp);
          const auto out_m = al_tail(fxp);
          const auto blks_m = xa_air_opt_l_sbpos_rw_rpo(rpo, blocks, in_m, info, AlMap{}, AlMap{});
          if (al_len(blks_m) > int64_t{0}) {
            return al_cons(xa_air_opt_h_merge_blks(blocks, int64_t{0}, nb, blks_m, nullptr), true);
          } else if (!(al_truthy(al_nth(int64_t{6}, info)))) {
            return al_cons(blocks, nullptr);
          } else {
            const auto cands = xa_air_opt_l_sbpos_split_cands(rpo, blocks, preds, in_m, out_m, blkidx, info, nullptr);
            const auto s1 = al_if(al_is_null(cands), [&]() { return nullptr; }, [&]() { return xa_air_opt_l_sbpos_try_split_loop(cands, blocks, preds, in_m, out_m, blkidx, info, nb); });
            const auto sblks = al_if((al_truthy(s1) || al_is_null(cands)), [&]() { return s1; }, [&]() { return xa_air_opt_l_sbpos_try_split_hdr(cands, blocks, preds, in_m, out_m, blkidx, info, nb); });
            if (al_is_null(sblks)) {
              return al_cons(blocks, nullptr);
            } else {
              return al_cons(sblks, true);
            }
          }
        }
      }
    }
  }
}


// [Alien pure view (cpp) | 161 fns, 0 structs | 0 effectful]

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
template <typename C> inline auto al_vec_from_list(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<D, std::string>) return xs;
  else { (void)xs; return std::vector<AlVal>{}; }
}
template <typename C1, typename C2> inline auto al_append(C1 a, const C2& b) {
  if constexpr (requires { a.insert(a.end(), b.begin(), b.end()); }) a.insert(a.end(), b.begin(), b.end());
  else { (void)b; }
  return a;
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
inline std::string al_format_sexp(const AlVal&) { return {}; }
template <typename C> inline std::string al_string_join(const C& xs, const std::string& sep) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; bool first = true;
    for (const auto& s : xs) { if (!first) out += sep; first = false; out += al_str(s); }
    return out;
  } else { (void)xs; (void)sep; return {}; }
}
inline int64_t al_string_find(const std::string& s, const std::string& pat, int64_t start) {
  if (start < 0 || static_cast<std::size_t>(start) > s.size()) return -1;
  const auto pos = s.find(pat, static_cast<std::size_t>(start));
  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);
}
inline bool al_string_eq_at(const std::string& s, int64_t pos, const std::string& pat) {
  if (pos < 0 || static_cast<std::size_t>(pos) + pat.size() > s.size()) return false;
  return s.compare(static_cast<std::size_t>(pos), pat.size(), pat) == 0;
}
inline std::string al_string_ref(const std::string& s, int64_t idx) {
  const int64_t n = static_cast<int64_t>(s.size()), k = idx < 0 ? idx + n : idx;
  if (k < 0 || k >= n) throw std::out_of_range("al_string_ref");
  return std::string(1, s[static_cast<std::size_t>(k)]);
}

[[nodiscard]] AlVal xa_std_fmt_pair_tail(auto tail, auto stk);
[[nodiscard]] AlVal xa_std_fmt_loop(auto stk, auto out, auto lp, auto rp);
[[nodiscard]] AlVal xa_std_pr_params(auto ps, auto lp, auto rp);
[[nodiscard]] AlVal xa_std_pr_if_alt(auto r3, auto ind, auto pad, auto stk);
[[nodiscard]] AlVal xa_std_pr_loop(auto stk, auto out, auto lp, auto rp);
[[nodiscard]] std::tuple<std::optional<int64_t>, std::string> xa_std_unclosed_token(int64_t term);
[[nodiscard]] AlVal xa_std_dot_marker();
[[nodiscard]] std::tuple<AlSym, AlVal> xa_std_parse_loop(std::string s, int64_t idx, int64_t n, auto items, auto pfx, int64_t kind, auto parents);
[[nodiscard]] AlVal xa_std_sym_repr(auto s);
[[nodiscard]] AlVal xa_std_f64_scan_digits(auto s, auto i, auto n);
[[nodiscard]] AlVal xa_std_f64_parse(auto s);
[[nodiscard]] AlVal xa_std_kcmp_loop(auto stk);
[[nodiscard]] AlVal xa_std_sort_keys(auto ks);

/// Derives a literal "(" without embedding raw unbalanced parens in Stage-0 source strings.
[[nodiscard]] AlVal xa_std_lparen() {
  return al_string_ref("()", int64_t{0});
}

/// Derives a literal ")" without embedding raw unbalanced parens in Stage-0 source strings.
[[nodiscard]] AlVal xa_std_rparen() {
  return al_string_ref("()", int64_t{1});
}

/// Merges adjacent string pairs in one pass for O(N log N) balanced-tree string concatenation.
[[nodiscard]] AlVal xa_std_join_pass(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else if (al_is_null(al_tail(xs))) {
    return al_reverse(al_cons(al_head(xs), acc));
  } else {
    const auto m = al_cat(al_head(xs), al_nth(int64_t{1}, xs));
    return xa_std_join_pass(al_tail(al_tail(xs)), al_cons(m, acc));
  }
}

/// Joins a list of string chunks in one linear O(N) pass via native string-join.
[[nodiscard]] AlVal xa_std_join_chunks(auto xs) {
  return al_string_join(xs, "");
}

/// Reverses an accumulated chunk list and joins it in one linear O(N) pass via native string-join.
[[nodiscard]] AlVal xa_std_join_rev(auto rxs) {
  return al_string_join(al_reverse(rxs), "");
}

/// Builds an indentation string in 8-space chunks then single spaces to minimize conses.
[[nodiscard]] AlVal xa_std_spaces_loop(auto n, auto acc) {
  if (n <= int64_t{0}) {
    return xa_std_join_rev(acc);
  } else if (n >= int64_t{8}) {
    return xa_std_spaces_loop((n - int64_t{8}), al_cons("        ", acc));
  } else {
    return xa_std_spaces_loop((n - int64_t{1}), al_cons(" ", acc));
  }
}

/// Returns a string of n ASCII spaces for pretty-printer indentation.
[[nodiscard]] AlVal xa_std_spaces(auto n) {
  return xa_std_spaces_loop(n, nullptr);
}

/// Tail-recursively counts list elements for pretty-printer arity dispatch.
[[nodiscard]] AlVal xa_std_list_len_loop(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return acc;
  } else {
    return xa_std_list_len_loop(al_tail(xs), (acc + int64_t{1}));
  }
}

/// Checks whether a value is nil-terminated so dotted pairs are formatted flat instead of as special forms.
[[nodiscard]] AlVal xa_std_proper_list_p(auto v) {
  if (al_is_null(v)) {
    return true;
  } else if (al_is_pair(v)) {
    return xa_std_proper_list_p(al_tail(v));
  } else {
    return nullptr;
  }
}

/// Maps backslash, quote, newline, tab, and CR byte codes to Lisp string escapes; passes others through.
[[nodiscard]] AlVal xa_std_esc_char(auto cc, auto ch) {
  if (al_equal(cc, int64_t{92})) {
    return "\\\\";
  } else if (al_equal(cc, int64_t{34})) {
    return "\\\"";
  } else if (al_equal(cc, int64_t{10})) {
    return "\\n";
  } else if (al_equal(cc, int64_t{9})) {
    return "\\t";
  } else if (al_equal(cc, int64_t{13})) {
    return "\\r";
  } else {
    return ch;
  }
}

/// Scans ahead to the next byte needing string escaping so plain runs can be sliced verbatim.
[[nodiscard]] AlVal xa_std_esc_run(auto s, auto idx, auto lim) {
  if (idx >= lim) {
    return idx;
  } else {
    const auto cc = al_at(s, idx);
    if ((cc == int64_t{92}) ||
      (cc == int64_t{34}) ||
      (cc == int64_t{10}) ||
      (cc == int64_t{9}) ||
      (cc == int64_t{13})) {
      return idx;
    } else {
      return xa_std_esc_run(s, al_fx_add(idx, int64_t{1}), lim);
    }
  }
}

/// Alternates raw string slices with escaped characters and appends the closing quote at lim.
[[nodiscard]] AlVal xa_std_esc_loop(auto s, auto idx, auto lim, auto acc) {
  const auto e = xa_std_esc_run(s, idx, lim);
  const auto acc2 = al_if((e > idx), [&]() { return al_cons(al_sub(s, idx, e), acc); }, [&]() { return acc; });
  if (e >= lim) {
    return xa_std_join_rev(al_cons("\"", acc2));
  } else {
    return xa_std_esc_loop(
      s,
      al_fx_add(e, int64_t{1}),
      lim,
      al_cons(xa_std_esc_char(al_at(s, e), nullptr), acc2)
    );
  }
}

/// Formats a string as a double-quoted, backslash-escaped Lisp literal.
[[nodiscard]] AlVal xa_std_escape_str(auto s) {
  return xa_std_esc_loop(s, int64_t{0}, al_len(s), al_list("\""));
}

/// Recognizes 2-element (quote x) lists so the formatter prints them concisely as 'x.
[[nodiscard]] AlVal xa_std_is_quote_form(auto v) {
  if (al_is_null(al_is_pair(v))) {
    return nullptr;
  } else {
    const auto hd = al_head(v);
    if (!(al_equal(hd, al_sym("quote")))) {
      return nullptr;
    } else {
      const auto tl = al_tail(v);
      if (al_is_null(al_is_pair(tl))) {
        return nullptr;
      } else {
        return al_is_null(al_tail(tl));
      }
    }
  }
}

/// Splits a proper or improper list into (values reversed-elements final-tail) iteratively.
[[nodiscard]] std::tuple<std::vector<AlVal>, AlVal> xa_std_collect_list(auto cur, std::vector<AlVal> acc) {
  if (al_is_pair(cur)) {
    return xa_std_collect_list(al_tail(cur), al_cons(al_head(cur), acc));
  } else {
    return std::make_tuple(acc, cur);
  }
}

/// Pushes formatter jobs in print order; tag 2 emits a leading space before its datum.
[[nodiscard]] AlVal xa_std_push_rev_elems(auto relems, auto stk) {
  if (al_is_null(relems)) {
    return stk;
  } else {
    const auto itm = al_head(relems);
    const auto nxt = al_tail(relems);
    if (al_is_null(nxt)) {
      return al_cons(al_cons(int64_t{1}, itm), stk);
    } else {
      return xa_std_push_rev_elems(nxt, al_cons(al_cons(int64_t{2}, itm), stk));
    }
  }
}

/// Formats a cons cell as 'x for quote forms or schedules its parenthesized/dotted elements on the worklist.
[[nodiscard]] AlVal xa_std_fmt_pair(auto item, auto stk, auto out, auto lp, auto rp) {
  if (al_truthy(xa_std_is_quote_form(item))) {
    return xa_std_fmt_loop(
      al_cons(al_cons(int64_t{1}, al_nth(int64_t{1}, item)), stk),
      al_cons("'", out),
      lp,
      rp
    );
  } else {
    const auto [relems, tail] = xa_std_collect_list(item, {});
    const auto s1 = al_cons(al_cons(int64_t{0}, rp), stk);
    const auto s2 = xa_std_fmt_pair_tail(tail, s1);
    const auto s3 = xa_std_push_rev_elems(relems, s2);
    return xa_std_fmt_loop(s3, al_cons(lp, out), lp, rp);
  }
}

/// Pushes " . " and a non-nil dotted tail onto the formatter worklist before the closing paren.
[[nodiscard]] AlVal xa_std_fmt_pair_tail(auto tail, auto stk) {
  if (al_is_null(tail)) {
    return stk;
  } else {
    const auto s1 = al_cons(al_cons(int64_t{1}, tail), stk);
    return al_cons(al_cons(int64_t{0}, " . "), s1);
  }
}

/// Iterative formatter worklist: raw text (0), datum (1), or space then datum (2).
/// Unknown runtime handles use builtin format-sexp.
[[nodiscard]] AlVal xa_std_fmt_loop(auto stk, auto out, auto lp, auto rp) {
  if (al_is_null(stk)) {
    return xa_std_join_rev(out);
  } else {
    const auto top = al_head(stk);
    const auto rem = al_tail(stk);
    const auto tag = al_head(top);
    const auto item = al_tail(top);
    const auto out1 = al_if((tag == int64_t{2}), [&]() { return al_cons(" ", out); }, [&]() { return out; });
    if (tag == int64_t{0}) {
      return xa_std_fmt_loop(rem, al_cons(item, out1), lp, rp);
    } else if (al_is_null(item)) {
      return xa_std_fmt_loop(rem, al_cons("nil", out1), lp, rp);
    } else if (al_is_sym(item)) {
      return xa_std_fmt_loop(rem, al_cons(xa_std_sym_repr(al_str(item)), out1), lp, rp);
    } else if (al_is_int(item)) {
      return xa_std_fmt_loop(rem, al_cons(al_str(item), out1), lp, rp);
    } else if (al_is_str(item)) {
      return xa_std_fmt_loop(rem, al_cons(xa_std_escape_str(item), out1), lp, rp);
    } else if (al_is_pair(item)) {
      return xa_std_fmt_pair(item, rem, out1, lp, rp);
    } else {
      return xa_std_fmt_loop(rem, al_cons(al_format_sexp(item), out1), lp, rp);
    }
  }
}

/// Tail-recursive single-line S-expression serializer safe on arbitrarily deep structures.
[[nodiscard]] AlVal xa_std_format_sexp(auto val) {
  const auto lp = xa_std_lparen();
  const auto rp = xa_std_rparen();
  const auto job = al_cons(int64_t{1}, val);
  return xa_std_fmt_loop(al_list(job), nullptr, lp, rp);
}

/// Pushes reversed subforms onto the pretty-printer stack with a shared column indent and separator.
[[nodiscard]] AlVal xa_std_push_pretty_rev(auto ritems, auto ind, auto sep, auto stk) {
  if (al_is_null(ritems)) {
    return stk;
  } else {
    const auto itm = al_head(ritems);
    [[maybe_unused]] const auto _x_th_1 = stk;
    [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(int64_t{1}, itm, ind), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(int64_t{0}, sep, int64_t{0}), _x_th_2);
    return xa_std_push_pretty_rev(al_tail(ritems), ind, sep, _x_th_3);
  }
}

/// Joins single-line representations of a defun body with spaces to test whether it fits in 88 columns.
[[nodiscard]] AlVal xa_std_fmt_defun_flat(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return xa_std_join_rev(acc);
  } else {
    const auto s = xa_std_format_sexp(al_head(xs));
    const auto nxt = al_tail(xs);
    if (al_is_null(nxt)) {
      return xa_std_join_rev(al_cons(s, acc));
    } else {
      return xa_std_fmt_defun_flat(nxt, al_cons(" ", al_cons(s, acc)));
    }
  }
}

/// Formats (defun ...) flat when within 88 columns, otherwise breaks body forms at ind + 2.
[[nodiscard]] AlVal xa_std_pr_defun(auto val, auto ind, auto stk, auto out, auto lp, auto rp) {
  const auto nm = xa_std_format_sexp(al_nth(int64_t{1}, val));
  const auto ps = al_nth(int64_t{2}, val);
  const auto body = al_tail(al_tail(al_tail(val)));
  const auto pstr = xa_std_pr_params(ps, lp, rp);
  const auto hdr = al_cat(lp, al_cat("defun ", al_cat(nm, al_cat(" ", pstr))));
  const auto bflat = xa_std_fmt_defun_flat(body, nullptr);
  const auto flat = al_cat(hdr, al_cat(" ", al_cat(bflat, rp)));
  const auto totlen = (al_len(flat) + ind);
  if (totlen <= int64_t{88}) {
    return xa_std_pr_loop(stk, al_cons(flat, out), lp, rp);
  } else {
    const auto nind = (ind + int64_t{2});
    const auto pad = al_cat("\n", xa_std_spaces(nind));
    const auto s1 = al_cons(al_list(int64_t{0}, rp, int64_t{0}), stk);
    const auto s2 = xa_std_push_pretty_rev(al_reverse(body), nind, pad, s1);
    return xa_std_pr_loop(s2, al_cons(hdr, out), lp, rp);
  }
}

/// Formats a defun parameter list as () when empty instead of nil.
[[nodiscard]] AlVal xa_std_pr_params(auto ps, auto lp, auto rp) {
  if (al_is_null(ps)) {
    return al_cat(lp, rp);
  } else {
    return xa_std_format_sexp(ps);
  }
}

/// Multi-line layout for let aligning bindings at ind + 6 and body forms at ind + 2.
[[nodiscard]] AlVal xa_std_pr_let(auto val, auto ind, auto stk, auto out, auto lp, auto rp) {
  const auto bnds = al_nth(int64_t{1}, val);
  const auto body = al_tail(al_tail(val));
  const auto bindind = (ind + int64_t{6});
  const auto bodyind = (ind + int64_t{2});
  const auto bpad = al_cat("\n", xa_std_spaces(bindind));
  const auto pad = al_cat("\n", xa_std_spaces(bodyind));
  const auto s1 = al_cons(al_list(int64_t{0}, rp, int64_t{0}), stk);
  const auto s2 = xa_std_push_pretty_rev(al_reverse(body), bodyind, pad, s1);
  const auto s3 = al_cons(al_list(int64_t{0}, rp, int64_t{0}), s2);
  const auto s4 = xa_std_push_pretty_rev(al_reverse(al_tail(bnds)), bindind, bpad, s3);
  const auto s5 = al_cons(al_list(int64_t{1}, al_head(bnds), bindind), s4);
  const auto open = al_cat(lp, al_cat("let ", lp));
  return xa_std_pr_loop(s5, al_cons(open, out), lp, rp);
}

/// Multi-line layout for if placing the test at ind + 4 and then/else branches at ind + 2.
[[nodiscard]] AlVal xa_std_pr_if(auto val, auto ind, auto stk, auto out, auto lp, auto rp) {
  const auto tst = al_nth(int64_t{1}, val);
  const auto thn = al_nth(int64_t{2}, val);
  const auto r3 = al_tail(al_tail(al_tail(val)));
  const auto pad = al_cat("\n", xa_std_spaces((ind + int64_t{2})));
  const auto s1 = al_cons(al_list(int64_t{0}, rp, int64_t{0}), stk);
  const auto s2 = xa_std_pr_if_alt(r3, (ind + int64_t{2}), pad, s1);
  const auto s3 = al_cons(al_list(int64_t{1}, thn, (ind + int64_t{2})), s2);
  const auto s4 = al_cons(al_list(int64_t{0}, pad, int64_t{0}), s3);
  const auto s5 = al_cons(al_list(int64_t{1}, tst, (ind + int64_t{4})), s4);
  const auto open = al_cat(lp, "if ");
  return xa_std_pr_loop(s5, al_cons(open, out), lp, rp);
}

/// Pushes the optional else branch of an if form onto the pretty-printer worklist when present.
[[nodiscard]] AlVal xa_std_pr_if_alt(auto r3, auto ind, auto pad, auto stk) {
  if (al_is_null(r3)) {
    return stk;
  } else {
    const auto s1 = al_cons(al_list(int64_t{1}, al_head(r3), ind), stk);
    return al_cons(al_list(int64_t{0}, pad, int64_t{0}), s1);
  }
}

/// Generic multi-line layout placing each argument of a head form (progn/list/and/or/catch-return) at ind + 2.
[[nodiscard]] AlVal xa_std_pr_block(auto name, auto items, auto ind, auto stk, auto out, auto lp, auto rp) {
  const auto nind = (ind + int64_t{2});
  const auto pad = al_cat("\n", xa_std_spaces(nind));
  const auto s1 = al_cons(al_list(int64_t{0}, rp, int64_t{0}), stk);
  const auto s2 = xa_std_push_pretty_rev(al_reverse(items), nind, pad, s1);
  const auto open = al_cat(lp, name);
  return xa_std_pr_loop(s2, al_cons(open, out), lp, rp);
}

/// Multi-line layout for while keeping the condition inline at ind + 7 and indenting body forms at ind + 2.
[[nodiscard]] AlVal xa_std_pr_while(auto val, auto ind, auto stk, auto out, auto lp, auto rp) {
  const auto cond = al_nth(int64_t{1}, val);
  const auto body = al_tail(al_tail(val));
  const auto nind = (ind + int64_t{2});
  const auto pad = al_cat("\n", xa_std_spaces(nind));
  const auto s1 = al_cons(al_list(int64_t{0}, rp, int64_t{0}), stk);
  const auto s2 = xa_std_push_pretty_rev(al_reverse(body), nind, pad, s1);
  const auto s3 = al_cons(al_list(int64_t{1}, cond, (ind + int64_t{7})), s2);
  const auto open = al_cat(lp, "while ");
  return xa_std_pr_loop(s3, al_cons(open, out), lp, rp);
}

/// Chooses between 88-column single-line output and form-specific multi-line layouts.
[[nodiscard]] AlVal xa_std_pr_dispatch(auto val, auto ind, auto stk, auto out, auto lp, auto rp) {
  const auto hd = al_head(val);
  const auto n = xa_std_list_len_loop(val, int64_t{0});
  if (al_equal(hd, al_sym("defun")) && (n >= int64_t{4})) {
    return xa_std_pr_defun(val, ind, stk, out, lp, rp);
  } else {
    const auto flat = xa_std_format_sexp(val);
    const auto totlen = (al_len(flat) + ind);
    if (totlen <= int64_t{88}) {
      return xa_std_pr_loop(stk, al_cons(flat, out), lp, rp);
    } else if (al_equal(hd, al_sym("let")) && (n >= int64_t{3}) && al_is_pair(al_nth(int64_t{1}, val))) {
      return xa_std_pr_let(val, ind, stk, out, lp, rp);
    } else if (al_equal(hd, al_sym("if")) && al_equal(n, int64_t{3})) {
      return xa_std_pr_if(val, ind, stk, out, lp, rp);
    } else if (al_equal(hd, al_sym("if")) && al_equal(n, int64_t{4})) {
      return xa_std_pr_if(val, ind, stk, out, lp, rp);
    } else if (al_equal(hd, al_sym("list")) && (n >= int64_t{4})) {
      return xa_std_pr_block("list", al_tail(val), ind, stk, out, lp, rp);
    } else if (al_equal(hd, al_sym("catch-return")) && (n >= int64_t{2})) {
      return xa_std_pr_block("catch-return", al_tail(val), ind, stk, out, lp, rp);
    } else if (al_equal(hd, al_sym("while")) && (n >= int64_t{3})) {
      return xa_std_pr_while(val, ind, stk, out, lp, rp);
    } else if (al_equal(hd, al_sym("progn")) && (n >= int64_t{2})) {
      return xa_std_pr_block("progn", al_tail(val), ind, stk, out, lp, rp);
    } else if (al_equal(hd, al_sym("and")) && (n >= int64_t{3})) {
      return xa_std_pr_block("and", al_tail(val), ind, stk, out, lp, rp);
    } else if (al_equal(hd, al_sym("or")) && (n >= int64_t{3})) {
      return xa_std_pr_block("or", al_tail(val), ind, stk, out, lp, rp);
    } else {
      return xa_std_pr_loop(stk, al_cons(flat, out), lp, rp);
    }
  }
}

/// Iterative worklist driver (tag 0 = raw text, tag 1 = form + indent) for 88-column pretty-printing.
[[nodiscard]] AlVal xa_std_pr_loop(auto stk, auto out, auto lp, auto rp) {
  if (al_is_null(stk)) {
    return xa_std_join_rev(out);
  } else {
    const auto top = al_head(stk);
    const auto rem = al_tail(stk);
    const auto tag = al_head(top);
    const auto val = al_nth(int64_t{1}, top);
    const auto ind = al_nth(int64_t{2}, top);
    if (al_equal(tag, int64_t{0})) {
      return xa_std_pr_loop(rem, al_cons(val, out), lp, rp);
    } else if (al_is_null(al_is_pair(val))) {
      return xa_std_pr_loop(rem, al_cons(xa_std_format_sexp(val), out), lp, rp);
    } else if (al_is_null(xa_std_proper_list_p(val))) {
      return xa_std_pr_loop(rem, al_cons(xa_std_format_sexp(val), out), lp, rp);
    } else {
      return xa_std_pr_dispatch(val, ind, rem, out, lp, rp);
    }
  }
}

/// Pretty-prints top-level forms separated by blank lines with a single trailing newline.
[[nodiscard]] AlVal xa_std_format_prog_loop(auto forms, auto acc, auto lp, auto rp) {
  if (al_is_null(forms)) {
    return xa_std_join_rev(al_cons("\n", acc));
  } else {
    const auto job = al_list(int64_t{1}, al_head(forms), int64_t{0});
    const auto fstr = xa_std_pr_loop(al_list(job), nullptr, lp, rp);
    const auto nxt = al_tail(forms);
    if (al_is_null(nxt)) {
      return xa_std_format_prog_loop(nxt, al_cons(fstr, acc), lp, rp);
    } else {
      return xa_std_format_prog_loop(nxt, al_cons("\n\n", al_cons(fstr, acc)), lp, rp);
    }
  }
}

/// Formats a list of top-level forms into an 88-column program string, or "" when empty.
[[nodiscard]] AlVal xa_std_format_program(auto forms) {
  if (al_is_null(forms)) {
    return "";
  } else {
    const auto lp = xa_std_lparen();
    const auto rp = xa_std_rparen();
    return xa_std_format_prog_loop(forms, nullptr, lp, rp);
  }
}

/// Recognizes ASCII whitespace bytes (space, LF, tab, CR) for the Lisp tokenizer.
[[nodiscard]] AlVal xa_std_is_ws(auto cc) {
  return ((cc == int64_t{32}) || (cc == int64_t{10}) || (cc == int64_t{9}) || (cc == int64_t{13}));
}

/// Advances past contiguous ASCII whitespace in a tight 3-argument loop (Stage-0 compliant).
[[nodiscard]] int64_t xa_std_skip_ws(std::string s, int64_t idx, int64_t n) {
  if (idx >= n) {
    return idx;
  } else {
    const auto cc = al_at(s, idx);
    if ((cc == int64_t{32}) || (cc == int64_t{10}) || (cc == int64_t{9}) || (cc == int64_t{13})) {
      return xa_std_skip_ws(s, al_fx_add(idx, int64_t{1}), n);
    } else {
      return idx;
    }
  }
}

/// Recognizes whitespace and punctuation that terminate a bare atom. The mask marks bytes
/// 9, 10, 13, 32, 34, 39, 40, 41, 44, 59; backtick (96) is outside fixnum-mask range.
[[nodiscard]] AlVal xa_std_is_delim(auto cc) {
  return (((cc < int64_t{60}) &&
      (!((al_shr(int64_t{576482214255011328LL}, cc) & int64_t{1}) == int64_t{0}))) ||
    (cc == int64_t{96}));
}

/// Advances past a ';' line comment up to (without consuming) the terminating LF or EOF.
[[nodiscard]] AlVal xa_std_skip_comment(auto s, auto idx, auto n) {
  const auto end = al_string_find(s, "\n", idx);
  if (end < int64_t{0}) {
    return n;
  } else {
    return end;
  }
}

/// Scans from after a bare atom's first byte to its delimiter or EOF, with inlined delimiter test.
[[nodiscard]] int64_t xa_std_scan_atom(std::string s, int64_t idx, int64_t n) {
  if (idx >= n) {
    return idx;
  } else {
    const auto cc = al_at(s, idx);
    if (cc > int64_t{96}) {
      return xa_std_scan_atom(s, al_fx_add(idx, int64_t{1}), n);
    } else if (cc >= int64_t{60}) {
      if (cc == int64_t{96}) {
        return idx;
      } else {
        return xa_std_scan_atom(s, al_fx_add(idx, int64_t{1}), n);
      }
    } else if ((al_shr(int64_t{576482214255011328LL}, cc) & int64_t{1}) == int64_t{0}) {
      return xa_std_scan_atom(s, al_fx_add(idx, int64_t{1}), n);
    } else {
      return idx;
    }
  }
}

/// Decodes single-character escape codes (n, t, r, ", \), passing unrecognized escaped chars literally.
[[nodiscard]] AlVal xa_std_unesc(auto ch) {
  if (al_equal(ch, "n")) {
    return "\n";
  } else if (al_equal(ch, "t")) {
    return "\t";
  } else if (al_equal(ch, "r")) {
    return "\r";
  } else if (al_equal(ch, "\"")) {
    return "\"";
  } else if (al_equal(ch, "\\")) {
    return "\\";
  } else {
    return ch;
  }
}

/// Scans a string or |symbol| body up to its closing delimiter or backslash without allocating slices.
[[nodiscard]] AlVal xa_std_scan_run(auto s, auto idx, auto n, auto term) {
  if (idx >= n) {
    return idx;
  } else {
    const auto cc = al_at(s, idx);
    if ((cc == term) || (cc == int64_t{92})) {
      return idx;
    } else {
      return xa_std_scan_run(s, al_fx_add(idx, int64_t{1}), n, term);
    }
  }
}

/// Scans a delimited string (34) or |symbol| (124) into (values next-idx text), or (values nil msg) if unterminated.
[[nodiscard]] std::tuple<std::optional<int64_t>, std::string> xa_std_scan_str(std::string s, int64_t idx, int64_t n, std::vector<AlVal> acc, int64_t term) {
  const auto e = xa_std_scan_run(s, idx, n, term);
  const auto acc2 = al_if((e > idx), [&]() { return al_cons(al_sub(s, idx, e), acc); }, [&]() { return acc; });
  if (al_fx_add(e, int64_t{1}) >= n) {
    if ((e < n) && (al_at(s, e) == term)) {
      return std::make_tuple(al_fx_add(e, int64_t{1}), xa_std_join_rev(acc2));
    } else {
      return xa_std_unclosed_token(term);
    }
  } else if (al_at(s, e) == term) {
    return std::make_tuple(al_fx_add(e, int64_t{1}), xa_std_join_rev(acc2));
  } else {
    return xa_std_scan_str(
      s,
      al_fx_add(e, int64_t{2}),
      n,
      al_cons(xa_std_unesc(al_string_ref(s, al_fx_add(e, int64_t{1}))), acc2),
      term
    );
  }
}

/// Consumes one backslash-escaped character; kept for bootstrap stdlib parity (xa-std-scan-str is self-tail-recursive).
[[nodiscard]] std::tuple<std::optional<int64_t>, std::string> xa_std_scan_str_esc(std::string s, int64_t idx, int64_t n, std::vector<AlVal> acc, int64_t term) {
  return xa_std_scan_str(
    s,
    al_fx_add(idx, int64_t{2}),
    n,
    al_cons(xa_std_unesc(al_string_ref(s, al_fx_add(idx, int64_t{1}))), acc),
    term
  );
}

/// Slices one delimited token with no temporary chunk list on the common unescaped path.
[[nodiscard]] std::tuple<std::optional<int64_t>, std::string> xa_std_read_delimited(std::string s, int64_t idx, int64_t n, int64_t term) {
  const auto end = xa_std_scan_run(s, idx, n, term);
  if (end >= n) {
    return xa_std_unclosed_token(term);
  } else if (al_at(s, end) == term) {
    return std::make_tuple(al_fx_add(end, int64_t{1}), al_sub(s, idx, end));
  } else if (al_fx_add(end, int64_t{1}) >= n) {
    return xa_std_unclosed_token(term);
  } else {
    return xa_std_scan_str(
      s,
      al_fx_add(end, int64_t{2}),
      n,
      al_cons(xa_std_unesc(al_string_ref(s, al_fx_add(end, int64_t{1}))), al_if((end > idx), [&]() { return al_list(al_sub(s, idx, end)); }, [&]() { return nullptr; })),
      term
    );
  }
}

/// Reads one string token, preserving its case and bytes.
[[nodiscard]] std::tuple<std::optional<int64_t>, std::string> xa_std_tok_str(std::string s, int64_t idx, int64_t n) {
  return xa_std_read_delimited(s, idx, n, int64_t{34});
}

/// Reads one bar symbol token; the caller interns the text after a successful read.
[[nodiscard]] std::tuple<std::optional<int64_t>, std::string> xa_std_tok_bar(std::string s, int64_t idx, int64_t n) {
  return xa_std_read_delimited(s, idx, n, int64_t{124});
}

/// Advances from the start of a comment's body to EOF or the next line.
[[nodiscard]] int64_t xa_std_tok_comment(std::string s, int64_t idx, int64_t n) {
  const auto end = xa_std_skip_comment(s, idx, n);
  if (end < n) {
    return al_fx_add(end, int64_t{1});
  } else {
    return n;
  }
}

/// Selects the same diagnostic at EOF whether or not the token contained escapes.
[[nodiscard]] std::tuple<std::optional<int64_t>, std::string> xa_std_unclosed_token(int64_t term) {
  return std::make_tuple(std::nullopt, ((term == int64_t{34}) ? al_str("Unterminated string literal") : al_str("Unterminated |symbol|")));
}

/// Checks the suffix for lexical errors, which take precedence over an earlier structural error.
/// Kept under the tokenizer's name so an older compiler can bootstrap this stdlib.
[[nodiscard]] std::tuple<AlSym, AlVal> xa_std_tok_loop(std::string s, int64_t idx, int64_t n, std::string msg) {
  if (idx >= n) {
    return std::make_tuple(al_sym("err"), msg);
  } else {
    const auto cc = al_at(s, idx);
    const auto next = al_fx_add(idx, int64_t{1});
    if (cc == int64_t{59}) {
      return xa_std_tok_loop(s, xa_std_skip_comment(s, next, n), n, msg);
    } else if ((cc == int64_t{34}) || (cc == int64_t{124})) {
      const auto [nidx, sv] = xa_std_read_delimited(s, next, n, cc);
      if (al_is_null(nidx)) {
        return std::make_tuple(al_sym("err"), sv);
      } else {
        return xa_std_tok_loop(s, nidx, n, msg);
      }
    } else if ((cc == int64_t{44}) && (next < n) && (al_at(s, next) == int64_t{64})) {
      return xa_std_tok_loop(s, al_fx_add(next, int64_t{1}), n, msg);
    } else if (al_truthy(xa_std_is_delim(cc))) {
      return xa_std_tok_loop(s, next, n, msg);
    } else {
      return xa_std_tok_loop(s, xa_std_scan_atom(s, next, n), n, msg);
    }
  }
}

/// Checks that every byte in [idx, n) is an ASCII decimal digit '0'..'9'.
[[nodiscard]] bool xa_std_all_digits(std::string s, int64_t idx, int64_t n) {
  if (idx >= n) {
    return true;
  } else {
    const auto cc = al_at(s, idx);
    if ((cc < int64_t{48}) || (cc > int64_t{57})) {
      return false;
    } else {
      return xa_std_all_digits(s, al_fx_add(idx, int64_t{1}), n);
    }
  }
}

/// Recognizes base-10 integer literals (optional leading '-' followed by one or more digits).
[[nodiscard]] bool xa_std_is_int_str(std::string s) {
  const auto n = al_len(s);
  return ((n > int64_t{0}) &&
    xa_std_all_digits(
      s,
      (((n > int64_t{1}) && (al_at_c<0>(s) == int64_t{45})) ? int64_t{1} : int64_t{0}),
      n
    ));
}

/// ---- f64 literal syntax ----
/// An atom token is an f64 literal iff it is  [+-]? DIGITS ( "." DIGITS )? ( [eE] [+-]? DIGITS )?  with at least one of
/// the fraction / the exponent present and nothing left over (1.5  -0.5  1e5  1.0e+22  2E-3).  "1." ".5" "1e" "e5"
/// "1.2.3" "0x1f" "a.b" "1/2" stay symbols; inf / nan have no literal.  Value: xa-std-f64-parse (correctly rounded).
/// Validates an optional [eE][+-]?DIGITS exponent suffix, returning -1 if malformed or i unchanged if absent.
[[nodiscard]] AlVal xa_std_fl_exp_end(auto s, auto i, auto n) {
  if ((i < n) && (al_equal(al_at(s, i), int64_t{101}) || al_equal(al_at(s, i), int64_t{69}))) {
    const auto j = [&]() -> AlVal {
      if (((i + int64_t{1}) < n) &&
        (al_equal(al_at(s, (i + int64_t{1})), int64_t{45}) ||
          al_equal(al_at(s, (i + int64_t{1})), int64_t{43}))) {
        return (i + int64_t{2});
      } else {
        return (i + int64_t{1});
      }
    }();
    const auto k = xa_std_f64_scan_digits(s, j, n);
    if (al_equal(k, j)) {
      return int64_t{-1};
    } else {
      return k;
    }
  } else {
    return i;
  }
}

/// Tests whether an atom matches the exact f64 literal grammar (digits with fraction and/or exponent).
[[nodiscard]] AlVal xa_std_fl_lit_p(auto s) {
  const auto n = al_len(s);
  const auto c0 = al_if((n > int64_t{0}), [&]() { return al_at_c<0>(s); }, [&]() { return int64_t{0}; });
  const auto i1 = ((al_equal(c0, int64_t{45}) || al_equal(c0, int64_t{43})) ? int64_t{1} : int64_t{0});
  const auto e1 = xa_std_f64_scan_digits(s, i1, n);
  if (al_equal(e1, i1)) {
    return nullptr;
  } else {
    const auto dot = ((e1 < n) && al_equal(al_at(s, e1), int64_t{46}));
    const auto e2 = al_if(al_truthy(dot), [&]() { return xa_std_f64_scan_digits(s, (e1 + int64_t{1}), n); }, [&]() { return e1; });
    if (al_truthy(dot) && al_equal(e2, (e1 + int64_t{1}))) {
      return nullptr;
    } else {
      const auto e3 = xa_std_fl_exp_end(s, e2, n);
      return al_and(
        al_equal(e3, n),
        [&]() -> AlVal {
          return al_or(dot, [&]() -> AlVal { return (e3 > e2); });
        }
      );
    }
  }
}

/// Folds up to 18 ASCII decimal digits directly from s[idx..end) without slicing; returns -1 on any non-digit.
[[nodiscard]] int64_t xa_std_parse_fixnum(std::string s, int64_t idx, int64_t end, int64_t acc) {
  if (idx >= end) {
    return acc;
  } else {
    const auto d = al_fx_sub(al_at(s, idx), int64_t{48});
    if ((d >= int64_t{0}) && (d <= int64_t{9})) {
      return xa_std_parse_fixnum(
        s,
        al_fx_add(idx, int64_t{1}),
        end,
        al_fx_add(al_fx_mul(acc, int64_t{10}), d)
      );
    } else {
      return int64_t{-1};
    }
  }
}

/// Converts an atom span with zero heap allocation for t, nil, +, -, and <=18-digit fixnums.
[[nodiscard]] AlVal xa_std_parse_atom(auto s, auto idx, auto end, auto cc) {
  const auto n = al_fx_sub(end, idx);
  if ((cc >= int64_t{48}) && (cc <= int64_t{57})) {
    if (n == int64_t{1}) {
      return al_fx_sub(cc, int64_t{48});
    } else if (n <= int64_t{18}) {
      const auto v = xa_std_parse_fixnum(
        al_narrow<std::string>(s),
        al_fx_add(idx, int64_t{1}),
        al_narrow<int64_t>(end),
        al_fx_sub(cc, int64_t{48})
      );
      if (v >= int64_t{0}) {
        return v;
      } else {
        const auto text = al_sub(s, idx, end);
        if (al_truthy(xa_std_fl_lit_p(text))) {
          return xa_std_f64_parse(text);
        } else {
          return al_sym(text);
        }
      }
    } else {
      const auto text = al_sub(s, idx, end);
      if (xa_std_is_int_str(text)) {
        return al_int(text);
      } else if (al_truthy(xa_std_fl_lit_p(text))) {
        return xa_std_f64_parse(text);
      } else {
        return al_sym(text);
      }
    }
  } else if (cc == int64_t{45}) {
    if (n == int64_t{1}) {
      return al_sym("-");
    } else if (n <= int64_t{19}) {
      const auto v = xa_std_parse_fixnum(
        al_narrow<std::string>(s),
        al_fx_add(idx, int64_t{1}),
        al_narrow<int64_t>(end),
        int64_t{0}
      );
      if (v >= int64_t{0}) {
        return al_fx_sub(int64_t{0}, v);
      } else {
        const auto text = al_sub(s, idx, end);
        if (al_truthy(xa_std_fl_lit_p(text))) {
          return xa_std_f64_parse(text);
        } else {
          return al_sym(text);
        }
      }
    } else {
      const auto text = al_sub(s, idx, end);
      if (xa_std_is_int_str(text)) {
        return al_int(text);
      } else if (al_truthy(xa_std_fl_lit_p(text))) {
        return xa_std_f64_parse(text);
      } else {
        return al_sym(text);
      }
    }
  } else if ((n == int64_t{1}) && ((cc == int64_t{116}) || (cc == int64_t{84}))) {
    return true;
  } else if ((n == int64_t{3}) &&
    ((cc == int64_t{110}) || (cc == int64_t{78})) &&
    al_truthy([&]() -> AlVal {
      const auto c1 = al_at(s, al_fx_add(idx, int64_t{1}));
      const auto c2 = al_at(s, al_fx_add(idx, int64_t{2}));
      return (((c1 == int64_t{105}) || (c1 == int64_t{73})) &&
        ((c2 == int64_t{108}) || (c2 == int64_t{76})));
    }())) {
    return nullptr;
  } else if (cc == int64_t{43}) {
    if (n == int64_t{1}) {
      return al_sym("+");
    } else {
      const auto text = al_sub(s, idx, end);
      if (al_truthy(xa_std_fl_lit_p(text))) {
        return xa_std_f64_parse(text);
      } else {
        return al_sym(text);
      }
    }
  } else if ((n == int64_t{1}) && (cc == int64_t{46})) {
    return xa_std_dot_marker();
  } else {
    return al_sym(al_sub(s, idx, end));
  }
}

/// Wraps a datum in accumulated reader-prefix symbols (quote/quasiquote/unquote*) from innermost out.
[[nodiscard]] AlVal xa_std_wrap_quotes(auto val, auto pfxs) {
  if (al_is_null(pfxs)) {
    return val;
  } else {
    return xa_std_wrap_quotes(al_list(al_head(pfxs), val), al_tail(pfxs));
  }
}

/// A bare unescaped "." token is read as the dotted-pair marker: an f64 NaN, a value no other token can produce (there is
/// no NaN literal). Where it is not the penultimate item of a list it turns back into the symbol '.; the quoted token
/// |.| and (quote .) are ordinary symbols and never mark a dot.
[[nodiscard]] AlVal xa_std_dot_marker() {
  return (al_f64(int64_t{0}) / al_f64(int64_t{0}));
}

/// Identifies the NaN dotted-pair sentinel via x != x (unique because NaN has no reader literal).
[[nodiscard]] AlVal xa_std_dot_p(auto x) {
  if (al_is_f64(x)) {
    return (!(x == x));
  } else {
    return nullptr;
  }
}

/// Restores a dotted-pair sentinel to the ordinary symbol '. when not acting as a cons separator.
[[nodiscard]] AlVal xa_std_undot(auto x) {
  if (al_truthy(xa_std_dot_p(x))) {
    return al_sym(".");
  } else {
    return x;
  }
}

/// Reverses accumulated frame elements into forward order while turning any stray dot sentinels into '.
[[nodiscard]] AlVal xa_std_fix_dots(auto ritems, auto acc) {
  if (al_is_null(ritems)) {
    return acc;
  } else {
    return xa_std_fix_dots(al_tail(ritems), al_cons(xa_std_undot(al_head(ritems)), acc));
  }
}

/// Folds reversed head items onto an explicit dotted tail while normalizing any stray dot sentinels.
[[nodiscard]] AlVal xa_std_build_list_rev(auto ritems, auto acc) {
  if (al_is_null(ritems)) {
    return acc;
  } else {
    return xa_std_build_list_rev(al_tail(ritems), al_cons(xa_std_undot(al_head(ritems)), acc));
  }
}

/// Checks whether a reversed frame has >= 3 items with a bare dot sentinel in penultimate position.
[[nodiscard]] AlVal xa_std_dot_penult_p(auto ritems) {
  return al_and(
    al_is_pair(ritems),
    [&]() -> AlVal {
      return al_and(
        al_is_pair(al_tail(ritems)),
        [&]() -> AlVal {
          return al_and(
            al_is_pair(al_tail(al_tail(ritems))),
            [&]() -> AlVal {
              return xa_std_dot_p(al_nth(int64_t{1}, ritems));
            }
          );
        }
      );
    }
  );
}

/// Closes a (...) frame into a dotted pair list when penultimate is a bare dot, else a proper list.
[[nodiscard]] AlVal xa_std_close_list(auto ritems) {
  if (al_truthy(xa_std_dot_penult_p(ritems))) {
    return xa_std_build_list_rev(al_tail(al_tail(ritems)), xa_std_undot(al_head(ritems)));
  } else {
    return xa_std_fix_dots(ritems, nullptr);
  }
}

/// Closes a vector after the caller has rejected dotted-pair syntax.
[[nodiscard]] AlVal xa_std_close_vec(std::vector<AlVal> items) {
  return al_vec_from_list(xa_std_fix_dots(items, nullptr));
}

/// Constructs the active frame's value: dot-free frames use native reverse directly without scanning for sentinels.
[[nodiscard]] AlVal xa_std_close_frame(int64_t kind, std::vector<AlVal> items) {
  if (kind == int64_t{1}) {
    return al_reverse(items);
  } else if (kind == int64_t{2}) {
    return al_vec_from_list(al_reverse(items));
  } else if (kind == int64_t{5}) {
    return xa_std_close_list(items);
  } else {
    return xa_std_close_vec(items);
  }
}

/// Finalizes the top-level frame or reports an unmatched opening delimiter or prefix.
[[nodiscard]] std::tuple<AlSym, AlVal> xa_std_parse_end(auto items, auto pfx, auto parents) {
  if ((!al_is_null(parents)) || (!al_is_null(pfx))) {
    return std::make_tuple(al_sym("err"), "Unclosed '(' or '#(' or dangling quote");
  } else {
    return std::make_tuple(al_sym("ok"), xa_std_fix_dots(items, nullptr));
  }
}

/// Wraps pending prefixes and adds a non-dot value to the current frame (kept for bootstrap stdlib parity).
[[nodiscard]] std::tuple<AlSym, AlVal> xa_std_attach(auto val, std::string s, int64_t idx, int64_t n, auto items, auto pfx, int64_t kind, auto parents) {
  const auto v = al_if(al_is_null(pfx), [&]() { return val; }, [&]() { return xa_std_wrap_quotes(val, pfx); });
  return xa_std_parse_loop(s, idx, n, al_cons(v, items), nullptr, kind, parents);
}

/// Closes the active frame (kept for bootstrap stdlib parity; inlined in xa-std-parse-loop for O(1) Wasm stack).
[[nodiscard]] std::tuple<AlSym, AlVal> xa_std_parse_rparen(std::string s, int64_t idx, int64_t n, auto items, auto pfx, int64_t kind, auto parents) {
  if (al_is_null(parents)) {
    return xa_std_tok_loop(s, idx, n, "Unexpected ')'");
  } else if (!al_is_null(pfx)) {
    return xa_std_tok_loop(s, idx, n, "Dangling quote before ')'");
  } else if ((kind == int64_t{6}) && al_truthy(xa_std_dot_penult_p(items))) {
    return xa_std_tok_loop(s, idx, n, "Dotted pair syntax not allowed inside vector literal");
  } else {
    const auto val = xa_std_close_frame(kind, al_narrow<std::vector<AlVal>>(items));
    const auto parent = al_head(parents);
    const auto head = al_head(parent);
    const auto ppfx = al_tail(parent);
    const auto v = al_if(al_is_null(ppfx), [&]() { return val; }, [&]() { return xa_std_wrap_quotes(val, ppfx); });
    return xa_std_parse_loop(
      s,
      idx,
      n,
      al_cons(v, al_tail(head)),
      nullptr,
      al_head(head),
      al_tail(parents)
    );
  }
}

/// Reads an escaped string or symbol (kept for bootstrap stdlib parity; inlined in xa-std-parse-loop for O(1) Wasm stack).
[[nodiscard]] std::tuple<AlSym, AlVal> xa_std_parse_delimited(std::string s, int64_t idx, int64_t n, auto items, auto pfx, int64_t kind, auto parents, int64_t cc) {
  const auto [nidx, sv] = xa_std_read_delimited(s, idx, n, cc);
  if (al_is_null(nidx)) {
    return std::make_tuple(al_sym("err"), sv);
  } else {
    const auto val = al_if((cc == int64_t{124}), [&]() { return al_sym(sv); }, [&]() { return sv; });
    const auto v = al_if(al_is_null(pfx), [&]() { return val; }, [&]() { return xa_std_wrap_quotes(val, pfx); });
    return xa_std_parse_loop(s, nidx, n, al_cons(v, items), nullptr, kind, parents);
  }
}

/// Reads directly into reversed frame elements; bit 2 of kind marks frames containing a bare '.' sentinel.
/// Strictly self-tail-recursive so Wasm32 `--wasm-no-tail-call` parses arbitrarily large inputs in O(1) stack.
[[nodiscard]] std::tuple<AlSym, AlVal> xa_std_parse_loop(std::string s, int64_t idx, int64_t n, auto items, auto pfx, int64_t kind, auto parents) {
  const auto idx_2 = xa_std_skip_ws(s, idx, n);
  if (idx_2 >= n) {
    if (al_is_null(parents) && al_is_null(pfx) && (kind == int64_t{0})) {
      return std::make_tuple(al_sym("ok"), al_reverse(items));
    } else {
      return xa_std_parse_end(items, pfx, parents);
    }
  } else {
    const auto cc = al_at(s, idx_2);
    const auto next = al_fx_add(idx_2, int64_t{1});
    if (cc == int64_t{40}) {
      return xa_std_parse_loop(
        s,
        next,
        n,
        nullptr,
        nullptr,
        int64_t{1},
        al_cons(al_cons(al_cons(kind, items), pfx), parents)
      );
    } else if (cc == int64_t{41}) {
      if (al_is_null(parents)) {
        return xa_std_tok_loop(s, next, n, "Unexpected ')'");
      } else if (!al_is_null(pfx)) {
        return xa_std_tok_loop(s, next, n, "Dangling quote before ')'");
      } else if ((kind == int64_t{6}) && al_truthy(xa_std_dot_penult_p(items))) {
        return xa_std_tok_loop(s, next, n, "Dotted pair syntax not allowed inside vector literal");
      } else {
        const auto val = xa_std_close_frame(kind, al_narrow<std::vector<AlVal>>(items));
        const auto parent = al_head(parents);
        const auto head = al_head(parent);
        const auto ppfx = al_tail(parent);
        const auto v = al_if(al_is_null(ppfx), [&]() { return val; }, [&]() { return xa_std_wrap_quotes(val, ppfx); });
        return xa_std_parse_loop(
          s,
          next,
          n,
          al_cons(v, al_tail(head)),
          nullptr,
          al_head(head),
          al_tail(parents)
        );
      }
    } else if (cc == int64_t{59}) {
      return xa_std_parse_loop(s, xa_std_skip_comment(s, next, n), n, items, pfx, kind, parents);
    } else if ((cc == int64_t{35}) && (next < n) && (al_at(s, next) == int64_t{40})) {
      return xa_std_parse_loop(
        s,
        al_fx_add(next, int64_t{1}),
        n,
        nullptr,
        nullptr,
        int64_t{2},
        al_cons(al_cons(al_cons(kind, items), pfx), parents)
      );
    } else if (cc == int64_t{39}) {
      return xa_std_parse_loop(s, next, n, items, al_cons(al_sym("quote"), pfx), kind, parents);
    } else if (cc == int64_t{96}) {
      return xa_std_parse_loop(s, next, n, items, al_cons(al_sym("quasiquote"), pfx), kind, parents);
    } else if (cc == int64_t{44}) {
      if ((next < n) && (al_at(s, next) == int64_t{64})) {
        return xa_std_parse_loop(
          s,
          al_fx_add(next, int64_t{1}),
          n,
          items,
          al_cons(al_sym("unquote-splicing"), pfx),
          kind,
          parents
        );
      } else {
        return xa_std_parse_loop(s, next, n, items, al_cons(al_sym("unquote"), pfx), kind, parents);
      }
    } else if ((cc == int64_t{34}) || (cc == int64_t{124})) {
      const auto [nidx, sv] = xa_std_read_delimited(s, next, n, cc);
      if (al_is_null(nidx)) {
        return std::make_tuple(al_sym("err"), sv);
      } else {
        const auto val = al_if((cc == int64_t{124}), [&]() { return al_sym(sv); }, [&]() { return sv; });
        const auto v = al_if(al_is_null(pfx), [&]() { return val; }, [&]() { return xa_std_wrap_quotes(val, pfx); });
        return xa_std_parse_loop(s, nidx, n, al_cons(v, items), nullptr, kind, parents);
      }
    } else {
      const auto end = xa_std_scan_atom(s, next, n);
      if ((end == next) && (cc == int64_t{46})) {
        if (al_is_null(pfx)) {
          return xa_std_parse_loop(
            s,
            end,
            n,
            al_cons(xa_std_dot_marker(), items),
            nullptr,
            (kind | int64_t{4}),
            parents
          );
        } else {
          return xa_std_parse_loop(
            s,
            end,
            n,
            al_cons(xa_std_wrap_quotes(al_sym("."), pfx), items),
            nullptr,
            kind,
            parents
          );
        }
      } else {
        const auto val = xa_std_parse_atom(s, idx_2, end, cc);
        const auto v = al_if(al_is_null(pfx), [&]() { return val; }, [&]() { return xa_std_wrap_quotes(val, pfx); });
        return xa_std_parse_loop(s, end, n, al_cons(v, items), nullptr, kind, parents);
      }
    }
  }
}

/// Pure shared reader core, skipping a line-0 shebang and returning #(ok forms) or #(err msg).
[[nodiscard]] std::tuple<AlSym, AlVal> xa_std_parse_lisp_try(auto src) {
  const auto n = al_len(src);
  const auto start = al_if(((n >= int64_t{2}) && al_string_eq_at(src, int64_t{0}, "#!")), [&]() { return xa_std_tok_comment(al_narrow<std::string>(src), int64_t{2}, n); }, [&]() { return int64_t{0}; });
  return xa_std_parse_loop(
    al_narrow<std::string>(src),
    start,
    n,
    nullptr,
    nullptr,
    int64_t{0},
    nullptr
  );
}

/// Tail-recursive Lisp reader that raises the shared reader's syntax diagnostic.
[[nodiscard]] std::vector<AlVal> xa_std_parse_lisp(auto src) {
  const auto r = xa_std_parse_lisp_try(src);
  if (al_eq(al_at_c<0>(r), al_sym("ok"))) {
    return al_at_c<1>(r);
  } else {
    throw std::runtime_error(al_str(al_at_c<1>(r)));
  }
}

/// ---- Symbol printing: |bars| only when the plain name would not read back as the same symbol ----
/// A plain symbol prints as its name. A name that is empty, "nil", integer-like (xa-std-is-int-str), float-like (xa-std-fl-lit-p), ".",
/// starts with "#", or contains whitespace / ( ) ; ' " ` , | \ prints as |name| with "|" and "\" escaped
/// as \| and \\ (every other byte raw). Both readers read |...| (at the start of a token) as that symbol.
/// Tests whether a byte requires bar quoting, using the same delimiter set as the reader.
[[nodiscard]] AlVal xa_std_sym_bad_char(auto cc) {
  return al_or(
    xa_std_is_delim(cc),
    [&]() -> AlVal {
      return ((cc == int64_t{124}) || (cc == int64_t{92}));
    }
  );
}

/// Scans a symbol's bytes to detect any character that forces |...| bar-quoting.
[[nodiscard]] AlVal xa_std_sym_scan(auto s, auto i, auto n) {
  if (i >= n) {
    return nullptr;
  } else if (al_truthy(xa_std_sym_bad_char(al_at(s, i)))) {
    return true;
  } else {
    return xa_std_sym_scan(s, (i + int64_t{1}), n);
  }
}

/// Decides whether a symbol must print with bars to round-trip as a symbol.
[[nodiscard]] AlVal xa_std_sym_needs_bar(auto s) {
  const auto n = al_len(s);
  const auto cc = al_if((n == int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return al_at_c<0>(s); });
  return al_or(
    (n == int64_t{0}),
    [&]() -> AlVal {
      return al_or(
        (cc == int64_t{35}),
        [&]() -> AlVal {
          return al_or(
            ((cc == int64_t{46}) && (n == int64_t{1})),
            [&]() -> AlVal {
              return al_or(
                al_equal(s, "nil"),
                [&]() -> AlVal {
                  return al_or(
                    al_and(
                      ((cc == int64_t{45}) || (cc == int64_t{43}) || ((cc >= int64_t{48}) && (cc <= int64_t{57}))),
                      [&]() -> AlVal {
                        return al_or(
                          xa_std_is_int_str(al_narrow<std::string>(s)),
                          [&]() -> AlVal {
                            return xa_std_fl_lit_p(s);
                          }
                        );
                      }
                    ),
                    [&]() -> AlVal {
                      return xa_std_sym_scan(s, int64_t{0}, n);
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

/// Scans ahead inside a bar-quoted symbol name to the next '|' or '\' requiring a backslash escape.
[[nodiscard]] AlVal xa_std_sym_bar_run(auto s, auto i, auto n) {
  if (i >= n) {
    return i;
  } else {
    const auto cc = al_at(s, i);
    if (al_equal(cc, int64_t{124}) || al_equal(cc, int64_t{92})) {
      return i;
    } else {
      return xa_std_sym_bar_run(s, (i + int64_t{1}), n);
    }
  }
}

/// Wraps a symbol name in |...| while escaping only '|' and '\' and slicing plain spans verbatim.
[[nodiscard]] AlVal xa_std_sym_bar_esc(auto s, auto i, auto n, auto acc) {
  const auto e = xa_std_sym_bar_run(s, i, n);
  const auto acc2 = al_if((e > i), [&]() { return al_cons(al_sub(s, i, e), acc); }, [&]() { return acc; });
  if (e >= n) {
    return xa_std_join_rev(al_cons("|", acc2));
  } else {
    return xa_std_sym_bar_esc(
      s,
      (e + int64_t{1}),
      n,
      al_cons((al_equal(al_at(s, e), int64_t{124}) ? "\\|" : "\\\\"), acc2)
    );
  }
}

/// Returns a symbol's round-trip-safe printed form, bar-quoting only when plain syntax would misparse.
[[nodiscard]] AlVal xa_std_sym_repr(auto s) {
  if (al_truthy(xa_std_sym_needs_bar(s))) {
    return xa_std_sym_bar_esc(s, int64_t{0}, al_len(s), al_list("|"));
  } else {
    return s;
  }
}

/// ---- exact big-integer helper for the f64 parser fallback (f64 -> text is native: Ryu in the runtime, rt_ryu) ----
/// Tail-recursive exponentiation by squaring for exact BigInt powers of 2 and 10.
[[nodiscard]] AlVal xa_std_pow(auto b, auto n, auto acc) {
  if (n <= int64_t{0}) {
    return acc;
  } else if (al_equal(al_mod(n, int64_t{2}), int64_t{1})) {
    return xa_std_pow((b * b), al_div(n, int64_t{2}), (acc * b));
  } else {
    return xa_std_pow((b * b), al_div(n, int64_t{2}), acc);
  }
}

/// Returns exact 2^64 as an f64 for 64-bit exponent steps in xa-std-f64-ldexp.
[[nodiscard]] AlVal xa_std_f_two64() {
  return (al_f64(int64_t{4294967296LL}) * al_f64(int64_t{4294967296LL}));
}

/// ---- string -> f64, correctly rounded (nearest, ties to even): the exact fallback of the f64 parser. The runtime's fast
/// path handles <= 15 digits with |exponent| <= 22; everything else goes to the native Eisel-Lemire (rt_el_scan), which
/// hands the rare undecided cases (subnormals, values within rounding distance of a halfway point) here through the
/// hook xfn___xa_f64_parse ----
/// Computes the bit-length of a positive integer one bit at a time once below 2^64.
[[nodiscard]] AlVal xa_std_bitlen_lo(auto n, auto acc) {
  if (n < int64_t{1}) {
    return acc;
  } else {
    return xa_std_bitlen_lo(al_div(n, int64_t{2}), (acc + int64_t{1}));
  }
}

/// Computes exact BigInt bit-length in 64-bit chunks before falling through to xa-std-bitlen-lo.
[[nodiscard]] AlVal xa_std_bitlen(auto n, auto acc, auto p64) {
  if (n >= p64) {
    return xa_std_bitlen(al_div(n, p64), (acc + int64_t{64}), p64);
  } else {
    return xa_std_bitlen_lo(n, acc);
  }
}

/// Scales an exact ratio (num/den) by 2^k, shifting numerator for k >= 0 or denominator for k < 0.
[[nodiscard]] std::tuple<AlVal, AlVal> xa_std_nd_scaled(auto num, auto den, int64_t k) {
  if (k >= int64_t{0}) {
    return std::make_tuple((num * xa_std_pow(int64_t{2}, k, int64_t{1})), den);
  } else {
    return std::make_tuple(num, (den * xa_std_pow(int64_t{2}, (int64_t{0} - k), int64_t{1})));
  }
}

/// Multiplies an f64 by 2^(-k) using exact power-of-two steps (2^64 and 2) without introducing rounding error.
[[nodiscard]] AlVal xa_std_f64_ldexp(auto x, auto k) {
  if (k >= int64_t{64}) {
    return xa_std_f64_ldexp((x / xa_std_f_two64()), (k - int64_t{64}));
  } else if (k >= int64_t{1}) {
    return xa_std_f64_ldexp((x / al_f64(int64_t{2})), (k - int64_t{1}));
  } else if (k <= int64_t{-64}) {
    return xa_std_f64_ldexp((x * xa_std_f_two64()), (k + int64_t{64}));
  } else if (k <= int64_t{-1}) {
    return xa_std_f64_ldexp((x * al_f64(int64_t{2})), (k + int64_t{1}));
  } else {
    return x;
  }
}

/// Scales the rounded 53-bit significand q by 2^(-k) and applies sign, overflowing to +-inf past 2^1024.
[[nodiscard]] AlVal xa_std_f64_build(auto q, auto k, auto neg) {
  const auto x = al_if(((xa_std_bitlen_lo(q, int64_t{0}) - k) > int64_t{1024}), [&]() { return al_f64("inf"); }, [&]() { return xa_std_f64_ldexp(al_f64(q), k); });
  if (al_truthy(neg)) {
    return (x * al_f64(int64_t{-1}));
  } else {
    return x;
  }
}

/// Rounds exact scaled ratio (num/den)*2^k via IEEE-754 nearest-even before assembling the f64.
[[nodiscard]] AlVal xa_std_f64_round(auto num, auto den, int64_t k, auto neg) {
  const auto [nn, dd] = xa_std_nd_scaled(num, den, k);
  const auto q = al_div(nn, dd);
  const auto r2 = (al_mod(nn, dd) * int64_t{2});
  return xa_std_f64_build(
    [&]() -> AlVal {
      if (r2 > dd) {
        return (q + int64_t{1});
      } else if (r2 < dd) {
        return q;
      } else if (al_equal(al_mod(q, int64_t{2}), int64_t{1})) {
        return (q + int64_t{1});
      } else {
        return q;
      }
    }(),
    k,
    neg
  );
}

/// Picks the binary shift placing num/den into the 53-bit normal significand band (clamping at subnormal 1074).
[[nodiscard]] AlVal xa_std_f64_from_ratio(auto num, auto den, auto neg) {
  const auto p64 = xa_std_pow(int64_t{2}, int64_t{64}, int64_t{1});
  const auto k0 = (int64_t{52} - (xa_std_bitlen(num, int64_t{0}, p64) - xa_std_bitlen(den, int64_t{0}, p64)));
  const auto [nn, dd] = xa_std_nd_scaled(num, den, k0);
  const auto k1 = al_if((al_div(nn, dd) < int64_t{4503599627370496LL}), [&]() { return (k0 + int64_t{1}); }, [&]() { return k0; });
  return xa_std_f64_round(
    num,
    den,
    al_if((k1 > int64_t{1074}), [&]() { return int64_t{1074}; }, [&]() { return k1; }),
    neg
  );
}

/// Converts decimal d * 10^e to f64, short-circuiting guaranteed overflow/underflow before exact BigInt scaling.
[[nodiscard]] AlVal xa_std_f64_conv(auto d, auto e, auto l, auto neg) {
  if (((l - int64_t{1}) + e) >= int64_t{309}) {
    if (al_truthy(neg)) {
      return al_f64("-inf");
    } else {
      return al_f64("inf");
    }
  } else if ((l + e) <= int64_t{-326}) {
    if (al_truthy(neg)) {
      return (al_f64(int64_t{0}) * al_f64(int64_t{-1}));
    } else {
      return al_f64(int64_t{0});
    }
  } else if (e >= int64_t{0}) {
    return xa_std_f64_from_ratio((d * xa_std_pow(int64_t{10}, e, int64_t{1})), int64_t{1}, neg);
  } else {
    return xa_std_f64_from_ratio(d, xa_std_pow(int64_t{10}, (int64_t{0} - e), int64_t{1}), neg);
  }
}

/// Advances past leading ASCII whitespace before parsing an f64 string.
[[nodiscard]] AlVal xa_std_f64_skipws(auto s, auto i, auto n) {
  if (i >= n) {
    return i;
  } else {
    const auto c = al_at(s, i);
    if (al_equal(c, int64_t{32}) ||
      al_equal(c, int64_t{9}) ||
      al_equal(c, int64_t{10}) ||
      al_equal(c, int64_t{13})) {
      return xa_std_f64_skipws(s, (i + int64_t{1}), n);
    } else {
      return i;
    }
  }
}

/// Scans a maximal contiguous run of ASCII decimal digits and returns the stopping index.
[[nodiscard]] AlVal xa_std_f64_scan_digits(auto s, auto i, auto n) {
  if (i >= n) {
    return i;
  } else {
    const auto c = al_at(s, i);
    if ((c >= int64_t{48}) && (c <= int64_t{57})) {
      return xa_std_f64_scan_digits(s, (i + int64_t{1}), n);
    } else {
      return i;
    }
  }
}

/// Parses an unsigned exponent, saturating past 10^14 to avoid huge BigInt exponents while preserving overflow/underflow.
[[nodiscard]] AlVal xa_std_f64_exp_val(auto s, auto i, auto n, auto acc) {
  if (i >= n) {
    return acc;
  } else {
    const auto c = al_at(s, i);
    if ((c >= int64_t{48}) && (c <= int64_t{57})) {
      return xa_std_f64_exp_val(
        s,
        (i + int64_t{1}),
        n,
        al_if((acc > int64_t{100000000000000LL}), [&]() { return acc; }, [&]() { return ((acc * int64_t{10}) + (c - int64_t{48})); })
      );
    } else {
      return acc;
    }
  }
}

/// Parses an optional signed [eE][+-]?DIGITS exponent suffix, returning 0 if absent.
[[nodiscard]] AlVal xa_std_f64_exp(auto s, auto i, auto n) {
  if ((i < n) && (al_equal(al_at(s, i), int64_t{101}) || al_equal(al_at(s, i), int64_t{69}))) {
    const auto c = al_if(((i + int64_t{1}) < n), [&]() { return al_at(s, (i + int64_t{1})); }, [&]() { return int64_t{0}; });
    if (al_equal(c, int64_t{45})) {
      return (int64_t{0} - xa_std_f64_exp_val(s, (i + int64_t{2}), n, int64_t{0}));
    } else if (al_equal(c, int64_t{43})) {
      return xa_std_f64_exp_val(s, (i + int64_t{2}), n, int64_t{0});
    } else {
      return xa_std_f64_exp_val(s, (i + int64_t{1}), n, int64_t{0});
    }
  } else {
    return int64_t{0};
  }
}

/// Advances past leading '0' characters in the concatenated decimal significand.
[[nodiscard]] AlVal xa_std_f64_lead0(auto s, auto i, auto n) {
  if ((i < n) && al_equal(al_at(s, i), int64_t{48})) {
    return xa_std_f64_lead0(s, (i + int64_t{1}), n);
  } else {
    return i;
  }
}

/// Checks whether any truncated trailing digit is nonzero to compute the sticky rounding digit.
[[nodiscard]] AlVal xa_std_f64_any_nz(auto s, auto i, auto n) {
  if (i >= n) {
    return nullptr;
  } else if (al_equal(al_at(s, i), int64_t{48})) {
    return xa_std_f64_any_nz(s, (i + int64_t{1}), n);
  } else {
    return true;
  }
}

/// Normalizes decimal significand digits (preserving -0.0) and truncates past 800 digits with a sticky digit.
[[nodiscard]] AlVal xa_std_f64_from_digits(auto all, auto f, auto ex, auto neg) {
  const auto nl = al_len(all);
  const auto z = xa_std_f64_lead0(all, int64_t{0}, nl);
  if (z >= nl) {
    if (al_truthy(neg)) {
      return (al_f64(int64_t{0}) * al_f64(int64_t{-1}));
    } else {
      return al_f64(int64_t{0});
    }
  } else {
    const auto sig = (nl - z);
    if (sig > int64_t{800}) {
      const auto d = al_int(al_cat(al_sub(all, z, (z + int64_t{800})), (al_truthy(xa_std_f64_any_nz(all, (z + int64_t{800}), nl)) ? "1" : "0")));
      return xa_std_f64_conv(d, ((ex - f) + (sig - int64_t{801})), int64_t{801}, neg);
    } else {
      return xa_std_f64_conv(al_int(al_sub(all, z, nl)), (ex - f), sig, neg);
    }
  }
}

/// Exact round-to-nearest-even decimal string to f64 parser backing parse-lisp and runtime hook xfn___xa_f64_parse.
[[nodiscard]] AlVal xa_std_f64_parse(auto s) {
  const auto n = al_len(s);
  const auto i0 = xa_std_f64_skipws(s, int64_t{0}, n);
  const auto c0 = al_if((i0 < n), [&]() { return al_at(s, i0); }, [&]() { return int64_t{0}; });
  const auto i1 = al_if((al_equal(c0, int64_t{45}) || al_equal(c0, int64_t{43})), [&]() { return (i0 + int64_t{1}); }, [&]() { return i0; });
  const auto e1 = xa_std_f64_scan_digits(s, i1, n);
  const auto dot = ((e1 < n) && al_equal(al_at(s, e1), int64_t{46}));
  const auto e2 = al_if(al_truthy(dot), [&]() { return xa_std_f64_scan_digits(s, (e1 + int64_t{1}), n); }, [&]() { return e1; });
  const auto fs = al_if(al_truthy(dot), [&]() { return al_sub(s, (e1 + int64_t{1}), e2); }, [&]() { return ""; });
  return xa_std_f64_from_digits(
    al_cat(al_sub(s, i1, e1), fs),
    al_len(fs),
    xa_std_f64_exp(s, e2, n),
    (al_equal(c0, int64_t{45}) && ((e1 > i1) || (e2 > (e1 + int64_t{1}))))
  );
}

/// Maps a 4-bit nibble (0..15) to its lowercase hex digit for JSON \u00xx escapes.
[[nodiscard]] AlVal xa_std_jx_hex(auto d) {
  return al_sub("0123456789abcdef", d, al_fx_add(d, int64_t{1}));
}

/// Encodes a single byte as a JSON \u00xx escape sequence.
[[nodiscard]] AlVal xa_std_jx_u00(auto c) {
  return al_cat("\\u00", al_cat(xa_std_jx_hex(al_shr(c, int64_t{4})), xa_std_jx_hex((c & int64_t{15}))));
}

/// Tests whether byte i is a valid UTF-8 continuation byte (0x80..0xBF).
[[nodiscard]] AlVal xa_std_jx_cont(auto s, auto i, auto n) {
  if (i < n) {
    const auto b = al_at(s, i);
    return ((b >= int64_t{128}) && (b < int64_t{192}));
  } else {
    return nullptr;
  }
}

/// Checks that byte i is in bounds and within [lo, hi] for UTF-8 boundary validation.
[[nodiscard]] AlVal xa_std_jx_in(auto s, auto i, auto n, auto lo, auto hi) {
  if (i < n) {
    const auto b = al_at(s, i);
    return ((b >= lo) && (b <= hi));
  } else {
    return nullptr;
  }
}

/// Validates a 4-byte UTF-8 sequence (0xF0..0xF4), rejecting overlong encodings and > U+10FFFF.
[[nodiscard]] AlVal xa_std_jx_seq4(auto s, auto i, auto n, auto c) {
  return al_and(
    [&]() -> AlVal {
      if (c == int64_t{240}) {
        return xa_std_jx_in(s, al_fx_add(i, int64_t{1}), n, int64_t{144}, int64_t{191});
      } else if (c == int64_t{244}) {
        return xa_std_jx_in(s, al_fx_add(i, int64_t{1}), n, int64_t{128}, int64_t{143});
      } else {
        return xa_std_jx_cont(s, al_fx_add(i, int64_t{1}), n);
      }
    }(),
    [&]() -> AlVal {
      return al_and(
        xa_std_jx_cont(s, al_fx_add(i, int64_t{2}), n),
        [&]() -> AlVal {
          return xa_std_jx_cont(s, al_fx_add(i, int64_t{3}), n);
        }
      );
    }
  );
}

/// Validates a 3-byte UTF-8 sequence (0xE0..0xEF), rejecting overlong encodings and UTF-16 surrogates.
[[nodiscard]] AlVal xa_std_jx_seq3(auto s, auto i, auto n, auto c) {
  if (c == int64_t{224}) {
    return al_and(
      xa_std_jx_in(s, al_fx_add(i, int64_t{1}), n, int64_t{160}, int64_t{191}),
      [&]() -> AlVal {
        return xa_std_jx_cont(s, al_fx_add(i, int64_t{2}), n);
      }
    );
  } else if (c == int64_t{237}) {
    return al_and(
      xa_std_jx_in(s, al_fx_add(i, int64_t{1}), n, int64_t{128}, int64_t{159}),
      [&]() -> AlVal {
        return xa_std_jx_cont(s, al_fx_add(i, int64_t{2}), n);
      }
    );
  } else {
    return al_and(
      xa_std_jx_cont(s, al_fx_add(i, int64_t{1}), n),
      [&]() -> AlVal {
        return xa_std_jx_cont(s, al_fx_add(i, int64_t{2}), n);
      }
    );
  }
}

/// Returns the byte width (2, 3, or 4) of a valid multi-byte UTF-8 sequence at i, or 0 if invalid.
[[nodiscard]] AlVal xa_std_jx_seq(auto s, auto i, auto n, auto c) {
  if ((c >= int64_t{194}) && (c <= int64_t{223})) {
    if (al_truthy(xa_std_jx_cont(s, al_fx_add(i, int64_t{1}), n))) {
      return int64_t{2};
    } else {
      return int64_t{0};
    }
  } else if ((c >= int64_t{224}) && (c <= int64_t{239})) {
    if (al_truthy(xa_std_jx_seq3(s, i, n, c))) {
      return int64_t{3};
    } else {
      return int64_t{0};
    }
  } else if ((c >= int64_t{240}) && (c <= int64_t{244}) && al_truthy(xa_std_jx_seq4(s, i, n, c))) {
    return int64_t{4};
  } else {
    return int64_t{0};
  }
}

/// Escapes JSON-special ASCII bytes and control characters (< 0x20) while passing printable ASCII raw.
[[nodiscard]] AlVal xa_std_jx_ascii(auto s, auto i, auto c) {
  if (c == int64_t{34}) {
    return "\\\"";
  } else if (c == int64_t{92}) {
    return "\\\\";
  } else if (c == int64_t{10}) {
    return "\\n";
  } else if (c == int64_t{13}) {
    return "\\r";
  } else if (c == int64_t{9}) {
    return "\\t";
  } else if (c < int64_t{32}) {
    return xa_std_jx_u00(c);
  } else {
    return al_sub(s, i, al_fx_add(i, int64_t{1}));
  }
}

/// Scans a run of ordinary ASCII for the compiler's JSON writer, outside the embedded stdlib interface.
[[nodiscard]] int64_t xa_json_ascii_end(std::string s, int64_t i, int64_t n) {
  if (i >= n) {
    return i;
  } else {
    const auto c = al_at(s, i);
    if ((c < int64_t{32}) || (c >= int64_t{128}) || (c == int64_t{34}) || (c == int64_t{92})) {
      return i;
    } else {
      return xa_json_ascii_end(s, al_fx_add(i, int64_t{1}), n);
    }
  }
}

/// Walks string bytes, preserving valid multi-byte UTF-8 and escaping control or invalid bytes as \u00xx.
[[nodiscard]] AlVal xa_std_jx_loop(auto s, auto i, auto n, auto acc) {
  if (i >= n) {
    return xa_std_join_rev(acc);
  } else {
    const auto c = al_at(s, i);
    if ((c >= int64_t{32}) && (c < int64_t{128}) && (!(c == int64_t{34})) && (!(c == int64_t{92}))) {
      const auto end = xa_json_ascii_end(
        al_narrow<std::string>(s),
        al_fx_add(i, int64_t{1}),
        al_narrow<int64_t>(n)
      );
      return xa_std_jx_loop(s, end, n, al_cons(al_sub(s, i, end), acc));
    } else if (c < int64_t{128}) {
      return xa_std_jx_loop(s, al_fx_add(i, int64_t{1}), n, al_cons(xa_std_jx_ascii(s, i, c), acc));
    } else {
      const auto k = xa_std_jx_seq(s, i, n, c);
      if (k > int64_t{0}) {
        return xa_std_jx_loop(s, al_fx_add(i, k), n, al_cons(al_sub(s, i, al_fx_add(i, k)), acc));
      } else {
        return xa_std_jx_loop(s, al_fx_add(i, int64_t{1}), n, al_cons(xa_std_jx_u00(c), acc));
      }
    }
  }
}

/// Serializes an Alien string as a double-quoted, UTF-8-safe JSON string literal.
[[nodiscard]] AlVal xa_std_json_str(auto s) {
  return al_cat("\"", al_cat(xa_std_jx_loop(s, int64_t{0}, al_len(s), nullptr), "\""));
}

/// --- map-keys canonical order -------------------------------------------------------------------------------------
/// (map-keys m) hands the raw HAMT key list (whose order depends on the per-process hash seed) to xa-std-sort-keys
/// through the runtime hook xfn___xa_sort_keys. Canonical order: integers (fixnum/BigInt, numeric), f64 (numeric,
/// -0.0 before +0.0, NaN last), strings (bytewise), symbols (by name, bytewise), nil, pairs (car then cdr), vectors
/// (length, then elements), maps (size, then sorted key list, then values in that key order), slices (bytes), i64-vecs
/// (length, then elements), f64-vecs (11), f32-vecs (12), i32-vecs (13), u8-vecs (14) by kind rank, length, then
/// elements, and every other handle (pids, futures, closures) at rank 10 by printed form. Note: pure Lisp here has no
/// f64->bits builtin, so distinct NaN payloads and closures with identical printed forms tie; Stage-0 VM orders f64/NaN
/// ties by raw IEEE bits and handle ties by stable per-object ID.
/// Identifies an f64-vec by its "#<f64-vec:" printed prefix where no dedicated Lisp predicate exists.
[[nodiscard]] AlVal xa_std_f64v_name_p(auto s) {
  if (al_len(s) >= int64_t{10}) {
    return al_equal(al_sub(s, int64_t{0}, int64_t{10}), "#<f64-vec:");
  } else {
    return nullptr;
  }
}

/// Classifies remaining types without fast predicates (slices, packed typed vectors, handles, f64) via format-sexp.
[[nodiscard]] AlVal xa_std_kr_tail(auto v) {
  const auto s = al_format_sexp(v);
  const auto c = al_at_c<0>(s);
  const auto n = al_len(s);
  if (c == int64_t{34}) {
    return int64_t{8};
  } else if (c == int64_t{35}) {
    if (al_truthy(xa_std_f64v_name_p(s))) {
      return int64_t{11};
    } else if ((n >= int64_t{10}) && al_equal(al_sub(s, int64_t{0}, int64_t{10}), "#<f32-vec:")) {
      return int64_t{12};
    } else if ((n >= int64_t{10}) && al_equal(al_sub(s, int64_t{0}, int64_t{10}), "#<i32-vec:")) {
      return int64_t{13};
    } else if ((n >= int64_t{9}) && al_equal(al_sub(s, int64_t{0}, int64_t{9}), "#<u8-vec:")) {
      return int64_t{14};
    } else {
      return int64_t{10};
    }
  } else {
    return int64_t{1};
  }
}

/// Assigns each Alien value its canonical type rank (0..14) for deterministic map-keys ordering.
[[nodiscard]] AlVal xa_std_kr(auto v) {
  if (al_is_str(v)) {
    return int64_t{2};
  } else if (al_is_int(v)) {
    return int64_t{0};
  } else if (al_is_sym(v)) {
    return int64_t{3};
  } else if (al_is_null(v)) {
    return int64_t{4};
  } else if (al_is_pair(v)) {
    return int64_t{5};
  } else if (al_is_vec(v)) {
    return int64_t{6};
  } else if (al_is_map(v)) {
    return int64_t{7};
  } else if (al_is_vec(v)) {
    return int64_t{9};
  } else {
    return xa_std_kr_tail(v);
  }
}

/// Three-way numeric comparator (-1, 0, 1) for exact integers (fixnums and BigInts).
[[nodiscard]] AlVal xa_std_cmp_num(auto a, auto b) {
  if (a < b) {
    return int64_t{-1};
  } else if (a > b) {
    return int64_t{1};
  } else {
    return int64_t{0};
  }
}

/// Total three-way f64 order placing -0.0 before +0.0 (via reciprocal sign) and NaN last.
[[nodiscard]] AlVal xa_std_cmp_f64(auto a, auto b) {
  if (a < b) {
    return int64_t{-1};
  } else if (a > b) {
    return int64_t{1};
  } else if (a == b) {
    if (a == al_f64(int64_t{0})) {
      const auto ra = (al_f64(int64_t{1}) / a);
      const auto rb = (al_f64(int64_t{1}) / b);
      if (ra < rb) {
        return int64_t{-1};
      } else if (ra > rb) {
        return int64_t{1};
      } else {
        return int64_t{0};
      }
    } else {
      return int64_t{0};
    }
  } else if (a == a) {
    return int64_t{-1};
  } else if (b == b) {
    return int64_t{1};
  } else {
    return int64_t{0};
  }
}

/// Tail-recursive unsigned bytewise comparison over [i, lim), returning -1, 1, or 0 on tie.
[[nodiscard]] AlVal xa_std_cmp_str_loop(auto a, auto b, auto i, auto lim) {
  if (i >= lim) {
    return int64_t{0};
  } else {
    const auto d = al_fx_sub(al_at(a, i), al_at(b, i));
    if (d == int64_t{0}) {
      return xa_std_cmp_str_loop(a, b, al_fx_add(i, int64_t{1}), lim);
    } else if (d < int64_t{0}) {
      return int64_t{-1};
    } else {
      return int64_t{1};
    }
  }
}

/// Stage-0 prefix comparator stub delegating to bytewise xa-std-cmp-str-loop (embedded stdlib uses bytes-u32-at).
[[nodiscard]] AlVal xa_std_cmp_str_u32(auto a, auto b, auto i, auto lim) {
  return xa_std_cmp_str_loop(a, b, i, lim);
}

/// Unsigned bytewise three-way string comparator with eq and byte-0 fast paths.
[[nodiscard]] AlVal xa_std_cmp_str(auto a, auto b) {
  if (al_eq(a, b)) {
    return int64_t{0};
  } else {
    const auto na = al_len(a);
    const auto nb = al_len(b);
    if (na > int64_t{0}) {
      if (nb > int64_t{0}) {
        const auto d0 = al_fx_sub(al_at_c<0>(a), al_at_c<0>(b));
        if (d0 == int64_t{0}) {
          const auto lim = al_if((na < nb), [&]() { return na; }, [&]() { return nb; });
          const auto c = al_if((lim >= int64_t{5}), [&]() { return xa_std_cmp_str_u32(a, b, int64_t{1}, lim); }, [&]() { return xa_std_cmp_str_loop(a, b, int64_t{1}, lim); });
          if (c == int64_t{0}) {
            if (na < nb) {
              return int64_t{-1};
            } else if (na > nb) {
              return int64_t{1};
            } else {
              return int64_t{0};
            }
          } else {
            return c;
          }
        } else if (d0 < int64_t{0}) {
          return int64_t{-1};
        } else {
          return int64_t{1};
        }
      } else {
        return int64_t{1};
      }
    } else if (nb == int64_t{0}) {
      return int64_t{0};
    } else {
      return int64_t{-1};
    }
  }
}

/// Element-wise integer comparator for equal-length packed integer vectors (i64/i32/u8-vec).
[[nodiscard]] AlVal xa_std_pk_loop(auto r, auto a, auto b, auto i, auto n) {
  if (i >= n) {
    return int64_t{0};
  } else {
    const auto va = al_if((r == int64_t{9}), [&]() { return al_vec_ref(a, i); }, [&]() { return al_at(a, i); });
    const auto vb = al_if((r == int64_t{9}), [&]() { return al_vec_ref(b, i); }, [&]() { return al_at(b, i); });
    const auto c = xa_std_cmp_num(va, vb);
    if (c == int64_t{0}) {
      return xa_std_pk_loop(r, a, b, al_fx_add(i, int64_t{1}), n);
    } else {
      return c;
    }
  }
}

/// Compares packed integer vectors by length first, then element-wise.
[[nodiscard]] AlVal xa_std_pk_cmp(auto r, auto a, auto b) {
  const auto la = ((r == int64_t{9}) ? al_len(a) : al_len(a));
  const auto lb = ((r == int64_t{9}) ? al_len(b) : al_len(b));
  if (la < lb) {
    return int64_t{-1};
  } else if (la > lb) {
    return int64_t{1};
  } else {
    return xa_std_pk_loop(r, a, b, int64_t{0}, la);
  }
}

/// Dispatches same-rank comparisons for atomic ranks (int, f64, str, symbol name, nil).
[[nodiscard]] AlVal xa_std_atom_cmp(auto r, auto a, auto b) {
  if (r == int64_t{2}) {
    return xa_std_cmp_str(a, b);
  } else if (r == int64_t{0}) {
    return xa_std_cmp_num(a, b);
  } else if (r == int64_t{3}) {
    return xa_std_cmp_str(al_str(a), al_str(b));
  } else if (r == int64_t{1}) {
    return xa_std_cmp_f64(a, b);
  } else {
    return int64_t{0};
  }
}

/// Pushes paired vector elements in reverse index order onto the worklist so index 0 compares first.
[[nodiscard]] AlVal xa_std_push_elems(auto a, auto b, auto i, auto acc) {
  if (i < int64_t{0}) {
    return acc;
  } else {
    return xa_std_push_elems(
      a,
      b,
      al_fx_sub(i, int64_t{1}),
      al_cons(al_cons(al_vec_ref(a, i), al_vec_ref(b, i)), acc)
    );
  }
}

/// Collects map values aligned with its sorted key list for canonical map-to-map comparison.
[[nodiscard]] AlVal xa_std_map_vals(auto m, auto ks, auto acc) {
  if (al_is_null(ks)) {
    return al_reverse(acc);
  } else {
    return xa_std_map_vals(m, al_tail(ks), al_cons(al_get(m, al_head(ks)), acc));
  }
}

/// Compares two vectors by length first, then schedules element pairs on the comparison stack.
[[nodiscard]] AlVal xa_std_kcmp_vec(auto a, auto b, auto la, auto lb, auto rest) {
  if (la < lb) {
    return int64_t{-1};
  } else if (la > lb) {
    return int64_t{1};
  } else {
    return xa_std_kcmp_loop(xa_std_push_elems(a, b, al_fx_sub(la, int64_t{1}), rest));
  }
}

/// Compares two maps by size, then by sorted key lists, then by values in that canonical key order.
[[nodiscard]] AlVal xa_std_kcmp_map(auto a, auto b, auto rest) {
  const auto la = al_len(a);
  const auto lb = al_len(b);
  if (la < lb) {
    return int64_t{-1};
  } else if (la > lb) {
    return int64_t{1};
  } else {
    const auto ka = al_map_keys(a);
    const auto kb = al_map_keys(b);
    return xa_std_kcmp_loop(al_cons(al_cons(ka, kb), al_cons(al_cons(xa_std_map_vals(a, ka, nullptr), xa_std_map_vals(b, kb, nullptr)), rest)));
  }
}

/// Element-wise total f64 comparator for equal-length packed float vectors (f64/f32-vec).
[[nodiscard]] AlVal xa_std_fv_loop(auto r, auto a, auto b, auto i, auto n) {
  if (i >= n) {
    return int64_t{0};
  } else {
    const auto va = al_if((r == int64_t{11}), [&]() { return al_vec_ref(a, i); }, [&]() { return al_at(a, i); });
    const auto vb = al_if((r == int64_t{11}), [&]() { return al_vec_ref(b, i); }, [&]() { return al_at(b, i); });
    const auto c = xa_std_cmp_f64(va, vb);
    if (c == int64_t{0}) {
      return xa_std_fv_loop(r, a, b, al_fx_add(i, int64_t{1}), n);
    } else {
      return c;
    }
  }
}

/// Compares packed float vectors by length first, then element-wise via xa-std-cmp-f64.
[[nodiscard]] AlVal xa_std_fv_cmp(auto r, auto a, auto b) {
  const auto la = al_if((r == int64_t{11}), [&]() { return al_len(a); }, [&]() { return al_len(a); });
  const auto lb = al_if((r == int64_t{11}), [&]() { return al_len(b); }, [&]() { return al_len(b); });
  if (la < lb) {
    return int64_t{-1};
  } else if (la > lb) {
    return int64_t{1};
  } else {
    return xa_std_fv_loop(r, a, b, int64_t{0}, la);
  }
}

/// Compares packed numeric vectors, slices, and opaque handles, continuing the stack on ties.
[[nodiscard]] AlVal xa_std_kcmp_raw(auto r, auto a, auto b, auto rest) {
  const auto c = [&]() -> AlVal {
    if ((r == int64_t{9}) || (r == int64_t{13}) || (r == int64_t{14})) {
      return xa_std_pk_cmp(r, a, b);
    } else if ((r == int64_t{11}) || (r == int64_t{12})) {
      return xa_std_fv_cmp(r, a, b);
    } else {
      return xa_std_cmp_str(al_str(a), al_str(b));
    }
  }();
  if (c == int64_t{0}) {
    return xa_std_kcmp_loop(rest);
  } else {
    return c;
  }
}

/// Expands same-rank compound keys (pair, vec, map) onto the worklist or delegates to xa-std-kcmp-raw.
[[nodiscard]] AlVal xa_std_kcmp_step(auto r, auto a, auto b, auto rest) {
  if (r == int64_t{5}) {
    return xa_std_kcmp_loop(al_cons(al_cons(al_head(a), al_head(b)), al_cons(al_cons(al_tail(a), al_tail(b)), rest)));
  } else if (r == int64_t{6}) {
    return xa_std_kcmp_vec(a, b, al_len(a), al_len(b), rest);
  } else if (r == int64_t{7}) {
    return xa_std_kcmp_map(a, b, rest);
  } else {
    return xa_std_kcmp_raw(r, a, b, rest);
  }
}

/// Iterative worklist comparator over (a . b) pairs preventing stack overflow on deeply nested keys.
[[nodiscard]] AlVal xa_std_kcmp_loop(auto stk) {
  if (al_is_null(stk)) {
    return int64_t{0};
  } else {
    const auto pr = al_head(stk);
    const auto a = al_head(pr);
    const auto b = al_tail(pr);
    if (al_is_str(a) && al_is_str(b)) {
      const auto c = xa_std_cmp_str(a, b);
      if (c == int64_t{0}) {
        return xa_std_kcmp_loop(al_tail(stk));
      } else {
        return c;
      }
    } else {
      const auto ra = xa_std_kr(a);
      const auto rb = xa_std_kr(b);
      if (ra < rb) {
        return int64_t{-1};
      } else if (ra > rb) {
        return int64_t{1};
      } else if (ra < int64_t{5}) {
        const auto c = xa_std_atom_cmp(ra, a, b);
        if (c == int64_t{0}) {
          return xa_std_kcmp_loop(al_tail(stk));
        } else {
          return c;
        }
      } else {
        return xa_std_kcmp_step(ra, a, b, al_tail(stk));
      }
    }
  }
}

/// Each key is classified once (decorated as (rank aux . key), aux = the printed/raw bytes or the number to compare) so the
/// merge sort never re-classifies or re-prints a key; only nested elements of compound keys go through xa-std-kr.
[[nodiscard]] AlVal xa_std_deco(auto k) {
  const auto r = xa_std_kr(k);
  return al_cons(r, al_cons([&]() -> AlVal {
    if (r == int64_t{3}) {
      return al_str(k);
    } else if (r == int64_t{8}) {
      return al_str(k);
    } else if (r == int64_t{10}) {
      return al_str(k);
    } else {
      return k;
    }
  }(), k));
}

/// Dispatches using the ranks already computed when decorating the keys.
[[nodiscard]] int64_t xa_std_dcmp_aux(int64_t r, auto x, auto y) {
  const auto a = al_head(al_tail(x));
  const auto b = al_head(al_tail(y));
  if ((r == int64_t{2}) || (r == int64_t{3}) || (r == int64_t{8}) || (r == int64_t{10})) {
    return xa_std_cmp_str(a, b);
  } else if (r == int64_t{0}) {
    return xa_std_cmp_num(a, b);
  } else if (r == int64_t{1}) {
    return xa_std_cmp_f64(a, b);
  } else if (r == int64_t{4}) {
    return int64_t{0};
  } else {
    return xa_std_kcmp_step(r, a, b, nullptr);
  }
}

/// Three-way comparator on (rank aux . key) tuples comparing rank before delegating to xa-std-dcmp-aux.
[[nodiscard]] AlVal xa_std_dcmp(auto x, auto y) {
  const auto rx = al_head(x);
  const auto ry = al_head(y);
  if (rx < ry) {
    return int64_t{-1};
  } else if (rx > ry) {
    return int64_t{1};
  } else {
    return xa_std_dcmp_aux(rx, x, y);
  }
}

/// Bottom-up merge sort over runs. Runs alternate direction every pass: merging ascending runs while consing yields
/// descending runs and vice versa, so no per-pass reverse is needed (dir is 1 for ascending runs, -1 for descending).
/// Tail-recursively reverses the remaining elements of a merge run onto the accumulator.
[[nodiscard]] AlVal xa_std_ms_rev_onto(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return acc;
  } else {
    return xa_std_ms_rev_onto(al_tail(xs), al_cons(al_head(xs), acc));
  }
}

/// Merges two sorted runs of direction dir (1 asc / -1 desc) into one reversed-direction run without extra reversing.
[[nodiscard]] AlVal xa_std_ms_merge(auto a, auto b, auto acc, auto dir) {
  if (al_is_null(a)) {
    return xa_std_ms_rev_onto(b, acc);
  } else if (al_is_null(b)) {
    return xa_std_ms_rev_onto(a, acc);
  } else if (al_truthy([&]() -> AlVal {
    const auto c = xa_std_dcmp(al_head(a), al_head(b));
    if (dir == int64_t{1}) {
      return (c <= int64_t{0});
    } else {
      return (c >= int64_t{0});
    }
  }())) {
    return xa_std_ms_merge(al_tail(a), b, al_cons(al_head(a), acc), dir);
  } else {
    return xa_std_ms_merge(a, al_tail(b), al_cons(al_head(b), acc), dir);
  }
}

/// Merges adjacent pairs of runs in one bottom-up pass, reversing any odd trailing run to match the flipped direction.
[[nodiscard]] AlVal xa_std_ms_pass(auto runs, auto dir, auto acc) {
  if (al_is_null(runs)) {
    return acc;
  } else if (al_is_null(al_tail(runs))) {
    return al_cons(al_reverse(al_head(runs)), acc);
  } else {
    return xa_std_ms_pass(
      al_tail(al_tail(runs)),
      dir,
      al_cons(xa_std_ms_merge(al_head(runs), al_head(al_tail(runs)), nullptr, dir), acc)
    );
  }
}

/// Strips (rank aux . key) decoration while reversing a descending run into final ascending order.
[[nodiscard]] AlVal xa_std_undeco_rev(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return acc;
  } else {
    return xa_std_undeco_rev(al_tail(xs), al_cons(al_tail(al_tail(al_head(xs))), acc));
  }
}

/// Iterates alternating-direction bottom-up merge passes until one run remains, then undecorates to ascending order.
[[nodiscard]] AlVal xa_std_ms_loop(auto runs, auto dir) {
  if (al_is_null(al_tail(runs))) {
    return xa_std_undeco_rev(
      al_if((dir == int64_t{1}), [&]() { return al_reverse(al_head(runs)); }, [&]() { return al_head(runs); }),
      nullptr
    );
  } else {
    return xa_std_ms_loop(xa_std_ms_pass(runs, dir, nullptr), al_fx_sub(int64_t{0}, dir));
  }
}

/// Initializes tiny decorated sorts with singleton runs in the original reversed order.
[[nodiscard]] AlVal xa_std_ms_singles(auto ks, auto acc) {
  if (al_is_null(ks)) {
    return acc;
  } else {
    return xa_std_ms_singles(al_tail(ks), al_cons(al_cons(xa_std_deco(al_head(ks)), nullptr), acc));
  }
}

/// Seeds the decorated sort after its first merge pass, preserving that pass's tie order.
[[nodiscard]] AlVal xa_std_ms_pairs(auto ks, auto acc) {
  if (al_is_null(ks)) {
    return al_reverse(acc);
  } else {
    const auto tail = al_tail(ks);
    const auto a = xa_std_deco(al_head(ks));
    const auto b = xa_std_deco(al_head(tail));
    const auto run = al_if((xa_std_dcmp(b, a) <= int64_t{0}), [&]() { return al_list(a, b); }, [&]() { return al_list(b, a); });
    return xa_std_ms_pairs(al_tail(tail), al_cons(run, acc));
  }
}

/// With an odd count, the first merge pass would leave the original first key as a singleton.
[[nodiscard]] AlVal xa_std_sort_decorated(auto ks) {
  const auto runs = al_if(((al_len(ks) & int64_t{1}) == int64_t{0}), [&]() { return xa_std_ms_pairs(ks, nullptr); }, [&]() { return xa_std_ms_pairs(al_tail(ks), al_list(al_list(xa_std_deco(al_head(ks))))); });
  return xa_std_ms_loop(runs, int64_t{-1});
}

/// Tests whether every key in ks is a string so map-keys can use the undecorated string fast path.
[[nodiscard]] AlVal xa_std_all_str_p(auto xs) {
  if (al_is_null(xs)) {
    return true;
  } else if (al_is_str(al_head(xs))) {
    return xa_std_all_str_p(al_tail(xs));
  } else {
    return nullptr;
  }
}

/// Sorts a 2-key list directly with zero allocations when already ordered and no decoration overhead.
[[nodiscard]] AlVal xa_std_sort2(auto a, auto b, auto ks) {
  if (al_is_str(a) && al_is_str(b)) {
    if (xa_std_cmp_str(a, b) <= int64_t{0}) {
      return ks;
    } else {
      return al_cons(b, al_cons(a, nullptr));
    }
  } else if (al_is_int(a) && al_is_int(b)) {
    if (a <= b) {
      return ks;
    } else {
      return al_cons(b, al_cons(a, nullptr));
    }
  } else if (xa_std_kcmp_loop(al_cons(al_cons(a, b), nullptr)) <= int64_t{0}) {
    return ks;
  } else {
    return al_cons(b, al_cons(a, nullptr));
  }
}

/// Sorts 3 string keys ascending with 2-3 comparisons; returns ks unallocated when already sorted.
[[nodiscard]] AlVal xa_std_sort3_str(auto a, auto b, auto c, auto ks) {
  if (xa_std_cmp_str(a, b) <= int64_t{0}) {
    if (xa_std_cmp_str(b, c) <= int64_t{0}) {
      return ks;
    } else if (xa_std_cmp_str(a, c) <= int64_t{0}) {
      return al_cons(a, al_cons(c, al_cons(b, nullptr)));
    } else {
      return al_cons(c, al_cons(a, al_cons(b, nullptr)));
    }
  } else if (xa_std_cmp_str(a, c) <= int64_t{0}) {
    return al_cons(b, al_cons(a, al_cons(c, nullptr)));
  } else if (xa_std_cmp_str(b, c) <= int64_t{0}) {
    return al_cons(b, al_cons(c, al_cons(a, nullptr)));
  } else {
    return al_cons(c, al_cons(b, al_cons(a, nullptr)));
  }
}

/// Sorts 3 string keys descending into 3 cons cells for zero-reverse merge in the 7-key fast path.
[[nodiscard]] AlVal xa_std_sort3_str_desc(auto a, auto b, auto c) {
  if (xa_std_cmp_str(a, b) <= int64_t{0}) {
    if (xa_std_cmp_str(b, c) <= int64_t{0}) {
      return al_cons(c, al_cons(b, al_cons(a, nullptr)));
    } else if (xa_std_cmp_str(a, c) <= int64_t{0}) {
      return al_cons(b, al_cons(c, al_cons(a, nullptr)));
    } else {
      return al_cons(b, al_cons(a, al_cons(c, nullptr)));
    }
  } else if (xa_std_cmp_str(a, c) <= int64_t{0}) {
    return al_cons(c, al_cons(a, al_cons(b, nullptr)));
  } else if (xa_std_cmp_str(b, c) <= int64_t{0}) {
    return al_cons(a, al_cons(c, al_cons(b, nullptr)));
  } else {
    return al_cons(a, al_cons(b, al_cons(c, nullptr)));
  }
}

/// Sorts 4 string keys ascending with 4-5 comparisons and exactly 4 cons cells.
[[nodiscard]] AlVal xa_std_sort4_str(auto a, auto b, auto c, auto d) {
  const auto ab = (xa_std_cmp_str(a, b) <= int64_t{0});
  const auto lo1 = al_if(al_truthy(ab), [&]() { return a; }, [&]() { return b; });
  const auto hi1 = al_if(al_truthy(ab), [&]() { return b; }, [&]() { return a; });
  const auto cd = (xa_std_cmp_str(c, d) <= int64_t{0});
  const auto lo2 = al_if(al_truthy(cd), [&]() { return c; }, [&]() { return d; });
  const auto hi2 = al_if(al_truthy(cd), [&]() { return d; }, [&]() { return c; });
  if (xa_std_cmp_str(lo1, lo2) <= int64_t{0}) {
    if (xa_std_cmp_str(hi1, lo2) <= int64_t{0}) {
      return al_cons(lo1, al_cons(hi1, al_cons(lo2, al_cons(hi2, nullptr))));
    } else if (xa_std_cmp_str(hi1, hi2) <= int64_t{0}) {
      return al_cons(lo1, al_cons(lo2, al_cons(hi1, al_cons(hi2, nullptr))));
    } else {
      return al_cons(lo1, al_cons(lo2, al_cons(hi2, al_cons(hi1, nullptr))));
    }
  } else if (xa_std_cmp_str(hi2, lo1) <= int64_t{0}) {
    return al_cons(lo2, al_cons(hi2, al_cons(lo1, al_cons(hi1, nullptr))));
  } else if (xa_std_cmp_str(hi2, hi1) <= int64_t{0}) {
    return al_cons(lo2, al_cons(lo1, al_cons(hi2, al_cons(hi1, nullptr))));
  } else {
    return al_cons(lo2, al_cons(lo1, al_cons(hi1, al_cons(hi2, nullptr))));
  }
}

/// Sorts 4 string keys descending so merging two descending runs yields ascending order with zero reverse.
[[nodiscard]] AlVal xa_std_sort4_str_desc(auto a, auto b, auto c, auto d) {
  const auto ab = (xa_std_cmp_str(a, b) <= int64_t{0});
  const auto lo1 = al_if(al_truthy(ab), [&]() { return a; }, [&]() { return b; });
  const auto hi1 = al_if(al_truthy(ab), [&]() { return b; }, [&]() { return a; });
  const auto cd = (xa_std_cmp_str(c, d) <= int64_t{0});
  const auto lo2 = al_if(al_truthy(cd), [&]() { return c; }, [&]() { return d; });
  const auto hi2 = al_if(al_truthy(cd), [&]() { return d; }, [&]() { return c; });
  if (xa_std_cmp_str(lo1, lo2) <= int64_t{0}) {
    if (xa_std_cmp_str(hi1, lo2) <= int64_t{0}) {
      return al_cons(hi2, al_cons(lo2, al_cons(hi1, al_cons(lo1, nullptr))));
    } else if (xa_std_cmp_str(hi1, hi2) <= int64_t{0}) {
      return al_cons(hi2, al_cons(hi1, al_cons(lo2, al_cons(lo1, nullptr))));
    } else {
      return al_cons(hi1, al_cons(hi2, al_cons(lo2, al_cons(lo1, nullptr))));
    }
  } else if (xa_std_cmp_str(hi2, lo1) <= int64_t{0}) {
    return al_cons(hi1, al_cons(lo1, al_cons(hi2, al_cons(lo2, nullptr))));
  } else if (xa_std_cmp_str(hi2, hi1) <= int64_t{0}) {
    return al_cons(hi1, al_cons(hi2, al_cons(lo1, al_cons(lo2, nullptr))));
  } else {
    return al_cons(hi2, al_cons(hi1, al_cons(lo1, al_cons(lo2, nullptr))));
  }
}

/// Merges two ascending string runs into one descending run onto acc without decoration.
[[nodiscard]] AlVal xa_std_sms_merge_asc(auto a, auto b, auto acc) {
  if (al_is_null(a)) {
    return xa_std_ms_rev_onto(b, acc);
  } else if (al_is_null(b)) {
    return xa_std_ms_rev_onto(a, acc);
  } else if (xa_std_cmp_str(al_head(a), al_head(b)) <= int64_t{0}) {
    return xa_std_sms_merge_asc(al_tail(a), b, al_cons(al_head(a), acc));
  } else {
    return xa_std_sms_merge_asc(a, al_tail(b), al_cons(al_head(b), acc));
  }
}

/// Merges two descending string runs into one ascending run onto acc without decoration or final reverse.
[[nodiscard]] AlVal xa_std_sms_merge_desc(auto a, auto b, auto acc) {
  if (al_is_null(a)) {
    return xa_std_ms_rev_onto(b, acc);
  } else if (al_is_null(b)) {
    return xa_std_ms_rev_onto(a, acc);
  } else if (xa_std_cmp_str(al_head(a), al_head(b)) >= int64_t{0}) {
    return xa_std_sms_merge_desc(al_tail(a), b, al_cons(al_head(a), acc));
  } else {
    return xa_std_sms_merge_desc(a, al_tail(b), al_cons(al_head(b), acc));
  }
}

/// Merges adjacent pairs of ascending string runs into descending runs in one bottom-up pass.
[[nodiscard]] AlVal xa_std_sms_pass_asc(auto runs, auto acc) {
  if (al_is_null(runs)) {
    return acc;
  } else if (al_is_null(al_tail(runs))) {
    return al_cons(al_reverse(al_head(runs)), acc);
  } else {
    return xa_std_sms_pass_asc(
      al_tail(al_tail(runs)),
      al_cons(xa_std_sms_merge_asc(al_head(runs), al_head(al_tail(runs)), nullptr), acc)
    );
  }
}

/// Merges adjacent pairs of descending string runs into ascending runs in one bottom-up pass.
[[nodiscard]] AlVal xa_std_sms_pass_desc(auto runs, auto acc) {
  if (al_is_null(runs)) {
    return acc;
  } else if (al_is_null(al_tail(runs))) {
    return al_cons(al_reverse(al_head(runs)), acc);
  } else {
    return xa_std_sms_pass_desc(
      al_tail(al_tail(runs)),
      al_cons(xa_std_sms_merge_desc(al_head(runs), al_head(al_tail(runs)), nullptr), acc)
    );
  }
}

/// Alternates ascending and descending undecorated string merge passes until one ascending run remains.
[[nodiscard]] AlVal xa_std_sms_loop(auto runs, auto asc) {
  if (al_is_null(al_tail(runs))) {
    if (al_truthy(asc)) {
      return al_head(runs);
    } else {
      return al_reverse(al_head(runs));
    }
  } else if (al_truthy(asc)) {
    return xa_std_sms_loop(xa_std_sms_pass_asc(runs, nullptr), nullptr);
  } else {
    return xa_std_sms_loop(xa_std_sms_pass_desc(runs, nullptr), true);
  }
}

/// Chunks a string key list into pre-sorted ascending 4-element runs to skip the first two merge passes.
[[nodiscard]] AlVal xa_std_sms_runs4(auto ks, auto acc) {
  if (al_is_null(ks)) {
    return acc;
  } else {
    const auto a = al_head(ks);
    const auto t1 = al_tail(ks);
    if (al_is_null(t1)) {
      return al_cons(ks, acc);
    } else {
      const auto b = al_head(t1);
      const auto t2 = al_tail(t1);
      if (al_is_null(t2)) {
        return al_cons(al_if((xa_std_cmp_str(a, b) <= int64_t{0}), [&]() { return ks; }, [&]() { return al_cons(b, al_cons(a, nullptr)); }), acc);
      } else {
        const auto c = al_head(t2);
        const auto t3 = al_tail(t2);
        if (al_is_null(t3)) {
          return al_cons(xa_std_sort3_str(a, b, c, ks), acc);
        } else {
          return xa_std_sms_runs4(al_tail(t3), al_cons(xa_std_sort4_str(a, b, c, al_head(t3)), acc));
        }
      }
    }
  }
}

/// Sorts an all-string key list of length >= 5 using zero-reverse 2-run merge for 5..8 keys and 4-run merge sort above.
[[nodiscard]] AlVal xa_std_sort_str_keys(auto a, auto b, auto c, auto d, auto r4) {
  const auto e = al_head(r4);
  const auto t5 = al_tail(r4);
  if (al_is_null(t5)) {
    return xa_std_sms_merge_desc(xa_std_sort4_str_desc(a, b, c, d), r4, nullptr);
  } else {
    const auto f = al_head(t5);
    const auto t6 = al_tail(t5);
    if (al_is_null(t6)) {
      return xa_std_sms_merge_desc(
        xa_std_sort4_str_desc(a, b, c, d),
        al_if((xa_std_cmp_str(e, f) >= int64_t{0}), [&]() { return r4; }, [&]() { return al_cons(f, al_cons(e, nullptr)); }),
        nullptr
      );
    } else {
      const auto g = al_head(t6);
      const auto t7 = al_tail(t6);
      if (al_is_null(t7)) {
        return xa_std_sms_merge_desc(
          xa_std_sort4_str_desc(a, b, c, d),
          xa_std_sort3_str_desc(e, f, g),
          nullptr
        );
      } else if (al_is_null(al_tail(t7))) {
        return xa_std_sms_merge_desc(
          xa_std_sort4_str_desc(a, b, c, d),
          xa_std_sort4_str_desc(e, f, g, al_head(t7)),
          nullptr
        );
      } else {
        return xa_std_sms_loop(
          xa_std_sms_runs4(r4, al_cons(xa_std_sort4_str(a, b, c, d), nullptr)),
          true
        );
      }
    }
  }
}

/// Compares two pairs directly with eq and string fast paths before falling back to the iterative worklist.
[[nodiscard]] AlVal xa_std_cmp_pair(auto a, auto b) {
  if (al_eq(a, b)) {
    return int64_t{0};
  } else {
    const auto ah = al_head(a);
    const auto bh = al_head(b);
    if (al_eq(ah, bh)) {
      const auto at = al_tail(a);
      const auto bt = al_tail(b);
      if (al_eq(at, bt)) {
        return int64_t{0};
      } else if (al_is_str(at) && al_is_str(bt)) {
        return xa_std_cmp_str(at, bt);
      } else {
        return xa_std_kcmp_loop(al_cons(al_cons(at, bt), nullptr));
      }
    } else if (al_is_str(ah) && al_is_str(bh)) {
      const auto c = xa_std_cmp_str(ah, bh);
      if (c == int64_t{0}) {
        return xa_std_kcmp_loop(al_cons(al_cons(al_tail(a), al_tail(b)), nullptr));
      } else {
        return c;
      }
    } else {
      return xa_std_kcmp_loop(al_cons(al_cons(ah, bh), al_cons(al_cons(al_tail(a), al_tail(b)), nullptr)));
    }
  }
}

/// Compares equal-length vectors from index i with eq and string fast paths, falling back to the iterative worklist.
[[nodiscard]] AlVal xa_std_cmp_vec_at(auto a, auto b, auto i, auto n) {
  if (i >= n) {
    return int64_t{0};
  } else {
    const auto av = al_vec_ref(a, i);
    const auto bv = al_vec_ref(b, i);
    const auto next = al_fx_add(i, int64_t{1});
    if (al_eq(av, bv)) {
      return xa_std_cmp_vec_at(a, b, next, n);
    } else if (al_is_str(av) && al_is_str(bv)) {
      const auto c = xa_std_cmp_str(av, bv);
      if (c == int64_t{0}) {
        return xa_std_cmp_vec_at(a, b, next, n);
      } else {
        return c;
      }
    } else {
      return xa_std_kcmp_loop(xa_std_push_elems(a, b, al_fx_sub(n, int64_t{1}), nullptr));
    }
  }
}

/// Compares two vectors directly by length then elements without rank decoration overhead.
[[nodiscard]] AlVal xa_std_cmp_vec(auto a, auto b) {
  if (al_eq(a, b)) {
    return int64_t{0};
  } else {
    const auto la = al_len(a);
    const auto lb = al_len(b);
    if (la < lb) {
      return int64_t{-1};
    } else if (la > lb) {
      return int64_t{1};
    } else {
      return xa_std_cmp_vec_at(a, b, int64_t{0}, la);
    }
  }
}

/// Merges two same-rank undecorated runs of direction dir (1 asc / -1 desc) into a reversed-direction run.
[[nodiscard]] AlVal xa_std_rms_merge(auto r, auto a, auto b, auto acc, auto dir) {
  if (al_is_null(a)) {
    return xa_std_ms_rev_onto(b, acc);
  } else if (al_is_null(b)) {
    return xa_std_ms_rev_onto(a, acc);
  } else if (al_truthy([&]() -> AlVal {
    const auto c = [&]() -> AlVal {
      if (r == int64_t{5}) {
        return xa_std_cmp_pair(al_head(a), al_head(b));
      } else if (r == int64_t{6}) {
        return xa_std_cmp_vec(al_head(a), al_head(b));
      } else if (r == int64_t{0}) {
        return xa_std_cmp_num(al_head(a), al_head(b));
      } else {
        return xa_std_cmp_f64(al_head(a), al_head(b));
      }
    }();
    if (dir == int64_t{1}) {
      return (c <= int64_t{0});
    } else {
      return (c >= int64_t{0});
    }
  }())) {
    return xa_std_rms_merge(r, al_tail(a), b, al_cons(al_head(a), acc), dir);
  } else {
    return xa_std_rms_merge(r, a, al_tail(b), al_cons(al_head(b), acc), dir);
  }
}

/// Merges adjacent pairs of undecorated same-rank runs in one bottom-up pass.
[[nodiscard]] AlVal xa_std_rms_pass(auto r, auto runs, auto dir, auto acc) {
  if (al_is_null(runs)) {
    return acc;
  } else if (al_is_null(al_tail(runs))) {
    return al_cons(al_reverse(al_head(runs)), acc);
  } else {
    return xa_std_rms_pass(
      r,
      al_tail(al_tail(runs)),
      dir,
      al_cons(xa_std_rms_merge(r, al_head(runs), al_head(al_tail(runs)), nullptr, dir), acc)
    );
  }
}

/// Alternates bottom-up merge passes over same-rank runs until one ascending list remains.
[[nodiscard]] AlVal xa_std_rms_loop(auto r, auto runs, auto dir) {
  if (al_is_null(al_tail(runs))) {
    if (dir == int64_t{1}) {
      return al_head(runs);
    } else {
      return al_reverse(al_head(runs));
    }
  } else {
    return xa_std_rms_loop(r, xa_std_rms_pass(r, runs, dir, nullptr), al_fx_sub(int64_t{0}, dir));
  }
}

/// Pairs raw keys into descending 2-element runs to skip pass 1 of undecorated same-rank merge sort.
[[nodiscard]] AlVal xa_std_rms_pairs(auto r, auto ks, auto acc) {
  if (al_is_null(ks)) {
    return acc;
  } else {
    const auto a = al_head(ks);
    const auto t1 = al_tail(ks);
    if (al_is_null(t1)) {
      return al_cons(ks, acc);
    } else {
      const auto b = al_head(t1);
      const auto c = [&]() -> AlVal {
        if (r == int64_t{5}) {
          return xa_std_cmp_pair(a, b);
        } else if (r == int64_t{6}) {
          return xa_std_cmp_vec(a, b);
        } else if (r == int64_t{0}) {
          return xa_std_cmp_num(a, b);
        } else {
          return xa_std_cmp_f64(a, b);
        }
      }();
      return xa_std_rms_pairs(
        r,
        al_tail(t1),
        al_cons(al_if((c <= int64_t{0}), [&]() { return al_list(b, a); }, [&]() { return al_list(a, b); }), acc)
      );
    }
  }
}

/// Sorts a homogeneous same-rank bucket without allocating decoration tuples.
[[nodiscard]] AlVal xa_std_sort_rank(auto r, auto ks) {
  if (al_is_null(ks) || al_is_null(al_tail(ks))) {
    return ks;
  } else {
    return xa_std_rms_loop(r, xa_std_rms_pairs(r, ks, nullptr), int64_t{-1});
  }
}

/// Concatenates two sorted rank buckets without copying when either side is empty.
[[nodiscard]] AlVal xa_std_cat_bucket(auto a, auto b) {
  if (al_is_null(a)) {
    return b;
  } else if (al_is_null(b)) {
    return a;
  } else {
    return al_append(a, b);
  }
}

/// Partitions mixed keys by canonical type rank in one pass, sorts each non-empty bucket undecorated, and joins them.
[[nodiscard]] AlVal xa_std_bucket_loop(auto ks, auto b0, auto b1, auto b2, auto b3, auto b4, auto b5, auto b6, auto b7) {
  if (al_is_null(ks)) {
    [[maybe_unused]] const auto _x_th_1 = al_if((al_is_null(b7) || al_is_null(al_tail(b7))), [&]() { return b7; }, [&]() { return xa_std_sort_decorated(b7); });
    [[maybe_unused]] const auto _x_th_2 = xa_std_cat_bucket(xa_std_sort_rank(int64_t{6}, b6), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_std_cat_bucket(xa_std_sort_rank(int64_t{5}, b5), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_std_cat_bucket(b4, _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = xa_std_cat_bucket(
      al_if((al_is_null(b3) || al_is_null(al_tail(b3))), [&]() { return b3; }, [&]() { return xa_std_sort_decorated(b3); }),
      _x_th_4
    );
    [[maybe_unused]] const auto _x_th_6 = xa_std_cat_bucket(xa_std_sort_keys(b2), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = xa_std_cat_bucket(xa_std_sort_rank(int64_t{1}, b1), _x_th_6);
    return xa_std_cat_bucket(xa_std_sort_rank(int64_t{0}, b0), _x_th_7);
  } else {
    const auto k = al_head(ks);
    const auto rest = al_tail(ks);
    if (al_is_str(k)) {
      return xa_std_bucket_loop(rest, b0, b1, al_cons(k, b2), b3, b4, b5, b6, b7);
    } else if (al_is_int(k)) {
      return xa_std_bucket_loop(rest, al_cons(k, b0), b1, b2, b3, b4, b5, b6, b7);
    } else if (al_is_sym(k)) {
      return xa_std_bucket_loop(rest, b0, b1, b2, al_cons(k, b3), b4, b5, b6, b7);
    } else if (al_is_pair(k)) {
      return xa_std_bucket_loop(rest, b0, b1, b2, b3, b4, al_cons(k, b5), b6, b7);
    } else if (al_is_vec(k)) {
      return xa_std_bucket_loop(rest, b0, b1, b2, b3, b4, b5, al_cons(k, b6), b7);
    } else if (al_is_null(k)) {
      return xa_std_bucket_loop(rest, b0, b1, b2, b3, al_cons(k, b4), b5, b6, b7);
    } else if (al_is_f64(k)) {
      return xa_std_bucket_loop(rest, b0, al_cons(k, b1), b2, b3, b4, b5, b6, b7);
    } else {
      return xa_std_bucket_loop(rest, b0, b1, b2, b3, b4, b5, b6, al_cons(k, b7));
    }
  }
}

/// Runtime hook (xfn___xa_sort_keys) sorting raw HAMT map-keys into deterministic canonical order.
[[nodiscard]] AlVal xa_std_sort_keys(auto ks) {
  if (al_is_null(ks)) {
    return nullptr;
  } else {
    const auto t1 = al_tail(ks);
    if (al_is_null(t1)) {
      return ks;
    } else {
      const auto a = al_head(ks);
      const auto b = al_head(t1);
      const auto t2 = al_tail(t1);
      if (al_is_null(t2)) {
        return xa_std_sort2(a, b, ks);
      } else {
        const auto c = al_head(t2);
        const auto t3 = al_tail(t2);
        if (al_is_null(t3)) {
          if (al_is_str(a) && al_is_str(b) && al_is_str(c)) {
            return xa_std_sort3_str(a, b, c, ks);
          } else {
            return xa_std_bucket_loop(
              ks,
              nullptr,
              nullptr,
              nullptr,
              nullptr,
              nullptr,
              nullptr,
              nullptr,
              nullptr
            );
          }
        } else {
          const auto d = al_head(t3);
          const auto t4 = al_tail(t3);
          if (al_is_null(t4)) {
            if (al_is_str(a) && al_is_str(b) && al_is_str(c) && al_is_str(d)) {
              return xa_std_sort4_str(a, b, c, d);
            } else {
              return xa_std_bucket_loop(
                ks,
                nullptr,
                nullptr,
                nullptr,
                nullptr,
                nullptr,
                nullptr,
                nullptr,
                nullptr
              );
            }
          } else if (al_is_str(a) &&
            al_is_str(b) &&
            al_is_str(c) &&
            al_is_str(d) &&
            al_truthy(xa_std_all_str_p(t4))) {
            return xa_std_sort_str_keys(a, b, c, d, t4);
          } else {
            return xa_std_bucket_loop(
              ks,
              nullptr,
              nullptr,
              nullptr,
              nullptr,
              nullptr,
              nullptr,
              nullptr,
              nullptr
            );
          }
        }
      }
    }
  }
}


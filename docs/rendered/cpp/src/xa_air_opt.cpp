// [Alien pure view (cpp) | 225 fns, 0 structs | 0 effectful]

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
inline bool al_string_eq_at(const std::string& s, int64_t pos, const std::string& pat) {
  if (pos < 0 || static_cast<std::size_t>(pos) + pat.size() > s.size()) return false;
  return s.compare(static_cast<std::size_t>(pos), pat.size(), pat) == 0;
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
[[nodiscard]] AlVal xa_air_opt_loop_st_blk_count(auto blk, auto op, int64_t acc);
[[nodiscard]] AlVal xa_air_sbb_has_kind_p(auto fs, auto k);
[[nodiscard]] AlVal xa_air_sbb_pure_slice_p(std::vector<AlVal> insts, int64_t i, int64_t n, auto forbid, auto valtbl);
[[nodiscard]] AlVal xa_air_sbb_add_cold_refs(auto tas, auto blkidx, auto bset, int64_t depth);
[[nodiscard]] AlVal xa_air_sbb_mark_chain(auto ch, auto m);
[[nodiscard]] AlVal xa_air_pwf_ro_gfp_loop(auto m, auto rounds);
[[nodiscard]] AlVal xa_air_opt_dp_all_be_id_p(auto bps, int64_t j, auto pn, auto tname, auto blocks);
[[nodiscard]] AlVal xa_air_opt_loop_emit_a(auto ms, auto pfx, auto ty, auto op, auto args, auto attrs, auto fx);
[[nodiscard]] AlVal xa_air_opt_lv_ffi_i64_exit(auto ve_nm, auto vc_nm, auto vc2_nm, auto vp_nm, auto vpb_nm, auto pre_nm, int64_t lanes, auto lp, auto iv, auto ppvs, auto mbase, auto lim, auto spec, auto vty, auto fx, auto taken);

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
/// Intersects two fact maps via unordered `map-fold` over `m1` (key-disjoint, order-independent).
// local
[[nodiscard]] std::vector<AlVal> xa_air_opt_fmap_inter_fold(AlMap m1, AlMap m2) {
  return al_map_fold([=](auto acc, auto vn, auto fl1) -> AlVal {
    const auto fl2 = al_get(m2, vn);
    if (al_is_null(fl1) || al_is_null(fl2)) {
      return acc;
    } else {
      const auto common = xa_air_opt_facts_inter_loop(al_narrow<std::vector<AlVal>>(fl1), fl2, {});
      if (al_list_empty(common)) {
        return acc;
      } else {
        return xa_air_opt_fmap_put(
          al_narrow<std::vector<AlVal>>(acc),
          al_narrow<std::string>(vn),
          common
        );
      }
    }
  }, xa_air_opt_fmap_empty(), m1);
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
            return xa_air_opt_fmap_inter_fold(m1, m2);
          } else {
            return xa_air_opt_fmap_inter_fold(m2, m1);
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
      const auto v1 = al_get(m1, k);
      if (al_equal(v1, al_get(m2, k))) {
        return xa_air_opt_pmap_inter_delta(
          al_tail(k1s),
          k2,
          al_put(seen, k, true),
          m1,
          m2,
          xa_air_opt_pmap_put(acc, k, v1)
        );
      } else {
        return xa_air_opt_pmap_inter_delta(al_tail(k1s), k2, al_put(seen, k, true), m1, m2, acc);
      }
    }
  }
}

/// Intersects two scalar maps via unordered `map-fold` over `m1` when LCA fallback triggers.
// local
[[nodiscard]] std::vector<AlVal> xa_air_opt_pmap_inter_fold(AlMap m1, AlMap m2) {
  return al_map_fold([=](auto acc, auto k, auto v1) -> AlVal {
    const auto h2 = xa_sb_get(k, m2);
    if ((!al_is_null(h2)) && al_equal(v1, al_tail(h2))) {
      return xa_air_opt_pmap_add(al_narrow<std::vector<AlVal>>(acc), al_narrow<std::string>(k), v1);
    } else {
      return acc;
    }
  }, xa_air_opt_pmap_empty(), m1);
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
            return xa_air_opt_pmap_inter_fold(m1, m2);
          } else {
            return xa_air_opt_pmap_inter_fold(m2, m1);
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
        al_cons(next, xa_x64_compact_tc_prefix(orig, ops, nullptr))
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

/// True when any `(C P)` term of a `len-lin` fact references a variable in `subst`.
// local
[[nodiscard]] AlVal xa_air_opt_subst_ll_need_p(auto terms, auto subst) {
  if (al_is_null(terms)) {
    return nullptr;
  } else if (al_is_pair(al_head(terms)) &&
    al_is_pair(al_tail(al_head(terms))) &&
    al_has(subst, al_nth(int64_t{1}, al_head(terms)))) {
    return true;
  } else {
    return xa_air_opt_subst_ll_need_p(al_tail(terms), subst);
  }
}

/// Rewrite `(C P)` terms of a `len-lin` fact through `subst`, returning `'drop` if any peer folds to a non-var.
// local
[[nodiscard]] AlVal xa_air_opt_subst_ll_terms(auto terms, auto subst, auto acc) {
  if (al_is_null(terms)) {
    return al_reverse(acc);
  } else {
    const auto tm = al_head(terms);
    const auto p = al_nth(int64_t{1}, tm);
    const auto rep = al_if(al_has(subst, p), [&]() { return xa_air_opt_subst_resolve(al_list(al_sym("var"), p), subst, int64_t{0}); }, [&]() { return al_list(al_sym("var"), p); });
    if (al_is_pair(rep) && al_eq(al_head(rep), al_sym("var"))) {
      return xa_air_opt_subst_ll_terms(
        al_tail(terms),
        subst,
        al_cons(al_list(al_nth(int64_t{0}, tm), al_head(al_tail(rep))), acc)
      );
    } else {
      return al_sym("drop");
    }
  }
}

/// Checks whether any fact in a list is a `len-of` or `len-lin` referencing a variable in subst.
[[nodiscard]] AlVal xa_air_opt_subst_facts_need_p(auto facts, auto subst) {
  if (al_is_null(facts)) {
    return nullptr;
  } else if (al_is_pair(al_head(facts)) &&
    al_equal(al_head(al_head(facts)), "len-of") &&
    al_is_pair(al_tail(al_head(facts))) &&
    al_has(subst, al_nth(int64_t{1}, al_head(facts)))) {
    return true;
  } else if (al_is_pair(al_head(facts)) &&
    al_equal(al_head(al_head(facts)), "len-lin") &&
    al_is_pair(al_tail(al_head(facts))) &&
    al_truthy(xa_air_opt_subst_ll_need_p(al_tail(al_tail(al_head(facts))), subst))) {
    return true;
  } else {
    return xa_air_opt_subst_facts_need_p(al_tail(facts), subst);
  }
}

/// Rewrites `len-of` and `len-lin` peer references inside a fact list through subst (dropping non-var rewrites).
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
    } else if (al_is_pair(f) &&
      al_equal(al_head(f), "len-lin") &&
      al_is_pair(al_tail(f)) &&
      al_truthy(xa_air_opt_subst_ll_need_p(al_tail(al_tail(f)), subst))) {
      const auto nts = xa_air_opt_subst_ll_terms(al_tail(al_tail(f)), subst, nullptr);
      return xa_air_opt_subst_facts(
        al_tail(facts),
        subst,
        al_if(al_eq(nts, al_sym("drop")), [&]() { return acc; }, [&]() { return al_cons(al_cons("len-lin", al_cons(al_nth(int64_t{1}, f), nts)), acc); })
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
    const auto ds = al_if(al_is_vec(ins), [&]() { return al_at_c<1>(ins); }, [&]() { return al_nth(int64_t{1}, ins); });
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
      const auto op = al_if(al_is_vec(ins), [&]() { return al_at_c<2>(ins); }, [&]() { return al_nth(int64_t{2}, ins); });
      const auto facts = al_if(al_is_vec(ins), [&]() { return al_at_c<4>(ins); }, [&]() { return al_nth(int64_t{4}, ins); });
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
    const auto bv = al_is_vec(blk0);
    const auto bid = al_if(al_truthy(bv), [&]() { return al_at_c<1>(blk0); }, [&]() { return al_nth(int64_t{1}, blk0); });
    if ((!al_truthy(full_p)) && (!(al_equal(bid, b)))) {
      return nullptr;
    } else {
      const auto bname = al_if(al_truthy(bv), [&]() { return al_at_c<2>(blk0); }, [&]() { return al_nth(int64_t{2}, blk0); });
      const auto bps = al_if(al_truthy(bv), [&]() { return al_at_c<3>(blk0); }, [&]() { return al_nth(int64_t{3}, blk0); });
      const auto is = al_if(al_truthy(bv), [&]() { return al_at_c<4>(blk0); }, [&]() { return al_nth(int64_t{4}, blk0); });
      const auto nblk = [&]() -> AlVal {
        if ((!al_truthy(full_p)) || (bid == b)) {
          return blk0;
        } else {
          return xa_air_mk_blk(
            b,
            bname,
            bps,
            is,
            al_if(al_truthy(bv), [&]() { return al_at_c<5>(blk0); }, [&]() { return al_nth(int64_t{5}, blk0); }),
            al_if(al_truthy(bv), [&]() { return al_at_c<6>(blk0); }, [&]() { return al_nth(int64_t{6}, blk0); })
          );
        }
      }();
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
      if (al_truthy(xa_air_l_dual_has_ix_p(bid, acc))) {
        return xa_air_opt_blk_succs_args(al_tail(args), blkidx, acc, nullptr, cnt);
      } else {
        const auto nacc = al_cons(bid, acc);
        const auto ncnt = al_fx_add(cnt, int64_t{1});
        const auto nseen = al_if((ncnt >= int64_t{8}), [&]() { return xa_obj_x64_str_set(nacc, AlMap{}); }, [&]() { return nullptr; });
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

/// Successor-list vector and predecessor map of blocks `b` down to 0 using `!map`, fast-pathing `jump`/`br` without handlers.
// !unique: preds_m: !map
[[nodiscard]] AlVal xa_air_opt_pri_loop(auto blocks, int64_t b, auto blkidx, auto has_hnd, auto succ_acc, AlMap preds_m) {
  if (b < int64_t{0}) {
    return al_cons(xa_air_list_to_vec(succ_acc), preds_m);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto term = xa_air_blk_term(blk);
    const auto s2 = al_if((al_truthy(has_hnd) || al_is_null(term)), [&]() { return al_sym("slow"); }, [&]() { return xa_air_opt_blk_succs_2(xa_air_term_args(term), blkidx, nullptr, nullptr); });
    const auto succs = [&]() -> AlVal {
      if (!(al_eq(s2, al_sym("slow")))) {
        return s2;
      } else {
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
        return xa_air_v_edges_to_succs(alledges, nullptr);
      }
    }();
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

/// O(1) dense `!vec` predecessor accumulator for `xa-air-opt-pri-loop-v` (zero per-edge HAMT hashing).
// local
// !unique: pv: !vec, -> !vec
[[nodiscard]] std::vector<AlVal> xa_air_opt_add_preds_v(int64_t b, auto succs, std::vector<AlVal> pv) {
  if (al_is_null(succs)) {
    return pv;
  } else {
    const auto s = al_head(succs);
    return xa_air_opt_add_preds_v(
      b,
      al_tail(succs),
      al_vec_set(pv, s, al_cons(b, al_vec_ref(pv, s)))
    );
  }
}

/// Materialize non-empty entries of dense predecessor vector `pv` into a `!map` once (1 `put` per block).
// local
// !unique: m: !map, -> !map
[[nodiscard]] AlMap xa_air_opt_pv_to_map(std::vector<AlVal> pv, int64_t b, int64_t nb, AlMap m) {
  if (b >= nb) {
    return m;
  } else {
    const auto ps = al_vec_ref(pv, b);
    return xa_air_opt_pv_to_map(
      pv,
      al_fx_add(b, int64_t{1}),
      nb,
      al_if(al_is_null(ps), [&]() { return m; }, [&]() { return al_put(m, b, ps); })
    );
  }
}

/// Dense `!vec` successor + predecessor builder for `xa-air-opt-blks-pri` (zero per-edge HAMT hashing).
// local
// !unique: pv: !vec
[[nodiscard]] AlVal xa_air_opt_pri_loop_v(auto blocks, int64_t b, auto blkidx, auto has_hnd, auto succ_acc, std::vector<AlVal> pv) {
  if (b < int64_t{0}) {
    return al_cons(xa_air_list_to_vec(succ_acc), pv);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto term = xa_air_blk_term(blk);
    const auto s2 = al_if((al_truthy(has_hnd) || al_is_null(term)), [&]() { return al_sym("slow"); }, [&]() { return xa_air_opt_blk_succs_2(xa_air_term_args(term), blkidx, nullptr, nullptr); });
    const auto succs = [&]() -> AlVal {
      if (!(al_eq(s2, al_sym("slow")))) {
        return s2;
      } else {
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
        return xa_air_v_edges_to_succs(alledges, nullptr);
      }
    }();
    return xa_air_opt_pri_loop_v(
      blocks,
      al_fx_sub(b, int64_t{1}),
      blkidx,
      has_hnd,
      al_cons(succs, succ_acc),
      xa_air_opt_add_preds_v(b, succs, pv)
    );
  }
}

/// `(preds-m rpo idom)` of xa-air-opt-blks-cfg-rpo (its `(nth 2 (nth 0 r))`, `(nth 1 r)` and `(nth 3 r)`), without the
/// edge, incoming-edge and handler-target tables, and with dense `!vec` predecessor/idom tables up to the dense cap.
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
    const auto sp = xa_air_opt_pri_loop_v(
      blocks,
      al_fx_sub(nb, int64_t{1}),
      blkidx,
      has_hnd,
      nullptr,
      xa_air_mk_vec_fill(nb, nullptr)
    );
    const auto pv = al_tail(sp);
    const auto rpo = xa_air_opt_rpo_dense(blocks, blkidx, has_hnd, al_head(sp));
    const auto idom = xa_air_opt_idom_dense_pv(rpo, pv, nb, xa_air_opt_rpo_rank(rpo, nb));
    const auto preds_m = xa_air_opt_pv_to_map(pv, int64_t{0}, nb, {});
    return al_list(preds_m, rpo, idom);
  }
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

/// Checks whether a kind belongs to the vec family (vec, raw-f64-struct, or raw-i64-struct).
[[nodiscard]] AlVal xa_air_opt_h_vec_subkind_p(auto k) {
  const auto kn = xa_air_h2l_norm_kind(k);
  return (al_equal(kn, "vec") || al_equal(kn, "raw-f64-struct") || al_equal(kn, "raw-i64-struct"));
}

/// Maps a normalized AIR-H kind name to its runtime 3-bit value tag, or -1 if union/unknown.
[[nodiscard]] AlVal xa_air_opt_h_kind_tag(auto k) {
  const auto kn = xa_air_h2l_norm_kind(k);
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
  const auto kn = xa_air_h2l_norm_kind(k);
  return (al_equal(kn, "number") ||
    al_equal(kn, "list") ||
    (xa_air_opt_h_kind_tag(kn) >= int64_t{0}));
}

/// Tests whether a proven kind satisfies a target kind check, respecting vec/list/number subkinds.
[[nodiscard]] AlVal xa_air_opt_h_kind_satisfy_p(auto kk, auto kind) {
  const auto k1 = xa_air_h2l_norm_kind(kk);
  const auto k2 = xa_air_h2l_norm_kind(kind);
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
  const auto k2 = xa_air_h2l_norm_kind(kind);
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
  const auto k1 = xa_air_h2l_norm_kind(kk);
  const auto k2 = xa_air_h2l_norm_kind(kind);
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
  const auto k2 = xa_air_h2l_norm_kind(kind);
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

/// True when masked header subtag `k` denotes a fixed-length vector whose element count lives at byte offset +3.
[[nodiscard]] AlVal xa_air_opt_dp_vec_subtag_p(auto k) {
  return (al_equal(k, int64_t{104}) ||
    al_equal(k, int64_t{248}) ||
    al_equal(k, int64_t{136}) ||
    al_equal(k, int64_t{56}) ||
    al_equal(k, int64_t{88}) ||
    al_equal(k, int64_t{184}));
}

/// Retain immutable `"vl:"` (fixed-length vector element count) keys across dominator merges without extending `"vb:"` live ranges across loops.
[[nodiscard]] AlVal xa_air_opt_dp_keep_vl(auto add_m) {
  return al_map_fold([=](auto out, auto k, auto v) -> AlVal {
    if (al_is_str(k) &&
      (al_len(k) >= int64_t{3}) &&
      (al_string_eq_at(k, int64_t{0}, "vl:") || al_string_eq_at(k, int64_t{0}, "vb:"))) {
      return al_put(out, k, v);
    } else {
      return out;
    }
  }, AlMap{}, add_m);
}

/// Propagate non-negative `srng` bounds from `(l.shl base 3)` (`"shl3:<v>" -> base` in `ptr-m`) back to `base`.
/// Sound because `"shl3:"` is recorded only for fit61 `base` (`base * 8` cannot wrap signed i64).
[[nodiscard]] AlVal xa_air_opt_l_dp_srng_unshl3_var(auto opnd, auto ptr_m, auto srng) {
  if ((al_len(ptr_m) == int64_t{0}) || (!(al_eq(xa_air_v_op_tag(opnd), al_sym("var"))))) {
    return srng;
  } else {
    const auto vn = xa_air_v_op_arg1(opnd);
    const auto base = al_get(ptr_m, al_cat("shl3:", vn));
    const auto rv = al_if(al_is_null(base), [&]() { return nullptr; }, [&]() { return al_get(srng, vn); });
    if (al_is_null(rv)) {
      return srng;
    } else {
      const auto lo = al_head(rv);
      const auto hi = al_tail(rv);
      const auto blo = al_if(((!al_is_null(lo)) && (lo >= int64_t{0}) && (lo <= int64_t{1152921504606846968LL})), [&]() { return al_shr(al_fx_add(lo, int64_t{7}), int64_t{3}); }, [&]() { return nullptr; });
      const auto bhi = al_if(((!al_is_null(hi)) && (hi >= int64_t{0}) && (hi <= int64_t{1152921504606846975LL})), [&]() { return al_shr(hi, int64_t{3}); }, [&]() { return nullptr; });
      if (al_is_null(blo) && al_is_null(bhi)) {
        return srng;
      } else {
        return xa_air_opt_l_dp_srng_tighten(srng, base, blo, bhi);
      }
    }
  }
}

/// Apply `xa-air-opt-l-dp-srng-edge` and project any tightened `shl3:` bounds back to their unshifted base vars.
[[nodiscard]] AlVal xa_air_opt_l_dp_srng_edge_shl(auto cinfo, auto pol, auto valtbl, auto ptr_m, auto srng) {
  const auto s1 = xa_air_opt_l_dp_srng_edge(cinfo, pol, valtbl, srng);
  if (al_eq(s1, srng) || (al_len(ptr_m) == int64_t{0})) {
    return s1;
  } else {
    return xa_air_opt_l_dp_srng_unshl3_var(
      al_nth(int64_t{2}, cinfo),
      ptr_m,
      xa_air_opt_l_dp_srng_unshl3_var(al_nth(int64_t{1}, cinfo), ptr_m, s1)
    );
  }
}

/// True when runtime routine `rtn` returns a packed fixed-length vector with identical subtag and element count as arg 0.
/// Plain `rt_{fbip,b}_vec_set` are excluded because `rt_vec_set_raw` converts raw structs (subtags 120/152) to subtag 104.
[[nodiscard]] AlVal xa_air_opt_dp_len_pres_rt_p(auto rtn) {
  return (al_is_str(rtn) &&
    (al_equal(rtn, "rt_fbip_u8_vec_set") ||
      al_equal(rtn, "rt_b_u8_vec_set") ||
      al_equal(rtn, "rt_fbip_u8_vec_set_u16") ||
      al_equal(rtn, "rt_b_u8_vec_set_u16") ||
      al_equal(rtn, "rt_fbip_u8_vec_set_u32") ||
      al_equal(rtn, "rt_b_u8_vec_set_u32") ||
      al_equal(rtn, "rt_fbip_u8_vec_set_u56") ||
      al_equal(rtn, "rt_b_u8_vec_set_u56") ||
      al_equal(rtn, "rt_fbip_u8_vec_copy") ||
      al_equal(rtn, "rt_b_u8_vec_copy") ||
      al_equal(rtn, "rt_fbip_u8_vec_fill") ||
      al_equal(rtn, "rt_b_u8_vec_fill") ||
      al_equal(rtn, "rt_fbip_u8_vec_copy_str") ||
      al_equal(rtn, "rt_b_u8_vec_copy_str") ||
      al_equal(rtn, "rt_fbip_i64_vec_set") ||
      al_equal(rtn, "rt_b_i64_vec_set") ||
      al_equal(rtn, "rt_fbip_f64_vec_set") ||
      al_equal(rtn, "rt_b_f64_vec_set") ||
      al_equal(rtn, "rt_fbip_i32_vec_set") ||
      al_equal(rtn, "rt_b_i32_vec_set") ||
      al_equal(rtn, "rt_fbip_f32_vec_set") ||
      al_equal(rtn, "rt_b_f32_vec_set")));
}

/// Resolve `v` through `ref:` in `pm` (returns `v` when absent).
[[nodiscard]] AlVal xa_air_opt_dp_ref_get(auto v, auto pm) {
  const auto r = al_if((al_len(pm) > int64_t{0}), [&]() { return al_get(pm, al_cat("ref:", v)); }, [&]() { return nullptr; });
  if (al_is_null(r)) {
    return v;
  } else {
    return r;
  }
}

/// Sole `blk-ref` edge argument list from block `pid` to block named `tname`, else nil.
[[nodiscard]] AlVal xa_air_opt_dp_pred_eargs(auto pid, auto tname, auto blocks) {
  const auto tm = xa_air_blk_term(al_vec_ref(blocks, pid));
  const auto op = al_if(al_is_null(tm), [&]() { return ""; }, [&]() { return al_str(xa_air_term_op(tm)); });
  const auto as = al_if(al_is_null(tm), [&]() { return nullptr; }, [&]() { return xa_air_term_args(tm); });
  if (al_equal(op, "jump") &&
    al_is_pair(as) &&
    al_eq(xa_air_v_op_tag(al_head(as)), al_sym("blk-ref")) &&
    al_equal(xa_air_v_op_arg1(al_head(as)), tname)) {
    return xa_air_v_op_arg2(al_head(as));
  } else if (al_equal(op, "br") &&
    al_is_pair(as) &&
    al_is_pair(al_tail(as)) &&
    al_is_pair(al_tail(al_tail(as)))) {
    const auto t1 = al_nth(int64_t{1}, as);
    const auto f1 = al_nth(int64_t{2}, as);
    const auto mt = (al_eq(xa_air_v_op_tag(t1), al_sym("blk-ref")) && al_equal(xa_air_v_op_arg1(t1), tname));
    const auto mf = (al_eq(xa_air_v_op_tag(f1), al_sym("blk-ref")) && al_equal(xa_air_v_op_arg1(f1), tname));
    if (al_truthy(mt) && (!al_truthy(mf))) {
      return xa_air_v_op_arg2(t1);
    } else if (al_truthy(mf) && (!al_truthy(mt))) {
      return xa_air_v_op_arg2(f1);
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Common dominating `ref:` root for parameter index `j` across all predecessors `ps` (using `exit-m`), or nil.
[[nodiscard]] AlVal xa_air_opt_dp_join_param_root(auto ps, auto j, auto tname, auto blocks, auto exit_m, auto root) {
  if (al_is_null(ps)) {
    return root;
  } else {
    const auto pid = al_head(ps);
    const auto est = al_get(exit_m, pid);
    const auto ea = al_if(al_is_null(est), [&]() { return nullptr; }, [&]() { return xa_air_opt_dp_pred_eargs(pid, tname, blocks); });
    const auto arg = al_if((al_is_pair(ea) && (j < xa_list_len(ea))), [&]() { return al_nth(j, ea); }, [&]() { return nullptr; });
    if (!(al_is_pair(arg) && al_eq(xa_air_v_op_tag(arg), al_sym("var")))) {
      return nullptr;
    } else {
      const auto r = xa_air_opt_dp_ref_get(xa_air_v_op_arg1(arg), al_at_c<4>(est));
      if (al_is_null(root) || al_equal(root, r)) {
        return xa_air_opt_dp_join_param_root(al_tail(ps), j, tname, blocks, exit_m, r);
      } else {
        return nullptr;
      }
    }
  }
}

/// True when every predecessor in `ps` passes a proven packed-vector `var` (via `valtbl` or `pv:` in `ptr-m`) at param `j`.
// local
[[nodiscard]] AlVal xa_air_opt_dp_join_param_pv_p(auto ps, auto j, auto tname, auto blocks, auto exit_m, auto valtbl) {
  if (al_is_null(ps)) {
    return true;
  } else {
    const auto pid = al_head(ps);
    const auto est = al_get(exit_m, pid);
    const auto ea = al_if(al_is_null(est), [&]() { return nullptr; }, [&]() { return xa_air_opt_dp_pred_eargs(pid, tname, blocks); });
    const auto arg = al_if((al_is_pair(ea) && (j < xa_list_len(ea))), [&]() { return al_nth(j, ea); }, [&]() { return nullptr; });
    if (!(al_is_pair(arg) && al_eq(xa_air_v_op_tag(arg), al_sym("var")))) {
      return nullptr;
    } else {
      const auto av = xa_air_v_op_arg1(arg);
      const auto pm = al_at_c<4>(est);
      if (al_has(pm, al_cat("pv:", av)) ||
        al_truthy(xa_air_dp_packed_vec_kind_p(xa_air_v_val_facts(av, valtbl)))) {
        return xa_air_opt_dp_join_param_pv_p(al_tail(ps), j, tname, blocks, exit_m, valtbl);
      } else {
        return nullptr;
      }
    }
  }
}

/// Bind `ref:<param> -> root` and `pv:<param> -> t` in `pm` for `val` parameters of DAG join `blk`.
[[nodiscard]] AlVal xa_air_opt_dp_join_refs(auto params, auto j, auto ps, auto tname, auto blocks, auto exit_m, auto pm, auto am, auto valtbl) {
  if (al_is_null(params)) {
    return pm;
  } else {
    const auto p = al_head(params);
    const auto pn = xa_air_v_param_name(p);
    const auto is_val = al_equal(al_str(xa_air_v_param_type(p)), "val");
    const auto r = al_if(al_truthy(is_val), [&]() { return xa_air_opt_dp_join_param_root(ps, j, tname, blocks, exit_m, nullptr); }, [&]() { return nullptr; });
    const auto rfs = al_if(al_is_null(r), [&]() { return nullptr; }, [&]() { return xa_air_v_val_facts(r, valtbl); });
    const auto ok = al_and(
      (!al_is_null(r)),
      [&]() -> AlVal {
        return al_or(
          al_has(pm, al_cat("s104:", r)),
          [&]() -> AlVal {
            return al_or(
              al_has(am, al_cat("vl:", r)),
              [&]() -> AlVal {
                return al_or(
                  al_has(pm, al_cat("pv:", r)),
                  [&]() -> AlVal {
                    return al_or(
                      xa_air_dp_packed_vec_kind_p(rfs),
                      [&]() -> AlVal {
                        return al_and(
                          xa_air_dp_vec_kind_p(rfs),
                          [&]() -> AlVal {
                            return (!al_is_null(xa_air_dp_len_is_fact(rfs)));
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
    const auto pm1 = al_if(al_truthy(ok), [&]() { return al_put(pm, al_cat("ref:", pn), r); }, [&]() { return pm; });
    const auto pv_ok = al_and(
      is_val,
      [&]() -> AlVal {
        return al_or(
          al_and(
            ok,
            [&]() -> AlVal {
              return al_or(
                al_has(pm, al_cat("pv:", r)),
                [&]() -> AlVal {
                  return xa_air_dp_packed_vec_kind_p(rfs);
                }
              );
            }
          ),
          [&]() -> AlVal {
            return xa_air_opt_dp_join_param_pv_p(ps, j, tname, blocks, exit_m, valtbl);
          }
        );
      }
    );
    const auto pm2 = al_if(al_truthy(pv_ok), [&]() { return al_put(pm1, al_cat("pv:", pn), true); }, [&]() { return pm1; });
    return xa_air_opt_dp_join_refs(
      al_tail(params),
      al_fx_add(j, int64_t{1}),
      ps,
      tname,
      blocks,
      exit_m,
      pm2,
      am,
      valtbl
    );
  }
}

/// Record `ref:`/`lbv:`/`pv:` on `d0` from `ref-src` for `h.refine`, `l.copy`, or length-preserving `call.rt` mutators.
[[nodiscard]] AlVal xa_air_opt_dp_bind_ref_inst(auto d0, auto op, auto args, auto ref_src, auto ptr_m, auto valtbl) {
  if (al_is_null(ref_src)) {
    return ptr_m;
  } else {
    const auto rv = xa_air_opt_dp_ref_get(ref_src, ptr_m);
    const auto p0 = al_put(ptr_m, al_cat("ref:", d0), rv);
    const auto lb = al_if((al_equal(op, "h.refine") || al_equal(op, "l.copy")), [&]() { return al_get(ptr_m, al_cat("lbv:", ref_src)); }, [&]() { return nullptr; });
    const auto p1 = al_if(al_is_null(lb), [&]() { return p0; }, [&]() { return al_put(p0, al_cat("lbv:", d0), lb); });
    const auto is_pv = al_or(
      al_and(
        al_equal(op, "call.rt"),
        [&]() -> AlVal {
          return xa_air_opt_dp_len_pres_rt_p(xa_air_v_callee_name(args));
        }
      ),
      [&]() -> AlVal {
        return al_or(
          al_has(ptr_m, al_cat("pv:", ref_src)),
          [&]() -> AlVal {
            return al_or(
              al_has(ptr_m, al_cat("pv:", rv)),
              [&]() -> AlVal {
                return xa_air_dp_packed_vec_kind_p(xa_air_v_val_facts(ref_src, valtbl));
              }
            );
          }
        );
      }
    );
    if (al_truthy(is_pv)) {
      return al_put(p1, al_cat("pv:", d0), true);
    } else {
      return p1;
    }
  }
}

/// True when `ins` is a pure, non-trapping, non-pinned, GC-free instruction safe to clone inside a PWF store chain.
// local
[[nodiscard]] AlVal xa_air_pwf_chain_inst_p(auto ins) {
  const auto op = xa_air_pwf_op(ins);
  const auto ds = xa_air_inst_dsts(ins);
  return al_and(
    xa_air_pwf_safe_op_p(op),
    [&]() -> AlVal {
      return ((!al_truthy(xa_air_r1_pinned_inst_p(ins))) &&
        (!(al_equal(op, "l.sdiv") ||
          al_equal(op, "l.srem") ||
          al_equal(op, "l.udiv") ||
          al_equal(op, "l.urem"))) &&
        (al_is_null(ds) || al_is_null(al_tail(ds))));
    }
  );
}

/// True when every instruction in `insts[i..n)` satisfies `xa-air-pwf-chain-inst-p`.
// local
[[nodiscard]] AlVal xa_air_pwf_chain_insts_ok_p(auto insts, auto i, auto n) {
  if (i >= n) {
    return true;
  } else if (al_truthy(xa_air_pwf_chain_inst_p(xa_air_v_inst_at(insts, i)))) {
    return xa_air_pwf_chain_insts_ok_p(insts, al_fx_add(i, int64_t{1}), n);
  } else {
    return nullptr;
  }
}

/// Target `(tid . args)` of unconditional `(jump (blk-ref name args))` with exact arity `nargs`, else nil.
// local
[[nodiscard]] AlVal xa_air_pwf_jump_tgt(auto blk, auto blkidx, auto nargs) {
  const auto tm = xa_air_blk_term(blk);
  const auto ta = al_if(al_is_null(tm), [&]() { return nullptr; }, [&]() { return xa_air_term_args(tm); });
  if ((!al_is_null(tm)) &&
    al_equal(al_str(xa_air_term_op(tm)), "jump") &&
    (xa_list_len(ta) == int64_t{1}) &&
    al_eq(xa_air_v_op_tag(al_head(ta)), al_sym("blk-ref")) &&
    (xa_list_len(xa_air_v_op_arg2(al_head(ta))) == nargs)) {
    return al_cons(al_get(blkidx, xa_air_v_op_arg1(al_head(ta))), xa_air_v_op_arg2(al_head(ta)));
  } else {
    return nullptr;
  }
}

/// Fast-store tail `(j-id . p-extra-or-nil)` of site `s`: accepts 1-block `P -> J(v)` or 2-block `P -> P2 -> J(v)`.
// local
[[nodiscard]] AlVal xa_air_pwf_p_tail(auto p, auto v, auto blocks, auto blkidx, auto preds, auto irr) {
  const auto jp1 = xa_air_pwf_jump_tgt(al_vec_ref(blocks, p), blkidx, int64_t{1});
  if (al_is_pair(jp1) &&
    al_is_int(al_head(jp1)) &&
    al_equal(xa_air_pwf_var(al_head(al_tail(jp1))), v)) {
    return al_cons(al_head(jp1), nullptr);
  } else {
    const auto jp0 = xa_air_pwf_jump_tgt(al_vec_ref(blocks, p), blkidx, int64_t{0});
    const auto p2 = al_if((al_is_pair(jp0) && al_is_int(al_head(jp0))), [&]() { return al_head(jp0); }, [&]() { return nullptr; });
    const auto ep = al_if((al_is_null(p2) || al_has(irr, p2)), [&]() { return nullptr; }, [&]() { return xa_air_pwf_sole_pred(preds, p2); });
    const auto b2 = al_if((al_is_pair(ep) && (al_nth(int64_t{0}, ep) == p)), [&]() { return al_vec_ref(blocks, p2); }, [&]() { return nullptr; });
    const auto jp2 = al_if(al_is_null(b2), [&]() { return nullptr; }, [&]() { return xa_air_pwf_jump_tgt(b2, blkidx, int64_t{1}); });
    if (al_is_pair(jp2) &&
      al_is_int(al_head(jp2)) &&
      al_equal(xa_air_pwf_var(al_head(al_tail(jp2))), v) &&
      al_is_null(xa_air_blk_params(b2)) &&
      (!(al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(b2), "handler")))) &&
      al_truthy(xa_air_pwf_chain_insts_ok_p(
        xa_air_blk_insts(b2),
        int64_t{0},
        xa_air_v_ninsts(xa_air_blk_insts(b2))
      ))) {
      return al_cons(al_head(jp2), p2);
    } else {
      return nullptr;
    }
  }
}

/// Join info `(j-id j-param p-extra-or-nil)` of site `s` when `P` (1 or 2 blocks) and `F` join into 1-val-param `J`
/// (`exact-p = t` requires exactly 2 preds for cloned intermediate joins; `nil` allows >= 2 preds for final exit joins).
// local
[[nodiscard]] AlVal xa_air_pwf_site_join(auto s, auto blocks, auto blkidx, auto preds, auto irr, auto exact_p) {
  const auto p = al_nth(int64_t{2}, s);
  const auto f = al_nth(int64_t{3}, s);
  const auto v = al_nth(int64_t{4}, s);
  const auto pt = xa_air_pwf_p_tail(p, v, blocks, blkidx, preds, irr);
  const auto jf = xa_air_pwf_jump_tgt(al_vec_ref(blocks, f), blkidx, int64_t{1});
  if (al_is_pair(pt) &&
    al_is_pair(jf) &&
    al_is_int(al_head(jf)) &&
    al_equal(al_head(pt), al_head(jf))) {
    const auto j = al_head(pt);
    const auto jb = al_vec_ref(blocks, j);
    const auto ps = xa_air_blk_params(jb);
    const auto es = al_get(preds, j);
    const auto np = xa_list_len(es);
    if ((xa_list_len(ps) == int64_t{1}) &&
      al_equal(al_str(xa_air_v_param_type(al_head(ps))), "val") &&
      al_truthy((al_truthy(exact_p) ? (np == int64_t{2}) : (np >= int64_t{2}))) &&
      (!(al_has(irr, j))) &&
      (!(al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(jb), "handler"))))) {
      return al_list(j, xa_air_v_param_name(al_head(ps)), al_tail(pt));
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Next site `(s2 j-in j-out p2-extra-or-nil)` linked after `s` through `J` (and optional `J -> H2`), else nil.
// local
[[nodiscard]] AlVal xa_air_pwf_chain_next(auto s, auto blocks, auto blkidx, auto preds, auto irr, auto uses, auto hsite) {
  const auto jn = xa_air_pwf_site_join(s, blocks, blkidx, preds, irr, true);
  if (al_is_null(jn)) {
    return nullptr;
  } else {
    const auto j = al_nth(int64_t{0}, jn);
    const auto vj = al_nth(int64_t{1}, jn);
    const auto jb = al_vec_ref(blocks, j);
    const auto ji = xa_air_blk_insts(jb);
    const auto jni = xa_air_v_ninsts(ji);
    const auto s2a = al_get(hsite, j);
    const auto h2 = [&]() -> AlVal {
      if (!al_is_null(s2a)) {
        return j;
      } else if (al_truthy(xa_air_pwf_chain_insts_ok_p(ji, int64_t{0}, jni))) {
        const auto jt = xa_air_pwf_jump_tgt(jb, blkidx, int64_t{0});
        const auto t0 = al_if(al_is_pair(jt), [&]() { return al_head(jt); }, [&]() { return nullptr; });
        const auto ep = al_if((al_is_int(t0) && (!(al_has(irr, t0)))), [&]() { return xa_air_pwf_sole_pred(preds, t0); }, [&]() { return nullptr; });
        if (al_is_int(t0) &&
          (!(al_is_null(al_get(hsite, t0)))) &&
          al_is_pair(ep) &&
          (al_nth(int64_t{0}, ep) == j) &&
          al_is_null(xa_air_blk_params(al_vec_ref(blocks, t0))) &&
          (!(al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(al_vec_ref(blocks, t0)), "handler"))))) {
          return t0;
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    }();
    const auto s2 = al_if(al_is_null(h2), [&]() { return nullptr; }, [&]() { return al_get(hsite, h2); });
    if (al_is_null(s2) ||
      (h2 == al_nth(int64_t{0}, s)) ||
      (!(al_equal(al_nth(int64_t{4}, s2), vj))) ||
      (!(al_eq(al_nth(int64_t{5}, s2), al_nth(int64_t{5}, s)))) ||
      al_has(irr, al_nth(int64_t{2}, s2)) ||
      al_truthy(xa_air_v_has_attr_p(
        xa_air_blk_attrs(al_vec_ref(blocks, al_nth(int64_t{2}, s2))),
        "handler"
      ))) {
      return nullptr;
    } else {
      const auto jn2 = xa_air_pwf_site_join(s2, blocks, blkidx, preds, irr, nullptr);
      const auto hb2 = al_vec_ref(blocks, h2);
      const auto hi2 = xa_air_blk_insts(hb2);
      const auto hn2 = xa_air_v_ninsts(hi2);
      const auto k2 = xa_air_pwf_sb_tail(
        hi2,
        xa_air_pwf_var(al_head(xa_air_term_args(xa_air_blk_term(hb2)))),
        uses
      );
      const auto pi2 = xa_air_blk_insts(al_vec_ref(blocks, al_nth(int64_t{2}, s2)));
      if ((!al_is_null(jn2)) &&
        (!(al_nth(int64_t{0}, jn2) == j)) &&
        al_truthy(xa_air_pwf_chain_insts_ok_p(hi2, int64_t{0}, al_fx_sub(hn2, k2))) &&
        al_truthy(xa_air_pwf_chain_insts_ok_p(pi2, int64_t{0}, xa_air_v_ninsts(pi2)))) {
        return al_list(s2, j, al_nth(int64_t{0}, jn2), al_nth(int64_t{2}, jn2));
      } else {
        return nullptr;
      }
    }
  }
}

/// Build edge maps `(next-m . prev-m)` over `sites` keyed by site `h`.
// local
[[nodiscard]] AlVal xa_air_pwf_chain_edges(auto sites, auto blocks, auto blkidx, auto preds, auto irr, auto uses, auto hsite, auto nm, auto pm) {
  if (al_is_null(sites)) {
    return al_cons(nm, pm);
  } else {
    const auto s = al_head(sites);
    const auto nx = xa_air_pwf_chain_next(s, blocks, blkidx, preds, irr, uses, hsite);
    if (al_is_null(nx)) {
      return xa_air_pwf_chain_edges(al_tail(sites), blocks, blkidx, preds, irr, uses, hsite, nm, pm);
    } else {
      return xa_air_pwf_chain_edges(
        al_tail(sites),
        blocks,
        blkidx,
        preds,
        irr,
        uses,
        hsite,
        al_put(nm, al_nth(int64_t{0}, s), nx),
        al_put(pm, al_nth(int64_t{0}, al_head(nx)), true)
      );
    }
  }
}

/// Follow chain links from `s` into `((s j-in j-out p2-extra) ...)`, returning list in order.
// local
[[nodiscard]] AlVal xa_air_pwf_chain_walk(auto s, auto nm, auto seen, auto acc) {
  const auto nx = al_get(nm, al_nth(int64_t{0}, s));
  if (al_is_null(nx) || al_has(seen, al_nth(int64_t{0}, al_head(nx)))) {
    return al_reverse(acc);
  } else {
    return xa_air_pwf_chain_walk(
      al_head(nx),
      nm,
      al_put(seen, al_nth(int64_t{0}, al_head(nx)), true),
      al_cons(nx, acc)
    );
  }
}

/// Block IDs belonging to tail steps `steps` (`((s_i j_prev j_out p_extra) ...)`), deduplicated for local-use counting.
// local
[[nodiscard]] AlVal xa_air_pwf_chain_blks(auto steps, auto acc) {
  if (al_is_null(steps)) {
    return acc;
  } else {
    const auto st = al_head(steps);
    const auto s = al_nth(int64_t{0}, st);
    const auto jp = al_nth(int64_t{1}, st);
    const auto px = al_nth(int64_t{3}, st);
    const auto h = al_nth(int64_t{0}, s);
    const auto acc0 = al_if(al_is_null(px), [&]() { return acc; }, [&]() { return al_cons(px, acc); });
    const auto acc1 = al_cons(h, al_cons(al_nth(int64_t{1}, s), al_cons(al_nth(int64_t{2}, s), al_cons(al_nth(int64_t{3}, s), acc0))));
    const auto acc2 = al_if((jp == h), [&]() { return acc1; }, [&]() { return al_cons(jp, acc1); });
    return xa_air_pwf_chain_blks(al_tail(steps), xa_rev_prepend(al_nth(int64_t{6}, s), acc2));
  }
}

/// True when every dst defined in `insts[i..n)` has all function uses inside `lu`.
// local
[[nodiscard]] AlVal xa_air_pwf_chain_noesc_insts(auto insts, auto i, auto n, auto uses, auto lu) {
  if (i >= n) {
    return true;
  } else {
    const auto d = xa_air_pwf_dst(xa_air_v_inst_at(insts, i));
    if ((!al_is_null(d)) && (!(al_equal(al_get(uses, d), al_get(lu, d))))) {
      return nullptr;
    } else {
      return xa_air_pwf_chain_noesc_insts(insts, al_fx_add(i, int64_t{1}), n, uses, lu);
    }
  }
}

/// True when no SSA value defined in cloned `J_prev`/`H_i`/`P_i`/`P_extra` of `steps` escapes outside `lu`.
// local
[[nodiscard]] AlVal xa_air_pwf_chain_noesc_p(auto steps, auto blocks, auto uses, auto lu) {
  if (al_is_null(steps)) {
    return true;
  } else {
    const auto st = al_head(steps);
    const auto s = al_nth(int64_t{0}, st);
    const auto jp = al_nth(int64_t{1}, st);
    const auto px = al_nth(int64_t{3}, st);
    const auto h = al_nth(int64_t{0}, s);
    const auto ji = al_if((jp == h), [&]() { return nullptr; }, [&]() { return xa_air_blk_insts(al_vec_ref(blocks, jp)); });
    const auto hb = al_vec_ref(blocks, h);
    const auto hi = xa_air_blk_insts(hb);
    const auto hn = xa_air_v_ninsts(hi);
    const auto k = xa_air_pwf_sb_tail(
      hi,
      xa_air_pwf_var(al_head(xa_air_term_args(xa_air_blk_term(hb)))),
      uses
    );
    const auto pi = xa_air_blk_insts(al_vec_ref(blocks, al_nth(int64_t{2}, s)));
    const auto pxi = al_if(al_is_null(px), [&]() { return nullptr; }, [&]() { return xa_air_blk_insts(al_vec_ref(blocks, px)); });
    if (al_equal(al_get(uses, al_nth(int64_t{4}, s)), al_get(lu, al_nth(int64_t{4}, s))) &&
      (al_is_null(ji) ||
        al_truthy(xa_air_pwf_chain_noesc_insts(ji, int64_t{0}, xa_air_v_ninsts(ji), uses, lu))) &&
      al_truthy(xa_air_pwf_chain_noesc_insts(hi, int64_t{0}, al_fx_sub(hn, k), uses, lu)) &&
      al_truthy(xa_air_pwf_chain_noesc_insts(pi, int64_t{0}, xa_air_v_ninsts(pi), uses, lu)) &&
      (al_is_null(pxi) ||
        al_truthy(xa_air_pwf_chain_noesc_insts(pxi, int64_t{0}, xa_air_v_ninsts(pxi), uses, lu)))) {
      return xa_air_pwf_chain_noesc_p(al_tail(steps), blocks, uses, lu);
    } else {
      return nullptr;
    }
  }
}

/// Clone `insts[i..n)` with fresh `pfc_*` destinations, operand map `sub`, and rewritten `len-of` facts, returning `(rev-acc sub fl)`.
// local
[[nodiscard]] AlVal xa_air_pwf_clone_insts(auto insts, auto i, auto n, auto sub, auto fl, auto acc) {
  if (i >= n) {
    return al_list(acc, sub, fl);
  } else {
    const auto ins = xa_air_v_inst_at(insts, i);
    const auto ds = xa_air_inst_dsts(ins);
    const auto nargs = xa_air_opt_subst_ops(xa_air_inst_args(ins), sub, nullptr);
    const auto fs = xa_air_inst_facts(ins);
    const auto nfs = al_if((al_is_pair(fs) && al_truthy(xa_air_opt_subst_facts_need_p(fs, sub))), [&]() { return xa_air_opt_subst_facts(fs, sub, nullptr); }, [&]() { return fs; });
    if (al_is_null(ds)) {
      return xa_air_pwf_clone_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        sub,
        fl,
        al_cons(xa_air_mk_inst(
          nullptr,
          xa_air_inst_op(ins),
          nargs,
          nfs,
          xa_air_inst_src(ins),
          xa_air_inst_attrs(ins)
        ), acc)
      );
    } else {
      const auto d0 = al_head(ds);
      const auto old = xa_air_v_dst_name(d0);
      const auto fr = xa_air_pwf_fresh("pfc_", fl);
      const auto nw = al_head(fr);
      const auto ni = xa_air_mk_inst(
        al_list(al_list(nw, xa_air_v_param_type(d0))),
        xa_air_inst_op(ins),
        nargs,
        nfs,
        xa_air_inst_src(ins),
        xa_air_inst_attrs(ins)
      );
      return xa_air_pwf_clone_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        al_put(sub, old, al_list(al_sym("var"), nw)),
        al_tail(fr),
        al_cons(ni, acc)
      );
    }
  }
}

/// Append cloned `J_prev`/`H_i`/`P_i`/`P_extra` instructions of `steps` onto `acc` (reversed), mapping `v_i -> v0`.
// local
[[nodiscard]] AlVal xa_air_pwf_fuse_steps(auto steps, auto blocks, auto uses, auto v0, auto sub, auto fl, auto acc, auto last_j) {
  if (al_is_null(steps)) {
    return al_list(acc, fl, last_j);
  } else {
    const auto st = al_head(steps);
    const auto s = al_nth(int64_t{0}, st);
    const auto jp = al_nth(int64_t{1}, st);
    const auto px = al_nth(int64_t{3}, st);
    const auto h = al_nth(int64_t{0}, s);
    const auto sub0 = al_put(sub, al_nth(int64_t{4}, s), al_list(al_sym("var"), v0));
    const auto r0 = [&]() -> AlVal {
      if (jp == h) {
        return al_list(acc, sub0, fl);
      } else {
        const auto ji = xa_air_blk_insts(al_vec_ref(blocks, jp));
        return xa_air_pwf_clone_insts(ji, int64_t{0}, xa_air_v_ninsts(ji), sub0, fl, acc);
      }
    }();
    const auto hb = al_vec_ref(blocks, h);
    const auto hi = xa_air_blk_insts(hb);
    const auto hn = xa_air_v_ninsts(hi);
    const auto k = xa_air_pwf_sb_tail(
      hi,
      xa_air_pwf_var(al_head(xa_air_term_args(xa_air_blk_term(hb)))),
      uses
    );
    const auto r1 = xa_air_pwf_clone_insts(
      hi,
      int64_t{0},
      al_fx_sub(hn, k),
      al_nth(int64_t{1}, r0),
      al_nth(int64_t{2}, r0),
      al_nth(int64_t{0}, r0)
    );
    const auto pi = xa_air_blk_insts(al_vec_ref(blocks, al_nth(int64_t{2}, s)));
    const auto r2 = xa_air_pwf_clone_insts(
      pi,
      int64_t{0},
      xa_air_v_ninsts(pi),
      al_nth(int64_t{1}, r1),
      al_nth(int64_t{2}, r1),
      al_nth(int64_t{0}, r1)
    );
    const auto r3 = [&]() -> AlVal {
      if (al_is_null(px)) {
        return r2;
      } else {
        const auto pxi = xa_air_blk_insts(al_vec_ref(blocks, px));
        return xa_air_pwf_clone_insts(
          pxi,
          int64_t{0},
          xa_air_v_ninsts(pxi),
          al_nth(int64_t{1}, r2),
          al_nth(int64_t{2}, r2),
          al_nth(int64_t{0}, r2)
        );
      }
    }();
    return xa_air_pwf_fuse_steps(
      al_tail(steps),
      blocks,
      uses,
      v0,
      al_nth(int64_t{1}, r3),
      al_nth(int64_t{2}, r3),
      al_nth(int64_t{0}, r3),
      al_nth(int64_t{2}, st)
    );
  }
}

/// Fuse straight-line chains (`>= 2` sites) in `sites` into single check-free fast-path blocks (`(hmap . fl)`).
// local
[[nodiscard]] AlVal xa_air_pwf_fuse_loop(auto sites, auto blocks, auto blkidx, auto preds, auto irr, auto uses, auto nm, auto pm, auto hmap, auto fl) {
  if (al_is_null(sites)) {
    return al_cons(hmap, fl);
  } else {
    const auto s = al_head(sites);
    const auto h = al_nth(int64_t{0}, s);
    if (al_has(pm, h) || (!(al_has(nm, h)))) {
      return xa_air_pwf_fuse_loop(al_tail(sites), blocks, blkidx, preds, irr, uses, nm, pm, hmap, fl);
    } else {
      const auto steps = xa_air_pwf_chain_walk(s, nm, al_put(AlMap{}, h, true), nullptr);
      if (al_is_null(steps)) {
        return xa_air_pwf_fuse_loop(al_tail(sites), blocks, blkidx, preds, irr, uses, nm, pm, hmap, fl);
      } else {
        const auto cbs = xa_air_pwf_chain_blks(steps, nullptr);
        const auto lu = xa_air_pwf_local_uses(blocks, cbs, AlMap{});
        const auto jn1 = xa_air_pwf_site_join(s, blocks, blkidx, preds, irr, true);
        if (al_is_null(jn1) || (!(al_truthy(xa_air_pwf_chain_noesc_p(steps, blocks, uses, lu))))) {
          return xa_air_pwf_fuse_loop(al_tail(sites), blocks, blkidx, preds, irr, uses, nm, pm, hmap, fl);
        } else {
          const auto p1 = al_if(al_is_null(al_nth(int64_t{2}, jn1)), [&]() { return al_nth(int64_t{2}, s); }, [&]() { return al_nth(int64_t{2}, jn1); });
          const auto pb1 = al_vec_ref(blocks, p1);
          const auto pi1 = xa_air_blk_insts(pb1);
          const auto v0 = al_nth(int64_t{4}, s);
          const auto init_acc = xa_air_opt_licm_vec_to_list(pi1, al_fx_sub(xa_air_v_ninsts(pi1), int64_t{1}), nullptr);
          const auto fr = xa_air_pwf_fuse_steps(
            steps,
            blocks,
            uses,
            v0,
            AlMap{},
            fl,
            al_reverse(init_acc),
            int64_t{-1}
          );
          const auto jk = al_nth(int64_t{2}, fr);
          const auto nterm = xa_air_mk_term(
            "jump",
            al_list(
              al_list(
                al_sym("blk-ref"),
                xa_air_blk_name(al_vec_ref(blocks, jk)),
                al_list(al_list(al_sym("var"), v0))
              )
            ),
            xa_air_term_src(xa_air_blk_term(pb1)),
            nullptr
          );
          const auto np1 = xa_air_mk_blk(
            p1,
            xa_air_blk_name(pb1),
            xa_air_blk_params(pb1),
            xa_air_list_to_vec(al_reverse(al_nth(int64_t{0}, fr))),
            nterm,
            xa_air_blk_attrs(pb1)
          );
          const auto hm1 = al_put(xa_air_pwf_cold_ids(cbs, blocks, hmap), p1, np1);
          return xa_air_pwf_fuse_loop(
            al_tail(sites),
            blocks,
            blkidx,
            preds,
            irr,
            uses,
            nm,
            pm,
            hm1,
            al_nth(int64_t{1}, fr)
          );
        }
      }
    }
  }
}

/// Fuse straight-line chains of `>= 2` inline FBIP updates on one container into a single check-free fast block
/// (slow path falls through the untouched original chain, marked `"pwf-cold"`). Returns `fn` unchanged if none match.
[[nodiscard]] AlVal xa_air_pwf_fuse_chains(auto fn, auto blocks, auto nb, auto blkidx, auto preds, auto irr, auto uses, auto sites) {
  const auto hsite = xa_obj_x64_sym_map(sites, AlMap{});
  const auto ep = xa_air_pwf_chain_edges(sites, blocks, blkidx, preds, irr, uses, hsite, AlMap{}, AlMap{});
  if (al_len(al_head(ep)) == int64_t{0}) {
    return fn;
  } else {
    const auto fr = xa_air_pwf_fuse_loop(
      sites,
      blocks,
      blkidx,
      preds,
      irr,
      uses,
      al_head(ep),
      al_tail(ep),
      AlMap{},
      al_list(int64_t{0}, nullptr, xa_air_fn_valtbl(fn), blkidx, AlMap{})
    );
    if (al_len(al_head(fr)) == int64_t{0}) {
      return fn;
    } else {
      return xa_air_opt_l_cfg_dce(
        xa_air_opt_rebuild_fn(
          fn,
          xa_air_pwf_assemble(blocks, int64_t{0}, nb, al_head(fr), nullptr, nullptr)
        )
      );
    }
  }
}

/// Number of instructions with opcode `op` in insts[i..n).
[[nodiscard]] AlVal xa_air_opt_loop_st_nop_insts(auto insts, int64_t i, int64_t n, auto op, int64_t acc) {
  if (i >= n) {
    return acc;
  } else if (al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(al_vec_ref(insts, i))), op)) {
    return xa_air_opt_loop_st_nop_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      op,
      al_fx_add(acc, int64_t{1})
    );
  } else {
    return xa_air_opt_loop_st_nop_insts(insts, al_fx_add(i, int64_t{1}), n, op, acc);
  }
}

/// Number of instructions with opcode `op` (a string) or blocks with attribute `op` (a symbol) in blocks b..nb-1.
[[nodiscard]] AlVal xa_air_opt_loop_st_count(auto blocks, int64_t b, int64_t nb, auto op, int64_t acc) {
  if (b >= nb) {
    return acc;
  } else {
    return xa_air_opt_loop_st_count(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      op,
      xa_air_opt_loop_st_blk_count(al_vec_ref(blocks, b), op, acc)
    );
  }
}

/// Adds one block's share of xa-air-opt-loop-st-count to a count.
[[nodiscard]] AlVal xa_air_opt_loop_st_blk_count(auto blk, auto op, int64_t acc) {
  if (al_is_str(op)) {
    return xa_air_opt_loop_st_nop_insts(
      xa_air_blk_insts(blk),
      int64_t{0},
      al_len(xa_air_blk_insts(blk)),
      op,
      acc
    );
  } else if (al_truthy(xa_air_opt_licm_tag_p(xa_air_blk_attrs(blk), al_str(op)))) {
    return al_fx_add(acc, int64_t{1});
  } else {
    return acc;
  }
}

/// Count of `op` (see xa-air-opt-loop-st-count) in function `fname` of module `m`, or -1 when it is missing.
[[nodiscard]] AlVal xa_air_opt_loop_st_n(auto m, auto fname, auto op) {
  const auto fn = xa_air_opt_licm_st_find_fn(m, fname);
  if (al_is_null(fn)) {
    return int64_t{-1};
  } else {
    return xa_air_opt_loop_st_count(
      xa_air_fn_blocks(fn),
      int64_t{0},
      al_len(xa_air_fn_blocks(fn)),
      op,
      int64_t{0}
    );
  }
}

/// Build local `vname -> ins` map over instructions `insts[i..n)` of one block.
// local
[[nodiscard]] AlVal xa_air_opt_licm_blk_dmap(auto insts, int64_t i, int64_t n, auto m) {
  if (i >= n) {
    return m;
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto dsts = xa_air_inst_dsts(ins);
    return xa_air_opt_licm_blk_dmap(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      al_if((al_is_pair(dsts) && al_is_null(al_tail(dsts))), [&]() { return al_put(m, al_nth(int64_t{0}, al_head(dsts)), ins); }, [&]() { return m; })
    );
  }
}

/// Worklist walk over `l.and` / `l.zext` / `l.ne 0` conjunction terms in `dmap`, returning `(ge0 . ltm)`.
// local
[[nodiscard]] AlVal xa_air_opt_licm_conj_facts(auto wl, auto dmap, auto ge0, auto ltm, int64_t steps) {
  if (al_is_null(wl) || (steps <= int64_t{0})) {
    return al_cons(ge0, ltm);
  } else {
    const auto vn = al_head(wl);
    const auto rest = al_tail(wl);
    if (!(al_has(dmap, vn))) {
      return xa_air_opt_licm_conj_facts(rest, dmap, ge0, ltm, al_fx_sub(steps, int64_t{1}));
    } else {
      const auto ins = al_get(dmap, vn);
      const auto op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
      const auto as = xa_air_inst_args(ins);
      if (al_equal(op, "l.ne") &&
        (xa_list_len(as) == int64_t{2}) &&
        al_truthy(xa_air_opt_licm_var_p(al_nth(int64_t{0}, as))) &&
        al_equal(xa_air_opt_loop_imm(al_nth(int64_t{1}, as)), int64_t{0})) {
        return xa_air_opt_licm_conj_facts(
          al_cons(al_nth(int64_t{1}, al_nth(int64_t{0}, as)), rest),
          dmap,
          ge0,
          ltm,
          al_fx_sub(steps, int64_t{1})
        );
      } else if (al_equal(op, "l.zext") &&
        (xa_list_len(as) == int64_t{2}) &&
        al_truthy(xa_air_opt_licm_var_p(al_nth(int64_t{1}, as)))) {
        return xa_air_opt_licm_conj_facts(
          al_cons(al_nth(int64_t{1}, al_nth(int64_t{1}, as)), rest),
          dmap,
          ge0,
          ltm,
          al_fx_sub(steps, int64_t{1})
        );
      } else if (al_equal(op, "l.and") &&
        (xa_list_len(as) == int64_t{2}) &&
        al_truthy(xa_air_opt_licm_var_p(al_nth(int64_t{0}, as))) &&
        al_truthy(xa_air_opt_licm_var_p(al_nth(int64_t{1}, as)))) {
        return xa_air_opt_licm_conj_facts(
          al_cons(al_nth(int64_t{1}, al_nth(int64_t{0}, as)), al_cons(al_nth(int64_t{1}, al_nth(int64_t{1}, as)), rest)),
          dmap,
          ge0,
          ltm,
          al_fx_sub(steps, int64_t{1})
        );
      } else if (al_equal(op, "l.ge") &&
        (xa_list_len(as) == int64_t{2}) &&
        al_truthy(xa_air_opt_licm_var_p(al_nth(int64_t{0}, as))) &&
        al_truthy([&]() -> AlVal {
          const auto k = xa_air_opt_loop_imm(al_nth(int64_t{1}, as));
          return (al_is_int(k) && (k >= int64_t{0}));
        }())) {
        return xa_air_opt_licm_conj_facts(
          rest,
          dmap,
          al_put(ge0, al_nth(int64_t{1}, al_nth(int64_t{0}, as)), true),
          ltm,
          al_fx_sub(steps, int64_t{1})
        );
      } else if (al_equal(op, "l.lt") &&
        (xa_list_len(as) == int64_t{2}) &&
        al_truthy(xa_air_opt_licm_var_p(al_nth(int64_t{0}, as))) &&
        al_truthy([&]() -> AlVal {
          const auto k = xa_air_opt_loop_imm(al_nth(int64_t{1}, as));
          return (al_is_int(k) && (k > int64_t{0}));
        }())) {
        const auto v = al_nth(int64_t{1}, al_nth(int64_t{0}, as));
        const auto k = xa_air_opt_loop_imm(al_nth(int64_t{1}, as));
        const auto old = al_get(ltm, v);
        return xa_air_opt_licm_conj_facts(
          rest,
          dmap,
          ge0,
          al_put(ltm, v, al_if((al_is_int(old) && (old < k)), [&]() { return old; }, [&]() { return k; })),
          al_fx_sub(steps, int64_t{1})
        );
      } else if (al_equal(op, "l.ult") &&
        (xa_list_len(as) == int64_t{2}) &&
        al_truthy(xa_air_opt_licm_var_p(al_nth(int64_t{0}, as))) &&
        al_truthy([&]() -> AlVal {
          const auto k = xa_air_opt_loop_imm(al_nth(int64_t{1}, as));
          return (al_is_int(k) && (k > int64_t{0}));
        }())) {
        const auto v = al_nth(int64_t{1}, al_nth(int64_t{0}, as));
        const auto k = xa_air_opt_loop_imm(al_nth(int64_t{1}, as));
        const auto old = al_get(ltm, v);
        return xa_air_opt_licm_conj_facts(
          rest,
          dmap,
          al_put(ge0, v, true),
          al_put(ltm, v, al_if((al_is_int(old) && (old < k)), [&]() { return old; }, [&]() { return k; })),
          al_fx_sub(steps, int64_t{1})
        );
      } else {
        return xa_air_opt_licm_conj_facts(rest, dmap, ge0, ltm, al_fx_sub(steps, int64_t{1}));
      }
    }
  }
}

/// Intersect `ge0` and `ltm` into `v -> K` (strictly proven `0 <= v < K`).
// local
[[nodiscard]] AlVal xa_air_opt_licm_ib_join(auto ks, auto ge0, auto ltm, auto acc) {
  if (al_is_null(ks)) {
    return acc;
  } else {
    const auto v = al_head(ks);
    return xa_air_opt_licm_ib_join(
      al_tail(ks),
      ge0,
      ltm,
      al_if(al_has(ge0, v), [&]() { return al_put(acc, v, al_get(ltm, v)); }, [&]() { return acc; })
    );
  }
}

/// Extract `idx-vname -> K` (`0 <= idx < K`) proven on the sole true-arm predecessor edge entering non-entry `pre`.
// local
[[nodiscard]] AlVal xa_air_opt_licm_cstr_ib_pre(auto pre, auto preds_m, auto blocks, auto bm) {
  if (!(al_is_int(pre) && (pre > int64_t{0}))) {
    return nullptr;
  } else {
    const auto ps = al_get(preds_m, pre);
    if (!(al_is_pair(ps) && al_is_null(al_tail(ps)))) {
      return nullptr;
    } else {
      const auto dp = al_head(ps);
      const auto pre_nm = xa_air_blk_name(al_vec_ref(blocks, pre));
      const auto dblk = al_vec_ref(blocks, dp);
      const auto term = xa_air_blk_term(dblk);
      const auto targs = al_if(al_is_null(term), [&]() { return nullptr; }, [&]() { return xa_air_term_args(term); });
      if (!((!(dp == pre)) &&
        (!al_is_null(term)) &&
        al_equal(xa_air_opt_licm_opstr(xa_air_term_op(term)), "br") &&
        (xa_list_len(targs) == int64_t{3}) &&
        al_truthy(xa_air_opt_licm_var_p(al_nth(int64_t{0}, targs))) &&
        al_equal(al_nth(int64_t{1}, al_nth(int64_t{1}, targs)), pre_nm) &&
        (!(al_equal(al_nth(int64_t{1}, al_nth(int64_t{2}, targs)), pre_nm))))) {
        return nullptr;
      } else {
        const auto dins = al_get(bm, dp);
        const auto dmap = xa_air_opt_licm_blk_dmap(dins, int64_t{0}, al_len(dins), AlMap{});
        const auto gl = xa_air_opt_licm_conj_facts(
          al_list(al_nth(int64_t{1}, al_nth(int64_t{0}, targs))),
          dmap,
          AlMap{},
          AlMap{},
          int64_t{64}
        );
        const auto ib = xa_air_opt_licm_ib_join(al_map_keys(al_tail(gl)), al_head(gl), al_tail(gl), AlMap{});
        if (al_len(ib) == int64_t{0}) {
          return nullptr;
        } else {
          return ib;
        }
      }
    }
  }
}

/// Collect immutable constant string `(attr slen K)` definitions in `insts[i..n)` into `s-vname -> K`.
// local
[[nodiscard]] AlVal xa_air_opt_licm_cstr_slens_insts(auto insts, int64_t i, int64_t n, auto m) {
  if (i >= n) {
    return m;
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto sl = al_if(al_truthy(xa_air_opt_licm_dconst_p(ins)), [&]() { return xa_air_opt_kb_attr_int(xa_air_inst_attrs(ins), "slen"); }, [&]() { return nullptr; });
    return xa_air_opt_licm_cstr_slens_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      al_if((al_is_int(sl) && (sl > int64_t{0})), [&]() { return al_put(m, al_nth(int64_t{0}, al_head(xa_air_inst_dsts(ins))), sl); }, [&]() { return m; })
    );
  }
}

/// Collect immutable constant string lengths across loop blocks `bids`.
// local
[[nodiscard]] AlVal xa_air_opt_licm_cstr_slens_blks(auto bids, auto bm, auto m) {
  if (al_is_null(bids)) {
    return m;
  } else {
    const auto insts = al_get(bm, al_head(bids));
    return xa_air_opt_licm_cstr_slens_blks(
      al_tail(bids),
      bm,
      xa_air_opt_licm_cstr_slens_insts(insts, int64_t{0}, al_len(insts), m)
    );
  }
}

/// Build `(cons ib-m slen-m)` when `pre` has proven constant-bound index guards and loop uses immutable const strings.
[[nodiscard]] AlVal xa_air_opt_licm_cstr_ctx(auto pre, auto bids, auto preds_m, auto blocks, auto bm) {
  const auto ib = xa_air_opt_licm_cstr_ib_pre(pre, preds_m, blocks, bm);
  if (al_is_null(ib)) {
    return nullptr;
  } else {
    const auto sl0 = xa_air_opt_licm_cstr_slens_blks(bids, bm, AlMap{});
    const auto sl1 = al_if(al_is_int(pre), [&]() { return xa_air_opt_licm_cstr_slens_blks(al_list(pre), bm, sl0); }, [&]() { return sl0; });
    if (al_len(sl1) == int64_t{0}) {
      return nullptr;
    } else {
      return al_cons(ib, sl1);
    }
  }
}

/// True when `(l.loadx (type i8) s idx (i 1) (i 14))` reads an immutable constant string at a preheader-proven in-bounds index.
[[nodiscard]] AlVal xa_air_opt_licm_cstr_loadx_ok_p(auto args, auto cx) {
  const auto ccx = al_at_c<12>(cx);
  if (al_is_null(ccx) || (!(xa_list_len(args) == int64_t{5}))) {
    return nullptr;
  } else {
    const auto ty = al_nth(int64_t{0}, args);
    const auto s = al_nth(int64_t{1}, args);
    const auto ix = al_nth(int64_t{2}, args);
    const auto sc = al_nth(int64_t{3}, args);
    const auto off = al_nth(int64_t{4}, args);
    if (!(al_is_pair(ty) &&
      al_eq(al_head(ty), al_sym("imm-type")) &&
      al_equal(al_nth(int64_t{1}, ty), "i8") &&
      al_truthy(xa_air_opt_licm_var_p(s)) &&
      al_truthy(xa_air_opt_licm_var_p(ix)) &&
      al_equal(xa_air_opt_loop_imm(sc), int64_t{1}) &&
      al_equal(xa_air_opt_loop_imm(off), int64_t{14}))) {
      return nullptr;
    } else {
      const auto slen = al_get(al_tail(ccx), xa_air_opt_licm_resolve(al_nth(int64_t{1}, s), al_at_c<8>(cx), int64_t{0}));
      const auto k = al_get(al_head(ccx), xa_air_opt_licm_resolve(al_nth(int64_t{1}, ix), al_at_c<8>(cx), int64_t{0}));
      return (al_is_int(slen) && al_is_int(k) && (k > int64_t{0}) && (k <= slen));
    }
  }
}

/// True when `v` has a `(kind strbuf)` fact in `valtbl`.
// local
[[nodiscard]] AlVal xa_air_sbb_strbuf_p(auto v, auto valtbl) {
  return xa_air_sbb_has_kind_p(xa_air_v_val_facts(v, valtbl), "strbuf");
}

[[nodiscard]] AlVal xa_air_sbb_has_kind_p(auto fs, auto k) {
  if (al_is_null(fs)) {
    return nullptr;
  } else if (al_is_pair(al_head(fs)) &&
    al_equal(al_str(al_head(al_head(fs))), "kind") &&
    al_is_pair(al_tail(al_head(fs))) &&
    al_equal(al_str(al_nth(int64_t{1}, al_head(fs))), k)) {
    return true;
  } else {
    return xa_air_sbb_has_kind_p(al_tail(fs), k);
  }
}

/// Parse cap-check block `cblk`: `(l.load i64 sb 3)`, `(l.load i64 sb 11)`, `(l.add ln A)`, `(l.ule nx cp)`, `(br ok F G)`.
/// Returns `(vec c-id sb ln cp A f-id g-nm nx ok)` or nil.
// local
[[nodiscard]] AlVal xa_air_sbb_match_cap(auto cblk, auto blkidx, auto valtbl, auto need_sb_p) {
  const auto insts = xa_air_blk_insts(cblk);
  const auto tm = xa_air_blk_term(cblk);
  if ((!(al_len(insts) == int64_t{4})) ||
    al_is_null(tm) ||
    (!(al_equal(al_str(xa_air_term_op(tm)), "br")))) {
    return nullptr;
  } else {
    const auto i0 = al_at_c<0>(insts);
    const auto i1 = al_at_c<1>(insts);
    const auto i2 = al_at_c<2>(insts);
    const auto i3 = al_at_c<3>(insts);
    const auto a0 = xa_air_inst_args(i0);
    const auto a1 = xa_air_inst_args(i1);
    const auto a2 = xa_air_inst_args(i2);
    const auto a3 = xa_air_inst_args(i3);
    const auto d0 = xa_air_inst_dsts(i0);
    const auto d1 = xa_air_inst_dsts(i1);
    const auto d2 = xa_air_inst_dsts(i2);
    const auto d3 = xa_air_inst_dsts(i3);
    const auto tas = xa_air_term_args(tm);
    if (!(al_equal(al_str(xa_air_inst_op(i0)), "l.load") &&
      al_equal(al_str(xa_air_inst_op(i1)), "l.load") &&
      al_equal(al_str(xa_air_inst_op(i2)), "l.add") &&
      al_equal(al_str(xa_air_inst_op(i3)), "l.ule") &&
      al_is_pair(d0) &&
      al_is_pair(d1) &&
      al_is_pair(d2) &&
      al_is_pair(d3) &&
      (xa_list_len(a0) == int64_t{3}) &&
      (xa_list_len(a1) == int64_t{3}) &&
      (xa_list_len(a2) == int64_t{2}) &&
      (xa_list_len(a3) == int64_t{2}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a0)), al_sym("imm-type")) &&
      al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, a0))), "i64") &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a1)), al_sym("imm-type")) &&
      al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, a1))), "i64") &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a0)), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, a0)), al_sym("imm-i")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, a0)), int64_t{3}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a1)), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, a1)), al_sym("imm-i")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, a1)), int64_t{11}) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a0)), xa_air_v_op_arg1(al_nth(int64_t{1}, a1))) &&
      ((!al_truthy(need_sb_p)) ||
        al_truthy(xa_air_sbb_strbuf_p(xa_air_v_op_arg1(al_nth(int64_t{1}, a0)), valtbl))) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a2)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a2)), xa_air_v_dst_name(al_head(d0))) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a2)), al_sym("imm-i")) &&
      al_is_int(xa_air_v_op_arg1(al_nth(int64_t{1}, a2))) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a3)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a3)), xa_air_v_dst_name(al_head(d2))) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a3)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a3)), xa_air_v_dst_name(al_head(d1))) &&
      (xa_list_len(tas) == int64_t{3}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, tas)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, tas)), xa_air_v_dst_name(al_head(d3))) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, tas)), al_sym("blk-ref")) &&
      al_is_null(xa_air_v_op_arg2(al_nth(int64_t{1}, tas))) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, tas)), al_sym("blk-ref")) &&
      al_is_null(xa_air_v_op_arg2(al_nth(int64_t{2}, tas))))) {
      return nullptr;
    } else {
      const auto fid = al_get(blkidx, xa_air_v_op_arg1(al_nth(int64_t{1}, tas)));
      const auto a = xa_air_v_op_arg1(al_nth(int64_t{1}, a2));
      if ((!al_is_null(fid)) && (a >= int64_t{1}) && (a <= int64_t{8})) {
        return std::vector<AlVal>{
          xa_air_blk_id(cblk),
          xa_air_v_op_arg1(al_nth(int64_t{1}, a0)),
          xa_air_v_dst_name(al_head(d0)),
          xa_air_v_dst_name(al_head(d1)),
          a,
          fid,
          xa_air_v_op_arg1(al_nth(int64_t{2}, tas)),
          xa_air_v_dst_name(al_head(d2)),
          xa_air_v_dst_name(al_head(d3)),
        };
      } else {
        return nullptr;
      }
    }
  }
}

/// True when `v` has an immutable `(kind string)` fact in `valtbl` (cannot alias any mutable `!strbuf`).
// local
[[nodiscard]] AlVal xa_air_sbb_imm_str_p(auto v, auto valtbl) {
  return xa_air_opt_licm_str_kind_p(xa_air_v_val_facts(v, valtbl));
}

/// Parse fast-store block `fblk` matching `cap`: pure prep insts (never reading `sb`, `cap`'s defs `{ln, cp, nx, ok}`,
/// or `extra-forb`) + `(l.storex T sb ln 1 19 val)` + `ln1 = (l.add ln W)` + `(l.store i64 sb 3 ln1)` + `(jump J sb [(i 1)])`.
// local
[[nodiscard]] AlVal xa_air_sbb_match_fast(auto fblk, auto cap, auto blkidx, auto valtbl, auto extra_forb) {
  const auto sb = al_at_c<1>(cap);
  const auto ln = al_at_c<2>(cap);
  const auto f0 = al_if(al_is_null(extra_forb), [&]() { return AlMap{}; }, [&]() { return extra_forb; });
  const auto forb = al_put(al_put(al_put(al_put(al_put(f0, sb, true), ln, true), al_at_c<3>(cap), true), al_at_c<7>(cap), true), al_at_c<8>(cap), true);
  const auto insts = xa_air_blk_insts(fblk);
  const auto n = al_len(insts);
  const auto tm = xa_air_blk_term(fblk);
  if ((n < int64_t{3}) || al_is_null(tm) || (!(al_equal(al_str(xa_air_term_op(tm)), "jump")))) {
    return nullptr;
  } else {
    const auto sx = al_vec_ref(insts, al_fx_sub(n, int64_t{3}));
    const auto ad = al_vec_ref(insts, al_fx_sub(n, int64_t{2}));
    const auto st = al_vec_ref(insts, al_fx_sub(n, int64_t{1}));
    const auto sxa = xa_air_inst_args(sx);
    const auto ada = xa_air_inst_args(ad);
    const auto sta = xa_air_inst_args(st);
    const auto add = xa_air_inst_dsts(ad);
    const auto tas = xa_air_term_args(tm);
    const auto jref = [&]() -> AlVal {
      if (al_is_pair(tas) &&
        al_is_null(al_tail(tas)) &&
        al_eq(xa_air_v_op_tag(al_head(tas)), al_sym("blk-ref"))) {
        return al_head(tas);
      } else {
        return nullptr;
      }
    }();
    const auto jargs = al_if(al_is_null(jref), [&]() { return nullptr; }, [&]() { return xa_air_v_op_arg2(jref); });
    const auto jn = xa_list_len(jargs);
    if (!(al_equal(al_str(xa_air_inst_op(sx)), "l.storex") &&
      (xa_list_len(sxa) == int64_t{6}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, sxa)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, sxa)), sb) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, sxa)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, sxa)), ln) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{3}, sxa)), al_sym("imm-i")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{3}, sxa)), int64_t{1}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{4}, sxa)), al_sym("imm-i")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{4}, sxa)), int64_t{19}) &&
      al_truthy(xa_air_r2u_no_esc_bargs(al_list(al_nth(int64_t{5}, sxa)), forb)) &&
      al_equal(al_str(xa_air_inst_op(ad)), "l.add") &&
      al_is_pair(add) &&
      (xa_list_len(ada) == int64_t{2}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, ada)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, ada)), ln) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, ada)), al_sym("imm-i")) &&
      al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(int64_t{1}, ada)))) &&
      al_equal(al_str(xa_air_inst_op(st)), "l.store") &&
      (xa_list_len(sta) == int64_t{4}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, sta)), al_sym("imm-type")) &&
      al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, sta))), "i64") &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, sta)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, sta)), sb) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, sta)), al_sym("imm-i")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, sta)), int64_t{3}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{3}, sta)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{3}, sta)), xa_air_v_dst_name(al_head(add))) &&
      (!al_is_null(jref)) &&
      ((jn == int64_t{1}) || (jn == int64_t{2})) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, jargs)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, jargs)), sb) &&
      ((jn == int64_t{1}) ||
        (al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, jargs)), al_sym("imm-i")) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, jargs)), int64_t{1}))) &&
      al_truthy(xa_air_sbb_pure_slice_p(insts, int64_t{0}, al_fx_sub(n, int64_t{3}), forb, valtbl)))) {
      return nullptr;
    } else {
      const auto jid = al_get(blkidx, xa_air_v_op_arg1(jref));
      const auto w = xa_air_v_op_arg1(al_nth(int64_t{1}, ada));
      if ((!al_is_null(jid)) && (w >= int64_t{1}) && (w <= int64_t{8})) {
        return std::vector<AlVal>{
          al_reverse(xa_air_opt_gvn_prefix(insts, int64_t{0}, al_fx_sub(n, int64_t{3}), nullptr)),
          sx,
          w,
          jid,
          (jn == int64_t{2}),
          tm,
          xa_air_v_dst_name(al_head(add)),
        };
      } else {
        return nullptr;
      }
    }
  }
}

/// True when every instruction in `insts[i..n)` is pure (or an `l.loadx` on an immutable `(kind string)` container
/// that can never alias a mutable `!strbuf`) and never references any variable in `forbid`.
// local
[[nodiscard]] AlVal xa_air_sbb_pure_slice_p(std::vector<AlVal> insts, int64_t i, int64_t n, auto forbid, auto valtbl) {
  if (i >= n) {
    return true;
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto as = xa_air_inst_args(ins);
    const auto ok_op = [&]() -> AlVal {
      if (al_equal(op, "l.add") ||
        al_equal(op, "l.sub") ||
        al_equal(op, "l.mul") ||
        al_equal(op, "l.and") ||
        al_equal(op, "l.or") ||
        al_equal(op, "l.xor") ||
        al_equal(op, "l.shl") ||
        al_equal(op, "l.shr") ||
        al_equal(op, "l.sar") ||
        al_equal(op, "l.zext") ||
        al_equal(op, "l.sext") ||
        al_equal(op, "l.trunc") ||
        al_equal(op, "l.bswap") ||
        al_equal(op, "l.val.bits") ||
        al_equal(op, "l.fix.word") ||
        al_equal(op, "h.const")) {
        return true;
      } else if (al_equal(op, "l.loadx") &&
        al_is_pair(as) &&
        al_is_pair(al_tail(as)) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("var")) &&
        (!(al_truthy(xa_air_opt_licm_tag_p(xa_air_inst_attrs(ins), "volatile")))) &&
        al_truthy(xa_air_sbb_imm_str_p(xa_air_v_op_arg1(al_nth(int64_t{1}, as)), valtbl))) {
        return true;
      } else {
        return nullptr;
      }
    }();
    if (al_truthy(ok_op) && al_truthy(xa_air_r2u_no_esc_bargs(as, forbid))) {
      return xa_air_sbb_pure_slice_p(insts, al_fx_add(i, int64_t{1}), n, forbid, valtbl);
    } else {
      return nullptr;
    }
  }
}

/// Check if join block `jblk` (entered with `(sb [1])`) runs only pure / immutable-string work and ends by branching/jumping
/// to the next cap-check block `c2-id` on `sb-p`. Returns `(list j-id sb-p body-insts c2-id pwf-eq-or-nil)` or nil.
// local
[[nodiscard]] AlVal xa_air_sbb_match_join(auto jblk, auto pwf_p, auto blkidx, auto valtbl, auto extra_forb) {
  const auto ps = xa_air_blk_params(jblk);
  const auto insts = xa_air_blk_insts(jblk);
  const auto n = al_len(insts);
  const auto tm = xa_air_blk_term(jblk);
  if (al_is_null(tm) || (!(xa_list_len(ps) == (al_truthy(pwf_p) ? int64_t{2} : int64_t{1})))) {
    return nullptr;
  } else {
    const auto sb_p = xa_air_v_dst_name(al_nth(int64_t{0}, ps));
    const auto pwf_nm = al_if(al_truthy(pwf_p), [&]() { return xa_air_v_dst_name(al_nth(int64_t{1}, ps)); }, [&]() { return nullptr; });
    const auto f0 = al_if(al_is_null(extra_forb), [&]() { return AlMap{}; }, [&]() { return extra_forb; });
    const auto forb = al_if(al_is_null(pwf_nm), [&]() { return al_put(f0, sb_p, true); }, [&]() { return al_put(al_put(f0, sb_p, true), pwf_nm, true); });
    const auto top = al_str(xa_air_term_op(tm));
    const auto tas = xa_air_term_args(tm);
    if (al_truthy(pwf_p) &&
      al_equal(top, "br") &&
      (n >= int64_t{1}) &&
      (xa_list_len(tas) == int64_t{3}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, tas)), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, tas)), al_sym("blk-ref")) &&
      al_is_null(xa_air_v_op_arg2(al_nth(int64_t{2}, tas)))) {
      const auto last = al_vec_ref(insts, al_fx_sub(n, int64_t{1}));
      const auto la = xa_air_inst_args(last);
      const auto ld = xa_air_inst_dsts(last);
      const auto c2id = al_get(blkidx, xa_air_v_op_arg1(al_nth(int64_t{2}, tas)));
      if ((!al_is_null(c2id)) &&
        al_equal(al_str(xa_air_inst_op(last)), "l.eq") &&
        al_is_pair(ld) &&
        al_equal(xa_air_v_dst_name(al_head(ld)), xa_air_v_op_arg1(al_nth(int64_t{0}, tas))) &&
        (xa_list_len(la) == int64_t{2}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, la)), al_sym("var")) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, la)), pwf_nm) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, la)), al_sym("imm-i")) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, la)), int64_t{0}) &&
        al_truthy(xa_air_sbb_pure_slice_p(insts, int64_t{0}, al_fx_sub(n, int64_t{1}), forb, valtbl))) {
        return al_list(
          xa_air_blk_id(jblk),
          sb_p,
          al_reverse(xa_air_opt_gvn_prefix(insts, int64_t{0}, al_fx_sub(n, int64_t{1}), nullptr)),
          c2id,
          xa_air_v_dst_name(al_head(ld)),
          pwf_nm
        );
      } else {
        return nullptr;
      }
    } else if (al_equal(top, "jump") &&
      (xa_list_len(tas) == int64_t{1}) &&
      al_eq(xa_air_v_op_tag(al_head(tas)), al_sym("blk-ref")) &&
      al_is_null(xa_air_v_op_arg2(al_head(tas))) &&
      al_truthy(xa_air_sbb_pure_slice_p(insts, int64_t{0}, n, forb, valtbl))) {
      const auto c2id = al_get(blkidx, xa_air_v_op_arg1(al_head(tas)));
      if (al_is_null(c2id)) {
        return nullptr;
      } else {
        return al_list(
          xa_air_blk_id(jblk),
          sb_p,
          al_reverse(xa_air_opt_gvn_prefix(insts, int64_t{0}, n, nullptr)),
          c2id,
          nullptr,
          pwf_nm
        );
      }
    } else {
      return nullptr;
    }
  }
}

/// Collect a chain of `strbuf-push-*!` sites starting at `c0-id`: list of `(list cap-v fast-v join-or-nil)` (max 16).
// local
[[nodiscard]] AlVal xa_air_sbb_chain(auto cid, auto exp_sb, auto blocks, auto blkidx, auto pred_cnt, auto valtbl, auto cforb, auto seen, int64_t rem, auto acc) {
  if ((rem <= int64_t{0}) || al_has(seen, cid)) {
    return al_reverse(acc);
  } else {
    const auto cap = xa_air_sbb_match_cap(al_vec_ref(blocks, cid), blkidx, valtbl, al_is_null(exp_sb));
    if (al_is_null(cap) || ((!al_is_null(exp_sb)) && (!(al_equal(al_at_c<1>(cap), exp_sb))))) {
      return al_reverse(acc);
    } else {
      const auto fid = al_at_c<5>(cap);
      const auto cf1 = al_put(al_put(al_if(al_is_null(cforb), [&]() { return AlMap{}; }, [&]() { return cforb; }), al_at_c<7>(cap), true), al_at_c<8>(cap), true);
      const auto cf2 = al_if(al_is_null(exp_sb), [&]() { return cf1; }, [&]() { return al_put(al_put(cf1, al_at_c<2>(cap), true), al_at_c<3>(cap), true); });
      const auto fst = al_if(al_equal(al_get(pred_cnt, fid), int64_t{1}), [&]() { return xa_air_sbb_match_fast(al_vec_ref(blocks, fid), cap, blkidx, valtbl, cf2); }, [&]() { return nullptr; });
      if (al_is_null(fst)) {
        return al_reverse(acc);
      } else {
        const auto jid = al_at_c<3>(fst);
        const auto cf3 = al_put(cf2, al_at_c<6>(fst), true);
        const auto jn = al_if((rem > int64_t{1}), [&]() { return xa_air_sbb_match_join(al_vec_ref(blocks, jid), al_at_c<4>(fst), blkidx, valtbl, cf3); }, [&]() { return nullptr; });
        if (al_is_null(jn)) {
          return al_reverse(al_cons(al_list(cap, fst, nullptr), acc));
        } else {
          const auto c2 = al_nth(int64_t{3}, jn);
          if (al_is_null(xa_air_sbb_match_cap(al_vec_ref(blocks, c2), blkidx, valtbl, nullptr))) {
            return al_reverse(al_cons(al_list(cap, fst, nullptr), acc));
          } else {
            return xa_air_sbb_chain(
              c2,
              al_nth(int64_t{1}, jn),
              blocks,
              blkidx,
              pred_cnt,
              valtbl,
              cf3,
              al_put(seen, cid, true),
              al_fx_sub(rem, int64_t{1}),
              al_cons(al_list(cap, fst, jn), acc)
            );
          }
        }
      }
    }
  }
}

/// Add all defs from instruction list `is` into set `m`.
// local
[[nodiscard]] AlVal xa_air_sbb_add_defs(auto is, auto m) {
  if (al_is_null(is)) {
    return m;
  } else {
    const auto ds = xa_air_inst_dsts(al_head(is));
    return xa_air_sbb_add_defs(
      al_tail(is),
      al_if(al_is_pair(ds), [&]() { return al_put(m, xa_air_v_dst_name(al_head(ds)), true); }, [&]() { return m; })
    );
  }
}

/// Collect internal block IDs (`F_j`, intermediate `J_j`, and bypassed `C_{j+1}`/`G_{j+1}`/`pwf-cold` blocks strictly
/// before `J_k`) and internal defined SSA vars of chain `ch`.
// local
[[nodiscard]] AlVal xa_air_sbb_add_cold(auto blk, auto blkidx, auto bset, int64_t depth) {
  if ((depth <= int64_t{0}) || al_is_null(blk)) {
    return bset;
  } else {
    const auto id = xa_air_blk_id(blk);
    if (al_has(bset, id)) {
      return bset;
    } else {
      const auto b1 = al_put(bset, id, true);
      const auto tm = xa_air_blk_term(blk);
      const auto op = al_if(al_is_null(tm), [&]() { return ""; }, [&]() { return al_str(xa_air_term_op(tm)); });
      const auto tas = al_if(al_is_null(tm), [&]() { return nullptr; }, [&]() { return xa_air_term_args(tm); });
      if ((al_equal(op, "jump") || al_equal(op, "br")) && al_is_pair(tas)) {
        return xa_air_sbb_add_cold_refs(tas, blkidx, b1, al_fx_sub(depth, int64_t{1}));
      } else {
        return b1;
      }
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_sbb_add_cold_refs(auto tas, auto blkidx, auto bset, int64_t depth) {
  if (al_is_null(tas)) {
    return bset;
  } else {
    const auto a = al_head(tas);
    const auto tid = al_if(al_eq(xa_air_v_op_tag(a), al_sym("blk-ref")), [&]() { return al_get(blkidx, xa_air_v_op_arg1(a)); }, [&]() { return nullptr; });
    return xa_air_sbb_add_cold_refs(
      al_tail(tas),
      blkidx,
      al_if((al_is_null(tid) || al_has(bset, tid)), [&]() { return bset; }, [&]() { return al_put(bset, tid, true); }),
      depth
    );
  }
}

// local
[[nodiscard]] AlVal xa_air_sbb_chain_sets(auto ch, auto blocks, auto blkidx, auto bset, auto dset, auto first_p) {
  if (al_is_null(ch)) {
    return al_cons(bset, dset);
  } else {
    const auto e = al_head(ch);
    const auto cap = al_nth(int64_t{0}, e);
    const auto fst = al_nth(int64_t{1}, e);
    const auto jn = al_nth(int64_t{2}, e);
    const auto b1 = al_put(bset, al_at_c<5>(cap), true);
    const auto d0 = al_put(al_put(al_put(dset, al_at_c<6>(fst), true), al_at_c<7>(cap), true), al_at_c<8>(cap), true);
    const auto d0b = al_if(al_truthy(first_p), [&]() { return d0; }, [&]() { return al_put(al_put(d0, al_at_c<2>(cap), true), al_at_c<3>(cap), true); });
    const auto d1 = xa_air_sbb_add_defs(al_at_c<0>(fst), d0b);
    if (al_is_null(jn) || al_is_null(al_tail(ch))) {
      return xa_air_sbb_chain_sets(al_tail(ch), blocks, blkidx, b1, d1, nullptr);
    } else {
      const auto jid = al_nth(int64_t{0}, jn);
      const auto jblk = al_vec_ref(blocks, jid);
      const auto jtm = xa_air_blk_term(jblk);
      const auto jtas = al_if(al_is_null(jtm), [&]() { return nullptr; }, [&]() { return xa_air_term_args(jtm); });
      const auto pwf_id = [&]() -> AlVal {
        if (al_equal(al_str(xa_air_term_op(jtm)), "br") &&
          (xa_list_len(jtas) == int64_t{3}) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, jtas)), al_sym("blk-ref"))) {
          return al_get(blkidx, xa_air_v_op_arg1(al_nth(int64_t{1}, jtas)));
        } else {
          return nullptr;
        }
      }();
      const auto c2 = al_nth(int64_t{0}, al_head(al_tail(ch)));
      const auto c2id = al_at_c<0>(c2);
      const auto g2id = al_get(blkidx, al_at_c<6>(c2));
      const auto b2 = al_put(al_put(b1, jid, true), c2id, true);
      const auto b3 = al_if(al_is_null(g2id), [&]() { return b2; }, [&]() { return al_put(b2, g2id, true); });
      const auto b4 = al_if(al_is_null(pwf_id), [&]() { return b3; }, [&]() { return xa_air_sbb_add_cold(al_vec_ref(blocks, pwf_id), blkidx, b3, int64_t{2}); });
      const auto peq = al_nth(int64_t{4}, jn);
      const auto pnm = al_nth(int64_t{5}, jn);
      const auto d1b = al_put(d1, al_nth(int64_t{1}, jn), true);
      const auto d1c = al_if(al_is_null(pnm), [&]() { return d1b; }, [&]() { return al_put(d1b, pnm, true); });
      const auto d2 = xa_air_sbb_add_defs(
        al_nth(int64_t{2}, jn),
        al_if(al_is_null(peq), [&]() { return d1c; }, [&]() { return al_put(d1c, peq, true); })
      );
      return xa_air_sbb_chain_sets(al_tail(ch), blocks, blkidx, b4, d2, nullptr);
    }
  }
}

/// Clone instruction list `is` with fresh `valtbl`-checked destination names and operand map `vm`; returns `(list rev-insts vm1 taken1)`.
// local
[[nodiscard]] AlVal xa_air_sbb_clone_insts(auto is, auto pfx, auto vm, auto valtbl, auto taken, auto acc) {
  if (al_is_null(is)) {
    return al_list(acc, vm, taken);
  } else {
    const auto ins = al_head(is);
    const auto ds = xa_air_inst_dsts(ins);
    const auto nargs = xa_air_opt_subst_ops(xa_air_inst_args(ins), vm, nullptr);
    const auto has_d = (al_is_pair(ds) && al_is_null(al_tail(ds)));
    const auto onm = al_if(al_truthy(has_d), [&]() { return xa_air_v_dst_name(al_head(ds)); }, [&]() { return nullptr; });
    const auto nnm = al_if(al_truthy(has_d), [&]() { return xa_air_opt_loop_fresh_blk(al_cat(pfx, onm), "_", int64_t{0}, valtbl, taken); }, [&]() { return nullptr; });
    const auto tk1 = al_if(al_truthy(has_d), [&]() { return al_put(taken, nnm, true); }, [&]() { return taken; });
    const auto nds = al_if(al_truthy(has_d), [&]() { return al_list(al_list(nnm, xa_air_v_param_type(al_head(ds)))); }, [&]() { return ds; });
    const auto nins = xa_air_mk_inst(
      nds,
      xa_air_inst_op(ins),
      nargs,
      xa_air_inst_facts(ins),
      xa_air_inst_src(ins),
      xa_air_inst_attrs(ins)
    );
    return xa_air_sbb_clone_insts(
      al_tail(is),
      pfx,
      al_if(al_truthy(has_d), [&]() { return al_put(vm, onm, al_list(al_sym("var"), nnm)); }, [&]() { return vm; }),
      valtbl,
      tk1,
      al_cons(nins, acc)
    );
  }
}

/// Build fused block instructions for chain `ch` using base `(sb, ln)` and byte offset `off`; returns `(vec rev-insts off need last-term taken)`.
// local
[[nodiscard]] AlVal xa_air_sbb_build_body(auto ch, auto sb, auto ln, int64_t off, int64_t need, auto pfx, auto vm, auto valtbl, auto taken, auto acc) {
  const auto e = al_head(ch);
  const auto cap = al_nth(int64_t{0}, e);
  const auto fst = al_nth(int64_t{1}, e);
  const auto jn = al_nth(int64_t{2}, e);
  const auto cl1 = xa_air_sbb_clone_insts(al_at_c<0>(fst), pfx, vm, valtbl, taken, acc);
  const auto vm1 = al_nth(int64_t{1}, cl1);
  const auto tk1 = al_nth(int64_t{2}, cl1);
  const auto sx = al_at_c<1>(fst);
  const auto sxa = xa_air_inst_args(sx);
  const auto vop = al_head(xa_air_opt_subst_ops(al_list(al_nth(int64_t{5}, sxa)), vm1, nullptr));
  const auto nsx = xa_air_mk_inst(
    nullptr,
    "l.storex",
    al_list(
      al_nth(int64_t{0}, sxa),
      al_list(al_sym("var"), sb),
      al_list(al_sym("var"), ln),
      al_list(al_sym("imm-i"), int64_t{1}),
      al_list(al_sym("imm-i"), al_fx_add(int64_t{19}, off)),
      vop
    ),
    xa_air_inst_facts(sx),
    xa_air_inst_src(sx),
    xa_air_inst_attrs(sx)
  );
  const auto a = al_at_c<4>(cap);
  const auto w = al_at_c<2>(fst);
  const auto need1 = [&]() -> AlVal {
    const auto c = al_fx_add(off, a);
    if (c > need) {
      return c;
    } else {
      return need;
    }
  }();
  const auto off1 = al_fx_add(off, w);
  const auto acc1 = al_cons(nsx, al_nth(int64_t{0}, cl1));
  if (al_is_null(al_tail(ch))) {
    const auto ln_end = xa_air_opt_loop_fresh_blk(al_cat(pfx, "ln_end"), "_", int64_t{0}, valtbl, tk1);
    const auto tk2 = al_put(tk1, ln_end, true);
    const auto iad = xa_air_mk_inst(
      al_list(al_list(ln_end, "i64")),
      "l.add",
      al_list(al_list(al_sym("var"), ln), al_list(al_sym("imm-i"), off1)),
      nullptr,
      nullptr,
      nullptr
    );
    const auto ist = xa_air_mk_inst(
      nullptr,
      "l.store",
      al_list(
        al_list(al_sym("imm-type"), "i64"),
        al_list(al_sym("var"), sb),
        al_list(al_sym("imm-i"), int64_t{3}),
        al_list(al_sym("var"), ln_end)
      ),
      nullptr,
      nullptr,
      nullptr
    );
    const auto ltm = al_at_c<5>(fst);
    const auto jref = al_head(xa_air_term_args(ltm));
    const auto njargs = xa_air_opt_subst_ops(xa_air_v_op_arg2(jref), vm1, nullptr);
    const auto ntm = xa_air_mk_term(
      "jump",
      al_list(al_list(al_sym("blk-ref"), xa_air_v_op_arg1(jref), njargs)),
      xa_air_term_src(ltm),
      xa_air_term_attrs(ltm)
    );
    return std::vector<AlVal>{al_cons(ist, al_cons(iad, acc1)), off1, need1, ntm, tk2};
  } else {
    const auto vm2 = al_put(vm1, al_nth(int64_t{1}, jn), al_list(al_sym("var"), sb));
    const auto cl2 = xa_air_sbb_clone_insts(al_nth(int64_t{2}, jn), pfx, vm2, valtbl, tk1, acc1);
    return xa_air_sbb_build_body(
      al_tail(ch),
      sb,
      ln,
      off1,
      need1,
      pfx,
      al_nth(int64_t{1}, cl2),
      valtbl,
      al_nth(int64_t{2}, cl2),
      al_nth(int64_t{0}, cl2)
    );
  }
}

/// Walk blocks `b..nb-1`, fusing every qualifying `strbuf-push-*!` chain of length >= 2.
// local
[[nodiscard]] AlVal xa_air_sbb_scan(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto blkidx, auto pred_cnt, auto valtbl, auto taken, auto skip_m, auto edits, auto extra, int64_t seq) {
  if (b >= nb) {
    return al_list(edits, al_reverse(extra));
  } else if (al_has(skip_m, b)) {
    return xa_air_sbb_scan(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      blkidx,
      pred_cnt,
      valtbl,
      taken,
      skip_m,
      edits,
      extra,
      seq
    );
  } else {
    const auto ch = xa_air_sbb_chain(
      b,
      nullptr,
      blocks,
      blkidx,
      pred_cnt,
      valtbl,
      nullptr,
      AlMap{},
      int64_t{16},
      nullptr
    );
    if (xa_list_len(ch) < int64_t{2}) {
      return xa_air_sbb_scan(
        blocks,
        al_fx_add(b, int64_t{1}),
        nb,
        blkidx,
        pred_cnt,
        valtbl,
        taken,
        skip_m,
        edits,
        extra,
        seq
      );
    } else {
      const auto last_jid = al_at_c<3>(al_nth(int64_t{1}, al_head(al_reverse(ch))));
      const auto sets = xa_air_sbb_chain_sets(ch, blocks, blkidx, al_put(AlMap{}, b, true), AlMap{}, true);
      const auto bset = al_del(al_head(sets), last_jid);
      if (!(al_truthy(xa_air_sbb_no_escape_p(blocks, int64_t{0}, nb, bset, al_tail(sets))))) {
        return xa_air_sbb_scan(
          blocks,
          al_fx_add(b, int64_t{1}),
          nb,
          blkidx,
          pred_cnt,
          valtbl,
          taken,
          skip_m,
          edits,
          extra,
          seq
        );
      } else {
        const auto c0 = al_nth(int64_t{0}, al_head(ch));
        const auto sb = al_at_c<1>(c0);
        const auto ln = al_at_c<2>(c0);
        const auto cp = al_at_c<3>(c0);
        const auto cblk = al_vec_ref(blocks, b);
        const auto cinsts = xa_air_blk_insts(cblk);
        const auto pfx = al_cat(xa_air_opt_loop_fresh_blk("sbb", "_", seq, valtbl, taken), "_");
        const auto bf_nm = xa_air_opt_loop_fresh_blk("sbb_f", "", seq, blkidx, taken);
        const auto bs_nm = xa_air_opt_loop_fresh_blk("sbb_s", "", seq, blkidx, al_put(taken, bf_nm, true));
        const auto tk2 = al_put(al_put(taken, bf_nm, true), bs_nm, true);
        const auto bd = xa_air_sbb_build_body(
          ch,
          sb,
          ln,
          int64_t{0},
          int64_t{0},
          pfx,
          AlMap{},
          valtbl,
          tk2,
          nullptr
        );
        const auto need = al_at_c<2>(bd);
        const auto tk3 = al_at_c<4>(bd);
        const auto le_nm = xa_air_opt_loop_fresh_blk(al_cat(pfx, "le"), "_", int64_t{0}, valtbl, tk3);
        const auto rm_nm = xa_air_opt_loop_fresh_blk(
          al_cat(pfx, "rm"),
          "_",
          int64_t{0},
          valtbl,
          al_put(tk3, le_nm, true)
        );
        const auto ok_nm = xa_air_opt_loop_fresh_blk(
          al_cat(pfx, "ok"),
          "_",
          int64_t{0},
          valtbl,
          al_put(al_put(tk3, le_nm, true), rm_nm, true)
        );
        const auto c1_nm = xa_air_opt_loop_fresh_blk(
          "sbb_c",
          "",
          seq,
          blkidx,
          al_put(al_put(al_put(tk3, le_nm, true), rm_nm, true), ok_nm, true)
        );
        const auto tk4 = al_put(al_put(al_put(al_put(tk3, le_nm, true), rm_nm, true), ok_nm, true), c1_nm, true);
        const auto nc_insts = xa_air_list_to_vec(
          al_list(
            al_at_c<0>(cinsts),
            al_at_c<1>(cinsts),
            xa_air_mk_inst(
              al_list(al_list(le_nm, "b1")),
              "l.ule",
              al_list(al_list(al_sym("var"), ln), al_list(al_sym("var"), cp)),
              nullptr,
              nullptr,
              nullptr
            )
          )
        );
        const auto nc_blk = xa_air_mk_blk(
          b,
          xa_air_blk_name(cblk),
          xa_air_blk_params(cblk),
          nc_insts,
          xa_air_mk_term(
            "br",
            al_list(
              al_list(al_sym("var"), le_nm),
              al_list(al_sym("blk-ref"), c1_nm, nullptr),
              al_list(al_sym("blk-ref"), bs_nm, nullptr)
            ),
            nullptr,
            nullptr
          ),
          xa_air_blk_attrs(cblk)
        );
        const auto c1_blk = xa_air_mk_blk(
          int64_t{-1},
          c1_nm,
          nullptr,
          xa_air_list_to_vec(
            al_list(
              xa_air_mk_inst(
                al_list(al_list(rm_nm, "i64")),
                "l.sub",
                al_list(al_list(al_sym("var"), cp), al_list(al_sym("var"), ln)),
                nullptr,
                nullptr,
                nullptr
              ),
              xa_air_mk_inst(
                al_list(al_list(ok_nm, "b1")),
                "l.ule",
                al_list(al_list(al_sym("imm-i"), need), al_list(al_sym("var"), rm_nm)),
                nullptr,
                nullptr,
                nullptr
              )
            )
          ),
          xa_air_mk_term(
            "br",
            al_list(
              al_list(al_sym("var"), ok_nm),
              al_list(al_sym("blk-ref"), bf_nm, nullptr),
              al_list(al_sym("blk-ref"), bs_nm, nullptr)
            ),
            nullptr,
            nullptr
          ),
          nullptr
        );
        const auto bf_blk = xa_air_mk_blk(
          int64_t{-1},
          bf_nm,
          nullptr,
          xa_air_list_to_vec(al_reverse(al_at_c<0>(bd))),
          al_at_c<3>(bd),
          nullptr
        );
        const auto bs_blk = xa_air_mk_blk(
          int64_t{-1},
          bs_nm,
          nullptr,
          xa_air_list_to_vec(al_list(al_at_c<2>(cinsts), al_at_c<3>(cinsts))),
          xa_air_blk_term(cblk),
          al_list("cold")
        );
        const auto skip1 = xa_air_sbb_mark_chain(ch, skip_m);
        return xa_air_sbb_scan(
          blocks,
          al_fx_add(b, int64_t{1}),
          nb,
          blkidx,
          pred_cnt,
          valtbl,
          tk4,
          skip1,
          al_put(edits, b, nc_blk),
          al_cons(bs_blk, al_cons(bf_blk, al_cons(c1_blk, extra))),
          al_fx_add(seq, int64_t{1})
        );
      }
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_sbb_mark_chain(auto ch, auto m) {
  if (al_is_null(ch)) {
    return m;
  } else {
    return xa_air_sbb_mark_chain(
      al_tail(ch),
      al_put(m, al_at_c<0>(al_nth(int64_t{0}, al_head(ch))), true)
    );
  }
}

/// Public entry: Coalesce straight-line `strbuf-push-*!` chains on `-O2` functions.
[[nodiscard]] AlVal xa_air_opt_sb_batch_fn(auto fn) {
  const auto attrs = xa_air_fn_attrs(fn);
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = al_len(blocks);
  if ((nb < int64_t{6}) ||
    al_truthy(xa_air_v_has_attr_p(attrs, "opt-size")) ||
    (!al_truthy(xa_air_opt_loop_enabled_p(fn)))) {
    return xa_air_opt_sar3_cancel_fn(fn);
  } else {
    const auto blkidx = xa_air_fn_blkidx(fn);
    const auto valtbl = xa_air_fn_valtbl(fn);
    const auto pred_cnt = xa_air_opt_l_dp_pred_counts(blocks, int64_t{0}, nb, blkidx, AlMap{});
    const auto res = xa_air_sbb_scan(
      blocks,
      int64_t{0},
      nb,
      blkidx,
      pred_cnt,
      valtbl,
      AlMap{},
      AlMap{},
      AlMap{},
      nullptr,
      int64_t{0}
    );
    const auto edits = al_nth(int64_t{0}, res);
    const auto extra = al_nth(int64_t{1}, res);
    if (al_is_null(extra)) {
      return xa_air_opt_sar3_cancel_fn(fn);
    } else {
      const auto merged = xa_air_opt_h_merge_blks(blocks, int64_t{0}, nb, edits, nullptr);
      return xa_air_opt_sar3_cancel_fn(
        xa_air_opt_dce_fn(
          xa_air_opt_rebuild_fn(
            fn,
            xa_air_opt_l_append_blks(merged, int64_t{0}, nb, extra, nullptr)
          )
        )
      );
    }
  }
}

/// Pure zero-alloc zero-fuel read-only runtime callees safe inside read-only PWF/PTW helpers (`ro-fns`).
[[nodiscard]] AlVal xa_air_pwf_ro_rt_ok_p(auto rtn) {
  return al_and(
    al_is_str(rtn),
    [&]() -> AlVal {
      return al_or(
        al_string_eq_at(rtn, int64_t{0}, "rt_err_"),
        [&]() -> AlVal {
          return al_or(
            al_string_eq_at(rtn, int64_t{0}, "rt_prim_oob"),
            [&]() -> AlVal {
              return al_or(
                al_string_eq_at(rtn, int64_t{0}, "rt_w1d_err_"),
                [&]() -> AlVal {
                  return al_or(
                    al_equal(rtn, "rt_sb_stack_err"),
                    [&]() -> AlVal {
                      return xa_set_has(
                        rtn,
                        " rt_w1d_val_to_low_u64 rt_b_u8_vec_ref rt_b_i32_vec_ref rt_b_char_code_at rt_b_u8_vec_u16_at rt_b_u8_vec_u32_at rt_b_u8_vec_u56_at rt_b_bytes_u16_at rt_b_bytes_u32_at rt_b_bytes_u56_at rt_b_bytes_u16be_at rt_b_bytes_u32be_at rt_b_u8_vec_len rt_b_i32_vec_len rt_b_i64_vec_len rt_b_f64_vec_len rt_b_f32_vec_len rt_b_strbuf_len rt_b_string_length rt_b_vec_len rt_b_car rt_b_cdr "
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
}

/// True when `insts[i..n)` contains an `l.mul` (high-latency multiply or multi-LEA chain).
// local
[[nodiscard]] AlVal xa_air_opt_l_ic_has_mul_p(auto insts, auto i, auto n) {
  if (i >= n) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto o = xa_air_inst_op(al_vec_ref(insts, i));
    return al_equal(al_if(al_is_str(o), [&]() { return o; }, [&]() { return al_str(o); }), "l.mul");
  }())) {
    return true;
  } else {
    return xa_air_opt_l_ic_has_mul_p(insts, al_fx_add(i, int64_t{1}), n);
  }
}

/// True when `op` is an ordered comparison (threshold/monotonic guard rather than equality).
// local
[[nodiscard]] AlVal xa_air_opt_l_ic_ord_cmp_p(auto op) {
  return xa_set_has(op, " l.lt l.le l.gt l.ge l.ult l.ule l.ugt l.uge ");
}

/// Find the single-destination instruction in `insts[i..n)` defining SSA name `nm`, else nil.
// local
[[nodiscard]] AlVal xa_air_opt_l_ic_find_def(auto insts, auto i, auto n, auto nm) {
  if (i >= n) {
    return nullptr;
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto ds = xa_air_inst_dsts(ins);
    if (al_is_pair(ds) && al_is_null(al_tail(ds)) && al_equal(xa_air_v_dst_name(al_head(ds)), nm)) {
      return ins;
    } else {
      return xa_air_opt_l_ic_find_def(insts, al_fx_add(i, int64_t{1}), n, nm);
    }
  }
}

/// True when any `(var v)` in `bypass-args` is tested by `cmp-args` and consumed inside `arm-insts`.
// local
[[nodiscard]] AlVal xa_air_opt_l_ic_self_guard_p(auto bypass_args, auto cmp_args, auto arm_insts, auto na) {
  if (al_is_null(bypass_args)) {
    return nullptr;
  } else if (al_eq(xa_air_v_op_tag(al_head(bypass_args)), al_sym("var")) &&
    al_truthy([&]() -> AlVal {
      const auto vn = xa_air_v_op_arg1(al_head(bypass_args));
      return al_and(
        xa_air_w13b_flat_ops_has_var_p(cmp_args, vn),
        [&]() -> AlVal {
          return xa_air_opt_l_ic_vec_uses_p(arm_insts, int64_t{0}, na, vn);
        }
      );
    }())) {
    return true;
  } else {
    return xa_air_opt_l_ic_self_guard_p(al_tail(bypass_args), cmp_args, arm_insts, na);
  }
}

/// Refuse triangle if-conversion on a threshold-guarded multiplicative recurrence (`if (v <= MAX) v = f_mul(v, ...)`)
/// where `cmov` adds a cycle to the serial loop-carried critical path and speculatively runs the multiply.
[[nodiscard]] AlVal xa_air_opt_l_ic_mul_guard_p(auto blk, auto arm_insts, auto c_name, auto bypass_args) {
  const auto na = al_len(arm_insts);
  return al_and(
    (na > int64_t{0}),
    [&]() -> AlVal {
      return al_and(
        xa_air_opt_l_ic_has_mul_p(arm_insts, int64_t{0}, na),
        [&]() -> AlVal {
          return [&]() -> AlVal {
            const auto pi = xa_air_blk_insts(blk);
            const auto ci = xa_air_opt_l_ic_find_def(pi, int64_t{0}, al_len(pi), c_name);
            const auto co = [&]() -> AlVal {
              if (al_is_null(ci)) {
                return "";
              } else {
                const auto o = xa_air_inst_op(ci);
                if (al_is_str(o)) {
                  return o;
                } else {
                  return al_str(o);
                }
              }
            }();
            return al_and(
              xa_air_opt_l_ic_ord_cmp_p(co),
              [&]() -> AlVal {
                return xa_air_opt_l_ic_self_guard_p(bypass_args, xa_air_inst_args(ci), arm_insts, na);
              }
            );
          }();
        }
      );
    }
  );
}

/// Scan block instructions for strict zero-store zero-alloc read-only purity; returns `(ok . callees)`.
[[nodiscard]] AlVal xa_air_pwf_ro_scan_insts(auto insts, auto i, auto n, auto cs) {
  if (i >= n) {
    return al_cons(true, cs);
  } else {
    const auto ins = xa_air_v_inst_at(insts, i);
    const auto op = xa_air_pwf_op(ins);
    const auto args = xa_air_inst_args(ins);
    if (al_truthy(xa_air_pwf_ro_op_p(op))) {
      return xa_air_pwf_ro_scan_insts(insts, al_fx_add(i, int64_t{1}), n, cs);
    } else if (al_equal(op, "call.rt") &&
      al_is_pair(args) &&
      al_truthy(xa_air_pwf_ro_rt_ok_p(xa_air_v_callee_name(args)))) {
      return xa_air_pwf_ro_scan_insts(insts, al_fx_add(i, int64_t{1}), n, cs);
    } else if (al_equal(op, "call") &&
      al_is_pair(args) &&
      al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-sym"))) {
      return xa_air_pwf_ro_scan_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        al_cons(al_str(xa_air_v_op_arg1(al_head(args))), cs)
      );
    } else {
      return al_cons(nullptr, nullptr);
    }
  }
}

/// Scan all blocks of a function for zero-store zero-alloc read-only purity; returns `(ok . callees)`.
[[nodiscard]] AlVal xa_air_pwf_ro_scan_blks(auto blocks, auto b, auto nb, auto cs) {
  if (b >= nb) {
    return al_cons(true, cs);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto term = xa_air_blk_term(blk);
    const auto top = al_if(al_is_null(term), [&]() { return ""; }, [&]() { return al_str(xa_air_term_op(term)); });
    const auto targs = al_if(al_is_null(term), [&]() { return nullptr; }, [&]() { return xa_air_term_args(term); });
    if (al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) {
      return al_cons(nullptr, nullptr);
    } else {
      const auto ir = xa_air_pwf_ro_scan_insts(
        xa_air_blk_insts(blk),
        int64_t{0},
        xa_air_v_ninsts(xa_air_blk_insts(blk)),
        cs
      );
      if (!al_truthy(al_head(ir))) {
        return al_cons(nullptr, nullptr);
      } else if (al_equal(top, "jump") ||
        al_equal(top, "br") ||
        al_equal(top, "switch") ||
        al_equal(top, "ret") ||
        al_equal(top, "trap") ||
        al_equal(top, "unreachable")) {
        return xa_air_pwf_ro_scan_blks(blocks, al_fx_add(b, int64_t{1}), nb, al_tail(ir));
      } else if (al_equal(top, "tailcall") &&
        al_is_pair(targs) &&
        al_eq(xa_air_v_op_tag(al_head(targs)), al_sym("imm-sym"))) {
        return xa_air_pwf_ro_scan_blks(
          blocks,
          al_fx_add(b, int64_t{1}),
          nb,
          al_cons(al_str(xa_air_v_op_arg1(al_head(targs))), al_tail(ir))
        );
      } else {
        return al_cons(nullptr, nullptr);
      }
    }
  }
}

/// Collect candidate read-only functions mapping `name -> callee-list` (excluding `"acr-preempt"`).
[[nodiscard]] AlVal xa_air_pwf_ro_cands(auto fns, auto acc) {
  if (al_is_null(fns)) {
    return acc;
  } else {
    const auto fn = al_head(fns);
    const auto blks = xa_air_fn_blocks(fn);
    const auto nb = (al_is_vec(blks) ? al_len(blks) : int64_t{0});
    const auto ok0 = ((nb > int64_t{0}) &&
      (!(al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "acr-preempt")))));
    const auto sr = al_if(al_truthy(ok0), [&]() { return xa_air_pwf_ro_scan_blks(blks, int64_t{0}, nb, nullptr); }, [&]() { return al_cons(nullptr, nullptr); });
    return xa_air_pwf_ro_cands(
      al_tail(fns),
      al_if(al_truthy(al_head(sr)), [&]() { return al_put(acc, al_str(xa_air_fn_name(fn)), al_tail(sr)); }, [&]() { return acc; })
    );
  }
}

/// True when every callee name in `cs` is present in candidate map `m`.
[[nodiscard]] AlVal xa_air_pwf_ro_cs_in_p(auto cs, auto m) {
  if (al_is_null(cs)) {
    return true;
  } else if (!(al_has(m, al_head(cs)))) {
    return nullptr;
  } else {
    return xa_air_pwf_ro_cs_in_p(al_tail(cs), m);
  }
}

/// Single pruning round of the read-only callee greatest fixed point; returns `(m1 . changed)`.
[[nodiscard]] AlVal xa_air_pwf_ro_prune(auto ks, auto m, auto chg) {
  if (al_is_null(ks)) {
    return al_cons(m, chg);
  } else {
    const auto nm = al_head(ks);
    if (al_truthy(xa_air_pwf_ro_cs_in_p(al_get(m, nm), m))) {
      return xa_air_pwf_ro_prune(al_tail(ks), m, chg);
    } else {
      return xa_air_pwf_ro_prune(al_tail(ks), al_del(m, nm), true);
    }
  }
}

/// Compute the transitive greatest fixed point of strictly read-only zero-alloc zero-store functions.
[[nodiscard]] AlVal xa_air_pwf_ro_fns_gfp(auto fns) {
  return xa_air_pwf_ro_gfp_loop(xa_air_pwf_ro_cands(fns, AlMap{}), int64_t{16});
}

/// Iterate read-only candidate pruning until convergence (bounded to `rounds`, dropping all if unclosed).
[[nodiscard]] AlVal xa_air_pwf_ro_gfp_loop(auto m, auto rounds) {
  if (rounds <= int64_t{0}) {
    return AlMap{};
  } else {
    const auto pr = xa_air_pwf_ro_prune(al_map_keys(m), m, nullptr);
    if (al_truthy(al_tail(pr))) {
      return xa_air_pwf_ro_gfp_loop(al_head(pr), al_fx_sub(rounds, int64_t{1}));
    } else {
      return al_head(pr);
    }
  }
}

/// Filter `vps` in original parameter order to entries whose index is present in `used`.
[[nodiscard]] AlVal xa_air_ptw_filter_vps(auto vps, auto used, auto acc) {
  if (al_is_null(vps)) {
    return al_reverse(acc);
  } else {
    return xa_air_ptw_filter_vps(
      al_tail(vps),
      used,
      al_if(al_has(used, al_head(al_head(vps))), [&]() { return al_cons(al_head(vps), acc); }, [&]() { return acc; })
    );
  }
}

/// Propagate `ref:`/`lbv:` on single-pred params (`bps` = nil) or loop-invariant header params (`bps` = back-edge preds).
[[nodiscard]] AlVal xa_air_opt_dp_bind_rel(auto params, auto ea, int64_t j, auto bps, auto tname, auto blocks, auto pm0, auto pm) {
  if (al_is_null(params) || al_is_null(ea)) {
    return pm;
  } else {
    const auto pn = xa_air_v_param_name(al_head(params));
    const auto a = al_head(ea);
    const auto ok = al_and(
      al_equal(al_str(xa_air_v_param_type(al_head(params))), "val"),
      [&]() -> AlVal {
        return al_and(
          al_eq(xa_air_v_op_tag(a), al_sym("var")),
          [&]() -> AlVal {
            return al_or(
              al_is_null(bps),
              [&]() -> AlVal {
                return xa_air_opt_dp_all_be_id_p(bps, j, pn, tname, blocks);
              }
            );
          }
        );
      }
    );
    const auto av = al_if(al_truthy(ok), [&]() { return xa_air_v_op_arg1(a); }, [&]() { return nullptr; });
    const auto pm1 = al_if(al_is_null(av), [&]() { return pm; }, [&]() { return al_put(pm, al_cat("ref:", pn), xa_air_opt_dp_ref_get(av, pm0)); });
    const auto lbv = al_if(al_is_null(av), [&]() { return nullptr; }, [&]() { return al_get(pm0, al_cat("lbv:", av)); });
    const auto pm2 = al_if(al_is_null(lbv), [&]() { return pm1; }, [&]() { return al_put(pm1, al_cat("lbv:", pn), lbv); });
    return xa_air_opt_dp_bind_rel(
      al_tail(params),
      al_tail(ea),
      al_fx_add(j, int64_t{1}),
      bps,
      tname,
      blocks,
      pm0,
      pm2
    );
  }
}

/// True when every back-edge pred in `bps` passes `(var pn)` unchanged at param index `j` of `tname`.
// local
[[nodiscard]] AlVal xa_air_opt_dp_all_be_id_p(auto bps, int64_t j, auto pn, auto tname, auto blocks) {
  if (al_is_null(bps)) {
    return true;
  } else {
    const auto ea = xa_air_opt_dp_pred_eargs(al_head(bps), tname, blocks);
    return al_and(
      al_is_pair(ea),
      [&]() -> AlVal {
        return al_and(
          (j < xa_list_len(ea)),
          [&]() -> AlVal {
            return al_and(
              al_equal(al_nth(j, ea), al_list(al_sym("var"), pn)),
              [&]() -> AlVal {
                return xa_air_opt_dp_all_be_id_p(al_tail(bps), j, pn, tname, blocks);
              }
            );
          }
        );
      }
    );
  }
}

/// True when `attrs` carries `(cap ffi)`.
// local
[[nodiscard]] AlVal xa_air_opt_lv_ffi_cap_p(auto attrs) {
  const auto ca = xa_air_v_get_attr(attrs, "cap");
  return (al_is_pair(ca) && al_equal(al_str(al_tail(ca)), "ffi"));
}

/// Match an FFI `(l.loadx (type i64) ptr idx (i 1) (i 0))` or `(l.load (type i64) ptr (i 0))` where
/// `ptr = (l.i64.to.ptr base)` with `(cap ffi)`. Returns `(cons 'idx base-op)` for invariant `base` + IV byte
/// offset `idx`, or `(cons 'ptr nil)` for IV pointer walk (`base = (l.shr/l.sar iv_x 3)` or untagged `iv`), else nil.
// local
[[nodiscard]] AlVal xa_air_opt_lv_ffi_i64_ld(auto ld_op, auto lp, auto iv, auto fx) {
  const auto ins = al_if(al_truthy(xa_air_opt_licm_var_p(ld_op)), [&]() { return xa_air_opt_loop_def(al_nth(int64_t{1}, ld_op), fx); }, [&]() { return nullptr; });
  const auto op = al_if(al_is_null(ins), [&]() { return ""; }, [&]() { return xa_air_opt_licm_opstr(xa_air_inst_op(ins)); });
  const auto as = al_if(al_is_null(ins), [&]() { return nullptr; }, [&]() { return xa_air_inst_args(ins); });
  const auto is_lx = al_and(
    al_equal(op, "l.loadx"),
    [&]() -> AlVal {
      return al_and(
        (xa_list_len(as) == int64_t{5}),
        [&]() -> AlVal {
          return al_and(
            al_is_pair(al_nth(int64_t{0}, as)),
            [&]() -> AlVal {
              return al_and(
                al_eq(al_head(al_nth(int64_t{0}, as)), al_sym("imm-type")),
                [&]() -> AlVal {
                  return al_and(
                    al_equal(al_str(al_nth(int64_t{1}, al_nth(int64_t{0}, as))), "i64"),
                    [&]() -> AlVal {
                      return al_and(
                        al_equal(xa_air_opt_loop_imm(al_nth(int64_t{3}, as)), int64_t{1}),
                        [&]() -> AlVal {
                          return al_and(
                            al_equal(xa_air_opt_loop_imm(al_nth(int64_t{4}, as)), int64_t{0}),
                            [&]() -> AlVal {
                              return xa_air_opt_licm_var_p(al_nth(int64_t{1}, as));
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
    }
  );
  const auto is_ld = al_and(
    al_equal(op, "l.load"),
    [&]() -> AlVal {
      return al_and(
        (xa_list_len(as) == int64_t{3}),
        [&]() -> AlVal {
          return al_and(
            al_is_pair(al_nth(int64_t{0}, as)),
            [&]() -> AlVal {
              return al_and(
                al_eq(al_head(al_nth(int64_t{0}, as)), al_sym("imm-type")),
                [&]() -> AlVal {
                  return al_and(
                    al_equal(al_str(al_nth(int64_t{1}, al_nth(int64_t{0}, as))), "i64"),
                    [&]() -> AlVal {
                      return al_and(
                        al_equal(xa_air_opt_loop_imm(al_nth(int64_t{2}, as)), int64_t{0}),
                        [&]() -> AlVal {
                          return xa_air_opt_licm_var_p(al_nth(int64_t{1}, as));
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
  if (!(al_truthy(is_lx) || al_truthy(is_ld))) {
    return nullptr;
  } else {
    const auto pi = xa_air_opt_loop_def(al_nth(int64_t{1}, al_nth(int64_t{1}, as)), fx);
    const auto pop = al_if(al_is_null(pi), [&]() { return ""; }, [&]() { return xa_air_opt_licm_opstr(xa_air_inst_op(pi)); });
    const auto pas = al_if(al_is_null(pi), [&]() { return nullptr; }, [&]() { return xa_air_inst_args(pi); });
    const auto cap_ok = al_and(
      al_equal(pop, "l.i64.to.ptr"),
      [&]() -> AlVal {
        return al_and(
          al_is_pair(pas),
          [&]() -> AlVal {
            return al_and(
              al_is_null(al_tail(pas)),
              [&]() -> AlVal {
                return xa_air_opt_lv_ffi_cap_p(xa_air_inst_attrs(pi));
              }
            );
          }
        );
      }
    );
    if (!al_truthy(cap_ok)) {
      return nullptr;
    } else {
      const auto base = al_head(pas);
      const auto idx = al_if(al_truthy(is_lx), [&]() { return al_nth(int64_t{2}, as); }, [&]() { return sexp(al_sym("imm-i"), int64_t{0}); });
      if (al_truthy(is_lx) &&
        al_truthy(xa_air_opt_loop_inv_p(base, lp, fx)) &&
        al_truthy(xa_air_opt_loop_u_p(idx, al_at_c<1>(iv), al_at_c<2>(iv), fx))) {
        return al_cons(al_sym("idx"), base);
      } else if (al_equal(xa_air_opt_loop_imm(idx), int64_t{0}) &&
        (al_truthy(xa_air_opt_loop_u_p(base, al_at_c<1>(iv), al_at_c<2>(iv), fx)) ||
          (al_truthy(al_at_c<2>(iv)) &&
            al_equal(xa_air_opt_loop_def_op(base, fx), "l.shr") &&
            al_truthy([&]() -> AlVal {
              const auto ba = xa_air_opt_loop_def_args(base, fx);
              return al_and(
                (xa_list_len(ba) == int64_t{2}),
                [&]() -> AlVal {
                  return al_and(
                    al_equal(xa_air_opt_loop_imm(al_nth(int64_t{1}, ba)), int64_t{3}),
                    [&]() -> AlVal {
                      return xa_air_opt_loop_x_p(al_nth(int64_t{0}, ba), al_at_c<1>(iv), true, fx);
                    }
                  );
                }
              );
            }())))) {
        return al_cons(al_sym("ptr"), nullptr);
      } else {
        return nullptr;
      }
    }
  }
}

/// Match the 61-bit FFI `fits` branch `(br (l.eq (l.sar (l.shl raw 3) 3) raw) ok cold)` on `tblk`.
/// Returns `(list mode base-op sh-op okb slb)` or nil.
// local
[[nodiscard]] AlVal xa_air_opt_lv_ffi_chk61(auto targs, auto lp, auto iv, auto fx) {
  const auto blkidx = al_at_c<1>(fx);
  const auto c = al_nth(int64_t{0}, targs);
  if (!(al_equal(xa_air_opt_loop_def_op(c, fx), "l.eq"))) {
    return nullptr;
  } else {
    const auto eqa = xa_air_opt_loop_def_args(c, fx);
    const auto sar_op = al_nth(int64_t{0}, eqa);
    const auto ld_op = al_nth(int64_t{1}, eqa);
    const auto sh_op = [&]() -> AlVal {
      if (al_equal(xa_air_opt_loop_def_op(sar_op, fx), "l.sar") &&
        al_equal(xa_air_opt_loop_imm(al_nth(int64_t{1}, xa_air_opt_loop_def_args(sar_op, fx))), int64_t{3})) {
        return al_nth(int64_t{0}, xa_air_opt_loop_def_args(sar_op, fx));
      } else {
        return nullptr;
      }
    }();
    const auto ldm = [&]() -> AlVal {
      if ((!al_is_null(sh_op)) &&
        al_equal(xa_air_opt_loop_def_op(sh_op, fx), "l.shl") &&
        al_equal(xa_air_opt_loop_imm(al_nth(int64_t{1}, xa_air_opt_loop_def_args(sh_op, fx))), int64_t{3}) &&
        al_equal(al_nth(int64_t{0}, xa_air_opt_loop_def_args(sh_op, fx)), ld_op)) {
        return xa_air_opt_lv_ffi_i64_ld(ld_op, lp, iv, fx);
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(ldm)) {
      return nullptr;
    } else {
      return al_list(
        al_head(ldm),
        al_tail(ldm),
        sh_op,
        al_get(blkidx, al_nth(int64_t{1}, al_nth(int64_t{1}, targs))),
        al_get(blkidx, al_nth(int64_t{1}, al_nth(int64_t{2}, targs)))
      );
    }
  }
}

/// Match the single non-IV varying header parameter reduced by `add`/`xor`/`and`/`or` or `l.select` `min`/`max`
/// against `rval-nm` (the `ffjn_` `val` param) / `rvar` (its `l.val.bits`). Returns `#(mode base kind rop vop aidx)`.
// local
[[nodiscard]] AlVal xa_air_opt_lv_ffi_find_red(auto hps, int64_t k, auto lp, auto iv, auto fx, auto mode, auto base, auto rval_nm, auto rvar) {
  if (al_is_null(hps)) {
    return nullptr;
  } else {
    const auto p = al_head(hps);
    const auto pn = al_nth(int64_t{0}, p);
    const auto pty = al_nth(int64_t{1}, p);
    const auto la = al_nth(k, al_at_c<6>(lp));
    if ((k == al_at_c<0>(iv)) || al_equal(la, al_list(al_sym("var"), pn))) {
      return xa_air_opt_lv_ffi_find_red(
        al_tail(hps),
        al_fx_add(k, int64_t{1}),
        lp,
        iv,
        fx,
        mode,
        base,
        rval_nm,
        rvar
      );
    } else {
      const auto hps0 = xa_air_blk_params(al_vec_ref(al_at_c<0>(fx), al_at_c<0>(lp)));
      if (!(al_equal(pty, "val") &&
        al_truthy(xa_air_opt_loop_fix_param_p(pn, lp, fx)) &&
        al_truthy(xa_air_opt_lv_other_inv_p(hps0, int64_t{0}, al_at_c<0>(iv), al_list(k), lp, fx)))) {
        return nullptr;
      } else {
        const auto lop = xa_air_opt_loop_def_op(la, fx);
        const auto las = xa_air_opt_loop_def_args(la, fx);
        if (al_equal(lop, "l.fix.word") && al_is_pair(las)) {
          const auto w = al_head(las);
          const auto rop = xa_air_opt_loop_def_op(w, fx);
          const auto wa = xa_air_opt_loop_def_args(w, fx);
          const auto vop = al_if(al_is_null(rop), [&]() { return nullptr; }, [&]() { return xa_air_opt_lv_red_vop(rop); });
          if ((!al_is_null(vop)) &&
            (xa_list_len(wa) == int64_t{2}) &&
            ((al_truthy(xa_air_opt_loop_x_p(al_nth(int64_t{0}, wa), pn, true, fx)) &&
                al_equal(al_nth(int64_t{1}, wa), rvar)) ||
              (al_truthy(xa_air_opt_loop_x_p(al_nth(int64_t{1}, wa), pn, true, fx)) &&
                al_equal(al_nth(int64_t{0}, wa), rvar)))) {
            return std::vector<AlVal>{mode, base, al_sym("arith"), rop, vop, k};
          } else {
            return nullptr;
          }
        } else if (al_equal(lop, "l.select") && (xa_list_len(las) == int64_t{3})) {
          const auto cc = al_nth(int64_t{0}, las);
          const auto cop = xa_air_opt_loop_def_op(cc, fx);
          const auto cas = xa_air_opt_loop_def_args(cc, fx);
          const auto tv = al_nth(int64_t{1}, las);
          const auto fv = al_nth(int64_t{2}, las);
          const auto rv = al_list(al_sym("var"), rval_nm);
          const auto av = al_list(al_sym("var"), pn);
          const auto t_is_x = (al_equal(tv, rv) && al_equal(fv, av));
          const auto f_is_x = (al_equal(tv, av) && al_equal(fv, rv));
          const auto a_cmp = [&]() -> AlVal {
            if ((xa_list_len(cas) == int64_t{2}) && (al_truthy(t_is_x) || al_truthy(f_is_x))) {
              if (al_truthy(xa_air_opt_loop_x_p(al_nth(int64_t{0}, cas), pn, true, fx))) {
                return al_nth(int64_t{0}, cas);
              } else if (al_truthy(xa_air_opt_loop_x_p(al_nth(int64_t{1}, cas), pn, true, fx))) {
                return al_nth(int64_t{1}, cas);
              } else {
                return nullptr;
              }
            } else {
              return nullptr;
            }
          }();
          const auto dir = [&]() -> AlVal {
            if (al_is_null(a_cmp)) {
              return nullptr;
            } else {
              return xa_air_opt_lv_mm_dir(
                cop,
                al_nth(int64_t{0}, cas),
                al_nth(int64_t{1}, cas),
                rvar,
                a_cmp,
                t_is_x
              );
            }
          }();
          if (al_is_null(dir)) {
            return nullptr;
          } else {
            return std::vector<AlVal>{
              mode,
              base,
              al_sym("mm"),
              (al_equal(al_head(dir), "v.min") ? "l.lt" : "l.gt"),
              al_head(dir),
              k,
            };
          }
        } else {
          return nullptr;
        }
      }
    }
  }
}

/// True when instructions `insts[i..n)` contain only strictly pure/cmp ops (and, when `allow-ld-p` on `tblk`,
/// `l.load`/`l.loadx` and `(cap ffi)` `l.i64.to.ptr`; never `l.mul.ovf`, `l.div`, `l.store`, or calls).
// local
[[nodiscard]] AlVal xa_air_opt_lv_ffi_pure_is(std::vector<AlVal> insts, int64_t i, int64_t n, auto allow_ld_p) {
  if (i >= n) {
    return true;
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
    if (al_eq(xa_air_opt_licm_op_class(op), al_sym("pure")) ||
      al_truthy(xa_air_opt_lv_cmp_op_p(op)) ||
      (al_truthy(allow_ld_p) &&
        (al_equal(op, "l.load") ||
          al_equal(op, "l.loadx") ||
          (al_equal(op, "l.i64.to.ptr") && al_truthy(xa_air_opt_lv_ffi_cap_p(xa_air_inst_attrs(ins))))))) {
      return xa_air_opt_lv_ffi_pure_is(insts, al_fx_add(i, int64_t{1}), n, allow_ld_p);
    } else {
      return nullptr;
    }
  }
}

/// True when every block in `bids` belongs to the exact matched CFG set `allow` (or is the cold `slb` block) and
/// satisfies strict purity: only `tbid` may contain the single FFI load; every other non-cold block has 0 memory/trap ops.
// local
[[nodiscard]] AlVal xa_air_opt_lv_ffi_cfg_pure_p(auto bids, auto blocks, int64_t tbid, int64_t slb, auto allow) {
  if (al_is_null(bids)) {
    return true;
  } else {
    const auto bid = al_head(bids);
    const auto blk = al_vec_ref(blocks, bid);
    if (al_has(allow, bid) &&
      ((bid == slb) ||
        al_truthy(xa_air_opt_lv_ffi_pure_is(
          xa_air_blk_insts(blk),
          int64_t{0},
          al_len(xa_air_blk_insts(blk)),
          (bid == tbid)
        )))) {
      return xa_air_opt_lv_ffi_cfg_pure_p(al_tail(bids), blocks, tbid, slb, allow);
    } else {
      return nullptr;
    }
  }
}

/// Match a 5-block (`ffi-read-i64-fx`) or 6-block (`ffi-read-i64`) raw-pointer `i64` sum/bitwise/min/max loop
/// inside an `"lv-bce-fh"` fast clone. Pins the exact CFG (including unconditional latch `jump` back to header) and
/// strict zero-side-effect purity across every non-cold block. Returns `#(mode base kind rop vop aidx)` or nil.
// local
[[nodiscard]] AlVal xa_air_opt_lv_match_ffi_i64_red(auto lp, auto iv, auto fx) {
  const auto blocks = al_at_c<0>(fx);
  const auto blkidx = al_at_c<1>(fx);
  const auto bids = al_at_c<2>(lp);
  const auto nb = xa_list_len(bids);
  const auto hdr = al_at_c<0>(lp);
  const auto lbid = al_at_c<3>(lp);
  const auto lblk = al_vec_ref(blocks, lbid);
  const auto lterm = xa_air_blk_term(lblk);
  const auto largs = al_if(al_is_null(lterm), [&]() { return nullptr; }, [&]() { return xa_air_term_args(lterm); });
  const auto latch_ok = ((!al_is_null(lterm)) &&
    al_equal(xa_air_opt_licm_opstr(xa_air_term_op(lterm)), "jump") &&
    (xa_list_len(largs) == int64_t{1}) &&
    al_equal(al_nth(int64_t{1}, al_head(largs)), xa_air_blk_name(al_vec_ref(blocks, hdr))));
  const auto tbid = al_get(blkidx, al_nth(int64_t{1}, al_at_c<6>(iv)));
  const auto tblk = al_if(al_is_int(tbid), [&]() { return al_vec_ref(blocks, tbid); }, [&]() { return nullptr; });
  const auto tterm = al_if(al_is_null(tblk), [&]() { return nullptr; }, [&]() { return xa_air_blk_term(tblk); });
  const auto targs = al_if(al_is_null(tterm), [&]() { return nullptr; }, [&]() { return xa_air_term_args(tterm); });
  const auto br61 = [&]() -> AlVal {
    if (al_truthy(latch_ok) &&
      ((nb == int64_t{5}) || (nb == int64_t{6})) &&
      (!al_is_null(tblk)) &&
      al_equal(xa_air_opt_lv_mem_counts(
        xa_air_blk_insts(tblk),
        int64_t{0},
        al_len(xa_air_blk_insts(tblk)),
        int64_t{0},
        int64_t{0}
      ), al_cons(int64_t{1}, int64_t{0})) &&
      (!al_is_null(tterm)) &&
      al_equal(xa_air_opt_licm_opstr(xa_air_term_op(tterm)), "br")) {
      return xa_air_opt_lv_ffi_chk61(targs, lp, iv, fx);
    } else {
      return nullptr;
    }
  }();
  if (al_is_null(br61)) {
    return nullptr;
  } else {
    const auto mode = al_nth(int64_t{0}, br61);
    const auto base = al_nth(int64_t{1}, br61);
    const auto sh_op = al_nth(int64_t{2}, br61);
    const auto okb = al_nth(int64_t{3}, br61);
    const auto slb = al_nth(int64_t{4}, br61);
    if (!(al_is_int(okb) &&
      al_is_int(slb) &&
      al_truthy(xa_air_opt_licm_tag_p(xa_air_blk_attrs(al_vec_ref(blocks, slb)), "cold")))) {
      return nullptr;
    } else {
      const auto okt = xa_air_blk_term(al_vec_ref(blocks, okb));
      const auto ok_ref = [&]() -> AlVal {
        if ((!al_is_null(okt)) &&
          al_equal(xa_air_opt_licm_opstr(xa_air_term_op(okt)), "jump") &&
          (xa_list_len(xa_air_term_args(okt)) == int64_t{1})) {
          return al_head(xa_air_term_args(okt));
        } else {
          return nullptr;
        }
      }();
      const auto ok_arg = al_if(((!al_is_null(ok_ref)) && (xa_list_len(al_nth(int64_t{2}, ok_ref)) == int64_t{1})), [&]() { return al_head(al_nth(int64_t{2}, ok_ref)); }, [&]() { return nullptr; });
      const auto ok_box = ((!al_is_null(ok_arg)) &&
        al_equal(xa_air_opt_loop_def_op(ok_arg, fx), "l.fix.word") &&
        al_equal(xa_air_opt_loop_def_args(ok_arg, fx), al_list(sh_op)));
      const auto jbid = al_if(al_truthy(ok_box), [&]() { return al_get(blkidx, al_nth(int64_t{1}, ok_ref)); }, [&]() { return nullptr; });
      const auto jblk = al_if(al_is_int(jbid), [&]() { return al_vec_ref(blocks, jbid); }, [&]() { return nullptr; });
      const auto jps = al_if(al_is_null(jblk), [&]() { return nullptr; }, [&]() { return xa_air_blk_params(jblk); });
      const auto jterm = al_if(al_is_null(jblk), [&]() { return nullptr; }, [&]() { return xa_air_blk_term(jblk); });
      const auto jargs = al_if(al_is_null(jterm), [&]() { return nullptr; }, [&]() { return xa_air_term_args(jterm); });
      const auto rval_nm = al_if(((!al_is_null(jblk)) && (xa_list_len(jps) == int64_t{1})), [&]() { return al_nth(int64_t{0}, al_head(jps)); }, [&]() { return nullptr; });
      const auto rvar = [&]() -> AlVal {
        if (al_is_null(rval_nm)) {
          return nullptr;
        } else {
          return xa_air_opt_lv_find_val_bits(
            xa_air_blk_insts(jblk),
            int64_t{0},
            al_len(xa_air_blk_insts(jblk)),
            rval_nm
          );
        }
      }();
      const auto allow = al_put(al_put(al_put(al_put(al_put(al_put(AlMap{}, hdr, true), tbid, true), okb, true), slb, true), jbid, true), lbid, true);
      const auto join_ok = [&]() -> AlVal {
        if (al_is_null(rvar)) {
          return nullptr;
        } else if (!(al_truthy(xa_air_opt_lv_ffi_cfg_pure_p(bids, blocks, tbid, slb, allow)))) {
          return nullptr;
        } else if (nb == int64_t{5}) {
          return (jbid == lbid);
        } else {
          return al_and(
            (!(jbid == lbid)),
            [&]() -> AlVal {
              return al_and(
                (!al_is_null(jterm)),
                [&]() -> AlVal {
                  return al_and(
                    al_equal(xa_air_opt_licm_opstr(xa_air_term_op(jterm)), "br"),
                    [&]() -> AlVal {
                      return al_and(
                        al_equal(al_nth(int64_t{1}, al_nth(int64_t{1}, jargs)), xa_air_blk_name(lblk)),
                        [&]() -> AlVal {
                          return al_and(
                            xa_air_opt_lv_trap_blk_p(
                              al_get(blkidx, al_nth(int64_t{1}, al_nth(int64_t{2}, jargs))),
                              blocks
                            ),
                            [&]() -> AlVal {
                              return xa_air_opt_lv_fix_tag_cond_p(al_nth(int64_t{0}, jargs), rvar, fx);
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
      }();
      if (!al_truthy(join_ok)) {
        return nullptr;
      } else {
        return xa_air_opt_lv_ffi_find_red(
          xa_air_blk_params(al_vec_ref(blocks, hdr)),
          int64_t{0},
          lp,
          iv,
          fx,
          mode,
          base,
          rval_nm,
          rvar
        );
      }
    }
  }
}

/// Emit raw byte address `addr` for IV word `bv` under `mode` (`'idx`: `mbase + off`; `'ptr`: untagged `bv`).
// local
[[nodiscard]] AlVal xa_air_opt_lv_ffi_addr(auto mode, auto mbase, auto bv, auto iv, auto ms, auto fx) {
  if (al_eq(mode, al_sym("idx"))) {
    const auto off = [&]() -> AlVal {
      if (al_truthy(al_at_c<2>(iv))) {
        return xa_air_opt_loop_emit(
          ms,
          "lv_po",
          "i64",
          "l.sar",
          al_list(bv, sexp(al_sym("imm-i"), int64_t{3})),
          fx
        );
      } else {
        return al_cons(bv, ms);
      }
    }();
    return xa_air_opt_loop_emit(
      al_tail(off),
      "lv_pa",
      "i64",
      "l.add",
      al_list(mbase, al_head(off)),
      fx
    );
  } else if (al_truthy(al_at_c<2>(iv))) {
    return xa_air_opt_loop_emit(
      ms,
      "lv_pa",
      "i64",
      "l.shr",
      al_list(bv, sexp(al_sym("imm-i"), int64_t{3})),
      fx
    );
  } else {
    return al_cons(bv, ms);
  }
}

/// Build `ent-blk` (`() -> pre(dps)`), 4 KiB page-bounded `pre-blk` (zero YMM ops; checks `pok` before any broadcast so
/// short trips never dirty YMM and widened loads never cross an OS page boundary), `pf-blk` (routes `< lanes` page-tail
/// starts directly into `vp-nm` when `pno & plt`, else scalar `H`), and `init-blk` (vector broadcasts).
/// Returns `(list ent-blk pre-blk pf-blk init-blk ppvs vlim vb-op taken)`.
// local
[[nodiscard]] AlVal xa_air_opt_lv_ffi_i64_pre(auto ent_nm, auto pre_nm, auto pf_nm, auto ini_nm, auto vhdr_nm, auto vp_nm, int64_t lanes, auto lp, auto iv, auto spec, auto fx, auto mbase, auto lim, auto dps, auto taken) {
  const auto vty = al_list(al_sym("vec"), "i64", lanes);
  const auto mode = al_at_c<0>(spec);
  const auto kind = al_at_c<2>(spec);
  const auto rop = al_at_c<3>(spec);
  const auto aidx = al_at_c<5>(spec);
  const auto c = al_at_c<5>(iv);
  const auto span = al_fx_mul(lanes, c);
  const auto hps = xa_air_blk_params(al_vec_ref(al_at_c<0>(fx), al_at_c<0>(lp)));
  const auto rp = xa_air_opt_loop_name_vals(hps, fx, AlMap{}, taken);
  const auto pps = xa_air_opt_loop_ren_params(hps, al_head(rp), nullptr);
  const auto ppvs = xa_air_sroa_param_vars(pps, nullptr);
  const auto ms0 = xa_air_opt_loop_ms(al_tail(rp));
  const auto bcur = [&]() -> AlVal {
    if (al_truthy(al_at_c<2>(iv))) {
      return xa_air_opt_loop_emit(
        ms0,
        "lv_bc",
        "i64",
        "l.val.bits",
        al_list(al_nth(al_at_c<0>(iv), ppvs)),
        fx
      );
    } else {
      return al_cons(al_nth(al_at_c<0>(iv), ppvs), ms0);
    }
  }();
  const auto addr = xa_air_opt_lv_ffi_addr(mode, mbase, al_head(bcur), iv, al_tail(bcur), fx);
  const auto inpg = xa_air_opt_loop_emit(
    al_tail(addr),
    "lv_ip",
    "i64",
    "l.and",
    al_list(al_head(addr), sexp(al_sym("imm-i"), int64_t{4095})),
    fx
  );
  const auto pgrm = xa_air_opt_loop_emit(
    al_tail(inpg),
    "lv_pr",
    "i64",
    "l.sub",
    al_list(sexp(al_sym("imm-i"), int64_t{4096}), al_head(inpg)),
    fx
  );
  const auto pgiv = [&]() -> AlVal {
    if (al_truthy(al_at_c<2>(iv))) {
      return xa_air_opt_loop_emit(
        al_tail(pgrm),
        "lv_pi",
        "i64",
        "l.shl",
        al_list(al_head(pgrm), sexp(al_sym("imm-i"), int64_t{3})),
        fx
      );
    } else {
      return pgrm;
    }
  }();
  const auto addrp = xa_air_opt_loop_emit2(
    al_tail(pgiv),
    "lv_pe",
    "i64",
    "lv_pv",
    "b1",
    "l.add.ovf",
    al_list(al_head(bcur), al_head(pgiv)),
    fx
  );
  const auto pge = al_nth(int64_t{0}, addrp);
  const auto pzo = xa_air_opt_loop_emit(
    al_nth(int64_t{2}, addrp),
    "lv_pz",
    "i64",
    "l.zext",
    al_list(sexp(al_sym("imm-type"), "i64"), al_nth(int64_t{1}, addrp)),
    fx
  );
  const auto pno = xa_air_opt_loop_emit(
    al_tail(pzo),
    "lv_pn",
    "b1",
    "l.eq",
    al_list(al_head(pzo), sexp(al_sym("imm-i"), int64_t{0})),
    fx
  );
  const auto plt = xa_air_opt_loop_emit(al_tail(pno), "lv_pl", "b1", "l.lt", al_list(pge, lim), fx);
  const auto clim = xa_air_opt_loop_emit(
    al_tail(plt),
    "lv_cl",
    "i64",
    "l.select",
    al_list(al_head(plt), pge, lim),
    fx
  );
  const auto subr = xa_air_opt_loop_emit2(
    al_tail(clim),
    "lv_fl",
    "i64",
    "lv_fv",
    "b1",
    "l.sub.ovf",
    al_list(al_head(clim), al_list(al_sym("imm-i"), span)),
    fx
  );
  const auto vlim = al_nth(int64_t{0}, subr);
  const auto zov = xa_air_opt_loop_emit(
    al_nth(int64_t{2}, subr),
    "lv_zo",
    "i64",
    "l.zext",
    al_list(sexp(al_sym("imm-type"), "i64"), al_nth(int64_t{1}, subr)),
    fx
  );
  const auto nov = xa_air_opt_loop_emit(
    al_tail(zov),
    "lv_no",
    "b1",
    "l.eq",
    al_list(al_head(zov), sexp(al_sym("imm-i"), int64_t{0})),
    fx
  );
  const auto blt = xa_air_opt_loop_emit(
    al_tail(nov),
    "lv_bl",
    "b1",
    "l.le",
    al_list(al_head(bcur), vlim),
    fx
  );
  const auto pok = xa_air_opt_loop_all(al_list(al_head(pno), al_head(nov), al_head(blt)), al_tail(blt), fx);
  const auto ent_blk = xa_air_mk_blk(
    int64_t{-1},
    ent_nm,
    nullptr,
    std::vector<AlVal>{},
    xa_air_opt_loop_jump(al_list(al_sym("blk-ref"), pre_nm, dps)),
    nullptr
  );
  const auto pre_blk = xa_air_mk_blk(
    int64_t{-1},
    pre_nm,
    pps,
    xa_air_list_to_vec(al_reverse(al_at_c<0>(al_tail(pok)))),
    xa_air_mk_term(
      "br",
      al_list(
        al_head(pok),
        al_list(al_sym("blk-ref"), ini_nm, nullptr),
        al_list(al_sym("blk-ref"), pf_nm, nullptr)
      ),
      nullptr,
      nullptr
    ),
    nullptr
  );
  const auto fms0 = xa_air_opt_loop_ms(al_at_c<1>(al_tail(pok)));
  const auto peel_ok = xa_air_opt_loop_all(al_list(al_head(pno), al_head(plt)), fms0, fx);
  const auto pf_blk = xa_air_mk_blk(
    int64_t{-1},
    pf_nm,
    nullptr,
    xa_air_list_to_vec(al_reverse(al_at_c<0>(al_tail(peel_ok)))),
    xa_air_mk_term(
      "br",
      al_list(
        al_head(peel_ok),
        al_list(al_sym("blk-ref"), vp_nm, ppvs),
        al_list(al_sym("blk-ref"), al_at_c<5>(lp), ppvs)
      ),
      nullptr,
      nullptr
    ),
    nullptr
  );
  const auto ims0 = xa_air_opt_loop_ms(al_at_c<1>(al_tail(peel_ok)));
  const auto va0 = [&]() -> AlVal {
    if (al_eq(kind, al_sym("mm"))) {
      const auto ab = xa_air_opt_loop_emit(
        ims0,
        "lv_ab",
        "i64",
        "l.val.bits",
        al_list(al_nth(aidx, ppvs)),
        fx
      );
      const auto au = xa_air_opt_loop_emit(
        al_tail(ab),
        "lv_au",
        "i64",
        "l.sar",
        al_list(al_head(ab), sexp(al_sym("imm-i"), int64_t{3})),
        fx
      );
      return xa_air_opt_loop_emit(
        al_tail(au),
        "lv_vi",
        vty,
        "v.broadcast",
        al_list(al_list(al_sym("imm-type"), vty), al_head(au)),
        fx
      );
    } else {
      return xa_air_opt_loop_emit(
        ims0,
        "lv_vi",
        vty,
        "v.broadcast",
        al_list(
          al_list(al_sym("imm-type"), vty),
          al_list(al_sym("imm-i"), (al_equal(rop, "l.and") ? int64_t{-1} : int64_t{0}))
        ),
        fx
      );
    }
  }();
  const auto vb = xa_air_opt_loop_emit(
    al_tail(va0),
    "lv_vb",
    vty,
    "v.broadcast",
    al_list(
      al_list(al_sym("imm-type"), vty),
      sexp(al_sym("imm-i"), int64_t{1152921504606846976LL})
    ),
    fx
  );
  const auto vz = xa_air_opt_loop_emit(
    al_tail(vb),
    "lv_vz",
    vty,
    "v.broadcast",
    al_list(al_list(al_sym("imm-type"), vty), sexp(al_sym("imm-i"), int64_t{0})),
    fx
  );
  const auto ini_blk = xa_air_mk_blk(
    int64_t{-1},
    ini_nm,
    nullptr,
    xa_air_list_to_vec(al_reverse(al_at_c<0>(al_tail(vz)))),
    xa_air_opt_loop_jump(al_list(al_sym("blk-ref"), vhdr_nm, al_append(ppvs, al_list(al_head(va0), al_head(vz))))),
    nullptr
  );
  return al_list(
    ent_blk,
    pre_blk,
    pf_blk,
    ini_blk,
    ppvs,
    vlim,
    al_head(vb),
    al_at_c<1>(al_tail(vz))
  );
}

/// Emit one `lanes`-wide (`2` or `4`) page-chunked FFI `i64` reduction arm `(list blks taken ent-nm pre-nm vhdr-nm)`.
/// Emits `(v.zeroupper)` in `exit-blk` when `lanes == 4`. Keeps `(l.i64.to.ptr)` inside `body-blk` (ACR Rule P1 safe).
// local
[[nodiscard]] AlVal xa_air_opt_lv_ffi_i64_arm(auto pfx, int64_t lanes, auto lp, auto iv, auto spec, auto fx, [[maybe_unused]] auto dk, auto mbase, auto lim, auto dps, auto taken) {
  const auto vty = al_list(al_sym("vec"), "i64", lanes);
  const auto mode = al_at_c<0>(spec);
  const auto vop = al_at_c<4>(spec);
  const auto ent_nm = xa_air_opt_loop_fresh_blk(
    al_at_c<5>(lp),
    al_cat(pfx, "_n"),
    int64_t{0},
    al_at_c<1>(fx),
    taken
  );
  const auto pre_nm = xa_air_opt_loop_fresh_blk(
    al_at_c<5>(lp),
    al_cat(pfx, "_p"),
    int64_t{0},
    al_at_c<1>(fx),
    al_put(taken, ent_nm, true)
  );
  const auto pf_nm = xa_air_opt_loop_fresh_blk(
    al_at_c<5>(lp),
    al_cat(pfx, "_f"),
    int64_t{0},
    al_at_c<1>(fx),
    al_put(al_put(taken, ent_nm, true), pre_nm, true)
  );
  const auto tk_p = al_put(al_put(al_put(taken, ent_nm, true), pre_nm, true), pf_nm, true);
  const auto ini_nm = xa_air_opt_loop_fresh_blk(
    al_at_c<5>(lp),
    al_cat(pfx, "_i"),
    int64_t{0},
    al_at_c<1>(fx),
    tk_p
  );
  const auto vb_nm = xa_air_opt_loop_fresh_blk(
    al_at_c<5>(lp),
    al_cat(pfx, "_b"),
    int64_t{0},
    al_at_c<1>(fx),
    al_put(tk_p, ini_nm, true)
  );
  const auto ve_nm = xa_air_opt_loop_fresh_blk(
    al_at_c<5>(lp),
    al_cat(pfx, "_e"),
    int64_t{0},
    al_at_c<1>(fx),
    al_put(al_put(tk_p, ini_nm, true), vb_nm, true)
  );
  const auto vc_nm = xa_air_opt_loop_fresh_blk(
    al_at_c<5>(lp),
    al_cat(pfx, "_c"),
    int64_t{0},
    al_at_c<1>(fx),
    al_put(al_put(al_put(tk_p, ini_nm, true), vb_nm, true), ve_nm, true)
  );
  const auto vc2_nm = xa_air_opt_loop_fresh_blk(
    al_at_c<5>(lp),
    al_cat(pfx, "_d"),
    int64_t{0},
    al_at_c<1>(fx),
    al_put(al_put(al_put(al_put(tk_p, ini_nm, true), vb_nm, true), ve_nm, true), vc_nm, true)
  );
  const auto vp_nm = xa_air_opt_loop_fresh_blk(
    al_at_c<5>(lp),
    al_cat(pfx, "_r"),
    int64_t{0},
    al_at_c<1>(fx),
    al_put(al_put(al_put(al_put(al_put(tk_p, ini_nm, true), vb_nm, true), ve_nm, true), vc_nm, true), vc2_nm, true)
  );
  const auto vpb_nm = xa_air_opt_loop_fresh_blk(
    al_at_c<5>(lp),
    al_cat(pfx, "_s"),
    int64_t{0},
    al_at_c<1>(fx),
    al_put(al_put(al_put(al_put(al_put(al_put(tk_p, ini_nm, true), vb_nm, true), ve_nm, true), vc_nm, true), vc2_nm, true), vp_nm, true)
  );
  const auto tk0 = al_put(al_put(al_put(al_put(al_put(al_put(al_put(tk_p, ini_nm, true), vb_nm, true), ve_nm, true), vc_nm, true), vc2_nm, true), vp_nm, true), vpb_nm, true);
  const auto va_nm = xa_air_opt_licm_fresh("lv_fa", "_", int64_t{0}, al_at_c<2>(fx), tk0);
  const auto vo_nm = xa_air_opt_licm_fresh(
    "lv_fo",
    "_",
    int64_t{0},
    al_at_c<2>(fx),
    al_put(tk0, va_nm, true)
  );
  const auto tk1 = al_put(al_put(tk0, va_nm, true), vo_nm, true);
  const auto eps = al_list(al_list(va_nm, vty), al_list(vo_nm, vty));
  const auto vh_nm = xa_air_opt_loop_fresh_blk(al_at_c<5>(lp), "_vec", int64_t{0}, al_at_c<1>(fx), tk1);
  const auto pr = xa_air_opt_lv_ffi_i64_pre(
    ent_nm,
    pre_nm,
    pf_nm,
    ini_nm,
    vh_nm,
    vp_nm,
    lanes,
    lp,
    iv,
    spec,
    fx,
    mbase,
    lim,
    dps,
    al_put(tk1, vh_nm, true)
  );
  const auto vh = xa_air_opt_lv_mk_vhdr(
    lp,
    iv,
    fx,
    al_nth(int64_t{5}, pr),
    eps,
    vb_nm,
    ve_nm,
    al_nth(int64_t{7}, pr)
  );
  const auto ini_blk = xa_air_mk_blk(
    int64_t{-1},
    ini_nm,
    nullptr,
    xa_air_blk_insts(al_nth(int64_t{3}, pr)),
    xa_air_opt_loop_jump(
      al_list(
        al_sym("blk-ref"),
        al_nth(int64_t{1}, vh),
        al_nth(int64_t{2}, al_head(xa_air_term_args(xa_air_blk_term(al_nth(int64_t{3}, pr)))))
      )
    ),
    nullptr
  );
  const auto bms0 = xa_air_opt_loop_ms(al_nth(int64_t{5}, vh));
  const auto xv = al_nth(int64_t{4}, vh);
  const auto evars = al_nth(int64_t{3}, vh);
  const auto ld = [&]() -> AlVal {
    if (al_eq(mode, al_sym("idx"))) {
      const auto fp = xa_air_opt_loop_emit_a(
        bms0,
        "lv_fp",
        "ptr",
        "l.i64.to.ptr",
        al_list(mbase),
        sexp(sexp("cap", "ffi")),
        fx
      );
      const auto off = [&]() -> AlVal {
        if (al_truthy(al_at_c<2>(iv))) {
          return xa_air_opt_loop_emit(
            al_tail(fp),
            "lv_of",
            "i64",
            "l.sar",
            al_list(xv, sexp(al_sym("imm-i"), int64_t{3})),
            fx
          );
        } else {
          return al_cons(xv, al_tail(fp));
        }
      }();
      return xa_air_opt_loop_emit(
        al_tail(off),
        "lv_ld",
        vty,
        "v.load",
        al_list(al_list(al_sym("imm-type"), vty), al_head(fp), al_head(off)),
        fx
      );
    } else {
      const auto qp = [&]() -> AlVal {
        if (al_truthy(al_at_c<2>(iv))) {
          return xa_air_opt_loop_emit(
            bms0,
            "lv_qp",
            "i64",
            "l.shr",
            al_list(xv, sexp(al_sym("imm-i"), int64_t{3})),
            fx
          );
        } else {
          return al_cons(xv, bms0);
        }
      }();
      const auto fp = xa_air_opt_loop_emit_a(
        al_tail(qp),
        "lv_fp",
        "ptr",
        "l.i64.to.ptr",
        al_list(al_head(qp)),
        sexp(sexp("cap", "ffi")),
        fx
      );
      return xa_air_opt_loop_emit(
        al_tail(fp),
        "lv_ld",
        vty,
        "v.load",
        al_list(
          al_list(al_sym("imm-type"), vty),
          al_head(fp),
          sexp(al_sym("imm-i"), int64_t{0})
        ),
        fx
      );
    }
  }();
  const auto va2 = xa_air_opt_loop_emit(
    al_tail(ld),
    "lv_va",
    vty,
    vop,
    al_list(al_nth(int64_t{0}, evars), al_head(ld)),
    fx
  );
  const auto bt = xa_air_opt_loop_emit(
    al_tail(va2),
    "lv_bt",
    vty,
    "v.add",
    al_list(al_head(ld), al_nth(int64_t{6}, pr)),
    fx
  );
  const auto vo2 = xa_air_opt_loop_emit(
    al_tail(bt),
    "lv_vo",
    vty,
    "v.or",
    al_list(al_nth(int64_t{1}, evars), al_head(bt)),
    fx
  );
  const auto in = xa_air_opt_lv_step_iv(xv, iv, lanes, al_tail(vo2), fx);
  const auto bargs = xa_air_opt_l_fmm_put(
    al_nth(int64_t{2}, vh),
    al_at_c<0>(iv),
    al_head(in),
    int64_t{0},
    nullptr
  );
  const auto vbody = xa_air_mk_blk(
    int64_t{-1},
    vb_nm,
    nullptr,
    xa_air_list_to_vec(al_reverse(al_at_c<0>(al_tail(in)))),
    xa_air_opt_loop_jump(
      al_list(
        al_sym("blk-ref"),
        al_nth(int64_t{1}, vh),
        al_append(bargs, al_list(al_head(va2), al_head(vo2)))
      )
    ),
    nullptr
  );
  const auto ex = xa_air_opt_lv_ffi_i64_exit(
    ve_nm,
    vc_nm,
    vc2_nm,
    vp_nm,
    vpb_nm,
    pre_nm,
    lanes,
    lp,
    iv,
    al_nth(int64_t{4}, pr),
    mbase,
    lim,
    spec,
    vty,
    fx,
    al_at_c<1>(al_tail(in))
  );
  return al_list(
    al_append(al_list(
      al_nth(int64_t{0}, pr),
      al_nth(int64_t{1}, pr),
      al_nth(int64_t{2}, pr),
      ini_blk,
      al_nth(int64_t{0}, vh),
      vbody
    ), al_nth(int64_t{0}, ex)),
    al_nth(int64_t{1}, ex),
    ent_nm,
    pre_nm,
    al_nth(int64_t{1}, vh),
    vp_nm
  );
}

/// Emit `l.i64.to.ptr` with attrs into loop materialization state `ms`: returns `(var-op . next-ms)`.
// local
[[nodiscard]] AlVal xa_air_opt_loop_emit_a(auto ms, auto pfx, auto ty, auto op, auto args, auto attrs, auto fx) {
  const auto nm = xa_air_opt_licm_fresh(pfx, "_", int64_t{0}, al_at_c<2>(fx), al_at_c<1>(ms));
  const auto ins = xa_air_mk_inst(al_list(al_list(nm, ty)), op, args, nullptr, nullptr, attrs);
  return al_cons(al_list(al_sym("var"), nm), std::vector<AlVal>{
    al_cons(ins, al_at_c<0>(ms)),
    al_put(al_at_c<1>(ms), nm, true),
    al_at_c<2>(ms),
  });
}

/// Emit 2-block page-crossing scalar peel loop (`vp-nm` + `vpb-nm`): runs 1..(lanes-1) scalar iterations when a vector
/// page ends short of a 4 KiB boundary on unaligned starts, trapping cleanly via `H` on 61-bit overflow and immediately
/// re-entering `pre-nm` on the next 4 KiB page. Returns `(list vp-blk vpb-blk taken)`.
// local
[[nodiscard]] AlVal xa_air_opt_lv_ffi_i64_peel(auto vp_nm, auto vpb_nm, auto pre_nm, int64_t lanes, auto lp, auto iv, auto mbase, auto lim, auto spec, auto fx, auto taken) {
  const auto mode = al_at_c<0>(spec);
  const auto kind = al_at_c<2>(spec);
  const auto rop = al_at_c<3>(spec);
  const auto min_p = al_equal(al_at_c<4>(spec), "v.min");
  const auto aidx = al_at_c<5>(spec);
  const auto hps = xa_air_blk_params(al_vec_ref(al_at_c<0>(fx), al_at_c<0>(lp)));
  const auto rp = xa_air_opt_loop_name_vals(hps, fx, AlMap{}, taken);
  const auto pps = xa_air_opt_loop_ren_params(hps, al_head(rp), nullptr);
  const auto pvs = xa_air_sroa_param_vars(pps, nullptr);
  const auto ms0 = xa_air_opt_loop_ms(al_tail(rp));
  const auto piv = al_nth(al_at_c<0>(iv), pvs);
  const auto pbv = al_if(al_truthy(al_at_c<2>(iv)), [&]() { return xa_air_opt_loop_emit(ms0, "lv_pb", "i64", "l.val.bits", al_list(piv), fx); }, [&]() { return al_cons(piv, ms0); });
  const auto ld = [&]() -> AlVal {
    if (al_eq(mode, al_sym("idx"))) {
      const auto fp = xa_air_opt_loop_emit_a(
        al_tail(pbv),
        "lv_pf",
        "ptr",
        "l.i64.to.ptr",
        al_list(mbase),
        sexp(sexp("cap", "ffi")),
        fx
      );
      const auto off = [&]() -> AlVal {
        if (al_truthy(al_at_c<2>(iv))) {
          return xa_air_opt_loop_emit(
            al_tail(fp),
            "lv_po",
            "i64",
            "l.sar",
            al_list(al_head(pbv), sexp(al_sym("imm-i"), int64_t{3})),
            fx
          );
        } else {
          return al_cons(al_head(pbv), al_tail(fp));
        }
      }();
      return xa_air_opt_loop_emit(
        al_tail(off),
        "lv_pl",
        "i64",
        "l.loadx",
        al_list(
          sexp(al_sym("imm-type"), "i64"),
          al_head(fp),
          al_head(off),
          sexp(al_sym("imm-i"), int64_t{1}),
          sexp(al_sym("imm-i"), int64_t{0})
        ),
        fx
      );
    } else {
      const auto qp = [&]() -> AlVal {
        if (al_truthy(al_at_c<2>(iv))) {
          return xa_air_opt_loop_emit(
            al_tail(pbv),
            "lv_pq",
            "i64",
            "l.shr",
            al_list(al_head(pbv), sexp(al_sym("imm-i"), int64_t{3})),
            fx
          );
        } else {
          return al_cons(al_head(pbv), al_tail(pbv));
        }
      }();
      const auto fp = xa_air_opt_loop_emit_a(
        al_tail(qp),
        "lv_pf",
        "ptr",
        "l.i64.to.ptr",
        al_list(al_head(qp)),
        sexp(sexp("cap", "ffi")),
        fx
      );
      return xa_air_opt_loop_emit(
        al_tail(fp),
        "lv_pl",
        "i64",
        "l.load",
        al_list(sexp(al_sym("imm-type"), "i64"), al_head(fp), sexp(al_sym("imm-i"), int64_t{0})),
        fx
      );
    }
  }();
  const auto bt = xa_air_opt_loop_emit(
    al_tail(ld),
    "lv_pt",
    "i64",
    "l.add",
    al_list(al_head(ld), sexp(al_sym("imm-i"), int64_t{1152921504606846976LL})),
    fx
  );
  const auto bm = xa_air_opt_loop_emit(
    al_tail(bt),
    "lv_pm",
    "i64",
    "l.and",
    al_list(al_head(bt), sexp(al_sym("imm-i"), int64_t{-2305843009213693952LL})),
    fx
  );
  const auto pok = xa_air_opt_loop_emit(
    al_tail(bm),
    "lv_pk",
    "b1",
    "l.eq",
    al_list(al_head(bm), sexp(al_sym("imm-i"), int64_t{0})),
    fx
  );
  const auto vp_blk = xa_air_mk_blk(
    int64_t{-1},
    vp_nm,
    pps,
    xa_air_list_to_vec(al_reverse(al_at_c<0>(al_tail(pok)))),
    xa_air_mk_term(
      "br",
      al_list(
        al_head(pok),
        al_list(al_sym("blk-ref"), vpb_nm, nullptr),
        al_list(al_sym("blk-ref"), al_at_c<5>(lp), pvs)
      ),
      nullptr,
      nullptr
    ),
    nullptr
  );
  const auto bms0 = xa_air_opt_loop_ms(al_at_c<1>(al_tail(pok)));
  const auto v8 = xa_air_opt_loop_emit(
    bms0,
    "lv_p8",
    "i64",
    "l.shl",
    al_list(al_head(ld), sexp(al_sym("imm-i"), int64_t{3})),
    fx
  );
  const auto ab = xa_air_opt_loop_emit(
    al_tail(v8),
    "lv_pa",
    "i64",
    "l.val.bits",
    al_list(al_nth(aidx, pvs)),
    fx
  );
  const auto ac = [&]() -> AlVal {
    if (al_eq(kind, al_sym("mm"))) {
      return xa_air_opt_lv_sc_imm(min_p, al_head(v8), al_head(ab), al_tail(ab), fx);
    } else {
      return xa_air_opt_loop_emit(
        al_tail(ab),
        "lv_pc",
        "i64",
        rop,
        al_list(al_head(ab), al_head(v8)),
        fx
      );
    }
  }();
  const auto af = xa_air_opt_loop_emit(
    al_tail(ac),
    "lv_pw",
    "val",
    "l.fix.word",
    al_list(al_head(ac)),
    fx
  );
  const auto in1 = xa_air_opt_lv_step_iv(al_head(pbv), iv, int64_t{1}, al_tail(af), fx);
  const auto pargs1 = xa_air_opt_l_fmm_put(
    xa_air_opt_l_fmm_put(pvs, aidx, al_head(af), int64_t{0}, nullptr),
    al_at_c<0>(iv),
    al_head(in1),
    int64_t{0},
    nullptr
  );
  const auto bv1 = [&]() -> AlVal {
    if (al_truthy(al_at_c<2>(iv))) {
      return xa_air_opt_loop_emit(
        al_tail(in1),
        "lv_px",
        "i64",
        "l.val.bits",
        al_list(al_head(in1)),
        fx
      );
    } else {
      return al_cons(al_head(in1), al_tail(in1));
    }
  }();
  const auto ad1 = xa_air_opt_lv_ffi_addr(mode, mbase, al_head(bv1), iv, al_tail(bv1), fx);
  const auto ip1 = xa_air_opt_loop_emit(
    al_tail(ad1),
    "lv_pi",
    "i64",
    "l.and",
    al_list(al_head(ad1), sexp(al_sym("imm-i"), int64_t{4095})),
    fx
  );
  const auto near = xa_air_opt_loop_emit(
    al_tail(ip1),
    "lv_pn",
    "b1",
    "l.gt",
    al_list(
      al_head(ip1),
      al_list(al_sym("imm-i"), al_fx_sub(int64_t{4096}, al_fx_mul(lanes, int64_t{8})))
    ),
    fx
  );
  const auto more = xa_air_opt_loop_emit(
    al_tail(near),
    "lv_pr",
    "b1",
    "l.lt",
    al_list(al_head(bv1), lim),
    fx
  );
  const auto stay = xa_air_opt_loop_all(al_list(al_head(near), al_head(more)), al_tail(more), fx);
  const auto vpb_blk = xa_air_mk_blk(
    int64_t{-1},
    vpb_nm,
    nullptr,
    xa_air_list_to_vec(al_reverse(al_at_c<0>(al_tail(stay)))),
    xa_air_mk_term(
      "br",
      al_list(
        al_head(stay),
        al_list(al_sym("blk-ref"), vp_nm, pargs1),
        al_list(al_sym("blk-ref"), pre_nm, pargs1)
      ),
      nullptr,
      nullptr
    ),
    nullptr
  );
  return al_list(vp_blk, vpb_blk, al_at_c<1>(al_tail(stay)));
}

/// Horizontal reduction + 61-bit overflow replay check + `v.zeroupper` (when `lanes == 4`) + 4 KiB page-continuation
/// (`vc-nm`/`vc2-nm`) and page-crossing scalar peel (`vp-nm`/`vpb-nm`): returns `(list blks taken)`.
// local
[[nodiscard]] AlVal xa_air_opt_lv_ffi_i64_exit(auto ve_nm, auto vc_nm, auto vc2_nm, auto vp_nm, auto vpb_nm, auto pre_nm, int64_t lanes, auto lp, auto iv, auto ppvs, auto mbase, auto lim, auto spec, auto vty, auto fx, auto taken) {
  const auto mode = al_at_c<0>(spec);
  const auto kind = al_at_c<2>(spec);
  const auto rop = al_at_c<3>(spec);
  const auto vop = al_at_c<4>(spec);
  const auto min_p = al_equal(vop, "v.min");
  const auto aidx = al_at_c<5>(spec);
  const auto vty2 = al_list(al_sym("vec"), "i64", int64_t{2});
  const auto hps = xa_air_blk_params(al_vec_ref(al_at_c<0>(fx), al_at_c<0>(lp)));
  const auto r = xa_air_opt_loop_name_vals(hps, fx, AlMap{}, taken);
  const auto eps0 = xa_air_opt_loop_ren_params(hps, al_head(r), nullptr);
  const auto hvs = xa_air_sroa_param_vars(eps0, nullptr);
  const auto va_n = xa_air_opt_licm_fresh("lv_ea", "_", int64_t{0}, al_at_c<2>(fx), al_tail(r));
  const auto vo_n = xa_air_opt_licm_fresh(
    "lv_eo",
    "_",
    int64_t{0},
    al_at_c<2>(fx),
    al_put(al_tail(r), va_n, true)
  );
  const auto tk2 = al_put(al_put(al_tail(r), va_n, true), vo_n, true);
  const auto epx = al_list(al_list(va_n, vty), al_list(vo_n, vty));
  const auto ms0 = xa_air_opt_loop_ms(tk2);
  const auto al = [&]() -> AlVal {
    if (lanes == int64_t{4}) {
      return xa_air_opt_loop_emit(
        ms0,
        "lv_al",
        vty2,
        "v.extract",
        al_list(
          al_list(al_sym("imm-type"), vty2),
          al_list(al_sym("var"), va_n),
          sexp(al_sym("imm-i"), int64_t{0})
        ),
        fx
      );
    } else {
      return al_cons(al_list(al_sym("var"), va_n), ms0);
    }
  }();
  const auto ar = [&]() -> AlVal {
    if (lanes == int64_t{4}) {
      return xa_air_opt_loop_emit(
        al_tail(al),
        "lv_ah",
        vty2,
        "v.extract",
        al_list(
          al_list(al_sym("imm-type"), vty2),
          al_list(al_sym("var"), va_n),
          sexp(al_sym("imm-i"), int64_t{1})
        ),
        fx
      );
    } else {
      return al_cons(nullptr, al_tail(al));
    }
  }();
  const auto ol = [&]() -> AlVal {
    if (lanes == int64_t{4}) {
      return xa_air_opt_loop_emit(
        al_tail(ar),
        "lv_ol",
        vty2,
        "v.extract",
        al_list(
          al_list(al_sym("imm-type"), vty2),
          al_list(al_sym("var"), vo_n),
          sexp(al_sym("imm-i"), int64_t{0})
        ),
        fx
      );
    } else {
      return al_cons(al_list(al_sym("var"), vo_n), al_tail(ar));
    }
  }();
  const auto or1 = [&]() -> AlVal {
    if (lanes == int64_t{4}) {
      return xa_air_opt_loop_emit(
        al_tail(ol),
        "lv_oh",
        vty2,
        "v.extract",
        al_list(
          al_list(al_sym("imm-type"), vty2),
          al_list(al_sym("var"), vo_n),
          sexp(al_sym("imm-i"), int64_t{1})
        ),
        fx
      );
    } else {
      return al_cons(nullptr, al_tail(ol));
    }
  }();
  const auto ms1 = [&]() -> AlVal {
    if (lanes == int64_t{4}) {
      return std::vector<AlVal>{
        al_cons(xa_air_mk_inst(nullptr, "v.zeroupper", nullptr, nullptr, nullptr, nullptr), al_at_c<0>(al_tail(or1))),
        al_at_c<1>(al_tail(or1)),
        al_at_c<2>(al_tail(or1)),
      };
    } else {
      return al_tail(or1);
    }
  }();
  const auto ah = al_if((lanes == int64_t{4}), [&]() { return xa_air_opt_loop_emit(ms1, "lv_a2", vty2, vop, al_list(al_head(al), al_head(ar)), fx); }, [&]() { return al_cons(al_head(al), ms1); });
  const auto oh = [&]() -> AlVal {
    if (lanes == int64_t{4}) {
      return xa_air_opt_loop_emit(
        al_tail(ah),
        "lv_o2",
        vty2,
        "v.or",
        al_list(al_head(ol), al_head(or1)),
        fx
      );
    } else {
      return al_cons(al_head(ol), al_tail(ah));
    }
  }();
  const auto e0 = xa_air_opt_loop_emit(
    al_tail(oh),
    "lv_e0",
    "i64",
    "v.extract",
    al_list(sexp(al_sym("imm-type"), "i64"), al_head(ah), sexp(al_sym("imm-i"), int64_t{0})),
    fx
  );
  const auto e1 = xa_air_opt_loop_emit(
    al_tail(e0),
    "lv_e1",
    "i64",
    "v.extract",
    al_list(sexp(al_sym("imm-type"), "i64"), al_head(ah), sexp(al_sym("imm-i"), int64_t{1})),
    fx
  );
  const auto rd = [&]() -> AlVal {
    if (al_eq(kind, al_sym("mm"))) {
      return xa_air_opt_lv_sc_imm(min_p, al_head(e0), al_head(e1), al_tail(e1), fx);
    } else {
      return xa_air_opt_loop_emit(
        al_tail(e1),
        "lv_rd",
        "i64",
        rop,
        al_list(al_head(e0), al_head(e1)),
        fx
      );
    }
  }();
  const auto r8 = xa_air_opt_loop_emit(
    al_tail(rd),
    "lv_r8",
    "i64",
    "l.shl",
    al_list(al_head(rd), sexp(al_sym("imm-i"), int64_t{3})),
    fx
  );
  const auto ab = xa_air_opt_loop_emit(
    al_tail(r8),
    "lv_ab",
    "i64",
    "l.val.bits",
    al_list(al_nth(aidx, hvs)),
    fx
  );
  const auto ac = [&]() -> AlVal {
    if (al_eq(kind, al_sym("mm"))) {
      return xa_air_opt_lv_sc_imm(min_p, al_head(r8), al_head(ab), al_tail(ab), fx);
    } else {
      return xa_air_opt_loop_emit(
        al_tail(ab),
        "lv_ac",
        "i64",
        rop,
        al_list(al_head(ab), al_head(r8)),
        fx
      );
    }
  }();
  const auto af = xa_air_opt_loop_emit(
    al_tail(ac),
    "lv_af",
    "val",
    "l.fix.word",
    al_list(al_head(ac)),
    fx
  );
  const auto rem_args = xa_air_opt_l_fmm_put(hvs, aidx, al_head(af), int64_t{0}, nullptr);
  const auto o0 = xa_air_opt_loop_emit(
    al_tail(af),
    "lv_o0",
    "i64",
    "v.extract",
    al_list(sexp(al_sym("imm-type"), "i64"), al_head(oh), sexp(al_sym("imm-i"), int64_t{0})),
    fx
  );
  const auto o1 = xa_air_opt_loop_emit(
    al_tail(o0),
    "lv_o1",
    "i64",
    "v.extract",
    al_list(sexp(al_sym("imm-type"), "i64"), al_head(oh), sexp(al_sym("imm-i"), int64_t{1})),
    fx
  );
  const auto oo = xa_air_opt_loop_emit(
    al_tail(o1),
    "lv_oo",
    "i64",
    "l.or",
    al_list(al_head(o0), al_head(o1)),
    fx
  );
  const auto om = xa_air_opt_loop_emit(
    al_tail(oo),
    "lv_om",
    "i64",
    "l.and",
    al_list(al_head(oo), sexp(al_sym("imm-i"), int64_t{-2305843009213693952LL})),
    fx
  );
  const auto ok = xa_air_opt_loop_emit(
    al_tail(om),
    "lv_ok",
    "b1",
    "l.eq",
    al_list(al_head(om), sexp(al_sym("imm-i"), int64_t{0})),
    fx
  );
  const auto ve_blk = xa_air_mk_blk(
    int64_t{-1},
    ve_nm,
    al_append(eps0, epx),
    xa_air_list_to_vec(al_reverse(al_at_c<0>(al_tail(ok)))),
    xa_air_mk_term(
      "br",
      al_list(
        al_head(ok),
        al_list(al_sym("blk-ref"), vc_nm, nullptr),
        al_list(al_sym("blk-ref"), al_at_c<5>(lp), ppvs)
      ),
      nullptr,
      nullptr
    ),
    nullptr
  );
  const auto cms0 = xa_air_opt_loop_ms(al_at_c<1>(al_tail(ok)));
  const auto bnx = [&]() -> AlVal {
    if (al_truthy(al_at_c<2>(iv))) {
      return xa_air_opt_loop_emit(
        cms0,
        "lv_bn",
        "i64",
        "l.val.bits",
        al_list(al_nth(al_at_c<0>(iv), rem_args)),
        fx
      );
    } else {
      return al_cons(al_nth(al_at_c<0>(iv), rem_args), cms0);
    }
  }();
  const auto amr = xa_air_opt_loop_emit(
    al_tail(bnx),
    "lv_mr",
    "b1",
    "l.lt",
    al_list(al_head(bnx), lim),
    fx
  );
  const auto vc_blk = xa_air_mk_blk(
    int64_t{-1},
    vc_nm,
    nullptr,
    xa_air_list_to_vec(al_reverse(al_at_c<0>(al_tail(amr)))),
    xa_air_mk_term(
      "br",
      al_list(
        al_head(amr),
        al_list(al_sym("blk-ref"), vc2_nm, nullptr),
        al_list(al_sym("blk-ref"), al_at_c<5>(lp), rem_args)
      ),
      nullptr,
      nullptr
    ),
    nullptr
  );
  const auto c2ms0 = xa_air_opt_loop_ms(al_at_c<1>(al_tail(amr)));
  const auto anx = xa_air_opt_lv_ffi_addr(mode, mbase, al_head(bnx), iv, c2ms0, fx);
  const auto amk = xa_air_opt_loop_emit(
    al_tail(anx),
    "lv_am",
    "i64",
    "l.and",
    al_list(al_head(anx), sexp(al_sym("imm-i"), int64_t{4095})),
    fx
  );
  const auto ap0 = xa_air_opt_loop_emit(
    al_tail(amk),
    "lv_a0",
    "b1",
    "l.eq",
    al_list(al_head(amk), sexp(al_sym("imm-i"), int64_t{0})),
    fx
  );
  const auto vc2_blk = xa_air_mk_blk(
    int64_t{-1},
    vc2_nm,
    nullptr,
    xa_air_list_to_vec(al_reverse(al_at_c<0>(al_tail(ap0)))),
    xa_air_mk_term(
      "br",
      al_list(
        al_head(ap0),
        al_list(al_sym("blk-ref"), pre_nm, rem_args),
        al_list(al_sym("blk-ref"), vp_nm, rem_args)
      ),
      nullptr,
      nullptr
    ),
    nullptr
  );
  const auto pl = xa_air_opt_lv_ffi_i64_peel(
    vp_nm,
    vpb_nm,
    pre_nm,
    lanes,
    lp,
    iv,
    mbase,
    lim,
    spec,
    fx,
    al_at_c<1>(al_tail(ap0))
  );
  return al_list(
    al_list(ve_blk, vc_blk, vc2_blk, al_nth(int64_t{0}, pl), al_nth(int64_t{1}, pl)),
    al_nth(int64_t{2}, pl)
  );
}

/// Entry: vectorize raw-pointer FFI `i64` sum/bitwise/min/max loop inside `"lv-bce-fh"` fast clone behind `lv-avx2`.
[[nodiscard]] AlVal xa_air_opt_lv_try_ffi_i64_red(auto fn, auto fx, auto lp, auto iv) {
  const auto spec = xa_air_opt_lv_match_ffi_i64_red(lp, iv, fx);
  if (al_is_null(spec)) {
    return nullptr;
  } else {
    const auto dk = xa_air_opt_loop_disp(lp, fx, AlMap{});
    const auto am = al_at_c<2>(dk);
    const auto ms0 = xa_air_opt_loop_ms(al_at_c<3>(dk));
    const auto dps = xa_air_sroa_param_vars(al_at_c<1>(dk), nullptr);
    const auto mlim = xa_air_opt_loop_mat(al_at_c<4>(iv), lp, fx, am, ms0, int64_t{0});
    const auto mbase = [&]() -> AlVal {
      if (al_is_null(mlim)) {
        return nullptr;
      } else if (al_eq(al_at_c<0>(spec), al_sym("ptr"))) {
        return al_cons(nullptr, al_tail(mlim));
      } else {
        return xa_air_opt_loop_mat(al_at_c<1>(spec), lp, fx, am, al_tail(mlim), int64_t{0});
      }
    }();
    if (al_is_null(mbase)) {
      return nullptr;
    } else {
      const auto tk0 = al_at_c<1>(al_tail(mbase));
      const auto sel_nm = xa_air_opt_loop_fresh_blk(al_at_c<5>(lp), "_fs", int64_t{0}, al_at_c<1>(fx), tk0);
      const auto arm4 = xa_air_opt_lv_ffi_i64_arm(
        "_f4",
        int64_t{4},
        lp,
        iv,
        spec,
        fx,
        dk,
        al_head(mbase),
        al_head(mlim),
        dps,
        al_put(tk0, sel_nm, true)
      );
      const auto arm2 = xa_air_opt_lv_ffi_i64_arm(
        "_f2",
        int64_t{2},
        lp,
        iv,
        spec,
        fx,
        dk,
        al_head(mbase),
        al_head(mlim),
        dps,
        al_nth(int64_t{1}, arm4)
      );
      const auto sel = xa_air_opt_lv_avx2_sel(
        sel_nm,
        al_nth(int64_t{2}, arm4),
        al_nth(int64_t{2}, arm2),
        al_nth(int64_t{1}, arm2),
        fx
      );
      const auto dblk = xa_air_opt_loop_disp_blk(
        dk,
        al_tail(mbase),
        xa_air_opt_loop_jump(al_list(al_sym("blk-ref"), sel_nm, nullptr))
      );
      const auto nfn = xa_air_opt_lv_avx2_eff(
        xa_air_opt_loop_assemble(
          fn,
          fx,
          lp,
          AlMap{},
          al_cons(dblk, al_cons(al_head(sel), al_append(al_nth(int64_t{0}, arm4), al_nth(int64_t{0}, arm2)))),
          al_at_c<0>(dk)
        )
      );
      return al_cons(nfn, al_list(
        al_nth(int64_t{3}, arm4),
        al_nth(int64_t{4}, arm4),
        al_nth(int64_t{5}, arm4),
        al_nth(int64_t{3}, arm2),
        al_nth(int64_t{4}, arm2),
        al_nth(int64_t{5}, arm2)
      ));
    }
  }
}

/// Collect defined SSA names (`cdefs`) and `(l.val.bits pv)` definitions (`vbm`: `wp -> pv`) across cloned blocks `blks`.
// local
[[nodiscard]] AlVal xa_air_opt_ffi_base_scan_is(std::vector<AlVal> iv, int64_t i, int64_t n, auto cdefs, auto vbm) {
  if (i >= n) {
    return al_cons(cdefs, vbm);
  } else {
    const auto ins = al_vec_ref(iv, i);
    const auto ds = xa_air_inst_dsts(ins);
    const auto one = (al_is_pair(ds) && al_is_null(al_tail(ds)));
    const auto d0 = al_if(al_truthy(one), [&]() { return xa_air_v_dst_name(al_head(ds)); }, [&]() { return nullptr; });
    const auto cd1 = al_if(al_truthy(one), [&]() { return al_put(cdefs, d0, true); }, [&]() { return cdefs; });
    const auto as = xa_air_inst_args(ins);
    const auto vb1 = [&]() -> AlVal {
      if (al_truthy(one) &&
        al_equal(al_str(xa_air_inst_op(ins)), "l.val.bits") &&
        al_is_pair(as) &&
        al_is_null(al_tail(as)) &&
        al_eq(xa_air_v_op_tag(al_head(as)), al_sym("var"))) {
        return al_put(vbm, d0, xa_air_v_op_arg1(al_head(as)));
      } else {
        return vbm;
      }
    }();
    return xa_air_opt_ffi_base_scan_is(iv, al_fx_add(i, int64_t{1}), n, cd1, vb1);
  }
}

/// Record block parameter names into `cdefs` (SSA names defined inside the cloned loop).
// local
[[nodiscard]] AlVal xa_air_opt_ffi_base_scan_ps(auto ps, auto cdefs) {
  if (al_is_null(ps)) {
    return cdefs;
  } else {
    return xa_air_opt_ffi_base_scan_ps(
      al_tail(ps),
      al_put(cdefs, xa_air_v_param_name(al_head(ps)), true)
    );
  }
}

/// Scan all cloned blocks `blks` to populate `(cdefs . vbm)`.
// local
[[nodiscard]] AlVal xa_air_opt_ffi_base_scan_blks(auto blks, auto cdefs, auto vbm) {
  if (al_is_null(blks)) {
    return al_cons(cdefs, vbm);
  } else {
    const auto b = al_head(blks);
    const auto iv = xa_air_blk_insts(b);
    const auto cd0 = xa_air_opt_ffi_base_scan_ps(xa_air_blk_params(b), cdefs);
    const auto r = xa_air_opt_ffi_base_scan_is(iv, int64_t{0}, al_len(iv), cd0, vbm);
    return xa_air_opt_ffi_base_scan_blks(al_tail(blks), al_head(r), al_tail(r));
  }
}

/// True when `pv` is explicitly tag-0 fixnum-checked in `fcks` (on `d1`'s `fh` arm): `'fix` always checks `(pv & 7) == 0`;
/// `'pos`/`'sum` only check `(pv & 7) == 0` when `need-fix-p` (`(cdr ws0)`) is truthy in `xa-air-opt-loop-ffi-mat-wp`.
// local
[[nodiscard]] AlVal xa_air_opt_ffi_base_fcks_p(auto pv, auto fcks, auto fx) {
  if (al_is_null(fcks)) {
    return nullptr;
  } else {
    const auto fc = al_head(fcks);
    const auto k = al_nth(int64_t{0}, fc);
    const auto ws0 = al_if((al_eq(k, al_sym("fix")) || al_eq(k, al_sym("pos")) || al_eq(k, al_sym("sum"))), [&]() { return al_nth(int64_t{3}, fc); }, [&]() { return nullptr; });
    const auto ws = al_if((al_is_pair(ws0) && (al_eq(k, al_sym("fix")) || al_truthy(al_tail(ws0)))), [&]() { return ws0; }, [&]() { return nullptr; });
    const auto op = al_if(al_is_pair(ws), [&]() { return al_head(ws); }, [&]() { return nullptr; });
    const auto vn = al_if((al_is_pair(op) && al_eq(al_head(op), al_sym("var"))), [&]() { return al_nth(int64_t{1}, op); }, [&]() { return nullptr; });
    const auto di = al_if(((!al_is_null(vn)) && (!(al_equal(vn, pv)))), [&]() { return xa_air_opt_loop_def(vn, fx); }, [&]() { return nullptr; });
    const auto src = [&]() -> AlVal {
      if ((!al_is_null(di)) &&
        al_equal(al_str(xa_air_inst_op(di)), "l.val.bits") &&
        al_is_pair(xa_air_inst_args(di)) &&
        al_eq(xa_air_v_op_tag(al_head(xa_air_inst_args(di))), al_sym("var"))) {
        return xa_air_v_op_arg1(al_head(xa_air_inst_args(di)));
      } else {
        return nullptr;
      }
    }();
    if (al_equal(vn, pv) || al_equal(src, pv)) {
      return true;
    } else {
      return xa_air_opt_ffi_base_fcks_p(pv, al_tail(fcks), fx);
    }
  }
}

/// Resolve outer loop-invariant proven-nonptr `val` base `pv` for `(l.shr wp (i 3))`, else nil.
// local
[[nodiscard]] AlVal xa_air_opt_ffi_base_pv(auto ins, auto cdefs, auto vbm, auto fcks, auto fx) {
  const auto ds = xa_air_inst_dsts(ins);
  const auto as = xa_air_inst_args(ins);
  if (!(al_equal(al_str(xa_air_inst_op(ins)), "l.shr") &&
    al_is_pair(ds) &&
    al_is_null(al_tail(ds)) &&
    al_equal(al_str(xa_air_v_param_type(al_head(ds))), "i64") &&
    al_is_null(xa_air_inst_facts(ins)) &&
    al_is_pair(as) &&
    al_is_pair(al_tail(as)) &&
    al_is_null(al_tail(al_tail(as))) &&
    al_eq(xa_air_v_op_tag(al_head(as)), al_sym("var")) &&
    al_equal(al_nth(int64_t{1}, as), sexp(al_sym("imm-i"), int64_t{3})))) {
    return nullptr;
  } else {
    const auto wp = xa_air_v_op_arg1(al_head(as));
    const auto pv0 = al_get(vbm, wp);
    const auto pv = [&]() -> AlVal {
      if (!al_is_null(pv0)) {
        return pv0;
      } else {
        const auto di = al_if(al_has(cdefs, wp), [&]() { return nullptr; }, [&]() { return xa_air_opt_loop_def(wp, fx); });
        if ((!al_is_null(di)) &&
          al_equal(al_str(xa_air_inst_op(di)), "l.val.bits") &&
          al_is_pair(xa_air_inst_args(di)) &&
          al_eq(xa_air_v_op_tag(al_head(xa_air_inst_args(di))), al_sym("var"))) {
          return xa_air_v_op_arg1(al_head(xa_air_inst_args(di)));
        } else {
          return nullptr;
        }
      }
    }();
    if (al_is_str(pv) &&
      (!(al_has(cdefs, pv))) &&
      (al_truthy(xa_air_opt_licm_nonptr_facts_p(xa_air_opt_licm_facts_of(pv, al_at_c<2>(fx)))) ||
        al_truthy(xa_air_opt_ffi_base_fcks_p(pv, fcks, fx)))) {
      return pv;
    } else {
      return nullptr;
    }
  }
}

/// Hoist up to 4 loop-invariant `(l.shr (l.val.bits pv) 3)` bases into `d1` and rewrite every occurrence in `cblks`.
// local
[[nodiscard]] AlVal xa_air_opt_ffi_base_rw_is(std::vector<AlVal> iv, int64_t i, int64_t n, auto cdefs, auto vbm, auto fcks, auto fx, auto fn, auto hm, auto d1rev, auto tk, auto acc, auto chg) {
  if (i >= n) {
    return al_list(
      al_if(al_truthy(chg), [&]() { return xa_air_list_to_vec(al_reverse(acc)); }, [&]() { return iv; }),
      hm,
      d1rev,
      tk,
      chg
    );
  } else {
    const auto ins = al_vec_ref(iv, i);
    const auto pv = xa_air_opt_ffi_base_pv(ins, cdefs, vbm, fcks, fx);
    const auto hit = al_if(al_is_null(pv), [&]() { return nullptr; }, [&]() { return al_get(hm, pv); });
    const auto can_add = ((!al_is_null(pv)) && al_is_null(hit) && (al_len(hm) < int64_t{4}));
    if (al_is_null(hit) && (!al_truthy(can_add))) {
      return xa_air_opt_ffi_base_rw_is(
        iv,
        al_fx_add(i, int64_t{1}),
        n,
        cdefs,
        vbm,
        fcks,
        fx,
        fn,
        hm,
        d1rev,
        tk,
        al_if(al_truthy(chg), [&]() { return al_cons(ins, acc); }, [&]() { return acc; }),
        chg
      );
    } else {
      const auto fw = al_if(al_truthy(can_add), [&]() { return xa_air_opt_loop_fresh_blk("lv_fw", "", int64_t{0}, xa_air_fn_valtbl(fn), tk); }, [&]() { return nullptr; });
      const auto tk1 = al_if(al_truthy(can_add), [&]() { return al_put(tk, fw, true); }, [&]() { return tk; });
      const auto fb = al_if(al_truthy(can_add), [&]() { return xa_air_opt_loop_fresh_blk("lv_fb", "", int64_t{0}, xa_air_fn_valtbl(fn), tk1); }, [&]() { return hit; });
      const auto tk2 = al_if(al_truthy(can_add), [&]() { return al_put(tk1, fb, true); }, [&]() { return tk; });
      const auto hm1 = al_if(al_truthy(can_add), [&]() { return al_put(hm, pv, fb); }, [&]() { return hm; });
      const auto d1r1 = [&]() -> AlVal {
        if (al_truthy(can_add)) {
          return al_cons(xa_air_mk_inst(
            al_list(al_list(fb, "i64")),
            "l.shr",
            al_list(al_list(al_sym("var"), fw), sexp(al_sym("imm-i"), int64_t{3})),
            nullptr,
            nullptr,
            nullptr
          ), al_cons(xa_air_mk_inst(
            al_list(al_list(fw, "i64")),
            "l.val.bits",
            al_list(al_list(al_sym("var"), pv)),
            nullptr,
            nullptr,
            nullptr
          ), d1rev));
        } else {
          return d1rev;
        }
      }();
      const auto nins = xa_air_mk_inst(
        xa_air_inst_dsts(ins),
        "l.add",
        al_list(al_list(al_sym("var"), fb), sexp(al_sym("imm-i"), int64_t{0})),
        nullptr,
        xa_air_inst_src(ins),
        xa_air_inst_attrs(ins)
      );
      const auto acc0 = al_if(al_truthy(chg), [&]() { return acc; }, [&]() { return xa_air_opt_gvn_prefix(iv, int64_t{0}, i, nullptr); });
      return xa_air_opt_ffi_base_rw_is(
        iv,
        al_fx_add(i, int64_t{1}),
        n,
        cdefs,
        vbm,
        fcks,
        fx,
        fn,
        hm1,
        d1r1,
        tk2,
        al_cons(nins, acc0),
        true
      );
    }
  }
}

/// Rewrite every cloned block in `blks`, hoisting loop-invariant FFI base untags into `d1rev`.
// local
[[nodiscard]] AlVal xa_air_opt_ffi_base_rw_blks(auto blks, auto cdefs, auto vbm, auto fcks, auto fx, auto fn, auto hm, auto d1rev, auto tk, auto acc) {
  if (al_is_null(blks)) {
    return al_cons(al_reverse(acc), al_reverse(d1rev));
  } else {
    const auto b = al_head(blks);
    const auto iv = xa_air_blk_insts(b);
    const auto r = xa_air_opt_ffi_base_rw_is(
      iv,
      int64_t{0},
      al_len(iv),
      cdefs,
      vbm,
      fcks,
      fx,
      fn,
      hm,
      d1rev,
      tk,
      nullptr,
      nullptr
    );
    const auto nb = [&]() -> AlVal {
      if (al_truthy(al_nth(int64_t{4}, r))) {
        return xa_air_mk_blk(
          xa_air_blk_id(b),
          xa_air_blk_name(b),
          xa_air_blk_params(b),
          al_nth(int64_t{0}, r),
          xa_air_blk_term(b),
          xa_air_blk_attrs(b)
        );
      } else {
        return b;
      }
    }();
    return xa_air_opt_ffi_base_rw_blks(
      al_tail(blks),
      cdefs,
      vbm,
      fcks,
      fx,
      fn,
      al_nth(int64_t{1}, r),
      al_nth(int64_t{2}, r),
      al_nth(int64_t{3}, r),
      al_cons(nb, acc)
    );
  }
}

/// Hoist loop-invariant FFI pointer untags `(l.shr (l.val.bits pv) 3)` out of `_lf` clones into dispatch `d1`.
/// Keeps `(l.i64.to.ptr base) (cap ffi)` local beside each load so `--acr` Rule P1 is preserved.
[[nodiscard]] AlVal xa_air_opt_loop_fold_ffi_base(auto cblks, auto d1_insts, auto fcks, auto fn, auto fx, auto taken) {
  if (al_is_null(fcks)) {
    return al_cons(cblks, d1_insts);
  } else {
    const auto sc = xa_air_opt_ffi_base_scan_blks(cblks, AlMap{}, AlMap{});
    const auto r = xa_air_opt_ffi_base_rw_blks(
      cblks,
      al_head(sc),
      al_tail(sc),
      fcks,
      fx,
      fn,
      AlMap{},
      al_reverse(d1_insts),
      taken,
      nullptr
    );
    return r;
  }
}


// [Alien pure view (cpp) | 186 fns, 0 structs | 13 effectful]
// effects: sys-exec=4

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
template <typename X, typename C> inline bool al_member(const X& x, const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    for (const auto& e : xs) { if (al_equal(x, e)) return true; }
    return false;
  } else { (void)x; (void)xs; return false; }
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
[[noreturn]] inline AlVal al_big_int(const char* s) { throw std::overflow_error(std::string("Alien integer literal ") + s + " exceeds the C++20 view's 64-bit range"); }
inline AlVal al_quasiquote(AlVal x) { return x; }
inline AlVal al_unquote(AlVal x) { return x; }
inline AlVal al_unquote_splice(AlVal x) { return x; }
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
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
inline AlVal al_print(const AlVal&) { return nullptr; }
inline int64_t al_bytes_find_byte(const std::string& s, int64_t start, int64_t b) {
  if (start < 0 || static_cast<std::size_t>(start) >= s.size()) return -1;
  const auto pos = s.find(static_cast<char>(b & 255), static_cast<std::size_t>(start));
  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);
}
template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }
inline AlVal al_print_err(const AlVal&) { return nullptr; }
inline std::vector<AlVal> al_sys_exec(const AlVal&, const std::string&) { return {}; }
inline int64_t al_sys_time_ns() { return 0; }
inline AlVal al_sys_stat(const std::string&) { return nullptr; }

/// Homogeneous container & callback type aliases shared across IR, AIR, and MIR verification.
using XaiStrList = std::vector<std::string>;

using XaiIntList = std::vector<int64_t>;

using XaiStrSet = std::unordered_map<std::string, bool>;

using XaiIntSet = std::unordered_map<int64_t, bool>;

using XaiStrIntMap = std::unordered_map<std::string, int64_t>;

using XaiBlkMetaMap = std::unordered_map<std::string, std::pair<bool, bool>>;

using XaiIntIntMap = std::unordered_map<int64_t, int64_t>;

using XaiIntListMap = std::unordered_map<int64_t, XaiIntList>;

using XaiJtblMap = std::unordered_map<std::string, XaiIntList>;

using XaiFpMap = std::unordered_map<int64_t, AlVal>;

using XaiStrStrMap = std::unordered_map<std::string, std::string>;

using XaiStrPair = std::pair<std::string, std::string>;

using XaiStrPairList = std::vector<XaiStrPair>;

using XaiIntPair = std::pair<int64_t, int64_t>;

using XaiIntPairList = std::vector<XaiIntPair>;

using XaiRslotsMap = AlVal;

using XaiRslotsOv = std::unordered_map<int64_t, AlVal>;

using XaiBlkVec = std::vector<XaiIntPair>;

using XaiInstMap = std::unordered_map<int64_t, std::vector<AlVal>>;

using XaiInstVec = std::vector<AlVal>;

using XaiAmirSt = std::vector<AlVal>;

using XaiStateMap = std::unordered_map<int64_t, XaiAmirSt>;

using XaiCfgMap = std::unordered_map<std::string, AlVal>;

using XaiSymCache = std::unordered_map<std::string, AlSym>;

using XaiP1State = std::vector<XaiStrSet>;

using XaiP1StateMap = std::unordered_map<int64_t, XaiP1State>;

using XaiRpoFrame = std::pair<int64_t, XaiIntList>;

using XaiEdge = std::pair<int64_t, XaiAmirSt>;

using XaiEdgeList = std::vector<XaiEdge>;

template <typename A = AlVal>
using XaiPred = std::function<bool(A)>;

using XaiNegChecker = std::function<std::pair<bool, std::string>(AlVal)>;

using XaiNegCaseList = std::vector<std::pair<std::string, AlVal>>;

[[nodiscard]] int64_t xav_bit(int64_t r);
[[nodiscard]] AlVal xav_check_inst_operands(auto ins, std::string fn_name, int64_t idx, auto op, int64_t alen);
[[nodiscard]] AlVal xav_check_inst_operands_b(auto ins, std::string fn_name, int64_t idx, auto op, int64_t alen);
[[nodiscard]] bool xav_is_tg_sublabel_p(std::string lbl);
[[nodiscard]] bool xav_a64_gc_clo_adr_ahead_p(std::vector<AlVal> imap, int64_t i, int64_t n, int64_t rem);

/// Inline operand extractors for short IR instruction lists (avoid out-of-line rt_b_nth calls on hot paths).
// macro
[[nodiscard]] AlVal xav_i1(auto x) {
  return al_quasiquote(sexp(al_sym("car"), sexp(al_sym("cdr"), al_unquote(x))));
}

/// Extract 3rd element (index 2) of a proper instruction list via inline car/cdr loads.
// macro
[[nodiscard]] AlVal xav_i2(auto x) {
  return al_quasiquote(sexp(al_sym("car"), sexp(al_sym("cdr"), sexp(al_sym("cdr"), al_unquote(x)))));
}

/// Extract 4th element (index 3) of a proper instruction list via inline car/cdr loads.
// macro
[[nodiscard]] AlVal xav_i3(auto x) {
  return al_quasiquote(sexp(
    al_sym("car"),
    sexp(al_sym("cdr"), sexp(al_sym("cdr"), sexp(al_sym("cdr"), al_unquote(x))))
  ));
}

/// Extract 5th element (index 4) of a proper instruction list via inline car/cdr loads.
// macro
[[nodiscard]] AlVal xav_i4(auto x) {
  return al_quasiquote(sexp(
    al_sym("car"),
    sexp(
      al_sym("cdr"),
      sexp(al_sym("cdr"), sexp(al_sym("cdr"), sexp(al_sym("cdr"), al_unquote(x))))
    )
  ));
}

/// Extract 6th element (index 5) of a proper instruction list via inline car/cdr loads.
// macro
[[nodiscard]] AlVal xav_i5(auto x) {
  return al_quasiquote(sexp(
    al_sym("car"),
    sexp(
      al_sym("cdr"),
      sexp(
        al_sym("cdr"),
        sexp(al_sym("cdr"), sexp(al_sym("cdr"), sexp(al_sym("cdr"), al_unquote(x))))
      )
    )
  ));
}

/// Inline single-bit register mask (1 << r) for hot MIR dataflow loops.
// macro
[[nodiscard]] AlVal xav_bitm(auto r) {
  return al_quasiquote(sexp(al_sym("fxshl"), int64_t{1}, al_unquote(r)));
}

/// Inline bit-test predicate on an abstract-state flags word.
// macro
[[nodiscard]] AlVal xav_flag_pm(auto flags, auto bit) {
  return al_quasiquote(sexp(
    al_sym("not"),
    sexp(
      al_sym("fx="),
      sexp(al_sym("fxand"), al_unquote(flags), al_unquote(bit)),
      int64_t{0}
    )
  ));
}

/// Hygienic multi-value error-chain binder.
/// Each step is:
///   ((ok-var ... err-var) expr [custom-err-expr])
///   (let ((var expr) ...))
///   (guard pred-expr err-expr)
// macro
[[nodiscard]] AlVal xav_bind_ok(auto fail_fn, auto steps, const std::vector<AlVal>& body) {
  if (al_is_null(steps)) {
    if (al_list_empty(body)) {
      return nullptr;
    } else if (al_list_empty(al_tail(body))) {
      return al_head(body);
    } else {
      return al_quasiquote(sexp(al_sym("progn"), al_unquote_splice(body)));
    }
  } else {
    const auto st = al_head(steps);
    if (al_eq(al_head(st), al_sym("let"))) {
      return al_quasiquote(sexp(
        al_sym("let*"),
        al_unquote(al_head(al_tail(st))),
        sexp(
          al_sym("xav-bind-ok"),
          al_unquote(fail_fn),
          al_unquote(al_tail(steps)),
          al_unquote_splice(body)
        )
      ));
    } else if (al_eq(al_head(st), al_sym("guard"))) {
      return al_quasiquote(sexp(
        al_sym("if"),
        sexp(al_sym("not"), al_unquote(al_head(al_tail(st)))),
        sexp(al_unquote(fail_fn), al_unquote(al_nth(int64_t{2}, st))),
        sexp(
          al_sym("xav-bind-ok"),
          al_unquote(fail_fn),
          al_unquote(al_tail(steps)),
          al_unquote_splice(body)
        )
      ));
    } else {
      const auto vars = al_head(st);
      const auto expr = al_head(al_tail(st));
      const auto okv = al_head(vars);
      const auto err_expr = al_if(al_is_pair(al_tail(al_tail(st))), [&]() { return al_nth(int64_t{2}, st); }, [&]() { return al_head(al_reverse(vars)); });
      return al_quasiquote(sexp(
        al_sym("bind"),
        al_unquote(vars),
        al_unquote(expr),
        sexp(
          al_sym("if"),
          sexp(al_sym("null"), al_unquote(okv)),
          sexp(al_unquote(fail_fn), al_unquote(err_expr)),
          sexp(
            al_sym("xav-bind-ok"),
            al_unquote(fail_fn),
            al_unquote(al_tail(steps)),
            al_unquote_splice(body)
          )
        )
      ));
    }
  }
}

/// Prepend multiple (list ...) instruction specs onto acc in order.
// macro
[[nodiscard]] AlVal xav_push_insts(auto acc, const std::vector<AlVal>& specs) {
  if (al_list_empty(specs)) {
    return acc;
  } else {
    return al_quasiquote(sexp(
      al_sym("cons"),
      sexp(al_sym("list"), al_unquote_splice(al_head(specs))),
      sexp(al_sym("xav-push-insts"), al_unquote(acc), al_unquote_splice(al_tail(specs)))
    ));
  }
}

/// Negative fault-injection test builders (unframed / framed with canonical prologue & epilogue).
// macro
[[nodiscard]] AlVal xav_neg_case(auto name, auto noalloc, const std::vector<AlVal>& insts) {
  return al_quasiquote(sexp(
    al_sym("cons"),
    al_unquote(name),
    sexp(
      al_sym("list"),
      sexp(
        al_sym("list"),
        sexp(al_sym("quote"), al_sym("xa-ir-dump")),
        al_unquote(noalloc),
        nullptr,
        sexp(al_sym("list"), al_unquote_splice(insts))
      )
    )
  ));
}

/// Build a negative IR fault-injection test wrapped in canonical framed prologue/epilogue.
// macro
[[nodiscard]] AlVal xav_neg_framed(auto name, auto noalloc, auto fn_name, auto nslots, const std::vector<AlVal>& body) {
  return al_quasiquote(sexp(
    al_sym("xav-neg-case"),
    al_unquote(name),
    al_unquote(noalloc),
    sexp(al_sym("list"), int64_t{0}, al_unquote(fn_name)),
    sexp(al_sym("list"), int64_t{18}, int64_t{5}),
    sexp(al_sym("list"), int64_t{1}, int64_t{5}, int64_t{4}),
    sexp(al_sym("list"), int64_t{20}, al_unquote(nslots)),
    sexp(al_sym("list"), int64_t{18}, int64_t{3}),
    sexp(al_sym("list"), int64_t{18}, int64_t{14}),
    sexp(al_sym("list"), int64_t{18}, int64_t{15}),
    al_unquote_splice(body),
    sexp(al_sym("list"), int64_t{2}, int64_t{15}, int64_t{5}, int64_t{-32}),
    sexp(al_sym("list"), int64_t{2}, int64_t{14}, int64_t{5}, int64_t{-24}),
    sexp(al_sym("list"), int64_t{2}, int64_t{3}, int64_t{5}, int64_t{-16}),
    sexp(al_sym("list"), int64_t{1}, int64_t{4}, int64_t{5}),
    sexp(al_sym("list"), int64_t{19}, int64_t{5}),
    sexp(al_sym("list"), int64_t{21})
  ));
}

/// Return a 3-value failure tuple for xav-bind-ok error-chaining.
[[nodiscard]] std::tuple<bool, AlVal, std::string> xav_fail3(std::string msg) {
  return std::make_tuple(false, nullptr, msg);
}

/// Write text to stdout without duplicating a trailing newline.
// effects: !io
[[nodiscard]] AlVal xav_write_stdout(std::string s) {
  const auto n = al_len(s);
  if (n == int64_t{0}) {
    return nullptr;
  } else if (al_at(s, al_fx_sub(n, int64_t{1})) == int64_t{10}) {
    return al_print(al_sub(s, int64_t{0}, al_fx_sub(n, int64_t{1})));
  } else {
    return al_print(s);
  }
}

/// Write text to stderr (falling back to stdout when /dev/stderr is absent).
// effects: (!io !fs-ro)
[[nodiscard]] AlVal xav_write_stderr(std::string s) {
  const auto n = al_len(s);
  if (n == int64_t{0}) {
    return nullptr;
  } else if (!al_is_null(al_sys_stat("/dev/stderr"))) {
    if (al_at(s, int64_t{-1}) == int64_t{10}) {
      return al_print_err(al_sub(s, int64_t{0}, al_fx_sub(n, int64_t{1})));
    } else {
      return al_print_err(s);
    }
  } else {
    return xav_write_stdout(s);
  }
}

/// Print a formatted CLI error to stderr and return failure exit code 1.
// effects: (!io !fs-ro)
[[nodiscard]] int64_t xav_err(std::string msg) {
  (void)(xav_write_stderr(al_cat("alien-ir-verify: error: ", msg, "\n")));
  return int64_t{1};
}

/// Tail-recursively prepend reversed list elements onto a tail without stack growth.
template <typename A = AlVal>
[[nodiscard]] std::vector<A> xav_rev_append(std::vector<A> rxs, std::vector<A> tail) {
  if (al_list_empty(rxs)) {
    return tail;
  } else {
    return xav_rev_append(al_tail(rxs), al_cons(al_head(rxs), tail));
  }
}

/// Concatenate two lists in O(n) via tail-recursive reverse-append for large IR streams.
template <typename A = AlVal>
[[nodiscard]] std::vector<A> xav_append_fast(std::vector<A> xs, std::vector<A> ys) {
  return xav_rev_append(al_reverse(xs), ys);
}

/// Return true if every element of a list satisfies an effect-polymorphic predicate.
// effects: !e
template <typename A = AlVal>
[[nodiscard]] bool xav_list_all_p(std::type_identity_t<std::function<bool(A)>> pred, std::vector<A> xs) {
  if (al_list_empty(xs)) {
    return true;
  } else if (al_truthy(pred(al_head(xs)))) {
    return xav_list_all_p(pred, al_tail(xs));
  } else {
    return false;
  }
}

/// Return true if any element of a list satisfies an effect-polymorphic predicate.
// effects: !e
template <typename A = AlVal>
[[nodiscard]] bool xav_list_any_p(std::type_identity_t<std::function<bool(A)>> pred, std::vector<A> xs) {
  if (al_list_empty(xs)) {
    return false;
  } else if (al_truthy(pred(al_head(xs)))) {
    return true;
  } else {
    return xav_list_any_p(pred, al_tail(xs));
  }
}

/// Left-fold a list using an effect-polymorphic accumulator step function.
// effects: !e
template <typename A = AlVal, typename B = AlVal>
[[nodiscard]] B xav_list_fold(std::type_identity_t<std::function<B(B, A)>> f, B acc, std::vector<A> xs) {
  if (al_list_empty(xs)) {
    return acc;
  } else {
    return xav_list_fold(f, f(acc, al_head(xs)), al_tail(xs));
  }
}

/// Tail-recursive proper-list length counter returning -1 on improper/dotted lists (4x unrolled).
[[nodiscard]] int64_t xav_list_len_loop(auto xs, int64_t acc) {
  if (al_is_null(xs)) {
    return acc;
  } else if (!al_is_pair(xs)) {
    return int64_t{-1};
  } else {
    const auto t1 = al_tail(xs);
    if (al_is_null(t1)) {
      return al_fx_add(acc, int64_t{1});
    } else if (!al_is_pair(t1)) {
      return int64_t{-1};
    } else {
      const auto t2 = al_tail(t1);
      if (al_is_null(t2)) {
        return al_fx_add(acc, int64_t{2});
      } else if (!al_is_pair(t2)) {
        return int64_t{-1};
      } else {
        const auto t3 = al_tail(t2);
        if (al_is_null(t3)) {
          return al_fx_add(acc, int64_t{3});
        } else if (!al_is_pair(t3)) {
          return int64_t{-1};
        } else {
          return xav_list_len_loop(al_tail(t3), al_fx_add(acc, int64_t{4}));
        }
      }
    }
  }
}

/// Return proper list length or -1 for dotted lists during strict instruction arity checks.
/// Unrolls lengths 0..6 inline to avoid recursive calls on 1..6-element IR instructions.
[[nodiscard]] int64_t xav_list_len(auto xs) {
  if (al_is_null(xs)) {
    return int64_t{0};
  } else if (!al_is_pair(xs)) {
    return int64_t{-1};
  } else {
    const auto t1 = al_tail(xs);
    if (al_is_null(t1)) {
      return int64_t{1};
    } else if (!al_is_pair(t1)) {
      return int64_t{-1};
    } else {
      const auto t2 = al_tail(t1);
      if (al_is_null(t2)) {
        return int64_t{2};
      } else if (!al_is_pair(t2)) {
        return int64_t{-1};
      } else {
        const auto t3 = al_tail(t2);
        if (al_is_null(t3)) {
          return int64_t{3};
        } else if (!al_is_pair(t3)) {
          return int64_t{-1};
        } else {
          const auto t4 = al_tail(t3);
          if (al_is_null(t4)) {
            return int64_t{4};
          } else if (!al_is_pair(t4)) {
            return int64_t{-1};
          } else {
            const auto t5 = al_tail(t4);
            if (al_is_null(t5)) {
              return int64_t{5};
            } else if (!al_is_pair(t5)) {
              return int64_t{-1};
            } else {
              const auto t6 = al_tail(t5);
              if (al_is_null(t6)) {
                return int64_t{6};
              } else if (!al_is_pair(t6)) {
                return int64_t{-1};
              } else {
                return xav_list_len_loop(t6, int64_t{6});
              }
            }
          }
        }
      }
    }
  }
}

/// Compute clamped non-negative elapsed milliseconds since a sys-time-ns timestamp.
// effects: !io
[[nodiscard]] int64_t xav_ms_since(auto t0) {
  const auto dt = (al_sys_time_ns() - t0);
  if (dt < int64_t{0}) {
    return int64_t{0};
  } else {
    return al_div(dt, int64_t{1000000});
  }
}

/// Return true if a byte is ASCII space, tab, LF, or CR.
[[nodiscard]] bool xav_is_ws(int64_t cc) {
  return ((cc == int64_t{32}) || (cc == int64_t{9}) || (cc == int64_t{10}) || (cc == int64_t{13}));
}

/// Scan forward past leading ASCII whitespace and return the first non-whitespace index.
[[nodiscard]] int64_t xav_trim_left(std::string s, int64_t i, int64_t n) {
  if (i >= n) {
    return n;
  } else if (xav_is_ws(al_at(s, i))) {
    return xav_trim_left(s, al_fx_add(i, int64_t{1}), n);
  } else {
    return i;
  }
}

/// Scan backward past trailing ASCII whitespace and return the trimmed end index.
[[nodiscard]] int64_t xav_trim_right(std::string s, int64_t end, int64_t lo) {
  if (end <= lo) {
    return lo;
  } else if (xav_is_ws(al_at(s, al_fx_sub(end, int64_t{1})))) {
    return xav_trim_right(s, al_fx_sub(end, int64_t{1}), lo);
  } else {
    return end;
  }
}

/// Strip leading and trailing ASCII whitespace from a string.
[[nodiscard]] std::string xav_trim(std::string s) {
  const auto n = al_len(s);
  const auto lo = xav_trim_left(s, int64_t{0}, n);
  const auto hi = xav_trim_right(s, n, lo);
  if (lo >= hi) {
    return "";
  } else {
    return al_sub(s, lo, hi);
  }
}

/// Tail-recursively trim trailing CR/LF bytes from command output.
[[nodiscard]] std::string xav_rstrip_nl_loop(std::string s, int64_t end) {
  if (end <= int64_t{0}) {
    return "";
  } else {
    const auto cc = al_at(s, al_fx_sub(end, int64_t{1}));
    if ((cc == int64_t{10}) || (cc == int64_t{13})) {
      return xav_rstrip_nl_loop(s, al_fx_sub(end, int64_t{1}));
    } else {
      return al_sub(s, int64_t{0}, end);
    }
  }
}

/// Strip trailing CR/LF characters from a string.
[[nodiscard]] std::string xav_rstrip_nl(std::string s) {
  return xav_rstrip_nl_loop(s, al_len(s));
}

/// Cap diagnostic stdout/stderr snippets to a maximum byte length.
[[nodiscard]] std::string xav_trunc(std::string s, int64_t maxn) {
  if (al_len(s) <= maxn) {
    return s;
  } else {
    return al_sub(s, int64_t{0}, maxn);
  }
}

/// Match a literal prefix without an interpreted per-byte loop.
[[nodiscard]] bool xav_str_starts_with_p(std::string s, std::string pfx) {
  return al_string_eq_at(s, int64_t{0}, pfx);
}

/// Match a literal suffix, rejecting shorter strings before computing the offset.
[[nodiscard]] bool xav_str_ends_with_p(std::string s, std::string sfx) {
  const auto start = al_fx_sub(al_len(s), al_len(sfx));
  return ((start >= int64_t{0}) && al_string_eq_at(s, start, sfx));
}

/// Return true if haystack contains the literal substring.
[[nodiscard]] bool xav_str_contains_p(std::string hay, std::string needle) {
  return (al_string_find(hay, needle, int64_t{0}) >= int64_t{0});
}

/// Verify that every byte in a string slice is an ASCII decimal digit (0-9).
[[nodiscard]] bool xav_all_digits_p(std::string s, int64_t i, int64_t end) {
  if (i >= end) {
    return true;
  } else {
    const auto cc = al_at(s, i);
    if ((cc >= int64_t{48}) && (cc <= int64_t{57})) {
      return xav_all_digits_p(s, al_fx_add(i, int64_t{1}), end);
    } else {
      return false;
    }
  }
}

/// Return true if a byte is an ASCII hexadecimal digit.
[[nodiscard]] bool xav_is_hex_char_p(int64_t cc) {
  return (((cc >= int64_t{48}) && (cc <= int64_t{57})) ||
    ((cc >= int64_t{97}) && (cc <= int64_t{102})) ||
    ((cc >= int64_t{65}) && (cc <= int64_t{70})));
}

/// Tail-recursive hex-character check over a string range.
[[nodiscard]] bool xav_all_hex_loop(std::string s, int64_t i, int64_t end) {
  if (i >= end) {
    return true;
  } else if (xav_is_hex_char_p(al_at(s, i))) {
    return xav_all_hex_loop(s, al_fx_add(i, int64_t{1}), end);
  } else {
    return false;
  }
}

/// Return true if a non-empty string consists solely of hexadecimal digits.
[[nodiscard]] bool xav_all_hex_p(std::string s) {
  const auto n = al_len(s);
  if (n == int64_t{0}) {
    return false;
  } else {
    return xav_all_hex_loop(s, int64_t{0}, n);
  }
}

/// Decode a single ASCII hex digit byte to 0..15, or -1 if invalid.
[[nodiscard]] int64_t xav_hex_val(int64_t cc) {
  if ((cc >= int64_t{48}) && (cc <= int64_t{57})) {
    return al_fx_sub(cc, int64_t{48});
  } else if ((cc >= int64_t{97}) && (cc <= int64_t{102})) {
    return al_fx_sub(cc, int64_t{87});
  } else if ((cc >= int64_t{65}) && (cc <= int64_t{70})) {
    return al_fx_sub(cc, int64_t{55});
  } else {
    return int64_t{-1};
  }
}

/// Accumulate an unsigned hexadecimal integer from ASCII bytes, returning nil on invalid bytes.
[[nodiscard]] AlVal xav_parse_hex_loop(std::string s, int64_t i, int64_t n, auto acc) {
  if (i >= n) {
    return acc;
  } else {
    const auto d = xav_hex_val(al_at(s, i));
    if (d < int64_t{0}) {
      return nullptr;
    } else {
      return xav_parse_hex_loop(s, al_fx_add(i, int64_t{1}), n, ((acc * int64_t{16}) + d));
    }
  }
}

/// Parse an optional-0x hexadecimal string (used for objdump addresses and immediates).
[[nodiscard]] AlVal xav_parse_hex(std::string s) {
  const auto s1 = al_if(xav_str_starts_with_p(s, "0x"), [&]() { return al_sub(s, int64_t{2}, al_len(s)); }, [&]() { return s; });
  const auto n = al_len(s1);
  if (n == int64_t{0}) {
    return nullptr;
  } else {
    return xav_parse_hex_loop(s1, int64_t{0}, n, int64_t{0});
  }
}

/// Join a directory path and filename with a single slash separator.
[[nodiscard]] std::string xav_path_join(std::string dir, std::string name) {
  const auto n = al_len(dir);
  if (n == int64_t{0}) {
    return name;
  } else if (al_at(dir, al_fx_sub(n, int64_t{1})) == int64_t{47}) {
    return al_cat(dir, name);
  } else {
    return al_cat(dir, "/", name);
  }
}

/// Return true if path exists and is a regular file (S_IFREG) under guarded sys-stat (failing closed on EACCES/ELOOP/FIFO).
// effects: (!fs-ro !try)
[[nodiscard]] bool xav_file_exists_p(std::string path) {
  const auto sr = al_try([=]() -> AlVal {
    return al_sys_stat(path);
  });
  const auto st = al_if((al_is_vec(sr) && al_eq(al_at_c<0>(sr), al_sym("ok"))), [&]() { return al_at_c<1>(sr); }, [&]() { return nullptr; });
  return ((!al_is_null(st)) && ((al_nth(int64_t{2}, st) & int64_t{61440}) == int64_t{32768}));
}

/// Return true if path is an existing regular file (S_IFREG) with any execute bit set, failing closed on stat errors.
// effects: (!fs-ro !try)
[[nodiscard]] bool xav_executable_p(std::string path) {
  const auto sr = al_try([=]() -> AlVal {
    return al_sys_stat(path);
  });
  const auto st = al_if((al_is_vec(sr) && al_eq(al_at_c<0>(sr), al_sym("ok"))), [&]() { return al_at_c<1>(sr); }, [&]() { return nullptr; });
  return ((!al_is_null(st)) &&
    ((al_nth(int64_t{2}, st) & int64_t{61440}) == int64_t{32768}) &&
    (!((al_nth(int64_t{2}, st) & int64_t{73}) == int64_t{0})));
}

/// Locate an optional host binary (objdump, as) in standard bin dirs, safe ~/.local/bin, or PATH.
// effects: (!fs-ro !exec !try)
[[nodiscard]] std::optional<std::string> xav_resolve_tool(std::string name) {
  if (xav_executable_p(al_cat("/usr/bin/", name))) {
    return al_cat("/usr/bin/", name);
  } else if (xav_executable_p(al_cat("/bin/", name))) {
    return al_cat("/bin/", name);
  } else if (xav_executable_p(al_cat("/usr/local/bin/", name))) {
    return al_cat("/usr/local/bin/", name);
  } else {
    const auto sh_cmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ?\?\?\?\?\?\?\?w*) return 1;; ?\?\?\?\?w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac; p=$(command -v \"$1\" 2>/dev/null); case \"$p\" in /*) printf '%s' \"$p\" ;; esac";
    const auto ex = al_sys_exec(al_list("/bin/sh", "-c", sh_cmd, "_", name), "");
    const auto found = al_if((al_nth(int64_t{0}, ex) == int64_t{0}), [&]() { return xav_trim(al_nth(int64_t{1}, ex)); }, [&]() { return ""; });
    if ((al_len(found) > int64_t{0}) && xav_executable_p(found)) {
      return found;
    } else {
      return std::nullopt;
    }
  }
}

/// Create a umask-077 private scratch directory for temporary IR, ELF, and GAS artifacts.
// effects: !exec
[[nodiscard]] std::pair<bool, std::string> xav_mktemp_dir() {
  const auto ex = al_sys_exec(al_list(
    "/bin/sh",
    "-c",
    "PATH=/usr/bin:/bin; umask 077; base=\"${TMPDIR:-/tmp}\"; case \"$base\" in /*) ;; *) base=/tmp ;; esac; d=$(mktemp -d -- \"$base/xa_irv.XXXXXXXX\") && chmod 00700 -- \"$d\" && printf '%s' \"$d\""
  ), "");
  const auto rc = al_nth(int64_t{0}, ex);
  const auto td = xav_rstrip_nl(al_nth(int64_t{1}, ex));
  if ((rc == int64_t{0}) && (al_len(td) > int64_t{0}) && (al_at_c<0>(td) == int64_t{47})) {
    return std::pair<bool, std::string>{true, td};
  } else {
    return std::pair<bool, std::string>{nullptr, "failed to create private temporary directory"};
  }
}

/// Recursively delete an absolute scratch directory after verification completes.
// effects: !exec
[[nodiscard]] AlVal xav_rm_rf(std::optional<std::string> td) {
  if ((!al_is_null(td)) && (al_len(td) > int64_t{0}) && (al_at_c<0>(td) == int64_t{47})) {
    return al_sys_exec(al_list("/bin/rm", "-rf", "--", td), "");
  } else {
    return nullptr;
  }
}

/// Run a subprocess via sys-exec and flag signal crashes or non-zero exits with truncated diagnostics.
// effects: !exec
[[nodiscard]] std::tuple<bool, std::string> xav_run_cmd(XaiStrList argv, std::string label) {
  const auto res = al_sys_exec(argv, "");
  const auto rc = al_nth(int64_t{0}, res);
  const auto out = al_nth(int64_t{1}, res);
  const auto err = al_nth(int64_t{2}, res);
  if ((rc < int64_t{0}) || (rc >= int64_t{128})) {
    return std::make_tuple(false, al_cat(label, " SIGNAL CRASH rc=", al_str(rc), " out=", xav_trunc(out, int64_t{180}), " err=", xav_trunc(err, int64_t{180})));
  } else if (!(rc == int64_t{0})) {
    return std::make_tuple(false, al_cat(label, " failed rc=", al_str(rc), " out=", xav_trunc(out, int64_t{180}), " err=", xav_trunc(err, int64_t{180})));
  } else {
    return std::make_tuple(true, out);
  }
}

/// Tail-recursively split a buffer on LF bytes using bytes-find-byte.
[[nodiscard]] XaiStrList xav_split_lines_loop(std::string s, int64_t i, int64_t n, XaiStrList acc) {
  if (i >= n) {
    return al_reverse(acc);
  } else {
    const auto nl = al_bytes_find_byte(s, i, int64_t{10});
    if (nl < int64_t{0}) {
      return al_reverse(al_cons(al_sub(s, i, n), acc));
    } else {
      return xav_split_lines_loop(s, al_fx_add(nl, int64_t{1}), n, al_cons(al_sub(s, i, nl), acc));
    }
  }
}

/// Split subprocess output into a list of newline-delimited lines.
[[nodiscard]] XaiStrList xav_split_lines(std::string s) {
  return xav_split_lines_loop(s, int64_t{0}, al_len(s), {});
}

/// Insert the entries of set `src` missing from set `dst` into `dst` (an unordered zero-allocation map-fold: the
/// union does not depend on the visiting order, so no sorted key list is built).
// local
[[nodiscard]] XaiStrSet xav_map_union_into(XaiStrSet src, XaiStrSet dst) {
  return al_map_fold([=](XaiStrSet acc, auto k, auto v) -> XaiStrSet {
    if (al_has(acc, k)) {
      return acc;
    } else {
      return al_put(acc, k, v);
    }
  }, dst, src);
}

/// Union the P1 sets, retaining either input unchanged when they already agree.
[[nodiscard]] XaiStrSet xav_map_union(XaiStrSet a, XaiStrSet b) {
  if (al_eq(a, b)) {
    return a;
  } else if (al_len(a) == int64_t{0}) {
    return b;
  } else if (al_len(b) == int64_t{0}) {
    return a;
  } else if (al_len(a) < al_len(b)) {
    return xav_map_union_into(a, b);
  } else {
    return xav_map_union_into(b, a);
  }
}

/// Compare boolean sets without materializing and sorting their keys.
template <typename K = AlVal>
[[nodiscard]] bool xav_set_eq_p(std::unordered_map<K, bool> a, std::unordered_map<K, bool> b) {
  return al_equal(a, b);
}

/// Encode a live rslots tag (`nil`, `'fx`, `'nfx`, `'nfx-nil`, `'uninit`, `t`, `'clob`, `'adr`) into a 3-bit code
/// `0..7`, or `-1` for any other tag (such as legacy `'alloc`, which routes to the overflow HAMT map losslessly).
/// `'clob` (code 6) marks a frame spill of a call-clobbered dead register (top of the join lattice); `'adr` (code 7)
/// marks an R2-03 address spill right below `'clob`.
// local
[[nodiscard]] int64_t xav_rs_enc(auto v) {
  if (al_is_null(v)) {
    return int64_t{0};
  } else if (al_eq(v, al_sym("fx"))) {
    return int64_t{1};
  } else if (al_eq(v, al_sym("nfx"))) {
    return int64_t{2};
  } else if (al_eq(v, al_sym("nfx-nil"))) {
    return int64_t{3};
  } else if (al_eq(v, al_sym("uninit"))) {
    return int64_t{4};
  } else if (al_eq(v, true)) {
    return int64_t{5};
  } else if (al_eq(v, al_sym("clob"))) {
    return int64_t{6};
  } else if (al_eq(v, al_sym("adr"))) {
    return int64_t{7};
  } else {
    return int64_t{-1};
  }
}

/// Decode a 3-bit rslots code `0..7` back to its symbolic/boolean tag.
// local
[[nodiscard]] AlVal xav_rs_dec(int64_t c) {
  const auto xar_case_k = c;
  switch (al_int(xar_case_k)) {
    case int64_t{0}:
    {
      return nullptr;
    }
    case int64_t{1}:
    {
      return al_sym("fx");
    }
    case int64_t{2}:
    {
      return al_sym("nfx");
    }
    case int64_t{3}:
    {
      return al_sym("nfx-nil");
    }
    case int64_t{4}:
    {
      return al_sym("uninit");
    }
    case int64_t{6}:
    {
      return al_sym("clob");
    }
    case int64_t{7}:
    {
      return al_sym("adr");
    }
    default: {
      return true;
    }
  }
}

/// Replace 3-bit lane `slot` (`0..18`, bits `0..56`, leaving bits `57..60` always zero) in word `w` with code `c` (`0..7`).
// local
[[nodiscard]] int64_t xav_rs_set_lane(int64_t w, int64_t slot, int64_t c) {
  const auto sh = al_fx_mul(slot, int64_t{3});
  return ((w & (al_shl(int64_t{7}, sh) ^ int64_t{-1})) | al_shl(c, sh));
}

/// Read slot tag at rbp-relative offset `off` from compact bit-packed `rs` (`i64` for slots 0..18, or `(w0 w1 . ov)`).
[[nodiscard]] AlVal xav_rs_get(XaiRslotsMap rs, int64_t off) {
  if (al_eq(rs, int64_t{0})) {
    return nullptr;
  } else if (((off & int64_t{7}) == int64_t{0}) && (off <= int64_t{-16})) {
    const auto slot = al_shr(al_fx_sub(int64_t{-16}, off), int64_t{3});
    if (slot < int64_t{19}) {
      const auto w0 = al_if(al_is_int(rs), [&]() { return rs; }, [&]() { return al_head(rs); });
      const auto c = (al_shr(w0, al_fx_mul(slot, int64_t{3})) & int64_t{7});
      if (!(c == int64_t{0})) {
        return xav_rs_dec(c);
      } else if (al_is_int(rs)) {
        return nullptr;
      } else {
        const auto ov = al_tail(al_tail(rs));
        if (al_len(ov) == int64_t{0}) {
          return nullptr;
        } else {
          return al_get(ov, off);
        }
      }
    } else if (al_is_int(rs)) {
      return nullptr;
    } else if (slot < int64_t{38}) {
      const auto c = (al_shr(al_head(al_tail(rs)), al_fx_mul(al_fx_sub(slot, int64_t{19}), int64_t{3})) & int64_t{7});
      if (!(c == int64_t{0})) {
        return xav_rs_dec(c);
      } else {
        const auto ov = al_tail(al_tail(rs));
        if (al_len(ov) == int64_t{0}) {
          return nullptr;
        } else {
          return al_get(ov, off);
        }
      }
    } else {
      const auto ov = al_tail(al_tail(rs));
      if (al_len(ov) == int64_t{0}) {
        return nullptr;
      } else {
        return al_get(ov, off);
      }
    }
  } else if (al_is_int(rs)) {
    return nullptr;
  } else {
    const auto ov = al_tail(al_tail(rs));
    if (al_len(ov) == int64_t{0}) {
      return nullptr;
    } else {
      return al_get(ov, off);
    }
  }
}

/// Update slot tag at rbp-relative offset `off` in compact bit-packed `rs`, preserving eq when unchanged,
/// keeping slots `0..18` (`-16..-160`) as an unboxed 57-bit fixnum, slots `19..37` (`-168..-312`) in `w1`,
/// and routing deeper slots or unknown tags to the overflow HAMT map `ov`.
[[nodiscard]] XaiRslotsMap xav_rs_put(XaiRslotsMap rs, int64_t off, auto val) {
  const auto c = xav_rs_enc(val);
  if ((c >= int64_t{0}) &&
    ((off & int64_t{7}) == int64_t{0}) &&
    (off <= int64_t{-16}) &&
    (off >= int64_t{-160})) {
    const auto slot = al_shr(al_fx_sub(int64_t{-16}, off), int64_t{3});
    const auto w0 = al_if(al_is_int(rs), [&]() { return rs; }, [&]() { return al_head(rs); });
    const auto nw0 = xav_rs_set_lane(w0, slot, c);
    if (al_is_int(rs)) {
      if (nw0 == w0) {
        return rs;
      } else {
        return nw0;
      }
    } else {
      const auto w1 = al_head(al_tail(rs));
      const auto ov = al_tail(al_tail(rs));
      const auto nov = al_if(((al_len(ov) > int64_t{0}) && al_has(ov, off)), [&]() { return al_del(ov, off); }, [&]() { return ov; });
      if ((nw0 == w0) && al_eq(nov, ov)) {
        return rs;
      } else if ((w1 == int64_t{0}) && (al_len(nov) == int64_t{0})) {
        return nw0;
      } else {
        return al_cons(nw0, al_cons(w1, nov));
      }
    }
  } else if ((c >= int64_t{0}) &&
    ((off & int64_t{7}) == int64_t{0}) &&
    (off <= int64_t{-168}) &&
    (off >= int64_t{-312})) {
    const auto slot = al_fx_sub(al_shr(al_fx_sub(int64_t{-16}, off), int64_t{3}), int64_t{19});
    const auto w0 = al_if(al_is_int(rs), [&]() { return rs; }, [&]() { return al_head(rs); });
    const auto w1 = al_if(al_is_int(rs), [&]() { return int64_t{0}; }, [&]() { return al_head(al_tail(rs)); });
    const auto ov = al_if(al_is_int(rs), [&]() { return AlMap{}; }, [&]() { return al_tail(al_tail(rs)); });
    const auto nw1 = xav_rs_set_lane(w1, slot, c);
    const auto nov = al_if(((al_len(ov) > int64_t{0}) && al_has(ov, off)), [&]() { return al_del(ov, off); }, [&]() { return ov; });
    if ((nw1 == w1) && al_eq(nov, ov)) {
      return rs;
    } else if ((nw1 == int64_t{0}) && (al_len(nov) == int64_t{0})) {
      return w0;
    } else {
      return al_cons(w0, al_cons(nw1, nov));
    }
  } else {
    const auto w0a = al_if(al_is_int(rs), [&]() { return rs; }, [&]() { return al_head(rs); });
    const auto w1a = al_if(al_is_int(rs), [&]() { return int64_t{0}; }, [&]() { return al_head(al_tail(rs)); });
    const auto ov = al_if(al_is_int(rs), [&]() { return AlMap{}; }, [&]() { return al_tail(al_tail(rs)); });
    const auto w0 = al_if((((off & int64_t{7}) == int64_t{0}) && (off <= int64_t{-16}) && (off >= int64_t{-160})), [&]() { return xav_rs_set_lane(w0a, al_shr(al_fx_sub(int64_t{-16}, off), int64_t{3}), int64_t{0}); }, [&]() { return w0a; });
    const auto w1 = [&]() -> AlVal {
      if (((off & int64_t{7}) == int64_t{0}) && (off <= int64_t{-168}) && (off >= int64_t{-312})) {
        return xav_rs_set_lane(
          w1a,
          al_fx_sub(al_shr(al_fx_sub(int64_t{-16}, off), int64_t{3}), int64_t{19}),
          int64_t{0}
        );
      } else {
        return w1a;
      }
    }();
    const auto oldv = al_if((al_len(ov) == int64_t{0}), [&]() { return nullptr; }, [&]() { return al_get(ov, off); });
    if ((w0 == w0a) && (w1 == w1a) && al_eq(oldv, val)) {
      return rs;
    } else {
      const auto nov = al_if(al_is_null(val), [&]() { return al_del(ov, off); }, [&]() { return al_put(ov, off, val); });
      if ((w1 == int64_t{0}) && (al_len(nov) == int64_t{0})) {
        return w0;
      } else {
        return al_cons(w0, al_cons(w1, nov));
      }
    }
  }
}

/// Delete slot tag at rbp-relative offset `off` from compact bit-packed `rs`.
[[nodiscard]] XaiRslotsMap xav_rs_del(XaiRslotsMap rs, int64_t off) {
  if (al_eq(rs, int64_t{0})) {
    return rs;
  } else {
    return xav_rs_put(rs, off, nullptr);
  }
}

/// Join two 3-bit slot codes `ca`, `cb` using the exact `xav-rslots-merge-val` lattice.
// local
[[nodiscard]] int64_t xav_rs_merge_code(int64_t ca, int64_t cb) {
  if ((ca == int64_t{6}) || (cb == int64_t{6})) {
    return int64_t{6};
  } else if ((ca == int64_t{7}) || (cb == int64_t{7})) {
    return int64_t{7};
  } else if ((ca == int64_t{5}) || (cb == int64_t{5})) {
    return int64_t{5};
  } else if ((ca == int64_t{4}) || (cb == int64_t{4})) {
    return int64_t{4};
  } else if ((ca == int64_t{2}) || (cb == int64_t{2})) {
    return int64_t{2};
  } else if ((ca == int64_t{3}) || (cb == int64_t{3})) {
    return int64_t{3};
  } else if ((ca == int64_t{1}) && (cb == int64_t{1})) {
    return int64_t{1};
  } else {
    return int64_t{0};
  }
}

/// Merge differing 3-bit lanes of two 57-bit fixnum slot words `wa`, `wb` (19 lanes, bounded by `sh < 57`).
// local
[[nodiscard]] int64_t xav_rs_merge_word(int64_t wa, int64_t wb, int64_t diff, int64_t sh) {
  if ((diff == int64_t{0}) || (sh >= int64_t{57})) {
    return wa;
  } else if ((diff & int64_t{7}) == int64_t{0}) {
    return xav_rs_merge_word(wa, wb, al_shr(diff, int64_t{3}), al_fx_add(sh, int64_t{3}));
  } else {
    const auto ca = (al_shr(wa, sh) & int64_t{7});
    const auto cb = (al_shr(wb, sh) & int64_t{7});
    const auto cm = xav_rs_merge_code(ca, cb);
    const auto wa1 = al_if((cm == ca), [&]() { return wa; }, [&]() { return ((wa & (al_shl(int64_t{7}, sh) ^ int64_t{-1})) | al_shl(cm, sh)); });
    return xav_rs_merge_word(wa1, wb, al_shr(diff, int64_t{3}), al_fx_add(sh, int64_t{3}));
  }
}

/// Join stack-slot taints. A call-clobbered dead spill (`'clob`) dominates `'adr`, which dominates plain raw taint;
/// an allocation pointer survives only when both paths agree.
[[nodiscard]] AlVal xav_rslots_merge_val(auto va, auto vb) {
  if (al_eq(va, al_sym("clob")) || al_eq(vb, al_sym("clob"))) {
    return al_sym("clob");
  } else if (al_eq(va, al_sym("adr")) || al_eq(vb, al_sym("adr"))) {
    return al_sym("adr");
  } else if (al_eq(va, true) || al_eq(vb, true)) {
    return true;
  } else if (al_eq(va, al_sym("alloc")) && al_eq(vb, al_sym("alloc"))) {
    return al_sym("alloc");
  } else if (al_eq(va, al_sym("alloc")) || al_eq(vb, al_sym("alloc"))) {
    return true;
  } else if (al_eq(va, al_sym("uninit")) || al_eq(vb, al_sym("uninit"))) {
    return al_sym("uninit");
  } else if (al_eq(va, al_sym("nfx")) || al_eq(vb, al_sym("nfx"))) {
    return al_sym("nfx");
  } else if (al_eq(va, al_sym("nfx-nil")) || al_eq(vb, al_sym("nfx-nil"))) {
    return al_sym("nfx-nil");
  } else if (al_eq(va, al_sym("fx")) && al_eq(vb, al_sym("fx"))) {
    return al_sym("fx");
  } else {
    return nullptr;
  }
}

/// Update only left-hand overflow slots whose taint changes in the join.
[[nodiscard]] XaiRslotsOv xav_rslots_merge_left(XaiIntList ks, XaiRslotsOv a, XaiRslotsOv b) {
  if (al_list_empty(ks)) {
    return a;
  } else {
    const auto k = al_head(ks);
    const auto old = al_get(a, k);
    const auto v = xav_rslots_merge_val(old, al_get(b, k));
    return xav_rslots_merge_left(
      al_tail(ks),
      [&]() -> AlVal {
        if (al_eq(v, old)) {
          return a;
        } else if (al_is_null(v)) {
          return al_del(a, k);
        } else {
          return al_put(a, k, v);
        }
      }(),
      b
    );
  }
}

/// Add right-only overflow slots not in `orig-a`, demoting allocation pointers that lack left-hand proof.
[[nodiscard]] XaiRslotsOv xav_rslots_merge_right(XaiIntList ks, XaiRslotsOv orig_a, XaiRslotsOv acc, XaiRslotsOv b) {
  if (al_list_empty(ks)) {
    return acc;
  } else {
    const auto k = al_head(ks);
    const auto v = al_if(al_has(orig_a, k), [&]() { return nullptr; }, [&]() { return xav_rslots_merge_val(nullptr, al_get(b, k)); });
    return xav_rslots_merge_right(
      al_tail(ks),
      orig_a,
      al_if(al_is_null(v), [&]() { return acc; }, [&]() { return al_put(acc, k, v); }),
      b
    );
  }
}

/// Fast pointer-first equality for overflow HAMT rslots maps (zero `map-keys` sort).
// local
[[nodiscard]] bool xav_rslots_ov_eq_p(XaiRslotsOv a, XaiRslotsOv b) {
  if (al_eq(a, b)) {
    return true;
  } else if (!(al_len(a) == al_len(b))) {
    return false;
  } else if (al_len(a) == int64_t{0}) {
    return true;
  } else {
    return al_truthy(al_map_fold([=](bool ok, int64_t k, auto va) -> bool {
      return (ok && al_has(b, k) && al_eq(va, al_get(b, k)));
    }, true, a));
  }
}

/// Fast O(1) equality for compact bit-packed `rslots` (1 instruction for <= 19-slot frames).
[[nodiscard]] bool xav_rslots_eq_p(XaiRslotsMap a, XaiRslotsMap b) {
  if (al_eq(a, b)) {
    return true;
  } else if (al_is_int(a) || al_is_int(b)) {
    return false;
  } else {
    return ((al_head(a) == al_head(b)) &&
      (al_head(al_tail(a)) == al_head(al_tail(b))) &&
      xav_rslots_ov_eq_p(al_tail(al_tail(a)), al_tail(al_tail(b))));
  }
}

/// Fold overflow keys `ks` into `acc` using full `(xav-rs-get a k)` / `(xav-rs-get b k)` so mixed packed+overflow slots stay canonical.
// local
[[nodiscard]] XaiRslotsMap xav_rslots_merge_ov_keys(XaiIntList ks, XaiRslotsMap a, XaiRslotsMap b, XaiRslotsMap acc) {
  if (al_list_empty(ks)) {
    return acc;
  } else {
    const auto k = al_head(ks);
    const auto v = xav_rslots_merge_val(xav_rs_get(a, k), xav_rs_get(b, k));
    return xav_rslots_merge_ov_keys(al_tail(ks), a, b, xav_rs_put(acc, k, v));
  }
}

/// True when any overflow key in `ks` falls in the 38-slot packed range (`-312..-16`, 8-aligned; only synthetic legacy `'alloc` slots).
// local
[[nodiscard]] bool xav_rs_ov_has_packed_p(XaiIntList ks) {
  if (al_list_empty(ks)) {
    return false;
  } else if (al_truthy([&]() -> AlVal {
    const auto k = al_head(ks);
    return ((k <= int64_t{-16}) && (k >= int64_t{-312}) && ((k & int64_t{7}) == int64_t{0}));
  }())) {
    return true;
  } else {
    return xav_rs_ov_has_packed_p(al_tail(ks));
  }
}

/// Merge two compact bit-packed `rslots` values with zero allocation for <= 19-slot frames and shared-HAMT fast paths.
[[nodiscard]] XaiRslotsMap xav_rslots_merge(XaiRslotsMap a, XaiRslotsMap b) {
  if (al_eq(a, b)) {
    return a;
  } else if (al_is_int(a) && al_is_int(b)) {
    return xav_rs_merge_word(a, b, (a ^ b), int64_t{0});
  } else {
    const auto w0a = al_if(al_is_int(a), [&]() { return a; }, [&]() { return al_head(a); });
    const auto w1a = al_if(al_is_int(a), [&]() { return int64_t{0}; }, [&]() { return al_head(al_tail(a)); });
    const auto ova = al_if(al_is_int(a), [&]() { return AlMap{}; }, [&]() { return al_tail(al_tail(a)); });
    const auto w0b = al_if(al_is_int(b), [&]() { return b; }, [&]() { return al_head(b); });
    const auto w1b = al_if(al_is_int(b), [&]() { return int64_t{0}; }, [&]() { return al_head(al_tail(b)); });
    const auto ovb = al_if(al_is_int(b), [&]() { return AlMap{}; }, [&]() { return al_tail(al_tail(b)); });
    const auto nw0 = al_if((w0a == w0b), [&]() { return w0a; }, [&]() { return xav_rs_merge_word(w0a, w0b, (w0a ^ w0b), int64_t{0}); });
    const auto nw1 = al_if((w1a == w1b), [&]() { return w1a; }, [&]() { return xav_rs_merge_word(w1a, w1b, (w1a ^ w1b), int64_t{0}); });
    if (al_eq(ova, ovb) || ((al_len(ova) == int64_t{0}) && (al_len(ovb) == int64_t{0}))) {
      if ((nw1 == int64_t{0}) && (al_len(ova) == int64_t{0})) {
        return nw0;
      } else if ((!al_is_int(a)) && (nw0 == w0a) && (nw1 == w1a)) {
        return a;
      } else {
        return al_cons(nw0, al_cons(nw1, ova));
      }
    } else {
      const auto ka = al_if((al_len(ova) == int64_t{0}), [&]() { return nullptr; }, [&]() { return al_map_keys(ova); });
      const auto kb = al_if((al_len(ovb) == int64_t{0}), [&]() { return nullptr; }, [&]() { return al_map_keys(ovb); });
      if (xav_rs_ov_has_packed_p(ka) || xav_rs_ov_has_packed_p(kb)) {
        const auto base = al_if((nw1 == int64_t{0}), [&]() { return nw0; }, [&]() { return al_cons(nw0, al_cons(nw1, AlMap{})); });
        const auto r1 = al_if(al_list_empty(ka), [&]() { return base; }, [&]() { return xav_rslots_merge_ov_keys(ka, a, b, base); });
        const auto r2 = al_if(al_list_empty(kb), [&]() { return r1; }, [&]() { return xav_rslots_merge_ov_keys(kb, a, b, r1); });
        if (xav_rslots_eq_p(a, r2)) {
          return a;
        } else {
          return r2;
        }
      } else {
        const auto nov0 = al_if(al_list_empty(ka), [&]() { return ova; }, [&]() { return xav_rslots_merge_left(ka, ova, ovb); });
        const auto nov = al_if(al_list_empty(kb), [&]() { return nov0; }, [&]() { return xav_rslots_merge_right(kb, ova, nov0, ovb); });
        if ((nw1 == int64_t{0}) && (al_len(nov) == int64_t{0})) {
          return nw0;
        } else if ((!al_is_int(a)) && (nw0 == w0a) && (nw1 == w1a) && al_eq(nov, ova)) {
          return a;
        } else {
          return al_cons(nw0, al_cons(nw1, nov));
        }
      }
    }
  }
}

/// True when any slot in 57-bit word `w` (starting at `slot`, bounded to `rem` lanes) is raw (`5/6/7`) below `hi` or `'uninit` (`4`) below `lo`.
[[nodiscard]] bool xav_rs_word_bad_p(int64_t w, int64_t slot, int64_t rem, int64_t lo, int64_t hi) {
  if ((w == int64_t{0}) || (rem <= int64_t{0}) || (slot >= hi)) {
    return false;
  } else {
    const auto c = (w & int64_t{7});
    if ((c >= int64_t{5}) || ((c == int64_t{4}) && (slot < lo))) {
      return true;
    } else {
      return xav_rs_word_bad_p(
        al_shr(w, int64_t{3}),
        al_fx_add(slot, int64_t{1}),
        al_fx_sub(rem, int64_t{1}),
        lo,
        hi
      );
    }
  }
}

/// Clear every `'fx` (code 1) 3-bit lane in 57-bit word `w` to `0` (`nil`), bounded by `sh < 57`.
[[nodiscard]] int64_t xav_rs_word_drop_fx(int64_t w, int64_t cur, int64_t sh) {
  if ((cur == int64_t{0}) || (sh >= int64_t{57})) {
    return w;
  } else if ((cur & int64_t{7}) == int64_t{1}) {
    return xav_rs_word_drop_fx(
      (w & (al_shl(int64_t{7}, sh) ^ int64_t{-1})),
      al_shr(cur, int64_t{3}),
      al_fx_add(sh, int64_t{3})
    );
  } else {
    return xav_rs_word_drop_fx(w, al_shr(cur, int64_t{3}), al_fx_add(sh, int64_t{3}));
  }
}

/// Test whether GPR `r` is marked non-fixnum-tagged in the 16-bit `nfx` mask.
[[nodiscard]] bool xav_nfx_p(int64_t nfx, int64_t r) {
  return (!((nfx & xav_bit(r)) == int64_t{0}));
}

/// Set GPR `r`'s non-fixnum bit in the 16-bit `nfx` mask.
[[nodiscard]] int64_t xav_nfx_set(int64_t nfx, int64_t r) {
  return (nfx | xav_bit(r));
}

/// Clear GPR `r`'s non-fixnum bit in the low 16 bits of `nfx`, preserving packed MUST-nil bits 16..59.
[[nodiscard]] int64_t xav_nfx_clr(int64_t nfx, int64_t r) {
  return (nfx & (xav_bit(r) ^ int64_t{-1}));
}

/// Set or clear GPR `r`'s non-fixnum bit in `nfx` according to `flag`.
[[nodiscard]] int64_t xav_nfx_put(int64_t nfx, int64_t r, auto flag) {
  if (al_truthy(flag)) {
    return xav_nfx_set(nfx, r);
  } else {
    return xav_nfx_clr(nfx, r);
  }
}

/// Format an x86-64 GPR index (0..15) as its canonical register name for diagnostics.
[[nodiscard]] std::string xav_reg_name(int64_t r) {
  const auto xar_case_k = r;
  switch (al_int(xar_case_k)) {
    case int64_t{0}:
    {
      return "rax";
    }
    case int64_t{1}:
    {
      return "rcx";
    }
    case int64_t{2}:
    {
      return "rdx";
    }
    case int64_t{3}:
    {
      return "rbx";
    }
    case int64_t{4}:
    {
      return "rsp";
    }
    case int64_t{5}:
    {
      return "rbp";
    }
    case int64_t{6}:
    {
      return "rsi";
    }
    case int64_t{7}:
    {
      return "rdi";
    }
    case int64_t{8}:
    {
      return "r8";
    }
    case int64_t{9}:
    {
      return "r9";
    }
    case int64_t{10}:
    {
      return "r10";
    }
    case int64_t{11}:
    {
      return "r11";
    }
    case int64_t{12}:
    {
      return "r12";
    }
    case int64_t{13}:
    {
      return "r13";
    }
    case int64_t{14}:
    {
      return "r14";
    }
    case int64_t{15}:
    {
      return "r15";
    }
    default: {
      return al_cat("r?", al_str(r));
    }
  }
}

/// Normalize numeric or string IR labels into a unified map key.
[[nodiscard]] AlVal xav_lbl_key(auto lbl) {
  if (al_is_int(lbl)) {
    return al_cat(".L#", al_str(lbl));
  } else {
    return lbl;
  }
}

/// Validate that a conditional jump/cmov mnemonic suffix is one of the 14 supported x86-64 codes.
[[nodiscard]] bool xav_valid_cc_p(auto cc) {
  if (!al_is_str(cc)) {
    return false;
  } else {
    return (al_equal(cc, "e") ||
      al_equal(cc, "ne") ||
      al_equal(cc, "l") ||
      al_equal(cc, "le") ||
      al_equal(cc, "g") ||
      al_equal(cc, "ge") ||
      al_equal(cc, "b") ||
      al_equal(cc, "be") ||
      al_equal(cc, "a") ||
      al_equal(cc, "ae") ||
      al_equal(cc, "o") ||
      al_equal(cc, "no") ||
      al_equal(cc, "s") ||
      al_equal(cc, "ns"));
  }
}

/// Non-returning trap/error/unwind labels in Alien runtime (audited against src/xa_rt_*.aln;
/// NEVER wildcard rt_sb_ or rt_sandbox_ because rt_sandbox_tick & rt_sb_chk_cap return normally!).
/// Dispatches on byte 3 after confirming the "rt_" prefix for O(1) rejection of non-trap symbols.
[[nodiscard]] bool xav_trap_label_p(auto lbl) {
  if (!(al_is_str(lbl) && (al_len(lbl) >= int64_t{6}) && al_string_eq_at(lbl, int64_t{0}, "rt_"))) {
    return false;
  } else {
    const auto xar_case_k = al_at_c<3>(lbl);
    if (al_is_int(xar_case_k)) {
      switch (al_int(xar_case_k)) {
        case int64_t{98}:
        {
          return (al_equal(lbl, "rt_b_error") ||
            al_equal(lbl, "rt_b_error_str") ||
            al_equal(lbl, "rt_b_error_sb") ||
            al_equal(lbl, "rt_bytes_notstr") ||
            al_equal(lbl, "rt_bad_ret"));
        }
        case int64_t{99}:
        {
          return (al_equal(lbl, "rt_cap_err") || al_equal(lbl, "rt_contract_err"));
        }
        case int64_t{100}:
        {
          return al_equal(lbl, "rt_div_zero");
        }
        case int64_t{101}:
        {
          return (al_string_eq_at(lbl, int64_t{0}, "rt_err_") && (!(al_equal(lbl, "rt_err_i64_msg"))));
        }
        case int64_t{102}:
        {
          return (al_equal(lbl, "rt_fatal") || al_equal(lbl, "rt_fx_ovf"));
        }
        case int64_t{103}:
        {
          return al_equal(lbl, "rt_gc_oom");
        }
        case int64_t{105}:
        {
          return al_equal(lbl, "rt_io_err");
        }
        case int64_t{111}:
        {
          return (al_equal(lbl, "rt_oom") || al_equal(lbl, "rt_oob_err"));
        }
        case int64_t{112}:
        {
          return al_equal(lbl, "rt_prim_oob");
        }
        case int64_t{115}:
        {
          return (al_string_eq_at(lbl, int64_t{0}, "rt_sb_unwind") ||
            al_equal(lbl, "rt_sandbox_fuel_err") ||
            al_equal(lbl, "rt_sandbox_mem_err") ||
            al_equal(lbl, "rt_sandbox_stack_err") ||
            al_equal(lbl, "rt_sb_stack_err") ||
            al_equal(lbl, "rt_sb_cap_err") ||
            al_equal(lbl, "rt_sb_bad_lim") ||
            al_equal(lbl, "rt_sb_bad_arity") ||
            al_equal(lbl, "rt_sb_fn_notstr") ||
            al_equal(lbl, "rt_sb_nested_err") ||
            al_equal(lbl, "rt_sb_nested_sb_err") ||
            al_equal(lbl, "rt_sb_nested_try_err") ||
            al_equal(lbl, "rt_sb_do_longjmp"));
        }
        case int64_t{116}:
        {
          return al_equal(lbl, "rt_type_err");
        }
        case int64_t{117}:
        {
          return al_equal(lbl, "rt_unwind_return");
        }
        default: break;
      }
    }
    return false;
  }
}

/// O(1) byte-dispatched check for variadic `(rdi=argc, rsi=argv)` runtime helpers matching `xa-be-x64-rt-variadic-p`.
[[nodiscard]] bool xav_rt_variadic_name_p(std::string lbl) {
  if (!((al_len(lbl) >= int64_t{8}) && al_string_eq_at(lbl, int64_t{0}, "rt_b_"))) {
    return false;
  } else {
    const auto xar_case_k = al_at_c<5>(lbl);
    if (al_is_int(xar_case_k)) {
      switch (al_int(xar_case_k)) {
        case int64_t{97}:
        {
          return (al_equal(lbl, "rt_b_append") || al_equal(lbl, "rt_b_apply") || al_equal(lbl, "rt_b_add"));
        }
        case int64_t{101}:
        {
          return al_equal(lbl, "rt_b_error");
        }
        case int64_t{102}:
        {
          return (al_equal(lbl, "rt_b_funcall") || al_equal(lbl, "rt_b_fx_sub_v"));
        }
        case int64_t{108}:
        {
          return al_equal(lbl, "rt_b_list");
        }
        case int64_t{109}:
        {
          return (al_equal(lbl, "rt_b_mul") || al_equal(lbl, "rt_b_map_new"));
        }
        case int64_t{112}:
        {
          return (al_equal(lbl, "rt_b_print") || al_equal(lbl, "rt_b_print_err"));
        }
        case int64_t{115}:
        {
          return (al_equal(lbl, "rt_b_string_append") || al_equal(lbl, "rt_b_sub"));
        }
        case int64_t{118}:
        {
          return al_equal(lbl, "rt_b_vec");
        }
        case int64_t{120}:
        {
          return (al_equal(lbl, "rt_b_xa_jit_sandbox") ||
            al_equal(lbl, "rt_b_xa_jit_sandbox_stats") ||
            al_equal(lbl, "rt_b_xa_jit_sandbox_isolated"));
        }
        default: break;
      }
    }
    return false;
  }
}

/// Populate a HAMT membership set from a list of keys via checked higher-order fold.
template <typename K = AlVal>
[[nodiscard]] std::unordered_map<K, bool> xav_build_set_loop(std::vector<K> xs, std::unordered_map<K, bool> m) {
  return xav_list_fold(
    [=](std::unordered_map<K, bool> acc, K x) -> std::unordered_map<K, bool> {
      return al_put(acc, x, true);
    },
    m,
    xs
  );
}

/// Map a list of keys to a shared value via checked higher-order fold.
template <typename K = AlVal, typename V = AlVal>
[[nodiscard]] std::unordered_map<K, V> xav_build_mask_map_loop(std::vector<K> xs, V mask, std::unordered_map<K, V> m) {
  return xav_list_fold(
    [=](std::unordered_map<K, V> acc, K x) -> std::unordered_map<K, V> {
      return al_put(acc, x, mask);
    },
    m,
    xs
  );
}

/// Identifies runtime calls whose result in `rax` is raw/unboxed or undefined/clobbered (never a valid GC-traced
/// Alien `val`): integer/u64/bool unboxers and probes, float/vector-scratch helpers returning in `xmm0` or frame
/// scratch, void helpers, and raw/void-returning `rt_ffi_*` helpers.
[[nodiscard]] AlVal xav_rt_i64_unbox_p(auto tgt) {
  return al_or(
    al_equal(tgt, "rt_val_to_i64"),
    [&]() -> AlVal {
      return al_or(
        al_equal(tgt, "rt_val_to_raw_i64"),
        [&]() -> AlVal {
          return al_or(
            al_equal(tgt, "rt_w1d_val_to_low_u64"),
            [&]() -> AlVal {
              return al_or(
                al_equal(tgt, "rt_w1d_in_nursery"),
                [&]() -> AlVal {
                  return al_or(
                    al_equal(tgt, "rt_w1d_strbuf_writable"),
                    [&]() -> AlVal {
                      return al_or(
                        al_equal(tgt, "rt_w1d_vec_writable"),
                        [&]() -> AlVal {
                          return al_or(
                            al_equal(tgt, "rt_w1f_u8_copy_fast"),
                            [&]() -> AlVal {
                              return al_or(
                                al_equal(tgt, "rt_x64_u8_copy_fast"),
                                [&]() -> AlVal {
                                  return al_or(
                                    al_equal(tgt, "rt_x64_u8_copy_avx512"),
                                    [&]() -> AlVal {
                                      return al_or(
                                        al_equal(tgt, "rt_w1d_hash_seed"),
                                        [&]() -> AlVal {
                                          return al_or(
                                            al_equal(tgt, "rt_b_i64_bit_raw"),
                                            [&]() -> AlVal {
                                              return al_or(
                                                al_equal(tgt, "rt_cmp"),
                                                [&]() -> AlVal {
                                                  return al_or(
                                                    al_equal(tgt, "rt_cmp_i"),
                                                    [&]() -> AlVal {
                                                      return al_or(
                                                        al_equal(tgt, "rt_equal_bool"),
                                                        [&]() -> AlVal {
                                                          return al_or(
                                                            al_equal(tgt, "rt_f32_to_f16"),
                                                            [&]() -> AlVal {
                                                              return al_or(
                                                                al_equal(tgt, "rt_f64_unbox"),
                                                                [&]() -> AlVal {
                                                                  return al_or(
                                                                    al_equal(tgt, "rt_f64_from_i64_u"),
                                                                    [&]() -> AlVal {
                                                                      return al_or(
                                                                        al_equal(tgt, "rt_f64_both"),
                                                                        [&]() -> AlVal {
                                                                          return al_or(
                                                                            al_equal(tgt, "rt_f16_to_f32"),
                                                                            [&]() -> AlVal {
                                                                              return al_or(
                                                                                al_equal(tgt, "rt_b_f64_vec_sum_u"),
                                                                                [&]() -> AlVal {
                                                                                  return al_or(
                                                                                    al_equal(tgt, "rt_b_f64_vec_dot_u"),
                                                                                    [&]() -> AlVal {
                                                                                      return al_or(
                                                                                        al_equal(tgt, "rt_ext_bytes_f32_dot_at_u"),
                                                                                        [&]() -> AlVal {
                                                                                          return al_or(
                                                                                            al_equal(tgt, "rt_ext_bytes_f32_l2_at_u"),
                                                                                            [&]() -> AlVal {
                                                                                              return al_or(
                                                                                                al_equal(tgt, "rt_fma_soft_f64"),
                                                                                                [&]() -> AlVal {
                                                                                                  return al_or(
                                                                                                    al_equal(tgt, "rt_fma_soft_f32"),
                                                                                                    [&]() -> AlVal {
                                                                                                      return al_or(
                                                                                                        al_equal(tgt, "rt_fmsub_soft_f64"),
                                                                                                        [&]() -> AlVal {
                                                                                                          return al_or(
                                                                                                            al_equal(tgt, "rt_fmsub_soft_f32"),
                                                                                                            [&]() -> AlVal {
                                                                                                              return al_or(
                                                                                                                al_equal(tgt, "rt_soft_f64_floor"),
                                                                                                                [&]() -> AlVal {
                                                                                                                  return al_or(
                                                                                                                    al_equal(tgt, "rt_soft_f64_ceil"),
                                                                                                                    [&]() -> AlVal {
                                                                                                                      return al_or(
                                                                                                                        al_equal(tgt, "rt_soft_f64_trunc"),
                                                                                                                        [&]() -> AlVal {
                                                                                                                          return al_or(
                                                                                                                            al_equal(tgt, "rt_soft_f64_round"),
                                                                                                                            [&]() -> AlVal {
                                                                                                                              return al_or(
                                                                                                                                al_equal(tgt, "rt_rem_slot"),
                                                                                                                                [&]() -> AlVal {
                                                                                                                                  return al_or(
                                                                                                                                    al_equal(tgt, "rt_arena_enter"),
                                                                                                                                    [&]() -> AlVal {
                                                                                                                                      return al_or(
                                                                                                                                        al_equal(tgt, "rt_arena_unwind_to"),
                                                                                                                                        [&]() -> AlVal {
                                                                                                                                          return al_or(
                                                                                                                                            al_equal(tgt, "rt_arena_unwind_to_depth"),
                                                                                                                                            [&]() -> AlVal {
                                                                                                                                              return al_or(
                                                                                                                                                al_equal(tgt, "rt_arena_exit_mv"),
                                                                                                                                                [&]() -> AlVal {
                                                                                                                                                  return al_or(
                                                                                                                                                    al_equal(tgt, "rt_sandbox_tick"),
                                                                                                                                                    [&]() -> AlVal {
                                                                                                                                                      return al_or(
                                                                                                                                                        al_equal(tgt, "rt_ffi_f64_dot_ptr_u"),
                                                                                                                                                        [&]() -> AlVal {
                                                                                                                                                          return al_or(
                                                                                                                                                            al_equal(tgt, "rt_ffi_read_f64_u"),
                                                                                                                                                            [&]() -> AlVal {
                                                                                                                                                              return al_or(
                                                                                                                                                                al_equal(tgt, "rt_ffi_read_f32_u"),
                                                                                                                                                                [&]() -> AlVal {
                                                                                                                                                                  return al_or(
                                                                                                                                                                    al_equal(tgt, "rt_ffi_cleanup_pop_one"),
                                                                                                                                                                    [&]() -> AlVal {
                                                                                                                                                                      return al_or(
                                                                                                                                                                        al_equal(tgt, "rt_ffi_cleanup_unwind"),
                                                                                                                                                                        [&]() -> AlVal {
                                                                                                                                                                          return al_or(
                                                                                                                                                                            al_equal(tgt, "rt_ffi_set_last_err"),
                                                                                                                                                                            [&]() -> AlVal {
                                                                                                                                                                              return al_or(
                                                                                                                                                                                al_equal(tgt, "rt_ffi_clear_last_err"),
                                                                                                                                                                                [&]() -> AlVal {
                                                                                                                                                                                  return al_or(
                                                                                                                                                                                    al_equal(tgt, "rt_ffi_set_last_err_val"),
                                                                                                                                                                                    [&]() -> AlVal {
                                                                                                                                                                                      return al_or(
                                                                                                                                                                                        al_equal(tgt, "rt_ffi_set_last_err_val_h"),
                                                                                                                                                                                        [&]() -> AlVal {
                                                                                                                                                                                          return al_or(
                                                                                                                                                                                            (al_is_str(tgt) && al_string_eq_at(tgt, int64_t{0}, "rt_ffi_val_to_")),
                                                                                                                                                                                            [&]() -> AlVal {
                                                                                                                                                                                              return (xav_amir_vec_scratch_size(tgt) > int64_t{0});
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

/// Strictly non-allocating rt_* helpers (verified via CFG fixed-point over src/xa_rt_*.aln)
[[nodiscard]] XaiStrSet xav_rt_strict_noalloc_set() {
  return xav_build_set_loop(
    al_list(
      "rt_b_car",
      "rt_b_cdr",
      "rt_b_cadr",
      "rt_b_cddr",
      "rt_b_caar",
      "rt_b_cdar",
      "rt_b_null",
      "rt_b_not",
      "rt_b_pairp",
      "rt_b_symbolp",
      "rt_b_stringp",
      "rt_b_numberp",
      "rt_b_vecp",
      "rt_b_mapp",
      "rt_b_slicep",
      "rt_b_pidp",
      "rt_b_f64p",
      "rt_b_i64_vecp",
      "rt_b_f64_vecp",
      "rt_b_f32_vecp",
      "rt_b_i32_vecp",
      "rt_b_u8_vecp",
      "rt_b_functionp",
      "rt_b_futurep",
      "rt_b_string_length",
      "rt_b_vec_len",
      "rt_b_map_len",
      "rt_b_slice_len",
      "rt_b_i64_vec_len",
      "rt_b_f64_vec_len",
      "rt_b_f32_vec_len",
      "rt_b_i32_vec_len",
      "rt_b_u8_vec_len",
      "rt_b_len",
      "rt_b_length",
      "rt_b_char_code",
      "rt_b_char_code_at",
      "rt_b_eq",
      "rt_b_equal",
      "rt_equal_bool",
      "rt_cmp",
      "rt_cmp_i",
      "rt_b_fx_add",
      "rt_b_fx_sub",
      "rt_b_fx_sub_v",
      "rt_b_fx_mul",
      "rt_b_fx_div",
      "rt_b_fx_mod",
      "rt_b_fx_lt",
      "rt_b_fx_gt",
      "rt_b_fx_le",
      "rt_b_fx_ge",
      "rt_b_fx_eq",
      "rt_b_lt",
      "rt_b_le",
      "rt_b_gt",
      "rt_b_ge",
      "rt_b_num_eq",
      "rt_b_fxand",
      "rt_b_fxor",
      "rt_b_fxxor",
      "rt_b_fxshl",
      "rt_b_fxshr",
      "rt_b_bytes_skip_ws",
      "rt_b_bytes_scan_atom",
      "rt_b_bytes_find_byte",
      "rt_b_bytes_u32_at",
      "rt_b_bytes_u16_at",
      "rt_b_bytes_u56_at",
      "rt_b_bytes_u16be_at",
      "rt_b_bytes_u32be_at",
      "rt_b_fxmulhi",
      "rt_w1d_val_to_low_u64",
      "rt_b_u64_add_carry",
      "rt_b_u64_sub_borrow",
      "rt_b_u64_eq",
      "rt_b_u64_lt",
      "rt_b_u64_le",
      "rt_b_u64_gt",
      "rt_b_u64_ge",
      "rt_b_i64_bit_raw",
      "rt_b_i64_popcnt",
      "rt_b_i64_ctz",
      "rt_b_i64_clz",
      "rt_b_bytes_byte",
      "rt_b_bytes_find_non_ascii",
      "rt_b_bytes_find_byte_in",
      "rt_b_crc32_ieee_str",
      "rt_b_crc32_ieee_u8_vec",
      "rt_b_adler32_update",
      "rt_b_adler32_combine",
      "rt_ext_bytes_len",
      "rt_ext_bytes_u8_at",
      "rt_ext_bytes_u16_at",
      "rt_ext_bytes_u32_at",
      "rt_ext_bytes_eq",
      "rt_ext_bytes_eq_str_at",
      "rt_ext_bytes_cmp_str_range",
      "rt_ext_bytes_crc32c",
      "rt_ext_bytes_f32_dot_at_u",
      "rt_ext_bytes_f32_l2_at_u",
      "rt_mut_bytes_len",
      "rt_mut_bytes_u8_at",
      "rt_mut_bytes_u16_at",
      "rt_mut_bytes_u32_at",
      "rt_mut_bytes_set_u8",
      "rt_mut_bytes_set_u16",
      "rt_mut_bytes_set_u32",
      "rt_mut_bytes_set_i64",
      "rt_mut_bytes_fill",
      "rt_mut_bytes_copy_from",
      "rt_mut_bytes_swizzle4",
      "rt_mut_bytes_color_conv",
      "rt_mut_bytes_png_unfilter",
      "rt_mut_bytes_yuv420_to_rgba",
      "rt_b_bytes_find_json_special",
      "rt_b_bytes_skip_json_ws",
      "rt_b_bytes_find_html_special",
      "rt_fma_soft_f64",
      "rt_fma_soft_f32",
      "rt_fmsub_soft_f64",
      "rt_fmsub_soft_f32",
      "rt_w1d_strbuf_writable",
      "rt_w1d_in_nursery",
      "rt_w1d_vec_writable",
      "rt_w1d_hash_seed",
      "rt_x64_wr_slow",
      "rt_w1f_u8_copy_fast",
      "rt_x64_u8_copy_fast",
      "rt_x64_u8_copy_avx512",
      "rt_b_i32_vec_ref",
      "rt_b_u8_vec_ref",
      "rt_b_u8_vec_u16_at",
      "rt_b_u8_vec_u32_at",
      "rt_b_u8_vec_u56_at",
      "rt_b_u8_vec_find",
      "rt_b_u8_vec_sum",
      "rt_b_nth",
      "rt_b_assoc",
      "rt_b_member",
      "rt_b_f64_vec_sum_u",
      "rt_b_f64_vec_dot_u",
      "rt_b_map_get",
      "rt_b_map_has",
      "rt_b_map_get_raw",
      "rt_b_map_has_raw",
      "rt_b_map_get_sym_raw",
      "rt_b_map_has_sym_raw",
      "rt_b_map_get_id_sub",
      "rt_b_map_get_str_sub",
      "rt_map_get_str_range",
      "rt_b_string_eq_at",
      "rt_b_string_find",
      "rt_b_slice_ref",
      "rt_b_slice_eq",
      "rt_str_range_eq",
      "rt_b_f64_eq",
      "rt_b_f64_lt",
      "rt_b_f64_gt",
      "rt_f64_unbox",
      "rt_f64_from_i64_u",
      "rt_f64_both",
      "rt_big_cmp_abs",
      "rt_crc32c_hw",
      "rt_el_core",
      "rt_ryu_ent_mv",
      "rt_slice_chk",
      "rt_sha256_blocks_shani",
      "rt_sha1_blocks_shani",
      "rt_ffi_find_json_special",
      "rt_ffi_skip_json_ws",
      "rt_ffi_span_eq",
      "rt_ffi_memeq",
      "rt_ffi_copy_at",
      "rt_ffi_memcpy",
      "rt_ffi_memset",
      "rt_ffi_read_u8",
      "rt_ffi_write_u8",
      "rt_ffi_read_i64_fx",
      "rt_ffi_read_i32",
      "rt_ffi_read_u32",
      "rt_ffi_write_i32",
      "rt_ffi_read_u16",
      "rt_ffi_write_u16",
      "rt_ffi_write_i64",
      "rt_ffi_write_f64",
      "rt_ffi_write_f32",
      "rt_ffi_read_f64_u",
      "rt_ffi_read_f32_u",
      "rt_ffi_write_f64_u",
      "rt_ffi_write_f32_u",
      "rt_ffi_err_int_ovf",
      "rt_ffi_read_u32_be",
      "rt_ffi_write_u32_be",
      "rt_ffi_write_u64_be",
      "rt_ffi_f64_dot_ptr_u",
      "rt_ffi_scan_copy_json_str",
      "rt_ffi_parse_i64_to",
      "rt_ffi_parse_f64_to",
      "rt_ffi_zc_aes128_gcm_seal",
      "rt_ffi_zc_aes128_gcm_open",
      "rt_ffi_zc_aes128_gcm_open_noclobb",
      "rt_ffi_zc_aes256_gcm_seal",
      "rt_ffi_zc_aes256_gcm_open",
      "rt_ffi_zc_aes256_gcm_open_noclobb",
      "rt_ffi_zc_chacha20_poly1305_seal",
      "rt_ffi_zc_chacha20_poly1305_open",
      "rt_ffi_zc_chacha20_poly1305_open_noclobb",
      "rt_ffi_zc_sha256",
      "rt_ffi_zc_hmac_sha256",
      "rt_ffi_zc_hmac_sha256_trunc",
      "rt_ffi_zc_aes128_ecb_block",
      "rt_ffi_zc_aes256_ecb_block",
      "rt_ffi_zc_chacha20_block",
      "rt_ffi_zc_chacha20_hp_mask",
      "rt_ffi_zc_chacha20_xor",
      "rt_ffi_zc_aes128_ecb_ctx_init",
      "rt_ffi_zc_aes128_ecb_ctx_encrypt_block",
      "rt_ffi_zc_aes128_ecb_ctx_hp_mask",
      "rt_ffi_zc_aes128_ecb_ctx_wipe",
      "rt_ffi_zc_aes256_ecb_ctx_init",
      "rt_ffi_zc_aes256_ecb_ctx_encrypt_block",
      "rt_ffi_zc_aes256_ecb_ctx_hp_mask",
      "rt_ffi_zc_aes256_ecb_ctx_wipe",
      "rt_ffi_zc_aes128_gcm_ctx_init",
      "rt_ffi_zc_aes128_gcm_ctx_seal",
      "rt_ffi_zc_aes128_gcm_ctx_open",
      "rt_ffi_zc_aes128_gcm_ctx_open_noclobb",
      "rt_ffi_zc_aes128_gcm_ctx_wipe",
      "rt_ffi_zc_aes256_gcm_ctx_init",
      "rt_ffi_zc_aes256_gcm_ctx_seal",
      "rt_ffi_zc_aes256_gcm_ctx_open",
      "rt_ffi_zc_aes256_gcm_ctx_open_noclobb",
      "rt_ffi_zc_aes256_gcm_ctx_wipe",
      "rt_ffi_zc_hkdf_sha256_extract",
      "rt_ffi_zc_hkdf_sha256_expand",
      "rt_ffi_zc_hkdf_sha256_expand_label",
      "rt_b_secret_slot_aes128_hp_mask5",
      "rt_ffi_read_leb128_to",
      "rt_ffi_read_zigzag_to",
      "rt_ffi_read_zigzag_array",
      "rt_ffi_write_i64_dec",
      "rt_ffi_write_leb128",
      "rt_ffi_write_zigzag",
      "rt_ffi_write_zigzag_from",
      "rt_ffi_write_zigzag_array",
      "rt_ffi_crc32",
      "rt_ffi_crc32c",
      "rt_ffi_find_byte",
      "rt_ffi_write_i32_vec",
      "rt_val_to_i64",
      "rt_val_to_raw_i64",
      "rt_rem_slot",
      "rt_cell_set",
      "rt_sandbox_tick",
      "rt_sb_chk_cap",
      "rt_tail_guard_chk",
      "rt_arena_unwind_to",
      "rt_arena_unwind_to_depth",
      "rt_fma_soft_f64",
      "rt_fma_soft_f32",
      "rt_fmsub_soft_f64",
      "rt_fmsub_soft_f32",
      "rt_fma_soft_v2f64",
      "rt_fma_soft_v4f32",
      "rt_f16_to_f32",
      "rt_f32_to_f16",
      "rt_f16_widen_v",
      "rt_f16_narrow_v",
      "rt_soft_f64_floor",
      "rt_soft_f64_ceil",
      "rt_soft_f64_trunc",
      "rt_soft_f64_round"
    ),
    AlMap{}
  );
}

/// Decode an uncounted no-heap-regs `[rbp - 8]` tag `0x5A5A5A00 | (q12 << 4) | q13` into its 8-bit `(q12<<4)|q13`
/// payload (with `q12`/`q13` in `{0, 2..6}`, at least one non-zero and distinct), or `0` for any other immediate.
[[nodiscard]] int64_t xav_amir_nhr_hdr_meta(int64_t imm) {
  if (!(al_shr(imm, int64_t{8}) == int64_t{5921370})) {
    return int64_t{0};
  } else {
    const auto q12 = (al_shr(imm, int64_t{4}) & int64_t{15});
    const auto q13 = (imm & int64_t{15});
    const auto ok12 = ((q12 == int64_t{0}) || ((q12 >= int64_t{2}) && (q12 <= int64_t{6})));
    const auto ok13 = ((q13 == int64_t{0}) || ((q13 >= int64_t{2}) && (q13 <= int64_t{6})));
    if (al_truthy(ok12) &&
      al_truthy(ok13) &&
      ((q12 > int64_t{0}) || (q13 > int64_t{0})) &&
      ((q12 == int64_t{0}) || (q13 == int64_t{0}) || (!(q12 == q13)))) {
      return (imm & int64_t{255});
    } else {
      return int64_t{0};
    }
  }
}

/// Leaf rt_* helpers proven by x86-64 disassembly to ONLY write rax(0) on all returning paths (preserve all other GPRs and all XMM0..15).
[[nodiscard]] XaiStrSet xav_rt_rax_only_set() {
  return xav_build_set_loop(
    al_list(
      "rt_b_car",
      "rt_b_cdr",
      "rt_b_map_len",
      "rt_b_string_length",
      "rt_b_char_code",
      "rt_sb_chk_cap"
    ),
    AlMap{}
  );
}

/// Leaf rt_* helpers proven by x86-64 disassembly to clobber only (rax, rcx, rdx, rsi) and preserve rdi, r8..r11, and XMM0..15.
[[nodiscard]] XaiStrSet xav_rt_cca_preserve_set() {
  return xav_build_set_loop(al_list("rt_b_char_code_at"), AlMap{});
}

/// Audited allowlist of rt_* helpers proven XMM/YMM-clean (zero XMM/YMM writes, zero vzeroupper, zero GC or indirect calls
/// across all returning paths in x86-64 templates). Any rt_* helper NOT listed here or in xav-rt-xmm-partial-map fails
/// closed and clobbers ALL xmm0..15 (65535).
[[nodiscard]] XaiStrSet xav_rt_xmm_preserve_set() {
  return xav_build_set_loop(
    al_list(
      "rt_rem_slot",
      "rt_val_to_i64",
      "rt_val_to_raw_i64",
      "rt_slice_chk",
      "rt_sandbox_tick",
      "rt_sb_chk_cap",
      "rt_b_fx_add",
      "rt_b_fx_sub",
      "rt_b_fx_sub_v",
      "rt_b_fx_mul",
      "rt_b_fx_div",
      "rt_b_fx_mod",
      "rt_b_fx_lt",
      "rt_b_fx_gt",
      "rt_b_fx_le",
      "rt_b_fx_ge",
      "rt_b_fx_eq",
      "rt_b_fxand",
      "rt_b_fxor",
      "rt_b_fxxor",
      "rt_b_fxshl",
      "rt_b_fxshr",
      "rt_b_eq",
      "rt_b_car",
      "rt_b_cdr",
      "rt_b_cadr",
      "rt_b_cddr",
      "rt_b_caar",
      "rt_b_cdar",
      "rt_b_nth",
      "rt_b_null",
      "rt_b_not",
      "rt_b_pairp",
      "rt_b_symbolp",
      "rt_b_stringp",
      "rt_b_numberp",
      "rt_b_vecp",
      "rt_b_mapp",
      "rt_b_slicep",
      "rt_b_pidp",
      "rt_b_f64p",
      "rt_b_i64_vecp",
      "rt_b_f64_vecp",
      "rt_b_f32_vecp",
      "rt_b_i32_vecp",
      "rt_b_u8_vecp",
      "rt_b_functionp",
      "rt_b_futurep",
      "rt_b_len",
      "rt_b_length",
      "rt_b_string_length",
      "rt_b_vec_len",
      "rt_b_map_len",
      "rt_b_slice_len",
      "rt_b_i64_vec_len",
      "rt_b_f64_vec_len",
      "rt_b_f32_vec_len",
      "rt_b_i32_vec_len",
      "rt_b_u8_vec_len",
      "rt_b_i32_vec_ref",
      "rt_b_u8_vec_ref",
      "rt_b_u8_vec_u16_at",
      "rt_b_u8_vec_u32_at",
      "rt_b_u8_vec_u56_at",
      "rt_b_u8_vec_sum",
      "rt_b_char_code",
      "rt_b_char_code_at",
      "rt_b_slice_ref",
      "rt_b_symbol_to_string",
      "rt_b_bytes_byte",
      "rt_b_bytes_u32_at",
      "rt_b_bytes_u16_at",
      "rt_b_bytes_u56_at",
      "rt_b_bytes_u16be_at",
      "rt_b_bytes_u32be_at",
      "rt_b_fxmulhi",
      "rt_w1d_val_to_low_u64",
      "rt_b_u64_add_carry",
      "rt_b_u64_sub_borrow",
      "rt_b_u64_eq",
      "rt_b_u64_lt",
      "rt_b_u64_le",
      "rt_b_u64_gt",
      "rt_b_u64_ge",
      "rt_b_i64_bit_raw",
      "rt_b_i64_popcnt",
      "rt_b_i64_ctz",
      "rt_b_i64_clz",
      "rt_w1d_strbuf_writable",
      "rt_b_bytes_write_file",
      "rt_b_make_map",
      "rt_b_map_get_id_sub",
      "rt_b_write_file",
      "rt_b_write_stdout",
      "rt_b_print_str",
      "rt_b_print_err_str",
      "rt_b_error_str",
      "rt_b_append_file",
      "rt_b_write_elf_raw",
      "rt_b_cli_args",
      "rt_b_sys_mkdir",
      "rt_b_sys_rename",
      "rt_b_sys_unlink",
      "rt_b_unix_accept",
      "rt_b_unix_close",
      "rt_b_unix_connect",
      "rt_b_unix_listen",
      "rt_b_unix_write",
      "rt_b_unix_write_bounded",
      "rt_b_proc_write",
      "rt_b_proc_wait"
    ),
    AlMap{}
  );
}

/// Audited partial XMM clobber masks for non-vzeroupper rt_* helpers whose x86-64 disassembly touches a bounded
/// subset of XMM registers. Any routine that executes vzeroupper (clobbering upper YMM0..15) is omitted so it
/// fails closed to 65535.
[[nodiscard]] XaiStrIntMap xav_rt_xmm_partial_map() {
  [[maybe_unused]] const auto _x_th_1 = AlMap{};
  [[maybe_unused]] const auto _x_th_2 = xav_build_mask_map_loop(al_list("rt_b_string_ref"), int64_t{1}, _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = xav_build_mask_map_loop(
    al_list("rt_cmp", "rt_cmp_i", "rt_b_lt", "rt_b_gt", "rt_b_le", "rt_b_ge", "rt_b_num_eq"),
    int64_t{3},
    _x_th_2
  );
  [[maybe_unused]] const auto _x_th_4 = xav_build_mask_map_loop(
    al_list(
      "rt_b_f64_i64",
      "rt_b_f64_sqrt",
      "rt_b_f64_to_int",
      "rt_b_f64_to_str",
      "rt_b_f64_vec_from_list",
      "rt_b_print",
      "rt_b_print_err",
      "rt_b_at",
      "rt_b_format_sexp"
    ),
    int64_t{15},
    _x_th_3
  );
  [[maybe_unused]] const auto _x_th_5 = xav_build_mask_map_loop(
    al_list(
      "rt_b_f64",
      "rt_b_f64_add",
      "rt_b_f64_sub",
      "rt_b_f64_mul",
      "rt_b_f64_div",
      "rt_b_f64_floor",
      "rt_b_f64_ceil",
      "rt_b_f64_trunc",
      "rt_b_f64_eq",
      "rt_b_f64_lt",
      "rt_b_f64_gt",
      "rt_b_int",
      "rt_b_f64_vec_set",
      "rt_fbip_f64_vec_set"
    ),
    int64_t{32783},
    _x_th_4
  );
  return xav_build_mask_map_loop(
    al_list("rt_b_sha256", "rt_b_hmac_sha256", "rt_b_node_connect"),
    int64_t{32767},
    _x_th_5
  );
}

/// Tables record passed around: (list strict-noalloc-set rax-only-set cca-set xmm-preserve-set xmm-partial-map)
[[nodiscard]] std::vector<AlVal> xav_make_rt_tables() {
  return std::vector<AlVal>{
    xav_rt_strict_noalloc_set(),
    xav_rt_rax_only_set(),
    xav_rt_cca_preserve_set(),
    xav_rt_xmm_preserve_set(),
    xav_rt_xmm_partial_map(),
  };
}

/// Fallback k-step walk for legacy list-shaped runtime tables.
// local
[[nodiscard]] AlVal xav_rt_tbl_list(auto rt_tbls, int64_t k, auto dflt) {
  if (!al_is_pair(rt_tbls)) {
    return dflt;
  } else if (k <= int64_t{0}) {
    return al_head(rt_tbls);
  } else {
    return xav_rt_tbl_list(al_tail(rt_tbls), al_fx_sub(k, int64_t{1}), dflt);
  }
}

/// Slot `k` of the runtime tables record (O(1) on vec `tbls`, k-step walk on legacy list `rt-tbls`), or `dflt`.
[[nodiscard]] AlVal xav_rt_tbl(auto rt_tbls, int64_t k, auto dflt) {
  if (al_is_vec(rt_tbls)) {
    if ((k >= int64_t{0}) && (k < al_len(rt_tbls))) {
      return al_at(rt_tbls, k);
    } else {
      return dflt;
    }
  } else {
    return xav_rt_tbl_list(rt_tbls, k, dflt);
  }
}

/// Return true if `fn-name` is in `mir-nhr` (O(1) cached slot 18 on per-fn vec `rt-tbls`, else map lookup).
[[nodiscard]] bool xav_rt_in_nhr_p(auto rt_tbls, std::string fn_name) {
  if (al_is_vec(rt_tbls) && (al_len(rt_tbls) >= int64_t{22})) {
    return al_truthy(al_at_c<18>(rt_tbls));
  } else {
    const auto mnhr = xav_rt_tbl(rt_tbls, int64_t{5}, nullptr);
    return ((!al_is_null(mnhr)) && al_has(mnhr, fn_name));
  }
}

/// Return true if `fn-name` is a bound AIR-L `raw-mv` function (O(1) cached slot 19 on per-fn vec `rt-tbls`).
[[nodiscard]] bool xav_rt_in_raw_mv_p(auto rt_tbls, std::string fn_name) {
  if (al_is_vec(rt_tbls) && (al_len(rt_tbls) >= int64_t{22})) {
    return al_truthy(al_at_c<19>(rt_tbls));
  } else {
    const auto rm = xav_rt_tbl(rt_tbls, int64_t{16}, nullptr);
    return ((!al_is_null(rm)) && al_has(rm, fn_name));
  }
}

/// Return true if `fn-name` is in `mir-ipra` (O(1) cached slot 21 on per-fn vec `rt-tbls`).
[[nodiscard]] bool xav_rt_in_ipra_p(auto rt_tbls, std::string fn_name) {
  if (al_is_vec(rt_tbls) && (al_len(rt_tbls) >= int64_t{22})) {
    return al_truthy(al_at_c<21>(rt_tbls));
  } else {
    const auto mp = xav_rt_tbl(rt_tbls, int64_t{13}, nullptr);
    return ((!al_is_null(mp)) && al_has(mp, fn_name));
  }
}

/// Convert a register index 0..15 into its single-bit 16-bit mask.
[[nodiscard]] int64_t xav_bit(int64_t r) {
  return al_shl(int64_t{1}, r);
}

/// Normalize a callee label: strip "$u" suffix so xfn_12$u resolves to xfn_12
[[nodiscard]] AlVal xav_norm_callee_fn(auto lbl) {
  if (al_is_str(lbl) && xav_str_ends_with_p(al_narrow<std::string>(lbl), "$u")) {
    return al_sub(lbl, int64_t{0}, al_fx_sub(al_len(lbl), int64_t{2}));
  } else {
    return lbl;
  }
}

/// True for an indirect call, a direct user-function call, or a closure dispatcher that runs the callee and
/// forwards its multi-value return registers (rt_b_funcall tail-jumps into rt_call_clo; rt_b_apply into its apply loop).
[[nodiscard]] bool xav_mv_user_call_p(auto lbl) {
  return (al_is_null(lbl) ||
    al_equal(lbl, "rt_call_clo") ||
    al_equal(lbl, "rt_b_apply") ||
    al_equal(lbl, "rt_b_funcall") ||
    (!(xav_str_starts_with_p(al_narrow<std::string>(lbl), "rt_"))));
}

/// Returns (values gpr-set-clob gpr-clear-clob xmm-set-clob xmm-clear-clob) for a call target
[[nodiscard]] std::tuple<int64_t, int64_t, int64_t, int64_t> xav_call_clobber_masks(auto lbl, auto rt_tbls, XaiStrIntMap fn_mv_min) {
  const auto rax_only = al_if(al_is_vec(rt_tbls), [&]() { return al_at_c<1>(rt_tbls); }, [&]() { return al_nth(int64_t{1}, rt_tbls); });
  const auto cca_set = al_if(al_is_vec(rt_tbls), [&]() { return al_at_c<2>(rt_tbls); }, [&]() { return al_nth(int64_t{2}, rt_tbls); });
  const auto xmm_pres = al_if(al_is_vec(rt_tbls), [&]() { return al_at_c<3>(rt_tbls); }, [&]() { return al_nth(int64_t{3}, rt_tbls); });
  const auto xmm_part = al_if(al_is_vec(rt_tbls), [&]() { return al_at_c<4>(rt_tbls); }, [&]() { return al_nth(int64_t{4}, rt_tbls); });
  if (xav_mv_user_call_p(lbl)) {
    const auto is_f64abi = (al_is_str(lbl) && xav_str_ends_with_p(al_narrow<std::string>(lbl), "$f64"));
    const auto mvn0 = al_if(((!al_is_null(lbl)) && (!(xav_str_starts_with_p(al_narrow<std::string>(lbl), "rt_")))), [&]() { return al_map_get_or(fn_mv_min, xav_norm_callee_fn(lbl), int64_t{1}); }, [&]() { return int64_t{1}; });
    const auto mvn = al_if((mvn0 > int64_t{4}), [&]() { return int64_t{1}; }, [&]() { return mvn0; });
    const auto gclr = [&]() -> AlVal {
      if (mvn >= int64_t{4}) {
        return int64_t{263};
      } else if (mvn == int64_t{3}) {
        return int64_t{7};
      } else if (mvn == int64_t{2}) {
        return int64_t{5};
      } else {
        return int64_t{1};
      }
    }();
    const auto gset = (int64_t{4038} & (gclr ^ int64_t{65535}));
    if (al_truthy(is_f64abi)) {
      return std::make_tuple(int64_t{4039}, int64_t{0}, int64_t{65534}, int64_t{1});
    } else {
      return std::make_tuple(gset, gclr, int64_t{65535}, int64_t{0});
    }
  } else if (al_equal(lbl, "rt_apply_tp")) {
    return std::make_tuple(int64_t{3014}, int64_t{1025}, int64_t{65535}, int64_t{0});
  } else if (al_equal(lbl, "rt_x64_wr_slow")) {
    return std::make_tuple(int64_t{2048}, int64_t{1024}, int64_t{0}, int64_t{0});
  } else if (al_has(rax_only, lbl)) {
    return std::make_tuple(int64_t{0}, int64_t{1}, int64_t{0}, int64_t{0});
  } else if (al_has(cca_set, lbl)) {
    return std::make_tuple(int64_t{70}, int64_t{1}, int64_t{0}, int64_t{0});
  } else if (al_has(xmm_pres, lbl)) {
    return std::make_tuple(int64_t{4038}, int64_t{1}, int64_t{0}, int64_t{0});
  } else if (al_has(xmm_part, lbl)) {
    return std::make_tuple(int64_t{4038}, int64_t{1}, al_narrow<int64_t>(al_get(xmm_part, lbl)), int64_t{0});
  } else if (xav_amir_vec_scratch_size(lbl) > int64_t{0}) {
    return std::make_tuple(int64_t{4038}, int64_t{65537}, int64_t{65535}, int64_t{0});
  } else {
    return std::make_tuple(int64_t{4038}, int64_t{1}, int64_t{65535}, int64_t{0});
  }
}

/// Check that an operand is a valid x86-64 GPR/XMM/YMM register index in 0..15 (an exact fixnum, never an f64).
[[nodiscard]] bool xav_reg_ok_p(auto x) {
  return (al_truthy(fixnump(x)) && (x >= int64_t{0}) && (x <= int64_t{15}));
}

/// Check that a displacement or immediate is an exact integer (never an f64) fitting in a signed 32-bit integer.
[[nodiscard]] bool xav_i32_ok_p(auto x) {
  return (al_truthy(fixnump(x)) && (x >= int64_t{-2147483648}) && (x <= int64_t{2147483647}));
}

/// Check that a 64-bit immediate is an exact integer (never an f64) within signed/unsigned 64-bit bounds.
[[nodiscard]] bool xav_i64_ok_p(auto x) {
  return (al_is_int(x) &&
    (!al_is_f64(x)) &&
    (x >= int64_t{-9223372036854775807LL-1}) &&
    (x <= al_big_int("18446744073709551615")));
}

/// Check exact arity and register/immediate classes for the W13-D numeric MIR forms.
[[nodiscard]] std::optional<std::string> xav_check_fpx_inst(auto ins, std::string fn_name, int64_t idx, int64_t op, int64_t alen) {
  const auto s = xav_i2(ins);
  const auto u = xav_i3(ins);
  const auto ok = al_and(
    xav_reg_ok_p(xav_i1(ins)),
    [&]() -> AlVal {
      return [&]() -> AlVal {
        const auto xar_case_k = op;
        switch (al_int(xar_case_k)) {
          case int64_t{215}:
          case int64_t{216}:
          {
            return ((alen == int64_t{4}) && xav_reg_ok_p(s) && xav_reg_ok_p(u));
          }
          case int64_t{220}:
          {
            return al_and(
              (alen == int64_t{3}),
              [&]() -> AlVal {
                return al_and(fixnump(s), [&]() -> AlVal { return ((s >= int64_t{0}) && (s <= int64_t{255})); });
              }
            );
          }
          case int64_t{221}:
          case int64_t{223}:
          {
            return al_and(
              (alen == int64_t{4}),
              [&]() -> AlVal {
                return al_and(
                  xav_reg_ok_p(s),
                  [&]() -> AlVal {
                    return al_and(fixnump(u), [&]() -> AlVal { return ((u >= int64_t{0}) && (u <= int64_t{255})); });
                  }
                );
              }
            );
          }
          case int64_t{226}:
          {
            return al_and(
              (alen == int64_t{4}),
              [&]() -> AlVal {
                return al_and(
                  xav_reg_ok_p(s),
                  [&]() -> AlVal {
                    return al_and(fixnump(u), [&]() -> AlVal { return (u == int64_t{0}); });
                  }
                );
              }
            );
          }
          default: {
            return ((alen == int64_t{3}) && xav_reg_ok_p(s));
          }
        }
      }();
    }
  );
  if (al_truthy(ok)) {
    return std::nullopt;
  } else {
    return al_cat(fn_name, "@", al_str(idx), ": invalid numeric SIMD operand in op ", al_str(op));
  }
}

/// Check that a branch, call, or RIP-relative label operand is a non-empty string or numeric ID.
[[nodiscard]] bool xav_lbl_operand_ok_p(auto x) {
  return ((al_is_str(x) && (al_len(x) > int64_t{0})) || al_is_int(x));
}

/// Analysis 1: validate opcode range 0..139, arity, register/immediate bounds, SIB rsp-index ban, and label targets.
template <typename V = AlVal>
[[nodiscard]] AlVal xav_check_inst_bounds(auto ins, std::string fn_name, int64_t idx, std::unordered_map<std::string, V> local_lbls, XaiStrSet fn_entries) {
  if (!al_is_pair(ins)) {
    return al_cat(fn_name, "@", al_str(idx), ": instruction is not a list");
  } else {
    const auto op = al_head(ins);
    const auto alen = xav_list_len(ins);
    if ((!al_is_int(op)) || (op < int64_t{0}) || ((op > int64_t{139}) && (!(op == int64_t{142})))) {
      return al_cat(fn_name, "@", al_str(idx), ": opcode out of range 0..139 (or 142): ", al_str(op));
    } else {
      const auto xar_case_k = op;
      if (al_is_int(xar_case_k)) {
        switch (al_int(xar_case_k)) {
          case int64_t{0}:
          {
            if (!((alen == int64_t{2}) && xav_lbl_operand_ok_p(al_nth(int64_t{1}, ins)))) {
              return al_cat(fn_name, "@", al_str(idx), ": malformed label inst");
            } else {
              const auto lbl = al_nth(int64_t{1}, ins);
              if (al_is_str(lbl) && xav_str_starts_with_p(lbl, "rt_")) {
                return al_cat(fn_name, "@", al_str(idx), ": forbidden rt_* label definition in user/std IR: ", lbl);
              } else if (al_is_str(lbl) &&
                (xav_str_ends_with_p(lbl, "$u") ||
                  xav_str_ends_with_p(lbl, "_body") ||
                  xav_str_ends_with_p(lbl, "_ret") ||
                  xav_is_tg_sublabel_p(lbl)) &&
                (!(al_equal(lbl, fn_name) ||
                  al_equal(lbl, al_cat(fn_name, "$u")) ||
                  al_equal(lbl, al_cat(fn_name, "_body")) ||
                  al_equal(lbl, al_cat(fn_name, "_ret")) ||
                  xav_str_starts_with_p(lbl, al_cat(fn_name, "_tg"))))) {
                return al_cat(fn_name, "@", al_str(idx), ": foreign sublabel inside ", fn_name, ": ", lbl);
              } else {
                return nullptr;
              }
            }
          }
          case int64_t{1}:
          case int64_t{22}:
          case int64_t{23}:
          case int64_t{24}:
          case int64_t{25}:
          case int64_t{26}:
          case int64_t{27}:
          case int64_t{28}:
          case int64_t{263}:
          case int64_t{29}:
          case int64_t{30}:
          case int64_t{37}:
          case int64_t{56}:
          case int64_t{69}:
          case int64_t{78}:
          case int64_t{79}:
          case int64_t{80}:
          case int64_t{82}:
          case int64_t{83}:
          case int64_t{84}:
          case int64_t{85}:
          case int64_t{86}:
          case int64_t{87}:
          case int64_t{88}:
          case int64_t{89}:
          case int64_t{90}:
          case int64_t{91}:
          case int64_t{92}:
          case int64_t{93}:
          case int64_t{94}:
          case int64_t{99}:
          case int64_t{100}:
          case int64_t{101}:
          case int64_t{102}:
          case int64_t{116}:
          case int64_t{117}:
          case int64_t{118}:
          case int64_t{119}:
          case int64_t{132}:
          case int64_t{133}:
          case int64_t{139}:
          {
            if ((alen == int64_t{3}) && xav_reg_ok_p(xav_i1(ins)) && xav_reg_ok_p(xav_i2(ins))) {
              return nullptr;
            } else {
              return al_cat(fn_name, "@", al_str(idx), ": invalid reg-reg operand in op ", al_str(op));
            }
          }
          case int64_t{2}:
          case int64_t{14}:
          case int64_t{38}:
          case int64_t{81}:
          case int64_t{95}:
          case int64_t{97}:
          case int64_t{106}:
          case int64_t{111}:
          case int64_t{114}:
          case int64_t{121}:
          case int64_t{126}:
          case int64_t{127}:
          case int64_t{134}:
          case int64_t{135}:
          case int64_t{261}:
          {
            if ((alen == int64_t{4}) &&
              xav_reg_ok_p(xav_i1(ins)) &&
              xav_reg_ok_p(xav_i2(ins)) &&
              xav_i32_ok_p(xav_i3(ins))) {
              return nullptr;
            } else {
              return al_cat(fn_name, "@", al_str(idx), ": invalid reg-mem operand/disp in op ", al_str(op));
            }
          }
          case int64_t{3}:
          case int64_t{39}:
          case int64_t{72}:
          case int64_t{73}:
          case int64_t{74}:
          case int64_t{96}:
          case int64_t{98}:
          case int64_t{107}:
          case int64_t{115}:
          case int64_t{122}:
          case int64_t{128}:
          case int64_t{136}:
          {
            if ((alen == int64_t{4}) &&
              xav_reg_ok_p(xav_i1(ins)) &&
              xav_i32_ok_p(xav_i2(ins)) &&
              xav_reg_ok_p(xav_i3(ins))) {
              return nullptr;
            } else {
              return al_cat(fn_name, "@", al_str(idx), ": invalid mem-reg operand/disp in op ", al_str(op));
            }
          }
          case int64_t{4}:
          {
            if ((alen == int64_t{3}) && xav_reg_ok_p(xav_i1(ins)) && xav_i64_ok_p(xav_i2(ins))) {
              return nullptr;
            } else {
              return al_cat(fn_name, "@", al_str(idx), ": invalid mov-ri operand/imm64");
            }
          }
          case int64_t{5}:
          case int64_t{6}:
          {
            if (!((alen == int64_t{3}) && xav_valid_cc_p(xav_i1(ins)) && xav_lbl_operand_ok_p(xav_i2(ins)))) {
              return al_cat(fn_name, "@", al_str(idx), ": invalid jcc condition/label in op ", al_str(op));
            } else {
              const auto tgt = xav_i2(ins);
              const auto k = xav_lbl_key(tgt);
              if (al_has(local_lbls, k) || xav_trap_label_p(tgt)) {
                return nullptr;
              } else {
                return al_cat(fn_name, "@", al_str(idx), ": jcc target neither local nor known trap: ", al_str(tgt));
              }
            }
          }
          case int64_t{7}:
          case int64_t{8}:
          {
            if (!((alen == int64_t{2}) && xav_lbl_operand_ok_p(xav_i1(ins)))) {
              return al_cat(fn_name, "@", al_str(idx), ": invalid jmp label in op ", al_str(op));
            } else {
              const auto tgt = xav_i1(ins);
              const auto k = xav_lbl_key(tgt);
              if (al_has(local_lbls, k) ||
                al_has(fn_entries, k) ||
                (al_is_str(tgt) && al_string_eq_at(tgt, int64_t{0}, "rt_"))) {
                return nullptr;
              } else {
                return al_cat(fn_name, "@", al_str(idx), ": jmp target neither local nor valid fn entry/rt_*: ", al_str(tgt));
              }
            }
          }
          case int64_t{9}:
          {
            if (!((alen == int64_t{2}) && xav_lbl_operand_ok_p(xav_i1(ins)))) {
              return al_cat(fn_name, "@", al_str(idx), ": invalid call label");
            } else {
              const auto tgt = xav_i1(ins);
              const auto k = xav_lbl_key(tgt);
              if (al_has(fn_entries, k) || (al_is_str(tgt) && al_string_eq_at(tgt, int64_t{0}, "rt_"))) {
                return nullptr;
              } else {
                return al_cat(fn_name, "@", al_str(idx), ": call target not a valid fn entry or rt_* helper: ", al_str(tgt));
              }
            }
          }
          default: break;
        }
      }
      return xav_check_inst_operands(ins, fn_name, idx, op, alen);
    }
  }
}

/// Analysis 1 operand checks for immediate ALU, rip-relative, push/pop, shift/rotate and SIB opcodes.
// local
[[nodiscard]] AlVal xav_check_inst_operands(auto ins, std::string fn_name, int64_t idx, auto op, int64_t alen) {
  const auto xar_case_k = op;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{10}:
      case int64_t{11}:
      case int64_t{12}:
      case int64_t{13}:
      case int64_t{31}:
      case int64_t{32}:
      case int64_t{33}:
      case int64_t{70}:
      case int64_t{266}:
      {
        if ((alen == int64_t{3}) && xav_reg_ok_p(xav_i1(ins)) && xav_i32_ok_p(xav_i2(ins))) {
          return nullptr;
        } else {
          return al_cat(fn_name, "@", al_str(idx), ": invalid alu/gs imm32 operand in op ", al_str(op));
        }
      }
      case int64_t{15}:
      case int64_t{16}:
      {
        if ((alen == int64_t{3}) && xav_reg_ok_p(xav_i1(ins)) && xav_lbl_operand_ok_p(xav_i2(ins))) {
          return nullptr;
        } else {
          return al_cat(fn_name, "@", al_str(idx), ": invalid rip-load operand in op ", al_str(op));
        }
      }
      case int64_t{17}:
      {
        if ((alen == int64_t{3}) && xav_lbl_operand_ok_p(xav_i1(ins)) && xav_reg_ok_p(xav_i2(ins))) {
          return nullptr;
        } else {
          return al_cat(fn_name, "@", al_str(idx), ": invalid mov-ripr operand");
        }
      }
      case int64_t{18}:
      case int64_t{19}:
      case int64_t{57}:
      case int64_t{58}:
      case int64_t{59}:
      case int64_t{60}:
      case int64_t{61}:
      case int64_t{62}:
      case int64_t{63}:
      case int64_t{64}:
      case int64_t{65}:
      case int64_t{66}:
      case int64_t{67}:
      case int64_t{138}:
      case int64_t{207}:
      case int64_t{235}:
      case int64_t{236}:
      case int64_t{238}:
      {
        if ((alen == int64_t{2}) && xav_reg_ok_p(xav_i1(ins))) {
          return nullptr;
        } else {
          return al_cat(fn_name, "@", al_str(idx), ": invalid unary reg operand in op ", al_str(op));
        }
      }
      case int64_t{20}:
      {
        if ((alen == int64_t{2}) && xav_i32_ok_p(xav_i1(ins))) {
          return nullptr;
        } else {
          return al_cat(fn_name, "@", al_str(idx), ": invalid push-i imm32");
        }
      }
      case int64_t{21}:
      case int64_t{50}:
      case int64_t{51}:
      case int64_t{52}:
      case int64_t{53}:
      case int64_t{54}:
      case int64_t{55}:
      case int64_t{68}:
      case int64_t{75}:
      case int64_t{103}:
      case int64_t{104}:
      case int64_t{105}:
      case int64_t{227}:
      case int64_t{228}:
      case int64_t{229}:
      case int64_t{230}:
      case int64_t{231}:
      case int64_t{232}:
      case int64_t{233}:
      case int64_t{234}:
      case int64_t{237}:
      case int64_t{243}:
      case int64_t{244}:
      {
        if (alen == int64_t{1}) {
          return nullptr;
        } else {
          return al_cat(fn_name, "@", al_str(idx), ": unexpected operands on 0-arg op ", al_str(op));
        }
      }
      case int64_t{34}:
      case int64_t{35}:
      case int64_t{36}:
      {
        if ((alen == int64_t{3}) &&
          xav_reg_ok_p(xav_i1(ins)) &&
          al_is_int(xav_i2(ins)) &&
          (xav_i2(ins) >= int64_t{0}) &&
          (xav_i2(ins) <= int64_t{63})) {
          return nullptr;
        } else {
          return al_cat(fn_name, "@", al_str(idx), ": shift immediate out of 0..63 in op ", al_str(op));
        }
      }
      case int64_t{137}:
      {
        if ((alen == int64_t{3}) &&
          xav_reg_ok_p(xav_i1(ins)) &&
          al_is_int(xav_i2(ins)) &&
          (xav_i2(ins) >= int64_t{0}) &&
          (xav_i2(ins) <= int64_t{31})) {
          return nullptr;
        } else {
          return al_cat(fn_name, "@", al_str(idx), ": rotate immediate out of 0..31 in op 137");
        }
      }
      case int64_t{40}:
      case int64_t{42}:
      case int64_t{44}:
      case int64_t{120}:
      {
        if (!((alen == int64_t{4}) &&
          xav_reg_ok_p(al_nth(int64_t{1}, ins)) &&
          xav_reg_ok_p(al_nth(int64_t{2}, ins)) &&
          xav_reg_ok_p(al_nth(int64_t{3}, ins)))) {
          return al_cat(fn_name, "@", al_str(idx), ": invalid SIB load regs in op ", al_str(op));
        } else if (al_nth(int64_t{3}, ins) == int64_t{4}) {
          return al_cat(fn_name, "@", al_str(idx), ": forbidden rsp (reg 4) as SIB index in op ", al_str(op));
        } else {
          return nullptr;
        }
      }
      case int64_t{41}:
      case int64_t{43}:
      case int64_t{45}:
      {
        if (!((alen == int64_t{4}) &&
          xav_reg_ok_p(al_nth(int64_t{1}, ins)) &&
          xav_reg_ok_p(al_nth(int64_t{2}, ins)) &&
          xav_reg_ok_p(al_nth(int64_t{3}, ins)))) {
          return al_cat(fn_name, "@", al_str(idx), ": invalid SIB store regs in op ", al_str(op));
        } else if (al_nth(int64_t{2}, ins) == int64_t{4}) {
          return al_cat(fn_name, "@", al_str(idx), ": forbidden rsp (reg 4) as SIB index in op ", al_str(op));
        } else {
          return nullptr;
        }
      }
      default: break;
    }
  }
  return xav_check_inst_operands_b(ins, fn_name, idx, op, alen);
}

/// Analysis 1 operand checks for mov-mi64, data pseudo-ops, gs:/cmov/imul-rri and VEX opcodes; others are unhandled.
// local
[[nodiscard]] AlVal xav_check_inst_operands_b(auto ins, std::string fn_name, int64_t idx, auto op, int64_t alen) {
  const auto xar_case_k = op;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{142}:
      {
        if ((alen == int64_t{4}) &&
          xav_reg_ok_p(al_nth(int64_t{1}, ins)) &&
          xav_i32_ok_p(al_nth(int64_t{2}, ins)) &&
          xav_i32_ok_p(al_nth(int64_t{3}, ins))) {
          return nullptr;
        } else {
          return al_cat(fn_name, "@", al_str(idx), ": invalid mov-mi64 operand");
        }
      }
      case int64_t{46}:
      {
        if ((alen == int64_t{2}) && al_is_int(al_nth(int64_t{1}, ins))) {
          return nullptr;
        } else {
          return al_cat(fn_name, "@", al_str(idx), ": invalid quad-data");
        }
      }
      case int64_t{47}:
      {
        if ((alen == int64_t{2}) && xav_lbl_operand_ok_p(al_nth(int64_t{1}, ins))) {
          return nullptr;
        } else {
          return al_cat(fn_name, "@", al_str(idx), ": invalid quad-label");
        }
      }
      case int64_t{48}:
      {
        if ((alen == int64_t{2}) &&
          (al_is_str(al_nth(int64_t{1}, ins)) ||
            (al_is_int(al_nth(int64_t{1}, ins)) && (al_nth(int64_t{1}, ins) >= int64_t{0})))) {
          return nullptr;
        } else {
          return al_cat(fn_name, "@", al_str(idx), ": invalid ascii pseudo");
        }
      }
      case int64_t{49}:
      {
        if ((alen == int64_t{2}) &&
          al_is_int(al_nth(int64_t{1}, ins)) &&
          (al_nth(int64_t{1}, ins) >= int64_t{0})) {
          return nullptr;
        } else {
          return al_cat(fn_name, "@", al_str(idx), ": invalid zero-bytes pseudo");
        }
      }
      case int64_t{71}:
      {
        if ((alen == int64_t{3}) &&
          xav_i32_ok_p(al_nth(int64_t{1}, ins)) &&
          xav_reg_ok_p(al_nth(int64_t{2}, ins))) {
          return nullptr;
        } else {
          return al_cat(fn_name, "@", al_str(idx), ": invalid mov-gsr operand");
        }
      }
      case int64_t{76}:
      {
        if ((alen == int64_t{4}) &&
          xav_valid_cc_p(al_nth(int64_t{1}, ins)) &&
          xav_reg_ok_p(al_nth(int64_t{2}, ins)) &&
          xav_reg_ok_p(al_nth(int64_t{3}, ins))) {
          return nullptr;
        } else {
          return al_cat(fn_name, "@", al_str(idx), ": invalid cmovcc operand");
        }
      }
      case int64_t{77}:
      {
        if ((alen == int64_t{4}) &&
          xav_reg_ok_p(al_nth(int64_t{1}, ins)) &&
          xav_reg_ok_p(al_nth(int64_t{2}, ins)) &&
          xav_i32_ok_p(al_nth(int64_t{3}, ins))) {
          return nullptr;
        } else {
          return al_cat(fn_name, "@", al_str(idx), ": invalid imul-rri operand");
        }
      }
      case int64_t{108}:
      case int64_t{109}:
      case int64_t{110}:
      case int64_t{113}:
      case int64_t{123}:
      case int64_t{124}:
      case int64_t{125}:
      case int64_t{129}:
      case int64_t{130}:
      case int64_t{131}:
      {
        if (((alen == int64_t{4}) ||
            ((alen == int64_t{5}) &&
              ((op == int64_t{110}) || (op == int64_t{125})) &&
              al_equal(al_nth(int64_t{4}, ins), int64_t{0}))) &&
          xav_reg_ok_p(al_nth(int64_t{1}, ins)) &&
          xav_reg_ok_p(al_nth(int64_t{2}, ins)) &&
          xav_reg_ok_p(al_nth(int64_t{3}, ins))) {
          return nullptr;
        } else {
          return al_cat(fn_name, "@", al_str(idx), ": invalid VEX yyy operand in op ", al_str(op));
        }
      }
      case int64_t{112}:
      {
        if ((alen == int64_t{4}) &&
          xav_reg_ok_p(al_nth(int64_t{1}, ins)) &&
          xav_reg_ok_p(al_nth(int64_t{2}, ins)) &&
          al_is_int(al_nth(int64_t{3}, ins)) &&
          (al_nth(int64_t{3}, ins) >= int64_t{0}) &&
          (al_nth(int64_t{3}, ins) <= int64_t{255})) {
          return nullptr;
        } else {
          return al_cat(fn_name, "@", al_str(idx), ": invalid vextractf128 operand/imm8");
        }
      }
      default: break;
    }
  }
  return al_cat(fn_name, "@", al_str(idx), ": unhandled opcode ", al_str(op));
}

/// Recognize param-type-guard sublabel "<fn>_tg<digits>"
[[nodiscard]] bool xav_is_tg_sublabel_p(std::string lbl) {
  const auto pos = al_string_find(lbl, "_tg", int64_t{0});
  if (pos < int64_t{0}) {
    return false;
  } else {
    const auto after = al_fx_add(pos, int64_t{3});
    const auto n = al_len(lbl);
    return ((after < n) && xav_all_digits_p(lbl, after, n));
  }
}

/// Index function instructions into map (idx -> ins), lbl-to-idx map, local-lbls list, block-starts set
/// Return true if an instruction terminates a basic block (branch, jump, ret, jmp-r, or trap call).
[[nodiscard]] bool xav_is_term_inst_p(std::vector<AlVal> ins) {
  const auto op = al_head(ins);
  return ((op == int64_t{5}) ||
    (op == int64_t{6}) ||
    (op == int64_t{7}) ||
    (op == int64_t{8}) ||
    (op == int64_t{21}) ||
    (op == int64_t{60}) ||
    ((op == int64_t{9}) && al_is_pair(al_tail(ins)) && xav_trap_label_p(xav_i1(ins))));
}

/// True when MIR instruction `ins` (opcode `op`) can consume unsigned upper bounds: a jump-table dispatch or table
/// address (`lea-rip` of an `xjtbl_*` label, whose loads are bounded), a staged-array call, or a multi-value count store.
// local
[[nodiscard]] bool xav_inst_needs_ubnd_p(std::vector<AlVal> ins, int64_t op) {
  if (op == int64_t{60}) {
    return true;
  } else if (op == int64_t{15}) {
    const auto l = xav_i2(ins);
    return (al_is_str(l) && xav_str_contains_p(l, "xjtbl_"));
  } else if (op == int64_t{71}) {
    return al_equal(xav_i1(ins), int64_t{216});
  } else if (((op == int64_t{5}) || (op == int64_t{6})) &&
    al_is_pair(al_tail(ins)) &&
    al_is_pair(al_tail(al_tail(ins)))) {
    const auto tgt = xav_i2(ins);
    return (al_is_str(tgt) &&
      (al_equal(tgt, "rt_call_clo") ||
        al_equal(tgt, "rt_f16_widen_v") ||
        xav_rt_variadic_name_p(tgt)));
  } else if (((op == int64_t{7}) || (op == int64_t{8}) || (op == int64_t{9})) &&
    al_is_pair(al_tail(ins))) {
    const auto tgt = xav_i1(ins);
    return (al_is_str(tgt) &&
      (al_equal(tgt, "rt_call_clo") ||
        al_equal(tgt, "rt_f16_widen_v") ||
        xav_rt_variadic_name_p(tgt)));
  } else {
    return false;
  }
}

/// True when MIR instruction `ins` (opcode `op`) can read `cd.ptr60` or distinguish `'nfx` from `'nfx-nil`
/// (`cmp-ri`, whose `r != 7` edge clears a nil-only `nfx` (xav-nonnil-guard-edge), `and-rr`, non-tag `and-ri`, lock RMW,
/// GPR->XMM, XMM/YMM loads, `mov-ripr`, writable-TC `mov-gsr`, or `'tcb` base load `gs:[0]`).
// local
[[nodiscard]] bool xav_inst_needs_ptr60_p(std::vector<AlVal> ins, int64_t op) {
  const auto xar_case_k = op;
  switch (al_int(xar_case_k)) {
    case int64_t{10}:
    case int64_t{17}:
    case int64_t{26}:
    case int64_t{72}:
    case int64_t{73}:
    case int64_t{74}:
    case int64_t{79}:
    case int64_t{81}:
    case int64_t{92}:
    case int64_t{95}:
    case int64_t{97}:
    case int64_t{106}:
    case int64_t{111}:
    case int64_t{114}:
    case int64_t{121}:
    case int64_t{126}:
    case int64_t{127}:
    case int64_t{134}:
    case int64_t{171}:
    case int64_t{259}:
    {
      return true;
    }
    case int64_t{31}:
    {
      return (al_is_pair(al_tail(ins)) &&
        (!(al_equal(xav_i1(ins), int64_t{4}))) &&
        al_is_pair(al_tail(al_tail(ins))) &&
        al_truthy([&]() -> AlVal {
          const auto imm = xav_i2(ins);
          return (!(al_is_int(imm) && (imm >= int64_t{0}) && (imm <= int64_t{7})));
        }()));
    }
    case int64_t{70}:
    {
      return (al_is_pair(al_tail(ins)) &&
        al_is_pair(al_tail(al_tail(ins))) &&
        al_equal(xav_i2(ins), int64_t{0}));
    }
    case int64_t{71}:
    {
      return (al_is_pair(al_tail(ins)) &&
        al_truthy([&]() -> AlVal {
          const auto off = xav_i1(ins);
          return (al_is_int(off) &&
            (((off < int64_t{232}) && (al_fx_add(off, int64_t{8}) > int64_t{216})) ||
              ((off < int64_t{336}) && (al_fx_add(off, int64_t{8}) > int64_t{328}))));
        }()));
    }
    default: {
      return false;
    }
  }
}

/// True when MIR instruction `ins` (opcode `op`) reads the closure CFI or fuel state of Section 9d (a static CFI sink):
/// an indirect call or jump, a sandbox fuel store, or a direct transfer to a closure-taking runtime routine
/// (xav-amir-cfi-rt-kind). A function with no such sink and no direct transfer into an r10-reading closure body is
/// verified with fail-closed constant CFI slots (xav-amir-verify-fn), so no CFI word is computed for it.
// local
[[nodiscard]] bool xav_inst_needs_cfi_p(std::vector<AlVal> ins, int64_t op) {
  const auto xar_case_k = op;
  switch (al_int(xar_case_k)) {
    case int64_t{59}:
    case int64_t{60}:
    {
      return true;
    }
    case int64_t{71}:
    {
      return (al_is_pair(al_tail(ins)) && al_equal(xav_i1(ins), int64_t{328}));
    }
    case int64_t{5}:
    case int64_t{6}:
    {
      return (al_is_pair(al_tail(ins)) &&
        al_is_pair(al_tail(al_tail(ins))) &&
        (xav_amir_cfi_rt_kind(xav_i2(ins)) > int64_t{0}));
    }
    case int64_t{7}:
    case int64_t{8}:
    case int64_t{9}:
    {
      return (al_is_pair(al_tail(ins)) && (xav_amir_cfi_rt_kind(xav_i1(ins)) > int64_t{0}));
    }
    default: {
      return false;
    }
  }
}

/// Single-pass CFG builder: builds flat block-range vector `(cons start end)`, block count, `l2b`, label list, packed
/// need bits (bit 0 = `need-ubnd`, bit 1 = `need-ptr60`, bit 2 = the static CFI sink flag `need-cfi`,
/// xav-inst-needs-cfi-p), the user function entries whose exact address a lea-rip takes (`erefs`) and the
/// `(idx . lbl)` static closure records it takes (`crefs`, xav-sclo-roots), without intermediate
/// `bstarts`/`l2i`/`i2b` sorting.
[[nodiscard]] std::vector<AlVal> xav_index_fn_loop(std::vector<AlVal> insts, int64_t idx, int64_t cur_start, int64_t nb, bool prev_term, std::vector<AlVal> bacc, XaiStrIntMap l2b, std::vector<AlVal> llist, int64_t nf_bits, std::vector<AlVal> erefs, std::vector<AlVal> crefs) {
  if (al_list_empty(insts)) {
    const auto has_tail = (cur_start < idx);
    const auto bacc2 = al_if(al_truthy(has_tail), [&]() { return al_cons(al_cons(cur_start, idx), bacc); }, [&]() { return bacc; });
    const auto nb2 = al_if(al_truthy(has_tail), [&]() { return al_fx_add(nb, int64_t{1}); }, [&]() { return nb; });
    return std::vector<AlVal>{
      idx,
      al_vec_from_list(al_reverse(bacc2)),
      nb2,
      l2b,
      al_reverse(llist),
      (!((nf_bits & int64_t{1}) == int64_t{0})),
      (!((nf_bits & int64_t{2}) == int64_t{0})),
      (!((nf_bits & int64_t{4}) == int64_t{0})),
      erefs,
      crefs,
    };
  } else {
    const auto ins = al_head(insts);
    const auto op = al_head(ins);
    const auto is_lbl = ((op == int64_t{0}) && al_is_pair(al_tail(ins)));
    const auto new_blk = al_and(
      (idx > cur_start),
      [&]() -> AlVal {
        return al_or(is_lbl, [&]() -> AlVal { return prev_term; });
      }
    );
    const auto bacc1 = al_if(al_truthy(new_blk), [&]() { return al_cons(al_cons(cur_start, idx), bacc); }, [&]() { return bacc; });
    const auto nb1 = al_if(al_truthy(new_blk), [&]() { return al_fx_add(nb, int64_t{1}); }, [&]() { return nb; });
    const auto cs1 = (al_truthy(new_blk) ? idx : cur_start);
    const auto l2b1 = al_if(al_truthy(is_lbl), [&]() { return al_put(l2b, xav_lbl_key(xav_i1(ins)), nb1); }, [&]() { return l2b; });
    const auto llist1 = al_if(al_truthy(is_lbl), [&]() { return al_cons(xav_i1(ins), llist); }, [&]() { return llist; });
    const auto term_p = xav_is_term_inst_p(ins);
    const auto nf1 = al_if((((nf_bits & int64_t{1}) == int64_t{0}) && xav_inst_needs_ubnd_p(ins, op)), [&]() { return (nf_bits | int64_t{1}); }, [&]() { return nf_bits; });
    const auto nf2 = al_if((((nf1 & int64_t{2}) == int64_t{0}) && xav_inst_needs_ptr60_p(ins, op)), [&]() { return (nf1 | int64_t{2}); }, [&]() { return nf1; });
    const auto nf3 = al_if((((nf2 & int64_t{4}) == int64_t{0}) && xav_inst_needs_cfi_p(ins, op)), [&]() { return (nf2 | int64_t{4}); }, [&]() { return nf2; });
    const auto lrip = ((op == int64_t{15}) &&
      al_is_pair(al_tail(ins)) &&
      al_is_pair(al_tail(al_tail(ins))) &&
      al_is_str(xav_i2(ins)));
    const auto er1 = [&]() -> AlVal {
      if (al_truthy(lrip) &&
        (al_string_find(xav_i2(ins), "xfn", int64_t{0}) >= int64_t{0}) &&
        (al_truthy(xav_amir_user_ns_p(xav_i2(ins), "xfn_")) ||
          al_truthy(xav_amir_user_ns_p(xav_i2(ins), "xfn:")))) {
        return al_cons(xav_i2(ins), erefs);
      } else {
        return erefs;
      }
    }();
    const auto cr1 = [&]() -> AlVal {
      if (al_truthy(lrip) &&
        (al_string_find(xav_i2(ins), "xclo", int64_t{0}) >= int64_t{0}) &&
        al_truthy(xav_sclo_lbl_p(xav_i2(ins)))) {
        return al_cons(al_cons(idx, xav_i2(ins)), crefs);
      } else {
        return crefs;
      }
    }();
    return xav_index_fn_loop(
      al_tail(insts),
      al_fx_add(idx, int64_t{1}),
      cs1,
      nb1,
      al_truthy(term_p),
      bacc1,
      l2b1,
      llist1,
      nf3,
      er1,
      cr1
    );
  }
}

/// Build O(1) instruction vector, flat block vector, block count, `l2b` map, label list, `need-ubnd`, `need-ptr60`, the
/// static CFI sink flag, the lea-rip user entry references and the lea-rip static closure records (xav-index-fn-loop)
/// in one pass: (n imap bvec nb l2b llist need-ubnd need-ptr60 need-cfi erefs crefs).
[[nodiscard]] std::vector<AlVal> xav_index_fn(std::vector<AlVal> insts) {
  const auto res = xav_index_fn_loop(
    insts,
    int64_t{0},
    int64_t{0},
    int64_t{0},
    false,
    {},
    {},
    {},
    int64_t{0},
    {},
    {}
  );
  return std::vector<AlVal>{
    al_nth(int64_t{0}, res),
    al_vec_from_list(insts),
    al_nth(int64_t{1}, res),
    al_nth(int64_t{2}, res),
    al_nth(int64_t{3}, res),
    al_nth(int64_t{4}, res),
    al_nth(int64_t{5}, res),
    al_nth(int64_t{6}, res),
    al_nth(int64_t{7}, res),
    al_nth(int64_t{8}, res),
    al_nth(int64_t{9}, res),
  };
}

/// Check if jmp-r at last-idx is a case jump-table dispatch:
/// Pattern: (15 base "...Lctbl_<tid>") followed by (44 dst base idx) followed by (60 dst)
/// Returns jump-table label string or nil
[[nodiscard]] AlVal xav_jtbl_label_at(XaiInstVec imap, int64_t start_idx, int64_t last_idx, int64_t dst_reg) {
  if (al_fx_sub(last_idx, start_idx) < int64_t{2}) {
    return nullptr;
  } else {
    const auto i1 = al_at(imap, al_fx_sub(last_idx, int64_t{1}));
    const auto i2 = al_at(imap, al_fx_sub(last_idx, int64_t{2}));
    if ((al_head(i1) == int64_t{44}) &&
      (xav_i1(i1) == dst_reg) &&
      (al_head(i2) == int64_t{15}) &&
      (xav_i1(i2) == xav_i2(i1)) &&
      al_is_str(xav_i2(i2)) &&
      xav_str_contains_p(xav_i2(i2), ".Lctbl_")) {
      return xav_i2(i2);
    } else {
      return nullptr;
    }
  }
}

/// Given tlbl = "<pfx>.Lctbl_<tid>", collect all local block IDs matching "<pfx>.Lcta_<tid>_" or "<pfx>.Lctd_<tid>"
[[nodiscard]] XaiIntList xav_collect_jtbl_succs_loop(std::vector<AlVal> llist, std::string arm_pfx, std::string def_lbl, XaiStrIntMap l2b, XaiIntList acc) {
  if (al_list_empty(llist)) {
    return acc;
  } else {
    const auto lbl = al_head(llist);
    if (al_is_str(lbl) && (xav_str_starts_with_p(lbl, arm_pfx) || al_equal(lbl, def_lbl))) {
      const auto b = al_get(l2b, xav_lbl_key(lbl));
      return xav_collect_jtbl_succs_loop(al_tail(llist), arm_pfx, def_lbl, l2b, al_cons(b, acc));
    } else {
      return xav_collect_jtbl_succs_loop(al_tail(llist), arm_pfx, def_lbl, l2b, acc);
    }
  }
}

/// Resolve a case jump-table label (.Lctbl_<tid>) to all matching local arm (.Lcta_) and default (.Lctd_) blocks.
[[nodiscard]] XaiIntList xav_jtbl_succs(std::string tlbl, std::vector<AlVal> llist, XaiStrIntMap l2b) {
  const auto pos = al_string_find(tlbl, ".Lctbl_", int64_t{0});
  const auto pfx = al_sub(tlbl, int64_t{0}, pos);
  const auto tid = al_sub(tlbl, al_fx_add(pos, int64_t{7}), al_len(tlbl));
  const auto arm_pfx = al_cat(pfx, ".Lcta_", tid, "_");
  const auto def_lbl = al_cat(pfx, ".Lctd_", tid);
  return xav_collect_jtbl_succs_loop(llist, arm_pfx, def_lbl, l2b, {});
}

/// Compute successors of block b: (values succs is-jtbl-p fall-err)
/// Rejects any reachable fallthrough off the end of a function (b == nb - 1)!
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xav_block_succs(int64_t b, int64_t nb, XaiBlkVec bmap, XaiInstVec imap, std::vector<AlVal> llist, XaiStrIntMap l2b, std::string fn_name) {
  const auto br = al_at(bmap, b);
  const auto s = al_head(br);
  const auto e = al_tail(br);
  const auto last_idx = al_fx_sub(e, int64_t{1});
  const auto ins = al_at(imap, last_idx);
  const auto op = al_head(ins);
  const auto has_fall = (al_fx_add(b, int64_t{1}) < nb);
  const auto fall = al_if(al_truthy(has_fall), [&]() { return al_list(al_fx_add(b, int64_t{1})); }, [&]() { return nullptr; });
  if ((op == int64_t{7}) || (op == int64_t{8})) {
    const auto k = xav_lbl_key(xav_i1(ins));
    if (al_has(l2b, k)) {
      return std::make_tuple(al_list(al_get(l2b, k)), nullptr, nullptr);
    } else {
      return std::make_tuple(nullptr, nullptr, nullptr);
    }
  } else if ((op == int64_t{5}) || (op == int64_t{6})) {
    if (!al_truthy(has_fall)) {
      return std::make_tuple(nullptr, nullptr, al_cat(fn_name, "@", al_str(last_idx), ": conditional branch falls off end of function without ret/jmp/trap"));
    } else {
      const auto k = xav_lbl_key(xav_i2(ins));
      if (al_has(l2b, k)) {
        return std::make_tuple(al_cons(al_get(l2b, k), fall), nullptr, nullptr);
      } else {
        return std::make_tuple(fall, nullptr, nullptr);
      }
    }
  } else if (op == int64_t{21}) {
    return std::make_tuple(nullptr, nullptr, nullptr);
  } else if (op == int64_t{60}) {
    const auto tlbl = xav_jtbl_label_at(imap, s, last_idx, xav_i1(ins));
    if (al_is_null(tlbl)) {
      return std::make_tuple(nullptr, nullptr, nullptr);
    } else {
      const auto js = xav_jtbl_succs(tlbl, llist, l2b);
      if (al_list_empty(js)) {
        return std::make_tuple(nullptr, nullptr, nullptr);
      } else {
        return std::make_tuple(js, true, nullptr);
      }
    }
  } else if ((op == int64_t{9}) && xav_trap_label_p(xav_i1(ins))) {
    return std::make_tuple(nullptr, nullptr, nullptr);
  } else {
    if (!al_truthy(has_fall)) {
      return std::make_tuple(nullptr, nullptr, al_cat(fn_name, "@", al_str(last_idx), ": control falls off end of function without ret/jmp/trap"));
    } else {
      return std::make_tuple(fall, nullptr, nullptr);
    }
  }
}

/// Rows `(KEY PRED (add EDGE ...) (remove EDGE ...))`: KEY an AIR-L op or terminator, or `(fn KIND)` for a
/// function-level emission owned by no occurrence; PRED names the backend predicate under which the row applies.
[[nodiscard]] std::vector<AlVal> xav_x64_lower_edges() {
  return sexp(
    sexp(
      "l.sdiv",
      al_sym("always"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_div_zero")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "l.udiv",
      al_sym("always"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_div_zero")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "l.srem",
      al_sym("always"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_div_zero")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "l.urem",
      al_sym("always"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_div_zero")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "l.alloc",
      al_sym("always"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_alloc")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "l.alloc.fill",
      al_sym("always"),
      sexp(
        al_sym("add"),
        sexp(al_sym("call"), "rt_alloc"),
        sexp(al_sym("call"), "rt_rem_slot")
      ),
      sexp(al_sym("remove"))
    ),
    sexp(
      "l.store.wb",
      al_sym("always"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_rem_slot")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "h.clo.new",
      al_sym("always"),
      sexp(
        al_sym("add"),
        sexp(al_sym("call"), "rt_alloc_clo"),
        sexp(al_sym("call"), "rt_rem_slot")
      ),
      sexp(al_sym("remove"))
    ),
    sexp(
      "call.clo",
      al_sym("always"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_call_clo")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "h.mv.call",
      al_sym("always"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_call_clo")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "h.arena.enter",
      al_sym("always"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_arena_enter")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "h.arena.exit",
      al_sym("one-value"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_arena_exit")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "h.arena.exit",
      al_sym("multi-value"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_arena_exit_mv")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "h.catch.enter",
      al_sym("always"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_err_catch_depth")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "call.rt",
      al_sym("rt-in-nursery-1x1"),
      sexp(al_sym("add")),
      sexp(al_sym("remove"), sexp(al_sym("call"), "rt_w1d_in_nursery"))
    ),
    sexp(
      "call.rt",
      al_sym("rt-vec-writable-1x1"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_x64_wr_slow")),
      sexp(al_sym("remove"), sexp(al_sym("call"), "rt_w1d_vec_writable"))
    ),
    sexp(
      "call.rt",
      al_sym("rt-hash-seed-0x1"),
      sexp(al_sym("add")),
      sexp(al_sym("remove"), sexp(al_sym("call"), "rt_w1d_hash_seed"))
    ),
    sexp(
      "br",
      al_sym("fused-writable-probe"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_x64_wr_slow")),
      sexp(
        al_sym("remove"),
        sexp(al_sym("call"), "rt_w1d_in_nursery"),
        sexp(al_sym("call"), "rt_w1d_vec_writable")
      )
    ),
    sexp(
      "tailcall.clo",
      al_sym("unguarded"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_call_clo")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "tailcall.clo",
      al_sym("guarded"),
      sexp(
        al_sym("add"),
        sexp(al_sym("call"), "rt_call_clo"),
        sexp(al_sym("tail"), "rt_tail_guard"),
        sexp(al_sym("call"), "rt_tail_guard_chk")
      ),
      sexp(al_sym("remove"))
    ),
    sexp(
      "tailcall",
      al_sym("self-unguarded"),
      sexp(al_sym("add")),
      sexp(al_sym("remove"), sexp(al_sym("tail"), "F"))
    ),
    sexp(
      "tailcall",
      al_sym("guarded"),
      sexp(al_sym("add"), sexp(al_sym("addr"), "F"), sexp(al_sym("tail"), "rt_tail_guard")),
      sexp(al_sym("remove"), sexp(al_sym("tail"), "F"))
    ),
    sexp(
      "tailcall.u",
      al_sym("self-unguarded"),
      sexp(al_sym("add")),
      sexp(al_sym("remove"), sexp(al_sym("tail"), "F"))
    ),
    sexp(
      "tailcall.u",
      al_sym("guarded"),
      sexp(al_sym("add"), sexp(al_sym("addr"), "F"), sexp(al_sym("tail"), "rt_tail_guard")),
      sexp(al_sym("remove"), sexp(al_sym("tail"), "F"))
    ),
    sexp(
      "tailcall.rt",
      al_sym("self-unguarded"),
      sexp(al_sym("add")),
      sexp(al_sym("remove"), sexp(al_sym("tail"), "F"))
    ),
    sexp(
      "tailcall.rt",
      al_sym("guarded"),
      sexp(al_sym("add"), sexp(al_sym("addr"), "F"), sexp(al_sym("tail"), "rt_tail_guard")),
      sexp(al_sym("remove"), sexp(al_sym("tail"), "F"))
    ),
    sexp(
      "tailcall.rt",
      al_sym("variadic"),
      sexp(
        al_sym("add"),
        sexp(al_sym("call"), "F"),
        sexp(al_sym("call"), "rt_tail_guard_chk")
      ),
      sexp(al_sym("remove"), sexp(al_sym("tail"), "F"))
    ),
    sexp(
      "trap",
      al_sym("type"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_err_type")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "trap",
      al_sym("pair"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_err_pair")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "trap",
      al_sym("int"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_err_not_num")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "trap",
      al_sym("i64"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_err_i64_val")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "trap",
      al_sym("bounds"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_prim_oob")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "trap",
      al_sym("arity"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_err_arity")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "trap",
      al_sym("overflow"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_err_i64raw_ovf")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "trap",
      al_sym("cap"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_sb_cap_err")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "trap",
      al_sym("stack"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_sb_stack_err")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "trap",
      al_sym("fuel"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_sandbox_fuel_err")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "trap",
      al_sym("oom"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_gc_oom")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "trap",
      al_sym("match_arity"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_err_match_arity")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "trap",
      al_sym("match_fail"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_err_match_fail")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "trap",
      al_sym("user"),
      sexp(
        al_sym("add"),
        sexp(al_sym("call"), "rt_b_error"),
        sexp(al_sym("call"), "rt_err_val")
      ),
      sexp(al_sym("remove"))
    ),
    sexp(
      "unreachable",
      al_sym("always"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_err_type")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "h.catch-ret",
      al_sym("values-0-1"),
      sexp(al_sym("add"), sexp(al_sym("tail"), "rt_unwind_return")),
      sexp(al_sym("remove"))
    ),
    sexp(
      "h.catch-ret",
      al_sym("values-n"),
      sexp(
        al_sym("add"),
        sexp(al_sym("cjmp"), "rt_unwind_return"),
        sexp(al_sym("call"), "rt_arena_unwind_to")
      ),
      sexp(al_sym("remove"))
    ),
    sexp(
      sexp(al_sym("fn"), al_sym("prologue")),
      al_sym("stack-guard"),
      sexp(al_sym("add"), sexp(al_sym("cjmp"), "rt_sb_stack_err")),
      sexp(al_sym("remove"))
    ),
    sexp(
      sexp(al_sym("fn"), al_sym("prologue")),
      al_sym("frame-above-i32"),
      sexp(al_sym("add"), sexp(al_sym("tail"), "rt_sb_stack_err")),
      sexp(al_sym("remove"))
    ),
    sexp(
      sexp(al_sym("fn"), al_sym("prologue")),
      al_sym("sandbox-fuel"),
      sexp(al_sym("add"), sexp(al_sym("cjmp"), "rt_sandbox_fuel_err")),
      sexp(al_sym("remove"))
    ),
    sexp(
      sexp(al_sym("fn"), al_sym("loop-header")),
      al_sym("sandbox-fuel-frameless"),
      sexp(al_sym("add"), sexp(al_sym("cjmp"), "rt_sandbox_fuel_err")),
      sexp(al_sym("remove"))
    ),
    sexp(
      sexp(al_sym("fn"), al_sym("loop-header")),
      al_sym("sandbox-fuel-framed"),
      sexp(al_sym("add"), sexp(al_sym("call"), "rt_sandbox_fuel_err")),
      sexp(al_sym("remove"))
    )
  );
}

/// Runtime names the x86-64 selectors only compare and never emit as an edge: the syscall name table, the `nogc` /
/// `nhr` / `tco-rt-ok` whitelists, the noreturn-label predicate, the stack-guard matcher, name-prefix tests and the JIT-only init.
[[nodiscard]] std::vector<AlVal> xav_x64_lower_edge_non_edges() {
  return sexp(
    "rt_sigaction",
    "rt_",
    "rt_err_",
    "rt_arena_",
    "rt_fatal_str",
    "rt_prim_oob_val",
    "rt_map_get_str_range",
    "rt_ffi_memset",
    "rt_equal_bool",
    "rt_b_recv_stash_put",
    "rt_b_map_has_sym_raw",
    "rt_b_map_has_raw",
    "rt_b_map_has",
    "rt_b_map_get_sym_raw",
    "rt_b_map_get_raw",
    "rt_b_map_get_id_sub",
    "rt_b_map_get_str_sub",
    "rt_b_map_get",
    "rt_b_fx_sub",
    "rt_b_fx_mul",
    "rt_b_fx_mod",
    "rt_b_fx_div",
    "rt_b_fx_add",
    "rt_b_equal",
    "rt_b_str_eq",
    "rt_w1d_strbuf_writable",
    "rt_w2s_jit_init_freeze",
    "rt_sha1_blocks_shani",
    "rt_alloc_slow",
    "rt_b_cons",
    "rt_b_vec2"
  );
}

/// RW data words the lowering reads RIP-relative (CPU feature flags): data references, never code-item edges.
[[nodiscard]] std::vector<AlVal> xav_x64_lower_edge_data_syms() {
  return sexp(
    "rt_has_fsgsbase",
    "rt_has_avx2_fma",
    "rt_has_f16c",
    "rt_has_sse41",
    "rt_has_avx512vl_dq",
    "rt_hash_seed"
  );
}

/// True for a well-formed edge `(KIND CALLEE)` of the lowering edge table.
// local
[[nodiscard]] bool xav_x64_edge_ok_p(auto e) {
  return (al_is_pair(e) &&
    (xav_list_len(e) == int64_t{2}) &&
    al_is_str(al_nth(int64_t{1}, e)) &&
    (al_eq(al_head(e), al_sym("call")) ||
      al_eq(al_head(e), al_sym("tail")) ||
      al_eq(al_head(e), al_sym("cjmp")) ||
      al_eq(al_head(e), al_sym("addr"))));
}

/// True when every element of `es` is a well-formed edge.
// local
[[nodiscard]] bool xav_x64_edges_ok_p(auto es) {
  if (al_is_null(es)) {
    return true;
  } else if (xav_x64_edge_ok_p(al_head(es))) {
    return xav_x64_edges_ok_p(al_tail(es));
  } else {
    return false;
  }
}

/// First malformed row of the lowering edge table as a diagnostic, or "" when every row is well formed.
[[nodiscard]] std::string xav_x64_lower_edges_err(std::vector<AlVal> rows) {
  if (al_list_empty(rows)) {
    return "";
  } else {
    const auto r = al_head(rows);
    if (al_is_pair(r) &&
      (xav_list_len(r) == int64_t{4}) &&
      (al_is_str(al_nth(int64_t{0}, r)) || al_is_pair(al_nth(int64_t{0}, r))) &&
      al_is_sym(al_nth(int64_t{1}, r)) &&
      al_is_pair(al_nth(int64_t{2}, r)) &&
      al_eq(al_head(al_nth(int64_t{2}, r)), al_sym("add")) &&
      xav_x64_edges_ok_p(al_tail(al_nth(int64_t{2}, r))) &&
      al_is_pair(al_nth(int64_t{3}, r)) &&
      al_eq(al_head(al_nth(int64_t{3}, r)), al_sym("remove")) &&
      xav_x64_edges_ok_p(al_tail(al_nth(int64_t{3}, r))) &&
      (al_is_pair(al_tail(al_nth(int64_t{2}, r))) || al_is_pair(al_tail(al_nth(int64_t{3}, r))))) {
      return xav_x64_lower_edges_err(al_tail(rows));
    } else {
      return al_cat("malformed x86-64 lowering edge row: ", al_str(r));
    }
  }
}

/// Callee names of every edge in `es` onto `acc`.
// local
[[nodiscard]] AlVal xav_x64_edge_names(auto es, auto acc) {
  if (al_is_null(es)) {
    return acc;
  } else {
    return xav_x64_edge_names(al_tail(es), al_cons(al_nth(int64_t{1}, al_head(es)), acc));
  }
}

/// Every runtime name the table accounts for (row add / remove callees, non-edges, data symbols), for the static scan.
[[nodiscard]] std::vector<AlVal> xav_x64_lower_edge_names(std::vector<AlVal> rows, auto acc) {
  if (al_list_empty(rows)) {
    return al_append(al_append(acc, xav_x64_lower_edge_non_edges()), xav_x64_lower_edge_data_syms());
  } else {
    return xav_x64_lower_edge_names(
      al_tail(rows),
      xav_x64_edge_names(
        al_tail(al_nth(int64_t{2}, al_head(rows))),
        xav_x64_edge_names(al_tail(al_nth(int64_t{3}, al_head(rows))), acc)
      )
    );
  }
}

/// Update `om[128]` (incoming `expfix`) and `om[133]` (outgoing TCB extra-arg `pfix` bits `0..51`) on a store to `[x28 + lo..hi)`.
[[nodiscard]] XaiIntIntMap xav_a64_gc_om_tc_store(std::vector<AlVal> ins, int64_t base, int64_t lo, int64_t hi, int64_t pfix, XaiIntIntMap om) {
  if (!((base == int64_t{28}) && (lo < int64_t{928}) && (hi > int64_t{512}))) {
    return om;
  } else {
    const auto op = al_head(ins);
    const auto om0 = al_if(al_has(om, int64_t{128}), [&]() { return al_del(om, int64_t{128}); }, [&]() { return om; });
    const auto cur = al_map_get_or(om0, int64_t{133}, int64_t{0});
    if ((al_eq(op, al_sym("str-x")) || al_eq(op, al_sym("stur-x"))) &&
      (lo >= int64_t{512}) &&
      (lo < int64_t{928}) &&
      ((lo & int64_t{7}) == int64_t{0})) {
      const auto ek = al_shr(al_fx_sub(lo, int64_t{512}), int64_t{3});
      const auto rs = xav_i1(ins);
      const auto pf = al_or(
        al_equal(rs, int64_t{31}),
        [&]() -> AlVal {
          return al_and(
            fixnump(rs),
            [&]() -> AlVal {
              return ((rs >= int64_t{0}) && (rs < int64_t{31}) && (!((pfix & xav_bit(rs)) == int64_t{0})));
            }
          );
        }
      );
      const auto nv = al_if(al_truthy(pf), [&]() { return (cur | xav_bit(ek)); }, [&]() { return (cur & (xav_bit(ek) ^ int64_t{-1})); });
      if (nv == int64_t{0}) {
        return al_del(om0, int64_t{133});
      } else {
        return al_put(om0, int64_t{133}, nv);
      }
    } else if (al_eq(op, al_sym("stp-off")) &&
      (lo >= int64_t{512}) &&
      (al_fx_add(lo, int64_t{8}) <= int64_t{920}) &&
      ((lo & int64_t{7}) == int64_t{0})) {
      const auto ek = al_shr(al_fx_sub(lo, int64_t{512}), int64_t{3});
      const auto r0 = xav_i1(ins);
      const auto r1 = xav_i2(ins);
      const auto p0 = al_or(
        al_equal(r0, int64_t{31}),
        [&]() -> AlVal {
          return al_and(
            fixnump(r0),
            [&]() -> AlVal {
              return ((r0 >= int64_t{0}) && (r0 < int64_t{31}) && (!((pfix & xav_bit(r0)) == int64_t{0})));
            }
          );
        }
      );
      const auto p1 = al_or(
        al_equal(r1, int64_t{31}),
        [&]() -> AlVal {
          return al_and(
            fixnump(r1),
            [&]() -> AlVal {
              return ((r1 >= int64_t{0}) && (r1 < int64_t{31}) && (!((pfix & xav_bit(r1)) == int64_t{0})));
            }
          );
        }
      );
      const auto v0 = al_if(al_truthy(p0), [&]() { return (cur | xav_bit(ek)); }, [&]() { return (cur & (xav_bit(ek) ^ int64_t{-1})); });
      const auto nv = al_if(al_truthy(p1), [&]() { return (v0 | xav_bit(al_fx_add(ek, int64_t{1}))); }, [&]() { return (v0 & (xav_bit(al_fx_add(ek, int64_t{1})) ^ int64_t{-1})); });
      if (nv == int64_t{0}) {
        return al_del(om0, int64_t{133});
      } else {
        return al_put(om0, int64_t{133}, nv);
      }
    } else {
      return al_del(om0, int64_t{133});
    }
  }
}

/// Mark every label in `ls` into string set `s`.
// local
[[nodiscard]] XaiStrSet xav_a64_gc_put_strs(std::vector<AlVal> ls, XaiStrSet s) {
  if (al_list_empty(ls)) {
    return s;
  } else {
    return xav_a64_gc_put_strs(
      al_tail(ls),
      al_if(al_is_str(al_head(ls)), [&]() { return al_put(s, al_head(ls), true); }, [&]() { return s; })
    );
  }
}

/// Scan `imap[i..n)` of function `fnm` for address-taken targets (`ataken`), direct call/tail-call edges (`cs`), and non-self callers (`nsc`).
// local
[[nodiscard]] std::tuple<XaiStrSet, std::vector<AlVal>, XaiStrSet> xav_a64_gc_scan_dco_insts(std::vector<AlVal> imap, int64_t i, int64_t n, std::string fnm, XaiStrIntMap l2b, XaiStrSet known, XaiStrSet ataken, std::vector<AlVal> cs, XaiStrSet nsc) {
  if (i >= n) {
    return std::make_tuple(ataken, cs, nsc);
  } else {
    const auto ins = al_at(imap, i);
    const auto op = al_head(ins);
    if (al_eq(op, al_sym("adr-lbl")) || al_eq(op, al_sym("adr-lbl-add"))) {
      const auto lbl = xav_i2(ins);
      const auto at1 = al_if(al_is_str(lbl), [&]() { return al_put(ataken, lbl, true); }, [&]() { return ataken; });
      const auto at2 = al_if(al_truthy(xav_sclo_lbl_p(lbl)), [&]() { return xav_a64_gc_put_strs(xav_sclo_code_lbls(lbl), at1); }, [&]() { return at1; });
      return xav_a64_gc_scan_dco_insts(
        imap,
        al_fx_add(i, int64_t{1}),
        n,
        fnm,
        l2b,
        known,
        at2,
        cs,
        nsc
      );
    } else if (al_eq(op, al_sym("bl"))) {
      const auto tgt = xav_i1(ins);
      if (al_is_str(tgt) && al_has(known, tgt)) {
        return xav_a64_gc_scan_dco_insts(
          imap,
          al_fx_add(i, int64_t{1}),
          n,
          fnm,
          l2b,
          known,
          ataken,
          al_cons(tgt, cs),
          al_if(al_equal(tgt, fnm), [&]() { return nsc; }, [&]() { return al_put(nsc, tgt, true); })
        );
      } else {
        return xav_a64_gc_scan_dco_insts(
          imap,
          al_fx_add(i, int64_t{1}),
          n,
          fnm,
          l2b,
          known,
          ataken,
          cs,
          nsc
        );
      }
    } else if (al_eq(op, al_sym("b"))) {
      const auto tgt = xav_i1(ins);
      if (al_is_str(tgt) && (!(al_has(l2b, xav_lbl_key(tgt)))) && al_has(known, tgt)) {
        return xav_a64_gc_scan_dco_insts(
          imap,
          al_fx_add(i, int64_t{1}),
          n,
          fnm,
          l2b,
          known,
          ataken,
          al_cons(tgt, cs),
          al_if(al_equal(tgt, fnm), [&]() { return nsc; }, [&]() { return al_put(nsc, tgt, true); })
        );
      } else {
        return xav_a64_gc_scan_dco_insts(
          imap,
          al_fx_add(i, int64_t{1}),
          n,
          fnm,
          l2b,
          known,
          ataken,
          cs,
          nsc
        );
      }
    } else if (al_truthy([&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbnz"))) {
        return true;
      } else {
        return nullptr;
      }
    }())) {
      const auto tgt = al_if((al_eq(op, al_sym("tbz")) || al_eq(op, al_sym("tbnz"))), [&]() { return xav_i3(ins); }, [&]() { return xav_i2(ins); });
      const auto ext_p = (al_is_str(tgt) &&
        (!(al_has(l2b, xav_lbl_key(tgt)))) &&
        (!al_truthy(xav_a64_trap_lbl_p(tgt))));
      if (al_truthy(ext_p) && al_has(known, tgt)) {
        return xav_a64_gc_scan_dco_insts(
          imap,
          al_fx_add(i, int64_t{1}),
          n,
          fnm,
          l2b,
          known,
          ataken,
          al_cons(tgt, cs),
          al_if(al_equal(tgt, fnm), [&]() { return nsc; }, [&]() { return al_put(nsc, tgt, true); })
        );
      } else if (al_truthy(ext_p)) {
        return xav_a64_gc_scan_dco_insts(
          imap,
          al_fx_add(i, int64_t{1}),
          n,
          fnm,
          l2b,
          known,
          al_put(ataken, tgt, true),
          cs,
          nsc
        );
      } else {
        return xav_a64_gc_scan_dco_insts(
          imap,
          al_fx_add(i, int64_t{1}),
          n,
          fnm,
          l2b,
          known,
          ataken,
          cs,
          nsc
        );
      }
    } else {
      return xav_a64_gc_scan_dco_insts(
        imap,
        al_fx_add(i, int64_t{1}),
        n,
        fnm,
        l2b,
        known,
        ataken,
        cs,
        nsc
      );
    }
  }
}

/// Collect `(values air-exp air-wp)` over `fents`: `air-exp` has AIR `export`/`isr`/`acr-preempt` functions; `air-wp`
/// has zero-parameter `xa-cli-main`/`main` whole-program entrypoints.
// local
[[nodiscard]] std::tuple<XaiStrSet, XaiStrSet> xav_a64_gc_air_entry_sets(std::vector<AlVal> fents, auto lmod, XaiStrSet aexp, XaiStrSet awp) {
  if (al_list_empty(fents) || (!al_is_pair(lmod))) {
    return std::make_tuple(aexp, awp);
  } else {
    const auto fe = al_head(fents);
    const auto mnm = al_if((al_is_pair(fe) && al_is_str(al_nth(int64_t{0}, fe))), [&]() { return al_nth(int64_t{0}, fe); }, [&]() { return nullptr; });
    const auto ev = al_if((al_is_pair(fe) && (xav_list_len(fe) >= int64_t{7})), [&]() { return al_nth(int64_t{6}, fe); }, [&]() { return nullptr; });
    const auto anm = al_if((al_is_pair(ev) && al_eq(al_head(ev), al_sym("ev"))), [&]() { return xav_t2_find_air_fn_tag(ev); }, [&]() { return nullptr; });
    const auto afn = [&]() -> AlVal {
      if (al_is_str(anm)) {
        return xav_t2_find_air_fn(lmod, anm);
      } else if (al_is_str(mnm)) {
        return xav_t2_find_air_fn(lmod, mnm);
      } else {
        return nullptr;
      }
    }();
    const auto b0 = al_if((al_is_pair(afn) && (xav_list_len(afn) >= int64_t{6})), [&]() { return al_tail(al_tail(al_tail(al_tail(al_tail(afn))))); }, [&]() { return nullptr; });
    const auto fa = [&]() -> AlVal {
      if (al_is_pair(b0) &&
        al_is_pair(al_head(b0)) &&
        al_equal(xav_air_id(al_head(al_head(b0))), "attrs")) {
        return al_tail(al_head(b0));
      } else {
        return nullptr;
      }
    }();
    const auto exp_ = al_and(
      al_is_pair(fa),
      [&]() -> AlVal {
        return al_or(
          xav_air_list_has_id_p(fa, "export"),
          [&]() -> AlVal {
            return al_or(
              xav_air_list_has_id_p(fa, "isr"),
              [&]() -> AlVal {
                return xav_air_list_has_id_p(fa, "acr-preempt");
              }
            );
          }
        );
      }
    );
    const auto wp = al_and(
      al_is_pair(afn),
      [&]() -> AlVal {
        return al_and(
          al_is_null(al_nth(int64_t{2}, afn)),
          [&]() -> AlVal {
            return [&]() -> AlVal {
              const auto fn1 = xav_air_id(al_nth(int64_t{1}, afn));
              return (al_equal(fn1, "xa-cli-main") || al_equal(fn1, "main"));
            }();
          }
        );
      }
    );
    return xav_a64_gc_air_entry_sets(
      al_tail(fents),
      lmod,
      al_if((al_is_str(mnm) && al_truthy(exp_)), [&]() { return al_put(aexp, mnm, true); }, [&]() { return aexp; }),
      al_if((al_is_str(mnm) && al_truthy(wp)), [&]() { return al_put(awp, mnm, true); }, [&]() { return awp; })
    );
  }
}

/// Forward BFS over direct call graph `edges` (`fn -> list of callees`) returning all functions reachable from `wl`.
// local
[[nodiscard]] XaiStrSet xav_a64_gc_dco_bfs(std::vector<AlVal> wl, AlMap edges, XaiStrSet vis) {
  if (al_list_empty(wl)) {
    return vis;
  } else if (al_has(vis, al_head(wl))) {
    return xav_a64_gc_dco_bfs(al_tail(wl), edges, vis);
  } else {
    return xav_a64_gc_dco_bfs(
      al_append(al_map_get_or(edges, al_head(wl), nullptr), al_tail(wl)),
      edges,
      al_put(vis, al_head(wl), true)
    );
  }
}

/// Scan all MIR functions in `fents`, building `(values ataken edges nsc)`.
// local
[[nodiscard]] std::tuple<XaiStrSet, AlMap, XaiStrSet> xav_a64_gc_dco_scan_all(std::vector<AlVal> fents, AlMap cfgm, XaiStrSet known, XaiStrSet ataken, AlMap edges, XaiStrSet nsc) {
  if (al_list_empty(fents)) {
    return std::make_tuple(ataken, edges, nsc);
  } else {
    const auto fe = al_head(fents);
    const auto fnm = al_if((al_is_pair(fe) && al_is_str(al_nth(int64_t{0}, fe))), [&]() { return al_nth(int64_t{0}, fe); }, [&]() { return ""; });
    if (al_equal(fnm, "")) {
      return xav_a64_gc_dco_scan_all(al_tail(fents), cfgm, known, ataken, edges, nsc);
    } else {
      const auto c = al_map_get_or(cfgm, fnm, nullptr);
      const auto imap = al_if(al_is_pair(c), [&]() { return al_nth(int64_t{0}, c); }, [&]() { return al_vec_from_list(al_nth(int64_t{4}, fe)); });
      const auto l2b = [&]() -> AlVal {
        if (al_is_pair(c)) {
          return al_nth(int64_t{3}, c);
        } else {
          return al_nth(int64_t{1}, xav_a64_index_loop(
            al_nth(int64_t{4}, fe),
            int64_t{0},
            int64_t{0},
            int64_t{0},
            nullptr,
            nullptr,
            AlMap{},
            AlMap{}
          ));
        }
      }();
      const auto [at1, cs1, nsc1] = xav_a64_gc_scan_dco_insts(
        imap,
        int64_t{0},
        al_len(imap),
        fnm,
        l2b,
        known,
        ataken,
        {},
        nsc
      );
      return xav_a64_gc_dco_scan_all(
        al_tail(fents),
        cfgm,
        known,
        at1,
        al_if(al_is_pair(cs1), [&]() { return al_put(edges, fnm, cs1); }, [&]() { return edges; }),
        nsc1
      );
    }
  }
}

/// Collect every callee target appearing in `edges` (`fn -> list of targets`) into `acc`.
// local
[[nodiscard]] XaiStrSet xav_a64_gc_all_called(std::vector<AlVal> ks, AlMap edges, XaiStrSet acc) {
  if (al_list_empty(ks)) {
    return acc;
  } else {
    return xav_a64_gc_all_called(
      al_tail(ks),
      edges,
      xav_a64_gc_put_strs(al_narrow<std::vector<AlVal>>(al_get(edges, al_head(ks))), acc)
    );
  }
}

/// Forward BFS over direct call graph `edges` (`fn -> list of callees`) skipping nodes in `blocked`.
// local
[[nodiscard]] XaiStrSet xav_a64_gc_dco_bfs_skip(std::vector<AlVal> wl, AlMap edges, XaiStrSet blocked, XaiStrSet vis) {
  if (al_list_empty(wl)) {
    return vis;
  } else if (al_has(vis, al_head(wl)) || al_has(blocked, al_head(wl))) {
    return xav_a64_gc_dco_bfs_skip(al_tail(wl), edges, blocked, vis);
  } else {
    return xav_a64_gc_dco_bfs_skip(
      al_append(al_map_get_or(edges, al_head(wl), nullptr), al_tail(wl)),
      edges,
      blocked,
      al_put(vis, al_head(wl), true)
    );
  }
}

/// Collect MIR names in `fents` having zero declared AIR `(fix)` formal parameters (safe `ap = 0` cycle breakers).
// local
[[nodiscard]] XaiStrSet xav_a64_gc_zero_pfix_set(std::vector<AlVal> fents, auto lmod, XaiStrSet acc) {
  if (al_list_empty(fents)) {
    return acc;
  } else {
    const auto fe = al_head(fents);
    const auto fnm = al_if((al_is_pair(fe) && al_is_str(al_nth(int64_t{0}, fe))), [&]() { return al_nth(int64_t{0}, fe); }, [&]() { return ""; });
    if (al_equal(fnm, "")) {
      return xav_a64_gc_zero_pfix_set(al_tail(fents), lmod, acc);
    } else {
      const auto [gm, em] = xav_a64_gc_entry_pfix(fe, lmod);
      return xav_a64_gc_zero_pfix_set(
        al_tail(fents),
        lmod,
        al_if(((gm == int64_t{0}) && (em == int64_t{0})), [&]() { return al_put(acc, fnm, true); }, [&]() { return acc; })
      );
    }
  }
}

/// Compute `(values roots edges dead0)` over `mir-fns`: `roots` contains every function that may be entered externally
/// (`hard-r`), zero-`(fix)` unreached cycle breakers, and every node remaining on an unrooted cycle (preventing any
/// self-bootstrapping cycle); `dead0` contains non-exported, non-address-taken helpers with zero external callers.
// local
[[nodiscard]] std::tuple<XaiStrSet, AlMap, XaiStrSet> xav_a64_gc_dco_roots(std::vector<AlVal> mir_fns, auto lmod, AlMap cfgm, XaiStrSet known) {
  const auto [ataken, edges, nsc] = xav_a64_gc_dco_scan_all(mir_fns, cfgm, known, {}, {}, {});
  const auto [aexp, awp] = xav_a64_gc_air_entry_sets(mir_fns, lmod, {}, {});
  const auto hard_r = xav_list_fold(
    [=](XaiStrSet m, std::string k) -> XaiStrSet {
      if (al_truthy(xav_env_ext_entry_p(k)) ||
        al_equal(k, "main") ||
        al_equal(k, "xfn_main") ||
        al_equal(k, "_start") ||
        al_has(ataken, k) ||
        al_has(aexp, k) ||
        al_has(awp, k)) {
        return al_put(m, k, true);
      } else {
        return m;
      }
    },
    AlMap{},
    al_map_keys(known)
  );
  const auto dead0 = xav_list_fold(
    [=](XaiStrSet m, std::string k) -> XaiStrSet {
      if ((!(al_has(hard_r, k))) && (!(al_has(nsc, k)))) {
        return al_put(m, k, true);
      } else {
        return m;
      }
    },
    AlMap{},
    al_map_keys(known)
  );
  const auto r0 = xav_list_fold(
    [=](XaiStrSet m, std::string k) -> XaiStrSet {
      if ((!(al_has(nsc, k))) && (!(al_has(dead0, k)))) {
        return al_put(m, k, true);
      } else {
        return m;
      }
    },
    hard_r,
    al_map_keys(known)
  );
  const auto reach = xav_a64_gc_dco_bfs(al_append(al_map_keys(r0), al_map_keys(dead0)), edges, {});
  const auto zpf = xav_a64_gc_zero_pfix_set(mir_fns, lmod, {});
  const auto r1 = xav_list_fold(
    [=](XaiStrSet m, std::string k) -> XaiStrSet {
      if ((!(al_has(reach, k))) && (!(al_has(dead0, k))) && al_has(zpf, k)) {
        return al_put(m, k, true);
      } else {
        return m;
      }
    },
    r0,
    al_map_keys(known)
  );
  const auto reach1 = xav_a64_gc_dco_bfs(al_append(al_map_keys(r1), al_map_keys(dead0)), edges, {});
  const auto cyc_r = xav_list_fold(
    [=](XaiStrSet m, std::string k) -> XaiStrSet {
      if (al_has(reach1, k) || al_has(dead0, k) || al_has(r1, k)) {
        return m;
      } else if (al_has(xav_a64_gc_dco_bfs_skip(
        al_narrow<std::vector<AlVal>>(al_map_get_or(edges, k, nullptr)),
        edges,
        r1,
        {}
      ), k)) {
        return al_put(m, k, true);
      } else {
        return m;
      }
    },
    r1,
    al_map_keys(known)
  );
  const auto reach2 = xav_a64_gc_dco_bfs(al_append(al_map_keys(cyc_r), al_map_keys(dead0)), edges, {});
  const auto roots = xav_list_fold(
    [=](XaiStrSet m, std::string k) -> XaiStrSet {
      if (al_has(reach2, k) || al_has(dead0, k)) {
        return m;
      } else {
        return al_put(m, k, true);
      }
    },
    cyc_r,
    al_map_keys(known)
  );
  return std::make_tuple(roots, edges, dead0);
}

/// Step block instructions `[i, lim)` starting from converged block in-state `st`, recording direct call sites `cs` and
/// verified closure-init `(L . (k . pfix-p))` observations `co` for `(bl "rt_rem_slot")` indices in `init-m`.
// local
[[nodiscard]] std::tuple<bool, std::vector<AlVal>, bool, std::vector<AlVal>, std::vector<AlVal>> xav_a64_gc_io_step_blk(std::vector<AlVal> imap, int64_t i, int64_t lim, std::vector<AlVal> st, int64_t meta_ngc, XaiStrSet sn, XaiStrSet ln, XaiStrIntMap lf, XaiStrSet known, AlMap init_m, std::string fnm, std::vector<AlVal> cs, std::vector<AlVal> co) {
  if (i >= lim) {
    return std::make_tuple(true, st, false, cs, co);
  } else {
    const auto ins = al_at(imap, i);
    const auto op = al_head(ins);
    const auto next_brk = ((al_fx_add(i, int64_t{1}) < lim) &&
      al_eq(al_head(al_at(imap, al_fx_add(i, int64_t{1}))), al_sym("brk")));
    if (al_eq(op, al_sym("brk"))) {
      return std::make_tuple(true, st, true, cs, co);
    } else if (al_eq(op, al_sym("bl")) &&
      al_is_str(xav_i1(ins)) &&
      al_truthy(xav_a64_trap_lbl_p(xav_i1(ins))) &&
      al_truthy(next_brk)) {
      return std::make_tuple(true, st, true, cs, co);
    } else {
      const auto cs1 = al_if((al_eq(op, al_sym("bl")) && al_is_str(xav_i1(ins)) && al_has(known, xav_i1(ins))), [&]() { return al_cons(al_cons(xav_i1(ins), al_cons((al_at_c<14>(st) & int64_t{255}), al_map_get_or(al_at_c<15>(st), int64_t{133}, int64_t{0}))), cs); }, [&]() { return cs; });
      const auto co1 = [&]() -> AlVal {
        if (al_eq(op, al_sym("bl")) && al_has(init_m, i)) {
          const auto lk = al_get(init_m, i);
          return al_cons(al_cons(al_head(lk), al_cons(al_tail(lk), xav_a64_gc_reg_pfix_p(int64_t{1}, al_at_c<14>(st)))), co);
        } else {
          return co;
        }
      }();
      const auto [ok, nst, _msg] = xav_a64_gc_step_inst(ins, st, meta_ngc, sn, ln, lf, fnm, i);
      if (!al_truthy(ok)) {
        return std::make_tuple(false, nst, false, cs1, co1);
      } else if (al_eq(op, al_sym("bl")) &&
        al_is_str(xav_i1(ins)) &&
        (!((al_map_get_or(lf, xav_i1(ins), int64_t{0}) & int64_t{2048}) == int64_t{0}))) {
        return std::make_tuple(true, nst, true, cs1, co1);
      } else {
        return xav_a64_gc_io_step_blk(
          imap,
          al_fx_add(i, int64_t{1}),
          lim,
          nst,
          meta_ngc,
          sn,
          ln,
          lf,
          known,
          init_m,
          fnm,
          cs1,
          co1
        );
      }
    }
  }
}

/// True when `tgt` is a non-returning trap or unwind runtime label (`rt_unwind_return` never returns to the caller).
// local
[[nodiscard]] bool xav_a64_gc_noret_lbl_p(auto tgt, XaiStrSet noret) {
  return (al_is_str(tgt) &&
    (al_truthy(xav_a64_trap_lbl_p(tgt)) ||
      al_equal(tgt, "rt_unwind_return") ||
      al_has(noret, tgt)));
}

/// True when block `bi` in `bmap`/`imap` has no normal return or non-`noret` external tail-exit (pure MIR check).
// local
[[nodiscard]] bool xav_a64_gc_blk_noret_p(std::vector<AlVal> imap, int64_t s, int64_t e, int64_t bi, int64_t nb, XaiStrIntMap l2b, std::vector<AlVal> jtbls, XaiStrSet noret) {
  const auto last_i = al_fx_sub(e, int64_t{1});
  const auto ins = al_if((last_i >= s), [&]() { return al_at(imap, last_i); }, [&]() { return nullptr; });
  const auto top = al_if(al_is_pair(ins), [&]() { return al_head(ins); }, [&]() { return nullptr; });
  const auto xar_case_k = top;
  if (al_equal(xar_case_k, al_sym("ret"))) {
    return false;
  } else if (al_equal(xar_case_k, al_sym("brk"))) {
    return true;
  } else if (al_equal(xar_case_k, al_sym("br"))) {
    const auto [is_jt, tlbl, _jr] = xav_a64_match_jtbl_br(imap, s, last_i, xav_i1(ins));
    return (al_truthy(is_jt) && al_is_str(tlbl) && al_is_pair(xav_a64_gc_find_jtbl(jtbls, tlbl)));
  } else if (al_equal(xar_case_k, al_sym("b"))) {
    const auto tgt = xav_i1(ins);
    return ((al_map_get_or(l2b, xav_lbl_key(tgt), int64_t{-1}) >= int64_t{0}) ||
      xav_a64_gc_noret_lbl_p(tgt, noret));
  } else if (al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbnz"))) {
    const auto tgt = al_if((al_eq(top, al_sym("tbz")) || al_eq(top, al_sym("tbnz"))), [&]() { return xav_i3(ins); }, [&]() { return xav_i2(ins); });
    return ((al_map_get_or(l2b, xav_lbl_key(tgt), int64_t{-1}) >= int64_t{0}) ||
      xav_a64_gc_noret_lbl_p(tgt, noret));
  } else {
    return (al_fx_add(bi, int64_t{1}) < nb);
  }
}

/// True when every block `[bi, nb)` of one MIR function satisfies `xav-a64-gc-blk-noret-p`.
// local
[[nodiscard]] bool xav_a64_gc_fn_noret_p(std::vector<AlVal> bmap, std::vector<AlVal> imap, int64_t bi, int64_t nb, XaiStrIntMap l2b, std::vector<AlVal> jtbls, XaiStrSet noret) {
  if (bi >= nb) {
    return true;
  } else if (xav_a64_gc_blk_noret_p(
    imap,
    al_head(al_at(bmap, bi)),
    al_tail(al_at(bmap, bi)),
    bi,
    nb,
    l2b,
    jtbls,
    noret
  )) {
    return xav_a64_gc_fn_noret_p(bmap, imap, al_fx_add(bi, int64_t{1}), nb, l2b, jtbls, noret);
  } else {
    return false;
  }
}

/// Compute MIR-proven non-returning function set `noret` over `mir-fns` (bounded 4-pass LFP: zero `ret`s, only traps/unwinds).
// local
[[nodiscard]] XaiStrSet xav_a64_gc_noret_set(std::vector<AlVal> mir_fns, AlMap cfgm, XaiStrSet noret, int64_t rem) {
  if (rem <= int64_t{0}) {
    return noret;
  } else {
    const auto n1 = xav_list_fold(
      [=](XaiStrSet m, std::vector<AlVal> fe) -> XaiStrSet {
        const auto fnm = al_if((al_is_pair(fe) && al_is_str(al_nth(int64_t{0}, fe))), [&]() { return al_nth(int64_t{0}, fe); }, [&]() { return ""; });
        if (al_equal(fnm, "") || al_has(m, fnm)) {
          return m;
        } else {
          const auto c = al_map_get_or(cfgm, fnm, nullptr);
          const auto imap = al_if(al_is_pair(c), [&]() { return al_nth(int64_t{0}, c); }, [&]() { return al_vec_from_list(al_nth(int64_t{4}, fe)); });
          const auto ix = [&]() -> AlVal {
            if (al_is_pair(c)) {
              return nullptr;
            } else {
              return xav_a64_index_loop(
                al_nth(int64_t{4}, fe),
                int64_t{0},
                int64_t{0},
                int64_t{0},
                nullptr,
                nullptr,
                AlMap{},
                AlMap{}
              );
            }
          }();
          const auto bmap = al_if(al_is_pair(c), [&]() { return al_nth(int64_t{1}, c); }, [&]() { return al_vec_from_list(al_nth(int64_t{0}, ix)); });
          const auto l2b = al_if(al_is_pair(c), [&]() { return al_nth(int64_t{3}, c); }, [&]() { return al_nth(int64_t{1}, ix); });
          const auto jtbls = al_if((xav_list_len(fe) >= int64_t{6}), [&]() { return al_nth(int64_t{5}, fe); }, [&]() { return nullptr; });
          if (xav_a64_gc_fn_noret_p(bmap, imap, int64_t{0}, al_len(bmap), l2b, jtbls, m)) {
            return al_put(m, fnm, true);
          } else {
            return m;
          }
        }
      },
      noret,
      mir_fns
    );
    if (al_len(n1) == al_len(noret)) {
      return n1;
    } else {
      return xav_a64_gc_noret_set(mir_fns, cfgm, n1, al_fx_sub(rem, int64_t{1}));
    }
  }
}

/// Refine `st` on the taken edge of a conditional tail-call (`cbz`/`cbnz`/`bcond`) before reading outgoing `pfix` args.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_gc_cond_taken_st(std::vector<AlVal> st, AlSym top, std::vector<AlVal> ins) {
  const auto cfxm = al_at_c<12>(st);
  const auto cinv = al_at_c<13>(st);
  const auto cc = al_if(al_eq(top, al_sym("bcond")), [&]() { return xav_i1(ins); }, [&]() { return ""; });
  const auto eq_p = (al_equal(cc, "eq") || al_equal(cc, "e"));
  const auto ne_p = al_equal(cc, "ne");
  const auto cc_ev = [&]() -> AlVal {
    if (al_eq(top, al_sym("bcond")) &&
      (cinv <= int64_t{-4}) &&
      (cinv >= int64_t{-19}) &&
      (!(cfxm == int64_t{0}))) {
      return xav_a64_nzcv_cc_eval(cc, al_fx_sub(int64_t{-4}, cinv));
    } else {
      return int64_t{-1};
    }
  }();
  if (al_eq(top, al_sym("bcond")) &&
    al_truthy(eq_p) &&
    (cinv == int64_t{-1}) &&
    (!(cfxm == int64_t{0}))) {
    return xav_a64_gc_refine_fx(st, cfxm);
  } else if (al_eq(top, al_sym("bcond")) &&
    al_truthy(ne_p) &&
    (cinv == int64_t{-3}) &&
    (!(cfxm == int64_t{0}))) {
    return xav_a64_gc_refine_fx(st, cfxm);
  } else if (cc_ev == int64_t{0}) {
    return xav_a64_gc_refine_fx(st, cfxm);
  } else if (al_eq(top, al_sym("cbz"))) {
    return xav_a64_gc_refine_cbz(st, xav_i1(ins), cfxm, cinv);
  } else if (al_eq(top, al_sym("cbnz")) &&
    al_truthy(fixnump(xav_i1(ins))) &&
    (xav_i1(ins) >= int64_t{0}) &&
    (xav_i1(ins) < int64_t{31}) &&
    al_has(al_at_c<15>(st), al_fx_add(int64_t{750}, xav_i1(ins)))) {
    return xav_a64_gc_refine_fx(st, al_get(al_at_c<15>(st), al_fx_add(int64_t{750}, xav_i1(ins))));
  } else {
    return st;
  }
}

/// Scan all converged reachable blocks `bis` in `in-m` to compute `(values ok ret-mask call-sites clo-obs)` for one function.
// local
[[nodiscard]] std::tuple<bool, int64_t, std::vector<AlVal>, std::vector<AlVal>> xav_a64_gc_collect_fn_io(std::vector<AlVal> bis, AlMap in_m, std::vector<AlVal> bmap, std::vector<AlVal> imap, XaiStrIntMap l2b, std::vector<AlVal> jtbls, int64_t meta_ngc, XaiStrSet sn, XaiStrSet ln, XaiStrIntMap lf, XaiStrIntMap rp, XaiStrSet known, XaiStrSet noret, AlMap init_m, std::string fnm, int64_t rm, std::vector<AlVal> cs, std::vector<AlVal> co) {
  if (al_list_empty(bis)) {
    return std::make_tuple(true, rm, cs, co);
  } else {
    const auto bi = al_head(bis);
    const auto st = al_get(in_m, bi);
    const auto br = al_at(bmap, bi);
    const auto s = al_head(br);
    const auto e = al_tail(br);
    const auto last_i = al_fx_sub(e, int64_t{1});
    const auto last_ins = al_if((last_i >= s), [&]() { return al_at(imap, last_i); }, [&]() { return nullptr; });
    const auto top = al_if(al_is_pair(last_ins), [&]() { return al_head(last_ins); }, [&]() { return nullptr; });
    const auto is_term = [&]() -> AlVal {
      const auto xar_case_k = top;
      if (al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbnz")) || al_equal(xar_case_k, al_sym("ret")) || al_equal(xar_case_k, al_sym("br")) || al_equal(xar_case_k, al_sym("brk"))) {
        return true;
      } else {
        return nullptr;
      }
    }();
    const auto body_end = al_if(al_truthy(is_term), [&]() { return last_i; }, [&]() { return e; });
    const auto [ok, st1, dead, cs1, co1] = xav_a64_gc_io_step_blk(
      imap,
      s,
      body_end,
      st,
      meta_ngc,
      sn,
      ln,
      lf,
      known,
      init_m,
      fnm,
      cs,
      co
    );
    if (!al_truthy(ok)) {
      return std::make_tuple(false, int64_t{0}, cs1, co1);
    } else if (al_truthy(dead)) {
      return xav_a64_gc_collect_fn_io(
        al_tail(bis),
        in_m,
        bmap,
        imap,
        l2b,
        jtbls,
        meta_ngc,
        sn,
        ln,
        lf,
        rp,
        known,
        noret,
        init_m,
        fnm,
        rm,
        cs1,
        co1
      );
    } else if (!al_truthy(is_term)) {
      const auto rm1 = ((al_fx_add(bi, int64_t{1}) < al_len(bmap)) ? rm : int64_t{0});
      return xav_a64_gc_collect_fn_io(
        al_tail(bis),
        in_m,
        bmap,
        imap,
        l2b,
        jtbls,
        meta_ngc,
        sn,
        ln,
        lf,
        rp,
        known,
        noret,
        init_m,
        fnm,
        rm1,
        cs1,
        co1
      );
    } else if (al_eq(top, al_sym("ret"))) {
      const auto g = (al_at_c<14>(st1) & int64_t{255});
      const auto x0_nil = (al_map_get_or(al_at_c<9>(st1), int64_t{0}, int64_t{-1}) == int64_t{7});
      const auto nf = [&]() -> AlVal {
        if ((!((g & int64_t{1}) == int64_t{0})) ||
          al_truthy(x0_nil) ||
          (al_map_get_or(al_at_c<15>(st1), int64_t{600}, int64_t{0}) == int64_t{5})) {
          return int64_t{512};
        } else {
          return int64_t{0};
        }
      }();
      const auto pr = [&]() -> AlVal {
        if ((al_map_get_or(al_at_c<15>(st1), int64_t{136}, int64_t{0}) == int64_t{1}) ||
          (al_map_get_or(al_at_c<15>(st1), int64_t{137}, int64_t{0}) == int64_t{1}) ||
          al_truthy(x0_nil)) {
          return int64_t{1024};
        } else {
          return int64_t{0};
        }
      }();
      const auto mvc = al_if((al_map_get_or(al_at_c<15>(st1), int64_t{151}, int64_t{0}) == int64_t{1}), [&]() { return al_map_get_or(al_at_c<15>(st1), int64_t{150}, int64_t{0}); }, [&]() { return int64_t{0}; });
      const auto mvd = al_if((mvc >= int64_t{2}), [&]() { return al_shl((g & al_fx_sub(xav_bit(mvc), int64_t{2})), int64_t{11}); }, [&]() { return int64_t{0}; });
      return xav_a64_gc_collect_fn_io(
        al_tail(bis),
        in_m,
        bmap,
        imap,
        l2b,
        jtbls,
        meta_ngc,
        sn,
        ln,
        lf,
        rp,
        known,
        noret,
        init_m,
        fnm,
        (rm & (g | (nf | (pr | mvd)))),
        cs1,
        co1
      );
    } else if (al_eq(top, al_sym("brk"))) {
      return xav_a64_gc_collect_fn_io(
        al_tail(bis),
        in_m,
        bmap,
        imap,
        l2b,
        jtbls,
        meta_ngc,
        sn,
        ln,
        lf,
        rp,
        known,
        noret,
        init_m,
        fnm,
        rm,
        cs1,
        co1
      );
    } else if (al_eq(top, al_sym("br"))) {
      const auto [is_jt, tlbl, _jr] = xav_a64_match_jtbl_br(imap, s, last_i, xav_i1(last_ins));
      const auto tgts = al_if((al_truthy(is_jt) && al_is_str(tlbl)), [&]() { return xav_a64_gc_find_jtbl(jtbls, tlbl); }, [&]() { return nullptr; });
      const auto rm1 = ((al_truthy(is_jt) && al_is_pair(tgts)) ? rm : int64_t{0});
      return xav_a64_gc_collect_fn_io(
        al_tail(bis),
        in_m,
        bmap,
        imap,
        l2b,
        jtbls,
        meta_ngc,
        sn,
        ln,
        lf,
        rp,
        known,
        noret,
        init_m,
        fnm,
        rm1,
        cs1,
        co1
      );
    } else if (al_eq(top, al_sym("b"))) {
      const auto tgt = xav_i1(last_ins);
      const auto ti = al_map_get_or(l2b, xav_lbl_key(tgt), int64_t{-1});
      const auto pr_s = ((al_map_get_or(al_at_c<15>(st1), int64_t{136}, int64_t{0}) == int64_t{1}) ? int64_t{1024} : int64_t{0});
      if (ti >= int64_t{0}) {
        return xav_a64_gc_collect_fn_io(
          al_tail(bis),
          in_m,
          bmap,
          imap,
          l2b,
          jtbls,
          meta_ngc,
          sn,
          ln,
          lf,
          rp,
          known,
          noret,
          init_m,
          fnm,
          rm,
          cs1,
          co1
        );
      } else if (xav_a64_gc_noret_lbl_p(tgt, noret)) {
        const auto cs2 = al_if((al_is_str(tgt) && al_has(known, tgt)), [&]() { return al_cons(al_cons(tgt, al_cons((al_at_c<14>(st1) & int64_t{255}), al_map_get_or(al_at_c<15>(st1), int64_t{133}, int64_t{0}))), cs1); }, [&]() { return cs1; });
        return xav_a64_gc_collect_fn_io(
          al_tail(bis),
          in_m,
          bmap,
          imap,
          l2b,
          jtbls,
          meta_ngc,
          sn,
          ln,
          lf,
          rp,
          known,
          noret,
          init_m,
          fnm,
          rm,
          cs2,
          co1
        );
      } else if (al_is_str(tgt) && al_truthy(xav_a64_gc_rt_fix_ret_p(tgt))) {
        return xav_a64_gc_collect_fn_io(
          al_tail(bis),
          in_m,
          bmap,
          imap,
          l2b,
          jtbls,
          meta_ngc,
          sn,
          ln,
          lf,
          rp,
          known,
          noret,
          init_m,
          fnm,
          (rm & (int64_t{513} | pr_s)),
          cs1,
          co1
        );
      } else if (al_equal(tgt, "rt_tail_guard") &&
        al_has(al_at_c<9>(st1), int64_t{11}) &&
        (al_get(al_at_c<9>(st1), int64_t{11}) == int64_t{1})) {
        return xav_a64_gc_collect_fn_io(
          al_tail(bis),
          in_m,
          bmap,
          imap,
          l2b,
          jtbls,
          meta_ngc,
          sn,
          ln,
          lf,
          rp,
          known,
          noret,
          init_m,
          fnm,
          (rm & (int64_t{513} | pr_s)),
          cs1,
          co1
        );
      } else if (al_is_str(tgt) && al_has(known, tgt)) {
        const auto cs2 = al_cons(al_cons(tgt, al_cons((al_at_c<14>(st1) & int64_t{255}), al_map_get_or(al_at_c<15>(st1), int64_t{133}, int64_t{0}))), cs1);
        const auto trp = al_map_get_or(rp, tgt, int64_t{0});
        const auto pr_t = [&]() -> AlVal {
          if ((pr_s > int64_t{0}) ||
            ((!((trp & int64_t{1024}) == int64_t{0})) &&
              (!((al_map_get_or(al_at_c<15>(st1), int64_t{135}, int64_t{0}) & int64_t{1}) == int64_t{0})))) {
            return int64_t{1024};
          } else {
            return int64_t{0};
          }
        }();
        return xav_a64_gc_collect_fn_io(
          al_tail(bis),
          in_m,
          bmap,
          imap,
          l2b,
          jtbls,
          meta_ngc,
          sn,
          ln,
          lf,
          rp,
          known,
          noret,
          init_m,
          fnm,
          (rm & ((trp & int64_t{520959}) | pr_t)),
          cs2,
          co1
        );
      } else {
        return xav_a64_gc_collect_fn_io(
          al_tail(bis),
          in_m,
          bmap,
          imap,
          l2b,
          jtbls,
          meta_ngc,
          sn,
          ln,
          lf,
          rp,
          known,
          noret,
          init_m,
          fnm,
          int64_t{0},
          cs1,
          co1
        );
      }
    } else {
      const auto tgt = al_if((al_eq(top, al_sym("tbz")) || al_eq(top, al_sym("tbnz"))), [&]() { return xav_i3(last_ins); }, [&]() { return xav_i2(last_ins); });
      const auto ti = al_map_get_or(l2b, xav_lbl_key(tgt), int64_t{-1});
      const auto st_t = al_if((ti >= int64_t{0}), [&]() { return st1; }, [&]() { return xav_a64_gc_cond_taken_st(st1, top, last_ins); });
      const auto pr_s = ((al_map_get_or(al_at_c<15>(st_t), int64_t{136}, int64_t{0}) == int64_t{1}) ? int64_t{1024} : int64_t{0});
      if ((ti >= int64_t{0}) || xav_a64_gc_noret_lbl_p(tgt, noret)) {
        const auto cs2 = al_if(((ti < int64_t{0}) && al_is_str(tgt) && al_has(known, tgt)), [&]() { return al_cons(al_cons(tgt, al_cons((al_at_c<14>(st_t) & int64_t{255}), al_map_get_or(al_at_c<15>(st_t), int64_t{133}, int64_t{0}))), cs1); }, [&]() { return cs1; });
        return xav_a64_gc_collect_fn_io(
          al_tail(bis),
          in_m,
          bmap,
          imap,
          l2b,
          jtbls,
          meta_ngc,
          sn,
          ln,
          lf,
          rp,
          known,
          noret,
          init_m,
          fnm,
          rm,
          cs2,
          co1
        );
      } else if (al_is_str(tgt) && al_truthy(xav_a64_gc_rt_fix_ret_p(tgt))) {
        return xav_a64_gc_collect_fn_io(
          al_tail(bis),
          in_m,
          bmap,
          imap,
          l2b,
          jtbls,
          meta_ngc,
          sn,
          ln,
          lf,
          rp,
          known,
          noret,
          init_m,
          fnm,
          (rm & (int64_t{513} | pr_s)),
          cs1,
          co1
        );
      } else if (al_is_str(tgt) && al_has(known, tgt)) {
        const auto cs2 = al_cons(al_cons(tgt, al_cons((al_at_c<14>(st_t) & int64_t{255}), al_map_get_or(al_at_c<15>(st_t), int64_t{133}, int64_t{0}))), cs1);
        const auto trp = al_map_get_or(rp, tgt, int64_t{0});
        const auto pr_t = [&]() -> AlVal {
          if ((pr_s > int64_t{0}) ||
            ((!((trp & int64_t{1024}) == int64_t{0})) &&
              (!((al_map_get_or(al_at_c<15>(st_t), int64_t{135}, int64_t{0}) & int64_t{1}) == int64_t{0})))) {
            return int64_t{1024};
          } else {
            return int64_t{0};
          }
        }();
        return xav_a64_gc_collect_fn_io(
          al_tail(bis),
          in_m,
          bmap,
          imap,
          l2b,
          jtbls,
          meta_ngc,
          sn,
          ln,
          lf,
          rp,
          known,
          noret,
          init_m,
          fnm,
          (rm & ((trp & int64_t{520959}) | pr_t)),
          cs2,
          co1
        );
      } else {
        return xav_a64_gc_collect_fn_io(
          al_tail(bis),
          in_m,
          bmap,
          imap,
          l2b,
          jtbls,
          meta_ngc,
          sn,
          ln,
          lf,
          rp,
          known,
          noret,
          init_m,
          fnm,
          int64_t{0},
          cs1,
          co1
        );
      }
    }
  }
}

/// Run MIR `pfix` worklist on one function `fe` under current `(ap, rp, cf, lf)`, returning `(values ok ret-mask eg ee cs co)`.
// local
[[nodiscard]] std::tuple<bool, int64_t, int64_t, int64_t, std::vector<AlVal>, std::vector<AlVal>> xav_a64_gc_mir_scan_fn(std::vector<AlVal> fe, auto cfg, XaiStrSet known, XaiStrSet noret, XaiStrSet sn, XaiStrSet ln, XaiStrIntMap lf, XaiStrIntMap rp, AlMap ap, XaiStrIntMap cf, AlMap init_m) {
  const auto fnm = al_nth(int64_t{0}, fe);
  const auto meta_ngc = al_nth(int64_t{1}, fe);
  const auto insts = al_nth(int64_t{4}, fe);
  const auto jtbls = al_if((xav_list_len(fe) >= int64_t{6}), [&]() { return al_nth(int64_t{5}, fe); }, [&]() { return nullptr; });
  const auto imap = al_if(al_is_pair(cfg), [&]() { return al_nth(int64_t{0}, cfg); }, [&]() { return al_vec_from_list(insts); });
  const auto ix = [&]() -> AlVal {
    if (al_is_pair(cfg)) {
      return nullptr;
    } else {
      return xav_a64_index_loop(
        insts,
        int64_t{0},
        int64_t{0},
        int64_t{0},
        nullptr,
        nullptr,
        AlMap{},
        AlMap{}
      );
    }
  }();
  const auto bmap = al_if(al_is_pair(cfg), [&]() { return al_nth(int64_t{1}, cfg); }, [&]() { return al_vec_from_list(al_nth(int64_t{0}, ix)); });
  const auto l2b = al_if(al_is_pair(cfg), [&]() { return al_nth(int64_t{3}, cfg); }, [&]() { return al_nth(int64_t{1}, ix); });
  const auto nb = al_len(bmap);
  const auto ap_e = al_map_get_or(ap, fnm, nullptr);
  const auto epg = al_if(al_is_pair(ap_e), [&]() { return al_head(ap_e); }, [&]() { return int64_t{0}; });
  const auto epe = al_if(al_is_pair(ap_e), [&]() { return al_tail(ap_e); }, [&]() { return int64_t{0}; });
  const auto clom = al_map_get_or(cf, fnm, int64_t{0});
  const auto [ok, _msg, in_m] = xav_a64_gc_wl(
    al_list(int64_t{0}),
    al_put(AlMap{}, int64_t{0}, xav_a64_gc_entry_st(epg, epe, clom)),
    bmap,
    imap,
    l2b,
    jtbls,
    meta_ngc,
    sn,
    ln,
    lf,
    fnm,
    int64_t{0},
    al_fx_add(int64_t{256}, al_fx_mul(nb, int64_t{32}))
  );
  if (!al_truthy(ok)) {
    return std::make_tuple(false, int64_t{0}, int64_t{0}, int64_t{0}, {}, {});
  } else {
    const auto st0 = al_get(in_m, int64_t{0});
    const auto eg = (al_at_c<14>(st0) & int64_t{255});
    const auto ee = al_map_get_or(al_at_c<15>(st0), int64_t{128}, int64_t{0});
    const auto [ok2, rm, cs, co] = xav_a64_gc_collect_fn_io(
      al_map_keys(in_m),
      in_m,
      bmap,
      imap,
      l2b,
      jtbls,
      meta_ngc,
      sn,
      ln,
      lf,
      rp,
      known,
      noret,
      init_m,
      fnm,
      int64_t{521983},
      {},
      {}
    );
    return std::make_tuple(al_truthy(ok2), al_if(al_truthy(ok2), [&]() { return rm; }, [&]() { return int64_t{0}; }), eg, ee, cs, co);
  }
}

/// Merge call-site `(tgt . (cg . ce))` list `cs` into `(values next-ap seen-call)` (narrowing `ap` via `fxand`).
// local
[[nodiscard]] std::tuple<AlMap, XaiStrSet> xav_a64_gc_apply_cs(std::vector<AlVal> cs, AlMap nap, XaiStrSet seen) {
  if (al_list_empty(cs)) {
    return std::make_tuple(nap, seen);
  } else {
    const auto e = al_head(cs);
    const auto tgt = al_head(e);
    const auto cg = al_head(al_tail(e));
    const auto ce = al_tail(al_tail(e));
    if (al_has(nap, tgt)) {
      const auto cur = al_get(nap, tgt);
      const auto ng = (al_head(cur) & cg);
      const auto ne = (al_tail(cur) & ce);
      const auto nap1 = al_if(((ng == int64_t{0}) && (ne == int64_t{0})), [&]() { return al_del(nap, tgt); }, [&]() { return al_put(nap, tgt, al_cons(ng, ne)); });
      return xav_a64_gc_apply_cs(al_tail(cs), nap1, al_put(seen, tgt, true));
    } else {
      return xav_a64_gc_apply_cs(al_tail(cs), nap, seen);
    }
  }
}

/// Drop every callee in `tgts` from `nap` (used fail-closed when a caller fails MIR verification).
// local
[[nodiscard]] AlMap xav_a64_gc_drop_ap_tgts(std::vector<AlVal> tgts, AlMap nap) {
  if (al_list_empty(tgts)) {
    return nap;
  } else {
    return xav_a64_gc_drop_ap_tgts(
      al_tail(tgts),
      al_if(al_has(nap, al_head(tgts)), [&]() { return al_del(nap, al_head(tgts)); }, [&]() { return nap; })
    );
  }
}

/// True when any callee in `tgts` currently has an entry in `ap`.
// local
[[nodiscard]] bool xav_a64_gc_calls_ap_p(std::vector<AlVal> tgts, AlMap ap) {
  if (al_list_empty(tgts)) {
    return false;
  } else if (al_has(ap, al_head(tgts))) {
    return true;
  } else {
    return xav_a64_gc_calls_ap_p(al_tail(tgts), ap);
  }
}

/// Merge fixvec flags (`fvx`, bit 8) with MIR-verified return-summary map `rp` (bits 0..7, 9, 10, 12..18) into combined `lf` map.
// local
[[nodiscard]] XaiStrIntMap xav_a64_gc_combine_lf(XaiStrIntMap rp, XaiStrIntMap fvx) {
  return al_map_fold([=](XaiStrIntMap m, std::string k, int64_t v) -> XaiStrIntMap {
    return al_put(m, k, (al_map_get_or(m, k, int64_t{0}) | (v & int64_t{521983})));
  }, fvx, rp);
}

/// Merge closure-init `(L . (k . pfix-p))` observations `co` into `(values next-cf cseen)`.
// local
[[nodiscard]] std::tuple<XaiStrIntMap, XaiStrIntMap> xav_a64_gc_apply_co(std::vector<AlVal> co, XaiStrIntMap ncf, XaiStrIntMap cseen) {
  if (al_list_empty(co)) {
    return std::make_tuple(ncf, cseen);
  } else {
    const auto e = al_head(co);
    const auto tgt = al_head(e);
    const auto k = al_head(al_tail(e));
    const auto pf = al_tail(al_tail(e));
    const auto bit = xav_bit(k);
    if (!(al_has(ncf, tgt))) {
      return xav_a64_gc_apply_co(al_tail(co), ncf, cseen);
    } else if (al_truthy(pf)) {
      return xav_a64_gc_apply_co(
        al_tail(co),
        ncf,
        al_put(cseen, tgt, (al_map_get_or(cseen, tgt, int64_t{0}) | bit))
      );
    } else {
      const auto nv = (al_get(ncf, tgt) & (bit ^ int64_t{-1}));
      return xav_a64_gc_apply_co(
        al_tail(co),
        al_if((nv == int64_t{0}), [&]() { return al_del(ncf, tgt); }, [&]() { return al_put(ncf, tgt, nv); }),
        cseen
      );
    }
  }
}

/// Drop every closure in `ls` from `ncf` (fail-closed when an allocating function fails MIR verification).
// local
[[nodiscard]] XaiStrIntMap xav_a64_gc_drop_cf(std::vector<AlVal> ls, XaiStrIntMap ncf) {
  if (al_list_empty(ls)) {
    return ncf;
  } else {
    return xav_a64_gc_drop_cf(
      al_tail(ls),
      al_if(al_has(ncf, al_head(ls)), [&]() { return al_del(ncf, al_head(ls)); }, [&]() { return ncf; })
    );
  }
}

/// True when any name in `ls` currently has an entry in `xai-str-int-map` `m`.
// local
[[nodiscard]] bool xav_a64_gc_any_in_im_p(std::vector<AlVal> ls, XaiStrIntMap m) {
  if (al_list_empty(ls)) {
    return false;
  } else if (al_has(m, al_head(ls))) {
    return true;
  } else {
    return xav_a64_gc_any_in_im_p(al_tail(ls), m);
  }
}

/// Scan backward up to `rem` straight-line instructions before `(bl "rt_alloc_clo")` at `i` for `(adr-lbl 0 L)` and `(movz 2 n 0)`.
// local
[[nodiscard]] std::tuple<std::optional<std::string>, int64_t, int64_t> xav_a64_gc_clo_pre(std::vector<AlVal> imap, int64_t i, int64_t rem, std::optional<std::string> flbl, int64_t nc, bool w0, bool w2) {
  if ((i < int64_t{0}) || (rem <= int64_t{0}) || (al_is_str(flbl) && (nc > int64_t{0}))) {
    return std::make_tuple(flbl, nc, int64_t{-1});
  } else {
    const auto ins = al_at(imap, i);
    const auto op = al_head(ins);
    if (al_truthy([&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_equal(xar_case_k, al_sym("lbl")) || al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbnz")) || al_equal(xar_case_k, al_sym("bl")) || al_equal(xar_case_k, al_sym("blr")) || al_equal(xar_case_k, al_sym("br")) || al_equal(xar_case_k, al_sym("ret")) || al_equal(xar_case_k, al_sym("brk"))) {
        return true;
      } else {
        return nullptr;
      }
    }())) {
      return std::make_tuple(flbl, nc, int64_t{-1});
    } else {
      const auto wm = xav_a64_gpr_write_mask(ins);
      const auto got_l = ((!w0) &&
        al_is_null(flbl) &&
        al_eq(op, al_sym("adr-lbl")) &&
        al_equal(xav_i1(ins), int64_t{0}) &&
        al_is_str(xav_i2(ins)));
      const auto got_n = al_and(
        (!w2),
        [&]() -> AlVal {
          return al_and(
            (nc <= int64_t{0}),
            [&]() -> AlVal {
              return al_and(
                al_eq(op, al_sym("movz")),
                [&]() -> AlVal {
                  return al_and(
                    al_equal(xav_i1(ins), int64_t{2}),
                    [&]() -> AlVal {
                      return al_and(
                        al_equal(xav_i3(ins), int64_t{0}),
                        [&]() -> AlVal {
                          return al_and(
                            fixnump(xav_i2(ins)),
                            [&]() -> AlVal {
                              return ((xav_i2(ins) >= int64_t{1}) && (xav_i2(ins) <= int64_t{52}));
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
      if (al_truthy(got_l)) {
        if (nc > int64_t{0}) {
          return std::make_tuple(xav_i2(ins), nc, i);
        } else {
          const auto [fl2, nc2, _i2] = xav_a64_gc_clo_pre(
            imap,
            al_fx_sub(i, int64_t{1}),
            al_fx_sub(rem, int64_t{1}),
            xav_i2(ins),
            nc,
            true,
            (w2 || (!((wm & int64_t{4}) == int64_t{0})))
          );
          return std::make_tuple(fl2, nc2, i);
        }
      } else {
        return xav_a64_gc_clo_pre(
          imap,
          al_fx_sub(i, int64_t{1}),
          al_fx_sub(rem, int64_t{1}),
          flbl,
          al_if(al_truthy(got_n), [&]() { return xav_i2(ins); }, [&]() { return nc; }),
          (w0 || (!((wm & int64_t{1}) == int64_t{0}))),
          (w2 || (!((wm & int64_t{4}) == int64_t{0})))
        );
      }
    }
  }
}

/// Match `ncaps` straight-line `(bl "rt_rem_slot")` capture-init blocks for closure `flbl` starting at `p`, recording `cidx -> (flbl . k)`.
// local
[[nodiscard]] std::tuple<bool, AlMap, int64_t> xav_a64_gc_clo_match_slots(std::vector<AlVal> imap, int64_t n, int64_t p, int64_t k, int64_t ncaps, std::string flbl, int64_t coff, AlMap im) {
  if (k >= ncaps) {
    return std::make_tuple(true, im, p);
  } else if (p >= n) {
    return std::make_tuple(false, im, p);
  } else {
    const auto want = al_fx_add(int64_t{36}, al_fx_mul(int64_t{8}, k));
    const auto i0 = al_at(imap, p);
    const auto p1 = [&]() -> AlVal {
      if (al_eq(al_head(i0), al_sym("ldur-x")) &&
        al_equal(xav_i1(i0), int64_t{0}) &&
        al_equal(xav_i2(i0), int64_t{29}) &&
        al_equal(xav_i3(i0), coff)) {
        return al_fx_add(p, int64_t{1});
      } else if ((al_fx_add(p, int64_t{1}) < n) &&
        al_eq(al_head(i0), al_sym("sub-i")) &&
        al_truthy(al_member(xav_i1(i0), sexp(int64_t{0}, int64_t{17}))) &&
        al_equal(xav_i2(i0), int64_t{29}) &&
        al_equal(xav_i3(i0), al_fx_sub(int64_t{0}, coff)) &&
        al_equal(al_at(imap, al_fx_add(p, int64_t{1})), al_list(al_sym("ldr-x"), int64_t{0}, xav_i1(i0), int64_t{0}))) {
        return al_fx_add(p, int64_t{2});
      } else if (k == int64_t{0}) {
        return p;
      } else {
        return int64_t{-1};
      }
    }();
    const auto p2 = [&]() -> AlVal {
      if ((p1 < int64_t{0}) || (p1 >= n)) {
        return int64_t{-1};
      } else if (al_equal(al_at(imap, p1), al_list(al_sym("add-i"), int64_t{0}, int64_t{0}, want))) {
        return al_fx_add(p1, int64_t{1});
      } else if ((al_fx_add(p1, int64_t{1}) < n) &&
        al_equal(al_at(imap, p1), al_list(al_sym("movz"), int64_t{17}, want, int64_t{0})) &&
        al_equal(al_at(imap, al_fx_add(p1, int64_t{1})), sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{17}))) {
        return al_fx_add(p1, int64_t{2});
      } else {
        return int64_t{-1};
      }
    }();
    const auto p3 = [&]() -> AlVal {
      if ((p2 < int64_t{0}) || (p2 >= n)) {
        return int64_t{-1};
      } else if (al_truthy([&]() -> AlVal {
        const auto ins2 = al_at(imap, p2);
        return al_and(
          al_member(al_head(ins2), sexp(
            al_sym("ldur-x"),
            al_sym("ldr-x"),
            al_sym("mov-rr"),
            al_sym("movz"),
            al_sym("movn")
          )),
          [&]() -> AlVal {
            return al_equal(xav_i1(ins2), int64_t{1});
          }
        );
      }())) {
        return al_fx_add(p2, int64_t{1});
      } else if ((al_fx_add(p2, int64_t{1}) < n) &&
        al_eq(al_head(al_at(imap, p2)), al_sym("sub-i")) &&
        al_truthy(al_member(xav_i1(al_at(imap, p2)), sexp(int64_t{1}, int64_t{17}))) &&
        al_equal(xav_i2(al_at(imap, p2)), int64_t{29}) &&
        al_equal(al_at(imap, al_fx_add(p2, int64_t{1})), al_list(al_sym("ldr-x"), int64_t{1}, xav_i1(al_at(imap, p2)), int64_t{0}))) {
        return al_fx_add(p2, int64_t{2});
      } else {
        return int64_t{-1};
      }
    }();
    if ((p3 >= int64_t{0}) &&
      (p3 < n) &&
      al_equal(al_at(imap, p3), sexp(al_sym("bl"), "rt_rem_slot"))) {
      return xav_a64_gc_clo_match_slots(
        imap,
        n,
        al_fx_add(p3, int64_t{1}),
        al_fx_add(k, int64_t{1}),
        ncaps,
        flbl,
        coff,
        al_put(im, p3, al_cons(flbl, k))
      );
    } else {
      return std::make_tuple(false, im, p);
    }
  }
}

/// Match spill of fresh closure `x0` to `[x29 + coff]` right after `(bl "rt_alloc_clo")` at `i` and its `ncaps` init slots.
// local
[[nodiscard]] std::tuple<bool, AlMap, int64_t> xav_a64_gc_clo_match_after(std::vector<AlVal> imap, int64_t n, int64_t i, std::string flbl, int64_t ncaps, AlMap im) {
  const auto p = al_fx_add(i, int64_t{1});
  if (p >= n) {
    return std::make_tuple(false, im, p);
  } else if (al_truthy([&]() -> AlVal {
    const auto ins = al_at(imap, p);
    return al_and(
      (al_eq(al_head(ins), al_sym("stur-x")) || al_eq(al_head(ins), al_sym("str-x"))),
      [&]() -> AlVal {
        return al_and(
          al_equal(xav_i1(ins), int64_t{0}),
          [&]() -> AlVal {
            return al_and(
              al_equal(xav_i2(ins), int64_t{29}),
              [&]() -> AlVal {
                return al_and(fixnump(xav_i3(ins)), [&]() -> AlVal { return (xav_i3(ins) < int64_t{0}); });
              }
            );
          }
        );
      }
    );
  }())) {
    return xav_a64_gc_clo_match_slots(
      imap,
      n,
      al_fx_add(p, int64_t{1}),
      int64_t{0},
      ncaps,
      flbl,
      xav_i3(al_at(imap, p)),
      im
    );
  } else if ((al_fx_add(p, int64_t{1}) < n) &&
    al_eq(al_head(al_at(imap, p)), al_sym("sub-i")) &&
    al_equal(xav_i1(al_at(imap, p)), int64_t{17}) &&
    al_equal(xav_i2(al_at(imap, p)), int64_t{29}) &&
    al_truthy(fixnump(xav_i3(al_at(imap, p)))) &&
    (xav_i3(al_at(imap, p)) > int64_t{0}) &&
    al_equal(al_at(imap, al_fx_add(p, int64_t{1})), sexp(al_sym("str-x"), int64_t{0}, int64_t{17}, int64_t{0}))) {
    return xav_a64_gc_clo_match_slots(
      imap,
      n,
      al_fx_add(p, int64_t{2}),
      int64_t{0},
      ncaps,
      flbl,
      al_fx_sub(int64_t{0}, xav_i3(al_at(imap, p))),
      im
    );
  } else {
    return std::make_tuple(false, im, p);
  }
}

/// True when non-init `(bl "rt_rem_slot")` at `i` writes to a non-tag-4 slot (preceded within 4 straight-line insts by `add-i 0 _ off` with `(off & 7) != 4`).
// local
[[nodiscard]] bool xav_a64_gc_rem_nonclo_p(std::vector<AlVal> imap, int64_t i, int64_t rem) {
  if ((i < int64_t{0}) || (rem <= int64_t{0})) {
    return false;
  } else {
    const auto ins = al_at(imap, i);
    const auto op = al_head(ins);
    if (al_truthy([&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_equal(xar_case_k, al_sym("lbl")) || al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbnz")) || al_equal(xar_case_k, al_sym("bl")) || al_equal(xar_case_k, al_sym("blr")) || al_equal(xar_case_k, al_sym("br")) || al_equal(xar_case_k, al_sym("ret")) || al_equal(xar_case_k, al_sym("brk"))) {
        return true;
      } else {
        return nullptr;
      }
    }())) {
      return false;
    } else if (al_eq(op, al_sym("add-i")) &&
      al_equal(xav_i1(ins), int64_t{0}) &&
      al_truthy(fixnump(xav_i3(ins)))) {
      return (!((xav_i3(ins) & int64_t{7}) == int64_t{4}));
    } else if (!((xav_a64_gpr_write_mask(ins) & int64_t{1}) == int64_t{0})) {
      return false;
    } else {
      return xav_a64_gc_rem_nonclo_p(imap, al_fx_sub(i, int64_t{1}), al_fx_sub(rem, int64_t{1}));
    }
  }
}

/// Scan `imap[i..n)` of one MIR function for closure allocations, verified `rt_rem_slot` inits, and any potential closure mutation.
// local
[[nodiscard]] std::tuple<bool, XaiStrIntMap, XaiStrSet, AlMap, std::vector<AlVal>> xav_a64_gc_clo_scan_insts(std::vector<AlVal> imap, int64_t i, int64_t n, XaiStrSet known, XaiStrIntMap l2b, bool ok_mut, XaiStrIntMap cands, XaiStrSet bad, AlMap im, AlMap aok, std::vector<AlVal> cl) {
  if ((!ok_mut) || (i >= n)) {
    return std::make_tuple(ok_mut, cands, bad, im, cl);
  } else {
    const auto ins = al_at(imap, i);
    const auto op = al_head(ins);
    if (al_eq(op, al_sym("bl")) && al_equal(xav_i1(ins), "rt_alloc_clo")) {
      const auto [flbl, nc, lidx] = xav_a64_gc_clo_pre(
        imap,
        al_fx_sub(i, int64_t{1}),
        int64_t{5},
        std::nullopt,
        int64_t{0},
        false,
        false
      );
      if (al_is_str(flbl) && al_has(known, flbl) && (nc > int64_t{0}) && (lidx >= int64_t{0})) {
        const auto [mok, im1, pnext] = xav_a64_gc_clo_match_after(imap, n, i, flbl, nc, im);
        const auto prev = al_map_get_or(cands, flbl, int64_t{-1});
        const auto good = al_and(mok, [&]() -> AlVal { return ((prev < int64_t{0}) || (prev == nc)); });
        return xav_a64_gc_clo_scan_insts(
          imap,
          al_if(al_truthy(good), [&]() { return pnext; }, [&]() { return al_fx_add(i, int64_t{1}); }),
          n,
          known,
          l2b,
          ok_mut,
          al_if(al_truthy(good), [&]() { return al_put(cands, flbl, nc); }, [&]() { return cands; }),
          al_if(al_truthy(good), [&]() { return bad; }, [&]() { return al_put(bad, flbl, true); }),
          al_if(al_truthy(good), [&]() { return im1; }, [&]() { return im; }),
          al_if(al_truthy(good), [&]() { return al_put(aok, lidx, true); }, [&]() { return aok; }),
          al_if(al_truthy(good), [&]() { return al_cons(flbl, cl); }, [&]() { return cl; })
        );
      } else {
        return xav_a64_gc_clo_scan_insts(
          imap,
          al_fx_add(i, int64_t{1}),
          n,
          known,
          l2b,
          ok_mut,
          cands,
          al_if(al_is_str(flbl), [&]() { return al_put(bad, flbl, true); }, [&]() { return bad; }),
          im,
          aok,
          cl
        );
      }
    } else if (al_eq(op, al_sym("bl")) && al_equal(xav_i1(ins), "rt_rem_slot") && (!(al_has(im, i)))) {
      return xav_a64_gc_clo_scan_insts(
        imap,
        al_fx_add(i, int64_t{1}),
        n,
        known,
        l2b,
        xav_a64_gc_rem_nonclo_p(imap, al_fx_sub(i, int64_t{1}), int64_t{4}),
        cands,
        bad,
        im,
        aok,
        cl
      );
    } else if (al_eq(op, al_sym("bl")) || al_eq(op, al_sym("b"))) {
      const auto tgt = xav_i1(ins);
      return xav_a64_gc_clo_scan_insts(
        imap,
        al_fx_add(i, int64_t{1}),
        n,
        known,
        l2b,
        ok_mut,
        cands,
        [&]() -> AlVal {
          if (al_is_str(tgt) &&
            al_has(known, tgt) &&
            (al_eq(op, al_sym("bl")) || (!(al_has(l2b, xav_lbl_key(tgt)))))) {
            return al_put(bad, tgt, true);
          } else {
            return bad;
          }
        }(),
        im,
        aok,
        cl
      );
    } else if (al_truthy([&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbnz"))) {
        return true;
      } else {
        return nullptr;
      }
    }())) {
      const auto tgt = al_if((al_eq(op, al_sym("tbz")) || al_eq(op, al_sym("tbnz"))), [&]() { return xav_i3(ins); }, [&]() { return xav_i2(ins); });
      return xav_a64_gc_clo_scan_insts(
        imap,
        al_fx_add(i, int64_t{1}),
        n,
        known,
        l2b,
        ok_mut,
        cands,
        al_if((al_is_str(tgt) && al_has(known, tgt) && (!(al_has(l2b, xav_lbl_key(tgt))))), [&]() { return al_put(bad, tgt, true); }, [&]() { return bad; }),
        im,
        aok,
        cl
      );
    } else if (al_eq(op, al_sym("adr-lbl")) || al_eq(op, al_sym("adr-lbl-add"))) {
      const auto lbl = xav_i2(ins);
      const auto bad1 = al_if(al_truthy(xav_sclo_lbl_p(lbl)), [&]() { return xav_a64_gc_put_strs(xav_sclo_code_lbls(lbl), bad); }, [&]() { return bad; });
      const auto bad2 = [&]() -> AlVal {
        if (al_is_str(lbl) &&
          al_has(known, lbl) &&
          (!(al_has(aok, i))) &&
          (!(al_eq(op, al_sym("adr-lbl")) &&
            al_equal(xav_i1(ins), int64_t{0}) &&
            xav_a64_gc_clo_adr_ahead_p(imap, al_fx_add(i, int64_t{1}), n, int64_t{5})))) {
          return al_put(bad1, lbl, true);
        } else {
          return bad1;
        }
      }();
      return xav_a64_gc_clo_scan_insts(
        imap,
        al_fx_add(i, int64_t{1}),
        n,
        known,
        l2b,
        ok_mut,
        cands,
        bad2,
        im,
        aok,
        cl
      );
    } else {
      const auto [is_st, base, lo, hi] = xav_a64_store_span(ins);
      const auto st_bad = al_and(
        is_st,
        [&]() -> AlVal {
          return al_and(
            al_member(op, sexp(al_sym("stur-x"), al_sym("str-x"), al_sym("stp-off"))),
            [&]() -> AlVal {
              return ((!(base == int64_t{28})) &&
                (!(base == int64_t{29})) &&
                (!(base == int64_t{31})) &&
                (lo >= int64_t{36}) &&
                (((lo & int64_t{7}) == int64_t{4}) ||
                  ((al_fx_sub(hi, lo) > int64_t{8}) &&
                    ((al_fx_add(lo, int64_t{8}) & int64_t{7}) == int64_t{4}))));
            }
          );
        }
      );
      return xav_a64_gc_clo_scan_insts(
        imap,
        al_fx_add(i, int64_t{1}),
        n,
        known,
        l2b,
        (ok_mut && (!al_truthy(st_bad))),
        cands,
        bad,
        im,
        aok,
        cl
      );
    }
  }
}

/// True when `(bl "rt_alloc_clo")` follows `(adr-lbl 0 L)` within `rem` straight-line instructions without overwriting `x0`.
// local
[[nodiscard]] bool xav_a64_gc_clo_adr_ahead_p(std::vector<AlVal> imap, int64_t i, int64_t n, int64_t rem) {
  if ((i >= n) || (rem <= int64_t{0})) {
    return false;
  } else {
    const auto ins = al_at(imap, i);
    const auto op = al_head(ins);
    if (al_eq(op, al_sym("bl")) && al_equal(xav_i1(ins), "rt_alloc_clo")) {
      return true;
    } else if (al_truthy([&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_equal(xar_case_k, al_sym("lbl")) || al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbnz")) || al_equal(xar_case_k, al_sym("bl")) || al_equal(xar_case_k, al_sym("blr")) || al_equal(xar_case_k, al_sym("br")) || al_equal(xar_case_k, al_sym("ret")) || al_equal(xar_case_k, al_sym("brk"))) {
        return true;
      } else {
        return nullptr;
      }
    }())) {
      return false;
    } else if (!((xav_a64_gpr_write_mask(ins) & int64_t{1}) == int64_t{0})) {
      return false;
    } else {
      return xav_a64_gc_clo_adr_ahead_p(
        imap,
        al_fx_add(i, int64_t{1}),
        n,
        al_fx_sub(rem, int64_t{1})
      );
    }
  }
}

/// Scan all MIR functions for eligible immutable closures, returning `(values cf0 init-all clo-by)`.
// local
[[nodiscard]] std::tuple<bool, XaiStrIntMap, XaiStrSet, AlMap, AlMap> xav_a64_gc_clo_scan_all(std::vector<AlVal> fents, AlMap cfgm, XaiStrSet known, bool ok_mut, XaiStrIntMap cands, XaiStrSet bad, AlMap init_all, AlMap clo_by) {
  if ((!ok_mut) || al_list_empty(fents)) {
    return std::make_tuple(ok_mut, cands, bad, init_all, clo_by);
  } else {
    const auto fe = al_head(fents);
    const auto fnm = al_if((al_is_pair(fe) && al_is_str(al_nth(int64_t{0}, fe))), [&]() { return al_nth(int64_t{0}, fe); }, [&]() { return ""; });
    if (al_equal(fnm, "")) {
      return xav_a64_gc_clo_scan_all(
        al_tail(fents),
        cfgm,
        known,
        ok_mut,
        cands,
        bad,
        init_all,
        clo_by
      );
    } else {
      const auto c = al_map_get_or(cfgm, fnm, nullptr);
      const auto imap = al_if(al_is_pair(c), [&]() { return al_nth(int64_t{0}, c); }, [&]() { return al_vec_from_list(al_nth(int64_t{4}, fe)); });
      const auto l2b = [&]() -> AlVal {
        if (al_is_pair(c)) {
          return al_nth(int64_t{3}, c);
        } else {
          return al_nth(int64_t{1}, xav_a64_index_loop(
            al_nth(int64_t{4}, fe),
            int64_t{0},
            int64_t{0},
            int64_t{0},
            nullptr,
            nullptr,
            AlMap{},
            AlMap{}
          ));
        }
      }();
      const auto [om1, c1, b1, im1, cl1] = xav_a64_gc_clo_scan_insts(
        imap,
        int64_t{0},
        al_len(imap),
        known,
        l2b,
        ok_mut,
        cands,
        bad,
        {},
        {},
        {}
      );
      return xav_a64_gc_clo_scan_all(
        al_tail(fents),
        cfgm,
        known,
        al_truthy(om1),
        c1,
        b1,
        al_if((al_len(im1) > int64_t{0}), [&]() { return al_put(init_all, fnm, im1); }, [&]() { return init_all; }),
        al_if(al_is_pair(cl1), [&]() { return al_put(clo_by, fnm, cl1); }, [&]() { return clo_by; })
      );
    }
  }
}

/// Build `(values cf0 init-all clo-by)` over `mir-fns` (fail-closed empty maps if any potential closure mutation exists).
// local
[[nodiscard]] std::tuple<XaiStrIntMap, AlMap, AlMap> xav_a64_gc_clo_scan_mod(std::vector<AlVal> mir_fns, auto lmod, AlMap cfgm, XaiStrSet known) {
  const auto [aexp, awp] = xav_a64_gc_air_entry_sets(mir_fns, lmod, {}, {});
  const auto [ok_mut, cands, bad, init_all, clo_by] = xav_a64_gc_clo_scan_all(mir_fns, cfgm, known, true, {}, {}, {}, {});
  if ((!al_truthy(ok_mut)) || (al_len(cands) == int64_t{0})) {
    return std::make_tuple({}, {}, {});
  } else {
    const auto cf0 = al_map_fold([=](XaiStrIntMap m, std::string k, int64_t nc) -> XaiStrIntMap {
      if (al_has(bad, k) ||
        al_truthy(xav_env_ext_entry_p(k)) ||
        al_equal(k, "main") ||
        al_equal(k, "xfn_main") ||
        al_equal(k, "_start") ||
        al_has(aexp, k) ||
        al_has(awp, k)) {
        return m;
      } else {
        return al_put(m, k, al_fx_sub(xav_bit(nc), int64_t{1}));
      }
    }, AlMap{}, cands);
    return std::make_tuple(cf0, init_all, clo_by);
  }
}

/// One MIR-GFP pass over `fents`, narrowing `ap` (formal params), `rp` (return bits), and `cf` (closure capture slots).
// local
[[nodiscard]] std::tuple<AlMap, XaiStrIntMap, XaiStrIntMap, XaiStrSet, XaiStrIntMap> xav_a64_gc_mir_gfp_pass(std::vector<AlVal> fents, AlMap cfgm, AlMap edges, XaiStrSet known, XaiStrSet noret, XaiStrSet sn, XaiStrSet ln, XaiStrIntMap lf, AlMap init_all, AlMap clo_by, AlMap ap, XaiStrIntMap rp, XaiStrIntMap cf, AlMap nap, XaiStrIntMap nrp, XaiStrIntMap ncf, XaiStrSet seen, XaiStrIntMap cseen) {
  if (al_list_empty(fents)) {
    return std::make_tuple(nap, nrp, ncf, seen, cseen);
  } else {
    const auto fe = al_head(fents);
    const auto fnm = al_if((al_is_pair(fe) && al_is_str(al_nth(int64_t{0}, fe))), [&]() { return al_nth(int64_t{0}, fe); }, [&]() { return ""; });
    const auto old_rp = al_map_get_or(rp, fnm, int64_t{0});
    const auto tgts = al_map_get_or(edges, fnm, nullptr);
    const auto cl_tgts = al_map_get_or(clo_by, fnm, nullptr);
    const auto need = ((old_rp > int64_t{0}) ||
      al_has(ap, fnm) ||
      al_has(cf, fnm) ||
      xav_a64_gc_calls_ap_p(tgts, ap) ||
      xav_a64_gc_any_in_im_p(cl_tgts, cf));
    if (al_equal(fnm, "") || (!al_truthy(need))) {
      return xav_a64_gc_mir_gfp_pass(
        al_tail(fents),
        cfgm,
        edges,
        known,
        noret,
        sn,
        ln,
        lf,
        init_all,
        clo_by,
        ap,
        rp,
        cf,
        nap,
        nrp,
        ncf,
        seen,
        cseen
      );
    } else {
      const auto [ok, rm, eg, ee, cs, co] = xav_a64_gc_mir_scan_fn(
        fe,
        al_map_get_or(cfgm, fnm, nullptr),
        known,
        noret,
        sn,
        ln,
        lf,
        rp,
        ap,
        cf,
        al_narrow<AlMap>(al_map_get_or(init_all, fnm, AlMap{}))
      );
      if (!al_truthy(ok)) {
        return xav_a64_gc_mir_gfp_pass(
          al_tail(fents),
          cfgm,
          edges,
          known,
          noret,
          sn,
          ln,
          lf,
          init_all,
          clo_by,
          ap,
          rp,
          cf,
          xav_a64_gc_drop_ap_tgts(
            tgts,
            al_if(al_has(nap, fnm), [&]() { return al_del(nap, fnm); }, [&]() { return nap; })
          ),
          nrp,
          xav_a64_gc_drop_cf(
            cl_tgts,
            al_if(al_has(ncf, fnm), [&]() { return al_del(ncf, fnm); }, [&]() { return ncf; })
          ),
          seen,
          cseen
        );
      } else {
        const auto nm = (old_rp & rm);
        const auto nrp1 = al_if((nm > int64_t{0}), [&]() { return al_put(nrp, fnm, nm); }, [&]() { return nrp; });
        const auto nap0 = [&]() -> AlVal {
          if (al_has(nap, fnm)) {
            const auto cur = al_get(nap, fnm);
            const auto ng = (al_head(cur) & eg);
            const auto ne = (al_tail(cur) & ee);
            if ((ng == int64_t{0}) && (ne == int64_t{0})) {
              return al_del(nap, fnm);
            } else {
              return al_put(nap, fnm, al_cons(ng, ne));
            }
          } else {
            return nap;
          }
        }();
        const auto [nap1, seen1] = xav_a64_gc_apply_cs(cs, nap0, seen);
        const auto [ncf1, cseen1] = xav_a64_gc_apply_co(co, ncf, cseen);
        return xav_a64_gc_mir_gfp_pass(
          al_tail(fents),
          cfgm,
          edges,
          known,
          noret,
          sn,
          ln,
          lf,
          init_all,
          clo_by,
          ap,
          rp,
          cf,
          nap1,
          nrp1,
          ncf1,
          seen1,
          cseen1
        );
      }
    }
  }
}

/// True when two `(gpr . ex)` `ap` maps are identical (zero `map-keys` sort).
// local
[[nodiscard]] bool xav_a64_gc_ap_eq_p(AlMap a, AlMap b) {
  return ((al_len(a) == al_len(b)) &&
    al_truthy(al_map_fold([=](bool ok, std::string k, auto va) -> bool {
      return (ok &&
        al_has(b, k) &&
        al_truthy([&]() -> AlVal {
          const auto vb = al_get(b, k);
          return ((al_head(va) == al_head(vb)) && (al_tail(va) == al_tail(vb)));
        }()));
    }, true, a)));
}

/// True when two `xai-str-int-map` return-mask maps are identical (zero `map-keys` sort).
// local
[[nodiscard]] bool xav_a64_gc_rp_eq_p(XaiStrIntMap a, XaiStrIntMap b) {
  return ((al_len(a) == al_len(b)) &&
    al_truthy(al_map_fold([=](bool ok, std::string k, int64_t va) -> bool {
      return (ok && al_has(b, k) && (va == al_get(b, k)));
    }, true, a)));
}

/// Push `k` onto worklist `wl` when not already queued in `inq`.
// local
[[nodiscard]] std::tuple<std::vector<AlVal>, XaiStrSet> xav_a64_gc_wl_push1(std::string k, std::vector<AlVal> wl, XaiStrSet inq) {
  if (al_equal(k, "") || al_has(inq, k)) {
    return std::make_tuple(wl, inq);
  } else {
    return std::make_tuple(al_cons(k, wl), al_put(inq, k, true));
  }
}

/// Push every name in `xs` onto worklist `wl` when not already queued in `inq`.
// local
[[nodiscard]] std::tuple<std::vector<AlVal>, XaiStrSet> xav_a64_gc_wl_push(std::vector<AlVal> xs, std::vector<AlVal> wl, XaiStrSet inq) {
  if (al_list_empty(xs)) {
    return std::make_tuple(wl, inq);
  } else {
    const auto [w1, q1] = xav_a64_gc_wl_push1(al_head(xs), wl, inq);
    return xav_a64_gc_wl_push(al_tail(xs), w1, q1);
  }
}

/// Narrow `ap` by call-site list `cs`, enqueuing every callee whose `(gpr . ex)` mask shrank.
// local
[[nodiscard]] std::tuple<AlMap, std::vector<AlVal>, XaiStrSet> xav_a64_gc_apply_cs_wl(std::vector<AlVal> cs, AlMap ap, std::vector<AlVal> wl, XaiStrSet inq) {
  if (al_list_empty(cs)) {
    return std::make_tuple(ap, wl, inq);
  } else {
    const auto e = al_head(cs);
    const auto tgt = al_head(e);
    const auto cg = al_head(al_tail(e));
    const auto ce = al_tail(al_tail(e));
    if (!(al_has(ap, tgt))) {
      return xav_a64_gc_apply_cs_wl(al_tail(cs), ap, wl, inq);
    } else {
      const auto cur = al_get(ap, tgt);
      const auto ng = (al_head(cur) & cg);
      const auto ne = (al_tail(cur) & ce);
      if ((ng == al_head(cur)) && (ne == al_tail(cur))) {
        return xav_a64_gc_apply_cs_wl(al_tail(cs), ap, wl, inq);
      } else {
        const auto ap1 = al_if(((ng == int64_t{0}) && (ne == int64_t{0})), [&]() { return al_del(ap, tgt); }, [&]() { return al_put(ap, tgt, al_cons(ng, ne)); });
        const auto [w1, q1] = xav_a64_gc_wl_push1(tgt, wl, inq);
        return xav_a64_gc_apply_cs_wl(al_tail(cs), ap1, w1, q1);
      }
    }
  }
}

/// Narrow `cf` by closure-init `(L . (k . pfix-p))` list `co`, enqueuing every closure whose capture mask shrank.
// local
[[nodiscard]] std::tuple<XaiStrIntMap, std::vector<AlVal>, XaiStrSet> xav_a64_gc_apply_co_wl(std::vector<AlVal> co, XaiStrIntMap cf, std::vector<AlVal> wl, XaiStrSet inq) {
  if (al_list_empty(co)) {
    return std::make_tuple(cf, wl, inq);
  } else {
    const auto e = al_head(co);
    const auto tgt = al_head(e);
    const auto k = al_head(al_tail(e));
    const auto pf = al_tail(al_tail(e));
    if (al_truthy(pf) || (!(al_has(cf, tgt)))) {
      return xav_a64_gc_apply_co_wl(al_tail(co), cf, wl, inq);
    } else {
      const auto cur = al_get(cf, tgt);
      const auto nv = (cur & (xav_bit(k) ^ int64_t{-1}));
      if (nv == cur) {
        return xav_a64_gc_apply_co_wl(al_tail(co), cf, wl, inq);
      } else {
        const auto cf1 = al_if((nv == int64_t{0}), [&]() { return al_del(cf, tgt); }, [&]() { return al_put(cf, tgt, nv); });
        const auto [w1, q1] = xav_a64_gc_wl_push1(tgt, wl, inq);
        return xav_a64_gc_apply_co_wl(al_tail(co), cf1, w1, q1);
      }
    }
  }
}

/// Fail-closed drop of `tgts` from `ap`, enqueuing every target that was actually removed.
// local
[[nodiscard]] std::tuple<AlMap, std::vector<AlVal>, XaiStrSet> xav_a64_gc_drop_ap_wl(std::vector<AlVal> tgts, AlMap ap, std::vector<AlVal> wl, XaiStrSet inq) {
  if (al_list_empty(tgts)) {
    return std::make_tuple(ap, wl, inq);
  } else {
    const auto t1 = al_head(tgts);
    if (!(al_has(ap, t1))) {
      return xav_a64_gc_drop_ap_wl(al_tail(tgts), ap, wl, inq);
    } else {
      const auto [w1, q1] = xav_a64_gc_wl_push1(t1, wl, inq);
      return xav_a64_gc_drop_ap_wl(al_tail(tgts), al_del(ap, t1), w1, q1);
    }
  }
}

/// Fail-closed drop of `tgts` from `cf`, enqueuing every closure that was actually removed.
// local
[[nodiscard]] std::tuple<XaiStrIntMap, std::vector<AlVal>, XaiStrSet> xav_a64_gc_drop_cf_wl(std::vector<AlVal> tgts, XaiStrIntMap cf, std::vector<AlVal> wl, XaiStrSet inq) {
  if (al_list_empty(tgts)) {
    return std::make_tuple(cf, wl, inq);
  } else {
    const auto t1 = al_head(tgts);
    if (!(al_has(cf, t1))) {
      return xav_a64_gc_drop_cf_wl(al_tail(tgts), cf, wl, inq);
    } else {
      const auto [w1, q1] = xav_a64_gc_wl_push1(t1, wl, inq);
      return xav_a64_gc_drop_cf_wl(al_tail(tgts), al_del(cf, t1), w1, q1);
    }
  }
}

/// Seed worklist `(wl . inq)` with functions affected by round-0 shrinkage in `(ap, rp, cf)` via `rev` caller edges.
// local
[[nodiscard]] std::tuple<std::vector<AlVal>, XaiStrSet> xav_a64_gc_diff_wl(AlMap ap, AlMap nap, XaiStrIntMap rp, XaiStrIntMap nrp, XaiStrIntMap cf, XaiStrIntMap ncf, AlMap rev) {
  const auto p1 = al_map_fold([=](AlPair st, std::string k, auto va) -> AlPair {
    const auto vb = al_map_get_or(nap, k, nullptr);
    if (al_is_pair(vb) && (al_head(va) == al_head(vb)) && (al_tail(va) == al_tail(vb))) {
      return st;
    } else if (al_has(al_tail(st), k)) {
      return st;
    } else {
      return al_cons(al_cons(k, al_head(st)), al_put(al_tail(st), k, true));
    }
  }, al_cons(nullptr, AlMap{}), ap);
  const auto p2 = al_map_fold([=](AlPair st, std::string k, int64_t va) -> AlPair {
    if (al_has(ncf, k) && (va == al_get(ncf, k))) {
      return st;
    } else if (al_has(al_tail(st), k)) {
      return st;
    } else {
      return al_cons(al_cons(k, al_head(st)), al_put(al_tail(st), k, true));
    }
  }, p1, cf);
  const auto p3 = al_map_fold([=](AlPair st, std::string k, int64_t va) -> AlPair {
    if (al_has(nrp, k) && (va == al_get(nrp, k))) {
      return st;
    } else {
      return xav_list_fold(
        [=](AlPair s, std::string c) -> AlPair {
          if (al_has(al_tail(s), c)) {
            return s;
          } else {
            return al_cons(al_cons(c, al_head(s)), al_put(al_tail(s), c, true));
          }
        },
        st,
        al_map_get_or(rev, k, nullptr)
      );
    }
  }, p2, rp);
  return std::make_tuple(al_head(p3), al_tail(p3));
}

/// Worklist-driven MIR-verified GFP loop over `(ap, rp, cf)` using reverse call edges `rev` and incremental `lf` updates.
// local
[[nodiscard]] std::tuple<AlMap, XaiStrIntMap, XaiStrIntMap> xav_a64_gc_mir_gfp_wl(std::vector<AlVal> wl, XaiStrSet inq, AlMap fmap, AlMap cfgm, AlMap edges, AlMap rev, XaiStrSet known, XaiStrSet noret, XaiStrSet sn, XaiStrSet ln, XaiStrIntMap fvx, XaiStrIntMap lf, AlMap init_all, AlMap clo_by, AlMap ap, XaiStrIntMap rp, XaiStrIntMap cf, int64_t rem) {
  if (al_list_empty(wl) ||
    ((al_len(ap) == int64_t{0}) && (al_len(rp) == int64_t{0}) && (al_len(cf) == int64_t{0}))) {
    return std::make_tuple(ap, rp, cf);
  } else if (rem <= int64_t{0}) {
    return std::make_tuple({}, {}, {});
  } else {
    const auto fnm = al_head(wl);
    const auto wl0 = al_tail(wl);
    const auto inq0 = al_del(inq, fnm);
    const auto fe = al_map_get_or(fmap, fnm, nullptr);
    const auto old_rp = al_map_get_or(rp, fnm, int64_t{0});
    const auto tgts = al_map_get_or(edges, fnm, nullptr);
    const auto cl_tgts = al_map_get_or(clo_by, fnm, nullptr);
    const auto need = al_and(
      al_is_pair(fe),
      [&]() -> AlVal {
        return ((old_rp > int64_t{0}) ||
          al_has(ap, fnm) ||
          al_has(cf, fnm) ||
          xav_a64_gc_calls_ap_p(tgts, ap) ||
          xav_a64_gc_any_in_im_p(cl_tgts, cf));
      }
    );
    if (!al_truthy(need)) {
      return xav_a64_gc_mir_gfp_wl(
        wl0,
        inq0,
        fmap,
        cfgm,
        edges,
        rev,
        known,
        noret,
        sn,
        ln,
        fvx,
        lf,
        init_all,
        clo_by,
        ap,
        rp,
        cf,
        rem
      );
    } else {
      const auto [ok, rm, eg, ee, cs, co] = xav_a64_gc_mir_scan_fn(
        fe,
        al_map_get_or(cfgm, fnm, nullptr),
        known,
        noret,
        sn,
        ln,
        lf,
        rp,
        ap,
        cf,
        al_narrow<AlMap>(al_map_get_or(init_all, fnm, AlMap{}))
      );
      if (!al_truthy(ok)) {
        const auto rp1 = al_if((old_rp > int64_t{0}), [&]() { return al_del(rp, fnm); }, [&]() { return rp; });
        const auto lf1 = [&]() -> AlVal {
          if (old_rp > int64_t{0}) {
            const auto fv = al_map_get_or(fvx, fnm, int64_t{0});
            if (fv == int64_t{0}) {
              return al_del(lf, fnm);
            } else {
              return al_put(lf, fnm, fv);
            }
          } else {
            return lf;
          }
        }();
        const auto [ap1, w1, q1] = xav_a64_gc_drop_ap_wl(al_cons(fnm, tgts), ap, wl0, inq0);
        const auto [cf1, w2, q2] = xav_a64_gc_drop_cf_wl(al_cons(fnm, cl_tgts), cf, w1, q1);
        const auto [w3, q3] = [&]() -> std::tuple<AlVal, AlVal> {
          if (old_rp > int64_t{0}) {
            return xav_a64_gc_wl_push(
              al_narrow<std::vector<AlVal>>(al_map_get_or(rev, fnm, nullptr)),
              w2,
              q2
            );
          } else {
            return std::make_tuple(w2, q2);
          }
        }();
        return xav_a64_gc_mir_gfp_wl(
          w3,
          q3,
          fmap,
          cfgm,
          edges,
          rev,
          known,
          noret,
          sn,
          ln,
          fvx,
          lf1,
          init_all,
          clo_by,
          ap1,
          rp1,
          cf1,
          al_fx_sub(rem, int64_t{1})
        );
      } else {
        const auto nm = (old_rp & rm);
        const auto rp_chg = (!(nm == old_rp));
        const auto rp1 = [&]() -> AlVal {
          if (!al_truthy(rp_chg)) {
            return rp;
          } else if (nm > int64_t{0}) {
            return al_put(rp, fnm, nm);
          } else {
            return al_del(rp, fnm);
          }
        }();
        const auto lf1 = [&]() -> AlVal {
          if (!al_truthy(rp_chg)) {
            return lf;
          } else {
            const auto nlv = (al_map_get_or(fvx, fnm, int64_t{0}) | (nm & int64_t{521983}));
            if (nlv == int64_t{0}) {
              return al_del(lf, fnm);
            } else {
              return al_put(lf, fnm, nlv);
            }
          }
        }();
        const auto ap_e = al_map_get_or(ap, fnm, nullptr);
        const auto ap_chg = (al_is_pair(ap_e) &&
          ((!((al_head(ap_e) & eg) == al_head(ap_e))) || (!((al_tail(ap_e) & ee) == al_tail(ap_e)))));
        const auto ap0 = [&]() -> AlVal {
          if (!al_truthy(ap_chg)) {
            return ap;
          } else {
            const auto ng = (al_head(ap_e) & eg);
            const auto ne = (al_tail(ap_e) & ee);
            if ((ng == int64_t{0}) && (ne == int64_t{0})) {
              return al_del(ap, fnm);
            } else {
              return al_put(ap, fnm, al_cons(ng, ne));
            }
          }
        }();
        const auto [w1, q1] = [&]() -> std::tuple<AlVal, AlVal> {
          if (al_truthy(rp_chg)) {
            return xav_a64_gc_wl_push(
              al_narrow<std::vector<AlVal>>(al_map_get_or(rev, fnm, nullptr)),
              wl0,
              inq0
            );
          } else {
            return std::make_tuple(wl0, inq0);
          }
        }();
        const auto [w2, q2] = [&]() -> std::tuple<AlVal, AlVal> {
          if (al_truthy(ap_chg)) {
            return xav_a64_gc_wl_push1(fnm, w1, q1);
          } else {
            return std::make_tuple(w1, q1);
          }
        }();
        const auto [ap1, w3, q3] = xav_a64_gc_apply_cs_wl(cs, ap0, w2, q2);
        const auto [cf1, w4, q4] = xav_a64_gc_apply_co_wl(co, cf, w3, q3);
        return xav_a64_gc_mir_gfp_wl(
          w4,
          q4,
          fmap,
          cfgm,
          edges,
          rev,
          known,
          noret,
          sn,
          ln,
          fvx,
          lf1,
          init_all,
          clo_by,
          ap1,
          rp1,
          cf1,
          al_fx_sub(rem, int64_t{1})
        );
      }
    }
  }
}

/// Run round 0 over `mir-fns` (pruning `seen`/`dead0`/`cseen`), then iterate the worklist GFP over `(ap, rp, cf)`.
// local
[[nodiscard]] std::tuple<AlMap, XaiStrIntMap, XaiStrIntMap> xav_a64_gc_mir_gfp_loop(std::vector<AlVal> mir_fns, AlMap cfgm, AlMap edges, AlMap rev, XaiStrSet known, XaiStrSet noret, XaiStrSet sn, XaiStrSet ln, XaiStrIntMap fvx, XaiStrSet dead0, AlMap init_all, AlMap clo_by, AlMap ap, XaiStrIntMap rp, XaiStrIntMap cf, int64_t rem) {
  if ((al_len(ap) == int64_t{0}) && (al_len(rp) == int64_t{0}) && (al_len(cf) == int64_t{0})) {
    return std::make_tuple(ap, rp, cf);
  } else if (rem <= int64_t{0}) {
    return std::make_tuple({}, {}, {});
  } else {
    const auto lf0 = xav_a64_gc_combine_lf(rp, fvx);
    const auto [nap0, nrp0, ncf0, seen, cseen] = xav_a64_gc_mir_gfp_pass(
      mir_fns,
      cfgm,
      edges,
      known,
      noret,
      sn,
      ln,
      lf0,
      init_all,
      clo_by,
      ap,
      rp,
      cf,
      ap,
      {},
      cf,
      {},
      {}
    );
    const auto nap = al_map_fold([=](AlMap m, std::string k, auto v) -> AlMap {
      if (al_has(seen, k) || al_has(dead0, k)) {
        return al_put(m, k, v);
      } else {
        return m;
      }
    }, AlMap{}, nap0);
    const auto nrp = al_map_fold([=](XaiStrIntMap m, std::string k, int64_t v) -> XaiStrIntMap {
      if (al_has(dead0, k)) {
        return m;
      } else {
        return al_put(m, k, v);
      }
    }, AlMap{}, nrp0);
    const auto ncf = al_map_fold([=](XaiStrIntMap m, std::string k, int64_t v) -> XaiStrIntMap {
      const auto nv = (v & al_map_get_or(cseen, k, int64_t{0}));
      if (nv == int64_t{0}) {
        return m;
      } else {
        return al_put(m, k, nv);
      }
    }, AlMap{}, ncf0);
    const auto same = (xav_a64_gc_ap_eq_p(ap, nap) && xav_a64_gc_rp_eq_p(rp, nrp) && xav_a64_gc_rp_eq_p(cf, ncf));
    if (al_truthy(same)) {
      return std::make_tuple(nap, nrp, ncf);
    } else {
      const auto fmap = xav_list_fold(
        [=](AlMap m, std::vector<AlVal> fe) -> AlMap {
          if (al_is_pair(fe) && al_is_str(al_nth(int64_t{0}, fe))) {
            return al_put(m, al_nth(int64_t{0}, fe), fe);
          } else {
            return m;
          }
        },
        AlMap{},
        mir_fns
      );
      const auto lf1 = xav_a64_gc_combine_lf(nrp, fvx);
      const auto [wl, inq] = xav_a64_gc_diff_wl(ap, nap, rp, nrp, cf, ncf, rev);
      return xav_a64_gc_mir_gfp_wl(
        wl,
        inq,
        fmap,
        cfgm,
        edges,
        rev,
        known,
        noret,
        sn,
        ln,
        fvx,
        lf1,
        init_all,
        clo_by,
        nap,
        nrp,
        ncf,
        al_fx_mul(rem, al_fx_add(al_len(fmap), int64_t{1}))
      );
    }
  }
}

/// Build reverse call graph `callee -> list of callers` from `edges` (`caller -> list of callees`) via `map-fold`.
// local
[[nodiscard]] AlMap xav_a64_gc_rev_edges(AlMap edges) {
  return al_map_fold([=](AlMap acc, std::string c, std::vector<AlVal> ts) -> AlMap {
    return xav_list_fold(
      [=](AlMap m, std::string t1) -> AlMap {
        return al_put(m, t1, al_cons(c, al_map_get_or(m, t1, nullptr)));
      },
      acc,
      ts
    );
  }, AlMap{}, edges);
}

/// Seed initial optimistic `ap` map (`fn -> (gpr . ex)`) for direct-call-only functions: `dead0` gets only declared AIR
/// `(fix)` params; called non-root functions feeding `(fix)`-param callees also get full optimistic `(255 . 52-bit)`
/// masks narrowed purely by caller MIR call sites and entry back-edges.
// local
[[nodiscard]] AlMap xav_a64_gc_seed_ap(std::vector<AlVal> fents, auto lmod, XaiStrSet roots, XaiStrSet dead0, AlMap rev, AlMap acc) {
  const auto a0 = xav_list_fold(
    [=](AlMap m, std::vector<AlVal> fe) -> AlMap {
      const auto fnm = al_if((al_is_pair(fe) && al_is_str(al_nth(int64_t{0}, fe))), [&]() { return al_nth(int64_t{0}, fe); }, [&]() { return ""; });
      if (al_equal(fnm, "") || al_has(roots, fnm)) {
        return m;
      } else {
        const auto [gm, em] = xav_a64_gc_entry_pfix(fe, lmod);
        if ((gm > int64_t{0}) || (em > int64_t{0})) {
          return al_put(m, fnm, al_cons(gm, em));
        } else {
          return m;
        }
      }
    },
    acc,
    fents
  );
  const auto need = xav_a64_gc_dco_bfs(
    al_map_fold([=](std::vector<AlVal> ks, std::string k, [[maybe_unused]] auto _v) -> std::vector<AlVal> {
      return al_cons(k, ks);
    }, nullptr, a0),
    rev,
    {}
  );
  return al_map_fold([=](AlMap m, std::string k, [[maybe_unused]] auto _v) -> AlMap {
    if (al_has(roots, k) || al_has(dead0, k)) {
      return m;
    } else {
      return al_put(m, k, al_cons(int64_t{255}, int64_t{4503599627370495LL}));
    }
  }, a0, need);
}

/// Compute MIR-verified inter-procedural `(values apfix rpfix clofix)` over `mir-fns`: formal `(fix)` parameters are
/// proven at every caller's MIR call site (and entry back-edges), fixnum return bits are proven at every `ret` and
/// tail-call of the callee's own MIR, and closure capture slots are proven at every `rt_alloc_clo` init site.
[[nodiscard]] std::tuple<AlMap, XaiStrIntMap, XaiStrIntMap> xav_a64_gc_mir_fix_mod(std::vector<AlVal> mir_fns, auto lmod, AlMap cfgm, XaiStrSet sn) {
  if (al_list_empty(mir_fns) || (!al_is_pair(lmod))) {
    return std::make_tuple({}, {}, {});
  } else {
    const auto known = xav_a64_gc_known_set(mir_fns, AlMap{});
    const auto noret = xav_a64_gc_noret_set(mir_fns, cfgm, {}, int64_t{4});
    const auto ln = xav_a64_gc_local_nogc(mir_fns, cfgm, sn);
    const auto fvx0 = xav_a64_gc_add_fixvecs(mir_fns, lmod, AlMap{});
    const auto fvx = al_map_fold([=](XaiStrIntMap m, std::string k, [[maybe_unused]] auto _v) -> XaiStrIntMap {
      return al_put(m, k, (al_map_get_or(m, k, int64_t{0}) | int64_t{2048}));
    }, fvx0, noret);
    const auto rp0 = xav_a64_gc_seed_fixret(mir_fns, lmod);
    const auto [roots, edges, dead0] = xav_a64_gc_dco_roots(mir_fns, lmod, cfgm, known);
    const auto [cf0, init_all, clo_by] = xav_a64_gc_clo_scan_mod(mir_fns, lmod, cfgm, known);
    const auto rev = xav_a64_gc_rev_edges(edges);
    const auto ap0 = xav_a64_gc_seed_ap(mir_fns, lmod, roots, dead0, rev, {});
    const auto budget = al_fx_add(al_fx_mul(al_len(ap0), int64_t{16}), al_fx_add(al_fx_mul(al_len(rp0), int64_t{8}), al_fx_add(al_fx_mul(al_len(cf0), int64_t{16}), int64_t{8})));
    const auto [ap1, rp1, cf1] = xav_a64_gc_mir_gfp_loop(
      mir_fns,
      cfgm,
      edges,
      rev,
      known,
      noret,
      sn,
      ln,
      fvx,
      dead0,
      init_all,
      clo_by,
      ap0,
      rp0,
      cf0,
      budget
    );
    const auto rp2 = al_map_fold([=](XaiStrIntMap m, std::string k, [[maybe_unused]] auto _v) -> XaiStrIntMap {
      return al_put(m, k, (al_map_get_or(m, k, int64_t{0}) | int64_t{2048}));
    }, rp1, noret);
    return std::make_tuple(ap1, rp2, cf1);
  }
}

/// Fixnum-proven register bitmask for `cmp-i`/`cmn-i` against a tag-0 immediate or `cmp-r` against a proven fixnum GPR, or 0.
[[nodiscard]] int64_t xav_a64_gc_cmp_fxm(AlSym op, std::vector<AlVal> ins, int64_t pf) {
  const auto a = xav_i1(ins);
  const auto b = xav_i2(ins);
  if (!(al_truthy(fixnump(a)) && al_truthy(fixnump(b)))) {
    return int64_t{0};
  } else if ((al_eq(op, al_sym("cmp-i")) || al_eq(op, al_sym("cmn-i"))) &&
    (a >= int64_t{0}) &&
    (a < int64_t{26}) &&
    ((b & int64_t{7}) == int64_t{0})) {
    return xav_bit(a);
  } else if (al_eq(op, al_sym("cmp-r"))) {
    const auto pa = xav_a64_gc_reg_pfix_p(a, pf);
    const auto pb = xav_a64_gc_reg_pfix_p(b, pf);
    if (al_truthy(pa) && (!al_truthy(pb)) && (b >= int64_t{0}) && (b < int64_t{26})) {
      return xav_bit(b);
    } else if (al_truthy(pb) && (!al_truthy(pa)) && (a >= int64_t{0}) && (a < int64_t{26})) {
      return xav_bit(a);
    } else {
      return int64_t{0};
    }
  } else {
    return int64_t{0};
  }
}

/// Propagate conditional tag-proof entries (`om[700..780]`) across `(csel rd r1 r2 cc)` when both arms are `pfix` under `om0[k]`.
[[nodiscard]] XaiIntIntMap xav_a64_gc_csel_om(XaiIntIntMap om0, XaiIntIntMap om1, int64_t rd, int64_t r1, int64_t r2, int64_t pfix) {
  if ((al_len(om0) == int64_t{0}) || (rd < int64_t{0}) || (rd >= int64_t{31})) {
    return om1;
  } else {
    return al_map_fold([=](XaiIntIntMap acc, int64_t k, int64_t m) -> XaiIntIntMap {
      if (((k >= int64_t{700}) && (k < int64_t{731})) || ((k >= int64_t{750}) && (k < int64_t{781}))) {
        const auto rtag = al_if((k >= int64_t{750}), [&]() { return al_fx_sub(k, int64_t{750}); }, [&]() { return al_fx_sub(k, int64_t{700}); });
        const auto ok1 = ((r1 == int64_t{31}) ||
          ((r1 >= int64_t{0}) && (r1 < int64_t{31}) && (!(((pfix | m) & xav_bit(r1)) == int64_t{0}))));
        const auto ok2 = ((r2 == int64_t{31}) ||
          ((r2 >= int64_t{0}) && (r2 < int64_t{31}) && (!(((pfix | m) & xav_bit(r2)) == int64_t{0}))));
        if ((!(rtag == rd)) && al_truthy(ok1) && al_truthy(ok2)) {
          return al_put(acc, k, (al_map_get_or(acc, k, int64_t{0}) | xav_bit(rd)));
        } else {
          return acc;
        }
      } else {
        return acc;
      }
    }, om1, om0);
  }
}

/// Mark result GPR lanes `r..7` whose bit is set in `mask` as `'tag0` after a MIR-verified fixnum-returning call.
[[nodiscard]] std::vector<AlVal> xav_a64_csp_mark_tag0_lanes(std::vector<AlVal> st, int64_t r, int64_t mask) {
  if (r >= int64_t{8}) {
    return st;
  } else if (!((mask & xav_bit(r)) == int64_t{0})) {
    return xav_a64_csp_mark_tag0_lanes(
      al_put(st, r, al_sym("tag0")),
      al_fx_add(r, int64_t{1}),
      mask
    );
  } else {
    return xav_a64_csp_mark_tag0_lanes(st, al_fx_add(r, int64_t{1}), mask);
  }
}

/// Step `(csel rd r1 r2 cc)` in A-CSP: returns `'tag0` when both arms are `tag0` (or guarded by active NZCV `tmap[200]`),
/// returns `'fxk` (GC-safe non-heap, NOT `'tag0`) for canonical MV-receive cascade `tmap[201]/tmap[203]` with `7`/`15`
/// fallback, else records both operand tokens (depth 1).
[[nodiscard]] std::vector<AlVal> xav_a64_csp_step_csel(std::vector<AlVal> st, std::vector<AlVal> ins, int64_t d, std::vector<AlVal> cx) {
  const auto r1 = xav_i2(ins);
  const auto r2 = xav_i3(ins);
  const auto cc = xav_i4(ins);
  const auto a = xav_a64_csp_gtok(st, r1, nullptr);
  const auto b = xav_a64_csp_gtok(st, r2, nullptr);
  const auto tm = al_at(st, int64_t{67});
  const auto fxm = al_map_get_or(tm, int64_t{200}, int64_t{0});
  const auto mv_base = al_and(
    al_equal(cc, "gt"),
    [&]() -> AlVal {
      return al_and(
        fixnump(d),
        [&]() -> AlVal {
          return al_and(
            (d >= int64_t{1}),
            [&]() -> AlVal {
              return al_and(
                (d <= int64_t{7}),
                [&]() -> AlVal {
                  return al_and(
                    al_equal(r1, d),
                    [&]() -> AlVal {
                      return al_and(
                        (al_map_get_or(tm, int64_t{203}, int64_t{-1}) == d),
                        [&]() -> AlVal {
                          return al_and(
                            (!((al_map_get_or(tm, int64_t{201}, int64_t{0}) & xav_bit(d)) == int64_t{0})),
                            [&]() -> AlVal {
                              return xav_a64_csp_tag0_p(a, al_at_c<6>(cx));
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
  const auto mv_t0 = al_and(mv_base, [&]() -> AlVal { return xav_a64_csp_tag0_p(b, al_at_c<6>(cx)); });
  const auto mv_fxk = al_and(
    mv_base,
    [&]() -> AlVal {
      return (al_is_pair(b) &&
        al_eq(al_head(b), al_sym("k")) &&
        ((al_tail(b) == int64_t{7}) || (al_tail(b) == int64_t{15})));
    }
  );
  const auto a_t0 = al_or(
    xav_a64_csp_tag0_p(a, al_at_c<6>(cx)),
    [&]() -> AlVal {
      return al_and(
        (al_equal(cc, "eq") || al_equal(cc, "e")),
        [&]() -> AlVal {
          return al_and(
            fixnump(r1),
            [&]() -> AlVal {
              return ((r1 >= int64_t{0}) && (r1 < int64_t{31}) && (!((fxm & xav_bit(r1)) == int64_t{0})));
            }
          );
        }
      );
    }
  );
  const auto b_t0 = al_or(
    xav_a64_csp_tag0_p(b, al_at_c<6>(cx)),
    [&]() -> AlVal {
      return al_and(
        al_equal(cc, "ne"),
        [&]() -> AlVal {
          return al_and(
            fixnump(r2),
            [&]() -> AlVal {
              return ((r2 >= int64_t{0}) && (r2 < int64_t{31}) && (!((fxm & xav_bit(r2)) == int64_t{0})));
            }
          );
        }
      );
    }
  );
  const auto tok = [&]() -> AlVal {
    if (al_truthy(mv_t0) || (al_truthy(a_t0) && al_truthy(b_t0))) {
      return al_sym("tag0");
    } else if (al_truthy(mv_fxk)) {
      return al_sym("fxk");
    } else {
      return xav_a64_csp_csel_tok(a, b, al_at_c<6>(cx));
    }
  }();
  return xav_a64_csp_gset(st, d, tok);
}

/// Initial entry `tmap`: assigns each GPR `r` (`0..30`) its own entry copy-ID `300+r -> r` (pure MIR, zero SSA names).
[[nodiscard]] AlMap xav_a64_csp_tmap_entry(int64_t r, AlMap m) {
  if (r >= int64_t{31}) {
    return m;
  } else {
    return xav_a64_csp_tmap_entry(
      al_fx_add(r, int64_t{1}),
      al_put(m, al_fx_add(int64_t{300}, r), r)
    );
  }
}

/// Exact equivalence-class intersection of two pure-MIR `tmap` maps: `100..200` GPR masks intersect bitwise; copy-ID
/// keys (`< 0`, `0..30`, `300..330`) present in both maps stay linked iff `(ta[k1], tb[k1]) == (ta[k2], tb[k2])`,
/// using deterministic canonical ID `200000000 + min_k + 1000000` when `v1 != v2` and that ID is not already kept
/// unchanged by any copy-ID key (preventing cross-join copy-ID collision).
[[nodiscard]] AlMap xav_a64_csp_tmap_join(AlMap ta, AlMap tb) {
  if (al_eq(ta, tb)) {
    return ta;
  } else if ((al_len(ta) == int64_t{0}) || (al_len(tb) == int64_t{0})) {
    return {};
  } else {
    const auto kept = al_map_fold([=](AlMap km, int64_t k, int64_t v1) -> AlMap {
      if (((k < int64_t{100}) || (k >= int64_t{300})) && al_has(tb, k) && (v1 == al_get(tb, k))) {
        return al_put(km, v1, true);
      } else {
        return km;
      }
    }, AlMap{}, ta);
    const auto grp = al_map_fold([=](AlMap g, int64_t k, int64_t v1) -> AlMap {
      if (((k < int64_t{100}) || (k >= int64_t{300})) && al_has(tb, k)) {
        const auto pk = al_cons(v1, al_get(tb, k));
        const auto cur = al_map_get_or(g, pk, nullptr);
        if (al_is_pair(cur)) {
          return al_put(g, pk, al_cons(al_if((k < al_head(cur)), [&]() { return k; }, [&]() { return al_head(cur); }), al_fx_add(al_tail(cur), int64_t{1})));
        } else {
          return al_put(g, pk, al_cons(k, int64_t{1}));
        }
      } else {
        return g;
      }
    }, AlMap{}, ta);
    return al_map_fold([=](AlMap m, int64_t k, int64_t v1) -> AlMap {
      if (!(al_has(tb, k))) {
        return m;
      } else {
        const auto v2 = al_get(tb, k);
        if ((k >= int64_t{100}) && (k <= int64_t{200})) {
          const auto nv = (v1 & v2);
          if (nv == int64_t{0}) {
            return m;
          } else {
            return al_put(m, k, nv);
          }
        } else if ((k < int64_t{100}) || (k >= int64_t{300})) {
          const auto info = al_map_get_or(grp, al_cons(v1, v2), nullptr);
          if (v1 == v2) {
            return al_put(m, k, v1);
          } else if (al_is_pair(info) && (al_tail(info) >= int64_t{2})) {
            const auto cid = al_fx_add(int64_t{200000000}, al_fx_add(al_head(info), int64_t{1000000}));
            if (al_has(kept, cid)) {
              return m;
            } else {
              return al_put(m, k, cid);
            }
          } else {
            return m;
          }
        } else if (v1 == v2) {
          return al_put(m, k, v1);
        } else {
          return m;
        }
      }
    }, AlMap{}, ta);
  }
}

/// True when token `tok` must never be upgraded to a tag-000 fixnum (`frame`, `tc`, `dp`, `clob`, `stale`, `undef`).
// local
[[nodiscard]] bool xav_a64_csp_no_tag0_tok_p(auto tok) {
  return (al_truthy(xav_a64_csp_frame_tok_p(tok)) ||
    al_truthy(xav_a64_csp_tc_tok_p(tok)) ||
    al_truthy(xav_a64_csp_dp_tok_p(tok)) ||
    al_eq(tok, al_sym("clob")) ||
    al_eq(tok, al_sym("stale")) ||
    al_eq(tok, al_sym("undef")));
}

/// Drop every copy-ID entry (`<0`, `0..30`, `300..330`) in `tm` currently equal to `vid` (prevents loop-redef aliasing).
// local
[[nodiscard]] AlMap xav_a64_csp_tmap_kill_vid(AlMap tm, int64_t vid) {
  if (al_len(tm) == int64_t{0}) {
    return tm;
  } else {
    return al_map_fold([=](AlMap m, int64_t k, int64_t v) -> AlMap {
      if (((k < int64_t{100}) || (k >= int64_t{300})) && (v == vid)) {
        return m;
      } else {
        return al_put(m, k, v);
      }
    }, AlMap{}, tm);
  }
}

/// Bitmask of GPRs `0..30` (`!= skip-r`, non-pointer/frame/stale) in `tm` whose MIR copy-ID (`300+r`) equals `vid`.
// local
[[nodiscard]] int64_t xav_a64_csp_tmap_vid_gmask(std::vector<AlVal> st, AlMap tm, int64_t vid, int64_t skip_r) {
  return al_map_fold([=](int64_t acc, int64_t k, int64_t v) -> int64_t {
    if ((k >= int64_t{300}) && (k < int64_t{331}) && (v == vid)) {
      const auto r = al_fx_sub(k, int64_t{300});
      if ((r == skip_r) || xav_a64_csp_no_tag0_tok_p(al_at(st, r))) {
        return acc;
      } else {
        return (acc | xav_bit(r));
      }
    } else {
      return acc;
    }
  }, int64_t{0}, tm);
}

/// Fail-closed NZCV flag-clobber check: returns `nil` ONLY on explicitly verified non-flag-writing AArch64 opcodes;
/// every flag-setting op (`adds-*`, `subs-*`, `adcs`, `cmn-*`, `cmp-*`, `tst-*`, `ccmp-*`, `fcmp-*`), call, label,
/// and unknown op returns `t` (invalidating `tmap[200]` and `tmap[203]`).
[[nodiscard]] bool xav_a64_csp_clob_flags_p(auto op) {
  const auto xar_case_k = op;
  if (al_equal(xar_case_k, al_sym("movz")) || al_equal(xar_case_k, al_sym("movk")) || al_equal(xar_case_k, al_sym("movn")) || al_equal(xar_case_k, al_sym("mov-rr")) || al_equal(xar_case_k, al_sym("mvn-r")) || al_equal(xar_case_k, al_sym("neg-r")) || al_equal(xar_case_k, al_sym("clz")) || al_equal(xar_case_k, al_sym("rbit")) || al_equal(xar_case_k, al_sym("rev")) || al_equal(xar_case_k, al_sym("rev32")) || al_equal(xar_case_k, al_sym("add-r")) || al_equal(xar_case_k, al_sym("sub-r")) || al_equal(xar_case_k, al_sym("add-ext")) || al_equal(xar_case_k, al_sym("sub-ext")) || al_equal(xar_case_k, al_sym("and-r")) || al_equal(xar_case_k, al_sym("bic-r")) || al_equal(xar_case_k, al_sym("orr-r")) || al_equal(xar_case_k, al_sym("eor-r")) || al_equal(xar_case_k, al_sym("orn-r")) || al_equal(xar_case_k, al_sym("mul")) || al_equal(xar_case_k, al_sym("smulh")) || al_equal(xar_case_k, al_sym("umulh")) || al_equal(xar_case_k, al_sym("sdiv")) || al_equal(xar_case_k, al_sym("udiv")) || al_equal(xar_case_k, al_sym("udiv32")) || al_equal(xar_case_k, al_sym("lslv")) || al_equal(xar_case_k, al_sym("lsrv")) || al_equal(xar_case_k, al_sym("asrv")) || al_equal(xar_case_k, al_sym("rorv")) || al_equal(xar_case_k, al_sym("rorv32")) || al_equal(xar_case_k, al_sym("crc32cb")) || al_equal(xar_case_k, al_sym("crc32ch")) || al_equal(xar_case_k, al_sym("crc32cw")) || al_equal(xar_case_k, al_sym("crc32cx")) || al_equal(xar_case_k, al_sym("add-r-lsl")) || al_equal(xar_case_k, al_sym("add-r-lsr")) || al_equal(xar_case_k, al_sym("add-r-asr")) || al_equal(xar_case_k, al_sym("sub-r-lsl")) || al_equal(xar_case_k, al_sym("sub-r-lsr")) || al_equal(xar_case_k, al_sym("sub-r-asr")) || al_equal(xar_case_k, al_sym("and-r-lsl")) || al_equal(xar_case_k, al_sym("and-r-lsr")) || al_equal(xar_case_k, al_sym("and-r-asr")) || al_equal(xar_case_k, al_sym("orr-r-lsl")) || al_equal(xar_case_k, al_sym("orr-r-lsr")) || al_equal(xar_case_k, al_sym("orr-r-asr")) || al_equal(xar_case_k, al_sym("eor-r-lsl")) || al_equal(xar_case_k, al_sym("eor-r-lsr")) || al_equal(xar_case_k, al_sym("eor-r-asr")) || al_equal(xar_case_k, al_sym("msub")) || al_equal(xar_case_k, al_sym("madd")) || al_equal(xar_case_k, al_sym("add-i")) || al_equal(xar_case_k, al_sym("add-i12")) || al_equal(xar_case_k, al_sym("sub-i")) || al_equal(xar_case_k, al_sym("sub-i12")) || al_equal(xar_case_k, al_sym("ror-i32")) || al_equal(xar_case_k, al_sym("ror-i64")) || al_equal(xar_case_k, al_sym("and-bm")) || al_equal(xar_case_k, al_sym("orr-bm")) || al_equal(xar_case_k, al_sym("eor-bm")) || al_equal(xar_case_k, al_sym("and-bm0")) || al_equal(xar_case_k, al_sym("orr-bm0")) || al_equal(xar_case_k, al_sym("eor-bm0")) || al_equal(xar_case_k, al_sym("ubfm")) || al_equal(xar_case_k, al_sym("sbfm")) || al_equal(xar_case_k, al_sym("csel")) || al_equal(xar_case_k, al_sym("csinc")) || al_equal(xar_case_k, al_sym("csinv")) || al_equal(xar_case_k, al_sym("csneg")) || al_equal(xar_case_k, al_sym("fcsel-d")) || al_equal(xar_case_k, al_sym("cset")) || al_equal(xar_case_k, al_sym("ldur-x")) || al_equal(xar_case_k, al_sym("stur-x")) || al_equal(xar_case_k, al_sym("ldur-w")) || al_equal(xar_case_k, al_sym("stur-w")) || al_equal(xar_case_k, al_sym("ldursw-x")) || al_equal(xar_case_k, al_sym("ldur-h")) || al_equal(xar_case_k, al_sym("stur-h")) || al_equal(xar_case_k, al_sym("ldursh-x")) || al_equal(xar_case_k, al_sym("ldur-b")) || al_equal(xar_case_k, al_sym("stur-b")) || al_equal(xar_case_k, al_sym("ldursb-x")) || al_equal(xar_case_k, al_sym("ldur-d")) || al_equal(xar_case_k, al_sym("stur-d")) || al_equal(xar_case_k, al_sym("ldur-s")) || al_equal(xar_case_k, al_sym("stur-s")) || al_equal(xar_case_k, al_sym("ldur-q")) || al_equal(xar_case_k, al_sym("stur-q")) || al_equal(xar_case_k, al_sym("ldr-x")) || al_equal(xar_case_k, al_sym("str-x")) || al_equal(xar_case_k, al_sym("ldr-w")) || al_equal(xar_case_k, al_sym("str-w")) || al_equal(xar_case_k, al_sym("ldrsw-x")) || al_equal(xar_case_k, al_sym("ldr-h")) || al_equal(xar_case_k, al_sym("str-h")) || al_equal(xar_case_k, al_sym("ldrsh-x")) || al_equal(xar_case_k, al_sym("ldr-b")) || al_equal(xar_case_k, al_sym("str-b")) || al_equal(xar_case_k, al_sym("ldrsb-x")) || al_equal(xar_case_k, al_sym("ldr-d")) || al_equal(xar_case_k, al_sym("str-d")) || al_equal(xar_case_k, al_sym("ldr-s")) || al_equal(xar_case_k, al_sym("str-s")) || al_equal(xar_case_k, al_sym("ldr-q")) || al_equal(xar_case_k, al_sym("str-q")) || al_equal(xar_case_k, al_sym("ldr-rx")) || al_equal(xar_case_k, al_sym("str-rx")) || al_equal(xar_case_k, al_sym("ldr-rw")) || al_equal(xar_case_k, al_sym("str-rw")) || al_equal(xar_case_k, al_sym("ldrsw-rx")) || al_equal(xar_case_k, al_sym("ldr-rh")) || al_equal(xar_case_k, al_sym("str-rh")) || al_equal(xar_case_k, al_sym("ldrsh-rx")) || al_equal(xar_case_k, al_sym("ldr-rb")) || al_equal(xar_case_k, al_sym("str-rb")) || al_equal(xar_case_k, al_sym("ldrsb-rx")) || al_equal(xar_case_k, al_sym("ldr-rd")) || al_equal(xar_case_k, al_sym("str-rd")) || al_equal(xar_case_k, al_sym("ldr-rs")) || al_equal(xar_case_k, al_sym("str-rs")) || al_equal(xar_case_k, al_sym("ldr-rq")) || al_equal(xar_case_k, al_sym("str-rq")) || al_equal(xar_case_k, al_sym("stp-pre")) || al_equal(xar_case_k, al_sym("stp-off")) || al_equal(xar_case_k, al_sym("stp-d-off")) || al_equal(xar_case_k, al_sym("stp-q-off")) || al_equal(xar_case_k, al_sym("ldp-post")) || al_equal(xar_case_k, al_sym("ldp-off")) || al_equal(xar_case_k, al_sym("ldp-d-off")) || al_equal(xar_case_k, al_sym("ldp-q-off")) || al_equal(xar_case_k, al_sym("ldar-x")) || al_equal(xar_case_k, al_sym("stlr-x")) || al_equal(xar_case_k, al_sym("ldar-w")) || al_equal(xar_case_k, al_sym("stlr-w")) || al_equal(xar_case_k, al_sym("ldar-h")) || al_equal(xar_case_k, al_sym("stlr-h")) || al_equal(xar_case_k, al_sym("ldar-b")) || al_equal(xar_case_k, al_sym("stlr-b")) || al_equal(xar_case_k, al_sym("ldaxr-x")) || al_equal(xar_case_k, al_sym("ldaxr-w")) || al_equal(xar_case_k, al_sym("ldaxr-h")) || al_equal(xar_case_k, al_sym("ldaxr-b")) || al_equal(xar_case_k, al_sym("stlxr-x")) || al_equal(xar_case_k, al_sym("stlxr-w")) || al_equal(xar_case_k, al_sym("stlxr-h")) || al_equal(xar_case_k, al_sym("stlxr-b")) || al_equal(xar_case_k, al_sym("casal-x")) || al_equal(xar_case_k, al_sym("casal-w")) || al_equal(xar_case_k, al_sym("casal-h")) || al_equal(xar_case_k, al_sym("casal-b")) || al_equal(xar_case_k, al_sym("ldaddal-x")) || al_equal(xar_case_k, al_sym("ldaddal-w")) || al_equal(xar_case_k, al_sym("ldaddal-h")) || al_equal(xar_case_k, al_sym("ldaddal-b")) || al_equal(xar_case_k, al_sym("swpal-x")) || al_equal(xar_case_k, al_sym("swpal-w")) || al_equal(xar_case_k, al_sym("swpal-h")) || al_equal(xar_case_k, al_sym("swpal-b")) || al_equal(xar_case_k, al_sym("ldsetal-x")) || al_equal(xar_case_k, al_sym("ldsetal-w")) || al_equal(xar_case_k, al_sym("ldclral-x")) || al_equal(xar_case_k, al_sym("ldclral-w")) || al_equal(xar_case_k, al_sym("adr-lbl")) || al_equal(xar_case_k, al_sym("adr-lbl-add")) || al_equal(xar_case_k, al_sym("adr-ldr-x")) || al_equal(xar_case_k, al_sym("adr-str-x")) || al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbnz")) || al_equal(xar_case_k, al_sym("ret")) || al_equal(xar_case_k, al_sym("nop")) || al_equal(xar_case_k, al_sym("align32")) || al_equal(xar_case_k, al_sym("dmb-ish")) || al_equal(xar_case_k, al_sym("dmb-ishld")) || al_equal(xar_case_k, al_sym("dmb-oshld")) || al_equal(xar_case_k, al_sym("dmb-osh")) || al_equal(xar_case_k, al_sym("dsb-ish")) || al_equal(xar_case_k, al_sym("dsb-ishst")) || al_equal(xar_case_k, al_sym("dsb-sy")) || al_equal(xar_case_k, al_sym("isb")) || al_equal(xar_case_k, al_sym("yield")) || al_equal(xar_case_k, al_sym("clrex")) || al_equal(xar_case_k, al_sym("fadd-d")) || al_equal(xar_case_k, al_sym("fsub-d")) || al_equal(xar_case_k, al_sym("fmul-d")) || al_equal(xar_case_k, al_sym("fdiv-d")) || al_equal(xar_case_k, al_sym("fsqrt-d")) || al_equal(xar_case_k, al_sym("frintm-d")) || al_equal(xar_case_k, al_sym("frintp-d")) || al_equal(xar_case_k, al_sym("frintz-d")) || al_equal(xar_case_k, al_sym("fmadd-d")) || al_equal(xar_case_k, al_sym("fmsub-d")) || al_equal(xar_case_k, al_sym("fmov-dd")) || al_equal(xar_case_k, al_sym("fmov-dx")) || al_equal(xar_case_k, al_sym("fmov-xd")) || al_equal(xar_case_k, al_sym("fmov-di")) || al_equal(xar_case_k, al_sym("scvtf-dx")) || al_equal(xar_case_k, al_sym("fcvtzs-xd")) || al_equal(xar_case_k, al_sym("fadd-s")) || al_equal(xar_case_k, al_sym("fsub-s")) || al_equal(xar_case_k, al_sym("fmul-s")) || al_equal(xar_case_k, al_sym("fdiv-s")) || al_equal(xar_case_k, al_sym("fsqrt-s")) || al_equal(xar_case_k, al_sym("fmadd-s")) || al_equal(xar_case_k, al_sym("fmsub-s")) || al_equal(xar_case_k, al_sym("fmov-ss")) || al_equal(xar_case_k, al_sym("fmov-sx")) || al_equal(xar_case_k, al_sym("fmov-xs")) || al_equal(xar_case_k, al_sym("fcvt-ds")) || al_equal(xar_case_k, al_sym("fcvt-sd")) || al_equal(xar_case_k, al_sym("fcvt-sh")) || al_equal(xar_case_k, al_sym("fcvt-hs")) || al_equal(xar_case_k, al_sym("cnt-8b")) || al_equal(xar_case_k, al_sym("addv-8b")) || al_equal(xar_case_k, al_sym("v-sha1c")) || al_equal(xar_case_k, al_sym("v-sha1p")) || al_equal(xar_case_k, al_sym("v-sha1m")) || al_equal(xar_case_k, al_sym("v-sha1su0")) || al_equal(xar_case_k, al_sym("v-sha256h")) || al_equal(xar_case_k, al_sym("v-sha256h2")) || al_equal(xar_case_k, al_sym("v-sha256su1")) || al_equal(xar_case_k, al_sym("v-smull-h8")) || al_equal(xar_case_k, al_sym("v-smull2-h8")) || al_equal(xar_case_k, al_sym("v-smull-s4")) || al_equal(xar_case_k, al_sym("v-smull2-s4")) || al_equal(xar_case_k, al_sym("v-addp-s4")) || al_equal(xar_case_k, al_sym("v-sdot-s4")) || al_equal(xar_case_k, al_sym("v-zip1-d")) || al_equal(xar_case_k, al_sym("v-add")) || al_equal(xar_case_k, al_sym("v-sub")) || al_equal(xar_case_k, al_sym("v-mul")) || al_equal(xar_case_k, al_sym("v-mla")) || al_equal(xar_case_k, al_sym("v-smin")) || al_equal(xar_case_k, al_sym("v-smax")) || al_equal(xar_case_k, al_sym("v-cmeq")) || al_equal(xar_case_k, al_sym("v-cmgt")) || al_equal(xar_case_k, al_sym("v-fadd")) || al_equal(xar_case_k, al_sym("v-fsub")) || al_equal(xar_case_k, al_sym("v-fmul")) || al_equal(xar_case_k, al_sym("v-fdiv")) || al_equal(xar_case_k, al_sym("v-fmla")) || al_equal(xar_case_k, al_sym("v-fmls")) || al_equal(xar_case_k, al_sym("v-fcmeq")) || al_equal(xar_case_k, al_sym("v-fcmgt")) || al_equal(xar_case_k, al_sym("v-orr")) || al_equal(xar_case_k, al_sym("v-and")) || al_equal(xar_case_k, al_sym("v-bsl")) || al_equal(xar_case_k, al_sym("v-eor")) || al_equal(xar_case_k, al_sym("v-mov")) || al_equal(xar_case_k, al_sym("v-fcvtl")) || al_equal(xar_case_k, al_sym("v-fcvtl2")) || al_equal(xar_case_k, al_sym("v-fcvtl-h")) || al_equal(xar_case_k, al_sym("v-fcvtl2-h")) || al_equal(xar_case_k, al_sym("v-fcvtn-h")) || al_equal(xar_case_k, al_sym("v-fcvtn2-h")) || al_equal(xar_case_k, al_sym("v-sxtl")) || al_equal(xar_case_k, al_sym("v-addp-d")) || al_equal(xar_case_k, al_sym("v-faddp-d")) || al_equal(xar_case_k, al_sym("v-rev32")) || al_equal(xar_case_k, al_sym("v-sha1h")) || al_equal(xar_case_k, al_sym("v-sha1su1")) || al_equal(xar_case_k, al_sym("v-sha256su0")) || al_equal(xar_case_k, al_sym("v-saddlp-s4")) || al_equal(xar_case_k, al_sym("v-addv")) || al_equal(xar_case_k, al_sym("v-sminv")) || al_equal(xar_case_k, al_sym("v-smaxv")) || al_equal(xar_case_k, al_sym("v-dup-gpr")) || al_equal(xar_case_k, al_sym("v-fsqrt")) || al_equal(xar_case_k, al_sym("v-ushr")) || al_equal(xar_case_k, al_sym("v-usra")) || al_equal(xar_case_k, al_sym("v-dup-elt")) || al_equal(xar_case_k, al_sym("v-dup-s")) || al_equal(xar_case_k, al_sym("v-dup-d")) || al_equal(xar_case_k, al_sym("v-umov-b")) || al_equal(xar_case_k, al_sym("v-umov-h")) || al_equal(xar_case_k, al_sym("v-umov-s")) || al_equal(xar_case_k, al_sym("v-umov-d")) || al_equal(xar_case_k, al_sym("v-smov-b")) || al_equal(xar_case_k, al_sym("v-smov-h")) || al_equal(xar_case_k, al_sym("v-smov-s")) || al_equal(xar_case_k, al_sym("v-movi0"))) {
    return false;
  } else {
    return true;
  }
}

/// Propagate `tmap[100..130]` tag-0 GPR masks across `(csel rd r1 r2 cc)` when both `r1` and `r2` are `tag0` or in `tm0[k]`.
// local
[[nodiscard]] AlMap xav_a64_csp_tmap_csel(std::vector<AlVal> st, AlMap tm0, AlMap tm1, int64_t rd, int64_t r1, int64_t r2, AlMap gcs) {
  const auto t1 = xav_a64_csp_tag0_p(xav_a64_csp_gtok(st, r1, nullptr), gcs);
  const auto t2 = xav_a64_csp_tag0_p(xav_a64_csp_gtok(st, r2, nullptr), gcs);
  return al_map_fold([=](AlMap m, int64_t k, int64_t v) -> AlMap {
    if ((k >= int64_t{100}) && (k < int64_t{131}) && (!(al_fx_sub(k, int64_t{100}) == rd))) {
      const auto ok1 = al_or(
        t1,
        [&]() -> AlVal {
          return ((r1 >= int64_t{0}) && (r1 < int64_t{31}) && (!((v & xav_bit(r1)) == int64_t{0})));
        }
      );
      const auto ok2 = al_or(
        t2,
        [&]() -> AlVal {
          return ((r2 >= int64_t{0}) && (r2 < int64_t{31}) && (!((v & xav_bit(r2)) == int64_t{0})));
        }
      );
      if (al_truthy(ok1) && al_truthy(ok2)) {
        return al_put(m, k, (al_map_get_or(m, k, int64_t{0}) | xav_bit(rd)));
      } else {
        return m;
      }
    } else {
      return m;
    }
  }, tm1, tm0);
}

/// Drop all frame-slot copy-IDs (`k < 0`) in `tm` overlapping `[lo, hi)` (or all `< 0` when `all-p` is true).
// local
[[nodiscard]] AlMap xav_a64_csp_tmap_kill_stk(AlMap tm, bool all_p, int64_t lo, int64_t hi) {
  if (al_len(tm) == int64_t{0}) {
    return tm;
  } else {
    return al_map_fold([=](AlMap m, int64_t k, int64_t v) -> AlMap {
      if ((k < int64_t{0}) && (all_p || ((k < hi) && (al_fx_add(k, int64_t{8}) > lo)))) {
        return m;
      } else {
        return al_put(m, k, v);
      }
    }, AlMap{}, tm);
  }
}

/// Link register `rs` (`0..30`) and frame slot `off < 0` with a shared MIR copy-ID in `tm` (seeding fresh `fv` if absent).
// local
[[nodiscard]] AlMap xav_a64_csp_tmap_link_store(AlMap tm, int64_t rs, int64_t off, int64_t j, int64_t slot_k) {
  if ((rs < int64_t{0}) || (rs >= int64_t{31}) || (off >= int64_t{0})) {
    return tm;
  } else {
    const auto rk = al_fx_add(int64_t{300}, rs);
    if (al_has(tm, rk)) {
      return al_put(tm, off, al_get(tm, rk));
    } else {
      const auto fv = al_fx_add(int64_t{100}, al_fx_add(al_fx_mul(j, int64_t{64}), slot_k));
      return al_put(al_put(xav_a64_csp_tmap_kill_vid(tm, fv), rk, fv), off, fv);
    }
  }
}

/// Update frame-slot MIR copy-IDs (`< 0`) in `tm1` for memory store `ins` at `j` using pre-instruction `st`.
// local
[[nodiscard]] AlMap xav_a64_csp_tmap_store(std::vector<AlVal> st, AlMap tm1, std::vector<AlVal> ins, int64_t j) {
  if (xav_a64_dyn_store_base(ins) >= int64_t{0}) {
    return xav_a64_csp_tmap_kill_stk(tm1, true, int64_t{0}, int64_t{0});
  } else {
    const auto [is_st, base, lo, hi] = xav_a64_store_span(ins);
    if (!al_truthy(is_st)) {
      return tm1;
    } else if ((base == int64_t{28}) && al_equal(al_at_c<28>(st), al_cons(al_sym("tc"), int64_t{0}))) {
      return tm1;
    } else if ((base == int64_t{29}) && al_equal(al_at_c<29>(st), al_cons(al_sym("f"), int64_t{0}))) {
      const auto tm2 = xav_a64_csp_tmap_kill_stk(tm1, false, lo, hi);
      const auto op = al_head(ins);
      if ((al_eq(op, al_sym("stur-x")) || al_eq(op, al_sym("str-x"))) &&
        (lo < int64_t{0}) &&
        ((lo & int64_t{7}) == int64_t{0}) &&
        al_truthy(fixnump(xav_i1(ins)))) {
        return xav_a64_csp_tmap_link_store(tm2, xav_i1(ins), lo, j, xav_i1(ins));
      } else if (al_eq(op, al_sym("stp-off")) && (lo < int64_t{0}) && ((lo & int64_t{7}) == int64_t{0})) {
        const auto r0 = xav_i1(ins);
        const auto r1 = xav_i2(ins);
        const auto tm3 = al_if(al_truthy(fixnump(r0)), [&]() { return xav_a64_csp_tmap_link_store(tm2, r0, lo, j, r0); }, [&]() { return tm2; });
        if (al_truthy(fixnump(r1))) {
          return xav_a64_csp_tmap_link_store(
            tm3,
            r1,
            al_fx_add(lo, int64_t{8}),
            j,
            al_fx_add(int64_t{32}, r1)
          );
        } else {
          return tm3;
        }
      } else {
        return tm2;
      }
    } else {
      return xav_a64_csp_tmap_kill_stk(tm1, true, int64_t{0}, int64_t{0});
    }
  }
}

/// Assign fresh MIR copy-ID `100 + j*64 + r` to GPR `r`, first invalidating any existing entry with that same ID.
// local
[[nodiscard]] AlMap xav_a64_csp_tmap_set_fresh(AlMap tm, int64_t j, int64_t r) {
  if ((r < int64_t{0}) || (r >= int64_t{31})) {
    return tm;
  } else {
    const auto fv = al_fx_add(int64_t{100}, al_fx_add(al_fx_mul(j, int64_t{64}), r));
    return al_put(xav_a64_csp_tmap_kill_vid(tm, fv), al_fx_add(int64_t{300}, r), fv);
  }
}

/// Assign fresh MIR copy-IDs for every GPR `r` in `[r, 31)` whose bit is set in `wm`.
// local
[[nodiscard]] AlMap xav_a64_csp_tmap_fresh_wm(AlMap tm, int64_t wm, int64_t j, int64_t r) {
  if ((r >= int64_t{31}) || (wm == int64_t{0})) {
    return tm;
  } else if (!((wm & xav_bit(r)) == int64_t{0})) {
    return xav_a64_csp_tmap_fresh_wm(
      xav_a64_csp_tmap_set_fresh(tm, j, r),
      wm,
      j,
      al_fx_add(r, int64_t{1})
    );
  } else {
    return xav_a64_csp_tmap_fresh_wm(tm, wm, j, al_fx_add(r, int64_t{1}));
  }
}

/// Propagate `tm0` GPR tag-proof mask bits from `rs` to `rd` across `(mov-rr rd rs)` for keys `100..200`.
// local
[[nodiscard]] AlMap xav_a64_csp_tmap_mov_masks(AlMap tm, int64_t rd, int64_t rs) {
  const auto bs = xav_bit(rs);
  const auto bd = xav_bit(rd);
  return al_map_fold([=](AlMap m, int64_t k, int64_t v) -> AlMap {
    if ((k >= int64_t{100}) &&
      (k <= int64_t{200}) &&
      (!(k == al_fx_add(int64_t{100}, rd))) &&
      (!((v & bs) == int64_t{0}))) {
      return al_put(m, k, (v | bd));
    } else {
      return m;
    }
  }, tm, tm);
}

/// Update MV-receive cascade keys `201..204` in `tm` across instruction `ins` (pure MIR, matched to A64-MIR-GC `mv-keep`).
// local
[[nodiscard]] AlMap xav_a64_csp_tmap_mv(std::vector<AlVal> st, AlMap tm0, AlMap tm, std::vector<AlVal> ins) {
  if (!(al_has(tm0, int64_t{201}))) {
    return tm;
  } else {
    const auto op = al_head(ins);
    if (al_eq(op, al_sym("ldp-off")) &&
      al_equal(xav_i3(ins), int64_t{28}) &&
      al_equal(xav_i4(ins), int64_t{27}) &&
      al_equal(al_at_c<28>(st), al_cons(al_sym("tc"), int64_t{0})) &&
      al_truthy(fixnump(xav_i1(ins))) &&
      al_truthy(fixnump(xav_i2(ins)))) {
      return al_put(al_put(tm, int64_t{204}, xav_i1(ins)), int64_t{202}, xav_i2(ins));
    } else if ((al_eq(op, al_sym("ldr-x")) || al_eq(op, al_sym("ldur-x"))) &&
      al_equal(xav_i2(ins), int64_t{28}) &&
      al_equal(al_at_c<28>(st), al_cons(al_sym("tc"), int64_t{0})) &&
      al_truthy(fixnump(xav_i1(ins)))) {
      if (al_equal(xav_i3(ins), int64_t{224})) {
        return al_put(tm, int64_t{202}, xav_i1(ins));
      } else if (al_equal(xav_i3(ins), int64_t{216})) {
        return al_put(tm, int64_t{204}, xav_i1(ins));
      } else {
        return tm;
      }
    } else if (al_eq(op, al_sym("cmp-r")) &&
      al_truthy(fixnump(xav_i1(ins))) &&
      al_equal(xav_i2(ins), int64_t{29}) &&
      al_equal(al_at_c<29>(st), al_cons(al_sym("f"), int64_t{0})) &&
      (al_map_get_or(tm0, int64_t{202}, int64_t{-1}) == xav_i1(ins))) {
      return al_put(tm, int64_t{203}, int64_t{0});
    } else if (al_eq(op, al_sym("ccmp-i")) &&
      al_truthy(fixnump(xav_i1(ins))) &&
      al_truthy(fixnump(xav_i2(ins))) &&
      al_equal(xav_i3(ins), int64_t{4}) &&
      al_is_str(xav_i4(ins)) &&
      al_has(tm0, int64_t{203}) &&
      (al_map_get_or(tm0, int64_t{204}, int64_t{-1}) == xav_i1(ins)) &&
      al_truthy([&]() -> AlVal {
        const auto prev = al_get(tm0, int64_t{203});
        const auto k = xav_i2(ins);
        const auto cc = xav_i4(ins);
        return ((k >= int64_t{1}) &&
          (k <= int64_t{7}) &&
          (((prev == int64_t{0}) && (al_equal(cc, "eq") || al_equal(cc, "e"))) ||
            ((prev > int64_t{0}) && al_equal(cc, "gt") && (k > prev))));
      }())) {
      return al_put(tm, int64_t{203}, xav_i2(ins));
    } else if ((al_eq(op, al_sym("str-x")) || al_eq(op, al_sym("stur-x"))) &&
      al_equal(xav_i2(ins), int64_t{28}) &&
      (al_equal(xav_i3(ins), int64_t{216}) || al_equal(xav_i3(ins), int64_t{224}))) {
      return al_del(al_del(al_del(al_del(tm, int64_t{201}), int64_t{202}), int64_t{203}), int64_t{204});
    } else {
      return tm;
    }
  }
}

/// Pure-MIR step of `tmap` (slot 67) across instruction `ins` at `j` (clears everything on GC safepoint calls, seeding `201` for `rpfix` MV returns).
[[nodiscard]] AlMap xav_a64_csp_step_tmap(std::vector<AlVal> st, std::vector<AlVal> ins, int64_t j, bool sp_p, AlMap gcs, XaiStrIntMap rpfix) {
  const auto op = al_head(ins);
  const auto mv_rm = al_if((al_eq(op, al_sym("bl")) && al_is_str(xav_i1(ins))), [&]() { return (al_shr(al_map_get_or(rpfix, xav_i1(ins), int64_t{0}), int64_t{11}) & int64_t{254}); }, [&]() { return int64_t{0}; });
  if (al_truthy(al_member(op, sexp(al_sym("bl"), al_sym("blr")))) && sp_p) {
    if (mv_rm > int64_t{0}) {
      return al_put(AlMap{}, int64_t{201}, mv_rm);
    } else {
      return {};
    }
  } else {
    const auto tm0 = al_at(st, int64_t{67});
    const auto wm = [&]() -> AlVal {
      if (al_truthy(al_member(op, sexp(al_sym("bl"), al_sym("blr"))))) {
        return int64_t{1074266111};
      } else if (al_eq(op, al_sym("lbl"))) {
        return int64_t{196608};
      } else {
        return xav_a64_gpr_write_mask(ins);
      }
    }();
    const auto fclob = xav_a64_csp_clob_flags_p(op);
    const auto kstk = (!((wm & xav_bit(int64_t{29})) == int64_t{0}));
    const auto kmv = al_or(
      al_member(op, sexp(al_sym("bl"), al_sym("blr"))),
      [&]() -> AlVal {
        return al_or(kstk, [&]() -> AlVal { return (!((wm & xav_bit(int64_t{28})) == int64_t{0})); });
      }
    );
    const auto tm1 = [&]() -> AlVal {
      if ((al_len(tm0) == int64_t{0}) ||
        ((wm == int64_t{0}) && (!al_truthy(fclob)) && (!al_truthy(kmv)))) {
        return tm0;
      } else {
        return al_map_fold([=](AlMap m, int64_t k, int64_t v) -> AlMap {
          if (k < int64_t{0}) {
            if (al_truthy(kstk)) {
              return m;
            } else {
              return al_put(m, k, v);
            }
          } else if (k == int64_t{200}) {
            if (al_truthy(fclob)) {
              return m;
            } else {
              const auto nv = (v & (wm ^ int64_t{-1}));
              if (nv == int64_t{0}) {
                return m;
              } else {
                return al_put(m, k, nv);
              }
            }
          } else if (k == int64_t{201}) {
            if (al_truthy(kmv)) {
              return m;
            } else {
              return al_put(m, k, v);
            }
          } else if ((k == int64_t{202}) || (k == int64_t{204})) {
            if (al_truthy(kmv) || (!((wm & xav_bit(v)) == int64_t{0}))) {
              return m;
            } else {
              return al_put(m, k, v);
            }
          } else if (k == int64_t{203}) {
            if (al_truthy(kmv) || al_truthy(fclob)) {
              return m;
            } else {
              return al_put(m, k, v);
            }
          } else if ((k >= int64_t{100}) && (k < int64_t{131})) {
            if (!((wm & xav_bit(al_fx_sub(k, int64_t{100}))) == int64_t{0})) {
              return m;
            } else {
              const auto nv = (v & (wm ^ int64_t{-1}));
              if (nv == int64_t{0}) {
                return m;
              } else {
                return al_put(m, k, nv);
              }
            }
          } else if (k < int64_t{31}) {
            if (!((wm & xav_bit(k)) == int64_t{0})) {
              return m;
            } else {
              return al_put(m, k, v);
            }
          } else if ((k >= int64_t{300}) && (k < int64_t{331})) {
            if (!((wm & xav_bit(al_fx_sub(k, int64_t{300}))) == int64_t{0})) {
              return m;
            } else {
              return al_put(m, k, v);
            }
          } else {
            return al_put(m, k, v);
          }
        }, AlMap{}, tm0);
      }
    }();
    const auto tm1a = xav_a64_csp_tmap_mv(st, tm0, xav_a64_csp_tmap_store(st, tm1, ins, j), ins);
    const auto d = xav_i1(ins);
    if (al_truthy(al_member(op, sexp(al_sym("bl"), al_sym("blr"))))) {
      if (mv_rm > int64_t{0}) {
        return al_put(tm1a, int64_t{201}, mv_rm);
      } else {
        return tm1a;
      }
    } else if (al_eq(op, al_sym("lbl"))) {
      return tm1a;
    } else if (al_eq(op, al_sym("tst-bm")) &&
      al_truthy(fixnump(d)) &&
      (d >= int64_t{0}) &&
      (d < int64_t{31}) &&
      al_equal(xav_i2(ins), int64_t{0}) &&
      al_equal(xav_i3(ins), int64_t{2})) {
      if (xav_a64_csp_no_tag0_tok_p(al_at(st, d))) {
        return tm1a;
      } else {
        const auto gm = [&]() -> AlVal {
          if (al_has(tm0, al_fx_add(int64_t{300}, d))) {
            return (xav_bit(d) | xav_a64_csp_tmap_vid_gmask(
              st,
              tm0,
              al_narrow<int64_t>(al_get(tm0, al_fx_add(int64_t{300}, d))),
              int64_t{-1}
            ));
          } else {
            return xav_bit(d);
          }
        }();
        return al_put(tm1a, int64_t{200}, gm);
      }
    } else if (al_eq(op, al_sym("cmp-i")) &&
      al_truthy(fixnump(d)) &&
      (d >= int64_t{0}) &&
      (d < int64_t{31}) &&
      al_equal(xav_i2(ins), int64_t{0}) &&
      al_has(tm0, al_fx_add(int64_t{100}, d))) {
      return al_put(tm1a, int64_t{200}, al_get(tm0, al_fx_add(int64_t{100}, d)));
    } else if (al_eq(op, al_sym("and-bm")) &&
      al_truthy(fixnump(d)) &&
      (d >= int64_t{0}) &&
      (d < int64_t{31}) &&
      al_truthy(fixnump(xav_i2(ins))) &&
      (xav_i2(ins) >= int64_t{0}) &&
      (xav_i2(ins) < int64_t{31}) &&
      al_equal(xav_i3(ins), int64_t{0}) &&
      al_equal(xav_i4(ins), int64_t{2})) {
      const auto rn = xav_i2(ins);
      const auto ok_rn = (!(xav_a64_csp_no_tag0_tok_p(al_at(st, rn))));
      const auto vid = al_if((al_truthy(ok_rn) && al_has(tm0, al_fx_add(int64_t{300}, rn))), [&]() { return al_get(tm0, al_fx_add(int64_t{300}, rn)); }, [&]() { return int64_t{-1}; });
      const auto tm2 = xav_a64_csp_tmap_set_fresh(tm1a, j, d);
      const auto tm3 = al_if((vid >= int64_t{0}), [&]() { return al_put(tm2, d, vid); }, [&]() { return tm2; });
      const auto gm = al_if(al_truthy(ok_rn), [&]() { return (al_if((!(rn == d)), [&]() { return xav_bit(rn); }, [&]() { return int64_t{0}; }) | al_if((vid >= int64_t{0}), [&]() { return xav_a64_csp_tmap_vid_gmask(st, tm0, vid, d); }, [&]() { return int64_t{0}; })); }, [&]() { return int64_t{0}; });
      if (gm > int64_t{0}) {
        return al_put(tm3, al_fx_add(int64_t{100}, d), gm);
      } else {
        return tm3;
      }
    } else if (al_eq(op, al_sym("orr-r")) &&
      al_truthy(fixnump(d)) &&
      (d >= int64_t{0}) &&
      (d < int64_t{31}) &&
      al_truthy(fixnump(xav_i2(ins))) &&
      al_truthy(fixnump(xav_i3(ins))) &&
      (xav_i2(ins) >= int64_t{0}) &&
      (xav_i2(ins) < int64_t{31}) &&
      (xav_i3(ins) >= int64_t{0}) &&
      (xav_i3(ins) < int64_t{31}) &&
      al_has(tm0, al_fx_add(int64_t{100}, xav_i2(ins))) &&
      al_has(tm0, al_fx_add(int64_t{100}, xav_i3(ins)))) {
      const auto gm = ((al_get(tm0, al_fx_add(int64_t{100}, xav_i2(ins))) | al_get(tm0, al_fx_add(int64_t{100}, xav_i3(ins)))) & (xav_bit(d) ^ int64_t{-1}));
      const auto tm2 = xav_a64_csp_tmap_set_fresh(tm1a, j, d);
      if (gm > int64_t{0}) {
        return al_put(tm2, al_fx_add(int64_t{100}, d), gm);
      } else {
        return tm2;
      }
    } else if (al_eq(op, al_sym("mov-rr")) &&
      al_truthy(fixnump(d)) &&
      (d >= int64_t{0}) &&
      (d < int64_t{31}) &&
      al_truthy(fixnump(xav_i2(ins))) &&
      (xav_i2(ins) >= int64_t{0}) &&
      (xav_i2(ins) < int64_t{31})) {
      const auto rs = xav_i2(ins);
      const auto tm2 = [&]() -> AlVal {
        if (al_has(tm0, al_fx_add(int64_t{300}, rs))) {
          return al_put(tm1a, al_fx_add(int64_t{300}, d), al_get(tm0, al_fx_add(int64_t{300}, rs)));
        } else if (!(d == rs)) {
          const auto fv = al_fx_add(int64_t{100}, al_fx_add(al_fx_mul(j, int64_t{64}), d));
          return al_put(al_put(xav_a64_csp_tmap_kill_vid(tm1a, fv), al_fx_add(int64_t{300}, rs), fv), al_fx_add(int64_t{300}, d), fv);
        } else {
          return xav_a64_csp_tmap_set_fresh(tm1a, j, d);
        }
      }();
      const auto tm3 = al_if(al_has(tm0, rs), [&]() { return al_put(tm2, d, al_get(tm0, rs)); }, [&]() { return tm2; });
      const auto tm4 = [&]() -> AlVal {
        if (al_has(tm0, al_fx_add(int64_t{100}, rs))) {
          const auto mv = (al_get(tm0, al_fx_add(int64_t{100}, rs)) & (xav_bit(d) ^ int64_t{-1}));
          if (mv == int64_t{0}) {
            return tm3;
          } else {
            return al_put(tm3, al_fx_add(int64_t{100}, d), mv);
          }
        } else {
          return tm3;
        }
      }();
      return xav_a64_csp_tmap_mov_masks(tm4, d, rs);
    } else if ((al_eq(op, al_sym("ldur-x")) || al_eq(op, al_sym("ldr-x"))) &&
      al_truthy(fixnump(d)) &&
      (d >= int64_t{0}) &&
      (d < int64_t{31}) &&
      al_equal(xav_i2(ins), int64_t{29}) &&
      al_equal(al_at_c<29>(st), al_cons(al_sym("f"), int64_t{0})) &&
      al_truthy(fixnump(xav_i3(ins))) &&
      (xav_i3(ins) < int64_t{0})) {
      if (al_has(tm0, xav_i3(ins))) {
        return al_put(tm1a, al_fx_add(int64_t{300}, d), al_get(tm0, xav_i3(ins)));
      } else {
        const auto fv = al_fx_add(int64_t{100}, al_fx_add(al_fx_mul(j, int64_t{64}), d));
        return al_put(al_put(xav_a64_csp_tmap_kill_vid(tm1a, fv), xav_i3(ins), fv), al_fx_add(int64_t{300}, d), fv);
      }
    } else if (al_eq(op, al_sym("ldp-off")) &&
      al_equal(xav_i3(ins), int64_t{29}) &&
      al_equal(al_at_c<29>(st), al_cons(al_sym("f"), int64_t{0})) &&
      al_truthy(fixnump(xav_i4(ins)))) {
      const auto o1 = al_fx_mul(int64_t{8}, xav_i4(ins));
      const auto o2 = al_fx_add(o1, int64_t{8});
      const auto d1 = xav_i1(ins);
      const auto d2 = xav_i2(ins);
      const auto tm2 = [&]() -> AlVal {
        if (!(al_truthy(fixnump(d1)) && (d1 >= int64_t{0}) && (d1 < int64_t{31}))) {
          return tm1a;
        } else if ((o1 < int64_t{0}) && al_has(tm0, o1)) {
          return al_put(tm1a, al_fx_add(int64_t{300}, d1), al_get(tm0, o1));
        } else if (o1 < int64_t{0}) {
          const auto fv = al_fx_add(int64_t{100}, al_fx_add(al_fx_mul(j, int64_t{64}), d1));
          return al_put(al_put(xav_a64_csp_tmap_kill_vid(tm1a, fv), o1, fv), al_fx_add(int64_t{300}, d1), fv);
        } else {
          return xav_a64_csp_tmap_set_fresh(tm1a, j, d1);
        }
      }();
      if (!(al_truthy(fixnump(d2)) && (d2 >= int64_t{0}) && (d2 < int64_t{31}))) {
        return tm2;
      } else if ((o2 < int64_t{0}) && al_has(tm0, o2)) {
        return al_put(tm2, al_fx_add(int64_t{300}, d2), al_get(tm0, o2));
      } else if (o2 < int64_t{0}) {
        const auto fv = al_fx_add(int64_t{100}, al_fx_add(al_fx_mul(j, int64_t{64}), al_fx_add(int64_t{32}, d2)));
        return al_put(al_put(xav_a64_csp_tmap_kill_vid(tm2, fv), o2, fv), al_fx_add(int64_t{300}, d2), fv);
      } else {
        return xav_a64_csp_tmap_set_fresh(tm2, j, d2);
      }
    } else if (al_eq(op, al_sym("csel")) &&
      al_truthy(fixnump(d)) &&
      (d >= int64_t{0}) &&
      (d < int64_t{31}) &&
      al_truthy(fixnump(xav_i2(ins))) &&
      al_truthy(fixnump(xav_i3(ins)))) {
      const auto r1 = xav_i2(ins);
      const auto r2 = xav_i3(ins);
      const auto tm2 = [&]() -> AlVal {
        if ((r1 >= int64_t{0}) &&
          (r1 < int64_t{31}) &&
          (r2 >= int64_t{0}) &&
          (r2 < int64_t{31}) &&
          al_has(tm0, al_fx_add(int64_t{300}, r1)) &&
          al_has(tm0, al_fx_add(int64_t{300}, r2)) &&
          (al_get(tm0, al_fx_add(int64_t{300}, r1)) == al_get(tm0, al_fx_add(int64_t{300}, r2)))) {
          return al_put(tm1a, al_fx_add(int64_t{300}, d), al_get(tm0, al_fx_add(int64_t{300}, r1)));
        } else {
          return xav_a64_csp_tmap_set_fresh(tm1a, j, d);
        }
      }();
      return xav_a64_csp_tmap_csel(st, tm0, tm2, d, r1, r2, gcs);
    } else {
      return xav_a64_csp_tmap_fresh_wm(tm1a, wm, j, int64_t{0});
    }
  }
}

/// Upgrade one token `cur` to a proven tag-000 word (`(f0 . ns)` when named, `'tag0` otherwise), leaving pointer/frame/stale unchanged.
// local
[[nodiscard]] AlVal /* AlSym | AlPair */ xav_a64_csp_tok_to_f0(auto cur, AlMap gcs) {
  if (xav_a64_csp_no_tag0_tok_p(cur)) {
    return cur;
  } else if (al_is_pair(xav_a64_csp_tnames(cur))) {
    if (al_eq(al_head(cur), al_sym("f0"))) {
      return cur;
    } else {
      return al_cons(al_sym("f0"), al_tail(cur));
    }
  } else if (al_truthy(xav_a64_csp_tag0_p(cur, gcs))) {
    return cur;
  } else {
    return al_sym("tag0");
  }
}

/// Refine ONLY GPR `r` in `st` to a proven tag-000 word (never broadcasting to unrelated registers by SSA name).
[[nodiscard]] std::vector<AlVal> xav_a64_csp_refine_reg_one(std::vector<AlVal> st, int64_t r, AlMap gcs) {
  if ((r < int64_t{0}) || (r >= int64_t{31})) {
    return st;
  } else {
    const auto cur = al_at(st, r);
    const auto nw = xav_a64_csp_tok_to_f0(cur, gcs);
    if (al_eq(nw, cur)) {
      return st;
    } else {
      return al_put(st, r, nw);
    }
  }
}

/// Refine every GPR `r` (`[r, 31)`) whose bit is set in `gm` via `xav-a64-csp-refine-reg-one`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_refine_gmask(std::vector<AlVal> st, int64_t gm, int64_t r, AlMap gcs) {
  if ((r >= int64_t{31}) || (gm == int64_t{0})) {
    return st;
  } else if (!((gm & xav_bit(r)) == int64_t{0})) {
    return xav_a64_csp_refine_gmask(
      xav_a64_csp_refine_reg_one(st, r, gcs),
      gm,
      al_fx_add(r, int64_t{1}),
      gcs
    );
  } else {
    return xav_a64_csp_refine_gmask(st, gm, al_fx_add(r, int64_t{1}), gcs);
  }
}

/// Upgrade ONLY GPRs (`300..330`) and frame slots (`< 0`) in `st` whose MIR copy-ID in `tmap` equals `vid`.
[[nodiscard]] std::vector<AlVal> xav_a64_csp_refine_vid(std::vector<AlVal> st, int64_t vid, AlMap gcs) {
  if (vid < int64_t{0}) {
    return st;
  } else {
    const auto tm = al_at(st, int64_t{67});
    const auto s1 = al_map_fold([=](std::vector<AlVal> s, int64_t k, int64_t v) -> std::vector<AlVal> {
      if ((k >= int64_t{300}) && (k < int64_t{331}) && (v == vid)) {
        return xav_a64_csp_refine_reg_one(s, al_fx_sub(k, int64_t{300}), gcs);
      } else {
        return s;
      }
    }, st, tm);
    const auto m0 = al_at_c<64>(s1);
    const auto m1 = al_map_fold([=](AlMap m, int64_t k, int64_t v) -> AlMap {
      if ((k < int64_t{0}) && (v == vid) && al_has(m, k)) {
        const auto cur = al_get(m, k);
        const auto nw = xav_a64_csp_tok_to_f0(cur, gcs);
        if (al_eq(nw, cur)) {
          return m;
        } else {
          return al_put(m, k, nw);
        }
      } else {
        return m;
      }
    }, m0, tm);
    if (al_eq(m1, m0)) {
      return s1;
    } else {
      return al_put(s1, int64_t{64}, m1);
    }
  }
}

/// On a proven `r == 0` edge, upgrade ONLY MIR-verified copies of `r`'s `(and-bm r src 0 2)` source (`tmap[r]` and `tmap[100+r]`).
[[nodiscard]] std::vector<AlVal> xav_a64_csp_refine_tmap_zero(std::vector<AlVal> st, int64_t r, AlMap gcs) {
  if ((r < int64_t{0}) || (r >= int64_t{31})) {
    return st;
  } else {
    const auto tm = al_at(st, int64_t{67});
    const auto vid = al_map_get_or(tm, r, int64_t{-1});
    const auto s1 = al_if((vid >= int64_t{0}), [&]() { return xav_a64_csp_refine_vid(st, vid, gcs); }, [&]() { return st; });
    const auto gm = al_map_get_or(tm, al_fx_add(int64_t{100}, r), int64_t{0});
    if (gm > int64_t{0}) {
      return xav_a64_csp_refine_gmask(s1, gm, int64_t{0}, gcs);
    } else {
      return s1;
    }
  }
}


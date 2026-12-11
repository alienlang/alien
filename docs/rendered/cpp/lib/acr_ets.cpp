// [Alien pure view (cpp) | 40 fns, 3 structs | 26 effectful]
// effects: spawn=1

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

template <typename M = void>
struct AlPid {
  int64_t id{};
  AlPid() = default;
  AlPid(int64_t v) : id(v) {}
  template <typename U, std::enable_if_t<!std::is_same_v<U, M> && (std::is_void_v<U> || std::is_void_v<M>), int> = 0>
  AlPid(const AlPid<U>& o) : id(o.id) {}
  operator int64_t() const { return id; }
  bool operator==(const AlPid&) const = default;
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
template <typename T> inline bool al_is_sym(const T& x) {
  if constexpr (requires { x.is_sym(); }) return x.is_sym();
  else if constexpr (requires { x.name; requires std::is_same_v<std::decay_t<decltype(x.name)>, std::string>; }) { (void)x; return true; }
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_sym(*x);
  else { (void)x; return false; }
}
template <typename T> inline bool al_is_int(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) { (void)x; return true; }
  else if constexpr (requires { x.is_int(); }) return x.is_int();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_int(*x);
  else { (void)x; return false; }
}
template <typename T> inline bool al_is_pid(const T& x) { return al_is_int(x); }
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
inline AlVal al_recv() { return nullptr; }
inline AlVal al_recv_timeout(const AlVal&) { return nullptr; }
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline int64_t al_sys_time_ns() { return 0; }
inline AlPid<> al_self() { return 0; }
template <typename... Args> inline AlPid<> al_spawn(Args&&...) { return 0; }
inline AlVal al_send(const AlVal&, const AlVal&) { return nullptr; }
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

namespace acr_ets {

// export: etstable, etsshardcmd, etsshardreply, ets-new, ets-put, ets-get, ets-has, ets-del, ets-get-many, ets-put-many, ets-update-counter, ets-size, ets-keys, ets-delete-table

// namespace ref = acr_ref  (import acr_ref)

/// Reply messages sent from a shard actor back to the calling actor.
struct EtsReplyOk {
  int64_t ref;
};

struct EtsReplyVal {
  int64_t ref;
  std::optional<std::string> val;
};

struct EtsReplyBool {
  int64_t ref;
  bool flag;
};

struct EtsReplyInt {
  int64_t ref;
  int64_t num;
};

struct EtsReplyKeys {
  int64_t ref;
  std::vector<std::string> ks;
};

struct EtsReplyMany {
  int64_t ref;
  std::vector<std::pair<std::string, std::string>> entries;
};

struct EtsReplyErr {
  int64_t ref;
  AlSym reason;
};

using EtsShardReply = std::variant<EtsReplyOk, EtsReplyVal, EtsReplyBool, EtsReplyInt, EtsReplyKeys, EtsReplyMany, EtsReplyErr>;

/// Command messages accepted by each ETS shard actor; deadline is an absolute sys-time-ns (0 = none).
struct EtsCmdPut {
  std::string key;
  std::string val;
  AlPid<EtsShardReply> reply_to;
  int64_t ref;
  int64_t deadline;
};

struct EtsCmdGet {
  std::string key;
  AlPid<EtsShardReply> reply_to;
  int64_t ref;
  int64_t deadline;
};

struct EtsCmdHas {
  std::string key;
  AlPid<EtsShardReply> reply_to;
  int64_t ref;
  int64_t deadline;
};

struct EtsCmdDel {
  std::string key;
  AlPid<EtsShardReply> reply_to;
  int64_t ref;
  int64_t deadline;
};

struct EtsCmdUpdateCounter {
  std::string key;
  int64_t delta;
  AlPid<EtsShardReply> reply_to;
  int64_t ref;
  int64_t deadline;
};

struct EtsCmdSize {
  AlPid<EtsShardReply> reply_to;
  int64_t ref;
  int64_t deadline;
};

struct EtsCmdKeys {
  AlPid<EtsShardReply> reply_to;
  int64_t ref;
  int64_t deadline;
};

struct EtsCmdGetMany {
  std::vector<std::string> keys;
  AlPid<EtsShardReply> reply_to;
  int64_t ref;
  int64_t deadline;
};

struct EtsCmdPutMany {
  std::vector<std::pair<std::string, std::string>> entries;
  AlPid<EtsShardReply> reply_to;
  int64_t ref;
  int64_t deadline;
};

struct EtsCmdStop {};

using EtsShardCmd = std::variant<EtsCmdPut, EtsCmdGet, EtsCmdHas, EtsCmdDel, EtsCmdUpdateCounter, EtsCmdSize, EtsCmdKeys, EtsCmdGetMany, EtsCmdPutMany, EtsCmdStop>;

/// Sharded ETS table handle holding the list of typed shard actor pids.
struct EtsTable {
  std::vector<AlPid<EtsShardCmd>> shards;
  int64_t n_shards;
};

[[nodiscard]] inline EtsTable make_etstable(std::vector<AlPid<EtsShardCmd>> shards, int64_t n_shards) {
  return EtsTable{std::move(shards), std::move(n_shards)};
}

/// Non-inlinable hook stub rewritten by acr-pass to (call.rt (sym rt_acr_pid_alive) p).
// local
// effects: !actors
template <typename M = AlVal>
[[nodiscard]] bool _x_acr_rt_pid_alive(AlPid<M> p) {
  [[maybe_unused]] const auto _s = al_self();
  if (al_eq(p, _s)) {
    return true;
  } else {
    return al_is_pid(p);
  }
}

/// Allocate a process-wide unique correlation reference (falling back to clock only on stock runtime).
// local
// effects: (!io !actors)
[[nodiscard]] int64_t ets_fresh_ref() {
  const auto r = ref::acr_make_ref();
  if (al_is_null(r)) {
    return al_sys_time_ns();
  } else {
    return r;
  }
}

/// Accumulate a DJB2-style hash one byte at a time for string keys.
// local
[[nodiscard]] int64_t hash_bytes_loop(std::string s, int64_t i, int64_t n, int64_t h) {
  if (i >= n) {
    return h;
  } else {
    return hash_bytes_loop(
      s,
      al_fx_add(i, int64_t{1}),
      n,
      (al_fx_add(al_fx_add(al_shl(h, int64_t{5}), h), al_at(s, i)) & int64_t{2147483647})
    );
  }
}

/// Deterministic non-negative shard index for a string key.
// local
[[nodiscard]] int64_t ets_hash_key(std::string key, int64_t n_shards) {
  return al_mod(hash_bytes_loop(key, int64_t{0}, al_len(key), int64_t{5381}), n_shards);
}

/// Largest 61-bit fixnum; counters never leave the fixnum range so shard arithmetic cannot trap.
// local
[[nodiscard]] int64_t ets_fx_max() {
  return int64_t{1152921504606846975LL};
}

/// Smallest 61-bit fixnum.
// local
[[nodiscard]] int64_t ets_fx_min() {
  return int64_t{-1152921504606846976LL};
}

/// Accumulate a decimal magnitude with fixnum-only arithmetic, checking acc*10+d <= max before each step;
/// nil on a non-digit byte or when the magnitude would exceed the largest fixnum.
// local
[[nodiscard]] std::optional<int64_t> ets_parse_digits(std::string s, int64_t i, int64_t n, int64_t acc) {
  if (i >= n) {
    return acc;
  } else {
    const auto b = al_at(s, i);
    if ((b < int64_t{48}) || (b > int64_t{57})) {
      return std::nullopt;
    } else {
      const auto d = al_fx_sub(b, int64_t{48});
      if (acc > al_fx_div(al_fx_sub(ets_fx_max(), d), int64_t{10})) {
        return std::nullopt;
      } else {
        return ets_parse_digits(
          s,
          al_fx_add(i, int64_t{1}),
          n,
          al_fx_add(al_fx_mul(acc, int64_t{10}), d)
        );
      }
    }
  }
}

/// Parse an optionally negative decimal string into a fixnum; nil when malformed or out of fixnum range.
/// The one magnitude above the largest fixnum, the smallest fixnum itself, is matched exactly.
// local
[[nodiscard]] std::optional<int64_t> ets_parse_fixnum(std::string s) {
  const auto n = al_len(s);
  const auto neg = ((n > int64_t{0}) && (al_at_c<0>(s) == int64_t{45}));
  const auto start = (al_truthy(neg) ? int64_t{1} : int64_t{0});
  if (start >= n) {
    return std::nullopt;
  } else if (al_equal(s, "-1152921504606846976")) {
    return ets_fx_min();
  } else {
    const auto mag = ets_parse_digits(s, start, n, int64_t{0});
    if (al_is_null(mag)) {
      return std::nullopt;
    } else if (al_truthy(neg)) {
      return al_fx_sub(int64_t{0}, mag);
    } else {
      return al_narrow<std::optional<int64_t>>(mag);
    }
  }
}

/// Add delta to the counter text, returning the new fixnum or a failure symbol ('badarg / 'overflow);
/// the range check runs before the addition so fixnum arithmetic never wraps.
// local
[[nodiscard]] AlVal /* int64_t | AlSym */ ets_counter_add(std::optional<std::string> cur_text, int64_t delta) {
  const auto cur = al_if(al_is_null(cur_text), [&]() { return int64_t{0}; }, [&]() { return ets_parse_fixnum((*cur_text)); });
  if (al_is_null(cur)) {
    return al_sym("badarg");
  } else if ((delta > int64_t{0}) && (cur > al_fx_sub(ets_fx_max(), delta))) {
    return al_sym("overflow");
  } else if ((delta < int64_t{0}) && (cur < al_fx_sub(ets_fx_min(), delta))) {
    return al_sym("overflow");
  } else {
    return al_fx_add(cur, delta);
  }
}

/// True when a request deadline has passed, so the shard drops it without applying it.
// local
// effects: !io
[[nodiscard]] bool ets_expired_p(int64_t deadline) {
  return ((deadline > int64_t{0}) && (al_sys_time_ns() > deadline));
}

/// Collect only present keys without a separate membership probe.
// local
[[nodiscard]] std::vector<std::pair<std::string, std::string>> ets_read_entries(std::unordered_map<std::string, std::string> data, std::vector<std::string> keys, std::vector<std::pair<std::string, std::string>> acc) {
  if (al_list_empty(keys)) {
    return acc;
  } else {
    const auto key = al_head(keys);
    const auto value = al_map_get_or(data, key, nullptr);
    return ets_read_entries(
      data,
      al_tail(keys),
      al_if(al_is_null(value), [&]() { return acc; }, [&]() { return al_cons(al_cons(key, value), acc); })
    );
  }
}

/// Apply writes in list order so later duplicate keys win.
// local
[[nodiscard]] std::unordered_map<std::string, std::string> ets_write_entries(std::unordered_map<std::string, std::string> data, std::vector<std::pair<std::string, std::string>> entries) {
  if (al_list_empty(entries)) {
    return data;
  } else {
    const auto entry = al_head(entries);
    return ets_write_entries(al_put(data, al_head(entry), al_tail(entry)), al_tail(entries));
  }
}

/// Shard actor recv-match TCO loop managing one partition of the key-value table.
// local
// effects: (!io !actors)
[[nodiscard]] AlSym ets_shard_loop(std::unordered_map<std::string, std::string> data) {
  const auto xar_msg = al_recv(); // recv-match
  if (const auto* xar_v = al_get_if<EtsCmdPut>(xar_msg)) {
    const auto key = xar_v->key;
    const auto val = xar_v->val;
    const auto from = xar_v->reply_to;
    const auto ref_2 = xar_v->ref;
    const auto dl = xar_v->deadline;
    if (ets_expired_p(dl)) {
      return ets_shard_loop(data);
    } else {
      (void)(al_send(from, EtsReplyOk{ref_2}));
      return ets_shard_loop(al_put(data, key, val));
    }
  }
  if (const auto* xar_v = al_get_if<EtsCmdGet>(xar_msg)) {
    const auto key = xar_v->key;
    const auto from = xar_v->reply_to;
    const auto ref_2 = xar_v->ref;
    const auto dl = xar_v->deadline;
    if (ets_expired_p(dl)) {
      (void)(nullptr);
    } else {
      (void)(al_send(from, EtsReplyVal{ref_2, al_narrow<std::optional<std::string>>(al_map_get_or(data, key, nullptr))}));
    }
    return ets_shard_loop(data);
  }
  if (const auto* xar_v = al_get_if<EtsCmdHas>(xar_msg)) {
    const auto key = xar_v->key;
    const auto from = xar_v->reply_to;
    const auto ref_2 = xar_v->ref;
    const auto dl = xar_v->deadline;
    if (ets_expired_p(dl)) {
      (void)(nullptr);
    } else {
      (void)(al_send(from, EtsReplyBool{ref_2, al_has(data, key)}));
    }
    return ets_shard_loop(data);
  }
  if (const auto* xar_v = al_get_if<EtsCmdDel>(xar_msg)) {
    const auto key = xar_v->key;
    const auto from = xar_v->reply_to;
    const auto ref_2 = xar_v->ref;
    const auto dl = xar_v->deadline;
    if (ets_expired_p(dl)) {
      return ets_shard_loop(data);
    } else {
      const auto data1 = al_if(al_has(data, key), [&]() { return al_del(data, key); }, [&]() { return data; });
      (void)(al_send(from, EtsReplyOk{ref_2}));
      return ets_shard_loop(data1);
    }
  }
  if (const auto* xar_v = al_get_if<EtsCmdUpdateCounter>(xar_msg)) {
    const auto key = xar_v->key;
    const auto delta = xar_v->delta;
    const auto from = xar_v->reply_to;
    const auto ref_2 = xar_v->ref;
    const auto dl = xar_v->deadline;
    if (ets_expired_p(dl)) {
      return ets_shard_loop(data);
    } else {
      const auto res = ets_counter_add(
        al_narrow<std::optional<std::string>>(al_map_get_or(data, key, nullptr)),
        delta
      );
      if (al_is_sym(res)) {
        (void)(al_send(from, EtsReplyErr{ref_2, res}));
        return ets_shard_loop(data);
      } else {
        const int64_t new_val = res;
        (void)(al_send(from, EtsReplyInt{ref_2, new_val}));
        return ets_shard_loop(al_put(data, key, al_str(new_val)));
      }
    }
  }
  if (const auto* xar_v = al_get_if<EtsCmdSize>(xar_msg)) {
    const auto from = xar_v->reply_to;
    const auto ref_2 = xar_v->ref;
    const auto dl = xar_v->deadline;
    if (ets_expired_p(dl)) {
      (void)(nullptr);
    } else {
      (void)(al_send(from, EtsReplyInt{ref_2, al_len(data)}));
    }
    return ets_shard_loop(data);
  }
  if (const auto* xar_v = al_get_if<EtsCmdKeys>(xar_msg)) {
    const auto from = xar_v->reply_to;
    const auto ref_2 = xar_v->ref;
    const auto dl = xar_v->deadline;
    if (ets_expired_p(dl)) {
      (void)(nullptr);
    } else {
      (void)(al_send(from, EtsReplyKeys{ref_2, al_map_keys(data)}));
    }
    return ets_shard_loop(data);
  }
  if (const auto* xar_v = al_get_if<EtsCmdGetMany>(xar_msg)) {
    const auto keys = xar_v->keys;
    const auto from = xar_v->reply_to;
    const auto ref_2 = xar_v->ref;
    const auto dl = xar_v->deadline;
    if (ets_expired_p(dl)) {
      (void)(nullptr);
    } else {
      (void)(al_send(from, EtsReplyMany{ref_2, ets_read_entries(data, keys, {})}));
    }
    return ets_shard_loop(data);
  }
  if (const auto* xar_v = al_get_if<EtsCmdPutMany>(xar_msg)) {
    const auto entries = xar_v->entries;
    const auto from = xar_v->reply_to;
    const auto ref_2 = xar_v->ref;
    const auto dl = xar_v->deadline;
    if (ets_expired_p(dl)) {
      return ets_shard_loop(data);
    } else {
      const auto data1 = ets_write_entries(data, entries);
      (void)(al_send(from, EtsReplyOk{ref_2}));
      return ets_shard_loop(data1);
    }
  }
  if (const auto* xar_v = al_get_if<EtsCmdStop>(xar_msg)) {
    (void)xar_v;
    return al_sym("stopped");
  }
  return ets_shard_loop(data);
}

/// Spawn n shard actors and collect their typed pids.
// local
// effects: (!io !actors)
[[nodiscard]] std::vector<AlPid<EtsShardCmd>> ets_spawn_shards(int64_t n, std::vector<AlPid<EtsShardCmd>> acc) {
  if (n <= int64_t{0}) {
    return acc;
  } else {
    const AlPid<EtsShardCmd> p = al_spawn([=]() -> AlVal {
      return ets_shard_loop({});
    }, nullptr);
    return ets_spawn_shards(al_fx_sub(n, int64_t{1}), al_cons(p, acc));
  }
}

/// Create a new sharded ETS table with at least 1 actor shard.
// effects: (!io !actors)
[[nodiscard]] EtsTable ets_new(int64_t n_shards) {
  const auto n = ((n_shards < int64_t{1}) ? int64_t{1} : n_shards);
  const auto pids = ets_spawn_shards(n, {});
  return make_etstable(pids, n);
}

/// Route a key to its shard actor pid.
// local
[[nodiscard]] AlPid<EtsShardCmd> ets_shard_for(EtsTable tbl, std::string key) {
  return al_nth(ets_hash_key(key, tbl.n_shards), tbl.shards);
}

/// Milliseconds a request may wait in a shard queue before it is dropped unapplied.
// local
[[nodiscard]] int64_t ets_timeout_ms() {
  return int64_t{10000};
}

/// Absolute deadline for a new request.
// local
// effects: !io
[[nodiscard]] int64_t ets_deadline() {
  return al_fx_add(al_sys_time_ns(), al_fx_mul(ets_timeout_ms(), int64_t{1000000}));
}

/// Caller wait: the request deadline plus a grace period for a reply sent just before it.
// local
[[nodiscard]] int64_t ets_wait_ms() {
  return al_fx_add(ets_timeout_ms(), int64_t{2000});
}

/// Discard replies left over from earlier timed-out calls; calls are synchronous, so none are current.
// local
// effects: !actors
[[nodiscard]] bool ets_flush_stale() {
  const auto xar_msg = al_recv_timeout(int64_t{0}); // recv-match
  if (al_is_null(xar_msg)) {
    return true;
  } else {
    const auto xar_m = al_at_c<1>(xar_msg);
    if (const auto* xar_v = al_get_if<EtsReplyOk>(xar_m)) {
      (void)xar_v;
      return ets_flush_stale();
    }
    if (const auto* xar_v = al_get_if<EtsReplyVal>(xar_m)) {
      (void)xar_v;
      return ets_flush_stale();
    }
    if (const auto* xar_v = al_get_if<EtsReplyBool>(xar_m)) {
      (void)xar_v;
      return ets_flush_stale();
    }
    if (const auto* xar_v = al_get_if<EtsReplyInt>(xar_m)) {
      (void)xar_v;
      return ets_flush_stale();
    }
    if (const auto* xar_v = al_get_if<EtsReplyKeys>(xar_m)) {
      (void)xar_v;
      return ets_flush_stale();
    }
    if (const auto* xar_v = al_get_if<EtsReplyMany>(xar_m)) {
      (void)xar_v;
      return ets_flush_stale();
    }
    if (const auto* xar_v = al_get_if<EtsReplyErr>(xar_m)) {
      (void)xar_v;
      return ets_flush_stale();
    }
    return false;
  }
}

/// Emit a scalar shard call with a fresh ref and dead-shard fast-fail, matching only its reply and optional error.
// macro
[[nodiscard]] AlVal ets_key_rpc(auto tbl, auto key, auto command, auto args, auto reply, auto field, auto error_reply) {
  const auto guard = sexp(al_sym("fx="), al_sym("r2#"), al_sym("ref#"));
  const auto pat = al_if(al_truthy(field), [&]() { return al_list(reply, al_sym("r2#"), field); }, [&]() { return al_list(reply, al_sym("r2#")); });
  const auto ok = al_list(
    pat,
    al_sym(":when"),
    guard,
    al_if(al_truthy(field), [&]() { return field; }, [&]() { return true; })
  );
  const auto timeout = al_list(al_list(al_sym(":after"), al_list(al_sym("ets-wait-ms"))), nullptr);
  const auto clauses = [&]() -> AlVal {
    if (al_truthy(error_reply)) {
      return al_list(
        ok,
        al_list(
          al_list(error_reply, al_sym("r2#"), al_sym("_")),
          al_sym(":when"),
          guard,
          nullptr
        ),
        timeout
      );
    } else {
      return al_list(ok, timeout);
    }
  }();
  return al_list(
    al_sym("let"),
    al_list(al_list(al_sym("sh#"), al_list(al_sym("ets-shard-for"), tbl, key))),
    al_list(
      al_sym("if"),
      sexp(al_sym("not"), sexp(al_sym("__acr_rt_pid_alive"), al_sym("sh#"))),
      nullptr,
      al_list(
        al_sym("progn"),
        al_list(al_sym("ets-flush-stale")),
        al_list(
          al_sym("let*"),
          al_list(
            al_list(
              al_list(al_sym("me#"), al_list(al_sym("pid"), al_sym("etsshardreply"))),
              sexp(al_sym("self"))
            ),
            sexp(al_sym("ref#"), sexp(al_sym("ets-fresh-ref")))
          ),
          al_list(
            al_sym("send"),
            al_sym("sh#"),
            al_cons(command, al_cons(key, al_append(args, al_list(al_sym("me#"), al_sym("ref#"), al_list(al_sym("ets-deadline"))))))
          ),
          al_cons(al_sym("recv-match"), clauses)
        )
      )
    )
  );
}

/// Insert or update a key-value pair in the sharded ETS table.
// effects: (!io !actors)
[[nodiscard]] bool ets_put(EtsTable tbl, std::string key, std::string val) {
  return al_truthy(ets_key_rpc(tbl, key, etscmdput, val(), etsreplyok, nullptr, nullptr));
}

/// Retrieve the value for a key, or nil if absent.
// effects: (!io !actors)
[[nodiscard]] std::optional<std::string> ets_get(EtsTable tbl, std::string key) {
  return ets_key_rpc(tbl, key, etscmdget, nullptr, etsreplyval, val, nullptr);
}

/// Check whether a key exists in the sharded ETS table.
// effects: (!io !actors)
[[nodiscard]] bool ets_has(EtsTable tbl, std::string key) {
  return al_truthy(ets_key_rpc(tbl, key, etscmdhas, nullptr, etsreplybool, flag, nullptr));
}

/// Delete a key from the sharded ETS table.
// effects: (!io !actors)
[[nodiscard]] bool ets_del(EtsTable tbl, std::string key) {
  return al_truthy(ets_key_rpc(tbl, key, etscmddel, nullptr, etsreplyok, nullptr, nullptr));
}

/// Atomically add delta to a decimal counter key, returning nil on invalid input, overflow or timeout.
// effects: (!io !actors)
[[nodiscard]] std::optional<int64_t> ets_update_counter(EtsTable tbl, std::string key, int64_t delta) {
  return ets_key_rpc(tbl, key, etscmdupdatecounter, delta(), etsreplyint, val, etsreplyerr);
}

/// Group keys by shard; a read does not need to preserve input order.
// local
[[nodiscard]] std::unordered_map<int64_t, std::vector<std::string>> ets_group_keys(std::vector<std::string> keys, int64_t n, std::unordered_map<int64_t, std::vector<std::string>> groups) {
  if (al_list_empty(keys)) {
    return groups;
  } else {
    const auto key = al_head(keys);
    const auto idx = ets_hash_key(key, n);
    return ets_group_keys(
      al_tail(keys),
      n,
      al_put(groups, idx, al_cons(key, al_map_get_or(groups, idx, nullptr)))
    );
  }
}

/// Accumulate writes in reverse input order. Reverse each group before sending.
// local
[[nodiscard]] std::unordered_map<int64_t, std::vector<std::pair<std::string, std::string>>> ets_group_entries(std::vector<std::pair<std::string, std::string>> entries, int64_t n, std::unordered_map<int64_t, std::vector<std::pair<std::string, std::string>>> groups) {
  if (al_list_empty(entries)) {
    return groups;
  } else {
    const auto entry = al_head(entries);
    const auto idx = ets_hash_key(al_head(entry), n);
    return ets_group_entries(
      al_tail(entries),
      n,
      al_put(groups, idx, al_cons(entry, al_map_get_or(groups, idx, nullptr)))
    );
  }
}

/// Bound each wait against the same batch deadline with the scalar reply grace period.
// local
// effects: !io
[[nodiscard]] int64_t ets_batch_wait(int64_t deadline) {
  const auto left = al_fx_sub(al_fx_add(deadline, int64_t{2000000000}), al_sys_time_ns());
  if (left <= int64_t{0}) {
    return int64_t{0};
  } else {
    return al_fx_add(al_fx_div(left, int64_t{1000000}), int64_t{1});
  }
}

/// Send one read batch per populated live shard; returns nil immediately if any target shard is dead.
// local
// effects: !actors
[[nodiscard]] bool ets_send_reads(std::vector<AlPid<EtsShardCmd>> shards, int64_t idx, std::unordered_map<int64_t, std::vector<std::string>> groups, AlPid<EtsShardReply> me, int64_t ref, int64_t deadline) {
  if (al_list_empty(shards)) {
    return true;
  } else {
    const auto keys = al_map_get_or(groups, idx, nullptr);
    if (al_is_null(keys)) {
      return ets_send_reads(al_tail(shards), al_fx_add(idx, int64_t{1}), groups, me, ref, deadline);
    } else if (!_x_acr_rt_pid_alive(al_head(shards))) {
      return false;
    } else {
      (void)(al_send(al_head(shards), EtsCmdGetMany{keys, me, ref, deadline}));
      return ets_send_reads(al_tail(shards), al_fx_add(idx, int64_t{1}), groups, me, ref, deadline);
    }
  }
}

/// Send each populated live shard one ordered write batch; returns nil immediately if any target shard is dead.
// local
// effects: !actors
[[nodiscard]] bool ets_send_writes(std::vector<AlPid<EtsShardCmd>> shards, int64_t idx, std::unordered_map<int64_t, std::vector<std::pair<std::string, std::string>>> groups, AlPid<EtsShardReply> me, int64_t ref, int64_t deadline) {
  if (al_list_empty(shards)) {
    return true;
  } else {
    const auto entries = al_map_get_or(groups, idx, nullptr);
    if (al_is_null(entries)) {
      return ets_send_writes(al_tail(shards), al_fx_add(idx, int64_t{1}), groups, me, ref, deadline);
    } else if (!_x_acr_rt_pid_alive(al_head(shards))) {
      return false;
    } else {
      (void)(al_send(al_head(shards), EtsCmdPutMany{al_reverse(entries), me, ref, deadline}));
      return ets_send_writes(al_tail(shards), al_fx_add(idx, int64_t{1}), groups, me, ref, deadline);
    }
  }
}

/// Merge shard replies as they arrive, discarding partial read results on timeout.
// local
// effects: (!io !actors)
[[nodiscard]] std::optional<std::unordered_map<std::string, std::string>> ets_await_reads(int64_t n, int64_t ref, int64_t deadline, std::unordered_map<std::string, std::string> acc) {
  if (n == int64_t{0}) {
    return acc;
  } else {
    const auto xar_msg = al_recv_timeout(ets_batch_wait(deadline)); // recv-match
    if (al_is_null(xar_msg)) {
      return std::nullopt;
    } else {
      const auto xar_m = al_at_c<1>(xar_msg);
      if (const auto* xar_v = al_get_if<EtsReplyMany>(xar_m)) {
        const auto r2 = xar_v->ref;
        const auto entries = xar_v->entries;
        if (r2 == ref) {
          return ets_await_reads(
            al_fx_sub(n, int64_t{1}),
            ref,
            deadline,
            ets_write_entries(acc, entries)
          );
        }
      }
      return std::nullopt;
    }
  }
}

/// Acknowledge success only after every destination shard completes its batch.
// local
// effects: (!io !actors)
[[nodiscard]] bool ets_await_writes(int64_t n, int64_t ref, int64_t deadline) {
  if (n == int64_t{0}) {
    return true;
  } else {
    const auto xar_msg = al_recv_timeout(ets_batch_wait(deadline)); // recv-match
    if (al_is_null(xar_msg)) {
      return false;
    } else {
      const auto xar_m = al_at_c<1>(xar_msg);
      if (const auto* xar_v = al_get_if<EtsReplyOk>(xar_m)) {
        const auto r2 = xar_v->ref;
        if (r2 == ref) {
          return ets_await_writes(al_fx_sub(n, int64_t{1}), ref, deadline);
        }
      }
      return false;
    }
  }
}

/// Read one snapshot per occupied shard, omitting missing keys. Return nil on dead shard or timeout.
// effects: (!io !actors)
[[nodiscard]] std::optional<std::unordered_map<std::string, std::string>> ets_get_many(EtsTable tbl, std::vector<std::string> keys) {
  if (al_list_empty(keys)) {
    return AlMap{};
  } else {
    const auto groups = ets_group_keys(keys, tbl.n_shards, {});
    [[maybe_unused]] const auto _flushed = ets_flush_stale();
    const auto ref_2 = ets_fresh_ref();
    const auto deadline = ets_deadline();
    if (ets_send_reads(tbl.shards, int64_t{0}, groups, al_self(), ref_2, deadline)) {
      return ets_await_reads(al_len(groups), ref_2, deadline, {});
    } else {
      return std::nullopt;
    }
  }
}

/// Write independently across shards; last duplicate wins. Failure may leave partial writes.
// effects: (!io !actors)
[[nodiscard]] bool ets_put_many(EtsTable tbl, std::vector<std::pair<std::string, std::string>> entries) {
  if (al_list_empty(entries)) {
    return true;
  } else {
    const auto groups = ets_group_entries(entries, tbl.n_shards, {});
    [[maybe_unused]] const auto _flushed = ets_flush_stale();
    const auto ref_2 = ets_fresh_ref();
    const auto deadline = ets_deadline();
    if (ets_send_writes(tbl.shards, int64_t{0}, groups, al_self(), ref_2, deadline)) {
      return ets_await_writes(al_len(groups), ref_2, deadline);
    } else {
      return false;
    }
  }
}

/// Accumulate shard sizes by querying each live shard sequentially (skipping dead shards without hanging).
// local
// effects: (!io !actors)
[[nodiscard]] int64_t ets_size_loop(EtsTable tbl, int64_t i, int64_t n, int64_t acc) {
  if (i >= n) {
    return acc;
  } else {
    const auto shard = al_nth(i, tbl.shards);
    if (!_x_acr_rt_pid_alive(shard)) {
      return ets_size_loop(tbl, al_fx_add(i, int64_t{1}), n, acc);
    } else {
      const AlPid<EtsShardReply> me = al_self();
      const auto ref_2 = ets_fresh_ref();
      [[maybe_unused]] const auto _s = al_send(shard, EtsCmdSize{me, ref_2, ets_deadline()});
      const auto sz = [&]() -> AlVal {
        const auto xar_msg = al_recv_timeout(ets_wait_ms()); // recv-match
        if (al_is_null(xar_msg)) {
          return int64_t{0};
        } else {
          const auto xar_m = al_at_c<1>(xar_msg);
          if (const auto* xar_v = al_get_if<EtsReplyInt>(xar_m)) {
            const auto r2 = xar_v->ref;
            const auto val = xar_v->num;
            if (r2 == ref_2) {
              return val;
            }
          }
          return nullptr;
        }
      }();
      return ets_size_loop(tbl, al_fx_add(i, int64_t{1}), n, al_fx_add(acc, sz));
    }
  }
}

/// Return the total number of entries across all shards (not an atomic cross-shard snapshot).
// effects: (!io !actors)
[[nodiscard]] int64_t ets_size(EtsTable tbl) {
  (void)(ets_flush_stale());
  return ets_size_loop(tbl, int64_t{0}, tbl.n_shards, int64_t{0});
}

/// Accumulate keys from each live shard sequentially (skipping dead shards without hanging).
// local
// effects: (!io !actors)
[[nodiscard]] std::vector<std::string> ets_keys_loop(EtsTable tbl, int64_t i, int64_t n, std::vector<std::string> acc) {
  if (i >= n) {
    return acc;
  } else {
    const auto shard = al_nth(i, tbl.shards);
    if (!_x_acr_rt_pid_alive(shard)) {
      return ets_keys_loop(tbl, al_fx_add(i, int64_t{1}), n, acc);
    } else {
      const AlPid<EtsShardReply> me = al_self();
      const auto ref_2 = ets_fresh_ref();
      [[maybe_unused]] const auto _s = al_send(shard, EtsCmdKeys{me, ref_2, ets_deadline()});
      const auto ks = [&]() -> AlVal {
        const auto xar_msg = al_recv_timeout(ets_wait_ms()); // recv-match
        if (al_is_null(xar_msg)) {
          return nullptr;
        } else {
          const auto xar_m = al_at_c<1>(xar_msg);
          if (const auto* xar_v = al_get_if<EtsReplyKeys>(xar_m)) {
            const auto r2 = xar_v->ref;
            const auto val = xar_v->ks;
            if (r2 == ref_2) {
              return val;
            }
          }
          return nullptr;
        }
      }();
      return ets_keys_loop(tbl, al_fx_add(i, int64_t{1}), n, al_append(acc, ks));
    }
  }
}

/// Return all keys across all shards as a single flat list (not an atomic cross-shard snapshot).
// effects: (!io !actors)
[[nodiscard]] std::vector<std::string> ets_keys(EtsTable tbl) {
  (void)(ets_flush_stale());
  return ets_keys_loop(tbl, int64_t{0}, tbl.n_shards, {});
}

/// Send stop signal to each shard actor in the list.
// local
// effects: !actors
[[nodiscard]] bool ets_delete_shards(std::vector<AlPid<EtsShardCmd>> shards) {
  if (al_list_empty(shards)) {
    return true;
  } else {
    (void)(al_send(al_head(shards), EtsCmdStop{}));
    return ets_delete_shards(al_tail(shards));
  }
}

/// Delete the entire ETS table by asking every shard actor to stop (asynchronous; no exit barrier).
// effects: !actors
[[nodiscard]] bool ets_delete_table(EtsTable tbl) {
  return ets_delete_shards(tbl.shards);
}

}  // namespace acr_ets


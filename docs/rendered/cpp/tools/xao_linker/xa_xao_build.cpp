// [Alien pure view (cpp) | 205 fns, 0 structs | 68 effectful]
// effects: sys-exec=14, spawn=2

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
template <typename C, typename I, typename D> inline auto al_vec_get_or(const C& c, const I& idx, const D& d) {
  using DC = std::decay_t<C>;
  if constexpr (requires { c.size(); c[std::size_t{0}]; } && !std::is_same_v<DC, std::string>) {
    using E = typename DC::value_type;
    const int64_t n = static_cast<int64_t>(c.size()), raw = al_int(idx), k = raw < 0 ? raw + n : raw;
    return (k >= 0 && k < n) ? c[static_cast<std::size_t>(k)] : static_cast<E>(d);
  } else { (void)c; (void)idx; return AlVal(d); }
}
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
inline AlVal al_values() { return {}; }
template <typename First, typename... Rest> inline std::decay_t<First> al_values(First&& first, Rest&&...) { return std::forward<First>(first); }
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline std::string al_format_sexp(const AlVal&) { return {}; }
inline std::string al_string_downcase(std::string s) {
  for (char& c : s) { if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32); }
  return s;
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
inline std::string al_sha256(const std::string&) { return std::string(32, '\0'); }
template <typename C> inline std::string al_bytes_concat(const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; for (const auto& s : xs) out += al_str(s); return out;
  } else { (void)xs; return {}; }
}
inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }
inline int64_t al_bytes_find_byte(const std::string& s, int64_t start, int64_t b) {
  if (start < 0 || static_cast<std::size_t>(start) >= s.size()) return -1;
  const auto pos = s.find(static_cast<char>(b & 255), static_cast<std::size_t>(start));
  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);
}
inline int64_t al_bytes_skip_ws(const std::string& s, int64_t i) {
  while (i >= 0 && static_cast<std::size_t>(i) < s.size()) {
    const unsigned char c = static_cast<unsigned char>(s[static_cast<std::size_t>(i)]);
    if (c == 32 || c == 9 || c == 10 || c == 13) ++i; else break;
  }
  return i;
}
template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }
inline std::vector<AlVal> al_try_parse_lisp(const std::string&) { return {}; }
inline std::string al_read_file(const std::string&) { return {}; }
inline std::vector<AlVal> al_sys_exec(const AlVal&, const std::string&) { return {}; }
inline int64_t al_sys_time_ns() { return 0; }
inline AlVal al_sys_stat(const std::string&) { return nullptr; }
inline int64_t al_sys_mkdir(const std::string&) { return 0; }
inline int64_t al_sys_unlink(const std::string&) { return 0; }
inline AlPid<> al_self() { return 0; }
template <typename... Args> inline AlPid<> al_spawn(Args&&...) { return 0; }
inline AlVal al_send(const AlVal&, const AlVal&) { return nullptr; }

[[nodiscard]] XalStrlist xal_ref_mod_entries_loop(XalStrlist ks, std::unordered_map<std::string, std::string> mod_map, XalStrlist acc);
[[nodiscard]] AlVal xal_upre_put_mod_exps(std::string mnm, auto exps, auto pub_set);
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal, AlVal, AlVal, AlVal> xal_macro_fstats_from_prelude(std::string pre_txt, XalStrlist user_paths, XalVeclist fstats, XalStrlist src_shas, XalStrlist srcs, std::string comp_key, std::string cache_dir, std::string compiler_bin, std::string secret, int64_t nw, std::string ts);
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal, AlVal, AlVal, AlVal> xal_prepare_macro_fstats_full(XalStrlist user_paths, XalVeclist fstats, XalStrlist src_shas, XalStrlist srcs, std::string comp_key, std::string cache_dir, std::string compiler_bin, std::string secret, int64_t nw, std::string ts);
[[nodiscard]] AlVal xal_strip_trail_slashes(auto p);
[[nodiscard]] AlVal xal_split_segs(auto s);
[[nodiscard]] AlVal xal_abs_parent(auto cur);
[[nodiscard]] std::vector<AlVal> xal_pipe_fail(auto err);
[[nodiscard]] AlVal xal_run_miss_build_checked(auto user_paths, auto fstats, auto src_map, auto mkey, auto plan_path, auto manifest_path, auto out_elf, auto compiler_bin, auto comp_bytes, auto comp_key, auto compiler_label, auto secret, auto target, auto is_a64, auto cache_dir, auto nw, auto bss_size, auto t_tot0, auto t_scan0, auto stage_info, auto tc_mode);
[[nodiscard]] AlVal xal_build_manifest_private(std::string manifest_path, std::string out_elf, std::vector<AlVal> compiler, std::string cache_dir, XalIntpair wb_pair);
[[nodiscard]] bool xal_tgen_cap_spec_p(auto x);
[[nodiscard]] bool xal_tgen_bang_p(auto x);
[[nodiscard]] bool xal_tgen_all_bang_p(auto xs);
[[nodiscard]] bool xal_tgen_has_body_p(auto xs);
[[nodiscard]] bool xal_tgen_stub_p(auto st, std::string nm, int64_t ar);
[[nodiscard]] bool xal_tgen_has_rest_p(auto ps);
[[nodiscard]] bool xal_tgen_frees_p(auto xs);
[[nodiscard]] std::unordered_map<std::string, AlVal> xal_tgen_link_map_one(auto ls, std::unordered_map<std::string, AlVal> acc);
[[nodiscard]] std::vector<XalStranypair> xal_tgen_add_externs(std::vector<XalStranypair> exts, std::unordered_map<std::string, AlVal> lm);
[[nodiscard]] XalStrset xal_tgen_ext_names(std::vector<XalStranypair> exts, XalStrset acc);
[[nodiscard]] std::vector<XalStranypair> xal_tgen_add_externs_loop(XalStrlist ks, std::unordered_map<std::string, AlVal> lm, XalStrset have, std::vector<XalStranypair> acc);
[[nodiscard]] int64_t xal_stub_cap_list_mask(auto cs, int64_t acc);
[[nodiscard]] XalIntmap xal_xif_seed_impl_caps(XalStrlist names, XalVecmap smap, XalIntmap cmap);
[[nodiscard]] XalStrset xal_sig_stdlib_overrides(int64_t i, int64_t n, XalIdxvecmap imap, XalIntmap std_, XalStrset acc);
[[nodiscard]] XalStrset xal_sig_overrides_of(XalVeclist sigs, XalIntmap std_, XalStrset acc);
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xal_sig_override_sigs(XalStrlist names, XalVecmap smap, XalStrset ovr, XalStrset sovr, XalIntmap gmap, XalIntmap umap, XalIntmap cmap);
[[nodiscard]] std::tuple<AlVal, AlVal> xal_build_ext_target_manifest(std::string target, std::string manifest_path, std::string out_path, std::vector<AlVal> compiler, std::string cache_dir, XalIntpair wb_pair, int64_t t_tot0);
[[nodiscard]] bool xal_dbg_mode_p(std::string tc_mode);
[[nodiscard]] AlVal xal_build_linux_dbg_manifest(std::string target, std::string manifest_path, std::string out_elf, std::vector<AlVal> compiler, std::string cache_dir, XalIntpair wb_pair, int64_t t_tot0);

/// Fold an ASCII uppercase byte to lowercase during fast defmacro prescanning.
[[nodiscard]] int64_t xal_mac_tolower(int64_t c) {
  if ((c >= int64_t{65}) && (c <= int64_t{90})) {
    return al_fx_add(c, int64_t{32});
  } else {
    return c;
  }
}

/// Check whether a byte terminates a Lisp symbol token during defmacro prescanning.
[[nodiscard]] bool xal_mac_delim_p(int64_t c) {
  return ((c <= int64_t{32}) ||
    (c == int64_t{40}) ||
    (c == int64_t{41}) ||
    (c == int64_t{59}) ||
    (c == int64_t{34}) ||
    (c == int64_t{39}) ||
    (c == int64_t{44}) ||
    (c == int64_t{96}));
}

/// Skip from ';' to the end of the line during defmacro prescanning using vectorized byte search.
[[nodiscard]] int64_t xal_mac_skip_cmt(std::string s, int64_t i, int64_t n) {
  const auto nl = al_bytes_find_byte(s, i, int64_t{10});
  if (nl < int64_t{0}) {
    return n;
  } else {
    return nl;
  }
}

/// Skip a double-quoted string literal (respecting backslash escapes) during defmacro prescanning.
[[nodiscard]] int64_t xal_mac_skip_str(std::string s, int64_t i, int64_t n) {
  if (i >= n) {
    return n;
  } else {
    const auto c = al_at(s, i);
    if (c == int64_t{34}) {
      return al_fx_add(i, int64_t{1});
    } else if ((c == int64_t{92}) && (al_fx_add(i, int64_t{1}) < n)) {
      return xal_mac_skip_str(s, al_fx_add(i, int64_t{2}), n);
    } else {
      return xal_mac_skip_str(s, al_fx_add(i, int64_t{1}), n);
    }
  }
}

/// Test whether index i begins a delimiter-terminated case-insensitive 'defmacro' keyword.
[[nodiscard]] bool xal_mac_match_at_p(std::string s, int64_t i, int64_t n) {
  return ((al_fx_add(i, int64_t{8}) <= n) &&
    (xal_mac_tolower(al_at(s, i)) == int64_t{100}) &&
    (xal_mac_tolower(al_at(s, al_fx_add(i, int64_t{1}))) == int64_t{101}) &&
    (xal_mac_tolower(al_at(s, al_fx_add(i, int64_t{2}))) == int64_t{102}) &&
    (xal_mac_tolower(al_at(s, al_fx_add(i, int64_t{3}))) == int64_t{109}) &&
    (xal_mac_tolower(al_at(s, al_fx_add(i, int64_t{4}))) == int64_t{97}) &&
    (xal_mac_tolower(al_at(s, al_fx_add(i, int64_t{5}))) == int64_t{99}) &&
    (xal_mac_tolower(al_at(s, al_fx_add(i, int64_t{6}))) == int64_t{114}) &&
    (xal_mac_tolower(al_at(s, al_fx_add(i, int64_t{7}))) == int64_t{111}) &&
    ((al_fx_add(i, int64_t{8}) == n) || xal_mac_delim_p(al_at(s, al_fx_add(i, int64_t{8})))));
}

/// Decode a backslash escape inside a '|...|' escaped symbol during defmacro prescanning.
[[nodiscard]] int64_t xal_mac_bar_unesc(int64_t c) {
  if (c == int64_t{110}) {
    return int64_t{10};
  } else if (c == int64_t{116}) {
    return int64_t{9};
  } else if (c == int64_t{114}) {
    return int64_t{13};
  } else if (c == int64_t{34}) {
    return int64_t{34};
  } else if (c == int64_t{92}) {
    return int64_t{92};
  } else {
    return c;
  }
}

/// Return the expected lowercase ASCII byte at offset pos of 'defmacro'.
[[nodiscard]] int64_t xal_mac_defmacro_byte(int64_t pos) {
  if (pos == int64_t{0}) {
    return int64_t{100};
  } else if (pos == int64_t{1}) {
    return int64_t{101};
  } else if (pos == int64_t{2}) {
    return int64_t{102};
  } else if (pos == int64_t{3}) {
    return int64_t{109};
  } else if (pos == int64_t{4}) {
    return int64_t{97};
  } else if (pos == int64_t{5}) {
    return int64_t{99};
  } else if (pos == int64_t{6}) {
    return int64_t{114};
  } else if (pos == int64_t{7}) {
    return int64_t{111};
  } else {
    return int64_t{-1};
  }
}

/// Scan a '|...|' escaped symbol token to test whether its unescaped spelling is 'defmacro'.
[[nodiscard]] std::pair<bool, int64_t> xal_mac_scan_bar(std::string s, int64_t idx, int64_t n, int64_t pos, bool ok) {
  if (idx >= n) {
    return std::pair<bool, int64_t>{nullptr, n};
  } else {
    const auto c = al_at(s, idx);
    if (c == int64_t{124}) {
      return std::pair<bool, int64_t>{al_and(ok, [&]() -> AlVal { return (pos == int64_t{8}); }), al_fx_add(idx, int64_t{1})};
    } else if (c == int64_t{92}) {
      if (al_fx_add(idx, int64_t{1}) >= n) {
        return std::pair<bool, int64_t>{nullptr, n};
      } else {
        const auto uc = xal_mac_bar_unesc(al_at(s, al_fx_add(idx, int64_t{1})));
        const auto nok = al_and(
          ok,
          [&]() -> AlVal {
            return ((pos < int64_t{8}) && (xal_mac_tolower(uc) == xal_mac_defmacro_byte(pos)));
          }
        );
        return xal_mac_scan_bar(
          s,
          al_fx_add(idx, int64_t{2}),
          n,
          al_fx_add(pos, int64_t{1}),
          al_truthy(nok)
        );
      }
    } else {
      const auto nok = al_and(
        ok,
        [&]() -> AlVal {
          return ((pos < int64_t{8}) && (xal_mac_tolower(c) == xal_mac_defmacro_byte(pos)));
        }
      );
      return xal_mac_scan_bar(
        s,
        al_fx_add(idx, int64_t{1}),
        n,
        al_fx_add(pos, int64_t{1}),
        al_truthy(nok)
      );
    }
  }
}

/// Lexically scan source text (skipping comments and strings) for any plain or '|...|'-escaped defmacro.
[[nodiscard]] bool xal_may_have_defmacro_loop(std::string s, int64_t i, int64_t n, bool prev_delim) {
  if (i >= n) {
    return false;
  } else {
    const auto c = al_at(s, i);
    if (c == int64_t{59}) {
      return xal_may_have_defmacro_loop(s, xal_mac_skip_cmt(s, al_fx_add(i, int64_t{1}), n), n, true);
    } else if (c == int64_t{34}) {
      return xal_may_have_defmacro_loop(s, xal_mac_skip_str(s, al_fx_add(i, int64_t{1}), n), n, true);
    } else if (prev_delim && (c == int64_t{124})) {
      const auto res = xal_mac_scan_bar(s, al_fx_add(i, int64_t{1}), n, int64_t{0}, true);
      if (al_truthy(al_head(res))) {
        return true;
      } else {
        return xal_may_have_defmacro_loop(s, al_tail(res), n, true);
      }
    } else if (xal_mac_delim_p(c)) {
      return xal_may_have_defmacro_loop(s, al_fx_add(i, int64_t{1}), n, true);
    } else if (prev_delim && xal_mac_match_at_p(s, i, n)) {
      return true;
    } else {
      return xal_may_have_defmacro_loop(s, al_fx_add(i, int64_t{1}), n, false);
    }
  }
}

/// Rule out ordinary macro-free units with native byte search before the exact lexical scan.
/// A vertical bar keeps the slow path: escapes can spell defmacro without that byte substring.
// local
[[nodiscard]] bool xal_may_have_defmacro_p(std::optional<std::string> s) {
  return (al_truthy(s) &&
    ((al_bytes_find_byte(s, int64_t{0}, int64_t{124}) >= int64_t{0}) ||
      (al_string_find(al_string_downcase(s), "defmacro", int64_t{0}) >= int64_t{0})) &&
    al_truthy([&]() -> AlVal {
      const auto n = al_len(s);
      return xal_may_have_defmacro_loop((*s), xal_skip_shebang(s, n), n, true);
    }()));
}

/// Check all TOCTOU-verified manifest sources (reusing in-memory src-map when present) to see if any unit contains a defmacro.
// effects: (!fs-ro !try)
[[nodiscard]] std::tuple<AlVal, AlVal> xal_any_has_defmacro_loop_with(auto fstats, auto src_map) {
  if (al_is_null(fstats)) {
    return std::make_tuple(nullptr, nullptr);
  } else {
    const auto fs = al_head(fstats);
    const auto idx = al_at_c<0>(fs);
    const auto p = al_at_c<1>(fs);
    const auto h16 = al_at_c<4>(fs);
    const auto cached = al_if(al_truthy(src_map), [&]() { return al_get(src_map, idx); }, [&]() { return nullptr; });
    const auto src = al_or(cached, [&]() -> AlVal { return xal_read_matching_source(p, h16); });
    if (al_is_null(src)) {
      return std::make_tuple(nullptr, al_cat("Source changed during XAO build: ", p));
    } else if (xal_may_have_defmacro_p(src)) {
      return std::make_tuple(true, nullptr);
    } else {
      return xal_any_has_defmacro_loop_with(al_tail(fstats), src_map);
    }
  }
}

/// Check all TOCTOU-verified manifest sources to see if any unit contains a defmacro.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xal_any_has_defmacro_loop(auto fstats) {
  return xal_any_has_defmacro_loop_with(fstats, nullptr);
}

/// Read every manifest unit source (reusing in-memory src-map when present, verified against scan-time SHA-256), returning digests and sources in order.
// effects: (!fs-ro !try)
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xal_package_unit_srcs_loop_with(XalVeclist fstats, auto src_map, XalStrlist shas_rev, XalStrlist srcs_rev) {
  if (al_is_null(fstats)) {
    return std::make_tuple(al_reverse(shas_rev), al_reverse(srcs_rev), nullptr);
  } else {
    const auto fs = al_head(fstats);
    const auto idx = al_at_c<0>(fs);
    const auto p = al_at_c<1>(fs);
    const auto h16 = al_at_c<4>(fs);
    const auto cached = al_if(al_truthy(src_map), [&]() { return al_get(src_map, idx); }, [&]() { return nullptr; });
    const auto src = al_or(cached, [&]() -> AlVal { return xal_read_matching_source(p, h16); });
    if (al_is_null(src)) {
      return std::make_tuple(nullptr, nullptr, al_cat("Source changed during XAO build: ", p));
    } else {
      return xal_package_unit_srcs_loop_with(
        al_tail(fstats),
        src_map,
        al_cons(h16, shas_rev),
        al_cons(src, srcs_rev)
      );
    }
  }
}

/// Read every manifest unit source (verified against its scan-time SHA-256), returning the digests and sources in order.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xal_package_unit_srcs_loop(XalVeclist fstats, XalStrlist shas_rev, XalStrlist srcs_rev) {
  return xal_package_unit_srcs_loop_with(fstats, nullptr, shas_rev, srcs_rev);
}

/// Extract all lowercase macro names defined inside parsed XAO macro prelude items, returning nil on non-standard items.
[[nodiscard]] AlVal xal_prelude_macro_names_loop(auto items, auto acc) {
  if (al_is_null(items)) {
    return acc;
  } else {
    const auto it = al_head(items);
    if (al_is_pair(it) && al_is_sym(al_head(it))) {
      const auto tag = al_string_downcase(al_str(al_head(it)));
      if (al_equal(tag, "xao-pre-item") &&
        al_is_pair(al_tail(it)) &&
        al_is_pair(al_tail(al_tail(it))) &&
        al_is_null(al_tail(al_tail(al_tail(it))))) {
        const auto form = al_nth(int64_t{2}, it);
        if (al_is_pair(form) &&
          al_is_sym(al_head(form)) &&
          al_equal(al_string_downcase(al_str(al_head(form))), "defmacro") &&
          al_is_pair(al_tail(form)) &&
          al_is_sym(al_nth(int64_t{1}, form))) {
          return xal_prelude_macro_names_loop(
            al_tail(items),
            al_put(acc, al_string_downcase(al_str(al_nth(int64_t{1}, form))), true)
          );
        } else {
          return xal_prelude_macro_names_loop(al_tail(items), acc);
        }
      } else if (al_equal(tag, "xao-pre-alias") ||
        (al_equal(tag, "xao-pre-types") &&
          al_is_pair(al_tail(it)) &&
          al_is_null(al_tail(al_tail(it)))) ||
        (al_equal(tag, "xao-pre-mods") &&
          al_is_pair(al_tail(it)) &&
          al_is_null(al_tail(al_tail(it))))) {
        return xal_prelude_macro_names_loop(al_tail(items), acc);
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// Parse cached macro prelude text into a lowercase macro-name set, or return nil to force conservative full expansion.
// effects: !try
[[nodiscard]] AlVal xal_prelude_macro_names(auto pre_txt) {
  const auto pr = xal_dup_parse(pre_txt);
  if (al_truthy(al_head(pr))) {
    return xal_prelude_macro_names_loop(al_tail(pr), AlMap{});
  } else {
    return nullptr;
  }
}

/// Conservatively scan a unit's source for defmacro/module/import/__xam_*/escapes/control bytes or any macro name in pmset.
[[nodiscard]] AlVal xal_unit_needs_mexp_loop(auto s, auto i, auto n, auto pmset) {
  if (i >= n) {
    return nullptr;
  } else {
    const auto c = al_at(s, i);
    if ((c == int64_t{32}) || (c == int64_t{10}) || (c == int64_t{9}) || (c == int64_t{13})) {
      return xal_unit_needs_mexp_loop(s, al_bytes_skip_ws(s, al_fx_add(i, int64_t{1})), n, pmset);
    } else if (c < int64_t{32}) {
      return true;
    } else if (c == int64_t{59}) {
      return xal_unit_needs_mexp_loop(
        s,
        xal_mac_skip_cmt(
          al_narrow<std::string>(s),
          al_fx_add(i, int64_t{1}),
          al_narrow<int64_t>(n)
        ),
        n,
        pmset
      );
    } else if (c == int64_t{34}) {
      return xal_unit_needs_mexp_loop(
        s,
        xal_mac_skip_str(
          al_narrow<std::string>(s),
          al_fx_add(i, int64_t{1}),
          al_narrow<int64_t>(n)
        ),
        n,
        pmset
      );
    } else if ((c == int64_t{124}) || (c == int64_t{92})) {
      return true;
    } else if (al_truthy(xal_prescan_delim_p(c))) {
      return xal_unit_needs_mexp_loop(s, al_fx_add(i, int64_t{1}), n, pmset);
    } else {
      const auto e = xal_prescan_atom_end(s, i, n);
      if ((e < n) &&
        ((al_at(s, e) == int64_t{124}) ||
          (al_at(s, e) == int64_t{92}) ||
          ((al_at(s, e) < int64_t{32}) &&
            (!((al_at(s, e) == int64_t{9}) ||
              (al_at(s, e) == int64_t{10}) ||
              (al_at(s, e) == int64_t{13})))))) {
        return true;
      } else {
        const auto tok = al_string_downcase(al_sub(s, i, e));
        const auto tl = al_len(tok);
        if (al_equal(tok, "defmacro") || al_equal(tok, "module") || al_equal(tok, "import")) {
          return true;
        } else if ((tl >= int64_t{6}) && al_string_eq_at(tok, int64_t{0}, "__xam_")) {
          return true;
        } else if (al_has(pmset, tok)) {
          return true;
        } else {
          return xal_unit_needs_mexp_loop(s, e, n, pmset);
        }
      }
    }
  }
}

/// Return true if a unit may require xa-xao-expand-unit against prelude macro set pmset (nil pmset forces conservative true).
[[nodiscard]] AlVal xal_unit_needs_mexp_p(auto src, auto pmset) {
  if (al_is_null(pmset) || al_is_null(src)) {
    return true;
  } else {
    const auto n = al_len(src);
    return xal_unit_needs_mexp_loop(src, xal_skip_shebang(src, n), n, pmset);
  }
}

/// Compute the content-addressed cache path ('xme_<sha256>.xme') for one macro-expanded unit using narrow keys.
[[nodiscard]] std::string xal_xme_path_narrow(std::string cache_dir, std::string comp_key, int64_t idx, std::string src_sha, std::string types_sha, std::string mac_sha, std::string mods_sha) {
  return xal_path_join(
    cache_dir,
    al_cat("xme_", xal_sha256_multi_hex(al_list(comp_key, "xme6", al_str(idx), src_sha, types_sha, mac_sha, mods_sha)), ".xme")
  );
}

/// Index `(mname exps typs nullaries macs)` entries of `(xao-pre-mods (...))` into `lowercase-mname -> formatted-entry`.
[[nodiscard]] AlVal xal_index_pre_mod_entries(auto ents, auto acc) {
  if (!al_is_pair(ents)) {
    return acc;
  } else {
    const auto e = al_head(ents);
    return xal_index_pre_mod_entries(
      al_tail(ents),
      al_if((al_is_pair(e) && al_is_str(al_head(e))), [&]() { return al_put(acc, al_string_downcase(al_head(e)), al_format_sexp(e)); }, [&]() { return acc; })
    );
  }
}

/// Partition parsed macro prelude forms into `(types-sha mod-map all-mods-sha mac-items-sha)` for narrow `.xme` keys.
[[nodiscard]] AlVal xal_split_prelude_parts(auto items, auto types_sha, auto mod_map, auto all_mods_sha, auto mac_acc) {
  if (!al_is_pair(items)) {
    return std::vector<AlVal>{
      types_sha,
      mod_map,
      all_mods_sha,
      xal_sha256_multi_hex(al_reverse(mac_acc)),
    };
  } else {
    const auto it = al_head(items);
    if (al_is_pair(it) && al_is_sym(al_head(it))) {
      const auto tag = al_string_downcase(al_str(al_head(it)));
      if (al_equal(tag, "xao-pre-types") &&
        al_is_pair(al_tail(it)) &&
        al_is_null(al_tail(al_tail(it)))) {
        return xal_split_prelude_parts(
          al_tail(items),
          xal_sha256_hex(al_format_sexp(it)),
          mod_map,
          all_mods_sha,
          mac_acc
        );
      } else if (al_equal(tag, "xao-pre-mods") &&
        al_is_pair(al_tail(it)) &&
        al_is_null(al_tail(al_tail(it)))) {
        return xal_split_prelude_parts(
          al_tail(items),
          types_sha,
          xal_index_pre_mod_entries(al_head(al_tail(it)), mod_map),
          xal_sha256_hex(al_format_sexp(it)),
          mac_acc
        );
      } else {
        return xal_split_prelude_parts(
          al_tail(items),
          types_sha,
          mod_map,
          all_mods_sha,
          al_cons(al_format_sexp(it), mac_acc)
        );
      }
    } else {
      return xal_split_prelude_parts(
        al_tail(items),
        types_sha,
        mod_map,
        all_mods_sha,
        al_cons(al_format_sexp(it), mac_acc)
      );
    }
  }
}

/// Parse `pre-txt` into its narrow-key prelude components; falls back cleanly to hashing full `pre-txt` if unparsable.
// effects: !try
[[nodiscard]] std::vector<AlVal> xal_split_prelude(std::string pre_txt, std::string pre_sha) {
  const auto pr = xal_dup_parse(pre_txt);
  if (al_truthy(al_head(pr))) {
    return xal_split_prelude_parts(al_tail(pr), "", AlMap{}, "", nullptr);
  } else {
    return std::vector<AlVal>{pre_sha, AlMap{}, pre_sha, pre_sha};
  }
}

/// Scan a unit's source for `(module ...)`, `(import M ...)`, and `M/...` references to modules in `mod-map`.
/// Returns `(values has-mod-imp ref-set conservative-p)`.
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xal_unit_mod_refs_loop(std::string s, int64_t i, int64_t n, std::unordered_map<std::string, std::string> mod_map, bool after_lp, bool want_imp, bool has_mi, XalStrset refs) {
  if (i >= n) {
    return std::make_tuple(has_mi, refs, nullptr);
  } else {
    const auto c = al_at(s, i);
    if ((c == int64_t{32}) || (c == int64_t{10}) || (c == int64_t{9}) || (c == int64_t{13})) {
      return xal_unit_mod_refs_loop(
        s,
        al_bytes_skip_ws(s, al_fx_add(i, int64_t{1})),
        n,
        mod_map,
        after_lp,
        want_imp,
        has_mi,
        refs
      );
    } else if (c < int64_t{32}) {
      return std::make_tuple(true, refs, true);
    } else if (c == int64_t{59}) {
      return xal_unit_mod_refs_loop(
        s,
        xal_mac_skip_cmt(s, al_fx_add(i, int64_t{1}), n),
        n,
        mod_map,
        after_lp,
        want_imp,
        has_mi,
        refs
      );
    } else if (c == int64_t{34}) {
      return xal_unit_mod_refs_loop(
        s,
        xal_mac_skip_str(s, al_fx_add(i, int64_t{1}), n),
        n,
        mod_map,
        false,
        false,
        has_mi,
        refs
      );
    } else if ((c == int64_t{124}) || (c == int64_t{92})) {
      return std::make_tuple(true, refs, true);
    } else if (c == int64_t{40}) {
      return xal_unit_mod_refs_loop(
        s,
        al_fx_add(i, int64_t{1}),
        n,
        mod_map,
        true,
        false,
        has_mi,
        refs
      );
    } else if (al_truthy(xal_prescan_delim_p(c))) {
      return xal_unit_mod_refs_loop(
        s,
        al_fx_add(i, int64_t{1}),
        n,
        mod_map,
        false,
        false,
        has_mi,
        refs
      );
    } else {
      const auto e = xal_prescan_atom_end(s, i, n);
      if ((e < n) &&
        ((al_at(s, e) == int64_t{124}) ||
          (al_at(s, e) == int64_t{92}) ||
          ((al_at(s, e) < int64_t{32}) &&
            (!((al_at(s, e) == int64_t{9}) ||
              (al_at(s, e) == int64_t{10}) ||
              (al_at(s, e) == int64_t{13})))))) {
        return std::make_tuple(true, refs, true);
      } else {
        const auto tok = al_string_downcase(al_sub(s, i, e));
        const auto sl = al_string_find(tok, "/", int64_t{0});
        const auto pfx = al_if((sl > int64_t{0}), [&]() { return al_sub(tok, int64_t{0}, sl); }, [&]() { return ""; });
        const auto refs1 = al_if(want_imp, [&]() { return al_put(refs, tok, true); }, [&]() { return refs; });
        const auto refs2 = al_if(((sl > int64_t{0}) && al_has(mod_map, pfx)), [&]() { return al_put(refs1, pfx, true); }, [&]() { return refs1; });
        const auto is_imp = al_and(after_lp, [&]() -> AlVal { return al_equal(tok, "import"); });
        const auto is_mod = al_and(after_lp, [&]() -> AlVal { return al_equal(tok, "module"); });
        return xal_unit_mod_refs_loop(
          s,
          e,
          n,
          mod_map,
          false,
          al_truthy(is_imp),
          (has_mi || al_truthy(is_imp) || al_truthy(is_mod)),
          refs2
        );
      }
    }
  }
}

/// Compute narrow `(values unit-types-sha unit-mods-sha)` for one unit against `pre-parts`.
[[nodiscard]] std::tuple<AlVal, AlVal> xal_unit_narrow_pre_shas(std::string src, std::vector<AlVal> pre_parts) {
  const auto types_sha = al_at_c<0>(pre_parts);
  const auto mod_map = al_at_c<1>(pre_parts);
  const auto all_mods_sha = al_at_c<2>(pre_parts);
  const auto n = al_len(src);
  const auto [has_mi, refs, cons_p] = xal_unit_mod_refs_loop(
    src,
    xal_skip_shebang(src, n),
    n,
    mod_map,
    false,
    false,
    false,
    AlMap{}
  );
  if (!al_truthy(has_mi)) {
    return std::make_tuple("", "");
  } else if (al_truthy(cons_p)) {
    return std::make_tuple(types_sha, all_mods_sha);
  } else {
    const auto ks = xal_sort_str_list(al_map_keys(refs));
    const auto ms = xal_ref_mod_entries_loop(ks, mod_map, nullptr);
    return std::make_tuple(types_sha, al_if(al_is_null(ms), [&]() { return ""; }, [&]() { return xal_sha256_multi_hex(ms); }));
  }
}

/// Collect deterministic `"mname:entry"` strings for sorted referenced module names `ks`.
[[nodiscard]] XalStrlist xal_ref_mod_entries_loop(XalStrlist ks, std::unordered_map<std::string, std::string> mod_map, XalStrlist acc) {
  if (al_is_null(ks)) {
    return al_reverse(acc);
  } else {
    const auto k = al_head(ks);
    return xal_ref_mod_entries_loop(
      al_tail(ks),
      mod_map,
      al_cons(al_cat(k, ":", al_map_get_or(mod_map, k, "")), acc)
    );
  }
}

/// Probe HMAC-authenticated .xme expanded units (keyed narrowly on imported module sigs + macro items, skipping provably no-op units) and enqueue parallel 'mexp' jobs for misses.
// effects: (!fs-ro !try)
[[nodiscard]] std::tuple<AlVal, AlVal> xal_xme_collect_loop(XalVeclist fstats, XalStrlist src_shas, XalStrlist srcs, auto pmset, std::string pre_path, std::string pre_sha, std::vector<AlVal> pre_parts, std::string comp_key, std::string cache_dir, std::string compiler_bin, std::string secret, XalStrset queued, XalVeclist jobs_rev, std::vector<AlVal> entries_rev) {
  if (al_is_null(fstats)) {
    return std::make_tuple(al_reverse(jobs_rev), al_reverse(entries_rev));
  } else {
    const auto fs = al_head(fstats);
    const auto idx = al_at_c<0>(fs);
    const auto p = al_at_c<1>(fs);
    const auto sz = al_at_c<2>(fs);
    const auto h16 = al_at_c<4>(fs);
    const auto src_sha = al_head(src_shas);
    const auto src = al_head(srcs);
    if (!(al_truthy(xal_unit_needs_mexp_p(src, pmset)))) {
      return xal_xme_collect_loop(
        al_tail(fstats),
        al_tail(src_shas),
        al_tail(srcs),
        pmset,
        pre_path,
        pre_sha,
        pre_parts,
        comp_key,
        cache_dir,
        compiler_bin,
        secret,
        queued,
        jobs_rev,
        al_cons(al_cons(nullptr, fs), entries_rev)
      );
    } else {
      const auto [u_types_sha, u_mods_sha] = xal_unit_narrow_pre_shas(src, pre_parts);
      const auto xp = xal_xme_path_narrow(
        cache_dir,
        comp_key,
        idx,
        src_sha,
        u_types_sha,
        al_at_c<3>(pre_parts),
        u_mods_sha
      );
      const auto need = ((!(al_has(queued, xp))) && (!(al_truthy(xal_authentic_p(secret, xp)))));
      const auto queued2 = al_if(al_truthy(need), [&]() { return al_put(queued, xp, true); }, [&]() { return queued; });
      const auto jobs2 = [&]() -> AlVal {
        if (al_truthy(need)) {
          return al_cons(std::vector<AlVal>{
            al_sym("mexp"),
            compiler_bin,
            p,
            pre_path,
            std::vector<AlVal>{cache_dir, idx, h16, src_sha, pre_sha, comp_key},
            xp,
            sz,
            secret,
          }, jobs_rev);
        } else {
          return jobs_rev;
        }
      }();
      return xal_xme_collect_loop(
        al_tail(fstats),
        al_tail(src_shas),
        al_tail(srcs),
        pmset,
        pre_path,
        pre_sha,
        pre_parts,
        comp_key,
        cache_dir,
        compiler_bin,
        secret,
        queued2,
        jobs2,
        al_cons(al_cons(true, xp), entries_rev)
      );
    }
  }
}

/// Authenticate and hash cached .xme expanded units while collecting per-unit wave-defined macro and unqualified
/// import owners from each authenticated `.xme` header and passing skipped no-op unit fstats through directly.
// effects: (!fs-ro !try)
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal, AlVal, AlVal> xal_xme_load_fstats(std::vector<AlVal> entries, std::string secret, int64_t idx, XalStrlist paths_rev, XalVeclist fstats_rev, std::unordered_map<std::string, int64_t> mowners, std::unordered_map<std::string, int64_t> iowners) {
  if (al_list_empty(entries)) {
    return std::make_tuple(al_reverse(paths_rev), al_reverse(fstats_rev), mowners, iowners, nullptr);
  } else {
    const auto ent = al_head(entries);
    if (al_is_null(al_head(ent))) {
      const auto fs = al_tail(ent);
      return xal_xme_load_fstats(
        al_tail(entries),
        secret,
        al_fx_add(idx, int64_t{1}),
        al_cons(al_at_c<1>(fs), paths_rev),
        al_cons(fs, fstats_rev),
        mowners,
        iowners
      );
    } else {
      const auto xp = al_tail(ent);
      const auto txt = xal_read_authentic(secret, xp);
      if (al_is_null(txt)) {
        return std::make_tuple(nullptr, nullptr, AlMap{}, AlMap{}, al_cat("Cannot read cached macro expansion: ", xp));
      } else {
        const auto meta = xal_parse_xme_meta(txt);
        if (al_is_null(meta)) {
          return std::make_tuple(nullptr, nullptr, AlMap{}, AlMap{}, al_cat("Malformed cached macro expansion metadata: ", xp));
        } else {
          return xal_xme_load_fstats(
            al_tail(entries),
            secret,
            al_fx_add(idx, int64_t{1}),
            al_cons(xp, paths_rev),
            al_cons(std::vector<AlVal>{idx, xp, al_len(txt), int64_t{0}, xal_hash16(txt)}, fstats_rev),
            xal_put_owner(al_head(meta), idx, mowners),
            xal_put_owner(al_tail(meta), idx, iowners)
          );
        }
      }
    }
  }
}

/// Compute the per-unit prelude slice cache path (`xpu_<sha256>.xpu`), mixing unit index only when `defmacro` may appear.
[[nodiscard]] std::string xal_upre_path(std::string cache_dir, std::string comp_key, int64_t idx, std::string src_sha, bool may_mac) {
  const auto parts = al_if(may_mac, [&]() { return al_list(comp_key, "xpu4", al_str(idx), src_sha); }, [&]() { return al_list(comp_key, "xpu4", src_sha); });
  return xal_path_join(cache_dir, al_cat("xpu_", xal_sha256_multi_hex(parts), ".xpu"));
}

/// Validate and parse one cached `(xao-unit-pre types mods has-exp self-items need-full pub-defs ext-refs)` record.
// effects: !try
[[nodiscard]] AlVal xal_parse_upre(std::string txt) {
  const auto r = al_try_parse_lisp(txt);
  if (al_eq(al_at_c<0>(r), al_sym("ok")) &&
    al_is_pair(al_at_c<1>(r)) &&
    al_is_null(al_tail(al_at_c<1>(r)))) {
    const auto f = al_head(al_at_c<1>(r));
    if (al_is_pair(f) &&
      al_truthy(xal_xif_proper_list_p(f)) &&
      (xal_list_len(f) == int64_t{8}) &&
      al_is_sym(al_head(f)) &&
      al_equal(al_string_downcase(al_str(al_head(f))), "xao-unit-pre")) {
      return f;
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Clean up temporary files created by a failed or aborted `'upre` job.
// effects: !fs
[[nodiscard]] AlVal xal_cleanup_upre_tmps(std::vector<AlVal> job, std::string ts) {
  const auto meta = al_at_c<4>(job);
  const auto cdir = al_at_c<0>(meta);
  const auto idx = al_at_c<1>(meta);
  const auto suffix = al_cat("p", al_str(idx), "_", ts, ".aln");
  (void)(al_sys_unlink(xal_path_join(cdir, al_cat(".tmp_upresrc_", suffix))));
  (void)(al_sys_unlink(xal_path_join(cdir, al_cat(".tmp_upreout_", suffix))));
  return xal_cleanup_atomic_tmps(al_at_c<5>(job), al_cat("upre", al_str(idx)), ts);
}

/// Execute a `'upre` job: verify source, run `xa-xao-unit-prelude-slice`, validate, and HMAC-cache `.xpu`.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xal_exec_upre_job_nt(std::vector<AlVal> job, std::string ts) {
  const auto comp = al_at_c<1>(job);
  const auto src_path = al_at_c<2>(job);
  const auto meta = al_at_c<4>(job);
  const auto out = al_at_c<5>(job);
  const auto secret = al_at_c<7>(job);
  const auto cdir = al_at_c<0>(meta);
  const auto idx = al_at_c<1>(meta);
  const auto src_h16 = al_at_c<2>(meta);
  const auto src_sha = al_at_c<3>(meta);
  const auto source = xal_read_matching_source_notry(src_path, src_h16);
  const auto suffix = al_cat("p", al_str(idx), "_", ts, ".aln");
  const auto src_tmp = xal_path_join(cdir, al_cat(".tmp_upresrc_", suffix));
  const auto out_tmp = xal_path_join(cdir, al_cat(".tmp_upreout_", suffix));
  if (al_is_null(source) || (!(al_equal(xal_sha256_hex(source), src_sha)))) {
    return al_cat("Source changed during XAO build: ", src_path);
  } else {
    (void)(bytes_write_file(source, src_tmp, int64_t{420}));
    const auto res = al_sys_exec(al_list(
      comp,
      "--call",
      "xa-xao-unit-prelude-slice",
      "--aln-file-arg",
      src_tmp,
      "--arg",
      al_str(idx),
      "--format-program",
      "--out",
      out_tmp
    ), "");
    const auto rc = al_head(res);
    (void)(al_sys_unlink(src_tmp));
    if (!(rc == int64_t{0})) {
      (void)(al_sys_unlink(out_tmp));
      if (al_truthy(xal_xao6_missing_err_p(al_head(al_tail(res)), al_nth(int64_t{2}, res)))) {
        return "__xal_upre_unsupported__";
      } else {
        return al_bytes_concat(al_list(
          "Compiler failed for ",
          src_path,
          " (prelude slice, rc=",
          al_str(rc),
          "):\nstdout: ",
          xal_tail_str(al_head(al_tail(res)), int64_t{800}),
          "\nstderr: ",
          xal_tail_str(al_nth(int64_t{2}, res), int64_t{800})
        ));
      }
    } else {
      const auto st = al_sys_stat(out_tmp);
      if (al_is_null(st) || (al_head(st) <= int64_t{0})) {
        (void)(al_sys_unlink(out_tmp));
        return al_cat("Compiler produced empty prelude slice for ", src_path);
      } else {
        const auto txt = al_read_file(out_tmp);
        (void)(al_sys_unlink(out_tmp));
        if (al_is_null(xal_parse_upre(txt))) {
          return al_cat("Compiler produced malformed prelude slice for ", src_path);
        } else if (al_truthy(xal_atomic_write_auth_ts(
          secret,
          txt,
          out,
          int64_t{420},
          al_cat("upre", al_str(idx)),
          ts
        ))) {
          return nullptr;
        } else {
          return al_cat("Failed writing prelude slice for ", src_path);
        }
      }
    }
  }
}

/// Probe cached per-unit `.xpu` slices and queue parallel `'upre` jobs for misses.
// effects: (!fs-ro !try)
[[nodiscard]] std::tuple<AlVal, AlVal> xal_upre_collect_loop(XalVeclist fstats, XalStrlist src_shas, XalStrlist srcs, std::string comp_key, std::string cache_dir, std::string compiler_bin, std::string secret, XalStrset queued, XalVeclist jobs_rev, std::vector<AlVal> entries_rev) {
  if (al_is_null(fstats)) {
    return std::make_tuple(al_reverse(jobs_rev), al_reverse(entries_rev));
  } else {
    const auto fs = al_head(fstats);
    const auto idx = al_at_c<0>(fs);
    const auto p = al_at_c<1>(fs);
    const auto sz = al_at_c<2>(fs);
    const auto h16 = al_at_c<4>(fs);
    const auto src_sha = al_head(src_shas);
    const auto src = al_head(srcs);
    const auto xp = xal_upre_path(cache_dir, comp_key, idx, src_sha, xal_may_have_defmacro_p(src));
    const auto hit = xal_read_authentic(secret, xp);
    if (al_truthy(hit)) {
      return xal_upre_collect_loop(
        al_tail(fstats),
        al_tail(src_shas),
        al_tail(srcs),
        comp_key,
        cache_dir,
        compiler_bin,
        secret,
        queued,
        jobs_rev,
        al_cons(al_cons(al_sym("hit"), hit), entries_rev)
      );
    } else {
      const auto need = (!(al_has(queued, xp)));
      const auto queued2 = al_if(al_truthy(need), [&]() { return al_put(queued, xp, true); }, [&]() { return queued; });
      const auto jobs2 = [&]() -> AlVal {
        if (al_truthy(need)) {
          return al_cons(std::vector<AlVal>{
            al_sym("upre"),
            compiler_bin,
            p,
            nullptr,
            std::vector<AlVal>{cache_dir, idx, h16, src_sha},
            xp,
            sz,
            secret,
          }, jobs_rev);
        } else {
          return jobs_rev;
        }
      }();
      return xal_upre_collect_loop(
        al_tail(fstats),
        al_tail(src_shas),
        al_tail(srcs),
        comp_key,
        cache_dir,
        compiler_bin,
        secret,
        queued2,
        jobs2,
        al_cons(al_cons(al_sym("miss"), xp), entries_rev)
      );
    }
  }
}

/// Merge `(name arity)` type pairs into `tmap` (last definition wins, matching `xa-xao-prescan-types`).
[[nodiscard]] AlVal xal_upre_merge_types(auto ts, auto tmap) {
  if (!al_is_pair(ts)) {
    return tmap;
  } else {
    const auto e = al_head(ts);
    const auto nm = al_if((al_is_pair(e) && al_is_str(al_head(e))), [&]() { return al_string_downcase(al_head(e)); }, [&]() { return ""; });
    return xal_upre_merge_types(
      al_tail(ts),
      al_if((al_len(nm) == int64_t{0}), [&]() { return tmap; }, [&]() { return al_put(tmap, nm, e); })
    );
  }
}

/// Convert a merged type-entry map into a deterministically sorted list of `(name arity)` pairs.
[[nodiscard]] AlVal xal_upre_types_list(XalStrlist ks, auto tmap, auto acc) {
  if (al_is_null(ks)) {
    return al_reverse(acc);
  } else {
    return xal_upre_types_list(al_tail(ks), tmap, al_cons(al_get(tmap, al_head(ks)), acc));
  }
}

/// Insert a list of lowercase symbol names into a set map.
[[nodiscard]] AlVal xal_upre_put_strs(auto xs, auto acc) {
  if (!al_is_pair(xs)) {
    return acc;
  } else {
    return xal_upre_put_strs(
      al_tail(xs),
      al_if(al_is_str(al_head(xs)), [&]() { return al_put(acc, al_string_downcase(al_head(xs)), true); }, [&]() { return acc; })
    );
  }
}

/// Insert qualified `mname/exp` names for each module's export list into `pub-set`.
[[nodiscard]] AlVal xal_upre_put_mod_pubs(auto ms, auto pub_set) {
  if (!al_is_pair(ms)) {
    return pub_set;
  } else {
    const auto e = al_head(ms);
    const auto mnm = al_if((al_is_pair(e) && al_is_str(al_head(e))), [&]() { return al_string_downcase(al_head(e)); }, [&]() { return ""; });
    const auto exps = al_if((al_is_pair(e) && al_is_pair(al_tail(e))), [&]() { return al_head(al_tail(e)); }, [&]() { return nullptr; });
    return xal_upre_put_mod_pubs(
      al_tail(ms),
      al_if((al_len(mnm) == int64_t{0}), [&]() { return pub_set; }, [&]() { return xal_upre_put_mod_exps(mnm, exps, pub_set); })
    );
  }
}

/// Insert `mnm/exp` and `@t:mnm/exp` entries for one module's export list into `pub-set`.
[[nodiscard]] AlVal xal_upre_put_mod_exps(std::string mnm, auto exps, auto pub_set) {
  if (!al_is_pair(exps)) {
    return pub_set;
  } else {
    return xal_upre_put_mod_exps(
      mnm,
      al_tail(exps),
      [&]() -> AlVal {
        if (al_is_str(al_head(exps))) {
          const auto q = al_cat(mnm, "/", al_string_downcase(al_head(exps)));
          return al_put(al_put(pub_set, q, true), al_cat("@t:", q), true);
        } else {
          return pub_set;
        }
      }()
    );
  }
}

/// Return true if any external macro reference in `refs` matches a public definition in `pub-set`.
[[nodiscard]] bool xal_upre_refs_hit_pub_p(XalStrlist refs, auto pub_set) {
  if (al_is_null(refs)) {
    return false;
  } else if (al_has(pub_set, al_head(refs))) {
    return true;
  } else {
    return xal_upre_refs_hit_pub_p(al_tail(refs), pub_set);
  }
}

/// Merge `(mname exps typs nullaries macs)` entries from one unit slice, rejecting duplicate module names.
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xal_upre_merge_mods(auto ms, auto seen, auto acc_rev) {
  if (!al_is_pair(ms)) {
    return std::make_tuple(seen, acc_rev, nullptr);
  } else {
    const auto e = al_head(ms);
    const auto nm = al_if((al_is_pair(e) && al_is_str(al_head(e))), [&]() { return al_string_downcase(al_head(e)); }, [&]() { return ""; });
    if (al_len(nm) == int64_t{0}) {
      return xal_upre_merge_mods(al_tail(ms), seen, acc_rev);
    } else if (al_has(seen, nm)) {
      return std::make_tuple(seen, acc_rev, al_cat("Module error: duplicate module ", nm));
    } else {
      return xal_upre_merge_mods(al_tail(ms), al_put(seen, nm, true), al_cons(e, acc_rev));
    }
  }
}

/// Merge self-contained `xao-pre-item`/`xao-pre-alias` items, flagging duplicate exported macro names as `dup-p`.
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xal_upre_merge_items(auto items, auto mseen, auto acc_rev, auto dup_p) {
  if (!al_is_pair(items)) {
    return std::make_tuple(mseen, acc_rev, dup_p);
  } else {
    const auto it = al_head(items);
    const auto is_mac = al_and(
      al_is_pair(it),
      [&]() -> AlVal {
        return al_and(
          al_is_sym(al_head(it)),
          [&]() -> AlVal {
            return al_and(
              al_equal(al_string_downcase(al_str(al_head(it))), "xao-pre-item"),
              [&]() -> AlVal {
                return al_and(
                  al_is_pair(al_tail(it)),
                  [&]() -> AlVal {
                    return al_and(
                      al_is_pair(al_tail(al_tail(it))),
                      [&]() -> AlVal {
                        return [&]() -> AlVal {
                          const auto fm = al_nth(int64_t{2}, it);
                          return (al_is_pair(fm) &&
                            al_is_sym(al_head(fm)) &&
                            al_equal(al_string_downcase(al_str(al_head(fm))), "defmacro") &&
                            al_is_pair(al_tail(fm)) &&
                            al_is_sym(al_nth(int64_t{1}, fm)));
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
    const auto mnm = al_if(al_truthy(is_mac), [&]() { return al_string_downcase(al_str(al_nth(int64_t{1}, al_nth(int64_t{2}, it)))); }, [&]() { return ""; });
    if (al_truthy(is_mac) && al_has(mseen, mnm)) {
      return xal_upre_merge_items(al_tail(items), mseen, al_cons(it, acc_rev), true);
    } else {
      return xal_upre_merge_items(
        al_tail(items),
        al_if(al_truthy(is_mac), [&]() { return al_put(mseen, mnm, true); }, [&]() { return mseen; }),
        al_cons(it, acc_rev),
        dup_p
      );
    }
  }
}

/// Format a list of S-expressions separated by newlines.
[[nodiscard]] std::string xal_format_sexp_lines(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    return xal_format_sexp_lines(
      al_tail(xs),
      al_cons("\n", al_cons(al_format_sexp(al_head(xs)), acc))
    );
  }
}

/// Load and merge all cached `.xpu` slices; returns `(values status pre-txt err)` where status is `'priv-only`, `'empty`, `'ok`, or `'full`.
/// Falls back to `'full` whenever any unit's exported macro references a symbol publicly defined by any manifest unit.
// effects: (!fs-ro !try)
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xal_upre_load_merge(auto entries, auto secret, auto tmap, auto mseen, auto mods_rev, auto macseen, auto items_rev, auto pub_set, auto ext_set, auto has_exp, auto need_full) {
  if (al_is_null(entries)) {
    const auto types_list = al_if((al_len(tmap) == int64_t{0}), [&]() { return nullptr; }, [&]() { return xal_upre_types_list(xal_sort_str_list(al_map_keys(tmap)), tmap, nullptr); });
    const auto hit_pub = xal_upre_refs_hit_pub_p(al_map_keys(ext_set), pub_set);
    if (al_truthy(need_full) || al_truthy(hit_pub)) {
      return std::make_tuple(al_sym("full"), "", nullptr);
    } else if (!al_truthy(has_exp)) {
      const auto i1 = al_if(al_is_null(mods_rev), [&]() { return nullptr; }, [&]() { return al_list(al_list(al_sym("xao-pre-mods"), al_reverse(mods_rev))); });
      const auto i2 = al_if(al_is_null(types_list), [&]() { return i1; }, [&]() { return al_cons(al_list(al_sym("xao-pre-types"), types_list), i1); });
      if (al_list_empty(i2)) {
        return std::make_tuple(al_sym("empty"), "", nullptr);
      } else {
        return std::make_tuple(al_sym("priv-only"), xal_format_sexp_lines(i2, nullptr), nullptr);
      }
    } else {
      const auto i0 = al_reverse(items_rev);
      const auto i1 = al_if(al_is_null(mods_rev), [&]() { return i0; }, [&]() { return al_cons(al_list(al_sym("xao-pre-mods"), al_reverse(mods_rev)), i0); });
      const auto i2 = al_if(al_is_null(types_list), [&]() { return i1; }, [&]() { return al_cons(al_list(al_sym("xao-pre-types"), types_list), i1); });
      return std::make_tuple(al_sym("ok"), xal_format_sexp_lines(i2, nullptr), nullptr);
    }
  } else {
    const auto ent = al_head(entries);
    const auto txt = al_if(al_eq(al_head(ent), al_sym("hit")), [&]() { return al_tail(ent); }, [&]() { return xal_read_authentic(secret, al_tail(ent)); });
    if (al_is_null(txt)) {
      return std::make_tuple(al_sym("full"), "", al_cat("Cannot read cached prelude slice: ", al_if(al_eq(al_head(ent), al_sym("hit")), [&]() { return "<hit>"; }, [&]() { return al_tail(ent); })));
    } else {
      const auto f = xal_parse_upre(txt);
      if (al_is_null(f)) {
        return std::make_tuple(al_sym("full"), "", "Malformed cached prelude slice");
      } else {
        const auto tmap2 = xal_upre_merge_types(al_nth(int64_t{1}, f), tmap);
        const auto [mseen2, mods2, merr] = xal_upre_merge_mods(al_nth(int64_t{2}, f), mseen, mods_rev);
        if (al_truthy(merr)) {
          return std::make_tuple(al_sym("full"), "", merr);
        } else {
          const auto [macseen2, items2, dup_p] = xal_upre_merge_items(al_nth(int64_t{4}, f), macseen, items_rev, nullptr);
          const auto pub2 = xal_upre_put_mod_pubs(
            al_nth(int64_t{2}, f),
            xal_upre_put_strs(al_nth(int64_t{6}, f), pub_set)
          );
          const auto ext2 = xal_upre_put_strs(al_nth(int64_t{7}, f), ext_set);
          return xal_upre_load_merge(
            al_tail(entries),
            secret,
            tmap2,
            mseen2,
            mods2,
            macseen2,
            items2,
            pub2,
            ext2,
            al_or(has_exp, [&]() -> AlVal { return (!(al_is_null(al_nth(int64_t{3}, f)))); }),
            al_or(
              need_full,
              [&]() -> AlVal {
                return al_or((!(al_is_null(al_nth(int64_t{5}, f)))), [&]() -> AlVal { return dup_p; });
              }
            )
          );
        }
      }
    }
  }
}

/// When any manifest file has a defmacro, build or assemble the prelude from cached per-unit slices (falling back to
/// whole-manifest extraction only when exported macros reference manifest-defined helpers/overrides or macro generators)
/// and expand affected units in parallel (.xme).
// effects: (!io !fs !exec !actors !try)
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal, AlVal, AlVal, AlVal, AlVal> xal_prepare_macro_fstats_with(auto user_paths, auto fstats, auto src_map, auto comp_key, auto cache_dir, auto compiler_bin, auto secret, auto nw) {
  const auto [has_mac, herr] = xal_any_has_defmacro_loop_with(fstats, src_map);
  if (al_truthy(herr)) {
    return std::make_tuple(nullptr, nullptr, nullptr, "", AlMap{}, AlMap{}, herr);
  } else if (al_is_null(has_mac)) {
    return std::make_tuple(user_paths, fstats, src_map, "", AlMap{}, AlMap{}, nullptr);
  } else {
    const auto [src_shas, srcs, cerr] = xal_package_unit_srcs_loop_with(
      al_narrow<XalVeclist>(fstats),
      src_map,
      nullptr,
      nullptr
    );
    if (al_truthy(cerr)) {
      return std::make_tuple(nullptr, nullptr, nullptr, "", AlMap{}, AlMap{}, cerr);
    } else {
      const auto ts = al_str(al_sys_time_ns());
      const auto [ujobs, uentries] = xal_upre_collect_loop(
        al_narrow<XalVeclist>(fstats),
        src_shas,
        srcs,
        al_narrow<std::string>(comp_key),
        al_narrow<std::string>(cache_dir),
        al_narrow<std::string>(compiler_bin),
        al_narrow<std::string>(secret),
        AlMap{},
        nullptr,
        {}
      );
      const auto uerr = xal_run_compile_jobs(ujobs, nw);
      if (al_truthy(uerr) && al_equal(uerr, "__xal_upre_unsupported__")) {
        const auto [eff_p, eff_f, pre_txt, xme_m, xme_i, err] = xal_prepare_macro_fstats_full(
          al_narrow<XalStrlist>(user_paths),
          al_narrow<XalVeclist>(fstats),
          src_shas,
          srcs,
          al_narrow<std::string>(comp_key),
          al_narrow<std::string>(cache_dir),
          al_narrow<std::string>(compiler_bin),
          al_narrow<std::string>(secret),
          al_narrow<int64_t>(nw),
          ts
        );
        return std::make_tuple(eff_p, eff_f, al_if((al_len(pre_txt) == int64_t{0}), [&]() { return src_map; }, [&]() { return nullptr; }), pre_txt, xme_m, xme_i, err);
      } else if (al_truthy(uerr)) {
        return std::make_tuple(nullptr, nullptr, nullptr, "", AlMap{}, AlMap{}, uerr);
      } else {
        const auto [ust, pre_txt, merr] = xal_upre_load_merge(
          uentries,
          secret,
          AlMap{},
          AlMap{},
          nullptr,
          AlMap{},
          nullptr,
          AlMap{},
          AlMap{},
          nullptr,
          nullptr
        );
        if (al_truthy(merr)) {
          return std::make_tuple(nullptr, nullptr, nullptr, "", AlMap{}, AlMap{}, merr);
        } else if (al_eq(ust, al_sym("empty"))) {
          return std::make_tuple(user_paths, fstats, src_map, "", AlMap{}, AlMap{}, nullptr);
        } else if (al_eq(ust, al_sym("ok")) || al_eq(ust, al_sym("priv-only"))) {
          const auto [eff_p, eff_f, pt, xme_m, xme_i, err] = xal_macro_fstats_from_prelude(
            pre_txt,
            al_narrow<XalStrlist>(user_paths),
            al_narrow<XalVeclist>(fstats),
            src_shas,
            srcs,
            al_narrow<std::string>(comp_key),
            al_narrow<std::string>(cache_dir),
            al_narrow<std::string>(compiler_bin),
            al_narrow<std::string>(secret),
            al_narrow<int64_t>(nw),
            ts
          );
          return std::make_tuple(eff_p, eff_f, nullptr, pt, xme_m, xme_i, err);
        } else {
          const auto [eff_p, eff_f, pt, xme_m, xme_i, err] = xal_prepare_macro_fstats_full(
            al_narrow<XalStrlist>(user_paths),
            al_narrow<XalVeclist>(fstats),
            src_shas,
            srcs,
            al_narrow<std::string>(comp_key),
            al_narrow<std::string>(cache_dir),
            al_narrow<std::string>(compiler_bin),
            al_narrow<std::string>(secret),
            al_narrow<int64_t>(nw),
            ts
          );
          return std::make_tuple(eff_p, eff_f, al_if((al_len(pt) == int64_t{0}), [&]() { return src_map; }, [&]() { return nullptr; }), pt, xme_m, xme_i, err);
        }
      }
    }
  }
}

/// Path of the authenticated memo of the macro prelude extracted from one exact ordered list of unit sources: the
/// extraction is a pure function of the compiler and those sources, so a plan miss over unchanged sources (warm objects)
/// skips re-parsing every unit in a compiler process.
[[nodiscard]] std::string xal_prelude_memo_path(std::string cache_dir, std::string comp_key, XalStrlist src_shas) {
  return xal_path_join(
    cache_dir,
    al_cat("xmq_", xal_sha256_multi_hex(al_cons(comp_key, al_cons("xmpq1", src_shas))), ".xmq")
  );
}

/// Package the unit sources (one quoted string per unit, in manifest order) as the macro-prelude extractor's input.
[[nodiscard]] std::string xal_package_all_src(XalStrlist srcs, XalStrlist acc) {
  if (al_is_null(srcs)) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    return xal_package_all_src(
      al_tail(srcs),
      al_cons("\n", al_cons(al_format_sexp(al_head(srcs)), acc))
    );
  }
}

/// Run the compiler's whole-manifest macro-prelude extraction over the packaged unit sources, returning
/// (values prelude-text nil) or (values nil error).
// effects: (!fs !exec !try)
[[nodiscard]] std::tuple<AlVal, AlVal> xal_extract_macro_prelude(XalStrlist srcs, std::string compiler_bin, std::string cache_dir, std::string ts) {
  const auto all_tmp = xal_path_join(cache_dir, al_cat(".tmp_mall_", ts, ".aln"));
  const auto pre_tmp = xal_path_join(cache_dir, al_cat(".tmp_mpre_out_", ts, ".aln"));
  const auto wr = al_try([=]() -> AlVal {
    return bytes_write_file(xal_package_all_src(srcs, nullptr), all_tmp, int64_t{420});
  });
  if (!(al_eq(al_at_c<0>(wr), al_sym("ok")))) {
    (void)(al_sys_unlink(all_tmp));
    return std::make_tuple(nullptr, al_cat("Failed writing macro prelude input: ", al_at_c<1>(wr)));
  } else {
    const auto res = al_sys_exec(al_list(
      compiler_bin,
      "--call",
      "xa-xao-macro-prelude-srcs",
      "--aln-file-arg",
      all_tmp,
      "--format-program",
      "--out",
      pre_tmp
    ), "");
    const auto rc = al_head(res);
    (void)(al_sys_unlink(all_tmp));
    if (!(rc == int64_t{0})) {
      (void)(al_sys_unlink(pre_tmp));
      return std::make_tuple(nullptr, al_bytes_concat(al_list(
        "Compiler failed extracting manifest macro prelude (rc=",
        al_str(rc),
        "):\nstdout: ",
        xal_tail_str(al_head(al_tail(res)), int64_t{800}),
        "\nstderr: ",
        xal_tail_str(al_nth(int64_t{2}, res), int64_t{800})
      )));
    } else {
      const auto st = al_sys_stat(pre_tmp);
      if (al_is_null(st) || (al_head(st) < int64_t{0})) {
        (void)(al_sys_unlink(pre_tmp));
        return std::make_tuple(nullptr, "Compiler produced no macro prelude output");
      } else {
        const auto rd = [&]() -> AlVal {
          if (al_head(st) == int64_t{0}) {
            return std::vector<AlVal>{al_sym("ok"), ""};
          } else {
            return al_try([=]() -> AlVal {
              return al_read_file(pre_tmp);
            });
          }
        }();
        (void)(al_sys_unlink(pre_tmp));
        if (!(al_eq(al_at_c<0>(rd), al_sym("ok")))) {
          return std::make_tuple(nullptr, al_cat("Failed reading macro prelude output: ", al_at_c<1>(rd)));
        } else if (!(al_eq(al_at_c<0>(al_try_parse_lisp(al_at_c<1>(rd))), al_sym("ok")))) {
          return std::make_tuple(nullptr, "Compiler produced malformed manifest macro prelude");
        } else {
          return std::make_tuple(al_at_c<1>(rd), nullptr);
        }
      }
    }
  }
}

/// Cache the extracted prelude (.xmp) and expand only the units that use its macros (.xme), in parallel, using narrow per-unit keys.
// effects: (!io !fs !exec !actors !try)
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal, AlVal, AlVal, AlVal> xal_macro_fstats_from_prelude(std::string pre_txt, XalStrlist user_paths, XalVeclist fstats, XalStrlist src_shas, XalStrlist srcs, std::string comp_key, std::string cache_dir, std::string compiler_bin, std::string secret, int64_t nw, std::string ts) {
  if (al_len(pre_txt) == int64_t{0}) {
    return std::make_tuple(user_paths, fstats, "", AlMap{}, AlMap{}, nullptr);
  } else {
    const auto pre_sha = xal_sha256_multi_hex(al_list(comp_key, "xmac2", pre_txt));
    const auto pre_path = xal_path_join(cache_dir, al_cat("xmp_", pre_sha, ".xmp"));
    const auto existing_pre = xal_read_authentic(secret, pre_path);
    const auto pre_res = [&]() -> AlVal {
      if ((!al_is_null(existing_pre)) && al_equal(existing_pre, pre_txt)) {
        return std::vector<AlVal>{al_sym("ok"), true};
      } else {
        return al_try([=]() -> AlVal {
          return xal_atomic_write_auth_ts(secret, pre_txt, pre_path, int64_t{420}, "xmp", ts);
        });
      }
    }();
    if (!(al_eq(al_at_c<0>(pre_res), al_sym("ok")))) {
      (void)(xal_cleanup_atomic_tmps(pre_path, "xmp", ts));
      return std::make_tuple(nullptr, nullptr, "", AlMap{}, AlMap{}, al_cat("Failed writing macro prelude cache: ", pre_path, " (", al_at_c<1>(pre_res), ")"));
    } else if (!al_truthy(al_at_c<1>(pre_res))) {
      return std::make_tuple(nullptr, nullptr, "", AlMap{}, AlMap{}, al_cat("Failed writing macro prelude cache: ", pre_path));
    } else {
      const auto pmset = xal_prelude_macro_names(pre_txt);
      const auto pre_parts = xal_split_prelude(pre_txt, pre_sha);
      const auto [jobs, entries] = xal_xme_collect_loop(
        fstats,
        src_shas,
        srcs,
        pmset,
        pre_path,
        pre_sha,
        pre_parts,
        comp_key,
        cache_dir,
        compiler_bin,
        secret,
        AlMap{},
        nullptr,
        {}
      );
      const auto jerr = xal_run_compile_jobs(jobs, nw);
      if (al_truthy(jerr)) {
        return std::make_tuple(nullptr, nullptr, "", AlMap{}, AlMap{}, jerr);
      } else {
        const auto [eff_paths, eff_fstats, xme_m, xme_i, lerr] = xal_xme_load_fstats(entries, secret, int64_t{0}, nullptr, nullptr, {}, {});
        if (al_truthy(lerr)) {
          return std::make_tuple(nullptr, nullptr, "", AlMap{}, AlMap{}, lerr);
        } else {
          return std::make_tuple(eff_paths, eff_fstats, pre_txt, xme_m, xme_i, nullptr);
        }
      }
    }
  }
}

/// Fallback whole-manifest prelude extraction (used only when a unit has cross-unit macro helpers/generators).
// effects: (!io !fs !exec !actors !try)
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal, AlVal, AlVal, AlVal> xal_prepare_macro_fstats_full(XalStrlist user_paths, XalVeclist fstats, XalStrlist src_shas, XalStrlist srcs, std::string comp_key, std::string cache_dir, std::string compiler_bin, std::string secret, int64_t nw, std::string ts) {
  const auto memo_path = xal_prelude_memo_path(cache_dir, comp_key, src_shas);
  const auto memo = xal_read_authentic(secret, memo_path);
  if (!al_is_null(memo)) {
    return xal_macro_fstats_from_prelude(
      memo,
      user_paths,
      fstats,
      src_shas,
      srcs,
      comp_key,
      cache_dir,
      compiler_bin,
      secret,
      nw,
      ts
    );
  } else {
    const auto [pre_txt, perr] = xal_extract_macro_prelude(srcs, compiler_bin, cache_dir, ts);
    if (al_truthy(perr)) {
      return std::make_tuple(nullptr, nullptr, "", AlMap{}, AlMap{}, perr);
    } else {
      const auto mw = al_try([=]() -> AlVal {
        return xal_atomic_write_auth_ts(secret, pre_txt, memo_path, int64_t{420}, "xmq", ts);
      });
      if (al_eq(al_at_c<0>(mw), al_sym("ok")) && al_truthy(al_at_c<1>(mw))) {
        (void)(nullptr);
      } else {
        (void)(xal_cleanup_atomic_tmps(memo_path, "xmq", ts));
      }
      return xal_macro_fstats_from_prelude(
        pre_txt,
        user_paths,
        fstats,
        src_shas,
        srcs,
        comp_key,
        cache_dir,
        compiler_bin,
        secret,
        nw,
        ts
      );
    }
  }
}

/// When any manifest file has a defmacro, extract (or reuse per-unit slices) shared macro prelude (.xmp) and expand only
/// affected units in parallel (.xme).
// effects: (!io !fs !exec !actors !try)
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal, AlVal, AlVal, AlVal> xal_prepare_macro_fstats(XalStrlist user_paths, XalVeclist fstats, std::string comp_key, std::string cache_dir, std::string compiler_bin, std::string secret, int64_t nw) {
  const auto [eff_p, eff_f, _sm, pre_txt, xme_m, xme_i, err] = xal_prepare_macro_fstats_with(
    user_paths,
    fstats,
    nullptr,
    comp_key,
    cache_dir,
    compiler_bin,
    secret,
    nw
  );
  return std::make_tuple(eff_p, eff_f, pre_txt, xme_m, xme_i, err);
}

/// Compute each unit's obj-id, externs + XIF1 slice, and content cache key, keeping authenticated hit .xao2 bytes in raws-map and queuing parallel 'user' compile jobs for misses.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xal_plan_user_objs(auto orig_paths, auto paths, auto hashes, auto sizes, auto sums, auto idx, auto compiler_bin, auto compiler_key, auto cache_dir, auto secret, auto gmap, auto umap, auto cmap, auto mod_sig_map, auto global_decls_h16, auto ictx, auto tgt_tag, auto used_ids, auto x2paths_rev, auto jobs_rev, auto uhits, auto umisses, auto raws_map) {
  if (al_is_null(paths)) {
    return std::vector<AlVal>{
      al_reverse(x2paths_rev),
      al_reverse(jobs_rev),
      uhits,
      umisses,
      raws_map,
    };
  } else {
    const auto orig_path = al_head(orig_paths);
    const auto src_path = al_head(paths);
    const auto src_h16 = al_head(hashes);
    const auto src_sz = al_head(sizes);
    const auto sum = al_head(sums);
    const auto base_id = al_cat("o", xal_hash8(orig_path), "_");
    const auto obj_id = al_if(al_has(used_ids, base_id), [&]() { return al_cat(base_id, al_str(idx), "_"); }, [&]() { return base_id; });
    const auto nused = al_put(used_ids, obj_id, true);
    const auto cbin = al_at_c<5>(sum);
    const auto pbin = al_at_c<10>(sum);
    const auto ibin = al_at_c<6>(sum);
    const auto xms = xal_xif_mods_for(idx, cbin, pbin, ibin, ictx);
    const auto xcbin = al_if((al_len(al_at_c<2>(xms)) == int64_t{0}), [&]() { return cbin; }, [&]() { return al_cat(cbin, al_at_c<2>(xms)); });
    const auto exts_raw = [&]() -> AlVal {
      if (al_len(ibin) == int64_t{0}) {
        return xal_collect_externs_bin(xcbin, int64_t{0}, al_len(xcbin), gmap, umap, cmap, nullptr);
      } else {
        const auto self_sigs = xal_collect_tbin_set(al_at_c<4>(sum), int64_t{0}, al_len(al_at_c<4>(sum)), AlMap{});
        const XalUniqanymap em0 = xal_collect_externs_map(xcbin, int64_t{0}, al_len(xcbin), gmap, umap, cmap, AlMap{});
        const auto em1 = xal_collect_import_externs(ibin, int64_t{0}, al_len(ibin), mod_sig_map, self_sigs, em0);
        return xal_map_to_alist(al_map_keys(em1), em1, nullptr);
      }
    }();
    const auto selfrec = al_get(al_at_c<0>(ictx), idx);
    const auto exts = xal_sort_by_car_str(
      xal_xif_drop_self(
        xal_tgen_add_externs(exts_raw, al_at_c<3>(xms)),
        xal_xif_self_names(al_at_c<2>(selfrec), AlMap{}),
        nullptr
      )
    );
    const auto ext_bytes = al_cat(xal_format_externs(exts), xal_xif_items_with_pins(xal_xif_text_of(xms, xcbin, ictx), xal_xif_pin_for(ictx, idx)));
    const auto key_parts = al_if((al_len(global_decls_h16) == int64_t{0}), [&]() { return al_list(compiler_key, "xif5", obj_id, src_h16, ext_bytes); }, [&]() { return al_list(compiler_key, "xif5", obj_id, src_h16, ext_bytes, global_decls_h16); });
    const auto key16 = xal_hash16_multi(key_parts);
    const auto raw_stem = xal_strip_ext(xal_path_basename(orig_path));
    const auto stem = xal_safe_stem(raw_stem, al_cat("eng", al_str(idx)));
    const auto x2path = xal_path_join(cache_dir, al_cat(stem, "_", key16, ".xao2"));
    const auto raw_hit = xal_read_authentic(secret, x2path);
    if (al_truthy(raw_hit)) {
      return xal_plan_user_objs(
        al_tail(orig_paths),
        al_tail(paths),
        al_tail(hashes),
        al_tail(sizes),
        al_tail(sums),
        al_fx_add(idx, int64_t{1}),
        compiler_bin,
        compiler_key,
        cache_dir,
        secret,
        gmap,
        umap,
        cmap,
        mod_sig_map,
        global_decls_h16,
        ictx,
        tgt_tag,
        nused,
        al_cons(x2path, x2paths_rev),
        jobs_rev,
        al_fx_add(uhits, int64_t{1}),
        umisses,
        al_put(raws_map, x2path, raw_hit)
      );
    } else {
      const auto tc_mode = al_if(al_is_pair(tgt_tag), [&]() { return al_tail(tgt_tag); }, [&]() { return ""; });
      const auto real_tgt = al_if(al_is_pair(tgt_tag), [&]() { return al_head(tgt_tag); }, [&]() { return tgt_tag; });
      const auto job = std::vector<AlVal>{
        al_sym("user"),
        compiler_bin,
        src_path,
        obj_id,
        std::vector<AlVal>{
          stem,
          ext_bytes,
          cache_dir,
          idx,
          src_h16,
          orig_path,
          real_tgt,
          tc_mode,
        },
        x2path,
        src_sz,
        secret,
      };
      return xal_plan_user_objs(
        al_tail(orig_paths),
        al_tail(paths),
        al_tail(hashes),
        al_tail(sizes),
        al_tail(sums),
        al_fx_add(idx, int64_t{1}),
        compiler_bin,
        compiler_key,
        cache_dir,
        secret,
        gmap,
        umap,
        cmap,
        mod_sig_map,
        global_decls_h16,
        ictx,
        tgt_tag,
        nused,
        al_cons(x2path, x2paths_rev),
        al_cons(job, jobs_rev),
        uhits,
        al_fx_add(umisses, int64_t{1}),
        raws_map
      );
    }
  }
}

/// Plan all manifest user .xao2 objects using merged signatures, module index, global decl hash, and XIF1 context, returning hit raw bytes in raws-map.
// effects: (!fs-ro !try)
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal, AlVal, AlVal> xal_plan_all_objs(auto orig_paths, auto paths, auto hashes, auto sizes, auto sums, auto cfg, auto raws_map) {
  const auto gmap = al_at_c<3>(cfg);
  const auto umap = al_at_c<4>(cfg);
  const auto cmap = al_at_c<5>(cfg);
  const auto tgt_tag = al_vec_get_or(cfg, int64_t{8}, nullptr);
  const auto mod_sig_map = xal_build_mod_sig_map(sums, gmap, umap, cmap);
  const auto gdecls = xal_collect_global_decls_h16(sums, nullptr, nullptr);
  const auto r = xal_plan_user_objs(
    orig_paths,
    paths,
    hashes,
    sizes,
    sums,
    int64_t{0},
    al_at_c<0>(cfg),
    al_at_c<1>(cfg),
    al_at_c<2>(cfg),
    al_at_c<6>(cfg),
    gmap,
    umap,
    cmap,
    mod_sig_map,
    gdecls,
    al_at_c<7>(cfg),
    tgt_tag,
    AlMap{},
    nullptr,
    nullptr,
    int64_t{0},
    int64_t{0},
    raws_map
  );
  return std::make_tuple(al_at_c<0>(r), al_at_c<1>(r), al_at_c<2>(r), al_at_c<3>(r), al_at_c<4>(r));
}

/// Convert nanoseconds to rounded tenths of a millisecond for build timing summaries.
[[nodiscard]] int64_t xal_ns_to_ms10(int64_t ns) {
  return al_fx_div(al_fx_add(ns, int64_t{50000}), int64_t{100000});
}

/// Format tenths of a millisecond as '<whole>.<frac>'.
[[nodiscard]] std::string xal_fmt_ms10(int64_t ms10) {
  return al_cat(al_str(al_fx_div(ms10, int64_t{10})), ".", al_str(al_mod(ms10, int64_t{10})));
}

/// Clean up an unused preflight staging directory when a build aborts before ELF publication.
// effects: !exec
[[nodiscard]] AlVal xal_cleanup_stage_info(auto stage_info) {
  if (al_truthy(stage_info) && al_eq(al_at_c<0>(stage_info), al_sym("stage"))) {
    return xal_rm_empty_stage(al_at_c<1>(stage_info));
  } else {
    return nullptr;
  }
}

/// Abort a build: drop the preflight staging dir (if any) and return `(values nil err)`.
// local
// effects: !exec
[[nodiscard]] std::tuple<AlVal, AlVal> xal_fail_staged(auto stage_info, auto err) {
  (void)(xal_cleanup_stage_info(stage_info));
  return std::make_tuple(nullptr, err);
}

/// Shared load+link tail for both plan-hit fast path and full incremental build path
// effects: (!io !fs !exec !actors !try)
[[nodiscard]] std::tuple<AlVal, AlVal> xal_finish_build_staged(auto all_x2s, auto verified_raws, auto raws_map, auto meta, auto t_tot0, auto scan_ns, auto comp_ns, auto stage_info) {
  const auto out_elf = al_at_c<0>(meta);
  const auto manifest_path = al_at_c<1>(meta);
  const auto compiler_bin = al_at_c<2>(meta);
  const auto cache_dir = al_at_c<3>(meta);
  const auto n_user = al_at_c<4>(meta);
  const auto include_stdlib = al_at_c<5>(meta);
  const auto hits = al_at_c<6>(meta);
  const auto misses_tot = al_at_c<7>(meta);
  const auto uhits = al_at_c<8>(meta);
  const auto umisses = al_at_c<9>(meta);
  const auto rt_hit = al_at_c<10>(meta);
  const auto std_hit = al_at_c<11>(meta);
  const auto nw = al_at_c<12>(meta);
  const auto bss_size = al_at_c<13>(meta);
  const auto t_load0 = al_sys_time_ns();
  const auto eff_stage = al_if((al_truthy(stage_info) && al_eq(al_at_c<0>(stage_info), al_sym("priv"))), [&]() { return std::vector<AlVal>{al_sym("priv"), al_at_c<1>(stage_info), al_str(al_sys_time_ns())}; }, [&]() { return stage_info; });
  const auto [loaded, lerr] = xal_load_xao2_seq_map(al_at_c<14>(meta), all_x2s, verified_raws, raws_map, nullptr);
  if (al_truthy(lerr)) {
    return xal_fail_staged(stage_info, lerr);
  } else {
    const auto rt_obj = al_put(al_head(loaded), int64_t{2}, true);
    const auto all_objs = al_cons(rt_obj, al_tail(loaded));
    const auto load_ns = al_fx_sub(al_sys_time_ns(), t_load0);
    const auto t_link0 = al_sys_time_ns();
    const auto [lstats, lkerr] = xal_link_xao_objects_staged(all_objs, out_elf, bss_size, nw, eff_stage);
    if (al_truthy(lkerr)) {
      return xal_fail_staged(stage_info, lkerr);
    } else {
      const auto link_ns = al_fx_sub(al_sys_time_ns(), t_link0);
      const auto tot_ns = al_fx_sub(al_sys_time_ns(), t_tot0);
      return std::make_tuple(std::vector<AlVal>{
        out_elf,
        manifest_path,
        compiler_bin,
        cache_dir,
        xal_list_len(all_objs),
        n_user,
        include_stdlib,
        hits,
        misses_tot,
        uhits,
        umisses,
        rt_hit,
        std_hit,
        xal_ns_to_ms10(al_narrow<int64_t>(scan_ns)),
        xal_ns_to_ms10(al_narrow<int64_t>(comp_ns)),
        xal_ns_to_ms10(load_ns),
        xal_ns_to_ms10(link_ns),
        xal_ns_to_ms10(tot_ns),
        al_at_c<1>(lstats),
        al_at_c<2>(lstats),
        al_at_c<3>(lstats),
        al_at_c<5>(lstats),
        al_at_c<6>(lstats),
        al_at_c<7>(lstats),
        al_at_c<8>(lstats),
      }, nullptr);
    }
  }
}

/// Main incremental build entry: returns (values stats-vec err-or-nil)
/// Reap temp files orphaned by a killed link: ONLY regular, user-owned, non-symlink files named
/// `.tmp_*` directly inside the validated cache dir and older than ALIEN_XAO_TMP_AGE_MIN minutes
/// (default 60; a non-numeric value falls back to 60). Live links keep their temps younger than that.
[[nodiscard]] std::string xal_reap_stale_tmps_script() {
  return al_cat("age=${ALIEN_XAO_TMP_AGE_MIN:-60}; case \"$age\" in ''|*[!0-9]*) age=60;; esac; ", "if xp_bsd; then (cd -P -- \"$directory\" && /usr/bin/find . ! -name . -prune -type f -user \"$me\" ", "-name '.tmp_*' -mmin \"+$age\" -exec /bin/rm -f -- {} +) 2>/dev/null || true; else ", "/usr/bin/find \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 -type f -user \"$me\" ", "-name '.tmp_*' -mmin \"+$age\" -delete 2>/dev/null || true; fi; ");
}

/// Remove cache files of the pre-SHA-256 formats (exact names this tool used to generate, never produced by
/// the current formats): `_sigs_v1..v5.bin`, `_plan_v1.bin`, `<stem>_<16 hex>.xao2` (current objects carry a 64-hex
/// key, so the last `_` is followed by 64 hex digits and cannot match), `xif_<16 hex>.xif`, `xme_<16 hex>.xme`.
/// Every file this tool ever wrote carries an HMAC sidecar `<file>.mac`, so a name match alone is not enough: an
/// old-format file is removed ONLY together with its regular, user-owned, non-symlink sidecar (look-alike user files
/// without a sidecar stay), and an old-format sidecar whose data file is gone is removed as an orphan.
/// Regular, user-owned, non-symlink files directly inside the validated cache dir only.
[[nodiscard]] std::string xal_reap_old_format_script() {
  return al_cat("(if xp_bsd; then cd -P -- \"$directory\" || exit 1; set -- -E . ! -name . -prune -type f -user \"$me\"; else ", "set -- \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 -type f -user \"$me\" -regextype posix-extended; fi; ", "/usr/bin/find \"$@\" -regex '.*/(_sigs_v[1-5][.]bin|_plan_v1[.]bin|[^/]+_[0-9a-f]{16}[.]xao2|xif_[0-9a-f]{16}[.]xif|xme_[0-9a-f]{16}[.]xme)([.]mac)?' ", "-exec /bin/sh -c 'for f; do case \"$f\" in ", "*.mac) d=${f%.mac}; if [ ! -e \"$d\" ] && [ ! -L \"$d\" ]; then /bin/rm -f -- \"$f\"; fi;; ", "*) m=\"$f.mac\"; if [ -f \"$m\" ] && [ ! -L \"$m\" ] && [ -O \"$m\" ]; then /bin/rm -f -- \"$f\" \"$m\"; fi;; ", "esac; done' _ {} +) 2>/dev/null || true; ");
}

/// Return true if string `s` contains `rem` consecutive lowercase hex bytes starting at `i`.
[[nodiscard]] AlVal xal_hex_run_p(auto s, auto i, auto rem) {
  if (rem <= int64_t{0}) {
    return true;
  } else {
    const auto b = al_at(s, i);
    if (((b >= int64_t{48}) && (b <= int64_t{57})) || ((b >= int64_t{97}) && (b <= int64_t{102}))) {
      return xal_hex_run_p(s, al_fx_add(i, int64_t{1}), al_fx_sub(rem, int64_t{1}));
    } else {
      return nullptr;
    }
  }
}

/// Return true if `s` has `_<16 lowercase hex>` immediately before `end` (matching legacy 16-hex cache keys, not 64-hex SHA-256 keys).
[[nodiscard]] AlVal xal_legacy_hex16_before_p(auto s, auto end) {
  return al_and(
    (end >= int64_t{18}),
    [&]() -> AlVal {
      return al_and(
        (al_at(s, al_fx_sub(end, int64_t{17})) == int64_t{95}),
        [&]() -> AlVal {
          return xal_hex_run_p(s, al_fx_sub(end, int64_t{16}), int64_t{16});
        }
      );
    }
  );
}

/// Test whether a filename matches a pre-SHA-256 legacy cache file (_sigs_v1..5, _plan_v1, or _<16 hex>.{xao2,xif,xme}[.mac]).
[[nodiscard]] AlVal xal_may_be_legacy_entry_p(auto name) {
  const auto n = al_len(name);
  if ((n >= int64_t{12}) &&
    al_string_eq_at(name, int64_t{0}, "_sigs_v") &&
    (al_at_c<7>(name) >= int64_t{49}) &&
    (al_at_c<7>(name) <= int64_t{53})) {
    return true;
  } else if ((n >= int64_t{12}) && al_string_eq_at(name, int64_t{0}, "_plan_v1.bin")) {
    return true;
  } else if ((n >= int64_t{23}) && al_string_eq_at(name, al_fx_sub(n, int64_t{5}), ".xao2")) {
    return xal_legacy_hex16_before_p(name, al_fx_sub(n, int64_t{5}));
  } else if ((n >= int64_t{27}) && al_string_eq_at(name, al_fx_sub(n, int64_t{9}), ".xao2.mac")) {
    return xal_legacy_hex16_before_p(name, al_fx_sub(n, int64_t{9}));
  } else if ((n >= int64_t{22}) && al_string_eq_at(name, al_fx_sub(n, int64_t{4}), ".xif")) {
    return xal_legacy_hex16_before_p(name, al_fx_sub(n, int64_t{4}));
  } else if ((n >= int64_t{26}) && al_string_eq_at(name, al_fx_sub(n, int64_t{8}), ".xif.mac")) {
    return xal_legacy_hex16_before_p(name, al_fx_sub(n, int64_t{8}));
  } else if ((n >= int64_t{22}) && al_string_eq_at(name, al_fx_sub(n, int64_t{4}), ".xme")) {
    return xal_legacy_hex16_before_p(name, al_fx_sub(n, int64_t{4}));
  } else if ((n >= int64_t{26}) && al_string_eq_at(name, al_fx_sub(n, int64_t{8}), ".xme.mac")) {
    return xal_legacy_hex16_before_p(name, al_fx_sub(n, int64_t{8}));
  } else {
    return nullptr;
  }
}

/// Scan sys-readdir entries of a cache directory to decide whether stale-.tmp_ or legacy-format reaping is needed.
[[nodiscard]] std::tuple<AlVal, AlVal> xal_scan_reap_needs_loop(auto ents, auto need_tmp, auto need_old) {
  if (al_is_null(ents) || (al_truthy(need_tmp) && al_truthy(need_old))) {
    return std::make_tuple(need_tmp, need_old);
  } else {
    const auto nm = al_head(ents);
    const auto nt = al_or(
      need_tmp,
      [&]() -> AlVal {
        return ((al_len(nm) >= int64_t{5}) && al_string_eq_at(nm, int64_t{0}, ".tmp_"));
      }
    );
    const auto no = al_or(need_old, [&]() -> AlVal { return xal_may_be_legacy_entry_p(nm); });
    return xal_scan_reap_needs_loop(al_tail(ents), nt, no);
  }
}

/// Inspect a directory natively with sys-readdir to skip unnecessary reap find subprocesses on clean caches.
// effects: (!fs-ro !try)
[[nodiscard]] std::tuple<AlVal, AlVal> xal_cache_reap_needs(auto dir) {
  const auto rd = al_try([=]() -> AlVal {
    return sys_readdir(dir);
  });
  if (al_eq(al_at_c<0>(rd), al_sym("ok"))) {
    return xal_scan_reap_needs_loop(al_at_c<1>(rd), nullptr, nullptr);
  } else {
    return std::make_tuple(true, true);
  }
}

/// POSIX shell snippet verifying every direct child of $directory is a regular, user-owned, non-group/world-writable, nlink==1 file
/// using one batched stat call (<=200 entries) with automatic /usr/bin/find fallback for large directories or concurrent races.
[[nodiscard]] AlVal xal_check_cache_entries_script() {
  return al_cat("_ce_find() { if xp_bsd; then for _ce in \"$directory\"/* \"$directory\"/.[!.]* \"$directory\"/..?*; do ", "[ -e \"$_ce\" ] || [ -L \"$_ce\" ] || continue; _cs=$(st '%u %a %h %F' \"$_ce\") || return 1; _ce_check || return 1; done; return 0; fi; ", "bad=$(/usr/bin/find \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 \\( ! -type f -o ! -uid \"$me\" -o -perm /022 -o -links +1 \\) -print -quit); [ -z \"$bad\" ]; }; ", "_ce_check() ( _nl=$(printf '\\n_'); _nl=${_nl%_}; ", "set -f; IFS=$_nl; for _ln in $_cs; do ", "_eu=${_ln%% *}; _r=${_ln#* }; _ea=${_r%% *}; _r=${_r#* }; _eh=${_r%% *}; _ef=${_r#* }; ", "[ \"$_eu\" = \"$me\" ] && [ $((0$_ea & 022)) -eq 0 ] && [ \"$_eh\" = 1 ] && ", "{ [ \"$_ef\" = 'regular file' ] || [ \"$_ef\" = 'regular empty file' ]; } || exit 1; ", "done; ); ", "set --; _cnt=0; _over=0; for _e in \"$directory\"/* \"$directory\"/.[!.]* \"$directory\"/..?*; do ", "[ -e \"$_e\" ] || [ -L \"$_e\" ] || continue; _cnt=$((_cnt+1)); if [ \"$_cnt\" -gt 200 ]; then _over=1; break; fi; ", "set -- \"$@\" \"$_e\"; done; if [ \"$_over\" -eq 1 ]; then _ce_find; elif [ $# -gt 0 ]; then ", "if _cs=$(st '%u %a %h %F' \"$@\" 2>/dev/null); then _ce_check; else _ce_find; fi; fi; ");
}

/// Tail-recursively scan a string for disallowed ASCII control bytes (NUL..US or DEL).
[[nodiscard]] AlVal xal_has_bad_ctrl_loop(auto s, auto i, auto n) {
  if (i >= n) {
    return nullptr;
  } else if ((al_at(s, i) < int64_t{32}) || (al_at(s, i) == int64_t{127})) {
    return true;
  } else {
    return xal_has_bad_ctrl_loop(s, al_fx_add(i, int64_t{1}), n);
  }
}

/// Return true if a path contains unsafe ASCII control bytes.
[[nodiscard]] AlVal xal_has_bad_ctrl_p(auto s) {
  if (al_is_null(s)) {
    return nullptr;
  } else {
    return xal_has_bad_ctrl_loop(s, int64_t{0}, al_len(s));
  }
}

/// Check whether a path is non-empty and begins with '/'.
[[nodiscard]] AlVal xal_abs_path_p(auto p) {
  return ((!al_is_null(p)) && (al_len(p) > int64_t{0}) && (al_at_c<0>(p) == int64_t{47}));
}

/// Check whether a path segment list contains "." or ".." dot segments.
[[nodiscard]] AlVal xal_has_dot_seg_p(auto segs) {
  if (al_is_null(segs)) {
    return nullptr;
  } else if (al_equal(al_head(segs), ".") || al_equal(al_head(segs), "..")) {
    return true;
  } else {
    return xal_has_dot_seg_p(al_tail(segs));
  }
}

/// Check via sys-lstat whether a path entry itself is a symbolic link (S_IFLNK); an entry that cannot be probed
/// (EACCES, ENOTDIR, ELOOP) counts as one, so prefix walks over user-supplied cache paths fail closed.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xal_lstat_symlink_p(auto p) {
  const auto st = xal_lstat_or_err(p);
  return (al_eq(st, al_sym("err")) ||
    ((!al_is_null(st)) && ((al_nth(int64_t{2}, st) & int64_t{61440}) == int64_t{40960})));
}

/// Check via sys-stat whether a path exists and resolves to a directory.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xal_dir_p(auto p) {
  const auto st = xal_stat_quiet(p);
  return ((!al_is_null(st)) && (!(al_is_null(al_nth(int64_t{3}, st)))));
}

/// Compare needle bytes against haystack starting at byte offset pos.
[[nodiscard]] AlVal xal_match_at_loop(auto hay, auto pos, auto needle, auto j, auto nlen) {
  if (j >= nlen) {
    return true;
  } else if (al_at(hay, al_fx_add(pos, j)) == al_at(needle, j)) {
    return xal_match_at_loop(hay, pos, needle, al_fx_add(j, int64_t{1}), nlen);
  } else {
    return nullptr;
  }
}

/// Scan NUL-delimited KEY=VAL entries in /proc/self/environ for an exact variable name match.
[[nodiscard]] AlVal xal_proc_env_find_loop(auto buf, auto pos, auto n, auto name, auto nlen) {
  if (pos >= n) {
    return nullptr;
  } else {
    const auto nul = al_bytes_find_byte(buf, pos, int64_t{0});
    const auto end = al_if((nul < int64_t{0}), [&]() { return n; }, [&]() { return nul; });
    const auto elen = al_fx_sub(end, pos);
    if ((elen > nlen) &&
      (al_at(buf, al_fx_add(pos, nlen)) == int64_t{61}) &&
      al_truthy(xal_match_at_loop(buf, pos, name, int64_t{0}, nlen))) {
      return al_cons(true, al_sub(buf, al_fx_add(pos, al_fx_add(nlen, int64_t{1})), end));
    } else {
      return xal_proc_env_find_loop(buf, al_fx_add(end, int64_t{1}), n, name, nlen);
    }
  }
}

/// Look up an environment variable via /proc/self/environ without forking, falling back to /bin/sh if procfs is absent.
// effects: (!fs-ro !exec !try)
[[nodiscard]] AlVal xal_getenv(auto name) {
  const auto pr = al_try([=]() -> AlVal {
    return al_read_file("/proc/self/environ");
  });
  if (al_eq(al_at_c<0>(pr), al_sym("ok"))) {
    const auto buf = al_at_c<1>(pr);
    const auto hit = xal_proc_env_find_loop(buf, int64_t{0}, al_len(buf), name, al_len(name));
    if (al_is_null(hit)) {
      return nullptr;
    } else {
      return al_tail(hit);
    }
  } else {
    const auto sh_cmd = "case \"$1\" in ''|[!A-Za-z_]*|*[!A-Za-z0-9_]*) exit 2;; esac; eval \"if [ \\\"\\${$1+x}\\\" = x ]; then printf '%s' \\\"\\$$1\\\"; exit 0; else exit 1; fi\"";
    const auto ex = al_sys_exec(al_list("/bin/sh", "-c", sh_cmd, "_", name), "");
    if (al_nth(int64_t{0}, ex) == int64_t{0}) {
      return al_nth(int64_t{1}, ex);
    } else {
      return nullptr;
    }
  }
}

/// Read physical current working directory via sys-getcwd under xa-try, returning nil on failure.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xal_current_dir() {
  const auto r = al_try([=]() -> AlVal {
    return sys_getcwd();
  });
  if (al_eq(al_at_c<0>(r), al_sym("ok")) && al_truthy(xal_abs_path_p(al_at_c<1>(r)))) {
    return al_at_c<1>(r);
  } else {
    return nullptr;
  }
}

/// Iteratively resolve path segments via sys-lstat and sys-readlink up to 40 symlink hops (matching readlink -f);
/// a component that cannot be probed resolves to nil like a missing one.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xal_realpath_f_loop(auto cur, auto segs, auto hops, auto want_dir) {
  if (hops > int64_t{40}) {
    return nullptr;
  } else if (al_is_null(segs)) {
    if (al_truthy(want_dir) &&
      al_truthy([&]() -> AlVal {
        const auto st = xal_lstat_quiet(cur);
        return (al_is_null(st) || al_is_null(al_nth(int64_t{3}, st)));
      }())) {
      return nullptr;
    } else {
      return cur;
    }
  } else {
    const auto seg = al_head(segs);
    const auto rem = al_tail(segs);
    if (al_equal(seg, "") || al_equal(seg, ".")) {
      return xal_realpath_f_loop(cur, rem, hops, want_dir);
    } else if (al_equal(seg, "..")) {
      const auto cst = xal_lstat_quiet(cur);
      if (al_is_null(cst) || al_is_null(al_nth(int64_t{3}, cst))) {
        return nullptr;
      } else {
        return xal_realpath_f_loop(xal_abs_parent(cur), rem, hops, want_dir);
      }
    } else {
      const auto next = al_if(al_equal(cur, "/"), [&]() { return al_cat("/", seg); }, [&]() { return al_cat(cur, "/", seg); });
      const auto st = xal_lstat_quiet(next);
      if ((!al_is_null(st)) && ((al_nth(int64_t{2}, st) & int64_t{61440}) == int64_t{40960})) {
        const auto tgt = xal_readlink_quiet(next);
        if (al_is_null(tgt) || (al_len(tgt) == int64_t{0}) || al_truthy(xal_has_bad_ctrl_p(tgt))) {
          return nullptr;
        } else {
          const auto ttrail = ((al_len(tgt) > int64_t{1}) &&
            (al_at(tgt, al_fx_sub(al_len(tgt), int64_t{1})) == int64_t{47}));
          const auto nwant = al_if(al_is_null(rem), [&]() { return al_or(want_dir, [&]() -> AlVal { return ttrail; }); }, [&]() { return want_dir; });
          const auto tsegs = xal_split_segs(tgt);
          const auto base = al_if(al_truthy(xal_abs_path_p(tgt)), [&]() { return "/"; }, [&]() { return cur; });
          return xal_realpath_f_loop(base, al_append(tsegs, rem), al_fx_add(hops, int64_t{1}), nwant);
        }
      } else if (al_is_null(rem)) {
        if (al_truthy(want_dir) && (al_is_null(st) || al_is_null(al_nth(int64_t{3}, st)))) {
          return nullptr;
        } else {
          return next;
        }
      } else if ((!al_is_null(st)) && (!(al_is_null(al_nth(int64_t{3}, st))))) {
        return xal_realpath_f_loop(next, rem, hops, want_dir);
      } else {
        return nullptr;
      }
    }
  }
}

/// Resolve canonical absolute path via native syscalls without forking, or return nil on failure.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xal_realpath_f(auto path) {
  if (al_is_null(path) || (al_len(path) == int64_t{0}) || al_truthy(xal_has_bad_ctrl_p(path))) {
    return nullptr;
  } else {
    const auto want_dir = ((al_len(path) > int64_t{1}) &&
      (al_at(path, al_fx_sub(al_len(path), int64_t{1})) == int64_t{47}));
    const auto abs_p = [&]() -> AlVal {
      if (al_truthy(xal_abs_path_p(path))) {
        return path;
      } else {
        const auto cwd = xal_current_dir();
        if (al_is_null(cwd)) {
          return nullptr;
        } else {
          return xal_path_join(cwd, path);
        }
      }
    }();
    if (al_is_null(abs_p)) {
      return nullptr;
    } else {
      return xal_realpath_f_loop("/", xal_split_segs(abs_p), int64_t{0}, want_dir);
    }
  }
}

/// Return POSIX logical CWD ($PWD when valid existing dir resolving to physical CWD, else physical CWD) or nil.
// effects: (!fs-ro !exec !try)
[[nodiscard]] AlVal xal_logical_cwd() {
  const auto phys = xal_current_dir();
  if (al_is_null(phys)) {
    return nullptr;
  } else {
    const auto pwd_raw = xal_getenv("PWD");
    if ((!al_is_null(pwd_raw)) &&
      al_truthy(xal_abs_path_p(pwd_raw)) &&
      (!al_truthy(xal_has_bad_ctrl_p(pwd_raw)))) {
      const auto pwd_clean = xal_strip_trail_slashes(pwd_raw);
      if ((!al_truthy(xal_has_dot_seg_p(xal_split_segs(pwd_clean)))) &&
        al_truthy(xal_dir_p(pwd_clean)) &&
        al_equal(xal_realpath_f(pwd_clean), phys)) {
        return pwd_clean;
      } else {
        return phys;
      }
    } else {
      return phys;
    }
  }
}

/// Only the protected Apple /tmp and /var aliases can be crossed by a writable cache path.
// local
// effects: !exec
[[nodiscard]] bool xal_os_link_p(std::string path) {
  return ((al_equal(path, "/tmp") || al_equal(path, "/var")) &&
    (al_head(al_sys_exec(al_list("/bin/sh", "-c", al_cat(xal_bsd_host_script(), "os_lnk \"$1\""), "_", path), "")) == int64_t{0}));
}

/// Incrementally walk an absolute path's segments with a normalized prefix stack, lstat-checking every pushed component before any '..' can pop it.
// effects: (!fs-ro !exec !try)
[[nodiscard]] AlVal xal_walk_abs_symlink_stack(auto segs, auto stk) {
  if (al_is_null(segs)) {
    return nullptr;
  } else {
    const auto seg = al_head(segs);
    const auto rem = al_tail(segs);
    if (al_equal(seg, "") || al_equal(seg, ".")) {
      return xal_walk_abs_symlink_stack(rem, stk);
    } else if (al_equal(seg, "..")) {
      return xal_walk_abs_symlink_stack(
        rem,
        al_if(al_is_null(stk), [&]() { return nullptr; }, [&]() { return al_tail(stk); })
      );
    } else {
      const auto next = al_if(al_is_null(stk), [&]() { return al_cat("/", seg); }, [&]() { return al_cat(al_head(stk), "/", seg); });
      if (!al_truthy(xal_lstat_symlink_p(next))) {
        return xal_walk_abs_symlink_stack(rem, al_cons(next, stk));
      } else if (xal_os_link_p(next)) {
        return xal_walk_abs_symlink_stack(rem, al_list(al_cat("/private", next), "/private"));
      } else {
        return next;
      }
    }
  }
}

/// Check every incrementally-pushed prefix of an absolute path so ghost/../sym/.. traversal cannot bypass symlink checks.
// effects: (!fs-ro !exec !try)
[[nodiscard]] AlVal xal_check_abs_symlink_hit(auto abs_path) {
  return xal_walk_abs_symlink_stack(xal_split_segs(abs_path), nullptr);
}

/// Walk every prefix of a writable cache path (expanding logical $PWD for relative paths) and return the first symlink found.
// effects: (!fs-ro !exec !try)
[[nodiscard]] AlVal xal_path_symlink_hit(auto path) {
  if (al_is_null(path) || (al_len(path) == int64_t{0})) {
    return nullptr;
  } else if (al_truthy(xal_has_bad_ctrl_p(path))) {
    return path;
  } else {
    const auto p = xal_strip_trail_slashes(path);
    if (al_truthy(xal_abs_path_p(p))) {
      return xal_check_abs_symlink_hit(p);
    } else {
      const auto lcwd = xal_logical_cwd();
      if (al_is_null(lcwd)) {
        return path;
      } else {
        return xal_check_abs_symlink_hit(xal_path_join(lcwd, p));
      }
    }
  }
}

/// Verify symlink-free prefixes, ancestor ownership/permissions, and 0700 private cache directory integrity, then reap stale temps and legacy cache files.
// effects: (!fs-ro !exec !try)
[[nodiscard]] AlVal xal_prepare_cache_dir(auto path) {
  if (al_is_null(path) ||
    (al_len(path) == int64_t{0}) ||
    al_truthy(xal_has_bad_ctrl_p(path)) ||
    (!al_is_null(xal_path_symlink_hit(path)))) {
    return nullptr;
  } else {
    const auto cpath = xal_strip_trail_slashes(path);
    const auto lst = xal_lstat_or_err(cpath);
    if (al_eq(lst, al_sym("err")) ||
      (al_truthy(lst) && ((al_nth(int64_t{2}, lst) & int64_t{61440}) == int64_t{40960}))) {
      return nullptr;
    } else {
      const auto [need_tmp, need_old] = [&]() -> std::tuple<AlVal, AlVal> {
        if (al_truthy(lst) && al_truthy(al_nth(int64_t{3}, lst))) {
          return xal_cache_reap_needs(cpath);
        } else {
          return std::make_tuple(nullptr, nullptr);
        }
      }();
      const auto check = al_cat("set -eu; umask 077; LC_ALL=C; export LC_ALL; ", xal_bsd_host_script(), xal_bsd_stat_script(), xal_bsd_realpath_script(), xal_chk_pfx_script(), "chk_pfx \"$1\"; [ ! -L \"$1\" ]; directory=$(_rp_m \"$1\"); chk_pfx \"$directory\"; ", xal_sh_me_script(), xal_check_ancestors_script(), "[ -d \"$directory\" ] || _mkdir \"$directory\"; chk_pfx \"$directory\"; [ ! -L \"$directory\" ]; ", "_ds=$(st '%u %a' \"$directory\"); set -- $_ds; [ \"$1\" = \"$me\" ]; { [ \"$2\" = 700 ] || [ \"$2\" = 2700 ]; }; ", xal_check_cache_entries_script(), al_if(al_truthy(need_tmp), [&]() { return xal_reap_stale_tmps_script(); }, [&]() { return ""; }), al_if(al_truthy(need_old), [&]() { return xal_reap_old_format_script(); }, [&]() { return ""; }), "printf %s \"$directory\"");
      const auto res = al_sys_exec(al_list("/bin/sh", "-c", check, "_", cpath), "");
      if (al_head(res) == int64_t{0}) {
        return al_head(al_tail(res));
      } else {
        return nullptr;
      }
    }
  }
}

/// Strip trailing '/' bytes from a non-root path.
[[nodiscard]] AlVal xal_strip_trail_slashes_loop(auto p, auto hi) {
  if ((hi > int64_t{1}) && (al_at(p, al_fx_sub(hi, int64_t{1})) == int64_t{47})) {
    return xal_strip_trail_slashes_loop(p, al_fx_sub(hi, int64_t{1}));
  } else {
    return al_sub(p, int64_t{0}, hi);
  }
}

/// Return path with redundant trailing '/' characters removed while preserving "/".
[[nodiscard]] AlVal xal_strip_trail_slashes(auto p) {
  const auto n = al_len(p);
  if (n <= int64_t{1}) {
    return p;
  } else {
    return xal_strip_trail_slashes_loop(p, n);
  }
}

/// Tail-recursively split a POSIX path string on '/' into non-empty segments.
[[nodiscard]] AlVal xal_split_segs_loop(auto s, auto i, auto n, auto start, auto acc) {
  if (i >= n) {
    return al_reverse(al_if((i > start), [&]() { return al_cons(al_sub(s, start, i), acc); }, [&]() { return acc; }));
  } else if (al_at(s, i) == int64_t{47}) {
    const auto acc2 = al_if((i > start), [&]() { return al_cons(al_sub(s, start, i), acc); }, [&]() { return acc; });
    return xal_split_segs_loop(s, al_fx_add(i, int64_t{1}), n, al_fx_add(i, int64_t{1}), acc2);
  } else {
    return xal_split_segs_loop(s, al_fx_add(i, int64_t{1}), n, start, acc);
  }
}

/// Split a POSIX path on '/' into non-empty components.
[[nodiscard]] AlVal xal_split_segs(auto s) {
  return xal_split_segs_loop(s, int64_t{0}, al_len(s), int64_t{0}, nullptr);
}

/// Pop the last segment of an absolute canonical path, clamping at "/".
[[nodiscard]] AlVal xal_abs_parent(auto cur) {
  const auto n = al_len(cur);
  if (n <= int64_t{1}) {
    return "/";
  } else {
    const auto idx = xal_rfind_byte(cur, int64_t{47}, al_fx_sub(n, int64_t{1}));
    if (idx <= int64_t{0}) {
      return "/";
    } else {
      return al_sub(cur, int64_t{0}, idx);
    }
  }
}

/// Walk canonical path segments via sys-lstat and sys-readlink (up to 40 symlink hops), matching realpath -m; a
/// component that cannot be probed (EACCES, ENOTDIR, ELOOP) yields nil, so callers take the /bin/sh fallback.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xal_realpath_m_loop(auto cur, auto segs, auto hops) {
  if (hops > int64_t{40}) {
    return nullptr;
  } else if (al_is_null(segs)) {
    return cur;
  } else {
    const auto seg = al_head(segs);
    const auto rem = al_tail(segs);
    if (al_equal(seg, "") || al_equal(seg, ".")) {
      return xal_realpath_m_loop(cur, rem, hops);
    } else if (al_equal(seg, "..")) {
      return xal_realpath_m_loop(xal_abs_parent(cur), rem, hops);
    } else {
      const auto next_p = al_if(al_equal(cur, "/"), [&]() { return al_cat("/", seg); }, [&]() { return al_cat(cur, "/", seg); });
      const auto st = xal_lstat_or_err(next_p);
      if (al_eq(st, al_sym("err"))) {
        return nullptr;
      } else if ((!al_is_null(st)) && ((al_nth(int64_t{2}, st) & int64_t{61440}) == int64_t{40960})) {
        const auto target = xal_readlink_quiet(next_p);
        if (al_is_null(target) ||
          (al_len(target) == int64_t{0}) ||
          al_truthy(xal_has_nul_p(target, int64_t{0}, al_len(target)))) {
          return nullptr;
        } else {
          const auto base = al_if((al_at_c<0>(target) == int64_t{47}), [&]() { return "/"; }, [&]() { return cur; });
          return xal_realpath_m_loop(
            base,
            al_append(xal_split_segs(target), rem),
            al_fx_add(hops, int64_t{1})
          );
        }
      } else {
        return xal_realpath_m_loop(next_p, rem, hops);
      }
    }
  }
}

/// Canonicalize path using native syscalls without forking (matching realpath -m), returning nil on symlink loop, NUL,
/// an unreadable working directory, or a component that cannot be probed.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xal_realpath_missing(auto path) {
  if (al_is_null(path) ||
    (al_len(path) == int64_t{0}) ||
    al_truthy(xal_has_nul_p(path, int64_t{0}, al_len(path)))) {
    return nullptr;
  } else {
    const auto abs_p = [&]() -> AlVal {
      if (al_at_c<0>(path) == int64_t{47}) {
        return path;
      } else {
        const auto cwd = xal_current_dir();
        if (al_is_null(cwd) || (al_len(cwd) == int64_t{0})) {
          return nullptr;
        } else if (al_equal(cwd, "/")) {
          return al_cat("/", path);
        } else {
          return al_cat(cwd, "/", path);
        }
      }
    }();
    if (al_is_null(abs_p)) {
      return nullptr;
    } else {
      return xal_realpath_m_loop("/", xal_split_segs(abs_p), int64_t{0});
    }
  }
}

/// Natively compute (values out_r out_p out_d) matching xal-sh-resolve-out-script without forking.
// effects: (!fs-ro !try)
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xal_resolve_out_native(auto out) {
  if (al_is_null(out) || (al_len(out) == int64_t{0})) {
    return std::make_tuple(nullptr, nullptr, nullptr);
  } else {
    const auto out_r = xal_realpath_missing(out);
    if (al_is_null(out_r)) {
      return std::make_tuple(nullptr, nullptr, nullptr);
    } else {
      const auto tpath = xal_strip_trail_slashes(out);
      const auto tn = al_len(tpath);
      const auto sl = xal_rfind_byte(tpath, int64_t{47}, al_fx_sub(tn, int64_t{1}));
      if (al_equal(tpath, "/")) {
        return std::make_tuple(out_r, "/", "/");
      } else if (sl >= int64_t{0}) {
        const auto d = al_if((sl == int64_t{0}), [&]() { return "/"; }, [&]() { return al_sub(tpath, int64_t{0}, sl); });
        const auto b = al_sub(tpath, al_fx_add(sl, int64_t{1}), tn);
        const auto out_p = xal_realpath_missing(d);
        if (al_is_null(out_p)) {
          return std::make_tuple(nullptr, nullptr, nullptr);
        } else {
          const auto out_d = [&]() -> AlVal {
            if ((al_len(b) == int64_t{0}) || al_equal(b, ".")) {
              return out_p;
            } else if (al_equal(b, "..")) {
              return xal_realpath_missing(al_cat(out_p, "/.."));
            } else if (al_equal(out_p, "/")) {
              return al_cat("/", b);
            } else {
              return al_cat(out_p, "/", b);
            }
          }();
          if (al_is_null(out_d)) {
            return std::make_tuple(nullptr, nullptr, nullptr);
          } else {
            return std::make_tuple(out_r, out_p, out_d);
          }
        }
      } else if (al_equal(tpath, ".") || al_equal(tpath, "..")) {
        const auto out_p = xal_realpath_missing(".");
        if (al_is_null(out_p)) {
          return std::make_tuple(nullptr, nullptr, nullptr);
        } else {
          return std::make_tuple(out_r, out_p, out_r);
        }
      } else {
        const auto out_p = xal_realpath_missing(".");
        if (al_is_null(out_p)) {
          return std::make_tuple(nullptr, nullptr, nullptr);
        } else {
          return std::make_tuple(out_r, out_p, al_if(al_equal(out_p, "/"), [&]() { return al_cat("/", tpath); }, [&]() { return al_cat(out_p, "/", tpath); }));
        }
      }
    }
  }
}

/// Check whether canonical path a equals or lies inside canonical directory b.
[[nodiscard]] AlVal xal_in_dir_p(auto a, auto b) {
  const auto la = al_len(a);
  const auto lb = al_len(b);
  if (al_equal(a, b)) {
    return true;
  } else if (al_equal(b, "/")) {
    return true;
  } else if ((la > lb) && al_string_eq_at(a, int64_t{0}, b) && (al_at(a, lb) == int64_t{47})) {
    return true;
  } else {
    return nullptr;
  }
}

/// Return true only if both stat records exist and match on size, mtime, mode, and is-dir (necessary condition for hardlink -ef).
[[nodiscard]] AlVal xal_stat_may_be_ef_p(auto st1, auto st2) {
  return ((!al_is_null(st1)) &&
    (!al_is_null(st2)) &&
    (al_head(st1) == al_head(st2)) &&
    (al_head(al_tail(st1)) == al_head(al_tail(st2))) &&
    (al_nth(int64_t{2}, st1) == al_nth(int64_t{2}, st2)) &&
    al_equal(al_nth(int64_t{3}, st1), al_nth(int64_t{3}, st2)));
}

/// Read /proc/self/environ under xa-try, returning the raw NUL-delimited buffer or nil.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xal_read_proc_env() {
  const auto r = al_try([=]() -> AlVal {
    return al_read_file("/proc/self/environ");
  });
  if (al_eq(al_at_c<0>(r), al_sym("ok"))) {
    return al_at_c<1>(r);
  } else {
    return nullptr;
  }
}

/// Scan a NUL-delimited /proc/self/environ buffer for 'KEY=' and return its value or nil.
[[nodiscard]] AlVal xal_env_get_loop(auto buf, auto pos, auto n, auto pfx, auto plen) {
  if (pos >= n) {
    return nullptr;
  } else {
    const auto nul = al_bytes_find_byte(buf, pos, int64_t{0});
    const auto end = al_if((nul < int64_t{0}), [&]() { return n; }, [&]() { return nul; });
    const auto nxt = al_if((nul < int64_t{0}), [&]() { return n; }, [&]() { return al_fx_add(nul, int64_t{1}); });
    if ((al_fx_sub(end, pos) >= plen) && al_string_eq_at(buf, pos, pfx)) {
      return al_sub(buf, al_fx_add(pos, plen), end);
    } else {
      return xal_env_get_loop(buf, nxt, n, pfx, plen);
    }
  }
}

/// Look up an environment variable name in a /proc/self/environ buffer, returning nil if absent.
[[nodiscard]] AlVal xal_env_get(auto env_buf, auto name) {
  if (al_is_null(env_buf)) {
    return nullptr;
  } else {
    const auto pfx = al_cat(name, "=");
    return xal_env_get_loop(env_buf, int64_t{0}, al_len(env_buf), pfx, al_len(pfx));
  }
}

/// Derive (values key-file-path explicit-p) from /proc/self/environ matching xal-cache-secret-script.
[[nodiscard]] std::tuple<AlVal, AlVal> xal_default_key_from_env(auto env_buf) {
  const auto akf = xal_env_get(env_buf, "ALIEN_XAO_KEY_FILE");
  if (al_truthy(akf) && (al_len(akf) > int64_t{0})) {
    return std::make_tuple(akf, true);
  } else {
    const auto xdg = xal_env_get(env_buf, "XDG_CONFIG_HOME");
    if (al_truthy(xdg) && (al_len(xdg) > int64_t{0})) {
      return std::make_tuple(al_cat(xdg, "/alien/xao-cache.key"), nullptr);
    } else {
      const auto hm = xal_env_get(env_buf, "HOME");
      if (al_truthy(hm) && (al_len(hm) > int64_t{0})) {
        return std::make_tuple(al_cat(hm, "/.config/alien/xao-cache.key"), nullptr);
      } else {
        return std::make_tuple(nullptr, nullptr);
      }
    }
  }
}

/// Strip trailing LF bytes from a key file read natively so it matches POSIX $(cat -- "$kf").
[[nodiscard]] AlVal xal_trim_trail_lf(auto s, auto hi) {
  if ((hi > int64_t{0}) && (al_at(s, al_fx_sub(hi, int64_t{1})) == int64_t{10})) {
    return xal_trim_trail_lf(s, al_fx_sub(hi, int64_t{1}));
  } else {
    return al_sub(s, int64_t{0}, hi);
  }
}

/// Return the POSIX shell snippet canonicalizing --out-elf into target realpath (out_r), parent realpath (out_p), and symlink-preserving path (out_d).
[[nodiscard]] std::string xal_sh_resolve_out_script() {
  return al_cat(xal_bsd_host_script(), xal_bsd_realpath_script(), "[ -n \"$out\" ] || exit 2; ", "out_r=$(_rp_m \"$out\") || exit 2; t=$out; while [ \"${t%/}\" != \"$t\" ] && [ \"$t\" != \"/\" ]; do t=${t%/}; done; ", "case \"$t\" in /) out_p=/; out_d=/ ;; */*) d=${t%/*}; d=${d:-/}; b=${t##*/}; out_p=$(_rp_m \"$d\") || exit 2; ", "case \"$b\" in ''|.) out_d=$out_p ;; ..) out_d=$(_rp_m \"$out_p/..\") || exit 2 ;; *) out_d=${out_p%/}/$b ;; esac ;; ", ".|..) out_p=$(_rp_m .) || exit 2; out_d=$out_r ;; *) out_p=$(_rp_m .) || exit 2; out_d=${out_p%/}/$t ;; esac; ");
}

/// Turn a tagged cache-alias probe result (key:/plan:/cache:/stage:) into a clear error message.
[[nodiscard]] std::string xal_format_cache_alias(std::string raw) {
  if ((al_len(raw) >= int64_t{4}) && al_equal(al_sub(raw, int64_t{0}, int64_t{4}), "key:")) {
    return al_cat("XAO output aliases the XAO cache key file: ", al_sub(raw, int64_t{4}, al_len(raw)));
  } else if ((al_len(raw) >= int64_t{5}) && al_equal(al_sub(raw, int64_t{0}, int64_t{5}), "plan:")) {
    return al_cat("XAO output aliases the XAO cache plan file: ", al_sub(raw, int64_t{5}, al_len(raw)));
  } else if ((al_len(raw) >= int64_t{6}) && al_equal(al_sub(raw, int64_t{0}, int64_t{6}), "cache:")) {
    return al_cat("XAO output aliases the XAO cache directory or a file inside it: ", al_sub(raw, int64_t{6}, al_len(raw)));
  } else if ((al_len(raw) >= int64_t{6}) && al_equal(al_sub(raw, int64_t{0}, int64_t{6}), "stage:")) {
    return al_cat("XAO output aliases the XAO private staging directory: ", al_sub(raw, int64_t{6}, al_len(raw)));
  } else {
    return al_cat("XAO output aliases an XAO cache path: ", raw);
  }
}

/// Shell fallback for xal-output-cache-alias used only on symlink loops, missing /proc/self/environ, or hardlink stat collisions.
// effects: !exec
[[nodiscard]] std::tuple<AlVal, AlVal> xal_output_cache_alias_sh(auto output, auto cache_dir, auto key_path, auto plan_path, auto staging_dir) {
  const auto check = al_cat("out=$1; cdir=$2; kf=$3; pf=$4; sdir=$5; ", xal_sh_resolve_out_script(), "in_dir() { [ \"$1\" = \"$2\" ] && return 0; case \"$2\" in /) return 0;; *) case \"$1\" in \"$2\"/*) return 0;; esac;; esac; return 1; }; ", "same_p() { [ \"$out\" -ef \"$1\" ] && return 0; r=$(_rp_m \"$1\") || exit 2; [ \"$out_r\" = \"$r\" ] || [ \"$out_d\" = \"$r\" ]; }; ", "if [ -z \"$kf\" ]; then ", "if [ -n \"${ALIEN_XAO_KEY_FILE:-}\" ]; then kf=$ALIEN_XAO_KEY_FILE; ", "elif [ -n \"${XDG_CONFIG_HOME:-}\" ]; then kf=$XDG_CONFIG_HOME/alien/xao-cache.key; ", "elif [ -n \"${HOME:-}\" ]; then kf=$HOME/.config/alien/xao-cache.key; fi; fi; ", "if [ -n \"$kf\" ] && same_p \"$kf\"; then printf 'key:%s' \"$kf\" || exit 2; exit 0; fi; ", "if [ -n \"$pf\" ] && same_p \"$pf\"; then printf 'plan:%s' \"$pf\" || exit 2; exit 0; fi; ", "if [ -n \"$cdir\" ]; then cr=$(_rp_m \"$cdir\") || exit 2; ", "if [ \"$out\" -ef \"$cdir\" ] || in_dir \"$out_r\" \"$cr\" || in_dir \"$out_d\" \"$cr\" || in_dir \"$out_p\" \"$cr\"; then printf 'cache:%s' \"$cr\" || exit 2; exit 0; fi; fi; ", "if [ -n \"$sdir\" ]; then sr=$(_rp_m \"$sdir\") || exit 2; ", "if [ \"$out\" -ef \"$sdir\" ] || in_dir \"$out_r\" \"$sr\" || in_dir \"$out_d\" \"$sr\" || in_dir \"$out_p\" \"$sr\"; then printf 'stage:%s' \"$sr\" || exit 2; exit 0; fi; fi; ", "exit 1");
  const auto res = al_sys_exec(al_list(
    "/bin/sh",
    "-c",
    check,
    "_",
    output,
    al_if(al_is_null(cache_dir), [&]() { return ""; }, [&]() { return cache_dir; }),
    al_if(al_is_null(key_path), [&]() { return ""; }, [&]() { return key_path; }),
    al_if(al_is_null(plan_path), [&]() { return ""; }, [&]() { return plan_path; }),
    al_if(al_is_null(staging_dir), [&]() { return ""; }, [&]() { return staging_dir; })
  ), "");
  if (al_head(res) == int64_t{0}) {
    return std::make_tuple(xal_format_cache_alias(al_head(al_tail(res))), nullptr);
  } else if (al_head(res) == int64_t{1}) {
    return std::make_tuple(nullptr, nullptr);
  } else {
    return std::make_tuple(nullptr, "Cannot check XAO output against XAO cache paths");
  }
}

/// Check whether a single target path aliases output natively (returns 'yes, 'no, or 'fallback for hardlink/symlink-loop).
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xal_native_same_p(auto out_r, auto out_d, auto out_st, auto target) {
  const auto tr = xal_realpath_missing(target);
  if (al_is_null(tr)) {
    return al_sym("fallback");
  } else if (al_equal(out_r, tr) || al_equal(out_d, tr)) {
    return al_sym("yes");
  } else if (al_truthy(out_st) && al_truthy(xal_stat_may_be_ef_p(out_st, xal_stat_quiet(target)))) {
    return al_sym("fallback");
  } else {
    return al_sym("no");
  }
}

/// Check whether a directory target aliases or encloses output natively (returns (values 'yes|'no|'fallback canon-dir)).
// effects: (!fs-ro !try)
[[nodiscard]] std::tuple<AlVal, AlVal> xal_native_in_dir_p(auto out_r, auto out_p, auto out_d, auto out_st, auto dir) {
  const auto dr = xal_realpath_missing(dir);
  if (al_is_null(dr)) {
    return std::make_tuple(al_sym("fallback"), nullptr);
  } else if (al_truthy(xal_in_dir_p(out_r, dr)) ||
    al_truthy(xal_in_dir_p(out_d, dr)) ||
    al_truthy(xal_in_dir_p(out_p, dr))) {
    return std::make_tuple(al_sym("yes"), dr);
  } else if (al_truthy(out_st) && al_truthy(xal_stat_may_be_ef_p(out_st, xal_stat_quiet(dir)))) {
    return std::make_tuple(al_sym("fallback"), dr);
  } else {
    return std::make_tuple(al_sym("no"), dr);
  }
}

/// Refuse --out-elf aliasing the cache key file, plan file, cache dir (or any path inside it),
/// or the private staging dir: natively with zero forks, falling back to /bin/sh only on symlink loops or hardlink stat collisions.
// effects: (!fs-ro !exec !try)
[[nodiscard]] std::tuple<AlVal, AlVal> xal_output_cache_alias(auto output, auto cache_dir, auto key_path, auto plan_path, auto staging_dir) {
  const auto [out_r, out_p, out_d] = xal_resolve_out_native(output);
  if (al_is_null(out_r)) {
    return xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir);
  } else {
    const auto env_buf = al_if((al_is_null(key_path) || (al_len(key_path) == int64_t{0})), [&]() { return xal_read_proc_env(); }, [&]() { return nullptr; });
    const auto kf = [&]() -> AlVal {
      if (al_truthy(key_path) && (al_len(key_path) > int64_t{0})) {
        return key_path;
      } else if (al_is_null(env_buf)) {
        return nullptr;
      } else {
        const auto [dkf, _exp] = xal_default_key_from_env(env_buf);
        return al_or(dkf, [&]() -> AlVal { return ""; });
      }
    }();
    if (al_is_null(kf)) {
      return xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir);
    } else {
      const auto out_st = xal_stat_quiet(output);
      const auto kres = al_if((al_len(kf) > int64_t{0}), [&]() { return xal_native_same_p(out_r, out_d, out_st, kf); }, [&]() { return al_sym("no"); });
      if (al_eq(kres, al_sym("yes"))) {
        return std::make_tuple(xal_format_cache_alias(al_cat("key:", kf)), nullptr);
      } else if (al_eq(kres, al_sym("fallback"))) {
        return xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir);
      } else {
        const auto pres = al_if((al_truthy(plan_path) && (al_len(plan_path) > int64_t{0})), [&]() { return xal_native_same_p(out_r, out_d, out_st, plan_path); }, [&]() { return al_sym("no"); });
        if (al_eq(pres, al_sym("yes"))) {
          return std::make_tuple(xal_format_cache_alias(al_cat("plan:", plan_path)), nullptr);
        } else if (al_eq(pres, al_sym("fallback"))) {
          return xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir);
        } else {
          const auto [cres, cr] = [&]() -> std::tuple<AlVal, AlVal> {
            if (al_truthy(cache_dir) && (al_len(cache_dir) > int64_t{0})) {
              return xal_native_in_dir_p(out_r, out_p, out_d, out_st, cache_dir);
            } else {
              return std::make_tuple(al_sym("no"), nullptr);
            }
          }();
          if (al_eq(cres, al_sym("yes"))) {
            return std::make_tuple(xal_format_cache_alias(al_cat("cache:", cr)), nullptr);
          } else if (al_eq(cres, al_sym("fallback"))) {
            return xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir);
          } else {
            const auto [sres, sr] = [&]() -> std::tuple<AlVal, AlVal> {
              if (al_truthy(staging_dir) && (al_len(staging_dir) > int64_t{0})) {
                return xal_native_in_dir_p(out_r, out_p, out_d, out_st, staging_dir);
              } else {
                return std::make_tuple(al_sym("no"), nullptr);
              }
            }();
            if (al_eq(sres, al_sym("yes"))) {
              return std::make_tuple(xal_format_cache_alias(al_cat("stage:", sr)), nullptr);
            } else if (al_eq(sres, al_sym("fallback"))) {
              return xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir);
            } else {
              return std::make_tuple(nullptr, nullptr);
            }
          }
        }
      }
    }
  }
}

/// Check in bounded argv batches (falling back to size 1 on E2BIG) whether --out-elf aliases any build input file.
// effects: !exec
[[nodiscard]] std::tuple<AlVal, AlVal> xal_output_input_alias_loop(std::string output, XalStrlist inputs, int64_t batch_size) {
  if (al_is_null(inputs)) {
    return std::make_tuple(nullptr, nullptr);
  } else {
    const auto [batch, remaining] = xal_split_prefix(inputs, batch_size, nullptr);
    const auto check = al_cat("out=$1; shift; ", xal_sh_resolve_out_script(), al_if(al_is_pair(al_tail(batch)), [&]() { return al_cat("check_batch() { resolved=$(_rp_m \"$@\" && printf .) || return; ", "nl='\n'; alias=; for input do case $resolved in *\"$nl\"*) ;; *) return;; esac; ", "in_r=${resolved%%\"$nl\"*}; resolved=${resolved#*\"$nl\"}; ", "if [ -z \"$alias\" ] && { [ \"$out\" -ef \"$input\" ] || [ \"$out_r\" = \"$in_r\" ] || [ \"$out_d\" = \"$in_r\" ]; }; then alias=$input; fi; ", "done; [ \"$resolved\" = . ] || return; [ -n \"$alias\" ] || exit 1; printf %s \"$alias\" || exit 2; exit 0; }; ", "check_batch \"$@\"; "); }, [&]() { return ""; }), "for input do if [ \"$out\" -ef \"$input\" ]; then printf %s \"$input\" || exit 2; exit 0; fi; ", "in_r=$(_rp_m \"$input\") || exit 2; if [ \"$out_r\" = \"$in_r\" ] || [ \"$out_d\" = \"$in_r\" ]; then printf %s \"$input\" || exit 2; exit 0; fi; done; exit 1");
    const auto res = al_sys_exec(al_cons("/bin/sh", al_cons("-c", al_cons(check, al_cons("_", al_cons(output, batch))))), "");
    if (al_head(res) == int64_t{0}) {
      return std::make_tuple(al_head(al_tail(res)), nullptr);
    } else if (al_head(res) == int64_t{1}) {
      return xal_output_input_alias_loop(output, remaining, batch_size);
    } else if (al_is_pair(al_tail(batch))) {
      return xal_output_input_alias_loop(output, inputs, int64_t{1});
    } else {
      return std::make_tuple(nullptr, "Cannot check XAO output against build inputs");
    }
  }
}

/// Scan input paths natively against resolved output path, collecting only hardlink stat-collision candidates for shell -ef verification.
// effects: (!fs-ro !try)
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xal_output_input_alias_native_loop(auto inputs, auto out_r, auto out_d, auto out_st, auto need_ef) {
  if (al_is_null(inputs)) {
    return std::make_tuple(nullptr, al_reverse(need_ef), nullptr);
  } else {
    const auto inp = al_head(inputs);
    const auto in_r = xal_realpath_missing(inp);
    if (al_is_null(in_r)) {
      return std::make_tuple(nullptr, inputs, true);
    } else if (al_equal(out_r, in_r) || al_equal(out_d, in_r)) {
      return std::make_tuple(inp, nullptr, nullptr);
    } else if (al_truthy(out_st) && al_truthy(xal_stat_may_be_ef_p(out_st, xal_stat_quiet(inp)))) {
      return xal_output_input_alias_native_loop(
        al_tail(inputs),
        out_r,
        out_d,
        out_st,
        al_cons(inp, need_ef)
      );
    } else {
      return xal_output_input_alias_native_loop(al_tail(inputs), out_r, out_d, out_st, need_ef);
    }
  }
}

/// Verify --out-elf does not alias the compiler binary, manifest, or any manifest source file (zero forks unless hardlink stat match or symlink loop).
// effects: (!fs-ro !exec !try)
[[nodiscard]] std::tuple<AlVal, AlVal> xal_output_input_alias(auto output, auto inputs) {
  const auto [out_r, _out_p, out_d] = xal_resolve_out_native(output);
  if (al_is_null(out_r)) {
    return xal_output_input_alias_loop(
      al_narrow<std::string>(output),
      al_narrow<XalStrlist>(inputs),
      int64_t{16}
    );
  } else {
    const auto [hit, need_ef, full_fb] = xal_output_input_alias_native_loop(
      inputs,
      out_r,
      out_d,
      xal_stat_quiet(output),
      nullptr
    );
    if (al_truthy(hit)) {
      return std::make_tuple(hit, nullptr);
    } else if (al_truthy(full_fb)) {
      return xal_output_input_alias_loop(
        al_narrow<std::string>(output),
        al_narrow<XalStrlist>(inputs),
        int64_t{16}
      );
    } else if (al_is_null(need_ef)) {
      return std::make_tuple(nullptr, nullptr);
    } else {
      return xal_output_input_alias_loop(
        al_narrow<std::string>(output),
        al_narrow<XalStrlist>(inputs),
        int64_t{16}
      );
    }
  }
}

/// Normalize target triples (x86_64-linux, aarch64-linux, aarch64-apple-darwin, aarch64-apple-ios,
/// aarch64-apple-ios-sim, x86_64-pc-windows-msvc) or return nil on invalid targets.
[[nodiscard]] AlVal xal_norm_target(std::string tgt) {
  if (al_equal(tgt, "x86_64-linux") || al_equal(tgt, "x86-64-linux")) {
    return "x86_64-linux";
  } else if (al_equal(tgt, "aarch64-linux") ||
    al_equal(tgt, "arm64-linux") ||
    al_equal(tgt, "aarch64") ||
    al_equal(tgt, "arm64")) {
    return "aarch64-linux";
  } else if (al_equal(tgt, "aarch64-apple-darwin") ||
    al_equal(tgt, "arm64-darwin") ||
    al_equal(tgt, "macos-arm64") ||
    al_equal(tgt, "arm64-apple-darwin")) {
    return "aarch64-apple-darwin";
  } else if (al_equal(tgt, "aarch64-apple-ios") ||
    al_equal(tgt, "arm64-ios") ||
    al_equal(tgt, "arm64-apple-ios")) {
    return "aarch64-apple-ios";
  } else if (al_equal(tgt, "aarch64-apple-ios-sim") ||
    al_equal(tgt, "arm64-ios-sim") ||
    al_equal(tgt, "arm64-apple-ios-sim")) {
    return "aarch64-apple-ios-sim";
  } else if (al_equal(tgt, "x86_64-pc-windows-msvc") ||
    al_equal(tgt, "x86-64-pc-windows-msvc") ||
    al_equal(tgt, "x86-64-windows") ||
    al_equal(tgt, "x86_64-windows") ||
    al_equal(tgt, "win64")) {
    return "x86_64-pc-windows-msvc";
  } else {
    return nullptr;
  }
}

/// Single-shell combined fast-path preflight verifying cache-dir, key-file, cache entries, and out-dir ancestors in ONE /usr/bin/stat call.
/// Returns (values status private-dir key-path secret stage-info) where status is 'ok, 'fallback, 'bad-cache, 'bad-key, or 'bad-out.
// effects: (!fs-ro !exec !try)
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal, AlVal, AlVal> xal_preflight_build(auto cache_dir, auto out_elf) {
  if (al_is_null(cache_dir) ||
    (al_len(cache_dir) == int64_t{0}) ||
    al_truthy(xal_has_bad_ctrl_p(cache_dir)) ||
    (!al_is_null(xal_path_symlink_hit(cache_dir)))) {
    return std::make_tuple(al_sym("bad-cache"), nullptr, nullptr, nullptr, nullptr);
  } else {
    const auto env_buf = xal_read_proc_env();
    const auto cdir_clean = xal_strip_trail_slashes(cache_dir);
    const auto cdir_lst = xal_lstat_or_err(cdir_clean);
    if (al_is_null(env_buf)) {
      return std::make_tuple(al_sym("fallback"), nullptr, nullptr, nullptr, nullptr);
    } else if (al_eq(cdir_lst, al_sym("err")) ||
      (al_truthy(cdir_lst) && ((al_nth(int64_t{2}, cdir_lst) & int64_t{61440}) == int64_t{40960}))) {
      return std::make_tuple(al_sym("bad-cache"), nullptr, nullptr, nullptr, nullptr);
    } else {
      const auto [raw_kf, _exp_kf] = xal_default_key_from_env(env_buf);
      const auto raw_kd = al_if((al_truthy(raw_kf) && (al_len(raw_kf) > int64_t{1}) && (al_at_c<0>(raw_kf) == int64_t{47})), [&]() { return xal_strip_trail_slashes(xal_path_dirname(raw_kf)); }, [&]() { return nullptr; });
      const auto raw_od = xal_path_dirname(out_elf);
      const auto cdir_r = al_if((al_truthy(cdir_lst) && al_truthy(al_nth(int64_t{3}, cdir_lst))), [&]() { return xal_realpath_missing(cdir_clean); }, [&]() { return nullptr; });
      const auto kd_lst = al_if(al_truthy(raw_kd), [&]() { return xal_lstat_quiet(raw_kd); }, [&]() { return nullptr; });
      const auto kd_sym = al_and(
        kd_lst,
        [&]() -> AlVal {
          return ((al_nth(int64_t{2}, kd_lst) & int64_t{61440}) == int64_t{40960});
        }
      );
      const auto kdir_r = al_if((al_truthy(kd_lst) && al_truthy(al_nth(int64_t{3}, kd_lst)) && (!al_truthy(kd_sym))), [&]() { return xal_realpath_missing(raw_kd); }, [&]() { return nullptr; });
      const auto kf_r = al_if(al_truthy(kdir_r), [&]() { return xal_path_join(kdir_r, xal_path_basename(raw_kf)); }, [&]() { return nullptr; });
      const auto kf_lst = al_if(al_truthy(kf_r), [&]() { return xal_lstat_quiet(kf_r); }, [&]() { return nullptr; });
      const auto od_r = xal_realpath_missing(raw_od);
      const auto od_st = al_if(al_truthy(od_r), [&]() { return xal_stat_quiet(od_r); }, [&]() { return nullptr; });
      if (al_truthy(kd_sym)) {
        return std::make_tuple(al_sym("bad-key"), nullptr, nullptr, nullptr, nullptr);
      } else if (al_is_null(cdir_r) ||
        al_is_null(kdir_r) ||
        al_is_null(kf_r) ||
        al_is_null(kf_lst) ||
        (!((al_nth(int64_t{2}, kf_lst) & int64_t{61440}) == int64_t{32768})) ||
        al_is_null(od_r) ||
        al_is_null(od_st) ||
        (!(al_truthy(al_nth(int64_t{3}, od_st))))) {
        return std::make_tuple(al_sym("fallback"), nullptr, nullptr, nullptr, nullptr);
      } else {
        const auto [need_tmp, need_old] = xal_cache_reap_needs(cdir_r);
        const auto script = al_cat("set -eu; umask 077; LC_ALL=C; export LC_ALL; ", "rc=$1; cdir=$2; rkd=$3; kdir=$4; kf=$5; odir=$6; ", xal_bsd_host_script(), xal_chk_pfx_script(), xal_sh_me_script(), xal_pgsafe_defs_script(), "chk_pfx \"$rc\" && { [ \"$rc\" = \"$cdir\" ] || chk_pfx \"$cdir\"; } || exit 11; ", "[ ! -L \"$rc\" ] && [ -d \"$cdir\" ] && [ ! -L \"$cdir\" ] || exit 11; ", "[ ! -L \"$rkd\" ] && [ -d \"$kdir\" ] && [ ! -L \"$kdir\" ] && [ -f \"$kf\" ] && [ ! -L \"$kf\" ] || exit 12; ", "[ -d \"$odir\" ] && [ ! -L \"$odir\" ] || exit 10; ", "set -- \"$cdir\" \"$kdir\" \"$kf\" \"$odir\"; ", "_n_c=0; _p=$cdir; while :; do set -- \"$@\" \"$_p\"; _n_c=$((_n_c+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; ", "_n_k=0; _p=$kdir; while :; do set -- \"$@\" \"$_p\"; _n_k=$((_n_k+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; ", "_n_o=0; _p=$odir; while :; do set -- \"$@\" \"$_p\"; _n_o=$((_n_o+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; ", "_n_e=0; _over=0; ", "for _e in \"$cdir\"/* \"$cdir\"/.[!.]* \"$cdir\"/..?*; do ", "case \"${_e##*/}\" in '*'|'.[!.]*'|'..?*') [ -e \"$_e\" ] || [ -L \"$_e\" ] || continue;; esac; ", "_n_e=$((_n_e+1)); if [ \"$_n_e\" -gt 200 ]; then _over=1; break; fi; ", "set -- \"$@\" \"$_e\"; done; ", "if [ \"$_over\" -eq 1 ]; then exit 10; fi; ", "_st=$(/usr/bin/stat -c '%u %a %h %F' -- \"$@\" 2>/dev/null) || exit 10; ", "_nl=$(printf '\\n_'); _nl=${_nl%_}; ", "_k=0; _e1=$((4+_n_c)); _e2=$((_e1+_n_k)); _e3=$((_e2+_n_o)); _ou=; _oa=; ", "chk_anc() { [ \"$_f\" = directory ] || exit $2; ", "[ \"$_u\" = \"$me\" ] || [ \"$_u\" = 0 ] || exit $2; ", "[ $((0$_a & 022)) -eq 0 ] || [ $((0$_a & 01000)) -ne 0 ] || pgsafe \"$1\" \"$_a\" || exit $2; }; ", "set -f; IFS=$_nl; for _ln in $_st; do _k=$((_k+1)); [ $# -gt 0 ] || exit 10; ", "_u=${_ln%% *}; _r=${_ln#* }; _a=${_r%% *}; _r=${_r#* }; _h=${_r%% *}; _f=${_r#* }; ", "if [ \"$_k\" -eq 1 ]; then [ \"$_f\" = directory ] && [ \"$_u\" = \"$me\" ] && { [ \"$_a\" = 700 ] || [ \"$_a\" = 2700 ]; } || exit 11; ", "elif [ \"$_k\" -eq 2 ]; then [ \"$_f\" = directory ] && [ \"$_u\" = \"$me\" ] && [ $((0$_a & 022)) -eq 0 ] || exit 12; ", "elif [ \"$_k\" -eq 3 ]; then [ \"$_u\" = \"$me\" ] && [ $((0$_a & 077)) -eq 0 ] && [ \"$_h\" = 1 ] && ", "{ [ \"$_f\" = 'regular file' ] || [ \"$_f\" = 'regular empty file' ]; } || exit 12; ", "elif [ \"$_k\" -eq 4 ]; then [ \"$_f\" = directory ] || exit 13; _ou=$_u; _oa=$_a; ", "elif [ \"$_k\" -le \"$_e1\" ]; then chk_anc \"$1\" 11; ", "elif [ \"$_k\" -le \"$_e2\" ]; then chk_anc \"$1\" 12; ", "elif [ \"$_k\" -le \"$_e3\" ]; then chk_anc \"$1\" 13; ", "else [ \"$_u\" = \"$me\" ] && [ $((0$_a & 022)) -eq 0 ] && [ \"$_h\" = 1 ] && ", "{ [ \"$_f\" = 'regular file' ] || [ \"$_f\" = 'regular empty file' ]; } || exit 11; fi; ", "shift; done; unset IFS; set +f; ", "[ \"$_k\" -eq $((_e3+_n_e)) ] && [ $# -eq 0 ] || exit 10; ", "directory=$cdir; ", al_if(al_truthy(need_tmp), [&]() { return xal_reap_stale_tmps_script(); }, [&]() { return ""; }), al_if(al_truthy(need_old), [&]() { return xal_reap_old_format_script(); }, [&]() { return ""; }), "if [ \"$_ou\" = \"$me\" ] && [ $((0$_oa & 022)) -eq 0 ]; then ", "printf 'P%s' \"$odir\"; ", "else _sd=$(/usr/bin/mktemp -d -- \"$odir/.alien-xao.XXXXXXXX\") || exit 13; printf 'S%s' \"$_sd\"; fi");
        const auto res = al_sys_exec(al_list("/bin/sh", "-c", script, "_", cdir_clean, cdir_r, raw_kd, kdir_r, kf_r, od_r), "");
        const auto rc = al_head(res);
        const auto out = al_head(al_tail(res));
        if (rc == int64_t{11}) {
          return std::make_tuple(al_sym("bad-cache"), nullptr, nullptr, nullptr, nullptr);
        } else if (rc == int64_t{12}) {
          return std::make_tuple(al_sym("bad-key"), nullptr, nullptr, nullptr, nullptr);
        } else if (rc == int64_t{13}) {
          return std::make_tuple(al_sym("bad-out"), nullptr, nullptr, nullptr, nullptr);
        } else if ((!(rc == int64_t{0})) || (al_len(out) < int64_t{2})) {
          return std::make_tuple(al_sym("fallback"), nullptr, nullptr, nullptr, nullptr);
        } else {
          const auto raw_sec = xal_read_input(kf_r);
          const auto sec = al_if(al_truthy(raw_sec), [&]() { return xal_trim_trail_lf(raw_sec, al_len(raw_sec)); }, [&]() { return nullptr; });
          const auto tag = al_at_c<0>(out);
          const auto spath = al_sub(out, int64_t{1}, al_len(out));
          const auto sinfo = al_if((tag == int64_t{80}), [&]() { return std::vector<AlVal>{al_sym("priv"), spath, ""}; }, [&]() { return std::vector<AlVal>{al_sym("stage"), spath}; });
          if (al_is_null(sec) || (al_len(sec) < int64_t{32})) {
            (void)(xal_cleanup_stage_info(sinfo));
            return std::make_tuple(al_sym("bad-key"), nullptr, nullptr, nullptr, nullptr);
          } else {
            return std::make_tuple(al_sym("ok"), cdir_r, kf_r, sec, sinfo);
          }
        }
      }
    }
  }
}

/// Diagnose a --cache-dir that exists but cannot be searched, or that sits below a directory that cannot be searched,
/// returning a clear error string (nil when the directory is accessible or does not exist yet).
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xal_cache_dir_access_err(std::string cache_dir) {
  const auto c = xal_strip_trail_slashes(cache_dir);
  const auto st = xal_lstat_or_err(c);
  if (al_eq(st, al_sym("err"))) {
    return al_cat("Cannot access XAO cache directory (permission denied or not a directory): ", cache_dir);
  } else if (al_truthy(st) &&
    al_truthy(al_nth(int64_t{3}, st)) &&
    al_eq(xal_lstat_or_err(xal_path_join(c, ".")), al_sym("err"))) {
    return al_cat("Cannot access XAO cache directory (permission denied): ", cache_dir);
  } else {
    return nullptr;
  }
}

/// Run the independent filesystem preflight while the coordinator hashes compiler bytes.
// local
// effects: (!fs-ro !exec !actors !try)
[[nodiscard]] AlVal xal_preflight_worker(AlPid<> parent, std::string cache_dir, std::string out_elf) {
  const auto res = al_try([=]() -> AlVal {
    const auto [status, dir, key, secret, stage] = xal_preflight_build(cache_dir, out_elf);
    return std::vector<AlVal>{status, dir, key, secret, stage};
  });
  return al_send(parent, std::vector<AlVal>{al_sym("xal-preflight"), al_self(), res});
}

/// Keep the compiler snapshot local; only the small preflight result crosses an actor boundary.
/// Serial/one-worker builds and small compiler files keep the cheaper sequential path.
// local
// effects: (!fs-ro !exec !actors !try)
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal, AlVal, AlVal, AlVal> xal_preflight_and_key(std::string cache_dir, std::string out_elf, std::string target, std::string tc_mode, std::string bytes, int64_t workers) {
  if ((!(workers == int64_t{1})) && (al_len(bytes) >= int64_t{4194304})) {
    const auto worker = al_spawn(xal_preflight_worker, al_list(al_self(), cache_dir, out_elf));
    const auto comp_key = xal_compiler_cache_key_tc(target, tc_mode, bytes);
    const auto r = [&]() -> AlVal {
      const auto xar_msg = al_recv(); // recv-match
      if (al_is_vec(xar_msg) && (al_len(xar_msg) == int64_t{3}) && al_eq(al_at_c<0>(xar_msg), al_sym("xal-preflight")) && true && true) {
        const auto pid = al_at_c<1>(xar_msg);
        const auto result = al_at_c<2>(xar_msg);
        if (al_equal(pid, worker)) {
          return result;
        }
      }
      return nullptr;
    }();
    if (al_eq(al_at_c<0>(r), al_sym("ok"))) {
      const auto p = al_at_c<1>(r);
      return std::make_tuple(al_at_c<0>(p), al_at_c<1>(p), al_at_c<2>(p), al_at_c<3>(p), al_at_c<4>(p), comp_key);
    } else {
      throw std::runtime_error(al_str(al_at_c<1>(r)));
    }
  } else {
    const auto [pstat, pdir, kp, sec, sinfo] = xal_preflight_build(cache_dir, out_elf);
    return std::make_tuple(pstat, pdir, kp, sec, sinfo, nullptr);
  }
}

/// Encode typechecking, verification, float contraction, `-O2`, `--acr`/`--acr-coop`, and AArch64 LSE into the cache key.
[[nodiscard]] std::string xal_compiler_build_mode_ex(std::string tc_mode, bool verify_ir, std::string fpc, bool o2, std::string acr_mode, std::string a64_lse) {
  const auto m0 = xal_compiler_build_mode(tc_mode, verify_ir, fpc);
  const auto m1 = al_if(o2, [&]() { return al_cat(m0, "+O2"); }, [&]() { return m0; });
  const auto m2 = [&]() -> AlVal {
    if (al_equal(acr_mode, "acr")) {
      return al_cat(m1, "+acr");
    } else if (al_equal(acr_mode, "acr-coop")) {
      return al_cat(m1, "+acr-coop");
    } else {
      return m1;
    }
  }();
  return xal_compiler_build_mode_lse(m2, a64_lse);
}

/// Detect the `+O2` optimization suffix in a compiler build mode.
[[nodiscard]] bool xal_o2_mode_p(std::string mode) {
  return (al_string_find(mode, "+O2", int64_t{0}) >= int64_t{0});
}

/// Recover the ACR runtime mode (`"acr-coop"`, `"acr"`, or `""`) from a compiler build mode.
[[nodiscard]] std::string xal_acr_mode_of(std::string mode) {
  if (al_string_find(mode, "+acr-coop", int64_t{0}) >= int64_t{0}) {
    return "acr-coop";
  } else if (al_string_find(mode, "+acr", int64_t{0}) >= int64_t{0}) {
    return "acr";
  } else {
    return "";
  }
}

/// Recover the AArch64 LSE override flag (`"--no-a64-lse"`, `"--a64-lse"`, or `nil`) from a compiler build mode.
// local
[[nodiscard]] AlVal xal_a64_lse_dd_flag(std::string mode) {
  if (al_string_find(mode, "+no-a64-lse", int64_t{0}) >= int64_t{0}) {
    return "--no-a64-lse";
  } else if (al_string_find(mode, "+a64-lse", int64_t{0}) >= int64_t{0}) {
    return "--a64-lse";
  } else {
    return nullptr;
  }
}

/// Recover the AArch64 dotprod override flag (`"--no-a64-dotprod"`, `"--a64-dotprod"`, or `nil`) from a build mode.
// local
[[nodiscard]] AlVal xal_a64_dp_dd_flag(std::string mode) {
  if (al_string_find(mode, "+no-a64-dotprod", int64_t{0}) >= int64_t{0}) {
    return "--no-a64-dotprod";
  } else if (al_string_find(mode, "+a64-dotprod", int64_t{0}) >= int64_t{0}) {
    return "--a64-dotprod";
  } else {
    return nullptr;
  }
}

/// Compiler flags after `--` forwarded to user and stdlib compilation jobs (`--verify-ir` first for `xa-cli-verify-ir-p`).
[[nodiscard]] XalStrlist xal_build_dd_flags_ext(std::string mode) {
  const auto acr = xal_acr_mode_of(mode);
  const auto lse = xal_a64_lse_dd_flag(mode);
  const auto dp = xal_a64_dp_dd_flag(mode);
  return al_append(al_if(al_truthy(xal_verify_ir_mode_p(mode)), [&]() { return al_list("--verify-ir"); }, [&]() { return nullptr; }), al_append(al_if((al_string_find(mode, "+fp-contract=fast", int64_t{0}) >= int64_t{0}), [&]() { return al_list("--fp-contract=fast"); }, [&]() { return nullptr; }), al_append(al_if(xal_o2_mode_p(mode), [&]() { return al_list("-O2"); }, [&]() { return nullptr; }), al_append([&]() -> AlVal {
    if (al_equal(acr, "acr")) {
      return al_list("--acr");
    } else if (al_equal(acr, "acr-coop")) {
      return al_list("--acr-coop");
    } else {
      return nullptr;
    }
  }(), al_append(al_if(al_truthy(lse), [&]() { return al_list(lse); }, [&]() { return nullptr; }), al_if(al_truthy(dp), [&]() { return al_list(dp); }, [&]() { return nullptr; }))))));
}

/// Cache key for `_runtime_acr_<sha>.xao2`: keyed per compiler binary and target so one ACR runtime serves all modes.
[[nodiscard]] std::string xal_rt_acr_key(std::string target, std::string comp_key, auto comp_bytes) {
  if (al_is_str(comp_bytes)) {
    return xal_hash16_multi(al_list(xal_cache_format_ver(), target, "acr-rt1", al_sha256(comp_bytes)));
  } else {
    return comp_key;
  }
}

/// Probe before using the post-delimiter flag that older compilers would silently ignore.
// local
// effects: !exec
[[nodiscard]] bool xal_compiler_verify_ir_p(std::string compiler) {
  const auto r = al_sys_exec(al_list(compiler, "--call", "xa-cli-verify-ir-p", "--", "--verify-ir"), "");
  return ((al_head(r) == int64_t{0}) && al_equal(al_nth(int64_t{1}, r), "t\n"));
}

/// Build with a compiler mode that encodes typechecking and optional IR verification for the cache.
// effects: (!io !fs !exec !actors !try)
[[nodiscard]] std::tuple<AlVal, AlVal> xal_build_manifest_target_tc(auto manifest_path, auto out_elf, auto compiler_bin, auto cache_dir, auto wb_pair, auto target, auto tc_mode) {
  const auto ntgt = xal_norm_target(((al_is_null(target) || al_equal(target, "")) ? al_str("x86_64-linux") : al_str(target)));
  const auto tcm = al_if((al_is_null(tc_mode) || al_equal(tc_mode, "")), [&]() { return ""; }, [&]() { return tc_mode; });
  const auto cacc = al_if((al_is_null(cache_dir) || al_equal(cache_dir, "")), [&]() { return nullptr; }, [&]() { return xal_cache_dir_access_err(al_narrow<std::string>(cache_dir)); });
  if (al_is_null(ntgt)) {
    return std::make_tuple(nullptr, al_cat("Invalid target (expected x86_64-linux, aarch64-linux, aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim, or x86_64-pc-windows-msvc): ", target));
  } else if (al_truthy(cacc)) {
    return std::make_tuple(nullptr, cacc);
  } else {
    const auto bytes = xal_read_input(compiler_bin);
    if (al_is_null(bytes)) {
      return std::make_tuple(nullptr, al_cat("Cannot read native compiler: ", compiler_bin));
    } else {
      const auto pre_plan = xal_path_join(cache_dir, xal_plan_file_name_for(ntgt));
      const auto [calias, cerr] = xal_output_cache_alias(out_elf, cache_dir, nullptr, pre_plan, nullptr);
      if (al_truthy(cerr)) {
        return std::make_tuple(nullptr, cerr);
      } else if (al_truthy(calias)) {
        return std::make_tuple(nullptr, calias);
      } else {
        const auto [upaths, merr] = xal_read_manifest(manifest_path);
        const auto [ialias, ierr] = [&]() -> std::tuple<AlVal, AlVal> {
          if (!al_truthy(merr)) {
            return xal_output_input_alias(out_elf, al_cons(compiler_bin, al_cons(manifest_path, upaths)));
          } else {
            return std::make_tuple(nullptr, nullptr);
          }
        }();
        if (al_truthy(merr)) {
          return std::make_tuple(nullptr, merr);
        } else if (al_truthy(ierr)) {
          return std::make_tuple(nullptr, ierr);
        } else if (al_truthy(ialias)) {
          return std::make_tuple(nullptr, al_cat("XAO output aliases a build input: ", ialias));
        } else {
          const auto [pstat, pdir, kp, sec, sinfo, pre_key] = xal_preflight_and_key(
            al_narrow<std::string>(cache_dir),
            al_narrow<std::string>(out_elf),
            ntgt,
            tcm,
            bytes,
            al_head(wb_pair)
          );
          if (al_eq(pstat, al_sym("bad-cache"))) {
            return std::make_tuple(nullptr, "XAO cache must be a private, user-owned directory containing regular cache files");
          } else if (al_eq(pstat, al_sym("bad-key"))) {
            return std::make_tuple(nullptr, "Cannot establish the private XAO cache authentication key (set ALIEN_XAO_KEY_FILE to a 0600 user-owned file in a private directory)");
          } else if (al_eq(pstat, al_sym("bad-out"))) {
            return std::make_tuple(nullptr, "Cannot stage XAO output under an untrusted or inaccessible directory");
          } else if (al_eq(pstat, al_sym("ok"))) {
            const auto key = al_or(pre_key, [&]() -> AlVal { return xal_compiler_cache_key_tc(ntgt, tcm, bytes); });
            const auto sdir = al_if((al_truthy(sinfo) && al_eq(al_at_c<0>(sinfo), al_sym("stage"))), [&]() { return al_at_c<1>(sinfo); }, [&]() { return nullptr; });
            return xal_build_manifest_private(
              al_narrow<std::string>(manifest_path),
              al_narrow<std::string>(out_elf),
              std::vector<AlVal>{
                nullptr,
                key,
                compiler_bin,
                sec,
                ntgt,
                kp,
                sdir,
                bytes,
                sinfo,
                upaths,
                tcm,
              },
              pdir,
              al_narrow<XalIntpair>(wb_pair)
            );
          } else {
            const auto private_dir = xal_prepare_cache_dir(cache_dir);
            if (al_is_null(private_dir)) {
              return std::make_tuple(nullptr, "XAO cache must be a private, user-owned directory containing regular cache files");
            } else {
              const auto [secret, key_path, serr] = xal_resolve_cache_secret_with_path();
              if (al_truthy(serr)) {
                return std::make_tuple(nullptr, serr);
              } else {
                const auto key = al_or(pre_key, [&]() -> AlVal { return xal_compiler_cache_key_tc(ntgt, tcm, bytes); });
                return xal_build_manifest_private(
                  al_narrow<std::string>(manifest_path),
                  al_narrow<std::string>(out_elf),
                  std::vector<AlVal>{
                    nullptr,
                    key,
                    compiler_bin,
                    secret,
                    ntgt,
                    key_path,
                    nullptr,
                    bytes,
                    nullptr,
                    upaths,
                    tcm,
                  },
                  private_dir,
                  al_narrow<XalIntpair>(wb_pair)
                );
              }
            }
          }
        }
      }
    }
  }
}

/// Top-level incremental manifest builder defaulting to normal typechecking.
// effects: (!io !fs !exec !actors !try)
[[nodiscard]] AlVal xal_build_manifest_target(auto manifest_path, auto out_elf, auto compiler_bin, auto cache_dir, auto wb_pair, auto target) {
  return xal_build_manifest_target_tc(
    manifest_path,
    out_elf,
    compiler_bin,
    cache_dir,
    wb_pair,
    target,
    ""
  );
}

/// Dedicated background actor compiling _runtime.xao2 concurrently with macro expansion, signature scanning, and _stdlib.
// effects: (!io !fs !exec !actors !try)
[[nodiscard]] AlVal xal_rt_compile_worker(AlPid<> parent, std::vector<AlVal> job) {
  const auto err = xal_exec_compile_job(job);
  return al_send(parent, std::vector<AlVal>{al_sym("rt-done"), al_self(), err});
}

/// Wait for the background _runtime compilation actor (if spawned) and return its error status.
// effects: !actors
[[nodiscard]] AlVal xal_join_rt_actor(auto rt_pid) {
  if (al_is_null(rt_pid)) {
    return nullptr;
  } else {
    const auto xar_msg = al_recv(); // recv-match
    if (al_is_vec(xar_msg) && (al_len(xar_msg) == int64_t{3}) && al_eq(al_at_c<0>(xar_msg), al_sym("rt-done")) && true && true) {
      const auto pid = al_at_c<1>(xar_msg);
      const auto err = al_at_c<2>(xar_msg);
      if (al_equal(pid, rt_pid)) {
        return err;
      }
    }
    return nullptr;
  }
}

/// Execute the full incremental cache-miss pipeline: macro expansion, XSG8 sig scan, overlapped _stdlib + XIF1 interfaces, and parallel user .xao2 builds.
// effects: (!io !fs !exec !actors !try)
[[nodiscard]] AlVal xal_incr_pipeline(auto user_paths, auto fstats, auto src_map, auto rt_x2, auto rt_hit, auto rt_raw, auto rt_seq_job, auto manifest_path, auto out_elf, auto compiler_bin, auto comp_key, auto compiler_label, auto secret, auto target, [[maybe_unused]] auto is_a64, auto cache_dir, auto nw, auto bss_size, auto t_scan0, auto tc_mode) {
  return xal_let_chain(
    xal_pipe_fail(),
    n_user(xal_list_len(user_paths))(bind_ok(
      eff_paths(eff_fstats, eff_src_map, pre_txt, xme_mowners, xme_iowners, mac_err),
      xal_prepare_macro_fstats_with(
        user_paths,
        fstats,
        src_map,
        comp_key,
        cache_dir,
        compiler_bin,
        secret,
        nw
      )
    ), sig_cache_path(xal_path_join(cache_dir, xal_sig_file_name_for(target))), sig_cache0(xal_load_sig_cache(secret, sig_cache_path)), [&]() -> AlVal {
      const auto [hashes, sizes, hit_map, misses] = xal_prep_all_sources(user_paths, eff_fstats, sig_cache0);
      return nullptr;
    }(), miss_map(xal_run_scan_misses_with(misses, nw, eff_src_map)), changed(xal_first_missing_scan(misses, miss_map)), fail_when(changed, al_cat("Source changed during XAO build: ", changed)), [&]() -> AlVal {
      const auto [sums, sig_cache1, has_std_parse] = xal_merge_all_summaries(user_paths, hit_map, miss_map, sig_cache0);
      return nullptr;
    }(), _sv(al_if((!al_is_null(misses)), [&]() { return xal_save_sig_cache(secret, sig_cache_path, sig_cache1); }, [&]() { return nullptr; })), include_stdlib((!al_truthy(has_std_parse))), scan_ns(al_fx_sub(al_sys_time_ns(), t_scan0)), t_comp0(al_sys_time_ns()), std_x2(xal_path_join(cache_dir, al_cat("_stdlib_", comp_key, ".xao2"))), std_raw0(al_if(al_truthy(include_stdlib), [&]() { return xal_read_authentic(secret, std_x2); }, [&]() { return nullptr; })), std_hit((al_truthy(include_stdlib) ? (!al_is_null(std_raw0)) : true)), std_entry(
      [&]() -> AlVal {
        if (al_equal(target, "aarch64-linux")) {
          return "xa-compile-stdlib-xao-a64";
        } else {
          return "xa-compile-stdlib-xao-air-x64";
        }
      }()
    ), bj0(
      [&]() -> AlVal {
        if (al_truthy(include_stdlib) && (!al_truthy(std_hit))) {
          return al_list(
            std::vector<AlVal>{
              al_sym("base"),
              compiler_bin,
              std_entry,
              "_stdlib",
              cache_dir,
              std_x2,
              int64_t{500000},
              secret,
              tc_mode,
            }
          );
        } else {
          return nullptr;
        }
      }()
    ), base_jobs(al_if(al_truthy(rt_seq_job), [&]() { return al_cons(rt_seq_job, bj0); }, [&]() { return bj0; })), [&]() -> AlVal {
      const auto [xif_jobs, xif_xps] = xal_xif_collect_loop_with(
        user_paths,
        eff_paths,
        hashes,
        sizes,
        int64_t{0},
        comp_key,
        cache_dir,
        compiler_bin,
        secret,
        eff_src_map,
        nullptr,
        nullptr
      );
      return nullptr;
    }(), fail_if(xal_run_compile_jobs(al_append(base_jobs, xif_jobs), nw)), std_raw(al_if((al_truthy(include_stdlib) && al_is_null(std_raw0)), [&]() { return xal_read_authentic(secret, std_x2); }, [&]() { return std_raw0; })), bind_ok(
      std_obj(serr),
      [&]() -> AlVal {
        if (al_truthy(include_stdlib)) {
          if (al_is_null(std_raw)) {
            return al_values(nullptr, al_cat("Missing or unauthenticated XAO2 cache file: ", std_x2));
          } else {
            return xal_decode_xao2_safe(std_raw);
          }
        } else {
          return al_values(nullptr, nullptr);
        }
      }()
    ), gmap0(
      [&]() -> AlVal {
        if (al_truthy(include_stdlib)) {
          const auto eb = al_at_c<14>(std_obj);
          return xal_seed_stdlib_sigs(eb, int64_t{0}, al_len(eb), AlMap{});
        } else {
          return AlMap{};
        }
      }()
    ), umap0(al_if(al_truthy(include_stdlib), [&]() { return xal_unpack_u64_map(al_at_c<16>(std_obj)); }, [&]() { return AlMap{}; })), cmap0(al_if(al_truthy(include_stdlib), [&]() { return xal_unpack_u64_map(al_at_c<18>(std_obj)); }, [&]() { return AlMap{}; })), [&]() -> AlVal {
      const auto [gmap1, umap, cmap] = xal_merge_all_sigs(sums, gmap0, umap0, cmap0);
      return nullptr;
    }(), bind_ok(imap0(lerr), xal_xif_load_all(xif_xps, secret, int64_t{0}, AlMap{})), fail_if(
      al_or(
        xal_xif_dup_check(int64_t{0}, al_len(xif_xps), imap0, user_paths, AlMap{}),
        [&]() -> AlVal {
          return [&]() -> AlVal {
            if (al_truthy(xal_xif_any_trait_p(int64_t{0}, al_len(xif_xps), imap0))) {
              const auto n_u = al_len(xif_xps);
              const auto mod_exps = xal_prelude_mod_exports(pre_txt, xal_imap_mod_exports(int64_t{0}, n_u, imap0, AlMap{}));
              const auto mowners = xal_merge_owner_map(
                xme_mowners,
                xal_prelude_macro_owners(
                  pre_txt,
                  n_user,
                  xal_macro_owner_map(user_paths, int64_t{0}, AlMap{})
                )
              );
              const auto iowners = xal_merge_owner_map(
                xme_iowners,
                xal_import_owner_map(user_paths, mod_exps, int64_t{0}, AlMap{})
              );
              const auto sowners = xal_scope_owner_map(user_paths, mod_exps, int64_t{0}, AlMap{});
              return xal_xif_trait_collide_check_with(
                imap0,
                sums,
                n_u,
                user_paths,
                mowners,
                iowners,
                sowners
              );
            } else {
              return nullptr;
            }
          }();
        }
      )
    ), bind_ok(
      imap(rerr),
      xal_xif_refine(
        imap0,
        xal_xif_context(imap0, n_user, AlMap{}),
        sums,
        user_paths,
        eff_paths,
        hashes,
        sizes,
        comp_key,
        cache_dir,
        compiler_bin,
        secret,
        eff_src_map,
        nw
      )
    ), sovr(xal_stdlib_overrides(sums, gmap0, AlMap{})), ictx(
      xal_xif_with_pins(
        xal_xif_context(
          imap,
          n_user,
          xal_sig_stdlib_overrides(int64_t{0}, n_user, imap, gmap0, sovr)
        ),
        xal_dbase_pins(imap0, n_user)
      )
    ), [&]() -> AlVal {
      const auto [gmap, umap2, cmap1] = xal_sig_override_sigs(
        al_map_keys(al_at_c<2>(ictx)),
        al_at_c<2>(ictx),
        al_at_c<4>(ictx),
        sovr,
        xal_xif_seed_gmap(al_map_keys(al_at_c<2>(ictx)), al_at_c<2>(ictx), gmap1),
        umap,
        cmap
      );
      return nullptr;
    }(), cmap2(xal_xif_seed_impl_caps(al_map_keys(al_at_c<2>(ictx)), al_at_c<2>(ictx), cmap1)), raws0(
      [&]() -> AlVal {
        const auto m0 = al_if(al_truthy(rt_raw), [&]() { return al_put(AlMap{}, rt_x2, rt_raw); }, [&]() { return AlMap{}; });
        if (al_truthy(std_raw)) {
          return al_put(m0, std_x2, std_raw);
        } else {
          return m0;
        }
      }()
    ), [&]() -> AlVal {
      const auto [user_x2s, comp_jobs, uhits, umisses, raws_map] = xal_plan_all_objs(
        user_paths,
        eff_paths,
        hashes,
        sizes,
        sums,
        std::vector<AlVal>{
          compiler_bin,
          comp_key,
          cache_dir,
          gmap,
          umap2,
          cmap2,
          secret,
          ictx,
          al_cons(target, tc_mode),
        },
        raws0
      );
      return nullptr;
    }(), fail_if(xal_run_compile_jobs(comp_jobs, nw)), all_x2s(al_cons(rt_x2, al_if(al_truthy(include_stdlib), [&]() { return al_cons(std_x2, user_x2s); }, [&]() { return user_x2s; }))), btot(al_fx_add(int64_t{1}, (al_truthy(include_stdlib) ? int64_t{1} : int64_t{0}))), bhits(al_fx_add((al_truthy(rt_hit) ? int64_t{1} : int64_t{0}), ((al_truthy(include_stdlib) && al_truthy(std_hit)) ? int64_t{1} : int64_t{0}))), hits(al_fx_add(bhits, uhits)), misses_tot(al_fx_add(al_fx_sub(btot, bhits), umisses)), meta(
      std::vector<AlVal>{
        out_elf,
        manifest_path,
        compiler_label,
        cache_dir,
        n_user,
        include_stdlib,
        hits,
        misses_tot,
        uhits,
        umisses,
        rt_hit,
        std_hit,
        nw,
        bss_size,
        secret,
      }
    )),
    std::vector<AlVal>{all_x2s, meta, scan_ns, t_comp0, nullptr, raws_map}
  );
}

/// Wrap an incremental-pipeline error in its 6-slot result vector `#(nil nil 0 0 err nil)`.
// local
[[nodiscard]] std::vector<AlVal> xal_pipe_fail(auto err) {
  return std::vector<AlVal>{nullptr, nullptr, int64_t{0}, int64_t{0}, err, nullptr};
}

/// Validate target/mode flags (`-O2` works on x86_64-linux and aarch64-linux; `--acr` is x86_64-linux only)
/// and probe the exact compiler snapshot before enabling verified jobs.
// effects: (!io !fs !exec !actors !try)
[[nodiscard]] AlVal xal_run_miss_build(auto user_paths, auto fstats, auto src_map, auto mkey, auto plan_path, auto manifest_path, auto out_elf, auto compiler_bin, auto comp_bytes, auto comp_key, auto compiler_label, auto secret, auto target, auto is_a64, auto cache_dir, auto nw, auto bss_size, auto t_tot0, auto t_scan0, auto stage_info, auto tc_mode) {
  if (al_truthy(is_a64) && (!(al_equal(xal_acr_mode_of(al_narrow<std::string>(tc_mode)), "")))) {
    return xal_fail_staged(
      stage_info,
      "--acr / --acr-coop in alien-link is currently supported for x86_64-linux only"
    );
  } else if (al_truthy(xal_verify_ir_mode_p(tc_mode)) &&
    (!xal_compiler_verify_ir_p(al_narrow<std::string>(compiler_bin)))) {
    return xal_fail_staged(stage_info, "Compiler does not support --verify-ir");
  } else {
    return xal_run_miss_build_checked(
      user_paths,
      fstats,
      src_map,
      mkey,
      plan_path,
      manifest_path,
      out_elf,
      compiler_bin,
      comp_bytes,
      comp_key,
      compiler_label,
      secret,
      target,
      is_a64,
      cache_dir,
      nw,
      bss_size,
      t_tot0,
      t_scan0,
      stage_info,
      tc_mode
    );
  }
}

/// Execute the object pipeline with the accepted compiler and save the authenticated plan.
// local
// effects: (!io !fs !exec !actors !try)
[[nodiscard]] AlVal xal_run_miss_build_checked(auto user_paths, auto fstats, auto src_map, auto mkey, auto plan_path, auto manifest_path, auto out_elf, auto compiler_bin, auto comp_bytes, auto comp_key, auto compiler_label, auto secret, auto target, auto is_a64, auto cache_dir, auto nw, auto bss_size, auto t_tot0, auto t_scan0, auto stage_info, auto tc_mode) {
  const auto acr_p = (!(al_equal(xal_acr_mode_of(al_narrow<std::string>(tc_mode)), "")));
  const auto rt_x2 = [&]() -> AlVal {
    if (al_truthy(acr_p)) {
      return xal_path_join(
        cache_dir,
        al_cat("_runtime_acr_", xal_rt_acr_key(
          al_narrow<std::string>(target),
          al_narrow<std::string>(comp_key),
          comp_bytes
        ), ".xao2")
      );
    } else {
      return xal_path_join(cache_dir, al_cat("_runtime_", comp_key, ".xao2"));
    }
  }();
  const auto rt_raw = xal_read_authentic(secret, rt_x2);
  const auto rt_hit = (!al_is_null(rt_raw));
  const auto rt_entry = [&]() -> AlVal {
    if (al_equal(target, "aarch64-linux")) {
      return "xa-compile-rt-xao-a64";
    } else if (al_truthy(acr_p)) {
      return "xa-compile-rt-acr-xao-air-x64";
    } else {
      return "xa-compile-rt-xao-air-x64";
    }
  }();
  const auto rt_bmode = [&]() -> AlVal {
    if (al_truthy(is_a64)) {
      const auto m0 = [&]() -> AlVal {
        if (al_string_find(tc_mode, "+no-a64-lse", int64_t{0}) >= int64_t{0}) {
          return "+no-a64-lse";
        } else if (al_string_find(tc_mode, "+a64-lse", int64_t{0}) >= int64_t{0}) {
          return "+a64-lse";
        } else {
          return "";
        }
      }();
      const auto m1 = [&]() -> AlVal {
        if (al_string_find(tc_mode, "+no-a64-dotprod", int64_t{0}) >= int64_t{0}) {
          return al_cat(m0, "+no-a64-dotprod");
        } else if (al_string_find(tc_mode, "+a64-dotprod", int64_t{0}) >= int64_t{0}) {
          return al_cat(m0, "+a64-dotprod");
        } else {
          return m0;
        }
      }();
      if (al_equal(m1, "")) {
        return nullptr;
      } else {
        return m1;
      }
    } else {
      return nullptr;
    }
  }();
  const auto rt_job = [&]() -> AlVal {
    if (!al_truthy(rt_hit)) {
      if (al_truthy(rt_bmode)) {
        return std::vector<AlVal>{
          al_sym("base"),
          compiler_bin,
          rt_entry,
          (al_truthy(acr_p) ? "_runtime_acr" : "_runtime"),
          cache_dir,
          rt_x2,
          int64_t{200000},
          secret,
          rt_bmode,
        };
      } else {
        return std::vector<AlVal>{
          al_sym("base"),
          compiler_bin,
          rt_entry,
          (al_truthy(acr_p) ? "_runtime_acr" : "_runtime"),
          cache_dir,
          rt_x2,
          int64_t{200000},
          secret,
        };
      }
    } else {
      return nullptr;
    }
  }();
  const auto rt_pid = al_if((al_truthy(rt_job) && (nw > int64_t{1})), [&]() { return al_spawn(xal_rt_compile_worker, al_list(al_self(), rt_job)); }, [&]() { return nullptr; });
  const auto rt_seq_job = al_if((al_truthy(rt_job) && (nw <= int64_t{1})), [&]() { return rt_job; }, [&]() { return nullptr; });
  const auto pres = xal_t21a_run_pipe(
    [=]() -> AlVal {
      return xal_incr_pipeline(
        user_paths,
        fstats,
        src_map,
        rt_x2,
        rt_hit,
        rt_raw,
        rt_seq_job,
        manifest_path,
        out_elf,
        compiler_bin,
        comp_key,
        compiler_label,
        secret,
        target,
        is_a64,
        cache_dir,
        nw,
        bss_size,
        t_scan0,
        tc_mode
      );
    }
  );
  const auto rt_err = xal_join_rt_actor(rt_pid);
  const auto pipe_err = al_at_c<4>(pres);
  if (al_truthy(pipe_err)) {
    return xal_fail_staged(stage_info, pipe_err);
  } else if (al_truthy(rt_err)) {
    return xal_fail_staged(stage_info, rt_err);
  } else {
    const auto all_x2s = al_at_c<0>(pres);
    const auto meta = al_at_c<1>(pres);
    const auto scan_ns = al_at_c<2>(pres);
    const auto comp_ns = al_fx_sub(al_sys_time_ns(), al_at_c<3>(pres));
    const auto raws_map = al_at_c<5>(pres);
    [[maybe_unused]] const auto _sp = xal_save_plan(secret, plan_path, mkey, al_at_c<5>(meta), all_x2s);
    return xal_finish_build_staged(
      all_x2s,
      nullptr,
      raws_map,
      meta,
      t_tot0,
      scan_ns,
      comp_ns,
      stage_info
    );
  }
}

/// Ensure a bit-for-bit verified content-addressed compiler snapshot exists in the private 0700 cache-dir (mode 0700).
// effects: (!io !fs !try)
[[nodiscard]] AlVal xal_ensure_cached_compiler_snap(auto cache_dir, auto comp_key, auto comp_bytes) {
  const auto snap = xal_path_join(cache_dir, al_cat("_compiler_", comp_key, ".bin"));
  const auto st = xal_lstat_quiet(snap);
  if (al_truthy(st) &&
    ((al_nth(int64_t{2}, st) & int64_t{61440}) == int64_t{32768}) &&
    (al_head(st) == al_len(comp_bytes)) &&
    (!((al_nth(int64_t{2}, st) & int64_t{64}) == int64_t{0})) &&
    al_truthy([&]() -> AlVal {
      const auto existing = xal_read_input(snap);
      return al_and(existing, [&]() -> AlVal { return al_equal(existing, comp_bytes); });
    }())) {
    return snap;
  } else {
    const auto wr = al_try([=]() -> AlVal {
      return xal_atomic_write(comp_bytes, snap, int64_t{448}, "comp");
    });
    if (al_eq(al_at_c<0>(wr), al_sym("ok")) && al_truthy(al_at_c<1>(wr))) {
      return snap;
    } else {
      return nullptr;
    }
  }
}

/// Materialize the in-memory compiler bytes into a persistent content-addressed cache snapshot (or staging fallback) on plan miss, then run the build.
// effects: (!io !fs !exec !actors !try)
[[nodiscard]] std::tuple<AlVal, AlVal> xal_run_miss_with_compiler(auto user_paths, auto fstats, auto src_map, auto mkey, auto plan_path, auto manifest_path, auto out_elf, auto compiler_bin, auto comp_bytes, auto comp_key, auto compiler_label, auto secret, auto target, auto is_a64, auto cache_dir, auto nw, auto bss_size, auto t_tot0, auto t_scan0, auto stage_info, auto tc_mode) {
  if (!al_is_null(compiler_bin)) {
    return xal_run_miss_build(
      user_paths,
      fstats,
      src_map,
      mkey,
      plan_path,
      manifest_path,
      out_elf,
      compiler_bin,
      comp_bytes,
      comp_key,
      compiler_label,
      secret,
      target,
      is_a64,
      cache_dir,
      nw,
      bss_size,
      t_tot0,
      t_scan0,
      stage_info,
      tc_mode
    );
  } else if (al_is_null(comp_bytes)) {
    return xal_fail_staged(stage_info, "Cannot write the native compiler snapshot");
  } else {
    const auto cached_snap = xal_ensure_cached_compiler_snap(cache_dir, comp_key, comp_bytes);
    if (al_truthy(cached_snap)) {
      return xal_run_miss_build(
        user_paths,
        fstats,
        src_map,
        mkey,
        plan_path,
        manifest_path,
        out_elf,
        cached_snap,
        comp_bytes,
        comp_key,
        compiler_label,
        secret,
        target,
        is_a64,
        cache_dir,
        nw,
        bss_size,
        t_tot0,
        t_scan0,
        stage_info,
        tc_mode
      );
    } else {
      const auto [dir, err] = xal_output_staging(out_elf);
      if (al_truthy(err)) {
        return xal_fail_staged(stage_info, err);
      } else {
        const auto snapshot = xal_path_join(dir, "compiler");
        const auto written = al_try([=]() -> AlVal {
          return bytes_write_file(comp_bytes, snapshot, int64_t{448});
        });
        if (al_eq(al_at_c<0>(written), al_sym("ok"))) {
          const auto [stats, build_err] = xal_run_miss_build(
            user_paths,
            fstats,
            src_map,
            mkey,
            plan_path,
            manifest_path,
            out_elf,
            snapshot,
            comp_bytes,
            comp_key,
            compiler_label,
            secret,
            target,
            is_a64,
            cache_dir,
            nw,
            bss_size,
            t_tot0,
            t_scan0,
            stage_info,
            tc_mode
          );
          (void)(xal_rm_temp_dir(dir));
          return std::make_tuple(stats, build_err);
        } else {
          (void)(xal_rm_temp_dir(dir));
          (void)(xal_cleanup_stage_info(stage_info));
          return std::make_tuple(nullptr, "Cannot write the native compiler snapshot");
        }
      }
    }
  }
}

/// Run an incremental manifest build using a private compiler snapshot (lazy on plan hit), checking aliases, trying the XPL2 plan fast path, and linking.
// effects: (!io !fs !exec !actors !try)
[[nodiscard]] AlVal xal_build_manifest_private(std::string manifest_path, std::string out_elf, std::vector<AlVal> compiler, std::string cache_dir, XalIntpair wb_pair) {
  const auto workers = al_head(wb_pair);
  const auto bss_size = al_tail(wb_pair);
  const auto t_tot0 = al_sys_time_ns();
  const auto compiler_bin = al_at_c<0>(compiler);
  const auto comp_key = al_at_c<1>(compiler);
  const auto compiler_label = al_at_c<2>(compiler);
  const auto secret = al_at_c<3>(compiler);
  const auto raw_target = al_vec_get_or(compiler, int64_t{4}, "x86_64-linux");
  const auto key_path = al_vec_get_or(compiler, int64_t{5}, nullptr);
  const auto staging_dir = al_vec_get_or(compiler, int64_t{6}, nullptr);
  const auto comp_bytes = al_vec_get_or(compiler, int64_t{7}, nullptr);
  const auto stage_info = al_vec_get_or(compiler, int64_t{8}, nullptr);
  const auto pre_upaths = al_vec_get_or(compiler, int64_t{9}, nullptr);
  const auto tc_mode = al_vec_get_or(compiler, int64_t{10}, "");
  const auto target = xal_norm_target(((al_is_null(raw_target) || al_equal(raw_target, "")) ? al_str("x86_64-linux") : al_str(raw_target)));
  const auto is_a64 = al_equal(target, "aarch64-linux");
  if (al_is_null(target)) {
    return xal_fail_staged(
      stage_info,
      al_cat("Invalid target (expected x86_64-linux, aarch64-linux, aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim, or x86_64-pc-windows-msvc): ", raw_target)
    );
  } else if ((workers < int64_t{0}) || (workers > int64_t{64})) {
    return xal_fail_staged(stage_info, "Invalid workers (must be 0..64)");
  } else if ((bss_size < int64_t{0}) || (bss_size > int64_t{268435456})) {
    return xal_fail_staged(stage_info, "Invalid bss-size (must be 0..268435456)");
  } else if (xal_dbg_mode_p(tc_mode) &&
    (!(al_equal(target, "x86_64-linux") || al_equal(target, "aarch64-linux")))) {
    return xal_fail_staged(
      stage_info,
      al_cat("-g / --debug-prefix-map is only supported on Linux ELF64 targets (x86_64-linux, aarch64-linux), not ", target)
    );
  } else if (al_equal(target, "aarch64-apple-darwin")) {
    return xal_build_macho_manifest(manifest_path, out_elf, compiler, cache_dir, wb_pair, t_tot0);
  } else if (al_equal(target, "aarch64-apple-ios") ||
    al_equal(target, "aarch64-apple-ios-sim") ||
    al_equal(target, "x86_64-pc-windows-msvc")) {
    return xal_build_ext_target_manifest(
      target,
      manifest_path,
      out_elf,
      compiler,
      cache_dir,
      wb_pair,
      t_tot0
    );
  } else if (xal_dbg_mode_p(tc_mode)) {
    return xal_build_linux_dbg_manifest(
      target,
      manifest_path,
      out_elf,
      compiler,
      cache_dir,
      wb_pair,
      t_tot0
    );
  } else {
    return xal_let_chain(
      xal_fail_staged(stage_info),
      (nw(al_if((workers <= int64_t{0}), [&]() { return int64_t{4}; }, [&]() { return workers; })))(t_scan0(al_sys_time_ns()), plan_path(xal_path_join(cache_dir, xal_plan_file_name_for(target))), bind_ok(
        calias(cerr),
        xal_output_cache_alias(out_elf, cache_dir, key_path, plan_path, staging_dir)
      ), fail_if(calias), [&]() -> AlVal {
        const auto [user_paths, merr] = [&]() -> std::tuple<AlVal, AlVal> {
          if (al_truthy(pre_upaths)) {
            return std::make_tuple(pre_upaths, nullptr);
          } else {
            return xal_read_manifest(manifest_path);
          }
        }();
        return nullptr;
      }(), [&]() -> AlVal {
        const auto [alias, alias_err] = [&]() -> std::tuple<AlVal, AlVal> {
          if ((!al_truthy(merr)) && al_is_null(pre_upaths)) {
            return xal_output_input_alias(
              out_elf,
              al_cons(compiler_label, al_cons(manifest_path, user_paths))
            );
          } else {
            return std::make_tuple(nullptr, nullptr);
          }
        }();
        return nullptr;
      }(), fail_if(merr), fail_if(alias_err), fail_when(alias, al_cat("XAO output aliases a build input: ", alias)), bind_ok(fstats(src_map, ferr), xal_hash_all_sources_with_srcs(user_paths, nw)), n_user(xal_list_len(user_paths)), mkey(xal_manifest_key(comp_key, fstats)), [&]() -> AlVal {
        const auto [plan_ok, p_inc_std, p_x2s, p_raws] = xal_try_load_plan_par(secret, plan_path, mkey, cache_dir, nw);
        return nullptr;
      }()),
      [&]() -> AlVal {
        if (al_truthy(plan_ok)) {
          const auto scan_ns = al_fx_sub(al_sys_time_ns(), t_scan0);
          const auto n_all = xal_list_len(p_x2s);
          const auto meta = std::vector<AlVal>{
            out_elf,
            manifest_path,
            compiler_label,
            cache_dir,
            n_user,
            p_inc_std,
            n_all,
            int64_t{0},
            n_user,
            int64_t{0},
            true,
            true,
            nw,
            bss_size,
            secret,
          };
          return xal_finish_build_staged(
            p_x2s,
            p_raws,
            nullptr,
            meta,
            t_tot0,
            scan_ns,
            int64_t{0},
            stage_info
          );
        } else {
          const auto dup_err = xal_manifest_dup_err_with_srcs(user_paths, nw, src_map);
          if (al_is_str(dup_err)) {
            return xal_fail_staged(stage_info, dup_err);
          } else {
            return xal_run_miss_with_compiler(
              user_paths,
              fstats,
              src_map,
              mkey,
              plan_path,
              manifest_path,
              out_elf,
              compiler_bin,
              comp_bytes,
              comp_key,
              compiler_label,
              secret,
              target,
              is_a64,
              cache_dir,
              nw,
              bss_size,
              t_tot0,
              t_scan0,
              stage_info,
              tc_mode
            );
          }
        }
      }()
    );
  }
}

/// Module prefix of a qualified name (`m` of `m/f`), or "" for an unqualified name, as `xa-tr-name-mod` reads it.
[[nodiscard]] std::string xal_tgen_mod_of(std::string nm) {
  const auto sl = xal_xif_last_slash(nm, int64_t{0}, al_len(nm), int64_t{-1});
  if (sl <= int64_t{0}) {
    return "";
  } else {
    return al_sub(nm, int64_t{0}, sl);
  }
}

/// A published name: non-empty, lowercase, outside the reserved `__xat_` namespace.
[[nodiscard]] bool xal_tgen_name_p(auto nm) {
  return (al_is_str(nm) &&
    (al_len(nm) > int64_t{0}) &&
    al_equal(nm, al_string_downcase(nm)) &&
    (al_string_find(nm, "__xat_", int64_t{0}) < int64_t{0}));
}

/// An integer in `[lo, hi)`.
[[nodiscard]] bool xal_tgen_int_in_p(auto x, int64_t lo, int64_t hi) {
  return (al_is_int(x) && (!al_is_f64(x)) && (x >= lo) && (x < hi));
}

/// One generic header entry: a bare type or effect parameter, or a constrained `(a Trait ...)` list of symbols.
[[nodiscard]] bool xal_tgen_tp_p(auto x) {
  return ((al_is_sym(x) && (!al_is_null(x))) ||
    (al_is_pair(x) &&
      al_truthy(xal_xif_proper_list_p(x)) &&
      al_is_pair(al_tail(x)) &&
      al_truthy(xal_xif_sym_list_p(x))));
}

/// Every entry of a header tail is a valid generic parameter, and at least one (`seen`) carries a trait constraint.
[[nodiscard]] bool xal_tgen_tps_p(auto xs, bool seen) {
  if (al_is_null(xs)) {
    return seen;
  } else if (al_is_pair(xs) &&
    al_is_sym(al_head(xs)) &&
    al_equal(al_string_downcase(al_str(al_head(xs))), ":where")) {
    return al_truthy(xal_t15_where_p(al_tail(xs)));
  } else if (al_is_pair(xs) && xal_tgen_tp_p(al_head(xs))) {
    return xal_tgen_tps_p(al_tail(xs), (seen || al_is_pair(al_head(xs))));
  } else {
    return false;
  }
}

/// The template definition: a proper `def`/`def-`/`defun`/`defun-local` form defining exactly `nm` under a
/// constrained generic header, with a proper parameter list and a body.
[[nodiscard]] bool xal_tgen_def_p(auto f, std::string nm) {
  return (al_is_pair(f) &&
    al_truthy(xal_xif_proper_list_p(f)) &&
    (xal_list_len(f) >= int64_t{4}) &&
    al_is_sym(al_head(f)) &&
    (!al_is_null(al_head(f))) &&
    al_truthy([&]() -> AlVal {
      const auto h = al_string_downcase(al_str(al_head(f)));
      return (al_equal(h, "def") ||
        al_equal(h, "def-") ||
        al_equal(h, "defun") ||
        al_equal(h, "defun-local"));
    }()) &&
    al_truthy([&]() -> AlVal {
      const auto hdr = al_nth(int64_t{1}, f);
      return al_and(
        al_is_pair(hdr),
        [&]() -> AlVal {
          return al_and(
            xal_xif_proper_list_p(hdr),
            [&]() -> AlVal {
              return (al_is_sym(al_head(hdr)) &&
                (!al_is_null(al_head(hdr))) &&
                al_equal(al_string_downcase(al_str(al_head(hdr))), nm) &&
                xal_tgen_tps_p(al_tail(hdr), false));
            }
          );
        }
      );
    }()) &&
    al_truthy(xal_xif_proper_list_p(al_nth(int64_t{2}, f))) &&
    xal_tgen_has_body_p(al_tail(al_tail(al_tail(f)))));
}

/// The link list: `("<fn>" <ar> <umask> <cmask> <pub> <stub>)` entries naming functions of the template's own module
/// (a top-level template links only public top-level functions), an arity below 4096, a non-negative fixnum unique
/// mask, a capability mask of defined bits (0..9) and a body-less `defun` stub of exactly that name and arity.
[[nodiscard]] bool xal_tgen_links_p(auto ls, std::string mod) {
  if (al_is_null(ls)) {
    return true;
  } else if (!al_is_pair(ls)) {
    return false;
  } else {
    const auto e = al_head(ls);
    return (al_is_pair(e) &&
      al_truthy(xal_xif_proper_list_p(e)) &&
      (xal_list_len(e) == int64_t{6}) &&
      xal_tgen_name_p(al_nth(int64_t{0}, e)) &&
      al_equal(xal_tgen_mod_of(al_nth(int64_t{0}, e)), mod) &&
      xal_tgen_int_in_p(al_nth(int64_t{1}, e), int64_t{0}, int64_t{4096}) &&
      al_is_int(al_nth(int64_t{2}, e)) &&
      (!(al_is_f64(al_nth(int64_t{2}, e)))) &&
      (al_nth(int64_t{2}, e) >= int64_t{0}) &&
      (al_nth(int64_t{2}, e) <= int64_t{1152921504606846975LL}) &&
      xal_tgen_int_in_p(al_nth(int64_t{3}, e), int64_t{0}, int64_t{1024}) &&
      (al_is_null(al_nth(int64_t{4}, e)) || al_eq(al_nth(int64_t{4}, e), true)) &&
      ((!(al_equal(mod, ""))) || al_eq(al_nth(int64_t{4}, e), true)) &&
      xal_tgen_stub_p(al_nth(int64_t{5}, e), al_nth(int64_t{0}, e), al_nth(int64_t{1}, e)) &&
      xal_tgen_links_p(al_tail(ls), mod));
  }
}

/// The tail of a stub after its parameters: an optional `-> <ret>`, an optional capability spec, then the `nil` body.
[[nodiscard]] bool xal_tgen_stub_tail_p(auto xs) {
  const auto r1 = al_if((al_is_pair(xs) && al_eq(al_head(xs), al_sym("->")) && al_is_pair(al_tail(xs))), [&]() { return al_tail(al_tail(xs)); }, [&]() { return xs; });
  const auto r2 = al_if((al_is_pair(r1) && al_is_pair(al_tail(r1)) && xal_tgen_cap_spec_p(al_head(r1))), [&]() { return al_tail(r1); }, [&]() { return r1; });
  return (al_is_pair(r2) && al_is_null(al_head(r2)) && al_is_null(al_tail(r2)));
}

/// A capability spec: a `!cap` symbol or a non-empty proper list of them.
[[nodiscard]] bool xal_tgen_cap_spec_p(auto x) {
  return (xal_tgen_bang_p(x) ||
    (al_is_pair(x) && al_truthy(xal_xif_proper_list_p(x)) && xal_tgen_all_bang_p(x)));
}

/// A non-nil symbol spelled with a leading `!`.
[[nodiscard]] bool xal_tgen_bang_p(auto x) {
  return (al_is_sym(x) &&
    (!al_is_null(x)) &&
    (al_len(al_str(x)) > int64_t{1}) &&
    (al_at_c<0>(al_str(x)) == int64_t{33}));
}

/// Every element of a proper list is a `!` symbol.
[[nodiscard]] bool xal_tgen_all_bang_p(auto xs) {
  if (al_is_null(xs)) {
    return true;
  } else if (xal_tgen_bang_p(al_head(xs))) {
    return xal_tgen_all_bang_p(al_tail(xs));
  } else {
    return false;
  }
}

/// A template body follows the parameters, an optional `-> <ret>` and an optional capability spec.
[[nodiscard]] bool xal_tgen_has_body_p(auto xs) {
  const auto r1 = al_if((al_is_pair(xs) && al_eq(al_head(xs), al_sym("->")) && al_is_pair(al_tail(xs))), [&]() { return al_tail(al_tail(xs)); }, [&]() { return xs; });
  const auto r2 = al_if((al_is_pair(r1) && al_is_pair(al_tail(r1)) && xal_tgen_cap_spec_p(al_head(r1))), [&]() { return al_tail(r1); }, [&]() { return r1; });
  return al_is_pair(r2);
}

/// A link-list signature stub: `(defun <hdr> (<params>) [-> <ret>] [<caps>] nil)` defining exactly `nm` under a plain
/// or unconstrained generic header, with `ar` parameters and no `&rest` tail.
[[nodiscard]] bool xal_tgen_stub_p(auto st, std::string nm, int64_t ar) {
  return (al_is_pair(st) &&
    al_truthy(xal_xif_proper_list_p(st)) &&
    al_eq(al_head(st), al_sym("defun")) &&
    (xal_list_len(st) >= int64_t{4}) &&
    xal_tgen_stub_tail_p(al_tail(al_tail(al_tail(st)))) &&
    al_truthy([&]() -> AlVal {
      const auto hdr = al_nth(int64_t{1}, st);
      return al_or(
        (al_is_sym(hdr) && (!al_is_null(hdr)) && al_equal(al_string_downcase(al_str(hdr)), nm)),
        [&]() -> AlVal {
          return al_and(
            al_is_pair(hdr),
            [&]() -> AlVal {
              return al_and(
                xal_xif_proper_list_p(hdr),
                [&]() -> AlVal {
                  return al_and(
                    al_is_sym(al_head(hdr)),
                    [&]() -> AlVal {
                      return al_and(
                        (!al_is_null(al_head(hdr))),
                        [&]() -> AlVal {
                          return al_and(
                            al_equal(al_string_downcase(al_str(al_head(hdr))), nm),
                            [&]() -> AlVal {
                              return xal_xif_sym_list_p(al_tail(hdr));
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
    }()) &&
    al_truthy(xal_xif_proper_list_p(al_nth(int64_t{2}, st))) &&
    (!(xal_tgen_has_rest_p(al_nth(int64_t{2}, st)))) &&
    (xal_xif_param_count(al_nth(int64_t{2}, st), int64_t{0}) == ar));
}

/// Whether a parameter list carries an `&rest` marker.
[[nodiscard]] bool xal_tgen_has_rest_p(auto ps) {
  if (!al_is_pair(ps)) {
    return false;
  } else if (al_is_sym(al_head(ps)) &&
    (!al_is_null(al_head(ps))) &&
    al_equal(al_string_downcase(al_str(al_head(ps))), "&rest")) {
    return true;
  } else {
    return xal_tgen_has_rest_p(al_tail(ps));
  }
}

/// Validate one parsed `__xa_tgen_meta` record, mirroring `xa-tgx-valid-meta-p` in src/xa_comp_traits.aln.
[[nodiscard]] bool xal_tgen_valid_p(auto f) {
  return (al_is_pair(f) &&
    al_truthy(xal_xif_proper_list_p(f)) &&
    (xal_list_len(f) == int64_t{6}) &&
    xal_tgen_name_p(al_nth(int64_t{1}, f)) &&
    (al_is_null(al_nth(int64_t{2}, f)) || al_eq(al_nth(int64_t{2}, f), true)) &&
    xal_tgen_def_p(al_nth(int64_t{3}, f), al_nth(int64_t{1}, f)) &&
    xal_tgen_links_p(al_nth(int64_t{4}, f), xal_tgen_mod_of(al_nth(int64_t{1}, f))) &&
    xal_tgen_frees_p(al_nth(int64_t{5}, f)));
}

/// The free-reference list: a proper list of published names.
[[nodiscard]] bool xal_tgen_frees_p(auto xs) {
  if (al_is_null(xs)) {
    return true;
  } else if (al_is_pair(xs) && xal_tgen_name_p(al_head(xs))) {
    return xal_tgen_frees_p(al_tail(xs));
  } else {
    return false;
  }
}

/// Parsed `__xa_tgen_meta` records among a list of pulled metadata texts, plus the import shape of the Wave-T18E
/// parameterized-impl and default-method records (`xal-xu-tgen-forms`), whose link and free lists work the same way.
[[nodiscard]] std::vector<AlVal> xal_tgen_forms(XalStrlist metas, std::vector<AlVal> acc) {
  if (al_is_null(metas)) {
    return acc;
  } else {
    return xal_tgen_forms(
      al_tail(metas),
      [&]() -> AlVal {
        if (al_string_eq_at(al_head(metas), int64_t{0}, "(__xa_tgen_meta")) {
          const auto r = al_try_parse_lisp(al_head(metas));
          if (al_eq(al_at_c<0>(r), al_sym("ok")) && al_is_pair(al_at_c<1>(r))) {
            return al_cons(al_head(al_at_c<1>(r)), acc);
          } else {
            return acc;
          }
        } else {
          return xal_xu_tgen_forms(al_head(metas), acc);
        }
      }()
    );
  }
}

/// Adds every string of a list to a set unless `self` (the caller's own definitions) holds it.
[[nodiscard]] XalStrset xal_tgen_add_names(auto xs, XalStrset self, XalStrset acc) {
  if (!al_is_pair(xs)) {
    return acc;
  } else if (al_has(self, al_head(xs))) {
    return xal_tgen_add_names(al_tail(xs), self, acc);
  } else {
    return xal_tgen_add_names(al_tail(xs), self, al_put(acc, al_head(xs), true));
  }
}

/// Adds the link-list names of one record to a set unless `self` holds them.
[[nodiscard]] XalStrset xal_tgen_add_links(auto ls, XalStrset self, XalStrset acc) {
  if (!al_is_pair(ls)) {
    return acc;
  } else if (al_has(self, al_nth(int64_t{0}, al_head(ls)))) {
    return xal_tgen_add_links(al_tail(ls), self, acc);
  } else {
    return xal_tgen_add_links(
      al_tail(ls),
      self,
      al_put(acc, al_nth(int64_t{0}, al_head(ls)), true)
    );
  }
}

/// The candidate references the imported templates of a record list add to a caller: each record's free
/// references and linked functions, never a name the caller defines itself (a caller definition must not be
/// overridden by an extern, and one that collides with a template reference is refused by the caller's compile).
[[nodiscard]] XalStrset xal_tgen_tokens(std::vector<AlVal> fs, XalStrset self, XalStrset acc) {
  if (al_list_empty(fs)) {
    return acc;
  } else {
    return xal_tgen_tokens(
      al_tail(fs),
      self,
      xal_tgen_add_links(
        al_nth(int64_t{4}, al_head(fs)),
        self,
        xal_tgen_add_names(al_nth(int64_t{5}, al_head(fs)), self, acc)
      )
    );
  }
}

/// Extern entry value of one link-list entry, in the `xal-ext-sig-val` shape.
[[nodiscard]] AlVal xal_tgen_ext_val(auto e) {
  const auto ar = al_nth(int64_t{1}, e);
  const auto um = al_nth(int64_t{2}, e);
  const auto cm = al_nth(int64_t{3}, e);
  if (cm > int64_t{0}) {
    return al_cons(ar, al_cons(um, cm));
  } else if (um > int64_t{0}) {
    return al_cons(ar, um);
  } else {
    return ar;
  }
}

/// Map of the externs the link lists of a record list declare, `name -> extern value`.
[[nodiscard]] std::unordered_map<std::string, AlVal> xal_tgen_link_map(std::vector<AlVal> fs, std::unordered_map<std::string, AlVal> acc) {
  if (al_list_empty(fs)) {
    return acc;
  } else {
    return xal_tgen_link_map(
      al_tail(fs),
      xal_tgen_link_map_one(al_nth(int64_t{4}, al_head(fs)), acc)
    );
  }
}

/// Adds one record's link-list entries to an extern map.
[[nodiscard]] std::unordered_map<std::string, AlVal> xal_tgen_link_map_one(auto ls, std::unordered_map<std::string, AlVal> acc) {
  if (!al_is_pair(ls)) {
    return acc;
  } else {
    return xal_tgen_link_map_one(
      al_tail(ls),
      al_put(acc, al_nth(int64_t{0}, al_head(ls)), xal_tgen_ext_val(al_head(ls)))
    );
  }
}

/// Pull closure of a unit's imported templates: their symbols are scanned like the unit's own candidate references,
/// pulling the sibling units and signatures they name, until no new symbol appears (bounded, since each round only
/// grows `toks`). Returns (vec mods sigs toks forms).
[[nodiscard]] std::vector<AlVal> xal_tgen_extend(int64_t self, std::vector<AlVal> ictx, auto mods, auto sigs, XalStrset toks, int64_t rounds, XalStrset own) {
  const auto fs = xal_tgen_forms(
    xal_xif_mods_metas(xal_xif_sort_fx(al_map_keys(mods)), al_at_c<0>(ictx), nullptr),
    {}
  );
  const auto ntoks = xal_tgen_tokens(fs, own, toks);
  if (al_list_empty(fs) || (al_len(ntoks) == al_len(toks)) || (rounds > int64_t{64})) {
    return std::vector<AlVal>{mods, sigs, ntoks, fs};
  } else {
    const auto bin = xal_xif_names_bin(xal_sort_str_list(al_map_keys(ntoks)), nullptr);
    const auto r = xal_xif_scan_cands(bin, int64_t{0}, al_len(bin), self, ictx, mods, sigs);
    const auto seed = xal_xif_closure_seed(
      al_map_keys(al_at_c<1>(r)),
      al_at_c<2>(ictx),
      al_map_keys(al_at_c<0>(r)),
      al_at_c<0>(ictx),
      nullptr
    );
    const auto m2 = xal_xif_meta_closure(seed, self, ictx, al_at_c<0>(r));
    return xal_tgen_extend(
      self,
      ictx,
      m2,
      al_at_c<1>(r),
      ntoks,
      al_fx_add(rounds, int64_t{1}),
      own
    );
  }
}

/// Adds the names of a packed `[u32 len, name]*` table to a set: applied to a unit's XSG8 pruned references, the
/// names it both references and defines itself (public, `def-` and module members alike).
[[nodiscard]] XalStrset xal_tgen_bin_names(std::string bin, int64_t pos, int64_t n, auto acc) {
  if (pos >= n) {
    return al_narrow<XalStrset>(acc);
  } else {
    const auto [nm, np] = xal_read_str_at(bin, pos);
    return xal_tgen_bin_names(bin, np, n, al_put(acc, nm, true));
  }
}

/// Adds the extern entries of a template link map that a unit's externs alist does not already carry.
[[nodiscard]] std::vector<XalStranypair> xal_tgen_add_externs(std::vector<XalStranypair> exts, std::unordered_map<std::string, AlVal> lm) {
  if (al_len(lm) == int64_t{0}) {
    return exts;
  } else {
    const auto have = xal_tgen_ext_names(exts, AlMap{});
    return xal_tgen_add_externs_loop(al_map_keys(lm), lm, have, exts);
  }
}

/// The names of an externs alist.
[[nodiscard]] XalStrset xal_tgen_ext_names(std::vector<XalStranypair> exts, XalStrset acc) {
  if (al_list_empty(exts)) {
    return acc;
  } else {
    return xal_tgen_ext_names(al_tail(exts), al_put(acc, al_head(al_head(exts)), true));
  }
}

/// Appends every link-map entry whose name `have` lacks.
[[nodiscard]] std::vector<XalStranypair> xal_tgen_add_externs_loop(XalStrlist ks, std::unordered_map<std::string, AlVal> lm, XalStrset have, std::vector<XalStranypair> acc) {
  if (al_is_null(ks)) {
    return acc;
  } else {
    return xal_tgen_add_externs_loop(
      al_tail(ks),
      lm,
      have,
      al_if(al_has(have, al_head(ks)), [&]() { return acc; }, [&]() { return al_cons(al_cons(al_head(ks), al_get(lm, al_head(ks))), acc); })
    );
  }
}

/// A COMDAT symbol: the function or closure symbol of a compiler-generated `__xat_` definition (a template instance
/// or impl helper). No source definition can spell such a name (compiler and linker reject it), and every unit derives
/// it identically from one published template and the manifest's single impl per `(trait, type)`.
[[nodiscard]] bool xal_comdat_sym_p(std::string sym) {
  return ((al_string_eq_at(sym, int64_t{0}, "xfn:") || al_string_eq_at(sym, int64_t{0}, "xclo:")) &&
    (al_string_find(sym, "__xat_", int64_t{0}) >= int64_t{0}));
}

/// Lowercase function name a `xfn:` / `xclo:` symbol carries (the CAP_EXPORT / UNIQ_EXPORT key).
[[nodiscard]] std::string xal_dup_sym_fn(std::string sym) {
  return al_string_downcase(al_sub(sym, (al_string_eq_at(sym, int64_t{0}, "xfn:") ? int64_t{4} : int64_t{5}), al_len(sym)));
}

/// Two definers of one COMDAT symbol must export the same capability, uniqueness and (Wave-T18) borrow masks for it.
[[nodiscard]] bool xal_comdat_agree_p(std::string sym, std::vector<AlVal> a, std::vector<AlVal> b) {
  const auto fn = xal_dup_sym_fn(sym);
  return (al_truthy(xal_t18c_comdat_bor_agree_p(fn, a, b)) &&
    al_equal(al_get(xal_unpack_u64_map(al_at_c<18>(a)), fn), al_get(xal_unpack_u64_map(al_at_c<18>(b)), fn)) &&
    al_equal(al_get(xal_unpack_u64_map(al_at_c<16>(a)), fn), al_get(xal_unpack_u64_map(al_at_c<16>(b)), fn)));
}

/// Wave-T15 (Section 3.6): two definers of one COMDAT symbol fold only when both record a generated-body identity
/// for it and the identities are equal; a missing or differing identity is a link error, never a fold. The compiler
/// records the identity as the `__xat_gid:<fn>` entry of the object's CAP_EXPORT table (`xa-trmp-fmt-gen-idents`),
/// a name no function can take, so every object format and cache path carries it unchanged.
[[nodiscard]] bool xal_comdat_ident_p(std::string sym, std::vector<AlVal> a, std::vector<AlVal> b) {
  const auto k = al_cat("__xat_gid:", xal_dup_sym_fn(sym));
  const auto ia = al_get(xal_unpack_u64_map(al_at_c<18>(a)), k);
  const auto ib = al_get(xal_unpack_u64_map(al_at_c<18>(b)), k);
  return ((!al_is_null(ia)) && (!al_is_null(ib)) && al_equal(ia, ib));
}

/// Checks one packed `[u32 off, u32 slen, sym]*` definition table of user object `idx` against the owners seen so far.
[[nodiscard]] std::vector<AlVal> xal_dup_syms_bin(std::string bin, int64_t pos, int64_t n, int64_t idx, std::vector<AlVal> obj, XalIntmap owners, XalIdxvecmap objs) {
  if (pos >= n) {
    return std::vector<AlVal>{owners, nullptr};
  } else {
    const auto slen = xal_read_u32_at(bin, al_fx_add(pos, int64_t{4}));
    const auto s0 = al_fx_add(pos, int64_t{8});
    const auto sym = xal_read_slice_at(bin, s0, slen, "def sym");
    const auto prev = al_if((al_string_eq_at(sym, int64_t{0}, "xfn:") || al_string_eq_at(sym, int64_t{0}, "xclo:")), [&]() { return al_get(owners, sym); }, [&]() { return nullptr; });
    if (al_is_null(prev) || (prev == idx)) {
      return xal_dup_syms_bin(
        bin,
        al_fx_add(s0, slen),
        n,
        idx,
        obj,
        al_if((al_string_eq_at(sym, int64_t{0}, "xfn:") || al_string_eq_at(sym, int64_t{0}, "xclo:")), [&]() { return al_put(owners, sym, idx); }, [&]() { return owners; }),
        objs
      );
    } else if (!xal_comdat_sym_p(sym)) {
      return std::vector<AlVal>{
        owners,
        al_cat("Link error: symbol ", sym, " is defined by both units ", al_at_c<0>(al_get(objs, prev)), " and ", al_at_c<0>(obj)),
      };
    } else if (!(xal_comdat_agree_p(sym, al_narrow<std::vector<AlVal>>(al_get(objs, prev)), obj))) {
      return std::vector<AlVal>{
        owners,
        al_cat("Link error: template instance ", sym, " has different capability or uniqueness exports in units ", al_at_c<0>(al_get(objs, prev)), " and ", al_at_c<0>(obj)),
      };
    } else if (!(xal_comdat_ident_p(sym, al_narrow<std::vector<AlVal>>(al_get(objs, prev)), obj))) {
      return std::vector<AlVal>{
        owners,
        al_cat("Link error: generated symbol ", sym, " differs between ", al_at_c<0>(al_get(objs, prev)), " and ", al_at_c<0>(obj)),
      };
    } else {
      return xal_dup_syms_bin(bin, al_fx_add(s0, slen), n, idx, obj, owners, objs);
    }
  }
}

/// Walks every user object's global text and deferred closure definitions in manifest order (`xal-check-dup-syms`).
[[nodiscard]] AlVal xal_dup_syms_loop(std::vector<XalIdxobjpair> iobjs, XalIntmap owners, XalIdxvecmap objs) {
  if (al_list_empty(iobjs)) {
    return nullptr;
  } else {
    const auto idx = al_head(al_head(iobjs));
    const auto obj = al_tail(al_head(iobjs));
    if (al_truthy(al_at_c<2>(obj)) || (!al_truthy(xal_obj_has_local_pfx(al_at_c<0>(obj))))) {
      return xal_dup_syms_loop(al_tail(iobjs), owners, objs);
    } else {
      const auto objs1 = al_put(objs, idx, obj);
      const auto r1 = xal_dup_syms_bin(
        al_at_c<7>(obj),
        int64_t{0},
        al_len(al_at_c<7>(obj)),
        idx,
        obj,
        owners,
        objs1
      );
      const auto r2 = [&]() -> AlVal {
        if (al_truthy(al_at_c<1>(r1))) {
          return r1;
        } else {
          return xal_dup_syms_bin(
            al_at_c<15>(obj),
            int64_t{0},
            al_len(al_at_c<15>(obj)),
            idx,
            obj,
            al_at_c<0>(r1),
            objs1
          );
        }
      }();
      if (al_truthy(al_at_c<1>(r2))) {
        return al_at_c<1>(r2);
      } else {
        return xal_dup_syms_loop(al_tail(iobjs), al_at_c<0>(r2), objs1);
      }
    }
  }
}

/// Rejects a function or closure symbol two user units both define, except a COMDAT `__xat_` duplicate whose
/// exports agree; the layout passes then keep its first definition (`xal-reg-defs-loop`, `xal-scan-xclo-defs-loop`).
/// Returns an error string or nil.
[[nodiscard]] AlVal xal_check_dup_syms(std::vector<XalIdxobjpair> iobjs) {
  return xal_dup_syms_loop(iobjs, AlMap{}, AlMap{});
}

/// Capability mask of an `S` stub's trailing capability spec (the form before its `nil` body), or 0.
[[nodiscard]] int64_t xal_stub_cap_mask(auto stub) {
  const auto n = al_if(al_truthy(xal_xif_proper_list_p(stub)), [&]() { return xal_list_len(stub); }, [&]() { return int64_t{0}; });
  const auto c = al_if((n >= int64_t{5}), [&]() { return al_nth(al_fx_sub(n, int64_t{2}), stub); }, [&]() { return nullptr; });
  if (xal_tgen_bang_p(c)) {
    return xal_cap_tok_mask(al_string_downcase(al_str(c)));
  } else if (al_is_pair(c) && xal_tgen_cap_spec_p(c)) {
    return xal_stub_cap_list_mask(c, int64_t{0});
  } else {
    return int64_t{0};
  }
}

/// Sum of the masks of a list of `!cap` symbols.
[[nodiscard]] int64_t xal_stub_cap_list_mask(auto cs, int64_t acc) {
  if (al_is_null(cs)) {
    return acc;
  } else {
    return xal_stub_cap_list_mask(
      al_tail(cs),
      (acc | xal_cap_tok_mask(al_string_downcase(al_str(al_head(cs)))))
    );
  }
}

/// Seeds the capability masks of the Wave-T9C impl helpers (`__xat_impl_*`) from their `S` stubs. No source scan sees a
/// lowered impl name, so without this a caller's extern for an effectful impl method carries mask 0 and either fails
/// the link-time CAP_EXPORT equality or misses the caller's compile-time capability check.
[[nodiscard]] XalIntmap xal_xif_seed_impl_caps(XalStrlist names, XalVecmap smap, XalIntmap cmap) {
  if (al_is_null(names)) {
    return cmap;
  } else {
    const auto nm = al_head(names);
    return xal_xif_seed_impl_caps(
      al_tail(names),
      smap,
      [&]() -> AlVal {
        if (al_string_eq_at(nm, int64_t{0}, "__xat_impl_") && (!(al_has(cmap, nm)))) {
          const auto r = al_try_parse_lisp(al_at_c<2>(al_get(smap, nm)));
          const auto st = al_if((al_eq(al_at_c<0>(r), al_sym("ok")) && al_is_pair(al_at_c<1>(r))), [&]() { return al_head(al_at_c<1>(r)); }, [&]() { return nullptr; });
          const auto cm = al_if(al_is_null(st), [&]() { return int64_t{0}; }, [&]() { return xal_stub_cap_mask(st); });
          if (cm > int64_t{0}) {
            return al_put(cmap, nm, cm);
          } else {
            return cmap;
          }
        } else {
          return cmap;
        }
      }()
    );
  }
}

/// Stdlib-override set `acc` plus every XIF1 signature name that user units `i..n-1` publish over a stdlib export. A
/// generated struct, ADT or newtype helper (`get-or` of `(newtype Get i64 or)`) overrides the stdlib function at link
/// time like a top-level `def`, but only the `def` reaches the source scan's override set.
[[nodiscard]] XalStrset xal_sig_stdlib_overrides(int64_t i, int64_t n, XalIdxvecmap imap, XalIntmap std_, XalStrset acc) {
  if (i >= n) {
    return acc;
  } else {
    return xal_sig_stdlib_overrides(
      al_fx_add(i, int64_t{1}),
      n,
      imap,
      std_,
      xal_sig_overrides_of(al_at_c<2>(al_get(imap, i)), std_, acc)
    );
  }
}

/// One unit's signature loop of `xal-sig-stdlib-overrides`.
[[nodiscard]] XalStrset xal_sig_overrides_of(XalVeclist sigs, XalIntmap std_, XalStrset acc) {
  if (al_is_null(sigs)) {
    return acc;
  } else {
    const auto low = al_string_downcase(al_at_c<0>(al_head(sigs)));
    return xal_sig_overrides_of(
      al_tail(sigs),
      std_,
      al_if(al_has(std_, low), [&]() { return al_put(acc, low, true); }, [&]() { return acc; })
    );
  }
}

/// Gives each signature of `smap` that overrides a stdlib function without a scanned `def` (in `ovr`, not in `sovr`) its
/// own arity and drops the stdlib's unique, capability and borrow masks, as `xal-merge-top-ord-bin` does for a `def`,
/// so a caller's extern for such a helper is checked against the helper it links to, not the stdlib function.
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xal_sig_override_sigs(XalStrlist names, XalVecmap smap, XalStrset ovr, XalStrset sovr, XalIntmap gmap, XalIntmap umap, XalIntmap cmap) {
  if (al_is_null(names)) {
    return std::make_tuple(gmap, umap, cmap);
  } else {
    const auto nm = al_head(names);
    const auto low = al_string_downcase(nm);
    if (al_has(ovr, low) && (!(al_has(sovr, low)))) {
      return xal_sig_override_sigs(
        al_tail(names),
        smap,
        ovr,
        sovr,
        al_put(gmap, nm, al_at_c<1>(al_get(smap, nm))),
        al_if(al_has(umap, nm), [&]() { return al_del(umap, nm); }, [&]() { return umap; }),
        xal_t18c_del_bor(
          al_if(al_has(cmap, nm), [&]() { return al_del(cmap, nm); }, [&]() { return cmap; }),
          nm
        )
      );
    } else {
      return xal_sig_override_sigs(al_tail(names), smap, ovr, sovr, gmap, umap, cmap);
    }
  }
}

/// Read an unsigned 16-bit little-endian integer at byte offset `off` in `bs`.
// local
[[nodiscard]] int64_t xal_coff_u16le(std::string bs, int64_t off) {
  return (al_at(bs, off) | al_shl(al_at(bs, al_fx_add(off, int64_t{1})), int64_t{8}));
}

/// Read an unsigned 32-bit little-endian integer at byte offset `off` in `bs`.
// local
[[nodiscard]] int64_t xal_coff_u32le(std::string bs, int64_t off) {
  return ((al_at(bs, off) | al_shl(al_at(bs, al_fx_add(off, int64_t{1})), int64_t{8})) | (al_shl(al_at(bs, al_fx_add(off, int64_t{2})), int64_t{16}) | al_shl(al_at(bs, al_fx_add(off, int64_t{3})), int64_t{24})));
}

/// Encode an unsigned 32-bit big-endian integer as a 4-byte binary string for COFF `.lib` linker member `/`.
// local
[[nodiscard]] std::string xal_coff_u32be(int64_t v) {
  return xal_bytes_of(
    al_list(
      (al_shr(v, int64_t{24}) & int64_t{255}),
      (al_shr(v, int64_t{16}) & int64_t{255}),
      (al_shr(v, int64_t{8}) & int64_t{255}),
      (v & int64_t{255})
    )
  );
}

/// Validate a Win64 x86-64 COFF `.obj` header (`IMAGE_FILE_MACHINE_AMD64 == 0x8664` and in-bounds symbol table).
// local
[[nodiscard]] bool xal_coff_x64_valid_p(std::string bs) {
  const auto n = al_len(bs);
  if (n < int64_t{20}) {
    return false;
  } else {
    const auto mach = xal_coff_u16le(bs, int64_t{0});
    const auto sym_off = xal_coff_u32le(bs, int64_t{8});
    const auto nsyms = xal_coff_u32le(bs, int64_t{12});
    return ((mach == int64_t{34404}) &&
      ((sym_off == int64_t{0}) ||
        ((sym_off >= int64_t{20}) && (al_fx_add(sym_off, al_fx_mul(nsyms, int64_t{18})) <= n))));
  }
}

/// Scan up to `lim` bytes in `bs` starting at `i` for a NUL terminator.
// local
[[nodiscard]] int64_t xal_coff_nul_end(std::string bs, int64_t i, int64_t lim) {
  if ((i >= lim) || (al_at(bs, i) == int64_t{0})) {
    return i;
  } else {
    return xal_coff_nul_end(bs, al_fx_add(i, int64_t{1}), lim);
  }
}

/// Decode a COFF symbol name at `pos` (8-byte inline short name or `strtab-off + offset` long name).
// local
[[nodiscard]] std::string xal_coff_sym_name(std::string bs, int64_t pos, int64_t strtab_off, int64_t n) {
  if (xal_coff_u32le(bs, pos) == int64_t{0}) {
    const auto soff = al_fx_add(strtab_off, xal_coff_u32le(bs, al_fx_add(pos, int64_t{4})));
    if ((soff < strtab_off) || (soff >= n)) {
      return "";
    } else {
      return al_sub(bs, soff, xal_coff_nul_end(bs, soff, n));
    }
  } else {
    return al_sub(bs, pos, xal_coff_nul_end(bs, pos, al_fx_add(pos, int64_t{8})));
  }
}

/// Collect all defined external symbol names (`SectionNumber > 0`, `StorageClass == 2`) from a COFF `.obj`.
// local
[[nodiscard]] XalStrlist xal_coff_ext_syms_loop(std::string bs, int64_t sym_off, int64_t nsyms, int64_t strtab_off, int64_t n, int64_t idx, XalStrlist acc) {
  if (idx >= nsyms) {
    return al_reverse(acc);
  } else {
    const auto pos = al_fx_add(sym_off, al_fx_mul(idx, int64_t{18}));
    const auto sec = xal_coff_u16le(bs, al_fx_add(pos, int64_t{12}));
    const auto sclass = al_at(bs, al_fx_add(pos, int64_t{16}));
    const auto naux = al_at(bs, al_fx_add(pos, int64_t{17}));
    const auto next_idx = al_fx_add(idx, al_fx_add(int64_t{1}, naux));
    if ((sec > int64_t{0}) && (sec < int64_t{32768}) && (sclass == int64_t{2})) {
      const auto nm = xal_coff_sym_name(bs, pos, strtab_off, n);
      return xal_coff_ext_syms_loop(
        bs,
        sym_off,
        nsyms,
        strtab_off,
        n,
        next_idx,
        al_if((al_len(nm) > int64_t{0}), [&]() { return al_cons(nm, acc); }, [&]() { return acc; })
      );
    } else {
      return xal_coff_ext_syms_loop(bs, sym_off, nsyms, strtab_off, n, next_idx, acc);
    }
  }
}

/// Right-pad `s` with ASCII spaces to exact width `w` (truncating if longer) for `ar` headers.
// local
[[nodiscard]] std::string xal_coff_sp_pad(std::string s, int64_t w, XalStrlist acc) {
  const auto n = al_len(s);
  if (n >= w) {
    return al_sub(s, int64_t{0}, w);
  } else if (al_fx_add(n, xal_list_len(acc)) == w) {
    return al_cat(s, al_bytes_concat(acc));
  } else {
    return xal_coff_sp_pad(s, w, al_cons(" ", acc));
  }
}

/// Format a 60-byte standard `ar` member header for COFF `.lib` archives.
// local
[[nodiscard]] std::string xal_coff_ar_hdr(std::string name, int64_t sz, std::string mode) {
  return al_cat(xal_coff_sp_pad(name, int64_t{16}, nullptr), "0           ", "0     ", "0     ", xal_coff_sp_pad(mode, int64_t{8}, nullptr), xal_coff_sp_pad(al_str(sz), int64_t{10}, nullptr), "`\n");
}

/// Repeat `u32be(off)` `cnt` times for the COFF `.lib` first-linker member offset table.
// local
[[nodiscard]] std::string xal_coff_rep_off(std::string off_b, int64_t cnt, XalStrlist acc) {
  if (cnt <= int64_t{0}) {
    return al_bytes_concat(acc);
  } else {
    return xal_coff_rep_off(off_b, al_fx_sub(cnt, int64_t{1}), al_cons(off_b, acc));
  }
}

/// Concatenate `syms` as NUL-terminated strings for the COFF `.lib` first-linker member string table.
// local
[[nodiscard]] std::string xal_coff_nul_join(XalStrlist syms, XalStrlist acc) {
  if (al_is_null(syms)) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    return xal_coff_nul_join(
      al_tail(syms),
      al_cons(al_bytes_byte(int64_t{0}), al_cons(al_head(syms), acc))
    );
  }
}

/// Pack a single Win64 COFF `.obj` into a standard COFF `.lib` archive (`!<arch>\n` + `/` linker member + `<name>/`).
// local
[[nodiscard]] std::string xal_coff_lib_pack(std::string member_name, std::string obj_bytes) {
  const auto n = al_len(obj_bytes);
  const auto sym_off = xal_coff_u32le(obj_bytes, int64_t{8});
  const auto nsyms = xal_coff_u32le(obj_bytes, int64_t{12});
  const auto strtab_off = al_fx_add(sym_off, al_fx_mul(nsyms, int64_t{18}));
  const auto syms = al_if(((sym_off > int64_t{0}) && (nsyms > int64_t{0})), [&]() { return xal_coff_ext_syms_loop(obj_bytes, sym_off, nsyms, strtab_off, n, int64_t{0}, nullptr); }, [&]() { return nullptr; });
  const auto cnt = xal_list_len(syms);
  const auto str_tbl = xal_coff_nul_join(syms, nullptr);
  const auto toc_len = al_fx_add(int64_t{4}, al_fx_add(al_fx_mul(cnt, int64_t{4}), al_len(str_tbl)));
  const auto toc_pad = (((toc_len & int64_t{1}) == int64_t{1}) ? "\n" : "");
  const auto mem_off = al_fx_add(int64_t{68}, al_fx_add(toc_len, al_len(toc_pad)));
  const auto toc_body = al_cat(xal_coff_u32be(cnt), xal_coff_rep_off(xal_coff_u32be(mem_off), cnt, nullptr), str_tbl);
  const auto obj_pad = (((n & int64_t{1}) == int64_t{1}) ? "\n" : "");
  return al_bytes_concat(al_list(
    "!<arch>\n",
    xal_coff_ar_hdr("/", toc_len, "0"),
    toc_body,
    toc_pad,
    xal_coff_ar_hdr(al_cat(member_name, "/"), n, "100644"),
    obj_bytes,
    obj_pad
  ));
}

/// Build `xa-compile-air-obj-cli` argv for iOS (`--lib` enforced), iOS-Sim (`--lib`), or Win64 COFF targets.
// local
[[nodiscard]] XalStrlist xal_ext_obj_argv(std::string comp_bin, std::string target, std::string tc_mode, std::string in_flag, std::string in_val, std::string out_obj) {
  const auto is_ios = (al_equal(target, "aarch64-apple-ios") || al_equal(target, "aarch64-apple-ios-sim"));
  const auto b0 = al_append(al_list(comp_bin, "--call", "xa-compile-air-obj-cli", "--", "--target", target), al_if(al_truthy(is_ios), [&]() { return al_list("--lib", "--out-obj", out_obj); }, [&]() { return al_list("--out-obj", out_obj); }));
  const auto b1 = al_if(xal_o2_mode_p(tc_mode), [&]() { return al_append(b0, al_list("-O2")); }, [&]() { return al_append(b0, al_list("-O1")); });
  const auto b2 = [&]() -> AlVal {
    if (al_string_find(tc_mode, "strict", int64_t{0}) >= int64_t{0}) {
      return al_append(b1, al_list("--strict-types"));
    } else if (al_string_find(tc_mode, "notc", int64_t{0}) >= int64_t{0}) {
      return al_append(b1, al_list("--no-typecheck"));
    } else {
      return b1;
    }
  }();
  const auto b3 = al_if((al_string_find(tc_mode, "verify-ir", int64_t{0}) >= int64_t{0}), [&]() { return al_append(b2, al_list("--verify-ir")); }, [&]() { return b2; });
  const auto b4 = al_if((al_string_find(tc_mode, "+fp-contract=fast", int64_t{0}) >= int64_t{0}), [&]() { return al_append(b3, al_list("--fp-contract=fast")); }, [&]() { return b3; });
  const auto lse = al_if(al_truthy(is_ios), [&]() { return xal_a64_lse_dd_flag(tc_mode); }, [&]() { return nullptr; });
  const auto dp = al_if(al_truthy(is_ios), [&]() { return xal_a64_dp_dd_flag(tc_mode); }, [&]() { return nullptr; });
  const auto b5 = al_if(al_truthy(lse), [&]() { return al_append(b4, al_list(lse)); }, [&]() { return b4; });
  const auto b6 = al_if(al_truthy(dp), [&]() { return al_append(b5, al_list(dp)); }, [&]() { return b5; });
  return al_append(b6, al_list(in_flag, in_val));
}

/// Compile or reuse the cached iOS Mach-O `.o` or Win64 COFF `.obj` using the verified compiler snapshot and
/// TOCTOU-free staged source copies, with key-bound SHA-256 verification and mode-0600 atomic cache publication.
// local
// effects: (!io !fs !exec !try)
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal, AlVal> xal_ext_ensure_obj(std::string target, std::vector<int64_t> topo_idxs, std::vector<AlVal> fvec, XalStrlist ord_hashes, AlVal src_map, std::vector<AlVal> compiler, std::string tc_mode, std::string cache_dir) {
  const auto is_win = al_equal(target, "x86_64-pc-windows-msvc");
  const auto comp_key = al_at_c<1>(compiler);
  const auto okey = xal_hash16_multi(al_cons("ext-obj-v1", al_cons(comp_key, al_cons(target, al_cons(tc_mode, ord_hashes)))));
  const auto pfx = (al_truthy(is_win) ? "coff_" : "ios_");
  const auto ext = (al_truthy(is_win) ? ".obj" : ".o");
  const auto dom = (al_truthy(is_win) ? "COFF-OBJ-V1\n" : "IOS-OBJ-V1\n");
  const auto obj_path = xal_path_join(cache_dir, al_cat(pfx, okey, ext));
  const auto sha_path = xal_path_join(cache_dir, al_cat(pfx, okey, ".sha256"));
  const auto c_obj = xal_read_input(obj_path);
  const auto c_sha = xal_read_input(sha_path);
  const auto valid_c = al_and(
    al_is_str(c_obj),
    [&]() -> AlVal {
      return al_if(al_truthy(is_win), [&]() { return xal_coff_x64_valid_p(c_obj); }, [&]() { return xal_macho_arm64_valid_p(c_obj); });
    }
  );
  const auto hit_p = al_and(
    valid_c,
    [&]() -> AlVal {
      return (al_is_str(c_sha) && al_equal(xal_sha256_hex(al_cat(dom, okey, "\n", c_obj)), c_sha));
    }
  );
  if (al_truthy(hit_p)) {
    return std::make_tuple(obj_path, c_obj, true, nullptr);
  } else {
    const auto snap0 = al_at_c<0>(compiler);
    const auto comp_bytes = al_vec_get_or(compiler, int64_t{7}, nullptr);
    const auto comp_bin = [&]() -> AlVal {
      if (al_is_str(snap0) && (al_len(snap0) > int64_t{0})) {
        return snap0;
      } else if (al_is_str(comp_bytes)) {
        return xal_ensure_cached_compiler_snap(cache_dir, comp_key, comp_bytes);
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(comp_bin)) {
      return std::make_tuple(nullptr, nullptr, nullptr, al_cat("Cannot materialize private compiler snapshot for ", target, " build"));
    } else {
      const auto tmp_tag = al_str(al_sys_time_ns());
      const auto stage_dir = al_cat(obj_path, ".src.", tmp_tag);
      if (!al_truthy(al_sys_mkdir(stage_dir))) {
        return std::make_tuple(nullptr, nullptr, nullptr, al_cat("Cannot create private source staging directory: ", stage_dir));
      } else {
        const auto [staged_paths, serr] = xal_macho_stage_srcs(topo_idxs, fvec, src_map, stage_dir, int64_t{0}, nullptr);
        if (al_truthy(serr)) {
          (void)(xal_macho_unlink_list(staged_paths));
          (void)(xal_rm_empty_stage(stage_dir));
          return std::make_tuple(nullptr, nullptr, nullptr, serr);
        } else {
          const auto tmp_obj = al_cat(obj_path, ".tmp.", tmp_tag);
          const auto single_p = (al_is_pair(staged_paths) && al_is_null(al_tail(staged_paths)));
          const auto tmp_man = al_if(al_truthy(single_p), [&]() { return nullptr; }, [&]() { return al_cat(obj_path, ".man.", tmp_tag); });
          [[maybe_unused]] const auto _wm = [&]() -> AlVal {
            if (al_truthy(tmp_man)) {
              return bytes_write_file(
                al_bytes_concat(xal_macho_man_lines(staged_paths, nullptr)),
                tmp_man,
                int64_t{384}
              );
            } else {
              return nullptr;
            }
          }();
          const auto argv = xal_ext_obj_argv(
            comp_bin,
            target,
            tc_mode,
            (al_truthy(tmp_man) ? al_str("--aln-manifest") : al_str("--file")),
            al_or(tmp_man, [&]() -> AlVal { return al_head(staged_paths); }),
            tmp_obj
          );
          const auto ex = al_sys_exec(argv, "");
          if (al_truthy(tmp_man)) {
            (void)(al_sys_unlink(tmp_man));
          }
          (void)(xal_macho_unlink_list(staged_paths));
          (void)(xal_rm_empty_stage(stage_dir));
          if (!(al_head(ex) == int64_t{0})) {
            (void)(al_sys_unlink(tmp_obj));
            return std::make_tuple(nullptr, nullptr, nullptr, al_cat(target, " object compile failed: ", al_nth(int64_t{2}, ex), al_head(al_tail(ex))));
          } else {
            const auto bs = xal_read_input(tmp_obj);
            if (!(al_is_str(bs) &&
              al_truthy(al_if(al_truthy(is_win), [&]() { return xal_coff_x64_valid_p(bs); }, [&]() { return xal_macho_arm64_valid_p(bs); })))) {
              (void)(al_sys_unlink(tmp_obj));
              return std::make_tuple(nullptr, nullptr, nullptr, al_cat("Invalid object emitted for ", target));
            } else {
              const auto dig = xal_sha256_hex(al_cat(dom, okey, "\n", bs));
              const auto tmp_sha = al_cat(sha_path, ".tmp.", tmp_tag);
              const auto ch_ok = (al_head(al_sys_exec(al_list("/bin/chmod", "0600", tmp_obj), "")) == int64_t{0});
              const auto pub_ok = al_and(
                ch_ok,
                [&]() -> AlVal {
                  return al_and(
                    bytes_write_file(dig, tmp_sha, int64_t{384}),
                    [&]() -> AlVal {
                      return al_and(
                        sys_rename(tmp_obj, obj_path),
                        [&]() -> AlVal {
                          return sys_rename(tmp_sha, sha_path);
                        }
                      );
                    }
                  );
                }
              );
              if (al_truthy(pub_ok)) {
                return std::make_tuple(obj_path, bs, nullptr, nullptr);
              } else {
                (void)(al_try([=]() -> AlVal {
                  return al_sys_unlink(tmp_obj);
                }));
                (void)(al_try([=]() -> AlVal {
                  return al_sys_unlink(tmp_sha);
                }));
                return std::make_tuple(nullptr, nullptr, nullptr, al_cat("Cannot publish cached object: ", obj_path));
              }
            }
          }
        }
      }
    }
  }
}

/// Build deterministic JSON link plan sidecar for iOS, iOS-Sim, or Win64 cached static libraries.
// local
[[nodiscard]] std::string xal_ext_link_plan_json(std::string target, std::string out_path, std::string obj_path, int64_t parse_hits, int64_t parse_misses, bool obj_hit) {
  const auto cmd = [&]() -> AlVal {
    if (al_equal(target, "aarch64-apple-ios")) {
      return al_list(
        "clang",
        "-arch",
        "arm64",
        "-mios-version-min=17.0",
        "-Wl,-dead_strip",
        out_path
      );
    } else if (al_equal(target, "aarch64-apple-ios-sim")) {
      return al_list(
        "clang",
        "-arch",
        "arm64",
        "-mios-simulator-version-min=17.0",
        "-Wl,-dead_strip",
        out_path
      );
    } else {
      return al_list(
        "lld-link",
        "/nologo",
        "/subsystem:console",
        out_path,
        "kernel32.lib",
        "ws2_32.lib",
        "bcrypt.lib",
        "libcmt.lib"
      );
    }
  }();
  return al_bytes_concat(al_list(
    "{\n",
    "  \"target\": ",
    xal_json_str(target),
    ",\n",
    "  \"archive\": ",
    xal_json_str(out_path),
    ",\n",
    "  \"object\": ",
    xal_json_str(obj_path),
    ",\n",
    "  \"link_cmd\": ",
    xal_macho_json_arr(cmd, nullptr),
    ",\n",
    "  \"mod_parse_hits\": ",
    al_str(parse_hits),
    ",\n",
    "  \"mod_parse_misses\": ",
    al_str(parse_misses),
    ",\n",
    "  \"obj_hit\": ",
    (obj_hit ? "true" : "false"),
    "\n",
    "}\n"
  ));
}

/// Incremental cached static-library builder for `aarch64-apple-ios`, `aarch64-apple-ios-sim`, and `x86_64-pc-windows-msvc`.
/// Emits an 8-byte aligned Apple/BSD `__.SYMDEF SORTED` `.a` (iOS/iOS-sim, `--lib`) or standard COFF `.lib` (Win64).
// effects: (!io !fs !exec !actors !try)
[[nodiscard]] std::tuple<AlVal, AlVal> xal_build_ext_target_manifest(std::string target, std::string manifest_path, std::string out_path, std::vector<AlVal> compiler, std::string cache_dir, XalIntpair wb_pair, int64_t t_tot0) {
  const auto nw = al_if((al_head(wb_pair) <= int64_t{0}), [&]() { return int64_t{4}; }, [&]() { return al_head(wb_pair); });
  const auto comp_key = al_at_c<1>(compiler);
  const auto compiler_label = al_at_c<2>(compiler);
  const auto key_path = al_vec_get_or(compiler, int64_t{5}, nullptr);
  const auto staging_dir = al_vec_get_or(compiler, int64_t{6}, nullptr);
  const auto stage_info = al_vec_get_or(compiler, int64_t{8}, nullptr);
  const auto pre_upaths = al_vec_get_or(compiler, int64_t{9}, nullptr);
  const auto tc_mode = al_vec_get_or(compiler, int64_t{10}, "");
  const auto acr_m = xal_acr_mode_of(tc_mode);
  const auto is_win = al_equal(target, "x86_64-pc-windows-msvc");
  const auto t_scan0 = al_sys_time_ns();
  if (!(al_equal(acr_m, ""))) {
    return xal_fail_staged(
      stage_info,
      al_cat("--acr / --acr-coop is not supported on --target ", target, " in alien-link")
    );
  } else {
    const auto [user_paths, merr] = [&]() -> std::tuple<AlVal, AlVal> {
      if (al_truthy(pre_upaths)) {
        return std::make_tuple(pre_upaths, nullptr);
      } else {
        return xal_read_manifest(manifest_path);
      }
    }();
    if (al_truthy(merr)) {
      return xal_fail_staged(stage_info, merr);
    } else {
      const auto plan_p = al_cat(out_path, (al_truthy(is_win) ? ".win64-link.json" : ".ios-link.json"));
      const auto plan_err = xal_macho_plan_safe_err(
        plan_p,
        cache_dir,
        key_path,
        staging_dir,
        compiler_label,
        manifest_path,
        user_paths
      );
      if (al_truthy(plan_err)) {
        return xal_fail_staged(stage_info, plan_err);
      } else {
        const auto [fstats, src_map, ferr] = xal_hash_all_sources_with_srcs(user_paths, nw);
        if (al_truthy(ferr)) {
          return xal_fail_staged(stage_info, ferr);
        } else {
          const auto fvec = al_vec_from_list(fstats);
          const auto n_user = al_len(fvec);
          const auto [metas, mod_owner, parse_hits, parse_misses] = xal_macho_load_metas_loop(
            int64_t{0},
            n_user,
            fvec,
            src_map,
            comp_key,
            cache_dir,
            nullptr,
            AlMap{},
            int64_t{0},
            int64_t{0}
          );
          const auto scan_ns = al_fx_sub(al_sys_time_ns(), t_scan0);
          const auto t_comp0 = al_sys_time_ns();
          const auto topo_idxs = xal_macho_topo_all(int64_t{0}, n_user, metas, mod_owner, AlMap{}, nullptr);
          const auto ord_hashes = xal_macho_idx_field(topo_idxs, fvec, int64_t{4}, nullptr);
          const auto [obj_path, obj_bytes, obj_hit, oerr] = xal_ext_ensure_obj(
            target,
            topo_idxs,
            fvec,
            ord_hashes,
            src_map,
            compiler,
            tc_mode,
            cache_dir
          );
          if (al_truthy(oerr)) {
            return xal_fail_staged(stage_info, oerr);
          } else {
            const auto comp_ns = al_fx_sub(al_sys_time_ns(), t_comp0);
            const auto t_lnk0 = al_sys_time_ns();
            const auto ar_bytes = al_if(al_truthy(is_win), [&]() { return xal_coff_lib_pack("app.obj", obj_bytes); }, [&]() { return xal_bsd_ar_pack("app.o", obj_bytes); });
            const auto plan_json = xal_ext_link_plan_json(
              target,
              out_path,
              obj_path,
              parse_hits,
              parse_misses,
              al_truthy(obj_hit)
            );
            const auto link_err = xal_macho_publish_pair(out_path, ar_bytes, plan_p, plan_json, stage_info);
            if (al_truthy(link_err)) {
              return xal_fail_staged(stage_info, link_err);
            } else {
              const auto lnk_ns = al_fx_sub(al_sys_time_ns(), t_lnk0);
              const auto tot_ns = al_fx_sub(al_sys_time_ns(), t_tot0);
              const auto out_bs = al_or(xal_read_input(out_path), [&]() -> AlVal { return ""; });
              const auto out_sz = al_len(out_bs);
              (void)(xal_cleanup_stage_info(stage_info));
              return std::make_tuple(std::vector<AlVal>{
                out_path,
                manifest_path,
                compiler_label,
                cache_dir,
                n_user,
                n_user,
                nullptr,
                parse_hits,
                parse_misses,
                parse_hits,
                parse_misses,
                obj_hit,
                nullptr,
                al_fx_div(al_fx_add(scan_ns, int64_t{50000}), int64_t{100000}),
                al_fx_div(al_fx_add(comp_ns, int64_t{50000}), int64_t{100000}),
                int64_t{0},
                al_fx_div(al_fx_add(lnk_ns, int64_t{50000}), int64_t{100000}),
                al_fx_div(al_fx_add(tot_ns, int64_t{50000}), int64_t{100000}),
                out_sz,
                al_len(obj_bytes),
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                target,
                plan_p,
              }, nullptr);
            }
          }
        }
      }
    }
  }
}

/// True when `tc-mode` carries the `-g` / `--debug-info` (`+dbg`) flag.
[[nodiscard]] bool xal_dbg_mode_p(std::string tc_mode) {
  return (al_string_find(tc_mode, "+dbg", int64_t{0}) >= int64_t{0});
}

/// Convert one lowercase/uppercase hex ASCII byte to 0..15, or -1 if invalid.
// local
[[nodiscard]] int64_t xal_dbg_hex_val(int64_t c) {
  if ((c >= int64_t{48}) && (c <= int64_t{57})) {
    return al_fx_sub(c, int64_t{48});
  } else if ((c >= int64_t{97}) && (c <= int64_t{102})) {
    return al_fx_sub(c, int64_t{87});
  } else if ((c >= int64_t{65}) && (c <= int64_t{70})) {
    return al_fx_sub(c, int64_t{55});
  } else {
    return int64_t{-1};
  }
}

/// Decode a hex-encoded byte string `s` from `i` to `n`.
// local
[[nodiscard]] std::string xal_dbg_hex_decode(std::string s, int64_t i, int64_t n, XalStrlist acc) {
  if (al_fx_add(i, int64_t{1}) >= n) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    const auto hi = xal_dbg_hex_val(al_at(s, i));
    const auto lo = xal_dbg_hex_val(al_at(s, al_fx_add(i, int64_t{1})));
    if ((hi < int64_t{0}) || (lo < int64_t{0})) {
      return al_bytes_concat(al_reverse(acc));
    } else {
      return xal_dbg_hex_decode(
        s,
        al_fx_add(i, int64_t{2}),
        n,
        al_cons(al_bytes_byte((al_shl(hi, int64_t{4}) | lo)), acc)
      );
    }
  }
}

/// Extract all `+dmap:<hex>` `--debug-prefix-map` `(old . new)` pairs from `tc-mode` in CLI order.
// local
[[nodiscard]] std::vector<XalStrpair> xal_dbg_extract_maps(std::string tc_mode, int64_t pos, std::vector<XalStrpair> acc) {
  const auto hit = al_string_find(tc_mode, "+dmap:", pos);
  if (hit < int64_t{0}) {
    return al_reverse(acc);
  } else {
    const auto hs = al_fx_add(hit, int64_t{6});
    const auto nxt = al_string_find(tc_mode, "+", hs);
    const auto he = al_if((nxt < int64_t{0}), [&]() { return al_len(tc_mode); }, [&]() { return nxt; });
    const auto raw = xal_dbg_hex_decode(al_sub(tc_mode, hs, he), int64_t{0}, al_fx_sub(he, hs), nullptr);
    const auto eqp = al_string_find(raw, "=", int64_t{0});
    const auto acc2 = al_if((eqp > int64_t{0}), [&]() { return al_cons(al_cons(al_sub(raw, int64_t{0}, eqp), al_sub(raw, al_fx_add(eqp, int64_t{1}), al_len(raw))), acc); }, [&]() { return acc; });
    return xal_dbg_extract_maps(tc_mode, he, acc2);
  }
}

/// Format `s` as an Alien double-quoted string literal escaping `\`, `"`, `\n`, `\r`, `\t` and dropping raw controls.
// local
[[nodiscard]] std::string xal_dbg_lisp_str_loop(std::string s, int64_t i, int64_t n, XalStrlist acc) {
  if (i >= n) {
    return al_cat("\"", al_bytes_concat(al_reverse(acc)), "\"");
  } else {
    const auto c = al_at(s, i);
    return xal_dbg_lisp_str_loop(
      s,
      al_fx_add(i, int64_t{1}),
      n,
      [&]() -> AlVal {
        if (c == int64_t{92}) {
          return al_cons("\\\\", acc);
        } else if (c == int64_t{34}) {
          return al_cons("\\\"", acc);
        } else if (c == int64_t{10}) {
          return al_cons("\\n", acc);
        } else if (c == int64_t{13}) {
          return al_cons("\\r", acc);
        } else if (c == int64_t{9}) {
          return al_cons("\\t", acc);
        } else if ((c < int64_t{32}) || (c == int64_t{127})) {
          return acc;
        } else {
          return al_cons(al_bytes_byte(c), acc);
        }
      }()
    );
  }
}

/// Format a list of strings as an Alien string list literal `("a" "b" ...)`.
// local
[[nodiscard]] std::string xal_dbg_lisp_slist(XalStrlist xs, XalStrlist acc) {
  if (al_is_null(xs)) {
    return al_cat("(", al_bytes_concat(al_reverse(acc)), ")");
  } else {
    return xal_dbg_lisp_slist(
      al_tail(xs),
      al_cons(al_cat((al_is_null(acc) ? "" : " "), xal_dbg_lisp_str_loop(al_head(xs), int64_t{0}, al_len(al_head(xs)), nullptr)), acc)
    );
  }
}

/// Format a list of `(old . new)` pairs as an Alien alist literal `(("old" . "new") ...)`.
// local
[[nodiscard]] std::string xal_dbg_lisp_plist(std::vector<XalStrpair> ps, XalStrlist acc) {
  if (al_list_empty(ps)) {
    return al_cat("(", al_bytes_concat(al_reverse(acc)), ")");
  } else {
    const auto p = al_head(ps);
    return xal_dbg_lisp_plist(
      al_tail(ps),
      al_cons(al_cat((al_is_null(acc) ? "" : " "), "(", xal_dbg_lisp_str_loop(al_head(p), int64_t{0}, al_len(al_head(p)), nullptr), " . ", xal_dbg_lisp_str_loop(al_tail(p), int64_t{0}, al_len(al_tail(p)), nullptr), ")"), acc)
    );
  }
}

/// Resolve the current working directory via `pwd`, falling back to `"/"`.
// local
// effects: (!exec !try)
[[nodiscard]] std::string xal_dbg_cwd() {
  const auto r = al_sys_exec(al_list("pwd"), "");
  const auto o = al_head(al_tail(r));
  if ((al_head(r) == int64_t{0}) && (al_len(o) > int64_t{1})) {
    return al_sub(o, int64_t{0}, al_fx_sub(al_len(o), int64_t{1}));
  } else {
    return "/";
  }
}

/// Make relative paths absolute against `cwd` while preserving manifest order.
// local
[[nodiscard]] XalStrlist xal_dbg_abs_paths(std::string cwd, XalStrlist ps, XalStrlist acc) {
  if (al_is_null(ps)) {
    return al_reverse(acc);
  } else {
    const auto p = al_head(ps);
    const auto ap = al_if(((al_len(p) > int64_t{0}) && (al_at_c<0>(p) == int64_t{47})), [&]() { return p; }, [&]() { return xal_path_join(cwd, p); });
    return xal_dbg_abs_paths(cwd, al_tail(ps), al_cons(ap, acc));
  }
}

/// Collect source hashes from `fvec` in manifest order `0..n-1`.
// local
[[nodiscard]] XalStrlist xal_dbg_ordered_hashes(std::vector<AlVal> fvec, int64_t i, int64_t n, XalStrlist acc) {
  if (i >= n) {
    return al_reverse(acc);
  } else {
    return xal_dbg_ordered_hashes(
      fvec,
      al_fx_add(i, int64_t{1}),
      n,
      al_cons(al_at_c<4>(al_at(fvec, i)), acc)
    );
  }
}

/// True when `bs` begins with a valid 64-byte ELF header (`\x7fELF`).
// local
[[nodiscard]] bool xal_dbg_elf_valid_p(AlVal bs) {
  return (al_is_str(bs) &&
    (al_len(bs) >= int64_t{64}) &&
    (al_at_c<0>(bs) == int64_t{127}) &&
    (al_at_c<1>(bs) == int64_t{69}) &&
    (al_at_c<2>(bs) == int64_t{76}) &&
    (al_at_c<3>(bs) == int64_t{70}));
}

/// Build compiler argv for Linux ELF64 `-g` build using the verified compiler snapshot, placing compiler-side flags after `--`.
// local
[[nodiscard]] XalStrlist xal_dbg_compile_argv(std::string comp_bin, std::string target, std::string tc_mode, std::string man_path, std::string out_elf, std::string dbg_spec) {
  const auto is_a64 = al_equal(target, "aarch64-linux");
  const auto o2 = xal_o2_mode_p(tc_mode);
  const auto acr = xal_acr_mode_of(tc_mode);
  const auto vir = xal_verify_ir_mode_p(tc_mode);
  const auto plus = al_string_find(tc_mode, "+", int64_t{0});
  const auto tcm = al_if((plus < int64_t{0}), [&]() { return tc_mode; }, [&]() { return al_sub(tc_mode, int64_t{0}, plus); });
  const auto entry = [&]() -> AlVal {
    if (!(al_equal(acr, ""))) {
      if (al_truthy(is_a64)) {
        return "xa-acr-compile-a64-elf-opts";
      } else {
        return "xa-acr-compile-elf-opts";
      }
    } else if (al_truthy(vir)) {
      return "xa-compile-air-elf-verified";
    } else if (al_truthy(is_a64)) {
      return "xa-compile-air-a64-elf-dbg";
    } else {
      return "xa-compile-air-m4b-elf-dbg";
    }
  }();
  const auto args_s = [&]() -> AlVal {
    if (!(al_equal(acr, ""))) {
      return al_cat("(", (al_truthy(o2) ? "t " : "nil "), (al_equal(acr, "acr-coop") ? "nil " : "t "), "nil \"all\" nil ", dbg_spec, ")");
    } else if (al_truthy(vir)) {
      return al_cat("(\"all\" t nil t ", (al_truthy(o2) ? "t " : "nil "), "nil nil ", (al_truthy(is_a64) ? "t " : "nil "), dbg_spec, ")");
    } else {
      return al_cat("(\"all\" t nil t ", (al_truthy(o2) ? "t " : "nil "), "nil nil ", dbg_spec, ")");
    }
  }();
  const auto b0 = al_list(
    comp_bin,
    "--call",
    entry,
    "--aln-manifest",
    man_path,
    "--args",
    args_s,
    "--out-elf",
    out_elf
  );
  const auto b1 = [&]() -> AlVal {
    if (al_equal(tcm, "strict")) {
      return al_append(b0, al_list("--strict-types"));
    } else if (al_equal(tcm, "notc")) {
      return al_append(b0, al_list("--no-typecheck"));
    } else {
      return b0;
    }
  }();
  const auto lse = al_if(al_truthy(is_a64), [&]() { return xal_a64_lse_dd_flag(tc_mode); }, [&]() { return nullptr; });
  const auto dp = al_if(al_truthy(is_a64), [&]() { return xal_a64_dp_dd_flag(tc_mode); }, [&]() { return nullptr; });
  const auto fpc = (al_string_find(tc_mode, "+fp-contract=fast", int64_t{0}) >= int64_t{0});
  const auto extra = al_append(al_if(al_truthy(vir), [&]() { return al_list("--verify-ir"); }, [&]() { return nullptr; }), al_append(al_if(al_truthy(fpc), [&]() { return al_list("--fp-contract=fast"); }, [&]() { return nullptr; }), al_append(al_if(al_truthy(lse), [&]() { return al_list(lse); }, [&]() { return nullptr; }), al_if(al_truthy(dp), [&]() { return al_list(dp); }, [&]() { return nullptr; }))));
  if (!al_list_empty(extra)) {
    return al_append(b1, al_cons("--", extra));
  } else {
    return b1;
  }
}

/// Re-verify every manifest source file still matches its pre-compile digest before publishing to the cache.
// local
// effects: (!fs-ro !try)
[[nodiscard]] bool xal_dbg_hashes_match_p(XalStrlist ps, XalStrlist hs) {
  if (al_is_null(ps)) {
    return al_is_null(hs);
  } else if (al_is_null(hs)) {
    return false;
  } else if (al_is_null(xal_read_matching_source(al_head(ps), al_head(hs)))) {
    return false;
  } else {
    return xal_dbg_hashes_match_p(al_tail(ps), al_tail(hs));
  }
}

/// Read a little-endian unsigned 64-bit integer from `bs` at byte offset `off`.
// local
[[nodiscard]] int64_t xal_dbg_rd_u64_le(std::string bs, int64_t off) {
  return (al_at(bs, off) | (al_shl(al_at(bs, al_fx_add(off, int64_t{1})), int64_t{8}) | (al_shl(al_at(bs, al_fx_add(off, int64_t{2})), int64_t{16}) | (al_shl(al_at(bs, al_fx_add(off, int64_t{3})), int64_t{24}) | (al_shl(al_at(bs, al_fx_add(off, int64_t{4})), int64_t{32}) | (al_shl(al_at(bs, al_fx_add(off, int64_t{5})), int64_t{40}) | (al_shl(al_at(bs, al_fx_add(off, int64_t{6})), int64_t{48}) | al_shl(al_at(bs, al_fx_add(off, int64_t{7})), int64_t{56}))))))));
}

/// Encode a 64-bit integer as 8 little-endian bytes.
// local
[[nodiscard]] std::string xal_dbg_wr_u64_le(int64_t v) {
  return al_bytes_concat(al_list(
    al_bytes_byte((v & int64_t{255})),
    al_bytes_byte((al_shr(v, int64_t{8}) & int64_t{255})),
    al_bytes_byte((al_shr(v, int64_t{16}) & int64_t{255})),
    al_bytes_byte((al_shr(v, int64_t{24}) & int64_t{255})),
    al_bytes_byte((al_shr(v, int64_t{32}) & int64_t{255})),
    al_bytes_byte((al_shr(v, int64_t{40}) & int64_t{255})),
    al_bytes_byte((al_shr(v, int64_t{48}) & int64_t{255})),
    al_bytes_byte((al_shr(v, int64_t{56}) & int64_t{255}))
  ));
}

/// Expand the RW `PT_LOAD` segment's `p_memsz` by `bss-size - 180224` when `--bss-size > 180224`.
// local
[[nodiscard]] std::optional<std::string> xal_dbg_patch_bss_size(std::string bs, int64_t bss_size) {
  if (bss_size == int64_t{180224}) {
    return bs;
  } else if ((al_len(bs) < int64_t{176}) ||
    (!(al_at(bs, int64_t{120}) == int64_t{1})) ||
    (!(al_at(bs, int64_t{121}) == int64_t{0})) ||
    (!(al_at(bs, int64_t{122}) == int64_t{0})) ||
    (!(al_at(bs, int64_t{123}) == int64_t{0})) ||
    (!(al_at(bs, int64_t{124}) == int64_t{6})) ||
    (!(al_at(bs, int64_t{125}) == int64_t{0})) ||
    (!(al_at(bs, int64_t{126}) == int64_t{0})) ||
    (!(al_at(bs, int64_t{127}) == int64_t{0}))) {
    return std::nullopt;
  } else {
    const auto old_memsz = xal_dbg_rd_u64_le(bs, int64_t{160});
    const auto new_memsz = al_fx_add(old_memsz, al_fx_sub(bss_size, int64_t{180224}));
    return al_bytes_concat(al_list(
      al_sub(bs, int64_t{0}, int64_t{160}),
      xal_dbg_wr_u64_le(new_memsz),
      al_sub(bs, int64_t{168}, al_len(bs))
    ));
  }
}

/// Compile or reuse a content-addressed whole-program Linux ELF64 `-g` executable in `cache-dir` with key-bound SHA-256 verification.
// local
// effects: (!io !fs !exec !try)
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xal_dbg_ensure_elf(std::string target, XalStrlist abs_paths, XalStrlist ord_hashes, std::vector<AlVal> compiler, std::string tc_mode, int64_t bss_size, std::string cache_dir, std::string cwd) {
  const auto comp_key = al_at_c<1>(compiler);
  const auto dkey = xal_hash16_multi(al_cons("elf-dbg-v1", al_cons(comp_key, al_cons(target, al_cons(tc_mode, al_cons(al_str(bss_size), al_cons(cwd, al_append(abs_paths, ord_hashes))))))));
  const auto elf_path = xal_path_join(cache_dir, al_cat("elfdbg_", dkey, ".elf"));
  const auto sha_path = xal_path_join(cache_dir, al_cat("elfdbg_", dkey, ".sha256"));
  const auto c_elf = xal_read_input(elf_path);
  const auto c_sha = xal_read_input(sha_path);
  const auto hit_p = (xal_dbg_elf_valid_p(c_elf) &&
    al_is_str(c_sha) &&
    al_equal(xal_sha256_hex(al_cat("ELF-DBG-V1\n", dkey, "\n", c_elf)), c_sha));
  if (al_truthy(hit_p)) {
    return std::make_tuple(c_elf, true, nullptr);
  } else {
    const auto snap0 = al_at_c<0>(compiler);
    const auto comp_bytes = al_vec_get_or(compiler, int64_t{7}, nullptr);
    const auto comp_bin = [&]() -> AlVal {
      if (al_is_str(snap0) && (al_len(snap0) > int64_t{0})) {
        return snap0;
      } else if (al_is_str(comp_bytes)) {
        return xal_ensure_cached_compiler_snap(cache_dir, comp_key, comp_bytes);
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(comp_bin)) {
      return std::make_tuple(nullptr, nullptr, "Cannot materialize private compiler snapshot for -g ELF64 build");
    } else {
      const auto tag = al_str(al_sys_time_ns());
      const auto tmp_man = al_cat(elf_path, ".man.", tag);
      const auto tmp_elf = al_cat(elf_path, ".tmp.", tag);
      const auto tmp_sha = al_cat(sha_path, ".tmp.", tag);
      const auto pmaps = xal_dbg_extract_maps(tc_mode, int64_t{0}, {});
      const auto dspec = al_cat("(", xal_dbg_lisp_str_loop(cwd, int64_t{0}, al_len(cwd), nullptr), " ", xal_dbg_lisp_slist(al_reverse(abs_paths), nullptr), " () ", xal_dbg_lisp_plist(pmaps, nullptr), " nil)");
      const auto wm_ok = bytes_write_file(
        al_bytes_concat(xal_macho_man_lines(abs_paths, nullptr)),
        tmp_man,
        int64_t{384}
      );
      if (!al_truthy(wm_ok)) {
        (void)(al_try([=]() -> AlVal {
          return al_sys_unlink(tmp_man);
        }));
        return std::make_tuple(nullptr, nullptr, "Cannot write temporary manifest for -g ELF64 build");
      } else {
        const auto ex = al_sys_exec(xal_dbg_compile_argv(comp_bin, target, tc_mode, tmp_man, tmp_elf, dspec), "");
        (void)(al_try([=]() -> AlVal {
          return al_sys_unlink(tmp_man);
        }));
        if (!(al_head(ex) == int64_t{0})) {
          (void)(al_try([=]() -> AlVal {
            return al_sys_unlink(tmp_elf);
          }));
          return std::make_tuple(nullptr, nullptr, al_cat("-g ELF64 compile failed: ", al_nth(int64_t{2}, ex), al_head(al_tail(ex))));
        } else if (!(xal_dbg_hashes_match_p(abs_paths, ord_hashes))) {
          (void)(al_try([=]() -> AlVal {
            return al_sys_unlink(tmp_elf);
          }));
          return std::make_tuple(nullptr, nullptr, "Source changed during -g ELF64 build");
        } else {
          const auto bs0 = xal_read_input(tmp_elf);
          if (!xal_dbg_elf_valid_p(bs0)) {
            (void)(al_try([=]() -> AlVal {
              return al_sys_unlink(tmp_elf);
            }));
            return std::make_tuple(nullptr, nullptr, "Invalid ELF64 binary emitted for -g build");
          } else {
            const auto bs = xal_dbg_patch_bss_size(bs0, bss_size);
            if (al_is_null(bs)) {
              (void)(al_try([=]() -> AlVal {
                return al_sys_unlink(tmp_elf);
              }));
              return std::make_tuple(nullptr, nullptr, "Cannot patch RW PT_LOAD p_memsz for --bss-size in -g ELF64");
            } else {
              const auto wrote_p = al_or(
                (bss_size == int64_t{180224}),
                [&]() -> AlVal {
                  return bytes_write_file(bs, tmp_elf, int64_t{384});
                }
              );
              const auto dig = xal_sha256_hex(al_cat("ELF-DBG-V1\n", dkey, "\n", bs));
              const auto ch_ok = al_and(
                wrote_p,
                [&]() -> AlVal {
                  return (al_head(al_sys_exec(al_list("/bin/chmod", "0600", tmp_elf), "")) == int64_t{0});
                }
              );
              const auto pub_ok = al_and(
                ch_ok,
                [&]() -> AlVal {
                  return al_and(
                    bytes_write_file(dig, tmp_sha, int64_t{384}),
                    [&]() -> AlVal {
                      return al_and(
                        sys_rename(tmp_elf, elf_path),
                        [&]() -> AlVal {
                          return sys_rename(tmp_sha, sha_path);
                        }
                      );
                    }
                  );
                }
              );
              if (al_truthy(pub_ok)) {
                return std::make_tuple(bs, nullptr, nullptr);
              } else {
                (void)(al_try([=]() -> AlVal {
                  return al_sys_unlink(tmp_elf);
                }));
                (void)(al_try([=]() -> AlVal {
                  return al_sys_unlink(tmp_sha);
                }));
                return std::make_tuple(nullptr, nullptr, al_cat("Cannot publish cached -g ELF64 binary: ", elf_path));
              }
            }
          }
        }
      }
    }
  }
}

/// Whole-program cached Linux ELF64 `-g` builder preserving full DWARF sections across all manifest modules.
// effects: (!io !fs !exec !actors !try)
[[nodiscard]] AlVal xal_build_linux_dbg_manifest(std::string target, std::string manifest_path, std::string out_elf, std::vector<AlVal> compiler, std::string cache_dir, XalIntpair wb_pair, int64_t t_tot0) {
  const auto nw = al_if((al_head(wb_pair) <= int64_t{0}), [&]() { return int64_t{4}; }, [&]() { return al_head(wb_pair); });
  const auto bss_size = al_tail(wb_pair);
  const auto compiler_label = al_at_c<2>(compiler);
  const auto key_path = al_vec_get_or(compiler, int64_t{5}, nullptr);
  const auto staging_dir = al_vec_get_or(compiler, int64_t{6}, nullptr);
  const auto stage_info = al_vec_get_or(compiler, int64_t{8}, nullptr);
  const auto pre_upaths = al_vec_get_or(compiler, int64_t{9}, nullptr);
  const auto tc_mode = al_vec_get_or(compiler, int64_t{10}, "");
  const auto t_scan0 = al_sys_time_ns();
  const auto plan_path = xal_path_join(cache_dir, xal_plan_file_name_for(target));
  if (bss_size < int64_t{180224}) {
    return xal_fail_staged(
      stage_info,
      "--bss-size < 180224 is not supported with -g (minimum runtime BSS is 180224)"
    );
  } else {
    return xal_let_chain(
      xal_fail_staged(stage_info),
      (bind_ok(
        calias(cerr),
        xal_output_cache_alias(out_elf, cache_dir, key_path, plan_path, staging_dir)
      ))(fail_if(calias), [&]() -> AlVal {
        const auto [user_paths, merr] = [&]() -> std::tuple<AlVal, AlVal> {
          if (al_truthy(pre_upaths)) {
            return std::make_tuple(pre_upaths, nullptr);
          } else {
            return xal_read_manifest(manifest_path);
          }
        }();
        return nullptr;
      }(), [&]() -> AlVal {
        const auto [alias, alias_err] = [&]() -> std::tuple<AlVal, AlVal> {
          if ((!al_truthy(merr)) && al_is_null(pre_upaths)) {
            return xal_output_input_alias(
              out_elf,
              al_cons(compiler_label, al_cons(manifest_path, user_paths))
            );
          } else {
            return std::make_tuple(nullptr, nullptr);
          }
        }();
        return nullptr;
      }(), fail_if(merr), fail_if(alias_err), fail_when(alias, al_cat("XAO output aliases a build input: ", alias)), bind_ok(fstats(src_map, ferr), xal_hash_all_sources_with_srcs(user_paths, nw))),
      [&]() -> AlVal {
        const auto dup_err = xal_manifest_dup_err_with_srcs(user_paths, nw, src_map);
        if (al_is_str(dup_err)) {
          return xal_fail_staged(stage_info, dup_err);
        } else {
          const auto fvec = al_vec_from_list(fstats);
          const auto n_user = al_len(fvec);
          const auto cwd = xal_dbg_cwd();
          const auto abs_paths = xal_dbg_abs_paths(cwd, user_paths, nullptr);
          const auto ord_hashes = xal_dbg_ordered_hashes(fvec, int64_t{0}, n_user, nullptr);
          const auto scan_ns = al_fx_sub(al_sys_time_ns(), t_scan0);
          const auto t_comp0 = al_sys_time_ns();
          const auto [elf_bytes, hit_p, cerr2] = xal_dbg_ensure_elf(
            target,
            abs_paths,
            ord_hashes,
            compiler,
            tc_mode,
            bss_size,
            cache_dir,
            cwd
          );
          if (al_truthy(cerr2)) {
            return xal_fail_staged(stage_info, cerr2);
          } else {
            const auto comp_ns = al_fx_sub(al_sys_time_ns(), t_comp0);
            const auto t_lnk0 = al_sys_time_ns();
            if (!(al_truthy(xal_publish_elf_with_stage(elf_bytes, out_elf, stage_info)))) {
              return xal_fail_staged(
                stage_info,
                al_cat("Failed to publish -g ELF64 atomically to ", out_elf)
              );
            } else {
              const auto lnk_ns = al_fx_sub(al_sys_time_ns(), t_lnk0);
              const auto tot_ns = al_fx_sub(al_sys_time_ns(), t_tot0);
              const auto hits = (al_truthy(hit_p) ? int64_t{1} : int64_t{0});
              const auto misses = (al_truthy(hit_p) ? int64_t{0} : int64_t{1});
              (void)(xal_cleanup_stage_info(stage_info));
              return al_values(std::vector<AlVal>{
                out_elf,
                manifest_path,
                compiler_label,
                cache_dir,
                n_user,
                n_user,
                true,
                hits,
                misses,
                hits,
                misses,
                hit_p,
                true,
                al_fx_div(al_fx_add(scan_ns, int64_t{50000}), int64_t{100000}),
                al_fx_div(al_fx_add(comp_ns, int64_t{50000}), int64_t{100000}),
                int64_t{0},
                al_fx_div(al_fx_add(lnk_ns, int64_t{50000}), int64_t{100000}),
                al_fx_div(al_fx_add(tot_ns, int64_t{50000}), int64_t{100000}),
                al_len(elf_bytes),
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                "linux-dbg-elf",
                target,
              }, nullptr);
            }
          }
        }
      }()
    );
  }
}


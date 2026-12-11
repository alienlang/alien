// [Alien pure view (cpp) | 91 fns, 16 structs | 16 effectful]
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
template <typename C1, typename C2> inline auto al_append(C1 a, const C2& b) {
  if constexpr (requires { a.insert(a.end(), b.begin(), b.end()); }) a.insert(a.end(), b.begin(), b.end());
  else { (void)b; }
  return a;
}
template <typename K, typename C> inline AlVal al_assoc(const K&, const C&) { return nullptr; }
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
inline AlVal al_recv_timeout(const AlVal&) { return nullptr; }
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }
inline int64_t al_sys_time_ns() { return 0; }
inline AlPid<> al_self() { return 0; }
template <typename... Args> inline AlPid<> al_spawn(Args&&...) { return 0; }
inline AlVal al_send(const AlVal&, const AlVal&) { return nullptr; }
inline AlVal al_monitor(const AlVal&) { return nullptr; }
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

/// Deterministic concurrency simulation and schedule reduction, with an opt-in live ACR proxy.
/// Pure simulation has no host dependencies. Live routing requires --acr and !actors/!io.
namespace acr_chaos {

// export: chaosrng, chaosrng-hi, chaosrng-lo, chaos-rng-splitmix, chaos-rng-new, chaos-rng-next64, chaos-rng-next, chaos-rng-range, chaos-rng-prob, chaos-rng-chance, simtimer, simclock, simtimer-fire-ms, simtimer-seq, simtimer-node, simtimer-tag, simtimer-payload, simclock-next-seq, sim-clock-new, sim-clock-now, sim-clock-pending, sim-clock-schedule, sim-clock-schedule-at, sim-clock-pop, sim-clock-advance, chaos-clock-cancel, faultconfig, simevent, traceentry, simtrace, simworld, checkresult, simevent-deliver-ms, simevent-seq, simevent-kind, simevent-src, simevent-dst, simevent-payload, traceentry-step, traceentry-virtual-ms, traceentry-kind, traceentry-src, traceentry-dst, traceentry-payload, checkresult-ok, checkresult-seed, checkresult-step, checkresult-trace, checkresult-detail, fault-config-default, fault-config-make, sim-world-new, sim-world-now, sim-world-step-count, sim-world-pending, sim-world-trace, sim-world-set-skew, sim-world-node-time, sim-world-send, sim-world-schedule-timer, sim-world-step, chaos-partition, chaos-partition-oneway, chaos-heal, chaos-heal-oneway, chaos-heal-all, chaos-is-partitioned, chaos-crash, chaos-restart, chaos-is-crashed, sim-trace-equal, sim-trace-format, chaos-check-seeds, faultop, faultschedule, shrinkresult, make-faultop, faultop-at-step, faultop-kind, faultop-a, faultop-b, faultop-param, shrinkresult-reproduced, shrinkresult-orig-len, shrinkresult-min-len, shrinkresult-evals, shrinkresult-schedule, chaos-apply-fault, chaos-schedule-step, chaos-shrink, chaosenvelope, make-chaosenvelope, chaosnodepid, chaosproxystats, chaosproxyack, chaosproxystatsreply, chaosproxyreply, chaosproxymsg, chaosproxypid, chaosenvelope-from, chaosenvelope-to, chaosenvelope-payload, chaosproxystats-delivered, chaosproxystats-dropped, chaosproxystats-partitioned, chaosproxystats-delayed, chaosproxystats-dropped-dead, chaos-proxy-start, chaos-proxy-register, chaos-proxy-send, chaos-proxy-partition, chaos-proxy-partition-oneway, chaos-proxy-heal, chaos-proxy-heal-oneway, chaos-proxy-stats, chaos-proxy-stop

/// SplitMix64 state uses two unsigned 32-bit limbs, avoiding raw-i64 struct range guards.
struct ChaosRng {
  int64_t hi;
  int64_t lo;
};

[[nodiscard]] inline ChaosRng make_chaosrng(int64_t hi, int64_t lo) {
  return ChaosRng{std::move(hi), std::move(lo)};
}

/// Stable priority timer entry; seq breaks equal-deadline ties in insertion order.
struct SimTimer {
  int64_t fire_ms;
  int64_t seq;
  std::string node;
  AlSym tag;
  std::string payload;
};

[[nodiscard]] inline SimTimer make_simtimer(int64_t fire_ms, int64_t seq, std::string node, AlSym tag, std::string payload) {
  return SimTimer{std::move(fire_ms), std::move(seq), std::move(node), std::move(tag), std::move(payload)};
}

/// Immutable monotonic time and sorted timer queue, advancing directly to the next deadline.
struct SimClock {
  int64_t now_ms;
  int64_t next_seq;
  std::vector<SimTimer> queue;
};

[[nodiscard]] inline SimClock make_simclock(int64_t now_ms, int64_t next_seq, std::vector<SimTimer> queue) {
  return SimClock{std::move(now_ms), std::move(next_seq), std::move(queue)};
}

/// Percent probabilities and inclusive latency bounds; reorder adds extra latency.
struct FaultConfig {
  int64_t drop_pct;
  int64_t dup_pct;
  int64_t min_delay_ms;
  int64_t max_delay_ms;
  int64_t reorder_pct;
};

[[nodiscard]] inline FaultConfig make_faultconfig(int64_t drop_pct, int64_t dup_pct, int64_t min_delay_ms, int64_t max_delay_ms, int64_t reorder_pct) {
  return FaultConfig{std::move(drop_pct), std::move(dup_pct), std::move(min_delay_ms), std::move(max_delay_ms), std::move(reorder_pct)};
}

/// Virtual event identity survives delays and determines FIFO ties.
struct SimEvent {
  int64_t deliver_ms;
  int64_t seq;
  AlSym kind;
  std::string src;
  std::string dst;
  std::string payload;
};

[[nodiscard]] inline SimEvent make_simevent(int64_t deliver_ms, int64_t seq, AlSym kind, std::string src, std::string dst, std::string payload) {
  return SimEvent{std::move(deliver_ms), std::move(seq), std::move(kind), std::move(src), std::move(dst), std::move(payload)};
}

/// Dispatches preserve exact application payload bytes; fault records serialize their control arguments.
struct TraceEntry {
  int64_t step;
  int64_t virtual_ms;
  AlSym kind;
  std::string src;
  std::string dst;
  std::string payload;
};

[[nodiscard]] inline TraceEntry make_traceentry(int64_t step, int64_t virtual_ms, AlSym kind, std::string src, std::string dst, std::string payload) {
  return TraceEntry{std::move(step), std::move(virtual_ms), std::move(kind), std::move(src), std::move(dst), std::move(payload)};
}

/// Chronological public trace, stored reversed inside worlds for O(1) recording.
using SimTrace = std::vector<TraceEntry>;

/// Persistent complete simulator state. No map iteration or host entropy influences dispatch.
struct SimWorld {
  int64_t now_ms;
  int64_t step;
  int64_t next_seq;
  ChaosRng rng;
  FaultConfig cfg;
  std::vector<SimEvent> queue;
  std::unordered_map<std::string, bool> partitions;
  std::unordered_map<std::string, bool> crashed;
  std::unordered_map<std::string, int64_t> clock_skew;
  SimTrace trace_rev;
};

[[nodiscard]] inline SimWorld make_simworld(int64_t now_ms, int64_t step, int64_t next_seq, ChaosRng rng, FaultConfig cfg, std::vector<SimEvent> queue, std::unordered_map<std::string, bool> partitions, std::unordered_map<std::string, bool> crashed, std::unordered_map<std::string, int64_t> clock_skew, SimTrace trace_rev) {
  return SimWorld{std::move(now_ms), std::move(step), std::move(next_seq), std::move(rng), std::move(cfg), std::move(queue), std::move(partitions), std::move(crashed), std::move(clock_skew), std::move(trace_rev)};
}

/// Exact first failure, or ok with sentinel seed -1 when every checked run passes.
struct CheckResult {
  bool ok;
  int64_t seed;
  int64_t step;
  SimTrace trace;
  std::string detail;
};

[[nodiscard]] inline CheckResult make_checkresult(bool ok, int64_t seed, int64_t step, SimTrace trace, std::string detail) {
  return CheckResult{std::move(ok), std::move(seed), std::move(step), std::move(trace), std::move(detail)};
}

/// Faults apply before dispatch at-step; delay/drop select queued messages by directed link.
struct FaultOp {
  int64_t at_step;
  AlSym kind;
  std::string a;
  std::string b;
  int64_t param;
};

[[nodiscard]] inline FaultOp make_faultop(int64_t at_step, AlSym kind, std::string a, std::string b, int64_t param) {
  return FaultOp{std::move(at_step), std::move(kind), std::move(a), std::move(b), std::move(param)};
}

/// Replay schedules use nonnegative nondecreasing dispatch indexes, not stable event identities.
using FaultSchedule = std::vector<FaultOp>;

/// Shrinker result reports reproduction and predicate evaluations, never claiming global minimality.
struct ShrinkResult {
  bool reproduced;
  int64_t orig_len;
  int64_t min_len;
  int64_t evals;
  FaultSchedule schedule;
};

[[nodiscard]] inline ShrinkResult make_shrinkresult(bool reproduced, int64_t orig_len, int64_t min_len, int64_t evals, FaultSchedule schedule) {
  return ShrinkResult{std::move(reproduced), std::move(orig_len), std::move(min_len), std::move(evals), std::move(schedule)};
}

/// Routed application envelope shared by all registered actors.
struct ChaosEnvelope {
  std::string from;
  std::string to;
  std::string payload;
};

[[nodiscard]] inline ChaosEnvelope make_chaosenvelope(std::string from, std::string to, std::string payload) {
  return ChaosEnvelope{std::move(from), std::move(to), std::move(payload)};
}

/// Wave-T9A typed target mailbox, never an erased pid.
using ChaosNodePid = AlPid<ChaosEnvelope>;

/// Live routing counters count attempted delivery, drops, partition blocks, delayed sends, and dead targets.
struct ChaosProxyStats {
  int64_t delivered;
  int64_t dropped;
  int64_t partitioned;
  int64_t delayed;
  int64_t dropped_dead;
};

[[nodiscard]] inline ChaosProxyStats make_chaosproxystats(int64_t delivered, int64_t dropped, int64_t partitioned, int64_t delayed, int64_t dropped_dead) {
  return ChaosProxyStats{std::move(delivered), std::move(dropped), std::move(partitioned), std::move(delayed), std::move(dropped_dead)};
}

/// Correlated control acknowledgement carrying the caller's request ref and status tag.
struct ChaosProxyAck {
  int64_t ref;
  AlSym status;
};

[[nodiscard]] inline ChaosProxyAck make_chaosproxyack(int64_t ref, AlSym status) {
  return ChaosProxyAck{std::move(ref), std::move(status)};
}

/// Correlated stats response carrying the caller's request ref and counter snapshot.
struct ChaosProxyStatsReply {
  int64_t ref;
  ChaosProxyStats stats;
};

[[nodiscard]] inline ChaosProxyStatsReply make_chaosproxystatsreply(int64_t ref, ChaosProxyStats stats) {
  return ChaosProxyStatsReply{std::move(ref), std::move(stats)};
}

/// Control response mailbox is separate from the target application mailbox.
using ChaosProxyReply = AlVal /* ChaosProxyAck | ChaosProxyStatsReply */;

/// Typed live proxy protocol; serialized controls form barriers for earlier sends from the same caller.
struct ProxyRegister {
  std::string name;
  ChaosNodePid target;
  int64_t ref;
  AlPid<ChaosProxyReply> reply_to;
};

struct ProxySend {
  std::string from;
  std::string to;
  std::string payload;
};

struct ProxyPartition {
  std::string a;
  std::string b;
  int64_t ref;
  AlPid<ChaosProxyReply> reply_to;
};

struct ProxyPartitionOneway {
  std::string a;
  std::string b;
  int64_t ref;
  AlPid<ChaosProxyReply> reply_to;
};

struct ProxyHeal {
  std::string a;
  std::string b;
  int64_t ref;
  AlPid<ChaosProxyReply> reply_to;
};

struct ProxyHealOneway {
  std::string a;
  std::string b;
  int64_t ref;
  AlPid<ChaosProxyReply> reply_to;
};

struct ProxyStats {
  int64_t ref;
  AlPid<ChaosProxyReply> reply_to;
};

struct ProxyStop {
  int64_t ref;
  AlPid<ChaosProxyReply> reply_to;
};

using ChaosProxyMsg = std::variant<ProxyRegister, ProxySend, ProxyPartition, ProxyPartitionOneway, ProxyHeal, ProxyHealOneway, ProxyStats, ProxyStop>;

/// Typed proxy actor mailbox.
using ChaosProxyPid = AlPid<ChaosProxyMsg>;

/// Pending live envelope priority; wall deadlines are not a deterministic replay guarantee.
struct ProxyPending {
  int64_t due_ms;
  int64_t seq;
  std::string from;
  std::string to;
  std::string payload;
};

[[nodiscard]] inline ProxyPending make_proxypending(int64_t due_ms, int64_t seq, std::string from, std::string to, std::string payload) {
  return ProxyPending{std::move(due_ms), std::move(seq), std::move(from), std::move(to), std::move(payload)};
}

struct ChaosRng;
struct SimTimer;
struct SimClock;
struct FaultConfig;
struct SimEvent;
struct TraceEntry;
struct SimWorld;
struct CheckResult;
struct FaultOp;
struct ShrinkResult;
struct ChaosEnvelope;
struct ChaosProxyStats;
struct ChaosProxyAck;
struct ChaosProxyStatsReply;
struct ProxyPending;
[[nodiscard]] int64_t pct(int64_t x);
[[nodiscard]] std::vector<SimEvent> event_insert(SimEvent ev, std::vector<SimEvent> q, std::vector<SimEvent> acc);

/// XOR two unsigned 64-bit words, keeping each limb fixnum-safe.
// local
[[nodiscard]] ChaosRng xor64(ChaosRng a, ChaosRng b) {
  return make_chaosrng((a.hi ^ b.hi), (a.lo ^ b.lo));
}

/// Logical right shift by 1..31 bits across the unsigned limb boundary.
// local
[[nodiscard]] ChaosRng shr64(ChaosRng a, int64_t n) {
  return make_chaosrng(
    al_shr(a.hi, n),
    (al_shr(a.lo, n) | (al_shl(a.hi, al_fx_sub(int64_t{32}, n)) & int64_t{4294967295LL}))
  );
}

/// Multiply modulo 2^64 using 16-bit schoolbook limbs; intermediates fit in 34 bits.
// local
[[nodiscard]] ChaosRng mul64(ChaosRng a, ChaosRng b) {
  const auto a0 = (a.lo & int64_t{65535});
  const auto a1 = al_shr(a.lo, int64_t{16});
  const auto a2 = (a.hi & int64_t{65535});
  const auto a3 = al_shr(a.hi, int64_t{16});
  const auto b0 = (b.lo & int64_t{65535});
  const auto b1 = al_shr(b.lo, int64_t{16});
  const auto b2 = (b.hi & int64_t{65535});
  const auto b3 = al_shr(b.hi, int64_t{16});
  const auto c0 = (a0 * b0);
  const auto c1 = ((a1 * b0) + (a0 * b1) + al_shr(c0, int64_t{16}));
  const auto c2 = ((a2 * b0) + (a1 * b1) + (a0 * b2) + al_shr(c1, int64_t{16}));
  const auto c3 = ((a3 * b0) + (a2 * b1) + (a1 * b2) + (a0 * b3) + al_shr(c2, int64_t{16}));
  return make_chaosrng(
    ((c2 & int64_t{65535}) | al_shl((c3 & int64_t{65535}), int64_t{16})),
    ((c0 & int64_t{65535}) | al_shl((c1 & int64_t{65535}), int64_t{16}))
  );
}

/// Standard SplitMix64 avalanche with the published multipliers and logical shifts.
// local
[[nodiscard]] ChaosRng mix64(ChaosRng z) {
  const auto a = mul64(
    xor64(z, shr64(z, int64_t{30})),
    make_chaosrng(int64_t{3210233709LL}, int64_t{484763065})
  );
  const auto b = mul64(
    xor64(a, shr64(a, int64_t{27})),
    make_chaosrng(int64_t{2496678331LL}, int64_t{321982955})
  );
  return xor64(b, shr64(b, int64_t{31}));
}

/// Preserve signed seed bits, sign-extending negative guarded Alien i64 seeds into 64-bit state.
[[nodiscard]] ChaosRng chaos_rng_new(int64_t seed) {
  return make_chaosrng(
    (al_shr(seed, int64_t{32}) & int64_t{4294967295LL}),
    (seed & int64_t{4294967295LL})
  );
}

/// Add the SplitMix64 Weyl increment with explicit carry and modulo-32-bit limb masking.
// local
[[nodiscard]] ChaosRng advance64(ChaosRng rng) {
  const auto lo = (rng.lo + int64_t{2135587861});
  return make_chaosrng(
    ((rng.hi + int64_t{2654435769LL} + al_shr(lo, int64_t{32})) & int64_t{4294967295LL}),
    (lo & int64_t{4294967295LL})
  );
}

/// Expose the exact first standard unsigned SplitMix64 output as (hi, lo) limbs.
[[nodiscard]] ChaosRng chaos_rng_splitmix(int64_t seed) {
  return mix64(advance64(chaos_rng_new(seed)));
}

/// Return the exact unsigned 64-bit output limbs plus next state, without losing low output bits.
[[nodiscard]] std::pair<ChaosRng, ChaosRng> chaos_rng_next64(ChaosRng rng) {
  const auto s = advance64(rng);
  return std::pair<ChaosRng, ChaosRng>{mix64(s), s};
}

/// Advance the full 64-bit stream; return its top 60 bits as a guarded fixnum sample plus next state.
[[nodiscard]] std::pair<int64_t, ChaosRng> chaos_rng_next(ChaosRng rng) {
  const auto p = chaos_rng_next64(rng);
  const auto out = al_head(p);
  return std::pair<int64_t, ChaosRng>{(al_shl(out.hi, int64_t{28}) | al_shr(out.lo, int64_t{4})), al_tail(p)};
}

/// Reject the short modulo tail so bounded fixnum samples are unbiased.
// local
[[nodiscard]] std::pair<int64_t, ChaosRng> range_loop(ChaosRng rng, int64_t lo, int64_t span, int64_t limit) {
  const auto p = chaos_rng_next(rng);
  if (al_head(p) <= limit) {
    return std::pair<int64_t, ChaosRng>{(lo + al_mod(al_head(p), span)), al_tail(p)};
  } else {
    return range_loop(al_tail(p), lo, span, limit);
  }
}

/// Sample inclusive fixnum bounds; spans exceeding the guarded fixnum maximum fail explicitly.
[[nodiscard]] std::pair<int64_t, ChaosRng> chaos_rng_range(ChaosRng rng, int64_t lo, int64_t hi) {
  if (hi <= lo) {
    return std::pair<int64_t, ChaosRng>{lo, rng};
  } else {
    const auto span = ((hi - lo) + int64_t{1});
    if (span > int64_t{1152921504606846975LL}) {
      throw std::runtime_error(al_str("chaos-rng-range: span exceeds fixnum maximum"));
    } else {
      return range_loop(
        rng,
        lo,
        span,
        ((al_div(int64_t{1152921504606846976LL}, span) * span) - int64_t{1})
      );
    }
  }
}

/// Sample a clamped percent probability; endpoints consume no randomness.
[[nodiscard]] std::pair<bool, ChaosRng> chaos_rng_prob(ChaosRng rng, int64_t pct) {
  if (pct <= int64_t{0}) {
    return std::pair<bool, ChaosRng>{nullptr, rng};
  } else if (pct >= int64_t{100}) {
    return std::pair<bool, ChaosRng>{true, rng};
  } else {
    const auto p = chaos_rng_range(rng, int64_t{0}, int64_t{99});
    return std::pair<bool, ChaosRng>{(al_head(p) < pct), al_tail(p)};
  }
}

/// Sample a clamped per-thousand probability; endpoints consume no randomness.
[[nodiscard]] std::pair<bool, ChaosRng> chaos_rng_chance(ChaosRng rng, int64_t permille) {
  if (permille <= int64_t{0}) {
    return std::pair<bool, ChaosRng>{nullptr, rng};
  } else if (permille >= int64_t{1000}) {
    return std::pair<bool, ChaosRng>{true, rng};
  } else {
    const auto p = chaos_rng_range(rng, int64_t{0}, int64_t{999});
    return std::pair<bool, ChaosRng>{(al_head(p) < permille), al_tail(p)};
  }
}

/// Restore a scanned reverse prefix without non-tail recursion.
// local
template <typename A = AlVal>
[[nodiscard]] std::vector<A> rev_append(std::vector<A> pre, std::vector<A> xs) {
  if (al_list_empty(pre)) {
    return xs;
  } else {
    return rev_append(al_tail(pre), al_cons(al_head(pre), xs));
  }
}

/// Stable priority insertion keeps all timer deadlines ordered.
// local
[[nodiscard]] std::vector<SimTimer> timer_insert(SimTimer item, std::vector<SimTimer> q, std::vector<SimTimer> acc) {
  if (al_list_empty(q)) {
    return rev_append(acc, al_list(item));
  } else if (item.fire_ms < al_head(q).fire_ms) {
    return rev_append(acc, al_cons(item, q));
  } else {
    return timer_insert(item, al_tail(q), al_cons(al_head(q), acc));
  }
}

/// Add two nonnegative 61-bit fixnums, saturating at i64 max (2^60 - 1) so virtual clocks never overflow.
// local
[[nodiscard]] int64_t sat_add_nonneg(int64_t a, int64_t b) {
  if (b > al_fx_sub(int64_t{1152921504606846975LL}, a)) {
    return int64_t{1152921504606846975LL};
  } else {
    return al_fx_add(a, b);
  }
}

/// Add a nonnegative virtual clock and a signed skew, saturating at i64 max without BigInt promotion.
// local
[[nodiscard]] int64_t sat_add_signed(int64_t a, int64_t b) {
  if (b >= int64_t{0}) {
    return sat_add_nonneg(a, b);
  } else {
    return al_fx_add(a, b);
  }
}

/// Start at a nonnegative virtual millisecond timestamp.
[[nodiscard]] SimClock sim_clock_new(int64_t start) {
  return make_simclock(((start < int64_t{0}) ? int64_t{0} : start), int64_t{0}, nullptr);
}

/// Expose the monotonic timestamp, not wall time.
[[nodiscard]] int64_t sim_clock_now(SimClock clk) {
  return clk.now_ms;
}

/// Count queued timers, including deadlines already passed by explicit advance.
[[nodiscard]] int64_t sim_clock_pending(SimClock clk) {
  return al_len(clk.queue);
}

/// Clamp past deadlines to now and preserve FIFO order for ties.
[[nodiscard]] SimClock sim_clock_schedule_at(SimClock clk, int64_t at_ms, std::string node, AlSym tag, std::string payload) {
  const auto now = clk.now_ms;
  const auto fire = al_if((at_ms < now), [&]() { return now; }, [&]() { return at_ms; });
  const auto seq = clk.next_seq;
  return make_simclock(
    now,
    (seq + int64_t{1}),
    timer_insert(make_simtimer(fire, seq, node, tag, payload), clk.queue, {})
  );
}

/// Schedule relative to now; negative delays are immediate and huge delays saturate at i64 max.
[[nodiscard]] SimClock sim_clock_schedule(SimClock clk, int64_t delay, std::string node, AlSym tag, std::string payload) {
  return sim_clock_schedule_at(
    clk,
    sat_add_nonneg(sim_clock_now(clk), ((delay < int64_t{0}) ? int64_t{0} : delay)),
    node,
    tag,
    payload
  );
}

/// Pop one timer and jump to its deadline; empty queues return nil without changing time.
[[nodiscard]] std::pair<std::optional<SimTimer>, SimClock> sim_clock_pop(SimClock clk) {
  const auto q = clk.queue;
  if (al_is_null(q)) {
    return std::pair<std::optional<SimTimer>, SimClock>{nullptr, clk};
  } else {
    const auto fire = al_head(q).fire_ms;
    const auto now = sim_clock_now(clk);
    return std::pair<std::optional<SimTimer>, SimClock>{al_head(q), make_simclock(
      al_if((fire > now), [&]() { return fire; }, [&]() { return now; }),
      clk.next_seq,
      al_tail(q)
    )};
  }
}

/// Tail-recursively remove all timers matching seq while preserving deadline order.
// local
[[nodiscard]] std::vector<SimTimer> timer_remove_seq(int64_t seq, std::vector<SimTimer> q, std::vector<SimTimer> acc) {
  if (al_list_empty(q)) {
    return al_reverse(acc);
  } else if (al_head(q).seq == seq) {
    return timer_remove_seq(seq, al_tail(q), acc);
  } else {
    return timer_remove_seq(seq, al_tail(q), al_cons(al_head(q), acc));
  }
}

/// Cancel exactly the timer identity returned by simtimer-seq; unknown identities leave the clock unchanged.
[[nodiscard]] SimClock chaos_clock_cancel(SimClock clk, int64_t seq) {
  return make_simclock(clk.now_ms, clk.next_seq, timer_remove_seq(seq, clk.queue, {}));
}

/// Advance monotonically without discarding overdue timers, saturating at i64 max.
[[nodiscard]] SimClock sim_clock_advance(SimClock clk, int64_t delta) {
  return make_simclock(
    sat_add_nonneg(sim_clock_now(clk), ((delta < int64_t{0}) ? int64_t{0} : delta)),
    clk.next_seq,
    clk.queue
  );
}

/// Length framing avoids link collisions when node names themselves contain arrows or delimiters.
// local
[[nodiscard]] std::string link_key(std::string a, std::string b) {
  return al_cat(al_str(al_len(a)), ":", a, b);
}

/// Clamp percent parameters at their public boundary.
// local
[[nodiscard]] int64_t pct(int64_t x) {
  if (x < int64_t{0}) {
    return int64_t{0};
  } else if (x > int64_t{100}) {
    return int64_t{100};
  } else {
    return x;
  }
}

/// Fault-free fixed one-millisecond transport.
[[nodiscard]] FaultConfig fault_config_default() {
  return make_faultconfig(int64_t{0}, int64_t{0}, int64_t{1}, int64_t{1}, int64_t{0});
}

/// Canonicalize public probabilities and negative/reversed latency bounds.
[[nodiscard]] FaultConfig fault_config_make(int64_t drop, int64_t dup, int64_t min_ms, int64_t max_ms, int64_t reorder) {
  const auto lo = ((min_ms < int64_t{0}) ? int64_t{0} : min_ms);
  return make_faultconfig(
    pct(drop),
    pct(dup),
    lo,
    al_if((max_ms < lo), [&]() { return lo; }, [&]() { return max_ms; }),
    pct(reorder)
  );
}

/// Seed a fresh persistent network without external entropy.
[[nodiscard]] SimWorld sim_world_new(int64_t seed, FaultConfig cfg) {
  return make_simworld(
    int64_t{0},
    int64_t{0},
    int64_t{0},
    chaos_rng_new(seed),
    cfg,
    nullptr,
    AlMap{},
    AlMap{},
    AlMap{},
    nullptr
  );
}

/// Expose global virtual time, unaffected by node skew.
[[nodiscard]] int64_t sim_world_now(SimWorld w) {
  return w.now_ms;
}

/// Count dispatched queue entries, including blocked arrivals.
[[nodiscard]] int64_t sim_world_step_count(SimWorld w) {
  return w.step;
}

/// Count queued messages and timers.
[[nodiscard]] int64_t sim_world_pending(SimWorld w) {
  return al_len(w.queue);
}

/// Return chronological immutable records.
[[nodiscard]] SimTrace sim_world_trace(SimWorld w) {
  return al_reverse(w.trace_rev);
}

/// Copy a named world with only the specified (:field expression) overrides.
// macro
[[nodiscard]] AlVal chaos_world_with(auto w, const std::vector<AlVal>& changes) {
  const auto field = [=](auto key, auto keep) -> AlVal {
    const auto change = al_assoc(key, changes);
    if (al_truthy(change)) {
      return al_head(al_tail(change));
    } else {
      return keep;
    }
  };
  return al_list(
    al_sym("make-simworld"),
    field(al_sym(":now-ms"), al_list(al_sym("simworld-now-ms"), w)),
    field(al_sym(":step"), al_list(al_sym("simworld-step"), w)),
    field(al_sym(":next-seq"), al_list(al_sym("simworld-next-seq"), w)),
    field(al_sym(":rng"), al_list(al_sym("simworld-rng"), w)),
    field(al_sym(":cfg"), al_list(al_sym("simworld-cfg"), w)),
    field(al_sym(":queue"), al_list(al_sym("simworld-queue"), w)),
    field(al_sym(":partitions"), al_list(al_sym("simworld-partitions"), w)),
    field(al_sym(":crashed"), al_list(al_sym("simworld-crashed"), w)),
    field(al_sym(":clock-skew"), al_list(al_sym("simworld-clock-skew"), w)),
    field(al_sym(":trace-rev"), al_list(al_sym("simworld-trace-rev"), w))
  );
}

/// Record control faults and dispatches without advancing the dispatch step.
// local
[[nodiscard]] SimWorld record(SimWorld w, AlSym kind, std::string a, std::string b, std::string payload) {
  return chaos_world_with(
    w,
    _trace_rev(al_cons(make_traceentry(w.step, w.now_ms, kind, a, b, payload), w.trace_rev))
  );
}

/// Replace network partitions while retaining every other world component.
// local
[[nodiscard]] SimWorld set_parts(SimWorld w, std::unordered_map<std::string, bool> parts) {
  return chaos_world_with(w, _partitions(parts));
}

/// Set and trace local skew; it never changes the global scheduler's monotonic ordering.
[[nodiscard]] SimWorld sim_world_set_skew(SimWorld w, std::string node, int64_t skew) {
  return record(
    chaos_world_with(w, _clock_skew(al_put(w.clock_skew, node, skew))),
    al_sym("skew"),
    node,
    node,
    al_str(skew)
  );
}

/// Local perceived time may be negative; positive overflow saturates at i64 max.
[[nodiscard]] int64_t sim_world_node_time(SimWorld w, std::string node) {
  return sat_add_signed(
    sim_world_now(w),
    al_narrow<int64_t>(al_map_get_or(w.clock_skew, node, int64_t{0}))
  );
}

/// Block a directed link, without blocking reverse traffic.
[[nodiscard]] SimWorld chaos_partition_oneway(SimWorld w, std::string a, std::string b) {
  return record(
    set_parts(w, al_put(w.partitions, link_key(a, b), true)),
    al_sym("partition-oneway"),
    a,
    b,
    ""
  );
}

/// Block both directed links atomically.
[[nodiscard]] SimWorld chaos_partition(SimWorld w, std::string a, std::string b) {
  return record(
    set_parts(w, al_put(al_put(w.partitions, link_key(a, b), true), link_key(b, a), true)),
    al_sym("partition"),
    a,
    b,
    ""
  );
}

/// Heal only the selected direction, retaining reverse-link isolation.
[[nodiscard]] SimWorld chaos_heal_oneway(SimWorld w, std::string a, std::string b) {
  return record(
    set_parts(w, al_del(w.partitions, link_key(a, b))),
    al_sym("heal-oneway"),
    a,
    b,
    ""
  );
}

/// Heal both directed links without affecting unrelated partitions.
[[nodiscard]] SimWorld chaos_heal(SimWorld w, std::string a, std::string b) {
  return record(
    set_parts(w, al_del(al_del(w.partitions, link_key(a, b)), link_key(b, a))),
    al_sym("heal"),
    a,
    b,
    ""
  );
}

/// Heal every link explicitly, recording the transition.
[[nodiscard]] SimWorld chaos_heal_all(SimWorld w) {
  return record(set_parts(w, {}), al_sym("heal-all"), "", "", "");
}

/// Query a directed partition using a collision-free key.
[[nodiscard]] bool chaos_is_partitioned(SimWorld w, std::string a, std::string b) {
  return al_truthy(al_map_get_or(w.partitions, link_key(a, b), nullptr));
}

/// Tail-recursively purge all pending timers destined for a crashed node.
// local
[[nodiscard]] std::vector<SimEvent> purge_node_timers(std::string node, std::vector<SimEvent> q, std::vector<SimEvent> acc) {
  if (al_list_empty(q)) {
    return al_reverse(acc);
  } else if (al_eq(al_head(q).kind, al_sym("timer")) && al_equal(al_head(q).dst, node)) {
    return purge_node_timers(node, al_tail(q), acc);
  } else {
    return purge_node_timers(node, al_tail(q), al_cons(al_head(q), acc));
  }
}

/// Purge volatile timers on crash and queue lifecycle notifications for the workload callback.
// local
[[nodiscard]] SimWorld node_status(SimWorld w, std::string node, bool down) {
  const auto q = al_if(down, [&]() { return purge_node_timers(node, w.queue, {}); }, [&]() { return w.queue; });
  const auto seq = w.next_seq;
  const auto kind = (down ? al_sym("crash") : al_sym("restart"));
  return record(
    chaos_world_with(
      w,
      _next_seq((seq + int64_t{1})),
      _queue(event_insert(make_simevent(sim_world_now(w), seq, kind, node, node, ""), q, {})),
      _crashed(al_put(w.crashed, node, down))
    ),
    kind,
    node,
    node,
    ""
  );
}

/// Crash purges this node's timers; in-flight packets to other nodes retain their transport semantics.
[[nodiscard]] SimWorld chaos_crash(SimWorld w, std::string node) {
  return node_status(w, node, true);
}

/// Restart notifies the workload to initialize fresh volatile state, without resurrecting old timers.
[[nodiscard]] SimWorld chaos_restart(SimWorld w, std::string node) {
  return node_status(w, node, false);
}

/// Query virtual liveness.
[[nodiscard]] bool chaos_is_crashed(SimWorld w, std::string node) {
  return al_truthy(al_map_get_or(w.crashed, node, nullptr));
}

/// Compare priority by deadline and immutable event sequence.
// local
[[nodiscard]] bool event_before(SimEvent a, SimEvent b) {
  return ((a.deliver_ms < b.deliver_ms) || ((a.deliver_ms == b.deliver_ms) && (a.seq < b.seq)));
}

/// Stable sorted insertion supports jitter, duplicates, and explicit queue delay faults.
// local
[[nodiscard]] std::vector<SimEvent> event_insert(SimEvent ev, std::vector<SimEvent> q, std::vector<SimEvent> acc) {
  if (al_list_empty(q)) {
    return rev_append(acc, al_list(ev));
  } else if (event_before(ev, al_head(q))) {
    return rev_append(acc, al_cons(ev, q));
  } else {
    return event_insert(ev, al_tail(q), al_cons(al_head(q), acc));
  }
}

/// Replace queue, RNG, and next sequence together after scheduling.
// local
[[nodiscard]] SimWorld set_queue(SimWorld w, std::vector<SimEvent> q, ChaosRng rng, int64_t seq) {
  return chaos_world_with(w, _next_seq(seq), _rng(rng), _queue(q));
}

/// Sample transport jitter; reorder extends a subset of deadlines by up to four jitter spans,
/// clamping span products and sums to 61-bit i64 max so extreme FaultConfigs never overflow.
// local
[[nodiscard]] std::pair<int64_t, ChaosRng> sample_delay(ChaosRng rng, FaultConfig cfg) {
  const auto lo = cfg.min_delay_ms;
  const auto hi0 = cfg.max_delay_ms;
  const auto hi = al_if((al_fx_sub(hi0, lo) >= int64_t{1152921504606846975LL}), [&]() { return al_fx_sub(hi0, int64_t{1}); }, [&]() { return hi0; });
  const auto p = chaos_rng_range(rng, lo, hi);
  const auto r = chaos_rng_prob(al_tail(p), cfg.reorder_pct);
  if (al_truthy(al_head(r))) {
    const auto span = al_fx_add(al_fx_sub(hi, lo), int64_t{1});
    const auto extra_hi = al_if((span > int64_t{288230376151711743LL}), [&]() { return int64_t{1152921504606846975LL}; }, [&]() { return al_fx_mul(span, int64_t{4}); });
    const auto extra = chaos_rng_range(al_tail(r), span, extra_hi);
    return std::pair<int64_t, ChaosRng>{sat_add_nonneg(al_head(p), al_head(extra)), al_tail(extra)};
  } else {
    return std::pair<int64_t, ChaosRng>{al_head(p), al_tail(r)};
  }
}

/// Queue a transport message or timer with a clamped deadline and a fresh sequence number.
// local
[[nodiscard]] SimWorld enqueue_event(SimWorld w, AlSym kind, std::string a, std::string b, std::string payload, int64_t delay, ChaosRng rng) {
  const auto seq = w.next_seq;
  const auto due = sat_add_nonneg(sim_world_now(w), ((delay < int64_t{0}) ? int64_t{0} : delay));
  const auto ev = make_simevent(due, seq, kind, a, b, payload);
  return set_queue(w, event_insert(ev, w.queue, {}), rng, (seq + int64_t{1}));
}

/// Apply send-time faults and independently jitter duplicates; blocked sends are traced and consume no RNG draws.
[[nodiscard]] SimWorld sim_world_send(SimWorld w, std::string a, std::string b, std::string payload) {
  if (chaos_is_crashed(w, a) || chaos_is_crashed(w, b) || chaos_is_partitioned(w, a, b)) {
    return record(w, al_sym("drop"), a, b, payload);
  } else {
    const auto cfg = w.cfg;
    const auto drop = chaos_rng_prob(w.rng, cfg.drop_pct);
    if (al_truthy(al_head(drop))) {
      return record(set_queue(w, w.queue, al_tail(drop), w.next_seq), al_sym("drop"), a, b, payload);
    } else {
      const auto delay = sample_delay(al_tail(drop), cfg);
      const auto dup = chaos_rng_prob(al_tail(delay), cfg.dup_pct);
      const auto w1 = enqueue_event(w, al_sym("msg"), a, b, payload, al_head(delay), al_tail(dup));
      if (al_truthy(al_head(dup))) {
        const auto d2 = sample_delay(al_tail(dup), cfg);
        return record(
          enqueue_event(w1, al_sym("msg"), a, b, payload, al_head(d2), al_tail(d2)),
          al_sym("dup"),
          a,
          b,
          payload
        );
      } else {
        return w1;
      }
    }
  }
}

/// Node timers bypass partitions; attempts to schedule while crashed are dropped immediately.
[[nodiscard]] SimWorld sim_world_schedule_timer(SimWorld w, int64_t delay, std::string node, std::string payload) {
  if (chaos_is_crashed(w, node)) {
    return record(w, al_sym("drop"), node, node, payload);
  } else {
    return enqueue_event(w, al_sym("timer"), node, node, payload, delay, w.rng);
  }
}

/// Dispatch exactly one queue entry. nil means empty OR blocked; callers inspect pending count to continue.
[[nodiscard]] std::pair<std::optional<SimEvent>, SimWorld> sim_world_step(SimWorld w) {
  const auto q = w.queue;
  if (al_is_null(q)) {
    return std::pair<std::optional<SimEvent>, SimWorld>{nullptr, w};
  } else {
    const auto ev = al_head(q);
    const auto at_ms = ev.deliver_ms;
    const auto now = sim_world_now(w);
    const auto w1 = chaos_world_with(
      w,
      _now_ms(al_if((at_ms > now), [&]() { return at_ms; }, [&]() { return now; })),
      _step((w.step + int64_t{1})),
      _queue(al_tail(q))
    );
    const auto blocked = al_and(
      (!(al_eq(ev.kind, al_sym("crash")) || al_eq(ev.kind, al_sym("restart")))),
      [&]() -> AlVal {
        return al_or(
          chaos_is_crashed(w, ev.dst),
          [&]() -> AlVal {
            return (al_eq(ev.kind, al_sym("msg")) && chaos_is_partitioned(w, ev.src, ev.dst));
          }
        );
      }
    );
    return std::pair<std::optional<SimEvent>, SimWorld>{al_if(al_truthy(blocked), [&]() { return nullptr; }, [&]() { return ev; }), record(
      w1,
      al_if(al_truthy(blocked), [&]() { return al_sym("drop"); }, [&]() { return ev.kind; }),
      ev.src,
      ev.dst,
      ev.payload
    )};
  }
}

/// Compare all record fields, including payload bytes and fault transitions.
[[nodiscard]] bool sim_trace_equal(SimTrace a, SimTrace b) {
  return al_equal(a, b);
}

/// Canonical S-expression serialization is unambiguous even for newlines, arrows, and quotes in payloads.
[[nodiscard]] std::string sim_trace_format(SimTrace tr) {
  return al_str(tr);
}

/// Check initial state and every dispatch, bounding dropped arrivals as well as delivered events.
// local
template <typename S = AlVal>
[[nodiscard]] std::optional<CheckResult> run_seed(int64_t seed, int64_t rem, S state, SimWorld w, std::type_identity_t<std::function<std::pair<S, SimWorld>(SimEvent, S, SimWorld)>> step_fn, std::type_identity_t<std::function<std::optional<std::string>(S, SimWorld)>> inv) {
  const auto err = inv(state, w);
  if (!al_is_null(err)) {
    return make_checkresult(nullptr, seed, w.step, sim_world_trace(w), err);
  } else if ((rem <= int64_t{0}) || (sim_world_pending(w) == int64_t{0})) {
    return std::nullopt;
  } else {
    const auto p = sim_world_step(w);
    const auto ev = al_head(p);
    const auto w1 = al_tail(p);
    if (al_is_null(ev)) {
      return run_seed(seed, (rem - int64_t{1}), state, w1, step_fn, inv);
    } else {
      const auto res = step_fn(ev, state, w1);
      return run_seed(seed, (rem - int64_t{1}), al_head(res), al_tail(res), step_fn, inv);
    }
  }
}

/// Stop at the first failing seed and retain its exact diagnostic and trace.
// local
template <typename S = AlVal>
[[nodiscard]] CheckResult seeds_loop(int64_t seed, int64_t n, int64_t steps, FaultConfig cfg, std::type_identity_t<std::function<std::pair<S, SimWorld>(int64_t, SimWorld)>> init, std::type_identity_t<std::function<std::pair<S, SimWorld>(SimEvent, S, SimWorld)>> step_fn, std::type_identity_t<std::function<std::optional<std::string>(S, SimWorld)>> inv) {
  if (n <= int64_t{0}) {
    return make_checkresult(true, int64_t{-1}, int64_t{0}, nullptr, "");
  } else {
    const auto p = init(seed, sim_world_new(seed, cfg));
    const auto fail = run_seed(seed, steps, al_head(p), al_tail(p), step_fn, inv);
    const auto next_seed = al_if((seed == int64_t{1152921504606846975LL}), [&]() { return int64_t{-1152921504606846976LL}; }, [&]() { return al_fx_add(seed, int64_t{1}); });
    if (al_is_null(fail)) {
      return seeds_loop(next_seed, (n - int64_t{1}), steps, cfg, init, step_fn, inv);
    } else {
      return (*fail);
    }
  }
}

/// Workload transitions and invariant are pure callbacks; nil diagnostic means invariant holds.
template <typename S = AlVal>
[[nodiscard]] CheckResult chaos_check_seeds(int64_t seed, int64_t n, int64_t steps, FaultConfig cfg, std::type_identity_t<std::function<std::pair<S, SimWorld>(int64_t, SimWorld)>> init, std::type_identity_t<std::function<std::pair<S, SimWorld>(SimEvent, S, SimWorld)>> step_fn, std::type_identity_t<std::function<std::optional<std::string>(S, SimWorld)>> inv) {
  return seeds_loop(seed, n, steps, cfg, init, step_fn, inv);
}

/// Rebuild a sorted event queue after delaying or dropping every queued message on a directed link.
// local
[[nodiscard]] std::vector<SimEvent> fault_queue(std::vector<SimEvent> q, FaultOp op, std::vector<SimEvent> out) {
  if (al_list_empty(q)) {
    return out;
  } else {
    const auto ev = al_head(q);
    const auto hit = (al_eq(ev.kind, al_sym("msg")) && al_equal(ev.src, op.a) && al_equal(ev.dst, op.b));
    if (al_truthy(hit) && al_eq(op.kind, al_sym("drop"))) {
      return fault_queue(al_tail(q), op, out);
    } else if (al_truthy(hit) && al_eq(op.kind, al_sym("delay"))) {
      const auto d = op.param;
      return fault_queue(
        al_tail(q),
        op,
        event_insert(
          make_simevent(
            sat_add_nonneg(
              ev.deliver_ms,
              al_if((d < int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return d; })
            ),
            ev.seq,
            ev.kind,
            ev.src,
            ev.dst,
            ev.payload
          ),
          out,
          {}
        )
      );
    } else {
      return fault_queue(al_tail(q), op, event_insert(ev, out, {}));
    }
  }
}

/// Apply one explicit injection now; schedule timing belongs to chaos-schedule-step, not this primitive.
[[nodiscard]] SimWorld chaos_apply_fault(SimWorld w, FaultOp op) {
  const auto k = op.kind;
  const auto a = op.a;
  const auto b = op.b;
  const auto p = op.param;
  if (al_eq(k, al_sym("partition"))) {
    return chaos_partition(w, a, b);
  } else if (al_eq(k, al_sym("partition-oneway"))) {
    return chaos_partition_oneway(w, a, b);
  } else if (al_eq(k, al_sym("heal-oneway"))) {
    return chaos_heal_oneway(w, a, b);
  } else if (al_eq(k, al_sym("heal"))) {
    return chaos_heal(w, a, b);
  } else if (al_eq(k, al_sym("heal-all"))) {
    return chaos_heal_all(w);
  } else if (al_eq(k, al_sym("crash"))) {
    return chaos_crash(w, a);
  } else if (al_eq(k, al_sym("restart"))) {
    return chaos_restart(w, a);
  } else if (al_eq(k, al_sym("skew"))) {
    return sim_world_set_skew(w, a, p);
  } else if (al_eq(k, al_sym("inject"))) {
    return record(
      sim_world_schedule_timer(w, p, a, b),
      al_sym("inject"),
      a,
      a,
      al_str(al_list(p, b))
    );
  } else if (al_eq(k, al_sym("drop")) || al_eq(k, al_sym("delay"))) {
    return record(
      set_queue(w, fault_queue(w.queue, op, {}), w.rng, w.next_seq),
      k,
      a,
      b,
      al_str(p)
    );
  } else {
    throw std::runtime_error(al_str(al_cat("chaos-apply-fault: unknown kind ", al_str(k))));
  }
}

/// Reject malformed ordering rather than silently re-timing a fault hidden behind a later index.
// local
[[nodiscard]] bool validate_schedule(FaultSchedule sched, int64_t previous) {
  if (al_list_empty(sched)) {
    return true;
  } else {
    const auto at_step = al_head(sched).at_step;
    if (at_step < previous) {
      throw std::runtime_error(al_str("chaos schedule: indexes must be nonnegative and nondecreasing"));
    } else {
      return validate_schedule(al_tail(sched), at_step);
    }
  }
}

/// Apply the validated due prefix, preserving order for equal dispatch indexes.
// local
[[nodiscard]] std::pair<FaultSchedule, SimWorld> apply_due(SimWorld w, FaultSchedule sched) {
  if (al_list_empty(sched) || (al_head(sched).at_step > w.step)) {
    return std::pair<FaultSchedule, SimWorld>{sched, w};
  } else {
    return apply_due(chaos_apply_fault(w, al_head(sched)), al_tail(sched));
  }
}

/// Apply all due faults without dispatching; retained indexes refer to the reduced run's dispatch count.
[[nodiscard]] std::pair<FaultSchedule, SimWorld> chaos_schedule_step(SimWorld w, FaultSchedule sched) {
  (void)(validate_schedule(sched, int64_t{0}));
  return apply_due(w, sched);
}

/// Remove a contiguous list interval without changing retained fault dispatch indexes.
// local
[[nodiscard]] FaultSchedule remove_range(FaultSchedule xs, int64_t lo, int64_t hi, int64_t idx, FaultSchedule acc) {
  if (al_list_empty(xs)) {
    return al_reverse(acc);
  } else {
    return remove_range(
      al_tail(xs),
      lo,
      hi,
      (idx + int64_t{1}),
      al_if(((idx >= lo) && (idx < hi)), [&]() { return acc; }, [&]() { return al_cons(al_head(xs), acc); })
    );
  }
}

/// Extract a contiguous chunk for the subset phase of ddmin.
// local
[[nodiscard]] FaultSchedule take_range(FaultSchedule xs, int64_t lo, int64_t hi, int64_t idx, FaultSchedule acc) {
  if (al_list_empty(xs) || (idx >= hi)) {
    return al_reverse(acc);
  } else {
    return take_range(
      al_tail(xs),
      lo,
      hi,
      (idx + int64_t{1}),
      al_if((idx >= lo), [&]() { return al_cons(al_head(xs), acc); }, [&]() { return acc; })
    );
  }
}

/// Test subsets then complements; nil is only a miss because empty failure is checked before ddmin.
// local
[[nodiscard]] std::pair<std::optional<FaultSchedule>, int64_t> try_chunks(FaultSchedule xs, int64_t n, int64_t idx, bool subset, int64_t evals, std::function<bool(FaultSchedule)> pred) {
  if (idx >= n) {
    return std::pair<std::optional<FaultSchedule>, int64_t>{nullptr, evals};
  } else {
    const auto total = al_len(xs);
    const auto lo = al_div((total * idx), n);
    const auto hi = al_div((total * (idx + int64_t{1})), n);
    const auto cand = al_if(subset, [&]() { return take_range(xs, lo, hi, int64_t{0}, {}); }, [&]() { return remove_range(xs, lo, hi, int64_t{0}, {}); });
    if (al_truthy(pred(cand))) {
      return std::pair<std::optional<FaultSchedule>, int64_t>{cand, (evals + int64_t{1})};
    } else {
      return try_chunks(xs, n, (idx + int64_t{1}), subset, (evals + int64_t{1}), pred);
    }
  }
}

/// Refine binary partitions until every single deletion is tested on the final failing sequence.
// local
[[nodiscard]] ShrinkResult ddmin(FaultSchedule xs, int64_t n, int64_t orig, int64_t evals, std::function<bool(FaultSchedule)> pred) {
  const auto total = al_len(xs);
  if (total <= int64_t{1}) {
    return make_shrinkresult(true, orig, total, evals, xs);
  } else {
    const auto gran = al_if((n > total), [&]() { return total; }, [&]() { return n; });
    const auto sub = try_chunks(xs, gran, int64_t{0}, true, evals, pred);
    if (!al_is_null(al_head(sub))) {
      return ddmin(al_head(sub), int64_t{2}, orig, al_tail(sub), pred);
    } else {
      const auto comp = al_if((gran == int64_t{2}), [&]() { return al_cons(nullptr, al_tail(sub)); }, [&]() { return try_chunks(xs, gran, int64_t{0}, false, al_tail(sub), pred); });
      if (!al_is_null(al_head(comp))) {
        return ddmin(
          al_head(comp),
          al_if((gran > int64_t{2}), [&]() { return (gran - int64_t{1}); }, [&]() { return int64_t{2}; }),
          orig,
          al_tail(comp),
          pred
        );
      } else if (gran < total) {
        return ddmin(xs, (gran * int64_t{2}), orig, al_tail(comp), pred);
      } else {
        return make_shrinkresult(true, orig, total, al_tail(comp), xs);
      }
    }
  }
}

/// The pure predicate must identify the SAME violation, not just any failure. Result is 1-minimal.
[[nodiscard]] ShrinkResult chaos_shrink(FaultSchedule sched, std::function<bool(FaultSchedule)> pred) {
  (void)(validate_schedule(sched, int64_t{0}));
  const auto orig = al_len(sched);
  if (!al_truthy(pred(sched))) {
    return make_shrinkresult(nullptr, orig, orig, int64_t{1}, sched);
  } else if (al_list_empty(sched)) {
    return make_shrinkresult(true, int64_t{0}, int64_t{0}, int64_t{1}, nullptr);
  } else if (al_truthy(pred(nullptr))) {
    return make_shrinkresult(true, orig, int64_t{0}, int64_t{2}, nullptr);
  } else {
    return ddmin(sched, int64_t{2}, orig, int64_t{2}, pred);
  }
}

/// Isolate host time at the live adapter boundary.
// local
// effects: !io
[[nodiscard]] int64_t wall_ms() {
  return al_div(al_sys_time_ns(), int64_t{1000000});
}

/// Mint a monotonic positive fixnum correlation token for synchronous proxy controls.
// local
// effects: !io
[[nodiscard]] int64_t fresh_ref() {
  const auto v = (al_sys_time_ns() & int64_t{1152921504606846975LL});
  if (v == int64_t{0}) {
    return int64_t{1};
  } else {
    return v;
  }
}

/// Stable deadline insertion for seeded delays.
// local
[[nodiscard]] std::vector<ProxyPending> pending_insert(ProxyPending ev, std::vector<ProxyPending> q, std::vector<ProxyPending> acc) {
  if (al_list_empty(q)) {
    return rev_append(acc, al_list(ev));
  } else if (ev.due_ms < al_head(q).due_ms) {
    return rev_append(acc, al_cons(ev, q));
  } else {
    return pending_insert(ev, al_tail(q), al_cons(al_head(q), acc));
  }
}

/// Evict every node alias pointing to a dead pid and mark those names as dead.
// local
template <typename M = AlVal>
[[nodiscard]] std::pair<std::unordered_map<std::string, ChaosNodePid>, std::unordered_map<std::string, bool>> evict_dead_keys(std::vector<std::string> ks, AlPid<M> dead_pid, std::unordered_map<std::string, ChaosNodePid> nodes, std::unordered_map<std::string, bool> dead) {
  if (al_list_empty(ks)) {
    return std::pair<std::unordered_map<std::string, ChaosNodePid>, std::unordered_map<std::string, bool>>{nodes, dead};
  } else {
    const auto k = al_head(ks);
    if (al_equal(al_get(nodes, k), dead_pid)) {
      return evict_dead_keys(al_tail(ks), dead_pid, al_del(nodes, k), al_put(dead, k, true));
    } else {
      return evict_dead_keys(al_tail(ks), dead_pid, nodes, dead);
    }
  }
}

/// Non-blockingly process all queued monitor DOWN notices before routing or flushing messages.
// local
// effects: !actors
[[nodiscard]] std::pair<std::unordered_map<std::string, ChaosNodePid>, std::unordered_map<std::string, bool>> drain_downs(std::unordered_map<std::string, ChaosNodePid> nodes, std::unordered_map<std::string, bool> dead) {
  const auto xar_msg = al_recv_timeout(int64_t{0}); // recv-match
  if (al_is_null(xar_msg)) {
    return std::pair<std::unordered_map<std::string, ChaosNodePid>, std::unordered_map<std::string, bool>>{nodes, dead};
  } else {
    const auto xar_m = al_at_c<1>(xar_msg);
    if (al_is_pair(xar_m) &&
      al_eq(al_head(xar_m), al_sym("down")) &&
      (al_is_pair(al_tail(xar_m)) &&
        (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
      const auto p = al_head(al_tail(xar_m));
      [[maybe_unused]] const auto _reason = al_head(al_tail(al_tail(xar_m)));
      if (al_is_pid(p)) {
        const auto next = evict_dead_keys(al_map_keys(nodes), p, nodes, dead);
        return drain_downs(al_head(next), al_tail(next));
      }
    }
    if (al_is_pair(xar_m) &&
      al_eq(al_head(xar_m), al_sym(":down")) &&
      (al_is_pair(al_tail(xar_m)) &&
        (al_is_pair(al_tail(al_tail(xar_m))) &&
          (al_is_pair(al_tail(al_tail(al_tail(xar_m)))) &&
            al_is_null(al_tail(al_tail(al_tail(al_tail(xar_m))))))))) {
      [[maybe_unused]] const auto _ref = al_head(al_tail(xar_m));
      const auto p = al_head(al_tail(al_tail(xar_m)));
      [[maybe_unused]] const auto _reason = al_head(al_tail(al_tail(al_tail(xar_m))));
      if (al_is_pid(p)) {
        const auto next = evict_dead_keys(al_map_keys(nodes), p, nodes, dead);
        return drain_downs(al_head(next), al_tail(next));
      }
    }
    return {};
  }
}

/// Attempt delivery only to live, unpartitioned targets; dead targets increment dropped-dead.
// local
// effects: (!actors !try)
[[nodiscard]] ChaosProxyStats deliver(std::unordered_map<std::string, ChaosNodePid> nodes, std::unordered_map<std::string, bool> dead, std::unordered_map<std::string, bool> parts, ChaosProxyStats st, std::string a, std::string b, std::string payload) {
  const auto d = st.delivered;
  const auto dr = st.dropped;
  const auto p = st.partitioned;
  const auto dl = st.delayed;
  const auto dd = st.dropped_dead;
  if (al_truthy(al_map_get_or(parts, link_key(a, b), nullptr))) {
    return make_chaosproxystats(d, dr, (p + int64_t{1}), dl, dd);
  } else if (!(al_has(nodes, b))) {
    if (al_truthy(al_map_get_or(dead, b, nullptr))) {
      return make_chaosproxystats(d, dr, p, dl, (dd + int64_t{1}));
    } else {
      return make_chaosproxystats(d, (dr + int64_t{1}), p, dl, dd);
    }
  } else {
    const auto res = al_try([=]() -> AlVal {
      return al_send(al_get(nodes, b), make_chaosenvelope(a, b, payload));
    });
    if (al_eq(al_at_c<0>(res), al_sym("ok"))) {
      return make_chaosproxystats((d + int64_t{1}), dr, p, dl, dd);
    } else {
      return make_chaosproxystats(d, dr, p, dl, (dd + int64_t{1}));
    }
  }
}

/// Flush due envelopes before receiving the next control, rechecking partitions and liveness on arrival.
// local
// effects: (!actors !try)
[[nodiscard]] std::pair<std::vector<ProxyPending>, ChaosProxyStats> flush(int64_t now, std::vector<ProxyPending> q, std::unordered_map<std::string, ChaosNodePid> nodes, std::unordered_map<std::string, bool> dead, std::unordered_map<std::string, bool> parts, ChaosProxyStats st) {
  if (al_list_empty(q) || (al_head(q).due_ms > now)) {
    return std::pair<std::vector<ProxyPending>, ChaosProxyStats>{q, st};
  } else {
    const auto ev = al_head(q);
    return flush(
      now,
      al_tail(q),
      nodes,
      dead,
      parts,
      deliver(nodes, dead, parts, st, ev.from, ev.to, ev.payload)
    );
  }
}

/// Tail-position recv-match loop routes deterministic decisions; live wall-time interleavings are not replayable.
// local
// effects: (!io !actors !try)
[[nodiscard]] AlSym proxy_loop(ChaosRng rng, FaultConfig cfg, std::unordered_map<std::string, ChaosNodePid> nodes, std::unordered_map<std::string, bool> dead, std::unordered_map<std::string, bool> parts, std::vector<ProxyPending> q, int64_t seq, ChaosProxyStats stats) {
  const auto drained = drain_downs(nodes, dead);
  const auto live_nodes = al_head(drained);
  const auto dead_nodes = al_tail(drained);
  const auto now = wall_ms();
  const auto f = flush(now, q, live_nodes, dead_nodes, parts, stats);
  const auto pending = al_head(f);
  const auto st = al_tail(f);
  const auto wait = [&]() -> AlVal {
    if (al_is_null(pending)) {
      return int64_t{5000};
    } else {
      const auto d = (al_head(pending).due_ms - now);
      if (d <= int64_t{0}) {
        return int64_t{1};
      } else if (d > int64_t{5000}) {
        return int64_t{5000};
      } else {
        return d;
      }
    }
  }();
  const auto xar_msg = al_recv_timeout(wait); // recv-match
  if (al_is_null(xar_msg)) {
    return proxy_loop(rng, cfg, live_nodes, dead_nodes, parts, pending, seq, st);
  } else {
    const auto xar_m = al_at_c<1>(xar_msg);
    if (al_is_pair(xar_m) &&
      al_eq(al_head(xar_m), al_sym("down")) &&
      (al_is_pair(al_tail(xar_m)) &&
        (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
      const auto p = al_head(al_tail(xar_m));
      [[maybe_unused]] const auto _reason = al_head(al_tail(al_tail(xar_m)));
      if (al_is_pid(p)) {
        const auto next = evict_dead_keys(al_map_keys(live_nodes), p, live_nodes, dead_nodes);
        return proxy_loop(rng, cfg, al_head(next), al_tail(next), parts, pending, seq, st);
      }
    }
    if (al_is_pair(xar_m) &&
      al_eq(al_head(xar_m), al_sym(":down")) &&
      (al_is_pair(al_tail(xar_m)) &&
        (al_is_pair(al_tail(al_tail(xar_m))) &&
          (al_is_pair(al_tail(al_tail(al_tail(xar_m)))) &&
            al_is_null(al_tail(al_tail(al_tail(al_tail(xar_m))))))))) {
      [[maybe_unused]] const auto _ref = al_head(al_tail(xar_m));
      const auto p = al_head(al_tail(al_tail(xar_m)));
      [[maybe_unused]] const auto _reason = al_head(al_tail(al_tail(al_tail(xar_m))));
      if (al_is_pid(p)) {
        const auto next = evict_dead_keys(al_map_keys(live_nodes), p, live_nodes, dead_nodes);
        return proxy_loop(rng, cfg, al_head(next), al_tail(next), parts, pending, seq, st);
      }
    }
    if (const auto* xar_v = al_get_if<ProxyRegister>(xar_m)) {
      const auto name = xar_v->name;
      const auto target = xar_v->target;
      const auto ref = xar_v->ref;
      const auto reply = xar_v->reply_to;
      if (al_has(live_nodes, name) && al_equal(al_get(live_nodes, name), target)) {
        (void)(nullptr);
      } else {
        (void)(al_monitor(target));
      }
      const auto next = drain_downs(al_put(live_nodes, name, target), al_del(dead_nodes, name));
      (void)(al_send(reply, make_chaosproxyack(ref, al_sym("ok"))));
      return proxy_loop(rng, cfg, al_head(next), al_tail(next), parts, pending, seq, st);
    }
    if (const auto* xar_v = al_get_if<ProxyPartition>(xar_m)) {
      const auto a = xar_v->a;
      const auto b = xar_v->b;
      const auto ref = xar_v->ref;
      const auto reply = xar_v->reply_to;
      (void)(al_send(reply, make_chaosproxyack(ref, al_sym("ok"))));
      return proxy_loop(
        rng,
        cfg,
        live_nodes,
        dead_nodes,
        al_put(al_put(parts, link_key(a, b), true), link_key(b, a), true),
        pending,
        seq,
        st
      );
    }
    if (const auto* xar_v = al_get_if<ProxyPartitionOneway>(xar_m)) {
      const auto a = xar_v->a;
      const auto b = xar_v->b;
      const auto ref = xar_v->ref;
      const auto reply = xar_v->reply_to;
      (void)(al_send(reply, make_chaosproxyack(ref, al_sym("ok"))));
      return proxy_loop(
        rng,
        cfg,
        live_nodes,
        dead_nodes,
        al_put(parts, link_key(a, b), true),
        pending,
        seq,
        st
      );
    }
    if (const auto* xar_v = al_get_if<ProxyHeal>(xar_m)) {
      const auto a = xar_v->a;
      const auto b = xar_v->b;
      const auto ref = xar_v->ref;
      const auto reply = xar_v->reply_to;
      (void)(al_send(reply, make_chaosproxyack(ref, al_sym("ok"))));
      return proxy_loop(
        rng,
        cfg,
        live_nodes,
        dead_nodes,
        al_del(al_del(parts, link_key(a, b)), link_key(b, a)),
        pending,
        seq,
        st
      );
    }
    if (const auto* xar_v = al_get_if<ProxyHealOneway>(xar_m)) {
      const auto a = xar_v->a;
      const auto b = xar_v->b;
      const auto ref = xar_v->ref;
      const auto reply = xar_v->reply_to;
      (void)(al_send(reply, make_chaosproxyack(ref, al_sym("ok"))));
      return proxy_loop(
        rng,
        cfg,
        live_nodes,
        dead_nodes,
        al_del(parts, link_key(a, b)),
        pending,
        seq,
        st
      );
    }
    if (const auto* xar_v = al_get_if<ProxyStats>(xar_m)) {
      const auto ref = xar_v->ref;
      const auto reply = xar_v->reply_to;
      (void)(al_send(reply, make_chaosproxystatsreply(ref, st)));
      return proxy_loop(rng, cfg, live_nodes, dead_nodes, parts, pending, seq, st);
    }
    if (const auto* xar_v = al_get_if<ProxyStop>(xar_m)) {
      const auto ref = xar_v->ref;
      const auto reply = xar_v->reply_to;
      (void)(al_send(reply, make_chaosproxyack(ref, al_sym("stopped"))));
      return al_sym("stopped");
    }
    if (const auto* xar_v = al_get_if<ProxySend>(xar_m)) {
      const auto a = xar_v->from;
      const auto b = xar_v->to;
      const auto payload = xar_v->payload;
      if (al_truthy(al_map_get_or(parts, link_key(a, b), nullptr))) {
        return proxy_loop(
          rng,
          cfg,
          live_nodes,
          dead_nodes,
          parts,
          pending,
          seq,
          make_chaosproxystats(
            st.delivered,
            st.dropped,
            (st.partitioned + int64_t{1}),
            st.delayed,
            st.dropped_dead
          )
        );
      } else {
        const auto dr = chaos_rng_prob(rng, cfg.drop_pct);
        if (al_truthy(al_head(dr))) {
          return proxy_loop(
            al_tail(dr),
            cfg,
            live_nodes,
            dead_nodes,
            parts,
            pending,
            seq,
            make_chaosproxystats(
              st.delivered,
              (st.dropped + int64_t{1}),
              st.partitioned,
              st.delayed,
              st.dropped_dead
            )
          );
        } else {
          const auto delay = sample_delay(al_tail(dr), cfg);
          if (al_head(delay) <= int64_t{0}) {
            return proxy_loop(
              al_tail(delay),
              cfg,
              live_nodes,
              dead_nodes,
              parts,
              pending,
              seq,
              deliver(live_nodes, dead_nodes, parts, st, a, b, payload)
            );
          } else {
            return proxy_loop(
              al_tail(delay),
              cfg,
              live_nodes,
              dead_nodes,
              parts,
              pending_insert(
                make_proxypending(sat_add_nonneg(wall_ms(), al_head(delay)), seq, a, b, payload),
                pending,
                {}
              ),
              (seq + int64_t{1}),
              make_chaosproxystats(
                st.delivered,
                st.dropped,
                st.partitioned,
                (st.delayed + int64_t{1}),
                st.dropped_dead
              )
            );
          }
        }
      }
    }
    return {};
  }
}

/// Spawn a typed live green-actor proxy. Duplicate probability is simulator-only in this adapter.
// effects: (!io !actors !try)
[[nodiscard]] ChaosProxyPid chaos_proxy_start(int64_t seed, FaultConfig cfg) {
  return al_spawn([=]() -> AlVal {
    return proxy_loop(
      chaos_rng_new(seed),
      cfg,
      {},
      {},
      {},
      {},
      int64_t{0},
      make_chaosproxystats(int64_t{0}, int64_t{0}, int64_t{0}, int64_t{0}, int64_t{0})
    );
  }, nullptr);
}

/// Await a correlated control acknowledgement matching both the minted ref and expected status tag.
// local
// effects: !actors
[[nodiscard]] bool await_ack(int64_t ref, AlSym expected) {
  const auto xar_msg = al_recv_timeout(int64_t{5000}); // recv-match
  if (al_is_null(xar_msg)) {
    return false;
  } else {
    const auto xar_m = al_at_c<1>(xar_msg);
    if (const auto* xar_v = al_get_if<ChaosProxyAck>(xar_m)) {
      const auto r = xar_v->ref;
      const auto status = xar_v->status;
      if ((r == ref) && al_eq(status, expected)) {
        return true;
      }
    }
    return false;
  }
}

/// Send a live proxy control command and await its correlated status acknowledgement.
// macro
[[nodiscard]] AlVal chaos_proxy_ack_call(auto proxy, auto command, auto status, const std::vector<AlVal>& args) {
  return al_list(
    al_sym("let"),
    al_list(al_list(al_sym("ref#"), al_list(al_sym("fresh-ref")))),
    al_list(
      al_sym("send"),
      proxy,
      al_cons(command, al_append(args, sexp(al_sym("ref#"), sexp(al_sym("self")))))
    ),
    al_list(al_sym("await-ack"), al_sym("ref#"), status)
  );
}

/// Register or replace a typed target; correlates the reply with a fresh monotonic ref.
// effects: (!io !actors)
[[nodiscard]] bool chaos_proxy_register(ChaosProxyPid proxy, std::string name, ChaosNodePid target) {
  return al_truthy(chaos_proxy_ack_call(proxy, proxyregister, al_sym("ok"), name, target));
}

/// Submit an envelope; true reflects runtime send invocation, not proxy liveness or target receipt.
// effects: !actors
[[nodiscard]] bool chaos_proxy_send(ChaosProxyPid proxy, std::string a, std::string b, std::string payload) {
  (void)(al_send(proxy, ProxySend{a, b, payload}));
  return true;
}

/// Acknowledge installation of a bidirectional live partition using a correlated ref.
// effects: (!io !actors)
[[nodiscard]] bool chaos_proxy_partition(ChaosProxyPid proxy, std::string a, std::string b) {
  return al_truthy(chaos_proxy_ack_call(proxy, proxypartition, al_sym("ok"), a, b));
}

/// Acknowledge installation of a one-way live partition (a -> b only) using a correlated ref.
// effects: (!io !actors)
[[nodiscard]] bool chaos_proxy_partition_oneway(ChaosProxyPid proxy, std::string a, std::string b) {
  return al_truthy(chaos_proxy_ack_call(proxy, proxypartitiononeway, al_sym("ok"), a, b));
}

/// Acknowledge healing both directed live links using a correlated ref.
// effects: (!io !actors)
[[nodiscard]] bool chaos_proxy_heal(ChaosProxyPid proxy, std::string a, std::string b) {
  return al_truthy(chaos_proxy_ack_call(proxy, proxyheal, al_sym("ok"), a, b));
}

/// Acknowledge healing a single directed live link (a -> b only) using a correlated ref.
// effects: (!io !actors)
[[nodiscard]] bool chaos_proxy_heal_oneway(ChaosProxyPid proxy, std::string a, std::string b) {
  return al_truthy(chaos_proxy_ack_call(proxy, proxyhealoneway, al_sym("ok"), a, b));
}

/// Read current counters via correlated ref; negative counters signal a control timeout.
// effects: (!io !actors)
[[nodiscard]] ChaosProxyStats chaos_proxy_stats(ChaosProxyPid proxy) {
  const auto ref = fresh_ref();
  (void)(al_send(proxy, ProxyStats{ref, al_self()}));
  const auto xar_msg = al_recv_timeout(int64_t{5000}); // recv-match
  if (al_is_null(xar_msg)) {
    return make_chaosproxystats(int64_t{-1}, int64_t{-1}, int64_t{-1}, int64_t{-1}, int64_t{-1});
  } else {
    const auto xar_m = al_at_c<1>(xar_msg);
    if (const auto* xar_v = al_get_if<ChaosProxyStatsReply>(xar_m)) {
      const auto r = xar_v->ref;
      const auto st = xar_v->stats;
      if (r == ref) {
        return st;
      }
    }
    return {};
  }
}

/// Stop drops outstanding delayed messages and acknowledges loop termination via correlated ref.
// effects: (!io !actors)
[[nodiscard]] bool chaos_proxy_stop(ChaosProxyPid proxy) {
  return al_truthy(chaos_proxy_ack_call(proxy, proxystop, al_sym("stopped")));
}

}  // namespace acr_chaos


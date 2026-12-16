// [Alien pure view (cpp) | 178 fns, 3 structs | 74 effectful]
// effects: spawn=3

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
inline void al_assert(bool ok, const char* kind) { if (!ok) throw std::runtime_error(kind); }
inline AlVal al_recv() { return nullptr; }
inline AlVal al_recv_timeout(const AlVal&) { return nullptr; }
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline std::string al_format_sexp(const AlVal&) { return {}; }
inline std::string al_sha256(const std::string&) { return std::string(32, '\0'); }
inline std::string al_hmac_sha256(const std::string&, const std::string&) { return std::string(32, '\0'); }
template <typename C> inline std::string al_bytes_concat(const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; for (const auto& s : xs) out += al_str(s); return out;
  } else { (void)xs; return {}; }
}
inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }
inline int64_t al_bytes_u32_at(const std::string& s, int64_t i) {
  if (i < 0 || static_cast<std::size_t>(i) + 4 > s.size()) return 0;
  const auto k = static_cast<std::size_t>(i);
  return static_cast<int64_t>(static_cast<uint32_t>(static_cast<unsigned char>(s[k])) |
    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 1])) << 8) |
    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 2])) << 16) |
    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 3])) << 24));
}
inline std::string al_bytes_u32(int64_t) { return std::string(4, '\0'); }
inline std::string al_bytes_u64(int64_t) { return std::string(8, '\0'); }
inline int64_t al_sys_time_ns() { return 0; }
inline AlPid<> al_self() { return 0; }
template <typename... Args> inline AlPid<> al_spawn(Args&&...) { return 0; }
inline AlVal al_send(const AlVal&, const AlVal&) { return nullptr; }
inline AlVal al_monitor(const AlVal&) { return nullptr; }

namespace acr_tls {

// export: tlsconnection, acr-tls-self-check, x25519-scalarmult, x25519-base, chacha20-block, chacha20-encrypt, poly1305-mac, aead-encrypt, aead-decrypt, aes128-ecb-block, aes128-gcm-encrypt, aes128-gcm-decrypt, aes128-gcm-slot-seal, aes128-gcm-slot-open, aes256-gcm-slot-seal, aes256-gcm-slot-open, hkdf-extract, hkdf-expand, hkdf-expand-label, derive-secret, ed25519-sign, ed25519-verify, sha512, ecdsa-p256-verify, ecdsa-p256-sign, ecdsa-p256-public-key, rsa-pss-sha256-verify, rsa-pkcs1-sha256-verify, acr-tls-hostname-match, acr-tls-parse-pem, acr-tls-load-system-ca, acr-tls-parse-ec-key, acr-tls-self-signed-cert, acr-tls-cert-pubkey, acr-tls-connect, acr-tls-connect-pinned, acr-tls-connect-ca, acr-tls-connect-opts, acr-tls-connect-insecure, acr-tls-handoff, acr-tls-handoff-duplex, acr-tls-read-duplex, acr-tls-read-ahead, acr-tls-record-limit, acr-tls-accept, acr-tls-accept-opts, acr-tls-accept-fd, acr-tls-read, acr-tls-write, acr-tls-write-deadline, acr-tls-write-and-close-notify, acr-tls-close, acr-tls-close-notify, acr-tls-scrub, acr-tls-close-scrub, acr-tls-session-secrets, acr-tls-dir-slots, tlsservercfg, acr-tls-server-cfg-opts, acr-tls-accept-fd-opts, acr-tls-key-update, acr-tls-update-owed, acr-tls-cipher, acr-tls-alpn, acr-tls-peer-cert, acr-tls-resumed, acr-tls-take-ticket, acr-https-start, acr-https-port, acr-https-stop, acr-https-get, acr-https-get-pinned, acr-https-get-ca, acr-https-request, acr-https-request-pinned, acr-https-request-ca

// using namespace acr_net  (import acr_net)
// using namespace acr_tls_crypto  (import acr_tls_crypto)
// using namespace crypto_field25519  (import crypto_field25519)
// using namespace crypto_scalar25519  (import crypto_scalar25519)
// using namespace acr_tls_asn1  (import acr_tls_asn1)
// using namespace acr_tls_msg  (import acr_tls_msg)
// using namespace acr_tls_psk  (import acr_tls_psk)
// using namespace acr_tls_pqc  (import acr_tls_pqc)

/// Per-connection metadata: KeyUpdate owed, negotiated suite, ALPN, peer leaf DER, read-ahead buffer/offset,
/// single-owner epoch/lane, and PSK resumption state (resumed flag, resumption_master_secret, latest ticket,
/// scope, and anchored wall-clock second + monotonic nanosecond base).
struct TLSConnMeta {
  bool update_owed;
  int64_t cipher;
  std::string alpn;
  std::string peer_cert;
  std::string rbuf;
  int64_t roff;
  int64_t epoch;
  int64_t lane;
  bool resumed;
  std::string res_secret;
  std::string ticket;
  std::string ticket_scope;
  int64_t ticket_epoch;
  int64_t ticket_base_ns;
  int64_t c_key_slot;
  int64_t s_key_slot;
  int64_t c_sec_slot;
  int64_t s_sec_slot;
};

[[nodiscard]] inline TLSConnMeta make_tlsconnmeta(bool update_owed, int64_t cipher, std::string alpn, std::string peer_cert, std::string rbuf, int64_t roff, int64_t epoch, int64_t lane, bool resumed, std::string res_secret, std::string ticket, std::string ticket_scope, int64_t ticket_epoch, int64_t ticket_base_ns, int64_t c_key_slot, int64_t s_key_slot, int64_t c_sec_slot, int64_t s_sec_slot) {
  return TLSConnMeta{std::move(update_owed), std::move(cipher), std::move(alpn), std::move(peer_cert), std::move(rbuf), std::move(roff), std::move(epoch), std::move(lane), std::move(resumed), std::move(res_secret), std::move(ticket), std::move(ticket_scope), std::move(ticket_epoch), std::move(ticket_base_ns), std::move(c_key_slot), std::move(s_key_slot), std::move(c_sec_slot), std::move(s_sec_slot)};
}

/// Single-owner application traffic state: acquiring the socket epoch spends the previous state. It keeps
/// both traffic secrets for KeyUpdate and per-connection metadata. The field count is a stable
/// interface: lib/acr_http.aln, lib/acr_grpc*.aln and tests match all 11 positions to read fd.
/// The handshake reads through the same 4 KiB read-ahead buffer as acr-tls-read and carries any unread ciphertext
/// into the connection metadata (rbuf, roff). lib/acr_grpc_tls.aln splits a connection only through the one-shot
/// acr-tls-handoff and carries acr-tls-read-ahead into its reader.
struct TLSConnection {
  int64_t fd;
  bool client;
  std::string c_key;
  std::string c_iv;
  std::string s_key;
  std::string s_iv;
  Word64 c_seq;
  Word64 s_seq;
  std::string c_secret;
  std::string s_secret;
  TLSConnMeta meta;
};

[[nodiscard]] inline TLSConnection make_tlsconnection(int64_t fd, bool client, std::string c_key, std::string c_iv, std::string s_key, std::string s_iv, Word64 c_seq, Word64 s_seq, std::string c_secret, std::string s_secret, TLSConnMeta meta) {
  return TLSConnection{std::move(fd), std::move(client), std::move(c_key), std::move(c_iv), std::move(s_key), std::move(s_iv), std::move(c_seq), std::move(s_seq), std::move(c_secret), std::move(s_secret), std::move(meta)};
}

/// Server handshake profile: certificate chain, signing key and kind ('ed25519 or 'p256), ALPN protocols in
/// server preference order, client trust anchors (non-empty requests a client certificate), whether a
/// client certificate is mandatory, optional single permitted suite, enabled key exchange groups
/// (X25519MLKEM768 then X25519 by default), and optional session ticket key/lifetime.
/// The private constructor pre-encodes the Certificate (the only stored chain representation)
/// and ALPN messages. Callers cannot install or mutate individual cache entries.
struct TLSServerCfg {
  std::string cert_msg;
  std::string key;
  AlSym key_kind;
  std::vector<std::string> alpn;
  std::vector<X509certificate> client_roots;
  bool require_client;
  int64_t cipher_pref;
  std::vector<int64_t> groups;
  std::string ticket_key;
  int64_t ticket_lifetime;
  std::string cert_request_msg;
  std::vector<std::pair<std::string, std::string>> ee_cache;
};

[[nodiscard]] inline TLSServerCfg make_tlsservercfg(std::string cert_msg, std::string key, AlSym key_kind, std::vector<std::string> alpn, std::vector<X509certificate> client_roots, bool require_client, int64_t cipher_pref, std::vector<int64_t> groups, std::string ticket_key, int64_t ticket_lifetime, std::string cert_request_msg, std::vector<std::pair<std::string, std::string>> ee_cache) {
  return TLSServerCfg{std::move(cert_msg), std::move(key), std::move(key_kind), std::move(alpn), std::move(client_roots), std::move(require_client), std::move(cipher_pref), std::move(groups), std::move(ticket_key), std::move(ticket_lifetime), std::move(cert_request_msg), std::move(ee_cache)};
}

/// Reassembled handshake message with trailing handshake fragment, next sequence, and buffered socket read-ahead.
using TLSBufHs = std::tuple<std::string, std::string, Word64, std::string, int64_t>;

struct TLSConnMeta;
struct TLSConnection;
struct TLSServerCfg;
[[nodiscard]] std::string ed_sign_core(std::string seed, std::optional<std::string> pub, std::string msg);
[[nodiscard]] bool tls_aes_alpn_self_check();
[[nodiscard]] std::string sha256_empty();
[[nodiscard]] std::string tls_groups_sha256(std::vector<int64_t> gs);
[[nodiscard]] X509pathres x509_validate_path_loop(X509certificate cert, std::vector<X509certificate> intermediates, std::vector<X509certificate> roots, int64_t now, int64_t ca_below, int64_t depth, bool client_auth, int64_t budget);
[[nodiscard]] std::optional<TLSConnection> tls_client_process_hs(int64_t fd, std::unordered_map<AlSym, std::string> hk, std::string tr, Tlsclientcfg cfg, int64_t deadline, int64_t cipher, bool resumed, std::string peer, std::string ticket_alpn, std::string rbuf, int64_t roff);
[[nodiscard]] std::optional<TLSConnection> tls_client_send_finished(int64_t fd, std::unordered_map<AlSym, std::string> hk, Tlsclientcfg cfg, std::string tr, int64_t cipher, std::string alpn, std::string creq, std::string peer, bool resumed, std::string rbuf, int64_t roff);
[[nodiscard]] std::vector<int64_t> tls_server_groups_default();
[[nodiscard]] std::optional<TLSServerCfg> acr_tls_server_cfg_opts(std::string cert_der, std::string key, std::unordered_map<AlSym, std::string> opts);
[[nodiscard]] std::optional<TLSConnection> tls_server_hs(int64_t fd, TLSServerCfg cfg, int64_t deadline);
[[nodiscard]] std::optional<TLSConnection> tls_server_retry(int64_t fd, TLSServerCfg cfg, int64_t deadline, std::string ch1, Tlshello hello1, int64_t cipher, int64_t group, std::string rbuf, int64_t roff);
[[nodiscard]] std::optional<TLSConnection> tls_server_hello(int64_t fd, TLSServerCfg cfg, int64_t deadline, std::string hrr_pfx, std::string ch, Tlshello hello, int64_t cipher, bool ccs_sent, std::pair<int64_t, std::string> kx, std::string rbuf, int64_t roff);
[[nodiscard]] std::optional<TLSConnection> tls_server_encrypted_flight(int64_t fd, TLSServerCfg cfg, int64_t deadline, std::string tr, std::string shared, int64_t cipher, std::string alpn, std::optional<std::pair<int64_t, Tlsserverticket>> psk_sel, std::string sh_pfx, std::string rbuf, int64_t roff);
[[nodiscard]] std::optional<TLSConnection> tls_server_read_fin(int64_t fd, TLSServerCfg cfg, std::unordered_map<AlSym, std::string> hk, std::string tr, int64_t deadline, int64_t cipher, std::string alpn, std::string rbuf, int64_t roff);
[[nodiscard]] std::optional<TLSConnection> tls_server_client_cert(int64_t fd, TLSServerCfg cfg, std::unordered_map<AlSym, std::string> hk, std::string tr, int64_t deadline, TLSBufHs cm, int64_t cipher, std::string alpn);
[[nodiscard]] std::optional<TLSConnection> tls_server_client_fin(int64_t fd, TLSServerCfg cfg, std::unordered_map<AlSym, std::string> hk, std::string tr, std::string ftr, int64_t deadline, Word64 seq, std::string buf, bool allow_ccs, int64_t cipher, std::string alpn, std::string peer, bool resumed, std::string rbuf, int64_t roff);
[[nodiscard]] TLSConnection tls_update_seq(TLSConnection c, bool client_dir, Word64 seq);
[[nodiscard]] std::optional<std::string> tls_seal_tx(TLSConnection c, int64_t ct, std::string body);
[[nodiscard]] bool tls_limit_self_check();
[[nodiscard]] P tls_buf_record(int64_t fd, std::string buf, int64_t off, int64_t deadline);
[[nodiscard]] bool tls_post_hs_self_check();
[[nodiscard]] bool tls_wipe_conn_slots_bang(TLSConnection c);
template <typename A = AlVal>
[[nodiscard]] std::optional<A> tls_abort_conn_bang(TLSConnection c);
[[nodiscard]] TLSConnection acr_tls_scrub(TLSConnection conn);
[[nodiscard]] bool tls_scrubbed_p(TLSConnection c);
[[nodiscard]] std::string acr_tls_take_ticket(TLSConnection conn);
template <typename R = AlVal>
[[nodiscard]] bool acr_https_handle_conn(int64_t fd, std::string cert_der, std::string priv_seed, std::type_identity_t<std::function<std::unordered_map<AlSym, R>(std::unordered_map<AlSym, std::string>)>> handler);
[[nodiscard]] std::optional<std::string> acr_https_request_impl(std::string host, int64_t port, std::string method, std::string path, std::string body, std::string pin_pub, int64_t timeout_ms);
[[nodiscard]] std::optional<std::string> acr_https_request_connection(std::optional<TLSConnection> conn, std::string host, std::string method, std::string path, std::string body, int64_t deadline);
[[nodiscard]] std::optional<std::string> acr_https_request(std::string host, int64_t port, std::string method, std::string path, std::string body, int64_t timeout_ms);
[[nodiscard]] std::optional<std::string> acr_https_request_ca(std::string host, int64_t port, std::string sni, std::string method, std::string path, std::string body, std::string ca_pem_or_path, int64_t timeout_ms);

/// Match a host against SAN identities, falling back to CN only when SAN is absent.
[[nodiscard]] bool acr_tls_hostname_match(std::string host, std::vector<std::string> san_names, std::string common_name, bool san_present) {
  return al_truthy(x509_hostname_match(host, san_names, common_name, san_present));
}

/// Extract every CERTIFICATE block from a PEM bundle and Base64-decode its DER body.
[[nodiscard]] std::vector<std::string> acr_tls_parse_pem(std::string pem) {
  return pem_parse_certs(pem);
}

/// Load the conventional system CA bundle, preferring Debian-style then Red Hat-style paths.
// effects: (!fs-ro !try)
[[nodiscard]] std::string acr_tls_load_system_ca() {
  return pem_load_system_ca();
}

/// 32 fresh bytes straight from the OS CSPRNG (getrandom / arc4random_buf / BCryptGenRandom via the runtime PAL),
/// with no userspace pool to duplicate across fork; sys-random-bytes raises instead of returning short output.
// local
// effects: !fs-ro
[[nodiscard]] std::string random32() {
  const auto r = sys_random_bytes(int64_t{32});
  if (al_len(r) == int64_t{32}) {
    return r;
  } else {
    throw std::runtime_error(al_str("acr_tls: OS CSPRNG returned short output"));
  }
}

/// Independent handshake secrets expanded with HKDF from one seed (a fresh OS CSPRNG random32 unless eseed is a
/// 32-byte single-use acr_tls_vault seed): key share, hello random, and 64-byte ML-KEM seed only when hybrid is used.
// local
// effects: !fs-ro
[[nodiscard]] std::tuple<std::string, std::string, std::string> tls_rand_set(std::string eseed, bool need_kem) {
  const auto seed = al_if((al_len(eseed) == int64_t{32}), [&]() { return eseed; }, [&]() { return random32(); });
  return std::make_tuple(
    hkdf_expand_label_impl(seed, "alien key share", "", int64_t{32}),
    hkdf_expand_label_impl(seed, "alien hello random", "", int64_t{32}),
    (need_kem ? al_str(hkdf_expand_label_impl(seed, "alien mlkem seed", "", int64_t{64})) : al_str(""))
  );
}

/// Return the RFC 7748 raw value, possibly zero. TLS must reject zero before deriving keys.
[[nodiscard]] std::string x25519_scalarmult(std::string k, std::string u) {
  if ((!(al_len(k) == int64_t{32})) || (!(al_len(u) == int64_t{32}))) {
    throw std::runtime_error(al_str("X25519 requires 32-byte inputs"));
  } else {
    return x25519_raw(k, u);
  }
}

/// X25519 base-point multiplication (u = 9) through the birationally equivalent Ed25519 base point: the flat-limb
/// fixed-base comb gives [k]B and u = (1 + y) / (1 - y) = (Z + Y) / (Z - Y), byte-identical to the ladder on u = 9.
[[nodiscard]] std::string x25519_base(std::string k) {
  if (!(al_len(k) == int64_t{32})) {
    throw std::runtime_error(al_str("X25519 requires 32-byte inputs"));
  } else {
    return x25519_base_raw(k);
  }
}

/// Check the IETF key and nonce sizes and that the last block cannot wrap the 32-bit counter.
// local
[[nodiscard]] bool chacha20_inputs_ok(std::string key, int64_t ctr, std::string nonce, int64_t n) {
  return ((al_len(key) == int64_t{32}) &&
    (al_len(nonce) == int64_t{12}) &&
    (ctr >= int64_t{0}) &&
    (ctr <= int64_t{4294967295LL}) &&
    (n <= ((int64_t{4294967296LL} - ctr) * int64_t{64})));
}

/// Produce one 64-byte ChaCha20 block (`bytes-chacha20-block` SIMD fast path); reject invalid inputs before dispatch.
[[nodiscard]] std::string chacha20_block(std::string key, int64_t counter, std::string nonce) {
  if (chacha20_inputs_ok(key, counter, nonce, int64_t{64})) {
    return bytes_chacha20_block(key, counter, nonce);
  } else {
    throw std::runtime_error(al_str("Invalid ChaCha20 key, nonce or counter"));
  }
}

/// Encrypt/decrypt a stream without ever reusing block counter zero on overflow (`bytes-chacha20-xor` SIMD fast path).
[[nodiscard]] std::string chacha20_encrypt(std::string key, int64_t counter, std::string nonce, std::string plaintext) {
  if (chacha20_inputs_ok(key, counter, nonce, al_len(plaintext))) {
    return bytes_chacha20_xor(key, counter, nonce, plaintext);
  } else {
    throw std::runtime_error(al_str("Invalid ChaCha20 key, nonce or counter range"));
  }
}

/// Finish Poly1305 by fully carrying, selecting h or h-p without a branch, and adding s.
// local
[[nodiscard]] std::string poly1305_finish(std::string key, int64_t h0, int64_t h1, int64_t h2, int64_t h3, int64_t h4) {
  const auto mask = int64_t{67108863};
  const auto h2_2 = al_fx_add(h2, al_shr(h1, int64_t{26}));
  const auto h1_2 = (h1 & mask);
  const auto h3_2 = al_fx_add(h3, al_shr(h2_2, int64_t{26}));
  const auto h2_3 = (h2_2 & mask);
  const auto h4_2 = al_fx_add(h4, al_shr(h3_2, int64_t{26}));
  const auto h3_3 = (h3_2 & mask);
  const auto h0_2 = al_fx_add(h0, al_fx_mul(al_shr(h4_2, int64_t{26}), int64_t{5}));
  const auto h4_3 = (h4_2 & mask);
  const auto h1_3 = al_fx_add(h1_2, al_shr(h0_2, int64_t{26}));
  const auto h0_3 = (h0_2 & mask);
  const auto g0 = al_fx_add(h0_3, int64_t{5});
  const auto g1 = al_fx_add(h1_3, al_shr(g0, int64_t{26}));
  const auto g2 = al_fx_add(h2_3, al_shr(g1, int64_t{26}));
  const auto g3 = al_fx_add(h3_3, al_shr(g2, int64_t{26}));
  const auto g4 = al_fx_sub(al_fx_add(h4_3, al_shr(g3, int64_t{26})), int64_t{67108864});
  const auto keep = al_shr(g4, int64_t{26});
  const auto reduce = (keep ^ int64_t{-1});
  const auto h0_4 = ((h0_3 & keep) | ((g0 & mask) & reduce));
  const auto h1_4 = ((h1_3 & keep) | ((g1 & mask) & reduce));
  const auto h2_4 = ((h2_3 & keep) | ((g2 & mask) & reduce));
  const auto h3_4 = ((h3_3 & keep) | ((g3 & mask) & reduce));
  const auto h4_4 = ((h4_3 & keep) | (g4 & reduce));
  const auto f0 = al_fx_add(u32((h0_4 | al_shl(h1_4, int64_t{26}))), al_bytes_u32_at(key, int64_t{16}));
  const auto f1 = al_fx_add(al_fx_add(u32((al_shr(h1_4, int64_t{6}) | al_shl(h2_4, int64_t{20}))), al_bytes_u32_at(key, int64_t{20})), al_shr(f0, int64_t{32}));
  const auto f2 = al_fx_add(al_fx_add(u32((al_shr(h2_4, int64_t{12}) | al_shl(h3_4, int64_t{14}))), al_bytes_u32_at(key, int64_t{24})), al_shr(f1, int64_t{32}));
  const auto f3 = al_fx_add(al_fx_add(u32((al_shr(h3_4, int64_t{18}) | al_shl(h4_4, int64_t{8}))), al_bytes_u32_at(key, int64_t{28})), al_shr(f2, int64_t{32}));
  return al_cat(al_bytes_u32(f0), al_bytes_u32(f1), al_bytes_u32(f2), al_bytes_u32(f3));
}

/// Multiply and carry five 26-bit limbs; folding 2^130 to 5 bounds all sums below 2^58. Absorbs msg[i..n),
/// then each (bytes . end) segment, reading full blocks in place. A short final block gets the 0x01
/// terminator, or in padded mode (the RFC 8439 AEAD layout) zero fill as a full 16-byte block.
// local
[[nodiscard]] std::string poly1305_loop(std::string key, std::string msg, int64_t i, int64_t n, std::vector<std::pair<std::string, int64_t>> segs, bool padded, int64_t r0, int64_t r1, int64_t r2, int64_t r3, int64_t r4, int64_t h0, int64_t h1, int64_t h2, int64_t h3, int64_t h4) {
  const auto remaining = al_fx_sub(n, i);
  if (remaining > int64_t{0}) {
    const auto mask = int64_t{67108863};
    const auto full = al_or(padded, [&]() -> AlVal { return (remaining >= int64_t{16}); });
    const auto block = [&]() -> AlVal {
      if (remaining >= int64_t{16}) {
        return msg;
      } else if (padded) {
        return al_cat(al_sub(msg, i, n), zero_bytes(int64_t{16}));
      } else {
        return al_cat(al_sub(msg, i, n), al_bytes_u64(int64_t{1}), al_bytes_u64(int64_t{0}));
      }
    }();
    const auto off = ((remaining >= int64_t{16}) ? i : int64_t{0});
    const auto hibit = (al_truthy(full) ? int64_t{16777216} : int64_t{0});
    const auto h0_2 = al_fx_add(h0, (al_bytes_u32_at(block, off) & mask));
    const auto h1_2 = al_fx_add(h1, (al_shr(al_bytes_u32_at(block, al_fx_add(off, int64_t{3})), int64_t{2}) & mask));
    const auto h2_2 = al_fx_add(h2, (al_shr(al_bytes_u32_at(block, al_fx_add(off, int64_t{6})), int64_t{4}) & mask));
    const auto h3_2 = al_fx_add(h3, (al_shr(al_bytes_u32_at(block, al_fx_add(off, int64_t{9})), int64_t{6}) & mask));
    const auto h4_2 = al_fx_add(h4, al_fx_add(al_shr(al_bytes_u32_at(block, al_fx_add(off, int64_t{12})), int64_t{8}), hibit));
    const auto s1 = al_fx_mul(r1, int64_t{5});
    const auto s2 = al_fx_mul(r2, int64_t{5});
    const auto s3 = al_fx_mul(r3, int64_t{5});
    const auto s4 = al_fx_mul(r4, int64_t{5});
    const auto d0 = al_fx_add(al_fx_add(al_fx_mul(h0_2, r0), al_fx_mul(h1_2, s4)), al_fx_add(al_fx_mul(h2_2, s3), al_fx_add(al_fx_mul(h3_2, s2), al_fx_mul(h4_2, s1))));
    const auto d1 = al_fx_add(al_fx_add(al_fx_mul(h0_2, r1), al_fx_mul(h1_2, r0)), al_fx_add(al_fx_mul(h2_2, s4), al_fx_add(al_fx_mul(h3_2, s3), al_fx_mul(h4_2, s2))));
    const auto d2 = al_fx_add(al_fx_add(al_fx_mul(h0_2, r2), al_fx_mul(h1_2, r1)), al_fx_add(al_fx_mul(h2_2, r0), al_fx_add(al_fx_mul(h3_2, s4), al_fx_mul(h4_2, s3))));
    const auto d3 = al_fx_add(al_fx_add(al_fx_mul(h0_2, r3), al_fx_mul(h1_2, r2)), al_fx_add(al_fx_mul(h2_2, r1), al_fx_add(al_fx_mul(h3_2, r0), al_fx_mul(h4_2, s4))));
    const auto d4 = al_fx_add(al_fx_add(al_fx_mul(h0_2, r4), al_fx_mul(h1_2, r3)), al_fx_add(al_fx_mul(h2_2, r2), al_fx_add(al_fx_mul(h3_2, r1), al_fx_mul(h4_2, r0))));
    const auto d1_2 = al_fx_add(d1, al_shr(d0, int64_t{26}));
    const auto d2_2 = al_fx_add(d2, al_shr(d1_2, int64_t{26}));
    const auto d3_2 = al_fx_add(d3, al_shr(d2_2, int64_t{26}));
    const auto d4_2 = al_fx_add(d4, al_shr(d3_2, int64_t{26}));
    const auto a0 = al_fx_add((d0 & mask), al_fx_mul(al_shr(d4_2, int64_t{26}), int64_t{5}));
    return poly1305_loop(
      key,
      msg,
      al_fx_add(i, int64_t{16}),
      n,
      segs,
      padded,
      r0,
      r1,
      r2,
      r3,
      r4,
      (a0 & mask),
      al_fx_add((d1_2 & mask), al_shr(a0, int64_t{26})),
      (d2_2 & mask),
      (d3_2 & mask),
      (d4_2 & mask)
    );
  } else if (al_list_empty(segs)) {
    return poly1305_finish(key, h0, h1, h2, h3, h4);
  } else {
    const auto seg = al_head(segs);
    return poly1305_loop(
      key,
      al_head(seg),
      int64_t{0},
      al_tail(seg),
      al_tail(segs),
      padded,
      r0,
      r1,
      r2,
      r3,
      r4,
      h0,
      h1,
      h2,
      h3,
      h4
    );
  }
}

/// Clamp r from a 32-byte one-time key and authenticate msg[0..n) followed by segs.
// local
[[nodiscard]] std::string poly1305_run(std::string key, std::string msg, int64_t n, std::vector<std::pair<std::string, int64_t>> segs, bool padded) {
  return poly1305_loop(
    key,
    msg,
    int64_t{0},
    n,
    segs,
    padded,
    (al_bytes_u32_at(key, int64_t{0}) & int64_t{67108863}),
    (al_shr(al_bytes_u32_at(key, int64_t{3}), int64_t{2}) & int64_t{67108611}),
    (al_shr(al_bytes_u32_at(key, int64_t{6}), int64_t{4}) & int64_t{67092735}),
    (al_shr(al_bytes_u32_at(key, int64_t{9}), int64_t{6}) & int64_t{66076671}),
    (al_shr(al_bytes_u32_at(key, int64_t{12}), int64_t{8}) & int64_t{1048575}),
    int64_t{0},
    int64_t{0},
    int64_t{0},
    int64_t{0},
    int64_t{0}
  );
}

/// Clamp r as five limbs and authenticate msg with a 32-byte one-time key.
[[nodiscard]] std::string poly1305_mac(std::string key, std::string msg) {
  if (!(al_len(key) == int64_t{32})) {
    throw std::runtime_error(al_str("Poly1305 requires a 32-byte key"));
  } else {
    return poly1305_run(key, msg, al_len(msg), {}, false);
  }
}

/// AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag (HW AVX2 + native Poly1305).
[[nodiscard]] std::string aead_encrypt(std::string key, std::string nonce, std::string aad, std::string plaintext) {
  if (!(chacha20_inputs_ok(key, int64_t{1}, nonce, al_len(plaintext)))) {
    throw std::runtime_error(al_str("ChaCha20-Poly1305 requires a 32-byte key and a 12-byte nonce"));
  } else {
    return bytes_chacha20_poly1305_seal(key, nonce, aad, plaintext);
  }
}

/// AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on malformed input or tag mismatch.
[[nodiscard]] std::optional<std::string> aead_decrypt(std::string key, std::string nonce, std::string aad, std::string ciphertext_tag) {
  const auto total = al_len(ciphertext_tag);
  if ((total < int64_t{16}) ||
    (!(chacha20_inputs_ok(key, int64_t{1}, nonce, al_fx_sub(total, int64_t{16}))))) {
    return std::nullopt;
  } else {
    return bytes_chacha20_poly1305_open(key, nonce, aad, ciphertext_tag);
  }
}

/// Inputs inside SP 800-38D limits: 16-byte key, 12-byte nonce, plaintext under 2^32-2 blocks.
// local
[[nodiscard]] bool aes_gcm_inputs_ok(std::string key, std::string nonce, int64_t n) {
  return ((al_len(key) == int64_t{16}) &&
    (al_len(nonce) == int64_t{12}) &&
    (n >= int64_t{0}) &&
    (n <= int64_t{68719476704LL}));
}

/// FIPS 197 AES-128 single-block encrypt (16-byte key, 16-byte block -> 16-byte output; QUIC header protection).
[[nodiscard]] std::string aes128_ecb_block(std::string key, std::string block) {
  if ((!(al_len(key) == int64_t{16})) || (!(al_len(block) == int64_t{16}))) {
    throw std::runtime_error(al_str("AES-128-ECB requires 16-byte key and block"));
  } else {
    return bytes_aes128_ecb_block(key, block);
  }
}

/// AES-128-GCM encrypt: returns ciphertext || 16-byte tag (HW AES-NI + PCLMULQDQ when available).
[[nodiscard]] std::string aes128_gcm_encrypt(std::string key, std::string nonce, std::string aad, std::string plaintext) {
  if (!(aes_gcm_inputs_ok(key, nonce, al_len(plaintext)))) {
    throw std::runtime_error(al_str("AES-128-GCM requires a 16-byte key and a 12-byte nonce"));
  } else {
    return bytes_aes128_gcm_seal(key, nonce, aad, plaintext);
  }
}

/// AES-128-GCM decrypt: returns plaintext, or nil on malformed input or tag mismatch.
[[nodiscard]] std::optional<std::string> aes128_gcm_decrypt(std::string key, std::string nonce, std::string aad, std::string ciphertext_tag) {
  const auto total = al_len(ciphertext_tag);
  if ((total < int64_t{16}) || (!(aes_gcm_inputs_ok(key, nonce, al_fx_sub(total, int64_t{16}))))) {
    return std::nullopt;
  } else {
    return bytes_aes128_gcm_open(key, nonce, aad, ciphertext_tag);
  }
}

/// Pre-expanded SecretSlot AES-128-GCM seal returning `ct || tag(16)` with zero GC key copy.
[[nodiscard]] std::string aes128_gcm_slot_seal(int64_t key_slot, std::string nonce, std::string aad, std::string plaintext) {
  return secret_slot_aead_seal(int64_t{1}, key_slot, nonce, aad, plaintext);
}

/// Pre-expanded SecretSlot AES-128-GCM open returning plaintext or nil on auth failure.
[[nodiscard]] std::optional<std::string> aes128_gcm_slot_open(int64_t key_slot, std::string nonce, std::string aad, std::string ct_tag) {
  return secret_slot_aead_open(int64_t{1}, key_slot, nonce, aad, ct_tag);
}

/// Pre-expanded SecretSlot AES-256-GCM seal returning `ct || tag(16)` with zero GC key copy.
[[nodiscard]] std::string aes256_gcm_slot_seal(int64_t key_slot, std::string nonce, std::string aad, std::string plaintext) {
  return secret_slot_aead_seal(int64_t{2}, key_slot, nonce, aad, plaintext);
}

/// Pre-expanded SecretSlot AES-256-GCM open returning plaintext or nil on auth failure.
[[nodiscard]] std::optional<std::string> aes256_gcm_slot_open(int64_t key_slot, std::string nonce, std::string aad, std::string ct_tag) {
  return secret_slot_aead_open(int64_t{2}, key_slot, nonce, aad, ct_tag);
}

/// Record protection by negotiated suite: 16-byte keys are AES-128-GCM, 32-byte keys ChaCha20-Poly1305 and
/// 33-byte (suite-tagged) keys AES-256-GCM.
// local
[[nodiscard]] std::string tls_aead_encrypt(std::string key, std::string nonce, std::string aad, std::string plaintext) {
  return tls_record_seal(key, nonce, aad, plaintext);
}

/// Record deprotection by key length, mirroring tls-aead-encrypt; nil on any authentication failure.
// local
[[nodiscard]] std::optional<std::string> tls_aead_decrypt(std::string key, std::string nonce, std::string aad, std::string ct) {
  return tls_record_open(key, nonce, aad, ct);
}

/// HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm).
[[nodiscard]] std::string hkdf_extract(std::string salt, std::string ikm) {
  return hkdf_extract_impl(salt, ikm);
}

/// Expand up to 255 SHA-256 blocks as required by RFC 5869.
[[nodiscard]] std::string hkdf_expand(std::string prk, std::string info, int64_t length) {
  return hkdf_expand_impl(prk, info, length);
}

/// Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding.
[[nodiscard]] std::string hkdf_expand_label(std::string secret, std::string label, std::string context, int64_t length) {
  return hkdf_expand_label_impl(secret, label, context, length);
}

/// Derive-Secret for TLS 1.3 key schedule.
[[nodiscard]] std::string derive_secret(std::string secret, std::string label, std::string messages) {
  return derive_secret_impl(secret, label, messages);
}

/// Compute the raw, 64-byte SHA-512 digest.
[[nodiscard]] std::string sha512(std::string msg) {
  return sha512_impl(msg);
}

/// The fixed-base comb and flat-limb Straus verifier must agree, including [L]B = identity and non-zero k.
// local
[[nodiscard]] bool ed_window_self_check() {
  const auto k = al_cat(al_bytes_u64(int64_t{-1}), al_bytes_u64(int64_t{81985529216486895LL}), zero_bytes(int64_t{15}), al_bytes_byte(int64_t{15}));
  const auto lb = decimal_to_le32("7237005577332262213973186563042994240857116359379907606001950938285454250989");
  const auto id_enc = al_cat(al_bytes_byte(int64_t{1}), zero_bytes(int64_t{31}));
  const auto one = al_cat(al_bytes_byte(int64_t{1}), zero_bytes(int64_t{31}));
  const auto b_enc = ed_base_encode5(one);
  const auto kb_enc = ed_base_encode5(k);
  const auto b_pt = ed_decode_valid5(b_enc);
  const auto kb_pt = ed_decode_valid5(kb_enc);
  return ((!al_is_null(b_pt)) &&
    (!al_is_null(kb_pt)) &&
    al_equal(ed_base_encode5(lb), id_enc) &&
    al_truthy(ed_verify_flat5(kb_pt, b_pt, k, zero_bytes(int64_t{32}))) &&
    al_truthy(ed_verify_flat5(
      b_pt,
      kb_pt,
      al_cat(al_bytes_byte(int64_t{1}), zero_bytes(int64_t{31})),
      zero_bytes(int64_t{32})
    )));
}

/// ed-point-status5 accepts only the canonical y < p: y = 3 decodes to a (mixed-order) curve point while its alias
/// y = p + 3 is rejected. No signature can expose a decoder that reduces y mod p (every point with y < 19 is torsion
/// or has no known discrete log), so this white-box check is what keeps the canonical-y rule mutation-tested.
// local
[[nodiscard]] bool ed_decode_self_check() {
  return ((!(al_eq(ed_point_status5(al_cat(al_bytes_byte(int64_t{3}), zero_bytes(int64_t{31}))), al_sym("invalid")))) &&
    al_eq(ed_point_status5(decimal_to_le32("57896044618658097711785492504343953926634992332820282019728792003956564819952")), al_sym("invalid")));
}

/// Compute Ed25519 public key from seed with the constant-time flat-limb base-point multiplication.
// local
[[nodiscard]] std::string ed25519_pubkey(std::string seed) {
  const auto expanded = ed_expand_secret(seed);
  const auto a = al_head(expanded);
  return ed_base_encode5(a);
}

/// Sign a message with Ed25519 (returns 64-byte signature) from a 32-byte seed.
[[nodiscard]] std::string ed25519_sign(std::string seed, std::string msg) {
  if (!(al_len(seed) == int64_t{32})) {
    throw std::runtime_error(al_str("Ed25519 requires a 32-byte seed"));
  } else {
    return ed_sign_core(seed, std::nullopt, msg);
  }
}

/// Ed25519 signature with the public key derived from seed here (pub nil) or once per server configuration
/// (pub given), which saves one of the two secret scalar multiplications per signature. Both use the flat-limb
/// masked radix-16 comb, so no table read depends on a key bit; S = r + k*a mod L uses the
/// constant-time fixed-limb crypto_scalar25519 arithmetic (no BigInt, no secret branches).
// local
[[nodiscard]] std::string ed_sign_core(std::string seed, std::optional<std::string> pub, std::string msg) {
  const auto expanded = ed_expand_secret(seed);
  const auto a = al_head(expanded);
  const auto prefix = al_tail(expanded);
  const auto pub_2 = al_if(al_is_null(pub), [&]() { return ed_base_encode5(a); }, [&]() { return pub; });
  const auto r_hash = sha512(al_cat(prefix, msg));
  const auto r_sc = ed_hash_to_scalar(r_hash);
  const auto r_enc = ed_base_encode5(r_sc);
  const auto k_hash = sha512(al_cat(r_enc, pub_2, msg));
  const auto k = ed_hash_to_scalar(k_hash);
  const auto sv = ed_scalar_muladd_ct(r_sc, k, a);
  return al_cat(r_enc, sv);
}

/// Verify the exact (uncofactored) RFC 8032 equation using canonical inputs and rejecting torsion-only points.
[[nodiscard]] bool ed25519_verify(std::string pub, std::string msg, std::string sig) {
  if ((!(al_len(pub) == int64_t{32})) || (!(al_len(sig) == int64_t{64}))) {
    return false;
  } else {
    const auto sv = al_sub(sig, int64_t{32}, int64_t{64});
    if (!al_truthy(ed_scalar_lt_l_ct(sv))) {
      return false;
    } else {
      const auto r_bytes = al_sub(sig, int64_t{0}, int64_t{32});
      const auto r = ed_decode_valid5(r_bytes);
      const auto a = ed_decode_valid5(pub);
      if (al_is_null(r) || al_is_null(a)) {
        return false;
      } else {
        const auto k = ed_hash_to_scalar(sha512(al_cat(r_bytes, pub, msg)));
        return al_truthy(ed_verify_flat5(r, a, sv, k));
      }
    }
  }
}

/// Verify ASN.1 DER ECDSA-P256-SHA256 with strict point, scalar and integer validation (n is the group order).
[[nodiscard]] bool ecdsa_p256_verify(std::string public_key, std::string msg, std::string signature) {
  return al_truthy(ecdsa_p256_verify_impl(public_key, msg, signature));
}

/// Derive the uncompressed SEC1 public point d*G for a 32-byte P-256 private key, or nil if d is out of range.
[[nodiscard]] std::optional<std::string> ecdsa_p256_public_key(std::string private_key) {
  return ecdsa_p256_public_key_impl(private_key);
}

/// Deterministic ECDSA-P256-SHA256 (RFC 6979) returning a DER signature, or nil for a private key
/// outside 1 <= d < n. The hash is reduced mod n (bits2octets) before seeding HMAC-DRBG.
[[nodiscard]] std::optional<std::string> ecdsa_p256_sign(std::string private_key, std::string msg) {
  return ecdsa_p256_sign_impl(private_key, msg);
}

/// Parse an unencrypted PEM private key: SEC 1 "EC PRIVATE KEY" (P-256) or PKCS #8 "PRIVATE KEY"
/// (P-256 or Ed25519). Returns (cons 'p256 d) or (cons 'ed25519 seed), or nil for anything else.
[[nodiscard]] std::optional<std::pair<AlSym, std::string>> acr_tls_parse_ec_key(std::string pem) {
  return pem_parse_ec_key(pem);
}

/// Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt.
[[nodiscard]] bool rsa_pss_sha256_verify(std::string modulus, int64_t exponent, std::string msg, std::string signature) {
  return al_truthy(rsa_pss_sha256_verify_impl(modulus, exponent, msg, signature));
}

/// Verify the exact SHA-256 DigestInfo tail of an EMSA-PKCS1-v1_5 block.
[[nodiscard]] bool rsa_pkcs1_sha256_verify(std::string modulus, int64_t exponent, std::string msg, std::string signature) {
  return al_truthy(rsa_pkcs1_sha256_verify_impl(modulus, exponent, msg, signature));
}

/// Build self-signed Ed25519 X.509v3 cert. Returns (cons cert-der priv-seed).
// effects: !fs-ro
[[nodiscard]] std::pair<std::string, std::string> acr_tls_self_signed_cert() {
  const auto seed = random32();
  const auto pub = ed25519_pubkey(seed);
  const auto version = der_wrap(int64_t{160}, der_wrap(int64_t{2}, al_bytes_byte(int64_t{2})));
  const auto serial = der_wrap(int64_t{2}, al_bytes_byte(int64_t{1}));
  const auto sig_alg = der_seq(ed25519_oid());
  const auto cn_oid = al_cat(al_bytes_byte(int64_t{85}), al_bytes_byte(int64_t{4}), al_bytes_byte(int64_t{3}));
  const auto issuer = der_seq(
    der_wrap(
      int64_t{49},
      der_seq(al_cat(der_wrap(int64_t{6}, cn_oid), der_wrap(int64_t{12}, "alien")))
    )
  );
  const auto validity = der_seq(al_cat(der_wrap(int64_t{23}, "240101000000Z"), der_wrap(int64_t{23}, "340101000000Z")));
  const auto spki = der_seq(al_cat(der_seq(ed25519_oid()), der_bitstring(pub)));
  const auto tbs = der_seq(al_cat(version, serial, sig_alg, issuer, validity, issuer, spki));
  const auto sig = ed25519_sign(seed, tbs);
  const auto cert = der_seq(al_cat(tbs, sig_alg, der_bitstring(sig)));
  return std::pair<std::string, std::string>{cert, seed};
}

/// Seal one bounded TLSInnerPlaintext using a non-moving SecretSlot (zero GC-heap key copy).
// local
[[nodiscard]] std::optional<std::string> tls_seal_slot(int64_t cipher, int64_t slot, std::string iv, Word64 seq, int64_t ct, std::string body) {
  if ((!al_truthy(tls_seq_ok(seq))) || (al_len(body) > int64_t{16384})) {
    return std::nullopt;
  } else {
    const auto inner = al_cat(body, al_bytes_byte(ct));
    const auto aad = tls_header(int64_t{23}, al_fx_add(al_len(inner), int64_t{16}));
    return al_cat(aad, tls_slot_seal(cipher, slot, tls_nonce(iv, seq), aad, inner));
  }
}

/// Authenticate and decode one encrypted record using a non-moving SecretSlot (zero GC-heap key copy).
// local
[[nodiscard]] std::optional<std::pair<int64_t, std::string>> tls_decrypt_record_slot(Tlsrecord rec, int64_t cipher, int64_t slot, std::string iv, Word64 seq) {
  if ((!(al_at_c<0>(rec) == int64_t{23})) || (!al_truthy(tls_seq_ok(seq)))) {
    return std::nullopt;
  } else {
    const auto inner = tls_slot_open(cipher, slot, tls_nonce(iv, seq), al_at_c<1>(rec), al_at_c<2>(rec));
    if (al_is_null(inner) || (al_len(inner) > int64_t{16624})) {
      return std::nullopt;
    } else {
      return tls_strip_inner(inner, al_fx_sub(al_len(inner), int64_t{1}));
    }
  }
}

/// Seal one bounded TLSInnerPlaintext under (key, iv XOR seq), authenticating the exact outer header; nil once seq
/// is exhausted or body exceeds 16 KiB. Sealing is pure: the owner of seq writes the record at most once.
// local
[[nodiscard]] std::optional<std::string> tls_seal(std::string key, std::string iv, Word64 seq, int64_t ct, std::string body) {
  if ((!al_truthy(tls_seq_ok(seq))) || (al_len(body) > int64_t{16384})) {
    return std::nullopt;
  } else {
    const auto inner = al_cat(body, al_bytes_byte(ct));
    const auto aad = tls_header(int64_t{23}, al_fx_add(al_len(inner), int64_t{16}));
    return al_cat(aad, tls_aead_encrypt(key, tls_nonce(iv, seq), aad, inner));
  }
}

/// Seal and write one handshake-epoch record.
// local
// effects: !io
[[nodiscard]] std::optional<int64_t> tls_write_enc(int64_t fd, std::string key, std::string iv, Word64 seq, int64_t ct, std::string body) {
  const auto rec = tls_seal(key, iv, seq, ct, body);
  if (al_is_null(rec)) {
    return std::nullopt;
  } else {
    return acr_tcp_write(fd, rec, int64_t{10000});
  }
}

/// Authenticate and decode one encrypted record, including its exact wire header.
/// Accepts RFC 8446 §5.2/§5.4 padded TLSInnerPlaintext up to 16624 bytes (16640 - 16-byte tag);
/// tls-strip-inner enforces that unpadded content length is at most 16384 bytes.
// local
[[nodiscard]] std::optional<std::pair<int64_t, std::string>> tls_decrypt_record(Tlsrecord rec, std::string key, std::string iv, Word64 seq) {
  if ((!(al_at_c<0>(rec) == int64_t{23})) || (!al_truthy(tls_seq_ok(seq)))) {
    return std::nullopt;
  } else {
    const auto inner = tls_aead_decrypt(key, tls_nonce(iv, seq), al_at_c<1>(rec), al_at_c<2>(rec));
    if (al_is_null(inner) || (al_len(inner) > int64_t{16624})) {
      return std::nullopt;
    } else {
      return tls_strip_inner(inner, al_fx_sub(al_len(inner), int64_t{1}));
    }
  }
}

/// Read one handshake fragment through the 4 KiB read-ahead buffer under the current traffic keys (empty key means
/// plaintext). When allow-ccs is true, consumes at most one RFC 8446 middlebox compatibility CCS record.
// local
// effects: !io
[[nodiscard]] P tls_read_hs_fragment(int64_t fd, int64_t deadline, std::string key, std::string iv, Word64 seq, bool allow_ccs, std::string rbuf, int64_t roff) {
  const P result = [&]() -> P {
    const auto rr = tls_buf_record(fd, rbuf, roff, deadline);
    if (al_is_null(rr)) {
      return nullptr;
    } else {
      const auto rec = al_at_c<0>(rr);
      const auto nb = al_at_c<1>(rr);
      const auto no = al_at_c<2>(rr);
      if (allow_ccs && al_truthy(tls_dummy_ccs(rec))) {
        return tls_read_hs_fragment(fd, deadline, key, iv, seq, false, nb, no);
      } else if (al_equal(key, "")) {
        if (al_at_c<0>(rec) == int64_t{22}) {
          return std::vector<AlVal>{seq, al_at_c<2>(rec), nb, no};
        } else {
          return {};
        }
      } else {
        const auto dec = tls_decrypt_record(rec, key, iv, seq);
        if ((!al_is_null(dec)) && (al_head(dec) == int64_t{22})) {
          return std::vector<AlVal>{tls_seq_next(seq), al_tail(dec), nb, no};
        } else {
          return {};
        }
      }
    }
  }();
  al_assert(al_truthy(tuple(word64, str, str, i64)), "ensures");
  return result;
}

/// Gather a known-length handshake body, copying all fragments only once at completion (no interleaved CCS).
// local
// effects: !io
[[nodiscard]] std::optional<TLSBufHs> tls_gather_hs(int64_t fd, int64_t deadline, std::string key, std::string iv, Word64 seq, int64_t want, std::vector<std::string> acc, std::string rbuf, int64_t roff) {
  const auto part = tls_read_hs_fragment(fd, deadline, key, iv, seq, false, rbuf, roff);
  if (al_is_null(part)) {
    return std::nullopt;
  } else {
    const auto seq_2 = al_at_c<0>(part);
    const auto body = al_at_c<1>(part);
    const auto nb = al_at_c<2>(part);
    const auto no = al_at_c<3>(part);
    const auto n = al_len(body);
    if (n < want) {
      return tls_gather_hs(
        fd,
        deadline,
        key,
        iv,
        seq_2,
        al_fx_sub(want, n),
        al_cons(body, acc),
        nb,
        no
      );
    } else {
      return std::vector<AlVal>{
        al_bytes_concat(al_reverse(al_cons(al_sub(body, int64_t{0}, want), acc))),
        al_sub(body, want, n),
        seq_2,
        nb,
        no,
      };
    }
  }
}

/// Reassemble one expected message across record boundaries before deadline (256 KiB cap; optional leading CCS).
// local
// effects: !io
[[nodiscard]] std::optional<TLSBufHs> tls_read_hs(int64_t fd, int64_t deadline, std::string key, std::string iv, Word64 seq, std::string buf, int64_t expected_type, bool allow_ccs, std::string rbuf, int64_t roff) {
  const auto n = al_len(buf);
  if ((n > int64_t{0}) && (!(al_truthy(tls_hs_type_ok(al_at_c<0>(buf), expected_type))))) {
    return std::nullopt;
  } else if (n < int64_t{4}) {
    const auto part = tls_read_hs_fragment(
      fd,
      deadline,
      key,
      iv,
      seq,
      (allow_ccs && (n == int64_t{0})),
      rbuf,
      roff
    );
    if (al_is_null(part)) {
      return std::nullopt;
    } else {
      return tls_read_hs(
        fd,
        deadline,
        key,
        iv,
        al_at_c<0>(part),
        al_cat(buf, al_at_c<1>(part)),
        expected_type,
        false,
        al_at_c<2>(part),
        al_at_c<3>(part)
      );
    }
  } else {
    const auto end = al_fx_add(int64_t{4}, u24_be_at(buf, int64_t{1}));
    if (end > int64_t{262144}) {
      return std::nullopt;
    } else if (n >= end) {
      return std::vector<AlVal>{al_sub(buf, int64_t{0}, end), al_sub(buf, end, n), seq, rbuf, roff};
    } else {
      return tls_gather_hs(
        fd,
        deadline,
        key,
        iv,
        seq,
        al_fx_sub(end, n),
        std::vector<std::string>{buf},
        rbuf,
        roff
      );
    }
  }
}

/// Send a handshake message in one or more encrypted TLS records, returning the next sequence.
// local
// effects: !io
[[nodiscard]] std::optional<Word64> tls_write_hs(int64_t fd, std::string key, std::string iv, Word64 seq, std::string msg, int64_t off) {
  if (off == al_len(msg)) {
    return seq;
  } else {
    const auto end = tls_chunk_end(msg, off);
    if (al_is_null(tls_write_enc(fd, key, iv, seq, int64_t{22}, al_sub(msg, off, end)))) {
      return std::nullopt;
    } else {
      return tls_write_hs(fd, key, iv, tls_seq_next(seq), msg, end);
    }
  }
}

/// Seal a handshake suffix into 16 KiB records, newest first, advancing the sequence once per record.
/// Start before transcript end so nil means sealing failed, never an empty flight.
// local
[[nodiscard]] std::vector<std::string> tls_seal_hs_chunks(std::string key, std::string iv, Word64 seq, std::string tr, int64_t off, std::vector<std::string> acc) {
  const auto end = tls_chunk_end(tr, off);
  const auto rec = tls_seal(key, iv, seq, int64_t{22}, al_sub(tr, off, end));
  if (al_is_null(rec)) {
    return {};
  } else if (end == al_len(tr)) {
    return al_cons(rec, acc);
  } else {
    return tls_seal_hs_chunks(key, iv, tls_seq_next(seq), tr, end, al_cons(rec, acc));
  }
}

/// RFC 8446 §5.1 allows consecutive handshake messages under the same key to share a record.
/// Seal only the suffix after ServerHello, ending at Finished (the key change remains on a record boundary).
/// Nil means an empty flight or failed sealing; callers must abort rather than writing a partial flight.
// local
[[nodiscard]] std::optional<std::string> tls_seal_server_flight(std::unordered_map<AlSym, std::string> hk, std::string tr, int64_t start) {
  if (start >= al_len(tr)) {
    return std::nullopt;
  } else {
    const auto rev = tls_seal_hs_chunks(
      al_narrow<std::string>(al_get(hk, al_sym("s-key"))),
      al_narrow<std::string>(al_get(hk, al_sym("s-iv"))),
      tls_seq_zero(),
      tr,
      start,
      {}
    );
    if (al_list_empty(rev)) {
      return std::nullopt;
    } else if (al_list_empty(al_tail(rev))) {
      return al_head(rev);
    } else {
      return al_bytes_concat(al_reverse(rev));
    }
  }
}

/// Send preframed handshake bytes within the remaining deadline (10 s if none is set).
/// A short write must abort; resending an already transmitted prefix corrupts the stream.
// local
// effects: !io
[[nodiscard]] bool tls_write_server_flight(int64_t fd, int64_t deadline, std::string wire) {
  const auto left = tls_ms_left(deadline);
  return ((!(left == int64_t{0})) &&
    al_equal(acr_tcp_write_opt(
      fd,
      wire,
      al_if((left < int64_t{0}), [&]() { return int64_t{10000}; }, [&]() { return left; })
    ), al_len(wire)));
}

/// Build a checked ServerHello or HelloRetryRequest record with the optional compatibility CCS.
// local
[[nodiscard]] std::optional<std::string> tls_frame_server_plain(std::string hello, bool send_ccs) {
  const auto sh = tls_plain_record(int64_t{22}, hello);
  if (al_is_null(sh)) {
    return std::nullopt;
  } else if (send_ccs) {
    return al_cat(sh, tls_header(int64_t{20}, int64_t{1}), al_bytes_byte(int64_t{1}));
  } else {
    return sh;
  }
}

/// Send a checked ServerHello or HelloRetryRequest with the optional compatibility CCS in one write.
// local
// effects: !io
[[nodiscard]] bool tls_write_server_plain(int64_t fd, int64_t deadline, std::string hello, bool send_ccs) {
  const auto wire = tls_frame_server_plain(hello, send_ccs);
  return ((!al_is_null(wire)) && tls_write_server_flight(fd, deadline, (*wire)));
}

/// Derive the TLS shared secret only from a nonzero X25519 result, checked over all 32 bytes.
// local
[[nodiscard]] std::optional<std::string> tls_shared_secret(std::string priv, std::string peer) {
  const auto shared = x25519_scalarmult(priv, peer);
  if (al_truthy(bytes_ct_eq(shared, zero_key()))) {
    return std::nullopt;
  } else {
    return shared;
  }
}

/// Check coalescing across a record boundary: exclude the prefix and use consecutive nonces.
// local
[[nodiscard]] bool tls_server_flight_self_check() {
  const auto key = zero_key();
  const auto iv = zero_bytes(int64_t{12});
  const auto hk = AlMap{{al_sym("s-key"), key}, {al_sym("s-iv"), iv}};
  const auto first = zero_bytes(int64_t{16384});
  const auto tr = al_cat("prefix", first, "end");
  const auto wire = tls_seal_server_flight(hk, tr, int64_t{6});
  const auto split = int64_t{16406};
  const auto seq = tls_seq_zero();
  return (al_is_null(tls_plain_record(int64_t{22}, "")) &&
    al_is_null(tls_plain_record(int64_t{22}, al_cat(first, "x"))) &&
    al_equal(tls_plain_record(int64_t{22}, first), al_cat(tls_header(int64_t{22}, int64_t{16384}), first)) &&
    al_is_null(tls_seal_server_flight(hk, tr, al_len(tr))) &&
    (!al_is_null(wire)) &&
    (al_len(wire) == al_fx_add(split, int64_t{25})) &&
    al_equal(tls_decrypt_record(
      std::vector<AlVal>{
        int64_t{23},
        al_sub(wire, int64_t{0}, int64_t{5}),
        al_sub(wire, int64_t{5}, split),
      },
      key,
      iv,
      seq
    ), al_cons(int64_t{22}, first)) &&
    al_equal(tls_decrypt_record(
      std::vector<AlVal>{
        int64_t{23},
        al_sub(wire, split, al_fx_add(split, int64_t{5})),
        al_sub(wire, al_fx_add(split, int64_t{5}), al_len(wire)),
      },
      key,
      iv,
      tls_seq_next(seq)
    ), al_cons(int64_t{22}, "end")));
}

/// Check profile invariants without sockets, random inputs, or unreproducible sequence counts.
/// Also covers the HelloRetryRequest random, maximal padded records, the masked Ed25519 window,
/// post-handshake reassembly, the HTTP reader and validators, CertificateEntry extensions, strict
/// X.509 extension DER, identity matching and the certificate validity window.
[[nodiscard]] bool acr_tls_self_check() {
  const auto last = make_word64(int64_t{4294967295LL}, int64_t{4294967294LL});
  const auto spent = tls_seq_next(last);
  const auto carry = tls_seq_next(make_word64(int64_t{0}, int64_t{4294967295LL}));
  const auto pad = al_cat(al_bytes_byte(int64_t{0}), "abc", al_bytes_byte(int64_t{23}), zero_bytes(int64_t{5}));
  const auto inner = tls_strip_inner(pad, al_fx_sub(al_len(pad), int64_t{1}));
  const auto full = tls_strip_inner(
    al_cat(zero_bytes(int64_t{16384}), al_bytes_byte(int64_t{23}), zero_bytes(int64_t{239})),
    int64_t{16623}
  );
  const auto priv = al_cat("abcd", zero_bytes(int64_t{28}));
  return (al_truthy(tls_record_header_ok(tls_header(int64_t{22}, int64_t{16384}))) &&
    (!(al_truthy(tls_record_header_ok(tls_header(int64_t{22}, int64_t{16385}))))) &&
    al_truthy(tls_record_header_ok(tls_header(int64_t{23}, int64_t{16640}))) &&
    (!(al_truthy(tls_record_header_ok(tls_header(int64_t{23}, int64_t{16641}))))) &&
    (!(al_truthy(tls_record_header_ok(tls_header(int64_t{23}, int64_t{16}))))) &&
    al_truthy(tls_seq_ok(last)) &&
    (!al_truthy(tls_seq_ok(spent))) &&
    al_equal(word64_be(carry), al_cat(bytes_u32_be(int64_t{1}), bytes_u32_be(int64_t{0}))) &&
    (!al_is_null(inner)) &&
    (al_head(inner) == int64_t{23}) &&
    al_equal(al_tail(inner), al_cat(al_bytes_byte(int64_t{0}), "abc")) &&
    al_is_null(tls_strip_inner(zero_bytes(int64_t{16}), int64_t{15})) &&
    al_is_null(tls_strip_inner(al_bytes_byte(int64_t{20}), int64_t{0})) &&
    (!al_is_null(full)) &&
    (al_head(full) == int64_t{23}) &&
    (al_len(al_tail(full)) == int64_t{16384}) &&
    al_is_null(tls_strip_inner(
      al_cat(zero_bytes(int64_t{16385}), al_bytes_byte(int64_t{23})),
      int64_t{16385}
    )) &&
    al_is_null(tls_shared_secret(priv, zero_key())) &&
    al_is_null(tls_shared_secret(priv, al_cat(al_bytes_byte(int64_t{1}), zero_bytes(int64_t{31})))) &&
    al_equal(tls_hrr_random(), al_sha256("HelloRetryRequest")) &&
    ed_window_self_check() &&
    ed_decode_self_check() &&
    tls_post_hs_self_check() &&
    al_truthy(https_self_check()) &&
    al_truthy(tls_cert_msg_self_check()) &&
    tls_aes_alpn_self_check() &&
    al_truthy(x509_self_check()) &&
    al_truthy(tls_kex_self_check()) &&
    al_equal(sha256_empty(), al_sha256("")) &&
    al_equal(tls_groups_sha256(std::vector<int64_t>{int64_t{29}}), al_sha256("(29)")) &&
    al_equal(tls_groups_sha256(std::vector<int64_t>{int64_t{4588}, int64_t{29}}), al_sha256("(4588 29)")) &&
    tls_limit_self_check() &&
    tls_server_flight_self_check() &&
    al_truthy(tls_pqc_self_check()));
}

/// NIST GCM test cases 1 and 2 (all-zero key and IV), tag tamper rejection, and ALPN option and wire rules.
// local
[[nodiscard]] bool tls_aes_alpn_self_check() {
  const auto k = zero_bytes(int64_t{16});
  const auto iv = zero_bytes(int64_t{12});
  const auto tc1 = aes128_gcm_encrypt(k, iv, "", "");
  const auto tc2 = aes128_gcm_encrypt(k, iv, "", zero_bytes(int64_t{16}));
  const auto bad = al_cat(al_sub(tc2, int64_t{0}, int64_t{31}), al_bytes_byte((al_at_c<31>(tc2) ^ int64_t{1})));
  const auto wire = tls_alpn_wire(al_list("h2", "http/1.1"), nullptr);
  return (al_equal(tc1, be_words(
      int64_t{1491270862},
      int64_t{4202573921LL},
      int64_t{914300247},
      int64_t{2766619994LL}
    )) &&
    al_equal(tc2, al_cat(be_words(
      int64_t{59300558},
      int64_t{1622582162},
      int64_t{4079534777LL},
      int64_t{1907555960}
    ), be_words(
      int64_t{2876131284LL},
      int64_t{753669053},
      int64_t{4114245554LL},
      int64_t{307740127}
    ))) &&
    al_equal(aes128_gcm_decrypt(k, iv, "", tc2), zero_bytes(int64_t{16})) &&
    al_is_null(aes128_gcm_decrypt(k, iv, "", bad)) &&
    al_is_null(aes128_gcm_decrypt(k, iv, "x", tc2)) &&
    al_truthy(tls_alpn_csv_ok("", int64_t{0})) &&
    al_truthy(tls_alpn_csv_ok("h2,http/1.1", int64_t{0})) &&
    (!(al_truthy(tls_alpn_csv_ok(",h2", int64_t{0})))) &&
    (!(al_truthy(tls_alpn_csv_ok("h2,", int64_t{0})))) &&
    (!(al_truthy(tls_alpn_csv_ok("a,,b", int64_t{0})))) &&
    al_equal(tls_alpn_csv("h2,http/1.1", int64_t{0}, nullptr), al_list("h2", "http/1.1")) &&
    al_equal(tls_alpn_parse(al_cat(bytes_u16_be(al_len(wire)), wire)), al_list("h2", "http/1.1")) &&
    al_is_null(tls_alpn_parse(al_cat(bytes_u16_be(int64_t{3}), al_bytes_byte(int64_t{0}), "h2"))) &&
    al_is_null(tls_alpn_parse(al_cat(bytes_u16_be(int64_t{3}), al_bytes_byte(int64_t{3}), "h2"))) &&
    al_is_null(tls_alpn_parse(bytes_u16_be(int64_t{0}))) &&
    al_equal(tls_alpn_select(al_list("h2", "http/1.1"), al_list("http/1.1", "h2")), "h2") &&
    al_equal(tls_alpn_select(al_list("h2"), al_list("http/1.1")), "") &&
    al_truthy(tls_negotiation_self_check()));
}

/// Build CertificateVerify with the server or client RFC 8446 context, signing with Ed25519, ECDSA-P256-SHA256
/// or hedged ML-DSA (32-byte seed, fresh rnd, empty context); nil when the signing key is unusable.
// local
[[nodiscard]] std::optional<std::string> tls_build_cv(std::string key, AlSym kind, std::string th, bool client, std::string rnd) {
  const auto ctx = tls_cv_context(th, client);
  const auto sig = [&]() -> AlVal {
    if (al_eq(kind, al_sym("p256"))) {
      return ecdsa_p256_sign(key, ctx);
    } else if (tls_mldsa_level(kind) > int64_t{0}) {
      return tls_mldsa_sign(kind, key, ctx, rnd);
    } else if (al_len(key) == int64_t{32}) {
      return ed25519_sign(key, ctx);
    } else if (al_len(key) == int64_t{64}) {
      return ed_sign_core(
        al_sub(key, int64_t{0}, int64_t{32}),
        al_sub(key, int64_t{32}, int64_t{64}),
        ctx
      );
    } else {
      return nullptr;
    }
  }();
  if (al_is_null(sig)) {
    return std::nullopt;
  } else {
    const auto body = al_cat(bytes_u16_be(tls_key_scheme(kind)), bytes_u16_be(al_len(sig)), sig);
    return al_cat(al_bytes_byte(int64_t{15}), bytes_u24_be(al_len(body)), body);
  }
}

/// Precomputed SHA-256 of "" (avoiding redundant empty-field hashes in tls-client-ticket-scope).
// local
[[nodiscard]] std::string sha256_empty() {
  return al_cat(be_words(
    int64_t{3820012610LL},
    int64_t{2566659092LL},
    int64_t{2600203464LL},
    int64_t{2574235940LL}
  ), be_words(
    int64_t{665731556},
    int64_t{1687917388},
    int64_t{2761267483LL},
    int64_t{2018687061}
  ));
}

/// Hash s with SHA-256, returning the precomputed digest directly when s is empty.
// local
[[nodiscard]] std::string sha256_opt(std::string s) {
  if (al_len(s) == int64_t{0}) {
    return sha256_empty();
  } else {
    return al_sha256(s);
  }
}

/// Precomputed SHA-256 for common group lists, empty Certificate, and http/1.1 ALPN wire bytes.
// local
[[nodiscard]] std::string tls_groups_sha256(std::vector<int64_t> gs) {
  if ((!al_list_empty(gs)) && (al_head(gs) == int64_t{29}) && al_list_empty(al_tail(gs))) {
    return al_cat(be_words(
      int64_t{2820446952LL},
      int64_t{3338239987LL},
      int64_t{3334830544LL},
      int64_t{3058523977LL}
    ), be_words(
      int64_t{3266737940LL},
      int64_t{30045977},
      int64_t{3633815009LL},
      int64_t{607328057}
    ));
  } else if ((!al_list_empty(gs)) &&
    (al_head(gs) == int64_t{4588}) &&
    (!al_list_empty(al_tail(gs))) &&
    (al_head(al_tail(gs)) == int64_t{29}) &&
    al_list_empty(al_tail(al_tail(gs)))) {
    return al_cat(be_words(
      int64_t{446172575},
      int64_t{3322722340LL},
      int64_t{3649674263LL},
      int64_t{1771018011}
    ), be_words(
      int64_t{3706215358LL},
      int64_t{4264442888LL},
      int64_t{3269774010LL},
      int64_t{330700410}
    ));
  } else {
    return al_sha256(al_format_sexp(gs));
  }
}

/// Bind cached tickets to the endpoint, reference identity, groups, and credentials.
// local
[[nodiscard]] std::string tls_client_ticket_scope(std::string host, int64_t port, Tlsclientcfg cfg) {
  const auto sni = tlsclientcfg_sni(cfg);
  const auto h_host = sha256_opt(host);
  const auto alpn = tlsclientcfg_alpn(cfg);
  const auto h_alpn = [&]() -> AlVal {
    if (al_is_null(alpn)) {
      return sha256_empty();
    } else if (al_equal(al_head(alpn), "http/1.1") && al_is_null(al_tail(alpn))) {
      return al_cat(be_words(
        int64_t{495643369},
        int64_t{3992681254LL},
        int64_t{3858476197LL},
        int64_t{406955127}
      ), be_words(
        int64_t{2039264337},
        int64_t{2467217574LL},
        int64_t{1943359659},
        int64_t{21589699}
      ));
    } else {
      return al_sha256(tls_alpn_wire(alpn, nullptr));
    }
  }();
  const auto h_cert = [&]() -> AlVal {
    if (al_is_null(tlsclientcfg_cert_chain(cfg))) {
      return al_cat(be_words(
        int64_t{3760840687LL},
        int64_t{254815751},
        int64_t{1291246213},
        int64_t{710397459}
      ), be_words(
        int64_t{2317027767LL},
        int64_t{4183239369LL},
        int64_t{393377298},
        int64_t{816458675}
      ));
    } else {
      return al_sha256(tls_build_cert(tlsclientcfg_cert_chain(cfg)));
    }
  }();
  const auto h_insec = [&]() -> AlVal {
    if (al_truthy(tlsclientcfg_insecure(cfg))) {
      return al_cat(be_words(
        int64_t{1803989619},
        int64_t{4281662689LL},
        int64_t{2641068110LL},
        int64_t{4284104535LL}
      ), be_words(
        int64_t{1202562282},
        int64_t{2720996681LL},
        int64_t{3223212765LL},
        int64_t{3079101259LL}
      ));
    } else {
      return al_cat(be_words(
        int64_t{1609362278},
        int64_t{4291325752LL},
        int64_t{3646060652LL},
        int64_t{1835625593}
      ), be_words(
        int64_t{3269182009LL},
        int64_t{3712913844LL},
        int64_t{1730795322},
        int64_t{670783465}
      ));
    }
  }();
  return al_sha256(al_cat("alien-tls13-client-scope-v1", h_host, al_sha256(al_str(port)), al_if(al_equal(sni, host), [&]() { return h_host; }, [&]() { return sha256_opt(sni); }), sha256_opt(tlsclientcfg_pin(cfg)), sha256_opt(tlsclientcfg_ca_pem(cfg)), sha256_opt(tlsclientcfg_key(cfg)), h_alpn, h_cert, h_insec, tls_groups_sha256(tlsclientcfg_groups(cfg))));
}

/// Advance an anchored wall-clock second base by whole elapsed monotonic seconds without phase-rollover skew:
/// floor(W0) + floor(t1 - t0) <= floor(W0 + (t1 - t0)) = floor(W1) always holds for monotonic wall clocks.
// local
[[nodiscard]] int64_t tls_anchored_now_sec(int64_t base_sec, int64_t base_ns, int64_t now_ns) {
  if (base_sec <= int64_t{0}) {
    return int64_t{0};
  } else {
    const auto dt = al_fx_sub(now_ns, base_ns);
    return al_fx_add(base_sec, al_if((dt < int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return al_fx_div(dt, int64_t{1000000000}); }));
  }
}

/// Install the wall-clock anchor once, leaving application reads in the !io capability.
// local
[[nodiscard]] TLSConnection tls_client_install_ticket_context(TLSConnection c, std::string scope, int64_t base_sec, int64_t base_ns) {
  const auto m1 = tlsconnmeta_with_ticket_scope(c.meta, scope);
  const auto m2 = tlsconnmeta_with_ticket_epoch(m1, base_sec);
  return tlsconnection_with_meta(c, tlsconnmeta_with_ticket_base_ns(m2, base_ns));
}

/// One key share per configured group, reusing X25519 scalar priv inside X25519MLKEM768; nil if a share fails.
// local
[[nodiscard]] std::optional<std::vector<std::pair<int64_t, std::string>>> tls_client_shares(std::vector<int64_t> groups, std::string priv, std::string kseed, std::vector<std::pair<int64_t, std::string>> acc) {
  if (al_list_empty(groups)) {
    return al_reverse(acc);
  } else {
    const auto share = al_if((al_head(groups) == tls_group_hybrid()), [&]() { return tls_kem_client_share(kseed, priv); }, [&]() { return x25519_base(priv); });
    if (al_is_null(share)) {
      return std::nullopt;
    } else {
      return tls_client_shares(
        al_tail(groups),
        priv,
        kseed,
        al_cons(al_cons(al_head(groups), share), acc)
      );
    }
  }
}

/// Client handshake shared secret for the group ServerHello selected, or nil (all-zero X25519 / bad ct).
// local
[[nodiscard]] std::optional<std::string> tls_client_shared(int64_t group, std::string priv, std::string kseed, std::string share) {
  if (group == tls_group_hybrid()) {
    return tls_kem_client_decaps(kseed, priv, share);
  } else {
    return tls_shared_secret(priv, share);
  }
}

/// Connect with optional RFC 8446 session ticket and configured key-exchange groups (X25519MLKEM768 / X25519).
/// Fails closed before connecting unless tls-client-trust-ok holds.
// local
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<TLSConnection> tls_connect_psk_impl(std::string host, int64_t port, Tlsclientcfg cfg, int64_t timeout_ms, std::optional<Tlsclientticket> tkt, std::string scope, int64_t base_sec, int64_t base_ns, std::string eseed) {
  if (!al_truthy(tls_client_trust_ok(cfg))) {
    return std::nullopt;
  } else {
    const auto deadline = tls_deadline(timeout_ms);
    const auto fd = acr_tcp_connect(host, port, timeout_ms);
    if (al_is_null(fd)) {
      return std::nullopt;
    } else {
      const auto groups = tlsclientcfg_groups(cfg);
      const auto rnd = tls_rand_set(eseed, al_truthy(i64_member(tls_group_hybrid(), groups)));
      const auto priv = al_at_c<0>(rnd);
      const auto kseed = al_at_c<2>(rnd);
      const auto shares = tls_client_shares(groups, priv, kseed, {});
      const auto ch0 = [&]() -> AlVal {
        if (al_list_empty(shares)) {
          return "";
        } else {
          return tls_build_client_hello(
            al_at_c<1>(rnd),
            shares,
            tlsclientcfg_sni(cfg),
            tlsclientcfg_ciphers(cfg),
            tlsclientcfg_alpn(cfg)
          );
        }
      }();
      const auto now = tls_anchored_now_sec(base_sec, base_ns, al_sys_time_ns());
      const auto ch = [&]() -> AlVal {
        if ((!al_list_empty(shares)) &&
          (!al_is_null(tkt)) &&
          (now > int64_t{0}) &&
          al_truthy(tls_psk_client_fresh_p(tkt, now)) &&
          al_truthy(i64_member(tlsclientticket_cipher(tkt), tlsclientcfg_ciphers(cfg)))) {
          return tls_psk_append_ch_ext(ch0, tkt, now, "");
        } else {
          return ch0;
        }
      }();
      const auto use_tkt = (al_len(ch) > al_len(ch0));
      const auto wr = al_if(al_list_empty(shares), [&]() { return nullptr; }, [&]() { return tls_write_record(fd, int64_t{22}, ch); });
      const auto rec = al_if(al_is_null(wr), [&]() { return nullptr; }, [&]() { return tls_read_hs(fd, deadline, "", "", tls_seq_zero(), "", int64_t{2}, false, "", int64_t{0}); });
      if (al_is_null(rec) || (!(al_equal(al_at_c<1>(rec), "")))) {
        return tls_abort(fd);
      } else {
        const auto sh = al_at_c<0>(rec);
        const auto parsed = tls_parse_server_hello_psk(sh, tlsclientcfg_ciphers(cfg), groups, use_tkt);
        const auto shared = al_if(al_is_null(parsed), [&]() { return nullptr; }, [&]() { return tls_client_shared(al_at_c<1>(parsed), priv, kseed, al_at_c<2>(parsed)); });
        if (al_is_null(parsed) || al_is_null(shared)) {
          return tls_abort(fd);
        } else {
          const auto cipher = al_at_c<0>(parsed);
          const auto resumed = al_and(al_at_c<3>(parsed), [&]() -> AlVal { return (!al_is_null(tkt)); });
          const auto tkt_cipher = al_if(al_is_null(tkt), [&]() { return int64_t{0}; }, [&]() { return tlsclientticket_cipher(tkt); });
          const auto tkt_psk = al_if(al_is_null(tkt), [&]() { return ""; }, [&]() { return tlsclientticket_psk(tkt); });
          const auto tkt_peer = al_if(al_is_null(tkt), [&]() { return ""; }, [&]() { return tlsclientticket_peer_cert(tkt); });
          const auto tkt_alpn = al_if(al_is_null(tkt), [&]() { return ""; }, [&]() { return tlsclientticket_alpn(tkt); });
          if (al_truthy(resumed) && (!(cipher == tkt_cipher))) {
            return tls_abort(fd);
          } else {
            const auto tr = al_cat(ch, sh);
            const auto psk = al_if(al_truthy(resumed), [&]() { return tkt_psk; }, [&]() { return ""; });
            const auto hk = tls_psk_derive_hs_secrets(psk, shared, tls_th(cipher, tr), cipher);
            const auto peer0 = al_if(al_truthy(resumed), [&]() { return tkt_peer; }, [&]() { return ""; });
            const auto conn = tls_client_process_hs(
              fd,
              hk,
              tr,
              cfg,
              deadline,
              cipher,
              al_truthy(resumed),
              peer0,
              tkt_alpn,
              al_at_c<3>(rec),
              al_at_c<4>(rec)
            );
            if (al_is_null(conn)) {
              return std::nullopt;
            } else {
              return tls_client_install_ticket_context((*conn), scope, base_sec, base_ns);
            }
          }
        }
      }
    }
  }
}

/// Connect, reassemble ServerHello without extra plaintext messages, then establish handshake keys.
// local
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<TLSConnection> tls_connect_impl(std::string host, int64_t port, Tlsclientcfg cfg, int64_t timeout_ms) {
  return tls_connect_psk_impl(
    host,
    port,
    cfg,
    timeout_ms,
    std::nullopt,
    "",
    int64_t{0},
    int64_t{0},
    ""
  );
}

/// Establish TLS 1.3 connection pinning server identity to an expected 32-byte Ed25519 public key.
/// Verifies X.509 SPKI key equality against expected-pub AND RFC 8446 CertificateVerify + Finished.
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<TLSConnection> acr_tls_connect_pinned(std::string host, int64_t port, std::string expected_pub, int64_t timeout_ms) {
  if (!(al_len(expected_pub) == int64_t{32})) {
    return std::nullopt;
  } else {
    return tls_connect_impl(
      host,
      port,
      tls_client_cfg(host, expected_pub, "", nullptr),
      timeout_ms
    );
  }
}

/// Establish TLS 1.3 authenticated by the system CA bundle (acr-tls-load-system-ca paths) with RFC 6125 host
/// identity checks against host (a DNS name or IP literal); fails closed when no system trust store is usable.
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<TLSConnection> acr_tls_connect(std::string host, int64_t port, int64_t timeout_ms) {
  if (!al_truthy(https_wire_atom_p(host))) {
    return std::nullopt;
  } else {
    return tls_connect_impl(
      host,
      port,
      tls_client_cfg(host, "", tls_system_ca_pem(), true),
      timeout_ms
    );
  }
}

/// Explicitly UNAUTHENTICATED TLS 1.3: verifies CertificateVerify + Finished against whatever key the server
/// presents but trusts no CA or pin, so an active attacker can impersonate the server. For tests and lab use only.
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<TLSConnection> acr_tls_connect_insecure(std::string host, int64_t port, int64_t timeout_ms) {
  return tls_connect_impl(
    host,
    port,
    tlsclientcfg_with_insecure(tls_client_cfg(host, "", "", nullptr), true),
    timeout_ms
  );
}

/// Establish TLS 1.3 with a PEM trust bundle and RFC 6125 SNI hostname validation.
/// Always fails closed when the CA bundle is empty or contains no usable trust anchors.
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<TLSConnection> acr_tls_connect_ca(std::string host, int64_t port, std::string sni, std::string ca_pem_or_path) {
  if (!al_truthy(https_wire_atom_p(sni))) {
    return std::nullopt;
  } else {
    const auto pem = x509_load_ca_argument(ca_pem_or_path);
    return tls_connect_impl(host, port, tls_client_cfg(sni, "", pem, true), int64_t{15000});
  }
}

/// Connect with an options map (all values strings): 'ca-pem (PEM or path; the server chain must then reach it
/// and match the RFC 6125 identity sni, or host when sni is ""), 'pin (32-byte Ed25519 key), 'alpn
/// ("h2,http/1.1"), 'cipher-pref ("aes128gcm", "aes256gcm" or "chacha20"), 'groups ("x25519mlkem768,x25519"
/// default, sending both shares; "x25519" or "x25519mlkem768" alone), 'timeout-ms, the client identity options of tls-client-identity, and
/// 'insecure-skip-verify ("true" explicitly accepts an unauthenticated server when no 'ca-pem or 'pin is set), and
/// 'ephemeral-seed (32 bytes, single use: the key-share / hello-random / ML-KEM seed, see acr-tls-connect-vault).
/// Without 'ca-pem, 'pin or that opt-in, and for any invalid option, it returns nil before connecting.
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<TLSConnection> acr_tls_connect_opts(std::string host, int64_t port, std::string sni, std::unordered_map<AlSym, std::string> opts) {
  const auto ca_arg = al_map_get_or(opts, al_sym("ca-pem"), "");
  const auto pin = al_map_get_or(opts, al_sym("pin"), "");
  const auto alpn_s = al_map_get_or(opts, al_sym("alpn"), "");
  const auto suites = tls_client_suites(al_map_get_or(opts, al_sym("cipher-pref"), ""));
  const auto groups = tls_groups_opt(al_map_get_or(opts, al_sym("groups"), ""), tls_client_groups_default());
  const auto timeout = tls_opt_ms(opts, al_sym("timeout-ms"), int64_t{15000});
  const auto verify_opt = al_map_get_or(opts, al_sym("insecure-skip-verify"), "false");
  const auto insecure = al_equal(verify_opt, "true");
  const auto ident = tls_client_identity(opts);
  const auto id_name = [&]() -> AlVal {
    if (!(al_equal(sni, ""))) {
      return sni;
    } else if (al_truthy(https_wire_atom_p(host))) {
      return host;
    } else {
      return "";
    }
  }();
  if (al_is_null(suites) ||
    al_is_null(groups) ||
    al_is_null(ident) ||
    (timeout < int64_t{0}) ||
    (!(al_truthy(tls_alpn_csv_ok(alpn_s, int64_t{0})))) ||
    (!(al_equal(pin, "") || (al_len(pin) == int64_t{32}))) ||
    (!(al_truthy(al_member(al_len(al_map_get_or(opts, al_sym("ephemeral-seed"), "")), al_list(int64_t{0}, int64_t{32}))))) ||
    (!(al_truthy(insecure) || al_equal(verify_opt, "false"))) ||
    (al_equal(ca_arg, "") && al_equal(pin, "") && (!al_truthy(insecure))) ||
    ((!(al_equal(ca_arg, ""))) && (!al_truthy(https_wire_atom_p(id_name))))) {
    return std::nullopt;
  } else {
    const auto pem = al_if(al_equal(ca_arg, ""), [&]() { return ""; }, [&]() { return x509_load_ca_argument(ca_arg); });
    const auto has_id = (!(al_eq(al_head(al_head(ident)), al_sym("none"))));
    const auto tkt_raw = al_map_get_or(opts, al_sym("session-ticket"), "");
    const auto cfg = make_tlsclientcfg(
      id_name,
      pin,
      pem,
      (!(al_equal(ca_arg, ""))),
      suites,
      tls_alpn_csv(alpn_s, int64_t{0}, nullptr),
      al_if(al_truthy(has_id), [&]() { return al_tail(ident); }, [&]() { return nullptr; }),
      al_if(al_truthy(has_id), [&]() { return al_tail(al_head(ident)); }, [&]() { return ""; }),
      al_if(al_truthy(has_id), [&]() { return al_head(al_head(ident)); }, [&]() { return al_sym("none"); }),
      groups,
      insecure
    );
    const auto scope = tls_client_ticket_scope(host, port, cfg);
    const auto now = x509_now_seconds();
    const auto base_ns = al_sys_time_ns();
    const auto base_sec = al_if((now > int64_t{0}), [&]() { return now; }, [&]() { return int64_t{0}; });
    const auto tkt = [&]() -> AlVal {
      if ((base_sec > int64_t{0}) &&
        (al_len(tkt_raw) > int64_t{32}) &&
        al_truthy(bytes_ct_eq(al_sub(tkt_raw, int64_t{0}, int64_t{32}), scope))) {
        return tls_psk_decode_client_ticket(al_sub(tkt_raw, int64_t{32}, al_len(tkt_raw)), base_sec);
      } else {
        return nullptr;
      }
    }();
    return tls_connect_psk_impl(
      host,
      port,
      cfg,
      timeout,
      tkt,
      scope,
      base_sec,
      base_ns,
      al_narrow<std::string>(al_map_get_or(opts, al_sym("ephemeral-seed"), ""))
    );
  }
}

/// Public helper returning the 32-byte Ed25519 SPKI public key from an X.509 DER certificate (or nil).
[[nodiscard]] std::optional<std::string> acr_tls_cert_pubkey(std::string cert_der) {
  return x509_cert_pubkey(cert_der);
}

/// Verify one certificate signature with the issuer public key.
// local
[[nodiscard]] bool x509_verify_signature(X509certificate cert, X509certificate issuer) {
  const auto key = x509certificate_public_key(issuer);
  const auto kind = x509certificate_sig_alg(cert);
  const auto msg = x509certificate_tbs(cert);
  const auto sig = x509certificate_signature(cert);
  if (al_eq(kind, al_sym("ed25519")) && al_eq(x509publickey_kind(key), al_sym("ed25519"))) {
    return ed25519_verify(x509publickey_key(key), msg, sig);
  } else if (al_eq(kind, al_sym("ecdsa-sha256")) && al_eq(x509publickey_kind(key), al_sym("p256"))) {
    return ecdsa_p256_verify(x509publickey_key(key), msg, sig);
  } else if (al_eq(kind, al_sym("rsa-sha256")) && al_eq(x509publickey_kind(key), al_sym("rsa"))) {
    return rsa_pkcs1_sha256_verify(x509publickey_key(key), x509publickey_exponent(key), msg, sig);
  } else if (al_eq(kind, al_sym("rsa-pss-sha256")) && al_eq(x509publickey_kind(key), al_sym("rsa"))) {
    return rsa_pss_sha256_verify(x509publickey_key(key), x509publickey_exponent(key), msg, sig);
  } else if ((tls_mldsa_level(kind) > int64_t{0}) && al_eq(x509publickey_kind(key), kind)) {
    return al_truthy(tls_mldsa_verify(kind, x509publickey_key(key), msg, sig));
  } else {
    return false;
  }
}

/// Try every matching trust anchor in roots so key-rotated bundles with duplicate Subject DNs succeed,
/// enforcing purpose EKU (serverAuth or clientAuth) and charging each signature check against budget.
// local
[[nodiscard]] X509pathres x509_try_roots(X509certificate cert, std::vector<X509certificate> roots, int64_t now, int64_t ca_below, bool client_auth, int64_t budget) {
  if (al_list_empty(roots)) {
    return make_x509pathres(nullptr, budget);
  } else if (budget <= int64_t{0}) {
    return make_x509pathres(nullptr, int64_t{0});
  } else if ((!(al_truthy(x509_eku_permits(al_head(roots), client_auth)))) ||
    (!(al_truthy(x509_issuer_eligible(cert, al_head(roots), now, ca_below))))) {
    return x509_try_roots(cert, al_tail(roots), now, ca_below, client_auth, budget);
  } else if (x509_verify_signature(cert, al_head(roots))) {
    return make_x509pathres(true, al_fx_sub(budget, int64_t{1}));
  } else {
    return x509_try_roots(
      cert,
      al_tail(roots),
      now,
      ca_below,
      client_auth,
      al_fx_sub(budget, int64_t{1})
    );
  }
}

/// Try every matching intermediate candidate in cands and continue path building toward roots; each
/// intermediate's EKU, when present, must permit the leaf's purpose. A used intermediate is removed
/// from the remaining pool, so cross-signing peer-supplied CAs cannot loop, and every signature check
/// is charged against budget: a pool of interchangeable CAs costs at most budget checks in total
/// rather than exploring its orderings. Candidates are never skipped on identity, so a cross-signed
/// or renewed intermediate sharing a subject and key with a rejected one is still tried.
// local
[[nodiscard]] X509pathres x509_try_intermediates(X509certificate cert, std::vector<X509certificate> cands, std::vector<X509certificate> all_inter, std::vector<X509certificate> roots, int64_t now, int64_t ca_below, int64_t depth, bool client_auth, int64_t budget) {
  if (al_list_empty(cands)) {
    return make_x509pathres(nullptr, budget);
  } else if (budget <= int64_t{0}) {
    return make_x509pathres(nullptr, int64_t{0});
  } else {
    const auto cand = al_head(cands);
    if ((!(al_truthy(x509_eku_permits(cand, client_auth)))) ||
      (!(al_truthy(x509_issuer_eligible(cert, cand, now, ca_below))))) {
      return x509_try_intermediates(
        cert,
        al_tail(cands),
        all_inter,
        roots,
        now,
        ca_below,
        depth,
        client_auth,
        budget
      );
    } else if (!(x509_verify_signature(cert, cand))) {
      return x509_try_intermediates(
        cert,
        al_tail(cands),
        all_inter,
        roots,
        now,
        ca_below,
        depth,
        client_auth,
        al_fx_sub(budget, int64_t{1})
      );
    } else {
      const auto deeper = x509_validate_path_loop(
        cand,
        x509_without(all_inter, cand, nullptr),
        roots,
        now,
        al_fx_add(ca_below, int64_t{1}),
        al_fx_add(depth, int64_t{1}),
        client_auth,
        al_fx_sub(budget, int64_t{1})
      );
      if (al_truthy(x509pathres_ok(deeper))) {
        return deeper;
      } else {
        return x509_try_intermediates(
          cert,
          al_tail(cands),
          all_inter,
          roots,
          now,
          ca_below,
          depth,
          client_auth,
          x509pathres_budget(deeper)
        );
      }
    }
  }
}

/// Validate a leaf-to-anchor path across all matching roots and intermediates with CA and pathLen
/// constraints, bounded by the depth limit and the shared signature-verification budget.
// local
[[nodiscard]] X509pathres x509_validate_path_loop(X509certificate cert, std::vector<X509certificate> intermediates, std::vector<X509certificate> roots, int64_t now, int64_t ca_below, int64_t depth, bool client_auth, int64_t budget) {
  if ((depth > int64_t{16}) || (budget <= int64_t{0})) {
    return make_x509pathres(nullptr, ((budget <= int64_t{0}) ? int64_t{0} : budget));
  } else {
    const auto r = x509_try_roots(cert, roots, now, ca_below, client_auth, budget);
    if (al_truthy(x509pathres_ok(r))) {
      return r;
    } else {
      return x509_try_intermediates(
        cert,
        intermediates,
        intermediates,
        roots,
        now,
        ca_below,
        depth,
        client_auth,
        x509pathres_budget(r)
      );
    }
  }
}

/// Validate endpoint identity, validity, usage constraints and its path to one PEM trust anchor,
/// spending at most x509-max-sig-checks signature verifications on the whole search.
// local
[[nodiscard]] bool x509_validate_chain(std::vector<X509certificate> chain, std::vector<X509certificate> roots, std::string hostname, int64_t now) {
  return ((!al_list_empty(chain)) &&
    (!al_list_empty(roots)) &&
    (now >= int64_t{0}) &&
    (al_len(chain) <= tls_max_peer_chain()) &&
    al_truthy([&]() -> AlVal {
      const auto leaf = al_head(chain);
      return al_and(
        x509_time_valid(leaf, now),
        [&]() -> AlVal {
          return al_and(
            x509_leaf_usage_ok(leaf, nullptr),
            [&]() -> AlVal {
              return al_and(
                x509certificate_san_present(leaf),
                [&]() -> AlVal {
                  return al_and(
                    x509_endpoint_match(
                      hostname,
                      x509certificate_san_dns_names(leaf),
                      x509certificate_san_ip_names(leaf),
                      "",
                      true
                    ),
                    [&]() -> AlVal {
                      return x509pathres_ok(
                        x509_validate_path_loop(
                          leaf,
                          al_tail(chain),
                          roots,
                          now,
                          int64_t{0},
                          int64_t{0},
                          false,
                          x509_max_sig_checks()
                        )
                      );
                    }
                  );
                }
              );
            }
          );
        }
      );
    }()));
}

/// Validate an mTLS client chain (no endpoint name): leaf validity, digitalSignature and clientAuth usage,
/// and a path to one client trust anchor whose intermediates also permit clientAuth.
// local
[[nodiscard]] bool x509_validate_client_chain(std::vector<X509certificate> chain, std::vector<X509certificate> roots, int64_t now) {
  return ((!al_list_empty(chain)) &&
    (!al_list_empty(roots)) &&
    (now >= int64_t{0}) &&
    (al_len(chain) <= tls_max_peer_chain()) &&
    al_truthy([&]() -> AlVal {
      const auto leaf = al_head(chain);
      return al_and(
        x509_time_valid(leaf, now),
        [&]() -> AlVal {
          return al_and(
            x509_leaf_usage_ok(leaf, true),
            [&]() -> AlVal {
              return x509pathres_ok(
                x509_validate_path_loop(
                  leaf,
                  al_tail(chain),
                  roots,
                  now,
                  int64_t{0},
                  int64_t{0},
                  true,
                  x509_max_sig_checks()
                )
              );
            }
          );
        }
      );
    }()));
}

/// Parse and verify a supported TLS 1.3 CertificateVerify signature over the cipher's transcript hash, using
/// the client context when client is true (mTLS) and the server context otherwise. An ML-DSA scheme must match
/// the certificate's parameter set exactly.
// local
[[nodiscard]] bool tls_verify_cv(std::string msg, X509publickey cert_pub, std::string transcript, bool client, int64_t cipher) {
  if (al_len(msg) < int64_t{8}) {
    return false;
  } else {
    const auto scheme = u16_be_at(msg, int64_t{4});
    const auto sig_len = u16_be_at(msg, int64_t{6});
    if (!(al_len(msg) == al_fx_add(int64_t{8}, sig_len))) {
      return false;
    } else {
      const auto sig = al_sub(msg, int64_t{8}, al_fx_add(int64_t{8}, sig_len));
      const auto ctx = tls_cv_context(tls_th(cipher, transcript), client);
      const auto mk = tls_mldsa_scheme_kind(scheme);
      if (!(al_eq(mk, al_sym("none")))) {
        return (al_eq(x509publickey_kind(cert_pub), mk) &&
          al_truthy(tls_mldsa_verify(mk, x509publickey_key(cert_pub), ctx, sig)));
      } else if ((scheme == int64_t{2055}) &&
        al_eq(x509publickey_kind(cert_pub), al_sym("ed25519")) &&
        (sig_len == int64_t{64})) {
        return ed25519_verify(x509publickey_key(cert_pub), ctx, sig);
      } else if ((scheme == int64_t{1027}) && al_eq(x509publickey_kind(cert_pub), al_sym("p256"))) {
        return ecdsa_p256_verify(x509publickey_key(cert_pub), ctx, sig);
      } else if ((scheme == int64_t{2052}) && al_eq(x509publickey_kind(cert_pub), al_sym("rsa"))) {
        return rsa_pss_sha256_verify(
          x509publickey_key(cert_pub),
          x509publickey_exponent(cert_pub),
          ctx,
          sig
        );
      } else {
        return false;
      }
    }
  }
}

/// Read EncryptedExtensions, an optional CertificateRequest, Certificate, CertificateVerify and Finished
/// in exactly that order (1311 admits CertificateRequest or Certificate right after EncryptedExtensions).
/// Each complete message is hashed once, regardless of where records split or coalesce it.
/// Allows at most one RFC 8446 middlebox compatibility CCS strictly before EncryptedExtensions.
/// alpn is the accepted ALPN protocol, creq the requested signature_algorithms ("" without a request)
/// and peer the server leaf DER.
// local
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<TLSConnection> tls_client_flight(int64_t fd, std::unordered_map<AlSym, std::string> hk, std::string tr, Tlsclientcfg cfg, int64_t deadline, int64_t expected, Word64 seq, std::string buf, X509publickey pub, int64_t cipher, std::string alpn, std::string creq, std::string peer, bool resumed, std::string rbuf, int64_t roff) {
  const auto allow_ccs = ((expected == int64_t{8}) &&
    (word64_hi(seq) == int64_t{0}) &&
    (word64_lo(seq) == int64_t{0}) &&
    al_equal(buf, ""));
  const auto part = tls_read_hs(
    fd,
    deadline,
    al_narrow<std::string>(al_get(hk, al_sym("s-key"))),
    al_narrow<std::string>(al_get(hk, al_sym("s-iv"))),
    seq,
    buf,
    expected,
    al_truthy(allow_ccs),
    rbuf,
    roff
  );
  if (al_is_null(part)) {
    return tls_abort(fd);
  } else {
    const auto msg = al_at_c<0>(part);
    const auto rest = al_at_c<1>(part);
    const auto next = al_at_c<2>(part);
    const auto nb = al_at_c<3>(part);
    const auto no = al_at_c<4>(part);
    if (expected == int64_t{8}) {
      const auto ext = tls_ext_at(msg, int64_t{4});
      const auto sel = al_if(al_is_null(ext), [&]() { return nullptr; }, [&]() { return tls_ee_alpn(ext, tlsclientcfg_alpn(cfg)); });
      if (al_is_null(sel) || (resumed && (!(al_equal(sel, alpn))))) {
        return tls_abort(fd);
      } else {
        return tls_client_flight(
          fd,
          hk,
          al_cat(tr, msg),
          cfg,
          deadline,
          (resumed ? int64_t{20} : int64_t{1311}),
          next,
          rest,
          pub,
          cipher,
          sel,
          creq,
          peer,
          resumed,
          nb,
          no
        );
      }
    } else if (al_at_c<0>(msg) == int64_t{13}) {
      const auto algs = tls_parse_cert_request(msg);
      if (al_is_null(algs)) {
        return tls_abort(fd);
      } else {
        return tls_client_flight(
          fd,
          hk,
          al_cat(tr, msg),
          cfg,
          deadline,
          int64_t{11},
          next,
          rest,
          pub,
          cipher,
          alpn,
          algs,
          peer,
          resumed,
          nb,
          no
        );
      }
    } else if (al_at_c<0>(msg) == int64_t{11}) {
      const auto require_ca = tlsclientcfg_require_ca(cfg);
      const auto pin = tlsclientcfg_pin(cfg);
      const auto ders0 = tls_extract_cert_chain(msg);
      const auto ders = al_if((al_is_null(ders0) || (al_len(ders0) > tls_max_peer_chain())), [&]() { return nullptr; }, [&]() { return ders0; });
      const auto ed_key = al_if(al_is_null(ders), [&]() { return nullptr; }, [&]() { return tls_extract_cert_ed25519_pub(al_head(ders)); });
      const auto fast_key = al_if(al_is_null(ed_key), [&]() { return nullptr; }, [&]() { return make_x509publickey(al_sym("ed25519"), ed_key, int64_t{0}); });
      const auto chain = [&]() -> AlVal {
        if (al_truthy(require_ca) || al_is_null(fast_key)) {
          if (al_is_null(ders)) {
            return nullptr;
          } else {
            return x509_parse_list(ders, nullptr);
          }
        } else {
          return nullptr;
        }
      }();
      const auto leaf = al_if(al_is_null(chain), [&]() { return nullptr; }, [&]() { return al_head(chain); });
      const auto key = [&]() -> AlVal {
        if (al_is_null(fast_key)) {
          if (al_is_null(leaf)) {
            return nullptr;
          } else {
            return x509certificate_public_key(leaf);
          }
        } else {
          return fast_key;
        }
      }();
      const auto roots = al_if((!al_truthy(require_ca)), [&]() { return nullptr; }, [&]() { return x509_parse_roots(acr_tls_parse_pem(tlsclientcfg_ca_pem(cfg)), nullptr); });
      const auto trusted = [&]() -> AlVal {
        if (!al_truthy(require_ca)) {
          return true;
        } else {
          return ((!al_is_null(roots)) &&
            x509_validate_chain(chain, roots, tlsclientcfg_sni(cfg), x509_now_seconds()));
        }
      }();
      const auto pinned = al_or(
        al_equal(pin, ""),
        [&]() -> AlVal {
          return al_and(
            (!al_is_null(key)),
            [&]() -> AlVal {
              return al_and(
                al_eq(x509publickey_kind(key), al_sym("ed25519")),
                [&]() -> AlVal {
                  return bytes_ct_eq(x509publickey_key(key), pin);
                }
              );
            }
          );
        }
      );
      if (al_is_null(key) || (!al_truthy(trusted)) || (!al_truthy(pinned))) {
        return tls_abort(fd);
      } else {
        return tls_client_flight(
          fd,
          hk,
          al_cat(tr, msg),
          cfg,
          deadline,
          int64_t{15},
          next,
          rest,
          key,
          cipher,
          alpn,
          creq,
          al_head(ders),
          resumed,
          nb,
          no
        );
      }
    } else if (expected == int64_t{15}) {
      if (tls_verify_cv(msg, pub, tr, false, cipher)) {
        return tls_client_flight(
          fd,
          hk,
          al_cat(tr, msg),
          cfg,
          deadline,
          int64_t{20},
          next,
          rest,
          pub,
          cipher,
          alpn,
          creq,
          peer,
          resumed,
          nb,
          no
        );
      } else {
        return tls_abort(fd);
      }
    } else if (expected == int64_t{20}) {
      if (al_equal(rest, "") &&
        al_truthy(tls_finished_ok(msg, al_get(hk, al_sym("s-hs")), tls_th(cipher, tr)))) {
        return tls_client_send_finished(
          fd,
          hk,
          cfg,
          al_cat(tr, msg),
          cipher,
          alpn,
          creq,
          peer,
          resumed,
          nb,
          no
        );
      } else {
        return tls_abort(fd);
      }
    } else {
      return tls_abort(fd);
    }
  }
}

/// Start the authenticated server flight with EncryptedExtensions, before accepting any certificate.
// local
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<TLSConnection> tls_client_process_hs(int64_t fd, std::unordered_map<AlSym, std::string> hk, std::string tr, Tlsclientcfg cfg, int64_t deadline, int64_t cipher, bool resumed, std::string peer, std::string ticket_alpn, std::string rbuf, int64_t roff) {
  return tls_client_flight(
    fd,
    hk,
    tr,
    cfg,
    deadline,
    int64_t{8},
    tls_seq_zero(),
    "",
    make_x509publickey(al_sym("none"), "", int64_t{0}),
    cipher,
    ticket_alpn,
    "",
    peer,
    resumed,
    rbuf,
    roff
  );
}

/// Install application traffic keys and secrets in non-moving SecretSlots only after expected Finished is verified.
/// Live traffic keys (c-key, s-key) are cleared to "" on TLSConnection so zero GC copies of active AEAD keys persist.
// local
[[nodiscard]] TLSConnection tls_app_connection(int64_t fd, std::unordered_map<AlSym, std::string> ak, bool client, int64_t cipher, std::string alpn, std::string peer, bool resumed, std::string res_secret, std::string rbuf, int64_t roff) {
  const auto cks = tls_slot_from_key(al_get(ak, al_sym("c-key")));
  const auto sks = tls_slot_from_key(al_get(ak, al_sym("s-key")));
  const auto css = secret_slot_from_bytes(al_get(ak, al_sym("c-ap")));
  const auto sss = secret_slot_from_bytes(al_get(ak, al_sym("s-ap")));
  return make_tlsconnection(
    fd,
    client,
    "",
    al_get(ak, al_sym("c-iv")),
    "",
    al_get(ak, al_sym("s-iv")),
    tls_seq_zero(),
    tls_seq_zero(),
    al_get(ak, al_sym("c-ap")),
    al_get(ak, al_sym("s-ap")),
    make_tlsconnmeta(
      nullptr,
      cipher,
      alpn,
      peer,
      rbuf,
      roff,
      int64_t{0},
      int64_t{0},
      resumed,
      res_secret,
      "",
      "",
      int64_t{0},
      int64_t{0},
      cks,
      sks,
      css,
      sss
    )
  );
}

/// Send the client's second flight, then install application keys derived from the transcript through
/// server Finished (tr) and resumption_master_secret through client Finished.
// local
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<TLSConnection> tls_client_send_finished(int64_t fd, std::unordered_map<AlSym, std::string> hk, Tlsclientcfg cfg, std::string tr, int64_t cipher, std::string alpn, std::string creq, std::string peer, bool resumed, std::string rbuf, int64_t roff) {
  const auto kind = tlsclientcfg_key_kind(cfg);
  const auto asked = (!(al_equal(creq, "")));
  const auto use_cert = al_and(
    asked,
    [&]() -> AlVal {
      return al_and(
        (!al_is_null(tlsclientcfg_cert_chain(cfg))),
        [&]() -> AlVal {
          return tls_id_offered(creq, int64_t{2}, tls_key_scheme(kind));
        }
      );
    }
  );
  const auto cert_msg = [&]() -> AlVal {
    if (!al_truthy(asked)) {
      return "";
    } else if (al_truthy(use_cert)) {
      return tls_build_cert(tlsclientcfg_cert_chain(cfg));
    } else {
      return tls_build_cert(nullptr);
    }
  }();
  const auto tr2 = al_if(al_truthy(asked), [&]() { return al_cat(tr, cert_msg); }, [&]() { return tr; });
  const auto tr_hash = tls_th(cipher, tr);
  const auto cv = [&]() -> AlVal {
    if (al_truthy(use_cert)) {
      return tls_build_cv(
        tlsclientcfg_key(cfg),
        kind,
        tls_th(cipher, tr2),
        true,
        sys_random_bytes(int64_t{32})
      );
    } else {
      return "";
    }
  }();
  if (al_is_null(cv)) {
    return tls_abort(fd);
  } else {
    const auto ck = al_get(hk, al_sym("c-key"));
    const auto civ = al_get(hk, al_sym("c-iv"));
    const auto fin_tr = al_if(al_truthy(use_cert), [&]() { return al_cat(tr2, cv); }, [&]() { return tr2; });
    const auto fin_hash = al_if(al_truthy(asked), [&]() { return tls_th(cipher, fin_tr); }, [&]() { return tr_hash; });
    const auto fin = tls_build_finished(al_get(hk, al_sym("c-hs")), fin_hash);
    const auto s1 = tls_write_hs(fd, ck, civ, tls_seq_zero(), cert_msg, int64_t{0});
    const auto s2 = al_if(al_is_null(s1), [&]() { return nullptr; }, [&]() { return tls_write_hs(fd, ck, civ, (*s1), cv, int64_t{0}); });
    const auto s3 = al_if(al_is_null(s2), [&]() { return nullptr; }, [&]() { return tls_write_hs(fd, ck, civ, s2, fin, int64_t{0}); });
    if (al_is_null(s3)) {
      return tls_abort(fd);
    } else {
      const auto hs = al_get(hk, al_sym("hs-secret"));
      const auto ak = tls13_derive_app_secrets(hs, tr_hash, cipher);
      const auto rms = tls_psk_resumption_master(hs, tls_th(cipher, al_cat(fin_tr, fin)));
      return tls_app_connection(fd, ak, true, cipher, alpn, peer, resumed, rms, rbuf, roff);
    }
  }
}

/// Default server profile for an Ed25519 leaf: no ALPN, no client authentication, client suite order.
// local
[[nodiscard]] TLSServerCfg tls_server_cfg(std::string cert_der, std::string seed) {
  return make_tlsservercfg(
    tls_build_cert(al_list(cert_der)),
    seed,
    al_sym("ed25519"),
    nullptr,
    nullptr,
    nullptr,
    int64_t{0},
    tls_server_groups_default(),
    "",
    int64_t{0},
    "",
    tls_ee_cache(nullptr)
  );
}

/// Server key exchange preference: X25519MLKEM768 whenever the client offers it, else X25519.
// local
[[nodiscard]] std::vector<int64_t> tls_server_groups_default() {
  return std::vector<int64_t>{tls_group_hybrid(), tls_group_x25519()};
}

/// Accept one TLS 1.3 connection as server; handshake failure closes the accepted socket.
/// timeout-ms bounds the wait for a client and, separately, the whole handshake (not each record).
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<TLSConnection> acr_tls_accept(int64_t lfd, std::string cert_der, std::string priv_seed, int64_t timeout_ms) {
  const auto fd = acr_tcp_accept(lfd, timeout_ms);
  if (al_is_null(fd)) {
    return std::nullopt;
  } else {
    return tls_server_hs(fd, tls_server_cfg(cert_der, priv_seed), tls_deadline(timeout_ms));
  }
}

/// Accept with an options map (all values strings): 'key-kind ("ed25519" default, "p256" with a 32-byte
/// scalar, or "mldsa44"/"mldsa65"/"mldsa87" with a 32-byte ML-DSA seed, as acr-tls-parse-ec-key returns them),
/// 'alpn (server preference, "h2,http/1.1"), 'cipher-pref ("aes128gcm", "aes256gcm" or "chacha20" to permit
/// only that suite), 'timeout-ms, 'client-ca-pem (PEM or path; sends
/// CertificateRequest and verifies any client chain for clientAuth) and 'require-client-cert (reject
/// clients without a certificate; needs 'client-ca-pem) and 'groups (enabled key exchange groups in preference
/// order, default "x25519mlkem768,x25519"). Invalid options return nil without accepting.
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<TLSConnection> acr_tls_accept_opts(int64_t lfd, std::string cert_der, std::string key, std::unordered_map<AlSym, std::string> opts) {
  const auto cfg = acr_tls_server_cfg_opts(cert_der, key, opts);
  const auto timeout = tls_opt_ms(opts, al_sym("timeout-ms"), int64_t{10000});
  if (al_is_null(cfg) || (timeout < int64_t{0})) {
    return std::nullopt;
  } else {
    const auto fd = acr_tcp_accept(lfd, timeout);
    if (al_is_null(fd)) {
      return std::nullopt;
    } else {
      return tls_server_hs(fd, (*cfg), tls_deadline(timeout));
    }
  }
}

/// Validate and parse acr-tls-accept-opts server options once (key kind, ALPN, suite preference,
/// client CA roots, required client certificate, optional session ticket key/lifetime, and 'timeout-ms)
/// for reuse across many acr-tls-accept-fd-opts handshakes; nil when any option is invalid.
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<TLSServerCfg> acr_tls_server_cfg_opts(std::string cert_der, std::string key, std::unordered_map<AlSym, std::string> opts) {
  const auto kind = tls_key_kind_opt(al_map_get_or(opts, al_sym("key-kind"), "ed25519"));
  const auto alpn_s = al_map_get_or(opts, al_sym("alpn"), "");
  const auto ca_arg = al_map_get_or(opts, al_sym("client-ca-pem"), "");
  const auto roots = al_if(al_equal(ca_arg, ""), [&]() { return nullptr; }, [&]() { return x509_parse_roots(acr_tls_parse_pem(x509_load_ca_argument(ca_arg)), nullptr); });
  const auto required = tls_opt_flag(opts, al_sym("require-client-cert"));
  const auto pref = tls_server_suite(al_map_get_or(opts, al_sym("cipher-pref"), ""));
  const auto groups = tls_groups_opt(al_map_get_or(opts, al_sym("groups"), ""), tls_server_groups_default());
  const auto timeout = tls_opt_ms(opts, al_sym("timeout-ms"), int64_t{10000});
  const auto tk_raw = al_map_get_or(opts, al_sym("ticket-key"), "");
  const auto tk_on = al_or(
    (!(al_equal(tk_raw, ""))),
    [&]() -> AlVal {
      return tls_opt_flag(opts, al_sym("session-tickets"));
    }
  );
  const auto tlife = tls_opt_ms(opts, al_sym("ticket-lifetime"), int64_t{3600});
  if (al_eq(kind, al_sym("none")) ||
    (!(al_len(key) == int64_t{32})) ||
    (al_eq(kind, al_sym("p256")) && (!al_truthy(p256_scalar_ok(key)))) ||
    al_equal(cert_der, "") ||
    (!(al_truthy(tls_alpn_csv_ok(alpn_s, int64_t{0})))) ||
    (pref < int64_t{0}) ||
    (timeout < int64_t{0}) ||
    al_is_null(groups) ||
    ((!(al_equal(ca_arg, ""))) && al_is_null(roots)) ||
    (al_truthy(required) && al_is_null(roots)) ||
    (al_truthy(tk_on) && ((tlife <= int64_t{0}) || (tlife > int64_t{604800})))) {
    return std::nullopt;
  } else {
    const auto tkey = [&]() -> AlVal {
      if ((!al_truthy(tk_on)) || (!al_is_null(roots))) {
        return "";
      } else if (!(al_equal(tk_raw, ""))) {
        return al_hmac_sha256(tls_psk_ticket_key_32(tk_raw), al_cat("alien-tls13-server-scope-v2", bytes_u32_be(tlife), cert_der));
      } else {
        return sys_random_bytes(int64_t{32});
      }
    }();
    const auto alpn_list = tls_alpn_csv(alpn_s, int64_t{0}, nullptr);
    return make_tlsservercfg(
      tls_build_cert(al_list(cert_der)),
      al_if(al_eq(kind, al_sym("ed25519")), [&]() { return al_cat(key, ed25519_pubkey(key)); }, [&]() { return key; }),
      kind,
      alpn_list,
      roots,
      required,
      pref,
      groups,
      tkey,
      tlife,
      al_if(al_is_null(roots), [&]() { return ""; }, [&]() { return tls_build_cert_request(); }),
      tls_ee_cache(alpn_list)
    );
  }
}

/// A server key is a 32-byte Ed25519 seed or P-256 scalar, or an Ed25519 seed followed by its public key as
/// acr-tls-server-cfg-opts stores it, so each handshake signs with one scalar multiplication.
// local
[[nodiscard]] bool tls_server_key_ok(TLSServerCfg cfg) {
  const auto n = al_len(cfg.key);
  return ((n == int64_t{32}) || ((n == int64_t{64}) && al_eq(cfg.key_kind, al_sym("ed25519"))));
}

/// Run the TLS 1.3 server handshake with a parsed acr-tls-server-cfg-opts profile on an already
/// accepted socket the caller owns, so the accept loop never waits on a slow or silent client.
/// A nonnegative timeout-ms is shared by handshake reads and the ServerHello and encrypted flight writes.
/// With no handshake deadline (negative timeout-ms), each of those writes uses a 10 s timeout.
/// On failure the socket is closed and nil returned.
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<TLSConnection> acr_tls_accept_fd_opts(int64_t fd, TLSServerCfg cfg, int64_t timeout_ms) {
  return tls_server_hs(fd, cfg, tls_deadline(timeout_ms));
}

/// Choose the suite for a parsed ClientHello, or 0 to reject: the client's first supported suite (or the
/// configured one if offered), provided it offers this key's signature scheme and, when both sides list
/// ALPN protocols, at least one is shared (RFC 7301 no_application_protocol otherwise).
// local
[[nodiscard]] int64_t tls_server_pick(Tlshello hello, TLSServerCfg cfg) {
  const auto suites = al_at_c<2>(hello);
  const auto pref = cfg.cipher_pref;
  const auto cipher = [&]() -> AlVal {
    if (pref == int64_t{0}) {
      return al_head(suites);
    } else if (al_truthy(i64_member(pref, suites))) {
      return pref;
    } else {
      return int64_t{0};
    }
  }();
  const auto salpn = cfg.alpn;
  const auto calpn = al_at_c<3>(hello);
  if ((cipher == int64_t{0}) ||
    (!(al_truthy(tls_id_offered(al_at_c<4>(hello), int64_t{2}, tls_key_scheme(cfg.key_kind)))))) {
    return int64_t{0};
  } else if ((!al_is_null(salpn)) &&
    (!al_is_null(calpn)) &&
    al_equal(tls_alpn_select(salpn, calpn), "")) {
    return int64_t{0};
  } else {
    return cipher;
  }
}

/// Run the TLS 1.3 server handshake on an already-accepted socket the caller owns until it returns,
/// so the accept loop never blocks on a slow client. timeout-ms bounds the whole handshake; on failure
/// the socket is closed and nil returned.
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<TLSConnection> acr_tls_accept_fd(int64_t fd, std::string cert_der, std::string priv_seed, int64_t timeout_ms) {
  return tls_server_hs(fd, tls_server_cfg(cert_der, priv_seed), tls_deadline(timeout_ms));
}

/// Reassemble and validate ClientHello before deriving keys or writing the server flight. Picks the first
/// enabled group with a client share (or sends one HelloRetryRequest) and enforces RFC 8446 §4.2.11 PSK rules.
// local
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<TLSConnection> tls_server_hs(int64_t fd, TLSServerCfg cfg, int64_t deadline) {
  const auto rec = tls_read_hs(fd, deadline, "", "", tls_seq_zero(), "", int64_t{1}, false, "", int64_t{0});
  if (al_is_null(rec) ||
    (!(al_equal(al_at_c<1>(rec), ""))) ||
    (al_len(cfg.cert_msg) > int64_t{262144}) ||
    (!tls_server_key_ok(cfg))) {
    return tls_abort(fd);
  } else {
    const auto ch = al_at_c<0>(rec);
    const auto nb = al_at_c<3>(rec);
    const auto no = al_at_c<4>(rec);
    const auto hello = tls_parse_client_hello(ch);
    if (al_is_null(hello)) {
      return tls_abort(fd);
    } else {
      const auto cipher = tls_server_pick(hello, cfg);
      const auto kx = tls_group_with_share(hello, cfg.groups);
      const auto retry = al_if(al_is_null(kx), [&]() { return tls_group_supported(hello, cfg.groups); }, [&]() { return nullptr; });
      const auto rgroup = al_if(al_is_null(retry), [&]() { return int64_t{0}; }, [&]() { return al_head(retry); });
      if ((cipher == int64_t{0}) || (al_is_null(kx) && (rgroup == int64_t{0}))) {
        return tls_abort(fd);
      } else if (al_is_null(kx)) {
        return tls_server_retry(fd, cfg, deadline, ch, hello, cipher, rgroup, nb, no);
      } else {
        return tls_server_hello(fd, cfg, deadline, "", ch, hello, cipher, false, kx, nb, no);
      }
    }
  }
}

/// Send HelloRetryRequest for group (plus compatibility CCS), then require second ClientHello to carry its share.
// local
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<TLSConnection> tls_server_retry(int64_t fd, TLSServerCfg cfg, int64_t deadline, std::string ch1, Tlshello hello1, int64_t cipher, int64_t group, std::string rbuf, int64_t roff) {
  const auto sid = al_at_c<1>(hello1);
  const auto hrr = tls_build_hrr(sid, cipher, group);
  const auto sent = tls_write_server_plain(fd, deadline, hrr, (!(al_equal(sid, ""))));
  const auto rec = al_if(al_truthy(sent), [&]() { return tls_read_hs(fd, deadline, "", "", tls_seq_zero(), "", int64_t{1}, true, rbuf, roff); }, [&]() { return nullptr; });
  if (al_is_null(rec) || (!(al_equal(al_at_c<1>(rec), "")))) {
    return tls_abort(fd);
  } else {
    const auto ch2 = al_at_c<0>(rec);
    const auto hello = tls_parse_client_hello(ch2);
    if (al_is_null(hello)) {
      return tls_abort(fd);
    } else if (al_equal(tls_hello_share(hello, group), "") ||
      (!(al_equal(al_at_c<1>(hello), sid))) ||
      (tls_server_pick(hello, cfg) == int64_t{0}) ||
      (!(al_truthy(i64_member(cipher, al_at_c<2>(hello)))))) {
      return tls_abort(fd);
    } else {
      return tls_server_hello(
        fd,
        cfg,
        deadline,
        al_cat(al_bytes_byte(int64_t{254}), bytes_u24_be(tls_cipher_hash_len(cipher)), tls_th(cipher, ch1), hrr),
        ch2,
        hello,
        cipher,
        true,
        std::pair<int64_t, std::string>{group, tls_hello_share(hello, group)},
        al_at_c<3>(rec),
        al_at_c<4>(rec)
      );
    }
  }
}

/// Server (share . shared-secret) for (group . client-share): X25519 or X25519MLKEM768; nil on invalid share.
// local
[[nodiscard]] std::optional<std::pair<std::string, std::string>> tls_server_kex(std::pair<int64_t, std::string> kx, std::string priv, std::string kem_rnd) {
  if (al_head(kx) == tls_group_hybrid()) {
    return tls_kem_server_encaps(al_tail(kx), al_sub(kem_rnd, int64_t{0}, int64_t{32}), priv);
  } else {
    const auto shared = tls_shared_secret(priv, al_tail(kx));
    if (al_is_null(shared)) {
      return std::nullopt;
    } else {
      return al_cons(x25519_base(priv), shared);
    }
  }
}

/// Validate and select a PSK identity from ClientHello; nil for full handshake, (cons idx ticket) on match, idx<0 on bad binder.
// local
// effects: !io
[[nodiscard]] P tls_server_try_psk(TLSServerCfg cfg, std::string hrr_pfx, std::string ch, int64_t cipher, std::string alpn) {
  const P result = [&]() -> P {
    const auto tkey = cfg.ticket_key;
    if (al_equal(tkey, "")) {
      return nullptr;
    } else {
      const auto info = tls_ch_psk_info(ch);
      if ((!al_truthy(al_head(info))) || al_equal(al_tail(info), "")) {
        return nullptr;
      } else {
        const auto ch_psk = tls_psk_parse_ch_ext(ch, al_tail(info));
        if (al_is_null(ch_psk)) {
          return nullptr;
        } else {
          return tls_psk_select_identity(
            ch_psk,
            ch,
            hrr_pfx,
            tkey,
            cipher,
            alpn,
            cfg.require_client,
            x509_now_seconds()
          );
        }
      }
    }
  }();
  al_assert(al_truthy(pair(i64, tlsserverticket)), "ensures");
  return result;
}

/// Extend the transcript through EncryptedExtensions and the server identity messages, when not resuming.
/// Certificate and other static messages are cached in the profile. Nil when signing fails.
// local
// effects: !fs-ro
[[nodiscard]] std::optional<std::string> tls_server_auth_transcript(TLSServerCfg cfg, std::string tr, int64_t cipher, std::string alpn, bool resumed) {
  const auto ee = tls_ee_cache_get(cfg.ee_cache, alpn);
  if (resumed) {
    return al_cat(tr, ee);
  } else {
    const auto tr1 = al_cat(tr, ee, cfg.cert_request_msg, cfg.cert_msg);
    const auto cv = tls_build_cv(
      cfg.key,
      cfg.key_kind,
      tls_th(cipher, tr1),
      false,
      sys_random_bytes(int64_t{32})
    );
    if (al_is_null(cv)) {
      return std::nullopt;
    } else {
      return al_cat(tr1, cv);
    }
  }
}

/// Validate the PSK binder before sending ServerHello (+ CCS, unless already sent after HRR).
/// On full handshakes, write ServerHello before signing so client key exchange overlaps server signing;
/// on PSK resumptions (no signing), coalesce ServerHello + EncryptedExtensions + Finished into one socket write.
// local
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<TLSConnection> tls_server_hello(int64_t fd, TLSServerCfg cfg, int64_t deadline, std::string hrr_pfx, std::string ch, Tlshello hello, int64_t cipher, bool ccs_sent, std::pair<int64_t, std::string> kx, std::string rbuf, int64_t roff) {
  const auto rnd = tls_rand_set("", (al_head(kx) == tls_group_hybrid()));
  const auto ks = tls_server_kex(kx, al_at_c<0>(rnd), al_at_c<2>(rnd));
  const auto sid = al_at_c<1>(hello);
  if (al_is_null(ks)) {
    return tls_abort(fd);
  } else {
    const auto alpn = tls_alpn_select(cfg.alpn, al_at_c<3>(hello));
    const auto psk_sel = tls_server_try_psk(cfg, hrr_pfx, ch, cipher, alpn);
    const auto psk_idx = al_if(al_is_null(psk_sel), [&]() { return int64_t{-1}; }, [&]() { return al_head(psk_sel); });
    if ((!al_is_null(psk_sel)) && (psk_idx < int64_t{0})) {
      return tls_abort(fd);
    } else {
      const auto sh = tls_build_server_hello_psk(
        al_at_c<1>(rnd),
        al_head(kx),
        al_head(ks),
        sid,
        cipher,
        psk_idx
      );
      const auto sh_wire = tls_frame_server_plain(sh, ((!ccs_sent) && (!(al_equal(sid, "")))));
      if (al_is_null(sh_wire)) {
        return tls_abort(fd);
      } else if (!al_is_null(psk_sel)) {
        return tls_server_encrypted_flight(
          fd,
          cfg,
          deadline,
          al_cat(hrr_pfx, ch, sh),
          al_tail(ks),
          cipher,
          alpn,
          psk_sel,
          (*sh_wire),
          rbuf,
          roff
        );
      } else if (!(tls_write_server_flight(fd, deadline, (*sh_wire)))) {
        return tls_abort(fd);
      } else {
        return tls_server_encrypted_flight(
          fd,
          cfg,
          deadline,
          al_cat(hrr_pfx, ch, sh),
          al_tail(ks),
          cipher,
          alpn,
          std::nullopt,
          "",
          rbuf,
          roff
        );
      }
    }
  }
}

/// Seal the full or resumed flight before writing (coalescing sh-pfx on PSK resumption), then read the peer's flight.
/// Signing, sealing or a short write fails closed without retrying any encrypted sequence number.
// local
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<TLSConnection> tls_server_encrypted_flight(int64_t fd, TLSServerCfg cfg, int64_t deadline, std::string tr, std::string shared, int64_t cipher, std::string alpn, std::optional<std::pair<int64_t, Tlsserverticket>> psk_sel, std::string sh_pfx, std::string rbuf, int64_t roff) {
  const auto psk = al_if(al_is_null(psk_sel), [&]() { return ""; }, [&]() { return tlsserverticket_psk(al_tail(psk_sel)); });
  const auto hk = tls_psk_derive_hs_secrets(psk, shared, tls_th(cipher, tr), cipher);
  const auto auth = tls_server_auth_transcript(cfg, tr, cipher, alpn, (!al_is_null(psk_sel)));
  if (al_is_null(auth)) {
    return tls_abort(fd);
  } else {
    const auto tr_fin = al_cat(auth, tls_build_finished(al_get(hk, al_sym("s-hs")), tls_th(cipher, auth)));
    const auto wire0 = tls_seal_server_flight(hk, tr_fin, al_len(tr));
    const auto wire = [&]() -> AlVal {
      if (al_is_null(wire0)) {
        return nullptr;
      } else if (al_len(sh_pfx) == int64_t{0}) {
        return wire0;
      } else {
        return al_cat(sh_pfx, wire0);
      }
    }();
    if (al_is_null(wire) || (!(tls_write_server_flight(fd, deadline, wire)))) {
      return tls_abort(fd);
    } else if (al_is_null(psk_sel)) {
      return tls_server_read_fin(fd, cfg, hk, tr_fin, deadline, cipher, alpn, rbuf, roff);
    } else {
      return tls_server_client_fin(
        fd,
        cfg,
        hk,
        tr_fin,
        tr_fin,
        deadline,
        tls_seq_zero(),
        "",
        true,
        cipher,
        alpn,
        tlsserverticket_peer_cert(al_tail(psk_sel)),
        true,
        rbuf,
        roff
      );
    }
  }
}

/// Read the client's second flight. Without client authentication only Finished is expected; otherwise
/// Certificate comes first, and an empty one is accepted only when a client certificate is optional.
/// tr runs through server Finished and keys the application secrets.
// local
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<TLSConnection> tls_server_read_fin(int64_t fd, TLSServerCfg cfg, std::unordered_map<AlSym, std::string> hk, std::string tr, int64_t deadline, int64_t cipher, std::string alpn, std::string rbuf, int64_t roff) {
  if (al_is_null(cfg.client_roots)) {
    return tls_server_client_fin(
      fd,
      cfg,
      hk,
      tr,
      tr,
      deadline,
      tls_seq_zero(),
      "",
      true,
      cipher,
      alpn,
      "",
      false,
      rbuf,
      roff
    );
  } else {
    const auto cm = tls_read_hs(
      fd,
      deadline,
      al_narrow<std::string>(al_get(hk, al_sym("c-key"))),
      al_narrow<std::string>(al_get(hk, al_sym("c-iv"))),
      tls_seq_zero(),
      "",
      int64_t{11},
      true,
      rbuf,
      roff
    );
    if (al_is_null(cm)) {
      return tls_abort(fd);
    } else if (al_truthy(tls_empty_cert_msg(al_at_c<0>(cm)))) {
      if (al_truthy(cfg.require_client)) {
        return tls_abort(fd);
      } else {
        return tls_server_client_fin(
          fd,
          cfg,
          hk,
          tr,
          al_cat(tr, al_at_c<0>(cm)),
          deadline,
          al_at_c<2>(cm),
          al_at_c<1>(cm),
          false,
          cipher,
          alpn,
          "",
          false,
          al_at_c<3>(cm),
          al_at_c<4>(cm)
        );
      }
    } else {
      return tls_server_client_cert(fd, cfg, hk, tr, deadline, (*cm), cipher, alpn);
    }
  }
}

/// Authenticate a client Certificate: the chain must validate to a client root for clientAuth, then its
/// CertificateVerify must sign the transcript through that Certificate with the client context.
// local
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<TLSConnection> tls_server_client_cert(int64_t fd, TLSServerCfg cfg, std::unordered_map<AlSym, std::string> hk, std::string tr, int64_t deadline, TLSBufHs cm, int64_t cipher, std::string alpn) {
  const auto msg = al_at_c<0>(cm);
  const auto ders = tls_extract_cert_chain(msg);
  const auto chain = al_if((al_is_null(ders) || (al_len(ders) > tls_max_client_chain())), [&]() { return nullptr; }, [&]() { return x509_parse_list(ders, nullptr); });
  const auto trusted = ((!al_is_null(chain)) &&
    x509_validate_client_chain(chain, cfg.client_roots, x509_now_seconds()));
  if (!al_truthy(trusted)) {
    return tls_abort(fd);
  } else {
    const auto tr2 = al_cat(tr, msg);
    const auto cv = tls_read_hs(
      fd,
      deadline,
      al_narrow<std::string>(al_get(hk, al_sym("c-key"))),
      al_narrow<std::string>(al_get(hk, al_sym("c-iv"))),
      al_at_c<2>(cm),
      al_at_c<1>(cm),
      int64_t{15},
      false,
      al_at_c<3>(cm),
      al_at_c<4>(cm)
    );
    if (al_is_null(cv) ||
      (!(tls_verify_cv(
        al_at_c<0>(cv),
        x509certificate_public_key(al_head(chain)),
        tr2,
        true,
        cipher
      )))) {
      return tls_abort(fd);
    } else {
      return tls_server_client_fin(
        fd,
        cfg,
        hk,
        tr,
        al_cat(tr2, al_at_c<0>(cv)),
        deadline,
        al_at_c<2>(cv),
        al_at_c<1>(cv),
        false,
        cipher,
        alpn,
        al_head(ders),
        false,
        al_at_c<3>(cv),
        al_at_c<4>(cv)
      );
    }
  }
}

/// Emit an encrypted post-handshake NewSessionTicket (RFC 8446 §4.6.1) under server app keys when enabled.
// local
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<TLSConnection> tls_server_emit_ticket(TLSConnection conn, TLSServerCfg cfg, std::string rms, int64_t cipher, std::string alpn, std::string peer) {
  const auto tkey = cfg.ticket_key;
  if (al_equal(tkey, "")) {
    return conn;
  } else {
    const auto rnd = sys_random_bytes(int64_t{24});
    const auto tnonce = al_sub(rnd, int64_t{0}, int64_t{8});
    const auto age_add = bytes_u32be_at(rnd, int64_t{8});
    const auto nonce12 = al_sub(rnd, int64_t{12}, int64_t{24});
    const auto life = cfg.ticket_lifetime;
    const auto psk = tls_psk_from_nonce(rms, tnonce);
    const auto stkt = make_tlsserverticket(cipher, x509_now_seconds(), life, age_add, psk, alpn, peer);
    const auto blob = tls_psk_seal_server_ticket(tkey, nonce12, stkt);
    const auto nst = tls_psk_build_nst(life, age_add, tnonce, blob);
    const auto rec = tls_seal_tx(conn, int64_t{22}, nst);
    const auto ok = al_if(al_is_null(rec), [&]() { return nullptr; }, [&]() { return acr_tcp_write(conn.fd, rec, int64_t{10000}); });
    if (al_is_null(ok)) {
      return tls_abort_conn_bang(conn);
    } else {
      return tls_update_seq(conn, false, tls_seq_next(conn.s_seq));
    }
  }
}

/// Verify the reassembled client Finished over ftr (the transcript through the client's last message),
/// then derive application keys from tr (through server Finished) and emit NewSessionTicket if configured.
// local
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<TLSConnection> tls_server_client_fin(int64_t fd, TLSServerCfg cfg, std::unordered_map<AlSym, std::string> hk, std::string tr, std::string ftr, int64_t deadline, Word64 seq, std::string buf, bool allow_ccs, int64_t cipher, std::string alpn, std::string peer, bool resumed, std::string rbuf, int64_t roff) {
  const auto fin = tls_read_hs(
    fd,
    deadline,
    al_narrow<std::string>(al_get(hk, al_sym("c-key"))),
    al_narrow<std::string>(al_get(hk, al_sym("c-iv"))),
    seq,
    buf,
    int64_t{20},
    allow_ccs,
    rbuf,
    roff
  );
  if (al_is_null(fin) || (!(al_equal(al_at_c<1>(fin), "")))) {
    return tls_abort(fd);
  } else {
    const auto fin_hash = tls_th(cipher, ftr);
    if (!(al_truthy(tls_finished_ok(al_at_c<0>(fin), al_get(hk, al_sym("c-hs")), fin_hash)))) {
      return tls_abort(fd);
    } else {
      const auto hs = al_get(hk, al_sym("hs-secret"));
      const auto app_hash = al_if(al_eq(tr, ftr), [&]() { return fin_hash; }, [&]() { return tls_th(cipher, tr); });
      const auto ak = tls13_derive_app_secrets(hs, app_hash, cipher);
      const auto rms = tls_psk_resumption_master(hs, tls_th(cipher, al_cat(ftr, al_at_c<0>(fin))));
      const auto conn = tls_app_connection(
        fd,
        ak,
        false,
        cipher,
        alpn,
        peer,
        resumed,
        rms,
        al_at_c<3>(fin),
        al_at_c<4>(fin)
      );
      return tls_server_emit_ticket(conn, cfg, rms, cipher, alpn, peer);
    }
  }
}

/// Whether this side still owes the peer its own KeyUpdate.
// local
[[nodiscard]] bool tls_update_owed(TLSConnection c) {
  return al_truthy(c.meta.update_owed);
}

/// Copy the state with one direction's traffic secret, key, IV and sequence replaced.
// local
[[nodiscard]] TLSConnection tls_set_dir(TLSConnection c, bool client_dir, std::string secret, std::string key, std::string iv, Word64 seq, bool owed) {
  return make_tlsconnection(
    c.fd,
    c.client,
    al_if(client_dir, [&]() { return key; }, [&]() { return c.c_key; }),
    al_if(client_dir, [&]() { return iv; }, [&]() { return c.c_iv; }),
    al_if(client_dir, [&]() { return c.s_key; }, [&]() { return key; }),
    al_if(client_dir, [&]() { return c.s_iv; }, [&]() { return iv; }),
    al_if(client_dir, [&]() { return seq; }, [&]() { return c.c_seq; }),
    al_if(client_dir, [&]() { return c.s_seq; }, [&]() { return seq; }),
    al_if(client_dir, [&]() { return secret; }, [&]() { return c.c_secret; }),
    al_if(client_dir, [&]() { return c.s_secret; }, [&]() { return secret; }),
    tlsconnmeta_with_update_owed(c.meta, owed)
  );
}

/// Copy the state with one current direction's record sequence advanced.
// local
[[nodiscard]] TLSConnection tls_update_seq(TLSConnection c, bool client_dir, Word64 seq) {
  return tls_set_dir(
    c,
    client_dir,
    (client_dir ? al_str(c.c_secret) : al_str(c.s_secret)),
    (client_dir ? al_str(c.c_key) : al_str(c.s_key)),
    (client_dir ? al_str(c.c_iv) : al_str(c.s_iv)),
    seq,
    tls_update_owed(c)
  );
}

/// RFC 8446 7.2: replace one direction's traffic secret with its "traffic upd" successor under the suite hash,
/// restart its sequence at zero, and record whether this side now owes the peer a KeyUpdate.
/// When live SecretSlots are installed, derives next secret/key/IV SecretSlot -> SecretSlot and wipes old slots.
// local
[[nodiscard]] TLSConnection tls_rotate(TLSConnection c, bool client_dir, bool owed) {
  const auto m = c.meta;
  const auto ks = al_if(client_dir, [&]() { return m.c_key_slot; }, [&]() { return m.s_key_slot; });
  const auto ss = al_if(client_dir, [&]() { return m.c_sec_slot; }, [&]() { return m.s_sec_slot; });
  if (ss > int64_t{0}) {
    const auto nx = tls_slot_next_traffic(m.cipher, ss, ks);
    const auto m1 = tlsconnmeta_with_update_owed(m, owed);
    const auto m2 = [&]() -> AlVal {
      if (client_dir) {
        return tlsconnmeta_with_c_sec_slot(
          tlsconnmeta_with_c_key_slot(m1, al_at_c<1>(nx)),
          al_at_c<0>(nx)
        );
      } else {
        return tlsconnmeta_with_s_sec_slot(
          tlsconnmeta_with_s_key_slot(m1, al_at_c<1>(nx)),
          al_at_c<0>(nx)
        );
      }
    }();
    return make_tlsconnection(
      c.fd,
      c.client,
      al_if(client_dir, [&]() { return ""; }, [&]() { return c.c_key; }),
      al_if(client_dir, [&]() { return al_at_c<2>(nx); }, [&]() { return c.c_iv; }),
      al_if(client_dir, [&]() { return c.s_key; }, [&]() { return ""; }),
      al_if(client_dir, [&]() { return c.s_iv; }, [&]() { return al_at_c<2>(nx); }),
      al_if(client_dir, [&]() { return tls_seq_zero(); }, [&]() { return c.c_seq; }),
      al_if(client_dir, [&]() { return c.s_seq; }, [&]() { return tls_seq_zero(); }),
      al_if(client_dir, [&]() { return ""; }, [&]() { return c.c_secret; }),
      al_if(client_dir, [&]() { return c.s_secret; }, [&]() { return ""; }),
      m2
    );
  } else {
    const auto nx = tls_next_traffic(
      al_if(client_dir, [&]() { return c.c_secret; }, [&]() { return c.s_secret; }),
      al_if(client_dir, [&]() { return c.c_key; }, [&]() { return c.s_key; })
    );
    return tls_set_dir(
      c,
      client_dir,
      al_at_c<0>(nx),
      al_at_c<1>(nx),
      al_at_c<2>(nx),
      tls_seq_zero(),
      owed
    );
  }
}

/// This endpoint's write sequence (the client direction for a client).
// local
[[nodiscard]] Word64 tls_write_seq(TLSConnection c) {
  if (al_truthy(c.client)) {
    return c.c_seq;
  } else {
    return c.s_seq;
  }
}

/// Spend the complete original state before any key use, or the matching direction after duplex handoff.
/// No consumed epoch is rolled back, even if the operation does not return to its caller.
// local
// effects: !io
[[nodiscard]] std::optional<TLSConnection> tls_claim(TLSConnection c, int64_t dir, bool retire) {
  const auto m = c.meta;
  const auto e = m.epoch;
  const auto lane = m.lane;
  const auto next = [&]() -> AlVal {
    if (retire || (e == int64_t{1152921504606846975LL}) || (e == int64_t{-1152921504606846976LL})) {
      return int64_t{-1};
    } else if (lane == int64_t{1}) {
      return al_fx_sub(e, int64_t{1});
    } else {
      return al_fx_add(e, int64_t{1});
    }
  }();
  if (((!(lane == int64_t{0})) && (!(lane == dir))) ||
    (!(al_truthy(acr_tcp_owner_cas(c.fd, lane, e, next))))) {
    return std::nullopt;
  } else if ((!retire) && (next == int64_t{-1})) {
    return tls_abort_conn_bang(c);
  } else {
    return tlsconnection_with_meta(c, tlsconnmeta_with_epoch(m, next));
  }
}

/// Effective key-length tag for record budget checks (16 AES-128, 33 AES-256, 32 ChaCha20).
// local
[[nodiscard]] int64_t tls_dir_klen(TLSConnection c, bool client_dir) {
  const auto m = c.meta;
  const auto sl = al_if(client_dir, [&]() { return m.c_key_slot; }, [&]() { return m.s_key_slot; });
  if (sl > int64_t{0}) {
    return tls_slot_klen_tag(m.cipher);
  } else {
    return al_len(al_if(client_dir, [&]() { return c.c_key; }, [&]() { return c.s_key; }));
  }
}

/// Seal one record of content type ct under this endpoint's current transmit key and sequence (nil when exhausted).
// local
[[nodiscard]] std::optional<std::string> tls_seal_tx(TLSConnection c, int64_t ct, std::string body) {
  const auto client = c.client;
  const auto m = c.meta;
  const auto sl = al_if(al_truthy(client), [&]() { return m.c_key_slot; }, [&]() { return m.s_key_slot; });
  const auto seq = tls_write_seq(c);
  const auto iv = al_if(al_truthy(client), [&]() { return c.c_iv; }, [&]() { return c.s_iv; });
  if (tls_seq_count(seq) >= tls_record_limit(tls_dir_klen(c, al_truthy(client)), nullptr)) {
    return std::nullopt;
  } else if (sl > int64_t{0}) {
    return tls_seal_slot(m.cipher, sl, iv, seq, ct, body);
  } else {
    return tls_seal((al_truthy(client) ? al_str(c.c_key) : al_str(c.s_key)), iv, seq, ct, body);
  }
}

/// True once the next transmit record must be a KeyUpdate to keep the key within its RFC 8446 5.5 record budget.
// local
[[nodiscard]] bool tls_tx_at_limit(TLSConnection c) {
  return (tls_seq_count(tls_write_seq(c)) >= al_fx_sub(tls_record_limit(tls_dir_klen(c, al_truthy(c.client)), nullptr), int64_t{1}));
}

/// Seal a KeyUpdate under the current transmit key, then switch this side's sending keys (RFC 8446 4.6.3),
/// returning (next state . sealed record); sending it settles any owed update.
// local
[[nodiscard]] std::optional<std::pair<TLSConnection, std::string>> tls_seal_ku(TLSConnection c, bool request) {
  const auto rec = tls_seal_tx(
    c,
    int64_t{22},
    al_cat(al_bytes_byte(int64_t{24}), bytes_u24_be(int64_t{1}), al_bytes_byte((request ? int64_t{1} : int64_t{0})))
  );
  if (al_is_null(rec)) {
    return std::nullopt;
  } else {
    return al_cons(tls_rotate(c, al_truthy(c.client), false), rec);
  }
}

/// Flush the already sealed pending batch before deadline (absolute monotonic ns, or < 0 for the default
/// 10 s per-batch budget). ACR resumes short sends from the exact offset in this string; nil means the
/// offset is no longer available to TLS and this batch must never be retried.
// local
// effects: !io
[[nodiscard]] bool tls_flush(TLSConnection c, std::vector<std::string> acc, int64_t deadline) {
  return (al_list_empty(acc) ||
    al_truthy([&]() -> AlVal {
      const auto left = tls_ms_left(deadline);
      return al_and(
        (!(left == int64_t{0})),
        [&]() -> AlVal {
          return [&]() -> AlVal {
            const auto pending = al_if(al_list_empty(al_tail(acc)), [&]() { return al_head(acc); }, [&]() { return al_bytes_concat(al_reverse(acc)); });
            return al_equal(acr_tcp_write_opt(
              c.fd,
              pending,
              al_if((left < int64_t{0}), [&]() { return int64_t{10000}; }, [&]() { return left; })
            ), al_len(pending));
          }();
        }
      );
    }()));
}

/// Pure sealing step of acr-tls-write: seal any owed or budget KeyUpdate and then data from off in records of at
/// most 16 KiB, at most 4 records per batch, as (state off sealed-records-newest-first); nil once a sequence is
/// exhausted. Rotation happens before a key would protect its record budget, so no key exceeds it.
// local
[[nodiscard]] std::optional<std::tuple<TLSConnection, int64_t, std::vector<std::string>>> tls_seal_batch(TLSConnection c, std::string data, int64_t off, std::vector<std::string> acc, int64_t n) {
  if (n >= int64_t{4}) {
    return std::vector<AlVal>{c, off, acc};
  } else if (tls_update_owed(c) || ((off < al_len(data)) && tls_tx_at_limit(c))) {
    const auto ku = tls_seal_ku(c, false);
    if (al_is_null(ku)) {
      return std::nullopt;
    } else {
      return tls_seal_batch(
        al_head(ku),
        data,
        off,
        al_cons(al_tail(ku), acc),
        al_fx_add(n, int64_t{1})
      );
    }
  } else if (off < al_len(data)) {
    const auto end = tls_chunk_end(data, off);
    const auto rec = tls_seal_tx(c, int64_t{23}, al_sub(data, off, end));
    if (al_is_null(rec)) {
      return std::nullopt;
    } else {
      return tls_seal_batch(
        tls_update_seq(c, al_truthy(c.client), tls_seq_next(tls_write_seq(c))),
        data,
        end,
        al_cons(rec, acc),
        al_fx_add(n, int64_t{1})
      );
    }
  } else {
    return std::vector<AlVal>{c, off, acc};
  }
}

/// Seal and write batches until data is sent. The transmit lane is already claimed, so only this call can seal
/// these sequence numbers; a failed write is terminal (wiping all slots on c and any rotated successor before closing).
// local
// effects: !io
[[nodiscard]] std::optional<TLSConnection> tls_write_loop(TLSConnection c, std::string data, int64_t off, int64_t deadline) {
  const auto b = tls_seal_batch(c, data, off, {}, int64_t{0});
  if (al_is_null(b)) {
    return tls_abort_conn_bang(c);
  } else if (!(tls_flush(c, al_at_c<2>(b), deadline))) {
    (void)(tls_wipe_conn_slots_bang(al_at_c<0>(b)));
    return tls_abort_conn_bang(c);
  } else if (al_at_c<1>(b) >= al_len(data)) {
    return al_at_c<0>(b);
  } else {
    return tls_write_loop(al_at_c<0>(b), data, al_at_c<1>(b), deadline);
  }
}

/// Write application data, first sending any KeyUpdate the peer requested and rotating before a key reaches its
/// record limit (2^23 AES-128-GCM, 2^36 ChaCha20-Poly1305). Use only the returned state: nil for a stale or
/// handed-off state (the socket is left to its owner), and otherwise nil is terminal and closes the socket.
// effects: !io
[[nodiscard]] std::optional<TLSConnection> acr_tls_write(TLSConnection conn, std::string data) {
  const auto c = tls_claim(conn, int64_t{1}, false);
  if (al_is_null(c)) {
    return std::nullopt;
  } else {
    return tls_write_loop((*c), data, int64_t{0}, int64_t{-1});
  }
}

/// Write application data bounded by one absolute monotonic deadline (sys-time-ns / acr-monotonic-ns); a
/// deadline <= 0 or already reached fails closed instead of waiting indefinitely. Use only the returned state:
/// nil for a stale or handed-off state leaves the socket alone, otherwise nil is terminal and closes the socket.
// effects: !io
[[nodiscard]] std::optional<TLSConnection> acr_tls_write_deadline(TLSConnection conn, std::string data, int64_t deadline_ns) {
  const auto c = tls_claim(conn, int64_t{1}, false);
  if (al_is_null(c)) {
    return std::nullopt;
  } else if ((deadline_ns <= int64_t{0}) || (tls_ms_left(deadline_ns) == int64_t{0})) {
    return tls_abort_conn_bang((*c));
  } else {
    return tls_write_loop((*c), data, int64_t{0}, deadline_ns);
  }
}

/// Send a TLS 1.3 KeyUpdate and move to the next sending keys; request-peer asks the peer to update too.
/// Use only the returned state; nil as for acr-tls-write.
// effects: !io
[[nodiscard]] std::optional<TLSConnection> acr_tls_key_update(TLSConnection conn, bool request_peer) {
  const auto c = tls_claim(conn, int64_t{1}, false);
  if (al_is_null(c)) {
    return std::nullopt;
  } else {
    const auto ku = tls_seal_ku((*c), request_peer);
    if (al_is_null(ku)) {
      return tls_abort_conn_bang((*c));
    } else if (tls_flush((*c), std::vector<std::string>{al_tail(ku)}, int64_t{-1})) {
      return al_head(ku);
    } else {
      (void)(tls_wipe_conn_slots_bang(al_head(ku)));
      return tls_abort_conn_bang((*c));
    }
  }
}

/// Atomically retire both directions of the original socket owner. A stale handoff has no side effects.
// effects: !io
[[nodiscard]] std::optional<TLSConnection> acr_tls_handoff(TLSConnection conn) {
  return tls_claim(conn, int64_t{0}, true);
}

/// Consume the original state and create write-only and read-only owners for the WSS actor pair.
/// One CAS retires the original epoch and enables both lanes without losing buffered input or sequences.
/// Each lane receives strictly its own direction's SecretSlots (zeroing the peer lane's slots) so wipes never race.
// effects: !io
[[nodiscard]] std::optional<std::pair<TLSConnection, TLSConnection>> acr_tls_handoff_duplex(TLSConnection conn) {
  const auto m = conn.meta;
  if ((m.lane == int64_t{0}) &&
    al_truthy(acr_tcp_owner_cas(conn.fd, int64_t{0}, m.epoch, int64_t{-2}))) {
    const auto cli = conn.client;
    const auto m_tx0 = al_if(al_truthy(cli), [&]() { return tlsconnmeta_with_s_sec_slot(tlsconnmeta_with_s_key_slot(m, int64_t{0}), int64_t{0}); }, [&]() { return tlsconnmeta_with_c_sec_slot(tlsconnmeta_with_c_key_slot(m, int64_t{0}), int64_t{0}); });
    const auto m_rx0 = al_if(al_truthy(cli), [&]() { return tlsconnmeta_with_c_sec_slot(tlsconnmeta_with_c_key_slot(m, int64_t{0}), int64_t{0}); }, [&]() { return tlsconnmeta_with_s_sec_slot(tlsconnmeta_with_s_key_slot(m, int64_t{0}), int64_t{0}); });
    return al_cons(tlsconnection_with_meta(
      conn,
      tlsconnmeta_with_epoch(tlsconnmeta_with_lane(m_tx0, int64_t{1}), int64_t{-2})
    ), tlsconnection_with_meta(
      conn,
      tlsconnmeta_with_update_owed(
        tlsconnmeta_with_epoch(tlsconnmeta_with_lane(m_rx0, int64_t{2}), int64_t{0}),
        nullptr
      )
    ));
  } else {
    return std::nullopt;
  }
}

/// Whether a record with sequence seq may still be opened under receive key rkey (RFC 8446 5.5 receive budget).
// local
[[nodiscard]] bool tls_rx_budget_ok(Word64 seq, std::string rkey) {
  return (al_truthy(tls_seq_ok(seq)) && (tls_seq_count(seq) < tls_record_limit(al_len(rkey), true)));
}

/// One record short of the AES-128-GCM budget, a write seals a KeyUpdate under the old key before any data and the
/// data at sequence 0 of the rotated key; one record earlier nothing rotates. ChaCha20 rotates only at 2^36 - 1,
/// and a receive sequence at its budget is refused.
// local
[[nodiscard]] bool tls_limit_self_check() {
  const auto k = zero_bytes(int64_t{16});
  const auto iv = zero_bytes(int64_t{12});
  const auto sec = zero_bytes(int64_t{32});
  const auto lim = tls_record_limit(int64_t{16}, nullptr);
  const auto seq = make_word64(int64_t{0}, al_fx_sub(lim, int64_t{1}));
  const auto conn = make_tlsconnection(
    int64_t{-1},
    true,
    k,
    iv,
    k,
    iv,
    seq,
    tls_seq_zero(),
    sec,
    sec,
    make_tlsconnmeta(
      nullptr,
      int64_t{4865},
      "",
      "",
      "",
      int64_t{0},
      int64_t{0},
      int64_t{0},
      nullptr,
      "",
      "",
      "",
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0}
    )
  );
  const auto b = tls_seal_batch(conn, "hi", int64_t{0}, {}, int64_t{0});
  const auto recs = al_if(al_is_null(b), [&]() { return nullptr; }, [&]() { return al_reverse(al_at_c<2>(b)); });
  const auto ku = [&]() -> AlVal {
    if (al_is_null(recs)) {
      return nullptr;
    } else {
      return tls_aead_decrypt(
        k,
        tls_nonce(iv, seq),
        al_sub(al_head(recs), int64_t{0}, int64_t{5}),
        al_sub(al_head(recs), int64_t{5}, al_len(al_head(recs)))
      );
    }
  }();
  const auto b2 = tls_seal_batch(
    tls_update_seq(conn, true, make_word64(int64_t{0}, al_fx_sub(lim, int64_t{2}))),
    "hi",
    int64_t{0},
    {},
    int64_t{0}
  );
  const auto ck = zero_bytes(int64_t{32});
  const auto cc = make_tlsconnection(
    int64_t{-1},
    true,
    ck,
    iv,
    ck,
    iv,
    make_word64(int64_t{15}, int64_t{4294967294LL}),
    tls_seq_zero(),
    sec,
    sec,
    make_tlsconnmeta(
      nullptr,
      int64_t{4867},
      "",
      "",
      "",
      int64_t{0},
      int64_t{0},
      int64_t{0},
      nullptr,
      "",
      "",
      "",
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0}
    )
  );
  return ((!al_is_null(b)) &&
    (al_len(recs) == int64_t{2}) &&
    al_equal(ku, al_cat(al_bytes_byte(int64_t{24}), bytes_u24_be(int64_t{1}), al_bytes_byte(int64_t{0}), al_bytes_byte(int64_t{22}))) &&
    al_equal(al_at_c<0>(b).c_secret, hkdf_expand_label(sec, "traffic upd", "", int64_t{32})) &&
    al_equal(word64_be(al_at_c<0>(b).c_seq), word64_be(make_word64(int64_t{0}, int64_t{1}))) &&
    (!al_is_null(b2)) &&
    (al_len(al_at_c<2>(b2)) == int64_t{1}) &&
    tls_scrubbed_p(acr_tls_scrub(conn)) &&
    (!tls_tx_at_limit(cc)) &&
    tls_tx_at_limit(tls_update_seq(cc, true, make_word64(int64_t{15}, int64_t{4294967295LL}))) &&
    tls_rx_budget_ok(
      make_word64(int64_t{0}, al_fx_sub(tls_record_limit(int64_t{16}, true), int64_t{1})),
      k
    ) &&
    (!(tls_rx_budget_ok(make_word64(int64_t{0}, tls_record_limit(int64_t{16}, true)), k))) &&
    (!(tls_rx_budget_ok(make_word64(int64_t{16}, int64_t{0}), ck))));
}

/// Ciphertext already read past the last record of conn (to carry into a split reader after acr-tls-handoff).
[[nodiscard]] std::string acr_tls_read_ahead(TLSConnection conn) {
  const auto m = conn.meta;
  const auto b = m.rbuf;
  return al_sub(b, m.roff, al_len(b));
}

/// RFC 8446 5.5 per-key record budget for a key of key-len bytes: the transmit rotation point (rx nil) or the
/// receive rejection point (rx t), shared with the split-direction actors of lib/acr_grpc_tls.aln.
[[nodiscard]] int64_t acr_tls_record_limit(int64_t key_len, bool rx) {
  return tls_record_limit(key_len, rx);
}

/// Capture a validated NewSessionTicket into client connection metadata (rejecting lifetime > 604800).
// local
[[nodiscard]] std::optional<TLSConnection> tls_ph_capture_ticket(TLSConnection c, std::string m, int64_t now_ns) {
  if (!al_truthy(tls_ticket_ok(m))) {
    return std::nullopt;
  } else {
    const auto life = bytes_u32be_at(m, int64_t{4});
    if (life > tls_psk_max_lifetime()) {
      return std::nullopt;
    } else {
      const auto meta = c.meta;
      const auto rms = meta.res_secret;
      const auto recv_sec = tls_anchored_now_sec(meta.ticket_epoch, meta.ticket_base_ns, now_ns);
      if (al_equal(rms, "") || (recv_sec <= int64_t{0})) {
        return c;
      } else {
        const auto tkt = tls_psk_parse_nst(m, rms, meta.cipher, meta.alpn, meta.peer_cert, recv_sec);
        if (al_is_null(tkt)) {
          return c;
        } else {
          return tlsconnection_with_meta(
            c,
            tlsconnmeta_with_ticket(
              meta,
              al_cat(meta.ticket_scope, tls_psk_encode_client_ticket(tkt))
            )
          );
        }
      }
    }
  }
}

/// Apply complete post-handshake messages in order. A KeyUpdate must be the last message of its record
/// with nothing held (it changes keys); NewSessionTicket is validated and captured for PSK resumption.
// local
[[nodiscard]] std::optional<TLSConnection> tls_ph_apply(TLSConnection c, std::vector<std::string> msgs, bool aligned, int64_t now_ns) {
  if (al_list_empty(msgs)) {
    return c;
  } else {
    const auto m = al_head(msgs);
    if (al_at_c<0>(m) == int64_t{4}) {
      const auto c1 = tls_ph_capture_ticket(c, m, now_ns);
      if (al_is_null(c1)) {
        return std::nullopt;
      } else {
        return tls_ph_apply((*c1), al_tail(msgs), aligned, now_ns);
      }
    } else if ((al_at_c<0>(m) == int64_t{24}) &&
      aligned &&
      al_list_empty(al_tail(msgs)) &&
      (al_at_c<4>(m) <= int64_t{1})) {
      return tls_rotate(
        c,
        (!al_truthy(c.client)),
        (tls_update_owed(c) || (al_at_c<4>(m) == int64_t{1}))
      );
    } else {
      return std::nullopt;
    }
  }
}

/// Consume application records, authenticated warning close_notify, NewSessionTicket and KeyUpdate;
/// reject invalid alert levels and other alerts. One call shares a single deadline and accepts at most
/// budget post-handshake records, so ticket or KeyUpdate floods cannot pin it.
// local
// effects: (!io !e)
template <typename R = AlVal>
[[nodiscard]] std::optional<std::pair<TLSConnection, R>> tls_read_loop(TLSConnection conn, int64_t deadline, std::vector<std::string> pend, int64_t have, int64_t want, int64_t budget, std::function<bool()> notify) {
  const auto client = conn.client;
  const auto m = conn.meta;
  const auto seq = al_if(al_truthy(client), [&]() { return conn.s_seq; }, [&]() { return conn.c_seq; });
  const auto rslot = al_if(al_truthy(client), [&]() { return m.s_key_slot; }, [&]() { return m.c_key_slot; });
  const auto rkey = al_if(al_truthy(client), [&]() { return conn.s_key; }, [&]() { return conn.c_key; });
  const auto rklen = tls_dir_klen(conn, (!al_truthy(client)));
  if ((budget <= int64_t{0}) ||
    (!(al_truthy(tls_seq_ok(seq)) && (tls_seq_count(seq) < tls_record_limit(rklen, true))))) {
    return std::nullopt;
  } else {
    const auto rr = tls_buf_record(conn.fd, m.rbuf, m.roff, deadline);
    const auto rec = al_if(al_is_null(rr), [&]() { return nullptr; }, [&]() { return al_at_c<0>(rr); });
    const auto riv = al_if(al_truthy(client), [&]() { return conn.s_iv; }, [&]() { return conn.c_iv; });
    const auto dec = [&]() -> AlVal {
      if (al_is_null(rec)) {
        return nullptr;
      } else if (rslot > int64_t{0}) {
        return tls_decrypt_record_slot(rec, m.cipher, rslot, riv, seq);
      } else {
        return tls_decrypt_record(rec, rkey, riv, seq);
      }
    }();
    if (al_is_null(dec)) {
      return std::nullopt;
    } else {
      const auto ct = al_head(dec);
      const auto body = al_tail(dec);
      const auto c1 = tls_update_seq(conn, (!al_truthy(client)), tls_seq_next(seq));
      const auto m1 = tlsconnmeta_with_rbuf(
        c1.meta,
        al_if(al_is_null(rr), [&]() { return ""; }, [&]() { return al_at_c<1>(rr); })
      );
      const auto next = tlsconnection_with_meta(
        c1,
        tlsconnmeta_with_roff(
          m1,
          al_if(al_is_null(rr), [&]() { return int64_t{0}; }, [&]() { return al_at_c<2>(rr); })
        )
      );
      if (ct == int64_t{22}) {
        const auto sp = tls_ph_split(body, int64_t{0}, pend, have, want, nullptr, client);
        if (al_is_null(sp)) {
          return std::nullopt;
        } else {
          const auto c2 = tls_ph_apply(next, al_at_c<0>(sp), (al_at_c<2>(sp) == int64_t{0}), al_sys_time_ns());
          if (al_is_null(c2)) {
            return std::nullopt;
          } else {
            const auto m2 = c2.meta;
            const auto signal = al_and((m2.lane == int64_t{2}), [&]() -> AlVal { return m2.update_owed; });
            const auto ready = al_if(al_truthy(signal), [&]() { return tlsconnection_with_meta(c2, tlsconnmeta_with_update_owed(m2, nullptr)); }, [&]() { return c2; });
            if (al_truthy(signal) && (!al_truthy(notify()))) {
              (void)(tls_wipe_conn_slots_bang(ready));
              return std::nullopt;
            } else {
              const auto res = tls_read_loop(
                ready,
                deadline,
                al_at_c<1>(sp),
                al_at_c<2>(sp),
                al_at_c<3>(sp),
                al_fx_sub(budget, int64_t{1}),
                notify
              );
              if (al_is_null(res)) {
                (void)(tls_wipe_conn_slots_bang(ready));
                return std::nullopt;
              } else {
                return al_narrow<std::optional<std::pair<TLSConnection, R>>>(res);
              }
            }
          }
        }
      } else if (!(have == int64_t{0})) {
        return std::nullopt;
      } else if ((ct == int64_t{23}) ||
        ((ct == int64_t{21}) &&
          (al_len(body) == int64_t{2}) &&
          (al_at_c<0>(body) == int64_t{1}) &&
          (al_at_c<1>(body) == int64_t{0}))) {
        if ((!(ct == int64_t{23})) && (next.meta.lane == int64_t{2})) {
          (void)(tls_wipe_conn_slots_bang(next));
        }
        return al_cons(next, al_if((ct == int64_t{23}), [&]() { return body; }, [&]() { return al_sym("eof"); }));
      } else {
        return std::nullopt;
      }
    }
  }
}

/// Join socket reads (newest first in acc) until have reaches need, sharing one deadline; nil on EOF, error or
/// timeout (acr-tls-read's nil is terminal, so bytes read before it are dropped as the exact reader dropped them).
/// A read asks for 4 KiB, the runtime's stack-buffer size, or for the missing bytes plus 4 KiB.
// local
// effects: !io
[[nodiscard]] std::optional<std::string> tls_fill_loop(int64_t fd, int64_t have, int64_t need, int64_t deadline, std::vector<std::string> acc) {
  if (have >= need) {
    if (al_list_empty(al_tail(acc))) {
      return al_head(acc);
    } else {
      return al_bytes_concat(al_reverse(acc));
    }
  } else {
    const auto miss = al_fx_sub(need, have);
    const auto c = acr_tcp_read_opt(
      fd,
      al_if((miss > int64_t{4096}), [&]() { return al_fx_add(miss, int64_t{4096}); }, [&]() { return int64_t{4096}; }),
      tls_ms_left(deadline)
    );
    if (al_is_null(c) || (al_len(c) == int64_t{0})) {
      return std::nullopt;
    } else {
      return tls_fill_loop(fd, al_fx_add(have, al_len(c)), need, deadline, al_cons(c, acc));
    }
  }
}

/// Read-ahead buffer buf extended to at least need bytes.
// local
// effects: !io
[[nodiscard]] std::optional<std::string> tls_fill(int64_t fd, std::string buf, int64_t need, int64_t deadline) {
  if (al_len(buf) >= need) {
    return buf;
  } else if (al_len(buf) == int64_t{0}) {
    return tls_fill_loop(fd, int64_t{0}, need, deadline, {});
  } else {
    return tls_fill_loop(fd, al_len(buf), need, deadline, std::vector<std::string>{buf});
  }
}

/// The read-ahead bytes buf[off..] extended to at least need bytes (from offset 0 once anything is read).
// local
// effects: !io
[[nodiscard]] std::optional<std::string> tls_fill_at(int64_t fd, std::string buf, int64_t off, int64_t need, int64_t deadline) {
  return tls_fill(
    fd,
    ((off == int64_t{0}) ? al_str(buf) : al_str(al_sub(buf, off, al_len(buf)))),
    need,
    deadline
  );
}

/// Slice one bounded record out of the read-ahead bytes buf[off..], reading only what is missing, and return it with
/// the buffer and offset of the bytes after it: queued small records cost one socket read between them instead of
/// two per record, and slicing never copies the unread tail.
// local
// effects: !io
[[nodiscard]] P tls_buf_record(int64_t fd, std::string buf, int64_t off, int64_t deadline) {
  const P result = [&]() -> P {
    const auto ok5 = (al_fx_sub(al_len(buf), off) >= int64_t{5});
    const auto b0 = al_if(al_truthy(ok5), [&]() { return buf; }, [&]() { return tls_fill_at(fd, buf, off, int64_t{5}, deadline); });
    const std::string b = (al_is_null(b0) ? al_str("") : al_str(b0));
    const auto o = (al_truthy(ok5) ? off : int64_t{0});
    const auto hdr = al_if(al_is_null(b0), [&]() { return ""; }, [&]() { return al_sub(b, o, al_fx_add(o, int64_t{5})); });
    if (!al_truthy(tls_record_header_ok(hdr))) {
      return nullptr;
    } else {
      const auto n = al_fx_add(int64_t{5}, u16_be_at(hdr, int64_t{3}));
      const auto okb = (al_fx_sub(al_len(b), o) >= n);
      const auto all = al_if(al_truthy(okb), [&]() { return b; }, [&]() { return tls_fill_at(fd, b, o, n, deadline); });
      const auto o2 = al_if(al_truthy(okb), [&]() { return o; }, [&]() { return int64_t{0}; });
      const auto end = al_fx_add(o2, n);
      if (al_is_null(all)) {
        return nullptr;
      } else if (end == al_len(all)) {
        return std::vector<AlVal>{
          std::vector<AlVal>{al_at_c<0>(hdr), hdr, al_sub(all, al_fx_add(o2, int64_t{5}), end)},
          "",
          int64_t{0},
        };
      } else {
        return std::vector<AlVal>{
          std::vector<AlVal>{al_at_c<0>(hdr), hdr, al_sub(all, al_fx_add(o2, int64_t{5}), end)},
          all,
          end,
        };
      }
    }
  }();
  al_assert(al_truthy(tuple(tlsrecord, str, i64)), "ensures");
  return result;
}

/// Coalesced and fragmented NewSessionTicket/KeyUpdate records reassemble; a KeyUpdate that is not last in
/// its record, an unknown request value, a server-bound ticket or an unexpected type are all rejected.
// local
[[nodiscard]] bool tls_post_hs_self_check() {
  const auto sec = zero_bytes(int64_t{32});
  const auto iv = zero_bytes(int64_t{12});
  const auto conn = make_tlsconnection(
    int64_t{-1},
    true,
    sec,
    iv,
    sec,
    iv,
    tls_seq_zero(),
    make_word64(int64_t{0}, int64_t{7}),
    sec,
    sec,
    make_tlsconnmeta(
      nullptr,
      int64_t{4867},
      "",
      "",
      "",
      int64_t{0},
      int64_t{0},
      int64_t{0},
      nullptr,
      "",
      "",
      "",
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0}
    )
  );
  const auto ku = al_cat(al_bytes_byte(int64_t{24}), bytes_u24_be(int64_t{1}), al_bytes_byte(int64_t{1}));
  const auto nst = al_cat(al_bytes_byte(int64_t{4}), bytes_u24_be(int64_t{15}), bytes_u32_be(int64_t{3600}), bytes_u32_be(int64_t{0}), al_bytes_byte(int64_t{1}), "a", bytes_u16_be(int64_t{1}), "b", bytes_u16_be(int64_t{0}));
  const auto both = tls_ph_split(
    al_cat(nst, ku),
    int64_t{0},
    nullptr,
    int64_t{0},
    int64_t{-1},
    nullptr,
    true
  );
  const auto rot = al_if(al_is_null(both), [&]() { return nullptr; }, [&]() { return tls_ph_apply(conn, al_at_c<0>(both), (al_at_c<2>(both) == int64_t{0}), int64_t{0}); });
  const auto half = tls_ph_split(
    al_sub(ku, int64_t{0}, int64_t{2}),
    int64_t{0},
    nullptr,
    int64_t{0},
    int64_t{-1},
    nullptr,
    true
  );
  const auto rest = [&]() -> AlVal {
    if (al_is_null(half)) {
      return nullptr;
    } else {
      return tls_ph_split(
        al_sub(ku, int64_t{2}, int64_t{5}),
        int64_t{0},
        al_at_c<1>(half),
        al_at_c<2>(half),
        al_at_c<3>(half),
        nullptr,
        true
      );
    }
  }();
  const auto late = tls_ph_split(
    al_cat(ku, nst),
    int64_t{0},
    nullptr,
    int64_t{0},
    int64_t{-1},
    nullptr,
    true
  );
  const auto anc = tls_client_install_ticket_context(
    make_tlsconnection(
      int64_t{-1},
      true,
      sec,
      iv,
      sec,
      iv,
      tls_seq_zero(),
      tls_seq_zero(),
      sec,
      sec,
      make_tlsconnmeta(
        nullptr,
        int64_t{4867},
        "",
        "",
        "",
        int64_t{0},
        int64_t{0},
        int64_t{0},
        nullptr,
        sec,
        "",
        "",
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0}
      )
    ),
    sec,
    int64_t{1796577727},
    int64_t{27842997000000LL}
  );
  const auto cap0 = tls_ph_apply(anc, std::vector<std::string>{nst}, true, int64_t{27843017000000LL});
  const auto tkt0 = al_if(al_is_null(cap0), [&]() { return ""; }, [&]() { return acr_tls_take_ticket((*cap0)); });
  const auto cap1 = tls_ph_apply(anc, std::vector<std::string>{nst}, true, int64_t{27844017000000LL});
  const auto tkt1 = al_if(al_is_null(cap1), [&]() { return ""; }, [&]() { return acr_tls_take_ticket((*cap1)); });
  return ((!al_is_null(rot)) &&
    tls_update_owed(rot) &&
    al_equal(rot.s_secret, hkdf_expand_label(sec, "traffic upd", "", int64_t{32})) &&
    al_equal(word64_be(rot.s_seq), word64_be(tls_seq_zero())) &&
    al_equal(rot.c_secret, sec) &&
    (al_len(tkt0) > int64_t{32}) &&
    (!(al_is_null(tls_psk_decode_client_ticket(
      al_sub(tkt0, int64_t{32}, al_len(tkt0)),
      int64_t{1796577727}
    )))) &&
    (al_len(tkt1) > int64_t{32}) &&
    al_is_null(tls_psk_decode_client_ticket(
      al_sub(tkt1, int64_t{32}, al_len(tkt1)),
      int64_t{1796577727}
    )) &&
    (!(al_is_null(tls_psk_decode_client_ticket(
      al_sub(tkt1, int64_t{32}, al_len(tkt1)),
      int64_t{1796577728}
    )))) &&
    (!al_is_null(half)) &&
    al_is_null(al_at_c<0>(half)) &&
    (al_at_c<2>(half) == int64_t{2}) &&
    (!al_is_null(rest)) &&
    (al_len(al_at_c<0>(rest)) == int64_t{1}) &&
    (al_at_c<2>(rest) == int64_t{0}) &&
    (!al_is_null(late)) &&
    al_is_null(tls_ph_apply(conn, al_at_c<0>(late), true, int64_t{0})) &&
    al_is_null(tls_ph_apply(
      conn,
      std::vector<std::string>{al_cat(al_bytes_byte(int64_t{24}), bytes_u24_be(int64_t{1}), al_bytes_byte(int64_t{2}))},
      true,
      int64_t{0}
    )) &&
    al_is_null(tls_ph_split(nst, int64_t{0}, nullptr, int64_t{0}, int64_t{-1}, nullptr, nullptr)) &&
    al_is_null(tls_ph_split(
      al_cat(al_bytes_byte(int64_t{13}), bytes_u24_be(int64_t{1}), al_bytes_byte(int64_t{0})),
      int64_t{0},
      nullptr,
      int64_t{0},
      int64_t{-1},
      nullptr,
      true
    )) &&
    al_is_null(tls_ph_split(
      al_cat(al_bytes_byte(int64_t{24}), bytes_u24_be(int64_t{2}), bytes_u16_be(int64_t{0})),
      int64_t{0},
      nullptr,
      int64_t{0},
      int64_t{-1},
      nullptr,
      true
    )));
}

/// Spend the RX state before opening records. Failed claimed reads wipe slots & close; rejected claims leave socket alone.
// local
// effects: (!io !e)
template <typename R = AlVal>
[[nodiscard]] std::optional<std::pair<TLSConnection, R>> tls_read_owned(TLSConnection conn, int64_t timeout_ms, std::function<bool()> notify) {
  const auto c = tls_claim(conn, int64_t{2}, false);
  if (al_is_null(c)) {
    return std::nullopt;
  } else {
    const auto result = tls_read_loop(
      (*c),
      tls_deadline(timeout_ms),
      {},
      int64_t{0},
      int64_t{-1},
      int64_t{32},
      notify
    );
    if (al_is_null(result)) {
      return tls_abort_conn_bang((*c));
    } else {
      return al_narrow<std::optional<std::pair<TLSConnection, R>>>(result);
    }
  }
}

/// Read application data or authenticated close_notify ('eof), handling KeyUpdate and tickets.
/// Unsplittable or stale state leaves the socket untouched; a claimed failed read closes it.
// effects: !io
template <typename R = AlVal>
[[nodiscard]] std::optional<std::pair<TLSConnection, R>> acr_tls_read(TLSConnection conn, int64_t timeout_ms) {
  if (conn.meta.lane == int64_t{0}) {
    return tls_read_owned(
      conn,
      timeout_ms,
      [=]() -> AlVal {
        return true;
      }
    );
  } else {
    return std::nullopt;
  }
}

/// Read only from a duplex RX owner, notifying the writer as soon as an authenticated update is requested.
// effects: (!io !e)
template <typename R = AlVal>
[[nodiscard]] std::optional<std::pair<TLSConnection, R>> acr_tls_read_duplex(TLSConnection conn, int64_t timeout_ms, std::function<bool()> notify) {
  if (conn.meta.lane == int64_t{2}) {
    return tls_read_owned(conn, timeout_ms, notify);
  } else {
    return std::nullopt;
  }
}

/// Seal and flush the terminal alert from a state whose epoch has already been retired.
// local
// effects: !io
[[nodiscard]] bool tls_send_close(TLSConnection c) {
  const auto rec = tls_seal_tx(c, int64_t{21}, bytes_u16_be(int64_t{256}));
  return ((!al_is_null(rec)) && tls_flush(c, std::vector<std::string>{rec}, int64_t{-1}));
}

/// Wipe all live SecretSlots on conn (idempotent no-op for already-wiped or 0 slots).
// local
[[nodiscard]] bool tls_wipe_conn_slots_bang(TLSConnection c) {
  const auto m = c.meta;
  return al_truthy(tls_slot_wipe_all_bang(m.c_key_slot, m.s_key_slot, m.c_sec_slot, m.s_sec_slot));
}

/// Wipe all live SecretSlots on conn and abort the underlying socket, returning nil.
// local
// effects: !io
template <typename A>
[[nodiscard]] std::optional<A> tls_abort_conn_bang(TLSConnection c) {
  (void)(tls_wipe_conn_slots_bang(c));
  return tls_abort(c.fd);
}

/// Export cipher and live SecretSlot handles #(cipher c-key-slot s-key-slot c-sec-slot s-sec-slot) for acr_grpc_tls.
[[nodiscard]] std::tuple<int64_t, int64_t, int64_t, int64_t, int64_t> acr_tls_dir_slots(TLSConnection conn) {
  const auto m = conn.meta;
  return std::make_tuple(m.cipher, m.c_key_slot, m.s_key_slot, m.c_sec_slot, m.s_sec_slot);
}

/// Wipe all live SecretSlots on c1 only when a rotation allocated distinct slot handles from c0.
// local
[[nodiscard]] bool tls_wipe_if_rotated_bang(TLSConnection c1, TLSConnection c0) {
  const auto m1 = c1.meta;
  const auto m0 = c0.meta;
  if ((m1.c_key_slot == m0.c_key_slot) &&
    (m1.s_key_slot == m0.s_key_slot) &&
    (m1.c_sec_slot == m0.c_sec_slot) &&
    (m1.s_sec_slot == m0.s_sec_slot)) {
    return true;
  } else {
    return tls_wipe_conn_slots_bang(c1);
  }
}

/// Seal and write data batches, coalescing close_notify into the final socket write, then wipe all live SecretSlots.
// local
// effects: !io
[[nodiscard]] bool tls_write_close_loop(TLSConnection c, std::string data, int64_t off) {
  const auto b = tls_seal_batch(c, data, off, {}, int64_t{0});
  if (al_is_null(b)) {
    (void)(tls_abort_conn_bang(c));
    return false;
  } else {
    const auto c1 = al_at_c<0>(b);
    const auto next_off = al_at_c<1>(b);
    const auto recs = al_at_c<2>(b);
    if (next_off < al_len(data)) {
      if (tls_flush(c, recs, int64_t{-1})) {
        return tls_write_close_loop(c1, data, next_off);
      } else {
        (void)(tls_wipe_if_rotated_bang(c1, c));
        (void)(tls_abort_conn_bang(c));
        return false;
      }
    } else {
      const auto rot = tls_tx_at_limit(c1);
      const auto ku = al_if(al_truthy(rot), [&]() { return tls_seal_ku(c1, false); }, [&]() { return nullptr; });
      const auto c3 = [&]() -> AlVal {
        if (al_truthy(rot)) {
          if (al_is_null(ku)) {
            return nullptr;
          } else {
            return al_head(ku);
          }
        } else {
          return c1;
        }
      }();
      const auto recs1 = [&]() -> AlVal {
        if (al_truthy(rot)) {
          if (al_is_null(ku)) {
            return nullptr;
          } else {
            return al_cons(al_tail(ku), recs);
          }
        } else {
          return recs;
        }
      }();
      const auto cn = al_if(al_is_null(c3), [&]() { return nullptr; }, [&]() { return tls_seal_tx(c3, int64_t{21}, bytes_u16_be(int64_t{256})); });
      const auto ok = ((!al_is_null(cn)) && tls_flush(c, al_cons(cn, recs1), int64_t{-1}));
      (void)(tls_wipe_conn_slots_bang(c));
      (void)(tls_wipe_if_rotated_bang(c1, c));
      if (al_truthy(rot) && (!al_is_null(c3))) {
        (void)(tls_wipe_if_rotated_bang(c3, c1));
      }
      if (al_truthy(ok)) {
        return true;
      } else {
        (void)(tls_abort(c.fd));
        return false;
      }
    }
  }
}

/// Atomically retire TLS state, write data and close_notify in one flush, and deterministically wipe all SecretSlots.
/// Returns nil without touching the socket if conn was already spent by a stream or handoff.
// effects: !io
[[nodiscard]] bool acr_tls_write_and_close_notify(TLSConnection conn, std::string data) {
  const auto c = tls_claim(conn, int64_t{1}, true);
  if (al_is_null(c)) {
    return false;
  } else {
    return tls_write_close_loop((*c), data, int64_t{0});
  }
}

/// Consume TLS state, send close_notify, and deterministically wipe all live SecretSlots.
// effects: !io
[[nodiscard]] bool acr_tls_close_notify(TLSConnection conn) {
  const auto c = tls_claim(conn, int64_t{1}, true);
  if (al_is_null(c)) {
    return false;
  } else {
    const auto ok = tls_send_close((*c));
    (void)(tls_wipe_conn_slots_bang((*c)));
    if (al_truthy(ok)) {
      return true;
    } else {
      (void)(tls_abort(c.fd));
      return false;
    }
  }
}

/// Consume the live state, send close_notify when possible, wipe all live SecretSlots, and release the socket once.
// effects: !io
[[nodiscard]] bool acr_tls_close(TLSConnection conn) {
  const auto c = tls_claim(conn, int64_t{1}, true);
  if (al_is_null(c)) {
    return false;
  } else {
    (void)(tls_send_close((*c)));
    (void)(tls_wipe_conn_slots_bang((*c)));
    return al_truthy(acr_tcp_close(c.fd));
  }
}

/// Deterministically wipe all SecretSlots and return a scrubbed handle with empty strings and retired fd/epoch.
[[nodiscard]] TLSConnection acr_tls_scrub(TLSConnection conn) {
  [[maybe_unused]] const auto _w = tls_wipe_conn_slots_bang(conn);
  const auto m = conn.meta;
  return make_tlsconnection(
    int64_t{-1},
    conn.client,
    "",
    "",
    "",
    "",
    tls_seq_zero(),
    tls_seq_zero(),
    "",
    "",
    make_tlsconnmeta(
      nullptr,
      m.cipher,
      m.alpn,
      m.peer_cert,
      "",
      int64_t{0},
      int64_t{-1},
      int64_t{0},
      m.resumed,
      "",
      "",
      "",
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0}
    )
  );
}

/// True when an acr-tls-scrub result holds no key, IV, secret, ticket or read-ahead and a retired fd and epoch.
// local
[[nodiscard]] bool tls_scrubbed_p(TLSConnection c) {
  const auto m = c.meta;
  return ((c.fd == int64_t{-1}) &&
    (m.epoch == int64_t{-1}) &&
    al_equal(al_cat(c.c_key, c.c_iv, c.s_key, c.s_iv, c.c_secret, c.s_secret, m.res_secret, m.ticket, m.rbuf), ""));
}

/// Live client and server application traffic secrets and resumption secret, concatenated (for SecretBuf vaults).
[[nodiscard]] std::string acr_tls_session_secrets(TLSConnection conn) {
  return al_cat(conn.c_secret, conn.s_secret, conn.meta.res_secret);
}

/// acr-tls-close, then return the scrubbed handle for the caller to rebind (the close result is not kept).
// effects: !io
[[nodiscard]] TLSConnection acr_tls_close_scrub(TLSConnection conn) {
  [[maybe_unused]] const auto _c = acr_tls_close(conn);
  return acr_tls_scrub(conn);
}

/// Negotiated cipher suite code: 4865 (TLS_AES_128_GCM_SHA256), 4866 (TLS_AES_256_GCM_SHA384) or
/// 4867 (TLS_CHACHA20_POLY1305_SHA256).
[[nodiscard]] int64_t acr_tls_cipher(TLSConnection conn) {
  return conn.meta.cipher;
}

/// Negotiated ALPN protocol, or "" when none was agreed.
[[nodiscard]] std::string acr_tls_alpn(TLSConnection conn) {
  return conn.meta.alpn;
}

/// Whether this endpoint owes the peer a TLS 1.3 KeyUpdate response.
[[nodiscard]] bool acr_tls_update_owed(TLSConnection conn) {
  return tls_update_owed(conn);
}

/// DER leaf certificate the peer authenticated with: the server certificate on a client connection, the
/// verified client certificate on an mTLS server connection, or "" when the peer sent none.
[[nodiscard]] std::string acr_tls_peer_cert(TLSConnection conn) {
  return conn.meta.peer_cert;
}

/// Whether this connection was resumed via RFC 8446 TLS 1.3 PSK (psk_dhe_ke).
[[nodiscard]] bool acr_tls_resumed(TLSConnection conn) {
  return al_truthy(conn.meta.resumed);
}

/// Latest serialized NewSessionTicket and its resumption secret, or "" if absent.
/// Keep it in trusted confidential storage and reuse only via 'session-ticket.
[[nodiscard]] std::string acr_tls_take_ticket(TLSConnection conn) {
  return conn.meta.ticket;
}

/// Serve one accepted socket, then tell the reaper it finished normally; a crash leaves that to the reaper.
// local
// effects: (!io !fs-ro !actors !e)
template <typename R = AlVal>
[[nodiscard]] bool https_conn_actor(int64_t fd, std::string cert_der, std::string priv_seed, std::type_identity_t<std::function<std::unordered_map<AlSym, R>(std::unordered_map<AlSym, std::string>)>> handler, AlPid<Tlshttpsreapermsg> reaper) {
  (void)(acr_https_handle_conn(fd, cert_der, priv_seed, handler));
  {
    const AlPid<Httpsworkermsg> me = al_self();
    (void)(al_send(reaper, al_cons(al_sym("closed"), al_cons(me, nullptr))));
  }
  return true;
}

/// Spawn and monitor one worker per accepted socket, closing the socket of any worker that crashes or is
/// killed (a stale handle close is a no-op), so handler failures never leak descriptors or hang clients.
/// After 'stop it exits once every worker has finished.
// local
// effects: (!io !fs-ro !actors !e)
template <typename R = AlVal>
[[nodiscard]] bool https_reaper(std::string cert_der, std::string priv_seed, std::type_identity_t<std::function<std::unordered_map<AlSym, R>(std::unordered_map<AlSym, std::string>)>> handler, std::unordered_map<AlPid<Httpsworkermsg>, int64_t> active, bool stopping) {
  if (stopping && (al_len(active) == int64_t{0})) {
    return true;
  } else {
    const auto msg = al_recv();
    if (al_is_pair(msg) && al_eq(al_head(msg), al_sym("accept"))) {
      const auto fd = al_nth(int64_t{1}, msg);
      const AlPid<Tlshttpsreapermsg> me = al_self();
      const AlPid<Httpsworkermsg> w = al_spawn([=]() -> AlVal {
        return https_conn_actor(fd, cert_der, priv_seed, handler, me);
      }, nullptr);
      (void)(al_monitor(w));
      return https_reaper(cert_der, priv_seed, handler, al_put(active, w, fd), stopping);
    } else if (al_is_pair(msg) &&
      (al_eq(al_head(msg), al_sym("closed")) || al_eq(al_head(msg), al_sym("down"))) &&
      al_has(active, al_nth(int64_t{1}, msg))) {
      if (al_eq(al_head(msg), al_sym("down"))) {
        (void)(acr_tcp_close(al_get(active, al_nth(int64_t{1}, msg))));
      }
      return https_reaper(
        cert_der,
        priv_seed,
        handler,
        al_del(active, al_nth(int64_t{1}, msg)),
        stopping
      );
    } else if (al_eq(msg, al_sym("stop"))) {
      return https_reaper(cert_der, priv_seed, handler, active, true);
    } else {
      return https_reaper(cert_der, priv_seed, handler, active, stopping);
    }
  }
}

/// Start HTTPS with a handler receiving :method, :path, :query and :body strings.
/// The returned listener handle supplies the bound port and supports stop.
// effects: (!io !fs-ro !actors !e)
template <typename R = AlVal>
[[nodiscard]] std::unordered_map<AlSym, int64_t> acr_https_start(int64_t port, std::type_identity_t<std::function<std::unordered_map<AlSym, R>(std::unordered_map<AlSym, std::string>)>> handler, std::string cert_der, std::string priv_seed) {
  const auto lr = acr_tcp_listen(port);
  if (al_is_null(lr)) {
    throw std::runtime_error(al_str("acr-https-start: cannot listen"));
  } else {
    const auto lfd = al_head(lr);
    const auto actual_port = al_tail(lr);
    const auto parent = al_self();
    const auto reaper = al_spawn([=]() -> AlVal {
      return https_reaper(cert_der, priv_seed, handler, {}, false);
    }, nullptr);
    const auto srv_pid = al_spawn([=]() -> AlVal {
      (void)(al_send(parent, al_list(al_sym("ready"), actual_port)));
      return acr_https_accept_loop(lfd, reaper);
    }, nullptr);
    const auto xar_msg = al_recv_timeout(int64_t{5000}); // recv-match
    if (al_is_null(xar_msg)) {
      throw std::runtime_error(al_str("acr-https-start timeout"));
    } else {
      const auto xar_m = al_at_c<1>(xar_msg);
      if (al_is_pair(xar_m) &&
        al_eq(al_head(xar_m), al_sym("ready")) &&
        (al_is_pair(al_tail(xar_m)) && al_is_null(al_tail(al_tail(xar_m))))) {
        const auto p = al_head(al_tail(xar_m));
        return AlMap{{al_sym("lfd"), lfd}, {al_sym("port"), p}};
      }
      return {};
    }
  }
}

/// Get HTTPS server port.
[[nodiscard]] int64_t acr_https_port(std::unordered_map<AlSym, int64_t> handle) {
  return al_narrow<int64_t>(al_get(handle, al_sym("port")));
}

/// Stop HTTPS server: closing the listener wakes the accept loop, which then retires the reaper.
// effects: (!io !actors)
[[nodiscard]] bool acr_https_stop(std::unordered_map<AlSym, int64_t> handle) {
  (void)(acr_tcp_close(al_get(handle, al_sym("lfd"))));
  return true;
}

/// Read one complete HTTP request over TLS before dispatch, under one deadline for the whole request.
/// Without Content-Length the request ends at its header block. At most rem-empty consecutive zero-length
/// Application Data records are tolerated, so an empty-record peer fails fast.
// local
// effects: !io
[[nodiscard]] std::optional<std::pair<TLSConnection, std::string>> acr_https_read_req_loop(TLSConnection conn, int64_t deadline, Httpacc acc, int64_t max_len, int64_t rem_empty) {
  if (httpacc_want(acc) == int64_t{-2}) {
    return al_cons(conn, http_acc_bytes(acc));
  } else if ((httpacc_want(acc) >= int64_t{0}) && (httpacc_total(acc) >= httpacc_want(acc))) {
    return al_cons(conn, al_sub(http_acc_bytes(acc), int64_t{0}, httpacc_want(acc)));
  } else {
    const auto rd = acr_tls_read(conn, tls_ms_left(deadline));
    if (al_is_null(rd) || al_eq(al_tail(rd), al_sym("eof"))) {
      return std::nullopt;
    } else if (al_len(al_tail(rd)) == int64_t{0}) {
      if (rem_empty <= int64_t{0}) {
        return std::nullopt;
      } else {
        return acr_https_read_req_loop(
          al_head(rd),
          deadline,
          acc,
          max_len,
          al_fx_sub(rem_empty, int64_t{1})
        );
      }
    } else {
      const auto next = http_acc_push(acc, al_tail(rd), max_len);
      if (al_is_null(next)) {
        return std::nullopt;
      } else {
        return acr_https_read_req_loop(al_head(rd), deadline, next, max_len, int64_t{16});
      }
    }
  }
}

/// Handle one HTTPS connection: a 10 s handshake and 30 s request budget, then one response.
// local
// effects: (!io !fs-ro !actors !e)
template <typename R>
[[nodiscard]] bool acr_https_handle_conn(int64_t fd, std::string cert_der, std::string priv_seed, std::type_identity_t<std::function<std::unordered_map<AlSym, R>(std::unordered_map<AlSym, std::string>)>> handler) {
  const auto conn = tls_server_hs(fd, tls_server_cfg(cert_der, priv_seed), tls_deadline(int64_t{10000}));
  if (al_is_null(conn)) {
    return false;
  } else {
    const auto rd = acr_https_read_req_loop(
      (*conn),
      tls_deadline(int64_t{30000}),
      http_acc_new(),
      int64_t{4194304},
      int64_t{16}
    );
    if (al_is_null(rd)) {
      return al_truthy(acr_tcp_close(conn.fd));
    } else {
      const auto conn2 = al_head(rd);
      const auto resp_wire = build_http_resp(call_http_handler(handler, al_tail(rd)));
      const auto conn3 = acr_tls_write(conn2, resp_wire);
      if (al_is_null(conn3)) {
        return false;
      } else {
        return acr_tls_close((*conn3));
      }
    }
  }
}

/// Make an HTTPS GET request authenticated by the system CA bundle and the host identity (see acr-tls-connect).
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<std::string> acr_https_get(std::string host, int64_t port, std::string path) {
  return acr_https_request(host, port, "GET", path, "", int64_t{10000});
}

/// Make HTTPS GET request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<std::string> acr_https_get_pinned(std::string host, int64_t port, std::string path, std::string expected_pub) {
  if (!(al_len(expected_pub) == int64_t{32})) {
    return std::nullopt;
  } else {
    return acr_https_request_impl(host, port, "GET", path, "", expected_pub, int64_t{10000});
  }
}

/// Make a CA-verified HTTPS GET request using host as both HTTP authority and SNI identity.
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<std::string> acr_https_get_ca(std::string host, int64_t port, std::string path, std::string ca_pem_or_path) {
  return acr_https_request_ca(host, port, host, "GET", path, "", ca_pem_or_path, int64_t{10000});
}

/// Read the HTTPS response until its Content-Length is satisfied or close_notify arrives, with the same
/// linear-time reader, one deadline and the same consecutive zero-length record bound as the server.
// local
// effects: !io
[[nodiscard]] std::optional<std::pair<TLSConnection, std::string>> acr_https_read_loop(TLSConnection conn, int64_t deadline, Httpacc acc, int64_t max_len, int64_t rem_empty) {
  if ((httpacc_want(acc) >= int64_t{0}) && (httpacc_total(acc) >= httpacc_want(acc))) {
    return al_cons(conn, http_acc_bytes(acc));
  } else {
    const auto rd = acr_tls_read(conn, tls_ms_left(deadline));
    if (al_is_null(rd)) {
      return std::nullopt;
    } else if (al_eq(al_tail(rd), al_sym("eof"))) {
      return al_cons(al_head(rd), http_acc_bytes(acc));
    } else if (al_len(al_tail(rd)) == int64_t{0}) {
      if (rem_empty <= int64_t{0}) {
        return std::nullopt;
      } else {
        return acr_https_read_loop(
          al_head(rd),
          deadline,
          acc,
          max_len,
          al_fx_sub(rem_empty, int64_t{1})
        );
      }
    } else {
      const auto next = http_acc_push(acc, al_tail(rd), max_len);
      if (al_is_null(next)) {
        return std::nullopt;
      } else {
        return acr_https_read_loop(al_head(rd), deadline, next, max_len, int64_t{16});
      }
    }
  }
}

/// Internal HTTPS request implementation: Ed25519 pubkey pinning, else system CA trust. timeout-ms bounds the
/// whole exchange. Rejects CR/LF/whitespace/control bytes in method, path, or host before connecting.
// local
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<std::string> acr_https_request_impl(std::string host, int64_t port, std::string method, std::string path, std::string body, std::string pin_pub, int64_t timeout_ms) {
  const auto req_path = al_if((al_len(path) > int64_t{0}), [&]() { return path; }, [&]() { return "/"; });
  if (!(al_truthy(https_wire_atom_p(host)) &&
    al_truthy(https_wire_atom_p(method)) &&
    al_truthy(https_wire_atom_p(req_path)))) {
    return std::nullopt;
  } else {
    const auto deadline = tls_deadline(timeout_ms);
    const auto conn = al_if((al_len(pin_pub) > int64_t{0}), [&]() { return acr_tls_connect_pinned(host, port, pin_pub, timeout_ms); }, [&]() { return acr_tls_connect(host, port, timeout_ms); });
    return acr_https_request_connection(conn, host, method, req_path, body, deadline);
  }
}

/// Send one HTTP/1.1 request over an already authenticated TLS connection, reading the response before deadline.
// local
// effects: !io
[[nodiscard]] std::optional<std::string> acr_https_request_connection(std::optional<TLSConnection> conn, std::string host, std::string method, std::string path, std::string body, int64_t deadline) {
  const auto req_path = al_if((al_len(path) > int64_t{0}), [&]() { return path; }, [&]() { return "/"; });
  if (al_is_null(conn) ||
    (!(al_truthy(https_wire_atom_p(host)) &&
      al_truthy(https_wire_atom_p(method)) &&
      al_truthy(https_wire_atom_p(req_path))))) {
    if (al_is_null(conn)) {
      return std::nullopt;
    } else {
      (void)(acr_tcp_close(conn.fd));
      return std::nullopt;
    }
  } else {
    const auto req = al_cat(method, " ", req_path, " HTTP/1.1\r\n", "Host: ", host, "\r\n", "Content-Length: ", al_str(al_len(body)), "\r\n", "Connection: close\r\n\r\n", body);
    const auto conn2 = acr_tls_write((*conn), req);
    if (al_is_null(conn2)) {
      return std::nullopt;
    } else {
      const auto rd_result = acr_https_read_loop((*conn2), deadline, http_acc_new(), int64_t{4194304}, int64_t{16});
      if (al_is_null(rd_result)) {
        (void)(acr_tcp_close(conn2.fd));
        return std::nullopt;
      } else {
        const auto conn3 = al_head(rd_result);
        const auto resp = al_tail(rd_result);
        (void)(acr_tls_close(conn3));
        const auto bs = find_http_body_start(resp, int64_t{0});
        if (bs < int64_t{0}) {
          return std::nullopt;
        } else {
          const auto cl = parse_http_content_length(resp, int64_t{0}, bs, int64_t{-2});
          const auto got_body = al_sub(resp, bs, al_len(resp));
          if (cl == int64_t{-1}) {
            return std::nullopt;
          } else if ((cl >= int64_t{0}) && (!(al_len(got_body) == cl))) {
            return std::nullopt;
          } else {
            return got_body;
          }
        }
      }
    }
  }
}

/// Make an HTTPS request authenticated by the system CA bundle and the host identity (see acr-tls-connect).
/// Returns the verified response body or nil.
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<std::string> acr_https_request(std::string host, int64_t port, std::string method, std::string path, std::string body, int64_t timeout_ms) {
  return acr_https_request_impl(host, port, method, path, body, "", timeout_ms);
}

/// Make HTTPS request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<std::string> acr_https_request_pinned(std::string host, int64_t port, std::string method, std::string path, std::string body, std::string expected_pub, int64_t timeout_ms) {
  if (!(al_len(expected_pub) == int64_t{32})) {
    return std::nullopt;
  } else {
    return acr_https_request_impl(host, port, method, path, body, expected_pub, timeout_ms);
  }
}

/// Make a CA-verified HTTPS request with an explicit SNI/hostname identity; timeout-ms bounds the whole exchange.
/// Rejects control/whitespace/empty sni, host, method, or path and empty CA bundles before connecting.
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<std::string> acr_https_request_ca(std::string host, int64_t port, std::string sni, std::string method, std::string path, std::string body, std::string ca_pem_or_path, int64_t timeout_ms) {
  const auto req_path = al_if((al_len(path) > int64_t{0}), [&]() { return path; }, [&]() { return "/"; });
  if (!(al_truthy(https_wire_atom_p(host)) &&
    al_truthy(https_wire_atom_p(sni)) &&
    al_truthy(https_wire_atom_p(method)) &&
    al_truthy(https_wire_atom_p(req_path)))) {
    return std::nullopt;
  } else {
    const auto deadline = tls_deadline(timeout_ms);
    const auto pem = x509_load_ca_argument(ca_pem_or_path);
    return acr_https_request_connection(
      tls_connect_impl(host, port, tls_client_cfg(sni, "", pem, true), timeout_ms),
      https_host_header(sni),
      method,
      req_path,
      body,
      deadline
    );
  }
}

}  // namespace acr_tls


// [Alien pure view (cpp) | 66 fns, 14 structs | 53 effectful]
// effects: spawn=8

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
inline AlVal al_recv() { return nullptr; }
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

namespace acr_otp {

// export: genmsg, genreply, gen-start, gen-call, gen-cast, gen-stop, dynsupcmd, dynsupreply, dyn-sup-start, dyn-sup-start-child, dyn-sup-terminate-child, dyn-sup-which-children, dyn-sup-stop, taskpoolcmd, taskpoolreply, tpworkercmd, tpdone, task-pool-start, task-pool-start-opts, task-pool-submit, task-pool-stop, pubsubcmd, pubsubreply, pubsubsubmsg, psevent, psctrl, pubsub-start, pubsub-subscribe, pubsub-unsubscribe, pubsub-publish, pubsub-stop, acr-otp-self-check

// namespace sup = acr_supervisor  (import acr_supervisor)
// namespace ref = acr_ref  (import acr_ref)

/// Reply messages sent by a gen-server (or a call proxy) back to a synchronous caller.
template <typename R = AlVal>
struct GenCallReply {
  int64_t ref;
  R val;
};

template <typename R = AlVal>
struct GenCallFailed {
  int64_t ref;
};

template <typename R = AlVal>
struct GenStopped {
  int64_t ref;
};

template <typename R = AlVal>
using GenReply = std::variant<GenCallReply<R>, GenCallFailed<R>, GenStopped<R>>;

/// Command messages accepted by a gen-server actor.
template <typename Q = AlVal, typename R = AlVal, typename K = AlVal>
struct GenCall {
  int64_t ref;
  AlPid<GenReply<R>> reply_to;
  Q req;
};

template <typename Q = AlVal, typename R = AlVal, typename K = AlVal>
struct GenCast {
  K msg;
};

template <typename Q = AlVal, typename R = AlVal, typename K = AlVal>
struct GenStop {
  int64_t ref;
  AlPid<GenReply<R>> reply_to;
};

template <typename Q = AlVal, typename R = AlVal, typename K = AlVal>
using GenMsg = std::variant<GenCall<Q, R, K>, GenCast<Q, R, K>, GenStop<Q, R, K>>;

/// Reply messages sent by a dynamic supervisor back to callers.
template <typename M = AlVal>
struct DynSupStarted {
  int64_t ref;
  std::optional<AlPid<M>> cpid;
};

template <typename M = AlVal>
struct DynSupTermed {
  int64_t ref;
  bool ok;
};

template <typename M = AlVal>
struct DynSupChildren {
  int64_t ref;
  std::vector<std::pair<AlSym, AlPid<M>>> items;
};

template <typename M = AlVal>
struct DynSupStopped {
  int64_t ref;
};

template <typename M = AlVal>
using DynSupReply = std::variant<DynSupStarted<M>, DynSupTermed<M>, DynSupChildren<M>, DynSupStopped<M>>;

/// Command messages accepted by a dynamic supervisor actor.
template <typename M = AlVal>
struct DynSupStartChild {
  int64_t ref;
  AlPid<DynSupReply<M>> reply_to;
  AlSym id;
};

template <typename M = AlVal>
struct DynSupTermChild {
  int64_t ref;
  AlPid<DynSupReply<M>> reply_to;
  AlSym id;
};

template <typename M = AlVal>
struct DynSupWhichChildren {
  int64_t ref;
  AlPid<DynSupReply<M>> reply_to;
};

template <typename M = AlVal>
struct DynSupStop {
  int64_t ref;
  AlPid<DynSupReply<M>> reply_to;
};

template <typename M = AlVal>
struct DynSupChildLinked {
  AlPid<M> cpid;
};

template <typename M = AlVal>
using DynSupCmd = std::variant<DynSupStartChild<M>, DynSupTermChild<M>, DynSupWhichChildren<M>, DynSupStop<M>, DynSupChildLinked<M>>;

/// Supervisor bookkeeping: live children by id, children whose kill was not yet confirmed, and
/// the restart timestamps inside the sliding intensity window.
template <typename M = AlVal>
struct DsupState {
  std::unordered_map<AlSym, AlPid<M>> children;
  std::unordered_map<AlSym, AlPid<M>> zombies;
  std::vector<int64_t> restart_ts;
  int64_t max_restarts;
  int64_t max_seconds;
};

template <typename M>
[[nodiscard]] inline DsupState<M> make_dsupstate(std::unordered_map<AlSym, AlPid<M>> children, std::unordered_map<AlSym, AlPid<M>> zombies, std::vector<int64_t> restart_ts, int64_t max_restarts, int64_t max_seconds) {
  return DsupState<M>{std::move(children), std::move(zombies), std::move(restart_ts), std::move(max_restarts), std::move(max_seconds)};
}

/// Reply messages sent from a task pool back to a submitter (TpFull: queue at max-pending).
template <typename R = AlVal>
struct TpResult {
  int64_t ref;
  R val;
};

template <typename R = AlVal>
struct TpError {
  int64_t ref;
};

template <typename R = AlVal>
struct TpFull {
  int64_t ref;
};

template <typename R = AlVal>
using TaskPoolReply = std::variant<TpResult<R>, TpError<R>, TpFull<R>>;

/// Pending task entry waiting in the pool queue; deadline is absolute sys-time-ns (0 = none).
template <typename A = AlVal, typename R = AlVal>
struct TpPending {
  int64_t ref;
  AlPid<TaskPoolReply<R>> caller;
  A arg;
  int64_t deadline;
};

template <typename A, typename R>
[[nodiscard]] inline TpPending<A, R> make_tppending(int64_t ref, AlPid<TaskPoolReply<R>> caller, A arg, int64_t deadline) {
  return TpPending<A, R>{std::move(ref), std::move(caller), std::move(arg), std::move(deadline)};
}

/// In-flight task metadata tracked per busy worker for crash fast-fail and completion checks.
template <typename R = AlVal>
struct TpInFlight {
  int64_t ref;
  AlPid<TaskPoolReply<R>> caller;
};

template <typename R>
[[nodiscard]] inline TpInFlight<R> make_tpinflight(int64_t ref, AlPid<TaskPoolReply<R>> caller) {
  return TpInFlight<R>{std::move(ref), std::move(caller)};
}

/// Command messages accepted by a task-pool worker actor.
template <typename A = AlVal, typename R = AlVal>
struct TpRunTask {
  int64_t ref;
  AlPid<TaskPoolReply<R>> caller;
  A arg;
};

template <typename A = AlVal, typename R = AlVal>
struct TpWorkerStop {};

template <typename A = AlVal, typename R = AlVal>
using TpWorkerCmd = std::variant<TpRunTask<A, R>, TpWorkerStop<A, R>>;

/// Command messages accepted by a task-pool dispatcher actor.
template <typename A = AlVal, typename R = AlVal>
struct TpSubmit {
  int64_t ref;
  AlPid<TaskPoolReply<R>> caller;
  A arg;
  int64_t deadline;
};

template <typename A = AlVal, typename R = AlVal>
struct TpDone {
  int64_t ref;
  AlPid<TaskPoolReply<R>> caller;
  R val;
  AlPid<TpWorkerCmd<A, R>> worker;
};

template <typename A = AlVal, typename R = AlVal>
struct TpPoolStop {};

template <typename A = AlVal, typename R = AlVal>
using TaskPoolCmd = std::variant<TpSubmit<A, R>, TpDone<A, R>, TpPoolStop<A, R>>;

/// Dispatcher state: idle and all workers, busy assignments, and a bounded two-list FIFO queue.
template <typename A = AlVal, typename R = AlVal>
struct TpState {
  std::vector<AlPid<TpWorkerCmd<A, R>>> idle;
  std::vector<AlPid<TpWorkerCmd<A, R>>> all;
  std::unordered_map<AlPid<TpWorkerCmd<A, R>>, TpInFlight<R>> busy;
  std::vector<TpPending<A, R>> front;
  std::vector<TpPending<A, R>> back;
  int64_t npend;
  int64_t max_pend;
};

template <typename A, typename R>
[[nodiscard]] inline TpState<A, R> make_tpstate(std::vector<AlPid<TpWorkerCmd<A, R>>> idle, std::vector<AlPid<TpWorkerCmd<A, R>>> all, std::unordered_map<AlPid<TpWorkerCmd<A, R>>, TpInFlight<R>> busy, std::vector<TpPending<A, R>> front, std::vector<TpPending<A, R>> back, int64_t npend, int64_t max_pend) {
  return TpState<A, R>{std::move(idle), std::move(all), std::move(busy), std::move(front), std::move(back), std::move(npend), std::move(max_pend)};
}

/// Message protocol accepted by pub-sub subscribers: published events or control tags.
template <typename Q = AlVal>
struct PsEvent {
  AlSym topic;
  Q payload;
};

template <typename Q = AlVal>
struct PsCtrl {
  AlSym tag;
};

template <typename Q = AlVal>
using PubSubSubMsg = std::variant<PsEvent<Q>, PsCtrl<Q>>;

/// Reply messages sent by a pub-sub actor back to callers.
struct PubSubStopped {
  int64_t ref;
};

using PubSubReply = std::variant<PubSubStopped>;

/// Command messages accepted by a pub-sub actor.
template <typename Q = AlVal>
struct PsSubscribe {
  AlSym topic;
  AlPid<PubSubSubMsg<Q>> sub;
};

template <typename Q = AlVal>
struct PsUnsubscribe {
  AlSym topic;
  AlPid<PubSubSubMsg<Q>> sub;
};

template <typename Q = AlVal>
struct PsPublish {
  AlSym topic;
  Q payload;
};

template <typename Q = AlVal>
struct PsStop {
  int64_t ref;
  AlPid<PubSubReply> reply_to;
};

template <typename Q = AlVal>
using PubSubCmd = std::variant<PsSubscribe<Q>, PsUnsubscribe<Q>, PsPublish<Q>, PsStop<Q>>;

/// Non-inlinable hook stub rewritten by acr-pass to (call.rt (sym rt_acr_demonitor) ref).
// local
// effects: !actors
[[nodiscard]] bool _x_acr_rt_demonitor(int64_t ref) {
  [[maybe_unused]] const auto _s = al_self();
  if (al_is_pid(_s)) {
    return (ref >= int64_t{0});
  } else {
    return false;
  }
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

/// Cancel an active remote monitor by reference to avoid stale down messages.
// local
// effects: !actors
[[nodiscard]] bool otp_demonitor(int64_t ref) {
  return _x_acr_rt_demonitor(ref);
}

/// Allocate a process-wide unique correlation reference (falling back to clock only on stock runtime).
// local
// effects: (!io !actors)
[[nodiscard]] int64_t otp_fresh_ref() {
  const auto r = ref::acr_make_ref();
  if (al_is_null(r)) {
    return al_sys_time_ns();
  } else {
    return r;
  }
}

/// Clamp a non-negative millisecond duration to 1_000_000_000 ms so ns scaling and grace additions never wrap i64.
// local
[[nodiscard]] int64_t otp_clamp_ms(int64_t ms) {
  if (ms <= int64_t{0}) {
    return int64_t{0};
  } else if (ms > int64_t{1000000000}) {
    return int64_t{1000000000};
  } else {
    return ms;
  }
}

/// Emit a recv-match blocking forever when neg-expr < 0 or timing out after after-expr with default-expr.
// macro
[[nodiscard]] AlVal recv_match_opt(auto neg_expr, auto after_expr, auto default_expr, const std::vector<AlVal>& clauses) {
  return al_list(
    al_sym("if"),
    al_list(al_sym("fx<"), neg_expr, int64_t{0}),
    al_cons(al_sym("recv-match"), clauses),
    al_cons(al_sym("recv-match"), al_append(clauses, al_list(al_list(al_list(al_sym(":after"), after_expr), default_expr))))
  );
}

/// Main gen-server recv-match TCO loop dispatching calls, casts, and stop requests.
// local
// effects: (!actors !ec !ek)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal>
[[nodiscard]] AlSym gen_srv_loop(S state, std::type_identity_t<std::function<std::pair<S, R>(S, Q)>> handle_call, std::type_identity_t<std::function<S(S, K)>> handle_cast) {
  const auto xar_msg = al_recv(); // recv-match
  if (const auto* xar_v = al_get_if<GenCall>(xar_msg)) {
    const auto ref_2 = xar_v->ref;
    const auto from = xar_v->reply_to;
    const auto req = xar_v->req;
    const auto result = handle_call(state, req);
    const auto new_state = al_head(result);
    const auto reply = al_tail(result);
    (void)(al_send(from, GenCallReply{ref_2, reply}));
    return gen_srv_loop(new_state, handle_call, handle_cast);
  }
  if (const auto* xar_v = al_get_if<GenCast>(xar_msg)) {
    const auto msg = xar_v->msg;
    const auto new_state = handle_cast(state, msg);
    return gen_srv_loop(new_state, handle_call, handle_cast);
  }
  if (const auto* xar_v = al_get_if<GenStop>(xar_msg)) {
    const auto ref_2 = xar_v->ref;
    const auto from = xar_v->reply_to;
    (void)(al_send(from, GenStopped{ref_2}));
    return al_sym("stopped");
  }
  return gen_srv_loop(state, handle_call, handle_cast);
}

/// Spawn a typed gen-server actor with initial state and synchronous call / async cast handlers.
// effects: (!actors !ec !ek)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal>
[[nodiscard]] AlPid<GenMsg<Q, R, K>> gen_start(S init_state, std::type_identity_t<std::function<std::pair<S, R>(S, Q)>> handle_call, std::type_identity_t<std::function<S(S, K)>> handle_cast) {
  return al_spawn([=]() -> AlVal {
    return gen_srv_loop(init_state, handle_call, handle_cast);
  }, nullptr);
}

/// Discard gen-server replies left over from earlier timed-out calls (calls are synchronous).
// local
// effects: !actors
template <typename R = AlVal>
[[nodiscard]] bool gen_flush_stale() {
  const auto xar_msg = al_recv_timeout(int64_t{0}); // recv-match
  if (al_is_null(xar_msg)) {
    return true;
  } else {
    const auto xar_m = al_at_c<1>(xar_msg);
    if (const auto* xar_v = al_get_if<GenCallReply>(xar_m)) {
      (void)xar_v;
      return gen_flush_stale();
    }
    if (const auto* xar_v = al_get_if<GenCallFailed>(xar_m)) {
      (void)xar_v;
      return gen_flush_stale();
    }
    if (const auto* xar_v = al_get_if<GenStopped>(xar_m)) {
      (void)xar_v;
      return gen_flush_stale();
    }
    return false;
  }
}

/// Consume a one-shot proxy's terminal DOWN so completed calls leave zero stale mail.
// local
// effects: !actors
template <typename M = AlVal>
[[nodiscard]] bool otp_await_down(AlPid<M> p) {
  const auto xar_msg = al_recv_timeout(int64_t{1000}); // recv-match
  if (al_is_null(xar_msg)) {
    return false;
  } else {
    const auto xar_m = al_at_c<1>(xar_msg);
    if (al_is_pair(xar_m) &&
      al_eq(al_head(xar_m), al_sym("down")) &&
      (al_is_pair(al_tail(xar_m)) &&
        (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
      const auto from = al_head(al_tail(xar_m));
      if (al_equal(from, p)) {
        return true;
      }
    }
    return false;
  }
}

/// Wait in a call proxy for the reply, the server's exit (link or remote monitor), or the timeout.
// local
// effects: (!io !actors)
template <typename Q = AlVal, typename R = AlVal, typename K = AlVal>
[[nodiscard]] std::optional<std::pair<bool, R>> gen_proxy_wait(AlPid<GenMsg<Q, R, K>> srv, int64_t ref, int64_t mref, int64_t timeout_ms) {
  return recv_match_opt(
    timeout_ms,
    timeout_ms,
    nullptr,
    (GenCallReply{r2, reply})(al_sym(":when"), (r2 == ref), al_cons(true, reply)),
    (al_list(al_sym("exit"), p, _))(al_sym(":when"), al_equal(p, srv), nullptr),
    (al_list(al_sym(":down"), mr, _, _))(al_sym(":when"), ((mref > int64_t{0}) && al_equal(mr, mref)), nullptr)
  );
}

/// One-shot call proxy: sends the request before linking srv (so a send failure such as full
/// mailbox or unserializable payload can never propagate an abnormal exit signal into srv),
/// then watches srv through a removable link (or cancellable remote monitor) and forwards one outcome.
// local
// effects: (!io !actors)
template <typename Q = AlVal, typename R = AlVal, typename K = AlVal>
[[nodiscard]] AlSym gen_call_proxy(AlPid<GenMsg<Q, R, K>> srv, Q req, int64_t ref, AlPid<GenReply<R>> caller, int64_t timeout_ms) {
  (void)(sup::trap_exit(true));
  const AlPid<GenReply<R>> me = al_self();
  if (!_x_acr_rt_pid_alive(srv)) {
    (void)(al_send(caller, GenCallFailed{ref}));
    return al_sym("noproc");
  } else {
    (void)(al_send(srv, GenCall{ref, me, req}));
    (void)(sup::link(srv));
    const auto early = [&]() -> AlVal {
      const auto xar_msg = al_recv_timeout(int64_t{0}); // recv-match
      if (al_is_null(xar_msg)) {
        return nullptr;
      } else {
        const auto xar_m = al_at_c<1>(xar_msg);
        if (const auto* xar_v = al_get_if<GenCallReply>(xar_m)) {
          const auto r2 = xar_v->ref;
          const auto reply = xar_v->val;
          if (r2 == ref) {
            return al_cons(true, reply);
          }
        }
        return nullptr;
      }
    }();
    if (!al_is_null(early)) {
      (void)(sup::unlink(srv));
      (void)(al_send(caller, GenCallReply{ref, al_tail(early)}));
      return al_sym("done");
    } else {
      const auto mref = [&]() -> AlVal {
        const auto xar_msg = al_recv_timeout(int64_t{0}); // recv-match
        if (al_is_null(xar_msg)) {
          return int64_t{0};
        } else {
          const auto xar_m = al_at_c<1>(xar_msg);
          if (al_is_pair(xar_m) &&
            al_eq(al_head(xar_m), al_sym("exit")) &&
            (al_is_pair(al_tail(xar_m)) &&
              (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
            const auto p = al_head(al_tail(xar_m));
            const auto why = al_head(al_tail(al_tail(xar_m)));
            if (al_equal(p, srv) && al_eq(why, al_sym("noproc"))) {
              const auto m = al_monitor(srv);
              if (al_is_int(m)) {
                return al_fx_add(m, int64_t{0});
              } else {
                return int64_t{-1};
              }
            }
          }
          return nullptr;
        }
      }();
      if (mref < int64_t{0}) {
        const auto late = [&]() -> AlVal {
          const auto xar_msg = al_recv_timeout(int64_t{0}); // recv-match
          if (al_is_null(xar_msg)) {
            return nullptr;
          } else {
            const auto xar_m = al_at_c<1>(xar_msg);
            if (const auto* xar_v = al_get_if<GenCallReply>(xar_m)) {
              const auto r2 = xar_v->ref;
              const auto reply = xar_v->val;
              if (r2 == ref) {
                return al_cons(true, reply);
              }
            }
            return nullptr;
          }
        }();
        if (al_is_null(late)) {
          (void)(al_send(caller, GenCallFailed{ref}));
        } else {
          (void)(al_send(caller, GenCallReply{ref, al_tail(late)}));
        }
        return al_sym("noproc");
      } else {
        const auto got = gen_proxy_wait(srv, ref, mref, timeout_ms);
        if (mref > int64_t{0}) {
          (void)(otp_demonitor(mref));
        } else {
          (void)(sup::unlink(srv));
        }
        if (al_is_null(got)) {
          (void)(al_send(caller, GenCallFailed{ref}));
        } else {
          (void)(al_send(caller, GenCallReply{ref, al_tail(got)}));
        }
        return al_sym("done");
      }
    }
  }
}

/// Synchronous call with crash fast-fail and timeout; a monitored one-shot proxy keeps the server's
/// monitor list bounded, absorbs late replies, and fast-fails if sending the request fails.
// effects: (!io !actors)
template <typename Q = AlVal, typename R = AlVal, typename K = AlVal>
[[nodiscard]] std::optional<R> gen_call(AlPid<GenMsg<Q, R, K>> srv, Q req, int64_t timeout_ms) {
  if (!_x_acr_rt_pid_alive(srv)) {
    return std::nullopt;
  } else {
    (void)(gen_flush_stale());
    const AlPid<GenReply<R>> me = al_self();
    const auto ref_2 = otp_fresh_ref();
    const auto tms = al_if((timeout_ms < int64_t{0}), [&]() { return int64_t{-1}; }, [&]() { return otp_clamp_ms(timeout_ms); });
    const auto proxy = al_spawn([=]() -> AlVal {
      return gen_call_proxy(srv, req, ref_2, me, tms);
    }, nullptr);
    (void)(al_monitor(proxy));
    return recv_match_opt(
      tms,
      al_fx_add(tms, int64_t{2000}),
      nullptr,
      (GenCallReply{r2, reply})(al_sym(":when"), (r2 == ref_2), otp_await_down(proxy), reply),
      GenCallFailed{r2}(al_sym(":when"), (r2 == ref_2), otp_await_down(proxy), nullptr),
      (al_list(al_sym("down"), p, _))(al_sym(":when"), al_equal(p, proxy), nullptr)
    );
  }
}

/// Asynchronous fire-and-forget cast to a gen-server.
// effects: !actors
template <typename Q = AlVal, typename R = AlVal, typename K = AlVal>
[[nodiscard]] bool gen_cast(AlPid<GenMsg<Q, R, K>> srv, K msg) {
  return al_truthy(al_send(srv, GenCast{msg}));
}

/// Cleanly stop a gen-server, returning t on stop or already-down and nil on timeout.
/// The single monitor it installs is released when the server exits.
// effects: (!io !actors)
template <typename Q = AlVal, typename R = AlVal, typename K = AlVal>
[[nodiscard]] bool gen_stop(AlPid<GenMsg<Q, R, K>> srv, int64_t timeout_ms) {
  (void)(gen_flush_stale());
  const AlPid<GenReply<R>> me = al_self();
  const auto ref_2 = otp_fresh_ref();
  const auto tms = otp_clamp_ms(timeout_ms);
  const auto mref = al_monitor(srv);
  (void)(al_send(srv, GenStop{ref_2, me}));
  const auto how = [&]() -> AlVal {
    const auto xar_msg = al_recv_timeout(tms); // recv-match
    if (al_is_null(xar_msg)) {
      return nullptr;
    } else {
      const auto xar_m = al_at_c<1>(xar_msg);
      if (const auto* xar_v = al_get_if<GenStopped>(xar_m)) {
        const auto r2 = xar_v->ref;
        if (r2 == ref_2) {
          return al_sym("stopped");
        }
      }
      if (al_is_pair(xar_m) &&
        al_eq(al_head(xar_m), al_sym("down")) &&
        (al_is_pair(al_tail(xar_m)) &&
          (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
        const auto p = al_head(al_tail(xar_m));
        if (al_is_pid(p) && al_equal(p, srv)) {
          return al_sym("down");
        }
      }
      if (al_is_pair(xar_m) &&
        al_eq(al_head(xar_m), al_sym(":down")) &&
        (al_is_pair(al_tail(xar_m)) &&
          (al_is_pair(al_tail(al_tail(xar_m))) &&
            (al_is_pair(al_tail(al_tail(al_tail(xar_m)))) &&
              al_is_null(al_tail(al_tail(al_tail(al_tail(xar_m))))))))) {
        const auto mr = al_head(al_tail(xar_m));
        if (al_is_int(mref) && al_equal(mr, mref)) {
          return al_sym("down");
        }
      }
      return nullptr;
    }
  }();
  if (al_is_int(mref)) {
    (void)(otp_demonitor(al_fx_add(mref, int64_t{0})));
  }
  if (al_is_null(how)) {
    return false;
  } else if (al_eq(how, al_sym("stopped")) && (!al_is_int(mref))) {
    const auto xar_msg = al_recv_timeout(int64_t{1000}); // recv-match
    if (al_is_null(xar_msg)) {
      return true;
    } else {
      const auto xar_m = al_at_c<1>(xar_msg);
      if (al_is_pair(xar_m) &&
        al_eq(al_head(xar_m), al_sym("down")) &&
        (al_is_pair(al_tail(xar_m)) &&
          (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
        const auto p = al_head(al_tail(xar_m));
        if (al_is_pid(p) && al_equal(p, srv)) {
          return true;
        }
      }
      return false;
    }
  } else {
    return true;
  }
}

/// Prune restart timestamps strictly older than window-ns relative to now (overflow-proof age check).
// local
[[nodiscard]] std::vector<int64_t> dsup_prune_ts(std::vector<int64_t> ts, int64_t now, int64_t window_ns, std::vector<int64_t> acc) {
  if (al_list_empty(ts)) {
    return al_reverse(acc);
  } else if (al_fx_sub(now, al_head(ts)) <= window_ns) {
    return dsup_prune_ts(al_tail(ts), now, window_ns, al_cons(al_head(ts), acc));
  } else {
    return dsup_prune_ts(al_tail(ts), now, window_ns, acc);
  }
}

/// Spawn a child that links itself to the supervisor and confirms the link before running its body,
/// preventing both spurious noproc reports on fast normal exit and unlinked ghost children if killed
/// immediately after dyn-sup-start-child returns.
// local
// effects: (!actors !ef)
template <typename M = AlVal, typename R = AlVal>
[[nodiscard]] AlPid<M> dsup_spawn_child(AlPid<DynSupCmd<M>> sup_self, std::type_identity_t<std::function<R(AlSym)>> body, AlSym cid) {
  const AlPid<M> c = al_spawn([=]() -> AlVal {
    (void)(sup::link(sup_self));
    {
      const AlPid<M> me = al_self();
      (void)(al_send(sup_self, DynSupChildLinked{me}));
    }
    return body(cid);
  }, nullptr);
  const auto xar_msg = al_recv_timeout(int64_t{5000}); // recv-match
  if (al_is_null(xar_msg)) {
    return c;
  } else {
    const auto xar_m = al_at_c<1>(xar_msg);
    if (const auto* xar_v = al_get_if<DynSupChildLinked>(xar_m)) {
      const auto p = xar_v->cpid;
      if (al_equal(p, c)) {
        return c;
      }
    }
    return {};
  }
}

/// Await 'down for every pid in the map until the shared deadline; returns the pids still alive.
// local
// effects: (!io !actors)
template <typename M = AlVal>
[[nodiscard]] std::unordered_map<AlPid<M>, bool> dsup_await_downs(std::unordered_map<AlPid<M>, bool> waiting, int64_t deadline_ns) {
  if (al_len(waiting) == int64_t{0}) {
    return waiting;
  } else {
    const auto rem = al_fx_sub(deadline_ns, al_sys_time_ns());
    if (rem <= int64_t{0}) {
      return waiting;
    } else {
      const auto rem_ms = al_fx_add(int64_t{1}, al_fx_div(al_fx_sub(rem, int64_t{1}), int64_t{1000000}));
      const auto xar_msg = al_recv_timeout(rem_ms); // recv-match
      if (al_is_null(xar_msg)) {
        return waiting;
      } else {
        const auto xar_m = al_at_c<1>(xar_msg);
        if (al_is_pair(xar_m) &&
          al_eq(al_head(xar_m), al_sym("down")) &&
          (al_is_pair(al_tail(xar_m)) &&
            (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
          const auto p = al_head(al_tail(xar_m));
          if (al_is_pid(p) && al_has(waiting, p)) {
            return dsup_await_downs(al_del(waiting, p), deadline_ns);
          }
        }
        return {};
      }
    }
  }
}

/// Monitor and kill every child pid without waiting, collecting the pids that owe a 'down.
// local
// effects: !actors
template <typename M = AlVal>
[[nodiscard]] std::unordered_map<AlPid<M>, bool> dsup_kill_pids(std::vector<AlPid<M>> pids, std::unordered_map<AlPid<M>, bool> acc) {
  if (al_list_empty(pids)) {
    return acc;
  } else {
    const auto p = al_head(pids);
    (void)(al_monitor(p));
    (void)(sup::exit_actor(p, al_sym("kill")));
    return dsup_kill_pids(al_tail(pids), al_put(acc, p, true));
  }
}

/// Collect the pid values of a children map.
// local
template <typename M = AlVal>
[[nodiscard]] std::vector<AlPid<M>> dsup_pids_of(std::vector<AlSym> ks, std::unordered_map<AlSym, AlPid<M>> ch, std::vector<AlPid<M>> acc) {
  if (al_list_empty(ks)) {
    return acc;
  } else {
    return dsup_pids_of(al_tail(ks), ch, al_cons(al_get(ch, al_head(ks)), acc));
  }
}

/// Kill all children concurrently and wait for them under one shared deadline; t when all died.
// local
// effects: (!io !actors)
template <typename M = AlVal>
[[nodiscard]] bool dsup_kill_all(std::unordered_map<AlSym, AlPid<M>> ch, int64_t timeout_ms) {
  const auto tms = otp_clamp_ms(timeout_ms);
  const auto waiting = dsup_kill_pids(dsup_pids_of(al_map_keys(ch), ch, {}), AlMap{});
  const auto left = dsup_await_downs(waiting, al_fx_add(al_sys_time_ns(), al_fx_mul(tms, int64_t{1000000})));
  return (al_len(left) == int64_t{0});
}

/// Kill both live children and unreaped zombies concurrently under one shared deadline.
// local
// effects: (!io !actors)
template <typename M = AlVal>
[[nodiscard]] bool dsup_kill_both(std::unordered_map<AlSym, AlPid<M>> ch, std::unordered_map<AlSym, AlPid<M>> zs, int64_t timeout_ms) {
  const auto tms = otp_clamp_ms(timeout_ms);
  const auto all_pids = dsup_pids_of(al_map_keys(zs), zs, dsup_pids_of(al_map_keys(ch), ch, {}));
  const auto waiting = dsup_kill_pids(all_pids, AlMap{});
  const auto left = dsup_await_downs(waiting, al_fx_add(al_sys_time_ns(), al_fx_mul(tms, int64_t{1000000})));
  return (al_len(left) == int64_t{0});
}

/// Collect (pair id pid) entries from the children map tail-recursively.
// local
template <typename M = AlVal>
[[nodiscard]] std::vector<std::pair<AlSym, AlPid<M>>> dsup_children_list(std::vector<AlSym> ks, std::unordered_map<AlSym, AlPid<M>> ch, std::vector<std::pair<AlSym, AlPid<M>>> acc) {
  if (al_list_empty(ks)) {
    return al_reverse(acc);
  } else {
    const auto k = al_head(ks);
    return dsup_children_list(al_tail(ks), ch, al_cons(al_cons(k, al_get(ch, k)), acc));
  }
}

/// Find the child id whose pid matches dead-pid, or nil.
// local
template <typename M = AlVal>
[[nodiscard]] std::optional<AlSym> dsup_find_id_by_pid(std::vector<AlSym> ks, std::unordered_map<AlSym, AlPid<M>> ch, AlPid<M> dead_pid) {
  if (al_list_empty(ks)) {
    return std::nullopt;
  } else if (al_equal(al_get(ch, al_head(ks)), dead_pid)) {
    return al_head(ks);
  } else {
    return dsup_find_id_by_pid(al_tail(ks), ch, dead_pid);
  }
}

/// Copy a supervisor state with new children and zombie maps.
// local
template <typename M = AlVal>
[[nodiscard]] DsupState<M> dsup_with(DsupState<M> st, std::unordered_map<AlSym, AlPid<M>> ch, std::unordered_map<AlSym, AlPid<M>> zs) {
  return make_dsupstate(ch, zs, st.restart_ts, st.max_restarts, st.max_seconds);
}

/// Forget a zombie child once its exit or down notice proves it is gone.
// local
template <typename M = AlVal>
[[nodiscard]] DsupState<M> dsup_reap_zombie(DsupState<M> st, AlPid<M> dead) {
  const auto zs = st.zombies;
  const auto zid = dsup_find_id_by_pid(al_map_keys(zs), zs, dead);
  if (al_is_null(zid)) {
    return st;
  } else {
    return dsup_with(st, st.children, al_del(zs, zid));
  }
}

/// Dynamic supervisor loop with captured child body closure for child (re)spawning.
// local
// effects: (!io !actors !ef)
template <typename M = AlVal, typename R = AlVal>
[[nodiscard]] AlSym dsup_loop(std::type_identity_t<std::function<R(AlSym)>> body, DsupState<M> st) {
  const AlPid<DynSupCmd<M>> me = al_self();
  const auto children = st.children;
  const auto zombies = st.zombies;
  const auto xar_msg = al_recv(); // recv-match
  if (const auto* xar_v = al_get_if<DynSupStartChild>(xar_msg)) {
    const auto ref_2 = xar_v->ref;
    const auto from = xar_v->reply_to;
    const auto cid = xar_v->id;
    if (al_has(children, cid) || al_has(zombies, cid)) {
      (void)(al_send(from, DynSupStarted{ref_2, std::nullopt}));
      return dsup_loop(body, st);
    } else {
      const auto cpid = dsup_spawn_child(me, body, cid);
      (void)(al_send(from, DynSupStarted{ref_2, cpid}));
      return dsup_loop(body, dsup_with(st, al_put(children, cid, cpid), zombies));
    }
  }
  if (const auto* xar_v = al_get_if<DynSupTermChild>(xar_msg)) {
    const auto ref_2 = xar_v->ref;
    const auto from = xar_v->reply_to;
    const auto cid = xar_v->id;
    if (!(al_has(children, cid))) {
      (void)(al_send(from, DynSupTermed{ref_2, false}));
      return dsup_loop(body, st);
    } else {
      const auto cpid = al_get(children, cid);
      const auto dead = dsup_kill_all(al_put(AlMap{}, cid, cpid), int64_t{5000});
      (void)(al_send(from, DynSupTermed{ref_2, al_truthy(dead)}));
      return dsup_loop(
        body,
        dsup_with(
          st,
          al_del(children, cid),
          al_if(al_truthy(dead), [&]() { return zombies; }, [&]() { return al_put(zombies, cid, cpid); })
        )
      );
    }
  }
  if (const auto* xar_v = al_get_if<DynSupWhichChildren>(xar_msg)) {
    const auto ref_2 = xar_v->ref;
    const auto from = xar_v->reply_to;
    (void)(al_send(from, DynSupChildren{ref_2, dsup_children_list(al_map_keys(children), children, {})}));
    return dsup_loop(body, st);
  }
  if (const auto* xar_v = al_get_if<DynSupStop>(xar_msg)) {
    const auto ref_2 = xar_v->ref;
    const auto from = xar_v->reply_to;
    (void)(dsup_kill_both(children, zombies, int64_t{5000}));
    (void)(al_send(from, DynSupStopped{ref_2}));
    return al_sym("stopped");
  }
  if (al_is_pair(xar_msg) &&
    al_eq(al_head(xar_msg), al_sym("down")) &&
    (al_is_pair(al_tail(xar_msg)) &&
      (al_is_pair(al_tail(al_tail(xar_msg))) && al_is_null(al_tail(al_tail(al_tail(xar_msg))))))) {
    const auto dead_pid = al_head(al_tail(xar_msg));
    return dsup_loop(
      body,
      al_if(al_is_pid(dead_pid), [&]() { return dsup_reap_zombie(st, dead_pid); }, [&]() { return st; })
    );
  }
  if (al_is_pair(xar_msg) &&
    al_eq(al_head(xar_msg), al_sym("exit")) &&
    (al_is_pair(al_tail(xar_msg)) &&
      (al_is_pair(al_tail(al_tail(xar_msg))) && al_is_null(al_tail(al_tail(al_tail(xar_msg))))))) {
    const auto dead_pid = al_head(al_tail(xar_msg));
    const auto reason = al_head(al_tail(al_tail(xar_msg)));
    const auto cid = al_if(al_is_pid(dead_pid), [&]() { return dsup_find_id_by_pid(al_map_keys(children), children, dead_pid); }, [&]() { return nullptr; });
    if (al_is_null(cid)) {
      return dsup_loop(
        body,
        al_if(al_is_pid(dead_pid), [&]() { return dsup_reap_zombie(st, dead_pid); }, [&]() { return st; })
      );
    } else if (al_eq(reason, al_sym("normal"))) {
      return dsup_loop(body, dsup_with(st, al_del(children, cid), zombies));
    } else {
      const auto now = al_sys_time_ns();
      const auto win_sec = [&]() -> AlVal {
        const auto s0 = st.max_seconds;
        if (s0 < int64_t{1}) {
          return int64_t{1};
        } else if (s0 > int64_t{1000000000}) {
          return int64_t{1000000000};
        } else {
          return s0;
        }
      }();
      const auto window_ns = al_fx_mul(win_sec, int64_t{1000000000});
      const auto recent = al_cons(now, dsup_prune_ts(st.restart_ts, now, window_ns, {}));
      if (al_len(recent) > st.max_restarts) {
        (void)(dsup_kill_both(al_del(children, cid), zombies, int64_t{5000}));
        return al_sym("max-restarts");
      } else {
        const auto new_pid = dsup_spawn_child(me, body, cid);
        return dsup_loop(
          body,
          make_dsupstate(
            al_put(children, cid, new_pid),
            zombies,
            recent,
            st.max_restarts,
            st.max_seconds
          )
        );
      }
    }
  }
  return dsup_loop(body, st);
}

/// Spawn a dynamic supervisor whose children run child-body (given the child id) under a sliding
/// restart-intensity window; each child is linked to the supervisor before its body starts.
// effects: (!io !actors !ef)
template <typename M = AlVal, typename R = AlVal>
[[nodiscard]] AlPid<DynSupCmd<M>> dyn_sup_start(int64_t max_restarts, int64_t max_seconds, std::type_identity_t<std::function<R(AlSym)>> child_body) {
  if (max_restarts < int64_t{0}) {
    throw std::runtime_error(al_str(al_cat("dyn-sup: max-restarts must be >= 0, got: ", al_str(max_restarts))));
  } else if (max_seconds < int64_t{1}) {
    throw std::runtime_error(al_str(al_cat("dyn-sup: max-seconds must be >= 1, got: ", al_str(max_seconds))));
  } else {
    const auto wsec = ((max_seconds > int64_t{1000000000}) ? int64_t{1000000000} : max_seconds);
    return al_spawn([=]() -> AlVal {
      (void)(sup::trap_exit(true));
      return dsup_loop(child_body, make_dsupstate(AlMap{}, AlMap{}, nullptr, max_restarts, wsec));
    }, nullptr);
  }
}

/// Discard dynamic-supervisor replies left over from earlier timed-out calls.
// local
// effects: !actors
template <typename M = AlVal>
[[nodiscard]] bool dsup_flush_stale() {
  const auto xar_msg = al_recv_timeout(int64_t{0}); // recv-match
  if (al_is_null(xar_msg)) {
    return true;
  } else {
    const auto xar_m = al_at_c<1>(xar_msg);
    if (const auto* xar_v = al_get_if<DynSupStarted>(xar_m)) {
      (void)xar_v;
      return dsup_flush_stale();
    }
    if (const auto* xar_v = al_get_if<DynSupTermed>(xar_m)) {
      (void)xar_v;
      return dsup_flush_stale();
    }
    if (const auto* xar_v = al_get_if<DynSupChildren>(xar_m)) {
      (void)xar_v;
      return dsup_flush_stale();
    }
    if (const auto* xar_v = al_get_if<DynSupStopped>(xar_m)) {
      (void)xar_v;
      return dsup_flush_stale();
    }
    return false;
  }
}

/// Emit a synchronous dynamic-supervisor RPC: fast-fail if dead, flush stale replies, match on fresh ref.
// macro
[[nodiscard]] AlVal dsup_rpc(auto sup_pid, auto msg_ctor, auto msg_args, auto reply_ctor, auto has_val) {
  const auto reply_pat = al_if(al_truthy(has_val), [&]() { return al_list(reply_ctor, al_sym("r2"), al_sym("val")); }, [&]() { return al_list(reply_ctor, al_sym("r2")); });
  const auto reply_res = (al_truthy(has_val) ? al_sym("val") : true);
  return al_list(
    al_sym("if"),
    al_list(al_sym("not"), al_list(al_sym("__acr_rt_pid_alive"), sup_pid)),
    nullptr,
    al_list(
      al_sym("progn"),
      al_list(al_sym("dsup-flush-stale")),
      al_list(
        al_sym("let*"),
        al_list(
          al_list(
            al_list(
              al_sym("me"),
              al_list(al_sym("pid"), al_list(al_sym("dynsupreply"), al_sym("m")))
            ),
            sexp(al_sym("self"))
          ),
          sexp(al_sym("ref"), sexp(al_sym("otp-fresh-ref")))
        ),
        al_list(
          al_sym("send"),
          sup_pid,
          al_cons(msg_ctor, al_cons(al_sym("ref"), al_cons(al_sym("me"), msg_args)))
        ),
        al_list(
          al_sym("recv-match"),
          al_list(
            reply_pat,
            al_sym(":when"),
            sexp(al_sym("fx="), al_sym("r2"), al_sym("ref")),
            reply_res
          ),
          sexp(sexp(al_sym(":after"), int64_t{10000}), nullptr)
        )
      )
    )
  );
}

/// Request the dynamic supervisor to start a new child by id; nil if the id is taken or still dying.
// effects: (!io !actors)
template <typename M = AlVal>
[[nodiscard]] std::optional<AlPid<M>> dyn_sup_start_child(AlPid<DynSupCmd<M>> sup_pid, AlSym id) {
  return dsup_rpc(sup_pid, dynsupstartchild, id(), dynsupstarted, true);
}

/// Terminate a child by id; t only when its death was confirmed, nil if unknown or not yet dead.
// effects: (!io !actors)
template <typename M = AlVal>
[[nodiscard]] bool dyn_sup_terminate_child(AlPid<DynSupCmd<M>> sup_pid, AlSym id) {
  return al_truthy(dsup_rpc(sup_pid, dynsuptermchild, id(), dynsuptermed, true));
}

/// Query the dynamic supervisor for the current list of children as (list (pair sym pid)).
// effects: (!io !actors)
template <typename M = AlVal>
[[nodiscard]] std::vector<std::pair<AlSym, AlPid<M>>> dyn_sup_which_children(AlPid<DynSupCmd<M>> sup_pid) {
  return dsup_rpc(sup_pid, dynsupwhichchildren, nullptr, dynsupchildren, true);
}

/// Cleanly stop the dynamic supervisor, killing all children concurrently (5 s shared deadline).
// effects: (!io !actors)
template <typename M = AlVal>
[[nodiscard]] bool dyn_sup_stop(AlPid<DynSupCmd<M>> sup_pid) {
  return al_truthy(dsup_rpc(sup_pid, dynsupstop, nullptr, dynsupstopped, nullptr));
}

/// Emit a make-tpstate expression replacing only the specified (:field expr) pairs on st.
// macro
[[nodiscard]] AlVal upd_tpstate(auto st, const std::vector<AlVal>& updates) {
  const auto sv = al_if(al_is_sym(st), [&]() { return st; }, [&]() { return al_sym("__tp_st"); });
  const auto fields = al_list(
    al_cons(al_sym(":idle"), al_sym("tpstate-idle")),
    al_cons(al_sym(":all"), al_sym("tpstate-all")),
    al_cons(al_sym(":busy"), al_sym("tpstate-busy")),
    al_cons(al_sym(":front"), al_sym("tpstate-front")),
    al_cons(al_sym(":back"), al_sym("tpstate-back")),
    al_cons(al_sym(":npend"), al_sym("tpstate-npend")),
    al_cons(al_sym(":max-pend"), al_sym("tpstate-max-pend"))
  );
  const auto find_upd = [=](auto self, auto f, auto acc_fn, auto us) -> AlVal {
    if (al_is_null(us)) {
      return al_list(acc_fn, sv);
    } else if (al_eq(al_head(al_head(us)), f)) {
      return al_head(al_tail(al_head(us)));
    } else {
      return self(self, f, acc_fn, al_tail(us));
    }
  };
  const auto args = [=](auto self, auto fs, auto acc) -> AlVal {
    if (al_is_null(fs)) {
      return al_reverse(acc);
    } else {
      return self(
        self,
        al_tail(fs),
        al_cons(find_upd(find_upd, al_head(al_head(fs)), al_tail(al_head(fs)), updates), acc)
      );
    }
  };
  const auto form = al_cons(al_sym("make-tpstate"), args(args, fields, nullptr));
  if (al_is_sym(st)) {
    return form;
  } else {
    return al_list(al_sym("let"), al_list(al_list(sv, st)), form);
  }
}

/// Worker actor loop: executes captured worker-fn on submitted args and reports results to the pool.
// local
// effects: (!actors !e)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] AlSym tp_worker_loop(AlPid<TaskPoolCmd<A, R>> pool, std::type_identity_t<std::function<R(A)>> worker_fn) {
  const AlPid<TpWorkerCmd<A, R>> me = al_self();
  const auto xar_msg = al_recv(); // recv-match
  if (const auto* xar_v = al_get_if<TpRunTask>(xar_msg)) {
    const auto ref_2 = xar_v->ref;
    const auto caller = xar_v->caller;
    const auto arg = xar_v->arg;
    {
      const auto result = worker_fn(arg);
      (void)(al_send(pool, TpDone{ref_2, caller, result, me}));
    }
    return tp_worker_loop(pool, worker_fn);
  }
  if (const auto* xar_v = al_get_if<TpWorkerStop>(xar_msg)) {
    (void)xar_v;
    return al_sym("stopped");
  }
  return tp_worker_loop(pool, worker_fn);
}

/// Send stop signal to all workers.
// local
// effects: !actors
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] bool tp_stop_workers(std::vector<AlPid<TpWorkerCmd<A, R>>> ws) {
  if (al_list_empty(ws)) {
    return true;
  } else {
    (void)(al_send(al_head(ws), TpWorkerStop<AlVal, AlVal>{}));
    return tp_stop_workers(al_tail(ws));
  }
}

/// Remove a specific worker pid from a worker list.
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] std::vector<AlPid<TpWorkerCmd<A, R>>> tp_remove_worker(std::vector<AlPid<TpWorkerCmd<A, R>>> ws, AlPid<TpWorkerCmd<A, R>> target, std::vector<AlPid<TpWorkerCmd<A, R>>> acc) {
  if (al_list_empty(ws)) {
    return al_reverse(acc);
  } else if (al_equal(al_head(ws), target)) {
    return tp_remove_worker(al_tail(ws), target, acc);
  } else {
    return tp_remove_worker(al_tail(ws), target, al_cons(al_head(ws), acc));
  }
}

/// True when pid is a member of the worker list.
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] bool tp_member(std::vector<AlPid<TpWorkerCmd<A, R>>> ws, AlPid<TpWorkerCmd<A, R>> target) {
  if (al_list_empty(ws)) {
    return false;
  } else if (al_equal(al_head(ws), target)) {
    return true;
  } else {
    return tp_member(al_tail(ws), target);
  }
}

/// Spawn one worker linked to the (exit-trapping) pool, so worker death reaches the pool as an
/// exit message and pool death takes its workers down; links leave no residue on the pool.
// local
// effects: (!actors !e)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] AlPid<TpWorkerCmd<A, R>> tp_spawn_worker(AlPid<TaskPoolCmd<A, R>> pool, std::type_identity_t<std::function<R(A)>> worker_fn) {
  const AlPid<TpWorkerCmd<A, R>> w = al_spawn([=]() -> AlVal {
    return tp_worker_loop(pool, worker_fn);
  }, nullptr);
  (void)(sup::link(w));
  return w;
}

/// Spawn n linked worker actors, collecting their typed pids.
// local
// effects: (!actors !e)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] std::vector<AlPid<TpWorkerCmd<A, R>>> tp_spawn_workers(AlPid<TaskPoolCmd<A, R>> pool, std::type_identity_t<std::function<R(A)>> worker_fn, int64_t n, std::vector<AlPid<TpWorkerCmd<A, R>>> acc) {
  if (n <= int64_t{0}) {
    return acc;
  } else {
    return tp_spawn_workers(
      pool,
      worker_fn,
      al_fx_sub(n, int64_t{1}),
      al_cons(tp_spawn_worker(pool, worker_fn), acc)
    );
  }
}

/// Keep only non-expired pending tasks in FIFO order, counting how many survive.
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] std::pair<std::vector<TpPending<A, R>>, int64_t> tp_filter_live(std::vector<TpPending<A, R>> xs, int64_t now, std::vector<TpPending<A, R>> acc, int64_t n) {
  if (al_list_empty(xs)) {
    return std::pair<std::vector<TpPending<A, R>>, int64_t>{al_reverse(acc), n};
  } else {
    const auto task = al_head(xs);
    const auto dl = task.deadline;
    if ((dl > int64_t{0}) && (now > dl)) {
      return tp_filter_live(al_tail(xs), now, acc, n);
    } else {
      return tp_filter_live(al_tail(xs), now, al_cons(task, acc), al_fx_add(n, int64_t{1}));
    }
  }
}

/// Purge expired entries from both pending lists before enforcing max-pend so dead tasks cannot cause TpFull.
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] TpState<A, R> tp_purge_expired(TpState<A, R> st, int64_t now) {
  const auto all = al_append(st.front, al_reverse(st.back));
  const auto kept = tp_filter_live(all, now, {}, int64_t{0});
  return upd_tpstate(st, _front(al_head(kept)), _back(nullptr), _npend(al_tail(kept)));
}

/// Pop the next pending task whose caller has not given up, dropping expired ones; returns
/// (pair task-or-nil state).
// local
// effects: !io
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] std::pair<std::optional<TpPending<A, R>>, TpState<A, R>> tp_pop_live(TpState<A, R> st) {
  const auto front = st.front;
  const auto back = st.back;
  if (al_is_null(front) && al_is_null(back)) {
    return std::pair<std::optional<TpPending<A, R>>, TpState<A, R>>{nullptr, st};
  } else if (al_is_null(front)) {
    return tp_pop_live(upd_tpstate(st, _front(al_reverse(back)), _back(nullptr)));
  } else {
    const auto task = al_head(front);
    const auto dl = task.deadline;
    const auto st1 = upd_tpstate(st, _front(al_tail(front)), _npend(al_fx_sub(st.npend, int64_t{1})));
    if ((dl > int64_t{0}) && (al_sys_time_ns() > dl)) {
      return tp_pop_live(st1);
    } else {
      return std::pair<std::optional<TpPending<A, R>>, TpState<A, R>>{task, st1};
    }
  }
}

/// Give worker w the next live pending task, or return it to the idle list when the queue is empty.
// local
// effects: (!io !actors)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] TpState<A, R> tp_assign(TpState<A, R> st, AlPid<TpWorkerCmd<A, R>> w) {
  const auto popped = tp_pop_live(st);
  const auto task = al_head(popped);
  const auto st1 = al_tail(popped);
  if (al_is_null(task)) {
    return upd_tpstate(st1, _idle(al_cons(w, st1.idle)));
  } else {
    (void)(al_send(w, TpRunTask{task.ref, task.caller, task.arg}));
    return upd_tpstate(st1, _busy(al_put(st1.busy, w, make_tpinflight(task.ref, task.caller))));
  }
}

/// Reply TpError to every queued caller.
// local
// effects: !actors
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] bool tp_fail_pending(std::vector<TpPending<A, R>> ps) {
  if (al_list_empty(ps)) {
    return true;
  } else {
    (void)(al_send(al_head(ps).caller, TpError{al_head(ps).ref}));
    return tp_fail_pending(al_tail(ps));
  }
}

/// Reply TpError to every caller with a task in flight.
// local
// effects: !actors
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] bool tp_fail_busy(std::vector<AlPid<TpWorkerCmd<A, R>>> ks, std::unordered_map<AlPid<TpWorkerCmd<A, R>>, TpInFlight<R>> busy) {
  if (al_list_empty(ks)) {
    return true;
  } else {
    const auto inf = al_get(busy, al_head(ks));
    (void)(al_send(inf.caller, TpError{inf.ref}));
    return tp_fail_busy(al_tail(ks), busy);
  }
}

/// Pool dispatcher recv-match TCO loop: bounded admission, validated completions, and replacement
/// of any dead worker (busy or idle) so capacity is never lost.
// local
// effects: (!io !actors !e)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] AlSym tp_pool_loop(AlPid<TaskPoolCmd<A, R>> pool_self, std::type_identity_t<std::function<R(A)>> worker_fn, TpState<A, R> st) {
  const auto idle = st.idle;
  const auto busy = st.busy;
  const auto xar_msg = al_recv(); // recv-match
  if (const auto* xar_v = al_get_if<TpSubmit>(xar_msg)) {
    const auto ref_2 = xar_v->ref;
    const auto caller = xar_v->caller;
    const auto arg = xar_v->arg;
    const auto dl = xar_v->deadline;
    const auto now = al_sys_time_ns();
    if ((dl > int64_t{0}) && (now > dl)) {
      return tp_pool_loop(pool_self, worker_fn, st);
    } else if (!al_is_null(idle)) {
      const auto w = al_head(idle);
      (void)(al_send(w, TpRunTask{ref_2, caller, arg}));
      return tp_pool_loop(
        pool_self,
        worker_fn,
        upd_tpstate(
          st,
          _idle(al_tail(idle)),
          _busy(al_put(busy, w, make_tpinflight(ref_2, caller)))
        )
      );
    } else {
      const auto st1 = al_if((st.npend >= st.max_pend), [&]() { return tp_purge_expired(st, now); }, [&]() { return st; });
      if (st1.npend >= st1.max_pend) {
        (void)(al_send(caller, TpFull{ref_2}));
        return tp_pool_loop(pool_self, worker_fn, st1);
      } else {
        return tp_pool_loop(
          pool_self,
          worker_fn,
          upd_tpstate(
            st1,
            _back(al_cons(make_tppending(ref_2, caller, arg, dl), st1.back)),
            _npend(al_fx_add(st1.npend, int64_t{1}))
          )
        );
      }
    }
  }
  if (const auto* xar_v = al_get_if<TpDone>(xar_msg)) {
    const auto ref_2 = xar_v->ref;
    const auto caller = xar_v->caller;
    const auto result = xar_v->val;
    const auto worker_pid = xar_v->worker;
    if (al_has(busy, worker_pid) &&
      ((al_get(busy, worker_pid)).ref == ref_2) &&
      al_equal((al_get(busy, worker_pid)).caller, caller)) {
      (void)(al_send(caller, TpResult{ref_2, result}));
      return tp_pool_loop(
        pool_self,
        worker_fn,
        tp_assign(upd_tpstate(st, _busy(al_del(busy, worker_pid))), worker_pid)
      );
    } else {
      return tp_pool_loop(pool_self, worker_fn, st);
    }
  }
  if (al_is_pair(xar_msg) &&
    al_eq(al_head(xar_msg), al_sym("exit")) &&
    (al_is_pair(al_tail(xar_msg)) &&
      (al_is_pair(al_tail(al_tail(xar_msg))) && al_is_null(al_tail(al_tail(al_tail(xar_msg))))))) {
    const auto dead_w = al_head(al_tail(xar_msg));
    if (al_is_pid(dead_w) && tp_member(st.all, dead_w)) {
      const auto busy1 = [&]() -> AlVal {
        if (al_has(busy, dead_w)) {
          const auto inf = al_get(busy, dead_w);
          (void)(al_send(inf.caller, TpError{inf.ref}));
          return al_del(busy, dead_w);
        } else {
          return busy;
        }
      }();
      const auto idle1 = tp_remove_worker(idle, dead_w, {});
      const auto all1 = tp_remove_worker(st.all, dead_w, {});
      const auto new_w = tp_spawn_worker(pool_self, worker_fn);
      return tp_pool_loop(
        pool_self,
        worker_fn,
        tp_assign(
          upd_tpstate(st, _idle(idle1), _all(al_cons(new_w, all1)), _busy(busy1)),
          new_w
        )
      );
    } else {
      return tp_pool_loop(pool_self, worker_fn, st);
    }
  }
  if (const auto* xar_v = al_get_if<TpPoolStop>(xar_msg)) {
    (void)xar_v;
    (void)(tp_fail_busy(al_map_keys(busy), busy));
    (void)(tp_fail_pending(st.front));
    (void)(tp_fail_pending(al_reverse(st.back)));
    (void)(tp_stop_workers(st.all));
    return al_sym("stopped");
  }
  return tp_pool_loop(pool_self, worker_fn, st);
}

/// Start a task pool with at least 1 worker and at most max-pending queued tasks (>= 1);
/// submissions beyond the bound are rejected immediately instead of growing the queue.
// effects: (!io !actors !e)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] AlPid<TaskPoolCmd<A, R>> task_pool_start_opts(int64_t workers, int64_t max_pending, std::type_identity_t<std::function<R(A)>> worker_fn) {
  const auto n = ((workers < int64_t{1}) ? int64_t{1} : workers);
  const auto cap = ((max_pending < int64_t{1}) ? int64_t{1} : max_pending);
  return al_spawn([=]() -> AlVal {
    (void)(sup::trap_exit(true));
    const AlPid<TaskPoolCmd<A, R>> me = al_self();
    const auto ws = tp_spawn_workers(me, worker_fn, n, {});
    return tp_pool_loop(
      me,
      worker_fn,
      make_tpstate(ws, ws, AlMap{}, nullptr, nullptr, int64_t{0}, cap)
    );
  }, nullptr);
}

/// Start a task pool with at least 1 worker green actor and the default 1024-task queue bound.
// effects: (!io !actors !e)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] AlPid<TaskPoolCmd<A, R>> task_pool_start(int64_t workers, std::type_identity_t<std::function<R(A)>> worker_fn) {
  return task_pool_start_opts(workers, int64_t{1024}, worker_fn);
}

/// Discard task-pool replies left over from earlier timed-out submissions (submits are synchronous).
// local
// effects: !actors
template <typename R = AlVal>
[[nodiscard]] bool tp_flush_stale() {
  const auto xar_msg = al_recv_timeout(int64_t{0}); // recv-match
  if (al_is_null(xar_msg)) {
    return true;
  } else {
    const auto xar_m = al_at_c<1>(xar_msg);
    if (const auto* xar_v = al_get_if<TpResult>(xar_m)) {
      (void)xar_v;
      return tp_flush_stale();
    }
    if (const auto* xar_v = al_get_if<TpError>(xar_m)) {
      (void)xar_v;
      return tp_flush_stale();
    }
    if (const auto* xar_v = al_get_if<TpFull>(xar_m)) {
      (void)xar_v;
      return tp_flush_stale();
    }
    return false;
  }
}

/// Wait in a task-pool submit proxy for the pool reply, pool exit (link/monitor), or timeout.
// local
// effects: (!io !actors)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] TaskPoolReply<R> tp_proxy_wait(AlPid<TaskPoolCmd<A, R>> pool, int64_t ref, int64_t mref, int64_t timeout_ms) {
  return recv_match_opt(
    timeout_ms,
    timeout_ms,
    TpError{ref},
    (TpResult{r2, result})(al_sym(":when"), (r2 == ref), TpResult{ref, result}),
    TpError{r2}(al_sym(":when"), (r2 == ref), TpError{ref}),
    TpFull{r2}(al_sym(":when"), (r2 == ref), TpFull{ref}),
    (al_list(al_sym("exit"), p, _))(al_sym(":when"), al_equal(p, pool), TpError{ref}),
    (al_list(al_sym(":down"), mr, _, _))(al_sym(":when"), ((mref > int64_t{0}) && al_equal(mr, mref)), TpError{ref})
  );
}

/// One-shot submit proxy: sends TpSubmit before linking pool (so a send failure cannot propagate an
/// abnormal exit into pool), then watches pool via a removable link or remote monitor.
// local
// effects: (!io !actors)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] AlSym tp_submit_proxy(AlPid<TaskPoolCmd<A, R>> pool, A arg, int64_t ref, int64_t dl, AlPid<TaskPoolReply<R>> caller, int64_t timeout_ms) {
  (void)(sup::trap_exit(true));
  const AlPid<TaskPoolReply<R>> me = al_self();
  if (!_x_acr_rt_pid_alive(pool)) {
    (void)(al_send(caller, TpError{ref}));
    return al_sym("noproc");
  } else {
    (void)(al_send(pool, TpSubmit{ref, me, arg, dl}));
    (void)(sup::link(pool));
    const auto early = [&]() -> AlVal {
      const auto xar_msg = al_recv_timeout(int64_t{0}); // recv-match
      if (al_is_null(xar_msg)) {
        return nullptr;
      } else {
        const auto xar_m = al_at_c<1>(xar_msg);
        if (const auto* xar_v = al_get_if<TpResult>(xar_m)) {
          const auto r2 = xar_v->ref;
          const auto result = xar_v->val;
          if (r2 == ref) {
            return TpResult{ref, result};
          }
        }
        if (const auto* xar_v = al_get_if<TpError>(xar_m)) {
          const auto r2 = xar_v->ref;
          if (r2 == ref) {
            return TpError{ref};
          }
        }
        if (const auto* xar_v = al_get_if<TpFull>(xar_m)) {
          const auto r2 = xar_v->ref;
          if (r2 == ref) {
            return TpFull{ref};
          }
        }
        return nullptr;
      }
    }();
    if (!al_is_null(early)) {
      (void)(sup::unlink(pool));
      (void)(al_send(caller, early));
      return al_sym("done");
    } else {
      const auto mref = [&]() -> AlVal {
        const auto xar_msg = al_recv_timeout(int64_t{0}); // recv-match
        if (al_is_null(xar_msg)) {
          return int64_t{0};
        } else {
          const auto xar_m = al_at_c<1>(xar_msg);
          if (al_is_pair(xar_m) &&
            al_eq(al_head(xar_m), al_sym("exit")) &&
            (al_is_pair(al_tail(xar_m)) &&
              (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
            const auto p = al_head(al_tail(xar_m));
            const auto why = al_head(al_tail(al_tail(xar_m)));
            if (al_equal(p, pool) && al_eq(why, al_sym("noproc"))) {
              const auto m = al_monitor(pool);
              if (al_is_int(m)) {
                return al_fx_add(m, int64_t{0});
              } else {
                return int64_t{-1};
              }
            }
          }
          return nullptr;
        }
      }();
      if (mref < int64_t{0}) {
        const auto late = [&]() -> AlVal {
          const auto xar_msg = al_recv_timeout(int64_t{0}); // recv-match
          if (al_is_null(xar_msg)) {
            return TpError{ref};
          } else {
            const auto xar_m = al_at_c<1>(xar_msg);
            if (const auto* xar_v = al_get_if<TpResult>(xar_m)) {
              const auto r2 = xar_v->ref;
              const auto result = xar_v->val;
              if (r2 == ref) {
                return TpResult{ref, result};
              }
            }
            if (const auto* xar_v = al_get_if<TpError>(xar_m)) {
              const auto r2 = xar_v->ref;
              if (r2 == ref) {
                return TpError{ref};
              }
            }
            if (const auto* xar_v = al_get_if<TpFull>(xar_m)) {
              const auto r2 = xar_v->ref;
              if (r2 == ref) {
                return TpFull{ref};
              }
            }
            return nullptr;
          }
        }();
        (void)(al_send(caller, late));
        return al_sym("noproc");
      } else {
        const auto rep = tp_proxy_wait(pool, ref, mref, timeout_ms);
        if (mref > int64_t{0}) {
          (void)(otp_demonitor(mref));
        } else {
          (void)(sup::unlink(pool));
        }
        (void)(al_send(caller, rep));
        return al_sym("done");
      }
    }
  }
}

/// Submit a serializable argument and block until result, worker/pool crash, full queue, or timeout
/// (nil for all failures); a task still queued at its deadline is dropped unexecuted.
// effects: (!io !actors)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] std::optional<R> task_pool_submit(AlPid<TaskPoolCmd<A, R>> pool, A arg, int64_t timeout_ms) {
  if (!_x_acr_rt_pid_alive(pool)) {
    return std::nullopt;
  } else {
    (void)(tp_flush_stale());
    const AlPid<TaskPoolReply<R>> me = al_self();
    const auto ref_2 = otp_fresh_ref();
    const auto tms = al_if((timeout_ms < int64_t{0}), [&]() { return int64_t{-1}; }, [&]() { return otp_clamp_ms(timeout_ms); });
    const auto dl = al_if((tms < int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return al_fx_add(al_sys_time_ns(), al_fx_mul(tms, int64_t{1000000})); });
    const auto proxy = al_spawn([=]() -> AlVal {
      return tp_submit_proxy(pool, arg, ref_2, dl, me, tms);
    }, nullptr);
    (void)(al_monitor(proxy));
    return recv_match_opt(
      tms,
      al_fx_add(tms, int64_t{2000}),
      nullptr,
      (TpResult{r2, result})(al_sym(":when"), (r2 == ref_2), otp_await_down(proxy), result),
      TpError{r2}(al_sym(":when"), (r2 == ref_2), otp_await_down(proxy), nullptr),
      TpFull{r2}(al_sym(":when"), (r2 == ref_2), otp_await_down(proxy), nullptr),
      (al_list(al_sym("down"), p, _))(al_sym(":when"), al_equal(p, proxy), nullptr)
    );
  }
}

/// Stop the task pool: queued and in-flight callers get TpError, then all workers stop.
// effects: !actors
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] bool task_pool_stop(AlPid<TaskPoolCmd<A, R>> pool) {
  return al_truthy(al_send(pool, TpPoolStop<AlVal, AlVal>{}));
}

/// Remove a subscriber pid from all topics in the topic map.
// local
template <typename P = AlVal>
[[nodiscard]] std::unordered_map<AlSym, std::unordered_map<P, bool>> ps_evict_from_all(std::unordered_map<AlSym, std::unordered_map<P, bool>> topics, std::vector<AlSym> ks, P dead) {
  if (al_list_empty(ks)) {
    return topics;
  } else {
    const auto k = al_head(ks);
    const auto subs = al_get(topics, k);
    const auto subs1 = al_if(al_has(subs, dead), [&]() { return al_del(subs, dead); }, [&]() { return subs; });
    const auto topics1 = al_if((al_len(subs1) == int64_t{0}), [&]() { return al_del(topics, k); }, [&]() { return al_put(topics, k, subs1); });
    return ps_evict_from_all(topics1, al_tail(ks), dead);
  }
}

/// True when pid is still subscribed to any topic.
// local
template <typename P = AlVal>
[[nodiscard]] bool ps_subscribed_p(std::unordered_map<AlSym, std::unordered_map<P, bool>> topics, std::vector<AlSym> ks, P who) {
  if (al_list_empty(ks)) {
    return false;
  } else if (al_has(al_get(topics, al_head(ks)), who)) {
    return true;
  } else {
    return ps_subscribed_p(topics, al_tail(ks), who);
  }
}

/// Deliver one event, dropping it for a subscriber whose mailbox is full: a send that raises
/// (ALIEN_ACR_MAX_MBOX back-pressure) must never crash the broker shared by every subscriber.
// local
// effects: (!actors !try)
template <typename Q = AlVal>
[[nodiscard]] bool ps_try_send(AlPid<PubSubSubMsg<Q>> sub, PubSubSubMsg<Q> msg) {
  const auto r = al_try([=]() -> bool {
    (void)(al_send(sub, msg));
    return true;
  });
  return (al_is_vec(r) && al_eq(al_at_c<0>(r), al_sym("ok")));
}

/// Send a message to each subscriber pid for a topic (lossy only for overloaded subscribers).
// local
// effects: (!actors !try)
template <typename Q = AlVal>
[[nodiscard]] bool ps_fanout(std::vector<AlPid<PubSubSubMsg<Q>>> ks, AlSym topic, Q payload) {
  if (al_list_empty(ks)) {
    return true;
  } else {
    (void)(ps_try_send(al_head(ks), PsEvent{topic, payload}));
    return ps_fanout(al_tail(ks), topic, payload);
  }
}

/// Cancel and forget the remote monitor of a subscriber that left its last topic. A local monitor (ref 0)
/// cannot be cancelled, so its entry stays until the subscriber's 'down and a re-subscribe reuses it
/// instead of stacking one more uncancellable monitor per subscribe/unsubscribe cycle.
// local
// effects: !actors
template <typename Q = AlVal>
[[nodiscard]] std::unordered_map<AlPid<PubSubSubMsg<Q>>, int64_t> ps_prune(std::unordered_map<AlSym, std::unordered_map<AlPid<PubSubSubMsg<Q>>, bool>> topics, std::unordered_map<AlPid<PubSubSubMsg<Q>>, int64_t> monitored, AlPid<PubSubSubMsg<Q>> who) {
  if (al_has(monitored, who) &&
    (al_get(monitored, who) > int64_t{0}) &&
    (!(ps_subscribed_p(topics, al_map_keys(topics), who)))) {
    (void)(otp_demonitor(al_narrow<int64_t>(al_get(monitored, who))));
    return al_del(monitored, who);
  } else {
    return monitored;
  }
}

/// Give a stopping caller time to drain its mailbox before dropping an undeliverable acknowledgment.
// local
// effects: (!actors !try)
[[nodiscard]] bool ps_ack_stop(AlPid<PubSubReply> to, PubSubReply reply, int64_t retries) {
  const auto r = al_try([=]() -> AlVal {
    return al_send(to, reply);
  });
  if (al_eq(al_at_c<0>(r), al_sym("ok"))) {
    return true;
  } else if (retries <= int64_t{0}) {
    return false;
  } else {
    const auto xar_msg = al_recv_timeout(int64_t{10}); // recv-match
    if (al_is_null(xar_msg)) {
      return ps_ack_stop(to, reply, al_fx_sub(retries, int64_t{1}));
    } else {
      return false;
    }
  }
}

/// Pub-sub monitor bookkeeping without spawning an actor: a local subscriber (monitor ref 0) stays in the
/// monitored set after leaving its last topic, since its runtime monitor cannot be cancelled and a new one
/// per re-subscribe would leak, and a subscriber still in another topic keeps its local or remote entry.
// effects: !actors
[[nodiscard]] bool acr_otp_self_check() {
  const AlPid<PubSubSubMsg<std::string>> who = al_self();
  const auto topics = al_put(AlMap{}, al_sym("other"), al_put(AlMap{}, who, true));
  const auto local = al_put(AlMap{}, who, int64_t{0});
  const auto remote = al_put(AlMap{}, who, int64_t{7});
  return (al_has(ps_prune(AlMap{}, local, who), who) &&
    al_has(ps_prune(topics, local, who), who) &&
    al_has(ps_prune(topics, remote, who), who));
}

/// Pub-sub actor main recv-match TCO loop managing topics, subscribers, and monitors; monitored maps each
/// watched subscriber to its remote monitor ref (pruned on its last unsubscribe) or 0 for a local monitor
/// (kept until its 'down, since the runtime cannot cancel it).
///   Runtime monitor delivery is best effort when the broker mailbox fills;
///   an explicit unsubscribe does not depend on a monitor notice.
// local
// effects: (!actors !try)
template <typename Q = AlVal>
[[nodiscard]] AlSym ps_loop(std::unordered_map<AlSym, std::unordered_map<AlPid<PubSubSubMsg<Q>>, bool>> topics, std::unordered_map<AlPid<PubSubSubMsg<Q>>, int64_t> monitored) {
  const auto xar_msg = al_recv(); // recv-match
  if (const auto* xar_v = al_get_if<PsSubscribe>(xar_msg)) {
    const auto topic = xar_v->topic;
    const auto subscriber = xar_v->sub;
    const auto subs = al_if(al_has(topics, topic), [&]() { return al_get(topics, topic); }, [&]() { return AlMap{}; });
    const auto subs1 = al_put(subs, subscriber, true);
    const auto topics1 = al_put(topics, topic, subs1);
    const auto monitored1 = [&]() -> AlVal {
      if (al_has(monitored, subscriber)) {
        return monitored;
      } else {
        const auto mr = al_monitor(subscriber);
        return al_put(monitored, subscriber, al_if(al_is_int(mr), [&]() { return al_fx_add(mr, int64_t{0}); }, [&]() { return int64_t{0}; }));
      }
    }();
    return ps_loop(topics1, monitored1);
  }
  if (const auto* xar_v = al_get_if<PsUnsubscribe>(xar_msg)) {
    const auto topic = xar_v->topic;
    const auto subscriber = xar_v->sub;
    if (al_has(topics, topic)) {
      const auto subs = al_get(topics, topic);
      const auto subs1 = al_if(al_has(subs, subscriber), [&]() { return al_del(subs, subscriber); }, [&]() { return subs; });
      const auto topics1 = al_if((al_len(subs1) == int64_t{0}), [&]() { return al_del(topics, topic); }, [&]() { return al_put(topics, topic, subs1); });
      return ps_loop(topics1, ps_prune(topics1, monitored, subscriber));
    } else {
      return ps_loop(topics, monitored);
    }
  }
  if (const auto* xar_v = al_get_if<PsPublish>(xar_msg)) {
    const auto topic = xar_v->topic;
    const auto payload = xar_v->payload;
    if (al_has(topics, topic)) {
      const auto subs = al_get(topics, topic);
      (void)(ps_fanout(al_map_keys(subs), topic, payload));
      return ps_loop(topics, monitored);
    } else {
      return ps_loop(topics, monitored);
    }
  }
  if (al_is_pair(xar_msg) &&
    al_eq(al_head(xar_msg), al_sym("down")) &&
    (al_is_pair(al_tail(xar_msg)) &&
      (al_is_pair(al_tail(al_tail(xar_msg))) && al_is_null(al_tail(al_tail(al_tail(xar_msg))))))) {
    const auto dead_pid = al_head(al_tail(xar_msg));
    if (al_is_pid(dead_pid) && al_has(monitored, dead_pid)) {
      return ps_loop(
        ps_evict_from_all(topics, al_map_keys(topics), dead_pid),
        al_del(monitored, dead_pid)
      );
    } else {
      return ps_loop(topics, monitored);
    }
  }
  if (al_is_pair(xar_msg) &&
    al_eq(al_head(xar_msg), al_sym(":down")) &&
    (al_is_pair(al_tail(xar_msg)) &&
      (al_is_pair(al_tail(al_tail(xar_msg))) &&
        (al_is_pair(al_tail(al_tail(al_tail(xar_msg)))) &&
          al_is_null(al_tail(al_tail(al_tail(al_tail(xar_msg))))))))) {
    const auto mr = al_head(al_tail(xar_msg));
    const auto dead_pid = al_head(al_tail(al_tail(xar_msg)));
    if (al_is_pid(dead_pid) &&
      al_has(monitored, dead_pid) &&
      al_equal(al_get(monitored, dead_pid), mr)) {
      return ps_loop(
        ps_evict_from_all(topics, al_map_keys(topics), dead_pid),
        al_del(monitored, dead_pid)
      );
    } else {
      return ps_loop(topics, monitored);
    }
  }
  if (const auto* xar_v = al_get_if<PsStop>(xar_msg)) {
    const auto ref_2 = xar_v->ref;
    const auto from = xar_v->reply_to;
    (void)(ps_ack_stop(from, PubSubStopped{ref_2}, int64_t{50}));
    return al_sym("stopped");
  }
  return ps_loop(topics, monitored);
}

/// Start a pub-sub actor managing topic subscriptions with automatic dead-subscriber eviction; it needs
/// !try because fanout drops (rather than crashes on) events for subscribers whose mailbox is full.
// effects: (!actors !try)
template <typename Q = AlVal>
[[nodiscard]] AlPid<PubSubCmd<Q>> pubsub_start() {
  return al_spawn([=]() -> AlVal {
    return ps_loop(AlMap{}, AlMap{});
  }, nullptr);
}

/// Subscribe a pid to a topic on the pub-sub actor.
// effects: !actors
template <typename Q = AlVal>
[[nodiscard]] bool pubsub_subscribe(AlPid<PubSubCmd<Q>> ps, AlSym topic, AlPid<PubSubSubMsg<Q>> subscriber) {
  return al_truthy(al_send(ps, PsSubscribe{topic, subscriber}));
}

/// Unsubscribe a pid from a topic on the pub-sub actor.
// effects: !actors
template <typename Q = AlVal>
[[nodiscard]] bool pubsub_unsubscribe(AlPid<PubSubCmd<Q>> ps, AlSym topic, AlPid<PubSubSubMsg<Q>> subscriber) {
  return al_truthy(al_send(ps, PsUnsubscribe{topic, subscriber}));
}

/// Publish a message to all subscribers of a topic.
// effects: !actors
template <typename Q = AlVal>
[[nodiscard]] bool pubsub_publish(AlPid<PubSubCmd<Q>> ps, AlSym topic, Q msg) {
  return al_truthy(al_send(ps, PsPublish{topic, msg}));
}

/// Discard pub-sub stop replies left over from earlier timed-out calls.
// local
// effects: !actors
[[nodiscard]] bool ps_flush_stale() {
  const auto xar_msg = al_recv_timeout(int64_t{0}); // recv-match
  if (al_is_null(xar_msg)) {
    return true;
  } else {
    const auto xar_m = al_at_c<1>(xar_msg);
    if (const auto* xar_v = al_get_if<PubSubStopped>(xar_m)) {
      (void)xar_v;
      return ps_flush_stale();
    }
    return false;
  }
}

/// Request broker shutdown and wait for its acknowledgment, preserving unrelated caller messages.
// effects: (!io !actors)
template <typename Q = AlVal>
[[nodiscard]] bool pubsub_stop(AlPid<PubSubCmd<Q>> ps) {
  if (!_x_acr_rt_pid_alive(ps)) {
    return false;
  } else {
    (void)(ps_flush_stale());
    const AlPid<PubSubReply> me = al_self();
    const auto ref_2 = otp_fresh_ref();
    (void)(al_send(ps, PsStop{ref_2, me}));
    const auto xar_msg = al_recv_timeout(int64_t{5000}); // recv-match
    if (al_is_null(xar_msg)) {
      return false;
    } else {
      const auto xar_m = al_at_c<1>(xar_msg);
      if (const auto* xar_v = al_get_if<PubSubStopped>(xar_m)) {
        const auto r2 = xar_v->ref;
        if (r2 == ref_2) {
          return true;
        }
      }
      return false;
    }
  }
}

}  // namespace acr_otp


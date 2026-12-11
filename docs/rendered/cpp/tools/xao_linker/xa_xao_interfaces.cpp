// [Alien pure view (cpp) | 254 fns, 0 structs | 48 effectful]
// effects: sys-exec=5, spawn=3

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
inline void al_assert(bool ok, const char* kind) { if (!ok) throw std::runtime_error(kind); }
inline AlVal al_recv() { return nullptr; }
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
inline std::string al_hmac_sha256(const std::string&, const std::string&) { return std::string(32, '\0'); }
template <typename C> inline std::string al_bytes_concat(const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; for (const auto& s : xs) out += al_str(s); return out;
  } else { (void)xs; return {}; }
}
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
inline int64_t al_bytes_scan_atom(const std::string& s, int64_t i) {
  while (i >= 0 && static_cast<std::size_t>(i) < s.size()) {
    const unsigned char c = static_cast<unsigned char>(s[static_cast<std::size_t>(i)]);
    if (c <= 32 || c == '(' || c == ')' || c == '"' || c == ';') break;
    ++i;
  }
  return i;
}
inline std::string al_bytes_u32(int64_t) { return std::string(4, '\0'); }
template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }
inline std::vector<AlVal> al_try_parse_lisp(const std::string&) { return {}; }
inline std::string al_read_file(const std::string&) { return {}; }
inline std::vector<AlVal> al_sys_exec(const AlVal&, const std::string&) { return {}; }
inline int64_t al_sys_time_ns() { return 0; }
inline AlVal al_sys_stat(const std::string&) { return nullptr; }
inline int64_t al_sys_unlink(const std::string&) { return 0; }
inline AlPid<> al_self() { return 0; }
template <typename... Args> inline AlPid<> al_spawn(Args&&...) { return 0; }
inline AlVal al_send(const AlVal&, const AlVal&) { return nullptr; }

[[nodiscard]] AlVal xal_compile_one_xao_mode(XalStrlist cmd, std::string out_xao2, std::string label, std::string cache_dir, std::string tag, std::string key, std::string ts, XalStrlist dd);
[[nodiscard]] bool xal_xif_trait_method_shape_p(auto m);
[[nodiscard]] bool xal_xif_ref_mark_p(auto m);
[[nodiscard]] bool xal_xif_proper_list_p(auto xs);
[[nodiscard]] bool xal_xif_records_ok_p(auto stk, int64_t n);
[[nodiscard]] AlVal xal_xif_push_elems(auto xs, auto rem);
[[nodiscard]] AlVal xal_xif_stub_param_types(auto ps, auto acc);
[[nodiscard]] bool xal_xif_rec_head_p(auto h);
[[nodiscard]] bool xal_xif_rec_items_ok_p(auto items, auto seen);
[[nodiscard]] AlVal xal_xif_rec_push_types(auto items, auto rem);
[[nodiscard]] std::tuple<AlVal, AlVal> xal_xif_parse(std::string text);
[[nodiscard]] std::tuple<AlVal, AlVal> xal_iface_hdr_loop(auto s, auto i, auto n, auto depth, auto bdepth, auto mode, auto may_if, auto acc);
[[nodiscard]] int64_t xal_xif_last_slash(std::string s, int64_t i, int64_t n, int64_t last);
[[nodiscard]] bool xal_xif_tgen_retry_p(XalStrlist metas);
[[nodiscard]] AlVal xal_xif_meta_dup_key_1(std::string m);
[[nodiscard]] std::vector<AlVal> xal_xif_trait_meth_names(auto ms, std::string tname, std::vector<AlVal> acc);
[[nodiscard]] AlVal xal_xif_trait_collide_loop(int64_t i, int64_t n, XalIdxvecmap imap, std::unordered_map<std::string, XalIntlist> owners, std::unordered_map<std::string, int64_t> mowners, std::unordered_map<std::string, int64_t> iowners, std::unordered_map<std::string, AlVal> sowners, XalStrlist paths);
[[nodiscard]] AlVal xal_parse_xme_meta(std::string txt);
[[nodiscard]] std::vector<AlVal> xal_imported_descs(XalStrlist names, std::string tname, std::vector<AlVal> acc);
[[nodiscard]] std::vector<AlVal> xal_xif_context(XalIdxvecmap imap, int64_t n, XalStrset ovr);
[[nodiscard]] XalStrset xal_stdlib_overrides_bin(std::string tbin, int64_t pos, int64_t n, XalIntmap std_, XalStrset acc);
[[nodiscard]] XalIntlist xal_xif_trig_idxs(std::string tok, std::unordered_map<std::string, XalIntlist> tmap);
[[nodiscard]] XalStrlist xal_xif_meta_items_one(XalStrlist metas, XalStrlist acc);
[[nodiscard]] XalStrlist xal_xif_syms_loop(auto stk, XalStrlist acc);
[[nodiscard]] XalStrset xal_xif_impl_names_loop(AlVal ps, XalVecmap smap, XalStrset acc);
[[nodiscard]] XalStrset xal_xif_mark_sig_names(XalStrlist metas, XalVecmap smap, XalStrset acc);
[[nodiscard]] XalStrset xal_xif_mark_syms(std::vector<AlVal> stk, XalVecmap smap, XalStrset acc, int64_t n);
[[nodiscard]] XalStrset xal_xif_union_keys(XalStrlist xs, XalStrset set);
[[nodiscard]] std::string xal_xif_meta_text_refine(int64_t self, std::string cbin, std::string pbin, std::string ibin, std::vector<AlVal> ictx);
[[nodiscard]] std::string xal_xif_text_of(std::vector<AlVal> ms, std::string cbin, std::vector<AlVal> ictx);

/// Send one initial job to each spawned actor worker and return remaining queued jobs plus active count.
// effects: !actors
template <typename A = AlVal>
[[nodiscard]] std::tuple<AlVal, AlVal> xal_dispatch_init(std::vector<AlPid<>> pids, std::vector<A> jobs, int64_t pending) {
  if (al_list_empty(pids) || al_list_empty(jobs)) {
    return std::make_tuple(jobs, pending);
  } else {
    (void)(al_send(al_head(pids), al_head(jobs)));
    return xal_dispatch_init(al_tail(pids), al_tail(jobs), al_fx_add(pending, int64_t{1}));
  }
}

/// 8a. Parallel Source Content Hashing (keeps 3.5MB+ source strings OFF main thread GC heap!)
/// Read a source file under xa-try, returning nil on I/O error.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xal_read_input(std::string path) {
  const auto result = al_try([=]() -> AlVal {
    return al_read_file(path);
  });
  if (al_eq(al_at_c<0>(result), al_sym("ok"))) {
    return al_at_c<1>(result);
  } else {
    return nullptr;
  }
}

/// Stat and read a non-directory file without !try for worker actor contexts.
// effects: !fs-ro
[[nodiscard]] AlVal xal_read_input_notry(std::string path) {
  const auto st = al_sys_stat(path);
  if (al_is_null(st) || al_truthy(al_nth(int64_t{3}, st))) {
    return nullptr;
  } else {
    return al_read_file(path);
  }
}

/// Stat, read, and SHA-256 hash a worker's assigned batch of source files off the main heap.
// effects: (!fs-ro !try)
[[nodiscard]] std::vector<AlVal> xal_hash_batch_loop(std::vector<XalIntstrpair> items, XalVeclist acc) {
  if (al_list_empty(items)) {
    return std::vector<AlVal>{al_sym("ok"), al_reverse(acc)};
  } else {
    const auto it = al_head(items);
    const auto idx = al_head(it);
    const auto p = al_tail(it);
    const auto st = xal_stat_quiet(p);
    if (al_is_null(st)) {
      return std::vector<AlVal>{al_sym("err"), al_cat("Source file not found or inaccessible: ", p)};
    } else {
      const auto sz = al_head(st);
      const auto mt = al_head(al_tail(st));
      const auto src = xal_read_input(p);
      if (al_is_null(src)) {
        return std::vector<AlVal>{al_sym("err"), al_cat("Cannot read source file: ", p)};
      } else {
        return xal_hash_batch_loop(
          al_tail(items),
          al_cons(std::vector<AlVal>{idx, p, sz, mt, xal_hash16(src)}, acc)
        );
      }
    }
  }
}

/// Actor worker entrypoint that hashes a batch of source files and replies to the coordinator.
// effects: (!fs-ro !actors !try)
[[nodiscard]] AlVal xal_hash_worker_fn(AlPid<> parent, std::vector<XalIntstrpair> batch) {
  return al_send(parent, xal_hash_batch_loop(batch, nullptr));
}

/// Prepend an item into bucket bi of a round-robin worker batch vector.
template <typename A = AlVal>
[[nodiscard]] std::vector<std::vector<A>> xal_bucket_add(std::vector<std::vector<A>> bvec, int64_t bi, A item) {
  return al_put(bvec, bi, al_cons(item, al_at(bvec, bi)));
}

/// Partition manifest paths round-robin across nw worker buckets for parallel content hashing.
[[nodiscard]] std::vector<AlVal> xal_split_batches_loop(XalStrlist paths, int64_t idx, int64_t nw, std::vector<std::vector<XalIntstrpair>> bvec) {
  const std::vector<AlVal> result = [&]() -> std::vector<AlVal> {
    if (al_is_null(paths)) {
      return al_narrow<std::vector<AlVal>>(bvec);
    } else {
      const auto bi = al_mod(idx, nw);
      return xal_split_batches_loop(
        al_tail(paths),
        al_fx_add(idx, int64_t{1}),
        nw,
        xal_bucket_add(bvec, bi, al_cons(idx, al_head(paths)))
      );
    }
  }();
  al_assert((!al_list_empty(al_list(xal_intstrpair))), "ensures");
  return result;
}

/// Allocate a vector of n nil slots to hold worker job buckets.
[[nodiscard]] std::vector<AlVal> xal_make_nil_vec_loop(int64_t n, std::vector<std::vector<XalIntstrpair>> acc) {
  const std::vector<AlVal> result = [&]() -> std::vector<AlVal> {
    if (n <= int64_t{0}) {
      return al_vec_from_list(acc);
    } else {
      return xal_make_nil_vec_loop(al_fx_sub(n, int64_t{1}), al_cons(nullptr, acc));
    }
  }();
  al_assert((!al_list_empty(al_list(xal_intstrpair))), "ensures");
  return result;
}

/// Spawn one content-hashing actor per populated bucket.
// effects: (!fs-ro !actors !try)
[[nodiscard]] AlVal xal_spawn_hash_batches(std::vector<std::vector<XalIntstrpair>> bvec, int64_t i, int64_t nw, AlPid<> parent) {
  if (i >= nw) {
    return nullptr;
  } else {
    (void)(al_spawn(xal_hash_worker_fn, al_list(parent, al_reverse(al_at(bvec, i)))));
    return xal_spawn_hash_batches(bvec, al_fx_add(i, int64_t{1}), nw, parent);
  }
}

/// Merge a worker's returned (idx, path, size, mtime, hash16) records into the index map.
[[nodiscard]] XalIdxvecmap xal_insert_hash_batch(XalVeclist ents, XalIdxvecmap hmap) {
  if (al_is_null(ents)) {
    return hmap;
  } else {
    const auto e = al_head(ents);
    return xal_insert_hash_batch(al_tail(ents), al_put(hmap, al_at_c<0>(e), e));
  }
}

/// Collect results from all spawned hashing workers, preserving the first I/O error if any.
// effects: !actors
[[nodiscard]] std::tuple<AlVal, AlVal> xal_recv_hash_batches(int64_t rem, XalIdxvecmap hmap, auto first_err) {
  if (rem <= int64_t{0}) {
    return std::make_tuple(hmap, first_err);
  } else {
    const auto res = [&]() -> AlVal {
      const auto xar_msg = al_recv(); // recv-match
      if (al_is_vec(xar_msg) && (al_len(xar_msg) == int64_t{2}) && al_eq(al_at_c<0>(xar_msg), al_sym("err")) && true) {
        const auto msg = al_at_c<1>(xar_msg);
        return al_cons(nullptr, msg);
      }
      if (al_is_vec(xar_msg) && (al_len(xar_msg) == int64_t{2}) && al_eq(al_at_c<0>(xar_msg), al_sym("ok")) && true) {
        const auto items = al_at_c<1>(xar_msg);
        return al_cons(true, items);
      }
      return nullptr;
    }();
    if (al_truthy(al_head(res))) {
      return xal_recv_hash_batches(
        al_fx_sub(rem, int64_t{1}),
        xal_insert_hash_batch(al_tail(res), hmap),
        first_err
      );
    } else {
      return xal_recv_hash_batches(
        al_fx_sub(rem, int64_t{1}),
        hmap,
        al_or(first_err, [&]() -> AlVal { return al_tail(res); })
      );
    }
  }
}

/// Reconstruct the manifest-ordered fstats list from the index-keyed hash result map.
[[nodiscard]] XalVeclist xal_collect_ordered_fstats(XalIdxvecmap hmap, int64_t i, int64_t n, XalVeclist acc) {
  if (i >= n) {
    return al_reverse(acc);
  } else {
    return xal_collect_ordered_fstats(
      hmap,
      al_fx_add(i, int64_t{1}),
      n,
      al_cons(al_get(hmap, i), acc)
    );
  }
}

/// Stat, read, and SHA-256 hash manifest source files sequentially, retaining in-memory sources up to 4 MiB total.
// effects: (!fs-ro !try)
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xal_hash_seq_fstats_srcs(XalStrlist paths, int64_t idx, XalVeclist acc, auto src_map, int64_t tot_sz) {
  if (al_is_null(paths)) {
    return std::make_tuple(al_reverse(acc), src_map, nullptr);
  } else {
    const auto p = al_head(paths);
    const auto st = xal_stat_quiet(p);
    if (al_is_null(st)) {
      return std::make_tuple(nullptr, nullptr, al_cat("Source file not found or inaccessible: ", p));
    } else {
      const auto sz = al_head(st);
      const auto mt = al_head(al_tail(st));
      const auto src = xal_read_input(p);
      if (al_is_null(src)) {
        return std::make_tuple(nullptr, nullptr, al_cat("Cannot read source file: ", p));
      } else {
        const auto ntot = al_fx_add(tot_sz, al_len(src));
        const auto nsmap = al_if(((!al_is_null(src_map)) && (ntot <= int64_t{4194304})), [&]() { return al_put(src_map, idx, src); }, [&]() { return nullptr; });
        return xal_hash_seq_fstats_srcs(
          al_tail(paths),
          al_fx_add(idx, int64_t{1}),
          al_cons(std::vector<AlVal>{idx, p, sz, mt, xal_hash16(src)}, acc),
          nsmap,
          ntot
        );
      }
    }
  }
}

/// Estimate source work without reading bytes; an inconclusive stat keeps the existing parallel path.
// local
// effects: (!fs-ro !try)
[[nodiscard]] bool xal_source_work_at_least_p(XalStrlist paths, int64_t remaining) {
  if (al_is_null(paths)) {
    return false;
  } else {
    const auto st = xal_stat_quiet(al_head(paths));
    if (al_is_null(st) || (al_head(st) >= remaining)) {
      return true;
    } else {
      return xal_source_work_at_least_p(al_tail(paths), al_fx_sub(remaining, al_head(st)));
    }
  }
}

/// Keep low-volume sources in RAM to avoid reading and hashing them again after a plan miss.
// effects: (!fs-ro !actors !try)
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xal_hash_all_sources_with_srcs(XalStrlist paths, int64_t workers) {
  const auto n = xal_list_len(paths);
  if ((workers <= int64_t{1}) ||
    (n < int64_t{16}) ||
    ((n <= int64_t{64}) && (!(xal_source_work_at_least_p(paths, int64_t{1048576}))))) {
    return xal_hash_seq_fstats_srcs(paths, int64_t{0}, nullptr, AlMap{}, int64_t{0});
  } else {
    const auto nw = xal_min2(workers, n);
    const auto bvec = xal_split_batches_loop(paths, int64_t{0}, nw, xal_make_nil_vec_loop(nw, {}));
    (void)(xal_spawn_hash_batches(bvec, int64_t{0}, nw, al_self()));
    const auto [hmap, err] = xal_recv_hash_batches(nw, AlMap{}, nullptr);
    if (al_truthy(err)) {
      return std::make_tuple(nullptr, nullptr, err);
    } else {
      return std::make_tuple(xal_collect_ordered_fstats(hmap, int64_t{0}, n, nullptr), nullptr, nullptr);
    }
  }
}

/// 8a2. Parallel Signature Scanning (workers read their own file path, zero main-heap src garbage!)
/// Re-read a source file under xa-try and verify its SHA-256 still matches the pre-hashed expected digest (TOCTOU guard).
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xal_read_matching_source(std::string path, std::string expected) {
  const auto source = xal_read_input(path);
  if (al_truthy(source) && al_equal(xal_hash16(source), expected)) {
    return source;
  } else {
    return nullptr;
  }
}

/// Re-read a source file without !try and verify its SHA-256 matches the expected digest (TOCTOU guard).
// effects: !fs-ro
[[nodiscard]] AlVal xal_read_matching_source_notry(std::string path, std::string expected) {
  const auto source = xal_read_input_notry(path);
  if (al_truthy(source) && al_equal(xal_hash16(source), expected)) {
    return source;
  } else {
    return nullptr;
  }
}

/// Verify a job's source file has not changed (or reuse pre-verified src-map entry) and run the signature scanner.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xal_scan_matching_source_with(auto job, auto src_map) {
  const auto cached = al_if(al_truthy(src_map), [&]() { return al_get(src_map, al_at_c<0>(job)); }, [&]() { return nullptr; });
  const auto source = al_or(
    cached,
    [&]() -> AlVal {
      return xal_read_matching_source(al_at_c<1>(job), al_at_c<4>(job));
    }
  );
  if (al_is_null(source)) {
    return nullptr;
  } else {
    return xal_scan_summary(source, al_at_c<2>(job), al_at_c<3>(job), al_at_c<4>(job));
  }
}

/// Verify a job's source file has not changed and run the signature scanner to build its XSG8 summary.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xal_scan_matching_source(std::vector<AlVal> job) {
  return xal_scan_matching_source_with(job, nullptr);
}

/// Actor worker loop receiving signature-scan jobs and replying with scanned summaries until nil shutdown.
// effects: (!fs-ro !actors !try)
[[nodiscard]] AlVal xal_scan_worker_loop(AlPid<> parent) {
  const auto cont = [&]() -> AlVal {
    const auto xar_msg = al_recv(); // recv-match
    if (al_is_null(xar_msg)) {
      return nullptr;
    }
    const auto job = xar_msg;
    (void)(al_send(parent, std::vector<AlVal>{
      al_sym("ok"),
      al_self(),
      al_at_c<0>(job),
      xal_scan_matching_source(job),
    }));
    return true;
  }();
  if (al_truthy(cont)) {
    return xal_scan_worker_loop(parent);
  } else {
    return nullptr;
  }
}

/// Coordinator loop feeding signature-scan misses to workers and collecting indexed scan results.
// effects: !actors
[[nodiscard]] std::unordered_map<int64_t, AlVal> xal_scan_pool_loop(XalVeclist rem_jobs, int64_t pending, std::unordered_map<int64_t, AlVal> res_map) {
  if (pending <= int64_t{0}) {
    return res_map;
  } else {
    const auto msg = [&]() -> AlVal {
      const auto xar_msg = al_recv(); // recv-match
      if (al_is_vec(xar_msg) && (al_len(xar_msg) == int64_t{4}) && al_eq(al_at_c<0>(xar_msg), al_sym("ok")) && true && true && true) {
        const auto wpid = al_at_c<1>(xar_msg);
        const auto idx = al_at_c<2>(xar_msg);
        const auto sum = al_at_c<3>(xar_msg);
        return std::vector<AlVal>{wpid, idx, sum};
      }
      return nullptr;
    }();
    const auto wpid = al_at_c<0>(msg);
    const auto idx = al_at_c<1>(msg);
    const auto sum = al_at_c<2>(msg);
    const auto nmap = al_put(res_map, idx, sum);
    if (al_is_null(rem_jobs)) {
      (void)(al_send(wpid, nullptr));
      return xal_scan_pool_loop(nullptr, al_fx_sub(pending, int64_t{1}), nmap);
    } else {
      (void)(al_send(wpid, al_head(rem_jobs)));
      return xal_scan_pool_loop(al_tail(rem_jobs), pending, nmap);
    }
  }
}

/// Scan signature-cache misses sequentially, reusing in-memory src-map entries when available.
// effects: (!fs-ro !try)
[[nodiscard]] std::unordered_map<int64_t, AlVal> xal_run_scan_seq_with(XalVeclist misses, auto src_map, std::unordered_map<int64_t, AlVal> acc) {
  if (al_is_null(misses)) {
    return acc;
  } else {
    const auto job = al_head(misses);
    const auto sum = xal_scan_matching_source_with(job, src_map);
    return xal_run_scan_seq_with(al_tail(misses), src_map, al_put(acc, al_at_c<0>(job), sum));
  }
}

/// Spawn n actor workers for parallel Lisp signature scanning.
// effects: (!fs-ro !actors !try)
[[nodiscard]] std::vector<AlPid<>> xal_spawn_scan_workers(AlPid<> parent, int64_t n, std::vector<AlPid<>> acc) {
  if (n <= int64_t{0}) {
    return acc;
  } else {
    return xal_spawn_scan_workers(
      parent,
      al_fx_sub(n, int64_t{1}),
      al_cons(al_spawn(xal_scan_worker_loop, al_list(parent)), acc)
    );
  }
}

/// Scan all signature-cache misses sequentially (when src-map is available or small) or via an LPT-sorted actor pool.
// effects: (!fs-ro !actors !try)
[[nodiscard]] std::unordered_map<int64_t, AlVal> xal_run_scan_misses_with(XalVeclist misses, int64_t workers, auto src_map) {
  if (al_is_null(misses)) {
    return {};
  } else if ((!al_is_null(src_map)) || (workers <= int64_t{1}) || al_is_null(al_tail(misses))) {
    return xal_run_scan_seq_with(misses, src_map, {});
  } else {
    const auto sorted = xal_sort_vdesc(misses, int64_t{2});
    const auto nw = xal_min2(workers, xal_list_len(sorted));
    const auto pids = xal_spawn_scan_workers(al_self(), nw, {});
    const auto [rem, pend] = xal_dispatch_init(pids, sorted, int64_t{0});
    return xal_scan_pool_loop(rem, pend, {});
  }
}

/// 8b. Parallel XAO Compilation (sys-exec -> parse XAO1 -> encode XAO7 -> atomic write)
/// Return the last maxn bytes of compiler stdout/stderr for concise error diagnostics.
[[nodiscard]] std::string xal_tail_str(std::string s, int64_t maxn) {
  const auto n = al_len(s);
  if (n <= maxn) {
    return s;
  } else {
    return al_sub(s, al_fx_sub(n, maxn), n);
  }
}

/// Map an XAO1 text compiler entrypoint name to its direct binary XAO7 counterpart.
[[nodiscard]] AlVal xal_xao6_entry_name(std::string fn) {
  if (al_equal(fn, "xa-compile-xao-a64")) {
    return "xa-compile-xao7-a64";
  } else if (al_equal(fn, "xa-compile-xao-air-x64")) {
    return "xa-compile-xao7-air-x64";
  } else if (al_equal(fn, "xa-compile-xao-a64-xme")) {
    return "xa-compile-xao7-a64-xme";
  } else if (al_equal(fn, "xa-compile-xao-air-x64-xme")) {
    return "xa-compile-xao7-air-x64-xme";
  } else if (al_equal(fn, "xa-compile-stdlib-xao-a64")) {
    return "xa-compile-stdlib-xao7-a64";
  } else if (al_equal(fn, "xa-compile-stdlib-xao-air-x64")) {
    return "xa-compile-stdlib-xao7-air-x64";
  } else if (al_equal(fn, "xa-compile-rt-xao-a64")) {
    return "xa-compile-rt-xao7-a64";
  } else if (al_equal(fn, "xa-compile-rt-xao-air-x64")) {
    return "xa-compile-rt-xao7-air-x64";
  } else if (al_equal(fn, "xa-compile-rt-acr-xao-air-x64")) {
    return "xa-compile-rt-acr-xao7-air-x64";
  } else {
    return nullptr;
  }
}

/// Return whether a compiler argv token consumes the following argument as its value.
// local
[[nodiscard]] bool xal_xao6_val_flag_p(std::string a) {
  return (al_equal(a, "--arg") ||
    al_equal(a, "--args") ||
    al_equal(a, "--int-arg") ||
    al_equal(a, "--file-arg") ||
    al_equal(a, "--file-arg2") ||
    al_equal(a, "--aln-file-arg") ||
    al_equal(a, "--aln-manifest") ||
    al_equal(a, "--out") ||
    al_equal(a, "--out-elf") ||
    al_equal(a, "--out-elf-hex") ||
    al_equal(a, "--out-elf-raw") ||
    al_equal(a, "--jit-aln") ||
    al_equal(a, "--gc-size") ||
    al_equal(a, "--gc-thresh") ||
    al_equal(a, "-s") ||
    al_equal(a, "--bench"));
}

/// Scan compiler argv tokens after argv[0] for `--call <fn>` and rewrite `<fn>` to its direct XAO7 entrypoint.
// local
[[nodiscard]] XalStrlist xal_xao6_cmd_loop(XalStrlist args, XalStrlist rev_pfx) {
  if (al_is_null(args)) {
    return nullptr;
  } else {
    const auto a = al_head(args);
    const auto rest = al_tail(args);
    if (al_equal(a, "--")) {
      return nullptr;
    } else if (al_equal(a, "--call") && al_is_pair(rest)) {
      const auto x6 = xal_xao6_entry_name(al_head(rest));
      if (al_truthy(x6)) {
        return al_append(al_reverse(rev_pfx), al_cons("--call", al_cons(x6, al_tail(rest))));
      } else {
        return {};
      }
    } else if (xal_xao6_val_flag_p(a) && al_is_pair(rest)) {
      return xal_xao6_cmd_loop(al_tail(rest), al_cons(al_head(rest), al_cons(a, rev_pfx)));
    } else {
      return xal_xao6_cmd_loop(rest, al_cons(a, rev_pfx));
    }
  }
}

/// Rewrite a compiler argv list to try the direct binary XAO7 entrypoint when available.
[[nodiscard]] XalStrlist xal_xao6_cmd(XalStrlist cmd) {
  if (al_is_null(al_is_pair(cmd))) {
    return nullptr;
  } else {
    const auto tail = xal_xao6_cmd_loop(al_tail(cmd), nullptr);
    if (al_truthy(tail)) {
      return al_cons(al_head(cmd), tail);
    } else {
      return {};
    }
  }
}

/// Detect an 'Unknown exported/--call function' error indicating an older compiler lacking direct XAO7 entrypoints.
[[nodiscard]] bool xal_xao6_missing_err_p(std::string out_s, std::string err_s) {
  return ((al_string_find(err_s, "Unknown exported function", int64_t{0}) >= int64_t{0}) ||
    (al_string_find(out_s, "Unknown exported function", int64_t{0}) >= int64_t{0}) ||
    (al_string_find(err_s, "Unknown --call function", int64_t{0}) >= int64_t{0}) ||
    (al_string_find(out_s, "Unknown --call function", int64_t{0}) >= int64_t{0}));
}

/// Execute the compiler to emit an object file, preferring direct XAO7 with automatic fallback to XAO1.
/// `dd` lists the compiler flags passed after `--` (`--verify-ir`, `--fp-contract=fast`).
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xal_compile_one_xao_exec(XalStrlist cmd, std::string tmp_xao1, XalStrlist dd) {
  const auto tail = al_append(al_list("--raw", "--out", tmp_xao1), al_if(al_is_null(dd), [&]() { return nullptr; }, [&]() { return al_cons("--", dd); }));
  const auto x6_cmd = xal_xao6_cmd(cmd);
  if (al_is_null(x6_cmd)) {
    return al_sys_exec(al_append(cmd, tail), "");
  } else {
    const auto r6 = al_sys_exec(al_append(x6_cmd, tail), "");
    const auto rc6 = al_head(r6);
    if (rc6 == int64_t{0}) {
      return r6;
    } else if (xal_xao6_missing_err_p(al_head(al_tail(r6)), al_nth(int64_t{2}, r6))) {
      (void)(al_sys_unlink(tmp_xao1));
      return al_sys_exec(al_append(cmd, tail), "");
    } else {
      return r6;
    }
  }
}

/// Invoke the compiler into a temp file, convert XAO1 to XAO7 if needed, and atomically write an HMAC-signed .xao2.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xal_compile_one_xao_nt(XalStrlist cmd, std::string out_xao2, std::string label, std::string cache_dir, std::string tag, std::string key, std::string ts) {
  return xal_compile_one_xao_mode(cmd, out_xao2, label, cache_dir, tag, key, ts, nullptr);
}

/// Compile and authenticate a cache object under the job's explicit compiler flags `dd` (passed after `--`).
// local
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xal_compile_one_xao_mode(XalStrlist cmd, std::string out_xao2, std::string label, std::string cache_dir, std::string tag, std::string key, std::string ts, XalStrlist dd) {
  const auto tmp_xao1 = xal_path_join(cache_dir, al_cat(".tmp_x1_", tag, "_", ts, ".xao"));
  const auto res = xal_compile_one_xao_exec(cmd, tmp_xao1, dd);
  const auto rc = al_head(res);
  const auto out_s = al_head(al_tail(res));
  const auto err_s = al_nth(int64_t{2}, res);
  if (!(rc == int64_t{0})) {
    (void)(al_sys_unlink(tmp_xao1));
    return al_bytes_concat(al_list(
      "Compiler failed for ",
      label,
      " (rc=",
      al_str(rc),
      "):\nstdout: ",
      xal_tail_str(out_s, int64_t{800}),
      "\nstderr: ",
      xal_tail_str(err_s, int64_t{800})
    ));
  } else {
    const auto st = al_sys_stat(tmp_xao1);
    if (al_is_null(st) || (al_head(st) <= int64_t{0})) {
      (void)(al_sys_unlink(tmp_xao1));
      return al_cat("Compiler produced empty .xao for ", label);
    } else {
      const auto raw = al_read_file(tmp_xao1);
      if (((al_len(raw) >= int64_t{92}) && al_string_eq_at(raw, int64_t{0}, "XAO7")) ||
        al_truthy(xal_t18c_xao8_p(raw))) {
        (void)(xal_decode_xao2(raw));
        if (al_truthy(sys_rename(tmp_xao1, out_xao2)) &&
          al_truthy(xal_atomic_write_ts(
            al_hmac_sha256(key, xal_mac_msg(out_xao2, raw)),
            xal_mac_path(out_xao2),
            int64_t{384},
            al_cat(tag, "m"),
            ts
          ))) {
          return nullptr;
        } else {
          (void)(al_sys_unlink(tmp_xao1));
          return al_cat("Failed writing XAO2 for ", label);
        }
      } else {
        (void)(al_sys_unlink(tmp_xao1));
        const auto [obj, perr] = xal_parse_xao1(raw);
        if (al_truthy(perr)) {
          return al_cat("Failed parsing XAO1 for ", label, ": ", perr);
        } else {
          const auto x2 = xal_encode_xao2(obj);
          if (al_truthy(xal_atomic_write_auth_ts(key, x2, out_xao2, int64_t{420}, tag, ts))) {
            return nullptr;
          } else {
            return al_cat("Failed writing XAO2 for ", label);
          }
        }
      }
    }
  }
}

/// Compile job vec (7 slots): #(kind arg1 arg2 arg3 arg4 out-xao2 sort-size)
/// Execute an 'iface' job: TOCTOU-verify source, run xa-xao-iface (or, when slot 3 carries phase-2 sibling
/// `(xif-meta ...)` items, xa-xao-iface-with), and atomically write an HMAC-signed .xif file.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xal_exec_iface_job_nt(std::vector<AlVal> job, std::string ts) {
  const auto comp = al_at_c<1>(job);
  const auto src_path = al_at_c<2>(job);
  const auto items = al_at_c<3>(job);
  const auto meta = al_at_c<4>(job);
  const auto out = al_at_c<5>(job);
  const auto cdir = al_at_c<0>(meta);
  const auto idx = al_at_c<1>(meta);
  const auto orig_path = al_vec_get_or(meta, int64_t{3}, src_path);
  const auto source = xal_read_matching_source_notry(src_path, al_at_c<2>(meta));
  const auto suffix = al_cat("i", al_str(idx), "_", ts, ".aln");
  const auto src_tmp = xal_path_join(cdir, al_cat(".tmp_isrc_", suffix));
  const auto itm_tmp = xal_path_join(cdir, al_cat(".tmp_iitm_", suffix));
  const auto out_tmp = xal_path_join(cdir, al_cat(".tmp_xif_", suffix));
  if (al_is_null(source)) {
    return al_cat("Source changed during XAO build: ", orig_path);
  } else {
    (void)(bytes_write_file(source, src_tmp, int64_t{420}));
    if (al_truthy(items)) {
      (void)(bytes_write_file(items, itm_tmp, int64_t{420}));
    }
    const auto argv = [&]() -> AlVal {
      if (al_truthy(items)) {
        return al_list(
          comp,
          "--call",
          xal_xme_call_fn("xa-xao-iface-with", src_path),
          "--aln-file-arg",
          src_tmp,
          "--aln-file-arg",
          itm_tmp,
          "--raw",
          "--out",
          out_tmp
        );
      } else {
        return al_list(
          comp,
          "--call",
          xal_xme_call_fn("xa-xao-iface", src_path),
          "--aln-file-arg",
          src_tmp,
          "--raw",
          "--out",
          out_tmp
        );
      }
    }();
    const auto res = al_sys_exec(argv, "");
    const auto rc = al_head(res);
    (void)(al_sys_unlink(src_tmp));
    if (al_truthy(items)) {
      (void)(al_sys_unlink(itm_tmp));
    }
    if (!(rc == int64_t{0})) {
      (void)(al_sys_unlink(out_tmp));
      return al_bytes_concat(al_list(
        "Compiler failed for ",
        orig_path,
        " (interface, rc=",
        al_str(rc),
        "):\nstdout: ",
        xal_tail_str(al_head(al_tail(res)), int64_t{800}),
        "\nstderr: ",
        xal_tail_str(al_nth(int64_t{2}, res), int64_t{800})
      ));
    } else {
      const auto st = al_sys_stat(out_tmp);
      if (al_is_null(st) || (al_head(st) <= int64_t{0})) {
        (void)(al_sys_unlink(out_tmp));
        return al_cat("Compiler produced empty interface for ", orig_path);
      } else {
        const auto txt = al_read_file(out_tmp);
        (void)(al_sys_unlink(out_tmp));
        const auto [_rec, perr] = xal_xif_parse(txt);
        if (al_truthy(perr)) {
          return al_cat("Compiler produced malformed interface for ", orig_path, ": ", perr);
        } else if (al_truthy(xal_atomic_write_auth_ts(
          al_at_c<7>(job),
          txt,
          out,
          int64_t{420},
          al_cat("xif", al_str(idx)),
          ts
        ))) {
          return nullptr;
        } else {
          return al_cat("Failed writing interface for ", orig_path);
        }
      }
    }
  }
}

/// Execute an 'mexp' job: verify source and HMAC-authenticated macro prelude, run xa-xao-expand-unit, and cache .xme.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xal_exec_mexp_job_nt(std::vector<AlVal> job, std::string ts) {
  const auto comp = al_at_c<1>(job);
  const auto src_path = al_at_c<2>(job);
  const auto pre_path = al_at_c<3>(job);
  const auto meta = al_at_c<4>(job);
  const auto out = al_at_c<5>(job);
  const auto secret = al_at_c<7>(job);
  const auto cdir = al_at_c<0>(meta);
  const auto idx = al_at_c<1>(meta);
  const auto src_h16 = al_at_c<2>(meta);
  const auto src_sha = al_at_c<3>(meta);
  const auto pre_sha = al_at_c<4>(meta);
  const auto comp_key = al_at_c<5>(meta);
  const auto source = xal_read_matching_source_notry(src_path, src_h16);
  const auto pre_src = xal_read_authentic_notry(secret, pre_path);
  const auto suffix = al_cat("m", al_str(idx), "_", ts, ".aln");
  const auto src_tmp = xal_path_join(cdir, al_cat(".tmp_msrc_", suffix));
  const auto pre_tmp = xal_path_join(cdir, al_cat(".tmp_mpre_", suffix));
  const auto out_tmp = xal_path_join(cdir, al_cat(".tmp_xme_", suffix));
  if (al_is_null(source) || (!(al_equal(xal_sha256_hex(source), src_sha)))) {
    return al_cat("Source changed during XAO build: ", src_path);
  } else if (al_is_null(pre_src) ||
    (!(al_equal(xal_sha256_multi_hex(al_list(comp_key, "xmac2", pre_src)), pre_sha)))) {
    return al_cat("Macro prelude authentication failed: ", pre_path);
  } else {
    (void)(bytes_write_file(source, src_tmp, int64_t{420}));
    (void)(bytes_write_file(pre_src, pre_tmp, int64_t{420}));
    const auto res = al_sys_exec(al_list(
      comp,
      "--call",
      "xa-xao-expand-unit-xme",
      "--aln-file-arg",
      src_tmp,
      "--aln-file-arg",
      pre_tmp,
      "--arg",
      al_str(idx),
      "--raw",
      "--out",
      out_tmp
    ), "");
    const auto rc = al_head(res);
    (void)(al_sys_unlink(src_tmp));
    (void)(al_sys_unlink(pre_tmp));
    if (!(rc == int64_t{0})) {
      (void)(al_sys_unlink(out_tmp));
      return al_bytes_concat(al_list(
        "Compiler failed for ",
        src_path,
        " (macro expansion, rc=",
        al_str(rc),
        "):\nstdout: ",
        xal_tail_str(al_head(al_tail(res)), int64_t{800}),
        "\nstderr: ",
        xal_tail_str(al_nth(int64_t{2}, res), int64_t{800})
      ));
    } else {
      const auto st = al_sys_stat(out_tmp);
      if (al_is_null(st) || (al_head(st) < int64_t{0})) {
        (void)(al_sys_unlink(out_tmp));
        return al_cat("Compiler produced no macro expansion output for ", src_path);
      } else {
        const auto txt = al_if((al_head(st) == int64_t{0}), [&]() { return ""; }, [&]() { return al_read_file(out_tmp); });
        (void)(al_sys_unlink(out_tmp));
        if (al_is_null(xal_parse_xme_meta(txt)) ||
          (!(al_eq(al_at_c<0>(al_try_parse_lisp(txt)), al_sym("ok"))))) {
          return al_cat("Compiler produced malformed macro expansion for ", src_path);
        } else if (al_truthy(xal_atomic_write_auth_ts(secret, txt, out, int64_t{420}, al_cat("xme", al_str(idx)), ts))) {
          return nullptr;
        } else {
          return al_cat("Failed writing macro expansion for ", src_path);
        }
      }
    }
  }
}

/// Encode verification and float contraction in the compiler build mode used by both cache keys and worker jobs; the
/// `+fp-contract=fast` suffix mirrors the compiler's xa-xao-fp-contract-key and is absent for the default (off).
[[nodiscard]] std::string xal_compiler_build_mode(std::string tc_mode, bool verify_ir, std::string fpc) {
  const auto m = al_if(verify_ir, [&]() { return al_cat(tc_mode, "+verify-ir"); }, [&]() { return tc_mode; });
  if (al_equal(fpc, "fast")) {
    return al_cat(m, "+fp-contract=fast");
  } else {
    return m;
  }
}

/// Append `+a64-lse` or `+no-a64-lse` onto a compiler build mode when an AArch64 LSE override is active.
[[nodiscard]] std::string xal_compiler_build_mode_lse(std::string mode, std::string lse) {
  if (al_equal(lse, "on")) {
    return al_cat(mode, "+a64-lse");
  } else if (al_equal(lse, "off")) {
    return al_cat(mode, "+no-a64-lse");
  } else {
    return mode;
  }
}

/// Append `+a64-dotprod` or `+no-a64-dotprod` onto a compiler build mode when an AArch64 dotprod override is active.
[[nodiscard]] std::string xal_compiler_build_mode_dp(std::string mode, std::string dp) {
  if (al_equal(dp, "on")) {
    return al_cat(mode, "+a64-dotprod");
  } else if (al_equal(dp, "off")) {
    return al_cat(mode, "+no-a64-dotprod");
  } else {
    return mode;
  }
}

/// Detect the verification suffix in an internally constructed compiler build mode.
[[nodiscard]] bool xal_verify_ir_mode_p(std::string mode) {
  return (al_string_find(mode, "+verify-ir", int64_t{0}) >= int64_t{0});
}

/// Recover the typecheck mode (the text before the first `+` suffix) from an internally constructed build mode.
// local
[[nodiscard]] std::string xal_build_tc_mode(std::string mode) {
  const auto i = al_string_find(mode, "+", int64_t{0});
  if (i < int64_t{0}) {
    return mode;
  } else {
    return al_sub(mode, int64_t{0}, i);
  }
}

/// Compiler flags after `--` that a user-unit or stdlib job of build mode `mode` forwards (`--verify-ir`, `--fp-contract=fast`, `-O2`, `--acr`/`--acr-coop`).
// local
[[nodiscard]] XalStrlist xal_build_dd_flags(std::string mode) {
  return xal_build_dd_flags_ext(mode);
}

/// Execute a base (_runtime/_stdlib) or user-unit XAO compilation job with TOCTOU-checked temp inputs.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xal_exec_compile_job_xao_nt(std::vector<AlVal> job, std::string ts) {
  const auto kind = al_at_c<0>(job);
  const auto comp = al_at_c<1>(job);
  const auto out_xao2 = al_at_c<5>(job);
  if (al_eq(kind, al_sym("base"))) {
    const auto call_fn = al_at_c<2>(job);
    const auto label = al_at_c<3>(job);
    const auto cdir = al_at_c<4>(job);
    const auto bmode = al_vec_get_or(job, int64_t{8}, nullptr);
    const auto dd = [&]() -> AlVal {
      if (al_is_str(bmode)) {
        return xal_build_dd_flags_ext(bmode);
      } else if (al_truthy(bmode)) {
        return al_list("--verify-ir");
      } else {
        return nullptr;
      }
    }();
    return xal_compile_one_xao_mode(
      al_list(comp, "--call", call_fn),
      out_xao2,
      label,
      cdir,
      label,
      al_at_c<7>(job),
      ts,
      dd
    );
  } else {
    const auto src_path = al_at_c<2>(job);
    const auto obj_id = al_at_c<3>(job);
    const auto meta = al_at_c<4>(job);
    const auto stem = al_at_c<0>(meta);
    const auto ext_b = al_at_c<1>(meta);
    const auto cdir = al_at_c<2>(meta);
    const auto idx = al_at_c<3>(meta);
    const auto orig_path = al_vec_get_or(meta, int64_t{5}, src_path);
    const auto mode_tag = al_vec_get_or(meta, int64_t{6}, nullptr);
    const auto mode = al_vec_get_or(meta, int64_t{7}, "");
    const auto tc_mode = xal_build_tc_mode(mode);
    const auto call_fn = xal_xme_call_fn(
      [&]() -> AlVal {
        if (al_eq(mode_tag, true) || al_equal(mode_tag, "aarch64-linux")) {
          return "xa-compile-xao-a64";
        } else {
          return "xa-compile-xao-air-x64";
        }
      }(),
      src_path
    );
    const auto source = xal_read_matching_source_notry(src_path, al_at_c<4>(meta));
    const auto tag = al_cat("u", al_str(idx));
    const auto suffix = al_cat(tag, "_", ts, "_", obj_id, stem, ".aln");
    const auto ext_tmp = xal_path_join(cdir, al_cat(".tmp_ext_", suffix));
    const auto src_tmp = xal_path_join(cdir, al_cat(".tmp_source_", suffix));
    const auto tc_argv = [&]() -> AlVal {
      if (al_equal(tc_mode, "strict")) {
        return al_list(
          comp,
          "--call",
          call_fn,
          "--strict-types",
          "--aln-file-arg",
          src_tmp,
          "--arg",
          obj_id,
          "--aln-file-arg",
          ext_tmp
        );
      } else if (al_equal(tc_mode, "notc")) {
        return al_list(
          comp,
          "--call",
          call_fn,
          "--no-typecheck",
          "--aln-file-arg",
          src_tmp,
          "--arg",
          obj_id,
          "--aln-file-arg",
          ext_tmp
        );
      } else {
        return al_list(
          comp,
          "--call",
          call_fn,
          "--aln-file-arg",
          src_tmp,
          "--arg",
          obj_id,
          "--aln-file-arg",
          ext_tmp
        );
      }
    }();
    if (al_is_null(source)) {
      return al_cat("Source changed during XAO build: ", orig_path);
    } else {
      (void)(bytes_write_file(ext_b, ext_tmp, int64_t{420}));
      (void)(bytes_write_file(source, src_tmp, int64_t{420}));
      const auto err = xal_compile_one_xao_mode(
        tc_argv,
        out_xao2,
        al_cat(stem, " (", orig_path, ")"),
        cdir,
        tag,
        al_at_c<7>(job),
        ts,
        xal_build_dd_flags(mode)
      );
      (void)(al_sys_unlink(ext_tmp));
      (void)(al_sys_unlink(src_tmp));
      return err;
    }
  }
}

/// Unlink any leftover temporary data or .mac sidecar files from an aborted atomic cache write.
// effects: !fs
[[nodiscard]] AlVal xal_cleanup_atomic_tmps(std::string out_path, std::string tag, std::string ts) {
  const auto dir = xal_path_dirname(out_path);
  const auto base = xal_path_basename(out_path);
  const auto mpath = xal_mac_path(out_path);
  const auto mdir = xal_path_dirname(mpath);
  const auto mbase = xal_path_basename(mpath);
  (void)(al_sys_unlink(xal_path_join(dir, al_cat(".tmp_", tag, "_", ts, "_", base))));
  (void)(al_sys_unlink(xal_path_join(mdir, al_cat(".tmp_", tag, "m_", ts, "_", mbase))));
  return nullptr;
}

/// Clean up all temporary input/output/atomic files created by a failed or aborted compile/iface/mexp job.
// effects: !fs
[[nodiscard]] AlVal xal_cleanup_job_tmps(std::vector<AlVal> job, std::string ts) {
  const auto kind = al_at_c<0>(job);
  const auto out = al_at_c<5>(job);
  if (al_eq(kind, al_sym("iface"))) {
    const auto meta = al_at_c<4>(job);
    const auto cdir = al_at_c<0>(meta);
    const auto idx = al_at_c<1>(meta);
    const auto suffix = al_cat("i", al_str(idx), "_", ts, ".aln");
    (void)(al_sys_unlink(xal_path_join(cdir, al_cat(".tmp_isrc_", suffix))));
    (void)(al_sys_unlink(xal_path_join(cdir, al_cat(".tmp_iitm_", suffix))));
    (void)(al_sys_unlink(xal_path_join(cdir, al_cat(".tmp_xif_", suffix))));
    return xal_cleanup_atomic_tmps(out, al_cat("xif", al_str(idx)), ts);
  } else if (al_eq(kind, al_sym("mexp"))) {
    const auto meta = al_at_c<4>(job);
    const auto cdir = al_at_c<0>(meta);
    const auto idx = al_at_c<1>(meta);
    const auto suffix = al_cat("m", al_str(idx), "_", ts, ".aln");
    (void)(al_sys_unlink(xal_path_join(cdir, al_cat(".tmp_msrc_", suffix))));
    (void)(al_sys_unlink(xal_path_join(cdir, al_cat(".tmp_mpre_", suffix))));
    (void)(al_sys_unlink(xal_path_join(cdir, al_cat(".tmp_xme_", suffix))));
    return xal_cleanup_atomic_tmps(out, al_cat("xme", al_str(idx)), ts);
  } else if (al_eq(kind, al_sym("upre"))) {
    return xal_cleanup_upre_tmps(job, ts);
  } else if (al_eq(kind, al_sym("base"))) {
    const auto label = al_at_c<3>(job);
    const auto cdir = al_at_c<4>(job);
    (void)(al_sys_unlink(xal_path_join(cdir, al_cat(".tmp_x1_", label, "_", ts, ".xao"))));
    return xal_cleanup_atomic_tmps(out, label, ts);
  } else {
    const auto obj_id = al_at_c<3>(job);
    const auto meta = al_at_c<4>(job);
    const auto stem = al_at_c<0>(meta);
    const auto cdir = al_at_c<2>(meta);
    const auto idx = al_at_c<3>(meta);
    const auto tag = al_cat("u", al_str(idx));
    const auto suffix = al_cat(tag, "_", ts, "_", obj_id, stem, ".aln");
    (void)(al_sys_unlink(xal_path_join(cdir, al_cat(".tmp_ext_", suffix))));
    (void)(al_sys_unlink(xal_path_join(cdir, al_cat(".tmp_source_", suffix))));
    (void)(al_sys_unlink(xal_path_join(cdir, al_cat(".tmp_x1_", tag, "_", ts, ".xao"))));
    return xal_cleanup_atomic_tmps(out, tag, ts);
  }
}

/// Dispatch a tagged compile job ('iface, 'mexp, 'upre, 'base, or 'user) without !try.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xal_exec_compile_job_nt(std::vector<AlVal> job, std::string ts) {
  if (al_eq(al_at_c<0>(job), al_sym("iface"))) {
    return xal_exec_iface_job_nt(job, ts);
  } else if (al_eq(al_at_c<0>(job), al_sym("mexp"))) {
    return xal_exec_mexp_job_nt(job, ts);
  } else if (al_eq(al_at_c<0>(job), al_sym("upre"))) {
    return xal_exec_upre_job_nt(job, ts);
  } else {
    return xal_exec_compile_job_xao_nt(job, ts);
  }
}

/// Run a compile job under xa-try, cleaning up all temporary files if an exception occurs.
// effects: (!io !fs !exec !try)
[[nodiscard]] AlVal xal_exec_compile_job(std::vector<AlVal> job) {
  const auto ts = al_str(al_sys_time_ns());
  const auto tr = al_try([=]() -> AlVal {
    return xal_exec_compile_job_nt(job, ts);
  });
  if (al_eq(al_at_c<0>(tr), al_sym("ok"))) {
    return al_at_c<1>(tr);
  } else {
    (void)(xal_cleanup_job_tmps(job, ts));
    return al_at_c<1>(tr);
  }
}

/// Actor worker loop executing compile/iface/mexp jobs under xa-try and reporting ok/err until nil shutdown.
// effects: (!io !fs !exec !actors !try)
[[nodiscard]] AlVal xal_comp_worker_loop(AlPid<> parent) {
  const auto cont = [&]() -> AlVal {
    const auto xar_msg = al_recv(); // recv-match
    if (al_is_null(xar_msg)) {
      return nullptr;
    }
    const auto job = xar_msg;
    const auto ts = al_str(al_sys_time_ns());
    const auto tr = al_try([=]() -> AlVal {
      return xal_exec_compile_job_nt(job, ts);
    });
    const auto err = [&]() -> AlVal {
      if (al_eq(al_at_c<0>(tr), al_sym("ok"))) {
        return al_at_c<1>(tr);
      } else {
        (void)(xal_cleanup_job_tmps(job, ts));
        return al_at_c<1>(tr);
      }
    }();
    if (al_truthy(err)) {
      (void)(al_send(parent, std::vector<AlVal>{al_sym("err"), al_self(), err}));
    } else {
      (void)(al_send(parent, std::vector<AlVal>{al_sym("ok"), al_self(), nullptr}));
    }
    return true;
  }();
  if (al_truthy(cont)) {
    return xal_comp_worker_loop(parent);
  } else {
    return nullptr;
  }
}

/// Coordinator loop feeding compile jobs to workers and stopping dispatch on the first error while draining in-flight jobs.
// effects: !actors
[[nodiscard]] AlVal xal_comp_pool_loop(XalVeclist rem_jobs, int64_t pending, auto first_err) {
  if (pending <= int64_t{0}) {
    return first_err;
  } else {
    const auto msg = [&]() -> AlVal {
      const auto xar_msg = al_recv(); // recv-match
      if (al_is_vec(xar_msg) && (al_len(xar_msg) == int64_t{3}) && al_eq(al_at_c<0>(xar_msg), al_sym("err")) && true && true) {
        const auto wpid = al_at_c<1>(xar_msg);
        const auto err = al_at_c<2>(xar_msg);
        return al_cons(wpid, err);
      }
      if (al_is_vec(xar_msg) && (al_len(xar_msg) == int64_t{3}) && al_eq(al_at_c<0>(xar_msg), al_sym("ok")) && true && true) {
        const auto wpid = al_at_c<1>(xar_msg);
        [[maybe_unused]] const auto _ok = al_at_c<2>(xar_msg);
        return al_cons(wpid, nullptr);
      }
      return nullptr;
    }();
    const auto wpid = al_head(msg);
    const auto nerr = al_if((al_truthy(al_tail(msg)) && al_is_null(first_err)), [&]() { return al_tail(msg); }, [&]() { return first_err; });
    if (al_is_null(rem_jobs) || al_truthy(nerr)) {
      (void)(al_send(wpid, nullptr));
      return xal_comp_pool_loop(rem_jobs, al_fx_sub(pending, int64_t{1}), nerr);
    } else {
      (void)(al_send(wpid, al_head(rem_jobs)));
      return xal_comp_pool_loop(al_tail(rem_jobs), pending, nerr);
    }
  }
}

/// Execute compile jobs sequentially, stopping on the first error.
// effects: (!io !fs !exec !try)
[[nodiscard]] AlVal xal_run_compile_seq(XalVeclist jobs) {
  if (al_is_null(jobs)) {
    return nullptr;
  } else {
    const auto err = xal_exec_compile_job(al_head(jobs));
    if (al_truthy(err)) {
      return err;
    } else {
      return xal_run_compile_seq(al_tail(jobs));
    }
  }
}

/// Spawn n actor workers for parallel XAO/interface/macro-expansion compilation.
// effects: (!io !fs !exec !actors !try)
[[nodiscard]] std::vector<AlPid<>> xal_spawn_comp_workers(AlPid<> parent, int64_t n, std::vector<AlPid<>> acc) {
  if (n <= int64_t{0}) {
    return acc;
  } else {
    return xal_spawn_comp_workers(
      parent,
      al_fx_sub(n, int64_t{1}),
      al_cons(al_spawn(xal_comp_worker_loop, al_list(parent)), acc)
    );
  }
}

/// Run compile jobs sequentially or across an LPT-sorted multicore actor pool.
// effects: (!io !fs !exec !actors !try)
[[nodiscard]] AlVal xal_run_compile_jobs(XalVeclist jobs, int64_t workers) {
  if (al_is_null(jobs)) {
    return nullptr;
  } else if ((workers <= int64_t{1}) || al_is_null(al_tail(jobs))) {
    return xal_run_compile_seq(jobs);
  } else {
    const auto sorted = xal_sort_vdesc(jobs, int64_t{6});
    const auto nw = xal_min2(workers, xal_list_len(sorted));
    const auto pids = xal_spawn_comp_workers(al_self(), nw, {});
    const auto [rem, pend] = xal_dispatch_init(pids, sorted, int64_t{0});
    return xal_comp_pool_loop(rem, pend, nullptr);
  }
}

/// 8c. Fast Zero-Copy Direct XAO2 Loading (O(1) per file, zero actor msg copy overhead!)
/// Decode cached objects in manifest order, reusing authenticated bytes from a plan-hit list or an incremental path->bytes map.
// effects: (!fs-ro !try)
[[nodiscard]] std::tuple<AlVal, AlVal> xal_load_xao2_seq_map(std::string key, XalStrlist paths, XalStrlist verified_raws, auto raws_map, XalVeclist acc) {
  if (al_is_null(paths)) {
    return std::make_tuple(al_reverse(acc), nullptr);
  } else {
    const auto p = al_head(paths);
    const auto raw = [&]() -> AlVal {
      if (al_truthy(verified_raws)) {
        return al_head(verified_raws);
      } else if (al_truthy(raws_map)) {
        return al_get(raws_map, p);
      } else {
        return nullptr;
      }
    }();
    const auto [obj, err] = [&]() -> std::tuple<AlVal, AlVal> {
      if (al_truthy(raw)) {
        return xal_decode_xao2_safe(raw);
      } else {
        return xal_load_xao2_file(key, p);
      }
    }();
    if (al_truthy(err)) {
      return std::make_tuple(nullptr, err);
    } else {
      return xal_load_xao2_seq_map(
        key,
        al_tail(paths),
        al_if(al_truthy(verified_raws), [&]() { return al_tail(verified_raws); }, [&]() { return nullptr; }),
        raws_map,
        al_cons(obj, acc)
      );
    }
  }
}

/// Manifest-level content-verified plan key: hashes comp-key + every (path, src-hash16)
/// Return the default x86-64 binary plan cache filename (_plan_v2.bin).
[[nodiscard]] std::string xal_plan_file_name() {
  return "_plan_v2.bin";
}

/// Return the default x86-64 binary signature cache filename (_sigs_v8.bin).
[[nodiscard]] std::string xal_sig_file_name() {
  return "_sigs_v8.bin";
}

/// Return the target-qualified binary plan cache filename so x86-64 and AArch64 caches stay isolated.
[[nodiscard]] std::string xal_plan_file_name_for(auto target) {
  if (al_is_null(target) || al_equal(target, "x86_64-linux")) {
    return "_plan_v2.bin";
  } else {
    return al_cat("_plan_v2_", target, ".bin");
  }
}

/// Return the target-qualified binary signature cache filename for the active target architecture.
[[nodiscard]] std::string xal_sig_file_name_for(auto target) {
  if (al_is_null(target) || al_equal(target, "x86_64-linux")) {
    return "_sigs_v8.bin";
  } else {
    return al_cat("_sigs_v8_", target, ".bin");
  }
}

/// Single source of truth for the .xao2 cache format version; bump whenever cached object metadata changes
/// meaning (CAP_CHECKED bit 9 !ffi and bit 16 did), so every pre-existing cached object and plan misses instead of being reused.
[[nodiscard]] std::string xal_cache_format_ver() {
  return "private-xao-v9";
}

/// Derive the compiler coherence key by SHA-256 hashing the format tag, target, and SHA-256 of compiler binary bytes (zero 16 MiB copy).
[[nodiscard]] std::string xal_compiler_cache_key(std::string target, std::string comp_bytes) {
  return xal_hash16_multi(al_list(xal_cache_format_ver(), target, al_sha256(comp_bytes)));
}

/// Derive the compiler coherence key with optional typecheck mode isolation (`""`, `"strict"`, `"notc"`).
[[nodiscard]] std::string xal_compiler_cache_key_tc(std::string target, std::string tc_mode, std::string comp_bytes) {
  if (al_is_null(tc_mode) || al_equal(tc_mode, "")) {
    return xal_compiler_cache_key(target, comp_bytes);
  } else {
    return xal_hash16_multi(al_list(xal_cache_format_ver(), target, al_cat("tc:", tc_mode), al_sha256(comp_bytes)));
  }
}

/// Accumulate (path, src-hash16) pairs from fstats into a multi-part manifest content hash.
[[nodiscard]] std::string xal_manifest_key_loop(XalVeclist fstats, XalStrlist acc) {
  if (al_is_null(fstats)) {
    return xal_hash16_multi(al_reverse(acc));
  } else {
    const auto fs = al_head(fstats);
    return xal_manifest_key_loop(
      al_tail(fstats),
      al_cons(al_at_c<4>(fs), al_cons(al_at_c<1>(fs), acc))
    );
  }
}

/// Compute the XPL2 manifest-level cache key over the scanner version, compiler key, and every source path and content hash.
[[nodiscard]] std::string xal_manifest_key(std::string comp_key, XalVeclist fstats) {
  return xal_manifest_key_loop(fstats, al_list("xpl2", xal_sig_scanner_ver(), comp_key));
}

/// Binary Plan Cache (_plan_v2.bin, magic "XPL2")
/// Pack a list of strings as u32-length-prefixed binary records for the XPL2 plan file.
[[nodiscard]] std::string xal_pack_str_list(XalStrlist xs, XalStrlist acc) {
  if (al_is_null(xs)) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    const auto s = al_head(xs);
    return xal_pack_str_list(al_tail(xs), al_cons(s, al_cons(al_bytes_u32(al_len(s)), acc)));
  }
}

/// Atomically write and HMAC-sign the XPL2 manifest plan cache (_plan_v2*.bin).
// effects: (!io !fs)
[[nodiscard]] bool xal_save_plan(std::string key, std::string plan_path, std::string mkey, bool include_stdlib, XalStrlist all_x2_paths) {
  const auto hdr = al_list(
    al_bytes_u32(xal_list_len(all_x2_paths)),
    al_bytes_u32((include_stdlib ? int64_t{1} : int64_t{0})),
    mkey,
    "XPL2"
  );
  const auto blob = xal_pack_str_list(all_x2_paths, hdr);
  return al_truthy(xal_atomic_write_auth(key, blob, plan_path, int64_t{420}, "plan"));
}

/// Check whether a decoded cache path string contains an embedded NUL byte.
[[nodiscard]] bool xal_has_nul_p(std::string s, int64_t i, int64_t n) {
  if (i >= n) {
    return false;
  } else if (al_at(s, i) == int64_t{0}) {
    return true;
  } else {
    return xal_has_nul_p(s, al_fx_add(i, int64_t{1}), n);
  }
}

/// Compare a segment by length and bytes so validation never copies the path.
// local
[[nodiscard]] bool xal_bad_plan_segment_p(std::string s, int64_t start, int64_t end) {
  const auto width = al_fx_sub(end, start);
  return ((width == int64_t{0}) ||
    ((width <= int64_t{2}) &&
      (al_at(s, start) == int64_t{46}) &&
      ((width == int64_t{1}) || (al_at(s, al_fx_add(start, int64_t{1})) == int64_t{46}))));
}

/// Reject empty, '.', or '..' path segments by jumping from separator to separator.
// local
[[nodiscard]] bool xal_bad_rel_segs_p(std::string s, int64_t n, int64_t start) {
  const auto slash = al_bytes_find_byte(s, start, int64_t{47});
  if (slash < int64_t{0}) {
    return xal_bad_plan_segment_p(s, start, n);
  } else {
    return (xal_bad_plan_segment_p(s, start, slash) ||
      xal_bad_rel_segs_p(s, n, al_fx_add(slash, int64_t{1})));
  }
}

/// Validate plan paths without building a prefix or copying the basename out of the packed path.
// local
[[nodiscard]] bool xal_valid_plan_path_p(std::string p, std::string cache_dir) {
  const auto pn = al_len(p);
  const auto cn = al_len(cache_dir);
  if ((pn == int64_t{0}) || (al_bytes_find_byte(p, int64_t{0}, int64_t{0}) >= int64_t{0})) {
    return false;
  } else if ((cn == int64_t{0}) || al_equal(cache_dir, ".")) {
    return (!(xal_bad_rel_segs_p(p, pn, int64_t{0})));
  } else {
    const auto start = al_if((al_at(cache_dir, al_fx_sub(cn, int64_t{1})) == int64_t{47}), [&]() { return cn; }, [&]() { return al_fx_add(cn, int64_t{1}); });
    return ((start < pn) &&
      al_string_eq_at(p, int64_t{0}, cache_dir) &&
      (al_at(p, al_fx_sub(start, int64_t{1})) == int64_t{47}) &&
      (al_bytes_find_byte(p, start, int64_t{47}) < int64_t{0}) &&
      (!(xal_bad_plan_segment_p(p, start, pn))));
  }
}

/// Decode and validate each object path, rejecting plans copied outside their original cache directory.
/// Stat only while estimating parallel work; the authenticated reader handles absence on either path.
// local
// effects: (!fs-ro !try)
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xal_dec_plan_paths(std::string buf, int64_t pos, int64_t n, int64_t rem, std::string cache_dir, XalStrlist acc, int64_t bytes_left) {
  if (rem <= int64_t{0}) {
    if (pos == n) {
      return std::make_tuple(al_reverse(acc), true, (bytes_left == int64_t{0}));
    } else {
      return std::make_tuple(nullptr, nullptr, nullptr);
    }
  } else if (pos >= n) {
    return std::make_tuple(nullptr, nullptr, nullptr);
  } else {
    const auto [p, np] = xal_read_str_at(buf, pos);
    if (!(xal_valid_plan_path_p(p, cache_dir))) {
      return std::make_tuple(nullptr, nullptr, nullptr);
    } else if (bytes_left == int64_t{0}) {
      return xal_dec_plan_paths(
        buf,
        np,
        n,
        al_fx_sub(rem, int64_t{1}),
        cache_dir,
        al_cons(p, acc),
        int64_t{0}
      );
    } else {
      const auto st = xal_stat_quiet(p);
      if (al_is_null(st)) {
        return std::make_tuple(nullptr, nullptr, nullptr);
      } else {
        const auto size = al_head(st);
        const auto left = al_if((size >= bytes_left), [&]() { return int64_t{0}; }, [&]() { return al_fx_sub(bytes_left, size); });
        return xal_dec_plan_paths(
          buf,
          np,
          n,
          al_fx_sub(rem, int64_t{1}),
          cache_dir,
          al_cons(p, acc),
          left
        );
      }
    }
  }
}

/// Validate an authenticated _plan_v2.bin header and decode its object paths: (values ok inc-std paths parallel-work).
/// A manifest-key mismatch or rejected path is a quiet miss (ok nil); a malformed header or count raises an error.
// local
// effects: (!fs-ro !try)
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal, AlVal> xal_plan_paths(std::string buf, std::string mkey, std::string cache_dir, int64_t workers) {
  if (al_len(buf) < int64_t{76}) {
    throw std::runtime_error(al_str("Truncated _plan_v2.bin header"));
  } else if (!(al_string_eq_at(buf, int64_t{0}, "XPL2"))) {
    throw std::runtime_error(al_str("Invalid _plan_v2.bin header"));
  } else if (!(al_string_eq_at(buf, int64_t{4}, mkey))) {
    return std::make_tuple(nullptr, nullptr, nullptr, nullptr);
  } else {
    const auto inc_std = (!(xal_read_u32_at(buf, int64_t{68}) == int64_t{0}));
    const auto cnt = xal_read_u32_at(buf, int64_t{72});
    if ((cnt < int64_t{0}) || (cnt > int64_t{1000000})) {
      throw std::runtime_error(al_str("Invalid _plan_v2.bin entry count"));
    } else {
      const auto [paths, ok, parallel_work] = xal_dec_plan_paths(
        buf,
        int64_t{76},
        al_len(buf),
        cnt,
        cache_dir,
        nullptr,
        (((workers > int64_t{1}) && (cnt >= int64_t{16})) ? int64_t{4194304} : int64_t{0})
      );
      return std::make_tuple(ok, inc_std, paths, parallel_work);
    }
  }
}

/// Authenticate _plan_v2.bin, match its manifest key, and verify every referenced .xao2 artifact passes HMAC verification in parallel.
// effects: (!fs-ro !actors !try)
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal, AlVal> xal_try_load_plan_par(auto key, auto plan_path, auto mkey, auto cache_dir, auto workers) {
  const auto buf = xal_read_authentic(key, plan_path);
  if (al_is_null(buf)) {
    return std::make_tuple(nullptr, nullptr, nullptr, nullptr);
  } else {
    const auto [ok, inc_std, paths, parallel_work] = xal_plan_paths(
      buf,
      al_narrow<std::string>(mkey),
      al_narrow<std::string>(cache_dir),
      al_narrow<int64_t>(workers)
    );
    if (!al_truthy(ok)) {
      return std::make_tuple(nullptr, nullptr, nullptr, nullptr);
    } else {
      const auto [raws, authentic] = xal_read_plan_objects_par(key, paths, workers, parallel_work);
      if (al_truthy(authentic)) {
        return std::make_tuple(true, inc_std, paths, raws);
      } else {
        return std::make_tuple(nullptr, nullptr, nullptr, nullptr);
      }
    }
  }
}

/// Authenticate _plan_v2.bin, match its manifest key, and verify every referenced .xao2 artifact passes HMAC verification.
// effects: (!fs-ro !try)
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal, AlVal> xal_try_load_plan(std::string key, std::string plan_path, std::string mkey, std::string cache_dir) {
  const auto buf = xal_read_authentic(key, plan_path);
  if (al_is_null(buf)) {
    return std::make_tuple(nullptr, nullptr, nullptr, nullptr);
  } else {
    const auto [ok, inc_std, paths, _parallel_work] = xal_plan_paths(buf, mkey, cache_dir, int64_t{1});
    if (!al_truthy(ok)) {
      return std::make_tuple(nullptr, nullptr, nullptr, nullptr);
    } else {
      const auto [raws, authentic] = xal_read_plan_objects(key, paths, nullptr);
      if (al_truthy(authentic)) {
        return std::make_tuple(true, inc_std, paths, raws);
      } else {
        return std::make_tuple(nullptr, nullptr, nullptr, nullptr);
      }
    }
  }
}

/// Stage 1 helper: check precomputed (idx, read-path, sz, mt, h16) against sig cache keyed by orig-path
[[nodiscard]] std::vector<AlVal> xal_prep_sources(XalStrlist orig_paths, XalVeclist fstats, XalVecmap sig_cache, XalStrlist hashes_rev, XalIntlist sizes_rev, XalIdxvecmap hits_map, XalVeclist misses_rev) {
  if (al_is_null(fstats)) {
    return std::vector<AlVal>{
      al_reverse(hashes_rev),
      al_reverse(sizes_rev),
      hits_map,
      al_reverse(misses_rev),
    };
  } else {
    const auto orig_p = al_head(orig_paths);
    const auto fs = al_head(fstats);
    const auto idx = al_at_c<0>(fs);
    const auto read_p = al_at_c<1>(fs);
    const auto sz = al_at_c<2>(fs);
    const auto mt = al_at_c<3>(fs);
    const auto h16 = al_at_c<4>(fs);
    const auto sig_h16 = xal_sig_entry_hash(h16);
    const auto ent = al_get(sig_cache, orig_p);
    if (al_truthy(ent) &&
      al_equal(al_at_c<0>(ent), sz) &&
      al_equal(al_at_c<1>(ent), mt) &&
      al_equal(al_at_c<2>(ent), sig_h16)) {
      return xal_prep_sources(
        al_tail(orig_paths),
        al_tail(fstats),
        sig_cache,
        al_cons(h16, hashes_rev),
        al_cons(sz, sizes_rev),
        al_put(hits_map, idx, ent),
        misses_rev
      );
    } else {
      return xal_prep_sources(
        al_tail(orig_paths),
        al_tail(fstats),
        sig_cache,
        al_cons(h16, hashes_rev),
        al_cons(sz, sizes_rev),
        hits_map,
        al_cons(std::vector<AlVal>{idx, read_p, sz, mt, h16, orig_p}, misses_rev)
      );
    }
  }
}

/// Split manifest sources into signature-cache hits and scan misses using size, mtime, and SHA-256 hash16.
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal, AlVal> xal_prep_all_sources(XalStrlist orig_paths, XalVeclist fstats, XalVecmap sig_cache) {
  const auto r = xal_prep_sources(orig_paths, fstats, sig_cache, nullptr, nullptr, AlMap{}, nullptr);
  return std::make_tuple(al_at_c<0>(r), al_at_c<1>(r), al_at_c<2>(r), al_at_c<3>(r));
}

/// Combine signature-cache hits and newly scanned summaries in manifest order, updating the sig cache and stdlib flag.
[[nodiscard]] std::vector<AlVal> xal_merge_summaries(XalStrlist paths, int64_t idx, XalIdxvecmap hit_map, std::unordered_map<int64_t, AlVal> miss_map, XalVecmap sig_cache, XalVeclist sums_rev, bool has_std) {
  if (al_is_null(paths)) {
    return std::vector<AlVal>{al_reverse(sums_rev), sig_cache, has_std};
  } else {
    const auto p = al_head(paths);
    const auto h = al_get(hit_map, idx);
    const auto sum = al_or(h, [&]() -> AlVal { return al_get(miss_map, idx); });
    const auto ncache = al_if(al_truthy(h), [&]() { return sig_cache; }, [&]() { return al_put(sig_cache, p, sum); });
    const auto nhstd = al_or(has_std, [&]() -> AlVal { return al_at_c<3>(sum); });
    return xal_merge_summaries(
      al_tail(paths),
      al_fx_add(idx, int64_t{1}),
      hit_map,
      miss_map,
      ncache,
      al_cons(sum, sums_rev),
      al_truthy(nhstd)
    );
  }
}

/// Merge all unit signature summaries and detect whether any user file defines xa-std-parse-lisp.
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xal_merge_all_summaries(XalStrlist paths, XalIdxvecmap hit_map, std::unordered_map<int64_t, AlVal> miss_map, XalVecmap sig_cache) {
  const auto r = xal_merge_summaries(paths, int64_t{0}, hit_map, miss_map, sig_cache, nullptr, false);
  return std::make_tuple(al_at_c<0>(r), al_at_c<1>(r), al_at_c<2>(r));
}

/// Return the first source path whose parallel signature scan failed (e.g., source modified mid-build), or nil.
[[nodiscard]] AlVal xal_first_missing_scan(XalVeclist jobs, std::unordered_map<int64_t, AlVal> scans) {
  if (al_is_null(jobs)) {
    return nullptr;
  } else {
    const auto job = al_head(jobs);
    if (al_truthy(al_get(scans, al_at_c<0>(job)))) {
      return xal_first_missing_scan(al_tail(jobs), scans);
    } else {
      return al_vec_get_or(job, int64_t{5}, al_at_c<1>(job));
    }
  }
}

/// Advance past one packed EXPORT closure or cstring field (either local u32 offset or length-prefixed symbol).
[[nodiscard]] int64_t xal_skip_exp_field(std::string ebin, int64_t pos) {
  const auto off = xal_read_u32_at(ebin, pos);
  if (off == int64_t{4294967295LL}) {
    const auto slen = xal_read_u32_at(ebin, al_fx_add(pos, int64_t{4}));
    (void)(xal_check_range(ebin, al_fx_add(pos, int64_t{8}), slen, "export field"));
    return al_fx_add(pos, al_fx_add(int64_t{8}, slen));
  } else {
    return al_fx_add(pos, int64_t{4});
  }
}

/// Seed the global function-arity map from the compiled _stdlib .xao2 object's packed EXPORT table.
[[nodiscard]] XalUniqintmap xal_seed_stdlib_sigs(std::string ebin, int64_t pos, int64_t n, XalUniqintmap gmap) {
  if (pos >= n) {
    return gmap;
  } else {
    const auto [fn, p1] = xal_read_str_at(ebin, pos);
    const auto p2 = xal_skip_exp_field(ebin, p1);
    const auto p3 = xal_skip_exp_field(ebin, p2);
    const auto ar = xal_u32_to_i32(xal_read_u32_at(ebin, p3));
    return xal_seed_stdlib_sigs(
      ebin,
      al_fx_add(p3, int64_t{4}),
      n,
      al_put(gmap, al_string_downcase(fn), ar)
    );
  }
}

/// Merge one unit's ordered public definitions into global arity, uniqueness, and capability maps (last-def-wins).
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xal_merge_top_ord_bin(std::string tbin, int64_t pos, int64_t n, XalIntmap gmap, XalIntmap umap, XalIntmap cmap) {
  if (pos >= n) {
    return std::make_tuple(gmap, umap, cmap);
  } else {
    const auto [nm, p1] = xal_read_str_at(tbin, pos);
    const auto ar = xal_u32_to_i32(xal_read_u32_at(tbin, p1));
    return xal_merge_top_ord_bin(
      tbin,
      al_fx_add(p1, int64_t{4}),
      n,
      al_put(gmap, nm, ar),
      al_if(al_has(umap, nm), [&]() { return al_del(umap, nm); }, [&]() { return umap; }),
      xal_t18c_del_bor(
        al_if(al_has(cmap, nm), [&]() { return al_del(cmap, nm); }, [&]() { return cmap; }),
        nm
      )
    );
  }
}

/// Fold every unit's packed public definitions, !unique masks, and capability masks into the global signature maps. A
/// unit's Wave-T18 borrow masks ride in the capability map under the reserved `" ?b <name>"` keys (no symbol starts
/// with a space), so the extern channel needs no fourth map.
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xal_merge_all_sigs_loop(XalVeclist sums, XalIntmap gmap, XalIntmap umap, XalIntmap cmap) {
  if (al_is_null(sums)) {
    return std::make_tuple(gmap, umap, cmap);
  } else {
    const auto sum = al_head(sums);
    const auto tbin = al_at_c<4>(sum);
    const auto ubin = al_at_c<8>(sum);
    const auto cpbin = al_at_c<9>(sum);
    const auto [gm1, um1, cm1] = xal_merge_top_ord_bin(tbin, int64_t{0}, al_len(tbin), gmap, umap, cmap);
    const auto um2 = al_if((al_len(ubin) == int64_t{0}), [&]() { return um1; }, [&]() { return xal_unpack_u64_map_loop(ubin, int64_t{0}, al_len(ubin), um1); });
    [[maybe_unused]] const auto _x_th_1 = al_if((al_len(cpbin) == int64_t{0}), [&]() { return cm1; }, [&]() { return xal_unpack_u64_map_loop(cpbin, int64_t{0}, al_len(cpbin), cm1); });
    [[maybe_unused]] const auto _x_th_2 = xal_t18c_merge_bor(xal_t18c_sum_bor(sum), _x_th_1);
    return xal_merge_all_sigs_loop(al_tail(sums), gm1, um2, _x_th_2);
  }
}

/// Build the merged cross-unit global arity, uniqueness, and capability maps from all unit summaries.
[[nodiscard]] AlVal xal_merge_all_sigs(XalVeclist sums, XalIntmap gmap, XalIntmap umap, XalIntmap cmap) {
  return xal_merge_all_sigs_loop(sums, gmap, umap, cmap);
}

/// Encode an extern signature entry as arity, (arity . umask), (arity umask . cmask) or, with a Wave-T18 borrow mask,
/// (arity umask cmask . bmask) depending on nonzero masks.
[[nodiscard]] AlVal xal_ext_sig_val(std::string sym, int64_t ar, XalIntmap umap, XalIntmap cmap) {
  const auto um = [&]() -> AlVal {
    const auto u = al_map_get_or(umap, sym, int64_t{0});
    if (u > int64_t{0}) {
      return u;
    } else {
      return int64_t{0};
    }
  }();
  const auto cm = [&]() -> AlVal {
    const auto c = al_map_get_or(cmap, sym, int64_t{0});
    if (c > int64_t{0}) {
      return c;
    } else {
      return int64_t{0};
    }
  }();
  const auto bm = xal_t18c_bor_of(cmap, sym);
  if (bm > int64_t{0}) {
    return al_cons(ar, al_cons(um, al_cons(cm, bm)));
  } else if (cm > int64_t{0}) {
    return al_cons(ar, al_cons(um, cm));
  } else if (um > int64_t{0}) {
    return al_cons(ar, um);
  } else {
    return ar;
  }
}

/// Resolve a unit's external candidate symbols against global signature maps into an externs alist.
[[nodiscard]] std::vector<XalStranypair> xal_collect_externs_bin(std::string cbin, int64_t pos, int64_t n, XalIntmap gmap, XalIntmap umap, XalIntmap cmap, std::vector<XalStranypair> acc) {
  if (pos >= n) {
    return acc;
  } else {
    const auto [sym, npos] = xal_read_str_at(cbin, pos);
    const auto v = al_get(gmap, sym);
    if (al_truthy(v)) {
      return xal_collect_externs_bin(
        cbin,
        npos,
        n,
        gmap,
        umap,
        cmap,
        al_cons(al_cons(sym, xal_ext_sig_val(sym, v, umap, cmap)), acc)
      );
    } else {
      return xal_collect_externs_bin(cbin, npos, n, gmap, umap, cmap, acc);
    }
  }
}

/// Check whether any manifest unit declares external (import ...) dependencies.
[[nodiscard]] bool xal_any_imports_p(XalVeclist sums) {
  if (al_is_null(sums)) {
    return false;
  } else if (al_len(al_at_c<6>(al_head(sums))) > int64_t{0}) {
    return true;
  } else {
    return xal_any_imports_p(al_tail(sums));
  }
}

/// Index '<module>/<fn>' global definitions by module prefix (supporting hierarchical modules a/b/fn) for fast import extern expansion.
[[nodiscard]] std::unordered_map<std::string, std::vector<XalStranypair>> xal_build_mod_sig_map_loop(XalStrlist keys, XalIntmap gmap, XalIntmap umap, XalIntmap cmap, std::unordered_map<std::string, std::vector<XalStranypair>> msm) {
  if (al_is_null(keys)) {
    return msm;
  } else {
    const auto k = al_head(keys);
    const auto sl = xal_xif_last_slash(k, int64_t{0}, al_len(k), int64_t{-1});
    if (sl <= int64_t{0}) {
      return xal_build_mod_sig_map_loop(al_tail(keys), gmap, umap, cmap, msm);
    } else {
      const auto mname = al_sub(k, int64_t{0}, sl);
      const auto ent = al_cons(k, xal_ext_sig_val(k, al_narrow<int64_t>(al_map_get_or(gmap, k, int64_t{0})), umap, cmap));
      const auto cur = al_map_get_or(msm, mname, nullptr);
      return xal_build_mod_sig_map_loop(
        al_tail(keys),
        gmap,
        umap,
        cmap,
        al_put(msm, mname, al_cons(ent, cur))
      );
    }
  }
}

/// Build the module->signatures index when at least one unit uses (import ...).
[[nodiscard]] std::unordered_map<std::string, std::vector<XalStranypair>> xal_build_mod_sig_map(XalVeclist sums, XalIntmap gmap, XalIntmap umap, XalIntmap cmap) {
  if (xal_any_imports_p(sums)) {
    return xal_build_mod_sig_map_loop(al_map_keys(gmap), gmap, umap, cmap, {});
  } else {
    return {};
  }
}

/// Build a set of a unit's own public definition names so imported module signatures never shadow self definitions.
[[nodiscard]] XalUniqstrset xal_collect_tbin_set(std::string tbin, int64_t pos, int64_t n, XalUniqstrset acc) {
  if (pos >= n) {
    return acc;
  } else {
    const auto [nm, p1] = xal_read_str_at(tbin, pos);
    return xal_collect_tbin_set(tbin, al_fx_add(p1, int64_t{4}), n, al_put(acc, nm, true));
  }
}

/// Resolve a unit's candidate symbol references into a deduplicated externs HAMT map.
[[nodiscard]] XalUniqanymap xal_collect_externs_map(std::string cbin, int64_t pos, int64_t n, XalIntmap gmap, XalIntmap umap, XalIntmap cmap, XalUniqanymap acc) {
  if (pos >= n) {
    return acc;
  } else {
    const auto [sym, npos] = xal_read_str_at(cbin, pos);
    const auto v = al_get(gmap, sym);
    if (al_truthy(v)) {
      return xal_collect_externs_map(
        cbin,
        npos,
        n,
        gmap,
        umap,
        cmap,
        al_put(acc, sym, xal_ext_sig_val(sym, v, umap, cmap))
      );
    } else {
      return xal_collect_externs_map(cbin, npos, n, gmap, umap, cmap, acc);
    }
  }
}

/// Add an imported module's exported signatures to a unit's externs map, skipping names defined by the unit itself.
[[nodiscard]] XalUniqanymap xal_add_mod_sigs(std::vector<XalStranypair> ents, XalStrset self_sigs, XalUniqanymap acc) {
  if (al_list_empty(ents)) {
    return acc;
  } else {
    const auto e = al_head(ents);
    const auto k = al_head(e);
    if (al_has(self_sigs, k)) {
      return xal_add_mod_sigs(al_tail(ents), self_sigs, acc);
    } else {
      return xal_add_mod_sigs(al_tail(ents), self_sigs, al_put(acc, k, al_tail(e)));
    }
  }
}

/// Expand all (import <mod>) declarations in a unit into its externs map.
[[nodiscard]] XalUniqanymap xal_collect_import_externs(std::string ibin, int64_t pos, int64_t n, std::unordered_map<std::string, std::vector<XalStranypair>> mod_sig_map, XalStrset self_sigs, XalUniqanymap acc) {
  if (pos >= n) {
    return acc;
  } else {
    const auto [imp_mod, npos] = xal_read_str_at(ibin, pos);
    const auto ents = al_map_get_or(mod_sig_map, imp_mod, nullptr);
    return xal_collect_import_externs(
      ibin,
      npos,
      n,
      mod_sig_map,
      self_sigs,
      xal_add_mod_sigs(ents, self_sigs, acc)
    );
  }
}

/// Convert a HAMT map into an association list over the given key list.
template <typename K = AlVal, typename V = AlVal>
[[nodiscard]] std::vector<std::pair<K, V>> xal_map_to_alist(std::vector<K> keys, std::unordered_map<K, V> mp, std::vector<std::pair<K, V>> acc) {
  if (al_list_empty(keys)) {
    return acc;
  } else {
    const auto key = al_head(keys);
    return xal_map_to_alist(al_tail(keys), mp, al_cons(al_cons(key, al_get(mp, key)), acc));
  }
}

/// The compiler itself derives each module's interface (`xa-xao-iface`, run once
/// per distinct source+compiler and cached as an authenticated xif_<key>.xif
/// file). Line protocol: "XIF1" / "T trig..." / "M <meta>" / "S <name> <ar> <stub>".
/// A dependent module receives (xif-meta ..)/(xif-sig ..) items for exactly the
/// sibling names it references; they are part of its object cache key, so a
/// changed interface recompiles precisely the dependents that use it.
/// Find the offset of the next LF byte or end-of-text in an XIF1 interface buffer.
[[nodiscard]] int64_t xal_xif_line_end(std::string text, int64_t pos, int64_t n) {
  const auto nl = al_string_find(text, "\n", pos);
  if (nl < int64_t{0}) {
    return n;
  } else {
    return nl;
  }
}

/// Split an XIF1 'T' trigger line on ASCII spaces and unescape each token, failing closed on malformed escapes.
[[nodiscard]] std::tuple<AlVal, AlVal> xal_xif_split_sp(std::string s, int64_t i, int64_t n, int64_t start, XalStrlist acc) {
  if (i >= n) {
    if (start < n) {
      const auto u = xal_unesc_slice(s, start, n);
      if (al_is_null(u)) {
        return std::make_tuple(nullptr, "Malformed interface trigger line");
      } else {
        return std::make_tuple(al_reverse(al_cons(u, acc)), nullptr);
      }
    } else {
      return std::make_tuple(al_reverse(acc), nullptr);
    }
  } else if (al_at(s, i) == int64_t{32}) {
    if (start < i) {
      const auto u = xal_unesc_slice(s, start, i);
      if (al_is_null(u)) {
        return std::make_tuple(nullptr, "Malformed interface trigger line");
      } else {
        return xal_xif_split_sp(
          s,
          al_fx_add(i, int64_t{1}),
          n,
          al_fx_add(i, int64_t{1}),
          al_cons(u, acc)
        );
      }
    } else {
      return xal_xif_split_sp(s, al_fx_add(i, int64_t{1}), n, al_fx_add(i, int64_t{1}), acc);
    }
  } else {
    return xal_xif_split_sp(s, al_fx_add(i, int64_t{1}), n, start, acc);
  }
}

/// Reverse single-line XIF1 payload escapes (\\, \n, \r) on s[a,b), returning nil on malformed escapes or raw CR/LF.
[[nodiscard]] AlVal xal_xif_unesc_line_loop(std::string s, int64_t i, int64_t b, int64_t start, XalStrlist acc) {
  if (i >= b) {
    return al_bytes_concat(al_reverse(al_cons(al_sub(s, start, b), acc)));
  } else if ((al_at(s, i) == int64_t{10}) || (al_at(s, i) == int64_t{13})) {
    return nullptr;
  } else if (!(al_at(s, i) == int64_t{92})) {
    return xal_xif_unesc_line_loop(s, al_fx_add(i, int64_t{1}), b, start, acc);
  } else if (al_fx_add(i, int64_t{1}) >= b) {
    return nullptr;
  } else {
    const auto c = al_at(s, al_fx_add(i, int64_t{1}));
    const auto rep = [&]() -> AlVal {
      if (c == int64_t{92}) {
        return "\\";
      } else if (c == int64_t{110}) {
        return "\n";
      } else if (c == int64_t{114}) {
        return "\r";
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(rep)) {
      return nullptr;
    } else {
      return xal_xif_unesc_line_loop(
        s,
        al_fx_add(i, int64_t{2}),
        b,
        al_fx_add(i, int64_t{2}),
        al_cons(rep, al_cons(al_sub(s, start, i), acc))
      );
    }
  }
}

/// Decode an escaped XIF1 'M' or 'S' payload slice, returning nil if framing escapes are malformed.
[[nodiscard]] AlVal xal_xif_unesc_line(std::string s, int64_t a, int64_t b) {
  if (a >= b) {
    return nullptr;
  } else {
    return xal_xif_unesc_line_loop(s, a, b, a, nullptr);
  }
}

/// Check that xs is a proper list of non-empty strings (for validating __xa_mod_meta export/nullary/macro lists).
[[nodiscard]] bool xal_xif_str_list_p(auto xs) {
  if (al_is_null(xs)) {
    return true;
  } else if (al_is_pair(xs) && al_is_str(al_head(xs)) && (al_len(al_head(xs)) > int64_t{0})) {
    return xal_xif_str_list_p(al_tail(xs));
  } else {
    return false;
  }
}

/// Check that xs is a proper list of (non-empty-string . non-neg-int) pairs (for validating __xa_mod_meta type lists).
[[nodiscard]] bool xal_xif_typ_list_p(auto xs) {
  if (al_is_null(xs)) {
    return true;
  } else if (al_is_pair(xs)) {
    const auto e = al_head(xs);
    if (al_is_pair(e) &&
      al_is_str(al_head(e)) &&
      (al_len(al_head(e)) > int64_t{0}) &&
      al_is_int(al_tail(e)) &&
      (al_tail(e) >= int64_t{0})) {
      return xal_xif_typ_list_p(al_tail(xs));
    } else {
      return false;
    }
  } else {
    return false;
  }
}

/// Check the parameter list of one Wave-T9C trait method: `(("<param>" <type>) ...)`, never dotted pairs, so a
/// record stays readable by the one reader every tool shares.
[[nodiscard]] bool xal_xif_trait_params_p(auto ps) {
  if (al_is_null(ps)) {
    return true;
  } else if (al_is_pair(ps)) {
    const auto p = al_head(ps);
    if (al_is_pair(p) &&
      xal_xif_proper_list_p(p) &&
      (xal_list_len(p) == int64_t{2}) &&
      al_is_str(al_head(p)) &&
      (al_len(al_head(p)) > int64_t{0})) {
      return xal_xif_trait_params_p(al_tail(ps));
    } else {
      return false;
    }
  } else {
    return false;
  }
}

/// Check the optional contract slot of a trait method: a non-empty proper list of `(requires e ...)` /
/// `(ensures e ...)` / `(decreases e ...)` clauses, mirroring the compiler's `xa-tr-valid-ctrs-p`.
[[nodiscard]] bool xal_xif_trait_ctrs_p(auto cs) {
  if (al_is_null(cs)) {
    return true;
  } else if (al_is_pair(cs)) {
    const auto c = al_head(cs);
    if (al_is_pair(c) &&
      xal_xif_proper_list_p(c) &&
      al_is_sym(al_head(c)) &&
      (!al_is_null(al_head(c))) &&
      al_is_pair(al_tail(c)) &&
      al_truthy([&]() -> AlVal {
        const auto h = al_string_downcase(al_str(al_head(c)));
        return (al_equal(h, "requires") || al_equal(h, "ensures") || al_equal(h, "decreases"));
      }())) {
      return xal_xif_trait_ctrs_p(al_tail(cs));
    } else {
      return false;
    }
  } else {
    return false;
  }
}

/// Check the method list of a __xa_trait_meta record: each entry is
/// `("<Method>" (("<param>" <type>) ...) <ret> ("<eff>" ...) [((requires ...) (ensures ...) ...)] [<default-p>])`
/// with a declared return type; the fifth slot carries the method's contracts to impls in sibling units and the
/// optional Wave-T11 sixth slot marks a method the trait declares a default body for.
[[nodiscard]] bool xal_xif_trait_methods_p(auto ms) {
  if (al_is_null(ms)) {
    return true;
  } else if (al_is_pair(ms)) {
    const auto m = al_head(ms);
    if (al_is_pair(m) &&
      xal_xif_proper_list_p(m) &&
      xal_xif_trait_method_shape_p(m) &&
      al_is_str(al_nth(int64_t{0}, m)) &&
      (al_len(al_nth(int64_t{0}, m)) > int64_t{0}) &&
      xal_xif_trait_params_p(al_nth(int64_t{1}, m)) &&
      (!(al_is_null(al_nth(int64_t{2}, m)))) &&
      xal_xif_str_list_p(al_nth(int64_t{3}, m))) {
      return xal_xif_trait_methods_p(al_tail(ms));
    } else {
      return false;
    }
  } else {
    return false;
  }
}

/// Check the slot count and optional tail slots of one trait method entry: 4 bare slots, a 5th carrying the
/// method's contract clauses, or a Wave-T11 6th marking a method the trait declares a default body for (whose
/// contract slot may be empty).
[[nodiscard]] bool xal_xif_trait_method_shape_p(auto m) {
  const auto n = xal_list_len(m);
  if (n == int64_t{4}) {
    return true;
  } else if (n == int64_t{5}) {
    return (al_is_pair(al_nth(int64_t{4}, m)) && xal_xif_trait_ctrs_p(al_nth(int64_t{4}, m)));
  } else if (n == int64_t{6}) {
    return ((al_is_null(al_nth(int64_t{4}, m)) ||
        (al_is_pair(al_nth(int64_t{4}, m)) && xal_xif_trait_ctrs_p(al_nth(int64_t{4}, m)))) &&
      (al_is_null(al_nth(int64_t{5}, m)) || al_equal(al_nth(int64_t{5}, m), true)));
  } else {
    return false;
  }
}

/// Check the optional Wave-T11 supertrait slot of a __xa_trait_meta record: a proper list of non-empty lowercased
/// trait names, so `(trait (Ord a) :super (Eq a) ...)` publishes the supertraits an impl of `Ord` also owes.
[[nodiscard]] bool xal_xif_trait_supers_p(auto ss) {
  if (al_is_null(ss)) {
    return true;
  } else if (al_is_pair(ss)) {
    if (al_is_str(al_head(ss)) && (al_len(al_head(ss)) > int64_t{0})) {
      return xal_xif_trait_supers_p(al_tail(ss));
    } else {
      return false;
    }
  } else {
    return false;
  }
}

/// Check the optional Wave-T11 constraint slot of a __xa_impl_meta record: a proper list of
/// `("<tparam>" "<trait>" ...)` entries, the obligations a parameterized `(impl ((a Ord)) (Ord (list a)) ...)`
/// places on its type arguments.
[[nodiscard]] bool xal_xif_impl_constraints_p(auto cs) {
  if (al_is_null(cs)) {
    return true;
  } else if (al_is_pair(cs)) {
    const auto c = al_head(cs);
    if (al_is_pair(c) &&
      xal_xif_proper_list_p(c) &&
      (xal_list_len(c) >= int64_t{2}) &&
      xal_xif_str_list_p(c)) {
      return xal_xif_impl_constraints_p(al_tail(cs));
    } else {
      return false;
    }
  } else {
    return false;
  }
}

/// Check the method list of a __xa_impl_meta record: each entry is `("<method>" "<mangled>")`, pairing a trait
/// method with the impl helper name the shared mangling contract gives it.
[[nodiscard]] bool xal_xif_impl_methods_p(auto ms) {
  if (al_is_null(ms)) {
    return true;
  } else if (al_is_pair(ms)) {
    const auto m = al_head(ms);
    if (al_is_pair(m) &&
      xal_xif_proper_list_p(m) &&
      (xal_list_len(m) == int64_t{2}) &&
      al_is_str(al_nth(int64_t{0}, m)) &&
      (al_len(al_nth(int64_t{0}, m)) > int64_t{0}) &&
      al_is_str(al_nth(int64_t{1}, m)) &&
      (al_len(al_nth(int64_t{1}, m)) > int64_t{0})) {
      return xal_xif_impl_methods_p(al_tail(ms));
    } else {
      return false;
    }
  } else {
    return false;
  }
}

/// Validate that an unescaped XIF1 'M' payload parses as one well-formed __xa_struct_meta, __xa_data_meta, __xa_data_base, __xa_type_meta, __xa_mod_meta,
/// Wave-T9C trait/impl, or Wave-T14 __xa_tgen_meta (`xal-tgen-valid-p`) / __xa_tgen_none / __xa_tgen_retry form.
/// A __xa_type_meta record must carry its type-parameter list (effect parameters included, as "!e") in slot
/// 3 with exactly `arity` entries, so a record with tparams and target swapped is rejected here rather than
/// reaching the compiler's own interface validation.
[[nodiscard]] bool xal_xif_valid_meta_p(std::string m) {
  const auto r = al_try_parse_lisp(m);
  if (!(al_eq(al_at_c<0>(r), al_sym("ok")))) {
    return false;
  } else {
    const auto fs = al_at_c<1>(r);
    return (al_is_pair(fs) &&
      al_is_null(al_tail(fs)) &&
      al_truthy([&]() -> AlVal {
        const auto f = al_head(fs);
        return al_and(
          al_is_pair(f),
          [&]() -> AlVal {
            return al_and(
              xal_xif_proper_list_p(f),
              [&]() -> AlVal {
                return al_and(
                  al_is_sym(al_head(f)),
                  [&]() -> AlVal {
                    return [&]() -> AlVal {
                      const auto h = al_string_downcase(al_str(al_head(f)));
                      if (al_equal(h, "__xa_struct_meta")) {
                        return ((xal_list_len(f) >= int64_t{4}) &&
                          al_is_str(al_nth(int64_t{1}, f)) &&
                          (al_len(al_nth(int64_t{1}, f)) > int64_t{0}) &&
                          al_is_int(al_nth(int64_t{2}, f)) &&
                          (!(al_is_f64(al_nth(int64_t{2}, f)))) &&
                          (al_nth(int64_t{2}, f) >= int64_t{0}) &&
                          xal_xif_proper_list_p(al_nth(int64_t{3}, f)));
                      } else if (al_equal(h, "__xa_data_meta")) {
                        return ((xal_list_len(f) >= int64_t{4}) &&
                          al_is_str(al_nth(int64_t{1}, f)) &&
                          (al_len(al_nth(int64_t{1}, f)) > int64_t{0}) &&
                          al_is_int(al_nth(int64_t{2}, f)) &&
                          (!(al_is_f64(al_nth(int64_t{2}, f)))) &&
                          xal_xif_proper_list_p(al_nth(int64_t{3}, f)));
                      } else if (al_equal(h, "__xa_data_base")) {
                        return ((xal_list_len(f) == int64_t{3}) &&
                          al_is_str(al_nth(int64_t{1}, f)) &&
                          (al_len(al_nth(int64_t{1}, f)) > int64_t{0}) &&
                          al_is_int(al_nth(int64_t{2}, f)) &&
                          (!(al_is_f64(al_nth(int64_t{2}, f)))) &&
                          (al_nth(int64_t{2}, f) >= int64_t{1000}) &&
                          (al_nth(int64_t{2}, f) < int64_t{6401000}) &&
                          (al_mod(al_fx_sub(al_nth(int64_t{2}, f), int64_t{1000}), int64_t{64}) == int64_t{0}));
                      } else if (al_equal(h, "__xa_type_meta")) {
                        return al_and(
                          al_or(
                            (xal_list_len(f) == int64_t{5}),
                            [&]() -> AlVal {
                              return al_and(
                                (xal_list_len(f) == int64_t{6}),
                                [&]() -> AlVal {
                                  return (al_eq(al_nth(int64_t{5}, f), true) || xal_xif_ref_mark_p(al_nth(int64_t{5}, f)));
                                }
                              );
                            }
                          ),
                          [&]() -> AlVal {
                            return (al_is_str(al_nth(int64_t{1}, f)) &&
                              (al_len(al_nth(int64_t{1}, f)) > int64_t{0}) &&
                              al_is_int(al_nth(int64_t{2}, f)) &&
                              (!(al_is_f64(al_nth(int64_t{2}, f)))) &&
                              (al_nth(int64_t{2}, f) >= int64_t{0}) &&
                              xal_xif_str_list_p(al_nth(int64_t{3}, f)) &&
                              (xal_list_len(al_nth(int64_t{3}, f)) == al_nth(int64_t{2}, f)));
                          }
                        );
                      } else if (al_equal(h, "__xa_trait_meta")) {
                        return al_and(
                          (xal_list_len(f) >= int64_t{5}),
                          [&]() -> AlVal {
                            return al_and(
                              (xal_list_len(f) <= int64_t{6}),
                              [&]() -> AlVal {
                                return al_and(
                                  al_is_str(al_nth(int64_t{1}, f)),
                                  [&]() -> AlVal {
                                    return al_and(
                                      (al_len(al_nth(int64_t{1}, f)) > int64_t{0}),
                                      [&]() -> AlVal {
                                        return al_and(
                                          al_is_str(al_nth(int64_t{2}, f)),
                                          [&]() -> AlVal {
                                            return al_and(
                                              (al_len(al_nth(int64_t{2}, f)) > int64_t{0}),
                                              [&]() -> AlVal {
                                                return al_and(
                                                  al_is_str(al_nth(int64_t{3}, f)),
                                                  [&]() -> AlVal {
                                                    return al_and(
                                                      (al_len(al_nth(int64_t{3}, f)) > int64_t{0}),
                                                      [&]() -> AlVal {
                                                        return al_and(
                                                          xal_xif_proper_list_p(al_nth(int64_t{4}, f)),
                                                          [&]() -> AlVal {
                                                            return al_and(
                                                              al_is_pair(al_nth(int64_t{4}, f)),
                                                              [&]() -> AlVal {
                                                                return al_and(
                                                                  xal_xif_trait_methods_p(al_nth(int64_t{4}, f)),
                                                                  [&]() -> AlVal {
                                                                    return al_or(
                                                                      (xal_list_len(f) == int64_t{5}),
                                                                      [&]() -> AlVal {
                                                                        return (xal_xif_proper_list_p(al_nth(int64_t{5}, f)) &&
                                                                          xal_xif_trait_supers_p(al_nth(int64_t{5}, f)));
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
                      } else if (al_equal(h, "__xa_impl_meta")) {
                        return al_and(
                          (xal_list_len(f) >= int64_t{4}),
                          [&]() -> AlVal {
                            return al_and(
                              (xal_list_len(f) <= int64_t{5}),
                              [&]() -> AlVal {
                                return al_and(
                                  al_is_str(al_nth(int64_t{1}, f)),
                                  [&]() -> AlVal {
                                    return al_and(
                                      (al_len(al_nth(int64_t{1}, f)) > int64_t{0}),
                                      [&]() -> AlVal {
                                        return al_and(
                                          al_is_str(al_nth(int64_t{2}, f)),
                                          [&]() -> AlVal {
                                            return al_and(
                                              (al_len(al_nth(int64_t{2}, f)) > int64_t{0}),
                                              [&]() -> AlVal {
                                                return al_and(
                                                  xal_xif_proper_list_p(al_nth(int64_t{3}, f)),
                                                  [&]() -> AlVal {
                                                    return al_and(
                                                      al_is_pair(al_nth(int64_t{3}, f)),
                                                      [&]() -> AlVal {
                                                        return al_and(
                                                          xal_xif_impl_methods_p(al_nth(int64_t{3}, f)),
                                                          [&]() -> AlVal {
                                                            return al_or(
                                                              (xal_list_len(f) == int64_t{4}),
                                                              [&]() -> AlVal {
                                                                return (xal_xif_proper_list_p(al_nth(int64_t{4}, f)) &&
                                                                  xal_xif_impl_constraints_p(al_nth(int64_t{4}, f)));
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
                      } else if (al_equal(h, "__xa_tgen_meta")) {
                        return al_and(
                          al_string_eq_at(m, int64_t{0}, "(__xa_tgen_meta "),
                          [&]() -> AlVal {
                            return xal_tgen_valid_p(f);
                          }
                        );
                      } else if (al_equal(h, "__xa_tgen_retry")) {
                        return (al_equal(m, "(__xa_tgen_retry)") && (xal_list_len(f) == int64_t{1}));
                      } else if (al_equal(h, "__xa_tgen_none")) {
                        return al_and(
                          al_string_eq_at(m, int64_t{0}, "(__xa_tgen_none "),
                          [&]() -> AlVal {
                            return al_and(
                              (xal_list_len(f) == int64_t{3}),
                              [&]() -> AlVal {
                                return al_and(
                                  xal_tgen_name_p(al_nth(int64_t{1}, f)),
                                  [&]() -> AlVal {
                                    return (al_is_str(al_nth(int64_t{2}, f)) && (al_len(al_nth(int64_t{2}, f)) > int64_t{0}));
                                  }
                                );
                              }
                            );
                          }
                        );
                      } else if (al_equal(h, "__xa_xif_feat")) {
                        return al_and(xal_t18_feat_marker_p(m), [&]() -> AlVal { return (xal_list_len(f) == int64_t{2}); });
                      } else if (al_equal(h, "__xa_mod_meta")) {
                        return ((xal_list_len(f) == int64_t{6}) &&
                          al_is_str(al_nth(int64_t{1}, f)) &&
                          (al_len(al_nth(int64_t{1}, f)) > int64_t{0}) &&
                          xal_xif_str_list_p(al_nth(int64_t{2}, f)) &&
                          xal_xif_typ_list_p(al_nth(int64_t{3}, f)) &&
                          xal_xif_str_list_p(al_nth(int64_t{4}, f)) &&
                          xal_xif_str_list_p(al_nth(int64_t{5}, f)));
                      } else if (al_truthy(xal_t15_member_p(
                        h,
                        al_list("__xa_trait_meta2", "__xa_impl_meta2", "__xa_xif_feat", "__xa_newtype_meta")
                      ))) {
                        return xal_xif_valid_meta2_p(h, m, f);
                      } else if (al_truthy(xal_xu_head_p(h))) {
                        return xal_xu_valid_p(h, m, f);
                      } else if (al_equal(h, "abi-entry")) {
                        return xa_xao_abi_entry_form_ok_p(f);
                      } else {
                        return nullptr;
                      }
                    }();
                  }
                );
              }
            );
          }
        );
      }()));
  }
}

/// Check that xs is a proper list of non-nil symbols (generic/effect-polymorphic def header params).
[[nodiscard]] bool xal_xif_sym_list_p(auto xs) {
  if (al_is_null(xs)) {
    return true;
  } else if (al_is_pair(xs) && al_is_sym(al_head(xs)) && (!al_is_null(al_head(xs)))) {
    return xal_xif_sym_list_p(al_tail(xs));
  } else {
    return false;
  }
}

/// Check one def header type-parameter entry: a bare `a`/`!e` symbol, a `(a Trait ...)` constraint, or a constraint with list effect args like `(Store a (!io !fs))`.
[[nodiscard]] bool xal_xif_hdr_tparam_p(auto x) {
  return ((al_is_sym(x) && (!al_is_null(x))) ||
    (al_is_pair(x) &&
      xal_xif_proper_list_p(x) &&
      al_is_pair(al_tail(x)) &&
      al_is_sym(al_head(x)) &&
      (!al_is_null(al_head(x))) &&
      al_truthy(xal_t18_hdr_entry_args_p(al_tail(x)))));
}

/// Check a def header's type-parameter list, accepting trait-constrained entries and Wave-T15/T18 `:where` tails beside plain tparams.
[[nodiscard]] bool xal_xif_hdr_tparam_list_p(auto xs) {
  if (al_is_null(xs)) {
    return true;
  } else if (al_is_pair(xs) &&
    al_is_sym(al_head(xs)) &&
    (!al_is_null(al_head(xs))) &&
    al_equal(al_string_downcase(al_str(al_head(xs))), ":where")) {
    return al_truthy(xal_t15_where_p(al_tail(xs)));
  } else if (al_is_pair(xs) && xal_xif_hdr_tparam_p(al_head(xs))) {
    return xal_xif_hdr_tparam_list_p(al_tail(xs));
  } else {
    return false;
  }
}

/// True when the worklist holds no symbol in the reserved `__xa_` namespace, no improper tail, and at most 4096
/// nodes: a serialized refinement predicate may only name user code and builtins (float and vector literals are data).
// local
[[nodiscard]] bool xal_xif_mark_clean_p(std::vector<AlVal> stk, int64_t n) {
  if (al_list_empty(stk)) {
    return true;
  } else if (n > int64_t{4096}) {
    return false;
  } else if (al_is_pair(al_head(stk))) {
    if (xal_xif_proper_list_p(al_head(stk))) {
      return xal_xif_mark_clean_p(al_append(al_head(stk), al_tail(stk)), al_fx_add(n, int64_t{1}));
    } else {
      return false;
    }
  } else if (al_is_sym(al_head(stk)) &&
    (!al_is_null(al_head(stk))) &&
    al_truthy([&]() -> AlVal {
      const auto s = al_string_downcase(al_str(al_head(stk)));
      return ((al_len(s) >= int64_t{5}) && al_equal(al_sub(s, int64_t{0}, int64_t{5}), "__xa_"));
    }())) {
    return false;
  } else {
    return xal_xif_mark_clean_p(al_tail(stk), al_fx_add(n, int64_t{1}));
  }
}

/// True for a refinement binder symbol, exactly as the compiler's `xa-ref-binder-sym-p`: not nil, `t`, `_`, a keyword,
/// a `!` effect token or a module-qualified `a/b` name (the reserved `__xa_` space is rejected by the clean check).
// local
[[nodiscard]] bool xal_xif_binder_p(auto b) {
  return (al_is_sym(b) &&
    (!al_is_null(b)) &&
    (!(al_eq(b, true))) &&
    al_truthy([&]() -> AlVal {
      const auto s = al_string_downcase(al_str(b));
      return ((al_len(s) > int64_t{0}) &&
        (!(al_at_c<0>(s) == int64_t{58})) &&
        (!(al_at_c<0>(s) == int64_t{33})) &&
        (!(al_equal(s, "t"))) &&
        (!(al_equal(s, "nil"))) &&
        (!(al_equal(s, "_"))) &&
        (al_string_find(s, "/", int64_t{0}) < int64_t{0}));
    }()));
}

/// True when every element of `ps` is a call-shaped predicate `(head ...)` with a symbol head.
// local
[[nodiscard]] bool xal_xif_preds_p(auto ps) {
  if (al_is_null(ps)) {
    return true;
  } else if (al_is_pair(ps) &&
    al_is_pair(al_head(ps)) &&
    al_is_sym(al_head(al_head(ps))) &&
    (!al_is_null(al_head(al_head(ps))))) {
    return xal_xif_preds_p(al_tail(ps));
  } else {
    return false;
  }
}

/// True when every chain level is `(binder pred ...)` with at least one predicate.
// local
[[nodiscard]] bool xal_xif_levels_p(auto lvs) {
  if (al_is_null(lvs)) {
    return true;
  } else if (al_is_pair(lvs) &&
    al_is_pair(al_head(lvs)) &&
    xal_xif_binder_p(al_head(al_head(lvs))) &&
    al_is_pair(al_tail(al_head(lvs))) &&
    xal_xif_preds_p(al_tail(al_head(lvs)))) {
    return xal_xif_levels_p(al_tail(lvs));
  } else {
    return false;
  }
}

/// Head of a container type node of a `(ctr T)` mark (`list`, `vec`, `vector`, `pvec`, `map`), or "".
// local
[[nodiscard]] std::string xal_xif_ctr_head(auto x) {
  if (al_is_pair(x) && al_is_sym(al_head(x)) && (!al_is_null(al_head(x)))) {
    const auto h = al_string_downcase(al_str(al_head(x)));
    const auto n = xal_list_len(x);
    if ((n == int64_t{2}) &&
      (al_equal(h, "list") || al_equal(h, "vec") || al_equal(h, "vector") || al_equal(h, "pvec"))) {
      return h;
    } else if ((n == int64_t{3}) &&
      (al_equal(h, "vec") || al_equal(h, "vector")) &&
      (al_is_sym(al_nth(int64_t{2}, x)) ||
        (al_is_int(al_nth(int64_t{2}, x)) && (!(al_is_f64(al_nth(int64_t{2}, x))))))) {
      return h;
    } else if ((n == int64_t{3}) && al_equal(h, "map")) {
      return h;
    } else {
      return "";
    }
  } else {
    return "";
  }
}

/// True for a record type node `(record item ...)`.
// local
[[nodiscard]] bool xal_xif_rec_p(auto x) {
  return (al_is_pair(x) &&
    al_is_sym(al_head(x)) &&
    al_equal(al_string_downcase(al_str(al_head(x))), "record"));
}

/// True for a nullable type node `(? T)`.
// local
[[nodiscard]] bool xal_xif_opt_p(auto x) {
  return (al_is_pair(x) &&
    al_is_sym(al_head(x)) &&
    al_equal(al_str(al_head(x)), "?") &&
    (xal_list_len(x) == int64_t{2}));
}

/// True for the top of a `(ctr T)` mark: a container, a nullable container or alias name `(? Name)`, or a record.
// local
[[nodiscard]] bool xal_xif_ctr_top_p(auto x) {
  const auto t0 = al_if(xal_xif_opt_p(x), [&]() { return al_nth(int64_t{1}, x); }, [&]() { return x; });
  return (xal_xif_rec_p(t0) ||
    (!(al_equal(xal_xif_ctr_head(t0), ""))) ||
    (xal_xif_opt_p(x) && al_is_sym(t0) && (!al_is_null(t0)) && (!(al_eq(t0, true)))));
}

/// Field types of a record's items `(:k T)` / `(:k :opt T)` pushed onto `stk`; `&open` and its row stay out.
// local
[[nodiscard]] std::vector<AlVal> xal_xif_rec_items(AlVal items, std::vector<AlVal> stk) {
  if (!al_is_pair(items)) {
    return stk;
  } else if (al_is_pair(al_head(items)) && (xal_list_len(al_head(items)) >= int64_t{2})) {
    return xal_xif_rec_items(al_tail(items), al_cons(al_head(al_reverse(al_head(items))), stk));
  } else {
    return xal_xif_rec_items(al_tail(items), stk);
  }
}

/// Validates every type node of a `(ctr T)` mark: names, length indices, containers, `(? T)`, record forms, and
/// inline refinement specs `(Base binder pred ...)` with a valid binder and call-shaped predicates.
// local
[[nodiscard]] bool xal_xif_ctr_types_p(std::vector<AlVal> stk, int64_t n) {
  if (al_list_empty(stk)) {
    return true;
  } else if (n > int64_t{4096}) {
    return false;
  } else if (al_is_sym(al_head(stk)) || (al_is_int(al_head(stk)) && (!al_is_f64(al_head(stk))))) {
    return xal_xif_ctr_types_p(al_tail(stk), al_fx_add(n, int64_t{1}));
  } else if (!(al_is_pair(al_head(stk)) && xal_xif_proper_list_p(al_head(stk)))) {
    return false;
  } else if (!(al_equal(xal_xif_ctr_head(al_head(stk)), ""))) {
    return xal_xif_ctr_types_p(
      al_append(al_tail(al_head(stk)), al_tail(stk)),
      al_fx_add(n, int64_t{1})
    );
  } else if (xal_xif_opt_p(al_head(stk))) {
    return xal_xif_ctr_types_p(
      al_cons(al_nth(int64_t{1}, al_head(stk)), al_tail(stk)),
      al_fx_add(n, int64_t{1})
    );
  } else if (xal_xif_rec_p(al_head(stk))) {
    return xal_xif_ctr_types_p(
      xal_xif_rec_items(al_tail(al_head(stk)), al_tail(stk)),
      al_fx_add(n, int64_t{1})
    );
  } else if ((xal_list_len(al_head(stk)) >= int64_t{3}) &&
    al_is_sym(al_head(al_head(stk))) &&
    xal_xif_binder_p(al_nth(int64_t{1}, al_head(stk))) &&
    xal_xif_preds_p(al_tail(al_tail(al_head(stk))))) {
    return xal_xif_ctr_types_p(al_tail(stk), al_fx_add(n, int64_t{1}));
  } else {
    return false;
  }
}

/// Strict check of slot 5 of a `__xa_type_meta` record: `(refine (binder pred ...) ...)`, the base-first chain
/// levels of a refined alias, or `(ctr T)`, the raw container, nullable container or record target of an alias that
/// carries a refinement inside.
// local
[[nodiscard]] bool xal_xif_ref_mark_p(auto m) {
  return (al_is_pair(m) &&
    xal_xif_proper_list_p(m) &&
    al_is_sym(al_head(m)) &&
    al_is_pair(al_tail(m)) &&
    xal_xif_mark_clean_p(std::vector<AlVal>{m}, int64_t{0}) &&
    al_truthy([&]() -> AlVal {
      const auto h = al_string_downcase(al_str(al_head(m)));
      if (al_equal(h, "refine")) {
        return xal_xif_levels_p(al_tail(m));
      } else if (al_equal(h, "ctr")) {
        return (al_is_null(al_tail(al_tail(m))) &&
          xal_xif_ctr_top_p(al_nth(int64_t{1}, m)) &&
          xal_xif_ctr_types_p(std::vector<AlVal>{al_nth(int64_t{1}, m)}, int64_t{0}));
      } else {
        return nullptr;
      }
    }()));
}

/// Check that xs is a proper nil-terminated list (rejecting dotted tails on XIF1 stubs).
[[nodiscard]] bool xal_xif_proper_list_p(auto xs) {
  if (al_is_null(xs)) {
    return true;
  } else if (al_is_pair(xs)) {
    return xal_xif_proper_list_p(al_tail(xs));
  } else {
    return false;
  }
}

/// Count bound parameters in an XIF1 stub parameter list, excluding the `&rest` variadic marker.
[[nodiscard]] int64_t xal_xif_param_count(auto ps, int64_t acc) {
  if (al_is_null(ps)) {
    return acc;
  } else if (al_is_sym(al_head(ps)) &&
    (!al_is_null(al_head(ps))) &&
    al_equal(al_string_downcase(al_str(al_head(ps))), "&rest")) {
    return xal_xif_param_count(al_tail(ps), acc);
  } else {
    return xal_xif_param_count(al_tail(ps), al_fx_add(acc, int64_t{1}));
  }
}

/// Validate that an unescaped XIF1 'S' stub parses as one plain or generic/effect-poly def/defun matching the declared name, with optional expected arity (`< 0` skips arity match).
[[nodiscard]] bool xal_xif_valid_stub_ar_p(std::string name, int64_t ar, std::string stub) {
  const auto r = al_try_parse_lisp(stub);
  if (!(al_eq(al_at_c<0>(r), al_sym("ok")))) {
    return false;
  } else {
    const auto fs = al_at_c<1>(r);
    return (al_is_pair(fs) &&
      al_is_null(al_tail(fs)) &&
      al_truthy([&]() -> AlVal {
        const auto f = al_head(fs);
        return al_and(
          al_is_pair(f),
          [&]() -> AlVal {
            return al_and(
              xal_xif_proper_list_p(f),
              [&]() -> AlVal {
                return al_and(
                  al_is_sym(al_head(f)),
                  [&]() -> AlVal {
                    return al_and(
                      [&]() -> AlVal {
                        const auto h = al_string_downcase(al_str(al_head(f)));
                        return (al_equal(h, "def") || al_equal(h, "defun"));
                      }(),
                      [&]() -> AlVal {
                        return al_and(
                          al_is_pair(al_tail(f)),
                          [&]() -> AlVal {
                            return al_and(
                              al_is_pair(al_tail(al_tail(f))),
                              [&]() -> AlVal {
                                return al_and(
                                  al_is_pair(al_tail(al_tail(al_tail(f)))),
                                  [&]() -> AlVal {
                                    return al_and(
                                      xal_xif_proper_list_p(al_nth(int64_t{2}, f)),
                                      [&]() -> AlVal {
                                        return al_and(
                                          xal_xif_records_ok_p(
                                            xal_xif_stub_param_types(al_nth(int64_t{2}, f), al_list(al_tail(al_tail(al_tail(f))))),
                                            int64_t{0}
                                          ),
                                          [&]() -> AlVal {
                                            return al_and(
                                              ((ar < int64_t{0}) || (xal_xif_param_count(al_nth(int64_t{2}, f), int64_t{0}) == ar)),
                                              [&]() -> AlVal {
                                                return [&]() -> AlVal {
                                                  const auto hdr = al_nth(int64_t{1}, f);
                                                  if (al_is_sym(hdr) && (!al_is_null(hdr))) {
                                                    return al_equal(al_string_downcase(al_str(hdr)), al_string_downcase(name));
                                                  } else if (al_is_pair(hdr) &&
                                                    al_is_sym(al_head(hdr)) &&
                                                    (!al_is_null(al_head(hdr))) &&
                                                    al_is_pair(al_tail(hdr)) &&
                                                    xal_xif_hdr_tparam_list_p(al_tail(hdr))) {
                                                    return al_equal(al_string_downcase(al_str(al_head(hdr))), al_string_downcase(name));
                                                  } else {
                                                    return nullptr;
                                                  }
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
      }()));
  }
}

/// Wave-T15: every `(record ...)` / `(!record ...)` form inside a stub's parameter list and return spec must follow
/// the record grammar (keyword keys, `(:k T)` or `(:k :opt T)`, no duplicate key, `&open [r]` last), so a hand-edited
/// `(record (:k))` is rejected rather than accepted as a well-formed list. Explicit stack; bounded node count.
[[nodiscard]] bool xal_xif_records_ok_p(auto stk, int64_t n) {
  if (al_is_null(stk)) {
    return true;
  } else if (n > int64_t{100000}) {
    return false;
  } else if (!al_is_pair(al_head(stk))) {
    return xal_xif_records_ok_p(al_tail(stk), al_fx_add(n, int64_t{1}));
  } else if (xal_xif_rec_head_p(al_head(al_head(stk)))) {
    return (xal_xif_rec_items_ok_p(al_tail(al_head(stk)), nullptr) &&
      al_truthy(xal_t21_rec_fields_ok_p(al_tail(al_head(stk)))) &&
      xal_xif_records_ok_p(
        xal_xif_rec_push_types(al_tail(al_head(stk)), al_tail(stk)),
        al_fx_add(n, int64_t{1})
      ));
  } else if (al_truthy(xal_t18_dyn_head_p(al_head(al_head(stk))))) {
    return (al_truthy(xal_t18_dyn_type_p(al_head(stk))) &&
      xal_xif_records_ok_p(
        xal_t18_dyn_push_types(al_head(stk), al_tail(stk)),
        al_fx_add(n, int64_t{1})
      ));
  } else if (al_truthy(xal_t21_vec_form_p(al_head(stk)))) {
    return (al_truthy(xal_t21_vec_type_ok_p(al_head(stk))) &&
      xal_xif_records_ok_p(
        xal_t21_vec_push_types(al_head(stk), al_tail(stk)),
        al_fx_add(n, int64_t{1})
      ));
  } else {
    return xal_xif_records_ok_p(
      xal_xif_push_elems(al_head(stk), al_tail(stk)),
      al_fx_add(n, int64_t{1})
    );
  }
}

/// Pushes every element of list `xs` (and an improper tail atom) onto the walk stack `rem`.
[[nodiscard]] AlVal xal_xif_push_elems(auto xs, auto rem) {
  if (al_is_null(xs)) {
    return rem;
  } else if (!al_is_pair(xs)) {
    return al_cons(xs, rem);
  } else {
    return xal_xif_push_elems(al_tail(xs), al_cons(al_head(xs), rem));
  }
}

/// Type positions of a stub: each typed parameter's annotation (never a binder name, so a parameter called `record`
/// is not read as a type), pushed in front of `acc` (the return spec and capability tail).
[[nodiscard]] AlVal xal_xif_stub_param_types(auto ps, auto acc) {
  if (!al_is_pair(ps)) {
    return acc;
  } else if (al_is_pair(al_head(ps)) && al_is_pair(al_tail(al_head(ps)))) {
    return xal_xif_stub_param_types(al_tail(ps), al_cons(al_tail(al_head(ps)), acc));
  } else {
    return xal_xif_stub_param_types(al_tail(ps), acc);
  }
}

/// True for the `record` / `!record` type heads.
[[nodiscard]] bool xal_xif_rec_head_p(auto h) {
  return (al_is_sym(h) &&
    (!al_is_null(h)) &&
    (al_equal(al_string_downcase(al_str(h)), "record") ||
      al_equal(al_string_downcase(al_str(h)), "!record")));
}

/// True for a keyword record key symbol (`:k`, at least one byte after the colon).
[[nodiscard]] bool xal_xif_rec_kw_p(auto k) {
  return (al_is_sym(k) &&
    (!al_is_null(k)) &&
    (al_len(al_str(k)) >= int64_t{2}) &&
    (al_at_c<0>(al_str(k)) == int64_t{58}));
}

/// True when string `s` is in list `xs`.
[[nodiscard]] bool xal_xif_rec_seen_p(std::string s, auto xs) {
  if (al_is_null(xs)) {
    return false;
  } else if (al_equal(al_head(xs), s)) {
    return true;
  } else {
    return xal_xif_rec_seen_p(s, al_tail(xs));
  }
}

/// Validates the items of one record form: fields, then an optional `&open [row]` tail, with no duplicate key.
[[nodiscard]] bool xal_xif_rec_items_ok_p(auto items, auto seen) {
  if (al_is_null(items)) {
    return true;
  } else if (!al_is_pair(items)) {
    return false;
  } else if (al_is_sym(al_head(items)) &&
    (!al_is_null(al_head(items))) &&
    al_equal(al_string_downcase(al_str(al_head(items))), "&open")) {
    return (al_is_null(al_tail(items)) ||
      (al_is_pair(al_tail(items)) &&
        al_is_null(al_tail(al_tail(items))) &&
        al_is_sym(al_head(al_tail(items))) &&
        (!al_is_null(al_head(al_tail(items)))) &&
        (!(al_eq(al_head(al_tail(items)), true))) &&
        (!(al_at_c<0>(al_str(al_head(al_tail(items)))) == int64_t{33})) &&
        (!xal_xif_rec_kw_p(al_head(al_tail(items))))));
  } else {
    const auto it = al_head(items);
    return (al_is_pair(it) &&
      xal_xif_proper_list_p(it) &&
      xal_xif_rec_kw_p(al_head(it)) &&
      ((xal_list_len(it) == int64_t{2}) ||
        ((xal_list_len(it) == int64_t{3}) &&
          al_is_sym(al_nth(int64_t{1}, it)) &&
          (!(al_is_null(al_nth(int64_t{1}, it)))) &&
          al_equal(al_string_downcase(al_str(al_nth(int64_t{1}, it))), ":opt"))) &&
      (!(xal_xif_rec_seen_p(al_str(al_head(it)), seen))) &&
      xal_xif_rec_items_ok_p(al_tail(items), al_cons(al_str(al_head(it)), seen)));
  }
}

/// Pushes the field types of a (validated) record form's items onto the walk stack, so nested records are checked.
[[nodiscard]] AlVal xal_xif_rec_push_types(auto items, auto rem) {
  if (!al_is_pair(items)) {
    return rem;
  } else if (al_is_pair(al_head(items)) && al_is_pair(al_tail(al_head(items)))) {
    return xal_xif_rec_push_types(
      al_tail(items),
      al_cons(al_if(al_is_pair(al_tail(al_tail(al_head(items)))), [&]() { return al_nth(int64_t{2}, al_head(items)); }, [&]() { return al_nth(int64_t{1}, al_head(items)); }), rem)
    );
  } else {
    return xal_xif_rec_push_types(al_tail(items), rem);
  }
}

/// Validate that an unescaped XIF1 'S' stub parses as one plain or generic/effect-poly def/defun matching the declared name with proper parameter list.
[[nodiscard]] bool xal_xif_valid_stub_p(std::string name, std::string stub) {
  return xal_xif_valid_stub_ar_p(name, int64_t{-1}, stub);
}

/// S line body "name arity stub": returns (vec name arity stub-text) or nil
[[nodiscard]] AlVal xal_xif_parse_sig(std::string body) {
  const auto n = al_len(body);
  const auto s1 = al_string_find(body, " ", int64_t{0});
  if (s1 <= int64_t{0}) {
    return nullptr;
  } else {
    const auto s2 = al_string_find(body, " ", al_fx_add(s1, int64_t{1}));
    if (s2 <= al_fx_add(s1, int64_t{1})) {
      return nullptr;
    } else if (!(al_truthy(xal_is_int_slice(body, al_fx_add(s1, int64_t{1}), s2)))) {
      return nullptr;
    } else {
      const auto nm = xal_unesc_slice(body, int64_t{0}, s1);
      const auto stub = xal_xif_unesc_line(body, al_fx_add(s2, int64_t{1}), n);
      if (al_is_null(nm) || al_is_null(stub)) {
        return nullptr;
      } else {
        const auto [ar, ok] = xal_parse_int_slice(body, al_fx_add(s1, int64_t{1}), s2);
        if (al_truthy(ok) && (ar >= int64_t{0}) && xal_xif_valid_stub_ar_p(nm, ar, stub)) {
          return std::vector<AlVal>{nm, ar, stub};
        } else {
          return nullptr;
        }
      }
    }
  }
}

/// Parses interface text -> (values (vec trigs metas sigs) err). metas: sexp texts, sigs: (vec name ar stub) in order.
[[nodiscard]] std::tuple<AlVal, AlVal> xal_xif_parse_loop(std::string text, int64_t pos, int64_t n, bool seen_t, XalStrlist trigs, XalStrlist metas, XalVeclist sigs) {
  if (pos >= n) {
    if (!al_truthy(xal_t18_iface_meta_ok_p(metas))) {
      return std::make_tuple(nullptr, "Malformed interface metadata line");
    } else if (!(al_truthy(xal_t21_iface_ok_p(metas, sigs)))) {
      return std::make_tuple(nullptr, "cross-unit interface of unit uses Wave-T21 records without the t21 marker");
    } else {
      return std::make_tuple(std::vector<AlVal>{trigs, al_reverse(metas), al_reverse(sigs)}, nullptr);
    }
  } else {
    const auto e = xal_xif_line_end(text, pos, n);
    const auto nxt = al_fx_add(e, int64_t{1});
    if (e == pos) {
      return xal_xif_parse_loop(text, nxt, n, seen_t, trigs, metas, sigs);
    } else {
      const auto c = al_at(text, pos);
      if ((al_fx_sub(e, pos) > int64_t{1}) &&
        (al_at(text, al_fx_add(pos, int64_t{1})) == int64_t{32})) {
        if (c == int64_t{84}) {
          if (seen_t) {
            return std::make_tuple(nullptr, "Duplicate interface trigger line");
          } else {
            const auto [ts, terr] = xal_xif_split_sp(
              text,
              al_fx_add(pos, int64_t{2}),
              e,
              al_fx_add(pos, int64_t{2}),
              nullptr
            );
            if (al_truthy(terr)) {
              return std::make_tuple(nullptr, terr);
            } else {
              return xal_xif_parse_loop(text, nxt, n, true, ts, metas, sigs);
            }
          }
        } else if (c == int64_t{77}) {
          const auto m = xal_xif_unesc_line(text, al_fx_add(pos, int64_t{2}), e);
          if (al_truthy(m) && xal_xif_valid_meta_p(m)) {
            return xal_xif_parse_loop(text, nxt, n, seen_t, trigs, al_cons(m, metas), sigs);
          } else {
            return std::make_tuple(nullptr, "Malformed interface metadata line");
          }
        } else if (c == int64_t{83}) {
          const auto sg = xal_xif_parse_sig(al_sub(text, al_fx_add(pos, int64_t{2}), e));
          if (al_truthy(sg)) {
            return xal_xif_parse_loop(text, nxt, n, seen_t, trigs, metas, al_cons(sg, sigs));
          } else {
            return std::make_tuple(nullptr, "Malformed interface signature line");
          }
        } else {
          return std::make_tuple(nullptr, "Unknown interface line");
        }
      } else if ((c == int64_t{84}) && (al_fx_sub(e, pos) == int64_t{1})) {
        if (seen_t) {
          return std::make_tuple(nullptr, "Duplicate interface trigger line");
        } else {
          return xal_xif_parse_loop(text, nxt, n, true, nullptr, metas, sigs);
        }
      } else {
        return std::make_tuple(nullptr, "Unknown interface line");
      }
    }
  }
}

/// Validate the 'XIF1\n' header and parse a cached module interface into triggers, metas, and typed signatures; the
/// W13-C shard (xa-xao-abi-entry-check) vets the interface's `abi-entry` records first.
[[nodiscard]] std::tuple<AlVal, AlVal> xal_xif_parse(std::string text) {
  if (!(al_string_eq_at(text, int64_t{0}, "XIF1\n"))) {
    return std::make_tuple(nullptr, "Invalid interface header");
  } else if (!al_truthy(xa_xao_abi_entry_check(text))) {
    return std::make_tuple(nullptr, "Invalid interface abi-entry record");
  } else {
    return xal_xif_parse_loop(text, int64_t{5}, al_len(text), false, nullptr, nullptr, nullptr);
  }
}

/// Compute the content-addressed cache filename ('xif_<hash>.xif') for a unit's interface file.
[[nodiscard]] std::string xal_xif_path(std::string cache_dir, std::string comp_key, std::string h16) {
  return xal_path_join(
    cache_dir,
    al_cat("xif_", xal_hash16_multi(al_list(comp_key, "xif5", h16)), ".xif")
  );
}

/// Check whether a byte is a true parse-lisp delimiter (whitespace 9/10/13/32 or syntax delimiters).
[[nodiscard]] bool xal_prescan_delim_p(int64_t c) {
  return ((c == int64_t{32}) ||
    (c == int64_t{10}) ||
    (c == int64_t{9}) ||
    (c == int64_t{13}) ||
    (c == int64_t{40}) ||
    (c == int64_t{41}) ||
    (c == int64_t{59}) ||
    (c == int64_t{34}) ||
    (c == int64_t{39}) ||
    (c == int64_t{44}) ||
    (c == int64_t{96}));
}

/// Scan end index of an unescaped Lisp atom token starting at i, stopping on true parse-lisp delimiters, escapes, or non-WS control bytes.
[[nodiscard]] int64_t xal_prescan_atom_end(std::string s, int64_t i, int64_t n) {
  if (i >= n) {
    return i;
  } else {
    const auto c = al_at(s, i);
    if (xal_prescan_delim_p(c) || (c < int64_t{32}) || (c == int64_t{124}) || (c == int64_t{92})) {
      return i;
    } else {
      return xal_prescan_atom_end(s, al_fx_add(i, int64_t{1}), n);
    }
  }
}

/// Test whether a top-level form head keyword requires XIF1 interface extraction.
[[nodiscard]] bool xal_iface_head_kw_p(std::string tok) {
  return (al_equal(tok, "defmacro") ||
    al_equal(tok, "module") ||
    al_equal(tok, "struct") ||
    al_equal(tok, "defstruct") ||
    al_equal(tok, "newtype") ||
    al_equal(tok, "data") ||
    al_equal(tok, "trait") ||
    al_equal(tok, "impl") ||
    al_equal(tok, "type") ||
    al_equal(tok, "extern-c") ||
    al_equal(tok, "export-c"));
}

/// Conservatively scan source text to test whether xa-xao-iface could emit any non-empty triggers, metas, or sigs.
[[nodiscard]] bool xal_unit_may_have_iface_loop(std::string s, int64_t i, int64_t n, int64_t depth, int64_t hst) {
  if (i >= n) {
    return (!(depth == int64_t{0}));
  } else {
    const auto c = al_at(s, i);
    if ((c == int64_t{32}) || (c == int64_t{10}) || (c == int64_t{9}) || (c == int64_t{13})) {
      return xal_unit_may_have_iface_loop(
        s,
        al_bytes_skip_ws(s, al_fx_add(i, int64_t{1})),
        n,
        depth,
        hst
      );
    } else if (c < int64_t{32}) {
      return true;
    } else if (c == int64_t{59}) {
      const auto nl = al_bytes_find_byte(s, al_fx_add(i, int64_t{1}), int64_t{10});
      return xal_unit_may_have_iface_loop(
        s,
        al_if((nl < int64_t{0}), [&]() { return n; }, [&]() { return al_fx_add(nl, int64_t{1}); }),
        n,
        depth,
        hst
      );
    } else if (c == int64_t{34}) {
      if ((hst >= int64_t{1}) && (hst <= int64_t{4})) {
        return true;
      } else {
        return xal_unit_may_have_iface_loop(
          s,
          xal_mac_skip_str(s, al_fx_add(i, int64_t{1}), n),
          n,
          depth,
          (((hst == int64_t{5}) || (hst == int64_t{6})) ? int64_t{0} : hst)
        );
      }
    } else if (c == int64_t{124}) {
      if ((hst >= int64_t{1}) && (hst <= int64_t{6})) {
        return true;
      } else {
        const auto res = xal_mac_scan_bar(s, al_fx_add(i, int64_t{1}), n, int64_t{0}, true);
        if (al_truthy(al_head(res))) {
          return true;
        } else {
          return xal_unit_may_have_iface_loop(s, al_tail(res), n, depth, int64_t{0});
        }
      }
    } else if (c == int64_t{92}) {
      if ((hst >= int64_t{1}) && (hst <= int64_t{6})) {
        return true;
      } else {
        return xal_unit_may_have_iface_loop(
          s,
          al_bytes_scan_atom(s, al_fx_add(i, int64_t{1})),
          n,
          depth,
          int64_t{0}
        );
      }
    } else if ((c == int64_t{39}) || (c == int64_t{96}) || (c == int64_t{44})) {
      if ((hst >= int64_t{1}) && (hst <= int64_t{4})) {
        return true;
      } else {
        return xal_unit_may_have_iface_loop(s, al_fx_add(i, int64_t{1}), n, depth, int64_t{0});
      }
    } else if ((c == int64_t{35}) &&
      (al_fx_add(i, int64_t{1}) < n) &&
      (al_at(s, al_fx_add(i, int64_t{1})) == int64_t{40})) {
      if ((hst >= int64_t{1}) && (hst <= int64_t{4})) {
        return true;
      } else {
        return xal_unit_may_have_iface_loop(s, al_fx_add(i, int64_t{1}), n, depth, int64_t{0});
      }
    } else if (c == int64_t{40}) {
      if (depth == int64_t{0}) {
        return xal_unit_may_have_iface_loop(s, al_fx_add(i, int64_t{1}), n, int64_t{1}, int64_t{1});
      } else if (hst == int64_t{1}) {
        return true;
      } else if (hst == int64_t{2}) {
        return true;
      } else if (hst == int64_t{3}) {
        return xal_unit_may_have_iface_loop(
          s,
          al_fx_add(i, int64_t{1}),
          n,
          al_fx_add(depth, int64_t{1}),
          int64_t{4}
        );
      } else if (hst == int64_t{4}) {
        return true;
      } else if (hst == int64_t{5}) {
        return xal_unit_may_have_iface_loop(
          s,
          al_fx_add(i, int64_t{1}),
          n,
          al_fx_add(depth, int64_t{1}),
          int64_t{6}
        );
      } else {
        return xal_unit_may_have_iface_loop(
          s,
          al_fx_add(i, int64_t{1}),
          n,
          al_fx_add(depth, int64_t{1}),
          int64_t{0}
        );
      }
    } else if (c == int64_t{41}) {
      if (depth <= int64_t{0}) {
        return true;
      } else if ((depth == int64_t{2}) && (hst == int64_t{4})) {
        return xal_unit_may_have_iface_loop(s, al_fx_add(i, int64_t{1}), n, int64_t{1}, int64_t{5});
      } else if (depth == int64_t{1}) {
        return xal_unit_may_have_iface_loop(s, al_fx_add(i, int64_t{1}), n, int64_t{0}, int64_t{0});
      } else {
        return xal_unit_may_have_iface_loop(
          s,
          al_fx_add(i, int64_t{1}),
          n,
          al_fx_sub(depth, int64_t{1}),
          int64_t{0}
        );
      }
    } else {
      const auto e = al_bytes_scan_atom(s, al_fx_add(i, int64_t{1}));
      if (((c == int64_t{100}) || (c == int64_t{68})) && al_truthy(xal_mac_match_at_p(s, i, n))) {
        return true;
      } else if ((al_fx_sub(e, i) == int64_t{6}) &&
        ((c == int64_t{118}) || (c == int64_t{86})) &&
        al_equal(al_string_downcase(al_sub(s, i, e)), "values")) {
        return true;
      } else if (hst == int64_t{1}) {
        const auto tok = al_string_downcase(al_sub(s, i, e));
        if (xal_iface_head_kw_p(tok)) {
          return true;
        } else if (al_equal(tok, "def") || al_equal(tok, "defun")) {
          return xal_unit_may_have_iface_loop(s, e, n, depth, int64_t{2});
        } else {
          return xal_unit_may_have_iface_loop(s, e, n, depth, int64_t{0});
        }
      } else if (hst == int64_t{2}) {
        return xal_unit_may_have_iface_loop(s, e, n, depth, int64_t{3});
      } else if (hst == int64_t{3}) {
        if (al_equal(al_string_downcase(al_sub(s, i, e)), "nil")) {
          return xal_unit_may_have_iface_loop(s, e, n, depth, int64_t{5});
        } else {
          return true;
        }
      } else if (hst == int64_t{4}) {
        if (c == int64_t{33}) {
          return true;
        } else {
          return xal_unit_may_have_iface_loop(s, e, n, depth, int64_t{4});
        }
      } else if (hst == int64_t{5}) {
        if (((al_fx_sub(e, i) == int64_t{2}) &&
            (c == int64_t{45}) &&
            (al_at(s, al_fx_add(i, int64_t{1})) == int64_t{62})) ||
          ((c == int64_t{33}) && (al_fx_sub(e, i) >= int64_t{2}))) {
          return true;
        } else {
          return xal_unit_may_have_iface_loop(s, e, n, depth, int64_t{0});
        }
      } else if (hst == int64_t{6}) {
        if ((c == int64_t{33}) && (al_fx_sub(e, i) >= int64_t{2})) {
          return true;
        } else {
          return xal_unit_may_have_iface_loop(s, e, n, depth, int64_t{0});
        }
      } else {
        return xal_unit_may_have_iface_loop(s, e, n, depth, int64_t{0});
      }
    }
  }
}

/// Conservative fast check deciding whether a unit's source may have a non-empty XIF1 interface.
[[nodiscard]] bool xal_unit_may_have_iface_p(auto src) {
  if (al_is_null(src)) {
    return true;
  } else {
    const auto n = al_len(src);
    return xal_unit_may_have_iface_loop(
      al_narrow<std::string>(src),
      xal_skip_shebang(src, n),
      n,
      int64_t{0},
      int64_t{0}
    );
  }
}

/// Append a length-prefixed token onto the XIF header fingerprint accumulator.
[[nodiscard]] AlVal xal_xif_push_tok(auto acc, auto tok) {
  return al_cons(tok, al_cons(al_bytes_u32(al_len(tok)), acc));
}

/// Advance the interface header state at a list opener.
// local
[[nodiscard]] std::tuple<AlVal, AlVal> xal_iface_hdr_open(std::string s, int64_t i, int64_t n, int64_t depth, int64_t bdepth, int64_t mode, bool may_if, std::vector<std::string> acc) {
  if (depth == bdepth) {
    return xal_iface_hdr_loop(
      s,
      al_fx_add(i, int64_t{1}),
      n,
      al_fx_add(depth, int64_t{1}),
      bdepth,
      int64_t{1},
      may_if,
      acc
    );
  } else if ((mode == int64_t{1}) ||
    (mode == int64_t{3}) ||
    (mode == int64_t{12}) ||
    (mode == int64_t{13})) {
    return std::make_tuple(nullptr, true);
  } else if (mode == int64_t{4}) {
    return xal_iface_hdr_loop(
      s,
      al_fx_add(i, int64_t{1}),
      n,
      al_fx_add(depth, int64_t{1}),
      bdepth,
      int64_t{12},
      true,
      xal_xif_push_tok(acc, "(")
    );
  } else if (mode == int64_t{2}) {
    return xal_iface_hdr_loop(
      s,
      al_fx_add(i, int64_t{1}),
      n,
      al_fx_add(depth, int64_t{1}),
      bdepth,
      int64_t{2},
      may_if,
      xal_xif_push_tok(acc, "(")
    );
  } else if (mode == int64_t{5}) {
    return xal_iface_hdr_loop(
      s,
      al_fx_add(i, int64_t{1}),
      n,
      al_fx_add(depth, int64_t{1}),
      bdepth,
      int64_t{6},
      may_if,
      xal_xif_push_tok(acc, "(")
    );
  } else if (mode == int64_t{6}) {
    return xal_iface_hdr_loop(
      s,
      al_fx_add(i, int64_t{1}),
      n,
      al_fx_add(depth, int64_t{1}),
      bdepth,
      int64_t{6},
      true,
      xal_xif_push_tok(acc, "(")
    );
  } else if ((mode == int64_t{7}) || (mode == int64_t{10})) {
    return xal_iface_hdr_loop(
      s,
      al_fx_add(i, int64_t{1}),
      n,
      al_fx_add(depth, int64_t{1}),
      bdepth,
      int64_t{11},
      may_if,
      acc
    );
  } else if ((mode == int64_t{8}) || (mode == int64_t{9})) {
    return xal_iface_hdr_loop(
      s,
      al_fx_add(i, int64_t{1}),
      n,
      al_fx_add(depth, int64_t{1}),
      bdepth,
      int64_t{9},
      true,
      xal_xif_push_tok(acc, "(")
    );
  } else {
    return xal_iface_hdr_loop(
      s,
      al_fx_add(i, int64_t{1}),
      n,
      al_fx_add(depth, int64_t{1}),
      bdepth,
      int64_t{0},
      may_if,
      acc
    );
  }
}

/// Close a list and finalize completed module, type or capability header tokens.
// local
[[nodiscard]] std::tuple<AlVal, AlVal> xal_iface_hdr_close(std::string s, int64_t i, int64_t n, int64_t depth, int64_t bdepth, int64_t mode, bool may_if, std::vector<std::string> acc) {
  if (depth <= int64_t{0}) {
    return std::make_tuple(nullptr, true);
  } else if ((depth == int64_t{1}) && (bdepth == int64_t{1})) {
    return xal_iface_hdr_loop(
      s,
      al_fx_add(i, int64_t{1}),
      n,
      int64_t{0},
      int64_t{0},
      int64_t{0},
      may_if,
      xal_xif_push_tok(acc, ")mod")
    );
  } else if ((mode == int64_t{1}) ||
    (mode == int64_t{3}) ||
    (mode == int64_t{4}) ||
    (mode == int64_t{5}) ||
    (mode == int64_t{8})) {
    return std::make_tuple(nullptr, true);
  } else if (mode == int64_t{12}) {
    const auto nd = al_fx_sub(depth, int64_t{1});
    if (nd == al_fx_add(bdepth, int64_t{1})) {
      return xal_iface_hdr_loop(
        s,
        al_fx_add(i, int64_t{1}),
        n,
        nd,
        bdepth,
        int64_t{5},
        true,
        xal_xif_push_tok(acc, ")")
      );
    } else {
      return std::make_tuple(nullptr, true);
    }
  } else if (mode == int64_t{13}) {
    const auto nd = al_fx_sub(depth, int64_t{1});
    if (nd == al_fx_add(bdepth, int64_t{1})) {
      return xal_iface_hdr_loop(
        s,
        al_fx_add(i, int64_t{1}),
        n,
        nd,
        bdepth,
        int64_t{0},
        true,
        xal_xif_push_tok(acc, ")!cap")
      );
    } else {
      return std::make_tuple(nullptr, true);
    }
  } else if (mode == int64_t{2}) {
    const auto nd = al_fx_sub(depth, int64_t{1});
    return xal_iface_hdr_loop(
      s,
      al_fx_add(i, int64_t{1}),
      n,
      nd,
      bdepth,
      ((nd == bdepth) ? int64_t{0} : int64_t{2}),
      may_if,
      xal_xif_push_tok(acc, ")")
    );
  } else if (mode == int64_t{6}) {
    const auto nd = al_fx_sub(depth, int64_t{1});
    if (nd == al_fx_add(bdepth, int64_t{1})) {
      return xal_iface_hdr_loop(
        s,
        al_fx_add(i, int64_t{1}),
        n,
        nd,
        bdepth,
        int64_t{7},
        may_if,
        xal_xif_push_tok(acc, ")")
      );
    } else {
      return xal_iface_hdr_loop(
        s,
        al_fx_add(i, int64_t{1}),
        n,
        nd,
        bdepth,
        int64_t{6},
        may_if,
        xal_xif_push_tok(acc, ")")
      );
    }
  } else if (mode == int64_t{9}) {
    const auto nd = al_fx_sub(depth, int64_t{1});
    if (nd == al_fx_add(bdepth, int64_t{1})) {
      return xal_iface_hdr_loop(
        s,
        al_fx_add(i, int64_t{1}),
        n,
        nd,
        bdepth,
        int64_t{10},
        may_if,
        xal_xif_push_tok(acc, ")")
      );
    } else {
      return xal_iface_hdr_loop(
        s,
        al_fx_add(i, int64_t{1}),
        n,
        nd,
        bdepth,
        int64_t{9},
        may_if,
        xal_xif_push_tok(acc, ")")
      );
    }
  } else {
    return xal_iface_hdr_loop(
      s,
      al_fx_add(i, int64_t{1}),
      n,
      al_fx_sub(depth, int64_t{1}),
      bdepth,
      int64_t{0},
      may_if,
      acc
    );
  }
}

/// Record interface-relevant atoms, or give up the fast key when a token needs the full reader.
// local
[[nodiscard]] std::tuple<AlVal, AlVal> xal_iface_hdr_atom(std::string s, int64_t i, int64_t n, int64_t depth, int64_t bdepth, int64_t mode, bool may_if, std::vector<std::string> acc, int64_t c) {
  const auto e = xal_prescan_atom_end(s, i, n);
  if ((e < n) &&
    ((al_at(s, e) == int64_t{124}) ||
      (al_at(s, e) == int64_t{92}) ||
      ((al_at(s, e) < int64_t{32}) &&
        (!((al_at(s, e) == int64_t{9}) ||
          (al_at(s, e) == int64_t{10}) ||
          (al_at(s, e) == int64_t{13})))))) {
    return std::make_tuple(nullptr, true);
  } else if (((c == int64_t{100}) || (c == int64_t{68})) && al_truthy(xal_mac_match_at_p(s, i, n))) {
    return std::make_tuple(nullptr, true);
  } else if ((al_fx_sub(e, i) == int64_t{6}) &&
    ((c == int64_t{118}) || (c == int64_t{86})) &&
    al_equal(al_string_downcase(al_sub(s, i, e)), "values")) {
    return std::make_tuple(nullptr, true);
  } else if (depth == bdepth) {
    return xal_iface_hdr_loop(s, e, n, depth, bdepth, int64_t{0}, may_if, acc);
  } else if (mode == int64_t{1}) {
    const auto tok = al_string_downcase(al_sub(s, i, e));
    if (al_equal(tok, "defmacro")) {
      return std::make_tuple(nullptr, true);
    } else if (al_equal(tok, "struct") ||
      al_equal(tok, "defstruct") ||
      al_equal(tok, "newtype") ||
      al_equal(tok, "data") ||
      al_equal(tok, "type") ||
      al_equal(tok, "export") ||
      al_equal(tok, "import") ||
      al_equal(tok, "extern-c") ||
      al_equal(tok, "export-c") ||
      al_equal(tok, "trait") ||
      al_equal(tok, "impl")) {
      return xal_iface_hdr_loop(
        s,
        e,
        n,
        depth,
        bdepth,
        int64_t{2},
        true,
        xal_xif_push_tok(xal_xif_push_tok(acc, "("), tok)
      );
    } else if (al_equal(tok, "module")) {
      if (bdepth > int64_t{0}) {
        return std::make_tuple(nullptr, true);
      } else {
        return xal_iface_hdr_loop(
          s,
          e,
          n,
          depth,
          bdepth,
          int64_t{3},
          true,
          xal_xif_push_tok(xal_xif_push_tok(acc, "("), tok)
        );
      }
    } else if (al_equal(tok, "def") || al_equal(tok, "defun")) {
      return xal_iface_hdr_loop(
        s,
        e,
        n,
        depth,
        bdepth,
        int64_t{4},
        may_if,
        xal_xif_push_tok(xal_xif_push_tok(acc, "("), "def")
      );
    } else {
      return xal_iface_hdr_loop(s, e, n, depth, bdepth, int64_t{0}, may_if, acc);
    }
  } else if (mode == int64_t{2}) {
    return xal_iface_hdr_loop(
      s,
      e,
      n,
      depth,
      bdepth,
      int64_t{2},
      may_if,
      xal_xif_push_tok(acc, al_string_downcase(al_sub(s, i, e)))
    );
  } else if (mode == int64_t{3}) {
    return xal_iface_hdr_loop(
      s,
      e,
      n,
      depth,
      int64_t{1},
      int64_t{0},
      true,
      xal_xif_push_tok(acc, al_string_downcase(al_sub(s, i, e)))
    );
  } else if (mode == int64_t{4}) {
    return xal_iface_hdr_loop(
      s,
      e,
      n,
      depth,
      bdepth,
      int64_t{5},
      may_if,
      xal_xif_push_tok(acc, al_string_downcase(al_sub(s, i, e)))
    );
  } else if (mode == int64_t{5}) {
    const auto tok = al_string_downcase(al_sub(s, i, e));
    if (al_equal(tok, "nil")) {
      return xal_iface_hdr_loop(
        s,
        e,
        n,
        depth,
        bdepth,
        int64_t{7},
        may_if,
        xal_xif_push_tok(acc, "nil")
      );
    } else {
      return std::make_tuple(nullptr, true);
    }
  } else if (mode == int64_t{6}) {
    const auto ptok = al_string_downcase(al_sub(s, i, e));
    return xal_iface_hdr_loop(
      s,
      e,
      n,
      depth,
      bdepth,
      int64_t{6},
      al_or(may_if, [&]() -> AlVal { return ((c == int64_t{33}) || al_equal(ptok, "&rest")); }),
      xal_xif_push_tok(acc, ptok)
    );
  } else if (mode == int64_t{7}) {
    if ((al_fx_sub(e, i) == int64_t{2}) &&
      (c == int64_t{45}) &&
      (al_at(s, al_fx_add(i, int64_t{1})) == int64_t{62})) {
      return xal_iface_hdr_loop(
        s,
        e,
        n,
        depth,
        bdepth,
        int64_t{8},
        true,
        xal_xif_push_tok(acc, "->")
      );
    } else if ((c == int64_t{33}) && (al_fx_sub(e, i) >= int64_t{2})) {
      return xal_iface_hdr_loop(
        s,
        e,
        n,
        depth,
        bdepth,
        int64_t{0},
        true,
        xal_xif_push_tok(acc, al_cat("!cap:", al_string_downcase(al_sub(s, i, e))))
      );
    } else {
      return xal_iface_hdr_loop(s, e, n, depth, bdepth, int64_t{0}, may_if, acc);
    }
  } else if (mode == int64_t{8}) {
    return xal_iface_hdr_loop(
      s,
      e,
      n,
      depth,
      bdepth,
      int64_t{10},
      true,
      xal_xif_push_tok(acc, al_string_downcase(al_sub(s, i, e)))
    );
  } else if (mode == int64_t{9}) {
    return xal_iface_hdr_loop(
      s,
      e,
      n,
      depth,
      bdepth,
      int64_t{9},
      true,
      xal_xif_push_tok(acc, al_string_downcase(al_sub(s, i, e)))
    );
  } else if (mode == int64_t{10}) {
    if ((c == int64_t{33}) && (al_fx_sub(e, i) >= int64_t{2})) {
      return xal_iface_hdr_loop(
        s,
        e,
        n,
        depth,
        bdepth,
        int64_t{0},
        true,
        xal_xif_push_tok(acc, al_cat("!cap:", al_string_downcase(al_sub(s, i, e))))
      );
    } else {
      return xal_iface_hdr_loop(s, e, n, depth, bdepth, int64_t{0}, may_if, acc);
    }
  } else if (mode == int64_t{11}) {
    if ((c == int64_t{33}) && (al_fx_sub(e, i) >= int64_t{2})) {
      return xal_iface_hdr_loop(
        s,
        e,
        n,
        depth,
        bdepth,
        int64_t{13},
        true,
        xal_xif_push_tok(xal_xif_push_tok(acc, "(!cap"), al_string_downcase(al_sub(s, i, e)))
      );
    } else {
      return xal_iface_hdr_loop(s, e, n, depth, bdepth, int64_t{0}, may_if, acc);
    }
  } else if (mode == int64_t{12}) {
    return xal_iface_hdr_loop(
      s,
      e,
      n,
      depth,
      bdepth,
      int64_t{12},
      true,
      xal_xif_push_tok(acc, al_string_downcase(al_sub(s, i, e)))
    );
  } else if (mode == int64_t{13}) {
    return xal_iface_hdr_loop(
      s,
      e,
      n,
      depth,
      bdepth,
      int64_t{13},
      true,
      xal_xif_push_tok(acc, al_string_downcase(al_sub(s, i, e)))
    );
  } else {
    return xal_iface_hdr_loop(s, e, n, depth, bdepth, int64_t{0}, may_if, acc);
  }
}

/// Single-pass conservative scanner hashing only XIF-relevant forms (struct/defstruct/data/type/module/export/import + def/defun headers & caps),
/// skipping function bodies and comments while failing closed to full-h16 on defmacro, |...|, escapes, control bytes, or unusual syntax.
/// A bare `&rest` parameter marker counts as interface, even with no typed parameter and no return type: the
/// marker is what tells a dependent unit to pack its call sites, so a unit that gains or loses one must
/// produce a different header key instead of being written off as interface-free.
/// Modes: 0=skip body, 1=form head at bdepth+1, 2=record full decl form, 3=module name, 4=def header start, 5=def params start,
/// 6=def params body, 7=after def params (expect -> or !cap or skip), 8=return-type start, 9=return-type list body,
/// 10=after return-type (expect !cap or skip), 11=tentative cap list start, 12=generic def header body, 13=cap list body.
[[nodiscard]] std::tuple<AlVal, AlVal> xal_iface_hdr_loop(auto s, auto i, auto n, auto depth, auto bdepth, auto mode, auto may_if, auto acc) {
  if (i >= n) {
    if ((depth == int64_t{0}) && (bdepth == int64_t{0})) {
      return std::make_tuple(al_if(al_truthy(may_if), [&]() { return xal_hash16(al_bytes_concat(al_reverse(acc))); }, [&]() { return ""; }), may_if);
    } else {
      return std::make_tuple(nullptr, true);
    }
  } else {
    const auto c = al_at(s, i);
    if ((c == int64_t{32}) || (c == int64_t{10}) || (c == int64_t{9}) || (c == int64_t{13})) {
      return xal_iface_hdr_loop(
        s,
        al_bytes_skip_ws(s, al_fx_add(i, int64_t{1})),
        n,
        depth,
        bdepth,
        mode,
        may_if,
        acc
      );
    } else if (c < int64_t{32}) {
      return std::make_tuple(nullptr, true);
    } else if (c == int64_t{59}) {
      const auto nl = al_bytes_find_byte(s, al_fx_add(i, int64_t{1}), int64_t{10});
      return xal_iface_hdr_loop(
        s,
        al_if((nl < int64_t{0}), [&]() { return n; }, [&]() { return al_fx_add(nl, int64_t{1}); }),
        n,
        depth,
        bdepth,
        mode,
        may_if,
        acc
      );
    } else if ((c == int64_t{124}) || (c == int64_t{92})) {
      return std::make_tuple(nullptr, true);
    } else if (c == int64_t{34}) {
      const auto ni = xal_mac_skip_str(s, al_fx_add(i, int64_t{1}), n);
      if (depth == bdepth) {
        return std::make_tuple(nullptr, true);
      } else if ((mode == int64_t{1}) ||
        (mode == int64_t{3}) ||
        (mode == int64_t{4}) ||
        (mode == int64_t{5}) ||
        (mode == int64_t{12}) ||
        (mode == int64_t{13})) {
        return std::make_tuple(nullptr, true);
      } else if ((mode == int64_t{2}) || (mode == int64_t{6}) || (mode == int64_t{9})) {
        return xal_iface_hdr_loop(
          s,
          ni,
          n,
          depth,
          bdepth,
          mode,
          may_if,
          xal_xif_push_tok(acc, al_sub(s, i, ni))
        );
      } else if (mode == int64_t{8}) {
        return xal_iface_hdr_loop(
          s,
          ni,
          n,
          depth,
          bdepth,
          int64_t{10},
          true,
          xal_xif_push_tok(acc, al_sub(s, i, ni))
        );
      } else {
        return xal_iface_hdr_loop(s, ni, n, depth, bdepth, int64_t{0}, may_if, acc);
      }
    } else if ((c == int64_t{39}) || (c == int64_t{96}) || (c == int64_t{44})) {
      if (depth == bdepth) {
        return std::make_tuple(nullptr, true);
      } else if ((mode == int64_t{1}) ||
        (mode == int64_t{3}) ||
        (mode == int64_t{4}) ||
        (mode == int64_t{5}) ||
        (mode == int64_t{8}) ||
        (mode == int64_t{12}) ||
        (mode == int64_t{13})) {
        return std::make_tuple(nullptr, true);
      } else if ((mode == int64_t{2}) || (mode == int64_t{6}) || (mode == int64_t{9})) {
        const auto ni = [&]() -> AlVal {
          if ((c == int64_t{44}) &&
            (al_fx_add(i, int64_t{1}) < n) &&
            (al_at(s, al_fx_add(i, int64_t{1})) == int64_t{64})) {
            return al_fx_add(i, int64_t{2});
          } else {
            return al_fx_add(i, int64_t{1});
          }
        }();
        return xal_iface_hdr_loop(
          s,
          ni,
          n,
          depth,
          bdepth,
          mode,
          may_if,
          xal_xif_push_tok(acc, al_sub(s, i, ni))
        );
      } else {
        return xal_iface_hdr_loop(
          s,
          al_fx_add(i, int64_t{1}),
          n,
          depth,
          bdepth,
          int64_t{0},
          may_if,
          acc
        );
      }
    } else if ((c == int64_t{35}) &&
      (al_fx_add(i, int64_t{1}) < n) &&
      (al_at(s, al_fx_add(i, int64_t{1})) == int64_t{40})) {
      if ((depth == bdepth) ||
        (mode == int64_t{1}) ||
        (mode == int64_t{2}) ||
        (mode == int64_t{3}) ||
        (mode == int64_t{4}) ||
        (mode == int64_t{5}) ||
        (mode == int64_t{6}) ||
        (mode == int64_t{8}) ||
        (mode == int64_t{9}) ||
        (mode == int64_t{12}) ||
        (mode == int64_t{13})) {
        return std::make_tuple(nullptr, true);
      } else {
        return xal_iface_hdr_loop(
          s,
          al_fx_add(i, int64_t{1}),
          n,
          depth,
          bdepth,
          int64_t{0},
          may_if,
          acc
        );
      }
    } else if (c == int64_t{40}) {
      return xal_iface_hdr_open(
        al_narrow<std::string>(s),
        al_narrow<int64_t>(i),
        al_narrow<int64_t>(n),
        al_narrow<int64_t>(depth),
        al_narrow<int64_t>(bdepth),
        al_narrow<int64_t>(mode),
        al_truthy(may_if),
        al_narrow<std::vector<std::string>>(acc)
      );
    } else if (c == int64_t{41}) {
      return xal_iface_hdr_close(
        al_narrow<std::string>(s),
        al_narrow<int64_t>(i),
        al_narrow<int64_t>(n),
        al_narrow<int64_t>(depth),
        al_narrow<int64_t>(bdepth),
        al_narrow<int64_t>(mode),
        al_truthy(may_if),
        al_narrow<std::vector<std::string>>(acc)
      );
    } else {
      return xal_iface_hdr_atom(
        al_narrow<std::string>(s),
        al_narrow<int64_t>(i),
        al_narrow<int64_t>(n),
        al_narrow<int64_t>(depth),
        al_narrow<int64_t>(bdepth),
        al_narrow<int64_t>(mode),
        al_truthy(may_if),
        al_narrow<std::vector<std::string>>(acc),
        c
      );
    }
  }
}

/// Compute a conservative XIF1 header cache key (falling back to full-h16 on defmacro/escapes) plus may-have-iface flag.
[[nodiscard]] std::tuple<AlVal, AlVal> xal_iface_header_key(auto src, auto full_h16) {
  if (al_is_null(src)) {
    return std::make_tuple(full_h16, true);
  } else {
    const auto n = al_len(src);
    const auto [hdr_h16, may_if] = xal_iface_hdr_loop(
      src,
      xal_skip_shebang(src, n),
      n,
      int64_t{0},
      int64_t{0},
      int64_t{0},
      nullptr,
      nullptr
    );
    if (!al_truthy(may_if)) {
      return std::make_tuple("", nullptr);
    } else if (al_is_null(hdr_h16)) {
      return std::make_tuple(full_h16, true);
    } else {
      return std::make_tuple(hdr_h16, true);
    }
  }
}

/// Probe HMAC-authenticated .xif interface files (using header-key to skip body-only edits and keeping hit bytes) and enqueue 'iface' jobs for misses.
// effects: (!fs-ro !try)
[[nodiscard]] std::tuple<AlVal, AlVal> xal_xif_collect_loop_with(auto orig_paths, auto paths, auto hashes, auto sizes, auto idx, auto comp_key, auto cache_dir, auto compiler_bin, auto secret, auto src_map, auto jobs_rev, auto out_rev) {
  if (al_is_null(paths)) {
    return std::make_tuple(al_reverse(jobs_rev), al_reverse(out_rev));
  } else {
    const auto p = al_head(paths);
    const auto h16 = al_head(hashes);
    const auto cached_src = al_if(al_truthy(src_map), [&]() { return al_get(src_map, idx); }, [&]() { return nullptr; });
    const auto src = al_or(cached_src, [&]() -> AlVal { return xal_read_matching_source(p, h16); });
    const auto [xif_key, may_if] = xal_iface_header_key(src, h16);
    if ((!al_is_null(src)) && (!al_truthy(may_if))) {
      return xal_xif_collect_loop_with(
        al_tail(orig_paths),
        al_tail(paths),
        al_tail(hashes),
        al_tail(sizes),
        al_fx_add(idx, int64_t{1}),
        comp_key,
        cache_dir,
        compiler_bin,
        secret,
        src_map,
        jobs_rev,
        al_cons(nullptr, out_rev)
      );
    } else {
      const auto xp = xal_xif_path(
        al_narrow<std::string>(cache_dir),
        al_narrow<std::string>(comp_key),
        xif_key
      );
      const auto txt = xal_read_authentic(secret, xp);
      if (al_truthy(txt)) {
        return xal_xif_collect_loop_with(
          al_tail(orig_paths),
          al_tail(paths),
          al_tail(hashes),
          al_tail(sizes),
          al_fx_add(idx, int64_t{1}),
          comp_key,
          cache_dir,
          compiler_bin,
          secret,
          src_map,
          jobs_rev,
          al_cons(al_cons(al_sym("hit"), txt), out_rev)
        );
      } else {
        const auto job = std::vector<AlVal>{
          al_sym("iface"),
          compiler_bin,
          p,
          nullptr,
          std::vector<AlVal>{cache_dir, idx, h16, al_head(orig_paths)},
          xp,
          al_head(sizes),
          secret,
        };
        return xal_xif_collect_loop_with(
          al_tail(orig_paths),
          al_tail(paths),
          al_tail(hashes),
          al_tail(sizes),
          al_fx_add(idx, int64_t{1}),
          comp_key,
          cache_dir,
          compiler_bin,
          secret,
          src_map,
          al_cons(job, jobs_rev),
          al_cons(al_cons(al_sym("miss"), xp), out_rev)
        );
      }
    }
  }
}

/// Authenticate and parse every unit's .xif interface file (reusing already-authenticated hit bytes) into an index->interface map.
// effects: (!fs-ro !try)
[[nodiscard]] std::tuple<AlVal, AlVal> xal_xif_load_all(auto xps, auto secret, auto idx, auto acc) {
  if (al_is_null(xps)) {
    return std::make_tuple(acc, nullptr);
  } else {
    const auto xp = al_head(xps);
    if (al_is_null(xp)) {
      return xal_xif_load_all(
        al_tail(xps),
        secret,
        al_fx_add(idx, int64_t{1}),
        al_put(acc, idx, std::vector<AlVal>{nullptr, nullptr, nullptr})
      );
    } else if (al_is_pair(xp) && al_eq(al_head(xp), al_sym("hit"))) {
      const auto [rec, perr] = xal_xif_parse(al_tail(xp));
      if (al_truthy(perr)) {
        return std::make_tuple(nullptr, al_cat(perr, ": cached interface"));
      } else {
        return xal_xif_load_all(
          al_tail(xps),
          secret,
          al_fx_add(idx, int64_t{1}),
          al_put(acc, idx, rec)
        );
      }
    } else {
      const auto path = al_if(al_is_pair(xp), [&]() { return al_tail(xp); }, [&]() { return xp; });
      const auto txt = xal_read_authentic(secret, path);
      if (al_is_null(txt)) {
        return std::make_tuple(nullptr, al_cat("Cannot read module interface: ", path));
      } else {
        const auto [rec, perr] = xal_xif_parse(txt);
        if (al_truthy(perr)) {
          return std::make_tuple(nullptr, al_cat(perr, ": ", path));
        } else {
          return xal_xif_load_all(
            al_tail(xps),
            secret,
            al_fx_add(idx, int64_t{1}),
            al_put(acc, idx, rec)
          );
        }
      }
    }
  }
}

/// Test whether `s` occurs in a list of strings (used to skip a generic struct/data's own type parameters).
[[nodiscard]] bool xal_xif_str_in_list(std::string s, auto xs) {
  if (!al_is_pair(xs)) {
    return false;
  } else if (al_is_str(al_head(xs)) && al_equal(s, al_head(xs))) {
    return true;
  } else {
    return xal_xif_str_in_list(s, al_tail(xs));
  }
}

/// Test whether trigger owner list `idxs` includes any sibling unit index other than `self`.
[[nodiscard]] bool xal_xif_has_sib_idx(XalIntlist idxs, int64_t self) {
  if (al_is_null(idxs)) {
    return false;
  } else if (!(al_head(idxs) == self)) {
    return true;
  } else {
    return xal_xif_has_sib_idx(al_tail(idxs), self);
  }
}

/// Test whether any non-type-parameter symbol in `syms` triggers a sibling unit's metas in `tmap`.
[[nodiscard]] bool xal_xif_syms_hit_sib(XalStrlist syms, auto tparams, int64_t self, std::unordered_map<std::string, XalIntlist> tmap) {
  if (al_is_null(syms)) {
    return false;
  } else {
    const auto tok = al_head(syms);
    if ((!(xal_xif_str_in_list(tok, tparams))) &&
      xal_xif_has_sib_idx(xal_xif_trig_idxs(tok, tmap), self)) {
      return true;
    } else {
      return xal_xif_syms_hit_sib(al_tail(syms), tparams, self, tmap);
    }
  }
}

/// Find the byte index of the last `/` in `s` (or -1 when absent) to derive generated constructor names.
[[nodiscard]] int64_t xal_xif_last_slash(std::string s, int64_t i, int64_t n, int64_t last) {
  if (i >= n) {
    return last;
  } else {
    return xal_xif_last_slash(
      s,
      al_fx_add(i, int64_t{1}),
      n,
      ((al_at(s, i) == int64_t{47}) ? i : last)
    );
  }
}

/// Derive the generated constructor name (`make-<s>` or `<mod>/make-<s>`) for struct name `nstr`.
[[nodiscard]] std::string xal_xif_struct_ctor_name(std::string nstr) {
  const auto sl = xal_xif_last_slash(nstr, int64_t{0}, al_len(nstr), int64_t{-1});
  if (sl < int64_t{0}) {
    return al_cat("make-", nstr);
  } else {
    return al_cat(al_sub(nstr, int64_t{0}, al_fx_add(sl, int64_t{1})), "make-", al_sub(nstr, al_fx_add(sl, int64_t{1}), al_len(nstr)));
  }
}

/// Find the 2-arity constructor stub text for `ctor` in a unit's parsed XIF1 `S` records, or nil.
[[nodiscard]] AlVal xal_xif_find_ctor2_stub(XalVeclist sigs, std::string ctor) {
  if (al_is_null(sigs)) {
    return nullptr;
  } else {
    const auto sg = al_head(sigs);
    if (al_equal(al_at_c<0>(sg), ctor) && (al_at_c<1>(sg) == int64_t{2})) {
      return al_at_c<2>(sg);
    } else {
      return xal_xif_find_ctor2_stub(al_tail(sigs), ctor);
    }
  }
}

/// Detect a 1-field struct `(struct S (x T))` that phase 1 misparsed as 2 untyped fields because `T` is a sibling type:
/// its generated 2-arg constructor stub `(def make-s (x t) ...)` carries the candidate type name `t` as its 2nd param.
[[nodiscard]] bool xal_xif_one_field_hit_sib(std::string nstr, XalVeclist sigs, auto tparams, int64_t self, std::unordered_map<std::string, XalIntlist> tmap) {
  const auto stub = xal_xif_find_ctor2_stub(sigs, xal_xif_struct_ctor_name(nstr));
  if (al_is_null(stub)) {
    return false;
  } else {
    const auto r = al_try_parse_lisp(stub);
    if (!(al_eq(al_at_c<0>(r), al_sym("ok")))) {
      return false;
    } else {
      const auto fs = al_at_c<1>(r);
      const auto f = al_if(al_is_pair(fs), [&]() { return al_head(fs); }, [&]() { return nullptr; });
      const auto ps = al_if((al_is_pair(f) && al_is_pair(al_tail(f)) && al_is_pair(al_tail(al_tail(f)))), [&]() { return al_nth(int64_t{2}, f); }, [&]() { return nullptr; });
      const auto p2 = al_if((al_is_pair(ps) && al_is_pair(al_tail(ps))), [&]() { return al_head(al_tail(ps)); }, [&]() { return nullptr; });
      if (al_is_sym(p2) && (!al_is_null(p2))) {
        const auto tok = al_string_downcase(al_str(p2));
        return ((!(xal_xif_str_in_list(tok, tparams))) &&
          xal_xif_has_sib_idx(xal_xif_trig_idxs(tok, tmap), self));
      } else {
        return false;
      }
    }
  }
}

/// Test whether one `__xa_struct_meta` or `__xa_data_meta` string references any sibling meta trigger in `tmap`.
[[nodiscard]] bool xal_xif_sd_meta_needs_p(std::string m, XalVeclist sigs, int64_t self, std::unordered_map<std::string, XalIntlist> tmap) {
  if (al_string_eq_at(m, int64_t{0}, "(__xa_struct_meta")) {
    const auto r = al_try_parse_lisp(m);
    if (!(al_eq(al_at_c<0>(r), al_sym("ok")))) {
      return true;
    } else {
      const auto fs = al_at_c<1>(r);
      const auto f = al_if(al_is_pair(fs), [&]() { return al_head(fs); }, [&]() { return nullptr; });
      const auto nstr = al_if((al_is_pair(f) && al_is_pair(al_tail(f)) && al_is_str(al_nth(int64_t{1}, f))), [&]() { return al_nth(int64_t{1}, f); }, [&]() { return ""; });
      const auto nf = al_if((al_is_pair(f) && al_is_pair(al_tail(al_tail(f))) && al_is_int(al_nth(int64_t{2}, f))), [&]() { return al_nth(int64_t{2}, f); }, [&]() { return int64_t{0}; });
      const auto ftypes = al_if((al_is_pair(f) && al_is_pair(al_tail(al_tail(al_tail(f))))), [&]() { return al_nth(int64_t{3}, f); }, [&]() { return nullptr; });
      const auto rawftypes = al_if((al_is_pair(f) && al_is_pair(al_tail(al_tail(al_tail(al_tail(al_tail(f))))))), [&]() { return al_nth(int64_t{5}, f); }, [&]() { return nullptr; });
      const auto tparams = al_if((al_is_pair(f) && al_is_pair(al_tail(al_tail(al_tail(al_tail(al_tail(al_tail(f)))))))), [&]() { return al_nth(int64_t{6}, f); }, [&]() { return nullptr; });
      if (xal_xif_syms_hit_sib(
        xal_xif_syms_loop(al_list(rawftypes), nullptr),
        tparams,
        self,
        tmap
      )) {
        return true;
      } else {
        return ((nf == int64_t{2}) &&
          al_equal(ftypes, sexp(int64_t{0}, int64_t{0})) &&
          al_equal(rawftypes, sexp(int64_t{0}, int64_t{0})) &&
          xal_xif_one_field_hit_sib(nstr, sigs, tparams, self, tmap));
      }
    }
  } else if (al_string_eq_at(m, int64_t{0}, "(__xa_data_meta")) {
    const auto r = al_try_parse_lisp(m);
    if (!(al_eq(al_at_c<0>(r), al_sym("ok")))) {
      return true;
    } else {
      const auto fs = al_at_c<1>(r);
      const auto f = al_if(al_is_pair(fs), [&]() { return al_head(fs); }, [&]() { return nullptr; });
      const auto tparams = al_if((al_is_pair(f) && al_is_pair(al_tail(al_tail(al_tail(al_tail(al_tail(f))))))), [&]() { return al_nth(int64_t{5}, f); }, [&]() { return nullptr; });
      const auto rawvars = al_if((al_is_pair(f) && al_is_pair(al_tail(al_tail(al_tail(al_tail(al_tail(al_tail(f)))))))), [&]() { return al_nth(int64_t{6}, f); }, [&]() { return nullptr; });
      return xal_xif_syms_hit_sib(xal_xif_syms_loop(al_list(rawvars), nullptr), tparams, self, tmap);
    }
  } else {
    return false;
  }
}

/// Scan a unit's phase-1 metas to decide whether any own struct/data meta depends on a sibling meta trigger.
[[nodiscard]] bool xal_xif_sd_needs_refine_loop(XalStrlist metas, XalVeclist sigs, int64_t self, std::unordered_map<std::string, XalIntlist> tmap) {
  if (al_is_null(metas)) {
    return false;
  } else if (xal_xif_sd_meta_needs_p(al_head(metas), sigs, self, tmap)) {
    return true;
  } else {
    return xal_xif_sd_needs_refine_loop(al_tail(metas), sigs, self, tmap);
  }
}

/// Gate interface phase 2: true only when unit `self` defines a struct/data whose field types mention a sibling trigger.
[[nodiscard]] bool xal_xif_sd_needs_refine_p(int64_t self, std::vector<AlVal> rec, std::vector<AlVal> ictx) {
  return xal_xif_sd_needs_refine_loop(al_at_c<1>(rec), al_at_c<2>(rec), self, al_at_c<1>(ictx));
}

/// Polynomial ADT name hash mod 100000 seeded with 7, mirroring the compiler's xa-data-str-hash over the name bytes.
[[nodiscard]] int64_t xal_dbase_hash(std::string s, int64_t i, int64_t n, int64_t acc) {
  if (i >= n) {
    return acc;
  } else {
    return xal_dbase_hash(
      s,
      al_fx_add(i, int64_t{1}),
      n,
      al_mod(al_fx_add(al_fx_mul(acc, int64_t{31}), al_at(s, i)), int64_t{100000})
    );
  }
}

/// First free 64-tag slot base at or after hash slot `h` (wrapping), mirroring xa-data-alloc-base-loop; -1 if exhausted.
[[nodiscard]] int64_t xal_dbase_alloc(int64_t h, int64_t cnt, XalIdxset taken) {
  if (cnt >= int64_t{100000}) {
    return int64_t{-1};
  } else {
    const auto base = al_fx_add(int64_t{1000}, al_fx_mul(h, int64_t{64}));
    if (al_has(taken, base)) {
      return xal_dbase_alloc(
        al_mod(al_fx_add(h, int64_t{1}), int64_t{100000}),
        al_fx_add(cnt, int64_t{1}),
        taken
      );
    } else {
      return base;
    }
  }
}

/// (name . base) of an XIF1 `__xa_data_meta` or private `__xa_data_base` metadata text, or nil for any other meta.
[[nodiscard]] AlVal xal_dbase_meta_nb(std::string m) {
  if (!(al_string_eq_at(m, int64_t{0}, "(__xa_data_meta") ||
    al_string_eq_at(m, int64_t{0}, "(__xa_data_base"))) {
    return nullptr;
  } else {
    const auto r = al_try_parse_lisp(m);
    if (!(al_eq(al_at_c<0>(r), al_sym("ok")))) {
      return nullptr;
    } else {
      const auto fs = al_at_c<1>(r);
      const auto f = al_if(al_is_pair(fs), [&]() { return al_head(fs); }, [&]() { return nullptr; });
      if (al_is_pair(f) &&
        al_is_pair(al_tail(f)) &&
        al_is_pair(al_tail(al_tail(f))) &&
        al_is_str(al_nth(int64_t{1}, f)) &&
        al_is_int(al_nth(int64_t{2}, f))) {
        return al_cons(al_nth(int64_t{1}, f), al_nth(int64_t{2}, f));
      } else {
        return nullptr;
      }
    }
  }
}

/// Allocate one unit's data metas (declaration order) against the bases already taken; returns
/// (vec taken pin-items-rev mismatch) where mismatch is true when any allocated base differs from the interface's.
[[nodiscard]] std::vector<AlVal> xal_dbase_unit(XalStrlist metas, XalIdxset taken, XalStrlist items, bool mismatch) {
  if (al_is_null(metas)) {
    return std::vector<AlVal>{taken, items, mismatch};
  } else {
    const auto nb = xal_dbase_meta_nb(al_head(metas));
    if (al_is_null(nb)) {
      return xal_dbase_unit(al_tail(metas), taken, items, mismatch);
    } else {
      const auto nm = al_string_downcase(al_head(nb));
      const auto cb = xal_dbase_alloc(
        xal_dbase_hash(nm, int64_t{0}, al_len(nm), int64_t{7}),
        int64_t{0},
        taken
      );
      return xal_dbase_unit(
        al_tail(metas),
        al_put(taken, cb, true),
        al_cons(al_cat("(xif-meta (__xa_data_base ", al_format_sexp(nm), " ", al_str(cb), "))"), items),
        (mismatch || (!(al_equal(cb, al_tail(nb)))))
      );
    }
  }
}

/// Replay the whole-program tag-base allocation over units 0..n-1 in manifest order; a unit whose isolated interface
/// bases differ gets pins for ALL its data types.
[[nodiscard]] XalIdxstrmap xal_dbase_pins_loop(int64_t i, int64_t n, XalIdxvecmap imap, XalIdxset taken, XalIdxstrmap pins) {
  if (i >= n) {
    return pins;
  } else {
    const auto rec = al_get(imap, i);
    const auto r = xal_dbase_unit(
      al_if(al_is_null(rec), [&]() { return nullptr; }, [&]() { return al_at_c<1>(rec); }),
      taken,
      nullptr,
      false
    );
    return xal_dbase_pins_loop(
      al_fx_add(i, int64_t{1}),
      n,
      imap,
      al_at_c<0>(r),
      al_if(al_truthy(al_at_c<2>(r)), [&]() { return al_put(pins, i, al_string_join(al_reverse(al_at_c<1>(r)), " ")); }, [&]() { return pins; })
    );
  }
}

/// Unit index -> space-joined `(xif-meta (__xa_data_base ...))` pin items for every unit whose phase-1 interface bases
/// are not the whole-program ones (empty map in the common no-collision case).
[[nodiscard]] XalIdxstrmap xal_dbase_pins(XalIdxvecmap imap, int64_t n) {
  return xal_dbase_pins_loop(int64_t{0}, n, imap, AlMap{}, AlMap{});
}

/// Splice pin items into a "(item ...)\n" interface item list (creating the list when it is empty).
[[nodiscard]] std::string xal_xif_items_with_pins(std::string txt, std::string pin) {
  if (al_len(pin) == int64_t{0}) {
    return txt;
  } else if (al_len(txt) == int64_t{0}) {
    return al_cat("(", pin, ")\n");
  } else {
    return al_cat(al_sub(txt, int64_t{0}, al_fx_sub(al_len(txt), int64_t{2})), " ", pin, ")\n");
  }
}

/// Interface context extended with the unit index -> pin items map (slot 5) for object compiles.
[[nodiscard]] std::vector<AlVal> xal_xif_with_pins(std::vector<AlVal> ictx, XalIdxstrmap pins) {
  return std::vector<AlVal>{
    al_at_c<0>(ictx),
    al_at_c<1>(ictx),
    al_at_c<2>(ictx),
    al_at_c<3>(ictx),
    al_at_c<4>(ictx),
    pins,
    al_vec_get_or(ictx, int64_t{6}, nullptr),
  };
}

/// Pin items of unit `idx` from an interface context ("" when the context carries none).
[[nodiscard]] std::string xal_xif_pin_for(std::vector<AlVal> ictx, int64_t idx) {
  const auto pm = al_vec_get_or(ictx, int64_t{5}, nullptr);
  if (al_is_null(pm)) {
    return "";
  } else {
    return al_narrow<std::string>(al_map_get_or(pm, idx, ""));
  }
}

/// Plan one interface re-derivation round. Mode 'pin re-derives every pinned unit from its pins alone (its isolated
/// phase-1 interface with whole-program ADT tag bases, never sibling metas); mode 'rest re-derives every unit whose
/// struct/data metas reference a sibling trigger or that imports sibling modules and publishes an interface, skipping
/// units whose effective item string is unchanged from `prev-items`. Returns (values jobs plan next-prev-items).
// effects: (!fs-ro !try)
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xal_xif_refine_plan(auto idx, auto mode, auto pins, auto imap, auto ictx, auto sums, auto orig_paths, auto paths, auto hashes, auto sizes, auto comp_key, auto cache_dir, auto compiler_bin, auto secret, auto src_map, auto prev_items, auto jobs, auto plan) {
  if (al_is_null(paths)) {
    return std::make_tuple(al_reverse(jobs), al_reverse(plan), prev_items);
  } else {
    const auto rec = al_get(imap, idx);
    const auto sum = al_head(sums);
    const auto pin = al_map_get_or(pins, idx, "");
    const auto has_iface = al_and(
      rec,
      [&]() -> AlVal {
        return ((!al_is_null(al_at_c<1>(rec))) || (!al_is_null(al_at_c<2>(rec))));
      }
    );
    const auto needs_sib = al_and(
      (!(al_eq(mode, al_sym("pin")))),
      [&]() -> AlVal {
        return al_and(
          rec,
          [&]() -> AlVal {
            return al_or(
              xal_xif_sd_needs_refine_p(
                al_narrow<int64_t>(idx),
                rec,
                al_narrow<std::vector<AlVal>>(ictx)
              ),
              [&]() -> AlVal {
                return al_or(
                  xal_t21a_needs_refine_p(idx, rec, ictx),
                  [&]() -> AlVal {
                    return al_or(
                      al_and(has_iface, [&]() -> AlVal { return (al_len(al_at_c<6>(sum)) > int64_t{0}); }),
                      [&]() -> AlVal {
                        return xal_xif_tgen_retry_p(al_at_c<1>(rec));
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
    const auto sib = [&]() -> AlVal {
      if (al_truthy(needs_sib)) {
        return xal_xif_meta_text_refine(
          al_narrow<int64_t>(idx),
          al_at_c<5>(sum),
          al_at_c<10>(sum),
          al_at_c<6>(sum),
          al_narrow<std::vector<AlVal>>(ictx)
        );
      } else {
        return "";
      }
    }();
    const auto items = [&]() -> AlVal {
      if (al_eq(mode, al_sym("pin"))) {
        return xal_xif_items_with_pins("", pin);
      } else if (al_len(sib) == int64_t{0}) {
        return "";
      } else {
        return xal_xif_items_with_pins(sib, pin);
      }
    }();
    const auto unchanged = ((!(al_eq(mode, al_sym("pin")))) &&
      (al_len(items) > int64_t{0}) &&
      al_equal(al_map_get_or(prev_items, idx, ""), items));
    if ((al_len(items) == int64_t{0}) || al_truthy(unchanged)) {
      return xal_xif_refine_plan(
        al_fx_add(idx, int64_t{1}),
        mode,
        pins,
        imap,
        ictx,
        al_tail(sums),
        al_tail(orig_paths),
        al_tail(paths),
        al_tail(hashes),
        al_tail(sizes),
        comp_key,
        cache_dir,
        compiler_bin,
        secret,
        src_map,
        prev_items,
        jobs,
        plan
      );
    } else {
      const auto p = al_head(paths);
      const auto h16 = al_head(hashes);
      const auto cached_src = al_if(al_truthy(src_map), [&]() { return al_get(src_map, idx); }, [&]() { return nullptr; });
      const auto src = al_or(cached_src, [&]() -> AlVal { return xal_read_matching_source(p, h16); });
      const auto nprev = al_if(al_eq(mode, al_sym("pin")), [&]() { return prev_items; }, [&]() { return al_put(prev_items, idx, items); });
      const auto [hkey, _may] = xal_iface_header_key(src, h16);
      const auto xp = xal_xif_path(
        al_narrow<std::string>(cache_dir),
        al_narrow<std::string>(comp_key),
        xal_hash16_multi(al_list("xifr3", hkey, items))
      );
      const auto txt = xal_read_authentic(secret, xp);
      if (al_truthy(txt)) {
        return xal_xif_refine_plan(
          al_fx_add(idx, int64_t{1}),
          mode,
          pins,
          imap,
          ictx,
          al_tail(sums),
          al_tail(orig_paths),
          al_tail(paths),
          al_tail(hashes),
          al_tail(sizes),
          comp_key,
          cache_dir,
          compiler_bin,
          secret,
          src_map,
          nprev,
          jobs,
          al_cons(al_cons(idx, al_cons(al_sym("hit"), txt)), plan)
        );
      } else {
        return xal_xif_refine_plan(
          al_fx_add(idx, int64_t{1}),
          mode,
          pins,
          imap,
          ictx,
          al_tail(sums),
          al_tail(orig_paths),
          al_tail(paths),
          al_tail(hashes),
          al_tail(sizes),
          comp_key,
          cache_dir,
          compiler_bin,
          secret,
          src_map,
          nprev,
          al_cons(std::vector<AlVal>{
            al_sym("iface"),
            compiler_bin,
            p,
            items,
            std::vector<AlVal>{cache_dir, idx, h16, al_head(orig_paths)},
            xp,
            al_head(sizes),
            secret,
          }, jobs),
          al_cons(al_cons(idx, al_cons(al_sym("miss"), xp)), plan)
        );
      }
    }
  }
}

/// Whether a unit's interface carries the Wave-T14 `(__xa_tgen_retry)` marker: its templates could not expand without
/// sibling metas, so its interface is re-derived with them like any other sibling-dependent unit.
[[nodiscard]] bool xal_xif_tgen_retry_p(XalStrlist metas) {
  if (al_is_null(metas)) {
    return false;
  } else if (al_string_eq_at(al_head(metas), int64_t{0}, "(__xa_tgen_retry")) {
    return true;
  } else {
    return xal_xif_tgen_retry_p(al_tail(metas));
  }
}

/// Parse every planned refined interface (authenticating misses just written) into the index->interface map,
/// tracking whether any unit's parsed interface changed.
// effects: (!fs-ro !try)
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xal_xif_refine_load(auto plan, auto imap, auto secret, auto changed) {
  if (al_is_null(plan)) {
    return std::make_tuple(imap, nullptr, changed);
  } else {
    const auto idx = al_head(al_head(plan));
    const auto ent = al_tail(al_head(plan));
    const auto txt = al_if(al_eq(al_head(ent), al_sym("hit")), [&]() { return al_tail(ent); }, [&]() { return xal_read_authentic(secret, al_tail(ent)); });
    if (al_is_null(txt)) {
      return std::make_tuple(nullptr, al_cat("Cannot read refined module interface: ", al_tail(ent)), nullptr);
    } else {
      const auto [rec, perr] = xal_xif_parse(txt);
      if (al_truthy(perr)) {
        return std::make_tuple(nullptr, al_cat(perr, ": refined interface"), nullptr);
      } else {
        const auto old = al_get(imap, idx);
        return xal_xif_refine_load(
          al_tail(plan),
          al_put(imap, idx, rec),
          secret,
          al_or(changed, [&]() -> AlVal { return (!(al_equal(old, rec))); })
        );
      }
    }
  }
}

/// Run one planned interface re-derivation round (`mode` 'pin or 'rest) and load its interfaces into `imap`.
// effects: (!io !fs !exec !actors !try)
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal, AlVal> xal_xif_refine_round(auto mode, auto pins, auto imap, auto ictx, auto sums, auto orig_paths, auto paths, auto hashes, auto sizes, auto comp_key, auto cache_dir, auto compiler_bin, auto secret, auto src_map, auto prev_items, auto nw) {
  const auto [jobs, plan, nprev] = xal_xif_refine_plan(
    int64_t{0},
    mode,
    pins,
    imap,
    ictx,
    sums,
    orig_paths,
    paths,
    hashes,
    sizes,
    comp_key,
    cache_dir,
    compiler_bin,
    secret,
    src_map,
    prev_items,
    nullptr,
    nullptr
  );
  if (al_is_null(plan)) {
    return std::make_tuple(imap, nullptr, nullptr, nprev);
  } else {
    const auto jerr = xal_run_compile_jobs(jobs, al_narrow<int64_t>(nw));
    if (al_truthy(jerr)) {
      return std::make_tuple(nullptr, jerr, nullptr, nprev);
    } else {
      const auto [imap2, lerr, changed] = xal_xif_refine_load(plan, imap, secret, nullptr);
      return std::make_tuple(imap2, lerr, changed, nprev);
    }
  }
}

/// Fixed-point sibling-interface refinement loop converging multi-hop cross-unit imports and alias chains; fails closed if max-rounds is reached while still changing.
// effects: (!io !fs !exec !actors !try)
[[nodiscard]] std::tuple<AlVal, AlVal> xal_xif_refine_fp(auto round, auto max_rounds, auto pins, auto imap, auto ictx, auto sums, auto orig_paths, auto paths, auto hashes, auto sizes, auto comp_key, auto cache_dir, auto compiler_bin, auto secret, auto src_map, auto prev_items, auto nw) {
  if (round >= max_rounds) {
    return std::make_tuple(nullptr, al_cat("Link error: XIF1 interface refinement did not converge within ", al_str(max_rounds), " rounds"));
  } else {
    const auto [imap1, err, changed, nprev] = xal_xif_refine_round(
      al_sym("rest"),
      pins,
      imap,
      ictx,
      sums,
      orig_paths,
      paths,
      hashes,
      sizes,
      comp_key,
      cache_dir,
      compiler_bin,
      secret,
      src_map,
      prev_items,
      nw
    );
    if (al_truthy(err)) {
      return std::make_tuple(nullptr, err);
    } else if (!al_truthy(changed)) {
      return std::make_tuple(imap1, nullptr);
    } else {
      return xal_xif_refine_fp(
        al_fx_add(round, int64_t{1}),
        max_rounds,
        pins,
        imap1,
        xal_xif_context(imap1, xal_list_len(paths), AlMap{}),
        sums,
        orig_paths,
        paths,
        hashes,
        sizes,
        comp_key,
        cache_dir,
        compiler_bin,
        secret,
        src_map,
        nprev,
        nw
      );
    }
  }
}

/// Interface phase 2 (N-01/N-02): a unit's isolated interface parses its struct/data fields and sibling imports without
/// sibling `type` aliases, struct names, or module interfaces, while its compile sees them; re-derive such interfaces to
/// a fixed point with exactly the sibling metas the unit's compile receives so dependents get the same raw-f64/raw-i64
/// layout, single-field arity, and qualified imported types. When some unit's isolated ADT tag bases are not the
/// whole-program ones, a pins-only round first gives every unit its whole-program bases, so refinement never collides.
// effects: (!io !fs !exec !actors !try)
[[nodiscard]] std::tuple<AlVal, AlVal> xal_xif_refine(auto imap, auto ictx, auto sums, auto orig_paths, auto paths, auto hashes, auto sizes, auto comp_key, auto cache_dir, auto compiler_bin, auto secret, auto src_map, auto nw) {
  const auto n = xal_list_len(paths);
  const auto max_rounds = al_if((n < int64_t{8}), [&]() { return int64_t{12}; }, [&]() { return al_fx_add(n, int64_t{4}); });
  const auto pins = xal_dbase_pins(al_narrow<XalIdxvecmap>(imap), n);
  if (al_len(pins) == int64_t{0}) {
    return xal_xif_refine_fp(
      int64_t{0},
      max_rounds,
      pins,
      imap,
      ictx,
      sums,
      orig_paths,
      paths,
      hashes,
      sizes,
      comp_key,
      cache_dir,
      compiler_bin,
      secret,
      src_map,
      AlMap{},
      nw
    );
  } else {
    const auto [imap1, perr, _ch, _np] = xal_xif_refine_round(
      al_sym("pin"),
      pins,
      imap,
      ictx,
      sums,
      orig_paths,
      paths,
      hashes,
      sizes,
      comp_key,
      cache_dir,
      compiler_bin,
      secret,
      src_map,
      AlMap{},
      nw
    );
    if (al_truthy(perr)) {
      return std::make_tuple(nullptr, perr);
    } else {
      return xal_xif_refine_fp(
        int64_t{0},
        max_rounds,
        pins,
        imap1,
        xal_xif_context(imap1, n, AlMap{}),
        sums,
        orig_paths,
        paths,
        hashes,
        sizes,
        comp_key,
        cache_dir,
        compiler_bin,
        secret,
        src_map,
        AlMap{},
        nw
      );
    }
  }
}

/// A struct/data type name may be defined by exactly one module: two modules
/// defining the same name with different layouts would silently share the type
/// tag and confuse every cross-module accessor. Modules that only USE a type
/// carry no meta for it, so they are unaffected.
/// Unescape the first double-quoted string literal in an XIF1 'M' metadata S-expression.
[[nodiscard]] AlVal xal_xif_meta_name_loop(std::string m, int64_t i, int64_t n, int64_t start, XalStrlist acc) {
  if (i >= n) {
    return nullptr;
  } else if (al_at(m, i) == int64_t{34}) {
    return al_bytes_concat(al_reverse(al_cons(al_sub(m, start, i), acc)));
  } else if (al_at(m, i) == int64_t{92}) {
    if (al_fx_add(i, int64_t{1}) >= n) {
      return nullptr;
    } else {
      const auto c = al_at(m, al_fx_add(i, int64_t{1}));
      const auto rep = [&]() -> AlVal {
        if (c == int64_t{110}) {
          return "\n";
        } else if (c == int64_t{116}) {
          return "\t";
        } else if (c == int64_t{114}) {
          return "\r";
        } else if (c == int64_t{34}) {
          return "\"";
        } else if (c == int64_t{92}) {
          return "\\";
        } else {
          return al_sub(m, al_fx_add(i, int64_t{1}), al_fx_add(i, int64_t{2}));
        }
      }();
      return xal_xif_meta_name_loop(
        m,
        al_fx_add(i, int64_t{2}),
        n,
        al_fx_add(i, int64_t{2}),
        al_cons(rep, al_cons(al_sub(m, start, i), acc))
      );
    }
  } else {
    return xal_xif_meta_name_loop(m, al_fx_add(i, int64_t{1}), n, start, acc);
  }
}

/// Extract the double-quoted struct/data type name from an XIF1 'M' metadata S-expression.
[[nodiscard]] AlVal xal_xif_meta_name(std::string m) {
  const auto q1 = al_string_find(m, "\"", int64_t{0});
  if (q1 >= int64_t{0}) {
    return xal_xif_meta_name_loop(
      m,
      al_fx_add(q1, int64_t{1}),
      al_len(m),
      al_fx_add(q1, int64_t{1}),
      nullptr
    );
  } else {
    return nullptr;
  }
}

/// Duplicate-detection kind and display name of one XIF1 'M' metadata record: a module, a struct/data/trait type
/// name, or a (trait, type) impl pair, which two units must never both provide.
[[nodiscard]] AlVal xal_xif_meta_dup_key(std::string m) {
  if (al_truthy(xal_t15_member_p(xal_t15_meta_head(m), al_list("__xa_impl_meta2", "__xa_xif_feat")))) {
    return nullptr;
  } else if (al_equal(xal_t15_meta_head(m), "__xa_newtype_meta")) {
    return xal_t21a_dup_key(m);
  } else if (al_truthy(xal_xu_head_p(xal_t15_meta_head(m)))) {
    return xal_xu_dup_key(m);
  } else {
    return xal_xif_meta_dup_key_1(m);
  }
}

/// Duplicate key of a Wave-T11 record (`xal-xif-meta-dup-key`; a meta2 impl is covered by the overlap pass).
[[nodiscard]] AlVal xal_xif_meta_dup_key_1(std::string m) {
  if (al_equal(xal_t15_meta_head(m), "__xa_impl_meta")) {
    const auto r = al_try_parse_lisp(m);
    if (!(al_eq(al_at_c<0>(r), al_sym("ok")))) {
      return nullptr;
    } else {
      const auto fs = al_at_c<1>(r);
      if (!al_is_pair(fs)) {
        return nullptr;
      } else {
        const auto f = al_head(fs);
        if (al_is_pair(f) &&
          (xal_list_len(f) >= int64_t{3}) &&
          al_is_str(al_nth(int64_t{1}, f)) &&
          al_is_str(al_nth(int64_t{2}, f))) {
          return al_cons("impl", al_cat(al_nth(int64_t{1}, f), " for ", al_nth(int64_t{2}, f)));
        } else {
          return nullptr;
        }
      }
    }
  } else {
    const auto nm = xal_xif_meta_name(m);
    if (al_is_null(nm)) {
      return nullptr;
    } else if (al_string_eq_at(m, int64_t{0}, "(__xa_tgen_meta") ||
      al_string_eq_at(m, int64_t{0}, "(__xa_tgen_none")) {
      return al_cons("tgen", nm);
    } else {
      return al_cons((al_string_eq_at(m, int64_t{0}, "(__xa_mod_meta") ? "mod" : "typ"), nm);
    }
  }
}

/// Message prefix naming what a cross-unit metadata collision duplicates.
[[nodiscard]] std::string xal_xif_dup_kind_msg(std::string kind) {
  if (al_equal(kind, "mod")) {
    return "Link error: duplicate module ";
  } else if (al_equal(kind, "impl")) {
    return "Link error: duplicate impl of trait ";
  } else if (al_equal(kind, "tgen")) {
    return "Link error: duplicate constrained generic template ";
  } else if (al_equal(kind, "pimpl")) {
    return "Link error: duplicate parameterized impl template transport of trait ";
  } else if (al_equal(kind, "tdef")) {
    return "Link error: duplicate default method template of trait ";
  } else {
    return "Link error: duplicate struct/data type ";
  }
}

/// Check one unit's module, struct/data/trait type, and impl metadata entries against previously seen owners to
/// reject cross-file module, type, or (trait, type) impl collisions.
[[nodiscard]] std::pair<AlVal, std::unordered_map<std::string, AlVal>> xal_xif_dup_metas(XalStrlist ms, int64_t idx, XalStrlist paths, std::unordered_map<std::string, AlVal> seen) {
  if (al_is_null(ms)) {
    return std::pair<AlVal, std::unordered_map<std::string, AlVal>>{nullptr, seen};
  } else {
    const auto m = al_head(ms);
    const auto kn = xal_xif_meta_dup_key(m);
    if (al_is_null(kn)) {
      return xal_xif_dup_metas(al_tail(ms), idx, paths, seen);
    } else {
      const auto r = xal_t21a_dup_step(m, kn, idx, paths, seen);
      if (al_truthy(al_head(r))) {
        return r;
      } else {
        return xal_xif_dup_metas(al_tail(ms), idx, paths, al_tail(r));
      }
    }
  }
}

/// `((method . trait) ...)` of every method the `__xa_trait_meta` records of one unit declare.
[[nodiscard]] std::vector<AlVal> xal_xif_trait_methods_of(XalStrlist ms, std::vector<AlVal> acc) {
  if (al_is_null(ms)) {
    return acc;
  } else {
    const auto m = al_head(ms);
    const auto h = xal_t15_meta_head(m);
    const auto r = al_if(al_truthy(xal_t15_member_p(h, al_list("__xa_trait_meta", "__xa_trait_meta2"))), [&]() { return al_try_parse_lisp(m); }, [&]() { return nullptr; });
    const auto f = al_if(((!al_is_null(r)) && al_eq(al_at_c<0>(r), al_sym("ok")) && al_is_pair(al_at_c<1>(r))), [&]() { return al_head(al_at_c<1>(r)); }, [&]() { return nullptr; });
    return xal_xif_trait_methods_of(
      al_tail(ms),
      [&]() -> AlVal {
        if (al_equal(h, "__xa_trait_meta2")) {
          return xal_t15_trait2_members(f, acc);
        } else if (al_is_pair(f) && (xal_list_len(f) == int64_t{5}) && al_is_str(al_nth(int64_t{1}, f))) {
          return xal_xif_trait_meth_names(al_nth(int64_t{4}, f), al_nth(int64_t{1}, f), acc);
        } else {
          return acc;
        }
      }()
    );
  }
}

/// Pairs each method name of one trait record's method list with the trait name.
[[nodiscard]] std::vector<AlVal> xal_xif_trait_meth_names(auto ms, std::string tname, std::vector<AlVal> acc) {
  if (!al_is_pair(ms)) {
    return acc;
  } else {
    return xal_xif_trait_meth_names(
      al_tail(ms),
      tname,
      al_if((al_is_pair(al_head(ms)) && al_is_str(al_head(al_head(ms)))), [&]() { return al_cons(al_cons(al_head(al_head(ms)), tname), acc); }, [&]() { return acc; })
    );
  }
}

/// Names of a unit's packed public top-level definitions (an XSG8 summary's u32-length-prefixed name and u32 arity
/// pairs), untyped functions included.
[[nodiscard]] XalStrlist xal_top_ord_names(std::string tbin, int64_t pos, int64_t n, XalStrlist acc) {
  if (pos >= n) {
    return acc;
  } else {
    const auto [nm, p1] = xal_read_str_at(tbin, pos);
    return xal_top_ord_names(tbin, al_fx_add(p1, int64_t{4}), n, al_cons(nm, acc));
  }
}

/// Records unit `idx` as an owner of every name in `names`.
[[nodiscard]] std::unordered_map<std::string, XalIntlist> xal_xif_add_owners(XalStrlist names, int64_t idx, std::unordered_map<std::string, XalIntlist> owners) {
  if (al_is_null(names)) {
    return owners;
  } else {
    return xal_xif_add_owners(
      al_tail(names),
      idx,
      al_put(owners, al_head(names), al_cons(idx, al_map_get_or(owners, al_head(names), nullptr)))
    );
  }
}

/// Names of the XIF1 `S` signatures of one unit: its typed functions and the generated struct / ADT helpers
/// (`make-foo`, `foo-p`, `foo-x`, `foo-with-x`, constructors and accessors).
[[nodiscard]] XalStrlist xal_xif_sig_names(XalVeclist sigs, XalStrlist acc) {
  if (al_is_null(sigs)) {
    return acc;
  } else {
    return xal_xif_sig_names(al_tail(sigs), al_cons(al_at_c<0>(al_head(sigs)), acc));
  }
}

/// Owner map of every name some unit defines for its siblings: XIF1 `S` signatures and, from the XSG8 summaries,
/// every public top-level definition.
[[nodiscard]] AlVal xal_xif_owner_map(int64_t i, int64_t n, XalIdxvecmap imap, XalVeclist sums, std::unordered_map<std::string, XalIntlist> owners) {
  if (i >= n) {
    return owners;
  } else {
    const auto o1 = xal_xif_add_owners(xal_xif_sig_names(al_at_c<2>(al_get(imap, i)), nullptr), i, owners);
    const auto tbin = al_if(al_is_pair(sums), [&]() { return al_at_c<4>(al_head(sums)); }, [&]() { return ""; });
    const auto o2 = al_if((al_len(tbin) == int64_t{0}), [&]() { return o1; }, [&]() { return xal_xif_add_owners(xal_top_ord_names(tbin, int64_t{0}, al_len(tbin), nullptr), i, o1); });
    return xal_xif_owner_map(
      al_fx_add(i, int64_t{1}),
      n,
      imap,
      al_if(al_is_pair(sums), [&]() { return al_tail(sums); }, [&]() { return nullptr; }),
      o2
    );
  }
}

/// First owner of `nm` other than unit `self`, or -1.
[[nodiscard]] int64_t xal_xif_other_owner(XalIntlist ixs, int64_t self) {
  if (al_is_null(ixs)) {
    return int64_t{-1};
  } else if (!(al_head(ixs) == self)) {
    return al_head(ixs);
  } else {
    return xal_xif_other_owner(al_tail(ixs), self);
  }
}

/// Checks the trait methods of unit `i` against every definition of the other units, every user macro (macros
/// expand across all units through the shared macro prelude and per-unit wave expansion), every unqualified
/// top-level import (`iowners`, which binds a module member in unqualified call position and captures the method),
/// and every binding a module body takes and calls (`sowners`, `xal-scope-owner-map`).
[[nodiscard]] AlVal xal_xif_trait_collide_unit(std::vector<AlVal> ms, int64_t i, std::unordered_map<std::string, XalIntlist> owners, std::unordered_map<std::string, int64_t> mowners, std::unordered_map<std::string, int64_t> iowners, std::unordered_map<std::string, AlVal> sowners, XalStrlist paths) {
  if (al_list_empty(ms)) {
    return nullptr;
  } else {
    const auto m = al_head(al_head(ms));
    const auto k = al_map_get_or(mowners, m, int64_t{-1});
    const auto q = al_map_get_or(iowners, m, int64_t{-1});
    const auto s = al_map_get_or(sowners, m, nullptr);
    const auto j = xal_xif_other_owner(al_narrow<XalIntlist>(al_map_get_or(owners, m, nullptr)), i);
    if (k >= int64_t{0}) {
      return al_cat("Link error: trait method ", m, " of trait ", al_tail(al_head(ms)), " (in ", al_nth(i, paths), ") collides with the definition of macro ", m, " in ", al_nth(k, paths));
    } else if (q >= int64_t{0}) {
      return al_cat("Link error: trait method ", m, " of trait ", al_tail(al_head(ms)), " (in ", al_nth(i, paths), ") collides with imported name ", m, " in ", al_nth(q, paths));
    } else if (al_is_pair(s)) {
      return al_cat("Link error: trait method ", m, " of trait ", al_tail(al_head(ms)), " (in ", al_nth(i, paths), ") collides with ", al_tail(s), " in ", al_nth(al_head(s), paths));
    } else if (j >= int64_t{0}) {
      return al_cat("Link error: trait method ", m, " of trait ", al_tail(al_head(ms)), " (in ", al_nth(i, paths), ") collides with the definition of ", m, " in ", al_nth(j, paths));
    } else {
      return xal_xif_trait_collide_unit(al_tail(ms), i, owners, mowners, iowners, sowners, paths);
    }
  }
}

/// Trait methods resolve by head name in every unit that sees the trait, so a method named like a function another
/// unit defines (a struct or ADT helper, a typed or untyped public function), like a user macro of any wave in any
/// unit (`mowners`), like an unqualified top-level import (`iowners`) or like a module-scope binding a module body
/// calls (`sowners`) would capture calls. Rejects every such pair across the whole manifest, independent of which
/// interfaces each unit pulls.
[[nodiscard]] AlVal xal_xif_trait_collide_check_with(XalIdxvecmap imap, XalVeclist sums, int64_t n, XalStrlist paths, std::unordered_map<std::string, int64_t> mowners, std::unordered_map<std::string, int64_t> iowners, std::unordered_map<std::string, AlVal> sowners) {
  const auto owners = xal_xif_owner_map(int64_t{0}, n, imap, sums, {});
  return xal_xif_trait_collide_loop(
    int64_t{0},
    n,
    imap,
    owners,
    mowners,
    iowners,
    sowners,
    paths
  );
}

/// Wrapper for `xal-xif-trait-collide-check-with` with no unqualified import or module-scope owners.
[[nodiscard]] AlVal xal_xif_trait_collide_check(XalIdxvecmap imap, XalVeclist sums, int64_t n, XalStrlist paths, std::unordered_map<std::string, int64_t> mowners) {
  return xal_xif_trait_collide_check_with(imap, sums, n, paths, mowners, {}, {});
}

/// Walks every unit's trait records for `xal-xif-trait-collide-check-with`.
[[nodiscard]] AlVal xal_xif_trait_collide_loop(int64_t i, int64_t n, XalIdxvecmap imap, std::unordered_map<std::string, XalIntlist> owners, std::unordered_map<std::string, int64_t> mowners, std::unordered_map<std::string, int64_t> iowners, std::unordered_map<std::string, AlVal> sowners, XalStrlist paths) {
  if (i >= n) {
    return nullptr;
  } else {
    const auto e = xal_xif_trait_collide_unit(
      xal_xif_trait_methods_of(al_at_c<1>(al_get(imap, i)), {}),
      i,
      owners,
      mowners,
      iowners,
      sowners,
      paths
    );
    if (al_truthy(e)) {
      return e;
    } else {
      return xal_xif_trait_collide_loop(
        al_fx_add(i, int64_t{1}),
        n,
        imap,
        owners,
        mowners,
        iowners,
        sowners,
        paths
      );
    }
  }
}

/// Tests whether any unit's interface declares a trait.
[[nodiscard]] bool xal_xif_any_trait_p(int64_t i, int64_t n, XalIdxvecmap imap) {
  if (i >= n) {
    return false;
  } else if (!(al_list_empty(xal_xif_trait_methods_of(al_at_c<1>(al_get(imap, i)), {})))) {
    return true;
  } else {
    return xal_xif_any_trait_p(al_fx_add(i, int64_t{1}), n, imap);
  }
}

/// Lowercase names of the top-level `defmacro` forms of parsed source forms.
[[nodiscard]] XalStrlist xal_macro_names_loop(std::vector<AlVal> forms, XalStrlist acc) {
  if (!al_is_pair(forms)) {
    return acc;
  } else if (al_is_pair(al_head(forms)) &&
    al_is_sym(al_head(al_head(forms))) &&
    (!al_is_null(al_head(al_head(forms)))) &&
    al_equal(al_string_downcase(al_str(al_head(al_head(forms)))), "defmacro") &&
    al_is_pair(al_tail(al_head(forms))) &&
    al_is_sym(al_head(al_tail(al_head(forms)))) &&
    (!al_is_null(al_head(al_tail(al_head(forms)))))) {
    return xal_macro_names_loop(
      al_tail(forms),
      al_cons(al_string_downcase(al_str(al_head(al_tail(al_head(forms))))), acc)
    );
  } else {
    return xal_macro_names_loop(al_tail(forms), acc);
  }
}

/// Top-level `defmacro` names of one unit source (nil when it mentions none or does not parse: its compile reports
/// that), after any `#!` line; uses `xal-may-have-defmacro-p` so uppercase and `|...|`-escaped spellings are caught.
[[nodiscard]] XalStrlist xal_src_macro_names(std::string src) {
  if (!al_truthy(xal_may_have_defmacro_p(src))) {
    return nullptr;
  } else {
    const auto n = al_len(src);
    const auto r = al_try_parse_lisp(al_sub(src, xal_skip_shebang(src, n), n));
    if (al_eq(al_at_c<0>(r), al_sym("ok"))) {
      return xal_macro_names_loop(al_at_c<1>(r), nullptr);
    } else {
      return {};
    }
  }
}

/// Merges all `(name -> unit-idx)` entries from `src` into `dst`.
[[nodiscard]] std::unordered_map<std::string, int64_t> xal_merge_owner_map(std::unordered_map<std::string, int64_t> src, std::unordered_map<std::string, int64_t> dst) {
  if (al_len(src) == int64_t{0}) {
    return dst;
  } else {
    return xal_merge_owner_keys(al_map_keys(src), src, dst);
  }
}

/// Parses the authenticated leading `;; xao-xme-meta: ((macs...) (imps...))` line of an `.xme` file, returning
/// `(macs . imps)` or `nil` when missing or malformed.
[[nodiscard]] AlVal xal_parse_xme_meta(std::string txt) {
  if (!(al_string_eq_at(txt, int64_t{0}, ";; xao-xme-meta: "))) {
    return nullptr;
  } else {
    const auto nl = al_bytes_find_byte(txt, int64_t{17}, int64_t{10});
    if (nl < int64_t{0}) {
      return nullptr;
    } else {
      const auto r = al_try_parse_lisp(al_sub(txt, int64_t{17}, nl));
      if (al_eq(al_at_c<0>(r), al_sym("ok")) &&
        al_is_pair(al_at_c<1>(r)) &&
        al_is_null(al_tail(al_at_c<1>(r)))) {
        const auto hdr = al_head(al_at_c<1>(r));
        if (al_is_pair(hdr) &&
          al_is_pair(al_tail(hdr)) &&
          al_is_null(al_tail(al_tail(hdr))) &&
          xal_xif_str_list_p(al_head(hdr)) &&
          xal_xif_str_list_p(al_head(al_tail(hdr)))) {
          return al_cons(al_head(hdr), al_head(al_tail(hdr)));
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    }
  }
}

/// Records each `(xao-pre-item <uid> (defmacro <name> ...))` of a parsed macro prelude into `acc`.
[[nodiscard]] std::unordered_map<std::string, int64_t> xal_prelude_macro_owners_loop(std::vector<AlVal> items, int64_t n_units, std::unordered_map<std::string, int64_t> acc) {
  if (!al_is_pair(items)) {
    return acc;
  } else {
    const auto it = al_head(items);
    if (al_is_pair(it) &&
      al_is_sym(al_head(it)) &&
      (!al_is_null(al_head(it))) &&
      al_equal(al_string_downcase(al_str(al_head(it))), "xao-pre-item") &&
      al_is_pair(al_tail(it)) &&
      al_is_int(al_head(al_tail(it))) &&
      (al_head(al_tail(it)) >= int64_t{0}) &&
      (al_head(al_tail(it)) < n_units) &&
      al_is_pair(al_tail(al_tail(it))) &&
      al_is_null(al_tail(al_tail(al_tail(it))))) {
      const auto form = al_nth(int64_t{2}, it);
      if (al_is_pair(form) &&
        al_is_sym(al_head(form)) &&
        (!al_is_null(al_head(form))) &&
        al_equal(al_string_downcase(al_str(al_head(form))), "defmacro") &&
        al_is_pair(al_tail(form)) &&
        al_is_sym(al_nth(int64_t{1}, form)) &&
        (!(al_is_null(al_nth(int64_t{1}, form))))) {
        return xal_prelude_macro_owners_loop(
          al_tail(items),
          n_units,
          al_put(acc, al_string_downcase(al_str(al_nth(int64_t{1}, form))), al_head(al_tail(it)))
        );
      } else {
        return xal_prelude_macro_owners_loop(al_tail(items), n_units, acc);
      }
    } else {
      return xal_prelude_macro_owners_loop(al_tail(items), n_units, acc);
    }
  }
}

/// Adds every macro from the extracted manifest prelude `pre-txt` (wave-generated macros included) to `acc`.
[[nodiscard]] std::unordered_map<std::string, int64_t> xal_prelude_macro_owners(std::string pre_txt, int64_t n_units, std::unordered_map<std::string, int64_t> acc) {
  if (al_len(pre_txt) == int64_t{0}) {
    return acc;
  } else {
    const auto r = al_try_parse_lisp(pre_txt);
    if (al_eq(al_at_c<0>(r), al_sym("ok"))) {
      return xal_prelude_macro_owners_loop(al_at_c<1>(r), n_units, acc);
    } else {
      return acc;
    }
  }
}

/// Macro owner map of the unit sources: each top-level `defmacro` name to the index of a unit defining it. Read only
/// when some unit declares a trait.
// effects: !fs-ro
[[nodiscard]] AlVal xal_macro_owner_map(XalStrlist paths, int64_t i, std::unordered_map<std::string, int64_t> acc) {
  if (al_is_null(paths)) {
    return acc;
  } else {
    const auto src = al_read_file(al_head(paths));
    return xal_macro_owner_map(
      al_tail(paths),
      al_fx_add(i, int64_t{1}),
      al_if(al_is_str(src), [&]() { return xal_put_owner(xal_src_macro_names(src), i, acc); }, [&]() { return acc; })
    );
  }
}

/// Records every `(__xa_mod_meta mname exps ...)` export list from one unit's XIF1 metas into `acc`.
[[nodiscard]] std::unordered_map<std::string, XalStrlist> xal_xif_mod_exps_of(XalStrlist ms, std::unordered_map<std::string, XalStrlist> acc) {
  if (al_is_null(ms)) {
    return acc;
  } else {
    const auto m = al_head(ms);
    const auto r = al_if(al_string_eq_at(m, int64_t{0}, "(__xa_mod_meta"), [&]() { return al_try_parse_lisp(m); }, [&]() { return nullptr; });
    const auto f = al_if(((!al_is_null(r)) && al_eq(al_at_c<0>(r), al_sym("ok")) && al_is_pair(al_at_c<1>(r))), [&]() { return al_head(al_at_c<1>(r)); }, [&]() { return nullptr; });
    return xal_xif_mod_exps_of(
      al_tail(ms),
      [&]() -> AlVal {
        if (al_is_pair(f) &&
          (xal_list_len(f) == int64_t{6}) &&
          al_is_str(al_nth(int64_t{1}, f)) &&
          xal_xif_str_list_p(al_nth(int64_t{2}, f))) {
          return al_put(acc, al_string_downcase(al_nth(int64_t{1}, f)), al_nth(int64_t{2}, f));
        } else {
          return acc;
        }
      }()
    );
  }
}

/// Collects `module-name -> exported-names` from all units' XIF1 metas in `imap`.
[[nodiscard]] std::unordered_map<std::string, XalStrlist> xal_imap_mod_exports(int64_t i, int64_t n, XalIdxvecmap imap, std::unordered_map<std::string, XalStrlist> acc) {
  if (i >= n) {
    return acc;
  } else {
    return xal_imap_mod_exports(
      al_fx_add(i, int64_t{1}),
      n,
      imap,
      xal_xif_mod_exps_of(al_at_c<1>(al_get(imap, i)), acc)
    );
  }
}

/// Records every `(mname exps ...)` entry of `(xao-pre-mods (...))` into `acc`.
[[nodiscard]] std::unordered_map<std::string, XalStrlist> xal_pre_mod_entries(std::vector<AlVal> ents, std::unordered_map<std::string, XalStrlist> acc) {
  if (!al_is_pair(ents)) {
    return acc;
  } else {
    const auto e = al_head(ents);
    return xal_pre_mod_entries(
      al_tail(ents),
      [&]() -> AlVal {
        if (al_is_pair(e) &&
          (xal_list_len(e) == int64_t{5}) &&
          al_is_str(al_nth(int64_t{0}, e)) &&
          xal_xif_str_list_p(al_nth(int64_t{1}, e))) {
          return al_put(acc, al_string_downcase(al_nth(int64_t{0}, e)), al_nth(int64_t{1}, e));
        } else {
          return acc;
        }
      }()
    );
  }
}

/// Adds module export lists carried in `(xao-pre-mods ...)` of a parsed macro prelude into `acc`.
[[nodiscard]] std::unordered_map<std::string, XalStrlist> xal_prelude_mod_exports_loop(std::vector<AlVal> items, std::unordered_map<std::string, XalStrlist> acc) {
  if (!al_is_pair(items)) {
    return acc;
  } else {
    const auto it = al_head(items);
    if (al_is_pair(it) &&
      al_is_sym(al_head(it)) &&
      (!al_is_null(al_head(it))) &&
      al_equal(al_string_downcase(al_str(al_head(it))), "xao-pre-mods") &&
      al_is_pair(al_tail(it)) &&
      al_is_null(al_tail(al_tail(it))) &&
      al_is_pair(al_head(al_tail(it)))) {
      return xal_prelude_mod_exports_loop(
        al_tail(items),
        xal_pre_mod_entries(al_head(al_tail(it)), acc)
      );
    } else {
      return xal_prelude_mod_exports_loop(al_tail(items), acc);
    }
  }
}

/// Collects module export lists from `pre-txt` (covering macro-only modules omitted from `.xme` XIFs).
[[nodiscard]] std::unordered_map<std::string, XalStrlist> xal_prelude_mod_exports(std::string pre_txt, std::unordered_map<std::string, XalStrlist> acc) {
  if (al_len(pre_txt) == int64_t{0}) {
    return acc;
  } else {
    const auto r = al_try_parse_lisp(pre_txt);
    if (al_eq(al_at_c<0>(r), al_sym("ok"))) {
      return xal_prelude_mod_exports_loop(al_at_c<1>(r), acc);
    } else {
      return acc;
    }
  }
}

/// Lowercases symbol elements of an `(import m :only (...))` list onto `acc`.
[[nodiscard]] XalStrlist xal_sym_names_lower(std::vector<AlVal> xs, XalStrlist acc) {
  if (!al_is_pair(xs)) {
    return acc;
  } else if (al_is_sym(al_head(xs)) && (!al_is_null(al_head(xs)))) {
    return xal_sym_names_lower(al_tail(xs), al_cons(al_string_downcase(al_str(al_head(xs))), acc));
  } else {
    return xal_sym_names_lower(al_tail(xs), acc);
  }
}

/// Prepends all elements of `xs` onto `acc`.
[[nodiscard]] XalStrlist xal_str_prepend(XalStrlist xs, XalStrlist acc) {
  if (al_is_null(xs)) {
    return acc;
  } else {
    return xal_str_prepend(al_tail(xs), al_cons(al_head(xs), acc));
  }
}

/// Scans `(import <mod> ...)` options, returning `(has-as has-only . only-syms)`.
[[nodiscard]] AlVal xal_import_opts(std::vector<AlVal> opts, bool has_as, bool has_only, std::vector<AlVal> only_syms) {
  if (!al_is_pair(opts)) {
    return al_cons(has_as, al_cons(has_only, only_syms));
  } else if (al_is_sym(al_head(opts)) && (!al_is_null(al_head(opts))) && al_is_pair(al_tail(opts))) {
    const auto k = al_string_downcase(al_str(al_head(opts)));
    if (al_equal(k, ":as")) {
      return xal_import_opts(al_tail(al_tail(opts)), true, has_only, only_syms);
    } else if (al_equal(k, ":only")) {
      return xal_import_opts(al_tail(al_tail(opts)), has_as, true, al_head(al_tail(opts)));
    } else {
      return xal_import_opts(al_tail(opts), has_as, has_only, only_syms);
    }
  } else {
    return xal_import_opts(al_tail(opts), has_as, has_only, only_syms);
  }
}

/// `(name . "imported <mod>/<name>")` of each name the unqualified `(import ...)` clauses of a module body bind.
[[nodiscard]] std::vector<AlVal> xal_mod_import_names(std::vector<AlVal> body, std::unordered_map<std::string, XalStrlist> mod_exps, std::vector<AlVal> acc) {
  if (!al_is_pair(body)) {
    return acc;
  } else {
    const auto f = al_head(body);
    return xal_mod_import_names(
      al_tail(body),
      mod_exps,
      [&]() -> AlVal {
        if (al_equal(xal_form_head(f), "import") &&
          al_is_pair(al_tail(f)) &&
          al_is_sym(al_head(al_tail(f))) &&
          (!al_is_null(al_head(al_tail(f))))) {
          const auto tname = al_string_downcase(al_str(al_head(al_tail(f))));
          const auto op = xal_import_opts(al_tail(al_tail(f)), false, false, {});
          const auto names = [&]() -> AlVal {
            if (al_truthy(al_head(op))) {
              return nullptr;
            } else if (al_truthy(al_head(al_tail(op)))) {
              return xal_sym_names_lower(al_tail(al_tail(op)), nullptr);
            } else {
              return al_map_get_or(mod_exps, tname, nullptr);
            }
          }();
          return xal_imported_descs(names, tname, acc);
        } else {
          return acc;
        }
      }()
    );
  }
}

/// Pairs each name of `names` with its `imported <mod>/<name>` description.
[[nodiscard]] std::vector<AlVal> xal_imported_descs(XalStrlist names, std::string tname, std::vector<AlVal> acc) {
  if (al_is_null(names)) {
    return acc;
  } else {
    return xal_imported_descs(
      al_tail(names),
      tname,
      al_cons(al_cons(al_head(names), al_cat("imported ", tname, "/", al_head(names))), acc)
    );
  }
}

/// Enforce that every module and struct/data/type name across the manifest is defined by at most one unit.
[[nodiscard]] AlVal xal_xif_dup_check(int64_t i, int64_t n, XalIdxvecmap imap, XalStrlist paths, std::unordered_map<std::string, AlVal> seen) {
  if (i >= n) {
    return xal_xu_coherence(n, imap, paths);
  } else {
    const auto r = xal_xif_dup_metas(al_at_c<1>(al_get(imap, i)), i, paths, seen);
    if (al_truthy(al_head(r))) {
      return al_head(r);
    } else {
      return xal_xif_dup_check(al_fx_add(i, int64_t{1}), n, imap, paths, al_tail(r));
    }
  }
}

/// Index XIF1 trigger tokens to the list of unit indices that provide matching struct/data metadata.
[[nodiscard]] std::unordered_map<std::string, XalIntlist> xal_xif_index_trigs(XalStrlist trigs, int64_t idx, std::unordered_map<std::string, XalIntlist> tmap) {
  if (al_is_null(trigs)) {
    return tmap;
  } else {
    return xal_xif_index_trigs(
      al_tail(trigs),
      idx,
      al_put(tmap, al_head(trigs), al_cons(idx, al_map_get_or(tmap, al_head(trigs), nullptr)))
    );
  }
}

/// Index XIF1 typed/unique function signatures by full name and by module prefix (supporting hierarchical modules a/b/fn).
[[nodiscard]] std::vector<AlVal> xal_xif_index_sigs(XalVeclist sigs, int64_t idx, XalVecmap smap, std::unordered_map<std::string, XalStrlist> msmap) {
  if (al_is_null(sigs)) {
    return std::vector<AlVal>{smap, msmap};
  } else {
    const auto sg = al_head(sigs);
    const auto nm = al_at_c<0>(sg);
    const auto sl = xal_xif_last_slash(nm, int64_t{0}, al_len(nm), int64_t{-1});
    const auto nms = al_if((sl > int64_t{0}), [&]() { return al_put(msmap, al_sub(nm, int64_t{0}, sl), al_cons(nm, al_map_get_or(msmap, al_sub(nm, int64_t{0}, sl), nullptr))); }, [&]() { return msmap; });
    return xal_xif_index_sigs(
      al_tail(sigs),
      idx,
      al_put(smap, nm, std::vector<AlVal>{idx, al_at_c<1>(sg), al_at_c<2>(sg)}),
      nms
    );
  }
}

/// Build the cross-module trigger, signature, and module-prefix maps across all loaded XIF1 interfaces.
[[nodiscard]] std::vector<AlVal> xal_xif_index_loop(int64_t i, int64_t n, XalIdxvecmap imap, std::unordered_map<std::string, XalIntlist> tmap, XalVecmap smap, std::unordered_map<std::string, XalStrlist> msmap) {
  if (i >= n) {
    return std::vector<AlVal>{tmap, smap, msmap};
  } else {
    const auto rec = al_get(imap, i);
    const auto tm2 = xal_xif_index_trigs(al_at_c<0>(rec), i, tmap);
    const auto sm = xal_xif_index_sigs(al_at_c<2>(rec), i, smap, msmap);
    return xal_xif_index_loop(
      al_fx_add(i, int64_t{1}),
      n,
      imap,
      tm2,
      al_at_c<0>(sm),
      al_at_c<1>(sm)
    );
  }
}

/// Interface context vec: 0:imap 1:trig-map 2:sig-map 3:module-prefix sig-name map 4:stdlib-override set 5:pins 6:t21-info
[[nodiscard]] std::vector<AlVal> xal_xif_context(XalIdxvecmap imap, int64_t n, XalStrset ovr) {
  const auto ix = xal_xif_index_loop(int64_t{0}, n, imap, {}, AlMap{}, {});
  return std::vector<AlVal>{
    imap,
    al_at_c<0>(ix),
    al_at_c<1>(ix),
    al_at_c<2>(ix),
    ovr,
    nullptr,
    xal_t21a_build_info(imap),
  };
}

/// Lowercased user top-level definition names that shadow a stdlib export (`std` = gmap0 keys), so callers in
/// other units stop treating them as the read-only builtin borrows (`xif-ustd` items, U4).
[[nodiscard]] XalStrset xal_stdlib_overrides(XalVeclist sums, XalIntmap std_, XalStrset acc) {
  if (al_is_null(sums)) {
    return acc;
  } else {
    const auto tbin = al_at_c<4>(al_head(sums));
    return xal_stdlib_overrides(
      al_tail(sums),
      std_,
      xal_stdlib_overrides_bin(tbin, int64_t{0}, al_len(tbin), std_, acc)
    );
  }
}

/// Add every name of one packed `top-ord` table (u32-length name + u32 arity) that is also a stdlib export.
[[nodiscard]] XalStrset xal_stdlib_overrides_bin(std::string tbin, int64_t pos, int64_t n, XalIntmap std_, XalStrset acc) {
  if (pos >= n) {
    return acc;
  } else {
    const auto [nm, p1] = xal_read_str_at(tbin, pos);
    const auto low = al_string_downcase(nm);
    return xal_stdlib_overrides_bin(
      tbin,
      al_fx_add(p1, int64_t{4}),
      n,
      std_,
      al_if(al_has(std_, low), [&]() { return al_put(acc, low, true); }, [&]() { return acc; })
    );
  }
}

/// Arity map of generated/typed names so unqualified siblings resolve as externs
[[nodiscard]] XalIntmap xal_xif_seed_gmap(XalStrlist names, XalVecmap smap, XalIntmap gmap) {
  if (al_is_null(names)) {
    return gmap;
  } else {
    const auto nm = al_head(names);
    return xal_xif_seed_gmap(
      al_tail(names),
      smap,
      al_if(al_has(gmap, nm), [&]() { return gmap; }, [&]() { return al_put(gmap, nm, al_at_c<1>(al_get(smap, nm))); })
    );
  }
}

/// Collect the set of signature names defined by the current unit so it never imports its own XIF stubs.
[[nodiscard]] XalStrset xal_xif_self_names(XalVeclist sigs, XalStrset acc) {
  if (al_is_null(sigs)) {
    return acc;
  } else {
    return xal_xif_self_names(al_tail(sigs), al_put(acc, al_at_c<0>(al_head(sigs)), true));
  }
}

/// Record all sibling unit indices (excluding self) triggered by a referenced symbol.
[[nodiscard]] XalIdxset xal_xif_add_idxs(XalIntlist idxs, int64_t self, XalIdxset mods) {
  if (al_is_null(idxs)) {
    return mods;
  } else {
    return xal_xif_add_idxs(
      al_tail(idxs),
      self,
      al_if((al_head(idxs) == self), [&]() { return mods; }, [&]() { return al_put(mods, al_head(idxs), true); })
    );
  }
}

/// Record a referenced sibling XIF1 signature name when owned by a different unit, validating its producer's t21 marker.
[[nodiscard]] XalStrset xal_xif_add_sig(std::string nm, int64_t self, std::vector<AlVal> ictx, XalStrset sigs) {
  const auto rec = al_get(al_at_c<2>(ictx), nm);
  if (al_truthy(rec) && (!(al_at_c<0>(rec) == self))) {
    (void)(xal_t21a_chk_producer(al_at_c<0>(rec), ictx));
    return al_put(sigs, nm, true);
  } else {
    return sigs;
  }
}

/// Record all sibling XIF1 signature names exported by an imported module.
[[nodiscard]] XalStrset xal_xif_add_sig_names(XalStrlist names, int64_t self, std::vector<AlVal> ictx, XalStrset sigs) {
  if (al_is_null(names)) {
    return sigs;
  } else {
    return xal_xif_add_sig_names(
      al_tail(names),
      self,
      ictx,
      xal_xif_add_sig(al_head(names), self, ictx, sigs)
    );
  }
}

/// Look up unit indices triggered by `tok` (also matching the base type name when `tok` carries a `!` or `&` prefix).
[[nodiscard]] XalIntlist xal_xif_trig_idxs(std::string tok, std::unordered_map<std::string, XalIntlist> tmap) {
  const auto hit = al_map_get_or(tmap, tok, nullptr);
  if (al_is_null(hit) &&
    (al_len(tok) > int64_t{1}) &&
    ((al_at_c<0>(tok) == int64_t{33}) || (al_at_c<0>(tok) == int64_t{38}))) {
    return al_narrow<XalIntlist>(al_map_get_or(tmap, al_sub(tok, int64_t{1}, al_len(tok)), nullptr));
  } else {
    return hit;
  }
}

/// Scan a unit's external candidate tokens to find which sibling XIF1 metas and typed signatures it depends on.
[[nodiscard]] std::vector<AlVal> xal_xif_scan_cands(std::string cbin, int64_t pos, int64_t n, int64_t self, std::vector<AlVal> ictx, XalIdxset mods, XalStrset sigs) {
  if (pos >= n) {
    return std::vector<AlVal>{mods, sigs};
  } else {
    const auto [tok, np] = xal_read_str_at(cbin, pos);
    return xal_xif_scan_cands(
      cbin,
      np,
      n,
      self,
      ictx,
      xal_xif_add_idxs(xal_xif_trig_idxs(tok, al_at_c<1>(ictx)), self, mods),
      xal_xif_add_sig(tok, self, ictx, sigs)
    );
  }
}

/// Scan locally-defined symbol tokens against the XIF1 trigger map only so sibling type/struct/data metas stay visible.
[[nodiscard]] XalIdxset xal_xif_scan_meta_trigs(std::string pbin, int64_t pos, int64_t n, int64_t self, std::unordered_map<std::string, XalIntlist> tmap, XalIdxset mods) {
  if (pos >= n) {
    return mods;
  } else {
    const auto [tok, np] = xal_read_str_at(pbin, pos);
    return xal_xif_scan_meta_trigs(
      pbin,
      np,
      n,
      self,
      tmap,
      xal_xif_add_idxs(xal_xif_trig_idxs(tok, tmap), self, mods)
    );
  }
}

/// Scan a unit's imported module names to include their 'mod:<m>' metadata triggers and exported XIF1 signatures.
[[nodiscard]] std::vector<AlVal> xal_xif_scan_imports(std::string ibin, int64_t pos, int64_t n, int64_t self, std::vector<AlVal> ictx, XalIdxset mods, XalStrset sigs) {
  if (pos >= n) {
    return std::vector<AlVal>{mods, sigs};
  } else {
    const auto [m, np] = xal_read_str_at(ibin, pos);
    return xal_xif_scan_imports(
      ibin,
      np,
      n,
      self,
      ictx,
      xal_xif_add_idxs(
        al_narrow<XalIntlist>(al_map_get_or(al_at_c<1>(ictx), al_cat("mod:", m), nullptr)),
        self,
        mods
      ),
      xal_xif_add_sig_names(
        al_narrow<XalStrlist>(al_map_get_or(al_at_c<3>(ictx), m, nullptr)),
        self,
        ictx,
        sigs
      )
    );
  }
}

/// Format all referenced sibling units' metadata S-expressions into (xif-meta ...) entries, validating each producer.
[[nodiscard]] XalStrlist xal_xif_meta_items(XalIntlist idxs, std::vector<AlVal> ictx, XalStrlist acc) {
  if (al_is_null(idxs)) {
    return acc;
  } else {
    (void)(xal_t21a_chk_producer(al_head(idxs), ictx));
    return xal_xif_meta_items(
      al_tail(idxs),
      ictx,
      xal_xif_meta_items_one(al_at_c<1>(al_get(al_at_c<0>(ictx), al_head(idxs))), acc)
    );
  }
}

/// Wrap each public raw metadata S-expression from one sibling unit in an '(xif-meta ...)' form, skipping linker-only private __xa_data_base
/// reservations and the Wave-T14 __xa_tgen_retry marker.
[[nodiscard]] XalStrlist xal_xif_meta_items_one(XalStrlist metas, XalStrlist acc) {
  if (al_is_null(metas)) {
    return acc;
  } else if (al_string_eq_at(al_head(metas), int64_t{0}, "(__xa_data_base") ||
    al_string_eq_at(al_head(metas), int64_t{0}, "(__xa_tgen_retry")) {
    return xal_xif_meta_items_one(al_tail(metas), acc);
  } else {
    return xal_xif_meta_items_one(
      al_tail(metas),
      al_cons(al_cat("(xif-meta ", al_head(metas), ")\n"), acc)
    );
  }
}

/// Format sorted referenced sibling signatures into '(xif-sig "<name>" <arity> <stub>)' entries with escaped string literals.
[[nodiscard]] XalStrlist xal_xif_sig_items(XalStrlist names, XalVecmap smap, XalStrlist acc) {
  if (al_is_null(names)) {
    return acc;
  } else {
    const auto r = al_get(smap, al_head(names));
    return xal_xif_sig_items(
      al_tail(names),
      smap,
      al_cons(al_bytes_concat(al_list(
        "(xif-sig ",
        al_format_sexp(al_head(names)),
        " ",
        al_str(al_at_c<1>(r)),
        " ",
        al_at_c<2>(r),
        ")\n"
      )), acc)
    );
  }
}

/// Pair each fixnum unit index with a dummy value so xal-sort-by-car-fx can sort indices.
[[nodiscard]] std::vector<XalIntpair> xal_xif_pairs(XalIntlist xs, std::vector<XalIntpair> acc) {
  if (al_is_null(xs)) {
    return acc;
  } else {
    return xal_xif_pairs(al_tail(xs), al_cons(al_cons(al_head(xs), int64_t{0}), acc));
  }
}

/// Extract the sorted fixnum unit indices back out of dummy-paired tuples.
template <typename A = AlVal, typename B = AlVal>
[[nodiscard]] std::vector<A> xal_xif_cars(std::vector<std::pair<A, B>> xs, std::vector<A> acc) {
  if (al_list_empty(xs)) {
    return al_reverse(acc);
  } else {
    return xal_xif_cars(al_tail(xs), al_cons(al_head(al_head(xs)), acc));
  }
}

/// Sort a list of unit indices ascending for deterministic XIF1 metadata ordering and cache keys.
[[nodiscard]] XalIntlist xal_xif_sort_fx(XalIntlist xs) {
  return xal_xif_cars(xal_sort_by_car_fx(xal_xif_pairs(xs, {})), {});
}

/// Explicit-stack walk collecting the lowercased names of every non-nil symbol in a parsed S-expression.
[[nodiscard]] XalStrlist xal_xif_syms_loop(auto stk, XalStrlist acc) {
  if (al_is_null(stk)) {
    return acc;
  } else {
    const auto x = al_head(stk);
    if (al_is_pair(x)) {
      return xal_xif_syms_loop(al_cons(al_head(x), al_cons(al_tail(x), al_tail(stk))), acc);
    } else if (al_is_sym(x) && (!al_is_null(x))) {
      return xal_xif_syms_loop(al_tail(stk), al_cons(al_string_downcase(al_str(x)), acc));
    } else {
      return xal_xif_syms_loop(al_tail(stk), acc);
    }
  }
}

/// The same walk, also taking string atoms as names. A Wave-T9C trait or impl record spells its trait, its
/// target type and its methods as strings, and they are exactly the triggers of every unit that declares or
/// implements that trait, so pulling one of those records must pull all of them: a unit that sees only some
/// of the program's impls would dispatch differently depending on manifest order.
[[nodiscard]] XalStrlist xal_xif_syms_str_loop(auto stk, XalStrlist acc) {
  if (al_is_null(stk)) {
    return acc;
  } else {
    const auto x = al_head(stk);
    if (al_is_pair(x)) {
      return xal_xif_syms_str_loop(al_cons(al_head(x), al_cons(al_tail(x), al_tail(stk))), acc);
    } else if (al_is_sym(x) && (!al_is_null(x))) {
      return xal_xif_syms_str_loop(al_tail(stk), al_cons(al_string_downcase(al_str(x)), acc));
    } else if (al_is_str(x) && (al_len(x) > int64_t{0})) {
      return xal_xif_syms_str_loop(al_tail(stk), al_cons(al_string_downcase(x), acc));
    } else {
      return xal_xif_syms_str_loop(al_tail(stk), acc);
    }
  }
}

/// Trigger tokens of one pulled metadata or stub text: symbols everywhere, and the string-spelled names of a
/// Wave-T9C trait or impl record as well.
[[nodiscard]] XalStrlist xal_xif_meta_trig_syms(std::string txt) {
  const auto r = al_try_parse_lisp(txt);
  if (!(al_eq(al_at_c<0>(r), al_sym("ok")))) {
    return nullptr;
  } else if (al_string_eq_at(txt, int64_t{0}, "(__xa_trait_meta") ||
    al_string_eq_at(txt, int64_t{0}, "(__xa_impl_meta")) {
    return xal_xif_syms_str_loop(al_list(al_at_c<1>(r)), nullptr);
  } else {
    return xal_xif_syms_loop(al_list(al_at_c<1>(r)), nullptr);
  }
}

/// Seed the transitive meta closure with the stub text of every pulled sibling signature and the metas of
/// every sibling unit a direct trigger already pulled.
[[nodiscard]] XalStrlist xal_xif_closure_seed(XalStrlist snames, XalVecmap smap, XalIntlist idxs, XalIdxvecmap imap, XalStrlist acc) {
  if (!al_is_null(snames)) {
    return xal_xif_closure_seed(
      al_tail(snames),
      smap,
      idxs,
      imap,
      al_cons(al_at_c<2>(al_get(smap, al_head(snames))), acc)
    );
  } else if (!al_is_null(idxs)) {
    return xal_xif_closure_seed(
      nullptr,
      smap,
      al_tail(idxs),
      imap,
      al_append(al_at_c<1>(al_get(imap, al_head(idxs))), acc)
    );
  } else {
    return acc;
  }
}

/// Pull each not-yet-pulled sibling unit (never self) providing a trigger, queueing its metas; returns (mods . texts).
[[nodiscard]] AlVal xal_xif_closure_idxs(XalIntlist idxs, int64_t self, XalIdxvecmap imap, XalIdxset mods, XalStrlist texts) {
  if (al_is_null(idxs)) {
    return al_cons(mods, texts);
  } else if ((al_head(idxs) == self) || al_has(mods, al_head(idxs))) {
    return xal_xif_closure_idxs(al_tail(idxs), self, imap, mods, texts);
  } else {
    return xal_xif_closure_idxs(
      al_tail(idxs),
      self,
      imap,
      al_put(mods, al_head(idxs), true),
      al_append(al_at_c<1>(al_get(imap, al_head(idxs))), texts)
    );
  }
}

/// Resolve every symbol token against the trigger map, pulling the units that define them; returns (mods . texts).
[[nodiscard]] AlVal xal_xif_closure_add(XalStrlist toks, int64_t self, std::vector<AlVal> ictx, XalIdxset mods, XalStrlist texts) {
  if (al_is_null(toks)) {
    return al_cons(mods, texts);
  } else {
    const auto r = xal_xif_closure_idxs(
      xal_xif_trig_idxs(al_head(toks), al_at_c<1>(ictx)),
      self,
      al_at_c<0>(ictx),
      mods,
      texts
    );
    return xal_xif_closure_add(al_tail(toks), self, ictx, al_head(r), al_tail(r));
  }
}

/// Worklist closure: a type alias, struct, or data name mentioned by a pulled stub or meta pulls its defining
/// unit's metas too, so a `!T` alias defined in a third unit still expands in the caller's stubs (U7).
[[nodiscard]] XalIdxset xal_xif_meta_closure(XalStrlist texts, int64_t self, std::vector<AlVal> ictx, XalIdxset mods) {
  if (al_is_null(texts)) {
    return mods;
  } else {
    const auto r = xal_xif_closure_add(
      xal_xif_meta_trig_syms(al_head(texts)),
      self,
      ictx,
      mods,
      al_tail(texts)
    );
    return xal_xif_meta_closure(al_tail(r), self, ictx, al_head(r));
  }
}

/// Collect the caller's external references that some user unit defines over a stdlib export (U4).
[[nodiscard]] XalStrset xal_xif_ustd_scan(std::string cbin, int64_t pos, int64_t n, XalStrset ovr, XalStrset acc) {
  if (pos >= n) {
    return acc;
  } else {
    const auto [tok, np] = xal_read_str_at(cbin, pos);
    return xal_xif_ustd_scan(
      cbin,
      np,
      n,
      ovr,
      al_if(al_has(ovr, al_string_downcase(tok)), [&]() { return al_put(acc, tok, true); }, [&]() { return acc; })
    );
  }
}

/// Format `(xif-ustd "<name>")` items: the named stdlib function is a sibling unit's user definition.
[[nodiscard]] XalStrlist xal_xif_ustd_items(XalStrlist names, XalStrlist acc) {
  if (al_is_null(names)) {
    return acc;
  } else {
    return xal_xif_ustd_items(
      al_tail(names),
      al_cons(al_bytes_concat(al_list("(xif-ustd ", al_format_sexp(al_head(names)), ")\n")), acc)
    );
  }
}

/// Metadata texts of a set of pulled sibling units, in index order.
[[nodiscard]] XalStrlist xal_xif_mods_metas(XalIntlist idxs, XalIdxvecmap imap, XalStrlist acc) {
  if (al_is_null(idxs)) {
    return acc;
  } else {
    return xal_xif_mods_metas(
      al_tail(idxs),
      imap,
      al_append(al_at_c<1>(al_get(imap, al_head(idxs))), acc)
    );
  }
}

/// Add the mangled impl-helper names of one `__xa_impl_meta` text that some sibling unit actually defines.
[[nodiscard]] XalStrset xal_xif_impl_names_of(std::string m, XalVecmap smap, XalStrset acc) {
  const auto r = al_try_parse_lisp(m);
  if (!(al_eq(al_at_c<0>(r), al_sym("ok")))) {
    return acc;
  } else {
    const auto fs = al_at_c<1>(r);
    const auto f = al_if(al_is_pair(fs), [&]() { return al_head(fs); }, [&]() { return nullptr; });
    if (al_is_pair(f) && (xal_list_len(f) >= int64_t{4})) {
      return xal_xif_impl_names_loop(al_nth(int64_t{3}, f), smap, acc);
    } else {
      return acc;
    }
  }
}

/// Collect each `("<method>" "<mangled>")` pair's mangled name that the manifest's signature map knows.
[[nodiscard]] XalStrset xal_xif_impl_names_loop(AlVal ps, XalVecmap smap, XalStrset acc) {
  if (!al_is_pair(ps)) {
    return acc;
  } else {
    const auto p = al_head(ps);
    const auto nm = al_if((al_is_pair(p) && al_is_pair(al_tail(p)) && al_is_str(al_nth(int64_t{1}, p))), [&]() { return al_nth(int64_t{1}, p); }, [&]() { return nullptr; });
    return xal_xif_impl_names_loop(
      al_tail(ps),
      smap,
      al_if((al_truthy(nm) && al_has(smap, nm)), [&]() { return al_put(acc, nm, true); }, [&]() { return acc; })
    );
  }
}

/// Fold every `__xa_impl_meta` of the pulled sibling units into the set of mangled impl-helper names.
[[nodiscard]] XalStrset xal_xif_impl_names(XalStrlist metas, XalVecmap smap, XalStrset acc) {
  if (al_is_null(metas)) {
    return acc;
  } else {
    return xal_xif_impl_names(
      al_tail(metas),
      smap,
      al_if(al_string_eq_at(al_head(metas), int64_t{0}, "(__xa_impl_meta"), [&]() { return xal_xif_impl_names_of(al_head(metas), smap, acc); }, [&]() { return acc; })
    );
  }
}

/// Encode a sorted name list the way a unit's candidate-reference binary does (u32 length, then bytes).
[[nodiscard]] std::string xal_xif_names_bin(XalStrlist names, XalStrlist acc) {
  if (al_is_null(names)) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    return xal_xif_names_bin(
      al_tail(names),
      al_cons(al_cat(al_bytes_u32(al_len(al_head(names))), al_head(names)), acc)
    );
  }
}

/// Sibling units whose metas module `self` pulls (direct triggers from external and locally-pruned tokens, imports, and
/// the transitive meta closure), the sorted sibling signature names it references, the mangled Wave-T9C impl-helper
/// names those units publish plus every name a pulled Wave-T14 template mentions or a pulled refinement mark calls
/// (Wave-T18D), and the externs its link lists declare: `(vec mods snames extra-ref-bin link-map)`. A unit that calls a trait method never spells an impl
/// helper, because Pass B rewrites the call to one only after the linker has fixed the unit's externs and stubs, so
/// those names are added here or the direct dispatch would reach an undeclared symbol.
[[nodiscard]] std::vector<AlVal> xal_xif_mods_for(int64_t self, std::string cbin, std::string pbin, std::string ibin, std::vector<AlVal> ictx) {
  const auto r1 = xal_xif_scan_cands(cbin, int64_t{0}, al_len(cbin), self, ictx, AlMap{}, AlMap{});
  const auto m1 = [&]() -> AlVal {
    if (al_len(pbin) == int64_t{0}) {
      return al_at_c<0>(r1);
    } else {
      return xal_xif_scan_meta_trigs(
        pbin,
        int64_t{0},
        al_len(pbin),
        self,
        al_at_c<1>(ictx),
        al_at_c<0>(r1)
      );
    }
  }();
  const auto r2 = al_if((al_len(ibin) == int64_t{0}), [&]() { return std::vector<AlVal>{m1, al_at_c<1>(r1)}; }, [&]() { return xal_xif_scan_imports(ibin, int64_t{0}, al_len(ibin), self, ictx, m1, al_at_c<1>(r1)); });
  const auto snames = xal_sort_str_list(al_map_keys(al_at_c<1>(r2)));
  const auto seed = xal_xif_closure_seed(
    snames,
    al_at_c<2>(ictx),
    al_map_keys(al_at_c<0>(r2)),
    al_at_c<0>(ictx),
    nullptr
  );
  const auto tg = xal_tgen_extend(
    self,
    ictx,
    xal_xif_meta_closure(seed, self, ictx, al_at_c<0>(r2)),
    al_at_c<1>(r2),
    AlMap{},
    int64_t{0},
    xal_tgen_bin_names(pbin, int64_t{0}, al_len(pbin), AlMap{})
  );
  const auto mods = al_at_c<0>(tg);
  const auto mk = xal_xif_mark_sig_names(
    xal_xif_mods_metas(xal_xif_sort_fx(al_map_keys(mods)), al_at_c<0>(ictx), nullptr),
    al_at_c<2>(ictx),
    AlMap{}
  );
  const auto snames2 = xal_sort_str_list(al_map_keys(xal_xif_union_keys(al_map_keys(mk), al_at_c<1>(tg))));
  const auto impls = xal_sort_str_list(
    al_map_keys(xal_xif_impl_names(
      xal_xif_mods_metas(xal_xif_sort_fx(al_map_keys(mods)), al_at_c<0>(ictx), nullptr),
      al_at_c<2>(ictx),
      AlMap{}
    ))
  );
  const auto xnames = xal_sort_str_list(al_map_keys(xal_xif_union_keys(impls, xal_xif_union_keys(al_map_keys(mk), al_at_c<2>(tg)))));
  return std::vector<AlVal>{
    mods,
    al_if(al_is_null(impls), [&]() { return snames2; }, [&]() { return xal_sort_str_list(al_append(impls, snames2)); }),
    al_if(al_is_null(xnames), [&]() { return ""; }, [&]() { return xal_xif_names_bin(xnames, nullptr); }),
    xal_tgen_link_map(al_at_c<3>(tg), AlMap{}),
  };
}

/// Adds to `acc` every sibling signature name (a key of `smap`) that the slot-5 refinement predicate of a pulled
/// `__xa_type_meta` calls, so a unit importing a refined alias whose predicate calls a helper of the declaring
/// unit also receives that helper's stub.
[[nodiscard]] XalStrset xal_xif_mark_sig_names(XalStrlist metas, XalVecmap smap, XalStrset acc) {
  if (al_is_null(metas)) {
    return acc;
  } else {
    return xal_xif_mark_sig_names(
      al_tail(metas),
      smap,
      [&]() -> AlVal {
        if (al_string_eq_at(al_head(metas), int64_t{0}, "(__xa_type_meta")) {
          const auto r = al_try_parse_lisp(al_head(metas));
          if (al_eq(al_at_c<0>(r), al_sym("ok")) &&
            al_is_pair(al_at_c<1>(r)) &&
            al_is_pair(al_head(al_at_c<1>(r))) &&
            (xal_list_len(al_head(al_at_c<1>(r))) == int64_t{6}) &&
            al_is_pair(al_nth(int64_t{5}, al_head(al_at_c<1>(r))))) {
            return xal_xif_mark_syms(
              std::vector<AlVal>{al_nth(int64_t{5}, al_head(al_at_c<1>(r)))},
              smap,
              acc,
              int64_t{0}
            );
          } else {
            return acc;
          }
        } else {
          return acc;
        }
      }()
    );
  }
}

/// Worklist worker of `xal-xif-mark-sig-names` over one mark's nodes (bounded by the mark node budget).
// local
[[nodiscard]] XalStrset xal_xif_mark_syms(std::vector<AlVal> stk, XalVecmap smap, XalStrset acc, int64_t n) {
  if (al_list_empty(stk) || (n > int64_t{4096})) {
    return acc;
  } else if (al_is_pair(al_head(stk))) {
    return xal_xif_mark_syms(
      al_cons(al_head(al_head(stk)), al_cons(al_tail(al_head(stk)), al_tail(stk))),
      smap,
      acc,
      al_fx_add(n, int64_t{1})
    );
  } else if (al_is_sym(al_head(stk)) &&
    (!al_is_null(al_head(stk))) &&
    al_has(smap, al_str(al_head(stk)))) {
    return xal_xif_mark_syms(
      al_tail(stk),
      smap,
      al_put(acc, al_str(al_head(stk)), true),
      al_fx_add(n, int64_t{1})
    );
  } else {
    return xal_xif_mark_syms(al_tail(stk), smap, acc, al_fx_add(n, int64_t{1}));
  }
}

/// A name set holding a list's names and a set's keys.
[[nodiscard]] XalStrset xal_xif_union_keys(XalStrlist xs, XalStrset set) {
  if (al_is_null(xs)) {
    return set;
  } else {
    return xal_xif_union_keys(al_tail(xs), al_put(set, al_head(xs), true));
  }
}

/// Only the `(xif-meta ...)` items module `self`'s compile receives grouped by producer (or "" when none), the input of interface phase 2.
[[nodiscard]] std::string xal_xif_meta_text_for(int64_t self, std::string cbin, std::string pbin, std::string ibin, std::vector<AlVal> ictx) {
  return xal_t21a_meta_text_for(al_at_c<0>(xal_xif_mods_for(self, cbin, pbin, ibin, ictx)), ictx);
}

/// Phase-2 sibling items for module `self`. While some unit's isolated interface still names a sibling newtype without
/// the t21 marker only its own phase-2 re-derivation adds (`xal-t21a-any-pending-p`), those producers' groups are
/// marked as this build's own (`xal-t21a-relax-pending`), so mutually dependent units refine in the same round; the
/// strict producer check still runs on the final interfaces every object compile reads (fail closed).
[[nodiscard]] std::string xal_xif_meta_text_refine(int64_t self, std::string cbin, std::string pbin, std::string ibin, std::vector<AlVal> ictx) {
  return xal_xif_meta_text_for(
    self,
    cbin,
    pbin,
    ibin,
    al_if(al_truthy(xal_t21a_any_pending_p(ictx)), [&]() { return xal_t21a_relax_pending(ictx); }, [&]() { return ictx; })
  );
}

/// Interface item text for module `self` (or "" when it references no sibling interface names)
[[nodiscard]] std::string xal_xif_text_for(int64_t self, std::string cbin, std::string pbin, std::string ibin, std::vector<AlVal> ictx) {
  return xal_xif_text_of(xal_xif_mods_for(self, cbin, pbin, ibin, ictx), cbin, ictx);
}

/// Interface item text grouped by producer with `(xif-unit ...)` boundaries, from an already computed `xal-xif-mods-for` result.
[[nodiscard]] std::string xal_xif_text_of(std::vector<AlVal> ms, std::string cbin, std::vector<AlVal> ictx) {
  const auto mods = al_at_c<0>(ms);
  const auto snames = al_at_c<1>(ms);
  const auto ustd = xal_xif_ustd_scan(cbin, int64_t{0}, al_len(cbin), al_at_c<4>(ictx), AlMap{});
  if ((xal_list_len(al_map_keys(mods)) == int64_t{0}) &&
    al_is_null(snames) &&
    (xal_list_len(al_map_keys(ustd)) == int64_t{0})) {
    return "";
  } else {
    return xal_t21a_text_of(mods, snames, ustd, ictx);
  }
}

/// Drop extern entries shadowed by a unit's own XIF1-declared generated or typed definitions.
template <typename V = AlVal>
[[nodiscard]] std::vector<std::pair<std::string, V>> xal_xif_drop_self(std::vector<std::pair<std::string, V>> exts, XalStrset self_names, std::vector<std::pair<std::string, V>> acc) {
  if (al_list_empty(exts)) {
    return al_reverse(acc);
  } else {
    return xal_xif_drop_self(
      al_tail(exts),
      self_names,
      al_if(al_has(self_names, al_head(al_head(exts))), [&]() { return acc; }, [&]() { return al_cons(al_head(exts), acc); })
    );
  }
}

/// Combine per-unit structural declaration hashes into one manifest-wide hash for cache coherence.
[[nodiscard]] std::string xal_collect_global_decls_h16(XalVeclist sums, bool has_any, XalStrlist acc) {
  if (al_is_null(sums)) {
    if (has_any) {
      return xal_hash16_multi(al_reverse(acc));
    } else {
      return "";
    }
  } else {
    const auto dbin = al_at_c<7>(al_head(sums));
    return xal_collect_global_decls_h16(
      al_tail(sums),
      (has_any || (al_len(dbin) > int64_t{0})),
      al_cons(dbin, acc)
    );
  }
}


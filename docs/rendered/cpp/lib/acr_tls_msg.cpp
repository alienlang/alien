// [Alien pure view (cpp) | 119 fns, 4 structs | 11 effectful]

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
inline AlVal al_recv_timeout(const AlVal&) { return nullptr; }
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
inline std::string al_bytes_u32(int64_t) { return std::string(4, '\0'); }
inline std::string al_read_file(const std::string&) { return {}; }
inline int64_t al_sys_time_ns() { return 0; }
inline AlVal al_sys_stat(const std::string&) { return nullptr; }
inline AlVal al_send(const AlVal&, const AlVal&) { return nullptr; }

namespace acr_tls_msg {

// export: number-to-string, tlsrecord, tlsmeta, make-tlsmeta, tlsmeta-update-owed, tlsmeta-cipher, tlsmeta-alpn, tlsmeta-peer-cert, tlsclientcfg, make-tlsclientcfg, tlsclientcfg-sni, tlsclientcfg-pin, tlsclientcfg-ca-pem, tlsclientcfg-require-ca, tlsclientcfg-ciphers, tlsclientcfg-alpn, tlsclientcfg-cert-chain, tlsclientcfg-key, tlsclientcfg-key-kind, tlsclientcfg-groups, tlsclientcfg-insecure, tlsclientcfg-with-insecure, tlshello, tlshandshake, tls-header, tls-plain-record, tls-write-record, tls-seq-ok, tls-seq-next, tls-seq-zero, tls-nonce, tls-deadline, tls-ms-left, tls-record-header-ok, tls-read-record, tls-strip-inner, tls-dummy-ccs, tls-hs-type-ok, tls-chunk-end, tls-abort, tls-alpn-csv-ok, tls-alpn-csv, tls-alpn-wire, tls-alpn-parse, tls-alpn-select, tls-build-client-hello, tls-build-server-hello, tls-build-server-hello-psk, tls-ext-at, tls-id-offered, i64-member, tls-parse-client-hello, tls-ch-psk-info, tls-key-scheme, tls-hrr-random, tls-build-hrr, tls-parse-server-hello, tls-parse-server-hello-psk, be-words, tls-negotiation-self-check, tls-cert-msg-self-check, tls-build-ee, tls-build-cert, tls-build-cert-request, tls-build-finished, tls-ee-cache, tls-ee-cache-get, tls-client-cfg, tls-opt-ms, tls-client-suites, tls-server-suite, tls-client-identity, tls-cv-context, tls-ee-alpn, tls-parse-cert-request, tls-finished-ok, tls-opt-flag, tls-empty-cert-msg, tls-max-client-chain, tls-max-peer-chain, tls-ticket-ok, tls-ph-split, httpsworkermsg, tlshttpsreapermsg, acr-https-accept-loop, httpacc, httpacc-total, httpacc-want, http-acc-new, http-acc-bytes, tlshttpreq, tlshttpresp, http-acc-push, call-http-handler, build-http-resp, find-http-body-start, parse-http-content-length, https-wire-atom-p, https-self-check, https-host-header, tlsposths, tls-group-x25519, tls-group-hybrid, tls-groups-opt, tls-kem-client-share, tls-kem-server-encaps, tls-kem-client-decaps, tls-record-limit, tls-seq-count, tls-kex-self-check, tls-client-trust-ok, tls-system-ca-pem, tls-hello-share, tls-group-with-share, tls-group-supported, tls-client-groups-default, tls-sigalgs-wire, tls-key-kind-opt

// using namespace acr_net  (import acr_net)
// using namespace acr_tls_crypto  (import acr_tls_crypto)
// using namespace acr_tls_asn1  (import acr_tls_asn1)
// using namespace acr_tls_psk  (import acr_tls_psk)
// namespace res = result  (import result)
// namespace kem = crypto_mlkem  (import crypto_mlkem)

/// Record tuple preserves the exact transmitted header for AEAD additional data.
using TLSRecord = std::tuple<int64_t, std::string, std::string>;

/// Per-connection metadata: whether this side owes the peer a KeyUpdate, the negotiated suite (4865, 4866 or
/// 4867), the ALPN protocol ("" for none) and the authenticated peer leaf DER ("" when none was sent).
struct TLSMeta {
  bool update_owed;
  int64_t cipher;
  std::string alpn;
  std::string peer_cert;
};

[[nodiscard]] inline TLSMeta make_tlsmeta(bool update_owed, int64_t cipher, std::string alpn, std::string peer_cert) {
  return TLSMeta{std::move(update_owed), std::move(cipher), std::move(alpn), std::move(peer_cert)};
}

/// Client handshake profile: SNI, optional Ed25519 pin, CA bundle and whether it is enforced, offered
/// suites in preference order, offered ALPN protocols, the optional mTLS chain and signing key, the key
/// exchange groups to offer shares for (preference order), and the explicit unauthenticated opt-in.
struct TLSClientCfg {
  std::string sni;
  std::string pin;
  std::string ca_pem;
  bool require_ca;
  std::vector<int64_t> ciphers;
  std::vector<std::string> alpn;
  std::vector<std::string> cert_chain;
  std::string key;
  AlSym key_kind;
  std::vector<int64_t> groups;
  bool insecure;
};

[[nodiscard]] inline TLSClientCfg make_tlsclientcfg(std::string sni, std::string pin, std::string ca_pem, bool require_ca, std::vector<int64_t> ciphers, std::vector<std::string> alpn, std::vector<std::string> cert_chain, std::string key, AlSym key_kind, std::vector<int64_t> groups, bool insecure) {
  return TLSClientCfg{std::move(sni), std::move(pin), std::move(ca_pem), std::move(require_ca), std::move(ciphers), std::move(alpn), std::move(cert_chain), std::move(key), std::move(key_kind), std::move(groups), std::move(insecure)};
}

/// Parsed ClientHello: X25519 share ("" when absent), legacy session ID, supported offered suites in
/// client order, offered ALPN protocols, the raw signature_algorithms extension, the X25519MLKEM768 share
/// ("" when absent) and the supported_groups vector.
using TLSHello = std::tuple<std::string, std::string, std::vector<int64_t>, std::vector<std::string>, std::string, std::string, std::string>;

/// One reassembled handshake message, unconsumed data, and the next record sequence number.
using TLSHandshake = std::tuple<std::string, std::string, Word64>;

/// Post-handshake reassembly result: complete messages, held fragments, bytes held, full length or -1.
using TLSPostHs = std::tuple<std::vector<std::string>, std::vector<std::string>, int64_t, int64_t>;

/// Empty mailbox marker for an HTTPS worker actor monitored by https-reaper.
struct HttpsWorkerUnused {};

using HttpsWorkerMsg = std::variant<HttpsWorkerUnused>;

/// Reaper commands for the legacy HTTPS accept loop: 'stop, (list 'accept fd), or (list 'closed worker-pid).
using TlsHttpsReaperMsg = AlVal /* AlSym | std::vector<AlVal> */;

/// Incremental HTTP message reader: reversed chunks, byte count, last three bytes, header end (-1 until
/// seen) and message length (-1 unknown, -2 without Content-Length, else header end plus Content-Length).
struct HttpAcc {
  std::vector<std::string> chunks;
  int64_t total;
  std::string tail;
  int64_t body_start;
  int64_t want;
};

[[nodiscard]] inline HttpAcc make_httpacc(std::vector<std::string> chunks, int64_t total, std::string tail, int64_t body_start, int64_t want) {
  return HttpAcc{std::move(chunks), std::move(total), std::move(tail), std::move(body_start), std::move(want)};
}

/// Request record passed to legacy HTTPS handlers (headers are not exposed by this profile).
using TlsHttpReq = AlMap /* record {:body: std::string, :method: std::string, :path: std::string, :query: std::string} */;

/// Response record accepted by build-http-resp; invalid status or header values still fail closed to 500.
using TlsHttpResp = AlMap /* record {:body?: std::string, :content-type?: std::string, :status?: AlVal} open */;

struct TLSMeta;
struct TLSClientCfg;
struct HttpAcc;
[[nodiscard]] bool i64_member(int64_t x, std::vector<int64_t> xs);
[[nodiscard]] bool tls_sigalgs_ok(std::string body);
[[nodiscard]] std::string tls_sigalgs_wire();
[[nodiscard]] bool tls_ch_psk_valid(std::string ch, std::unordered_map<int64_t, std::string> ext);
[[nodiscard]] std::string tls_build_ee(std::string alpn);
[[nodiscard]] std::string tls_build_cert(std::vector<std::string> ders);
[[nodiscard]] std::string tls_build_cert_request();
[[nodiscard]] std::vector<int64_t> tls_client_groups_default();
[[nodiscard]] std::optional<std::string> tls_ee_alpn(std::unordered_map<int64_t, std::string> ext, std::vector<std::string> offered);
[[nodiscard]] std::optional<std::string> tls_parse_cert_request(std::string msg);
[[nodiscard]] bool tls_empty_cert_msg(std::string msg);
[[nodiscard]] bool http_digits_ok(std::string s, int64_t i);
[[nodiscard]] int64_t find_http_body_start(std::string resp, int64_t i);
[[nodiscard]] int64_t parse_http_content_length(std::string hdrs, int64_t i, int64_t end, int64_t found);
[[nodiscard]] bool https_wire_atom_p(std::string s);

/// Format a decimal length or HTTP status on the wire.
[[nodiscard]] std::string number_to_string(int64_t n) {
  return al_str(n);
}

/// Build one record header, shared by framing and AEAD.
[[nodiscard]] std::string tls_header(int64_t ct, int64_t n) {
  return al_cat(al_bytes_byte(ct), al_bytes_byte(int64_t{3}), al_bytes_byte(int64_t{3}), bytes_u16_be(n));
}

/// Frame a nonempty TLSPlaintext record, or return nil if its length is out of range.
[[nodiscard]] std::optional<std::string> tls_plain_record(int64_t ct, std::string body) {
  const auto n = al_len(body);
  if ((n > int64_t{0}) && (n <= int64_t{16384})) {
    return al_cat(tls_header(ct, n), body);
  } else {
    return std::nullopt;
  }
}

/// Write a bounded nonempty TLSPlaintext record.
// effects: !io
[[nodiscard]] std::optional<int64_t> tls_write_record(int64_t fd, int64_t ct, std::string body) {
  const auto wire = tls_plain_record(ct, body);
  if (al_is_null(wire)) {
    return std::nullopt;
  } else {
    return acr_tcp_write(fd, wire, int64_t{10000});
  }
}

/// Leave the final sequence number unused, so a direction that reaches it fails closed instead of wrapping.
[[nodiscard]] bool tls_seq_ok(Word64 seq) {
  return (!((word64_hi(seq) == int64_t{4294967295LL}) && (word64_lo(seq) == int64_t{4294967295LL})));
}

/// Advance one record after checking the sequence is not exhausted.
[[nodiscard]] Word64 tls_seq_next(Word64 seq) {
  return word64_add(seq, make_word64(int64_t{0}, int64_t{1}));
}

/// The first record at each encryption level uses the all-zero sequence number.
[[nodiscard]] Word64 tls_seq_zero() {
  return make_word64(int64_t{0}, int64_t{0});
}

/// XOR the 96-bit IV with four zero bytes followed by the network-order sequence number.
[[nodiscard]] std::string tls_nonce(std::string iv, Word64 seq) {
  return bytes_xor(iv, al_cat(al_bytes_u32(int64_t{0}), word64_be(seq)));
}

/// Convert a caller timeout into an absolute sys-time-ns deadline (-1 waits forever, capped at one day).
// effects: !io
[[nodiscard]] int64_t tls_deadline(int64_t timeout_ms) {
  if (timeout_ms < int64_t{0}) {
    return int64_t{-1};
  } else {
    return al_fx_add(al_sys_time_ns(), al_fx_mul(((timeout_ms > int64_t{86400000}) ? int64_t{86400000} : timeout_ms), int64_t{1000000}));
  }
}

/// Milliseconds left before deadline for one socket wait: -1 forever, 0 once expired (a non-blocking
/// attempt that only consumes bytes already received), otherwise at least 1.
// effects: !io
[[nodiscard]] int64_t tls_ms_left(int64_t deadline) {
  if (deadline < int64_t{0}) {
    return int64_t{-1};
  } else {
    const auto left = al_fx_sub(deadline, al_sys_time_ns());
    if (left <= int64_t{0}) {
      return int64_t{0};
    } else {
      return al_fx_add(al_fx_div(left, int64_t{1000000}), int64_t{1});
    }
  }
}

/// Collect exact bytes without repeatedly copying partial reads. Every wait shares one deadline, so a
/// peer that trickles bytes cannot keep the read alive past it.
// local
// effects: !io
[[nodiscard]] std::optional<std::string> tcp_read_exact_loop(int64_t fd, int64_t remaining, int64_t deadline, std::vector<std::string> acc) {
  if (remaining <= int64_t{0}) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    const auto chunk = acr_tcp_read(fd, remaining, tls_ms_left(deadline));
    if (al_is_null(chunk) || al_equal(chunk, "")) {
      return std::nullopt;
    } else {
      return tcp_read_exact_loop(
        fd,
        al_fx_sub(remaining, al_len(chunk)),
        deadline,
        al_cons(chunk, acc)
      );
    }
  }
}

/// Check the framing bounds before allocating or reading an untrusted record body.
[[nodiscard]] bool tls_record_header_ok(std::string hdr) {
  if (!(al_len(hdr) == int64_t{5})) {
    return false;
  } else {
    const auto ct = al_at_c<0>(hdr);
    const auto n = u16_be_at(hdr, int64_t{3});
    if (ct == int64_t{20}) {
      return (n == int64_t{1});
    } else if (ct == int64_t{21}) {
      return (n == int64_t{2});
    } else if (ct == int64_t{22}) {
      return ((n > int64_t{0}) && (n <= int64_t{16384}));
    } else if (ct == int64_t{23}) {
      return ((u16_be_at(hdr, int64_t{1}) == int64_t{771}) &&
        (n >= int64_t{17}) &&
        (n <= int64_t{16640}));
    } else {
      return false;
    }
  }
}

/// Read exactly one bounded record before deadline, retaining the original five header bytes.
// effects: !io
[[nodiscard]] std::optional<TLSRecord> tls_read_record(int64_t fd, int64_t deadline) {
  const auto hdr = tcp_read_exact_loop(fd, int64_t{5}, deadline, {});
  if (al_is_null(hdr) || (!tls_record_header_ok((*hdr)))) {
    return std::nullopt;
  } else {
    const auto body = tcp_read_exact_loop(fd, u16_be_at(hdr, int64_t{3}), deadline, {});
    if (al_is_null(body)) {
      return std::nullopt;
    } else {
      return std::vector<AlVal>{al_at_c<0>(hdr), hdr, body};
    }
  }
}

/// Search only the padding suffix for the nonzero inner type; all-zero inner records are invalid.
[[nodiscard]] std::optional<std::pair<int64_t, std::string>> tls_strip_inner(std::string inner, int64_t i) {
  if (i < int64_t{0}) {
    return std::nullopt;
  } else {
    const auto ct = al_at(inner, i);
    if (ct == int64_t{0}) {
      return tls_strip_inner(inner, al_fx_sub(i, int64_t{1}));
    } else if ((i > int64_t{16384}) || ((!(ct == int64_t{23})) && (i == int64_t{0}))) {
      return std::nullopt;
    } else if ((ct == int64_t{21}) || (ct == int64_t{22}) || (ct == int64_t{23})) {
      return al_cons(ct, al_sub(inner, int64_t{0}, i));
    } else {
      return std::nullopt;
    }
  }
}

/// Drop exactly the compatibility-mode CCS defined by RFC 8446, during the handshake only.
[[nodiscard]] bool tls_dummy_ccs(TLSRecord rec) {
  return ((al_at_c<0>(rec) == int64_t{20}) && (al_at_c<0>(al_at_c<2>(rec)) == int64_t{1}));
}

/// Match a handshake type against an expectation; 1311 admits CertificateRequest (13) or Certificate (11).
[[nodiscard]] bool tls_hs_type_ok(int64_t got, int64_t want) {
  return ((got == want) ||
    ((want == int64_t{1311}) && ((got == int64_t{13}) || (got == int64_t{11}))));
}

/// Bound an outgoing record to at most 16 KiB of source bytes.
[[nodiscard]] int64_t tls_chunk_end(std::string data, int64_t off) {
  const auto end = al_fx_add(off, int64_t{16384});
  if (end < al_len(data)) {
    return end;
  } else {
    return al_len(data);
  }
}

/// Close an unsuccessful handshake exactly once and return failure to its owner.
// effects: !io
template <typename R = AlVal>
[[nodiscard]] std::optional<R> tls_abort(int64_t fd) {
  (void)(acr_tcp_close(fd));
  return std::nullopt;
}

/// Encode u16 identifiers in order.
// local
[[nodiscard]] std::string tls_u16_list(std::vector<int64_t> ids, std::vector<std::string> acc) {
  if (al_list_empty(ids)) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    return tls_u16_list(al_tail(ids), al_cons(bytes_u16_be(al_head(ids)), acc));
  }
}

/// A comma-separated ALPN option is "" (no ALPN) or names of 1..255 bytes with no empty entries.
[[nodiscard]] bool tls_alpn_csv_ok(std::string s, int64_t off) {
  return ((al_len(s) == int64_t{0}) ||
    al_truthy([&]() -> AlVal {
      const auto comma = al_bytes_find_byte(s, off, int64_t{44});
      const auto stop = al_if((comma < int64_t{0}), [&]() { return al_len(s); }, [&]() { return comma; });
      const auto n = al_fx_sub(stop, off);
      return al_and(
        (n > int64_t{0}),
        [&]() -> AlVal {
          return al_and(
            (n <= int64_t{255}),
            [&]() -> AlVal {
              return ((comma < int64_t{0}) || tls_alpn_csv_ok(s, al_fx_add(comma, int64_t{1})));
            }
          );
        }
      );
    }()));
}

/// Split a validated comma-separated ALPN option into protocol names in order.
[[nodiscard]] std::vector<std::string> tls_alpn_csv(std::string s, int64_t off, std::vector<std::string> acc) {
  if (al_len(s) == int64_t{0}) {
    return {};
  } else {
    const auto comma = al_bytes_find_byte(s, off, int64_t{44});
    if (comma < int64_t{0}) {
      return al_reverse(al_cons(al_sub(s, off, al_len(s)), acc));
    } else {
      return tls_alpn_csv(s, al_fx_add(comma, int64_t{1}), al_cons(al_sub(s, off, comma), acc));
    }
  }
}

/// RFC 7301 ProtocolNameList body: each name as a u8 length and its bytes.
[[nodiscard]] std::string tls_alpn_wire(std::vector<std::string> names, std::vector<std::string> acc) {
  if (al_list_empty(names)) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    return tls_alpn_wire(
      al_tail(names),
      al_cons(al_cat(al_bytes_byte(al_len(al_head(names))), al_head(names)), acc)
    );
  }
}

/// The application_layer_protocol_negotiation extension (type 16) for names, or "" when names is empty.
// local
[[nodiscard]] std::string tls_alpn_ext(std::vector<std::string> names) {
  if (al_list_empty(names)) {
    return "";
  } else {
    const auto body = tls_alpn_wire(names, {});
    return al_cat(bytes_u16_be(int64_t{16}), bytes_u16_be(al_fx_add(int64_t{2}, al_len(body))), bytes_u16_be(al_len(body)), body);
  }
}

/// Decode ProtocolNameList entries in s[off..end); nil when a name is empty or overruns the vector.
// local
[[nodiscard]] std::optional<std::vector<std::string>> tls_alpn_names(std::string s, int64_t off, int64_t end, std::vector<std::string> acc) {
  if (off == end) {
    return al_reverse(acc);
  } else {
    const auto n = al_at(s, off);
    const auto next = al_fx_add(al_fx_add(off, int64_t{1}), n);
    if ((n == int64_t{0}) || (next > end)) {
      return std::nullopt;
    } else {
      return tls_alpn_names(s, next, end, al_cons(al_sub(s, al_fx_add(off, int64_t{1}), next), acc));
    }
  }
}

/// Decode an ALPN extension body: a u16-length vector covering the body with at least one name, else nil.
[[nodiscard]] std::optional<std::vector<std::string>> tls_alpn_parse(std::string body) {
  const auto n = al_len(body);
  if ((n < int64_t{3}) || (!(u16_be_at(body, int64_t{0}) == al_fx_sub(n, int64_t{2})))) {
    return std::nullopt;
  } else {
    return tls_alpn_names(body, int64_t{2}, n, {});
  }
}

/// Exact string membership.
// local
[[nodiscard]] bool str_member(std::string x, std::vector<std::string> xs) {
  return ((!al_list_empty(xs)) && (al_equal(x, al_head(xs)) || str_member(x, al_tail(xs))));
}

/// RFC 7301 server selection: the first server protocol the client also offered, else "".
[[nodiscard]] std::string tls_alpn_select(std::vector<std::string> server, std::vector<std::string> client) {
  if (al_list_empty(server)) {
    return "";
  } else if (str_member(al_head(server), client)) {
    return al_head(server);
  } else {
    return tls_alpn_select(al_tail(server), client);
  }
}

/// KeyShareEntry vector body for (group . key_exchange) shares in order.
// local
[[nodiscard]] std::string tls_share_entries(std::vector<std::pair<int64_t, std::string>> shares, std::vector<std::string> acc) {
  if (al_list_empty(shares)) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    const auto e = al_head(shares);
    return tls_share_entries(
      al_tail(shares),
      al_cons(al_cat(bytes_u16_be(al_head(e)), bytes_u16_be(al_len(al_tail(e))), al_tail(e)), acc)
    );
  }
}

/// Group identifiers of shares, in order.
// local
[[nodiscard]] std::vector<int64_t> tls_share_groups(std::vector<std::pair<int64_t, std::string>> shares, std::vector<int64_t> acc) {
  if (al_list_empty(shares)) {
    return al_reverse(acc);
  } else {
    return tls_share_groups(al_tail(shares), al_cons(al_head(al_head(shares)), acc));
  }
}

/// Build ClientHello offering ciphers in preference order, one key share per offered group (supported_groups
/// lists exactly those groups, so a server never needs a retry) and ALPN names, omitting RFC 6066 SNI for
/// empty or IP-literal hosts.
[[nodiscard]] std::string tls_build_client_hello(std::string random, std::vector<std::pair<int64_t, std::string>> shares, std::string sni_host, std::vector<int64_t> cipher_ids, std::vector<std::string> alpn) {
  const auto ciphers = al_cat(bytes_u16_be(al_fx_mul(int64_t{2}, al_len(cipher_ids))), tls_u16_list(cipher_ids, {}));
  const auto comp = al_cat(al_bytes_byte(int64_t{1}), al_bytes_byte(int64_t{0}));
  const auto ext_ver = al_cat(bytes_u16_be(int64_t{43}), bytes_u16_be(int64_t{3}), al_bytes_byte(int64_t{2}), al_bytes_byte(int64_t{3}), al_bytes_byte(int64_t{4}));
  const auto gids = tls_u16_list(tls_share_groups(shares, {}), {});
  const auto ext_grp = al_cat(bytes_u16_be(int64_t{10}), bytes_u16_be(al_fx_add(int64_t{2}, al_len(gids))), bytes_u16_be(al_len(gids)), gids);
  const auto ext_sig = al_cat(bytes_u16_be(int64_t{13}), bytes_u16_be(int64_t{14}), bytes_u16_be(int64_t{12}), tls_sigalgs_wire());
  const auto ke = tls_share_entries(shares, {});
  const auto ext_ks = al_cat(bytes_u16_be(int64_t{51}), bytes_u16_be(al_fx_add(int64_t{2}, al_len(ke))), bytes_u16_be(al_len(ke)), ke);
  const auto ext_sni = [&]() -> AlVal {
    if ((al_len(sni_host) == int64_t{0}) || al_truthy(hostname_ip_literal(sni_host))) {
      return "";
    } else {
      const auto sni_e = al_cat(al_bytes_byte(int64_t{0}), bytes_u16_be(al_len(sni_host)), sni_host);
      return al_cat(bytes_u16_be(int64_t{0}), bytes_u16_be(al_fx_add(int64_t{2}, al_len(sni_e))), bytes_u16_be(al_len(sni_e)), sni_e);
    }
  }();
  const auto exts = al_cat(ext_sni, ext_ver, ext_grp, ext_sig, ext_ks, tls_alpn_ext(alpn));
  const auto ch_body = al_cat(al_bytes_byte(int64_t{3}), al_bytes_byte(int64_t{3}), random, al_bytes_byte(int64_t{0}), ciphers, comp, bytes_u16_be(al_len(exts)), exts);
  return al_cat(al_bytes_byte(int64_t{1}), bytes_u24_be(al_len(ch_body)), ch_body);
}

/// Build ServerHello selecting cipher, group/share and optional pre_shared_key index (psk-idx < 0 omits ext 41).
[[nodiscard]] std::string tls_build_server_hello_psk(std::string random, int64_t group, std::string share, std::string session_id, int64_t cipher, int64_t psk_idx) {
  const auto ext_ver = al_cat(bytes_u16_be(int64_t{43}), bytes_u16_be(int64_t{2}), al_bytes_byte(int64_t{3}), al_bytes_byte(int64_t{4}));
  const auto ext_ks = al_cat(bytes_u16_be(int64_t{51}), bytes_u16_be(al_fx_add(int64_t{4}, al_len(share))), bytes_u16_be(group), bytes_u16_be(al_len(share)), share);
  const auto ext_psk = al_if((psk_idx < int64_t{0}), [&]() { return ""; }, [&]() { return al_cat(bytes_u16_be(int64_t{41}), bytes_u16_be(int64_t{2}), bytes_u16_be(psk_idx)); });
  const auto exts = al_cat(ext_ver, ext_ks, ext_psk);
  const auto sh_body = al_cat(al_bytes_byte(int64_t{3}), al_bytes_byte(int64_t{3}), random, al_bytes_byte(al_len(session_id)), session_id, bytes_u16_be(cipher), al_bytes_byte(int64_t{0}), bytes_u16_be(al_len(exts)), exts);
  return al_cat(al_bytes_byte(int64_t{2}), bytes_u24_be(al_len(sh_body)), sh_body);
}

/// Build ServerHello selecting cipher and answering with this server's share for group (no PSK).
[[nodiscard]] std::string tls_build_server_hello(std::string random, int64_t group, std::string share, std::string session_id, int64_t cipher) {
  return tls_build_server_hello_psk(random, group, share, session_id, cipher, int64_t{-1});
}

/// Parse a vector of TLS extensions into a duplicate-free map of its raw contents.
// local
[[nodiscard]] std::optional<std::unordered_map<int64_t, std::string>> tls_extensions(std::string s, int64_t off, int64_t end, std::unordered_map<int64_t, std::string> out) {
  if (off == end) {
    return out;
  } else if (al_fx_add(off, int64_t{4}) > end) {
    return std::nullopt;
  } else {
    const auto tag = u16_be_at(s, off);
    const auto start = al_fx_add(off, int64_t{4});
    const auto next = al_fx_add(start, u16_be_at(s, al_fx_add(off, int64_t{2})));
    if ((next > end) || al_has(out, tag)) {
      return std::nullopt;
    } else {
      return tls_extensions(s, next, end, al_put(out, tag, al_sub(s, start, next)));
    }
  }
}

/// Read the extension vector only when it consumes the remainder of the enclosing message.
[[nodiscard]] std::optional<std::unordered_map<int64_t, std::string>> tls_ext_at(std::string s, int64_t off) {
  const auto start = al_fx_add(off, int64_t{2});
  if ((start > al_len(s)) || (!(u16_be_at(s, off) == al_fx_sub(al_len(s), start)))) {
    return std::nullopt;
  } else {
    return tls_extensions(s, start, al_len(s), {});
  }
}

/// Scan aligned big-endian identifiers in a vector that has already been bounds checked.
// local
[[nodiscard]] bool tls_u16_member(std::string s, int64_t off, int64_t end, int64_t code) {
  return ((off < end) &&
    ((u16_be_at(s, off) == code) || tls_u16_member(s, al_fx_add(off, int64_t{2}), end, code)));
}

/// Validate a one- or two-byte length prefixed vector of identifiers and check membership.
[[nodiscard]] bool tls_id_offered(std::string wire, int64_t prefix, int64_t id) {
  const auto n = al_len(wire);
  return ((n >= al_fx_add(prefix, int64_t{2})) &&
    ((al_fx_sub(n, prefix) & int64_t{1}) == int64_t{0}) &&
    (al_if((prefix == int64_t{1}), [&]() { return al_at_c<0>(wire); }, [&]() { return u16_be_at(wire, int64_t{0}); }) == al_fx_sub(n, prefix)) &&
    tls_u16_member(wire, prefix, n, id));
}

/// Select correctly sized X25519 (32 B) and X25519MLKEM768 (1216 B) shares, as (x25519 . hybrid) with ""
/// for an absent one, only after validating the entire key_share vector; a duplicate group, an empty entry
/// or a wrongly sized known share rejects the hello. Missing shares lead to HelloRetryRequest.
// local
[[nodiscard]] std::optional<std::pair<std::string, std::string>> tls_ch_share(std::string s, int64_t off, std::string xs, std::string hs, std::unordered_map<int64_t, bool> seen) {
  const auto end = al_len(s);
  const auto start = al_fx_add(off, int64_t{4});
  if (off == end) {
    return al_cons(xs, hs);
  } else if (start > end) {
    return std::nullopt;
  } else {
    const auto group = u16_be_at(s, off);
    const auto n = u16_be_at(s, al_fx_add(off, int64_t{2}));
    const auto next = al_fx_add(start, n);
    if ((next > end) ||
      (n == int64_t{0}) ||
      al_has(seen, group) ||
      ((group == int64_t{29}) && (!(n == int64_t{32}))) ||
      ((group == int64_t{4588}) && (!(n == int64_t{1216})))) {
      return std::nullopt;
    } else {
      return tls_ch_share(
        s,
        next,
        ((group == int64_t{29}) ? al_str(al_sub(s, start, next)) : al_str(xs)),
        ((group == int64_t{4588}) ? al_str(al_sub(s, start, next)) : al_str(hs)),
        al_put(seen, group, true)
      );
    }
  }
}

/// Collect the supported suites (0x1301 AES-128-GCM, 0x1302 AES-256-GCM, 0x1303 ChaCha20-Poly1305) in client order.
// local
[[nodiscard]] std::vector<int64_t> tls_supported_suites(std::string s, int64_t off, int64_t end, std::vector<int64_t> acc) {
  if (off >= end) {
    return al_reverse(acc);
  } else {
    const auto id = u16_be_at(s, off);
    return tls_supported_suites(
      s,
      al_fx_add(off, int64_t{2}),
      end,
      al_if(((id >= int64_t{4865}) && (id <= int64_t{4867}) && (!(i64_member(id, acc)))), [&]() { return al_cons(id, acc); }, [&]() { return acc; })
    );
  }
}

/// Fixnum membership.
[[nodiscard]] bool i64_member(int64_t x, std::vector<int64_t> xs) {
  return ((!al_list_empty(xs)) && ((x == al_head(xs)) || i64_member(x, al_tail(xs))));
}

/// Parse the TLS 1.3 ClientHello profile and retain its compatibility-mode session ID. supported_groups must
/// list X25519 or X25519MLKEM768; a share is "" when its group has no key share (the server may retry).
/// A present but malformed ALPN extension, or a signature_algorithms list that is not a well-formed
/// vector, rejects the hello; the caller checks the offered schemes against its key.
[[nodiscard]] std::optional<TLSHello> tls_parse_client_hello(std::string ch) {
  if ((al_len(ch) < int64_t{45}) || (!(u16_be_at(ch, int64_t{4}) == int64_t{771}))) {
    return std::nullopt;
  } else {
    const auto sid_len = al_at_c<38>(ch);
    const auto off = al_fx_add(int64_t{39}, sid_len);
    const auto cs_start = al_fx_add(off, int64_t{2});
    if ((sid_len > int64_t{32}) || (cs_start > al_len(ch))) {
      return std::nullopt;
    } else {
      const auto cs_len = u16_be_at(ch, off);
      const auto cm = al_fx_add(cs_start, cs_len);
      const auto suites = al_if((cm > al_len(ch)), [&]() { return nullptr; }, [&]() { return tls_supported_suites(ch, cs_start, cm, {}); });
      if ((cs_len < int64_t{2}) ||
        ((cs_len & int64_t{1}) == int64_t{1}) ||
        (al_fx_add(cm, int64_t{4}) > al_len(ch)) ||
        al_list_empty(suites) ||
        (!(u16_be_at(ch, cm) == int64_t{256}))) {
        return std::nullopt;
      } else {
        const auto ext = tls_ext_at(ch, al_fx_add(cm, int64_t{2}));
        if (al_is_null(ext) ||
          (!(tls_id_offered(
            al_narrow<std::string>(al_map_get_or(ext, int64_t{43}, "")),
            int64_t{1},
            int64_t{772}
          ))) ||
          (!(tls_id_offered(
              al_narrow<std::string>(al_map_get_or(ext, int64_t{10}, "")),
              int64_t{2},
              int64_t{29}
            ) ||
            tls_id_offered(
              al_narrow<std::string>(al_map_get_or(ext, int64_t{10}, "")),
              int64_t{2},
              int64_t{4588}
            ))) ||
          (!(tls_sigalgs_ok(al_narrow<std::string>(al_map_get_or(ext, int64_t{13}, ""))))) ||
          (!(tls_ch_psk_valid(ch, (*ext))))) {
          return std::nullopt;
        } else {
          const auto shares = al_map_get_or(ext, int64_t{51}, "");
          const auto pub = [&]() -> AlVal {
            if ((al_len(shares) >= int64_t{2}) &&
              (u16_be_at(shares, int64_t{0}) == al_fx_sub(al_len(shares), int64_t{2}))) {
              return tls_ch_share(shares, int64_t{2}, "", "", {});
            } else {
              return nullptr;
            }
          }();
          const auto alpn = al_if(al_has(ext, int64_t{16}), [&]() { return tls_alpn_parse(al_narrow<std::string>(al_get(ext, int64_t{16}))); }, [&]() { return nullptr; });
          if (al_is_null(pub) || (al_has(ext, int64_t{16}) && al_list_empty(alpn))) {
            return std::nullopt;
          } else {
            return std::vector<AlVal>{
              al_head(pub),
              al_sub(ch, int64_t{39}, off),
              suites,
              alpn,
              al_get(ext, int64_t{13}),
              al_tail(pub),
              al_get(ext, int64_t{10}),
            };
          }
        }
      }
    }
  }
}

/// A signature_algorithms body: a u16-length vector of at least one u16 scheme covering the body.
// local
[[nodiscard]] bool tls_sigalgs_ok(std::string body) {
  const auto n = al_len(body);
  return ((n >= int64_t{4}) &&
    ((n & int64_t{1}) == int64_t{0}) &&
    (u16_be_at(body, int64_t{0}) == al_fx_sub(n, int64_t{2})));
}

/// The TLS 1.3 SignatureScheme this endpoint uses for a key kind: ecdsa_secp256r1_sha256, ed25519, or
/// mldsa44 / mldsa65 / mldsa87 (0x0904 / 0x0905 / 0x0906, draft-ietf-tls-mldsa).
[[nodiscard]] int64_t tls_key_scheme(AlSym kind) {
  if (al_eq(kind, al_sym("p256"))) {
    return int64_t{1027};
  } else if (al_eq(kind, al_sym("mldsa44"))) {
    return int64_t{2308};
  } else if (al_eq(kind, al_sym("mldsa65"))) {
    return int64_t{2309};
  } else if (al_eq(kind, al_sym("mldsa87"))) {
    return int64_t{2310};
  } else {
    return int64_t{2055};
  }
}

/// Verified SignatureSchemes in preference order: ed25519, ecdsa_secp256r1_sha256, rsa_pss_rsae_sha256 and
/// ML-DSA-44/65/87 (12 bytes), offered in ClientHello and CertificateRequest signature_algorithms.
[[nodiscard]] std::string tls_sigalgs_wire() {
  return al_cat(bytes_u16_be(int64_t{2055}), bytes_u16_be(int64_t{1027}), bytes_u16_be(int64_t{2052}), bytes_u16_be(int64_t{2308}), bytes_u16_be(int64_t{2309}), bytes_u16_be(int64_t{2310}));
}

/// Key kind named by a 'key-kind / 'client-key-kind option: ed25519, p256 or mldsa44/65/87; 'none otherwise.
[[nodiscard]] AlSym tls_key_kind_opt(std::string s) {
  if (al_equal(s, "ed25519")) {
    return al_sym("ed25519");
  } else if (al_equal(s, "p256")) {
    return al_sym("p256");
  } else if (al_equal(s, "mldsa44")) {
    return al_sym("mldsa44");
  } else if (al_equal(s, "mldsa65")) {
    return al_sym("mldsa65");
  } else if (al_equal(s, "mldsa87")) {
    return al_sym("mldsa87");
  } else {
    return al_sym("none");
  }
}

/// RFC 8446 §4.1.3 HelloRetryRequest magic random value (SHA-256 of "HelloRetryRequest").
[[nodiscard]] std::string tls_hrr_random() {
  return al_bytes_concat(al_list(
    al_bytes_byte(int64_t{207}),
    al_bytes_byte(int64_t{33}),
    al_bytes_byte(int64_t{173}),
    al_bytes_byte(int64_t{116}),
    al_bytes_byte(int64_t{229}),
    al_bytes_byte(int64_t{154}),
    al_bytes_byte(int64_t{97}),
    al_bytes_byte(int64_t{17}),
    al_bytes_byte(int64_t{190}),
    al_bytes_byte(int64_t{29}),
    al_bytes_byte(int64_t{140}),
    al_bytes_byte(int64_t{2}),
    al_bytes_byte(int64_t{30}),
    al_bytes_byte(int64_t{101}),
    al_bytes_byte(int64_t{184}),
    al_bytes_byte(int64_t{145}),
    al_bytes_byte(int64_t{194}),
    al_bytes_byte(int64_t{162}),
    al_bytes_byte(int64_t{17}),
    al_bytes_byte(int64_t{22}),
    al_bytes_byte(int64_t{122}),
    al_bytes_byte(int64_t{187}),
    al_bytes_byte(int64_t{140}),
    al_bytes_byte(int64_t{94}),
    al_bytes_byte(int64_t{7}),
    al_bytes_byte(int64_t{158}),
    al_bytes_byte(int64_t{9}),
    al_bytes_byte(int64_t{226}),
    al_bytes_byte(int64_t{200}),
    al_bytes_byte(int64_t{168}),
    al_bytes_byte(int64_t{51}),
    al_bytes_byte(int64_t{156})
  ));
}

/// Build a HelloRetryRequest (RFC 8446 4.1.4) that selects group and echoes the legacy session ID.
/// Its random is the fixed SHA-256("HelloRetryRequest") value that marks a retry.
/// The suite is the one the ServerHello will repeat.
[[nodiscard]] std::string tls_build_hrr(std::string session_id, int64_t cipher, int64_t group) {
  const auto exts = al_cat(bytes_u16_be(int64_t{43}), bytes_u16_be(int64_t{2}), bytes_u16_be(int64_t{772}), bytes_u16_be(int64_t{51}), bytes_u16_be(int64_t{2}), bytes_u16_be(group));
  const auto body = al_cat(bytes_u16_be(int64_t{771}), tls_hrr_random(), al_bytes_byte(al_len(session_id)), session_id, bytes_u16_be(cipher), al_bytes_byte(int64_t{0}), bytes_u16_be(al_len(exts)), exts);
  return al_cat(al_bytes_byte(int64_t{2}), bytes_u24_be(al_len(body)), body);
}

/// Reject ServerHello randoms carrying the HelloRetryRequest magic or TLS 1.2/1.1 downgrade sentinels.
// local
[[nodiscard]] bool tls_sh_random_ok(std::string sh) {
  const auto rand = al_sub(sh, int64_t{6}, int64_t{38});
  const auto tail8 = al_sub(sh, int64_t{30}, int64_t{38});
  return ((!(al_equal(rand, tls_hrr_random()))) &&
    (!(al_equal(tail8, al_cat("DOWNGRD", al_bytes_byte(int64_t{1}))))) &&
    (!(al_equal(tail8, al_cat("DOWNGRD", al_bytes_byte(int64_t{0}))))));
}

/// Reject malformed PSK offers even when resumption is disabled. A well-framed modes
/// extension need not offer DHE; that only makes its PSKs ineligible for selection.
// local
[[nodiscard]] bool tls_ch_psk_valid(std::string ch, std::unordered_map<int64_t, std::string> ext) {
  return ((!(al_has(ext, int64_t{41}))) ||
    al_truthy([&]() -> AlVal {
      const auto modes = al_map_get_or(ext, int64_t{45}, "");
      const auto n = al_len(modes);
      return al_and(
        (n >= int64_t{2}),
        [&]() -> AlVal {
          return al_and(
            (al_at_c<0>(modes) == al_fx_sub(n, int64_t{1})),
            [&]() -> AlVal {
              return al_and(
                tls_psk_check_last_ext(ch),
                [&]() -> AlVal {
                  return (!(al_is_null(tls_psk_parse_ch_ext(ch, al_get(ext, int64_t{41})))));
                }
              );
            }
          );
        }
      );
    }()));
}

/// Check whether a psk_key_exchange_modes (45) extension body offers mode 1 (psk_dhe_ke).
// local
[[nodiscard]] bool tls_kex_mode_dhe_loop(std::string s, int64_t i, int64_t end) {
  return ((i < end) &&
    ((al_at(s, i) == int64_t{1}) || tls_kex_mode_dhe_loop(s, al_fx_add(i, int64_t{1}), end)));
}

/// Extract (has-psk-dhe-ke . pre_shared_key-body) from a validated ClientHello; "" body means no PSK offered.
[[nodiscard]] std::pair<bool, std::string> tls_ch_psk_info(std::string ch) {
  const auto sid_len = al_at_c<38>(ch);
  const auto cs_off = al_fx_add(int64_t{39}, sid_len);
  const auto comp_off = al_fx_add(al_fx_add(cs_off, int64_t{2}), u16_be_at(ch, cs_off));
  const auto ext_off = al_fx_add(al_fx_add(comp_off, int64_t{1}), al_at(ch, comp_off));
  const auto ext = tls_ext_at(ch, ext_off);
  if (al_is_null(ext) || (!(al_has(ext, int64_t{41})))) {
    return std::pair<bool, std::string>{nullptr, ""};
  } else {
    const auto modes = al_map_get_or(ext, int64_t{45}, "");
    const auto mn = al_len(modes);
    const auto dhe_ok = ((mn >= int64_t{2}) &&
      (al_at_c<0>(modes) == al_fx_sub(mn, int64_t{1})) &&
      tls_kex_mode_dhe_loop(modes, int64_t{1}, mn));
    return std::pair<bool, std::string>{dhe_ok, al_get(ext, int64_t{41})};
  }
}

/// Require the offered TLS version, one of the offered suites and groups, and valid random; when psk-offered is
/// true, also accept pre_shared_key (41) selecting identity 0. Returns #(suite group server-share psk-selected).
[[nodiscard]] std::optional<std::tuple<int64_t, int64_t, std::string, bool>> tls_parse_server_hello_psk(std::string sh, std::vector<int64_t> offered, std::vector<int64_t> groups, bool psk_offered) {
  if ((al_len(sh) < int64_t{44}) ||
    (!(u16_be_at(sh, int64_t{4}) == int64_t{771})) ||
    (!(al_at_c<38>(sh) == int64_t{0})) ||
    (!(i64_member(u16_be_at(sh, int64_t{39}), offered))) ||
    (!(al_at_c<41>(sh) == int64_t{0})) ||
    (!tls_sh_random_ok(sh))) {
    return std::nullopt;
  } else {
    const auto ext = tls_ext_at(sh, int64_t{42});
    if (al_is_null(ext) ||
      (!(al_equal(al_map_get_or(ext, int64_t{43}, ""), bytes_u16_be(int64_t{772}))))) {
      return std::nullopt;
    } else {
      const auto n = al_len(ext);
      const auto has_psk = al_has(ext, int64_t{41});
      const auto psk_ok = al_and(
        psk_offered,
        [&]() -> AlVal {
          return al_and(
            has_psk,
            [&]() -> AlVal {
              return ((n == int64_t{3}) && al_equal(al_get(ext, int64_t{41}), bytes_u16_be(int64_t{0})));
            }
          );
        }
      );
      const auto full_ok = ((!al_truthy(has_psk)) && (n == int64_t{2}));
      const auto share = al_map_get_or(ext, int64_t{51}, "");
      const auto sn = al_len(share);
      const auto group = al_if((sn >= int64_t{4}), [&]() { return u16_be_at(share, int64_t{0}); }, [&]() { return int64_t{0}; });
      const auto want = ((group == int64_t{29}) ? int64_t{32} : int64_t{1120});
      if ((al_truthy(psk_ok) || al_truthy(full_ok)) &&
        (sn >= int64_t{4}) &&
        i64_member(group, groups) &&
        ((group == int64_t{29}) || (group == int64_t{4588})) &&
        (u16_be_at(share, int64_t{2}) == want) &&
        (sn == al_fx_add(int64_t{4}, want))) {
        return std::vector<AlVal>{
          u16_be_at(sh, int64_t{39}),
          group,
          al_sub(share, int64_t{4}, sn),
          psk_ok,
        };
      } else {
        return std::nullopt;
      }
    }
  }
}

/// Require the offered TLS version, one of the offered suites and groups, and valid random (no PSK).
[[nodiscard]] std::optional<std::tuple<int64_t, int64_t, std::string>> tls_parse_server_hello(std::string sh, std::vector<int64_t> offered, std::vector<int64_t> groups) {
  const auto r = tls_parse_server_hello_psk(sh, offered, groups, false);
  if (al_is_null(r)) {
    return std::nullopt;
  } else {
    return std::vector<AlVal>{al_at_c<0>(r), al_at_c<1>(r), al_at_c<2>(r)};
  }
}

/// Pack four big-endian 32-bit words, for fixed test vectors.
[[nodiscard]] std::string be_words(int64_t a, int64_t b, int64_t c, int64_t d) {
  return al_cat(bytes_u32_be(a), bytes_u32_be(b), bytes_u32_be(c), bytes_u32_be(d));
}

/// Client-side negotiation guards: EncryptedExtensions may only select one offered ALPN protocol, the
/// ServerHello suite must be one this client offered, and CertificateRequest/empty Certificate framing.
[[nodiscard]] bool tls_negotiation_self_check() {
  const auto h2 = tls_alpn_ext(std::vector<std::string>{"h2"});
  const auto h2_body = al_sub(h2, int64_t{4}, al_len(h2));
  const auto two = tls_alpn_ext(std::vector<std::string>{"h2", "http/1.1"});
  const auto two_body = al_sub(two, int64_t{4}, al_len(two));
  const auto sh = tls_build_server_hello(
    zero_bytes(int64_t{32}),
    int64_t{29},
    zero_bytes(int64_t{32}),
    "",
    int64_t{4865}
  );
  const auto cr = tls_build_cert_request();
  return (al_equal(tls_ee_alpn({}, {}), "") &&
    al_equal(tls_ee_alpn({}, std::vector<std::string>{"h2"}), "") &&
    al_equal(tls_ee_alpn(AlMap{{int64_t{16}, h2_body}}, std::vector<std::string>{"http/1.1", "h2"}), "h2") &&
    al_is_null(tls_ee_alpn(AlMap{{int64_t{16}, h2_body}}, std::vector<std::string>{"http/1.1"})) &&
    al_is_null(tls_ee_alpn(AlMap{{int64_t{16}, h2_body}}, {})) &&
    al_is_null(tls_ee_alpn(AlMap{{int64_t{16}, two_body}}, std::vector<std::string>{"h2", "http/1.1"})) &&
    al_is_null(tls_ee_alpn(AlMap{{int64_t{5}, ""}}, {})) &&
    (!(al_is_null(tls_parse_server_hello(
      sh,
      std::vector<int64_t>{int64_t{4867}, int64_t{4865}},
      std::vector<int64_t>{int64_t{29}}
    )))) &&
    al_is_null(tls_parse_server_hello(
      sh,
      std::vector<int64_t>{int64_t{4867}},
      std::vector<int64_t>{int64_t{29}}
    )) &&
    al_is_null(tls_parse_server_hello(
      sh,
      std::vector<int64_t>{int64_t{4867}, int64_t{4865}},
      std::vector<int64_t>{int64_t{4588}}
    )) &&
    al_equal(tls_parse_cert_request(cr), al_sub(cr, int64_t{11}, al_len(cr))) &&
    al_is_null(tls_parse_cert_request(al_cat(al_sub(cr, int64_t{0}, int64_t{4}), al_bytes_byte(int64_t{1}), al_sub(cr, int64_t{5}, al_len(cr))))) &&
    al_is_null(tls_parse_cert_request(al_cat(al_bytes_byte(int64_t{13}), bytes_u24_be(int64_t{3}), al_bytes_byte(int64_t{0}), bytes_u16_be(int64_t{0})))) &&
    tls_empty_cert_msg(tls_build_cert({})) &&
    (!tls_empty_cert_msg(tls_build_cert(std::vector<std::string>{"x"}))));
}

/// Frame one Certificate message around a fixed leaf DER and the given CertificateEntry extension vector.
// local
[[nodiscard]] std::string tls_cert_msg_fixture(std::string der, std::string ext) {
  const auto entry = al_cat(bytes_u24_be(al_len(der)), der, bytes_u16_be(al_len(ext)), ext);
  const auto body = al_cat(al_bytes_byte(int64_t{0}), bytes_u24_be(al_len(entry)), entry);
  return al_cat(al_bytes_byte(int64_t{11}), bytes_u24_be(al_len(body)), body);
}

/// A Certificate entry may not carry extensions this client never requested; an empty vector is accepted.
[[nodiscard]] bool tls_cert_msg_self_check() {
  const auto der = al_cat(al_bytes_byte(int64_t{48}), al_bytes_byte(int64_t{1}), al_bytes_byte(int64_t{0}));
  return (al_equal(tls_extract_leaf_cert(tls_cert_msg_fixture(der, "")), der) &&
    al_is_null(tls_extract_leaf_cert(tls_cert_msg_fixture(der, al_cat(bytes_u16_be(int64_t{18}), bytes_u16_be(int64_t{0}))))) &&
    al_is_null(tls_extract_cert_chain(tls_cert_msg_fixture(der, al_cat(bytes_u16_be(int64_t{5}), bytes_u16_be(int64_t{0}))))));
}

/// Prebuild the EncryptedExtensions message for every ALPN the server may select ("" included),
/// so a handshake reuses the cached bytes instead of rebuilding the same extension per connection.
// local
[[nodiscard]] std::vector<std::pair<std::string, std::string>> tls_ee_cache_loop(std::vector<std::string> names, std::vector<std::pair<std::string, std::string>> acc) {
  if (al_list_empty(names)) {
    return al_reverse(acc);
  } else {
    return tls_ee_cache_loop(
      al_tail(names),
      al_cons(al_cons(al_head(names), tls_build_ee(al_head(names))), acc)
    );
  }
}

/// Cache the no-ALPN message as well as the server's configured ALPN choices.
[[nodiscard]] std::vector<std::pair<std::string, std::string>> tls_ee_cache(std::vector<std::string> names) {
  return al_cons(al_cons("", tls_build_ee("")), tls_ee_cache_loop(names, {}));
}

/// Cached EncryptedExtensions for alpn, falling back to building it when the cache predates the
/// selection (never happens for configs built through acr-tls-server-cfg-opts, kept defensive).
[[nodiscard]] std::string tls_ee_cache_get(std::vector<std::pair<std::string, std::string>> cache, std::string alpn) {
  if (al_list_empty(cache)) {
    return tls_build_ee(alpn);
  } else if (al_equal(al_head(al_head(cache)), alpn)) {
    return al_tail(al_head(cache));
  } else {
    return tls_ee_cache_get(al_tail(cache), alpn);
  }
}

/// Build EncryptedExtensions carrying only the selected ALPN protocol, if any.
[[nodiscard]] std::string tls_build_ee(std::string alpn) {
  const auto exts = al_if(al_equal(alpn, ""), [&]() { return ""; }, [&]() { return tls_alpn_ext(std::vector<std::string>{alpn}); });
  const auto body = al_cat(bytes_u16_be(al_len(exts)), exts);
  return al_cat(al_bytes_byte(int64_t{8}), bytes_u24_be(al_len(body)), body);
}

/// CertificateEntry list for a leaf-first DER chain, each with an empty extension vector.
// local
[[nodiscard]] std::string tls_cert_entries(std::vector<std::string> ders, std::vector<std::string> acc) {
  if (al_list_empty(ders)) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    return tls_cert_entries(
      al_tail(ders),
      al_cons(al_cat(bytes_u24_be(al_len(al_head(ders))), al_head(ders), bytes_u16_be(int64_t{0})), acc)
    );
  }
}

/// Build a Certificate message with an empty request context; an empty chain is the mTLS "no certificate".
[[nodiscard]] std::string tls_build_cert(std::vector<std::string> ders) {
  const auto entries = tls_cert_entries(ders, {});
  const auto clist = al_cat(al_bytes_byte(int64_t{0}), bytes_u24_be(al_len(entries)), entries);
  return al_cat(al_bytes_byte(int64_t{11}), bytes_u24_be(al_len(clist)), clist);
}

/// CertificateRequest with an empty context and the schemes this server verifies (tls-sigalgs-wire).
[[nodiscard]] std::string tls_build_cert_request() {
  const auto algs = al_cat(bytes_u16_be(int64_t{12}), tls_sigalgs_wire());
  const auto exts = al_cat(bytes_u16_be(int64_t{13}), bytes_u16_be(al_len(algs)), algs);
  const auto body = al_cat(al_bytes_byte(int64_t{0}), bytes_u16_be(al_len(exts)), exts);
  return al_cat(al_bytes_byte(int64_t{13}), bytes_u24_be(al_len(body)), body);
}

/// Build Finished message.
[[nodiscard]] std::string tls_build_finished(std::string base_key, std::string th) {
  const auto verify = tls13_finished_verify(base_key, th);
  return al_cat(al_bytes_byte(int64_t{20}), bytes_u24_be(al_len(verify)), verify);
}

/// Default client profile: all three suites (ChaCha20-Poly1305, then AES-128-GCM, then AES-256-GCM), no ALPN,
/// no client certificate, and X25519MLKEM768 + X25519 key shares (tls-client-groups-default).
[[nodiscard]] TLSClientCfg tls_client_cfg(std::string sni, std::string pin, std::string ca_pem, bool require_ca) {
  return make_tlsclientcfg(
    sni,
    pin,
    ca_pem,
    require_ca,
    al_list(int64_t{4867}, int64_t{4865}, int64_t{4866}),
    nullptr,
    nullptr,
    "",
    al_sym("none"),
    tls_client_groups_default(),
    nullptr
  );
}

/// Default client key exchange: post-quantum X25519MLKEM768 first, then X25519, one share each, so PQ servers
/// negotiate the hybrid and X25519-only servers select the X25519 share with no HelloRetryRequest.
[[nodiscard]] std::vector<int64_t> tls_client_groups_default() {
  return std::vector<int64_t>{int64_t{4588}, int64_t{29}};
}

/// Parse a millisecond option: default when absent, -2 when it is not a plain decimal of at most 9 digits.
[[nodiscard]] int64_t tls_opt_ms(std::unordered_map<AlSym, std::string> opts, AlSym key, int64_t default_) {
  const auto s = al_map_get_or(opts, key, "");
  if (al_len(s) == int64_t{0}) {
    return default_;
  } else if ((al_len(s) > int64_t{9}) || (!(http_digits_ok(s, int64_t{0})))) {
    return int64_t{-2};
  } else {
    return decimal_at(s, int64_t{0}, int64_t{0});
  }
}

/// Read a PEM option that is inline text (contains "-----BEGIN ") or else a file path; "" stays "".
// local
// effects: !fs-ro
[[nodiscard]] std::string tls_load_pem_argument(std::string pem_or_path) {
  if (al_len(pem_or_path) == int64_t{0}) {
    return "";
  } else if (al_string_find(pem_or_path, "-----BEGIN ", int64_t{0}) >= int64_t{0}) {
    return pem_or_path;
  } else {
    return al_read_file(pem_or_path);
  }
}

/// Client suite option: "" offers all three (ChaCha20, AES-128-GCM, AES-256-GCM), "aes128gcm", "aes256gcm" or
/// "chacha20" offer one; nil if unknown.
[[nodiscard]] std::optional<std::vector<int64_t>> tls_client_suites(std::string s) {
  if (al_equal(s, "")) {
    return al_list(int64_t{4867}, int64_t{4865}, int64_t{4866});
  } else if (al_equal(s, "aes128gcm")) {
    return al_list(int64_t{4865});
  } else if (al_equal(s, "aes256gcm")) {
    return al_list(int64_t{4866});
  } else if (al_equal(s, "chacha20")) {
    return al_list(int64_t{4867});
  } else {
    return std::nullopt;
  }
}

/// Server suite option: 0 follows the client's order, else the only permitted suite; -1 if unknown.
[[nodiscard]] int64_t tls_server_suite(std::string s) {
  if (al_equal(s, "")) {
    return int64_t{0};
  } else if (al_equal(s, "aes128gcm")) {
    return int64_t{4865};
  } else if (al_equal(s, "aes256gcm")) {
    return int64_t{4866};
  } else if (al_equal(s, "chacha20")) {
    return int64_t{4867};
  } else {
    return int64_t{-1};
  }
}

/// TLS 1.3 NamedGroup x25519 (RFC 8446 4.2.7).
[[nodiscard]] int64_t tls_group_x25519() {
  return int64_t{29};
}

/// TLS 1.3 NamedGroup X25519MLKEM768 (0x11EC, draft-ietf-tls-ecdhe-mlkem): ML-KEM-768 then X25519.
[[nodiscard]] int64_t tls_group_hybrid() {
  return int64_t{4588};
}

/// Parse one comma-separated group name list from off ("x25519", "x25519mlkem768", case-insensitive) into ids.
// local
[[nodiscard]] std::optional<std::vector<int64_t>> tls_groups_csv(std::string s, int64_t off, std::vector<int64_t> acc) {
  const auto comma = al_bytes_find_byte(s, off, int64_t{44});
  const auto stop = al_if((comma < int64_t{0}), [&]() { return al_len(s); }, [&]() { return comma; });
  const auto name = bytes_ascii_downcase(al_sub(s, off, stop));
  const auto id = [&]() -> AlVal {
    if (al_equal(name, "x25519")) {
      return int64_t{29};
    } else if (al_equal(name, "x25519mlkem768")) {
      return int64_t{4588};
    } else {
      return int64_t{0};
    }
  }();
  if ((id == int64_t{0}) || i64_member(id, acc)) {
    return std::nullopt;
  } else if (comma < int64_t{0}) {
    return al_reverse(al_cons(id, acc));
  } else {
    return tls_groups_csv(s, al_fx_add(comma, int64_t{1}), al_cons(id, acc));
  }
}

/// Key exchange groups option in preference order: "" keeps default; nil for an unknown, empty or repeated name.
[[nodiscard]] std::optional<std::vector<int64_t>> tls_groups_opt(std::string s, std::vector<int64_t> default_) {
  if (al_equal(s, "")) {
    return default_;
  } else {
    return tls_groups_csv(s, int64_t{0}, {});
  }
}

/// X25519MLKEM768 client share ek (1184 B) || X25519 public key (32 B) from a 64-byte ML-KEM seed and the X25519
/// scalar; nil when either input is malformed.
[[nodiscard]] std::optional<std::string> tls_kem_client_share(std::string seed, std::string x_sk) {
  (void)(kem::x25519_mlkem768_client_share(seed, x_sk));
  if (false) {
    return share;
  }
  if (false) {
    return std::nullopt;
  }
  return std::nullopt;
}

/// Server side of X25519MLKEM768: (ct (1088 B) || X25519 public key . ss_mlkem768 || ss_x25519), or nil for a
/// malformed or non-canonical client ek or an all-zero X25519 secret.
[[nodiscard]] std::optional<std::pair<std::string, std::string>> tls_kem_server_encaps(std::string share, std::string m, std::string x_sk) {
  (void)(kem::x25519_mlkem768_server_encaps(share, m, x_sk));
  if (false) {
    return al_cons(kem::kemenc_ct(enc), kem::kemenc_ss(enc));
  }
  if (false) {
    return std::nullopt;
  }
  return std::nullopt;
}

/// Client side of X25519MLKEM768: the 64-byte combined secret from the 1120-byte server share, or nil for a
/// wrongly sized share or an all-zero X25519 secret (a bad ciphertext yields FO implicit rejection instead).
[[nodiscard]] std::optional<std::string> tls_kem_client_decaps(std::string seed, std::string x_sk, std::string share) {
  (void)(kem::x25519_mlkem768_client_decaps(seed, x_sk, share));
  if (false) {
    return ss;
  }
  if (false) {
    return std::nullopt;
  }
  return std::nullopt;
}

/// Saturate the 64-bit record count at the largest supported budget, avoiding fixnum overflow.
[[nodiscard]] int64_t tls_seq_count(Word64 seq) {
  if (word64_hi(seq) >= int64_t{16}) {
    return int64_t{68719476736LL};
  } else {
    return al_fx_add(al_fx_mul(word64_hi(seq), int64_t{4294967296LL}), word64_lo(seq));
  }
}

/// Conservative local RFC 8446 5.5 record budget, enforced in both sending and receiving directions: 2^23 records
/// for AES-GCM keys (16-byte AES-128, 33-byte tagged AES-256), 2^36 for ChaCha20-Poly1305.
[[nodiscard]] int64_t tls_record_limit(int64_t key_len, [[maybe_unused]] bool _rx) {
  if ((key_len == int64_t{16}) || (key_len == int64_t{33})) {
    return int64_t{8388608};
  } else {
    return int64_t{68719476736LL};
  }
}

/// Group option parsing, record budgets and one X25519MLKEM768 handshake share round trip with fixed seeds.
[[nodiscard]] bool tls_kex_self_check() {
  const auto seed = al_cat("alien-kex-seed", zero_bytes(int64_t{50}));
  const auto cx = al_cat(al_bytes_byte(int64_t{7}), zero_bytes(int64_t{31}));
  const auto sx = al_cat(al_bytes_byte(int64_t{9}), zero_bytes(int64_t{31}));
  const auto m = al_cat(al_bytes_byte(int64_t{3}), zero_bytes(int64_t{31}));
  const auto share = tls_kem_client_share(seed, cx);
  const auto enc = al_if(al_is_null(share), [&]() { return nullptr; }, [&]() { return tls_kem_server_encaps((*share), m, sx); });
  const auto ss = al_if(al_is_null(enc), [&]() { return nullptr; }, [&]() { return tls_kem_client_decaps(seed, cx, al_head(enc)); });
  return (al_equal(tls_groups_opt("", std::vector<int64_t>{int64_t{29}}), al_list(int64_t{29})) &&
    al_equal(tls_groups_opt("X25519MLKEM768,x25519", {}), al_list(int64_t{4588}, int64_t{29})) &&
    al_list_empty(tls_groups_opt("x25519,x25519", {})) &&
    al_list_empty(tls_groups_opt("x25519,", {})) &&
    al_list_empty(tls_groups_opt("secp256r1", {})) &&
    (tls_record_limit(int64_t{16}, false) == int64_t{8388608}) &&
    (tls_record_limit(int64_t{32}, false) == int64_t{68719476736LL}) &&
    (tls_record_limit(int64_t{16}, true) == int64_t{8388608}) &&
    (tls_record_limit(int64_t{32}, true) == int64_t{68719476736LL}) &&
    (tls_record_limit(int64_t{33}, false) == int64_t{8388608}) &&
    (tls_record_limit(int64_t{33}, true) == int64_t{8388608}) &&
    (tls_seq_count(make_word64(int64_t{4294967295LL}, int64_t{4294967295LL})) == int64_t{68719476736LL}) &&
    (tls_seq_count(make_word64(int64_t{1}, int64_t{5})) == int64_t{4294967301LL}) &&
    (!al_is_null(share)) &&
    (al_len(share) == int64_t{1216}) &&
    (!al_is_null(enc)) &&
    (al_len(al_head(enc)) == int64_t{1120}) &&
    (al_len(al_tail(enc)) == int64_t{64}) &&
    al_equal(ss, al_tail(enc)) &&
    al_is_null(tls_kem_server_encaps(al_sub(share, int64_t{0}, int64_t{1215}), m, sx)) &&
    al_is_null(tls_kem_client_decaps(seed, cx, al_sub(al_head(enc), int64_t{0}, int64_t{1119}))));
}

/// Fail closed before connecting unless the server will be authenticated: a usable CA trust store with a valid
/// identity (require-ca; the chain must then match it by RFC 6125 SAN DNS/IP rules), a 32-byte Ed25519 pin, or
/// the explicit insecure opt-in of acr-tls-connect-insecure or 'insecure-skip-verify.
[[nodiscard]] bool tls_client_trust_ok(TLSClientCfg cfg) {
  if (al_truthy(cfg.require_ca)) {
    return (https_wire_atom_p(cfg.sni) &&
      (!(al_equal(cfg.ca_pem, ""))) &&
      (!(al_is_null(x509_parse_roots(pem_parse_certs(cfg.ca_pem), nullptr)))));
  } else {
    return ((al_len(cfg.pin) == int64_t{32}) || al_truthy(cfg.insecure));
  }
}

/// System CA bundle text from the conventional Debian-style or Red Hat-style path, or "" when neither is readable.
// effects: !fs-ro
[[nodiscard]] std::string tls_system_ca_pem() {
  if (!al_is_null(al_sys_stat("/etc/ssl/certs/ca-certificates.crt"))) {
    return al_read_file("/etc/ssl/certs/ca-certificates.crt");
  } else if (!al_is_null(al_sys_stat("/etc/pki/tls/certs/ca-bundle.crt"))) {
    return al_read_file("/etc/pki/tls/certs/ca-bundle.crt");
  } else {
    return "";
  }
}

/// The client's key share for group ("" when it sent none).
[[nodiscard]] std::string tls_hello_share(TLSHello hello, int64_t group) {
  if (group == tls_group_hybrid()) {
    return al_at_c<5>(hello);
  } else {
    return al_at_c<0>(hello);
  }
}

/// First enabled group (server preference order) the client both lists in supported_groups and sent a share for,
/// as (group . share); a share for an unlisted group is never used (RFC 8446 4.2.8).
[[nodiscard]] std::optional<std::pair<int64_t, std::string>> tls_group_with_share(TLSHello hello, std::vector<int64_t> groups) {
  if (al_list_empty(groups)) {
    return std::nullopt;
  } else if ((!(al_equal(tls_hello_share(hello, al_head(groups)), ""))) &&
    tls_id_offered(al_at_c<6>(hello), int64_t{2}, al_head(groups))) {
    return al_cons(al_head(groups), tls_hello_share(hello, al_head(groups)));
  } else {
    return tls_group_with_share(hello, al_tail(groups));
  }
}

/// First enabled group listed in the client's supported_groups, as (group . "") asking for HelloRetryRequest.
[[nodiscard]] std::optional<std::pair<int64_t, std::string>> tls_group_supported(TLSHello hello, std::vector<int64_t> groups) {
  if (al_list_empty(groups)) {
    return std::nullopt;
  } else if (tls_id_offered(al_at_c<6>(hello), int64_t{2}, al_head(groups))) {
    return al_cons(al_head(groups), "");
  } else {
    return tls_group_supported(hello, al_tail(groups));
  }
}

/// Client mTLS identity from options as (cons (cons kind key) chain): 'client-cert-pem / 'client-key-pem
/// (PEM text or paths), or raw 'client-cert-der / 'client-key / 'client-key-kind. Kind 'none means no
/// identity is configured; nil means it is incomplete, unparsable or holds an out-of-range key.
// effects: !fs-ro
[[nodiscard]] std::optional<std::pair<std::pair<AlSym, std::string>, std::vector<std::string>>> tls_client_identity(std::unordered_map<AlSym, std::string> opts) {
  const auto cert_pem = tls_load_pem_argument(al_narrow<std::string>(al_map_get_or(opts, al_sym("client-cert-pem"), "")));
  const auto key_pem = tls_load_pem_argument(al_narrow<std::string>(al_map_get_or(opts, al_sym("client-key-pem"), "")));
  const auto cert_der = al_map_get_or(opts, al_sym("client-cert-der"), "");
  const auto raw_key = al_map_get_or(opts, al_sym("client-key"), "");
  const auto kind_s = al_map_get_or(opts, al_sym("client-key-kind"), "");
  const auto raw_kind = tls_key_kind_opt((al_equal(kind_s, "") ? al_str("ed25519") : al_str(kind_s)));
  const auto chain = [&]() -> AlVal {
    if (al_equal(cert_pem, "")) {
      if (al_equal(cert_der, "")) {
        return nullptr;
      } else {
        return al_list(cert_der);
      }
    } else {
      return pem_parse_certs(cert_pem);
    }
  }();
  const auto key = [&]() -> AlVal {
    if (!(al_equal(key_pem, ""))) {
      return pem_parse_ec_key(key_pem);
    } else if (al_equal(raw_key, "")) {
      return nullptr;
    } else if (al_eq(raw_kind, al_sym("none"))) {
      return nullptr;
    } else {
      return al_cons(raw_kind, raw_key);
    }
  }();
  if (al_is_null(chain) && al_equal(key_pem, "") && al_equal(raw_key, "")) {
    return al_cons(al_cons(al_sym("none"), ""), nullptr);
  } else if (al_is_null(chain) || al_is_null(key) || (!(al_len(al_tail(key)) == int64_t{32}))) {
    return std::nullopt;
  } else if (al_eq(al_head(key), al_sym("p256")) && (!al_truthy(p256_scalar_ok(al_tail(key))))) {
    return std::nullopt;
  } else {
    return al_cons(key, chain);
  }
}

/// Bind the signature to the RFC 8446 server or client CertificateVerify context and handshake hash.
[[nodiscard]] std::string tls_cv_context(std::string th_hash, bool client) {
  return al_cat("                                                                ", (client ? "TLS 1.3, client CertificateVerify" : "TLS 1.3, server CertificateVerify"), al_bytes_byte(int64_t{0}), th_hash);
}

/// Validate EncryptedExtensions for this ClientHello: only the empty SNI acknowledgement, a well-formed
/// supported_groups hint and, when ALPN was offered, exactly one offered protocol. Returns the selected
/// protocol ("" when none) or nil to reject.
[[nodiscard]] std::optional<std::string> tls_ee_alpn(std::unordered_map<int64_t, std::string> ext, std::vector<std::string> offered) {
  const auto sni = al_has(ext, int64_t{0});
  const auto groups = al_has(ext, int64_t{10});
  const auto alpn = al_has(ext, int64_t{16});
  if ((al_len(ext) == al_fx_add(al_fx_add((al_truthy(sni) ? int64_t{1} : int64_t{0}), (al_truthy(groups) ? int64_t{1} : int64_t{0})), (al_truthy(alpn) ? int64_t{1} : int64_t{0}))) &&
    ((!al_truthy(sni)) || al_equal(al_get(ext, int64_t{0}), "")) &&
    ((!al_truthy(groups)) ||
      al_truthy([&]() -> AlVal {
        const auto ids = al_get(ext, int64_t{10});
        const auto n = al_len(ids);
        return ((n >= int64_t{4}) &&
          ((n & int64_t{1}) == int64_t{0}) &&
          (u16_be_at(ids, int64_t{0}) == al_fx_sub(n, int64_t{2})));
      }()))) {
    if (!al_truthy(alpn)) {
      return "";
    } else {
      const auto names = tls_alpn_parse(al_narrow<std::string>(al_get(ext, int64_t{16})));
      if ((!al_list_empty(names)) &&
        al_list_empty(al_tail(names)) &&
        str_member(al_head(names), offered)) {
        return al_head(names);
      } else {
        return std::nullopt;
      }
    }
  } else {
    return std::nullopt;
  }
}

/// Parse an in-handshake CertificateRequest: empty context and a well-formed extension vector holding
/// signature_algorithms. Returns that extension body, or nil to reject.
[[nodiscard]] std::optional<std::string> tls_parse_cert_request(std::string msg) {
  if ((al_len(msg) < int64_t{7}) || (!(al_at_c<4>(msg) == int64_t{0}))) {
    return std::nullopt;
  } else {
    const auto ext = tls_ext_at(msg, int64_t{5});
    if ((!al_is_null(ext)) &&
      al_has(ext, int64_t{13}) &&
      tls_sigalgs_ok(al_narrow<std::string>(al_get(ext, int64_t{13})))) {
      return al_narrow<std::optional<std::string>>(al_get(ext, int64_t{13}));
    } else {
      return std::nullopt;
    }
  }
}

/// Finished is exactly one HMAC of the suite hash (Hash.length = the traffic secret length, 32 or 48).
/// Comparison always scans every verify byte.
[[nodiscard]] bool tls_finished_ok(std::string msg, std::string key, std::string th) {
  const auto n = al_fx_add(int64_t{4}, al_len(key));
  return ((al_len(msg) == n) &&
    al_truthy(bytes_ct_eq(al_sub(msg, int64_t{4}, n), tls13_finished_verify(key, th))));
}

/// A boolean option is set unless absent, "0", "false" or "no".
[[nodiscard]] bool tls_opt_flag(std::unordered_map<AlSym, std::string> opts, AlSym key) {
  const auto s = al_map_get_or(opts, key, "");
  return (!(al_equal(s, "") || al_equal(s, "0") || al_equal(s, "false") || al_equal(s, "no")));
}

/// True for the mTLS "no certificate" Certificate: empty context and empty certificate_list.
[[nodiscard]] bool tls_empty_cert_msg(std::string msg) {
  return ((al_len(msg) == int64_t{8}) &&
    (al_at_c<4>(msg) == int64_t{0}) &&
    (u24_be_at(msg, int64_t{5}) == int64_t{0}));
}

/// Most certificates (leaf plus intermediates) an unauthenticated mTLS client may present; this bounds
/// path-building work done before any client signature is checked.
[[nodiscard]] int64_t tls_max_client_chain() {
  return int64_t{5};
}

/// Most certificates any peer chain (server or client) may carry before it is rejected unparsed, so a
/// chain of colliding CA candidates cannot drive path building at all.
[[nodiscard]] int64_t tls_max_peer_chain() {
  return int64_t{16};
}

/// Validate one NewSessionTicket's vectors. This profile intentionally discards tickets.
[[nodiscard]] bool tls_ticket_ok(std::string msg) {
  const auto n = al_len(msg);
  return ((n >= int64_t{17}) &&
    al_truthy([&]() -> AlVal {
      const auto ticket = al_fx_add(int64_t{13}, al_at_c<12>(msg));
      return al_and(
        (al_fx_add(ticket, int64_t{2}) <= n),
        [&]() -> AlVal {
          return [&]() -> AlVal {
            const auto size = u16_be_at(msg, ticket);
            return ((size > int64_t{0}) &&
              (!(al_is_null(tls_ext_at(msg, al_fx_add(al_fx_add(ticket, int64_t{2}), size))))));
          }();
        }
      );
    }()));
}

/// Split one post-handshake record into complete messages, holding at most one partial message as
/// fragments joined once, so reassembly stays linear. Only NewSessionTicket (clients) and 5-byte
/// KeyUpdate types are accepted, checked as soon as the 4-byte header is known.
[[nodiscard]] std::optional<TLSPostHs> tls_ph_split(std::string body, int64_t off, std::vector<std::string> pend, int64_t have, int64_t want, std::vector<std::string> msgs, bool client) {
  const auto n = al_len(body);
  if (off == n) {
    return std::vector<AlVal>{al_reverse(msgs), pend, have, want};
  } else if (want < int64_t{0}) {
    const auto take = al_if((al_fx_sub(n, off) < al_fx_sub(int64_t{4}, have)), [&]() { return al_fx_sub(n, off); }, [&]() { return al_fx_sub(int64_t{4}, have); });
    const auto hdr = al_cat(al_bytes_concat(al_reverse(pend)), al_sub(body, off, al_fx_add(off, take)));
    if (al_len(hdr) < int64_t{4}) {
      return std::vector<AlVal>{al_reverse(msgs), al_list(hdr), al_len(hdr), int64_t{-1}};
    } else {
      const auto typ = al_at_c<0>(hdr);
      const auto total = al_fx_add(int64_t{4}, u24_be_at(hdr, int64_t{1}));
      if (((typ == int64_t{4}) && client && (total <= int64_t{131850})) ||
        ((typ == int64_t{24}) && (total == int64_t{5}))) {
        return tls_ph_split(
          body,
          al_fx_add(off, take),
          std::vector<std::string>{hdr},
          int64_t{4},
          total,
          msgs,
          client
        );
      } else {
        return std::nullopt;
      }
    }
  } else {
    const auto take = al_if((al_fx_sub(n, off) < al_fx_sub(want, have)), [&]() { return al_fx_sub(n, off); }, [&]() { return al_fx_sub(want, have); });
    const auto pend_2 = al_cons(al_sub(body, off, al_fx_add(off, take)), pend);
    const auto have_2 = al_fx_add(have, take);
    if (have_2 < want) {
      return std::vector<AlVal>{al_reverse(msgs), pend_2, have_2, want};
    } else {
      return tls_ph_split(
        body,
        al_fx_add(off, take),
        {},
        int64_t{0},
        int64_t{-1},
        al_cons(al_bytes_concat(al_reverse(pend_2)), msgs),
        client
      );
    }
  }
}

/// Bytes allowed before the blank line ending an HTTP header block (the lib/acr_http.aln default).
// local
[[nodiscard]] int64_t https_max_header() {
  return int64_t{65536};
}

/// Accept until acr-https-stop closes the listener. A zero-byte read reports whether the listener handle is
/// still open, so transient accept failures (EMFILE, a full handle table) back off and retry instead of
/// silently ending the server; accept itself waits indefinitely, so idle periods are harmless.
// effects: (!io !actors)
[[nodiscard]] bool acr_https_accept_loop(int64_t lfd, AlPid<TlsHttpsReaperMsg> reaper) {
  const auto fd = acr_tcp_accept(lfd, int64_t{-1});
  if (!al_is_null(fd)) {
    (void)(al_send(reaper, al_cons(al_sym("accept"), al_cons(fd, nullptr))));
    return acr_https_accept_loop(lfd, reaper);
  } else if (al_is_null(acr_tcp_read(lfd, int64_t{0}, int64_t{0}))) {
    (void)(al_send(reaper, al_sym("stop")));
    return true;
  } else {
    {
      const auto xar_msg = al_recv_timeout(int64_t{20}); // recv-match
      if (al_is_null(xar_msg)) {
        (void)(nullptr);
      } else {
      }
    }
    return acr_https_accept_loop(lfd, reaper);
  }
}

/// An empty reader.
[[nodiscard]] HttpAcc http_acc_new() {
  return make_httpacc(nullptr, int64_t{0}, "", int64_t{-1}, int64_t{-1});
}

/// Offset just past the first CRLFCRLF that ends in data appended at stream offset base, or -1.
/// Only the three bytes before data need rescanning, so every byte is searched a bounded number of times.
// local
[[nodiscard]] int64_t http_acc_find_end(std::string tail, std::string data, int64_t base) {
  const auto j = al_string_find(al_cat(tail, al_sub(data, int64_t{0}, ((al_len(data) < int64_t{3}) ? al_len(data) : int64_t{3}))), "\r\n\r\n", int64_t{0});
  if (j >= int64_t{0}) {
    return al_fx_add(al_fx_sub(base, al_len(tail)), al_fx_add(j, int64_t{4}));
  } else {
    const auto k = al_string_find(data, "\r\n\r\n", int64_t{0});
    if (k < int64_t{0}) {
      return int64_t{-1};
    } else {
      return al_fx_add(base, al_fx_add(k, int64_t{4}));
    }
  }
}

/// The last three stream bytes after appending data.
// local
[[nodiscard]] std::string http_acc_tail(std::string tail, std::string data) {
  if (al_len(data) >= int64_t{3}) {
    return al_sub(data, al_fx_sub(al_len(data), int64_t{3}), al_len(data));
  } else {
    const auto j = al_cat(tail, data);
    return al_sub(j, al_if((al_len(j) > int64_t{3}), [&]() { return al_fx_sub(al_len(j), int64_t{3}); }, [&]() { return int64_t{0}; }), al_len(j));
  }
}

/// Join the received chunks once.
[[nodiscard]] std::string http_acc_bytes(HttpAcc a) {
  return al_bytes_concat(al_reverse(a.chunks));
}

/// Append one decrypted chunk in linear time, parsing Content-Length once when the header block ends.
/// An empty chunk (a zero-length RFC 8446 Application Data record) leaves the reader unchanged. nil
/// rejects an oversized header block or message, or a malformed/duplicate Content-Length or any
/// Transfer-Encoding.
[[nodiscard]] std::optional<HttpAcc> http_acc_push(HttpAcc a, std::string data, int64_t max_len) {
  if (al_len(data) == int64_t{0}) {
    return a;
  } else {
    const auto base = a.total;
    const auto total = al_fx_add(base, al_len(data));
    const auto chunks = al_cons(data, a.chunks);
    if (total > max_len) {
      return std::nullopt;
    } else if (a.body_start >= int64_t{0}) {
      return make_httpacc(chunks, total, "", a.body_start, a.want);
    } else {
      const auto bs = http_acc_find_end(a.tail, data, base);
      if (bs < int64_t{0}) {
        if (total > https_max_header()) {
          return std::nullopt;
        } else {
          return make_httpacc(chunks, total, http_acc_tail(a.tail, data), int64_t{-1}, int64_t{-1});
        }
      } else if (bs > https_max_header()) {
        return std::nullopt;
      } else {
        const auto buf = al_bytes_concat(al_reverse(chunks));
        const auto cl = parse_http_content_length(buf, int64_t{0}, bs, int64_t{-2});
        if (cl == int64_t{-1}) {
          return std::nullopt;
        } else if (cl == int64_t{-2}) {
          return make_httpacc(al_list(buf), total, "", bs, int64_t{-2});
        } else if (al_fx_add(bs, cl) > max_len) {
          return std::nullopt;
        } else {
          return make_httpacc(al_list(buf), total, "", bs, al_fx_add(bs, cl));
        }
      }
    }
  }
}

/// Narrow a legacy handler response map into TlsHttpResp, failing closed via :status -1 on wrong field types.
// local
template <typename R = AlVal>
[[nodiscard]] TlsHttpResp to_tls_resp(std::unordered_map<AlSym, R> m) {
  const auto st_ok = al_or(
    (!(al_has(m, al_sym(":status")))),
    [&]() -> AlVal {
      return [&]() -> AlVal {
        const auto s = al_get(m, al_sym(":status"));
        return ((al_is_int(s) && (!al_is_f64(s))) || al_is_str(s));
      }();
    }
  );
  const auto b_ok = ((!(al_has(m, al_sym(":body")))) || al_is_str(al_get(m, al_sym(":body"))));
  const auto ct_ok = ((!(al_has(m, al_sym(":content-type")))) || al_is_str(al_get(m, al_sym(":content-type"))));
  if (!(al_truthy(st_ok) && al_truthy(b_ok) && al_truthy(ct_ok))) {
    return AlMap{{al_sym(":status"), int64_t{-1}}};
  } else {
    const auto r0 = [&]() -> AlVal {
      if (al_has(m, al_sym(":status"))) {
        const auto s = al_get(m, al_sym(":status"));
        if (al_is_str(s)) {
          return AlMap{{al_sym(":status"), s}};
        } else if (al_is_int(s) && (!al_is_f64(s)) && (s >= int64_t{100}) && (s <= int64_t{999})) {
          return AlMap{{al_sym(":status"), al_int(s)}};
        } else {
          return AlMap{{al_sym(":status"), int64_t{-1}}};
        }
      } else {
        return AlMap{{al_sym(":status"), int64_t{200}}};
      }
    }();
    const auto r1 = [&]() -> AlVal {
      if (al_has(m, al_sym(":body"))) {
        const auto b = al_get(m, al_sym(":body"));
        if (al_is_str(b)) {
          return al_put(r0, al_sym(":body"), b);
        } else {
          return r0;
        }
      } else {
        return r0;
      }
    }();
    const auto r2 = [&]() -> AlVal {
      if (al_has(m, al_sym(":content-type"))) {
        const auto c = al_get(m, al_sym(":content-type"));
        if (al_is_str(c)) {
          return al_put(r1, al_sym(":content-type"), c);
        } else {
          return r1;
        }
      } else {
        return r1;
      }
    }();
    return r2;
  }
}

/// Dispatch a simple HTTP/1.1 request as a structural record; headers are not exposed by this profile.
// effects: !e
template <typename R = AlVal>
[[nodiscard]] TlsHttpResp call_http_handler(std::type_identity_t<std::function<std::unordered_map<AlSym, R>(TlsHttpReq)>> handler, std::string data) {
  const auto nl = al_string_find(data, "\r\n", int64_t{0});
  const auto line = al_if((nl < int64_t{0}), [&]() { return ""; }, [&]() { return al_sub(data, int64_t{0}, nl); });
  const auto sp1 = al_bytes_find_byte(line, int64_t{0}, int64_t{32});
  const auto sp2 = ((sp1 < int64_t{0}) ? int64_t{-1} : al_bytes_find_byte(line, al_fx_add(sp1, int64_t{1}), int64_t{32}));
  const auto method = al_if((sp1 < int64_t{0}), [&]() { return ""; }, [&]() { return al_sub(line, int64_t{0}, sp1); });
  const auto fpath = al_if((sp2 < int64_t{0}), [&]() { return ""; }, [&]() { return al_sub(line, al_fx_add(sp1, int64_t{1}), sp2); });
  const auto qpos = al_bytes_find_byte(fpath, int64_t{0}, int64_t{63});
  const auto path = al_if((qpos < int64_t{0}), [&]() { return fpath; }, [&]() { return al_sub(fpath, int64_t{0}, qpos); });
  const auto query = al_if((qpos < int64_t{0}), [&]() { return ""; }, [&]() { return al_sub(fpath, al_fx_add(qpos, int64_t{1}), al_len(fpath)); });
  const auto start = find_http_body_start(data, int64_t{0});
  const auto body = al_if((start < int64_t{0}), [&]() { return ""; }, [&]() { return al_sub(data, start, al_len(data)); });
  return to_tls_resp(
    handler(AlMap{
      {al_sym(":method"), method},
      {al_sym(":path"), path},
      {al_sym(":query"), query},
      {al_sym(":body"), body},
    })
  );
}

/// Accept a header field value only if it is field-vchar, SP or HTAB throughout (RFC 9110 5.5): no CR or LF.
// local
[[nodiscard]] bool http_value_ok(std::string s, int64_t i) {
  return ((i >= al_len(s)) ||
    al_truthy([&]() -> AlVal {
      const auto c = al_at(s, i);
      return (((c == int64_t{9}) || ((c >= int64_t{32}) && (!(c == int64_t{127})))) &&
        http_value_ok(s, al_fx_add(i, int64_t{1})));
    }()));
}

/// True when s[i..) is all ASCII digits.
// local
[[nodiscard]] bool http_digits_ok(std::string s, int64_t i) {
  return ((i >= al_len(s)) ||
    ((al_at(s, i) >= int64_t{48}) &&
      (al_at(s, i) <= int64_t{57}) &&
      http_digits_ok(s, al_fx_add(i, int64_t{1}))));
}

/// Standard reason phrases for common codes; other valid codes get a neutral phrase.
// local
[[nodiscard]] std::string http_reason(int64_t code) {
  if (code == int64_t{200}) {
    return "OK";
  } else if (code == int64_t{201}) {
    return "Created";
  } else if (code == int64_t{204}) {
    return "No Content";
  } else if (code == int64_t{301}) {
    return "Moved Permanently";
  } else if (code == int64_t{302}) {
    return "Found";
  } else if (code == int64_t{304}) {
    return "Not Modified";
  } else if (code == int64_t{400}) {
    return "Bad Request";
  } else if (code == int64_t{401}) {
    return "Unauthorized";
  } else if (code == int64_t{403}) {
    return "Forbidden";
  } else if (code == int64_t{404}) {
    return "Not Found";
  } else if (code == int64_t{405}) {
    return "Method Not Allowed";
  } else if (code == int64_t{413}) {
    return "Content Too Large";
  } else if (code == int64_t{500}) {
    return "Internal Server Error";
  } else if (code == int64_t{503}) {
    return "Service Unavailable";
  } else {
    return "Status";
  }
}

/// Serialize a validated status line, Content-Type, exact Content-Length and body.
// local
[[nodiscard]] std::string http_resp_wire(int64_t code, std::string ct, std::string body) {
  return al_cat("HTTP/1.1 ", number_to_string(code), " ", http_reason(code), "\r\n", "Content-Type: ", ct, "\r\n", "Content-Length: ", number_to_string(al_len(body)), "\r\n", "Connection: close\r\n\r\n", body);
}

/// Build the HTTP/1.1 response. A status outside 100..999 (integer or three-digit string) or a Content-Type
/// that is not one header field value becomes a 500, so handler output that echoes request data can never
/// split the response or inject headers.
[[nodiscard]] std::string build_http_resp(TlsHttpResp resp) {
  const auto status = al_if(al_has(resp, al_sym(":status")), [&]() { return al_get(resp, al_sym(":status")); }, [&]() { return int64_t{200}; });
  const auto body = al_if(al_has(resp, al_sym(":body")), [&]() { return al_get(resp, al_sym(":body")); }, [&]() { return ""; });
  const auto ct = al_if(al_has(resp, al_sym(":content-type")), [&]() { return al_get(resp, al_sym(":content-type")); }, [&]() { return "text/plain"; });
  const auto code = [&]() -> AlVal {
    if (al_is_int(status) && (status >= int64_t{100}) && (status <= int64_t{999})) {
      return status;
    } else if (al_is_str(status) &&
      (al_len(status) == int64_t{3}) &&
      http_digits_ok(status, int64_t{0}) &&
      (!(al_at_c<0>(status) == int64_t{48}))) {
      return decimal_at(status, int64_t{0}, int64_t{0});
    } else {
      return int64_t{-1};
    }
  }();
  if ((code > int64_t{0}) && (al_len(ct) > int64_t{0}) && http_value_ok(ct, int64_t{0})) {
    return http_resp_wire(code, ct, body);
  } else {
    return http_resp_wire(int64_t{500}, "text/plain", "Internal Server Error");
  }
}

/// Find the offset after the HTTP header terminator, or -1 when incomplete.
[[nodiscard]] int64_t find_http_body_start(std::string resp, int64_t i) {
  const auto end = al_string_find(resp, "\r\n\r\n", i);
  if (end < int64_t{0}) {
    return int64_t{-1};
  } else {
    return al_fx_add(end, int64_t{4});
  }
}

/// Accept only trailing spaces/tabs after the decimal header value.
// local
[[nodiscard]] bool http_ows_only(std::string s, int64_t i, int64_t end) {
  return ((i == end) ||
    al_truthy([&]() -> AlVal {
      const auto c = al_at(s, i);
      return (((c == int64_t{32}) || (c == int64_t{9})) &&
        http_ows_only(s, al_fx_add(i, int64_t{1}), end));
    }()));
}

/// Parse a bounded decimal Content-Length with optional whitespace on either side.
// local
[[nodiscard]] int64_t parse_cl_digits(std::string s, int64_t i, int64_t end, int64_t acc, bool seen) {
  if (i >= end) {
    if (seen) {
      return acc;
    } else {
      return int64_t{-1};
    }
  } else {
    const auto c = al_at(s, i);
    if ((c >= int64_t{48}) && (c <= int64_t{57})) {
      if (acc > int64_t{419430}) {
        return int64_t{-1};
      } else {
        const auto v = al_fx_add(al_fx_mul(acc, int64_t{10}), al_fx_sub(c, int64_t{48}));
        if (v > int64_t{4194304}) {
          return int64_t{-1};
        } else {
          return parse_cl_digits(s, al_fx_add(i, int64_t{1}), end, v, true);
        }
      }
    } else if ((c == int64_t{32}) || (c == int64_t{9})) {
      if (seen) {
        if (http_ows_only(s, al_fx_add(i, int64_t{1}), end)) {
          return acc;
        } else {
          return int64_t{-1};
        }
      } else {
        return parse_cl_digits(s, al_fx_add(i, int64_t{1}), end, acc, false);
      }
    } else {
      return int64_t{-1};
    }
  }
}

/// Case-insensitive prefix check for "content-length:" at s[i..end).
// local
[[nodiscard]] bool is_cl_header_at(std::string s, int64_t i, int64_t end, std::string pat, int64_t j) {
  if (j >= al_len(pat)) {
    return true;
  } else if (al_fx_add(i, j) >= end) {
    return false;
  } else {
    const auto c = al_at(s, al_fx_add(i, j));
    const auto lc = al_if(((c >= int64_t{65}) && (c <= int64_t{90})), [&]() { return al_fx_add(c, int64_t{32}); }, [&]() { return c; });
    if (lc == al_at(pat, j)) {
      return is_cl_header_at(s, i, end, pat, al_fx_add(j, int64_t{1}));
    } else {
      return false;
    }
  }
}

/// Scan ALL HTTP headers for Content-Length / Transfer-Encoding conflicts.
/// Returns -2 if absent, -1 if malformed/duplicate Content-Length/Transfer-Encoding present, >=0 exact value.
[[nodiscard]] int64_t parse_http_content_length(std::string hdrs, int64_t i, int64_t end, int64_t found) {
  if (i >= end) {
    return found;
  } else {
    const auto nl0 = al_bytes_find_byte(hdrs, i, int64_t{10});
    const auto next_i = al_if(((nl0 < int64_t{0}) || (nl0 >= end)), [&]() { return end; }, [&]() { return al_fx_add(nl0, int64_t{1}); });
    if (is_cl_header_at(hdrs, i, end, "transfer-encoding:", int64_t{0})) {
      return int64_t{-1};
    } else if (is_cl_header_at(hdrs, i, end, "content-length:", int64_t{0})) {
      if (!(found == int64_t{-2})) {
        return int64_t{-1};
      } else {
        const auto v = [&]() -> AlVal {
          if ((nl0 < al_fx_add(i, int64_t{16})) ||
            (!(al_at(hdrs, al_fx_sub(nl0, int64_t{1})) == int64_t{13}))) {
            return int64_t{-1};
          } else {
            return parse_cl_digits(
              hdrs,
              al_fx_add(i, int64_t{15}),
              al_fx_sub(nl0, int64_t{1}),
              int64_t{0},
              false
            );
          }
        }();
        if (v < int64_t{0}) {
          return int64_t{-1};
        } else {
          return parse_http_content_length(hdrs, next_i, end, v);
        }
      }
    } else {
      return parse_http_content_length(hdrs, next_i, end, found);
    }
  }
}

/// Return t if every byte of s[i..n) is printable non-whitespace ASCII (safe for HTTP request line/Host).
// local
[[nodiscard]] bool https_wire_atom_loop(std::string s, int64_t i, int64_t n) {
  if (i >= n) {
    return true;
  } else if (al_truthy([&]() -> AlVal {
    const auto b = al_at(s, i);
    return ((b <= int64_t{32}) || (b == int64_t{127}));
  }())) {
    return false;
  } else {
    return https_wire_atom_loop(s, al_fx_add(i, int64_t{1}), n);
  }
}

/// Validate that s is non-empty and free of spaces, CR, LF, NUL, and control bytes.
[[nodiscard]] bool https_wire_atom_p(std::string s) {
  return ((al_len(s) > int64_t{0}) && https_wire_atom_loop(s, int64_t{0}, al_len(s)));
}

/// A header terminator split across byte-sized chunks is found once, Content-Length completes the request,
/// empty chunks change nothing, oversized or smuggling-shaped headers fail, and CR/LF never reaches a
/// request or response line.
[[nodiscard]] bool https_self_check() {
  const auto a1 = http_acc_push(http_acc_new(), "GET / HTTP/1.1\r\nContent-Length: 3\r", int64_t{4194304});
  const auto a2 = al_if(al_is_null(a1), [&]() { return nullptr; }, [&]() { return http_acc_push((*a1), "\n\r", int64_t{4194304}); });
  const auto a3 = al_if(al_is_null(a2), [&]() { return nullptr; }, [&]() { return http_acc_push(a2, "\nab", int64_t{4194304}); });
  const auto a4 = al_if(al_is_null(a3), [&]() { return nullptr; }, [&]() { return http_acc_push(a3, "c", int64_t{4194304}); });
  const auto a5 = al_if(al_is_null(a4), [&]() { return nullptr; }, [&]() { return http_acc_push(a4, "", int64_t{4194304}); });
  const auto bad_ct = build_http_resp(
    AlMap{
      {al_sym(":status"), "200"},
      {al_sym(":content-type"), "text/html\r\nSet-Cookie: a=b"},
      {al_sym(":body"), "x"},
    }
  );
  const auto ok = build_http_resp(AlMap{{al_sym(":status"), "404"}, {al_sym(":body"), "none"}});
  return ((!al_is_null(a2)) &&
    (a2.body_start < int64_t{0}) &&
    (!al_is_null(a3)) &&
    (a3.body_start == int64_t{37}) &&
    (a3.want == int64_t{40}) &&
    (a3.total == int64_t{39}) &&
    (!al_is_null(a4)) &&
    al_equal(al_sub(http_acc_bytes(a4), int64_t{0}, int64_t{40}), "GET / HTTP/1.1\r\nContent-Length: 3\r\n\r\nabc") &&
    (!al_is_null(a5)) &&
    (a5.total == int64_t{40}) &&
    (al_len(a5.chunks) == al_len(a4.chunks)) &&
    al_is_null(http_acc_push(http_acc_new(), zero_bytes(int64_t{65537}), int64_t{4194304})) &&
    al_is_null(http_acc_push(
      http_acc_new(),
      "POST / HTTP/1.1\r\nContent-Length: 2305843009213693957\r\n\r\n",
      int64_t{4194304}
    )) &&
    al_is_null(http_acc_push(
      http_acc_new(),
      "POST / HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\n",
      int64_t{4194304}
    )) &&
    (al_string_find(bad_ct, "HTTP/1.1 500 ", int64_t{0}) == int64_t{0}) &&
    (al_string_find(bad_ct, "Set-Cookie", int64_t{0}) < int64_t{0}) &&
    (al_string_find(ok, "HTTP/1.1 404 Not Found\r\n", int64_t{0}) == int64_t{0}) &&
    (al_string_find(build_http_resp(AlMap{{al_sym(":status"), "2x0"}, {al_sym(":body"), ""}}), "HTTP/1.1 500 ", int64_t{0}) == int64_t{0}) &&
    https_wire_atom_p("/ok?x=1") &&
    (!(https_wire_atom_p("/a\r\nX: y"))) &&
    (!(https_wire_atom_p("GE T"))));
}

/// Format an HTTP Host header value from sni, wrapping bare IPv6 literals in brackets per RFC 9110.
[[nodiscard]] std::string https_host_header(std::string sni) {
  if ((al_bytes_find_byte(sni, int64_t{0}, int64_t{58}) >= int64_t{0}) &&
    (!((al_len(sni) >= int64_t{2}) &&
      (al_at_c<0>(sni) == int64_t{91}) &&
      (al_at(sni, al_fx_sub(al_len(sni), int64_t{1})) == int64_t{93})))) {
    return al_cat("[", sni, "]");
  } else {
    return sni;
  }
}

}  // namespace acr_tls_msg


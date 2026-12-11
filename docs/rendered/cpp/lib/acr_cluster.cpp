// [Alien pure view (cpp) | 61 fns, 3 structs | 45 effectful]
// effects: spawn=4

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
inline AlVal al_recv_timeout(const AlVal&) { return nullptr; }
inline AlVal al_quasiquote(AlVal x) { return x; }
inline AlVal al_unquote(AlVal x) { return x; }
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline std::string al_format_sexp(const AlVal&) { return {}; }
inline bool al_string_eq_at(const std::string& s, int64_t pos, const std::string& pat) {
  if (pos < 0 || static_cast<std::size_t>(pos) + pat.size() > s.size()) return false;
  return s.compare(static_cast<std::size_t>(pos), pat.size(), pat) == 0;
}
template <typename C> inline std::string al_bytes_concat(const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; for (const auto& s : xs) out += al_str(s); return out;
  } else { (void)xs; return {}; }
}
inline int64_t al_bytes_u32_at(const std::string& s, int64_t i) {
  if (i < 0 || static_cast<std::size_t>(i) + 4 > s.size()) return 0;
  const auto k = static_cast<std::size_t>(i);
  return static_cast<int64_t>(static_cast<uint32_t>(static_cast<unsigned char>(s[k])) |
    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 1])) << 8) |
    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 2])) << 16) |
    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 3])) << 24));
}
inline std::string al_bytes_u32(int64_t) { return std::string(4, '\0'); }
template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }
inline int64_t al_sys_time_ns() { return 0; }
inline AlPid<> al_self() { return 0; }
template <typename... Args> inline AlPid<> al_spawn(Args&&...) { return 0; }
inline AlVal al_send(const AlVal&, const AlVal&) { return nullptr; }
inline AlVal al_monitor(const AlVal&) { return nullptr; }
template <typename... Args> inline AlVal al_node_listen(Args&&...) { return nullptr; }
template <typename... Args> inline AlVal al_node_connect(Args&&...) { return nullptr; }

namespace acr_cluster {

// export: clusternode, clustertlslistener, registrypid, demonitor, cluster-start, cluster-reg-pid, cluster-connect, cluster-register, cluster-whereis, cluster-unregister, cluster-nodes, cluster-stop, cluster-tls-listen, cluster-tls-port, cluster-tls-stop, cluster-tls-connect-pinned, cluster-tls-send, cluster-tls-close

// namespace net = acr_net  (import acr_net)
// namespace tls = acr_tls  (import acr_tls)
// namespace sup = acr_supervisor  (import acr_supervisor)

/// Opaque handles in registry snapshots are monitored, not sent service messages.
using ServicePid = AlPid<AlSym>;

/// Wire snapshots carry rows of the form (name target-pid).
using NameSnapshot = std::vector<std::pair<std::string, std::vector<ServicePid>>>;

/// Registry lists are a fixed-arity protocol between trusted cookie-sharing nodes.
/// Embedded handles are erased on the wire and recovered at the receiving boundary.
using RegistryPid = AlPid<std::vector<AlVal /* AlSym | std::string | int64_t | ServicePid | NameSnapshot */>>;

/// Handle to a running local ACR cluster registry node.
struct ClusterNode {
  int64_t node_id;
  int64_t port;
  RegistryPid reg_pid;
};

[[nodiscard]] inline ClusterNode make_clusternode(int64_t node_id, int64_t port, RegistryPid reg_pid) {
  return ClusterNode{std::move(node_id), std::move(port), std::move(reg_pid)};
}

/// Handle to a running TLS 1.3 encrypted inter-node RPC listener.
struct ClusterTlsListener {
  int64_t lfd;
  int64_t port;
  std::string cert_der;
  std::string pub_key;
  AlPid<AlSym> srv_pid;
};

[[nodiscard]] inline ClusterTlsListener make_clustertlslistener(int64_t lfd, int64_t port, std::string cert_der, std::string pub_key, AlPid<AlSym> srv_pid) {
  return ClusterTlsListener{std::move(lfd), std::move(port), std::move(cert_der), std::move(pub_key), std::move(srv_pid)};
}

/// Keep a cursor into the last decrypted record so pipelined frames do not copy its suffix.
using TlsCursor = std::pair<std::string, int64_t>;

/// Frame read result pairing updated TLS state and payload with the next record cursor.
using TlsReadChunk = std::pair<tls::Tlsconnection, std::pair<std::string, TlsCursor>>;

/// Keep bindings, the remote-monitor indexes, and the set of local watchers together.
using RegistryNames = std::tuple<std::unordered_map<std::string, ServicePid>, std::unordered_map<int64_t, std::string>, std::unordered_map<std::string, int64_t>, std::unordered_map<std::string, bool>>;

/// Hold the expected registry and its optional acknowledged name snapshot until commit.
using PendingPeer = std::tuple<int64_t, RegistryPid, bool, NameSnapshot>;

/// One field of an accept-actor list message: a tag, a socket handle, a worker pid, or a 'down reason.
using TlsAccField = AlVal /* AlSym | int64_t | AlPid<AlSym> */;

/// Accept-actor mailbox protocol: 'stop, a completed handshake's fd, or a runtime (down pid reason) notice.
using TlsAccMsg = AlVal /* AlSym | int64_t | std::vector<TlsAccField> */;

/// Track in-flight handshakes by fd and start time; index all worker connections in both directions.
struct TlsAccState {
  bool stop;
  std::unordered_map<int64_t, int64_t> hs;
  std::unordered_map<int64_t, AlPid<AlSym>> conns;
  std::unordered_map<AlPid<AlSym>, int64_t> fds;
  int64_t next_sweep;
};

[[nodiscard]] inline TlsAccState make_tlsaccstate(bool stop, std::unordered_map<int64_t, int64_t> hs, std::unordered_map<int64_t, AlPid<AlSym>> conns, std::unordered_map<AlPid<AlSym>, int64_t> fds, int64_t next_sweep) {
  return TlsAccState{std::move(stop), std::move(hs), std::move(conns), std::move(fds), std::move(next_sweep)};
}

/// Create an attempt that has not yet received an ACK, even if its eventual snapshot is empty.
// local
[[nodiscard]] PendingPeer pending_peer(int64_t nid, RegistryPid reg) {
  return std::make_tuple(nid, reg, false, {});
}

/// Non-inlinable hook stub rewritten by src/xa_acr_pass.aln to (call.rt (sym rt_acr_demonitor) ref).
/// Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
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

/// Cancel an active remote monitor by reference so subsequent :DOWN notifications are dropped.
// effects: !actors
[[nodiscard]] bool demonitor(int64_t ref) {
  return _x_acr_rt_demonitor(ref);
}

/// Convert a name->pid registry map into a serializable list of (list name pid) entries.
// local
[[nodiscard]] NameSnapshot names_to_alist_loop(std::vector<std::string> ks, std::unordered_map<std::string, ServicePid> names, NameSnapshot acc) {
  if (al_list_empty(ks)) {
    return acc;
  } else {
    const auto k = al_head(ks);
    if (al_has(names, k)) {
      return names_to_alist_loop(
        al_tail(ks),
        names,
        al_cons(al_cons(k, al_cons(al_get(names, k), nullptr)), acc)
      );
    } else {
      return names_to_alist_loop(al_tail(ks), names, acc);
    }
  }
}

/// Serialize all active registry name bindings for initial peer synchronization.
// local
[[nodiscard]] NameSnapshot names_to_alist(std::unordered_map<std::string, ServicePid> names) {
  return names_to_alist_loop(al_map_keys(names), names, {});
}

/// Preserve the existing heterogeneous wire lists at the gradual mailbox boundary.
// local
// effects: !actors
template <typename M = AlVal, typename N = AlVal>
[[nodiscard]] bool send_wire(AlPid<M> p, N msg) {
  const auto wire = al_if((int64_t{0} == int64_t{1}), [&]() { return al_sym("wire"); }, [&]() { return msg; });
  (void)(al_send(p, wire));
  return true;
}

/// Keep a failed asynchronous reply or gossip send from taking down the registry.
// local
// effects: (!actors !try)
template <typename M = AlVal, typename N = AlVal>
[[nodiscard]] bool reg_send(AlPid<M> p, N msg) {
  const auto res = al_try([=]() -> AlVal {
    return send_wire(p, msg);
  });
  return al_eq(al_at_c<0>(res), al_sym("ok"));
}

/// Broadcast a wire message to every connected peer registry actor in peers.
// local
// effects: (!actors !try)
template <typename M = AlVal>
[[nodiscard]] bool broadcast_peers_loop(std::vector<int64_t> ks, std::unordered_map<int64_t, RegistryPid> peers, M msg) {
  if (al_list_empty(ks)) {
    return true;
  } else {
    const auto nid = al_head(ks);
    if (al_has(peers, nid)) {
      (void)(reg_send(al_get(peers, nid), msg));
    }
    return broadcast_peers_loop(al_tail(ks), peers, msg);
  }
}

/// Best-effort broadcast to all peer registry actors without failing on a racing disconnect.
// local
// effects: (!actors !try)
template <typename M = AlVal>
[[nodiscard]] bool broadcast_peers(std::unordered_map<int64_t, RegistryPid> peers, M msg) {
  return broadcast_peers_loop(al_map_keys(peers), peers, msg);
}

/// Retire monitor refs at shutdown, regardless of whether the index uses names or node IDs.
// local
// effects: !actors
template <typename K = AlVal>
[[nodiscard]] bool demonitor_map_refs(std::vector<K> keys, std::unordered_map<K, int64_t> refs) {
  if (al_list_empty(keys)) {
    return true;
  } else {
    const auto key = al_head(keys);
    if (al_has(refs, key)) {
      (void)(demonitor(al_narrow<int64_t>(al_get(refs, key))));
    }
    return demonitor_map_refs(al_tail(keys), refs);
  }
}

/// Pre-listen PIDs use node 0 as a local alias, but exit notices use the current node ID.
// local
[[nodiscard]] std::string local_watch_key(ServicePid p, int64_t nid) {
  const auto key = al_format_sexp(p);
  if (al_string_eq_at(key, int64_t{0}, "#<pid:0.")) {
    return al_cat("#<pid:", al_str(nid), al_sub(key, int64_t{7}, al_len(key)));
  } else {
    return key;
  }
}

/// Collect bindings for the exited local actor, including its pre-listen aliases.
// local
[[nodiscard]] std::vector<std::string> find_names_for_pid(std::vector<std::string> ks, std::unordered_map<std::string, ServicePid> names, int64_t nid, std::string target_key, std::vector<std::string> acc) {
  if (al_list_empty(ks)) {
    return acc;
  } else {
    const auto k = al_head(ks);
    if (al_equal(local_watch_key(al_narrow<AlPid<AlSym>>(al_get(names, k)), nid), target_key)) {
      return find_names_for_pid(al_tail(ks), names, nid, target_key, al_cons(k, acc));
    } else {
      return find_names_for_pid(al_tail(ks), names, nid, target_key, acc);
    }
  }
}

/// Remove a binding and retire both sides of its remote-monitor index together.
// local
// effects: !actors
[[nodiscard]] RegistryNames reg_unbind_name(std::string name, RegistryNames state) {
  const auto names = al_del(al_at_c<0>(state), name);
  const auto rmon_names = al_at_c<1>(state);
  const auto name_rmons = al_at_c<2>(state);
  const auto ref = al_map_get_or(name_rmons, name, int64_t{0});
  if (ref == int64_t{0}) {
    return std::make_tuple(names, rmon_names, name_rmons, al_at_c<3>(state));
  } else {
    (void)(demonitor(ref));
    return std::make_tuple(
      names,
      al_del(rmon_names, ref),
      al_del(name_rmons, name),
      al_at_c<3>(state)
    );
  }
}

/// Retire all bindings for an exited local actor, including any monitor index entries.
// local
// effects: (!actors !try)
[[nodiscard]] RegistryNames evict_names_loop(std::vector<std::string> ks, RegistryNames state, std::unordered_map<int64_t, RegistryPid> peers) {
  if (al_list_empty(ks)) {
    return state;
  } else {
    const auto k = al_head(ks);
    (void)(broadcast_peers(peers, al_list(al_sym("peer-unreg"), k, al_get(al_at_c<0>(state), k))));
    return evict_names_loop(al_tail(ks), reg_unbind_name(k, state), peers);
  }
}

/// Rearm remote monitors across reconnects, but reuse local watchers until their actors exit.
// local
// effects: !actors
[[nodiscard]] RegistryNames reg_bind_name(std::string name, ServicePid target, int64_t nid, RegistryNames state) {
  const auto rmon_names = al_at_c<1>(state);
  const auto name_rmons = al_at_c<2>(state);
  const auto local_watchers = al_at_c<3>(state);
  const auto old_ref = al_map_get_or(name_rmons, name, int64_t{0});
  [[maybe_unused]] const auto _dm = al_if((old_ref > int64_t{0}), [&]() { return demonitor(old_ref); }, [&]() { return nullptr; });
  const auto rmon_names1 = al_if((old_ref > int64_t{0}), [&]() { return al_del(rmon_names, old_ref); }, [&]() { return rmon_names; });
  const auto name_rmons1 = al_if((old_ref > int64_t{0}), [&]() { return al_del(name_rmons, name); }, [&]() { return name_rmons; });
  const auto names1 = al_put(al_at_c<0>(state), name, target);
  const auto key = local_watch_key(target, nid);
  if (al_has(local_watchers, key)) {
    return std::make_tuple(names1, rmon_names1, name_rmons1, local_watchers);
  } else {
    const auto mref = al_monitor(target);
    if (al_is_int(mref)) {
      const int64_t r = al_fx_add(mref, int64_t{0});
      return std::make_tuple(
        names1,
        al_put(rmon_names1, r, name),
        al_put(name_rmons1, name, r),
        local_watchers
      );
    } else {
      return std::make_tuple(names1, rmon_names1, name_rmons1, al_put(local_watchers, key, true));
    }
  }
}

/// Merge the peer's snapshot through the same monitor bookkeeping as a local bind.
// local
// effects: !actors
[[nodiscard]] RegistryNames reg_merge_alist(NameSnapshot entries, int64_t nid, RegistryNames state) {
  if (!al_is_pair(entries)) {
    return state;
  } else {
    const auto ent = al_head(entries);
    if (al_is_pair(ent) &&
      al_is_str(al_head(ent)) &&
      al_is_pair(al_tail(ent)) &&
      al_is_pid(al_head(al_tail(ent))) &&
      al_is_null(al_tail(al_tail(ent)))) {
      return reg_merge_alist(
        al_tail(entries),
        nid,
        reg_bind_name(al_head(ent), al_head(al_tail(ent)), nid, state)
      );
    } else {
      return reg_merge_alist(al_tail(entries), nid, state);
    }
  }
}

/// Add or replace a peer registry actor entry, installing a remote monitor on peer-reg-pid.
/// Returns (vec peers2 peer-rmons2 node-rmons2).
// local
// effects: !actors
[[nodiscard]] std::tuple<std::unordered_map<int64_t, RegistryPid>, std::unordered_map<int64_t, int64_t>, std::unordered_map<int64_t, int64_t>> reg_track_peer(int64_t peer_nid, RegistryPid peer_reg, std::unordered_map<int64_t, RegistryPid> peers, std::unordered_map<int64_t, int64_t> peer_rmons, std::unordered_map<int64_t, int64_t> node_rmons) {
  const auto had_old = al_has(node_rmons, peer_nid);
  const auto old_ref = al_if(al_truthy(had_old), [&]() { return al_get(node_rmons, peer_nid); }, [&]() { return int64_t{0}; });
  [[maybe_unused]] const auto _dm = al_if(al_truthy(had_old), [&]() { return demonitor(old_ref); }, [&]() { return nullptr; });
  const auto peer_rmons1 = al_if(al_truthy(had_old), [&]() { return al_del(peer_rmons, old_ref); }, [&]() { return peer_rmons; });
  const auto node_rmons1 = al_if(al_truthy(had_old), [&]() { return al_del(node_rmons, peer_nid); }, [&]() { return node_rmons; });
  const auto peers1 = al_put(peers, peer_nid, peer_reg);
  const auto mref = al_monitor(peer_reg);
  if (al_is_int(mref)) {
    const int64_t r = al_fx_add(mref, int64_t{0});
    return std::make_tuple(
      peers1,
      al_put(peer_rmons1, r, peer_nid),
      al_put(node_rmons1, peer_nid, r)
    );
  } else {
    return std::make_tuple(peers1, peer_rmons1, node_rmons1);
  }
}

/// Bound dynamic wire integers before passing them to fixnum operations.
// local
template <typename A = AlVal>
[[nodiscard]] bool wire_id_ok(A field, int64_t min_val, int64_t max_val) {
  const auto n = al_if((int64_t{0} == int64_t{1}), [&]() { return al_sym("wire"); }, [&]() { return field; });
  return (al_is_int(n) && (n >= min_val) && (n <= max_val));
}

/// Alien exposes no PID node accessor; the canonical #<pid:N.A> prefix gives the exact node.
// local
template <typename M = AlVal>
[[nodiscard]] bool pid_on_node(AlPid<M> p, int64_t nid) {
  return al_string_eq_at(al_format_sexp(p), int64_t{0}, al_cat("#<pid:", al_str(nid), "."));
}

/// Main registry actor event loop handling local commands, peer gossip, and :DOWN eviction.
// local
// effects: (!net !actors !try)
[[nodiscard]] AlSym reg_loop(int64_t my_nid, int64_t my_port, RegistryNames state, std::unordered_map<int64_t, RegistryPid> peers, std::unordered_map<int64_t, int64_t> peer_rmons, std::unordered_map<int64_t, int64_t> node_rmons, std::unordered_map<std::string, PendingPeer> pending) {
  const auto names = al_at_c<0>(state);
  const auto xar_m = al_recv();
  if (al_is_pair(xar_m) &&
    al_eq(al_head(xar_m), al_sym("cmd-register")) &&
    (al_is_pair(al_tail(xar_m)) &&
      (al_is_pair(al_tail(al_tail(xar_m))) &&
        (al_is_pair(al_tail(al_tail(al_tail(xar_m)))) &&
          al_is_null(al_tail(al_tail(al_tail(al_tail(xar_m))))))))) {
    const auto reply_to = al_head(al_tail(xar_m));
    const auto nm = al_head(al_tail(al_tail(xar_m)));
    const auto tp = al_head(al_tail(al_tail(al_tail(xar_m))));
    if (al_is_pid(reply_to) && al_is_str(nm) && al_is_pid(tp)) {
      const auto upd = reg_bind_name(nm, tp, my_nid, state);
      (void)(broadcast_peers(peers, al_list(al_sym("peer-reg"), nm, tp)));
      (void)(reg_send(reply_to, al_list(al_sym("reg-ok"), nm, true)));
      return reg_loop(my_nid, my_port, upd, peers, peer_rmons, node_rmons, pending);
    }
  }
  if (al_is_pair(xar_m) &&
    al_eq(al_head(xar_m), al_sym("cmd-whereis")) &&
    (al_is_pair(al_tail(xar_m)) &&
      (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
    const auto reply_to = al_head(al_tail(xar_m));
    const auto nm = al_head(al_tail(al_tail(xar_m)));
    if (al_is_pid(reply_to) && al_is_str(nm)) {
      const auto res = al_map_get_or(names, nm, nullptr);
      (void)(reg_send(reply_to, al_list(al_sym("whereis-reply"), nm, res)));
      return reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, pending);
    }
  }
  if (al_is_pair(xar_m) &&
    al_eq(al_head(xar_m), al_sym("cmd-unregister")) &&
    (al_is_pair(al_tail(xar_m)) &&
      (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
    const auto reply_to = al_head(al_tail(xar_m));
    const auto nm = al_head(al_tail(al_tail(xar_m)));
    if (al_is_pid(reply_to) && al_is_str(nm)) {
      const auto old_pid = al_map_get_or(names, nm, nullptr);
      const auto upd = reg_unbind_name(nm, state);
      if (al_is_pid(old_pid)) {
        (void)(broadcast_peers(peers, al_list(al_sym("peer-unreg"), nm, old_pid)));
      }
      (void)(reg_send(reply_to, al_list(al_sym("unreg-ok"), nm, al_is_pid(old_pid))));
      return reg_loop(my_nid, my_port, upd, peers, peer_rmons, node_rmons, pending);
    }
  }
  if (al_is_pair(xar_m) &&
    al_eq(al_head(xar_m), al_sym("cmd-nodes")) &&
    (al_is_pair(al_tail(xar_m)) && al_is_null(al_tail(al_tail(xar_m))))) {
    const auto reply_to = al_head(al_tail(xar_m));
    if (al_is_pid(reply_to)) {
      (void)(reg_send(reply_to, al_list(al_sym("nodes-reply"), al_cons(my_nid, al_map_keys(peers)))));
      return reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, pending);
    }
  }
  if (al_is_pair(xar_m) &&
    al_eq(al_head(xar_m), al_sym("cmd-add-peer")) &&
    (al_is_pair(al_tail(xar_m)) &&
      (al_is_pair(al_tail(al_tail(xar_m))) &&
        (al_is_pair(al_tail(al_tail(al_tail(xar_m)))) &&
          (al_is_pair(al_tail(al_tail(al_tail(al_tail(xar_m))))) &&
            al_is_null(al_tail(al_tail(al_tail(al_tail(al_tail(xar_m))))))))))) {
    const auto waiter = al_head(al_tail(xar_m));
    const auto peer_nid = al_head(al_tail(al_tail(xar_m)));
    const auto peer_host = al_head(al_tail(al_tail(al_tail(xar_m))));
    const auto peer_reg = al_head(al_tail(al_tail(al_tail(al_tail(xar_m)))));
    if (al_is_pid(waiter) && pid_on_node(waiter, my_nid)) {
      if (wire_id_ok(peer_nid, int64_t{1}, int64_t{4294967294LL}) &&
        (!(al_equal(peer_nid, my_nid))) &&
        al_is_str(peer_host) &&
        al_is_pid(peer_reg) &&
        (!(al_equal(peer_reg, al_self()))) &&
        pid_on_node(peer_reg, peer_nid) &&
        reg_send(
          peer_reg,
          al_list(
            al_sym("peer-hello"),
            my_nid,
            peer_host,
            my_port,
            al_self(),
            names_to_alist(names),
            waiter
          )
        )) {
        return reg_loop(
          my_nid,
          my_port,
          state,
          peers,
          peer_rmons,
          node_rmons,
          al_put(pending, al_format_sexp(waiter), pending_peer(peer_nid, peer_reg))
        );
      } else {
        (void)(reg_send(waiter, al_list(al_sym("peer-connected"), nullptr)));
        return reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, pending);
      }
    }
  }
  if (al_is_pair(xar_m) &&
    al_eq(al_head(xar_m), al_sym("cmd-cancel-peer")) &&
    (al_is_pair(al_tail(xar_m)) && al_is_null(al_tail(al_tail(xar_m))))) {
    const auto waiter = al_head(al_tail(xar_m));
    if (al_is_pid(waiter) && pid_on_node(waiter, my_nid)) {
      return reg_loop(
        my_nid,
        my_port,
        state,
        peers,
        peer_rmons,
        node_rmons,
        al_del(pending, al_format_sexp(waiter))
      );
    }
  }
  if (al_is_pair(xar_m) &&
    al_eq(al_head(xar_m), al_sym("cmd-confirm-peer")) &&
    (al_is_pair(al_tail(xar_m)) && al_is_null(al_tail(al_tail(xar_m))))) {
    const auto waiter = al_head(al_tail(xar_m));
    if (al_is_pid(waiter) && pid_on_node(waiter, my_nid)) {
      const auto key = al_format_sexp(waiter);
      const auto attempt = al_map_get_or(pending, key, nullptr);
      if (al_is_vec(attempt) && al_truthy(al_at_c<2>(attempt))) {
        const auto pupd = reg_track_peer(al_at_c<0>(attempt), al_at_c<1>(attempt), peers, peer_rmons, node_rmons);
        const auto mupd = reg_merge_alist(al_at_c<3>(attempt), my_nid, state);
        return reg_loop(
          my_nid,
          my_port,
          mupd,
          al_at_c<0>(pupd),
          al_at_c<1>(pupd),
          al_at_c<2>(pupd),
          al_del(pending, key)
        );
      } else {
        return reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, pending);
      }
    }
  }
  if (al_is_pair(xar_m) &&
    al_eq(al_head(xar_m), al_sym("peer-hello")) &&
    (al_is_pair(al_tail(xar_m)) &&
      (al_is_pair(al_tail(al_tail(xar_m))) &&
        (al_is_pair(al_tail(al_tail(al_tail(xar_m)))) &&
          (al_is_pair(al_tail(al_tail(al_tail(al_tail(xar_m))))) &&
            (al_is_pair(al_tail(al_tail(al_tail(al_tail(al_tail(xar_m)))))) &&
              (al_is_pair(al_tail(al_tail(al_tail(al_tail(al_tail(al_tail(xar_m))))))) &&
                al_is_null(al_tail(al_tail(al_tail(al_tail(al_tail(al_tail(al_tail(xar_m))))))))))))))) {
    const auto from_nid = al_head(al_tail(xar_m));
    const auto from_host = al_head(al_tail(al_tail(xar_m)));
    const auto from_port = al_head(al_tail(al_tail(al_tail(xar_m))));
    const auto from_reg = al_head(al_tail(al_tail(al_tail(al_tail(xar_m)))));
    const auto from_alist = al_head(al_tail(al_tail(al_tail(al_tail(al_tail(xar_m))))));
    const auto waiter = al_head(al_tail(al_tail(al_tail(al_tail(al_tail(al_tail(xar_m)))))));
    if (wire_id_ok(from_nid, int64_t{1}, int64_t{4294967294LL}) &&
      (!(al_equal(from_nid, my_nid))) &&
      al_is_str(from_host) &&
      wire_id_ok(from_port, int64_t{0}, int64_t{65535}) &&
      al_is_pid(from_reg) &&
      pid_on_node(from_reg, from_nid) &&
      (al_is_pair(from_alist) || al_is_null(from_alist)) &&
      al_is_pid(waiter) &&
      pid_on_node(waiter, from_nid)) {
      if ((!(al_has(peers, from_nid))) && (from_port > int64_t{0})) {
        (void)(al_try([=]() -> AlVal {
          return al_node_connect(from_nid, from_host, from_port);
        }));
      }
      if (reg_send(
        from_reg,
        al_list(al_sym("peer-hello-ack"), my_nid, al_self(), names_to_alist(names), waiter)
      )) {
        const auto pupd = reg_track_peer(from_nid, from_reg, peers, peer_rmons, node_rmons);
        const auto mupd = reg_merge_alist(from_alist, my_nid, state);
        return reg_loop(
          my_nid,
          my_port,
          mupd,
          al_at_c<0>(pupd),
          al_at_c<1>(pupd),
          al_at_c<2>(pupd),
          pending
        );
      } else {
        return reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, pending);
      }
    }
  }
  if (al_is_pair(xar_m) &&
    al_eq(al_head(xar_m), al_sym("peer-hello-ack")) &&
    (al_is_pair(al_tail(xar_m)) &&
      (al_is_pair(al_tail(al_tail(xar_m))) &&
        (al_is_pair(al_tail(al_tail(al_tail(xar_m)))) &&
          (al_is_pair(al_tail(al_tail(al_tail(al_tail(xar_m))))) &&
            al_is_null(al_tail(al_tail(al_tail(al_tail(al_tail(xar_m))))))))))) {
    const auto from_nid = al_head(al_tail(xar_m));
    const auto from_reg = al_head(al_tail(al_tail(xar_m)));
    const auto from_alist = al_head(al_tail(al_tail(al_tail(xar_m))));
    const auto waiter = al_head(al_tail(al_tail(al_tail(al_tail(xar_m)))));
    if (wire_id_ok(from_nid, int64_t{1}, int64_t{4294967294LL}) &&
      al_is_pid(from_reg) &&
      (al_is_pair(from_alist) || al_is_null(from_alist)) &&
      al_is_pid(waiter)) {
      const auto key = al_format_sexp(waiter);
      const auto attempt = al_map_get_or(pending, key, nullptr);
      if (al_is_vec(attempt) &&
        (!al_truthy(al_at_c<2>(attempt))) &&
        al_equal(from_nid, al_at_c<0>(attempt)) &&
        al_equal(from_reg, al_at_c<1>(attempt)) &&
        reg_send(waiter, al_list(al_sym("peer-connected"), true))) {
        return reg_loop(
          my_nid,
          my_port,
          state,
          peers,
          peer_rmons,
          node_rmons,
          al_put(pending, key, std::vector<AlVal>{from_nid, from_reg, true, from_alist})
        );
      } else {
        return reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, pending);
      }
    }
  }
  if (al_is_pair(xar_m) &&
    al_eq(al_head(xar_m), al_sym("peer-reg")) &&
    (al_is_pair(al_tail(xar_m)) &&
      (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
    const auto nm = al_head(al_tail(xar_m));
    const auto tp = al_head(al_tail(al_tail(xar_m)));
    if (al_is_str(nm) && al_is_pid(tp)) {
      return reg_loop(
        my_nid,
        my_port,
        reg_bind_name(nm, tp, my_nid, state),
        peers,
        peer_rmons,
        node_rmons,
        pending
      );
    }
  }
  if (al_is_pair(xar_m) &&
    al_eq(al_head(xar_m), al_sym("peer-unreg")) &&
    (al_is_pair(al_tail(xar_m)) &&
      (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
    const auto nm = al_head(al_tail(xar_m));
    const auto tp = al_head(al_tail(al_tail(xar_m)));
    if (al_is_str(nm) && al_is_pid(tp)) {
      return reg_loop(
        my_nid,
        my_port,
        al_if(al_equal(al_map_get_or(names, nm, nullptr), tp), [&]() { return reg_unbind_name(nm, state); }, [&]() { return state; }),
        peers,
        peer_rmons,
        node_rmons,
        pending
      );
    }
  }
  if (al_is_pair(xar_m) &&
    al_eq(al_head(xar_m), al_sym("down")) &&
    (al_is_pair(al_tail(xar_m)) &&
      (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
    const auto dead_pid = al_head(al_tail(xar_m));
    [[maybe_unused]] const auto _reason = al_head(al_tail(al_tail(xar_m)));
    if (al_is_pid(dead_pid)) {
      const auto key = local_watch_key(dead_pid, my_nid);
      const auto victims = find_names_for_pid(al_map_keys(names), names, my_nid, key, {});
      const auto retired = std::vector<AlVal>{
        names,
        al_at_c<1>(state),
        al_at_c<2>(state),
        al_del(al_at_c<3>(state), key),
      };
      const auto upd = evict_names_loop(victims, retired, peers);
      return reg_loop(my_nid, my_port, upd, peers, peer_rmons, node_rmons, pending);
    }
  }
  if (al_is_pair(xar_m) &&
    al_eq(al_head(xar_m), al_sym(":down")) &&
    (al_is_pair(al_tail(xar_m)) &&
      (al_is_pair(al_tail(al_tail(xar_m))) &&
        (al_is_pair(al_tail(al_tail(al_tail(xar_m)))) &&
          al_is_null(al_tail(al_tail(al_tail(al_tail(xar_m))))))))) {
    const auto ref = al_head(al_tail(xar_m));
    const auto dead_pid = al_head(al_tail(al_tail(xar_m)));
    [[maybe_unused]] const auto _reason = al_head(al_tail(al_tail(al_tail(xar_m))));
    if (al_is_int(ref) && al_is_pid(dead_pid)) {
      const auto rmon_names = al_at_c<1>(state);
      const auto name_rmons = al_at_c<2>(state);
      const auto nm = al_map_get_or(rmon_names, ref, "");
      const auto evict_nm = (al_has(rmon_names, ref) &&
        al_equal(al_map_get_or(name_rmons, nm, nullptr), ref) &&
        al_equal(al_map_get_or(names, nm, nullptr), dead_pid));
      const auto rmon_names1 = al_if(al_truthy(evict_nm), [&]() { return al_del(rmon_names, ref); }, [&]() { return rmon_names; });
      const auto names1 = al_if(al_truthy(evict_nm), [&]() { return al_del(names, nm); }, [&]() { return names; });
      const auto name_rmons1 = al_if(al_truthy(evict_nm), [&]() { return al_del(name_rmons, nm); }, [&]() { return name_rmons; });
      const auto pnid = al_map_get_or(peer_rmons, ref, int64_t{-1});
      const auto evict_peer = ((pnid >= int64_t{0}) &&
        al_equal(al_map_get_or(node_rmons, pnid, nullptr), ref) &&
        al_equal(al_map_get_or(peers, pnid, nullptr), dead_pid));
      const auto peer_rmons1 = al_if(al_truthy(evict_peer), [&]() { return al_del(peer_rmons, ref); }, [&]() { return peer_rmons; });
      const auto peers1 = al_if(al_truthy(evict_peer), [&]() { return al_del(peers, pnid); }, [&]() { return peers; });
      const auto node_rmons1 = al_if(al_truthy(evict_peer), [&]() { return al_del(node_rmons, pnid); }, [&]() { return node_rmons; });
      return reg_loop(
        my_nid,
        my_port,
        std::make_tuple(names1, rmon_names1, name_rmons1, al_at_c<3>(state)),
        peers1,
        peer_rmons1,
        node_rmons1,
        pending
      );
    }
  }
  if (al_is_pair(xar_m) &&
    al_eq(al_head(xar_m), al_sym("cmd-stop")) &&
    (al_is_pair(al_tail(xar_m)) && al_is_null(al_tail(al_tail(xar_m))))) {
    const auto reply_to = al_head(al_tail(xar_m));
    if (al_is_pid(reply_to)) {
      (void)(demonitor_map_refs(al_map_keys(al_at_c<2>(state)), al_at_c<2>(state)));
      (void)(demonitor_map_refs(al_map_keys(node_rmons), node_rmons));
      (void)(reg_send(reply_to, al_list(al_sym("stopped"), true)));
      return al_sym("stopped");
    }
  }
  return reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, pending);
}

/// Emit a registry request followed by a selective receive with the common five-second timeout.
/// The caller supplies the reply pattern, guard, and timeout fallback.
// macro
[[nodiscard]] AlVal cluster_reg_rpc(auto cluster, auto msg_form, auto clause, auto fallback) {
  return al_list(
    al_sym("progn"),
    al_list(al_sym("send-wire"), al_list(al_sym("clusternode-reg-pid"), cluster), msg_form),
    al_list(
      al_sym("recv-match"),
      clause,
      al_list(al_list(al_sym(":after"), int64_t{5000}), fallback)
    )
  );
}

/// Start a local ACR distributed node listener on (node-id, port) and spawn its registry actor.
// effects: (!net !actors !try)
[[nodiscard]] ClusterNode cluster_start(int64_t node_id, int64_t port) {
  (void)(al_node_listen(node_id, port));
  const std::unordered_map<std::string, ServicePid> names = {};
  const std::unordered_map<int64_t, std::string> rmon_names = {};
  const std::unordered_map<std::string, int64_t> name_rmons = {};
  const std::unordered_map<std::string, bool> local_watchers = {};
  const auto parent = al_self();
  const auto rpid = al_spawn([=]() -> AlVal {
    (void)(al_send(parent, al_list(al_sym("reg-ready"), al_self())));
    return reg_loop(
      node_id,
      port,
      std::make_tuple(names, rmon_names, name_rmons, local_watchers),
      {},
      {},
      {},
      {}
    );
  }, nullptr);
  const auto xar_msg = al_recv_timeout(int64_t{5000}); // recv-match
  if (al_is_null(xar_msg)) {
    throw std::runtime_error(al_str("cluster-start: registry startup timeout"));
  } else {
    const auto xar_m = al_at_c<1>(xar_msg);
    if (al_is_pair(xar_m) &&
      al_eq(al_head(xar_m), al_sym("reg-ready")) &&
      (al_is_pair(al_tail(xar_m)) && al_is_null(al_tail(al_tail(xar_m))))) {
      const auto p = al_head(al_tail(xar_m));
      return make_clusternode(node_id, port, p);
    }
    return {};
  }
}

/// Return the registry coordinator actor pid of a running ClusterNode.
[[nodiscard]] RegistryPid cluster_reg_pid(ClusterNode cluster) {
  return cluster.reg_pid;
}

/// A private wire waiter bounds ACK delivery and isolates responses from later attempts.
// local
// effects: !actors
template <typename M = AlVal>
[[nodiscard]] bool await_peer(AlPid<M> caller) {
  const auto ok = [&]() -> AlVal {
    const auto xar_msg = al_recv_timeout(int64_t{5000}); // recv-match
    if (al_is_null(xar_msg)) {
      return nullptr;
    } else {
      const auto xar_m = al_at_c<1>(xar_msg);
      if (al_is_pair(xar_m) &&
        al_eq(al_head(xar_m), al_sym("peer-connected")) &&
        (al_is_pair(al_tail(xar_m)) && al_is_null(al_tail(al_tail(xar_m))))) {
        const auto success = al_head(al_tail(xar_m));
        return (!al_is_null(success));
      }
      return nullptr;
    }
  }();
  return send_wire(caller, al_list(al_sym("connect-result"), al_self(), ok));
}

/// Connect a remote registry, publishing it only after its matching handshake ack.
// effects: (!net !actors)
[[nodiscard]] bool cluster_connect(ClusterNode cluster, int64_t peer_node_id, std::string host, int64_t peer_port, RegistryPid peer_reg_pid) {
  const auto reg = cluster.reg_pid;
  if ((peer_node_id < int64_t{1}) ||
    (peer_node_id > int64_t{4294967294LL}) ||
    (peer_node_id == cluster.node_id) ||
    al_equal(peer_reg_pid, reg) ||
    (!(pid_on_node(peer_reg_pid, peer_node_id)))) {
    return false;
  } else {
    [[maybe_unused]] const auto _dial = al_node_connect(peer_node_id, host, peer_port);
    const auto caller = al_self();
    const auto waiter = al_spawn([=]() -> AlVal {
      return await_peer(caller);
    }, nullptr);
    [[maybe_unused]] const auto _request = send_wire(
      reg,
      al_list(al_sym("cmd-add-peer"), waiter, peer_node_id, host, peer_reg_pid)
    );
    const auto ok = [&]() -> AlVal {
      const auto xar_msg = al_recv_timeout(int64_t{6000}); // recv-match
      if (al_is_null(xar_msg)) {
        return nullptr;
      } else {
        const auto xar_m = al_at_c<1>(xar_msg);
        if (al_is_pair(xar_m) &&
          al_eq(al_head(xar_m), al_sym("connect-result")) &&
          (al_is_pair(al_tail(xar_m)) &&
            (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
          const auto attempt = al_head(al_tail(xar_m));
          const auto success = al_head(al_tail(al_tail(xar_m)));
          if (al_equal(attempt, waiter)) {
            return (!al_is_null(success));
          }
        }
        return nullptr;
      }
    }();
    (void)(send_wire(
      reg,
      al_list(
        (al_truthy(ok) ? al_sym("cmd-confirm-peer") : al_sym("cmd-cancel-peer")),
        waiter
      )
    ));
    return al_truthy(ok);
  }
}

/// Register target-pid under global cluster name, replicating to peers and monitoring target-pid for exit.
// effects: !actors
template <typename M = AlVal>
[[nodiscard]] bool cluster_register(ClusterNode cluster, std::string name, AlPid<M> target_pid) {
  return al_truthy(cluster_reg_rpc(
    cluster,
    al_list(al_sym("cmd-register"), al_self(), name, target_pid),
    (al_list(al_sym("reg-ok"), nm, ok))(al_sym(":when"), al_equal(nm, name), (!al_is_null(ok))),
    nullptr
  ));
}

/// Look up the live pid (local or remote) registered under name across the cluster, or return nil.
// effects: !actors
template <typename M = AlVal>
[[nodiscard]] std::optional<AlPid<M>> cluster_whereis(ClusterNode cluster, std::string name) {
  return cluster_reg_rpc(
    cluster,
    al_list(al_sym("cmd-whereis"), al_self(), name),
    (al_list(al_sym("whereis-reply"), nm, res))(al_sym(":when"), al_equal(nm, name), al_if(al_is_pid(res), [&]() { return res; }, [&]() { return nullptr; })),
    nullptr
  );
}

/// Remove name from the cluster registry and propagate unregistration to connected peers.
// effects: !actors
[[nodiscard]] bool cluster_unregister(ClusterNode cluster, std::string name) {
  return al_truthy(cluster_reg_rpc(
    cluster,
    al_list(al_sym("cmd-unregister"), al_self(), name),
    (al_list(al_sym("unreg-ok"), nm, ok))(al_sym(":when"), al_equal(nm, name), (!al_is_null(ok))),
    nullptr
  ));
}

/// Return the list of currently connected live cluster node IDs (including this node).
// effects: !actors
[[nodiscard]] std::vector<int64_t> cluster_nodes(ClusterNode cluster) {
  return cluster_reg_rpc(
    cluster,
    al_list(al_sym("cmd-nodes"), al_self()),
    (al_list(al_sym("nodes-reply"), ns))(ns),
    al_list(cluster.node_id)
  );
}

/// Cleanly stop the local cluster registry actor and cancel its active remote monitors.
// effects: !actors
[[nodiscard]] bool cluster_stop(ClusterNode cluster) {
  return al_truthy(cluster_reg_rpc(
    cluster,
    al_list(al_sym("cmd-stop"), al_self()),
    (al_list(al_sym("stopped"), ok))((!al_is_null(ok))),
    nullptr
  ));
}

/// Reverse the low four bytes for big-endian frame lengths using one word read or write.
// local
[[nodiscard]] int64_t tls_swap_u32(int64_t n) {
  return (al_shl((n & int64_t{255}), int64_t{24}) | (al_shl((n & int64_t{65280}), int64_t{8}) | ((al_shr(n, int64_t{8}) & int64_t{65280}) | al_shr(n, int64_t{24}))));
}

/// Share one monotonic budget across the header and all payload fragments.
// local
// effects: !io
[[nodiscard]] int64_t tls_frame_deadline(int64_t timeout_ms) {
  if (timeout_ms <= int64_t{0}) {
    return timeout_ms;
  } else {
    return al_fx_add(al_sys_time_ns(), al_fx_mul(((timeout_ms > int64_t{86400000}) ? int64_t{86400000} : timeout_ms), int64_t{1000000}));
  }
}

/// Round positive remaining time up for TLS reads, preserving poll and unlimited modes.
// local
// effects: !io
[[nodiscard]] int64_t tls_frame_ms_left(int64_t deadline) {
  if (deadline <= int64_t{0}) {
    return deadline;
  } else {
    const auto left = al_fx_sub(deadline, al_sys_time_ns());
    if (left <= int64_t{0}) {
      return int64_t{0};
    } else {
      return al_fx_add(al_fx_div(al_fx_sub(left, int64_t{1}), int64_t{1000000}), int64_t{1});
    }
  }
}

/// Read one application record without restarting the frame's timeout budget.
// local
// effects: !io
template <typename R = AlVal>
[[nodiscard]] P tls_read_before(tls::Tlsconnection conn, int64_t deadline) {
  const P result = [&]() -> P {
    const auto ms = tls_frame_ms_left(deadline);
    if ((deadline > int64_t{0}) && (ms == int64_t{0})) {
      return nullptr;
    } else {
      return tls::acr_tls_read(conn, ms);
    }
  }();
  al_assert(al_truthy(pair(tls::tlsconnection, r)), "ensures");
  return result;
}

/// Keep the last decrypted record only if it contains unread bytes.
// local
[[nodiscard]] TlsCursor tls_cursor(std::string buf, int64_t off, int64_t n) {
  if (off == n) {
    return al_cons("", int64_t{0});
  } else {
    return TlsCursor{buf, off};
  }
}

/// Gather decrypted records in reverse order, then join once. Bound consecutive empty records,
/// which do not advance the frame.
// local
// effects: !io
[[nodiscard]] std::optional<TlsReadChunk> tls_read_chunks(tls::Tlsconnection conn, int64_t want, int64_t deadline, std::vector<std::string> parts, int64_t empty_left) {
  const auto rd = tls_read_before(conn, deadline);
  if (al_is_null(rd)) {
    return std::nullopt;
  } else if (al_eq(al_tail(rd), al_sym("eof"))) {
    return std::nullopt;
  } else {
    const std::string chunk = al_tail(rd);
    const auto n = al_len(chunk);
    const auto next = al_head(rd);
    if (n == int64_t{0}) {
      if (empty_left == int64_t{0}) {
        return std::nullopt;
      } else {
        return tls_read_chunks(next, want, deadline, parts, al_fx_sub(empty_left, int64_t{1}));
      }
    } else if (n < want) {
      return tls_read_chunks(next, al_fx_sub(want, n), deadline, al_cons(chunk, parts), int64_t{16});
    } else {
      const auto piece = al_if((want == n), [&]() { return chunk; }, [&]() { return al_sub(chunk, int64_t{0}, want); });
      const auto payload = al_if(al_list_empty(parts), [&]() { return piece; }, [&]() { return al_bytes_concat(al_reverse(al_cons(piece, parts))); });
      return al_cons(next, al_cons(payload, tls_cursor(chunk, want, n)));
    }
  }
}

/// Validate the decoded length before accumulating any payload. Consume buffered data in place.
// local
// effects: !io
[[nodiscard]] std::optional<TlsReadChunk> tls_frame_payload(tls::Tlsconnection conn, int64_t deadline, int64_t want, std::string buf, int64_t off) {
  const auto n = al_len(buf);
  const auto end = al_fx_add(off, want);
  if (want > int64_t{4194304}) {
    return std::nullopt;
  } else if (end <= n) {
    return al_cons(conn, al_cons(al_if((want == int64_t{0}), [&]() { return ""; }, [&]() { return al_sub(buf, off, end); }), tls_cursor(buf, end, n)));
  } else {
    return tls_read_chunks(
      conn,
      al_fx_sub(end, n),
      deadline,
      al_if((off == n), [&]() { return nullptr; }, [&]() { return al_list(al_sub(buf, off, n)); }),
      int64_t{16}
    );
  }
}

/// Read the length at the cursor, assembling a separate header only if split across records.
// local
// effects: !io
[[nodiscard]] std::optional<TlsReadChunk> tls_frame_in_buffer(tls::Tlsconnection conn, int64_t deadline, std::string buf, int64_t off, int64_t empty_left) {
  const auto n = al_len(buf);
  const auto have = al_fx_sub(n, off);
  if (have >= int64_t{4}) {
    return tls_frame_payload(
      conn,
      deadline,
      tls_swap_u32(al_bytes_u32_at(buf, off)),
      buf,
      al_fx_add(off, int64_t{4})
    );
  } else if (have > int64_t{0}) {
    const auto header = tls_read_chunks(
      conn,
      al_fx_sub(int64_t{4}, have),
      deadline,
      std::vector<std::string>{al_sub(buf, off, n)},
      int64_t{16}
    );
    if (al_is_null(header)) {
      return std::nullopt;
    } else {
      const auto data = al_tail(header);
      const auto cursor = al_tail(data);
      return tls_frame_payload(
        al_head(header),
        deadline,
        tls_swap_u32(al_bytes_u32_at(al_head(data), int64_t{0})),
        al_head(cursor),
        al_tail(cursor)
      );
    }
  } else if (empty_left == int64_t{0}) {
    return std::nullopt;
  } else {
    const auto rd = tls_read_before(conn, deadline);
    if (al_is_null(rd) || al_eq(al_tail(rd), al_sym("eof"))) {
      return std::nullopt;
    } else {
      return tls_frame_in_buffer(
        al_head(rd),
        deadline,
        al_tail(rd),
        int64_t{0},
        al_fx_sub(empty_left, int64_t{1})
      );
    }
  }
}

/// Bound the entire frame read; nil is terminal and the caller must release the socket.
// local
// effects: !io
[[nodiscard]] std::optional<TlsReadChunk> tls_read_frame(tls::Tlsconnection conn, int64_t timeout_ms, TlsCursor cursor) {
  return tls_frame_in_buffer(
    conn,
    tls_frame_deadline(timeout_ms),
    al_head(cursor),
    al_tail(cursor),
    int64_t{16}
  );
}

/// Close a TLS connection and yield nil on terminal frame or RPC failures.
// macro
[[nodiscard]] AlVal tls_close_nil(auto conn) {
  return al_quasiquote(sexp(al_sym("progn"), sexp(al_sym("tls/acr-tls-close"), al_unquote(conn)), nullptr));
}

/// Write one length-prefixed frame ([u32-be len][payload], max 4 MiB) over TLS 1.3.
/// Packs header and payload into minimum TLS records so each frame avoids extra record crypto/syscalls.
/// Returning nil is always terminal and closes the underlying socket (including >4 MiB errors).
// local
// effects: !io
[[nodiscard]] std::optional<tls::Tlsconnection> tls_write_frame(tls::Tlsconnection conn, std::string payload) {
  const auto plen = al_len(payload);
  if ((plen < int64_t{0}) || (plen > int64_t{4194304})) {
    return tls_close_nil(conn);
  } else {
    return tls::acr_tls_write(conn, al_cat(al_bytes_u32(tls_swap_u32(plen)), payload));
  }
}

/// Serve persistent length-prefixed encrypted RPC frames on one accepted TLS 1.3 connection.
/// Closes the accepted socket on EOF, read/frame errors, handler exceptions, and >4 MiB replies.
// local
// effects: (!io !try !e)
[[nodiscard]] bool tls_conn_loop(tls::Tlsconnection conn, std::function<std::string(std::string)> handler, TlsCursor cursor) {
  const auto fr = tls_read_frame(conn, int64_t{30000}, cursor);
  if (al_is_null(fr)) {
    return al_truthy(tls::acr_tls_close(conn));
  } else {
    const auto conn1 = al_head(fr);
    const auto req = al_head(al_tail(fr));
    const auto rest = al_tail(al_tail(fr));
    const auto hr = al_try([=]() -> AlVal {
      return handler(req);
    });
    if (!(al_is_vec(hr) && al_eq(al_at_c<0>(hr), al_sym("ok")) && al_is_str(al_at_c<1>(hr)))) {
      return al_truthy(tls_close_nil(conn1));
    } else {
      const std::string resp = al_at_c<1>(hr);
      const auto conn2 = tls_write_frame(conn1, resp);
      if (al_is_null(conn2)) {
        return false;
      } else {
        return tls_conn_loop((*conn2), handler, rest);
      }
    }
  }
}

/// Bound on one accepted tunnel's TLS 1.3 server handshake, run in its own actor.
// local
[[nodiscard]] int64_t tls_handshake_ms() {
  return int64_t{10000};
}

/// End-to-end handshake deadline checked on each acceptor sweep, including stalled handshake writes.
// local
[[nodiscard]] int64_t tls_handshake_deadline_ns() {
  return int64_t{15000000000LL};
}

/// Maximum concurrent in-flight TLS handshakes per listener; further accepts are closed at once so a
/// burst of stalled peers cannot exhaust the shared socket table or actor budget.
// local
[[nodiscard]] int64_t tls_max_handshakes() {
  return int64_t{64};
}

/// Accept poll interval so handshake completions, deadlines, and 'stop are serviced while idle.
// local
[[nodiscard]] int64_t tls_accept_poll_ms() {
  return int64_t{1000};
}

/// Complete one accepted socket's TLS 1.3 handshake off the accept loop, report completion to the
/// accept actor, then serve its frames (a failed handshake or an unreportable completion closes the fd).
// local
// effects: (!io !fs-ro !actors !try !e)
[[nodiscard]] bool tls_handshake_conn(int64_t fd, std::string cert_der, std::string priv_seed, std::function<std::string(std::string)> handler, AlPid<TlsAccMsg> acceptor) {
  (void)(al_try([=]() -> AlVal {
    const auto conn = tls::acr_tls_accept_fd(fd, cert_der, priv_seed, tls_handshake_ms());
    if (al_is_null(conn)) {
      return nullptr;
    } else {
      (void)(al_send(acceptor, fd));
      return tls_conn_loop(conn, handler, al_cons("", int64_t{0}));
    }
  }));
  return al_truthy(net::acr_tcp_close(fd));
}

/// Forget a worker after its socket was closed, including any occupied handshake slot.
// local
[[nodiscard]] TlsAccState tls_acc_remove(TlsAccState st, int64_t fd) {
  const auto conns = st.conns;
  return make_tlsaccstate(
    st.stop,
    al_del(st.hs, fd),
    al_del(conns, fd),
    al_del(st.fds, al_get(conns, fd)),
    st.next_sweep
  );
}

/// Apply a stop, handshake completion, or worker exit; close the fd even on an abnormal exit.
// local
// effects: !io
[[nodiscard]] TlsAccState tls_acc_apply(TlsAccState st, TlsAccMsg msg) {
  const auto xar_m = msg;
  if (al_eq(xar_m, al_sym("stop"))) {
    return tlsaccstate_with_stop(st, true);
  }
  if (al_is_pair(xar_m) &&
    al_eq(al_head(xar_m), al_sym("down")) &&
    (al_is_pair(al_tail(xar_m)) &&
      (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
    const auto p = al_head(al_tail(xar_m));
    const auto fds = st.fds;
    if (al_is_pid(p) && al_has(fds, p)) {
      const auto fd = al_get(fds, p);
      (void)(net::acr_tcp_close(fd));
      return tls_acc_remove(st, fd);
    } else {
      return st;
    }
  }
  if (al_is_int(msg)) {
    return tlsaccstate_with_hs(st, al_del(st.hs, msg));
  } else {
    return st;
  }
}

/// Process messages until the mailbox empties or a stop arrives, including during accept backoff.
// local
// effects: (!io !actors)
[[nodiscard]] TlsAccState tls_acc_drain(TlsAccState st, int64_t wait_ms) {
  if (al_truthy(st.stop)) {
    return st;
  } else {
    const auto m = recv_timeout(wait_ms);
    if (al_is_pair(m)) {
      return tls_acc_drain(tls_acc_apply(st, al_tail(m)), int64_t{0});
    } else {
      return st;
    }
  }
}

/// Cancel a worker and close its generation-checked socket to wake any pending I/O.
// local
// effects: (!io !actors)
[[nodiscard]] bool tls_close_worker(AlPid<AlSym> p, int64_t fd) {
  (void)(sup::exit_actor(p, al_sym("kill")));
  return al_truthy(net::acr_tcp_close(fd));
}

/// Drop closed sockets even if a down notice was lost; cancel handshakes past the cutoff.
// local
// effects: (!io !actors)
[[nodiscard]] TlsAccState tls_reap_conns(TlsAccState st, std::vector<int64_t> ks, int64_t cutoff_ns) {
  if (al_list_empty(ks)) {
    return st;
  } else {
    const auto fd = al_head(ks);
    const auto hs = st.hs;
    const auto st1 = [&]() -> AlVal {
      if (al_is_null(net::acr_tcp_read_opt(fd, int64_t{0}, int64_t{0}))) {
        return tls_acc_remove(st, fd);
      } else if (al_has(hs, fd) && (al_get(hs, fd) <= cutoff_ns)) {
        (void)(tls_close_worker(al_narrow<AlPid<AlSym>>(al_get(st.conns, fd)), fd));
        return tls_acc_remove(st, fd);
      } else {
        return st;
      }
    }();
    return tls_reap_conns(st1, al_tail(ks), cutoff_ns);
  }
}

/// Sweep at most once per poll interval, even while accepts are continuously ready.
// local
// effects: (!io !actors)
[[nodiscard]] TlsAccState tls_reap_expired(TlsAccState st) {
  const auto now = al_sys_time_ns();
  if (now < st.next_sweep) {
    return st;
  } else {
    return tls_reap_conns(
      tlsaccstate_with_next_sweep(
        st,
        al_fx_add(now, al_fx_mul(tls_accept_poll_ms(), int64_t{1000000}))
      ),
      al_map_keys(st.conns),
      al_fx_sub(now, tls_handshake_deadline_ns())
    );
  }
}

/// Release all accepted sockets before the accept actor exits and notifies its stopper.
// local
// effects: (!io !actors)
[[nodiscard]] bool tls_acc_shutdown(std::unordered_map<int64_t, AlPid<AlSym>> conns, std::vector<int64_t> ks) {
  if (al_list_empty(ks)) {
    return true;
  } else {
    const auto fd = al_head(ks);
    (void)(tls_close_worker(al_narrow<AlPid<AlSym>>(al_get(conns, fd)), fd));
    return tls_acc_shutdown(conns, al_tail(ks));
  }
}

/// Admit one accepted socket: close it when at the handshake cap or when spawning or monitoring its
/// worker fails, otherwise start a gated, monitored handshake actor and record it.
// local
// effects: (!io !fs-ro !actors !try !e)
[[nodiscard]] TlsAccState tls_admit(TlsAccState st, int64_t fd, std::string cert_der, std::string priv_seed, std::function<std::string(std::string)> handler) {
  if (al_len(st.hs) >= tls_max_handshakes()) {
    (void)(net::acr_tcp_close(fd));
    return st;
  } else {
    const AlPid<TlsAccMsg> me = al_self();
    const auto sr = al_try([=]() -> AlVal {
      return al_spawn([=]() -> AlVal {
        (void)(al_recv());
        return tls_handshake_conn(fd, cert_der, priv_seed, handler, me);
      }, nullptr);
    });
    if (!(al_is_vec(sr) && al_eq(al_at_c<0>(sr), al_sym("ok")))) {
      (void)(net::acr_tcp_close(fd));
      return st;
    } else {
      const AlPid<AlSym> w = al_at_c<1>(sr);
      const auto mr = al_try([=]() -> AlVal {
        (void)(al_monitor(w));
        (void)(al_send(w, al_sym("go")));
        return true;
      });
      if (!(al_is_vec(mr) && al_eq(al_at_c<0>(mr), al_sym("ok")))) {
        (void)(sup::exit_actor(w, al_sym("kill")));
        (void)(net::acr_tcp_close(fd));
        return st;
      } else {
        return make_tlsaccstate(
          nullptr,
          al_put(st.hs, fd, al_sys_time_ns()),
          al_put(st.conns, fd, w),
          al_put(st.fds, w, fd),
          st.next_sweep
        );
      }
    }
  }
}

/// Stop accepting first, then signal cancellation and close all admitted connections.
// local
// effects: (!io !actors)
[[nodiscard]] bool tls_stop_acceptor(int64_t lfd, TlsAccState st) {
  (void)(net::acr_tcp_close(lfd));
  const auto conns = st.conns;
  return tls_acc_shutdown(conns, al_map_keys(conns));
}

/// Accept TCP peer connections in a green actor loop and admit one handshake + handler actor per tunnel
/// (at most tls-max-handshakes handshaking at once). Continues after handshake failures and exits on
/// 'stop or a closed lfd after killing every connection; transient accept failures (EMFILE) back off
/// after 8 fast errors, and a 'stop arriving during that backoff is never lost.
// local
// effects: (!io !fs-ro !actors !try !e)
[[nodiscard]] bool tls_accept_loop(int64_t lfd, std::string cert_der, std::string priv_seed, std::function<std::string(std::string)> handler, int64_t fast_errs, TlsAccState st0) {
  const auto st = tls_acc_drain(st0, int64_t{0});
  if (al_truthy(st.stop)) {
    return tls_stop_acceptor(lfd, st);
  } else {
    const auto live = tls_reap_expired(st);
    const auto t0 = al_sys_time_ns();
    const auto fd = net::acr_tcp_accept_opt(lfd, tls_accept_poll_ms());
    const auto st2 = tls_acc_drain(live, int64_t{0});
    const auto elapsed = al_fx_sub(al_sys_time_ns(), t0);
    if (al_truthy(st2.stop)) {
      if (!al_is_null(fd)) {
        (void)(net::acr_tcp_close(fd));
      }
      return tls_stop_acceptor(lfd, st2);
    } else if (al_is_null(net::acr_tcp_read_opt(lfd, int64_t{0}, int64_t{0}))) {
      if (!al_is_null(fd)) {
        (void)(net::acr_tcp_close(fd));
      }
      return tls_stop_acceptor(lfd, st2);
    } else if (!al_is_null(fd)) {
      return tls_accept_loop(
        lfd,
        cert_der,
        priv_seed,
        handler,
        int64_t{0},
        tls_admit(st2, fd, cert_der, priv_seed, handler)
      );
    } else if ((elapsed < int64_t{5000000}) && (fast_errs >= int64_t{8})) {
      return tls_accept_loop(
        lfd,
        cert_der,
        priv_seed,
        handler,
        int64_t{0},
        tls_acc_drain(st2, int64_t{20})
      );
    } else {
      return tls_accept_loop(
        lfd,
        cert_der,
        priv_seed,
        handler,
        al_if((elapsed < int64_t{5000000}), [&]() { return al_fx_add(fast_errs, int64_t{1}); }, [&]() { return int64_t{0}; }),
        st2
      );
    }
  }
}

/// Start a TLS 1.3 encrypted inter-node RPC listener (port=0 picks an ephemeral port).
/// Validates certificate, 32-byte Ed25519 private seed, and listener bind synchronously before spawning.
// effects: (!io !fs-ro !actors !try !e)
[[nodiscard]] ClusterTlsListener cluster_tls_listen(int64_t port, std::string cert_der, std::string priv_seed, std::function<std::string(std::string)> handler) {
  const auto pub = tls::acr_tls_cert_pubkey(cert_der);
  if ((al_len(cert_der) > int64_t{262131}) || al_is_null(pub) || (!(al_len(pub) == int64_t{32}))) {
    throw std::runtime_error(al_str("cluster-tls-listen: invalid Ed25519 certificate"));
  } else if (!(al_len(priv_seed) == int64_t{32})) {
    throw std::runtime_error(al_str("cluster-tls-listen: invalid Ed25519 private seed"));
  } else {
    const auto lr = net::acr_tcp_listen_opt(port);
    if (al_is_null(lr)) {
      throw std::runtime_error(al_str(al_cat("cluster-tls-listen: failed to listen on port ", al_str(port))));
    } else {
      const auto lfd = al_head(lr);
      const auto actual_port = al_tail(lr);
      const auto sr = al_try([=]() -> AlVal {
        return al_spawn([=]() -> AlVal {
          return tls_accept_loop(
            lfd,
            cert_der,
            priv_seed,
            handler,
            int64_t{0},
            make_tlsaccstate(nullptr, AlMap{}, AlMap{}, AlMap{}, int64_t{0})
          );
        }, nullptr);
      });
      if (al_eq(al_at_c<0>(sr), al_sym("ok"))) {
        return make_clustertlslistener(lfd, actual_port, cert_der, pub, al_at_c<1>(sr));
      } else {
        (void)(net::acr_tcp_close(lfd));
        throw std::runtime_error(al_str("cluster-tls-listen: could not spawn acceptor"));
      }
    }
  }
}

/// Return the bound TCP port of a running ClusterTlsListener.
[[nodiscard]] int64_t cluster_tls_port(ClusterTlsListener listener) {
  return listener.port;
}

/// Stop the acceptor and close its sockets. Return nil if its exit is not confirmed within 5 s.
// effects: (!io !actors !try)
[[nodiscard]] bool cluster_tls_stop(ClusterTlsListener listener) {
  const auto spid = listener.srv_pid;
  (void)(al_monitor(spid));
  (void)(al_try([=]() -> AlVal {
    return al_send(spid, al_sym("stop"));
  }));
  (void)(net::acr_tcp_close(listener.lfd));
  const auto xar_msg = al_recv_timeout(int64_t{5000}); // recv-match
  if (al_is_null(xar_msg)) {
    return false;
  } else {
    const auto xar_m = al_at_c<1>(xar_msg);
    if (al_is_pair(xar_m) &&
      al_eq(al_head(xar_m), al_sym("down")) &&
      (al_is_pair(al_tail(xar_m)) &&
        (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
      const auto p = al_head(al_tail(xar_m));
      const auto why = al_head(al_tail(al_tail(xar_m)));
      if (al_equal(p, spid)) {
        return (!(al_eq(why, al_sym("error"))));
      }
    }
    return false;
  }
}

/// Open a TLS 1.3 encrypted inter-node tunnel pinned to the peer's 32-byte Ed25519 public key.
/// Rejects any non-32-byte pin or mismatched server certificate key.
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<tls::Tlsconnection> cluster_tls_connect_pinned(std::string host, int64_t port, std::string expected_pub, int64_t timeout_ms) {
  if (!(al_len(expected_pub) == int64_t{32})) {
    return std::nullopt;
  } else {
    return tls::acr_tls_connect_pinned(host, port, expected_pub, timeout_ms);
  }
}

/// Send an encrypted length-prefixed payload over a TLS 1.3 tunnel and await its encrypted reply.
/// Rejects unexpected trailing bytes after the reply frame; nil is terminal and closes the socket cleanly.
// effects: !io
[[nodiscard]] P cluster_tls_send(tls::Tlsconnection conn, std::string payload, int64_t timeout_ms) {
  const P result = [&]() -> P {
    const auto conn1 = tls_write_frame(conn, payload);
    if (al_is_null(conn1)) {
      return nullptr;
    } else {
      const auto fr = tls_read_frame((*conn1), timeout_ms, al_cons("", int64_t{0}));
      if (al_is_null(fr)) {
        return tls_close_nil(conn1);
      } else {
        const auto data = al_tail(fr);
        const auto cursor = al_tail(data);
        if (al_equal(al_head(cursor), "")) {
          return al_cons(al_head(fr), al_head(data));
        } else {
          return tls_close_nil(al_head(fr));
        }
      }
    }
  }();
  al_assert(al_truthy(pair(tls::tlsconnection, str)), "ensures");
  return result;
}

/// Send TLS 1.3 close_notify and close the encrypted inter-node tunnel socket.
// effects: !io
[[nodiscard]] bool cluster_tls_close(tls::Tlsconnection conn) {
  return al_truthy(tls::acr_tls_close(conn));
}

}  // namespace acr_cluster


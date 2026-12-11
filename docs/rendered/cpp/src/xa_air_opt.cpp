// [Alien pure view (cpp) | 140 fns, 0 structs | 0 effectful]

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
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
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

/// Computes 2^k via tail-recursive doubling for AIR-L constant left-shift folding.
[[nodiscard]] AlVal xa_air_opt_pow2_val(int64_t k, auto acc) {
  if (k <= int64_t{0}) {
    return acc;
  } else {
    return xa_air_opt_pow2_val(al_fx_sub(k, int64_t{1}), (acc * int64_t{2}));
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
[[nodiscard]] std::vector<AlVal> xa_air_opt_fmap_inter_loop(XaAirOptStrList keys, AlMap m1, AlMap m2, std::vector<AlVal> acc) {
  if (al_list_empty(keys)) {
    return acc;
  } else {
    const auto vn = al_head(keys);
    const auto fl1 = al_get(m1, vn);
    const auto fl2 = al_get(m2, vn);
    if (al_is_null(fl1) || al_is_null(fl2)) {
      return xa_air_opt_fmap_inter_loop(al_tail(keys), m1, m2, acc);
    } else {
      const auto common = xa_air_opt_facts_inter_loop(fl1, fl2, {});
      return xa_air_opt_fmap_inter_loop(
        al_tail(keys),
        m1,
        m2,
        al_if(al_list_empty(common), [&]() { return acc; }, [&]() { return xa_air_opt_fmap_put(acc, vn, common); })
      );
    }
  }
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
// local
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
// local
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
            return xa_air_opt_fmap_inter_loop(al_map_keys(m1), m1, m2, xa_air_opt_fmap_empty());
          } else {
            return xa_air_opt_fmap_inter_loop(al_map_keys(m2), m2, m1, xa_air_opt_fmap_empty());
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
      const auto h1 = xa_sb_get(k, m1);
      const auto h2 = xa_sb_get(k, m2);
      if ((!al_is_null(h1)) && (!al_is_null(h2)) && al_equal(al_tail(h1), al_tail(h2))) {
        return xa_air_opt_pmap_inter_delta(
          al_tail(k1s),
          k2,
          al_put(seen, k, true),
          m1,
          m2,
          xa_air_opt_pmap_put(acc, k, al_tail(h1))
        );
      } else {
        return xa_air_opt_pmap_inter_delta(al_tail(k1s), k2, al_put(seen, k, true), m1, m2, acc);
      }
    }
  }
}

/// Intersects two scalar maps over an explicit key list when LCA fallback triggers.
[[nodiscard]] std::vector<AlVal> xa_air_opt_pmap_inter_keys(XaAirOptStrList keys, AlMap m1, AlMap m2, std::vector<AlVal> acc) {
  if (al_list_empty(keys)) {
    return acc;
  } else {
    const auto k = al_head(keys);
    const auto h1 = xa_sb_get(k, m1);
    const auto h2 = xa_sb_get(k, m2);
    if ((!al_is_null(h1)) && (!al_is_null(h2)) && al_equal(al_tail(h1), al_tail(h2))) {
      return xa_air_opt_pmap_inter_keys(
        al_tail(keys),
        m1,
        m2,
        xa_air_opt_pmap_put(acc, k, al_tail(h1))
      );
    } else {
      return xa_air_opt_pmap_inter_keys(al_tail(keys), m1, m2, acc);
    }
  }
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
            return xa_air_opt_pmap_inter_keys(al_map_keys(m1), m1, m2, xa_air_opt_pmap_empty());
          } else {
            return xa_air_opt_pmap_inter_keys(al_map_keys(m2), m2, m1, xa_air_opt_pmap_empty());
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

/// Copies the known-unchanged prefix onto a reversed operand accumulator without looking up any substitutions.
// local
[[nodiscard]] AlVal xa_air_opt_subst_ops_prefix_rev(auto ops, auto until, auto acc) {
  if (al_eq(ops, until)) {
    return acc;
  } else {
    return xa_air_opt_subst_ops_prefix_rev(al_tail(ops), until, al_cons(al_head(ops), acc));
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
        al_cons(next, xa_air_opt_subst_ops_prefix_rev(orig, ops, nullptr))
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

/// Checks whether any fact in a list is a ("len-of" v) whose referenced variable appears in subst.
[[nodiscard]] AlVal xa_air_opt_subst_facts_need_p(auto facts, auto subst) {
  if (al_is_null(facts)) {
    return nullptr;
  } else if (al_is_pair(al_head(facts)) &&
    al_equal(al_head(al_head(facts)), "len-of") &&
    al_is_pair(al_tail(al_head(facts))) &&
    al_has(subst, al_nth(int64_t{1}, al_head(facts)))) {
    return true;
  } else {
    return xa_air_opt_subst_facts_need_p(al_tail(facts), subst);
  }
}

/// Rewrites ("len-of" v) variable references inside an instruction's fact list through subst (dropping non-var rewrites).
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
    const auto ds = xa_air_inst_dsts(ins);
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
      const auto op = xa_air_inst_op(ins);
      const auto facts = xa_air_inst_facts(ins);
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
    const auto bid = xa_air_blk_id(blk0);
    if ((!al_truthy(full_p)) && (!(al_equal(bid, b)))) {
      return nullptr;
    } else {
      const auto bname = xa_air_blk_name(blk0);
      const auto bps = xa_air_blk_params(blk0);
      const auto is = xa_air_blk_insts(blk0);
      const auto nblk = al_if(((!al_truthy(full_p)) || (bid == b)), [&]() { return blk0; }, [&]() { return xa_air_mk_blk(b, bname, bps, is, xa_air_blk_term(blk0), xa_air_blk_attrs(blk0)); });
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

/// Fast RPO-only CFG helper (skips preds, in-edges, htargets, and idom)
/// Fast fixnum membership check over a short list of block IDs.
[[nodiscard]] AlVal xa_air_opt_int_in_list_p(auto x, auto xs) {
  if (al_is_null(xs)) {
    return nullptr;
  } else if (al_head(xs) == x) {
    return true;
  } else {
    return xa_air_opt_int_in_list_p(x, al_tail(xs));
  }
}

/// Populates a hash set from a list of block IDs when a block exceeds the linear dedup threshold.
[[nodiscard]] AlVal xa_air_opt_ints_to_map(auto xs, auto m) {
  if (al_is_null(xs)) {
    return m;
  } else {
    return xa_air_opt_ints_to_map(al_tail(xs), al_put(m, al_head(xs), true));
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
      if (al_truthy(xa_air_opt_int_in_list_p(bid, acc))) {
        return xa_air_opt_blk_succs_args(al_tail(args), blkidx, acc, nullptr, cnt);
      } else {
        const auto nacc = al_cons(bid, acc);
        const auto ncnt = al_fx_add(cnt, int64_t{1});
        const auto nseen = al_if((ncnt >= int64_t{8}), [&]() { return xa_air_opt_ints_to_map(nacc, AlMap{}); }, [&]() { return nullptr; });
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
// local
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
// local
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

/// Returns the reachable RPO block list and RPO rank map for an AIR function.
[[nodiscard]] AlVal xa_air_opt_fn_rpo(auto fn) {
  return xa_air_opt_blks_rpo(xa_air_fn_blocks(fn), xa_air_fn_blkidx(fn));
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

/// Successor-list vector and predecessor map of blocks `b` down to 0 using `!map`, skipping catch scans without handlers.
// !unique: preds_m: !map
[[nodiscard]] AlVal xa_air_opt_pri_loop(auto blocks, int64_t b, auto blkidx, auto has_hnd, auto succ_acc, AlMap preds_m) {
  if (b < int64_t{0}) {
    return al_cons(xa_air_list_to_vec(succ_acc), preds_m);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto term = xa_air_blk_term(blk);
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
    const auto succs = xa_air_v_edges_to_succs(alledges, nullptr);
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

/// `(preds-m rpo idom)` of xa-air-opt-blks-cfg-rpo (its `(nth 2 (nth 0 r))`, `(nth 1 r)` and `(nth 3 r)`), without the
/// edge, incoming-edge and handler-target tables, and with a dense RPO walk up to the dense cap.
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
    const auto sp = xa_air_opt_pri_loop(blocks, al_fx_sub(nb, int64_t{1}), blkidx, has_hnd, nullptr, {});
    const auto preds_m = al_tail(sp);
    const auto rpo = xa_air_opt_rpo_dense(blocks, blkidx, has_hnd, al_head(sp));
    const auto idom = xa_air_opt_idom_dense(rpo, preds_m, nb, xa_air_opt_rpo_rank(rpo, nb));
    return al_list(preds_m, rpo, idom);
  }
}

/// Returns full CFG, RPO, and immediate-dominator tables for an AIR function.
[[nodiscard]] AlVal xa_air_opt_fn_cfg_rpo(auto fn) {
  return xa_air_opt_blks_cfg_rpo(xa_air_fn_blocks(fn), xa_air_fn_blkidx(fn));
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

/// Increments use counts in the live use-count map for each SSA variable referenced by an op.
[[nodiscard]] XaAirOptUseMap xa_air_opt_inc_vars_uses(XaAirOptStrList vars, XaAirOptUseMap uses_m) {
  if (al_list_empty(vars)) {
    return uses_m;
  } else {
    const auto v = al_head(vars);
    const auto c0 = al_get(uses_m, v);
    const auto c = al_if(al_is_null(c0), [&]() { return int64_t{1}; }, [&]() { return al_fx_add(c0, int64_t{1}); });
    return xa_air_opt_inc_vars_uses(al_tail(vars), al_put(uses_m, v, c));
  }
}

/// Decrements operand use counts when DCE drops an instruction, deleting entries that hit zero
/// so newly dead upstream definitions are exposed within the same backward sweep.
[[nodiscard]] XaAirOptUseMap xa_air_opt_dec_vars_uses(XaAirOptStrList vars, XaAirOptUseMap uses_m) {
  if (al_list_empty(vars)) {
    return uses_m;
  } else {
    const auto v = al_head(vars);
    const auto c = al_get(uses_m, v);
    if (al_is_null(c)) {
      return xa_air_opt_dec_vars_uses(al_tail(vars), uses_m);
    } else {
      return xa_air_opt_dec_vars_uses(
        al_tail(vars),
        al_if((c <= int64_t{1}), [&]() { return al_del(uses_m, v); }, [&]() { return al_put(uses_m, v, al_fx_sub(c, int64_t{1})); })
      );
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

/// Runs one backward DCE sweep in reverse block-index order, rebuilding the block vector directly.
[[nodiscard]] AlPair xa_air_opt_dce_rev_idx_blks(std::vector<AlVal> blocks, int64_t b, XaAirOptUseMap uses_m, std::vector<AlVal> acc, bool changed) {
  if (b < int64_t{0}) {
    return al_cons(xa_air_list_to_vec(acc), changed);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto insts = xa_air_blk_insts(blk);
    const auto n = al_len(insts);
    if (n == int64_t{0}) {
      return xa_air_opt_dce_rev_idx_blks(
        blocks,
        al_fx_sub(b, int64_t{1}),
        uses_m,
        al_cons(blk, acc),
        changed
      );
    } else {
      const auto fr = xa_air_opt_dce_filter_rev(insts, al_fx_sub(n, int64_t{1}), uses_m, {}, false);
      const auto ninsts = al_nth(int64_t{0}, fr);
      const auto uses1 = al_nth(int64_t{1}, fr);
      const auto bchg = al_nth(int64_t{2}, fr);
      const auto nblk = [&]() -> AlVal {
        if (al_is_null(bchg)) {
          return blk;
        } else {
          return xa_air_mk_blk(
            xa_air_blk_id(blk),
            xa_air_blk_name(blk),
            xa_air_blk_params(blk),
            ninsts,
            xa_air_blk_term(blk),
            xa_air_blk_attrs(blk)
          );
        }
      }();
      return xa_air_opt_dce_rev_idx_blks(
        blocks,
        al_fx_sub(b, int64_t{1}),
        uses1,
        al_cons(nblk, acc),
        (changed || al_truthy(bchg))
      );
    }
  }
}

/// Iterates reverse-index DCE up to a fixed pass limit until reaching a fixed point.
[[nodiscard]] AlPair xa_air_opt_dce_loop_st(std::vector<AlVal> blocks, int64_t rem_iters, bool any_changed) {
  if (rem_iters <= int64_t{0}) {
    return al_cons(blocks, any_changed);
  } else {
    const auto nb = al_len(blocks);
    const auto uses_m = xa_air_opt_count_uses_blks(blocks, int64_t{0}, nb, {});
    const auto pr = xa_air_opt_dce_rev_idx_blks(blocks, al_fx_sub(nb, int64_t{1}), uses_m, {}, false);
    if (al_is_null(al_tail(pr))) {
      return al_cons(blocks, any_changed);
    } else {
      return xa_air_opt_dce_loop_st(al_head(pr), al_fx_sub(rem_iters, int64_t{1}), true);
    }
  }
}

/// Runs bounded reverse-index DCE and returns only the resulting block vector.
[[nodiscard]] std::vector<AlVal> xa_air_opt_dce_loop(std::vector<AlVal> blocks, int64_t rem_iters) {
  return al_head(xa_air_opt_dce_loop_st(blocks, rem_iters, false));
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

/// Extracts the first explicit ("kind" k) entry from a fact list, or nil if absent.
[[nodiscard]] AlVal xa_air_opt_h_facts_known_kind(auto flist) {
  if (al_is_null(flist)) {
    return nullptr;
  } else {
    const auto f = al_head(flist);
    if (al_is_pair(f) && al_equal(al_head(f), "kind")) {
      return al_nth(int64_t{1}, f);
    } else {
      return xa_air_opt_h_facts_known_kind(al_tail(flist));
    }
  }
}

/// Normalizes shorthand AIR-H kind aliases (str/sym/clo/struct) to canonical kind names.
[[nodiscard]] AlVal xa_air_opt_h_kind_norm(auto k) {
  if (al_equal(k, "str")) {
    return "string";
  } else if (al_equal(k, "sym")) {
    return "symbol";
  } else if (al_equal(k, "clo")) {
    return "closure";
  } else if (al_equal(k, "struct")) {
    return "vec";
  } else {
    return k;
  }
}

/// Checks whether a kind belongs to the vec family (vec, raw-f64-struct, or raw-i64-struct).
[[nodiscard]] AlVal xa_air_opt_h_vec_subkind_p(auto k) {
  const auto kn = xa_air_opt_h_kind_norm(k);
  return (al_equal(kn, "vec") || al_equal(kn, "raw-f64-struct") || al_equal(kn, "raw-i64-struct"));
}

/// Maps a normalized AIR-H kind name to its runtime 3-bit value tag, or -1 if union/unknown.
[[nodiscard]] AlVal xa_air_opt_h_kind_tag(auto k) {
  const auto kn = xa_air_opt_h_kind_norm(k);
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
  const auto kn = xa_air_opt_h_kind_norm(k);
  return (al_equal(kn, "number") ||
    al_equal(kn, "list") ||
    (xa_air_opt_h_kind_tag(kn) >= int64_t{0}));
}

/// Tests whether a proven kind satisfies a target kind check, respecting vec/list/number subkinds.
[[nodiscard]] AlVal xa_air_opt_h_kind_satisfy_p(auto kk, auto kind) {
  const auto k1 = xa_air_opt_h_kind_norm(kk);
  const auto k2 = xa_air_opt_h_kind_norm(kind);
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
  const auto k2 = xa_air_opt_h_kind_norm(kind);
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
  const auto k1 = xa_air_opt_h_kind_norm(kk);
  const auto k2 = xa_air_opt_h_kind_norm(kind);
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
  const auto k2 = xa_air_opt_h_kind_norm(kind);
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


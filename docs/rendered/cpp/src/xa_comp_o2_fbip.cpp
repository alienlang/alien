// [Alien pure view (cpp) | 165 fns, 0 structs | 0 effectful]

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
template <typename C, typename I> inline auto al_vec_ref(const C& c, const I& i) { return al_at(c, i); }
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
[[noreturn]] inline AlVal al_big_int(const char* s) { throw std::overflow_error(std::string("Alien integer literal ") + s + " exceeds the C++20 view's 64-bit range"); }
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline std::string al_string_downcase(std::string s) {
  for (char& c : s) { if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32); }
  return s;
}

[[nodiscard]] AlVal xa_o2_lin_if(auto args, auto tail, auto active, auto shad, auto rem, auto fname, auto arity, auto k, auto has_reuse);
[[nodiscard]] AlVal xa_o2_lin_safe_read_p(auto hn, auto args, auto active, auto shad);
[[nodiscard]] AlVal xa_o2_body_mentions_tbl_loop(auto stk, auto tbl);
[[nodiscard]] AlVal xa_o2_join_form_step(auto hn, auto args, auto sh, auto mode, auto active, auto funs);
[[nodiscard]] AlVal xa_o2_join_cond(auto cls, auto sh, auto funs, auto arms, auto checks);
[[nodiscard]] AlVal xa_o2_join_case(auto cls, auto sh, auto arms, auto checks);
[[nodiscard]] AlVal xa_o2_join_let(auto args, auto sh, auto active);
[[nodiscard]] AlVal xa_o2_join_bnds_ok_p(auto bnds, auto active);
[[nodiscard]] AlVal xa_o2_join_butlast(auto xs, auto acc);
[[nodiscard]] AlVal xa_o2_rlin_push_rhss3(auto bnds, auto shad, auto lshad, auto stk);
[[nodiscard]] AlVal xa_o2_rlin_push_cond3(auto cls, auto shad, auto lshad, auto stk);
[[nodiscard]] AlVal xa_o2_rlin_push_case3(auto cls, auto shad, auto lshad, auto stk);
[[nodiscard]] AlVal xa_o2_rlin_scan_letstar(auto bnds, auto shad, auto lshad, auto stk);
[[nodiscard]] AlVal xa_o2_rlin_self_checks(auto ak, auto others, auto active, auto shad);
[[nodiscard]] AlVal xa_o2_sra_batch_rw_eval(auto expr, auto imm, auto op, auto kstk, auto sra_env);
[[nodiscard]] AlVal xa_o2_sra_batch_rw_cont(auto val, auto kstk, auto sra_env);

/// Pushes a sequence onto the FBIP linear-spine verifier stack, passing `tail` only to the final expression.
[[nodiscard]] AlVal xa_o2_lin_push_seq(auto xs, auto tail, auto active, auto shad, auto stk) {
  if (al_is_null(xs)) {
    return stk;
  } else if (al_is_null(al_tail(xs))) {
    return al_cons(al_list(al_head(xs), tail, active, shad), stk);
  } else {
    return xa_o2_lin_push_seq(
      al_tail(xs),
      tail,
      active,
      shad,
      al_cons(al_list(al_head(xs), nullptr, active, shad), stk)
    );
  }
}

/// Pushes non-tail expressions onto the FBIP linear-spine verifier stack.
[[nodiscard]] AlVal xa_o2_lin_push_all_nontail(auto xs, auto active, auto shad, auto stk) {
  if (al_is_null(xs)) {
    return stk;
  } else {
    return xa_o2_lin_push_all_nontail(
      al_tail(xs),
      active,
      shad,
      al_cons(al_list(al_head(xs), nullptr, active, shad), stk)
    );
  }
}

/// Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP linear-spine verifier stack.
[[nodiscard]] AlVal xa_o2_lin_push_cond(auto cls, auto tail, auto active, auto shad, auto stk) {
  if (al_is_null(cls)) {
    return al_cons(true, stk);
  } else {
    const auto cl = al_head(cls);
    if (al_is_null(al_is_pair(cl))) {
      return nullptr;
    } else if (al_is_null(al_tail(cl))) {
      return xa_o2_lin_push_cond(
        al_tail(cls),
        tail,
        active,
        shad,
        al_cons(al_list(al_head(cl), nullptr, active, shad), stk)
      );
    } else {
      return xa_o2_lin_push_cond(
        al_tail(cls),
        tail,
        active,
        shad,
        al_cons(al_list(al_head(cl), nullptr, active, shad), xa_o2_lin_push_seq(al_tail(cl), tail, active, shad, stk))
      );
    }
  }
}

/// Validates and pushes `case` clause bodies onto the FBIP linear-spine verifier stack.
[[nodiscard]] AlVal xa_o2_lin_push_case(auto cls, auto tail, auto active, auto shad, auto stk) {
  if (al_is_null(cls)) {
    return al_cons(true, stk);
  } else {
    const auto cl = al_head(cls);
    if (al_is_null(al_is_pair(cl))) {
      return nullptr;
    } else {
      return xa_o2_lin_push_case(
        al_tail(cls),
        tail,
        active,
        shad,
        xa_o2_lin_push_seq(al_tail(cl), tail, active, shad, stk)
      );
    }
  }
}

/// Finds a `let` binding `(tl (cdr active))` that transfers linear-spine ownership from `active` to `tl`.
[[nodiscard]] AlVal xa_o2_lin_find_cdr_alias(auto bnds, auto active, auto shad, auto idx) {
  if (al_is_null(bnds) || (!(al_is_null(xa_sb_has_p("cdr", shad))))) {
    return nullptr;
  } else {
    const auto b = al_head(bnds);
    if (al_truthy(xa_o2_is_cdr_of_p(al_nth(int64_t{1}, b), active))) {
      return al_cons(idx, al_str(xa_mac_bnd_var(b)));
    } else {
      return xa_o2_lin_find_cdr_alias(al_tail(bnds), active, shad, (idx + int64_t{1}));
    }
  }
}

/// Collects all `let` RHSs other than the `cdr`-transfer binding for non-tail linearity checking.
[[nodiscard]] AlVal xa_o2_lin_other_rhss(auto bnds, auto skip, auto idx, auto acc) {
  if (al_is_null(bnds)) {
    return al_reverse(acc);
  } else if (al_equal(idx, skip)) {
    return xa_o2_lin_other_rhss(al_tail(bnds), skip, (idx + int64_t{1}), acc);
  } else {
    return xa_o2_lin_other_rhss(
      al_tail(bnds),
      skip,
      (idx + int64_t{1}),
      al_cons(al_nth(int64_t{1}, al_head(bnds)), acc)
    );
  }
}

/// FBIP linear-spine step for `let`: handles ownership transfer via `(tl (cdr active))` when `active` is dead afterward.
[[nodiscard]] AlVal xa_o2_lin_let(auto args, auto tail, auto active, auto shad, auto rem) {
  if (al_is_null(al_is_pair(args)) ||
    al_is_null(al_is_pair(al_tail(args))) ||
    al_is_null(xa_o2_sc_let_bnds_ok_p(al_head(args)))) {
    return nullptr;
  } else {
    const auto bnds = al_head(args);
    const auto lbody = al_tail(args);
    const auto nshad = xa_sym_set_add_list(xa_cap_let_names(bnds, nullptr), shad);
    const auto ahit = al_if(al_truthy(active), [&]() { return xa_o2_lin_find_cdr_alias(bnds, active, shad, int64_t{0}); }, [&]() { return nullptr; });
    if (al_is_null(ahit)) {
      const auto isshad = al_if(al_truthy(active), [&]() { return xa_o2_bnd_names_has_p(bnds, active); }, [&]() { return nullptr; });
      const auto nact = al_if(al_truthy(isshad), [&]() { return nullptr; }, [&]() { return active; });
      const auto s1 = xa_o2_lin_push_seq(lbody, tail, nact, nshad, rem);
      return al_cons(true, xa_o2_lin_push_all_nontail(xa_o2_collect_rhss(bnds, nullptr), active, shad, s1));
    } else {
      const auto aidx = al_head(ahit);
      const auto aname = al_tail(ahit);
      if (al_truthy(xa_o2_let_other_binds_p(bnds, aidx, int64_t{0}, aname))) {
        return nullptr;
      } else if ((!(al_equal(aname, active))) && al_truthy(xa_exprs_use_var_p(lbody, active))) {
        return nullptr;
      } else {
        const auto orhs = xa_o2_lin_other_rhss(bnds, aidx, int64_t{0}, nullptr);
        const auto s1 = xa_o2_lin_push_seq(lbody, tail, aname, nshad, rem);
        return al_cons(true, xa_o2_lin_push_all_nontail(orhs, active, shad, s1));
      }
    }
  }
}

/// FBIP linear-spine step for `let*`: tracks sequential `cdr` ownership transfer and variable shadowing.
[[nodiscard]] AlVal xa_o2_lin_letstar(auto args, auto tail, auto active, auto shad, auto rem) {
  if (al_is_null(al_is_pair(args)) || al_is_null(al_is_pair(al_tail(args)))) {
    return nullptr;
  } else {
    const auto bnds = al_head(args);
    const auto lbody = al_tail(args);
    if (al_is_null(bnds)) {
      return al_cons(true, xa_o2_lin_push_seq(lbody, tail, active, shad, rem));
    } else {
      const auto b0 = al_head(bnds);
      if (al_is_null(al_is_pair(b0)) ||
        al_is_null(al_is_pair(al_tail(b0))) ||
        al_is_null(al_is_sym(xa_mac_bnd_var(b0)))) {
        return nullptr;
      } else {
        const auto v0 = al_str(xa_mac_bnd_var(b0));
        const auto rhs0 = al_nth(int64_t{1}, b0);
        const auto rest = al_tail(bnds);
        const auto rscope = al_if(al_is_null(rest), [&]() { return lbody; }, [&]() { return al_list(al_cons(al_sym("let*"), al_cons(rest, lbody))); });
        const auto nshad = xa_avl_put(v0, true, shad);
        if (al_truthy(active) &&
          al_is_null(xa_sb_has_p("cdr", shad)) &&
          al_truthy(xa_o2_is_cdr_of_p(rhs0, active))) {
          if ((!(al_equal(v0, active))) && al_truthy(xa_exprs_use_var_p(rscope, active))) {
            return nullptr;
          } else {
            return al_cons(true, xa_o2_lin_push_seq(rscope, tail, v0, nshad, rem));
          }
        } else {
          const auto nact = al_if((al_truthy(active) && al_equal(v0, active)), [&]() { return nullptr; }, [&]() { return active; });
          const auto s1 = xa_o2_lin_push_seq(rscope, tail, nact, nshad, rem);
          return al_cons(true, al_cons(al_list(rhs0, nullptr, active, shad), s1));
        }
      }
    }
  }
}

/// Classifies parameter `k` in a self-TCO call as pass-through (`0`), `(cons e active)` (`1`), or reusable
/// `(cons e (cdr active))` (`2`).
[[nodiscard]] AlVal xa_o2_lin_self_arg_k(auto ak, auto active, auto shad) {
  if (al_truthy(xa_o2_is_var_p(ak, active))) {
    return al_cons(int64_t{0}, nullptr);
  } else if (al_is_null(xa_sb_has_p("cdr", shad)) && al_truthy(xa_o2_is_cdr_of_p(ak, active))) {
    return al_cons(int64_t{0}, nullptr);
  } else if (al_is_pair(ak) &&
    al_is_sym(al_head(ak)) &&
    al_equal(al_str(al_head(ak)), "cons") &&
    al_is_null(xa_sb_has_p("cons", shad)) &&
    al_equal(xa_list_len(al_tail(ak)), int64_t{2})) {
    const auto e = al_nth(int64_t{1}, ak);
    const auto tl = al_nth(int64_t{2}, ak);
    if (al_truthy(xa_o2_is_var_p(tl, active))) {
      return al_cons(int64_t{1}, e);
    } else if (al_is_null(xa_sb_has_p("cdr", shad)) && al_truthy(xa_o2_is_cdr_of_p(tl, active))) {
      return al_cons(int64_t{2}, e);
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Pushes all self-TCO call arguments other than linear parameter `k` as non-tail escape checks.
[[nodiscard]] AlVal xa_o2_lin_push_other_args(auto args, auto idx, auto k, auto active, auto shad, auto stk) {
  if (al_is_null(args)) {
    return stk;
  } else if (al_equal(idx, k)) {
    return xa_o2_lin_push_other_args(al_tail(args), (idx + int64_t{1}), k, active, shad, stk);
  } else {
    return xa_o2_lin_push_other_args(
      al_tail(args),
      (idx + int64_t{1}),
      k,
      active,
      shad,
      al_cons(al_list(al_head(args), nullptr, active, shad), stk)
    );
  }
}

/// Explicit-stack FBIP linear-spine checker proving a list parameter never escapes and has at least one
/// reusable `(cons e (cdr xs))` self-TCO.
[[nodiscard]] AlVal xa_o2_lin_loop(auto stk, auto fname, auto arity, auto k, auto has_reuse) {
  if (al_is_null(stk)) {
    return has_reuse;
  } else {
    const auto it = al_head(stk);
    const auto rem = al_tail(stk);
    const auto expr = al_nth(int64_t{0}, it);
    const auto tail = al_nth(int64_t{1}, it);
    const auto active = al_nth(int64_t{2}, it);
    const auto shad = al_nth(int64_t{3}, it);
    if (al_is_sym(expr)) {
      if (al_truthy(active) && al_equal(al_str(expr), active)) {
        return nullptr;
      } else {
        return xa_o2_lin_loop(rem, fname, arity, k, has_reuse);
      }
    } else if (al_is_null(al_is_pair(expr))) {
      return xa_o2_lin_loop(rem, fname, arity, k, has_reuse);
    } else {
      const auto hd = al_head(expr);
      const auto args = al_tail(expr);
      if (al_is_null(al_is_sym(hd))) {
        return xa_o2_lin_loop(
          xa_o2_lin_push_all_nontail(expr, active, shad, rem),
          fname,
          arity,
          k,
          has_reuse
        );
      } else {
        const auto hn = al_str(hd);
        if (al_truthy(active) && al_equal(hn, active)) {
          return nullptr;
        } else if (al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit")) {
          return xa_o2_lin_loop(rem, fname, arity, k, has_reuse);
        } else if (al_equal(hn, "with-arena")) {
          if (al_truthy(active) && al_truthy(xa_exprs_use_var_p(args, active))) {
            return nullptr;
          } else {
            return xa_o2_lin_loop(
              xa_o2_lin_push_all_nontail(args, nullptr, shad, rem),
              fname,
              arity,
              k,
              has_reuse
            );
          }
        } else if (al_equal(hn, "__xa_uniq")) {
          return xa_o2_lin_loop(
            al_if(al_is_pair(al_tail(args)), [&]() { return al_cons(al_list(al_nth(int64_t{1}, args), tail, active, shad), rem); }, [&]() { return rem; }),
            fname,
            arity,
            k,
            has_reuse
          );
        } else if (al_equal(hn, "if")) {
          return xa_o2_lin_if(args, tail, active, shad, rem, fname, arity, k, has_reuse);
        } else if (al_equal(hn, "and") || al_equal(hn, "or") || al_equal(hn, "progn")) {
          return xa_o2_lin_loop(
            xa_o2_lin_push_seq(args, tail, active, shad, rem),
            fname,
            arity,
            k,
            has_reuse
          );
        } else if (al_equal(hn, "cond")) {
          const auto cr = xa_o2_lin_push_cond(args, tail, active, shad, rem);
          if (al_is_null(cr)) {
            return nullptr;
          } else {
            return xa_o2_lin_loop(al_tail(cr), fname, arity, k, has_reuse);
          }
        } else if (al_equal(hn, "case")) {
          if (al_is_null(al_is_pair(args)) || al_is_null(al_is_pair(al_tail(args)))) {
            return nullptr;
          } else {
            const auto cr = xa_o2_lin_push_case(
              al_tail(args),
              tail,
              active,
              shad,
              al_cons(al_list(al_head(args), nullptr, active, shad), rem)
            );
            if (al_is_null(cr)) {
              return nullptr;
            } else {
              return xa_o2_lin_loop(al_tail(cr), fname, arity, k, has_reuse);
            }
          }
        } else if (al_equal(hn, "let")) {
          const auto lr = xa_o2_lin_let(args, tail, active, shad, rem);
          if (al_is_null(lr)) {
            return nullptr;
          } else {
            return xa_o2_lin_loop(al_tail(lr), fname, arity, k, has_reuse);
          }
        } else if (al_equal(hn, "let*")) {
          const auto lr = xa_o2_lin_letstar(args, tail, active, shad, rem);
          if (al_is_null(lr)) {
            return nullptr;
          } else {
            return xa_o2_lin_loop(al_tail(lr), fname, arity, k, has_reuse);
          }
        } else if (al_equal(hn, "mv-let")) {
          if (al_is_null(al_is_pair(args)) ||
            al_is_null(al_is_pair(al_tail(args))) ||
            al_is_null(al_is_pair(al_tail(al_tail(args)))) ||
            al_is_null(xa_o2_sc_all_syms_p(al_head(args)))) {
            return nullptr;
          } else {
            const auto vars = al_head(args);
            const auto nact = al_if((al_truthy(active) && al_truthy(xa_euv_sym_in_list_p(vars, active))), [&]() { return nullptr; }, [&]() { return active; });
            const auto nshad = xa_sym_set_add_list(vars, shad);
            const auto s1 = xa_o2_lin_push_seq(al_tail(al_tail(args)), tail, nact, nshad, rem);
            return xa_o2_lin_loop(
              al_cons(al_list(al_nth(int64_t{1}, args), nullptr, active, shad), s1),
              fname,
              arity,
              k,
              has_reuse
            );
          }
        } else if (al_equal(hn, "lambda")) {
          if (al_is_null(al_is_pair(args)) || al_is_null(xa_o2_sc_all_syms_p(al_head(args)))) {
            return nullptr;
          } else if (al_truthy(active) &&
            (!(al_truthy(xa_euv_sym_in_list_p(al_head(args), active)))) &&
            al_truthy(xa_exprs_use_var_p(al_tail(args), active))) {
            return nullptr;
          } else {
            const auto nshad = xa_sym_set_add_list(al_head(args), shad);
            return xa_o2_lin_loop(
              xa_o2_lin_push_all_nontail(al_tail(args), nullptr, nshad, rem),
              fname,
              arity,
              k,
              has_reuse
            );
          }
        } else if (al_equal(hn, "__xa_setq")) {
          if (al_is_null(al_is_pair(args)) ||
            al_is_null(al_is_sym(al_head(args))) ||
            al_is_null(al_is_pair(al_tail(args)))) {
            return nullptr;
          } else if (al_truthy(active) && al_equal(al_str(al_head(args)), active)) {
            return nullptr;
          } else {
            return xa_o2_lin_loop(
              al_cons(al_list(al_nth(int64_t{1}, args), nullptr, active, shad), rem),
              fname,
              arity,
              k,
              has_reuse
            );
          }
        } else if (al_truthy(active) && al_truthy(xa_o2_lin_safe_read_p(hn, args, active, shad))) {
          return xa_o2_lin_loop(rem, fname, arity, k, has_reuse);
        } else if (al_equal(hn, fname) && al_is_null(xa_sb_has_p(hn, shad))) {
          if (al_is_null(tail) || al_is_null(active) || (!(al_equal(xa_list_len(args), arity)))) {
            return nullptr;
          } else {
            const auto akres = xa_o2_lin_self_arg_k(al_nth(k, args), active, shad);
            if (al_is_null(akres)) {
              return nullptr;
            } else {
              const auto kind = al_head(akres);
              const auto nreuse = al_if(al_equal(kind, int64_t{2}), [&]() { return true; }, [&]() { return has_reuse; });
              const auto s1 = xa_o2_lin_push_other_args(args, int64_t{0}, k, active, shad, rem);
              const auto s2 = al_if(al_equal(kind, int64_t{0}), [&]() { return s1; }, [&]() { return al_cons(al_list(al_tail(akres), nullptr, active, shad), s1); });
              return xa_o2_lin_loop(s2, fname, arity, k, nreuse);
            }
          }
        } else {
          return xa_o2_lin_loop(
            xa_o2_lin_push_all_nontail(args, active, shad, rem),
            fname,
            arity,
            k,
            has_reuse
          );
        }
      }
    }
  }
}

/// FBIP linear-spine step for 2- and 3-arg `if`, keeping condition non-tail and propagating `tail` to branches.
[[nodiscard]] AlVal xa_o2_lin_if(auto args, auto tail, auto active, auto shad, auto rem, auto fname, auto arity, auto k, auto has_reuse) {
  const auto argc = xa_list_len(args);
  if (al_equal(argc, int64_t{2})) {
    const auto s1 = al_cons(al_list(al_nth(int64_t{1}, args), tail, active, shad), rem);
    return xa_o2_lin_loop(
      al_cons(al_list(al_head(args), nullptr, active, shad), s1),
      fname,
      arity,
      k,
      has_reuse
    );
  } else if (al_equal(argc, int64_t{3})) {
    const auto s1 = al_cons(al_list(al_nth(int64_t{2}, args), tail, active, shad), rem);
    const auto s2 = al_cons(al_list(al_nth(int64_t{1}, args), tail, active, shad), s1);
    return xa_o2_lin_loop(
      al_cons(al_list(al_head(args), nullptr, active, shad), s2),
      fname,
      arity,
      k,
      has_reuse
    );
  } else {
    return xa_o2_lin_loop(
      xa_o2_lin_push_all_nontail(args, active, shad, rem),
      fname,
      arity,
      k,
      has_reuse
    );
  }
}

/// Whitelist of non-escaping reads (`car`, `null`, `pairp`) permitted on an active FBIP linear-spine variable.
[[nodiscard]] AlVal xa_o2_lin_safe_read_p(auto hn, auto args, auto active, auto shad) {
  if ((!(al_is_null(xa_sb_has_p(hn, shad)))) || (!(al_equal(xa_list_len(args), int64_t{1})))) {
    return nullptr;
  } else {
    const auto a0 = al_head(args);
    if (al_equal(hn, "car")) {
      return xa_o2_is_var_p(a0, active);
    } else if (al_equal(hn, "null") || al_equal(hn, "pairp")) {
      return al_or(
        xa_o2_is_var_p(a0, active),
        [&]() -> AlVal {
          return al_and(
            al_is_null(xa_sb_has_p("cdr", shad)),
            [&]() -> AlVal {
              return xa_o2_is_cdr_of_p(a0, active);
            }
          );
        }
      );
    } else {
      return nullptr;
    }
  }
}

/// Verifies whether parameter `k` of a function satisfies FBIP linear-spine ownership across its body.
[[nodiscard]] AlVal xa_o2_check_linear_body(auto fname, auto arity, auto k, auto pname, auto params, auto body) {
  const auto shad0 = xa_sym_set_add_list(params, nullptr);
  return xa_o2_lin_loop(
    xa_o2_lin_push_seq(body, true, pname, shad0, nullptr),
    fname,
    arity,
    k,
    nullptr
  );
}

/// Ensures `car`, `cdr`, `null`, and `pairp` are unshadowed before certifying a function for FBIP linear-spine reuse.
[[nodiscard]] AlVal xa_o2_lin_reads_unshadowed_p(auto bs) {
  return (al_is_null(xa_o2_shadowed_p("car", bs)) &&
    al_is_null(xa_o2_shadowed_p("cdr", bs)) &&
    al_is_null(xa_o2_shadowed_p("null", bs)) &&
    al_is_null(xa_o2_shadowed_p("pairp", bs)));
}

/// Computes initial per-parameter FBIP linear-spine candidate flags for unmutated, uncaptured parameters.
[[nodiscard]] AlVal xa_o2_lin_init_flags(auto fname, auto arity, auto params, auto idx, auto allparams, auto body, auto mset, auto cset, auto has1, auto acc, auto bs) {
  if (al_is_null(params)) {
    if (al_truthy(has1)) {
      return al_cons(true, al_reverse(acc));
    } else {
      return nullptr;
    }
  } else {
    const auto pn = al_str(al_head(params));
    const auto ok = al_and(
      al_is_null(xa_sb_has_p(pn, mset)),
      [&]() -> AlVal {
        return al_and(
          al_is_null(xa_sb_has_p(pn, cset)),
          [&]() -> AlVal {
            return al_and(
              xa_o2_lin_reads_unshadowed_p(bs),
              [&]() -> AlVal {
                return xa_o2_check_linear_body(fname, arity, idx, pn, allparams, body);
              }
            );
          }
        );
      }
    );
    const auto flg = (al_truthy(ok) ? int64_t{1} : int64_t{0});
    const auto nh = al_if(al_truthy(ok), [&]() { return true; }, [&]() { return has1; });
    return xa_o2_lin_init_flags(
      fname,
      arity,
      al_tail(params),
      (idx + int64_t{1}),
      allparams,
      body,
      mset,
      cset,
      nh,
      al_cons(flg, acc),
      bs
    );
  }
}

/// Spine-walking step for `xa-o2-body-mentions-tbl-loop` pushing only nested compound subforms onto `stk`.
[[nodiscard]] AlVal xa_o2_body_mentions_spine(auto e, auto stk, auto tbl) {
  if (al_is_pair(e)) {
    const auto hd = al_head(e);
    if (al_is_sym(hd)) {
      if (al_truthy(xa_sb_has_p(al_str(hd), tbl))) {
        return true;
      } else {
        return xa_o2_body_mentions_spine(al_tail(e), stk, tbl);
      }
    } else if (al_is_pair(hd)) {
      return xa_o2_body_mentions_spine(al_tail(e), al_cons(hd, stk), tbl);
    } else {
      return xa_o2_body_mentions_spine(al_tail(e), stk, tbl);
    }
  } else if (al_is_sym(e) && al_truthy(xa_sb_has_p(al_str(e), tbl))) {
    return true;
  } else {
    return xa_o2_body_mentions_tbl_loop(stk, tbl);
  }
}

/// Fast O(AST) membership scan returning true if any symbol in `stk` appears as a key in `tbl`.
[[nodiscard]] AlVal xa_o2_body_mentions_tbl_loop(auto stk, auto tbl) {
  if (al_is_null(stk)) {
    return nullptr;
  } else {
    const auto e = al_head(stk);
    const auto rem = al_tail(stk);
    if (al_is_pair(e)) {
      return xa_o2_body_mentions_spine(e, rem, tbl);
    } else if (al_is_sym(e)) {
      if (al_truthy(xa_sb_has_p(al_str(e), tbl))) {
        return true;
      } else {
        return xa_o2_body_mentions_tbl_loop(rem, tbl);
      }
    } else {
      return xa_o2_body_mentions_tbl_loop(rem, tbl);
    }
  }
}

/// Explicit-stack single-pass bitmask scan of a function body for FBIP eligibility:
/// bit 0 = self-call `fname`, bit 1 = `cons`, bit 2 = vector-set/`put`/`axpy`, bit 3 = `map-put`/`put`, bit 4 = `reverse`.
/// Walks all sub-forms without skipping `quote`/`__xa_vec_lit` heads so executable `(case k (quote ...))` /
/// `(let ((quote ...)))` forms are never missed; exact FBIP verifiers run next on matching candidates.
[[nodiscard]] AlVal xa_o2_fbip_body_mask_loop(auto stk, auto fname, auto mask) {
  if (al_is_null(stk) || (mask == int64_t{31})) {
    return mask;
  } else {
    const auto e = al_head(stk);
    const auto rem = al_tail(stk);
    if (al_is_null(al_is_pair(e))) {
      return xa_o2_fbip_body_mask_loop(rem, fname, mask);
    } else {
      const auto hd = al_head(e);
      if (al_is_sym(hd)) {
        const auto hn = al_str(hd);
        const auto m1 = al_if(al_equal(hn, fname), [&]() { return (mask | int64_t{1}); }, [&]() { return mask; });
        const auto m2 = [&]() -> AlVal {
          if (al_equal(hn, "cons")) {
            return (m1 | int64_t{2});
          } else if (al_equal(hn, "put")) {
            return (m1 | int64_t{12});
          } else if (al_equal(hn, "map-put")) {
            return (m1 | int64_t{8});
          } else if (al_equal(hn, "reverse")) {
            return (m1 | int64_t{16});
          } else if (al_equal(hn, "i64-vec-set") ||
            al_equal(hn, "vec-set") ||
            al_equal(hn, "f64-vec-set") ||
            al_equal(hn, "f32-vec-set") ||
            al_equal(hn, "i32-vec-set") ||
            al_equal(hn, "u8-vec-set") ||
            al_equal(hn, "u8-vec-set-u16") ||
            al_equal(hn, "u8-vec-set-u32") ||
            al_equal(hn, "u8-vec-set-u56") ||
            al_equal(hn, "f64-vec-axpy")) {
            return (m1 | int64_t{4});
          } else {
            return m1;
          }
        }();
        return xa_o2_fbip_body_mask_loop(al_cons(al_tail(e), rem), fname, m2);
      } else {
        return xa_o2_fbip_body_mask_loop(al_cons(hd, al_cons(al_tail(e), rem)), fname, mask);
      }
    }
  }
}

/// Verifies an external call-site argument builds a freshly owned list spine (`nil`, `list`, or nested
/// `cons` ending in fresh spine).
[[nodiscard]] AlVal xa_o2_fresh_spine_p(auto expr, auto shad, auto mod) {
  if (al_is_null(expr)) {
    return true;
  } else if (al_is_sym(expr)) {
    return (al_equal(al_str(expr), "nil") && al_is_null(xa_sb_has_p("nil", shad)));
  } else if (al_is_null(al_is_pair(expr))) {
    return nullptr;
  } else {
    const auto hd = al_head(expr);
    if (al_is_null(al_is_sym(hd))) {
      return nullptr;
    } else {
      const auto hn = al_str(hd);
      if (al_equal(hn, "list")) {
        return (al_is_null(xa_sb_has_p("list", shad)) &&
          al_is_null(xa_sb_get("list", xa_cmod_xcmfuns(mod))));
      } else if (al_equal(hn, "cons")) {
        if (al_is_null(xa_sb_has_p("cons", shad)) &&
          al_is_null(xa_sb_get("cons", xa_cmod_xcmfuns(mod))) &&
          al_is_pair(al_tail(expr)) &&
          al_is_pair(al_tail(al_tail(expr))) &&
          al_is_null(al_tail(al_tail(al_tail(expr))))) {
          return xa_o2_fresh_spine_p(al_nth(int64_t{2}, expr), shad, mod);
        } else {
          return nullptr;
        }
      } else if (al_equal(hn, "quote")) {
        return (al_is_pair(al_tail(expr)) &&
          al_is_null(al_nth(int64_t{1}, expr)) &&
          al_is_null(al_tail(al_tail(expr))));
      } else {
        return nullptr;
      }
    }
  }
}

/// Intersects an external call site's fresh-spine proofs against a callee's FBIP linear-spine parameter flags.
[[nodiscard]] AlVal xa_o2_lin_merge_ext(auto args, auto flags, auto shad, auto mod, auto acc) {
  if (al_is_null(flags)) {
    return al_reverse(acc);
  } else {
    const auto flg = al_head(flags);
    if (al_equal(flg, int64_t{0})) {
      return xa_o2_lin_merge_ext(al_tail(args), al_tail(flags), shad, mod, al_cons(int64_t{0}, acc));
    } else if (al_truthy(xa_o2_fresh_spine_p(al_head(args), shad, mod))) {
      return xa_o2_lin_merge_ext(al_tail(args), al_tail(flags), shad, mod, al_cons(int64_t{1}, acc));
    } else {
      return xa_o2_lin_merge_ext(al_tail(args), al_tail(flags), shad, mod, al_cons(int64_t{0}, acc));
    }
  }
}

/// Records a direct call site against the FBIP linear-spine table, marking escape on arity mismatch and
/// skipping self-calls.
[[nodiscard]] AlVal xa_o2_lin_record_call(auto hname, auto args, auto curfn, auto shad, auto mod, auto tbl) {
  const auto hit = xa_sb_get(hname, tbl);
  if (al_is_null(hit)) {
    return tbl;
  } else {
    const auto ent = al_tail(hit);
    if (al_equal(al_nth(int64_t{1}, ent), int64_t{1})) {
      return tbl;
    } else {
      const auto frec = al_tail(xa_sb_get(hname, xa_cmod_xcmfuns(mod)));
      if (!(al_equal(xa_list_len(args), al_nth(int64_t{1}, frec)))) {
        return xa_fp_mark_escape(hname, tbl);
      } else if (al_equal(hname, curfn)) {
        return tbl;
      } else {
        const auto nflags = xa_o2_lin_merge_ext(args, al_nth(int64_t{2}, ent), shad, mod, nullptr);
        return xa_sb_put(hname, al_list(int64_t{1}, int64_t{0}, nflags), tbl);
      }
    }
  }
}

/// Explicit-stack call-site and escape scanner verifying all external callers pass fresh spines to FBIP
/// linear-spine callees.
[[nodiscard]] AlVal xa_o2_lin_scan_loop(auto stk, auto curfn, auto mod, auto tbl) {
  if (al_is_null(stk)) {
    return tbl;
  } else {
    const auto top = al_head(stk);
    const auto rem = al_tail(stk);
    const auto expr = al_head(top);
    const auto shad = al_tail(top);
    if (al_is_sym(expr)) {
      const auto nm = al_str(expr);
      if (al_is_null(xa_sb_has_p(nm, shad))) {
        return xa_o2_lin_scan_loop(rem, curfn, mod, xa_fp_mark_escape(nm, tbl));
      } else {
        return xa_o2_lin_scan_loop(rem, curfn, mod, tbl);
      }
    } else if (al_is_null(al_is_pair(expr))) {
      return xa_o2_lin_scan_loop(rem, curfn, mod, tbl);
    } else {
      const auto hd = al_head(expr);
      const auto args = al_tail(expr);
      if (al_is_null(al_is_sym(hd))) {
        return xa_o2_lin_scan_loop(xa_push_exprs_with(shad, rem, expr), curfn, mod, tbl);
      } else {
        const auto hn = al_str(hd);
        if (al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit")) {
          return xa_o2_lin_scan_loop(rem, curfn, mod, tbl);
        } else if (al_equal(hn, "case")) {
          return xa_o2_lin_scan_loop(
            al_cons(al_cons(al_head(args), shad), xa_push_case_clauses(al_tail(args), shad, rem)),
            curfn,
            mod,
            tbl
          );
        } else if (al_equal(hn, "let")) {
          const auto bnds = al_head(args);
          const auto s1 = xa_push_let_rhss(bnds, shad, rem);
          const auto nshad = xa_sym_set_add_list(xa_cap_let_names(bnds, nullptr), shad);
          return xa_o2_lin_scan_loop(xa_push_exprs_with(nshad, s1, al_tail(args)), curfn, mod, tbl);
        } else if (al_equal(hn, "let*")) {
          const auto res = xa_o2_ord_push_letstar(al_head(args), shad, rem);
          return xa_o2_lin_scan_loop(
            xa_push_exprs_with(al_head(res), al_tail(res), al_tail(args)),
            curfn,
            mod,
            tbl
          );
        } else if (al_equal(hn, "mv-let")) {
          const auto s1 = al_cons(al_cons(al_nth(int64_t{1}, args), shad), rem);
          const auto nshad = xa_sym_set_add_list(al_head(args), shad);
          return xa_o2_lin_scan_loop(
            xa_push_exprs_with(nshad, s1, al_tail(al_tail(args))),
            curfn,
            mod,
            tbl
          );
        } else if (al_equal(hn, "lambda")) {
          const auto nshad = xa_sym_set_add_list(al_head(args), shad);
          return xa_o2_lin_scan_loop(xa_push_exprs_with(nshad, rem, al_tail(args)), curfn, mod, tbl);
        } else if (al_equal(hn, "cond")) {
          return xa_o2_lin_scan_loop(xa_push_cond_clauses(args, shad, rem), curfn, mod, tbl);
        } else if (al_equal(hn, "__xa_setq")) {
          return xa_o2_lin_scan_loop(
            al_cons(al_cons(al_nth(int64_t{1}, args), shad), rem),
            curfn,
            mod,
            tbl
          );
        } else {
          const auto tbl2 = al_if(al_is_null(xa_sb_has_p(hn, shad)), [&]() { return xa_o2_lin_record_call(hn, args, curfn, shad, mod, tbl); }, [&]() { return tbl; });
          return xa_o2_lin_scan_loop(xa_push_exprs_with(shad, rem, args), curfn, mod, tbl2);
        }
      }
    }
  }
}

/// Scans every function body in the module to validate external callers of FBIP linear-spine candidates.
[[nodiscard]] AlVal xa_o2_lin_scan_defuns(auto names, auto mod, auto tbl) {
  if (al_is_null(names)) {
    return tbl;
  } else {
    const auto fn = al_head(names);
    const auto frec = al_tail(xa_sb_get(fn, xa_cmod_xcmfuns(mod)));
    const auto body = al_nth(int64_t{3}, frec);
    if (al_is_null(xa_o2_body_mentions_tbl_loop(body, tbl))) {
      return xa_o2_lin_scan_defuns(al_tail(names), mod, tbl);
    } else {
      const auto shad0 = xa_sym_set_add_list(al_nth(int64_t{2}, frec), nullptr);
      const auto stk0 = xa_push_exprs_with(shad0, nullptr, body);
      const auto tbl2 = xa_o2_lin_scan_loop(stk0, fn, mod, tbl);
      return xa_o2_lin_scan_defuns(al_tail(names), mod, tbl2);
    }
  }
}

/// Rejects FBIP linear-spine analysis module-wide if any user function redefines `car`, `cdr`, `cons`,
/// `null`, or `pairp`.
[[nodiscard]] AlVal xa_o2_lin_ops_shadowed_p(auto funs) {
  return ((!(al_is_null(xa_sb_get("car", funs)))) ||
    (!(al_is_null(xa_sb_get("cdr", funs)))) ||
    (!(al_is_null(xa_sb_get("cons", funs)))) ||
    (!(al_is_null(xa_sb_get("null", funs)))) ||
    (!(al_is_null(xa_sb_get("pairp", funs)))));
}

/// Collects parameter names whose finalized FBIP linear-ownership flag remained `1`.
[[nodiscard]] AlVal xa_o2_lin_collect_names(auto params, auto flags, auto acc) {
  if (al_is_null(params)) {
    return al_reverse(acc);
  } else if (al_equal(al_head(flags), int64_t{1})) {
    return xa_o2_lin_collect_names(
      al_tail(params),
      al_tail(flags),
      al_cons(al_str(al_head(params)), acc)
    );
  } else {
    return xa_o2_lin_collect_names(al_tail(params), al_tail(flags), acc);
  }
}

/// Extracts proven linear-spine parameter name lists for called, non-escaped functions into the FBIP table.
[[nodiscard]] AlVal xa_o2_lin_finalize(auto names, auto funs, auto rawtbl, auto out) {
  if (al_is_null(names)) {
    return out;
  } else {
    const auto fn = al_head(names);
    const auto hit = xa_sb_get(fn, rawtbl);
    if (al_is_null(hit)) {
      return xa_o2_lin_finalize(al_tail(names), funs, rawtbl, out);
    } else {
      const auto ent = al_tail(hit);
      if (al_equal(al_nth(int64_t{0}, ent), int64_t{1}) &&
        al_equal(al_nth(int64_t{1}, ent), int64_t{0})) {
        const auto params = al_nth(int64_t{2}, al_tail(xa_sb_get(fn, funs)));
        const auto pnames = xa_o2_lin_collect_names(params, al_nth(int64_t{2}, ent), nullptr);
        if (al_is_null(pnames)) {
          return xa_o2_lin_finalize(al_tail(names), funs, rawtbl, out);
        } else {
          return xa_o2_lin_finalize(al_tail(names), funs, rawtbl, xa_sb_put(fn, pnames, out));
        }
      } else {
        return xa_o2_lin_finalize(al_tail(names), funs, rawtbl, out);
      }
    }
  }
}

/// Verifies an external argument expression allocates a fresh, unaliased vector (`vec`, `vec-make`, `(apply vec ...)`,
/// `*-vec-make`/`from-list`/`set`/`add`/`scale`/`axpy`).
[[nodiscard]] AlVal xa_o2_fresh_vec_p(auto expr, auto shad, auto mod) {
  const auto uexpr = [&]() -> AlVal {
    if (al_is_pair(expr) &&
      al_is_sym(al_head(expr)) &&
      al_equal(al_str(al_head(expr)), "__xa_uniq") &&
      al_is_pair(al_tail(al_tail(expr)))) {
      return al_nth(int64_t{2}, expr);
    } else {
      return expr;
    }
  }();
  if (al_is_null(al_is_pair(uexpr)) || al_is_null(al_is_sym(al_head(uexpr)))) {
    return nullptr;
  } else {
    const auto hn = al_str(al_head(uexpr));
    const auto funs = xa_cmod_xcmfuns(mod);
    if ((!(al_is_null(xa_sb_has_p(hn, shad)))) || (!(al_is_null(xa_sb_get(hn, funs))))) {
      return nullptr;
    } else {
      const auto argc = xa_list_len(al_tail(uexpr));
      if (al_equal(hn, "vec")) {
        return true;
      } else if (al_equal(hn, "apply") && (argc >= int64_t{2}) && al_is_sym(al_nth(int64_t{1}, uexpr))) {
        const auto fnm = al_str(al_nth(int64_t{1}, uexpr));
        return (al_equal(fnm, "__xa_b_vec") ||
          (al_equal(fnm, "vec") &&
            al_is_null(xa_sb_has_p(fnm, shad)) &&
            al_is_null(xa_sb_get(fnm, funs))));
      } else if (al_equal(argc, int64_t{1})) {
        return xa_str_in(
          hn,
          "i64-vec-from-list",
          "f64-vec-from-list",
          "f32-vec-from-list",
          "i32-vec-from-list",
          "u8-vec-from-list"
        );
      } else if (al_equal(argc, int64_t{2})) {
        return xa_str_in(
          hn,
          "vec-make",
          "i64-vec-make",
          "f64-vec-make",
          "f64-vec-add",
          "f64-vec-mul",
          "f64-vec-scale",
          "f32-vec-make",
          "f32-vec-add",
          "f32-vec-scale",
          "i32-vec-make",
          "i32-vec-add",
          "u8-vec-make"
        );
      } else if (al_equal(argc, int64_t{3})) {
        return xa_str_in(
          hn,
          "i64-vec-set",
          "vec-set",
          "f64-vec-set",
          "f64-vec-axpy",
          "f32-vec-set",
          "i32-vec-set",
          "u8-vec-set",
          "u8-vec-set-u16",
          "u8-vec-set-u32",
          "u8-vec-set-u56"
        );
      } else {
        return nullptr;
      }
    }
  }
}

/// Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP flat-vector linearity stack.
[[nodiscard]] AlVal xa_o2_vlin_push_cond(auto cls, auto tail, auto active, auto shad, auto stk) {
  if (al_is_null(cls)) {
    return al_cons(true, stk);
  } else {
    const auto cl = al_head(cls);
    if (al_is_null(al_is_pair(cl))) {
      return nullptr;
    } else {
      const auto s1 = al_if(al_is_pair(al_tail(cl)), [&]() { return xa_o2_lin_push_seq(al_tail(cl), tail, active, shad, stk); }, [&]() { return stk; });
      return xa_o2_vlin_push_cond(
        al_tail(cls),
        tail,
        active,
        shad,
        al_cons(al_list(al_head(cl), nullptr, active, shad), s1)
      );
    }
  }
}

/// Verifies `let` bindings have bare symbol binders before FBIP flat-vector linearity analysis.
[[nodiscard]] AlVal xa_o2_vlin_let_bnds_ok_p(auto bnds) {
  if (al_is_null(bnds)) {
    return true;
  } else {
    const auto b = al_head(bnds);
    if (al_is_pair(b) && al_is_sym(al_head(b)) && al_is_pair(al_tail(b))) {
      return xa_o2_vlin_let_bnds_ok_p(al_tail(bnds));
    } else {
      return nullptr;
    }
  }
}

/// Sequentially queues `let*` RHSs and tracks shadowing of the active FBIP flat-vector variable.
[[nodiscard]] AlVal xa_o2_vlin_letstar_step(auto bnds, auto lbody, auto tail, auto active, auto shad, auto rem) {
  if (al_is_null(bnds)) {
    return al_cons(true, xa_o2_lin_push_seq(lbody, tail, active, shad, rem));
  } else {
    const auto b0 = al_head(bnds);
    if (al_is_null(al_is_pair(b0)) ||
      al_is_null(al_is_sym(al_head(b0))) ||
      al_is_null(al_is_pair(al_tail(b0)))) {
      return nullptr;
    } else {
      const auto v0 = al_str(al_head(b0));
      const auto nact = al_if((al_truthy(active) && al_equal(v0, active)), [&]() { return nullptr; }, [&]() { return active; });
      const auto nshad = xa_avl_put(v0, true, shad);
      return xa_o2_vlin_letstar_step(
        al_tail(bnds),
        lbody,
        tail,
        nact,
        nshad,
        al_cons(al_list(al_nth(int64_t{1}, b0), nullptr, active, shad), rem)
      );
    }
  }
}

/// Whitelist of non-escaping vector reads (`*-vec-len`/`sum`/`ref`/`dot`/`find`/`p`, `at`, `len`) allowed on
/// an active FBIP vector.
[[nodiscard]] AlVal xa_o2_vlin_safe_read_push(auto hn, auto args, auto active, auto shad, auto funs, auto rem) {
  if ((!(al_is_null(xa_sb_has_p(hn, shad)))) || (!(al_is_null(xa_sb_get(hn, funs))))) {
    return nullptr;
  } else {
    const auto argc = xa_list_len(args);
    if (al_equal(argc, int64_t{1})) {
      if (al_truthy(xa_str_in(
          hn,
          "i64-vec-len",
          "i64-vec-sum",
          "vec-len",
          "f64-vec-len",
          "f64-vec-sum",
          "f64-vecp",
          "f32-vec-len",
          "f32-vec-sum",
          "f32-vecp",
          "i32-vec-len",
          "i32-vec-sum",
          "i32-vecp",
          "u8-vec-len",
          "u8-vec-sum",
          "u8-vecp",
          "len",
          "vecp",
          "i64-vecp"
        )) &&
        al_truthy(xa_o2_is_var_p(al_head(args), active))) {
        return al_cons(true, rem);
      } else {
        return nullptr;
      }
    } else if (al_equal(argc, int64_t{2})) {
      if (al_truthy(xa_str_in(
        hn,
        "i64-vec-ref",
        "vec-ref",
        "f64-vec-ref",
        "f32-vec-ref",
        "i32-vec-ref",
        "u8-vec-ref",
        "u8-vec-u16-at",
        "u8-vec-u32-at",
        "u8-vec-u56-at",
        "at"
      ))) {
        if (al_truthy(xa_o2_is_var_p(al_head(args), active))) {
          return al_cons(true, al_cons(al_list(al_nth(int64_t{1}, args), nullptr, active, shad), rem));
        } else {
          return nullptr;
        }
      } else if (al_truthy(xa_str_in(hn, "f64-vec-dot", "f32-vec-dot", "i32-vec-dot"))) {
        const auto a0 = al_head(args);
        const auto a1 = al_nth(int64_t{1}, args);
        if (al_truthy(xa_o2_is_var_p(a0, active))) {
          if (al_truthy(xa_o2_is_var_p(a1, active))) {
            return al_cons(true, rem);
          } else {
            return al_cons(true, al_cons(al_list(a1, nullptr, active, shad), rem));
          }
        } else if (al_truthy(xa_o2_is_var_p(a1, active))) {
          return al_cons(true, al_cons(al_list(a0, nullptr, active, shad), rem));
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    } else if (al_equal(argc, int64_t{3}) &&
      al_equal(hn, "u8-vec-find") &&
      al_truthy(xa_o2_is_var_p(al_head(args), active))) {
      return al_cons(true, al_cons(al_list(al_nth(int64_t{1}, args), nullptr, active, shad), al_cons(al_list(al_nth(int64_t{2}, args), nullptr, active, shad), rem)));
    } else if (al_equal(argc, int64_t{5}) && al_equal(hn, "u8-vec-eq-range")) {
      const auto a0 = al_head(args);
      const auto a2 = al_nth(int64_t{2}, args);
      const auto o1 = al_list(al_nth(int64_t{1}, args), nullptr, active, shad);
      const auto o3 = al_list(al_nth(int64_t{3}, args), nullptr, active, shad);
      const auto o4 = al_list(al_nth(int64_t{4}, args), nullptr, active, shad);
      const auto base = al_cons(o1, al_cons(o3, al_cons(o4, rem)));
      if (al_truthy(xa_o2_is_var_p(a0, active))) {
        if (al_truthy(xa_o2_is_var_p(a2, active))) {
          return al_cons(true, base);
        } else {
          return al_cons(true, al_cons(al_list(a2, nullptr, active, shad), base));
        }
      } else if (al_truthy(xa_o2_is_var_p(a2, active))) {
        return al_cons(true, al_cons(al_list(a0, nullptr, active, shad), base));
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// Recognizes pass-through (`0`) or in-place updatable (`1`: `*-vec-set`, `put`, `f64-vec-axpy`) self-TCO
/// arguments for flat-vector FBIP.
[[nodiscard]] AlVal xa_o2_vlin_self_arg_k(auto ak, auto active, auto shad, auto funs) {
  if (al_truthy(xa_o2_is_var_p(ak, active))) {
    return al_cons(int64_t{0}, nullptr);
  } else if (al_is_null(al_is_pair(ak)) || al_is_null(al_is_sym(al_head(ak)))) {
    return nullptr;
  } else {
    const auto op = al_str(al_head(ak));
    const auto args = al_tail(ak);
    if ((!(al_is_null(xa_sb_has_p(op, shad)))) || (!(al_is_null(xa_sb_get(op, funs))))) {
      return nullptr;
    } else if (!(al_equal(xa_list_len(args), int64_t{3}))) {
      return nullptr;
    } else if (al_equal(op, "i64-vec-set") ||
      al_equal(op, "vec-set") ||
      al_equal(op, "f64-vec-set") ||
      al_equal(op, "put") ||
      al_equal(op, "f32-vec-set") ||
      al_equal(op, "i32-vec-set") ||
      al_equal(op, "u8-vec-set") ||
      al_equal(op, "u8-vec-set-u16") ||
      al_equal(op, "u8-vec-set-u32") ||
      al_equal(op, "u8-vec-set-u56")) {
      if (al_truthy(xa_o2_is_var_p(al_head(args), active))) {
        return al_cons(int64_t{1}, al_list(al_nth(int64_t{1}, args), al_nth(int64_t{2}, args)));
      } else {
        return nullptr;
      }
    } else if (al_equal(op, "f64-vec-axpy") &&
      al_truthy(xa_o2_is_var_p(al_nth(int64_t{2}, args), active))) {
      return al_cons(int64_t{1}, al_list(al_head(args), al_nth(int64_t{1}, args)));
    } else {
      return nullptr;
    }
  }
}

/// Explicit-stack FBIP flat-vector linearity checker proving a vector parameter never escapes and has an
/// in-place self-TCO update.
[[nodiscard]] AlVal xa_o2_vlin_loop(auto stk, auto fname, auto arity, auto k, auto funs, auto has_reuse) {
  if (al_is_null(stk)) {
    return has_reuse;
  } else {
    const auto it = al_head(stk);
    const auto rem = al_tail(stk);
    const auto expr = al_nth(int64_t{0}, it);
    const auto tail = al_nth(int64_t{1}, it);
    const auto active = al_nth(int64_t{2}, it);
    const auto shad = al_nth(int64_t{3}, it);
    if (al_is_sym(expr)) {
      if (al_truthy(active) && al_equal(al_str(expr), active)) {
        if (al_truthy(tail)) {
          return xa_o2_vlin_loop(rem, fname, arity, k, funs, has_reuse);
        } else {
          return nullptr;
        }
      } else {
        return xa_o2_vlin_loop(rem, fname, arity, k, funs, has_reuse);
      }
    } else if (al_is_null(al_is_pair(expr))) {
      return xa_o2_vlin_loop(rem, fname, arity, k, funs, has_reuse);
    } else {
      const auto hd = al_head(expr);
      const auto args = al_tail(expr);
      if (al_is_null(al_is_sym(hd))) {
        return xa_o2_vlin_loop(
          xa_o2_lin_push_all_nontail(expr, active, shad, rem),
          fname,
          arity,
          k,
          funs,
          has_reuse
        );
      } else {
        const auto hn = al_str(hd);
        if (al_truthy(active) && al_equal(hn, active)) {
          return nullptr;
        } else if (al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit")) {
          return xa_o2_vlin_loop(rem, fname, arity, k, funs, has_reuse);
        } else if (al_equal(hn, "with-arena")) {
          if (al_truthy(active) && al_truthy(xa_exprs_use_var_p(args, active))) {
            return nullptr;
          } else {
            return xa_o2_vlin_loop(
              xa_o2_lin_push_all_nontail(args, nullptr, shad, rem),
              fname,
              arity,
              k,
              funs,
              has_reuse
            );
          }
        } else if (al_equal(hn, "__xa_uniq")) {
          return xa_o2_vlin_loop(
            al_if(al_is_pair(al_tail(args)), [&]() { return al_cons(al_list(al_nth(int64_t{1}, args), tail, active, shad), rem); }, [&]() { return rem; }),
            fname,
            arity,
            k,
            funs,
            has_reuse
          );
        } else if (al_equal(hn, "if")) {
          const auto argc = xa_list_len(args);
          if (al_equal(argc, int64_t{2})) {
            const auto s1 = al_cons(al_list(al_nth(int64_t{1}, args), tail, active, shad), rem);
            return xa_o2_vlin_loop(
              al_cons(al_list(al_head(args), nullptr, active, shad), s1),
              fname,
              arity,
              k,
              funs,
              has_reuse
            );
          } else if (al_equal(argc, int64_t{3})) {
            const auto s1 = al_cons(al_list(al_nth(int64_t{2}, args), tail, active, shad), rem);
            const auto s2 = al_cons(al_list(al_nth(int64_t{1}, args), tail, active, shad), s1);
            return xa_o2_vlin_loop(
              al_cons(al_list(al_head(args), nullptr, active, shad), s2),
              fname,
              arity,
              k,
              funs,
              has_reuse
            );
          } else {
            return xa_o2_vlin_loop(
              xa_o2_lin_push_all_nontail(args, active, shad, rem),
              fname,
              arity,
              k,
              funs,
              has_reuse
            );
          }
        } else if (al_equal(hn, "and") || al_equal(hn, "or") || al_equal(hn, "progn")) {
          return xa_o2_vlin_loop(
            xa_o2_lin_push_seq(args, tail, active, shad, rem),
            fname,
            arity,
            k,
            funs,
            has_reuse
          );
        } else if (al_equal(hn, "cond")) {
          const auto cr = xa_o2_vlin_push_cond(args, tail, active, shad, rem);
          if (al_is_null(cr)) {
            return nullptr;
          } else {
            return xa_o2_vlin_loop(al_tail(cr), fname, arity, k, funs, has_reuse);
          }
        } else if (al_equal(hn, "case")) {
          if (al_is_null(al_is_pair(args)) || al_is_null(al_is_pair(al_tail(args)))) {
            return nullptr;
          } else {
            const auto cr = xa_o2_lin_push_case(
              al_tail(args),
              tail,
              active,
              shad,
              al_cons(al_list(al_head(args), nullptr, active, shad), rem)
            );
            if (al_is_null(cr)) {
              return nullptr;
            } else {
              return xa_o2_vlin_loop(al_tail(cr), fname, arity, k, funs, has_reuse);
            }
          }
        } else if (al_equal(hn, "let")) {
          if (al_is_null(al_is_pair(args)) ||
            al_is_null(al_is_pair(al_tail(args))) ||
            al_is_null(xa_o2_vlin_let_bnds_ok_p(al_head(args)))) {
            return nullptr;
          } else {
            const auto bnds = al_head(args);
            const auto nact = al_if((al_truthy(active) && al_truthy(xa_euv_bnds_has_p(bnds, active))), [&]() { return nullptr; }, [&]() { return active; });
            const auto nshad = xa_sym_set_add_list(xa_let_bind_names(bnds, nullptr), shad);
            const auto s1 = xa_o2_lin_push_seq(al_tail(args), tail, nact, nshad, rem);
            return xa_o2_vlin_loop(
              xa_o2_lin_push_all_nontail(xa_o2_collect_rhss(bnds, nullptr), active, shad, s1),
              fname,
              arity,
              k,
              funs,
              has_reuse
            );
          }
        } else if (al_equal(hn, "let*")) {
          if (al_is_null(al_is_pair(args)) || al_is_null(al_is_pair(al_tail(args)))) {
            return nullptr;
          } else {
            const auto lr = xa_o2_vlin_letstar_step(al_head(args), al_tail(args), tail, active, shad, rem);
            if (al_is_null(lr)) {
              return nullptr;
            } else {
              return xa_o2_vlin_loop(al_tail(lr), fname, arity, k, funs, has_reuse);
            }
          }
        } else if (al_equal(hn, "mv-let")) {
          if (al_is_null(al_is_pair(args)) ||
            al_is_null(al_is_pair(al_tail(args))) ||
            al_is_null(al_is_pair(al_tail(al_tail(args))))) {
            return nullptr;
          } else {
            const auto nact = al_if((al_truthy(active) && al_truthy(xa_euv_sym_in_list_p(al_head(args), active))), [&]() { return nullptr; }, [&]() { return active; });
            const auto nshad = xa_sym_set_add_list(al_head(args), shad);
            const auto s1 = xa_o2_lin_push_seq(al_tail(al_tail(args)), tail, nact, nshad, rem);
            return xa_o2_vlin_loop(
              al_cons(al_list(al_nth(int64_t{1}, args), nullptr, active, shad), s1),
              fname,
              arity,
              k,
              funs,
              has_reuse
            );
          }
        } else if (al_equal(hn, "lambda")) {
          if (al_is_null(al_is_pair(args)) ||
            (al_truthy(active) &&
              (!(al_truthy(xa_euv_sym_in_list_p(al_head(args), active)))) &&
              al_truthy(xa_exprs_use_var_p(al_tail(args), active)))) {
            return nullptr;
          } else {
            const auto nshad = xa_sym_set_add_list(al_head(args), shad);
            return xa_o2_vlin_loop(
              xa_o2_lin_push_all_nontail(al_tail(args), nullptr, nshad, rem),
              fname,
              arity,
              k,
              funs,
              has_reuse
            );
          }
        } else if (al_equal(hn, "__xa_setq")) {
          if (al_is_null(al_is_pair(args)) ||
            al_is_null(al_is_sym(al_head(args))) ||
            al_is_null(al_is_pair(al_tail(args)))) {
            return nullptr;
          } else if (al_truthy(active) && al_equal(al_str(al_head(args)), active)) {
            return nullptr;
          } else {
            return xa_o2_vlin_loop(
              al_cons(al_list(al_nth(int64_t{1}, args), nullptr, active, shad), rem),
              fname,
              arity,
              k,
              funs,
              has_reuse
            );
          }
        } else {
          const auto sr = al_if(al_truthy(active), [&]() { return xa_o2_vlin_safe_read_push(hn, args, active, shad, funs, rem); }, [&]() { return nullptr; });
          if (al_is_null(al_is_null(sr))) {
            return xa_o2_vlin_loop(al_tail(sr), fname, arity, k, funs, has_reuse);
          } else if (al_equal(hn, fname) && al_is_null(xa_sb_has_p(hn, shad))) {
            if (al_is_null(tail) || al_is_null(active) || (!(al_equal(xa_list_len(args), arity)))) {
              return nullptr;
            } else {
              const auto akres = xa_o2_vlin_self_arg_k(al_nth(k, args), active, shad, funs);
              if (al_is_null(akres)) {
                return nullptr;
              } else {
                const auto kind = al_head(akres);
                const auto nreuse = al_if(al_equal(kind, int64_t{1}), [&]() { return true; }, [&]() { return has_reuse; });
                const auto s1 = xa_o2_lin_push_other_args(args, int64_t{0}, k, active, shad, rem);
                const auto s2 = al_if(al_equal(kind, int64_t{0}), [&]() { return s1; }, [&]() { return xa_o2_lin_push_all_nontail(al_tail(akres), active, shad, s1); });
                return xa_o2_vlin_loop(s2, fname, arity, k, funs, nreuse);
              }
            }
          } else {
            return xa_o2_vlin_loop(
              xa_o2_lin_push_all_nontail(args, active, shad, rem),
              fname,
              arity,
              k,
              funs,
              has_reuse
            );
          }
        }
      }
    }
  }
}

/// Verifies whether parameter `k` of a function satisfies FBIP flat-vector linear ownership across its body.
[[nodiscard]] AlVal xa_o2_check_vlin_body(auto fname, auto arity, auto k, auto pname, auto params, auto body, auto funs) {
  const auto shad0 = xa_sym_set_add_list(params, nullptr);
  return xa_o2_vlin_loop(
    xa_o2_lin_push_seq(body, true, pname, shad0, nullptr),
    fname,
    arity,
    k,
    funs,
    nullptr
  );
}

/// Computes initial per-parameter FBIP flat-vector candidate flags for unmutated, uncaptured parameters.
[[nodiscard]] AlVal xa_o2_vlin_init_flags(auto fname, auto arity, auto params, auto idx, auto allparams, auto body, auto mset, auto cset, auto has1, auto funs, auto acc) {
  if (al_is_null(params)) {
    if (al_truthy(has1)) {
      return al_cons(true, al_reverse(acc));
    } else {
      return nullptr;
    }
  } else {
    const auto pn = al_str(al_head(params));
    const auto ok = al_and(
      al_is_null(xa_sb_has_p(pn, mset)),
      [&]() -> AlVal {
        return al_and(
          al_is_null(xa_sb_has_p(pn, cset)),
          [&]() -> AlVal {
            return xa_o2_check_vlin_body(fname, arity, idx, pn, allparams, body, funs);
          }
        );
      }
    );
    const auto flg = (al_truthy(ok) ? int64_t{1} : int64_t{0});
    const auto nh = al_if(al_truthy(ok), [&]() { return true; }, [&]() { return has1; });
    return xa_o2_vlin_init_flags(
      fname,
      arity,
      al_tail(params),
      (idx + int64_t{1}),
      allparams,
      body,
      mset,
      cset,
      nh,
      funs,
      al_cons(flg, acc)
    );
  }
}

/// Intersects an external call site's fresh-vector proofs against a callee's flat-vector FBIP parameter flags.
[[nodiscard]] AlVal xa_o2_vlin_merge_ext(auto args, auto flags, auto shad, auto mod, auto acc) {
  if (al_is_null(flags)) {
    return al_reverse(acc);
  } else {
    const auto flg = al_head(flags);
    if (al_equal(flg, int64_t{0})) {
      return xa_o2_vlin_merge_ext(al_tail(args), al_tail(flags), shad, mod, al_cons(int64_t{0}, acc));
    } else if (al_truthy(xa_o2_fresh_vec_p(al_head(args), shad, mod))) {
      return xa_o2_vlin_merge_ext(al_tail(args), al_tail(flags), shad, mod, al_cons(int64_t{1}, acc));
    } else {
      return xa_o2_vlin_merge_ext(al_tail(args), al_tail(flags), shad, mod, al_cons(int64_t{0}, acc));
    }
  }
}

/// Intersects self-call arguments against flat-vector FBIP flags, accepting fresh vectors or unshadowed
/// parameter pass-through/in-place updates.
[[nodiscard]] AlVal xa_o2_vlin_merge_self(auto args, auto params, auto flags, auto shad, auto lshad, auto mod, auto acc) {
  if (al_is_null(flags)) {
    return al_reverse(acc);
  } else {
    const auto flg = al_head(flags);
    const auto a0 = al_head(args);
    const auto pn = al_str(al_head(params));
    if (al_equal(flg, int64_t{0})) {
      return xa_o2_vlin_merge_self(
        al_tail(args),
        al_tail(params),
        al_tail(flags),
        shad,
        lshad,
        mod,
        al_cons(int64_t{0}, acc)
      );
    } else if (al_truthy(xa_o2_fresh_vec_p(a0, shad, mod)) ||
      (al_is_null(xa_sb_has_p(pn, lshad)) &&
        (!(al_is_null(xa_o2_vlin_self_arg_k(a0, pn, shad, xa_cmod_xcmfuns(mod))))))) {
      return xa_o2_vlin_merge_self(
        al_tail(args),
        al_tail(params),
        al_tail(flags),
        shad,
        lshad,
        mod,
        al_cons(int64_t{1}, acc)
      );
    } else {
      return xa_o2_vlin_merge_self(
        al_tail(args),
        al_tail(params),
        al_tail(flags),
        shad,
        lshad,
        mod,
        al_cons(int64_t{0}, acc)
      );
    }
  }
}

/// Records a direct call site against the flat-vector FBIP table, marking escape on arity mismatch and
/// validating both external and self-calls.
[[nodiscard]] AlVal xa_o2_vlin_record_call(auto hname, auto args, auto curfn, auto shad, auto lshad, auto mod, auto tbl) {
  const auto hit = xa_sb_get(hname, tbl);
  if (al_is_null(hit)) {
    return tbl;
  } else {
    const auto ent = al_tail(hit);
    if (al_equal(al_nth(int64_t{1}, ent), int64_t{1})) {
      return tbl;
    } else {
      const auto frec = al_tail(xa_sb_get(hname, xa_cmod_xcmfuns(mod)));
      if (!(al_equal(xa_list_len(args), al_nth(int64_t{1}, frec)))) {
        return xa_fp_mark_escape(hname, tbl);
      } else if (al_equal(hname, curfn)) {
        const auto nflags = xa_o2_vlin_merge_self(
          args,
          al_nth(int64_t{2}, frec),
          al_nth(int64_t{2}, ent),
          shad,
          lshad,
          mod,
          nullptr
        );
        return xa_sb_put(hname, al_list(al_nth(int64_t{0}, ent), int64_t{0}, nflags), tbl);
      } else {
        const auto nflags = xa_o2_vlin_merge_ext(args, al_nth(int64_t{2}, ent), shad, mod, nullptr);
        return xa_sb_put(hname, al_list(int64_t{1}, int64_t{0}, nflags), tbl);
      }
    }
  }
}

/// Explicit-stack call-site and escape scanner verifying all callers pass fresh or linear vectors to
/// flat-vector FBIP callees.
[[nodiscard]] AlVal xa_o2_vlin_scan_loop(auto stk, auto curfn, auto mod, auto tbl) {
  if (al_is_null(stk)) {
    return tbl;
  } else {
    const auto top = al_head(stk);
    const auto rem = al_tail(stk);
    const auto expr = al_nth(int64_t{0}, top);
    const auto shad = al_nth(int64_t{1}, top);
    const auto lshad = al_nth(int64_t{2}, top);
    if (al_is_sym(expr)) {
      const auto nm = al_str(expr);
      if (al_is_null(xa_sb_has_p(nm, shad))) {
        return xa_o2_vlin_scan_loop(rem, curfn, mod, xa_fp_mark_escape(nm, tbl));
      } else {
        return xa_o2_vlin_scan_loop(rem, curfn, mod, tbl);
      }
    } else if (al_is_null(al_is_pair(expr))) {
      return xa_o2_vlin_scan_loop(rem, curfn, mod, tbl);
    } else {
      const auto hd = al_head(expr);
      const auto args = al_tail(expr);
      if (al_is_null(al_is_sym(hd))) {
        return xa_o2_vlin_scan_loop(xa_pure_push_items(expr, shad, lshad, rem), curfn, mod, tbl);
      } else {
        const auto xar_case_k = hd;
        if (al_equal(xar_case_k, al_sym("quote"))) {
          return xa_o2_vlin_scan_loop(rem, curfn, mod, tbl);
        } else if (al_equal(xar_case_k, al_sym("case"))) {
          return xa_o2_vlin_scan_loop(
            al_cons(al_list(al_head(args), shad, lshad), xa_o2_rlin_push_case3(al_tail(args), shad, lshad, rem)),
            curfn,
            mod,
            tbl
          );
        } else if (al_equal(xar_case_k, al_sym("let"))) {
          const auto bnds = al_head(args);
          const auto s1 = xa_o2_rlin_push_rhss3(bnds, shad, lshad, rem);
          const auto bnames = xa_cap_let_names(bnds, nullptr);
          const auto nshad = xa_sym_set_add_list(bnames, shad);
          const auto nlshad = xa_sym_set_add_list(bnames, lshad);
          return xa_o2_vlin_scan_loop(
            xa_pure_push_items(al_tail(args), nshad, nlshad, s1),
            curfn,
            mod,
            tbl
          );
        } else if (al_equal(xar_case_k, al_sym("let*"))) {
          const auto res = xa_o2_rlin_scan_letstar(al_head(args), shad, lshad, rem);
          return xa_o2_vlin_scan_loop(
            xa_pure_push_items(
              al_tail(args),
              al_nth(int64_t{0}, res),
              al_nth(int64_t{1}, res),
              al_nth(int64_t{2}, res)
            ),
            curfn,
            mod,
            tbl
          );
        } else if (al_equal(xar_case_k, al_sym("mv-let"))) {
          const auto s1 = al_cons(al_list(al_nth(int64_t{1}, args), shad, lshad), rem);
          const auto nshad = xa_sym_set_add_list(al_head(args), shad);
          const auto nlshad = xa_sym_set_add_list(al_head(args), lshad);
          return xa_o2_vlin_scan_loop(
            xa_pure_push_items(al_tail(al_tail(args)), nshad, nlshad, s1),
            curfn,
            mod,
            tbl
          );
        } else if (al_equal(xar_case_k, al_sym("lambda"))) {
          const auto nshad = xa_sym_set_add_list(al_head(args), shad);
          const auto nlshad = xa_sym_set_add_list(al_head(args), lshad);
          return xa_o2_vlin_scan_loop(
            xa_pure_push_items(al_tail(args), nshad, nlshad, rem),
            curfn,
            mod,
            tbl
          );
        } else if (al_equal(xar_case_k, al_sym("cond"))) {
          return xa_o2_vlin_scan_loop(xa_o2_rlin_push_cond3(args, shad, lshad, rem), curfn, mod, tbl);
        } else {
          const auto hn = al_str(hd);
          if ((al_len(hn) > int64_t{0}) && (al_at_c<0>(hn) == int64_t{95})) {
            if (al_equal(hn, "__xa_vec_lit")) {
              return xa_o2_vlin_scan_loop(rem, curfn, mod, tbl);
            } else if (al_equal(hn, "__xa_setq")) {
              return xa_o2_vlin_scan_loop(
                al_cons(al_list(al_nth(int64_t{1}, args), shad, lshad), rem),
                curfn,
                mod,
                tbl
              );
            } else {
              const auto tbl2 = al_if(al_is_null(xa_sb_has_p(hn, shad)), [&]() { return xa_o2_vlin_record_call(hn, args, curfn, shad, lshad, mod, tbl); }, [&]() { return tbl; });
              return xa_o2_vlin_scan_loop(xa_pure_push_items(args, shad, lshad, rem), curfn, mod, tbl2);
            }
          } else {
            const auto tbl2 = al_if(al_is_null(xa_sb_has_p(hn, shad)), [&]() { return xa_o2_vlin_record_call(hn, args, curfn, shad, lshad, mod, tbl); }, [&]() { return tbl; });
            return xa_o2_vlin_scan_loop(xa_pure_push_items(args, shad, lshad, rem), curfn, mod, tbl2);
          }
        }
      }
    }
  }
}

/// Scans every function body in the module to validate callers of flat-vector FBIP candidates.
[[nodiscard]] AlVal xa_o2_vlin_scan_defuns(auto names, auto mod, auto tbl) {
  if (al_is_null(names)) {
    return tbl;
  } else {
    const auto fn = al_head(names);
    const auto frec = al_tail(xa_sb_get(fn, xa_cmod_xcmfuns(mod)));
    const auto body = al_nth(int64_t{3}, frec);
    if (al_is_null(xa_o2_body_mentions_tbl_loop(body, tbl))) {
      return xa_o2_vlin_scan_defuns(al_tail(names), mod, tbl);
    } else {
      const auto shad0 = xa_sym_set_add_list(al_nth(int64_t{2}, frec), nullptr);
      const auto stk0 = xa_pure_push_items(body, shad0, nullptr, nullptr);
      const auto tbl2 = xa_o2_vlin_scan_loop(stk0, fn, mod, tbl);
      return xa_o2_vlin_scan_defuns(al_tail(names), mod, tbl2);
    }
  }
}

/// Extracts the FBIP linear-spine (cons-list) ownership map from slot 0 of `lintbl`.
[[nodiscard]] AlVal xa_lintbl_cons(auto ltbl) {
  if (al_is_pair(ltbl)) {
    return al_head(ltbl);
  } else {
    return nullptr;
  }
}

/// Extracts the FBIP flat-vector ownership map from slot 1 of `lintbl`.
[[nodiscard]] AlVal xa_lintbl_vec(auto ltbl) {
  if (al_is_pair(ltbl) && al_is_pair(al_tail(ltbl))) {
    return al_head(al_tail(ltbl));
  } else {
    return nullptr;
  }
}

/// Extracts the FBIP HAMT map ownership map from slot 2 of `lintbl`.
[[nodiscard]] AlVal xa_lintbl_map(auto ltbl) {
  if (al_is_pair(ltbl) && al_is_pair(al_tail(ltbl)) && al_is_pair(al_tail(al_tail(ltbl)))) {
    return al_head(al_tail(al_tail(ltbl)));
  } else {
    return nullptr;
  }
}

/// Extracts the FBIP in-place `reverse` ownership map (`rlin`) from slot 3 of `lintbl`.
[[nodiscard]] AlVal xa_lintbl_rev(auto ltbl) {
  if (al_is_pair(ltbl) &&
    al_is_pair(al_tail(ltbl)) &&
    al_is_pair(al_tail(al_tail(ltbl))) &&
    al_is_pair(al_tail(al_tail(al_tail(ltbl))))) {
    return al_head(al_tail(al_tail(al_tail(ltbl))));
  } else {
    return nullptr;
  }
}

/// Extracts the non-allocating function set (`noalloc`) from slot 4 of `lintbl`.
[[nodiscard]] AlVal xa_lintbl_noalloc(auto ltbl) {
  if (al_is_pair(ltbl) &&
    al_is_pair(al_tail(ltbl)) &&
    al_is_pair(al_tail(al_tail(ltbl))) &&
    al_is_pair(al_tail(al_tail(al_tail(ltbl)))) &&
    al_is_pair(al_tail(al_tail(al_tail(al_tail(ltbl)))))) {
    return al_head(al_tail(al_tail(al_tail(al_tail(ltbl)))));
  } else {
    return nullptr;
  }
}

/// Extracts the total/trap-free pure function set (`totaltbl`) from slot 5 of `lintbl`.
[[nodiscard]] AlVal xa_lintbl_total(auto lt) {
  return xa_nth_safe(int64_t{5}, lt);
}

/// Extracts the inter-procedural bounds-check-elimination table (`bcetbl`) from slot 6 of `lintbl`.
[[nodiscard]] AlVal xa_lintbl_bce(auto lt) {
  return xa_nth_safe(int64_t{6}, lt);
}

/// Verifies an external call-site argument allocates a fresh empty map (`make-map` or `map`).
[[nodiscard]] AlVal xa_o2_fresh_map_p(auto expr, auto shad, auto mod) {
  const auto uexpr = [&]() -> AlVal {
    if (al_is_pair(expr) &&
      al_is_sym(al_head(expr)) &&
      al_equal(al_str(al_head(expr)), "__xa_uniq") &&
      al_is_pair(al_tail(al_tail(expr)))) {
      return al_nth(int64_t{2}, expr);
    } else {
      return expr;
    }
  }();
  if (al_is_null(al_is_pair(uexpr)) ||
    al_is_null(al_is_sym(al_head(uexpr))) ||
    (!al_is_null(al_tail(uexpr)))) {
    return nullptr;
  } else {
    const auto hn = al_str(al_head(uexpr));
    const auto funs = xa_cmod_xcmfuns(mod);
    if ((!(al_is_null(xa_sb_has_p(hn, shad)))) || (!(al_is_null(xa_sb_get(hn, funs))))) {
      return nullptr;
    } else {
      return (al_equal(hn, "make-map") || al_equal(hn, "map"));
    }
  }
}

/// Pushes a sequence onto the FBIP HAMT map linearity stack, forwarding `tail` only to the final expression.
[[nodiscard]] AlVal xa_o2_mlin_push_seq(auto xs, auto tail, auto active, auto shad, auto canread, auto stk) {
  if (al_is_null(xs)) {
    return stk;
  } else if (al_is_null(al_tail(xs))) {
    return al_cons(al_list(al_head(xs), tail, active, shad, canread), stk);
  } else {
    return xa_o2_mlin_push_seq(
      al_tail(xs),
      tail,
      active,
      shad,
      canread,
      al_cons(al_list(al_head(xs), nullptr, active, shad, canread), stk)
    );
  }
}

/// Pushes non-tail expressions onto the FBIP HAMT map linearity stack.
[[nodiscard]] AlVal xa_o2_mlin_push_nontail(auto xs, auto active, auto shad, auto canread, auto stk) {
  if (al_is_null(xs)) {
    return stk;
  } else {
    return xa_o2_mlin_push_nontail(
      al_tail(xs),
      active,
      shad,
      canread,
      al_cons(al_list(al_head(xs), nullptr, active, shad, canread), stk)
    );
  }
}

/// Allows returning the active HAMT map at most once inside a tail `(values ...)` form without aliasing.
[[nodiscard]] AlVal xa_o2_mlin_push_values(auto args, auto active, auto shad, auto stk, auto seen) {
  if (al_is_null(args)) {
    return stk;
  } else {
    const auto a = al_head(args);
    if (al_is_null(seen) && al_truthy(xa_o2_is_var_p(a, active))) {
      return xa_o2_mlin_push_values(
        al_tail(args),
        active,
        shad,
        al_cons(al_list(a, true, active, shad, true), stk),
        true
      );
    } else {
      return xa_o2_mlin_push_values(
        al_tail(args),
        active,
        shad,
        al_cons(al_list(a, nullptr, active, shad, true), stk),
        seen
      );
    }
  }
}

/// Pushes non-linear self-TCO arguments with `canread=nil` so the map cannot be read or leaked in sibling args.
[[nodiscard]] AlVal xa_o2_mlin_push_other_args(auto args, auto idx, auto k, auto active, auto shad, auto stk) {
  if (al_is_null(args)) {
    return stk;
  } else if (al_equal(idx, k)) {
    return xa_o2_mlin_push_other_args(al_tail(args), (idx + int64_t{1}), k, active, shad, stk);
  } else {
    return xa_o2_mlin_push_other_args(
      al_tail(args),
      (idx + int64_t{1}),
      k,
      active,
      shad,
      al_cons(al_list(al_head(args), nullptr, active, shad, nullptr), stk)
    );
  }
}

/// Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP HAMT map linearity stack.
[[nodiscard]] AlVal xa_o2_mlin_push_cond(auto cls, auto tail, auto active, auto shad, auto canread, auto stk) {
  if (al_is_null(cls)) {
    return al_cons(true, stk);
  } else {
    const auto cl = al_head(cls);
    if (al_is_null(al_is_pair(cl))) {
      return nullptr;
    } else {
      const auto s1 = al_if(al_is_pair(al_tail(cl)), [&]() { return xa_o2_mlin_push_seq(al_tail(cl), tail, active, shad, canread, stk); }, [&]() { return stk; });
      return xa_o2_mlin_push_cond(
        al_tail(cls),
        tail,
        active,
        shad,
        canread,
        al_cons(al_list(al_head(cl), nullptr, active, shad, canread), s1)
      );
    }
  }
}

/// Validates and pushes `case` clause bodies onto the FBIP HAMT map linearity stack.
[[nodiscard]] AlVal xa_o2_mlin_push_case(auto cls, auto tail, auto active, auto shad, auto canread, auto stk) {
  if (al_is_null(cls)) {
    return al_cons(true, stk);
  } else {
    const auto cl = al_head(cls);
    if (al_is_null(al_is_pair(cl))) {
      return nullptr;
    } else {
      return xa_o2_mlin_push_case(
        al_tail(cls),
        tail,
        active,
        shad,
        canread,
        xa_o2_mlin_push_seq(al_tail(cl), tail, active, shad, canread, stk)
      );
    }
  }
}

/// Sequentially queues `let*` RHSs and tracks shadowing of the active FBIP HAMT map parameter.
[[nodiscard]] AlVal xa_o2_mlin_letstar_step(auto bnds, auto lbody, auto tail, auto active, auto shad, auto canread, auto rem) {
  if (al_is_null(bnds)) {
    return al_cons(true, xa_o2_mlin_push_seq(lbody, tail, active, shad, canread, rem));
  } else {
    const auto b0 = al_head(bnds);
    if (al_is_null(al_is_pair(b0)) ||
      al_is_null(al_is_sym(al_head(b0))) ||
      al_is_null(al_is_pair(al_tail(b0)))) {
      return nullptr;
    } else {
      const auto v0 = al_str(al_head(b0));
      const auto nact = al_if((al_truthy(active) && al_equal(v0, active)), [&]() { return nullptr; }, [&]() { return active; });
      const auto nshad = xa_avl_put(v0, true, shad);
      return xa_o2_mlin_letstar_step(
        al_tail(bnds),
        lbody,
        tail,
        nact,
        nshad,
        canread,
        al_cons(al_list(al_nth(int64_t{1}, b0), nullptr, active, shad, canread), rem)
      );
    }
  }
}

/// Whitelist of non-escaping map reads (`map-len`, `len`, `map-get`, `get`, `map-has`, `has`) allowed when
/// `canread` is true.
[[nodiscard]] AlVal xa_o2_mlin_safe_read_push(auto hn, auto args, auto active, auto shad, auto funs, auto canread, auto rem) {
  if (al_is_null(canread) ||
    (!(al_is_null(xa_sb_has_p(hn, shad)))) ||
    (!(al_is_null(xa_sb_get(hn, funs))))) {
    return nullptr;
  } else {
    const auto argc = xa_list_len(args);
    if (al_equal(argc, int64_t{1})) {
      if ((al_equal(hn, "map-len") || al_equal(hn, "len")) &&
        al_truthy(xa_o2_is_var_p(al_head(args), active))) {
        return al_cons(true, rem);
      } else {
        return nullptr;
      }
    } else if (al_equal(argc, int64_t{2}) &&
      (al_equal(hn, "map-get") ||
        al_equal(hn, "get") ||
        al_equal(hn, "map-has") ||
        al_equal(hn, "has")) &&
      al_truthy(xa_o2_is_var_p(al_head(args), active))) {
      return al_cons(true, al_cons(al_list(al_nth(int64_t{1}, args), nullptr, active, shad, nullptr), rem));
    } else {
      return nullptr;
    }
  }
}

/// Explicit-stack walk of a self-call argument of an `-O2` linear candidate `active` over `(expr . shad)` items:
/// accepts the parameter itself, an update chain on it (`mode` `'m`: `put`/`map-put` target slot 0; `'r`: the `cons`
/// tail) and joins of those (`if`, catch-all `cond`/`case`, `let`/`let*`, `progn`, diverging arms). Returns
/// `(kind . checks)`, kind 1 when some arm updates and 0 when every arm passes the parameter through, `checks` every
/// other subexpression (tests, keys, values, binder right-hand sides, diverging arms) the caller's linearity scan
/// proves never mentions `active`; nil when the argument has any other shape.
[[nodiscard]] AlVal xa_o2_join_arg_walk(auto stk, auto mode, auto active, auto funs, auto upd, auto checks) {
  if (al_is_null(stk)) {
    return al_cons((al_truthy(upd) ? int64_t{1} : int64_t{0}), checks);
  } else {
    const auto e = al_head(al_head(stk));
    const auto sh = al_tail(al_head(stk));
    if (al_is_sym(e)) {
      if (al_truthy(xa_o2_is_var_p(e, active))) {
        return xa_o2_join_arg_walk(al_tail(stk), mode, active, funs, upd, checks);
      } else {
        return nullptr;
      }
    } else if (!(al_is_pair(e) &&
      al_is_sym(al_head(e)) &&
      (!al_is_null(al_head(e))) &&
      al_truthy(xa_asm_proper_list_p(e)))) {
      return nullptr;
    } else {
      const auto r = xa_o2_join_form_step(al_str(al_head(e)), al_tail(e), sh, mode, active, funs);
      if (al_is_null(r)) {
        return nullptr;
      } else {
        return xa_o2_join_arg_walk(
          xa_append_fast(al_head(r), al_tail(stk)),
          mode,
          active,
          funs,
          al_or(upd, [&]() -> AlVal { return al_nth(int64_t{1}, r); }),
          xa_append_fast(al_nth(int64_t{2}, r), checks)
        );
      }
    }
  }
}

/// One xa-o2-join-arg-walk step for the form `(hn . args)`: `(arms upd-p checks)`, or nil for a shape it rejects (a
/// two-armed `if` or a `cond`/`case` without a catch-all falls through to nil, which is no linear value). `funs` is the
/// module function table, or `'none` when unknown, in which case a shadowable `error` never counts as diverging.
[[nodiscard]] AlVal xa_o2_join_form_step(auto hn, auto args, auto sh, auto mode, auto active, auto funs) {
  const auto argc = xa_list_len(args);
  if (al_equal(hn, "if")) {
    if (al_equal(argc, int64_t{3})) {
      return al_list(
        al_list(al_cons(al_nth(int64_t{1}, args), sh), al_cons(al_nth(int64_t{2}, args), sh)),
        nullptr,
        al_list(al_head(args))
      );
    } else {
      return nullptr;
    }
  } else if (al_equal(hn, "progn")) {
    if (argc > int64_t{0}) {
      return al_list(
        al_list(al_cons(xa_air_l_last_car(args), sh)),
        nullptr,
        xa_o2_join_butlast(args, nullptr)
      );
    } else {
      return nullptr;
    }
  } else if (al_equal(hn, "cond")) {
    return xa_o2_join_cond(args, sh, funs, nullptr, nullptr);
  } else if (al_equal(hn, "case")) {
    if (argc > int64_t{1}) {
      return xa_o2_join_case(al_tail(args), sh, nullptr, al_list(al_head(args)));
    } else {
      return nullptr;
    }
  } else if (al_equal(hn, "let") || al_equal(hn, "let*")) {
    return xa_o2_join_let(args, sh, active);
  } else if (al_equal(hn, "return-val") || al_equal(hn, "__xa_b_error")) {
    return al_list(nullptr, nullptr, args);
  } else if (al_truthy(xa_sb_has_p(hn, sh)) ||
    al_eq(funs, al_sym("none")) ||
    (!(al_is_null(xa_sb_get(hn, funs))))) {
    if (al_eq(mode, al_sym("r")) &&
      al_equal(hn, "cons") &&
      al_equal(argc, int64_t{2}) &&
      al_is_null(xa_sb_has_p(hn, sh))) {
      return al_list(al_list(al_cons(al_nth(int64_t{1}, args), sh)), true, al_list(al_head(args)));
    } else {
      return nullptr;
    }
  } else if (al_equal(hn, "error") || al_equal(hn, "__xa_contract_fail")) {
    return al_list(nullptr, nullptr, args);
  } else if (al_eq(mode, al_sym("m")) &&
    al_equal(argc, int64_t{3}) &&
    (al_equal(hn, "put") || al_equal(hn, "map-put"))) {
    return al_list(al_list(al_cons(al_head(args), sh)), true, al_tail(args));
  } else if (al_eq(mode, al_sym("r")) && al_equal(argc, int64_t{2}) && al_equal(hn, "cons")) {
    return al_list(al_list(al_cons(al_nth(int64_t{1}, args), sh)), true, al_list(al_head(args)));
  } else {
    return nullptr;
  }
}

/// `cond` step: every clause needs a body and the last test must be a catch-all, else nil. Returns the last body forms
/// as arms and the tests plus the other body forms as checks.
[[nodiscard]] AlVal xa_o2_join_cond(auto cls, auto sh, auto funs, auto arms, auto checks) {
  if (!(al_is_pair(cls) &&
    al_is_pair(al_head(cls)) &&
    al_truthy(xa_asm_proper_list_p(al_head(cls))) &&
    al_is_pair(al_tail(al_head(cls))))) {
    return nullptr;
  } else if (al_is_pair(al_tail(cls))) {
    return xa_o2_join_cond(
      al_tail(cls),
      sh,
      funs,
      al_cons(al_cons(xa_air_l_last_car(al_tail(al_head(cls))), sh), arms),
      al_cons(al_head(al_head(cls)), xa_o2_join_butlast(al_tail(al_head(cls)), checks))
    );
  } else if (al_truthy(xa_typ_cond_catch_all_p(
    al_head(al_head(cls)),
    sh,
    al_if(al_eq(funs, al_sym("none")), [&]() { return nullptr; }, [&]() { return funs; })
  ))) {
    return al_list(
      al_cons(al_cons(xa_air_l_last_car(al_tail(al_head(cls))), sh), arms),
      nullptr,
      xa_o2_join_butlast(al_tail(al_head(cls)), checks)
    );
  } else {
    return nullptr;
  }
}

/// `case` step: every clause needs a body and the last head must be a `t`/`else` default, else nil. Clause keys are
/// data, so only the key expression (already in `checks`) and the non-final body forms are checks.
[[nodiscard]] AlVal xa_o2_join_case(auto cls, auto sh, auto arms, auto checks) {
  if (!(al_is_pair(cls) &&
    al_is_pair(al_head(cls)) &&
    al_truthy(xa_asm_proper_list_p(al_head(cls))) &&
    al_is_pair(al_tail(al_head(cls))))) {
    return nullptr;
  } else if (al_is_pair(al_tail(cls))) {
    return xa_o2_join_case(
      al_tail(cls),
      sh,
      al_cons(al_cons(xa_air_l_last_car(al_tail(al_head(cls))), sh), arms),
      xa_o2_join_butlast(al_tail(al_head(cls)), checks)
    );
  } else if (al_truthy(xa_case_is_def_head_p(al_head(al_head(cls))))) {
    return al_list(
      al_cons(al_cons(xa_air_l_last_car(al_tail(al_head(cls))), sh), arms),
      nullptr,
      xa_o2_join_butlast(al_tail(al_head(cls)), checks)
    );
  } else {
    return nullptr;
  }
}

/// `let`/`let*` step: the body's last form is the arm (its binders shadow operator names), the right-hand sides and
/// the other body forms are checks; nil for a malformed binding or one that rebinds `active`.
[[nodiscard]] AlVal xa_o2_join_let(auto args, auto sh, auto active) {
  if (al_is_pair(args) &&
    al_is_pair(al_tail(args)) &&
    al_truthy(xa_asm_proper_list_p(al_head(args))) &&
    al_truthy(xa_o2_join_bnds_ok_p(al_head(args), active))) {
    const auto nsh = xa_sym_set_add_list(xa_cap_let_names(al_head(args), nullptr), sh);
    return al_list(
      al_list(al_cons(xa_air_l_last_car(al_tail(args)), nsh)),
      nullptr,
      xa_o2_collect_rhss(al_head(args), xa_o2_join_butlast(al_tail(args), nullptr))
    );
  } else {
    return nullptr;
  }
}

/// True when every binding of a walked `let` is `(name rhs)` with a symbol name other than `active`.
[[nodiscard]] AlVal xa_o2_join_bnds_ok_p(auto bnds, auto active) {
  if (al_is_null(bnds)) {
    return true;
  } else if (al_is_pair(al_head(bnds)) &&
    al_is_sym(al_head(al_head(bnds))) &&
    (!al_is_null(al_head(al_head(bnds)))) &&
    al_is_pair(al_tail(al_head(bnds))) &&
    al_is_null(al_tail(al_tail(al_head(bnds)))) &&
    (!(al_truthy(xa_o2_is_var_p(al_head(al_head(bnds)), active))))) {
    return xa_o2_join_bnds_ok_p(al_tail(bnds), active);
  } else {
    return nullptr;
  }
}

/// Every element but the last of a non-empty proper list, prepended in reverse onto `acc`.
[[nodiscard]] AlVal xa_o2_join_butlast(auto xs, auto acc) {
  if (al_is_pair(al_tail(xs))) {
    return xa_o2_join_butlast(al_tail(xs), al_cons(al_head(xs), acc));
  } else {
    return acc;
  }
}

/// Recognizes a pass-through (`0`) or in-place updating (`1`: a `map-put`/`put` chain) self-TCO argument for HAMT map
/// FBIP, also through joins (xa-o2-join-arg-walk): `(kind . checks)`, `checks` being the expressions that may not
/// mention the map, or nil.
[[nodiscard]] AlVal xa_o2_mlin_self_arg_k(auto ak, auto active, auto shad, auto funs) {
  return xa_o2_join_arg_walk(
    al_list(al_cons(ak, shad)),
    al_sym("m"),
    active,
    funs,
    nullptr,
    nullptr
  );
}

/// Explicit-stack FBIP HAMT map linearity checker proving a map parameter never aliases and has an in-place
/// `map-put` self-TCO.
[[nodiscard]] AlVal xa_o2_mlin_loop(auto stk, auto fname, auto arity, auto k, auto funs, auto has_reuse) {
  if (al_is_null(stk)) {
    return has_reuse;
  } else {
    const auto it = al_head(stk);
    const auto rem = al_tail(stk);
    const auto expr = al_nth(int64_t{0}, it);
    const auto tail = al_nth(int64_t{1}, it);
    const auto active = al_nth(int64_t{2}, it);
    const auto shad = al_nth(int64_t{3}, it);
    const auto canread = al_nth(int64_t{4}, it);
    if (al_is_sym(expr)) {
      if (al_truthy(active) && al_equal(al_str(expr), active)) {
        if (al_truthy(tail) && al_truthy(canread)) {
          return xa_o2_mlin_loop(rem, fname, arity, k, funs, has_reuse);
        } else {
          return nullptr;
        }
      } else {
        return xa_o2_mlin_loop(rem, fname, arity, k, funs, has_reuse);
      }
    } else if (al_is_null(al_is_pair(expr))) {
      return xa_o2_mlin_loop(rem, fname, arity, k, funs, has_reuse);
    } else {
      const auto hd = al_head(expr);
      const auto args = al_tail(expr);
      if (al_is_null(al_is_sym(hd))) {
        return xa_o2_mlin_loop(
          xa_o2_mlin_push_nontail(expr, active, shad, canread, rem),
          fname,
          arity,
          k,
          funs,
          has_reuse
        );
      } else {
        const auto hn = al_str(hd);
        if (al_truthy(active) && al_equal(hn, active)) {
          return nullptr;
        } else if (al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit")) {
          return xa_o2_mlin_loop(rem, fname, arity, k, funs, has_reuse);
        } else if (al_equal(hn, "with-arena")) {
          if (al_truthy(active) && al_truthy(xa_exprs_use_var_p(args, active))) {
            return nullptr;
          } else {
            return xa_o2_mlin_loop(
              xa_o2_mlin_push_nontail(args, nullptr, shad, canread, rem),
              fname,
              arity,
              k,
              funs,
              has_reuse
            );
          }
        } else if (al_equal(hn, "__xa_uniq")) {
          return xa_o2_mlin_loop(
            al_if(al_is_pair(al_tail(args)), [&]() { return al_cons(al_list(al_nth(int64_t{1}, args), tail, active, shad, canread), rem); }, [&]() { return rem; }),
            fname,
            arity,
            k,
            funs,
            has_reuse
          );
        } else if (al_equal(hn, "if")) {
          const auto argc = xa_list_len(args);
          if (al_equal(argc, int64_t{2})) {
            const auto s1 = al_cons(al_list(al_nth(int64_t{1}, args), tail, active, shad, canread), rem);
            return xa_o2_mlin_loop(
              al_cons(al_list(al_head(args), nullptr, active, shad, canread), s1),
              fname,
              arity,
              k,
              funs,
              has_reuse
            );
          } else if (al_equal(argc, int64_t{3})) {
            const auto s1 = al_cons(al_list(al_nth(int64_t{2}, args), tail, active, shad, canread), rem);
            const auto s2 = al_cons(al_list(al_nth(int64_t{1}, args), tail, active, shad, canread), s1);
            return xa_o2_mlin_loop(
              al_cons(al_list(al_head(args), nullptr, active, shad, canread), s2),
              fname,
              arity,
              k,
              funs,
              has_reuse
            );
          } else {
            return xa_o2_mlin_loop(
              xa_o2_mlin_push_nontail(args, active, shad, canread, rem),
              fname,
              arity,
              k,
              funs,
              has_reuse
            );
          }
        } else if (al_equal(hn, "and") || al_equal(hn, "or") || al_equal(hn, "progn")) {
          return xa_o2_mlin_loop(
            xa_o2_mlin_push_seq(args, tail, active, shad, canread, rem),
            fname,
            arity,
            k,
            funs,
            has_reuse
          );
        } else if (al_equal(hn, "values")) {
          if (al_truthy(tail) && al_truthy(active) && al_truthy(canread)) {
            return xa_o2_mlin_loop(
              xa_o2_mlin_push_values(args, active, shad, rem, nullptr),
              fname,
              arity,
              k,
              funs,
              has_reuse
            );
          } else {
            return xa_o2_mlin_loop(
              xa_o2_mlin_push_nontail(args, active, shad, canread, rem),
              fname,
              arity,
              k,
              funs,
              has_reuse
            );
          }
        } else if (al_equal(hn, "cond")) {
          const auto cr = xa_o2_mlin_push_cond(args, tail, active, shad, canread, rem);
          if (al_is_null(cr)) {
            return nullptr;
          } else {
            return xa_o2_mlin_loop(al_tail(cr), fname, arity, k, funs, has_reuse);
          }
        } else if (al_equal(hn, "case")) {
          if (al_is_null(al_is_pair(args)) || al_is_null(al_is_pair(al_tail(args)))) {
            return nullptr;
          } else {
            const auto cr = xa_o2_mlin_push_case(
              al_tail(args),
              tail,
              active,
              shad,
              canread,
              al_cons(al_list(al_head(args), nullptr, active, shad, canread), rem)
            );
            if (al_is_null(cr)) {
              return nullptr;
            } else {
              return xa_o2_mlin_loop(al_tail(cr), fname, arity, k, funs, has_reuse);
            }
          }
        } else if (al_equal(hn, "let")) {
          if (al_is_null(al_is_pair(args)) ||
            al_is_null(al_is_pair(al_tail(args))) ||
            al_is_null(xa_o2_vlin_let_bnds_ok_p(al_head(args)))) {
            return nullptr;
          } else {
            const auto bnds = al_head(args);
            const auto nact = al_if((al_truthy(active) && al_truthy(xa_euv_bnds_has_p(bnds, active))), [&]() { return nullptr; }, [&]() { return active; });
            const auto nshad = xa_sym_set_add_list(xa_let_bind_names(bnds, nullptr), shad);
            const auto s1 = xa_o2_mlin_push_seq(al_tail(args), tail, nact, nshad, canread, rem);
            return xa_o2_mlin_loop(
              xa_o2_mlin_push_nontail(xa_o2_collect_rhss(bnds, nullptr), active, shad, canread, s1),
              fname,
              arity,
              k,
              funs,
              has_reuse
            );
          }
        } else if (al_equal(hn, "let*")) {
          if (al_is_null(al_is_pair(args)) || al_is_null(al_is_pair(al_tail(args)))) {
            return nullptr;
          } else {
            const auto lr = xa_o2_mlin_letstar_step(al_head(args), al_tail(args), tail, active, shad, canread, rem);
            if (al_is_null(lr)) {
              return nullptr;
            } else {
              return xa_o2_mlin_loop(al_tail(lr), fname, arity, k, funs, has_reuse);
            }
          }
        } else if (al_equal(hn, "mv-let")) {
          if (al_is_null(al_is_pair(args)) ||
            al_is_null(al_is_pair(al_tail(args))) ||
            al_is_null(al_is_pair(al_tail(al_tail(args))))) {
            return nullptr;
          } else {
            const auto nact = al_if((al_truthy(active) && al_truthy(xa_euv_sym_in_list_p(al_head(args), active))), [&]() { return nullptr; }, [&]() { return active; });
            const auto nshad = xa_sym_set_add_list(al_head(args), shad);
            const auto s1 = xa_o2_mlin_push_seq(al_tail(al_tail(args)), tail, nact, nshad, canread, rem);
            return xa_o2_mlin_loop(
              al_cons(al_list(al_nth(int64_t{1}, args), nullptr, active, shad, canread), s1),
              fname,
              arity,
              k,
              funs,
              has_reuse
            );
          }
        } else if (al_equal(hn, "lambda")) {
          if (al_is_null(al_is_pair(args)) ||
            (al_truthy(active) &&
              (!(al_truthy(xa_euv_sym_in_list_p(al_head(args), active)))) &&
              al_truthy(xa_exprs_use_var_p(al_tail(args), active)))) {
            return nullptr;
          } else {
            const auto nshad = xa_sym_set_add_list(al_head(args), shad);
            return xa_o2_mlin_loop(
              xa_o2_mlin_push_nontail(al_tail(args), nullptr, nshad, canread, rem),
              fname,
              arity,
              k,
              funs,
              has_reuse
            );
          }
        } else if (al_equal(hn, "__xa_setq")) {
          if (al_is_null(al_is_pair(args)) ||
            al_is_null(al_is_sym(al_head(args))) ||
            al_is_null(al_is_pair(al_tail(args)))) {
            return nullptr;
          } else if (al_truthy(active) && al_equal(al_str(al_head(args)), active)) {
            return nullptr;
          } else {
            return xa_o2_mlin_loop(
              al_cons(al_list(al_nth(int64_t{1}, args), nullptr, active, shad, canread), rem),
              fname,
              arity,
              k,
              funs,
              has_reuse
            );
          }
        } else {
          const auto sr = al_if(al_truthy(active), [&]() { return xa_o2_mlin_safe_read_push(hn, args, active, shad, funs, canread, rem); }, [&]() { return nullptr; });
          if (al_is_null(al_is_null(sr))) {
            return xa_o2_mlin_loop(al_tail(sr), fname, arity, k, funs, has_reuse);
          } else if (al_equal(hn, fname) && al_is_null(xa_sb_has_p(hn, shad))) {
            if (al_is_null(tail) ||
              al_is_null(active) ||
              al_is_null(canread) ||
              (!(al_equal(xa_list_len(args), arity)))) {
              return nullptr;
            } else {
              const auto akres = xa_o2_mlin_self_arg_k(al_nth(k, args), active, shad, funs);
              if (al_is_null(akres)) {
                return nullptr;
              } else {
                const auto kind = al_head(akres);
                const auto nreuse = al_if(al_equal(kind, int64_t{1}), [&]() { return true; }, [&]() { return has_reuse; });
                const auto s1 = xa_o2_mlin_push_other_args(args, int64_t{0}, k, active, shad, rem);
                const auto s2 = xa_o2_mlin_push_nontail(al_tail(akres), active, shad, nullptr, s1);
                return xa_o2_mlin_loop(s2, fname, arity, k, funs, nreuse);
              }
            }
          } else {
            return xa_o2_mlin_loop(
              xa_o2_mlin_push_nontail(args, active, shad, canread, rem),
              fname,
              arity,
              k,
              funs,
              has_reuse
            );
          }
        }
      }
    }
  }
}

/// Verifies whether parameter `k` of a function satisfies FBIP HAMT map linear ownership across its body.
[[nodiscard]] AlVal xa_o2_check_mlin_body(auto fname, auto arity, auto k, auto pname, auto params, auto body, auto funs) {
  const auto shad0 = xa_sym_set_add_list(params, nullptr);
  return xa_o2_mlin_loop(
    xa_o2_mlin_push_seq(body, true, pname, shad0, true, nullptr),
    fname,
    arity,
    k,
    funs,
    nullptr
  );
}

/// Computes initial per-parameter FBIP HAMT map candidate flags for unmutated, uncaptured parameters.
[[nodiscard]] AlVal xa_o2_mlin_init_flags(auto fname, auto arity, auto params, auto idx, auto allparams, auto body, auto mset, auto cset, auto has1, auto funs, auto acc) {
  if (al_is_null(params)) {
    if (al_truthy(has1)) {
      return al_cons(true, al_reverse(acc));
    } else {
      return nullptr;
    }
  } else {
    const auto pn = al_str(al_head(params));
    const auto ok = al_and(
      al_is_null(xa_sb_has_p(pn, mset)),
      [&]() -> AlVal {
        return al_and(
          al_is_null(xa_sb_has_p(pn, cset)),
          [&]() -> AlVal {
            return xa_o2_check_mlin_body(fname, arity, idx, pn, allparams, body, funs);
          }
        );
      }
    );
    const auto flg = (al_truthy(ok) ? int64_t{1} : int64_t{0});
    const auto nh = al_if(al_truthy(ok), [&]() { return true; }, [&]() { return has1; });
    return xa_o2_mlin_init_flags(
      fname,
      arity,
      al_tail(params),
      (idx + int64_t{1}),
      allparams,
      body,
      mset,
      cset,
      nh,
      funs,
      al_cons(flg, acc)
    );
  }
}

/// Intersects an external call site's fresh-map proofs against a callee's HAMT map FBIP parameter flags.
[[nodiscard]] AlVal xa_o2_mlin_merge_ext(auto args, auto flags, auto shad, auto mod, auto acc) {
  if (al_is_null(flags)) {
    return al_reverse(acc);
  } else {
    const auto flg = al_head(flags);
    if (al_equal(flg, int64_t{0})) {
      return xa_o2_mlin_merge_ext(al_tail(args), al_tail(flags), shad, mod, al_cons(int64_t{0}, acc));
    } else if (al_truthy(xa_o2_fresh_map_p(al_head(args), shad, mod))) {
      return xa_o2_mlin_merge_ext(al_tail(args), al_tail(flags), shad, mod, al_cons(int64_t{1}, acc));
    } else {
      return xa_o2_mlin_merge_ext(al_tail(args), al_tail(flags), shad, mod, al_cons(int64_t{0}, acc));
    }
  }
}

/// Intersects self-call arguments against HAMT map FBIP flags, accepting fresh maps or unshadowed
/// parameter pass-through/`map-put`/`put` updates.
[[nodiscard]] AlVal xa_o2_mlin_merge_self(auto args, auto params, auto flags, auto shad, auto lshad, auto mod, auto acc) {
  if (al_is_null(flags)) {
    return al_reverse(acc);
  } else {
    const auto flg = al_head(flags);
    const auto a0 = al_head(args);
    const auto pn = al_str(al_head(params));
    if (al_equal(flg, int64_t{0})) {
      return xa_o2_mlin_merge_self(
        al_tail(args),
        al_tail(params),
        al_tail(flags),
        shad,
        lshad,
        mod,
        al_cons(int64_t{0}, acc)
      );
    } else if (al_truthy(xa_o2_fresh_map_p(a0, shad, mod)) ||
      (al_is_null(xa_sb_has_p(pn, lshad)) &&
        (!(al_is_null(xa_o2_mlin_self_arg_k(a0, pn, shad, xa_cmod_xcmfuns(mod))))))) {
      return xa_o2_mlin_merge_self(
        al_tail(args),
        al_tail(params),
        al_tail(flags),
        shad,
        lshad,
        mod,
        al_cons(int64_t{1}, acc)
      );
    } else {
      return xa_o2_mlin_merge_self(
        al_tail(args),
        al_tail(params),
        al_tail(flags),
        shad,
        lshad,
        mod,
        al_cons(int64_t{0}, acc)
      );
    }
  }
}

/// Records a direct call site against the HAMT map FBIP table, marking escape on arity mismatch and
/// validating both external and self-calls.
[[nodiscard]] AlVal xa_o2_mlin_record_call(auto hname, auto args, auto curfn, auto shad, auto lshad, auto mod, auto tbl) {
  const auto hit = xa_sb_get(hname, tbl);
  if (al_is_null(hit)) {
    return tbl;
  } else {
    const auto ent = al_tail(hit);
    if (al_equal(al_nth(int64_t{1}, ent), int64_t{1})) {
      return tbl;
    } else {
      const auto frec = al_tail(xa_sb_get(hname, xa_cmod_xcmfuns(mod)));
      if (!(al_equal(xa_list_len(args), al_nth(int64_t{1}, frec)))) {
        return xa_fp_mark_escape(hname, tbl);
      } else if (al_equal(hname, curfn)) {
        const auto nflags = xa_o2_mlin_merge_self(
          args,
          al_nth(int64_t{2}, frec),
          al_nth(int64_t{2}, ent),
          shad,
          lshad,
          mod,
          nullptr
        );
        return xa_sb_put(hname, al_list(al_nth(int64_t{0}, ent), int64_t{0}, nflags), tbl);
      } else {
        const auto nflags = xa_o2_mlin_merge_ext(args, al_nth(int64_t{2}, ent), shad, mod, nullptr);
        return xa_sb_put(hname, al_list(int64_t{1}, int64_t{0}, nflags), tbl);
      }
    }
  }
}

/// Explicit-stack call-site and escape scanner verifying all callers pass fresh or linear maps to HAMT map FBIP callees.
[[nodiscard]] AlVal xa_o2_mlin_scan_loop(auto stk, auto curfn, auto mod, auto tbl) {
  if (al_is_null(stk)) {
    return tbl;
  } else {
    const auto top = al_head(stk);
    const auto rem = al_tail(stk);
    const auto expr = al_nth(int64_t{0}, top);
    const auto shad = al_nth(int64_t{1}, top);
    const auto lshad = al_nth(int64_t{2}, top);
    if (al_is_sym(expr)) {
      const auto nm = al_str(expr);
      if (al_is_null(xa_sb_has_p(nm, shad))) {
        return xa_o2_mlin_scan_loop(rem, curfn, mod, xa_fp_mark_escape(nm, tbl));
      } else {
        return xa_o2_mlin_scan_loop(rem, curfn, mod, tbl);
      }
    } else if (al_is_null(al_is_pair(expr))) {
      return xa_o2_mlin_scan_loop(rem, curfn, mod, tbl);
    } else {
      const auto hd = al_head(expr);
      const auto args = al_tail(expr);
      if (al_is_null(al_is_sym(hd))) {
        return xa_o2_mlin_scan_loop(xa_pure_push_items(expr, shad, lshad, rem), curfn, mod, tbl);
      } else {
        const auto hn = al_str(hd);
        if (al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit")) {
          return xa_o2_mlin_scan_loop(rem, curfn, mod, tbl);
        } else if (al_equal(hn, "case")) {
          return xa_o2_mlin_scan_loop(
            al_cons(al_list(al_head(args), shad, lshad), xa_o2_rlin_push_case3(al_tail(args), shad, lshad, rem)),
            curfn,
            mod,
            tbl
          );
        } else if (al_equal(hn, "let")) {
          const auto bnds = al_head(args);
          const auto s1 = xa_o2_rlin_push_rhss3(bnds, shad, lshad, rem);
          const auto bnames = xa_cap_let_names(bnds, nullptr);
          const auto nshad = xa_sym_set_add_list(bnames, shad);
          const auto nlshad = xa_sym_set_add_list(bnames, lshad);
          return xa_o2_mlin_scan_loop(
            xa_pure_push_items(al_tail(args), nshad, nlshad, s1),
            curfn,
            mod,
            tbl
          );
        } else if (al_equal(hn, "let*")) {
          const auto res = xa_o2_rlin_scan_letstar(al_head(args), shad, lshad, rem);
          return xa_o2_mlin_scan_loop(
            xa_pure_push_items(
              al_tail(args),
              al_nth(int64_t{0}, res),
              al_nth(int64_t{1}, res),
              al_nth(int64_t{2}, res)
            ),
            curfn,
            mod,
            tbl
          );
        } else if (al_equal(hn, "mv-let")) {
          const auto s1 = al_cons(al_list(al_nth(int64_t{1}, args), shad, lshad), rem);
          const auto nshad = xa_sym_set_add_list(al_head(args), shad);
          const auto nlshad = xa_sym_set_add_list(al_head(args), lshad);
          return xa_o2_mlin_scan_loop(
            xa_pure_push_items(al_tail(al_tail(args)), nshad, nlshad, s1),
            curfn,
            mod,
            tbl
          );
        } else if (al_equal(hn, "lambda")) {
          const auto nshad = xa_sym_set_add_list(al_head(args), shad);
          const auto nlshad = xa_sym_set_add_list(al_head(args), lshad);
          return xa_o2_mlin_scan_loop(
            xa_pure_push_items(al_tail(args), nshad, nlshad, rem),
            curfn,
            mod,
            tbl
          );
        } else if (al_equal(hn, "cond")) {
          return xa_o2_mlin_scan_loop(xa_o2_rlin_push_cond3(args, shad, lshad, rem), curfn, mod, tbl);
        } else if (al_equal(hn, "__xa_setq")) {
          return xa_o2_mlin_scan_loop(
            al_cons(al_list(al_nth(int64_t{1}, args), shad, lshad), rem),
            curfn,
            mod,
            tbl
          );
        } else {
          const auto tbl2 = al_if(al_is_null(xa_sb_has_p(hn, shad)), [&]() { return xa_o2_mlin_record_call(hn, args, curfn, shad, lshad, mod, tbl); }, [&]() { return tbl; });
          return xa_o2_mlin_scan_loop(xa_pure_push_items(args, shad, lshad, rem), curfn, mod, tbl2);
        }
      }
    }
  }
}

/// Scans every function body in the module to validate callers of HAMT map FBIP candidates.
[[nodiscard]] AlVal xa_o2_mlin_scan_defuns(auto names, auto mod, auto tbl) {
  if (al_is_null(names)) {
    return tbl;
  } else {
    const auto fn = al_head(names);
    const auto frec = al_tail(xa_sb_get(fn, xa_cmod_xcmfuns(mod)));
    const auto body = al_nth(int64_t{3}, frec);
    if (al_is_null(xa_o2_body_mentions_tbl_loop(body, tbl))) {
      return xa_o2_mlin_scan_defuns(al_tail(names), mod, tbl);
    } else {
      const auto shad0 = xa_sym_set_add_list(al_nth(int64_t{2}, frec), nullptr);
      const auto stk0 = xa_pure_push_items(body, shad0, nullptr, nullptr);
      const auto tbl2 = xa_o2_mlin_scan_loop(stk0, fn, mod, tbl);
      return xa_o2_mlin_scan_defuns(al_tail(names), mod, tbl2);
    }
  }
}

/// Disables FBIP in-place `reverse` analysis module-wide if any user function shadows `cons`, `reverse`,
/// `null`, `pairp`, `list`, or `values`.
[[nodiscard]] AlVal xa_o2_rlin_ops_shadowed_p(auto funs) {
  return ((!(al_is_null(xa_sb_get("cons", funs)))) ||
    (!(al_is_null(xa_sb_get("reverse", funs)))) ||
    (!(al_is_null(xa_sb_get("null", funs)))) ||
    (!(al_is_null(xa_sb_get("pairp", funs)))) ||
    (!(al_is_null(xa_sb_get("list", funs)))) ||
    (!(al_is_null(xa_sb_get("values", funs)))));
}

/// Collects all arguments of a self-TCO call except the accumulator at parameter index `k`.
[[nodiscard]] AlVal xa_o2_rlin_other_args(auto args, auto idx, auto k, auto acc) {
  if (al_is_null(args)) {
    return al_reverse(acc);
  } else if (al_equal(idx, k)) {
    return xa_o2_rlin_other_args(al_tail(args), (idx + int64_t{1}), k, acc);
  } else {
    return xa_o2_rlin_other_args(al_tail(args), (idx + int64_t{1}), k, al_cons(al_head(args), acc));
  }
}

/// Recognizes `(reverse active)` in tail position for in-place destructive list reversal.
[[nodiscard]] AlVal xa_o2_rlin_rev_of_p(auto expr, auto active, auto shad) {
  return al_and(
    al_is_pair(expr),
    [&]() -> AlVal {
      return al_and(
        al_is_sym(al_head(expr)),
        [&]() -> AlVal {
          return al_and(
            al_equal(al_str(al_head(expr)), "reverse"),
            [&]() -> AlVal {
              return al_and(
                al_is_null(xa_sb_has_p("reverse", shad)),
                [&]() -> AlVal {
                  return al_and(
                    al_equal(xa_list_len(al_tail(expr)), int64_t{1}),
                    [&]() -> AlVal {
                      return xa_o2_is_var_p(al_nth(int64_t{1}, expr), active);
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

/// Splits a tail `(values ...)` arg list to verify `(reverse active)` occurs at most once alongside
/// non-aliasing siblings.
[[nodiscard]] AlVal xa_o2_rlin_values_split(auto args, auto active, auto shad, auto revseen, auto others) {
  if (al_is_null(args)) {
    return al_cons(revseen, al_reverse(others));
  } else {
    const auto a = al_head(args);
    if (al_is_null(revseen) && al_truthy(xa_o2_rlin_rev_of_p(a, active, shad))) {
      return xa_o2_rlin_values_split(al_tail(args), active, shad, true, others);
    } else {
      return xa_o2_rlin_values_split(al_tail(args), active, shad, revseen, al_cons(a, others));
    }
  }
}

/// Whitelist of non-escaping predicates (`null`, `pairp`) permitted on an active `rlin` accumulator.
[[nodiscard]] AlVal xa_o2_rlin_safe_pred_p(auto hn, auto args, auto active, auto shad) {
  return al_and(
    al_is_null(xa_sb_has_p(hn, shad)),
    [&]() -> AlVal {
      return al_and(
        al_equal(xa_list_len(args), int64_t{1}),
        [&]() -> AlVal {
          return al_and(
            (al_equal(hn, "null") || al_equal(hn, "pairp")),
            [&]() -> AlVal {
              return xa_o2_is_var_p(al_head(args), active);
            }
          );
        }
      );
    }
  );
}

/// Explicit-stack FBIP `rlin` verifier proving an accumulator is only extended via `cons`, never escapes,
/// and ends in tail `reverse`.
[[nodiscard]] AlVal xa_o2_rlin_loop(auto stk, auto fname, auto arity, auto k, auto has_rev) {
  if (al_is_null(stk)) {
    return has_rev;
  } else {
    const auto it = al_head(stk);
    const auto rem = al_tail(stk);
    const auto expr = al_nth(int64_t{0}, it);
    const auto tail = al_nth(int64_t{1}, it);
    const auto active = al_nth(int64_t{2}, it);
    const auto shad = al_nth(int64_t{3}, it);
    if (al_is_null(active)) {
      return xa_o2_rlin_loop(rem, fname, arity, k, has_rev);
    } else if (al_is_sym(expr)) {
      if (al_equal(al_str(expr), active)) {
        return nullptr;
      } else {
        return xa_o2_rlin_loop(rem, fname, arity, k, has_rev);
      }
    } else if (al_is_null(al_is_pair(expr))) {
      return xa_o2_rlin_loop(rem, fname, arity, k, has_rev);
    } else {
      const auto hd = al_head(expr);
      const auto args = al_tail(expr);
      if (al_is_null(al_is_sym(hd))) {
        return xa_o2_rlin_loop(
          xa_o2_lin_push_all_nontail(expr, active, shad, rem),
          fname,
          arity,
          k,
          has_rev
        );
      } else {
        const auto hn = al_str(hd);
        if (al_equal(hn, active)) {
          return nullptr;
        } else if (al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit")) {
          return xa_o2_rlin_loop(rem, fname, arity, k, has_rev);
        } else if (al_equal(hn, "with-arena")) {
          if (al_truthy(xa_exprs_use_var_p(args, active))) {
            return nullptr;
          } else {
            return xa_o2_rlin_loop(rem, fname, arity, k, has_rev);
          }
        } else if (al_equal(hn, "__xa_uniq")) {
          return xa_o2_rlin_loop(
            al_if(al_is_pair(al_tail(args)), [&]() { return al_cons(al_list(al_nth(int64_t{1}, args), tail, active, shad), rem); }, [&]() { return rem; }),
            fname,
            arity,
            k,
            has_rev
          );
        } else if (al_equal(hn, "if")) {
          const auto argc = xa_list_len(args);
          if (al_equal(argc, int64_t{2})) {
            const auto s1 = al_cons(al_list(al_nth(int64_t{1}, args), tail, active, shad), rem);
            return xa_o2_rlin_loop(
              al_cons(al_list(al_head(args), nullptr, active, shad), s1),
              fname,
              arity,
              k,
              has_rev
            );
          } else if (al_equal(argc, int64_t{3})) {
            const auto s1 = al_cons(al_list(al_nth(int64_t{2}, args), tail, active, shad), rem);
            const auto s2 = al_cons(al_list(al_nth(int64_t{1}, args), tail, active, shad), s1);
            return xa_o2_rlin_loop(
              al_cons(al_list(al_head(args), nullptr, active, shad), s2),
              fname,
              arity,
              k,
              has_rev
            );
          } else {
            return nullptr;
          }
        } else if (al_equal(hn, "progn")) {
          return xa_o2_rlin_loop(
            xa_o2_lin_push_seq(args, tail, active, shad, rem),
            fname,
            arity,
            k,
            has_rev
          );
        } else if (al_equal(hn, "cond")) {
          const auto cr = xa_o2_vlin_push_cond(args, tail, active, shad, rem);
          if (al_is_null(cr)) {
            return nullptr;
          } else {
            return xa_o2_rlin_loop(al_tail(cr), fname, arity, k, has_rev);
          }
        } else if (al_equal(hn, "case")) {
          if (al_is_null(al_is_pair(args)) || al_is_null(al_is_pair(al_tail(args)))) {
            return nullptr;
          } else {
            const auto cr = xa_o2_lin_push_case(
              al_tail(args),
              tail,
              active,
              shad,
              al_cons(al_list(al_head(args), nullptr, active, shad), rem)
            );
            if (al_is_null(cr)) {
              return nullptr;
            } else {
              return xa_o2_rlin_loop(al_tail(cr), fname, arity, k, has_rev);
            }
          }
        } else if (al_equal(hn, "let")) {
          if (al_is_null(al_is_pair(args)) ||
            al_is_null(al_is_pair(al_tail(args))) ||
            al_is_null(xa_o2_vlin_let_bnds_ok_p(al_head(args)))) {
            return nullptr;
          } else {
            const auto bnds = al_head(args);
            const auto bnames = xa_cap_let_names(bnds, nullptr);
            const auto nact = al_if(al_truthy(xa_euv_sym_in_list_p(bnames, active)), [&]() { return nullptr; }, [&]() { return active; });
            const auto nshad = xa_sym_set_add_list(bnames, shad);
            const auto s1 = xa_o2_lin_push_seq(al_tail(args), tail, nact, nshad, rem);
            return xa_o2_rlin_loop(
              xa_o2_lin_push_all_nontail(xa_o2_collect_rhss(bnds, nullptr), active, shad, s1),
              fname,
              arity,
              k,
              has_rev
            );
          }
        } else if (al_equal(hn, "let*")) {
          if (al_is_null(al_is_pair(args)) || al_is_null(al_is_pair(al_tail(args)))) {
            return nullptr;
          } else {
            const auto lr = xa_o2_vlin_letstar_step(al_head(args), al_tail(args), tail, active, shad, rem);
            if (al_is_null(lr)) {
              return nullptr;
            } else {
              return xa_o2_rlin_loop(al_tail(lr), fname, arity, k, has_rev);
            }
          }
        } else if (al_equal(hn, "mv-let")) {
          if (al_is_null(al_is_pair(args)) ||
            al_is_null(al_is_pair(al_tail(args))) ||
            al_is_null(al_is_pair(al_tail(al_tail(args)))) ||
            al_is_null(xa_o2_sc_all_syms_p(al_head(args)))) {
            return nullptr;
          } else {
            const auto vars = al_head(args);
            const auto nact = al_if(al_truthy(xa_euv_sym_in_list_p(vars, active)), [&]() { return nullptr; }, [&]() { return active; });
            const auto nshad = xa_sym_set_add_list(vars, shad);
            const auto s1 = xa_o2_lin_push_seq(al_tail(al_tail(args)), tail, nact, nshad, rem);
            return xa_o2_rlin_loop(
              al_cons(al_list(al_nth(int64_t{1}, args), nullptr, active, shad), s1),
              fname,
              arity,
              k,
              has_rev
            );
          }
        } else if (al_equal(hn, "lambda")) {
          if (al_is_null(al_is_pair(args)) || al_is_null(xa_o2_sc_all_syms_p(al_head(args)))) {
            return nullptr;
          } else if ((!(al_truthy(xa_euv_sym_in_list_p(al_head(args), active)))) &&
            al_truthy(xa_exprs_use_var_p(al_tail(args), active))) {
            return nullptr;
          } else {
            return xa_o2_rlin_loop(rem, fname, arity, k, has_rev);
          }
        } else if (al_equal(hn, "__xa_setq")) {
          if (al_is_null(al_is_pair(args)) ||
            al_is_null(al_is_sym(al_head(args))) ||
            al_is_null(al_is_pair(al_tail(args)))) {
            return nullptr;
          } else if (al_equal(al_str(al_head(args)), active)) {
            return nullptr;
          } else {
            return xa_o2_rlin_loop(
              al_cons(al_list(al_nth(int64_t{1}, args), nullptr, active, shad), rem),
              fname,
              arity,
              k,
              has_rev
            );
          }
        } else if (al_equal(hn, "__xa_while")) {
          if (al_truthy(xa_exprs_use_var_p(args, active))) {
            return nullptr;
          } else {
            return xa_o2_rlin_loop(rem, fname, arity, k, has_rev);
          }
        } else if (al_truthy(xa_o2_rlin_safe_pred_p(hn, args, active, shad))) {
          return xa_o2_rlin_loop(rem, fname, arity, k, has_rev);
        } else if (al_truthy(xa_o2_rlin_rev_of_p(expr, active, shad))) {
          if (al_is_null(tail)) {
            return nullptr;
          } else {
            return xa_o2_rlin_loop(rem, fname, arity, k, true);
          }
        } else if (al_equal(hn, "values") && al_truthy(tail) && al_is_null(xa_sb_has_p("values", shad))) {
          const auto vr = xa_o2_rlin_values_split(args, active, shad, nullptr, nullptr);
          if (al_truthy(al_head(vr))) {
            if (al_truthy(xa_exprs_use_var_p(al_tail(vr), active))) {
              return nullptr;
            } else {
              return xa_o2_rlin_loop(
                xa_o2_lin_push_all_nontail(al_tail(vr), active, shad, rem),
                fname,
                arity,
                k,
                true
              );
            }
          } else {
            return xa_o2_rlin_loop(
              xa_o2_lin_push_all_nontail(args, active, shad, rem),
              fname,
              arity,
              k,
              has_rev
            );
          }
        } else if (al_equal(hn, fname) && al_is_null(xa_sb_has_p(hn, shad))) {
          if (al_is_null(tail) || (!(al_equal(xa_list_len(args), arity)))) {
            return nullptr;
          } else {
            const auto chk = xa_o2_rlin_self_checks(
              al_nth(k, args),
              xa_o2_rlin_other_args(args, int64_t{0}, k, nullptr),
              active,
              shad
            );
            if (al_eq(chk, al_sym("bad"))) {
              return nullptr;
            } else {
              return xa_o2_rlin_loop(
                xa_o2_lin_push_all_nontail(chk, active, shad, rem),
                fname,
                arity,
                k,
                has_rev
              );
            }
          }
        } else {
          return xa_o2_rlin_loop(
            xa_o2_lin_push_all_nontail(args, active, shad, rem),
            fname,
            arity,
            k,
            has_rev
          );
        }
      }
    }
  }
}

/// Verifies whether parameter `k` qualifies for FBIP in-place `reverse` across its function body.
[[nodiscard]] AlVal xa_o2_check_rlin_body(auto fname, auto arity, auto k, auto pname, auto params, auto body) {
  const auto shad0 = xa_sym_set_add_list(params, nullptr);
  return xa_o2_rlin_loop(
    xa_o2_lin_push_seq(body, true, pname, shad0, nullptr),
    fname,
    arity,
    k,
    nullptr
  );
}

/// Counts occurrences of a parameter name to reject duplicate parameter names in `rlin` candidates.
[[nodiscard]] AlVal xa_o2_rlin_count_sym(auto pn, auto params, auto cnt) {
  if (al_is_null(params)) {
    return cnt;
  } else if (al_equal(al_str(al_head(params)), pn)) {
    return xa_o2_rlin_count_sym(pn, al_tail(params), (cnt + int64_t{1}));
  } else {
    return xa_o2_rlin_count_sym(pn, al_tail(params), cnt);
  }
}

/// Computes initial per-parameter `rlin` candidate flags for unique, unmutated, uncaptured parameters.
[[nodiscard]] AlVal xa_o2_rlin_init_flags(auto fname, auto arity, auto params, auto idx, auto allparams, auto body, auto mset, auto cset, auto has1, auto acc) {
  if (al_is_null(params)) {
    if (al_truthy(has1)) {
      return al_cons(true, al_reverse(acc));
    } else {
      return nullptr;
    }
  } else {
    const auto pn = al_str(al_head(params));
    const auto ok = al_and(
      (!(al_equal(pn, "nil"))),
      [&]() -> AlVal {
        return al_and(
          (!(al_equal(pn, "t"))),
          [&]() -> AlVal {
            return al_and(
              al_is_null(xa_sb_has_p(pn, mset)),
              [&]() -> AlVal {
                return al_and(
                  al_is_null(xa_sb_has_p(pn, cset)),
                  [&]() -> AlVal {
                    return al_and(
                      al_equal(xa_o2_rlin_count_sym(pn, allparams, int64_t{0}), int64_t{1}),
                      [&]() -> AlVal {
                        return xa_o2_check_rlin_body(fname, arity, idx, pn, allparams, body);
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
    const auto flg = (al_truthy(ok) ? int64_t{1} : int64_t{0});
    const auto nh = al_if(al_truthy(ok), [&]() { return true; }, [&]() { return has1; });
    return xa_o2_rlin_init_flags(
      fname,
      arity,
      al_tail(params),
      (idx + int64_t{1}),
      allparams,
      body,
      mset,
      cset,
      nh,
      al_cons(flg, acc)
    );
  }
}

/// Pushes `let` initializer RHSs paired with `(shad lshad)` onto the `rlin` call-site scanner stack.
[[nodiscard]] AlVal xa_o2_rlin_push_rhss3(auto bnds, auto shad, auto lshad, auto stk) {
  if (al_is_null(bnds)) {
    return stk;
  } else {
    const auto b = al_head(bnds);
    if (al_is_pair(b) && al_is_pair(al_tail(b))) {
      return xa_o2_rlin_push_rhss3(
        al_tail(bnds),
        shad,
        lshad,
        al_cons(al_list(al_nth(int64_t{1}, b), shad, lshad), stk)
      );
    } else {
      return xa_o2_rlin_push_rhss3(al_tail(bnds), shad, lshad, stk);
    }
  }
}

/// Pushes all `cond` clause expressions paired with `(shad lshad)` onto the `rlin` call-site scanner stack.
[[nodiscard]] AlVal xa_o2_rlin_push_cond3(auto cls, auto shad, auto lshad, auto stk) {
  if (al_is_null(cls)) {
    return stk;
  } else {
    const auto cl = al_head(cls);
    if (al_is_pair(cl)) {
      return xa_o2_rlin_push_cond3(
        al_tail(cls),
        shad,
        lshad,
        xa_pure_push_items(cl, shad, lshad, stk)
      );
    } else {
      return xa_o2_rlin_push_cond3(al_tail(cls), shad, lshad, stk);
    }
  }
}

/// Pushes all `case` clause bodies paired with `(shad lshad)` onto the `rlin` call-site scanner stack.
[[nodiscard]] AlVal xa_o2_rlin_push_case3(auto cls, auto shad, auto lshad, auto stk) {
  if (al_is_null(cls)) {
    return stk;
  } else {
    const auto cl = al_head(cls);
    if (al_is_pair(cl)) {
      return xa_o2_rlin_push_case3(
        al_tail(cls),
        shad,
        lshad,
        xa_pure_push_items(al_tail(cl), shad, lshad, stk)
      );
    } else {
      return xa_o2_rlin_push_case3(al_tail(cls), shad, lshad, stk);
    }
  }
}

/// Queues `let*` RHSs while extending both `shad` and local-shadow `lshad` for `rlin` call-site scanning.
[[nodiscard]] AlVal xa_o2_rlin_scan_letstar(auto bnds, auto shad, auto lshad, auto stk) {
  if (al_is_null(bnds)) {
    return al_list(shad, lshad, stk);
  } else {
    const auto b = al_head(bnds);
    if (al_is_null(al_is_pair(b)) || al_is_null(al_is_pair(al_tail(b)))) {
      return xa_o2_rlin_scan_letstar(al_tail(bnds), shad, lshad, stk);
    } else {
      const auto s1 = al_cons(al_list(al_nth(int64_t{1}, b), shad, lshad), stk);
      const auto vn = al_str(xa_mac_bnd_var(b));
      return xa_o2_rlin_scan_letstar(
        al_tail(bnds),
        xa_avl_put(vn, true, shad),
        xa_avl_put(vn, true, lshad),
        s1
      );
    }
  }
}

/// Tests whether a self-call passes accumulator `pn` directly, via `(cons _ pn)` or through a join of those
/// (xa-o2-join-arg-walk).
[[nodiscard]] AlVal xa_o2_rlin_self_pass_p(auto arg, auto pn, auto shad) {
  return (!(al_is_null(xa_o2_join_arg_walk(
    al_list(al_cons(arg, shad)),
    al_sym("r"),
    pn,
    al_sym("none"),
    nullptr,
    nullptr
  ))));
}

/// Expressions of an `rlin` self-call that may not mention the accumulator `active` (the other arguments and the
/// accumulator argument's join checks), or `'bad` when the accumulator argument has another shape or one mentions it.
[[nodiscard]] AlVal xa_o2_rlin_self_checks(auto ak, auto others, auto active, auto shad) {
  const auto jr = xa_o2_join_arg_walk(
    al_list(al_cons(ak, shad)),
    al_sym("r"),
    active,
    al_sym("none"),
    nullptr,
    nullptr
  );
  if (al_is_null(jr)) {
    return al_sym("bad");
  } else {
    const auto chk = xa_append_fast(al_tail(jr), others);
    if (al_truthy(xa_exprs_use_var_p(chk, active))) {
      return al_sym("bad");
    } else {
      return chk;
    }
  }
}

/// Intersects self-call arguments against `rlin` flags, accepting fresh spines or unshadowed `pn`/`(cons _
/// pn)` pass-through.
[[nodiscard]] AlVal xa_o2_rlin_merge_self(auto args, auto params, auto flags, auto shad, auto lshad, auto mod, auto acc) {
  if (al_is_null(flags)) {
    return al_reverse(acc);
  } else {
    const auto flg = al_head(flags);
    const auto a0 = al_head(args);
    const auto pn = al_str(al_head(params));
    if (al_equal(flg, int64_t{0})) {
      return xa_o2_rlin_merge_self(
        al_tail(args),
        al_tail(params),
        al_tail(flags),
        shad,
        lshad,
        mod,
        al_cons(int64_t{0}, acc)
      );
    } else if (al_truthy(xa_o2_fresh_spine_p(a0, shad, mod)) ||
      (al_is_null(xa_sb_has_p(pn, lshad)) && al_truthy(xa_o2_rlin_self_pass_p(a0, pn, shad)))) {
      return xa_o2_rlin_merge_self(
        al_tail(args),
        al_tail(params),
        al_tail(flags),
        shad,
        lshad,
        mod,
        al_cons(int64_t{1}, acc)
      );
    } else {
      return xa_o2_rlin_merge_self(
        al_tail(args),
        al_tail(params),
        al_tail(flags),
        shad,
        lshad,
        mod,
        al_cons(int64_t{0}, acc)
      );
    }
  }
}

/// Records a direct call site against the `rlin` table, verifying fresh spines on external calls and
/// pass-through on self-calls.
[[nodiscard]] AlVal xa_o2_rlin_record_call(auto hname, auto args, auto curfn, auto shad, auto lshad, auto mod, auto tbl) {
  const auto hit = xa_sb_get(hname, tbl);
  if (al_is_null(hit)) {
    return tbl;
  } else {
    const auto ent = al_tail(hit);
    if (al_equal(al_nth(int64_t{1}, ent), int64_t{1})) {
      return tbl;
    } else {
      const auto frec = al_tail(xa_sb_get(hname, xa_cmod_xcmfuns(mod)));
      if (!(al_equal(xa_list_len(args), al_nth(int64_t{1}, frec)))) {
        return xa_fp_mark_escape(hname, tbl);
      } else if (al_equal(hname, curfn)) {
        const auto nflags = xa_o2_rlin_merge_self(
          args,
          al_nth(int64_t{2}, frec),
          al_nth(int64_t{2}, ent),
          shad,
          lshad,
          mod,
          nullptr
        );
        return xa_sb_put(hname, al_list(al_nth(int64_t{0}, ent), int64_t{0}, nflags), tbl);
      } else {
        const auto nflags = xa_o2_lin_merge_ext(args, al_nth(int64_t{2}, ent), shad, mod, nullptr);
        return xa_sb_put(hname, al_list(int64_t{1}, int64_t{0}, nflags), tbl);
      }
    }
  }
}

/// Explicit-stack call-site and escape scanner verifying all callers supply freshly owned spines to `rlin` callees.
[[nodiscard]] AlVal xa_o2_rlin_scan_loop(auto stk, auto curfn, auto mod, auto tbl) {
  if (al_is_null(stk)) {
    return tbl;
  } else {
    const auto top = al_head(stk);
    const auto rem = al_tail(stk);
    const auto expr = al_nth(int64_t{0}, top);
    const auto shad = al_nth(int64_t{1}, top);
    const auto lshad = al_nth(int64_t{2}, top);
    if (al_is_sym(expr)) {
      const auto nm = al_str(expr);
      if (al_is_null(xa_sb_has_p(nm, shad))) {
        return xa_o2_rlin_scan_loop(rem, curfn, mod, xa_fp_mark_escape(nm, tbl));
      } else {
        return xa_o2_rlin_scan_loop(rem, curfn, mod, tbl);
      }
    } else if (al_is_null(al_is_pair(expr))) {
      return xa_o2_rlin_scan_loop(rem, curfn, mod, tbl);
    } else {
      const auto hd = al_head(expr);
      const auto args = al_tail(expr);
      if (al_is_null(al_is_sym(hd))) {
        return xa_o2_rlin_scan_loop(xa_pure_push_items(expr, shad, lshad, rem), curfn, mod, tbl);
      } else {
        const auto hn = al_str(hd);
        if (al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit")) {
          return xa_o2_rlin_scan_loop(rem, curfn, mod, tbl);
        } else if (al_equal(hn, "case")) {
          return xa_o2_rlin_scan_loop(
            al_cons(al_list(al_head(args), shad, lshad), xa_o2_rlin_push_case3(al_tail(args), shad, lshad, rem)),
            curfn,
            mod,
            tbl
          );
        } else if (al_equal(hn, "let")) {
          const auto bnds = al_head(args);
          const auto s1 = xa_o2_rlin_push_rhss3(bnds, shad, lshad, rem);
          const auto bnames = xa_cap_let_names(bnds, nullptr);
          const auto nshad = xa_sym_set_add_list(bnames, shad);
          const auto nlshad = xa_sym_set_add_list(bnames, lshad);
          return xa_o2_rlin_scan_loop(
            xa_pure_push_items(al_tail(args), nshad, nlshad, s1),
            curfn,
            mod,
            tbl
          );
        } else if (al_equal(hn, "let*")) {
          const auto res = xa_o2_rlin_scan_letstar(al_head(args), shad, lshad, rem);
          return xa_o2_rlin_scan_loop(
            xa_pure_push_items(
              al_tail(args),
              al_nth(int64_t{0}, res),
              al_nth(int64_t{1}, res),
              al_nth(int64_t{2}, res)
            ),
            curfn,
            mod,
            tbl
          );
        } else if (al_equal(hn, "mv-let")) {
          const auto s1 = al_cons(al_list(al_nth(int64_t{1}, args), shad, lshad), rem);
          const auto nshad = xa_sym_set_add_list(al_head(args), shad);
          const auto nlshad = xa_sym_set_add_list(al_head(args), lshad);
          return xa_o2_rlin_scan_loop(
            xa_pure_push_items(al_tail(al_tail(args)), nshad, nlshad, s1),
            curfn,
            mod,
            tbl
          );
        } else if (al_equal(hn, "lambda")) {
          const auto nshad = xa_sym_set_add_list(al_head(args), shad);
          const auto nlshad = xa_sym_set_add_list(al_head(args), lshad);
          return xa_o2_rlin_scan_loop(
            xa_pure_push_items(al_tail(args), nshad, nlshad, rem),
            curfn,
            mod,
            tbl
          );
        } else if (al_equal(hn, "cond")) {
          return xa_o2_rlin_scan_loop(xa_o2_rlin_push_cond3(args, shad, lshad, rem), curfn, mod, tbl);
        } else if (al_equal(hn, "__xa_setq")) {
          return xa_o2_rlin_scan_loop(
            al_cons(al_list(al_nth(int64_t{1}, args), shad, lshad), rem),
            curfn,
            mod,
            tbl
          );
        } else {
          const auto tbl2 = al_if(al_is_null(xa_sb_has_p(hn, shad)), [&]() { return xa_o2_rlin_record_call(hn, args, curfn, shad, lshad, mod, tbl); }, [&]() { return tbl; });
          return xa_o2_rlin_scan_loop(xa_pure_push_items(args, shad, lshad, rem), curfn, mod, tbl2);
        }
      }
    }
  }
}

/// Scans every function body in the module to validate callers of FBIP `rlin` candidates.
[[nodiscard]] AlVal xa_o2_rlin_scan_defuns(auto names, auto mod, auto tbl) {
  if (al_is_null(names)) {
    return tbl;
  } else {
    const auto fn = al_head(names);
    const auto frec = al_tail(xa_sb_get(fn, xa_cmod_xcmfuns(mod)));
    const auto body = al_nth(int64_t{3}, frec);
    if (al_is_null(xa_o2_body_mentions_tbl_loop(body, tbl))) {
      return xa_o2_rlin_scan_defuns(al_tail(names), mod, tbl);
    } else {
      const auto shad0 = xa_sym_set_add_list(al_nth(int64_t{2}, frec), nullptr);
      const auto stk0 = xa_pure_push_items(body, shad0, nullptr, nullptr);
      const auto tbl2 = xa_o2_rlin_scan_loop(stk0, fn, mod, tbl);
      return xa_o2_rlin_scan_defuns(al_tail(names), mod, tbl2);
    }
  }
}

/// Explicit-stack scan checking whether an AST constructs any unboxed `__xa_raw_f64_struct` or `__xa_raw_i64_struct`.
[[nodiscard]] AlVal xa_o2_has_raw_struct_loop(auto stk) {
  if (al_is_null(stk)) {
    return nullptr;
  } else {
    const auto e = al_head(stk);
    const auto rem = al_tail(stk);
    if (al_is_sym(e)) {
      const auto nm = al_str(e);
      if (al_equal(nm, "__xa_raw_f64_struct") || al_equal(nm, "__xa_raw_i64_struct")) {
        return true;
      } else {
        return xa_o2_has_raw_struct_loop(rem);
      }
    } else if (al_is_pair(e)) {
      if (al_is_sym(al_head(e)) &&
        (al_equal(al_str(al_head(e)), "quote") || al_equal(al_str(al_head(e)), "__xa_vec_lit"))) {
        return xa_o2_has_raw_struct_loop(rem);
      } else {
        return xa_o2_has_raw_struct_loop(al_cons(al_head(e), al_cons(al_tail(e), rem)));
      }
    } else {
      return xa_o2_has_raw_struct_loop(rem);
    }
  }
}

/// True when integer block id `b` appears in list `xs`.
// local
[[nodiscard]] AlVal xa_air_r1_mem_i64_p(int64_t b, auto xs) {
  if (al_is_null(xs)) {
    return nullptr;
  } else if (al_head(xs) == b) {
    return true;
  } else {
    return xa_air_r1_mem_i64_p(b, al_tail(xs));
  }
}

/// Track up to 4 distinct using blocks per var (capped at `'many` beyond 4).
// local
[[nodiscard]] AlVal xa_air_r1_mark_use(auto v, int64_t b, auto um) {
  const auto cur = al_get(um, v);
  if (al_is_null(cur)) {
    return al_put(um, v, al_list(b));
  } else if (al_eq(cur, al_sym("many")) || al_truthy(xa_air_r1_mem_i64_p(b, cur))) {
    return um;
  } else if (xa_list_len(cur) < int64_t{4}) {
    return al_put(um, v, al_cons(b, cur));
  } else {
    return al_put(um, v, al_sym("many"));
  }
}

// local
[[nodiscard]] AlVal xa_air_r1_mark_bargs(auto as, int64_t b, auto um) {
  if (al_is_null(as)) {
    return um;
  } else {
    const auto a = al_head(as);
    return xa_air_r1_mark_bargs(
      al_tail(as),
      b,
      al_if(al_eq(xa_air_v_op_tag(a), al_sym("var")), [&]() { return xa_air_r1_mark_use(xa_air_v_op_arg1(a), b, um); }, [&]() { return um; })
    );
  }
}

// local
[[nodiscard]] AlVal xa_air_r1_mark_ops(auto as, int64_t b, auto um) {
  if (al_is_null(as)) {
    return um;
  } else {
    const auto a = al_head(as);
    const auto tg = xa_air_v_op_tag(a);
    if (al_eq(tg, al_sym("var"))) {
      return xa_air_r1_mark_ops(al_tail(as), b, xa_air_r1_mark_use(xa_air_v_op_arg1(a), b, um));
    } else if (al_eq(tg, al_sym("blk-ref"))) {
      return xa_air_r1_mark_ops(al_tail(as), b, xa_air_r1_mark_bargs(xa_air_v_op_arg2(a), b, um));
    } else if (al_eq(tg, al_sym("sw-arm"))) {
      const auto br = xa_air_v_op_arg2(a);
      return xa_air_r1_mark_ops(
        al_tail(as),
        b,
        al_if(al_eq(xa_air_v_op_tag(br), al_sym("blk-ref")), [&]() { return xa_air_r1_mark_bargs(xa_air_v_op_arg2(br), b, um); }, [&]() { return um; })
      );
    } else {
      return xa_air_r1_mark_ops(al_tail(as), b, um);
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_r1_uses_insts(std::vector<AlVal> insts, int64_t i, int64_t n, int64_t b, auto um) {
  if (i >= n) {
    return um;
  } else {
    return xa_air_r1_uses_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      b,
      xa_air_r1_mark_ops(xa_air_inst_args(al_vec_ref(insts, i)), b, um)
    );
  }
}

[[nodiscard]] AlVal xa_air_r1_uses_blks(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto um) {
  if (b >= nb) {
    return um;
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto insts = xa_air_blk_insts(blk);
    const auto tm = xa_air_blk_term(blk);
    const auto um1 = xa_air_r1_uses_insts(insts, int64_t{0}, al_len(insts), b, um);
    const auto um2 = al_if(al_is_null(tm), [&]() { return um1; }, [&]() { return xa_air_r1_mark_ops(xa_air_term_args(tm), b, um1); });
    return xa_air_r1_uses_blks(blocks, al_fx_add(b, int64_t{1}), nb, um2);
  }
}

/// Never sink `l.sext`/`l.zext` away from their producing `l.load`/`l.loadx` (preserves fused `movslq`/`movzbl`).
[[nodiscard]] AlVal xa_air_r1_pure_sink_op_p(auto op) {
  return (al_equal(op, "l.add") ||
    al_equal(op, "l.sub") ||
    al_equal(op, "l.and") ||
    al_equal(op, "l.or") ||
    al_equal(op, "l.xor") ||
    al_equal(op, "l.shl") ||
    al_equal(op, "l.sar") ||
    al_equal(op, "l.shr") ||
    al_equal(op, "l.trunc") ||
    al_equal(op, "l.fix.word") ||
    al_equal(op, "h.const"));
}

/// True when no var operand of `as` has GC-managed `val` type (safe to sink across any block without extending GC roots).
[[nodiscard]] AlVal xa_air_r1_no_val_args_p(auto as, auto vt) {
  if (al_is_null(as)) {
    return true;
  } else if (al_eq(xa_air_v_op_tag(al_head(as)), al_sym("var")) &&
    al_equal(al_str(xa_air_v_val_type(xa_air_v_op_arg1(al_head(as)), vt)), "val")) {
    return nullptr;
  } else {
    return xa_air_r1_no_val_args_p(al_tail(as), vt);
  }
}

/// True when instruction `ins` is a pinned op (such as `h.refine`) that must stay in the leading prefix of its block.
[[nodiscard]] AlVal xa_air_r1_pinned_inst_p(auto ins) {
  const auto op = xa_air_inst_op(ins);
  const auto opstr = al_if(al_is_str(op), [&]() { return op; }, [&]() { return al_str(op); });
  if (al_equal(opstr, "h.refine")) {
    return true;
  } else {
    const auto info = xa_air_op_info(opstr);
    return ((!al_is_null(info)) && (!((al_nth(int64_t{5}, info) & int64_t{4}) == int64_t{0})));
  }
}

/// Strictly tail-recursive check whether variable name `dn` appears in fact S-expression worklist `wl`.
// local
[[nodiscard]] AlVal xa_air_r1_sexp_has_var_wl(auto wl, auto dn) {
  if (al_is_null(wl)) {
    return nullptr;
  } else if (al_is_pair(al_head(wl))) {
    return xa_air_r1_sexp_has_var_wl(
      al_cons(al_head(al_head(wl)), al_cons(al_tail(al_head(wl)), al_tail(wl))),
      dn
    );
  } else if ((al_is_str(al_head(wl)) || al_is_sym(al_head(wl))) && al_equal(al_str(al_head(wl)), dn)) {
    return true;
  } else {
    return xa_air_r1_sexp_has_var_wl(al_tail(wl), dn);
  }
}

/// True when any leading pinned instruction in `v` references `dn` in its operands or facts.
[[nodiscard]] AlVal xa_air_r1_pinned_uses_var_p(std::vector<AlVal> v, int64_t i, int64_t n, auto dn) {
  if ((i >= n) || (!(al_truthy(xa_air_r1_pinned_inst_p(al_vec_ref(v, i)))))) {
    return nullptr;
  } else {
    const auto ins = al_vec_ref(v, i);
    const auto hit = al_or(
      xa_air_sbb_ops_uses_any_p(xa_air_inst_args(ins), al_put(AlMap{}, dn, true)),
      [&]() -> AlVal {
        return xa_air_r1_sexp_has_var_wl(xa_air_inst_facts(ins), dn);
      }
    );
    if (al_truthy(hit)) {
      return true;
    } else {
      return xa_air_r1_pinned_uses_var_p(v, al_fx_add(i, int64_t{1}), n, dn);
    }
  }
}

/// True when block `tid`'s leading pinned-op prefix references variable `dn`.
[[nodiscard]] AlVal xa_air_r1_blk_pinned_uses_p(std::vector<AlVal> blocks, int64_t tid, auto dn) {
  const auto insts = xa_air_blk_insts(al_vec_ref(blocks, tid));
  return xa_air_r1_pinned_uses_var_p(insts, int64_t{0}, al_len(insts), dn);
}

/// Push leading pinned instructions `v[i..p)` in reverse onto `acc`, returning `(cons p acc)`.
// local
[[nodiscard]] AlVal xa_air_r1_push_pinned(std::vector<AlVal> v, int64_t i, int64_t n, auto acc) {
  if ((i >= n) || (!(al_truthy(xa_air_r1_pinned_inst_p(al_vec_ref(v, i)))))) {
    return al_cons(i, acc);
  } else {
    return xa_air_r1_push_pinned(v, al_fx_add(i, int64_t{1}), n, al_cons(al_vec_ref(v, i), acc));
  }
}

/// True when any instruction in `v[i..n)` references `dn` inside its relational `facts` S-expression.
// local
[[nodiscard]] AlVal xa_air_r1_insts_facts_uses_p(std::vector<AlVal> v, int64_t i, int64_t n, auto dn) {
  if (i >= n) {
    return nullptr;
  } else if (al_truthy(xa_air_r1_sexp_has_var_wl(xa_air_inst_facts(al_vec_ref(v, i)), dn))) {
    return true;
  } else {
    return xa_air_r1_insts_facts_uses_p(v, al_fx_add(i, int64_t{1}), n, dn);
  }
}

/// True when every target block in `ts` is a distinct cold block clean of prior sinks/substs, pinned uses, and fact refs.
// local
[[nodiscard]] AlVal xa_air_r1_cold_tgts_ok_p(auto ts, int64_t b, std::vector<AlVal> blocks, auto cold_m, auto sunk_from, auto sink_m, auto csub_m, auto dn) {
  if (al_is_null(ts)) {
    return true;
  } else {
    const auto t0 = al_head(ts);
    const auto ti = xa_air_blk_insts(al_vec_ref(blocks, t0));
    if ((!(t0 == b)) &&
      al_has(cold_m, t0) &&
      (!(al_has(sunk_from, t0))) &&
      (!(al_has(sink_m, t0))) &&
      (!(al_has(csub_m, t0))) &&
      (!(al_truthy(xa_air_r1_blk_pinned_uses_p(blocks, t0, dn)))) &&
      (!(al_truthy(xa_air_r1_insts_facts_uses_p(ti, int64_t{0}, al_len(ti), dn))))) {
      return xa_air_r1_cold_tgts_ok_p(al_tail(ts), b, blocks, cold_m, sunk_from, sink_m, csub_m, dn);
    } else {
      return nullptr;
    }
  }
}

/// Clone `ins` into each extra cold target block `ts` with a fresh dst name and record local `dn -> dn_k` substs.
// local
[[nodiscard]] AlVal xa_air_r1_clone_extra(auto ts, auto ins, auto dn, auto d0, auto op, auto vt, auto taken, auto sink_m, auto csub_m) {
  if (al_is_null(ts)) {
    return al_list(taken, sink_m, csub_m);
  } else {
    const auto tk = al_head(ts);
    const auto dnk = xa_air_opt_loop_fresh_blk(al_cat("_r1c_", dn, "_"), "", tk, vt, taken);
    const auto insk = xa_air_mk_inst(
      al_list(al_list(dnk, xa_air_v_param_type(d0))),
      op,
      xa_air_inst_args(ins),
      xa_air_inst_facts(ins),
      xa_air_inst_src(ins),
      xa_air_inst_attrs(ins)
    );
    const auto sm1 = al_put(sink_m, tk, al_cons(insk, al_get(sink_m, tk)));
    const auto cs1 = al_put(csub_m, tk, al_put(al_if(al_has(csub_m, tk), [&]() { return al_get(csub_m, tk); }, [&]() { return AlMap{}; }), dn, al_list(al_sym("var"), dnk)));
    return xa_air_r1_clone_extra(
      al_tail(ts),
      ins,
      dn,
      d0,
      op,
      vt,
      al_put(taken, dnk, true),
      sm1,
      cs1
    );
  }
}

// local
[[nodiscard]] AlVal xa_air_r1_sink_scan_blk(std::vector<AlVal> blocks, std::vector<AlVal> insts, int64_t i, int64_t b, auto cold_m, auto um, auto vt, auto taken, auto sink_m, auto csub_m, auto sunk_from, auto kept, auto chg) {
  if (i < int64_t{0}) {
    return al_list(xa_air_list_to_vec(kept), taken, sink_m, csub_m, chg);
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto ds = xa_air_inst_dsts(ins);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto dn = al_if((al_is_pair(ds) && al_is_null(al_tail(ds))), [&]() { return xa_air_v_dst_name(al_head(ds)); }, [&]() { return nullptr; });
    const auto tgts = al_if(al_is_null(dn), [&]() { return nullptr; }, [&]() { return al_get(um, dn); });
    const auto can = al_and(
      al_is_pair(tgts),
      [&]() -> AlVal {
        return al_and(
          (!(al_eq(tgts, al_sym("many")))),
          [&]() -> AlVal {
            return al_and(
              (!(al_has(csub_m, b))),
              [&]() -> AlVal {
                return al_and(
                  xa_air_r1_pure_sink_op_p(op),
                  [&]() -> AlVal {
                    return xa_air_r1_no_val_args_p(xa_air_inst_args(ins), vt);
                  }
                );
              }
            );
          }
        );
      }
    );
    if (al_truthy(can) &&
      al_is_null(al_tail(tgts)) &&
      (!(al_head(tgts) == b)) &&
      al_has(cold_m, al_head(tgts)) &&
      (!(al_has(csub_m, al_head(tgts)))) &&
      (!(al_truthy(xa_air_r1_blk_pinned_uses_p(blocks, al_head(tgts), dn))))) {
      const auto t0 = al_head(tgts);
      return xa_air_r1_sink_scan_blk(
        blocks,
        insts,
        al_fx_sub(i, int64_t{1}),
        b,
        cold_m,
        um,
        vt,
        taken,
        al_put(sink_m, t0, al_cons(ins, al_get(sink_m, t0))),
        csub_m,
        sunk_from,
        kept,
        true
      );
    } else if (al_truthy(can) &&
      al_is_pair(al_tail(tgts)) &&
      (al_is_null(al_tail(al_tail(tgts))) || al_equal(op, "l.fix.word")) &&
      al_truthy(xa_air_r1_cold_tgts_ok_p(tgts, b, blocks, cold_m, sunk_from, sink_m, csub_m, dn))) {
      const auto t0 = al_head(tgts);
      const auto sm1 = al_put(sink_m, t0, al_cons(ins, al_get(sink_m, t0)));
      const auto cr = xa_air_r1_clone_extra(al_tail(tgts), ins, dn, al_head(ds), op, vt, taken, sm1, csub_m);
      return xa_air_r1_sink_scan_blk(
        blocks,
        insts,
        al_fx_sub(i, int64_t{1}),
        b,
        cold_m,
        um,
        vt,
        al_nth(int64_t{0}, cr),
        al_nth(int64_t{1}, cr),
        al_nth(int64_t{2}, cr),
        sunk_from,
        kept,
        true
      );
    } else {
      return xa_air_r1_sink_scan_blk(
        blocks,
        insts,
        al_fx_sub(i, int64_t{1}),
        b,
        cold_m,
        um,
        vt,
        taken,
        sink_m,
        csub_m,
        sunk_from,
        al_cons(ins, kept),
        chg
      );
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_r1_cold_set(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto m) {
  if (b >= nb) {
    return m;
  } else {
    const auto is_c = xa_air_opt_licm_tag_p(xa_air_blk_attrs(al_vec_ref(blocks, b)), "cold");
    return xa_air_r1_cold_set(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      al_if(al_truthy(is_c), [&]() { return al_put(m, b, true); }, [&]() { return m; })
    );
  }
}

// local
[[nodiscard]] AlVal xa_air_r1_sink_blks(std::vector<AlVal> blocks, auto rrpo, auto cold_m, auto um, auto vt, auto taken, auto sink_m, auto csub_m, auto sunk_from, auto edits, auto chg) {
  if (al_is_null(rrpo)) {
    return al_list(edits, sink_m, csub_m, chg);
  } else if (al_has(cold_m, al_head(rrpo))) {
    return xa_air_r1_sink_blks(
      blocks,
      al_tail(rrpo),
      cold_m,
      um,
      vt,
      taken,
      sink_m,
      csub_m,
      sunk_from,
      edits,
      chg
    );
  } else {
    const auto b = al_head(rrpo);
    const auto blk = al_vec_ref(blocks, b);
    const auto insts = xa_air_blk_insts(blk);
    const auto r = xa_air_r1_sink_scan_blk(
      blocks,
      insts,
      al_fx_sub(al_len(insts), int64_t{1}),
      b,
      cold_m,
      um,
      vt,
      taken,
      sink_m,
      csub_m,
      sunk_from,
      nullptr,
      nullptr
    );
    const auto bchg = al_nth(int64_t{4}, r);
    const auto ed1 = [&]() -> AlVal {
      if (al_truthy(bchg)) {
        return al_put(edits, b, xa_air_mk_blk(
          b,
          xa_air_blk_name(blk),
          xa_air_blk_params(blk),
          al_nth(int64_t{0}, r),
          xa_air_blk_term(blk),
          xa_air_blk_attrs(blk)
        ));
      } else {
        return edits;
      }
    }();
    return xa_air_r1_sink_blks(
      blocks,
      al_tail(rrpo),
      cold_m,
      um,
      vt,
      al_nth(int64_t{1}, r),
      al_nth(int64_t{2}, r),
      al_nth(int64_t{3}, r),
      al_if(al_truthy(bchg), [&]() { return al_put(sunk_from, b, true); }, [&]() { return sunk_from; }),
      ed1,
      al_or(chg, [&]() -> AlVal { return bchg; })
    );
  }
}

/// Tail-recursively split leading pinned instructions of list `ys` and insert forward-ordered `xs` after them.
// local
[[nodiscard]] AlVal xa_air_r1_prepend_list_loop(auto xs, auto ys, auto acc) {
  if (al_is_pair(ys) && al_truthy(xa_air_r1_pinned_inst_p(al_head(ys)))) {
    return xa_air_r1_prepend_list_loop(xs, al_tail(ys), al_cons(al_head(ys), acc));
  } else {
    return xa_rev_prepend(xa_rev_prepend(xs, acc), ys);
  }
}

/// Insert forward-ordered instructions `xs` immediately after the leading pinned-op prefix of list `ys`.
[[nodiscard]] AlVal xa_air_r1_prepend_list(auto xs, auto ys) {
  if (al_is_null(xs)) {
    return ys;
  } else {
    return xa_air_r1_prepend_list_loop(xs, ys, nullptr);
  }
}

/// Insert forward-ordered instructions `xs` immediately after the leading pinned-op prefix of `v`.
[[nodiscard]] AlVal xa_air_r1_prepend_vec(auto xs, std::vector<AlVal> v, int64_t i, int64_t n, [[maybe_unused]] auto acc) {
  const auto pr = xa_air_r1_push_pinned(v, i, n, nullptr);
  const auto p = al_head(pr);
  const auto a1 = xa_rev_prepend(xs, al_tail(pr));
  return xa_air_opt_ll_vec_slice(v, p, n, a1);
}

// local
[[nodiscard]] AlVal xa_air_r1_subst_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto sm, auto acc) {
  if (i >= n) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto nas = xa_air_opt_subst_ops(xa_air_inst_args(ins), sm, nullptr);
    return xa_air_r1_subst_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      sm,
      al_cons(xa_air_mk_inst(
        xa_air_inst_dsts(ins),
        xa_air_inst_op(ins),
        nas,
        xa_air_inst_facts(ins),
        xa_air_inst_src(ins),
        xa_air_inst_attrs(ins)
      ), acc)
    );
  }
}

[[nodiscard]] AlVal xa_air_r1_sink_apply(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto edits, auto sink_m, auto csub_m, auto acc) {
  if (b >= nb) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    const auto b0 = al_if(al_has(edits, b), [&]() { return al_get(edits, b); }, [&]() { return al_vec_ref(blocks, b); });
    const auto snk = al_get(sink_m, b);
    const auto csm = al_get(csub_m, b);
    const auto i0 = xa_air_blk_insts(b0);
    const auto i1 = al_if(al_is_null(csm), [&]() { return i0; }, [&]() { return xa_air_r1_subst_insts(i0, int64_t{0}, al_len(i0), csm, nullptr); });
    const auto t0 = xa_air_blk_term(b0);
    const auto t1 = [&]() -> AlVal {
      if (al_is_null(csm) || al_is_null(t0)) {
        return t0;
      } else {
        return xa_air_mk_term(
          xa_air_term_op(t0),
          xa_air_opt_subst_ops(xa_air_term_args(t0), csm, nullptr),
          xa_air_term_src(t0),
          xa_air_term_attrs(t0)
        );
      }
    }();
    const auto i2 = al_if(al_is_null(snk), [&]() { return i1; }, [&]() { return xa_air_r1_prepend_vec(snk, i1, int64_t{0}, al_len(i1), al_reverse(snk)); });
    const auto b1 = [&]() -> AlVal {
      if (al_is_null(snk) && al_is_null(csm)) {
        return b0;
      } else {
        return xa_air_mk_blk(
          b,
          xa_air_blk_name(b0),
          xa_air_blk_params(b0),
          i2,
          t1,
          xa_air_blk_attrs(b0)
        );
      }
    }();
    return xa_air_r1_sink_apply(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      edits,
      sink_m,
      csub_m,
      al_cons(b1, acc)
    );
  }
}

/// Public entry R1-B: Sink pure non-val-operand instructions used solely in 1-2 (up to 4 for l.fix.word) cold blocks.
// local
[[nodiscard]] AlVal xa_air_opt_r1_sink_once(auto fn) {
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = al_len(blocks);
  const auto vt = xa_air_fn_valtbl(fn);
  const auto cold_m = xa_air_r1_cold_set(blocks, int64_t{0}, nb, AlMap{});
  if (al_len(cold_m) == int64_t{0}) {
    return fn;
  } else {
    const auto pri = xa_air_opt_blks_pri(blocks, xa_air_fn_blkidx(fn));
    const auto rpo = al_nth(int64_t{1}, pri);
    if (!(xa_list_len(rpo) == nb)) {
      return fn;
    } else {
      const auto um = xa_air_r1_uses_blks(blocks, int64_t{0}, nb, AlMap{});
      const auto r = xa_air_r1_sink_blks(
        blocks,
        al_reverse(rpo),
        cold_m,
        um,
        vt,
        AlMap{},
        AlMap{},
        AlMap{},
        AlMap{},
        AlMap{},
        nullptr
      );
      if (!(al_truthy(al_nth(int64_t{3}, r)))) {
        return fn;
      } else {
        return xa_air_opt_rebuild_fn(
          fn,
          xa_air_r1_sink_apply(
            blocks,
            int64_t{0},
            nb,
            al_nth(int64_t{0}, r),
            al_nth(int64_t{1}, r),
            al_nth(int64_t{2}, r),
            nullptr
          )
        );
      }
    }
  }
}

[[nodiscard]] AlVal xa_air_opt_r1_sink_cold_fn(auto fn) {
  if (!al_truthy(xa_air_opt_loop_enabled_p(fn))) {
    return fn;
  } else {
    const auto f1 = xa_air_opt_r1_sink_once(fn);
    if (al_eq(f1, fn)) {
      return fn;
    } else {
      const auto f2 = xa_air_opt_r1_sink_once(f1);
      if (al_eq(f2, f1)) {
        return f1;
      } else {
        return xa_air_opt_r1_sink_once(f2);
      }
    }
  }
}

/// Match single-pred `B2` with 0 params and 1 inst `(c2 = l.ult (i K2) ln; br c2 B3 Trap)` where `K2 >= k1`.
// local
[[nodiscard]] AlVal xa_air_r1_match_c2(auto blk, int64_t k1, auto ln, auto trap) {
  const auto ps = xa_air_blk_params(blk);
  const auto insts = xa_air_blk_insts(blk);
  const auto tm = xa_air_blk_term(blk);
  if (al_is_pair(ps) ||
    (!(al_len(insts) == int64_t{1})) ||
    al_is_null(tm) ||
    (!(al_equal(al_str(xa_air_term_op(tm)), "br")))) {
    return nullptr;
  } else {
    const auto i0 = al_at_c<0>(insts);
    const auto d0 = xa_air_inst_dsts(i0);
    const auto a0 = xa_air_inst_args(i0);
    const auto tas = xa_air_term_args(tm);
    if (al_equal(al_str(xa_air_inst_op(i0)), "l.ult") &&
      al_is_pair(d0) &&
      al_is_null(al_tail(d0)) &&
      (xa_list_len(a0) == int64_t{2}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a0)), al_sym("imm-i")) &&
      al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(int64_t{0}, a0)))) &&
      (xa_air_v_op_arg1(al_nth(int64_t{0}, a0)) >= k1) &&
      (xa_air_v_op_arg1(al_nth(int64_t{0}, a0)) <= int64_t{1073741823}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a0)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a0)), ln) &&
      (xa_list_len(tas) == int64_t{3}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, tas)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, tas)), xa_air_v_dst_name(al_head(d0))) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, tas)), al_sym("blk-ref")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, tas)), al_sym("blk-ref")) &&
      al_is_null(xa_air_v_op_arg2(al_nth(int64_t{2}, tas))) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, tas)), trap)) {
      return al_list(
        xa_air_v_op_arg1(al_nth(int64_t{0}, a0)),
        xa_air_v_dst_name(al_head(d0)),
        al_nth(int64_t{1}, tas)
      );
    } else {
      return nullptr;
    }
  }
}

/// Match single-pred `B2` with 0 params and 2 insts `(v2 = l.add base (i K2); c2 = l.ult v2 ln; br c2 B3 F2)`
/// where `base` is either `x` (so `d = K2`) or `x`'s base `bx` (`x = l.add bx K1`, so `d = K2 - K1`), `1 <= d <= 16`.
// local
[[nodiscard]] AlVal xa_air_r1_match_bw2(auto blk, auto x, auto ln, auto bx, int64_t k1) {
  const auto ps = xa_air_blk_params(blk);
  const auto insts = xa_air_blk_insts(blk);
  const auto tm = xa_air_blk_term(blk);
  if (al_is_pair(ps) ||
    (!(al_len(insts) == int64_t{2})) ||
    al_is_null(tm) ||
    (!(al_equal(al_str(xa_air_term_op(tm)), "br")))) {
    return nullptr;
  } else {
    const auto i0 = al_at_c<0>(insts);
    const auto i1 = al_at_c<1>(insts);
    const auto d0 = xa_air_inst_dsts(i0);
    const auto d1 = xa_air_inst_dsts(i1);
    const auto a0 = xa_air_inst_args(i0);
    const auto a1 = xa_air_inst_args(i1);
    const auto tas = xa_air_term_args(tm);
    const auto is_add = al_and(
      al_equal(al_str(xa_air_inst_op(i0)), "l.add"),
      [&]() -> AlVal {
        return al_and(
          al_is_pair(d0),
          [&]() -> AlVal {
            return al_and(
              al_is_null(al_tail(d0)),
              [&]() -> AlVal {
                return al_and(
                  (xa_list_len(a0) == int64_t{2}),
                  [&]() -> AlVal {
                    return al_and(
                      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a0)), al_sym("var")),
                      [&]() -> AlVal {
                        return al_and(
                          al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a0)), al_sym("imm-i")),
                          [&]() -> AlVal {
                            return xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(int64_t{1}, a0)));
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
    const auto b0 = al_if(al_truthy(is_add), [&]() { return xa_air_v_op_arg1(al_nth(int64_t{0}, a0)); }, [&]() { return nullptr; });
    const auto k2 = al_if(al_truthy(is_add), [&]() { return xa_air_v_op_arg1(al_nth(int64_t{1}, a0)); }, [&]() { return int64_t{-1}; });
    const auto dk = [&]() -> AlVal {
      if (al_truthy(is_add) && al_equal(b0, x)) {
        return k2;
      } else if (al_truthy(is_add) && (!al_is_null(bx)) && al_equal(b0, bx)) {
        return al_fx_sub(k2, k1);
      } else {
        return int64_t{-1};
      }
    }();
    if ((dk >= int64_t{1}) &&
      (dk <= int64_t{16}) &&
      al_equal(al_str(xa_air_inst_op(i1)), "l.ult") &&
      al_is_pair(d1) &&
      al_is_null(al_tail(d1)) &&
      (xa_list_len(a1) == int64_t{2}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a1)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a1)), xa_air_v_dst_name(al_head(d0))) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a1)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a1)), ln) &&
      (xa_list_len(tas) == int64_t{3}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, tas)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, tas)), xa_air_v_dst_name(al_head(d1))) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, tas)), al_sym("blk-ref")) &&
      al_is_null(xa_air_v_op_arg2(al_nth(int64_t{1}, tas))) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, tas)), al_sym("blk-ref"))) {
      return al_list(
        dk,
        xa_air_v_dst_name(al_head(d0)),
        xa_air_v_dst_name(al_head(d1)),
        xa_air_v_op_arg1(al_nth(int64_t{1}, tas)),
        al_nth(int64_t{2}, tas),
        i0
      );
    } else {
      return nullptr;
    }
  }
}

/// Unwrap `x = (l.add bx (i K1))` (`1 <= K1 <= 16`) in `def-m`, returning `(cons bx K1)` or `(cons nil 0)`.
// local
[[nodiscard]] AlVal xa_air_r1_addk_of(auto x, auto def_m) {
  const auto ins = al_get(def_m, x);
  if (al_is_null(ins) || (!(al_equal(al_str(xa_air_inst_op(ins)), "l.add")))) {
    return al_cons(nullptr, int64_t{0});
  } else {
    const auto as = xa_air_inst_args(ins);
    if ((xa_list_len(as) == int64_t{2}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("imm-i")) &&
      al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(int64_t{1}, as)))) &&
      (xa_air_v_op_arg1(al_nth(int64_t{1}, as)) >= int64_t{1}) &&
      (xa_air_v_op_arg1(al_nth(int64_t{1}, as)) <= int64_t{16})) {
      return al_cons(xa_air_v_op_arg1(al_nth(int64_t{0}, as)), xa_air_v_op_arg1(al_nth(int64_t{1}, as)));
    } else {
      return al_cons(nullptr, int64_t{0});
    }
  }
}

/// Scan blocks for C1 (const-const same-trap `l.ult`) and C2 (different-fallback `x <u ln` + `x+d <u ln`).
/// Tracks bypassed inner blocks in `skip-m` so a bypassed `B2` can never be chained as a new outer block.
// local
[[nodiscard]] AlVal xa_air_r1_bce_scan(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto blkidx, auto idom, auto pred_cnt, auto len_m, auto def_m, auto vt, auto taken, auto lim_m, auto ins_m, auto pre_m, auto skip_m, auto edits, auto extra, auto chg) {
  if (b >= nb) {
    return al_list(edits, ins_m, pre_m, extra, chg);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto insts = xa_air_blk_insts(blk);
    const auto n = al_len(insts);
    const auto tm = xa_air_blk_term(blk);
    if ((n < int64_t{1}) ||
      al_is_null(tm) ||
      (!(al_equal(al_str(xa_air_term_op(tm)), "br"))) ||
      al_has(edits, b) ||
      al_has(skip_m, b)) {
      return xa_air_r1_bce_scan(
        blocks,
        al_fx_add(b, int64_t{1}),
        nb,
        blkidx,
        idom,
        pred_cnt,
        len_m,
        def_m,
        vt,
        taken,
        lim_m,
        ins_m,
        pre_m,
        skip_m,
        edits,
        extra,
        chg
      );
    } else {
      const auto last = al_vec_ref(insts, al_fx_sub(n, int64_t{1}));
      const auto ld = xa_air_inst_dsts(last);
      const auto la = xa_air_inst_args(last);
      const auto tas = xa_air_term_args(tm);
      const auto ok_ult = (al_equal(al_str(xa_air_inst_op(last)), "l.ult") &&
        al_is_pair(ld) &&
        al_is_null(al_tail(ld)) &&
        (xa_list_len(la) == int64_t{2}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, la)), al_sym("var")) &&
        (xa_list_len(tas) == int64_t{3}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, tas)), al_sym("var")) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, tas)), xa_air_v_dst_name(al_head(ld))) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, tas)), al_sym("blk-ref")) &&
        al_is_null(xa_air_v_op_arg2(al_nth(int64_t{1}, tas))) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, tas)), al_sym("blk-ref")));
      const auto b2id = al_if(al_truthy(ok_ult), [&]() { return al_get(blkidx, xa_air_v_op_arg1(al_nth(int64_t{1}, tas))); }, [&]() { return nullptr; });
      const auto b2_ok = ((!al_is_null(b2id)) &&
        (!(b2id == b)) &&
        al_equal(al_get(pred_cnt, b2id), int64_t{1}) &&
        (!(al_has(edits, b2id))) &&
        (!(al_has(skip_m, b2id))) &&
        (!(al_has(pre_m, b2id))));
      const auto ln = al_if(al_truthy(ok_ult), [&]() { return xa_air_v_op_arg1(al_nth(int64_t{1}, la)); }, [&]() { return nullptr; });
      const auto c1nm = al_if(al_truthy(ok_ult), [&]() { return xa_air_v_dst_name(al_head(ld)); }, [&]() { return nullptr; });
      if (al_truthy(b2_ok) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, la)), al_sym("imm-i")) &&
        al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(int64_t{0}, la)))) &&
        (xa_air_v_op_arg1(al_nth(int64_t{0}, la)) >= int64_t{0}) &&
        al_is_null(xa_air_v_op_arg2(al_nth(int64_t{2}, tas))) &&
        al_truthy([&]() -> AlVal {
          const auto mc = xa_air_r1_match_c2(
            al_vec_ref(blocks, b2id),
            xa_air_v_op_arg1(al_nth(int64_t{0}, la)),
            ln,
            xa_air_v_op_arg1(al_nth(int64_t{2}, tas))
          );
          return al_and(
            (!al_is_null(mc)),
            [&]() -> AlVal {
              return al_and(
                (!(al_truthy(xa_air_opt_shl3_any_watched_flat_p(
                  xa_air_v_op_arg2(al_nth(int64_t{2}, mc)),
                  al_put(al_put(AlMap{}, c1nm, true), al_nth(int64_t{1}, mc), true)
                )))),
                [&]() -> AlVal {
                  return xa_air_sbb_no_escape_p(
                    blocks,
                    int64_t{0},
                    nb,
                    al_put(al_put(AlMap{}, b, true), b2id, true),
                    al_put(al_put(AlMap{}, c1nm, true), al_nth(int64_t{1}, mc), true)
                  );
                }
              );
            }
          );
        }())) {
        const auto mc = xa_air_r1_match_c2(
          al_vec_ref(blocks, b2id),
          xa_air_v_op_arg1(al_nth(int64_t{0}, la)),
          ln,
          xa_air_v_op_arg1(al_nth(int64_t{2}, tas))
        );
        const auto nlast = xa_air_mk_inst(
          ld,
          "l.ult",
          al_list(al_list(al_sym("imm-i"), al_nth(int64_t{0}, mc)), al_nth(int64_t{1}, la)),
          xa_air_inst_facts(last),
          xa_air_inst_src(last),
          xa_air_inst_attrs(last)
        );
        const auto ninsts = xa_air_list_to_vec(al_reverse(al_cons(nlast, xa_air_opt_gvn_prefix(insts, int64_t{0}, al_fx_sub(n, int64_t{1}), nullptr))));
        const auto ntm = xa_air_mk_term(
          "br",
          al_list(al_nth(int64_t{0}, tas), al_nth(int64_t{2}, mc), al_nth(int64_t{2}, tas)),
          xa_air_term_src(tm),
          xa_air_term_attrs(tm)
        );
        const auto nblk = xa_air_mk_blk(
          b,
          xa_air_blk_name(blk),
          xa_air_blk_params(blk),
          ninsts,
          ntm,
          xa_air_blk_attrs(blk)
        );
        return xa_air_r1_bce_scan(
          blocks,
          al_fx_add(b, int64_t{1}),
          nb,
          blkidx,
          idom,
          pred_cnt,
          len_m,
          def_m,
          vt,
          taken,
          lim_m,
          ins_m,
          pre_m,
          al_put(skip_m, b2id, true),
          al_put(edits, b, nblk),
          extra,
          true
        );
      } else if (al_truthy(b2_ok) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, la)), al_sym("var")) &&
        al_has(len_m, ln) &&
        (!(al_truthy(xa_air_opt_shl3_any_watched_flat_p(
          xa_air_v_op_arg2(al_nth(int64_t{2}, tas)),
          al_put(AlMap{}, c1nm, true)
        )))) &&
        al_truthy([&]() -> AlVal {
          const auto x = xa_air_v_op_arg1(al_nth(int64_t{0}, la));
          const auto ak = xa_air_r1_addk_of(x, def_m);
          const auto mb = xa_air_r1_match_bw2(al_vec_ref(blocks, b2id), x, ln, al_head(ak), al_tail(ak));
          if (al_is_null(mb)) {
            return nullptr;
          } else {
            const auto b3id = al_get(blkidx, al_nth(int64_t{3}, mb));
            const auto v2nm = al_nth(int64_t{1}, mb);
            const auto c2nm = al_nth(int64_t{2}, mb);
            const auto f2r = al_nth(int64_t{4}, mb);
            const auto f2_clean = (!(al_truthy(xa_air_opt_shl3_any_watched_flat_p(
              xa_air_v_op_arg2(f2r),
              al_put(al_put(al_put(AlMap{}, v2nm, true), c2nm, true), c1nm, true)
            ))));
            const auto v2_dead = xa_air_sbb_no_escape_p(
              blocks,
              int64_t{0},
              nb,
              al_put(AlMap{}, b2id, true),
              al_put(AlMap{}, v2nm, true)
            );
            const auto b3_ok = al_and(
              (!al_is_null(b3id)),
              [&]() -> AlVal {
                return al_and(
                  (!(b3id == b)),
                  [&]() -> AlVal {
                    return al_and(
                      (!(b3id == b2id)),
                      [&]() -> AlVal {
                        return al_and(
                          al_equal(al_get(pred_cnt, b3id), int64_t{1}),
                          [&]() -> AlVal {
                            return al_and(
                              al_is_null(xa_air_blk_params(al_vec_ref(blocks, b3id))),
                              [&]() -> AlVal {
                                return al_and(
                                  (!(al_has(pre_m, b3id))),
                                  [&]() -> AlVal {
                                    return al_and(
                                      (!(al_has(skip_m, b3id))),
                                      [&]() -> AlVal {
                                        return al_and(
                                          (!(al_truthy(xa_air_r1_blk_pinned_uses_p(blocks, b3id, v2nm)))),
                                          [&]() -> AlVal {
                                            return xa_air_sbb_no_escape_p(
                                              blocks,
                                              int64_t{0},
                                              nb,
                                              al_put(xa_air_r1_ua_safe_blks(blocks, int64_t{0}, nb, b3id, idom, AlMap{}), b2id, true),
                                              al_put(AlMap{}, v2nm, true)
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
            return al_and(
              f2_clean,
              [&]() -> AlVal {
                return al_and(
                  al_or(v2_dead, [&]() -> AlVal { return b3_ok; }),
                  [&]() -> AlVal {
                    return xa_air_sbb_no_escape_p(
                      blocks,
                      int64_t{0},
                      nb,
                      al_put(al_put(AlMap{}, b, true), b2id, true),
                      al_put(al_put(AlMap{}, c1nm, true), c2nm, true)
                    );
                  }
                );
              }
            );
          }
        }())) {
        const auto x = xa_air_v_op_arg1(al_nth(int64_t{0}, la));
        const auto ak = xa_air_r1_addk_of(x, def_m);
        const auto mb = xa_air_r1_match_bw2(al_vec_ref(blocks, b2id), x, ln, al_head(ak), al_tail(ak));
        const auto k = al_nth(int64_t{0}, mb);
        const auto v2nm = al_nth(int64_t{1}, mb);
        const auto b3nm = al_nth(int64_t{3}, mb);
        const auto b3id = al_get(blkidx, b3nm);
        const auto f2ref = al_nth(int64_t{4}, mb);
        const auto i0 = al_nth(int64_t{5}, mb);
        const auto v2_dead = xa_air_sbb_no_escape_p(
          blocks,
          int64_t{0},
          nb,
          al_put(AlMap{}, b2id, true),
          al_put(AlMap{}, v2nm, true)
        );
        const auto lkey = al_cat(ln, ":", al_str(k));
        const auto hit = al_get(lim_m, lkey);
        const auto lm_nm = al_if((!al_is_null(hit)), [&]() { return hit; }, [&]() { return xa_air_opt_loop_fresh_blk(al_cat("_r1l_", ln, "_"), "", k, vt, taken); });
        const auto ge_nm = [&]() -> AlVal {
          if (!al_is_null(hit)) {
            return nullptr;
          } else {
            return xa_air_opt_loop_fresh_blk(
              al_cat("_r1g_", ln, "_"),
              "",
              k,
              vt,
              al_put(taken, lm_nm, true)
            );
          }
        }();
        const auto dm_nm = [&]() -> AlVal {
          if (!al_is_null(hit)) {
            return nullptr;
          } else {
            return xa_air_opt_loop_fresh_blk(
              al_cat("_r1d_", ln, "_"),
              "",
              k,
              vt,
              al_put(al_put(taken, lm_nm, true), ge_nm, true)
            );
          }
        }();
        const auto tk0 = al_if((!al_is_null(hit)), [&]() { return taken; }, [&]() { return al_put(al_put(al_put(taken, lm_nm, true), ge_nm, true), dm_nm, true); });
        const auto cf_nm = xa_air_opt_loop_fresh_blk(al_cat("_r1f_", al_str(b), "_"), "", k, vt, tk0);
        const auto cs_nm = xa_air_opt_loop_fresh_blk(
          al_cat("_r1s_", al_str(b), "_"),
          "",
          k,
          vt,
          al_put(tk0, cf_nm, true)
        );
        const auto bs_nm = xa_air_opt_loop_fresh_blk(
          al_cat("r1bw_sl_", al_str(b), "_"),
          "",
          k,
          blkidx,
          al_put(al_put(tk0, cf_nm, true), cs_nm, true)
        );
        const auto tk1 = al_put(al_put(al_put(tk0, cf_nm, true), cs_nm, true), bs_nm, true);
        const auto ex = [&]() -> AlVal {
          if (!al_is_null(hit)) {
            return nullptr;
          } else {
            return al_list(
              xa_air_mk_inst(
                al_list(al_list(ge_nm, "b1")),
                "l.uge",
                al_list(al_list(al_sym("var"), ln), al_list(al_sym("imm-i"), k)),
                nullptr,
                nullptr,
                nullptr
              ),
              xa_air_mk_inst(
                al_list(al_list(dm_nm, "i64")),
                "l.sub",
                al_list(al_list(al_sym("var"), ln), al_list(al_sym("imm-i"), k)),
                nullptr,
                nullptr,
                nullptr
              ),
              xa_air_mk_inst(
                al_list(al_list(lm_nm, "i64")),
                "l.select",
                al_list(
                  al_list(al_sym("var"), ge_nm),
                  al_list(al_sym("var"), dm_nm),
                  al_list(al_sym("imm-i"), int64_t{0})
                ),
                nullptr,
                nullptr,
                nullptr
              )
            );
          }
        }();
        const auto db = al_get(len_m, ln);
        const auto ins_m1 = al_if(al_list_empty(ex), [&]() { return ins_m; }, [&]() { return al_put(ins_m, db, al_cons(al_cons(ln, ex), al_get(ins_m, db))); });
        const auto nlast = xa_air_mk_inst(
          al_list(al_list(cf_nm, "b1")),
          "l.ult",
          al_list(al_list(al_sym("var"), x), al_list(al_sym("var"), lm_nm)),
          xa_air_inst_facts(last),
          xa_air_inst_src(last),
          xa_air_inst_attrs(last)
        );
        const auto ninsts = xa_air_list_to_vec(al_reverse(al_cons(nlast, xa_air_opt_gvn_prefix(insts, int64_t{0}, al_fx_sub(n, int64_t{1}), nullptr))));
        const auto ntm = xa_air_mk_term(
          "br",
          al_list(
            al_list(al_sym("var"), cf_nm),
            al_list(al_sym("blk-ref"), b3nm, nullptr),
            al_list(al_sym("blk-ref"), bs_nm, nullptr)
          ),
          xa_air_term_src(tm),
          xa_air_term_attrs(tm)
        );
        const auto nblk = xa_air_mk_blk(
          b,
          xa_air_blk_name(blk),
          xa_air_blk_params(blk),
          ninsts,
          ntm,
          xa_air_blk_attrs(blk)
        );
        const auto sins = xa_air_mk_inst(
          al_list(al_list(cs_nm, "b1")),
          "l.ult",
          al_list(al_list(al_sym("var"), x), al_list(al_sym("var"), ln)),
          nullptr,
          nullptr,
          nullptr
        );
        const auto stm = xa_air_mk_term(
          "br",
          al_list(al_list(al_sym("var"), cs_nm), f2ref, al_nth(int64_t{2}, tas)),
          xa_air_term_src(tm),
          xa_air_term_attrs(tm)
        );
        const auto sblk = xa_air_mk_blk(
          int64_t{-1},
          bs_nm,
          nullptr,
          xa_air_list_to_vec(al_list(sins)),
          stm,
          al_list("cold")
        );
        const auto pre_m1 = al_if(al_truthy(v2_dead), [&]() { return pre_m; }, [&]() { return al_put(pre_m, b3id, al_list(i0)); });
        return xa_air_r1_bce_scan(
          blocks,
          al_fx_add(b, int64_t{1}),
          nb,
          blkidx,
          idom,
          pred_cnt,
          len_m,
          def_m,
          vt,
          tk1,
          al_if(al_is_null(hit), [&]() { return al_put(lim_m, lkey, lm_nm); }, [&]() { return lim_m; }),
          ins_m1,
          pre_m1,
          al_put(skip_m, b2id, true),
          al_put(edits, b, nblk),
          al_cons(sblk, extra),
          true
        );
      } else {
        return xa_air_r1_bce_scan(
          blocks,
          al_fx_add(b, int64_t{1}),
          nb,
          blkidx,
          idom,
          pred_cnt,
          len_m,
          def_m,
          vt,
          taken,
          lim_m,
          ins_m,
          pre_m,
          skip_m,
          edits,
          extra,
          chg
        );
      }
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_r1_bce_merge(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto edits, auto ins_m, auto pre_m, auto acc) {
  if (b >= nb) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    const auto b0 = al_if(al_has(edits, b), [&]() { return al_get(edits, b); }, [&]() { return al_vec_ref(blocks, b); });
    const auto ps = al_get(ins_m, b);
    const auto pr = al_get(pre_m, b);
    const auto i0 = al_if(al_is_null(ps), [&]() { return xa_air_blk_insts(b0); }, [&]() { return xa_air_bp_apply_ins(xa_air_blk_insts(b0), ps); });
    const auto i1 = al_if(al_is_null(pr), [&]() { return i0; }, [&]() { return xa_air_r1_prepend_vec(pr, i0, int64_t{0}, al_len(i0), al_reverse(pr)); });
    const auto b1 = [&]() -> AlVal {
      if (al_is_null(ps) && al_is_null(pr)) {
        return b0;
      } else {
        return xa_air_mk_blk(
          xa_air_blk_id(b0),
          xa_air_blk_name(b0),
          xa_air_blk_params(b0),
          i1,
          xa_air_blk_term(b0),
          xa_air_blk_attrs(b0)
        );
      }
    }();
    return xa_air_r1_bce_merge(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      edits,
      ins_m,
      pre_m,
      al_cons(b1, acc)
    );
  }
}

/// Public entry R1-C: Consecutive const-ult + different-fallback `(x <u len) && (x+d <u len)` BCE window merge.
[[nodiscard]] AlVal xa_air_opt_r1_bce_win_fn(auto fn) {
  if (!al_truthy(xa_air_opt_loop_enabled_p(fn))) {
    return fn;
  } else {
    const auto blocks = xa_air_fn_blocks(fn);
    const auto nb = al_len(blocks);
    if (nb < int64_t{3}) {
      return fn;
    } else {
      const auto blkidx = xa_air_fn_blkidx(fn);
      const auto vt = xa_air_fn_valtbl(fn);
      const auto idom = al_nth(int64_t{2}, xa_air_opt_blks_pri(blocks, blkidx));
      const auto len_m = xa_air_bp_objlen_def_blk(blocks, int64_t{0}, nb, vt, AlMap{});
      const auto sc = xa_air_r1_scan_blks(blocks, int64_t{0}, nb, AlMap{}, AlMap{}, AlMap{}, AlMap{});
      const auto pred_cnt = xa_air_opt_l_dp_pred_counts(blocks, int64_t{0}, nb, blkidx, AlMap{});
      const auto r = xa_air_r1_bce_scan(
        blocks,
        int64_t{0},
        nb,
        blkidx,
        idom,
        pred_cnt,
        len_m,
        al_nth(int64_t{0}, sc),
        vt,
        AlMap{},
        AlMap{},
        AlMap{},
        AlMap{},
        AlMap{},
        AlMap{},
        nullptr,
        nullptr
      );
      if (!(al_truthy(al_nth(int64_t{4}, r)))) {
        return fn;
      } else {
        const auto mblks = xa_air_r1_bce_merge(
          blocks,
          int64_t{0},
          nb,
          al_nth(int64_t{0}, r),
          al_nth(int64_t{1}, r),
          al_nth(int64_t{2}, r),
          nullptr
        );
        const auto ex = al_reverse(al_nth(int64_t{3}, r));
        const auto fblks = al_if(al_is_null(ex), [&]() { return mblks; }, [&]() { return xa_air_opt_l_append_blks(mblks, int64_t{0}, nb, ex, nullptr); });
        return xa_air_opt_l_cfg_dce(xa_air_opt_rebuild_fn(fn, fblks));
      }
    }
  }
}

/// True when attribute list `attrs` binds `key` to value `val`.
[[nodiscard]] AlVal xa_air_v_attr_eq_p(auto attrs, auto key, auto val) {
  const auto r = xa_air_v_get_attr(attrs, key);
  return (al_is_pair(r) && al_equal(al_tail(r), val));
}

/// True when instruction vector `iv[i..n)` references SSA variable `v`.
// local
[[nodiscard]] AlVal xa_air_r1_vec_has_p(std::vector<AlVal> iv, int64_t i, int64_t n, auto v) {
  if (i >= n) {
    return nullptr;
  } else if (al_truthy(xa_air_uiv2_ops_has_p(xa_air_inst_args(al_vec_ref(iv, i)), v))) {
    return true;
  } else {
    return xa_air_r1_vec_has_p(iv, al_fx_add(i, int64_t{1}), n, v);
  }
}

/// True when block `blk` has no successors and does not reference `v` in its instructions or terminator.
// local
[[nodiscard]] AlVal xa_air_r1_blk_dead_trap_p(auto blk, auto v) {
  const auto tm = xa_air_blk_term(blk);
  const auto iv = xa_air_blk_insts(blk);
  return ((!al_is_null(tm)) &&
    al_equal(al_str(xa_air_term_op(tm)), "trap") &&
    (!(al_truthy(xa_air_uiv2_ops_has_p(xa_air_term_args(tm), v)))) &&
    (!(al_truthy(xa_air_r1_vec_has_p(iv, int64_t{0}, al_len(iv), v)))));
}

/// True when `v` is used inside `insts[i..n)` ONLY by instruction `and-ins` (`l.and v 7`).
// local
[[nodiscard]] AlVal xa_air_r1_only_and_use_p(std::vector<AlVal> insts, int64_t i, int64_t n, auto v, auto and_ins) {
  if (i >= n) {
    return true;
  } else {
    const auto ins = al_vec_ref(insts, i);
    if (al_eq(ins, and_ins) || (!(al_truthy(xa_air_uiv2_ops_has_p(xa_air_inst_args(ins), v))))) {
      return xa_air_r1_only_and_use_p(insts, al_fx_add(i, int64_t{1}), n, v, and_ins);
    } else {
      return nullptr;
    }
  }
}

/// Seed `m8-m` from dominating tag-0 entry guards `(br (l.eq (l.and v 7) 0) T trap_blk)` in handler-free functions
/// where `v` and `t1 = (l.and v 7)` are defined in `b`, `t1` has single use (`ucnt[t1] == 1`, consumed only by `ci`),
/// and `v` is never used in `b` (except `l.and v 7`), in `b`'s terminator, or in the terminal trap block `trap_blk`.
[[nodiscard]] AlVal xa_air_r1_seed_m8_guards(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto blkidx, auto def_m, auto defb_m, auto ucnt, auto m8_m) {
  if ((b >= nb) ||
    ((b == int64_t{0}) && al_truthy(xa_air_opt_has_handler_p(blocks, int64_t{0}, nb)))) {
    return m8_m;
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto tm = xa_air_blk_term(blk);
    const auto tas = al_if(((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "br")), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
    const auto ok0 = ((xa_list_len(tas) == int64_t{3}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, tas)), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, tas)), al_sym("blk-ref")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, tas)), al_sym("blk-ref")));
    const auto ci = al_if(al_truthy(ok0), [&]() { return al_get(def_m, xa_air_v_op_arg1(al_nth(int64_t{0}, tas))); }, [&]() { return nullptr; });
    const auto cop = al_if(al_is_null(ci), [&]() { return ""; }, [&]() { return al_str(xa_air_inst_op(ci)); });
    const auto cas = al_if(al_is_null(ci), [&]() { return nullptr; }, [&]() { return xa_air_inst_args(ci); });
    const auto is_eq = ((al_equal(cop, "l.eq") || al_equal(cop, "l.ne")) &&
      (xa_list_len(cas) == int64_t{2}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, cas)), al_sym("var")) &&
      al_equal(al_nth(int64_t{1}, cas), sexp(al_sym("imm-i"), int64_t{0})));
    const auto ai = al_if(al_truthy(is_eq), [&]() { return al_get(def_m, xa_air_v_op_arg1(al_nth(int64_t{0}, cas))); }, [&]() { return nullptr; });
    const auto aas = al_if(((!al_is_null(ai)) && al_equal(al_str(xa_air_inst_op(ai)), "l.and")), [&]() { return xa_air_inst_args(ai); }, [&]() { return nullptr; });
    const auto v = [&]() -> AlVal {
      if ((xa_list_len(aas) == int64_t{2}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, aas)), al_sym("var")) &&
        al_equal(al_nth(int64_t{1}, aas), sexp(al_sym("imm-i"), int64_t{7}))) {
        return xa_air_v_op_arg1(al_nth(int64_t{0}, aas));
      } else {
        return nullptr;
      }
    }();
    const auto t1 = al_if(al_is_null(v), [&]() { return nullptr; }, [&]() { return xa_air_v_dst_name(al_head(xa_air_inst_dsts(ai))); });
    const auto fref = al_if(al_equal(cop, "l.eq"), [&]() { return al_nth(int64_t{2}, tas); }, [&]() { return al_nth(int64_t{1}, tas); });
    const auto fid = al_if(al_is_null(v), [&]() { return nullptr; }, [&]() { return al_get(blkidx, xa_air_v_op_arg1(fref)); });
    const auto dp = al_if(al_is_null(v), [&]() { return nullptr; }, [&]() { return al_get(defb_m, v); });
    const auto tdp = al_if(al_is_null(t1), [&]() { return nullptr; }, [&]() { return al_get(defb_m, t1); });
    const auto iv = xa_air_blk_insts(blk);
    const auto cand = al_and(
      (!al_is_null(fid)),
      [&]() -> AlVal {
        return al_and(
          al_is_pair(dp),
          [&]() -> AlVal {
            return al_and(
              (al_head(dp) == b),
              [&]() -> AlVal {
                return al_and(
                  al_is_pair(tdp),
                  [&]() -> AlVal {
                    return al_and(
                      (al_head(tdp) == b),
                      [&]() -> AlVal {
                        return al_and(
                          xa_air_r1_blk_dead_trap_p(al_vec_ref(blocks, fid), v),
                          [&]() -> AlVal {
                            return al_and(
                              (!(al_truthy(xa_air_uiv2_ops_has_p(tas, v)))),
                              [&]() -> AlVal {
                                return xa_air_r1_only_and_use_p(iv, int64_t{0}, al_len(iv), v, ai);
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
    const auto ucnt1 = al_if((al_truthy(cand) && al_is_null(ucnt)), [&]() { return al_head(xa_air_r1_ucnt_blks(blocks, int64_t{0}, nb, AlMap{}, AlMap{})); }, [&]() { return ucnt; });
    const auto m1 = al_if((al_truthy(cand) && al_equal(al_get(ucnt1, t1), int64_t{1})), [&]() { return al_put(m8_m, v, true); }, [&]() { return m8_m; });
    return xa_air_r1_seed_m8_guards(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      blkidx,
      def_m,
      defb_m,
      ucnt1,
      m1
    );
  }
}

/// Record a signed `<` fact (`vx < bound`) at single-pred branch target `tb` into `lt-m` when `bound` is a valid upper bound.
[[nodiscard]] AlVal xa_air_r1_lt_rec(auto op, auto a0, auto a1, auto cattrs, int64_t tb, auto vt, auto m8_m, auto sw_m, auto lt_m) {
  const auto swp = (al_equal(op, "l.gt") || al_equal(op, "l.le"));
  const auto lo = al_if(al_truthy(swp), [&]() { return a1; }, [&]() { return a0; });
  const auto hi = al_if(al_truthy(swp), [&]() { return a0; }, [&]() { return a1; });
  const auto hi_fix = xa_air_v_attr_eq_p(cattrs, (al_truthy(swp) ? "k0" : "k1"), "fix");
  if (!(al_eq(xa_air_v_op_tag(lo), al_sym("var")))) {
    return lt_m;
  } else {
    const auto vx = xa_air_v_op_arg1(lo);
    if (!(al_equal(al_str(xa_air_v_val_type(vx, vt)), "i64"))) {
      return lt_m;
    } else if (al_eq(xa_air_v_op_tag(hi), al_sym("var"))) {
      const auto vy = xa_air_v_op_arg1(hi);
      if (al_equal(al_str(xa_air_v_val_type(vy, vt)), "i64") &&
        (al_truthy(hi_fix) ||
          al_has(m8_m, vy) ||
          (xa_air_r1_op_sw(al_list(al_sym("var"), vy), sw_m) <= int64_t{61}))) {
        return al_put(lt_m, vx, al_cons(al_cons(tb, vy), al_get(lt_m, vx)));
      } else {
        return lt_m;
      }
    } else if (al_eq(xa_air_v_op_tag(hi), al_sym("imm-i"))) {
      const auto kv = xa_air_v_op_arg1(hi);
      if (al_is_int(kv) && (!al_is_f64(kv)) && (kv <= int64_t{9223372036854775800LL})) {
        return al_put(lt_m, vx, al_cons(al_cons(tb, al_cons(al_sym("imm"), kv)), al_get(lt_m, vx)));
      } else {
        return lt_m;
      }
    } else {
      return lt_m;
    }
  }
}

/// True when constant upper bound `kv` on `x < kv` (raw) or `8*x < kv` (tagged) proves `x + k <= 2^60 - 1`.
[[nodiscard]] AlVal xa_air_r1_lt_imm_ok_p(auto kv, int64_t k, auto raw_p) {
  const auto lim = al_fx_sub(int64_t{1152921504606846975LL}, al_fx_sub(k, int64_t{1}));
  if (al_truthy(raw_p)) {
    return (kv <= lim);
  } else {
    return ((al_mod(kv, int64_t{8}) == int64_t{0}) && (kv <= (lim * int64_t{8})));
  }
}

/// Derive `(lt-m . ge0-m)` refinements along single-pred edge `from -> tgt` of `br c T F` for shift factoring,
/// including tagged `(l.lt (l.shl x 3) b)` comparisons where `b` has `(attr k1 "fix")` and constant fixnum bounds.
[[nodiscard]] AlVal xa_air_opt_sf_edge_lt_ex(auto ci, auto pol, auto lt_m, auto ge0_m, auto f61, auto shl0, auto len_m, auto ak_m) {
  if (!al_is_pair(ci)) {
    return al_cons(lt_m, ge0_m);
  } else {
    const auto op0 = al_nth(int64_t{0}, ci);
    const auto op = al_if(al_truthy(pol), [&]() { return op0; }, [&]() { return xa_air_opt_l_dp_neg_cmp(op0); });
    const auto a = al_nth(int64_t{1}, ci);
    const auto b = al_nth(int64_t{2}, ci);
    const auto cattrs = al_if(al_is_pair(al_tail(al_tail(al_tail(ci)))), [&]() { return al_nth(int64_t{3}, ci); }, [&]() { return nullptr; });
    const auto av = al_if(al_eq(xa_air_v_op_tag(a), al_sym("var")), [&]() { return xa_air_v_op_arg1(a); }, [&]() { return nullptr; });
    const auto bv = al_if(al_eq(xa_air_v_op_tag(b), al_sym("var")), [&]() { return xa_air_v_op_arg1(b); }, [&]() { return nullptr; });
    if (al_equal(op, "l.lt") &&
      (!al_is_null(av)) &&
      (!al_is_null(bv)) &&
      al_has(f61, av) &&
      al_has(f61, bv)) {
      const auto lt1 = al_if((al_has(lt_m, av) && (al_get(lt_m, av) >= int64_t{1})), [&]() { return lt_m; }, [&]() { return al_put(lt_m, av, int64_t{1}); });
      const auto g1 = al_if(al_has(ge0_m, av), [&]() { return al_put(ge0_m, bv, true); }, [&]() { return ge0_m; });
      return al_cons(lt1, g1);
    } else if (al_equal(op, "l.gt") &&
      (!al_is_null(av)) &&
      (!al_is_null(bv)) &&
      al_has(f61, av) &&
      al_has(f61, bv)) {
      const auto lt1 = al_if((al_has(lt_m, bv) && (al_get(lt_m, bv) >= int64_t{1})), [&]() { return lt_m; }, [&]() { return al_put(lt_m, bv, int64_t{1}); });
      const auto g1 = al_if(al_has(ge0_m, bv), [&]() { return al_put(ge0_m, av, true); }, [&]() { return ge0_m; });
      return al_cons(lt1, g1);
    } else if (al_equal(op, "l.lt") &&
      (!al_is_null(av)) &&
      al_has(f61, av) &&
      al_eq(xa_air_v_op_tag(b), al_sym("imm-i")) &&
      (xa_air_v_op_arg1(b) <= int64_t{1152921504606846975LL})) {
      const auto rem = (int64_t{1152921504606846976LL} - xa_air_v_op_arg1(b));
      const auto hr = [&]() -> AlVal {
        if (rem > int64_t{64}) {
          return int64_t{64};
        } else if (rem < int64_t{1}) {
          return int64_t{1};
        } else {
          return rem;
        }
      }();
      const auto lt1 = al_if((al_has(lt_m, av) && (al_get(lt_m, av) >= hr)), [&]() { return lt_m; }, [&]() { return al_put(lt_m, av, hr); });
      return al_cons(lt1, ge0_m);
    } else if (al_equal(op, "l.gt") &&
      (!al_is_null(bv)) &&
      al_has(f61, bv) &&
      al_eq(xa_air_v_op_tag(a), al_sym("imm-i")) &&
      (xa_air_v_op_arg1(a) <= int64_t{1152921504606846975LL})) {
      const auto rem = (int64_t{1152921504606846976LL} - xa_air_v_op_arg1(a));
      const auto hr = [&]() -> AlVal {
        if (rem > int64_t{64}) {
          return int64_t{64};
        } else if (rem < int64_t{1}) {
          return int64_t{1};
        } else {
          return rem;
        }
      }();
      const auto lt1 = al_if((al_has(lt_m, bv) && (al_get(lt_m, bv) >= hr)), [&]() { return lt_m; }, [&]() { return al_put(lt_m, bv, hr); });
      return al_cons(lt1, ge0_m);
    } else if (al_equal(op, "l.lt") &&
      (!al_is_null(av)) &&
      al_has(shl0, av) &&
      al_truthy(xa_air_v_attr_eq_p(cattrs, "k1", "fix"))) {
      const auto s0 = al_get(shl0, av);
      if ((al_tail(s0) == int64_t{3}) &&
        al_eq(xa_air_v_op_tag(al_head(s0)), al_sym("var")) &&
        al_has(f61, xa_air_v_op_arg1(al_head(s0)))) {
        const auto xv = xa_air_v_op_arg1(al_head(s0));
        const auto lt1 = al_if((al_has(lt_m, xv) && (al_get(lt_m, xv) >= int64_t{1})), [&]() { return lt_m; }, [&]() { return al_put(lt_m, xv, int64_t{1}); });
        return al_cons(lt1, ge0_m);
      } else {
        return al_cons(lt_m, ge0_m);
      }
    } else if (al_equal(op, "l.gt") &&
      (!al_is_null(bv)) &&
      al_has(shl0, bv) &&
      al_truthy(xa_air_v_attr_eq_p(cattrs, "k0", "fix"))) {
      const auto s1 = al_get(shl0, bv);
      if ((al_tail(s1) == int64_t{3}) &&
        al_eq(xa_air_v_op_tag(al_head(s1)), al_sym("var")) &&
        al_has(f61, xa_air_v_op_arg1(al_head(s1)))) {
        const auto xv = xa_air_v_op_arg1(al_head(s1));
        const auto lt1 = al_if((al_has(lt_m, xv) && (al_get(lt_m, xv) >= int64_t{1})), [&]() { return lt_m; }, [&]() { return al_put(lt_m, xv, int64_t{1}); });
        return al_cons(lt1, ge0_m);
      } else {
        return al_cons(lt_m, ge0_m);
      }
    } else if (al_equal(op, "l.ult") && (!al_is_null(av)) && (!al_is_null(bv)) && al_has(len_m, bv)) {
      const auto lt1 = al_if((al_has(lt_m, av) && (al_get(lt_m, av) >= int64_t{1})), [&]() { return lt_m; }, [&]() { return al_put(lt_m, av, int64_t{1}); });
      const auto g1 = al_put(ge0_m, av, true);
      const auto ak = al_get(ak_m, av);
      if (al_is_pair(ak) && al_has(f61, al_head(ak))) {
        const auto mx = al_fx_add(al_tail(ak), int64_t{1});
        return al_cons(al_if((al_has(lt1, al_head(ak)) && (al_get(lt1, al_head(ak)) >= mx)), [&]() { return lt1; }, [&]() { return al_put(lt1, al_head(ak), mx); }), g1);
      } else {
        return al_cons(lt1, g1);
      }
    } else {
      return al_cons(lt_m, ge0_m);
    }
  }
}

/// True when every `(key . blk-ref)` pair in `arms` branches to the exact same `tref` (distinct from `dref`).
// local
[[nodiscard]] AlVal xa_air_opt_af_same_tgt_p(auto arms, auto tref) {
  if (al_is_null(arms)) {
    return true;
  } else if (al_equal(al_tail(al_head(arms)), tref)) {
    return xa_air_opt_af_same_tgt_p(al_tail(arms), tref);
  } else {
    return nullptr;
  }
}

/// Return the last key of non-empty ascending sorted `arms`.
// local
[[nodiscard]] AlVal xa_air_opt_af_last_key(auto arms) {
  if (al_is_null(al_tail(arms))) {
    return al_head(al_head(arms));
  } else {
    return xa_air_opt_af_last_key(al_tail(arms));
  }
}

/// True when every key in `arms` is an exact multiple of 8 (tagged fixnum constants).
// local
[[nodiscard]] AlVal xa_air_opt_af_all_m8_p(auto arms) {
  if (al_is_null(arms)) {
    return true;
  } else if (al_mod(al_head(al_head(arms)), int64_t{8}) == int64_t{0}) {
    return xa_air_opt_af_all_m8_p(al_tail(arms));
  } else {
    return nullptr;
  }
}

/// True when `i64` `scrut` is proven tag-0 (multiple of 8) from its defining instruction in `fdef` and `vt`.
// local
[[nodiscard]] AlVal xa_air_opt_af_scrut_m8_p(auto scrut, auto fdef, auto vt) {
  const auto ins = al_get(fdef, scrut);
  if (al_is_null(ins)) {
    return nullptr;
  } else {
    const auto op = al_str(xa_air_inst_op(ins));
    const auto as = xa_air_inst_args(ins);
    if (al_equal(op, "l.val.bits") &&
      (xa_list_len(as) == int64_t{1}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("var"))) {
      return xa_air_opt_tags_has_p(
        xa_air_v_val_facts(xa_air_v_op_arg1(al_nth(int64_t{0}, as)), vt),
        "fix"
      );
    } else if (al_equal(op, "l.shl") &&
      (xa_list_len(as) == int64_t{2}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("imm-i"))) {
      const auto k = xa_air_v_op_arg1(al_nth(int64_t{1}, as));
      return (al_is_int(k) && (k >= int64_t{3}) && (k <= int64_t{60}));
    } else {
      return nullptr;
    }
  }
}

/// Compute exact `2^e` (`0 <= e <= 63`) via arbitrary-precision doubling (Stage-0 safe, never wraps at 61 bits).
// local
[[nodiscard]] AlVal xa_air_opt_af_pow2(int64_t e, auto acc) {
  if (e <= int64_t{0}) {
    return acc;
  } else {
    return xa_air_opt_af_pow2(al_fx_sub(e, int64_t{1}), (acc * int64_t{2}));
  }
}

/// Build exact unsigned 64-bit membership bitmask over sorted unique keys `arms` shifted by `(k/scale) - lo`.
// local
[[nodiscard]] AlVal xa_air_opt_af_build_mask(auto arms, auto lo, auto scale, auto acc) {
  if (al_is_null(arms)) {
    if (acc >= al_big_int("9223372036854775808")) {
      return (acc - al_big_int("18446744073709551616"));
    } else {
      return acc;
    }
  } else {
    const auto k0 = al_head(al_head(arms));
    const auto k = al_if((scale == int64_t{8}), [&]() { return al_div(k0, int64_t{8}); }, [&]() { return k0; });
    const auto bit = (k - lo);
    return xa_air_opt_af_build_mask(
      al_tail(arms),
      lo,
      scale,
      (acc + xa_air_opt_af_pow2(bit, int64_t{1}))
    );
  }
}

/// True when loop bound `lim` is proven tag-0 (multiple of 8) either from its def or from `(attr k0/k1 "fix")` on `gbid`'s guard.
[[nodiscard]] AlVal xa_air_opt_tag0_lim_p(auto lim, int64_t gbid, auto fx) {
  if (al_truthy(xa_air_opt_tag0_i64_p(lim, fx))) {
    return true;
  } else if (!al_truthy(xa_air_opt_licm_var_p(lim))) {
    return nullptr;
  } else {
    const auto blk = al_vec_ref(al_at_c<0>(fx), gbid);
    const auto tm = xa_air_blk_term(blk);
    const auto tas = al_if(((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "br")), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
    const auto cn = al_if((al_is_pair(tas) && al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, tas)), al_sym("var"))), [&]() { return xa_air_v_op_arg1(al_nth(int64_t{0}, tas)); }, [&]() { return nullptr; });
    if (al_is_null(cn)) {
      return nullptr;
    } else {
      const auto ci = xa_air_opt_loop_def(cn, fx);
      if (al_is_null(ci)) {
        return nullptr;
      } else {
        const auto as = xa_air_inst_args(ci);
        const auto at = xa_air_inst_attrs(ci);
        return al_and(
          (xa_list_len(as) == int64_t{2}),
          [&]() -> AlVal {
            return al_or(
              al_and(
                al_equal(al_nth(int64_t{0}, as), lim),
                [&]() -> AlVal {
                  return xa_air_v_attr_eq_p(at, "k0", "fix");
                }
              ),
              [&]() -> AlVal {
                return al_and(
                  al_equal(al_nth(int64_t{1}, as), lim),
                  [&]() -> AlVal {
                    return xa_air_v_attr_eq_p(at, "k1", "fix");
                  }
                );
              }
            );
          }
        );
      }
    }
  }
}

/// Check whether sorted `arms` (`len >= 3`) folds into a 1-branch 64-bit bitmask test:
/// returns `(list lo span mask scale tref need-tag)` or nil.
[[nodiscard]] AlVal xa_air_opt_l_af_bmask_info(auto arms, auto dref, auto scrut, auto fdef, auto vt) {
  if ((xa_list_len(arms) < int64_t{3}) || al_is_null(arms)) {
    return nullptr;
  } else {
    const auto tref = al_tail(al_head(arms));
    if (al_equal(tref, dref) || (!(al_truthy(xa_air_opt_af_same_tgt_p(al_tail(arms), tref))))) {
      return nullptr;
    } else {
      const auto kmin = al_head(al_head(arms));
      const auto kmax = xa_air_opt_af_last_key(arms);
      const auto raw_ok = ((kmax - kmin) < int64_t{64});
      const auto m8_ok = al_and(
        (!al_truthy(raw_ok)),
        [&]() -> AlVal {
          return al_and(
            xa_air_opt_af_all_m8_p(arms),
            [&]() -> AlVal {
              return (al_div((kmax - kmin), int64_t{8}) < int64_t{64});
            }
          );
        }
      );
      if ((!al_truthy(raw_ok)) && (!al_truthy(m8_ok))) {
        return nullptr;
      } else {
        const auto scale = (al_truthy(raw_ok) ? int64_t{1} : int64_t{8});
        const auto need_tag = al_and(
          m8_ok,
          [&]() -> AlVal {
            return (!(al_truthy(xa_air_opt_af_scrut_m8_p(scrut, fdef, vt))));
          }
        );
        const auto umin = al_if(al_truthy(raw_ok), [&]() { return kmin; }, [&]() { return al_div(kmin, int64_t{8}); });
        const auto umax = al_if(al_truthy(raw_ok), [&]() { return kmax; }, [&]() { return al_div(kmax, int64_t{8}); });
        const auto lo = al_if(((umin >= int64_t{0}) && (umax <= int64_t{62})), [&]() { return int64_t{0}; }, [&]() { return umin; });
        const auto span = (umax - lo);
        const auto mask = xa_air_opt_af_build_mask(arms, lo, scale, int64_t{0});
        return al_list(lo, span, mask, scale, tref, need_tag);
      }
    }
  }
}

/// Emit 64-bit bitmask membership test `(d <=u span) && (((mask >> d) & 1) != 0)` with exact `(scrut & 7) == 0` guard
/// folded into `d = (u - lo) | ((scrut & 7) << 6)` when `need-tag` is set: 1-block `l.select` on AArch64/Wasm (`lsr+cmp+csel+tbnz`)
/// and 2-block range-guarded bitmask on x86-64 (skips `shr %cl` on out-of-range bytes and avoids `mov $0` + `cmova`).
[[nodiscard]] AlVal xa_air_opt_l_af_bmask_emit(auto scrut, auto bm, auto dref, auto src, auto vt, auto bi, auto nbid, auto two_blk_p) {
  const auto lo = al_nth(int64_t{0}, bm);
  const auto span = al_nth(int64_t{1}, bm);
  const auto mask = al_nth(int64_t{2}, bm);
  const auto scale = al_nth(int64_t{3}, bm);
  const auto tref = al_nth(int64_t{4}, bm);
  const auto need_tag = al_nth(int64_t{5}, bm);
  const auto fu = al_if((scale == int64_t{8}), [&]() { return xa_air_opt_l_af_fresh("_afm_", int64_t{0}, vt, AlMap{}); }, [&]() { return al_list(scrut, int64_t{0}, AlMap{}); });
  const auto uv = al_nth(int64_t{0}, fu);
  const auto vk1 = al_nth(int64_t{1}, fu);
  const auto vu1 = al_nth(int64_t{2}, fu);
  const auto iu = [&]() -> AlVal {
    if (scale == int64_t{8}) {
      return al_list(
        xa_air_mk_inst(
          al_list(al_list(uv, "i64")),
          "l.sar",
          al_list(al_list(al_sym("var"), scrut), sexp(al_sym("imm-i"), int64_t{3})),
          nullptr,
          src,
          nullptr
        )
      );
    } else {
      return nullptr;
    }
  }();
  const auto fd = al_if((lo == int64_t{0}), [&]() { return al_list(uv, vk1, vu1); }, [&]() { return xa_air_opt_l_af_fresh("_afm_", vk1, vt, vu1); });
  const auto dv0 = al_nth(int64_t{0}, fd);
  const auto vk2 = al_nth(int64_t{1}, fd);
  const auto vu2 = al_nth(int64_t{2}, fd);
  const auto id = [&]() -> AlVal {
    if (lo == int64_t{0}) {
      return nullptr;
    } else {
      return al_list(
        xa_air_mk_inst(
          al_list(al_list(dv0, "i64")),
          "l.sub",
          al_list(al_list(al_sym("var"), uv), al_list(al_sym("imm-i"), lo)),
          nullptr,
          src,
          nullptr
        )
      );
    }
  }();
  const auto ft1 = al_if(al_truthy(need_tag), [&]() { return xa_air_opt_l_af_fresh("_afm_", vk2, vt, vu2); }, [&]() { return al_list(nullptr, vk2, vu2); });
  const auto ft2 = al_if(al_truthy(need_tag), [&]() { return xa_air_opt_l_af_fresh("_afm_", al_nth(int64_t{1}, ft1), vt, al_nth(int64_t{2}, ft1)); }, [&]() { return al_list(nullptr, al_nth(int64_t{1}, ft1), al_nth(int64_t{2}, ft1)); });
  const auto ft3 = al_if(al_truthy(need_tag), [&]() { return xa_air_opt_l_af_fresh("_afm_", al_nth(int64_t{1}, ft2), vt, al_nth(int64_t{2}, ft2)); }, [&]() { return al_list(dv0, al_nth(int64_t{1}, ft2), al_nth(int64_t{2}, ft2)); });
  const auto dv = al_nth(int64_t{0}, ft3);
  const auto itg = [&]() -> AlVal {
    if (al_truthy(need_tag)) {
      return al_list(
        xa_air_mk_inst(
          al_list(al_list(al_nth(int64_t{0}, ft1), "i64")),
          "l.and",
          al_list(al_list(al_sym("var"), scrut), sexp(al_sym("imm-i"), int64_t{7})),
          nullptr,
          src,
          nullptr
        ),
        xa_air_mk_inst(
          al_list(al_list(al_nth(int64_t{0}, ft2), "i64")),
          "l.shl",
          al_list(
            al_list(al_sym("var"), al_nth(int64_t{0}, ft1)),
            sexp(al_sym("imm-i"), int64_t{6})
          ),
          nullptr,
          src,
          nullptr
        ),
        xa_air_mk_inst(
          al_list(al_list(dv, "i64")),
          "l.or",
          al_list(al_list(al_sym("var"), dv0), al_list(al_sym("var"), al_nth(int64_t{0}, ft2))),
          nullptr,
          src,
          nullptr
        )
      );
    } else {
      return nullptr;
    }
  }();
  const auto pref = xa_append_fast(iu, xa_append_fast(id, itg));
  const auto fs = xa_air_opt_l_af_fresh("_afm_", al_nth(int64_t{1}, ft3), vt, al_nth(int64_t{2}, ft3));
  const auto sv = al_nth(int64_t{0}, fs);
  const auto fr = xa_air_opt_l_af_fresh("_afm_", al_nth(int64_t{1}, fs), vt, al_nth(int64_t{2}, fs));
  const auto rv = al_nth(int64_t{0}, fr);
  const auto fb = xa_air_opt_l_af_fresh("_afm_", al_nth(int64_t{1}, fr), vt, al_nth(int64_t{2}, fr));
  const auto bv = al_nth(int64_t{0}, fb);
  const auto fc = xa_air_opt_l_af_fresh("_afm_", al_nth(int64_t{1}, fb), vt, al_nth(int64_t{2}, fb));
  const auto cv = al_nth(int64_t{0}, fc);
  if (al_truthy(two_blk_p)) {
    const auto mb = xa_air_opt_l_af_fresh_blk(int64_t{0}, bi, AlMap{});
    const auto mnm = al_nth(int64_t{0}, mb);
    const auto is_rg = xa_air_mk_inst(
      al_list(al_list(rv, "b1")),
      "l.ule",
      al_list(al_list(al_sym("var"), dv), al_list(al_sym("imm-i"), span)),
      nullptr,
      src,
      nullptr
    );
    const auto rtm = xa_air_mk_term(
      "br",
      al_list(al_list(al_sym("var"), rv), al_list(al_sym("blk-ref"), mnm, nullptr), dref),
      src,
      nullptr
    );
    const auto is_sh = xa_air_mk_inst(
      al_list(al_list(sv, "i64")),
      "l.shr",
      al_list(al_list(al_sym("imm-i"), mask), al_list(al_sym("var"), dv)),
      nullptr,
      src,
      nullptr
    );
    const auto is_bt = xa_air_mk_inst(
      al_list(al_list(bv, "i64")),
      "l.and",
      al_list(al_list(al_sym("var"), sv), sexp(al_sym("imm-i"), int64_t{1})),
      nullptr,
      src,
      nullptr
    );
    const auto is_ht = xa_air_mk_inst(
      al_list(al_list(cv, "b1")),
      "l.ne",
      al_list(al_list(al_sym("var"), bv), sexp(al_sym("imm-i"), int64_t{0})),
      nullptr,
      src,
      nullptr
    );
    const auto mtm = xa_air_mk_term("br", al_list(al_list(al_sym("var"), cv), tref, dref), src, nullptr);
    const auto mblk = xa_air_mk_blk(
      nbid,
      mnm,
      nullptr,
      xa_air_list_to_vec(al_list(is_sh, is_bt, is_ht)),
      mtm,
      nullptr
    );
    return al_list(xa_append_fast(pref, al_list(is_rg)), rtm, al_list(mblk));
  } else {
    const auto fl = xa_air_opt_l_af_fresh("_afm_", al_nth(int64_t{1}, fc), vt, al_nth(int64_t{2}, fc));
    const auto lv = al_nth(int64_t{0}, fl);
    const auto is_sh = xa_air_mk_inst(
      al_list(al_list(sv, "i64")),
      "l.shr",
      al_list(al_list(al_sym("imm-i"), mask), al_list(al_sym("var"), dv)),
      nullptr,
      src,
      nullptr
    );
    const auto is_rg = xa_air_mk_inst(
      al_list(al_list(rv, "b1")),
      "l.ule",
      al_list(al_list(al_sym("var"), dv), al_list(al_sym("imm-i"), span)),
      nullptr,
      src,
      nullptr
    );
    const auto is_sl = xa_air_mk_inst(
      al_list(al_list(lv, "i64")),
      "l.select",
      al_list(
        al_list(al_sym("var"), rv),
        al_list(al_sym("var"), sv),
        sexp(al_sym("imm-i"), int64_t{0})
      ),
      nullptr,
      src,
      nullptr
    );
    const auto is_bt = xa_air_mk_inst(
      al_list(al_list(bv, "i64")),
      "l.and",
      al_list(al_list(al_sym("var"), lv), sexp(al_sym("imm-i"), int64_t{1})),
      nullptr,
      src,
      nullptr
    );
    const auto is_ht = xa_air_mk_inst(
      al_list(al_list(cv, "b1")),
      "l.ne",
      al_list(al_list(al_sym("var"), bv), sexp(al_sym("imm-i"), int64_t{0})),
      nullptr,
      src,
      nullptr
    );
    const auto tm = xa_air_mk_term("br", al_list(al_list(al_sym("var"), cv), tref, dref), src, nullptr);
    return al_list(xa_append_fast(pref, al_list(is_sh, is_rg, is_sl, is_bt, is_ht)), tm, nullptr);
  }
}

/// Rewrite header-only `hsub` substitutions on `hiv` (never touching blocks not dominated by `pre-b`).
[[nodiscard]] AlVal xa_air_uiv2_sub_hiv(std::vector<AlVal> iv, int64_t i, int64_t n, auto hsub, auto acc) {
  if (i >= n) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    const auto ins = al_vec_ref(iv, i);
    const auto nargs = xa_air_opt_subst_ops(xa_air_inst_args(ins), hsub, nullptr);
    return xa_air_uiv2_sub_hiv(
      iv,
      al_fx_add(i, int64_t{1}),
      n,
      hsub,
      al_cons(xa_air_mk_inst(
        xa_air_inst_dsts(ins),
        xa_air_inst_op(ins),
        nargs,
        xa_air_inst_facts(ins),
        xa_air_inst_src(ins),
        xa_air_inst_attrs(ins)
      ), acc)
    );
  }
}

/// Scan header `iv[i..n)` for compares against loop-invariant `i64` operands proven tag-0 via `(attr k0/k1 "fix")`
/// (defined outside `hbid` and dominating `pre-b`), hoisting `(l.sar ov 3); (l.shl _ 3)` into `pre-b` for cmp untagging.
[[nodiscard]] AlVal xa_air_uiv2_hoist_inv_cmp(std::vector<AlVal> iv, int64_t i, int64_t n, int64_t pre_b, int64_t hbid, auto valtbl, auto idom, auto shl_by_p, int64_t tid, auto adds, auto hsub, auto seen) {
  if (i >= n) {
    return al_list(adds, hsub, tid);
  } else {
    const auto ins = al_vec_ref(iv, i);
    const auto op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
    const auto as = xa_air_inst_args(ins);
    const auto at = xa_air_inst_attrs(ins);
    const auto cmp_p = ((xa_list_len(as) == int64_t{2}) &&
      (al_equal(op, "l.ge") ||
        al_equal(op, "l.lt") ||
        al_equal(op, "l.gt") ||
        al_equal(op, "l.le") ||
        al_equal(op, "l.eq") ||
        al_equal(op, "l.ne")));
    if (!al_truthy(cmp_p)) {
      return xa_air_uiv2_hoist_inv_cmp(
        iv,
        al_fx_add(i, int64_t{1}),
        n,
        pre_b,
        hbid,
        valtbl,
        idom,
        shl_by_p,
        tid,
        adds,
        hsub,
        seen
      );
    } else {
      const auto a0 = al_nth(int64_t{0}, as);
      const auto a1 = al_nth(int64_t{1}, as);
      const auto ov = [&]() -> AlVal {
        if (al_eq(xa_air_v_op_tag(a1), al_sym("var")) &&
          al_truthy(xa_air_v_attr_eq_p(at, "k1", "fix")) &&
          (!(al_has(shl_by_p, xa_air_v_op_arg1(a1))))) {
          return xa_air_v_op_arg1(a1);
        } else if (al_eq(xa_air_v_op_tag(a0), al_sym("var")) &&
          al_truthy(xa_air_v_attr_eq_p(at, "k0", "fix")) &&
          (!(al_has(shl_by_p, xa_air_v_op_arg1(a0))))) {
          return xa_air_v_op_arg1(a0);
        } else {
          return nullptr;
        }
      }();
      if (al_is_null(ov) || al_has(seen, ov)) {
        return xa_air_uiv2_hoist_inv_cmp(
          iv,
          al_fx_add(i, int64_t{1}),
          n,
          pre_b,
          hbid,
          valtbl,
          idom,
          shl_by_p,
          tid,
          adds,
          hsub,
          seen
        );
      } else {
        const auto oe = xa_air_v_val_entry(ov, valtbl);
        const auto odef = al_if(al_is_pair(oe), [&]() { return al_nth(int64_t{3}, oe); }, [&]() { return nullptr; });
        const auto inv = al_and(
          al_equal(al_str(xa_air_v_val_type(ov, valtbl)), "i64"),
          [&]() -> AlVal {
            return al_and(
              al_is_int(odef),
              [&]() -> AlVal {
                return al_and((!(odef == hbid)), [&]() -> AlVal { return xa_air_v_dom_p(odef, pre_b, idom); });
              }
            );
          }
        );
        if (!al_truthy(inv)) {
          return xa_air_uiv2_hoist_inv_cmp(
            iv,
            al_fx_add(i, int64_t{1}),
            n,
            pre_b,
            hbid,
            valtbl,
            idom,
            shl_by_p,
            tid,
            adds,
            hsub,
            seen
          );
        } else {
          const auto f2 = xa_air_opt_fresh_var("uiv2iu_", tid, valtbl);
          const auto un = al_head(f2);
          const auto f3 = xa_air_opt_fresh_var("uiv2is_", al_tail(f2), valtbl);
          const auto sn = al_head(f3);
          const auto i2 = xa_air_mk_inst(
            al_list(al_list(un, "i64")),
            "l.sar",
            al_list(al_list(al_sym("var"), ov), sexp(al_sym("imm-i"), int64_t{3})),
            nullptr,
            nullptr,
            nullptr
          );
          const auto i3 = xa_air_mk_inst(
            al_list(al_list(sn, "i64")),
            "l.shl",
            al_list(al_list(al_sym("var"), un), sexp(al_sym("imm-i"), int64_t{3})),
            nullptr,
            nullptr,
            nullptr
          );
          return xa_air_uiv2_hoist_inv_cmp(
            iv,
            al_fx_add(i, int64_t{1}),
            n,
            pre_b,
            hbid,
            valtbl,
            idom,
            shl_by_p,
            al_tail(f3),
            al_cons(i3, al_cons(i2, adds)),
            al_put(hsub, ov, al_list(al_sym("var"), sn)),
            al_put(seen, ov, sn)
          );
        }
      }
    }
  }
}

/// Collect all `var` operands in `iv[i..n)` proven tag-0 via `(attr k0 "fix")` or `(attr k1 "fix")` in one O(H) pass.
[[nodiscard]] AlVal xa_air_uiv2_collect_fix_ops(std::vector<AlVal> iv, int64_t i, int64_t n, auto m) {
  if (i >= n) {
    return m;
  } else {
    const auto ins = al_vec_ref(iv, i);
    const auto as = xa_air_inst_args(ins);
    const auto at = xa_air_inst_attrs(ins);
    if (!(xa_list_len(as) == int64_t{2})) {
      return xa_air_uiv2_collect_fix_ops(iv, al_fx_add(i, int64_t{1}), n, m);
    } else {
      const auto a0 = al_nth(int64_t{0}, as);
      const auto a1 = al_nth(int64_t{1}, as);
      const auto m1 = [&]() -> AlVal {
        if (al_eq(xa_air_v_op_tag(a0), al_sym("var")) &&
          al_truthy(xa_air_v_attr_eq_p(at, "k0", "fix"))) {
          return al_put(m, xa_air_v_op_arg1(a0), true);
        } else {
          return m;
        }
      }();
      const auto m2 = [&]() -> AlVal {
        if (al_eq(xa_air_v_op_tag(a1), al_sym("var")) &&
          al_truthy(xa_air_v_attr_eq_p(at, "k1", "fix"))) {
          return al_put(m1, xa_air_v_op_arg1(a1), true);
        } else {
          return m1;
        }
      }();
      return xa_air_uiv2_collect_fix_ops(iv, al_fx_add(i, int64_t{1}), n, m2);
    }
  }
}

/// Count occurrences of each bound variable name in parallel `let` binding list `bnds` in O(N).
// !unique: m: !map, -> !map
[[nodiscard]] AlMap xa_o2_let_bnd_counts(auto bnds, AlMap m) {
  if (al_is_null(bnds)) {
    return m;
  } else {
    const auto b0 = al_head(bnds);
    if (al_is_null(al_is_pair(b0)) ||
      al_is_null(al_is_pair(al_tail(b0))) ||
      al_is_null(al_is_sym(xa_mac_bnd_var(b0)))) {
      return xa_o2_let_bnd_counts(al_tail(bnds), m);
    } else {
      const auto bnm = al_str(xa_mac_bnd_var(b0));
      const auto c = al_get(m, bnm);
      return xa_o2_let_bnd_counts(
        al_tail(bnds),
        al_put(m, bnm, al_if(al_is_null(c), [&]() { return int64_t{1}; }, [&]() { return al_fx_add(c, int64_t{1}); }))
      );
    }
  }
}

/// True when `nm` occurs more than once in `bcnt`, or occurs at all when `nm != self`.
// local
[[nodiscard]] AlVal xa_o2_let_other_in_bcnt_p(auto bcnt, auto self, auto nm) {
  const auto c = al_get(bcnt, nm);
  return al_and(
    (!al_is_null(c)),
    [&]() -> AlVal {
      return (al_equal(nm, self) ? (c > int64_t{1}) : true);
    }
  );
}

/// True when no watched variable in `ws` (other than `self`) is bound by the enclosing parallel `let` (`bcnt`).
// local
[[nodiscard]] AlVal xa_o2_let_watched_clean_p(auto ws, auto self, auto bcnt) {
  if (al_is_null(ws)) {
    return true;
  } else if (al_truthy(xa_o2_let_other_in_bcnt_p(bcnt, self, al_head(ws)))) {
    return nullptr;
  } else {
    return xa_o2_let_watched_clean_p(al_tail(ws), self, bcnt);
  }
}

/// Build forward list of booleans `spure[k]` (true when every binding RHS strictly after `k` is trap-free pure).
// local
[[nodiscard]] AlVal xa_o2_let_suffix_pure(auto rbnds, auto cur_pure, auto shad, auto acc) {
  if (al_is_null(rbnds)) {
    return acc;
  } else {
    const auto rhs = al_nth(int64_t{1}, al_head(rbnds));
    const auto p1 = al_and(cur_pure, [&]() -> AlVal { return xa_o2_trapfree_pure_p(rhs, shad); });
    return xa_o2_let_suffix_pure(al_tail(rbnds), p1, shad, al_cons(cur_pure, acc));
  }
}

/// Single-pass O(N) collector building `(avail . cpenv)` for parallel `let` top-down body copy-prop and CSE.
// local
[[nodiscard]] AlVal xa_o2_let_td_scan(auto bnds, auto sffi, auto cex, auto bcnt, auto avail, auto cpenv, auto mset, auto globs, auto shad, auto otenv, auto ctxinfo) {
  if (al_is_null(bnds)) {
    return al_cons(avail, cpenv);
  } else {
    const auto b = al_head(bnds);
    const auto bnm = al_str(xa_mac_bnd_var(b));
    const auto rhs = al_nth(int64_t{1}, b);
    const auto keep = al_or(
      al_is_pair(al_head(b)),
      [&]() -> AlVal {
        return xa_o2_let_other_in_bcnt_p(bcnt, bnm, bnm);
      }
    );
    const auto rnm = al_if(al_truthy(keep), [&]() { return nullptr; }, [&]() { return xa_o2_copy_prop_sym_name(rhs); });
    const auto cp_ok = al_and(
      al_is_null(keep),
      [&]() -> AlVal {
        return al_and(
          al_is_null(xa_o2_uniq_sym_p(rhs, ctxinfo)),
          [&]() -> AlVal {
            return al_and(
              al_is_null(xa_sb_has_p(bnm, mset)),
              [&]() -> AlVal {
                return al_and(
                  xa_o2_copy_prop_rhs_p(rhs, bnm, mset, globs, xa_sb_has_p("t", shad), shad),
                  [&]() -> AlVal {
                    return (al_is_null(rnm) || (!(al_truthy(xa_o2_let_other_in_bcnt_p(bcnt, bnm, rnm)))));
                  }
                );
              }
            );
          }
        );
      }
    );
    const auto cpenv1 = al_if(al_truthy(cp_ok), [&]() { return al_put(cpenv, bnm, std::vector<AlVal>{rhs, int64_t{0}, rnm, int64_t{0}}); }, [&]() { return cpenv; });
    const auto ck = al_if((al_truthy(keep) || al_truthy(cp_ok) || (al_len(cex) == int64_t{0})), [&]() { return nullptr; }, [&]() { return xa_o2_cse_flat_key(rhs); });
    const auto watched = [&]() -> AlVal {
      if (al_is_null(ck) ||
        (!(al_has(cex, ck))) ||
        al_has(avail, ck) ||
        al_equal(bnm, "nil") ||
        al_equal(bnm, "t") ||
        (!(al_is_null(xa_sb_has_p(bnm, mset)))) ||
        (!(al_is_null(xa_sb_get(al_string_downcase(bnm), globs))))) {
        return nullptr;
      } else {
        const auto opname = al_str(al_head(rhs));
        const auto args = al_tail(rhs);
        const auto argc = xa_list_len(args);
        if (al_equal(opname, bnm) ||
          al_is_null(xa_o2_cse_op_ok_p(opname, args, argc, shad, otenv, mset, ctxinfo)) ||
          ((!al_is_null(ctxinfo)) &&
            (!(al_is_null(xa_sb_get_val(opname, al_nth(int64_t{1}, ctxinfo))))) &&
            (al_is_null(sffi) || al_truthy(al_head(sffi))))) {
          return nullptr;
        } else {
          const auto ai = xa_o2_cse_args_info(args, bnm, otenv, shad, mset, globs, al_list(bnm, opname));
          if ((!al_is_null(ai)) && al_truthy(xa_o2_let_watched_clean_p(al_tail(ai), bnm, bcnt))) {
            return al_tail(ai);
          } else {
            return nullptr;
          }
        }
      }
    }();
    return xa_o2_let_td_scan(
      al_tail(bnds),
      al_if(al_is_null(sffi), [&]() { return nullptr; }, [&]() { return al_tail(sffi); }),
      cex,
      bcnt,
      al_if(al_is_null(watched), [&]() { return avail; }, [&]() { return al_put(avail, ck, al_list(bnm, rhs, xa_o2_cse_td_snap(watched, AlMap{}, nullptr))); }),
      cpenv1,
      mset,
      globs,
      shad,
      otenv,
      ctxinfo
    );
  }
}

/// Explicit-stack symbol collector building an O(1)-lookup `!map` of all existing symbols in scope for batch SRA.
// local
[[nodiscard]] AlVal xa_o2_sra_used_map_loop(auto stk, auto acc) {
  if (al_is_null(stk)) {
    return acc;
  } else {
    const auto x = al_head(stk);
    const auto rem = al_tail(stk);
    if (al_is_sym(x)) {
      return xa_o2_sra_used_map_loop(rem, al_put(acc, al_str(x), true));
    } else if (al_is_pair(x)) {
      return xa_o2_sra_used_map_loop(al_cons(al_head(x), al_cons(al_tail(x), rem)), acc);
    } else {
      return xa_o2_sra_used_map_loop(rem, acc);
    }
  }
}

/// Allocates a fresh `__sra_<ctr>` temporary symbol disjoint from `used` (`!map`), `eshad`, `funs`, and `globs`.
// local
[[nodiscard]] AlVal xa_o2_sra_fresh_sym_m(int64_t ctr, auto used, auto eshad, auto funs, auto globs) {
  const auto nm = al_cat("__sra_", al_str(ctr));
  if (al_has(used, nm) ||
    (!(al_is_null(xa_sb_has_p(nm, eshad)))) ||
    (!(al_is_null(xa_sb_get(nm, funs)))) ||
    (!(al_is_null(xa_sb_get(nm, globs)))) ||
    (!(al_is_null(xa_sb_get(al_string_downcase(nm), globs))))) {
    return xa_o2_sra_fresh_sym_m(al_fx_add(ctr, int64_t{1}), used, eshad, funs, globs);
  } else {
    return al_cons(al_sym(nm), al_cons(al_fx_add(ctr, int64_t{1}), al_put(used, nm, true)));
  }
}

/// Allocates one `__sra_<n>` binding per element in `elems`, threading `(ctr, used)` monotonically in O(1) amortized.
// local
[[nodiscard]] AlVal xa_o2_sra_mk_syms_m(auto elems, int64_t ctr, auto used, auto eshad, auto funs, auto globs, auto syms_acc, auto rev_bnds) {
  if (al_is_null(elems)) {
    return al_list(al_reverse(syms_acc), rev_bnds, ctr, used);
  } else {
    const auto fr = xa_o2_sra_fresh_sym_m(ctr, used, eshad, funs, globs);
    const auto s = al_head(fr);
    const auto nctr = al_head(al_tail(fr));
    const auto nused = al_tail(al_tail(fr));
    return xa_o2_sra_mk_syms_m(
      al_tail(elems),
      nctr,
      nused,
      eshad,
      funs,
      globs,
      al_cons(s, syms_acc),
      al_cons(al_list(s, al_head(elems)), rev_bnds)
    );
  }
}

/// Single-pass O(|body|) non-escape validator for all parallel-`let` SRA candidates in `cands` (`vname -> spec`).
// local
[[nodiscard]] AlVal xa_o2_sra_batch_check(auto stk, auto cands) {
  if (al_is_null(stk) || (al_len(cands) == int64_t{0})) {
    return cands;
  } else {
    const auto it = al_head(stk);
    const auto rem = al_tail(stk);
    const auto expr = al_nth(int64_t{0}, it);
    const auto imm = al_nth(int64_t{1}, it);
    const auto op = al_nth(int64_t{2}, it);
    const auto in_lam = al_nth(int64_t{3}, it);
    if (al_is_sym(expr)) {
      const auto nm = al_str(expr);
      return xa_o2_sra_batch_check(
        rem,
        al_if((al_has(cands, nm) && al_is_null(xa_sb_has_p(nm, imm))), [&]() { return al_del(cands, nm); }, [&]() { return cands; })
      );
    } else if (al_is_null(al_is_pair(expr))) {
      return xa_o2_sra_batch_check(rem, cands);
    } else {
      const auto hd = al_head(expr);
      const auto args = al_tail(expr);
      if (al_is_null(al_is_sym(hd))) {
        return xa_o2_sra_batch_check(xa_o2_tf_push_xs(expr, imm, op, in_lam, rem), cands);
      } else {
        const auto hn = al_str(hd);
        if (al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit")) {
          return xa_o2_sra_batch_check(rem, cands);
        } else if (al_has(cands, hn) && al_is_null(xa_sb_has_p(hn, imm))) {
          return xa_o2_sra_batch_check(xa_o2_tf_push_xs(args, imm, op, in_lam, rem), al_del(cands, hn));
        } else if (al_equal(hn, "lambda")) {
          if (al_is_null(al_is_pair(args)) || al_is_null(xa_o2_sc_all_syms_p(al_head(args)))) {
            return AlMap{};
          } else {
            const auto nimm = xa_sym_set_add_list(al_head(args), imm);
            const auto nop = xa_sym_set_add_list(al_head(args), op);
            return xa_o2_sra_batch_check(xa_o2_tf_push_xs(al_tail(args), nimm, nop, true, rem), cands);
          }
        } else if (al_equal(hn, "let")) {
          if (al_is_null(al_is_pair(args)) ||
            al_is_null(al_is_pair(al_tail(args))) ||
            al_is_null(xa_o2_sc_let_bnds_ok_p(al_head(args)))) {
            return AlMap{};
          } else {
            const auto bnds = al_head(args);
            const auto bnames = xa_cap_let_names(bnds, nullptr);
            const auto nimm = xa_sym_set_add_list(bnames, imm);
            const auto nop = xa_sym_set_add_list(bnames, op);
            const auto s1 = xa_o2_tf_push_xs(al_tail(args), nimm, nop, in_lam, rem);
            return xa_o2_sra_batch_check(
              xa_o2_tf_push_xs(xa_o2_collect_rhss(bnds, nullptr), imm, op, in_lam, s1),
              cands
            );
          }
        } else if (al_equal(hn, "let*")) {
          if (al_is_null(al_is_pair(args)) || al_is_null(al_is_pair(al_tail(args)))) {
            return AlMap{};
          } else {
            const auto lr = xa_o2_sra_letstar_chk(al_head(args), al_tail(args), imm, op, in_lam, rem);
            if (al_is_null(lr)) {
              return AlMap{};
            } else {
              return xa_o2_sra_batch_check(al_tail(lr), cands);
            }
          }
        } else if (al_equal(hn, "mv-let")) {
          if (al_is_null(al_is_pair(args)) ||
            al_is_null(al_is_pair(al_tail(args))) ||
            al_is_null(al_is_pair(al_tail(al_tail(args)))) ||
            al_is_null(xa_o2_sc_all_syms_p(al_head(args)))) {
            return AlMap{};
          } else {
            const auto nimm = xa_sym_set_add_list(al_head(args), imm);
            const auto nop = xa_sym_set_add_list(al_head(args), op);
            const auto s1 = xa_o2_tf_push_xs(al_tail(al_tail(args)), nimm, nop, in_lam, rem);
            return xa_o2_sra_batch_check(
              al_cons(al_list(al_nth(int64_t{1}, args), imm, op, in_lam), s1),
              cands
            );
          }
        } else if (al_equal(hn, "cond")) {
          return xa_o2_sra_batch_check(xa_o2_sra_push_cond_chk(args, imm, op, in_lam, rem), cands);
        } else if (al_equal(hn, "case")) {
          if (al_is_null(al_is_pair(args)) || al_is_null(al_is_pair(al_tail(args)))) {
            return AlMap{};
          } else {
            return xa_o2_sra_batch_check(
              al_cons(al_list(al_head(args), imm, op, in_lam), xa_o2_sra_push_case_chk(al_tail(args), imm, op, in_lam, rem)),
              cands
            );
          }
        } else if (al_equal(hn, "__xa_setq")) {
          if (al_is_null(al_is_pair(args)) ||
            al_is_null(al_is_sym(al_head(args))) ||
            al_is_null(al_is_pair(al_tail(args)))) {
            return AlMap{};
          } else {
            const auto sn = al_str(al_head(args));
            const auto c1 = al_if((al_has(cands, sn) && al_is_null(xa_sb_has_p(sn, imm))), [&]() { return al_del(cands, sn); }, [&]() { return cands; });
            return xa_o2_sra_batch_check(xa_o2_tf_push_xs(al_tail(args), imm, op, in_lam, rem), c1);
          }
        } else {
          const auto argc = xa_list_len(args);
          const auto a0 = al_if(al_is_pair(args), [&]() { return al_head(args); }, [&]() { return nullptr; });
          const auto a0n = al_if(al_is_sym(a0), [&]() { return al_str(a0); }, [&]() { return nullptr; });
          const auto sp = al_if(((!al_is_null(a0n)) && al_is_null(in_lam) && al_is_null(xa_sb_has_p(a0n, imm))), [&]() { return al_get(cands, a0n); }, [&]() { return nullptr; });
          if ((!al_is_null(sp)) && al_equal(hn, "if") && ((argc == int64_t{2}) || (argc == int64_t{3}))) {
            return xa_o2_sra_batch_check(xa_o2_tf_push_xs(al_tail(args), imm, op, in_lam, rem), cands);
          } else if ((!al_is_null(sp)) &&
            al_is_null(xa_o2_shadowed_p(hn, op)) &&
            al_truthy(xa_o2_sra_valid_read_p(
              al_nth(int64_t{0}, sp),
              al_nth(int64_t{1}, sp),
              al_nth(int64_t{2}, sp),
              al_nth(int64_t{2}, sp),
              hn,
              args,
              argc
            ))) {
            return xa_o2_sra_batch_check(rem, cands);
          } else {
            return xa_o2_sra_batch_check(xa_o2_tf_push_xs(args, imm, op, in_lam, rem), cands);
          }
        }
      }
    }
  }
}

/// Explicit-stack list driver for single-pass batch SRA rewriting across `sra-env` (`vname -> (kind minidx nlen syms)`).
// local
[[nodiscard]] AlVal xa_o2_sra_batch_rw_list(auto xs, auto imm, auto op, auto kstk, auto sra_env) {
  if (al_is_null(xs)) {
    return xa_o2_sra_batch_rw_cont(nullptr, kstk, sra_env);
  } else {
    return xa_o2_sra_batch_rw_eval(
      al_head(xs),
      imm,
      op,
      al_cons(al_list(int64_t{0}, nullptr, al_tail(xs), imm, op), kstk),
      sra_env
    );
  }
}

/// Explicit-stack batch SRA rewriter processing `case` clause bodies.
// local
[[nodiscard]] AlVal xa_o2_sra_batch_rw_clauses(auto cls, auto imm, auto op, auto kstk, auto sra_env) {
  if (al_is_null(cls)) {
    return xa_o2_sra_batch_rw_cont(nullptr, kstk, sra_env);
  } else {
    const auto cl0 = al_head(cls);
    return xa_o2_sra_batch_rw_list(
      al_tail(cl0),
      imm,
      op,
      al_cons(al_list(int64_t{4}, nullptr, al_tail(cls), al_head(cl0), imm, op), kstk),
      sra_env
    );
  }
}

/// Explicit-stack batch SRA rewriter threading shadow sets across `let*` bindings and body.
// local
[[nodiscard]] AlVal xa_o2_sra_batch_rw_letstar(auto bnds, auto body, auto imm, auto op, auto kstk, auto sra_env) {
  if (al_is_null(bnds)) {
    return xa_o2_sra_batch_rw_list(
      body,
      imm,
      op,
      al_cons(al_list(int64_t{1}, al_list(al_sym("let*"), nullptr)), kstk),
      sra_env
    );
  } else {
    const auto b0 = al_head(bnds);
    return xa_o2_sra_batch_rw_eval(
      al_nth(int64_t{1}, b0),
      imm,
      op,
      al_cons(al_list(
        int64_t{2},
        al_sym("let*"),
        nullptr,
        al_tail(bnds),
        body,
        al_head(b0),
        imm,
        op,
        true
      ), kstk),
      sra_env
    );
  }
}

/// Single-pass O(|body|) batch SRA AST rewriter replacing field reads and `(if v ...)` tests for all `sra-env` vars.
// local
[[nodiscard]] AlVal xa_o2_sra_batch_rw_eval(auto expr, auto imm, auto op, auto kstk, auto sra_env) {
  if (al_is_null(al_is_pair(expr))) {
    return xa_o2_sra_batch_rw_cont(expr, kstk, sra_env);
  } else {
    const auto hd = al_head(expr);
    const auto args = al_tail(expr);
    if (al_is_null(al_is_sym(hd))) {
      return xa_o2_sra_batch_rw_list(expr, imm, op, kstk, sra_env);
    } else {
      const auto hn = al_str(hd);
      if (al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit")) {
        return xa_o2_sra_batch_rw_cont(expr, kstk, sra_env);
      } else {
        const auto argc = xa_list_len(args);
        const auto a0 = al_if(al_is_pair(args), [&]() { return al_head(args); }, [&]() { return nullptr; });
        const auto a0n = al_if(al_is_sym(a0), [&]() { return al_str(a0); }, [&]() { return nullptr; });
        const auto ent = al_if(((!al_is_null(a0n)) && al_is_null(xa_sb_has_p(a0n, imm))), [&]() { return al_get(sra_env, a0n); }, [&]() { return nullptr; });
        if ((!al_is_null(ent)) &&
          al_is_null(xa_o2_shadowed_p(hn, op)) &&
          al_truthy(xa_o2_sra_valid_read_p(
            al_nth(int64_t{0}, ent),
            al_nth(int64_t{1}, ent),
            al_nth(int64_t{2}, ent),
            al_nth(int64_t{2}, ent),
            hn,
            args,
            argc
          ))) {
          return xa_o2_sra_batch_rw_cont(
            xa_o2_sra_repl_val(
              hn,
              args,
              al_nth(int64_t{0}, ent),
              al_nth(int64_t{2}, ent),
              al_nth(int64_t{3}, ent)
            ),
            kstk,
            sra_env
          );
        } else if ((!al_is_null(ent)) && al_equal(hn, "if") && ((argc == int64_t{2}) || (argc == int64_t{3}))) {
          return xa_o2_sra_batch_rw_list(
            al_tail(args),
            imm,
            op,
            al_cons(al_list(int64_t{1}, al_list(al_sym("if"), al_list(al_sym("quote"), true))), kstk),
            sra_env
          );
        } else if (al_equal(hn, "let")) {
          const auto bnds = al_head(args);
          if (al_is_null(bnds)) {
            return xa_o2_sra_batch_rw_list(
              al_tail(args),
              imm,
              op,
              al_cons(al_list(int64_t{1}, al_list(hd, nullptr)), kstk),
              sra_env
            );
          } else {
            const auto b0 = al_head(bnds);
            return xa_o2_sra_batch_rw_eval(
              al_nth(int64_t{1}, b0),
              imm,
              op,
              al_cons(al_list(
                int64_t{2},
                hd,
                nullptr,
                al_tail(bnds),
                al_tail(args),
                al_head(b0),
                imm,
                op,
                nullptr
              ), kstk),
              sra_env
            );
          }
        } else if (al_equal(hn, "let*")) {
          return xa_o2_sra_batch_rw_letstar(al_head(args), al_tail(args), imm, op, kstk, sra_env);
        } else if (al_equal(hn, "cond")) {
          if (al_is_null(args)) {
            return xa_o2_sra_batch_rw_cont(al_list(hd), kstk, sra_env);
          } else {
            return xa_o2_sra_batch_rw_list(
              al_head(args),
              imm,
              op,
              al_cons(al_list(int64_t{3}, nullptr, al_tail(args), imm, op), al_cons(al_list(int64_t{1}, al_list(hd)), kstk)),
              sra_env
            );
          }
        } else if (al_equal(hn, "case")) {
          return xa_o2_sra_batch_rw_eval(
            al_head(args),
            imm,
            op,
            al_cons(al_list(int64_t{5}, hd, al_tail(args), imm, op), kstk),
            sra_env
          );
        } else if (al_equal(hn, "mv-let")) {
          const auto vars = al_head(args);
          const auto nimm = xa_sym_set_add_list(vars, imm);
          const auto nop = xa_sym_set_add_list(vars, op);
          return xa_o2_sra_batch_rw_eval(
            al_nth(int64_t{1}, args),
            imm,
            op,
            al_cons(al_list(int64_t{8}, vars, al_tail(al_tail(args)), nimm, nop), kstk),
            sra_env
          );
        } else if (al_equal(hn, "lambda")) {
          const auto nimm = xa_sym_set_add_list(al_head(args), imm);
          const auto nop = xa_sym_set_add_list(al_head(args), op);
          return xa_o2_sra_batch_rw_list(
            al_tail(args),
            nimm,
            nop,
            al_cons(al_list(int64_t{1}, al_list(hd, al_head(args))), kstk),
            sra_env
          );
        } else if (al_equal(hn, "__xa_setq")) {
          return xa_o2_sra_batch_rw_list(
            al_tail(args),
            imm,
            op,
            al_cons(al_list(int64_t{1}, al_list(hd, al_head(args))), kstk),
            sra_env
          );
        } else {
          return xa_o2_sra_batch_rw_list(
            args,
            imm,
            op,
            al_cons(al_list(int64_t{1}, al_list(hd)), kstk),
            sra_env
          );
        }
      }
    }
  }
}

/// Continuation handler for `xa-o2-sra-batch-rw-eval` rebuilding rewritten forms after batch scalar replacement.
// local
[[nodiscard]] AlVal xa_o2_sra_batch_rw_cont(auto val, auto kstk, auto sra_env) {
  if (al_is_null(kstk)) {
    return val;
  } else {
    const auto fr = al_head(kstk);
    const auto rem = al_tail(kstk);
    const auto fk = al_head(fr);
    if (fk == int64_t{0}) {
      const auto ndone = al_cons(val, al_nth(int64_t{1}, fr));
      const auto todo = al_nth(int64_t{2}, fr);
      if (al_is_null(todo)) {
        return xa_o2_sra_batch_rw_cont(al_reverse(ndone), rem, sra_env);
      } else {
        return xa_o2_sra_batch_rw_eval(
          al_head(todo),
          al_nth(int64_t{3}, fr),
          al_nth(int64_t{4}, fr),
          al_cons(al_list(
            int64_t{0},
            ndone,
            al_tail(todo),
            al_nth(int64_t{3}, fr),
            al_nth(int64_t{4}, fr)
          ), rem),
          sra_env
        );
      }
    } else if (fk == int64_t{1}) {
      return xa_o2_sra_batch_rw_cont(xa_append_fast(al_nth(int64_t{1}, fr), val), rem, sra_env);
    } else if (fk == int64_t{2}) {
      const auto hd = al_nth(int64_t{1}, fr);
      const auto vsym = al_nth(int64_t{5}, fr);
      const auto ndone = al_cons(al_list(vsym, val), al_nth(int64_t{2}, fr));
      const auto btodo = al_nth(int64_t{3}, fr);
      const auto body = al_nth(int64_t{4}, fr);
      const auto cimm = al_nth(int64_t{6}, fr);
      const auto cop = al_nth(int64_t{7}, fr);
      const auto isstar = al_nth(int64_t{8}, fr);
      const auto bnm = al_str(xa_mac_bnd_var(al_list(vsym, nullptr)));
      const auto nimm = al_if(al_truthy(isstar), [&]() { return xa_avl_put(bnm, true, cimm); }, [&]() { return cimm; });
      const auto nop = al_if(al_truthy(isstar), [&]() { return xa_avl_put(bnm, true, cop); }, [&]() { return cop; });
      if (al_is_null(btodo)) {
        const auto rbnds = al_reverse(ndone);
        const auto bnames = xa_cap_let_names(rbnds, nullptr);
        const auto fimm = al_if(al_truthy(isstar), [&]() { return nimm; }, [&]() { return xa_sym_set_add_list(bnames, cimm); });
        const auto fop = al_if(al_truthy(isstar), [&]() { return nop; }, [&]() { return xa_sym_set_add_list(bnames, cop); });
        return xa_o2_sra_batch_rw_list(
          body,
          fimm,
          fop,
          al_cons(al_list(int64_t{1}, al_list(hd, rbnds)), rem),
          sra_env
        );
      } else {
        const auto bn = al_head(btodo);
        return xa_o2_sra_batch_rw_eval(
          al_nth(int64_t{1}, bn),
          nimm,
          nop,
          al_cons(al_list(int64_t{2}, hd, ndone, al_tail(btodo), body, al_head(bn), nimm, nop, isstar), rem),
          sra_env
        );
      }
    } else if (fk == int64_t{3}) {
      const auto ndone = al_cons(val, al_nth(int64_t{1}, fr));
      const auto todo = al_nth(int64_t{2}, fr);
      if (al_is_null(todo)) {
        return xa_o2_sra_batch_rw_cont(al_reverse(ndone), rem, sra_env);
      } else {
        return xa_o2_sra_batch_rw_list(
          al_head(todo),
          al_nth(int64_t{3}, fr),
          al_nth(int64_t{4}, fr),
          al_cons(al_list(
            int64_t{3},
            ndone,
            al_tail(todo),
            al_nth(int64_t{3}, fr),
            al_nth(int64_t{4}, fr)
          ), rem),
          sra_env
        );
      }
    } else if (fk == int64_t{4}) {
      const auto ndone = al_cons(al_cons(al_nth(int64_t{3}, fr), val), al_nth(int64_t{1}, fr));
      const auto todo = al_nth(int64_t{2}, fr);
      if (al_is_null(todo)) {
        return xa_o2_sra_batch_rw_cont(al_reverse(ndone), rem, sra_env);
      } else {
        const auto nxt = al_head(todo);
        return xa_o2_sra_batch_rw_list(
          al_tail(nxt),
          al_nth(int64_t{4}, fr),
          al_nth(int64_t{5}, fr),
          al_cons(al_list(
            int64_t{4},
            ndone,
            al_tail(todo),
            al_head(nxt),
            al_nth(int64_t{4}, fr),
            al_nth(int64_t{5}, fr)
          ), rem),
          sra_env
        );
      }
    } else if (fk == int64_t{5}) {
      return xa_o2_sra_batch_rw_clauses(
        al_nth(int64_t{2}, fr),
        al_nth(int64_t{3}, fr),
        al_nth(int64_t{4}, fr),
        al_cons(al_list(int64_t{1}, al_list(al_nth(int64_t{1}, fr), val)), rem),
        sra_env
      );
    } else {
      return xa_o2_sra_batch_rw_list(
        al_nth(int64_t{2}, fr),
        al_nth(int64_t{3}, fr),
        al_nth(int64_t{4}, fr),
        al_cons(al_list(int64_t{1}, al_list(al_sym("mv-let"), al_nth(int64_t{1}, fr), val)), rem),
        sra_env
      );
    }
  }
}

/// Single-pass O(N) pre-filter: drops unused trap-free pure/copy-prop bindings BEFORE SRA and collects SRA candidates.
// local
[[nodiscard]] AlVal xa_o2_let_filter_cands(auto bnds, auto bcnt, auto fvs, auto mset, auto globs, auto shad, auto otenv, auto osf, auto ctxinfo, auto kept, auto live_cands, auto dead_sra) {
  if (al_is_null(bnds)) {
    return al_list(al_reverse(kept), live_cands, dead_sra);
  } else {
    const auto b = al_head(bnds);
    const auto vname = al_str(xa_mac_bnd_var(b));
    const auto rhs = al_nth(int64_t{1}, b);
    const auto keep = al_or(
      al_is_pair(al_head(b)),
      [&]() -> AlVal {
        return xa_o2_let_other_in_bcnt_p(bcnt, vname, vname);
      }
    );
    const auto used_p = al_has(fvs, vname);
    const auto mut_p = (!(al_is_null(xa_sb_has_p(vname, mset))));
    const auto rnm = al_if((al_truthy(keep) || al_truthy(used_p) || al_truthy(mut_p)), [&]() { return nullptr; }, [&]() { return xa_o2_copy_prop_sym_name(rhs); });
    const auto dead_pure = al_and(
      al_is_null(keep),
      [&]() -> AlVal {
        return al_and(
          (!al_truthy(used_p)),
          [&]() -> AlVal {
            return al_and(
              (!al_truthy(mut_p)),
              [&]() -> AlVal {
                return al_or(
                  al_and(
                    al_is_null(xa_o2_uniq_sym_p(rhs, ctxinfo)),
                    [&]() -> AlVal {
                      return al_and(
                        xa_o2_copy_prop_rhs_p(rhs, vname, mset, globs, xa_sb_has_p("t", shad), shad),
                        [&]() -> AlVal {
                          return (al_is_null(rnm) || (!(al_truthy(xa_o2_let_other_in_bcnt_p(bcnt, vname, rnm)))));
                        }
                      );
                    }
                  ),
                  [&]() -> AlVal {
                    return xa_o2_tf_pure_in_p(rhs, shad, otenv, osf, mset, ctxinfo);
                  }
                );
              }
            );
          }
        );
      }
    );
    if (al_truthy(dead_pure)) {
      return xa_o2_let_filter_cands(
        al_tail(bnds),
        bcnt,
        fvs,
        mset,
        globs,
        shad,
        otenv,
        osf,
        ctxinfo,
        kept,
        live_cands,
        dead_sra
      );
    } else {
      const auto sp = al_if((al_truthy(keep) || al_truthy(mut_p)), [&]() { return nullptr; }, [&]() { return xa_o2_sra_rhs_spec(rhs, shad, otenv, mset, ctxinfo); });
      if (al_is_null(sp)) {
        return xa_o2_let_filter_cands(
          al_tail(bnds),
          bcnt,
          fvs,
          mset,
          globs,
          shad,
          otenv,
          osf,
          ctxinfo,
          al_cons(b, kept),
          live_cands,
          dead_sra
        );
      } else if (al_truthy(used_p)) {
        return xa_o2_let_filter_cands(
          al_tail(bnds),
          bcnt,
          fvs,
          mset,
          globs,
          shad,
          otenv,
          osf,
          ctxinfo,
          al_cons(b, kept),
          al_put(live_cands, vname, sp),
          dead_sra
        );
      } else {
        return xa_o2_let_filter_cands(
          al_tail(bnds),
          bcnt,
          fvs,
          mset,
          globs,
          shad,
          otenv,
          osf,
          ctxinfo,
          al_cons(b, kept),
          live_cands,
          al_put(dead_sra, vname, sp)
        );
      }
    }
  }
}

/// Single-pass O(N) binder expansion replacing approved SRA candidates with monotonically fresh `__sra_*` bindings.
// local
[[nodiscard]] AlVal xa_o2_let_expand_sra(auto bnds, auto ok_live, auto dead_sra, int64_t ctr, auto used, auto bshad, auto funs, auto globs, auto sra_env, auto kept) {
  if (al_is_null(bnds)) {
    return al_cons(al_reverse(kept), sra_env);
  } else {
    const auto b = al_head(bnds);
    const auto vname = al_str(xa_mac_bnd_var(b));
    const auto lsp = al_get(ok_live, vname);
    const auto dsp = al_if(al_is_null(lsp), [&]() { return al_get(dead_sra, vname); }, [&]() { return nullptr; });
    const auto sp = al_if((!al_is_null(lsp)), [&]() { return lsp; }, [&]() { return dsp; });
    if (al_is_null(sp)) {
      return xa_o2_let_expand_sra(
        al_tail(bnds),
        ok_live,
        dead_sra,
        ctr,
        used,
        bshad,
        funs,
        globs,
        sra_env,
        al_cons(b, kept)
      );
    } else {
      const auto mk = xa_o2_sra_mk_syms_m(
        al_nth(int64_t{3}, sp),
        ctr,
        used,
        bshad,
        funs,
        globs,
        nullptr,
        nullptr
      );
      const auto syms = al_nth(int64_t{0}, mk);
      const auto rev_bnds = al_nth(int64_t{1}, mk);
      const auto nctr = al_nth(int64_t{2}, mk);
      const auto nused = al_nth(int64_t{3}, mk);
      const auto env1 = al_if(al_is_null(lsp), [&]() { return sra_env; }, [&]() { return al_put(sra_env, vname, al_list(al_nth(int64_t{0}, sp), al_nth(int64_t{1}, sp), al_nth(int64_t{2}, sp), syms)); });
      return xa_o2_let_expand_sra(
        al_tail(bnds),
        ok_live,
        dead_sra,
        nctr,
        nused,
        bshad,
        funs,
        globs,
        env1,
        xa_append_fast(rev_bnds, kept)
      );
    }
  }
}

/// O(N + |body|) pre-DCE + batched parallel-`let` SRA driver reusing one occupied-name `!map` and monotonic counter.
// local
[[nodiscard]] AlVal xa_o2_let_pre_dce_sra(auto bnds, auto bcnt, auto fvs, auto mset, auto globs, auto shad, auto bshad, auto otenv, auto osf, auto ctxinfo, auto body) {
  const auto fl = xa_o2_let_filter_cands(
    bnds,
    bcnt,
    fvs,
    mset,
    globs,
    shad,
    otenv,
    osf,
    ctxinfo,
    nullptr,
    AlMap{},
    AlMap{}
  );
  const auto kbnds = al_nth(int64_t{0}, fl);
  const auto live_cands = al_nth(int64_t{1}, fl);
  const auto dead_sra = al_nth(int64_t{2}, fl);
  if ((al_len(live_cands) == int64_t{0}) && (al_len(dead_sra) == int64_t{0})) {
    return al_list(kbnds, body, nullptr);
  } else {
    const auto ok_live = [&]() -> AlVal {
      if (al_len(live_cands) == int64_t{0}) {
        return AlMap{};
      } else {
        return xa_o2_sra_batch_check(
          xa_o2_tf_push_xs(body, nullptr, bshad, nullptr, nullptr),
          live_cands
        );
      }
    }();
    if ((al_len(ok_live) == int64_t{0}) && (al_len(dead_sra) == int64_t{0})) {
      return al_list(kbnds, body, nullptr);
    } else {
      const auto used = xa_o2_sra_used_map_loop(al_list(body, bnds), AlMap{});
      const auto funs = al_if(al_is_null(ctxinfo), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{1}, ctxinfo); });
      const auto ex = xa_o2_let_expand_sra(
        kbnds,
        ok_live,
        dead_sra,
        int64_t{0},
        used,
        bshad,
        funs,
        globs,
        AlMap{},
        nullptr
      );
      const auto nbnds = al_head(ex);
      const auto sra_env = al_tail(ex);
      const auto nbody = al_if((al_len(sra_env) == int64_t{0}), [&]() { return body; }, [&]() { return xa_o2_sra_batch_rw_list(body, nullptr, bshad, nullptr, sra_env); });
      return al_list(nbnds, nbody, true);
    }
  }
}

/// O(N) binding-level simplification loop for large parallel `let` blocks using pre-DCE, incremental `fvs`/`cex`/`bcnt`/`spure`,
/// and a constant budget `fb-rem` on per-binding body-scanning fallbacks (slice-sinking, fallback copy-prop, fallback CSE).
// local
[[nodiscard]] AlVal xa_o2_simplify_let_fast_loop(auto bnds, auto allb, int64_t idx, auto spure, auto body, auto bcnt, auto fvs, auto cex, int64_t fb_rem, auto mset, auto globs, auto shad, auto bshad, auto otenv, auto osf, auto ctxinfo, auto kept) {
  if (al_is_null(bnds)) {
    const auto rk = al_reverse(kept);
    if (al_is_null(rk)) {
      return xa_mac_mk_progn(body);
    } else {
      return al_cons(al_sym("let"), al_cons(rk, body));
    }
  } else {
    const auto b = al_head(bnds);
    const auto vname = al_str(xa_mac_bnd_var(b));
    const auto rhs = al_nth(int64_t{1}, b);
    const auto keep = al_or(
      al_is_pair(al_head(b)),
      [&]() -> AlVal {
        return xa_o2_let_other_in_bcnt_p(bcnt, vname, vname);
      }
    );
    const auto used_p = al_has(fvs, vname);
    const auto rnm = al_if(al_truthy(keep), [&]() { return nullptr; }, [&]() { return xa_o2_copy_prop_sym_name(rhs); });
    const auto cp_ok = al_and(
      al_is_null(keep),
      [&]() -> AlVal {
        return al_and(
          al_is_null(xa_o2_uniq_sym_p(rhs, ctxinfo)),
          [&]() -> AlVal {
            return al_and(
              al_is_null(xa_sb_has_p(vname, mset)),
              [&]() -> AlVal {
                return al_and(
                  xa_o2_copy_prop_rhs_p(rhs, vname, mset, globs, xa_sb_has_p("t", shad), shad),
                  [&]() -> AlVal {
                    return (al_is_null(rnm) || (!(al_truthy(xa_o2_let_other_in_bcnt_p(bcnt, vname, rnm)))));
                  }
                );
              }
            );
          }
        );
      }
    );
    if (al_truthy(cp_ok) && (!al_truthy(used_p))) {
      return xa_o2_simplify_let_fast_loop(
        al_tail(bnds),
        allb,
        al_fx_add(idx, int64_t{1}),
        al_tail(spure),
        body,
        bcnt,
        fvs,
        cex,
        fb_rem,
        mset,
        globs,
        shad,
        bshad,
        otenv,
        osf,
        ctxinfo,
        kept
      );
    } else if (al_is_null(keep) &&
      (!al_truthy(used_p)) &&
      al_is_null(xa_sb_has_p(vname, mset)) &&
      al_truthy(xa_o2_tf_pure_in_p(rhs, shad, otenv, osf, mset, ctxinfo))) {
      return xa_o2_simplify_let_fast_loop(
        al_tail(bnds),
        allb,
        al_fx_add(idx, int64_t{1}),
        al_tail(spure),
        body,
        bcnt,
        fvs,
        cex,
        fb_rem,
        mset,
        globs,
        shad,
        bshad,
        otenv,
        osf,
        ctxinfo,
        kept
      );
    } else {
      const auto sl = al_if(((fb_rem > int64_t{0}) && al_is_null(keep) && al_truthy(al_head(spure))), [&]() { return xa_o2_slice_call_p(rhs); }, [&]() { return nullptr; });
      const auto try_sl = ((!al_is_null(sl)) &&
        (!(al_truthy(xa_o2_let_other_in_bcnt_p(bcnt, vname, xa_o2_imm_name(al_nth(int64_t{0}, sl)))))) &&
        (!(al_truthy(xa_o2_let_other_in_bcnt_p(bcnt, vname, xa_o2_imm_name(al_nth(int64_t{1}, sl)))))) &&
        (!(al_truthy(xa_o2_let_other_in_bcnt_p(bcnt, vname, xa_o2_imm_name(al_nth(int64_t{2}, sl)))))));
      const auto rw = al_if(al_truthy(try_sl), [&]() { return xa_o2_try_sink_slice(vname, rhs, body, mset, globs, shad, bshad); }, [&]() { return nullptr; });
      const auto fb1 = al_if(al_truthy(try_sl), [&]() { return al_fx_sub(fb_rem, int64_t{1}); }, [&]() { return fb_rem; });
      const auto try_cp = al_and(
        al_is_null(rw),
        [&]() -> AlVal {
          return al_and(
            (fb1 > int64_t{0}),
            [&]() -> AlVal {
              return al_and(cp_ok, [&]() -> AlVal { return used_p; });
            }
          );
        }
      );
      const auto cp = [&]() -> AlVal {
        if (al_truthy(try_cp)) {
          return xa_o2_try_copy_prop_let(
            vname,
            rhs,
            allb,
            idx,
            body,
            mset,
            globs,
            xa_sb_has_p("t", shad),
            shad
          );
        } else {
          return nullptr;
        }
      }();
      const auto fb2 = al_if(al_truthy(try_cp), [&]() { return al_fx_sub(fb1, int64_t{1}); }, [&]() { return fb1; });
      const auto ck = [&]() -> AlVal {
        if ((!al_is_null(rw)) ||
          (!al_is_null(cp)) ||
          al_truthy(cp_ok) ||
          al_truthy(keep) ||
          (fb2 <= int64_t{0})) {
          return nullptr;
        } else {
          return xa_o2_cse_flat_key(rhs);
        }
      }();
      const auto try_cse = ((!al_is_null(ck)) && al_has(cex, ck));
      const auto cse = [&]() -> AlVal {
        if (al_truthy(try_cse)) {
          return xa_o2_try_cse_in(
            vname,
            rhs,
            body,
            allb,
            idx,
            nullptr,
            shad,
            otenv,
            mset,
            globs,
            ctxinfo
          );
        } else {
          return nullptr;
        }
      }();
      const auto fb3 = al_if(al_truthy(try_cse), [&]() { return al_fx_sub(fb2, int64_t{1}); }, [&]() { return fb2; });
      if ((!al_is_null(rw)) || (!al_is_null(cp)) || (!al_is_null(cse))) {
        const auto nb = [&]() -> AlVal {
          if (!al_is_null(rw)) {
            return rw;
          } else if (!al_is_null(cp)) {
            return al_tail(cp);
          } else {
            return cse;
          }
        }();
        const auto nk = al_if((!al_is_null(cse)), [&]() { return al_cons(b, kept); }, [&]() { return kept; });
        return xa_o2_simplify_let_fast_loop(
          al_tail(bnds),
          allb,
          al_fx_add(idx, int64_t{1}),
          al_tail(spure),
          nb,
          bcnt,
          xa_o2_fv_add(xa_push_exprs_with(nullptr, nullptr, nb), AlMap{}),
          xa_o2_cex_scan(nb, AlMap{}, AlMap{}, nullptr),
          fb3,
          mset,
          globs,
          shad,
          bshad,
          otenv,
          osf,
          ctxinfo,
          nk
        );
      } else {
        return xa_o2_simplify_let_fast_loop(
          al_tail(bnds),
          allb,
          al_fx_add(idx, int64_t{1}),
          al_tail(spure),
          body,
          bcnt,
          fvs,
          cex,
          fb3,
          mset,
          globs,
          shad,
          bshad,
          otenv,
          osf,
          ctxinfo,
          al_cons(b, kept)
        );
      }
    }
  }
}

/// Single-pass O(N + |body|) top-down parallel-`let` copy-prop/CSE step returning `(body' fvs' cex' bcnt rbnds)`.
// local
[[nodiscard]] AlVal xa_o2_let_td_pass(auto bnds, auto body, auto mset, auto globs, auto shad, auto otenv, auto ctxinfo) {
  const auto bcnt = xa_o2_let_bnd_counts(bnds, {});
  const auto rbnds = al_reverse(bnds);
  const auto cex0 = xa_o2_cex_scan(body, AlMap{}, AlMap{}, nullptr);
  const auto funs = al_if(al_is_null(ctxinfo), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{1}, ctxinfo); });
  const auto sffi = [&]() -> AlVal {
    if ((al_len(cex0) > int64_t{0}) && (!al_is_null(funs))) {
      return xa_o2_letstar_suffix_ffi(
        rbnds,
        xa_o2_cse_scope_has_ffi_p(body, funs, ctxinfo),
        funs,
        ctxinfo,
        nullptr
      );
    } else {
      return nullptr;
    }
  }();
  const auto td = xa_o2_let_td_scan(
    bnds,
    sffi,
    cex0,
    bcnt,
    AlMap{},
    AlMap{},
    mset,
    globs,
    shad,
    otenv,
    ctxinfo
  );
  const auto avail = al_head(td);
  const auto cpenv = al_tail(td);
  const auto body1 = al_if(((al_len(avail) == int64_t{0}) && (al_len(cpenv) == int64_t{0})), [&]() { return body; }, [&]() { return xa_o2_cse_td_list(body, avail, cpenv, AlMap{}, nullptr); });
  const auto fvs1 = xa_o2_fv_add(xa_push_exprs_with(nullptr, nullptr, body1), AlMap{});
  const auto cex1 = al_if(al_eq(body1, body), [&]() { return cex0; }, [&]() { return xa_o2_cex_scan(body1, AlMap{}, AlMap{}, nullptr); });
  return al_list(body1, fvs1, cex1, bcnt, rbnds);
}

/// Fast O(N) `-O2` optimizer for large parallel `let` blocks (`>= 5` bindings): runs single-pass top-down copy-prop/CSE,
/// pre-DCE + batched O(N + |body|) SRA with one shared occupied-name set, post-SRA top-down copy-prop, and bounded fallback.
[[nodiscard]] AlVal xa_o2_simplify_let_fast(auto bnds, auto body, auto mset, auto globs, auto shad, auto bshad, auto otenv, auto osf, auto ctxinfo) {
  const auto p1 = xa_o2_let_td_pass(bnds, body, mset, globs, shad, otenv, ctxinfo);
  const auto body1 = al_nth(int64_t{0}, p1);
  const auto fvs1 = al_nth(int64_t{1}, p1);
  const auto cex1 = al_nth(int64_t{2}, p1);
  const auto bcnt1 = al_nth(int64_t{3}, p1);
  const auto sr = xa_o2_let_pre_dce_sra(
    bnds,
    bcnt1,
    fvs1,
    mset,
    globs,
    shad,
    bshad,
    otenv,
    osf,
    ctxinfo,
    body1
  );
  const auto bnds2 = al_nth(int64_t{0}, sr);
  const auto body2 = al_nth(int64_t{1}, sr);
  const auto sra_fired = al_nth(int64_t{2}, sr);
  if (al_is_null(bnds2)) {
    return xa_mac_mk_progn(body2);
  } else {
    const auto p2 = al_if(al_truthy(sra_fired), [&]() { return xa_o2_let_td_pass(bnds2, body2, mset, globs, shad, otenv, ctxinfo); }, [&]() { return al_list(body2, fvs1, cex1, bcnt1, al_reverse(bnds2)); });
    const auto spure = xa_o2_let_suffix_pure(al_nth(int64_t{4}, p2), true, shad, nullptr);
    return xa_o2_simplify_let_fast_loop(
      bnds2,
      bnds2,
      int64_t{0},
      spure,
      al_nth(int64_t{0}, p2),
      al_nth(int64_t{3}, p2),
      al_nth(int64_t{1}, p2),
      al_nth(int64_t{2}, p2),
      int64_t{16},
      mset,
      globs,
      shad,
      bshad,
      otenv,
      osf,
      ctxinfo,
      nullptr
    );
  }
}


// [Alien pure view (cpp) | 249 fns, 0 structs | 4 effectful]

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
    const double x = static_cast<double>(a), y = static_cast<double>(b);
    return ((x != x) && (y != y)) || x == y;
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
  else if constexpr (requires { c.is_str(); requires std::is_same_v<std::decay_t<decltype(c.sv)>, std::string>; }) return c.is_str() ? static_cast<int64_t>(c.sv.size()) : 0;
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
inline bool al_string_eq_at(const std::string& s, int64_t pos, const std::string& pat) {
  if (pos < 0 || static_cast<std::size_t>(pos) + pat.size() > s.size()) return false;
  return s.compare(static_cast<std::size_t>(pos), pat.size(), pat) == 0;
}
inline std::string al_read_file(const std::string&) { return {}; }
inline std::vector<std::string> al_sys_argv() { return {}; }
inline std::vector<AlVal> al_pmap(const AlVal&, const AlVal&) { return {}; }

[[nodiscard]] AlVal xa_be_x64_sh_path_body(auto iv, auto n, auto s);
[[nodiscard]] AlVal xa_be_x64_sh_dead_walk(auto iv, auto n, auto lbl_pos, auto kind, auto dst, auto call_arity_m, auto i, auto wl, AlMap seen, auto budget);
[[nodiscard]] AlVal xa_be_x64_sh_find_push(auto iv, auto i, auto lim);
[[nodiscard]] AlVal xa_be_x64_sh_hdr_written_p(auto iv, auto i, auto n);
[[nodiscard]] AlVal xa_be_x64_sh_cc_class(auto cc);
[[nodiscard]] AlVal xa_be_x64_sh_moves_safe_p(auto moves, auto safe_min);
[[nodiscard]] AlVal xa_be_x64_stub_hoist_run(auto ir, auto call_arity_m, auto safe_min);
[[nodiscard]] AlVal xa_be_x64_jrf_run_lbls(auto iv, auto j, auto acc);
[[nodiscard]] AlVal xa_be_x64_jrf_term_p(auto ins);
[[nodiscard]] AlVal xa_be_x64_jrf_label_facts(auto ls, auto pm, auto acc);
[[nodiscard]] AlVal xa_be_x64_jrf_any_bad_p(auto fs);
[[nodiscard]] AlVal xa_be_x64_join_reload_fwd(auto ir);
[[nodiscard]] AlVal xa_be_x64_rtc_ins3_p(auto ins, auto op, auto a, auto b);
[[nodiscard]] AlVal xa_be_x64_steady_prescan(auto xs, auto prev, auto stubs, auto jccs, auto flags);
[[nodiscard]] AlVal xa_be_x64_sh_rbp_escape_p(auto ins);
[[nodiscard]] AlVal xa_be_x64_rt_tailcall_any_p(auto xs);
[[nodiscard]] AlVal xa_be_x64_rt_tailcall(auto xs, auto acc);
[[nodiscard]] AlVal xa_be_x64_gs_reach_walk(auto iv, auto n, auto lbl_pos, auto i, auto wl, AlMap seen, auto budget);
[[nodiscard]] AlVal xa_be_x64_gs_flags_walk(auto iv, auto n, auto lbl_pos, auto i, auto wl, AlMap seen, auto budget);
[[nodiscard]] AlVal xa_be_x64_gs_local_clobber(auto iv, auto i, auto n, auto r11_done, auto fl_done, auto k);
[[nodiscard]] AlVal xa_be_x64_gs_has_push_p(auto xs);
[[nodiscard]] AlVal xa_be_x64_gs_push_rbp_p(auto ins);
[[nodiscard]] AlVal xa_be_x64_gs_fast_guard_p(auto a, auto b, auto c);
[[nodiscard]] AlVal xa_be_x64_gs_skip_lbls(auto iv, auto i, auto n);
[[nodiscard]] AlVal xa_be_x64_gs_traps_only_p(auto xs);
[[nodiscard]] AlVal xa_be_x64_fgs_trap_frame_p(auto xs);
[[nodiscard]] AlVal xa_be_x64_gs_sink_list(auto xs, auto dropped, auto acc);
[[nodiscard]] AlVal xa_be_x64_guard_sink_cfg(auto ir);
[[nodiscard]] AlVal xa_be_x64_nzc_insts_forms(auto insts, auto i, auto n, auto acc);
[[nodiscard]] AlVal xa_be_x64_nzc_defs_insts(auto insts, auto i, auto n, auto m);
[[nodiscard]] AlVal xa_be_x64_nzc_target(auto blks, auto j, auto n, auto sn, auto v, auto k, auto v_fix_p, auto res);
[[nodiscard]] AlVal xa_be_x64_nzc_insts_ctz_p(auto insts, auto i, auto n);
[[nodiscard]] AlMap xa_be_x64_pred_add(auto b, auto ss, AlMap acc);
[[nodiscard]] AlVal xa_be_x64_ft_align_loop(auto ord, auto prev, auto pc, auto align_m);
[[nodiscard]] AlVal xa_be_x64_gcd_skip_nils(auto xs, auto n, auto acc);
[[nodiscard]] AlVal xa_be_x64_gcd_noreturn_lbl_p(auto lbl);
[[nodiscard]] AlVal xa_be_x64_gcd(auto ir, auto fr, auto cmod_in, auto cmod_out, auto cold_first);
[[nodiscard]] AlVal xa_be_x64_gcd_cold_idx(auto xs, auto cold_spec, auto i);
[[nodiscard]] AlVal xa_be_x64_gcd_set_count(auto xs, auto k, auto c, auto acc);
[[nodiscard]] AlVal xa_be_x64_ipra_callees(auto funcs, auto leaf_m, auto m);
[[nodiscard]] AlVal xa_be_x64_ipra_callees_blks(auto blocks, auto i, auto n, auto leaf_m, auto m);
[[nodiscard]] AlVal xa_be_x64_ipra_callees_insts(auto insts, auto j, auto n, auto leaf_m, auto m);
[[nodiscard]] AlVal xa_cmod_map_p(auto m);
[[nodiscard]] AlVal xa_be_x64_ipra_leaf_set(auto funcs, auto nhr, auto m);
[[nodiscard]] AlVal xa_be_x64_ipra_int_tys_p(auto tys);
[[nodiscard]] AlVal xa_be_x64_ipra_int_params_p(auto ps);
[[nodiscard]] AlVal xa_be_x64_ipra_own_lbls(auto ir, auto m);
[[nodiscard]] AlVal xa_be_x64_ipra_put_lbls(auto ir, auto mask, auto m);
[[nodiscard]] AlVal xa_be_x64_ipra_ir_mask(auto ir, auto own, auto lbl_m, auto acc);
[[nodiscard]] AlVal xa_be_x64_ipra_apply_blks(auto blocks, auto i, auto n, auto mblks, auto ipra_m, auto valtbl);
[[nodiscard]] AlVal xa_be_x64_ipra_apply_insts(auto insts, auto j, auto n, auto minsts, auto ipra_m, auto valtbl);
[[nodiscard]] AlVal xa_be_x64_ipra_site_mask(auto ins, auto mi, auto ipra_m, auto valtbl);
[[nodiscard]] AlVal xa_be_x64_compile_fn_with_facts_ipra(auto air_l_fn, auto fn_lbl_map, auto data_map, auto cmod, auto fast_ra_p, auto check_p, auto target, auto sv_m, auto nogc_fns, auto nhr_ctx, auto ipra_m);
[[nodiscard]] AlVal xa_be_x64_map_or_nil(auto m);
[[nodiscard]] AlVal xa_be_x64_ra_remat_ipra(auto air_fn00, auto fast_ra_p, auto check_p, auto target, auto nogc_fns, auto ipra_m);
[[nodiscard]] AlVal xa_be_x64_ra_remat_core(auto air_fn00, auto fast_ra_p, auto check_p, auto target, auto nogc_fns, auto ipra_m);
[[nodiscard]] AlVal xa_be_x64_compile_fn_ra_sv_td_ipra(auto air_l_fn0, auto fn_lbl_map, auto data_map, auto cmod, auto fast_ra_p, auto check_p, auto target0, auto sv_m, auto td, auto nogc_fns, auto nhr_ctx, auto ipra_m);
[[nodiscard]] AlVal xa_be_x64_compile_fn_legalized(auto air_l_fn0, auto fn_lbl_map, auto data_map, auto cmod, auto fast_ra_p, auto check_p, auto target0, auto sv_m, auto td, auto nogc_fns, auto nhr_ctx, auto ipra_m);
[[nodiscard]] AlVal xa_be_x64_ipra_align(auto ipra, auto fn, auto ir);
[[nodiscard]] AlVal xa_be_x64_jit_par_nchunks(auto n);

/// Classify a hoistable stub move as `(list kind dst read-key)`: kind 'reg (GPR destination) or 'slot (8-byte
/// `[rbp + off]` destination below the GC count header), read-key the GPR id or slot offset it reads (nil for an
/// immediate). Only non-faulting, flag-free moves qualify; anything else is nil.
[[nodiscard]] AlVal xa_be_x64_sh_mov_info(auto ins) {
  const auto op = al_head(ins);
  const auto xar_case_k = op;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{1}:
      {
        const auto d = al_nth(int64_t{1}, ins);
        const auto s = al_nth(int64_t{2}, ins);
        if ((d == int64_t{4}) ||
          (d == int64_t{5}) ||
          (d == int64_t{12}) ||
          (d == int64_t{13}) ||
          (d == s) ||
          (s == int64_t{4}) ||
          (s == int64_t{5})) {
          return nullptr;
        } else {
          return al_list(al_sym("reg"), d, s);
        }
      }
      case int64_t{2}:
      {
        const auto d = al_nth(int64_t{1}, ins);
        const auto off = al_nth(int64_t{3}, ins);
        if ((al_nth(int64_t{2}, ins) == int64_t{5}) &&
          (off < int64_t{-8}) &&
          ((off & int64_t{7}) == int64_t{0}) &&
          (!(d == int64_t{4})) &&
          (!(d == int64_t{5})) &&
          (!(d == int64_t{12})) &&
          (!(d == int64_t{13}))) {
          return al_list(al_sym("reg"), d, off);
        } else {
          return nullptr;
        }
      }
      case int64_t{3}:
      {
        const auto off = al_nth(int64_t{2}, ins);
        const auto s = al_nth(int64_t{3}, ins);
        if ((al_nth(int64_t{1}, ins) == int64_t{5}) &&
          (off < int64_t{-8}) &&
          ((off & int64_t{7}) == int64_t{0}) &&
          (!(s == int64_t{4})) &&
          (!(s == int64_t{5}))) {
          return al_list(al_sym("slot"), off, s);
        } else {
          return nullptr;
        }
      }
      case int64_t{4}:
      {
        const auto d = al_nth(int64_t{1}, ins);
        if ((d == int64_t{4}) || (d == int64_t{5}) || (d == int64_t{12}) || (d == int64_t{13})) {
          return nullptr;
        } else {
          return al_list(al_sym("reg"), d, nullptr);
        }
      }
      case int64_t{142}:
      {
        const auto off = al_nth(int64_t{2}, ins);
        if ((al_nth(int64_t{1}, ins) == int64_t{5}) &&
          (off < int64_t{-8}) &&
          ((off & int64_t{7}) == int64_t{0})) {
          return al_list(al_sym("slot"), off, nullptr);
        } else {
          return nullptr;
        }
      }
      default: break;
    }
  }
  return nullptr;
}

/// Return `(cons moves lt)` when the instructions from index `i` are 1..2 hoistable moves then `(7 lt)` to a local
/// label, else nil.
[[nodiscard]] AlVal xa_be_x64_sh_stub(auto iv, auto i, auto n, auto k, auto acc) {
  if (i >= n) {
    return nullptr;
  } else {
    const auto ins = al_vec_ref(iv, i);
    const auto op = al_head(ins);
    if (op == int64_t{7}) {
      const auto lt = al_nth(int64_t{1}, ins);
      if ((k > int64_t{0}) && al_truthy(xa_be_x64_peep_local_lbl_p(lt))) {
        return al_cons(al_reverse(acc), lt);
      } else {
        return nullptr;
      }
    } else if (k >= int64_t{2}) {
      return nullptr;
    } else if (al_is_null(xa_be_x64_sh_mov_info(ins))) {
      return nullptr;
    } else {
      return xa_be_x64_sh_stub(
        iv,
        al_fx_add(i, int64_t{1}),
        n,
        al_fx_add(k, int64_t{1}),
        al_cons(ins, acc)
      );
    }
  }
}

/// True when the access `[disp, disp + w)` overlaps the 8-byte slot at `off`.
[[nodiscard]] AlVal xa_be_x64_sh_overlap_p(auto disp, auto w, auto off) {
  return ((disp < al_fx_add(off, int64_t{8})) && (al_fx_add(disp, w) > off));
}

/// Classify how `ins` touches the 8-byte frame slot `[rbp + off]`: 'kill (exact full overwrite, or the frame teardown
/// `mov rsp, rbp` after which no slot is read), 'use (any read, partial or wide overlap, rbp-based address escape or
/// copy, rbp as a SIB base or index, indirect call, arena call, or, when `groot` marks a counted GC-root slot, any
/// call: every call is a GC safepoint that scans counted slots), or nil (no interaction).
[[nodiscard]] AlVal xa_be_x64_sh_slot_touch(auto ins, auto off, auto groot) {
  const auto op = al_head(ins);
  const auto xar_case_k = op;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{1}:
      {
        if (!(al_nth(int64_t{2}, ins) == int64_t{5})) {
          return nullptr;
        } else if (al_nth(int64_t{1}, ins) == int64_t{4}) {
          return al_sym("kill");
        } else {
          return al_sym("use");
        }
      }
      case int64_t{3}:
      case int64_t{142}:
      {
        if (al_nth(int64_t{1}, ins) == int64_t{5}) {
          const auto d = al_nth(int64_t{2}, ins);
          if (d == off) {
            return al_sym("kill");
          } else if (al_truthy(xa_be_x64_sh_overlap_p(d, int64_t{8}, off))) {
            return al_sym("use");
          } else {
            return nullptr;
          }
        } else {
          return nullptr;
        }
      }
      case int64_t{39}:
      case int64_t{136}:
      case int64_t{144}:
      case int64_t{96}:
      case int64_t{115}:
      case int64_t{98}:
      case int64_t{151}:
      case int64_t{107}:
      case int64_t{122}:
      case int64_t{128}:
      {
        if ((al_nth(int64_t{1}, ins) == int64_t{5}) &&
          al_truthy(xa_be_x64_sh_overlap_p(al_nth(int64_t{2}, ins), int64_t{32}, off))) {
          return al_sym("use");
        } else {
          return nullptr;
        }
      }
      case int64_t{2}:
      case int64_t{38}:
      case int64_t{135}:
      case int64_t{143}:
      case int64_t{95}:
      case int64_t{114}:
      case int64_t{81}:
      case int64_t{97}:
      case int64_t{111}:
      case int64_t{126}:
      case int64_t{134}:
      case int64_t{171}:
      case int64_t{106}:
      case int64_t{121}:
      case int64_t{127}:
      {
        if ((al_nth(int64_t{2}, ins) == int64_t{5}) &&
          al_truthy(xa_be_x64_sh_overlap_p(al_nth(int64_t{3}, ins), int64_t{32}, off))) {
          return al_sym("use");
        } else {
          return nullptr;
        }
      }
      case int64_t{14}:
      {
        if (al_nth(int64_t{2}, ins) == int64_t{5}) {
          return al_sym("use");
        } else {
          return nullptr;
        }
      }
      case int64_t{148}:
      case int64_t{40}:
      case int64_t{42}:
      case int64_t{44}:
      case int64_t{187}:
      case int64_t{196}:
      case int64_t{197}:
      case int64_t{210}:
      case int64_t{120}:
      {
        if ((al_nth(int64_t{2}, ins) == int64_t{5}) || (al_nth(int64_t{3}, ins) == int64_t{5})) {
          return al_sym("use");
        } else {
          return nullptr;
        }
      }
      case int64_t{41}:
      case int64_t{43}:
      case int64_t{45}:
      case int64_t{188}:
      case int64_t{190}:
      case int64_t{211}:
      {
        if ((al_nth(int64_t{1}, ins) == int64_t{5}) || (al_nth(int64_t{2}, ins) == int64_t{5})) {
          return al_sym("use");
        } else {
          return nullptr;
        }
      }
      case int64_t{72}:
      case int64_t{73}:
      case int64_t{74}:
      {
        if (al_nth(int64_t{1}, ins) == int64_t{5}) {
          return al_sym("use");
        } else {
          return nullptr;
        }
      }
      case int64_t{9}:
      {
        const auto tgt = al_nth(int64_t{1}, ins);
        if (al_truthy(groot) ||
          (!al_is_str(tgt)) ||
          (al_string_find(tgt, "arena", int64_t{0}) >= int64_t{0})) {
          return al_sym("use");
        } else {
          return nullptr;
        }
      }
      case int64_t{54}:
      case int64_t{55}:
      case int64_t{59}:
      case int64_t{243}:
      case int64_t{244}:
      {
        return al_sym("use");
      }
      default: break;
    }
  }
  return nullptr;
}

/// True when the `pause` at index `i` is the unreachable tail of a noreturn trap call (any other `pause`, such as a
/// spin-wait hint, falls through like an ordinary instruction).
[[nodiscard]] AlVal xa_be_x64_sh_pause_exit_p(auto iv, auto i) {
  return al_and(
    (i > int64_t{0}),
    [&]() -> AlVal {
      return [&]() -> AlVal {
        const auto p = al_vec_ref(iv, al_fx_sub(i, int64_t{1}));
        return al_and(
          (al_head(p) == int64_t{9}),
          [&]() -> AlVal {
            return xa_be_x64_gcd_noreturn_lbl_p(al_nth(int64_t{1}, p));
          }
        );
      }();
    }
  );
}

/// At a function exit or noreturn transfer reading GPR mask `mask`, a raw slot is dead and a register is dead unless
/// read; a counted GC-root slot ('groot) is not, since the frame may still be scanned (only the teardown kills it).
[[nodiscard]] AlVal xa_be_x64_sh_exit_ok_p(auto kind, auto dst, auto mask) {
  if (al_eq(kind, al_sym("slot"))) {
    return true;
  } else if (al_eq(kind, al_sym("groot"))) {
    return nullptr;
  } else {
    return ((mask & al_shl(int64_t{1}, dst)) == int64_t{0});
  }
}

/// Pop the next unvisited path start from `wl` and walk it, or succeed when every path is proven.
// local
// !unique: seen: !map
[[nodiscard]] AlVal xa_be_x64_sh_dead_p(auto iv, auto n, auto lbl_pos, auto kind, auto dst, auto call_arity_m, auto wl, AlMap seen, auto budget) {
  if (al_is_null(wl)) {
    return true;
  } else if (al_has(seen, al_head(wl))) {
    return xa_be_x64_sh_dead_p(iv, n, lbl_pos, kind, dst, call_arity_m, al_tail(wl), seen, budget);
  } else {
    return xa_be_x64_sh_dead_walk(
      iv,
      n,
      lbl_pos,
      kind,
      dst,
      call_arity_m,
      xa_be_x64_sh_path_body(iv, n, al_head(wl)),
      al_tail(wl),
      al_put(seen, al_head(wl), true),
      budget
    );
  }
}

/// First instruction index of a path starting at `s`: a path start at a label (already marked covered) begins at the
/// instruction after it.
[[nodiscard]] AlVal xa_be_x64_sh_path_body(auto iv, auto n, auto s) {
  if ((s < n) && (al_head(al_vec_ref(iv, s)) == int64_t{0})) {
    return al_fx_add(s, int64_t{1});
  } else {
    return s;
  }
}

/// Forward walk from index `i` proving that location `dst` ('reg GPR id or 'slot rbp offset) is overwritten before any
/// read on every path or the function exits; local branch targets join the worklist `wl`. The shared instruction
/// budget, unknown transfers and missing labels fail closed (nil).
// local
// !unique: seen: !map
[[nodiscard]] AlVal xa_be_x64_sh_dead_walk(auto iv, auto n, auto lbl_pos, auto kind, auto dst, auto call_arity_m, auto i, auto wl, AlMap seen, auto budget) {
  if ((budget <= int64_t{0}) || (i >= n)) {
    return nullptr;
  } else {
    const auto ins = al_vec_ref(iv, i);
    const auto op = al_head(ins);
    const auto b1 = al_fx_sub(budget, int64_t{1});
    const auto xar_case_k = op;
    if (al_is_int(xar_case_k)) {
      switch (al_int(xar_case_k)) {
        case int64_t{0}:
        {
          if (al_has(seen, i)) {
            return xa_be_x64_sh_dead_p(iv, n, lbl_pos, kind, dst, call_arity_m, wl, seen, b1);
          } else {
            return xa_be_x64_sh_dead_walk(
              iv,
              n,
              lbl_pos,
              kind,
              dst,
              call_arity_m,
              al_fx_add(i, int64_t{1}),
              wl,
              al_put(seen, i, true),
              b1
            );
          }
        }
        case int64_t{51}:
        case int64_t{191}:
        {
          return xa_be_x64_sh_dead_walk(
            iv,
            n,
            lbl_pos,
            kind,
            dst,
            call_arity_m,
            al_fx_add(i, int64_t{1}),
            wl,
            seen,
            b1
          );
        }
        case int64_t{5}:
        case int64_t{6}:
        {
          const auto tgt = al_nth(int64_t{2}, ins);
          const auto ti = al_get(lbl_pos, tgt);
          if (!al_is_null(ti)) {
            return xa_be_x64_sh_dead_walk(
              iv,
              n,
              lbl_pos,
              kind,
              dst,
              call_arity_m,
              al_fx_add(i, int64_t{1}),
              al_cons(ti, wl),
              seen,
              b1
            );
          } else if (al_truthy(xa_be_x64_peep_local_lbl_p(tgt))) {
            return nullptr;
          } else if ((al_eq(kind, al_sym("slot")) || al_eq(kind, al_sym("groot"))) &&
            (!(al_equal(tgt, "rt_sb_stack_err")))) {
            return nullptr;
          } else if (al_truthy(xa_be_x64_sh_exit_ok_p(
            kind,
            dst,
            (al_equal(tgt, "rt_sb_stack_err") ? int64_t{13360} : int64_t{65535})
          ))) {
            return xa_be_x64_sh_dead_walk(
              iv,
              n,
              lbl_pos,
              kind,
              dst,
              call_arity_m,
              al_fx_add(i, int64_t{1}),
              wl,
              seen,
              b1
            );
          } else {
            return nullptr;
          }
        }
        case int64_t{7}:
        case int64_t{8}:
        {
          const auto tgt = al_nth(int64_t{1}, ins);
          const auto ti = al_get(lbl_pos, tgt);
          if (!al_is_null(ti)) {
            return xa_be_x64_sh_dead_p(iv, n, lbl_pos, kind, dst, call_arity_m, al_cons(ti, wl), seen, b1);
          } else if (al_truthy(xa_be_x64_peep_local_lbl_p(tgt))) {
            return nullptr;
          } else if (al_truthy(xa_be_x64_sh_exit_ok_p(
            kind,
            dst,
            (int64_t{49160} | xa_be_x64_lv_call_use_mask(tgt, call_arity_m))
          ))) {
            return xa_be_x64_sh_dead_p(iv, n, lbl_pos, kind, dst, call_arity_m, wl, seen, b1);
          } else {
            return nullptr;
          }
        }
        case int64_t{21}:
        {
          if (al_eq(kind, al_sym("groot")) ||
            al_truthy(xa_be_x64_sh_exit_ok_p(kind, dst, int64_t{61759}))) {
            return xa_be_x64_sh_dead_p(iv, n, lbl_pos, kind, dst, call_arity_m, wl, seen, b1);
          } else {
            return nullptr;
          }
        }
        case int64_t{60}:
        {
          return nullptr;
        }
        case int64_t{75}:
        {
          if (al_truthy(xa_be_x64_sh_pause_exit_p(iv, i))) {
            return xa_be_x64_sh_dead_p(iv, n, lbl_pos, kind, dst, call_arity_m, wl, seen, b1);
          } else {
            return xa_be_x64_sh_dead_walk(
              iv,
              n,
              lbl_pos,
              kind,
              dst,
              call_arity_m,
              al_fx_add(i, int64_t{1}),
              wl,
              seen,
              b1
            );
          }
        }
        default: break;
      }
    }
    if (al_eq(kind, al_sym("slot")) || al_eq(kind, al_sym("groot"))) {
      const auto tc = xa_be_x64_sh_slot_touch(ins, dst, al_eq(kind, al_sym("groot")));
      if (al_eq(tc, al_sym("use"))) {
        return nullptr;
      } else if (al_eq(tc, al_sym("kill"))) {
        return xa_be_x64_sh_dead_p(iv, n, lbl_pos, kind, dst, call_arity_m, wl, seen, b1);
      } else {
        return xa_be_x64_sh_dead_walk(
          iv,
          n,
          lbl_pos,
          kind,
          dst,
          call_arity_m,
          al_fx_add(i, int64_t{1}),
          wl,
          seen,
          b1
        );
      }
    } else {
      const auto bit = al_shl(int64_t{1}, dst);
      const auto u = xa_be_x64_lv_step(ins, int64_t{0}, nullptr, nullptr, call_arity_m, int64_t{61759});
      const auto a = xa_be_x64_lv_step(ins, int64_t{131071}, nullptr, nullptr, call_arity_m, int64_t{61759});
      if (!((u & bit) == int64_t{0})) {
        return nullptr;
      } else if ((a & bit) == int64_t{0}) {
        return xa_be_x64_sh_dead_p(iv, n, lbl_pos, kind, dst, call_arity_m, wl, seen, b1);
      } else {
        return xa_be_x64_sh_dead_walk(
          iv,
          n,
          lbl_pos,
          kind,
          dst,
          call_arity_m,
          al_fx_add(i, int64_t{1}),
          wl,
          seen,
          b1
        );
      }
    }
  }
}

/// True when every destination of `moves` is dead at instruction index `start`; slot destinations at or above `gc-lo`
/// (the counted GC-root region) are walked as 'groot.
[[nodiscard]] AlVal xa_be_x64_sh_moves_dead_p(auto moves, auto iv, auto n, auto lbl_pos, auto start, auto call_arity_m, auto gc_lo) {
  if (al_is_null(moves)) {
    return true;
  } else {
    const auto mi = xa_be_x64_sh_mov_info(al_head(moves));
    const auto k0 = al_head(mi);
    const auto k = al_if((al_eq(k0, al_sym("slot")) && (al_nth(int64_t{1}, mi) >= gc_lo)), [&]() { return al_sym("groot"); }, [&]() { return k0; });
    return al_and(
      xa_be_x64_sh_dead_p(
        iv,
        n,
        lbl_pos,
        k,
        al_nth(int64_t{1}, mi),
        call_arity_m,
        al_list(start),
        {},
        int64_t{96}
      ),
      [&]() -> AlVal {
        return xa_be_x64_sh_moves_dead_p(al_tail(moves), iv, n, lbl_pos, start, call_arity_m, gc_lo);
      }
    );
  }
}

/// Lowest offset of the counted GC-root slot region `[rbp - 8 * (count + 1), rbp - 16]` of a framed function, read from
/// its prologue `push rbp; mov rbp, rsp; push count`; fail-closed (every slot counted) when no such prologue is found or
/// the count header `[rbp - 8]` is ever written.
[[nodiscard]] AlVal xa_be_x64_sh_gc_lo(auto iv, auto n) {
  const auto pidx = xa_be_x64_sh_find_push(
    iv,
    int64_t{0},
    al_if((n < int64_t{16}), [&]() { return n; }, [&]() { return int64_t{16}; })
  );
  if ((pidx < int64_t{0}) ||
    (al_fx_add(pidx, int64_t{2}) >= n) ||
    (!(al_truthy(xa_be_x64_rtc_ins3_p(
      al_vec_ref(iv, al_fx_add(pidx, int64_t{1})),
      int64_t{1},
      int64_t{5},
      int64_t{4}
    )))) ||
    (!(al_head(al_vec_ref(iv, al_fx_add(pidx, int64_t{2}))) == int64_t{20})) ||
    (!(al_is_int(al_nth(int64_t{1}, al_vec_ref(iv, al_fx_add(pidx, int64_t{2})))))) ||
    (al_nth(int64_t{1}, al_vec_ref(iv, al_fx_add(pidx, int64_t{2}))) < int64_t{0}) ||
    al_truthy(xa_be_x64_sh_hdr_written_p(iv, al_fx_add(pidx, int64_t{3}), n))) {
    return int64_t{-1000000000};
  } else {
    return al_fx_sub(int64_t{-8}, al_fx_mul(int64_t{8}, al_nth(int64_t{1}, al_vec_ref(iv, al_fx_add(pidx, int64_t{2})))));
  }
}

/// Index of the first frame push `push rbp` in `iv` before index `lim`, or -1.
[[nodiscard]] AlVal xa_be_x64_sh_find_push(auto iv, auto i, auto lim) {
  if (i >= lim) {
    return int64_t{-1};
  } else if (al_truthy(xa_be_x64_gs_push_rbp_p(al_vec_ref(iv, i)))) {
    return i;
  } else {
    return xa_be_x64_sh_find_push(iv, al_fx_add(i, int64_t{1}), lim);
  }
}

/// True when some instruction from index `i` stores to (any byte of) the count header `[rbp - 8]`.
[[nodiscard]] AlVal xa_be_x64_sh_hdr_written_p(auto iv, auto i, auto n) {
  if (i >= n) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto ins = al_vec_ref(iv, i);
    const auto xar_case_k = al_head(ins);
    if (al_is_int(xar_case_k)) {
      switch (al_int(xar_case_k)) {
        case int64_t{3}:
        case int64_t{142}:
        case int64_t{39}:
        case int64_t{136}:
        case int64_t{144}:
        case int64_t{96}:
        case int64_t{115}:
        case int64_t{98}:
        case int64_t{151}:
        case int64_t{107}:
        case int64_t{122}:
        case int64_t{128}:
        {
          return al_and(
            (al_nth(int64_t{1}, ins) == int64_t{5}),
            [&]() -> AlVal {
              return xa_be_x64_sh_overlap_p(al_nth(int64_t{2}, ins), int64_t{32}, int64_t{-8});
            }
          );
        }
        default: break;
      }
    }
    return nullptr;
  }())) {
    return true;
  } else {
    return xa_be_x64_sh_hdr_written_p(iv, al_fx_add(i, int64_t{1}), n);
  }
}

/// GPR read mask of a cmp/test flag setter (ops 10/13 read one register, 22/28 two), or -1 for any other op.
[[nodiscard]] AlVal xa_be_x64_sh_flag_src_mask(auto ins) {
  const auto xar_case_k = al_head(ins);
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{10}:
      case int64_t{13}:
      {
        return al_shl(int64_t{1}, al_nth(int64_t{1}, ins));
      }
      case int64_t{22}:
      case int64_t{28}:
      {
        return (al_shl(int64_t{1}, al_nth(int64_t{1}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{2}, ins)));
      }
      default: break;
    }
  }
  return int64_t{-1};
}

/// Static branch prediction for hoisting: true when the `jcc cc` after flag setter `fs` is predicted taken. Against a
/// constant (`cmp-ri`) or zero (`test r, r`), equality is predicted false (`ne` taken) and signed orderings taken; a
/// tag/bit-mask test is predicted clean (`e` taken, `ne` not); sign/overflow traps are predicted clear. Register
/// pair equality/ordering and unsigned range checks have no prior and are never hoisted.
[[nodiscard]] AlVal xa_be_x64_sh_hot_arm_p(auto fs, auto cc) {
  const auto op = al_head(fs);
  const auto zero_test = ((op == int64_t{28}) && (al_nth(int64_t{1}, fs) == al_nth(int64_t{2}, fs)));
  const auto mask_test = ((op == int64_t{13}) || ((op == int64_t{28}) && (!al_truthy(zero_test))));
  const auto vs_const = al_or((op == int64_t{10}), [&]() -> AlVal { return zero_test; });
  const auto k = xa_be_x64_sh_cc_class(cc);
  if (k == int64_t{4}) {
    return true;
  } else if (al_truthy(mask_test)) {
    return (k == int64_t{1});
  } else if (!al_truthy(vs_const)) {
    return nullptr;
  } else {
    return ((k == int64_t{2}) || (k == int64_t{3}));
  }
}

/// Classify a condition-code string by its bytes: 1 `e`, 2 `ne`, 3 signed ordering (`g`/`ge`/`l`/`le`), 4 `ns`/`no`,
/// 0 anything else.
[[nodiscard]] AlVal xa_be_x64_sh_cc_class(auto cc) {
  const auto n = al_len(cc);
  if (n == int64_t{1}) {
    const auto c0 = al_at_c<0>(cc);
    if (c0 == int64_t{101}) {
      return int64_t{1};
    } else if ((c0 == int64_t{103}) || (c0 == int64_t{108})) {
      return int64_t{3};
    } else {
      return int64_t{0};
    }
  } else if (n == int64_t{2}) {
    const auto c0 = al_at_c<0>(cc);
    const auto c1 = al_at_c<1>(cc);
    if ((c0 == int64_t{110}) && (c1 == int64_t{101})) {
      return int64_t{2};
    } else if (((c0 == int64_t{103}) || (c0 == int64_t{108})) && (c1 == int64_t{101})) {
      return int64_t{3};
    } else if ((c0 == int64_t{110}) && ((c1 == int64_t{115}) || (c1 == int64_t{111}))) {
      return int64_t{4};
    } else {
      return int64_t{0};
    }
  } else {
    return int64_t{0};
  }
}

/// GPR write mask of hoistable `moves`.
[[nodiscard]] AlVal xa_be_x64_sh_moves_wmask(auto moves, auto acc) {
  if (al_is_null(moves)) {
    return acc;
  } else {
    const auto mi = xa_be_x64_sh_mov_info(al_head(moves));
    return xa_be_x64_sh_moves_wmask(
      al_tail(moves),
      al_if(al_eq(al_head(mi), al_sym("reg")), [&]() { return (acc | al_shl(int64_t{1}, al_nth(int64_t{1}, mi))); }, [&]() { return acc; })
    );
  }
}

/// Location keys (GPR ids 0..15 and negative slot offsets) that `moves` read or write, prepended onto `acc`.
[[nodiscard]] AlVal xa_be_x64_sh_locs(auto moves, auto acc) {
  if (al_is_null(moves)) {
    return acc;
  } else {
    const auto mi = xa_be_x64_sh_mov_info(al_head(moves));
    const auto a1 = al_cons(al_nth(int64_t{1}, mi), acc);
    return xa_be_x64_sh_locs(
      al_tail(moves),
      al_if(al_is_null(al_nth(int64_t{2}, mi)), [&]() { return a1; }, [&]() { return al_cons(al_nth(int64_t{2}, mi), a1); })
    );
  }
}

/// True when any key in `ks` is in `m`.
[[nodiscard]] AlVal xa_be_x64_sh_any_key_p(auto ks, auto m) {
  if (al_is_null(ks)) {
    return nullptr;
  } else if (al_has(m, al_head(ks))) {
    return true;
  } else {
    return xa_be_x64_sh_any_key_p(al_tail(ks), m);
  }
}

/// Add every key in `ks` to `m`.
[[nodiscard]] AlVal xa_be_x64_sh_put_keys(auto ks, auto m) {
  if (al_is_null(ks)) {
    return m;
  } else {
    return xa_be_x64_sh_put_keys(al_tail(ks), al_put(m, al_head(ks), true));
  }
}

/// Map each local label to its instruction index.
// local
// !unique: m: !map
[[nodiscard]] AlMap xa_be_x64_sh_lbl_pos(auto iv, auto i, auto n, AlMap m) {
  if (i >= n) {
    return m;
  } else {
    const auto ins = al_vec_ref(iv, i);
    return xa_be_x64_sh_lbl_pos(
      iv,
      al_fx_add(i, int64_t{1}),
      n,
      [&]() -> AlVal {
        if ((al_head(ins) == int64_t{0}) &&
          al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(int64_t{1}, ins)))) {
          return al_put(m, al_nth(int64_t{1}, ins), i);
        } else {
          return m;
        }
      }()
    );
  }
}

/// Map every label defined in `iv` from index `i` onward (both local labels and non-local intra-function labels such as
/// switch `xjta_*` / `xjtd_*` blocks) so CFG walks never mistake an internal target for an external exit.
// local
// !unique: m: !map
[[nodiscard]] AlMap xa_be_x64_sh_body_lbl_pos(auto iv, auto i, auto n, AlMap m) {
  if (i >= n) {
    return m;
  } else {
    const auto ins = al_vec_ref(iv, i);
    return xa_be_x64_sh_body_lbl_pos(
      iv,
      al_fx_add(i, int64_t{1}),
      n,
      al_if((al_head(ins) == int64_t{0}), [&]() { return al_put(m, al_nth(int64_t{1}, ins), i); }, [&]() { return m; })
    );
  }
}

/// True when `iv` from index `i` contains `(140 "e" _)` (`sete`), the idiom that can seed fixnum-flag implications.
[[nodiscard]] AlVal xa_be_x64_sh_has_sete_p(auto iv, auto i, auto n) {
  if (i >= n) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto ins = al_vec_ref(iv, i);
    return ((al_head(ins) == int64_t{140}) && al_equal(al_nth(int64_t{1}, ins), "e"));
  }())) {
    return true;
  } else {
    return xa_be_x64_sh_has_sete_p(iv, al_fx_add(i, int64_t{1}), n);
  }
}

/// True when any move in `moves` stores a register into a frame slot (`mov [rbp + off], r`): alien-ir-verify carries
/// fixnum provenance ('fx) through every aligned rbp slot, counted GC root or raw area alike, and a reload restores
/// it, so such a store must stay below the fixnum-proving `test r, 7`.
[[nodiscard]] AlVal xa_be_x64_sh_moves_reg_store_p(auto moves) {
  if (al_is_null(moves)) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto ins = al_head(moves);
    return ((al_head(ins) == int64_t{3}) && (al_nth(int64_t{1}, ins) == int64_t{5}));
  }())) {
    return true;
  } else {
    return xa_be_x64_sh_moves_reg_store_p(al_tail(moves));
  }
}

/// True when any move in `moves` copies or stores a register (`mov-rr` / `mov-mr`): only those can read the witness
/// register an implied `test f, f` guard proves, since a slot load or an immediate never reads a register.
[[nodiscard]] AlVal xa_be_x64_sh_moves_read_reg_p(auto moves) {
  if (al_is_null(moves)) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto op = al_head(al_head(moves));
    return ((op == int64_t{1}) || (op == int64_t{3}));
  }())) {
    return true;
  } else {
    return xa_be_x64_sh_moves_read_reg_p(al_tail(moves));
  }
}

/// True when the straight-line code from index `i` back toward the block start definitely writes register `r` (a
/// plain move, load, lea, cmov or ALU write) or calls out before reaching any `(141 f)` that could complete a `sete`
/// idiom for flag `f`: alien-ir-verify kills an implication `(f . w)` on every write of `f` or `w` and on every call,
/// so with `r` = `f`, or `r` = a would-be witness `w`, no implied proof through it reaches the following `test f, f`.
/// A label, a transfer or `(141 f)` ends the scan with nil (an implication may reach the test).
[[nodiscard]] AlVal xa_be_x64_sh_reg_killed_p(auto iv, auto i, auto r, auto f) {
  if (i < int64_t{0}) {
    return nullptr;
  } else {
    const auto ins = al_vec_ref(iv, i);
    const auto op = al_head(ins);
    if ((op == int64_t{0}) ||
      (op == int64_t{5}) ||
      (op == int64_t{6}) ||
      (op == int64_t{7}) ||
      (op == int64_t{8}) ||
      (op == int64_t{21}) ||
      (op == int64_t{60})) {
      return nullptr;
    } else if (op == int64_t{141}) {
      if (al_nth(int64_t{1}, ins) == f) {
        return nullptr;
      } else {
        return xa_be_x64_sh_reg_killed_p(iv, al_fx_sub(i, int64_t{1}), r, f);
      }
    } else if ((op == int64_t{9}) || (op == int64_t{59})) {
      return true;
    } else if ((op == int64_t{76}) && (al_nth(int64_t{2}, ins) == r)) {
      return true;
    } else if (((op == int64_t{1}) ||
        (op == int64_t{2}) ||
        (op == int64_t{4}) ||
        (op == int64_t{14}) ||
        (op == int64_t{11}) ||
        (op == int64_t{12}) ||
        (op == int64_t{23}) ||
        (op == int64_t{24}) ||
        (op == int64_t{25}) ||
        (op == int64_t{26}) ||
        (op == int64_t{27}) ||
        (op == int64_t{31}) ||
        (op == int64_t{32}) ||
        (op == int64_t{33}) ||
        (op == int64_t{34}) ||
        (op == int64_t{35}) ||
        (op == int64_t{36}) ||
        (op == int64_t{37})) &&
      (al_nth(int64_t{1}, ins) == r)) {
      return true;
    } else {
      return xa_be_x64_sh_reg_killed_p(iv, al_fx_sub(i, int64_t{1}), r, f);
    }
  }
}

/// True when every register a `mov-rr` / `mov-mr` in `moves` reads is killed before the flag test at `fi`
/// (xa-be-x64-sh-reg-killed-p), so none of them can be the witness of an implied proof on flag `f`.
[[nodiscard]] AlVal xa_be_x64_sh_srcs_killed_p(auto moves, auto iv, auto fi, auto f) {
  if (al_is_null(moves)) {
    return true;
  } else if (al_truthy([&]() -> AlVal {
    const auto ins = al_head(moves);
    const auto op = al_head(ins);
    return (((op == int64_t{1}) || (op == int64_t{3})) &&
      (!(al_truthy(xa_be_x64_sh_reg_killed_p(
        iv,
        al_fx_sub(fi, int64_t{1}),
        al_if((op == int64_t{1}), [&]() { return al_nth(int64_t{2}, ins); }, [&]() { return al_nth(int64_t{3}, ins); }),
        f
      )))));
  }())) {
    return nullptr;
  } else {
    return xa_be_x64_sh_srcs_killed_p(al_tail(moves), iv, fi, f);
  }
}

/// True when inserting `moves` before flag setter `iv[fi]` would split a multi-instruction fixnum guard (`or + test 7`,
/// `mov-rm + test 7`, `and 7 + test/cmp 0`), move a register store above a fixnum-proving `test r, 7`, or move a
/// register copy/store above the `test f, f; jne` of a function holding the `sete` idiom when an implied fixnum proof
/// may reach it through a register the move reads: only the `ne` edge carries one (alien-ir-verify
/// xav-impl-guard-edge; `je` is never a hot arm of `test f, f`), and none survives an in-block write of `f` or of the
/// witness (xa-be-x64-sh-reg-killed-p).
[[nodiscard]] AlVal xa_be_x64_sh_guard_hazard_p(auto iv, auto fi, auto moves, auto has_sete_p) {
  const auto fs = al_vec_ref(iv, fi);
  const auto op = al_head(fs);
  const auto prev = al_if((fi > int64_t{0}), [&]() { return al_vec_ref(iv, al_fx_sub(fi, int64_t{1})); }, [&]() { return nullptr; });
  const auto pop = al_if(al_is_null(prev), [&]() { return int64_t{-1}; }, [&]() { return al_head(prev); });
  if ((op == int64_t{13}) && al_equal(al_nth(int64_t{2}, fs), int64_t{7})) {
    return al_or(
      ((pop == int64_t{25}) && (al_nth(int64_t{1}, prev) == al_nth(int64_t{1}, fs))),
      [&]() -> AlVal {
        return al_or(
          ((pop == int64_t{2}) &&
            (al_nth(int64_t{1}, prev) == al_nth(int64_t{1}, fs)) &&
            (al_nth(int64_t{2}, prev) == int64_t{5})),
          [&]() -> AlVal {
            return xa_be_x64_sh_moves_reg_store_p(moves);
          }
        );
      }
    );
  } else if (((op == int64_t{28}) && (al_nth(int64_t{1}, fs) == al_nth(int64_t{2}, fs))) ||
    ((op == int64_t{10}) && al_equal(al_nth(int64_t{2}, fs), int64_t{0}))) {
    return al_or(
      ((pop == int64_t{31}) &&
        (al_nth(int64_t{1}, prev) == al_nth(int64_t{1}, fs)) &&
        al_equal(al_nth(int64_t{2}, prev), int64_t{7})),
      [&]() -> AlVal {
        return al_and(
          has_sete_p,
          [&]() -> AlVal {
            return al_and(
              (op == int64_t{28}),
              [&]() -> AlVal {
                return al_and(
                  al_equal(al_nth(int64_t{1}, al_vec_ref(iv, al_fx_add(fi, int64_t{1}))), "ne"),
                  [&]() -> AlVal {
                    return al_and(
                      xa_be_x64_sh_moves_read_reg_p(moves),
                      [&]() -> AlVal {
                        return ((!(al_truthy(xa_be_x64_sh_reg_killed_p(
                            iv,
                            al_fx_sub(fi, int64_t{1}),
                            al_nth(int64_t{1}, fs),
                            al_nth(int64_t{1}, fs)
                          )))) &&
                          (!(al_truthy(xa_be_x64_sh_srcs_killed_p(moves, iv, fi, al_nth(int64_t{1}, fs))))));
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
  } else {
    return nullptr;
  }
}

/// Index of the first local label after the entry label (the end of the straight-line entry prefix), or `n`.
[[nodiscard]] AlVal xa_be_x64_sh_first_lbl(auto iv, auto i, auto n) {
  if (i >= n) {
    return n;
  } else if ((al_head(al_vec_ref(iv, i)) == int64_t{0}) &&
    al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(int64_t{1}, al_vec_ref(iv, i))))) {
    return i;
  } else {
    return xa_be_x64_sh_first_lbl(iv, al_fx_add(i, int64_t{1}), n);
  }
}

/// Collect rewrites `(list flag-idx jcc-idx moves lt)` for every `cmp/test; (5 cc Ls)` past the entry prefix whose
/// stub moves leave the flag setter's inputs intact, preserve fixnum-guard R1 patterns, and are dead on fall-through.
/// A candidate touching a location an earlier accepted candidate touches is skipped, so rewrites stay independent.
[[nodiscard]] AlVal xa_be_x64_sh_collect(auto iv, auto i, auto n, auto lbl_pos, auto call_arity_m, auto safe_min, auto gc_lo, auto has_sete_p, auto touched, auto acc) {
  if (i >= n) {
    return al_reverse(acc);
  } else {
    const auto ins = al_vec_ref(iv, i);
    if ((al_head(ins) == int64_t{5}) &&
      al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(int64_t{2}, ins)))) {
      const auto fs = al_vec_ref(iv, al_fx_sub(i, int64_t{1}));
      const auto fm = al_if(al_truthy(xa_be_x64_sh_hot_arm_p(fs, al_nth(int64_t{1}, ins))), [&]() { return xa_be_x64_sh_flag_src_mask(fs); }, [&]() { return int64_t{-1}; });
      const auto si = al_if((fm < int64_t{0}), [&]() { return nullptr; }, [&]() { return al_get(lbl_pos, al_nth(int64_t{2}, ins)); });
      const auto sb = al_if(al_is_null(si), [&]() { return nullptr; }, [&]() { return xa_be_x64_sh_stub(iv, al_fx_add(si, int64_t{1}), n, int64_t{0}, nullptr); });
      const auto ks = al_if(al_is_null(sb), [&]() { return nullptr; }, [&]() { return xa_be_x64_sh_locs(al_head(sb), nullptr); });
      if ((!al_is_null(sb)) &&
        (!(al_equal(al_tail(sb), al_nth(int64_t{2}, ins)))) &&
        (!(al_is_null(al_get(lbl_pos, al_tail(sb))))) &&
        ((fm & xa_be_x64_sh_moves_wmask(al_head(sb), int64_t{0})) == int64_t{0}) &&
        al_truthy(xa_be_x64_sh_moves_safe_p(al_head(sb), safe_min)) &&
        (!(al_truthy(xa_be_x64_sh_guard_hazard_p(iv, al_fx_sub(i, int64_t{1}), al_head(sb), has_sete_p)))) &&
        (!(al_truthy(xa_be_x64_sh_any_key_p(ks, touched)))) &&
        al_truthy(xa_be_x64_sh_moves_dead_p(
          al_head(sb),
          iv,
          n,
          lbl_pos,
          al_fx_add(i, int64_t{1}),
          call_arity_m,
          gc_lo
        ))) {
        return xa_be_x64_sh_collect(
          iv,
          al_fx_add(i, int64_t{1}),
          n,
          lbl_pos,
          call_arity_m,
          safe_min,
          gc_lo,
          has_sete_p,
          xa_be_x64_sh_put_keys(ks, touched),
          al_cons(al_list(al_fx_sub(i, int64_t{1}), i, al_head(sb), al_tail(sb)), acc)
        );
      } else {
        return xa_be_x64_sh_collect(
          iv,
          al_fx_add(i, int64_t{1}),
          n,
          lbl_pos,
          call_arity_m,
          safe_min,
          gc_lo,
          has_sete_p,
          touched,
          acc
        );
      }
    } else {
      return xa_be_x64_sh_collect(
        iv,
        al_fx_add(i, int64_t{1}),
        n,
        lbl_pos,
        call_arity_m,
        safe_min,
        gc_lo,
        has_sete_p,
        touched,
        acc
      );
    }
  }
}

/// Rebuild the IR inserting each candidate's moves before its flag setter (`ins-m`) and retargeting its branch (`tgt-m`).
[[nodiscard]] AlVal xa_be_x64_sh_apply(auto iv, auto i, auto n, auto ins_m, auto tgt_m, auto acc) {
  if (i >= n) {
    return al_reverse(acc);
  } else {
    const auto ins = al_vec_ref(iv, i);
    const auto pre = al_get(ins_m, i);
    const auto acc1 = al_if(al_is_null(pre), [&]() { return acc; }, [&]() { return xa_rev_prepend(pre, acc); });
    const auto nt = al_get(tgt_m, i);
    return xa_be_x64_sh_apply(
      iv,
      al_fx_add(i, int64_t{1}),
      n,
      ins_m,
      tgt_m,
      al_cons(al_if(al_is_null(nt), [&]() { return ins; }, [&]() { return al_list(int64_t{5}, al_nth(int64_t{1}, ins), nt); }), acc1)
    );
  }
}

/// Index candidate rewrites as `(cons flag-idx -> moves, jcc-idx -> lt)` maps.
[[nodiscard]] AlVal xa_be_x64_sh_maps(auto cands, auto ins_m, auto tgt_m) {
  if (al_is_null(cands)) {
    return al_cons(ins_m, tgt_m);
  } else {
    const auto c = al_head(cands);
    return xa_be_x64_sh_maps(
      al_tail(cands),
      al_put(ins_m, al_nth(int64_t{0}, c), al_nth(int64_t{2}, c)),
      al_put(tgt_m, al_nth(int64_t{1}, c), al_nth(int64_t{3}, c))
    );
  }
}

/// True when every slot destination among `moves` lies at or above `safe-min` (slots below it may be aliased).
[[nodiscard]] AlVal xa_be_x64_sh_moves_safe_p(auto moves, auto safe_min) {
  if (al_is_null(moves)) {
    return true;
  } else if (al_truthy([&]() -> AlVal {
    const auto mi = xa_be_x64_sh_mov_info(al_head(moves));
    return (al_eq(al_head(mi), al_sym("slot")) && (al_nth(int64_t{1}, mi) < safe_min));
  }())) {
    return nullptr;
  } else {
    return xa_be_x64_sh_moves_safe_p(al_tail(moves), safe_min);
  }
}

/// True when the stub starting after a label at `xs` is 1..2 hoistable moves then a jump to a local label.
[[nodiscard]] AlVal xa_be_x64_sh_stub_list_p(auto xs, auto k) {
  if (al_is_null(xs)) {
    return nullptr;
  } else if (al_head(al_head(xs)) == int64_t{7}) {
    return al_and(
      (k > int64_t{0}),
      [&]() -> AlVal {
        return xa_be_x64_peep_local_lbl_p(al_nth(int64_t{1}, al_head(xs)));
      }
    );
  } else if (k >= int64_t{2}) {
    return nullptr;
  } else if (al_is_null(xa_be_x64_sh_mov_info(al_head(xs)))) {
    return nullptr;
  } else {
    return xa_be_x64_sh_stub_list_p(al_tail(xs), al_fx_add(k, int64_t{1}));
  }
}

/// Branch-site edge-stub hoisting over one function's IR; declined when the frame pointer escapes (`l.fp.get`), when
/// the function exits an arena or installs a catch handler, and for slot stores below `safe-min` (alloca region).
[[nodiscard]] AlVal xa_be_x64_stub_hoist(auto ir, auto has_fp_get_p, auto call_arity_m, auto safe_min) {
  if (al_is_null(ir) || al_truthy(has_fp_get_p)) {
    return ir;
  } else {
    const auto pf = xa_be_x64_steady_prescan(ir, nullptr, nullptr, nullptr, int64_t{0});
    if (((pf & int64_t{1}) == int64_t{1}) && ((pf & int64_t{4}) == int64_t{0})) {
      return xa_be_x64_stub_hoist_run(ir, call_arity_m, safe_min);
    } else {
      return ir;
    }
  }
}

/// Stub-hoisting machinery for a function whose prechecks passed: label map, candidate collection, rewrite and
/// join-reload forwarding.
[[nodiscard]] AlVal xa_be_x64_stub_hoist_run(auto ir, auto call_arity_m, auto safe_min) {
  if (al_is_null(ir)) {
    return ir;
  } else {
    const auto iv = xa_air_list_to_vec(ir);
    const auto n = al_len(iv);
    const auto body0 = xa_be_x64_gs_skip_lbls(iv, int64_t{0}, n);
    const auto lbl_pos = xa_be_x64_sh_body_lbl_pos(iv, body0, n, {});
    const auto start = xa_be_x64_sh_first_lbl(iv, int64_t{1}, n);
    const auto cands = [&]() -> AlVal {
      if (start >= n) {
        return nullptr;
      } else {
        return xa_be_x64_sh_collect(
          iv,
          al_fx_add(start, int64_t{1}),
          n,
          lbl_pos,
          call_arity_m,
          safe_min,
          xa_be_x64_sh_gc_lo(iv, n),
          xa_be_x64_sh_has_sete_p(iv, body0, n),
          AlMap{},
          nullptr
        );
      }
    }();
    if (al_is_null(cands)) {
      return ir;
    } else {
      const auto ms = xa_be_x64_sh_maps(cands, AlMap{}, AlMap{});
      return xa_be_x64_join_reload_fwd(xa_be_x64_sh_apply(iv, int64_t{0}, n, al_head(ms), al_tail(ms), nullptr));
    }
  }
}

/// The register `r` with `[rbp + off] == r` guaranteed on the edge leaving index `j` (a store at `j`, or a store at
/// `j - 1` followed by a register-only cmp/test at `j`), or nil.
[[nodiscard]] AlVal xa_be_x64_jrf_fact(auto iv, auto j, auto off) {
  if (j < int64_t{0}) {
    return nullptr;
  } else {
    const auto ins = al_vec_ref(iv, j);
    if ((al_head(ins) == int64_t{3}) &&
      (al_nth(int64_t{1}, ins) == int64_t{5}) &&
      (al_nth(int64_t{2}, ins) == off)) {
      return al_nth(int64_t{3}, ins);
    } else if ((xa_be_x64_sh_flag_src_mask(ins) >= int64_t{0}) && (j > int64_t{0})) {
      const auto p = al_vec_ref(iv, al_fx_sub(j, int64_t{1}));
      if ((al_head(p) == int64_t{3}) &&
        (al_nth(int64_t{1}, p) == int64_t{5}) &&
        (al_nth(int64_t{2}, p) == off)) {
        return al_nth(int64_t{3}, p);
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// Collect, per local label, the list of predecessor facts for jumps (`r`, or 'bad), and mark labels whose address
/// escapes (RIP-relative use or data reference) as 'bad.
// local
// !unique: m: !map
[[nodiscard]] AlMap xa_be_x64_jrf_preds(auto iv, auto i, auto n, auto lbl_pos, AlMap m) {
  if (i >= n) {
    return m;
  } else {
    const auto ins = al_vec_ref(iv, i);
    const auto op = al_head(ins);
    const auto l = [&]() -> AlVal {
      if ((op == int64_t{5}) || (op == int64_t{6}) || (op == int64_t{15}) || (op == int64_t{16})) {
        return al_nth(int64_t{2}, ins);
      } else if ((op == int64_t{7}) || (op == int64_t{8}) || (op == int64_t{17}) || (op == int64_t{47})) {
        return al_nth(int64_t{1}, ins);
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(l) || (!(al_has(lbl_pos, l)))) {
      return xa_be_x64_jrf_preds(iv, al_fx_add(i, int64_t{1}), n, lbl_pos, m);
    } else {
      const auto tgt = al_get(lbl_pos, l);
      const auto first = xa_be_x64_gs_skip_lbls(iv, tgt, n);
      const auto ld = al_if((first < n), [&]() { return al_vec_ref(iv, first); }, [&]() { return nullptr; });
      const auto off = al_if((al_is_pair(ld) && (al_head(ld) == int64_t{2}) && (al_nth(int64_t{2}, ld) == int64_t{5})), [&]() { return al_nth(int64_t{3}, ld); }, [&]() { return nullptr; });
      const auto f = [&]() -> AlVal {
        if (al_is_null(off)) {
          return al_sym("bad");
        } else if ((op == int64_t{5}) || (op == int64_t{6}) || (op == int64_t{7}) || (op == int64_t{8})) {
          return xa_be_x64_jrf_fact(iv, al_fx_sub(i, int64_t{1}), off);
        } else {
          return al_sym("bad");
        }
      }();
      const auto old = al_get(m, l);
      return xa_be_x64_jrf_preds(
        iv,
        al_fx_add(i, int64_t{1}),
        n,
        lbl_pos,
        al_put(m, l, al_cons(al_if(al_is_null(f), [&]() { return al_sym("bad"); }, [&]() { return f; }), al_if(al_is_null(old), [&]() { return nullptr; }, [&]() { return old; })))
      );
    }
  }
}

/// True when every element of `fs` is the register `r`.
[[nodiscard]] AlVal xa_be_x64_jrf_all_p(auto fs, auto r) {
  if (al_is_null(fs)) {
    return true;
  } else if (al_equal(al_head(fs), r)) {
    return xa_be_x64_jrf_all_p(al_tail(fs), r);
  } else {
    return nullptr;
  }
}

/// Rewrite pass: for each label run starting a reload `(2 d 5 off)`, forward the agreed register when the fall-through
/// predecessor (if any) and every jump predecessor store the same register to the slot.
[[nodiscard]] AlVal xa_be_x64_jrf_rw(auto iv, auto i, auto n, auto pm, auto acc) {
  if (i >= n) {
    return al_reverse(acc);
  } else {
    const auto ins = al_vec_ref(iv, i);
    if ((al_head(ins) == int64_t{2}) &&
      (al_nth(int64_t{2}, ins) == int64_t{5}) &&
      (i > int64_t{0}) &&
      (al_head(al_vec_ref(iv, al_fx_sub(i, int64_t{1}))) == int64_t{0})) {
      const auto ls = xa_be_x64_jrf_run_lbls(iv, al_fx_sub(i, int64_t{1}), nullptr);
      const auto lstart = al_fx_sub(i, xa_list_len(ls));
      const auto prev = al_if((lstart > int64_t{0}), [&]() { return al_vec_ref(iv, al_fx_sub(lstart, int64_t{1})); }, [&]() { return nullptr; });
      const auto falls = (al_is_pair(prev) && (!al_truthy(xa_be_x64_jrf_term_p(prev))));
      const auto ff = al_if(al_truthy(falls), [&]() { return xa_be_x64_jrf_fact(iv, al_fx_sub(lstart, int64_t{1}), al_nth(int64_t{3}, ins)); }, [&]() { return nullptr; });
      const auto jf = xa_be_x64_jrf_label_facts(ls, pm, nullptr);
      const auto r = [&]() -> AlVal {
        if (al_eq(jf, al_sym("bad"))) {
          return nullptr;
        } else if (al_truthy(falls)) {
          return ff;
        } else if (al_is_pair(jf)) {
          return al_head(jf);
        } else {
          return nullptr;
        }
      }();
      if ((!al_is_null(r)) &&
        (!(al_eq(jf, al_sym("bad")))) &&
        al_truthy(xa_be_x64_jrf_all_p(jf, r)) &&
        (!(r == int64_t{4})) &&
        (!(r == int64_t{5})) &&
        (!(r == int64_t{11}))) {
        return xa_be_x64_jrf_rw(
          iv,
          al_fx_add(i, int64_t{1}),
          n,
          pm,
          al_if((r == al_nth(int64_t{1}, ins)), [&]() { return acc; }, [&]() { return al_cons(al_list(int64_t{1}, al_nth(int64_t{1}, ins), r), acc); })
        );
      } else {
        return xa_be_x64_jrf_rw(iv, al_fx_add(i, int64_t{1}), n, pm, al_cons(ins, acc));
      }
    } else {
      return xa_be_x64_jrf_rw(iv, al_fx_add(i, int64_t{1}), n, pm, al_cons(ins, acc));
    }
  }
}

/// Labels of the run of consecutive label instructions ending at index `j` (scanning backwards).
[[nodiscard]] AlVal xa_be_x64_jrf_run_lbls(auto iv, auto j, auto acc) {
  if ((j >= int64_t{0}) && (al_head(al_vec_ref(iv, j)) == int64_t{0})) {
    return xa_be_x64_jrf_run_lbls(
      iv,
      al_fx_sub(j, int64_t{1}),
      al_cons(al_nth(int64_t{1}, al_vec_ref(iv, j)), acc)
    );
  } else {
    return acc;
  }
}

/// True when `ins` never falls through (unconditional jump, return or indirect jump). A `pause` is treated as
/// falling through, which only forgoes forwarding after an unreachable trap tail.
[[nodiscard]] AlVal xa_be_x64_jrf_term_p(auto ins) {
  const auto xar_case_k = al_head(ins);
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{7}:
      case int64_t{8}:
      case int64_t{21}:
      case int64_t{60}:
      {
        return true;
      }
      default: break;
    }
  }
  return nullptr;
}

/// Concatenate the jump-predecessor facts of labels `ls`; 'bad when any label is non-local or has a bad fact.
[[nodiscard]] AlVal xa_be_x64_jrf_label_facts(auto ls, auto pm, auto acc) {
  if (al_is_null(ls)) {
    return acc;
  } else if (!al_truthy(xa_be_x64_peep_local_lbl_p(al_head(ls)))) {
    return al_sym("bad");
  } else {
    const auto fs = al_get(pm, al_head(ls));
    if (al_truthy(xa_be_x64_jrf_any_bad_p(fs))) {
      return al_sym("bad");
    } else {
      return xa_be_x64_jrf_label_facts(al_tail(ls), pm, xa_append_fast(fs, acc));
    }
  }
}

/// True when the fact list `fs` contains 'bad.
[[nodiscard]] AlVal xa_be_x64_jrf_any_bad_p(auto fs) {
  if (al_is_null(fs)) {
    return nullptr;
  } else if (al_eq(al_head(fs), al_sym("bad"))) {
    return true;
  } else {
    return xa_be_x64_jrf_any_bad_p(al_tail(fs));
  }
}

/// Join-reload forwarding over a function's IR.
[[nodiscard]] AlVal xa_be_x64_join_reload_fwd(auto ir) {
  const auto iv = xa_air_list_to_vec(ir);
  const auto n = al_len(iv);
  const auto lbl_pos = xa_be_x64_sh_lbl_pos(iv, int64_t{0}, n, {});
  const auto pm = xa_be_x64_jrf_preds(iv, int64_t{0}, n, lbl_pos, {});
  return xa_be_x64_jrf_rw(iv, int64_t{0}, n, pm, nullptr);
}

/// True when `ins` is the 3-field instruction `(op a b)` over fixnum operands (no generic list equality).
[[nodiscard]] AlVal xa_be_x64_rtc_ins3_p(auto ins, auto op, auto a, auto b) {
  return ((al_head(ins) == op) && (al_nth(int64_t{1}, ins) == a) && (al_nth(int64_t{2}, ins) == b));
}

/// True for the MV-marker clear `mov qword gs:[224], 0`.
[[nodiscard]] AlVal xa_be_x64_rtc_mv_clear_p(auto ins) {
  return ((al_head(ins) == int64_t{150}) &&
    (al_nth(int64_t{1}, ins) == int64_t{224}) &&
    al_equal(al_nth(int64_t{2}, ins), int64_t{0}));
}

/// Return the epilogue instructions starting `xs` (callee-saved restores from rbp slots, `mov rsp, rbp; pop rbp`)
/// when they end in `ret`, as `(cons epi-list rest-after-ret)`, else nil.
[[nodiscard]] AlVal xa_be_x64_rtc_epi(auto xs, auto k, auto acc) {
  if (al_is_null(xs)) {
    return nullptr;
  } else if ((k < int64_t{5}) &&
    (al_head(al_head(xs)) == int64_t{2}) &&
    (al_nth(int64_t{2}, al_head(xs)) == int64_t{5}) &&
    (al_nth(int64_t{3}, al_head(xs)) < int64_t{0}) &&
    al_truthy([&]() -> AlVal {
      const auto r = al_nth(int64_t{1}, al_head(xs));
      return ((r == int64_t{3}) ||
        (r == int64_t{12}) ||
        (r == int64_t{13}) ||
        (r == int64_t{14}) ||
        (r == int64_t{15}));
    }())) {
    return xa_be_x64_rtc_epi(al_tail(xs), al_fx_add(k, int64_t{1}), al_cons(al_head(xs), acc));
  } else if (al_truthy(xa_be_x64_rtc_ins3_p(al_head(xs), int64_t{1}, int64_t{4}, int64_t{5})) &&
    al_is_pair(al_tail(xs)) &&
    (al_head(al_nth(int64_t{1}, xs)) == int64_t{19}) &&
    (al_nth(int64_t{1}, al_nth(int64_t{1}, xs)) == int64_t{5}) &&
    al_is_pair(al_tail(al_tail(xs))) &&
    (al_head(al_nth(int64_t{2}, xs)) == int64_t{21})) {
    return al_cons(al_reverse(al_cons(sexp(int64_t{19}, int64_t{5}), al_cons(sexp(int64_t{1}, int64_t{4}, int64_t{5}), acc))), al_tail(al_tail(al_tail(xs))));
  } else {
    return nullptr;
  }
}

/// One combined list scan deciding the steady-state peephole passes for a function, returned as a bit mask:
/// 1 a stub-hoisting candidate (a predicted-taken `cmp/test; jcc` targets a hoistable stub), 2 a convertible runtime
/// call-then-return, 4 an arena call or catch-frame push (stub hoisting declined), 8 a frame-address escape (rbp-based
/// `lea`) or catch-frame push (tail-call conversion declined).
[[nodiscard]] AlVal xa_be_x64_steady_prescan(auto xs, auto prev, auto stubs, auto jccs, auto flags) {
  if (al_is_null(xs)) {
    if (al_is_pair(jccs) &&
      al_is_pair(stubs) &&
      al_truthy(xa_be_x64_sh_any_key_p(jccs, xa_be_x64_sh_put_keys(stubs, AlMap{})))) {
      return (flags | int64_t{1});
    } else {
      return flags;
    }
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if (op == int64_t{0}) {
      return xa_be_x64_steady_prescan(
        al_tail(xs),
        ins,
        [&]() -> AlVal {
          if (al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(int64_t{1}, ins))) &&
            al_truthy(xa_be_x64_sh_stub_list_p(al_tail(xs), int64_t{0}))) {
            return al_cons(al_nth(int64_t{1}, ins), stubs);
          } else {
            return stubs;
          }
        }(),
        jccs,
        flags
      );
    } else if (op == int64_t{5}) {
      return xa_be_x64_steady_prescan(
        al_tail(xs),
        ins,
        stubs,
        [&]() -> AlVal {
          if (al_is_pair(prev) &&
            (xa_be_x64_sh_flag_src_mask(prev) >= int64_t{0}) &&
            al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(int64_t{2}, ins))) &&
            al_truthy(xa_be_x64_sh_hot_arm_p(prev, al_nth(int64_t{1}, ins)))) {
            return al_cons(al_nth(int64_t{2}, ins), jccs);
          } else {
            return jccs;
          }
        }(),
        flags
      );
    } else if (op == int64_t{9}) {
      const auto tgt = al_nth(int64_t{1}, ins);
      const auto f1 = al_if(((!al_is_str(tgt)) || (!(al_string_find(tgt, "arena", int64_t{0}) < int64_t{0}))), [&]() { return (flags | int64_t{4}); }, [&]() { return flags; });
      const auto f2 = [&]() -> AlVal {
        if (((f1 & int64_t{2}) == int64_t{0}) &&
          al_truthy(xa_be_x64_peep_rt_sv_p(tgt)) &&
          (!(al_is_null(xa_be_x64_rtc_epi(
            al_if((al_is_pair(al_tail(xs)) && al_truthy(xa_be_x64_rtc_mv_clear_p(al_nth(int64_t{1}, xs)))), [&]() { return al_tail(al_tail(xs)); }, [&]() { return al_tail(xs); }),
            int64_t{0},
            nullptr
          ))))) {
          return (f1 | int64_t{2});
        } else {
          return f1;
        }
      }();
      return xa_be_x64_steady_prescan(al_tail(xs), ins, stubs, jccs, f2);
    } else if ((op == int64_t{71}) && (al_nth(int64_t{1}, ins) == int64_t{208})) {
      return xa_be_x64_steady_prescan(al_tail(xs), ins, stubs, jccs, (flags | int64_t{12}));
    } else if (al_truthy(xa_be_x64_sh_rbp_escape_p(ins))) {
      return xa_be_x64_steady_prescan(al_tail(xs), ins, stubs, jccs, (flags | int64_t{12}));
    } else {
      return xa_be_x64_steady_prescan(al_tail(xs), ins, stubs, jccs, flags);
    }
  }
}

/// True when `ins` lets the frame address escape: an rbp-based `lea` (base or SIB index), a register copy of rbp other
/// than the teardown `mov rsp, rbp`, or rbp stored to memory or thread context.
[[nodiscard]] AlVal xa_be_x64_sh_rbp_escape_p(auto ins) {
  const auto xar_case_k = al_head(ins);
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{14}:
      {
        return (al_nth(int64_t{2}, ins) == int64_t{5});
      }
      case int64_t{148}:
      {
        return ((al_nth(int64_t{2}, ins) == int64_t{5}) || (al_nth(int64_t{3}, ins) == int64_t{5}));
      }
      case int64_t{1}:
      {
        return ((al_nth(int64_t{2}, ins) == int64_t{5}) && (!(al_nth(int64_t{1}, ins) == int64_t{4})));
      }
      case int64_t{3}:
      case int64_t{39}:
      case int64_t{41}:
      case int64_t{43}:
      case int64_t{45}:
      case int64_t{188}:
      case int64_t{190}:
      case int64_t{72}:
      case int64_t{73}:
      case int64_t{74}:
      case int64_t{76}:
      case int64_t{136}:
      case int64_t{144}:
      case int64_t{145}:
      {
        return (al_nth(int64_t{3}, ins) == int64_t{5});
      }
      case int64_t{17}:
      case int64_t{56}:
      case int64_t{71}:
      case int64_t{79}:
      {
        return (al_nth(int64_t{2}, ins) == int64_t{5});
      }
      default: break;
    }
  }
  return nullptr;
}

/// Run the steady-state peephole passes a prescan mask selected: stub hoisting (with join-reload forwarding), then
/// the runtime tail-call conversion. Declined wholesale when the frame pointer escapes (`l.fp.get`) and in sandbox or
/// module-less builds.
[[nodiscard]] AlVal xa_be_x64_steady_peep(auto ir, auto fr, auto has_fp_get_p, auto call_arity_m, auto safe_min, auto cmod_out) {
  if (al_is_null(ir) ||
    al_truthy(has_fp_get_p) ||
    al_is_null(cmod_out) ||
    al_truthy(xa_cmod_sandbox_p(cmod_out))) {
    return ir;
  } else {
    const auto pf = xa_be_x64_steady_prescan(ir, nullptr, nullptr, nullptr, int64_t{0});
    const auto ir1 = al_if((((pf & int64_t{1}) == int64_t{1}) && ((pf & int64_t{4}) == int64_t{0})), [&]() { return xa_be_x64_stub_hoist_run(ir, call_arity_m, safe_min); }, [&]() { return ir; });
    if (((pf & int64_t{2}) == int64_t{2}) &&
      ((pf & int64_t{8}) == int64_t{0}) &&
      (!(xa_be_x64_fr_alloca_base(fr) < int64_t{0})) &&
      al_truthy(xa_be_x64_rt_tailcall_any_p(ir1))) {
      return xa_be_x64_rt_tailcall(ir1, nullptr);
    } else {
      return ir1;
    }
  }
}

/// True when `xa-be-x64-rt-tailcall` would rewrite some call of `xs` (its first rewrite site is the first position
/// passing the same test), so a list without one is kept as is.
[[nodiscard]] AlVal xa_be_x64_rt_tailcall_any_p(auto xs) {
  if (al_is_null(xs)) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto ins = al_head(xs);
    return al_and(
      (al_head(ins) == int64_t{9}),
      [&]() -> AlVal {
        return al_and(
          xa_be_x64_peep_rt_sv_p(al_nth(int64_t{1}, ins)),
          [&]() -> AlVal {
            return [&]() -> AlVal {
              const auto r1 = al_if((al_is_pair(al_tail(xs)) && al_truthy(xa_be_x64_rtc_mv_clear_p(al_nth(int64_t{1}, xs)))), [&]() { return al_tail(al_tail(xs)); }, [&]() { return al_tail(xs); });
              return (!(al_is_null(xa_be_x64_rtc_epi(r1, int64_t{0}, nullptr))));
            }();
          }
        );
      }
    );
  }())) {
    return true;
  } else {
    return xa_be_x64_rt_tailcall_any_p(al_tail(xs));
  }
}

/// Rewrite every eligible runtime call-then-return into a tail jump.
[[nodiscard]] AlVal xa_be_x64_rt_tailcall(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(xs);
    if ((al_head(ins) == int64_t{9}) && al_truthy(xa_be_x64_peep_rt_sv_p(al_nth(int64_t{1}, ins)))) {
      const auto r1 = al_if((al_is_pair(al_tail(xs)) && al_truthy(xa_be_x64_rtc_mv_clear_p(al_nth(int64_t{1}, xs)))), [&]() { return al_tail(al_tail(xs)); }, [&]() { return al_tail(xs); });
      const auto ep = xa_be_x64_rtc_epi(r1, int64_t{0}, nullptr);
      if (al_is_null(ep)) {
        return xa_be_x64_rt_tailcall(al_tail(xs), al_cons(ins, acc));
      } else {
        return xa_be_x64_rt_tailcall(
          al_tail(ep),
          al_cons(al_list(int64_t{7}, al_nth(int64_t{1}, ins)), xa_rev_prepend(al_head(ep), acc))
        );
      }
    } else {
      return xa_be_x64_rt_tailcall(al_tail(xs), al_cons(ins, acc));
    }
  }
}

/// True when `ins` may grow the stack: a call, push, push-imm, `sub rsp`, `add rsp` with a negative or unknown
/// immediate, or any other instruction writing rsp (fail closed).
[[nodiscard]] AlVal xa_be_x64_gs_grow_p(auto ins) {
  const auto op = al_head(ins);
  const auto xar_case_k = op;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{9}:
      case int64_t{59}:
      case int64_t{18}:
      case int64_t{20}:
      {
        return true;
      }
      case int64_t{12}:
      {
        return (al_nth(int64_t{1}, ins) == int64_t{4});
      }
      case int64_t{11}:
      {
        return ((al_nth(int64_t{1}, ins) == int64_t{4}) &&
          (!(al_is_int(al_nth(int64_t{2}, ins)) && (al_nth(int64_t{2}, ins) >= int64_t{0}))));
      }
      case int64_t{72}:
      case int64_t{73}:
      {
        return (al_nth(int64_t{3}, ins) == int64_t{4});
      }
      case int64_t{76}:
      case int64_t{140}:
      case int64_t{145}:
      {
        return (al_nth(int64_t{2}, ins) == int64_t{4});
      }
      case int64_t{1}:
      case int64_t{2}:
      case int64_t{4}:
      case int64_t{14}:
      case int64_t{15}:
      case int64_t{16}:
      case int64_t{19}:
      case int64_t{23}:
      case int64_t{24}:
      case int64_t{25}:
      case int64_t{26}:
      case int64_t{27}:
      case int64_t{29}:
      case int64_t{30}:
      case int64_t{31}:
      case int64_t{32}:
      case int64_t{33}:
      case int64_t{34}:
      case int64_t{35}:
      case int64_t{36}:
      case int64_t{37}:
      case int64_t{38}:
      case int64_t{40}:
      case int64_t{42}:
      case int64_t{44}:
      case int64_t{187}:
      case int64_t{56}:
      case int64_t{57}:
      case int64_t{58}:
      case int64_t{61}:
      case int64_t{62}:
      case int64_t{67}:
      case int64_t{69}:
      case int64_t{70}:
      case int64_t{77}:
      case int64_t{78}:
      case int64_t{189}:
      case int64_t{80}:
      case int64_t{84}:
      case int64_t{93}:
      case int64_t{120}:
      case int64_t{132}:
      case int64_t{135}:
      case int64_t{137}:
      case int64_t{183}:
      case int64_t{138}:
      case int64_t{207}:
      case int64_t{139}:
      case int64_t{141}:
      case int64_t{143}:
      case int64_t{148}:
      case int64_t{163}:
      case int64_t{177}:
      {
        return (al_nth(int64_t{1}, ins) == int64_t{4});
      }
      default: break;
    }
  }
  return nullptr;
}

/// Worklist walk over instruction indices reachable from the entry without crossing a frame push `(18 5)`: true when
/// none of them grows the stack and every transfer is understood (body labels, external error/tail exits, returns).
// local
// !unique: seen: !map
[[nodiscard]] AlVal xa_be_x64_gs_reach_ok_p(auto iv, auto n, auto lbl_pos, auto wl, AlMap seen, auto budget) {
  if (al_is_null(wl)) {
    return true;
  } else if (al_has(seen, al_head(wl))) {
    return xa_be_x64_gs_reach_ok_p(iv, n, lbl_pos, al_tail(wl), seen, budget);
  } else {
    return xa_be_x64_gs_reach_walk(
      iv,
      n,
      lbl_pos,
      xa_be_x64_sh_path_body(iv, n, al_head(wl)),
      al_tail(wl),
      al_put(seen, al_head(wl), true),
      budget
    );
  }
}

/// Straight-line part of `xa-be-x64-gs-reach-ok-p` from index `i`; a label already covered ends the path.
// local
// !unique: seen: !map
[[nodiscard]] AlVal xa_be_x64_gs_reach_walk(auto iv, auto n, auto lbl_pos, auto i, auto wl, AlMap seen, auto budget) {
  if ((budget <= int64_t{0}) || (i >= n)) {
    return nullptr;
  } else {
    const auto ins = al_vec_ref(iv, i);
    const auto op = al_head(ins);
    const auto b1 = al_fx_sub(budget, int64_t{1});
    if (op == int64_t{0}) {
      if (al_has(seen, i)) {
        return xa_be_x64_gs_reach_ok_p(iv, n, lbl_pos, wl, seen, b1);
      } else {
        return xa_be_x64_gs_reach_walk(
          iv,
          n,
          lbl_pos,
          al_fx_add(i, int64_t{1}),
          wl,
          al_put(seen, i, true),
          b1
        );
      }
    } else if (al_truthy(xa_be_x64_gs_push_rbp_p(ins))) {
      return xa_be_x64_gs_reach_ok_p(iv, n, lbl_pos, wl, seen, b1);
    } else if (al_truthy(xa_be_x64_gs_grow_p(ins))) {
      return nullptr;
    } else if ((op == int64_t{5}) || (op == int64_t{6})) {
      const auto tgt = al_nth(int64_t{2}, ins);
      const auto ti = al_get(lbl_pos, tgt);
      if (!al_is_null(ti)) {
        return xa_be_x64_gs_reach_walk(
          iv,
          n,
          lbl_pos,
          al_fx_add(i, int64_t{1}),
          al_cons(ti, wl),
          seen,
          b1
        );
      } else if (al_truthy(xa_be_x64_peep_local_lbl_p(tgt))) {
        return nullptr;
      } else {
        return xa_be_x64_gs_reach_walk(iv, n, lbl_pos, al_fx_add(i, int64_t{1}), wl, seen, b1);
      }
    } else if ((op == int64_t{7}) || (op == int64_t{8})) {
      const auto tgt = al_nth(int64_t{1}, ins);
      const auto ti = al_get(lbl_pos, tgt);
      if (!al_is_null(ti)) {
        return xa_be_x64_gs_reach_ok_p(iv, n, lbl_pos, al_cons(ti, wl), seen, b1);
      } else if (al_truthy(xa_be_x64_peep_local_lbl_p(tgt))) {
        return nullptr;
      } else {
        return xa_be_x64_gs_reach_ok_p(iv, n, lbl_pos, wl, seen, b1);
      }
    } else if ((op == int64_t{21}) ||
      ((op == int64_t{75}) && al_truthy(xa_be_x64_sh_pause_exit_p(iv, i)))) {
      return xa_be_x64_gs_reach_ok_p(iv, n, lbl_pos, wl, seen, b1);
    } else if (op == int64_t{60}) {
      return nullptr;
    } else {
      return xa_be_x64_gs_reach_walk(iv, n, lbl_pos, al_fx_add(i, int64_t{1}), wl, seen, b1);
    }
  }
}

/// Collect the indices of every frame push `(18 5)` in `iv`, requiring each to be followed by `mov rbp, rsp`;
/// returns -1 on a malformed frame push.
[[nodiscard]] AlVal xa_be_x64_gs_pushes(auto iv, auto i, auto n, auto acc) {
  if (i >= n) {
    return acc;
  } else if (al_truthy(xa_be_x64_gs_push_rbp_p(al_vec_ref(iv, i)))) {
    if ((al_fx_add(i, int64_t{1}) < n) &&
      al_truthy(xa_be_x64_rtc_ins3_p(
        al_vec_ref(iv, al_fx_add(i, int64_t{1})),
        int64_t{1},
        int64_t{5},
        int64_t{4}
      ))) {
      return xa_be_x64_gs_pushes(iv, al_fx_add(i, int64_t{1}), n, al_cons(i, acc));
    } else {
      return int64_t{-1};
    }
  } else {
    return xa_be_x64_gs_pushes(iv, al_fx_add(i, int64_t{1}), n, acc);
  }
}

/// True when the flags register is dead at index `i`: every forward path rewrites RFLAGS before a conditional
/// branch, cmov, setcc or carry use reads them (bounded; unknown transfers fail closed).
// local
// !unique: seen: !map
[[nodiscard]] AlVal xa_be_x64_gs_flags_dead_p(auto iv, auto n, auto lbl_pos, auto wl, AlMap seen, auto budget) {
  if (al_is_null(wl)) {
    return true;
  } else if (al_has(seen, al_head(wl))) {
    return xa_be_x64_gs_flags_dead_p(iv, n, lbl_pos, al_tail(wl), seen, budget);
  } else {
    return xa_be_x64_gs_flags_walk(
      iv,
      n,
      lbl_pos,
      xa_be_x64_sh_path_body(iv, n, al_head(wl)),
      al_tail(wl),
      al_put(seen, al_head(wl), true),
      budget
    );
  }
}

/// Straight-line part of `xa-be-x64-gs-flags-dead-p` from index `i`; a label already covered ends the path.
// local
// !unique: seen: !map
[[nodiscard]] AlVal xa_be_x64_gs_flags_walk(auto iv, auto n, auto lbl_pos, auto i, auto wl, AlMap seen, auto budget) {
  if ((budget <= int64_t{0}) || (i >= n)) {
    return nullptr;
  } else {
    const auto ins = al_vec_ref(iv, i);
    const auto op = al_head(ins);
    const auto b1 = al_fx_sub(budget, int64_t{1});
    if (op == int64_t{0}) {
      if (al_has(seen, i)) {
        return xa_be_x64_gs_flags_dead_p(iv, n, lbl_pos, wl, seen, b1);
      } else {
        return xa_be_x64_gs_flags_walk(
          iv,
          n,
          lbl_pos,
          al_fx_add(i, int64_t{1}),
          wl,
          al_put(seen, i, true),
          b1
        );
      }
    } else if ((op == int64_t{51}) || (op == int64_t{191})) {
      return xa_be_x64_gs_flags_walk(iv, n, lbl_pos, al_fx_add(i, int64_t{1}), wl, seen, b1);
    } else if ((op == int64_t{5}) || (op == int64_t{6}) || (op == int64_t{60})) {
      return nullptr;
    } else if ((op == int64_t{7}) || (op == int64_t{8})) {
      const auto tgt = al_nth(int64_t{1}, ins);
      const auto ti = al_get(lbl_pos, tgt);
      if (!al_is_null(ti)) {
        return xa_be_x64_gs_flags_dead_p(iv, n, lbl_pos, al_cons(ti, wl), seen, b1);
      } else if (al_truthy(xa_be_x64_peep_local_lbl_p(tgt))) {
        return nullptr;
      } else {
        return xa_be_x64_gs_flags_dead_p(iv, n, lbl_pos, wl, seen, b1);
      }
    } else if ((op == int64_t{21}) ||
      ((op == int64_t{75}) && al_truthy(xa_be_x64_sh_pause_exit_p(iv, i)))) {
      return xa_be_x64_gs_flags_dead_p(iv, n, lbl_pos, wl, seen, b1);
    } else {
      const auto u = xa_be_x64_lv_step(ins, int64_t{0}, nullptr, nullptr, nullptr, int64_t{61759});
      const auto a = xa_be_x64_lv_step(ins, int64_t{131071}, nullptr, nullptr, nullptr, int64_t{61759});
      if (!((u & int64_t{65536}) == int64_t{0})) {
        return nullptr;
      } else if ((a & int64_t{65536}) == int64_t{0}) {
        return xa_be_x64_gs_flags_dead_p(iv, n, lbl_pos, wl, seen, b1);
      } else {
        return xa_be_x64_gs_flags_walk(iv, n, lbl_pos, al_fx_add(i, int64_t{1}), wl, seen, b1);
      }
    }
  }
}

/// True when r11 and RFLAGS are dead at every frame-push index in `ps`.
[[nodiscard]] AlVal xa_be_x64_gs_clobber_ok_p(auto ps, auto iv, auto n, auto lbl_pos) {
  if (al_is_null(ps)) {
    return true;
  } else {
    const auto lc = xa_be_x64_gs_local_clobber(iv, al_head(ps), n, nullptr, nullptr, int64_t{24});
    if (al_eq(lc, al_sym("live"))) {
      return nullptr;
    } else if ((!(al_eq(lc, al_sym("dead")))) &&
      (!(al_truthy(xa_be_x64_sh_dead_p(
        iv,
        n,
        lbl_pos,
        al_sym("reg"),
        int64_t{11},
        nullptr,
        al_list(al_head(ps)),
        {},
        int64_t{512}
      ))))) {
      return nullptr;
    } else if ((!(al_eq(lc, al_sym("dead")))) &&
      (!(al_truthy(xa_be_x64_gs_flags_dead_p(iv, n, lbl_pos, al_list(al_head(ps)), {}, int64_t{512}))))) {
      return nullptr;
    } else {
      return xa_be_x64_gs_clobber_ok_p(al_tail(ps), iv, n, lbl_pos);
    }
  }
}

/// Straight-line r11/RFLAGS check from frame push index `i`: 'dead once both are written before any read, 'live on a
/// read first, 'unknown at control flow, a label or after `k` instructions (the caller then runs the CFG walks).
[[nodiscard]] AlVal xa_be_x64_gs_local_clobber(auto iv, auto i, auto n, auto r11_done, auto fl_done, auto k) {
  if ((i >= n) || (k <= int64_t{0})) {
    return al_sym("unknown");
  } else {
    const auto ins = al_vec_ref(iv, i);
    const auto op = al_head(ins);
    if (al_truthy([&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_is_int(xar_case_k)) {
        switch (al_int(xar_case_k)) {
          case int64_t{0}:
          case int64_t{5}:
          case int64_t{6}:
          case int64_t{7}:
          case int64_t{8}:
          case int64_t{21}:
          case int64_t{51}:
          case int64_t{191}:
          case int64_t{60}:
          case int64_t{75}:
          {
            return true;
          }
          default: break;
        }
      }
      return nullptr;
    }())) {
      return al_sym("unknown");
    } else {
      const auto u = xa_be_x64_lv_step(ins, int64_t{0}, nullptr, nullptr, nullptr, int64_t{61759});
      const auto a = xa_be_x64_lv_step(ins, int64_t{131071}, nullptr, nullptr, nullptr, int64_t{61759});
      if ((!al_truthy(r11_done)) && (!((u & int64_t{2048}) == int64_t{0}))) {
        return al_sym("live");
      } else if ((!al_truthy(fl_done)) && (!((u & int64_t{65536}) == int64_t{0}))) {
        return al_sym("live");
      } else {
        const auto r1 = al_or(r11_done, [&]() -> AlVal { return ((a & int64_t{2048}) == int64_t{0}); });
        const auto f1 = al_or(fl_done, [&]() -> AlVal { return ((a & int64_t{65536}) == int64_t{0}); });
        if (al_truthy(r1) && al_truthy(f1)) {
          return al_sym("dead");
        } else {
          return xa_be_x64_gs_local_clobber(
            iv,
            al_fx_add(i, int64_t{1}),
            n,
            r1,
            f1,
            al_fx_sub(k, int64_t{1})
          );
        }
      }
    }
  }
}

/// Rebuild `iv` from index `i` (dropping the entry guard at `g0 .. g0 + 2`) with the fast guard before each frame push.
[[nodiscard]] AlVal xa_be_x64_gs_rebuild(auto iv, auto i, auto n, auto g0, auto acc) {
  if (i >= n) {
    return al_reverse(acc);
  } else if ((i >= g0) && (i < al_fx_add(g0, int64_t{3}))) {
    return xa_be_x64_gs_rebuild(iv, al_fx_add(i, int64_t{1}), n, g0, acc);
  } else if (al_truthy(xa_be_x64_gs_push_rbp_p(al_vec_ref(iv, i)))) {
    return xa_be_x64_gs_rebuild(
      iv,
      al_fx_add(i, int64_t{1}),
      n,
      g0,
      al_cons(al_vec_ref(iv, i), al_cons(sexp(int64_t{5}, "be", "rt_sb_stack_err"), al_cons(sexp(int64_t{22}, int64_t{4}, int64_t{11}), al_cons(sexp(int64_t{70}, int64_t{11}, int64_t{504}), acc))))
    );
  } else {
    return xa_be_x64_gs_rebuild(
      iv,
      al_fx_add(i, int64_t{1}),
      n,
      g0,
      al_cons(al_vec_ref(iv, i), acc)
    );
  }
}

/// Cheap list precheck for guard sinking: the entry labels are followed by the fast guard, something other than the
/// frame push comes next, and some frame push exists later.
[[nodiscard]] AlVal xa_be_x64_gs_precheck(auto xs) {
  if (al_is_null(xs)) {
    return nullptr;
  } else if (al_head(al_head(xs)) == int64_t{0}) {
    return xa_be_x64_gs_precheck(al_tail(xs));
  } else {
    return al_and(
      al_is_pair(al_tail(xs)),
      [&]() -> AlVal {
        return al_and(
          al_is_pair(al_tail(al_tail(xs))),
          [&]() -> AlVal {
            return al_and(
              al_is_pair(al_tail(al_tail(al_tail(xs)))),
              [&]() -> AlVal {
                return al_and(
                  xa_be_x64_gs_fast_guard_p(al_head(xs), al_nth(int64_t{1}, xs), al_nth(int64_t{2}, xs)),
                  [&]() -> AlVal {
                    return al_and(
                      (!(al_truthy(xa_be_x64_gs_push_rbp_p(al_nth(int64_t{3}, xs))))),
                      [&]() -> AlVal {
                        return xa_be_x64_gs_has_push_p(al_tail(al_tail(al_tail(xs))));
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
}

/// True when `xs` contains a frame push `(18 5)`.
[[nodiscard]] AlVal xa_be_x64_gs_has_push_p(auto xs) {
  if (al_is_null(xs)) {
    return nullptr;
  } else if (al_truthy(xa_be_x64_gs_push_rbp_p(al_head(xs)))) {
    return true;
  } else {
    return xa_be_x64_gs_has_push_p(al_tail(xs));
  }
}

/// True for a frame push `push rbp` `(18 5)`.
[[nodiscard]] AlVal xa_be_x64_gs_push_rbp_p(auto ins) {
  return ((al_head(ins) == int64_t{18}) && (al_nth(int64_t{1}, ins) == int64_t{5}));
}

/// True when `a b c` are the 3-instruction fast stack guard `mov r11, gs:[504]; cmp rsp, r11; jbe rt_sb_stack_err`.
[[nodiscard]] AlVal xa_be_x64_gs_fast_guard_p(auto a, auto b, auto c) {
  return al_and(
    xa_be_x64_rtc_ins3_p(a, int64_t{70}, int64_t{11}, int64_t{504}),
    [&]() -> AlVal {
      return al_and(
        xa_be_x64_rtc_ins3_p(b, int64_t{22}, int64_t{4}, int64_t{11}),
        [&]() -> AlVal {
          return ((al_head(c) == int64_t{5}) &&
            al_equal(al_nth(int64_t{2}, c), "rt_sb_stack_err") &&
            al_equal(al_nth(int64_t{1}, c), "be"));
        }
      );
    }
  );
}

/// Index of the first non-label instruction of `iv` from `i`.
[[nodiscard]] AlVal xa_be_x64_gs_skip_lbls(auto iv, auto i, auto n) {
  if ((i < n) && (al_head(al_vec_ref(iv, i)) == int64_t{0})) {
    return xa_be_x64_gs_skip_lbls(iv, al_fx_add(i, int64_t{1}), n);
  } else {
    return i;
  }
}

/// Sink a function's entry fast guard onto its frame pushes when that leaves some path guard-free (outside sandbox
/// builds); otherwise return `ir` unchanged.
[[nodiscard]] AlVal xa_be_x64_guard_sink(auto ir, auto cmod) {
  if (al_is_null(ir) ||
    al_is_null(cmod) ||
    al_truthy(xa_cmod_sandbox_p(cmod)) ||
    (!al_truthy(xa_be_x64_gs_precheck(ir)))) {
    return ir;
  } else if (al_truthy(xa_be_x64_gs_traps_only_p(ir))) {
    return xa_be_x64_gs_sink_list(ir, nullptr, nullptr);
  } else {
    return xa_be_x64_guard_sink_cfg(ir);
  }
}

/// True when every stack-growing instruction of `xs` sits inside a trap frame `push rbp; mov rbp, rsp; call trap;
/// pause` (a frameless function whose only growth is its noreturn trap paths): there r11 and RFLAGS are dead at the
/// frame push (the trap call clobbers both and never returns), so the guard moves without any CFG walk.
[[nodiscard]] AlVal xa_be_x64_gs_traps_only_p(auto xs) {
  if (al_is_null(xs)) {
    return true;
  } else if (al_truthy(xa_be_x64_gs_push_rbp_p(al_head(xs)))) {
    return al_and(
      xa_be_x64_fgs_trap_frame_p(xs),
      [&]() -> AlVal {
        return xa_be_x64_gs_traps_only_p(al_tail(al_tail(al_tail(al_tail(xs)))));
      }
    );
  } else if (al_truthy(xa_be_x64_gs_grow_p(al_head(xs)))) {
    return nullptr;
  } else {
    return xa_be_x64_gs_traps_only_p(al_tail(xs));
  }
}

/// True when `xs` starts with a trap frame `(18 5) (1 5 4) (9 trap) (75)` calling a noreturn runtime trap.
[[nodiscard]] AlVal xa_be_x64_fgs_trap_frame_p(auto xs) {
  return al_and(
    al_is_pair(al_tail(xs)),
    [&]() -> AlVal {
      return al_and(
        xa_be_x64_rtc_ins3_p(al_nth(int64_t{1}, xs), int64_t{1}, int64_t{5}, int64_t{4}),
        [&]() -> AlVal {
          return al_and(
            al_is_pair(al_tail(al_tail(xs))),
            [&]() -> AlVal {
              return al_and(
                (al_head(al_nth(int64_t{2}, xs)) == int64_t{9}),
                [&]() -> AlVal {
                  return al_and(
                    xa_be_x64_gcd_noreturn_lbl_p(al_nth(int64_t{1}, al_nth(int64_t{2}, xs))),
                    [&]() -> AlVal {
                      return (al_is_pair(al_tail(al_tail(al_tail(xs)))) &&
                        (al_head(al_nth(int64_t{3}, xs)) == int64_t{75}));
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

/// Rebuild list `xs` without its entry guard (the first one seen, after the entry labels) and with the fast guard in
/// front of every frame push, onto reversed `acc`.
[[nodiscard]] AlVal xa_be_x64_gs_sink_list(auto xs, auto dropped, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else if ((!al_truthy(dropped)) && (al_head(al_head(xs)) == int64_t{70})) {
    return xa_be_x64_gs_sink_list(al_tail(al_tail(al_tail(xs))), true, acc);
  } else if (al_truthy(xa_be_x64_gs_push_rbp_p(al_head(xs)))) {
    return xa_be_x64_gs_sink_list(
      al_tail(xs),
      dropped,
      al_cons(al_head(xs), al_cons(sexp(int64_t{5}, "be", "rt_sb_stack_err"), al_cons(sexp(int64_t{22}, int64_t{4}, int64_t{11}), al_cons(sexp(int64_t{70}, int64_t{11}, int64_t{504}), acc))))
    );
  } else {
    return xa_be_x64_gs_sink_list(al_tail(xs), dropped, al_cons(al_head(xs), acc));
  }
}

/// Guard sinking for functions with framed regions: CFG walks prove that no stack growth is reachable before a frame
/// push and that r11 and RFLAGS are dead at every frame push.
[[nodiscard]] AlVal xa_be_x64_guard_sink_cfg(auto ir) {
  if (al_is_null(ir)) {
    return ir;
  } else {
    const auto iv = xa_air_list_to_vec(ir);
    const auto n = al_len(iv);
    const auto g0 = xa_be_x64_gs_skip_lbls(iv, int64_t{0}, n);
    if (!((al_fx_add(g0, int64_t{3}) < n) &&
      al_truthy(xa_be_x64_gs_fast_guard_p(
        al_vec_ref(iv, g0),
        al_vec_ref(iv, al_fx_add(g0, int64_t{1})),
        al_vec_ref(iv, al_fx_add(g0, int64_t{2}))
      )) &&
      (!(al_truthy(xa_be_x64_gs_push_rbp_p(al_vec_ref(iv, al_fx_add(g0, int64_t{3})))))))) {
      return ir;
    } else {
      const auto ps = xa_be_x64_gs_pushes(iv, al_fx_add(g0, int64_t{3}), n, nullptr);
      if ((!al_is_pair(ps)) || (xa_list_len(ps) > int64_t{64})) {
        return ir;
      } else {
        const auto lbl_pos = xa_be_x64_sh_body_lbl_pos(iv, al_fx_add(g0, int64_t{3}), n, {});
        if (al_truthy(xa_be_x64_gs_reach_ok_p(
            iv,
            n,
            lbl_pos,
            al_list(al_fx_add(g0, int64_t{3})),
            {},
            int64_t{4096}
          )) &&
          al_truthy(xa_be_x64_gs_clobber_ok_p(ps, iv, n, lbl_pos))) {
          return xa_be_x64_gs_rebuild(iv, int64_t{0}, n, g0, nullptr);
        } else {
          return ir;
        }
      }
    }
  }
}

/// Counts the `(blk-ref name ...)` operands naming each block anywhere in the worklist of operand trees, so a block
/// reached by any branch, switch arm or handler edge other than the one being examined is never treated as single-entry.
// local
[[nodiscard]] AlVal xa_be_x64_nzc_refs(auto stk, auto m) {
  if (al_is_null(stk)) {
    return m;
  } else if (!al_is_pair(al_head(stk))) {
    return xa_be_x64_nzc_refs(al_tail(stk), m);
  } else if (al_eq(al_head(al_head(stk)), al_sym("blk-ref")) && al_is_pair(al_tail(al_head(stk)))) {
    const auto nm = al_nth(int64_t{1}, al_head(stk));
    return xa_be_x64_nzc_refs(
      al_cons(al_tail(al_tail(al_head(stk))), al_tail(stk)),
      al_put(m, nm, al_fx_add(al_if(al_has(m, nm), [&]() { return al_get(m, nm); }, [&]() { return int64_t{0}; }), int64_t{1}))
    );
  } else {
    return xa_be_x64_nzc_refs(
      al_cons(al_head(al_head(stk)), al_cons(al_tail(al_head(stk)), al_tail(stk))),
      m
    );
  }
}

/// Pushes every instruction's and terminator's args of blocks i..n-1 onto acc, the worklist xa-be-x64-nzc-refs scans.
// local
[[nodiscard]] AlVal xa_be_x64_nzc_all_forms(auto blks, auto i, auto n, auto acc) {
  if (i >= n) {
    return acc;
  } else {
    const auto b = xa_air_v_blk_at(blks, i);
    const auto insts = xa_air_blk_insts(b);
    const auto tm = xa_air_blk_term(b);
    return xa_be_x64_nzc_all_forms(
      blks,
      al_fx_add(i, int64_t{1}),
      n,
      xa_be_x64_nzc_insts_forms(
        insts,
        int64_t{0},
        xa_air_v_ninsts(insts),
        al_if(al_is_null(tm), [&]() { return acc; }, [&]() { return al_cons(xa_air_term_args(tm), acc); })
      )
    );
  }
}

/// Pushes the operand lists of instructions i..n-1 of one block onto acc.
// local
[[nodiscard]] AlVal xa_be_x64_nzc_insts_forms(auto insts, auto i, auto n, auto acc) {
  if (i >= n) {
    return acc;
  } else {
    return xa_be_x64_nzc_insts_forms(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      al_cons(xa_air_inst_args(xa_air_v_inst_at(insts, i)), acc)
    );
  }
}

/// Maps every single-destination instruction's SSA name to that instruction (AIR-L defines each name once).
// local
[[nodiscard]] AlVal xa_be_x64_nzc_defs(auto blks, auto i, auto n, auto m) {
  if (i >= n) {
    return m;
  } else {
    const auto insts = xa_air_blk_insts(xa_air_v_blk_at(blks, i));
    return xa_be_x64_nzc_defs(
      blks,
      al_fx_add(i, int64_t{1}),
      n,
      xa_be_x64_nzc_defs_insts(insts, int64_t{0}, xa_air_v_ninsts(insts), m)
    );
  }
}

/// Adds the single-destination definitions of instructions i..n-1 to m.
// local
[[nodiscard]] AlVal xa_be_x64_nzc_defs_insts(auto insts, auto i, auto n, auto m) {
  if (i >= n) {
    return m;
  } else {
    const auto ins = xa_air_v_inst_at(insts, i);
    const auto ds = xa_air_inst_dsts(ins);
    return xa_be_x64_nzc_defs_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      al_if((al_is_pair(ds) && al_is_null(al_tail(ds))), [&]() { return al_put(m, xa_air_v_dst_name(al_head(ds)), ins); }, [&]() { return m; })
    );
  }
}

/// Splits an `l.ne`/`l.eq` of an i64 variable and an integer immediate (either order) into (var-name . k), else nil.
// local
[[nodiscard]] AlVal xa_be_x64_nzc_var_imm(auto args, auto valtbl) {
  const auto a = al_nth(int64_t{0}, args);
  const auto b = al_nth(int64_t{1}, args);
  if (al_eq(xa_air_v_op_tag(a), al_sym("var")) &&
    al_eq(xa_air_v_op_tag(b), al_sym("imm-i")) &&
    al_equal(al_str(xa_air_v_op_type(a, valtbl)), "i64")) {
    return al_cons(xa_air_v_op_arg1(a), xa_air_v_op_arg1(b));
  } else if (al_eq(xa_air_v_op_tag(b), al_sym("var")) &&
    al_eq(xa_air_v_op_tag(a), al_sym("imm-i")) &&
    al_equal(al_str(xa_air_v_op_type(b, valtbl)), "i64")) {
    return al_cons(xa_air_v_op_arg1(b), xa_air_v_op_arg1(a));
  } else {
    return nullptr;
  }
}

/// True when `v` is `(l.val.bits p)` of a proven fixnum `p` (low 3 bits zero, so `v != 0` iff `(v >> 3) != 0`).
// local
[[nodiscard]] AlVal xa_be_x64_nzc_fix_bits_p(auto v, auto defs, auto valtbl) {
  const auto vd = al_get(defs, v);
  const auto vargs = al_if(((!al_is_null(vd)) && al_equal(al_str(xa_air_inst_op(vd)), "l.val.bits")), [&]() { return xa_air_inst_args(vd); }, [&]() { return nullptr; });
  const auto p = al_if((al_is_pair(vargs) && al_eq(xa_air_v_op_tag(al_head(vargs)), al_sym("var"))), [&]() { return xa_air_v_op_arg1(al_head(vargs)); }, [&]() { return nullptr; });
  const auto vt = al_if(al_is_null(p), [&]() { return nullptr; }, [&]() { return al_get(valtbl, p); });
  const auto fs = al_if(al_is_pair(vt), [&]() { return al_nth(int64_t{2}, vt); }, [&]() { return nullptr; });
  const auto pd = al_if(al_is_null(p), [&]() { return nullptr; }, [&]() { return al_get(defs, p); });
  return al_and(
    (!al_is_null(p)),
    [&]() -> AlVal {
      return al_or(
        xa_air_v_has_fact_p(fs, "fix"),
        [&]() -> AlVal {
          return ((!al_is_null(pd)) && al_equal(al_str(xa_air_inst_op(pd)), "l.fix.word"));
        }
      );
    }
  );
}

/// True when i64 instruction `ins` computes zero exactly when var v equals k: `v ^ k`, `v - k`, `v + (-k)`,
/// `~v` for k = -1, or `(l.sar v 3)` when `v-fix-p` proves low 3 bits of `v` zero (`k = 0`).
// local
[[nodiscard]] AlVal xa_be_x64_nzc_diff_p(auto ins, auto v, auto k, auto v_fix_p) {
  const auto op = al_str(xa_air_inst_op(ins));
  const auto args = xa_air_inst_args(ins);
  const auto a = al_nth(int64_t{0}, args);
  const auto b = al_nth(int64_t{1}, args);
  const auto a_v = (al_eq(xa_air_v_op_tag(a), al_sym("var")) && al_equal(xa_air_v_op_arg1(a), v));
  const auto b_v = (al_eq(xa_air_v_op_tag(b), al_sym("var")) && al_equal(xa_air_v_op_arg1(b), v));
  const auto a_k = (al_eq(xa_air_v_op_tag(a), al_sym("imm-i")) && (xa_air_v_op_arg1(a) == k));
  const auto b_k = (al_eq(xa_air_v_op_tag(b), al_sym("imm-i")) && (xa_air_v_op_arg1(b) == k));
  if (!(al_equal(al_str(xa_air_v_dst_type(al_head(xa_air_inst_dsts(ins)))), "i64"))) {
    return nullptr;
  } else if (al_equal(op, "l.xor")) {
    return al_or(
      al_and(a_v, [&]() -> AlVal { return b_k; }),
      [&]() -> AlVal {
        return al_and(b_v, [&]() -> AlVal { return a_k; });
      }
    );
  } else if (al_equal(op, "l.sub")) {
    return al_and(a_v, [&]() -> AlVal { return b_k; });
  } else if (al_equal(op, "l.add")) {
    return al_or(
      al_and(
        a_v,
        [&]() -> AlVal {
          return (al_eq(xa_air_v_op_tag(b), al_sym("imm-i")) && ((xa_air_v_op_arg1(b) + k) == int64_t{0}));
        }
      ),
      [&]() -> AlVal {
        return al_and(
          b_v,
          [&]() -> AlVal {
            return (al_eq(xa_air_v_op_tag(a), al_sym("imm-i")) && ((xa_air_v_op_arg1(a) + k) == int64_t{0}));
          }
        );
      }
    );
  } else if (al_equal(op, "l.not")) {
    return al_and(a_v, [&]() -> AlVal { return (k == int64_t{-1}); });
  } else if (al_equal(op, "l.sar")) {
    return al_and(
      v_fix_p,
      [&]() -> AlVal {
        return al_and(
          a_v,
          [&]() -> AlVal {
            return (al_eq(xa_air_v_op_tag(b), al_sym("imm-i")) && (xa_air_v_op_arg1(b) == int64_t{3}));
          }
        );
      }
    );
  } else {
    return nullptr;
  }
}

/// Scans the instructions of a single-entry block in which v != k holds, adding to res the destination of each i64
/// `l.ctz` whose operand is v (k = 0) or an earlier value of the block that is zero only when v = k.
// local
[[nodiscard]] AlVal xa_be_x64_nzc_scan(auto insts, auto i, auto n, auto v, auto k, auto v_fix_p, auto nzs, auto res) {
  if (i >= n) {
    return res;
  } else {
    const auto ins = xa_air_v_inst_at(insts, i);
    const auto ds = xa_air_inst_dsts(ins);
    const auto d = al_if((al_is_pair(ds) && al_is_null(al_tail(ds))), [&]() { return al_head(ds); }, [&]() { return nullptr; });
    const auto args = xa_air_inst_args(ins);
    const auto a = al_if(al_is_pair(args), [&]() { return al_head(args); }, [&]() { return nullptr; });
    if (al_is_null(d)) {
      return xa_be_x64_nzc_scan(insts, al_fx_add(i, int64_t{1}), n, v, k, v_fix_p, nzs, res);
    } else if (al_equal(al_str(xa_air_inst_op(ins)), "l.ctz") &&
      al_eq(xa_air_v_op_tag(a), al_sym("var")) &&
      al_equal(al_str(xa_air_v_dst_type(d)), "i64") &&
      al_has(nzs, xa_air_v_op_arg1(a))) {
      return xa_be_x64_nzc_scan(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        v,
        k,
        v_fix_p,
        nzs,
        al_put(res, xa_air_v_dst_name(d), true)
      );
    } else if (al_truthy(xa_be_x64_nzc_diff_p(ins, v, k, v_fix_p))) {
      return xa_be_x64_nzc_scan(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        v,
        k,
        v_fix_p,
        al_put(nzs, xa_air_v_dst_name(d), true),
        res
      );
    } else {
      return xa_be_x64_nzc_scan(insts, al_fx_add(i, int64_t{1}), n, v, k, v_fix_p, nzs, res);
    }
  }
}

/// For block i ending in `br c T F` with c = `v != k` (or `v == k`), scans the arm where v != k when that arm is not
/// the entry block, is not the other arm too, and has exactly one incoming reference (this branch).
// local
[[nodiscard]] AlVal xa_be_x64_nzc_blk(auto blks, auto i, auto defs, auto refs, auto valtbl, auto entry, auto res) {
  const auto tm = xa_air_blk_term(xa_air_v_blk_at(blks, i));
  const auto targs = al_if((!al_is_null(tm)), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
  const auto c = al_if(al_is_pair(targs), [&]() { return al_head(targs); }, [&]() { return nullptr; });
  const auto cdef = [&]() -> AlVal {
    if ((!al_is_null(tm)) &&
      al_equal(al_str(xa_air_term_op(tm)), "br") &&
      al_eq(xa_air_v_op_tag(c), al_sym("var")) &&
      al_has(defs, xa_air_v_op_arg1(c))) {
      return al_get(defs, xa_air_v_op_arg1(c));
    } else {
      return nullptr;
    }
  }();
  const auto cop = al_if(al_is_null(cdef), [&]() { return ""; }, [&]() { return al_str(xa_air_inst_op(cdef)); });
  const auto vk = al_if((al_equal(cop, "l.ne") || al_equal(cop, "l.eq")), [&]() { return xa_be_x64_nzc_var_imm(xa_air_inst_args(cdef), valtbl); }, [&]() { return nullptr; });
  const auto tn = al_if(al_is_null(vk), [&]() { return nullptr; }, [&]() { return xa_air_v_op_arg1(al_nth(int64_t{1}, targs)); });
  const auto fn = al_if(al_is_null(vk), [&]() { return nullptr; }, [&]() { return xa_air_v_op_arg1(al_nth(int64_t{2}, targs)); });
  const auto sn = al_if(al_equal(cop, "l.ne"), [&]() { return tn; }, [&]() { return fn; });
  if (al_is_null(vk) ||
    (!al_is_str(tn)) ||
    (!al_is_str(fn)) ||
    al_equal(tn, fn) ||
    al_equal(sn, entry) ||
    (!(al_has(refs, sn))) ||
    (!(al_get(refs, sn) == int64_t{1}))) {
    return res;
  } else {
    return xa_be_x64_nzc_target(
      blks,
      int64_t{0},
      xa_air_v_nblks(blks),
      sn,
      al_head(vk),
      al_tail(vk),
      al_and(
        (al_tail(vk) == int64_t{0}),
        [&]() -> AlVal {
          return xa_be_x64_nzc_fix_bits_p(al_head(vk), defs, valtbl);
        }
      ),
      res
    );
  }
}

/// Finds block sn and scans it with v != k known (an initial nonzero set {v} when k = 0).
// local
[[nodiscard]] AlVal xa_be_x64_nzc_target(auto blks, auto j, auto n, auto sn, auto v, auto k, auto v_fix_p, auto res) {
  if (j >= n) {
    return res;
  } else if (al_equal(xa_air_blk_name(xa_air_v_blk_at(blks, j)), sn)) {
    const auto insts = xa_air_blk_insts(xa_air_v_blk_at(blks, j));
    return xa_be_x64_nzc_scan(
      insts,
      int64_t{0},
      xa_air_v_ninsts(insts),
      v,
      k,
      v_fix_p,
      al_if((k == int64_t{0}), [&]() { return al_put(AlMap{}, v, true); }, [&]() { return AlMap{}; }),
      res
    );
  } else {
    return xa_be_x64_nzc_target(blks, al_fx_add(j, int64_t{1}), n, sn, v, k, v_fix_p, res);
  }
}

/// Applies xa-be-x64-nzc-blk to blocks i..n-1.
// local
[[nodiscard]] AlVal xa_be_x64_nzc_blks(auto blks, auto i, auto n, auto defs, auto refs, auto valtbl, auto entry, auto res) {
  if (i >= n) {
    return res;
  } else {
    return xa_be_x64_nzc_blks(
      blks,
      al_fx_add(i, int64_t{1}),
      n,
      defs,
      refs,
      valtbl,
      entry,
      xa_be_x64_nzc_blk(blks, i, defs, refs, valtbl, entry, res)
    );
  }
}

/// True when some instruction of blocks i..n-1 is an `l.ctz` (so functions without one skip the analysis).
// local
[[nodiscard]] AlVal xa_be_x64_nzc_has_ctz_p(auto blks, auto i, auto n) {
  if (i >= n) {
    return nullptr;
  } else if (al_truthy(xa_be_x64_nzc_insts_ctz_p(
    xa_air_blk_insts(xa_air_v_blk_at(blks, i)),
    int64_t{0},
    xa_air_v_ninsts(xa_air_blk_insts(xa_air_v_blk_at(blks, i)))
  ))) {
    return true;
  } else {
    return xa_be_x64_nzc_has_ctz_p(blks, al_fx_add(i, int64_t{1}), n);
  }
}

/// True when one of instructions i..n-1 is an `l.ctz`.
// local
[[nodiscard]] AlVal xa_be_x64_nzc_insts_ctz_p(auto insts, auto i, auto n) {
  if (i >= n) {
    return nullptr;
  } else if (al_equal(al_str(xa_air_inst_op(xa_air_v_inst_at(insts, i))), "l.ctz")) {
    return true;
  } else {
    return xa_be_x64_nzc_insts_ctz_p(insts, al_fx_add(i, int64_t{1}), n);
  }
}

/// Map of the `l.ctz` destinations whose i64 operand is nonzero on every path: the ctz sits in the sole successor
/// reached when a dominating `v != k` branch holds, and its operand is v (k = 0) or a value zero only at v = k.
/// Returns nil for functions without l.ctz. The x86-64 backend then emits a bare tzcnt (op 189).
[[nodiscard]] AlVal xa_be_x64_nz_ctz_map(auto air_fn) {
  const auto blks = xa_air_fn_blocks(air_fn);
  const auto n = xa_air_v_nblks(blks);
  if ((n == int64_t{0}) || (!(al_truthy(xa_be_x64_nzc_has_ctz_p(blks, int64_t{0}, n))))) {
    return nullptr;
  } else {
    const auto refs = xa_be_x64_nzc_refs(xa_be_x64_nzc_all_forms(blks, int64_t{0}, n, nullptr), AlMap{});
    const auto defs = xa_be_x64_nzc_defs(blks, int64_t{0}, n, AlMap{});
    return xa_be_x64_nzc_blks(
      blks,
      int64_t{0},
      n,
      defs,
      refs,
      xa_air_fn_valtbl(air_fn),
      xa_air_blk_name(xa_air_v_blk_at(blks, int64_t{0})),
      AlMap{}
    );
  }
}

/// True when ctx (slot 14, xa-be-x64-nz-ctz-map) proves the source of the `l.ctz` with destination d0 nonzero.
[[nodiscard]] AlVal xa_be_x64_nz_ctz_p(auto ctx, auto d0) {
  const auto m = al_if((al_len(ctx) > int64_t{14}), [&]() { return al_at_c<14>(ctx); }, [&]() { return nullptr; });
  return ((!al_is_null(m)) && al_has(m, xa_air_v_dst_name(d0)));
}

/// MIR ALU opcode (23 add, 24 sub, 25 or, 26 and, 27 xor) of an i64 combine whose one operand is var w (the left
/// one for sub), or 0.
// local
[[nodiscard]] AlVal xa_be_x64_rmw_op(auto ins, auto w) {
  const auto op = al_str(xa_air_inst_op(ins));
  const auto args = xa_air_inst_args(ins);
  const auto a = al_nth(int64_t{0}, args);
  const auto b = al_nth(int64_t{1}, args);
  const auto a_w = (al_eq(xa_air_v_op_tag(a), al_sym("var")) && al_equal(xa_air_v_op_arg1(a), w));
  const auto b_w = (al_eq(xa_air_v_op_tag(b), al_sym("var")) && al_equal(xa_air_v_op_arg1(b), w));
  const auto code = [&]() -> AlVal {
    if (al_equal(op, "l.add")) {
      return int64_t{23};
    } else if (al_equal(op, "l.sub")) {
      return int64_t{24};
    } else if (al_equal(op, "l.or")) {
      return int64_t{25};
    } else if (al_equal(op, "l.and")) {
      return int64_t{26};
    } else if (al_equal(op, "l.xor")) {
      return int64_t{27};
    } else {
      return int64_t{0};
    }
  }();
  if ((code == int64_t{0}) || (al_truthy(a_w) && al_truthy(b_w))) {
    return int64_t{0};
  } else if (code == int64_t{24}) {
    if (al_truthy(a_w)) {
      return int64_t{24};
    } else {
      return int64_t{0};
    }
  } else if (al_truthy(a_w) || al_truthy(b_w)) {
    return code;
  } else {
    return int64_t{0};
  }
}

/// True for the AIR-L ops that may sit between the fused load and its combine: register-only and unable to trap,
/// store or call, so delaying the load past them changes nothing.
// local
[[nodiscard]] AlVal xa_be_x64_rmw_pure_p(auto ins) {
  return xa_air_rt_in_list_p(
    al_str(xa_air_inst_op(ins)),
    sexp(
      "l.add",
      "l.sub",
      "l.mul",
      "l.and",
      "l.or",
      "l.xor",
      "l.shl",
      "l.shr",
      "l.sar",
      "l.not",
      "l.neg",
      "l.ctz",
      "l.clz",
      "l.popcnt",
      "l.eq",
      "l.ne",
      "l.lt",
      "l.le",
      "l.gt",
      "l.ge",
      "l.ult",
      "l.ule",
      "l.ugt",
      "l.uge",
      "l.zext",
      "l.sext",
      "l.trunc"
    )
  );
}

/// Index of the combine using w within the next `fuel` instructions after i (all pure until then), or -1.
// local
[[nodiscard]] AlVal xa_be_x64_rmw_find_op(auto insts, auto k, auto n, auto w, auto fuel) {
  if ((k >= n) || (fuel <= int64_t{0})) {
    return int64_t{-1};
  } else if (xa_be_x64_rmw_op(xa_air_v_inst_at(insts, k), w) > int64_t{0}) {
    return k;
  } else if (al_truthy(xa_be_x64_rmw_pure_p(xa_air_v_inst_at(insts, k)))) {
    return xa_be_x64_rmw_find_op(
      insts,
      al_fx_add(k, int64_t{1}),
      n,
      w,
      al_fx_sub(fuel, int64_t{1})
    );
  } else {
    return int64_t{-1};
  }
}

/// GPR of var operand o under the function's allocation, or -1 when it is not a register-resident var.
// local
[[nodiscard]] AlVal xa_be_x64_rmw_gpr(auto o, auto ctx) {
  if (al_eq(xa_air_v_op_tag(o), al_sym("var"))) {
    return xa_be_x64_op_gpr_id(
      xa_be_x64_vreg_loc(
        xa_air_v_op_arg1(o),
        al_at_c<2>(ctx),
        al_at_c<3>(ctx),
        al_at_c<4>(ctx)
      )
    );
  } else {
    return int64_t{-1};
  }
}

/// True when `ins` is a plain i64 `l.load`/`l.store` whose first two non-type operands are vars named p and o.
// local
[[nodiscard]] AlVal xa_be_x64_rmw_mem_p(auto ins, auto opname, auto p, auto o) {
  const auto args = xa_air_inst_args(ins);
  return (al_equal(al_str(xa_air_inst_op(ins)), opname) &&
    al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-type")) &&
    al_equal(al_str(xa_air_v_op_arg1(al_head(args))), "i64") &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, args)), al_sym("var")) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, args)), al_sym("var")) &&
    (al_is_null(p) ||
      (al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, args)), p) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, args)), o))));
}

/// Records one fusible triple starting at load index i of a block in m: the load and combine are skipped and the
/// store becomes `(op [b+i], x)`. Requires single-use i64 results, the combine directly before the store, the same
/// register-resident base/offset vars on both memory ops, and only pure ops between load and combine.
// local
[[nodiscard]] AlVal xa_be_x64_rmw_at(auto insts, auto i, auto n, auto ctx, auto m) {
  const auto ld = xa_air_v_inst_at(insts, i);
  const auto ds = xa_air_inst_dsts(ld);
  if (!(al_is_pair(ds) &&
    al_is_null(al_tail(ds)) &&
    al_equal(al_str(xa_air_v_dst_type(al_head(ds))), "i64") &&
    al_truthy(xa_be_x64_rmw_mem_p(ld, "l.load", nullptr, nullptr)))) {
    return m;
  } else {
    const auto w = xa_air_v_dst_name(al_head(ds));
    const auto args = xa_air_inst_args(ld);
    const auto p = xa_air_v_op_arg1(al_nth(int64_t{1}, args));
    const auto o = xa_air_v_op_arg1(al_nth(int64_t{2}, args));
    const auto k = al_if(al_equal(xa_be_x64_use_cnt(al_at_c<8>(ctx), w), int64_t{1}), [&]() { return xa_be_x64_rmw_find_op(insts, al_fx_add(i, int64_t{1}), n, w, int64_t{8}); }, [&]() { return int64_t{-1}; });
    const auto a = al_if((k >= int64_t{0}), [&]() { return xa_air_v_inst_at(insts, k); }, [&]() { return nullptr; });
    const auto ads = al_if(al_is_null(a), [&]() { return nullptr; }, [&]() { return xa_air_inst_dsts(a); });
    const auto nw = [&]() -> AlVal {
      if (al_is_pair(ads) &&
        al_is_null(al_tail(ads)) &&
        al_equal(al_str(xa_air_v_dst_type(al_head(ads))), "i64")) {
        return xa_air_v_dst_name(al_head(ads));
      } else {
        return nullptr;
      }
    }();
    const auto s = al_if(((!al_is_null(nw)) && (al_fx_add(k, int64_t{1}) < n)), [&]() { return xa_air_v_inst_at(insts, al_fx_add(k, int64_t{1})); }, [&]() { return nullptr; });
    const auto sv = al_if(al_is_null(s), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{3}, xa_air_inst_args(s)); });
    const auto bg = xa_be_x64_rmw_gpr(al_nth(int64_t{1}, args), ctx);
    const auto ig = xa_be_x64_rmw_gpr(al_nth(int64_t{2}, args), ctx);
    if (!((!al_is_null(s)) &&
      al_truthy(xa_be_x64_rmw_mem_p(s, "l.store", p, o)) &&
      al_eq(xa_air_v_op_tag(sv), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(sv), nw) &&
      al_equal(xa_be_x64_use_cnt(al_at_c<8>(ctx), nw), int64_t{1}) &&
      (al_truthy(xa_be_x64_sib_regs_ok_p(bg, ig)) || al_truthy(xa_be_x64_sib_regs_ok_p(ig, bg))))) {
      return m;
    } else {
      const auto aargs = xa_air_inst_args(a);
      const auto x = [&]() -> AlVal {
        if (al_eq(xa_air_v_op_tag(al_head(aargs)), al_sym("var")) &&
          al_equal(xa_air_v_op_arg1(al_head(aargs)), w)) {
          return al_nth(int64_t{1}, aargs);
        } else {
          return al_head(aargs);
        }
      }();
      const auto swap = (!(al_truthy(xa_be_x64_sib_regs_ok_p(bg, ig))));
      if (!(al_eq(xa_air_v_op_tag(x), al_sym("var")) ||
        (al_eq(xa_air_v_op_tag(x), al_sym("imm-i")) &&
          al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(x)))))) {
        return m;
      } else {
        return al_put(al_put(al_put(m, al_cat("s:", w), true), al_cat("s:", nw), true), al_cat("r:", nw), al_list(
          al_if(al_truthy(swap), [&]() { return ig; }, [&]() { return bg; }),
          al_if(al_truthy(swap), [&]() { return bg; }, [&]() { return ig; }),
          x,
          xa_be_x64_rmw_op(a, w)
        ));
      }
    }
  }
}

/// Scans instructions i..n-1 of one block for fusible read-modify-write triples.
// local
[[nodiscard]] AlVal xa_be_x64_rmw_insts(auto insts, auto i, auto n, auto ctx, auto m) {
  if (i >= n) {
    return m;
  } else {
    return xa_be_x64_rmw_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      ctx,
      xa_be_x64_rmw_at(insts, i, n, ctx, m)
    );
  }
}

/// Scans blocks i..n-1.
// local
[[nodiscard]] AlVal xa_be_x64_rmw_blks(auto blks, auto i, auto n, auto ctx, auto m) {
  if (i >= n) {
    return m;
  } else {
    const auto insts = xa_air_blk_insts(xa_air_v_blk_at(blks, i));
    return xa_be_x64_rmw_blks(
      blks,
      al_fx_add(i, int64_t{1}),
      n,
      ctx,
      xa_be_x64_rmw_insts(insts, int64_t{0}, xa_air_v_ninsts(insts), ctx, m)
    );
  }
}

/// Map of the fused read-modify-write triples of a function (keys "s:<load or combine dst>" are skipped,
/// "r:<combine dst>" gives the store's `(base-gpr idx-gpr x-operand alu-op)`), or nil when there is none.
[[nodiscard]] AlVal xa_be_x64_rmw_map(auto air_fn, auto ctx) {
  const auto blks = xa_air_fn_blocks(air_fn);
  const auto m = xa_be_x64_rmw_blks(blks, int64_t{0}, xa_air_v_nblks(blks), ctx, AlMap{});
  if (al_len(m) == int64_t{0}) {
    return nullptr;
  } else {
    return m;
  }
}

/// True for the ALU opcodes a read-modify-write (190) may name.
[[nodiscard]] AlVal xa_be_x64_rmw_alu_p(auto op) {
  return (al_is_int(op) && (!al_is_f64(op)) && (op >= int64_t{23}) && (op <= int64_t{27}));
}

/// The fusion entry of AIR instruction ins (ctx slot 15): 'skip for a fused load or combine, the store's entry for a
/// fused store, else nil.
[[nodiscard]] AlVal xa_be_x64_rmw_entry(auto ctx, auto ins) {
  const auto m = al_if((al_len(ctx) > int64_t{15}), [&]() { return al_at_c<15>(ctx); }, [&]() { return nullptr; });
  if (al_is_null(m)) {
    return nullptr;
  } else {
    const auto ds = xa_air_inst_dsts(ins);
    if (al_is_pair(ds) &&
      al_is_null(al_tail(ds)) &&
      al_has(m, al_cat("s:", xa_air_v_dst_name(al_head(ds))))) {
      return al_sym("skip");
    } else if (al_is_null(ds) &&
      al_equal(al_str(xa_air_inst_op(ins)), "l.store") &&
      al_is_pair(al_tail(al_tail(al_tail(xa_air_inst_args(ins))))) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{3}, xa_air_inst_args(ins))), al_sym("var"))) {
      return al_get(m, al_cat("r:", xa_air_v_op_arg1(al_nth(int64_t{3}, xa_air_inst_args(ins)))));
    } else {
      return nullptr;
    }
  }
}

/// True when one of instructions i..j-1 (below n) belongs to a fused read-modify-write triple, so no lookahead
/// fusion may consume it (its load or combine is skipped and its store reads the operands' registers).
[[nodiscard]] AlVal xa_be_x64_rmw_near_p(auto ctx, auto insts, auto i, auto j, auto n) {
  if ((i >= j) || (i >= n) || (!(al_len(ctx) > int64_t{15})) || al_is_null(al_at_c<15>(ctx))) {
    return nullptr;
  } else if (!(al_is_null(xa_be_x64_rmw_entry(ctx, xa_air_v_inst_at(insts, i))))) {
    return true;
  } else {
    return xa_be_x64_rmw_near_p(ctx, insts, al_fx_add(i, int64_t{1}), j, n);
  }
}

/// Emits a fused store `(190 b i x 0 op)`, loading an immediate or spilled combine operand into r11 first.
[[nodiscard]] AlVal xa_be_x64_emit_rmw(auto e, auto ctx, auto st) {
  const auto x = al_nth(int64_t{2}, e);
  const auto xg = xa_be_x64_rmw_gpr(x, ctx);
  if (xg >= int64_t{0}) {
    return xa_be_x64_emit(
      al_list(
        int64_t{190},
        al_nth(int64_t{0}, e),
        al_nth(int64_t{1}, e),
        xg,
        int64_t{0},
        al_nth(int64_t{3}, e)
      ),
      st
    );
  } else {
    [[maybe_unused]] const auto _x_th_1 = st;
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(
      x,
      int64_t{11},
      al_at_c<2>(ctx),
      al_at_c<3>(ctx),
      al_at_c<4>(ctx),
      nullptr,
      al_at_c<1>(ctx),
      _x_th_1
    );
    return xa_be_x64_emit(
      al_list(
        int64_t{190},
        al_nth(int64_t{0}, e),
        al_nth(int64_t{1}, e),
        int64_t{11},
        int64_t{0},
        al_nth(int64_t{3}, e)
      ),
      _x_th_2
    );
  }
}

/// Map each block id to the ids of its distinct CFG predecessors (terminator and `h.catch.enter` successors).
// !unique: acc: !map, -> !map
[[nodiscard]] AlMap xa_be_x64_pred_sets(auto blks, auto b, auto nb, auto bmap, AlMap acc) {
  if (b >= nb) {
    return acc;
  } else {
    return xa_be_x64_pred_sets(
      blks,
      al_fx_add(b, int64_t{1}),
      nb,
      bmap,
      xa_be_x64_pred_add(b, xa_air_opt_blk_succs(xa_air_v_blk_at(blks, b), bmap), acc)
    );
  }
}

/// Record block `b` as a predecessor of every successor id in `ss`.
// !unique: acc: !map, -> !map
[[nodiscard]] AlMap xa_be_x64_pred_add(auto b, auto ss, AlMap acc) {
  if (al_is_null(ss)) {
    return acc;
  } else {
    return xa_be_x64_pred_add(
      b,
      al_tail(ss),
      al_put(acc, al_head(ss), al_cons(b, al_get(acc, al_head(ss))))
    );
  }
}

/// Layout align map with fallthrough-only blocks marked `'ft`; skipped when no non-entry block is a loop header.
[[nodiscard]] AlVal xa_be_x64_ft_align_m(auto ord, auto blks, auto bmap, auto align_m) {
  const auto nb = xa_air_v_nblks(blks);
  if ((nb <= int64_t{1}) || (!(al_truthy(xa_be_x64_blks_has_lh_p(blks, int64_t{1}, nb))))) {
    return align_m;
  } else {
    return xa_be_x64_ft_align_loop(
      ord,
      nullptr,
      xa_be_x64_pred_sets(blks, int64_t{0}, nb, bmap, {}),
      align_m
    );
  }
}

/// Walk the layout order `ord` (previous block id `prev`) marking fallthrough-only blocks with no align record.
[[nodiscard]] AlVal xa_be_x64_ft_align_loop(auto ord, auto prev, auto pc, auto align_m) {
  if (al_is_null(ord)) {
    return align_m;
  } else {
    const auto bid = al_head(ord);
    const auto ps = al_if(al_has(pc, bid), [&]() { return al_get(pc, bid); }, [&]() { return nullptr; });
    const auto ft = ((!al_is_null(prev)) &&
      al_is_pair(ps) &&
      al_is_null(al_tail(ps)) &&
      al_equal(al_head(ps), prev) &&
      (al_is_null(align_m) || (!(al_has(align_m, bid)))));
    return xa_be_x64_ft_align_loop(
      al_tail(ord),
      bid,
      pc,
      al_if(al_truthy(ft), [&]() { return al_put(al_if(al_is_null(align_m), [&]() { return AlMap{}; }, [&]() { return align_m; }), bid, al_sym("ft")); }, [&]() { return align_m; })
    );
  }
}

/// Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list with optional
/// `sv-m` and `td`, finishing with stack-guard sinking onto the function's frame pushes.
[[nodiscard]] AlVal xa_be_x64_emit_fn_body_sv_td(auto air_l_fn, auto ra_res, auto loc_map, auto vmap, auto fr, auto fn_lbl_map, auto data_map, auto fn_lbl, auto entry_aliases, auto noguard_p, auto blk_lbl_map, auto bmap, auto use_cnt_m, auto bjoin_m, auto emit_ord, auto target, auto clo_self_vids, auto cmod1, auto sv_m, auto td) {
  const auto blks = xa_air_fn_blocks(air_l_fn);
  const auto fscan_fl = al_if((al_len(fr) > int64_t{26}), [&]() { return al_at_c<26>(fr); }, [&]() { return nullptr; });
  const auto has_sw = al_if(al_is_null(fscan_fl), [&]() { return al_head(xa_be_x64_fn_has_jtbl_or_fp_p(blks, int64_t{0}, xa_air_v_nblks(blks), nullptr, nullptr)); }, [&]() { return (!((fscan_fl & int64_t{8}) == int64_t{0})); });
  const auto has_fp_get = al_if(al_is_null(fscan_fl), [&]() { return al_tail(xa_be_x64_fn_has_jtbl_or_fp_p(blks, int64_t{0}, xa_air_v_nblks(blks), nullptr, nullptr)); }, [&]() { return (!((fscan_fl & int64_t{4}) == int64_t{0})); });
  const auto jbl_res = [&]() -> AlVal {
    if (al_truthy(has_sw)) {
      return xa_be_x64_alloc_jtbl_blk_lbls(
        air_l_fn,
        emit_ord,
        bmap,
        bjoin_m,
        std::vector<AlVal>{
          fn_lbl_map,
          data_map,
          loc_map,
          vmap,
          fr,
          ra_res,
          blk_lbl_map,
          bmap,
          use_cnt_m,
          bjoin_m,
          nullptr,
          nullptr,
          nullptr,
          td,
        },
        cmod1
      );
    } else {
      return al_cons(nullptr, cmod1);
    }
  }();
  const auto jtbl_blk_m = al_head(jbl_res);
  const auto cmod2 = al_tail(jbl_res);
  const auto layout = xa_air_opt_loop_layout(emit_ord, blks, bmap, nullptr, nullptr);
  const auto ctx0 = std::vector<AlVal>{
    fn_lbl_map,
    data_map,
    loc_map,
    vmap,
    fr,
    ra_res,
    blk_lbl_map,
    bmap,
    use_cnt_m,
    bjoin_m,
    xa_be_x64_ft_align_m(al_head(layout), blks, bmap, al_tail(layout)),
    xa_be_x64_save_plan_map(xa_air_ra_res_save_plan(ra_res), AlMap{}),
    jtbl_blk_m,
    td,
    xa_be_x64_nz_ctz_map(air_l_fn),
    nullptr,
  };
  const auto ctx = al_vec_set(ctx0, int64_t{15}, xa_be_x64_rmw_map(air_l_fn, ctx0));
  const auto st0 = al_list(nullptr, nullptr, xa_dws_x64_reset(cmod2));
  const auto st1 = xa_be_x64_emit_prologue_opts(fn_lbl, entry_aliases, noguard_p, fr, st0);
  const auto st2 = xa_be_x64_emit_entry_params(
    air_l_fn,
    ra_res,
    loc_map,
    vmap,
    fr,
    target,
    clo_self_vids,
    st1
  );
  const auto st3 = xa_be_x64_lower_blks_loop(al_head(layout), air_l_fn, ctx, st2);
  const auto dbg_m = xa_dws_x64_map(st3);
  const auto cold_ir = al_reverse(al_nth(int64_t{1}, st3));
  const auto ir_raw = xa_rev_prepend(al_nth(int64_t{0}, st3), cold_ir);
  const auto cold_first = al_if(al_is_null(cold_ir), [&]() { return nullptr; }, [&]() { return al_head(cold_ir); });
  const auto cold_set0 = xa_be_x64_cold_lbl_set(al_head(layout), blks, bjoin_m, blk_lbl_map, nullptr);
  const auto gcd_cold_m = al_if((al_is_pair(cold_first) && (al_head(cold_first) == int64_t{0})), [&]() { return al_put(al_if(al_is_null(cold_set0), [&]() { return AlMap{}; }, [&]() { return cold_set0; }), al_nth(int64_t{1}, cold_first), true); }, [&]() { return cold_set0; });
  const auto call_ar_m = [&]() -> AlVal {
    if ((al_if(al_is_null(fscan_fl), [&]() { return int64_t{17}; }, [&]() { return fscan_fl; }) & int64_t{17}) == int64_t{0}) {
      return nullptr;
    } else {
      return xa_be_x64_collect_fn_arities(
        blks,
        int64_t{0},
        xa_air_v_nblks(blks),
        fn_lbl_map,
        AlMap{}
      );
    }
  }();
  const auto isr_p = xa_air_v_has_attr_p(xa_air_fn_attrs(air_l_fn), "isr");
  const auto mv_ret_p = (xa_be_x64_ret_gpr_count(xa_air_fn_rets(air_l_fn), int64_t{0}) >= int64_t{2});
  const auto ir_peep = [&]() -> AlVal {
    if (al_truthy(isr_p)) {
      return ir_raw;
    } else {
      return xa_be_x64_peephole_sv_ex(
        ir_raw,
        fr,
        has_sw,
        has_fp_get,
        cmod1,
        al_nth(int64_t{2}, st3),
        cold_first,
        call_ar_m,
        sv_m,
        mv_ret_p
      );
    }
  }();
  const auto ir_rcs = [&]() -> AlVal {
    if (al_truthy(isr_p)) {
      return ir_peep;
    } else {
      return xa_be_x64_remap_callee_saved_ex(
        ir_peep,
        fr,
        clo_self_vids,
        has_fp_get,
        call_ar_m,
        mv_ret_p
      );
    }
  }();
  const auto ir_gcd = [&]() -> AlVal {
    if (al_truthy(isr_p)) {
      return xa_be_x64_trim_frame(ir_rcs, fr);
    } else {
      return xa_be_x64_gcd(
        xa_be_x64_trim_frame(ir_rcs, fr),
        fr,
        cmod1,
        al_nth(int64_t{2}, st3),
        gcd_cold_m
      );
    }
  }();
  const auto ccw_res = [&]() -> AlVal {
    if (al_truthy(isr_p)) {
      return al_cons(ir_gcd, al_nth(int64_t{2}, st3));
    } else {
      return xa_be_x64_cold_call_wrap(
        ir_gcd,
        air_l_fn,
        fr,
        gcd_cold_m,
        clo_self_vids,
        has_sw,
        has_fp_get,
        call_ar_m,
        al_nth(int64_t{2}, st3)
      );
    }
  }();
  const auto sw_res = [&]() -> AlVal {
    if (al_truthy(isr_p)) {
      return ccw_res;
    } else {
      return xa_be_x64_shrink_wrap_ex(
        al_head(ccw_res),
        air_l_fn,
        fr,
        fn_lbl,
        noguard_p,
        sv_m,
        use_cnt_m,
        al_tail(ccw_res)
      );
    }
  }();
  const auto fx_res = xa_be_x64_fix_ext_jcc(al_head(sw_res), fr, al_tail(sw_res), (!(al_eq(ir_rcs, ir_peep))));
  const auto ir_dead = xa_be_x64_drop_dead_blks(al_head(fx_res), nullptr);
  const auto ir_clean = al_if(al_truthy(isr_p), [&]() { return ir_dead; }, [&]() { return xa_be_x64_compact_raw_frame(ir_dead, air_l_fn, fr, noguard_p, has_fp_get); });
  return xa_dws_x64_finish_fn(
    xa_be_x64_guard_sink(ir_clean, al_tail(fx_res)),
    dbg_m,
    fn_lbl,
    air_l_fn,
    loc_map,
    vmap,
    fr,
    (!(al_eq(ir_rcs, ir_peep))),
    (!(al_eq(ir_clean, ir_dead))),
    al_tail(fx_res)
  );
}

/// Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list with optional `sv-m`.
[[nodiscard]] AlVal xa_be_x64_emit_fn_body_sv(auto air_l_fn, auto ra_res, auto loc_map, auto vmap, auto fr, auto fn_lbl_map, auto data_map, auto fn_lbl, auto entry_aliases, auto noguard_p, auto blk_lbl_map, auto bmap, auto use_cnt_m, auto bjoin_m, auto emit_ord, auto target, auto clo_self_vids, auto cmod1, auto sv_m) {
  return xa_be_x64_emit_fn_body_sv_td(
    air_l_fn,
    ra_res,
    loc_map,
    vmap,
    fr,
    fn_lbl_map,
    data_map,
    fn_lbl,
    entry_aliases,
    noguard_p,
    blk_lbl_map,
    bmap,
    use_cnt_m,
    bjoin_m,
    emit_ord,
    target,
    clo_self_vids,
    cmod1,
    sv_m,
    nullptr
  );
}

/// Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list.
[[nodiscard]] AlVal xa_be_x64_emit_fn_body_ex(auto air_l_fn, auto ra_res, auto loc_map, auto vmap, auto fr, auto fn_lbl_map, auto data_map, auto fn_lbl, auto entry_aliases, auto noguard_p, auto blk_lbl_map, auto bmap, auto use_cnt_m, auto bjoin_m, auto emit_ord, auto target, auto clo_self_vids, auto cmod1) {
  return xa_be_x64_emit_fn_body_sv(
    air_l_fn,
    ra_res,
    loc_map,
    vmap,
    fr,
    fn_lbl_map,
    data_map,
    fn_lbl,
    entry_aliases,
    noguard_p,
    blk_lbl_map,
    bmap,
    use_cnt_m,
    bjoin_m,
    emit_ord,
    target,
    clo_self_vids,
    cmod1,
    nullptr
  );
}

/// Split a counted frame's IR at the end of its prologue: entry labels, optional stack guard, push rbp,
/// mov rbp, rsp, push-i N-TOT, the saved-root pushes ROOTS, exactly N-TOT - |ROOTS| nil pushes, then an optional
/// sub rsp. Returns (reversed-prefix-with-push-i-of-|ROOTS| raw-sub rest), or nil for any other shape.
[[nodiscard]] AlVal xa_be_x64_gcd_split(auto xs, auto n_tot, auto roots, auto k, auto phase, auto acc) {
  if (al_is_null(xs)) {
    return nullptr;
  } else {
    const auto ins = al_head(xs);
    const auto xar_case_k = phase;
    if (al_is_int(xar_case_k)) {
      switch (al_int(xar_case_k)) {
        case int64_t{0}:
        {
          if (al_head(ins) == int64_t{0}) {
            return xa_be_x64_gcd_split(al_tail(xs), n_tot, roots, k, int64_t{0}, al_cons(ins, acc));
          } else if (al_equal(ins, al_list(int64_t{70}, int64_t{11}, int64_t{504}))) {
            return xa_be_x64_gcd_split(al_tail(xs), n_tot, roots, k, int64_t{0}, al_cons(ins, acc));
          } else if (al_equal(ins, al_list(int64_t{22}, int64_t{4}, int64_t{11}))) {
            return xa_be_x64_gcd_split(al_tail(xs), n_tot, roots, k, int64_t{0}, al_cons(ins, acc));
          } else if (al_equal(ins, al_list(int64_t{5}, "be", "rt_sb_stack_err"))) {
            return xa_be_x64_gcd_split(al_tail(xs), n_tot, roots, k, int64_t{0}, al_cons(ins, acc));
          } else if (al_equal(ins, al_list(int64_t{18}, int64_t{5}))) {
            return xa_be_x64_gcd_split(al_tail(xs), n_tot, roots, k, int64_t{1}, al_cons(ins, acc));
          } else {
            return nullptr;
          }
        }
        case int64_t{1}:
        {
          if (al_equal(ins, al_list(int64_t{1}, int64_t{5}, int64_t{4}))) {
            return xa_be_x64_gcd_split(al_tail(xs), n_tot, roots, k, int64_t{2}, al_cons(ins, acc));
          } else {
            return nullptr;
          }
        }
        case int64_t{2}:
        {
          if (al_equal(ins, al_list(int64_t{20}, n_tot))) {
            return xa_be_x64_gcd_split(
              al_tail(xs),
              n_tot,
              roots,
              k,
              int64_t{3},
              al_cons(al_list(int64_t{20}, k), acc)
            );
          } else {
            return nullptr;
          }
        }
        case int64_t{3}:
        {
          if (!al_is_null(roots)) {
            if (al_equal(ins, al_list(int64_t{18}, xa_be_x64_gpr_id(al_head(roots))))) {
              return xa_be_x64_gcd_split(
                al_tail(xs),
                n_tot,
                al_tail(roots),
                k,
                int64_t{3},
                al_cons(ins, acc)
              );
            } else {
              return nullptr;
            }
          } else {
            return xa_be_x64_gcd_skip_nils(xs, al_fx_sub(n_tot, k), acc);
          }
        }
        default: break;
      }
    }
    return nullptr;
  }
}

/// Drop exactly n nil pushes (push-i 7) and an optional following sub rsp (see xa-be-x64-gcd-split).
[[nodiscard]] AlVal xa_be_x64_gcd_skip_nils(auto xs, auto n, auto acc) {
  if (n > int64_t{0}) {
    if ((!al_is_null(xs)) && al_equal(al_head(xs), al_list(int64_t{20}, int64_t{7}))) {
      return xa_be_x64_gcd_skip_nils(al_tail(xs), al_fx_sub(n, int64_t{1}), acc);
    } else {
      return nullptr;
    }
  } else if ((!al_is_null(xs)) &&
    (al_head(al_head(xs)) == int64_t{12}) &&
    al_equal(al_nth(int64_t{1}, al_head(xs)), int64_t{4}) &&
    al_is_int(al_nth(int64_t{2}, al_head(xs)))) {
    return al_list(acc, al_nth(int64_t{2}, al_head(xs)), al_tail(xs));
  } else {
    return al_list(acc, int64_t{0}, xs);
  }
}

/// True when `lbl` is a machine-checked fatal runtime trap emitted by `xa-be-x64-emit-trap-call*` or fuel tick
/// that never returns to the instruction after `call` (so the trailing `pause` is an unreachable exit for `xa-gcd-run`).
[[nodiscard]] AlVal xa_be_x64_gcd_noreturn_lbl_p(auto lbl) {
  return (al_is_str(lbl) &&
    (((al_len(lbl) > int64_t{7}) && al_equal(al_sub(lbl, int64_t{0}, int64_t{7}), "rt_err_")) ||
      al_equal(lbl, "rt_prim_oob") ||
      al_equal(lbl, "rt_prim_oob_val") ||
      al_equal(lbl, "rt_div_zero") ||
      al_equal(lbl, "rt_sb_cap_err") ||
      al_equal(lbl, "rt_sb_stack_err") ||
      al_equal(lbl, "rt_sandbox_fuel_err") ||
      al_equal(lbl, "rt_gc_oom") ||
      al_equal(lbl, "rt_fatal_str") ||
      al_equal(lbl, "rt_b_error")));
}

/// Produce a 1-to-1 same-index shadow instruction list for `xa-gcd-run` where any `(75)` (`pause`) immediately after
/// a fatal trap call becomes `(46 0)` (an unreachable exit event in `xa-gcd-fwd`), preventing GC-slot liveness from
/// bleeding backward from unrelated cold blocks through `pause` to function entry.
[[nodiscard]] AlVal xa_be_x64_gcd_mark_traps(auto xs, auto prev_trap_p, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if (al_truthy(prev_trap_p) && (op == int64_t{75})) {
      return xa_be_x64_gcd_mark_traps(
        al_tail(xs),
        nullptr,
        al_cons(sexp(int64_t{46}, int64_t{0}), acc)
      );
    } else {
      return xa_be_x64_gcd_mark_traps(
        al_tail(xs),
        al_and(
          (op == int64_t{9}),
          [&]() -> AlVal {
            return xa_be_x64_gcd_noreturn_lbl_p(al_nth(int64_t{1}, ins));
          }
        ),
        al_cons(ins, acc)
      );
    }
  }
}

/// True when any planned dynamic GC count store falls inside hot code (`idx < cold-idx`).
[[nodiscard]] AlVal xa_be_x64_gcd_has_hot_plan_p(auto plan, auto cold_idx) {
  if (al_is_null(plan)) {
    return nullptr;
  } else if (al_head(al_head(plan)) < cold_idx) {
    return true;
  } else {
    return xa_be_x64_gcd_has_hot_plan_p(al_tail(plan), cold_idx);
  }
}

/// Split the hot prefix `0 .. cold-idx - 1` into basic blocks `(vec bid max-plan succs ft-p has-ind)`
/// and `lbl -> bid` map, recording the largest planned GC count store inside each hot block.
[[nodiscard]] AlVal xa_be_x64_gcd_hot_blks(auto xs, auto i, auto cold_idx, auto plan, auto bid, auto cur_mp, auto cur_succ, auto cur_ind, auto has_ins, auto lbl_m, auto acc) {
  if (al_is_null(xs) || (i >= cold_idx)) {
    const auto acc1 = al_if(al_truthy(has_ins), [&]() { return al_cons(std::vector<AlVal>{bid, cur_mp, cur_succ, nullptr, cur_ind}, acc); }, [&]() { return acc; });
    return al_cons(xa_air_list_to_vec(al_reverse(acc1)), lbl_m);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    const auto p_hit = (al_is_pair(plan) && (al_head(al_head(plan)) == i));
    const auto mp1 = al_if(al_truthy(p_hit), [&]() { return xa_be_x64_max2(cur_mp, al_nth(int64_t{2}, al_head(plan))); }, [&]() { return cur_mp; });
    const auto plan1 = al_if(al_truthy(p_hit), [&]() { return al_tail(plan); }, [&]() { return plan; });
    if (op == int64_t{0}) {
      if (!al_truthy(has_ins)) {
        return xa_be_x64_gcd_hot_blks(
          al_tail(xs),
          al_fx_add(i, int64_t{1}),
          cold_idx,
          plan1,
          bid,
          mp1,
          cur_succ,
          cur_ind,
          nullptr,
          al_put(lbl_m, al_nth(int64_t{1}, ins), bid),
          acc
        );
      } else {
        const auto nbid = al_fx_add(bid, int64_t{1});
        return xa_be_x64_gcd_hot_blks(
          al_tail(xs),
          al_fx_add(i, int64_t{1}),
          cold_idx,
          plan1,
          nbid,
          int64_t{0},
          nullptr,
          nullptr,
          nullptr,
          al_put(lbl_m, al_nth(int64_t{1}, ins), nbid),
          al_cons(std::vector<AlVal>{bid, cur_mp, cur_succ, true, cur_ind}, acc)
        );
      }
    } else if ((op == int64_t{5}) || (op == int64_t{6})) {
      return xa_be_x64_gcd_hot_blks(
        al_tail(xs),
        al_fx_add(i, int64_t{1}),
        cold_idx,
        plan1,
        bid,
        mp1,
        al_cons(al_nth(int64_t{2}, ins), cur_succ),
        cur_ind,
        true,
        lbl_m,
        acc
      );
    } else if ((op == int64_t{7}) || (op == int64_t{8})) {
      return xa_be_x64_gcd_hot_blks(
        al_tail(xs),
        al_fx_add(i, int64_t{1}),
        cold_idx,
        plan1,
        al_fx_add(bid, int64_t{1}),
        int64_t{0},
        nullptr,
        nullptr,
        nullptr,
        lbl_m,
        al_cons(std::vector<AlVal>{
          bid,
          mp1,
          al_cons(al_nth(int64_t{1}, ins), cur_succ),
          nullptr,
          cur_ind,
        }, acc)
      );
    } else if ((op == int64_t{21}) || (op == int64_t{46})) {
      return xa_be_x64_gcd_hot_blks(
        al_tail(xs),
        al_fx_add(i, int64_t{1}),
        cold_idx,
        plan1,
        al_fx_add(bid, int64_t{1}),
        int64_t{0},
        nullptr,
        nullptr,
        nullptr,
        lbl_m,
        al_cons(std::vector<AlVal>{bid, mp1, cur_succ, nullptr, cur_ind}, acc)
      );
    } else if (op == int64_t{60}) {
      return xa_be_x64_gcd_hot_blks(
        al_tail(xs),
        al_fx_add(i, int64_t{1}),
        cold_idx,
        plan1,
        al_fx_add(bid, int64_t{1}),
        int64_t{0},
        nullptr,
        nullptr,
        nullptr,
        lbl_m,
        al_cons(std::vector<AlVal>{bid, mp1, cur_succ, nullptr, true}, acc)
      );
    } else {
      return xa_be_x64_gcd_hot_blks(
        al_tail(xs),
        al_fx_add(i, int64_t{1}),
        cold_idx,
        plan1,
        bid,
        mp1,
        cur_succ,
        cur_ind,
        true,
        lbl_m,
        acc
      );
    }
  }
}

/// Return true if any label in `succs` resolves in `lbl-m` to a hot block id `<= bid` (a hot back-edge).
[[nodiscard]] AlVal xa_be_x64_gcd_has_back_p(auto succs, auto bid, auto lbl_m) {
  if (al_is_null(succs)) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto tbid = al_get(lbl_m, al_head(succs));
    return ((!al_is_null(tbid)) && (tbid <= bid));
  }())) {
    return true;
  } else {
    return xa_be_x64_gcd_has_back_p(al_tail(succs), bid, lbl_m);
  }
}

/// Seed `in-loop` with every hot block containing a direct hot back-edge (`tbid <= bid`).
[[nodiscard]] AlVal xa_be_x64_gcd_seed_back(auto blks, auto i, auto nb, auto lbl_m, auto m) {
  if (i >= nb) {
    return m;
  } else {
    const auto b = al_vec_ref(blks, i);
    return xa_be_x64_gcd_seed_back(
      blks,
      al_fx_add(i, int64_t{1}),
      nb,
      lbl_m,
      al_if(al_truthy(xa_be_x64_gcd_has_back_p(al_at_c<2>(b), i, lbl_m)), [&]() { return al_put(m, i, true); }, [&]() { return m; })
    );
  }
}

/// Return true if any label in `succs` targets a block marked in `in-loop`.
[[nodiscard]] AlVal xa_be_x64_gcd_succ_in_loop_p(auto succs, auto lbl_m, auto in_loop) {
  if (al_is_null(succs)) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto tbid = al_get(lbl_m, al_head(succs));
    return ((!al_is_null(tbid)) && al_has(in_loop, tbid));
  }())) {
    return true;
  } else {
    return xa_be_x64_gcd_succ_in_loop_p(al_tail(succs), lbl_m, in_loop);
  }
}

/// One backward sweep marking every hot block that can reach a hot back-edge (excluding indirect jump-table
/// dispatch targets whose arms exit without looping).
[[nodiscard]] AlVal xa_be_x64_gcd_loop_sweep(auto blks, auto i, auto nb, auto lbl_m, auto in_loop, auto chg) {
  if (i < int64_t{0}) {
    return al_cons(in_loop, chg);
  } else if (al_has(in_loop, i)) {
    return xa_be_x64_gcd_loop_sweep(blks, al_fx_sub(i, int64_t{1}), nb, lbl_m, in_loop, chg);
  } else {
    const auto b = al_vec_ref(blks, i);
    const auto reach = al_or(
      al_and(
        al_at_c<3>(b),
        [&]() -> AlVal {
          return ((al_fx_add(i, int64_t{1}) < nb) && al_has(in_loop, al_fx_add(i, int64_t{1})));
        }
      ),
      [&]() -> AlVal {
        return xa_be_x64_gcd_succ_in_loop_p(al_at_c<2>(b), lbl_m, in_loop);
      }
    );
    if (al_truthy(reach)) {
      return xa_be_x64_gcd_loop_sweep(
        blks,
        al_fx_sub(i, int64_t{1}),
        nb,
        lbl_m,
        al_put(in_loop, i, true),
        true
      );
    } else {
      return xa_be_x64_gcd_loop_sweep(blks, al_fx_sub(i, int64_t{1}), nb, lbl_m, in_loop, chg);
    }
  }
}

/// Iterate backward hot-loop reachability to a fixed point (capped at 24 sweeps; returns nil on non-convergence).
[[nodiscard]] AlVal xa_be_x64_gcd_loop_fix(auto blks, auto nb, auto lbl_m, auto in_loop, auto iter) {
  if (iter >= int64_t{24}) {
    return nullptr;
  } else {
    const auto r = xa_be_x64_gcd_loop_sweep(blks, al_fx_sub(nb, int64_t{1}), nb, lbl_m, in_loop, nullptr);
    if (al_truthy(al_tail(r))) {
      return xa_be_x64_gcd_loop_fix(blks, nb, lbl_m, al_head(r), al_fx_add(iter, int64_t{1}));
    } else {
      return al_head(r);
    }
  }
}

/// Raise floor `fl` to cover every planned GC count store that sits in a block reaching a hot loop back-edge.
[[nodiscard]] AlVal xa_be_x64_gcd_max_loop_plan(auto blks, auto i, auto nb, auto in_loop, auto fl) {
  if (i >= nb) {
    return fl;
  } else {
    const auto b = al_vec_ref(blks, i);
    const auto mp = al_at_c<1>(b);
    return xa_be_x64_gcd_max_loop_plan(
      blks,
      al_fx_add(i, int64_t{1}),
      nb,
      in_loop,
      al_if(((mp > fl) && al_has(in_loop, i)), [&]() { return mp; }, [&]() { return fl; })
    );
  }
}

/// Compute a loop-safe prologue GC count floor so hot loops never execute per-iteration `[rbp-8]` count stores.
[[nodiscard]] AlVal xa_be_x64_gcd_safe_floor(auto body_gcd, auto cold_idx, auto plan, auto fl, auto n_tot) {
  if (!(al_truthy(xa_be_x64_gcd_has_hot_plan_p(plan, cold_idx)))) {
    return fl;
  } else {
    const auto hb = xa_be_x64_gcd_hot_blks(
      body_gcd,
      int64_t{0},
      cold_idx,
      plan,
      int64_t{0},
      int64_t{0},
      nullptr,
      nullptr,
      nullptr,
      AlMap{},
      nullptr
    );
    const auto blks = al_head(hb);
    const auto lbl_m = al_tail(hb);
    const auto nb = al_len(blks);
    const auto seed = xa_be_x64_gcd_seed_back(blks, int64_t{0}, nb, lbl_m, AlMap{});
    if (al_len(seed) == int64_t{0}) {
      return fl;
    } else {
      const auto in_loop = xa_be_x64_gcd_loop_fix(blks, nb, lbl_m, seed, int64_t{0});
      if (al_is_null(in_loop)) {
        return n_tot;
      } else {
        return xa_be_x64_gcd_max_loop_plan(blks, int64_t{0}, nb, in_loop, fl);
      }
    }
  }
}

/// Filter a dynamic GC count plan for a raised prologue floor `fl2`, dropping entries already covered by `fl2`
/// and clearing fill bits for slots `< fl2` already nil-filled in the prologue.
[[nodiscard]] AlVal xa_be_x64_gcd_filter_plan(auto plan, auto fl2, auto clear_m, auto acc) {
  if (al_is_null(plan)) {
    return al_reverse(acc);
  } else {
    const auto p = al_head(plan);
    const auto cnt = al_nth(int64_t{2}, p);
    if (cnt <= fl2) {
      return xa_be_x64_gcd_filter_plan(al_tail(plan), fl2, clear_m, acc);
    } else {
      return xa_be_x64_gcd_filter_plan(
        al_tail(plan),
        fl2,
        clear_m,
        al_cons(al_list(al_nth(int64_t{0}, p), (al_nth(int64_t{1}, p) & clear_m), cnt), acc)
      );
    }
  }
}

/// Running GC slot counts for a counted -O2 frame (see xa-gcd-run): the prologue pushes the saved-root count instead
/// of n-tot and reserves the remaining GC slots without nil-filling them; count stores and nil fills precede the
/// safepoints that need them. Returns IR unchanged when the prologue has another shape or the pass declines.
[[nodiscard]] AlVal xa_be_x64_gcd(auto ir, auto fr, auto cmod_in, auto cmod_out, auto cold_first) {
  if ((!al_truthy(xa_be_x64_fr_counted_p(fr))) ||
    al_truthy(xa_be_x64_fr_frameless_p(fr)) ||
    (!al_truthy(xa_cmod_o2_p(cmod_out)))) {
    return ir;
  } else {
    const auto n_tot = xa_be_x64_fr_n_tot(fr);
    const auto roots = xa_be_x64_fr_saved_roots(fr);
    const auto k = xa_list_len(roots);
    const auto sp = al_if((k < n_tot), [&]() { return xa_be_x64_gcd_split(ir, n_tot, roots, k, int64_t{0}, nullptr); }, [&]() { return nullptr; });
    const auto body_gcd = al_if(al_is_null(sp), [&]() { return nullptr; }, [&]() { return xa_be_x64_gcd_mark_traps(al_nth(int64_t{2}, sp), nullptr, nullptr); });
    const auto cold_idx = al_if(al_is_null(sp), [&]() { return int64_t{1073741824}; }, [&]() { return xa_be_x64_gcd_cold_idx(al_nth(int64_t{2}, sp), cold_first, int64_t{0}); });
    const auto dyn = [&]() -> AlVal {
      if (al_is_null(sp)) {
        return nullptr;
      } else {
        return xa_gcd_run_ex(
          al_list(body_gcd),
          n_tot,
          k,
          xa_cmod_xcmdata(cmod_out),
          xa_cmod_xcmdata(cmod_in),
          AlMap{},
          cold_idx
        );
      }
    }();
    if (al_is_null(dyn)) {
      return ir;
    } else {
      const auto fl0 = al_nth(int64_t{2}, dyn);
      const auto plan0 = al_nth(int64_t{1}, dyn);
      const auto ekill = al_nth(int64_t{3}, dyn);
      const auto fl = xa_be_x64_gcd_safe_floor(body_gcd, cold_idx, plan0, fl0, n_tot);
      const auto init0 = al_head(dyn);
      const auto initm = al_if((fl == fl0), [&]() { return init0; }, [&]() { return (((xa_gcd_lowmask(fl) & (ekill ^ int64_t{-1})) | init0) & (xa_gcd_lowmask(k) ^ int64_t{-1})); });
      const auto fullm = (xa_gcd_lowmask(n_tot) & (xa_gcd_lowmask(k) ^ int64_t{-1}));
      if ((fl >= n_tot) && (initm == fullm)) {
        return ir;
      } else {
        const auto plan = [&]() -> AlVal {
          if (fl >= n_tot) {
            return nullptr;
          } else if (fl == fl0) {
            return plan0;
          } else {
            return xa_be_x64_gcd_filter_plan(plan0, fl, (xa_gcd_lowmask(fl) ^ int64_t{-1}), nullptr);
          }
        }();
        const auto sub = al_fx_add(al_fx_mul(int64_t{8}, al_fx_sub(n_tot, k)), al_nth(int64_t{1}, sp));
        const auto pre = xa_be_x64_gcd_set_count(al_nth(int64_t{0}, sp), k, fl, nullptr);
        const auto acc = al_if((sub > int64_t{0}), [&]() { return al_cons(al_list(int64_t{12}, int64_t{4}, sub), pre); }, [&]() { return pre; });
        return al_reverse(xa_gcd_rewrite(
          al_nth(int64_t{2}, sp),
          nullptr,
          int64_t{0},
          plan,
          xa_gcd_emit_fills(initm, int64_t{0}, acc)
        ));
      }
    }
  }
}

/// Index in XS of the first label instruction matching COLD-SPEC (a single `(0 lbl)` instruction or a map of cold
/// label names -> t) that starts the out-of-line cold code, or a huge index when absent.
[[nodiscard]] AlVal xa_be_x64_gcd_cold_idx(auto xs, auto cold_spec, auto i) {
  if (al_is_null(xs) || al_is_null(cold_spec)) {
    return int64_t{1073741824};
  } else if (al_is_pair(cold_spec)) {
    if (!(al_eq(al_head(cold_spec), int64_t{0}))) {
      return int64_t{1073741824};
    } else if (al_eq(al_head(al_head(xs)), int64_t{0}) && al_equal(al_head(xs), cold_spec)) {
      return i;
    } else {
      return xa_be_x64_gcd_cold_idx(al_tail(xs), cold_spec, al_fx_add(i, int64_t{1}));
    }
  } else if (al_len(cold_spec) == int64_t{0}) {
    return int64_t{1073741824};
  } else if (al_eq(al_head(al_head(xs)), int64_t{0}) &&
    al_has(cold_spec, al_nth(int64_t{1}, al_head(xs)))) {
    return i;
  } else {
    return xa_be_x64_gcd_cold_idx(al_tail(xs), cold_spec, al_fx_add(i, int64_t{1}));
  }
}

/// Replace the prologue header push-i of the split prefix (a reversed list holding exactly one (20 k)) by the count
/// xa-gcd-run chose (k in running mode, the largest needed count in static mode).
[[nodiscard]] AlVal xa_be_x64_gcd_set_count(auto xs, auto k, auto c, auto acc) {
  if (k == c) {
    return xs;
  } else if (al_is_null(xs)) {
    return al_reverse(acc);
  } else if (al_equal(al_head(xs), al_list(int64_t{20}, k))) {
    return xa_rev_prepend(acc, al_cons(al_list(int64_t{20}, c), al_tail(xs)));
  } else {
    return xa_be_x64_gcd_set_count(al_tail(xs), k, c, al_cons(al_head(xs), acc));
  }
}

/// Emit a function body via `xa-be-x64-emit-fn-body-ex` with boolean-join jump threading disabled.
[[nodiscard]] AlVal xa_be_x64_emit_fn_body(auto air_l_fn, auto ra_res, auto loc_map, auto vmap, auto fr, auto fn_lbl_map, auto data_map, auto fn_lbl, auto entry_aliases, auto noguard_p, auto blk_lbl_map, auto bmap, auto use_cnt_m, auto emit_ord, auto target, auto clo_self_vids, auto cmod1) {
  return xa_be_x64_emit_fn_body_ex(
    air_l_fn,
    ra_res,
    loc_map,
    vmap,
    fr,
    fn_lbl_map,
    data_map,
    fn_lbl,
    entry_aliases,
    noguard_p,
    blk_lbl_map,
    bmap,
    use_cnt_m,
    nullptr,
    emit_ord,
    target,
    clo_self_vids,
    cmod1
  );
}

/// Scan one AIR-L function's block terminators for single-value return eligibility, returning `(cons ok-p tail-dep-lbls)`.
[[nodiscard]] AlVal xa_be_x64_sv_scan_blks(auto blks, auto i, auto n, auto fn_lbl_map, auto deps) {
  if (i >= n) {
    return al_cons(true, deps);
  } else {
    const auto blk = xa_air_v_blk_at(blks, i);
    const auto tm = xa_air_blk_term(blk);
    if (al_is_null(tm)) {
      return xa_be_x64_sv_scan_blks(blks, al_fx_add(i, int64_t{1}), n, fn_lbl_map, deps);
    } else {
      const auto top0 = xa_air_term_op(tm);
      const auto top = [&]() -> AlVal {
        if (al_is_str(top0)) {
          return top0;
        } else if (al_is_sym(top0)) {
          return al_str(top0);
        } else {
          return al_str(top0);
        }
      }();
      const auto targs = xa_air_term_args(tm);
      if (al_equal(top, "ret")) {
        if (xa_list_len(targs) > int64_t{1}) {
          return al_cons(nullptr, nullptr);
        } else {
          return xa_be_x64_sv_scan_blks(blks, al_fx_add(i, int64_t{1}), n, fn_lbl_map, deps);
        }
      } else if (al_equal(top, "tailcall") || al_equal(top, "tailcall.u")) {
        const auto flbl = xa_be_x64_fn_lbl(xa_air_v_callee_name(targs), fn_lbl_map);
        return xa_be_x64_sv_scan_blks(
          blks,
          al_fx_add(i, int64_t{1}),
          n,
          fn_lbl_map,
          al_cons(flbl, deps)
        );
      } else if (al_equal(top, "tailcall.rt")) {
        const auto rnm = xa_air_v_callee_name(targs);
        if (al_truthy(xa_be_x64_peep_rt_sv_p(rnm))) {
          return xa_be_x64_sv_scan_blks(blks, al_fx_add(i, int64_t{1}), n, fn_lbl_map, deps);
        } else {
          return al_cons(nullptr, nullptr);
        }
      } else if (al_equal(top, "tailcall.clo") || al_equal(top, "h.catch-ret")) {
        return al_cons(nullptr, nullptr);
      } else {
        return xa_be_x64_sv_scan_blks(blks, al_fx_add(i, int64_t{1}), n, fn_lbl_map, deps);
      }
    }
  }
}

/// Initial optimistic scan over `funcs`, returning `(cons sv-map dep-alist)` for greatest-fixpoint single-value pruning.
[[nodiscard]] AlVal xa_be_x64_sv_init_loop(auto funcs, auto fn_lbl_map, auto sv_m, auto deps) {
  if (al_is_null(funcs)) {
    return al_cons(sv_m, deps);
  } else {
    const auto fn = al_head(funcs);
    const auto blks = xa_air_fn_blocks(fn);
    const auto flbl = xa_be_x64_fn_lbl(xa_air_fn_name(fn), fn_lbl_map);
    const auto sr = al_if(al_truthy(xa_air_fn_no_sv_clear_p(fn)), [&]() { return al_cons(nullptr, nullptr); }, [&]() { return xa_be_x64_sv_scan_blks(blks, int64_t{0}, xa_air_v_nblks(blks), fn_lbl_map, nullptr); });
    if (al_truthy(al_head(sr))) {
      return xa_be_x64_sv_init_loop(
        al_tail(funcs),
        fn_lbl_map,
        al_put(sv_m, flbl, true),
        al_if(al_is_null(al_tail(sr)), [&]() { return deps; }, [&]() { return al_cons(al_cons(flbl, al_tail(sr)), deps); })
      );
    } else {
      return xa_be_x64_sv_init_loop(al_tail(funcs), fn_lbl_map, sv_m, deps);
    }
  }
}

/// Check whether every tailcall dependency label in `ds` remains present in `sv-m`.
[[nodiscard]] AlVal xa_be_x64_sv_deps_ok_p(auto ds, auto sv_m) {
  if (al_is_null(ds)) {
    return true;
  } else if (!(al_has(sv_m, al_head(ds)))) {
    return nullptr;
  } else {
    return xa_be_x64_sv_deps_ok_p(al_tail(ds), sv_m);
  }
}

/// One pruning pass of greatest-fixpoint single-value analysis over `deps`, returning `(list sv-m1 next-deps changed-p)`.
[[nodiscard]] AlVal xa_be_x64_sv_prune_pass(auto deps, auto sv_m, auto keep, auto chg) {
  if (al_is_null(deps)) {
    return al_list(sv_m, keep, chg);
  } else {
    const auto ent = al_head(deps);
    const auto flbl = al_head(ent);
    if (!(al_has(sv_m, flbl))) {
      return xa_be_x64_sv_prune_pass(al_tail(deps), sv_m, keep, chg);
    } else if (al_truthy(xa_be_x64_sv_deps_ok_p(al_tail(ent), sv_m))) {
      return xa_be_x64_sv_prune_pass(al_tail(deps), sv_m, al_cons(ent, keep), chg);
    } else {
      return xa_be_x64_sv_prune_pass(al_tail(deps), al_del(sv_m, flbl), keep, true);
    }
  }
}

/// Iterate single-value tailcall pruning to a fixed point.
[[nodiscard]] AlVal xa_be_x64_sv_fixpoint(auto deps, auto sv_m) {
  const auto pr = xa_be_x64_sv_prune_pass(deps, sv_m, nullptr, nullptr);
  if (al_truthy(al_nth(int64_t{2}, pr))) {
    return xa_be_x64_sv_fixpoint(al_nth(int64_t{1}, pr), al_nth(int64_t{0}, pr));
  } else {
    return al_nth(int64_t{0}, pr);
  }
}

/// Compute the exact set of module function labels guaranteed to return with `gs:[224] == 0`.
[[nodiscard]] AlVal xa_be_x64_compute_sv_lbls(auto funcs, auto fn_lbl_map) {
  const auto ir = xa_be_x64_sv_init_loop(funcs, fn_lbl_map, AlMap{}, nullptr);
  if (al_is_null(al_tail(ir))) {
    return al_head(ir);
  } else {
    return xa_be_x64_sv_fixpoint(al_tail(ir), al_head(ir));
  }
}

/// Classify a call for transitive GC analysis. Only explicit, audited runtime
/// entries qualify; an instruction-level `nogc` hint is not a transitive proof.
// local
[[nodiscard]] AlVal xa_be_x64_nogc_call_deps(auto op, auto args, auto attrs, auto deps) {
  const auto callee = xa_air_v_callee_name(args);
  if (al_is_null(callee) || al_truthy(xa_air_v_has_attr_p(attrs, "safepoint"))) {
    return nullptr;
  } else if (al_truthy(xa_air_v_call_op_p(op))) {
    return al_cons(callee, al_if(al_eq(deps, true), [&]() { return nullptr; }, [&]() { return deps; }));
  } else if (al_truthy(xa_be_x64_rt_nogc_p(callee)) &&
    (!(al_string_eq_at(callee, int64_t{0}, "rt_arena_"))) &&
    (!(al_equal(op, "tailcall.rt") && al_truthy(xa_be_x64_rt_variadic_p(callee))))) {
    return deps;
  } else {
    return nullptr;
  }
}

/// Scan one block's instructions. Dependencies are t (none yet), a nonempty
/// list of callees, or nil for a locally unproved function.
// local
[[nodiscard]] AlVal xa_be_x64_nogc_inst_deps(auto insts, auto i, auto n, auto deps) {
  if (al_is_null(deps) || (i >= n)) {
    return deps;
  } else {
    const auto ins = xa_air_v_inst_at(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto d1 = [&]() -> AlVal {
      if (al_truthy(xa_air_v_call_op_p(op)) || al_equal(op, "call.rt")) {
        return xa_be_x64_nogc_call_deps(op, xa_air_inst_args(ins), xa_air_inst_attrs(ins), deps);
      } else if (al_equal(op, "h.const") || al_equal(op, "h.refine")) {
        return deps;
      } else if (al_string_eq_at(op, int64_t{0}, "v.")) {
        return deps;
      } else if (al_string_eq_at(op, int64_t{0}, "l.") &&
        (!(al_equal(op, "l.alloc") ||
          al_equal(op, "l.alloc.fill") ||
          al_equal(op, "l.gc.poll") ||
          al_equal(op, "l.sys") ||
          al_equal(op, "l.store.wb")))) {
        return deps;
      } else {
        return nullptr;
      }
    }();
    return xa_be_x64_nogc_inst_deps(insts, al_fx_add(i, int64_t{1}), n, d1);
  }
}

/// Scan every block, including cold overflow paths and tail jumps that leave
/// no MIR safepoint in this frame but can still allocate in the destination.
// local
[[nodiscard]] AlVal xa_be_x64_nogc_blk_deps(auto blocks, auto i, auto n, auto deps) {
  if (al_is_null(deps) || (i >= n)) {
    return deps;
  } else {
    const auto blk = xa_air_v_blk_at(blocks, i);
    const auto ins = xa_air_blk_insts(blk);
    const auto tm = xa_air_blk_term(blk);
    const auto op = al_str(xa_air_term_op(tm));
    const auto args = xa_air_term_args(tm);
    const auto d1 = [&]() -> AlVal {
      if (al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) {
        return nullptr;
      } else if (al_truthy(xa_air_v_call_op_p(op)) || al_equal(op, "tailcall.rt")) {
        return xa_be_x64_nogc_call_deps(op, args, xa_air_term_attrs(tm), deps);
      } else if (al_equal(op, "ret") ||
        al_equal(op, "jump") ||
        al_equal(op, "br") ||
        al_equal(op, "switch") ||
        al_equal(op, "unreachable")) {
        return deps;
      } else if (al_equal(op, "trap") && (!(al_equal(al_str(xa_air_v_op_arg1(al_head(args))), "user")))) {
        return deps;
      } else {
        return nullptr;
      }
    }();
    return xa_be_x64_nogc_blk_deps(
      blocks,
      al_fx_add(i, int64_t{1}),
      n,
      xa_be_x64_nogc_inst_deps(ins, int64_t{0}, xa_air_v_ninsts(ins), d1)
    );
  }
}

/// Collect optimistic candidates and edges. Calls to missing or GC-capable
/// functions are rejected by pruning, while closed recursive cycles survive.
// local
[[nodiscard]] AlVal xa_be_x64_nogc_init(auto funcs, auto candidates, auto edges) {
  if (al_is_null(funcs)) {
    return al_cons(candidates, edges);
  } else {
    const auto fn = al_head(funcs);
    const auto nm = xa_air_fn_name(fn);
    const auto blocks = xa_air_fn_blocks(fn);
    const auto deps = xa_be_x64_nogc_blk_deps(blocks, int64_t{0}, xa_air_v_nblks(blocks), true);
    return xa_be_x64_nogc_init(
      al_tail(funcs),
      al_if(al_truthy(deps), [&]() { return al_put(candidates, nm, true); }, [&]() { return candidates; }),
      al_if(al_is_pair(deps), [&]() { return al_cons(al_cons(nm, deps), edges); }, [&]() { return edges; })
    );
  }
}

/// Prove transitive no-GC over the functions actually supplied to this backend
/// invocation. External callees (including other XAO shards) remain unknown.
[[nodiscard]] AlVal xa_be_x64_compute_nogc_fns(auto funcs) {
  const auto init = xa_be_x64_nogc_init(funcs, AlMap{}, nullptr);
  return xa_be_x64_map_or_nil(xa_be_x64_sv_fixpoint(al_tail(init), al_head(init)));
}

/// Whitelist non-allocating runtime entries that never read/write `r12`/`r13` (neither inline nor out-of-line)
/// and never require GC-rooted argv staging.
[[nodiscard]] AlVal xa_be_x64_rt_nhr_p(auto callee) {
  return al_and(
    xa_be_x64_rt_nogc_p(callee),
    [&]() -> AlVal {
      return ((!(al_string_eq_at(callee, int64_t{0}, "rt_arena_"))) &&
        (!al_truthy(xa_be_x64_rt_variadic_p(callee))) &&
        (!(al_equal(callee, "rt_rem_slot"))) &&
        (!(al_equal(callee, "rt_b_recv_stash_put"))) &&
        (!(al_equal(callee, "rt_ffi_memset"))) &&
        (!(al_equal(callee, "rt_fatal_str"))) &&
        (!(al_equal(callee, "rt_w1d_in_nursery"))) &&
        (!(al_equal(callee, "rt_w1d_vec_writable"))) &&
        (!(al_equal(callee, "rt_w1d_strbuf_writable"))) &&
        (!(al_equal(callee, "rt_b_equal"))) &&
        (!(al_equal(callee, "rt_equal_bool"))) &&
        (!(al_equal(callee, "rt_b_map_get"))) &&
        (!(al_equal(callee, "rt_b_map_has"))) &&
        (!(al_equal(callee, "rt_b_map_get_raw"))) &&
        (!(al_equal(callee, "rt_b_map_has_raw"))) &&
        (!(al_equal(callee, "rt_b_map_get_sym_raw"))) &&
        (!(al_equal(callee, "rt_b_map_has_sym_raw"))) &&
        (!(al_equal(callee, "rt_map_get_str_range"))) &&
        (!(al_equal(callee, "rt_b_fx_add"))) &&
        (!(al_equal(callee, "rt_b_fx_sub"))) &&
        (!(al_equal(callee, "rt_b_fx_mul"))) &&
        (!(al_equal(callee, "rt_b_fx_div"))) &&
        (!(al_equal(callee, "rt_b_fx_mod"))));
    }
  );
}

/// Names of the raw-ABI module leaves (`no-tc`, such as Alien-S `call-leaf` targets) among the functions being compiled.
[[nodiscard]] AlVal xa_be_x64_leaf_fns(auto funcs, auto m) {
  if (al_is_null(funcs)) {
    return m;
  } else if (al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(al_head(funcs)), "no-tc"))) {
    return xa_be_x64_leaf_fns(al_tail(funcs), al_put(m, xa_air_fn_name(al_head(funcs)), true));
  } else {
    return xa_be_x64_leaf_fns(al_tail(funcs), m);
  }
}

/// A non-safepoint `call.rt` (site `nogc` hint, no GC/alloc/io effects) to a `no-tc` leaf compiled in the same module:
/// the callee runs without an Alien thread context, so it cannot reach the collector, and the caller's analysis may
/// treat the site as an ordinary call-graph edge whose callee body is then checked transitively.
[[nodiscard]] AlVal xa_be_x64_leaf_call_p(auto op, auto callee, auto attrs, auto leaf_m) {
  return al_and(
    (!al_is_null(leaf_m)),
    [&]() -> AlVal {
      return al_and(
        al_equal(op, "call.rt"),
        [&]() -> AlVal {
          return al_and(
            al_has(leaf_m, callee),
            [&]() -> AlVal {
              return al_and(
                al_is_pair(attrs),
                [&]() -> AlVal {
                  return [&]() -> AlVal {
                    const auto ng = xa_air_v_get_attr(attrs, "nogc");
                    return ((!al_is_null(ng)) &&
                      (!al_is_null(al_tail(ng))) &&
                      ((al_tail(xa_air_v_attr_eff_mask(attrs, int64_t{0}, nullptr)) & int64_t{28}) == int64_t{0}));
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

/// Classify a call for transitive no-heap-regs analysis (strictly stronger than `nogc`: rejects heap-reg RT helpers
/// and variadic staging calls so `r12`/`r13` can be unlocked as callee-saved GPRs in uncounted frames).
// local
[[nodiscard]] AlVal xa_be_x64_nhr_call_deps(auto op, auto args, auto attrs, auto deps, auto leaf_m) {
  const auto callee = xa_air_v_callee_name(args);
  if (al_is_null(callee) || al_truthy(xa_air_v_has_attr_p(attrs, "safepoint"))) {
    return nullptr;
  } else if (al_truthy(xa_air_v_call_op_p(op))) {
    return al_cons(callee, al_if(al_eq(deps, true), [&]() { return nullptr; }, [&]() { return deps; }));
  } else if (al_truthy(xa_be_x64_rt_nhr_p(callee))) {
    return deps;
  } else if (al_truthy(xa_be_x64_leaf_call_p(op, callee, attrs, leaf_m))) {
    return al_cons(callee, al_if(al_eq(deps, true), [&]() { return nullptr; }, [&]() { return deps; }));
  } else {
    return nullptr;
  }
}

/// Scan one block's instructions for no-heap-regs eligibility (excluding alloc, GC, WB, syscall, hp/hl, and fp.get).
// local
[[nodiscard]] AlVal xa_be_x64_nhr_inst_deps(auto insts, auto i, auto n, auto deps, auto leaf_m) {
  if (al_is_null(deps) || (i >= n)) {
    return deps;
  } else {
    const auto ins = xa_air_v_inst_at(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto d1 = [&]() -> AlVal {
      if (al_truthy(xa_air_v_call_op_p(op)) || al_equal(op, "call.rt")) {
        return xa_be_x64_nhr_call_deps(op, xa_air_inst_args(ins), xa_air_inst_attrs(ins), deps, leaf_m);
      } else if (al_equal(op, "h.const") || al_equal(op, "h.refine")) {
        return deps;
      } else if (al_string_eq_at(op, int64_t{0}, "v.")) {
        return deps;
      } else if (al_string_eq_at(op, int64_t{0}, "l.") &&
        (!(al_equal(op, "l.alloc") ||
          al_equal(op, "l.alloc.fill") ||
          al_equal(op, "l.gc.poll") ||
          al_equal(op, "l.sys") ||
          al_equal(op, "l.store.wb") ||
          al_equal(op, "l.fp.get") ||
          al_equal(op, "l.arena.enter") ||
          al_equal(op, "l.arena.exit") ||
          al_equal(op, "l.hp.get") ||
          al_equal(op, "l.hp.set") ||
          al_equal(op, "l.hl.get") ||
          al_equal(op, "l.hl.set")))) {
        return deps;
      } else {
        return nullptr;
      }
    }();
    return xa_be_x64_nhr_inst_deps(insts, al_fx_add(i, int64_t{1}), n, d1, leaf_m);
  }
}

/// Scan all blocks of one function for no-heap-regs eligibility (rejecting handlers, user traps, and non-nhr calls).
// local
[[nodiscard]] AlVal xa_be_x64_nhr_blk_deps(auto blocks, auto i, auto n, auto deps, auto leaf_m) {
  if (al_is_null(deps) || (i >= n)) {
    return deps;
  } else {
    const auto blk = xa_air_v_blk_at(blocks, i);
    const auto ins = xa_air_blk_insts(blk);
    const auto tm = xa_air_blk_term(blk);
    const auto op = al_str(xa_air_term_op(tm));
    const auto args = xa_air_term_args(tm);
    const auto d1 = [&]() -> AlVal {
      if (al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) {
        return nullptr;
      } else if (al_truthy(xa_air_v_call_op_p(op)) || al_equal(op, "tailcall.rt")) {
        return xa_be_x64_nhr_call_deps(op, args, xa_air_term_attrs(tm), deps, leaf_m);
      } else if (al_equal(op, "ret") ||
        al_equal(op, "jump") ||
        al_equal(op, "br") ||
        al_equal(op, "switch") ||
        al_equal(op, "unreachable")) {
        return deps;
      } else if (al_equal(op, "trap") && (!(al_equal(al_str(xa_air_v_op_arg1(al_head(args))), "user")))) {
        return deps;
      } else {
        return nullptr;
      }
    }();
    return xa_be_x64_nhr_blk_deps(
      blocks,
      al_fx_add(i, int64_t{1}),
      n,
      xa_be_x64_nhr_inst_deps(ins, int64_t{0}, xa_air_v_ninsts(ins), d1, leaf_m),
      leaf_m
    );
  }
}

/// Collect optimistic no-heap-regs candidates and call-graph edges across `funcs` for GFP pruning.
// local
[[nodiscard]] AlVal xa_be_x64_nhr_init(auto funcs, auto candidates, auto edges, auto leaf_m) {
  if (al_is_null(funcs)) {
    return al_cons(candidates, edges);
  } else {
    const auto fn = al_head(funcs);
    const auto nm = xa_air_fn_name(fn);
    const auto blocks = xa_air_fn_blocks(fn);
    const auto deps = xa_be_x64_nhr_blk_deps(blocks, int64_t{0}, xa_air_v_nblks(blocks), true, leaf_m);
    return xa_be_x64_nhr_init(
      al_tail(funcs),
      al_if(al_truthy(deps), [&]() { return al_put(candidates, nm, true); }, [&]() { return candidates; }),
      al_if(al_is_pair(deps), [&]() { return al_cons(al_cons(nm, deps), edges); }, [&]() { return edges; }),
      leaf_m
    );
  }
}

/// Prove transitive no-heap-regs over `funcs`: functions in the returned map never read/write `r12`/`r13`
/// directly or transitively (even across mutual recursion) and can unlock `r12`/`r13` as callee-saved GPRs.
[[nodiscard]] AlVal xa_be_x64_compute_nhr_fns(auto funcs) {
  const auto init = xa_be_x64_nhr_init(funcs, AlMap{}, nullptr, xa_be_x64_leaf_fns(funcs, AlMap{}));
  return xa_be_x64_map_or_nil(xa_be_x64_sv_fixpoint(al_tail(init), al_head(init)));
}

/// Build a hoisted `(nhr-fns . nhr-target)` context once per module/chunk (or nil when no function qualifies).
[[nodiscard]] AlVal xa_be_x64_mk_nhr_ctx(auto funcs, auto target) {
  if (al_is_null(target) || (!(al_equal(xa_air_ra_tgt_name(target), "x86-64")))) {
    return nullptr;
  } else {
    const auto nhr = xa_be_x64_compute_nhr_fns(funcs);
    if (al_is_null(nhr)) {
      return nullptr;
    } else {
      return al_cons(nhr, xa_air_ra_target_x64_for_nhr(target));
    }
  }
}

/// True when every callee name in `deps` equals `self-nm` (for single-function self-only no-heap-regs checks).
// local
[[nodiscard]] AlVal xa_be_x64_nhr_all_self_p(auto deps, auto self_nm) {
  if (al_is_null(deps)) {
    return true;
  } else if (al_equal(al_head(deps), self_nm)) {
    return xa_be_x64_nhr_all_self_p(al_tail(deps), self_nm);
  } else {
    return nullptr;
  }
}

/// Single-function no-heap-regs check for callers without module-wide facts: succeeds on leaf, RT-nhr-only,
/// or purely self-recursive functions.
[[nodiscard]] AlVal xa_be_x64_fn_local_nhr_p(auto air_fn) {
  const auto blocks = xa_air_fn_blocks(air_fn);
  const auto deps = xa_be_x64_nhr_blk_deps(blocks, int64_t{0}, xa_air_v_nblks(blocks), true, nullptr);
  if (al_is_null(deps)) {
    return nullptr;
  } else if (al_eq(deps, true)) {
    return true;
  } else {
    return xa_be_x64_nhr_all_self_p(deps, xa_air_fn_name(air_fn));
  }
}

/// Initial IPRA state `(vec leaf-m name-m lbl-m callee-m)` (no-tc no-heap-regs leaves; callee name and label -> mask;
/// leaves called from inside the module), or nil.
[[nodiscard]] AlVal xa_be_x64_ipra_init(auto funcs, auto nhr_ctx) {
  const auto nhr = al_if(al_is_pair(nhr_ctx), [&]() { return al_head(nhr_ctx); }, [&]() { return nullptr; });
  if (!al_truthy(xa_cmod_map_p(nhr))) {
    return nullptr;
  } else {
    const auto leaf_m = xa_be_x64_ipra_leaf_set(funcs, nhr, AlMap{});
    if (al_len(leaf_m) == int64_t{0}) {
      return nullptr;
    } else {
      return std::vector<AlVal>{
        leaf_m,
        AlMap{},
        AlMap{},
        xa_be_x64_ipra_callees(funcs, leaf_m, AlMap{}),
      };
    }
  }
}

/// Leaves in `leaf-m` that some function in `funcs` reaches through a raw leaf call (xa-be-x64-leaf-call-p).
[[nodiscard]] AlVal xa_be_x64_ipra_callees(auto funcs, auto leaf_m, auto m) {
  if (al_is_null(funcs)) {
    return m;
  } else {
    const auto blocks = xa_air_fn_blocks(al_head(funcs));
    return xa_be_x64_ipra_callees(
      al_tail(funcs),
      leaf_m,
      xa_be_x64_ipra_callees_blks(blocks, int64_t{0}, xa_air_v_nblks(blocks), leaf_m, m)
    );
  }
}

/// Block walk of xa-be-x64-ipra-callees.
[[nodiscard]] AlVal xa_be_x64_ipra_callees_blks(auto blocks, auto i, auto n, auto leaf_m, auto m) {
  if (i >= n) {
    return m;
  } else {
    const auto insts = xa_air_blk_insts(xa_air_v_blk_at(blocks, i));
    return xa_be_x64_ipra_callees_blks(
      blocks,
      al_fx_add(i, int64_t{1}),
      n,
      leaf_m,
      xa_be_x64_ipra_callees_insts(insts, int64_t{0}, xa_air_v_ninsts(insts), leaf_m, m)
    );
  }
}

/// Instruction walk of xa-be-x64-ipra-callees.
[[nodiscard]] AlVal xa_be_x64_ipra_callees_insts(auto insts, auto j, auto n, auto leaf_m, auto m) {
  if (j >= n) {
    return m;
  } else {
    const auto ins = xa_air_v_inst_at(insts, j);
    const auto args = xa_air_inst_args(ins);
    const auto callee = al_if(al_is_pair(args), [&]() { return xa_air_v_callee_name(args); }, [&]() { return nullptr; });
    return xa_be_x64_ipra_callees_insts(
      insts,
      al_fx_add(j, int64_t{1}),
      n,
      leaf_m,
      [&]() -> AlVal {
        if (al_is_str(callee) &&
          al_truthy(xa_be_x64_leaf_call_p(
            al_str(xa_air_inst_op(ins)),
            callee,
            xa_air_inst_attrs(ins),
            leaf_m
          ))) {
          return al_put(m, callee, true);
        } else {
          return m;
        }
      }()
    );
  }
}

/// True when `m` is a non-empty map (a module-wide fact set rather than a tag like 'local).
[[nodiscard]] AlVal xa_cmod_map_p(auto m) {
  return ((!al_is_null(m)) && (!al_is_sym(m)) && (!al_is_pair(m)) && (al_len(m) > int64_t{0}));
}

/// Names of the `no-tc` functions in `funcs` that the no-heap-regs analysis proved (their r12/r13 are saved) and
/// whose parameters and results are all integers or raw pointers (an FP/SIMD value crosses the call in XMM registers,
/// which the narrowed clobbers never list).
[[nodiscard]] AlVal xa_be_x64_ipra_leaf_set(auto funcs, auto nhr, auto m) {
  if (al_is_null(funcs)) {
    return m;
  } else if (al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(al_head(funcs)), "no-tc")) &&
    al_has(nhr, xa_air_fn_name(al_head(funcs))) &&
    al_truthy(xa_be_x64_ipra_int_params_p(xa_air_fn_params(al_head(funcs)))) &&
    al_truthy(xa_be_x64_ipra_int_tys_p(xa_air_fn_rets(al_head(funcs))))) {
    return xa_be_x64_ipra_leaf_set(
      al_tail(funcs),
      nhr,
      al_put(m, xa_air_fn_name(al_head(funcs)), true)
    );
  } else {
    return xa_be_x64_ipra_leaf_set(al_tail(funcs), nhr, m);
  }
}

/// True for the integer and raw-pointer AIR types that travel in GPRs only.
[[nodiscard]] AlVal xa_be_x64_ipra_int_ty_p(auto ty) {
  const auto t0 = al_if(al_is_str(ty), [&]() { return ty; }, [&]() { return al_str(ty); });
  return (al_equal(t0, "i64") ||
    al_equal(t0, "i32") ||
    al_equal(t0, "i16") ||
    al_equal(t0, "i8") ||
    al_equal(t0, "b1") ||
    al_equal(t0, "ptr"));
}

/// True when every type in the list is an integer or raw pointer type.
[[nodiscard]] AlVal xa_be_x64_ipra_int_tys_p(auto tys) {
  if (al_is_null(tys)) {
    return true;
  } else if (al_truthy(xa_be_x64_ipra_int_ty_p(al_head(tys)))) {
    return xa_be_x64_ipra_int_tys_p(al_tail(tys));
  } else {
    return nullptr;
  }
}

/// True when every `(name type)` parameter has an integer or raw pointer type.
[[nodiscard]] AlVal xa_be_x64_ipra_int_params_p(auto ps) {
  if (al_is_null(ps)) {
    return true;
  } else if (al_is_pair(al_head(ps)) &&
    al_is_pair(al_tail(al_head(ps))) &&
    al_truthy(xa_be_x64_ipra_int_ty_p(al_nth(int64_t{1}, al_head(ps))))) {
    return xa_be_x64_ipra_int_params_p(al_tail(ps));
  } else {
    return nullptr;
  }
}

/// True when every call argument is an integer literal or an integer/pointer variable.
[[nodiscard]] AlVal xa_be_x64_ipra_int_args_p(auto args, auto valtbl) {
  if (al_is_null(args)) {
    return true;
  } else if (al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-i"))) {
    return xa_be_x64_ipra_int_args_p(al_tail(args), valtbl);
  } else if (al_eq(xa_air_v_op_tag(al_head(args)), al_sym("var")) &&
    al_truthy(xa_be_x64_ipra_int_ty_p(xa_air_v_op_type(al_head(args), valtbl)))) {
    return xa_be_x64_ipra_int_args_p(al_tail(args), valtbl);
  } else {
    return nullptr;
  }
}

/// True when every `(name type)` destination has an integer or raw pointer type.
[[nodiscard]] AlVal xa_be_x64_ipra_int_dsts_p(auto ds) {
  if (al_is_null(ds)) {
    return true;
  } else if (al_truthy(xa_be_x64_ipra_int_ty_p(xa_air_v_dst_type(al_head(ds))))) {
    return xa_be_x64_ipra_int_dsts_p(al_tail(ds));
  } else {
    return nullptr;
  }
}

/// Records the clobber mask of a just-compiled leaf under its name and every entry label of its IR.
[[nodiscard]] AlVal xa_be_x64_ipra_record(auto ipra, auto fn, auto ir) {
  if (al_is_null(ipra) || (!(al_has(al_at_c<0>(ipra), xa_air_fn_name(fn))))) {
    return ipra;
  } else {
    const auto mask = xa_be_x64_ipra_ir_mask(
      ir,
      xa_be_x64_ipra_own_lbls(ir, AlMap{}),
      al_at_c<2>(ipra),
      int64_t{0}
    );
    if (mask < int64_t{0}) {
      return ipra;
    } else {
      return std::vector<AlVal>{
        al_at_c<0>(ipra),
        al_put(al_at_c<1>(ipra), xa_air_fn_name(fn), mask),
        xa_be_x64_ipra_put_lbls(ir, mask, al_at_c<2>(ipra)),
        al_at_c<3>(ipra),
      };
    }
  }
}

/// String labels defined in a function's IR (its entry label and aliases).
[[nodiscard]] AlVal xa_be_x64_ipra_own_lbls(auto ir, auto m) {
  if (al_is_null(ir)) {
    return m;
  } else if ((al_head(al_head(ir)) == int64_t{0}) && al_is_str(al_nth(int64_t{1}, al_head(ir)))) {
    return xa_be_x64_ipra_own_lbls(al_tail(ir), al_put(m, al_nth(int64_t{1}, al_head(ir)), true));
  } else {
    return xa_be_x64_ipra_own_lbls(al_tail(ir), m);
  }
}

/// Maps every string label defined in `ir` to `mask`.
[[nodiscard]] AlVal xa_be_x64_ipra_put_lbls(auto ir, auto mask, auto m) {
  if (al_is_null(ir)) {
    return m;
  } else if ((al_head(al_head(ir)) == int64_t{0}) && al_is_str(al_nth(int64_t{1}, al_head(ir)))) {
    return xa_be_x64_ipra_put_lbls(
      al_tail(ir),
      mask,
      al_put(m, al_nth(int64_t{1}, al_head(ir)), mask)
    );
  } else {
    return xa_be_x64_ipra_put_lbls(al_tail(ir), mask, m);
  }
}

/// Mask contribution of a call or jump target: local numeric labels and the function's own labels add nothing, a
/// no-return runtime error entry never comes back, a recorded leaf adds its mask, anything else is unknown (-1).
[[nodiscard]] AlVal xa_be_x64_ipra_tgt_mask(auto tgt, auto own, auto lbl_m) {
  if (al_is_int(tgt)) {
    return int64_t{0};
  } else if (!al_is_str(tgt)) {
    return int64_t{-1};
  } else if (al_has(own, tgt)) {
    return int64_t{0};
  } else if (al_truthy(xa_be_x64_noreturn_rt_p(tgt))) {
    return int64_t{0};
  } else if (al_has(lbl_m, tgt)) {
    return al_get(lbl_m, tgt);
  } else {
    return int64_t{-1};
  }
}

/// GPRs (read or) written by one final IR instruction for IPRA, or -1 when it is outside the audited set or writes
/// an FP/SIMD register.
[[nodiscard]] AlVal xa_be_x64_ipra_ins_mask(auto ins, auto own, auto lbl_m) {
  const auto op = al_head(ins);
  const auto xar_case_k = op;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{9}:
      {
        return xa_be_x64_ipra_tgt_mask(al_nth(int64_t{1}, ins), own, lbl_m);
      }
      case int64_t{5}:
      case int64_t{6}:
      {
        return xa_be_x64_ipra_tgt_mask(al_nth(int64_t{2}, ins), own, lbl_m);
      }
      case int64_t{7}:
      case int64_t{8}:
      {
        return xa_be_x64_ipra_tgt_mask(al_nth(int64_t{1}, ins), own, lbl_m);
      }
      case int64_t{20}:
      case int64_t{21}:
      case int64_t{75}:
      {
        return int64_t{0};
      }
      case int64_t{18}:
      case int64_t{19}:
      case int64_t{57}:
      {
        return al_shl(int64_t{1}, al_nth(int64_t{1}, ins));
      }
      case int64_t{79}:
      case int64_t{92}:
      {
        return int64_t{-1};
      }
      default: break;
    }
  }
  return xa_be_x64_ccw_ins_gpr_mask(ins);
}

/// Union of the instruction masks of `ir` restricted to the caller-saved GPRs (callee-saved ones are restored by
/// every function's own frame), or -1 as soon as one instruction is unknown.
[[nodiscard]] AlVal xa_be_x64_ipra_ir_mask(auto ir, auto own, auto lbl_m, auto acc) {
  if (al_is_null(ir)) {
    return (acc & int64_t{4039});
  } else {
    const auto m = xa_be_x64_ipra_ins_mask(al_head(ir), own, lbl_m);
    if (m < int64_t{0}) {
      return int64_t{-1};
    } else {
      return xa_be_x64_ipra_ir_mask(al_tail(ir), own, lbl_m, (acc | m));
    }
  }
}

/// Caller-saved allocatable GPR names by register number (r11 is the reserved scratch and never allocated).
[[nodiscard]] AlVal xa_be_x64_ipra_gpr_name(auto r) {
  const auto xar_case_k = r;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{0}:
      {
        return "rax";
      }
      case int64_t{1}:
      {
        return "rcx";
      }
      case int64_t{2}:
      {
        return "rdx";
      }
      case int64_t{6}:
      {
        return "rsi";
      }
      case int64_t{7}:
      {
        return "rdi";
      }
      case int64_t{8}:
      {
        return "r8";
      }
      case int64_t{9}:
      {
        return "r9";
      }
      case int64_t{10}:
      {
        return "r10";
      }
      default: break;
    }
  }
  return nullptr;
}

/// Register names for the bits of `mask` among `regs`.
[[nodiscard]] AlVal xa_be_x64_ipra_mask_names(auto regs, auto mask, auto acc) {
  if (al_is_null(regs)) {
    return al_reverse(acc);
  } else if ((mask & al_shl(int64_t{1}, al_head(regs))) == int64_t{0}) {
    return xa_be_x64_ipra_mask_names(al_tail(regs), mask, acc);
  } else {
    return xa_be_x64_ipra_mask_names(
      al_tail(regs),
      mask,
      al_cons(xa_be_x64_ipra_gpr_name(al_head(regs)), acc)
    );
  }
}

/// Mask of the first `n` SysV integer argument registers (rdi rsi rdx rcx r8 r9), written by the call setup.
[[nodiscard]] AlVal xa_be_x64_ipra_arg_mask(auto n) {
  const auto xar_case_k = n;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{0}:
      {
        return int64_t{0};
      }
      case int64_t{1}:
      {
        return int64_t{128};
      }
      case int64_t{2}:
      {
        return int64_t{192};
      }
      case int64_t{3}:
      {
        return int64_t{196};
      }
      case int64_t{4}:
      {
        return int64_t{198};
      }
      case int64_t{5}:
      {
        return int64_t{454};
      }
      default: break;
    }
  }
  return int64_t{966};
}

/// Narrow the MIR clobbers of every eligible raw leaf call (see xa-be-x64-ipra-site-mask) in `mir` (the
/// xa-be-x64-build-mir-nogc result). MIR block i and instruction j mirror AIR block i, instruction j.
[[nodiscard]] AlVal xa_be_x64_ipra_apply(auto mir, auto air_fn, auto ipra_m) {
  const auto blocks = xa_air_fn_blocks(air_fn);
  if (al_is_null(ipra_m) ||
    (al_len(ipra_m) == int64_t{0}) ||
    al_truthy(xa_air_ra_blocks_have_handler_p(blocks, int64_t{0}, xa_air_v_nblks(blocks)))) {
    return mir;
  } else {
    const auto mfn = al_nth(int64_t{0}, mir);
    return al_cons(al_vec_set(mfn, int64_t{3}, xa_be_x64_ipra_apply_blks(
      blocks,
      int64_t{0},
      xa_air_v_nblks(blocks),
      xa_air_ra_mfn_blks(mfn),
      ipra_m,
      xa_air_fn_valtbl(air_fn)
    )), al_tail(mir));
  }
}

/// Rewrites the MIR blocks for xa-be-x64-ipra-apply, returning the updated block vector.
[[nodiscard]] AlVal xa_be_x64_ipra_apply_blks(auto blocks, auto i, auto n, auto mblks, auto ipra_m, auto valtbl) {
  if (i >= n) {
    return mblks;
  } else {
    const auto insts = xa_air_blk_insts(xa_air_v_blk_at(blocks, i));
    const auto mb = al_vec_ref(mblks, i);
    const auto ms = xa_air_ra_mblk_minsts(mb);
    const auto ms1 = xa_be_x64_ipra_apply_insts(
      insts,
      int64_t{0},
      xa_air_v_ninsts(insts),
      ms,
      ipra_m,
      valtbl
    );
    return xa_be_x64_ipra_apply_blks(
      blocks,
      al_fx_add(i, int64_t{1}),
      n,
      al_if(al_eq(ms1, ms), [&]() { return mblks; }, [&]() { return al_vec_set(mblks, i, al_vec_set(mb, int64_t{4}, ms1)); }),
      ipra_m,
      valtbl
    );
  }
}

/// Replaces each eligible call minst by a plain (non-call) instruction with the narrowed explicit clobbers, returning
/// the updated instruction vector.
[[nodiscard]] AlVal xa_be_x64_ipra_apply_insts(auto insts, auto j, auto n, auto minsts, auto ipra_m, auto valtbl) {
  if (j >= n) {
    return minsts;
  } else {
    const auto mi = al_vec_ref(minsts, j);
    const auto mask = xa_be_x64_ipra_site_mask(xa_air_v_inst_at(insts, j), mi, ipra_m, valtbl);
    return xa_be_x64_ipra_apply_insts(
      insts,
      al_fx_add(j, int64_t{1}),
      n,
      [&]() -> AlVal {
        if (mask >= int64_t{0}) {
          return al_vec_set(minsts, j, xa_air_ra_mk_minst(
            al_at_c<0>(mi),
            al_at_c<1>(mi),
            al_at_c<2>(mi),
            al_cons("flags", xa_be_x64_ipra_mask_names(
              sexp(
                int64_t{0},
                int64_t{1},
                int64_t{2},
                int64_t{6},
                int64_t{7},
                int64_t{8},
                int64_t{9},
                int64_t{10}
              ),
              mask,
              nullptr
            )),
            int64_t{0}
          ));
        } else {
          return minsts;
        }
      }(),
      ipra_m,
      valtbl
    );
  }
}

/// Clobbered GPR mask of an eligible site, or -1: a `nogc` call.rt (no GC/alloc/io effects) with at most six
/// integer/pointer arguments and results to a recorded leaf, whose MIR is a plain call (flag 2 only: no safepoint,
/// cold-call or other bits). Clearing that flag only changes the allocator's crossing and clobber sets: frame layout,
/// stack alignment and frameless decisions come from the AIR scan (xa-be-x64-scan-fn-frame), which still sees the call.
[[nodiscard]] AlVal xa_be_x64_ipra_site_mask(auto ins, auto mi, auto ipra_m, auto valtbl) {
  const auto args = xa_air_inst_args(ins);
  const auto callee = al_if(al_is_pair(args), [&]() { return xa_air_v_callee_name(args); }, [&]() { return nullptr; });
  if (al_is_str(callee) &&
    al_has(ipra_m, callee) &&
    (al_at_c<4>(mi) == int64_t{2}) &&
    (xa_list_len(al_tail(args)) <= int64_t{6}) &&
    al_truthy(xa_be_x64_ipra_int_args_p(al_tail(args), valtbl)) &&
    al_truthy(xa_be_x64_ipra_int_dsts_p(xa_air_inst_dsts(ins))) &&
    al_truthy(xa_be_x64_leaf_call_p(
      al_str(xa_air_inst_op(ins)),
      callee,
      xa_air_inst_attrs(ins),
      ipra_m
    ))) {
    return (al_get(ipra_m, callee) | (int64_t{1} | xa_be_x64_ipra_arg_mask(xa_list_len(al_tail(args)))));
  } else {
    return int64_t{-1};
  }
}

/// Compile one AIR-L function with optional module-wide single-value, GC, and no-heap-regs facts.
[[nodiscard]] AlVal xa_be_x64_compile_fn_with_facts_nhr(auto air_l_fn, auto fn_lbl_map, auto data_map, auto cmod, auto fast_ra_p, auto check_p, auto target, auto sv_m, auto nogc_fns, auto nhr_ctx) {
  return xa_be_x64_compile_fn_with_facts_ipra(
    air_l_fn,
    fn_lbl_map,
    data_map,
    cmod,
    fast_ra_p,
    check_p,
    target,
    sv_m,
    nogc_fns,
    nhr_ctx,
    nullptr
  );
}

/// As xa-be-x64-compile-fn-with-facts-nhr, also narrowing the clobbers of raw leaf calls to the callee masks in `ipra-m`.
[[nodiscard]] AlVal xa_be_x64_compile_fn_with_facts_ipra(auto air_l_fn, auto fn_lbl_map, auto data_map, auto cmod, auto fast_ra_p, auto check_p, auto target, auto sv_m, auto nogc_fns, auto nhr_ctx, auto ipra_m) {
  const auto wide_site = xa_be_x64_wide_abi_site(air_l_fn);
  if (al_is_null(wide_site)) {
    return xa_be_x64_compile_fn_ra_sv_td_ipra(
      air_l_fn,
      fn_lbl_map,
      data_map,
      cmod,
      fast_ra_p,
      check_p,
      target,
      sv_m,
      nullptr,
      nogc_fns,
      nhr_ctx,
      ipra_m
    );
  } else {
    return xa_air_err(al_cat("x64 SIMD: 256-bit vector crosses a function boundary as ", al_cat(wide_site, al_cat(" in ", al_str(xa_air_fn_name(air_l_fn))))));
  }
}

/// Compile one AIR-L function with optional module-wide single-value and GC facts (using local no-heap-regs check).
// local
[[nodiscard]] AlVal xa_be_x64_compile_fn_with_facts(auto air_l_fn, auto fn_lbl_map, auto data_map, auto cmod, auto fast_ra_p, auto check_p, auto target, auto sv_m, auto nogc_fns) {
  return xa_be_x64_compile_fn_with_facts_nhr(
    air_l_fn,
    fn_lbl_map,
    data_map,
    cmod,
    fast_ra_p,
    check_p,
    target,
    sv_m,
    nogc_fns,
    al_sym("local")
  );
}

/// Compile one AIR-L function to x86-64 IR, returning an error value (fail closed) when a 256-bit vector would cross
/// a function boundary, which the SysV lowering cannot carry; otherwise `xa-be-x64-compile-fn-ra` does the work.
[[nodiscard]] AlVal xa_be_x64_compile_fn_with_tgt(auto air_l_fn, auto fn_lbl_map, auto data_map, auto cmod, auto fast_ra_p, auto check_p, auto target) {
  return xa_be_x64_compile_fn_with_facts(
    air_l_fn,
    fn_lbl_map,
    data_map,
    cmod,
    fast_ra_p,
    check_p,
    target,
    nullptr,
    nullptr
  );
}

/// An empty map as nil, so the boolean-join consumers (all nil-guarded) skip their per-branch lookups.
[[nodiscard]] AlVal xa_be_x64_map_or_nil(auto m) {
  if (al_len(m) == int64_t{0}) {
    return nullptr;
  } else {
    return m;
  }
}

/// MIR build (with the `nogc-fns` callee set) plus allocation `(air-fn mir-res ra-res)`: small constants live across a
/// safepoint are first cloned at their uses (xa-air-ra-remat-presplit); if the allocator still spills one, the function
/// is re-lowered once with the spilled constants rematerialized (xa-air-ra-remat-fn) when that keeps the frame no
/// larger. The O(N) fast allocator does neither.
[[nodiscard]] AlVal xa_be_x64_ra_remat(auto air_fn0, auto fast_ra_p, auto check_p, auto target, auto nogc_fns) {
  return xa_be_x64_ra_remat_ipra(air_fn0, fast_ra_p, check_p, target, nogc_fns, nullptr);
}

/// xa-be-x64-ra-remat with the raw leaf call clobbers narrowed by `ipra-m` (callee name -> clobbered GPR mask). A
/// function holding a dual-width AVX2 select (xa-air-opt-lv-avx2-p) whose allocation leaves a 256-bit instruction
/// without a register-resident lowering (the fast allocator, or xa-be-x64-wide-unlowered-p: a spilled vector, or a
/// load / store whose base and offset both spilled) is allocated again with every select sent to its 128-bit arm
/// (xa-air-opt-lv-avx2-strip-fn), so it never fails to compile.
[[nodiscard]] AlVal xa_be_x64_ra_remat_ipra(auto air_fn00, auto fast_ra_p, auto check_p, auto target, auto nogc_fns, auto ipra_m) {
  const auto dual = xa_air_opt_lv_avx2_p(air_fn00);
  const auto r = al_if((al_truthy(dual) && al_truthy(fast_ra_p)), [&]() { return nullptr; }, [&]() { return xa_be_x64_ra_remat_core(air_fn00, fast_ra_p, check_p, target, nogc_fns, ipra_m); });
  if (al_truthy(dual) &&
    (al_is_null(r) ||
      al_truthy(xa_be_x64_wide_unlowered_p(
        al_nth(int64_t{0}, r),
        al_nth(int64_t{1}, al_nth(int64_t{1}, r)),
        xa_air_ra_res_loc_map(al_nth(int64_t{2}, r))
      )))) {
    return xa_be_x64_ra_remat_core(
      xa_air_opt_lv_avx2_strip_fn(air_fn00),
      fast_ra_p,
      check_p,
      target,
      nogc_fns,
      ipra_m
    );
  } else {
    return r;
  }
}

/// xa-be-x64-ra-remat-ipra without the AVX2 retry: the function's product tags are legalized for GC-root rule R1
/// first (xa-air-l-r1w-fn), then its vector offsets fold into SIB displacements (xa-be-x64-vsib-fold-fn).
[[nodiscard]] AlVal xa_be_x64_ra_remat_core(auto air_fn00, auto fast_ra_p, auto check_p, auto target, auto nogc_fns, auto ipra_m) {
  const auto air_fn0 = xa_be_x64_vsib_fold_fn(xa_air_l_r1w_fn(air_fn00));
  const auto air_fn = al_if(al_truthy(fast_ra_p), [&]() { return air_fn0; }, [&]() { return xa_air_ra_remat_presplit(air_fn0, target); });
  const auto mir0 = xa_be_x64_ipra_apply(xa_be_x64_build_mir_nogc(air_fn, target, nogc_fns), air_fn, ipra_m);
  const auto ra0 = al_if(al_truthy(fast_ra_p), [&]() { return xa_air_ra_allocate_fast_opts(al_nth(int64_t{0}, mir0), target, check_p); }, [&]() { return xa_air_ra_allocate_opts(al_nth(int64_t{0}, mir0), target, check_p); });
  const auto fn1 = al_if(al_truthy(fast_ra_p), [&]() { return nullptr; }, [&]() { return xa_air_ra_remat_fn(air_fn, al_nth(int64_t{0}, mir0), ra0, target); });
  if (al_is_null(fn1)) {
    return al_list(air_fn, mir0, ra0);
  } else {
    const auto mir1 = xa_be_x64_ipra_apply(xa_be_x64_build_mir_nogc(fn1, target, nogc_fns), fn1, ipra_m);
    const auto ra1 = xa_air_ra_allocate_opts(al_nth(int64_t{0}, mir1), target, check_p);
    if (al_truthy(xa_air_ra_remat_better_p(ra0, ra1))) {
      return al_list(fn1, mir1, ra1);
    } else {
      return al_list(air_fn, mir0, ra0);
    }
  }
}

/// Lower one ABI-checked AIR-L function with optional module-wide `sv-m`, target descriptor `td`, `nogc-fns`, and
/// `nhr-ctx` (`(nhr-fns . nhr-target)`, `('local . nhr-target)` / `'local` for self-only check, or `nil`).
[[nodiscard]] AlVal xa_be_x64_compile_fn_ra_sv_td_nhr(auto air_l_fn0, auto fn_lbl_map, auto data_map, auto cmod, auto fast_ra_p, auto check_p, auto target0, auto sv_m, auto td, auto nogc_fns, auto nhr_ctx) {
  return xa_be_x64_compile_fn_ra_sv_td_ipra(
    air_l_fn0,
    fn_lbl_map,
    data_map,
    cmod,
    fast_ra_p,
    check_p,
    target0,
    sv_m,
    td,
    nogc_fns,
    nhr_ctx,
    nullptr
  );
}

/// Attach internal proof metadata once per module compilation, never under a user function's string key.
[[nodiscard]] AlVal xa_be_x64_fpx_label_map(auto labels) {
  const auto m = al_if(al_is_null(labels), [&]() { return AlMap{}; }, [&]() { return labels; });
  if (al_has(m, al_sym("xa-fpx-preconditions"))) {
    return m;
  } else {
    return al_put(m, al_sym("xa-fpx-preconditions"), xa_be_x64_fpx_user_table());
  }
}

/// Legalize before RA. Only the private full-runtime XAO label map carries the trusted proof key.
[[nodiscard]] AlVal xa_be_x64_compile_fn_ra_sv_td_ipra(auto air_l_fn0, auto fn_lbl_map, auto data_map, auto cmod, auto fast_ra_p, auto check_p, auto target0, auto sv_m, auto td, auto nogc_fns, auto nhr_ctx, auto ipra_m) {
  const auto rt = al_and(
    fn_lbl_map,
    [&]() -> AlVal {
      return al_get(fn_lbl_map, al_sym("xa-fpx-runtime-preconditions"));
    }
  );
  const auto p = al_or(
    rt,
    [&]() -> AlVal {
      return al_and(
        fn_lbl_map,
        [&]() -> AlVal {
          return al_get(fn_lbl_map, al_sym("xa-fpx-preconditions"));
        }
      );
    }
  );
  return xa_be_x64_compile_fn_legalized(
    xa_be_x64_legalize_fpx(air_l_fn0, p, (!al_is_null(rt))),
    fn_lbl_map,
    data_map,
    cmod,
    fast_ra_p,
    check_p,
    target0,
    sv_m,
    td,
    nogc_fns,
    nhr_ctx,
    ipra_m
  );
}

/// Shared post-legalization backend. Runtime callers must apply their trusted whole-module context first.
[[nodiscard]] AlVal xa_be_x64_compile_fn_legalized(auto air_l_fn0, auto fn_lbl_map, auto data_map, auto cmod, auto fast_ra_p, auto check_p, auto target0, auto sv_m, auto td, auto nogc_fns, auto nhr_ctx, auto ipra_m) {
  if (al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(air_l_fn0), "x64-hw-leaf")) &&
    (al_is_null(td) || (!al_truthy(xa_tgt_windows_p(td))))) {
    return xa_x64_compile_media_leaf(xa_air_fn_name(air_l_fn0), cmod);
  } else if (al_equal(xa_air_fn_name(air_l_fn0), "rt_sha1_blocks_shani") &&
    al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(air_l_fn0), "hw-sha1")) &&
    al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(air_l_fn0), "noguard")) &&
    (al_is_null(td) || (!al_truthy(xa_tgt_windows_p(td))))) {
    const auto bl = xa_be_x64_reserve_blk_lbls(int64_t{2}, cmod);
    return xa_air_ok(
      al_list(
        xa_be_x64_sha1_hw_ir(
          xa_be_x64_fn_lbl("rt_sha1_blocks_shani", fn_lbl_map),
          al_head(bl),
          al_fx_add(al_head(bl), int64_t{1})
        ),
        al_tail(bl),
        al_list(
          int64_t{0},
          int64_t{0},
          int64_t{0},
          al_sym("fast"),
          al_if(al_truthy(check_p), [&]() { return al_list(nullptr, int64_t{0}, true, int64_t{0}); }, [&]() { return nullptr; })
        )
      )
    );
  } else {
    const auto fn0_name = xa_air_fn_name(air_l_fn0);
    const auto nhr_tag = al_if(al_is_pair(nhr_ctx), [&]() { return al_head(nhr_ctx); }, [&]() { return nhr_ctx; });
    const auto nhr_tgt = al_if(al_is_pair(nhr_ctx), [&]() { return al_tail(nhr_ctx); }, [&]() { return nullptr; });
    const auto is_nhr = al_and(
      (!al_truthy(fast_ra_p)),
      [&]() -> AlVal {
        return al_and(
          (!al_truthy(xa_cmod_sandbox_p(cmod))),
          [&]() -> AlVal {
            return al_and(
              al_equal(xa_air_ra_tgt_name(target0), "x86-64"),
              [&]() -> AlVal {
                return [&]() -> AlVal {
                  if (al_eq(nhr_tag, al_sym("local"))) {
                    return xa_be_x64_fn_local_nhr_p(air_l_fn0);
                  } else if (al_is_null(nhr_tag)) {
                    return nullptr;
                  } else {
                    return al_has(nhr_tag, fn0_name);
                  }
                }();
              }
            );
          }
        );
      }
    );
    const auto target = [&]() -> AlVal {
      if (al_truthy(is_nhr)) {
        if (al_is_null(nhr_tgt)) {
          return xa_air_ra_target_x64_for_nhr(target0);
        } else {
          return nhr_tgt;
        }
      } else {
        return target0;
      }
    }();
    const auto eff_nogc = [&]() -> AlVal {
      if (!al_truthy(is_nhr)) {
        return nogc_fns;
      } else if (al_is_null(nogc_fns)) {
        return al_put(AlMap{}, fn0_name, true);
      } else if (al_has(nogc_fns, fn0_name)) {
        return nogc_fns;
      } else {
        return al_put(nogc_fns, fn0_name, true);
      }
    }();
    const auto rm = xa_be_x64_ra_remat_ipra(air_l_fn0, fast_ra_p, check_p, target, eff_nogc, ipra_m);
    const auto air_l_fn = al_nth(int64_t{0}, rm);
    const auto mir_res = al_nth(int64_t{1}, rm);
    const auto mfn = al_nth(int64_t{0}, mir_res);
    const auto vmap = al_nth(int64_t{1}, mir_res);
    const auto vrep_m = al_nth(int64_t{2}, mir_res);
    const auto bmap = al_nth(int64_t{3}, mir_res);
    const auto clo_self_vids = al_nth(int64_t{4}, mir_res);
    const auto ra_res = al_nth(int64_t{2}, rm);
    const auto ra_chk = al_if(al_truthy(check_p), [&]() { return xa_air_ra_check_result(mfn, target, ra_res); }, [&]() { return al_list(true, nullptr); });
    if (al_is_null(al_nth(int64_t{0}, ra_chk))) {
      return xa_air_err(al_cat("Post-RA check failed in ", al_cat(xa_air_fn_name(air_l_fn), al_cat(": ", xa_be_x64_join_errs(al_nth(int64_t{1}, ra_chk))))));
    } else {
      const auto fname = xa_air_fn_name(air_l_fn);
      const auto fn_lbl = xa_be_x64_fn_lbl(fname, fn_lbl_map);
      const auto fattrs = xa_air_fn_attrs(air_l_fn);
      const auto noguard_p = xa_air_v_has_attr_p(fattrs, "noguard");
      const auto entry_aliases = xa_be_x64_fn_entry_aliases(fattrs, nullptr);
      const auto blks = xa_air_fn_blocks(air_l_fn);
      const auto nblks = xa_air_v_nblks(blks);
      const auto bl_res = xa_be_x64_reserve_blk_lbls(nblks, cmod);
      const auto blk_lbl_map = al_head(bl_res);
      const auto cmod1 = al_tail(bl_res);
      const auto loc_map = xa_air_ra_res_loc_map(ra_res);
      const auto use_cnt_m = xa_be_x64_count_fn_uses(blks, nblks, vmap, al_len(xa_air_ra_mfn_vregs(mfn)));
      const auto bjoin_m = xa_be_x64_map_or_nil(xa_be_x64_build_bool_joins(blks, int64_t{0}, nblks, use_cnt_m, AlMap{}));
      const auto emit_ord = xa_be_x64_partition_cold_order_ex(
        xa_air_ra_res_order(ra_res),
        blks,
        bjoin_m,
        nullptr,
        nullptr
      );
      const auto fr0 = xa_be_x64_fr_with_scratch(
        xa_be_x64_build_frame_opts(air_l_fn, mfn, ra_res, vrep_m, al_sym("try-frameless")),
        target
      );
      const auto res0 = xa_be_x64_emit_fn_body_sv_td(
        air_l_fn,
        ra_res,
        loc_map,
        vmap,
        fr0,
        fn_lbl_map,
        data_map,
        fn_lbl,
        entry_aliases,
        noguard_p,
        blk_lbl_map,
        bmap,
        use_cnt_m,
        bjoin_m,
        emit_ord,
        target,
        clo_self_vids,
        cmod1,
        sv_m,
        td
      );
      const auto need_retry = al_and(
        xa_be_x64_fr_frameless_p(fr0),
        [&]() -> AlVal {
          return xa_be_x64_ir_uses_neg_rbp_p(al_head(res0));
        }
      );
      const auto fr = [&]() -> AlVal {
        if (al_truthy(need_retry)) {
          return xa_be_x64_fr_with_scratch(
            xa_be_x64_build_frame_opts(air_l_fn, mfn, ra_res, vrep_m, al_sym("force-frame")),
            target
          );
        } else {
          return fr0;
        }
      }();
      const auto res1 = [&]() -> AlVal {
        if (al_truthy(need_retry)) {
          return xa_be_x64_emit_fn_body_sv_td(
            air_l_fn,
            ra_res,
            loc_map,
            vmap,
            fr,
            fn_lbl_map,
            data_map,
            fn_lbl,
            entry_aliases,
            noguard_p,
            blk_lbl_map,
            bmap,
            use_cnt_m,
            bjoin_m,
            emit_ord,
            target,
            clo_self_vids,
            cmod1,
            sv_m,
            td
          );
        } else {
          return res0;
        }
      }();
      const auto ir_list = al_head(res1);
      const auto new_cmod = al_tail(res1);
      const auto n_vregs = al_len(xa_air_ra_mfn_vregs(mfn));
      const auto n_gc_slots = xa_be_x64_fr_n_tot(fr);
      const auto tot_bytes = xa_be_x64_fr_tot_bytes(fr);
      const auto pushi0 = xa_be_x64_ir_first_pushi(ir_list);
      const auto n_gc_min = al_if((al_is_int(pushi0) && (pushi0 < n_gc_slots) && al_truthy(xa_cmod_o2_p(cmod1))), [&]() { return xa_list_len(xa_be_x64_fr_saved_roots(fr)); }, [&]() { return n_gc_slots; });
      const auto min_guard = al_if(al_truthy(xa_be_x64_fr_frameless_p(fr)), [&]() { return int64_t{0}; }, [&]() { return al_fx_add(tot_bytes, int64_t{16}); });
      const auto chk = [&]() -> AlVal {
        if (al_truthy(check_p)) {
          return xa_be_x64_check_ir_full(
            ir_list,
            xa_be_x64_fr_counted_p(fr),
            n_gc_min,
            noguard_p,
            min_guard
          );
        } else {
          return al_cons(true, nullptr);
        }
      }();
      if (al_is_null(al_head(chk))) {
        return xa_air_err(al_cat("Post-emission IR check failed in ", al_cat(fname, al_cat(": ", xa_be_x64_join_errs(al_tail(chk))))));
      } else {
        return xa_air_ok(
          al_list(
            ir_list,
            new_cmod,
            al_list(
              n_vregs,
              n_gc_slots,
              tot_bytes,
              xa_air_ra_res_mode(ra_res),
              al_if(al_truthy(check_p), [&]() { return al_list(xa_be_x64_fr_counted_p(fr), n_gc_min, noguard_p, min_guard); }, [&]() { return nullptr; })
            )
          )
        );
      }
    }
  }
}

/// Re-run the post-emission check on a checked function's peepholed IR, the instructions the assembler encodes, with
/// the frame facts its compile meta carries; nil when it passes, else the diagnostic (also when the facts are absent).
[[nodiscard]] AlVal xa_be_x64_final_ir_err(auto fname, auto ir, auto meta) {
  const auto ca = xa_nth_safe(int64_t{4}, meta);
  const auto chk = [&]() -> AlVal {
    if (al_is_pair(ca)) {
      return xa_be_x64_check_ir_full(
        ir,
        al_nth(int64_t{0}, ca),
        al_nth(int64_t{1}, ca),
        al_nth(int64_t{2}, ca),
        al_nth(int64_t{3}, ca)
      );
    } else {
      return al_cons(nullptr, al_list("no post-emission frame facts"));
    }
  }();
  if (al_truthy(al_head(chk))) {
    return nullptr;
  } else {
    return al_cat("Post-peephole IR check failed in ", al_cat(fname, al_cat(": ", xa_be_x64_join_errs(al_tail(chk)))));
  }
}

/// Lower one ABI-checked AIR-L function with optional module-wide single-value map `sv-m` and target descriptor `td`.
[[nodiscard]] AlVal xa_be_x64_compile_fn_ra_sv_td(auto air_l_fn0, auto fn_lbl_map, auto data_map, auto cmod, auto fast_ra_p, auto check_p, auto target, auto sv_m, auto td, auto nogc_fns) {
  return xa_be_x64_compile_fn_ra_sv_td_nhr(
    air_l_fn0,
    fn_lbl_map,
    data_map,
    cmod,
    fast_ra_p,
    check_p,
    target,
    sv_m,
    td,
    nogc_fns,
    al_sym("local")
  );
}

/// Lower one ABI-checked AIR-L function with optional module-wide single-value map `sv-m`.
[[nodiscard]] AlVal xa_be_x64_compile_fn_ra_sv(auto air_l_fn, auto fn_lbl_map, auto data_map, auto cmod, auto fast_ra_p, auto check_p, auto target, auto sv_m) {
  return xa_be_x64_compile_fn_ra_sv_td(
    air_l_fn,
    fn_lbl_map,
    data_map,
    cmod,
    fast_ra_p,
    check_p,
    target,
    sv_m,
    nullptr,
    nullptr
  );
}

/// Lower one ABI-checked AIR-L function: MIR build, full or fast RA, optional post-RA check, optimistic frameless
/// emission with automatic framed retry on negative-rbp access, and IR check.
[[nodiscard]] AlVal xa_be_x64_compile_fn_ra(auto air_l_fn, auto fn_lbl_map, auto data_map, auto cmod, auto fast_ra_p, auto check_p, auto target) {
  return xa_be_x64_compile_fn_ra_sv(
    air_l_fn,
    fn_lbl_map,
    data_map,
    cmod,
    fast_ra_p,
    check_p,
    target,
    nullptr
  );
}

/// Compile one AIR-L function to x86-64 IR using the default x86-64 RA target descriptor and caller-chosen check flags.
[[nodiscard]] AlVal xa_be_x64_compile_fn_opts(auto air_l_fn, auto fn_lbl_map, auto data_map, auto cmod, auto fast_ra_p, auto check_p) {
  return xa_be_x64_compile_fn_with_tgt(
    air_l_fn,
    fn_lbl_map,
    data_map,
    cmod,
    fast_ra_p,
    check_p,
    xa_air_ra_target_x64()
  );
}

/// Compile one AIR-L function to x86-64 IR with post-RA and post-emission checks enabled.
[[nodiscard]] AlVal xa_be_x64_compile_fn(auto air_l_fn, auto fn_lbl_map, auto data_map, auto cmod, auto fast_ra_p) {
  return xa_be_x64_compile_fn_opts(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, true);
}

/// Build a lookup map from AIR module `(data name kind payload)` entries for constant lowering.
[[nodiscard]] AlVal xa_be_x64_build_data_map_loop(auto entries, auto dm) {
  if (al_is_null(entries)) {
    return dm;
  } else {
    const auto d = al_head(entries);
    return xa_be_x64_build_data_map_loop(
      al_tail(entries),
      al_put(dm, al_str(al_nth(int64_t{0}, d)), al_list(al_str(al_nth(int64_t{1}, d)), al_nth(int64_t{2}, d)))
    );
  }
}

/// `(qid . cm)` for the quote of data label `lbl`: one shared quote per `vec` or finite `f64` label so out-of-line
/// and every inlined `h.const` load the same `eq`-identical object; `pair`/`map` data get one per reference.
[[nodiscard]] AlVal xa_be_x64_data_quote(auto kind, auto lbl, auto payload, auto cm) {
  if (al_equal(kind, "vec") ||
    (al_equal(kind, "f64") &&
      al_is_f64(payload) &&
      al_is_null(xa_be_x64_float_special_bits(al_str(payload))))) {
    const auto hit = xa_cmod_quote_lbl_get(lbl, payload, cm);
    if (al_is_null(hit)) {
      return xa_cmod_add_quote_lbl(lbl, payload, xa_be_x64_norm_qval(payload), cm);
    } else {
      return al_cons(hit, cm);
    }
  } else {
    return xa_cmod_add_quote(xa_be_x64_norm_qval(payload), cm);
  }
}

/// Compile each function with the same module facts, while threading updated intern tables and, for raw-ABI leaves,
/// the interprocedural clobber facts (`ipra`, see xa-be-x64-ipra-init) that later call sites in the module reuse. The
/// caller peepholes the returned IR, so checked builds also check that peepholed form (xa-be-x64-final-ir-err).
// local
[[nodiscard]] AlVal xa_be_x64_compile_mod_loop_facts(auto funcs, auto fn_lbl_map, auto data_map, auto cmod, auto fast_ra_p, auto check_p, auto target, auto sv_m, auto nogc_fns, auto nhr_ctx, auto ipra, auto acc) {
  if (al_is_null(funcs)) {
    return xa_air_ok(al_list(al_reverse(acc), cmod));
  } else {
    const auto res = xa_be_x64_compile_fn_with_facts_ipra(
      al_head(funcs),
      fn_lbl_map,
      data_map,
      cmod,
      fast_ra_p,
      check_p,
      target,
      sv_m,
      nogc_fns,
      nhr_ctx,
      al_if(al_is_null(ipra), [&]() { return nullptr; }, [&]() { return al_at_c<1>(ipra); })
    );
    if (al_truthy(xa_air_err_p(res))) {
      return res;
    } else {
      const auto payload = al_tail(res);
      const auto fn_ir = al_nth(int64_t{0}, payload);
      const auto cmod1 = al_nth(int64_t{1}, payload);
      const auto e = [&]() -> AlVal {
        if (al_truthy(check_p)) {
          return xa_be_x64_final_ir_err(
            xa_air_fn_name(al_head(funcs)),
            xa_peephole_for_mod(fn_ir, cmod1),
            al_nth(int64_t{2}, payload)
          );
        } else {
          return nullptr;
        }
      }();
      if (al_truthy(e)) {
        return xa_air_err(e);
      } else {
        return xa_be_x64_compile_mod_loop_facts(
          al_tail(funcs),
          fn_lbl_map,
          data_map,
          cmod1,
          fast_ra_p,
          check_p,
          target,
          sv_m,
          nogc_fns,
          nhr_ctx,
          xa_be_x64_ipra_record(ipra, al_head(funcs), fn_ir),
          al_cons(xa_be_x64_ipra_align(ipra, al_head(funcs), fn_ir), acc)
        );
      }
    }
  }
}

/// Starts each raw module leaf that other module functions call on a 32-byte boundary (`align32`, op 191): small hot
/// leaves at a 48 mod 64 start measurably starve the front end; entry points called only from outside stay packed.
[[nodiscard]] AlVal xa_be_x64_ipra_align(auto ipra, auto fn, auto ir) {
  if (al_is_null(ipra) || (!(al_has(al_at_c<3>(ipra), xa_air_fn_name(fn))))) {
    return ir;
  } else {
    return al_cons(sexp(int64_t{191}), ir);
  }
}

/// Compute the GC and no-heap-regs facts once for all functions supplied to the module backend.
[[nodiscard]] AlVal xa_be_x64_compile_mod_loop_tgt_sv(auto funcs, auto fn_lbl_map, auto data_map, auto cmod, auto fast_ra_p, auto check_p, auto target, auto sv_m, auto acc) {
  const auto nhr_ctx = xa_be_x64_mk_nhr_ctx(funcs, target);
  return xa_be_x64_compile_mod_loop_facts(
    funcs,
    xa_be_x64_fpx_label_map(fn_lbl_map),
    data_map,
    cmod,
    fast_ra_p,
    check_p,
    target,
    sv_m,
    xa_be_x64_compute_nogc_fns(funcs),
    nhr_ctx,
    al_if(al_truthy(fast_ra_p), [&]() { return nullptr; }, [&]() { return xa_be_x64_ipra_init(funcs, nhr_ctx); }),
    acc
  );
}

/// Compile every function in an AIR-L module sequentially using a hoisted target descriptor.
[[nodiscard]] AlVal xa_be_x64_compile_mod_loop_tgt(auto funcs, auto fn_lbl_map, auto data_map, auto cmod, auto fast_ra_p, auto check_p, auto target, auto acc) {
  return xa_be_x64_compile_mod_loop_tgt_sv(
    funcs,
    fn_lbl_map,
    data_map,
    cmod,
    fast_ra_p,
    check_p,
    target,
    nullptr,
    acc
  );
}

/// Compile every function in an AIR-L module sequentially while threading updated cmod intern tables.
[[nodiscard]] AlVal xa_be_x64_compile_mod_loop_opts(auto funcs, auto fn_lbl_map, auto data_map, auto cmod, auto fast_ra_p, auto check_p, auto acc) {
  return xa_be_x64_compile_mod_loop_tgt_sv(
    funcs,
    fn_lbl_map,
    data_map,
    cmod,
    fast_ra_p,
    check_p,
    xa_air_ra_target_x64(),
    xa_be_x64_compute_sv_lbls(funcs, fn_lbl_map),
    acc
  );
}

/// Compile a module's function list with post-RA and post-emission checks enabled.
[[nodiscard]] AlVal xa_be_x64_compile_mod_loop(auto funcs, auto fn_lbl_map, auto data_map, auto cmod, auto fast_ra_p, auto acc) {
  return xa_be_x64_compile_mod_loop_opts(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, true, acc);
}

/// Verify and compile an entire AIR-L module to x86-64 IR lists with explicit privilege and check flags.
[[nodiscard]] AlVal xa_be_x64_compile_mod_full_opts(auto air_l_mod, auto fn_lbl_map, auto cmod, auto fast_ra_p, auto allow_priv_p, auto verify_p, auto check_p) {
  const auto vres = al_if(al_truthy(verify_p), [&]() { return xa_air_verify_mod_opts(air_l_mod, allow_priv_p); }, [&]() { return al_list(true, nullptr); });
  if (al_is_null(al_nth(int64_t{0}, vres))) {
    return xa_air_err(al_cat("AIR module verification failed: ", xa_be_x64_join_errs(al_nth(int64_t{1}, vres))));
  } else {
    const auto dm = xa_be_x64_build_data_map_loop(xa_air_mod_data(air_l_mod), AlMap{});
    return xa_be_x64_compile_mod_loop_opts(
      xa_air_mod_funcs(air_l_mod),
      fn_lbl_map,
      dm,
      cmod,
      fast_ra_p,
      check_p,
      nullptr
    );
  }
}

/// Verify and compile an AIR-L module with checks enabled and configurable privileged-op permission.
[[nodiscard]] AlVal xa_be_x64_compile_mod_opts(auto air_l_mod, auto fn_lbl_map, auto cmod, auto fast_ra_p, auto allow_priv_p) {
  return xa_be_x64_compile_mod_full_opts(
    air_l_mod,
    fn_lbl_map,
    cmod,
    fast_ra_p,
    allow_priv_p,
    true,
    true
  );
}

/// Public entry point to verify and compile a standard (non-privileged) AIR-L module to x86-64 IR.
[[nodiscard]] AlVal xa_be_x64_compile_mod(auto air_l_mod, auto fn_lbl_map, auto cmod, auto fast_ra_p) {
  return xa_be_x64_compile_mod_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, nullptr);
}

/// Emit a verified AIR-L fixture as ELF64 so tests can inspect the module
/// backend (exercising module-wide nogc propagation).
// effects: (!io !fs-rw)
[[nodiscard]] AlVal xa_be_x64_nogc_fixture_cli() {
  const auto args = xa_obj_cli_after_dd(al_sys_argv());
  const auto parsed = xa_air_parse_str(al_read_file(al_head(args)));
  const auto md = [&]() -> AlVal {
    if (al_truthy(xa_air_err_p(parsed))) {
      throw std::runtime_error(al_str(al_tail(parsed)));
    } else {
      return al_tail(parsed);
    }
  }();
  const auto cm = xa_cmod_new();
  const auto r = xa_be_x64_compile_mod_opts(md, AlMap{}, cm, nullptr, true);
  const auto irs = [&]() -> AlVal {
    if (al_truthy(xa_air_err_p(r))) {
      throw std::runtime_error(al_str(al_tail(r)));
    } else {
      return al_head(al_tail(r));
    }
  }();
  const auto code = xa_norm_insts(xa_obj_flatten_irs_rev(irs, nullptr));
  const auto defs = xa_obj_x64_collect_defs(code, AlMap{});
  const auto exts = xa_obj_x64_collect_exts(code, defs, AlMap{}, nullptr);
  const auto obj = xa_emit_x64_obj_bundle(code, nullptr, int64_t{0}, nullptr, exts, nullptr);
  (void)(xa_obj_write_file(al_head(al_tail(args)), xa_obj_elf_emit(obj)));
  return int64_t{0};
}

/// Compile an AIR-L module form + raw x86-64 driver + data forms into a standalone Linux x86-64 ELF64 binary.
[[nodiscard]] AlVal xa_be_x64_emit_air_raw_elf(auto forms) {
  const auto pr = xa_air_parse_mod(al_head(forms));
  const auto unit = al_if((al_truthy(al_head(pr)) && al_truthy(al_nth(int64_t{3}, forms))), [&]() { return xa_air_rt_link_fixture(al_tail(pr)); }, [&]() { return al_cons(al_tail(pr), AlMap{}); });
  const auto cr = al_if(al_truthy(al_head(pr)), [&]() { return xa_be_x64_compile_mod_opts(al_head(unit), al_tail(unit), xa_cmod_new(), nullptr, true); }, [&]() { return xa_air_err(al_cat("parse: ", al_str(al_tail(pr)))); });
  if (al_truthy(xa_air_err_p(cr))) {
    throw std::runtime_error(al_str(al_cat("xa-be-x64-emit-air-raw-elf: ", al_str(al_tail(cr)))));
  } else {
    const auto drv = xa_norm_insts(al_head(al_tail(forms)));
    const auto dat = xa_append_fast(
      xa_norm_insts(al_nth(int64_t{2}, forms)),
      xa_norm_insts(al_reverse(xa_cmod_xcmdata(al_nth(int64_t{1}, al_tail(cr)))))
    );
    const auto code = xa_append_fast(
      drv,
      xa_norm_insts(xa_obj_flatten_irs_rev(al_nth(int64_t{0}, al_tail(cr)), nullptr))
    );
    return xa_emit_elf_packed(code, dat, int64_t{0});
  }
}

/// Build the external-symbol map (host runtime name -> absolute address) from the `rt_jit_symtab` alist.
[[nodiscard]] AlVal xa_be_x64_jit_ext_tbl(auto symalist, auto tbl) {
  if (al_is_null(symalist)) {
    return tbl;
  } else {
    const auto ent = al_head(symalist);
    return xa_be_x64_jit_ext_tbl(al_tail(symalist), al_put(tbl, al_head(ent), al_tail(ent)));
  }
}

/// Seed the assembler's global label table with host symbols not shadowed by a unit-local label, so a forward
/// reference to a local definition can never be pre-bound to a same-named runtime address.
[[nodiscard]] AlVal xa_be_x64_jit_seed_tbl(auto symalist, auto local_lbls, auto tbl) {
  if (al_is_null(symalist)) {
    return tbl;
  } else {
    const auto ent = al_head(symalist);
    return xa_be_x64_jit_seed_tbl(
      al_tail(symalist),
      local_lbls,
      al_if(al_has(local_lbls, al_head(ent)), [&]() { return tbl; }, [&]() { return xa_lbl_put(al_head(ent), al_tail(ent), tbl); })
    );
  }
}

/// Look up an external host symbol address, failing closed on names missing from `rt_jit_symtab`.
[[nodiscard]] AlVal xa_be_x64_jit_lookup_ext(auto sym, auto ext_tbl) {
  const auto hit = al_get(ext_tbl, sym);
  if (al_is_null(hit)) {
    throw std::runtime_error(al_str(al_cat("Unknown x86-64 JIT symbol: ", al_str(sym))));
  } else {
    return hit;
  }
}

/// True iff a rel32/RIP-relative reference from anywhere inside the 32 MiB (+64 KiB) JIT buffer at `jitvbase`
/// reaches `addr` without signed 32-bit displacement overflow.
[[nodiscard]] AlVal xa_be_x64_jit_rel32_safe_p(auto addr, auto jitvbase) {
  return (((addr - (jitvbase + int64_t{33619968})) >= int64_t{-2147483648}) &&
    ((addr - jitvbase) <= int64_t{2147483647}));
}

/// Record every string label defined in a normalized IR/data list (numeric labels stay function-local).
[[nodiscard]] AlVal xa_be_x64_jit_collect_lbls(auto insts, auto tbl) {
  if (al_is_null(insts)) {
    return tbl;
  } else {
    const auto ins = al_head(insts);
    if (al_is_pair(ins) && (al_head(ins) == int64_t{0}) && al_is_str(al_nth(int64_t{1}, ins))) {
      return xa_be_x64_jit_collect_lbls(al_tail(insts), al_put(tbl, al_nth(int64_t{1}, ins), true));
    } else {
      return xa_be_x64_jit_collect_lbls(al_tail(insts), tbl);
    }
  }
}

/// Record the string labels of every normalized function IR in `irs`.
[[nodiscard]] AlVal xa_be_x64_jit_collect_irs_lbls(auto irs, auto tbl) {
  if (al_is_null(irs)) {
    return tbl;
  } else {
    return xa_be_x64_jit_collect_irs_lbls(
      al_tail(irs),
      xa_be_x64_jit_collect_lbls(al_head(irs), tbl)
    );
  }
}

/// Add to `need` every string label that a label-referencing opcode in the normalized list `insts` names and the unit
/// does not define: `jmp`/`jmps`/`call`/`mov-ripr`/`quad-label` keep it in slot 1, `jcc`/`jccs`/`lea-rip`/`mov-rrip`
/// in slot 2 (exactly the forms `xa-be-x64-jit-rw-ins` and `xa-be-x64-jit-rewrite-data` resolve against the host).
[[nodiscard]] AlVal xa_be_x64_jit_need_lbls(auto insts, auto local_lbls, auto need) {
  if (al_is_null(insts)) {
    return need;
  } else {
    const auto ins = al_head(insts);
    const auto lbl = [&]() -> AlVal {
      const auto xar_case_k = al_head(ins);
      if (al_is_int(xar_case_k)) {
        switch (al_int(xar_case_k)) {
          case int64_t{7}:
          case int64_t{8}:
          case int64_t{9}:
          case int64_t{17}:
          case int64_t{47}:
          {
            return al_nth(int64_t{1}, ins);
          }
          case int64_t{5}:
          case int64_t{6}:
          case int64_t{15}:
          case int64_t{16}:
          case int64_t{180}:
          {
            return al_nth(int64_t{2}, ins);
          }
          default: break;
        }
      }
      return nullptr;
    }();
    return xa_be_x64_jit_need_lbls(
      al_tail(insts),
      local_lbls,
      al_if((al_is_str(lbl) && (!(al_has(local_lbls, lbl))) && (!(al_has(need, lbl)))), [&]() { return al_put(need, lbl, true); }, [&]() { return need; })
    );
  }
}

/// Collect the external labels referenced by every normalized function IR in `irs`.
[[nodiscard]] AlVal xa_be_x64_jit_need_irs(auto irs, auto local_lbls, auto need) {
  if (al_is_null(irs)) {
    return need;
  } else {
    return xa_be_x64_jit_need_irs(
      al_tail(irs),
      local_lbls,
      xa_be_x64_jit_need_lbls(al_head(irs), local_lbls, need)
    );
  }
}

/// Bind the host symbols a unit references to their `rt_jit_symtab` addresses in one pass over the alist. Only names in
/// `need` are inserted (a later duplicate wins, as in a full-table build), so a unit pays one hash probe per host
/// symbol instead of two full 1,100+ entry map builds; the result is both the external table and the assembler seed.
[[nodiscard]] AlVal xa_be_x64_jit_ext_need(auto symalist, auto need, auto tbl) {
  if (al_is_null(symalist)) {
    return tbl;
  } else {
    const auto ent = al_head(symalist);
    return xa_be_x64_jit_ext_need(
      al_tail(symalist),
      need,
      al_if(al_has(need, al_head(ent)), [&]() { return al_put(tbl, al_head(ent), al_tail(ent)); }, [&]() { return tbl; })
    );
  }
}

/// Normalize every function IR in `irs` to numeric opcodes, preserving order.
[[nodiscard]] AlVal xa_be_x64_jit_norm_irs(auto irs, auto acc) {
  if (al_is_null(irs)) {
    return al_reverse(acc);
  } else {
    return xa_be_x64_jit_norm_irs(al_tail(irs), al_cons(xa_norm_insts(al_head(irs)), acc));
  }
}

/// External target of a label operand: a string label not defined by the unit itself, else nil.
[[nodiscard]] AlVal xa_be_x64_jit_ext_target(auto lbl, auto local_lbls) {
  if (al_is_str(lbl) && (!(al_has(local_lbls, lbl)))) {
    return lbl;
  } else {
    return nullptr;
  }
}

/// Clear the hot and cold code accumulators of an xa-cmod. Plain functions stand in for `xa-cmod-upd` here: that
/// macro is defined in a later module, which the single-pass Stage-0 VM cannot expand inside this file.
[[nodiscard]] AlVal xa_be_x64_cmod_reset_code(auto mod) {
  return al_cons(nullptr, al_cons(nullptr, al_tail(al_tail(mod))));
}

/// Clear only the hot code accumulator of an xa-cmod, keeping its cold code, id counter, and metadata.
[[nodiscard]] AlVal xa_be_x64_cmod_reset_hot(auto mod) {
  return al_cons(nullptr, al_tail(mod));
}

/// Set the pure flag (metadata slot 20) and `xcmo2` (slot 21) of an xa-cmod, as for sandboxed JIT modules.
[[nodiscard]] AlVal xa_be_x64_cmod_set_pure_o2(auto mod, auto o2val) {
  return xa_cmod_with_v(
    mod,
    al_put(al_put(al_tail(al_tail(al_tail(mod))), int64_t{20}, true), int64_t{21}, o2val)
  );
}

/// First veneer id at or after `id` whose `.Ljit_ven_<id>` label collides with no unit-local or external label.
[[nodiscard]] AlVal xa_be_x64_jit_free_ven_id(auto id, auto local_lbls, auto ext_tbl) {
  const auto vlbl = al_cat(".Ljit_ven_", al_str(id));
  if (al_has(local_lbls, vlbl) || al_has(ext_tbl, vlbl)) {
    return xa_be_x64_jit_free_ven_id(al_fx_add(id, int64_t{1}), local_lbls, ext_tbl);
  } else {
    return id;
  }
}

/// Return (label next-id ven-map ven-rev) for the deduplicated register-free far veneer
/// `jmp qword ptr [rip + 2]; ud2; .quad addr` (`FF 25 02 00 00 00 0F 0B` = 796855659068007935 LE + 8-byte addr).
/// Preserves every GPR (including r11 live into rt_tail_guard / rt_tail_guard_chk), flags, and stack.
[[nodiscard]] AlVal xa_be_x64_jit_add_veneer(auto sym, auto jc, auto next_id, auto ven_map, auto ven_rev) {
  const auto hit = al_get(ven_map, sym);
  if (!al_is_null(hit)) {
    return al_list(hit, next_id, ven_map, ven_rev);
  } else {
    const auto addr = xa_be_x64_jit_lookup_ext(sym, al_nth(int64_t{1}, jc));
    const auto vid = xa_be_x64_jit_free_ven_id(next_id, al_nth(int64_t{0}, jc), al_nth(int64_t{1}, jc));
    const auto vlbl = al_cat(".Ljit_ven_", al_str(vid));
    const auto ven_rev2 = al_cons(al_list(int64_t{46}, addr), al_cons(al_list(int64_t{46}, int64_t{796855659068007935LL}), al_cons(al_list(int64_t{0}, vlbl), ven_rev)));
    return al_list(vlbl, al_fx_add(vid, int64_t{1}), al_put(ven_map, sym, vlbl), ven_rev2);
  }
}

/// Rewrite one branch (`op`/`cc` prefix + external `ext`) as a rel32 form when near, else through a far veneer;
/// short rel8 forms are widened since external targets are never within rel8 range.
[[nodiscard]] AlVal xa_be_x64_jit_rw_branch(auto wop, auto cc, auto ext, auto jc, auto next_id, auto ven_map, auto ven_rev, auto acc) {
  const auto addr = xa_be_x64_jit_lookup_ext(ext, al_nth(int64_t{1}, jc));
  if (al_truthy(xa_be_x64_jit_rel32_safe_p(addr, al_nth(int64_t{2}, jc)))) {
    return al_list(
      al_cons(al_if(al_is_null(cc), [&]() { return al_list(wop, ext); }, [&]() { return al_list(wop, cc, ext); }), acc),
      next_id,
      ven_map,
      ven_rev
    );
  } else {
    const auto vr = xa_be_x64_jit_add_veneer(ext, jc, next_id, ven_map, ven_rev);
    const auto vlbl = al_nth(int64_t{0}, vr);
    return al_list(
      al_cons(al_if(al_is_null(cc), [&]() { return al_list(wop, vlbl); }, [&]() { return al_list(wop, cc, vlbl); }), acc),
      al_nth(int64_t{1}, vr),
      al_nth(int64_t{2}, vr),
      al_nth(int64_t{3}, vr)
    );
  }
}

/// Rewrite one normalized instruction against the JIT link context `jc` = (local-lbls ext-tbl jitvbase), returning
/// (acc next-id ven-map ven-rev): far `lea-rip`/`mov-rrip` become `movabs` (+ load), far `mov-ripr` stores go
/// through r11, and external `quad-label` words become absolute quads.
[[nodiscard]] AlVal xa_be_x64_jit_rw_ins(auto ins, auto jc, auto next_id, auto ven_map, auto ven_rev, auto acc) {
  const auto op = al_head(ins);
  const auto local_lbls = al_nth(int64_t{0}, jc);
  const auto ext_tbl = al_nth(int64_t{1}, jc);
  const auto jitvbase = al_nth(int64_t{2}, jc);
  if ((op == int64_t{7}) || (op == int64_t{8}) || (op == int64_t{9})) {
    const auto ext = xa_be_x64_jit_ext_target(al_nth(int64_t{1}, ins), local_lbls);
    if (al_is_null(ext)) {
      return al_list(al_cons(ins, acc), next_id, ven_map, ven_rev);
    } else {
      return xa_be_x64_jit_rw_branch(
        ((op == int64_t{9}) ? int64_t{9} : int64_t{7}),
        nullptr,
        ext,
        jc,
        next_id,
        ven_map,
        ven_rev,
        acc
      );
    }
  } else if ((op == int64_t{5}) || (op == int64_t{6})) {
    const auto ext = xa_be_x64_jit_ext_target(al_nth(int64_t{2}, ins), local_lbls);
    if (al_is_null(ext)) {
      return al_list(al_cons(ins, acc), next_id, ven_map, ven_rev);
    } else {
      return xa_be_x64_jit_rw_branch(
        int64_t{5},
        al_nth(int64_t{1}, ins),
        ext,
        jc,
        next_id,
        ven_map,
        ven_rev,
        acc
      );
    }
  } else if ((op == int64_t{15}) || (op == int64_t{16})) {
    const auto ext = xa_be_x64_jit_ext_target(al_nth(int64_t{2}, ins), local_lbls);
    if (al_is_null(ext)) {
      return al_list(al_cons(ins, acc), next_id, ven_map, ven_rev);
    } else {
      const auto addr = xa_be_x64_jit_lookup_ext(ext, ext_tbl);
      const auto reg = al_nth(int64_t{1}, ins);
      if (al_truthy(xa_be_x64_jit_rel32_safe_p(addr, jitvbase))) {
        return al_list(al_cons(ins, acc), next_id, ven_map, ven_rev);
      } else if (op == int64_t{15}) {
        return al_list(al_cons(al_list(int64_t{4}, reg, addr), acc), next_id, ven_map, ven_rev);
      } else {
        return al_list(
          al_cons(al_list(int64_t{2}, reg, reg, int64_t{0}), al_cons(al_list(int64_t{4}, reg, addr), acc)),
          next_id,
          ven_map,
          ven_rev
        );
      }
    }
  } else if (op == int64_t{17}) {
    const auto ext = xa_be_x64_jit_ext_target(al_nth(int64_t{1}, ins), local_lbls);
    if (al_is_null(ext)) {
      return al_list(al_cons(ins, acc), next_id, ven_map, ven_rev);
    } else {
      const auto addr = xa_be_x64_jit_lookup_ext(ext, ext_tbl);
      const auto reg = al_nth(int64_t{2}, ins);
      if (al_truthy(xa_be_x64_jit_rel32_safe_p(addr, jitvbase))) {
        return al_list(al_cons(ins, acc), next_id, ven_map, ven_rev);
      } else if (reg == int64_t{11}) {
        throw std::runtime_error(al_str("x86-64 JIT far mov-ripr from r11 unsupported"));
      } else {
        return al_list(
          al_cons(al_list(int64_t{3}, int64_t{11}, int64_t{0}, reg), al_cons(al_list(int64_t{4}, int64_t{11}, addr), acc)),
          next_id,
          ven_map,
          ven_rev
        );
      }
    }
  } else if (op == int64_t{180}) {
    const auto ext = xa_be_x64_jit_ext_target(al_nth(int64_t{2}, ins), local_lbls);
    if (al_is_null(ext)) {
      return al_list(al_cons(ins, acc), next_id, ven_map, ven_rev);
    } else {
      const auto addr = xa_be_x64_jit_lookup_ext(ext, ext_tbl);
      const auto reg = al_nth(int64_t{1}, ins);
      if (al_truthy(xa_be_x64_jit_rel32_safe_p(addr, jitvbase))) {
        return al_list(al_cons(ins, acc), next_id, ven_map, ven_rev);
      } else {
        return al_list(
          al_cons(al_list(int64_t{81}, reg, int64_t{11}, int64_t{0}), al_cons(al_list(int64_t{4}, int64_t{11}, addr), acc)),
          next_id,
          ven_map,
          ven_rev
        );
      }
    }
  } else if (op == int64_t{47}) {
    const auto ext = xa_be_x64_jit_ext_target(al_nth(int64_t{1}, ins), local_lbls);
    if (al_is_null(ext)) {
      return al_list(al_cons(ins, acc), next_id, ven_map, ven_rev);
    } else {
      return al_list(
        al_cons(al_list(int64_t{46}, xa_be_x64_jit_lookup_ext(ext, ext_tbl)), acc),
        next_id,
        ven_map,
        ven_rev
      );
    }
  } else {
    return al_list(al_cons(ins, acc), next_id, ven_map, ven_rev);
  }
}

/// Rewrite normalized function IR, threading veneer state only for opcodes with possible external references.
[[nodiscard]] AlVal xa_be_x64_jit_rw_loop(auto insts, auto jc, auto next_id, auto ven_map, auto ven_rev, auto acc) {
  if (al_is_null(insts)) {
    return al_list(al_reverse(acc), next_id, ven_map, ven_rev);
  } else {
    const auto ins = al_head(insts);
    const auto xar_case_k = al_head(ins);
    if (al_is_int(xar_case_k)) {
      switch (al_int(xar_case_k)) {
        case int64_t{5}:
        case int64_t{6}:
        case int64_t{7}:
        case int64_t{8}:
        case int64_t{9}:
        case int64_t{15}:
        case int64_t{16}:
        case int64_t{17}:
        case int64_t{47}:
        case int64_t{180}:
        {
          const auto r = xa_be_x64_jit_rw_ins(ins, jc, next_id, ven_map, ven_rev, acc);
          return xa_be_x64_jit_rw_loop(
            al_tail(insts),
            jc,
            al_nth(int64_t{1}, r),
            al_nth(int64_t{2}, r),
            al_nth(int64_t{3}, r),
            al_nth(int64_t{0}, r)
          );
        }
        default: break;
      }
    }
    return xa_be_x64_jit_rw_loop(al_tail(insts), jc, next_id, ven_map, ven_rev, al_cons(ins, acc));
  }
}

/// Resolve external `quad-label` words in JIT data to absolute host addresses (all data references are absolute).
[[nodiscard]] AlVal xa_be_x64_jit_rewrite_data(auto dforms, auto local_lbls, auto ext_tbl, auto acc) {
  if (al_is_null(dforms)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(dforms);
    const auto ext = al_if((al_head(ins) == int64_t{47}), [&]() { return xa_be_x64_jit_ext_target(al_nth(int64_t{1}, ins), local_lbls); }, [&]() { return nullptr; });
    return xa_be_x64_jit_rewrite_data(
      al_tail(dforms),
      local_lbls,
      ext_tbl,
      al_cons(al_if(al_is_null(ext), [&]() { return ins; }, [&]() { return al_list(int64_t{46}, xa_be_x64_jit_lookup_ext(ext, ext_tbl)); }), acc)
    );
  }
}

/// Rewrite and stream each function IR into `sst` (per-function numeric label scopes), threading veneer state;
/// returns (sst next-id ven-map ven-rev).
[[nodiscard]] AlVal xa_be_x64_jit_stream_irs(auto irs, auto jc, auto next_id, auto ven_map, auto ven_rev, auto sst) {
  if (al_is_null(irs)) {
    return al_list(sst, next_id, ven_map, ven_rev);
  } else {
    const auto rw = xa_be_x64_jit_rw_loop(al_head(irs), jc, next_id, ven_map, ven_rev, nullptr);
    return xa_be_x64_jit_stream_irs(
      al_tail(irs),
      jc,
      al_nth(int64_t{1}, rw),
      al_nth(int64_t{2}, rw),
      al_nth(int64_t{3}, rw),
      xa_stream_add_fn_ir(al_nth(int64_t{0}, rw), al_nth(int64_t{2}, jc), sst)
    );
  }
}

/// Link user, init, and top-level IR plus data into a W^X JIT package at `jitvbase`: user functions precede
/// `xa_init_program` (the backtrace symbolization bound), top-level code and far veneers follow it. The host-symbol
/// table holds only the externals the unit references (per call, so nothing is shared or stale across threads or
/// units); it doubles as the assembler seed since no referenced external is a unit-local label.
[[nodiscard]] AlVal xa_be_x64_emit_jit(auto u_irs, auto init_ir, auto top_irs, auto udata, auto symalist, auto jitvbase) {
  const auto u_n = xa_be_x64_jit_norm_irs(u_irs, nullptr);
  const auto init_n = xa_norm_insts(init_ir);
  const auto top_n = xa_be_x64_jit_norm_irs(top_irs, nullptr);
  const auto udata_n = xa_norm_insts(udata);
  const auto local_lbls = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = AlMap{};
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_jit_collect_irs_lbls(u_n, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_be_x64_jit_collect_lbls(init_n, _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_be_x64_jit_collect_irs_lbls(top_n, _x_th_3);
    return xa_be_x64_jit_collect_lbls(udata_n, _x_th_4);
  }();
  const auto need = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = AlMap{};
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_jit_need_irs(u_n, local_lbls, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_be_x64_jit_need_lbls(init_n, local_lbls, _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_be_x64_jit_need_irs(top_n, local_lbls, _x_th_3);
    return xa_be_x64_jit_need_lbls(udata_n, local_lbls, _x_th_4);
  }();
  const auto ext_tbl = al_if((al_len(need) == int64_t{0}), [&]() { return AlMap{}; }, [&]() { return xa_be_x64_jit_ext_need(symalist, need, AlMap{}); });
  const auto jc = al_list(local_lbls, ext_tbl, jitvbase);
  const auto sst0 = xa_stream_new(int64_t{0}, ext_tbl);
  const auto r1 = xa_be_x64_jit_stream_irs(u_n, jc, int64_t{0}, AlMap{}, nullptr, sst0);
  const auto r2 = xa_be_x64_jit_stream_irs(
    al_list(init_n),
    jc,
    al_nth(int64_t{1}, r1),
    al_nth(int64_t{2}, r1),
    al_nth(int64_t{3}, r1),
    al_nth(int64_t{0}, r1)
  );
  const auto r3 = xa_be_x64_jit_stream_irs(
    top_n,
    jc,
    al_nth(int64_t{1}, r2),
    al_nth(int64_t{2}, r2),
    al_nth(int64_t{3}, r2),
    al_nth(int64_t{0}, r2)
  );
  const auto ven_rev = al_nth(int64_t{3}, r3);
  const auto sst4 = al_if(al_is_null(ven_rev), [&]() { return al_nth(int64_t{0}, r3); }, [&]() { return xa_stream_add_ir(al_reverse(ven_rev), jitvbase, al_nth(int64_t{0}, r3)); });
  return xa_stream_finish_jit(
    sst4,
    xa_be_x64_jit_rewrite_data(udata_n, local_lbls, ext_tbl, nullptr),
    jitvbase
  );
}

/// Synthesize the JIT unit's `xa_init_program`: frame-sized gs:[504] stack check, sandbox fuel tick, counted frame,
/// symbol/bigint/quote init, the rt_w2s_jit_init_freeze hook (non-sandbox units: a multicore CLI unit's constants go
/// to the perm heap before any top-level form runs), then a call to the post-init top-level function (no standalone
/// const freeze or sandbox-worker skip: those belong to the host binary); returns (cmod . peepholed-ir).
[[nodiscard]] AlVal xa_be_x64_jit_init_program_ir(auto cmod, auto top_fn, auto fn_lbl_map) {
  const auto initregs = al_list(int64_t{3}, int64_t{14}, int64_t{15});
  const auto ctx0 = make_xa_fnctx(
    "",
    "",
    nullptr,
    nullptr,
    int64_t{0},
    int64_t{0},
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    initregs,
    int64_t{0},
    nullptr
  );
  const auto qmod0 = xa_be_x64_cmod_reset_code(cmod);
  const auto rq = xa_init_quotes_loop(al_reverse(xa_cmod_xcmquos(qmod0)), ctx0, qmod0);
  const auto qmod1 = al_tail(rq);
  const auto quocode = al_reverse(xa_cmod_xcmcode(qmod1));
  const auto smod2 = xa_be_x64_cmod_reset_hot(qmod1);
  const auto objpfx = xa_cmod_xcmobjpfx(smod2);
  const auto nslots0 = al_fx_add(int64_t{3}, xa_fnctx_xfcmaxslot(al_head(rq)));
  const auto nslots = al_if(((nslots0 & int64_t{1}) == int64_t{0}), [&]() { return al_fx_add(nslots0, int64_t{1}); }, [&]() { return nslots0; });
  const auto sb_p = xa_cmod_sandbox_p(smod2);
  [[maybe_unused]] const auto _sb_fchk = [&]() -> AlVal {
    if (al_truthy(sb_p) && (nslots > int64_t{4096})) {
      throw std::runtime_error(al_str("Sandbox frame size limit exceeded"));
    } else {
      return true;
    }
  }();
  const auto sg_st = xa_be_x64_emit_stack_guard(
    al_fx_mul(int64_t{8}, al_fx_add(nslots, int64_t{4})),
    al_list(al_list(al_list(int64_t{0}, "xa_init_program")), nullptr, smod2)
  );
  const auto b0 = al_nth(int64_t{0}, sg_st);
  const auto smod3 = al_nth(int64_t{2}, sg_st);
  const auto b1 = [&]() -> AlVal {
    if (al_truthy(sb_p)) {
      return xa_asm(
        b0,
        mov_rgs(int64_t{11}, int64_t{328}),
        sub_ri(int64_t{11}, int64_t{1}),
        mov_gsr(int64_t{328}, int64_t{11}),
        jcc("l", "rt_sandbox_fuel_err")
      );
    } else {
      return b0;
    }
  }();
  const auto b2 = xa_rt_pro_with(nslots, int64_t{0}, b1);
  const auto b3 = xa_init_syms_buf(al_reverse(xa_cmod_xcmsymord(smod3)), objpfx, b2);
  const auto b4 = xa_init_bigs_buf(al_reverse(xa_cmod_xcmbigord(smod3)), objpfx, b3);
  const auto b5 = xa_rev_prepend(quocode, b4);
  const auto b5f = al_if(al_truthy(sb_p), [&]() { return b5; }, [&]() { return xa_asm(b5, call("rt_w2s_jit_init_freeze")); });
  const auto b6 = al_if(al_is_null(xa_cmod_xcmtops(smod3)), [&]() { return b5f; }, [&]() { return xa_asm(b5f, call(xa_be_x64_fn_lbl(top_fn, fn_lbl_map))); });
  const auto b7 = xa_rt_epi_onto(b6);
  return al_cons(smod3, xa_peephole_for_mod(al_reverse(b7), smod3));
}

/// Compile AIR-L functions to peepholed x86-64 IR lists one after another (`o2-peep-p`: the AOT O2 peephole used for
/// non-sandbox user code, else the module peephole), threading cmod intern tables; returns (irs . cmod).
[[nodiscard]] AlVal xa_be_x64_jit_compile_irs_seq(auto funcs, auto fn_lbl_map, auto data_map, auto cmod, auto fast_ra_p, auto check_p, auto o2_peep_p, auto target, auto nogc_fns, auto nhr_ctx, auto acc) {
  if (al_is_null(funcs)) {
    return al_cons(al_reverse(acc), cmod);
  } else {
    const auto res = xa_be_x64_compile_fn_with_facts_nhr(
      al_head(funcs),
      fn_lbl_map,
      data_map,
      cmod,
      fast_ra_p,
      check_p,
      target,
      nullptr,
      nogc_fns,
      nhr_ctx
    );
    if (al_truthy(xa_air_err_p(res))) {
      throw std::runtime_error(al_str(al_tail(res)));
    } else {
      const auto payload = al_tail(res);
      const auto cmod1 = xa_be_x64_cmod_reset_hot(al_nth(int64_t{1}, payload));
      const auto ir = al_nth(int64_t{0}, payload);
      const auto opt = al_if(al_truthy(o2_peep_p), [&]() { return xa_peephole_o2(ir); }, [&]() { return xa_peephole_for_mod(ir, cmod1); });
      return xa_be_x64_jit_compile_irs_seq(
        al_tail(funcs),
        fn_lbl_map,
        data_map,
        cmod1,
        fast_ra_p,
        check_p,
        o2_peep_p,
        target,
        nogc_fns,
        nhr_ctx,
        al_cons(opt, acc)
      );
    }
  }
}

/// Label-id span reserved for each parallel JIT codegen chunk (chunk k counts up from `id0 + (k+1) * span`), so worker
/// labels never collide; a chunk that would outgrow it fails closed in `xa-be-x64-jit-par-merge`.
[[nodiscard]] AlVal xa_be_x64_jit_par_span() {
  return int64_t{10000000};
}

/// Worker cmod for one chunk: the fork-time module (its intern maps resolve what earlier code interned) with empty code,
/// cold code, intern order lists, quotes and data, and the chunk's private label-id base.
[[nodiscard]] AlVal xa_be_x64_jit_par_cmod(auto mod, auto base_id) {
  const auto v = al_tail(al_tail(al_tail(mod)));
  return al_cons(nullptr, al_cons(nullptr, al_cons(base_id, al_put(al_put(al_put(al_put(al_put(v, int64_t{7}, nullptr), int64_t{9}, nullptr), int64_t{11}, nullptr), int64_t{12}, nullptr), int64_t{13}, nullptr))));
}

/// `pmap-vec` worker: compile one contiguous chunk of functions in order, exactly as the sequential loop would from the
/// fork-time module; returns #(irs symord strord bigord quos data cold base-id final-id), the lists holding only
/// what the chunk added (newest first).
[[nodiscard]] AlVal xa_be_x64_jit_par_chunk(auto task) {
  const auto r = xa_be_x64_jit_compile_irs_seq(
    al_at_c<1>(task),
    al_at_c<3>(task),
    al_at_c<4>(task),
    al_at_c<2>(task),
    al_at_c<5>(task),
    al_at_c<6>(task),
    al_at_c<7>(task),
    xa_air_ra_target_x64(),
    al_at_c<8>(task),
    al_at_c<9>(task),
    nullptr
  );
  const auto cm = al_tail(r);
  return std::vector<AlVal>{
    al_head(r),
    xa_cmod_xcmsymord(cm),
    xa_cmod_xcmstrord(cm),
    xa_cmod_xcmbigord(cm),
    xa_cmod_xcmquos(cm),
    xa_cmod_xcmdata(cm),
    xa_cmod_xcmcold(cm),
    al_at_c<0>(task),
    xa_cmod_xcmid(cm),
  };
}

/// Build the contiguous, order-preserving chunk tasks from the chunk lists of `xa-be-x64-jit-par-split`.
[[nodiscard]] AlVal xa_be_x64_jit_par_tasks(auto chunks, auto k, auto id0, auto cmod, auto fn_lbl_map, auto data_map, auto fast_ra_p, auto check_p, auto o2_peep_p, auto nogc_fns, auto nhr_ctx, auto acc) {
  if (al_is_null(chunks)) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    const auto base = al_fx_add(id0, al_fx_mul(al_fx_add(k, int64_t{1}), xa_be_x64_jit_par_span()));
    return xa_be_x64_jit_par_tasks(
      al_tail(chunks),
      al_fx_add(k, int64_t{1}),
      id0,
      cmod,
      fn_lbl_map,
      data_map,
      fast_ra_p,
      check_p,
      o2_peep_p,
      nogc_fns,
      nhr_ctx,
      al_cons(std::vector<AlVal>{
        base,
        al_head(chunks),
        xa_be_x64_jit_par_cmod(cmod, base),
        fn_lbl_map,
        data_map,
        fast_ra_p,
        check_p,
        o2_peep_p,
        nogc_fns,
        nhr_ctx,
      }, acc)
    );
  }
}

/// Codegen cost proxy of one AIR-L function: its instruction count plus one per block.
[[nodiscard]] AlVal xa_be_x64_jit_fn_weight_loop(auto blks, auto i, auto n, auto acc) {
  if (i >= n) {
    return acc;
  } else {
    return xa_be_x64_jit_fn_weight_loop(
      blks,
      al_fx_add(i, int64_t{1}),
      n,
      al_fx_add(acc, al_fx_add(int64_t{1}, xa_air_v_ninsts(xa_air_blk_insts(xa_air_v_blk_at(blks, i)))))
    );
  }
}

/// Weights of `funcs` in order.
[[nodiscard]] AlVal xa_be_x64_jit_fn_weights(auto funcs, auto acc) {
  if (al_is_null(funcs)) {
    return al_reverse(acc);
  } else {
    const auto blks = xa_air_fn_blocks(al_head(funcs));
    return xa_be_x64_jit_fn_weights(
      al_tail(funcs),
      al_cons(xa_be_x64_jit_fn_weight_loop(blks, int64_t{0}, xa_air_v_nblks(blks), int64_t{0}), acc)
    );
  }
}

/// Index of the first chunk boundary `j*wt/k` (j <= k) that cumulative weight `c` has not reached.
[[nodiscard]] AlVal xa_be_x64_jit_par_next_j(auto c, auto k, auto wt, auto j) {
  if ((j < k) && (al_fx_mul(c, k) >= al_fx_mul(j, wt))) {
    return xa_be_x64_jit_par_next_j(c, k, wt, al_fx_add(j, int64_t{1}));
  } else {
    return j;
  }
}

/// Cut `funcs` (weights `ws`, total `wt`) into at most `k` contiguous non-empty chunks of about `wt/k` weight each,
/// closing a chunk once the running weight `c` passes the next boundary; deterministic in the input alone.
[[nodiscard]] AlVal xa_be_x64_jit_par_split(auto funcs, auto ws, auto k, auto wt, auto c, auto j, auto cur, auto acc) {
  if (al_is_null(funcs)) {
    return al_reverse(al_if(al_is_null(cur), [&]() { return acc; }, [&]() { return al_cons(al_reverse(cur), acc); }));
  } else {
    const auto c1 = al_fx_add(c, al_head(ws));
    const auto cur1 = al_cons(al_head(funcs), cur);
    if ((j < k) && (al_fx_mul(c1, k) >= al_fx_mul(j, wt))) {
      return xa_be_x64_jit_par_split(
        al_tail(funcs),
        al_tail(ws),
        k,
        wt,
        c1,
        xa_be_x64_jit_par_next_j(c1, k, wt, j),
        nullptr,
        al_cons(al_reverse(cur1), acc)
      );
    } else {
      return xa_be_x64_jit_par_split(al_tail(funcs), al_tail(ws), k, wt, c1, j, cur1, acc);
    }
  }
}

/// Sum of a weight list.
[[nodiscard]] AlVal xa_be_x64_jit_sum(auto ws, auto acc) {
  if (al_is_null(ws)) {
    return acc;
  } else {
    return xa_be_x64_jit_sum(al_tail(ws), al_fx_add(acc, al_head(ws)));
  }
}

/// Fold one chunk's new intern entries (`fwd`, oldest first) into the module table `tbl` and order list `mord`: a key
/// that an earlier chunk already interned keeps the module's id, and the chunk's label (`pfx` + id) for it is mapped to
/// the module label in `ren`, exactly the dedup a sequential compile performs; returns (tbl mord ren).
[[nodiscard]] AlVal xa_be_x64_jit_par_merge_ord(auto fwd, auto pfx, auto mod, auto tbl, auto mord, auto ren) {
  if (al_is_null(fwd)) {
    return al_list(tbl, mord, ren);
  } else {
    const auto it = al_head(fwd);
    const auto hit = xa_sb_get_val(al_tail(it), tbl);
    if (al_is_null(hit)) {
      return xa_be_x64_jit_par_merge_ord(
        al_tail(fwd),
        pfx,
        mod,
        xa_sb_put(al_tail(it), al_head(it), tbl),
        al_cons(it, mord),
        ren
      );
    } else {
      return xa_be_x64_jit_par_merge_ord(
        al_tail(fwd),
        pfx,
        mod,
        tbl,
        mord,
        al_put(ren, xa_obj_sym(pfx, al_head(it), mod), xa_obj_sym(pfx, hit, mod))
      );
    }
  }
}

/// The renamed label operand of one IR instruction (label-bearing opcodes as in `xa-be-x64-jit-need-lbls`, symbolic or
/// numeric), or nil when it carries no label from `ren`.
[[nodiscard]] AlVal xa_be_x64_jit_par_ren_lbl(auto ins, auto ren) {
  const auto op = al_if(al_is_int(al_head(ins)), [&]() { return al_head(ins); }, [&]() { return xa_op_id(al_head(ins)); });
  const auto xar_case_k = op;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{7}:
      case int64_t{8}:
      case int64_t{9}:
      case int64_t{17}:
      case int64_t{47}:
      {
        return al_get(ren, al_nth(int64_t{1}, ins));
      }
      case int64_t{5}:
      case int64_t{6}:
      case int64_t{15}:
      case int64_t{16}:
      {
        return al_get(ren, al_nth(int64_t{2}, ins));
      }
      default: break;
    }
  }
  return nullptr;
}

/// True when some instruction of `insts` references a label renamed in `ren`.
[[nodiscard]] AlVal xa_be_x64_jit_par_ren_hit_p(auto insts, auto ren) {
  if (al_is_null(insts)) {
    return nullptr;
  } else if (al_is_null(xa_be_x64_jit_par_ren_lbl(al_head(insts), ren))) {
    return xa_be_x64_jit_par_ren_hit_p(al_tail(insts), ren);
  } else {
    return true;
  }
}

/// Rewrite the label operands of `insts` through `ren` (renamed instructions come out in numeric-opcode form).
[[nodiscard]] AlVal xa_be_x64_jit_par_ren_insts(auto insts, auto ren, auto acc) {
  if (al_is_null(insts)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(insts);
    const auto nl = xa_be_x64_jit_par_ren_lbl(ins, ren);
    const auto op = al_if(al_is_int(al_head(ins)), [&]() { return al_head(ins); }, [&]() { return xa_op_id(al_head(ins)); });
    return xa_be_x64_jit_par_ren_insts(
      al_tail(insts),
      ren,
      al_cons([&]() -> AlVal {
        if (al_is_null(nl)) {
          return ins;
        } else if (al_truthy([&]() -> AlVal {
          const auto xar_case_k = op;
          if (al_is_int(xar_case_k)) {
            switch (al_int(xar_case_k)) {
              case int64_t{7}:
              case int64_t{8}:
              case int64_t{9}:
              case int64_t{17}:
              case int64_t{47}:
              {
                return true;
              }
              default: break;
            }
          }
          return nullptr;
        }())) {
          return al_cons(op, al_cons(nl, al_tail(al_tail(ins))));
        } else {
          return al_cons(op, al_cons(al_nth(int64_t{1}, ins), al_cons(nl, al_tail(al_tail(al_tail(ins))))));
        }
      }(), acc)
    );
  }
}

/// Apply `ren` to each function IR of a chunk, copying only the IRs that reference a renamed label.
[[nodiscard]] AlVal xa_be_x64_jit_par_ren_irs(auto irs, auto ren, auto acc) {
  if (al_is_null(irs)) {
    return al_reverse(acc);
  } else {
    return xa_be_x64_jit_par_ren_irs(
      al_tail(irs),
      ren,
      al_cons(al_if(al_truthy(xa_be_x64_jit_par_ren_hit_p(al_head(irs), ren)), [&]() { return xa_be_x64_jit_par_ren_insts(al_head(irs), ren, nullptr); }, [&]() { return al_head(irs); }), acc)
    );
  }
}

/// Merge chunk results in chunk order into the fork-time module `mod`: intern entries are deduplicated and renamed as
/// above, quotes, data and cold code are prepended chunk by chunk, so the module and every IR match what the
/// sequential loop produces up to label names; returns (irs . cmod) with the id counter past every chunk's span.
[[nodiscard]] AlVal xa_be_x64_jit_par_merge(auto res_vec, auto idx, auto mod, auto syms, auto symord, auto strs, auto strord, auto bigs, auto bigord, auto quos, auto data, auto cold, auto irs_rev) {
  if (idx >= al_len(res_vec)) {
    const auto v = al_tail(al_tail(al_tail(mod)));
    return al_cons(al_reverse(irs_rev), al_cons(nullptr, al_cons(cold, al_cons(al_fx_add(xa_cmod_xcmid(mod), al_fx_mul(al_fx_add(idx, int64_t{1}), xa_be_x64_jit_par_span())), al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(v, int64_t{6}, syms), int64_t{7}, symord), int64_t{8}, strs), int64_t{9}, strord), int64_t{10}, bigs), int64_t{11}, bigord), int64_t{12}, quos), int64_t{13}, data)))));
  } else {
    const auto res = al_at(res_vec, idx);
    if (al_at_c<8>(res) >= al_fx_add(al_at_c<7>(res), xa_be_x64_jit_par_span())) {
      throw std::runtime_error(al_str("x86-64 JIT parallel codegen: chunk label-id span exhausted"));
    } else {
      const auto ms = xa_be_x64_jit_par_merge_ord(
        al_reverse(al_at_c<1>(res)),
        "xsym_",
        mod,
        syms,
        symord,
        AlMap{}
      );
      const auto mt = xa_be_x64_jit_par_merge_ord(
        al_reverse(al_at_c<2>(res)),
        "xstr_",
        mod,
        strs,
        strord,
        al_nth(int64_t{2}, ms)
      );
      const auto mb = xa_be_x64_jit_par_merge_ord(
        al_reverse(al_at_c<3>(res)),
        "xbig_",
        mod,
        bigs,
        bigord,
        al_nth(int64_t{2}, mt)
      );
      const auto ren = al_nth(int64_t{2}, mb);
      const auto dup_p = (al_len(ren) > int64_t{0});
      const auto cirs = al_if(al_truthy(dup_p), [&]() { return xa_be_x64_jit_par_ren_irs(al_at_c<0>(res), ren, nullptr); }, [&]() { return al_at_c<0>(res); });
      const auto cdata = al_if(al_truthy(dup_p), [&]() { return xa_be_x64_jit_par_ren_insts(al_at_c<5>(res), ren, nullptr); }, [&]() { return al_at_c<5>(res); });
      return xa_be_x64_jit_par_merge(
        res_vec,
        al_fx_add(idx, int64_t{1}),
        mod,
        al_nth(int64_t{0}, ms),
        al_nth(int64_t{1}, ms),
        al_nth(int64_t{0}, mt),
        al_nth(int64_t{1}, mt),
        al_nth(int64_t{0}, mb),
        al_nth(int64_t{1}, mb),
        xa_append_fast(al_at_c<4>(res), quos),
        xa_append_fast(cdata, data),
        xa_append_fast(al_at_c<6>(res), cold),
        xa_rev_prepend(cirs, irs_rev)
      );
    }
  }
}

/// Compile `n` (>= the parallel threshold) non-sandbox functions as up to `k` weight-balanced contiguous chunks over
/// `pmap-vec` (the pool claims chunks dynamically; the runtime runs them inline inside an `xa-jit-call`, a sandbox or a
/// non-main thread), then merge them deterministically. Quoted data labels are registered on the parent module first,
/// so chunks never build a second quote object for a label another chunk also references.
[[nodiscard]] AlVal xa_be_x64_jit_par_compile_irs(auto funcs, auto n, auto fn_lbl_map, auto data_map, auto cmod0, auto fast_ra_p, auto check_p, auto o2_peep_p) {
  const auto cmod = xa_cmod_prereg_quote_dm(data_map, cmod0);
  const auto ws = xa_be_x64_jit_fn_weights(funcs, nullptr);
  const auto k = xa_be_x64_jit_par_nchunks(n);
  const auto chunks = xa_be_x64_jit_par_split(
    funcs,
    ws,
    k,
    xa_be_x64_jit_sum(ws, int64_t{0}),
    int64_t{0},
    int64_t{1},
    nullptr,
    nullptr
  );
  const auto tasks = xa_be_x64_jit_par_tasks(
    chunks,
    int64_t{0},
    xa_cmod_xcmid(cmod),
    cmod,
    fn_lbl_map,
    data_map,
    fast_ra_p,
    check_p,
    o2_peep_p,
    xa_be_x64_compute_nogc_fns(funcs),
    xa_be_x64_mk_nhr_ctx(funcs, xa_air_ra_target_x64()),
    nullptr
  );
  const auto res_vec = al_pmap(xa_be_x64_jit_par_chunk, tasks);
  return xa_be_x64_jit_par_merge(
    res_vec,
    int64_t{0},
    cmod,
    xa_cmod_xcmsyms(cmod),
    xa_cmod_xcmsymord(cmod),
    xa_cmod_xcmstrs(cmod),
    xa_cmod_xcmstrord(cmod),
    xa_cmod_xcmbigs(cmod),
    xa_cmod_xcmbigord(cmod),
    xa_cmod_xcmquos(cmod),
    xa_cmod_xcmdata(cmod),
    xa_cmod_xcmcold(cmod),
    nullptr
  );
}

/// Chunk count for `n` functions: about three functions per chunk, between 8 and 24, so the 8-thread pool can balance.
[[nodiscard]] AlVal xa_be_x64_jit_par_nchunks(auto n) {
  const auto k = al_fx_div(n, int64_t{3});
  if (k < int64_t{8}) {
    return int64_t{8};
  } else if (k > int64_t{24}) {
    return int64_t{24};
  } else {
    return k;
  }
}

/// Compile AIR-L functions to peepholed x86-64 IR lists, returning (irs . cmod). From 24 functions, non-sandbox units
/// fan out over parallel chunk workers whose deterministic merge yields the sequential loop's IRs and module tables up
/// to label names (so the linked package bytes are identical); sandbox units and smaller lists stay sequential.
[[nodiscard]] AlVal xa_be_x64_jit_compile_irs(auto funcs, auto fn_lbl_map, auto data_map, auto cmod, auto fast_ra_p, auto check_p, auto o2_peep_p, auto target, auto acc) {
  const auto n = al_if((al_is_null(acc) && al_is_null(xa_cmod_sandbox_p(cmod))), [&]() { return xa_list_len(funcs); }, [&]() { return int64_t{0}; });
  if (n >= int64_t{24}) {
    return xa_be_x64_jit_par_compile_irs(
      funcs,
      n,
      fn_lbl_map,
      data_map,
      cmod,
      fast_ra_p,
      check_p,
      o2_peep_p
    );
  } else {
    return xa_be_x64_jit_compile_irs_seq(
      funcs,
      fn_lbl_map,
      data_map,
      cmod,
      fast_ra_p,
      check_p,
      o2_peep_p,
      target,
      xa_be_x64_compute_nogc_fns(funcs),
      xa_be_x64_mk_nhr_ctx(funcs, target),
      acc
    );
  }
}

/// Lower a prepared cmod through AIR (full H/L optimization, or verify-only with fast RA and post-RA checks for
/// sandboxes) to x86-64 and link a W^X JIT package; the top-level function and its lifted lambdas are split past
/// `xa_init_program` exactly like the AOT layout so top-level quotes and backtraces behave identically.
[[nodiscard]] AlVal xa_be_x64_compile_jit_from_cmod(auto cmod0, auto symalist, auto jitvbase) {
  const auto top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), int64_t{0});
  const auto fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
  const auto lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, al_list("jit", true, nullptr));
  const auto hmod = [&]() -> AlVal {
    if (al_truthy(xa_air_err_p(lr))) {
      throw std::runtime_error(al_str(al_tail(lr)));
    } else {
      return al_tail(lr);
    }
  }();
  const auto data_map = xa_air_build_data_map_loop(xa_air_mod_data(hmod), AlMap{});
  const auto sb = (!al_is_null(xa_cmod_sandbox_p(cmod0)));
  const auto lmod = al_if(al_truthy(sb), [&]() { return xa_air_opt_verify_hmod(true, hmod); }, [&]() { return xa_air_opt_compile_hmod(nullptr, hmod); });
  const auto lfuncs = xa_air_mod_funcs(lmod);
  const auto fn_lbl_map = xa_air_reg_lifted_lams_loop(lfuncs, fn_lbl_map0, int64_t{0});
  const auto cmod0b = xa_air_emit_lam_clos(lfuncs, fn_lbl_map, top_fn, cmod0);
  const auto target = xa_air_ra_target_x64();
  const auto f_sp = xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0b), nullptr, nullptr);
  const auto upr = xa_be_x64_jit_compile_irs(
    al_head(f_sp),
    fn_lbl_map,
    data_map,
    cmod0b,
    sb,
    sb,
    (!al_truthy(sb)),
    target,
    nullptr
  );
  const auto tpr = xa_be_x64_jit_compile_irs(
    al_tail(f_sp),
    fn_lbl_map,
    data_map,
    al_tail(upr),
    sb,
    sb,
    nullptr,
    target,
    nullptr
  );
  const auto ipr = xa_be_x64_jit_init_program_ir(al_tail(tpr), top_fn, fn_lbl_map);
  return xa_be_x64_emit_jit(
    al_head(upr),
    al_tail(ipr),
    al_head(tpr),
    xa_build_user_data(al_head(ipr)),
    symalist,
    jitvbase
  );
}

/// Run the x86-64 JIT front end over raw Alien forms on the whole program (user macros, std prelude, scan, &rest
/// lowering, export uniqueness, function caps, uniqueness, shake, fixparams and type inference), so every checked
/// error is raised before any codegen; returns `(cmod . uforms)` with the user-macro-expanded forms.
// effects: (!jit !io !try)
[[nodiscard]] AlVal xa_be_x64_jit_frontend(auto forms) {
  const auto upm = xa_expand_user_macros_pm(forms, nullptr, nullptr);
  const auto uforms = al_head(upm);
  const auto mforms = xa_mod_localize_gen_privs(
    xa_prep_forms_with(
      uforms,
      al_or(
        xa_forms_use_std_p(al_list(uforms)),
        [&]() -> AlVal {
          return xa_air_rest_apply_plp_p(uforms);
        }
      )
    ),
    al_tail(upm)
  );
  const auto no_tc = xa_cli_no_typecheck_p();
  const auto strict_tc = xa_cli_strict_types_p();
  const auto mod0a = xa_cmod_new();
  const auto mod0 = [&]() -> AlVal {
    if (al_truthy(no_tc) || al_truthy(strict_tc)) {
      return xa_cmod_set_o2(
        mod0a,
        al_list(nullptr, nullptr, nullptr, xa_cflags_with_tc(nullptr, no_tc, strict_tc))
      );
    } else {
      return mod0a;
    }
  }();
  const auto mod1r = xa_scan_top_loop_pre(mforms, mod0);
  [[maybe_unused]] const auto _ffi = xa_ffi_validate_mod(mod1r);
  const auto mod1 = xa_rstl_lower_cmod(mod1r);
  const auto mod1s = xa_shake_mod(
    xa_check_unique_mod(xa_check_fn_caps_mod(xa_check_jit_export_uniq(mod1), nullptr)),
    nullptr
  );
  const auto mod1f = xa_infer_fixparams(mod1s);
  const auto mod1ty = xa_infer_types_mod(mod1f);
  return al_cons(mod1ty, uforms);
}

/// Compile raw Alien forms (user macros, std prelude, scan, shake, fixparam and type inference) into an x86-64
/// AIR W^X JIT package linked against the host runtime symbols in `symalist`.
// effects: (!jit !io !try)
[[nodiscard]] AlVal xa_be_x64_compile_jit(auto forms, auto symalist, auto jitvbase) {
  return xa_be_x64_compile_jit_from_cmod(
    al_head(xa_be_x64_jit_frontend(forms)),
    symalist,
    jitvbase
  );
}

/// Hardened sandbox front end (AST shape/cost budget, purity, no defmacro, no std redefinition, static caps) that
/// compiles untrusted forms into a fuel-ticked x86-64 AIR W^X JIT package. Macros expand once, under the node
/// budget, and the scan takes that output as is: a second expansion would rerun trait Pass A over its own
/// `__xat_` helpers and reject them. The defmacro expander's scratch unit compiles only the functions its walker and
/// user macros reach (`xa-umac-scratch-shake`), and when its helpers shadow builtins its generated code calls them by
/// their `__xa_b_` aliases (`xa-umac-shield-forms`).
// effects: !io
[[nodiscard]] AlVal xa_be_x64_compile_jit_sandbox(auto forms0, auto symalist, auto jitvbase, auto caps) {
  const auto forms = xa_norm_vec_lits(forms0);
  const auto mscratch = xa_macro_scratch_caps_p(caps);
  [[maybe_unused]] const auto _dchk = al_if(al_truthy(mscratch), [&]() { return true; }, [&]() { return xa_sbx_check_depth(forms); });
  [[maybe_unused]] const auto _chk = xa_check_no_internal_ops(forms);
  [[maybe_unused]] const auto _pchk = xa_check_pure_syntax(forms);
  [[maybe_unused]] const auto _sbok = al_if(al_truthy(mscratch), [&]() { return true; }, [&]() { return xa_sb_validate_ast(forms); });
  [[maybe_unused]] const auto _nchk = xa_mod_chk_nested_modimp(forms);
  const auto mforms = al_if(al_truthy(xa_mod_has_forms_p(forms)), [&]() { return xa_expand_modules(forms); }, [&]() { return forms; });
  [[maybe_unused]] const auto _nomac = [&]() -> AlVal {
    if (al_truthy(xa_umac_has_defmacro_p(mforms))) {
      throw std::runtime_error(al_str("defmacro is not supported inside xa-jit-sandbox; pre-expand macros first"));
    } else {
      return true;
    }
  }();
  const auto expanded = xa_expand_macros_lim(mforms, (al_truthy(mscratch) ? int64_t{0} : int64_t{20000}));
  [[maybe_unused]] const auto _dchk2 = al_if(al_truthy(mscratch), [&]() { return true; }, [&]() { return xa_sbx_check_depth(expanded); });
  [[maybe_unused]] const auto _nstd = xa_sb_check_no_std_redef(expanded);
  const auto snames = xa_prep_shadow_names(expanded, nullptr);
  const auto uforms = al_if((al_truthy(mscratch) && (!al_is_null(snames))), [&]() { return xa_umac_shield_forms(expanded, snames); }, [&]() { return expanded; });
  const auto stdforms = xa_prep_std_forms_sn(snames);
  const auto pforms = xa_append_fast(stdforms, uforms);
  const auto cspec = xa_sandbox_caps_spec(caps);
  const auto cf = xa_cflags_with_tc(
    al_list(nullptr, cspec, true),
    xa_cli_no_typecheck_direct_p(),
    xa_cli_strict_types_direct_p()
  );
  const auto mod0a = xa_cmod_new();
  const auto mod0 = xa_be_x64_cmod_set_pure_o2(mod0a, al_list(nullptr, nullptr, nullptr, cf));
  const auto mod1 = xa_rstl_lower_cmod(xa_scan_top_loop_pre(pforms, mod0));
  const auto mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(xa_check_jit_export_uniq(mod1), true));
  const auto mod1s = al_if(al_truthy(mscratch), [&]() { return xa_umac_scratch_shake(mod1u, uforms, stdforms); }, [&]() { return xa_shake_mod(mod1u, nullptr); });
  const auto mod1c = xa_check_caps_mod(xa_check_fn_caps_mod(mod1s, true));
  const auto mod1f = xa_infer_fixparams(mod1c);
  const auto mod1ty = xa_infer_types_mod(mod1f);
  return xa_be_x64_compile_jit_from_cmod(mod1ty, symalist, jitvbase);
}


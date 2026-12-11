// [Alien pure view (cpp) | 232 fns, 0 structs | 0 effectful]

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
template <typename C, typename I> inline auto al_nth(const C& c, const I& i) { return al_at(c, i); }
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
template <typename M> inline auto al_map_keys(const M& m) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; }) {
    std::vector<typename DM::key_type> out; out.reserve(m.size());
    for (const auto& kv : m) out.push_back(kv.first);
    return out;
  } else { (void)m; return std::vector<AlVal>{}; }
}
[[noreturn]] inline AlVal al_error(const AlVal& msg) { throw std::runtime_error(al_str(msg)); }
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
template <typename C> inline std::string al_bytes_concat(const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; for (const auto& s : xs) out += al_str(s); return out;
  } else { (void)xs; return {}; }
}
inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }

[[nodiscard]] AlVal xa_be_wasm_bytes_to_str(auto xs, auto acc);
[[nodiscard]] AlVal xa_be_wasm_chk_limit(auto nb, auto lim, auto acc);
[[nodiscard]] AlVal xa_be_wasm_oob_br(auto acc);
[[nodiscard]] AlVal xa_be_wasm_chk_span(auto nb, auto acc);
[[nodiscard]] AlVal xa_be_wasm_load_ty_o(auto ty, auto mo, auto acc);
[[nodiscard]] AlVal xa_be_wasm_store_ty_o(auto ty, auto mo, auto acc);
[[nodiscard]] AlVal xa_be_wasm_fn_info(auto name, auto mc);
[[nodiscard]] AlVal xa_be_wasm_any_local_val_loop(auto names, auto srm);
[[nodiscard]] AlVal xa_be_wasm_ssync_drop(auto xs, auto sk, auto acc);
[[nodiscard]] AlVal xa_be_wasm_recv_extra(auto dsts, auto k, auto fixed_n, auto fx, auto acc);
[[nodiscard]] AlVal xa_be_wasm_info_rvts(auto info);
[[nodiscard]] AlVal xa_be_wasm_tys_to_vts(auto tys, auto acc);
[[nodiscard]] AlVal xa_be_wasm_clo_argv(auto tail_p, auto fx, auto acc);
[[nodiscard]] AlVal xa_be_wasm_clo_fill(auto envs, auto i, auto fx, auto mc, auto acc);
[[nodiscard]] AlVal xa_be_wasm_ovf(auto ins, auto kind, auto fx, auto mc, auto acc);
[[nodiscard]] AlVal xa_be_wasm_sdiv_m1_fix(auto kind, auto acc);
[[nodiscard]] AlVal xa_be_wasm_take_pad(auto xs, auto n, auto acc);
[[nodiscard]] AlVal xa_be_wasm_slot_ids(auto names, auto fx, auto acc);
[[nodiscard]] AlVal xa_be_wasm_scrub_loop(auto k, auto n, auto keep, auto fx, auto acc);
[[nodiscard]] AlVal xa_be_wasm_scrub_keep_stage(auto live, auto n, auto fx);
[[nodiscard]] AlVal xa_be_wasm_keep_range(auto base, auto n, auto m);
[[nodiscard]] AlVal xa_be_wasm_unstage(auto dsts, auto j, auto fx, auto acc);
[[nodiscard]] AlVal xa_be_wasm_emit_call_ext(auto ins, auto bi, auto ii, auto fx, auto mc, auto acc);
[[nodiscard]] AlVal xa_be_wasm_ext_args(auto ops, auto vts, auto fx, auto mc, auto acc);
[[nodiscard]] AlVal xa_be_wasm_host_enter(auto fx, auto mc, auto acc);
[[nodiscard]] AlVal xa_be_wasm_back_edge(auto bi, auto j, auto d, auto fx, auto acc);
[[nodiscard]] AlVal xa_be_wasm_edge_push(auto eargs, auto params, auto fx, auto mc, auto acc);
[[nodiscard]] AlVal xa_be_wasm_edge_pop(auto rparams, auto fx, auto acc);
[[nodiscard]] AlVal xa_be_wasm_ret_extra(auto vals, auto k, auto fx, auto mc, auto acc);
[[nodiscard]] AlVal xa_be_wasm_guard_ret(auto tg, auto pvt, auto fx, auto mc, auto acc);
[[nodiscard]] AlVal xa_be_wasm_emit_switch(auto args, auto bi, auto d, auto fx, auto mc, auto acc);
[[nodiscard]] AlVal xa_be_wasm_switch_arms(auto scrut, auto valp, auto arms, auto dflt, auto bi, auto d, auto fx, auto mc, auto acc);
[[nodiscard]] AlVal xa_be_wasm_unsup_blks(auto blks, auto i, auto n, auto mc);
[[nodiscard]] AlVal xa_be_wasm_unsup_insts(auto insts, auto i, auto n, auto mc);
[[nodiscard]] AlVal xa_be_wasm_unsup_term(auto tm, auto mc);
[[nodiscard]] AlVal xa_be_wasm_data_lbl_known_p(auto s, auto mc);
[[nodiscard]] AlVal xa_be_wasm_assign_params(auto ps, auto loc, auto lvt, auto next, auto lts);
[[nodiscard]] AlVal xa_be_wasm_assign_dsts(auto insts, auto i, auto n, auto loc, auto lvt, auto next, auto lts);
[[nodiscard]] AlVal xa_be_wasm_assign_dlist(auto ds, auto loc, auto lvt, auto next, auto lts);
[[nodiscard]] AlVal xa_be_wasm_scan_insts(auto insts, auto i, auto n, auto mc, auto s, auto r, auto am, auto fpp, auto cp);
[[nodiscard]] AlVal xa_be_wasm_emit_insts(auto insts, auto i, auto n, auto bi, auto fx, auto mc, auto acc);
[[nodiscard]] AlVal xa_be_wasm_nosimd_fn(auto fn);
[[nodiscard]] AlVal xa_be_wasm_vinfo(auto vty);
[[nodiscard]] AlVal xa_be_wasm_vop_ty(auto op, auto fx);
[[nodiscard]] AlVal xa_be_wasm_emit_vbin(auto ins, auto op, auto fx, auto mc, auto acc);
[[nodiscard]] AlVal xa_be_wasm_emit_vsqrt(auto ins, auto fx, auto mc, auto acc);
[[nodiscard]] AlVal xa_be_wasm_emit_vbcast(auto ins, auto fx, auto mc, auto acc);
[[nodiscard]] AlVal xa_be_wasm_emit_vextract(auto ins, auto fx, auto mc, auto acc);
[[nodiscard]] AlVal xa_be_wasm_emit_vmovemask(auto ins, auto fx, auto mc, auto acc);
[[nodiscard]] AlVal xa_be_wasm_emit_vwiden(auto ins, auto fx, auto mc, auto acc);
[[nodiscard]] AlVal xa_be_wasm_emit_vreduce(auto ins, auto fx, auto mc, auto acc);
[[nodiscard]] AlVal xa_be_wasm_simd_op_p(auto op);
[[nodiscard]] AlVal xa_be_wasm_vop_p(auto op);
[[nodiscard]] AlVal xa_be_wasm_v128_ty_p(auto ty);
[[nodiscard]] AlVal xa_be_wasm_v_wide_ty_p(auto ty);
[[nodiscard]] AlVal xa_be_wasm_v_wide_p(auto op, auto args, auto dsts);

/// Local index of an SSA value in the current function (error when unknown).
[[nodiscard]] AlVal xa_be_wasm_loc(auto name, auto fx) {
  const auto i = al_get(al_get(fx, "loc"), name);
  if (al_is_null(i)) {
    throw std::runtime_error(al_str(al_cat("xa-be-wasm: unknown SSA value ", al_str(name), " in ", al_str(al_get(fx, "name")))));
  } else {
    return i;
  }
}

/// Tagged word of SSA value name when it is a rematerialized constant (xa-be-wasm-kconst-map), else nil.
[[nodiscard]] AlVal xa_be_wasm_kconst_of(auto name, auto fx) {
  const auto km = al_get(fx, "kconst");
  if (al_is_null(km)) {
    return nullptr;
  } else {
    return al_get(km, name);
  }
}

/// Wasm valtype of an SSA value's local.
[[nodiscard]] AlVal xa_be_wasm_lvt(auto name, auto fx) {
  const auto v = al_get(al_get(fx, "lvt"), name);
  if (al_is_null(v)) {
    return int64_t{126};
  } else {
    return v;
  }
}

/// Convert the value on the wasm stack from valtype `from` to valtype `to` (bit-preserving moves).
[[nodiscard]] AlVal xa_be_wasm_conv(auto from, auto to, auto acc) {
  if (from == to) {
    return acc;
  } else if ((from == int64_t{127}) && (to == int64_t{126})) {
    return al_cons(int64_t{173}, acc);
  } else if ((from == int64_t{126}) && (to == int64_t{127})) {
    return al_cons(int64_t{167}, acc);
  } else if ((from == int64_t{126}) && (to == int64_t{124})) {
    return al_cons(int64_t{191}, acc);
  } else if ((from == int64_t{124}) && (to == int64_t{126})) {
    return al_cons(int64_t{189}, acc);
  } else if ((from == int64_t{126}) && (to == int64_t{125})) {
    return al_cons(int64_t{190}, al_cons(int64_t{167}, acc));
  } else if ((from == int64_t{125}) && (to == int64_t{126})) {
    return al_cons(int64_t{172}, al_cons(int64_t{188}, acc));
  } else if ((from == int64_t{127}) && (to == int64_t{125})) {
    return al_cons(int64_t{190}, acc);
  } else if ((from == int64_t{125}) && (to == int64_t{127})) {
    return al_cons(int64_t{188}, acc);
  } else if ((from == int64_t{124}) && (to == int64_t{125})) {
    return al_cons(int64_t{182}, acc);
  } else if ((from == int64_t{125}) && (to == int64_t{124})) {
    return al_cons(int64_t{187}, acc);
  } else if ((from == int64_t{127}) && (to == int64_t{124})) {
    return al_cons(int64_t{191}, al_cons(int64_t{173}, acc));
  } else if ((from == int64_t{124}) && (to == int64_t{127})) {
    return al_cons(int64_t{167}, al_cons(int64_t{189}, acc));
  } else {
    throw std::runtime_error(al_str(al_cat("xa-be-wasm: unsupported value conversion ", al_str(from), " -> ", al_str(to))));
  }
}

/// Load an 8-byte cell at a data label (`i32.const addr; i64.load`).
[[nodiscard]] AlVal xa_be_wasm_load_cell(auto lbl, auto acc) {
  return xa_obj_wasm_mem(
    int64_t{41},
    int64_t{3},
    int64_t{0},
    xa_be_wasm_addr32(lbl, int64_t{0}, acc)
  );
}

/// Decode an imm-f payload string into its IEEE-754 64-bit pattern.
[[nodiscard]] AlVal xa_be_wasm_fbits(auto a1) {
  const auto sp = xa_be_a64_float_special_bits(a1);
  if (!al_is_null(sp)) {
    return sp;
  } else if (al_truthy(xa_air_hex_imm_p(a1))) {
    return xa_be_a64_parse_hex_i64(a1);
  } else {
    return xa_be_a64_f64_to_bits(al_f64(a1));
  }
}

/// Allocate a fresh data label with prefix through the cmod id counter, returning (lbl . mc).
[[nodiscard]] AlVal xa_be_wasm_new_lbl(auto pfx, auto mc) {
  const auto lp = xa_cmod_next_id(al_get(mc, "cmod"));
  const auto cm = al_tail(lp);
  return al_cons(xa_obj_sym(pfx, al_head(lp), cm), al_put(mc, "cmod", cm));
}

/// Append one data IR record to the cmod data section held in mc.
[[nodiscard]] AlVal xa_be_wasm_emit_data(auto rec, auto mc) {
  return al_put(mc, "cmod", xa_cmod_emit_data(rec, al_get(mc, "cmod")));
}

/// Push a boxed f64 constant (static 16-byte box object, tag 5) as an i64 val, deduplicated by raw bits.
[[nodiscard]] AlVal xa_be_wasm_static_f64_box(auto bits, auto mc, auto acc) {
  const auto fmap = al_get(mc, "f64-lbls");
  const auto hit = al_if(al_is_null(fmap), [&]() { return nullptr; }, [&]() { return al_get(fmap, bits); });
  if (!al_is_null(hit)) {
    return al_cons(xa_be_wasm_addr64(hit, int64_t{5}, acc), mc);
  } else {
    const auto lp = xa_be_wasm_new_lbl("xbw_df64_", mc);
    const auto lbl = al_head(lp);
    const auto mc1 = [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = al_tail(lp);
      [[maybe_unused]] const auto _x_th_2 = xa_be_wasm_emit_data(al_list(int64_t{50}), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_be_wasm_emit_data(al_list(int64_t{0}, lbl), _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = xa_be_wasm_emit_data(al_list(int64_t{46}, int64_t{4312}), _x_th_3);
      return xa_be_wasm_emit_data(al_list(int64_t{46}, bits), _x_th_4);
    }();
    const auto mc2 = al_if(al_is_null(fmap), [&]() { return mc1; }, [&]() { return al_put(mc1, "f64-lbls", al_put(fmap, bits, lbl)); });
    return al_cons(xa_be_wasm_addr64(lbl, int64_t{5}, acc), mc2);
  }
}

/// Push a static string object pointer (tag 2), using the empty-string singleton for "".
[[nodiscard]] AlVal xa_be_wasm_str_const(auto s, auto mc, auto acc) {
  if (al_len(s) == int64_t{0}) {
    return al_cons(xa_be_wasm_load_cell("rt_val_empty_str", acc), mc);
  } else {
    const auto pr = xa_cmod_intern_str(s, al_get(mc, "cmod"));
    const auto cm = al_tail(pr);
    const auto lbl = xa_obj_sym("xstr_", al_head(pr), cm);
    return al_cons(xa_be_wasm_addr64(lbl, int64_t{2}, acc), al_put(mc, "cmod", cm));
  }
}

/// Push an interned symbol value (loaded from its startup-initialized xsym_ slot, or rt_val_t for t).
[[nodiscard]] AlVal xa_be_wasm_sym_const(auto s, auto mc, auto acc) {
  const auto low = al_string_downcase(s);
  if (al_equal(low, "t")) {
    return al_cons(xa_be_wasm_load_cell("rt_val_t", acc), mc);
  } else {
    const auto pr = xa_cmod_intern_sym(low, al_get(mc, "cmod"));
    const auto cm = al_tail(pr);
    const auto lbl = xa_obj_sym("xsym_", al_head(pr), cm);
    return al_cons(xa_be_wasm_load_cell(lbl, acc), al_put(mc, "cmod", cm));
  }
}

/// Push an integer as a tagged val: inline fixnum or a startup-parsed BigInt slot.
[[nodiscard]] AlVal xa_be_wasm_int_val(auto n, auto mc, auto acc) {
  if (al_truthy(xa_be_a64_fixnum_fits(n))) {
    return al_cons(xa_obj_wasm_i64_const((n * int64_t{8}), acc), mc);
  } else {
    const auto pr = xa_cmod_intern_big(al_str(n), al_get(mc, "cmod"));
    const auto cm = al_tail(pr);
    const auto lbl = xa_obj_sym("xbig_", al_head(pr), cm);
    return al_cons(xa_be_wasm_load_cell(lbl, acc), al_put(mc, "cmod", cm));
  }
}

/// Push a static typed-vector object (u8/i32/i64) built from payload as a tagged val.
[[nodiscard]] AlVal xa_be_wasm_tvec_const(auto kind, auto payload, auto mc, auto acc) {
  const auto lp = xa_be_wasm_new_lbl("xbw_dtv_", mc);
  const auto lbl = al_head(lp);
  const auto xs = al_if(al_is_null(payload), [&]() { return nullptr; }, [&]() { return xa_be_a64_vec_to_list(payload); });
  const auto n = xa_list_len(xs);
  const auto knum = [&]() -> AlVal {
    if (al_equal(kind, "u8-vec")) {
      return int64_t{248};
    } else if (al_equal(kind, "i32-vec")) {
      return int64_t{184};
    } else {
      return int64_t{136};
    }
  }();
  const auto eb = [&]() -> AlVal {
    if (al_equal(kind, "u8-vec")) {
      return int64_t{1};
    } else if (al_equal(kind, "i32-vec")) {
      return int64_t{4};
    } else {
      return int64_t{8};
    }
  }();
  const auto aligned = xa_be_a64_align_up((int64_t{16} + (n * eb)), int64_t{8});
  const auto hdr = (knum + (aligned * int64_t{256}));
  const auto mc1 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_tail(lp);
    [[maybe_unused]] const auto _x_th_2 = xa_be_wasm_emit_data(al_list(int64_t{50}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_be_wasm_emit_data(al_list(int64_t{0}, lbl), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_be_wasm_emit_data(al_list(int64_t{46}, hdr), _x_th_3);
    return xa_be_wasm_emit_data(al_list(int64_t{46}, n), _x_th_4);
  }();
  const auto cm = al_get(mc1, "cmod");
  const auto cm2 = [&]() -> AlVal {
    if (al_equal(kind, "u8-vec")) {
      return xa_be_a64_emit_byte_list_data(xs, cm);
    } else if (al_equal(kind, "i32-vec")) {
      return xa_be_a64_emit_i32_list_data(xs, cm);
    } else {
      return xa_be_a64_emit_i64_list_data(xs, cm);
    }
  }();
  return al_cons(xa_be_wasm_addr64(lbl, int64_t{5}, acc), al_put(mc1, "cmod", cm2));
}

/// Push the value of a (data LABEL) operand according to its data-map kind (port of the AArch64 kit's rules).
[[nodiscard]] AlVal xa_be_wasm_data_const(auto lbl, auto boxed, auto fx, auto mc, auto acc) {
  const auto dm = al_get(fx, "dm");
  const auto entry = al_if(al_is_null(dm), [&]() { return nullptr; }, [&]() { return al_get(dm, lbl); });
  if (al_is_null(entry)) {
    throw std::runtime_error(al_str(al_cat("unsupported on wasm32: unresolved AIR data label ", al_str(lbl))));
  } else {
    const auto kind = al_nth(int64_t{0}, entry);
    const auto payload = al_nth(int64_t{1}, entry);
    if (al_equal(kind, "string")) {
      return xa_be_wasm_str_const(payload, mc, acc);
    } else if (al_equal(kind, "bytes")) {
      if (al_is_str(payload)) {
        return xa_be_wasm_str_const(payload, mc, acc);
      } else {
        return xa_be_wasm_str_const(
          xa_be_wasm_bytes_to_str(xa_be_a64_vec_to_list(payload), nullptr),
          mc,
          acc
        );
      }
    } else if (al_equal(kind, "raw")) {
      if (al_is_int(payload)) {
        return al_cons(xa_obj_wasm_i64_const(payload, acc), mc);
      } else if (al_is_str(payload) || al_is_pair(payload) || al_is_vec(payload)) {
        const auto rmap = al_get(mc, "raw-lbls");
        const auto rkey = al_if(al_is_null(rmap), [&]() { return nullptr; }, [&]() { return al_cat((al_truthy(al_get(fx, "rt-p")) ? "r:" : "u:"), al_str(lbl)); });
        const auto hit = al_if(al_is_null(rkey), [&]() { return nullptr; }, [&]() { return al_get(rmap, rkey); });
        if (!al_is_null(hit)) {
          if (al_equal(al_head(hit), payload)) {
            return al_cons(xa_be_wasm_addr64(al_tail(hit), int64_t{0}, acc), mc);
          } else {
            throw std::runtime_error(al_str(al_cat("xa-be-wasm: conflicting raw data payload for label ", rkey)));
          }
        } else {
          const auto lp = xa_be_wasm_new_lbl("xbw_dr_", mc);
          const auto l2 = al_head(lp);
          const auto mc1 = al_tail(lp);
          const auto mc2 = [&]() -> AlVal {
            if (al_is_str(payload)) {
              return al_put(mc1, "cmod", xa_be_a64_emit_raw_str_data(l2, payload, al_get(mc1, "cmod")));
            } else {
              const auto m1 = [&]() -> AlVal {
                [[maybe_unused]] const auto _x_th_1 = mc1;
                [[maybe_unused]] const auto _x_th_2 = xa_be_wasm_emit_data(al_list(int64_t{50}), _x_th_1);
                return xa_be_wasm_emit_data(al_list(int64_t{0}, l2), _x_th_2);
              }();
              const auto cm = xa_be_a64_emit_byte_list_data(xa_be_a64_vec_to_list(payload), al_get(m1, "cmod"));
              return al_put(m1, "cmod", cm);
            }
          }();
          const auto mc3 = al_if(al_is_null(rkey), [&]() { return mc2; }, [&]() { return al_put(mc2, "raw-lbls", al_put(rmap, rkey, al_cons(payload, l2))); });
          return al_cons(xa_be_wasm_addr64(l2, int64_t{0}, acc), mc3);
        }
      } else {
        return al_cons(xa_obj_wasm_i64_const(int64_t{0}, acc), mc);
      }
    } else if (al_equal(kind, "symbol")) {
      return xa_be_wasm_sym_const(al_str(payload), mc, acc);
    } else if (al_equal(kind, "bigint")) {
      const auto dec = al_if(al_is_str(payload), [&]() { return payload; }, [&]() { return al_str(payload); });
      const auto pr = xa_cmod_intern_big(dec, al_get(mc, "cmod"));
      const auto cm = al_tail(pr);
      return al_cons(xa_be_wasm_load_cell(xa_obj_sym("xbig_", al_head(pr), cm), acc), al_put(mc, "cmod", cm));
    } else if (al_equal(kind, "f64")) {
      const auto bits = xa_be_wasm_fbits(al_if(al_is_f64(payload), [&]() { return al_str(payload); }, [&]() { return al_str(payload); }));
      if (al_truthy(boxed)) {
        return xa_be_wasm_static_f64_box(bits, mc, acc);
      } else {
        return al_cons(xa_obj_wasm_i64_const(bits, acc), mc);
      }
    } else if (al_equal(kind, "u8-vec") || al_equal(kind, "i32-vec") || al_equal(kind, "i64-vec")) {
      return xa_be_wasm_tvec_const(kind, payload, mc, acc);
    } else if (al_equal(kind, "pair") || al_equal(kind, "vec") || al_equal(kind, "map")) {
      const auto pr = xa_be_a64_data_quote(kind, lbl, payload, al_get(mc, "cmod"));
      const auto cm = al_tail(pr);
      return al_cons(xa_be_wasm_load_cell(xa_obj_sym("xq_", al_head(pr), cm), acc), al_put(mc, "cmod", cm));
    } else {
      return al_cons(xa_obj_wasm_i64_const(int64_t{7}, acc), mc);
    }
  }
}

/// Convert a list of byte integers into a byte string.
[[nodiscard]] AlVal xa_be_wasm_bytes_to_str(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    return xa_be_wasm_bytes_to_str(al_tail(xs), al_cons(al_bytes_byte(al_head(xs)), acc));
  }
}

/// Push operand `op` converted to valtype `want` (126/127/124/125/123); `boxed` selects val immediates
/// (fixnum ints, boxed floats) as for h.const. Returns (acc . mc).
[[nodiscard]] AlVal xa_be_wasm_op(auto op, auto want, auto boxed, auto fx, auto mc, auto acc) {
  const auto tag = xa_air_v_op_tag(op);
  const auto a1 = xa_air_v_op_arg1(op);
  if (al_eq(tag, al_sym("var"))) {
    const auto tr = xa_be_wasm_tree_of(a1, fx);
    if (!al_is_null(tr)) {
      return xa_be_wasm_emit_tree(tr, want, fx, mc, acc);
    } else {
      const auto kw = xa_be_wasm_kconst_of(a1, fx);
      if (!al_is_null(kw)) {
        return al_cons(xa_be_wasm_conv(int64_t{126}, want, xa_obj_wasm_i64_const(kw, acc)), mc);
      } else {
        const auto srm = al_get(fx, "slot-res");
        const auto sk = al_if(al_is_null(srm), [&]() { return nullptr; }, [&]() { return al_get(srm, a1); });
        if (!al_is_null(sk)) {
          return al_cons(xa_be_wasm_conv(
            int64_t{126},
            want,
            xa_obj_wasm_mem(
              int64_t{41},
              int64_t{3},
              al_fx_mul(int64_t{8}, sk),
              xa_obj_wasm_local_get(al_get(fx, "tsb"), acc)
            )
          ), mc);
        } else {
          return al_cons(xa_be_wasm_conv(
            xa_be_wasm_lvt(a1, fx),
            want,
            xa_obj_wasm_local_get(xa_be_wasm_loc(a1, fx), acc)
          ), mc);
        }
      }
    }
  } else if (al_eq(tag, al_sym("imm-i"))) {
    if (al_truthy(boxed)) {
      const auto r = xa_be_wasm_int_val(a1, mc, acc);
      return al_cons(xa_be_wasm_conv(int64_t{126}, want, al_head(r)), al_tail(r));
    } else if (want == int64_t{127}) {
      return al_cons(xa_obj_wasm_i32_const(a1, acc), mc);
    } else if (want == int64_t{124}) {
      return al_cons(xa_obj_wasm_f64_const_bits(xa_be_a64_f64_to_bits(al_f64(a1)), acc), mc);
    } else if (want == int64_t{125}) {
      return al_cons(al_cons(int64_t{182}, xa_obj_wasm_f64_const_bits(xa_be_a64_f64_to_bits(al_f64(a1)), acc)), mc);
    } else {
      return al_cons(xa_obj_wasm_i64_const(a1, acc), mc);
    }
  } else if (al_eq(tag, al_sym("imm-f"))) {
    const auto bits = xa_be_wasm_fbits(a1);
    if (al_truthy(boxed)) {
      const auto r = xa_be_wasm_static_f64_box(bits, mc, acc);
      return al_cons(xa_be_wasm_conv(int64_t{126}, want, al_head(r)), al_tail(r));
    } else if (want == int64_t{124}) {
      return al_cons(xa_obj_wasm_f64_const_bits(bits, acc), mc);
    } else if (want == int64_t{125}) {
      return al_cons(al_cons(int64_t{182}, xa_obj_wasm_f64_const_bits(bits, acc)), mc);
    } else if (want == int64_t{127}) {
      return al_cons(xa_obj_wasm_i32_const(al_mod(bits, int64_t{4294967296LL}), acc), mc);
    } else {
      return al_cons(xa_obj_wasm_i64_const(bits, acc), mc);
    }
  } else if (al_eq(tag, al_sym("imm-nil"))) {
    return al_cons(xa_be_wasm_conv(int64_t{126}, want, xa_obj_wasm_i64_const(int64_t{7}, acc)), mc);
  } else if (al_eq(tag, al_sym("imm-t"))) {
    return al_cons(xa_be_wasm_conv(int64_t{126}, want, xa_be_wasm_load_cell("rt_val_t", acc)), mc);
  } else if (al_eq(tag, al_sym("imm-sym"))) {
    const auto r = xa_be_wasm_sym_const(al_str(a1), mc, acc);
    return al_cons(xa_be_wasm_conv(int64_t{126}, want, al_head(r)), al_tail(r));
  } else if (al_eq(tag, al_sym("imm-str"))) {
    const auto r = xa_be_wasm_str_const(a1, mc, acc);
    return al_cons(xa_be_wasm_conv(int64_t{126}, want, al_head(r)), al_tail(r));
  } else if (al_eq(tag, al_sym("imm-data"))) {
    const auto r = xa_be_wasm_data_const(a1, boxed, fx, mc, acc);
    return al_cons(xa_be_wasm_conv(int64_t{126}, want, al_head(r)), al_tail(r));
  } else {
    throw std::runtime_error(al_str(al_cat("xa-be-wasm: unsupported operand ", al_str(op))));
  }
}

/// Push a list of operands converted to the given valtype list (raw immediates).
[[nodiscard]] AlVal xa_be_wasm_ops(auto ops, auto wants, auto fx, auto mc, auto acc) {
  if (al_is_null(ops)) {
    return al_cons(acc, mc);
  } else if (al_is_null(wants)) {
    throw std::runtime_error(al_str(al_cat("xa-be-wasm: too many call arguments in ", al_str(al_get(fx, "name")))));
  } else {
    const auto r = xa_be_wasm_op(al_head(ops), al_head(wants), nullptr, fx, mc, acc);
    return xa_be_wasm_ops(al_tail(ops), al_tail(wants), fx, al_tail(r), al_head(r));
  }
}

/// Store the i64/f64/... value on the stack (valtype `from`) into SSA destination `name` (or its shadow slot when slot-resident).
[[nodiscard]] AlVal xa_be_wasm_set(auto name, auto from, auto fx, auto acc) {
  const auto srm = al_get(fx, "slot-res");
  const auto sk = al_if(al_is_null(srm), [&]() { return nullptr; }, [&]() { return al_get(srm, name); });
  if (!al_is_null(sk)) {
    const auto ta = al_get(fx, "ta");
    [[maybe_unused]] const auto _x_th_1 = xa_be_wasm_conv(from, int64_t{126}, acc);
    [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_local_set(ta, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_local_get(al_get(fx, "tsb"), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_local_get(ta, _x_th_3);
    return xa_obj_wasm_mem(int64_t{55}, int64_t{3}, al_fx_mul(int64_t{8}, sk), _x_th_4);
  } else {
    return xa_obj_wasm_local_set(
      xa_be_wasm_loc(name, fx),
      xa_be_wasm_conv(from, xa_be_wasm_lvt(name, fx), acc)
    );
  }
}

/// Sign-extend the i64 on the stack to the canonical form of a narrow integer type (no-op for 64-bit types).
[[nodiscard]] AlVal xa_be_wasm_wrap(auto ty, auto acc) {
  if (al_equal(ty, "i8")) {
    return al_cons(int64_t{194}, acc);
  } else if (al_equal(ty, "i16")) {
    return al_cons(int64_t{195}, acc);
  } else if (al_equal(ty, "i32")) {
    return al_cons(int64_t{196}, acc);
  } else {
    return acc;
  }
}

/// Byte mask for zero-extending a narrow source type (nil for 64-bit types).
[[nodiscard]] AlVal xa_be_wasm_zmask(auto ty) {
  if (al_equal(ty, "i8")) {
    return int64_t{255};
  } else if (al_equal(ty, "i16")) {
    return int64_t{65535};
  } else if (al_equal(ty, "i32")) {
    return int64_t{4294967295LL};
  } else {
    return nullptr;
  }
}

/// Byte span of one load or store of AIR memory type ty (i8/b1 1, i16 2, i32/f32 4, vec 16, else 8).
[[nodiscard]] AlVal xa_be_wasm_mem_width(auto ty) {
  if (al_equal(ty, "i8") || al_equal(ty, "b1")) {
    return int64_t{1};
  } else if (al_equal(ty, "i16")) {
    return int64_t{2};
  } else if (al_equal(ty, "i32") || al_equal(ty, "f32")) {
    return int64_t{4};
  } else if (al_equal(ty, "vec")) {
    return int64_t{16};
  } else {
    return int64_t{8};
  }
}

/// Name of the outlined bounds-check helper for access width nb, or nil.
[[nodiscard]] AlVal xa_be_wasm_chk_stub(auto nb) {
  if (nb == int64_t{1}) {
    return "__wasm_chk1";
  } else if (nb == int64_t{2}) {
    return "__wasm_chk2";
  } else if (nb == int64_t{4}) {
    return "__wasm_chk4";
  } else if (nb == int64_t{8}) {
    return "__wasm_chk8";
  } else if (nb == int64_t{16}) {
    return "__wasm_chk16";
  } else {
    return nullptr;
  }
}

/// Turn the i64 address on the stack into a bounds-checked i32 address for an access of nb bytes. Calls the low-index
/// outlined `__wasm_chkN` helper when present, falling back to inline checking for custom widths or unit fixtures.
[[nodiscard]] AlVal xa_be_wasm_chk_addr(auto nb, auto fx, auto mc, auto acc) {
  const auto snm = xa_be_wasm_chk_stub(nb);
  const auto info = al_if(al_is_null(snm), [&]() { return nullptr; }, [&]() { return xa_be_wasm_fn_info(snm, mc); });
  if (!al_is_null(info)) {
    return xa_obj_wasm_call(al_nth(int64_t{0}, info), acc);
  } else {
    const auto ta = al_get(fx, "ta");
    const auto lim = xa_be_wasm_g_lim(nb);
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_local_tee(ta, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_i64_const(int64_t{4096}, _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_op(int64_t{125}, _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = xa_be_wasm_chk_limit(nb, lim, _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = xa_be_wasm_oob_br(_x_th_5);
    [[maybe_unused]] const auto _x_th_7 = xa_obj_wasm_local_get(ta, _x_th_6);
    return xa_obj_wasm_op(int64_t{167}, _x_th_7);
  }
}

/// Biased form of xa-be-wasm-chk-addr: the i64 on the stack is already addr - 4096, and the checked i32 it leaves
/// is that biased value, so the access adds 4096 back through its memarg offset (xa-be-wasm-moff).
[[nodiscard]] AlVal xa_be_wasm_chk_addr_b(auto nb, auto fx, [[maybe_unused]] auto mc, auto acc) {
  const auto ta = al_get(fx, "ta");
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_local_tee(ta, _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = xa_be_wasm_chk_limit(nb, xa_be_wasm_g_lim(nb), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_be_wasm_oob_br(_x_th_3);
  [[maybe_unused]] const auto _x_th_5 = xa_obj_wasm_local_get(ta, _x_th_4);
  return xa_obj_wasm_op(int64_t{167}, _x_th_5);
}

/// Does a load or store with offset operand off use the biased address form? Only a nonzero immediate offset folds
/// the -4096 bias into its own constant for free; the access then carries memarg offset 4096.
[[nodiscard]] AlVal xa_be_wasm_bias_p(auto off) {
  return (al_eq(xa_air_v_op_tag(off), al_sym("imm-i")) && (!(xa_air_v_op_arg1(off) == int64_t{0})));
}

/// Memarg offset of a load or store addressed by xa-be-wasm-addr-b / xa-be-wasm-addrx-b with offset operand off.
[[nodiscard]] AlVal xa_be_wasm_moff(auto off) {
  if (al_truthy(xa_be_wasm_bias_p(off))) {
    return int64_t{4096};
  } else {
    return int64_t{0};
  }
}

/// Compare addr - 4096 (on the stack) against the nb-byte access limit, from global lim when present.
[[nodiscard]] AlVal xa_be_wasm_chk_limit(auto nb, auto lim, auto acc) {
  if (al_is_null(lim)) {
    return xa_be_wasm_chk_span(nb, xa_obj_wasm_global_get(xa_be_wasm_g_memlim(), acc));
  } else {
    return xa_obj_wasm_op(int64_t{86}, xa_obj_wasm_global_get(lim, acc));
  }
}

/// Branch to the function's shared memory-fault trap block (rt_wasm_oob_trap) when the i32 on the stack is nonzero:
/// a `(tbr)` placeholder that xa-obj-wasm-pp-body turns into `br_if` once the body's nesting depth is known.
[[nodiscard]] AlVal xa_be_wasm_oob_br(auto acc) {
  return al_cons(al_list(al_sym("tbr")), acc);
}

/// Finish the bounds compare of xa-be-wasm-chk-addr ($memlim4k is on the stack above addr - 4096): a one-byte access
/// traps on (addr - 4096) >=u $memlim4k, a wider one on (addr - 4096) >u ($memlim4k - nb).
[[nodiscard]] AlVal xa_be_wasm_chk_span(auto nb, auto acc) {
  if (nb <= int64_t{1}) {
    return xa_obj_wasm_op(int64_t{90}, acc);
  } else {
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_i64_const(nb, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_op(int64_t{125}, _x_th_2);
    return xa_obj_wasm_op(int64_t{86}, _x_th_3);
  }
}

/// Raise the memory-fault error unless [ta, ta + n) stays inside linear memory, given that xa-be-wasm-chk-addr has just
/// accepted ta and the i64 local n holds a count already known to be <= $memlim4k (so the sum cannot wrap).
[[nodiscard]] AlVal xa_be_wasm_chk_range(auto n, auto fx, [[maybe_unused]] auto mc, auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_local_get(al_get(fx, "ta"), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_i64_const(int64_t{4096}, _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_op(int64_t{125}, _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = xa_obj_wasm_local_get(n, _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = xa_obj_wasm_op(int64_t{124}, _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = xa_obj_wasm_global_get(xa_be_wasm_g_memlim(), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = xa_obj_wasm_op(int64_t{86}, _x_th_7);
  return xa_be_wasm_oob_br(_x_th_8);
}

/// Push the i32 address base + off (both operands, off typically immediate), checked for an nb-byte access.
[[nodiscard]] AlVal xa_be_wasm_addr(auto base, auto off, auto nb, auto fx, auto mc, auto acc) {
  const auto r0 = xa_be_wasm_op(base, int64_t{126}, nullptr, fx, mc, acc);
  const auto r1 = [&]() -> AlVal {
    if (al_eq(xa_air_v_op_tag(off), al_sym("imm-i")) && (xa_air_v_op_arg1(off) == int64_t{0})) {
      return r0;
    } else {
      const auto r = xa_be_wasm_op(off, int64_t{126}, nullptr, fx, al_tail(r0), al_head(r0));
      return al_cons(al_cons(int64_t{124}, al_head(r)), al_tail(r));
    }
  }();
  return al_cons(xa_be_wasm_chk_addr(nb, fx, al_tail(r1), al_head(r1)), al_tail(r1));
}

/// Fold 1..4096 into a SIMD memarg: a passing biased check proves base did not wrap and fits wasm32.
[[nodiscard]] AlVal xa_be_wasm_vmem_addr(auto base, auto off, auto fx, auto mc, auto acc) {
  const auto k = al_if(al_eq(xa_air_v_op_tag(off), al_sym("imm-i")), [&]() { return xa_air_v_op_arg1(off); }, [&]() { return int64_t{0}; });
  const auto info = xa_be_wasm_fn_info("__wasm_chk16_off", mc);
  if ((!al_is_null(info)) && (int64_t{1} <= k) && (k <= int64_t{4096})) {
    const auto r = xa_be_wasm_op(base, int64_t{126}, nullptr, fx, mc, acc);
    return al_list(
      xa_obj_wasm_call(
        al_nth(int64_t{0}, info),
        xa_obj_wasm_i64_const((int64_t{4096} - k), al_head(r))
      ),
      al_tail(r),
      k
    );
  } else {
    const auto r = xa_be_wasm_addr(base, off, int64_t{16}, fx, mc, acc);
    return al_list(al_head(r), al_tail(r), int64_t{0});
  }
}

/// Load/store addressing: like xa-be-wasm-addr, but a nonzero immediate offset k is pushed as k - 4096 and checked
/// biased (xa-be-wasm-chk-addr-b), saving the separate bias subtraction; pair with memarg offset xa-be-wasm-moff.
[[nodiscard]] AlVal xa_be_wasm_addr_b(auto base, auto off, auto nb, auto fx, auto mc, auto acc) {
  if (al_truthy(xa_be_wasm_bias_p(off))) {
    const auto r0 = xa_be_wasm_op(base, int64_t{126}, nullptr, fx, mc, acc);
    return al_cons(xa_be_wasm_chk_addr_b(
      nb,
      fx,
      al_tail(r0),
      al_cons(int64_t{124}, xa_obj_wasm_i64_const((xa_air_v_op_arg1(off) - int64_t{4096}), al_head(r0)))
    ), al_tail(r0));
  } else {
    return xa_be_wasm_addr(base, off, nb, fx, mc, acc);
  }
}

/// Indexed form of xa-be-wasm-addr-b: base + idx*scale + off (a zero immediate offset adds nothing).
[[nodiscard]] AlVal xa_be_wasm_addrx_b(auto base, auto idx, auto scale, auto off, auto nb, auto fx, auto mc, auto acc) {
  const auto r0 = xa_be_wasm_op(base, int64_t{126}, nullptr, fx, mc, acc);
  const auto r1 = xa_be_wasm_op(idx, int64_t{126}, nullptr, fx, al_tail(r0), al_head(r0));
  const auto r2 = xa_be_wasm_op(scale, int64_t{126}, nullptr, fx, al_tail(r1), al_head(r1));
  const auto a2 = al_cons(int64_t{124}, al_cons(int64_t{126}, al_head(r2)));
  if (al_truthy(xa_be_wasm_bias_p(off))) {
    return al_cons(xa_be_wasm_chk_addr_b(
      nb,
      fx,
      al_tail(r2),
      al_cons(int64_t{124}, xa_obj_wasm_i64_const((xa_air_v_op_arg1(off) - int64_t{4096}), a2))
    ), al_tail(r2));
  } else if (al_eq(xa_air_v_op_tag(off), al_sym("imm-i"))) {
    return al_cons(xa_be_wasm_chk_addr(nb, fx, al_tail(r2), a2), al_tail(r2));
  } else {
    const auto r3 = xa_be_wasm_op(off, int64_t{126}, nullptr, fx, al_tail(r2), a2);
    return al_cons(xa_be_wasm_chk_addr(nb, fx, al_tail(r3), al_cons(int64_t{124}, al_head(r3))), al_tail(r3));
  }
}

/// Push the i32 address base + idx*scale + off, checked for an nb-byte access (skips `* 1` and `+ 0`).
[[nodiscard]] AlVal xa_be_wasm_addrx(auto base, auto idx, auto scale, auto off, auto nb, auto fx, auto mc, auto acc) {
  const auto r0 = xa_be_wasm_op(base, int64_t{126}, nullptr, fx, mc, acc);
  const auto r1 = xa_be_wasm_op(idx, int64_t{126}, nullptr, fx, al_tail(r0), al_head(r0));
  const auto sk = al_if(al_eq(xa_air_v_op_tag(scale), al_sym("imm-i")), [&]() { return xa_air_v_op_arg1(scale); }, [&]() { return int64_t{0}; });
  const auto r2 = [&]() -> AlVal {
    if (sk == int64_t{1}) {
      return r1;
    } else if (sk == int64_t{2}) {
      return al_cons(al_cons(int64_t{134}, xa_obj_wasm_i64_const(int64_t{1}, al_head(r1))), al_tail(r1));
    } else if (sk == int64_t{4}) {
      return al_cons(al_cons(int64_t{134}, xa_obj_wasm_i64_const(int64_t{2}, al_head(r1))), al_tail(r1));
    } else if (sk == int64_t{8}) {
      return al_cons(al_cons(int64_t{134}, xa_obj_wasm_i64_const(int64_t{3}, al_head(r1))), al_tail(r1));
    } else {
      const auto rs = xa_be_wasm_op(scale, int64_t{126}, nullptr, fx, al_tail(r1), al_head(r1));
      return al_cons(al_cons(int64_t{126}, al_head(rs)), al_tail(rs));
    }
  }();
  const auto a2 = al_cons(int64_t{124}, al_head(r2));
  const auto r3 = [&]() -> AlVal {
    if (al_eq(xa_air_v_op_tag(off), al_sym("imm-i")) && (xa_air_v_op_arg1(off) == int64_t{0})) {
      return al_cons(a2, al_tail(r2));
    } else {
      const auto ro = xa_be_wasm_op(off, int64_t{126}, nullptr, fx, al_tail(r2), a2);
      return al_cons(al_cons(int64_t{124}, al_head(ro)), al_tail(ro));
    }
  }();
  return al_cons(xa_be_wasm_chk_addr(nb, fx, al_tail(r3), al_head(r3)), al_tail(r3));
}

/// Emit a typed load from the i32 address on the stack, leaving the value in its natural valtype.
[[nodiscard]] AlVal xa_be_wasm_load_ty(auto ty, auto acc) {
  return xa_be_wasm_load_ty_o(ty, int64_t{0}, acc);
}

/// xa-be-wasm-load-ty with static memarg offset mo.
[[nodiscard]] AlVal xa_be_wasm_load_ty_o(auto ty, auto mo, auto acc) {
  if (al_equal(ty, "f64")) {
    return xa_obj_wasm_mem(int64_t{43}, int64_t{3}, mo, acc);
  } else if (al_equal(ty, "f32")) {
    return xa_obj_wasm_mem(int64_t{42}, int64_t{2}, mo, acc);
  } else if (al_equal(ty, "i32")) {
    return xa_obj_wasm_mem(int64_t{52}, int64_t{2}, mo, acc);
  } else if (al_equal(ty, "i16")) {
    return xa_obj_wasm_mem(int64_t{50}, int64_t{1}, mo, acc);
  } else if (al_equal(ty, "i8")) {
    return xa_obj_wasm_mem(int64_t{48}, int64_t{0}, mo, acc);
  } else if (al_equal(ty, "b1")) {
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_mem(int64_t{45}, int64_t{0}, mo, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_i32_const(int64_t{0}, _x_th_2);
    return xa_obj_wasm_op(int64_t{71}, _x_th_3);
  } else if (al_equal(ty, "vec")) {
    return xa_obj_wasm_uleb(
      mo,
      xa_obj_wasm_uleb(int64_t{4}, xa_obj_wasm_uleb(int64_t{0}, al_cons(int64_t{253}, acc)))
    );
  } else {
    return xa_obj_wasm_mem(int64_t{41}, int64_t{3}, mo, acc);
  }
}

/// Emit a typed store of (i32 address, value) on the stack.
[[nodiscard]] AlVal xa_be_wasm_store_ty(auto ty, auto acc) {
  return xa_be_wasm_store_ty_o(ty, int64_t{0}, acc);
}

/// xa-be-wasm-store-ty with static memarg offset mo.
[[nodiscard]] AlVal xa_be_wasm_store_ty_o(auto ty, auto mo, auto acc) {
  if (al_equal(ty, "f64")) {
    return xa_obj_wasm_mem(int64_t{57}, int64_t{3}, mo, acc);
  } else if (al_equal(ty, "f32")) {
    return xa_obj_wasm_mem(int64_t{56}, int64_t{2}, mo, acc);
  } else if (al_equal(ty, "i32")) {
    return xa_obj_wasm_mem(int64_t{62}, int64_t{2}, mo, acc);
  } else if (al_equal(ty, "i16")) {
    return xa_obj_wasm_mem(int64_t{61}, int64_t{1}, mo, acc);
  } else if (al_equal(ty, "i8")) {
    return xa_obj_wasm_mem(int64_t{60}, int64_t{0}, mo, acc);
  } else if (al_equal(ty, "b1")) {
    return xa_obj_wasm_mem(int64_t{58}, int64_t{0}, mo, acc);
  } else if (al_equal(ty, "vec")) {
    return xa_obj_wasm_uleb(
      mo,
      xa_obj_wasm_uleb(int64_t{4}, xa_obj_wasm_uleb(int64_t{11}, al_cons(int64_t{253}, acc)))
    );
  } else {
    return xa_obj_wasm_mem(int64_t{55}, int64_t{3}, mo, acc);
  }
}

/// Valtype produced by xa-be-wasm-load-ty for an AIR memory type.
[[nodiscard]] AlVal xa_be_wasm_mem_vt(auto ty) {
  if (al_equal(ty, "f64")) {
    return int64_t{124};
  } else if (al_equal(ty, "f32")) {
    return int64_t{125};
  } else if (al_equal(ty, "b1")) {
    return int64_t{127};
  } else if (al_equal(ty, "vec")) {
    return int64_t{123};
  } else {
    return int64_t{126};
  }
}

/// Extract the AIR type name of an (imm-type T) first operand, or nil.
[[nodiscard]] AlVal xa_be_wasm_imm_type(auto args) {
  if (al_is_pair(args) && al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-type"))) {
    return xa_be_wasm_tyname(xa_air_v_op_arg1(al_head(args)));
  } else {
    return nullptr;
  }
}

/// Look up a callable function's record (idx param-air-types ret-air-types var-results-p) by AIR name.
[[nodiscard]] AlVal xa_be_wasm_fn_info(auto name, auto mc) {
  return al_get(al_get(mc, "fns"), name);
}

/// Allocate (or reuse) the table slot of the closure thunk for function `name`, returning (slot . mc).
[[nodiscard]] AlVal xa_be_wasm_thunk_slot(auto name, auto mc) {
  const auto hit = al_get(al_get(mc, "thunks"), name);
  if (!al_is_null(hit)) {
    return al_cons(hit, mc);
  } else if (al_is_null(xa_be_wasm_fn_info(name, mc))) {
    throw std::runtime_error(al_str(al_cat("xa-be-wasm: address of unknown function ", al_str(name))));
  } else {
    const auto k = al_fx_add(al_get(mc, "nthunk"), int64_t{1});
    return al_cons(k, [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = mc;
      [[maybe_unused]] const auto _x_th_2 = xa_be_wasm_mput("nthunk", k, _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_be_wasm_mput("thunks", al_put(al_get(mc, "thunks"), name, k), _x_th_2);
      return xa_be_wasm_mput("thunk-ord", al_cons(name, al_get(mc, "thunk-ord")), _x_th_3);
    }());
  }
}

/// Resolve a code label (xfn_N / runtime routine label) to its AIR function name, or nil for data labels.
[[nodiscard]] AlVal xa_be_wasm_code_lbl_name(auto lbl, auto mc) {
  const auto nm = al_get(al_get(mc, "lbl2name"), lbl);
  if (!al_is_null(nm)) {
    return nm;
  } else if (!(al_is_null(xa_be_wasm_fn_info(lbl, mc)))) {
    return lbl;
  } else {
    return nullptr;
  }
}

/// Spill the given val names to their shadow slots (skipping slot-resident vals, already written on definition).
[[nodiscard]] AlVal xa_be_wasm_spill(auto names, auto fx, auto acc) {
  if (al_is_null(names)) {
    return acc;
  } else {
    const auto nm = al_head(names);
    const auto srm = al_get(fx, "slot-res");
    if ((!al_is_null(srm)) && (!(al_is_null(al_get(srm, nm))))) {
      return xa_be_wasm_spill(al_tail(names), fx, acc);
    } else {
      const auto k = al_get(al_get(fx, "slots"), nm);
      return xa_be_wasm_spill(
        al_tail(names),
        fx,
        [&]() -> AlVal {
          [[maybe_unused]] const auto _x_th_1 = acc;
          [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_local_get(al_get(fx, "tsb"), _x_th_1);
          [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_local_get(xa_be_wasm_loc(nm, fx), _x_th_2);
          return xa_obj_wasm_mem(int64_t{55}, int64_t{3}, al_fx_mul(int64_t{8}, k), _x_th_3);
        }()
      );
    }
  }
}

/// Reload the given val names from their shadow slots (skipping slot-resident vals, always read directly from their slot).
[[nodiscard]] AlVal xa_be_wasm_reload(auto names, auto fx, auto acc) {
  if (al_is_null(names)) {
    return acc;
  } else {
    const auto nm = al_head(names);
    const auto srm = al_get(fx, "slot-res");
    if ((!al_is_null(srm)) && (!(al_is_null(al_get(srm, nm))))) {
      return xa_be_wasm_reload(al_tail(names), fx, acc);
    } else {
      const auto k = al_get(al_get(fx, "slots"), nm);
      return xa_be_wasm_reload(
        al_tail(names),
        fx,
        [&]() -> AlVal {
          [[maybe_unused]] const auto _x_th_1 = acc;
          [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_local_get(al_get(fx, "tsb"), _x_th_1);
          [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_mem(int64_t{41}, int64_t{3}, al_fx_mul(int64_t{8}, k), _x_th_2);
          return xa_obj_wasm_local_set(xa_be_wasm_loc(nm, fx), _x_th_3);
        }()
      );
    }
  }
}

/// True when at least one name in `names` is NOT slot-resident (needs local spill/reload around a safepoint).
[[nodiscard]] AlVal xa_be_wasm_any_local_val_p(auto names, auto fx) {
  const auto srm = al_get(fx, "slot-res");
  return xa_be_wasm_any_local_val_loop(names, srm);
}

/// Tail-recursive check of xa-be-wasm-any-local-val-p.
[[nodiscard]] AlVal xa_be_wasm_any_local_val_loop(auto names, auto srm) {
  if (al_is_null(names)) {
    return nullptr;
  } else if (al_is_null(srm) || al_is_null(al_get(srm, al_head(names)))) {
    return true;
  } else {
    return xa_be_wasm_any_local_val_loop(al_tail(names), srm);
  }
}

/// Val names live across the safepoint at (bi, ii).
[[nodiscard]] AlVal xa_be_wasm_across(auto bi, auto ii, auto fx) {
  return al_get(al_get(fx, "across"), al_fx_add(al_fx_mul(bi, int64_t{100000}), ii));
}

/// The names of xs to spill at safepoint (bi, ii): those whose slot does not already hold their current local value
/// on every path there (xa-be-wasm-ssync-skip), in order.
[[nodiscard]] AlVal xa_be_wasm_unsynced(auto bi, auto ii, auto xs, auto fx) {
  const auto sk = al_get(al_get(fx, "ssync"), al_fx_add(al_fx_mul(bi, int64_t{100000}), ii));
  if (al_is_null(sk)) {
    return xs;
  } else {
    return xa_be_wasm_ssync_drop(xs, sk, nullptr);
  }
}

/// Names of xs that set map sk does not hold, in order.
[[nodiscard]] AlVal xa_be_wasm_ssync_drop(auto xs, auto sk, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else if (al_is_null(al_get(sk, al_head(xs)))) {
    return xa_be_wasm_ssync_drop(al_tail(xs), sk, al_cons(al_head(xs), acc));
  } else {
    return xa_be_wasm_ssync_drop(al_tail(xs), sk, acc);
  }
}

/// Store each operand (as an i64 word) into consecutive stage slots starting at frame slot K.
[[nodiscard]] AlVal xa_be_wasm_stage(auto args, auto j, auto fx, auto mc, auto acc) {
  if (al_is_null(args)) {
    return al_cons(acc, mc);
  } else {
    const auto a0 = xa_obj_wasm_local_get(al_get(fx, "tsb"), acc);
    const auto r = xa_be_wasm_op(al_head(args), int64_t{126}, nullptr, fx, mc, a0);
    const auto a1 = xa_obj_wasm_mem(
      int64_t{55},
      int64_t{3},
      al_fx_mul(int64_t{8}, al_fx_add(al_get(fx, "K"), j)),
      al_head(r)
    );
    return xa_be_wasm_stage(al_tail(args), al_fx_add(j, int64_t{1}), fx, al_tail(r), a1);
  }
}

/// Push the i32 argv pointer of the stage area.
[[nodiscard]] AlVal xa_be_wasm_argv32(auto fx, auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_local_get(al_get(fx, "tsb"), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_i32_const(al_fx_mul(int64_t{8}, al_get(fx, "K")), _x_th_2);
  return xa_obj_wasm_op(int64_t{106}, _x_th_3);
}

/// Clear expired stage roots after their consumer returns, without disturbing the primary result.
[[nodiscard]] AlVal xa_be_wasm_clear_stage(auto n, auto fx, auto acc) {
  if (n <= int64_t{0}) {
    return acc;
  } else {
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = xa_be_wasm_argv32(fx, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_i32_const(int64_t{0}, _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_i32_const(al_fx_mul(n, int64_t{8}), _x_th_3);
    return xa_obj_wasm_memory_fill(_x_th_4);
  }
}

/// Store received results: primary (valtype pvt, or none) into dst 0, extras from $mv globals.
[[nodiscard]] AlVal xa_be_wasm_recv(auto dsts, auto pvt, auto fixed_n, auto fx, auto acc) {
  if (al_is_null(dsts)) {
    if (al_is_null(pvt)) {
      return acc;
    } else {
      return xa_obj_wasm_drop(acc);
    }
  } else {
    const auto a0 = [&]() -> AlVal {
      if (al_is_null(pvt)) {
        return xa_be_wasm_set(
          xa_air_v_dst_name(al_head(dsts)),
          int64_t{126},
          fx,
          xa_obj_wasm_i64_const(int64_t{7}, acc)
        );
      } else {
        return xa_be_wasm_set(xa_air_v_dst_name(al_head(dsts)), pvt, fx, acc);
      }
    }();
    return xa_be_wasm_recv_extra(al_tail(dsts), int64_t{1}, fixed_n, fx, a0);
  }
}

/// Receive extra results k.. from $mv_k (guarded by $mvn unless the callee has a fixed result count > k).
[[nodiscard]] AlVal xa_be_wasm_recv_extra(auto dsts, auto k, auto fixed_n, auto fx, auto acc) {
  if (al_is_null(dsts) || (k > int64_t{7})) {
    return acc;
  } else {
    const auto nm = xa_air_v_dst_name(al_head(dsts));
    const auto a1 = [&]() -> AlVal {
      if ((!al_is_null(fixed_n)) && (fixed_n > k)) {
        return xa_obj_wasm_global_get(xa_be_wasm_g_mv(k), acc);
      } else {
        [[maybe_unused]] const auto _x_th_1 = acc;
        [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_mvn(), _x_th_1);
        [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_i32_const(k, _x_th_2);
        [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_op(int64_t{74}, _x_th_3);
        [[maybe_unused]] const auto _x_th_5 = xa_obj_wasm_if(int64_t{126}, _x_th_4);
        [[maybe_unused]] const auto _x_th_6 = xa_obj_wasm_global_get(xa_be_wasm_g_mv(k), _x_th_5);
        [[maybe_unused]] const auto _x_th_7 = xa_obj_wasm_else(_x_th_6);
        [[maybe_unused]] const auto _x_th_8 = xa_obj_wasm_i64_const(int64_t{7}, _x_th_7);
        return xa_obj_wasm_end(_x_th_8);
      }
    }();
    return xa_be_wasm_recv_extra(
      al_tail(dsts),
      al_fx_add(k, int64_t{1}),
      fixed_n,
      fx,
      xa_be_wasm_set(nm, int64_t{126}, fx, a1)
    );
  }
}

/// Require explicit, fixed-arity returns; tail forwarding still uses the legacy result ABI.
[[nodiscard]] AlVal xa_be_wasm_native_rets_p(auto blks, auto i, auto n) {
  if (i >= xa_air_v_nblks(blks)) {
    return true;
  } else {
    const auto tm = xa_air_blk_term(xa_air_v_blk_at(blks, i));
    const auto op = al_str(xa_air_term_op(tm));
    return al_and(
      [&]() -> AlVal {
        if (al_equal(op, "ret")) {
          return (n == xa_list_len(xa_air_term_args(tm)));
        } else {
          return (al_equal(op, "br") ||
            al_equal(op, "jump") ||
            al_equal(op, "switch") ||
            al_equal(op, "trap") ||
            al_equal(op, "unreachable"));
        }
      }(),
      [&]() -> AlVal {
        return xa_be_wasm_native_rets_p(blks, al_fx_add(i, int64_t{1}), n);
      }
    );
  }
}

/// Plan stack pops in reverse order; also collect destinations that need nil padding.
[[nodiscard]] AlVal xa_be_wasm_native_pops(auto vts, auto ds, auto acc) {
  if (al_is_null(vts)) {
    return al_cons(acc, ds);
  } else {
    return xa_be_wasm_native_pops(
      al_tail(vts),
      al_if(al_is_null(ds), [&]() { return nullptr; }, [&]() { return al_tail(ds); }),
      al_cons(al_list(
        al_head(vts),
        al_if(al_is_null(ds), [&]() { return nullptr; }, [&]() { return xa_air_v_dst_name(al_head(ds)); })
      ), acc)
    );
  }
}

/// Consume native results before any safepoint, rooting tagged results exactly as for single-result calls.
[[nodiscard]] AlVal xa_be_wasm_native_recv(auto pops, auto fx, auto acc) {
  if (al_is_null(pops)) {
    return acc;
  } else {
    const auto p = al_head(pops);
    return xa_be_wasm_native_recv(
      al_tail(pops),
      fx,
      al_if(al_is_null(al_nth(int64_t{1}, p)), [&]() { return xa_obj_wasm_drop(acc); }, [&]() { return xa_be_wasm_set(al_nth(int64_t{1}, p), al_head(p), fx, acc); })
    );
  }
}

/// Pad missing fixed results without reading or mutating the legacy multiple-value state.
[[nodiscard]] AlVal xa_be_wasm_native_pad(auto ds, auto k, auto fx, auto acc) {
  if (al_is_null(ds) || (k > int64_t{7})) {
    return acc;
  } else {
    return xa_be_wasm_native_pad(
      al_tail(ds),
      al_fx_add(k, int64_t{1}),
      fx,
      xa_be_wasm_set(
        xa_air_v_dst_name(al_head(ds)),
        int64_t{126},
        fx,
        xa_obj_wasm_i64_const(int64_t{7}, acc)
      )
    );
  }
}

/// Stash typed extra results into the legacy globals, leaving the primary result on the stack.
[[nodiscard]] AlVal xa_be_wasm_native_to_mv(auto vts, auto k, auto acc) {
  if (k <= int64_t{0}) {
    return acc;
  } else {
    return xa_be_wasm_native_to_mv(
      al_tail(vts),
      al_fx_sub(k, int64_t{1}),
      xa_obj_wasm_global_set(
        xa_be_wasm_g_mv(k),
        xa_be_wasm_conv(al_head(vts), int64_t{126}, acc)
      )
    );
  }
}

/// Bridge native results at legacy tail calls, closure thunks, and generated entry points.
[[nodiscard]] AlVal xa_be_wasm_call_legacy(auto info, auto acc) {
  if (!(al_truthy(al_nth(int64_t{4}, info)))) {
    return acc;
  } else {
    const auto vts = xa_be_wasm_info_rvts(info);
    const auto n = xa_list_len(vts);
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = xa_be_wasm_native_to_mv(al_reverse(vts), al_fx_sub(n, int64_t{1}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_i32_const(n, _x_th_2);
    return xa_obj_wasm_global_set(xa_be_wasm_g_mvn(), _x_th_3);
  }
}

/// Actual Wasm result vector of a callable, including all fixed native results when enabled.
[[nodiscard]] AlVal xa_be_wasm_info_rvts(auto info) {
  if (al_truthy(al_nth(int64_t{4}, info))) {
    return xa_be_wasm_tys_to_vts(al_nth(int64_t{2}, info), nullptr);
  } else {
    return xa_be_wasm_res_vts(al_nth(int64_t{2}, info));
  }
}

/// Wasm param valtypes of a callable record.
[[nodiscard]] AlVal xa_be_wasm_info_pvts(auto info) {
  return xa_be_wasm_tys_to_vts(al_nth(int64_t{1}, info), nullptr);
}

/// Map a list of AIR types to valtypes.
[[nodiscard]] AlVal xa_be_wasm_tys_to_vts(auto tys, auto acc) {
  if (al_is_null(tys)) {
    return al_reverse(acc);
  } else {
    return xa_be_wasm_tys_to_vts(al_tail(tys), al_cons(xa_be_wasm_vt(al_head(tys)), acc));
  }
}

/// Wasm primary result valtype of a callable record (nil when void).
[[nodiscard]] AlVal xa_be_wasm_info_rvt(auto info) {
  const auto rs = al_nth(int64_t{2}, info);
  if (al_is_null(rs)) {
    return nullptr;
  } else {
    return xa_be_wasm_vt(al_head(rs));
  }
}

/// Fixed result count of a callable record (nil when var-results).
[[nodiscard]] AlVal xa_be_wasm_info_nres(auto info) {
  if (al_truthy(al_nth(int64_t{3}, info))) {
    return nullptr;
  } else {
    return xa_list_len(al_nth(int64_t{2}, info));
  }
}

/// Is runtime routine `nm` called with the variadic (argc, argv) ABI?
[[nodiscard]] AlVal xa_be_wasm_variadic_p(auto nm, auto mc) {
  const auto info = xa_be_wasm_fn_info(nm, mc);
  return al_and(
    (!al_is_null(info)),
    [&]() -> AlVal {
      return al_and(
        xa_be_a64_rt_variadic_p(nm),
        [&]() -> AlVal {
          return (xa_list_len(al_nth(int64_t{1}, info)) == int64_t{2});
        }
      );
    }
  );
}

/// Emit a non-tail call to callable `nm` with operands `cargs` (variadic runtime ABI staged in frame slots).
/// Leaves the primary result on the stack; returns (acc mc pvt info).
[[nodiscard]] AlVal xa_be_wasm_emit_call_core(auto nm, auto cargs, auto fx, auto mc, auto acc) {
  const auto info = xa_be_wasm_fn_info(nm, mc);
  if (al_is_null(info)) {
    throw std::runtime_error(al_str(al_cat("unsupported on wasm32: call to unknown function ", al_str(nm))));
  } else if (al_truthy(xa_be_wasm_variadic_p(nm, mc))) {
    const auto r = xa_be_wasm_stage(cargs, int64_t{0}, fx, mc, acc);
    const auto a1 = [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = al_head(r);
      [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_i64_const(xa_list_len(cargs), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_be_wasm_argv32(fx, _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_op(int64_t{173}, _x_th_3);
      return xa_obj_wasm_call(al_nth(int64_t{0}, info), _x_th_4);
    }();
    return al_list(
      xa_be_wasm_clear_stage(xa_list_len(cargs), fx, a1),
      al_tail(r),
      xa_be_wasm_info_rvt(info),
      info
    );
  } else {
    const auto pv = xa_be_wasm_info_pvts(info);
    (void)([&]() -> AlVal {
      if (!(xa_list_len(pv) == xa_list_len(cargs))) {
        throw std::runtime_error(al_str(al_cat("xa-be-wasm: arity mismatch calling ", al_cat(al_str(nm), al_cat(" from ", al_str(al_get(fx, "name")))))));
      } else {
        return true;
      }
    }());
    const auto r = xa_be_wasm_ops(cargs, pv, fx, mc, acc);
    return al_list(
      xa_obj_wasm_call(al_nth(int64_t{0}, info), al_head(r)),
      al_tail(r),
      xa_be_wasm_info_rvt(info),
      info
    );
  }
}

/// Lower call / call.u / call.rt: inline hot writable/nursery probes when eligible, else spill, call, receive, reload.
[[nodiscard]] AlVal xa_be_wasm_emit_call(auto ins, auto bi, auto ii, auto fx, auto mc, auto acc) {
  const auto inl = xa_be_wasm_emit_call_inline(ins, bi, fx, mc, acc);
  if (!al_is_null(inl)) {
    return inl;
  } else {
    const auto args = xa_air_inst_args(ins);
    const auto nm = xa_air_v_callee_name(args);
    const auto sp = xa_be_wasm_safepoint_p(ins, al_get(mc, "nogc"));
    const auto xs = al_if(al_truthy(sp), [&]() { return xa_be_wasm_across(bi, ii, fx); }, [&]() { return nullptr; });
    const auto a0 = xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx, acc);
    const auto cr = xa_be_wasm_emit_call_core(nm, al_tail(args), fx, mc, a0);
    const auto info = al_nth(int64_t{3}, cr);
    const auto ds = xa_air_inst_dsts(ins);
    const auto a1 = [&]() -> AlVal {
      if (al_truthy(al_nth(int64_t{4}, info))) {
        const auto p = xa_be_wasm_native_pops(xa_be_wasm_info_rvts(info), ds, nullptr);
        return xa_be_wasm_native_pad(
          al_tail(p),
          xa_be_wasm_info_nres(info),
          fx,
          xa_be_wasm_native_recv(al_head(p), fx, al_nth(int64_t{0}, cr))
        );
      } else {
        return xa_be_wasm_recv(
          ds,
          al_nth(int64_t{2}, cr),
          xa_be_wasm_info_nres(info),
          fx,
          al_nth(int64_t{0}, cr)
        );
      }
    }();
    return al_cons(xa_be_wasm_reload(xs, fx, a1), al_nth(int64_t{1}, cr));
  }
}

/// Push the closure-call operands (env, argv, argc, table index) for closure operand `clo` with staged args.
[[nodiscard]] AlVal xa_be_wasm_clo_callee(auto clo, auto argc, auto tail_p, auto fx, auto mc, auto acc) {
  const auto r = xa_be_wasm_op(clo, int64_t{126}, nullptr, fx, mc, acc);
  const auto ta = al_get(fx, "ta");
  const auto a1 = xa_be_wasm_asm(
    al_head(r),
    ltee(ta),
    i64(int64_t{7}),
    op(int64_t{131}),
    i64(int64_t{4}),
    op(int64_t{82}),
    if_(int64_t{64}),
    call(al_nth(int64_t{0}, xa_be_wasm_fn_info("rt_err_notfn", mc))),
    unreach(),
    end(),
    lget(ta),
    xa_be_wasm_clo_argv(tail_p, fx),
    i32(argc),
    xa_be_wasm_load_clo_index(ta, fx, mc)
  );
  return al_cons(a1, al_tail(r));
}

/// Tail calls use a dedicated handoff buffer; ordinary calls retain their counted shadow frame.
[[nodiscard]] AlVal xa_be_wasm_clo_argv(auto tail_p, auto fx, auto acc) {
  if (al_truthy(tail_p)) {
    return xa_be_wasm_addr32("rt_wasm_tail_argv", int64_t{0}, acc);
  } else {
    return xa_be_wasm_argv32(fx, acc);
  }
}

/// Lower call.clo / h.mv.call through the uniform closure signature.
[[nodiscard]] AlVal xa_be_wasm_emit_call_clo(auto ins, auto bi, auto ii, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto cargs = al_tail(args);
  const auto xs = xa_be_wasm_across(bi, ii, fx);
  const auto a0 = xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx, acc);
  const auto r1 = xa_be_wasm_stage(cargs, int64_t{0}, fx, mc, a0);
  const auto r2 = xa_be_wasm_clo_callee(
    al_head(args),
    xa_list_len(cargs),
    nullptr,
    fx,
    al_tail(r1),
    al_head(r1)
  );
  const auto a3 = xa_obj_wasm_call_indirect(xa_be_wasm_clo_type(), al_head(r2));
  const auto a4 = xa_be_wasm_recv(
    xa_air_inst_dsts(ins),
    int64_t{126},
    nullptr,
    fx,
    xa_be_wasm_clear_stage(xa_list_len(cargs), fx, a3)
  );
  return al_cons(xa_be_wasm_reload(xs, fx, a4), al_tail(r2));
}

/// Lower l.alloc: outlined bump fast path via `__wasm_alloc_hdr` (empty live-set) or `__wasm_try_alloc`, storing hdr.
[[nodiscard]] AlVal xa_be_wasm_emit_alloc(auto ins, auto bi, auto ii, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto op_n = al_nth(int64_t{0}, args);
  const auto op_h = al_nth(int64_t{1}, args);
  const auto xs = xa_be_wasm_across(bi, ii, fx);
  const auto ta = al_get(fx, "ta");
  const auto tb = al_get(fx, "tb");
  const auto imm_p = xa_be_wasm_alloc_imm_p(op_n);
  const auto try_info = xa_be_wasm_fn_info("__wasm_try_alloc", mc);
  const auto hdr_info = xa_be_wasm_fn_info("__wasm_alloc_hdr", mc);
  const auto slow_idx = al_nth(int64_t{0}, xa_be_wasm_fn_info("rt_alloc_slow", mc));
  if (al_truthy(imm_p) &&
    al_eq(xa_air_v_op_tag(op_h), al_sym("imm-i")) &&
    (!(al_truthy(xa_be_wasm_any_local_val_p(xs, fx)))) &&
    (!al_is_null(hdr_info))) {
    const auto sz = xa_be_wasm_align(xa_air_v_op_arg1(op_n), int64_t{8});
    const auto r1 = xa_be_wasm_op(op_h, int64_t{126}, nullptr, fx, mc, xa_obj_wasm_i64_const(sz, acc));
    return al_cons(xa_be_wasm_set(
      xa_air_v_dst_name(al_head(xa_air_inst_dsts(ins))),
      int64_t{126},
      fx,
      xa_obj_wasm_call(al_nth(int64_t{0}, hdr_info), al_head(r1))
    ), al_tail(r1));
  } else {
    const auto r0 = [&]() -> AlVal {
      if (al_truthy(imm_p)) {
        const auto sz = xa_be_wasm_align(xa_air_v_op_arg1(op_n), int64_t{8});
        if (!al_is_null(try_info)) {
          return al_cons(xa_be_wasm_asm(
            acc,
            i64(sz),
            call(al_nth(int64_t{0}, try_info)),
            ltee(tb),
            op(int64_t{80}),
            if_(int64_t{64}),
            xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx),
            i64(sz),
            call(slow_idx),
            lset(tb),
            xa_be_wasm_reload(xs, fx),
            end(),
            lget(tb)
          ), mc);
        } else {
          return al_cons(xa_be_wasm_asm(
            acc,
            gget(xa_be_wasm_g_hp()),
            i64(sz),
            op(int64_t{124}),
            ltee(ta),
            gget(xa_be_wasm_g_hl()),
            op(int64_t{88}),
            gget(xa_be_wasm_g_gc_stress()),
            op(int64_t{69}),
            op(int64_t{113}),
            if_(int64_t{126}),
            gget(xa_be_wasm_g_hp()),
            lget(ta),
            gset(xa_be_wasm_g_hp()),
            else_(),
            xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx),
            i64(sz),
            call(slow_idx),
            xa_be_wasm_reload(xs, fx),
            end()
          ), mc);
        }
      } else {
        const auto a1 = xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx, acc);
        const auto r = xa_be_wasm_op(op_n, int64_t{126}, nullptr, fx, mc, a1);
        return al_cons(xa_be_wasm_reload(
          xs,
          fx,
          xa_obj_wasm_call(al_nth(int64_t{0}, xa_be_wasm_fn_info("rt_alloc", mc)), al_head(r))
        ), al_tail(r));
      }
    }();
    const auto a2 = xa_be_wasm_asm(al_head(r0), ltee(tb), op(int64_t{167}));
    const auto r3 = xa_be_wasm_op(op_h, int64_t{126}, nullptr, fx, al_tail(r0), a2);
    const auto a4 = xa_be_wasm_asm(al_head(r3), mem(int64_t{55}, int64_t{3}, int64_t{0}), lget(tb));
    return al_cons(xa_be_wasm_set(xa_air_v_dst_name(al_head(xa_air_inst_dsts(ins))), int64_t{126}, fx, a4), al_tail(r3));
  }
}

/// Lower l.alloc.fill N HDR v: allocate through rt_alloc, store the header, then fill and barrier via rt_wasm_alloc_fill.
[[nodiscard]] AlVal xa_be_wasm_emit_alloc_fill(auto ins, auto bi, auto ii, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto op_n = al_nth(int64_t{0}, args);
  const auto op_h = al_nth(int64_t{1}, args);
  const auto op_v = al_nth(int64_t{2}, args);
  const auto xs = xa_be_wasm_across(bi, ii, fx);
  const auto tb = al_get(fx, "tb");
  const auto vfill = al_and(
    al_eq(xa_air_v_op_tag(op_v), al_sym("var")),
    [&]() -> AlVal {
      return xa_be_wasm_val_p(xa_air_v_op_arg1(op_v), al_get(fx, "lvtbl"));
    }
  );
  const auto wbs = [&]() -> AlVal {
    if (al_eq(xa_air_v_op_tag(op_h), al_sym("imm-i")) &&
      (al_mod(xa_air_v_op_arg1(op_h), int64_t{256}) == int64_t{104})) {
      return int64_t{16};
    } else {
      return int64_t{8};
    }
  }();
  const auto a1 = xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx, acc);
  const auto r1 = xa_be_wasm_op(op_n, int64_t{126}, nullptr, fx, mc, a1);
  const auto a2 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_head(r1);
    [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_call(al_nth(int64_t{0}, xa_be_wasm_fn_info("rt_alloc", mc)), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_be_wasm_reload(xs, fx, _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_local_tee(tb, _x_th_3);
    return xa_obj_wasm_op(int64_t{167}, _x_th_4);
  }();
  const auto r2 = xa_be_wasm_op(op_h, int64_t{126}, nullptr, fx, al_tail(r1), a2);
  const auto a3 = xa_obj_wasm_local_get(
    tb,
    xa_obj_wasm_mem(int64_t{55}, int64_t{3}, int64_t{0}, al_head(r2))
  );
  const auto r3 = xa_be_wasm_op(op_n, int64_t{126}, nullptr, fx, al_tail(r2), a3);
  const auto r4 = xa_be_wasm_op(op_v, int64_t{126}, vfill, fx, al_tail(r3), al_head(r3));
  const auto a5 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_head(r4);
    [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_i64_const(wbs, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_i64_const((al_truthy(vfill) ? int64_t{1} : int64_t{0}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_call(
      al_nth(int64_t{0}, xa_be_wasm_fn_info("rt_wasm_alloc_fill", al_tail(r4))),
      _x_th_3
    );
    return xa_obj_wasm_local_get(tb, _x_th_4);
  }();
  return al_cons(xa_be_wasm_set(xa_air_v_dst_name(al_head(xa_air_inst_dsts(ins))), int64_t{126}, fx, a5), al_tail(r4));
}

/// Lower h.clo.new: static closure for capture-free functions, else rt_alloc_clo + capture stores with barriers.
[[nodiscard]] AlVal xa_be_wasm_emit_clo_new(auto ins, auto bi, auto ii, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto fname = xa_air_v_callee_name(args);
  const auto envs = al_tail(args);
  const auto dname = xa_air_v_dst_name(al_head(xa_air_inst_dsts(ins)));
  if (al_is_null(envs)) {
    const auto clbl = xa_be_a64_clo_lbl(fname, al_get(fx, "flm"));
    if (al_is_null(clbl)) {
      throw std::runtime_error(al_str(al_cat("unsupported on wasm32: unknown builtin closure ", al_str(fname))));
    } else {
      return al_cons(xa_be_wasm_set(dname, int64_t{126}, fx, xa_be_wasm_addr64(clbl, int64_t{4}, acc)), mc);
    }
  } else {
    const auto nenv = xa_list_len(envs);
    const auto h = al_get(al_get(fx, "flm"), fname);
    const auto arity = al_if(al_is_null(h), [&]() { return int64_t{0}; }, [&]() { return al_nth(int64_t{2}, h); });
    const auto tnm = al_if(((!(al_is_null(xa_be_wasm_fn_info(fname, mc)))) || al_is_null(h)), [&]() { return fname; }, [&]() { return xa_be_wasm_code_lbl_name(al_nth(int64_t{0}, h), mc); });
    const auto tfnm = al_if(al_is_null(tnm), [&]() { return fname; }, [&]() { return tnm; });
    const auto xs = xa_be_wasm_across(bi, ii, fx);
    const auto tb = al_get(fx, "tb");
    const auto a1 = [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = acc;
      [[maybe_unused]] const auto _x_th_2 = xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx, _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("tslot"), tfnm), _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_i64_const(arity, _x_th_3);
      [[maybe_unused]] const auto _x_th_5 = xa_obj_wasm_i64_const(nenv, _x_th_4);
      [[maybe_unused]] const auto _x_th_6 = xa_obj_wasm_i64_const(int64_t{7}, _x_th_5);
      [[maybe_unused]] const auto _x_th_7 = xa_obj_wasm_call(al_nth(int64_t{0}, xa_be_wasm_fn_info("rt_alloc_clo", mc)), _x_th_6);
      [[maybe_unused]] const auto _x_th_8 = xa_be_wasm_reload(xs, fx, _x_th_7);
      return xa_obj_wasm_local_set(tb, _x_th_8);
    }();
    const auto r = xa_be_wasm_clo_fill(envs, int64_t{0}, fx, mc, a1);
    return al_cons(xa_be_wasm_set(dname, int64_t{126}, fx, xa_obj_wasm_local_get(tb, al_head(r))), al_tail(r));
  }
}

/// Store closure captures at tagged offset 36+8i through `rt_rem_slot` (which stores and records 2-gen/arena barriers).
[[nodiscard]] AlVal xa_be_wasm_clo_fill(auto envs, auto i, auto fx, auto mc, auto acc) {
  if (al_is_null(envs)) {
    return al_cons(acc, mc);
  } else {
    const auto tb = al_get(fx, "tb");
    const auto off = al_fx_add(int64_t{36}, al_fx_mul(int64_t{8}, i));
    const auto a0 = [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = acc;
      [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_local_get(tb, _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_i64_const(off, _x_th_2);
      return xa_obj_wasm_op(int64_t{124}, _x_th_3);
    }();
    const auto r = xa_be_wasm_op(al_head(envs), int64_t{126}, nullptr, fx, mc, a0);
    const auto a2 = xa_obj_wasm_call(al_nth(int64_t{0}, xa_be_wasm_fn_info("rt_rem_slot", mc)), al_head(r));
    return xa_be_wasm_clo_fill(al_tail(envs), al_fx_add(i, int64_t{1}), fx, al_tail(r), a2);
  }
}

/// Push both operands of a binary op converted to valtype vt.
[[nodiscard]] AlVal xa_be_wasm_op2(auto args, auto vt, auto fx, auto mc, auto acc) {
  const auto r0 = xa_be_wasm_op(al_nth(int64_t{0}, args), vt, nullptr, fx, mc, acc);
  return xa_be_wasm_op(al_nth(int64_t{1}, args), vt, nullptr, fx, al_tail(r0), al_head(r0));
}

/// Lower a two-operand integer ALU op (delegates to `xa-be-wasm-push-alu` for `& 0xffffffff` and `+/- 0` peepholes).
[[nodiscard]] AlVal xa_be_wasm_alu(auto ins, auto op64, auto op32, auto fx, auto mc, auto acc) {
  const auto dn = xa_air_v_dst_name(al_head(xa_air_inst_dsts(ins)));
  const auto r = xa_be_wasm_push_alu(ins, op64, op32, fx, mc, acc);
  return al_cons(xa_be_wasm_set(dn, al_nth(int64_t{2}, r), fx, al_nth(int64_t{0}, r)), al_nth(int64_t{1}, r));
}

/// Operand valtype used for an integer compare (i32 when an operand is a b1 value).
[[nodiscard]] AlVal xa_be_wasm_cmp_vt(auto args, auto fx) {
  const auto a = al_nth(int64_t{0}, args);
  const auto b = al_nth(int64_t{1}, args);
  if ((al_eq(xa_air_v_op_tag(a), al_sym("var")) &&
      (xa_be_wasm_lvt(xa_air_v_op_arg1(a), fx) == int64_t{127})) ||
    (al_eq(xa_air_v_op_tag(b), al_sym("var")) &&
      (xa_be_wasm_lvt(xa_air_v_op_arg1(b), fx) == int64_t{127}))) {
    return int64_t{127};
  } else {
    return int64_t{126};
  }
}

/// Lower an integer compare producing b1 (uses `xa-be-wasm-push-cmp` for 1-byte `i64.eqz`/`i32.eqz`).
[[nodiscard]] AlVal xa_be_wasm_cmp(auto ins, [[maybe_unused]] auto op64, [[maybe_unused]] auto op32, auto fx, auto mc, auto acc) {
  const auto r = xa_be_wasm_push_cmp(
    al_str(xa_air_inst_op(ins)),
    xa_air_inst_args(ins),
    nullptr,
    fx,
    mc,
    acc
  );
  const auto dn = xa_air_v_dst_name(al_head(xa_air_inst_dsts(ins)));
  return al_cons(xa_be_wasm_set(dn, int64_t{127}, fx, al_head(r)), al_tail(r));
}

/// Lower l.shl/l.shr/l.sar with the AArch64 kit's narrow-type semantics (pre-extend for right shifts, re-wrap).
[[nodiscard]] AlVal xa_be_wasm_shift(auto ins, auto kind, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto d = al_head(xa_air_inst_dsts(ins));
  const auto dt = xa_be_wasm_tyname(xa_air_v_dst_type(d));
  const auto r0 = xa_be_wasm_op(al_nth(int64_t{0}, args), int64_t{126}, nullptr, fx, mc, acc);
  const auto zm = xa_be_wasm_zmask(dt);
  const auto a1 = [&]() -> AlVal {
    if (al_equal(kind, "shr") && (!al_is_null(zm))) {
      return al_cons(int64_t{131}, xa_obj_wasm_i64_const(zm, al_head(r0)));
    } else {
      return al_head(r0);
    }
  }();
  const auto r1 = xa_be_wasm_op(al_nth(int64_t{1}, args), int64_t{126}, nullptr, fx, al_tail(r0), a1);
  const auto opc = [&]() -> AlVal {
    if (al_equal(kind, "shl")) {
      return int64_t{134};
    } else if (al_equal(kind, "shr")) {
      return int64_t{136};
    } else {
      return int64_t{135};
    }
  }();
  return al_cons(xa_be_wasm_set(
    xa_air_v_dst_name(d),
    int64_t{126},
    fx,
    xa_be_wasm_wrap(dt, al_cons(opc, al_head(r1)))
  ), al_tail(r1));
}

/// Detect signed overflow by shifting the wrapped product back, avoiding division for positive powers of two.
[[nodiscard]] AlVal xa_be_wasm_mul_pow2_ovf(auto ins, auto k, auto fx, auto mc, auto acc) {
  const auto r = xa_be_wasm_op(al_head(xa_air_inst_args(ins)), int64_t{126}, nullptr, fx, mc, acc);
  const auto ds = xa_air_inst_dsts(ins);
  const auto x = al_get(fx, "ta");
  const auto p = al_get(fx, "tc");
  const auto a = xa_be_wasm_asm(
    al_head(r),
    ltee(x),
    i64(k),
    op(int64_t{134}),
    ltee(p),
    i64(k),
    op(int64_t{135}),
    lget(x),
    op(int64_t{82})
  );
  const auto a1 = al_if(al_is_null(al_tail(ds)), [&]() { return xa_obj_wasm_drop(a); }, [&]() { return xa_be_wasm_set(xa_air_v_dst_name(al_nth(int64_t{1}, ds)), int64_t{127}, fx, a); });
  return al_cons(xa_be_wasm_set(
    xa_air_v_dst_name(al_head(ds)),
    int64_t{126},
    fx,
    xa_obj_wasm_local_get(p, a1)
  ), al_tail(r));
}

/// Avoid the generic multiply/divide overflow check for hot fixnum boxing and other constant shifts.
[[nodiscard]] AlVal xa_be_wasm_mul_ovf(auto ins, auto fx, auto mc, auto acc) {
  const auto b = al_nth(int64_t{1}, xa_air_inst_args(ins));
  const auto k = al_if(al_eq(xa_air_v_op_tag(b), al_sym("imm-i")), [&]() { return xa_air_opt_u64_pow2_exp(xa_air_v_op_arg1(b)); }, [&]() { return int64_t{-1}; });
  if ((k > int64_t{0}) && (k < int64_t{63})) {
    return xa_be_wasm_mul_pow2_ovf(ins, k, fx, mc, acc);
  } else {
    return xa_be_wasm_ovf(ins, "mul", fx, mc, acc);
  }
}

/// Lower overflow-checked and carry ops producing (result, flag).
[[nodiscard]] AlVal xa_be_wasm_ovf(auto ins, auto kind, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto dsts = xa_air_inst_dsts(ins);
  const auto rn = xa_air_v_dst_name(al_nth(int64_t{0}, dsts));
  const auto fn0 = al_if((xa_list_len(dsts) >= int64_t{2}), [&]() { return xa_air_v_dst_name(al_nth(int64_t{1}, dsts)); }, [&]() { return nullptr; });
  const auto ta = al_get(fx, "ta");
  const auto tb = al_get(fx, "tb");
  const auto tc = al_get(fx, "tc");
  const auto r0 = xa_be_wasm_op(al_nth(int64_t{0}, args), int64_t{126}, nullptr, fx, mc, acc);
  const auto a0 = xa_obj_wasm_local_set(ta, al_head(r0));
  const auto r1 = xa_be_wasm_op(al_nth(int64_t{1}, args), int64_t{126}, nullptr, fx, al_tail(r0), a0);
  const auto a1 = xa_obj_wasm_local_set(tb, al_head(r1));
  const auto a2 = xa_be_wasm_str_case(
    kind,
    "add"(xa_be_wasm_asm(
      a1,
      lget(ta),
      lget(tb),
      op(int64_t{124}),
      ltee(tc),
      lget(ta),
      op(int64_t{133}),
      lget(tc),
      lget(tb),
      op(int64_t{133}),
      op(int64_t{131}),
      i64(int64_t{0}),
      op(int64_t{83})
    )),
    "sub"(xa_be_wasm_asm(
      a1,
      lget(ta),
      lget(tb),
      op(int64_t{125}),
      lset(tc),
      lget(ta),
      lget(tb),
      op(int64_t{133}),
      lget(ta),
      lget(tc),
      op(int64_t{133}),
      op(int64_t{131}),
      i64(int64_t{0}),
      op(int64_t{83})
    )),
    "addc"(xa_be_wasm_asm(
      a1,
      lget(ta),
      lget(tb),
      op(int64_t{124}),
      ltee(tc),
      lget(ta),
      op(int64_t{84})
    )),
    "subc"(xa_be_wasm_asm(
      a1,
      lget(ta),
      lget(tb),
      op(int64_t{125}),
      lset(tc),
      lget(ta),
      lget(tb),
      op(int64_t{84})
    )),
    else_(
      xa_be_wasm_asm(
        a1,
        lget(ta),
        lget(tb),
        op(int64_t{126}),
        lset(tc),
        lget(ta),
        op(int64_t{80}),
        if_(int64_t{127}),
        i32(int64_t{0}),
        else_(),
        lget(ta),
        i64(int64_t{-1}),
        op(int64_t{81}),
        if_(int64_t{127}),
        lget(tb),
        i64(int64_t{-9223372036854775807LL-1}),
        op(int64_t{81}),
        else_(),
        lget(tc),
        lget(ta),
        op(int64_t{127}),
        lget(tb),
        op(int64_t{82}),
        end(),
        end()
      )
    )
  );
  const auto a3 = al_if(al_is_null(fn0), [&]() { return xa_obj_wasm_drop(a2); }, [&]() { return xa_be_wasm_set(fn0, int64_t{127}, fx, a2); });
  const auto a4 = xa_be_wasm_set(rn, int64_t{126}, fx, xa_obj_wasm_local_get(tc, a3));
  return al_cons(a4, al_tail(r1));
}

/// Lower l.sdiv/l.udiv/l.srem/l.urem via compact constant-divisor fast path or outlined stubs.
[[nodiscard]] AlVal xa_be_wasm_divrem(auto ins, auto kind, auto fx, auto mc, auto acc) {
  return xa_be_wasm_divrem_diet(ins, kind, fx, mc, acc);
}

/// Inline fallback for l.sdiv/l.udiv/l.srem/l.urem when outlined stubs are absent (unit fixtures).
[[nodiscard]] AlVal xa_be_wasm_divrem_fallback(auto ins, auto kind, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto d = al_head(xa_air_inst_dsts(ins));
  const auto dt = xa_be_wasm_tyname(xa_air_v_dst_type(d));
  const auto zm = xa_be_wasm_zmask(dt);
  const auto unsigned_ = (al_equal(kind, "udiv") || al_equal(kind, "urem"));
  const auto ta = al_get(fx, "ta");
  const auto tb = al_get(fx, "tb");
  const auto r0 = xa_be_wasm_op(al_nth(int64_t{0}, args), int64_t{126}, nullptr, fx, mc, acc);
  const auto a0 = xa_obj_wasm_local_set(ta, xa_be_wasm_divrem_norm(unsigned_, dt, zm, al_head(r0)));
  const auto r1 = xa_be_wasm_op(al_nth(int64_t{1}, args), int64_t{126}, nullptr, fx, al_tail(r0), a0);
  const auto a1 = xa_obj_wasm_local_set(tb, xa_be_wasm_divrem_norm(unsigned_, dt, zm, al_head(r1)));
  const auto a2 = xa_be_wasm_asm(
    a1,
    lget(tb),
    op(int64_t{80}),
    if_(int64_t{64}),
    call(al_nth(int64_t{0}, xa_be_wasm_fn_info("rt_div_zero", mc))),
    unreach(),
    end()
  );
  const auto a3 = xa_be_wasm_str_case(
    kind,
    "udiv"(xa_be_wasm_asm(a2, lget(ta), lget(tb), op(int64_t{128}))),
    "urem"(xa_be_wasm_asm(a2, lget(ta), lget(tb), op(int64_t{130}))),
    else_(
      xa_be_wasm_asm(
        a2,
        lget(tb),
        i64(int64_t{-1}),
        op(int64_t{81}),
        if_(int64_t{126}),
        i64(int64_t{0}),
        lget(ta),
        op(int64_t{125}),
        xa_be_wasm_sdiv_m1_fix(kind),
        else_(),
        lget(ta),
        lget(tb),
        op((al_equal(kind, "sdiv") ? int64_t{127} : int64_t{129})),
        end()
      )
    )
  );
  return al_cons(xa_be_wasm_set(xa_air_v_dst_name(d), int64_t{126}, fx, xa_be_wasm_wrap(dt, a3)), al_tail(r1));
}

/// For srem by -1 the result is 0: replace the negation result with 0 (sdiv keeps 0 - a, wrapping MIN).
[[nodiscard]] AlVal xa_be_wasm_sdiv_m1_fix(auto kind, auto acc) {
  if (al_equal(kind, "srem")) {
    return xa_obj_wasm_i64_const(int64_t{0}, xa_obj_wasm_drop(acc));
  } else {
    return acc;
  }
}

/// Lower a float binary op on f64 or f32 by destination type.
[[nodiscard]] AlVal xa_be_wasm_fbin(auto ins, auto o64, auto o32, auto fx, auto mc, auto acc) {
  const auto d = al_head(xa_air_inst_dsts(ins));
  const auto f32p = al_equal(xa_be_wasm_tyname(xa_air_v_dst_type(d)), "f32");
  const auto vt = (al_truthy(f32p) ? int64_t{125} : int64_t{124});
  const auto r = xa_be_wasm_op2(xa_air_inst_args(ins), vt, fx, mc, acc);
  return al_cons(xa_be_wasm_set(
    xa_air_v_dst_name(d),
    vt,
    fx,
    al_cons(al_if(al_truthy(f32p), [&]() { return o32; }, [&]() { return o64; }), al_head(r))
  ), al_tail(r));
}

/// Lower l.fmin / l.fmax (exact `(a < b) ? a : b` / `(a > b) ? a : b`) as `select a b (f64.lt|f64.gt a b)`: the
/// ordered compare is false on NaN, so NaN and equal (signed-zero) operands pick `b` as on x86-64 and AArch64 (never
/// the NaN-propagating, zero-ordering `f64.min` / `f64.max`).
[[nodiscard]] AlVal xa_be_wasm_fminmax(auto ins, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto d = al_head(xa_air_inst_dsts(ins));
  const auto tf = al_get(fx, "tf");
  const auto tf2 = al_get(fx, "tf2");
  const auto r0 = xa_be_wasm_op(al_nth(int64_t{0}, args), int64_t{124}, nullptr, fx, mc, acc);
  const auto a0 = xa_obj_wasm_local_set(tf, al_head(r0));
  const auto r1 = xa_be_wasm_op(al_nth(int64_t{1}, args), int64_t{124}, nullptr, fx, al_tail(r0), a0);
  const auto a1 = xa_obj_wasm_local_set(tf2, al_head(r1));
  const auto ab = xa_obj_wasm_local_get(tf2, xa_obj_wasm_local_get(tf, a1));
  const auto cmp = al_cons((al_equal(al_str(xa_air_inst_op(ins)), "l.fmin") ? int64_t{99} : int64_t{100}), xa_obj_wasm_local_get(tf2, xa_obj_wasm_local_get(tf, ab)));
  return al_cons(xa_be_wasm_set(xa_air_v_dst_name(d), int64_t{124}, fx, xa_obj_wasm_select(cmp)), al_tail(r1));
}

/// Lower l.fcmp (pred a b) producing b1 (delegates to stack-direct `xa-be-wasm-fcmp-diet`).
[[nodiscard]] AlVal xa_be_wasm_fcmp(auto ins, auto fx, auto mc, auto acc) {
  return xa_be_wasm_fcmp_diet(ins, fx, mc, acc);
}

/// AIR type name of an operand (vars from the value table, immediates by tag).
[[nodiscard]] AlVal xa_be_wasm_opty(auto op, auto fx) {
  if (al_eq(xa_air_v_op_tag(op), al_sym("var"))) {
    return xa_be_wasm_vty(xa_air_v_op_arg1(op), al_get(fx, "valtbl"));
  } else {
    return xa_be_wasm_tyname(xa_air_v_op_type(op, nullptr));
  }
}

/// Lower a plain move-like op (val.bits, ptr<->i64, refine, fix.word with tag0) into the destination.
[[nodiscard]] AlVal xa_be_wasm_move(auto ins, auto fx, auto mc, auto acc) {
  const auto d = al_head(xa_air_inst_dsts(ins));
  const auto dn = xa_air_v_dst_name(d);
  const auto vt = xa_be_wasm_lvt(dn, fx);
  const auto r = xa_be_wasm_op(al_head(xa_air_inst_args(ins)), vt, nullptr, fx, mc, acc);
  return al_cons(xa_be_wasm_set(dn, vt, fx, al_head(r)), al_tail(r));
}

/// Name of the specialized 1-arg 64-bit load helper for constant offset `k`, or nil.
[[nodiscard]] AlVal xa_be_wasm_ld64_off_stub(auto k) {
  if (k == int64_t{0}) {
    return "__wasm_ld64";
  } else if (k == int64_t{-5}) {
    return "__wasm_ld64_m5";
  } else if (k == int64_t{3}) {
    return "__wasm_ld64_3";
  } else if (k == int64_t{6}) {
    return "__wasm_ld64_6";
  } else if (k == int64_t{7}) {
    return "__wasm_ld64_7";
  } else if (k == int64_t{8}) {
    return "__wasm_ld64_8";
  } else if (k == int64_t{11}) {
    return "__wasm_ld64_11";
  } else if (k == int64_t{14}) {
    return "__wasm_ld64_14";
  } else if (k == int64_t{15}) {
    return "__wasm_ld64_15";
  } else if (k == int64_t{16}) {
    return "__wasm_ld64_16";
  } else if (k == int64_t{19}) {
    return "__wasm_ld64_19";
  } else if (k == int64_t{24}) {
    return "__wasm_ld64_24";
  } else if (k == int64_t{27}) {
    return "__wasm_ld64_27";
  } else {
    return nullptr;
  }
}

/// Name of the specialized 2-arg 64-bit store helper for constant offset `k`, or nil.
[[nodiscard]] AlVal xa_be_wasm_st64_off_stub(auto k) {
  if (k == int64_t{0}) {
    return "__wasm_st64";
  } else if (k == int64_t{8}) {
    return "__wasm_st64_8";
  } else if (k == int64_t{16}) {
    return "__wasm_st64_16";
  } else if (k == int64_t{24}) {
    return "__wasm_st64_24";
  } else if (k == int64_t{32}) {
    return "__wasm_st64_32";
  } else {
    return nullptr;
  }
}

/// Lower l.load family: (type T) base off. Outlines 64-bit and i8 loads to low-index helpers.
[[nodiscard]] AlVal xa_be_wasm_emit_load(auto ins, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto ty = xa_be_wasm_imm_type(args);
  const auto rest = al_if(al_is_null(ty), [&]() { return args; }, [&]() { return al_tail(args); });
  const auto d = al_head(xa_air_inst_dsts(ins));
  const auto mty = al_if(al_is_null(ty), [&]() { return xa_be_wasm_tyname(xa_air_v_dst_type(d)); }, [&]() { return ty; });
  const auto off = al_if(al_is_pair(al_tail(rest)), [&]() { return al_nth(int64_t{1}, rest); }, [&]() { return al_list(al_sym("imm-i"), int64_t{0}); });
  const auto ld_info = xa_be_wasm_fn_info("__wasm_ld64_o", mc);
  const auto ld8_info = xa_be_wasm_fn_info("__wasm_ld8_o", mc);
  const auto chk_p = (!(al_is_null(xa_be_wasm_fn_info("__wasm_chk8", mc))));
  if ((!al_is_null(ld_info)) &&
    (xa_be_wasm_mem_vt(mty) == int64_t{126}) &&
    (xa_be_wasm_mem_width(mty) == int64_t{8})) {
    const auto spec = al_if(al_eq(xa_air_v_op_tag(off), al_sym("imm-i")), [&]() { return xa_be_wasm_ld64_off_stub(xa_air_v_op_arg1(off)); }, [&]() { return nullptr; });
    const auto r0 = xa_be_wasm_op(al_nth(int64_t{0}, rest), int64_t{126}, nullptr, fx, mc, acc);
    if (!al_is_null(spec)) {
      return al_cons(xa_be_wasm_set(
        xa_air_v_dst_name(d),
        int64_t{126},
        fx,
        xa_obj_wasm_call(xa_be_wasm_fidx(spec, al_tail(r0)), al_head(r0))
      ), al_tail(r0));
    } else {
      const auto r1 = xa_be_wasm_op(off, int64_t{126}, nullptr, fx, al_tail(r0), al_head(r0));
      return al_cons(xa_be_wasm_set(
        xa_air_v_dst_name(d),
        int64_t{126},
        fx,
        xa_obj_wasm_call(al_nth(int64_t{0}, ld_info), al_head(r1))
      ), al_tail(r1));
    }
  } else if ((!al_is_null(ld8_info)) && al_equal(mty, "i8")) {
    const auto r0 = xa_be_wasm_op(al_nth(int64_t{0}, rest), int64_t{126}, nullptr, fx, mc, acc);
    if (al_eq(xa_air_v_op_tag(off), al_sym("imm-i")) && (xa_air_v_op_arg1(off) == int64_t{0})) {
      return al_cons(xa_be_wasm_set(
        xa_air_v_dst_name(d),
        int64_t{126},
        fx,
        xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_ld8", al_tail(r0)), al_head(r0))
      ), al_tail(r0));
    } else {
      const auto r1 = xa_be_wasm_op(off, int64_t{126}, nullptr, fx, al_tail(r0), al_head(r0));
      return al_cons(xa_be_wasm_set(
        xa_air_v_dst_name(d),
        int64_t{126},
        fx,
        xa_obj_wasm_call(al_nth(int64_t{0}, ld8_info), al_head(r1))
      ), al_tail(r1));
    }
  } else if ((!(al_is_null(xa_be_wasm_fn_info("__wasm_ld32_o", mc)))) && al_equal(mty, "i32")) {
    const auto r0 = xa_be_wasm_op(al_nth(int64_t{0}, rest), int64_t{126}, nullptr, fx, mc, acc);
    if (al_eq(xa_air_v_op_tag(off), al_sym("imm-i")) && (xa_air_v_op_arg1(off) == int64_t{0})) {
      return al_cons(xa_be_wasm_set(
        xa_air_v_dst_name(d),
        int64_t{126},
        fx,
        xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_ld32", al_tail(r0)), al_head(r0))
      ), al_tail(r0));
    } else {
      const auto r1 = xa_be_wasm_op(off, int64_t{126}, nullptr, fx, al_tail(r0), al_head(r0));
      return al_cons(xa_be_wasm_set(
        xa_air_v_dst_name(d),
        int64_t{126},
        fx,
        xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_ld32_o", al_tail(r1)), al_head(r1))
      ), al_tail(r1));
    }
  } else if (al_truthy(chk_p)) {
    const auto r = xa_be_wasm_addr(al_nth(int64_t{0}, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc);
    return al_cons(xa_be_wasm_set(
      xa_air_v_dst_name(d),
      xa_be_wasm_mem_vt(mty),
      fx,
      xa_be_wasm_load_ty(mty, al_head(r))
    ), al_tail(r));
  } else {
    const auto r = xa_be_wasm_addr_b(al_nth(int64_t{0}, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc);
    return al_cons(xa_be_wasm_set(
      xa_air_v_dst_name(d),
      xa_be_wasm_mem_vt(mty),
      fx,
      xa_be_wasm_load_ty_o(mty, xa_be_wasm_moff(off), al_head(r))
    ), al_tail(r));
  }
}

/// Lower l.store family: (type T) base off val. Outlines 64-bit and i8 stores to low-index helpers.
[[nodiscard]] AlVal xa_be_wasm_emit_store(auto ins, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto ty = xa_be_wasm_imm_type(args);
  const auto rest = al_if(al_is_null(ty), [&]() { return args; }, [&]() { return al_tail(args); });
  const auto off = al_nth(int64_t{1}, rest);
  const auto vop = al_nth(int64_t{2}, rest);
  const auto mty = al_if(al_is_null(ty), [&]() { return xa_be_wasm_opty(vop, fx); }, [&]() { return ty; });
  const auto st_info = xa_be_wasm_fn_info("__wasm_st64_o", mc);
  const auto st8_info = xa_be_wasm_fn_info("__wasm_st8_o", mc);
  const auto chk_p = (!(al_is_null(xa_be_wasm_fn_info("__wasm_chk8", mc))));
  if ((!al_is_null(st_info)) &&
    (xa_be_wasm_mem_vt(mty) == int64_t{126}) &&
    (xa_be_wasm_mem_width(mty) == int64_t{8})) {
    const auto spec = al_if(al_eq(xa_air_v_op_tag(off), al_sym("imm-i")), [&]() { return xa_be_wasm_st64_off_stub(xa_air_v_op_arg1(off)); }, [&]() { return nullptr; });
    const auto r0 = xa_be_wasm_op(al_nth(int64_t{0}, rest), int64_t{126}, nullptr, fx, mc, acc);
    if (!al_is_null(spec)) {
      const auto r1 = xa_be_wasm_op(vop, int64_t{126}, nullptr, fx, al_tail(r0), al_head(r0));
      return al_cons(xa_obj_wasm_call(xa_be_wasm_fidx(spec, al_tail(r1)), al_head(r1)), al_tail(r1));
    } else {
      const auto r1 = xa_be_wasm_op(off, int64_t{126}, nullptr, fx, al_tail(r0), al_head(r0));
      const auto r2 = xa_be_wasm_op(vop, int64_t{126}, nullptr, fx, al_tail(r1), al_head(r1));
      return al_cons(xa_obj_wasm_call(al_nth(int64_t{0}, st_info), al_head(r2)), al_tail(r2));
    }
  } else if ((!al_is_null(st8_info)) && al_equal(mty, "i8")) {
    const auto r0 = xa_be_wasm_op(al_nth(int64_t{0}, rest), int64_t{126}, nullptr, fx, mc, acc);
    if (al_eq(xa_air_v_op_tag(off), al_sym("imm-i")) && (xa_air_v_op_arg1(off) == int64_t{0})) {
      const auto r1 = xa_be_wasm_op(vop, int64_t{126}, nullptr, fx, al_tail(r0), al_head(r0));
      return al_cons(xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_st8", al_tail(r1)), al_head(r1)), al_tail(r1));
    } else {
      const auto r1 = xa_be_wasm_op(off, int64_t{126}, nullptr, fx, al_tail(r0), al_head(r0));
      const auto r2 = xa_be_wasm_op(vop, int64_t{126}, nullptr, fx, al_tail(r1), al_head(r1));
      return al_cons(xa_obj_wasm_call(al_nth(int64_t{0}, st8_info), al_head(r2)), al_tail(r2));
    }
  } else if ((!(al_is_null(xa_be_wasm_fn_info("__wasm_st32_o", mc)))) && al_equal(mty, "i32")) {
    const auto r0 = xa_be_wasm_op(al_nth(int64_t{0}, rest), int64_t{126}, nullptr, fx, mc, acc);
    if (al_eq(xa_air_v_op_tag(off), al_sym("imm-i")) && (xa_air_v_op_arg1(off) == int64_t{0})) {
      const auto r1 = xa_be_wasm_op(vop, int64_t{126}, nullptr, fx, al_tail(r0), al_head(r0));
      return al_cons(xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_st32", al_tail(r1)), al_head(r1)), al_tail(r1));
    } else {
      const auto r1 = xa_be_wasm_op(off, int64_t{126}, nullptr, fx, al_tail(r0), al_head(r0));
      const auto r2 = xa_be_wasm_op(vop, int64_t{126}, nullptr, fx, al_tail(r1), al_head(r1));
      return al_cons(xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_st32_o", al_tail(r2)), al_head(r2)), al_tail(r2));
    }
  } else if (al_truthy(chk_p)) {
    const auto r0 = xa_be_wasm_addr(al_nth(int64_t{0}, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc);
    const auto r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), nullptr, fx, al_tail(r0), al_head(r0));
    return al_cons(xa_be_wasm_store_ty(mty, al_head(r1)), al_tail(r1));
  } else {
    const auto r0 = xa_be_wasm_addr_b(al_nth(int64_t{0}, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc);
    const auto r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), nullptr, fx, al_tail(r0), al_head(r0));
    return al_cons(xa_be_wasm_store_ty_o(mty, xa_be_wasm_moff(off), al_head(r1)), al_tail(r1));
  }
}

/// Lower l.loadx: (type T) base idx scale off (delegates to outlined `x8`/`x4` stubs when available).
[[nodiscard]] AlVal xa_be_wasm_emit_loadx(auto ins, auto fx, auto mc, auto acc) {
  return xa_be_wasm_emit_loadx_diet(ins, fx, mc, acc);
}

/// Lower l.storex: (type T) base idx scale off val (delegates to outlined `x8`/`x4` stubs when available).
[[nodiscard]] AlVal xa_be_wasm_emit_storex(auto ins, auto fx, auto mc, auto acc) {
  return xa_be_wasm_emit_storex_diet(ins, fx, mc, acc);
}

/// Lower l.store.wb obj off v: single `rt_rem_slot` call (performs the store and records 2-gen/arena barriers).
[[nodiscard]] AlVal xa_be_wasm_emit_store_wb(auto ins, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto obj = al_nth(int64_t{0}, args);
  const auto off = al_nth(int64_t{1}, args);
  const auto v = al_nth(int64_t{2}, args);
  const auto r0 = xa_be_wasm_op(obj, int64_t{126}, nullptr, fx, mc, acc);
  const auto r1 = [&]() -> AlVal {
    if (al_eq(xa_air_v_op_tag(off), al_sym("imm-i")) && (xa_air_v_op_arg1(off) == int64_t{0})) {
      return r0;
    } else {
      const auto ro = xa_be_wasm_op(off, int64_t{126}, nullptr, fx, al_tail(r0), al_head(r0));
      return al_cons(al_cons(int64_t{124}, al_head(ro)), al_tail(ro));
    }
  }();
  const auto r2 = xa_be_wasm_op(v, int64_t{126}, nullptr, fx, al_tail(r1), al_head(r1));
  return al_cons(xa_obj_wasm_call(
    al_nth(int64_t{0}, xa_be_wasm_fn_info("rt_rem_slot", al_tail(r2))),
    al_head(r2)
  ), al_tail(r2));
}

/// Push the i32 address of a TC slot (+ optional index*8, bounds-checked when dynamic).
[[nodiscard]] AlVal xa_be_wasm_tc_addr(auto sname, auto idx, auto fx, auto mc, auto acc) {
  const auto sinfo = xa_air_tc_slot_info(sname);
  (void)([&]() -> AlVal {
    if (al_is_null(sinfo)) {
      throw std::runtime_error(al_str(al_cat("unsupported on wasm32: unknown TC slot ", al_str(sname))));
    } else {
      return true;
    }
  }());
  const auto off = (xa_be_wasm_tc_base() + al_nth(int64_t{0}, sinfo));
  if (al_is_null(idx)) {
    return al_cons(xa_obj_wasm_i32_const(off, acc), mc);
  } else if (al_eq(xa_air_v_op_tag(idx), al_sym("imm-i"))) {
    return al_cons(xa_obj_wasm_i32_const((off + (int64_t{8} * xa_air_v_op_arg1(idx))), acc), mc);
  } else {
    const auto r = xa_be_wasm_op(idx, int64_t{126}, nullptr, fx, mc, xa_obj_wasm_i64_const(off, acc));
    return al_cons(xa_be_wasm_chk_addr(
      int64_t{8},
      fx,
      al_tail(r),
      al_cons(int64_t{124}, al_cons(int64_t{134}, xa_obj_wasm_i64_const(int64_t{3}, al_head(r))))
    ), al_tail(r));
  }
}

/// Lower l.tc.load: [(type T)] slot [idx] (folds fixed `base` = 4096 and Wasm32 `sandbox` = 0).
[[nodiscard]] AlVal xa_be_wasm_emit_tc_load(auto ins, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto ty = xa_be_wasm_imm_type(args);
  const auto rem = al_if(al_is_null(ty), [&]() { return args; }, [&]() { return al_tail(args); });
  const auto d = al_head(xa_air_inst_dsts(ins));
  const auto sn = xa_air_v_tc_slot_name(al_head(rem));
  const auto has_idx = al_is_pair(al_tail(rem));
  const auto mty = (al_truthy(xa_air_v_float_type_p(xa_air_v_dst_type(d))) ? "f64" : "i64");
  if ((!al_truthy(has_idx)) && al_equal(sn, "base")) {
    return al_cons(xa_be_wasm_set(
      xa_air_v_dst_name(d),
      int64_t{126},
      fx,
      xa_obj_wasm_i64_const(xa_be_wasm_tc_base(), acc)
    ), mc);
  } else if ((!al_truthy(has_idx)) && al_equal(sn, "sandbox")) {
    return al_cons(xa_be_wasm_set(
      xa_air_v_dst_name(d),
      int64_t{126},
      fx,
      xa_obj_wasm_i64_const(int64_t{0}, acc)
    ), mc);
  } else {
    const auto r = xa_be_wasm_tc_addr(
      sn,
      al_if(al_truthy(has_idx), [&]() { return al_nth(int64_t{1}, rem); }, [&]() { return nullptr; }),
      fx,
      mc,
      acc
    );
    return al_cons(xa_be_wasm_set(
      xa_air_v_dst_name(d),
      xa_be_wasm_mem_vt(mty),
      fx,
      xa_be_wasm_load_ty(mty, al_head(r))
    ), al_tail(r));
  }
}

/// Lower l.tc.store: [(type T)] slot [idx] value.
[[nodiscard]] AlVal xa_be_wasm_emit_tc_store(auto ins, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto ty = xa_be_wasm_imm_type(args);
  const auto rem = al_if(al_is_null(ty), [&]() { return args; }, [&]() { return al_tail(args); });
  const auto n = xa_list_len(rem);
  const auto mty0 = al_if(al_is_null(ty), [&]() { return "i64"; }, [&]() { return ty; });
  const auto mty = (al_equal(mty0, "f64") ? "f64" : "i64");
  const auto r0 = xa_be_wasm_tc_addr(
    xa_air_v_tc_slot_name(al_head(rem)),
    al_if((n == int64_t{3}), [&]() { return al_nth(int64_t{1}, rem); }, [&]() { return nullptr; }),
    fx,
    mc,
    acc
  );
  const auto r1 = xa_be_wasm_op(
    al_nth(al_fx_sub(n, int64_t{1}), rem),
    xa_be_wasm_mem_vt(mty),
    nullptr,
    fx,
    al_tail(r0),
    al_head(r0)
  );
  return al_cons(xa_be_wasm_store_ty(mty, al_head(r1)), al_tail(r1));
}

/// Lower l.memcpy dst src n / l.memset dst byte n: calls outlined `__wasm_memcpy`/`__wasm_memset` when present.
[[nodiscard]] AlVal xa_be_wasm_emit_mem_bulk(auto ins, auto copy_p, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto sinfo = xa_be_wasm_fn_info((al_truthy(copy_p) ? "__wasm_memcpy" : "__wasm_memset"), mc);
  if (!al_is_null(sinfo)) {
    const auto r0 = xa_be_wasm_op(al_nth(int64_t{0}, args), int64_t{126}, nullptr, fx, mc, acc);
    const auto r1 = xa_be_wasm_op(
      al_nth(int64_t{1}, args),
      (al_truthy(copy_p) ? int64_t{126} : int64_t{127}),
      nullptr,
      fx,
      al_tail(r0),
      al_head(r0)
    );
    const auto r2 = xa_be_wasm_op(
      al_nth(int64_t{2}, args),
      int64_t{126},
      nullptr,
      fx,
      al_tail(r1),
      al_head(r1)
    );
    return al_cons(xa_obj_wasm_call(al_nth(int64_t{0}, sinfo), al_head(r2)), al_tail(r2));
  } else {
    const auto tc = al_get(fx, "tc");
    const auto r0 = xa_be_wasm_op(al_nth(int64_t{2}, args), int64_t{126}, nullptr, fx, mc, acc);
    const auto a0 = xa_be_wasm_asm(
      al_head(r0),
      ltee(tc),
      i64(int64_t{0}),
      op(int64_t{85}),
      if_(int64_t{64}),
      lget(tc),
      gget(xa_be_wasm_g_memlim()),
      op(int64_t{86}),
      xa_be_wasm_oob_br()
    );
    const auto r1 = xa_be_wasm_op(al_nth(int64_t{0}, args), int64_t{126}, nullptr, fx, al_tail(r0), a0);
    const auto a1 = xa_be_wasm_chk_range(
      tc,
      fx,
      al_tail(r1),
      xa_be_wasm_chk_addr(
        int64_t{1},
        fx,
        al_tail(r1),
        xa_obj_wasm_local_tee(al_get(fx, "ta"), al_head(r1))
      )
    );
    const auto r2 = [&]() -> AlVal {
      if (al_truthy(copy_p)) {
        const auto r = xa_be_wasm_op(al_nth(int64_t{1}, args), int64_t{126}, nullptr, fx, al_tail(r1), a1);
        return al_cons(xa_be_wasm_chk_range(
          tc,
          fx,
          al_tail(r),
          xa_be_wasm_chk_addr(
            int64_t{1},
            fx,
            al_tail(r),
            xa_obj_wasm_local_tee(al_get(fx, "ta"), al_head(r))
          )
        ), al_tail(r));
      } else {
        return xa_be_wasm_op(al_nth(int64_t{1}, args), int64_t{127}, nullptr, fx, al_tail(r1), a1);
      }
    }();
    const auto a3 = xa_be_wasm_asm(al_head(r2), lget(tc), op(int64_t{167}));
    const auto a4 = al_if(al_truthy(copy_p), [&]() { return xa_obj_wasm_memory_copy(a3); }, [&]() { return xa_obj_wasm_memory_fill(a3); });
    return al_cons(xa_obj_wasm_end(a4), al_tail(r2));
  }
}

/// Lower l.cas / l.xadd / l.xchg as plain read-modify-write (wasm32 modules are single-threaded).
[[nodiscard]] AlVal xa_be_wasm_emit_atomic(auto ins, auto kind, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto ty = xa_be_wasm_imm_type(args);
  const auto rem = al_if(al_is_null(ty), [&]() { return args; }, [&]() { return al_tail(args); });
  const auto dsts = xa_air_inst_dsts(ins);
  const auto mty = al_if(al_is_null(ty), [&]() { return xa_be_wasm_tyname(xa_air_v_dst_type(al_head(dsts))); }, [&]() { return ty; });
  const auto mvt = xa_be_wasm_mem_vt(mty);
  const auto ta = al_get(fx, "ta");
  const auto ti = al_get(fx, "ti");
  const auto tb = al_get(fx, "tb");
  const auto r0 = xa_be_wasm_addr(
    al_nth(int64_t{0}, rem),
    al_nth(int64_t{1}, rem),
    xa_be_wasm_mem_width(mty),
    fx,
    mc,
    acc
  );
  const auto a0 = xa_obj_wasm_local_set(ti, al_head(r0));
  const auto old_a = xa_be_wasm_load_ty(mty, xa_obj_wasm_local_get(ti, a0));
  const auto a1 = xa_obj_wasm_local_set(tb, xa_be_wasm_conv(mvt, int64_t{126}, old_a));
  if (al_equal(kind, "cas")) {
    const auto r1 = xa_be_wasm_op(
      al_nth(int64_t{2}, rem),
      int64_t{126},
      nullptr,
      fx,
      al_tail(r0),
      xa_obj_wasm_local_get(tb, a1)
    );
    const auto a2 = [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = xa_be_wasm_wrap(mty, al_head(r1));
      [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_op(int64_t{81}, _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_local_tee(al_get(fx, "ti2"), _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_if(int64_t{64}, _x_th_3);
      return xa_obj_wasm_local_get(ti, _x_th_4);
    }();
    const auto r2 = xa_be_wasm_op(al_nth(int64_t{3}, rem), mvt, nullptr, fx, al_tail(r1), a2);
    const auto a3 = [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = al_head(r2);
      [[maybe_unused]] const auto _x_th_2 = xa_be_wasm_store_ty(mty, _x_th_1);
      return xa_obj_wasm_end(_x_th_2);
    }();
    const auto a4 = [&]() -> AlVal {
      if (al_is_pair(dsts)) {
        return xa_be_wasm_set(
          xa_air_v_dst_name(al_head(dsts)),
          int64_t{126},
          fx,
          xa_obj_wasm_local_get(tb, a3)
        );
      } else {
        return a3;
      }
    }();
    const auto a5 = [&]() -> AlVal {
      if (xa_list_len(dsts) >= int64_t{2}) {
        return xa_be_wasm_set(
          xa_air_v_dst_name(al_nth(int64_t{1}, dsts)),
          int64_t{127},
          fx,
          xa_obj_wasm_local_get(al_get(fx, "ti2"), a4)
        );
      } else {
        return a4;
      }
    }();
    return al_cons(a5, al_tail(r2));
  } else {
    const auto a2 = xa_obj_wasm_local_get(ti, a1);
    const auto r1 = xa_be_wasm_op(
      al_nth(int64_t{2}, rem),
      int64_t{126},
      nullptr,
      fx,
      al_tail(r0),
      al_if(al_equal(kind, "xadd"), [&]() { return xa_obj_wasm_local_get(tb, a2); }, [&]() { return a2; })
    );
    const auto a3 = al_if(al_equal(kind, "xadd"), [&]() { return al_cons(int64_t{124}, al_head(r1)); }, [&]() { return al_head(r1); });
    const auto a4 = xa_be_wasm_store_ty(mty, xa_be_wasm_conv(int64_t{126}, mvt, a3));
    const auto a5 = [&]() -> AlVal {
      if (al_is_pair(dsts)) {
        return xa_be_wasm_set(
          xa_air_v_dst_name(al_head(dsts)),
          int64_t{126},
          fx,
          xa_obj_wasm_local_get(tb, a4)
        );
      } else {
        return a4;
      }
    }();
    return al_cons(a5, al_tail(r1));
  }
}

/// Syscall names emulated by `rt_wasm_sys_<name>` routines.
[[nodiscard]] AlVal xa_be_wasm_sys_routine_p(auto nm) {
  return (al_equal(nm, "mmap") ||
    al_equal(nm, "munmap") ||
    al_equal(nm, "write") ||
    al_equal(nm, "read") ||
    al_equal(nm, "exit_group") ||
    al_equal(nm, "exit") ||
    al_equal(nm, "clock_gettime"));
}

/// Model the few portable runtime probes with defined single-instance behavior.
[[nodiscard]] AlVal xa_be_wasm_sys_const(auto nm) {
  return xa_be_wasm_str_case(
    nm,
    ("futex"("sched_yield", "nanosleep", "madvise", "mprotect", "rt_sigaction", "rt_sigprocmask", "sigaltstack", "close", "fsync", "membarrier", "set_robust_list", "munlock", "mlock", "getuid", "geteuid", "getgid", "getegid"))(int64_t{0}),
    ("getpid"("gettid", "getppid"))(int64_t{1}),
    else_(nullptr)
  );
}

/// Format a user-facing diagnostic for an unsupported syscall on wasm32.
[[nodiscard]] AlVal xa_be_wasm_unsup_sys_msg(auto nm, auto wasi) {
  if (al_equal(nm, "openat") ||
    al_equal(nm, "open") ||
    al_equal(nm, "statx") ||
    al_equal(nm, "newfstatat") ||
    al_equal(nm, "fstat") ||
    al_equal(nm, "stat") ||
    al_equal(nm, "lstat") ||
    al_equal(nm, "unlinkat") ||
    al_equal(nm, "unlink") ||
    al_equal(nm, "mkdirat") ||
    al_equal(nm, "mkdir") ||
    al_equal(nm, "renameat") ||
    al_equal(nm, "rename") ||
    al_equal(nm, "getdents64") ||
    al_equal(nm, "readlinkat") ||
    al_equal(nm, "getcwd") ||
    al_equal(nm, "ftruncate") ||
    al_equal(nm, "fallocate") ||
    al_equal(nm, "lseek")) {
    return al_cat("unsupported on ", (al_truthy(wasi) ? "wasm32-wasi" : "wasm32"), ": filesystem access (", [&]() -> AlVal {
      if (al_equal(nm, "openat")) {
        return "open";
      } else if (al_equal(nm, "statx")) {
        return "stat";
      } else {
        return nm;
      }
    }(), ")");
  } else {
    return al_cat("unsupported on wasm32: syscall ", nm);
  }
}

/// Lower a supported syscall to emulation or a documented probe result.
[[nodiscard]] AlVal xa_be_wasm_emit_sys(auto ins, [[maybe_unused]] auto bi, [[maybe_unused]] auto ii, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto nm = al_string_downcase(al_str(xa_air_v_op_arg1(al_head(args))));
  const auto dsts = xa_air_inst_dsts(ins);
  const auto rnm = al_cat("rt_wasm_sys_", nm);
  if (al_truthy(xa_be_wasm_sys_routine_p(nm)) && (!(al_is_null(xa_be_wasm_fn_info(rnm, mc))))) {
    const auto info = xa_be_wasm_fn_info(rnm, mc);
    const auto np = xa_list_len(al_nth(int64_t{1}, info));
    const auto cargs = xa_be_wasm_take_pad(al_tail(args), np, nullptr);
    const auto r = xa_be_wasm_ops(cargs, xa_be_wasm_info_pvts(info), fx, mc, acc);
    const auto a1 = xa_obj_wasm_call(al_nth(int64_t{0}, info), al_head(r));
    return al_cons(al_if(al_is_pair(dsts), [&]() { return xa_be_wasm_set(xa_air_v_dst_name(al_head(dsts)), int64_t{126}, fx, a1); }, [&]() { return xa_obj_wasm_drop(a1); }), al_tail(r));
  } else {
    const auto v = xa_be_wasm_sys_const(nm);
    if (al_is_null(v)) {
      throw std::runtime_error(al_str(xa_be_wasm_unsup_sys_msg(nm, al_get(mc, "wasi"))));
    } else {
      return al_cons([&]() -> AlVal {
        if (al_is_pair(dsts)) {
          return xa_be_wasm_set(
            xa_air_v_dst_name(al_head(dsts)),
            int64_t{126},
            fx,
            xa_obj_wasm_i64_const(v, acc)
          );
        } else {
          return acc;
        }
      }(), mc);
    }
  }
}

/// Take exactly n operands, padding with (imm-i 0).
[[nodiscard]] AlVal xa_be_wasm_take_pad(auto xs, auto n, auto acc) {
  if (n <= int64_t{0}) {
    return al_reverse(acc);
  } else if (al_is_null(xs)) {
    return xa_be_wasm_take_pad(
      nullptr,
      al_fx_sub(n, int64_t{1}),
      al_cons(al_list(al_sym("imm-i"), int64_t{0}), acc)
    );
  } else {
    return xa_be_wasm_take_pad(al_tail(xs), al_fx_sub(n, int64_t{1}), al_cons(al_head(xs), acc));
  }
}

/// Store nil into every shadow slot not holding a value live across safepoint (bi, ii) (arena-exit scrub).
[[nodiscard]] AlVal xa_be_wasm_scrub(auto live, auto fx, auto acc) {
  return xa_be_wasm_scrub_loop(
    int64_t{0},
    al_get(fx, "N"),
    xa_be_wasm_set_add_list(xa_be_wasm_slot_ids(live, fx, nullptr), AlMap{}),
    fx,
    acc
  );
}

/// Map live names to their slot indices.
[[nodiscard]] AlVal xa_be_wasm_slot_ids(auto names, auto fx, auto acc) {
  if (al_is_null(names)) {
    return acc;
  } else {
    return xa_be_wasm_slot_ids(
      al_tail(names),
      fx,
      al_cons(al_get(al_get(fx, "slots"), al_head(names)), acc)
    );
  }
}

/// Scrub loop over slot indices.
[[nodiscard]] AlVal xa_be_wasm_scrub_loop(auto k, auto n, auto keep, auto fx, auto acc) {
  if (k >= n) {
    return acc;
  } else {
    return xa_be_wasm_scrub_loop(
      al_fx_add(k, int64_t{1}),
      n,
      keep,
      fx,
      [&]() -> AlVal {
        if (!(al_is_null(al_get(keep, k)))) {
          return acc;
        } else {
          [[maybe_unused]] const auto _x_th_1 = acc;
          [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_local_get(al_get(fx, "tsb"), _x_th_1);
          [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_i64_const(int64_t{7}, _x_th_2);
          return xa_obj_wasm_mem(int64_t{55}, int64_t{3}, al_fx_mul(int64_t{8}, k), _x_th_3);
        }
      }()
    );
  }
}

/// Lower h.arena.exit: scrub dead slots, then rt_arena_exit (one value) or rt_arena_exit_mv (staged values).
[[nodiscard]] AlVal xa_be_wasm_emit_arena_exit(auto ins, auto bi, auto ii, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto dsts = xa_air_inst_dsts(ins);
  const auto xs = xa_be_wasm_across(bi, ii, fx);
  const auto a0 = xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx, acc);
  if (xa_list_len(dsts) <= int64_t{1}) {
    const auto r = al_if(al_is_pair(args), [&]() { return xa_be_wasm_op(al_head(args), int64_t{126}, nullptr, fx, mc, a0); }, [&]() { return al_cons(xa_obj_wasm_i64_const(int64_t{7}, a0), mc); });
    const auto a1 = [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = al_head(r);
      [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_local_set(al_get(fx, "ta"), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_be_wasm_scrub(xs, fx, _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_local_get(al_get(fx, "ta"), _x_th_3);
      return xa_obj_wasm_call(al_nth(int64_t{0}, xa_be_wasm_fn_info("rt_arena_exit", mc)), _x_th_4);
    }();
    const auto a2 = al_if(al_is_pair(dsts), [&]() { return xa_be_wasm_set(xa_air_v_dst_name(al_head(dsts)), int64_t{126}, fx, a1); }, [&]() { return xa_obj_wasm_drop(a1); });
    return al_cons(xa_be_wasm_reload(xs, fx, a2), al_tail(r));
  } else {
    const auto r = xa_be_wasm_stage(args, int64_t{0}, fx, mc, a0);
    const auto keep = xa_be_wasm_scrub_keep_stage(xs, xa_list_len(args), fx);
    const auto a1 = [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = al_head(r);
      [[maybe_unused]] const auto _x_th_2 = xa_be_wasm_scrub_loop(int64_t{0}, al_get(fx, "N"), keep, fx, _x_th_1);
      return xa_obj_wasm_call(
        al_nth(int64_t{0}, xa_be_wasm_fn_info("rt_arena_exit_mv", mc)),
        _x_th_2
      );
    }();
    const auto a2 = xa_be_wasm_clear_stage(
      xa_list_len(args),
      fx,
      xa_be_wasm_unstage(dsts, int64_t{0}, fx, a1)
    );
    return al_cons(xa_be_wasm_reload(xs, fx, a2), al_tail(r));
  }
}

/// Keep-set for multi-value arena exit: live slots plus the staged result slots.
[[nodiscard]] AlVal xa_be_wasm_scrub_keep_stage(auto live, auto n, auto fx) {
  return xa_be_wasm_keep_range(
    al_get(fx, "K"),
    n,
    xa_be_wasm_set_add_list(xa_be_wasm_slot_ids(live, fx, nullptr), AlMap{})
  );
}

/// Add slot indices base..base+n-1 to a keep set.
[[nodiscard]] AlVal xa_be_wasm_keep_range(auto base, auto n, auto m) {
  if (n <= int64_t{0}) {
    return m;
  } else {
    return xa_be_wasm_keep_range(
      al_fx_add(base, int64_t{1}),
      al_fx_sub(n, int64_t{1}),
      al_put(m, base, true)
    );
  }
}

/// Move staged stage-slot values back into destinations.
[[nodiscard]] AlVal xa_be_wasm_unstage(auto dsts, auto j, auto fx, auto acc) {
  if (al_is_null(dsts)) {
    return acc;
  } else {
    return xa_be_wasm_unstage(
      al_tail(dsts),
      al_fx_add(j, int64_t{1}),
      fx,
      xa_be_wasm_set(
        xa_air_v_dst_name(al_head(dsts)),
        int64_t{126},
        fx,
        [&]() -> AlVal {
          [[maybe_unused]] const auto _x_th_1 = acc;
          [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_local_get(al_get(fx, "tsb"), _x_th_1);
          return xa_obj_wasm_mem(
            int64_t{41},
            int64_t{3},
            al_fx_mul(int64_t{8}, al_fx_add(al_get(fx, "K"), j)),
            _x_th_2
          );
        }()
      )
    );
  }
}

/// Lower conversion/bit ops with a single operand.
[[nodiscard]] AlVal xa_be_wasm_emit_unary(auto ins, auto op, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto ty = xa_be_wasm_imm_type(args);
  const auto src = al_if(al_is_null(ty), [&]() { return al_head(args); }, [&]() { return al_nth(int64_t{1}, args); });
  const auto d = al_head(xa_air_inst_dsts(ins));
  const auto dn = xa_air_v_dst_name(d);
  const auto dt = xa_be_wasm_tyname(xa_air_v_dst_type(d));
  const auto sty = xa_be_wasm_opty(src, fx);
  return xa_be_wasm_str_case(
    op,
    "l.zext"([&]() -> AlVal {
      if (al_equal(sty, "b1")) {
        const auto r = xa_be_wasm_op(src, int64_t{127}, nullptr, fx, mc, acc);
        return al_cons(xa_be_wasm_set(dn, int64_t{126}, fx, al_cons(int64_t{173}, al_head(r))), al_tail(r));
      } else {
        const auto r = xa_be_wasm_op(src, int64_t{126}, nullptr, fx, mc, acc);
        const auto zm = xa_be_wasm_zmask(sty);
        return al_cons(xa_be_wasm_set(
          dn,
          int64_t{126},
          fx,
          [&]() -> AlVal {
            if (al_is_null(zm)) {
              return al_head(r);
            } else if (zm == int64_t{4294967295LL}) {
              return al_cons(int64_t{173}, al_cons(int64_t{167}, al_head(r)));
            } else {
              return al_cons(int64_t{131}, xa_obj_wasm_i64_const(zm, al_head(r)));
            }
          }()
        ), al_tail(r));
      }
    }()),
    "l.sext"([&]() -> AlVal {
      if (al_equal(sty, "b1")) {
        const auto r = xa_be_wasm_op(
          src,
          int64_t{127},
          nullptr,
          fx,
          mc,
          xa_obj_wasm_i64_const(int64_t{0}, acc)
        );
        return al_cons(xa_be_wasm_set(
          dn,
          int64_t{126},
          fx,
          al_cons(int64_t{125}, al_cons(int64_t{173}, al_head(r)))
        ), al_tail(r));
      } else {
        const auto r = xa_be_wasm_op(src, int64_t{126}, nullptr, fx, mc, acc);
        return al_cons(xa_be_wasm_set(
          dn,
          int64_t{126},
          fx,
          xa_be_wasm_wrap(dt, xa_be_wasm_wrap(sty, al_head(r)))
        ), al_tail(r));
      }
    }()),
    "l.trunc"([&]() -> AlVal {
      if (al_equal(dt, "b1")) {
        const auto r = xa_be_wasm_op(src, int64_t{126}, nullptr, fx, mc, acc);
        return al_cons(xa_be_wasm_set(
          dn,
          int64_t{127},
          fx,
          al_cons(int64_t{113}, xa_obj_wasm_i32_const(int64_t{1}, al_cons(int64_t{167}, al_head(r))))
        ), al_tail(r));
      } else {
        const auto r = xa_be_wasm_op(src, int64_t{126}, nullptr, fx, mc, acc);
        return al_cons(xa_be_wasm_set(dn, int64_t{126}, fx, xa_be_wasm_wrap(dt, al_head(r))), al_tail(r));
      }
    }()),
    "l.bitcast"([&]() -> AlVal {
      const auto svt = xa_be_wasm_vt(sty);
      const auto dvt = xa_be_wasm_vt(dt);
      if (al_eq(xa_air_v_op_tag(src), al_sym("imm-i")) && (dvt == int64_t{124})) {
        return al_cons(xa_be_wasm_set(
          dn,
          int64_t{124},
          fx,
          xa_obj_wasm_f64_const_bits(xa_air_v_op_arg1(src), acc)
        ), mc);
      } else if (al_eq(xa_air_v_op_tag(src), al_sym("imm-i")) && (dvt == int64_t{125})) {
        return al_cons(xa_be_wasm_set(
          dn,
          int64_t{125},
          fx,
          xa_obj_wasm_f32_const_bits(xa_air_v_op_arg1(src), acc)
        ), mc);
      } else {
        const auto r = xa_be_wasm_op(src, svt, nullptr, fx, mc, acc);
        const auto a1 = [&]() -> AlVal {
          if ((svt == int64_t{125}) && (dvt == int64_t{126})) {
            return al_cons(int64_t{172}, al_cons(int64_t{188}, al_head(r)));
          } else if ((svt == int64_t{126}) && (dvt == int64_t{125})) {
            return al_cons(int64_t{190}, al_cons(int64_t{167}, al_head(r)));
          } else {
            return xa_be_wasm_conv(svt, dvt, al_head(r));
          }
        }();
        const auto a2 = al_if(((dvt == int64_t{126}) && al_equal(dt, "i32") && (!(svt == int64_t{125}))), [&]() { return al_cons(int64_t{196}, a1); }, [&]() { return a1; });
        return al_cons(xa_be_wasm_set(dn, dvt, fx, a2), al_tail(r));
      }
    }()),
    "l.not"([&]() -> AlVal {
      if (al_equal(dt, "b1")) {
        const auto r = xa_be_wasm_op(src, int64_t{127}, nullptr, fx, mc, acc);
        return al_cons(xa_be_wasm_set(dn, int64_t{127}, fx, al_cons(int64_t{69}, al_head(r))), al_tail(r));
      } else {
        const auto r = xa_be_wasm_op(src, int64_t{126}, nullptr, fx, mc, acc);
        return al_cons(xa_be_wasm_set(
          dn,
          int64_t{126},
          fx,
          xa_be_wasm_wrap(
            dt,
            al_cons(int64_t{133}, xa_obj_wasm_i64_const(int64_t{-1}, al_head(r)))
          )
        ), al_tail(r));
      }
    }()),
    "l.neg"([&]() -> AlVal {
      const auto r = xa_be_wasm_op(
        src,
        int64_t{126},
        nullptr,
        fx,
        mc,
        xa_obj_wasm_i64_const(int64_t{0}, acc)
      );
      return al_cons(xa_be_wasm_set(
        dn,
        int64_t{126},
        fx,
        xa_be_wasm_wrap(dt, al_cons(int64_t{125}, al_head(r)))
      ), al_tail(r));
    }()),
    "l.clz"([&]() -> AlVal {
      const auto r = xa_be_wasm_op(src, int64_t{126}, nullptr, fx, mc, acc);
      return al_cons(xa_be_wasm_set(dn, int64_t{126}, fx, al_cons(int64_t{121}, al_head(r))), al_tail(r));
    }()),
    "l.ctz"([&]() -> AlVal {
      const auto r = xa_be_wasm_op(src, int64_t{126}, nullptr, fx, mc, acc);
      return al_cons(xa_be_wasm_set(dn, int64_t{126}, fx, al_cons(int64_t{122}, al_head(r))), al_tail(r));
    }()),
    "l.popcnt"([&]() -> AlVal {
      const auto r = xa_be_wasm_op(src, int64_t{126}, nullptr, fx, mc, acc);
      const auto zm = xa_be_wasm_zmask(dt);
      const auto a1 = al_if(al_is_null(zm), [&]() { return al_head(r); }, [&]() { return al_cons(int64_t{131}, xa_obj_wasm_i64_const(zm, al_head(r))); });
      return al_cons(xa_be_wasm_set(dn, int64_t{126}, fx, al_cons(int64_t{123}, a1)), al_tail(r));
    }()),
    "l.bswap"([&]() -> AlVal {
      const auto r = xa_be_wasm_op(src, int64_t{126}, nullptr, fx, mc, acc);
      const auto a1 = xa_obj_wasm_call(
        al_nth(int64_t{0}, xa_be_wasm_fn_info("rt_wasm_bswap64", mc)),
        al_head(r)
      );
      const auto a2 = xa_be_wasm_str_case(
        dt,
        "i8"(al_cons(int64_t{194}, al_head(r))),
        "i16"(al_cons(int64_t{195}, al_cons(int64_t{135}, xa_obj_wasm_i64_const(int64_t{48}, a1)))),
        "i32"(al_cons(int64_t{196}, al_cons(int64_t{135}, xa_obj_wasm_i64_const(int64_t{32}, a1)))),
        else_(a1)
      );
      return al_cons(xa_be_wasm_set(dn, int64_t{126}, fx, a2), al_tail(r));
    }()),
    "l.fsqrt"([&]() -> AlVal {
      const auto f32p = al_equal(dt, "f32");
      const auto r = xa_be_wasm_op(
        src,
        (al_truthy(f32p) ? int64_t{125} : int64_t{124}),
        nullptr,
        fx,
        mc,
        acc
      );
      return al_cons(xa_be_wasm_set(
        dn,
        (al_truthy(f32p) ? int64_t{125} : int64_t{124}),
        fx,
        al_cons((al_truthy(f32p) ? int64_t{145} : int64_t{159}), al_head(r))
      ), al_tail(r));
    }()),
    "l.cvt.i64.f64"([&]() -> AlVal {
      const auto sinfo = xa_be_wasm_fn_info("__wasm_f64_to_i64", mc);
      const auto r = xa_be_wasm_op(src, int64_t{124}, nullptr, fx, mc, acc);
      if (!al_is_null(sinfo)) {
        return al_cons(xa_be_wasm_set(
          dn,
          int64_t{126},
          fx,
          xa_obj_wasm_call(al_nth(int64_t{0}, sinfo), al_head(r))
        ), al_tail(r));
      } else {
        const auto tf = al_get(fx, "tf");
        const auto a1 = xa_be_wasm_asm(
          al_head(r),
          ltee(tf),
          lget(tf),
          op(int64_t{97}),
          lget(tf),
          f64b(int64_t{-4332462841530417152LL}),
          op(int64_t{102}),
          op(int64_t{113}),
          lget(tf),
          f64b(int64_t{4890909195324358656LL}),
          op(int64_t{99}),
          op(int64_t{113}),
          if_(int64_t{126}),
          lget(tf),
          op(int64_t{176}),
          else_(),
          i64(int64_t{-9223372036854775807LL-1}),
          end()
        );
        return al_cons(xa_be_wasm_set(dn, int64_t{126}, fx, a1), al_tail(r));
      }
    }()),
    "l.cvt.f64.i64"([&]() -> AlVal {
      const auto f32p = al_equal(dt, "f32");
      const auto r = xa_be_wasm_op(src, int64_t{126}, nullptr, fx, mc, acc);
      return al_cons(xa_be_wasm_set(
        dn,
        (al_truthy(f32p) ? int64_t{125} : int64_t{124}),
        fx,
        al_cons((al_truthy(f32p) ? int64_t{180} : int64_t{185}), al_head(r))
      ), al_tail(r));
    }()),
    "l.cvt.f32.f64"([&]() -> AlVal {
      const auto r = xa_be_wasm_op(src, int64_t{124}, nullptr, fx, mc, acc);
      return al_cons(xa_be_wasm_set(dn, int64_t{125}, fx, al_cons(int64_t{182}, al_head(r))), al_tail(r));
    }()),
    "l.cvt.f64.f32"([&]() -> AlVal {
      const auto r = xa_be_wasm_op(src, int64_t{125}, nullptr, fx, mc, acc);
      return al_cons(xa_be_wasm_set(dn, int64_t{124}, fx, al_cons(int64_t{187}, al_head(r))), al_tail(r));
    }()),
    else_(al_error(al_cat("unsupported on wasm32: ", op)))
  );
}

/// Lower l.rotr32 x k (32-bit rotate; sign-extended for i32 destinations, zero-extended otherwise).
[[nodiscard]] AlVal xa_be_wasm_emit_rotr32(auto ins, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto d = al_head(xa_air_inst_dsts(ins));
  const auto r0 = xa_be_wasm_op(al_nth(int64_t{0}, args), int64_t{127}, nullptr, fx, mc, acc);
  const auto r1 = xa_be_wasm_op(
    al_nth(int64_t{1}, args),
    int64_t{127},
    nullptr,
    fx,
    al_tail(r0),
    al_head(r0)
  );
  const auto a2 = al_cons((al_equal(xa_be_wasm_tyname(xa_air_v_dst_type(d)), "i32") ? int64_t{172} : int64_t{173}), al_cons(int64_t{120}, al_head(r1)));
  return al_cons(xa_be_wasm_set(xa_air_v_dst_name(d), int64_t{126}, fx, a2), al_tail(r1));
}

/// Lower l.select c a b with numeric wasm `select`.
[[nodiscard]] AlVal xa_be_wasm_emit_select(auto ins, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto d = al_head(xa_air_inst_dsts(ins));
  const auto dn = xa_air_v_dst_name(d);
  const auto vt = xa_be_wasm_lvt(dn, fx);
  const auto r0 = xa_be_wasm_op(al_nth(int64_t{1}, args), vt, nullptr, fx, mc, acc);
  const auto r1 = xa_be_wasm_op(al_nth(int64_t{2}, args), vt, nullptr, fx, al_tail(r0), al_head(r0));
  const auto r2 = xa_be_wasm_op(
    al_nth(int64_t{0}, args),
    int64_t{127},
    nullptr,
    fx,
    al_tail(r1),
    al_head(r1)
  );
  return al_cons(xa_be_wasm_set(dn, vt, fx, xa_obj_wasm_select(al_head(r2))), al_tail(r2));
}

/// Lower l.sym.addr: function symbols become closure-thunk table slots, data symbols their linear address.
[[nodiscard]] AlVal xa_be_wasm_emit_sym_addr(auto ins, auto fx, auto mc, auto acc) {
  const auto lbl = al_str(xa_air_v_op_arg1(al_head(xa_air_inst_args(ins))));
  const auto dn = xa_air_v_dst_name(al_head(xa_air_inst_dsts(ins)));
  const auto fnm = xa_be_wasm_code_lbl_name(lbl, mc);
  if (al_is_null(fnm)) {
    return al_cons(xa_be_wasm_set(dn, int64_t{126}, fx, xa_be_wasm_addr64(lbl, int64_t{0}, acc)), mc);
  } else {
    return al_cons(xa_be_wasm_set(dn, int64_t{126}, fx, al_cons(al_list(al_sym("tslot"), fnm), acc)), mc);
  }
}

/// Lower a call to the named intrinsic with no operands, storing an i64 result into the first destination.
[[nodiscard]] AlVal xa_be_wasm_emit_nullary_call(auto ins, auto nm, auto pre, auto fx, auto mc, auto acc) {
  const auto a1 = xa_obj_wasm_call(
    al_nth(int64_t{0}, xa_be_wasm_fn_info(nm, mc)),
    xa_be_wasm_acc_append(pre, acc)
  );
  const auto dsts = xa_air_inst_dsts(ins);
  return al_cons(al_if(al_is_pair(dsts), [&]() { return xa_be_wasm_set(xa_air_v_dst_name(al_head(dsts)), int64_t{126}, fx, a1); }, [&]() { return xa_obj_wasm_drop(a1); }), mc);
}

/// Main per-instruction AIR-L -> wasm lowering dispatcher (every opcode lowered or rejected explicitly).
[[nodiscard]] AlVal xa_be_wasm_lower_inst(auto ins, auto bi, auto ii, auto fx, auto mc, auto acc) {
  const auto op = al_str(xa_air_inst_op(ins));
  const auto args = xa_air_inst_args(ins);
  const auto dsts = xa_air_inst_dsts(ins);
  const auto d0 = al_if(al_is_pair(dsts), [&]() { return xa_air_v_dst_name(al_head(dsts)); }, [&]() { return nullptr; });
  return xa_be_wasm_str_case(
    op,
    "h.const"([&]() -> AlVal {
      if (!(al_is_null(xa_be_wasm_kconst_of(d0, fx)))) {
        return al_cons(acc, mc);
      } else {
        const auto r = xa_be_wasm_op(al_head(args), xa_be_wasm_lvt(d0, fx), true, fx, mc, acc);
        return al_cons(xa_be_wasm_set(d0, xa_be_wasm_lvt(d0, fx), fx, al_head(r)), al_tail(r));
      }
    }()),
    "l.add"("l.ptr.add")(xa_be_wasm_alu(ins, int64_t{124}, int64_t{106}, fx, mc, acc)),
    "l.sub"(xa_be_wasm_alu(ins, int64_t{125}, int64_t{107}, fx, mc, acc)),
    "l.mul"(xa_be_wasm_alu(ins, int64_t{126}, int64_t{108}, fx, mc, acc)),
    "l.and"(xa_be_wasm_alu(ins, int64_t{131}, int64_t{113}, fx, mc, acc)),
    "l.or"(xa_be_wasm_alu(ins, int64_t{132}, int64_t{114}, fx, mc, acc)),
    "l.xor"(xa_be_wasm_alu(ins, int64_t{133}, int64_t{115}, fx, mc, acc)),
    "l.eq"(xa_be_wasm_cmp(ins, int64_t{81}, int64_t{70}, fx, mc, acc)),
    "l.ne"(xa_be_wasm_cmp(ins, int64_t{82}, int64_t{71}, fx, mc, acc)),
    "l.lt"(xa_be_wasm_cmp(ins, int64_t{83}, int64_t{72}, fx, mc, acc)),
    "l.le"(xa_be_wasm_cmp(ins, int64_t{87}, int64_t{76}, fx, mc, acc)),
    "l.gt"(xa_be_wasm_cmp(ins, int64_t{85}, int64_t{74}, fx, mc, acc)),
    "l.ge"(xa_be_wasm_cmp(ins, int64_t{89}, int64_t{78}, fx, mc, acc)),
    "l.ult"(xa_be_wasm_cmp(ins, int64_t{84}, int64_t{73}, fx, mc, acc)),
    "l.ule"(xa_be_wasm_cmp(ins, int64_t{88}, int64_t{77}, fx, mc, acc)),
    "l.ugt"(xa_be_wasm_cmp(ins, int64_t{86}, int64_t{75}, fx, mc, acc)),
    "l.uge"(xa_be_wasm_cmp(ins, int64_t{90}, int64_t{79}, fx, mc, acc)),
    "l.shl"(xa_be_wasm_shift(ins, "shl", fx, mc, acc)),
    "l.shr"(xa_be_wasm_shift(ins, "shr", fx, mc, acc)),
    "l.sar"(xa_be_wasm_shift(ins, "sar", fx, mc, acc)),
    "l.add.ovf"(xa_be_wasm_ovf(ins, "add", fx, mc, acc)),
    "l.sub.ovf"(xa_be_wasm_ovf(ins, "sub", fx, mc, acc)),
    "l.mul.ovf"(xa_be_wasm_mul_ovf(ins, fx, mc, acc)),
    "l.add.c"(xa_be_wasm_ovf(ins, "addc", fx, mc, acc)),
    "l.sub.c"(xa_be_wasm_ovf(ins, "subc", fx, mc, acc)),
    "l.sdiv"(xa_be_wasm_divrem(ins, "sdiv", fx, mc, acc)),
    "l.udiv"(xa_be_wasm_divrem(ins, "udiv", fx, mc, acc)),
    "l.srem"(xa_be_wasm_divrem(ins, "srem", fx, mc, acc)),
    "l.urem"(xa_be_wasm_divrem(ins, "urem", fx, mc, acc)),
    "l.mulh"("l.umulh")([&]() -> AlVal {
      const auto r = xa_be_wasm_op2(args, int64_t{126}, fx, mc, acc);
      return al_cons(xa_be_wasm_set(
        d0,
        int64_t{126},
        fx,
        xa_obj_wasm_call(
          al_nth(int64_t{0}, xa_be_wasm_fn_info((al_equal(op, "l.mulh") ? "rt_wasm_mulh" : "rt_wasm_umulh"), mc)),
          al_head(r)
        )
      ), al_tail(r));
    }()),
    "l.select"(xa_be_wasm_emit_select(ins, fx, mc, acc)),
    ("l.val.bits"("l.ptr.to.i64", "l.i64.to.ptr", "l.val.from.i64", "h.refine"))(xa_be_wasm_move(ins, fx, mc, acc)),
    "l.fix.word"([&]() -> AlVal {
      if (!(al_is_null(xa_air_v_get_attr(xa_air_inst_attrs(ins), "tag0")))) {
        return xa_be_wasm_move(ins, fx, mc, acc);
      } else {
        const auto r = xa_be_wasm_op(al_head(args), int64_t{126}, nullptr, fx, mc, acc);
        return al_cons(xa_be_wasm_set(
          d0,
          int64_t{126},
          fx,
          al_cons(int64_t{131}, xa_obj_wasm_i64_const(int64_t{-8}, al_head(r)))
        ), al_tail(r));
      }
    }()),
    "l.tag"([&]() -> AlVal {
      const auto r = xa_be_wasm_op(al_head(args), int64_t{126}, nullptr, fx, mc, acc);
      return al_cons(xa_be_wasm_set(
        d0,
        int64_t{126},
        fx,
        al_cons(int64_t{124}, xa_obj_wasm_i64_const(xa_air_v_op_arg1(al_nth(int64_t{1}, args)), al_head(r)))
      ), al_tail(r));
    }()),
    "l.addr"([&]() -> AlVal {
      const auto r = xa_be_wasm_op(al_head(args), int64_t{126}, nullptr, fx, mc, acc);
      return al_cons(xa_be_wasm_set(
        d0,
        int64_t{126},
        fx,
        al_cons(int64_t{131}, xa_obj_wasm_i64_const(int64_t{-8}, al_head(r)))
      ), al_tail(r));
    }()),
    ("l.load"("l.load.imm", "l.load.acq", "l.load.sc"))(xa_be_wasm_emit_load_opt(ins, bi, ii, fx, mc, acc)),
    ("l.store"("l.store.rel", "l.store.sc"))(xa_be_wasm_emit_store_opt(ins, bi, ii, fx, mc, acc)),
    "l.loadx"(xa_be_wasm_emit_loadx_opt(ins, bi, ii, fx, mc, acc)),
    "l.storex"(xa_be_wasm_emit_storex_opt(ins, bi, ii, fx, mc, acc)),
    "l.store.wb"(xa_be_wasm_emit_store_wb(ins, fx, mc, acc)),
    "l.alloc"(xa_be_wasm_emit_alloc(ins, bi, ii, fx, mc, acc)),
    "l.alloc.fill"(xa_be_wasm_emit_alloc_fill(ins, bi, ii, fx, mc, acc)),
    "l.alloca"([&]() -> AlVal {
      const auto off = al_get(al_get(fx, "alloca"), d0);
      return al_cons(xa_be_wasm_set(
        d0,
        int64_t{126},
        fx,
        [&]() -> AlVal {
          if (off == int64_t{0}) {
            return xa_be_wasm_asm(acc, lget(al_get(fx, "tlow")), op(int64_t{173}));
          } else {
            return xa_be_wasm_asm(
              acc,
              lget(al_get(fx, "tlow")),
              op(int64_t{173}),
              i64(off),
              op(int64_t{124})
            );
          }
        }()
      ), mc);
    }()),
    "l.hp.get"(al_cons(xa_be_wasm_set(d0, int64_t{126}, fx, xa_obj_wasm_global_get(xa_be_wasm_g_hp(), acc)), mc)),
    "l.hl.get"(al_cons(xa_be_wasm_set(d0, int64_t{126}, fx, xa_obj_wasm_global_get(xa_be_wasm_g_hl(), acc)), mc)),
    "l.fp.get"(al_cons(xa_be_wasm_set(d0, int64_t{126}, fx, xa_obj_wasm_global_get(xa_be_wasm_g_fp(), acc)), mc)),
    "l.clo.self"(al_cons(xa_be_wasm_set(d0, int64_t{126}, fx, xa_obj_wasm_global_get(xa_be_wasm_g_clo(), acc)), mc)),
    "l.hp.set"([&]() -> AlVal {
      const auto r = xa_be_wasm_op(al_head(args), int64_t{126}, nullptr, fx, mc, acc);
      return al_cons(xa_obj_wasm_global_set(xa_be_wasm_g_hp(), al_head(r)), al_tail(r));
    }()),
    "l.hl.set"([&]() -> AlVal {
      const auto r = xa_be_wasm_op(al_head(args), int64_t{126}, nullptr, fx, mc, acc);
      return al_cons(xa_obj_wasm_global_set(xa_be_wasm_g_hl(), al_head(r)), al_tail(r));
    }()),
    "l.sym.addr"(xa_be_wasm_emit_sym_addr(ins, fx, mc, acc)),
    "l.tc.load"(xa_be_wasm_emit_tc_load(ins, fx, mc, acc)),
    "l.tc.store"(xa_be_wasm_emit_tc_store(ins, fx, mc, acc)),
    "l.memcpy"(xa_be_wasm_emit_mem_bulk(ins, true, fx, mc, acc)),
    "l.memset"(xa_be_wasm_emit_mem_bulk(ins, nullptr, fx, mc, acc)),
    "l.cas"(xa_be_wasm_emit_atomic(ins, "cas", fx, mc, acc)),
    "l.xadd"(xa_be_wasm_emit_atomic(ins, "xadd", fx, mc, acc)),
    "l.xchg"(xa_be_wasm_emit_atomic(ins, "xchg", fx, mc, acc)),
    "l.fadd"(xa_be_wasm_fbin(ins, int64_t{160}, int64_t{146}, fx, mc, acc)),
    "l.fsub"(xa_be_wasm_fbin(ins, int64_t{161}, int64_t{147}, fx, mc, acc)),
    "l.fmul"(xa_be_wasm_fbin(ins, int64_t{162}, int64_t{148}, fx, mc, acc)),
    "l.fdiv"(xa_be_wasm_fbin(ins, int64_t{163}, int64_t{149}, fx, mc, acc)),
    "l.fma"(xa_be_wasm_emit_fma(ins, nullptr, fx, mc, acc)),
    "l.fmsub"(xa_be_wasm_emit_fma(ins, true, fx, mc, acc)),
    "l.f16.widen"(xa_be_wasm_emit_f16(ins, true, fx, mc, acc)),
    "l.f16.narrow"(xa_be_wasm_emit_f16(ins, nullptr, fx, mc, acc)),
    "l.fcmp"(xa_be_wasm_fcmp(ins, fx, mc, acc)),
    "l.fmin"("l.fmax")(xa_be_wasm_fminmax(ins, fx, mc, acc)),
    ("l.zext"("l.sext", "l.trunc", "l.bitcast", "l.not", "l.neg", "l.clz", "l.ctz", "l.popcnt", "l.bswap", "l.fsqrt", "l.cvt.i64.f64", "l.cvt.f64.i64", "l.cvt.f32.f64", "l.cvt.f64.f32"))(xa_be_wasm_emit_unary(ins, op, fx, mc, acc)),
    "l.rotr32"(xa_be_wasm_emit_rotr32(ins, fx, mc, acc)),
    "l.cycles"(xa_be_wasm_emit_nullary_call(
      ins,
      "rt_wasm_clock_ns",
      xa_obj_wasm_i64_const(int64_t{1}, nullptr),
      fx,
      mc,
      acc
    )),
    "l.cpu.has"(al_cons(xa_be_wasm_set(d0, int64_t{126}, fx, xa_obj_wasm_i64_const(int64_t{0}, acc)), mc)),
    "l.fence"([&]() -> AlVal {
      if (al_truthy(xa_air_v_io_fence_ord(args, xa_air_inst_attrs(ins)))) {
        throw std::runtime_error(al_str("unsupported on wasm32: native hardware I/O fence"));
      } else {
        return al_cons(acc, mc);
      }
    }()),
    ("l.spin-hint"("l.icache.flush", "v.zeroupper"))(al_cons(acc, mc)),
    "l.sys"(xa_be_wasm_emit_sys(ins, bi, ii, fx, mc, acc)),
    ("call"("call.u", "call.rt"))(xa_be_wasm_emit_call(ins, bi, ii, fx, mc, acc)),
    "call.clo"("h.mv.call")(xa_be_wasm_emit_call_clo(ins, bi, ii, fx, mc, acc)),
    "call.ext"("call.ext.raw")(xa_be_wasm_emit_call_ext(ins, bi, ii, fx, mc, acc)),
    "h.clo.new"(xa_be_wasm_emit_clo_new(ins, bi, ii, fx, mc, acc)),
    "h.arena.enter"([&]() -> AlVal {
      const auto xs = xa_be_wasm_across(bi, ii, fx);
      return al_cons(xa_be_wasm_asm(
        acc,
        xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx),
        call(al_nth(int64_t{0}, xa_be_wasm_fn_info("rt_arena_enter", mc))),
        xa_be_wasm_reload(xs, fx)
      ), mc);
    }()),
    "h.arena.exit"(xa_be_wasm_emit_arena_exit(ins, bi, ii, fx, mc, acc)),
    ("v.add"("v.sub", "v.mul", "v.div", "v.min", "v.max", "v.and", "v.or", "v.xor", "v.cmpeq", "v.cmpgt"))(xa_be_wasm_emit_vbin(ins, op, fx, mc, acc)),
    "v.sqrt"(xa_be_wasm_emit_vsqrt(ins, fx, mc, acc)),
    "v.fma"(xa_be_wasm_emit_vfma(ins, fx, mc, acc)),
    "v.f16.widen"(xa_be_wasm_emit_vf16(ins, true, fx, mc, acc)),
    "v.f16.narrow"(xa_be_wasm_emit_vf16(ins, nullptr, fx, mc, acc)),
    "v.sdot"(xa_be_wasm_emit_vsdot(ins, fx, mc, acc)),
    "v.broadcast"(xa_be_wasm_emit_vbcast(ins, fx, mc, acc)),
    "v.extract"(xa_be_wasm_emit_vextract(ins, fx, mc, acc)),
    "v.movemask"(xa_be_wasm_emit_vmovemask(ins, fx, mc, acc)),
    "v.widen"(xa_be_wasm_emit_vwiden(ins, fx, mc, acc)),
    "v.reduce"(xa_be_wasm_emit_vreduce(ins, fx, mc, acc)),
    "v.load"([&]() -> AlVal {
      [[maybe_unused]] const auto _vi = xa_be_wasm_vinfo(xa_air_v_dst_type(al_head(dsts)));
      const auto r = xa_be_wasm_vmem_addr(al_nth(int64_t{1}, args), al_nth(int64_t{2}, args), fx, mc, acc);
      return al_cons(xa_be_wasm_set(
        d0,
        int64_t{123},
        fx,
        xa_be_wasm_load_ty_o("vec", al_nth(int64_t{2}, r), al_head(r))
      ), al_nth(int64_t{1}, r));
    }()),
    "v.store"([&]() -> AlVal {
      [[maybe_unused]] const auto _vi = xa_be_wasm_vinfo(xa_be_wasm_vop_ty(al_nth(int64_t{3}, args), fx));
      const auto r0 = xa_be_wasm_vmem_addr(al_nth(int64_t{1}, args), al_nth(int64_t{2}, args), fx, mc, acc);
      const auto r1 = xa_be_wasm_op(
        al_nth(int64_t{3}, args),
        int64_t{123},
        nullptr,
        fx,
        al_nth(int64_t{1}, r0),
        al_head(r0)
      );
      return al_cons(xa_be_wasm_store_ty_o("vec", al_nth(int64_t{2}, r0), al_head(r1)), al_tail(r1));
    }()),
    else_(al_error(al_cat("unsupported on wasm32: AIR-L op ", op)))
  );
}

/// Wasm valtype of an FFI scalar type at the host boundary (i64/u64/int -> i64, f64, f32, else i32).
[[nodiscard]] AlVal xa_be_wasm_ffi_vt(auto ty) {
  const auto s = al_str(ty);
  if (al_equal(s, "i64") || al_equal(s, "u64") || al_equal(s, "int")) {
    return int64_t{126};
  } else if (al_equal(s, "f64")) {
    return int64_t{124};
  } else if (al_equal(s, "f32")) {
    return int64_t{125};
  } else {
    return int64_t{127};
  }
}

/// Lower call.ext / call.ext.raw to a declared extern-c host import (fail closed for any other symbol). The import runs
/// inside a host import record, so an export the host re-enters can roll back to this call site and the caller resumes
/// on its own shadow frame and arena state even if the host caught a trap of a nested export.
[[nodiscard]] AlVal xa_be_wasm_emit_call_ext(auto ins, auto bi, auto ii, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto sym = al_str(xa_air_v_op_arg1(al_head(args)));
  const auto imp = al_get(al_get(mc, "imports"), sym);
  if (al_is_null(imp)) {
    throw std::runtime_error(al_str(al_cat("unsupported on wasm32: call.ext ", sym, " (only declared extern-c host imports are callable)")));
  } else {
    const auto cargs = al_tail(al_tail(args));
    const auto pvts = al_nth(int64_t{1}, imp);
    const auto xs = xa_be_wasm_across(bi, ii, fx);
    const auto a0 = xa_be_wasm_spill(xa_be_wasm_unsynced(bi, ii, xs, fx), fx, acc);
    const auto r = xa_be_wasm_ext_args(cargs, pvts, fx, mc, a0);
    const auto a1 = [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = al_head(r);
      [[maybe_unused]] const auto _x_th_2 = xa_be_wasm_host_enter(fx, mc, _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_call(al_nth(int64_t{0}, imp), _x_th_2);
      return xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_host_return", mc), _x_th_3);
    }();
    const auto rvt = al_nth(int64_t{2}, imp);
    const auto dsts = xa_air_inst_dsts(ins);
    const auto a2 = [&]() -> AlVal {
      if (al_is_null(dsts)) {
        if (al_is_null(rvt)) {
          return a1;
        } else {
          return xa_obj_wasm_drop(a1);
        }
      } else if (al_is_null(rvt)) {
        return xa_be_wasm_set(
          xa_air_v_dst_name(al_head(dsts)),
          int64_t{126},
          fx,
          xa_obj_wasm_i64_const(int64_t{0}, a1)
        );
      } else if (rvt == int64_t{127}) {
        return xa_be_wasm_set(
          xa_air_v_dst_name(al_head(dsts)),
          int64_t{126},
          fx,
          al_cons((al_truthy(al_nth(int64_t{3}, imp)) ? int64_t{172} : int64_t{173}), a1)
        );
      } else {
        return xa_be_wasm_set(xa_air_v_dst_name(al_head(dsts)), rvt, fx, a1);
      }
    }();
    return al_cons(xa_be_wasm_reload(xs, fx, a2), al_tail(r));
  }
}

/// Push extern-call arguments converted to their host valtypes (i64 raw words wrap to i32 where needed).
[[nodiscard]] AlVal xa_be_wasm_ext_args(auto ops, auto vts, auto fx, auto mc, auto acc) {
  if (al_is_null(ops) || al_is_null(vts)) {
    return al_cons(acc, mc);
  } else {
    const auto r = xa_be_wasm_op(
      al_head(ops),
      al_if((al_head(vts) == int64_t{127}), [&]() { return int64_t{126}; }, [&]() { return al_head(vts); }),
      nullptr,
      fx,
      mc,
      acc
    );
    return xa_be_wasm_ext_args(
      al_tail(ops),
      al_tail(vts),
      fx,
      al_tail(r),
      al_if((al_head(vts) == int64_t{127}), [&]() { return al_cons(int64_t{167}, al_head(r)); }, [&]() { return al_head(r); })
    );
  }
}

/// Push a host import record ({previous record, $fp, arena depth, FFI cleanup head, c-str scratch top, $act}) below
/// $ssp, publish it as $imp_rec and clear the in-wasm flag for the host call; the call arguments stay on the operand
/// stack. A record that would reach the 64 KiB red zone raises the recoverable Stack overflow error instead.
/// rt_wasm_host_return pops the record once the import returns.
[[nodiscard]] AlVal xa_be_wasm_host_enter(auto fx, auto mc, auto acc) {
  const auto ta = al_get(fx, "ta");
  return xa_be_wasm_asm(
    acc,
    gget(xa_be_wasm_g_ssp()),
    i64(xa_be_wasm_host_rec_size()),
    op(int64_t{125}),
    ltee(ta),
    i64(xa_be_wasm_shadow_soft()),
    op(int64_t{83}),
    trap_if("rt_sb_stack_err", mc),
    lget(ta),
    gset(xa_be_wasm_g_ssp()),
    lget(ta),
    op(int64_t{167}),
    gget(xa_be_wasm_g_imp_rec()),
    mem(int64_t{55}, int64_t{3}, int64_t{0}),
    lget(ta),
    op(int64_t{167}),
    gget(xa_be_wasm_g_fp()),
    mem(int64_t{55}, int64_t{3}, int64_t{8}),
    lget(ta),
    op(int64_t{167}),
    i32(xa_be_wasm_tc_arena_depth()),
    mem(int64_t{41}, int64_t{3}, int64_t{0}),
    mem(int64_t{55}, int64_t{3}, int64_t{16}),
    lget(ta),
    op(int64_t{167}),
    i32(xa_be_wasm_tc_ffi_top()),
    mem(int64_t{41}, int64_t{3}, int64_t{0}),
    mem(int64_t{55}, int64_t{3}, int64_t{24}),
    lget(ta),
    op(int64_t{167}),
    i32(xa_be_wasm_tc_cstr_top()),
    mem(int64_t{41}, int64_t{3}, int64_t{0}),
    mem(int64_t{55}, int64_t{3}, int64_t{32}),
    lget(ta),
    op(int64_t{167}),
    gget(xa_be_wasm_g_act()),
    op(int64_t{173}),
    mem(int64_t{55}, int64_t{3}, int64_t{40}),
    lget(ta),
    gset(xa_be_wasm_g_imp_rec()),
    i32(int64_t{0}),
    gset(xa_be_wasm_g_act())
  );
}

/// True when outlined shadow-frame prologue/epilogue helpers may be emitted strictly as a matched pair.
/// Disabled for functions with catch/try handlers (`has-hnd`) so `$fp`/`tprev` always use local-based restoration.
[[nodiscard]] AlVal xa_be_wasm_outlined_frame_p(auto fx, auto mc) {
  const auto ng = al_get(fx, "noguard");
  return ((!(al_truthy(al_get(fx, "has-hnd")))) &&
    (!(al_is_null(xa_be_wasm_fn_info("__wasm_epi", mc)))) &&
    (!(al_is_null(xa_be_wasm_fn_info("__wasm_epi1", mc)))) &&
    (!(al_is_null(xa_be_wasm_fn_info((al_truthy(ng) ? "__wasm_pro_ng" : "__wasm_pro"), mc)))) &&
    (!(al_is_null(xa_be_wasm_fn_info((al_truthy(ng) ? "__wasm_pro0_ng" : "__wasm_pro0"), mc)))));
}

/// Emit the frame epilogue (restore $fp and $ssp from [$fp] and $fp + 8 via `__wasm_epi`, paired with `__wasm_pro*`).
[[nodiscard]] AlVal xa_be_wasm_epi(auto fx, auto mc, auto acc) {
  if (!(al_truthy(al_get(fx, "framed")))) {
    return acc;
  } else if (al_truthy(xa_be_wasm_outlined_frame_p(fx, mc))) {
    return xa_obj_wasm_call(al_nth(int64_t{0}, xa_be_wasm_fn_info("__wasm_epi", mc)), acc);
  } else {
    return xa_be_wasm_asm(
      acc,
      lget(al_get(fx, "tprev")),
      gset(xa_be_wasm_g_fp()),
      lget(al_get(fx, "tsb")),
      op(int64_t{173}),
      i64(al_fx_mul(int64_t{8}, al_fx_add(al_get(fx, "N"), int64_t{2}))),
      op(int64_t{124}),
      gset(xa_be_wasm_g_ssp())
    );
  }
}

/// Emit the frame prologue via outlined `__wasm_pro0` (strictly N=0, R=0, tot=16) or `__wasm_pro`, paired with epilogue.
[[nodiscard]] AlVal xa_be_wasm_pro(auto fx, auto mc, auto acc) {
  if (!(al_truthy(al_get(fx, "framed")))) {
    return acc;
  } else {
    const auto n = al_get(fx, "N");
    const auto rb = al_get(fx, "R");
    const auto tot = al_fx_add(al_fx_mul(int64_t{8}, al_fx_add(n, int64_t{2})), rb);
    const auto ng = al_get(fx, "noguard");
    const auto out_p = xa_be_wasm_outlined_frame_p(fx, mc);
    if (al_truthy(out_p) && (n == int64_t{0}) && (rb == int64_t{0})) {
      [[maybe_unused]] const auto _chk = [&]() -> AlVal {
        if (tot == int64_t{16}) {
          return true;
        } else {
          throw std::runtime_error(al_str("xa-be-wasm: __wasm_pro0 requires tot == 16"));
        }
      }();
      return xa_obj_wasm_call(
        al_nth(int64_t{0}, xa_be_wasm_fn_info((al_truthy(ng) ? "__wasm_pro0_ng" : "__wasm_pro0"), mc)),
        acc
      );
    } else if (al_truthy(out_p) &&
      (n == int64_t{0}) &&
      (al_len(al_get(fx, "alloca")) == int64_t{0}) &&
      (!(al_is_null(xa_be_wasm_fn_info((al_truthy(ng) ? "__wasm_pro_nat_ng" : "__wasm_pro_nat"), mc))))) {
      return xa_be_wasm_asm(
        acc,
        i32(tot),
        call(al_nth(int64_t{0}, xa_be_wasm_fn_info((al_truthy(ng) ? "__wasm_pro_nat_ng" : "__wasm_pro_nat"), mc)))
      );
    } else if (al_truthy(out_p)) {
      const auto pinfo = xa_be_wasm_fn_info((al_truthy(ng) ? "__wasm_pro_ng" : "__wasm_pro"), mc);
      const auto a0 = xa_be_wasm_asm(acc, i32(tot), i32(rb), i32(n), call(al_nth(int64_t{0}, pinfo)));
      if ((rb > int64_t{0}) && (al_len(al_get(fx, "alloca")) > int64_t{0})) {
        return xa_be_wasm_asm(
          a0,
          ltee(al_get(fx, "tsb")),
          i32(rb),
          op(int64_t{107}),
          lset(al_get(fx, "tlow"))
        );
      } else {
        return xa_obj_wasm_local_set(al_get(fx, "tsb"), a0);
      }
    } else {
      const auto ta = al_get(fx, "ta");
      const auto lim = al_if(al_truthy(ng), [&]() { return xa_be_wasm_shadow_lo(); }, [&]() { return xa_be_wasm_shadow_soft(); });
      const auto err = xa_be_wasm_fidx((al_truthy(ng) ? "rt_wasm_stack_trap" : "rt_sb_stack_err"), mc);
      const auto a0 = xa_be_wasm_asm(
        acc,
        gget(xa_be_wasm_g_ssp()),
        i64(tot),
        op(int64_t{125}),
        ltee(ta),
        i64(lim),
        op(int64_t{83}),
        if_(int64_t{64}),
        call(err),
        unreach(),
        end(),
        lget(ta),
        op(int64_t{167}),
        lset(al_get(fx, "tlow")),
        lget(ta),
        i64(rb),
        op(int64_t{124}),
        op(int64_t{167}),
        lset(al_get(fx, "tsb")),
        gget(xa_be_wasm_g_fp()),
        lset(al_get(fx, "tprev")),
        lget(al_get(fx, "tsb")),
        lget(al_get(fx, "tprev")),
        mem(int64_t{55}, int64_t{3}, al_fx_mul(int64_t{8}, al_fx_add(n, int64_t{1}))),
        lget(al_get(fx, "tsb")),
        i64(n),
        mem(int64_t{55}, int64_t{3}, al_fx_mul(int64_t{8}, n))
      );
      const auto a1 = [&]() -> AlVal {
        if (n > int64_t{0}) {
          return xa_be_wasm_asm(
            a0,
            lget(al_get(fx, "tsb")),
            i32(int64_t{0}),
            i32(al_fx_mul(int64_t{8}, n)),
            mfill()
          );
        } else {
          return a0;
        }
      }();
      [[maybe_unused]] const auto _x_th_1 = a1;
      [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_local_get(al_get(fx, "tsb"), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_op(int64_t{173}, _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_i64_const(al_fx_mul(int64_t{8}, al_fx_add(n, int64_t{1})), _x_th_3);
      [[maybe_unused]] const auto _x_th_5 = xa_obj_wasm_op(int64_t{124}, _x_th_4);
      [[maybe_unused]] const auto _x_th_6 = xa_obj_wasm_global_set(xa_be_wasm_g_fp(), _x_th_5);
      [[maybe_unused]] const auto _x_th_7 = xa_obj_wasm_local_get(ta, _x_th_6);
      return xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), _x_th_7);
    }
  }
}

/// Index of an edge target in the emitted block order.
[[nodiscard]] AlVal xa_be_wasm_edge_idx(auto bref, auto fx) {
  return al_get(al_get(fx, "bidx"), xa_air_v_op_arg1(bref));
}

/// Number of structured labels already closed upon entering b.
[[nodiscard]] AlVal xa_be_wasm_label_level(auto fx, auto b) {
  return al_get(al_get(fx, "label-levels"), b);
}

/// Translate a forward edge into its Wasm label depth, using `lstack` under structured CFG or failing closed.
[[nodiscard]] AlVal xa_be_wasm_fwd_depth(auto bi, auto j, auto d, auto fx) {
  const auto ls = al_get(fx, "lstack");
  if (!al_is_null(ls)) {
    return xa_be_wasm_scfg_depth(al_sym("blk"), j, d, ls);
  } else {
    const auto level = xa_be_wasm_label_level(fx, j);
    if (level <= xa_be_wasm_label_level(fx, al_fx_sub(j, int64_t{1}))) {
      throw std::runtime_error(al_str("xa-be-wasm: missing forward branch label"));
    } else {
      return al_fx_add(al_fx_sub(al_fx_sub(level, xa_be_wasm_label_level(fx, bi)), int64_t{1}), d);
    }
  }
}

/// Emit just the parallel copy of an edge. The stack holds all arguments before any destination is written.
[[nodiscard]] AlVal xa_be_wasm_edge_copy(auto bref, auto j, auto fx, auto mc, auto acc) {
  const auto params = al_get(al_get(fx, "bparams"), j);
  const auto r = xa_be_wasm_edge_push(xa_air_v_op_arg2(bref), params, fx, mc, acc);
  return al_cons(xa_be_wasm_edge_pop(al_reverse(params), fx, al_head(r)), al_tail(r));
}

/// Assign block-parameter locals and branch, omitting the jump on a top-level fallthrough.
[[nodiscard]] AlVal xa_be_wasm_edge(auto bref, auto bi, auto d, auto fx, auto mc, auto acc) {
  const auto j = xa_be_wasm_edge_idx(bref, fx);
  const auto r = xa_be_wasm_edge_copy(bref, j, fx, mc, acc);
  const auto a1 = al_head(r);
  return al_cons([&]() -> AlVal {
    if ((j == al_fx_add(bi, int64_t{1})) && (d == int64_t{0})) {
      return a1;
    } else if (j > bi) {
      return xa_obj_wasm_br(xa_be_wasm_fwd_depth(bi, j, d, fx), a1);
    } else {
      return xa_be_wasm_back_edge(bi, j, d, fx, a1);
    }
  }(), al_tail(r));
}

/// Jump back to the enclosing Wasm loop directly under structured CFG, or via `$tpc` dispatch for irreducible CFGs.
[[nodiscard]] AlVal xa_be_wasm_back_edge(auto bi, auto j, auto d, auto fx, auto acc) {
  const auto ls = al_get(fx, "lstack");
  if (!al_is_null(ls)) {
    return xa_obj_wasm_br(xa_be_wasm_scfg_depth(al_sym("loop"), j, d, ls), acc);
  } else {
    const auto route = al_get(fx, "dispatch");
    const auto a1 = al_if(al_is_null(route), [&]() { return acc; }, [&]() { return xa_obj_wasm_local_set(al_get(fx, "tpc"), xa_obj_wasm_i32_const(al_get(route, j), acc)); });
    const auto depth = al_fx_sub(al_get(fx, "nlabels"), xa_be_wasm_label_level(fx, bi));
    return xa_obj_wasm_br(al_fx_add(depth, d), a1);
  }
}

/// Push edge arguments converted to the target parameters' valtypes.
[[nodiscard]] AlVal xa_be_wasm_edge_push(auto eargs, auto params, auto fx, auto mc, auto acc) {
  if (al_is_null(eargs) && al_is_null(params)) {
    return al_cons(acc, mc);
  } else if (al_is_null(eargs) || al_is_null(params)) {
    throw std::runtime_error(al_str(al_cat("xa-be-wasm: block argument count mismatch in ", al_str(al_get(fx, "name")))));
  } else {
    const auto r = xa_be_wasm_op(al_head(eargs), xa_be_wasm_lvt(al_head(params), fx), nullptr, fx, mc, acc);
    return xa_be_wasm_edge_push(al_tail(eargs), al_tail(params), fx, al_tail(r), al_head(r));
  }
}

/// Pop edge values into the target parameter locals or shadow slots (reverse order).
[[nodiscard]] AlVal xa_be_wasm_edge_pop(auto rparams, auto fx, auto acc) {
  if (al_is_null(rparams)) {
    return acc;
  } else {
    const auto nm = al_head(rparams);
    const auto srm = al_get(fx, "slot-res");
    const auto sk = al_if(al_is_null(srm), [&]() { return nullptr; }, [&]() { return al_get(srm, nm); });
    if (!al_is_null(sk)) {
      const auto ta = al_get(fx, "ta");
      return xa_be_wasm_edge_pop(
        al_tail(rparams),
        fx,
        [&]() -> AlVal {
          [[maybe_unused]] const auto _x_th_1 = acc;
          [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_local_set(ta, _x_th_1);
          [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_local_get(al_get(fx, "tsb"), _x_th_2);
          [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_local_get(ta, _x_th_3);
          return xa_obj_wasm_mem(int64_t{55}, int64_t{3}, al_fx_mul(int64_t{8}, sk), _x_th_4);
        }()
      );
    } else {
      return xa_be_wasm_edge_pop(
        al_tail(rparams),
        fx,
        xa_obj_wasm_local_set(xa_be_wasm_loc(nm, fx), acc)
      );
    }
  }
}

/// A no-argument forward non-fallthrough edge (or structured back-edge) can branch on i32 directly via `br_if`.
[[nodiscard]] AlVal xa_be_wasm_brif_p(auto bref, auto bi, auto fx) {
  const auto j = xa_be_wasm_edge_idx(bref, fx);
  return (al_is_null(xa_air_v_op_arg2(bref)) &&
    ((j > al_fx_add(bi, int64_t{1})) || ((!(al_is_null(al_get(fx, "lstack")))) && (j <= bi))));
}

/// Emit `br_if` to the compact label of a no-argument forward edge or structured loop header.
[[nodiscard]] AlVal xa_be_wasm_brif(auto bref, auto bi, auto d, auto fx, auto acc) {
  const auto j = xa_be_wasm_edge_idx(bref, fx);
  if (j <= bi) {
    return xa_obj_wasm_br_if(
      xa_be_wasm_scfg_depth(al_sym("loop"), j, d, al_get(fx, "lstack")),
      acc
    );
  } else {
    return xa_obj_wasm_br_if(xa_be_wasm_fwd_depth(bi, j, d, fx), acc);
  }
}

/// An edge to the next emitted block can fall through after assigning its arguments.
[[nodiscard]] AlVal xa_be_wasm_fall_p(auto bref, auto bi, auto fx) {
  return (xa_be_wasm_edge_idx(bref, fx) == al_fx_add(bi, int64_t{1}));
}

/// Emit a conditional arm, treating the immediate successor as fallthrough out of the `if`.
[[nodiscard]] AlVal xa_be_wasm_br_arm(auto bref, auto bi, auto d, auto fx, auto mc, auto acc) {
  if (al_truthy(xa_be_wasm_fall_p(bref, bi, fx))) {
    return xa_be_wasm_edge_copy(bref, al_fx_add(bi, int64_t{1}), fx, mc, acc);
  } else {
    return xa_be_wasm_edge(bref, bi, d, fx, mc, acc);
  }
}

/// Emit a top-level conditional terminator, folding negated treed comparisons directly into inverted opcodes.
[[nodiscard]] AlVal xa_be_wasm_emit_br(auto args, auto bi, auto fx, auto mc, auto acc) {
  const auto c0 = al_nth(int64_t{0}, args);
  const auto bt = al_nth(int64_t{1}, args);
  const auto bf = al_nth(int64_t{2}, args);
  const auto tf = xa_be_wasm_fall_p(bt, bi, fx);
  const auto ff = xa_be_wasm_fall_p(bf, bi, fx);
  if (al_truthy(xa_be_wasm_brif_p(bt, bi, fx))) {
    const auto r0 = xa_be_wasm_push_br_cond(c0, nullptr, fx, mc, acc);
    return xa_be_wasm_edge(
      bf,
      bi,
      int64_t{0},
      fx,
      al_tail(r0),
      xa_be_wasm_brif(bt, bi, int64_t{0}, fx, al_head(r0))
    );
  } else if (al_truthy(xa_be_wasm_brif_p(bf, bi, fx))) {
    const auto r0 = xa_be_wasm_push_br_cond(c0, true, fx, mc, acc);
    return xa_be_wasm_edge(
      bt,
      bi,
      int64_t{0},
      fx,
      al_tail(r0),
      xa_be_wasm_brif(bf, bi, int64_t{0}, fx, al_head(r0))
    );
  } else if (al_truthy(ff) && al_is_null(xa_air_v_op_arg2(bf))) {
    const auto r0 = xa_be_wasm_push_br_cond(c0, nullptr, fx, mc, acc);
    const auto r1 = xa_be_wasm_br_arm(
      bt,
      bi,
      int64_t{1},
      fx,
      al_tail(r0),
      xa_obj_wasm_if(int64_t{64}, al_head(r0))
    );
    return al_cons(xa_obj_wasm_end(al_head(r1)), al_tail(r1));
  } else if (al_truthy(tf) && al_is_null(xa_air_v_op_arg2(bt))) {
    const auto r0 = xa_be_wasm_push_br_cond(c0, true, fx, mc, acc);
    const auto r1 = xa_be_wasm_br_arm(
      bf,
      bi,
      int64_t{1},
      fx,
      al_tail(r0),
      xa_obj_wasm_if(int64_t{64}, al_head(r0))
    );
    return al_cons(xa_obj_wasm_end(al_head(r1)), al_tail(r1));
  } else {
    const auto r0 = xa_be_wasm_push_br_cond(c0, nullptr, fx, mc, acc);
    const auto r1 = xa_be_wasm_br_arm(
      bt,
      bi,
      int64_t{1},
      fx,
      al_tail(r0),
      xa_obj_wasm_if(int64_t{64}, al_head(r0))
    );
    const auto r2 = xa_be_wasm_br_arm(bf, bi, int64_t{1}, fx, al_tail(r1), xa_obj_wasm_else(al_head(r1)));
    const auto a1 = xa_obj_wasm_end(al_head(r2));
    return al_cons(al_if((al_truthy(tf) || al_truthy(ff)), [&]() { return a1; }, [&]() { return xa_obj_wasm_unreachable(a1); }), al_tail(r2));
  }
}

/// Lower `ret vals`: primary result, extra results into $mv globals, $mvn, frame pop, return.
[[nodiscard]] AlVal xa_be_wasm_emit_ret(auto vals, auto fx, auto mc, auto acc) {
  const auto res = al_get(fx, "res");
  const auto r0 = [&]() -> AlVal {
    if (al_is_null(res)) {
      return al_cons(acc, mc);
    } else if (al_is_null(vals)) {
      return al_cons(xa_be_wasm_conv(int64_t{126}, al_head(res), xa_obj_wasm_i64_const(int64_t{7}, acc)), mc);
    } else {
      return xa_be_wasm_op(al_head(vals), al_head(res), nullptr, fx, mc, acc);
    }
  }();
  const auto r1 = xa_be_wasm_ret_extra(
    al_if(al_is_null(vals), [&]() { return nullptr; }, [&]() { return al_tail(vals); }),
    int64_t{1},
    fx,
    al_tail(r0),
    al_head(r0)
  );
  const auto cnt = al_if(al_is_null(vals), [&]() { return int64_t{1}; }, [&]() { return xa_list_len(vals); });
  const auto skip_mvn = ((cnt == int64_t{1}) &&
    (al_is_null(res) || (al_head(res) == int64_t{124}) || (al_head(res) == int64_t{125})));
  const auto e1 = [&]() -> AlVal {
    if (al_truthy(al_get(fx, "framed")) &&
      (cnt == int64_t{1}) &&
      (!al_truthy(skip_mvn)) &&
      al_truthy(xa_be_wasm_outlined_frame_p(fx, al_tail(r1)))) {
      return xa_be_wasm_fn_info("__wasm_epi1", al_tail(r1));
    } else {
      return nullptr;
    }
  }();
  if (!al_is_null(e1)) {
    return al_cons(xa_obj_wasm_return(xa_obj_wasm_call(al_nth(int64_t{0}, e1), al_head(r1))), al_tail(r1));
  } else if (al_truthy(skip_mvn)) {
    return al_cons(xa_obj_wasm_return(xa_be_wasm_epi(fx, al_tail(r1), al_head(r1))), al_tail(r1));
  } else {
    return al_cons([&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = al_head(r1);
      [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_i32_const(cnt, _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_global_set(xa_be_wasm_g_mvn(), _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = xa_be_wasm_epi(fx, al_tail(r1), _x_th_3);
      return xa_obj_wasm_return(_x_th_4);
    }(), al_tail(r1));
  }
}

/// Store extra results into $mv_k (as raw 64-bit words).
[[nodiscard]] AlVal xa_be_wasm_ret_extra(auto vals, auto k, auto fx, auto mc, auto acc) {
  if (al_is_null(vals) || (k > int64_t{7})) {
    return al_cons(acc, mc);
  } else {
    const auto vt = xa_be_wasm_vt(xa_be_wasm_opty(al_head(vals), fx));
    const auto r = xa_be_wasm_op(
      al_head(vals),
      ((vt == int64_t{124}) ? int64_t{124} : int64_t{126}),
      nullptr,
      fx,
      mc,
      acc
    );
    const auto a1 = xa_obj_wasm_global_set(
      xa_be_wasm_g_mv(k),
      al_if((vt == int64_t{124}), [&]() { return al_cons(int64_t{189}, al_head(r)); }, [&]() { return al_head(r); })
    );
    return xa_be_wasm_ret_extra(al_tail(vals), al_fx_add(k, int64_t{1}), fx, al_tail(r), a1);
  }
}

/// After a non-tail call left a primary result of valtype pvt, convert it to this function's result and return.
[[nodiscard]] AlVal xa_be_wasm_ret_after_call(auto pvt, auto fx, auto mc, auto acc) {
  const auto res = al_get(fx, "res");
  const auto a1 = [&]() -> AlVal {
    if (al_is_null(res)) {
      if (al_is_null(pvt)) {
        return acc;
      } else {
        return xa_obj_wasm_drop(acc);
      }
    } else if (al_is_null(pvt)) {
      return xa_be_wasm_conv(int64_t{126}, al_head(res), xa_obj_wasm_i64_const(int64_t{7}, acc));
    } else {
      return xa_be_wasm_conv(pvt, al_head(res), acc);
    }
  }();
  [[maybe_unused]] const auto _x_th_1 = a1;
  [[maybe_unused]] const auto _x_th_2 = xa_be_wasm_epi(fx, mc, _x_th_1);
  return xa_obj_wasm_return(_x_th_2);
}

/// Retguard code for a tailcall attribute list (0 = MV truncation only, nil = none).
[[nodiscard]] AlVal xa_be_wasm_retguard(auto attrs) {
  return xa_be_a64_retguard_code(attrs);
}

/// Tail call f: `return_call`, or `call` + `return` under --wasm-no-tail-call (hosts without the tail-call proposal).
[[nodiscard]] AlVal xa_be_wasm_rcall(auto f, auto mc, auto acc) {
  if (al_truthy(xa_be_wasm_o(mc, "no-tail-call"))) {
    return xa_obj_wasm_return(xa_obj_wasm_call(f, acc));
  } else {
    return xa_obj_wasm_return_call(f, acc);
  }
}

/// Tail call through the closure table at type ty: `return_call_indirect`, or `call_indirect` + `return`.
[[nodiscard]] AlVal xa_be_wasm_ricall(auto ty, auto mc, auto acc) {
  if (al_truthy(xa_be_wasm_o(mc, "no-tail-call"))) {
    return xa_obj_wasm_return(xa_obj_wasm_call_indirect(ty, acc));
  } else {
    return xa_obj_wasm_return_call_indirect(ty, acc);
  }
}

/// Lower tailcall / tailcall.u: wasm `return_call` (call + return under --wasm-no-tail-call) when result types
/// match, else call + return.
[[nodiscard]] AlVal xa_be_wasm_emit_tailcall(auto tm, auto fx, auto mc, auto acc) {
  const auto args = xa_air_term_args(tm);
  const auto nm = xa_air_v_callee_name(args);
  const auto info = xa_be_wasm_fn_info(nm, mc);
  (void)([&]() -> AlVal {
    if (al_is_null(info)) {
      throw std::runtime_error(al_str(al_cat("unsupported on wasm32: tail call to unknown function ", al_str(nm))));
    } else {
      return true;
    }
  }());
  const auto res = al_get(fx, "res");
  const auto same = al_equal(res, xa_be_wasm_info_rvts(info));
  const auto tg = xa_be_wasm_retguard(xa_air_term_attrs(tm));
  if (al_truthy(same) && al_is_null(tg) && (!(al_truthy(xa_be_wasm_variadic_p(nm, mc))))) {
    const auto r = xa_be_wasm_ops(al_tail(args), xa_be_wasm_info_pvts(info), fx, mc, acc);
    return al_cons(xa_be_wasm_rcall(
      al_nth(int64_t{0}, info),
      al_tail(r),
      xa_be_wasm_epi(fx, al_tail(r), al_head(r))
    ), al_tail(r));
  } else {
    const auto cr = xa_be_wasm_emit_call_core(nm, al_tail(args), fx, mc, acc);
    return al_cons(xa_be_wasm_guard_ret(
      tg,
      al_nth(int64_t{2}, cr),
      fx,
      al_nth(int64_t{1}, cr),
      xa_be_wasm_call_legacy(info, al_nth(int64_t{0}, cr))
    ), al_nth(int64_t{1}, cr));
  }
}

/// Apply an optional return guard to the call result on the stack, then return it.
[[nodiscard]] AlVal xa_be_wasm_guard_ret(auto tg, auto pvt, auto fx, auto mc, auto acc) {
  if (al_is_null(tg) || al_is_null(pvt)) {
    return xa_be_wasm_ret_after_call(pvt, fx, mc, acc);
  } else {
    const auto a1 = [&]() -> AlVal {
      if (tg == int64_t{0}) {
        return acc;
      } else {
        [[maybe_unused]] const auto _x_th_1 = acc;
        [[maybe_unused]] const auto _x_th_2 = xa_be_wasm_conv(pvt, int64_t{126}, _x_th_1);
        [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_i64_const(tg, _x_th_2);
        return xa_obj_wasm_call(
          al_nth(int64_t{0}, xa_be_wasm_fn_info("rt_wasm_retguard", mc)),
          _x_th_3
        );
      }
    }();
    [[maybe_unused]] const auto _x_th_1 = a1;
    [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_i32_const(int64_t{1}, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_global_set(xa_be_wasm_g_mvn(), _x_th_2);
    return xa_be_wasm_ret_after_call(
      al_if((tg == int64_t{0}), [&]() { return pvt; }, [&]() { return int64_t{126}; }),
      fx,
      mc,
      _x_th_3
    );
  }
}

/// Stage a tail-call handoff. The thunk consumes this buffer before the next safepoint.
[[nodiscard]] AlVal xa_be_wasm_stage_tail(auto args, auto j, auto fx, auto mc, auto acc) {
  if (al_is_null(args)) {
    return al_cons(acc, mc);
  } else {
    const auto a0 = xa_be_wasm_addr32("rt_wasm_tail_argv", (int64_t{8} * j), acc);
    const auto r = xa_be_wasm_op(al_head(args), int64_t{126}, nullptr, fx, mc, a0);
    return xa_be_wasm_stage_tail(
      al_tail(args),
      al_fx_add(j, int64_t{1}),
      fx,
      al_tail(r),
      xa_obj_wasm_mem(int64_t{55}, int64_t{3}, int64_t{0}, al_head(r))
    );
  }
}

/// Lower tailcall.clo: true `return_call_indirect` through the uniform closure ABI, or guarded call + return.
[[nodiscard]] AlVal xa_be_wasm_emit_tailcall_clo(auto tm, auto fx, auto mc, auto acc) {
  const auto args = xa_air_term_args(tm);
  const auto cargs = al_tail(args);
  const auto tg = xa_be_wasm_retguard(xa_air_term_attrs(tm));
  const auto argc = xa_list_len(cargs);
  const auto tail_p = (al_is_null(tg) &&
    (argc <= int64_t{1024}) &&
    al_equal(al_get(fx, "res"), al_list(int64_t{126})));
  const auto r1 = al_if(al_truthy(tail_p), [&]() { return xa_be_wasm_stage_tail(cargs, int64_t{0}, fx, mc, acc); }, [&]() { return xa_be_wasm_stage(cargs, int64_t{0}, fx, mc, acc); });
  const auto r2 = xa_be_wasm_clo_callee(al_head(args), argc, tail_p, fx, al_tail(r1), al_head(r1));
  if (al_truthy(tail_p)) {
    return al_cons(xa_be_wasm_ricall(
      xa_be_wasm_clo_type(),
      al_tail(r2),
      xa_be_wasm_epi(fx, al_tail(r2), al_head(r2))
    ), al_tail(r2));
  } else {
    return al_cons(xa_be_wasm_guard_ret(
      tg,
      int64_t{126},
      fx,
      al_tail(r2),
      xa_obj_wasm_call_indirect(xa_be_wasm_clo_type(), al_head(r2))
    ), al_tail(r2));
  }
}

/// Map a trap kind to its runtime error routine.
[[nodiscard]] AlVal xa_be_wasm_trap_fn(auto kind) {
  if (al_equal(kind, "user_str")) {
    return "rt_wasm_error_str";
  } else {
    return xa_be_a64_trap_label(kind);
  }
}

/// Lower a block's terminator at the outer level of its structured body.
[[nodiscard]] AlVal xa_be_wasm_lower_term(auto tm, auto bi, auto fx, auto mc, auto acc) {
  const auto op = al_str(xa_air_term_op(tm));
  const auto args = xa_air_term_args(tm);
  if (al_equal(op, "jump")) {
    return xa_be_wasm_edge(al_head(args), bi, int64_t{0}, fx, mc, acc);
  } else if (al_equal(op, "br")) {
    return xa_be_wasm_emit_br(args, bi, fx, mc, acc);
  } else if (al_equal(op, "switch")) {
    return xa_be_wasm_emit_switch(args, bi, int64_t{0}, fx, mc, acc);
  } else if (al_equal(op, "ret")) {
    const auto res = al_get(fx, "res");
    if (!al_is_pair(al_tail(res))) {
      return xa_be_wasm_emit_ret(args, fx, mc, acc);
    } else {
      const auto r = xa_be_wasm_ops(args, res, fx, mc, acc);
      return al_cons(xa_obj_wasm_return(xa_be_wasm_epi(fx, al_tail(r), al_head(r))), al_tail(r));
    }
  } else if (al_equal(op, "tailcall") || al_equal(op, "tailcall.u")) {
    return xa_be_wasm_emit_tailcall(tm, fx, mc, acc);
  } else if (al_equal(op, "tailcall.rt")) {
    return xa_be_wasm_emit_tailcall(tm, fx, mc, acc);
  } else if (al_equal(op, "tailcall.clo")) {
    return xa_be_wasm_emit_tailcall_clo(tm, fx, mc, acc);
  } else if (al_equal(op, "trap")) {
    const auto kind = al_str(xa_air_v_op_arg1(al_head(args)));
    if (al_equal(kind, "user")) {
      const auto targs = al_tail(args);
      const auto r = xa_be_wasm_stage(targs, int64_t{0}, fx, mc, acc);
      return al_cons([&]() -> AlVal {
        [[maybe_unused]] const auto _x_th_1 = al_head(r);
        [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_i64_const(xa_list_len(targs), _x_th_1);
        [[maybe_unused]] const auto _x_th_3 = xa_be_wasm_argv32(fx, _x_th_2);
        [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_op(int64_t{173}, _x_th_3);
        [[maybe_unused]] const auto _x_th_5 = xa_obj_wasm_call(
          al_nth(int64_t{0}, xa_be_wasm_fn_info("rt_b_error", al_tail(r))),
          _x_th_4
        );
        return xa_obj_wasm_unreachable(_x_th_5);
      }(), al_tail(r));
    } else {
      const auto fnm = xa_be_wasm_trap_fn(kind);
      const auto info = xa_be_wasm_fn_info(fnm, mc);
      (void)([&]() -> AlVal {
        if (al_is_null(info)) {
          throw std::runtime_error(al_str(al_cat("unsupported on wasm32: trap stub ", fnm)));
        } else {
          return true;
        }
      }());
      const auto np = xa_list_len(al_nth(int64_t{1}, info));
      const auto r = xa_be_wasm_ops(
        xa_be_wasm_take_pad(al_tail(args), np, nullptr),
        xa_be_wasm_info_pvts(info),
        fx,
        mc,
        acc
      );
      const auto a1 = xa_obj_wasm_call(al_nth(int64_t{0}, info), al_head(r));
      const auto a2 = al_if(al_is_null(xa_be_wasm_info_rvt(info)), [&]() { return a1; }, [&]() { return xa_obj_wasm_drop(a1); });
      return al_cons(xa_obj_wasm_unreachable(a2), al_tail(r));
    }
  } else if (al_equal(op, "unreachable")) {
    return al_cons(xa_obj_wasm_unreachable(xa_obj_wasm_call(al_nth(int64_t{0}, xa_be_wasm_fn_info("rt_err_type", mc)), acc)), mc);
  } else {
    throw std::runtime_error(al_str(al_cat("unsupported on wasm32: AIR terminator ", op)));
  }
}

/// Lower `switch scrut arm... default` as a compare chain (fixnum keys boxed for val scrutinees).
[[nodiscard]] AlVal xa_be_wasm_emit_switch(auto args, auto bi, auto d, auto fx, auto mc, auto acc) {
  const auto scrut = al_head(args);
  const auto rev_rest = al_reverse(al_tail(args));
  const auto dflt = al_head(rev_rest);
  const auto arms = al_reverse(al_tail(rev_rest));
  const auto valp = al_equal(xa_be_wasm_opty(scrut, fx), "val");
  return xa_be_wasm_switch_arms(scrut, valp, arms, dflt, bi, d, fx, mc, acc);
}

/// Emit each switch arm test, then the default edge.
[[nodiscard]] AlVal xa_be_wasm_switch_arms(auto scrut, auto valp, auto arms, auto dflt, auto bi, auto d, auto fx, auto mc, auto acc) {
  if (al_is_null(arms)) {
    return xa_be_wasm_edge(dflt, bi, d, fx, mc, acc);
  } else {
    const auto arm = al_head(arms);
    const auto key = xa_air_v_op_arg1(arm);
    const auto bref = xa_air_v_op_arg2(arm);
    const auto r0 = xa_be_wasm_op(scrut, int64_t{126}, nullptr, fx, mc, acc);
    const auto r1 = [&]() -> AlVal {
      if (al_is_str(key)) {
        return xa_be_wasm_sym_const(key, al_tail(r0), al_head(r0));
      } else if (al_truthy(valp)) {
        return xa_be_wasm_int_val(key, al_tail(r0), al_head(r0));
      } else {
        return al_cons(xa_obj_wasm_i64_const(key, al_head(r0)), al_tail(r0));
      }
    }();
    const auto r2 = xa_be_wasm_edge(
      bref,
      bi,
      al_fx_add(d, int64_t{1}),
      fx,
      al_tail(r1),
      xa_obj_wasm_if(int64_t{64}, al_cons(int64_t{81}, al_head(r1)))
    );
    return xa_be_wasm_switch_arms(
      scrut,
      valp,
      al_tail(arms),
      dflt,
      bi,
      d,
      fx,
      al_tail(r2),
      xa_obj_wasm_end(al_head(r2))
    );
  }
}

/// Ops the lowering dispatcher implements (used by the fail-closed pre-scan).
[[nodiscard]] AlVal xa_be_wasm_op_supported_p(auto op) {
  return al_or(
    al_equal(op, "h.const"),
    [&]() -> AlVal {
      return al_or(
        al_equal(op, "h.refine"),
        [&]() -> AlVal {
          return al_or(
            al_equal(op, "h.clo.new"),
            [&]() -> AlVal {
              return al_or(
                al_equal(op, "h.arena.enter"),
                [&]() -> AlVal {
                  return al_or(
                    al_equal(op, "h.arena.exit"),
                    [&]() -> AlVal {
                      return al_or(
                        al_equal(op, "h.mv.call"),
                        [&]() -> AlVal {
                          return al_or(
                            al_equal(op, "call"),
                            [&]() -> AlVal {
                              return al_or(
                                al_equal(op, "call.u"),
                                [&]() -> AlVal {
                                  return al_or(
                                    al_equal(op, "call.rt"),
                                    [&]() -> AlVal {
                                      return al_or(
                                        al_equal(op, "call.clo"),
                                        [&]() -> AlVal {
                                          return al_or(
                                            al_equal(op, "call.ext"),
                                            [&]() -> AlVal {
                                              return al_or(
                                                al_equal(op, "call.ext.raw"),
                                                [&]() -> AlVal {
                                                  return al_or(
                                                    al_equal(op, "v.load"),
                                                    [&]() -> AlVal {
                                                      return al_or(
                                                        al_equal(op, "v.store"),
                                                        [&]() -> AlVal {
                                                          return al_or(
                                                            al_equal(op, "v.zeroupper"),
                                                            [&]() -> AlVal {
                                                              return al_or(
                                                                xa_be_wasm_simd_op_p(op),
                                                                [&]() -> AlVal {
                                                                  return ((al_len(op) >= int64_t{2}) &&
                                                                    al_equal(al_sub(op, int64_t{0}, int64_t{2}), "l.") &&
                                                                    (!al_is_null(xa_air_op_info(op))) &&
                                                                    (!(al_equal(op, "l.alloca.dyn"))) &&
                                                                    (!(al_equal(op, "l.load.vol"))) &&
                                                                    (!(al_equal(op, "l.store.vol"))) &&
                                                                    (!(al_equal(op, "l.isa"))));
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
                }
              );
            }
          );
        }
      );
    }
  );
}

/// Return an "unsupported on wasm32" message for the first unsupported construct of a function, or nil.
[[nodiscard]] AlVal xa_be_wasm_fn_unsup(auto fn, auto mc) {
  const auto blks = xa_air_fn_blocks(fn);
  return xa_be_wasm_unsup_blks(blks, int64_t{0}, xa_air_v_nblks(blks), mc);
}

/// Scan blocks for unsupported constructs.
[[nodiscard]] AlVal xa_be_wasm_unsup_blks(auto blks, auto i, auto n, auto mc) {
  if (i >= n) {
    return nullptr;
  } else {
    const auto b = xa_air_v_blk_at(blks, i);
    const auto insts = xa_air_blk_insts(b);
    const auto m1 = xa_be_wasm_unsup_insts(insts, int64_t{0}, xa_air_v_ninsts(insts), mc);
    if (!al_is_null(m1)) {
      return m1;
    } else {
      const auto m2 = xa_be_wasm_unsup_term(xa_air_blk_term(b), mc);
      if (!al_is_null(m2)) {
        return m2;
      } else {
        return xa_be_wasm_unsup_blks(blks, al_fx_add(i, int64_t{1}), n, mc);
      }
    }
  }
}

/// Format a user-facing reason for calling a native-only runtime routine on wasm32.
[[nodiscard]] AlVal xa_be_wasm_unsup_rt_msg(auto nm, auto kind) {
  if (al_equal(nm, "rt_b_xa_try")) {
    return "xa-try";
  } else {
    return al_cat(kind, " to native-only routine ", al_str(nm));
  }
}

/// Scan instructions for unsupported constructs.
[[nodiscard]] AlVal xa_be_wasm_unsup_insts(auto insts, auto i, auto n, auto mc) {
  if (i >= n) {
    return nullptr;
  } else {
    const auto ins = xa_air_v_inst_at(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto args = xa_air_inst_args(ins);
    const auto m = [&]() -> AlVal {
      if (!al_truthy(xa_be_wasm_op_supported_p(op))) {
        return al_cat("AIR-L op ", op);
      } else if (al_truthy(xa_be_wasm_vop_p(op)) &&
        (!(al_equal(op, "v.zeroupper"))) &&
        al_truthy(xa_be_wasm_o(mc, "no-simd"))) {
        return al_cat("SIMD op ", op, " under --wasm-no-simd");
      } else if (al_truthy(xa_be_wasm_vop_p(op)) &&
        al_truthy(xa_be_wasm_v_wide_p(op, args, xa_air_inst_dsts(ins)))) {
        return al_cat(op, " of a vector that is not 128 bits wide");
      } else if (al_equal(op, "l.fence") && al_truthy(xa_air_v_io_fence_ord(args, xa_air_inst_attrs(ins)))) {
        return "native hardware I/O fence";
      } else if (al_equal(op, "call.ext.raw")) {
        return al_cat("native-only call.ext.raw ", al_str(xa_air_v_op_arg1(al_head(args))));
      } else if (al_equal(op, "call.ext")) {
        const auto s = al_str(xa_air_v_op_arg1(al_head(args)));
        const auto imp = al_get(al_get(mc, "imports"), s);
        if (al_is_null(imp) ||
          (!(xa_air_v_op_arg1(al_nth(int64_t{1}, args)) == int64_t{0})) ||
          (!(xa_list_len(al_tail(al_tail(args))) == xa_list_len(al_nth(int64_t{1}, imp))))) {
          return al_cat("undeclared or mismatched host import ", s);
        } else {
          return nullptr;
        }
      } else if (al_equal(op, "call") || al_equal(op, "call.u") || al_equal(op, "call.rt")) {
        const auto nm = xa_air_v_callee_name(args);
        if (al_is_null(xa_be_wasm_fn_info(nm, mc))) {
          return xa_be_wasm_unsup_rt_msg(nm, "call");
        } else {
          return nullptr;
        }
      } else if (al_equal(op, "l.sym.addr")) {
        const auto s = al_str(xa_air_v_op_arg1(al_head(args)));
        if (al_is_null(xa_be_wasm_code_lbl_name(s, mc)) &&
          (!(al_truthy(xa_be_wasm_data_lbl_known_p(s, mc))))) {
          return al_cat("address of native-only symbol ", s);
        } else {
          return nullptr;
        }
      } else if (al_equal(op, "h.clo.new") && al_is_null(al_tail(args))) {
        if (al_is_null(xa_be_a64_clo_lbl(xa_air_v_callee_name(args), al_get(mc, "flm-any")))) {
          return al_cat("closure of ", xa_air_v_callee_name(args));
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    }();
    if (!al_is_null(m)) {
      return m;
    } else {
      return xa_be_wasm_unsup_insts(insts, al_fx_add(i, int64_t{1}), n, mc);
    }
  }
}

/// Scan a terminator for unsupported constructs.
[[nodiscard]] AlVal xa_be_wasm_unsup_term(auto tm, auto mc) {
  if (al_is_null(tm)) {
    return nullptr;
  } else {
    const auto op = al_str(xa_air_term_op(tm));
    const auto args = xa_air_term_args(tm);
    if (al_equal(op, "jump") ||
      al_equal(op, "br") ||
      al_equal(op, "switch") ||
      al_equal(op, "ret") ||
      al_equal(op, "unreachable") ||
      al_equal(op, "tailcall.clo")) {
      return nullptr;
    } else if (al_equal(op, "tailcall") || al_equal(op, "tailcall.u") || al_equal(op, "tailcall.rt")) {
      const auto nm = xa_air_v_callee_name(args);
      if (al_is_null(xa_be_wasm_fn_info(nm, mc))) {
        return xa_be_wasm_unsup_rt_msg(nm, "tail call");
      } else {
        return nullptr;
      }
    } else if (al_equal(op, "trap")) {
      const auto kind = al_str(xa_air_v_op_arg1(al_head(args)));
      if (al_equal(kind, "user") ||
        (!(al_is_null(xa_be_wasm_fn_info(xa_be_wasm_trap_fn(kind), mc))))) {
        return nullptr;
      } else {
        return al_cat("trap stub ", xa_be_wasm_trap_fn(kind));
      }
    } else {
      return al_cat("AIR terminator ", op);
    }
  }
}

/// Is `s` a data label the image will define (runtime/user data, cmod-interned labels, or wasm pseudo labels)?
[[nodiscard]] AlVal xa_be_wasm_data_lbl_known_p(auto s, auto mc) {
  return (!(al_is_null(al_get(al_get(mc, "data-lbls"), s))));
}

/// Assign wasm locals: params first, then block params and instruction destinations, returning (loc lvt next ltypes-rev).
[[nodiscard]] AlVal xa_be_wasm_assign_locals(auto blks, auto i, auto n, auto loc, auto lvt, auto next, auto lts) {
  if (i >= n) {
    return al_list(loc, lvt, next, lts);
  } else {
    const auto b = xa_air_v_blk_at(blks, i);
    const auto r1 = al_if((i == int64_t{0}), [&]() { return al_list(loc, lvt, next, lts); }, [&]() { return xa_be_wasm_assign_params(xa_air_blk_params(b), loc, lvt, next, lts); });
    const auto insts = xa_air_blk_insts(b);
    const auto r2 = xa_be_wasm_assign_dsts(
      insts,
      int64_t{0},
      xa_air_v_ninsts(insts),
      al_nth(int64_t{0}, r1),
      al_nth(int64_t{1}, r1),
      al_nth(int64_t{2}, r1),
      al_nth(int64_t{3}, r1)
    );
    return xa_be_wasm_assign_locals(
      blks,
      al_fx_add(i, int64_t{1}),
      n,
      al_nth(int64_t{0}, r2),
      al_nth(int64_t{1}, r2),
      al_nth(int64_t{2}, r2),
      al_nth(int64_t{3}, r2)
    );
  }
}

/// Assign locals to block parameters.
[[nodiscard]] AlVal xa_be_wasm_assign_params(auto ps, auto loc, auto lvt, auto next, auto lts) {
  if (al_is_null(ps)) {
    return al_list(loc, lvt, next, lts);
  } else {
    const auto nm = xa_air_v_param_name(al_head(ps));
    const auto vt = xa_be_wasm_vt(xa_air_v_param_type(al_head(ps)));
    if (!(al_is_null(al_get(loc, nm)))) {
      return xa_be_wasm_assign_params(al_tail(ps), loc, lvt, next, lts);
    } else {
      return xa_be_wasm_assign_params(
        al_tail(ps),
        al_put(loc, nm, next),
        al_put(lvt, nm, vt),
        al_fx_add(next, int64_t{1}),
        al_cons(vt, lts)
      );
    }
  }
}

/// Assign locals to instruction destinations of a block.
[[nodiscard]] AlVal xa_be_wasm_assign_dsts(auto insts, auto i, auto n, auto loc, auto lvt, auto next, auto lts) {
  if (i >= n) {
    return al_list(loc, lvt, next, lts);
  } else {
    const auto r = xa_be_wasm_assign_dlist(
      xa_air_inst_dsts(xa_air_v_inst_at(insts, i)),
      loc,
      lvt,
      next,
      lts
    );
    return xa_be_wasm_assign_dsts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      al_nth(int64_t{0}, r),
      al_nth(int64_t{1}, r),
      al_nth(int64_t{2}, r),
      al_nth(int64_t{3}, r)
    );
  }
}

/// Assign locals to one destination list.
[[nodiscard]] AlVal xa_be_wasm_assign_dlist(auto ds, auto loc, auto lvt, auto next, auto lts) {
  if (al_is_null(ds)) {
    return al_list(loc, lvt, next, lts);
  } else {
    const auto nm = xa_air_v_dst_name(al_head(ds));
    const auto vt = xa_be_wasm_vt(xa_air_v_dst_type(al_head(ds)));
    if (!(al_is_null(al_get(loc, nm)))) {
      return xa_be_wasm_assign_dlist(al_tail(ds), loc, lvt, next, lts);
    } else {
      return xa_be_wasm_assign_dlist(
        al_tail(ds),
        al_put(loc, nm, next),
        al_put(lvt, nm, vt),
        al_fx_add(next, int64_t{1}),
        al_cons(vt, lts)
      );
    }
  }
}

/// Seed param locals (function params, aliased by the entry block's parameter names).
[[nodiscard]] AlVal xa_be_wasm_seed_params(auto fps, auto eps, auto i, auto loc, auto lvt) {
  if (al_is_null(fps)) {
    return al_cons(loc, lvt);
  } else {
    const auto vt = xa_be_wasm_vt(xa_air_v_param_type(al_head(fps)));
    const auto l1 = al_put(loc, xa_air_v_param_name(al_head(fps)), i);
    const auto v1 = al_put(lvt, xa_air_v_param_name(al_head(fps)), vt);
    const auto l2 = al_if(al_is_pair(eps), [&]() { return al_put(l1, xa_air_v_param_name(al_head(eps)), i); }, [&]() { return l1; });
    const auto v2 = al_if(al_is_pair(eps), [&]() { return al_put(v1, xa_air_v_param_name(al_head(eps)), vt); }, [&]() { return v1; });
    return xa_be_wasm_seed_params(
      al_tail(fps),
      al_if(al_is_pair(eps), [&]() { return al_tail(eps); }, [&]() { return nullptr; }),
      al_fx_add(i, int64_t{1}),
      l2,
      v2
    );
  }
}

/// Peak stage-slot need of one instruction.
[[nodiscard]] AlVal xa_be_wasm_inst_stage(auto ins, auto mc) {
  const auto op = al_str(xa_air_inst_op(ins));
  const auto args = xa_air_inst_args(ins);
  if (al_equal(op, "call.clo") || al_equal(op, "h.mv.call")) {
    return al_fx_sub(xa_list_len(args), int64_t{1});
  } else if (al_equal(op, "call.rt") || al_equal(op, "call") || al_equal(op, "call.u")) {
    if (al_truthy(xa_be_wasm_variadic_p(xa_air_v_callee_name(args), mc))) {
      return al_fx_sub(xa_list_len(args), int64_t{1});
    } else {
      return int64_t{0};
    }
  } else if (al_equal(op, "h.arena.exit")) {
    if (xa_list_len(xa_air_inst_dsts(ins)) > int64_t{1}) {
      return xa_list_len(args);
    } else {
      return int64_t{0};
    }
  } else {
    return int64_t{0};
  }
}

/// Peak stage-slot need of a terminator.
[[nodiscard]] AlVal xa_be_wasm_term_stage(auto tm, auto mc) {
  if (al_is_null(tm)) {
    return int64_t{0};
  } else {
    const auto op = al_str(xa_air_term_op(tm));
    const auto args = xa_air_term_args(tm);
    if (al_equal(op, "tailcall.clo")) {
      return al_fx_sub(xa_list_len(args), int64_t{1});
    } else if (al_equal(op, "tailcall.rt") || al_equal(op, "tailcall") || al_equal(op, "tailcall.u")) {
      if (al_truthy(xa_be_wasm_variadic_p(xa_air_v_callee_name(args), mc))) {
        return al_fx_sub(xa_list_len(args), int64_t{1});
      } else {
        return int64_t{0};
      }
    } else if (al_equal(op, "trap") && al_equal(al_str(xa_air_v_op_arg1(al_head(args))), "user")) {
      return al_fx_sub(xa_list_len(args), int64_t{1});
    } else {
      return int64_t{0};
    }
  }
}

/// Scan a function for stage need, alloca offsets (16-byte aligned), fp.get use and non-tail calls:
/// (S R alloca-map fp-p calls-p).
[[nodiscard]] AlVal xa_be_wasm_scan_fn(auto blks, auto i, auto n, auto mc, auto s, auto r, auto am, auto fpp, auto cp) {
  if (i >= n) {
    return al_list(s, r, am, fpp, cp);
  } else {
    const auto b = xa_air_v_blk_at(blks, i);
    const auto insts = xa_air_blk_insts(b);
    const auto res = xa_be_wasm_scan_insts(insts, int64_t{0}, xa_air_v_ninsts(insts), mc, s, r, am, fpp, cp);
    const auto s2 = [&]() -> AlVal {
      const auto ts = xa_be_wasm_term_stage(xa_air_blk_term(b), mc);
      if (ts > al_nth(int64_t{0}, res)) {
        return ts;
      } else {
        return al_nth(int64_t{0}, res);
      }
    }();
    return xa_be_wasm_scan_fn(
      blks,
      al_fx_add(i, int64_t{1}),
      n,
      mc,
      s2,
      al_nth(int64_t{1}, res),
      al_nth(int64_t{2}, res),
      al_nth(int64_t{3}, res),
      al_nth(int64_t{4}, res)
    );
  }
}

/// True for the AIR ops lowered to a wasm call that keeps the caller's engine frame live while the callee runs
/// (direct, runtime, closure and host import calls; tail calls are terminators and reuse the frame).
[[nodiscard]] AlVal xa_be_wasm_call_op_p(auto op) {
  return (al_equal(op, "call") ||
    al_equal(op, "call.u") ||
    al_equal(op, "call.rt") ||
    al_equal(op, "call.clo") ||
    al_equal(op, "h.mv.call") ||
    al_equal(op, "call.ext") ||
    al_equal(op, "call.ext.raw"));
}

/// Shadow-stack bytes a function that makes calls reserves for its own engine frame: 10 bytes per wasm param or local
/// plus 128, 16-aligned. V8's baseline frames measure about 8.3 bytes per local, so the 960 KiB above the red zone
/// holds less recursion than V8's default 984 KiB stack, and deep Alien recursion raises the recoverable Stack overflow
/// error before the engine could raise an uncatchable RangeError that skips every export-c cleanup.
[[nodiscard]] AlVal xa_be_wasm_native_reserve(auto nvars) {
  return xa_be_wasm_align(al_fx_add(al_fx_mul(int64_t{10}, nvars), int64_t{128}), int64_t{16});
}

/// Scan instructions of one block (see xa-be-wasm-scan-fn).
[[nodiscard]] AlVal xa_be_wasm_scan_insts(auto insts, auto i, auto n, auto mc, auto s, auto r, auto am, auto fpp, auto cp) {
  if (i >= n) {
    return al_list(s, r, am, fpp, cp);
  } else {
    const auto ins = xa_air_v_inst_at(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto st = xa_be_wasm_inst_stage(ins, mc);
    const auto s1 = al_if((st > s), [&]() { return st; }, [&]() { return s; });
    const auto alloca_p = al_equal(op, "l.alloca");
    const auto asz = [&]() -> AlVal {
      if (al_truthy(alloca_p)) {
        const auto a0 = al_head(xa_air_inst_args(ins));
        return xa_be_wasm_align(
          al_if(al_eq(xa_air_v_op_tag(a0), al_sym("imm-i")), [&]() { return xa_air_v_op_arg1(a0); }, [&]() { return int64_t{8}; }),
          int64_t{16}
        );
      } else {
        return int64_t{0};
      }
    }();
    const auto am1 = al_if(al_truthy(alloca_p), [&]() { return al_put(am, xa_air_v_dst_name(al_head(xa_air_inst_dsts(ins))), r); }, [&]() { return am; });
    return xa_be_wasm_scan_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      mc,
      s1,
      al_fx_add(r, asz),
      am1,
      al_or(fpp, [&]() -> AlVal { return al_equal(op, "l.fp.get"); }),
      al_or(cp, [&]() -> AlVal { return xa_be_wasm_call_op_p(op); })
    );
  }
}

/// Map block index -> parameter names (entry block uses its own parameter names, aliased to function params).
[[nodiscard]] AlVal xa_be_wasm_bparams(auto blks, auto i, auto n, auto m) {
  if (i >= n) {
    return m;
  } else {
    return xa_be_wasm_bparams(
      blks,
      al_fx_add(i, int64_t{1}),
      n,
      al_put(m, i, xa_be_wasm_param_names(xa_air_blk_params(xa_air_v_blk_at(blks, i)), nullptr))
    );
  }
}

/// Mark forward targets that need a label and backward targets that need a dispatcher case, excluding entry.
[[nodiscard]] AlVal xa_be_wasm_label_targets(auto succs, auto i, auto min_j, auto marks, auto back) {
  if (al_is_null(succs)) {
    return al_cons(marks, back);
  } else {
    const auto j = al_head(succs);
    if (j <= i) {
      return xa_be_wasm_label_targets(
        al_tail(succs),
        i,
        min_j,
        al_if((j == int64_t{0}), [&]() { return marks; }, [&]() { return al_put(marks, j, true); }),
        al_put(back, j, true)
      );
    } else if (j >= min_j) {
      return xa_be_wasm_label_targets(al_tail(succs), i, min_j, al_put(marks, j, true), back);
    } else {
      return xa_be_wasm_label_targets(al_tail(succs), i, min_j, marks, back);
    }
  }
}

/// Ignore normal fallthroughs and native 2-block loop bodies. An immediate successor of a switch can still be the target of a nested arm.
[[nodiscard]] AlVal xa_be_wasm_label_marks(auto blks, auto infos, auto nlb, auto i, auto n, auto layout) {
  if (i >= n) {
    return layout;
  } else if (!(al_is_null(al_get(nlb, i)))) {
    return xa_be_wasm_label_marks(blks, infos, nlb, al_fx_add(i, int64_t{1}), n, layout);
  } else {
    const auto tm = xa_air_blk_term(xa_air_v_blk_at(blks, i));
    const auto min_j = al_if(((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "switch")), [&]() { return al_fx_add(i, int64_t{1}); }, [&]() { return al_fx_add(i, int64_t{2}); });
    return xa_be_wasm_label_marks(
      blks,
      infos,
      nlb,
      al_fx_add(i, int64_t{1}),
      n,
      xa_be_wasm_label_targets(
        al_nth(int64_t{0}, al_get(infos, i)),
        i,
        min_j,
        al_head(layout),
        al_tail(layout)
      )
    );
  }
}

/// Map each block to the prefix count of used labels through its entry.
[[nodiscard]] AlVal xa_be_wasm_label_levels(auto marks, auto i, auto n, auto level, auto acc) {
  if (i >= n) {
    return acc;
  } else {
    const auto level1 = al_if(al_is_null(al_get(marks, i)), [&]() { return level; }, [&]() { return al_fx_add(level, int64_t{1}); });
    return xa_be_wasm_label_levels(
      marks,
      al_fx_add(i, int64_t{1}),
      n,
      level1,
      al_put(acc, i, level1)
    );
  }
}

/// Assign compact PCs to actual backward targets. The extra innermost block gives entry label depth 0.
[[nodiscard]] AlVal xa_be_wasm_dispatch_plan(auto back, auto levels, auto i, auto n, auto pc, auto routes, auto depths) {
  if (i >= n) {
    return al_cons(routes, al_reverse(depths));
  } else if ((i == int64_t{0}) || (!(al_is_null(al_get(back, i))))) {
    return xa_be_wasm_dispatch_plan(
      back,
      levels,
      al_fx_add(i, int64_t{1}),
      n,
      al_fx_add(pc, int64_t{1}),
      al_put(routes, i, pc),
      al_cons(al_get(levels, i), depths)
    );
  } else {
    return xa_be_wasm_dispatch_plan(back, levels, al_fx_add(i, int64_t{1}), n, pc, routes, depths);
  }
}

/// True when any instruction in block `insts` is a catch/try handler op requiring local-based frame epilogues.
[[nodiscard]] AlVal xa_be_wasm_insts_has_hnd_p(auto insts, auto i, auto n) {
  if (i >= n) {
    return nullptr;
  } else {
    const auto op = al_str(xa_air_inst_op(xa_air_v_inst_at(insts, i)));
    if (al_equal(op, "h.catch.enter") ||
      al_equal(op, "h.catch.exit") ||
      al_equal(op, "l.catch.enter") ||
      al_equal(op, "h.try") ||
      al_equal(op, "l.try")) {
      return true;
    } else {
      return xa_be_wasm_insts_has_hnd_p(insts, al_fx_add(i, int64_t{1}), n);
    }
  }
}

/// True when any block in `blks` is a catch handler or contains a catch/try handler instruction.
[[nodiscard]] AlVal xa_be_wasm_fn_has_hnd_p(auto blks, auto bi, auto nb) {
  if (bi >= nb) {
    return nullptr;
  } else {
    const auto blk = xa_air_v_blk_at(blks, bi);
    const auto insts = xa_air_blk_insts(blk);
    if (al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")) ||
      al_truthy(xa_be_wasm_insts_has_hnd_p(insts, int64_t{0}, xa_air_v_ninsts(insts)))) {
      return true;
    } else {
      return xa_be_wasm_fn_has_hnd_p(blks, al_fx_add(bi, int64_t{1}), nb);
    }
  }
}

/// Build the function context map (locals, liveness, slots, frame layout, structured CFG, bounds plan) for an AIR fn.
[[nodiscard]] AlVal xa_be_wasm_mk_fx(auto fn, auto dm, auto flm, auto rt_p, auto mc) {
  const auto blks0 = xa_air_fn_blocks(fn);
  const auto nb0 = xa_air_v_nblks(blks0);
  const auto has_hnd = xa_be_wasm_fn_has_hnd_p(blks0, int64_t{0}, nb0);
  const auto scfg = xa_be_wasm_scfg_plan(blks0, nb0, has_hnd);
  const auto blks = al_if(al_is_null(scfg), [&]() { return blks0; }, [&]() { return al_nth(int64_t{0}, scfg); });
  const auto nb = xa_air_v_nblks(blks);
  const auto valtbl = xa_air_fn_valtbl(fn);
  const auto fps = xa_air_fn_params(fn);
  const auto np = xa_list_len(fps);
  const auto eps = al_if((nb > int64_t{0}), [&]() { return xa_air_blk_params(xa_air_v_blk_at(blks, int64_t{0})); }, [&]() { return nullptr; });
  const auto sp = xa_be_wasm_seed_params(fps, eps, int64_t{0}, AlMap{}, AlMap{});
  const auto al = xa_be_wasm_assign_locals(blks, int64_t{0}, nb, al_head(sp), al_tail(sp), np, nullptr);
  const auto next = al_nth(int64_t{2}, al);
  const auto uses = xa_be_wasm_kconst_uses(blks, int64_t{0}, nb, AlMap{});
  const auto kcs = xa_be_wasm_kconst_map(blks, nb, al_nth(int64_t{1}, al), dm);
  const auto kc = al_head(kcs);
  const auto lvtbl = al_if((al_len(al_tail(kcs)) == int64_t{0}), [&]() { return valtbl; }, [&]() { return xa_be_wasm_kconst_valtbl(al_map_keys(al_tail(kcs)), valtbl); });
  const auto cfg = xa_be_wasm_cfg_info(blks, lvtbl);
  const auto infos = al_nth(int64_t{2}, cfg);
  const auto nloops = al_if(al_is_null(scfg), [&]() { return xa_be_wasm_nloops(blks, infos, al_nth(int64_t{1}, cfg), nb); }, [&]() { return al_cons(AlMap{}, AlMap{}); });
  const auto layout = [&]() -> AlVal {
    if (al_is_null(scfg)) {
      return xa_be_wasm_label_marks(
        blks,
        infos,
        al_tail(nloops),
        int64_t{0},
        nb,
        al_cons(AlMap{}, AlMap{})
      );
    } else {
      return al_cons(al_nth(int64_t{2}, scfg), AlMap{});
    }
  }();
  const auto levels = al_if(al_is_null(scfg), [&]() { return xa_be_wasm_label_levels(al_head(layout), int64_t{0}, nb, int64_t{0}, AlMap{}); }, [&]() { return AlMap{}; });
  const auto back = al_tail(layout);
  const auto entry_only = ((!al_is_null(scfg)) ||
    al_eq(al_len(back), (al_is_null(al_get(back, int64_t{0})) ? int64_t{0} : int64_t{1})));
  const auto dispatch = al_if(al_truthy(entry_only), [&]() { return nullptr; }, [&]() { return xa_be_wasm_dispatch_plan(back, levels, int64_t{0}, nb, int64_t{0}, AlMap{}, nullptr); });
  const auto livein = xa_be_wasm_live_fix(infos, AlMap{}, nb);
  const auto across = xa_be_wasm_across_all(
    blks,
    infos,
    livein,
    int64_t{0},
    nb,
    lvtbl,
    al_get(mc, "nogc"),
    AlMap{}
  );
  const auto sl = xa_be_wasm_assign_slots(al_map_keys(across), across, AlMap{}, int64_t{0});
  const auto srm = xa_be_wasm_slot_res_map(al_head(sl), across, uses, blks);
  const auto vpair = xa_be_wasm_vpair_plan(blks, nb, al_nth(int64_t{1}, al), valtbl, uses, srm, al_head(sl));
  const auto mchk = xa_be_wasm_mchk_plan(blks, infos, nb, scfg, al_get(mc, "nogc"), valtbl);
  const auto ilb = al_if(al_is_null(scfg), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{4}, scfg); });
  const auto use_tlim8 = ((!(al_truthy(xa_be_wasm_o(mc, "compact")))) &&
    (!al_truthy(rt_p)) &&
    (!al_is_null(ilb)) &&
    (al_len(ilb) > int64_t{0}));
  const auto bparams = xa_be_wasm_bparams(blks, int64_t{0}, nb, AlMap{});
  const auto k = al_tail(sl);
  const auto scan = xa_be_wasm_scan_fn(
    blks,
    int64_t{0},
    nb,
    mc,
    int64_t{0},
    int64_t{0},
    AlMap{},
    nullptr,
    nullptr
  );
  const auto s = al_nth(int64_t{0}, scan);
  const auto r = al_nth(int64_t{1}, scan);
  const auto has_v128 = al_or(
    xa_be_wasm_has_v128_local_p(al_nth(int64_t{3}, al)),
    [&]() -> AlVal {
      return xa_be_wasm_fn_has_sdot_p(blks, int64_t{0}, nb);
    }
  );
  const auto temps = [&]() -> AlVal {
    if (al_truthy(has_v128)) {
      return sexp(
        int64_t{126},
        int64_t{126},
        int64_t{126},
        int64_t{124},
        int64_t{124},
        int64_t{125},
        int64_t{125},
        int64_t{127},
        int64_t{127},
        int64_t{127},
        int64_t{127},
        int64_t{127},
        int64_t{126},
        int64_t{126},
        int64_t{123},
        int64_t{123}
      );
    } else {
      return sexp(
        int64_t{126},
        int64_t{126},
        int64_t{126},
        int64_t{124},
        int64_t{124},
        int64_t{125},
        int64_t{125},
        int64_t{127},
        int64_t{127},
        int64_t{127},
        int64_t{127},
        int64_t{127},
        int64_t{126},
        int64_t{126}
      );
    }
  }();
  const auto nat = al_if(al_truthy(al_nth(int64_t{4}, scan)), [&]() { return xa_be_wasm_native_reserve(al_fx_add(np, al_fx_add(xa_list_len(temps), xa_list_len(al_nth(int64_t{3}, al))))); }, [&]() { return int64_t{0}; });
  const auto framed = al_or(
    (al_fx_add(k, s) > int64_t{0}),
    [&]() -> AlVal {
      return al_or(
        (r > int64_t{0}),
        [&]() -> AlVal {
          return al_or(al_nth(int64_t{3}, scan), [&]() -> AlVal { return (nat > int64_t{0}); });
        }
      );
    }
  );
  const auto rets = xa_air_fn_rets(fn);
  [[maybe_unused]] const auto _x_th_1 = AlMap{};
  [[maybe_unused]] const auto _x_th_2 = xa_be_wasm_mput("name", xa_air_fn_name(fn), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = xa_be_wasm_mput("valtbl", valtbl, _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_be_wasm_mput("kconst", kc, _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = xa_be_wasm_mput("tree", xa_be_wasm_build_trees(blks, nb, kc, srm, al_head(sl)), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = xa_be_wasm_mput("vpair-pos", al_head(vpair), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = xa_be_wasm_mput("dead-add16", al_tail(vpair), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = xa_be_wasm_mput("nloop-hdr", al_head(nloops), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = xa_be_wasm_mput("nloop-body", al_tail(nloops), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = xa_be_wasm_mput("scfg", scfg, _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = xa_be_wasm_mput("in-loop-blks", ilb, _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = xa_be_wasm_mput("use-tlim8", use_tlim8, _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = xa_be_wasm_mput("mchk-skip", al_head(mchk), _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = xa_be_wasm_mput("mchk-span", al_tail(mchk), _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = xa_be_wasm_mput("lvtbl", lvtbl, _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = xa_be_wasm_mput("loc", al_nth(int64_t{0}, al), _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = xa_be_wasm_mput("lvt", al_nth(int64_t{1}, al), _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = xa_be_wasm_mput("ltypes", xa_be_wasm_revcat(temps, al_nth(int64_t{3}, al)), _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = xa_be_wasm_mput("ta", next, _x_th_18);
  [[maybe_unused]] const auto _x_th_20 = xa_be_wasm_mput("tb", al_fx_add(next, int64_t{1}), _x_th_19);
  [[maybe_unused]] const auto _x_th_21 = xa_be_wasm_mput("tc", al_fx_add(next, int64_t{2}), _x_th_20);
  [[maybe_unused]] const auto _x_th_22 = xa_be_wasm_mput("tf", al_fx_add(next, int64_t{3}), _x_th_21);
  [[maybe_unused]] const auto _x_th_23 = xa_be_wasm_mput("tf2", al_fx_add(next, int64_t{4}), _x_th_22);
  [[maybe_unused]] const auto _x_th_24 = xa_be_wasm_mput("tg", al_fx_add(next, int64_t{5}), _x_th_23);
  [[maybe_unused]] const auto _x_th_25 = xa_be_wasm_mput("tg2", al_fx_add(next, int64_t{6}), _x_th_24);
  [[maybe_unused]] const auto _x_th_26 = xa_be_wasm_mput("ti", al_fx_add(next, int64_t{7}), _x_th_25);
  [[maybe_unused]] const auto _x_th_27 = xa_be_wasm_mput("ti2", al_fx_add(next, int64_t{8}), _x_th_26);
  [[maybe_unused]] const auto _x_th_28 = xa_be_wasm_mput("tpc", al_fx_add(next, int64_t{9}), _x_th_27);
  [[maybe_unused]] const auto _x_th_29 = xa_be_wasm_mput("tsb", al_fx_add(next, int64_t{10}), _x_th_28);
  [[maybe_unused]] const auto _x_th_30 = xa_be_wasm_mput("tlow", al_fx_add(next, int64_t{11}), _x_th_29);
  [[maybe_unused]] const auto _x_th_31 = xa_be_wasm_mput("tprev", al_fx_add(next, int64_t{12}), _x_th_30);
  [[maybe_unused]] const auto _x_th_32 = xa_be_wasm_mput("tlim8", al_fx_add(next, int64_t{13}), _x_th_31);
  [[maybe_unused]] const auto _x_th_33 = xa_be_wasm_mput(
    "tv0",
    al_if(al_truthy(has_v128), [&]() { return al_fx_add(next, int64_t{14}); }, [&]() { return nullptr; }),
    _x_th_32
  );
  [[maybe_unused]] const auto _x_th_34 = xa_be_wasm_mput(
    "tv1",
    al_if(al_truthy(has_v128), [&]() { return al_fx_add(next, int64_t{15}); }, [&]() { return nullptr; }),
    _x_th_33
  );
  [[maybe_unused]] const auto _x_th_35 = xa_be_wasm_mput("slots", al_head(sl), _x_th_34);
  [[maybe_unused]] const auto _x_th_36 = xa_be_wasm_mput("slot-res", srm, _x_th_35);
  [[maybe_unused]] const auto _x_th_37 = xa_be_wasm_mput("K", k, _x_th_36);
  [[maybe_unused]] const auto _x_th_38 = xa_be_wasm_mput("S", s, _x_th_37);
  [[maybe_unused]] const auto _x_th_39 = xa_be_wasm_mput("N", al_fx_add(k, s), _x_th_38);
  [[maybe_unused]] const auto _x_th_40 = xa_be_wasm_mput("R", al_fx_add(xa_be_wasm_align(r, int64_t{16}), nat), _x_th_39);
  [[maybe_unused]] const auto _x_th_41 = xa_be_wasm_mput("alloca", al_nth(int64_t{2}, scan), _x_th_40);
  [[maybe_unused]] const auto _x_th_42 = xa_be_wasm_mput("framed", framed, _x_th_41);
  [[maybe_unused]] const auto _x_th_43 = xa_be_wasm_mput("has-hnd", has_hnd, _x_th_42);
  [[maybe_unused]] const auto _x_th_44 = xa_be_wasm_mput(
    "noguard",
    xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "noguard"),
    _x_th_43
  );
  [[maybe_unused]] const auto _x_th_45 = xa_be_wasm_mput("across", across, _x_th_44);
  [[maybe_unused]] const auto _x_th_46 = xa_be_wasm_mput(
    "ssync",
    xa_be_wasm_ssync_skip(blks, infos, nb, across, bparams),
    _x_th_45
  );
  [[maybe_unused]] const auto _x_th_47 = xa_be_wasm_mput("bidx", al_nth(int64_t{1}, cfg), _x_th_46);
  [[maybe_unused]] const auto _x_th_48 = xa_be_wasm_mput("bparams", bparams, _x_th_47);
  [[maybe_unused]] const auto _x_th_49 = xa_be_wasm_mput("nb", nb, _x_th_48);
  [[maybe_unused]] const auto _x_th_50 = xa_be_wasm_mput("back", (al_len(back) > int64_t{0}), _x_th_49);
  [[maybe_unused]] const auto _x_th_51 = xa_be_wasm_mput("dispatch", al_head(dispatch), _x_th_50);
  [[maybe_unused]] const auto _x_th_52 = xa_be_wasm_mput("dispatch-depths", al_tail(dispatch), _x_th_51);
  [[maybe_unused]] const auto _x_th_53 = xa_be_wasm_mput("label-levels", levels, _x_th_52);
  [[maybe_unused]] const auto _x_th_54 = xa_be_wasm_mput("nlabels", al_len(al_head(layout)), _x_th_53);
  [[maybe_unused]] const auto _x_th_55 = xa_be_wasm_mput(
    "res",
    [&]() -> AlVal {
      const auto info = al_if(al_is_null(al_get(mc, "fns")), [&]() { return nullptr; }, [&]() { return xa_be_wasm_fn_info(xa_air_fn_name(fn), mc); });
      if (al_is_null(info)) {
        return xa_be_wasm_res_vts(rets);
      } else {
        return xa_be_wasm_info_rvts(info);
      }
    }(),
    _x_th_54
  );
  [[maybe_unused]] const auto _x_th_56 = xa_be_wasm_mput("rets", rets, _x_th_55);
  [[maybe_unused]] const auto _x_th_57 = xa_be_wasm_mput("dm", dm, _x_th_56);
  [[maybe_unused]] const auto _x_th_58 = xa_be_wasm_mput("flm", flm, _x_th_57);
  return xa_be_wasm_mput("rt-p", rt_p, _x_th_58);
}

/// Emit one block's instructions and terminator, wrapping native 2-block loops in a direct Wasm `loop ... br 0 ... end`.
[[nodiscard]] AlVal xa_be_wasm_emit_blk(auto b, auto bi, auto fx, auto mc, auto acc) {
  const auto hdr = al_get(al_get(fx, "nloop-hdr"), bi);
  const auto body_h = al_get(al_get(fx, "nloop-body"), bi);
  const auto a0 = al_if(al_is_null(hdr), [&]() { return acc; }, [&]() { return xa_obj_wasm_loop(int64_t{64}, acc); });
  const auto insts = xa_air_blk_insts(b);
  const auto r = xa_be_wasm_emit_insts(insts, int64_t{0}, xa_air_v_ninsts(insts), bi, fx, mc, a0);
  const auto tm = xa_air_blk_term(b);
  const auto r1 = [&]() -> AlVal {
    if (al_is_null(tm)) {
      return al_cons(xa_obj_wasm_unreachable(al_head(r)), al_tail(r));
    } else if (!al_is_null(hdr)) {
      return xa_be_wasm_emit_nloop_br(tm, bi, fx, al_tail(r), al_head(r));
    } else if (!al_is_null(body_h)) {
      return xa_be_wasm_emit_nloop_back(tm, body_h, fx, al_tail(r), al_head(r));
    } else {
      return xa_be_wasm_lower_term(tm, bi, fx, al_tail(r), al_head(r));
    }
  }();
  if (al_is_null(body_h)) {
    return r1;
  } else {
    return al_cons(xa_obj_wasm_end(al_head(r1)), al_tail(r1));
  }
}

/// Emit a block's instructions in order (skipping treed or fused-add16 defs, and fusing paired 2x128-bit vector accesses).
[[nodiscard]] AlVal xa_be_wasm_emit_insts(auto insts, auto i, auto n, auto bi, auto fx, auto mc, auto acc) {
  if (i >= n) {
    return al_cons(acc, mc);
  } else {
    const auto ins = xa_air_v_inst_at(insts, i);
    const auto ds = xa_air_inst_dsts(ins);
    const auto dn = al_if((al_is_pair(ds) && al_is_null(al_tail(ds))), [&]() { return xa_air_v_dst_name(al_head(ds)); }, [&]() { return nullptr; });
    if ((!al_is_null(dn)) &&
      ((!(al_is_null(xa_be_wasm_tree_of(dn, fx)))) ||
        (!(al_is_null(al_get(al_get(fx, "dead-add16"), dn)))))) {
      return xa_be_wasm_emit_insts(insts, al_fx_add(i, int64_t{1}), n, bi, fx, mc, acc);
    } else if (!(al_is_null(al_get(al_get(fx, "vpair-pos"), al_fx_add(al_fx_mul(bi, int64_t{4294967296LL}), i))))) {
      const auto r = xa_be_wasm_emit_vpair(
        ins,
        xa_air_v_inst_at(insts, al_fx_add(i, int64_t{1})),
        fx,
        mc,
        acc
      );
      return xa_be_wasm_emit_insts(
        insts,
        al_fx_add(i, int64_t{2}),
        n,
        bi,
        fx,
        al_tail(r),
        al_head(r)
      );
    } else {
      const auto src = xa_air_inst_src(ins);
      const auto acc0 = al_if(((!al_is_null(src)) && (!(al_is_null(xa_be_wasm_o(mc, "dbg"))))), [&]() { return al_cons(al_list(al_sym("dbg"), src), acc); }, [&]() { return acc; });
      const auto r = xa_be_wasm_lower_inst(ins, bi, i, fx, mc, acc0);
      const auto a1 = [&]() -> AlVal {
        if (al_truthy(al_get(fx, "use-tlim8")) &&
          al_truthy(xa_be_wasm_may_grow_p(ins, al_get(al_tail(r), "nogc")))) {
          return xa_obj_wasm_local_set(
            al_get(fx, "tlim8"),
            xa_obj_wasm_global_get(xa_be_wasm_g_lim(int64_t{8}), al_head(r))
          );
        } else {
          return al_head(r);
        }
      }();
      return xa_be_wasm_emit_insts(insts, al_fx_add(i, int64_t{1}), n, bi, fx, al_tail(r), a1);
    }
  }
}

/// Emit all blocks in order, closing a Wasm label only when the next block has one.
[[nodiscard]] AlVal xa_be_wasm_emit_blks(auto blks, auto i, auto n, auto fx, auto mc, auto acc) {
  if (i >= n) {
    return al_cons(acc, mc);
  } else {
    const auto r = xa_be_wasm_emit_blk(xa_air_v_blk_at(blks, i), i, fx, mc, acc);
    const auto close = ((i < al_fx_sub(n, int64_t{1})) &&
      (xa_be_wasm_label_level(fx, i) < xa_be_wasm_label_level(fx, al_fx_add(i, int64_t{1}))));
    const auto a1 = al_if(al_truthy(close), [&]() { return xa_obj_wasm_end(al_head(r)); }, [&]() { return al_head(r); });
    return xa_be_wasm_emit_blks(blks, al_fx_add(i, int64_t{1}), n, fx, al_tail(r), a1);
  }
}

/// Open k nested void blocks.
[[nodiscard]] AlVal xa_be_wasm_open_blocks(auto k, auto acc) {
  if (k <= int64_t{0}) {
    return acc;
  } else {
    return xa_be_wasm_open_blocks(al_fx_sub(k, int64_t{1}), xa_obj_wasm_block(int64_t{64}, acc));
  }
}

/// Force a collection at the slow allocator boundary when the host enables the test mode.
[[nodiscard]] AlVal xa_be_wasm_alloc_pro(auto nm, auto mc, auto acc) {
  if (al_equal(nm, "rt_alloc")) {
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress(), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_if(int64_t{64}, _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_local_get(int64_t{0}, _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = xa_be_wasm_rcall(xa_be_wasm_fidx("rt_alloc_slow", mc), mc, _x_th_4);
    return xa_obj_wasm_end(_x_th_5);
  } else if (al_equal(nm, "rt_b_cons")) {
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress(), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_if(int64_t{64}, _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_local_get(int64_t{0}, _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = xa_obj_wasm_local_get(int64_t{1}, _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = xa_be_wasm_rcall(xa_be_wasm_fidx("rt_cons_slow", mc), mc, _x_th_5);
    return xa_obj_wasm_end(_x_th_6);
  } else if (al_equal(nm, "rt_alloc_slow")) {
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress(), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_if(int64_t{64}, _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_gc_entry", mc), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress_count(), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = xa_obj_wasm_i64_const(int64_t{1}, _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = xa_obj_wasm_op(int64_t{124}, _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = xa_obj_wasm_global_set(xa_be_wasm_g_gc_stress_count(), _x_th_7);
    return xa_obj_wasm_end(_x_th_8);
  } else {
    return acc;
  }
}

/// Enter the loop's first block or the block selected by a previously taken backward edge.
[[nodiscard]] AlVal xa_be_wasm_emit_dispatch(auto fx, auto acc) {
  const auto depths = al_get(fx, "dispatch-depths");
  if (al_is_null(depths)) {
    return acc;
  } else {
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_block(int64_t{64}, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_local_get(al_get(fx, "tpc"), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_br_table(depths, int64_t{0}, _x_th_3);
    return xa_obj_wasm_end(_x_th_4);
  }
}

/// Spill entry parameters that are slot-resident into their shadow slots once after the frame prologue.
[[nodiscard]] AlVal xa_be_wasm_init_slot_params_loop(auto fps, auto eps, auto i, auto srm, auto tsb, auto acc) {
  if (al_is_null(fps)) {
    return acc;
  } else {
    const auto fnm = xa_air_v_param_name(al_head(fps));
    const auto enm = al_if(al_is_pair(eps), [&]() { return xa_air_v_param_name(al_head(eps)); }, [&]() { return nullptr; });
    const auto k1 = al_get(srm, fnm);
    const auto k2 = al_if(((!al_is_null(enm)) && (!(al_equal(enm, fnm)))), [&]() { return al_get(srm, enm); }, [&]() { return nullptr; });
    const auto a1 = [&]() -> AlVal {
      if (al_is_null(k1)) {
        return acc;
      } else {
        [[maybe_unused]] const auto _x_th_1 = acc;
        [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_local_get(tsb, _x_th_1);
        [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_local_get(i, _x_th_2);
        return xa_obj_wasm_mem(int64_t{55}, int64_t{3}, al_fx_mul(int64_t{8}, k1), _x_th_3);
      }
    }();
    const auto a2 = [&]() -> AlVal {
      if (al_is_null(k2)) {
        return a1;
      } else {
        [[maybe_unused]] const auto _x_th_1 = a1;
        [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_local_get(tsb, _x_th_1);
        [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_local_get(i, _x_th_2);
        return xa_obj_wasm_mem(int64_t{55}, int64_t{3}, al_fx_mul(int64_t{8}, k2), _x_th_3);
      }
    }();
    return xa_be_wasm_init_slot_params_loop(
      al_tail(fps),
      al_if(al_is_pair(eps), [&]() { return al_tail(eps); }, [&]() { return nullptr; }),
      al_fx_add(i, int64_t{1}),
      srm,
      tsb,
      a2
    );
  }
}

/// Spill any slot-resident entry parameters into their shadow slots before entering the CFG loop.
[[nodiscard]] AlVal xa_be_wasm_init_slot_params(auto fn, auto fx, auto acc) {
  const auto srm = al_get(fx, "slot-res");
  if (al_is_null(srm) || (al_len(srm) == int64_t{0})) {
    return acc;
  } else {
    const auto blks = xa_air_fn_blocks(fn);
    const auto eps = al_if((xa_air_v_nblks(blks) > int64_t{0}), [&]() { return xa_air_blk_params(xa_air_v_blk_at(blks, int64_t{0})); }, [&]() { return nullptr; });
    return xa_be_wasm_init_slot_params_loop(
      xa_air_fn_params(fn),
      eps,
      int64_t{0},
      srm,
      al_get(fx, "tsb"),
      acc
    );
  }
}

/// Emit the whole function body (prologue + structured reducible CFG or fallback dispatcher), returning (body-rev . mc).
[[nodiscard]] AlVal xa_be_wasm_emit_body(auto fn, auto fx, auto mc) {
  if (!(al_is_null(al_get(fx, "scfg")))) {
    return xa_be_wasm_scfg_emit_body(fn, fx, mc);
  } else {
    const auto blks = xa_air_fn_blocks(fn);
    const auto a0 = xa_be_wasm_init_slot_params(
      fn,
      fx,
      xa_be_wasm_pro(fx, mc, xa_be_wasm_alloc_pro(xa_air_fn_name(fn), mc, nullptr))
    );
    const auto back = al_get(fx, "back");
    const auto a1 = xa_be_wasm_open_blocks(
      al_get(fx, "nlabels"),
      al_if(al_truthy(back), [&]() { return xa_obj_wasm_loop(int64_t{64}, a0); }, [&]() { return a0; })
    );
    const auto r = xa_be_wasm_emit_blks(
      blks,
      int64_t{0},
      al_get(fx, "nb"),
      fx,
      mc,
      xa_be_wasm_emit_dispatch(fx, a1)
    );
    const auto a2 = al_if(al_truthy(back), [&]() { return xa_obj_wasm_end(al_head(r)); }, [&]() { return al_head(r); });
    return al_cons(xa_obj_wasm_unreachable(a2), al_tail(r));
  }
}

/// Compile one AIR function to (list name type-params type-results locals body-rev), threading mc. Dual-width AVX2
/// selects legalize to 2x128-bit SIMD128 loops (failing closed to xa-air-opt-lv-avx2-strip-fn on unsupported shapes);
/// under --wasm-no-simd they strip to 128-bit, scalarize 128-bit copies, and reject any remaining v128 value.
[[nodiscard]] AlVal xa_be_wasm_compile_fn(auto fn00, auto dm, auto flm, auto rt_p, auto mc) {
  const auto ns = xa_be_wasm_o(mc, "no-simd");
  const auto leaf = al_if(al_truthy(rt_p), [&]() { return xa_be_wasm_media_leaf_rec(xa_air_fn_name(fn00), ns); }, [&]() { return nullptr; });
  if (!al_is_null(leaf)) {
    return al_cons(leaf, mc);
  } else {
    const auto fn0 = al_if(al_truthy(ns), [&]() { return xa_air_opt_lv_avx2_strip_fn(fn00); }, [&]() { return xa_be_wasm_w256_fn(fn00, mc); });
    const auto fn1 = al_if(al_truthy(ns), [&]() { return xa_be_wasm_nosimd_fn(fn0); }, [&]() { return fn0; });
    const auto fn = xa_be_wasm_prune_fn(fn1);
    const auto nm = xa_air_fn_name(fn);
    const auto pv = xa_be_wasm_param_vts(xa_air_fn_params(fn), nullptr);
    const auto msg = xa_be_wasm_fn_unsup(fn, mc);
    if (!al_is_null(msg)) {
      throw std::runtime_error(al_str(al_cat("unsupported on wasm32: ", msg, " in ", al_str(nm))));
    } else {
      const auto fx = xa_be_wasm_mk_fx(fn, dm, flm, rt_p, mc);
      (void)([&]() -> AlVal {
        if (al_truthy(ns) &&
          (al_truthy(xa_air_v_in_list_p(int64_t{123}, pv)) ||
            al_truthy(xa_air_v_in_list_p(int64_t{123}, al_get(fx, "res"))) ||
            al_truthy(xa_air_v_in_list_p(int64_t{123}, al_get(fx, "ltypes"))))) {
          throw std::runtime_error(al_str(al_cat("unsupported on wasm32 with --wasm-no-simd: v128 value in ", al_str(nm))));
        } else {
          return true;
        }
      }());
      const auto r = xa_be_wasm_emit_body(fn, fx, mc);
      const auto mc1 = xa_obj_wasm_rec_dbg_vmap(al_tail(r), rt_p, nm, fn, fx, pv);
      return al_cons(al_list(nm, pv, al_get(fx, "res"), al_reverse(al_get(fx, "ltypes")), al_head(r)), mc1);
    }
  }
}

/// Add one reference to each of names in the count map m.
[[nodiscard]] AlVal xa_be_wasm_ns_bump(auto names, auto m) {
  if (al_is_null(names)) {
    return m;
  } else {
    const auto c = al_get(m, al_head(names));
    return xa_be_wasm_ns_bump(
      al_tail(names),
      al_put(m, al_head(names), al_if(al_is_null(c), [&]() { return int64_t{1}; }, [&]() { return al_fx_add(c, int64_t{1}); }))
    );
  }
}

/// --wasm-no-simd use counts of a block's instructions, threading (all references, v.store value references, names
/// defined by 128-bit v.load).
[[nodiscard]] AlVal xa_be_wasm_ns_count_insts(auto insts, auto i, auto n, auto c) {
  if (i >= n) {
    return c;
  } else {
    const auto ins = xa_air_v_inst_at(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto args = xa_air_inst_args(ins);
    const auto d = al_head(xa_air_inst_dsts(ins));
    const auto v = al_if(al_equal(op, "v.store"), [&]() { return al_nth(int64_t{3}, args); }, [&]() { return nullptr; });
    return xa_be_wasm_ns_count_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      al_list(
        xa_be_wasm_ns_bump(xa_be_wasm_ops_vars(args, nullptr), al_nth(int64_t{0}, c)),
        al_if(al_eq(xa_air_v_op_tag(v), al_sym("var")), [&]() { return xa_be_wasm_ns_bump(al_list(al_nth(int64_t{1}, v)), al_nth(int64_t{1}, c)); }, [&]() { return al_nth(int64_t{1}, c); }),
        al_if((al_equal(op, "v.load") && al_truthy(xa_be_wasm_v128_ty_p(xa_air_v_dst_type(d)))), [&]() { return al_put(al_nth(int64_t{2}, c), xa_air_v_dst_name(d), true); }, [&]() { return al_nth(int64_t{2}, c); })
      )
    );
  }
}

/// Use counts of all blocks, terminator operands included.
[[nodiscard]] AlVal xa_be_wasm_ns_count(auto blks, auto i, auto n, auto c) {
  if (i >= n) {
    return c;
  } else {
    const auto b = xa_air_v_blk_at(blks, i);
    const auto insts = xa_air_blk_insts(b);
    const auto c1 = xa_be_wasm_ns_count_insts(insts, int64_t{0}, xa_air_v_ninsts(insts), c);
    const auto tm = xa_air_blk_term(b);
    return xa_be_wasm_ns_count(
      blks,
      al_fx_add(i, int64_t{1}),
      n,
      al_if(al_is_null(tm), [&]() { return c1; }, [&]() { return al_cons(xa_be_wasm_ns_bump(xa_be_wasm_ops_vars(xa_air_term_args(tm), nullptr), al_head(c1)), al_tail(c1)); })
    );
  }
}

/// Whether 128-bit value nm is scalarized: a v.load result whose every reference is a v.store value.
[[nodiscard]] AlVal xa_be_wasm_ns_p(auto nm, auto c) {
  return al_and(
    (!al_is_null(nm)),
    [&]() -> AlVal {
      return al_and(
        al_get(al_nth(int64_t{2}, c), nm),
        [&]() -> AlVal {
          return al_equal(al_get(al_nth(int64_t{0}, c), nm), al_get(al_nth(int64_t{1}, c), nm));
        }
      );
    }
  );
}

/// Rewrite a scalarized v.load (v.store) into two i64 l.load (l.store) at off and off + 8, adding the offset in a
/// fresh i64 when it is not an immediate. Returns (insts-rev . valtbl).
[[nodiscard]] AlVal xa_be_wasm_ns_split(auto ins, auto nm, auto bi, auto i, auto vt, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto ld = al_equal(al_str(xa_air_inst_op(ins)), "v.load");
  const auto off = al_nth(int64_t{2}, args);
  const auto imm = al_eq(xa_air_v_op_tag(off), al_sym("imm-i"));
  const auto tmp = al_cat(al_str(nm), al_cat("%o", al_cat(al_str(bi), al_cat("_", al_str(i)))));
  const auto off8 = al_if(al_truthy(imm), [&]() { return al_list(al_sym("imm-i"), (al_nth(int64_t{1}, off) + int64_t{8})); }, [&]() { return al_list(al_sym("var"), tmp); });
  const auto pre = [&]() -> AlVal {
    if (al_truthy(imm)) {
      return acc;
    } else {
      return al_cons(xa_air_mk_inst(
        al_list(al_list(tmp, "i64")),
        "l.add",
        al_list(off, al_list(al_sym("imm-i"), int64_t{8})),
        nullptr,
        nullptr,
        nullptr
      ), acc);
    }
  }();
  const auto lo = al_cat(al_str(nm), "%lo");
  const auto hi = al_cat(al_str(nm), "%hi");
  const auto ty = al_list(al_sym("imm-type"), "i64");
  const auto base = al_nth(int64_t{1}, args);
  const auto vt0 = al_if(al_truthy(imm), [&]() { return vt; }, [&]() { return xa_be_wasm_mput(tmp, al_list(tmp, "i64", nullptr), vt); });
  const auto vt1 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = vt0;
    [[maybe_unused]] const auto _x_th_2 = xa_be_wasm_mput(lo, al_list(lo, "i64", nullptr), _x_th_1);
    return xa_be_wasm_mput(hi, al_list(hi, "i64", nullptr), _x_th_2);
  }();
  return al_cons([&]() -> AlVal {
    if (al_truthy(ld)) {
      return al_cons(xa_air_mk_inst(
        al_list(al_list(hi, "i64")),
        "l.load",
        al_list(ty, base, off8),
        nullptr,
        nullptr,
        nullptr
      ), al_cons(xa_air_mk_inst(
        al_list(al_list(lo, "i64")),
        "l.load",
        al_list(ty, base, off),
        nullptr,
        nullptr,
        nullptr
      ), pre));
    } else {
      return al_cons(xa_air_mk_inst(
        nullptr,
        "l.store",
        al_list(ty, base, off8, al_list(al_sym("var"), hi)),
        nullptr,
        nullptr,
        nullptr
      ), al_cons(xa_air_mk_inst(
        nullptr,
        "l.store",
        al_list(ty, base, off, al_list(al_sym("var"), lo)),
        nullptr,
        nullptr,
        nullptr
      ), pre));
    }
  }(), vt1);
}

/// Scalarize one block's instructions. Returns (insts-rev . valtbl).
[[nodiscard]] AlVal xa_be_wasm_ns_insts(auto insts, auto i, auto n, auto bi, auto c, auto vt, auto acc) {
  if (i >= n) {
    return al_cons(acc, vt);
  } else {
    const auto ins = xa_air_v_inst_at(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto v = al_nth(int64_t{3}, xa_air_inst_args(ins));
    const auto nm = [&]() -> AlVal {
      if (al_equal(op, "v.load")) {
        return xa_air_v_dst_name(al_head(xa_air_inst_dsts(ins)));
      } else if (al_equal(op, "v.store") && al_eq(xa_air_v_op_tag(v), al_sym("var"))) {
        return al_nth(int64_t{1}, v);
      } else {
        return nullptr;
      }
    }();
    const auto r = al_if(al_truthy(xa_be_wasm_ns_p(nm, c)), [&]() { return xa_be_wasm_ns_split(ins, nm, bi, i, vt, acc); }, [&]() { return al_cons(al_cons(ins, acc), vt); });
    return xa_be_wasm_ns_insts(insts, al_fx_add(i, int64_t{1}), n, bi, c, al_tail(r), al_head(r));
  }
}

/// Scalarize every block. Returns (blocks-rev . valtbl).
[[nodiscard]] AlVal xa_be_wasm_ns_blks(auto blks, auto i, auto n, auto c, auto vt, auto acc) {
  if (i >= n) {
    return al_cons(acc, vt);
  } else {
    const auto b = xa_air_v_blk_at(blks, i);
    const auto insts = xa_air_blk_insts(b);
    const auto r = xa_be_wasm_ns_insts(insts, int64_t{0}, xa_air_v_ninsts(insts), i, c, vt, nullptr);
    const auto b1 = xa_air_mk_blk(
      xa_air_blk_id(b),
      xa_air_blk_name(b),
      xa_air_blk_params(b),
      xa_air_list_to_vec(al_reverse(al_head(r))),
      xa_air_blk_term(b),
      xa_air_blk_attrs(b)
    );
    return xa_be_wasm_ns_blks(blks, al_fx_add(i, int64_t{1}), n, c, al_tail(r), al_cons(b1, acc));
  }
}

/// --wasm-no-simd: lower the 128-bit copies of the runtime (a v.load feeding only v.stores, as in the GC's object
/// moves) to scalar i64 loads and stores; any other vector code is left for the fail-closed pre-scan.
[[nodiscard]] AlVal xa_be_wasm_nosimd_fn(auto fn) {
  const auto blks = xa_air_fn_blocks(fn);
  const auto nb = xa_air_v_nblks(blks);
  const auto c = xa_be_wasm_ns_count(blks, int64_t{0}, nb, al_list(AlMap{}, AlMap{}, AlMap{}));
  if (al_len(al_nth(int64_t{2}, c)) == int64_t{0}) {
    return fn;
  } else {
    const auto r = xa_be_wasm_ns_blks(
      blks,
      int64_t{0},
      nb,
      c,
      [&]() -> AlVal {
        const auto vt = xa_air_fn_valtbl(fn);
        if (al_is_null(vt)) {
          return AlMap{};
        } else {
          return vt;
        }
      }(),
      nullptr
    );
    return xa_air_mk_fn(
      xa_air_fn_name(fn),
      xa_air_fn_params(fn),
      xa_air_fn_rets(fn),
      xa_air_fn_effects(fn),
      xa_air_fn_caps(fn),
      xa_air_list_to_vec(al_reverse(al_head(r))),
      al_tail(r),
      xa_air_fn_valord(fn),
      xa_air_fn_blkidx(fn),
      xa_air_fn_attrs(fn)
    );
  }
}

/// Compile a list of AIR functions, accumulating compiled records (reversed).
[[nodiscard]] AlVal xa_be_wasm_compile_fns(auto fns, auto dm, auto flm, auto rt_p, auto mc, auto acc) {
  if (al_is_null(fns)) {
    return al_cons(acc, mc);
  } else {
    const auto r = xa_be_wasm_compile_fn(al_head(fns), dm, flm, rt_p, mc);
    return xa_be_wasm_compile_fns(
      al_tail(fns),
      dm,
      flm,
      rt_p,
      al_tail(r),
      al_cons(al_head(r), acc)
    );
  }
}

/// (ety lanes lane-bytes bytes) of a 16-byte AIR vector type, failing closed on any other type or width: wasm32
/// SIMD128 has only 128-bit vectors (256-bit AIR vectors are x86-64 AVX only).
[[nodiscard]] AlVal xa_be_wasm_vinfo(auto vty) {
  if (al_is_pair(vty) &&
    al_eq(al_head(vty), al_sym("vec")) &&
    (al_nth(int64_t{3}, xa_be_a64_vec_info(vty)) == int64_t{16})) {
    return xa_be_a64_vec_info(vty);
  } else {
    throw std::runtime_error(al_str(al_cat("unsupported on wasm32: ", al_cat(al_format_sexp(vty), " is not a 128-bit vector type"))));
  }
}

/// Declared AIR type of operand op (a vector variable's (vec T N) type).
[[nodiscard]] AlVal xa_be_wasm_vop_ty(auto op, auto fx) {
  return xa_air_v_op_type(op, al_get(fx, "valtbl"));
}

/// Whether a lane element type is f32 or f64.
[[nodiscard]] AlVal xa_be_wasm_vfl_p(auto ety) {
  return (al_equal(ety, "f32") || al_equal(ety, "f64"));
}

/// SIMD128 sub-opcode of a lane-wise binary AIR op on element type ety, or nil where the op needs an expansion
/// (float and i64 min/max, i8 multiply). Integer compares and min/max are signed.
[[nodiscard]] AlVal xa_be_wasm_vbin_code(auto op, auto ety) {
  const auto k = [&]() -> AlVal {
    if (al_equal(ety, "i8")) {
      return int64_t{0};
    } else if (al_equal(ety, "i16")) {
      return int64_t{1};
    } else if (al_equal(ety, "i32")) {
      return int64_t{2};
    } else if (al_equal(ety, "i64")) {
      return int64_t{3};
    } else if (al_equal(ety, "f32")) {
      return int64_t{4};
    } else {
      return int64_t{5};
    }
  }();
  return xa_be_wasm_str_case(
    op,
    "v.add"(al_nth(k, al_list(
      int64_t{110},
      int64_t{142},
      int64_t{174},
      int64_t{206},
      int64_t{228},
      int64_t{240}
    ))),
    "v.sub"(al_nth(k, al_list(
      int64_t{113},
      int64_t{145},
      int64_t{177},
      int64_t{209},
      int64_t{229},
      int64_t{241}
    ))),
    "v.mul"(al_nth(k, al_list(nullptr, int64_t{149}, int64_t{181}, int64_t{213}, int64_t{230}, int64_t{242}))),
    "v.div"(al_nth(k, al_list(nullptr, nullptr, nullptr, nullptr, int64_t{231}, int64_t{243}))),
    "v.cmpeq"(al_nth(k, al_list(int64_t{35}, int64_t{45}, int64_t{55}, int64_t{214}, int64_t{65}, int64_t{71}))),
    "v.cmpgt"(al_nth(k, al_list(int64_t{39}, int64_t{49}, int64_t{59}, int64_t{217}, int64_t{68}, int64_t{74}))),
    "v.min"(al_nth(k, al_list(int64_t{118}, int64_t{150}, int64_t{182}, nullptr, nullptr, nullptr))),
    "v.max"(al_nth(k, al_list(int64_t{120}, int64_t{152}, int64_t{184}, nullptr, nullptr, nullptr))),
    "v.and"(int64_t{78}),
    "v.or"(int64_t{80}),
    "v.xor"(int64_t{81}),
    else_(nullptr)
  );
}

/// Push vector operands x then y and apply SIMD128 sub-opcode code. Returns (acc . mc).
[[nodiscard]] AlVal xa_be_wasm_vpush2(auto x, auto y, auto code, auto fx, auto mc, auto acc) {
  const auto r0 = xa_be_wasm_op(x, int64_t{123}, nullptr, fx, mc, acc);
  const auto r1 = xa_be_wasm_op(y, int64_t{123}, nullptr, fx, al_tail(r0), al_head(r0));
  return al_cons(xa_obj_wasm_simd(code, al_head(r1)), al_tail(r1));
}

/// pmin/pmax sub-opcode for f32/f64 lanes, applied to (b, a): pmin(b, a) = (a < b) ? a : b and pmax(b, a) =
/// (a > b) ? a : b, exactly AIR float v.min/v.max (b on NaN or equal lanes, like minps/maxps with a as destination).
[[nodiscard]] AlVal xa_be_wasm_vfmm_code(auto min_p, auto ety) {
  if (al_equal(ety, "f32")) {
    if (al_truthy(min_p)) {
      return int64_t{234};
    } else {
      return int64_t{235};
    }
  } else if (al_truthy(min_p)) {
    return int64_t{246};
  } else {
    return int64_t{247};
  }
}

/// i64x2 signed min/max: v128.bitselect(a, b, i64x2.gt_s(b, a)) for min, bitselect(a, b, gt_s(a, b)) for max.
[[nodiscard]] AlVal xa_be_wasm_emit_v_i64mm(auto min_p, auto a, auto b, auto fx, auto mc, auto acc) {
  const auto r0 = xa_be_wasm_op(a, int64_t{123}, nullptr, fx, mc, acc);
  const auto r1 = xa_be_wasm_op(b, int64_t{123}, nullptr, fx, al_tail(r0), al_head(r0));
  const auto r2 = al_if(al_truthy(min_p), [&]() { return xa_be_wasm_vpush2(b, a, int64_t{217}, fx, al_tail(r1), al_head(r1)); }, [&]() { return xa_be_wasm_vpush2(a, b, int64_t{217}, fx, al_tail(r1), al_head(r1)); });
  return al_cons(xa_obj_wasm_simd(int64_t{82}, al_head(r2)), al_tail(r2));
}

/// i8x16 wrapping multiply: the even (low) bytes of the i16x8.extmul_low/high_i8x16_s products, by one shuffle.
[[nodiscard]] AlVal xa_be_wasm_emit_v_i8mul(auto a, auto b, auto fx, auto mc, auto acc) {
  const auto r0 = xa_be_wasm_vpush2(a, b, int64_t{156}, fx, mc, acc);
  const auto r1 = xa_be_wasm_vpush2(a, b, int64_t{157}, fx, al_tail(r0), al_head(r0));
  return al_cons(xa_obj_wasm_simd_bytes(
    int64_t{13},
    al_list(
      int64_t{0},
      int64_t{2},
      int64_t{4},
      int64_t{6},
      int64_t{8},
      int64_t{10},
      int64_t{12},
      int64_t{14},
      int64_t{16},
      int64_t{18},
      int64_t{20},
      int64_t{22},
      int64_t{24},
      int64_t{26},
      int64_t{28},
      int64_t{30}
    ),
    al_head(r1)
  ), al_tail(r1));
}

/// Push a lane-wise binary v.* op (add sub mul div min max and or xor cmpeq cmpgt) onto the Wasm stack, keeping
/// the exact AIR operand order of every float op so NaN payload selection matches the scalar -O1 code.
[[nodiscard]] AlVal xa_be_wasm_push_vbin(auto ins, auto op, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto a = al_nth(int64_t{0}, args);
  const auto b = al_nth(int64_t{1}, args);
  const auto ety = al_nth(int64_t{0}, xa_be_wasm_vinfo(xa_be_wasm_vop_ty(a, fx)));
  const auto code = xa_be_wasm_vbin_code(op, ety);
  const auto mm = (al_equal(op, "v.min") || al_equal(op, "v.max"));
  if (!al_is_null(code)) {
    return xa_be_wasm_vpush2(a, b, code, fx, mc, acc);
  } else if (al_truthy(mm) && al_truthy(xa_be_wasm_vfl_p(ety))) {
    return xa_be_wasm_vpush2(b, a, xa_be_wasm_vfmm_code(al_equal(op, "v.min"), ety), fx, mc, acc);
  } else if (al_truthy(mm) && al_equal(ety, "i64")) {
    return xa_be_wasm_emit_v_i64mm(al_equal(op, "v.min"), a, b, fx, mc, acc);
  } else if (al_equal(op, "v.mul") && al_equal(ety, "i8")) {
    return xa_be_wasm_emit_v_i8mul(a, b, fx, mc, acc);
  } else {
    throw std::runtime_error(al_str(al_cat("unsupported on wasm32: ", al_cat(op, al_cat(" on ", ety)))));
  }
}

/// Lower a lane-wise binary v.* op into its v128 destination.
[[nodiscard]] AlVal xa_be_wasm_emit_vbin(auto ins, auto op, auto fx, auto mc, auto acc) {
  const auto d0 = xa_air_v_dst_name(al_head(xa_air_inst_dsts(ins)));
  const auto r = xa_be_wasm_push_vbin(ins, op, fx, mc, acc);
  return al_cons(xa_be_wasm_set(d0, int64_t{123}, fx, al_head(r)), al_tail(r));
}

/// Push `v.sqrt` of `(vec f32 4)` (`f32x4.sqrt`, 227) or `(vec f64 2)` (`f64x2.sqrt`, 239) onto the Wasm stack.
[[nodiscard]] AlVal xa_be_wasm_push_vsqrt(auto ins, auto fx, auto mc, auto acc) {
  const auto src = al_head(xa_air_inst_args(ins));
  const auto ety = al_nth(int64_t{0}, xa_be_wasm_vinfo(xa_be_wasm_vop_ty(src, fx)));
  const auto code = [&]() -> AlVal {
    if (al_equal(ety, "f32")) {
      return int64_t{227};
    } else if (al_equal(ety, "f64")) {
      return int64_t{239};
    } else {
      throw std::runtime_error(al_str(al_cat("unsupported on wasm32: v.sqrt on ", ety)));
    }
  }();
  const auto r = xa_be_wasm_op(src, int64_t{123}, nullptr, fx, mc, acc);
  return al_cons(xa_obj_wasm_simd(code, al_head(r)), al_tail(r));
}

/// Lower `v.sqrt` into its v128 destination, lane-wise IEEE-754 exactly like `l.fsqrt`.
[[nodiscard]] AlVal xa_be_wasm_emit_vsqrt(auto ins, auto fx, auto mc, auto acc) {
  const auto d0 = xa_air_v_dst_name(al_head(xa_air_inst_dsts(ins)));
  const auto r = xa_be_wasm_push_vsqrt(ins, fx, mc, acc);
  return al_cons(xa_be_wasm_set(d0, int64_t{123}, fx, al_head(r)), al_tail(r));
}

/// Push lane k of float vector op as an f64 (f32 lanes promoted exactly). Returns (acc . mc).
[[nodiscard]] AlVal xa_be_wasm_vlane_f64(auto op, auto ety, auto k, auto fx, auto mc, auto acc) {
  const auto r = xa_be_wasm_op(op, int64_t{123}, nullptr, fx, mc, acc);
  return al_cons(al_if(al_equal(ety, "f32"), [&]() { return al_cons(int64_t{187}, xa_obj_wasm_simd_lane(int64_t{31}, k, al_head(r))); }, [&]() { return xa_obj_wasm_simd_lane(int64_t{33}, k, al_head(r)); }), al_tail(r));
}

/// Push lane k of integer vector op as an i64, sign-extended from the lane width. Returns (acc . mc).
[[nodiscard]] AlVal xa_be_wasm_vlane_i64(auto op, auto ety, auto k, auto fx, auto mc, auto acc) {
  const auto r = xa_be_wasm_op(op, int64_t{123}, nullptr, fx, mc, acc);
  return al_cons(xa_be_wasm_str_case(
    ety,
    "i8"(al_cons(int64_t{172}, xa_obj_wasm_simd_lane(int64_t{21}, k, al_head(r)))),
    "i16"(al_cons(int64_t{172}, xa_obj_wasm_simd_lane(int64_t{24}, k, al_head(r)))),
    "i32"(al_cons(int64_t{172}, xa_obj_wasm_simd_lane(int64_t{27}, k, al_head(r)))),
    else_(xa_obj_wasm_simd_lane(int64_t{29}, k, al_head(r)))
  ), al_tail(r));
}

/// Prepend n lanes of the eb-byte little-endian two's-complement image of integer v (v128.const immediate bytes).
[[nodiscard]] AlVal xa_be_wasm_vconst_rep(auto v, auto eb, auto n, auto acc) {
  if (n <= int64_t{0}) {
    return acc;
  } else {
    return xa_be_wasm_vconst_rep(v, eb, al_fx_sub(n, int64_t{1}), xa_obj_wasm_le(v, eb, acc));
  }
}

/// Lower v.broadcast: an integer immediate on integer lanes becomes v128.const (the low lane bits of the value), any
/// other source a splat (i64 sources wrapped to i32 for i8/i16/i32 lanes, which keeps the low lane bits exactly).
[[nodiscard]] AlVal xa_be_wasm_emit_vbcast(auto ins, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto has_ty = al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-type"));
  const auto src = al_if(al_truthy(has_ty), [&]() { return al_nth(int64_t{1}, args); }, [&]() { return al_head(args); });
  const auto d = al_head(xa_air_inst_dsts(ins));
  const auto vi = xa_be_wasm_vinfo(al_if(al_truthy(has_ty), [&]() { return xa_air_v_op_arg1(al_head(args)); }, [&]() { return xa_air_v_dst_type(d); }));
  const auto ety = al_nth(int64_t{0}, vi);
  const auto fl = xa_be_wasm_vfl_p(ety);
  const auto r = [&]() -> AlVal {
    if (al_eq(xa_air_v_op_tag(src), al_sym("imm-i")) && (!al_truthy(fl))) {
      return al_cons(xa_be_wasm_vconst_rep(
        xa_air_v_op_arg1(src),
        al_nth(int64_t{2}, vi),
        al_nth(int64_t{1}, vi),
        xa_obj_wasm_simd(int64_t{12}, acc)
      ), mc);
    } else {
      const auto r0 = xa_be_wasm_op(
        src,
        [&]() -> AlVal {
          if (al_equal(ety, "f64")) {
            return int64_t{124};
          } else if (al_equal(ety, "f32")) {
            return int64_t{125};
          } else {
            return int64_t{126};
          }
        }(),
        nullptr,
        fx,
        mc,
        acc
      );
      const auto a0 = al_if((al_truthy(fl) || al_equal(ety, "i64")), [&]() { return al_head(r0); }, [&]() { return al_cons(int64_t{167}, al_head(r0)); });
      return al_cons(xa_obj_wasm_simd(
        xa_be_wasm_str_case(
          ety,
          "i8"(int64_t{15}),
          "i16"(int64_t{16}),
          "i32"(int64_t{17}),
          "i64"(int64_t{18}),
          "f32"(int64_t{19}),
          else_(int64_t{20})
        ),
        a0
      ), al_tail(r0));
    }
  }();
  return al_cons(xa_be_wasm_set(xa_air_v_dst_name(d), int64_t{123}, fx, al_head(r)), al_tail(r));
}

/// Lower v.extract of scalar lane k: integer lanes sign-extended into the i64 local (the canonical narrow form, as
/// AArch64 SMOV), float lanes into their f32/f64 local. Vector-part extraction needs a 256-bit source and fails closed.
[[nodiscard]] AlVal xa_be_wasm_emit_vextract(auto ins, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto rem = al_if(al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-type")), [&]() { return al_tail(args); }, [&]() { return args; });
  const auto src = al_nth(int64_t{0}, rem);
  const auto k = xa_air_v_op_arg1(al_nth(int64_t{1}, rem));
  const auto d = al_head(xa_air_inst_dsts(ins));
  const auto vi = xa_be_wasm_vinfo(xa_be_wasm_vop_ty(src, fx));
  const auto ety = al_nth(int64_t{0}, vi);
  const auto chk = [&]() -> AlVal {
    if (al_is_pair(xa_air_v_dst_type(d)) ||
      (!al_is_int(k)) ||
      (k < int64_t{0}) ||
      (k >= al_nth(int64_t{1}, vi))) {
      throw std::runtime_error(al_str(al_cat("unsupported on wasm32: v.extract lane ", al_format_sexp(al_nth(int64_t{1}, rem)))));
    } else {
      return true;
    }
  }();
  const auto r = al_if(al_truthy(xa_be_wasm_vfl_p(ety)), [&]() { return xa_be_wasm_op(src, int64_t{123}, nullptr, fx, mc, acc); }, [&]() { return xa_be_wasm_vlane_i64(src, ety, k, fx, mc, acc); });
  const auto pr = [&]() -> AlVal {
    if (al_equal(ety, "f32")) {
      return al_cons(int64_t{125}, xa_obj_wasm_simd_lane(int64_t{31}, k, al_head(r)));
    } else if (al_equal(ety, "f64")) {
      return al_cons(int64_t{124}, xa_obj_wasm_simd_lane(int64_t{33}, k, al_head(r)));
    } else {
      return al_cons(int64_t{126}, al_head(r));
    }
  }();
  return al_cons(xa_be_wasm_set(xa_air_v_dst_name(d), al_head(pr), fx, al_tail(pr)), al_tail(r));
}

/// Lower v.movemask: the lane sign bits in lane order (bit i from lane i, like pmovmskb / movmskps) through
/// i8x16/i16x8/i32x4/i64x2.bitmask, zero-extended to the i64 destination.
[[nodiscard]] AlVal xa_be_wasm_emit_vmovemask(auto ins, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto src = al_if(al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-type")), [&]() { return al_nth(int64_t{1}, args); }, [&]() { return al_head(args); });
  const auto ety = al_nth(int64_t{0}, xa_be_wasm_vinfo(xa_be_wasm_vop_ty(src, fx)));
  const auto code = [&]() -> AlVal {
    if (al_equal(ety, "i8")) {
      return int64_t{100};
    } else if (al_equal(ety, "i16")) {
      return int64_t{132};
    } else if (al_equal(ety, "i32") || al_equal(ety, "f32")) {
      return int64_t{164};
    } else {
      return int64_t{196};
    }
  }();
  const auto r = xa_be_wasm_op(src, int64_t{123}, nullptr, fx, mc, acc);
  return al_cons(xa_be_wasm_set(
    xa_air_v_dst_name(al_head(xa_air_inst_dsts(ins))),
    int64_t{126},
    fx,
    al_cons(int64_t{173}, xa_obj_wasm_simd(code, al_head(r)))
  ), al_tail(r));
}

/// Lower v.widen of the low lanes to double width (the verified forms): i64x2.extend_low_i32x4_s for i32 -> i64 and
/// f64x2.promote_low_f32x4 for f32 -> f64.
[[nodiscard]] AlVal xa_be_wasm_emit_vwiden(auto ins, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto has_ty = al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-type"));
  const auto src = al_if(al_truthy(has_ty), [&]() { return al_nth(int64_t{1}, args); }, [&]() { return al_head(args); });
  const auto d = al_head(xa_air_inst_dsts(ins));
  const auto dety = al_nth(int64_t{0}, xa_be_wasm_vinfo(al_if(al_truthy(has_ty), [&]() { return xa_air_v_op_arg1(al_head(args)); }, [&]() { return xa_air_v_dst_type(d); })));
  const auto sety = al_nth(int64_t{0}, xa_be_wasm_vinfo(xa_be_wasm_vop_ty(src, fx)));
  const auto code = [&]() -> AlVal {
    if (al_equal(dety, "i64") && al_equal(sety, "i32")) {
      return int64_t{199};
    } else if (al_equal(dety, "f64") && al_equal(sety, "f32")) {
      return int64_t{95};
    } else {
      throw std::runtime_error(al_str(al_cat("unsupported on wasm32: v.widen ", al_cat(sety, al_cat(" -> ", dety)))));
    }
  }();
  const auto r = xa_be_wasm_op(src, int64_t{123}, nullptr, fx, mc, acc);
  return al_cons(xa_be_wasm_set(
    xa_air_v_dst_name(d),
    int64_t{123},
    fx,
    xa_obj_wasm_simd(code, al_head(r))
  ), al_tail(r));
}

/// Fold integer lanes k..n-1 of src into the i64 accumulator local tb with reduction rop (min/max select the lane
/// on lane < acc / lane > acc, as the AArch64 csel fold).
[[nodiscard]] AlVal xa_be_wasm_vred_i(auto rop, auto src, auto ety, auto k, auto n, auto fx, auto mc, auto acc) {
  if (k >= n) {
    return al_cons(acc, mc);
  } else {
    const auto tb = al_get(fx, "tb");
    const auto tc = al_get(fx, "tc");
    const auto r = xa_be_wasm_vlane_i64(src, ety, k, fx, mc, acc);
    const auto a1 = [&]() -> AlVal {
      if (al_equal(rop, "min") || al_equal(rop, "max")) {
        return xa_be_wasm_asm(
          al_head(r),
          lset(tc),
          lget(tc),
          lget(tb),
          lget(tc),
          lget(tb),
          op((al_equal(rop, "min") ? int64_t{83} : int64_t{85})),
          select(),
          lset(tb)
        );
      } else {
        return xa_be_wasm_asm(
          al_head(r),
          lget(tb),
          op(
            xa_be_wasm_str_case(
              rop,
              "mul"(int64_t{126}),
              "and"(int64_t{131}),
              "or"(int64_t{132}),
              "xor"(int64_t{133}),
              "add"(int64_t{124}),
              else_(al_error(al_cat("unsupported on wasm32: v.reduce ", rop)))
            )
          ),
          lset(tb)
        );
      }
    }();
    return xa_be_wasm_vred_i(rop, src, ety, al_fx_add(k, int64_t{1}), n, fx, al_tail(r), a1);
  }
}

/// Fold float lanes k..n-1 of src into the f64 accumulator local tf: add/mul in lane order, min/max keeping a NaN
/// accumulator, else taking a NaN lane, else the ordered min/max (the AArch64 kit's fold, bit for bit).
[[nodiscard]] AlVal xa_be_wasm_vred_f(auto rop, auto src, auto ety, auto k, auto n, auto fx, auto mc, auto acc) {
  if (k >= n) {
    return al_cons(acc, mc);
  } else {
    const auto tf = al_get(fx, "tf");
    const auto tf2 = al_get(fx, "tf2");
    const auto r = xa_be_wasm_vlane_f64(src, ety, k, fx, mc, acc);
    const auto a1 = [&]() -> AlVal {
      if (al_equal(rop, "min") || al_equal(rop, "max")) {
        return xa_be_wasm_asm(
          al_head(r),
          lset(tf2),
          lget(tf),
          lget(tf2),
          lget(tf),
          lget(tf),
          op(int64_t{98}),
          lget(tf),
          lget(tf2),
          op((al_equal(rop, "min") ? int64_t{101} : int64_t{102})),
          op(int64_t{114}),
          select(),
          lset(tf)
        );
      } else {
        return xa_be_wasm_asm(
          al_head(r),
          lset(tf2),
          lget(tf),
          lget(tf2),
          op(
            xa_be_wasm_str_case(
              rop,
              "mul"(int64_t{162}),
              "add"(int64_t{160}),
              else_(al_error(al_cat("unsupported on wasm32: v.reduce ", rop)))
            )
          ),
          lset(tf)
        );
      }
    }();
    return xa_be_wasm_vred_f(rop, src, ety, al_fx_add(k, int64_t{1}), n, fx, al_tail(r), a1);
  }
}

/// Keep the reduction accumulator on the stack in lane order, including f32's wide intermediate.
[[nodiscard]] AlVal xa_be_wasm_vred_stack(auto code, auto src, auto ety, auto k, auto n, auto fx, auto mc, auto acc) {
  if (k >= n) {
    return al_cons(acc, mc);
  } else {
    const auto r = al_if(al_truthy(xa_be_wasm_vfl_p(ety)), [&]() { return xa_be_wasm_vlane_f64(src, ety, k, fx, mc, acc); }, [&]() { return xa_be_wasm_vlane_i64(src, ety, k, fx, mc, acc); });
    return xa_be_wasm_vred_stack(
      code,
      src,
      ety,
      al_fx_add(k, int64_t{1}),
      n,
      fx,
      al_tail(r),
      al_if((k == int64_t{0}), [&]() { return al_head(r); }, [&]() { return al_cons(code, al_head(r)); })
    );
  }
}

/// Select a stack-fold instruction only where the scalar lane order and operand types stay unchanged.
[[nodiscard]] AlVal xa_be_wasm_vred_stack_op(auto rop, auto ety) {
  if (al_truthy(xa_be_wasm_vfl_p(ety))) {
    return xa_be_wasm_str_case(rop, "add"(int64_t{160}), "mul"(int64_t{162}), else_(nullptr));
  } else {
    return xa_be_wasm_str_case(
      rop,
      "add"(int64_t{124}),
      "mul"(int64_t{126}),
      "and"(int64_t{131}),
      "or"(int64_t{132}),
      "xor"(int64_t{133}),
      else_(nullptr)
    );
  }
}

/// Lower v.reduce (add mul and or xor min max, default add) of all lanes in lane order: integer lanes in i64 then
/// wrapped to the lane width, float lanes in f64 with one final rounding for f32.
[[nodiscard]] AlVal xa_be_wasm_emit_vreduce(auto ins, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto has_rop = al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-sym"));
  const auto rop = al_if(al_truthy(has_rop), [&]() { return al_string_downcase(al_str(xa_air_v_op_arg1(al_head(args)))); }, [&]() { return "add"; });
  const auto rem = al_if(al_truthy(has_rop), [&]() { return al_tail(args); }, [&]() { return args; });
  const auto src = al_if(al_eq(xa_air_v_op_tag(al_head(rem)), al_sym("imm-type")), [&]() { return al_nth(int64_t{1}, rem); }, [&]() { return al_head(rem); });
  const auto vi = xa_be_wasm_vinfo(xa_be_wasm_vop_ty(src, fx));
  const auto ety = al_nth(int64_t{0}, vi);
  const auto d0 = xa_air_v_dst_name(al_head(xa_air_inst_dsts(ins)));
  const auto code = xa_be_wasm_vred_stack_op(rop, ety);
  if (!al_is_null(code)) {
    const auto r = xa_be_wasm_vred_stack(code, src, ety, int64_t{0}, al_nth(int64_t{1}, vi), fx, mc, acc);
    const auto a = al_head(r);
    return al_cons([&]() -> AlVal {
      if (al_equal(ety, "f32")) {
        return xa_be_wasm_set(d0, int64_t{125}, fx, al_cons(int64_t{182}, a));
      } else if (al_equal(ety, "f64")) {
        return xa_be_wasm_set(d0, int64_t{124}, fx, a);
      } else {
        return xa_be_wasm_set(d0, int64_t{126}, fx, xa_be_wasm_wrap(ety, a));
      }
    }(), al_tail(r));
  } else if (al_truthy(xa_be_wasm_vfl_p(ety))) {
    const auto tf = al_get(fx, "tf");
    const auto r0 = xa_be_wasm_vlane_f64(src, ety, int64_t{0}, fx, mc, acc);
    const auto r1 = xa_be_wasm_vred_f(
      rop,
      src,
      ety,
      int64_t{1},
      al_nth(int64_t{1}, vi),
      fx,
      al_tail(r0),
      xa_obj_wasm_local_set(tf, al_head(r0))
    );
    const auto a2 = xa_obj_wasm_local_get(tf, al_head(r1));
    return al_cons(al_if(al_equal(ety, "f32"), [&]() { return xa_be_wasm_set(d0, int64_t{125}, fx, al_cons(int64_t{182}, a2)); }, [&]() { return xa_be_wasm_set(d0, int64_t{124}, fx, a2); }), al_tail(r1));
  } else {
    const auto tb = al_get(fx, "tb");
    const auto r0 = xa_be_wasm_vlane_i64(src, ety, int64_t{0}, fx, mc, acc);
    const auto r1 = xa_be_wasm_vred_i(
      rop,
      src,
      ety,
      int64_t{1},
      al_nth(int64_t{1}, vi),
      fx,
      al_tail(r0),
      xa_obj_wasm_local_set(tb, al_head(r0))
    );
    return al_cons(xa_be_wasm_set(
      d0,
      int64_t{126},
      fx,
      xa_be_wasm_wrap(ety, xa_obj_wasm_local_get(tb, al_head(r1)))
    ), al_tail(r1));
  }
}

/// SIMD128-lowered v.* ops beyond v.load / v.store / v.zeroupper (used by the fail-closed pre-scan).
[[nodiscard]] AlVal xa_be_wasm_simd_op_p(auto op) {
  return (al_equal(op, "v.add") ||
    al_equal(op, "v.sub") ||
    al_equal(op, "v.mul") ||
    al_equal(op, "v.min") ||
    al_equal(op, "v.max") ||
    al_equal(op, "v.and") ||
    al_equal(op, "v.or") ||
    al_equal(op, "v.xor") ||
    al_equal(op, "v.cmpeq") ||
    al_equal(op, "v.cmpgt") ||
    al_equal(op, "v.fma") ||
    al_equal(op, "v.sdot") ||
    al_equal(op, "v.broadcast") ||
    al_equal(op, "v.extract") ||
    al_equal(op, "v.movemask") ||
    al_equal(op, "v.widen") ||
    al_equal(op, "v.reduce") ||
    al_equal(op, "v.div") ||
    al_equal(op, "v.sqrt") ||
    al_equal(op, "v.f16.widen") ||
    al_equal(op, "v.f16.narrow"));
}

/// Whether op is a v.* vector op (the fail-closed pre-scan width-checks every one of them).
[[nodiscard]] AlVal xa_be_wasm_vop_p(auto op) {
  return (al_is_str(op) &&
    (al_len(op) > int64_t{2}) &&
    al_equal(al_sub(op, int64_t{0}, int64_t{2}), "v."));
}

/// Whether vector type ty is a 16-byte (vec T N), the only width SIMD128 holds in one v128.
[[nodiscard]] AlVal xa_be_wasm_v128_ty_p(auto ty) {
  return (al_is_pair(ty) &&
    al_eq(al_head(ty), al_sym("vec")) &&
    (al_nth(int64_t{3}, xa_be_a64_vec_info(ty)) == int64_t{16}));
}

/// Whether any vector type among the dsts types is not 16 bytes wide.
[[nodiscard]] AlVal xa_be_wasm_v_wide_dsts_p(auto dsts) {
  if (al_is_null(dsts)) {
    return nullptr;
  } else if (al_truthy(xa_be_wasm_v_wide_ty_p(xa_air_v_dst_type(al_head(dsts))))) {
    return true;
  } else {
    return xa_be_wasm_v_wide_dsts_p(al_tail(dsts));
  }
}

/// Whether ty is a (vec T N) type that is not 16 bytes wide (scalar types are never wide).
[[nodiscard]] AlVal xa_be_wasm_v_wide_ty_p(auto ty) {
  return (al_is_pair(ty) &&
    al_eq(al_head(ty), al_sym("vec")) &&
    (!al_truthy(xa_be_wasm_v128_ty_p(ty))));
}

/// Whether v.* op names a vector type SIMD128 cannot hold: a v.load / v.store whose leading imm-type is not a 16-byte
/// vector, any other v.* op whose leading imm-type or result is a vector of another width (every vector operand is
/// some v.* op's result, so checking all of them covers every operand too).
[[nodiscard]] AlVal xa_be_wasm_v_wide_p(auto op, auto args, auto dsts) {
  const auto a0 = al_if(al_is_pair(args), [&]() { return al_head(args); }, [&]() { return nullptr; });
  const auto ty = al_if(al_eq(xa_air_v_op_tag(a0), al_sym("imm-type")), [&]() { return xa_air_v_op_arg1(a0); }, [&]() { return nullptr; });
  if (al_equal(op, "v.load") || al_equal(op, "v.store")) {
    return (!al_truthy(xa_be_wasm_v128_ty_p(ty)));
  } else if (al_truthy(xa_be_wasm_v_wide_ty_p(ty))) {
    return true;
  } else {
    return xa_be_wasm_v_wide_dsts_p(dsts);
  }
}


// [Alien pure view (cpp) | 39 fns, 0 structs | 2 effectful]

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
template <typename A, typename B> inline auto al_fx_add(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) + static_cast<uint64_t>(static_cast<int64_t>(b)));
  } else { return AlVal(a) + AlVal(b); }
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
template <typename T> inline bool al_is_int(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) { (void)x; return true; }
  else if constexpr (requires { x.is_int(); }) return x.is_int();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_int(*x);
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
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline std::string al_read_file(const std::string&) { return {}; }
inline std::vector<std::string> al_sys_argv() { return {}; }

[[nodiscard]] AlVal xa_be_wasm_init_heap_pages(auto mc);
[[nodiscard]] AlVal xa_be_wasm_env_import_p(auto imps, auto field);

/// Keep the scaffolding readiness query until all SIMD128 lowering has moved to this shard.
[[nodiscard]] AlVal xa_be_wasm_vec_ready_p() {
  return nullptr;
}

/// Select the exact fused helper at the AIR precision; subtraction is a distinct operation, not a negation.
// local
[[nodiscard]] AlVal xa_be_wasm_fma_helper(auto f32p, auto sub_p) {
  if (al_truthy(sub_p)) {
    if (al_truthy(f32p)) {
      return "rt_fmsub_soft_f32";
    } else {
      return "rt_fmsub_soft_f64";
    }
  } else if (al_truthy(f32p)) {
    return "rt_fma_soft_f32";
  } else {
    return "rt_fma_soft_f64";
  }
}

/// Lower scalar fused add or c - a*b without an intermediate floating-point operation or width change.
[[nodiscard]] AlVal xa_be_wasm_emit_fma(auto ins, auto sub_p, auto fx, auto mc, auto acc) {
  const auto d = al_head(xa_air_inst_dsts(ins));
  const auto f32p = al_equal(xa_be_wasm_tyname(xa_air_v_dst_type(d)), "f32");
  const auto vt = (al_truthy(f32p) ? int64_t{125} : int64_t{124});
  const auto r = xa_be_wasm_ops(xa_air_inst_args(ins), al_list(vt, vt, vt), fx, mc, acc);
  const auto a = xa_obj_wasm_call(
    xa_be_wasm_fidx(xa_be_wasm_fma_helper(f32p, sub_p), al_tail(r)),
    al_head(r)
  );
  return al_cons(xa_be_wasm_set(xa_air_v_dst_name(d), vt, fx, a), al_tail(r));
}

/// Map both FP16 shapes to the same exact bit-conversion ABI.
// local
[[nodiscard]] AlVal xa_be_wasm_f16_helper(auto widen_p) {
  if (al_truthy(widen_p)) {
    return "rt_f16_to_f32";
  } else {
    return "rt_f32_to_f16";
  }
}

/// Convert a raw half word or a binary32 value without routing through binary64.
[[nodiscard]] AlVal xa_be_wasm_emit_f16(auto ins, auto widen_p, auto fx, auto mc, auto acc) {
  const auto d = xa_air_v_dst_name(al_head(xa_air_inst_dsts(ins)));
  const auto r = xa_be_wasm_op(
    al_head(xa_air_inst_args(ins)),
    (al_truthy(widen_p) ? int64_t{126} : int64_t{125}),
    nullptr,
    fx,
    mc,
    acc
  );
  const auto a = xa_obj_wasm_call(
    xa_be_wasm_fidx(xa_be_wasm_f16_helper(widen_p), al_tail(r)),
    al_head(r)
  );
  return al_cons(xa_be_wasm_set(d, (al_truthy(widen_p) ? int64_t{125} : int64_t{126}), fx, a), al_tail(r));
}

/// Push one native-width lane without promoting f32 or altering its bit pattern.
// local
[[nodiscard]] AlVal xa_be_wasm_lane(auto op, auto code, auto k, auto fx, auto mc, auto acc) {
  const auto r = xa_be_wasm_op(op, int64_t{123}, nullptr, fx, mc, acc);
  return al_cons(xa_obj_wasm_simd_lane(code, k, al_head(r)), al_tail(r));
}

/// Rebuild a fused float vector by applying the exact scalar helper independently to each lane.
// local
[[nodiscard]] AlVal xa_be_wasm_vfma_lanes(auto args, auto f32p, auto k, auto n, auto call_idx, auto fx, auto mc, auto acc) {
  if (k >= n) {
    return al_cons(acc, mc);
  } else {
    const auto code = (al_truthy(f32p) ? int64_t{31} : int64_t{33});
    const auto ra = xa_be_wasm_lane(al_nth(int64_t{0}, args), code, k, fx, mc, acc);
    const auto rb = xa_be_wasm_lane(al_nth(int64_t{1}, args), code, k, fx, al_tail(ra), al_head(ra));
    const auto rc = xa_be_wasm_lane(al_nth(int64_t{2}, args), code, k, fx, al_tail(rb), al_head(rb));
    const auto a = xa_obj_wasm_simd_lane(
      (al_truthy(f32p) ? int64_t{32} : int64_t{34}),
      k,
      xa_obj_wasm_call(call_idx, al_head(rc))
    );
    return xa_be_wasm_vfma_lanes(
      args,
      f32p,
      al_fx_add(k, int64_t{1}),
      n,
      call_idx,
      fx,
      al_tail(rc),
      a
    );
  }
}

/// Lower integer v.fma lanes as a wrapping product and wrapping sum.
// local
[[nodiscard]] AlVal xa_be_wasm_vfma_int(auto args, auto ety, auto fx, auto mc, auto acc) {
  const auto a = al_nth(int64_t{0}, args);
  const auto b = al_nth(int64_t{1}, args);
  const auto r0 = al_if(al_equal(ety, "i8"), [&]() { return xa_be_wasm_emit_v_i8mul(a, b, fx, mc, acc); }, [&]() { return xa_be_wasm_vpush2(a, b, xa_be_wasm_vbin_code("v.mul", ety), fx, mc, acc); });
  const auto r1 = xa_be_wasm_op(
    al_nth(int64_t{2}, args),
    int64_t{123},
    nullptr,
    fx,
    al_tail(r0),
    al_head(r0)
  );
  return al_cons(xa_obj_wasm_simd(xa_be_wasm_vbin_code("v.add", ety), al_head(r1)), al_tail(r1));
}

/// Select lane-wise exact float fusion or the existing wrapping integer behavior for v.fma.
[[nodiscard]] AlVal xa_be_wasm_emit_vfma(auto ins, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto d = xa_air_v_dst_name(al_head(xa_air_inst_dsts(ins)));
  const auto vi = xa_be_wasm_vinfo(xa_be_wasm_vop_ty(al_head(args), fx));
  const auto ety = al_head(vi);
  const auto r = [&]() -> AlVal {
    if (al_truthy(xa_be_wasm_vfl_p(ety))) {
      const auto f32p = al_equal(ety, "f32");
      const auto idx = xa_be_wasm_fidx(xa_be_wasm_fma_helper(f32p, nullptr), mc);
      const auto r0 = xa_be_wasm_op(al_head(args), int64_t{123}, nullptr, fx, mc, acc);
      return xa_be_wasm_vfma_lanes(
        args,
        f32p,
        int64_t{0},
        al_nth(int64_t{1}, vi),
        idx,
        fx,
        al_tail(r0),
        al_head(r0)
      );
    } else {
      return xa_be_wasm_vfma_int(args, ety, fx, mc, acc);
    }
  }();
  return al_cons(xa_be_wasm_set(d, int64_t{123}, fx, al_head(r)), al_tail(r));
}

/// Widen four unsigned half-word patterns from the selected half of the source vector.
// local
[[nodiscard]] AlVal xa_be_wasm_vf16_widen(auto src, auto base, auto k, auto idx, auto fx, auto mc, auto acc) {
  if (k >= int64_t{4}) {
    return al_cons(acc, mc);
  } else {
    const auto r = xa_be_wasm_lane(src, int64_t{25}, al_fx_add(base, k), fx, mc, acc);
    const auto a = xa_obj_wasm_simd_lane(
      int64_t{32},
      k,
      xa_obj_wasm_call(idx, al_cons(int64_t{173}, al_head(r)))
    );
    return xa_be_wasm_vf16_widen(src, base, al_fx_add(k, int64_t{1}), idx, fx, al_tail(r), a);
  }
}

/// Round four binary32 lanes and insert the returned half words at the given result offset.
// local
[[nodiscard]] AlVal xa_be_wasm_vf16_narrow(auto src, auto base, auto k, auto idx, auto fx, auto mc, auto acc) {
  if (k >= int64_t{4}) {
    return al_cons(acc, mc);
  } else {
    const auto r = xa_be_wasm_lane(src, int64_t{31}, k, fx, mc, acc);
    const auto a = xa_obj_wasm_simd_lane(
      int64_t{26},
      al_fx_add(base, k),
      al_cons(int64_t{167}, xa_obj_wasm_call(idx, al_head(r)))
    );
    return xa_be_wasm_vf16_narrow(src, base, al_fx_add(k, int64_t{1}), idx, fx, al_tail(r), a);
  }
}

/// Build the FP16 SIMD result entirely on the operand stack, without raw shadow-stack scratch.
[[nodiscard]] AlVal xa_be_wasm_emit_vf16(auto ins, auto widen_p, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto d = xa_air_v_dst_name(al_head(xa_air_inst_dsts(ins)));
  const auto idx = xa_be_wasm_fidx(xa_be_wasm_f16_helper(widen_p), mc);
  const auto a0 = xa_obj_wasm_simd_bytes(
    int64_t{12},
    xa_be_wasm_vconst_rep(int64_t{0}, int64_t{8}, int64_t{2}, nullptr),
    acc
  );
  const auto r = [&]() -> AlVal {
    if (al_truthy(widen_p)) {
      return xa_be_wasm_vf16_widen(
        al_head(args),
        al_fx_mul(int64_t{4}, xa_air_v_op_arg1(al_nth(int64_t{1}, args))),
        int64_t{0},
        idx,
        fx,
        mc,
        a0
      );
    } else {
      const auto lo = xa_be_wasm_vf16_narrow(al_head(args), int64_t{0}, int64_t{0}, idx, fx, mc, a0);
      return xa_be_wasm_vf16_narrow(
        al_nth(int64_t{1}, args),
        int64_t{4},
        int64_t{0},
        idx,
        fx,
        al_tail(lo),
        al_head(lo)
      );
    }
  }();
  return al_cons(xa_be_wasm_set(d, int64_t{123}, fx, al_head(r)), al_tail(r));
}

/// Push a signed byte dot's four pair sums from the selected half of both inputs.
// local
[[nodiscard]] AlVal xa_be_wasm_sdot_byte_half(auto a, auto b, auto extend, auto fx, auto mc, auto acc) {
  const auto ra = xa_be_wasm_op(a, int64_t{123}, nullptr, fx, mc, acc);
  const auto rb = xa_be_wasm_op(
    b,
    int64_t{123},
    nullptr,
    fx,
    al_tail(ra),
    xa_obj_wasm_simd(extend, al_head(ra))
  );
  return al_cons(xa_obj_wasm_simd(int64_t{186}, xa_obj_wasm_simd(extend, al_head(rb))), al_tail(rb));
}

/// Combine the selected pair sums across both halves; recompute the dots to avoid scratch locals.
// local
[[nodiscard]] AlVal xa_be_wasm_sdot_byte_shuffle(auto a, auto b, auto mask, auto fx, auto mc, auto acc) {
  const auto lo = xa_be_wasm_sdot_byte_half(a, b, int64_t{135}, fx, mc, acc);
  const auto hi = xa_be_wasm_sdot_byte_half(a, b, int64_t{136}, fx, al_tail(lo), al_head(lo));
  return al_cons(xa_obj_wasm_simd_bytes(int64_t{13}, mask, al_head(hi)), al_tail(hi));
}

/// Lower signed dot and add the i32x4 accumulator with wrapping SIMD128 addition.
[[nodiscard]] AlVal xa_be_wasm_emit_vsdot(auto ins, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto a = al_nth(int64_t{1}, args);
  const auto b = al_nth(int64_t{2}, args);
  const auto d0 = xa_air_v_dst_name(al_head(xa_air_inst_dsts(ins)));
  const auto ety = al_head(xa_be_wasm_vinfo(xa_be_wasm_vop_ty(a, fx)));
  const auto r0 = xa_be_wasm_op(al_head(args), int64_t{123}, nullptr, fx, mc, acc);
  const auto r = [&]() -> AlVal {
    if (al_equal(ety, "i16")) {
      return xa_be_wasm_vpush2(a, b, int64_t{186}, fx, al_tail(r0), al_head(r0));
    } else {
      const auto ev = xa_be_wasm_sdot_byte_shuffle(
        a,
        b,
        sexp(
          int64_t{0},
          int64_t{1},
          int64_t{2},
          int64_t{3},
          int64_t{8},
          int64_t{9},
          int64_t{10},
          int64_t{11},
          int64_t{16},
          int64_t{17},
          int64_t{18},
          int64_t{19},
          int64_t{24},
          int64_t{25},
          int64_t{26},
          int64_t{27}
        ),
        fx,
        al_tail(r0),
        al_head(r0)
      );
      const auto od = xa_be_wasm_sdot_byte_shuffle(
        a,
        b,
        sexp(
          int64_t{4},
          int64_t{5},
          int64_t{6},
          int64_t{7},
          int64_t{12},
          int64_t{13},
          int64_t{14},
          int64_t{15},
          int64_t{20},
          int64_t{21},
          int64_t{22},
          int64_t{23},
          int64_t{28},
          int64_t{29},
          int64_t{30},
          int64_t{31}
        ),
        fx,
        al_tail(ev),
        al_head(ev)
      );
      return al_cons(xa_obj_wasm_simd(int64_t{174}, al_head(od)), al_tail(od));
    }
  }();
  return al_cons(xa_be_wasm_set(d0, int64_t{123}, fx, xa_obj_wasm_simd(int64_t{174}, al_head(r))), al_tail(r));
}

/// Lower one zero-argument AIR-L SIMD test body with the ordinary function encoder and memory-check stub.
[[nodiscard]] AlVal xa_be_wasm_sdot_fixture_bytes(auto src) {
  const auto parsed = xa_air_parse_str(src);
  const auto m = [&]() -> AlVal {
    if (al_truthy(xa_air_err_p(parsed))) {
      throw std::runtime_error(al_str(al_tail(parsed)));
    } else {
      return al_tail(parsed);
    }
  }();
  const auto ok = xa_air_verify_mod_opts(m, true);
  const auto fns = [&]() -> AlVal {
    if (al_truthy(al_head(ok))) {
      return xa_air_mod_funcs(m);
    } else {
      throw std::runtime_error(al_str(xa_air_drv_join_errs(al_nth(int64_t{1}, ok), "")));
    }
  }();
  const auto infos = al_put(al_put(al_put(AlMap{}, "rt_wasm_oob_trap", sexp(int64_t{0})), "rt_wasm_stack_trap", sexp(int64_t{0})), "__wasm_chk16_off", sexp(int64_t{2}));
  const auto mc = al_put(al_put(AlMap{}, "nogc", AlMap{}), "fns", infos);
  const auto chk = al_nth(int64_t{1}, xa_be_wasm_stub_body("__wasm_chk16_off", mc));
  return xa_obj_wasm_emit(
    al_list(
      al_cons(al_sym("types"), sexp(
        sexp(nullptr, sexp(int64_t{126})),
        sexp(nullptr, nullptr),
        sexp(sexp(int64_t{126}, int64_t{126}), sexp(int64_t{127}))
      )),
      al_cons(al_sym("imports"), sexp(sexp("host", "trap", int64_t{1}), sexp("host", "unused", int64_t{1}))),
      al_cons(al_sym("funcs"), al_list(
        al_list(int64_t{2}, nullptr, al_reverse(chk)),
        xa_be_wasm_simd_fn(al_head(fns), int64_t{0}, int64_t{0}, mc)
      )),
      al_cons(al_sym("memory"), sexp(int64_t{19}, int64_t{19})),
      al_cons(al_sym("globals"), xa_be_wasm_globals(int64_t{1245184}, int64_t{0}, int64_t{0}, mc)),
      al_cons(al_sym("exports"), sexp(sexp("check", int64_t{0}, int64_t{3}), sexp("memory", int64_t{2}, int64_t{0})))
    )
  );
}

/// Use the production shaker and emitter for raw SIMD tests that require exact runtime fallbacks.
// local
// effects: (!io !try !jit)
[[nodiscard]] AlVal xa_be_wasm_fpx_fixture_bytes(auto src) {
  const auto parsed = xa_air_parse_str(src);
  const auto raw = [&]() -> AlVal {
    if (al_truthy(xa_air_err_p(parsed))) {
      throw std::runtime_error(al_str(al_tail(parsed)));
    } else {
      return al_tail(parsed);
    }
  }();
  const auto verified = xa_air_m4b_require_verified(xa_air_verify_mod_opts(raw, true));
  const auto td = xa_tgt_lookup("wasm32-unknown-unknown");
  const auto p = xa_obj_prep_lmod(
    sexp(
      sexp(al_sym("extern-c"), al_sym("dummy"), "dummy", nullptr, al_sym("->"), al_sym("i64")),
      sexp(al_sym("def"), al_sym("noop"), nullptr, al_sym("!ffi"), sexp(al_sym("dummy")))
    ),
    td,
    nullptr,
    "",
    nullptr,
    nullptr,
    "all",
    true,
    nullptr,
    nullptr,
    nullptr,
    nullptr
  );
  const auto prepared = al_nth(int64_t{1}, p);
  const auto m = xa_air_mk_mod(
    "fixture",
    xa_air_mod_data(prepared),
    xa_append_fast(xa_air_mod_funcs(raw), xa_air_mod_funcs(prepared)),
    al_cons("privileged", xa_air_mod_attrs(prepared))
  );
  return xa_be_wasm_compile_mod(
    al_nth(int64_t{0}, p),
    m,
    al_nth(int64_t{2}, p),
    al_nth(int64_t{3}, p),
    al_nth(int64_t{4}, p),
    nullptr,
    "",
    nullptr,
    al_nth(int64_t{6}, p),
    td,
    int64_t{65536}
  );
}

/// Write the signed-dot encoding fixture or a full-runtime FP regression fixture.
// effects: (!io !fs !try !jit)
[[nodiscard]] AlVal xa_be_wasm_sdot_fixture_cli() {
  const auto args = xa_obj_cli_after_dd(al_sys_argv());
  const auto src = al_read_file(al_head(args));
  (void)(xa_obj_write_file(
    al_nth(int64_t{1}, args),
    al_if(al_truthy(al_nth(int64_t{2}, args)), [&]() { return xa_be_wasm_fpx_fixture_bytes(src); }, [&]() { return xa_be_wasm_sdot_fixture_bytes(src); })
  ));
  return int64_t{0};
}

/// Resolve and validate wasm32 linear-memory limits and import mode, returning `(list init-pages max-pages import-p)`.
/// The maximum must hold the static image plus the startup heap (xa-be-wasm-init-heap-pages), and an imported memory
/// owns the `env.memory` import name, which no function import of `imports` may reuse (the module could never link).
/// Placed in this shard to keep xa_be_wasm.aln below the 3,000-line file cap.
[[nodiscard]] AlVal xa_be_wasm_mem_plan(auto image_pages, auto wasi, auto imports, auto mc) {
  const auto raw_max = xa_be_wasm_o(mc, "max-pages");
  const auto max_pages = al_if(al_is_int(raw_max), [&]() { return raw_max; }, [&]() { return xa_be_wasm_max_pages(); });
  [[maybe_unused]] const auto _mchk = [&]() -> AlVal {
    if ((max_pages < int64_t{1}) || (max_pages > int64_t{65536})) {
      throw std::runtime_error(al_str(al_cat("xa-be-wasm: invalid max-pages ", al_str(max_pages), " (expected 1..65536)")));
    } else {
      return true;
    }
  }();
  const auto imp_mem = (!(al_is_null(xa_be_wasm_o(mc, "import-memory"))));
  [[maybe_unused]] const auto _ichk = [&]() -> AlVal {
    if (al_truthy(imp_mem) && al_truthy(wasi)) {
      throw std::runtime_error(al_str("xa-be-wasm: --wasm-import-memory is only supported on wasm32-web (wasm32-unknown-unknown)"));
    } else {
      return true;
    }
  }();
  [[maybe_unused]] const auto _cchk = [&]() -> AlVal {
    if (al_truthy(imp_mem) && al_truthy(xa_be_wasm_env_import_p(imports, "memory"))) {
      throw std::runtime_error(al_str(al_cat("xa-be-wasm: --wasm-import-memory reserves the env.memory import, but extern-c symbol ", "\"memory\" also imports env.memory (rename the extern-c symbol)")));
    } else {
      return true;
    }
  }();
  const auto raw_min = xa_be_wasm_o(mc, "min-pages");
  const auto min_pages = [&]() -> AlVal {
    if (al_is_int(raw_min)) {
      return raw_min;
    } else if (max_pages < int64_t{128}) {
      return max_pages;
    } else {
      return int64_t{128};
    }
  }();
  [[maybe_unused]] const auto _nchk = [&]() -> AlVal {
    if ((min_pages < int64_t{1}) || (min_pages > max_pages)) {
      throw std::runtime_error(al_str(al_cat("xa-be-wasm: min-pages (", al_str(min_pages), ") exceeds max-pages (", al_str(max_pages), ")")));
    } else {
      return true;
    }
  }();
  const auto init_pages = al_if((image_pages > min_pages), [&]() { return image_pages; }, [&]() { return min_pages; });
  const auto need_pages = al_fx_add(image_pages, xa_be_wasm_init_heap_pages(mc));
  if (image_pages >= max_pages) {
    throw std::runtime_error(al_str(al_cat("xa-be-wasm: static image (", al_str(image_pages), " pages) meets or exceeds wasm32 memory maximum (", al_str(max_pages), " pages)")));
  } else if (need_pages > max_pages) {
    throw std::runtime_error(al_str(al_cat("xa-be-wasm: wasm32 memory maximum (", al_str(max_pages), " pages) cannot hold the static image (", al_str(image_pages), " pages) plus the runtime startup heap; it needs at least ", al_str(need_pages), " pages")));
  } else {
    return al_list(init_pages, max_pages, imp_mem);
  }
}

/// Whole 64 KiB pages the runtime maps above the static image while it starts (rt_init_main_tc): the --gc-size
/// nursery and the 135168-byte symbol table. A smaller maximum builds a module whose initialization always fails.
[[nodiscard]] AlVal xa_be_wasm_init_heap_pages(auto mc) {
  const auto nb = xa_be_wasm_mg(mc, "nursery");
  return al_div(al_fx_add(al_fx_add(al_if(al_is_int(nb), [&]() { return nb; }, [&]() { return int64_t{4194304}; }), int64_t{135168}), int64_t{65535}), int64_t{65536});
}

/// True when an import entry of `imps` (`(module field ...)`) is `env.<field>`.
[[nodiscard]] AlVal xa_be_wasm_env_import_p(auto imps, auto field) {
  if (al_is_null(imps)) {
    return nullptr;
  } else if (al_equal(al_nth(int64_t{0}, al_head(imps)), "env") &&
    al_equal(al_nth(int64_t{1}, al_head(imps)), field)) {
    return true;
  } else {
    return xa_be_wasm_env_import_p(al_tail(imps), field);
  }
}

/// Scan one forward unresolved Wasm body for direct call/ref targets (`call`/`return_call`/`ref.func`/`tbr`) and
/// data-label placeholders (`a32`/`a64`), returning `(cons targets refs)`.
[[nodiscard]] AlVal xa_be_wasm_scan_rec_body(auto xs, auto oob_fidx, auto tgs, auto refs) {
  if (al_is_null(xs)) {
    return al_cons(tgs, refs);
  } else if (al_is_pair(al_head(xs))) {
    const auto h = al_head(al_head(xs));
    if (al_eq(h, al_sym("a32")) || al_eq(h, al_sym("a64"))) {
      return xa_be_wasm_scan_rec_body(
        al_tail(xs),
        oob_fidx,
        tgs,
        al_cons(al_nth(int64_t{1}, al_head(xs)), refs)
      );
    } else if (al_eq(h, al_sym("tbr"))) {
      return xa_be_wasm_scan_rec_body(al_tail(xs), oob_fidx, al_cons(oob_fidx, tgs), refs);
    } else {
      return xa_be_wasm_scan_rec_body(al_tail(xs), oob_fidx, tgs, refs);
    }
  } else if ((al_head(xs) == int64_t{16}) ||
    (al_head(xs) == int64_t{18}) ||
    (al_head(xs) == int64_t{210})) {
    const auto r = xa_obj_wasm_pp_uleb(al_tail(xs), int64_t{0}, int64_t{1});
    return xa_be_wasm_scan_rec_body(al_tail(r), oob_fidx, al_cons(al_head(r), tgs), refs);
  } else {
    return xa_be_wasm_scan_rec_body(
      al_head(xa_obj_wasm_pp_copy_imm(al_head(xs), al_tail(xs), nullptr)),
      oob_fidx,
      tgs,
      refs
    );
  }
}

/// Scan all pre-finished records starting at index `idx`, building `(cons callmap refmap)`.
[[nodiscard]] AlVal xa_be_wasm_scan_recs(auto recs, auto idx, auto oob_fidx, auto cmap, auto rmap) {
  if (al_is_null(recs)) {
    return al_cons(cmap, rmap);
  } else {
    const auto sr = xa_be_wasm_scan_rec_body(
      al_reverse(al_nth(int64_t{4}, al_head(recs))),
      oob_fidx,
      nullptr,
      nullptr
    );
    return xa_be_wasm_scan_recs(
      al_tail(recs),
      al_fx_add(idx, int64_t{1}),
      oob_fidx,
      al_put(cmap, idx, al_head(sr)),
      al_put(rmap, idx, al_tail(sr))
    );
  }
}

/// First non-label opcode in a forward data block, or -1 if none.
// local
[[nodiscard]] AlVal xa_be_wasm_blk_first_op(auto ins) {
  if (al_is_null(ins)) {
    return int64_t{-1};
  } else if (al_head(al_head(ins)) == int64_t{0}) {
    return xa_be_wasm_blk_first_op(al_tail(ins));
  } else {
    return al_head(al_head(ins));
  }
}

/// Finalize one reversed data block with its leading align directives, enforcing align8 before quad/zero payloads.
// local
[[nodiscard]] AlVal xa_be_wasm_finalize_blk(auto al_rev, auto body_rev) {
  const auto body = al_reverse(body_rev);
  const auto fop = xa_be_wasm_blk_first_op(body);
  if (al_is_pair(al_rev)) {
    return xa_append_fast(al_reverse(al_rev), body);
  } else if ((fop == int64_t{46}) || (fop == int64_t{47}) || (fop == int64_t{49})) {
    return al_cons(al_list(int64_t{50}), body);
  } else {
    return body;
  }
}

/// True when reversed block body `body` contains any data payload op (anything other than label/align8/align16).
// local
[[nodiscard]] AlVal xa_be_wasm_body_has_payload_p(auto body) {
  if (al_is_null(body)) {
    return nullptr;
  } else {
    const auto op = al_head(al_head(body));
    if ((op == int64_t{0}) || (op == int64_t{50}) || (op == int64_t{51})) {
      return xa_be_wasm_body_has_payload_p(al_tail(body));
    } else {
      return true;
    }
  }
}

/// Split normalized data IR into atomic `(list labels insts)` blocks, keeping `rt_static_roots_start..end` contiguous.
/// Fails closed if any data payload appears without a preceding label.
[[nodiscard]] AlVal xa_be_wasm_split_data_blocks(auto ins, auto al, auto lbls, auto body, auto in_roots, auto acc) {
  if (al_is_null(ins)) {
    if (al_is_pair(body) && al_is_null(lbls)) {
      throw std::runtime_error(al_str("xa-be-wasm-split-data-blocks: unlabeled data item"));
    } else {
      return al_reverse(al_if(al_is_pair(lbls), [&]() { return al_cons(al_list(lbls, xa_be_wasm_finalize_blk(al, body)), acc); }, [&]() { return acc; }));
    }
  } else {
    const auto x = al_head(ins);
    const auto op = al_head(x);
    if (al_truthy(in_roots)) {
      const auto lbls1 = al_if((op == int64_t{0}), [&]() { return al_cons(al_nth(int64_t{1}, x), lbls); }, [&]() { return lbls; });
      const auto body1 = al_cons(x, body);
      if ((op == int64_t{0}) && al_equal(al_nth(int64_t{1}, x), "rt_static_roots_end")) {
        return xa_be_wasm_split_data_blocks(
          al_tail(ins),
          nullptr,
          nullptr,
          nullptr,
          nullptr,
          al_cons(al_list(lbls1, xa_be_wasm_finalize_blk(al, body1)), acc)
        );
      } else {
        return xa_be_wasm_split_data_blocks(al_tail(ins), al, lbls1, body1, true, acc);
      }
    } else if ((op == int64_t{50}) || (op == int64_t{51})) {
      if (al_truthy(xa_be_wasm_body_has_payload_p(body))) {
        if (al_is_null(lbls)) {
          throw std::runtime_error(al_str("xa-be-wasm-split-data-blocks: unlabeled data item"));
        } else {
          return xa_be_wasm_split_data_blocks(
            al_tail(ins),
            al_list(x),
            nullptr,
            nullptr,
            nullptr,
            al_cons(al_list(lbls, xa_be_wasm_finalize_blk(al, body)), acc)
          );
        }
      } else if (al_is_pair(body)) {
        return xa_be_wasm_split_data_blocks(al_tail(ins), al, lbls, al_cons(x, body), nullptr, acc);
      } else {
        return xa_be_wasm_split_data_blocks(al_tail(ins), al_cons(x, al), lbls, body, nullptr, acc);
      }
    } else if (op == int64_t{0}) {
      const auto nm = al_nth(int64_t{1}, x);
      if (al_equal(nm, "rt_static_roots_start")) {
        if (al_is_pair(body) && al_is_null(lbls)) {
          throw std::runtime_error(al_str("xa-be-wasm-split-data-blocks: unlabeled data item"));
        } else {
          const auto acc1 = al_if(al_is_pair(lbls), [&]() { return al_cons(al_list(lbls, xa_be_wasm_finalize_blk(al, body)), acc); }, [&]() { return acc; });
          return xa_be_wasm_split_data_blocks(
            al_tail(ins),
            al_if(al_is_pair(body), [&]() { return nullptr; }, [&]() { return al; }),
            al_list(nm),
            al_list(x),
            true,
            acc1
          );
        }
      } else if (al_truthy(xa_be_wasm_body_has_payload_p(body))) {
        if (al_is_null(lbls)) {
          throw std::runtime_error(al_str("xa-be-wasm-split-data-blocks: unlabeled data item"));
        } else {
          return xa_be_wasm_split_data_blocks(
            al_tail(ins),
            nullptr,
            al_list(nm),
            al_list(x),
            nullptr,
            al_cons(al_list(lbls, xa_be_wasm_finalize_blk(al, body)), acc)
          );
        }
      } else {
        return xa_be_wasm_split_data_blocks(
          al_tail(ins),
          al,
          al_cons(nm, lbls),
          al_cons(x, body),
          nullptr,
          acc
        );
      }
    } else if (al_is_null(lbls)) {
      throw std::runtime_error(al_str(al_cat("xa-be-wasm-split-data-blocks: unlabeled data item op ", al_str(op))));
    } else {
      return xa_be_wasm_split_data_blocks(al_tail(ins), al, lbls, al_cons(x, body), nullptr, acc);
    }
  }
}

/// True when any label in `lbls` is present in `ref`.
// local
[[nodiscard]] AlVal xa_be_wasm_blk_live_p(auto lbls, auto ref) {
  if (al_is_null(lbls)) {
    return nullptr;
  } else if (!(al_is_null(al_get(ref, al_head(lbls))))) {
    return true;
  } else {
    return xa_be_wasm_blk_live_p(al_tail(lbls), ref);
  }
}

/// Collect quad-label references from every block in `blks` that is currently live in `ref`.
// local
[[nodiscard]] AlVal xa_be_wasm_filter_blks_refs(auto blks, auto ref) {
  if (al_is_null(blks)) {
    return ref;
  } else {
    const auto b = al_head(blks);
    return xa_be_wasm_filter_blks_refs(
      al_tail(blks),
      al_if(al_truthy(xa_be_wasm_blk_live_p(al_head(b), ref)), [&]() { return xa_be_wasm_collect_data_refs(al_nth(int64_t{1}, b), ref); }, [&]() { return ref; })
    );
  }
}

/// Flatten instructions of all live blocks in `blks` in original emission order.
[[nodiscard]] AlVal xa_be_wasm_flatten_live_blks(auto blks, auto ref, auto acc) {
  if (al_is_null(blks)) {
    return al_reverse(acc);
  } else {
    const auto b = al_head(blks);
    return xa_be_wasm_flatten_live_blks(
      al_tail(blks),
      ref,
      al_if(al_truthy(xa_be_wasm_blk_live_p(al_head(b), ref)), [&]() { return xa_rev_prepend(al_nth(int64_t{1}, b), acc); }, [&]() { return acc; })
    );
  }
}

/// Insert every string in `xs` into label-set map `m`.
// local
[[nodiscard]] AlVal xa_be_wasm_put_lbls(auto xs, auto m) {
  if (al_is_null(xs)) {
    return m;
  } else {
    return xa_be_wasm_put_lbls(al_tail(xs), al_put(m, al_head(xs), true));
  }
}

/// Add all data-label references of reachable function indices `ks` from `rmap` into `ref`.
// local
[[nodiscard]] AlVal xa_be_wasm_add_fidx_refs(auto ks, auto rmap, auto ref) {
  if (al_is_null(ks)) {
    return ref;
  } else {
    return xa_be_wasm_add_fidx_refs(
      al_tail(ks),
      rmap,
      xa_be_wasm_put_lbls(al_get(rmap, al_head(ks)), ref)
    );
  }
}

/// Compute least-fixpoint data reachability across `rt-blks`, `raw-blks`, `fnclos`, and `strs`.
// local
[[nodiscard]] AlVal xa_be_wasm_data_fix(auto mod, auto funord, auto strord, auto rt_blks, auto raw_blks, auto ref) {
  const auto ref1 = xa_be_wasm_filter_blks_refs(rt_blks, ref);
  const auto ref2 = xa_be_wasm_filter_blks_refs(raw_blks, ref1);
  const auto used_clos = xa_be_wasm_used_fnclos(funord, mod, ref2, nullptr);
  const auto used_strs = xa_be_wasm_used_strs(strord, mod, ref2, nullptr);
  const auto ref3 = xa_be_wasm_collect_data_refs(
    xa_norm_insts(al_reverse(xa_emit_data_fnclos(used_clos, mod, nullptr))),
    ref2
  );
  const auto ref4 = xa_be_wasm_collect_data_refs(
    xa_norm_insts(al_reverse(xa_emit_data_strs(used_strs, mod, nullptr))),
    ref3
  );
  if (al_len(ref4) > al_len(ref)) {
    return xa_be_wasm_data_fix(mod, funord, strord, rt_blks, raw_blks, ref4);
  } else {
    return al_list(ref4, used_strs, used_clos);
  }
}

/// Scan closure-thunk bodies for any newly reached code labels in `ks`, collecting new call targets and data refs.
// local
[[nodiscard]] AlVal xa_be_wasm_scan_code_thunks(auto ks, auto mc3, auto oob_fidx, auto seen_th, auto tgs, auto refs) {
  if (al_is_null(ks)) {
    return al_list(seen_th, tgs, refs);
  } else {
    const auto fnm = xa_be_wasm_code_lbl_name(al_head(ks), mc3);
    if (al_is_null(fnm) || (!(al_is_null(al_get(seen_th, fnm))))) {
      return xa_be_wasm_scan_code_thunks(al_tail(ks), mc3, oob_fidx, seen_th, tgs, refs);
    } else {
      const auto sr = xa_be_wasm_scan_rec_body(
        al_reverse(xa_be_wasm_thunk_body(fnm, mc3)),
        oob_fidx,
        tgs,
        refs
      );
      return xa_be_wasm_scan_code_thunks(
        al_tail(ks),
        mc3,
        oob_fidx,
        al_put(seen_th, fnm, true),
        al_head(sr),
        al_tail(sr)
      );
    }
  }
}

/// Scan pre-allocated dynamic-closure thunks in `ord` for initial call targets and data refs.
// local
[[nodiscard]] AlVal xa_be_wasm_scan_dyn_thunks(auto ord, auto mc3, auto oob_fidx, auto seen_th, auto tgs, auto refs) {
  if (al_is_null(ord)) {
    return al_list(seen_th, tgs, refs);
  } else {
    const auto fnm = al_head(ord);
    if (!(al_is_null(al_get(seen_th, fnm)))) {
      return xa_be_wasm_scan_dyn_thunks(al_tail(ord), mc3, oob_fidx, seen_th, tgs, refs);
    } else {
      const auto sr = xa_be_wasm_scan_rec_body(
        al_reverse(xa_be_wasm_thunk_body(fnm, mc3)),
        oob_fidx,
        tgs,
        refs
      );
      return xa_be_wasm_scan_dyn_thunks(
        al_tail(ord),
        mc3,
        oob_fidx,
        al_put(seen_th, fnm, true),
        al_head(sr),
        al_tail(sr)
      );
    }
  }
}

/// Filter `tgs` to function indices not yet present in `seen`.
// local
[[nodiscard]] AlVal xa_be_wasm_unseen_tgs(auto tgs, auto seen, auto acc) {
  if (al_is_null(tgs)) {
    return acc;
  } else if (!(al_is_null(al_get(seen, al_head(tgs))))) {
    return xa_be_wasm_unseen_tgs(al_tail(tgs), seen, acc);
  } else {
    return xa_be_wasm_unseen_tgs(al_tail(tgs), seen, al_cons(al_head(tgs), acc));
  }
}

/// Iterate joint function + data + closure-thunk reachability to a fixed point.
// local
[[nodiscard]] AlVal xa_be_wasm_joint_loop(auto roots, auto seen, auto seen_th, auto ref, auto cmap, auto rmap, auto mod, auto funord, auto strord, auto rt_blks, auto raw_blks, auto mc3, auto oob_fidx) {
  const auto seen1 = xa_obj_wasm_pp_reach(roots, cmap, seen);
  const auto ref1 = xa_be_wasm_add_fidx_refs(al_map_keys(seen1), rmap, ref);
  const auto df = xa_be_wasm_data_fix(mod, funord, strord, rt_blks, raw_blks, ref1);
  const auto ref2 = al_nth(int64_t{0}, df);
  const auto tr = xa_be_wasm_scan_code_thunks(al_map_keys(ref2), mc3, oob_fidx, seen_th, nullptr, nullptr);
  const auto seen_th2 = al_nth(int64_t{0}, tr);
  const auto new_tgs = xa_be_wasm_unseen_tgs(al_nth(int64_t{1}, tr), seen1, nullptr);
  const auto ref3 = xa_be_wasm_put_lbls(al_nth(int64_t{2}, tr), ref2);
  if (al_is_pair(new_tgs) || (al_len(ref3) > al_len(ref2))) {
    return xa_be_wasm_joint_loop(
      new_tgs,
      seen1,
      seen_th2,
      ref3,
      cmap,
      rmap,
      mod,
      funord,
      strord,
      rt_blks,
      raw_blks,
      mc3,
      oob_fidx
    );
  } else {
    return al_list(seen1, ref3, al_nth(int64_t{1}, df), al_nth(int64_t{2}, df));
  }
}

/// Jointly shake wasm32 functions, runtime `.data`, pooled raw data, static closures, and interned strings.
/// Returns `(list segs amap ffi-base ffi-limit mmap-base mc4 live-seen)`.
[[nodiscard]] AlVal xa_be_wasm_layout_data_shaken(auto pre_recs, auto nimp, auto export_fidxs, auto bclo_refs, auto mc3) {
  const auto mod = al_get(mc3, "cmod");
  const auto oob_fidx = xa_be_wasm_fidx("rt_wasm_oob_trap", mc3);
  const auto sr = xa_be_wasm_scan_recs(pre_recs, nimp, oob_fidx, AlMap{}, AlMap{});
  const auto dt = xa_be_wasm_scan_dyn_thunks(
    al_get(mc3, "thunk-ord"),
    mc3,
    oob_fidx,
    AlMap{},
    export_fidxs,
    nullptr
  );
  const auto rt_blks = xa_be_wasm_split_data_blocks(
    xa_norm_insts(xa_be_wasm_rt_data(bclo_refs)),
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr
  );
  const auto owndata = xa_be_wasm_own_data();
  const auto rbigs = al_reverse(xa_cmod_xcmbigord(mod));
  const auto rsyms = al_reverse(xa_cmod_xcmsymord(mod));
  const auto d7 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = xa_asm(nullptr, label("xa_user_globals_start"), label("xa_const_globals_start"));
    [[maybe_unused]] const auto _x_th_2 = xa_emit_data_bigslots(rbigs, mod, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_emit_data_quoslots(al_reverse(xa_cmod_xcmquos(mod)), mod, _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_emit_data_symslots(rsyms, mod, _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = xa_asm_lbl("xa_const_globals_end", _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = xa_asm_lbl("xa_mut_globals_start", _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = xa_emit_data_globs(al_reverse(xa_cmod_xcmglobord(mod)), mod, _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = xa_asm_lbl("xa_mut_globals_end", _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = xa_asm_lbl("xa_user_globals_end", _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = xa_emit_data_symstrs(rsyms, mod, _x_th_9);
    return xa_emit_data_bigstrs(rbigs, mod, _x_th_10);
  }();
  const auto tail_rev = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = xa_asm(nullptr, label("xa_exports_table"));
    [[maybe_unused]] const auto _x_th_2 = xa_emit_data_exports_body(xa_export_names_for(mod), mod, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_emit_exports_term_onto(_x_th_2);
    return xa_emit_data_prof_table(mod, _x_th_3);
  }();
  const auto raw_blks = xa_be_wasm_split_data_blocks(
    xa_norm_insts(xa_air_pool_raw_data(xa_cmod_xcmdata(mod))),
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr
  );
  const auto base_ref = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_put(al_put(al_put(AlMap{}, "rt_static_roots_start", true), "rt_str_empty", true), "rt_semi_size", true);
    [[maybe_unused]] const auto _x_th_2 = xa_be_wasm_put_lbls(al_nth(int64_t{2}, dt), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_be_wasm_collect_data_refs(owndata, _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_be_wasm_collect_data_refs(xa_norm_insts(al_reverse(d7)), _x_th_3);
    return xa_be_wasm_collect_data_refs(xa_norm_insts(al_reverse(tail_rev)), _x_th_4);
  }();
  const auto jf = xa_be_wasm_joint_loop(
    al_nth(int64_t{1}, dt),
    AlMap{},
    al_nth(int64_t{0}, dt),
    base_ref,
    al_head(sr),
    al_tail(sr),
    mod,
    xa_cmod_xcmfunord(mod),
    al_reverse(xa_cmod_xcmstrord(mod)),
    rt_blks,
    raw_blks,
    mc3,
    oob_fidx
  );
  const auto live_seen = al_nth(int64_t{0}, jf);
  const auto ref_final = al_nth(int64_t{1}, jf);
  const auto rtdata = xa_be_wasm_flatten_live_blks(rt_blks, ref_final, nullptr);
  const auto raw_kept = xa_be_wasm_flatten_live_blks(raw_blks, ref_final, nullptr);
  const auto udata = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = d7;
    [[maybe_unused]] const auto _x_th_2 = xa_emit_data_strs(al_nth(int64_t{2}, jf), mod, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_rev_prepend(raw_kept, _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_emit_data_fnclos(al_nth(int64_t{3}, jf), mod, _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = xa_rev_prepend(al_reverse(tail_rev), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_reverse(_x_th_5);
    return xa_norm_insts(_x_th_6);
  }();
  const auto data_all = xa_append_fast(rtdata, xa_append_fast(udata, owndata));
  const auto base = xa_be_wasm_data_base(mc3);
  const auto p1 = xa_be_wasm_data_pass1(data_all, base, AlMap{});
  const auto ffi_base = xa_be_wasm_align(al_head(p1), int64_t{65536});
  const auto ffi_limit = (ffi_base + xa_be_wasm_ffi_size(mc3));
  const auto mmap_base = ffi_limit;
  const auto amap = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_tail(p1);
    [[maybe_unused]] const auto _x_th_2 = xa_be_wasm_mput("rt_wasm_scratch_cells", xa_be_wasm_scratch(mc3), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_be_wasm_mput("rt_wasm_mmap_base", mmap_base, _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_be_wasm_mput("rt_wasm_ffi_base", ffi_base, _x_th_3);
    return xa_be_wasm_mput("rt_wasm_ffi_limit", ffi_limit, _x_th_4);
  }();
  const auto p2 = xa_be_wasm_data_pass2(data_all, base, amap, mc3, nullptr);
  const auto segs = xa_be_wasm_segments(al_reverse(al_head(p2)), base);
  return al_list(segs, amap, ffi_base, ffi_limit, mmap_base, al_tail(p2), live_seen);
}

/// Finish live records and thunks into post-processed funcs; provably unreachable pre-recs become empty stubs.
[[nodiscard]] AlVal xa_be_wasm_finish_funcs_live(auto recs, auto idx, auto thunk_base, auto live_seen, auto amap, auto mc, auto acc, auto names) {
  if (al_is_null(recs)) {
    return al_list(al_reverse(acc), mc, al_reverse(names));
  } else {
    const auto r = al_head(recs);
    if ((idx < thunk_base) && al_is_null(al_get(live_seen, idx))) {
      return xa_be_wasm_finish_funcs_live(
        al_tail(recs),
        al_fx_add(idx, int64_t{1}),
        thunk_base,
        live_seen,
        amap,
        mc,
        al_cons(al_list(int64_t{0}, nullptr, nullptr, nullptr, nullptr), acc),
        al_cons(al_nth(int64_t{0}, r), names)
      );
    } else {
      const auto tr = xa_be_wasm_type_idx(al_nth(int64_t{1}, r), al_nth(int64_t{2}, r), mc);
      const auto pp = xa_obj_wasm_pp_body(
        xa_be_wasm_resolve_body(al_nth(int64_t{4}, r), amap, nullptr),
        xa_obj_wasm_len(al_nth(int64_t{1}, r)),
        al_nth(int64_t{3}, r),
        al_nth(int64_t{2}, r),
        xa_be_wasm_fidx("rt_wasm_oob_trap", mc)
      );
      return xa_be_wasm_finish_funcs_live(
        al_tail(recs),
        al_fx_add(idx, int64_t{1}),
        thunk_base,
        live_seen,
        amap,
        al_tail(tr),
        al_cons(al_list(
          al_head(tr),
          al_nth(int64_t{2}, pp),
          al_nth(int64_t{0}, pp),
          al_nth(int64_t{1}, pp),
          al_nth(int64_t{3}, pp)
        ), acc),
        al_cons(al_nth(int64_t{0}, r), names)
      );
    }
  }
}


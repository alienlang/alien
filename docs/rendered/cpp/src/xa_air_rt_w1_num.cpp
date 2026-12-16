// [Alien pure view (cpp) | 83 fns, 0 structs | 0 effectful]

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
template <typename C1, typename C2> inline auto al_append(C1 a, const C2& b) {
  if constexpr (requires { a.insert(a.end(), b.begin(), b.end()); }) a.insert(a.end(), b.begin(), b.end());
  else { (void)b; }
  return a;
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
[[noreturn]] inline AlVal al_big_int(const char* s) { throw std::overflow_error(std::string("Alien integer literal ") + s + " exceeds the C++20 view's 64-bit range"); }
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}

[[nodiscard]] AlVal xa_air_rt_w1n_ntbl();
[[nodiscard]] AlVal xa_air_rt_w1n_stmpl();

/// Returns the Ryu compressed 128-bit positive power-of-5 base table (26 u64 words) for f64 formatting.
[[nodiscard]] AlVal xa_air_rt_w1n_ryu_bsp_list() {
  return sexp(
    int64_t{0},
    int64_t{1152921504606846976LL},
    int64_t{0},
    int64_t{1490116119384765625LL},
    int64_t{1032610780636961552LL},
    int64_t{1925929944387235853LL},
    int64_t{7910200175544436838LL},
    int64_t{1244603055572228341LL},
    al_big_int("16941905809032713930"),
    int64_t{1608611746708759036LL},
    al_big_int("13024893955298202172"),
    int64_t{2079081953128979843LL},
    int64_t{6607496772837067824LL},
    int64_t{1343575221513417750LL},
    al_big_int("17332926989895652603"),
    int64_t{1736530273035216783LL},
    al_big_int("13037379183483547984"),
    int64_t{2244412773384604712LL},
    int64_t{1605989338741628675LL},
    int64_t{1450417759929778918LL},
    al_big_int("9630225068416591280"),
    int64_t{1874621017369538693LL},
    int64_t{665883850346957067LL},
    int64_t{1211445438634777304LL},
    al_big_int("14931890668723713708"),
    int64_t{1565756531257009982LL}
  );
}

/// Returns the Ryu compressed 128-bit inverse power-of-5 base table (30 u64 words) for f64 formatting.
[[nodiscard]] AlVal xa_air_rt_w1n_ryu_binv_list() {
  return sexp(
    int64_t{1},
    int64_t{2305843009213693952LL},
    int64_t{5955668970331000884LL},
    int64_t{1784059615882449851LL},
    int64_t{8982663654677661702LL},
    int64_t{1380349269358112757LL},
    int64_t{7286864317269821294LL},
    int64_t{2135987035920910082LL},
    int64_t{7005857020398200553LL},
    int64_t{1652639921975621497LL},
    al_big_int("17965325103354776697"),
    int64_t{1278668206209430417LL},
    int64_t{8928596168509315048LL},
    int64_t{1978643211784836272LL},
    al_big_int("10075671573058298858"),
    int64_t{1530901034580419511LL},
    int64_t{597001226353042382LL},
    int64_t{1184477304306571148LL},
    int64_t{1527430471115325346LL},
    int64_t{1832889850782397517LL},
    al_big_int("12533209867169019542"),
    int64_t{1418129833677084982LL},
    int64_t{5577825024675947042LL},
    int64_t{2194449627517475473LL},
    al_big_int("11006974540203867551"),
    int64_t{1697873161311732311LL},
    al_big_int("10313493231639821582"),
    int64_t{1313665730009899186LL},
    al_big_int("12701016819766672773"),
    int64_t{2032799256770390445LL}
  );
}

/// Returns the Ryu carry/correction words used to reconstruct full-precision positive power-of-5 factors.
[[nodiscard]] AlVal xa_air_rt_w1n_ryu_csp_list() {
  return sexp(
    int64_t{0},
    int64_t{0},
    int64_t{6442779239488946176LL},
    int64_t{6220972010396472661LL},
    int64_t{4635703820235900164LL},
    int64_t{4922510535042617669LL},
    int64_t{4611756388334785872LL},
    int64_t{6149196236022088768LL},
    int64_t{4617668810500292677LL},
    int64_t{5854773340573897045LL},
    int64_t{261}
  );
}

/// Returns the Ryu carry/correction words used to reconstruct full-precision inverse power-of-5 factors.
[[nodiscard]] AlVal xa_air_rt_w1n_ryu_cinv_list() {
  return sexp(
    int64_t{289731507291178324LL},
    int64_t{18018882724040704LL},
    int64_t{4689748411610628096LL},
    int64_t{281767034487892LL},
    int64_t{4899916674825715712LL},
    int64_t{6148821228368249936LL},
    int64_t{4611756388537161044LL},
    int64_t{286972551626753LL},
    int64_t{384307163839943697LL},
    int64_t{4612811919680673024LL},
    int64_t{84148496}
  );
}

/// Generates exact 64-bit powers of 5 (5^0..5^(n-1)) for Ryu scaling and Eisel-Lemire decimal parsing.
[[nodiscard]] AlVal xa_air_rt_w1n_p5_list_loop(auto n, auto cur, auto acc) {
  if (n <= int64_t{0}) {
    return al_reverse(acc);
  } else {
    return xa_air_rt_w1n_p5_list_loop((n - int64_t{1}), (cur * int64_t{5}), al_cons(cur, acc));
  }
}

/// Cache the first 64 exact Ryu factors per direction. e is the leading power of two in 5^q.
/// Larger exponents still use the compact tables; both paths return the same 125-bit factor.
[[nodiscard]] AlVal xa_air_rt_w1n_ryu_hot(auto q, auto p, auto e, auto inv, auto acc) {
  if (q >= int64_t{64}) {
    return al_reverse(acc);
  } else {
    const auto v = al_if(al_truthy(inv), [&]() { return (al_div((e * al_big_int("42535295865117307932921825928971026432")), p) + int64_t{1}); }, [&]() { return al_div((p * al_big_int("21267647932558653966460912964485513216")), e); });
    const auto u = al_big_int("18446744073709551616");
    const auto next = (p * int64_t{5});
    const auto e4 = (e * int64_t{4});
    return xa_air_rt_w1n_ryu_hot(
      (q + int64_t{1}),
      next,
      al_if((next >= (e4 * int64_t{2})), [&]() { return (e4 * int64_t{2}); }, [&]() { return e4; }),
      inv,
      al_cons(al_div(v, u), al_cons(al_mod(v, u), acc))
    );
  }
}

/// Multiplicative-inverse divisibility pairs for 5^p, p = 0..23: (inv(5)^p mod 2^64, floor((2^64 - 1) / 5^p)). A u64 v is
/// a multiple of 5^p exactly when (v * inv) mod 2^64 <= the bound, the O(1) form of Ryu's 5^q trailing-zero loops.
[[nodiscard]] AlVal xa_air_rt_w1n_p5div_list(auto p, auto inv, auto p5, auto acc) {
  if (p > int64_t{23}) {
    return al_reverse(acc);
  } else {
    return xa_air_rt_w1n_p5div_list(
      (p + int64_t{1}),
      al_mod((inv * al_big_int("14757395258967641293")), al_big_int("18446744073709551616")),
      (p5 * int64_t{5}),
      al_cons(al_div(al_big_int("18446744073709551615"), p5), al_cons(inv, acc))
    );
  }
}

/// Returns IEEE-754 bit patterns for exact f64 powers of 10 (10^0..10^22) for fast float conversion.
[[nodiscard]] AlVal xa_air_rt_w1n_f64_pow10_list() {
  return sexp(
    int64_t{4607182418800017408LL},
    int64_t{4621819117588971520LL},
    int64_t{4636737291354636288LL},
    int64_t{4652007308841189376LL},
    int64_t{4666723172467343360LL},
    int64_t{4681608360884174848LL},
    int64_t{4696837146684686336LL},
    int64_t{4711630319722168320LL},
    int64_t{4726483295884279808LL},
    int64_t{4741671816366391296LL},
    int64_t{4756540486875873280LL},
    int64_t{4771362005757984768LL},
    int64_t{4786511204640096256LL},
    int64_t{4801453603149578240LL},
    int64_t{4816244402031689728LL},
    int64_t{4831355200913801216LL},
    int64_t{4846369599423283200LL},
    int64_t{4861130398305394688LL},
    int64_t{4876203697187506176LL},
    int64_t{4891288408196988160LL},
    int64_t{4906019910204099648LL},
    int64_t{4921056587992461136LL},
    int64_t{4936209963552724370LL}
  );
}

/// Returns the 20 unsigned 64-bit powers of ten (10^0..10^19) emitted into `rt_d_ryu_pow10_u64`: Ryu digit counts,
/// fraction splits and the floor(log10) of any u64 interval width index it directly.
[[nodiscard]] AlVal xa_air_rt_w1n_pow10_u64_list() {
  return sexp(
    int64_t{1},
    int64_t{10},
    int64_t{100},
    int64_t{1000},
    int64_t{10000},
    int64_t{100000},
    int64_t{1000000},
    int64_t{10000000},
    int64_t{100000000},
    int64_t{1000000000},
    int64_t{10000000000LL},
    int64_t{100000000000LL},
    int64_t{1000000000000LL},
    int64_t{10000000000000LL},
    int64_t{100000000000000LL},
    int64_t{1000000000000000LL},
    int64_t{10000000000000000LL},
    int64_t{100000000000000000LL},
    int64_t{1000000000000000000LL},
    al_big_int("10000000000000000000")
  );
}

/// Builds the raw byte table of 100 pre-allocated 24-byte Alien string heap objects ("0".."99")
/// so rt_b_number_to_string returns static immutable strings with zero nursery allocation for 0..99.
[[nodiscard]] AlVal xa_air_rt_w1n_i100_strs_rev(auto n, auto acc) {
  if (n < int64_t{0}) {
    return acc;
  } else {
    const auto two = (n >= int64_t{10});
    const auto q = al_if(al_truthy(two), [&]() { return al_div(n, int64_t{10}); }, [&]() { return int64_t{0}; });
    const auto b0 = (al_if(al_truthy(two), [&]() { return q; }, [&]() { return n; }) + int64_t{48});
    const auto b1 = al_if(al_truthy(two), [&]() { return ((n - (q * int64_t{10})) + int64_t{48}); }, [&]() { return int64_t{0}; });
    const auto slen = (al_truthy(two) ? int64_t{2} : int64_t{1});
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = al_cons(int64_t{0}, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(int64_t{0}, _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(int64_t{0}, _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(int64_t{0}, _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(int64_t{0}, _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(int64_t{0}, _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(b1, _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(b0, _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(int64_t{0}, _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(int64_t{0}, _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(int64_t{0}, _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = al_cons(int64_t{0}, _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = al_cons(int64_t{0}, _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = al_cons(int64_t{0}, _x_th_14);
    [[maybe_unused]] const auto _x_th_16 = al_cons(int64_t{0}, _x_th_15);
    [[maybe_unused]] const auto _x_th_17 = al_cons(slen, _x_th_16);
    [[maybe_unused]] const auto _x_th_18 = al_cons(int64_t{0}, _x_th_17);
    [[maybe_unused]] const auto _x_th_19 = al_cons(int64_t{0}, _x_th_18);
    [[maybe_unused]] const auto _x_th_20 = al_cons(int64_t{0}, _x_th_19);
    [[maybe_unused]] const auto _x_th_21 = al_cons(int64_t{0}, _x_th_20);
    [[maybe_unused]] const auto _x_th_22 = al_cons(int64_t{0}, _x_th_21);
    [[maybe_unused]] const auto _x_th_23 = al_cons(int64_t{0}, _x_th_22);
    [[maybe_unused]] const auto _x_th_24 = al_cons(int64_t{24}, _x_th_23);
    [[maybe_unused]] const auto _x_th_25 = al_cons(int64_t{16}, _x_th_24);
    return xa_air_rt_w1n_i100_strs_rev((n - int64_t{1}), _x_th_25);
  }
}

/// Public export returning Wave 1 Numerics static (data ...) forms: special-float/error strings,
/// cached 0..99 string table, 2-digit decimal pair table, exact f64 powers of 10, and compressed Ryu tables.
[[nodiscard]] AlVal xa_air_rt_w1n_data() {
  return al_list(
    sexp(
      al_sym("data"),
      "rt_d_msg_f64_int",
      "string",
      "f64->int: value is NaN, infinite, or outside the 64-bit integer range\n"
    ),
    sexp(
      al_sym("data"),
      "rt_d_msg_bits_f64",
      "string",
      "bits->f64 expects an integer from 0 to 18446744073709551615\n"
    ),
    sexp(al_sym("data"), "rt_d_nan", "string", "nan"),
    sexp(al_sym("data"), "rt_d_inf", "string", "inf"),
    sexp(al_sym("data"), "rt_d_neg_inf", "string", "-inf"),
    sexp(al_sym("data"), "rt_d_pos_zero", "string", "0.0"),
    sexp(al_sym("data"), "rt_d_neg_zero", "string", "-0.0"),
    sexp(al_sym("data"), "rt_d_zero_str", "string", "0"),
    sexp(al_sym("data"), "rt_d_w1n_sb_mem", "string", "Sandbox memory limit exceeded"),
    sexp(
      al_sym("data"),
      "rt_d_digits100",
      "string",
      "00010203040506070809101112131415161718192021222324252627282930313233343536373839404142434445464748495051525354555657585960616263646566676869707172737475767778798081828384858687888990919293949596979899"
    ),
    al_list(
      al_sym("data"),
      "rt_d_w1n_i100_strs",
      "raw",
      xa_air_rt_w1n_i100_strs_rev(int64_t{99}, nullptr)
    ),
    al_list(
      al_sym("data"),
      "rt_d_f64_pow10",
      "raw",
      xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_f64_pow10_list(), nullptr)
    ),
    al_list(
      al_sym("data"),
      "rt_d_w1n_ryu_hot_pos",
      "raw",
      xa_air_rt_pal_u64s_bytes(
        xa_air_rt_w1n_ryu_hot(int64_t{0}, int64_t{1}, int64_t{1}, nullptr, nullptr),
        nullptr
      )
    ),
    al_list(
      al_sym("data"),
      "rt_d_w1n_ryu_hot_inv",
      "raw",
      xa_air_rt_pal_u64s_bytes(
        xa_air_rt_w1n_ryu_hot(int64_t{0}, int64_t{1}, int64_t{1}, true, nullptr),
        nullptr
      )
    ),
    al_list(
      al_sym("data"),
      "rt_d_ryu_pow10_u64",
      "raw",
      xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_pow10_u64_list(), nullptr)
    ),
    al_list(
      al_sym("data"),
      "rt_d_w1n_p5div",
      "raw",
      xa_air_rt_pal_u64s_bytes(
        xa_air_rt_w1n_p5div_list(int64_t{0}, int64_t{1}, int64_t{1}, nullptr),
        nullptr
      )
    ),
    al_list(
      al_sym("data"),
      "rt_d_ryu_p5",
      "raw",
      xa_air_rt_pal_u64s_bytes(
        xa_air_rt_w1n_p5_list_loop(int64_t{26}, int64_t{1}, nullptr),
        nullptr
      )
    ),
    al_list(
      al_sym("data"),
      "rt_d_ryu_bsp",
      "raw",
      xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_ryu_bsp_list(), nullptr)
    ),
    al_list(
      al_sym("data"),
      "rt_d_ryu_binv",
      "raw",
      xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_ryu_binv_list(), nullptr)
    ),
    al_list(
      al_sym("data"),
      "rt_d_ryu_csp",
      "raw",
      xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_ryu_csp_list(), nullptr)
    ),
    al_list(
      al_sym("data"),
      "rt_d_ryu_cinv",
      "raw",
      xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_ryu_cinv_list(), nullptr)
    )
  );
}

/// Scan a bounded byte span once (with 8-byte SWAR chunks for long fixnums). A non-fixnum result encodes the first digit's offset and the minus flag.
[[nodiscard]] AlVal xa_air_rt_w1n_parse_fixnum_fast_routine() {
  return sexp(
    al_sym("routine"),
    "rt_w1n_parse_fixnum_fast",
    sexp(sexp(al_sym("buf"), al_sym("i64")), sexp(al_sym("n"), al_sym("i64"))),
    al_sym("->"),
    sexp(al_sym("i64")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("if"),
      sexp(al_sym("<="), al_sym("n"), int64_t{0}),
      sexp(al_sym("ret"), int64_t{0})
    ),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(al_sym("end"), al_sym("i64"), sexp(al_sym("+"), al_sym("buf"), al_sym("n"))),
        sexp(al_sym("p"), al_sym("i64"), al_sym("buf")),
        sexp(
          al_sym("c"),
          al_sym("i64"),
          sexp(
            al_sym("zext"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i8"), sexp(al_sym("i64->ptr"), al_sym("p")), int64_t{0})
          )
        ),
        sexp(al_sym("mask"), al_sym("i64"), int64_t{0})
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("u<="), al_sym("c"), int64_t{32}),
        sexp(
          al_sym("while"),
          sexp(al_sym("u<"), al_sym("p"), al_sym("end")),
          sexp(
            al_sym("set!"),
            al_sym("c"),
            sexp(
              al_sym("zext"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i8"), sexp(al_sym("i64->ptr"), al_sym("p")), int64_t{0})
            )
          ),
          sexp(al_sym("if"), sexp(al_sym("u>"), al_sym("c"), int64_t{32}), sexp(al_sym("break"))),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym("!="), al_sym("c"), int64_t{32}),
              sexp(al_sym("!="), al_sym("c"), int64_t{10}),
              sexp(al_sym("!="), al_sym("c"), int64_t{9}),
              sexp(al_sym("!="), al_sym("c"), int64_t{13})
            ),
            sexp(al_sym("break"))
          ),
          sexp(al_sym("set!"), al_sym("p"), sexp(al_sym("+"), al_sym("p"), int64_t{1}))
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("u>="), al_sym("p"), al_sym("end")),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("c"), int64_t{45}),
        sexp(
          al_sym("progn"),
          sexp(al_sym("set!"), al_sym("mask"), int64_t{-1}),
          sexp(al_sym("set!"), al_sym("p"), sexp(al_sym("+"), al_sym("p"), int64_t{1}))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("c"), int64_t{43}),
          sexp(al_sym("set!"), al_sym("p"), sexp(al_sym("+"), al_sym("p"), int64_t{1}))
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("u>"), sexp(al_sym("-"), al_sym("end"), al_sym("p")), int64_t{18}),
        sexp(
          al_sym("ret"),
          sexp(
            al_sym("or"),
            sexp(al_sym("shl"), sexp(al_sym("-"), al_sym("p"), al_sym("buf")), int64_t{2}),
            sexp(
              al_sym("select"),
              sexp(al_sym("=="), al_sym("mask"), int64_t{0}),
              int64_t{1},
              int64_t{3}
            )
          )
        )
      ),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("acc"), al_sym("i64"), int64_t{0})),
        sexp(
          al_sym("while"),
          sexp(al_sym("u<="), sexp(al_sym("+"), al_sym("p"), int64_t{8}), al_sym("end")),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("v0"),
                al_sym("i64"),
                sexp(
                  al_sym("xor"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("p")), int64_t{0}),
                  int64_t{3472328296227680304LL}
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("!="),
                sexp(
                  al_sym("and"),
                  sexp(
                    al_sym("or"),
                    al_sym("v0"),
                    sexp(al_sym("+"), al_sym("v0"), int64_t{434041037028460038LL})
                  ),
                  int64_t{-1085102592571150096LL}
                ),
                int64_t{0}
              ),
              sexp(al_sym("break"))
            ),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(
                  al_sym("v1"),
                  al_sym("i64"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("shr"), sexp(al_sym("*"), al_sym("v0"), int64_t{2561}), int64_t{8}),
                    int64_t{71777214294589695LL}
                  )
                ),
                sexp(
                  al_sym("v2"),
                  al_sym("i64"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("shr"), sexp(al_sym("*"), al_sym("v1"), int64_t{6553601}), int64_t{16}),
                    int64_t{281470681808895LL}
                  )
                ),
                sexp(
                  al_sym("d8"),
                  al_sym("i64"),
                  sexp(
                    al_sym("shr"),
                    sexp(al_sym("*"), al_sym("v2"), int64_t{42949672960001LL}),
                    int64_t{32}
                  )
                )
              ),
              sexp(
                al_sym("set!"),
                al_sym("acc"),
                sexp(al_sym("+"), sexp(al_sym("*"), al_sym("acc"), int64_t{100000000}), al_sym("d8"))
              ),
              sexp(al_sym("set!"), al_sym("p"), sexp(al_sym("+"), al_sym("p"), int64_t{8}))
            )
          )
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("u<"), al_sym("p"), al_sym("end")),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("d"),
                al_sym("i64"),
                sexp(
                  al_sym("-"),
                  sexp(
                    al_sym("zext"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i8"), sexp(al_sym("i64->ptr"), al_sym("p")), int64_t{0})
                  ),
                  int64_t{48}
                )
              )
            ),
            sexp(al_sym("if"), sexp(al_sym("u>"), al_sym("d"), int64_t{9}), sexp(al_sym("break"))),
            sexp(
              al_sym("set!"),
              al_sym("acc"),
              sexp(al_sym("+"), sexp(al_sym("*"), al_sym("acc"), int64_t{10}), al_sym("d"))
            ),
            sexp(al_sym("set!"), al_sym("p"), sexp(al_sym("+"), al_sym("p"), int64_t{1}))
          )
        ),
        sexp(
          al_sym("ret"),
          sexp(
            al_sym("shl"),
            sexp(al_sym("-"), sexp(al_sym("xor"), al_sym("acc"), al_sym("mask")), al_sym("mask")),
            int64_t{3}
          )
        )
      )
    )
  );
}

/// Typed Alien-S decimal exponent scanner leaf (`(slice u8) pos -> i64`, `noguard`, checked `at` proven in bounds).
/// Shared by `rt_el_scan` and `rt_f64_parse_exact`; parses `e`/`E`, optional sign, and digits clamped once `e_val > 10^14`.
[[nodiscard]] AlVal xa_air_rt_w1n_scan_dec_exp_routine() {
  return xa_air_rt_s_expand(
    sexp(
      al_sym("def"),
      al_sym("rt_w1n_scan_dec_exp"),
      sexp(
        sexp(al_sym("s"), sexp(al_sym("slice"), al_sym("u8"))),
        sexp(al_sym("pos"), al_sym("i64"))
      ),
      al_sym("->"),
      al_sym("i64"),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("n"), al_sym("i64"), sexp(al_sym("len"), al_sym("s"))),
          sexp(al_sym("i"), al_sym("i64"), al_sym("pos")),
          sexp(al_sym("e_val"), al_sym("i64"), int64_t{0}),
          sexp(al_sym("e_neg"), al_sym("i64"), int64_t{0})
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("<"), al_sym("i"), int64_t{0}),
            sexp(al_sym(">="), al_sym("i"), al_sym("n"))
          ),
          sexp(al_sym("return"), int64_t{0})
        ),
        sexp(
          al_sym("let*"),
          sexp(sexp(al_sym("ce"), al_sym("i64"), sexp(al_sym("at"), al_sym("s"), al_sym("i")))),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym("!="), al_sym("ce"), int64_t{101}),
              sexp(al_sym("!="), al_sym("ce"), int64_t{69})
            ),
            sexp(al_sym("return"), int64_t{0})
          ),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1})),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("i"), al_sym("n")),
            sexp(
              al_sym("let*"),
              sexp(sexp(al_sym("ce1"), al_sym("i64"), sexp(al_sym("at"), al_sym("s"), al_sym("i")))),
              sexp(
                al_sym("if"),
                sexp(al_sym("="), al_sym("ce1"), int64_t{45}),
                sexp(
                  al_sym("progn"),
                  sexp(al_sym("set!"), al_sym("e_neg"), int64_t{1}),
                  sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("="), al_sym("ce1"), int64_t{43}),
                  sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
                )
              )
            )
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("i"), al_sym("n")),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(
                  al_sym("d"),
                  al_sym("i64"),
                  sexp(al_sym("-"), sexp(al_sym("at"), al_sym("s"), al_sym("i")), int64_t{48})
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("u>"), al_sym("d"), int64_t{9}),
                sexp(
                  al_sym("return"),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("!="), al_sym("e_neg"), int64_t{0}),
                    sexp(al_sym("-"), int64_t{0}, al_sym("e_val")),
                    al_sym("e_val")
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("<="), al_sym("e_val"), int64_t{100000000000000LL}),
                sexp(
                  al_sym("set!"),
                  al_sym("e_val"),
                  sexp(al_sym("+"), sexp(al_sym("*"), al_sym("e_val"), int64_t{10}), al_sym("d"))
                )
              ),
              sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
            )
          ),
          sexp(
            al_sym("return"),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("e_neg"), int64_t{0}),
              sexp(al_sym("-"), int64_t{0}, al_sym("e_val")),
              al_sym("e_val")
            )
          )
        )
      )
    )
  );
}

/// Alien-S let* bindings converting r (< 10^8) into its eight ASCII digits as the i64 `out`, first digit in the low byte,
/// with no table loads: 4+4 digits into 32-bit lanes, 2+2 into 16-bit lanes, then tens/ones bytes plus '0'. Lane
/// products stay below their lane width, so no carry crosses lanes.
[[nodiscard]] AlVal xa_air_rt_w1n_swar8_binds(auto r, auto out) {
  return al_list(
    al_list(
      al_sym("sw_h"),
      al_sym("i64"),
      al_list(al_sym("shr"), al_list(al_sym("*"), r, int64_t{109951163}), int64_t{40})
    ),
    al_list(
      al_sym("sw_v"),
      al_sym("i64"),
      al_list(
        al_sym("or"),
        al_sym("sw_h"),
        al_list(
          al_sym("shl"),
          al_list(al_sym("-"), r, sexp(al_sym("*"), al_sym("sw_h"), int64_t{10000})),
          int64_t{32}
        )
      )
    ),
    sexp(
      al_sym("sw_t"),
      al_sym("i64"),
      sexp(
        al_sym("and"),
        sexp(al_sym("shr"), sexp(al_sym("*"), al_sym("sw_v"), int64_t{10486}), int64_t{20}),
        int64_t{545460846719LL}
      )
    ),
    sexp(
      al_sym("sw_w"),
      al_sym("i64"),
      sexp(
        al_sym("+"),
        sexp(al_sym("shl"), al_sym("sw_v"), int64_t{16}),
        sexp(al_sym("*"), al_sym("sw_t"), int64_t{-6553599})
      )
    ),
    sexp(
      al_sym("sw_d"),
      al_sym("i64"),
      sexp(
        al_sym("and"),
        sexp(al_sym("shr"), sexp(al_sym("*"), al_sym("sw_w"), int64_t{103}), int64_t{10}),
        int64_t{4222189076152335LL}
      )
    ),
    al_list(
      out,
      al_sym("i64"),
      sexp(
        al_sym("+"),
        sexp(
          al_sym("+"),
          sexp(al_sym("shl"), al_sym("sw_w"), int64_t{8}),
          sexp(al_sym("*"), al_sym("sw_d"), int64_t{-2559})
        ),
        int64_t{3472328296227680304LL}
      )
    )
  );
}

/// Alien-S expression for exact decimal digit count (`1..8`) of `x` (`0 <= x < 10^8`) in 3 comparisons.
[[nodiscard]] AlVal xa_air_rt_w1n_dlen8(auto x) {
  return al_list(
    al_sym("if"),
    al_list(al_sym("u<"), x, int64_t{10000}),
    al_list(
      al_sym("if"),
      al_list(al_sym("u<"), x, int64_t{100}),
      al_list(al_sym("if"), al_list(al_sym("u<"), x, int64_t{10}), int64_t{1}, int64_t{2}),
      al_list(al_sym("if"), al_list(al_sym("u<"), x, int64_t{1000}), int64_t{3}, int64_t{4})
    ),
    al_list(
      al_sym("if"),
      al_list(al_sym("u<"), x, int64_t{1000000}),
      al_list(al_sym("if"), al_list(al_sym("u<"), x, int64_t{100000}), int64_t{5}, int64_t{6}),
      al_list(
        al_sym("if"),
        al_list(al_sym("u<"), x, int64_t{10000000}),
        int64_t{7},
        int64_t{8}
      )
    )
  );
}

/// Alien-S statement storing exact `d` (`1..8`) decimal digits of `x` (`0 <= x < 10^8`) at `dst[0..d)` via SWAR8.
[[nodiscard]] AlVal xa_air_rt_w1n_put_d8(auto dst, auto x, auto d) {
  return al_list(
    al_sym("if"),
    al_list(al_sym("=="), d, int64_t{1}),
    al_list(
      al_sym("store"),
      al_sym("i8"),
      dst,
      int64_t{0},
      al_list(al_sym("trunc"), al_sym("i8"), al_list(al_sym("+"), x, int64_t{48}))
    ),
    al_list(
      al_sym("let*"),
      al_append(xa_air_rt_w1n_swar8_binds(x, al_sym("sw_o")), al_list(
        al_list(
          al_sym("sw_r"),
          al_sym("i64"),
          al_list(
            al_sym("shr"),
            al_sym("sw_o"),
            al_list(al_sym("shl"), al_list(al_sym("-"), int64_t{8}, d), int64_t{3})
          )
        )
      )),
      al_list(
        al_sym("if"),
        al_list(al_sym("=="), d, int64_t{8}),
        al_list(al_sym("store"), al_sym("i64"), dst, int64_t{0}, al_sym("sw_r")),
        al_list(
          al_sym("if"),
          al_list(al_sym("u>="), d, int64_t{4}),
          al_list(
            al_sym("let"),
            al_list(
              al_list(
                al_sym("sh4"),
                al_sym("i64"),
                al_list(al_sym("shl"), al_list(al_sym("-"), d, int64_t{4}), int64_t{3})
              )
            ),
            al_list(
              al_sym("store"),
              al_sym("i32"),
              dst,
              int64_t{0},
              sexp(al_sym("trunc"), al_sym("i32"), al_sym("sw_r"))
            ),
            al_list(
              al_sym("store"),
              al_sym("i32"),
              dst,
              al_list(al_sym("-"), d, int64_t{4}),
              sexp(al_sym("trunc"), al_sym("i32"), sexp(al_sym("shr"), al_sym("sw_r"), al_sym("sh4")))
            )
          ),
          al_list(
            al_sym("let"),
            al_list(
              al_list(
                al_sym("sh2"),
                al_sym("i64"),
                al_list(al_sym("shl"), al_list(al_sym("-"), d, int64_t{2}), int64_t{3})
              )
            ),
            al_list(
              al_sym("store"),
              al_sym("i16"),
              dst,
              int64_t{0},
              sexp(al_sym("trunc"), al_sym("i16"), al_sym("sw_r"))
            ),
            al_list(
              al_sym("store"),
              al_sym("i16"),
              dst,
              al_list(al_sym("-"), d, int64_t{2}),
              sexp(al_sym("trunc"), al_sym("i16"), sexp(al_sym("shr"), al_sym("sw_r"), al_sym("sh2")))
            )
          )
        )
      )
    )
  );
}

/// Zip template keys and values into a (key . val) alist for xa-air-rt-pal-ffi-sub (fail-closed on arity mismatch).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_zip(auto keys, auto vals, auto acc) {
  if (al_is_null(keys) && al_is_null(vals)) {
    return al_reverse(acc);
  } else if (al_is_null(keys) || al_is_null(vals)) {
    throw std::runtime_error(al_str("xa-air-rt-w1n-zip: arity mismatch"));
  } else {
    return xa_air_rt_w1n_zip(
      al_tail(keys),
      al_tail(vals),
      al_cons(al_cons(al_head(keys), al_head(vals)), acc)
    );
  }
}

/// Populate an O(1) hash map from a numeric template alist.
// local
[[nodiscard]] AlVal xa_air_rt_w1n_fill_nmap(auto tbl, auto m) {
  if (al_is_null(tbl)) {
    return m;
  } else {
    const auto e = al_head(tbl);
    return xa_air_rt_w1n_fill_nmap(al_tail(tbl), al_put(m, al_head(e), al_tail(e)));
  }
}

/// Look up an integer template id in the O(1) numeric template map (fail-closed on unknown id).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_num_lookup(auto tid, auto nmap) {
  const auto e = al_get(nmap, tid);
  if (al_is_null(e)) {
    throw std::runtime_error(al_str("xa-air-rt-w1n: unknown numeric template"));
  } else {
    return e;
  }
}

/// Populate a hash map from the symbol shorthand table plus built-in $x0..$x16 tags (O(1) lookup).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_fill_smap(auto tbl, auto m) {
  if (al_is_null(tbl)) {
    return m;
  } else {
    const auto e = al_head(tbl);
    return xa_air_rt_w1n_fill_smap(al_tail(tbl), al_put(m, al_head(e), al_tail(e)));
  }
}

/// Build the combined O(1) symbol dispatch map (built-in $x* -> fixnum tag, stbl -> (keys body)).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_make_smap(auto stbl) {
  return xa_air_rt_w1n_fill_smap(
    stbl,
    al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(AlMap{}, al_sym("$x0"), int64_t{0}), al_sym("$x1"), int64_t{1}), al_sym("$x2"), int64_t{2}), al_sym("$x3"), int64_t{3}), al_sym("$x7"), int64_t{7}), al_sym("$x8"), int64_t{8}), al_sym("$x9"), int64_t{9}), al_sym("$x10"), int64_t{10}), al_sym("$x11"), int64_t{11}), al_sym("$x12"), int64_t{12}), al_sym("$x13"), int64_t{13}), al_sym("$x16"), int64_t{16})
  );
}

/// Prepend reversed acc onto tail in tail position.
// local
[[nodiscard]] AlVal xa_air_rt_w1n_rev_prepend(auto acc, auto tail) {
  if (al_is_null(acc)) {
    return tail;
  } else {
    return xa_air_rt_w1n_rev_prepend(al_tail(acc), al_cons(al_head(acc), tail));
  }
}

/// Expand ($x2 k1 v1 ...) -> ((k1 i64 v1) ...) prepended onto rest (tail-recursive, fail-closed on odd args).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_exp_i64_binds(auto xs, auto acc, auto rest) {
  if (al_is_null(xs)) {
    return xa_air_rt_w1n_rev_prepend(acc, rest);
  } else if (al_is_null(al_tail(xs))) {
    throw std::runtime_error(al_str("xa-air-rt-w1n-exp-i64-binds: odd arg count"));
  } else {
    return xa_air_rt_w1n_exp_i64_binds(
      al_tail(al_tail(xs)),
      al_cons(al_list(al_head(xs), al_sym("i64"), al_head(al_tail(xs))), acc),
      rest
    );
  }
}

/// Expand ($x3 pa o1 v1 ...) -> ((store i64 pa o1 v1) ...) prepended onto rest (tail-recursive, fail-closed on odd args).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_exp_stores(auto pa, auto xs, auto acc, auto rest) {
  if (al_is_null(xs)) {
    return xa_air_rt_w1n_rev_prepend(acc, rest);
  } else if (al_is_null(al_tail(xs))) {
    throw std::runtime_error(al_str("xa-air-rt-w1n-exp-stores: odd arg count"));
  } else {
    return xa_air_rt_w1n_exp_stores(
      pa,
      al_tail(al_tail(xs)),
      al_cons(al_list(al_sym("store"), al_sym("i64"), pa, al_head(xs), al_head(al_tail(xs))), acc),
      rest
    );
  }
}

/// Expand ($x7 x1 x2 ...) -> ((x1 i64) (x2 i64) ...) prepended onto rest (tail-recursive).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_exp_params(auto xs, auto acc, auto rest) {
  if (al_is_null(xs)) {
    return xa_air_rt_w1n_rev_prepend(acc, rest);
  } else {
    return xa_air_rt_w1n_exp_params(
      al_tail(xs),
      al_cons(al_list(al_head(xs), al_sym("i64")), acc),
      rest
    );
  }
}

/// Expand ($x10 k1 v1 ...) -> ((set! k1 v1) ...) prepended onto rest (tail-recursive, fail-closed on odd args).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_exp_sets(auto xs, auto acc, auto rest) {
  if (al_is_null(xs)) {
    return xa_air_rt_w1n_rev_prepend(acc, rest);
  } else if (al_is_null(al_tail(xs))) {
    throw std::runtime_error(al_str("xa-air-rt-w1n-exp-sets: odd arg count"));
  } else {
    return xa_air_rt_w1n_exp_sets(
      al_tail(al_tail(xs)),
      al_cons(al_list(al_sym("set!"), al_head(xs), al_head(al_tail(xs))), acc),
      rest
    );
  }
}

/// Splice rows through numeric template (keys body) onto rest (tail-recursive).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_exp_rows(auto keys, auto body, auto rows, auto acc, auto rest) {
  if (al_is_null(rows)) {
    return xa_air_rt_w1n_rev_prepend(acc, rest);
  } else {
    const auto sub = xa_air_rt_pal_ffi_sub(body, xa_air_rt_w1n_zip(keys, al_head(rows), nullptr));
    return xa_air_rt_w1n_exp_rows(
      keys,
      body,
      al_tail(rows),
      xa_air_rt_w1n_rev_prepend(sub, acc),
      rest
    );
  }
}

/// Zip keys with the first (len keys) elements of args, returning (alist . remaining-args); fail-closed on short chunk.
// local
[[nodiscard]] AlVal xa_air_rt_w1n_take_zip(auto keys, auto args, auto acc) {
  if (al_is_null(keys)) {
    return al_cons(al_reverse(acc), args);
  } else if (al_is_null(args)) {
    throw std::runtime_error(al_str("xa-air-rt-w1n-take-zip: short chunk"));
  } else {
    return xa_air_rt_w1n_take_zip(
      al_tail(keys),
      al_tail(args),
      al_cons(al_cons(al_head(keys), al_head(args)), acc)
    );
  }
}

/// Splice flat chunked args (arity = len keys) through numeric template (keys body) onto rest (tail-recursive).
/// Rejects non-empty args against a 0-key template to prevent non-termination.
// local
[[nodiscard]] AlVal xa_air_rt_w1n_exp_chunks(auto keys, auto body, auto args, auto acc, auto rest) {
  if (al_is_null(args)) {
    return xa_air_rt_w1n_rev_prepend(acc, rest);
  } else if (al_is_null(keys)) {
    throw std::runtime_error(al_str("xa-air-rt-w1n-exp-chunks: zero-arity splice with args"));
  } else {
    const auto p = xa_air_rt_w1n_take_zip(keys, args, nullptr);
    const auto sub = xa_air_rt_pal_ffi_sub(body, al_head(p));
    return xa_air_rt_w1n_exp_chunks(
      keys,
      body,
      al_tail(p),
      xa_air_rt_w1n_rev_prepend(sub, acc),
      rest
    );
  }
}

/// Built-in compact AIR shorthands (reusing already-interned $x* symbols):
///   ($x0 tid a...) -> numeric template tid | ($x1 tid rows) -> splice rows through tid
///   ($x2 k v...) -> ((k i64 v)...) | ($x3 pa o v...) -> ((store i64 pa o v)...) | ($x7 x...) -> ((x i64)...)
///   ($x8 (k v...) body...) -> (let* (($x2 k v...)) body...) | ($x9 (k v...) body...) -> (let (($x2 k v...)) body...)
///   ($x10 k v...) -> ((set! k v)...) | ($x11 c b...) -> (if c (progn b...))
///   ($x12 x b...) -> (if (!= x 0) b...) | ($x13 x b...) -> (if (== x 0) b...) | ($x16 c a...) -> (if c (tailcall a...))
///   (tid a...) [tid > 0] -> numeric template tid | (-tid a...) [tid > 0] -> chunk-splice tid
///   (-101 x) -> w1n-dlen8 | (-102 dst x d) -> w1n-put-d8 | (-103 r out) -> w1n-swar8-binds
/// Expand one numeric-headed form (hd . args) onto pend.
// local
[[nodiscard]] AlVal xa_air_rt_w1n_expand_num(auto hd, auto args, auto pend, auto nvec) {
  if (hd == int64_t{-101}) {
    return al_cons(xa_air_rt_w1n_dlen8(al_head(args)), pend);
  } else if (hd == int64_t{-102}) {
    return al_cons(xa_air_rt_w1n_put_d8(
      al_head(args),
      al_head(al_tail(args)),
      al_head(al_tail(al_tail(args)))
    ), pend);
  } else if (hd == int64_t{-103}) {
    return al_cons(xa_air_rt_w1n_swar8_binds(al_head(args), al_head(al_tail(args))), pend);
  } else if (hd > int64_t{0}) {
    const auto e = xa_air_rt_w1n_num_lookup(hd, nvec);
    return al_cons(xa_air_rt_pal_ffi_sub(al_head(al_tail(e)), xa_air_rt_w1n_zip(al_head(e), args, nullptr)), pend);
  } else if (hd < int64_t{0}) {
    const auto e = xa_air_rt_w1n_num_lookup(al_fx_sub(int64_t{0}, hd), nvec);
    return xa_air_rt_w1n_exp_chunks(al_head(e), al_head(al_tail(e)), args, nullptr, pend);
  } else {
    throw std::runtime_error(al_str("xa-air-rt-w1n-expand-hd: template id 0 not allowed in body"));
  }
}

/// Expand one symbol-shorthand hit (fixnum tag for built-in $x* or (keys body) pair from stbl) onto pend.
// local
[[nodiscard]] AlVal xa_air_rt_w1n_expand_sym(auto hit, auto args, auto pend, auto nvec) {
  if (al_is_pair(hit)) {
    return al_cons(xa_air_rt_pal_ffi_sub(
      al_head(al_tail(hit)),
      xa_air_rt_w1n_zip(al_head(hit), args, nullptr)
    ), pend);
  } else {
    if (hit == int64_t{0}) {
      const auto e = xa_air_rt_w1n_num_lookup(al_head(args), nvec);
      return al_cons(xa_air_rt_pal_ffi_sub(
        al_head(al_tail(e)),
        xa_air_rt_w1n_zip(al_head(e), al_tail(args), nullptr)
      ), pend);
    } else if (hit == int64_t{1}) {
      const auto e = xa_air_rt_w1n_num_lookup(al_head(args), nvec);
      return xa_air_rt_w1n_exp_rows(
        al_head(e),
        al_head(al_tail(e)),
        al_head(al_tail(args)),
        nullptr,
        pend
      );
    } else if (hit == int64_t{2}) {
      return xa_air_rt_w1n_exp_i64_binds(args, nullptr, pend);
    } else if (hit == int64_t{3}) {
      return xa_air_rt_w1n_exp_stores(al_head(args), al_tail(args), nullptr, pend);
    } else if (hit == int64_t{7}) {
      return xa_air_rt_w1n_exp_params(args, nullptr, pend);
    } else if (hit == int64_t{8}) {
      return al_cons(al_cons(al_sym("let*"), al_cons(al_list(al_cons(al_sym("$x2"), al_head(args))), al_tail(args))), pend);
    } else if (hit == int64_t{9}) {
      return al_cons(al_cons(al_sym("let"), al_cons(al_list(al_cons(al_sym("$x2"), al_head(args))), al_tail(args))), pend);
    } else if (hit == int64_t{10}) {
      return xa_air_rt_w1n_exp_sets(args, nullptr, pend);
    } else if (hit == int64_t{11}) {
      return al_cons(al_list(al_sym("if"), al_head(args), al_cons(al_sym("progn"), al_tail(args))), pend);
    } else if (hit == int64_t{12}) {
      return al_cons(al_cons(al_sym("if"), al_cons(al_list(al_sym("!="), al_head(args), int64_t{0}), al_tail(args))), pend);
    } else if (hit == int64_t{13}) {
      return al_cons(al_cons(al_sym("if"), al_cons(al_list(al_sym("=="), al_head(args), int64_t{0}), al_tail(args))), pend);
    } else {
      return al_cons(al_list(al_sym("if"), al_head(args), al_cons(al_sym("tailcall"), al_tail(args))), pend);
    }
  }
}

/// Iterative tail-recursive S-expression walker expanding w1n template shorthands (O(1) dispatch).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_walk(auto pend, auto done, auto stk, auto nvec, auto smap) {
  if (al_is_null(pend)) {
    const auto res = al_reverse(done);
    if (al_is_null(stk)) {
      return res;
    } else {
      const auto fr = al_head(stk);
      return xa_air_rt_w1n_walk(al_head(fr), al_cons(res, al_tail(fr)), al_tail(stk), nvec, smap);
    }
  } else {
    const auto el = al_head(pend);
    const auto rest = al_tail(pend);
    if (al_is_pair(el)) {
      const auto hd = al_head(el);
      if (al_is_int(hd)) {
        return xa_air_rt_w1n_walk(
          xa_air_rt_w1n_expand_num(hd, al_tail(el), rest, nvec),
          done,
          stk,
          nvec,
          smap
        );
      } else if (al_is_sym(hd)) {
        const auto hit = al_get(smap, hd);
        if (al_is_null(hit)) {
          return xa_air_rt_w1n_walk(el, nullptr, al_cons(al_cons(rest, done), stk), nvec, smap);
        } else {
          return xa_air_rt_w1n_walk(
            xa_air_rt_w1n_expand_sym(hit, al_tail(el), rest, nvec),
            done,
            stk,
            nvec,
            smap
          );
        }
      } else {
        return xa_air_rt_w1n_walk(el, nullptr, al_cons(al_cons(rest, done), stk), nvec, smap);
      }
    } else {
      return xa_air_rt_w1n_walk(rest, al_cons(el, done), stk, nvec, smap);
    }
  }
}

/// Normalize a compact noguard routine header (routine name params ret body...) -> full AIR header.
// local
[[nodiscard]] AlVal xa_air_rt_w1n_norm_hdr(auto r) {
  const auto r3 = al_tail(al_tail(al_tail(r)));
  if (al_is_pair(r3) && al_eq(al_head(r3), al_sym("->"))) {
    return r;
  } else {
    return al_cons(al_sym("routine"), al_cons(al_head(al_tail(r)), al_cons(al_head(al_tail(al_tail(r))), al_cons(al_sym("->"), al_cons(al_list(al_head(r3)), al_cons(sexp(al_sym("attrs"), al_sym("noguard")), al_tail(r3)))))));
  }
}

/// Expand one compact routine entry (full, numeric-template, or compact noguard) into full AIR.
// local
[[nodiscard]] AlVal xa_air_rt_w1n_expand_one(auto it, auto nvec, auto smap) {
  const auto a2 = al_head(al_tail(al_tail(it)));
  const auto a3 = al_tail(al_tail(al_tail(it)));
  const auto r = [&]() -> AlVal {
    if (al_is_pair(a3) && al_eq(al_head(a3), al_sym("->"))) {
      return it;
    } else if (al_is_int(a2)) {
      const auto e = xa_air_rt_w1n_num_lookup(a2, nvec);
      return xa_air_rt_w1n_norm_hdr(
        xa_air_rt_pal_ffi_sub(
          al_head(al_tail(e)),
          xa_air_rt_w1n_zip(al_head(e), al_cons(al_head(al_tail(it)), a3), nullptr)
        )
      );
    } else {
      return xa_air_rt_w1n_norm_hdr(it);
    }
  }();
  return xa_air_rt_w1n_walk(r, nullptr, nullptr, nvec, smap);
}

/// Tail-recursive inner loop over compact routine entries using prebuilt O(1) nvec and smap.
// local
[[nodiscard]] AlVal xa_air_rt_w1n_expand_loop(auto rs, auto nvec, auto smap, auto acc) {
  if (al_is_null(rs)) {
    return al_reverse(acc);
  } else {
    return xa_air_rt_w1n_expand_loop(
      al_tail(rs),
      nvec,
      smap,
      al_cons(xa_air_rt_w1n_expand_one(al_head(rs), nvec, smap), acc)
    );
  }
}

/// Public helper expanding a list of compact routine entries onto acc (reversed) in tail position.
[[nodiscard]] AlVal xa_air_rt_w1n_expand_list(auto rs, auto ntbl, auto stbl, auto acc) {
  const auto nvec = xa_air_rt_w1n_fill_nmap(ntbl, AlMap{});
  const auto smap = xa_air_rt_w1n_make_smap(stbl);
  return xa_air_rt_w1n_expand_loop(rs, nvec, smap, acc);
}

/// Return t if any element of parameter list `ps` is a `($x7 ...)` shorthand (zero allocation).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_params_has_x7_p(auto ps) {
  if (al_is_null(ps)) {
    return nullptr;
  } else {
    const auto p = al_head(ps);
    if (al_is_pair(p) && al_eq(al_head(p), al_sym("$x7"))) {
      return true;
    } else {
      return xa_air_rt_w1n_params_has_x7_p(al_tail(ps));
    }
  }
}

/// Expand any ($x7 x...) shorthand inside a routine parameter list without walking the body.
// local
[[nodiscard]] AlVal xa_air_rt_w1n_exp_param_list(auto ps, auto acc) {
  if (al_is_null(ps)) {
    return al_reverse(acc);
  } else {
    const auto p = al_head(ps);
    if (al_is_pair(p) && al_eq(al_head(p), al_sym("$x7"))) {
      return xa_air_rt_w1n_exp_param_list(
        al_tail(ps),
        xa_air_rt_w1n_rev_prepend(xa_air_rt_w1n_exp_params(al_tail(p), nullptr, nullptr), acc)
      );
    } else {
      return xa_air_rt_w1n_exp_param_list(al_tail(ps), al_cons(p, acc));
    }
  }
}

/// Build a valid lazy AIR routine header form (routine name params -> rets [attrs] (xa-lazy-rt kind it)) with zero body walk.
// local
[[nodiscard]] AlVal xa_air_rt_w1n_lazy_one(auto it, auto kind, auto nvec) {
  const auto nm = al_head(al_tail(it));
  const auto a2 = al_head(al_tail(al_tail(it)));
  const auto a3 = al_tail(al_tail(al_tail(it)));
  if (al_is_pair(a3) && al_eq(al_head(a3), al_sym("->"))) {
    const auto rets = al_head(al_tail(a3));
    const auto r5 = al_tail(al_tail(a3));
    const auto at = al_if((al_is_pair(r5) && al_is_pair(al_head(r5)) && al_eq(al_head(al_head(r5)), al_sym("attrs"))), [&]() { return al_head(r5); }, [&]() { return nullptr; });
    const auto ps = al_if(al_truthy(xa_air_rt_w1n_params_has_x7_p(a2)), [&]() { return xa_air_rt_w1n_exp_param_list(a2, nullptr); }, [&]() { return a2; });
    const auto ltag = al_list(al_sym("xa-lazy-rt"), kind, it);
    if (al_is_null(at)) {
      return al_list(al_sym("routine"), nm, ps, al_sym("->"), rets, ltag);
    } else {
      return al_list(al_sym("routine"), nm, ps, al_sym("->"), rets, at, ltag);
    }
  } else {
    const auto hdr3 = [&]() -> AlVal {
      if (al_is_int(a2)) {
        const auto e = xa_air_rt_w1n_num_lookup(
          a2,
          al_if(al_is_null(nvec), [&]() { return AlMap{}; }, [&]() { return nvec; })
        );
        const auto b = al_head(al_tail(e));
        const auto b2 = al_head(al_tail(al_tail(b)));
        const auto b3 = al_tail(al_tail(al_tail(b)));
        const auto raw3 = [&]() -> AlVal {
          if (al_is_pair(b3) && al_eq(al_head(b3), al_sym("->"))) {
            const auto r5 = al_tail(al_tail(b3));
            const auto at = al_if((al_is_pair(r5) && al_is_pair(al_head(r5)) && al_eq(al_head(al_head(r5)), al_sym("attrs"))), [&]() { return al_head(r5); }, [&]() { return nullptr; });
            return al_list(b2, al_head(al_tail(b3)), at);
          } else {
            return al_list(b2, al_list(al_head(b3)), sexp(al_sym("attrs"), al_sym("noguard")));
          }
        }();
        return xa_air_rt_pal_ffi_sub(raw3, xa_air_rt_w1n_zip(al_head(e), al_cons(nm, a3), nullptr));
      } else {
        return al_list(a2, al_list(al_head(a3)), sexp(al_sym("attrs"), al_sym("noguard")));
      }
    }();
    const auto p0 = al_head(hdr3);
    const auto ps = al_if(al_truthy(xa_air_rt_w1n_params_has_x7_p(p0)), [&]() { return xa_air_rt_w1n_exp_param_list(p0, nullptr); }, [&]() { return p0; });
    const auto rets = al_head(al_tail(hdr3));
    const auto at = al_head(al_tail(al_tail(hdr3)));
    const auto ltag = al_list(al_sym("xa-lazy-rt"), kind, it);
    if (al_is_null(at)) {
      return al_list(al_sym("routine"), nm, ps, al_sym("->"), rets, ltag);
    } else {
      return al_list(al_sym("routine"), nm, ps, al_sym("->"), rets, at, ltag);
    }
  }
}

/// Wrap a list of compact routine entries as zero-body-walk lazy AIR routine forms (tail-recursive).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_lazy_loop(auto rs, auto kind, auto nvec, auto acc) {
  if (al_is_null(rs)) {
    return al_reverse(acc);
  } else {
    return xa_air_rt_w1n_lazy_loop(
      al_tail(rs),
      kind,
      nvec,
      al_cons(xa_air_rt_w1n_lazy_one(al_head(rs), kind, nvec), acc)
    );
  }
}

/// Public helper wrapping compact routine entries as lazy AIR forms using O(1) nmap header lookup.
[[nodiscard]] AlVal xa_air_rt_w1n_lazy_list(auto rs, auto kind, auto ntbl, auto acc) {
  const auto nvec = al_if(al_is_null(ntbl), [&]() { return nullptr; }, [&]() { return xa_air_rt_w1n_fill_nmap(ntbl, AlMap{}); });
  return xa_air_rt_w1n_lazy_loop(rs, kind, nvec, acc);
}

/// Index an alist of `(key ...)` template entries into an expected O(1) symbol-keyed map.
[[nodiscard]] AlVal xa_air_rt_w1n_index_tmpls(auto xs, auto m) {
  if (al_is_null(xs)) {
    return m;
  } else {
    return xa_air_rt_w1n_index_tmpls(al_tail(xs), al_put(m, al_head(al_head(xs)), al_head(xs)));
  }
}

/// Build a lazy routine shell preserving exact `params`, `rets`, and optional `(attrs ...)`.
// local
[[nodiscard]] AlVal xa_air_rt_w1n_make_shell(auto nm, auto params, auto rets, auto attrs, auto kind, auto it) {
  const auto tag = al_list(al_sym("xa-lazy-rt"), kind, it);
  if (al_is_null(attrs)) {
    return al_list(al_sym("routine"), nm, params, al_sym("->"), rets, tag);
  } else {
    return al_list(al_sym("routine"), nm, params, al_sym("->"), rets, attrs, tag);
  }
}

/// Public helper wrapping template-based routine parts (hamt-a, hamt-b, pvec) as lazy AIR shells
/// with exact `(params -> rets)` and `(attrs ...)` preserved from `hdr-m` (or from `it` when `hdr-m` is nil).
[[nodiscard]] AlVal xa_air_rt_w1n_lazy_tmpl_parts(auto parts, auto items, auto kind, auto hdr_m, auto acc) {
  if (!al_is_null(items)) {
    const auto it = al_head(items);
    const auto r = [&]() -> AlVal {
      if (al_eq(al_nth(int64_t{3}, it), al_sym("->"))) {
        if (al_is_null(hdr_m)) {
          const auto r5 = al_tail(al_tail(al_tail(al_tail(al_tail(it)))));
          const auto at = al_if((al_is_pair(r5) && al_is_pair(al_head(r5)) && al_eq(al_head(al_head(r5)), al_sym("attrs"))), [&]() { return al_head(r5); }, [&]() { return nullptr; });
          return xa_air_rt_w1n_make_shell(
            al_nth(int64_t{1}, it),
            al_nth(int64_t{2}, it),
            al_nth(int64_t{4}, it),
            at,
            kind,
            it
          );
        } else {
          return it;
        }
      } else {
        const auto h = al_get(hdr_m, al_nth(int64_t{2}, it));
        (void)([&]() -> AlVal {
          if (al_is_null(h)) {
            throw std::runtime_error(al_str("xa-air-rt-w1n-lazy-tmpl-parts: unknown template"));
          } else {
            return nullptr;
          }
        }());
        const auto p0 = al_nth(int64_t{1}, h);
        const auto ps = [&]() -> AlVal {
          if (al_eq(p0, al_sym("arg0"))) {
            return al_nth(int64_t{3}, it);
          } else if (al_is_pair(p0) && al_eq(al_head(p0), al_sym("app-p3"))) {
            return al_append(al_tail(p0), al_list(al_nth(int64_t{3}, it)));
          } else if (al_is_pair(p0) && al_eq(al_head(p0), al_sym("app-ev"))) {
            return al_append(al_tail(p0), al_list(al_list(al_nth(int64_t{3}, it), al_sym("val"))));
          } else {
            return p0;
          }
        }();
        return xa_air_rt_w1n_make_shell(
          al_nth(int64_t{1}, it),
          ps,
          al_nth(int64_t{2}, h),
          al_nth(int64_t{3}, h),
          kind,
          it
        );
      }
    }();
    return xa_air_rt_w1n_lazy_tmpl_parts(parts, al_tail(items), kind, hdr_m, al_cons(r, acc));
  } else if (al_is_null(parts)) {
    return al_reverse(acc);
  } else {
    return xa_air_rt_w1n_lazy_tmpl_parts(al_tail(parts), al_head(parts), kind, hdr_m, acc);
  }
}

/// Expand a single `(xa-lazy-rt kind it)` for `$x*` / `ffi` kinds with expected O(1) map cache (zero hit pair allocs).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_expand_x_cached(auto kind, auto it, auto cm) {
  const auto s0 = al_get(cm, "smap");
  const auto smap1 = al_if(al_is_null(s0), [&]() { return xa_air_rt_w1n_make_smap(xa_air_rt_w1n_stmpl()); }, [&]() { return s0; });
  const auto cm1 = al_if(al_is_null(s0), [&]() { return al_put(cm, "smap", smap1); }, [&]() { return cm; });
  const auto src = al_if(al_eq(kind, al_sym("ffi")), [&]() { return xa_air_rt_pal_ffi_expand(it); }, [&]() { return it; });
  if (al_eq(kind, al_sym("w1n"))) {
    const auto v0 = al_get(cm1, "w1n");
    if (al_is_null(v0)) {
      const auto v1 = xa_air_rt_w1n_fill_nmap(xa_air_rt_w1n_ntbl(), AlMap{});
      return al_cons(xa_air_rt_w1n_expand_one(src, v1, smap1), al_put(cm1, "w1n", v1));
    } else {
      return al_cons(xa_air_rt_w1n_expand_one(src, v0, smap1), cm1);
    }
  } else if (al_eq(kind, al_sym("w1d"))) {
    const auto v0 = al_get(cm1, "w1d");
    if (al_is_null(v0)) {
      const auto v1 = xa_air_rt_w1n_fill_nmap(xa_air_rt_w1d_bytes_ntbl(), AlMap{});
      return al_cons(xa_air_rt_w1n_expand_one(src, v1, smap1), al_put(cm1, "w1d", v1));
    } else {
      return al_cons(xa_air_rt_w1n_expand_one(src, v0, smap1), cm1);
    }
  } else if (al_eq(kind, al_sym("w2p")) || al_eq(kind, al_sym("ffi"))) {
    const auto v0 = al_get(cm1, "emp");
    if (al_is_null(v0)) {
      const auto v1 = AlMap{};
      return al_cons(xa_air_rt_w1n_expand_one(src, v1, smap1), al_put(cm1, "emp", v1));
    } else {
      return al_cons(xa_air_rt_w1n_expand_one(src, v0, smap1), cm1);
    }
  } else {
    throw std::runtime_error(al_str("xa-air-rt-w1n: unknown lazy routine kind"));
  }
}

/// Expand a single (xa-lazy-rt kind it) marker with an immutable map cache.
/// Returns `(expanded-form . updated-cache)`, indexing each lookup table at most once (zero throwaway pairs on hits).
[[nodiscard]] AlVal xa_air_rt_w1n_expand_lazy_tag_cached(auto ltag, auto cache) {
  const auto kind = al_head(al_tail(ltag));
  const auto it = al_head(al_tail(al_tail(ltag)));
  const auto cm = al_if(al_is_null(cache), [&]() { return AlMap{}; }, [&]() { return cache; });
  if (al_eq(kind, al_sym("w1f"))) {
    const auto v0 = al_get(cm, "w1f");
    if (al_is_null(v0)) {
      const auto v1 = xa_air_rt_w1f_tmpls();
      return al_cons(xa_air_rt_w1f_expand_one(it, v1), al_put(cm, "w1f", v1));
    } else {
      return al_cons(xa_air_rt_w1f_expand_one(it, v0), cm);
    }
  } else if (al_eq(kind, al_sym("hamt-a")) || al_eq(kind, al_sym("hamt-a3"))) {
    const auto v0 = al_get(cm, "hamt-a");
    const auto p3 = al_eq(kind, al_sym("hamt-a3"));
    if (al_is_null(v0)) {
      const auto v1 = xa_air_rt_w1d_hamt_a_tmpls_ctx();
      return al_cons(xa_air_rt_w1d_hamt_a_expand_one(it, v1, p3), al_put(cm, "hamt-a", v1));
    } else {
      return al_cons(xa_air_rt_w1d_hamt_a_expand_one(it, v0, p3), cm);
    }
  } else if (al_eq(kind, al_sym("hamt-b"))) {
    const auto v0 = al_get(cm, "hamt-b");
    if (al_is_null(v0)) {
      const auto v1 = xa_air_rt_w1d_hamt_b_tmpls();
      return al_cons(xa_air_rt_w1d_hamt_b_expand_one(it, v1), al_put(cm, "hamt-b", v1));
    } else {
      return al_cons(xa_air_rt_w1d_hamt_b_expand_one(it, v0), cm);
    }
  } else if (al_eq(kind, al_sym("pvec"))) {
    const auto v0 = al_get(cm, "pvec");
    if (al_is_null(v0)) {
      const auto v1 = xa_air_rt_w1d_pvec_tmpls();
      return al_cons(xa_air_rt_w1d_pvec_expand_one(it, v1), al_put(cm, "pvec", v1));
    } else {
      return al_cons(xa_air_rt_w1d_pvec_expand_one(it, v0), cm);
    }
  } else if (al_eq(kind, al_sym("parse-one"))) {
    return al_cons(al_head(xa_std_parse_lisp(it)), cm);
  } else if (al_eq(kind, al_sym("x64-ew"))) {
    return al_cons(xa_air_rt_w1d_x64_ew_expand_one(it), cm);
  } else {
    return xa_air_rt_w1n_expand_x_cached(kind, it, cm);
  }
}

/// Expand a single (xa-lazy-rt kind it) marker into its full AIR routine form.
[[nodiscard]] AlVal xa_air_rt_w1n_expand_lazy_tag(auto ltag) {
  return al_head(xa_air_rt_w1n_expand_lazy_tag_cached(ltag, nullptr));
}

/// Public helper extracting the lazy tag (xa-lazy-rt kind it) from a routine form, or nil if already expanded.
[[nodiscard]] AlVal xa_air_rt_w1n_form_lazy_tag(auto f) {
  if (al_is_pair(f) && al_eq(al_head(f), al_sym("routine"))) {
    const auto r5 = al_tail(al_tail(al_tail(al_tail(al_tail(f)))));
    if (al_is_null(r5)) {
      return nullptr;
    } else {
      const auto b0 = [&]() -> AlVal {
        if (al_is_pair(al_head(r5)) && al_eq(al_head(al_head(r5)), al_sym("attrs"))) {
          if (al_is_pair(al_tail(r5))) {
            return al_head(al_tail(r5));
          } else {
            return nullptr;
          }
        } else {
          return al_head(r5);
        }
      }();
      if (al_is_pair(b0) && al_eq(al_head(b0), al_sym("xa-lazy-rt"))) {
        return b0;
      } else {
        return nullptr;
      }
    }
  } else {
    return nullptr;
  }
}

/// Cached variant of `xa-air-rt-w1n-expand-if-lazy`: returns `(expanded-form . updated-cache)`.
[[nodiscard]] AlVal xa_air_rt_w1n_expand_if_lazy_cached(auto f, auto cache) {
  const auto lt = xa_air_rt_w1n_form_lazy_tag(f);
  if (al_is_null(lt)) {
    return al_cons(f, cache);
  } else {
    return xa_air_rt_w1n_expand_lazy_tag_cached(lt, cache);
  }
}

/// If `f` is a lazy compact routine form, expand it into full AIR; otherwise return `f` unchanged.
[[nodiscard]] AlVal xa_air_rt_w1n_expand_if_lazy(auto f) {
  return al_head(xa_air_rt_w1n_expand_if_lazy_cached(f, nullptr));
}

/// Cached variant of `xa-air-rt-w1n-expand-lazy-body`: returns `(expanded-body . updated-cache)`.
[[nodiscard]] AlVal xa_air_rt_w1n_expand_lazy_body_cached(auto b, auto cache) {
  if (al_is_pair(b) &&
    al_is_pair(al_head(b)) &&
    al_eq(al_head(al_head(b)), al_sym("xa-lazy-rt"))) {
    const auto res = xa_air_rt_w1n_expand_lazy_tag_cached(al_head(b), cache);
    const auto full = al_head(res);
    const auto r5 = al_tail(al_tail(al_tail(al_tail(al_tail(full)))));
    return al_cons(al_if((al_is_pair(r5) && al_is_pair(al_head(r5)) && al_eq(al_head(al_head(r5)), al_sym("attrs"))), [&]() { return al_tail(r5); }, [&]() { return r5; }), al_tail(res));
  } else {
    return al_cons(b, cache);
  }
}

/// If raw routine body `b` is a lazy marker `((xa-lazy-rt kind it))`, expand and return its full AIR body list.
[[nodiscard]] AlVal xa_air_rt_w1n_expand_lazy_body(auto b) {
  return al_head(xa_air_rt_w1n_expand_lazy_body_cached(b, nullptr));
}

/// Tail loop expanding lazy routine forms in `fs` while building smap and nvecs at most once on demand.
// local
[[nodiscard]] AlVal xa_air_rt_w1n_expand_lazy_forms_loop(auto fs, auto acc, auto cache) {
  if (al_is_null(fs)) {
    return al_reverse(acc);
  } else {
    const auto f = al_head(fs);
    const auto lt = xa_air_rt_w1n_form_lazy_tag(f);
    if (al_is_null(lt)) {
      return xa_air_rt_w1n_expand_lazy_forms_loop(al_tail(fs), al_cons(f, acc), cache);
    } else {
      const auto res = xa_air_rt_w1n_expand_lazy_tag_cached(lt, cache);
      return xa_air_rt_w1n_expand_lazy_forms_loop(
        al_tail(fs),
        al_cons(al_head(res), acc),
        al_tail(res)
      );
    }
  }
}

/// Expand any lazy routine forms in `fs` onto `acc` (reversed) in tail position.
[[nodiscard]] AlVal xa_air_rt_w1n_expand_lazy_forms(auto fs, auto acc) {
  return xa_air_rt_w1n_expand_lazy_forms_loop(fs, acc, nullptr);
}

/// Numeric AIR routine/sub-form templates (part 1).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_ntmpl_1() {
  return sexp(
    sexp(
      int64_t{0},
      sexp(al_sym("__name__"), al_sym("__slow__"), al_sym("__body__")),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("b"), al_sym("val"))),
        al_sym("val"),
        sexp(
          al_sym("$x9"),
          sexp(
            al_sym("wa"),
            sexp(al_sym("val->i64"), al_sym("a")),
            al_sym("wb"),
            sexp(al_sym("val->i64"), al_sym("b"))
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(al_sym("fa"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
              sexp(al_sym("fb"), al_sym("f64"), sexp(al_sym("f"), 0.0))
            ),
            sexp(
              al_sym("$x1"),
              int64_t{20},
              sexp(
                sexp(al_sym("wa"), al_sym("fa"), al_sym("__slow__")),
                sexp(al_sym("wb"), al_sym("fb"), al_sym("__slow__"))
              )
            ),
            al_sym("__body__")
          )
        )
      )
    ),
    sexp(
      int64_t{1},
      sexp(al_sym("__name__"), al_sym("__body__")),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("b"), al_sym("val"))),
        al_sym("val"),
        sexp(
          al_sym("let"),
          sexp(
            sexp(al_sym("fa"), al_sym("f64"), sexp(al_sym("call"), "rt_f64_unbox", al_sym("a"))),
            sexp(al_sym("fb"), al_sym("f64"), sexp(al_sym("call"), "rt_f64_unbox", al_sym("b")))
          ),
          al_sym("__body__")
        )
      )
    ),
    sexp(
      int64_t{2},
      sexp(al_sym("__name__"), al_sym("__op__")),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        sexp(sexp(al_sym("a"), al_sym("val"))),
        al_sym("val"),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("fa"), al_sym("f64"), sexp(al_sym("call"), "rt_f64_unbox", al_sym("a")))),
          sexp(al_sym("$x27"), sexp(al_sym("__op__"), al_sym("fa")))
        )
      )
    ),
    sexp(
      int64_t{3},
      sexp(al_sym("__name__"), al_sym("__mode__")),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        sexp(sexp(al_sym("x"), al_sym("f64"))),
        al_sym("f64"),
        sexp(al_sym("tailcall"), "rt_soft_f64_round", al_sym("x"), al_sym("__mode__"))
      )
    ),
    sexp(
      int64_t{4},
      sexp(al_sym("__name__"), al_sym("__ty__"), al_sym("__n__"), al_sym("__c0__")),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        sexp(
          sexp(al_sym("a"), al_sym("__ty__")),
          sexp(al_sym("b"), al_sym("__ty__")),
          sexp(al_sym("c"), al_sym("__ty__"))
        ),
        al_sym("__ty__"),
        sexp(
          al_sym("impl"),
          sexp(
            al_sym("$x1"),
            al_sym("__c0__"),
            sexp(
              sexp(al_sym("x86-64"), al_sym("__n__"), int64_t{0}),
              sexp(al_sym("wasm32"), al_sym("__n__"), int64_t{2}),
              sexp(al_sym("portable"), al_sym("__n__"), int64_t{1})
            )
          )
        )
      )
    ),
    sexp(
      int64_t{5},
      sexp(
        al_sym("__name__"),
        al_sym("__fn__"),
        al_sym("__ty__"),
        al_sym("__n__"),
        al_sym("__w__")
      ),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        sexp(sexp(al_sym("$x7"), al_sym("buf"))),
        al_sym("i64"),
        sexp(
          al_sym("$x9"),
          sexp(al_sym("i"), int64_t{0}),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("i"), al_sym("__n__")),
            sexp(
              al_sym("$x9"),
              sexp(al_sym("off"), sexp(al_sym("*"), al_sym("i"), al_sym("__w__"))),
              sexp(
                al_sym("store"),
                al_sym("__ty__"),
                sexp(al_sym("i64->ptr"), al_sym("buf")),
                al_sym("off"),
                sexp(
                  al_sym("call"),
                  al_sym("__fn__"),
                  sexp(
                    al_sym("load"),
                    al_sym("__ty__"),
                    sexp(al_sym("i64->ptr"), al_sym("buf")),
                    al_sym("off")
                  ),
                  sexp(
                    al_sym("load"),
                    al_sym("__ty__"),
                    sexp(al_sym("i64->ptr"), al_sym("buf")),
                    sexp(al_sym("+"), al_sym("off"), int64_t{16})
                  ),
                  sexp(
                    al_sym("load"),
                    al_sym("__ty__"),
                    sexp(al_sym("i64->ptr"), al_sym("buf")),
                    sexp(al_sym("+"), al_sym("off"), int64_t{32})
                  )
                )
              ),
              sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
            )
          )
        ),
        sexp(al_sym("ret"), al_sym("buf"))
      )
    ),
    sexp(
      int64_t{6},
      sexp(
        al_sym("__name__"),
        al_sym("__tg__"),
        al_sym("__v__"),
        al_sym("__ty__"),
        al_sym("__fn__")
      ),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        sexp(sexp(al_sym("s"), al_sym("val")), sexp(al_sym("idx"), al_sym("val"))),
        al_sym("val"),
        sexp(
          al_sym("$x9"),
          sexp(
            al_sym("ws"),
            sexp(al_sym("val->i64"), al_sym("s")),
            al_sym("wi"),
            sexp(al_sym("val->i64"), al_sym("idx"))
          ),
          sexp(
            al_sym("$x11"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wi"), int64_t{7}), int64_t{0}),
            sexp(al_sym("call-void"), "rt_err_not_num"),
            sexp(al_sym("ret"), sexp(nullptr))
          ),
          sexp(
            al_sym("$x11"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("ws"), int64_t{7}), int64_t{5}),
            sexp(al_sym("call-void"), "rt_err_type"),
            sexp(al_sym("ret"), sexp(nullptr))
          ),
          sexp(
            al_sym("$x9"),
            sexp(
              al_sym("hdr"),
              sexp(al_sym("$x6"), sexp(al_sym("-"), al_sym("ws"), int64_t{5}), int64_t{0})
            ),
            sexp(
              al_sym("$x11"),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("hdr"), int64_t{248}), al_sym("__tg__")),
              sexp(al_sym("call-void"), "rt_err_type"),
              sexp(al_sym("ret"), sexp(nullptr))
            ),
            sexp(
              al_sym("$x8"),
              sexp(
                al_sym("i"),
                sexp(al_sym("sar"), al_sym("wi"), int64_t{3}),
                al_sym("n"),
                sexp(
                  al_sym("shr"),
                  sexp(al_sym("-"), sexp(al_sym("shr"), al_sym("hdr"), int64_t{8}), int64_t{8}),
                  int64_t{3}
                )
              ),
              sexp(
                al_sym("$x15"),
                sexp(al_sym("<"), al_sym("i"), int64_t{0}),
                al_sym("i"),
                sexp(al_sym("+"), al_sym("i"), al_sym("n"))
              ),
              sexp(
                al_sym("$x11"),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("<"), al_sym("i"), int64_t{0}),
                  sexp(al_sym(">="), al_sym("i"), al_sym("n"))
                ),
                sexp(al_sym("call-void"), "rt_prim_oob"),
                sexp(al_sym("ret"), sexp(nullptr))
              ),
              sexp(
                al_sym("$x13"),
                al_sym("i"),
                sexp(
                  al_sym("ret"),
                  sexp(
                    al_sym("load"),
                    al_sym("val"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("ws"), int64_t{5})),
                    int64_t{8}
                  )
                )
              ),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("__v__"),
                    al_sym("__ty__"),
                    sexp(
                      al_sym("load"),
                      al_sym("__ty__"),
                      sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("ws"), int64_t{5})),
                      sexp(al_sym("+"), int64_t{8}, sexp(al_sym("*"), al_sym("i"), int64_t{8}))
                    )
                  )
                ),
                sexp(al_sym("tailcall"), al_sym("__fn__"), al_sym("__v__"))
              )
            )
          )
        )
      )
    ),
    sexp(
      int64_t{7},
      sexp(
        al_sym("__name__"),
        al_sym("__params__"),
        al_sym("__n__"),
        al_sym("__fn__"),
        al_sym("__a__")
      ),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        al_sym("__params__"),
        al_sym("->"),
        sexp(al_sym("f64")),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
          sexp(
            al_sym("call-void"),
            "rt_w1d_sb_charge",
            sexp(al_sym("+"), al_sym("__n__"), int64_t{1})
          )
        ),
        sexp(
          al_sym("$x9"),
          sexp(
            al_sym("has_avx"),
            sexp(al_sym("$x6"), sexp(al_sym("sym-addr"), "rt_has_avx2_fma"), int64_t{0})
          ),
          sexp(
            al_sym("$x16"),
            sexp(al_sym("<"), al_sym("__n__"), int64_t{16384}),
            al_sym("__fn__"),
            sexp(al_sym("$x1"), int64_t{25}, al_sym("__a__")),
            int64_t{0},
            al_sym("__n__"),
            al_sym("has_avx")
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("ch"),
                al_sym("i64"),
                sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("__n__"), int64_t{2}), int64_t{-8})
              ),
              sexp(
                al_sym("c0"),
                al_sym("f64"),
                sexp(
                  al_sym("call"),
                  al_sym("__fn__"),
                  sexp(al_sym("$x1"), int64_t{25}, al_sym("__a__")),
                  int64_t{0},
                  al_sym("ch"),
                  al_sym("has_avx")
                )
              ),
              sexp(
                al_sym("c1"),
                al_sym("f64"),
                sexp(
                  al_sym("call"),
                  al_sym("__fn__"),
                  sexp(al_sym("$x1"), int64_t{25}, al_sym("__a__")),
                  al_sym("ch"),
                  al_sym("ch"),
                  al_sym("has_avx")
                )
              ),
              sexp(
                al_sym("c2"),
                al_sym("f64"),
                sexp(
                  al_sym("call"),
                  al_sym("__fn__"),
                  sexp(al_sym("$x1"), int64_t{25}, al_sym("__a__")),
                  sexp(al_sym("*"), al_sym("ch"), int64_t{2}),
                  al_sym("ch"),
                  al_sym("has_avx")
                )
              ),
              sexp(al_sym("s3"), al_sym("i64"), sexp(al_sym("*"), al_sym("ch"), int64_t{3})),
              sexp(
                al_sym("c3"),
                al_sym("f64"),
                sexp(
                  al_sym("call"),
                  al_sym("__fn__"),
                  sexp(al_sym("$x1"), int64_t{25}, al_sym("__a__")),
                  al_sym("s3"),
                  sexp(al_sym("-"), al_sym("__n__"), al_sym("s3")),
                  al_sym("has_avx")
                )
              )
            ),
            sexp(
              al_sym("ret"),
              sexp(
                al_sym("fadd"),
                sexp(al_sym("fadd"), al_sym("c0"), al_sym("c1")),
                sexp(al_sym("fadd"), al_sym("c2"), al_sym("c3"))
              )
            )
          )
        )
      )
    ),
    sexp(
      int64_t{8},
      sexp(al_sym("__name__"), al_sym("__a__"), al_sym("__b__"), al_sym("__c0__")),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        sexp(sexp(al_sym("$x7"), al_sym("w0"), al_sym("q"))),
        al_sym("i64"),
        sexp(al_sym("$x1"), int64_t{25}, al_sym("__a__")),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("lz"),
            sexp(al_sym("clz"), al_sym("w0")),
            al_sym("w"),
            sexp(al_sym("shl"), al_sym("w0"), al_sym("lz")),
            al_sym("exp2_base"),
            int64_t{0},
            al_sym("elo"),
            int64_t{0},
            al_sym("ehi"),
            int64_t{0}
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym(">="), al_sym("q"), int64_t{0}),
            al_sym("__b__"),
            al_sym("__c0__")
          ),
          sexp(
            al_sym("$x8"),
            sexp(
              al_sym("hi_w"),
              sexp(
                al_sym("$x28"),
                al_sym("ehi"),
                int64_t{3},
                sexp(al_sym("shr"), al_sym("elo"), int64_t{61})
              ),
              al_sym("lo_w"),
              sexp(al_sym("shl"), al_sym("elo"), int64_t{3}),
              al_sym("p0_hi"),
              sexp(al_sym("umulh"), al_sym("w"), al_sym("lo_w")),
              al_sym("p1_lo"),
              sexp(al_sym("*"), al_sym("w"), al_sym("hi_w")),
              al_sym("p1_hi"),
              sexp(al_sym("umulh"), al_sym("w"), al_sym("hi_w")),
              al_sym("mid_sum"),
              sexp(al_sym("+"), al_sym("p1_lo"), al_sym("p0_hi")),
              al_sym("carry"),
              sexp(al_sym("$x25"), sexp(al_sym("u<"), al_sym("mid_sum"), al_sym("p1_lo"))),
              al_sym("upper"),
              sexp(al_sym("+"), al_sym("p1_hi"), al_sym("carry")),
              al_sym("u_low9"),
              sexp(al_sym("and"), al_sym("upper"), int64_t{511})
            ),
            sexp(
              al_sym("$x14"),
              sexp(
                al_sym("and"),
                sexp(al_sym("=="), al_sym("u_low9"), int64_t{511}),
                sexp(al_sym("u>="), al_sym("mid_sum"), int64_t{-16})
              ),
              int64_t{-1}
            ),
            sexp(
              al_sym("$x14"),
              sexp(
                al_sym("and"),
                sexp(al_sym("=="), al_sym("u_low9"), int64_t{0}),
                sexp(al_sym("u<"), al_sym("mid_sum"), int64_t{16})
              ),
              int64_t{-1}
            ),
            sexp(
              al_sym("$x8"),
              sexp(
                al_sym("msb"),
                sexp(al_sym("shr"), al_sym("upper"), int64_t{63}),
                al_sym("bexp"),
                sexp(al_sym("$x40"), al_sym("exp2_base"), al_sym("msb"), int64_t{1075})
              ),
              sexp(al_sym("$x14"), sexp(al_sym("<="), al_sym("bexp"), int64_t{0}), int64_t{-1}),
              sexp(
                al_sym("$x8"),
                sexp(
                  al_sym("mant"),
                  sexp(al_sym("shr"), al_sym("upper"), sexp(al_sym("+"), int64_t{9}, al_sym("msb"))),
                  al_sym("half_bit"),
                  sexp(al_sym("and"), al_sym("mant"), int64_t{1})
                ),
                sexp(
                  al_sym("set!"),
                  al_sym("mant"),
                  sexp(al_sym("shr"), sexp(al_sym("+"), al_sym("mant"), al_sym("half_bit")), int64_t{1})
                ),
                sexp(
                  al_sym("$x11"),
                  sexp(al_sym("!="), sexp(al_sym("shr"), al_sym("mant"), int64_t{53}), int64_t{0}),
                  sexp(al_sym("set!"), al_sym("mant"), sexp(al_sym("shr"), al_sym("mant"), int64_t{1})),
                  sexp(al_sym("$x23"), al_sym("bexp"), int64_t{1})
                ),
                sexp(
                  al_sym("$x14"),
                  sexp(al_sym(">="), al_sym("bexp"), int64_t{2047}),
                  int64_t{9218868437227405312LL}
                ),
                sexp(
                  al_sym("ret"),
                  sexp(
                    al_sym("$x28"),
                    al_sym("bexp"),
                    int64_t{52},
                    sexp(al_sym("and"), al_sym("mant"), int64_t{4503599627370495LL})
                  )
                )
              )
            )
          )
        )
      )
    ),
    sexp(
      int64_t{9},
      sexp(
        al_sym("__name__"),
        al_sym("__params__"),
        al_sym("__ty__"),
        al_sym("__a__"),
        al_sym("__ret__")
      ),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        al_sym("__params__"),
        al_sym("->"),
        sexp(al_sym("__ty__")),
        sexp(al_sym("attrs"), al_sym("noguard"), al_sym("noreturn")),
        al_sym("__a__"),
        sexp(al_sym("ret"), al_sym("__ret__"))
      )
    ),
    sexp(
      int64_t{10},
      sexp(
        al_sym("__name__"),
        al_sym("__params__"),
        al_sym("__n__"),
        al_sym("__a__"),
        al_sym("__body__")
      ),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        al_sym("__params__"),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
          sexp(
            al_sym("call-void"),
            "rt_w1d_sb_charge",
            sexp(al_sym("+"), al_sym("__n__"), int64_t{1})
          )
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("$x2"),
              al_sym("totb"),
              sexp(al_sym("+"), int64_t{16}, sexp(al_sym("*"), al_sym("__n__"), int64_t{8})),
              al_sym("p"),
              sexp(al_sym("call"), "rt_alloc", al_sym("totb"))
            ),
            sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p"))),
            sexp(al_sym("$x1"), int64_t{25}, al_sym("__a__"))
          ),
          sexp(
            al_sym("$x3"),
            al_sym("pp"),
            int64_t{0},
            sexp(al_sym("$x28"), al_sym("totb"), int64_t{8}, int64_t{56}),
            int64_t{8},
            al_sym("__n__")
          ),
          sexp(al_sym("$x1"), int64_t{25}, al_sym("__body__"))
        )
      )
    )
  );
}

/// Numeric AIR routine/sub-form templates (part 2).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_ntmpl_2() {
  return sexp(
    sexp(
      int64_t{20},
      sexp(al_sym("__w__"), al_sym("__f__"), al_sym("__slow__")),
      sexp(
        sexp(
          al_sym("$x13"),
          sexp(al_sym("and"), al_sym("__w__"), int64_t{7}),
          sexp(
            al_sym("set!"),
            al_sym("__f__"),
            sexp(al_sym("i64->f64"), sexp(al_sym("sar"), al_sym("__w__"), int64_t{3}))
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym("=="), sexp(al_sym("and"), al_sym("__w__"), int64_t{7}), int64_t{5}),
              sexp(al_sym("=="), sexp(al_sym("$x42"), al_sym("__w__")), int64_t{216})
            ),
            sexp(
              al_sym("set!"),
              al_sym("__f__"),
              sexp(
                al_sym("load"),
                al_sym("f64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("__w__"), int64_t{5})),
                int64_t{8}
              )
            ),
            sexp(al_sym("tailcall"), al_sym("__slow__"), al_sym("a"), al_sym("b"))
          )
        )
      )
    ),
    sexp(
      int64_t{21},
      sexp(al_sym("__op__")),
      sexp(al_sym("$x27"), sexp(al_sym("__op__"), al_sym("fa"), al_sym("fb")))
    ),
    sexp(
      int64_t{22},
      sexp(al_sym("__op__")),
      sexp(
        al_sym("ret"),
        sexp(
          al_sym("if"),
          sexp(al_sym("__op__"), al_sym("fa"), al_sym("fb")),
          sexp(al_sym("true")),
          sexp(nullptr)
        )
      )
    ),
    sexp(
      int64_t{23},
      sexp(al_sym("__a__"), al_sym("__n__"), al_sym("__mode__")),
      sexp(
        sexp(
          al_sym("__a__"),
          sexp(
            al_sym("ret"),
            sexp(
              al_sym("bits->f64"),
              sexp(
                al_sym("call"),
                "rt_fmx_soft_core",
                sexp(al_sym("f64->bits"), al_sym("a")),
                sexp(al_sym("f64->bits"), al_sym("b")),
                sexp(al_sym("f64->bits"), al_sym("c")),
                int64_t{52},
                al_sym("__n__"),
                al_sym("__mode__")
              )
            )
          )
        )
      )
    ),
    sexp(
      int64_t{24},
      sexp(al_sym("__a__"), al_sym("__n__"), al_sym("__mode__")),
      sexp(
        sexp(
          al_sym("__a__"),
          sexp(
            al_sym("ret"),
            sexp(
              al_sym("bits->f32"),
              sexp(
                al_sym("trunc"),
                al_sym("i32"),
                sexp(
                  al_sym("call"),
                  "rt_fmx_soft_core",
                  sexp(al_sym("zext"), al_sym("i64"), sexp(al_sym("f32->bits"), al_sym("a"))),
                  sexp(al_sym("zext"), al_sym("i64"), sexp(al_sym("f32->bits"), al_sym("b"))),
                  sexp(al_sym("zext"), al_sym("i64"), sexp(al_sym("f32->bits"), al_sym("c"))),
                  int64_t{23},
                  al_sym("__n__"),
                  al_sym("__mode__")
                )
              )
            )
          )
        )
      )
    ),
    sexp(int64_t{25}, sexp(al_sym("__v__")), sexp(al_sym("__v__"))),
    sexp(
      int64_t{26},
      sexp(
        al_sym("__a__"),
        al_sym("__r1__"),
        al_sym("__r2__"),
        al_sym("__r3__"),
        al_sym("__p1__"),
        al_sym("__p2__"),
        al_sym("__v__")
      ),
      sexp(
        sexp(
          al_sym("$x2"),
          al_sym("__r1__"),
          sexp(al_sym("$x19"), al_sym("__a__"), int64_t{109951163}, int64_t{40}),
          al_sym("__r2__"),
          sexp(
            al_sym("$x20"),
            al_sym("__r1__"),
            sexp(al_sym("$x18"), al_sym("__a__"), al_sym("__r1__"), int64_t{10000}),
            int64_t{32}
          ),
          al_sym("__r3__"),
          sexp(
            al_sym("and"),
            sexp(al_sym("$x19"), al_sym("__r2__"), int64_t{10486}, int64_t{20}),
            int64_t{545460846719LL}
          ),
          al_sym("__p1__"),
          sexp(
            al_sym("+"),
            sexp(al_sym("shl"), al_sym("__r2__"), int64_t{16}),
            sexp(al_sym("*"), al_sym("__r3__"), int64_t{-6553599})
          ),
          al_sym("__p2__"),
          sexp(
            al_sym("and"),
            sexp(al_sym("$x19"), al_sym("__p1__"), int64_t{103}, int64_t{10}),
            int64_t{4222189076152335LL}
          ),
          al_sym("__v__"),
          sexp(
            al_sym("$x40"),
            sexp(al_sym("shl"), al_sym("__p1__"), int64_t{8}),
            sexp(al_sym("*"), al_sym("__p2__"), int64_t{-2559}),
            int64_t{3472328296227680304LL}
          )
        )
      )
    ),
    sexp(
      int64_t{27},
      sexp(al_sym("__a__"), al_sym("__v__")),
      sexp(
        sexp(
          al_sym("$x1"),
          int64_t{26},
          sexp(
            sexp(
              al_sym("__a__"),
              al_sym("sw_h"),
              al_sym("sw_v"),
              al_sym("sw_t"),
              al_sym("sw_w"),
              al_sym("sw_d"),
              al_sym("__v__")
            )
          )
        )
      )
    ),
    sexp(
      int64_t{33},
      sexp(al_sym("__w__"), al_sym("__fn__")),
      sexp(
        sexp(
          al_sym("$x16"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("__w__"), int64_t{7}), int64_t{5}),
            sexp(al_sym("!="), sexp(al_sym("$x42"), al_sym("__w__")), int64_t{56})
          ),
          al_sym("__fn__"),
          al_sym("__w__")
        )
      )
    ),
    sexp(
      int64_t{36},
      sexp(al_sym("__a__"), al_sym("__r2__"), al_sym("__r1__"), al_sym("__r__")),
      sexp(
        sexp(
          al_sym("$x2"),
          al_sym("__r2__"),
          sexp(al_sym("*"), al_sym("__a__"), al_sym("ehi")),
          al_sym("__r1__"),
          sexp(al_sym("umulh"), al_sym("__a__"), al_sym("ehi")),
          al_sym("__r__"),
          sexp(
            al_sym("+"),
            al_sym("__r2__"),
            sexp(al_sym("umulh"), al_sym("__a__"), al_sym("elo"))
          )
        )
      )
    ),
    sexp(
      int64_t{52},
      sexp(al_sym("__a__"), al_sym("__b__"), al_sym("__n__")),
      sexp(
        sexp(
          al_sym("$x9"),
          sexp(al_sym("qvp"), al_sym("__a__"), al_sym("qvm"), al_sym("__b__")),
          sexp(
            al_sym("$x11"),
            sexp(al_sym("u>"), al_sym("qvp"), al_sym("qvm")),
            sexp(al_sym("$x10"), al_sym("vp"), al_sym("qvp"), al_sym("vm"), al_sym("qvm")),
            sexp(al_sym("$x23"), al_sym("jf"), al_sym("__n__"))
          )
        )
      )
    ),
    sexp(
      int64_t{55},
      sexp(al_sym("__fn__"), al_sym("__tg__"), al_sym("__len__"), al_sym("__body__")),
      sexp(
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("u<"), al_sym("end"), al_sym("hp")),
            sexp(al_sym("u>"), al_sym("end"), sexp(al_sym("hl-get")))
          ),
          al_sym("__fn__")
        ),
        sexp(al_sym("hp-set"), al_sym("end")),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("p"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("hp")))),
          sexp(
            al_sym("$x3"),
            al_sym("p"),
            int64_t{0},
            al_sym("__tg__"),
            int64_t{8},
            al_sym("__len__")
          ),
          sexp(al_sym("$x1"), int64_t{25}, al_sym("__body__")),
          sexp(
            al_sym("ret"),
            sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("hp"), int64_t{2}))
          )
        )
      )
    ),
    sexp(
      int64_t{63},
      sexp(al_sym("__a__")),
      sexp(
        sexp(al_sym("store"), al_sym("i8"), al_sym("buf"), al_sym("out"), al_sym("__a__")),
        sexp(al_sym("$x23"), al_sym("out"), int64_t{1})
      )
    ),
    sexp(
      int64_t{65},
      sexp(al_sym("__a__"), al_sym("__b__")),
      sexp(
        sexp(
          al_sym("$x14"),
          sexp(al_sym("u>"), al_sym("__a__"), al_sym("inf")),
          sexp(al_sym("or"), al_sym("__b__"), al_sym("quiet"))
        )
      )
    ),
    sexp(
      int64_t{66},
      sexp(al_sym("__a__"), al_sym("__b__")),
      sexp(
        sexp(
          al_sym("$x14"),
          sexp(
            al_sym("and"),
            sexp(al_sym("u>"), al_sym("__a__"), al_sym("inf")),
            sexp(al_sym("=="), sexp(al_sym("and"), al_sym("__b__"), al_sym("quiet")), int64_t{0})
          ),
          sexp(al_sym("or"), al_sym("__b__"), al_sym("quiet"))
        )
      )
    ),
    sexp(
      int64_t{67},
      sexp(al_sym("__a__"), al_sym("__b__")),
      sexp(
        sexp(
          al_sym("$x14"),
          sexp(al_sym("u>"), al_sym("__a__"), al_sym("inf")),
          al_sym("__b__")
        )
      )
    ),
    sexp(
      int64_t{80},
      sexp(
        al_sym("__a__"),
        al_sym("__b__"),
        al_sym("__c0__"),
        al_sym("__c1__"),
        al_sym("__op__")
      ),
      sexp(
        sexp(
          al_sym("while"),
          sexp(al_sym("__a__"), al_sym("k"), al_sym("__b__")),
          sexp(al_sym("set!"), al_sym("x"), sexp(al_sym("__c0__"), al_sym("x"), al_sym("__c1__"))),
          sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("__op__"), al_sym("k"), al_sym("__b__")))
        )
      )
    )
  );
}

/// Symbol shorthand AIR templates (part 1).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_stmpl_1() {
  return sexp(
    sexp(
      al_sym("$x4"),
      sexp(al_sym("__dp__"), al_sym("__n__"), al_sym("__v__")),
      sexp(
        al_sym("store"),
        al_sym("i8"),
        al_sym("__dp__"),
        al_sym("__n__"),
        sexp(al_sym("trunc"), al_sym("i8"), al_sym("__v__"))
      )
    ),
    sexp(
      al_sym("$x5"),
      sexp(al_sym("__p__"), al_sym("__a__")),
      sexp(
        al_sym("zext"),
        al_sym("i64"),
        sexp(al_sym("load"), al_sym("i8"), al_sym("__p__"), al_sym("__a__"))
      )
    ),
    sexp(
      al_sym("$x6"),
      sexp(al_sym("__p__"), al_sym("__a__")),
      sexp(
        al_sym("load"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("__p__")),
        al_sym("__a__")
      )
    ),
    sexp(
      al_sym("$x14"),
      sexp(al_sym("__a__"), al_sym("__b__")),
      sexp(al_sym("if"), al_sym("__a__"), sexp(al_sym("ret"), al_sym("__b__")))
    ),
    sexp(
      al_sym("$x15"),
      sexp(al_sym("__a__"), al_sym("__b__"), al_sym("__c0__")),
      sexp(
        al_sym("if"),
        al_sym("__a__"),
        sexp(al_sym("set!"), al_sym("__b__"), al_sym("__c0__"))
      )
    ),
    sexp(
      al_sym("$x17"),
      sexp(al_sym("__a__"), al_sym("__b__"), al_sym("__c0__")),
      sexp(
        al_sym("shr"),
        sexp(al_sym("umulh"), al_sym("__a__"), al_sym("__b__")),
        al_sym("__c0__")
      )
    ),
    sexp(
      al_sym("$x18"),
      sexp(al_sym("__a__"), al_sym("__b__"), al_sym("__c0__")),
      sexp(al_sym("-"), al_sym("__a__"), sexp(al_sym("*"), al_sym("__b__"), al_sym("__c0__")))
    ),
    sexp(
      al_sym("$x19"),
      sexp(al_sym("__a__"), al_sym("__b__"), al_sym("__c0__")),
      sexp(
        al_sym("shr"),
        sexp(al_sym("*"), al_sym("__a__"), al_sym("__b__")),
        al_sym("__c0__")
      )
    ),
    sexp(
      al_sym("$x20"),
      sexp(al_sym("__a__"), al_sym("__b__"), al_sym("__c0__")),
      sexp(
        al_sym("or"),
        al_sym("__a__"),
        sexp(al_sym("shl"), al_sym("__b__"), al_sym("__c0__"))
      )
    ),
    sexp(
      al_sym("$x21"),
      sexp(al_sym("__a__"), al_sym("__b__"), al_sym("__c0__")),
      sexp(
        al_sym("and"),
        sexp(al_sym("shr"), al_sym("__a__"), al_sym("__b__")),
        al_sym("__c0__")
      )
    ),
    sexp(
      al_sym("$x22"),
      sexp(al_sym("__a__"), al_sym("__b__"), al_sym("__c0__")),
      sexp(al_sym("+"), sexp(al_sym("*"), al_sym("__a__"), al_sym("__b__")), al_sym("__c0__"))
    ),
    sexp(
      al_sym("$x23"),
      sexp(al_sym("__v__"), al_sym("__a__")),
      sexp(
        al_sym("set!"),
        al_sym("__v__"),
        sexp(al_sym("+"), al_sym("__v__"), al_sym("__a__"))
      )
    ),
    sexp(
      al_sym("$x24"),
      sexp(al_sym("__v__"), al_sym("__a__")),
      sexp(
        al_sym("set!"),
        al_sym("__v__"),
        sexp(al_sym("-"), al_sym("__v__"), al_sym("__a__"))
      )
    ),
    sexp(
      al_sym("$x25"),
      sexp(al_sym("__a__")),
      sexp(al_sym("select"), al_sym("__a__"), int64_t{1}, int64_t{0})
    ),
    sexp(
      al_sym("$x27"),
      sexp(al_sym("__a__")),
      sexp(al_sym("tailcall"), "rt_f64_box", al_sym("__a__"))
    ),
    sexp(
      al_sym("$x28"),
      sexp(al_sym("__a__"), al_sym("__b__"), al_sym("__c0__")),
      sexp(
        al_sym("or"),
        sexp(al_sym("shl"), al_sym("__a__"), al_sym("__b__")),
        al_sym("__c0__")
      )
    ),
    sexp(
      al_sym("$x29"),
      sexp(al_sym("__p__"), al_sym("__a__")),
      sexp(
        al_sym("zext"),
        al_sym("i64"),
        sexp(al_sym("load"), al_sym("i32"), al_sym("__p__"), al_sym("__a__"))
      )
    ),
    sexp(
      al_sym("$x30"),
      sexp(al_sym("__a__")),
      sexp(
        al_sym("load"),
        al_sym("i16"),
        sexp(
          al_sym("i64->ptr"),
          sexp(al_sym("+"), al_sym("tbl_i"), sexp(al_sym("shl"), al_sym("__a__"), int64_t{1}))
        ),
        int64_t{0}
      )
    ),
    sexp(
      al_sym("$x31"),
      sexp(al_sym("__a__"), al_sym("__dp__"), al_sym("__n__")),
      sexp(
        al_sym("let*"),
        sexp(sexp(al_sym("$x1"), int64_t{27}, sexp(sexp(al_sym("__a__"), al_sym("d8_w"))))),
        sexp(al_sym("store"), al_sym("i64"), al_sym("__dp__"), al_sym("__n__"), al_sym("d8_w"))
      )
    ),
    sexp(
      al_sym("$x32"),
      sexp(al_sym("__a__"), al_sym("__dp__")),
      sexp(
        al_sym("if"),
        sexp(al_sym("u<"), al_sym("__a__"), int64_t{100}),
        sexp(
          al_sym("if"),
          sexp(al_sym("u<"), al_sym("__a__"), int64_t{10}),
          sexp(
            al_sym("$x4"),
            al_sym("__dp__"),
            int64_t{0},
            sexp(al_sym("+"), al_sym("__a__"), int64_t{48})
          ),
          sexp(
            al_sym("store"),
            al_sym("i16"),
            al_sym("__dp__"),
            int64_t{0},
            sexp(al_sym("$x30"), al_sym("__a__"))
          )
        ),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("d4_h"),
            sexp(al_sym("$x19"), al_sym("__a__"), int64_t{5243}, int64_t{19}),
            al_sym("d4_l"),
            sexp(al_sym("$x18"), al_sym("__a__"), al_sym("d4_h"), int64_t{100})
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("u<"), al_sym("d4_h"), int64_t{10}),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("$x4"),
                al_sym("__dp__"),
                int64_t{0},
                sexp(al_sym("+"), al_sym("d4_h"), int64_t{48})
              ),
              sexp(
                al_sym("store"),
                al_sym("i16"),
                al_sym("__dp__"),
                int64_t{1},
                sexp(al_sym("$x30"), al_sym("d4_l"))
              )
            ),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("store"),
                al_sym("i16"),
                al_sym("__dp__"),
                int64_t{0},
                sexp(al_sym("$x30"), al_sym("d4_h"))
              ),
              sexp(
                al_sym("store"),
                al_sym("i16"),
                al_sym("__dp__"),
                int64_t{2},
                sexp(al_sym("$x30"), al_sym("d4_l"))
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("$x33"),
      sexp(al_sym("__a__"), al_sym("__op__")),
      sexp(
        al_sym("if"),
        sexp(al_sym("u<"), al_sym("__a__"), int64_t{10000}),
        sexp(
          al_sym("if"),
          sexp(al_sym("u<"), al_sym("__a__"), int64_t{100}),
          sexp(
            al_sym("__op__"),
            sexp(al_sym("u<"), al_sym("__a__"), int64_t{10}),
            int64_t{1},
            int64_t{2}
          ),
          sexp(
            al_sym("__op__"),
            sexp(al_sym("u<"), al_sym("__a__"), int64_t{1000}),
            int64_t{3},
            int64_t{4}
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("u<"), al_sym("__a__"), int64_t{1000000}),
          sexp(
            al_sym("__op__"),
            sexp(al_sym("u<"), al_sym("__a__"), int64_t{100000}),
            int64_t{5},
            int64_t{6}
          ),
          sexp(
            al_sym("__op__"),
            sexp(al_sym("u<"), al_sym("__a__"), int64_t{10000000}),
            int64_t{7},
            int64_t{8}
          )
        )
      )
    ),
    sexp(
      al_sym("$x34"),
      sexp(al_sym("__a__")),
      sexp(
        al_sym("if"),
        sexp(al_sym("u<"), al_sym("__a__"), int64_t{100}),
        sexp(
          al_sym("select"),
          sexp(al_sym("u<"), al_sym("__a__"), int64_t{10}),
          int64_t{1},
          int64_t{2}
        ),
        sexp(
          al_sym("select"),
          sexp(al_sym("u<"), al_sym("__a__"), int64_t{1000}),
          int64_t{3},
          int64_t{4}
        )
      )
    ),
    sexp(
      al_sym("$x35"),
      sexp(al_sym("__r__"), al_sym("__r1__"), al_sym("__r2__")),
      sexp(
        al_sym("or"),
        sexp(al_sym("shr"), al_sym("__r__"), al_sym("jj")),
        sexp(
          al_sym("shl"),
          sexp(
            al_sym("+"),
            al_sym("__r1__"),
            sexp(al_sym("$x25"), sexp(al_sym("u<"), al_sym("__r__"), al_sym("__r2__")))
          ),
          al_sym("sh")
        )
      )
    ),
    sexp(
      al_sym("$x37"),
      sexp(al_sym("__v__"), al_sym("__w__")),
      sexp(
        al_sym("while"),
        sexp(
          al_sym("or"),
          sexp(al_sym(">"), al_sym("__v__"), int64_t{0}),
          sexp(al_sym("=="), al_sym("__w__"), int64_t{24})
        ),
        sexp(
          al_sym("$x9"),
          sexp(al_sym("q"), sexp(al_sym("$x17"), al_sym("__v__"), al_sym("m10"), int64_t{3})),
          sexp(al_sym("$x24"), al_sym("__w__"), int64_t{1}),
          sexp(
            al_sym("$x4"),
            al_sym("digs"),
            al_sym("__w__"),
            sexp(
              al_sym("+"),
              sexp(al_sym("$x18"), al_sym("__v__"), al_sym("q"), int64_t{10}),
              int64_t{48}
            )
          ),
          sexp(al_sym("set!"), al_sym("__v__"), al_sym("q"))
        )
      )
    ),
    sexp(
      al_sym("$x39"),
      sexp(al_sym("__fn__"), al_sym("__n__"), al_sym("__body__")),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("cur"),
          sexp(al_sym("hp-get")),
          al_sym("nxt"),
          sexp(al_sym("+"), al_sym("cur"), al_sym("totb"))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("u<"), al_sym("nxt"), al_sym("cur")),
            sexp(al_sym("u>"), al_sym("nxt"), sexp(al_sym("hl-get")))
          ),
          al_sym("__fn__")
        ),
        sexp(al_sym("hp-set"), al_sym("nxt")),
        sexp(
          al_sym("$x3"),
          sexp(al_sym("i64->ptr"), al_sym("cur")),
          int64_t{0},
          sexp(al_sym("$x28"), al_sym("totb"), int64_t{8}, int64_t{56}),
          int64_t{8},
          al_sym("__n__")
        ),
        sexp(al_sym("$x1"), int64_t{25}, al_sym("__body__"))
      )
    ),
    sexp(
      al_sym("$x40"),
      sexp(al_sym("__a__"), al_sym("__b__"), al_sym("__c0__")),
      sexp(al_sym("+"), sexp(al_sym("+"), al_sym("__a__"), al_sym("__b__")), al_sym("__c0__"))
    ),
    sexp(
      al_sym("$x42"),
      sexp(al_sym("__w__")),
      sexp(
        al_sym("and"),
        sexp(al_sym("$x6"), sexp(al_sym("-"), al_sym("__w__"), int64_t{5}), int64_t{0}),
        int64_t{248}
      )
    ),
    sexp(
      al_sym("$x45"),
      sexp(al_sym("__p__"), al_sym("__a__"), al_sym("__v__")),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("__p__")),
        al_sym("__a__"),
        al_sym("__v__")
      )
    ),
    sexp(
      al_sym("$x48"),
      sexp(al_sym("__p__"), al_sym("__a__"), al_sym("__v__")),
      sexp(
        al_sym("store-rel"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("__p__")),
        al_sym("__a__"),
        al_sym("__v__")
      )
    ),
    sexp(
      al_sym("$x50"),
      sexp(al_sym("__p__"), al_sym("__a__"), al_sym("__v__")),
      sexp(
        al_sym("store"),
        al_sym("val"),
        sexp(al_sym("i64->ptr"), al_sym("__p__")),
        al_sym("__a__"),
        al_sym("__v__")
      )
    ),
    sexp(
      al_sym("$x51"),
      sexp(al_sym("__p__"), al_sym("__a__"), al_sym("__v__")),
      sexp(
        al_sym("store"),
        al_sym("i32"),
        sexp(al_sym("i64->ptr"), al_sym("__p__")),
        al_sym("__a__"),
        al_sym("__v__")
      )
    )
  );
}

/// Compact f64 ops and u64 format routines (part 1).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_grpa_1() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_b_f64_add",
      int64_t{0},
      "rt_w1n_f64_add_slow",
      sexp(al_sym("$x0"), int64_t{21}, al_sym("fadd"))
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_f64_add_slow",
      int64_t{1},
      sexp(al_sym("$x0"), int64_t{21}, al_sym("fadd"))
    ),
    sexp(
      al_sym("routine"),
      "rt_b_f64_sub",
      int64_t{0},
      "rt_w1n_f64_sub_slow",
      sexp(al_sym("$x0"), int64_t{21}, al_sym("fsub"))
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_f64_sub_slow",
      int64_t{1},
      sexp(al_sym("$x0"), int64_t{21}, al_sym("fsub"))
    ),
    sexp(
      al_sym("routine"),
      "rt_b_f64_mul",
      int64_t{0},
      "rt_w1n_f64_mul_slow",
      sexp(al_sym("$x0"), int64_t{21}, al_sym("fmul"))
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_f64_mul_slow",
      int64_t{1},
      sexp(al_sym("$x0"), int64_t{21}, al_sym("fmul"))
    ),
    sexp(
      al_sym("routine"),
      "rt_b_f64_div",
      int64_t{0},
      "rt_w1n_f64_div_slow",
      sexp(al_sym("$x0"), int64_t{21}, al_sym("fdiv"))
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_f64_div_slow",
      int64_t{1},
      sexp(al_sym("$x0"), int64_t{21}, al_sym("fdiv"))
    ),
    sexp(
      al_sym("routine"),
      "rt_b_f64_lt",
      int64_t{0},
      "rt_w1n_f64_lt_slow",
      sexp(al_sym("$x0"), int64_t{22}, al_sym("f<"))
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_f64_lt_slow",
      int64_t{1},
      sexp(al_sym("$x0"), int64_t{22}, al_sym("f<"))
    ),
    sexp(
      al_sym("routine"),
      "rt_b_f64_gt",
      int64_t{0},
      "rt_w1n_f64_gt_slow",
      sexp(al_sym("$x0"), int64_t{22}, al_sym("f>"))
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_f64_gt_slow",
      int64_t{1},
      sexp(al_sym("$x0"), int64_t{22}, al_sym("f>"))
    ),
    sexp(
      al_sym("routine"),
      "rt_b_f64_eq",
      int64_t{0},
      "rt_w1n_f64_eq_slow",
      sexp(al_sym("$x0"), int64_t{22}, al_sym("f=="))
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_f64_eq_slow",
      int64_t{1},
      sexp(al_sym("$x0"), int64_t{22}, al_sym("f=="))
    ),
    sexp(
      al_sym("routine"),
      "rt_b_f64_vec_sum_u",
      sexp(sexp(al_sym("v"), al_sym("val"))),
      al_sym("f64"),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("w"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("v")))),
        sexp(al_sym("$x1"), int64_t{33}, sexp(sexp(al_sym("w"), "rt_w1n_err_not_f64v_f64"))),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("n"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("w"), int64_t{5})),
                int64_t{8}
              )
            )
          ),
          sexp(
            al_sym("$x16"),
            sexp(
              al_sym("or"),
              sexp(al_sym(">="), al_sym("n"), int64_t{16384}),
              sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2})
            ),
            "rt_w1n_f64_sum_u_big",
            al_sym("v"),
            al_sym("n")
          ),
          sexp(
            al_sym("tailcall"),
            "rt_w1d_f64_sum_chunk",
            al_sym("v"),
            int64_t{0},
            al_sym("n"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_has_avx2_fma")),
              int64_t{0}
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_f64_sum_u_big",
      int64_t{7},
      sexp(sexp(al_sym("v"), al_sym("val")), sexp(al_sym("n"), al_sym("i64"))),
      al_sym("n"),
      "rt_w1d_f64_sum_chunk",
      sexp(sexp(al_sym("v")))
    ),
    sexp(
      al_sym("routine"),
      "rt_b_f64_vec_dot_u",
      sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("b"), al_sym("val"))),
      al_sym("f64"),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("wa"),
          sexp(al_sym("val->i64"), al_sym("a")),
          al_sym("wb"),
          sexp(al_sym("val->i64"), al_sym("b"))
        ),
        sexp(
          al_sym("$x1"),
          int64_t{33},
          sexp(
            sexp(al_sym("wa"), "rt_w1n_err_not_f64v_f64"),
            sexp(al_sym("wb"), "rt_w1n_err_not_f64v_f64")
          )
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("na"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wa"), int64_t{5})),
                int64_t{8}
              )
            )
          ),
          sexp(
            al_sym("$x16"),
            sexp(
              al_sym("!="),
              al_sym("na"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wb"), int64_t{5})),
                int64_t{8}
              )
            ),
            "rt_w1n_prim_oob_f64"
          ),
          sexp(
            al_sym("$x16"),
            sexp(
              al_sym("or"),
              sexp(al_sym(">="), al_sym("na"), int64_t{16384}),
              sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2})
            ),
            "rt_w1n_f64_dot_u_big",
            al_sym("a"),
            al_sym("b"),
            al_sym("na")
          ),
          sexp(
            al_sym("tailcall"),
            "rt_w1d_f64_dot_chunk",
            al_sym("a"),
            al_sym("b"),
            int64_t{0},
            al_sym("na"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_has_avx2_fma")),
              int64_t{0}
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_f64_dot_u_big",
      int64_t{7},
      sexp(
        sexp(al_sym("a"), al_sym("val")),
        sexp(al_sym("b"), al_sym("val")),
        sexp(al_sym("na"), al_sym("i64"))
      ),
      al_sym("na"),
      "rt_w1d_f64_dot_chunk",
      sexp(sexp(al_sym("a")), sexp(al_sym("b")))
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_err_not_f64v_f64",
      int64_t{9},
      sexp(sexp(al_sym("w"), al_sym("i64"))),
      al_sym("f64"),
      sexp(al_sym("call-void"), "rt_err_not_f64v", al_sym("w")),
      sexp(al_sym("f"), 0.0)
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_prim_oob_f64",
      int64_t{9},
      nullptr,
      al_sym("f64"),
      sexp(al_sym("call-void"), "rt_prim_oob"),
      sexp(al_sym("f"), 0.0)
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_err_not_f64_val",
      int64_t{9},
      sexp(sexp(al_sym("w"), al_sym("i64"))),
      al_sym("val"),
      sexp(al_sym("call-void"), "rt_err_not_f64", al_sym("w")),
      sexp(nullptr)
    ),
    sexp(
      al_sym("routine"),
      "rt_b_f64_vec_axpy_u",
      sexp(
        sexp(al_sym("sc"), al_sym("f64")),
        sexp(al_sym("x"), al_sym("val")),
        sexp(al_sym("y"), al_sym("val"))
      ),
      al_sym("val"),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("wx"),
          sexp(al_sym("val->i64"), al_sym("x")),
          al_sym("wy"),
          sexp(al_sym("val->i64"), al_sym("y"))
        ),
        sexp(
          al_sym("$x1"),
          int64_t{33},
          sexp(
            sexp(al_sym("wx"), "rt_w1d_err_not_f64v_val"),
            sexp(al_sym("wy"), "rt_w1d_err_not_f64v_val")
          )
        ),
        sexp(
          al_sym("$x9"),
          sexp(
            al_sym("nx"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wx"), int64_t{5})),
              int64_t{8}
            )
          ),
          sexp(
            al_sym("$x16"),
            sexp(
              al_sym("!="),
              al_sym("nx"),
              sexp(al_sym("$x6"), sexp(al_sym("-"), al_sym("wy"), int64_t{5}), int64_t{8})
            ),
            "rt_prim_oob_val"
          ),
          sexp(
            al_sym("$x16"),
            sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
            "rt_w1n_f64_vec_axpy_u_slow",
            al_sym("sc"),
            al_sym("x"),
            al_sym("y"),
            al_sym("nx")
          ),
          sexp(
            al_sym("$x8"),
            sexp(
              al_sym("totb"),
              sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("nx"), int64_t{3})),
              al_sym("cur"),
              sexp(al_sym("hp-get")),
              al_sym("nxt"),
              sexp(al_sym("+"), al_sym("cur"), al_sym("totb"))
            ),
            sexp(
              al_sym("$x16"),
              sexp(
                al_sym("or"),
                sexp(al_sym("u<"), al_sym("nxt"), al_sym("cur")),
                sexp(al_sym("u>"), al_sym("nxt"), sexp(al_sym("hl-get")))
              ),
              "rt_w1n_f64_vec_axpy_u_slow",
              al_sym("sc"),
              al_sym("x"),
              al_sym("y"),
              al_sym("nx")
            ),
            sexp(al_sym("hp-set"), al_sym("nxt")),
            sexp(
              al_sym("$x3"),
              sexp(al_sym("i64->ptr"), al_sym("cur")),
              int64_t{0},
              sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), int64_t{56}),
              int64_t{8},
              al_sym("nx")
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("has_avx"),
                  al_sym("i64"),
                  sexp(
                    al_sym("load"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_has_avx2_fma")),
                    int64_t{0}
                  )
                )
              ),
              sexp(
                al_sym("tailcall"),
                "rt_w1d_f64_axpy_lanes",
                sexp(al_sym("+"), al_sym("cur"), int64_t{16}),
                sexp(al_sym("+"), al_sym("wx"), int64_t{11}),
                sexp(al_sym("+"), al_sym("wy"), int64_t{11}),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("!="), al_sym("has_avx"), int64_t{0}),
                  sexp(al_sym("shr"), al_sym("nx"), int64_t{2}),
                  int64_t{0}
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("!="), al_sym("has_avx"), int64_t{0}),
                  sexp(al_sym("and"), al_sym("nx"), int64_t{3}),
                  al_sym("nx")
                ),
                al_sym("sc"),
                sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("cur"), int64_t{5}))
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_f64_vec_axpy_u_slow",
      int64_t{10},
      sexp(
        sexp(al_sym("sc"), al_sym("f64")),
        sexp(al_sym("x"), al_sym("val")),
        sexp(al_sym("y"), al_sym("val")),
        sexp(al_sym("nx"), al_sym("i64"))
      ),
      al_sym("nx"),
      sexp(
        sexp(
          sexp(
            al_sym("has_avx"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_has_avx2_fma")),
              int64_t{0}
            )
          )
        )
      ),
      sexp(
        sexp(
          sexp(
            al_sym("tailcall"),
            "rt_w1d_f64_axpy_lanes",
            sexp(al_sym("+"), al_sym("p"), int64_t{16}),
            sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("x")), int64_t{11}),
            sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("y")), int64_t{11}),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("has_avx"), int64_t{0}),
              sexp(al_sym("shr"), al_sym("nx"), int64_t{2}),
              int64_t{0}
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("has_avx"), int64_t{0}),
              sexp(al_sym("and"), al_sym("nx"), int64_t{3}),
              al_sym("nx")
            ),
            al_sym("sc"),
            sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("p"), int64_t{5}))
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_fbip_f64_vec_axpy_u",
      sexp(
        sexp(al_sym("sc"), al_sym("f64")),
        sexp(al_sym("x"), al_sym("val")),
        sexp(al_sym("y"), al_sym("val"))
      ),
      al_sym("val"),
      sexp(
        al_sym("$x16"),
        sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
        "rt_b_f64_vec_axpy_u",
        al_sym("sc"),
        al_sym("x"),
        al_sym("y")
      ),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("wx"),
          sexp(al_sym("val->i64"), al_sym("x")),
          al_sym("wy"),
          sexp(al_sym("val->i64"), al_sym("y"))
        ),
        sexp(
          al_sym("$x1"),
          int64_t{33},
          sexp(
            sexp(al_sym("wx"), "rt_w1d_err_not_f64v_val"),
            sexp(al_sym("wy"), "rt_w1d_err_not_f64v_val")
          )
        ),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("oy"),
            sexp(al_sym("-"), al_sym("wy"), int64_t{5}),
            al_sym("ns"),
            sexp(al_sym("tc-load"), al_sym("nursery-start")),
            al_sym("ab"),
            sexp(al_sym("tc-load"), al_sym("arena-base")),
            al_sym("ne"),
            sexp(al_sym("tc-load"), al_sym("nursery-end")),
            al_sym("lo"),
            sexp(
              al_sym("select"),
              sexp(al_sym("u<"), al_sym("ns"), al_sym("ab")),
              al_sym("ab"),
              al_sym("ns")
            )
          ),
          sexp(
            al_sym("$x16"),
            sexp(
              al_sym("and"),
              sexp(
                al_sym("or"),
                sexp(al_sym("u<"), al_sym("oy"), al_sym("lo")),
                sexp(al_sym("u>="), al_sym("oy"), al_sym("ne"))
              ),
              sexp(
                al_sym("or"),
                sexp(al_sym("!="), al_sym("ab"), int64_t{0}),
                sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("arena-depth")), int64_t{0}),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{0}),
                  sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{3})
                ),
                sexp(al_sym("u<"), al_sym("oy"), sexp(al_sym("tc-load"), al_sym("old-start"))),
                sexp(al_sym("u>="), al_sym("oy"), sexp(al_sym("tc-load"), al_sym("old-bump")))
              )
            ),
            "rt_b_f64_vec_axpy_u",
            al_sym("sc"),
            al_sym("x"),
            al_sym("y")
          ),
          sexp(
            al_sym("$x9"),
            sexp(
              al_sym("nx"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wx"), int64_t{5})),
                int64_t{8}
              ),
              al_sym("has_avx"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_has_avx2_fma")),
                int64_t{0}
              )
            ),
            sexp(
              al_sym("$x16"),
              sexp(al_sym("!="), al_sym("nx"), sexp(al_sym("$x6"), al_sym("oy"), int64_t{8})),
              "rt_prim_oob_val"
            ),
            sexp(
              al_sym("tailcall"),
              "rt_w1d_f64_axpy_lanes",
              sexp(al_sym("+"), al_sym("wy"), int64_t{11}),
              sexp(al_sym("+"), al_sym("wx"), int64_t{11}),
              sexp(al_sym("+"), al_sym("wy"), int64_t{11}),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), al_sym("has_avx"), int64_t{0}),
                sexp(al_sym("shr"), al_sym("nx"), int64_t{2}),
                int64_t{0}
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), al_sym("has_avx"), int64_t{0}),
                sexp(al_sym("and"), al_sym("nx"), int64_t{3}),
                al_sym("nx")
              ),
              al_sym("sc"),
              al_sym("y")
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_f64_vec_scale_u",
      sexp(sexp(al_sym("v"), al_sym("val")), sexp(al_sym("sc"), al_sym("f64"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("wv"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("v")))),
        sexp(al_sym("$x1"), int64_t{33}, sexp(sexp(al_sym("wv"), "rt_w1d_err_not_f64v_val"))),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("n"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wv"), int64_t{5})),
              int64_t{8}
            ),
            al_sym("totb"),
            sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("n"), int64_t{3}))
          ),
          sexp(
            al_sym("$x16"),
            sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
            "rt_w1n_f64_vec_scale_u_slow",
            al_sym("v"),
            al_sym("sc"),
            al_sym("n")
          ),
          sexp(
            al_sym("$x39"),
            sexp(
              al_sym("tailcall"),
              "rt_w1n_f64_vec_scale_u_slow",
              al_sym("v"),
              al_sym("sc"),
              al_sym("n")
            ),
            al_sym("n"),
            sexp(
              sexp(
                sexp(
                  al_sym("call-void"),
                  "rt_w1d_f64_scale_lanes",
                  sexp(al_sym("+"), al_sym("cur"), int64_t{16}),
                  sexp(al_sym("+"), al_sym("wv"), int64_t{11}),
                  al_sym("n"),
                  al_sym("sc")
                )
              ),
              sexp(
                sexp(
                  al_sym("ret"),
                  sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("cur"), int64_t{5}))
                )
              )
            )
          )
        )
      )
    )
  );
}

/// Compact f64 ops and u64 format routines (part 2).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_grpa_2() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_w1n_f64_vec_scale_u_slow",
      int64_t{10},
      sexp(
        sexp(al_sym("v"), al_sym("val")),
        sexp(al_sym("sc"), al_sym("f64")),
        sexp(al_sym("n"), al_sym("i64"))
      ),
      al_sym("n"),
      nullptr,
      sexp(
        sexp(
          sexp(
            al_sym("call-void"),
            "rt_w1d_f64_scale_lanes",
            sexp(al_sym("+"), al_sym("p"), int64_t{16}),
            sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("v")), int64_t{11}),
            al_sym("n"),
            al_sym("sc")
          )
        ),
        sexp(
          sexp(
            al_sym("ret"),
            sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("p"), int64_t{5}))
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_fmt_u64_d8",
      sexp(sexp(al_sym("$x7"), al_sym("u"), al_sym("neg"))),
      al_sym("val"),
      sexp(
        al_sym("if"),
        sexp(al_sym("u<"), al_sym("u"), int64_t{1000000}),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("tbl_i"),
            sexp(
              al_sym("+"),
              sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_digits100")),
              int64_t{14}
            ),
            al_sym("q"),
            sexp(al_sym("$x19"), al_sym("u"), int64_t{109951163}, int64_t{40}),
            al_sym("r"),
            sexp(al_sym("$x18"), al_sym("u"), al_sym("q"), int64_t{10000}),
            al_sym("rhi"),
            sexp(al_sym("$x19"), al_sym("r"), int64_t{5243}, int64_t{19}),
            al_sym("rlo"),
            sexp(al_sym("$x18"), al_sym("r"), al_sym("rhi"), int64_t{100}),
            al_sym("lo4"),
            sexp(
              al_sym("$x20"),
              sexp(al_sym("zext"), al_sym("i64"), sexp(al_sym("$x30"), al_sym("rhi"))),
              sexp(al_sym("zext"), al_sym("i64"), sexp(al_sym("$x30"), al_sym("rlo"))),
              int64_t{16}
            ),
            al_sym("out_d"),
            int64_t{0},
            al_sym("slen"),
            int64_t{0}
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("u<"), al_sym("q"), int64_t{10}),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("$x10"),
                al_sym("out_d"),
                sexp(
                  al_sym("$x20"),
                  sexp(al_sym("+"), al_sym("q"), int64_t{48}),
                  al_sym("lo4"),
                  int64_t{8}
                ),
                al_sym("slen"),
                int64_t{5}
              )
            ),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("$x10"),
                al_sym("out_d"),
                sexp(
                  al_sym("$x20"),
                  sexp(
                    al_sym("zext"),
                    al_sym("i64"),
                    sexp(
                      al_sym("load"),
                      al_sym("i16"),
                      sexp(
                        al_sym("i64->ptr"),
                        sexp(al_sym("+"), al_sym("tbl_i"), sexp(al_sym("shl"), al_sym("q"), int64_t{1}))
                      ),
                      int64_t{0}
                    )
                  ),
                  al_sym("lo4"),
                  int64_t{16}
                ),
                al_sym("slen"),
                int64_t{6}
              )
            )
          ),
          sexp(
            al_sym("$x12"),
            al_sym("neg"),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("set!"),
                al_sym("out_d"),
                sexp(al_sym("$x28"), al_sym("out_d"), int64_t{8}, int64_t{45})
              ),
              sexp(al_sym("$x23"), al_sym("slen"), int64_t{1})
            )
          ),
          sexp(
            al_sym("$x8"),
            sexp(
              al_sym("hp"),
              sexp(al_sym("hp-get")),
              al_sym("end"),
              sexp(al_sym("+"), al_sym("hp"), int64_t{24})
            ),
            sexp(
              al_sym("$x1"),
              int64_t{55},
              sexp(
                sexp(
                  sexp(al_sym("tailcall"), "rt_w1n_fmt_short_slow", al_sym("out_d"), al_sym("slen")),
                  int64_t{6160},
                  al_sym("slen"),
                  sexp(sexp(sexp(al_sym("store"), al_sym("i64"), al_sym("p"), int64_t{16}, al_sym("out_d"))))
                )
              )
            )
          )
        ),
        sexp(
          al_sym("let*"),
          sexp(sexp(al_sym("$x1"), int64_t{27}, sexp(sexp(al_sym("u"), al_sym("sw_o"))))),
          sexp(
            al_sym("if"),
            sexp(al_sym("u<"), al_sym("u"), int64_t{10000000}),
            sexp(
              al_sym("$x9"),
              sexp(
                al_sym("digits"),
                sexp(al_sym("shr"), al_sym("sw_o"), int64_t{8}),
                al_sym("hp"),
                sexp(al_sym("hp-get"))
              ),
              sexp(
                al_sym("$x13"),
                al_sym("neg"),
                sexp(
                  al_sym("let"),
                  sexp(sexp(al_sym("end"), al_sym("i64"), sexp(al_sym("+"), al_sym("hp"), int64_t{24}))),
                  sexp(
                    al_sym("$x1"),
                    int64_t{55},
                    sexp(
                      sexp(
                        sexp(al_sym("tailcall"), "rt_w1n_fmt_short_slow", al_sym("digits"), int64_t{7}),
                        int64_t{6160},
                        int64_t{7},
                        sexp(sexp(sexp(al_sym("store"), al_sym("i64"), al_sym("p"), int64_t{16}, al_sym("digits"))))
                      )
                    )
                  )
                ),
                sexp(
                  al_sym("$x9"),
                  sexp(
                    al_sym("out_d"),
                    sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("digits"), int64_t{8}), int64_t{45}),
                    al_sym("end"),
                    sexp(al_sym("+"), al_sym("hp"), int64_t{32})
                  ),
                  sexp(
                    al_sym("$x1"),
                    int64_t{55},
                    sexp(
                      sexp(
                        sexp(al_sym("tailcall"), "rt_w1n_fmt_short_slow", al_sym("out_d"), int64_t{8}),
                        int64_t{8208},
                        int64_t{8},
                        sexp(
                          sexp(sexp(al_sym("store"), al_sym("i64"), al_sym("p"), int64_t{16}, al_sym("out_d"))),
                          sexp(sexp(al_sym("store"), al_sym("i64"), al_sym("p"), int64_t{24}, int64_t{0}))
                        )
                      )
                    )
                  )
                )
              )
            ),
            sexp(
              al_sym("$x8"),
              sexp(
                al_sym("hp"),
                sexp(al_sym("hp-get")),
                al_sym("end"),
                sexp(al_sym("+"), al_sym("hp"), int64_t{32})
              ),
              sexp(
                al_sym("$x13"),
                al_sym("neg"),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("$x1"),
                    int64_t{55},
                    sexp(
                      sexp(
                        sexp(al_sym("tailcall"), "rt_w1n_fmt_short_slow", al_sym("sw_o"), int64_t{8}),
                        int64_t{8208},
                        int64_t{8},
                        sexp(
                          sexp(sexp(al_sym("store"), al_sym("i64"), al_sym("p"), int64_t{16}, al_sym("sw_o"))),
                          sexp(sexp(al_sym("store"), al_sym("i64"), al_sym("p"), int64_t{24}, int64_t{0}))
                        )
                      )
                    )
                  )
                ),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("$x1"),
                    int64_t{55},
                    sexp(
                      sexp(
                        sexp(al_sym("tailcall"), "rt_w1n_fmt_neg8_slow", al_sym("sw_o")),
                        int64_t{8208},
                        int64_t{9},
                        sexp(
                          sexp(sexp(al_sym("store"), al_sym("i64"), al_sym("p"), int64_t{24}, int64_t{0})),
                          sexp(
                            sexp(
                              al_sym("store"),
                              al_sym("i8"),
                              al_sym("p"),
                              int64_t{16},
                              sexp(al_sym("trunc"), al_sym("i8"), int64_t{45})
                            )
                          ),
                          sexp(sexp(al_sym("store"), al_sym("i64"), al_sym("p"), int64_t{17}, al_sym("sw_o")))
                        )
                      )
                    )
                  )
                )
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_fmt_u64_long",
      sexp(sexp(al_sym("$x7"), al_sym("u"), al_sym("neg"))),
      al_sym("val"),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("q1"),
          sexp(al_sym("$x17"), al_sym("u"), int64_t{-6067343680855748867LL}, int64_t{26}),
          al_sym("r0"),
          sexp(al_sym("-"), al_sym("u"), sexp(al_sym("*"), al_sym("q1"), int64_t{100000000}))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("u>="), al_sym("q1"), int64_t{10000}),
          sexp(
            al_sym("if"),
            sexp(al_sym("u<"), al_sym("q1"), int64_t{100000000}),
            sexp(
              al_sym("tailcall"),
              "rt_w1n_fmt_u64_d16",
              al_sym("q1"),
              al_sym("r0"),
              al_sym("neg")
            ),
            sexp(
              al_sym("tailcall"),
              "rt_w1n_fmt_u64_d20",
              al_sym("q1"),
              al_sym("r0"),
              al_sym("neg")
            )
          )
        ),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("hi_len"),
            sexp(al_sym("$x34"), al_sym("q1")),
            al_sym("tot_len"),
            sexp(al_sym("$x40"), al_sym("hi_len"), int64_t{8}, al_sym("neg")),
            al_sym("hp"),
            sexp(al_sym("hp-get")),
            al_sym("end"),
            sexp(al_sym("+"), al_sym("hp"), int64_t{32})
          ),
          sexp(
            al_sym("$x16"),
            sexp(
              al_sym("or"),
              sexp(al_sym("u<"), al_sym("end"), al_sym("hp")),
              sexp(al_sym("u>"), al_sym("end"), sexp(al_sym("hl-get")))
            ),
            "rt_w1n_fmt_d16_slow",
            al_sym("q1"),
            al_sym("r0"),
            al_sym("hi_len"),
            al_sym("neg")
          ),
          sexp(al_sym("hp-set"), al_sym("end")),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(al_sym("p"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("hp"))),
              sexp(
                al_sym("p0"),
                al_sym("ptr"),
                sexp(al_sym("ptr+"), al_sym("p"), sexp(al_sym("+"), int64_t{16}, al_sym("neg")))
              ),
              sexp(al_sym("dst"), al_sym("ptr"), sexp(al_sym("ptr+"), al_sym("p0"), al_sym("hi_len"))),
              sexp(
                al_sym("tbl_i"),
                al_sym("i64"),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_digits100")),
                  int64_t{14}
                )
              )
            ),
            sexp(
              al_sym("$x3"),
              al_sym("p"),
              int64_t{0},
              int64_t{8208},
              int64_t{8},
              al_sym("tot_len"),
              int64_t{24},
              int64_t{0}
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("neg"), int64_t{0}),
              sexp(
                al_sym("store"),
                al_sym("i8"),
                al_sym("p"),
                int64_t{16},
                sexp(al_sym("trunc"), al_sym("i8"), int64_t{45})
              )
            ),
            sexp(al_sym("$x32"), al_sym("q1"), al_sym("p0")),
            sexp(al_sym("$x31"), al_sym("r0"), al_sym("dst"), int64_t{0}),
            sexp(
              al_sym("ret"),
              sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("hp"), int64_t{2}))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_fmt_u64_d16",
      sexp(sexp(al_sym("$x7"), al_sym("q1"), al_sym("r0"), al_sym("neg"))),
      al_sym("val"),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("qa"),
          sexp(al_sym("$x19"), al_sym("q1"), int64_t{109951163}, int64_t{40}),
          al_sym("qb"),
          sexp(al_sym("$x18"), al_sym("q1"), al_sym("qa"), int64_t{10000}),
          al_sym("qal"),
          sexp(al_sym("$x34"), al_sym("qa")),
          al_sym("tot_len"),
          sexp(al_sym("$x40"), al_sym("qal"), int64_t{12}, al_sym("neg")),
          al_sym("totb"),
          sexp(
            al_sym("select"),
            sexp(al_sym("u<="), al_sym("tot_len"), int64_t{15}),
            int64_t{32},
            int64_t{40}
          ),
          al_sym("hp"),
          sexp(al_sym("hp-get")),
          al_sym("end"),
          sexp(al_sym("+"), al_sym("hp"), al_sym("totb"))
        ),
        sexp(
          al_sym("$x16"),
          sexp(
            al_sym("or"),
            sexp(al_sym("u<"), al_sym("end"), al_sym("hp")),
            sexp(al_sym("u>"), al_sym("end"), sexp(al_sym("hl-get")))
          ),
          "rt_w1n_fmt_d16_slow",
          al_sym("q1"),
          al_sym("r0"),
          sexp(al_sym("+"), al_sym("qal"), int64_t{4}),
          al_sym("neg")
        ),
        sexp(al_sym("hp-set"), al_sym("end")),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("p"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("hp"))),
            sexp(
              al_sym("p0"),
              al_sym("ptr"),
              sexp(al_sym("ptr+"), al_sym("p"), sexp(al_sym("+"), int64_t{16}, al_sym("neg")))
            ),
            sexp(al_sym("pb"), al_sym("ptr"), sexp(al_sym("ptr+"), al_sym("p0"), al_sym("qal"))),
            sexp(
              al_sym("tbl_i"),
              al_sym("i64"),
              sexp(
                al_sym("+"),
                sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_digits100")),
                int64_t{14}
              )
            )
          ),
          sexp(
            al_sym("$x3"),
            al_sym("p"),
            int64_t{0},
            sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), int64_t{16}),
            int64_t{8},
            al_sym("tot_len"),
            sexp(al_sym("-"), al_sym("totb"), int64_t{8}),
            int64_t{0}
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), al_sym("neg"), int64_t{0}),
            sexp(
              al_sym("store"),
              al_sym("i8"),
              al_sym("p"),
              int64_t{16},
              sexp(al_sym("trunc"), al_sym("i8"), int64_t{45})
            )
          ),
          sexp(al_sym("$x32"), al_sym("qa"), al_sym("p0")),
          sexp(
            al_sym("$x8"),
            sexp(
              al_sym("qbh"),
              sexp(al_sym("$x19"), al_sym("qb"), int64_t{5243}, int64_t{19}),
              al_sym("qbl"),
              sexp(al_sym("$x18"), al_sym("qb"), al_sym("qbh"), int64_t{100})
            ),
            sexp(
              al_sym("store"),
              al_sym("i16"),
              al_sym("pb"),
              int64_t{0},
              sexp(al_sym("$x30"), al_sym("qbh"))
            ),
            sexp(
              al_sym("store"),
              al_sym("i16"),
              al_sym("pb"),
              int64_t{2},
              sexp(al_sym("$x30"), al_sym("qbl"))
            )
          ),
          sexp(al_sym("$x31"), al_sym("r0"), al_sym("pb"), int64_t{4}),
          sexp(
            al_sym("ret"),
            sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("hp"), int64_t{2}))
          )
        )
      )
    )
  );
}

/// Compact f64 ops and u64 format routines (part 3).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_grpa_3() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_w1n_fmt_u64_d20",
      sexp(sexp(al_sym("$x7"), al_sym("q1"), al_sym("r0"), al_sym("neg"))),
      al_sym("val"),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("q2"),
          sexp(
            al_sym("shr"),
            sexp(al_sym("umulh"), al_sym("q1"), int64_t{-6067343680855748867LL}),
            int64_t{26}
          ),
          al_sym("r1"),
          sexp(al_sym("$x18"), al_sym("q1"), al_sym("q2"), int64_t{100000000}),
          al_sym("tlen"),
          sexp(al_sym("$x34"), al_sym("q2")),
          al_sym("tot_len"),
          sexp(al_sym("$x40"), al_sym("tlen"), int64_t{16}, al_sym("neg")),
          al_sym("hp"),
          sexp(al_sym("hp-get")),
          al_sym("end"),
          sexp(al_sym("+"), al_sym("hp"), int64_t{40})
        ),
        sexp(
          al_sym("$x16"),
          sexp(
            al_sym("or"),
            sexp(al_sym("u<"), al_sym("end"), al_sym("hp")),
            sexp(al_sym("u>"), al_sym("end"), sexp(al_sym("hl-get")))
          ),
          "rt_w1n_fmt_d20_slow",
          al_sym("q2"),
          al_sym("r1"),
          al_sym("r0"),
          al_sym("tlen"),
          al_sym("neg")
        ),
        sexp(al_sym("hp-set"), al_sym("end")),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("p"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("hp"))),
            sexp(
              al_sym("p0"),
              al_sym("ptr"),
              sexp(al_sym("ptr+"), al_sym("p"), sexp(al_sym("+"), int64_t{16}, al_sym("neg")))
            ),
            sexp(al_sym("dst"), al_sym("ptr"), sexp(al_sym("ptr+"), al_sym("p0"), al_sym("tlen")))
          ),
          sexp(
            al_sym("$x3"),
            al_sym("p"),
            int64_t{0},
            int64_t{10256},
            int64_t{8},
            al_sym("tot_len"),
            int64_t{32},
            int64_t{0}
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), al_sym("neg"), int64_t{0}),
            sexp(
              al_sym("store"),
              al_sym("i8"),
              al_sym("p"),
              int64_t{16},
              sexp(al_sym("trunc"), al_sym("i8"), int64_t{45})
            )
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("tbl_i"),
                al_sym("i64"),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_digits100")),
                  int64_t{14}
                )
              )
            ),
            sexp(al_sym("$x32"), al_sym("q2"), al_sym("p0")),
            sexp(al_sym("$x31"), al_sym("r1"), al_sym("dst"), int64_t{0}),
            sexp(al_sym("$x31"), al_sym("r0"), al_sym("dst"), int64_t{8})
          ),
          sexp(
            al_sym("ret"),
            sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("hp"), int64_t{2}))
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_fmt_d16_slow",
      sexp(sexp(al_sym("$x7"), al_sym("q1"), al_sym("r0"), al_sym("hi_len"), al_sym("neg"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("tot_len"),
            al_sym("i64"),
            sexp(al_sym("$x40"), al_sym("hi_len"), int64_t{8}, al_sym("neg"))
          ),
          sexp(
            al_sym("s"),
            al_sym("val"),
            sexp(al_sym("call"), "rt_str_alloc", al_sym("tot_len"))
          ),
          sexp(
            al_sym("p"),
            al_sym("ptr"),
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("s")), int64_t{2})
            )
          ),
          sexp(
            al_sym("p0"),
            al_sym("ptr"),
            sexp(al_sym("ptr+"), al_sym("p"), sexp(al_sym("+"), int64_t{16}, al_sym("neg")))
          ),
          sexp(
            al_sym("tbl_i"),
            al_sym("i64"),
            sexp(
              al_sym("+"),
              sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_digits100")),
              int64_t{14}
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), al_sym("neg"), int64_t{0}),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("p"),
            int64_t{16},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{45})
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("u<"), al_sym("q1"), int64_t{10000}),
          sexp(al_sym("$x32"), al_sym("q1"), al_sym("p0")),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("$x2"),
                al_sym("qa"),
                sexp(al_sym("$x19"), al_sym("q1"), int64_t{109951163}, int64_t{40}),
                al_sym("qb"),
                sexp(al_sym("$x18"), al_sym("q1"), al_sym("qa"), int64_t{10000}),
                al_sym("qbh"),
                sexp(al_sym("$x19"), al_sym("qb"), int64_t{5243}, int64_t{19}),
                al_sym("qbl"),
                sexp(al_sym("$x18"), al_sym("qb"), al_sym("qbh"), int64_t{100})
              ),
              sexp(
                al_sym("pb"),
                al_sym("ptr"),
                sexp(al_sym("ptr+"), al_sym("p0"), sexp(al_sym("-"), al_sym("hi_len"), int64_t{4}))
              )
            ),
            sexp(al_sym("$x32"), al_sym("qa"), al_sym("p0")),
            sexp(
              al_sym("store"),
              al_sym("i16"),
              al_sym("pb"),
              int64_t{0},
              sexp(al_sym("$x30"), al_sym("qbh"))
            ),
            sexp(
              al_sym("store"),
              al_sym("i16"),
              al_sym("pb"),
              int64_t{2},
              sexp(al_sym("$x30"), al_sym("qbl"))
            )
          )
        ),
        sexp(
          al_sym("$x31"),
          al_sym("r0"),
          sexp(al_sym("ptr+"), al_sym("p0"), al_sym("hi_len")),
          int64_t{0}
        ),
        sexp(al_sym("ret"), al_sym("s"))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_fmt_d20_slow",
      sexp(
        sexp(
          al_sym("$x7"),
          al_sym("q2"),
          al_sym("r1"),
          al_sym("r0"),
          al_sym("tlen"),
          al_sym("neg")
        )
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("tot_len"),
            al_sym("i64"),
            sexp(al_sym("$x40"), al_sym("tlen"), int64_t{16}, al_sym("neg"))
          ),
          sexp(
            al_sym("s"),
            al_sym("val"),
            sexp(al_sym("call"), "rt_str_alloc", al_sym("tot_len"))
          ),
          sexp(
            al_sym("p"),
            al_sym("ptr"),
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("s")), int64_t{2})
            )
          ),
          sexp(
            al_sym("p0"),
            al_sym("ptr"),
            sexp(al_sym("ptr+"), al_sym("p"), sexp(al_sym("+"), int64_t{16}, al_sym("neg")))
          ),
          sexp(al_sym("dst"), al_sym("ptr"), sexp(al_sym("ptr+"), al_sym("p0"), al_sym("tlen"))),
          sexp(
            al_sym("tbl_i"),
            al_sym("i64"),
            sexp(
              al_sym("+"),
              sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_digits100")),
              int64_t{14}
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), al_sym("neg"), int64_t{0}),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("p"),
            int64_t{16},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{45})
          )
        ),
        sexp(al_sym("$x32"), al_sym("q2"), al_sym("p0")),
        sexp(al_sym("$x31"), al_sym("r1"), al_sym("dst"), int64_t{0}),
        sexp(al_sym("$x31"), al_sym("r0"), al_sym("dst"), int64_t{8}),
        sexp(al_sym("ret"), al_sym("s"))
      )
    )
  );
}

/// Compact Ryu formatting routines (part 1).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_grpb_1() {
  return sexp(sexp(al_sym("routine"), "rt_ryu_format", sexp(
    sexp(al_sym("$x7"), al_sym("abs_bits"), al_sym("sign")),
    sexp(al_sym("buf"), al_sym("ptr"))
  ), al_sym("i64"), sexp(al_sym("$x9"), sexp(al_sym("ieee_exp"), sexp(al_sym("shr"), al_sym("abs_bits"), int64_t{52})), sexp(
    al_sym("$x16"),
    sexp(al_sym("u>="), sexp(al_sym("-"), al_sym("ieee_exp"), int64_t{872}), int64_t{421}),
    "rt_ryu",
    al_sym("abs_bits"),
    al_sym("sign"),
    al_sym("buf")
  ), sexp(
    al_sym("$x8"),
    sexp(
      al_sym("ieee_mant"),
      sexp(al_sym("and"), al_sym("abs_bits"), int64_t{4503599627370495LL}),
      al_sym("m2"),
      sexp(al_sym("or"), al_sym("ieee_mant"), int64_t{4503599627370496LL}),
      al_sym("e2"),
      sexp(al_sym("-"), al_sym("ieee_exp"), int64_t{1077}),
      al_sym("mm_shift"),
      sexp(
        al_sym("select"),
        sexp(al_sym("!="), al_sym("ieee_mant"), int64_t{0}),
        int64_t{1},
        int64_t{0}
      ),
      al_sym("even"),
      sexp(al_sym("xor"), sexp(al_sym("and"), al_sym("ieee_mant"), int64_t{1}), int64_t{1}),
      al_sym("mv"),
      sexp(al_sym("shl"), al_sym("m2"), int64_t{2}),
      al_sym("ix"),
      int64_t{0},
      al_sym("tbl"),
      int64_t{0},
      al_sym("jf"),
      sexp(
        al_sym("$x28"),
        al_sym("sign"),
        int64_t{8},
        sexp(
          al_sym("$x20"),
          sexp(al_sym("shl"), al_sym("even"), int64_t{9}),
          al_sym("mm_shift"),
          int64_t{13}
        )
      )
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym(">="), al_sym("e2"), int64_t{0}),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("q"),
          sexp(
            al_sym("-"),
            sexp(al_sym("$x19"), al_sym("e2"), int64_t{78913}, int64_t{18}),
            sexp(
              al_sym("select"),
              sexp(al_sym(">"), al_sym("e2"), int64_t{3}),
              int64_t{1},
              int64_t{0}
            )
          )
        ),
        sexp(
          al_sym("$x10"),
          al_sym("ix"),
          al_sym("q"),
          al_sym("tbl"),
          sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_w1n_ryu_hot_inv")),
          al_sym("jf"),
          sexp(
            al_sym("or"),
            al_sym("jf"),
            sexp(
              al_sym("$x20"),
              sexp(
                al_sym("+"),
                sexp(
                  al_sym("-"),
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("$x19"), al_sym("q"), int64_t{1217359}, int64_t{19}),
                    al_sym("q")
                  ),
                  al_sym("e2")
                ),
                int64_t{61}
              ),
              al_sym("q"),
              int64_t{16}
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("<="), al_sym("q"), int64_t{21}),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("dp"),
                al_sym("ptr"),
                sexp(
                  al_sym("ptr+"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_w1n_p5div"))
                  ),
                  sexp(al_sym("shl"), al_sym("q"), int64_t{4})
                )
              ),
              sexp(
                al_sym("$x2"),
                al_sym("inv"),
                sexp(al_sym("load"), al_sym("i64"), al_sym("dp"), int64_t{0}),
                al_sym("lim"),
                sexp(al_sym("load"), al_sym("i64"), al_sym("dp"), int64_t{8})
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("u<="),
                sexp(al_sym("*"), al_sym("mv"), int64_t{-3689348814741910323LL}),
                int64_t{3689348814741910323LL}
              ),
              sexp(
                al_sym("$x15"),
                sexp(al_sym("u<="), sexp(al_sym("*"), al_sym("mv"), al_sym("inv")), al_sym("lim")),
                al_sym("jf"),
                sexp(al_sym("or"), al_sym("jf"), int64_t{1024})
              ),
              sexp(
                al_sym("$x12"),
                al_sym("even"),
                sexp(
                  al_sym("$x15"),
                  sexp(
                    al_sym("u<="),
                    sexp(
                      al_sym("*"),
                      sexp(al_sym("-"), al_sym("mv"), sexp(al_sym("+"), int64_t{1}, al_sym("mm_shift"))),
                      al_sym("inv")
                    ),
                    al_sym("lim")
                  ),
                  al_sym("jf"),
                  sexp(al_sym("or"), al_sym("jf"), int64_t{2048})
                ),
                sexp(
                  al_sym("$x15"),
                  sexp(
                    al_sym("u<="),
                    sexp(al_sym("*"), sexp(al_sym("+"), al_sym("mv"), int64_t{2}), al_sym("inv")),
                    al_sym("lim")
                  ),
                  al_sym("jf"),
                  sexp(al_sym("or"), al_sym("jf"), int64_t{4096})
                )
              )
            )
          )
        )
      ),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("ae2"),
          sexp(al_sym("-"), int64_t{0}, al_sym("e2")),
          al_sym("q"),
          sexp(
            al_sym("-"),
            sexp(al_sym("$x19"), al_sym("ae2"), int64_t{732923}, int64_t{20}),
            sexp(
              al_sym("select"),
              sexp(al_sym(">"), al_sym("ae2"), int64_t{1}),
              int64_t{1},
              int64_t{0}
            )
          ),
          al_sym("ii"),
          sexp(al_sym("-"), al_sym("ae2"), al_sym("q"))
        ),
        sexp(
          al_sym("$x10"),
          al_sym("ix"),
          al_sym("ii"),
          al_sym("tbl"),
          sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_w1n_ryu_hot_pos")),
          al_sym("jf"),
          sexp(
            al_sym("or"),
            al_sym("jf"),
            sexp(
              al_sym("$x20"),
              sexp(
                al_sym("+"),
                sexp(
                  al_sym("-"),
                  al_sym("q"),
                  sexp(al_sym("$x19"), al_sym("ii"), int64_t{1217359}, int64_t{19})
                ),
                int64_t{60}
              ),
              sexp(al_sym("+"), al_sym("q"), al_sym("e2")),
              int64_t{16}
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("<="), al_sym("q"), int64_t{1}),
          sexp(
            al_sym("set!"),
            al_sym("jf"),
            sexp(
              al_sym("or"),
              al_sym("jf"),
              sexp(
                al_sym("select"),
                sexp(al_sym("!="), al_sym("even"), int64_t{0}),
                int64_t{3072},
                int64_t{5120}
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("q"), int64_t{63}),
            sexp(
              al_sym("$x13"),
              sexp(
                al_sym("and"),
                al_sym("mv"),
                sexp(al_sym("-"), sexp(al_sym("shl"), int64_t{1}, al_sym("q")), int64_t{1})
              ),
              sexp(al_sym("set!"), al_sym("jf"), sexp(al_sym("or"), al_sym("jf"), int64_t{1024}))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("ep"),
          al_sym("ptr"),
          sexp(
            al_sym("ptr+"),
            sexp(al_sym("i64->ptr"), al_sym("tbl")),
            sexp(al_sym("shl"), al_sym("ix"), int64_t{4})
          )
        ),
        sexp(
          al_sym("$x2"),
          al_sym("elo"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("ep"), int64_t{0}),
          al_sym("ehi"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("ep"), int64_t{8}),
          al_sym("jj"),
          sexp(al_sym("and"), al_sym("jf"), int64_t{63}),
          al_sym("sh"),
          sexp(al_sym("-"), int64_t{64}, al_sym("jj"))
        ),
        sexp(
          al_sym("$x1"),
          int64_t{36},
          sexp(sexp(al_sym("mv"), al_sym("rl"), al_sym("rh"), al_sym("rm")))
        ),
        sexp(
          al_sym("$x2"),
          al_sym("vr"),
          sexp(al_sym("$x35"), al_sym("rm"), al_sym("rh"), al_sym("rl")),
          al_sym("mp"),
          sexp(al_sym("+"), al_sym("mv"), int64_t{2})
        ),
        sexp(
          al_sym("$x1"),
          int64_t{36},
          sexp(sexp(al_sym("mp"), al_sym("pl"), al_sym("ph"), al_sym("pm")))
        ),
        sexp(
          al_sym("$x2"),
          al_sym("vp"),
          sexp(
            al_sym("-"),
            sexp(al_sym("$x35"), al_sym("pm"), al_sym("ph"), al_sym("pl")),
            sexp(al_sym("$x21"), al_sym("jf"), int64_t{12}, int64_t{1})
          ),
          al_sym("mn"),
          sexp(
            al_sym("-"),
            al_sym("mv"),
            sexp(
              al_sym("+"),
              int64_t{1},
              sexp(al_sym("$x21"), al_sym("jf"), int64_t{13}, int64_t{1})
            )
          )
        ),
        sexp(
          al_sym("$x1"),
          int64_t{36},
          sexp(sexp(al_sym("mn"), al_sym("nl"), al_sym("nh"), al_sym("nm")))
        )
      ),
      sexp(
        al_sym("tailcall"),
        "rt_w1n_ryu_shorten",
        al_sym("vr"),
        al_sym("vp"),
        sexp(al_sym("$x35"), al_sym("nm"), al_sym("nh"), al_sym("nl")),
        al_sym("jf"),
        al_sym("buf")
      )
    )
  ))), sexp(al_sym("routine"), "rt_ryu", sexp(
    sexp(al_sym("$x7"), al_sym("abs_bits"), al_sym("sign")),
    sexp(al_sym("buf"), al_sym("ptr"))
  ), al_sym("i64"), sexp(
    al_sym("$x8"),
    sexp(
      al_sym("ieee_exp"),
      sexp(al_sym("shr"), al_sym("abs_bits"), int64_t{52}),
      al_sym("ieee_mant"),
      sexp(al_sym("and"), al_sym("abs_bits"), int64_t{4503599627370495LL}),
      al_sym("m2"),
      sexp(
        al_sym("select"),
        sexp(al_sym("=="), al_sym("ieee_exp"), int64_t{0}),
        al_sym("ieee_mant"),
        sexp(al_sym("or"), al_sym("ieee_mant"), int64_t{4503599627370496LL})
      ),
      al_sym("e2"),
      sexp(
        al_sym("-"),
        sexp(
          al_sym("select"),
          sexp(al_sym("=="), al_sym("ieee_exp"), int64_t{0}),
          int64_t{1},
          al_sym("ieee_exp")
        ),
        int64_t{1077}
      ),
      al_sym("mm_shift"),
      sexp(
        al_sym("select"),
        sexp(
          al_sym("or"),
          sexp(al_sym("!="), al_sym("ieee_mant"), int64_t{0}),
          sexp(al_sym("u<="), al_sym("ieee_exp"), int64_t{1})
        ),
        int64_t{1},
        int64_t{0}
      ),
      al_sym("even"),
      sexp(al_sym("xor"), sexp(al_sym("and"), al_sym("ieee_mant"), int64_t{1}), int64_t{1}),
      al_sym("mv"),
      sexp(al_sym("shl"), al_sym("m2"), int64_t{2}),
      al_sym("ix"),
      int64_t{0},
      al_sym("jf"),
      sexp(
        al_sym("$x28"),
        al_sym("sign"),
        int64_t{8},
        sexp(
          al_sym("$x20"),
          sexp(al_sym("shl"), al_sym("even"), int64_t{9}),
          al_sym("mm_shift"),
          int64_t{13}
        )
      )
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym(">="), al_sym("e2"), int64_t{0}),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("q"),
          sexp(
            al_sym("-"),
            sexp(al_sym("$x19"), al_sym("e2"), int64_t{78913}, int64_t{18}),
            sexp(
              al_sym("select"),
              sexp(al_sym(">"), al_sym("e2"), int64_t{3}),
              int64_t{1},
              int64_t{0}
            )
          )
        ),
        sexp(
          al_sym("$x10"),
          al_sym("ix"),
          al_sym("q"),
          al_sym("jf"),
          sexp(
            al_sym("or"),
            al_sym("jf"),
            sexp(
              al_sym("$x20"),
              sexp(
                al_sym("+"),
                sexp(
                  al_sym("-"),
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("$x19"), al_sym("q"), int64_t{1217359}, int64_t{19}),
                    al_sym("q")
                  ),
                  al_sym("e2")
                ),
                int64_t{61}
              ),
              al_sym("q"),
              int64_t{16}
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("<="), al_sym("q"), int64_t{21}),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("dp"),
                al_sym("ptr"),
                sexp(
                  al_sym("ptr+"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_w1n_p5div"))
                  ),
                  sexp(al_sym("shl"), al_sym("q"), int64_t{4})
                )
              ),
              sexp(
                al_sym("$x2"),
                al_sym("inv"),
                sexp(al_sym("load"), al_sym("i64"), al_sym("dp"), int64_t{0}),
                al_sym("lim"),
                sexp(al_sym("load"), al_sym("i64"), al_sym("dp"), int64_t{8})
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("u<="),
                sexp(al_sym("*"), al_sym("mv"), int64_t{-3689348814741910323LL}),
                int64_t{3689348814741910323LL}
              ),
              sexp(
                al_sym("$x15"),
                sexp(al_sym("u<="), sexp(al_sym("*"), al_sym("mv"), al_sym("inv")), al_sym("lim")),
                al_sym("jf"),
                sexp(al_sym("or"), al_sym("jf"), int64_t{1024})
              ),
              sexp(
                al_sym("$x12"),
                al_sym("even"),
                sexp(
                  al_sym("$x15"),
                  sexp(
                    al_sym("u<="),
                    sexp(
                      al_sym("*"),
                      sexp(al_sym("-"), al_sym("mv"), sexp(al_sym("+"), int64_t{1}, al_sym("mm_shift"))),
                      al_sym("inv")
                    ),
                    al_sym("lim")
                  ),
                  al_sym("jf"),
                  sexp(al_sym("or"), al_sym("jf"), int64_t{2048})
                ),
                sexp(
                  al_sym("$x15"),
                  sexp(
                    al_sym("u<="),
                    sexp(al_sym("*"), sexp(al_sym("+"), al_sym("mv"), int64_t{2}), al_sym("inv")),
                    al_sym("lim")
                  ),
                  al_sym("jf"),
                  sexp(al_sym("or"), al_sym("jf"), int64_t{4096})
                )
              )
            )
          )
        )
      ),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("ae2"),
          sexp(al_sym("-"), int64_t{0}, al_sym("e2")),
          al_sym("q"),
          sexp(
            al_sym("-"),
            sexp(al_sym("$x19"), al_sym("ae2"), int64_t{732923}, int64_t{20}),
            sexp(
              al_sym("select"),
              sexp(al_sym(">"), al_sym("ae2"), int64_t{1}),
              int64_t{1},
              int64_t{0}
            )
          ),
          al_sym("ii"),
          sexp(al_sym("-"), al_sym("ae2"), al_sym("q"))
        ),
        sexp(
          al_sym("$x10"),
          al_sym("ix"),
          al_sym("ii"),
          al_sym("jf"),
          sexp(
            al_sym("or"),
            al_sym("jf"),
            sexp(
              al_sym("$x20"),
              sexp(
                al_sym("+"),
                sexp(
                  al_sym("-"),
                  al_sym("q"),
                  sexp(al_sym("$x19"), al_sym("ii"), int64_t{1217359}, int64_t{19})
                ),
                int64_t{60}
              ),
              sexp(al_sym("+"), al_sym("q"), al_sym("e2")),
              int64_t{16}
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("<="), al_sym("q"), int64_t{1}),
          sexp(
            al_sym("set!"),
            al_sym("jf"),
            sexp(
              al_sym("or"),
              al_sym("jf"),
              sexp(
                al_sym("select"),
                sexp(al_sym("!="), al_sym("even"), int64_t{0}),
                int64_t{3072},
                int64_t{5120}
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("q"), int64_t{63}),
            sexp(
              al_sym("$x13"),
              sexp(
                al_sym("and"),
                al_sym("mv"),
                sexp(al_sym("-"), sexp(al_sym("shl"), int64_t{1}, al_sym("q")), int64_t{1})
              ),
              sexp(al_sym("set!"), al_sym("jf"), sexp(al_sym("or"), al_sym("jf"), int64_t{1024}))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("let-mv"),
      sexp(sexp(al_sym("elo"), al_sym("i64")), sexp(al_sym("ehi"), al_sym("i64"))),
      sexp(
        al_sym("call"),
        "rt_ryu_ent_mv",
        al_sym("ix"),
        sexp(
          al_sym("select"),
          sexp(al_sym(">="), al_sym("e2"), int64_t{0}),
          int64_t{1},
          int64_t{0}
        )
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("$x2"),
            al_sym("jj"),
            sexp(al_sym("and"), al_sym("jf"), int64_t{63}),
            al_sym("sh"),
            sexp(al_sym("-"), int64_t{64}, al_sym("jj"))
          ),
          sexp(
            al_sym("$x1"),
            int64_t{36},
            sexp(sexp(al_sym("mv"), al_sym("rl"), al_sym("rh"), al_sym("rm")))
          ),
          sexp(
            al_sym("$x2"),
            al_sym("vr"),
            sexp(al_sym("$x35"), al_sym("rm"), al_sym("rh"), al_sym("rl")),
            al_sym("mp"),
            sexp(al_sym("+"), al_sym("mv"), int64_t{2})
          ),
          sexp(
            al_sym("$x1"),
            int64_t{36},
            sexp(sexp(al_sym("mp"), al_sym("pl"), al_sym("ph"), al_sym("pm")))
          ),
          sexp(
            al_sym("$x2"),
            al_sym("vp"),
            sexp(
              al_sym("-"),
              sexp(al_sym("$x35"), al_sym("pm"), al_sym("ph"), al_sym("pl")),
              sexp(al_sym("$x21"), al_sym("jf"), int64_t{12}, int64_t{1})
            ),
            al_sym("mn"),
            sexp(
              al_sym("-"),
              al_sym("mv"),
              sexp(
                al_sym("+"),
                int64_t{1},
                sexp(al_sym("$x21"), al_sym("jf"), int64_t{13}, int64_t{1})
              )
            )
          ),
          sexp(
            al_sym("$x1"),
            int64_t{36},
            sexp(sexp(al_sym("mn"), al_sym("nl"), al_sym("nh"), al_sym("nm")))
          )
        ),
        sexp(
          al_sym("tailcall"),
          "rt_w1n_ryu_shorten",
          al_sym("vr"),
          al_sym("vp"),
          sexp(al_sym("$x35"), al_sym("nm"), al_sym("nh"), al_sym("nl")),
          al_sym("jf"),
          al_sym("buf")
        )
      )
    )
  )));
}

/// Compact Ryu formatting routines (part 2).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_grpb_2() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_ryu_emit_digits",
      sexp(
        sexp(al_sym("$x7"), al_sym("vr"), al_sym("e10_tot"), al_sym("sign")),
        sexp(al_sym("buf"), al_sym("ptr"))
      ),
      al_sym("i64"),
      sexp(
        al_sym("$x16"),
        sexp(al_sym("u>="), al_sym("vr"), int64_t{100000000}),
        "rt_w1n_ryu_emit_long",
        al_sym("vr"),
        al_sym("e10_tot"),
        al_sym("sign"),
        al_sym("buf")
      ),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("olen"),
          sexp(al_sym("$x33"), al_sym("vr"), al_sym("select")),
          al_sym("exp"),
          sexp(al_sym("-"), sexp(al_sym("+"), al_sym("e10_tot"), al_sym("olen")), int64_t{1})
        ),
        sexp(
          al_sym("$x16"),
          sexp(al_sym("u>="), sexp(al_sym("+"), al_sym("exp"), int64_t{4}), int64_t{19}),
          "rt_w1n_ryu_emit_sci",
          al_sym("vr"),
          al_sym("olen"),
          al_sym("exp"),
          al_sym("sign"),
          al_sym("buf")
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("p"), al_sym("ptr"), sexp(al_sym("ptr+"), al_sym("buf"), al_sym("sign"))),
            sexp(al_sym("$x1"), int64_t{27}, sexp(sexp(al_sym("vr"), al_sym("sw_o"))))
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("u<"), al_sym("exp"), int64_t{15}),
            sexp(
              al_sym("$x9"),
              sexp(al_sym("int_d"), sexp(al_sym("+"), al_sym("exp"), int64_t{1})),
              sexp(
                al_sym("if"),
                sexp(al_sym("u<="), al_sym("olen"), al_sym("int_d")),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("$x3"),
                    al_sym("p"),
                    sexp(al_sym("-"), al_sym("olen"), int64_t{8}),
                    al_sym("sw_o"),
                    al_sym("olen"),
                    int64_t{3472328296227680304LL},
                    sexp(al_sym("+"), al_sym("olen"), int64_t{8}),
                    int64_t{3472328296227680304LL}
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i16"),
                    al_sym("p"),
                    al_sym("int_d"),
                    sexp(al_sym("trunc"), al_sym("i16"), int64_t{12334})
                  ),
                  sexp(
                    al_sym("$x12"),
                    al_sym("sign"),
                    sexp(
                      al_sym("store"),
                      al_sym("i8"),
                      al_sym("buf"),
                      int64_t{0},
                      sexp(al_sym("trunc"), al_sym("i8"), int64_t{45})
                    )
                  ),
                  sexp(al_sym("ret"), sexp(al_sym("$x40"), al_sym("sign"), al_sym("int_d"), int64_t{2}))
                ),
                sexp(
                  al_sym("$x9"),
                  sexp(
                    al_sym("d0"),
                    sexp(
                      al_sym("shr"),
                      al_sym("sw_o"),
                      sexp(al_sym("shl"), sexp(al_sym("-"), int64_t{8}, al_sym("olen")), int64_t{3})
                    )
                  ),
                  sexp(
                    al_sym("$x3"),
                    al_sym("p"),
                    int64_t{0},
                    al_sym("d0"),
                    sexp(al_sym("+"), al_sym("int_d"), int64_t{1}),
                    sexp(al_sym("shr"), al_sym("d0"), sexp(al_sym("shl"), al_sym("int_d"), int64_t{3}))
                  ),
                  sexp(al_sym("$x4"), al_sym("p"), al_sym("int_d"), int64_t{46}),
                  sexp(
                    al_sym("$x12"),
                    al_sym("sign"),
                    sexp(
                      al_sym("store"),
                      al_sym("i8"),
                      al_sym("buf"),
                      int64_t{0},
                      sexp(al_sym("trunc"), al_sym("i8"), int64_t{45})
                    )
                  ),
                  sexp(al_sym("ret"), sexp(al_sym("$x40"), al_sym("sign"), al_sym("olen"), int64_t{1}))
                )
              )
            ),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("$x3"),
                al_sym("p"),
                int64_t{0},
                int64_t{3472328296227680304LL},
                sexp(
                  al_sym("-"),
                  sexp(al_sym("-"), sexp(al_sym("+"), al_sym("olen"), int64_t{1}), al_sym("exp")),
                  int64_t{8}
                ),
                al_sym("sw_o")
              ),
              sexp(
                al_sym("store"),
                al_sym("i16"),
                al_sym("p"),
                int64_t{0},
                sexp(al_sym("trunc"), al_sym("i16"), int64_t{11824})
              ),
              sexp(
                al_sym("$x12"),
                al_sym("sign"),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  al_sym("buf"),
                  int64_t{0},
                  sexp(al_sym("trunc"), al_sym("i8"), int64_t{45})
                )
              ),
              sexp(
                al_sym("ret"),
                sexp(
                  al_sym("-"),
                  sexp(al_sym("$x40"), al_sym("sign"), al_sym("olen"), int64_t{1}),
                  al_sym("exp")
                )
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_ryu_emit_sci",
      sexp(
        sexp(al_sym("$x7"), al_sym("vr"), al_sym("olen"), al_sym("exp"), al_sym("sign")),
        sexp(al_sym("buf"), al_sym("ptr"))
      ),
      al_sym("i64"),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("p"), al_sym("ptr"), sexp(al_sym("ptr+"), al_sym("buf"), al_sym("sign"))),
          sexp(
            al_sym("$x2"),
            al_sym("kk"),
            sexp(
              al_sym("select"),
              sexp(al_sym("=="), al_sym("olen"), int64_t{1}),
              int64_t{2},
              al_sym("olen")
            ),
            al_sym("xx"),
            sexp(
              al_sym("select"),
              sexp(al_sym("=="), al_sym("olen"), int64_t{1}),
              sexp(al_sym("*"), al_sym("vr"), int64_t{10}),
              al_sym("vr")
            ),
            al_sym("aexp"),
            sexp(
              al_sym("select"),
              sexp(al_sym("<"), al_sym("exp"), int64_t{0}),
              sexp(al_sym("-"), int64_t{0}, al_sym("exp")),
              al_sym("exp")
            ),
            al_sym("ew"),
            sexp(
              al_sym("$x20"),
              int64_t{101},
              sexp(
                al_sym("select"),
                sexp(al_sym("<"), al_sym("exp"), int64_t{0}),
                int64_t{45},
                int64_t{43}
              ),
              int64_t{8}
            ),
            al_sym("el"),
            int64_t{3}
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("u<"), al_sym("aexp"), int64_t{10}),
          sexp(
            al_sym("set!"),
            al_sym("ew"),
            sexp(
              al_sym("$x20"),
              al_sym("ew"),
              sexp(al_sym("+"), al_sym("aexp"), int64_t{48}),
              int64_t{16}
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("u<"), al_sym("aexp"), int64_t{100}),
            sexp(
              al_sym("$x9"),
              sexp(true, sexp(al_sym("$x19"), al_sym("aexp"), int64_t{103}, int64_t{10})),
              sexp(
                al_sym("$x10"),
                al_sym("ew"),
                sexp(
                  al_sym("or"),
                  al_sym("ew"),
                  sexp(
                    al_sym("$x20"),
                    sexp(al_sym("shl"), sexp(al_sym("+"), true, int64_t{48}), int64_t{16}),
                    sexp(al_sym("+"), sexp(al_sym("$x18"), al_sym("aexp"), true, int64_t{10}), int64_t{48}),
                    int64_t{24}
                  )
                ),
                al_sym("el"),
                int64_t{4}
              )
            ),
            sexp(
              al_sym("$x8"),
              sexp(
                al_sym("h"),
                sexp(al_sym("$x19"), al_sym("aexp"), int64_t{5243}, int64_t{19}),
                al_sym("r"),
                sexp(al_sym("$x18"), al_sym("aexp"), al_sym("h"), int64_t{100}),
                true,
                sexp(al_sym("$x19"), al_sym("r"), int64_t{103}, int64_t{10})
              ),
              sexp(
                al_sym("$x10"),
                al_sym("ew"),
                sexp(
                  al_sym("or"),
                  al_sym("ew"),
                  sexp(
                    al_sym("$x28"),
                    sexp(al_sym("+"), al_sym("h"), int64_t{48}),
                    int64_t{16},
                    sexp(
                      al_sym("$x20"),
                      sexp(al_sym("shl"), sexp(al_sym("+"), true, int64_t{48}), int64_t{24}),
                      sexp(al_sym("+"), sexp(al_sym("$x18"), al_sym("r"), true, int64_t{10}), int64_t{48}),
                      int64_t{32}
                    )
                  )
                ),
                al_sym("el"),
                int64_t{5}
              )
            )
          )
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(al_sym("$x2"), al_sym("rx"), al_sym("xx"), al_sym("rk"), al_sym("kk")),
            sexp(
              al_sym("re"),
              al_sym("ptr"),
              sexp(al_sym("ptr+"), al_sym("p"), sexp(al_sym("+"), al_sym("kk"), int64_t{1}))
            )
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym(">"), al_sym("rk"), int64_t{0}),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(
                  al_sym("$x2"),
                  al_sym("q"),
                  sexp(al_sym("$x17"), al_sym("rx"), int64_t{-6067343680855748867LL}, int64_t{26}),
                  al_sym("rr"),
                  sexp(al_sym("$x18"), al_sym("rx"), al_sym("q"), int64_t{100000000})
                ),
                sexp(al_sym("$x1"), int64_t{27}, sexp(sexp(al_sym("rr"), al_sym("dw"))))
              ),
              sexp(al_sym("store"), al_sym("i64"), al_sym("re"), int64_t{-8}, al_sym("dw")),
              sexp(
                al_sym("$x10"),
                al_sym("rx"),
                al_sym("q"),
                al_sym("re"),
                sexp(al_sym("ptr+"), al_sym("re"), int64_t{-8})
              ),
              sexp(al_sym("$x24"), al_sym("rk"), int64_t{8})
            )
          )
        ),
        sexp(
          al_sym("store"),
          al_sym("i16"),
          al_sym("p"),
          int64_t{0},
          sexp(
            al_sym("trunc"),
            al_sym("i16"),
            sexp(
              al_sym("or"),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i8"), al_sym("p"), int64_t{1})
              ),
              int64_t{11776}
            )
          )
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          al_sym("p"),
          sexp(al_sym("+"), al_sym("kk"), int64_t{1}),
          al_sym("ew")
        ),
        sexp(
          al_sym("$x12"),
          al_sym("sign"),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("buf"),
            int64_t{0},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{45})
          )
        ),
        sexp(
          al_sym("ret"),
          sexp(
            al_sym("$x40"),
            sexp(al_sym("+"), al_sym("sign"), al_sym("kk")),
            int64_t{1},
            al_sym("el")
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_ryu_emit_long",
      sexp(
        sexp(al_sym("$x7"), al_sym("vr"), al_sym("e10_tot"), al_sym("sign")),
        sexp(al_sym("buf"), al_sym("ptr"))
      ),
      al_sym("i64"),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("hi"),
          sexp(al_sym("$x17"), al_sym("vr"), int64_t{-6067343680855748867LL}, int64_t{26}),
          al_sym("lo"),
          sexp(al_sym("-"), al_sym("vr"), sexp(al_sym("*"), al_sym("hi"), int64_t{100000000}))
        ),
        sexp(
          al_sym("$x16"),
          sexp(al_sym("u>="), al_sym("hi"), int64_t{100000000}),
          "rt_w1n_ryu_emit_d17",
          al_sym("vr"),
          al_sym("hi"),
          al_sym("lo"),
          al_sym("e10_tot"),
          al_sym("sign"),
          al_sym("buf")
        ),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("hi_len"),
            sexp(al_sym("$x33"), al_sym("hi"), al_sym("select")),
            al_sym("olen"),
            sexp(al_sym("+"), al_sym("hi_len"), int64_t{8}),
            al_sym("exp"),
            sexp(al_sym("-"), sexp(al_sym("+"), al_sym("e10_tot"), al_sym("olen")), int64_t{1})
          ),
          sexp(
            al_sym("$x16"),
            sexp(al_sym("u>="), sexp(al_sym("+"), al_sym("exp"), int64_t{4}), int64_t{19}),
            "rt_w1n_ryu_emit_sci",
            al_sym("vr"),
            al_sym("olen"),
            al_sym("exp"),
            al_sym("sign"),
            al_sym("buf")
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(al_sym("p"), al_sym("ptr"), sexp(al_sym("ptr+"), al_sym("buf"), al_sym("sign"))),
              sexp(
                al_sym("$x1"),
                int64_t{26},
                sexp(
                  sexp(
                    al_sym("hi"),
                    al_sym("h1"),
                    al_sym("hv"),
                    al_sym("ht"),
                    al_sym("hw"),
                    al_sym("hd"),
                    al_sym("sw_hi")
                  )
                )
              ),
              sexp(
                al_sym("d_hi"),
                al_sym("i64"),
                sexp(
                  al_sym("shr"),
                  al_sym("sw_hi"),
                  sexp(al_sym("shl"), sexp(al_sym("-"), int64_t{8}, al_sym("hi_len")), int64_t{3})
                )
              ),
              sexp(
                al_sym("$x1"),
                int64_t{26},
                sexp(
                  sexp(
                    al_sym("lo"),
                    al_sym("l1"),
                    al_sym("lv"),
                    al_sym("lt"),
                    al_sym("lw"),
                    al_sym("ld"),
                    al_sym("sw_lo")
                  )
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("u<"), al_sym("exp"), int64_t{15}),
              sexp(
                al_sym("$x9"),
                sexp(al_sym("int_d"), sexp(al_sym("+"), al_sym("exp"), int64_t{1})),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("u<="), al_sym("olen"), al_sym("int_d")),
                  sexp(
                    al_sym("progn"),
                    sexp(
                      al_sym("$x3"),
                      al_sym("p"),
                      int64_t{0},
                      al_sym("d_hi"),
                      al_sym("hi_len"),
                      al_sym("sw_lo"),
                      al_sym("olen"),
                      int64_t{3472328296227680304LL}
                    ),
                    sexp(
                      al_sym("store"),
                      al_sym("i16"),
                      al_sym("p"),
                      al_sym("int_d"),
                      sexp(al_sym("trunc"), al_sym("i16"), int64_t{12334})
                    ),
                    sexp(
                      al_sym("$x12"),
                      al_sym("sign"),
                      sexp(
                        al_sym("store"),
                        al_sym("i8"),
                        al_sym("buf"),
                        int64_t{0},
                        sexp(al_sym("trunc"), al_sym("i8"), int64_t{45})
                      )
                    ),
                    sexp(al_sym("ret"), sexp(al_sym("$x40"), al_sym("sign"), al_sym("int_d"), int64_t{2}))
                  ),
                  sexp(
                    al_sym("progn"),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("p"), int64_t{0}, al_sym("d_hi")),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("u<="), al_sym("int_d"), al_sym("hi_len")),
                      sexp(
                        al_sym("progn"),
                        sexp(
                          al_sym("if"),
                          sexp(al_sym("u<"), al_sym("int_d"), al_sym("hi_len")),
                          sexp(
                            al_sym("store"),
                            al_sym("i64"),
                            al_sym("p"),
                            sexp(al_sym("+"), al_sym("int_d"), int64_t{1}),
                            sexp(al_sym("shr"), al_sym("d_hi"), sexp(al_sym("shl"), al_sym("int_d"), int64_t{3}))
                          )
                        ),
                        sexp(
                          al_sym("store"),
                          al_sym("i64"),
                          al_sym("p"),
                          sexp(al_sym("+"), al_sym("hi_len"), int64_t{1}),
                          al_sym("sw_lo")
                        )
                      ),
                      sexp(
                        al_sym("progn"),
                        sexp(
                          al_sym("$x3"),
                          al_sym("p"),
                          al_sym("hi_len"),
                          al_sym("sw_lo"),
                          sexp(al_sym("+"), al_sym("int_d"), int64_t{1}),
                          sexp(
                            al_sym("shr"),
                            al_sym("sw_lo"),
                            sexp(al_sym("shl"), sexp(al_sym("-"), al_sym("int_d"), al_sym("hi_len")), int64_t{3})
                          )
                        )
                      )
                    ),
                    sexp(al_sym("$x4"), al_sym("p"), al_sym("int_d"), int64_t{46}),
                    sexp(
                      al_sym("$x12"),
                      al_sym("sign"),
                      sexp(
                        al_sym("store"),
                        al_sym("i8"),
                        al_sym("buf"),
                        int64_t{0},
                        sexp(al_sym("trunc"), al_sym("i8"), int64_t{45})
                      )
                    ),
                    sexp(al_sym("ret"), sexp(al_sym("$x40"), al_sym("sign"), al_sym("olen"), int64_t{1}))
                  )
                )
              ),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("$x3"),
                  al_sym("p"),
                  int64_t{0},
                  int64_t{3472328296227680304LL},
                  sexp(al_sym("-"), int64_t{1}, al_sym("exp")),
                  al_sym("d_hi"),
                  sexp(al_sym("+"), sexp(al_sym("-"), int64_t{1}, al_sym("exp")), al_sym("hi_len")),
                  al_sym("sw_lo")
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i16"),
                  al_sym("p"),
                  int64_t{0},
                  sexp(al_sym("trunc"), al_sym("i16"), int64_t{11824})
                ),
                sexp(
                  al_sym("$x12"),
                  al_sym("sign"),
                  sexp(
                    al_sym("store"),
                    al_sym("i8"),
                    al_sym("buf"),
                    int64_t{0},
                    sexp(al_sym("trunc"), al_sym("i8"), int64_t{45})
                  )
                ),
                sexp(
                  al_sym("ret"),
                  sexp(
                    al_sym("-"),
                    sexp(al_sym("$x40"), al_sym("sign"), al_sym("olen"), int64_t{1}),
                    al_sym("exp")
                  )
                )
              )
            )
          )
        )
      )
    )
  );
}

/// Compact Ryu formatting routines (part 3).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_grpb_3() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_w1n_ryu_emit_d17",
      sexp(
        sexp(
          al_sym("$x7"),
          al_sym("vr"),
          al_sym("q1"),
          al_sym("r0"),
          al_sym("e10_tot"),
          al_sym("sign")
        ),
        sexp(al_sym("buf"), al_sym("ptr"))
      ),
      al_sym("i64"),
      sexp(
        al_sym("$x9"),
        sexp(al_sym("exp"), sexp(al_sym("+"), al_sym("e10_tot"), int64_t{16})),
        sexp(
          al_sym("$x16"),
          sexp(al_sym("u>="), sexp(al_sym("+"), al_sym("exp"), int64_t{4}), int64_t{19}),
          "rt_w1n_ryu_emit_sci",
          al_sym("vr"),
          int64_t{17},
          al_sym("exp"),
          al_sym("sign"),
          al_sym("buf")
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("p"), al_sym("ptr"), sexp(al_sym("ptr+"), al_sym("buf"), al_sym("sign"))),
            sexp(
              al_sym("$x2"),
              al_sym("d0"),
              sexp(
                al_sym("shr"),
                sexp(al_sym("umulh"), al_sym("q1"), int64_t{-6067343680855748867LL}),
                int64_t{26}
              ),
              al_sym("r1"),
              sexp(al_sym("$x18"), al_sym("q1"), al_sym("d0"), int64_t{100000000})
            ),
            sexp(
              al_sym("$x1"),
              int64_t{26},
              sexp(
                sexp(
                  al_sym("r1"),
                  al_sym("m1"),
                  al_sym("mv"),
                  al_sym("mt"),
                  al_sym("mw"),
                  al_sym("md"),
                  al_sym("sw_mid")
                )
              )
            ),
            sexp(
              al_sym("$x1"),
              int64_t{26},
              sexp(
                sexp(
                  al_sym("r0"),
                  al_sym("l1"),
                  al_sym("lv"),
                  al_sym("lt"),
                  al_sym("lw"),
                  al_sym("ld"),
                  al_sym("sw_lo")
                )
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("u<"), al_sym("exp"), int64_t{15}),
            sexp(
              al_sym("$x9"),
              sexp(al_sym("int_d"), sexp(al_sym("+"), al_sym("exp"), int64_t{1})),
              sexp(
                al_sym("$x4"),
                al_sym("p"),
                int64_t{0},
                sexp(al_sym("+"), al_sym("d0"), int64_t{48})
              ),
              sexp(al_sym("store"), al_sym("i64"), al_sym("p"), int64_t{1}, al_sym("sw_mid")),
              sexp(
                al_sym("if"),
                sexp(al_sym("u<="), al_sym("int_d"), int64_t{9}),
                sexp(
                  al_sym("$x9"),
                  sexp(al_sym("mid_k"), sexp(al_sym("-"), al_sym("int_d"), int64_t{1})),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("u<"), al_sym("mid_k"), int64_t{8}),
                    sexp(
                      al_sym("store"),
                      al_sym("i64"),
                      al_sym("p"),
                      sexp(al_sym("+"), al_sym("int_d"), int64_t{1}),
                      sexp(al_sym("shr"), al_sym("sw_mid"), sexp(al_sym("shl"), al_sym("mid_k"), int64_t{3}))
                    )
                  ),
                  sexp(al_sym("store"), al_sym("i64"), al_sym("p"), int64_t{10}, al_sym("sw_lo"))
                ),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("$x3"),
                    al_sym("p"),
                    int64_t{9},
                    al_sym("sw_lo"),
                    sexp(al_sym("+"), al_sym("int_d"), int64_t{1}),
                    sexp(
                      al_sym("shr"),
                      al_sym("sw_lo"),
                      sexp(al_sym("shl"), sexp(al_sym("-"), al_sym("int_d"), int64_t{9}), int64_t{3})
                    )
                  )
                )
              ),
              sexp(al_sym("$x4"), al_sym("p"), al_sym("int_d"), int64_t{46}),
              sexp(
                al_sym("$x12"),
                al_sym("sign"),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  al_sym("buf"),
                  int64_t{0},
                  sexp(al_sym("trunc"), al_sym("i8"), int64_t{45})
                )
              ),
              sexp(al_sym("ret"), sexp(al_sym("+"), al_sym("sign"), int64_t{18}))
            ),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                al_sym("p"),
                int64_t{0},
                int64_t{3472328296227680304LL}
              ),
              sexp(
                al_sym("$x4"),
                al_sym("p"),
                sexp(al_sym("-"), int64_t{1}, al_sym("exp")),
                sexp(al_sym("+"), al_sym("d0"), int64_t{48})
              ),
              sexp(
                al_sym("$x3"),
                al_sym("p"),
                sexp(al_sym("-"), int64_t{2}, al_sym("exp")),
                al_sym("sw_mid"),
                sexp(al_sym("-"), int64_t{10}, al_sym("exp")),
                al_sym("sw_lo")
              ),
              sexp(
                al_sym("store"),
                al_sym("i16"),
                al_sym("p"),
                int64_t{0},
                sexp(al_sym("trunc"), al_sym("i16"), int64_t{11824})
              ),
              sexp(
                al_sym("$x12"),
                al_sym("sign"),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  al_sym("buf"),
                  int64_t{0},
                  sexp(al_sym("trunc"), al_sym("i8"), int64_t{45})
                )
              ),
              sexp(
                al_sym("ret"),
                sexp(al_sym("-"), sexp(al_sym("+"), al_sym("sign"), int64_t{18}), al_sym("exp"))
              )
            )
          )
        )
      )
    )
  );
}

/// Compact float, vector reduction, BLAS, and diet routines (part 1).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_grpc_1() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_f64_unbox",
      sexp(sexp(al_sym("x"), al_sym("val"))),
      al_sym("f64"),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("w"),
          sexp(al_sym("val->i64"), al_sym("x")),
          al_sym("tg"),
          sexp(al_sym("and"), al_sym("w"), int64_t{7})
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("tg"), int64_t{0}),
          sexp(
            al_sym("ret"),
            sexp(al_sym("i64->f64"), sexp(al_sym("sar"), al_sym("w"), int64_t{3}))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("tg"), int64_t{5}),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("=="),
              sexp(
                al_sym("and"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("w"), int64_t{5})),
                  int64_t{0}
                ),
                int64_t{248}
              ),
              int64_t{216}
            ),
            sexp(
              al_sym("ret"),
              sexp(
                al_sym("load"),
                al_sym("f64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("w"), int64_t{5})),
                int64_t{8}
              )
            )
          )
        ),
        sexp(al_sym("tailcall"), "rt_w1n_f64_unbox_slow", al_sym("x"))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_f64_unbox_slow",
      sexp(sexp(al_sym("x"), al_sym("val"))),
      al_sym("f64"),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("w"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("x")))),
        sexp(
          al_sym("$x11"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{6}),
          sexp(al_sym("call-void"), "rt_err_not_num"),
          sexp(al_sym("ret"), sexp(al_sym("bits->f64"), int64_t{0}))
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("$x2"),
              al_sym("obj"),
              sexp(al_sym("-"), al_sym("w"), int64_t{6}),
              al_sym("sign"),
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("obj")), int64_t{8}),
              al_sym("nl"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("obj")),
                int64_t{16}
              )
            ),
            sexp(
              al_sym("lp"),
              al_sym("ptr"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("obj"), int64_t{24}))
            )
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym(">"), al_sym("nl"), int64_t{0}),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("!="),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(
                    al_sym("load"),
                    al_sym("i32"),
                    al_sym("lp"),
                    sexp(al_sym("*"), sexp(al_sym("-"), al_sym("nl"), int64_t{1}), int64_t{4})
                  )
                ),
                int64_t{0}
              ),
              sexp(al_sym("break")),
              sexp(al_sym("set!"), al_sym("nl"), sexp(al_sym("-"), al_sym("nl"), int64_t{1}))
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("<="), al_sym("nl"), int64_t{0}),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("zbits"),
                  al_sym("i64"),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("<"), al_sym("sign"), int64_t{0}),
                    int64_t{-9223372036854775807LL-1},
                    int64_t{0}
                  )
                )
              ),
              sexp(al_sym("ret"), sexp(al_sym("bits->f64"), al_sym("zbits")))
            )
          ),
          sexp(
            al_sym("$x8"),
            sexp(
              al_sym("top_idx"),
              sexp(al_sym("-"), al_sym("nl"), int64_t{1}),
              al_sym("l0"),
              sexp(al_sym("$x29"), al_sym("lp"), sexp(al_sym("*"), al_sym("top_idx"), int64_t{4})),
              al_sym("hi64"),
              sexp(al_sym("shl"), al_sym("l0"), int64_t{32}),
              al_sym("lo32"),
              int64_t{0},
              al_sym("sticky"),
              int64_t{0}
            ),
            sexp(
              al_sym("$x15"),
              sexp(al_sym(">="), al_sym("top_idx"), int64_t{1}),
              al_sym("hi64"),
              sexp(
                al_sym("or"),
                al_sym("hi64"),
                sexp(
                  al_sym("$x29"),
                  al_sym("lp"),
                  sexp(al_sym("*"), sexp(al_sym("-"), al_sym("top_idx"), int64_t{1}), int64_t{4})
                )
              )
            ),
            sexp(
              al_sym("$x15"),
              sexp(al_sym(">="), al_sym("top_idx"), int64_t{2}),
              al_sym("lo32"),
              sexp(
                al_sym("$x29"),
                al_sym("lp"),
                sexp(al_sym("*"), sexp(al_sym("-"), al_sym("top_idx"), int64_t{2}), int64_t{4})
              )
            ),
            sexp(
              al_sym("let"),
              sexp(sexp(al_sym("si"), al_sym("i64"), sexp(al_sym("-"), al_sym("top_idx"), int64_t{2}))),
              sexp(
                al_sym("while"),
                sexp(al_sym(">"), al_sym("si"), int64_t{0}),
                sexp(al_sym("set!"), al_sym("si"), sexp(al_sym("-"), al_sym("si"), int64_t{1})),
                sexp(
                  al_sym("set!"),
                  al_sym("sticky"),
                  sexp(
                    al_sym("or"),
                    al_sym("sticky"),
                    sexp(al_sym("$x29"), al_sym("lp"), sexp(al_sym("*"), al_sym("si"), int64_t{4}))
                  )
                )
              )
            ),
            sexp(
              al_sym("$x8"),
              sexp(
                al_sym("lz"),
                sexp(al_sym("clz"), al_sym("hi64")),
                al_sym("norm64"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym(">"), al_sym("lz"), int64_t{0}),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("shl"), al_sym("hi64"), al_sym("lz")),
                    sexp(al_sym("shr"), al_sym("lo32"), sexp(al_sym("-"), int64_t{32}, al_sym("lz")))
                  ),
                  al_sym("hi64")
                ),
                al_sym("rem_lo32"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym(">"), al_sym("lz"), int64_t{0}),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("shl"), al_sym("lo32"), al_sym("lz")),
                    int64_t{4294967295LL}
                  ),
                  al_sym("lo32")
                ),
                al_sym("exp"),
                sexp(
                  al_sym("-"),
                  sexp(al_sym("+"), sexp(al_sym("shl"), al_sym("top_idx"), int64_t{5}), int64_t{31}),
                  al_sym("lz")
                ),
                al_sym("mant"),
                sexp(al_sym("shr"), al_sym("norm64"), int64_t{11}),
                al_sym("rem11"),
                sexp(al_sym("and"), al_sym("norm64"), int64_t{2047}),
                al_sym("rnd"),
                sexp(al_sym("shr"), al_sym("rem11"), int64_t{10}),
                al_sym("stk"),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("and"), al_sym("rem11"), int64_t{1023}),
                  sexp(al_sym("or"), al_sym("rem_lo32"), al_sym("sticky"))
                )
              ),
              sexp(
                al_sym("$x12"),
                al_sym("rnd"),
                sexp(
                  al_sym("$x11"),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("!="), al_sym("stk"), int64_t{0}),
                    sexp(al_sym("!="), sexp(al_sym("and"), al_sym("mant"), int64_t{1}), int64_t{0})
                  ),
                  sexp(al_sym("set!"), al_sym("mant"), sexp(al_sym("+"), al_sym("mant"), int64_t{1})),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("!="), sexp(al_sym("shr"), al_sym("mant"), int64_t{53}), int64_t{0}),
                    sexp(
                      al_sym("progn"),
                      sexp(al_sym("set!"), al_sym("mant"), sexp(al_sym("shr"), al_sym("mant"), int64_t{1})),
                      sexp(al_sym("set!"), al_sym("exp"), sexp(al_sym("+"), al_sym("exp"), int64_t{1}))
                    )
                  )
                )
              ),
              sexp(
                al_sym("$x8"),
                sexp(
                  al_sym("bexp"),
                  sexp(al_sym("+"), al_sym("exp"), int64_t{1023}),
                  al_sym("fbits"),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym(">="), al_sym("bexp"), int64_t{2047}),
                    int64_t{9218868437227405312LL},
                    sexp(
                      al_sym("$x28"),
                      al_sym("bexp"),
                      int64_t{52},
                      sexp(al_sym("and"), al_sym("mant"), int64_t{4503599627370495LL})
                    )
                  )
                ),
                sexp(
                  al_sym("$x15"),
                  sexp(al_sym("<"), al_sym("sign"), int64_t{0}),
                  al_sym("fbits"),
                  sexp(al_sym("xor"), al_sym("fbits"), int64_t{-9223372036854775807LL-1})
                ),
                sexp(al_sym("ret"), sexp(al_sym("bits->f64"), al_sym("fbits")))
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_f64p",
      sexp(sexp(al_sym("x"), al_sym("val"))),
      al_sym("val"),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("w"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("x")))),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{5}),
          sexp(al_sym("ret"), sexp(nullptr))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("=="),
            sexp(
              al_sym("and"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("w"), int64_t{5})),
                int64_t{0}
              ),
              int64_t{248}
            ),
            int64_t{216}
          ),
          sexp(al_sym("ret"), sexp(al_sym("true"))),
          sexp(al_sym("ret"), sexp(nullptr))
        )
      )
    ),
    sexp(al_sym("routine"), "rt_b_f64_sqrt", int64_t{2}, al_sym("fsqrt")),
    sexp(al_sym("routine"), "rt_b_f64_floor", int64_t{2}, al_sym("ffloor")),
    sexp(al_sym("routine"), "rt_b_f64_ceil", int64_t{2}, al_sym("fceil")),
    sexp(al_sym("routine"), "rt_b_f64_trunc", int64_t{2}, al_sym("ftrunc")),
    sexp(
      al_sym("routine"),
      "rt_b_f64_to_int",
      sexp(sexp(al_sym("x"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("f"), al_sym("f64"), sexp(al_sym("call"), "rt_f64_unbox", al_sym("x"))),
          sexp(
            al_sym("$x2"),
            al_sym("bits"),
            sexp(al_sym("f64->bits"), al_sym("f")),
            al_sym("abs_bits"),
            sexp(al_sym("and"), al_sym("bits"), int64_t{9223372036854775807LL})
          )
        ),
        sexp(
          al_sym("$x11"),
          sexp(al_sym("u>="), al_sym("abs_bits"), int64_t{4890909195324358656LL}),
          sexp(
            al_sym("$x16"),
            sexp(al_sym("=="), al_sym("bits"), int64_t{-4332462841530417152LL}),
            "rt_i64_to_val",
            int64_t{-9223372036854775807LL-1}
          ),
          sexp(al_sym("call-void"), "rt_err_f64_int"),
          sexp(al_sym("ret"), sexp(nullptr))
        ),
        sexp(al_sym("tailcall"), "rt_i64_to_val", sexp(al_sym("f64->i64"), al_sym("f")))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_f64_pow10",
      sexp(sexp(al_sym("e"), al_sym("i64"))),
      al_sym("f64"),
      sexp(
        al_sym("$x14"),
        sexp(al_sym("u<="), al_sym("e"), int64_t{22}),
        sexp(
          al_sym("loadx"),
          al_sym("f64"),
          sexp(
            al_sym("i64->ptr"),
            sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_f64_pow10"))
          ),
          al_sym("e"),
          int64_t{8},
          int64_t{0}
        )
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("res"),
            al_sym("f64"),
            sexp(al_sym("bits->f64"), int64_t{4607182418800017408LL})
          ),
          sexp(
            al_sym("cur"),
            al_sym("f64"),
            sexp(al_sym("bits->f64"), int64_t{4621819117588971520LL})
          ),
          sexp(al_sym("n"), al_sym("i64"), al_sym("e"))
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym(">"), al_sym("n"), int64_t{0}),
          sexp(
            al_sym("$x15"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("n"), int64_t{1}), int64_t{0}),
            al_sym("res"),
            sexp(al_sym("fmul"), al_sym("res"), al_sym("cur"))
          ),
          sexp(al_sym("set!"), al_sym("n"), sexp(al_sym("shr"), al_sym("n"), int64_t{1})),
          sexp(
            al_sym("$x15"),
            sexp(al_sym(">"), al_sym("n"), int64_t{0}),
            al_sym("cur"),
            sexp(al_sym("fmul"), al_sym("cur"), al_sym("cur"))
          )
        ),
        sexp(al_sym("ret"), al_sym("res"))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_f64",
      sexp(sexp(al_sym("x"), al_sym("val"))),
      al_sym("val"),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("w"),
          sexp(al_sym("val->i64"), al_sym("x")),
          al_sym("tg"),
          sexp(al_sym("and"), al_sym("w"), int64_t{7})
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("tg"), int64_t{0}),
          sexp(
            al_sym("tailcall"),
            "rt_f64_box",
            sexp(al_sym("i64->f64"), sexp(al_sym("sar"), al_sym("w"), int64_t{3}))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("tg"), int64_t{5}),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("!="),
                sexp(
                  al_sym("and"),
                  sexp(
                    al_sym("load"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("w"), int64_t{5})),
                    int64_t{0}
                  ),
                  int64_t{248}
                ),
                int64_t{216}
              ),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_err_not_num"),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            ),
            sexp(al_sym("ret"), al_sym("x"))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("tg"), int64_t{6}),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("f"), al_sym("f64"), sexp(al_sym("call"), "rt_w1d_big_to_f64", al_sym("x")))),
            sexp(al_sym("tailcall"), "rt_f64_box", al_sym("f"))
          )
        ),
        sexp(
          al_sym("$x16"),
          sexp(al_sym("=="), al_sym("tg"), int64_t{2}),
          "rt_f64_parse_str",
          al_sym("x")
        ),
        sexp(al_sym("call-void"), "rt_err_not_num"),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_f64_from_i64_u",
      sexp(sexp(al_sym("x"), al_sym("val"))),
      al_sym("f64"),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("w"),
          sexp(al_sym("val->i64"), al_sym("x")),
          al_sym("tg"),
          sexp(al_sym("and"), al_sym("w"), int64_t{7})
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("tg"), int64_t{0}),
          sexp(
            al_sym("ret"),
            sexp(al_sym("i64->f64"), sexp(al_sym("sar"), al_sym("w"), int64_t{3}))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("tg"), int64_t{6}),
          sexp(al_sym("tailcall"), "rt_w1d_big_to_f64", al_sym("x"))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("tg"), int64_t{5}),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("=="),
              sexp(
                al_sym("and"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("w"), int64_t{5})),
                  int64_t{0}
                ),
                int64_t{248}
              ),
              int64_t{216}
            ),
            sexp(
              al_sym("ret"),
              sexp(
                al_sym("load"),
                al_sym("f64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("w"), int64_t{5})),
                int64_t{8}
              )
            )
          )
        ),
        sexp(al_sym("call-void"), "rt_err_not_num"),
        sexp(al_sym("ret"), sexp(al_sym("bits->f64"), int64_t{0}))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_f64_i64",
      sexp(sexp(al_sym("x"), al_sym("val"))),
      al_sym("val"),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("w"),
          sexp(al_sym("val->i64"), al_sym("x")),
          al_sym("tg"),
          sexp(al_sym("and"), al_sym("w"), int64_t{7})
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("tg"), int64_t{0}),
          sexp(
            al_sym("tailcall"),
            "rt_f64_box",
            sexp(al_sym("i64->f64"), sexp(al_sym("sar"), al_sym("w"), int64_t{3}))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("tg"), int64_t{6}),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("f"), al_sym("f64"), sexp(al_sym("call"), "rt_w1d_big_to_f64", al_sym("x")))),
            sexp(al_sym("tailcall"), "rt_f64_box", al_sym("f"))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("tg"), int64_t{5}),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("!="),
                sexp(
                  al_sym("and"),
                  sexp(
                    al_sym("load"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("w"), int64_t{5})),
                    int64_t{0}
                  ),
                  int64_t{248}
                ),
                int64_t{216}
              ),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_err_not_num"),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            ),
            sexp(al_sym("ret"), al_sym("x"))
          )
        ),
        sexp(al_sym("call-void"), "rt_err_not_num"),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_ryu_ent_mv",
      sexp(sexp(al_sym("$x7"), al_sym("q"), al_sym("is_inv"))),
      al_sym("->"),
      sexp(al_sym("i64"), al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("if"),
        sexp(al_sym("u<"), al_sym("q"), int64_t{64}),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("base"),
              al_sym("i64"),
              sexp(
                al_sym("$x13"),
                al_sym("is_inv"),
                sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_w1n_ryu_hot_pos")),
                sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_w1n_ryu_hot_inv"))
              )
            ),
            sexp(
              al_sym("p"),
              al_sym("ptr"),
              sexp(
                al_sym("i64->ptr"),
                sexp(al_sym("+"), al_sym("base"), sexp(al_sym("shl"), al_sym("q"), int64_t{4}))
              )
            )
          ),
          sexp(
            al_sym("ret"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("p"), int64_t{0}),
            sexp(al_sym("load"), al_sym("i64"), al_sym("p"), int64_t{8})
          )
        )
      ),
      sexp(al_sym("tailcall"), "rt_w1n_ryu_ent_cold", al_sym("q"), al_sym("is_inv"))
    )
  );
}

/// Compact float, vector reduction, BLAS, and diet routines (part 2).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_grpc_2() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_w1n_ryu_ent_cold",
      sexp(sexp(al_sym("$x7"), al_sym("q"), al_sym("is_inv"))),
      al_sym("->"),
      sexp(al_sym("i64"), al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("rem"),
          int64_t{0},
          al_sym("blo"),
          int64_t{0},
          al_sym("bhi"),
          int64_t{0},
          al_sym("delta"),
          int64_t{0},
          al_sym("corr"),
          int64_t{0}
        ),
        sexp(
          al_sym("$x13"),
          al_sym("is_inv"),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("bsp_a"),
                al_sym("i64"),
                sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_ryu_bsp"))
              ),
              sexp(al_sym("bsp_p"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("bsp_a"))),
              sexp(
                al_sym("$x2"),
                al_sym("bi"),
                sexp(al_sym("$x19"), al_sym("q"), int64_t{2521}, int64_t{16}),
                al_sym("bq"),
                sexp(al_sym("*"), al_sym("bi"), int64_t{26})
              )
            ),
            sexp(
              al_sym("$x10"),
              al_sym("rem"),
              sexp(al_sym("-"), al_sym("q"), al_sym("bq")),
              al_sym("blo"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                al_sym("bsp_p"),
                sexp(al_sym("*"), al_sym("bi"), int64_t{16})
              ),
              al_sym("bhi"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                al_sym("bsp_p"),
                sexp(al_sym("$x22"), al_sym("bi"), int64_t{16}, int64_t{8})
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("rem"), int64_t{0}),
              sexp(al_sym("ret"), al_sym("blo"), al_sym("bhi"))
            ),
            sexp(
              al_sym("set!"),
              al_sym("delta"),
              sexp(
                al_sym("-"),
                sexp(al_sym("$x19"), al_sym("q"), int64_t{1217359}, int64_t{19}),
                sexp(al_sym("$x19"), al_sym("bq"), int64_t{1217359}, int64_t{19})
              )
            ),
            sexp(
              al_sym("$x8"),
              sexp(
                al_sym("csp_a"),
                sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_ryu_csp")),
                al_sym("cw"),
                sexp(
                  al_sym("$x6"),
                  al_sym("csp_a"),
                  sexp(al_sym("*"), sexp(al_sym("shr"), al_sym("q"), int64_t{5}), int64_t{8})
                ),
                al_sym("sh"),
                sexp(al_sym("shl"), sexp(al_sym("and"), al_sym("q"), int64_t{31}), int64_t{1})
              ),
              sexp(
                al_sym("set!"),
                al_sym("corr"),
                sexp(al_sym("$x21"), al_sym("cw"), al_sym("sh"), int64_t{3})
              )
            )
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("binv_a"),
                al_sym("i64"),
                sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_ryu_binv"))
              ),
              sexp(al_sym("binv_p"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("binv_a"))),
              sexp(
                al_sym("$x2"),
                al_sym("bi"),
                sexp(
                  al_sym("$x19"),
                  sexp(al_sym("+"), al_sym("q"), int64_t{25}),
                  int64_t{2521},
                  int64_t{16}
                ),
                al_sym("bq"),
                sexp(al_sym("*"), al_sym("bi"), int64_t{26})
              )
            ),
            sexp(
              al_sym("$x10"),
              al_sym("rem"),
              sexp(al_sym("-"), al_sym("bq"), al_sym("q")),
              al_sym("blo"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                al_sym("binv_p"),
                sexp(al_sym("*"), al_sym("bi"), int64_t{16})
              ),
              al_sym("bhi"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                al_sym("binv_p"),
                sexp(al_sym("$x22"), al_sym("bi"), int64_t{16}, int64_t{8})
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("rem"), int64_t{0}),
              sexp(al_sym("ret"), al_sym("blo"), al_sym("bhi"))
            ),
            sexp(
              al_sym("set!"),
              al_sym("delta"),
              sexp(
                al_sym("-"),
                sexp(al_sym("$x19"), al_sym("bq"), int64_t{1217359}, int64_t{19}),
                sexp(al_sym("$x19"), al_sym("q"), int64_t{1217359}, int64_t{19})
              )
            ),
            sexp(al_sym("$x13"), al_sym("blo"), sexp(al_sym("$x24"), al_sym("bhi"), int64_t{1})),
            sexp(al_sym("$x24"), al_sym("blo"), int64_t{1}),
            sexp(
              al_sym("$x8"),
              sexp(
                al_sym("cinv_a"),
                sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_ryu_cinv")),
                al_sym("cw"),
                sexp(
                  al_sym("$x6"),
                  al_sym("cinv_a"),
                  sexp(al_sym("*"), sexp(al_sym("shr"), al_sym("q"), int64_t{5}), int64_t{8})
                ),
                al_sym("sh"),
                sexp(al_sym("shl"), sexp(al_sym("and"), al_sym("q"), int64_t{31}), int64_t{1})
              ),
              sexp(
                al_sym("set!"),
                al_sym("corr"),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("$x21"), al_sym("cw"), al_sym("sh"), int64_t{3}),
                  int64_t{1}
                )
              )
            )
          )
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("p5_p"),
              al_sym("ptr"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_ryu_p5")))
            ),
            sexp(
              al_sym("$x2"),
              al_sym("p5"),
              sexp(
                al_sym("loadx"),
                al_sym("i64"),
                al_sym("p5_p"),
                al_sym("rem"),
                int64_t{8},
                int64_t{0}
              ),
              al_sym("p0_lo"),
              sexp(al_sym("*"), al_sym("blo"), al_sym("p5")),
              al_sym("p0_hi"),
              sexp(al_sym("umulh"), al_sym("blo"), al_sym("p5")),
              al_sym("p1_lo"),
              sexp(al_sym("*"), al_sym("bhi"), al_sym("p5")),
              al_sym("p1_hi"),
              sexp(al_sym("umulh"), al_sym("bhi"), al_sym("p5")),
              al_sym("mid"),
              sexp(al_sym("+"), al_sym("p0_hi"), al_sym("p1_lo")),
              al_sym("carry"),
              sexp(
                al_sym("if"),
                sexp(al_sym("u<"), al_sym("mid"), al_sym("p0_hi")),
                int64_t{1},
                int64_t{0}
              ),
              al_sym("top"),
              sexp(al_sym("+"), al_sym("p1_hi"), al_sym("carry")),
              al_sym("sh_inv"),
              sexp(al_sym("-"), int64_t{64}, al_sym("delta")),
              al_sym("r_lo"),
              sexp(
                al_sym("$x20"),
                sexp(al_sym("shr"), al_sym("p0_lo"), al_sym("delta")),
                al_sym("mid"),
                al_sym("sh_inv")
              ),
              al_sym("r_hi"),
              sexp(
                al_sym("$x20"),
                sexp(al_sym("shr"), al_sym("mid"), al_sym("delta")),
                al_sym("top"),
                al_sym("sh_inv")
              ),
              al_sym("f_lo"),
              sexp(al_sym("+"), al_sym("r_lo"), al_sym("corr")),
              al_sym("f_hi"),
              sexp(
                al_sym("+"),
                al_sym("r_hi"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("u<"), al_sym("f_lo"), al_sym("r_lo")),
                  int64_t{1},
                  int64_t{0}
                )
              )
            )
          ),
          sexp(al_sym("ret"), al_sym("f_lo"), al_sym("f_hi"))
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_ryu_shorten",
      sexp(
        sexp(al_sym("$x7"), al_sym("vr"), al_sym("vp"), al_sym("vm"), al_sym("jf")),
        sexp(al_sym("buf"), al_sym("ptr"))
      ),
      al_sym("i64"),
      sexp(
        al_sym("$x12"),
        sexp(al_sym("and"), al_sym("jf"), int64_t{3072}),
        sexp(
          al_sym("tailcall"),
          "rt_ryu_shorten_slow",
          al_sym("vr"),
          al_sym("vp"),
          al_sym("vm"),
          al_sym("jf"),
          al_sym("buf")
        )
      ),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("qvp0"),
          sexp(al_sym("$x17"), al_sym("vp"), int64_t{-3689348814741910323LL}, int64_t{3}),
          al_sym("qvm0"),
          sexp(al_sym("$x17"), al_sym("vm"), int64_t{-3689348814741910323LL}, int64_t{3})
        ),
        sexp(
          al_sym("$x16"),
          sexp(al_sym("u<="), al_sym("qvp0"), al_sym("qvm0")),
          "rt_ryu_emit_digits",
          sexp(
            al_sym("+"),
            al_sym("vr"),
            sexp(
              al_sym("select"),
              sexp(al_sym("=="), al_sym("vr"), al_sym("vm")),
              int64_t{1},
              int64_t{0}
            )
          ),
          sexp(al_sym("sar"), al_sym("jf"), int64_t{16}),
          sexp(al_sym("$x21"), al_sym("jf"), int64_t{8}, int64_t{1}),
          al_sym("buf")
        ),
        sexp(
          al_sym("$x9"),
          sexp(
            al_sym("qvp1"),
            sexp(al_sym("$x17"), al_sym("qvp0"), int64_t{-3689348814741910323LL}, int64_t{3}),
            al_sym("qvm1"),
            sexp(al_sym("$x17"), al_sym("qvm0"), int64_t{-3689348814741910323LL}, int64_t{3})
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("u<="), al_sym("qvp1"), al_sym("qvm1")),
            sexp(
              al_sym("$x8"),
              sexp(
                al_sym("qvr0"),
                sexp(al_sym("$x17"), al_sym("vr"), int64_t{-3689348814741910323LL}, int64_t{3}),
                al_sym("ru0"),
                sexp(
                  al_sym("$x25"),
                  sexp(
                    al_sym("u>="),
                    sexp(al_sym("$x18"), al_sym("vr"), al_sym("qvr0"), int64_t{10}),
                    int64_t{5}
                  )
                )
              ),
              sexp(
                al_sym("tailcall"),
                "rt_ryu_emit_digits",
                sexp(
                  al_sym("+"),
                  al_sym("qvr0"),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("=="), al_sym("qvr0"), al_sym("qvm0")),
                    int64_t{1},
                    al_sym("ru0")
                  )
                ),
                sexp(al_sym("+"), sexp(al_sym("sar"), al_sym("jf"), int64_t{16}), int64_t{1}),
                sexp(al_sym("$x21"), al_sym("jf"), int64_t{8}, int64_t{1}),
                al_sym("buf")
              )
            )
          ),
          sexp(
            al_sym("$x9"),
            sexp(
              al_sym("qvp2"),
              sexp(al_sym("$x17"), al_sym("qvp1"), int64_t{-3689348814741910323LL}, int64_t{3}),
              al_sym("qvm2"),
              sexp(al_sym("$x17"), al_sym("qvm1"), int64_t{-3689348814741910323LL}, int64_t{3})
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("u<="), al_sym("qvp2"), al_sym("qvm2")),
              sexp(
                al_sym("$x8"),
                sexp(
                  al_sym("qvr1"),
                  sexp(
                    al_sym("$x17"),
                    sexp(al_sym("shr"), al_sym("vr"), int64_t{2}),
                    int64_t{2951479051793528259LL},
                    int64_t{2}
                  ),
                  al_sym("ru1"),
                  sexp(
                    al_sym("$x25"),
                    sexp(
                      al_sym("u>="),
                      sexp(al_sym("$x18"), al_sym("vr"), al_sym("qvr1"), int64_t{100}),
                      int64_t{50}
                    )
                  )
                ),
                sexp(
                  al_sym("tailcall"),
                  "rt_ryu_emit_digits",
                  sexp(
                    al_sym("+"),
                    al_sym("qvr1"),
                    sexp(
                      al_sym("select"),
                      sexp(al_sym("=="), al_sym("qvr1"), al_sym("qvm1")),
                      int64_t{1},
                      al_sym("ru1")
                    )
                  ),
                  sexp(al_sym("+"), sexp(al_sym("sar"), al_sym("jf"), int64_t{16}), int64_t{2}),
                  sexp(al_sym("$x21"), al_sym("jf"), int64_t{8}, int64_t{1}),
                  al_sym("buf")
                )
              )
            ),
            sexp(
              al_sym("tailcall"),
              "rt_w1n_ryu_shorten_long",
              al_sym("vr"),
              al_sym("qvp2"),
              al_sym("qvm2"),
              sexp(al_sym("+"), sexp(al_sym("and"), al_sym("jf"), int64_t{-16}), int64_t{196608}),
              al_sym("buf")
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_ryu_shorten_long",
      sexp(
        sexp(al_sym("$x7"), al_sym("vr_in"), al_sym("vp_in"), al_sym("vm_in"), al_sym("jf_in")),
        sexp(al_sym("buf"), al_sym("ptr"))
      ),
      al_sym("i64"),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("vp"),
          al_sym("vp_in"),
          al_sym("vm"),
          al_sym("vm_in"),
          al_sym("jf"),
          al_sym("jf_in")
        ),
        sexp(
          al_sym("$x1"),
          int64_t{52},
          sexp(
            sexp(
              sexp(al_sym("$x17"), al_sym("vp"), int64_t{-6067343680855748867LL}, int64_t{26}),
              sexp(al_sym("$x17"), al_sym("vm"), int64_t{-6067343680855748867LL}, int64_t{26}),
              int64_t{524296}
            ),
            sexp(
              sexp(al_sym("$x17"), al_sym("vp"), int64_t{3777893186295716171LL}, int64_t{11}),
              sexp(al_sym("$x17"), al_sym("vm"), int64_t{3777893186295716171LL}, int64_t{11}),
              int64_t{262148}
            ),
            sexp(
              sexp(
                al_sym("$x17"),
                sexp(al_sym("shr"), al_sym("vp"), int64_t{2}),
                int64_t{2951479051793528259LL},
                int64_t{2}
              ),
              sexp(
                al_sym("$x17"),
                sexp(al_sym("shr"), al_sym("vm"), int64_t{2}),
                int64_t{2951479051793528259LL},
                int64_t{2}
              ),
              int64_t{131074}
            ),
            sexp(
              sexp(al_sym("$x17"), al_sym("vp"), int64_t{-3689348814741910323LL}, int64_t{3}),
              sexp(al_sym("$x17"), al_sym("vm"), int64_t{-3689348814741910323LL}, int64_t{3}),
              int64_t{65537}
            )
          )
        ),
        sexp(
          al_sym("$x9"),
          sexp(
            al_sym("vr"),
            sexp(
              al_sym("$x17"),
              sexp(al_sym("shr"), al_sym("vr_in"), int64_t{3}),
              int64_t{2361183241434822607LL},
              int64_t{4}
            ),
            al_sym("rem"),
            sexp(al_sym("and"), al_sym("jf"), int64_t{15})
          ),
          sexp(
            al_sym("$x12"),
            sexp(al_sym("and"), al_sym("rem"), int64_t{8}),
            sexp(
              al_sym("set!"),
              al_sym("vr"),
              sexp(al_sym("$x17"), al_sym("vr"), int64_t{-6067343680855748867LL}, int64_t{26})
            )
          ),
          sexp(
            al_sym("$x12"),
            sexp(al_sym("and"), al_sym("rem"), int64_t{4}),
            sexp(
              al_sym("set!"),
              al_sym("vr"),
              sexp(al_sym("$x17"), al_sym("vr"), int64_t{3777893186295716171LL}, int64_t{11})
            )
          ),
          sexp(
            al_sym("$x12"),
            sexp(al_sym("and"), al_sym("rem"), int64_t{2}),
            sexp(
              al_sym("set!"),
              al_sym("vr"),
              sexp(
                al_sym("$x17"),
                sexp(al_sym("shr"), al_sym("vr"), int64_t{2}),
                int64_t{2951479051793528259LL},
                int64_t{2}
              )
            )
          ),
          sexp(
            al_sym("$x12"),
            sexp(al_sym("and"), al_sym("rem"), int64_t{1}),
            sexp(
              al_sym("set!"),
              al_sym("vr"),
              sexp(al_sym("$x17"), al_sym("vr"), int64_t{-3689348814741910323LL}, int64_t{3})
            )
          ),
          sexp(
            al_sym("$x8"),
            sexp(
              al_sym("p10"),
              sexp(
                al_sym("loadx"),
                al_sym("i64"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_ryu_pow10_u64"))
                ),
                sexp(al_sym("+"), al_sym("rem"), int64_t{3}),
                int64_t{8},
                int64_t{0}
              ),
              al_sym("ru"),
              sexp(
                al_sym("$x25"),
                sexp(
                  al_sym("u>="),
                  sexp(al_sym("$x18"), al_sym("vr_in"), al_sym("vr"), al_sym("p10")),
                  sexp(al_sym("shr"), al_sym("p10"), int64_t{1})
                )
              )
            ),
            sexp(
              al_sym("tailcall"),
              "rt_ryu_emit_digits",
              sexp(
                al_sym("+"),
                al_sym("vr"),
                sexp(
                  al_sym("select"),
                  sexp(al_sym("=="), al_sym("vr"), al_sym("vm")),
                  int64_t{1},
                  al_sym("ru")
                )
              ),
              sexp(al_sym("sar"), al_sym("jf"), int64_t{16}),
              sexp(al_sym("$x21"), al_sym("jf"), int64_t{8}, int64_t{1}),
              al_sym("buf")
            )
          )
        )
      )
    )
  );
}

/// Compact float, vector reduction, BLAS, and diet routines (part 3).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_grpc_3() {
  return sexp(sexp(al_sym("routine"), "rt_ryu_shorten_slow", sexp(
    sexp(al_sym("$x7"), al_sym("vr_in"), al_sym("vp_in"), al_sym("vm_in"), al_sym("jf")),
    sexp(al_sym("buf"), al_sym("ptr"))
  ), al_sym("i64"), sexp(
    al_sym("$x9"),
    sexp(
      al_sym("vr"),
      al_sym("vr_in"),
      al_sym("vp"),
      al_sym("vp_in"),
      al_sym("vm"),
      al_sym("vm_in"),
      al_sym("even"),
      sexp(al_sym("$x21"), al_sym("jf"), int64_t{9}, int64_t{1}),
      al_sym("vr_tz"),
      sexp(al_sym("$x21"), al_sym("jf"), int64_t{10}, int64_t{1}),
      al_sym("vm_tz"),
      sexp(al_sym("$x21"), al_sym("jf"), int64_t{11}, int64_t{1}),
      al_sym("removed"),
      int64_t{0},
      al_sym("last_rem"),
      int64_t{0},
      al_sym("m10"),
      int64_t{-3689348814741910323LL}
    ),
    sexp(
      al_sym("while"),
      sexp(al_sym("=="), int64_t{1}, int64_t{1}),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("qvp"),
          sexp(al_sym("$x17"), al_sym("vp"), int64_t{-6067343680855748867LL}, int64_t{26}),
          al_sym("qvm"),
          sexp(al_sym("$x17"), al_sym("vm"), int64_t{-6067343680855748867LL}, int64_t{26})
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("u<="), al_sym("qvp"), al_sym("qvm")),
          sexp(al_sym("break"))
        ),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("qvr"),
            sexp(al_sym("$x17"), al_sym("vr"), int64_t{-6067343680855748867LL}, int64_t{26}),
            al_sym("rvr"),
            sexp(al_sym("$x18"), al_sym("vr"), al_sym("qvr"), int64_t{100000000}),
            al_sym("top"),
            sexp(al_sym("$x19"), al_sym("rvr"), int64_t{112589991}, int64_t{50})
          ),
          sexp(
            al_sym("$x10"),
            al_sym("vm_tz"),
            sexp(
              al_sym("select"),
              sexp(al_sym("=="), al_sym("vm"), sexp(al_sym("*"), al_sym("qvm"), int64_t{100000000})),
              al_sym("vm_tz"),
              int64_t{0}
            ),
            al_sym("vr_tz"),
            sexp(
              al_sym("select"),
              sexp(
                al_sym("and"),
                sexp(al_sym("=="), al_sym("last_rem"), int64_t{0}),
                sexp(al_sym("=="), al_sym("rvr"), sexp(al_sym("*"), al_sym("top"), int64_t{10000000}))
              ),
              al_sym("vr_tz"),
              int64_t{0}
            ),
            al_sym("last_rem"),
            al_sym("top"),
            al_sym("vr"),
            al_sym("qvr"),
            al_sym("vp"),
            al_sym("qvp"),
            al_sym("vm"),
            al_sym("qvm")
          ),
          sexp(al_sym("$x23"), al_sym("removed"), int64_t{8})
        )
      )
    ),
    sexp(
      al_sym("$x9"),
      sexp(
        al_sym("qvp4"),
        sexp(al_sym("$x17"), al_sym("vp"), int64_t{3777893186295716171LL}, int64_t{11}),
        al_sym("qvm4"),
        sexp(al_sym("$x17"), al_sym("vm"), int64_t{3777893186295716171LL}, int64_t{11})
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("u>"), al_sym("qvp4"), al_sym("qvm4")),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("qvr4"),
            sexp(al_sym("$x17"), al_sym("vr"), int64_t{3777893186295716171LL}, int64_t{11}),
            al_sym("rvr4"),
            sexp(al_sym("$x18"), al_sym("vr"), al_sym("qvr4"), int64_t{10000}),
            al_sym("top4"),
            sexp(al_sym("$x19"), al_sym("rvr4"), int64_t{67109}, int64_t{26})
          ),
          sexp(
            al_sym("$x10"),
            al_sym("vm_tz"),
            sexp(
              al_sym("select"),
              sexp(al_sym("=="), al_sym("vm"), sexp(al_sym("*"), al_sym("qvm4"), int64_t{10000})),
              al_sym("vm_tz"),
              int64_t{0}
            ),
            al_sym("vr_tz"),
            sexp(
              al_sym("select"),
              sexp(
                al_sym("and"),
                sexp(al_sym("=="), al_sym("last_rem"), int64_t{0}),
                sexp(al_sym("=="), al_sym("rvr4"), sexp(al_sym("*"), al_sym("top4"), int64_t{1000}))
              ),
              al_sym("vr_tz"),
              int64_t{0}
            ),
            al_sym("last_rem"),
            al_sym("top4"),
            al_sym("vr"),
            al_sym("qvr4"),
            al_sym("vp"),
            al_sym("qvp4"),
            al_sym("vm"),
            al_sym("qvm4")
          ),
          sexp(al_sym("$x23"), al_sym("removed"), int64_t{4})
        )
      )
    ),
    sexp(
      al_sym("while"),
      sexp(al_sym("=="), int64_t{1}, int64_t{1}),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("qvp"),
          sexp(al_sym("$x17"), al_sym("vp"), al_sym("m10"), int64_t{3}),
          al_sym("qvm"),
          sexp(al_sym("$x17"), al_sym("vm"), al_sym("m10"), int64_t{3})
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("u<="), al_sym("qvp"), al_sym("qvm")),
          sexp(al_sym("break"))
        ),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("vm_rem"),
            sexp(al_sym("$x18"), al_sym("vm"), al_sym("qvm"), int64_t{10}),
            al_sym("qvr"),
            sexp(al_sym("$x17"), al_sym("vr"), al_sym("m10"), int64_t{3}),
            al_sym("vr_rem"),
            sexp(al_sym("$x18"), al_sym("vr"), al_sym("qvr"), int64_t{10})
          ),
          sexp(
            al_sym("$x10"),
            al_sym("vm_tz"),
            sexp(
              al_sym("select"),
              sexp(al_sym("=="), al_sym("vm_rem"), int64_t{0}),
              al_sym("vm_tz"),
              int64_t{0}
            ),
            al_sym("vr_tz"),
            sexp(
              al_sym("select"),
              sexp(al_sym("=="), al_sym("last_rem"), int64_t{0}),
              al_sym("vr_tz"),
              int64_t{0}
            ),
            al_sym("last_rem"),
            al_sym("vr_rem"),
            al_sym("vr"),
            al_sym("qvr"),
            al_sym("vp"),
            al_sym("qvp"),
            al_sym("vm"),
            al_sym("qvm")
          ),
          sexp(
            al_sym("set!"),
            al_sym("removed"),
            sexp(al_sym("+"), al_sym("removed"), int64_t{1})
          )
        )
      )
    ),
    sexp(
      al_sym("$x12"),
      al_sym("vm_tz"),
      sexp(
        al_sym("while"),
        sexp(al_sym("=="), int64_t{1}, int64_t{1}),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("qvm"),
            sexp(al_sym("$x17"), al_sym("vm"), al_sym("m10"), int64_t{3}),
            al_sym("vm_rem"),
            sexp(al_sym("$x18"), al_sym("vm"), al_sym("qvm"), int64_t{10})
          ),
          sexp(al_sym("$x12"), al_sym("vm_rem"), sexp(al_sym("break"))),
          sexp(
            al_sym("set!"),
            al_sym("vr_tz"),
            sexp(
              al_sym("select"),
              sexp(al_sym("=="), al_sym("last_rem"), int64_t{0}),
              al_sym("vr_tz"),
              int64_t{0}
            )
          ),
          sexp(
            al_sym("$x8"),
            sexp(
              al_sym("qvr"),
              sexp(al_sym("$x17"), al_sym("vr"), al_sym("m10"), int64_t{3}),
              al_sym("vr_rem"),
              sexp(al_sym("$x18"), al_sym("vr"), al_sym("qvr"), int64_t{10}),
              al_sym("qvp"),
              sexp(al_sym("$x17"), al_sym("vp"), al_sym("m10"), int64_t{3})
            ),
            sexp(
              al_sym("$x10"),
              al_sym("last_rem"),
              al_sym("vr_rem"),
              al_sym("vr"),
              al_sym("qvr"),
              al_sym("vp"),
              al_sym("qvp"),
              al_sym("vm"),
              al_sym("qvm")
            ),
            sexp(
              al_sym("set!"),
              al_sym("removed"),
              sexp(al_sym("+"), al_sym("removed"), int64_t{1})
            )
          )
        )
      )
    ),
    sexp(
      al_sym("$x15"),
      sexp(
        al_sym("and"),
        sexp(al_sym("!="), al_sym("vr_tz"), int64_t{0}),
        sexp(al_sym("=="), al_sym("last_rem"), int64_t{5}),
        sexp(al_sym("=="), sexp(al_sym("and"), al_sym("vr"), int64_t{1}), int64_t{0})
      ),
      al_sym("last_rem"),
      int64_t{4}
    ),
    sexp(
      al_sym("$x15"),
      sexp(
        al_sym("or"),
        sexp(
          al_sym("and"),
          sexp(al_sym("=="), al_sym("vr"), al_sym("vm")),
          sexp(
            al_sym("or"),
            sexp(al_sym("=="), al_sym("even"), int64_t{0}),
            sexp(al_sym("=="), al_sym("vm_tz"), int64_t{0})
          )
        ),
        sexp(al_sym("u>="), al_sym("last_rem"), int64_t{5})
      ),
      al_sym("vr"),
      sexp(al_sym("+"), al_sym("vr"), int64_t{1})
    ),
    sexp(
      al_sym("tailcall"),
      "rt_ryu_emit_digits",
      al_sym("vr"),
      sexp(al_sym("+"), sexp(al_sym("sar"), al_sym("jf"), int64_t{16}), al_sym("removed")),
      sexp(al_sym("$x21"), al_sym("jf"), int64_t{8}, int64_t{1}),
      al_sym("buf")
    )
  )), sexp(
    al_sym("routine"),
    "rt_f64_to_str_raw",
    sexp(sexp(al_sym("f"), al_sym("f64"))),
    al_sym("val"),
    sexp(
      al_sym("$x8"),
      sexp(
        al_sym("bits"),
        sexp(al_sym("f64->bits"), al_sym("f")),
        al_sym("sign"),
        sexp(al_sym("shr"), al_sym("bits"), int64_t{63}),
        al_sym("abs_bits"),
        sexp(al_sym("and"), al_sym("bits"), int64_t{9223372036854775807LL})
      ),
      sexp(
        al_sym("$x16"),
        sexp(
          al_sym("u>="),
          sexp(al_sym("-"), al_sym("abs_bits"), int64_t{1}),
          int64_t{9218868437227405311LL}
        ),
        "rt_w1n_f64_str_special",
        al_sym("abs_bits"),
        al_sym("sign")
      ),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("cur"),
          sexp(al_sym("hp-get")),
          al_sym("chk"),
          sexp(al_sym("+"), al_sym("cur"), int64_t{48})
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym("u>="), al_sym("chk"), al_sym("cur")),
            sexp(al_sym("u<="), al_sym("chk"), sexp(al_sym("hl-get")))
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("$x2"),
                al_sym("len"),
                sexp(
                  al_sym("call"),
                  "rt_ryu_format",
                  al_sym("abs_bits"),
                  al_sym("sign"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("cur"), int64_t{16}))
                ),
                al_sym("totb"),
                sexp(al_sym("and"), sexp(al_sym("+"), al_sym("len"), int64_t{24}), int64_t{-8})
              ),
              sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("cur")))
            ),
            sexp(al_sym("hp-set"), sexp(al_sym("+"), al_sym("cur"), al_sym("totb"))),
            sexp(
              al_sym("$x3"),
              al_sym("pp"),
              int64_t{0},
              sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), int64_t{16}),
              int64_t{8},
              al_sym("len"),
              sexp(al_sym("+"), int64_t{16}, al_sym("len")),
              int64_t{0}
            ),
            sexp(
              al_sym("ret"),
              sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("cur"), int64_t{2}))
            )
          )
        )
      ),
      sexp(al_sym("tailcall"), "rt_w1n_f64_str_slow", al_sym("abs_bits"), al_sym("sign"))
    )
  ), sexp(
    al_sym("routine"),
    "rt_w1n_f64_str_special",
    sexp(sexp(al_sym("$x7"), al_sym("abs_bits"), al_sym("sign"))),
    al_sym("val"),
    sexp(
      al_sym("$x14"),
      sexp(al_sym("u>"), al_sym("abs_bits"), int64_t{9218868437227405312LL}),
      sexp(al_sym("data"), "rt_d_nan")
    ),
    sexp(
      al_sym("$x14"),
      sexp(al_sym("=="), al_sym("abs_bits"), int64_t{9218868437227405312LL}),
      sexp(
        al_sym("$x12"),
        al_sym("sign"),
        sexp(al_sym("data"), "rt_d_neg_inf"),
        sexp(al_sym("data"), "rt_d_inf")
      )
    ),
    sexp(
      al_sym("ret"),
      sexp(
        al_sym("$x12"),
        al_sym("sign"),
        sexp(al_sym("data"), "rt_d_neg_zero"),
        sexp(al_sym("data"), "rt_d_pos_zero")
      )
    )
  ), sexp(
    al_sym("routine"),
    "rt_w1n_f64_str_slow",
    sexp(sexp(al_sym("$x7"), al_sym("abs_bits"), al_sym("sign"))),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("buf"),
          al_sym("ptr"),
          sexp(al_sym("ptr+"), sexp(al_sym("alloca"), int64_t{48}), int64_t{8})
        ),
        sexp(
          al_sym("$x2"),
          al_sym("buf_i"),
          sexp(al_sym("ptr->i64"), al_sym("buf")),
          al_sym("len"),
          sexp(al_sym("call"), "rt_ryu_format", al_sym("abs_bits"), al_sym("sign"), al_sym("buf"))
        ),
        sexp(al_sym("out"), al_sym("val"), sexp(al_sym("call"), "rt_str_alloc", al_sym("len"))),
        sexp(al_sym("src"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("buf_i")))
      ),
      sexp(
        al_sym("memcpy"),
        sexp(
          al_sym("i64->ptr"),
          sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{14})
        ),
        al_sym("src"),
        al_sym("len")
      ),
      sexp(al_sym("ret"), al_sym("out"))
    )
  ));
}

/// Compact float, vector reduction, BLAS, and diet routines (part 4).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_grpc_4() {
  return sexp(sexp(
    al_sym("routine"),
    "rt_b_f64_to_str",
    sexp(sexp(al_sym("x"), al_sym("val"))),
    al_sym("val"),
    sexp(
      al_sym("$x8"),
      sexp(
        al_sym("w"),
        sexp(al_sym("val->i64"), al_sym("x")),
        al_sym("tg"),
        sexp(al_sym("and"), al_sym("w"), int64_t{7})
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("tg"), int64_t{5}),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("p"),
              al_sym("ptr"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("w"), int64_t{5}))
            )
          ),
          sexp(
            al_sym("$x16"),
            sexp(
              al_sym("=="),
              sexp(
                al_sym("and"),
                sexp(al_sym("load"), al_sym("i64"), al_sym("p"), int64_t{0}),
                int64_t{248}
              ),
              int64_t{216}
            ),
            "rt_f64_to_str_raw",
            sexp(al_sym("load"), al_sym("f64"), al_sym("p"), int64_t{8})
          ),
          sexp(al_sym("tailcall"), "rt_w1n_fmt_bad")
        )
      ),
      sexp(
        al_sym("$x16"),
        sexp(al_sym("=="), al_sym("tg"), int64_t{0}),
        "rt_f64_to_str_raw",
        sexp(al_sym("i64->f64"), sexp(al_sym("sar"), al_sym("w"), int64_t{3}))
      ),
      sexp(
        al_sym("$x16"),
        sexp(al_sym("=="), al_sym("tg"), int64_t{6}),
        "rt_w1n_f64_str_big",
        al_sym("x")
      ),
      sexp(al_sym("tailcall"), "rt_w1n_fmt_bad")
    )
  ), sexp(
    al_sym("routine"),
    "rt_w1n_f64_str_big",
    sexp(sexp(al_sym("x"), al_sym("val"))),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(
      al_sym("tailcall"),
      "rt_f64_to_str_raw",
      sexp(al_sym("call"), "rt_f64_unbox", al_sym("x"))
    )
  ), sexp(
    al_sym("routine"),
    "rt_el_core",
    int64_t{8},
    sexp(
      sexp(
        sexp(
          al_sym("$x16"),
          sexp(al_sym("u>="), sexp(al_sym("+"), al_sym("q"), int64_t{63}), int64_t{127}),
          "rt_w1n_el_core_cold",
          al_sym("w0"),
          al_sym("q")
        )
      )
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("k"),
          al_sym("i64"),
          sexp(
            al_sym("+"),
            sexp(al_sym("$x19"), al_sym("q"), int64_t{1217359}, int64_t{19}),
            int64_t{1}
          )
        ),
        sexp(
          al_sym("ep"),
          al_sym("ptr"),
          sexp(
            al_sym("i64->ptr"),
            sexp(
              al_sym("+"),
              sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_w1n_ryu_hot_pos")),
              sexp(al_sym("shl"), al_sym("q"), int64_t{4})
            )
          )
        )
      ),
      sexp(
        al_sym("$x10"),
        al_sym("exp2_base"),
        sexp(
          al_sym("+"),
          sexp(al_sym("-"), sexp(al_sym("+"), al_sym("k"), al_sym("q")), al_sym("lz")),
          int64_t{10}
        ),
        al_sym("elo"),
        sexp(al_sym("load"), al_sym("i64"), al_sym("ep"), int64_t{0}),
        al_sym("ehi"),
        sexp(al_sym("load"), al_sym("i64"), al_sym("ep"), int64_t{8})
      )
    ),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("$x2"),
          al_sym("ae"),
          sexp(al_sym("-"), int64_t{0}, al_sym("q")),
          al_sym("k"),
          sexp(
            al_sym("+"),
            sexp(al_sym("$x19"), al_sym("ae"), int64_t{1217359}, int64_t{19}),
            int64_t{1}
          )
        ),
        sexp(
          al_sym("ep"),
          al_sym("ptr"),
          sexp(
            al_sym("i64->ptr"),
            sexp(
              al_sym("+"),
              sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_w1n_ryu_hot_inv")),
              sexp(al_sym("shl"), al_sym("ae"), int64_t{4})
            )
          )
        )
      ),
      sexp(
        al_sym("$x10"),
        al_sym("exp2_base"),
        sexp(
          al_sym("-"),
          sexp(al_sym("-"), sexp(al_sym("-"), int64_t{11}, al_sym("lz")), al_sym("ae")),
          al_sym("k")
        ),
        al_sym("elo"),
        sexp(al_sym("load"), al_sym("i64"), al_sym("ep"), int64_t{0}),
        al_sym("ehi"),
        sexp(al_sym("load"), al_sym("i64"), al_sym("ep"), int64_t{8})
      )
    )
  ), sexp(al_sym("routine"), "rt_el_scan", sexp(sexp(al_sym("s"), al_sym("val"))), al_sym("i64"), sexp(
    al_sym("let*"),
    sexp(
      sexp(
        al_sym("$x2"),
        al_sym("os"),
        sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("s")), int64_t{2}),
        al_sym("slen"),
        sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("os")), int64_t{8})
      ),
      sexp(
        al_sym("sp"),
        al_sym("ptr"),
        sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("os"), int64_t{16}))
      ),
      sexp(al_sym("$x2"), al_sym("i"), int64_t{0}, al_sym("neg"), int64_t{0})
    ),
    sexp(
      al_sym("while"),
      sexp(al_sym("<"), al_sym("i"), al_sym("slen")),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("c"),
          sexp(
            al_sym("zext"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i8"), al_sym("sp"), al_sym("i"))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("=="), al_sym("c"), int64_t{32}),
            sexp(al_sym("=="), al_sym("c"), int64_t{10}),
            sexp(al_sym("=="), al_sym("c"), int64_t{9}),
            sexp(al_sym("=="), al_sym("c"), int64_t{13})
          ),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1})),
          sexp(al_sym("break"))
        )
      )
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym(">="), al_sym("i"), al_sym("slen")),
      sexp(al_sym("ret"), int64_t{-1})
    ),
    sexp(
      al_sym("$x9"),
      sexp(
        al_sym("c0"),
        sexp(
          al_sym("zext"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i8"), al_sym("sp"), al_sym("i"))
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("c0"), int64_t{45}),
        sexp(
          al_sym("progn"),
          sexp(al_sym("set!"), al_sym("neg"), int64_t{1}),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("c0"), int64_t{43}),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
        )
      )
    ),
    sexp(
      al_sym("$x9"),
      sexp(
        al_sym("w"),
        int64_t{0},
        al_sym("nd"),
        int64_t{0},
        al_sym("exp_adj"),
        int64_t{0},
        al_sym("trunc_f"),
        int64_t{0}
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("i"), al_sym("slen")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("d"),
              al_sym("i64"),
              sexp(
                al_sym("-"),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i8"), al_sym("sp"), al_sym("i"))
                ),
                int64_t{48}
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<"), al_sym("d"), int64_t{0}),
              sexp(al_sym(">"), al_sym("d"), int64_t{9})
            ),
            sexp(al_sym("break"))
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("!="), al_sym("nd"), int64_t{0}),
              sexp(al_sym("!="), al_sym("d"), int64_t{0})
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("nd"), int64_t{19}),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("set!"),
                  al_sym("w"),
                  sexp(al_sym("$x22"), al_sym("w"), int64_t{10}, al_sym("d"))
                ),
                sexp(al_sym("set!"), al_sym("nd"), sexp(al_sym("+"), al_sym("nd"), int64_t{1}))
              ),
              sexp(
                al_sym("progn"),
                sexp(al_sym("$x23"), al_sym("exp_adj"), int64_t{1}),
                sexp(
                  al_sym("$x15"),
                  sexp(al_sym("!="), al_sym("d"), int64_t{0}),
                  al_sym("trunc_f"),
                  int64_t{1}
                )
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
        )
      ),
      sexp(
        al_sym("$x11"),
        sexp(
          al_sym("and"),
          sexp(al_sym("<"), al_sym("i"), al_sym("slen")),
          sexp(
            al_sym("=="),
            sexp(
              al_sym("zext"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i8"), al_sym("sp"), al_sym("i"))
            ),
            int64_t{46}
          )
        ),
        sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1})),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("i"), al_sym("slen")),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("d"),
                al_sym("i64"),
                sexp(
                  al_sym("-"),
                  sexp(
                    al_sym("zext"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i8"), al_sym("sp"), al_sym("i"))
                  ),
                  int64_t{48}
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("<"), al_sym("d"), int64_t{0}),
                sexp(al_sym(">"), al_sym("d"), int64_t{9})
              ),
              sexp(al_sym("break"))
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("!="), al_sym("nd"), int64_t{0}),
                sexp(al_sym("!="), al_sym("d"), int64_t{0})
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("<"), al_sym("nd"), int64_t{19}),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("set!"),
                    al_sym("w"),
                    sexp(al_sym("$x22"), al_sym("w"), int64_t{10}, al_sym("d"))
                  ),
                  sexp(al_sym("set!"), al_sym("nd"), sexp(al_sym("+"), al_sym("nd"), int64_t{1})),
                  sexp(al_sym("$x24"), al_sym("exp_adj"), int64_t{1})
                ),
                sexp(
                  al_sym("$x15"),
                  sexp(al_sym("!="), al_sym("d"), int64_t{0}),
                  al_sym("trunc_f"),
                  int64_t{1}
                )
              ),
              sexp(al_sym("$x24"), al_sym("exp_adj"), int64_t{1})
            ),
            sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
          )
        )
      ),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("e_val"),
          sexp(
            al_sym("call"),
            "rt_w1n_scan_dec_exp",
            sexp(al_sym("+"), al_sym("os"), int64_t{16}),
            al_sym("slen"),
            al_sym("i")
          )
        ),
        sexp(
          al_sym("$x9"),
          sexp(al_sym("q"), sexp(al_sym("+"), al_sym("exp_adj"), al_sym("e_val"))),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("w"), int64_t{0}),
            sexp(al_sym("ret"), int64_t{-1})
          ),
          sexp(
            al_sym("$x14"),
            sexp(al_sym(">"), al_sym("q"), int64_t{308}),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("neg"), int64_t{0}),
              sexp(al_sym("xor"), int64_t{9218868437227405312LL}, int64_t{-9223372036854775807LL-1}),
              int64_t{9218868437227405312LL}
            )
          ),
          sexp(
            al_sym("$x14"),
            sexp(al_sym("<"), al_sym("q"), int64_t{-342}),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("neg"), int64_t{0}),
              int64_t{-9223372036854775807LL-1},
              int64_t{0}
            )
          ),
          sexp(
            al_sym("$x9"),
            sexp(al_sym("res"), sexp(al_sym("call"), "rt_el_core", al_sym("w"), al_sym("q"))),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("res"), int64_t{-1}),
              sexp(al_sym("ret"), int64_t{-1})
            ),
            sexp(
              al_sym("$x12"),
              al_sym("trunc_f"),
              sexp(
                al_sym("$x9"),
                sexp(
                  al_sym("res2"),
                  sexp(
                    al_sym("call"),
                    "rt_el_core",
                    sexp(al_sym("+"), al_sym("w"), int64_t{1}),
                    al_sym("q")
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("!="), al_sym("res"), al_sym("res2")),
                  sexp(al_sym("ret"), int64_t{-1})
                )
              )
            ),
            sexp(
              al_sym("$x15"),
              sexp(al_sym("!="), al_sym("neg"), int64_t{0}),
              al_sym("res"),
              sexp(al_sym("xor"), al_sym("res"), int64_t{-9223372036854775807LL-1})
            ),
            sexp(al_sym("ret"), al_sym("res"))
          )
        )
      )
    )
  )), sexp(
    al_sym("routine"),
    "rt_big_bitlen",
    sexp(sexp(al_sym("x"), al_sym("val"))),
    al_sym("i64"),
    sexp(
      al_sym("$x8"),
      sexp(
        al_sym("w"),
        sexp(al_sym("val->i64"), al_sym("x")),
        al_sym("tg"),
        sexp(al_sym("and"), al_sym("w"), int64_t{7})
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("tg"), int64_t{0}),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("v"), al_sym("i64"), sexp(al_sym("sar"), al_sym("w"), int64_t{3}))),
          sexp(
            al_sym("if"),
            sexp(al_sym("<="), al_sym("v"), int64_t{0}),
            sexp(al_sym("ret"), int64_t{0})
          ),
          sexp(al_sym("ret"), sexp(al_sym("-"), int64_t{64}, sexp(al_sym("clz"), al_sym("v"))))
        )
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("$x2"),
            al_sym("obj"),
            sexp(al_sym("-"), al_sym("w"), int64_t{6}),
            al_sym("nl"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("obj")),
              int64_t{16}
            )
          ),
          sexp(
            al_sym("lp"),
            al_sym("ptr"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("obj"), int64_t{24}))
          )
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym(">"), al_sym("nl"), int64_t{0}),
          sexp(
            al_sym("$x9"),
            sexp(
              al_sym("top"),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i32"),
                  al_sym("lp"),
                  sexp(al_sym("*"), sexp(al_sym("-"), al_sym("nl"), int64_t{1}), int64_t{4})
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("top"), int64_t{0}),
              sexp(
                al_sym("ret"),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("shl"), sexp(al_sym("-"), al_sym("nl"), int64_t{1}), int64_t{5}),
                  sexp(al_sym("-"), int64_t{64}, sexp(al_sym("clz"), al_sym("top")))
                )
              ),
              sexp(al_sym("set!"), al_sym("nl"), sexp(al_sym("-"), al_sym("nl"), int64_t{1}))
            )
          )
        ),
        sexp(al_sym("ret"), int64_t{0})
      )
    )
  ), sexp(
    al_sym("routine"),
    "rt_big_shl",
    sexp(sexp(al_sym("x"), al_sym("val")), sexp(al_sym("shift"), al_sym("i64"))),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("or"),
        sexp(al_sym("<="), al_sym("shift"), int64_t{0}),
        sexp(al_sym("=="), sexp(al_sym("val->i64"), al_sym("x")), int64_t{0})
      ),
      sexp(al_sym("ret"), al_sym("x"))
    ),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(al_sym("bx"), al_sym("val"), sexp(al_sym("call"), "rt_to_big", al_sym("x"))),
        sexp(
          al_sym("$x2"),
          al_sym("ob0"),
          sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("bx")), int64_t{6}),
          al_sym("nx"),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("ob0")),
            int64_t{16}
          ),
          al_sym("sx"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ob0")), int64_t{8}),
          al_sym("ws"),
          sexp(al_sym("shr"), al_sym("shift"), int64_t{5}),
          al_sym("bs"),
          sexp(al_sym("and"), al_sym("shift"), int64_t{31}),
          al_sym("out_n"),
          sexp(al_sym("+"), al_sym("nx"), sexp(al_sym("+"), al_sym("ws"), int64_t{1}))
        ),
        sexp(
          al_sym("out"),
          al_sym("val"),
          sexp(al_sym("call"), "rt_alloc_big", al_sym("out_n"), al_sym("sx"))
        ),
        sexp(
          al_sym("lx"),
          al_sym("ptr"),
          sexp(
            al_sym("i64->ptr"),
            sexp(
              al_sym("+"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("bx")), int64_t{6}),
              int64_t{24}
            )
          )
        ),
        sexp(
          al_sym("lo"),
          al_sym("ptr"),
          sexp(
            al_sym("i64->ptr"),
            sexp(
              al_sym("+"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{6}),
              int64_t{24}
            )
          )
        ),
        sexp(al_sym("$x2"), al_sym("i"), int64_t{0}, al_sym("carry"), int64_t{0})
      ),
      sexp(
        al_sym("$x13"),
        al_sym("bs"),
        sexp(
          al_sym("while"),
          sexp(al_sym("u<"), al_sym("i"), al_sym("nx")),
          sexp(
            al_sym("store"),
            al_sym("i32"),
            al_sym("lo"),
            sexp(al_sym("*"), sexp(al_sym("+"), al_sym("i"), al_sym("ws")), int64_t{4}),
            sexp(
              al_sym("load"),
              al_sym("i32"),
              al_sym("lx"),
              sexp(al_sym("*"), al_sym("i"), int64_t{4})
            )
          ),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
        ),
        sexp(
          al_sym("progn"),
          sexp(
            al_sym("while"),
            sexp(al_sym("u<"), al_sym("i"), al_sym("nx")),
            sexp(
              al_sym("$x8"),
              sexp(
                al_sym("v"),
                sexp(al_sym("$x29"), al_sym("lx"), sexp(al_sym("*"), al_sym("i"), int64_t{4})),
                al_sym("nv"),
                sexp(al_sym("$x28"), al_sym("v"), al_sym("bs"), al_sym("carry"))
              ),
              sexp(
                al_sym("store"),
                al_sym("i32"),
                al_sym("lo"),
                sexp(al_sym("*"), sexp(al_sym("+"), al_sym("i"), al_sym("ws")), int64_t{4}),
                sexp(al_sym("trunc"), al_sym("i32"), al_sym("nv"))
              ),
              sexp(
                al_sym("set!"),
                al_sym("carry"),
                sexp(al_sym("shr"), al_sym("v"), sexp(al_sym("-"), int64_t{32}, al_sym("bs")))
              ),
              sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
            )
          ),
          sexp(
            al_sym("store"),
            al_sym("i32"),
            al_sym("lo"),
            sexp(al_sym("*"), sexp(al_sym("+"), al_sym("nx"), al_sym("ws")), int64_t{4}),
            sexp(al_sym("trunc"), al_sym("i32"), al_sym("carry"))
          )
        )
      ),
      sexp(al_sym("tailcall"), "rt_big_norm", al_sym("out"))
    )
  ));
}

/// Compact float, vector reduction, BLAS, and diet routines (part 5).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_grpc_5() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_big_pow",
      sexp(sexp(al_sym("$x7"), al_sym("base"), al_sym("exp"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("acc"), al_sym("val"), sexp(al_sym("i64->val"), int64_t{8})),
          sexp(
            al_sym("b"),
            al_sym("val"),
            sexp(al_sym("i64->val"), sexp(al_sym("shl"), al_sym("base"), int64_t{3}))
          ),
          sexp(al_sym("n"), al_sym("i64"), al_sym("exp"))
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym(">"), al_sym("n"), int64_t{0}),
          sexp(al_sym("call-void"), "rt_w1n_sb_charge", int64_t{1}),
          sexp(
            al_sym("$x15"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("n"), int64_t{1}), int64_t{0}),
            al_sym("acc"),
            sexp(al_sym("call"), "rt_mul2", al_sym("acc"), al_sym("b"))
          ),
          sexp(al_sym("set!"), al_sym("n"), sexp(al_sym("shr"), al_sym("n"), int64_t{1})),
          sexp(
            al_sym("$x15"),
            sexp(al_sym(">"), al_sym("n"), int64_t{0}),
            al_sym("b"),
            sexp(al_sym("call"), "rt_mul2", al_sym("b"), al_sym("b"))
          )
        ),
        sexp(al_sym("ret"), al_sym("acc"))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_el_core_cold",
      int64_t{8},
      nullptr,
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("k"),
            al_sym("i64"),
            sexp(
              al_sym("+"),
              sexp(al_sym("$x19"), al_sym("q"), int64_t{1217359}, int64_t{19}),
              int64_t{1}
            )
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("exp2_base"),
          sexp(
            al_sym("+"),
            sexp(al_sym("-"), sexp(al_sym("+"), al_sym("k"), al_sym("q")), al_sym("lz")),
            int64_t{10}
          )
        ),
        sexp(
          al_sym("let-mv"),
          sexp(sexp(al_sym("rlo"), al_sym("i64")), sexp(al_sym("rhi"), al_sym("i64"))),
          sexp(al_sym("call"), "rt_w1n_ryu_ent_cold", al_sym("q"), int64_t{0}),
          sexp(al_sym("$x10"), al_sym("elo"), al_sym("rlo"), al_sym("ehi"), al_sym("rhi"))
        )
      ),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("ae"),
          sexp(al_sym("-"), int64_t{0}, al_sym("q")),
          al_sym("k"),
          sexp(
            al_sym("+"),
            sexp(al_sym("$x19"), al_sym("ae"), int64_t{1217359}, int64_t{19}),
            int64_t{1}
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("exp2_base"),
          sexp(
            al_sym("-"),
            sexp(al_sym("-"), sexp(al_sym("-"), int64_t{11}, al_sym("lz")), al_sym("ae")),
            al_sym("k")
          )
        ),
        sexp(
          al_sym("let-mv"),
          sexp(sexp(al_sym("rlo"), al_sym("i64")), sexp(al_sym("rhi"), al_sym("i64"))),
          sexp(al_sym("call"), "rt_w1n_ryu_ent_cold", al_sym("ae"), int64_t{1}),
          sexp(al_sym("$x10"), al_sym("elo"), al_sym("rlo"), al_sym("ehi"), al_sym("rhi"))
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_f64_ldexp",
      sexp(sexp(al_sym("x_in"), al_sym("f64")), sexp(al_sym("k_in"), al_sym("i64"))),
      al_sym("f64"),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("x"), al_sym("f64"), al_sym("x_in")),
          sexp(al_sym("k"), al_sym("i64"), al_sym("k_in")),
          sexp(
            al_sym("two64"),
            al_sym("f64"),
            sexp(al_sym("bits->f64"), int64_t{4895412794951729152LL})
          ),
          sexp(
            al_sym("two"),
            al_sym("f64"),
            sexp(al_sym("bits->f64"), int64_t{4611686018427387904LL})
          )
        ),
        sexp(
          al_sym("$x1"),
          int64_t{80},
          sexp(
            sexp(al_sym(">="), int64_t{64}, al_sym("fdiv"), al_sym("two64"), al_sym("-")),
            sexp(al_sym(">="), int64_t{1}, al_sym("fdiv"), al_sym("two"), al_sym("-"))
          )
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<="), al_sym("k"), int64_t{-64}),
          sexp(al_sym("set!"), al_sym("x"), sexp(al_sym("fmul"), al_sym("x"), al_sym("two64"))),
          sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{64}))
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<="), al_sym("k"), int64_t{-1}),
          sexp(al_sym("set!"), al_sym("x"), sexp(al_sym("fmul"), al_sym("x"), al_sym("two"))),
          sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
        ),
        sexp(al_sym("ret"), al_sym("x"))
      )
    )
  );
}

/// Compact float, vector reduction, BLAS, and diet routines (part 6).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_grpc_6() {
  return sexp(sexp(al_sym("routine"), "rt_f64_parse_exact", sexp(sexp(al_sym("s"), al_sym("val"))), al_sym("->"), sexp(al_sym("val")), sexp(al_sym("let*"), sexp(
    sexp(
      al_sym("$x2"),
      al_sym("os0"),
      sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("s")), int64_t{2}),
      al_sym("slen"),
      sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("os0")), int64_t{8})
    ),
    sexp(
      al_sym("sp0"),
      al_sym("ptr"),
      sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("os0"), int64_t{16}))
    ),
    sexp(al_sym("$x2"), al_sym("i"), int64_t{0}, al_sym("neg"), int64_t{0})
  ), sexp(
    al_sym("while"),
    sexp(al_sym("<"), al_sym("i"), al_sym("slen")),
    sexp(
      al_sym("$x9"),
      sexp(al_sym("c"), sexp(al_sym("$x5"), al_sym("sp0"), al_sym("i"))),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("=="), al_sym("c"), int64_t{32}),
          sexp(al_sym("=="), al_sym("c"), int64_t{10}),
          sexp(al_sym("=="), al_sym("c"), int64_t{9}),
          sexp(al_sym("=="), al_sym("c"), int64_t{13})
        ),
        sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1})),
        sexp(al_sym("break"))
      )
    )
  ), sexp(
    al_sym("if"),
    sexp(al_sym("<"), al_sym("i"), al_sym("slen")),
    sexp(
      al_sym("$x9"),
      sexp(al_sym("c0"), sexp(al_sym("$x5"), al_sym("sp0"), al_sym("i"))),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("c0"), int64_t{45}),
        sexp(
          al_sym("progn"),
          sexp(al_sym("set!"), al_sym("neg"), int64_t{1}),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("c0"), int64_t{43}),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
        )
      )
    )
  ), sexp(al_sym("$x9"), sexp(
    al_sym("sig"),
    int64_t{0},
    al_sym("frac_len"),
    int64_t{0},
    al_sym("saw_nz"),
    int64_t{0},
    al_sym("saw_digit"),
    int64_t{0},
    al_sym("sticky_800"),
    int64_t{0},
    al_sym("j"),
    al_sym("i")
  ), sexp(
    al_sym("while"),
    sexp(al_sym("<"), al_sym("j"), al_sym("slen")),
    sexp(
      al_sym("$x9"),
      sexp(
        al_sym("d"),
        sexp(al_sym("-"), sexp(al_sym("$x5"), al_sym("sp0"), al_sym("j")), int64_t{48})
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("<"), al_sym("d"), int64_t{0}),
          sexp(al_sym(">"), al_sym("d"), int64_t{9})
        ),
        sexp(al_sym("break"))
      ),
      sexp(al_sym("set!"), al_sym("saw_digit"), int64_t{1}),
      sexp(
        al_sym("$x11"),
        sexp(
          al_sym("or"),
          sexp(al_sym("!="), al_sym("saw_nz"), int64_t{0}),
          sexp(al_sym("!="), al_sym("d"), int64_t{0})
        ),
        sexp(al_sym("set!"), al_sym("saw_nz"), int64_t{1}),
        sexp(
          al_sym("if"),
          sexp(al_sym(">="), al_sym("sig"), int64_t{800}),
          sexp(
            al_sym("$x15"),
            sexp(al_sym("!="), al_sym("d"), int64_t{0}),
            al_sym("sticky_800"),
            int64_t{1}
          )
        ),
        sexp(al_sym("set!"), al_sym("sig"), sexp(al_sym("+"), al_sym("sig"), int64_t{1}))
      ),
      sexp(al_sym("set!"), al_sym("j"), sexp(al_sym("+"), al_sym("j"), int64_t{1}))
    )
  ), sexp(
    al_sym("$x11"),
    sexp(
      al_sym("and"),
      sexp(al_sym("<"), al_sym("j"), al_sym("slen")),
      sexp(al_sym("=="), sexp(al_sym("$x5"), al_sym("sp0"), al_sym("j")), int64_t{46})
    ),
    sexp(al_sym("set!"), al_sym("j"), sexp(al_sym("+"), al_sym("j"), int64_t{1})),
    sexp(
      al_sym("while"),
      sexp(al_sym("<"), al_sym("j"), al_sym("slen")),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("d"),
          sexp(al_sym("-"), sexp(al_sym("$x5"), al_sym("sp0"), al_sym("j")), int64_t{48})
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("<"), al_sym("d"), int64_t{0}),
            sexp(al_sym(">"), al_sym("d"), int64_t{9})
          ),
          sexp(al_sym("break"))
        ),
        sexp(al_sym("set!"), al_sym("saw_digit"), int64_t{1}),
        sexp(al_sym("$x23"), al_sym("frac_len"), int64_t{1}),
        sexp(
          al_sym("$x11"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), al_sym("saw_nz"), int64_t{0}),
            sexp(al_sym("!="), al_sym("d"), int64_t{0})
          ),
          sexp(al_sym("set!"), al_sym("saw_nz"), int64_t{1}),
          sexp(
            al_sym("if"),
            sexp(al_sym(">="), al_sym("sig"), int64_t{800}),
            sexp(
              al_sym("$x15"),
              sexp(al_sym("!="), al_sym("d"), int64_t{0}),
              al_sym("sticky_800"),
              int64_t{1}
            )
          ),
          sexp(al_sym("set!"), al_sym("sig"), sexp(al_sym("+"), al_sym("sig"), int64_t{1}))
        ),
        sexp(al_sym("set!"), al_sym("j"), sexp(al_sym("+"), al_sym("j"), int64_t{1}))
      )
    )
  ), sexp(al_sym("$x9"), sexp(
    al_sym("e_val"),
    sexp(
      al_sym("call"),
      "rt_w1n_scan_dec_exp",
      sexp(al_sym("+"), al_sym("os0"), int64_t{16}),
      al_sym("slen"),
      al_sym("j")
    )
  ), sexp(
    al_sym("$x13"),
    al_sym("saw_nz"),
    sexp(
      al_sym("$x9"),
      sexp(
        al_sym("z_neg"),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym("!="), al_sym("neg"), int64_t{0}),
            sexp(al_sym("!="), al_sym("saw_digit"), int64_t{0})
          ),
          int64_t{1},
          int64_t{0}
        )
      ),
      sexp(
        al_sym("$x27"),
        sexp(
          al_sym("bits->f64"),
          sexp(al_sym("$x12"), al_sym("z_neg"), int64_t{-9223372036854775807LL-1}, int64_t{0})
        )
      )
    )
  ), sexp(al_sym("$x8"), sexp(
    al_sym("keep_sig"),
    sexp(
      al_sym("if"),
      sexp(al_sym(">"), al_sym("sig"), int64_t{800}),
      int64_t{801},
      al_sym("sig")
    ),
    al_sym("e"),
    sexp(al_sym("-"), al_sym("e_val"), al_sym("frac_len")),
    al_sym("e_adj"),
    sexp(
      al_sym("if"),
      sexp(al_sym(">"), al_sym("sig"), int64_t{800}),
      sexp(al_sym("+"), al_sym("e"), sexp(al_sym("-"), al_sym("sig"), int64_t{801})),
      al_sym("e")
    )
  ), sexp(
    al_sym("$x16"),
    sexp(
      al_sym(">="),
      sexp(al_sym("+"), sexp(al_sym("-"), al_sym("keep_sig"), int64_t{1}), al_sym("e_adj")),
      int64_t{309}
    ),
    "rt_f64_box",
    sexp(
      al_sym("bits->f64"),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), al_sym("neg"), int64_t{0}),
        sexp(al_sym("xor"), int64_t{9218868437227405312LL}, int64_t{-9223372036854775807LL-1}),
        int64_t{9218868437227405312LL}
      )
    )
  ), sexp(
    al_sym("$x16"),
    sexp(
      al_sym("<="),
      sexp(al_sym("+"), al_sym("keep_sig"), al_sym("e_adj")),
      int64_t{-326}
    ),
    "rt_f64_box",
    sexp(
      al_sym("bits->f64"),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), al_sym("neg"), int64_t{0}),
        int64_t{-9223372036854775807LL-1},
        int64_t{0}
      )
    )
  ), sexp(
    al_sym("let*"),
    sexp(
      sexp(
        al_sym("digbuf"),
        al_sym("val"),
        sexp(al_sym("call"), "rt_str_alloc", al_sym("keep_sig"))
      ),
      sexp(
        al_sym("sp"),
        al_sym("ptr"),
        sexp(
          al_sym("i64->ptr"),
          sexp(
            al_sym("+"),
            sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("s")), int64_t{2}),
            int64_t{16}
          )
        )
      ),
      sexp(
        al_sym("dp"),
        al_sym("ptr"),
        sexp(
          al_sym("i64->ptr"),
          sexp(
            al_sym("+"),
            sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("digbuf")), int64_t{2}),
            int64_t{16}
          )
        )
      ),
      sexp(
        al_sym("$x2"),
        al_sym("k"),
        al_sym("i"),
        al_sym("wp"),
        int64_t{0},
        al_sym("nz2"),
        int64_t{0},
        al_sym("max_fill"),
        sexp(
          al_sym("if"),
          sexp(al_sym(">"), al_sym("sig"), int64_t{800}),
          int64_t{800},
          al_sym("sig")
        )
      )
    ),
    sexp(
      al_sym("while"),
      sexp(
        al_sym("and"),
        sexp(al_sym("<"), al_sym("k"), al_sym("slen")),
        sexp(al_sym("<"), al_sym("wp"), al_sym("max_fill"))
      ),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("d"),
          sexp(al_sym("-"), sexp(al_sym("$x5"), al_sym("sp"), al_sym("k")), int64_t{48})
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("<"), al_sym("d"), int64_t{0}),
            sexp(al_sym(">"), al_sym("d"), int64_t{9})
          ),
          sexp(al_sym("break"))
        ),
        sexp(
          al_sym("$x11"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), al_sym("nz2"), int64_t{0}),
            sexp(al_sym("!="), al_sym("d"), int64_t{0})
          ),
          sexp(al_sym("set!"), al_sym("nz2"), int64_t{1}),
          sexp(
            al_sym("$x4"),
            al_sym("dp"),
            al_sym("wp"),
            sexp(al_sym("+"), al_sym("d"), int64_t{48})
          ),
          sexp(al_sym("set!"), al_sym("wp"), sexp(al_sym("+"), al_sym("wp"), int64_t{1}))
        ),
        sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
      )
    ),
    sexp(
      al_sym("$x11"),
      sexp(
        al_sym("and"),
        sexp(al_sym("<"), al_sym("k"), al_sym("slen")),
        sexp(al_sym("=="), sexp(al_sym("$x5"), al_sym("sp"), al_sym("k")), int64_t{46}),
        sexp(al_sym("<"), al_sym("wp"), al_sym("max_fill"))
      ),
      sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1})),
      sexp(
        al_sym("while"),
        sexp(
          al_sym("and"),
          sexp(al_sym("<"), al_sym("k"), al_sym("slen")),
          sexp(al_sym("<"), al_sym("wp"), al_sym("max_fill"))
        ),
        sexp(
          al_sym("$x9"),
          sexp(
            al_sym("d"),
            sexp(al_sym("-"), sexp(al_sym("$x5"), al_sym("sp"), al_sym("k")), int64_t{48})
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<"), al_sym("d"), int64_t{0}),
              sexp(al_sym(">"), al_sym("d"), int64_t{9})
            ),
            sexp(al_sym("break"))
          ),
          sexp(
            al_sym("$x11"),
            sexp(
              al_sym("or"),
              sexp(al_sym("!="), al_sym("nz2"), int64_t{0}),
              sexp(al_sym("!="), al_sym("d"), int64_t{0})
            ),
            sexp(al_sym("set!"), al_sym("nz2"), int64_t{1}),
            sexp(
              al_sym("$x4"),
              al_sym("dp"),
              al_sym("wp"),
              sexp(al_sym("+"), al_sym("d"), int64_t{48})
            ),
            sexp(al_sym("set!"), al_sym("wp"), sexp(al_sym("+"), al_sym("wp"), int64_t{1}))
          ),
          sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
        )
      )
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym(">"), al_sym("sig"), int64_t{800}),
      sexp(
        al_sym("$x4"),
        al_sym("dp"),
        int64_t{800},
        sexp(al_sym("$x12"), al_sym("sticky_800"), int64_t{49}, int64_t{48})
      )
    ),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("dval"),
          al_sym("val"),
          sexp(al_sym("call"), "rt_b_string_to_number", al_sym("digbuf"))
        ),
        sexp(al_sym("num"), al_sym("val"), al_sym("dval")),
        sexp(al_sym("den"), al_sym("val"), sexp(al_sym("i64->val"), int64_t{8}))
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym(">="), al_sym("e_adj"), int64_t{0}),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("p10"),
              al_sym("val"),
              sexp(al_sym("call"), "rt_big_pow", int64_t{10}, al_sym("e_adj"))
            )
          ),
          sexp(
            al_sym("set!"),
            al_sym("num"),
            sexp(al_sym("call"), "rt_mul2", al_sym("dval"), al_sym("p10"))
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("den"),
          sexp(
            al_sym("call"),
            "rt_big_pow",
            int64_t{10},
            sexp(al_sym("-"), int64_t{0}, al_sym("e_adj"))
          )
        )
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("$x2"),
            al_sym("bl_n"),
            sexp(al_sym("call"), "rt_big_bitlen", al_sym("num")),
            al_sym("bl_d"),
            sexp(al_sym("call"), "rt_big_bitlen", al_sym("den")),
            al_sym("k0"),
            sexp(al_sym("-"), int64_t{52}, sexp(al_sym("-"), al_sym("bl_n"), al_sym("bl_d")))
          ),
          sexp(al_sym("nn"), al_sym("val"), al_sym("num")),
          sexp(al_sym("dd"), al_sym("val"), al_sym("den"))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym(">="), al_sym("k0"), int64_t{0}),
          sexp(
            al_sym("$x10"),
            al_sym("nn"),
            sexp(al_sym("call"), "rt_big_shl", al_sym("num"), al_sym("k0")),
            al_sym("dd"),
            sexp(
              al_sym("call"),
              "rt_big_shl",
              al_sym("den"),
              sexp(al_sym("-"), int64_t{0}, al_sym("k0"))
            )
          )
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("$x2"),
              al_sym("k1"),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("<"),
                  sexp(
                    al_sym("call"),
                    "rt_cmp",
                    al_sym("nn"),
                    sexp(al_sym("call"), "rt_big_shl", al_sym("dd"), int64_t{52})
                  ),
                  int64_t{0}
                ),
                sexp(al_sym("+"), al_sym("k0"), int64_t{1}),
                al_sym("k0")
              ),
              al_sym("kf"),
              sexp(
                al_sym("if"),
                sexp(al_sym(">"), al_sym("k1"), int64_t{1074}),
                int64_t{1074},
                al_sym("k1")
              )
            ),
            sexp(al_sym("nn2"), al_sym("val"), al_sym("num")),
            sexp(al_sym("dd2"), al_sym("val"), al_sym("den"))
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym(">="), al_sym("kf"), int64_t{0}),
            sexp(
              al_sym("$x10"),
              al_sym("nn2"),
              sexp(al_sym("call"), "rt_big_shl", al_sym("num"), al_sym("kf")),
              al_sym("dd2"),
              sexp(
                al_sym("call"),
                "rt_big_shl",
                al_sym("den"),
                sexp(al_sym("-"), int64_t{0}, al_sym("kf"))
              )
            )
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("$x2"),
                al_sym("bl2_n"),
                sexp(al_sym("call"), "rt_big_bitlen", al_sym("nn2")),
                al_sym("bl2_d"),
                sexp(al_sym("call"), "rt_big_bitlen", al_sym("dd2")),
                al_sym("nb"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym(">"), al_sym("bl2_n"), al_sym("bl2_d")),
                  sexp(al_sym("-"), al_sym("bl2_n"), al_sym("bl2_d")),
                  int64_t{0}
                )
              ),
              sexp(
                al_sym("d_sh"),
                al_sym("val"),
                sexp(al_sym("call"), "rt_big_shl", al_sym("dd2"), al_sym("nb"))
              ),
              sexp(al_sym("r"), al_sym("val"), al_sym("nn2")),
              sexp(al_sym("$x2"), al_sym("qi"), int64_t{0}, al_sym("bi"), al_sym("nb"))
            ),
            sexp(
              al_sym("while"),
              sexp(al_sym(">="), al_sym("bi"), int64_t{0}),
              sexp(al_sym("set!"), al_sym("qi"), sexp(al_sym("shl"), al_sym("qi"), int64_t{1})),
              sexp(
                al_sym("$x11"),
                sexp(
                  al_sym(">="),
                  sexp(al_sym("call"), "rt_cmp", al_sym("r"), al_sym("d_sh")),
                  int64_t{0}
                ),
                sexp(
                  al_sym("$x10"),
                  al_sym("r"),
                  sexp(al_sym("call"), "rt_sub2", al_sym("r"), al_sym("d_sh")),
                  al_sym("qi"),
                  sexp(al_sym("or"), al_sym("qi"), int64_t{1})
                )
              ),
              sexp(
                al_sym("$x15"),
                sexp(al_sym(">"), al_sym("bi"), int64_t{0}),
                al_sym("r"),
                sexp(al_sym("call"), "rt_add2", al_sym("r"), al_sym("r"))
              ),
              sexp(al_sym("$x24"), al_sym("bi"), int64_t{1})
            ),
            sexp(
              al_sym("$x9"),
              sexp(
                al_sym("c"),
                sexp(
                  al_sym("call"),
                  "rt_cmp",
                  sexp(al_sym("call"), "rt_add2", al_sym("r"), al_sym("r")),
                  al_sym("d_sh")
                )
              ),
              sexp(
                al_sym("$x15"),
                sexp(
                  al_sym("or"),
                  sexp(al_sym(">"), al_sym("c"), int64_t{0}),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("=="), al_sym("c"), int64_t{0}),
                    sexp(al_sym("!="), sexp(al_sym("and"), al_sym("qi"), int64_t{1}), int64_t{0})
                  )
                ),
                al_sym("qi"),
                sexp(al_sym("+"), al_sym("qi"), int64_t{1})
              )
            ),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(
                  al_sym("bl_q"),
                  al_sym("i64"),
                  sexp(al_sym("-"), int64_t{64}, sexp(al_sym("clz"), al_sym("qi")))
                ),
                sexp(
                  al_sym("res"),
                  al_sym("f64"),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym(">"), sexp(al_sym("-"), al_sym("bl_q"), al_sym("kf")), int64_t{1024}),
                    sexp(al_sym("bits->f64"), int64_t{9218868437227405312LL}),
                    sexp(
                      al_sym("call"),
                      "rt_f64_ldexp",
                      sexp(al_sym("i64->f64"), al_sym("qi")),
                      al_sym("kf")
                    )
                  )
                ),
                sexp(al_sym("rbits"), al_sym("i64"), sexp(al_sym("f64->bits"), al_sym("res")))
              ),
              sexp(
                al_sym("$x15"),
                sexp(al_sym("!="), al_sym("neg"), int64_t{0}),
                al_sym("rbits"),
                sexp(al_sym("xor"), al_sym("rbits"), int64_t{-9223372036854775807LL-1})
              ),
              sexp(al_sym("$x27"), sexp(al_sym("bits->f64"), al_sym("rbits")))
            )
          )
        )
      )
    )
  )))))));
}

/// Compact float, vector reduction, BLAS, and diet routines (part 7).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_grpc_7() {
  return sexp(sexp(al_sym("routine"), "rt_f64_parse_fast_raw", sexp(sexp(al_sym("s"), al_sym("val")), sexp(al_sym("slen"), al_sym("i64"))), al_sym("val"), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("<="), al_sym("slen"), int64_t{0}),
      sexp(al_sym(">"), al_sym("slen"), int64_t{32})
    ),
    sexp(al_sym("tailcall"), "rt_w1n_f64_parse_general", al_sym("s"), al_sym("slen"))
  ), sexp(al_sym("let*"), sexp(
    sexp(
      al_sym("p"),
      al_sym("ptr"),
      sexp(
        al_sym("i64->ptr"),
        sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("s")), int64_t{14})
      )
    ),
    sexp(
      al_sym("$x2"),
      al_sym("first"),
      sexp(
        al_sym("zext"),
        al_sym("i64"),
        sexp(al_sym("load"), al_sym("i8"), al_sym("p"), int64_t{0})
      ),
      al_sym("is_d0"),
      sexp(
        al_sym("select"),
        sexp(al_sym("u<"), sexp(al_sym("-"), al_sym("first"), int64_t{48}), int64_t{10}),
        int64_t{1},
        int64_t{0}
      )
    )
  ), sexp(al_sym("if"), sexp(
    al_sym("or"),
    sexp(al_sym("!="), al_sym("is_d0"), int64_t{0}),
    sexp(al_sym("=="), al_sym("first"), int64_t{45}),
    sexp(al_sym("=="), al_sym("first"), int64_t{43})
  ), sexp(al_sym("$x9"), sexp(
    al_sym("i"),
    sexp(
      al_sym("select"),
      sexp(al_sym("!="), al_sym("is_d0"), int64_t{0}),
      int64_t{0},
      int64_t{1}
    ),
    al_sym("w"),
    int64_t{0},
    al_sym("sig"),
    int64_t{0},
    al_sym("saw_digit"),
    int64_t{0},
    al_sym("exp"),
    int64_t{0},
    al_sym("in_frac"),
    int64_t{0}
  ), sexp(
    al_sym("$x11"),
    sexp(al_sym("<"), al_sym("i"), al_sym("slen")),
    sexp(
      al_sym("$x9"),
      sexp(
        al_sym("d0"),
        sexp(
          al_sym("-"),
          sexp(
            al_sym("zext"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i8"), al_sym("p"), al_sym("i"))
          ),
          int64_t{48}
        )
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("and"),
          sexp(al_sym("u<"), al_sym("d0"), int64_t{10}),
          sexp(al_sym("<"), sexp(al_sym("+"), al_sym("i"), int64_t{1}), al_sym("slen")),
          sexp(
            al_sym("=="),
            sexp(
              al_sym("zext"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i8"),
                al_sym("p"),
                sexp(al_sym("+"), al_sym("i"), int64_t{1})
              )
            ),
            int64_t{46}
          )
        ),
        sexp(
          al_sym("progn"),
          sexp(
            al_sym("$x10"),
            al_sym("saw_digit"),
            int64_t{1},
            al_sym("w"),
            al_sym("d0"),
            al_sym("sig"),
            sexp(
              al_sym("select"),
              sexp(al_sym("!="), al_sym("d0"), int64_t{0}),
              int64_t{1},
              int64_t{0}
            )
          ),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{2})),
          sexp(al_sym("set!"), al_sym("in_frac"), int64_t{1})
        ),
        sexp(
          al_sym("progn"),
          sexp(
            al_sym("while"),
            sexp(
              al_sym("and"),
              sexp(al_sym("<"), al_sym("i"), al_sym("slen")),
              sexp(
                al_sym("=="),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i8"), al_sym("p"), al_sym("i"))
                ),
                int64_t{48}
              )
            ),
            sexp(al_sym("set!"), al_sym("saw_digit"), int64_t{1}),
            sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
          ),
          sexp(
            al_sym("while"),
            sexp(
              al_sym("and"),
              sexp(al_sym("<="), sexp(al_sym("+"), al_sym("i"), int64_t{8}), al_sym("slen")),
              sexp(al_sym("<="), al_sym("sig"), int64_t{11})
            ),
            sexp(
              al_sym("$x9"),
              sexp(
                al_sym("v0"),
                sexp(
                  al_sym("xor"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("p"), al_sym("i")),
                  int64_t{3472328296227680304LL}
                )
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("!="),
                  sexp(
                    al_sym("and"),
                    sexp(
                      al_sym("or"),
                      al_sym("v0"),
                      sexp(al_sym("+"), al_sym("v0"), int64_t{434041037028460038LL})
                    ),
                    int64_t{-1085102592571150096LL}
                  ),
                  int64_t{0}
                ),
                sexp(al_sym("break"))
              ),
              sexp(
                al_sym("$x8"),
                sexp(
                  al_sym("v1"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("shr"), sexp(al_sym("*"), al_sym("v0"), int64_t{2561}), int64_t{8}),
                    int64_t{71777214294589695LL}
                  ),
                  al_sym("v2"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("shr"), sexp(al_sym("*"), al_sym("v1"), int64_t{6553601}), int64_t{16}),
                    int64_t{281470681808895LL}
                  ),
                  al_sym("d8"),
                  sexp(
                    al_sym("shr"),
                    sexp(al_sym("*"), al_sym("v2"), int64_t{42949672960001LL}),
                    int64_t{32}
                  )
                ),
                sexp(
                  al_sym("$x10"),
                  al_sym("saw_digit"),
                  int64_t{1},
                  al_sym("w"),
                  sexp(al_sym("$x22"), al_sym("w"), int64_t{100000000}, al_sym("d8"))
                ),
                sexp(al_sym("$x23"), al_sym("sig"), int64_t{8}),
                sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{8}))
              )
            )
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("i"), al_sym("slen")),
            sexp(
              al_sym("$x9"),
              sexp(
                al_sym("d"),
                sexp(
                  al_sym("-"),
                  sexp(
                    al_sym("zext"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i8"), al_sym("p"), al_sym("i"))
                  ),
                  int64_t{48}
                )
              ),
              sexp(al_sym("if"), sexp(al_sym("u>="), al_sym("d"), int64_t{10}), sexp(al_sym("break"))),
              sexp(al_sym("set!"), al_sym("saw_digit"), int64_t{1}),
              sexp(
                al_sym("if"),
                sexp(al_sym(">="), al_sym("sig"), int64_t{19}),
                sexp(al_sym("tailcall"), "rt_w1n_f64_parse_general", al_sym("s"), al_sym("slen"))
              ),
              sexp(
                al_sym("set!"),
                al_sym("w"),
                sexp(al_sym("$x22"), al_sym("w"), int64_t{10}, al_sym("d"))
              ),
              sexp(al_sym("set!"), al_sym("sig"), sexp(al_sym("+"), al_sym("sig"), int64_t{1})),
              sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
            )
          ),
          sexp(
            al_sym("$x11"),
            sexp(
              al_sym("and"),
              sexp(al_sym("<"), al_sym("i"), al_sym("slen")),
              sexp(
                al_sym("=="),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i8"), al_sym("p"), al_sym("i"))
                ),
                int64_t{46}
              )
            ),
            sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1})),
            sexp(al_sym("set!"), al_sym("in_frac"), int64_t{1})
          )
        )
      )
    ),
    sexp(
      al_sym("$x12"),
      al_sym("in_frac"),
      sexp(
        al_sym("$x9"),
        sexp(al_sym("frac_start"), al_sym("i")),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("sig"), int64_t{0}),
          sexp(
            al_sym("while"),
            sexp(
              al_sym("and"),
              sexp(al_sym("<"), al_sym("i"), al_sym("slen")),
              sexp(
                al_sym("=="),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i8"), al_sym("p"), al_sym("i"))
                ),
                int64_t{48}
              )
            ),
            sexp(al_sym("set!"), al_sym("saw_digit"), int64_t{1}),
            sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
          )
        ),
        sexp(
          al_sym("$x9"),
          sexp(al_sym("sig_rem"), sexp(al_sym("-"), int64_t{19}, al_sym("sig"))),
          sexp(
            al_sym("while"),
            sexp(
              al_sym("and"),
              sexp(al_sym("<="), sexp(al_sym("+"), al_sym("i"), int64_t{8}), al_sym("slen")),
              sexp(al_sym(">="), al_sym("sig_rem"), int64_t{8})
            ),
            sexp(
              al_sym("$x9"),
              sexp(
                al_sym("v0"),
                sexp(
                  al_sym("xor"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("p"), al_sym("i")),
                  int64_t{3472328296227680304LL}
                )
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("!="),
                  sexp(
                    al_sym("and"),
                    sexp(
                      al_sym("or"),
                      al_sym("v0"),
                      sexp(al_sym("+"), al_sym("v0"), int64_t{434041037028460038LL})
                    ),
                    int64_t{-1085102592571150096LL}
                  ),
                  int64_t{0}
                ),
                sexp(al_sym("break"))
              ),
              sexp(
                al_sym("$x8"),
                sexp(
                  al_sym("v1"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("shr"), sexp(al_sym("*"), al_sym("v0"), int64_t{2561}), int64_t{8}),
                    int64_t{71777214294589695LL}
                  ),
                  al_sym("v2"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("shr"), sexp(al_sym("*"), al_sym("v1"), int64_t{6553601}), int64_t{16}),
                    int64_t{281470681808895LL}
                  ),
                  al_sym("d8"),
                  sexp(
                    al_sym("shr"),
                    sexp(al_sym("*"), al_sym("v2"), int64_t{42949672960001LL}),
                    int64_t{32}
                  )
                ),
                sexp(
                  al_sym("$x10"),
                  al_sym("saw_digit"),
                  int64_t{1},
                  al_sym("w"),
                  sexp(al_sym("$x22"), al_sym("w"), int64_t{100000000}, al_sym("d8"))
                ),
                sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{8})),
                sexp(al_sym("$x24"), al_sym("sig_rem"), int64_t{8})
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym("<="), sexp(al_sym("+"), al_sym("i"), int64_t{4}), al_sym("slen")),
              sexp(al_sym(">="), al_sym("sig_rem"), int64_t{4})
            ),
            sexp(
              al_sym("$x8"),
              sexp(
                al_sym("ch4"),
                sexp(al_sym("$x29"), al_sym("p"), al_sym("i")),
                al_sym("mask4"),
                int64_t{4042322160LL},
                al_sym("ascii4"),
                int64_t{808464432}
              ),
              sexp(
                al_sym("$x13"),
                sexp(
                  al_sym("or"),
                  sexp(
                    al_sym("xor"),
                    sexp(al_sym("and"), al_sym("ch4"), al_sym("mask4")),
                    al_sym("ascii4")
                  ),
                  sexp(
                    al_sym("xor"),
                    sexp(
                      al_sym("and"),
                      sexp(al_sym("+"), al_sym("ch4"), int64_t{101058054}),
                      al_sym("mask4")
                    ),
                    al_sym("ascii4")
                  )
                ),
                sexp(
                  al_sym("$x8"),
                  sexp(
                    al_sym("v0"),
                    sexp(al_sym("and"), al_sym("ch4"), int64_t{252645135}),
                    al_sym("v1"),
                    sexp(
                      al_sym("$x22"),
                      sexp(al_sym("and"), al_sym("v0"), int64_t{16711935}),
                      int64_t{10},
                      sexp(al_sym("$x21"), al_sym("v0"), int64_t{8}, int64_t{16711935})
                    ),
                    al_sym("d4"),
                    sexp(
                      al_sym("$x22"),
                      sexp(al_sym("and"), al_sym("v1"), int64_t{65535}),
                      int64_t{100},
                      sexp(al_sym("shr"), al_sym("v1"), int64_t{16})
                    )
                  ),
                  sexp(
                    al_sym("$x10"),
                    al_sym("saw_digit"),
                    int64_t{1},
                    al_sym("w"),
                    sexp(al_sym("$x22"), al_sym("w"), int64_t{10000}, al_sym("d4"))
                  ),
                  sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{4})),
                  sexp(al_sym("$x24"), al_sym("sig_rem"), int64_t{4})
                )
              )
            )
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("i"), al_sym("slen")),
            sexp(
              al_sym("$x9"),
              sexp(
                al_sym("d"),
                sexp(
                  al_sym("-"),
                  sexp(
                    al_sym("zext"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i8"), al_sym("p"), al_sym("i"))
                  ),
                  int64_t{48}
                )
              ),
              sexp(al_sym("if"), sexp(al_sym("u>="), al_sym("d"), int64_t{10}), sexp(al_sym("break"))),
              sexp(al_sym("set!"), al_sym("saw_digit"), int64_t{1}),
              sexp(
                al_sym("if"),
                sexp(al_sym("<="), al_sym("sig_rem"), int64_t{0}),
                sexp(al_sym("tailcall"), "rt_w1n_f64_parse_general", al_sym("s"), al_sym("slen"))
              ),
              sexp(
                al_sym("set!"),
                al_sym("w"),
                sexp(al_sym("$x22"), al_sym("w"), int64_t{10}, al_sym("d"))
              ),
              sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1})),
              sexp(al_sym("$x24"), al_sym("sig_rem"), int64_t{1})
            )
          ),
          sexp(
            al_sym("set!"),
            al_sym("exp"),
            sexp(al_sym("-"), al_sym("frac_start"), al_sym("i"))
          )
        )
      )
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym("<"), al_sym("i"), al_sym("slen")),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("=="),
          sexp(
            al_sym("or"),
            sexp(
              al_sym("zext"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i8"), al_sym("p"), al_sym("i"))
            ),
            int64_t{32}
          ),
          int64_t{101}
        ),
        sexp(
          al_sym("$x9"),
          sexp(
            al_sym("e_neg"),
            int64_t{0},
            al_sym("e_val"),
            int64_t{0},
            al_sym("e_dig"),
            int64_t{0}
          ),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1})),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("i"), al_sym("slen")),
            sexp(
              al_sym("$x9"),
              sexp(
                al_sym("ce1"),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i8"), al_sym("p"), al_sym("i"))
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("ce1"), int64_t{45}),
                sexp(
                  al_sym("progn"),
                  sexp(al_sym("set!"), al_sym("e_neg"), int64_t{1}),
                  sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("ce1"), int64_t{43}),
                  sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
                )
              )
            )
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("i"), al_sym("slen")),
            sexp(
              al_sym("$x9"),
              sexp(
                al_sym("d"),
                sexp(
                  al_sym("-"),
                  sexp(
                    al_sym("zext"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i8"), al_sym("p"), al_sym("i"))
                  ),
                  int64_t{48}
                )
              ),
              sexp(al_sym("if"), sexp(al_sym("u>="), al_sym("d"), int64_t{10}), sexp(al_sym("break"))),
              sexp(
                al_sym("if"),
                sexp(al_sym(">="), al_sym("e_dig"), int64_t{4}),
                sexp(al_sym("tailcall"), "rt_w1n_f64_parse_general", al_sym("s"), al_sym("slen"))
              ),
              sexp(
                al_sym("set!"),
                al_sym("e_val"),
                sexp(al_sym("+"), sexp(al_sym("*"), al_sym("e_val"), int64_t{10}), al_sym("d"))
              ),
              sexp(al_sym("$x23"), al_sym("e_dig"), int64_t{1}),
              sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
            )
          ),
          sexp(
            al_sym("$x13"),
            al_sym("e_dig"),
            sexp(al_sym("tailcall"), "rt_w1n_f64_parse_general", al_sym("s"), al_sym("slen")),
            sexp(
              al_sym("$x23"),
              al_sym("exp"),
              sexp(
                al_sym("select"),
                sexp(al_sym("!="), al_sym("e_neg"), int64_t{0}),
                sexp(al_sym("-"), int64_t{0}, al_sym("e_val")),
                al_sym("e_val")
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("and"),
        sexp(al_sym("=="), al_sym("i"), al_sym("slen")),
        sexp(al_sym("!="), al_sym("saw_digit"), int64_t{0})
      ),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("neg"),
          sexp(
            al_sym("select"),
            sexp(
              al_sym("=="),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i8"), al_sym("p"), int64_t{0})
              ),
              int64_t{45}
            ),
            int64_t{-9223372036854775807LL-1},
            int64_t{0}
          )
        ),
        sexp(
          al_sym("$x13"),
          al_sym("w"),
          sexp(al_sym("$x27"), sexp(al_sym("bits->f64"), al_sym("neg")))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym("u<="), al_sym("w"), int64_t{9007199254740992LL}),
            sexp(al_sym("u<="), sexp(al_sym("+"), al_sym("exp"), int64_t{22}), int64_t{44})
          ),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("f"), al_sym("f64"), sexp(al_sym("i64->f64"), al_sym("w")))),
            sexp(
              al_sym("if"),
              sexp(al_sym(">"), al_sym("exp"), int64_t{0}),
              sexp(
                al_sym("set!"),
                al_sym("f"),
                sexp(
                  al_sym("fmul"),
                  al_sym("f"),
                  sexp(
                    al_sym("loadx"),
                    al_sym("f64"),
                    sexp(
                      al_sym("i64->ptr"),
                      sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_f64_pow10"))
                    ),
                    al_sym("exp"),
                    int64_t{8},
                    int64_t{0}
                  )
                )
              ),
              sexp(
                al_sym("$x15"),
                sexp(al_sym("<"), al_sym("exp"), int64_t{0}),
                al_sym("f"),
                sexp(
                  al_sym("fdiv"),
                  al_sym("f"),
                  sexp(
                    al_sym("loadx"),
                    al_sym("f64"),
                    sexp(
                      al_sym("i64->ptr"),
                      sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_f64_pow10"))
                    ),
                    sexp(al_sym("-"), int64_t{0}, al_sym("exp")),
                    int64_t{8},
                    int64_t{0}
                  )
                )
              )
            ),
            sexp(
              al_sym("$x27"),
              sexp(
                al_sym("bits->f64"),
                sexp(al_sym("or"), sexp(al_sym("f64->bits"), al_sym("f")), al_sym("neg"))
              )
            )
          )
        ),
        sexp(
          al_sym("$x16"),
          sexp(
            al_sym("and"),
            sexp(al_sym(">="), al_sym("exp"), int64_t{-342}),
            sexp(al_sym("<="), al_sym("exp"), int64_t{308})
          ),
          "rt_w1n_f64_parse_el",
          al_sym("s"),
          al_sym("w"),
          al_sym("exp"),
          al_sym("neg")
        )
      )
    )
  )))), sexp(al_sym("tailcall"), "rt_w1n_f64_parse_general", al_sym("s"), al_sym("slen"))));
}

/// Compact float, vector reduction, BLAS, and diet routines (part 8).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_grpc_8() {
  return sexp(sexp(al_sym("routine"), "rt_w1n_f64_parse_general", sexp(sexp(al_sym("s"), al_sym("val")), sexp(al_sym("slen"), al_sym("i64"))), al_sym("val"), sexp(al_sym("let"), sexp(
    sexp(
      al_sym("sp"),
      al_sym("ptr"),
      sexp(
        al_sym("i64->ptr"),
        sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("s")), int64_t{14})
      )
    ),
    sexp(
      al_sym("$x2"),
      al_sym("i"),
      int64_t{0},
      al_sym("neg"),
      int64_t{0},
      al_sym("saw_digit"),
      int64_t{0}
    )
  ), sexp(
    al_sym("while"),
    sexp(al_sym("<"), al_sym("i"), al_sym("slen")),
    sexp(
      al_sym("$x9"),
      sexp(
        al_sym("c"),
        sexp(
          al_sym("zext"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i8"), al_sym("sp"), al_sym("i"))
        )
      ),
      sexp(al_sym("if"), sexp(al_sym(">"), al_sym("c"), int64_t{32}), sexp(al_sym("break"))),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("=="), al_sym("c"), int64_t{32}),
          sexp(al_sym("=="), al_sym("c"), int64_t{10}),
          sexp(al_sym("=="), al_sym("c"), int64_t{9}),
          sexp(al_sym("=="), al_sym("c"), int64_t{13})
        ),
        sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1})),
        sexp(al_sym("break"))
      )
    )
  ), sexp(
    al_sym("$x16"),
    sexp(al_sym(">="), al_sym("i"), al_sym("slen")),
    "rt_f64_box",
    sexp(al_sym("bits->f64"), int64_t{0})
  ), sexp(
    al_sym("$x9"),
    sexp(
      al_sym("c0"),
      sexp(
        al_sym("zext"),
        al_sym("i64"),
        sexp(al_sym("load"), al_sym("i8"), al_sym("sp"), al_sym("i"))
      )
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym("=="), al_sym("c0"), int64_t{45}),
      sexp(
        al_sym("progn"),
        sexp(al_sym("set!"), al_sym("neg"), int64_t{1}),
        sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("c0"), int64_t{43}),
        sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
      )
    )
  ), sexp(
    al_sym("if"),
    sexp(al_sym(">="), sexp(al_sym("-"), al_sym("slen"), al_sym("i")), int64_t{3}),
    sexp(
      al_sym("$x9"),
      sexp(
        al_sym("c0n"),
        sexp(
          al_sym("zext"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i8"), al_sym("sp"), al_sym("i"))
        )
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("and"),
          sexp(al_sym("u>="), sexp(al_sym("-"), al_sym("c0n"), int64_t{48}), int64_t{10}),
          sexp(al_sym("!="), al_sym("c0n"), int64_t{46})
        ),
        sexp(
          al_sym("$x9"),
          sexp(
            al_sym("c1"),
            sexp(al_sym("or"), al_sym("c0n"), int64_t{32}),
            al_sym("c2"),
            sexp(
              al_sym("or"),
              sexp(al_sym("$x5"), al_sym("sp"), sexp(al_sym("+"), al_sym("i"), int64_t{1})),
              int64_t{32}
            ),
            al_sym("c3"),
            sexp(
              al_sym("or"),
              sexp(al_sym("$x5"), al_sym("sp"), sexp(al_sym("+"), al_sym("i"), int64_t{2})),
              int64_t{32}
            )
          ),
          sexp(
            al_sym("$x16"),
            sexp(
              al_sym("and"),
              sexp(al_sym("=="), al_sym("c1"), int64_t{110}),
              sexp(al_sym("=="), al_sym("c2"), int64_t{97}),
              sexp(al_sym("=="), al_sym("c3"), int64_t{110})
            ),
            "rt_f64_box",
            sexp(al_sym("bits->f64"), int64_t{9221120237041090560LL})
          ),
          sexp(
            al_sym("$x16"),
            sexp(
              al_sym("and"),
              sexp(al_sym("=="), al_sym("c1"), int64_t{105}),
              sexp(al_sym("=="), al_sym("c2"), int64_t{110}),
              sexp(al_sym("=="), al_sym("c3"), int64_t{102})
            ),
            "rt_f64_box",
            sexp(
              al_sym("bits->f64"),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), al_sym("neg"), int64_t{0}),
                sexp(al_sym("xor"), int64_t{9218868437227405312LL}, int64_t{-9223372036854775807LL-1}),
                int64_t{9218868437227405312LL}
              )
            )
          )
        )
      )
    )
  ), sexp(
    al_sym("$x9"),
    sexp(
      al_sym("mant"),
      int64_t{0},
      al_sym("sig_cnt"),
      int64_t{0},
      al_sym("dec_exp"),
      int64_t{0},
      al_sym("trunc_f"),
      int64_t{0}
    ),
    sexp(
      al_sym("while"),
      sexp(al_sym("<"), al_sym("i"), al_sym("slen")),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("and"),
          sexp(al_sym(">"), al_sym("sig_cnt"), int64_t{0}),
          sexp(al_sym("<="), al_sym("sig_cnt"), int64_t{11}),
          sexp(al_sym("<="), sexp(al_sym("+"), al_sym("i"), int64_t{8}), al_sym("slen"))
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("v0"),
              al_sym("i64"),
              sexp(
                al_sym("xor"),
                sexp(al_sym("load"), al_sym("i64"), al_sym("sp"), al_sym("i")),
                int64_t{3472328296227680304LL}
              )
            )
          ),
          sexp(
            al_sym("$x13"),
            sexp(
              al_sym("and"),
              sexp(
                al_sym("or"),
                al_sym("v0"),
                sexp(al_sym("+"), al_sym("v0"), int64_t{434041037028460038LL})
              ),
              int64_t{-1085102592571150096LL}
            ),
            sexp(
              al_sym("$x8"),
              sexp(
                al_sym("v1"),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("shr"), sexp(al_sym("*"), al_sym("v0"), int64_t{2561}), int64_t{8}),
                  int64_t{71777214294589695LL}
                ),
                al_sym("v2"),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("shr"), sexp(al_sym("*"), al_sym("v1"), int64_t{6553601}), int64_t{16}),
                  int64_t{281470681808895LL}
                ),
                al_sym("d8"),
                sexp(
                  al_sym("shr"),
                  sexp(al_sym("*"), al_sym("v2"), int64_t{42949672960001LL}),
                  int64_t{32}
                )
              ),
              sexp(
                al_sym("set!"),
                al_sym("mant"),
                sexp(al_sym("$x22"), al_sym("mant"), int64_t{100000000}, al_sym("d8"))
              ),
              sexp(al_sym("$x23"), al_sym("sig_cnt"), int64_t{8}),
              sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{8})),
              sexp(al_sym("continue"))
            )
          )
        )
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("d"),
            al_sym("i64"),
            sexp(
              al_sym("-"),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i8"), al_sym("sp"), al_sym("i"))
              ),
              int64_t{48}
            )
          )
        ),
        sexp(al_sym("if"), sexp(al_sym("u>="), al_sym("d"), int64_t{10}), sexp(al_sym("break"))),
        sexp(al_sym("set!"), al_sym("saw_digit"), int64_t{1}),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), al_sym("sig_cnt"), int64_t{0}),
            sexp(al_sym("!="), al_sym("d"), int64_t{0})
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("sig_cnt"), int64_t{19}),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("set!"),
                al_sym("mant"),
                sexp(al_sym("$x22"), al_sym("mant"), int64_t{10}, al_sym("d"))
              ),
              sexp(al_sym("$x23"), al_sym("sig_cnt"), int64_t{1})
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("$x23"), al_sym("dec_exp"), int64_t{1}),
              sexp(
                al_sym("$x15"),
                sexp(al_sym("!="), al_sym("d"), int64_t{0}),
                al_sym("trunc_f"),
                int64_t{1}
              )
            )
          )
        ),
        sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
      )
    ),
    sexp(
      al_sym("$x11"),
      sexp(
        al_sym("and"),
        sexp(al_sym("<"), al_sym("i"), al_sym("slen")),
        sexp(
          al_sym("=="),
          sexp(
            al_sym("zext"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i8"), al_sym("sp"), al_sym("i"))
          ),
          int64_t{46}
        )
      ),
      sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1})),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("i"), al_sym("slen")),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym(">"), al_sym("sig_cnt"), int64_t{0}),
            sexp(al_sym("<="), al_sym("sig_cnt"), int64_t{11}),
            sexp(al_sym("<="), sexp(al_sym("+"), al_sym("i"), int64_t{8}), al_sym("slen"))
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("v0"),
                al_sym("i64"),
                sexp(
                  al_sym("xor"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("sp"), al_sym("i")),
                  int64_t{3472328296227680304LL}
                )
              )
            ),
            sexp(
              al_sym("$x13"),
              sexp(
                al_sym("and"),
                sexp(
                  al_sym("or"),
                  al_sym("v0"),
                  sexp(al_sym("+"), al_sym("v0"), int64_t{434041037028460038LL})
                ),
                int64_t{-1085102592571150096LL}
              ),
              sexp(
                al_sym("$x8"),
                sexp(
                  al_sym("v1"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("shr"), sexp(al_sym("*"), al_sym("v0"), int64_t{2561}), int64_t{8}),
                    int64_t{71777214294589695LL}
                  ),
                  al_sym("v2"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("shr"), sexp(al_sym("*"), al_sym("v1"), int64_t{6553601}), int64_t{16}),
                    int64_t{281470681808895LL}
                  ),
                  al_sym("d8"),
                  sexp(
                    al_sym("shr"),
                    sexp(al_sym("*"), al_sym("v2"), int64_t{42949672960001LL}),
                    int64_t{32}
                  )
                ),
                sexp(
                  al_sym("$x10"),
                  al_sym("saw_digit"),
                  int64_t{1},
                  al_sym("mant"),
                  sexp(al_sym("$x22"), al_sym("mant"), int64_t{100000000}, al_sym("d8"))
                ),
                sexp(al_sym("$x23"), al_sym("sig_cnt"), int64_t{8}),
                sexp(al_sym("$x24"), al_sym("dec_exp"), int64_t{8}),
                sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{8})),
                sexp(al_sym("continue"))
              )
            )
          )
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("d"),
              al_sym("i64"),
              sexp(
                al_sym("-"),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i8"), al_sym("sp"), al_sym("i"))
                ),
                int64_t{48}
              )
            )
          ),
          sexp(al_sym("if"), sexp(al_sym("u>="), al_sym("d"), int64_t{10}), sexp(al_sym("break"))),
          sexp(al_sym("set!"), al_sym("saw_digit"), int64_t{1}),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("!="), al_sym("sig_cnt"), int64_t{0}),
              sexp(al_sym("!="), al_sym("d"), int64_t{0})
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("sig_cnt"), int64_t{19}),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("set!"),
                  al_sym("mant"),
                  sexp(al_sym("$x22"), al_sym("mant"), int64_t{10}, al_sym("d"))
                ),
                sexp(al_sym("$x23"), al_sym("sig_cnt"), int64_t{1}),
                sexp(al_sym("$x24"), al_sym("dec_exp"), int64_t{1})
              ),
              sexp(
                al_sym("$x15"),
                sexp(al_sym("!="), al_sym("d"), int64_t{0}),
                al_sym("trunc_f"),
                int64_t{1}
              )
            ),
            sexp(al_sym("$x24"), al_sym("dec_exp"), int64_t{1})
          ),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
        )
      )
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym("<"), al_sym("i"), al_sym("slen")),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("ce"),
          sexp(
            al_sym("zext"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i8"), al_sym("sp"), al_sym("i"))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("=="), al_sym("ce"), int64_t{101}),
            sexp(al_sym("=="), al_sym("ce"), int64_t{69})
          ),
          sexp(
            al_sym("$x9"),
            sexp(al_sym("e_neg"), int64_t{0}, al_sym("e_val"), int64_t{0}),
            sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1})),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("i"), al_sym("slen")),
              sexp(
                al_sym("$x9"),
                sexp(
                  al_sym("ce1"),
                  sexp(
                    al_sym("zext"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i8"), al_sym("sp"), al_sym("i"))
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("ce1"), int64_t{45}),
                  sexp(
                    al_sym("progn"),
                    sexp(al_sym("set!"), al_sym("e_neg"), int64_t{1}),
                    sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("ce1"), int64_t{43}),
                    sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
                  )
                )
              )
            ),
            sexp(
              al_sym("while"),
              sexp(al_sym("<"), al_sym("i"), al_sym("slen")),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("d"),
                    al_sym("i64"),
                    sexp(
                      al_sym("-"),
                      sexp(
                        al_sym("zext"),
                        al_sym("i64"),
                        sexp(al_sym("load"), al_sym("i8"), al_sym("sp"), al_sym("i"))
                      ),
                      int64_t{48}
                    )
                  )
                ),
                sexp(al_sym("if"), sexp(al_sym("u>="), al_sym("d"), int64_t{10}), sexp(al_sym("break"))),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("<="), al_sym("e_val"), int64_t{100000000000000LL}),
                  sexp(
                    al_sym("set!"),
                    al_sym("e_val"),
                    sexp(al_sym("+"), sexp(al_sym("*"), al_sym("e_val"), int64_t{10}), al_sym("d"))
                  )
                ),
                sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
              )
            ),
            sexp(
              al_sym("$x15"),
              sexp(al_sym("!="), al_sym("e_neg"), int64_t{0}),
              al_sym("e_val"),
              sexp(al_sym("-"), int64_t{0}, al_sym("e_val"))
            ),
            sexp(al_sym("$x23"), al_sym("dec_exp"), al_sym("e_val"))
          )
        )
      )
    ),
    sexp(
      al_sym("$x13"),
      al_sym("mant"),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("z_neg"),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym("!="), al_sym("neg"), int64_t{0}),
              sexp(al_sym("!="), al_sym("saw_digit"), int64_t{0})
            ),
            int64_t{1},
            int64_t{0}
          )
        ),
        sexp(
          al_sym("$x27"),
          sexp(
            al_sym("bits->f64"),
            sexp(al_sym("$x12"), al_sym("z_neg"), int64_t{-9223372036854775807LL-1}, int64_t{0})
          )
        )
      )
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("and"),
        sexp(al_sym("<="), al_sym("sig_cnt"), int64_t{15}),
        sexp(al_sym("<="), al_sym("dec_exp"), int64_t{22}),
        sexp(al_sym(">="), al_sym("dec_exp"), int64_t{-22})
      ),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("f"), al_sym("f64"), sexp(al_sym("i64->f64"), al_sym("mant")))),
        sexp(
          al_sym("if"),
          sexp(al_sym(">"), al_sym("dec_exp"), int64_t{0}),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("p"),
                al_sym("f64"),
                sexp(
                  al_sym("loadx"),
                  al_sym("f64"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_f64_pow10"))
                  ),
                  al_sym("dec_exp"),
                  int64_t{8},
                  int64_t{0}
                )
              )
            ),
            sexp(al_sym("set!"), al_sym("f"), sexp(al_sym("fmul"), al_sym("f"), al_sym("p")))
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("dec_exp"), int64_t{0}),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("p"),
                  al_sym("f64"),
                  sexp(
                    al_sym("loadx"),
                    al_sym("f64"),
                    sexp(
                      al_sym("i64->ptr"),
                      sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_f64_pow10"))
                    ),
                    sexp(al_sym("-"), int64_t{0}, al_sym("dec_exp")),
                    int64_t{8},
                    int64_t{0}
                  )
                )
              ),
              sexp(al_sym("set!"), al_sym("f"), sexp(al_sym("fdiv"), al_sym("f"), al_sym("p")))
            )
          )
        ),
        sexp(
          al_sym("$x9"),
          sexp(al_sym("fb"), sexp(al_sym("f64->bits"), al_sym("f"))),
          sexp(
            al_sym("$x15"),
            sexp(al_sym("!="), al_sym("neg"), int64_t{0}),
            al_sym("fb"),
            sexp(al_sym("xor"), al_sym("fb"), int64_t{-9223372036854775807LL-1})
          ),
          sexp(al_sym("$x27"), sexp(al_sym("bits->f64"), al_sym("fb")))
        )
      )
    ),
    sexp(
      al_sym("$x16"),
      sexp(al_sym(">"), al_sym("dec_exp"), int64_t{308}),
      "rt_f64_box",
      sexp(
        al_sym("bits->f64"),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), al_sym("neg"), int64_t{0}),
          sexp(al_sym("xor"), int64_t{9218868437227405312LL}, int64_t{-9223372036854775807LL-1}),
          int64_t{9218868437227405312LL}
        )
      )
    ),
    sexp(
      al_sym("$x16"),
      sexp(al_sym("<"), al_sym("dec_exp"), int64_t{-342}),
      "rt_f64_box",
      sexp(
        al_sym("bits->f64"),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), al_sym("neg"), int64_t{0}),
          int64_t{-9223372036854775807LL-1},
          int64_t{0}
        )
      )
    ),
    sexp(
      al_sym("$x9"),
      sexp(
        al_sym("res"),
        sexp(al_sym("call"), "rt_el_core", al_sym("mant"), al_sym("dec_exp"))
      ),
      sexp(
        al_sym("$x16"),
        sexp(al_sym("=="), al_sym("res"), int64_t{-1}),
        "rt_f64_parse_exact",
        al_sym("s")
      ),
      sexp(
        al_sym("$x12"),
        al_sym("trunc_f"),
        sexp(
          al_sym("$x9"),
          sexp(
            al_sym("res2"),
            sexp(
              al_sym("call"),
              "rt_el_core",
              sexp(al_sym("+"), al_sym("mant"), int64_t{1}),
              al_sym("dec_exp")
            )
          ),
          sexp(
            al_sym("$x16"),
            sexp(al_sym("!="), al_sym("res"), al_sym("res2")),
            "rt_f64_parse_exact",
            al_sym("s")
          )
        )
      ),
      sexp(
        al_sym("$x15"),
        sexp(al_sym("!="), al_sym("neg"), int64_t{0}),
        al_sym("res"),
        sexp(al_sym("xor"), al_sym("res"), int64_t{-9223372036854775807LL-1})
      ),
      sexp(al_sym("$x27"), sexp(al_sym("bits->f64"), al_sym("res")))
    )
  ))));
}

/// Compact float, vector reduction, BLAS, and diet routines (part 9).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_grpc_9() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_w1n_f64_parse_el",
      sexp(
        sexp(al_sym("s"), al_sym("val")),
        sexp(al_sym("$x7"), al_sym("w"), al_sym("exp"), al_sym("neg"))
      ),
      al_sym("val"),
      sexp(
        al_sym("$x9"),
        sexp(al_sym("res"), sexp(al_sym("call"), "rt_el_core", al_sym("w"), al_sym("exp"))),
        sexp(
          al_sym("$x16"),
          sexp(al_sym("=="), al_sym("res"), int64_t{-1}),
          "rt_f64_parse_exact",
          al_sym("s")
        ),
        sexp(
          al_sym("$x27"),
          sexp(al_sym("bits->f64"), sexp(al_sym("or"), al_sym("res"), al_sym("neg")))
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_f64_parse_sb",
      sexp(sexp(al_sym("s"), al_sym("val")), sexp(al_sym("slen"), al_sym("i64"))),
      al_sym("val"),
      sexp(
        al_sym("call-void"),
        "rt_w1n_sb_charge",
        sexp(al_sym("+"), sexp(al_sym("shr"), al_sym("slen"), int64_t{4}), int64_t{1})
      ),
      sexp(al_sym("tailcall"), "rt_f64_parse_fast_raw", al_sym("s"), al_sym("slen"))
    ),
    sexp(
      al_sym("routine"),
      "rt_f64_parse_str",
      sexp(sexp(al_sym("s"), al_sym("val"))),
      al_sym("val"),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("slen"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("val->i64"), al_sym("s"))),
              int64_t{6}
            )
          )
        ),
        sexp(
          al_sym("$x16"),
          sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
          "rt_w1n_f64_parse_sb",
          al_sym("s"),
          al_sym("slen")
        ),
        sexp(al_sym("tailcall"), "rt_f64_parse_fast_raw", al_sym("s"), al_sym("slen"))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_vref_f64s",
      int64_t{6},
      int64_t{120},
      al_sym("f"),
      al_sym("f64"),
      "rt_f64_box"
    ),
    sexp(
      al_sym("routine"),
      "rt_vref_i64s",
      int64_t{6},
      int64_t{152},
      al_sym("v"),
      al_sym("i64"),
      "rt_i64_to_val"
    ),
    sexp(
      al_sym("routine"),
      "rt_b_f64_to_bits",
      sexp(sexp(al_sym("x"), al_sym("val"))),
      al_sym("val"),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("w"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("x")))),
        sexp(
          al_sym("$x11"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{5}),
          sexp(al_sym("call-void"), "rt_err_not_f64", al_sym("w")),
          sexp(al_sym("ret"), sexp(nullptr))
        ),
        sexp(
          al_sym("$x11"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("and"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("w"), int64_t{5})),
                int64_t{0}
              ),
              int64_t{248}
            ),
            int64_t{216}
          ),
          sexp(al_sym("call-void"), "rt_err_not_f64", al_sym("w")),
          sexp(al_sym("ret"), sexp(nullptr))
        ),
        sexp(
          al_sym("$x9"),
          sexp(
            al_sym("u"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("w"), int64_t{5})),
              int64_t{8}
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), sexp(al_sym("shr"), al_sym("u"), int64_t{60}), int64_t{0}),
            sexp(
              al_sym("ret"),
              sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("u"), int64_t{3}))
            )
          ),
          sexp(al_sym("tailcall"), "rt_w1d_alloc_big2", int64_t{1}, al_sym("u"))
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_bits_to_f64",
      sexp(sexp(al_sym("x"), al_sym("val"))),
      al_sym("val"),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("w"),
          sexp(al_sym("val->i64"), al_sym("x")),
          al_sym("tg"),
          sexp(al_sym("and"), al_sym("w"), int64_t{7})
        ),
        sexp(
          al_sym("$x13"),
          al_sym("tg"),
          sexp(
            al_sym("progn"),
            sexp(al_sym("$x16"), sexp(al_sym("<"), al_sym("w"), int64_t{0}), "rt_w1n_err_bits_f64"),
            sexp(
              al_sym("$x27"),
              sexp(al_sym("bits->f64"), sexp(al_sym("sar"), al_sym("w"), int64_t{3}))
            )
          )
        ),
        sexp(
          al_sym("$x16"),
          sexp(al_sym("=="), al_sym("tg"), int64_t{6}),
          "rt_w1n_bits_f64_big",
          al_sym("x")
        ),
        sexp(al_sym("call-void"), "rt_err_not_num"),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_bits_f64_big",
      sexp(sexp(al_sym("x"), al_sym("val"))),
      al_sym("val"),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("$x2"),
            al_sym("obj"),
            sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("x")), int64_t{6}),
            al_sym("sign"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("obj")), int64_t{8}),
            al_sym("nl"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("obj")),
              int64_t{16}
            )
          ),
          sexp(
            al_sym("lp"),
            al_sym("ptr"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("obj"), int64_t{24}))
          )
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym(">"), al_sym("nl"), int64_t{0}),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i32"),
                  al_sym("lp"),
                  sexp(al_sym("*"), sexp(al_sym("-"), al_sym("nl"), int64_t{1}), int64_t{4})
                )
              ),
              int64_t{0}
            ),
            sexp(al_sym("break")),
            sexp(al_sym("set!"), al_sym("nl"), sexp(al_sym("-"), al_sym("nl"), int64_t{1}))
          )
        ),
        sexp(al_sym("$x16"), sexp(al_sym(">"), al_sym("nl"), int64_t{2}), "rt_w1n_err_bits_f64"),
        sexp(
          al_sym("if"),
          sexp(al_sym("<"), al_sym("sign"), int64_t{0}),
          sexp(al_sym("$x16"), sexp(al_sym(">"), al_sym("nl"), int64_t{0}), "rt_w1n_err_bits_f64")
        ),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("lo"),
            sexp(
              al_sym("if"),
              sexp(al_sym(">="), al_sym("nl"), int64_t{1}),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i32"), al_sym("lp"), int64_t{0})
              ),
              int64_t{0}
            ),
            al_sym("hi"),
            sexp(
              al_sym("if"),
              sexp(al_sym(">="), al_sym("nl"), int64_t{2}),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i32"), al_sym("lp"), int64_t{4})
              ),
              int64_t{0}
            )
          ),
          sexp(
            al_sym("$x27"),
            sexp(
              al_sym("bits->f64"),
              sexp(al_sym("or"), al_sym("lo"), sexp(al_sym("shl"), al_sym("hi"), int64_t{32}))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_err_bits_f64",
      int64_t{9},
      nullptr,
      al_sym("val"),
      sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_msg_bits_f64")),
      sexp(nullptr)
    ),
    sexp(
      al_sym("routine"),
      "rt_f16_widen_bits",
      sexp(sexp(al_sym("bits"), al_sym("i64"))),
      al_sym("i64"),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("sign"),
          sexp(al_sym("shl"), sexp(al_sym("and"), al_sym("bits"), int64_t{32768}), int64_t{16}),
          al_sym("exp"),
          sexp(al_sym("$x21"), al_sym("bits"), int64_t{10}, int64_t{31}),
          al_sym("frac"),
          sexp(al_sym("and"), al_sym("bits"), int64_t{1023})
        ),
        sexp(
          al_sym("$x13"),
          al_sym("exp"),
          sexp(
            al_sym("progn"),
            sexp(al_sym("$x13"), al_sym("frac"), sexp(al_sym("ret"), al_sym("sign"))),
            sexp(
              al_sym("$x9"),
              sexp(
                al_sym("shift"),
                sexp(al_sym("-"), sexp(al_sym("clz"), al_sym("frac")), int64_t{53})
              ),
              sexp(
                al_sym("ret"),
                sexp(
                  al_sym("or"),
                  al_sym("sign"),
                  sexp(
                    al_sym("$x20"),
                    sexp(al_sym("shl"), sexp(al_sym("-"), int64_t{113}, al_sym("shift")), int64_t{23}),
                    sexp(al_sym("and"), sexp(al_sym("shl"), al_sym("frac"), al_sym("shift")), int64_t{1023}),
                    int64_t{13}
                  )
                )
              )
            )
          )
        ),
        sexp(
          al_sym("$x14"),
          sexp(al_sym("=="), al_sym("exp"), int64_t{31}),
          sexp(
            al_sym("or"),
            al_sym("sign"),
            sexp(
              al_sym("or"),
              int64_t{2139095040},
              sexp(
                al_sym("$x13"),
                al_sym("frac"),
                int64_t{0},
                sexp(al_sym("$x28"), al_sym("frac"), int64_t{13}, int64_t{4194304})
              )
            )
          )
        ),
        sexp(
          al_sym("ret"),
          sexp(
            al_sym("or"),
            al_sym("sign"),
            sexp(
              al_sym("$x20"),
              sexp(al_sym("shl"), sexp(al_sym("+"), al_sym("exp"), int64_t{112}), int64_t{23}),
              al_sym("frac"),
              int64_t{13}
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_f16_narrow_bits",
      sexp(sexp(al_sym("bits"), al_sym("i64"))),
      al_sym("i64"),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("sign"),
          sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("bits"), int64_t{16}), int64_t{32768}),
          al_sym("exp"),
          sexp(al_sym("$x21"), al_sym("bits"), int64_t{23}, int64_t{255}),
          al_sym("frac"),
          sexp(al_sym("and"), al_sym("bits"), int64_t{8388607})
        ),
        sexp(
          al_sym("$x14"),
          sexp(
            al_sym("and"),
            sexp(al_sym("=="), al_sym("exp"), int64_t{255}),
            sexp(al_sym("!="), al_sym("frac"), int64_t{0})
          ),
          int64_t{32256}
        ),
        sexp(
          al_sym("$x14"),
          sexp(al_sym(">="), al_sym("exp"), int64_t{143}),
          sexp(al_sym("or"), al_sym("sign"), int64_t{31744})
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("<"), al_sym("exp"), int64_t{102}),
          sexp(al_sym("ret"), al_sym("sign"))
        ),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("he"),
            sexp(al_sym("-"), al_sym("exp"), int64_t{112}),
            al_sym("shift"),
            sexp(
              al_sym("if"),
              sexp(al_sym(">"), al_sym("he"), int64_t{0}),
              int64_t{13},
              sexp(al_sym("-"), int64_t{14}, al_sym("he"))
            ),
            al_sym("sig"),
            sexp(al_sym("or"), al_sym("frac"), int64_t{8388608}),
            al_sym("q"),
            sexp(al_sym("shr"), al_sym("sig"), al_sym("shift")),
            al_sym("half"),
            sexp(al_sym("shl"), int64_t{1}, sexp(al_sym("-"), al_sym("shift"), int64_t{1})),
            al_sym("rem"),
            sexp(
              al_sym("and"),
              al_sym("sig"),
              sexp(al_sym("-"), sexp(al_sym("shl"), al_sym("half"), int64_t{1}), int64_t{1})
            ),
            al_sym("inc"),
            sexp(
              al_sym("select"),
              sexp(
                al_sym("or"),
                sexp(al_sym(">"), al_sym("rem"), al_sym("half")),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("=="), al_sym("rem"), al_sym("half")),
                  sexp(al_sym("!="), sexp(al_sym("and"), al_sym("q"), int64_t{1}), int64_t{0})
                )
              ),
              int64_t{1},
              int64_t{0}
            ),
            al_sym("base"),
            sexp(
              al_sym("if"),
              sexp(al_sym(">"), al_sym("he"), int64_t{0}),
              sexp(al_sym("shl"), sexp(al_sym("-"), al_sym("he"), int64_t{1}), int64_t{10}),
              int64_t{0}
            )
          ),
          sexp(
            al_sym("ret"),
            sexp(
              al_sym("or"),
              al_sym("sign"),
              sexp(al_sym("+"), al_sym("base"), sexp(al_sym("+"), al_sym("q"), al_sym("inc")))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_f16_to_f32",
      sexp(sexp(al_sym("bits"), al_sym("i64"))),
      al_sym("f32"),
      sexp(
        al_sym("ret"),
        sexp(
          al_sym("bits->f32"),
          sexp(
            al_sym("trunc"),
            al_sym("i32"),
            sexp(al_sym("call"), "rt_f16_widen_bits", al_sym("bits"))
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_f32_to_f16",
      sexp(sexp(al_sym("x"), al_sym("f32"))),
      al_sym("i64"),
      sexp(
        al_sym("tailcall"),
        "rt_f16_narrow_bits",
        sexp(al_sym("zext"), al_sym("i64"), sexp(al_sym("f32->bits"), al_sym("x")))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_f16_widen_v",
      sexp(sexp(al_sym("$x7"), al_sym("buf"), al_sym("half"))),
      al_sym("i64"),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("n"), al_sym("i64"), int64_t{0})),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("n"), int64_t{4}),
          sexp(
            al_sym("$x8"),
            sexp(
              al_sym("i"),
              sexp(
                al_sym("$x13"),
                al_sym("half"),
                sexp(al_sym("-"), int64_t{3}, al_sym("n")),
                al_sym("n")
              ),
              al_sym("src"),
              sexp(
                al_sym("+"),
                sexp(al_sym("shl"), al_sym("half"), int64_t{3}),
                sexp(al_sym("shl"), al_sym("i"), int64_t{1})
              ),
              al_sym("h"),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i16"),
                  sexp(al_sym("i64->ptr"), al_sym("buf")),
                  al_sym("src")
                )
              ),
              al_sym("f"),
              sexp(al_sym("call"), "rt_f16_widen_bits", al_sym("h"))
            ),
            sexp(
              al_sym("store"),
              al_sym("i32"),
              sexp(al_sym("i64->ptr"), al_sym("buf")),
              sexp(al_sym("shl"), al_sym("i"), int64_t{2}),
              sexp(al_sym("trunc"), al_sym("i32"), al_sym("f"))
            ),
            sexp(al_sym("set!"), al_sym("n"), sexp(al_sym("+"), al_sym("n"), int64_t{1}))
          )
        )
      ),
      sexp(al_sym("ret"), al_sym("buf"))
    ),
    sexp(
      al_sym("routine"),
      "rt_f16_narrow_v",
      sexp(sexp(al_sym("buf"), al_sym("i64"))),
      al_sym("i64"),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("i"), al_sym("i64"), int64_t{0})),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("i"), int64_t{8}),
          sexp(
            al_sym("$x8"),
            sexp(
              al_sym("f"),
              sexp(
                al_sym("$x29"),
                sexp(al_sym("i64->ptr"), al_sym("buf")),
                sexp(al_sym("shl"), al_sym("i"), int64_t{2})
              ),
              al_sym("h"),
              sexp(al_sym("call"), "rt_f16_narrow_bits", al_sym("f"))
            ),
            sexp(
              al_sym("store"),
              al_sym("i16"),
              sexp(al_sym("i64->ptr"), al_sym("buf")),
              sexp(al_sym("shl"), al_sym("i"), int64_t{1}),
              sexp(al_sym("trunc"), al_sym("i16"), al_sym("h"))
            ),
            sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
          )
        )
      ),
      sexp(al_sym("ret"), al_sym("buf"))
    ),
    sexp(
      al_sym("routine"),
      "rt_fmx_src_word",
      sexp(sexp(al_sym("$x7"), al_sym("lo"), al_sym("hi"), al_sym("i"))),
      al_sym("i64"),
      sexp(
        al_sym("ret"),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("i"), int64_t{0}),
          al_sym("lo"),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("i"), int64_t{1}),
            al_sym("hi"),
            int64_t{0}
          )
        )
      )
    )
  );
}

/// Compact float, vector reduction, BLAS, and diet routines (part 10).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_grpc_10() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_fmx_align",
      sexp(
        sexp(al_sym("dst"), al_sym("ptr")),
        sexp(al_sym("$x7"), al_sym("lo"), al_sym("hi"), al_sym("shift"))
      ),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("words"),
          sexp(al_sym("sar"), al_sym("shift"), int64_t{6}),
          al_sym("bits"),
          sexp(al_sym("and"), al_sym("shift"), int64_t{63}),
          al_sym("i"),
          int64_t{0}
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("i"), int64_t{3}),
          sexp(
            al_sym("$x8"),
            sexp(
              al_sym("k"),
              sexp(al_sym("-"), al_sym("i"), al_sym("words")),
              al_sym("here"),
              sexp(
                al_sym("shl"),
                sexp(al_sym("call"), "rt_fmx_src_word", al_sym("lo"), al_sym("hi"), al_sym("k")),
                al_sym("bits")
              ),
              al_sym("prev"),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("bits"), int64_t{0}),
                int64_t{0},
                sexp(
                  al_sym("shr"),
                  sexp(
                    al_sym("call"),
                    "rt_fmx_src_word",
                    al_sym("lo"),
                    al_sym("hi"),
                    sexp(al_sym("-"), al_sym("k"), int64_t{1})
                  ),
                  sexp(al_sym("-"), int64_t{64}, al_sym("bits"))
                )
              )
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              al_sym("dst"),
              sexp(al_sym("shl"), al_sym("i"), int64_t{3}),
              sexp(al_sym("or"), al_sym("here"), al_sym("prev"))
            ),
            sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("<"), al_sym("shift"), int64_t{0}),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("d"),
            sexp(al_sym("-"), int64_t{0}, al_sym("shift")),
            al_sym("lost"),
            sexp(
              al_sym("if"),
              sexp(al_sym(">="), al_sym("d"), int64_t{128}),
              sexp(al_sym("or"), al_sym("lo"), al_sym("hi")),
              sexp(
                al_sym("if"),
                sexp(al_sym(">"), al_sym("d"), int64_t{64}),
                sexp(
                  al_sym("$x20"),
                  al_sym("lo"),
                  al_sym("hi"),
                  sexp(al_sym("-"), int64_t{128}, al_sym("d"))
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("d"), int64_t{64}),
                  al_sym("lo"),
                  sexp(al_sym("shl"), al_sym("lo"), sexp(al_sym("-"), int64_t{64}, al_sym("d")))
                )
              )
            )
          ),
          sexp(
            al_sym("$x12"),
            al_sym("lost"),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              al_sym("dst"),
              int64_t{0},
              sexp(
                al_sym("or"),
                sexp(al_sym("load"), al_sym("i64"), al_sym("dst"), int64_t{0}),
                int64_t{1}
              )
            )
          )
        )
      ),
      sexp(al_sym("ret"))
    ),
    sexp(
      al_sym("routine"),
      "rt_fmx_combine",
      sexp(
        sexp(al_sym("x"), al_sym("ptr")),
        sexp(al_sym("y"), al_sym("ptr")),
        sexp(al_sym("sub"), al_sym("i64"))
      ),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("$x2"), al_sym("i"), int64_t{0}, al_sym("carry"), int64_t{0})),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("i"), int64_t{24}),
          sexp(
            al_sym("$x8"),
            sexp(
              al_sym("a"),
              sexp(al_sym("load"), al_sym("i64"), al_sym("x"), al_sym("i")),
              al_sym("b"),
              sexp(al_sym("load"), al_sym("i64"), al_sym("y"), al_sym("i")),
              al_sym("mid"),
              sexp(
                al_sym("$x13"),
                al_sym("sub"),
                sexp(al_sym("+"), al_sym("a"), al_sym("b")),
                sexp(al_sym("-"), al_sym("a"), al_sym("b"))
              ),
              al_sym("out"),
              sexp(
                al_sym("$x13"),
                al_sym("sub"),
                sexp(al_sym("+"), al_sym("mid"), al_sym("carry")),
                sexp(al_sym("-"), al_sym("mid"), al_sym("carry"))
              ),
              al_sym("wrap"),
              sexp(
                al_sym("$x13"),
                al_sym("sub"),
                sexp(
                  al_sym("select"),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("u<"), al_sym("mid"), al_sym("a")),
                    sexp(al_sym("u<"), al_sym("out"), al_sym("mid"))
                  ),
                  int64_t{1},
                  int64_t{0}
                ),
                sexp(
                  al_sym("select"),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("u<"), al_sym("a"), al_sym("b")),
                    sexp(al_sym("u<"), al_sym("mid"), al_sym("carry"))
                  ),
                  int64_t{1},
                  int64_t{0}
                )
              )
            ),
            sexp(al_sym("store"), al_sym("i64"), al_sym("x"), al_sym("i"), al_sym("out")),
            sexp(al_sym("set!"), al_sym("carry"), al_sym("wrap")),
            sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{8}))
          )
        )
      ),
      sexp(al_sym("ret"))
    ),
    sexp(
      al_sym("routine"),
      "rt_fmx_round",
      sexp(
        sexp(al_sym("x"), al_sym("ptr")),
        sexp(al_sym("$x7"), al_sym("top_exp"), al_sym("frac"), al_sym("bias"), al_sym("sign"))
      ),
      al_sym("i64"),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("lo"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("x"), int64_t{0}),
          al_sym("mid"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("x"), int64_t{8}),
          al_sym("hi"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("x"), int64_t{16}),
          al_sym("lead"),
          sexp(
            al_sym("$x12"),
            al_sym("hi"),
            sexp(al_sym("-"), int64_t{191}, sexp(al_sym("clz"), al_sym("hi"))),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("mid"), int64_t{0}),
              sexp(al_sym("-"), int64_t{127}, sexp(al_sym("clz"), al_sym("mid"))),
              sexp(al_sym("-"), int64_t{63}, sexp(al_sym("clz"), al_sym("lo")))
            )
          ),
          al_sym("exp"),
          sexp(al_sym("+"), al_sym("top_exp"), sexp(al_sym("-"), al_sym("lead"), int64_t{190})),
          al_sym("emin"),
          sexp(al_sym("-"), int64_t{1}, al_sym("bias")),
          al_sym("e"),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("exp"), al_sym("emin")),
            al_sym("emin"),
            al_sym("exp")
          ),
          al_sym("shift"),
          sexp(
            al_sym("-"),
            sexp(al_sym("+"), int64_t{190}, sexp(al_sym("-"), al_sym("e"), al_sym("top_exp"))),
            al_sym("frac")
          ),
          al_sym("hidden"),
          sexp(al_sym("shl"), int64_t{1}, al_sym("frac"))
        ),
        sexp(
          al_sym("$x14"),
          sexp(al_sym(">"), al_sym("exp"), al_sym("bias")),
          sexp(
            al_sym("$x20"),
            al_sym("sign"),
            sexp(al_sym("$x22"), al_sym("bias"), int64_t{2}, int64_t{1}),
            al_sym("frac")
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym(">"), al_sym("shift"), int64_t{192}),
          sexp(al_sym("ret"), al_sym("sign"))
        ),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("gidx"),
            sexp(al_sym("-"), al_sym("shift"), int64_t{1}),
            al_sym("word"),
            sexp(al_sym("sar"), al_sym("gidx"), int64_t{6}),
            al_sym("k"),
            sexp(al_sym("and"), al_sym("gidx"), int64_t{63}),
            al_sym("cur"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              al_sym("x"),
              sexp(al_sym("shl"), al_sym("word"), int64_t{3})
            ),
            al_sym("above"),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("word"), int64_t{2}),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                al_sym("x"),
                sexp(al_sym("shl"), sexp(al_sym("+"), al_sym("word"), int64_t{1}), int64_t{3})
              ),
              int64_t{0}
            ),
            al_sym("q"),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("k"), int64_t{63}),
              al_sym("above"),
              sexp(
                al_sym("$x20"),
                sexp(al_sym("shr"), al_sym("cur"), sexp(al_sym("+"), al_sym("k"), int64_t{1})),
                al_sym("above"),
                sexp(al_sym("-"), int64_t{63}, al_sym("k"))
              )
            ),
            al_sym("guard"),
            sexp(al_sym("$x21"), al_sym("cur"), al_sym("k"), int64_t{1}),
            al_sym("sticky"),
            sexp(
              al_sym("or"),
              sexp(
                al_sym("and"),
                al_sym("cur"),
                sexp(al_sym("-"), sexp(al_sym("shl"), int64_t{1}, al_sym("k")), int64_t{1})
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("word"), int64_t{2}),
                sexp(al_sym("or"), al_sym("lo"), al_sym("mid")),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("word"), int64_t{1}),
                  al_sym("lo"),
                  int64_t{0}
                )
              )
            ),
            al_sym("r"),
            sexp(
              al_sym("+"),
              al_sym("q"),
              sexp(
                al_sym("and"),
                al_sym("guard"),
                sexp(
                  al_sym("select"),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("!="), al_sym("sticky"), int64_t{0}),
                    sexp(al_sym("!="), sexp(al_sym("and"), al_sym("q"), int64_t{1}), int64_t{0})
                  ),
                  int64_t{1},
                  int64_t{0}
                )
              )
            )
          ),
          sexp(
            al_sym("$x11"),
            sexp(al_sym("u>="), al_sym("r"), sexp(al_sym("shl"), al_sym("hidden"), int64_t{1})),
            sexp(al_sym("set!"), al_sym("r"), sexp(al_sym("shr"), al_sym("r"), int64_t{1})),
            sexp(al_sym("set!"), al_sym("e"), sexp(al_sym("+"), al_sym("e"), int64_t{1}))
          ),
          sexp(
            al_sym("$x14"),
            sexp(al_sym(">"), al_sym("e"), al_sym("bias")),
            sexp(
              al_sym("$x20"),
              al_sym("sign"),
              sexp(al_sym("$x22"), al_sym("bias"), int64_t{2}, int64_t{1}),
              al_sym("frac")
            )
          ),
          sexp(
            al_sym("ret"),
            sexp(
              al_sym("or"),
              al_sym("sign"),
              sexp(
                al_sym("if"),
                sexp(al_sym("u<"), al_sym("r"), al_sym("hidden")),
                al_sym("r"),
                sexp(
                  al_sym("$x28"),
                  sexp(al_sym("+"), al_sym("e"), al_sym("bias")),
                  al_sym("frac"),
                  sexp(al_sym("and"), al_sym("r"), sexp(al_sym("-"), al_sym("hidden"), int64_t{1}))
                )
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_fmx_nan",
      sexp(
        sexp(
          al_sym("$x7"),
          al_sym("a"),
          al_sym("b"),
          al_sym("c"),
          al_sym("inf"),
          al_sym("quiet"),
          al_sym("mode")
        )
      ),
      al_sym("i64"),
      sexp(
        al_sym("$x14"),
        sexp(al_sym("=="), al_sym("mode"), int64_t{2}),
        sexp(al_sym("or"), al_sym("inf"), al_sym("quiet"))
      ),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("sign"),
          sexp(al_sym("+"), al_sym("inf"), sexp(al_sym("shl"), al_sym("quiet"), int64_t{1})),
          al_sym("abs"),
          sexp(al_sym("-"), al_sym("sign"), int64_t{1}),
          al_sym("aa"),
          sexp(al_sym("and"), al_sym("a"), al_sym("abs")),
          al_sym("bb"),
          sexp(al_sym("and"), al_sym("b"), al_sym("abs")),
          al_sym("cc"),
          sexp(al_sym("and"), al_sym("c"), al_sym("abs"))
        ),
        sexp(
          al_sym("$x13"),
          al_sym("mode"),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("$x1"),
              int64_t{65},
              sexp(
                sexp(al_sym("aa"), al_sym("a")),
                sexp(al_sym("bb"), al_sym("b")),
                sexp(al_sym("cc"), al_sym("c"))
              )
            ),
            sexp(
              al_sym("ret"),
              sexp(al_sym("or"), al_sym("sign"), sexp(al_sym("or"), al_sym("inf"), al_sym("quiet")))
            )
          )
        ),
        sexp(
          al_sym("$x1"),
          int64_t{66},
          sexp(
            sexp(al_sym("cc"), al_sym("c")),
            sexp(al_sym("aa"), al_sym("a")),
            sexp(al_sym("bb"), al_sym("b"))
          )
        ),
        sexp(
          al_sym("$x14"),
          sexp(
            al_sym("or"),
            sexp(
              al_sym("and"),
              sexp(al_sym("=="), al_sym("aa"), al_sym("inf")),
              sexp(al_sym("=="), al_sym("bb"), int64_t{0})
            ),
            sexp(
              al_sym("and"),
              sexp(al_sym("=="), al_sym("aa"), int64_t{0}),
              sexp(al_sym("=="), al_sym("bb"), al_sym("inf"))
            )
          ),
          sexp(al_sym("or"), al_sym("inf"), al_sym("quiet"))
        ),
        sexp(
          al_sym("$x1"),
          int64_t{67},
          sexp(
            sexp(al_sym("cc"), al_sym("c")),
            sexp(al_sym("aa"), al_sym("a")),
            sexp(al_sym("bb"), al_sym("b"))
          )
        ),
        sexp(al_sym("ret"), sexp(al_sym("or"), al_sym("inf"), al_sym("quiet")))
      )
    )
  );
}

/// Compact float, vector reduction, BLAS, and diet routines (part 11).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_grpc_11() {
  return sexp(sexp(al_sym("routine"), "rt_fmx_soft_core", sexp(
    sexp(
      al_sym("$x7"),
      al_sym("a"),
      al_sym("b"),
      al_sym("c"),
      al_sym("frac"),
      al_sym("neg"),
      al_sym("mode")
    )
  ), al_sym("i64"), sexp(
    al_sym("$x8"),
    sexp(
      al_sym("bias"),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("frac"), int64_t{52}),
        int64_t{1023},
        int64_t{127}
      ),
      al_sym("expmask"),
      sexp(al_sym("$x22"), al_sym("bias"), int64_t{2}, int64_t{1}),
      al_sym("one"),
      sexp(al_sym("shl"), int64_t{1}, al_sym("frac")),
      al_sym("fm"),
      sexp(al_sym("-"), al_sym("one"), int64_t{1}),
      al_sym("inf"),
      sexp(al_sym("shl"), al_sym("expmask"), al_sym("frac")),
      al_sym("signbit"),
      sexp(al_sym("+"), al_sym("inf"), al_sym("one")),
      al_sym("aa"),
      sexp(al_sym("and"), al_sym("a"), sexp(al_sym("-"), al_sym("signbit"), int64_t{1})),
      al_sym("bb"),
      sexp(al_sym("and"), al_sym("b"), sexp(al_sym("-"), al_sym("signbit"), int64_t{1})),
      al_sym("cc"),
      sexp(al_sym("and"), al_sym("c"), sexp(al_sym("-"), al_sym("signbit"), int64_t{1})),
      al_sym("ps"),
      sexp(
        al_sym("xor"),
        sexp(al_sym("and"), sexp(al_sym("xor"), al_sym("a"), al_sym("b")), al_sym("signbit")),
        sexp(al_sym("$x13"), al_sym("neg"), int64_t{0}, al_sym("signbit"))
      ),
      al_sym("cs"),
      sexp(al_sym("and"), al_sym("c"), al_sym("signbit"))
    ),
    sexp(
      al_sym("$x16"),
      sexp(
        al_sym("or"),
        sexp(al_sym("u>"), al_sym("aa"), al_sym("inf")),
        sexp(al_sym("u>"), al_sym("bb"), al_sym("inf")),
        sexp(al_sym("u>"), al_sym("cc"), al_sym("inf"))
      ),
      "rt_fmx_nan",
      sexp(
        al_sym("if"),
        sexp(
          al_sym("and"),
          sexp(al_sym("=="), al_sym("mode"), int64_t{1}),
          sexp(al_sym("!="), al_sym("neg"), int64_t{0})
        ),
        sexp(al_sym("xor"), al_sym("a"), al_sym("signbit")),
        al_sym("a")
      ),
      al_sym("b"),
      al_sym("c"),
      al_sym("inf"),
      sexp(al_sym("shr"), al_sym("one"), int64_t{1}),
      al_sym("mode")
    ),
    sexp(
      al_sym("$x11"),
      sexp(
        al_sym("or"),
        sexp(al_sym("=="), al_sym("aa"), al_sym("inf")),
        sexp(al_sym("=="), al_sym("bb"), al_sym("inf"))
      ),
      sexp(
        al_sym("$x16"),
        sexp(
          al_sym("or"),
          sexp(al_sym("=="), al_sym("aa"), int64_t{0}),
          sexp(al_sym("=="), al_sym("bb"), int64_t{0}),
          sexp(
            al_sym("and"),
            sexp(al_sym("=="), al_sym("cc"), al_sym("inf")),
            sexp(al_sym("!="), al_sym("ps"), al_sym("cs"))
          )
        ),
        "rt_fmx_nan",
        al_sym("a"),
        al_sym("b"),
        al_sym("c"),
        al_sym("inf"),
        sexp(al_sym("shr"), al_sym("one"), int64_t{1}),
        al_sym("mode")
      ),
      sexp(al_sym("ret"), sexp(al_sym("or"), al_sym("ps"), al_sym("inf")))
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym("=="), al_sym("cc"), al_sym("inf")),
      sexp(al_sym("ret"), al_sym("c"))
    ),
    sexp(
      al_sym("$x14"),
      sexp(
        al_sym("or"),
        sexp(al_sym("=="), al_sym("aa"), int64_t{0}),
        sexp(al_sym("=="), al_sym("bb"), int64_t{0})
      ),
      sexp(
        al_sym("$x13"),
        al_sym("cc"),
        sexp(al_sym("and"), al_sym("ps"), al_sym("cs")),
        al_sym("c")
      )
    ),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("$x2"),
          al_sym("ae"),
          sexp(al_sym("shr"), al_sym("aa"), al_sym("frac")),
          al_sym("be"),
          sexp(al_sym("shr"), al_sym("bb"), al_sym("frac")),
          al_sym("ce"),
          sexp(al_sym("shr"), al_sym("cc"), al_sym("frac")),
          al_sym("as"),
          sexp(
            al_sym("$x13"),
            al_sym("ae"),
            al_sym("aa"),
            sexp(al_sym("or"), al_sym("one"), sexp(al_sym("and"), al_sym("aa"), al_sym("fm")))
          ),
          al_sym("bs"),
          sexp(
            al_sym("$x13"),
            al_sym("be"),
            al_sym("bb"),
            sexp(al_sym("or"), al_sym("one"), sexp(al_sym("and"), al_sym("bb"), al_sym("fm")))
          ),
          al_sym("cm"),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("ce"), int64_t{0}),
            al_sym("cc"),
            sexp(al_sym("or"), al_sym("one"), sexp(al_sym("and"), al_sym("cc"), al_sym("fm")))
          ),
          al_sym("plo"),
          sexp(al_sym("*"), al_sym("as"), al_sym("bs")),
          al_sym("phi"),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("frac"), int64_t{52}),
            sexp(al_sym("umulh"), al_sym("as"), al_sym("bs")),
            int64_t{0}
          ),
          al_sym("pbit"),
          sexp(
            al_sym("$x13"),
            al_sym("phi"),
            sexp(al_sym("-"), int64_t{63}, sexp(al_sym("clz"), al_sym("plo"))),
            sexp(al_sym("-"), int64_t{127}, sexp(al_sym("clz"), al_sym("phi")))
          ),
          al_sym("cbit"),
          sexp(
            al_sym("$x13"),
            al_sym("cm"),
            int64_t{0},
            sexp(al_sym("-"), int64_t{63}, sexp(al_sym("clz"), al_sym("cm")))
          ),
          al_sym("pe"),
          sexp(
            al_sym("$x18"),
            sexp(
              al_sym("+"),
              sexp(al_sym("$x13"), al_sym("ae"), int64_t{1}, al_sym("ae")),
              sexp(al_sym("$x13"), al_sym("be"), int64_t{1}, al_sym("be"))
            ),
            int64_t{2},
            sexp(al_sym("+"), al_sym("bias"), al_sym("frac"))
          ),
          al_sym("qe"),
          sexp(
            al_sym("-"),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("ce"), int64_t{0}),
              int64_t{1},
              al_sym("ce")
            ),
            sexp(al_sym("+"), al_sym("bias"), al_sym("frac"))
          ),
          al_sym("pt"),
          sexp(al_sym("+"), al_sym("pe"), al_sym("pbit")),
          al_sym("ct"),
          sexp(al_sym("+"), al_sym("qe"), al_sym("cbit")),
          al_sym("top_exp"),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("=="), al_sym("cm"), int64_t{0}),
              sexp(al_sym(">="), al_sym("pt"), al_sym("ct"))
            ),
            al_sym("pt"),
            al_sym("ct")
          )
        ),
        sexp(al_sym("x"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{24})),
        sexp(al_sym("y"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{24}))
      ),
      sexp(
        al_sym("call-void"),
        "rt_fmx_align",
        al_sym("x"),
        al_sym("plo"),
        al_sym("phi"),
        sexp(al_sym("+"), int64_t{190}, sexp(al_sym("-"), al_sym("pe"), al_sym("top_exp")))
      ),
      sexp(
        al_sym("call-void"),
        "rt_fmx_align",
        al_sym("y"),
        al_sym("cm"),
        int64_t{0},
        sexp(al_sym("+"), int64_t{190}, sexp(al_sym("-"), al_sym("qe"), al_sym("top_exp")))
      ),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("xh"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("x"), int64_t{16}),
          al_sym("yh"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("y"), int64_t{16}),
          al_sym("xm"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("x"), int64_t{8}),
          al_sym("ym"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("y"), int64_t{8}),
          al_sym("xl"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("x"), int64_t{0}),
          al_sym("yl"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("y"), int64_t{0}),
          al_sym("other"),
          sexp(
            al_sym("select"),
            sexp(al_sym("!="), al_sym("ps"), al_sym("cs")),
            int64_t{1},
            int64_t{0}
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym("!="), al_sym("other"), int64_t{0}),
            sexp(al_sym("=="), al_sym("xh"), al_sym("yh")),
            sexp(al_sym("=="), al_sym("xm"), al_sym("ym")),
            sexp(al_sym("=="), al_sym("xl"), al_sym("yl"))
          ),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(
          al_sym("$x11"),
          sexp(
            al_sym("and"),
            sexp(al_sym("!="), al_sym("other"), int64_t{0}),
            sexp(
              al_sym("or"),
              sexp(al_sym("u<"), al_sym("xh"), al_sym("yh")),
              sexp(
                al_sym("and"),
                sexp(al_sym("=="), al_sym("xh"), al_sym("yh")),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("u<"), al_sym("xm"), al_sym("ym")),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("=="), al_sym("xm"), al_sym("ym")),
                    sexp(al_sym("u<"), al_sym("xl"), al_sym("yl"))
                  )
                )
              )
            )
          ),
          sexp(al_sym("call-void"), "rt_fmx_combine", al_sym("y"), al_sym("x"), int64_t{1}),
          sexp(
            al_sym("ret"),
            sexp(
              al_sym("call"),
              "rt_fmx_round",
              al_sym("y"),
              al_sym("top_exp"),
              al_sym("frac"),
              al_sym("bias"),
              al_sym("cs")
            )
          )
        ),
        sexp(al_sym("call-void"), "rt_fmx_combine", al_sym("x"), al_sym("y"), al_sym("other")),
        sexp(
          al_sym("ret"),
          sexp(
            al_sym("call"),
            "rt_fmx_round",
            al_sym("x"),
            al_sym("top_exp"),
            al_sym("frac"),
            al_sym("bias"),
            al_sym("ps")
          )
        )
      )
    )
  )), sexp(
    al_sym("routine"),
    "rt_fma_soft_f64",
    int64_t{4},
    al_sym("f64"),
    int64_t{0},
    int64_t{23}
  ), sexp(
    al_sym("routine"),
    "rt_fma_soft_f32",
    int64_t{4},
    al_sym("f32"),
    int64_t{0},
    int64_t{24}
  ), sexp(
    al_sym("routine"),
    "rt_fmsub_soft_f64",
    int64_t{4},
    al_sym("f64"),
    int64_t{1},
    int64_t{23}
  ), sexp(
    al_sym("routine"),
    "rt_fmsub_soft_f32",
    int64_t{4},
    al_sym("f32"),
    int64_t{1},
    int64_t{24}
  ), sexp(
    al_sym("routine"),
    "rt_fma_soft_v2f64",
    int64_t{5},
    "rt_fma_soft_f64",
    al_sym("f64"),
    int64_t{2},
    int64_t{8}
  ), sexp(
    al_sym("routine"),
    "rt_fma_soft_v4f32",
    int64_t{5},
    "rt_fma_soft_f32",
    al_sym("f32"),
    int64_t{4},
    int64_t{4}
  ), sexp(
    al_sym("routine"),
    "rt_b_f64_fma",
    sexp(
      sexp(al_sym("a"), al_sym("val")),
      sexp(al_sym("b"), al_sym("val")),
      sexp(al_sym("c"), al_sym("val"))
    ),
    al_sym("val"),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(al_sym("x"), al_sym("f64"), sexp(al_sym("call"), "rt_f64_unbox", al_sym("a"))),
        sexp(al_sym("y"), al_sym("f64"), sexp(al_sym("call"), "rt_f64_unbox", al_sym("b"))),
        sexp(al_sym("z"), al_sym("f64"), sexp(al_sym("call"), "rt_f64_unbox", al_sym("c")))
      ),
      sexp(al_sym("$x27"), sexp(al_sym("fma"), al_sym("x"), al_sym("y"), al_sym("z")))
    )
  ), sexp(
    al_sym("routine"),
    "rt_b_f32_fma",
    sexp(
      sexp(al_sym("a"), al_sym("val")),
      sexp(al_sym("b"), al_sym("val")),
      sexp(al_sym("c"), al_sym("val"))
    ),
    al_sym("val"),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("x"),
          al_sym("f32"),
          sexp(al_sym("f64->f32"), sexp(al_sym("call"), "rt_f64_unbox", al_sym("a")))
        ),
        sexp(
          al_sym("y"),
          al_sym("f32"),
          sexp(al_sym("f64->f32"), sexp(al_sym("call"), "rt_f64_unbox", al_sym("b")))
        ),
        sexp(
          al_sym("z"),
          al_sym("f32"),
          sexp(al_sym("f64->f32"), sexp(al_sym("call"), "rt_f64_unbox", al_sym("c")))
        )
      ),
      sexp(
        al_sym("$x27"),
        sexp(al_sym("f32->f64"), sexp(al_sym("f32-fma"), al_sym("x"), al_sym("y"), al_sym("z")))
      )
    )
  ), sexp(
    al_sym("routine"),
    "rt_b_f16_bits_to_f32",
    sexp(sexp(al_sym("h"), al_sym("val"))),
    al_sym("val"),
    sexp(
      al_sym("$x9"),
      sexp(al_sym("bits"), sexp(al_sym("call"), "rt_val_to_i64", al_sym("h"))),
      sexp(
        al_sym("$x27"),
        sexp(al_sym("f32->f64"), sexp(al_sym("call"), "rt_f16_to_f32", al_sym("bits")))
      )
    )
  ), sexp(
    al_sym("routine"),
    "rt_soft_f64_round",
    sexp(sexp(al_sym("x"), al_sym("f64")), sexp(al_sym("mode"), al_sym("i64"))),
    al_sym("f64"),
    sexp(
      al_sym("$x8"),
      sexp(
        al_sym("bx"),
        sexp(al_sym("f64->bits"), al_sym("x")),
        al_sym("exp"),
        sexp(al_sym("$x21"), al_sym("bx"), int64_t{52}, int64_t{2047}),
        al_sym("frac"),
        sexp(al_sym("and"), al_sym("bx"), int64_t{4503599627370495LL})
      ),
      sexp(
        al_sym("$x14"),
        sexp(al_sym("=="), al_sym("exp"), int64_t{2047}),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), al_sym("frac"), int64_t{0}),
          sexp(al_sym("bits->f64"), sexp(al_sym("or"), al_sym("bx"), int64_t{2251799813685248LL})),
          al_sym("x")
        )
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym(">="), al_sym("exp"), int64_t{1075}),
          sexp(
            al_sym("and"),
            sexp(al_sym("=="), al_sym("exp"), int64_t{0}),
            sexp(al_sym("=="), al_sym("frac"), int64_t{0})
          )
        ),
        sexp(al_sym("ret"), al_sym("x"))
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("sgn"),
            al_sym("i64"),
            sexp(al_sym("and"), al_sym("bx"), sexp(al_sym("shl"), int64_t{1}, int64_t{63}))
          ),
          sexp(
            al_sym("m"),
            al_sym("f64"),
            sexp(
              al_sym("bits->f64"),
              sexp(al_sym("$x20"), al_sym("sgn"), int64_t{1075}, int64_t{52})
            )
          ),
          sexp(
            al_sym("r"),
            al_sym("f64"),
            sexp(al_sym("fsub"), sexp(al_sym("fadd"), al_sym("x"), al_sym("m")), al_sym("m"))
          ),
          sexp(
            al_sym("down"),
            al_sym("b1"),
            sexp(
              al_sym("or"),
              sexp(al_sym("=="), al_sym("mode"), int64_t{0}),
              sexp(
                al_sym("and"),
                sexp(al_sym("=="), al_sym("mode"), int64_t{2}),
                sexp(al_sym("=="), al_sym("sgn"), int64_t{0})
              )
            )
          ),
          sexp(
            al_sym("res"),
            al_sym("f64"),
            sexp(
              al_sym("if"),
              al_sym("down"),
              sexp(
                al_sym("if"),
                sexp(al_sym("f>"), al_sym("r"), al_sym("x")),
                sexp(al_sym("fsub"), al_sym("r"), sexp(al_sym("f"), 1.0)),
                al_sym("r")
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("f<"), al_sym("r"), al_sym("x")),
                sexp(al_sym("fadd"), al_sym("r"), sexp(al_sym("f"), 1.0)),
                al_sym("r")
              )
            )
          )
        ),
        sexp(
          al_sym("ret"),
          sexp(
            al_sym("bits->f64"),
            sexp(al_sym("or"), sexp(al_sym("f64->bits"), al_sym("res")), al_sym("sgn"))
          )
        )
      )
    )
  ), sexp(al_sym("routine"), "rt_soft_f64_floor", int64_t{3}, int64_t{0}), sexp(al_sym("routine"), "rt_soft_f64_ceil", int64_t{3}, int64_t{1}), sexp(al_sym("routine"), "rt_soft_f64_trunc", int64_t{3}, int64_t{2}), sexp(
    al_sym("routine"),
    "rt_b_f32_to_f16_bits",
    sexp(sexp(al_sym("x"), al_sym("val"))),
    al_sym("val"),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("f"),
          al_sym("f32"),
          sexp(al_sym("f64->f32"), sexp(al_sym("call"), "rt_f64_unbox", al_sym("x")))
        ),
        sexp(al_sym("h"), al_sym("i64"), sexp(al_sym("call"), "rt_f32_to_f16", al_sym("f")))
      ),
      sexp(
        al_sym("ret"),
        sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("h"), int64_t{3}))
      )
    )
  ));
}

/// Compact float, vector reduction, BLAS, and diet routines (part 12).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_grpc_12() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_w1n_fmt_u64_long_diet",
      sexp(sexp(al_sym("$x7"), al_sym("u"), al_sym("neg"))),
      al_sym("val"),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("tmp"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{24})),
          sexp(al_sym("$x2"), al_sym("wp"), int64_t{24}, al_sym("v"), al_sym("u")),
          sexp(
            al_sym("tbl"),
            al_sym("ptr"),
            sexp(
              al_sym("i64->ptr"),
              sexp(
                al_sym("+"),
                sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_digits100")),
                int64_t{14}
              )
            )
          ),
          sexp(al_sym("m25"), al_sym("i64"), int64_t{2951479051793528259LL})
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("u>="), al_sym("v"), int64_t{100}),
          sexp(
            al_sym("$x8"),
            sexp(
              al_sym("q"),
              sexp(
                al_sym("$x17"),
                sexp(al_sym("shr"), al_sym("v"), int64_t{2}),
                al_sym("m25"),
                int64_t{2}
              ),
              al_sym("r"),
              sexp(al_sym("-"), al_sym("v"), sexp(al_sym("*"), al_sym("q"), int64_t{100}))
            ),
            sexp(al_sym("set!"), al_sym("wp"), sexp(al_sym("-"), al_sym("wp"), int64_t{2})),
            sexp(
              al_sym("store"),
              al_sym("i16"),
              al_sym("tmp"),
              al_sym("wp"),
              sexp(al_sym("loadx"), al_sym("i16"), al_sym("tbl"), al_sym("r"), int64_t{2}, int64_t{0})
            ),
            sexp(al_sym("set!"), al_sym("v"), al_sym("q"))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("u>="), al_sym("v"), int64_t{10}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("set!"), al_sym("wp"), sexp(al_sym("-"), al_sym("wp"), int64_t{2})),
            sexp(
              al_sym("store"),
              al_sym("i16"),
              al_sym("tmp"),
              al_sym("wp"),
              sexp(al_sym("loadx"), al_sym("i16"), al_sym("tbl"), al_sym("v"), int64_t{2}, int64_t{0})
            )
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("set!"), al_sym("wp"), sexp(al_sym("-"), al_sym("wp"), int64_t{1})),
            sexp(
              al_sym("$x4"),
              al_sym("tmp"),
              al_sym("wp"),
              sexp(al_sym("+"), al_sym("v"), int64_t{48})
            )
          )
        ),
        sexp(
          al_sym("$x11"),
          sexp(al_sym("!="), al_sym("neg"), int64_t{0}),
          sexp(al_sym("set!"), al_sym("wp"), sexp(al_sym("-"), al_sym("wp"), int64_t{1})),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("tmp"),
            al_sym("wp"),
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{45})
          )
        ),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("len"),
            sexp(al_sym("-"), int64_t{24}, al_sym("wp")),
            al_sym("totb"),
            sexp(al_sym("and"), sexp(al_sym("+"), al_sym("len"), int64_t{24}), int64_t{-8}),
            al_sym("hp"),
            sexp(al_sym("hp-get")),
            al_sym("end"),
            sexp(al_sym("+"), al_sym("hp"), al_sym("totb"))
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym("u>="), al_sym("end"), al_sym("hp")),
              sexp(al_sym("u<="), al_sym("end"), sexp(al_sym("hl-get")))
            ),
            sexp(
              al_sym("let"),
              sexp(sexp(al_sym("p"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("hp")))),
              sexp(al_sym("hp-set"), al_sym("end")),
              sexp(
                al_sym("$x3"),
                al_sym("p"),
                int64_t{0},
                sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), int64_t{16}),
                int64_t{8},
                al_sym("len"),
                sexp(al_sym("-"), al_sym("totb"), int64_t{8}),
                int64_t{0}
              ),
              sexp(
                al_sym("memcpy"),
                sexp(al_sym("ptr+"), al_sym("p"), int64_t{16}),
                sexp(al_sym("ptr+"), al_sym("tmp"), al_sym("wp")),
                al_sym("len")
              ),
              sexp(
                al_sym("ret"),
                sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("hp"), int64_t{2}))
              )
            )
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(al_sym("tmp_i"), al_sym("i64"), sexp(al_sym("ptr->i64"), al_sym("tmp"))),
              sexp(al_sym("s"), al_sym("val"), sexp(al_sym("call"), "rt_str_alloc", al_sym("len")))
            ),
            sexp(
              al_sym("memcpy"),
              sexp(
                al_sym("i64->ptr"),
                sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("s")), int64_t{14})
              ),
              sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("tmp_i"), al_sym("wp"))),
              al_sym("len")
            ),
            sexp(al_sym("ret"), al_sym("s"))
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_f64_parse_str_diet",
      sexp(sexp(al_sym("s"), al_sym("val"))),
      al_sym("val"),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("$x2"),
            al_sym("os"),
            sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("s")), int64_t{2}),
            al_sym("slen"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("os")), int64_t{8})
          ),
          sexp(
            al_sym("sp"),
            al_sym("ptr"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("os"), int64_t{16}))
          ),
          sexp(al_sym("$x2"), al_sym("i"), int64_t{0}, al_sym("neg"), int64_t{0})
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("i"), al_sym("slen")),
          sexp(
            al_sym("$x9"),
            sexp(
              al_sym("c"),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i8"), al_sym("sp"), al_sym("i"))
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("=="), al_sym("c"), int64_t{32}),
                sexp(al_sym("=="), al_sym("c"), int64_t{10}),
                sexp(al_sym("=="), al_sym("c"), int64_t{9}),
                sexp(al_sym("=="), al_sym("c"), int64_t{13})
              ),
              sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1})),
              sexp(al_sym("break"))
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("<"), al_sym("i"), al_sym("slen")),
          sexp(
            al_sym("$x9"),
            sexp(
              al_sym("c0"),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i8"), al_sym("sp"), al_sym("i"))
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("c0"), int64_t{45}),
              sexp(
                al_sym("progn"),
                sexp(al_sym("set!"), al_sym("neg"), int64_t{1}),
                sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("c0"), int64_t{43}),
                sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
              )
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym(">="), sexp(al_sym("-"), al_sym("slen"), al_sym("i")), int64_t{3}),
          sexp(
            al_sym("$x9"),
            sexp(
              al_sym("c1"),
              sexp(
                al_sym("or"),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i8"), al_sym("sp"), al_sym("i"))
                ),
                int64_t{32}
              ),
              al_sym("c2"),
              sexp(
                al_sym("or"),
                sexp(al_sym("$x5"), al_sym("sp"), sexp(al_sym("+"), al_sym("i"), int64_t{1})),
                int64_t{32}
              ),
              al_sym("c3"),
              sexp(
                al_sym("or"),
                sexp(al_sym("$x5"), al_sym("sp"), sexp(al_sym("+"), al_sym("i"), int64_t{2})),
                int64_t{32}
              )
            ),
            sexp(
              al_sym("$x16"),
              sexp(
                al_sym("and"),
                sexp(al_sym("=="), al_sym("c1"), int64_t{110}),
                sexp(al_sym("=="), al_sym("c2"), int64_t{97}),
                sexp(al_sym("=="), al_sym("c3"), int64_t{110})
              ),
              "rt_f64_box",
              sexp(al_sym("bits->f64"), int64_t{9221120237041090560LL})
            ),
            sexp(
              al_sym("$x16"),
              sexp(
                al_sym("and"),
                sexp(al_sym("=="), al_sym("c1"), int64_t{105}),
                sexp(al_sym("=="), al_sym("c2"), int64_t{110}),
                sexp(al_sym("=="), al_sym("c3"), int64_t{102})
              ),
              "rt_f64_box",
              sexp(
                al_sym("bits->f64"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("!="), al_sym("neg"), int64_t{0}),
                  sexp(al_sym("xor"), int64_t{9218868437227405312LL}, int64_t{-9223372036854775807LL-1}),
                  int64_t{9218868437227405312LL}
                )
              )
            )
          )
        ),
        sexp(al_sym("tailcall"), "rt_f64_parse_exact", al_sym("s"))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_div5_pow_p",
      sexp(sexp(al_sym("$x7"), al_sym("x"), al_sym("q"))),
      al_sym("i64"),
      sexp(
        al_sym("$x9"),
        sexp(
          true,
          al_sym("x"),
          al_sym("k"),
          int64_t{0},
          al_sym("m5"),
          int64_t{-3689348814741910323LL}
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("k"), al_sym("q")),
          sexp(
            al_sym("$x9"),
            sexp(al_sym("qt"), sexp(al_sym("$x17"), true, al_sym("m5"), int64_t{2})),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), true, sexp(al_sym("*"), al_sym("qt"), int64_t{5})),
              sexp(al_sym("ret"), int64_t{0})
            ),
            sexp(al_sym("set!"), true, al_sym("qt")),
            sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
          )
        ),
        sexp(al_sym("ret"), int64_t{1})
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1n_ryu_diet_emit",
      sexp(
        sexp(al_sym("$x7"), al_sym("vr"), al_sym("e10_tot"), al_sym("sign")),
        sexp(al_sym("buf"), al_sym("ptr"))
      ),
      al_sym("i64"),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("digs"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{24})),
          sexp(
            al_sym("$x2"),
            al_sym("wp"),
            int64_t{24},
            al_sym("v"),
            al_sym("vr"),
            al_sym("m10"),
            int64_t{-3689348814741910323LL},
            al_sym("out"),
            int64_t{0}
          )
        ),
        sexp(al_sym("$x37"), al_sym("v"), al_sym("wp")),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("olen"),
            sexp(al_sym("-"), int64_t{24}, al_sym("wp")),
            al_sym("exp"),
            sexp(al_sym("-"), sexp(al_sym("+"), al_sym("e10_tot"), al_sym("olen")), int64_t{1}),
            al_sym("di"),
            int64_t{0}
          ),
          sexp(
            al_sym("$x12"),
            al_sym("sign"),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("store"),
                al_sym("i8"),
                al_sym("buf"),
                int64_t{0},
                sexp(al_sym("trunc"), al_sym("i8"), int64_t{45})
              ),
              sexp(al_sym("set!"), al_sym("out"), int64_t{1})
            )
          ),
          sexp(
            al_sym("$x11"),
            sexp(al_sym("u>="), sexp(al_sym("+"), al_sym("exp"), int64_t{4}), int64_t{19}),
            sexp(
              al_sym("store"),
              al_sym("i8"),
              al_sym("buf"),
              al_sym("out"),
              sexp(al_sym("load"), al_sym("i8"), al_sym("digs"), al_sym("wp"))
            ),
            sexp(
              al_sym("$x4"),
              al_sym("buf"),
              sexp(al_sym("+"), al_sym("out"), int64_t{1}),
              int64_t{46}
            ),
            sexp(al_sym("$x23"), al_sym("out"), int64_t{2}),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("olen"), int64_t{1}),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("$x1"),
                  int64_t{63},
                  sexp(sexp(sexp(al_sym("trunc"), al_sym("i8"), int64_t{48})))
                )
              ),
              sexp(
                al_sym("let"),
                sexp(sexp(al_sym("k"), al_sym("i64"), int64_t{1})),
                sexp(
                  al_sym("while"),
                  sexp(al_sym("<"), al_sym("k"), al_sym("olen")),
                  sexp(
                    al_sym("$x1"),
                    int64_t{63},
                    sexp(
                      sexp(
                        sexp(
                          al_sym("load"),
                          al_sym("i8"),
                          al_sym("digs"),
                          sexp(al_sym("+"), al_sym("wp"), al_sym("k"))
                        )
                      )
                    )
                  ),
                  sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
                )
              )
            ),
            sexp(al_sym("$x4"), al_sym("buf"), al_sym("out"), int64_t{101}),
            sexp(
              al_sym("$x4"),
              al_sym("buf"),
              sexp(al_sym("+"), al_sym("out"), int64_t{1}),
              sexp(
                al_sym("if"),
                sexp(al_sym("<"), al_sym("exp"), int64_t{0}),
                int64_t{45},
                int64_t{43}
              )
            ),
            sexp(al_sym("$x23"), al_sym("out"), int64_t{2}),
            sexp(
              al_sym("$x9"),
              sexp(
                al_sym("ae"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("<"), al_sym("exp"), int64_t{0}),
                  sexp(al_sym("-"), int64_t{0}, al_sym("exp")),
                  al_sym("exp")
                ),
                al_sym("ew"),
                int64_t{24}
              ),
              sexp(al_sym("$x37"), al_sym("ae"), al_sym("ew")),
              sexp(
                al_sym("while"),
                sexp(al_sym("<"), al_sym("ew"), int64_t{24}),
                sexp(
                  al_sym("$x1"),
                  int64_t{63},
                  sexp(sexp(sexp(al_sym("load"), al_sym("i8"), al_sym("digs"), al_sym("ew"))))
                ),
                sexp(al_sym("$x23"), al_sym("ew"), int64_t{1})
              ),
              sexp(al_sym("ret"), al_sym("out"))
            )
          ),
          sexp(
            al_sym("$x11"),
            sexp(al_sym("<"), al_sym("exp"), int64_t{0}),
            sexp(al_sym("$x4"), al_sym("buf"), al_sym("out"), int64_t{48}),
            sexp(
              al_sym("$x4"),
              al_sym("buf"),
              sexp(al_sym("+"), al_sym("out"), int64_t{1}),
              int64_t{46}
            ),
            sexp(al_sym("$x23"), al_sym("out"), int64_t{2}),
            sexp(
              al_sym("$x9"),
              sexp(al_sym("z"), sexp(al_sym("-"), int64_t{-1}, al_sym("exp"))),
              sexp(
                al_sym("while"),
                sexp(al_sym(">"), al_sym("z"), int64_t{0}),
                sexp(
                  al_sym("$x1"),
                  int64_t{63},
                  sexp(sexp(sexp(al_sym("trunc"), al_sym("i8"), int64_t{48})))
                ),
                sexp(al_sym("$x24"), al_sym("z"), int64_t{1})
              )
            )
          ),
          sexp(
            al_sym("$x9"),
            sexp(al_sym("int_d"), sexp(al_sym("+"), al_sym("exp"), int64_t{1})),
            sexp(
              al_sym("while"),
              sexp(al_sym("<"), al_sym("di"), al_sym("olen")),
              sexp(
                al_sym("$x11"),
                sexp(
                  al_sym("and"),
                  sexp(al_sym(">="), al_sym("exp"), int64_t{0}),
                  sexp(al_sym("=="), al_sym("di"), al_sym("int_d"))
                ),
                sexp(
                  al_sym("$x1"),
                  int64_t{63},
                  sexp(sexp(sexp(al_sym("trunc"), al_sym("i8"), int64_t{46})))
                )
              ),
              sexp(
                al_sym("$x1"),
                int64_t{63},
                sexp(
                  sexp(
                    sexp(
                      al_sym("load"),
                      al_sym("i8"),
                      al_sym("digs"),
                      sexp(al_sym("+"), al_sym("wp"), al_sym("di"))
                    )
                  )
                )
              ),
              sexp(al_sym("set!"), al_sym("di"), sexp(al_sym("+"), al_sym("di"), int64_t{1}))
            ),
            sexp(
              al_sym("$x11"),
              sexp(
                al_sym("and"),
                sexp(al_sym(">="), al_sym("exp"), int64_t{0}),
                sexp(al_sym("<="), al_sym("olen"), al_sym("int_d"))
              ),
              sexp(
                al_sym("while"),
                sexp(al_sym("<"), al_sym("di"), al_sym("int_d")),
                sexp(
                  al_sym("$x1"),
                  int64_t{63},
                  sexp(sexp(sexp(al_sym("trunc"), al_sym("i8"), int64_t{48})))
                ),
                sexp(al_sym("set!"), al_sym("di"), sexp(al_sym("+"), al_sym("di"), int64_t{1}))
              ),
              sexp(al_sym("$x4"), al_sym("buf"), al_sym("out"), int64_t{46}),
              sexp(
                al_sym("$x4"),
                al_sym("buf"),
                sexp(al_sym("+"), al_sym("out"), int64_t{1}),
                int64_t{48}
              ),
              sexp(al_sym("$x23"), al_sym("out"), int64_t{2})
            )
          ),
          sexp(al_sym("ret"), al_sym("out"))
        )
      )
    )
  );
}

/// Compact float, vector reduction, BLAS, and diet routines (part 13).
// local
[[nodiscard]] AlVal xa_air_rt_w1n_grpc_13() {
  return sexp(sexp(al_sym("routine"), "rt_w1n_ryu_diet", sexp(
    sexp(al_sym("$x7"), al_sym("abs_bits"), al_sym("sign")),
    sexp(al_sym("buf"), al_sym("ptr"))
  ), al_sym("i64"), sexp(
    al_sym("$x8"),
    sexp(
      al_sym("ieee_exp"),
      sexp(al_sym("shr"), al_sym("abs_bits"), int64_t{52}),
      al_sym("ieee_mant"),
      sexp(al_sym("and"), al_sym("abs_bits"), int64_t{4503599627370495LL}),
      al_sym("m2"),
      sexp(
        al_sym("select"),
        sexp(al_sym("=="), al_sym("ieee_exp"), int64_t{0}),
        al_sym("ieee_mant"),
        sexp(al_sym("or"), al_sym("ieee_mant"), int64_t{4503599627370496LL})
      ),
      al_sym("e2"),
      sexp(
        al_sym("-"),
        sexp(
          al_sym("select"),
          sexp(al_sym("=="), al_sym("ieee_exp"), int64_t{0}),
          int64_t{1},
          al_sym("ieee_exp")
        ),
        int64_t{1077}
      ),
      al_sym("mm_shift"),
      sexp(
        al_sym("select"),
        sexp(
          al_sym("or"),
          sexp(al_sym("!="), al_sym("ieee_mant"), int64_t{0}),
          sexp(al_sym("u<="), al_sym("ieee_exp"), int64_t{1})
        ),
        int64_t{1},
        int64_t{0}
      ),
      al_sym("even"),
      sexp(al_sym("xor"), sexp(al_sym("and"), al_sym("ieee_mant"), int64_t{1}), int64_t{1}),
      al_sym("mv"),
      sexp(al_sym("shl"), al_sym("m2"), int64_t{2}),
      al_sym("ix"),
      int64_t{0},
      al_sym("jj"),
      int64_t{0},
      al_sym("e10"),
      int64_t{0},
      al_sym("vr_tz"),
      int64_t{0},
      al_sym("vm_tz"),
      int64_t{0},
      al_sym("vp_adj"),
      int64_t{0}
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym(">="), al_sym("e2"), int64_t{0}),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("q"),
          sexp(
            al_sym("-"),
            sexp(al_sym("$x19"), al_sym("e2"), int64_t{78913}, int64_t{18}),
            sexp(
              al_sym("select"),
              sexp(al_sym(">"), al_sym("e2"), int64_t{3}),
              int64_t{1},
              int64_t{0}
            )
          )
        ),
        sexp(
          al_sym("$x10"),
          al_sym("ix"),
          al_sym("q"),
          al_sym("jj"),
          sexp(
            al_sym("+"),
            sexp(
              al_sym("-"),
              sexp(
                al_sym("+"),
                sexp(al_sym("$x19"), al_sym("q"), int64_t{1217359}, int64_t{19}),
                al_sym("q")
              ),
              al_sym("e2")
            ),
            int64_t{61}
          ),
          al_sym("e10"),
          al_sym("q")
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("<="), al_sym("q"), int64_t{21}),
          sexp(
            al_sym("$x12"),
            sexp(al_sym("call"), "rt_w1n_div5_pow_p", al_sym("mv"), int64_t{1}),
            sexp(
              al_sym("set!"),
              al_sym("vr_tz"),
              sexp(al_sym("call"), "rt_w1n_div5_pow_p", al_sym("mv"), al_sym("q"))
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("even"), int64_t{0}),
              sexp(
                al_sym("$x10"),
                al_sym("vm_tz"),
                sexp(
                  al_sym("call"),
                  "rt_w1n_div5_pow_p",
                  sexp(al_sym("-"), al_sym("mv"), sexp(al_sym("+"), int64_t{1}, al_sym("mm_shift"))),
                  al_sym("q")
                ),
                al_sym("vp_adj"),
                sexp(
                  al_sym("call"),
                  "rt_w1n_div5_pow_p",
                  sexp(al_sym("+"), al_sym("mv"), int64_t{2}),
                  al_sym("q")
                )
              )
            )
          )
        )
      ),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("ae2"),
          sexp(al_sym("-"), int64_t{0}, al_sym("e2")),
          al_sym("q"),
          sexp(
            al_sym("-"),
            sexp(al_sym("$x19"), al_sym("ae2"), int64_t{732923}, int64_t{20}),
            sexp(
              al_sym("select"),
              sexp(al_sym(">"), al_sym("ae2"), int64_t{1}),
              int64_t{1},
              int64_t{0}
            )
          ),
          al_sym("ii"),
          sexp(al_sym("-"), al_sym("ae2"), al_sym("q"))
        ),
        sexp(
          al_sym("$x10"),
          al_sym("ix"),
          al_sym("ii"),
          al_sym("jj"),
          sexp(
            al_sym("+"),
            sexp(
              al_sym("-"),
              al_sym("q"),
              sexp(al_sym("$x19"), al_sym("ii"), int64_t{1217359}, int64_t{19})
            ),
            int64_t{60}
          ),
          al_sym("e10"),
          sexp(al_sym("+"), al_sym("q"), al_sym("e2"))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("<="), al_sym("q"), int64_t{1}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("set!"), al_sym("vr_tz"), int64_t{1}),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("even"), int64_t{0}),
              sexp(al_sym("$x10"), al_sym("vm_tz"), int64_t{1}, al_sym("vp_adj"), int64_t{1})
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("q"), int64_t{63}),
            sexp(
              al_sym("$x13"),
              sexp(
                al_sym("and"),
                al_sym("mv"),
                sexp(al_sym("-"), sexp(al_sym("shl"), int64_t{1}, al_sym("q")), int64_t{1})
              ),
              sexp(al_sym("set!"), al_sym("vr_tz"), int64_t{1})
            )
          )
        )
      )
    ),
    sexp(
      al_sym("let-mv"),
      sexp(sexp(al_sym("elo"), al_sym("i64")), sexp(al_sym("ehi"), al_sym("i64"))),
      sexp(
        al_sym("call"),
        "rt_w1n_ryu_ent_cold",
        al_sym("ix"),
        sexp(
          al_sym("select"),
          sexp(al_sym(">="), al_sym("e2"), int64_t{0}),
          int64_t{1},
          int64_t{0}
        )
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("sh"), al_sym("i64"), sexp(al_sym("-"), int64_t{64}, al_sym("jj"))),
          sexp(
            al_sym("$x1"),
            int64_t{36},
            sexp(sexp(al_sym("mv"), al_sym("rl"), al_sym("rh"), al_sym("rm")))
          ),
          sexp(
            al_sym("$x2"),
            al_sym("vr"),
            sexp(al_sym("$x35"), al_sym("rm"), al_sym("rh"), al_sym("rl")),
            al_sym("mp"),
            sexp(al_sym("+"), al_sym("mv"), int64_t{2})
          ),
          sexp(
            al_sym("$x1"),
            int64_t{36},
            sexp(sexp(al_sym("mp"), al_sym("pl"), al_sym("ph"), al_sym("pm")))
          ),
          sexp(
            al_sym("$x2"),
            al_sym("vp"),
            sexp(
              al_sym("-"),
              sexp(al_sym("$x35"), al_sym("pm"), al_sym("ph"), al_sym("pl")),
              al_sym("vp_adj")
            ),
            al_sym("mn"),
            sexp(al_sym("-"), al_sym("mv"), sexp(al_sym("+"), int64_t{1}, al_sym("mm_shift")))
          ),
          sexp(
            al_sym("$x1"),
            int64_t{36},
            sexp(sexp(al_sym("mn"), al_sym("nl"), al_sym("nh"), al_sym("nm")))
          ),
          sexp(
            al_sym("$x2"),
            al_sym("vm"),
            sexp(al_sym("$x35"), al_sym("nm"), al_sym("nh"), al_sym("nl")),
            al_sym("removed"),
            int64_t{0},
            al_sym("last_rem"),
            int64_t{0},
            al_sym("m10"),
            int64_t{-3689348814741910323LL}
          )
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("=="), int64_t{1}, int64_t{1}),
          sexp(
            al_sym("$x9"),
            sexp(
              al_sym("qvp"),
              sexp(al_sym("$x17"), al_sym("vp"), al_sym("m10"), int64_t{3}),
              al_sym("qvm"),
              sexp(al_sym("$x17"), al_sym("vm"), al_sym("m10"), int64_t{3})
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("u<="), al_sym("qvp"), al_sym("qvm")),
              sexp(al_sym("break"))
            ),
            sexp(
              al_sym("$x8"),
              sexp(
                al_sym("vm_rem"),
                sexp(al_sym("$x18"), al_sym("vm"), al_sym("qvm"), int64_t{10}),
                al_sym("qvr"),
                sexp(al_sym("$x17"), al_sym("vr"), al_sym("m10"), int64_t{3}),
                al_sym("vr_rem"),
                sexp(al_sym("$x18"), al_sym("vr"), al_sym("qvr"), int64_t{10})
              ),
              sexp(
                al_sym("$x10"),
                al_sym("vm_tz"),
                sexp(
                  al_sym("select"),
                  sexp(al_sym("=="), al_sym("vm_rem"), int64_t{0}),
                  al_sym("vm_tz"),
                  int64_t{0}
                ),
                al_sym("vr_tz"),
                sexp(
                  al_sym("select"),
                  sexp(al_sym("=="), al_sym("last_rem"), int64_t{0}),
                  al_sym("vr_tz"),
                  int64_t{0}
                ),
                al_sym("last_rem"),
                al_sym("vr_rem"),
                al_sym("vr"),
                al_sym("qvr"),
                al_sym("vp"),
                al_sym("qvp"),
                al_sym("vm"),
                al_sym("qvm")
              ),
              sexp(
                al_sym("set!"),
                al_sym("removed"),
                sexp(al_sym("+"), al_sym("removed"), int64_t{1})
              )
            )
          )
        ),
        sexp(
          al_sym("$x12"),
          al_sym("vm_tz"),
          sexp(
            al_sym("while"),
            sexp(al_sym("=="), int64_t{1}, int64_t{1}),
            sexp(
              al_sym("$x8"),
              sexp(
                al_sym("qvm"),
                sexp(al_sym("$x17"), al_sym("vm"), al_sym("m10"), int64_t{3}),
                al_sym("vm_rem"),
                sexp(al_sym("$x18"), al_sym("vm"), al_sym("qvm"), int64_t{10})
              ),
              sexp(al_sym("$x12"), al_sym("vm_rem"), sexp(al_sym("break"))),
              sexp(
                al_sym("set!"),
                al_sym("vr_tz"),
                sexp(
                  al_sym("select"),
                  sexp(al_sym("=="), al_sym("last_rem"), int64_t{0}),
                  al_sym("vr_tz"),
                  int64_t{0}
                )
              ),
              sexp(
                al_sym("$x8"),
                sexp(
                  al_sym("qvr"),
                  sexp(al_sym("$x17"), al_sym("vr"), al_sym("m10"), int64_t{3}),
                  al_sym("vr_rem"),
                  sexp(al_sym("$x18"), al_sym("vr"), al_sym("qvr"), int64_t{10}),
                  al_sym("qvp"),
                  sexp(al_sym("$x17"), al_sym("vp"), al_sym("m10"), int64_t{3})
                ),
                sexp(
                  al_sym("$x10"),
                  al_sym("last_rem"),
                  al_sym("vr_rem"),
                  al_sym("vr"),
                  al_sym("qvr"),
                  al_sym("vp"),
                  al_sym("qvp"),
                  al_sym("vm"),
                  al_sym("qvm")
                ),
                sexp(
                  al_sym("set!"),
                  al_sym("removed"),
                  sexp(al_sym("+"), al_sym("removed"), int64_t{1})
                )
              )
            )
          )
        ),
        sexp(
          al_sym("$x15"),
          sexp(
            al_sym("and"),
            sexp(al_sym("!="), al_sym("vr_tz"), int64_t{0}),
            sexp(al_sym("=="), al_sym("last_rem"), int64_t{5}),
            sexp(al_sym("=="), sexp(al_sym("and"), al_sym("vr"), int64_t{1}), int64_t{0})
          ),
          al_sym("last_rem"),
          int64_t{4}
        ),
        sexp(
          al_sym("$x15"),
          sexp(
            al_sym("or"),
            sexp(
              al_sym("and"),
              sexp(al_sym("=="), al_sym("vr"), al_sym("vm")),
              sexp(
                al_sym("or"),
                sexp(al_sym("=="), al_sym("even"), int64_t{0}),
                sexp(al_sym("=="), al_sym("vm_tz"), int64_t{0})
              )
            ),
            sexp(al_sym("u>="), al_sym("last_rem"), int64_t{5})
          ),
          al_sym("vr"),
          sexp(al_sym("+"), al_sym("vr"), int64_t{1})
        ),
        sexp(
          al_sym("tailcall"),
          "rt_w1n_ryu_diet_emit",
          al_sym("vr"),
          sexp(al_sym("+"), al_sym("e10"), al_sym("removed")),
          al_sym("sign"),
          al_sym("buf")
        )
      )
    )
  )));
}

/// Combined numeric template table for w1_num routines (shared with lazy on-demand expansion).
[[nodiscard]] AlVal xa_air_rt_w1n_ntbl() {
  return al_append(xa_air_rt_w1n_ntmpl_1(), xa_air_rt_w1n_ntmpl_2());
}

/// Public shared symbol shorthand AIR template table reused across w1_num and w1_data_bytes.
[[nodiscard]] AlVal xa_air_rt_w1n_stmpl() {
  return xa_air_rt_w1n_stmpl_1();
}

/// Raw compact f64 ops and u64 format routine group for w1_num.
// local
[[nodiscard]] AlVal xa_air_rt_w1n_grpa_all() {
  return al_append(xa_air_rt_w1n_grpa_1(), al_append(xa_air_rt_w1n_grpa_2(), xa_air_rt_w1n_grpa_3()));
}

/// Raw compact Ryu formatting routine group for w1_num.
// local
[[nodiscard]] AlVal xa_air_rt_w1n_grpb_all() {
  return al_append(xa_air_rt_w1n_grpb_1(), al_append(xa_air_rt_w1n_grpb_2(), xa_air_rt_w1n_grpb_3()));
}

/// Raw compact float, vector reduction, BLAS, and diet routine group for w1_num.
// local
[[nodiscard]] AlVal xa_air_rt_w1n_grpc_all() {
  return al_append(xa_air_rt_w1n_grpc_1(), al_append(xa_air_rt_w1n_grpc_2(), al_append(xa_air_rt_w1n_grpc_3(), al_append(xa_air_rt_w1n_grpc_4(), al_append(xa_air_rt_w1n_grpc_5(), al_append(xa_air_rt_w1n_grpc_6(), al_append(xa_air_rt_w1n_grpc_7(), al_append(xa_air_rt_w1n_grpc_8(), al_append(xa_air_rt_w1n_grpc_9(), al_append(xa_air_rt_w1n_grpc_10(), al_append(xa_air_rt_w1n_grpc_11(), al_append(xa_air_rt_w1n_grpc_12(), xa_air_rt_w1n_grpc_13()))))))))))));
}

/// Public export returning Wave 1 Numerics Alien-S v2 routines (eagerly expanded).
[[nodiscard]] AlVal xa_air_rt_w1n_routines() {
  const auto nvec = xa_air_rt_w1n_fill_nmap(xa_air_rt_w1n_ntbl(), AlMap{});
  const auto smap = xa_air_rt_w1n_make_smap(xa_air_rt_w1n_stmpl());
  return al_append(xa_air_rt_w1n_expand_loop(xa_air_rt_w1n_grpa_all(), nvec, smap, nullptr), al_cons(xa_air_rt_w1n_parse_fixnum_fast_routine(), al_cons(xa_air_rt_w1n_scan_dec_exp_routine(), al_append(xa_air_rt_w1n_expand_loop(xa_air_rt_w1n_grpb_all(), nvec, smap, nullptr), al_append(xa_air_rt_w1n_big_routines(), xa_air_rt_w1n_expand_loop(xa_air_rt_w1n_grpc_all(), nvec, smap, nullptr))))));
}

/// Lazy Wave 1 Numerics routines: valid AIR headers with (xa-lazy-rt w1n it) bodies expanded only when reachable.
[[nodiscard]] AlVal xa_air_rt_w1n_routines_lazy() {
  const auto nvec = xa_air_rt_w1n_fill_nmap(xa_air_rt_w1n_ntbl(), AlMap{});
  return al_append(xa_air_rt_w1n_lazy_loop(xa_air_rt_w1n_grpa_all(), al_sym("w1n"), nvec, nullptr), al_cons(xa_air_rt_w1n_parse_fixnum_fast_routine(), al_cons(xa_air_rt_w1n_scan_dec_exp_routine(), al_append(xa_air_rt_w1n_lazy_loop(xa_air_rt_w1n_grpb_all(), al_sym("w1n"), nvec, nullptr), al_append(xa_air_rt_w1n_big_routines(), xa_air_rt_w1n_lazy_loop(xa_air_rt_w1n_grpc_all(), al_sym("w1n"), nvec, nullptr))))));
}


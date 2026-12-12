// [Alien pure view (cpp) | 105 fns, 0 structs | 0 effectful]
// effects: pmap=1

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
inline bool al_string_eq_at(const std::string& s, int64_t pos, const std::string& pat) {
  if (pos < 0 || static_cast<std::size_t>(pos) + pat.size() > s.size()) return false;
  return s.compare(static_cast<std::size_t>(pos), pat.size(), pat) == 0;
}

[[nodiscard]] AlVal xa_air_r2ss_emit_deps(auto wl, auto pm, auto acc, auto did, int64_t fuel);
[[nodiscard]] AlVal xa_air_r2ss_flush_ord(auto ks, auto pm, auto acc);
[[nodiscard]] AlVal xa_air_r2us_scan_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto b0_defs, auto cnt_m, auto best);
[[nodiscard]] AlVal xa_air_r2us_sc_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto fname);
[[nodiscard]] AlVal xa_air_r2us_hi_match_p(std::vector<AlVal> insts, int64_t i, int64_t n, auto pvar, int64_t pval, auto vt);
[[nodiscard]] int64_t xa_air_r2us_count_calls(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto fname, int64_t acc);
[[nodiscard]] int64_t xa_air_r2us_cc_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto fname, int64_t acc);
[[nodiscard]] AlVal xa_air_r2v_fop(auto op);
[[nodiscard]] AlVal xa_air_r2tc_find_inst(std::vector<AlVal> insts, int64_t i, int64_t n, auto fname, int64_t np, int64_t nret);
[[nodiscard]] AlVal xa_air_opt_r2_gvn_fn(auto fn);
[[nodiscard]] int64_t xa_air_r2t_uses_is(std::vector<AlVal> insts, int64_t i, int64_t n, auto vn, int64_t acc);
[[nodiscard]] AlVal xa_air_r2t_push_sp_succs(auto top, auto tas, std::vector<AlVal> blocks, auto blkidx, auto preds_m, auto wl);
[[nodiscard]] AlVal xa_air_r2t_push_refs(auto refs, std::vector<AlVal> blocks, auto blkidx, auto preds_m, auto wl);
[[nodiscard]] AlVal xa_air_opt_r2_tvec_clean_fn(auto fn);

/// Same-block `l.select` CSE and pure `i64`/`b1` def-near-use sinking.
// local
[[nodiscard]] AlVal xa_air_r2ss_cmp_p(auto op) {
  return (al_equal(op, "l.lt") ||
    al_equal(op, "l.le") ||
    al_equal(op, "l.gt") ||
    al_equal(op, "l.ge") ||
    al_equal(op, "l.eq") ||
    al_equal(op, "l.ne") ||
    al_equal(op, "l.ult") ||
    al_equal(op, "l.ule"));
}

// local
[[nodiscard]] int64_t xa_air_r2ss_count_sels(std::vector<AlVal> insts, int64_t i, int64_t n, int64_t ns) {
  if (i >= n) {
    return ns;
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto ds = xa_air_inst_dsts(ins);
    const auto hit = (al_equal(al_str(xa_air_inst_op(ins)), "l.select") &&
      al_is_pair(ds) &&
      al_is_null(al_tail(ds)) &&
      al_equal(al_str(xa_air_v_dst_type(al_head(ds))), "i64"));
    return xa_air_r2ss_count_sels(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      al_if(al_truthy(hit), [&]() { return al_fx_add(ns, int64_t{1}); }, [&]() { return ns; })
    );
  }
}

// local
[[nodiscard]] AlVal xa_air_r2ss_op_key(auto o) {
  const auto tg = xa_air_v_op_tag(o);
  if (al_eq(tg, al_sym("var"))) {
    return al_cat("v:", xa_air_v_op_arg1(o));
  } else if (al_eq(tg, al_sym("imm-i"))) {
    return al_cat("i:", al_str(xa_air_v_op_arg1(o)));
  } else {
    return nullptr;
  }
}

// local
[[nodiscard]] AlVal xa_air_r2ss_cse_sel(std::vector<AlVal> insts, int64_t i, int64_t n, auto seen, auto sub_m, auto acc, auto chg) {
  if (i >= n) {
    return al_list(
      al_if(al_truthy(chg), [&]() { return xa_air_list_to_vec(al_reverse(acc)); }, [&]() { return insts; }),
      sub_m,
      chg
    );
  } else {
    const auto ins0 = al_vec_ref(insts, i);
    const auto ins = [&]() -> AlVal {
      if (al_len(sub_m) == int64_t{0}) {
        return ins0;
      } else {
        return xa_air_mk_inst(
          xa_air_inst_dsts(ins0),
          xa_air_inst_op(ins0),
          xa_air_opt_subst_ops(xa_air_inst_args(ins0), sub_m, nullptr),
          xa_air_inst_facts(ins0),
          xa_air_inst_src(ins0),
          xa_air_inst_attrs(ins0)
        );
      }
    }();
    const auto op = al_str(xa_air_inst_op(ins));
    const auto as = xa_air_inst_args(ins);
    const auto ds = xa_air_inst_dsts(ins);
    if (al_equal(op, "l.select") &&
      al_is_pair(ds) &&
      al_is_null(al_tail(ds)) &&
      (xa_list_len(as) == int64_t{3}) &&
      al_is_null(xa_air_inst_facts(ins)) &&
      al_is_null(xa_air_inst_attrs(ins))) {
      const auto k0 = xa_air_r2ss_op_key(al_nth(int64_t{0}, as));
      const auto k1 = xa_air_r2ss_op_key(al_nth(int64_t{1}, as));
      const auto k2 = xa_air_r2ss_op_key(al_nth(int64_t{2}, as));
      if (al_is_null(k0) || al_is_null(k1) || al_is_null(k2)) {
        return xa_air_r2ss_cse_sel(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          seen,
          sub_m,
          al_cons(ins, acc),
          chg
        );
      } else {
        const auto sk = al_cat(al_str(xa_air_v_dst_type(al_head(ds))), al_cat("|", al_cat(k0, al_cat("|", al_cat(k1, al_cat("|", k2))))));
        const auto hit = al_get(seen, sk);
        if (!al_is_null(hit)) {
          return xa_air_r2ss_cse_sel(
            insts,
            al_fx_add(i, int64_t{1}),
            n,
            seen,
            al_put(sub_m, xa_air_v_dst_name(al_head(ds)), al_list(al_sym("var"), hit)),
            acc,
            true
          );
        } else {
          return xa_air_r2ss_cse_sel(
            insts,
            al_fx_add(i, int64_t{1}),
            n,
            al_put(seen, sk, xa_air_v_dst_name(al_head(ds))),
            sub_m,
            al_cons(ins, acc),
            chg
          );
        }
      }
    } else {
      return xa_air_r2ss_cse_sel(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        seen,
        sub_m,
        al_cons(ins, acc),
        chg
      );
    }
  }
}

/// Pure non-pointer scalar ops eligible for same-block & NCA def-near-use sinking.
[[nodiscard]] AlVal xa_air_r2ss_pure_sink_p(auto op, auto dty) {
  return al_and(
    (al_equal(dty, "i64") || al_equal(dty, "b1")),
    [&]() -> AlVal {
      return al_or(
        xa_air_r2ss_cmp_p(op),
        [&]() -> AlVal {
          return (al_equal(op, "l.sub") ||
            al_equal(op, "l.add") ||
            al_equal(op, "l.sar") ||
            al_equal(op, "l.shl") ||
            al_equal(op, "l.select"));
        }
      );
    }
  );
}

/// Non-safepoint non-call ops that only need their own operand deps flushed (everything else flushes all pending defs).
// local
[[nodiscard]] AlVal xa_air_r2ss_no_barrier_p(auto op) {
  return (al_equal(op, "l.storex") ||
    al_equal(op, "l.store") ||
    al_equal(op, "l.loadx") ||
    al_equal(op, "l.load") ||
    al_equal(op, "l.trunc") ||
    al_equal(op, "l.sext") ||
    al_equal(op, "l.zext") ||
    al_equal(op, "l.mul") ||
    al_equal(op, "l.and") ||
    al_equal(op, "l.or") ||
    al_equal(op, "l.xor") ||
    al_equal(op, "l.shl") ||
    al_equal(op, "l.sar"));
}

/// Sink pure `i64`/`b1` defs right before their first use in the same block; flush all pending defs at any call/safepoint.
/// Fail-closed: if the worklist fuel ever runs out (unreachable on acyclic SSA), return original `insts` unchanged.
// local
[[nodiscard]] AlVal xa_air_r2ss_sink_scan(std::vector<AlVal> insts, int64_t i, int64_t n, auto pend_m, auto order, auto acc, auto chg) {
  if (i >= n) {
    const auto tail = xa_air_r2ss_flush_ord(al_reverse(order), pend_m, acc);
    if (al_is_null(tail)) {
      return al_cons(insts, nullptr);
    } else {
      return al_cons(al_if(al_truthy(chg), [&]() { return xa_air_list_to_vec(al_reverse(tail)); }, [&]() { return insts; }), chg);
    }
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto ds = xa_air_inst_dsts(ins);
    const auto as = xa_air_inst_args(ins);
    const auto one = (al_is_pair(ds) && al_is_null(al_tail(ds)));
    const auto dn = al_if(al_truthy(one), [&]() { return xa_air_v_dst_name(al_head(ds)); }, [&]() { return nullptr; });
    const auto dty = al_if(al_truthy(one), [&]() { return al_str(xa_air_v_dst_type(al_head(ds))); }, [&]() { return ""; });
    if (al_truthy(one) &&
      al_truthy(xa_air_r2ss_pure_sink_p(op, dty)) &&
      al_is_null(xa_air_inst_facts(ins)) &&
      al_is_null(xa_air_inst_attrs(ins))) {
      return xa_air_r2ss_sink_scan(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        al_put(pend_m, dn, ins),
        al_cons(dn, order),
        acc,
        chg
      );
    } else if ((!al_truthy(xa_air_r2ss_no_barrier_p(op))) ||
      (!al_is_null(xa_air_inst_facts(ins))) ||
      (!al_is_null(xa_air_inst_attrs(ins)))) {
      const auto acc1 = xa_air_r2ss_flush_ord(al_reverse(order), pend_m, acc);
      if (al_is_null(acc1)) {
        return al_cons(insts, nullptr);
      } else {
        return xa_air_r2ss_sink_scan(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          AlMap{},
          nullptr,
          al_cons(ins, acc1),
          chg
        );
      }
    } else {
      const auto fl = xa_air_r2ss_emit_deps(
        as,
        pend_m,
        acc,
        nullptr,
        al_fx_add(al_fx_mul(int64_t{4}, al_len(pend_m)), int64_t{64})
      );
      if (al_is_null(fl)) {
        return al_cons(insts, nullptr);
      } else {
        return xa_air_r2ss_sink_scan(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          al_nth(int64_t{1}, fl),
          order,
          al_cons(ins, al_nth(int64_t{0}, fl)),
          al_or(chg, [&]() -> AlVal { return al_nth(int64_t{2}, fl); })
        );
      }
    }
  }
}

/// Emit all pending defs needed by `wl` in dependency order; returns `nil` if fuel is exhausted (fail-closed).
// local
[[nodiscard]] AlVal xa_air_r2ss_emit_deps(auto wl, auto pm, auto acc, auto did, int64_t fuel) {
  if (al_is_null(wl)) {
    return al_list(acc, pm, did);
  } else if (fuel <= int64_t{0}) {
    return nullptr;
  } else {
    const auto item = al_head(wl);
    const auto rest = al_tail(wl);
    if (al_is_pair(item) && al_eq(al_head(item), al_sym("emit"))) {
      const auto vn = al_tail(item);
      if (al_has(pm, vn)) {
        return xa_air_r2ss_emit_deps(
          rest,
          al_del(pm, vn),
          al_cons(al_get(pm, vn), acc),
          true,
          al_fx_sub(fuel, int64_t{1})
        );
      } else {
        return xa_air_r2ss_emit_deps(rest, pm, acc, did, fuel);
      }
    } else if (al_is_pair(item) && al_eq(xa_air_v_op_tag(item), al_sym("var"))) {
      const auto vn = xa_air_v_op_arg1(item);
      if (al_has(pm, vn)) {
        const auto pi = al_get(pm, vn);
        return xa_air_r2ss_emit_deps(
          xa_append_fast(xa_air_inst_args(pi), al_cons(al_cons(al_sym("emit"), vn), rest)),
          pm,
          acc,
          did,
          al_fx_sub(fuel, int64_t{1})
        );
      } else {
        return xa_air_r2ss_emit_deps(rest, pm, acc, did, fuel);
      }
    } else {
      return xa_air_r2ss_emit_deps(rest, pm, acc, did, fuel);
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_r2ss_flush_ord(auto ks, auto pm, auto acc) {
  if (al_is_null(ks)) {
    return acc;
  } else {
    const auto vn = al_head(ks);
    if (al_has(pm, vn)) {
      const auto r = xa_air_r2ss_emit_deps(
        al_list(al_list(al_sym("var"), vn)),
        pm,
        acc,
        nullptr,
        al_fx_add(al_fx_mul(int64_t{4}, al_len(pm)), int64_t{64})
      );
      if (al_is_null(r)) {
        return nullptr;
      } else {
        return xa_air_r2ss_flush_ord(al_tail(ks), al_nth(int64_t{1}, r), al_nth(int64_t{0}, r));
      }
    } else {
      return xa_air_r2ss_flush_ord(al_tail(ks), pm, acc);
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_r2ss_blks(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto sub_m, auto acc, auto chg) {
  if (b >= nb) {
    return al_list(xa_air_list_to_vec(al_reverse(acc)), sub_m, chg);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto iv = xa_air_blk_insts(blk);
    const auto ni = al_len(iv);
    if (xa_air_r2ss_count_sels(iv, int64_t{0}, ni, int64_t{0}) < int64_t{3}) {
      return xa_air_r2ss_blks(blocks, al_fx_add(b, int64_t{1}), nb, sub_m, al_cons(blk, acc), chg);
    } else {
      const auto cr = xa_air_r2ss_cse_sel(iv, int64_t{0}, ni, AlMap{}, AlMap{}, nullptr, nullptr);
      const auto sr = xa_air_r2ss_sink_scan(
        al_nth(int64_t{0}, cr),
        int64_t{0},
        al_len(al_nth(int64_t{0}, cr)),
        AlMap{},
        nullptr,
        nullptr,
        nullptr
      );
      const auto bchg = al_or(al_nth(int64_t{2}, cr), [&]() -> AlVal { return al_tail(sr); });
      const auto nblk = [&]() -> AlVal {
        if (al_truthy(bchg)) {
          return xa_air_mk_blk(
            b,
            xa_air_blk_name(blk),
            xa_air_blk_params(blk),
            al_head(sr),
            xa_air_blk_term(blk),
            xa_air_blk_attrs(blk)
          );
        } else {
          return blk;
        }
      }();
      const auto sm1 = al_if((al_len(al_nth(int64_t{1}, cr)) == int64_t{0}), [&]() { return sub_m; }, [&]() { return xa_air_r2m_merge_map(al_map_keys(al_nth(int64_t{1}, cr)), al_nth(int64_t{1}, cr), sub_m); });
      return xa_air_r2ss_blks(
        blocks,
        al_fx_add(b, int64_t{1}),
        nb,
        sm1,
        al_cons(nblk, acc),
        al_or(chg, [&]() -> AlVal { return bchg; })
      );
    }
  }
}

/// Runs R2 typed-vector/counted-loop cleanups, GC-safe commutative GVN, and same-block `l.select` CSE + sinking.
[[nodiscard]] AlVal xa_air_opt_r2_sched_sel_fn(auto fn) {
  const auto fn0 = xa_air_opt_r2_gvn_fn(xa_air_opt_r2_tvec_clean_fn(fn));
  if ((!al_truthy(xa_air_opt_loop_enabled_p(fn0))) ||
    al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(fn0), "ffi-export"))) {
    return fn0;
  } else {
    const auto blocks = xa_air_fn_blocks(fn0);
    const auto nb = al_len(blocks);
    const auto r = xa_air_r2ss_blks(blocks, int64_t{0}, nb, AlMap{}, nullptr, nullptr);
    if (!(al_truthy(al_nth(int64_t{2}, r)))) {
      return fn0;
    } else {
      const auto blks1 = al_nth(int64_t{0}, r);
      const auto sm = al_nth(int64_t{1}, r);
      if ((al_len(sm) > int64_t{0}) && (!(al_truthy(xa_air_r2u_facts_clean_p(fn0, blocks, sm))))) {
        return fn0;
      } else {
        const auto blks2 = al_if((al_len(sm) == int64_t{0}), [&]() { return blks1; }, [&]() { return xa_air_opt_apply_subst_blks(blks1, int64_t{0}, nb, sm, nullptr); });
        return xa_air_opt_rebuild_fn(fn0, blks2);
      }
    }
  }
}

/// Entry-invariant branch unswitching for compact (`nb <= 24`) self-recursive functions.
// local
[[nodiscard]] AlVal xa_air_r2us_find_pred(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto b0_defs, auto cnt_m, auto best) {
  if (b >= nb) {
    return best;
  } else {
    const auto iv = xa_air_blk_insts(al_vec_ref(blocks, b));
    const auto r = xa_air_r2us_scan_insts(iv, int64_t{0}, al_len(iv), b0_defs, cnt_m, best);
    return xa_air_r2us_find_pred(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      b0_defs,
      al_head(r),
      al_tail(r)
    );
  }
}

// local
[[nodiscard]] AlVal xa_air_r2us_scan_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto b0_defs, auto cnt_m, auto best) {
  if (i >= n) {
    return al_cons(cnt_m, best);
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto as = xa_air_inst_args(ins);
    const auto ok = al_and(
      (al_equal(op, "l.ge") || al_equal(op, "l.eq")),
      [&]() -> AlVal {
        return al_and(
          (xa_list_len(as) == int64_t{2}),
          [&]() -> AlVal {
            return al_and(
              al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("var")),
              [&]() -> AlVal {
                return al_and(
                  al_has(b0_defs, xa_air_v_op_arg1(al_nth(int64_t{0}, as))),
                  [&]() -> AlVal {
                    return al_and(
                      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("imm-i")),
                      [&]() -> AlVal {
                        return xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(int64_t{1}, as)));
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
    if (!al_truthy(ok)) {
      return xa_air_r2us_scan_insts(insts, al_fx_add(i, int64_t{1}), n, b0_defs, cnt_m, best);
    } else {
      const auto k = al_cat(op, al_cat(":", al_cat(xa_air_v_op_arg1(al_nth(int64_t{0}, as)), al_cat(":", al_str(xa_air_v_op_arg1(al_nth(int64_t{1}, as)))))));
      const auto nc = [&]() -> AlVal {
        const auto o = al_get(cnt_m, k);
        if (al_is_null(o)) {
          return int64_t{1};
        } else {
          return al_fx_add(o, int64_t{1});
        }
      }();
      const auto nbest = [&]() -> AlVal {
        if ((nc >= int64_t{2}) && (al_is_null(best) || (nc > al_nth(int64_t{0}, best)))) {
          return al_list(
            nc,
            op,
            xa_air_v_op_arg1(al_nth(int64_t{0}, as)),
            xa_air_v_op_arg1(al_nth(int64_t{1}, as))
          );
        } else {
          return best;
        }
      }();
      return xa_air_r2us_scan_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        b0_defs,
        al_put(cnt_m, k, nc),
        nbest
      );
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_r2us_has_selfcall(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto fname) {
  if (b >= nb) {
    return nullptr;
  } else {
    const auto iv = xa_air_blk_insts(al_vec_ref(blocks, b));
    const auto n = al_len(iv);
    if (al_truthy(xa_air_r2us_sc_insts(iv, int64_t{0}, n, fname))) {
      return true;
    } else {
      return xa_air_r2us_has_selfcall(blocks, al_fx_add(b, int64_t{1}), nb, fname);
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_r2us_sc_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto fname) {
  if (i >= n) {
    return nullptr;
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto as = xa_air_inst_args(ins);
    if ((al_equal(op, "call") || al_equal(op, "call.u")) &&
      al_is_pair(as) &&
      al_eq(xa_air_v_op_tag(al_head(as)), al_sym("imm-sym")) &&
      al_equal(al_str(xa_air_v_op_arg1(al_head(as))), fname)) {
      return true;
    } else {
      return xa_air_r2us_sc_insts(insts, al_fx_add(i, int64_t{1}), n, fname);
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_r2us_fold_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto pop, auto pvar, int64_t pval, int64_t truth, auto acc) {
  if (i >= n) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto as = xa_air_inst_args(ins);
    const auto ds = xa_air_inst_dsts(ins);
    const auto hit = (al_equal(op, pop) &&
      al_is_pair(ds) &&
      al_is_null(al_tail(ds)) &&
      (xa_list_len(as) == int64_t{2}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, as)), pvar) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("imm-i")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, as)), pval));
    const auto nins = [&]() -> AlVal {
      if (al_truthy(hit)) {
        return xa_air_mk_inst(
          ds,
          "l.eq",
          al_if((truth == int64_t{1}), [&]() { return al_list(al_list(al_sym("imm-i"), int64_t{0}), al_list(al_sym("imm-i"), int64_t{0})); }, [&]() { return al_list(al_list(al_sym("imm-i"), int64_t{0}), al_list(al_sym("imm-i"), int64_t{1})); }),
          xa_air_inst_facts(ins),
          xa_air_inst_src(ins),
          xa_air_inst_attrs(ins)
        );
      } else {
        return ins;
      }
    }();
    return xa_air_r2us_fold_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      pop,
      pvar,
      pval,
      truth,
      al_cons(nins, acc)
    );
  }
}

// local
[[nodiscard]] AlVal xa_air_r2us_clone_rest(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto vren, auto bset_n, auto sfx, auto pop, auto pvar, int64_t pval, auto acc) {
  if (b >= nb) {
    return al_reverse(acc);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto bn = al_cat(al_str(xa_air_blk_name(blk)), sfx);
    const auto nps = xa_air_r2u_ren_dsts(xa_air_blk_params(blk), vren, nullptr);
    const auto is0 = xa_air_r2us_fold_insts(
      xa_air_blk_insts(blk),
      int64_t{0},
      al_len(xa_air_blk_insts(blk)),
      pop,
      pvar,
      pval,
      int64_t{1},
      nullptr
    );
    const auto nis = xa_air_r2u_ren_insts(is0, int64_t{0}, al_len(is0), vren, bset_n, "", "", sfx, nullptr);
    const auto tm = xa_air_blk_term(blk);
    const auto ntm = [&]() -> AlVal {
      if (al_is_null(tm)) {
        return nullptr;
      } else {
        return xa_air_mk_term(
          xa_air_term_op(tm),
          xa_air_r2u_ren_ops(xa_air_term_args(tm), vren, bset_n, "", "", sfx, nullptr),
          xa_air_term_src(tm),
          xa_air_term_attrs(tm)
        );
      }
    }();
    return xa_air_r2us_clone_rest(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      vren,
      bset_n,
      sfx,
      pop,
      pvar,
      pval,
      al_cons(xa_air_mk_blk(int64_t{-1}, bn, nps, nis, ntm, xa_air_blk_attrs(blk)), acc)
    );
  }
}

// local
[[nodiscard]] AlVal xa_air_r2us_fold_false(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto pop, auto pvar, int64_t pval, auto acc) {
  if (b >= nb) {
    return al_reverse(acc);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto nis = xa_air_r2us_fold_insts(
      xa_air_blk_insts(blk),
      int64_t{0},
      al_len(xa_air_blk_insts(blk)),
      pop,
      pvar,
      pval,
      int64_t{0},
      nullptr
    );
    return xa_air_r2us_fold_false(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      pop,
      pvar,
      pval,
      al_cons(xa_air_mk_blk(
        b,
        xa_air_blk_name(blk),
        xa_air_blk_params(blk),
        nis,
        xa_air_blk_term(blk),
        xa_air_blk_attrs(blk)
      ), acc)
    );
  }
}

// local
[[nodiscard]] AlVal xa_air_r2us_dset(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto dset, auto bset_n) {
  if (b >= nb) {
    return al_cons(dset, bset_n);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto iv = xa_air_blk_insts(blk);
    const auto d1 = xa_air_opt_loop_dset(
      xa_air_blk_params(blk),
      xa_air_opt_loop_dset_insts(iv, int64_t{0}, al_len(iv), dset)
    );
    return xa_air_r2us_dset(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      d1,
      al_put(bset_n, al_str(xa_air_blk_name(blk)), true)
    );
  }
}

/// Check whether `pvar` is `i64` and (`pop == "l.eq"` or `pop == "l.ge"` with `(range _ hi)` where `pval == hi * 8`),
/// proving `pvar == pval` identically on the true arm!
// local
[[nodiscard]] AlVal xa_air_r2us_exact_const_p(auto pop, auto pvar, int64_t pval, auto b0, auto vt) {
  return al_and(
    al_equal(al_str(xa_air_v_val_type(pvar, vt)), "i64"),
    [&]() -> AlVal {
      return [&]() -> AlVal {
        if (al_equal(pop, "l.eq")) {
          return true;
        } else if (al_equal(pop, "l.ge")) {
          const auto iv = xa_air_blk_insts(b0);
          const auto n = al_len(iv);
          return xa_air_r2us_hi_match_p(iv, int64_t{0}, n, pvar, pval, vt);
        } else {
          return nullptr;
        }
      }();
    }
  );
}

// local
[[nodiscard]] AlVal xa_air_r2us_hi_match_p(std::vector<AlVal> insts, int64_t i, int64_t n, auto pvar, int64_t pval, auto vt) {
  if (i >= n) {
    return nullptr;
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto ds = xa_air_inst_dsts(ins);
    const auto as = xa_air_inst_args(ins);
    if (al_is_pair(ds) &&
      al_is_null(al_tail(ds)) &&
      al_equal(xa_air_v_dst_name(al_head(ds)), pvar) &&
      al_equal(al_str(xa_air_inst_op(ins)), "l.val.bits") &&
      al_is_pair(as) &&
      al_eq(xa_air_v_op_tag(al_head(as)), al_sym("var"))) {
      const auto fs = xa_air_v_val_facts(xa_air_v_op_arg1(al_head(as)), vt);
      const auto rg = al_if(al_truthy(xa_air_opt_tags_has_p(fs, "fix")), [&]() { return xa_air_opt_bw_range_fact(fs); }, [&]() { return nullptr; });
      return al_and(
        (!al_is_null(rg)),
        [&]() -> AlVal {
          return al_and(
            xa_air_s3_fixnum_p(al_tail(rg)),
            [&]() -> AlVal {
              return al_equal((al_tail(rg) * int64_t{8}), pval);
            }
          );
        }
      );
    } else {
      return xa_air_r2us_hi_match_p(insts, al_fx_add(i, int64_t{1}), n, pvar, pval, vt);
    }
  }
}

/// Also propagate `pvar == pval` through pure `b0` derived defs (`l.sar pvar 3`, `l.add pvar k`, `l.sub pvar k`) on the true arm!
// local
[[nodiscard]] AlVal xa_air_r2us_b0_const_map(std::vector<AlVal> insts, int64_t i, int64_t n, auto sm) {
  if (i >= n) {
    return sm;
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto ds = xa_air_inst_dsts(ins);
    const auto as = xa_air_inst_args(ins);
    const auto one = (al_is_pair(ds) &&
      al_is_null(al_tail(ds)) &&
      (xa_list_len(as) == int64_t{2}) &&
      al_is_null(xa_air_inst_facts(ins)) &&
      al_is_null(xa_air_inst_attrs(ins)));
    const auto dn = al_if(al_truthy(one), [&]() { return xa_air_v_dst_name(al_head(ds)); }, [&]() { return ""; });
    const auto a0 = [&]() -> AlVal {
      if (al_truthy(one)) {
        const auto o = al_nth(int64_t{0}, as);
        if (al_eq(xa_air_v_op_tag(o), al_sym("imm-i"))) {
          return xa_air_v_op_arg1(o);
        } else if (al_eq(xa_air_v_op_tag(o), al_sym("var")) && al_has(sm, xa_air_v_op_arg1(o))) {
          return xa_air_v_op_arg1(al_get(sm, xa_air_v_op_arg1(o)));
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    }();
    const auto a1 = [&]() -> AlVal {
      if (al_truthy(one)) {
        const auto o = al_nth(int64_t{1}, as);
        if (al_eq(xa_air_v_op_tag(o), al_sym("imm-i"))) {
          return xa_air_v_op_arg1(o);
        } else if (al_eq(xa_air_v_op_tag(o), al_sym("var")) && al_has(sm, xa_air_v_op_arg1(o))) {
          return xa_air_v_op_arg1(al_get(sm, xa_air_v_op_arg1(o)));
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    }();
    const auto kv = [&]() -> AlVal {
      if (al_is_null(a0) ||
        al_is_null(a1) ||
        (!al_truthy(xa_air_s3_fixnum_p(a0))) ||
        (!al_truthy(xa_air_s3_fixnum_p(a1)))) {
        return nullptr;
      } else if (al_equal(op, "l.sar") && (a1 >= int64_t{0}) && (a1 <= int64_t{30})) {
        return xa_air_dp_sar_exact(a0, a1);
      } else if (al_equal(op, "l.add") &&
        (a0 >= int64_t{-1000000000}) &&
        (a0 <= int64_t{1000000000}) &&
        (a1 >= int64_t{-1000000000}) &&
        (a1 <= int64_t{1000000000})) {
        return (a0 + a1);
      } else if (al_equal(op, "l.sub") &&
        (a0 >= int64_t{-1000000000}) &&
        (a0 <= int64_t{1000000000}) &&
        (a1 >= int64_t{-1000000000}) &&
        (a1 <= int64_t{1000000000})) {
        return (a0 - a1);
      } else {
        return nullptr;
      }
    }();
    return xa_air_r2us_b0_const_map(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      al_if(al_is_null(kv), [&]() { return sm; }, [&]() { return al_put(sm, dn, al_list(al_sym("imm-i"), kv)); })
    );
  }
}

// local
[[nodiscard]] AlVal xa_air_r2us_sub_blks(auto blks, auto sm, auto acc) {
  if (al_is_null(blks)) {
    return al_reverse(acc);
  } else {
    const auto blk = al_head(blks);
    const auto iv = xa_air_blk_insts(blk);
    const auto tm = xa_air_blk_term(blk);
    const auto ni = xa_air_r2rl_sub_insts(iv, sm);
    const auto nt = [&]() -> AlVal {
      if (al_is_null(tm)) {
        return nullptr;
      } else {
        return xa_air_mk_term(
          xa_air_term_op(tm),
          xa_air_opt_subst_ops(xa_air_term_args(tm), sm, nullptr),
          xa_air_term_src(tm),
          xa_air_term_attrs(tm)
        );
      }
    }();
    return xa_air_r2us_sub_blks(
      al_tail(blks),
      sm,
      al_cons(xa_air_mk_blk(
        xa_air_blk_id(blk),
        xa_air_blk_name(blk),
        xa_air_blk_params(blk),
        ni,
        nt,
        xa_air_blk_attrs(blk)
      ), acc)
    );
  }
}

/// Allow `nb <= 96` when the folded true arm eliminates self-calls and stays compact (`nb1 <= nb + 32`, e.g. `c == 7` frameless leaf!).
[[nodiscard]] AlVal xa_air_opt_r2_unswitch_leaf_fn(auto fn) {
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = al_len(blocks);
  const auto at = xa_air_fn_attrs(fn);
  if ((!al_truthy(xa_air_opt_loop_enabled_p(fn))) ||
    al_truthy(xa_air_v_has_attr_p(at, "opt-size")) ||
    al_truthy(xa_air_v_has_attr_p(at, "wproof-body")) ||
    (nb < int64_t{4}) ||
    (nb > int64_t{96}) ||
    al_truthy(xa_air_opt_has_handler_p(blocks, int64_t{0}, nb)) ||
    (!(al_truthy(xa_air_r2us_has_selfcall(blocks, int64_t{1}, nb, al_str(xa_air_fn_name(fn))))))) {
    return fn;
  } else {
    const auto b0 = al_at_c<0>(blocks);
    const auto tm0 = xa_air_blk_term(b0);
    const auto top0 = al_if(al_is_null(tm0), [&]() { return ""; }, [&]() { return al_str(xa_air_term_op(tm0)); });
    if ((!(al_equal(top0, "jump") || al_equal(top0, "br"))) ||
      (!al_is_null(xa_air_term_attrs(tm0))) ||
      al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(b0), "loop-header"))) {
      return fn;
    } else {
      const auto b0_defs = xa_air_opt_loop_dset(
        xa_air_blk_params(b0),
        xa_air_opt_loop_dset_insts(
          xa_air_blk_insts(b0),
          int64_t{0},
          al_len(xa_air_blk_insts(b0)),
          AlMap{}
        )
      );
      const auto best = xa_air_r2us_find_pred(blocks, int64_t{1}, nb, b0_defs, AlMap{}, nullptr);
      if (al_is_null(best)) {
        return fn;
      } else {
        const auto pop = al_nth(int64_t{1}, best);
        const auto pvar = al_nth(int64_t{2}, best);
        const auto pval = al_nth(int64_t{3}, best);
        const auto vt = xa_air_fn_valtbl(fn);
        const auto bi = xa_air_fn_blkidx(fn);
        const auto cnm = xa_air_opt_loop_fresh_blk("_r2us_c", "", int64_t{0}, vt, AlMap{});
        const auto b0f_nm = xa_air_opt_loop_fresh_blk("us_f0_", "", int64_t{0}, bi, AlMap{});
        const auto b0t_nm = xa_air_opt_loop_fresh_blk("us_t0_", "", int64_t{0}, bi, al_put(AlMap{}, b0f_nm, true));
        const auto db = xa_air_r2us_dset(blocks, int64_t{1}, nb, AlMap{}, AlMap{});
        const auto bset_n = al_tail(db);
        const auto tsm = [&]() -> AlVal {
          if (al_truthy(xa_air_r2us_exact_const_p(pop, pvar, pval, b0, vt))) {
            return xa_air_r2us_b0_const_map(
              xa_air_blk_insts(b0),
              int64_t{0},
              al_len(xa_air_blk_insts(b0)),
              al_put(AlMap{}, pvar, al_list(al_sym("imm-i"), pval))
            );
          } else {
            return AlMap{};
          }
        }();
        if (!(al_truthy(xa_air_r2u_facts_clean_p(
          fn,
          blocks,
          xa_air_r2m_merge_map(al_map_keys(tsm), tsm, al_head(db))
        )))) {
          return fn;
        } else {
          const auto vt1 = al_put(vt, cnm, true);
          const auto bi1 = al_put(al_put(bi, b0f_nm, true), b0t_nm, true);
          const auto sfx = xa_air_r2_pick_sfx(
            "_ust",
            al_map_keys(al_head(db)),
            al_map_keys(bset_n),
            vt1,
            bi1,
            int64_t{0}
          );
          const auto vren = xa_air_r2u_build_vren(al_map_keys(al_head(db)), sfx, AlMap{});
          const auto b0_is = xa_air_list_to_vec(
            xa_append_fast(
              al_reverse(xa_air_opt_gvn_prefix(
                xa_air_blk_insts(b0),
                int64_t{0},
                al_len(xa_air_blk_insts(b0)),
                nullptr
              )),
              al_list(
                xa_air_mk_inst(
                  al_list(al_list(cnm, "b1")),
                  pop,
                  al_list(al_list(al_sym("var"), pvar), al_list(al_sym("imm-i"), pval)),
                  nullptr,
                  nullptr,
                  nullptr
                )
              )
            )
          );
          const auto f_blks = xa_air_r2us_fold_false(blocks, int64_t{1}, nb, pop, pvar, pval, nullptr);
          const auto t_blks0 = xa_air_r2us_clone_rest(
            blocks,
            int64_t{1},
            nb,
            vren,
            bset_n,
            sfx,
            pop,
            pvar,
            pval,
            nullptr
          );
          const auto t_blks = al_if((al_len(tsm) > int64_t{0}), [&]() { return xa_air_r2us_sub_blks(t_blks0, tsm, nullptr); }, [&]() { return t_blks0; });
          const auto all_blks = [&]() -> AlVal {
            if (al_equal(top0, "jump")) {
              const auto t_ref = al_head(xa_air_term_args(tm0));
              const auto t_ref_cl = al_list(
                al_sym("blk-ref"),
                al_cat(al_str(xa_air_v_op_arg1(t_ref)), sfx),
                al_nth(int64_t{2}, t_ref)
              );
              const auto nb0 = xa_air_mk_blk(
                int64_t{0},
                xa_air_blk_name(b0),
                xa_air_blk_params(b0),
                b0_is,
                xa_air_mk_term(
                  "br",
                  al_list(al_list(al_sym("var"), cnm), t_ref_cl, t_ref),
                  xa_air_term_src(tm0),
                  nullptr
                ),
                xa_air_blk_attrs(b0)
              );
              return al_cons(nb0, xa_append_fast(f_blks, t_blks));
            } else {
              const auto nb0 = xa_air_mk_blk(
                int64_t{0},
                xa_air_blk_name(b0),
                xa_air_blk_params(b0),
                b0_is,
                xa_air_mk_term(
                  "br",
                  al_list(
                    al_list(al_sym("var"), cnm),
                    al_list(al_sym("blk-ref"), b0t_nm, nullptr),
                    al_list(al_sym("blk-ref"), b0f_nm, nullptr)
                  ),
                  xa_air_term_src(tm0),
                  nullptr
                ),
                xa_air_blk_attrs(b0)
              );
              const auto b0f = xa_air_mk_blk(int64_t{-1}, b0f_nm, nullptr, xa_air_list_to_vec(nullptr), tm0, nullptr);
              const auto b0t = xa_air_mk_blk(
                int64_t{-1},
                b0t_nm,
                nullptr,
                xa_air_list_to_vec(nullptr),
                xa_air_mk_term(
                  "br",
                  xa_air_r2u_ren_ops(xa_air_term_args(tm0), vren, bset_n, "", "", sfx, nullptr),
                  xa_air_term_src(tm0),
                  nullptr
                ),
                nullptr
              );
              return al_cons(nb0, al_cons(b0f, al_cons(b0t, xa_append_fast(f_blks, t_blks))));
            }
          }();
          const auto f1 = xa_air_opt_l_fn_core(xa_air_opt_rebuild_fn(fn, xa_air_list_to_vec(all_blks)));
          if ((al_len(xa_air_fn_blocks(f1)) <= al_fx_add(nb, int64_t{32})) &&
            (xa_air_r2us_count_calls(
              xa_air_fn_blocks(f1),
              int64_t{0},
              al_len(xa_air_fn_blocks(f1)),
              al_str(xa_air_fn_name(fn)),
              int64_t{0}
            ) <= xa_air_r2us_count_calls(blocks, int64_t{0}, nb, al_str(xa_air_fn_name(fn)), int64_t{0}))) {
            return f1;
          } else {
            return fn;
          }
        }
      }
    }
  }
}

/// Correlated-branch jump threading across 0/1-param `(l.eq x K)` join blocks (stops at handlers & `inst-tgts`).
// local
[[nodiscard]] AlVal xa_air_r2jt_facts(int64_t b, auto blocks, auto idom, auto pred_cnt, auto def_m, auto inst_tgts, auto eq_m, auto ne_m, int64_t fuel) {
  if ((b <= int64_t{0}) ||
    (fuel <= int64_t{0}) ||
    al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(al_vec_ref(blocks, b)), "handler")) ||
    al_has(inst_tgts, al_str(xa_air_blk_name(al_vec_ref(blocks, b))))) {
    return al_cons(eq_m, ne_m);
  } else {
    const auto p = al_get(idom, b);
    if (al_is_null(p) || (p == b)) {
      return al_cons(eq_m, ne_m);
    } else {
      const auto pblk = al_vec_ref(blocks, p);
      const auto bnm = al_str(xa_air_blk_name(al_vec_ref(blocks, b)));
      const auto tm = xa_air_blk_term(pblk);
      const auto tas = [&]() -> AlVal {
        if (al_equal(al_get(pred_cnt, b), int64_t{1}) &&
          (!al_is_null(tm)) &&
          al_equal(al_str(xa_air_term_op(tm)), "br")) {
          return xa_air_term_args(tm);
        } else {
          return nullptr;
        }
      }();
      const auto ok = ((xa_list_len(tas) >= int64_t{3}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, tas)), al_sym("var")) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, tas)), al_sym("blk-ref")) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, tas)), al_sym("blk-ref")) &&
        (!(al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{1}, tas))), al_str(xa_air_v_op_arg1(al_nth(int64_t{2}, tas)))))));
      const auto is_t = al_and(
        ok,
        [&]() -> AlVal {
          return al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{1}, tas))), bnm);
        }
      );
      const auto is_f = al_and(
        ok,
        [&]() -> AlVal {
          return al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{2}, tas))), bnm);
        }
      );
      const auto ci = al_if((al_truthy(is_t) || al_truthy(is_f)), [&]() { return al_get(def_m, xa_air_v_op_arg1(al_nth(int64_t{0}, tas))); }, [&]() { return nullptr; });
      const auto cop = al_if(al_is_null(ci), [&]() { return ""; }, [&]() { return al_str(xa_air_inst_op(ci)); });
      const auto cas = al_if(al_is_null(ci), [&]() { return nullptr; }, [&]() { return xa_air_inst_args(ci); });
      const auto ceq = al_and(
        (al_equal(cop, "l.eq") || al_equal(cop, "l.ne")),
        [&]() -> AlVal {
          return al_and(
            (xa_list_len(cas) == int64_t{2}),
            [&]() -> AlVal {
              return al_and(
                al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, cas)), al_sym("var")),
                [&]() -> AlVal {
                  return al_and(
                    al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, cas)), al_sym("imm-i")),
                    [&]() -> AlVal {
                      return xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(int64_t{1}, cas)));
                    }
                  );
                }
              );
            }
          );
        }
      );
      const auto vn = al_if(al_truthy(ceq), [&]() { return xa_air_v_op_arg1(al_nth(int64_t{0}, cas)); }, [&]() { return nullptr; });
      const auto kv = al_if(al_truthy(ceq), [&]() { return xa_air_v_op_arg1(al_nth(int64_t{1}, cas)); }, [&]() { return int64_t{0}; });
      const auto holds_eq = al_and(
        ceq,
        [&]() -> AlVal {
          return al_or(
            al_and(is_t, [&]() -> AlVal { return al_equal(cop, "l.eq"); }),
            [&]() -> AlVal {
              return al_and(is_f, [&]() -> AlVal { return al_equal(cop, "l.ne"); });
            }
          );
        }
      );
      const auto holds_ne = al_and(
        ceq,
        [&]() -> AlVal {
          return al_or(
            al_and(is_f, [&]() -> AlVal { return al_equal(cop, "l.eq"); }),
            [&]() -> AlVal {
              return al_and(is_t, [&]() -> AlVal { return al_equal(cop, "l.ne"); });
            }
          );
        }
      );
      const auto em1 = al_if((al_truthy(holds_eq) && (!(al_has(eq_m, vn)))), [&]() { return al_put(eq_m, vn, kv); }, [&]() { return eq_m; });
      const auto nm1 = al_if(al_truthy(holds_ne), [&]() { return al_put(ne_m, al_cat(vn, al_cat(":", al_str(kv))), true); }, [&]() { return ne_m; });
      return xa_air_r2jt_facts(
        p,
        blocks,
        idom,
        pred_cnt,
        def_m,
        inst_tgts,
        em1,
        nm1,
        al_fx_sub(fuel, int64_t{1})
      );
    }
  }
}

/// Match a 1-instruction `(l.eq x (i K))` + `br` join block `J` (0/1 param; no `inst-tgts`, no `term-attrs`, no facts/escape).
// local
[[nodiscard]] AlVal xa_air_r2jt_match_join(auto fn, auto jblk, int64_t jid, auto blocks, int64_t nb, auto inst_tgts) {
  const auto iv = xa_air_blk_insts(jblk);
  const auto tm = xa_air_blk_term(jblk);
  const auto jat = xa_air_blk_attrs(jblk);
  const auto jps = xa_air_blk_params(jblk);
  if ((!(al_len(iv) == int64_t{1})) ||
    al_is_null(tm) ||
    (!(al_equal(al_str(xa_air_term_op(tm)), "br"))) ||
    (!al_is_null(xa_air_term_attrs(tm))) ||
    al_has(inst_tgts, al_str(xa_air_blk_name(jblk))) ||
    al_truthy(xa_air_v_has_attr_p(jat, "handler")) ||
    al_truthy(xa_air_v_has_attr_p(jat, "loop-header")) ||
    (al_is_pair(jps) && al_is_pair(al_tail(jps)))) {
    return nullptr;
  } else {
    const auto ci = al_at_c<0>(iv);
    const auto ds = xa_air_inst_dsts(ci);
    const auto cas = xa_air_inst_args(ci);
    const auto tas = xa_air_term_args(tm);
    const auto p0 = al_if(al_is_pair(jps), [&]() { return xa_air_v_param_name(al_head(jps)); }, [&]() { return nullptr; });
    const auto cd = al_if((al_is_pair(ds) && al_is_null(al_tail(ds))), [&]() { return xa_air_v_dst_name(al_head(ds)); }, [&]() { return nullptr; });
    const auto esc_d = [&]() -> AlVal {
      if (al_is_null(cd)) {
        return AlMap{};
      } else if (al_is_null(p0)) {
        return al_put(AlMap{}, cd, true);
      } else {
        return al_put(al_put(AlMap{}, p0, true), cd, true);
      }
    }();
    const auto p0_ok = al_and(
      (!al_is_null(cd)),
      [&]() -> AlVal {
        return al_and(
          al_is_null(xa_air_inst_facts(ci)),
          [&]() -> AlVal {
            return al_and(
              xa_air_r2jt_attrs_ok_p(xa_air_inst_attrs(ci)),
              [&]() -> AlVal {
                return al_and(
                  (al_is_null(p0) ||
                    (!(al_equal(p0, al_if((al_is_pair(cas) && al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, cas)), al_sym("var"))), [&]() { return xa_air_v_op_arg1(al_nth(int64_t{0}, cas)); }, [&]() { return ""; }))))),
                  [&]() -> AlVal {
                    return al_and(
                      xa_air_r2u_no_esc(blocks, int64_t{0}, nb, al_put(AlMap{}, jid, true), esc_d),
                      [&]() -> AlVal {
                        return xa_air_r2u_facts_clean_p(fn, blocks, esc_d);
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
    if (al_truthy(p0_ok) &&
      al_equal(al_str(xa_air_inst_op(ci)), "l.eq") &&
      (xa_list_len(cas) == int64_t{2}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, cas)), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, cas)), al_sym("imm-i")) &&
      al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(int64_t{1}, cas)))) &&
      (xa_list_len(tas) >= int64_t{3}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, tas)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, tas)), cd) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, tas)), al_sym("blk-ref")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, tas)), al_sym("blk-ref")) &&
      al_truthy(xa_air_r2u_no_esc_ops(
        al_nth(int64_t{2}, al_nth(int64_t{1}, tas)),
        al_put(AlMap{}, cd, true)
      )) &&
      al_truthy(xa_air_r2u_no_esc_ops(
        al_nth(int64_t{2}, al_nth(int64_t{2}, tas)),
        al_put(AlMap{}, cd, true)
      ))) {
      return al_list(
        xa_air_v_op_arg1(al_nth(int64_t{0}, cas)),
        xa_air_v_op_arg1(al_nth(int64_t{1}, cas)),
        al_nth(int64_t{1}, tas),
        al_nth(int64_t{2}, tas),
        p0
      );
    } else {
      return nullptr;
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_r2jt_tgt_ok_p(auto bref, auto blkidx, auto blocks, auto inst_tgts) {
  const auto nm = al_str(xa_air_v_op_arg1(bref));
  const auto sid = al_get(blkidx, nm);
  return al_and(
    (!al_is_null(sid)),
    [&]() -> AlVal {
      return al_and(
        (!(al_has(inst_tgts, nm))),
        [&]() -> AlVal {
          return [&]() -> AlVal {
            const auto sat = xa_air_blk_attrs(al_vec_ref(blocks, sid));
            return ((!(al_truthy(xa_air_v_has_attr_p(sat, "handler")))) &&
              (!(al_truthy(xa_air_v_has_attr_p(sat, "loop-header")))));
          }();
        }
      );
    }
  );
}

// local
[[nodiscard]] AlVal xa_air_r2jt_scan(auto fn, std::vector<AlVal> blocks, int64_t b, int64_t nb, auto blkidx, auto idom, auto pred_cnt, auto def_m, auto inst_tgts, auto acc, auto chg) {
  if (b >= nb) {
    return al_cons(al_if(al_truthy(chg), [&]() { return xa_air_list_to_vec(al_reverse(acc)); }, [&]() { return blocks; }), chg);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto tm = xa_air_blk_term(blk);
    if (al_is_null(tm) ||
      (!(al_equal(al_str(xa_air_term_op(tm)), "jump"))) ||
      (!al_is_null(xa_air_term_attrs(tm)))) {
      return xa_air_r2jt_scan(
        fn,
        blocks,
        al_fx_add(b, int64_t{1}),
        nb,
        blkidx,
        idom,
        pred_cnt,
        def_m,
        inst_tgts,
        al_cons(blk, acc),
        chg
      );
    } else {
      const auto bref = al_head(xa_air_term_args(tm));
      const auto jid = al_get(blkidx, al_str(xa_air_v_op_arg1(bref)));
      const auto mj = al_if(((!al_is_null(jid)) && (!(jid == b))), [&]() { return xa_air_r2jt_match_join(fn, al_vec_ref(blocks, jid), jid, blocks, nb, inst_tgts); }, [&]() { return nullptr; });
      if (al_is_null(mj)) {
        return xa_air_r2jt_scan(
          fn,
          blocks,
          al_fx_add(b, int64_t{1}),
          nb,
          blkidx,
          idom,
          pred_cnt,
          def_m,
          inst_tgts,
          al_cons(blk, acc),
          chg
        );
      } else {
        const auto fs = xa_air_r2jt_facts(
          b,
          blocks,
          idom,
          pred_cnt,
          def_m,
          inst_tgts,
          AlMap{},
          AlMap{},
          int64_t{24}
        );
        const auto eq_v = al_get(al_head(fs), al_nth(int64_t{0}, mj));
        const auto is_t = ((!al_is_null(eq_v)) && al_equal(eq_v, al_nth(int64_t{1}, mj)));
        const auto is_f = (((!al_is_null(eq_v)) && (!(al_equal(eq_v, al_nth(int64_t{1}, mj))))) ||
          al_has(al_tail(fs), al_cat(al_nth(int64_t{0}, mj), al_cat(":", al_str(al_nth(int64_t{1}, mj))))));
        const auto raw_ref = al_if(al_truthy(is_t), [&]() { return al_nth(int64_t{2}, mj); }, [&]() { return al_nth(int64_t{3}, mj); });
        if ((!(al_truthy(is_t) || al_truthy(is_f))) ||
          (!(al_truthy(xa_air_r2jt_tgt_ok_p(raw_ref, blkidx, blocks, inst_tgts))))) {
          return xa_air_r2jt_scan(
            fn,
            blocks,
            al_fx_add(b, int64_t{1}),
            nb,
            blkidx,
            idom,
            pred_cnt,
            def_m,
            inst_tgts,
            al_cons(blk, acc),
            chg
          );
        } else {
          const auto p0 = al_nth(int64_t{4}, mj);
          const auto jargs = al_nth(int64_t{2}, bref);
          const auto new_ref = al_if(((!al_is_null(p0)) && al_is_pair(jargs)), [&]() { return al_head(xa_air_opt_subst_ops(al_list(raw_ref), al_put(AlMap{}, p0, al_head(jargs)), nullptr)); }, [&]() { return raw_ref; });
          const auto nbk = xa_air_mk_blk(
            b,
            xa_air_blk_name(blk),
            xa_air_blk_params(blk),
            xa_air_blk_insts(blk),
            xa_air_mk_term("jump", al_list(new_ref), xa_air_term_src(tm), nullptr),
            xa_air_blk_attrs(blk)
          );
          return xa_air_r2jt_scan(
            fn,
            blocks,
            al_fx_add(b, int64_t{1}),
            nb,
            blkidx,
            idom,
            pred_cnt,
            def_m,
            inst_tgts,
            al_cons(nbk, acc),
            true
          );
        }
      }
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_r2jt_rounds(auto fn, int64_t rem) {
  if (rem <= int64_t{0}) {
    return fn;
  } else {
    const auto blocks = xa_air_fn_blocks(fn);
    const auto nb = al_len(blocks);
    if (nb < int64_t{4}) {
      return fn;
    } else {
      const auto bi = xa_air_fn_blkidx(fn);
      const auto idom = al_nth(int64_t{2}, xa_air_opt_blks_pri(blocks, bi));
      const auto pred_cnt = xa_air_opt_l_dp_pred_counts(blocks, int64_t{0}, nb, bi, AlMap{});
      const auto def_m = al_nth(int64_t{0}, xa_air_r1_scan_blks(blocks, int64_t{0}, nb, AlMap{}, AlMap{}, AlMap{}, AlMap{}));
      const auto inst_tgts = xa_air_dbp_inst_tgts_blks(blocks, int64_t{0}, nb, AlMap{});
      const auto r = xa_air_r2jt_scan(
        fn,
        blocks,
        int64_t{0},
        nb,
        bi,
        idom,
        pred_cnt,
        def_m,
        inst_tgts,
        nullptr,
        nullptr
      );
      if (!al_truthy(al_tail(r))) {
        return fn;
      } else {
        return xa_air_r2jt_rounds(
          xa_air_opt_l_cfg_dce(xa_air_opt_rebuild_fn(fn, al_head(r))),
          al_fx_sub(rem, int64_t{1})
        );
      }
    }
  }
}

[[nodiscard]] AlVal xa_air_opt_r2_jthread_fn(auto fn) {
  if (!al_truthy(xa_air_opt_loop_enabled_p(fn))) {
    return fn;
  } else {
    return xa_air_r2jt_rounds(fn, int64_t{4});
  }
}

// local
[[nodiscard]] int64_t xa_air_r2us_count_calls(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto fname, int64_t acc) {
  if (b >= nb) {
    return acc;
  } else {
    return xa_air_r2us_count_calls(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      fname,
      xa_air_r2us_cc_insts(
        xa_air_blk_insts(al_vec_ref(blocks, b)),
        int64_t{0},
        al_len(xa_air_blk_insts(al_vec_ref(blocks, b))),
        fname,
        acc
      )
    );
  }
}

// local
[[nodiscard]] int64_t xa_air_r2us_cc_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto fname, int64_t acc) {
  if (i >= n) {
    return acc;
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto as = xa_air_inst_args(ins);
    const auto hit = ((al_equal(op, "call") || al_equal(op, "call.u")) &&
      al_is_pair(as) &&
      al_eq(xa_air_v_op_tag(al_head(as)), al_sym("imm-sym")) &&
      al_equal(al_str(xa_air_v_op_arg1(al_head(as))), fname));
    return xa_air_r2us_cc_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      fname,
      al_if(al_truthy(hit), [&]() { return al_fx_add(acc, int64_t{1}); }, [&]() { return acc; })
    );
  }
}

/// W2B-2: Preheader-guarded 4x unrolling of tight strided single-store `nogc` inner loops
/// (`for (k = k0; k <= lim; k += step) buf[k] = val;`) -> 4 stores per branch + 0..3 cleanup tail.
// local
[[nodiscard]] AlVal xa_air_r2s2_find(auto fn, std::vector<AlVal> blocks, int64_t b, int64_t nb, auto blkidx, auto preds_m, auto idom, auto inst_tgts) {
  if (b >= nb) {
    return nullptr;
  } else {
    const auto hblk = al_vec_ref(blocks, b);
    const auto hnm = al_str(xa_air_blk_name(hblk));
    const auto hat = xa_air_blk_attrs(hblk);
    const auto ps = al_get(preds_m, b);
    const auto hps = xa_air_blk_params(hblk);
    if ((!(al_truthy(xa_air_v_has_attr_p(hat, "loop-header")))) ||
      al_truthy(xa_air_v_has_attr_p(hat, "handler")) ||
      al_has(inst_tgts, hnm) ||
      (!(xa_list_len(ps) == int64_t{2}))) {
      return xa_air_r2s2_find(
        fn,
        blocks,
        al_fx_add(b, int64_t{1}),
        nb,
        blkidx,
        preds_m,
        idom,
        inst_tgts
      );
    } else {
      const auto p0 = al_nth(int64_t{0}, ps);
      const auto p1 = al_nth(int64_t{1}, ps);
      const auto pre = [&]() -> AlVal {
        if (al_truthy(xa_air_r1_dom_p(b, p0, idom, nb)) &&
          (!(al_truthy(xa_air_r1_dom_p(b, p1, idom, nb))))) {
          return p1;
        } else if (al_truthy(xa_air_r1_dom_p(b, p1, idom, nb)) &&
          (!(al_truthy(xa_air_r1_dom_p(b, p0, idom, nb))))) {
          return p0;
        } else {
          return int64_t{-1};
        }
      }();
      const auto lat = al_if((pre == p0), [&]() { return p1; }, [&]() { return p0; });
      const auto pblk = al_if((pre >= int64_t{0}), [&]() { return al_vec_ref(blocks, pre); }, [&]() { return nullptr; });
      const auto lblk = al_if((pre >= int64_t{0}), [&]() { return al_vec_ref(blocks, lat); }, [&]() { return nullptr; });
      const auto ptm = al_if(al_is_null(pblk), [&]() { return nullptr; }, [&]() { return xa_air_blk_term(pblk); });
      const auto htm = xa_air_blk_term(hblk);
      const auto his = xa_air_blk_insts(hblk);
      const auto ltm = al_if(al_is_null(lblk), [&]() { return nullptr; }, [&]() { return xa_air_blk_term(lblk); });
      const auto lis = al_if(al_is_null(lblk), [&]() { return nullptr; }, [&]() { return xa_air_blk_insts(lblk); });
      if ((pre < int64_t{0}) ||
        al_is_null(ptm) ||
        (!(al_equal(al_str(xa_air_term_op(ptm)), "jump"))) ||
        (!al_is_null(xa_air_term_attrs(ptm))) ||
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(pblk), "handler")) ||
        al_has(inst_tgts, al_str(xa_air_blk_name(pblk))) ||
        al_is_null(htm) ||
        (!(al_equal(al_str(xa_air_term_op(htm)), "br"))) ||
        (!al_is_null(xa_air_term_attrs(htm))) ||
        (!(al_len(his) == int64_t{1})) ||
        al_is_null(ltm) ||
        (!(al_equal(al_str(xa_air_term_op(ltm)), "jump"))) ||
        (!al_is_null(xa_air_term_attrs(ltm))) ||
        (!(al_len(lis) == int64_t{2})) ||
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(lblk), "handler")) ||
        al_has(inst_tgts, al_str(xa_air_blk_name(lblk))) ||
        (!(xa_list_len(hps) == int64_t{2})) ||
        (!(al_equal(al_str(xa_air_v_param_type(al_nth(int64_t{1}, hps))), "i64"))) ||
        (!al_is_null(xa_air_blk_params(lblk)))) {
        return xa_air_r2s2_find(
          fn,
          blocks,
          al_fx_add(b, int64_t{1}),
          nb,
          blkidx,
          preds_m,
          idom,
          inst_tgts
        );
      } else {
        const auto ci = al_at_c<0>(his);
        const auto cas = xa_air_inst_args(ci);
        const auto htas = xa_air_term_args(htm);
        const auto st_ins = al_at_c<0>(lis);
        const auto add_ins = al_at_c<1>(lis);
        const auto st_as = xa_air_inst_args(st_ins);
        const auto add_as = xa_air_inst_args(add_ins);
        const auto p0nm = xa_air_v_param_name(al_nth(int64_t{0}, hps));
        const auto ivnm = xa_air_v_param_name(al_nth(int64_t{1}, hps));
        const auto cds = xa_air_inst_dsts(ci);
        const auto cdnm = al_if((al_is_pair(cds) && al_is_null(al_tail(cds))), [&]() { return xa_air_v_dst_name(al_head(cds)); }, [&]() { return nullptr; });
        const auto ltas = al_nth(int64_t{2}, al_head(xa_air_term_args(ltm)));
        const auto ex_as = [&]() -> AlVal {
          if ((xa_list_len(htas) >= int64_t{3}) &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, htas)), al_sym("blk-ref"))) {
            return al_nth(int64_t{2}, al_nth(int64_t{1}, htas));
          } else {
            return nullptr;
          }
        }();
        const auto st_ty = al_if((al_is_pair(st_as) && al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, st_as)), al_sym("imm-type"))), [&]() { return al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, st_as))); }, [&]() { return ""; });
        const auto raw_st = (al_equal(st_ty, "i8") ||
          al_equal(st_ty, "i16") ||
          al_equal(st_ty, "i32") ||
          al_equal(st_ty, "i64") ||
          al_equal(st_ty, "f32") ||
          al_equal(st_ty, "f64"));
        const auto ok = al_and(
          (!al_is_null(cdnm)),
          [&]() -> AlVal {
            return al_and(
              raw_st,
              [&]() -> AlVal {
                return al_and(
                  al_equal(al_str(xa_air_inst_op(ci)), "l.gt"),
                  [&]() -> AlVal {
                    return al_and(
                      (xa_list_len(cas) == int64_t{2}),
                      [&]() -> AlVal {
                        return al_and(
                          al_is_null(xa_air_inst_facts(ci)),
                          [&]() -> AlVal {
                            return al_and(
                              xa_air_r2jt_attrs_ok_p(xa_air_inst_attrs(ci)),
                              [&]() -> AlVal {
                                return al_and(
                                  al_is_null(xa_air_inst_facts(add_ins)),
                                  [&]() -> AlVal {
                                    return al_and(
                                      xa_air_r2jt_attrs_ok_p(xa_air_inst_attrs(add_ins)),
                                      [&]() -> AlVal {
                                        return al_and(
                                          al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, cas)), al_sym("var")),
                                          [&]() -> AlVal {
                                            return al_and(
                                              al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, cas)), ivnm),
                                              [&]() -> AlVal {
                                                return al_and(
                                                  al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, cas)), al_sym("imm-i")),
                                                  [&]() -> AlVal {
                                                    return al_and(
                                                      xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(int64_t{1}, cas))),
                                                      [&]() -> AlVal {
                                                        return al_and(
                                                          (xa_air_v_op_arg1(al_nth(int64_t{1}, cas)) > int64_t{8}),
                                                          [&]() -> AlVal {
                                                            return al_and(
                                                              (xa_air_v_op_arg1(al_nth(int64_t{1}, cas)) <= int64_t{1000000000}),
                                                              [&]() -> AlVal {
                                                                return al_and(
                                                                  al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, htas)), al_sym("var")),
                                                                  [&]() -> AlVal {
                                                                    return al_and(
                                                                      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, htas)), cdnm),
                                                                      [&]() -> AlVal {
                                                                        return al_and(
                                                                          al_is_pair(ex_as),
                                                                          [&]() -> AlVal {
                                                                            return al_and(
                                                                              al_is_null(al_tail(ex_as)),
                                                                              [&]() -> AlVal {
                                                                                return al_and(
                                                                                  al_eq(xa_air_v_op_tag(al_head(ex_as)), al_sym("var")),
                                                                                  [&]() -> AlVal {
                                                                                    return al_and(
                                                                                      al_equal(xa_air_v_op_arg1(al_head(ex_as)), p0nm),
                                                                                      [&]() -> AlVal {
                                                                                        return al_and(
                                                                                          al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, htas)), al_sym("blk-ref")),
                                                                                          [&]() -> AlVal {
                                                                                            return al_and(
                                                                                              al_equal(al_get(blkidx, xa_air_v_op_arg1(al_nth(int64_t{2}, htas))), lat),
                                                                                              [&]() -> AlVal {
                                                                                                return al_and(
                                                                                                  xa_air_r2u_no_esc(
                                                                                                    blocks,
                                                                                                    int64_t{0},
                                                                                                    nb,
                                                                                                    al_put(al_put(AlMap{}, b, true), lat, true),
                                                                                                    al_put(al_put(al_put(AlMap{}, p0nm, true), ivnm, true), cdnm, true)
                                                                                                  ),
                                                                                                  [&]() -> AlVal {
                                                                                                    return al_and(
                                                                                                      al_equal(al_str(xa_air_inst_op(st_ins)), "l.storex"),
                                                                                                      [&]() -> AlVal {
                                                                                                        return al_and(
                                                                                                          (xa_list_len(st_as) == int64_t{6}),
                                                                                                          [&]() -> AlVal {
                                                                                                            return al_and(
                                                                                                              al_is_null(xa_air_inst_attrs(st_ins)),
                                                                                                              [&]() -> AlVal {
                                                                                                                return al_and(
                                                                                                                  al_is_null(xa_air_inst_facts(st_ins)),
                                                                                                                  [&]() -> AlVal {
                                                                                                                    return al_and(
                                                                                                                      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, st_as)), al_sym("var")),
                                                                                                                      [&]() -> AlVal {
                                                                                                                        return al_and(
                                                                                                                          al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, st_as)), p0nm),
                                                                                                                          [&]() -> AlVal {
                                                                                                                            return al_and(
                                                                                                                              al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, st_as)), al_sym("var")),
                                                                                                                              [&]() -> AlVal {
                                                                                                                                return al_and(
                                                                                                                                  al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, st_as)), ivnm),
                                                                                                                                  [&]() -> AlVal {
                                                                                                                                    return al_and(
                                                                                                                                      al_equal(al_str(xa_air_inst_op(add_ins)), "l.add"),
                                                                                                                                      [&]() -> AlVal {
                                                                                                                                        return al_and(
                                                                                                                                          (xa_list_len(add_as) == int64_t{2}),
                                                                                                                                          [&]() -> AlVal {
                                                                                                                                            return al_and(
                                                                                                                                              al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, add_as)), al_sym("var")),
                                                                                                                                              [&]() -> AlVal {
                                                                                                                                                return al_and(
                                                                                                                                                  al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, add_as)), ivnm),
                                                                                                                                                  [&]() -> AlVal {
                                                                                                                                                    return al_and(
                                                                                                                                                      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, add_as)), al_sym("var")),
                                                                                                                                                      [&]() -> AlVal {
                                                                                                                                                        return al_and(
                                                                                                                                                          [&]() -> AlVal {
                                                                                                                                                            const auto anm = xa_air_v_dst_name(al_head(xa_air_inst_dsts(add_ins)));
                                                                                                                                                            const auto loc_d = al_put(al_put(al_put(al_put(AlMap{}, p0nm, true), ivnm, true), cdnm, true), anm, true);
                                                                                                                                                            return al_and(
                                                                                                                                                              xa_air_r2u_no_esc_ops(
                                                                                                                                                                al_list(
                                                                                                                                                                  al_nth(int64_t{3}, st_as),
                                                                                                                                                                  al_nth(int64_t{4}, st_as),
                                                                                                                                                                  al_nth(int64_t{5}, st_as),
                                                                                                                                                                  al_nth(int64_t{1}, add_as)
                                                                                                                                                                ),
                                                                                                                                                                loc_d
                                                                                                                                                              ),
                                                                                                                                                              [&]() -> AlVal {
                                                                                                                                                                return xa_air_r2u_facts_clean_p(fn, blocks, loc_d);
                                                                                                                                                              }
                                                                                                                                                            );
                                                                                                                                                          }(),
                                                                                                                                                          [&]() -> AlVal {
                                                                                                                                                            return ((xa_list_len(ltas) == int64_t{2}) &&
                                                                                                                                                              al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, ltas)), al_sym("var")) &&
                                                                                                                                                              al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, ltas)), p0nm) &&
                                                                                                                                                              al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, ltas)), al_sym("var")) &&
                                                                                                                                                              al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, ltas)), xa_air_v_dst_name(al_head(xa_air_inst_dsts(add_ins)))));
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
                        );
                      }
                    );
                  }
                );
              }
            );
          }
        );
        if (al_truthy(ok)) {
          return al_list(
            b,
            pre,
            lat,
            xa_air_v_op_arg1(al_nth(int64_t{1}, cas)),
            xa_air_v_op_arg1(al_nth(int64_t{1}, add_as))
          );
        } else {
          return xa_air_r2s2_find(
            fn,
            blocks,
            al_fx_add(b, int64_t{1}),
            nb,
            blkidx,
            preds_m,
            idom,
            inst_tgts
          );
        }
      }
    }
  }
}

[[nodiscard]] AlVal xa_air_opt_r2_unroll2_strided_fn(auto fn) {
  if (!al_truthy(xa_air_opt_loop_enabled_p(fn))) {
    return fn;
  } else {
    const auto blocks = xa_air_fn_blocks(fn);
    const auto nb = al_len(blocks);
    if (nb < int64_t{3}) {
      return fn;
    } else {
      const auto bi = xa_air_fn_blkidx(fn);
      const auto vt = xa_air_fn_valtbl(fn);
      const auto idom = al_nth(int64_t{2}, xa_air_opt_blks_pri(blocks, bi));
      const auto preds_m = xa_air_r2u_preds(blocks, int64_t{0}, nb, bi, AlMap{});
      const auto hit = xa_air_r2s2_find(
        fn,
        blocks,
        int64_t{1},
        nb,
        bi,
        preds_m,
        idom,
        xa_air_dbp_inst_tgts_blks(blocks, int64_t{0}, nb, AlMap{})
      );
      if (al_is_null(hit)) {
        return fn;
      } else {
        const auto hbid = al_nth(int64_t{0}, hit);
        const auto pre = al_nth(int64_t{1}, hit);
        const auto lat = al_nth(int64_t{2}, hit);
        const auto lim = al_nth(int64_t{3}, hit);
        const auto sv = al_nth(int64_t{4}, hit);
        const auto hblk = al_vec_ref(blocks, hbid);
        const auto hnm = al_str(xa_air_blk_name(hblk));
        const auto pblk = al_vec_ref(blocks, pre);
        const auto ptm = xa_air_blk_term(pblk);
        const auto st_as = xa_air_inst_args(al_at_c<0>(xa_air_blk_insts(al_vec_ref(blocks, lat))));
        const auto p0 = al_nth(int64_t{0}, xa_air_blk_params(hblk));
        const auto p_args = al_nth(int64_t{2}, al_head(xa_air_term_args(ptm)));
        const auto h4p_nm = xa_air_opt_loop_fresh_blk(al_cat(hnm, "_s4p"), "", int64_t{0}, bi, AlMap{});
        const auto h4_nm = xa_air_opt_loop_fresh_blk(
          al_cat(hnm, "_s4h"),
          "",
          int64_t{0},
          bi,
          al_put(AlMap{}, h4p_nm, true)
        );
        const auto b4_nm = xa_air_opt_loop_fresh_blk(
          al_cat(hnm, "_s4b"),
          "",
          int64_t{0},
          bi,
          al_put(al_put(AlMap{}, h4p_nm, true), h4_nm, true)
        );
        const auto sm1 = xa_air_opt_loop_fresh_blk("_s4_m1", "", hbid, vt, AlMap{});
        const auto sg = xa_air_opt_loop_fresh_blk("_s4_g", "", hbid, vt, al_put(AlMap{}, sm1, true));
        const auto s2 = xa_air_opt_loop_fresh_blk(
          "_s4_s2",
          "",
          hbid,
          vt,
          al_put(al_put(AlMap{}, sm1, true), sg, true)
        );
        const auto s3 = xa_air_opt_loop_fresh_blk(
          "_s4_s3",
          "",
          hbid,
          vt,
          al_put(al_put(al_put(AlMap{}, sm1, true), sg, true), s2, true)
        );
        const auto s4 = xa_air_opt_loop_fresh_blk(
          "_s4_s4",
          "",
          hbid,
          vt,
          al_put(al_put(al_put(al_put(AlMap{}, sm1, true), sg, true), s2, true), s3, true)
        );
        const auto lm3 = xa_air_opt_loop_fresh_blk(
          "_s4_lm",
          "",
          hbid,
          vt,
          al_put(al_put(al_put(al_put(al_put(AlMap{}, sm1, true), sg, true), s2, true), s3, true), s4, true)
        );
        const auto tk0 = al_put(al_put(al_put(al_put(al_put(al_put(AlMap{}, sm1, true), sg, true), s2, true), s3, true), s4, true), lm3, true);
        const auto p0_4 = xa_air_opt_loop_fresh_blk("_s4_v", "", hbid, vt, tk0);
        const auto k0 = xa_air_opt_loop_fresh_blk("_s4_k0", "", hbid, vt, al_put(tk0, p0_4, true));
        const auto c4 = xa_air_opt_loop_fresh_blk(
          "_s4_c",
          "",
          hbid,
          vt,
          al_put(al_put(tk0, p0_4, true), k0, true)
        );
        const auto k1 = xa_air_opt_loop_fresh_blk(
          "_s4_k1",
          "",
          hbid,
          vt,
          al_put(al_put(al_put(tk0, p0_4, true), k0, true), c4, true)
        );
        const auto k2 = xa_air_opt_loop_fresh_blk(
          "_s4_k2",
          "",
          hbid,
          vt,
          al_put(al_put(al_put(al_put(tk0, p0_4, true), k0, true), c4, true), k1, true)
        );
        const auto k3 = xa_air_opt_loop_fresh_blk(
          "_s4_k3",
          "",
          hbid,
          vt,
          al_put(al_put(al_put(al_put(al_put(tk0, p0_4, true), k0, true), c4, true), k1, true), k2, true)
        );
        const auto k4 = xa_air_opt_loop_fresh_blk(
          "_s4_k4",
          "",
          hbid,
          vt,
          al_put(al_put(al_put(al_put(al_put(al_put(tk0, p0_4, true), k0, true), c4, true), k1, true), k2, true), k3, true)
        );
        const auto maxs = al_shr(lim, int64_t{2});
        const auto h_ex = al_nth(int64_t{1}, xa_air_term_args(xa_air_blk_term(hblk)));
        const auto ck0 = xa_air_opt_loop_fresh_blk(
          "_s4_ck",
          "",
          hbid,
          vt,
          al_put(al_put(al_put(al_put(al_put(al_put(al_put(tk0, p0_4, true), k0, true), c4, true), k1, true), k2, true), k3, true), k4, true)
        );
        const auto chk_nm = xa_air_opt_loop_fresh_blk(
          al_cat(hnm, "_s4c"),
          "",
          int64_t{0},
          bi,
          al_put(al_put(al_put(AlMap{}, h4p_nm, true), h4_nm, true), b4_nm, true)
        );
        const auto pis = xa_air_list_to_vec(
          xa_append_fast(
            al_reverse(xa_air_opt_gvn_prefix(
              xa_air_blk_insts(pblk),
              int64_t{0},
              al_len(xa_air_blk_insts(pblk)),
              nullptr
            )),
            al_list(
              xa_air_mk_inst(
                al_list(al_list(ck0, "b1")),
                "l.gt",
                al_list(al_nth(int64_t{1}, p_args), al_list(al_sym("imm-i"), lim)),
                nullptr,
                nullptr,
                nullptr
              )
            )
          )
        );
        const auto npblk = xa_air_mk_blk(
          pre,
          xa_air_blk_name(pblk),
          xa_air_blk_params(pblk),
          pis,
          xa_air_mk_term(
            "br",
            al_list(
              al_list(al_sym("var"), ck0),
              al_list(al_sym("blk-ref"), xa_air_v_op_arg1(h_ex), al_list(al_nth(int64_t{0}, p_args))),
              al_list(al_sym("blk-ref"), chk_nm, nullptr)
            ),
            xa_air_term_src(ptm),
            nullptr
          ),
          xa_air_blk_attrs(pblk)
        );
        const auto chk_blk = xa_air_mk_blk(
          int64_t{-1},
          chk_nm,
          nullptr,
          xa_air_list_to_vec(
            al_list(
              xa_air_mk_inst(
                al_list(al_list(sm1, "i64")),
                "l.sub",
                al_list(al_list(al_sym("var"), sv), al_list(al_sym("imm-i"), int64_t{1})),
                nullptr,
                nullptr,
                nullptr
              ),
              xa_air_mk_inst(
                al_list(al_list(sg, "b1")),
                "l.ult",
                al_list(al_list(al_sym("var"), sm1), al_list(al_sym("imm-i"), maxs)),
                nullptr,
                nullptr,
                nullptr
              )
            )
          ),
          xa_air_mk_term(
            "br",
            al_list(
              al_list(al_sym("var"), sg),
              al_list(al_sym("blk-ref"), h4p_nm, nullptr),
              al_list(al_sym("blk-ref"), hnm, p_args)
            ),
            nullptr,
            nullptr
          ),
          nullptr
        );
        const auto h4p_blk = xa_air_mk_blk(
          int64_t{-1},
          h4p_nm,
          nullptr,
          xa_air_list_to_vec(
            al_list(
              xa_air_mk_inst(
                al_list(al_list(s2, "i64")),
                "l.shl",
                al_list(al_list(al_sym("var"), sv), al_list(al_sym("imm-i"), int64_t{1})),
                nullptr,
                nullptr,
                nullptr
              ),
              xa_air_mk_inst(
                al_list(al_list(s3, "i64")),
                "l.add",
                al_list(al_list(al_sym("var"), s2), al_list(al_sym("var"), sv)),
                nullptr,
                nullptr,
                nullptr
              ),
              xa_air_mk_inst(
                al_list(al_list(s4, "i64")),
                "l.shl",
                al_list(al_list(al_sym("var"), sv), al_list(al_sym("imm-i"), int64_t{2})),
                nullptr,
                nullptr,
                nullptr
              ),
              xa_air_mk_inst(
                al_list(al_list(lm3, "i64")),
                "l.sub",
                al_list(al_list(al_sym("imm-i"), lim), al_list(al_sym("var"), s3)),
                nullptr,
                nullptr,
                nullptr
              )
            )
          ),
          xa_air_mk_term(
            "jump",
            al_list(al_list(al_sym("blk-ref"), h4_nm, p_args)),
            nullptr,
            nullptr
          ),
          nullptr
        );
        const auto h4_blk = xa_air_mk_blk(
          int64_t{-1},
          h4_nm,
          al_list(al_cons(p0_4, al_tail(p0)), al_list(k0, "i64", nullptr)),
          xa_air_list_to_vec(
            al_list(
              xa_air_mk_inst(
                al_list(al_list(c4, "b1")),
                "l.gt",
                al_list(al_list(al_sym("var"), k0), al_list(al_sym("var"), lm3)),
                nullptr,
                nullptr,
                nullptr
              )
            )
          ),
          xa_air_mk_term(
            "br",
            al_list(
              al_list(al_sym("var"), c4),
              al_list(
                al_sym("blk-ref"),
                hnm,
                al_list(al_list(al_sym("var"), p0_4), al_list(al_sym("var"), k0))
              ),
              al_list(al_sym("blk-ref"), b4_nm, nullptr)
            ),
            nullptr,
            nullptr
          ),
          al_list("loop-header")
        );
        const auto b4_blk = xa_air_mk_blk(
          int64_t{-1},
          b4_nm,
          nullptr,
          xa_air_list_to_vec(
            al_list(
              xa_air_mk_inst(
                nullptr,
                "l.storex",
                al_list(
                  al_nth(int64_t{0}, st_as),
                  al_list(al_sym("var"), p0_4),
                  al_list(al_sym("var"), k0),
                  al_nth(int64_t{3}, st_as),
                  al_nth(int64_t{4}, st_as),
                  al_nth(int64_t{5}, st_as)
                ),
                nullptr,
                nullptr,
                nullptr
              ),
              xa_air_mk_inst(
                al_list(al_list(k1, "i64")),
                "l.add",
                al_list(al_list(al_sym("var"), k0), al_list(al_sym("var"), sv)),
                nullptr,
                nullptr,
                nullptr
              ),
              xa_air_mk_inst(
                nullptr,
                "l.storex",
                al_list(
                  al_nth(int64_t{0}, st_as),
                  al_list(al_sym("var"), p0_4),
                  al_list(al_sym("var"), k1),
                  al_nth(int64_t{3}, st_as),
                  al_nth(int64_t{4}, st_as),
                  al_nth(int64_t{5}, st_as)
                ),
                nullptr,
                nullptr,
                nullptr
              ),
              xa_air_mk_inst(
                al_list(al_list(k2, "i64")),
                "l.add",
                al_list(al_list(al_sym("var"), k0), al_list(al_sym("var"), s2)),
                nullptr,
                nullptr,
                nullptr
              ),
              xa_air_mk_inst(
                nullptr,
                "l.storex",
                al_list(
                  al_nth(int64_t{0}, st_as),
                  al_list(al_sym("var"), p0_4),
                  al_list(al_sym("var"), k2),
                  al_nth(int64_t{3}, st_as),
                  al_nth(int64_t{4}, st_as),
                  al_nth(int64_t{5}, st_as)
                ),
                nullptr,
                nullptr,
                nullptr
              ),
              xa_air_mk_inst(
                al_list(al_list(k3, "i64")),
                "l.add",
                al_list(al_list(al_sym("var"), k0), al_list(al_sym("var"), s3)),
                nullptr,
                nullptr,
                nullptr
              ),
              xa_air_mk_inst(
                nullptr,
                "l.storex",
                al_list(
                  al_nth(int64_t{0}, st_as),
                  al_list(al_sym("var"), p0_4),
                  al_list(al_sym("var"), k3),
                  al_nth(int64_t{3}, st_as),
                  al_nth(int64_t{4}, st_as),
                  al_nth(int64_t{5}, st_as)
                ),
                nullptr,
                nullptr,
                nullptr
              ),
              xa_air_mk_inst(
                al_list(al_list(k4, "i64")),
                "l.add",
                al_list(al_list(al_sym("var"), k0), al_list(al_sym("var"), s4)),
                nullptr,
                nullptr,
                nullptr
              )
            )
          ),
          xa_air_mk_term(
            "jump",
            al_list(
              al_list(
                al_sym("blk-ref"),
                h4_nm,
                al_list(al_list(al_sym("var"), p0_4), al_list(al_sym("var"), k4))
              )
            ),
            nullptr,
            nullptr
          ),
          nullptr
        );
        const auto blks1 = xa_air_r2_apply_edits(blocks, int64_t{0}, nb, al_put(AlMap{}, pre, npblk), nullptr);
        return xa_air_opt_rebuild_fn(
          fn,
          xa_air_opt_l_append_blks(
            blks1,
            int64_t{0},
            nb,
            al_list(chk_blk, h4p_blk, h4_blk, b4_blk),
            nullptr
          )
        );
      }
    }
  }
}

/// W2B-1: Store-Seeded Bottom-Up 2-Lane `(vec f64 2)` SLP Vectorizer (zero false cross-field pairings).
/// Step 1: Collect adjacent `f64` store seeds `(base, d) + (base, d+8)` and walk backwards through isomorphic
/// `l.fadd`/`l.fsub`/`l.fmul` trees to exact `(base, o) + (base, o+8)` load pairs (`want-ld`: `p0|p1 -> t`).
/// Step 2: Run the O(N) forward emitter ONLY on load pairs in `want-ld` (guaranteeing exact `(x,y)` & `(vx,vy)` pairing!).
// local
[[nodiscard]] AlVal xa_air_r2v_store_seeds(std::vector<AlVal> insts, int64_t i, int64_t n, auto acc) {
  if (al_fx_add(i, int64_t{1}) >= n) {
    return acc;
  } else {
    const auto i0 = al_vec_ref(insts, i);
    const auto i1 = al_vec_ref(insts, al_fx_add(i, int64_t{1}));
    const auto a0 = xa_air_inst_args(i0);
    const auto a1 = xa_air_inst_args(i1);
    const auto ok = al_and(
      al_equal(al_str(xa_air_inst_op(i0)), "l.store"),
      [&]() -> AlVal {
        return al_and(
          al_equal(al_str(xa_air_inst_op(i1)), "l.store"),
          [&]() -> AlVal {
            return al_and(
              (xa_list_len(a0) == int64_t{4}),
              [&]() -> AlVal {
                return al_and(
                  (xa_list_len(a1) == int64_t{4}),
                  [&]() -> AlVal {
                    return al_and(
                      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a0)), al_sym("imm-type")),
                      [&]() -> AlVal {
                        return al_and(
                          al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, a0))), "f64"),
                          [&]() -> AlVal {
                            return al_and(
                              al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a1)), al_sym("imm-type")),
                              [&]() -> AlVal {
                                return al_and(
                                  al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, a1))), "f64"),
                                  [&]() -> AlVal {
                                    return al_and(
                                      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a0)), al_sym("var")),
                                      [&]() -> AlVal {
                                        return al_and(
                                          al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a1)), al_sym("var")),
                                          [&]() -> AlVal {
                                            return al_and(
                                              al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a0)), xa_air_v_op_arg1(al_nth(int64_t{1}, a1))),
                                              [&]() -> AlVal {
                                                return al_and(
                                                  al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, a0)), al_sym("imm-i")),
                                                  [&]() -> AlVal {
                                                    return al_and(
                                                      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, a1)), al_sym("imm-i")),
                                                      [&]() -> AlVal {
                                                        return al_and(
                                                          xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(int64_t{2}, a0))),
                                                          [&]() -> AlVal {
                                                            return al_and(
                                                              xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(int64_t{2}, a1))),
                                                              [&]() -> AlVal {
                                                                return ((al_fx_add(xa_air_v_op_arg1(al_nth(int64_t{2}, a0)), int64_t{8}) == xa_air_v_op_arg1(al_nth(int64_t{2}, a1))) &&
                                                                  al_is_null(xa_air_inst_attrs(i0)) &&
                                                                  al_is_null(xa_air_inst_attrs(i1)) &&
                                                                  al_is_null(xa_air_inst_facts(i0)) &&
                                                                  al_is_null(xa_air_inst_facts(i1)) &&
                                                                  al_eq(xa_air_v_op_tag(al_nth(int64_t{3}, a0)), al_sym("var")) &&
                                                                  al_eq(xa_air_v_op_tag(al_nth(int64_t{3}, a1)), al_sym("var")));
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
    if (al_truthy(ok)) {
      return xa_air_r2v_store_seeds(
        insts,
        al_fx_add(i, int64_t{2}),
        n,
        al_cons(al_cons(xa_air_v_op_arg1(al_nth(int64_t{3}, a0)), xa_air_v_op_arg1(al_nth(int64_t{3}, a1))), acc)
      );
    } else {
      return xa_air_r2v_store_seeds(insts, al_fx_add(i, int64_t{1}), n, acc);
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_r2v_want_walk(auto wl, auto def_m, auto pos_m, auto seen, auto want_ld, auto want_bin, int64_t fuel) {
  if (al_is_null(wl) || (fuel <= int64_t{0})) {
    return al_cons(want_ld, want_bin);
  } else {
    const auto pr = al_head(wl);
    const auto a = al_head(pr);
    const auto b = al_tail(pr);
    const auto pk = al_cat(a, al_cat("|", b));
    if (al_equal(a, b) || al_has(seen, pk)) {
      return xa_air_r2v_want_walk(al_tail(wl), def_m, pos_m, seen, want_ld, want_bin, fuel);
    } else {
      const auto seen1 = al_put(seen, pk, true);
      const auto ia = al_get(def_m, a);
      const auto ib = al_get(def_m, b);
      if (al_is_null(ia) || al_is_null(ib)) {
        return xa_air_r2v_want_walk(
          al_tail(wl),
          def_m,
          pos_m,
          seen1,
          want_ld,
          want_bin,
          al_fx_sub(fuel, int64_t{1})
        );
      } else {
        const auto oa = al_str(xa_air_inst_op(ia));
        const auto ob = al_str(xa_air_inst_op(ib));
        const auto aa = xa_air_inst_args(ia);
        const auto ab = xa_air_inst_args(ib);
        const auto pa = al_get(pos_m, a);
        const auto pb = al_get(pos_m, b);
        if (al_equal(oa, "l.load") &&
          al_equal(ob, "l.load") &&
          (xa_list_len(aa) == int64_t{3}) &&
          (xa_list_len(ab) == int64_t{3}) &&
          al_is_null(xa_air_inst_attrs(ia)) &&
          al_is_null(xa_air_inst_attrs(ib)) &&
          al_is_null(xa_air_inst_facts(ia)) &&
          al_is_null(xa_air_inst_facts(ib)) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, aa)), al_sym("imm-type")) &&
          al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, aa))), "f64") &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, ab)), al_sym("imm-type")) &&
          al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, ab))), "f64") &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, aa)), al_sym("var")) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, ab)), al_sym("var")) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, aa)), xa_air_v_op_arg1(al_nth(int64_t{1}, ab))) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, aa)), al_sym("imm-i")) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, ab)), al_sym("imm-i")) &&
          al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(int64_t{2}, aa)))) &&
          al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(int64_t{2}, ab)))) &&
          (al_fx_add(xa_air_v_op_arg1(al_nth(int64_t{2}, aa)), int64_t{8}) == xa_air_v_op_arg1(al_nth(int64_t{2}, ab)))) {
          return xa_air_r2v_want_walk(
            al_tail(wl),
            def_m,
            pos_m,
            seen1,
            al_put(want_ld, pk, al_cons(a, b)),
            want_bin,
            al_fx_sub(fuel, int64_t{1})
          );
        } else if ((!al_is_null(pa)) &&
          (!al_is_null(pb)) &&
          (pa < pb) &&
          al_is_null(xa_air_inst_attrs(ia)) &&
          al_is_null(xa_air_inst_attrs(ib)) &&
          al_is_null(xa_air_inst_facts(ia)) &&
          al_is_null(xa_air_inst_facts(ib)) &&
          al_equal(oa, ob) &&
          (!al_is_null(xa_air_r2v_fop(oa))) &&
          (xa_list_len(aa) == int64_t{2}) &&
          (xa_list_len(ab) == int64_t{2}) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, aa)), al_sym("var")) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, ab)), al_sym("var")) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, aa)), al_sym("var")) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, ab)), al_sym("var"))) {
          const auto wb1 = al_put(want_bin, a, al_list(
            b,
            oa,
            xa_air_v_op_arg1(al_nth(int64_t{0}, aa)),
            xa_air_v_op_arg1(al_nth(int64_t{1}, aa)),
            xa_air_v_op_arg1(al_nth(int64_t{0}, ab)),
            xa_air_v_op_arg1(al_nth(int64_t{1}, ab))
          ));
          return xa_air_r2v_want_walk(
            al_cons(al_cons(xa_air_v_op_arg1(al_nth(int64_t{0}, aa)), xa_air_v_op_arg1(al_nth(int64_t{0}, ab))), al_cons(al_cons(xa_air_v_op_arg1(al_nth(int64_t{1}, aa)), xa_air_v_op_arg1(al_nth(int64_t{1}, ab))), al_tail(wl))),
            def_m,
            pos_m,
            seen1,
            want_ld,
            wb1,
            al_fx_sub(fuel, int64_t{1})
          );
        } else {
          return xa_air_r2v_want_walk(
            al_tail(wl),
            def_m,
            pos_m,
            seen1,
            want_ld,
            want_bin,
            al_fx_sub(fuel, int64_t{1})
          );
        }
      }
    }
  }
}

/// Resolve paired operand `(a, b)` into `'vec` or `'sca` (broadcast) when BOTH are already ready in `lane-m` / `def-before`.
// local
[[nodiscard]] AlVal xa_air_r2v_pair_ready(auto a, auto b, auto lane_m, auto pair_m) {
  if (al_equal(a, b)) {
    return al_cons(al_sym("sca"), a);
  } else if (!(al_is_null(al_get(pair_m, al_cat(a, al_cat("|", b)))))) {
    return al_cons(al_sym("vec"), al_get(pair_m, al_cat(a, al_cat("|", b))));
  } else {
    const auto la = al_get(lane_m, a);
    const auto lb = al_get(lane_m, b);
    if ((!al_is_null(la)) &&
      (!al_is_null(lb)) &&
      al_equal(al_nth(int64_t{0}, la), al_nth(int64_t{0}, lb)) &&
      (al_nth(int64_t{1}, la) == int64_t{0}) &&
      (al_nth(int64_t{1}, lb) == int64_t{1})) {
      return al_cons(al_sym("vec"), al_nth(int64_t{0}, la));
    } else {
      return nullptr;
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_r2v_v2ty() {
  return al_list(al_sym("vec"), "f64", int64_t{2});
}

// local
[[nodiscard]] AlVal xa_air_r2v_fop(auto op) {
  if (al_equal(op, "l.fadd")) {
    return "v.add";
  } else if (al_equal(op, "l.fsub")) {
    return "v.sub";
  } else if (al_equal(op, "l.fmul")) {
    return "v.mul";
  } else {
    return nullptr;
  }
}

// local
[[nodiscard]] AlVal xa_air_r2v_lkey(auto opnd, auto lane_m, int64_t want_lane) {
  if (!(al_eq(xa_air_v_op_tag(opnd), al_sym("var")))) {
    return nullptr;
  } else {
    const auto vn = xa_air_v_op_arg1(opnd);
    const auto le = al_get(lane_m, vn);
    if ((!al_is_null(le)) && (al_nth(int64_t{1}, le) == want_lane)) {
      return al_cons(al_sym("vec"), al_nth(int64_t{0}, le));
    } else {
      return al_cons(al_sym("sca"), vn);
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_r2v_emit_vec_op(auto opnd_k, auto v2ty, auto pfx, auto vt, auto taken, auto acc) {
  if (al_eq(al_head(opnd_k), al_sym("vec"))) {
    return al_list(al_list(al_sym("var"), al_tail(opnd_k)), acc, taken);
  } else {
    const auto bnm = xa_air_opt_loop_fresh_blk(pfx, "_bc", int64_t{0}, vt, taken);
    const auto bins = xa_air_mk_inst(
      al_list(al_list(bnm, v2ty)),
      "v.broadcast",
      al_list(al_list(al_sym("imm-type"), v2ty), al_list(al_sym("var"), al_tail(opnd_k))),
      nullptr,
      nullptr,
      nullptr
    );
    return al_list(al_list(al_sym("var"), bnm), al_cons(bins, acc), al_put(taken, bnm, true));
  }
}

// local
[[nodiscard]] AlVal xa_air_r2v_blk_loop(std::vector<AlVal> insts, int64_t i, int64_t n, auto p0_m, auto p1_m, auto want_bin, auto vt, auto taken, auto lane_m, auto pair_m, auto skip_b, auto bin_m, auto pend_st, auto fwd_m, auto sub_m, auto acc, auto chg) {
  if (i >= n) {
    return al_list(
      al_if(al_truthy(chg), [&]() { return xa_air_list_to_vec(al_reverse(al_if(al_is_null(pend_st), [&]() { return acc; }, [&]() { return al_cons(al_nth(int64_t{3}, pend_st), acc); }))); }, [&]() { return insts; }),
      taken,
      sub_m,
      chg
    );
  } else {
    const auto ins_raw = al_vec_ref(insts, i);
    const auto ins0 = [&]() -> AlVal {
      if (al_len(fwd_m) == int64_t{0}) {
        return ins_raw;
      } else {
        return xa_air_mk_inst(
          xa_air_inst_dsts(ins_raw),
          xa_air_inst_op(ins_raw),
          xa_air_opt_subst_ops(xa_air_inst_args(ins_raw), fwd_m, nullptr),
          xa_air_inst_facts(ins_raw),
          xa_air_inst_src(ins_raw),
          xa_air_inst_attrs(ins_raw)
        );
      }
    }();
    const auto op = al_str(xa_air_inst_op(ins0));
    const auto as = xa_air_inst_args(ins0);
    const auto ds = xa_air_inst_dsts(ins0);
    const auto one = (al_is_pair(ds) && al_is_null(al_tail(ds)));
    const auto dnm = al_if(al_truthy(one), [&]() { return xa_air_v_dst_name(al_head(ds)); }, [&]() { return nullptr; });
    const auto v2ty = xa_air_r2v_v2ty();
    if ((!al_is_null(pend_st)) &&
      al_equal(op, "l.store") &&
      (xa_list_len(as) == int64_t{4}) &&
      al_is_null(xa_air_inst_attrs(ins0)) &&
      al_is_null(xa_air_inst_facts(ins0)) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("imm-type")) &&
      al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, as))), "f64") &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, as)), al_nth(int64_t{0}, pend_st)) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, as)), al_sym("imm-i")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, as)), al_fx_add(al_nth(int64_t{1}, pend_st), int64_t{8})) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{3}, as)), al_sym("var")) &&
      al_truthy([&]() -> AlVal {
        const auto blim = xa_air_r2v_f64_lim_scan(
          xa_air_v_val_facts(al_nth(int64_t{0}, pend_st), vt),
          int64_t{-1},
          nullptr
        );
        return ((blim > int64_t{0}) &&
          (al_nth(int64_t{1}, pend_st) >= int64_t{11}) &&
          (al_fx_add(al_nth(int64_t{1}, pend_st), int64_t{16}) <= blim));
      }()) &&
      (!(al_is_null(al_get(pair_m, al_cat(al_nth(int64_t{2}, pend_st), al_cat("|", xa_air_v_op_arg1(al_nth(int64_t{3}, as))))))))) {
      const auto vv = al_get(pair_m, al_cat(al_nth(int64_t{2}, pend_st), al_cat("|", xa_air_v_op_arg1(al_nth(int64_t{3}, as)))));
      const auto vst = xa_air_mk_inst(
        nullptr,
        "v.store",
        al_list(
          al_list(al_sym("imm-type"), v2ty),
          al_nth(int64_t{1}, as),
          al_list(al_sym("imm-i"), al_nth(int64_t{1}, pend_st)),
          al_list(al_sym("var"), vv)
        ),
        nullptr,
        nullptr,
        nullptr
      );
      return xa_air_r2v_blk_loop(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        p0_m,
        p1_m,
        want_bin,
        vt,
        taken,
        lane_m,
        pair_m,
        skip_b,
        bin_m,
        nullptr,
        fwd_m,
        sub_m,
        al_cons(vst, acc),
        true
      );
    } else if (al_equal(op, "l.store") &&
      (xa_list_len(as) == int64_t{4}) &&
      al_is_null(xa_air_inst_attrs(ins0)) &&
      al_is_null(xa_air_inst_facts(ins0)) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("imm-type")) &&
      al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, as))), "f64") &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, as)), al_sym("imm-i")) &&
      al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(int64_t{2}, as)))) &&
      (xa_air_v_op_arg1(al_nth(int64_t{2}, as)) >= int64_t{0}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{3}, as)), al_sym("var"))) {
      const auto acc1 = al_if(al_is_null(pend_st), [&]() { return acc; }, [&]() { return al_cons(al_nth(int64_t{3}, pend_st), acc); });
      return xa_air_r2v_blk_loop(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        p0_m,
        p1_m,
        want_bin,
        vt,
        taken,
        lane_m,
        pair_m,
        skip_b,
        bin_m,
        al_list(
          xa_air_v_op_arg1(al_nth(int64_t{1}, as)),
          xa_air_v_op_arg1(al_nth(int64_t{2}, as)),
          xa_air_v_op_arg1(al_nth(int64_t{3}, as)),
          ins0
        ),
        fwd_m,
        sub_m,
        acc1,
        chg
      );
    } else if (!al_is_null(pend_st)) {
      return xa_air_r2v_blk_loop(
        insts,
        i,
        n,
        p0_m,
        p1_m,
        want_bin,
        vt,
        taken,
        lane_m,
        pair_m,
        skip_b,
        bin_m,
        nullptr,
        fwd_m,
        sub_m,
        al_cons(al_nth(int64_t{3}, pend_st), acc),
        chg
      );
    } else if (al_truthy(one) && al_equal(op, "l.load") && al_has(p0_m, dnm)) {
      const auto p1 = al_get(p0_m, dnm);
      const auto vnm = xa_air_opt_loop_fresh_blk("_slp_ld", "", i, vt, taken);
      const auto vld = xa_air_mk_inst(
        al_list(al_list(vnm, v2ty)),
        "v.load",
        al_list(
          al_list(al_sym("imm-type"), v2ty),
          al_nth(int64_t{1}, as),
          al_nth(int64_t{2}, as)
        ),
        nullptr,
        nullptr,
        nullptr
      );
      const auto e0 = xa_air_opt_loop_fresh_blk("_slp_e0_", "", i, vt, al_put(taken, vnm, true));
      const auto e1 = xa_air_opt_loop_fresh_blk(
        "_slp_e1_",
        "",
        i,
        vt,
        al_put(al_put(taken, vnm, true), e0, true)
      );
      const auto ex0 = xa_air_mk_inst(
        al_list(al_list(e0, "f64")),
        "v.extract",
        al_list(
          al_list(al_sym("imm-type"), "f64"),
          al_list(al_sym("var"), vnm),
          al_list(al_sym("imm-i"), int64_t{0})
        ),
        nullptr,
        nullptr,
        nullptr
      );
      const auto ex1 = xa_air_mk_inst(
        al_list(al_list(e1, "f64")),
        "v.extract",
        al_list(
          al_list(al_sym("imm-type"), "f64"),
          al_list(al_sym("var"), vnm),
          al_list(al_sym("imm-i"), int64_t{1})
        ),
        nullptr,
        nullptr,
        nullptr
      );
      const auto lm1 = al_put(al_put(al_put(al_put(lane_m, dnm, al_list(vnm, int64_t{0})), p1, al_list(vnm, int64_t{1})), e0, al_list(vnm, int64_t{0})), e1, al_list(vnm, int64_t{1}));
      const auto pm1 = al_put(al_put(pair_m, al_cat(dnm, al_cat("|", p1)), vnm), al_cat(e0, al_cat("|", e1)), vnm);
      const auto tk1 = al_put(al_put(al_put(taken, vnm, true), e0, true), e1, true);
      const auto fm1 = al_put(al_put(fwd_m, dnm, al_list(al_sym("var"), e0)), p1, al_list(al_sym("var"), e1));
      const auto sm1 = al_put(al_put(sub_m, dnm, al_list(al_sym("var"), e0)), p1, al_list(al_sym("var"), e1));
      return xa_air_r2v_blk_loop(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        p0_m,
        p1_m,
        want_bin,
        vt,
        tk1,
        lm1,
        pm1,
        skip_b,
        bin_m,
        nullptr,
        fm1,
        sm1,
        al_cons(ex1, al_cons(ex0, al_cons(vld, acc))),
        true
      );
    } else if (al_truthy(one) && ((al_equal(op, "l.load") && al_has(p1_m, dnm)) || al_has(skip_b, dnm))) {
      return xa_air_r2v_blk_loop(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        p0_m,
        p1_m,
        want_bin,
        vt,
        taken,
        lane_m,
        pair_m,
        skip_b,
        bin_m,
        nullptr,
        fwd_m,
        sub_m,
        acc,
        true
      );
    } else if (al_truthy(one) &&
      al_has(want_bin, dnm) &&
      al_truthy([&]() -> AlVal {
        const auto wb = al_get(want_bin, dnm);
        const auto ra = xa_air_r2v_pair_ready(al_nth(int64_t{2}, wb), al_nth(int64_t{4}, wb), lane_m, pair_m);
        const auto rb = xa_air_r2v_pair_ready(al_nth(int64_t{3}, wb), al_nth(int64_t{5}, wb), lane_m, pair_m);
        return ((!al_is_null(ra)) &&
          (!al_is_null(rb)) &&
          (al_eq(al_head(ra), al_sym("vec")) || al_eq(al_head(rb), al_sym("vec"))));
      }())) {
      const auto wb = al_get(want_bin, dnm);
      const auto bnm = al_nth(int64_t{0}, wb);
      const auto bop = al_nth(int64_t{1}, wb);
      const auto ra = xa_air_r2v_pair_ready(al_nth(int64_t{2}, wb), al_nth(int64_t{4}, wb), lane_m, pair_m);
      const auto rb = xa_air_r2v_pair_ready(al_nth(int64_t{3}, wb), al_nth(int64_t{5}, wb), lane_m, pair_m);
      const auto ea = xa_air_r2v_emit_vec_op(ra, v2ty, al_cat("_slp_a", al_str(i)), vt, taken, acc);
      const auto eb = xa_air_r2v_emit_vec_op(
        rb,
        v2ty,
        al_cat("_slp_b", al_str(i)),
        vt,
        al_nth(int64_t{2}, ea),
        al_nth(int64_t{1}, ea)
      );
      const auto vnm = xa_air_opt_loop_fresh_blk("_slp_v", "", i, vt, al_nth(int64_t{2}, eb));
      const auto vins = xa_air_mk_inst(
        al_list(al_list(vnm, v2ty)),
        xa_air_r2v_fop(bop),
        al_list(al_nth(int64_t{0}, ea), al_nth(int64_t{0}, eb)),
        nullptr,
        nullptr,
        nullptr
      );
      const auto e0 = xa_air_opt_loop_fresh_blk(
        "_slp_x0_",
        "",
        i,
        vt,
        al_put(al_nth(int64_t{2}, eb), vnm, true)
      );
      const auto e1 = xa_air_opt_loop_fresh_blk(
        "_slp_x1_",
        "",
        i,
        vt,
        al_put(al_put(al_nth(int64_t{2}, eb), vnm, true), e0, true)
      );
      const auto ex0 = xa_air_mk_inst(
        al_list(al_list(e0, "f64")),
        "v.extract",
        al_list(
          al_list(al_sym("imm-type"), "f64"),
          al_list(al_sym("var"), vnm),
          al_list(al_sym("imm-i"), int64_t{0})
        ),
        nullptr,
        nullptr,
        nullptr
      );
      const auto ex1 = xa_air_mk_inst(
        al_list(al_list(e1, "f64")),
        "v.extract",
        al_list(
          al_list(al_sym("imm-type"), "f64"),
          al_list(al_sym("var"), vnm),
          al_list(al_sym("imm-i"), int64_t{1})
        ),
        nullptr,
        nullptr,
        nullptr
      );
      const auto tk1 = al_put(al_put(al_put(al_nth(int64_t{2}, eb), vnm, true), e0, true), e1, true);
      const auto lm1 = al_put(al_put(al_put(al_put(lane_m, dnm, al_list(vnm, int64_t{0})), bnm, al_list(vnm, int64_t{1})), e0, al_list(vnm, int64_t{0})), e1, al_list(vnm, int64_t{1}));
      const auto pm1 = al_put(al_put(pair_m, al_cat(dnm, al_cat("|", bnm)), vnm), al_cat(e0, al_cat("|", e1)), vnm);
      const auto fm1 = al_put(al_put(fwd_m, dnm, al_list(al_sym("var"), e0)), bnm, al_list(al_sym("var"), e1));
      const auto sm1 = al_put(al_put(sub_m, dnm, al_list(al_sym("var"), e0)), bnm, al_list(al_sym("var"), e1));
      return xa_air_r2v_blk_loop(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        p0_m,
        p1_m,
        want_bin,
        vt,
        tk1,
        lm1,
        pm1,
        al_put(skip_b, bnm, true),
        bin_m,
        nullptr,
        fm1,
        sm1,
        al_cons(ex1, al_cons(ex0, al_cons(vins, al_nth(int64_t{1}, eb)))),
        true
      );
    } else if (al_truthy(one) &&
      (!al_is_null(xa_air_r2v_fop(op))) &&
      (xa_list_len(as) == int64_t{2}) &&
      al_is_null(xa_air_inst_attrs(ins0)) &&
      al_is_null(xa_air_inst_facts(ins0))) {
      const auto a0 = al_nth(int64_t{0}, as);
      const auto a1 = al_nth(int64_t{1}, as);
      const auto k0a = xa_air_r2v_lkey(a0, lane_m, int64_t{0});
      const auto k0b = xa_air_r2v_lkey(a1, lane_m, int64_t{0});
      const auto k1a = xa_air_r2v_lkey(a0, lane_m, int64_t{1});
      const auto k1b = xa_air_r2v_lkey(a1, lane_m, int64_t{1});
      const auto has_v0 = ((!al_is_null(k0a)) &&
        (!al_is_null(k0b)) &&
        (al_eq(al_head(k0a), al_sym("vec")) || al_eq(al_head(k0b), al_sym("vec"))));
      const auto has_v1 = ((!al_is_null(k1a)) &&
        (!al_is_null(k1b)) &&
        (al_eq(al_head(k1a), al_sym("vec")) || al_eq(al_head(k1b), al_sym("vec"))));
      const auto bkey1 = al_if(al_truthy(has_v1), [&]() { return al_cat(op, al_cat(":", al_cat(al_str(al_head(k1a)), al_cat(":", al_cat(al_tail(k1a), al_cat("|", al_cat(al_str(al_head(k1b)), al_cat(":", al_tail(k1b))))))))); }, [&]() { return nullptr; });
      const auto hit0 = al_if(al_is_null(bkey1), [&]() { return nullptr; }, [&]() { return al_get(bin_m, bkey1); });
      if (!al_is_null(hit0)) {
        const auto ea = xa_air_r2v_emit_vec_op(k1a, v2ty, al_cat("_slp_a", al_str(i)), vt, taken, acc);
        const auto eb = xa_air_r2v_emit_vec_op(
          k1b,
          v2ty,
          al_cat("_slp_b", al_str(i)),
          vt,
          al_nth(int64_t{2}, ea),
          al_nth(int64_t{1}, ea)
        );
        const auto vnm = xa_air_opt_loop_fresh_blk("_slp_v", "", i, vt, al_nth(int64_t{2}, eb));
        const auto vins = xa_air_mk_inst(
          al_list(al_list(vnm, v2ty)),
          xa_air_r2v_fop(op),
          al_list(al_nth(int64_t{0}, ea), al_nth(int64_t{0}, eb)),
          nullptr,
          nullptr,
          nullptr
        );
        const auto e0 = xa_air_opt_loop_fresh_blk(
          "_slp_x0_",
          "",
          i,
          vt,
          al_put(al_nth(int64_t{2}, eb), vnm, true)
        );
        const auto e1 = xa_air_opt_loop_fresh_blk(
          "_slp_x1_",
          "",
          i,
          vt,
          al_put(al_put(al_nth(int64_t{2}, eb), vnm, true), e0, true)
        );
        const auto ex0 = xa_air_mk_inst(
          al_list(al_list(e0, "f64")),
          "v.extract",
          al_list(
            al_list(al_sym("imm-type"), "f64"),
            al_list(al_sym("var"), vnm),
            al_list(al_sym("imm-i"), int64_t{0})
          ),
          nullptr,
          nullptr,
          nullptr
        );
        const auto ex1 = xa_air_mk_inst(
          al_list(al_list(e1, "f64")),
          "v.extract",
          al_list(
            al_list(al_sym("imm-type"), "f64"),
            al_list(al_sym("var"), vnm),
            al_list(al_sym("imm-i"), int64_t{1})
          ),
          nullptr,
          nullptr,
          nullptr
        );
        const auto tk1 = al_put(al_put(al_put(al_nth(int64_t{2}, eb), vnm, true), e0, true), e1, true);
        const auto lm1 = al_put(al_put(al_put(al_put(lane_m, hit0, al_list(vnm, int64_t{0})), dnm, al_list(vnm, int64_t{1})), e0, al_list(vnm, int64_t{0})), e1, al_list(vnm, int64_t{1}));
        const auto pm1 = al_put(al_put(pair_m, al_cat(hit0, al_cat("|", dnm)), vnm), al_cat(e0, al_cat("|", e1)), vnm);
        const auto fm1 = al_put(al_put(fwd_m, hit0, al_list(al_sym("var"), e0)), dnm, al_list(al_sym("var"), e1));
        const auto sm1 = al_put(sub_m, dnm, al_list(al_sym("var"), e1));
        return xa_air_r2v_blk_loop(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          p0_m,
          p1_m,
          want_bin,
          vt,
          tk1,
          lm1,
          pm1,
          skip_b,
          al_del(bin_m, bkey1),
          nullptr,
          fm1,
          sm1,
          al_cons(ex1, al_cons(ex0, al_cons(vins, al_nth(int64_t{1}, eb)))),
          true
        );
      } else if (al_truthy(has_v0)) {
        const auto bkey0 = al_cat(op, al_cat(":", al_cat(al_str(al_head(k0a)), al_cat(":", al_cat(al_tail(k0a), al_cat("|", al_cat(al_str(al_head(k0b)), al_cat(":", al_tail(k0b)))))))));
        return xa_air_r2v_blk_loop(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          p0_m,
          p1_m,
          want_bin,
          vt,
          taken,
          lane_m,
          pair_m,
          skip_b,
          al_put(bin_m, bkey0, dnm),
          nullptr,
          fwd_m,
          sub_m,
          al_cons(ins0, acc),
          chg
        );
      } else {
        return xa_air_r2v_blk_loop(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          p0_m,
          p1_m,
          want_bin,
          vt,
          taken,
          lane_m,
          pair_m,
          skip_b,
          bin_m,
          nullptr,
          fwd_m,
          sub_m,
          al_cons(ins0, acc),
          chg
        );
      }
    } else {
      return xa_air_r2v_blk_loop(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        p0_m,
        p1_m,
        want_bin,
        vt,
        taken,
        lane_m,
        pair_m,
        skip_b,
        bin_m,
        nullptr,
        fwd_m,
        sub_m,
        al_cons(ins0, acc),
        chg
      );
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_r2v_blks(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto vt, auto taken, auto sub_m, auto acc, auto chg) {
  if (b >= nb) {
    return al_list(xa_air_list_to_vec(al_reverse(acc)), sub_m, chg);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto iv = xa_air_blk_insts(blk);
    const auto ni = al_len(iv);
    const auto seeds = al_if((ni >= int64_t{8}), [&]() { return xa_air_r2v_store_seeds(iv, int64_t{0}, ni, nullptr); }, [&]() { return nullptr; });
    const auto dp = al_if(al_is_null(seeds), [&]() { return nullptr; }, [&]() { return xa_air_r2v_def_pos(iv, int64_t{0}, ni, AlMap{}, AlMap{}); });
    const auto wr = [&]() -> AlVal {
      if (al_is_null(dp)) {
        return nullptr;
      } else {
        return xa_air_r2v_want_walk(
          seeds,
          al_head(dp),
          al_tail(dp),
          AlMap{},
          AlMap{},
          AlMap{},
          int64_t{256}
        );
      }
    }();
    const auto want_ld = al_if(al_is_null(wr), [&]() { return nullptr; }, [&]() { return al_head(wr); });
    const auto want_bin = al_if(al_is_null(wr), [&]() { return nullptr; }, [&]() { return al_tail(wr); });
    const auto ldms = [&]() -> AlVal {
      if ((!al_is_null(want_ld)) && (al_len(want_ld) > int64_t{0})) {
        return xa_air_r2v_build_ld_maps(
          al_map_keys(want_ld),
          want_ld,
          al_tail(dp),
          iv,
          vt,
          AlMap{},
          AlMap{}
        );
      } else {
        return nullptr;
      }
    }();
    const auto r = [&]() -> AlVal {
      if ((!al_is_null(ldms)) && (al_len(al_head(ldms)) > int64_t{0})) {
        return xa_air_r2v_blk_loop(
          iv,
          int64_t{0},
          ni,
          al_head(ldms),
          al_tail(ldms),
          want_bin,
          vt,
          taken,
          AlMap{},
          AlMap{},
          AlMap{},
          AlMap{},
          nullptr,
          AlMap{},
          AlMap{},
          nullptr,
          nullptr
        );
      } else {
        return al_list(iv, taken, AlMap{}, nullptr);
      }
    }();
    const auto nblk = [&]() -> AlVal {
      if (al_truthy(al_nth(int64_t{3}, r))) {
        return xa_air_mk_blk(
          b,
          xa_air_blk_name(blk),
          xa_air_blk_params(blk),
          al_nth(int64_t{0}, r),
          xa_air_blk_term(blk),
          xa_air_blk_attrs(blk)
        );
      } else {
        return blk;
      }
    }();
    const auto sm1 = al_if((al_len(al_nth(int64_t{2}, r)) == int64_t{0}), [&]() { return sub_m; }, [&]() { return xa_air_r2m_merge_map(al_map_keys(al_nth(int64_t{2}, r)), al_nth(int64_t{2}, r), sub_m); });
    return xa_air_r2v_blks(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      vt,
      al_nth(int64_t{1}, r),
      sm1,
      al_cons(nblk, acc),
      al_or(chg, [&]() -> AlVal { return al_nth(int64_t{3}, r); })
    );
  }
}

[[nodiscard]] AlVal xa_air_opt_r2_slp2_fn(auto fn) {
  if ((!al_truthy(xa_air_opt_loop_enabled_p(fn))) ||
    al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "opt-size"))) {
    return fn;
  } else {
    const auto blocks = xa_air_fn_blocks(fn);
    const auto nb = al_len(blocks);
    const auto r = xa_air_r2v_blks(
      blocks,
      int64_t{0},
      nb,
      xa_air_fn_valtbl(fn),
      AlMap{},
      AlMap{},
      nullptr,
      nullptr
    );
    if (!(al_truthy(al_nth(int64_t{2}, r)))) {
      return fn;
    } else {
      const auto blks1 = al_nth(int64_t{0}, r);
      const auto sm = al_nth(int64_t{1}, r);
      if ((al_len(sm) > int64_t{0}) && (!(al_truthy(xa_air_r2u_facts_clean_p(fn, blocks, sm))))) {
        return fn;
      } else {
        const auto blks2 = al_if((al_len(sm) == int64_t{0}), [&]() { return blks1; }, [&]() { return xa_air_opt_apply_subst_blks(blks1, int64_t{0}, nb, sm, nullptr); });
        return xa_air_opt_l_cfg_dce(xa_air_opt_rebuild_fn(fn, blks2));
      }
    }
  }
}

/// Record derived-bound (`ubv:`/`ub8v:`) and dominating `ult` (`ul:`/`um:`) facts along one branch edge in dom-prop `ptr-m`.
[[nodiscard]] AlVal xa_air_opt_dp_rel_edge(auto cinfo, auto pol, auto ptr_m, auto srng) {
  if (!al_is_pair(cinfo)) {
    return ptr_m;
  } else {
    const auto op0 = al_head(cinfo);
    const auto op = al_if(al_truthy(pol), [&]() { return op0; }, [&]() { return xa_air_opt_l_dp_neg_cmp(op0); });
    const auto a = al_nth(int64_t{1}, cinfo);
    const auto b = al_nth(int64_t{2}, cinfo);
    if (al_equal(op, "l.ult") &&
      al_eq(xa_air_v_op_tag(a), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(b), al_sym("var"))) {
      const auto ia = xa_air_v_op_arg1(a);
      const auto lb = xa_air_v_op_arg1(b);
      const auto p1 = al_put(ptr_m, al_cat("ul:", al_cat(ia, al_cat(":", lb))), true);
      const auto ak = al_get(ptr_m, al_cat("ak:", ia));
      const auto br = al_if(al_is_null(ak), [&]() { return nullptr; }, [&]() { return al_get(srng, al_head(ak)); });
      if ((!al_is_null(ak)) &&
        al_is_pair(br) &&
        (!al_is_null(al_head(br))) &&
        (al_head(br) >= int64_t{0}) &&
        (!al_is_null(al_tail(br))) &&
        (al_tail(br) <= int64_t{4611686018427387903LL})) {
        const auto mk = al_cat("um:", al_cat(al_head(ak), al_cat(":", lb)));
        const auto old = al_get(p1, mk);
        const auto p2 = al_put(p1, al_cat("ul:", al_cat(al_head(ak), al_cat(":", lb))), true);
        if (al_is_int(old) && (old >= al_tail(ak))) {
          return p2;
        } else {
          return al_put(p2, mk, al_tail(ak));
        }
      } else {
        return p1;
      }
    } else if (al_equal(op, "l.le") ||
      al_equal(op, "l.lt") ||
      al_equal(op, "l.ge") ||
      al_equal(op, "l.gt")) {
      const auto sw = (al_equal(op, "l.ge") || al_equal(op, "l.gt"));
      const auto lo_op = al_if(al_truthy(sw), [&]() { return b; }, [&]() { return a; });
      const auto hi_op = al_if(al_truthy(sw), [&]() { return a; }, [&]() { return b; });
      const auto st_p = (al_equal(op, "l.lt") || al_equal(op, "l.gt"));
      if (!(al_eq(xa_air_v_op_tag(lo_op), al_sym("var")) &&
        al_eq(xa_air_v_op_tag(hi_op), al_sym("var")))) {
        return ptr_m;
      } else {
        const auto an = xa_air_v_op_arg1(lo_op);
        const auto bn = xa_air_v_op_arg1(hi_op);
        const auto ra = al_get(srng, an);
        if (!(al_is_pair(ra) && (!al_is_null(al_head(ra))) && (al_head(ra) >= int64_t{0}))) {
          return ptr_m;
        } else {
          const auto b8 = al_get(ptr_m, al_cat("lb8:", bn));
          const auto bu = al_get(ptr_m, al_cat("lb:", bn));
          if (al_is_pair(b8) &&
            (al_fx_add(al_tail(b8), (al_truthy(st_p) ? int64_t{1} : int64_t{0})) >= int64_t{1})) {
            return al_put(ptr_m, al_cat("ub8v:", an), al_cons(al_head(b8), al_fx_add(al_tail(b8), (al_truthy(st_p) ? int64_t{1} : int64_t{0}))));
          } else if (al_is_pair(bu) &&
            (al_fx_add(al_tail(bu), (al_truthy(st_p) ? int64_t{1} : int64_t{0})) >= int64_t{1})) {
            return al_put(ptr_m, al_cat("ubv:", an), al_cons(al_head(bu), al_fx_add(al_tail(bu), (al_truthy(st_p) ? int64_t{1} : int64_t{0}))));
          } else {
            return ptr_m;
          }
        }
      }
    } else {
      return ptr_m;
    }
  }
}

/// True when `iv[i..end-1]` consists exclusively of strictly pure, non-trapping scalar instructions.
// local
[[nodiscard]] AlVal xa_air_r2tc_pure_prefix_p(std::vector<AlVal> iv, int64_t i, int64_t end) {
  if (i >= end) {
    return true;
  } else {
    const auto op = al_str(xa_air_inst_op(al_vec_ref(iv, i)));
    if (al_equal(op, "l.val.bits") ||
      al_equal(op, "l.eq") ||
      al_equal(op, "l.ne") ||
      al_equal(op, "l.lt") ||
      al_equal(op, "l.le") ||
      al_equal(op, "l.gt") ||
      al_equal(op, "l.ge") ||
      al_equal(op, "l.add") ||
      al_equal(op, "l.sub") ||
      al_equal(op, "l.bitcast") ||
      al_equal(op, "h.const")) {
      return xa_air_r2tc_pure_prefix_p(iv, al_fx_add(i, int64_t{1}), end);
    } else {
      return nullptr;
    }
  }
}

/// True when every operand in `ops` is an immediate or a direct `(var p)` belonging to entry parameter set `pset`.
// local
[[nodiscard]] AlVal xa_air_r2tc_args_in_params_p(auto ops, auto pset) {
  if (al_is_null(ops)) {
    return true;
  } else {
    const auto tg = xa_air_v_op_tag(al_head(ops));
    if (al_eq(tg, al_sym("imm-i")) ||
      al_eq(tg, al_sym("imm-f")) ||
      al_eq(tg, al_sym("imm-nil")) ||
      al_eq(tg, al_sym("imm-t")) ||
      al_eq(tg, al_sym("imm-sym")) ||
      (al_eq(tg, al_sym("var")) && al_has(pset, xa_air_v_op_arg1(al_head(ops))))) {
      return xa_air_r2tc_args_in_params_p(al_tail(ops), pset);
    } else {
      return nullptr;
    }
  }
}

/// Match a self-recursive function whose entry block has a strictly pure prefix ending in `br (l.eq (l.val.bits p_k) K) base rec`
/// where `base` is empty and ends in `tailcall`/`tailcall.u` using ONLY entry parameters or immediates.
// local
[[nodiscard]] AlVal xa_air_r2tc_match(auto fn) {
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = al_len(blocks);
  const auto bi = xa_air_fn_blkidx(fn);
  if ((nb < int64_t{3}) ||
    al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "opt-size")) ||
    al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "wproof-body"))) {
    return nullptr;
  } else {
    const auto b0 = al_at_c<0>(blocks);
    const auto iv0 = xa_air_blk_insts(b0);
    const auto n0 = al_len(iv0);
    const auto tm0 = xa_air_blk_term(b0);
    if (al_is_null(tm0) ||
      (!(al_equal(al_str(xa_air_term_op(tm0)), "br"))) ||
      (!al_is_null(xa_air_term_attrs(tm0))) ||
      (n0 < int64_t{2}) ||
      (n0 > int64_t{4}) ||
      (!(al_truthy(xa_air_r2tc_pure_prefix_p(iv0, int64_t{0}, al_fx_sub(n0, int64_t{1})))))) {
      return nullptr;
    } else {
      const auto ci = al_vec_ref(iv0, al_fx_sub(n0, int64_t{1}));
      const auto cop = al_str(xa_air_inst_op(ci));
      const auto cas = xa_air_inst_args(ci);
      const auto tas = xa_air_term_args(tm0);
      const auto ok = al_and(
        al_equal(cop, "l.eq"),
        [&]() -> AlVal {
          return al_and(
            (xa_list_len(cas) == int64_t{2}),
            [&]() -> AlVal {
              return al_and(
                al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, cas)), al_sym("var")),
                [&]() -> AlVal {
                  return al_and(
                    al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, cas)), al_sym("imm-i")),
                    [&]() -> AlVal {
                      return al_and(
                        xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(int64_t{1}, cas))),
                        [&]() -> AlVal {
                          return ((xa_list_len(tas) >= int64_t{3}) &&
                            al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, tas)), al_sym("var")) &&
                            al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, tas)), xa_air_v_dst_name(al_head(xa_air_inst_dsts(ci)))) &&
                            al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, tas)), al_sym("blk-ref")) &&
                            al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, tas))));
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
      const auto bid = al_if(al_truthy(ok), [&]() { return al_get(bi, al_str(xa_air_v_op_arg1(al_nth(int64_t{1}, tas)))); }, [&]() { return nullptr; });
      const auto bb = al_if(al_is_null(bid), [&]() { return nullptr; }, [&]() { return al_vec_ref(blocks, bid); });
      const auto tmb = al_if(al_is_null(bb), [&]() { return nullptr; }, [&]() { return xa_air_blk_term(bb); });
      const auto tcop = al_if(al_is_null(tmb), [&]() { return ""; }, [&]() { return al_str(xa_air_term_op(tmb)); });
      const auto pset = xa_air_opt_loop_dset(xa_air_blk_params(b0), AlMap{});
      const auto tc_ok = al_and(
        (!al_is_null(bb)),
        [&]() -> AlVal {
          return al_and(
            (al_len(xa_air_blk_insts(bb)) == int64_t{0}),
            [&]() -> AlVal {
              return al_and(
                (!(al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(bb), "handler")))),
                [&]() -> AlVal {
                  return al_and(
                    (!(al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(bb), "loop-header")))),
                    [&]() -> AlVal {
                      return al_and(
                        (al_equal(tcop, "tailcall") || al_equal(tcop, "tailcall.u")),
                        [&]() -> AlVal {
                          return al_and(
                            al_is_pair(xa_air_term_args(tmb)),
                            [&]() -> AlVal {
                              return al_and(
                                al_eq(xa_air_v_op_tag(al_head(xa_air_term_args(tmb))), al_sym("imm-sym")),
                                [&]() -> AlVal {
                                  return al_and(
                                    (!(al_equal(al_str(xa_air_v_op_arg1(al_head(xa_air_term_args(tmb)))), al_str(xa_air_fn_name(fn))))),
                                    [&]() -> AlVal {
                                      return xa_air_r2tc_args_in_params_p(al_tail(xa_air_term_args(tmb)), pset);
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
      const auto pidx = [&]() -> AlVal {
        if (al_truthy(tc_ok)) {
          return xa_air_r2rl_param_of(
            xa_air_v_op_arg1(al_nth(int64_t{0}, cas)),
            xa_air_blk_params(b0),
            iv0,
            iv0,
            int64_t{0}
          );
        } else {
          return int64_t{-1};
        }
      }();
      if (pidx < int64_t{0}) {
        return nullptr;
      } else {
        return al_list(
          pidx,
          xa_air_v_op_arg1(al_nth(int64_t{1}, cas)),
          xa_air_term_args(tmb),
          xa_air_term_attrs(tmb),
          bid,
          (al_equal(tcop, "tailcall.u") ? "call.u" : "call")
        );
      }
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_r2tc_find_call(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto fname, int64_t np, int64_t nret, int64_t skip_b, auto inst_tgts) {
  if (b >= nb) {
    return nullptr;
  } else {
    const auto blk = al_vec_ref(blocks, b);
    if ((b == skip_b) ||
      al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")) ||
      al_has(inst_tgts, al_str(xa_air_blk_name(blk))) ||
      (!(al_truthy(xa_air_r2rl_no_reg_p(xa_air_blk_insts(blk), int64_t{0}, al_len(xa_air_blk_insts(blk))))))) {
      return xa_air_r2tc_find_call(
        blocks,
        al_fx_add(b, int64_t{1}),
        nb,
        fname,
        np,
        nret,
        skip_b,
        inst_tgts
      );
    } else {
      const auto iv = xa_air_blk_insts(blk);
      const auto hit = xa_air_r2tc_find_inst(iv, int64_t{0}, al_len(iv), fname, np, nret);
      if (al_is_null(hit)) {
        return xa_air_r2tc_find_call(
          blocks,
          al_fx_add(b, int64_t{1}),
          nb,
          fname,
          np,
          nret,
          skip_b,
          inst_tgts
        );
      } else {
        return al_cons(b, hit);
      }
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_r2tc_find_inst(std::vector<AlVal> insts, int64_t i, int64_t n, auto fname, int64_t np, int64_t nret) {
  if (i >= n) {
    return nullptr;
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto ds = xa_air_inst_dsts(ins);
    const auto as = xa_air_inst_args(ins);
    if ((al_equal(op, "call") || al_equal(op, "call.u")) &&
      (xa_list_len(ds) == nret) &&
      al_is_null(xa_air_inst_facts(ins)) &&
      al_is_pair(as) &&
      al_eq(xa_air_v_op_tag(al_head(as)), al_sym("imm-sym")) &&
      al_equal(al_str(xa_air_v_op_arg1(al_head(as))), fname) &&
      (xa_list_len(al_tail(as)) == np)) {
      return al_list(i, ins);
    } else {
      return xa_air_r2tc_find_inst(insts, al_fx_add(i, int64_t{1}), n, fname, np, nret);
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_r2tc_fresh_dsts(auto ds, auto pfx, int64_t k, auto vt, auto taken, auto dacc, auto vacc) {
  if (al_is_null(ds)) {
    return al_list(al_reverse(dacc), al_reverse(vacc), taken);
  } else {
    const auto d = al_head(ds);
    const auto nm = xa_air_opt_loop_fresh_blk(pfx, "", k, vt, taken);
    return xa_air_r2tc_fresh_dsts(
      al_tail(ds),
      pfx,
      al_fx_add(k, int64_t{1}),
      vt,
      al_put(taken, nm, true),
      al_cons(al_list(nm, xa_air_v_dst_type(d)), dacc),
      al_cons(al_list(al_sym("var"), nm), vacc)
    );
  }
}

[[nodiscard]] AlVal xa_air_opt_r2_rec_tc_peel_fn(auto fn) {
  const auto sp = xa_air_r2tc_match(fn);
  if (al_is_null(sp)) {
    return fn;
  } else {
    const auto blocks = xa_air_fn_blocks(fn);
    const auto nb = al_len(blocks);
    const auto vt = xa_air_fn_valtbl(fn);
    const auto bi = xa_air_fn_blkidx(fn);
    const auto inst_tgts = xa_air_dbp_inst_tgts_blks(blocks, int64_t{0}, nb, AlMap{});
    const auto site = xa_air_r2tc_find_call(
      blocks,
      int64_t{1},
      nb,
      al_str(xa_air_fn_name(fn)),
      xa_list_len(xa_air_fn_params(fn)),
      xa_list_len(xa_air_fn_rets(fn)),
      al_nth(int64_t{4}, sp),
      inst_tgts
    );
    if (al_is_null(site) ||
      al_has(inst_tgts, al_str(xa_air_blk_name(al_vec_ref(blocks, al_nth(int64_t{4}, sp)))))) {
      return fn;
    } else {
      const auto pidx = al_nth(int64_t{0}, sp);
      const auto kval = al_nth(int64_t{1}, sp);
      const auto tc_args = al_nth(int64_t{2}, sp);
      const auto tc_attrs = al_nth(int64_t{3}, sp);
      const auto bid = al_nth(int64_t{0}, site);
      const auto idx = al_nth(int64_t{1}, site);
      const auto cins = al_nth(int64_t{2}, site);
      const auto cds = xa_air_inst_dsts(cins);
      const auto cargs = al_tail(xa_air_inst_args(cins));
      const auto blk = al_vec_ref(blocks, bid);
      const auto iv = xa_air_blk_insts(blk);
      const auto ni = al_len(iv);
      const auto ps0 = xa_air_blk_params(al_at_c<0>(blocks));
      const auto pmap = xa_air_r2j_bind_params(ps0, cargs, AlMap{});
      if (!(al_truthy(xa_air_r2u_facts_clean_p(fn, blocks, pmap)))) {
        return fn;
      } else {
        const auto argk = al_nth(pidx, cargs);
        const auto is_val = al_equal(al_str(xa_air_v_param_type(al_nth(pidx, ps0))), "val");
        const auto vb = xa_air_opt_loop_fresh_blk("_tcb_", "", int64_t{0}, vt, AlMap{});
        const auto cm = xa_air_opt_loop_fresh_blk("_tcc_", "", int64_t{0}, vt, al_put(AlMap{}, vb, true));
        const auto tk0 = al_put(al_put(AlMap{}, vb, true), cm, true);
        const auto df = xa_air_r2tc_fresh_dsts(cds, "_tcf_", int64_t{0}, vt, tk0, nullptr, nullptr);
        const auto ds = xa_air_r2tc_fresh_dsts(
          cds,
          "_tcs_",
          int64_t{0},
          vt,
          al_nth(int64_t{2}, df),
          nullptr,
          nullptr
        );
        const auto fnm = xa_air_opt_loop_fresh_blk("tc_fast_", "", int64_t{0}, bi, AlMap{});
        const auto snm = xa_air_opt_loop_fresh_blk("tc_slow_", "", int64_t{0}, bi, al_put(AlMap{}, fnm, true));
        const auto cnm = xa_air_opt_loop_fresh_blk(
          "tc_cont_",
          "",
          int64_t{0},
          bi,
          al_put(al_put(AlMap{}, fnm, true), snm, true)
        );
        const auto pre_is = al_reverse(xa_air_opt_gvn_prefix(iv, int64_t{0}, idx, nullptr));
        const auto chk_is = [&]() -> AlVal {
          if (al_truthy(is_val)) {
            return al_list(
              xa_air_mk_inst(
                al_list(al_list(vb, "i64")),
                "l.val.bits",
                al_list(argk),
                nullptr,
                nullptr,
                nullptr
              ),
              xa_air_mk_inst(
                al_list(al_list(cm, "b1")),
                "l.eq",
                al_list(al_list(al_sym("var"), vb), al_list(al_sym("imm-i"), kval)),
                nullptr,
                nullptr,
                nullptr
              )
            );
          } else {
            return al_list(
              xa_air_mk_inst(
                al_list(al_list(cm, "b1")),
                "l.eq",
                al_list(argk, al_list(al_sym("imm-i"), kval)),
                nullptr,
                nullptr,
                nullptr
              )
            );
          }
        }();
        const auto nb_hd = xa_air_mk_blk(
          bid,
          xa_air_blk_name(blk),
          xa_air_blk_params(blk),
          xa_air_list_to_vec(xa_append_fast(pre_is, chk_is)),
          xa_air_mk_term(
            "br",
            al_list(
              al_list(al_sym("var"), cm),
              al_list(al_sym("blk-ref"), fnm, nullptr),
              al_list(al_sym("blk-ref"), snm, nullptr)
            ),
            nullptr,
            nullptr
          ),
          xa_air_blk_attrs(blk)
        );
        const auto f_args = al_cons(al_head(tc_args), xa_air_opt_subst_ops(al_tail(tc_args), pmap, nullptr));
        const auto f_attrs = [&]() -> AlVal {
          const auto mva = xa_air_v_get_attr(xa_air_inst_attrs(cins), "mv-exact");
          if (al_is_null(mva) || (!(al_is_null(xa_air_v_get_attr(tc_attrs, "mv-exact"))))) {
            return tc_attrs;
          } else {
            return al_cons(al_list("mv-exact", mva), tc_attrs);
          }
        }();
        const auto nb_f = xa_air_mk_blk(
          int64_t{-1},
          fnm,
          nullptr,
          xa_air_list_to_vec(
            al_list(
              xa_air_mk_inst(
                al_nth(int64_t{0}, df),
                al_nth(int64_t{5}, sp),
                f_args,
                nullptr,
                xa_air_inst_src(cins),
                f_attrs
              )
            )
          ),
          xa_air_mk_term(
            "jump",
            al_list(al_list(al_sym("blk-ref"), cnm, al_nth(int64_t{1}, df))),
            nullptr,
            nullptr
          ),
          nullptr
        );
        const auto nb_s = xa_air_mk_blk(
          int64_t{-1},
          snm,
          nullptr,
          xa_air_list_to_vec(
            al_list(
              xa_air_mk_inst(
                al_nth(int64_t{0}, ds),
                xa_air_inst_op(cins),
                xa_air_inst_args(cins),
                xa_air_inst_facts(cins),
                xa_air_inst_src(cins),
                xa_air_inst_attrs(cins)
              )
            )
          ),
          xa_air_mk_term(
            "jump",
            al_list(al_list(al_sym("blk-ref"), cnm, al_nth(int64_t{1}, ds))),
            nullptr,
            nullptr
          ),
          nullptr
        );
        const auto nb_c = xa_air_mk_blk(
          int64_t{-1},
          cnm,
          cds,
          xa_air_r1_vec_slice(iv, al_fx_add(idx, int64_t{1}), ni, nullptr),
          xa_air_blk_term(blk),
          xa_air_r2u_strip_lh(xa_air_blk_attrs(blk), nullptr)
        );
        const auto blks1 = xa_air_r2_apply_edits(blocks, int64_t{0}, nb, al_put(AlMap{}, bid, nb_hd), nullptr);
        return xa_air_opt_l_fn_core(
          xa_air_opt_rebuild_fn(
            fn,
            xa_air_opt_l_append_blks(blks1, int64_t{0}, nb, al_list(nb_f, nb_s, nb_c), nullptr)
          )
        );
      }
    }
  }
}

[[nodiscard]] AlVal xa_air_r2u_ren_he_insts(std::vector<AlVal> iv, int64_t i, int64_t n, auto vren, auto acc) {
  if (i >= n) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    const auto ins = al_vec_ref(iv, i);
    return xa_air_r2u_ren_he_insts(
      iv,
      al_fx_add(i, int64_t{1}),
      n,
      vren,
      al_cons(xa_air_mk_inst(
        xa_air_inst_dsts(ins),
        xa_air_inst_op(ins),
        xa_air_r2u_ren_ops(xa_air_inst_args(ins), vren, AlMap{}, "", "", "", nullptr),
        xa_air_inst_facts(ins),
        xa_air_inst_src(ins),
        xa_air_inst_attrs(ins)
      ), acc)
    );
  }
}

/// True when any target in `he-blk`'s terminator jumps back into `lset` (must reject in-place `he-clone-p`).
// local
[[nodiscard]] AlVal xa_air_r2u_he_reenters_ops(auto ops, auto lset, auto bi) {
  if (al_is_null(ops)) {
    return nullptr;
  } else if (al_eq(xa_air_v_op_tag(al_head(ops)), al_sym("blk-ref"))) {
    const auto bid = al_get(bi, al_str(xa_air_v_op_arg1(al_head(ops))));
    if ((!al_is_null(bid)) && al_has(lset, bid)) {
      return true;
    } else {
      return xa_air_r2u_he_reenters_ops(al_tail(ops), lset, bi);
    }
  } else if (al_eq(xa_air_v_op_tag(al_head(ops)), al_sym("sw-arm"))) {
    return xa_air_r2u_he_reenters_ops(
      al_cons(al_nth(int64_t{2}, al_head(ops)), al_tail(ops)),
      lset,
      bi
    );
  } else {
    return xa_air_r2u_he_reenters_ops(al_tail(ops), lset, bi);
  }
}

[[nodiscard]] AlVal xa_air_r2u_he_reenters_p(auto he_blk, auto lset, auto bi) {
  const auto tm = xa_air_blk_term(he_blk);
  if (al_is_null(tm)) {
    return nullptr;
  } else {
    return xa_air_r2u_he_reenters_ops(xa_air_term_args(tm), lset, bi);
  }
}

/// True when SSA name is a hoisted or CSE'd 64-bit constant (`_lhk_*` or `_c64_*`) that must never be folded back inline.
[[nodiscard]] AlVal xa_air_opt_r2_hoisted_var_p(auto name) {
  return al_and(
    al_is_str(name),
    [&]() -> AlVal {
      return al_and(
        (al_len(name) >= int64_t{5}),
        [&]() -> AlVal {
          return (al_string_eq_at(name, int64_t{0}, "_lhk_") || al_string_eq_at(name, int64_t{0}, "_c64_"));
        }
      );
    }
  );
}

/// True when AIR operand references a hoisted 64-bit constant variable (`_lhk_*` or `_c64_*`).
[[nodiscard]] AlVal xa_air_opt_r2_hoisted_op_p(auto opnd) {
  return al_and(
    al_eq(xa_air_v_op_tag(opnd), al_sym("var")),
    [&]() -> AlVal {
      return xa_air_opt_r2_hoisted_var_p(xa_air_v_op_arg1(opnd));
    }
  );
}

/// Base-2 exponent in 1..63 for exact wrapping 64-bit powers of two (including -2^63 === 2^63 mod 2^64), else -1.
[[nodiscard]] int64_t xa_air_opt_r2_pow2_exp64(auto n) {
  if ((!al_is_int(n)) || al_is_f64(n)) {
    return int64_t{-1};
  } else if (n == int64_t{-9223372036854775807LL-1}) {
    return int64_t{63};
  } else if (n < int64_t{2}) {
    return int64_t{-1};
  } else {
    return xa_air_opt_u64_pow2_exp(n);
  }
}

/// Wrapping signed 64-bit constant evaluation for l.add, l.sub, and l.mul using exact arbitrary-precision arithmetic.
[[nodiscard]] AlVal xa_air_opt_r2_eval_bin64_arith(auto opstr, auto a, auto b) {
  if (!(al_truthy(xa_air_opt_kb_word_p(a)) && al_truthy(xa_air_opt_kb_word_p(b)))) {
    return nullptr;
  } else if (al_equal(opstr, "l.mul")) {
    return al_cons(true, xa_air_opt_kb_wrap((a * b)));
  } else if (al_equal(opstr, "l.add")) {
    return al_cons(true, xa_air_opt_kb_wrap((a + b)));
  } else if (al_equal(opstr, "l.sub")) {
    return al_cons(true, xa_air_opt_kb_wrap((a - b)));
  } else {
    return nullptr;
  }
}

/// Records non-hoisted wrapping `l.mul x C` shapes into `def-m` for downstream constant-multiply reassociation.
[[nodiscard]] AlVal xa_air_opt_r2_rec_mul_def(auto def_m, auto d0, auto opstr, auto a0, auto a1, auto ca, auto cb, auto valtbl) {
  if (!(al_equal(opstr, "l.mul"))) {
    return def_m;
  } else if (al_eq(xa_air_v_op_tag(a0), al_sym("var")) &&
    (!al_is_null(cb)) &&
    al_truthy(xa_air_opt_kb_word_p(al_tail(cb))) &&
    (!al_truthy(xa_air_opt_r2_hoisted_op_p(a1))) &&
    al_equal(al_str(xa_air_v_op_type(a0, valtbl)), "i64")) {
    return al_put(def_m, d0, al_list(al_sym("mul-imm"), a0, al_tail(cb)));
  } else if (al_eq(xa_air_v_op_tag(a1), al_sym("var")) &&
    (!al_is_null(ca)) &&
    al_truthy(xa_air_opt_kb_word_p(al_tail(ca))) &&
    (!al_truthy(xa_air_opt_r2_hoisted_op_p(a0))) &&
    al_equal(al_str(xa_air_v_op_type(a1, valtbl)), "i64")) {
    return al_put(def_m, d0, al_list(al_sym("mul-imm"), a1, al_tail(ca)));
  } else {
    return def_m;
  }
}

/// Classifies combined wrapping 64-bit multiplier `c` on `x-op` into `'const`, `'copy`, `'neg`, `'shl`, or `'mul`.
// local
[[nodiscard]] AlVal xa_air_opt_r2_mul_combine(auto x_op, auto c) {
  if (c == int64_t{0}) {
    return al_list(al_sym("const"), nullptr, int64_t{0});
  } else if (c == int64_t{1}) {
    return al_list(al_sym("copy"), x_op, int64_t{0});
  } else if (c == int64_t{-1}) {
    return al_list(al_sym("neg"), x_op, int64_t{0});
  } else {
    const auto k = xa_air_opt_r2_pow2_exp64(c);
    if (k >= int64_t{1}) {
      return al_list(al_sym("shl"), x_op, k);
    } else {
      return al_list(al_sym("mul"), x_op, c);
    }
  }
}

/// Matches wrapping 64-bit `(l.mul (l.mul x C1) C2)`, `(l.mul (l.shl x k) C2)`, and `(l.mul x -1)`.
/// Never touches hoisted `_lhk_*`/`_c64_*` constants or attributed instructions.
[[nodiscard]] AlVal xa_air_opt_r2_match_mul_reassoc(auto opstr, auto a0, auto a1, auto ca, auto cb, auto def_m, auto attrs) {
  if ((!(al_equal(opstr, "l.mul"))) ||
    (!al_is_null(attrs)) ||
    al_truthy(xa_air_opt_r2_hoisted_op_p(a0)) ||
    al_truthy(xa_air_opt_r2_hoisted_op_p(a1))) {
    return nullptr;
  } else {
    const auto vf = al_and(
      al_eq(xa_air_v_op_tag(a0), al_sym("var")),
      [&]() -> AlVal {
        return al_and((!al_is_null(cb)), [&]() -> AlVal { return xa_air_opt_kb_word_p(al_tail(cb)); });
      }
    );
    const auto vs = al_and(
      (!al_truthy(vf)),
      [&]() -> AlVal {
        return al_and(
          al_eq(xa_air_v_op_tag(a1), al_sym("var")),
          [&]() -> AlVal {
            return al_and((!al_is_null(ca)), [&]() -> AlVal { return xa_air_opt_kb_word_p(al_tail(ca)); });
          }
        );
      }
    );
    const auto vop = [&]() -> AlVal {
      if (al_truthy(vf)) {
        return a0;
      } else if (al_truthy(vs)) {
        return a1;
      } else {
        return nullptr;
      }
    }();
    const auto k2 = [&]() -> AlVal {
      if (al_truthy(vf)) {
        return al_tail(cb);
      } else if (al_truthy(vs)) {
        return al_tail(ca);
      } else {
        return nullptr;
      }
    }();
    const auto dv = al_if(al_is_null(vop), [&]() { return nullptr; }, [&]() { return al_get(def_m, xa_air_v_op_arg1(vop)); });
    if (al_is_null(vop)) {
      return nullptr;
    } else if (al_is_pair(dv) && al_eq(al_head(dv), al_sym("mul-imm"))) {
      return xa_air_opt_r2_mul_combine(
        al_nth(int64_t{1}, dv),
        xa_air_opt_kb_wrap((al_nth(int64_t{2}, dv) * k2))
      );
    } else if (al_is_pair(dv) &&
      al_eq(al_head(dv), al_sym("shl")) &&
      (al_nth(int64_t{2}, dv) >= int64_t{1}) &&
      (al_nth(int64_t{2}, dv) <= int64_t{63})) {
      const auto c = xa_air_opt_kb_wrap((xa_air_opt_kb_pow2(al_nth(int64_t{2}, dv)) * k2));
      const auto pk = xa_air_opt_r2_pow2_exp64(c);
      if (c == int64_t{0}) {
        return al_list(al_sym("const"), nullptr, int64_t{0});
      } else if (pk >= int64_t{1}) {
        return al_list(al_sym("shl"), al_nth(int64_t{1}, dv), pk);
      } else if ((al_nth(int64_t{2}, dv) < int64_t{3}) && al_truthy(xa_air_opt_kb_imm32_p(c))) {
        return al_list(al_sym("mul"), al_nth(int64_t{1}, dv), c);
      } else {
        return nullptr;
      }
    } else if (k2 == int64_t{-1}) {
      return al_list(al_sym("neg"), vop, int64_t{0});
    } else {
      return nullptr;
    }
  }
}

/// Emits a matched wrapping constant-mul rewrite (`const`/`copy`/`neg`/`shl`/`mul`) and resumes `xa-air-opt-l-sr-insts`.
[[nodiscard]] AlVal xa_air_opt_r2_emit_mul_reassoc(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto blocks, auto tag0_m, auto ci64_m, auto cb1_m, auto not_b1_m, auto def_m, auto subst, auto ext1, auto tmp_id, auto acc, auto chg, auto d0, auto dsts, auto facts, auto isrc, auto attrs, auto ins, auto fit61_m, auto alloc_m, auto fstore1, auto mr) {
  const auto mk = al_head(mr);
  const auto mx = al_nth(int64_t{1}, mr);
  const auto mv = al_nth(int64_t{2}, mr);
  if (al_eq(mk, al_sym("const"))) {
    const auto nins = xa_air_mk_inst(
      dsts,
      "l.add",
      al_list(al_list(al_sym("imm-i"), mv), al_list(al_sym("imm-i"), int64_t{0})),
      facts,
      isrc,
      attrs
    );
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      al_if((al_mod(mv, int64_t{8}) == int64_t{0}), [&]() { return al_put(tag0_m, d0, true); }, [&]() { return tag0_m; }),
      al_put(ci64_m, d0, mv),
      cb1_m,
      not_b1_m,
      def_m,
      al_put(subst, d0, al_list(al_sym("imm-i"), mv)),
      al_list(
        al_if(al_truthy(xa_air_l_fixnum_fits(mv)), [&]() { return al_put(fit61_m, d0, true); }, [&]() { return fit61_m; }),
        alloc_m,
        fstore1
      ),
      tmp_id,
      xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true),
      true
    );
  } else if (al_eq(mk, al_sym("copy"))) {
    const auto cr = xa_air_opt_l_copy_to_op(d0, mx, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      al_nth(int64_t{1}, cr),
      al_nth(int64_t{2}, cr),
      cb1_m,
      not_b1_m,
      al_nth(int64_t{3}, cr),
      al_nth(int64_t{0}, cr),
      al_list(al_nth(int64_t{4}, cr), alloc_m, fstore1),
      tmp_id,
      xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, true),
      true
    );
  } else if (al_eq(mk, al_sym("neg"))) {
    const auto nins = xa_air_mk_inst(
      dsts,
      "l.sub",
      al_list(al_list(al_sym("imm-i"), int64_t{0}), mx),
      facts,
      isrc,
      attrs
    );
    const auto ndef = [&]() -> AlVal {
      if (al_eq(xa_air_v_op_tag(mx), al_sym("var")) &&
        al_equal(al_str(xa_air_v_op_type(mx, valtbl)), "i64")) {
        return al_put(def_m, d0, al_list(al_sym("mul-imm"), mx, int64_t{-1}));
      } else {
        return def_m;
      }
    }();
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      tag0_m,
      ci64_m,
      cb1_m,
      not_b1_m,
      ndef,
      subst,
      ext1,
      tmp_id,
      xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true),
      true
    );
  } else if (al_eq(mk, al_sym("shl"))) {
    const auto nins = xa_air_mk_inst(
      dsts,
      "l.shl",
      al_list(mx, al_list(al_sym("imm-i"), mv)),
      facts,
      isrc,
      attrs
    );
    const auto nt0 = al_if(((mv >= int64_t{3}) || al_truthy(xa_air_opt_l_op_tag0_p(mx, tag0_m))), [&]() { return al_put(tag0_m, d0, true); }, [&]() { return tag0_m; });
    const auto d1 = al_put(def_m, d0, al_list(al_sym("shl"), mx, mv));
    const auto ndef = al_if((mv == int64_t{3}), [&]() { return al_put(d1, "!s3!", true); }, [&]() { return d1; });
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      nt0,
      ci64_m,
      cb1_m,
      not_b1_m,
      ndef,
      subst,
      ext1,
      tmp_id,
      xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true),
      true
    );
  } else {
    const auto nins = xa_air_mk_inst(
      dsts,
      "l.mul",
      al_list(mx, al_list(al_sym("imm-i"), mv)),
      facts,
      isrc,
      attrs
    );
    const auto nt0 = al_if(((al_mod(mv, int64_t{8}) == int64_t{0}) || al_truthy(xa_air_opt_l_op_tag0_p(mx, tag0_m))), [&]() { return al_put(tag0_m, d0, true); }, [&]() { return tag0_m; });
    const auto ndef = al_put(def_m, d0, al_list(al_sym("mul-imm"), mx, mv));
    return xa_air_opt_l_sr_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      blocks,
      nt0,
      ci64_m,
      cb1_m,
      not_b1_m,
      ndef,
      subst,
      ext1,
      tmp_id,
      xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true),
      true
    );
  }
}

/// True when operand `op` has a cheap local witness of trailing zero bits for triggering KB analysis on `l.mul`.
// local
[[nodiscard]] AlVal xa_air_opt_r2_kb_tz_arg_p(auto op, auto valtbl, auto blocks) {
  const auto tg = xa_air_v_op_tag(op);
  if (al_eq(tg, al_sym("imm-i"))) {
    const auto k = xa_air_v_op_arg1(op);
    return (al_is_int(k) && (!al_is_f64(k)) && (al_mod(k, int64_t{2}) == int64_t{0}));
  } else if (al_eq(tg, al_sym("var"))) {
    const auto vn = xa_air_v_op_arg1(op);
    if (al_truthy(xa_air_opt_r2_hoisted_var_p(vn))) {
      return nullptr;
    } else {
      const auto d = xa_air_opt_kb_def_of(op, valtbl, blocks);
      return al_and(
        al_is_pair(d),
        [&]() -> AlVal {
          return [&]() -> AlVal {
            const auto dop = al_head(d);
            return (al_equal(dop, "l.shl") ||
              al_equal(dop, "l.mul") ||
              al_equal(dop, "l.and") ||
              al_equal(dop, "l.val.bits"));
          }();
        }
      );
    }
  } else {
    return nullptr;
  }
}

/// Cheap KB scan trigger: returns t when `l.mul` has BOTH operands with trailing zeros so KB can fold `tz(a)+tz(b) >= 64` to 0.
[[nodiscard]] AlVal xa_air_opt_r2_kb_mul_trig_p(auto opstr, int64_t c2, auto ins, auto valtbl, auto blocks) {
  if (!((c2 == int64_t{109}) && al_equal(opstr, "l.mul"))) {
    return nullptr;
  } else {
    const auto args = xa_air_inst_args(ins);
    return al_and(
      al_is_pair(args),
      [&]() -> AlVal {
        return al_and(
          al_is_pair(al_tail(args)),
          [&]() -> AlVal {
            return al_and(
              xa_air_opt_r2_kb_tz_arg_p(al_head(args), valtbl, blocks),
              [&]() -> AlVal {
                return xa_air_opt_r2_kb_tz_arg_p(al_nth(int64_t{1}, args), valtbl, blocks);
              }
            );
          }
        );
      }
    );
  }
}

/// Lexicographic `a < b` comparison on strings in pure Stage-0 Lisp for deterministic commutative operand ordering.
// local
[[nodiscard]] bool xa_air_r2g_str_lt(std::string a, std::string b, int64_t i, int64_t na, int64_t nb) {
  if (i >= na) {
    return (na < nb);
  } else if (i >= nb) {
    return false;
  } else {
    const auto ca = al_at(a, i);
    const auto cb = al_at(b, i);
    if (ca < cb) {
      return true;
    } else if (ca > cb) {
      return false;
    } else {
      return xa_air_r2g_str_lt(a, b, al_fx_add(i, int64_t{1}), na, nb);
    }
  }
}

/// Self-delimiting key fragment for one scalar AIR-L operand (`var` or `imm-i`), else nil.
// local
[[nodiscard]] AlVal xa_air_r2g_opnd_key(auto o) {
  const auto tg = xa_air_v_op_tag(o);
  if (al_eq(tg, al_sym("var"))) {
    const auto vn = xa_air_v_op_arg1(o);
    if (al_is_str(vn)) {
      return al_cat("v", al_str(al_len(vn)), ":", vn);
    } else {
      return nullptr;
    }
  } else if (al_eq(tg, al_sym("imm-i"))) {
    const auto v = xa_air_v_op_arg1(o);
    if (al_is_int(v) && (!al_is_f64(v))) {
      return al_cat("i", al_str(v), ";");
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// True when binary scalar op is commutative (`l.mul`, `l.xor`, `l.or`, `l.and`, `l.add`, `l.eq`, `l.ne`).
// local
[[nodiscard]] AlVal xa_air_r2g_comm_p(auto op) {
  return (al_equal(op, "l.mul") ||
    al_equal(op, "l.xor") ||
    al_equal(op, "l.or") ||
    al_equal(op, "l.and") ||
    al_equal(op, "l.add") ||
    al_equal(op, "l.eq") ||
    al_equal(op, "l.ne"));
}

/// Canonical GVN key for same-block `b1` comparisons (`l.eq`/`l.ne`/`l.lt`..`l.uge`) feeding `l.select` CSE.
// local
[[nodiscard]] AlVal xa_air_r2g_cmp_key(auto op, auto args) {
  if (!((xa_list_len(args) == int64_t{2}) &&
    (al_equal(op, "l.eq") ||
      al_equal(op, "l.ne") ||
      al_equal(op, "l.lt") ||
      al_equal(op, "l.le") ||
      al_equal(op, "l.gt") ||
      al_equal(op, "l.ge") ||
      al_equal(op, "l.ult") ||
      al_equal(op, "l.ule") ||
      al_equal(op, "l.ugt") ||
      al_equal(op, "l.uge")))) {
    return nullptr;
  } else {
    const auto k0 = xa_air_r2g_opnd_key(al_nth(int64_t{0}, args));
    const auto k1 = xa_air_r2g_opnd_key(al_nth(int64_t{1}, args));
    if (al_is_null(k0) || al_is_null(k1)) {
      return nullptr;
    } else if (al_truthy(xa_air_r2g_comm_p(op)) &&
      xa_air_r2g_str_lt(k1, k0, int64_t{0}, al_len(k1), al_len(k0))) {
      return al_cat("#cmp|", op, "|", k1, "|", k0);
    } else {
      return al_cat("#cmp|", op, "|", k0, "|", k1);
    }
  }
}

/// Canonical GVN key for `l.mul`, `l.xor`, `l.or`, `l.and`, `l.shl`, `l.shr`, `l.sar`, `l.add`, `l.sub`, or `l.select`.
[[nodiscard]] AlVal xa_air_r2g_expr_key(auto op, auto args, auto allow_add_sel) {
  if (al_truthy(allow_add_sel) && al_equal(op, "l.select") && (xa_list_len(args) == int64_t{3})) {
    const auto k0 = xa_air_r2g_opnd_key(al_nth(int64_t{0}, args));
    const auto k1 = xa_air_r2g_opnd_key(al_nth(int64_t{1}, args));
    const auto k2 = xa_air_r2g_opnd_key(al_nth(int64_t{2}, args));
    if (al_is_null(k0) || al_is_null(k1) || al_is_null(k2)) {
      return nullptr;
    } else {
      return al_cat("#sel|", k0, "|", k1, "|", k2);
    }
  } else if (!(xa_list_len(args) == int64_t{2})) {
    return nullptr;
  } else if (!(al_equal(op, "l.mul") ||
    al_equal(op, "l.xor") ||
    al_equal(op, "l.or") ||
    al_equal(op, "l.and") ||
    al_equal(op, "l.shl") ||
    al_equal(op, "l.shr") ||
    al_equal(op, "l.sar") ||
    (al_truthy(allow_add_sel) && (al_equal(op, "l.add") || al_equal(op, "l.sub"))))) {
    return nullptr;
  } else if (al_equal(op, "l.add") &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, args)), al_sym("imm-i")) &&
    al_equal(al_nth(int64_t{1}, args), sexp(al_sym("imm-i"), int64_t{0}))) {
    return nullptr;
  } else {
    const auto k0 = xa_air_r2g_opnd_key(al_nth(int64_t{0}, args));
    const auto k1 = xa_air_r2g_opnd_key(al_nth(int64_t{1}, args));
    if (al_is_null(k0) || al_is_null(k1)) {
      return nullptr;
    } else if (al_truthy(xa_air_r2g_comm_p(op)) &&
      xa_air_r2g_str_lt(k1, k0, int64_t{0}, al_len(k1), al_len(k0))) {
      return al_cat("#bw|", op, "|", k1, "|", k0);
    } else {
      return al_cat("#bw|", op, "|", k0, "|", k1);
    }
  }
}

/// Dom-prop fast-sub hook extending AIR-L GVN to `l.mul`, `l.xor`, `l.or`, `l.shr` (commutative canonicalized).
/// Leaves `l.shl`/`l.sar`/`l.and` intact for pre-R2 `uiv2`/`r1-bce-win`/`r2-post-dom` pattern matchers; all 7 ops
/// (`l.mul`, `l.xor`, `l.shr`, `l.shl`, `l.or`, `l.and`, `l.sar`) are GVN'd post-`uiv2` by `xa-air-opt-r2-gvn-fn`.
[[nodiscard]] AlVal xa_air_opt_r2_dp_bw_mul_sub(auto op, auto args, [[maybe_unused]] auto valtbl, auto add_m0) {
  if (!(al_equal(op, "l.mul") ||
    al_equal(op, "l.xor") ||
    al_equal(op, "l.or") ||
    al_equal(op, "l.shr"))) {
    return nullptr;
  } else {
    const auto k = xa_air_r2g_expr_key(op, args, nullptr);
    if (al_is_null(k)) {
      return nullptr;
    } else {
      const auto hit = al_get(add_m0, k);
      if (al_is_null(hit)) {
        return al_cons(al_sym("rec"), k);
      } else {
        return al_cons(al_sym("hit"), hit);
      }
    }
  }
}

/// Intersects two availability maps, retaining `k -> v` only when both maps bind `k` to the exact same SSA name `v`.
// local
[[nodiscard]] AlVal xa_air_r2g_inter_ks(auto ks, auto m1, auto m2, auto out) {
  if (al_is_null(ks)) {
    return out;
  } else {
    const auto k = al_head(ks);
    const auto v1 = al_get(m1, k);
    const auto v2 = al_get(m2, k);
    return xa_air_r2g_inter_ks(
      al_tail(ks),
      m1,
      m2,
      al_if(((!al_is_null(v2)) && al_equal(v1, v2)), [&]() { return al_put(out, k, v1); }, [&]() { return out; })
    );
  }
}

/// Joins predecessor exit availability maps for a non-loop-header block; returns `(map)` if any predecessor is unvisited.
// local
[[nodiscard]] AlVal xa_air_r2g_join_preds(auto ps, auto exit_m, auto acc) {
  if (al_is_null(ps)) {
    if (al_is_null(acc)) {
      return AlMap{};
    } else {
      return acc;
    }
  } else {
    const auto em = al_get(exit_m, al_head(ps));
    if (al_is_null(em) || (al_len(em) == int64_t{0})) {
      return AlMap{};
    } else if (al_is_null(acc)) {
      return xa_air_r2g_join_preds(al_tail(ps), exit_m, em);
    } else {
      const auto n1 = al_len(acc);
      const auto n2 = al_len(em);
      const auto nx = al_if((n1 <= n2), [&]() { return xa_air_r2g_inter_ks(al_map_keys(acc), acc, em, AlMap{}); }, [&]() { return xa_air_r2g_inter_ks(al_map_keys(em), em, acc, AlMap{}); });
      if (al_len(nx) == int64_t{0}) {
        return AlMap{};
      } else {
        return xa_air_r2g_join_preds(al_tail(ps), exit_m, nx);
      }
    }
  }
}

/// Scans one block for GC-call-free commutative bitwise/mul/shift/select GVN; wipes `av` and `b1-av` at every call/alloc/safepoint.
// local
[[nodiscard]] AlVal xa_air_r2g_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto av, auto b1_av, auto subst, auto acc, auto chg) {
  if (i >= n) {
    return al_list(
      al_if(al_truthy(chg), [&]() { return xa_air_list_to_vec(al_reverse(acc)); }, [&]() { return insts; }),
      av,
      subst,
      chg
    );
  } else {
    const auto ins0 = al_vec_ref(insts, i);
    const auto ins = al_if((al_len(subst) == int64_t{0}), [&]() { return ins0; }, [&]() { return xa_air_opt_subst_inst(ins0, subst); });
    const auto sub_chg = (!(al_eq(ins, ins0)));
    const auto op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
    const auto attrs = xa_air_inst_attrs(ins);
    const auto facts = xa_air_inst_facts(ins);
    const auto dsts = xa_air_inst_dsts(ins);
    const auto one = (al_is_pair(dsts) && al_is_null(al_tail(dsts)));
    const auto d0 = al_if(al_truthy(one), [&]() { return xa_air_v_dst_name(al_head(dsts)); }, [&]() { return nullptr; });
    const auto dty = al_if(al_truthy(one), [&]() { return al_str(xa_air_v_dst_type(al_head(dsts))); }, [&]() { return ""; });
    const auto keep_acc = [&]() -> AlVal {
      if (al_truthy(chg)) {
        return al_cons(ins, acc);
      } else if (al_truthy(sub_chg)) {
        return al_cons(ins, xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr));
      } else {
        return nullptr;
      }
    }();
    if (!(al_truthy(xa_air_opt_l_dp_noncall_nogc_p(op, attrs)))) {
      return xa_air_r2g_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        AlMap{},
        AlMap{},
        subst,
        keep_acc,
        al_or(chg, [&]() -> AlVal { return sub_chg; })
      );
    } else if (al_truthy(one) &&
      al_equal(dty, "i64") &&
      al_is_null(facts) &&
      al_is_null(attrs) &&
      (!al_truthy(xa_air_opt_r2_hoisted_var_p(d0)))) {
      const auto k = xa_air_r2g_expr_key(op, xa_air_inst_args(ins), true);
      const auto hit = al_if(al_is_null(k), [&]() { return nullptr; }, [&]() { return al_get(av, k); });
      if (!al_is_null(hit)) {
        return xa_air_r2g_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          av,
          b1_av,
          al_put(subst, d0, al_list(al_sym("var"), hit)),
          al_if(al_truthy(chg), [&]() { return acc; }, [&]() { return xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr); }),
          true
        );
      } else if (!al_is_null(k)) {
        return xa_air_r2g_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          al_put(av, k, d0),
          b1_av,
          subst,
          keep_acc,
          al_or(chg, [&]() -> AlVal { return sub_chg; })
        );
      } else {
        return xa_air_r2g_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          av,
          b1_av,
          subst,
          keep_acc,
          al_or(chg, [&]() -> AlVal { return sub_chg; })
        );
      }
    } else if (al_truthy(one) && al_equal(dty, "b1") && al_is_null(facts) && al_is_null(attrs)) {
      const auto k = xa_air_r2g_cmp_key(op, xa_air_inst_args(ins));
      const auto hit = al_if(al_is_null(k), [&]() { return nullptr; }, [&]() { return al_get(b1_av, k); });
      if (!al_is_null(hit)) {
        return xa_air_r2g_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          av,
          b1_av,
          al_put(subst, d0, al_list(al_sym("var"), hit)),
          al_if(al_truthy(chg), [&]() { return acc; }, [&]() { return xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr); }),
          true
        );
      } else if (!al_is_null(k)) {
        return xa_air_r2g_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          av,
          al_put(b1_av, k, d0),
          subst,
          keep_acc,
          al_or(chg, [&]() -> AlVal { return sub_chg; })
        );
      } else {
        return xa_air_r2g_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          av,
          b1_av,
          subst,
          keep_acc,
          al_or(chg, [&]() -> AlVal { return sub_chg; })
        );
      }
    } else {
      return xa_air_r2g_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        av,
        b1_av,
        subst,
        keep_acc,
        al_or(chg, [&]() -> AlVal { return sub_chg; })
      );
    }
  }
}

/// Walks RPO blocks running `xa-air-r2g-insts` on non-cold blocks without ever stretching raw `i64` across calls/GC.
// local
[[nodiscard]] AlVal xa_air_r2g_rpo(auto rpo, std::vector<AlVal> blocks, auto preds_m, auto inst_tgts, auto exit_m, auto subst, auto edits, auto chg) {
  if (al_is_null(rpo)) {
    return al_list(edits, subst, chg);
  } else {
    const auto b = al_head(rpo);
    const auto blk = al_vec_ref(blocks, b);
    const auto bat = xa_air_blk_attrs(blk);
    const auto bnm = al_str(xa_air_blk_name(blk));
    const auto cold_p = al_or(
      xa_air_v_has_attr_p(bat, "cold"),
      [&]() -> AlVal {
        return xa_air_v_has_attr_p(bat, "pwf-cold");
      }
    );
    const auto reset_p = al_or(
      (b == int64_t{0}),
      [&]() -> AlVal {
        return al_or(
          cold_p,
          [&]() -> AlVal {
            return al_or(
              xa_air_v_has_attr_p(bat, "handler"),
              [&]() -> AlVal {
                return al_or(
                  xa_air_v_has_attr_p(bat, "loop-header"),
                  [&]() -> AlVal {
                    return al_has(inst_tgts, bnm);
                  }
                );
              }
            );
          }
        );
      }
    );
    const auto av0 = al_if(al_truthy(reset_p), [&]() { return AlMap{}; }, [&]() { return xa_air_r2g_join_preds(al_get(preds_m, b), exit_m, nullptr); });
    const auto iv = xa_air_blk_insts(blk);
    if (al_truthy(cold_p)) {
      return xa_air_r2g_rpo(
        al_tail(rpo),
        blocks,
        preds_m,
        inst_tgts,
        al_put(exit_m, b, AlMap{}),
        subst,
        edits,
        chg
      );
    } else {
      const auto r = xa_air_r2g_insts(iv, int64_t{0}, al_len(iv), av0, AlMap{}, subst, nullptr, nullptr);
      const auto tm0 = xa_air_blk_term(blk);
      const auto tm1 = al_if((al_is_null(tm0) || (al_len(al_nth(int64_t{2}, r)) == int64_t{0})), [&]() { return tm0; }, [&]() { return xa_air_opt_subst_term(tm0, al_nth(int64_t{2}, r)); });
      const auto bchg = al_or(al_nth(int64_t{3}, r), [&]() -> AlVal { return (!(al_eq(tm1, tm0))); });
      const auto ed1 = [&]() -> AlVal {
        if (al_truthy(bchg)) {
          return al_put(edits, b, xa_air_mk_blk(
            b,
            xa_air_blk_name(blk),
            xa_air_blk_params(blk),
            al_nth(int64_t{0}, r),
            tm1,
            bat
          ));
        } else {
          return edits;
        }
      }();
      return xa_air_r2g_rpo(
        al_tail(rpo),
        blocks,
        preds_m,
        inst_tgts,
        al_put(exit_m, b, al_nth(int64_t{1}, r)),
        al_nth(int64_t{2}, r),
        ed1,
        al_or(chg, [&]() -> AlVal { return bchg; })
      );
    }
  }
}

/// Post-`uiv2`/post-`r2u` R2 AIR-L GVN for commutative `l.mul`/`l.xor`/`l.or`/`l.and`/`l.add` + shifts/sub/select.
/// Strictly restricts cross-block reuse to GC-call-free dominating paths (R1-safe on x86-64 and AArch64).
[[nodiscard]] AlVal xa_air_opt_r2_gvn_fn(auto fn) {
  if ((!al_truthy(xa_air_opt_loop_enabled_p(fn))) ||
    al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "ffi-export"))) {
    return fn;
  } else {
    const auto blocks = xa_air_fn_blocks(fn);
    const auto nb = al_len(blocks);
    if (nb == int64_t{0}) {
      return fn;
    } else {
      const auto blkidx = xa_air_fn_blkidx(fn);
      const auto pri = al_if((nb == int64_t{1}), [&]() { return al_list(AlMap{}, al_list(int64_t{0}), al_put(AlMap{}, int64_t{0}, int64_t{0})); }, [&]() { return xa_air_opt_blks_pri(blocks, blkidx); });
      const auto inst_tgts = xa_air_dbp_inst_tgts_blks(blocks, int64_t{0}, nb, AlMap{});
      const auto r = xa_air_r2g_rpo(
        al_nth(int64_t{1}, pri),
        blocks,
        al_nth(int64_t{0}, pri),
        inst_tgts,
        AlMap{},
        AlMap{},
        AlMap{},
        nullptr
      );
      if (!(al_truthy(al_nth(int64_t{2}, r)))) {
        return fn;
      } else {
        const auto sm = al_nth(int64_t{1}, r);
        if ((al_len(sm) > int64_t{0}) && (!(al_truthy(xa_air_r2u_facts_clean_p(fn, blocks, sm))))) {
          return fn;
        } else {
          const auto b0 = xa_air_opt_h_merge_blks(blocks, int64_t{0}, nb, al_nth(int64_t{0}, r), nullptr);
          const auto b1 = al_if((al_len(sm) == int64_t{0}), [&]() { return b0; }, [&]() { return xa_air_opt_apply_subst_blks(b0, int64_t{0}, nb, sm, nullptr); });
          return xa_air_opt_dce_fn(xa_air_opt_rebuild_fn_bi(fn, b1, blkidx));
        }
      }
    }
  }
}

/// Collects single-dst instruction defs (`def-m`) and packed-vector length loads (`plen-m`) across all blocks.
// local
[[nodiscard]] AlVal xa_air_r2t_prescan_is(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto def_m, auto plen_m) {
  if (i >= n) {
    return al_cons(def_m, plen_m);
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto ds = xa_air_inst_dsts(ins);
    const auto one = (al_is_pair(ds) && al_is_null(al_tail(ds)));
    const auto d0 = al_if(al_truthy(one), [&]() { return xa_air_v_dst_name(al_head(ds)); }, [&]() { return nullptr; });
    const auto op = al_if(al_truthy(one), [&]() { return xa_air_opt_licm_opstr(xa_air_inst_op(ins)); }, [&]() { return ""; });
    const auto args = al_if(al_truthy(one), [&]() { return xa_air_inst_args(ins); }, [&]() { return nullptr; });
    const auto dm1 = al_if(al_truthy(one), [&]() { return al_put(def_m, d0, ins); }, [&]() { return def_m; });
    const auto is_plen = al_and(
      one,
      [&]() -> AlVal {
        return al_and(
          al_equal(op, "l.load"),
          [&]() -> AlVal {
            return al_and(
              (xa_list_len(args) == int64_t{3}),
              [&]() -> AlVal {
                return al_and(
                  al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, args)), al_sym("imm-type")),
                  [&]() -> AlVal {
                    return al_and(
                      al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, args))), "i64"),
                      [&]() -> AlVal {
                        return al_and(
                          al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, args)), al_sym("var")),
                          [&]() -> AlVal {
                            return al_and(
                              al_equal(al_nth(int64_t{2}, args), sexp(al_sym("imm-i"), int64_t{3})),
                              [&]() -> AlVal {
                                return xa_air_opt_licm_pvec_kind_p(xa_air_v_val_facts(xa_air_v_op_arg1(al_nth(int64_t{1}, args)), valtbl));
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
    return xa_air_r2t_prescan_is(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      valtbl,
      dm1,
      al_if(al_truthy(is_plen), [&]() { return al_put(plen_m, d0, true); }, [&]() { return plen_m; })
    );
  }
}

/// Block loop for `xa-air-r2t-prescan-is`.
// local
[[nodiscard]] AlVal xa_air_r2t_prescan(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto valtbl, auto def_m, auto plen_m) {
  if (b >= nb) {
    return al_cons(def_m, plen_m);
  } else {
    const auto iv = xa_air_blk_insts(al_vec_ref(blocks, b));
    const auto r = xa_air_r2t_prescan_is(iv, int64_t{0}, al_len(iv), valtbl, def_m, plen_m);
    return xa_air_r2t_prescan(blocks, al_fx_add(b, int64_t{1}), nb, valtbl, al_head(r), al_tail(r));
  }
}

/// True when `vn` is provably bounded `|vn| <= lim` (used for overflow-free `(x + 8*k) >> 3` and narrowing folds).
// local
[[nodiscard]] AlVal xa_air_r2t_bounded_p(auto vn, auto def_m, auto valtbl, auto bnd_m, auto lim) {
  if (al_has(bnd_m, vn)) {
    return (lim >= int64_t{1125899906842624LL});
  } else {
    const auto ins = al_get(def_m, vn);
    if (al_is_null(ins)) {
      return nullptr;
    } else {
      const auto op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
      const auto as = xa_air_inst_args(ins);
      if ((al_equal(op, "l.zext") || al_equal(op, "l.sext")) && (xa_list_len(as) == int64_t{2})) {
        const auto w = xa_air_opt_kb_width(xa_air_v_op_type(al_nth(int64_t{1}, as), valtbl));
        return ((w > int64_t{0}) && (lim >= int64_t{4294967295LL}));
      } else if (al_equal(op, "l.and") && (xa_list_len(as) == int64_t{2})) {
        const auto k = [&]() -> AlVal {
          if (al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("imm-i"))) {
            return xa_air_v_op_arg1(al_nth(int64_t{1}, as));
          } else if (al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("imm-i"))) {
            return xa_air_v_op_arg1(al_nth(int64_t{0}, as));
          } else {
            return nullptr;
          }
        }();
        return (al_is_int(k) && (!al_is_f64(k)) && (k >= int64_t{0}) && (k <= lim));
      } else if (al_equal(op, "l.val.bits") &&
        al_is_pair(as) &&
        al_eq(xa_air_v_op_tag(al_head(as)), al_sym("var"))) {
        const auto fs = xa_air_v_val_facts(xa_air_v_op_arg1(al_head(as)), valtbl);
        const auto rg = al_if(al_truthy(xa_air_v_has_fact_p(fs, "fix")), [&]() { return xa_air_opt_kb_param_rng(fs); }, [&]() { return nullptr; });
        return (al_is_pair(rg) &&
          ((al_head(rg) * int64_t{8}) >= (int64_t{0} - lim)) &&
          ((al_tail(rg) * int64_t{8}) <= lim));
      } else if (al_equal(op, "l.shl") &&
        (xa_list_len(as) == int64_t{2}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("var")) &&
        al_equal(al_nth(int64_t{1}, as), sexp(al_sym("imm-i"), int64_t{3}))) {
        return xa_air_r2t_bounded_p(
          xa_air_v_op_arg1(al_nth(int64_t{0}, as)),
          def_m,
          valtbl,
          bnd_m,
          al_div(lim, int64_t{8})
        );
      } else {
        return nullptr;
      }
    }
  }
}

/// True when `vn` is provably in signed `i32` (`[-2^31, 2^31-1]`) or unsigned `[0, hi]` range.
// local
[[nodiscard]] AlVal xa_air_r2t_in_range_p(auto vn, auto def_m, auto valtbl, auto signed_i32, auto hi) {
  const auto ins = al_get(def_m, vn);
  if (al_is_null(ins)) {
    return nullptr;
  } else {
    const auto op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
    const auto as = xa_air_inst_args(ins);
    if (al_equal(op, "l.zext") && (xa_list_len(as) == int64_t{2})) {
      const auto w = xa_air_opt_kb_width(xa_air_v_op_type(al_nth(int64_t{1}, as), valtbl));
      return ((w > int64_t{0}) && ((xa_air_opt_kb_pow2(w) - int64_t{1}) <= hi));
    } else if (al_truthy(signed_i32) && al_equal(op, "l.sext") && (xa_list_len(as) == int64_t{2})) {
      const auto w = xa_air_opt_kb_width(xa_air_v_op_type(al_nth(int64_t{1}, as), valtbl));
      return ((w > int64_t{0}) && (w <= int64_t{32}));
    } else if (al_equal(op, "l.and") && (xa_list_len(as) == int64_t{2})) {
      const auto k = [&]() -> AlVal {
        if (al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("imm-i"))) {
          return xa_air_v_op_arg1(al_nth(int64_t{1}, as));
        } else if (al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("imm-i"))) {
          return xa_air_v_op_arg1(al_nth(int64_t{0}, as));
        } else {
          return nullptr;
        }
      }();
      return (al_is_int(k) && (!al_is_f64(k)) && (k >= int64_t{0}) && (k <= hi));
    } else {
      return nullptr;
    }
  }
}

/// True when `vn` has low 3 bits provably zero (`l.and _ (8*m)` or `l.val.bits` of `fix`).
// local
[[nodiscard]] AlVal xa_air_r2t_tag0_p(auto vn, auto def_m, auto valtbl) {
  const auto ins = al_get(def_m, vn);
  if (al_is_null(ins)) {
    return nullptr;
  } else {
    const auto op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
    const auto as = xa_air_inst_args(ins);
    if (al_equal(op, "l.val.bits") &&
      al_is_pair(as) &&
      al_eq(xa_air_v_op_tag(al_head(as)), al_sym("var"))) {
      return xa_air_v_has_fact_p(xa_air_v_val_facts(xa_air_v_op_arg1(al_head(as)), valtbl), "fix");
    } else if (al_equal(op, "l.and") && (xa_list_len(as) == int64_t{2})) {
      const auto k = [&]() -> AlVal {
        if (al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("imm-i"))) {
          return xa_air_v_op_arg1(al_nth(int64_t{1}, as));
        } else if (al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("imm-i"))) {
          return xa_air_v_op_arg1(al_nth(int64_t{0}, as));
        } else {
          return nullptr;
        }
      }();
      return (al_is_int(k) && (!al_is_f64(k)) && (al_mod(k, int64_t{8}) == int64_t{0}));
    } else {
      return nullptr;
    }
  }
}

/// Matches `(l.add (var x) (i c))` / `(l.add (i c) (var x))` / `(l.sub (var x) (i c))` with `c = 8*k`, `|c| <= 2^56`.
/// Returns `(cons xn k)` or nil.
// local
[[nodiscard]] AlVal xa_air_r2t_match_add8k(auto ins) {
  if (al_is_null(ins)) {
    return nullptr;
  } else {
    const auto op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
    const auto as = xa_air_inst_args(ins);
    if (!((al_equal(op, "l.add") || al_equal(op, "l.sub")) && (xa_list_len(as) == int64_t{2}))) {
      return nullptr;
    } else {
      const auto a0 = al_nth(int64_t{0}, as);
      const auto a1 = al_nth(int64_t{1}, as);
      const auto p = [&]() -> AlVal {
        if (al_eq(xa_air_v_op_tag(a0), al_sym("var")) && al_eq(xa_air_v_op_tag(a1), al_sym("imm-i"))) {
          return al_cons(xa_air_v_op_arg1(a0), al_if(al_equal(op, "l.sub"), [&]() { return (int64_t{0} - xa_air_v_op_arg1(a1)); }, [&]() { return xa_air_v_op_arg1(a1); }));
        } else if (al_equal(op, "l.add") &&
          al_eq(xa_air_v_op_tag(a1), al_sym("var")) &&
          al_eq(xa_air_v_op_tag(a0), al_sym("imm-i"))) {
          return al_cons(xa_air_v_op_arg1(a1), xa_air_v_op_arg1(a0));
        } else {
          return nullptr;
        }
      }();
      if (al_is_pair(p) &&
        al_is_int(al_tail(p)) &&
        (!al_is_f64(al_tail(p))) &&
        (al_mod(al_tail(p), int64_t{8}) == int64_t{0}) &&
        (al_tail(p) >= int64_t{-72057594037927936LL}) &&
        (al_tail(p) <= int64_t{72057594037927936LL})) {
        return al_cons(al_head(p), al_div(al_tail(p), int64_t{8}));
      } else {
        return nullptr;
      }
    }
  }
}

/// Counts all uses of SSA variable `vn` across instructions and terminators of `blocks[b..nb)`.
// local
[[nodiscard]] int64_t xa_air_r2t_total_uses(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto vn, int64_t acc) {
  if (b >= nb) {
    return acc;
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto iv = xa_air_blk_insts(blk);
    const auto a1 = xa_air_r2t_uses_is(iv, int64_t{0}, al_len(iv), vn, acc);
    const auto tm = xa_air_blk_term(blk);
    const auto a2 = al_if(al_is_null(tm), [&]() { return a1; }, [&]() { return xa_air_uiv_count_ops(xa_air_term_args(tm), vn, a1); });
    return xa_air_r2t_total_uses(blocks, al_fx_add(b, int64_t{1}), nb, vn, a2);
  }
}

/// Counts uses of `vn` across `insts[i..n)`.
// local
[[nodiscard]] int64_t xa_air_r2t_uses_is(std::vector<AlVal> insts, int64_t i, int64_t n, auto vn, int64_t acc) {
  if (i >= n) {
    return acc;
  } else {
    return xa_air_r2t_uses_is(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      vn,
      xa_air_uiv_count_ops(xa_air_inst_args(al_vec_ref(insts, i)), vn, acc)
    );
  }
}

/// True when instruction `ins` is a single-occurrence foldable `l.loadx`/`l.storex` index use of `vn` with `0 <= d + k*sc <= 4095`.
// local
[[nodiscard]] bool xa_air_r2t_foldable_memx_p(auto ins, auto vn, auto k) {
  const auto op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
  const auto args = xa_air_inst_args(ins);
  const auto al = xa_list_len(args);
  const auto is_ld = al_equal(op, "l.loadx");
  const auto is_st = al_equal(op, "l.storex");
  return ((al_truthy(is_ld) || al_truthy(is_st)) &&
    al_is_null(xa_air_inst_facts(ins)) &&
    al_is_null(xa_air_inst_attrs(ins)) &&
    al_truthy((al_truthy(is_ld) ? ((al == int64_t{4}) || (al == int64_t{5})) : ((al == int64_t{5}) || (al == int64_t{6})))) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, args)), al_sym("imm-type")) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, args)), al_sym("var")) &&
    al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, args)), vn) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{3}, args)), al_sym("imm-i")) &&
    (!(al_truthy(xa_air_uiv_ops_mention_p(al_list(al_nth(int64_t{1}, args)), vn, "__none__")))) &&
    (al_truthy(is_ld) ||
      (!(al_truthy(xa_air_uiv_ops_mention_p(
        al_list(al_if((al == int64_t{6}), [&]() { return al_nth(int64_t{5}, args); }, [&]() { return al_nth(int64_t{4}, args); })),
        vn,
        "__none__"
      ))))) &&
    al_truthy([&]() -> AlVal {
      const auto sc = xa_air_v_op_arg1(al_nth(int64_t{3}, args));
      const auto has_d = (al_truthy(is_ld) ? (al == int64_t{5}) : (al == int64_t{6}));
      const auto d = [&]() -> AlVal {
        if (!al_truthy(has_d)) {
          return int64_t{0};
        } else if (al_eq(xa_air_v_op_tag(al_nth(int64_t{4}, args)), al_sym("imm-i"))) {
          return xa_air_v_op_arg1(al_nth(int64_t{4}, args));
        } else {
          return int64_t{-1};
        }
      }();
      return (al_is_int(sc) &&
        (!al_is_f64(sc)) &&
        ((sc == int64_t{1}) || (sc == int64_t{2}) || (sc == int64_t{4}) || (sc == int64_t{8})) &&
        al_is_int(d) &&
        (!al_is_f64(d)) &&
        ((d + (k * sc)) >= int64_t{0}) &&
        ((d + (k * sc)) <= int64_t{4095}));
    }()));
}

/// Scans `insts[i..n)` stopping at the first call/GC barrier; returns `(cons count hit-barrier-p)` (`-1` on non-foldable use).
// local
[[nodiscard]] AlVal xa_air_r2t_gcfree_is(std::vector<AlVal> insts, int64_t i, int64_t n, auto vn, auto k, int64_t acc) {
  if (i >= n) {
    return al_cons(acc, nullptr);
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
    if (!(al_truthy(xa_air_opt_l_dp_noncall_nogc_p(op, xa_air_inst_attrs(ins))))) {
      return al_cons(acc, true);
    } else if (!(al_truthy(xa_air_uiv_ops_mention_p(xa_air_inst_args(ins), vn, "__none__")))) {
      return xa_air_r2t_gcfree_is(insts, al_fx_add(i, int64_t{1}), n, vn, k, acc);
    } else if (xa_air_r2t_foldable_memx_p(ins, vn, k)) {
      return xa_air_r2t_gcfree_is(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        vn,
        k,
        al_fx_add(acc, int64_t{1})
      );
    } else {
      return al_cons(int64_t{-1}, true);
    }
  }
}

/// Walks single-pred GC-free successor blocks from `(cur-b, cur-i)` counting foldable `l.loadx`/`l.storex` uses of `vn`.
// local
[[nodiscard]] int64_t xa_air_r2t_gcfree_wl(auto wl, std::vector<AlVal> blocks, auto blkidx, auto preds_m, auto vn, auto k, int64_t acc, int64_t fuel) {
  if (al_is_null(wl) || (fuel <= int64_t{0})) {
    return acc;
  } else {
    const auto it = al_head(wl);
    const auto b = al_head(it);
    const auto i0 = al_tail(it);
    const auto blk = al_vec_ref(blocks, b);
    const auto iv = xa_air_blk_insts(blk);
    const auto sr = xa_air_r2t_gcfree_is(iv, i0, al_len(iv), vn, k, acc);
    if (al_head(sr) < int64_t{0}) {
      return int64_t{-1};
    } else if (al_truthy(al_tail(sr))) {
      return xa_air_r2t_gcfree_wl(
        al_tail(wl),
        blocks,
        blkidx,
        preds_m,
        vn,
        k,
        al_head(sr),
        al_fx_sub(fuel, int64_t{1})
      );
    } else {
      const auto tm = xa_air_blk_term(blk);
      const auto top = al_if(al_is_null(tm), [&]() { return ""; }, [&]() { return al_str(xa_air_term_op(tm)); });
      const auto tas = al_if(al_is_null(tm), [&]() { return nullptr; }, [&]() { return xa_air_term_args(tm); });
      const auto nwl = xa_air_r2t_push_sp_succs(top, tas, blocks, blkidx, preds_m, al_tail(wl));
      return xa_air_r2t_gcfree_wl(
        nwl,
        blocks,
        blkidx,
        preds_m,
        vn,
        k,
        al_head(sr),
        al_fx_sub(fuel, int64_t{1})
      );
    }
  }
}

/// Pushes single-pred non-loop non-cold `jump`/`br` target blocks onto worklist `wl`.
// local
[[nodiscard]] AlVal xa_air_r2t_push_sp_succs(auto top, auto tas, std::vector<AlVal> blocks, auto blkidx, auto preds_m, auto wl) {
  const auto refs = [&]() -> AlVal {
    if (al_equal(top, "jump") && al_is_pair(tas)) {
      return al_list(al_head(tas));
    } else if (al_equal(top, "br") && (xa_list_len(tas) >= int64_t{3})) {
      return al_list(al_nth(int64_t{1}, tas), al_nth(int64_t{2}, tas));
    } else {
      return nullptr;
    }
  }();
  return xa_air_r2t_push_refs(refs, blocks, blkidx, preds_m, wl);
}

/// Appends eligible single-pred target blocks from `refs` onto `wl`.
// local
[[nodiscard]] AlVal xa_air_r2t_push_refs(auto refs, std::vector<AlVal> blocks, auto blkidx, auto preds_m, auto wl) {
  if (al_is_null(refs)) {
    return wl;
  } else {
    const auto r = al_head(refs);
    const auto tid = al_if(al_eq(xa_air_v_op_tag(r), al_sym("blk-ref")), [&]() { return al_get(blkidx, al_str(xa_air_v_op_arg1(r))); }, [&]() { return nullptr; });
    const auto ps = al_if(al_is_null(tid), [&]() { return nullptr; }, [&]() { return al_get(preds_m, tid); });
    const auto ok = al_and(
      (!al_is_null(tid)),
      [&]() -> AlVal {
        return al_and(
          al_is_pair(ps),
          [&]() -> AlVal {
            return al_and(
              al_is_null(al_tail(ps)),
              [&]() -> AlVal {
                return [&]() -> AlVal {
                  const auto at = xa_air_blk_attrs(al_vec_ref(blocks, tid));
                  return ((!(al_truthy(xa_air_v_has_attr_p(at, "cold")))) &&
                    (!(al_truthy(xa_air_v_has_attr_p(at, "pwf-cold")))) &&
                    (!(al_truthy(xa_air_v_has_attr_p(at, "handler")))) &&
                    (!(al_truthy(xa_air_v_has_attr_p(at, "loop-header")))));
                }();
              }
            );
          }
        );
      }
    );
    return xa_air_r2t_push_refs(
      al_tail(refs),
      blocks,
      blkidx,
      preds_m,
      al_if(al_truthy(ok), [&]() { return al_cons(al_cons(tid, int64_t{0}), wl); }, [&]() { return wl; })
    );
  }
}

/// True iff every use of `vn` in the whole function is a foldable `l.loadx`/`l.storex` index reachable without crossing a call/GC.
// local
[[nodiscard]] bool xa_air_r2t_all_memx_uses_p(std::vector<AlVal> blocks, int64_t nb, int64_t cur_b, int64_t cur_i, auto blkidx, auto preds_m, auto vn, auto k) {
  const auto tot = xa_air_r2t_total_uses(blocks, int64_t{0}, nb, vn, int64_t{0});
  if (tot <= int64_t{0}) {
    return false;
  } else {
    return (xa_air_r2t_gcfree_wl(
      al_list(al_cons(cur_b, al_fx_add(cur_i, int64_t{1}))),
      blocks,
      blkidx,
      preds_m,
      vn,
      k,
      int64_t{0},
      int64_t{12}
    ) == tot);
  }
}

/// Matches `(= (d0 i64) (l.sar (var a) (i 3)))` where `a = x + 8*k` (defined in GC-free `ng-def`) and `x` cannot wrap 64-bit signed.
/// Returns `(list new-insts-rev tmp-id sar3-av1 addk-m1)` or nil.
// local
[[nodiscard]] AlVal xa_air_r2t_try_sar3_add(auto d0, auto dsts, auto isrc, auto args, std::vector<AlVal> blocks, int64_t nb, int64_t cur_b, int64_t cur_i, auto blkidx, auto preds_m, auto def_m, auto ng_def, auto valtbl, auto bnd_m, auto sar3_av, auto addk_m, int64_t tmp) {
  if (!((xa_list_len(args) == int64_t{2}) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, args)), al_sym("var")) &&
    al_equal(al_nth(int64_t{1}, args), sexp(al_sym("imm-i"), int64_t{3})))) {
    return nullptr;
  } else {
    const auto ak = xa_air_r2t_match_add8k(al_get(ng_def, xa_air_v_op_arg1(al_nth(int64_t{0}, args))));
    if (al_is_null(ak) ||
      (!(al_truthy(xa_air_r2t_bounded_p(al_head(ak), def_m, valtbl, bnd_m, int64_t{1152921504606846975LL}))))) {
      return nullptr;
    } else {
      const auto xn = al_head(ak);
      const auto k = al_tail(ak);
      const auto dx_ng = al_get(ng_def, xn);
      const auto dx = al_get(def_m, xn);
      const auto dxop_ng = al_if(al_is_null(dx_ng), [&]() { return ""; }, [&]() { return xa_air_opt_licm_opstr(xa_air_inst_op(dx_ng)); });
      const auto dxas_ng = al_if(al_is_null(dx_ng), [&]() { return nullptr; }, [&]() { return xa_air_inst_args(dx_ng); });
      const auto dxop = al_if(al_is_null(dx), [&]() { return ""; }, [&]() { return xa_air_opt_licm_opstr(xa_air_inst_op(dx)); });
      const auto hit = al_get(sar3_av, xn);
      if (al_equal(dxop_ng, "l.shl") &&
        (xa_list_len(dxas_ng) == int64_t{2}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, dxas_ng)), al_sym("var")) &&
        al_equal(al_nth(int64_t{1}, dxas_ng), sexp(al_sym("imm-i"), int64_t{3})) &&
        al_truthy(xa_air_r2t_bounded_p(
          xa_air_v_op_arg1(al_nth(int64_t{0}, dxas_ng)),
          def_m,
          valtbl,
          bnd_m,
          int64_t{144115188075855871LL}
        ))) {
        const auto yn = xa_air_v_op_arg1(al_nth(int64_t{0}, dxas_ng));
        const auto ni = xa_air_mk_inst(
          dsts,
          "l.add",
          al_list(al_list(al_sym("var"), yn), al_list(al_sym("imm-i"), k)),
          nullptr,
          isrc,
          nullptr
        );
        return al_list(al_list(ni), tmp, sar3_av, al_put(addk_m, d0, al_cons(yn, k)));
      } else if (!al_is_null(hit)) {
        const auto ni = xa_air_mk_inst(
          dsts,
          "l.add",
          al_list(al_list(al_sym("var"), hit), al_list(al_sym("imm-i"), k)),
          nullptr,
          isrc,
          nullptr
        );
        return al_list(al_list(ni), tmp, sar3_av, al_put(addk_m, d0, al_cons(hit, k)));
      } else if (al_equal(dxop_ng, "l.and") &&
        (xa_list_len(dxas_ng) == int64_t{2}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, dxas_ng)), al_sym("var")) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, dxas_ng)), al_sym("imm-i")) &&
        al_truthy([&]() -> AlVal {
          const auto m = xa_air_v_op_arg1(al_nth(int64_t{1}, dxas_ng));
          return (al_is_int(m) &&
            (!al_is_f64(m)) &&
            (m >= int64_t{0}) &&
            (m <= int64_t{1152921504606846975LL}) &&
            (al_mod(m, int64_t{8}) == int64_t{0}));
        }()) &&
        xa_air_r2t_all_memx_uses_p(blocks, nb, cur_b, cur_i, blkidx, preds_m, d0, k)) {
        const auto zn = xa_air_v_op_arg1(al_nth(int64_t{0}, dxas_ng));
        const auto m = xa_air_v_op_arg1(al_nth(int64_t{1}, dxas_ng));
        const auto dz = al_get(ng_def, zn);
        const auto dzop = al_if(al_is_null(dz), [&]() { return ""; }, [&]() { return xa_air_opt_licm_opstr(xa_air_inst_op(dz)); });
        const auto dzas = al_if(al_is_null(dz), [&]() { return nullptr; }, [&]() { return xa_air_inst_args(dz); });
        if (al_equal(dzop, "l.sar") &&
          (xa_list_len(dzas) == int64_t{2}) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, dzas)), al_sym("var")) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, dzas)), al_sym("imm-i")) &&
          al_truthy([&]() -> AlVal {
            const auto s = xa_air_v_op_arg1(al_nth(int64_t{1}, dzas));
            return (al_is_int(s) && (!al_is_f64(s)) && (s >= int64_t{1}) && (s <= int64_t{60}));
          }())) {
          const auto s = xa_air_v_op_arg1(al_nth(int64_t{1}, dzas));
          const auto fr1 = xa_air_opt_fresh_var("_r2ts_", tmp, valtbl);
          const auto fr2 = xa_air_opt_fresh_var("_r2tm_", al_tail(fr1), valtbl);
          const auto i1 = xa_air_mk_inst(
            al_list(al_list(al_head(fr1), "i64")),
            "l.sar",
            al_list(al_nth(int64_t{0}, dzas), al_list(al_sym("imm-i"), al_fx_add(s, int64_t{3}))),
            nullptr,
            isrc,
            nullptr
          );
          const auto i2 = xa_air_mk_inst(
            al_list(al_list(al_head(fr2), "i64")),
            "l.and",
            al_list(
              al_list(al_sym("var"), al_head(fr1)),
              al_list(al_sym("imm-i"), al_div(m, int64_t{8}))
            ),
            nullptr,
            isrc,
            nullptr
          );
          const auto i3 = xa_air_mk_inst(
            dsts,
            "l.add",
            al_list(al_list(al_sym("var"), al_head(fr2)), al_list(al_sym("imm-i"), k)),
            nullptr,
            isrc,
            nullptr
          );
          return al_list(
            al_list(i3, i2, i1),
            al_tail(fr2),
            al_put(sar3_av, xn, al_head(fr2)),
            al_put(addk_m, d0, al_cons(al_head(fr2), k))
          );
        } else {
          return nullptr;
        }
      } else if (al_equal(dxop, "l.val.bits") &&
        xa_air_r2t_all_memx_uses_p(blocks, nb, cur_b, cur_i, blkidx, preds_m, d0, k)) {
        const auto fr = xa_air_opt_fresh_var("_r2tu_", tmp, valtbl);
        const auto i1 = xa_air_mk_inst(
          al_list(al_list(al_head(fr), "i64")),
          "l.sar",
          al_list(al_list(al_sym("var"), xn), sexp(al_sym("imm-i"), int64_t{3})),
          nullptr,
          isrc,
          nullptr
        );
        const auto i2 = xa_air_mk_inst(
          dsts,
          "l.add",
          al_list(al_list(al_sym("var"), al_head(fr)), al_list(al_sym("imm-i"), k)),
          nullptr,
          isrc,
          nullptr
        );
        return al_list(
          al_list(i2, i1),
          al_tail(fr),
          al_put(sar3_av, xn, al_head(fr)),
          al_put(addk_m, d0, al_cons(al_head(fr), k))
        );
      } else {
        return nullptr;
      }
    }
  }
}

/// Folds `(l.loadx/l.storex T base (var idx) sc [d] [val])` when `idx -> (base_idx . k)` in `addk-m` and `0 <= d+k*sc <= 4095`.
// local
[[nodiscard]] AlVal xa_air_r2t_fold_memx(auto ins, auto op, auto args, auto addk_m) {
  const auto is_ld = al_equal(op, "l.loadx");
  const auto n = xa_list_len(args);
  const auto ok_n = (al_truthy(is_ld) ? ((n == int64_t{4}) || (n == int64_t{5})) : ((n == int64_t{5}) || (n == int64_t{6})));
  if (!(al_truthy(ok_n) &&
    al_is_null(xa_air_inst_facts(ins)) &&
    al_is_null(xa_air_inst_attrs(ins)) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, args)), al_sym("imm-type")) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, args)), al_sym("var")) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{3}, args)), al_sym("imm-i")))) {
    return nullptr;
  } else {
    const auto hit = al_get(addk_m, xa_air_v_op_arg1(al_nth(int64_t{2}, args)));
    const auto sc = xa_air_v_op_arg1(al_nth(int64_t{3}, args));
    const auto has_d = (al_truthy(is_ld) ? (n == int64_t{5}) : (n == int64_t{6}));
    const auto d = [&]() -> AlVal {
      if (!al_truthy(has_d)) {
        return int64_t{0};
      } else if (al_eq(xa_air_v_op_tag(al_nth(int64_t{4}, args)), al_sym("imm-i"))) {
        return xa_air_v_op_arg1(al_nth(int64_t{4}, args));
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(hit) ||
      al_is_null(d) ||
      (!al_is_int(sc)) ||
      al_is_f64(sc) ||
      (!((sc == int64_t{1}) || (sc == int64_t{2}) || (sc == int64_t{4}) || (sc == int64_t{8})))) {
      return nullptr;
    } else {
      const auto nd = (d + (al_tail(hit) * sc));
      if ((nd >= int64_t{0}) && (nd <= int64_t{4095})) {
        return xa_air_mk_inst(
          xa_air_inst_dsts(ins),
          op,
          [&]() -> AlVal {
            if (al_truthy(is_ld)) {
              return al_list(
                al_nth(int64_t{0}, args),
                al_nth(int64_t{1}, args),
                al_list(al_sym("var"), al_head(hit)),
                al_nth(int64_t{3}, args),
                al_list(al_sym("imm-i"), nd)
              );
            } else {
              return al_list(
                al_nth(int64_t{0}, args),
                al_nth(int64_t{1}, args),
                al_list(al_sym("var"), al_head(hit)),
                al_nth(int64_t{3}, args),
                al_list(al_sym("imm-i"), nd),
                al_if(al_truthy(has_d), [&]() { return al_nth(int64_t{5}, args); }, [&]() { return al_nth(int64_t{4}, args); })
              );
            }
          }(),
          nullptr,
          xa_air_inst_src(ins),
          nullptr
        );
      } else {
        return nullptr;
      }
    }
  }
}

/// Rewrites signed compare `(cmp (l.shl narrow 3) tag0_var)` -> `(cmp narrow tag0_sar3)` when `tag0_sar3` already exists.
// local
[[nodiscard]] AlVal xa_air_r2t_try_cmp_shl3(auto ins, auto op, auto args, auto def_m, auto valtbl, auto bnd_m, auto sar3_av) {
  if (!((al_equal(op, "l.eq") ||
      al_equal(op, "l.ne") ||
      al_equal(op, "l.lt") ||
      al_equal(op, "l.le") ||
      al_equal(op, "l.gt") ||
      al_equal(op, "l.ge")) &&
    (xa_list_len(args) == int64_t{2}) &&
    al_is_null(xa_air_inst_facts(ins)) &&
    al_truthy(xa_air_opt_l_sr_cmp_attrs_ok_p(xa_air_inst_attrs(ins))) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, args)), al_sym("var")) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, args)), al_sym("var")))) {
    return nullptr;
  } else {
    const auto v0 = xa_air_v_op_arg1(al_nth(int64_t{0}, args));
    const auto v1 = xa_air_v_op_arg1(al_nth(int64_t{1}, args));
    const auto d0 = al_get(def_m, v0);
    const auto d1 = al_get(def_m, v1);
    const auto s0 = ((!al_is_null(d0)) &&
      al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(d0)), "l.shl") &&
      (xa_list_len(xa_air_inst_args(d0)) == int64_t{2}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, xa_air_inst_args(d0))), al_sym("var")) &&
      al_equal(al_nth(int64_t{1}, xa_air_inst_args(d0)), sexp(al_sym("imm-i"), int64_t{3})));
    const auto s1 = ((!al_truthy(s0)) &&
      (!al_is_null(d1)) &&
      al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(d1)), "l.shl") &&
      (xa_list_len(xa_air_inst_args(d1)) == int64_t{2}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, xa_air_inst_args(d1))), al_sym("var")) &&
      al_equal(al_nth(int64_t{1}, xa_air_inst_args(d1)), sexp(al_sym("imm-i"), int64_t{3})));
    if (al_truthy(s0) && al_truthy(xa_air_r2t_tag0_p(v1, def_m, valtbl)) && al_has(sar3_av, v1)) {
      const auto n0 = xa_air_v_op_arg1(al_nth(int64_t{0}, xa_air_inst_args(d0)));
      if (al_truthy(xa_air_r2t_bounded_p(n0, def_m, valtbl, bnd_m, int64_t{1152921504606846975LL}))) {
        return xa_air_mk_inst(
          xa_air_inst_dsts(ins),
          op,
          al_list(al_list(al_sym("var"), n0), al_list(al_sym("var"), al_get(sar3_av, v1))),
          nullptr,
          xa_air_inst_src(ins),
          nullptr
        );
      } else {
        return nullptr;
      }
    } else if (al_truthy(s1) && al_truthy(xa_air_r2t_tag0_p(v0, def_m, valtbl)) && al_has(sar3_av, v0)) {
      const auto n1 = xa_air_v_op_arg1(al_nth(int64_t{0}, xa_air_inst_args(d1)));
      if (al_truthy(xa_air_r2t_bounded_p(n1, def_m, valtbl, bnd_m, int64_t{1152921504606846975LL}))) {
        return xa_air_mk_inst(
          xa_air_inst_dsts(ins),
          op,
          al_list(al_list(al_sym("var"), al_get(sar3_av, v0)), al_list(al_sym("var"), n1)),
          nullptr,
          xa_air_inst_src(ins),
          nullptr
        );
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// Redundant width-mask / ext-of-trunc elimination (`l.and (l.zext narrow) full_mask`, `l.trunc (l.and x full_mask)`,
/// `l.sext/l.zext (l.trunc x)` when `x` already fits). Returns `('sub . var)`, `('inst . nins)`, or nil.
// local
[[nodiscard]] AlVal xa_air_r2t_try_narrow(auto ins, auto op, auto args, auto dty, auto def_m, auto valtbl, auto and_m, auto tr_m) {
  if ((!al_is_null(xa_air_inst_facts(ins))) || (!al_is_null(xa_air_inst_attrs(ins)))) {
    return nullptr;
  } else if (al_equal(op, "l.and") && al_equal(dty, "i64") && (xa_list_len(args) == int64_t{2})) {
    const auto a0 = al_nth(int64_t{0}, args);
    const auto a1 = al_nth(int64_t{1}, args);
    const auto pr = [&]() -> AlVal {
      if (al_eq(xa_air_v_op_tag(a0), al_sym("var")) && al_eq(xa_air_v_op_tag(a1), al_sym("imm-i"))) {
        return al_cons(xa_air_v_op_arg1(a0), xa_air_v_op_arg1(a1));
      } else if (al_eq(xa_air_v_op_tag(a1), al_sym("var")) && al_eq(xa_air_v_op_tag(a0), al_sym("imm-i"))) {
        return al_cons(xa_air_v_op_arg1(a1), xa_air_v_op_arg1(a0));
      } else {
        return nullptr;
      }
    }();
    const auto di = al_if(al_is_null(pr), [&]() { return nullptr; }, [&]() { return al_get(def_m, al_head(pr)); });
    if ((!al_is_null(di)) &&
      al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(di)), "l.zext") &&
      (xa_list_len(xa_air_inst_args(di)) == int64_t{2})) {
      const auto w = xa_air_opt_kb_width(xa_air_v_op_type(al_nth(int64_t{1}, xa_air_inst_args(di)), valtbl));
      const auto full = al_if((w > int64_t{0}), [&]() { return (xa_air_opt_kb_pow2(w) - int64_t{1}); }, [&]() { return int64_t{0}; });
      if ((w > int64_t{0}) &&
        al_truthy(xa_air_opt_kb_word_p(al_tail(pr))) &&
        (xa_air_opt_kb_and(al_tail(pr), full) == full)) {
        return al_cons(al_sym("sub"), al_head(pr));
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  } else if (al_equal(op, "l.trunc") &&
    (xa_list_len(args) == int64_t{2}) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, args)), al_sym("var"))) {
    const auto w = xa_air_opt_kb_width(dty);
    const auto hit = al_if((w > int64_t{0}), [&]() { return al_get(and_m, xa_air_v_op_arg1(al_nth(int64_t{1}, args))); }, [&]() { return nullptr; });
    const auto full = al_if((w > int64_t{0}), [&]() { return (xa_air_opt_kb_pow2(w) - int64_t{1}); }, [&]() { return int64_t{0}; });
    if (al_is_pair(hit) && (xa_air_opt_kb_and(al_tail(hit), full) == full)) {
      return al_cons(al_sym("inst"), xa_air_mk_inst(
        xa_air_inst_dsts(ins),
        "l.trunc",
        al_list(al_nth(int64_t{0}, args), al_list(al_sym("var"), al_head(hit))),
        nullptr,
        xa_air_inst_src(ins),
        nullptr
      ));
    } else {
      return nullptr;
    }
  } else if ((al_equal(op, "l.sext") || al_equal(op, "l.zext")) &&
    al_equal(dty, "i64") &&
    (xa_list_len(args) == int64_t{2}) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, args)), al_sym("var"))) {
    const auto hit = al_get(tr_m, xa_air_v_op_arg1(al_nth(int64_t{1}, args)));
    if (al_is_null(hit)) {
      return nullptr;
    } else {
      const auto tw = al_head(hit);
      const auto xv = al_tail(hit);
      if (al_equal(op, "l.sext") &&
        (tw == int64_t{32}) &&
        al_truthy(xa_air_r2t_in_range_p(xv, def_m, valtbl, true, int64_t{2147483647}))) {
        return al_cons(al_sym("sub"), xv);
      } else if (al_equal(op, "l.zext") &&
        (tw == int64_t{8}) &&
        al_truthy(xa_air_r2t_in_range_p(xv, def_m, valtbl, nullptr, int64_t{255}))) {
        return al_cons(al_sym("sub"), xv);
      } else if (al_equal(op, "l.zext") &&
        (tw == int64_t{32}) &&
        al_truthy(xa_air_r2t_in_range_p(xv, def_m, valtbl, nullptr, int64_t{4294967295LL}))) {
        return al_cons(al_sym("sub"), xv);
      } else {
        return nullptr;
      }
    }
  } else {
    return nullptr;
  }
}

/// Single-block instruction pass for `xa-air-opt-r2-tvec-clean-fn` (wipes GC-sensitive state on any call/safepoint).
// local
[[nodiscard]] AlVal xa_air_r2t_insts(std::vector<AlVal> insts, int64_t i, int64_t n, std::vector<AlVal> blocks, int64_t nb, int64_t cur_b, auto blkidx, auto preds_m, auto def_m, auto ng_def, auto valtbl, auto bnd_m, auto sar3_av, auto addk_m, auto and_m, auto tr_m, auto subst, int64_t tmp, auto acc, auto chg) {
  if (i >= n) {
    return al_list(
      al_if(al_truthy(chg), [&]() { return xa_air_list_to_vec(al_reverse(acc)); }, [&]() { return insts; }),
      ng_def,
      sar3_av,
      addk_m,
      and_m,
      tr_m,
      subst,
      tmp,
      chg
    );
  } else {
    const auto ins0 = al_vec_ref(insts, i);
    const auto ins = al_if((al_len(subst) == int64_t{0}), [&]() { return ins0; }, [&]() { return xa_air_opt_subst_inst(ins0, subst); });
    const auto sub_chg = (!(al_eq(ins, ins0)));
    const auto op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
    const auto args = xa_air_inst_args(ins);
    const auto attrs = xa_air_inst_attrs(ins);
    const auto facts = xa_air_inst_facts(ins);
    const auto dsts = xa_air_inst_dsts(ins);
    const auto one = (al_is_pair(dsts) && al_is_null(al_tail(dsts)));
    const auto d0 = al_if(al_truthy(one), [&]() { return xa_air_v_dst_name(al_head(dsts)); }, [&]() { return nullptr; });
    const auto dty = al_if(al_truthy(one), [&]() { return al_str(xa_air_v_dst_type(al_head(dsts))); }, [&]() { return ""; });
    const auto ng1 = al_if(al_truthy(one), [&]() { return al_put(ng_def, d0, ins); }, [&]() { return ng_def; });
    const auto keep_acc = [&]() -> AlVal {
      if (al_truthy(chg)) {
        return al_cons(ins, acc);
      } else if (al_truthy(sub_chg)) {
        return al_cons(ins, xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr));
      } else {
        return nullptr;
      }
    }();
    if (!(al_truthy(xa_air_opt_l_dp_noncall_nogc_p(op, attrs)))) {
      return xa_air_r2t_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        blocks,
        nb,
        cur_b,
        blkidx,
        preds_m,
        def_m,
        AlMap{},
        valtbl,
        bnd_m,
        AlMap{},
        AlMap{},
        AlMap{},
        AlMap{},
        subst,
        tmp,
        keep_acc,
        al_or(chg, [&]() -> AlVal { return sub_chg; })
      );
    } else if (al_truthy(one) &&
      al_equal(op, "l.sar") &&
      al_equal(dty, "i64") &&
      al_is_null(facts) &&
      al_is_null(attrs)) {
      const auto sr = xa_air_r2t_try_sar3_add(
        d0,
        dsts,
        xa_air_inst_src(ins),
        args,
        blocks,
        nb,
        cur_b,
        i,
        blkidx,
        preds_m,
        def_m,
        ng_def,
        valtbl,
        bnd_m,
        sar3_av,
        addk_m,
        tmp
      );
      if (!al_is_null(sr)) {
        const auto pfx = al_if(al_truthy(chg), [&]() { return acc; }, [&]() { return xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr); });
        return xa_air_r2t_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          blocks,
          nb,
          cur_b,
          blkidx,
          preds_m,
          def_m,
          ng_def,
          valtbl,
          bnd_m,
          al_nth(int64_t{2}, sr),
          al_nth(int64_t{3}, sr),
          and_m,
          tr_m,
          subst,
          al_nth(int64_t{1}, sr),
          xa_append_fast(al_nth(int64_t{0}, sr), pfx),
          true
        );
      } else {
        const auto s1 = [&]() -> AlVal {
          if ((xa_list_len(args) == int64_t{2}) &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, args)), al_sym("var")) &&
            al_equal(al_nth(int64_t{1}, args), sexp(al_sym("imm-i"), int64_t{3}))) {
            return al_put(sar3_av, xa_air_v_op_arg1(al_nth(int64_t{0}, args)), d0);
          } else {
            return sar3_av;
          }
        }();
        return xa_air_r2t_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          blocks,
          nb,
          cur_b,
          blkidx,
          preds_m,
          def_m,
          ng1,
          valtbl,
          bnd_m,
          s1,
          addk_m,
          and_m,
          tr_m,
          subst,
          tmp,
          keep_acc,
          al_or(chg, [&]() -> AlVal { return sub_chg; })
        );
      }
    } else if ((al_equal(op, "l.loadx") || al_equal(op, "l.storex")) && (al_len(addk_m) > int64_t{0})) {
      const auto mf = xa_air_r2t_fold_memx(ins, op, args, addk_m);
      if (!al_is_null(mf)) {
        return xa_air_r2t_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          blocks,
          nb,
          cur_b,
          blkidx,
          preds_m,
          def_m,
          ng1,
          valtbl,
          bnd_m,
          sar3_av,
          addk_m,
          and_m,
          tr_m,
          subst,
          tmp,
          al_cons(mf, al_if(al_truthy(chg), [&]() { return acc; }, [&]() { return xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr); })),
          true
        );
      } else {
        return xa_air_r2t_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          blocks,
          nb,
          cur_b,
          blkidx,
          preds_m,
          def_m,
          ng1,
          valtbl,
          bnd_m,
          sar3_av,
          addk_m,
          and_m,
          tr_m,
          subst,
          tmp,
          keep_acc,
          al_or(chg, [&]() -> AlVal { return sub_chg; })
        );
      }
    } else if (al_truthy(one) && al_equal(dty, "b1") && (al_len(sar3_av) > int64_t{0})) {
      const auto cf = xa_air_r2t_try_cmp_shl3(ins, op, args, ng_def, valtbl, bnd_m, sar3_av);
      if (!al_is_null(cf)) {
        return xa_air_r2t_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          blocks,
          nb,
          cur_b,
          blkidx,
          preds_m,
          def_m,
          ng1,
          valtbl,
          bnd_m,
          sar3_av,
          addk_m,
          and_m,
          tr_m,
          subst,
          tmp,
          al_cons(cf, al_if(al_truthy(chg), [&]() { return acc; }, [&]() { return xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr); })),
          true
        );
      } else {
        return xa_air_r2t_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          blocks,
          nb,
          cur_b,
          blkidx,
          preds_m,
          def_m,
          ng1,
          valtbl,
          bnd_m,
          sar3_av,
          addk_m,
          and_m,
          tr_m,
          subst,
          tmp,
          keep_acc,
          al_or(chg, [&]() -> AlVal { return sub_chg; })
        );
      }
    } else if (al_truthy(one) &&
      (al_equal(op, "l.and") ||
        al_equal(op, "l.trunc") ||
        al_equal(op, "l.sext") ||
        al_equal(op, "l.zext"))) {
      const auto nr = xa_air_r2t_try_narrow(ins, op, args, dty, ng_def, valtbl, and_m, tr_m);
      if (al_is_pair(nr) && al_eq(al_head(nr), al_sym("sub"))) {
        return xa_air_r2t_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          blocks,
          nb,
          cur_b,
          blkidx,
          preds_m,
          def_m,
          ng_def,
          valtbl,
          bnd_m,
          sar3_av,
          addk_m,
          and_m,
          tr_m,
          al_put(subst, d0, al_list(al_sym("var"), al_tail(nr))),
          tmp,
          al_if(al_truthy(chg), [&]() { return acc; }, [&]() { return xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr); }),
          true
        );
      } else if (al_is_pair(nr) && al_eq(al_head(nr), al_sym("inst"))) {
        return xa_air_r2t_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          blocks,
          nb,
          cur_b,
          blkidx,
          preds_m,
          def_m,
          ng1,
          valtbl,
          bnd_m,
          sar3_av,
          addk_m,
          and_m,
          tr_m,
          subst,
          tmp,
          al_cons(al_tail(nr), al_if(al_truthy(chg), [&]() { return acc; }, [&]() { return xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr); })),
          true
        );
      } else {
        const auto and1 = [&]() -> AlVal {
          if (al_equal(op, "l.and") &&
            al_equal(dty, "i64") &&
            (xa_list_len(args) == int64_t{2}) &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, args)), al_sym("var")) &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, args)), al_sym("imm-i")) &&
            al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(al_nth(int64_t{1}, args))))) {
            return al_put(and_m, d0, al_cons(xa_air_v_op_arg1(al_nth(int64_t{0}, args)), xa_air_v_op_arg1(al_nth(int64_t{1}, args))));
          } else {
            return and_m;
          }
        }();
        const auto tr1 = [&]() -> AlVal {
          if (al_equal(op, "l.trunc") &&
            (xa_list_len(args) == int64_t{2}) &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, args)), al_sym("var")) &&
            al_equal(al_str(xa_air_v_op_type(al_nth(int64_t{1}, args), valtbl)), "i64") &&
            (xa_air_opt_kb_width(dty) > int64_t{0})) {
            return al_put(tr_m, d0, al_cons(xa_air_opt_kb_width(dty), xa_air_v_op_arg1(al_nth(int64_t{1}, args))));
          } else {
            return tr_m;
          }
        }();
        return xa_air_r2t_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          blocks,
          nb,
          cur_b,
          blkidx,
          preds_m,
          def_m,
          ng1,
          valtbl,
          bnd_m,
          sar3_av,
          addk_m,
          and1,
          tr1,
          subst,
          tmp,
          keep_acc,
          al_or(chg, [&]() -> AlVal { return sub_chg; })
        );
      }
    } else {
      const auto ak1 = [&]() -> AlVal {
        if (al_truthy(one) &&
          al_equal(dty, "i64") &&
          al_is_null(facts) &&
          al_is_null(attrs) &&
          (al_equal(op, "l.add") || al_equal(op, "l.sub")) &&
          (xa_list_len(args) == int64_t{2})) {
          const auto a0 = al_nth(int64_t{0}, args);
          const auto a1 = al_nth(int64_t{1}, args);
          if (al_eq(xa_air_v_op_tag(a0), al_sym("var")) &&
            al_eq(xa_air_v_op_tag(a1), al_sym("imm-i")) &&
            al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(a1)))) {
            return al_put(addk_m, d0, al_cons(xa_air_v_op_arg1(a0), al_if(al_equal(op, "l.sub"), [&]() { return (int64_t{0} - xa_air_v_op_arg1(a1)); }, [&]() { return xa_air_v_op_arg1(a1); })));
          } else if (al_equal(op, "l.add") &&
            al_eq(xa_air_v_op_tag(a1), al_sym("var")) &&
            al_eq(xa_air_v_op_tag(a0), al_sym("imm-i")) &&
            al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(a0)))) {
            return al_put(addk_m, d0, al_cons(xa_air_v_op_arg1(a1), xa_air_v_op_arg1(a0)));
          } else {
            return addk_m;
          }
        } else {
          return addk_m;
        }
      }();
      return xa_air_r2t_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        blocks,
        nb,
        cur_b,
        blkidx,
        preds_m,
        def_m,
        ng1,
        valtbl,
        bnd_m,
        sar3_av,
        ak1,
        and_m,
        tr_m,
        subst,
        tmp,
        keep_acc,
        al_or(chg, [&]() -> AlVal { return sub_chg; })
      );
    }
  }
}

/// Propagates `l.ult x pvec_len` bounds along a single-predecessor `br` true edge into `bnd-m`.
// local
[[nodiscard]] AlVal xa_air_r2t_edge_bnd(auto pblk, auto bnm, auto def_m, auto plen_m, auto bnd_m) {
  const auto tm = xa_air_blk_term(pblk);
  if (!((!al_is_null(tm)) &&
    al_equal(al_str(xa_air_term_op(tm)), "br") &&
    (xa_list_len(xa_air_term_args(tm)) >= int64_t{3}) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, xa_air_term_args(tm))), al_sym("var")) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, xa_air_term_args(tm))), al_sym("blk-ref")) &&
    al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{1}, xa_air_term_args(tm)))), bnm) &&
    (!(al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{2}, xa_air_term_args(tm)))), bnm))))) {
    return bnd_m;
  } else {
    const auto ci = al_get(def_m, xa_air_v_op_arg1(al_nth(int64_t{0}, xa_air_term_args(tm))));
    if ((!al_is_null(ci)) &&
      al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(ci)), "l.ult") &&
      (xa_list_len(xa_air_inst_args(ci)) == int64_t{2}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, xa_air_inst_args(ci))), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, xa_air_inst_args(ci))), al_sym("var")) &&
      al_has(plen_m, xa_air_v_op_arg1(al_nth(int64_t{1}, xa_air_inst_args(ci))))) {
      return al_put(bnd_m, xa_air_v_op_arg1(al_nth(int64_t{0}, xa_air_inst_args(ci))), true);
    } else {
      return bnd_m;
    }
  }
}

/// RPO walk for `xa-air-opt-r2-tvec-clean-fn` inheriting GC-free state only across single-pred non-loop non-cold edges.
// local
[[nodiscard]] AlVal xa_air_r2t_rpo(auto rpo, std::vector<AlVal> blocks, auto blkidx, auto preds_m, auto inst_tgts, auto def_m, auto plen_m, auto valtbl, auto ex_m, auto subst, int64_t tmp, auto edits, auto chg) {
  if (al_is_null(rpo)) {
    return al_list(edits, subst, chg);
  } else {
    const auto b = al_head(rpo);
    const auto blk = al_vec_ref(blocks, b);
    const auto bat = xa_air_blk_attrs(blk);
    const auto bnm = al_str(xa_air_blk_name(blk));
    const auto cold_p = al_or(
      xa_air_v_has_attr_p(bat, "cold"),
      [&]() -> AlVal {
        return xa_air_v_has_attr_p(bat, "pwf-cold");
      }
    );
    const auto ps = al_get(preds_m, b);
    const auto sp = [&]() -> AlVal {
      if ((b > int64_t{0}) &&
        (!al_truthy(cold_p)) &&
        (!(al_truthy(xa_air_v_has_attr_p(bat, "handler")))) &&
        (!(al_truthy(xa_air_v_has_attr_p(bat, "loop-header")))) &&
        (!(al_has(inst_tgts, bnm))) &&
        al_is_pair(ps) &&
        al_is_null(al_tail(ps))) {
        return al_head(ps);
      } else {
        return int64_t{-1};
      }
    }();
    const auto pst = al_if((sp >= int64_t{0}), [&]() { return al_get(ex_m, sp); }, [&]() { return nullptr; });
    const auto bnd0 = al_if(al_is_null(pst), [&]() { return AlMap{}; }, [&]() { return xa_air_r2t_edge_bnd(al_vec_ref(blocks, sp), bnm, def_m, plen_m, al_nth(int64_t{0}, pst)); });
    const auto ng0 = al_if(al_is_null(pst), [&]() { return AlMap{}; }, [&]() { return al_nth(int64_t{1}, pst); });
    const auto sar0 = al_if(al_is_null(pst), [&]() { return AlMap{}; }, [&]() { return al_nth(int64_t{2}, pst); });
    const auto ak0 = al_if(al_is_null(pst), [&]() { return AlMap{}; }, [&]() { return al_nth(int64_t{3}, pst); });
    const auto and0 = al_if(al_is_null(pst), [&]() { return AlMap{}; }, [&]() { return al_nth(int64_t{4}, pst); });
    const auto tr0 = al_if(al_is_null(pst), [&]() { return AlMap{}; }, [&]() { return al_nth(int64_t{5}, pst); });
    if (al_truthy(cold_p)) {
      return xa_air_r2t_rpo(
        al_tail(rpo),
        blocks,
        blkidx,
        preds_m,
        inst_tgts,
        def_m,
        plen_m,
        valtbl,
        ex_m,
        subst,
        tmp,
        edits,
        chg
      );
    } else {
      const auto iv = xa_air_blk_insts(blk);
      const auto r = xa_air_r2t_insts(
        iv,
        int64_t{0},
        al_len(iv),
        blocks,
        al_len(blocks),
        b,
        blkidx,
        preds_m,
        def_m,
        ng0,
        valtbl,
        bnd0,
        sar0,
        ak0,
        and0,
        tr0,
        subst,
        tmp,
        nullptr,
        nullptr
      );
      const auto tm0 = xa_air_blk_term(blk);
      const auto tm1 = al_if((al_is_null(tm0) || (al_len(al_nth(int64_t{6}, r)) == int64_t{0})), [&]() { return tm0; }, [&]() { return xa_air_opt_subst_term(tm0, al_nth(int64_t{6}, r)); });
      const auto bchg = al_or(al_nth(int64_t{8}, r), [&]() -> AlVal { return (!(al_eq(tm1, tm0))); });
      const auto ed1 = [&]() -> AlVal {
        if (al_truthy(bchg)) {
          return al_put(edits, b, xa_air_mk_blk(
            b,
            xa_air_blk_name(blk),
            xa_air_blk_params(blk),
            al_nth(int64_t{0}, r),
            tm1,
            bat
          ));
        } else {
          return edits;
        }
      }();
      const auto ex1 = al_put(ex_m, b, al_list(
        bnd0,
        al_nth(int64_t{1}, r),
        al_nth(int64_t{2}, r),
        al_nth(int64_t{3}, r),
        al_nth(int64_t{4}, r),
        al_nth(int64_t{5}, r)
      ));
      return xa_air_r2t_rpo(
        al_tail(rpo),
        blocks,
        blkidx,
        preds_m,
        inst_tgts,
        def_m,
        plen_m,
        valtbl,
        ex1,
        al_nth(int64_t{6}, r),
        al_nth(int64_t{7}, r),
        ed1,
        al_or(chg, [&]() -> AlVal { return bchg; })
      );
    }
  }
}

/// General-purpose typed-vector / counted-loop AIR-L cleanup: `(x + 8*k) >> 3` folding into `l.loadx`/`l.storex`
/// displacements, `(l.shl narrow 3)` vs `tag0` compare untagging, and redundant width-mask/ext-of-trunc elimination.
[[nodiscard]] AlVal xa_air_opt_r2_tvec_clean_fn(auto fn) {
  if ((!al_truthy(xa_air_opt_loop_enabled_p(fn))) ||
    al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "ffi-export"))) {
    return fn;
  } else {
    const auto blocks = xa_air_fn_blocks(fn);
    const auto nb = al_len(blocks);
    if (nb == int64_t{0}) {
      return fn;
    } else {
      const auto blkidx = xa_air_fn_blkidx(fn);
      const auto valtbl = xa_air_fn_valtbl(fn);
      const auto pri = al_if((nb == int64_t{1}), [&]() { return al_list(AlMap{}, al_list(int64_t{0}), al_put(AlMap{}, int64_t{0}, int64_t{0})); }, [&]() { return xa_air_opt_blks_pri(blocks, blkidx); });
      const auto ps = xa_air_r2t_prescan(blocks, int64_t{0}, nb, valtbl, AlMap{}, AlMap{});
      const auto inst_tgts = xa_air_dbp_inst_tgts_blks(blocks, int64_t{0}, nb, AlMap{});
      const auto r = xa_air_r2t_rpo(
        al_nth(int64_t{1}, pri),
        blocks,
        blkidx,
        al_nth(int64_t{0}, pri),
        inst_tgts,
        al_head(ps),
        al_tail(ps),
        valtbl,
        AlMap{},
        AlMap{},
        int64_t{0},
        AlMap{},
        nullptr
      );
      if (!(al_truthy(al_nth(int64_t{2}, r)))) {
        return fn;
      } else {
        const auto sm = al_nth(int64_t{1}, r);
        if ((al_len(sm) > int64_t{0}) && (!(al_truthy(xa_air_r2u_facts_clean_p(fn, blocks, sm))))) {
          return fn;
        } else {
          const auto b0 = xa_air_opt_h_merge_blks(blocks, int64_t{0}, nb, al_nth(int64_t{0}, r), nullptr);
          const auto b1 = al_if((al_len(sm) == int64_t{0}), [&]() { return b0; }, [&]() { return xa_air_opt_apply_subst_blks(b0, int64_t{0}, nb, sm, nullptr); });
          return xa_air_opt_dce_fn(xa_air_opt_rebuild_fn_bi(fn, b1, blkidx));
        }
      }
    }
  }
}

/// Build a valid verified AIR-L 2-load window fixture whose `b3` has a backedge from `b4` (`lh-attr` toggles `loop-header`).
// local
[[nodiscard]] AlVal xa_air_opt_r2_st_l2_src(std::string lh_attr) {
  return al_cat("(air-module r2_l2_back\n", "  (func l2_back ((m val ((kind u8-vec))) (x i64) (lim i64)) -> (i64) (attrs (effects read trap div noreturn) loop-opt)\n", "    (block entry ((m val ((kind u8-vec))) (x i64) (lim i64))\n", "      (= (ln i64) (l.load (type i64) m (i 3)))\n", "      (= (c1 b1) (l.ult x ln)) (br c1 (b2 x) (trapb)))\n", "    (block b2 ((p1 i64))\n", "      (= (ld1 i8) (l.loadx (type i8) m p1 (i 1) (i 11)))\n", "      (= (ex1 i64) (l.zext (type i64) ld1))\n", "      (= (x2 i64) (l.add x (i 1))) (= (c2 b1) (l.ult x2 ln)) (br c2 (b3 x2) (trapb)))\n", "    (block b3 ((p2 i64)) ", lh_attr, "\n", "      (= (ld2 i8) (l.loadx (type i8) m p2 (i 1) (i 11)))\n", "      (= (ex2 i64) (l.zext (type i64) ld2))\n", "      (= (sum i64) (l.add ex1 ex2)) (= (done b1) (l.ge sum lim)) (br done (exit sum) (b4)))\n", "    (block b4 () (= (nx i64) (l.and ex2 (i 7))) (jump (b3 nx)))\n", "    (block exit ((res i64)) (ret res))\n", "    (block trapb () (attrs cold) (trap (sym bounds)))))\n");
}

/// Check that `xa-air-opt-r1-load2-win-fn` rejects a `b3` with a backedge and keeps `xa-air-verify-mod` clean.
// local
[[nodiscard]] AlVal xa_air_opt_r2_st_l2_ok_p(std::string lh_attr) {
  const auto p = xa_air_parse_str(xa_air_opt_r2_st_l2_src(lh_attr));
  const auto m0 = al_if(al_truthy(xa_air_err_p(p)), [&]() { return nullptr; }, [&]() { return al_tail(p); });
  const auto v0 = al_if(al_is_null(m0), [&]() { return nullptr; }, [&]() { return xa_air_verify_mod(m0); });
  const auto f0 = al_if(al_is_null(m0), [&]() { return nullptr; }, [&]() { return al_head(xa_air_mod_funcs(m0)); });
  const auto f1 = al_if(al_is_null(f0), [&]() { return nullptr; }, [&]() { return xa_air_opt_r1_load2_win_fn(f0); });
  const auto v1 = al_if(al_is_null(f1), [&]() { return nullptr; }, [&]() { return xa_air_verify_mod(xa_air_mk_mod("r2_l2_back", nullptr, al_list(f1), nullptr)); });
  return ((!al_is_null(v0)) &&
    (!al_is_null(al_head(v0))) &&
    (!al_is_null(v1)) &&
    (!al_is_null(al_head(v1))) &&
    (al_len(xa_air_fn_blocks(f1)) == al_len(xa_air_fn_blocks(f0))));
}

/// Check that `xa-air-opt-r3-sink-dom-fn` preserves leading `h.refine` pinned-op prefix when sinking into a block.
// local
[[nodiscard]] AlVal xa_air_opt_r2_st_r3sd_ok_p() {
  const auto s = al_cat("(air-module r2_r3sd_pin\n", "  (func sink_pin ((v val) (x i64) (c b1)) -> (i64) (attrs (effects read) loop-opt)\n", "    (block entry ((v val) (x i64) (c b1))\n", "      (= (k i64) (l.add x (i 7))) (br c (hot) (cold)))\n", "    (block hot ()\n", "      (= (vr val) (h.refine v (fact (kind vec))))\n", "      (= (ln i64) (l.load (type i64) vr (i 3)))\n", "      (= (res i64) (l.add ln k)) (ret res))\n", "    (block cold () (ret (i 0)))))\n");
  const auto p = xa_air_parse_str(s);
  const auto m0 = al_if(al_truthy(xa_air_err_p(p)), [&]() { return nullptr; }, [&]() { return al_tail(p); });
  const auto v0 = al_if(al_is_null(m0), [&]() { return nullptr; }, [&]() { return xa_air_verify_mod(m0); });
  const auto f0 = al_if(al_is_null(m0), [&]() { return nullptr; }, [&]() { return al_head(xa_air_mod_funcs(m0)); });
  const auto f1 = al_if(al_is_null(f0), [&]() { return nullptr; }, [&]() { return xa_air_opt_r3_sink_dom_fn(f0); });
  const auto v1 = al_if(al_is_null(f1), [&]() { return nullptr; }, [&]() { return xa_air_verify_mod(xa_air_mk_mod("r2_r3sd_pin", nullptr, al_list(f1), nullptr)); });
  return ((!al_is_null(v0)) &&
    (!al_is_null(al_head(v0))) &&
    (!al_is_null(v1)) &&
    (!al_is_null(al_head(v1))));
}

/// Soundness regressions: (1) SROA `l.shr` by 60/61/63 on non-negative fixnums folds to 0 without 61-bit wrap or div-by-zero,
/// (2) R1-H `load2-win` rejects loop-header/backedge `B3` blocks so `B2` dominance of `nb3` stays intact, and
/// (3) R3-W1B `sink-dom` inserts sunk defs after leading `h.refine` pinned ops instead of breaking the pinned prefix.
[[nodiscard]] AlVal xa_air_opt_r2_selftest() {
  const auto sroa_u_ok = ((xa_air_sroa_pow2(int64_t{59}, int64_t{1}) == int64_t{576460752303423488LL}) &&
    (xa_air_sroa_pow2(int64_t{60}, int64_t{1}) == int64_t{1152921504606846976LL}) &&
    (xa_air_sroa_pow2(int64_t{61}, int64_t{1}) == int64_t{2305843009213693952LL}) &&
    al_equal(xa_air_sroa_fold_i64(
      "l.shr",
      sexp(
        sexp(al_sym("imm-i"), int64_t{1152921504606846975LL}),
        sexp(al_sym("imm-i"), int64_t{59})
      ),
      AlMap{}
    ), int64_t{1}) &&
    al_equal(xa_air_sroa_fold_i64(
      "l.shr",
      sexp(sexp(al_sym("imm-i"), int64_t{104}), sexp(al_sym("imm-i"), int64_t{60})),
      AlMap{}
    ), int64_t{0}) &&
    al_equal(xa_air_sroa_fold_i64(
      "l.shr",
      sexp(
        sexp(al_sym("imm-i"), int64_t{1152921504606846975LL}),
        sexp(al_sym("imm-i"), int64_t{60})
      ),
      AlMap{}
    ), int64_t{0}) &&
    al_equal(xa_air_sroa_fold_i64(
      "l.shr",
      sexp(
        sexp(al_sym("imm-i"), int64_t{1152921504606846975LL}),
        sexp(al_sym("imm-i"), int64_t{61})
      ),
      AlMap{}
    ), int64_t{0}) &&
    al_equal(xa_air_sroa_fold_i64(
      "l.shr",
      sexp(
        sexp(al_sym("imm-i"), int64_t{1152921504606846975LL}),
        sexp(al_sym("imm-i"), int64_t{63})
      ),
      AlMap{}
    ), int64_t{0}));
  const auto s_sr = al_cat("(air-module r2_sroa_shr\n", "  (func sroa_shr61 ((x val)) -> (i64) (attrs (effects read alloc) loop-opt)\n", "    (block entry ((x val))\n", "      (= (v val) (h.vec.new x))\n", "      (= (hdr i64) (l.load (type i64) v (i -5)))\n", "      (= (q60 i64) (l.shr hdr (i 60))) (= (q61 i64) (l.shr hdr (i 61)))\n", "      (= (c0 b1) (l.eq q60 (i 0))) (br c0 (ok) (bad)))\n", "    (block ok () (ret q61))\n", "    (block bad () (ret (i 99)))))\n");
  const auto p_sr = xa_air_parse_str(s_sr);
  const auto m_sr = al_if(al_truthy(xa_air_err_p(p_sr)), [&]() { return nullptr; }, [&]() { return al_tail(p_sr); });
  const auto f_sr = al_if(al_is_null(m_sr), [&]() { return nullptr; }, [&]() { return xa_air_opt_sroa_fn(al_head(xa_air_mod_funcs(m_sr))); });
  const auto v_sr = al_if(al_is_null(f_sr), [&]() { return nullptr; }, [&]() { return xa_air_verify_mod(xa_air_mk_mod("r2_sroa_shr", nullptr, al_list(f_sr), nullptr)); });
  const auto sroa_ok = al_and(
    sroa_u_ok,
    [&]() -> AlVal {
      return ((!al_is_null(v_sr)) && (!al_is_null(al_head(v_sr))));
    }
  );
  const auto l2_lh_ok = xa_air_opt_r2_st_l2_ok_p("(attrs loop-header)");
  const auto l2_be_ok = xa_air_opt_r2_st_l2_ok_p("");
  const auto sd_pin_ok = xa_air_opt_r2_st_r3sd_ok_p();
  return xa_air_opt_licm_st_fails(
    al_list(
      xa_air_opt_licm_st_check(sroa_ok, "sroa-shr60-shr61-no-wrap-div0"),
      xa_air_opt_licm_st_check(l2_lh_ok, "r1-l2-reject-loop-header-b3"),
      xa_air_opt_licm_st_check(l2_be_ok, "r1-l2-reject-unmarked-backedge-b3"),
      xa_air_opt_licm_st_check(sd_pin_ok, "r3-sink-dom-after-pinned-refine")
    ),
    nullptr
  );
}

/// Self-test guards for R2 typed-vec trunc width check and R3 dom-NCA sinking past pinned `h.refine` prefixes.
[[nodiscard]] AlVal xa_air_opt_r2_st_guards_p() {
  const auto s1 = "(air-module r2_trm (func f ((x i8)) -> (i64) (attrs loop-opt) (block entry ((x i8)) (= (a i32) (l.zext (type i32) x)) (= (b i8) (l.trunc (type i8) a)) (= (c i64) (l.zext (type i64) b)) (ret c))))";
  const auto p1 = xa_air_parse_str(s1);
  const auto f1 = al_if(al_truthy(xa_air_err_p(p1)), [&]() { return nullptr; }, [&]() { return xa_air_opt_r2_tvec_clean_fn(al_head(xa_air_mod_funcs(al_tail(p1)))); });
  const auto v1 = al_if(al_is_null(f1), [&]() { return nullptr; }, [&]() { return xa_air_verify_mod(xa_air_mk_mod("r2_trm", nullptr, al_list(f1), nullptr)); });
  const auto s2 = al_cat("(air-module r3_ref (func f ((c b1) (p val) (k i64)) -> (i64) (attrs loop-opt) ", "(block entry ((c b1) (p val) (k i64)) (= (s i64) (l.select c (i 8) (i 0))) (= (g b1) (l.eq k (i 0))) (br g t_blk f_blk)) ", "(block t_blk () (= (pr val) (h.refine p (fact fix))) (= (pb i64) (l.val.bits pr)) (= (r i64) (l.add pb s)) (ret r)) ", "(block f_blk () (ret (i 0)))))");
  const auto p2 = xa_air_parse_str(s2);
  const auto f2 = al_if(al_truthy(xa_air_err_p(p2)), [&]() { return nullptr; }, [&]() { return xa_air_opt_r3_sink_dom_fn(al_head(xa_air_mod_funcs(al_tail(p2)))); });
  const auto v2 = al_if(al_is_null(f2), [&]() { return nullptr; }, [&]() { return xa_air_verify_mod(xa_air_mk_mod("r3_ref", nullptr, al_list(f2), nullptr)); });
  return ((!al_is_null(v1)) &&
    (!al_is_null(al_head(v1))) &&
    (!al_is_null(v2)) &&
    (!al_is_null(al_head(v2))));
}

/// If `av` is defined by `(l.fix.word (var w))` in a block dominating `b`, return `w`, else nil.
[[nodiscard]] AlVal xa_air_uiv2_fixword_src(auto av, int64_t b, auto valtbl, auto blocks, auto idom) {
  const auto st = xa_air_opt_licm_site(av, valtbl, blocks);
  if (al_is_null(st) ||
    al_is_null(al_nth(int64_t{1}, st)) ||
    (!(al_truthy(xa_air_v_dom_p(al_nth(int64_t{0}, st), b, idom))))) {
    return nullptr;
  } else {
    const auto ins = al_nth(int64_t{1}, st);
    const auto as = xa_air_inst_args(ins);
    if (al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(ins)), "l.fix.word") &&
      al_is_pair(as) &&
      al_is_null(al_tail(as)) &&
      al_eq(xa_air_v_op_tag(al_head(as)), al_sym("var"))) {
      return xa_air_v_op_arg1(al_head(as));
    } else {
      return nullptr;
    }
  }
}

/// Find an existing `(= (dn i64) (l.sar (var bn) (i 3)))` in instruction vector `iv[i..n)`, else nil.
[[nodiscard]] AlVal xa_air_uiv2_find_sar3(std::vector<AlVal> iv, int64_t i, int64_t n, auto bn) {
  if (i >= n) {
    return nullptr;
  } else {
    const auto ins = al_vec_ref(iv, i);
    const auto as = xa_air_inst_args(ins);
    const auto ds = xa_air_inst_dsts(ins);
    if (al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(ins)), "l.sar") &&
      al_is_pair(ds) &&
      al_is_pair(as) &&
      al_is_pair(al_tail(as)) &&
      al_eq(xa_air_v_op_tag(al_head(as)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_head(as)), bn) &&
      al_eq(xa_air_v_op_tag(al_head(al_tail(as))), al_sym("imm-i")) &&
      al_equal(xa_air_v_op_arg1(al_head(al_tail(as))), int64_t{3})) {
      return xa_air_v_dst_name(al_head(ds));
    } else {
      return xa_air_uiv2_find_sar3(iv, al_fx_add(i, int64_t{1}), n, bn);
    }
  }
}


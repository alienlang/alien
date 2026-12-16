// [Alien pure view (cpp) | 76 fns, 0 structs | 0 effectful]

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
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline bool al_string_eq_at(const std::string& s, int64_t pos, const std::string& pat) {
  if (pos < 0 || static_cast<std::size_t>(pos) + pat.size() > s.size()) return false;
  return s.compare(static_cast<std::size_t>(pos), pat.size(), pat) == 0;
}

[[nodiscard]] AlVal xa_be_x64_load_extra_params_loop(auto extras, auto fr, auto st);
[[nodiscard]] AlVal xa_be_x64_wrap_reg_width(auto reg, auto wty, auto signed_p, auto st);
[[nodiscard]] AlVal xa_be_x64_sib_regs_ok_p(auto bg, auto ig);
[[nodiscard]] AlVal xa_be_x64_pack_nil_runs(auto ir);
[[nodiscard]] AlVal xa_be_x64_zero_arg_trap_p(auto tgt);

/// Emit prologue + entry parameter setup
/// Push `cnt` tagged-nil (7) qwords in a counted prologue to zero-initialize GC spill/staging slots.
[[nodiscard]] AlVal xa_be_x64_push_nil_slots(auto cnt, auto st) {
  if (cnt <= int64_t{0}) {
    return st;
  } else {
    return xa_be_x64_push_nil_slots(
      al_fx_sub(cnt, int64_t{1}),
      xa_be_x64_emit(al_list(int64_t{20}, int64_t{7}), st)
    );
  }
}

/// Push callee-saved root GPRs directly into the counted GC frame area so GC scans and updates them.
[[nodiscard]] AlVal xa_be_x64_push_roots(auto regs, auto st) {
  if (al_is_null(regs)) {
    return st;
  } else {
    return xa_be_x64_push_roots(
      al_tail(regs),
      xa_be_x64_emit(al_list(int64_t{18}, xa_be_x64_gpr_id(al_head(regs))), st)
    );
  }
}

/// Save callee-saved GPRs to their raw rbp-relative slots in uncounted (non-GC) frames.
[[nodiscard]] AlVal xa_be_x64_save_raw_roots(auto pairs, auto st) {
  if (al_is_null(pairs)) {
    return st;
  } else {
    const auto p = al_head(pairs);
    const auto rid = xa_be_x64_gpr_id(al_head(p));
    const auto off = al_tail(p);
    return xa_be_x64_save_raw_roots(
      al_tail(pairs),
      xa_be_x64_emit(al_list(int64_t{3}, int64_t{5}, off, rid), st)
    );
  }
}

/// Reload callee-saved root GPRs from the counted GC slots [rbp - 16 - 8*idx] during epilogue or catch entry.
[[nodiscard]] AlVal xa_be_x64_restore_roots_counted(auto regs, auto idx, auto st) {
  if (al_is_null(regs)) {
    return st;
  } else {
    const auto rid = xa_be_x64_gpr_id(al_head(regs));
    const auto off = xa_be_x64_gc_slot_off(idx);
    return xa_be_x64_restore_roots_counted(
      al_tail(regs),
      al_fx_add(idx, int64_t{1}),
      xa_be_x64_emit(al_list(int64_t{2}, rid, int64_t{5}, off), st)
    );
  }
}

/// Reload callee-saved GPRs from their raw rbp-relative save slots in uncounted epilogues.
[[nodiscard]] AlVal xa_be_x64_restore_roots_raw(auto pairs, auto st) {
  if (al_is_null(pairs)) {
    return st;
  } else {
    const auto p = al_head(pairs);
    const auto rid = xa_be_x64_gpr_id(al_head(p));
    const auto off = al_tail(p);
    return xa_be_x64_restore_roots_raw(
      al_tail(pairs),
      xa_be_x64_emit(al_list(int64_t{2}, rid, int64_t{5}, off), st)
    );
  }
}

/// When (prof-fid N) is set, increment call counter xpc_N_c and record entry RDTSC into the frame.
[[nodiscard]] AlVal xa_be_x64_emit_prof_entry(auto fr, auto st) {
  const auto fid = xa_be_x64_fr_prof_fid(fr);
  if (al_is_null(fid)) {
    return st;
  } else {
    const auto clbl = al_cat("xpc_", al_str(fid), "_c");
    const auto poff = xa_be_x64_fr_prof_off(fr);
    [[maybe_unused]] const auto _x_th_1 = st;
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{16}, int64_t{11}, clbl), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(al_list(int64_t{11}, int64_t{11}, int64_t{1}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_be_x64_emit(al_list(int64_t{17}, clbl, int64_t{11}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = xa_be_x64_emit(al_list(int64_t{18}, int64_t{2}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = xa_be_x64_emit(al_list(int64_t{18}, int64_t{0}), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = xa_be_x64_emit(al_list(int64_t{68}), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = xa_be_x64_emit(al_list(int64_t{34}, int64_t{2}, int64_t{32}), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = xa_be_x64_emit(al_list(int64_t{25}, int64_t{0}, int64_t{2}), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = xa_be_x64_emit(al_list(int64_t{3}, int64_t{5}, poff, int64_t{0}), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = xa_be_x64_emit(al_list(int64_t{19}, int64_t{0}), _x_th_10);
    return xa_be_x64_emit(al_list(int64_t{19}, int64_t{2}), _x_th_11);
  }
}

/// When (prof-fid N) is set, add elapsed RDTSC cycles since entry into accumulator xpc_N_t.
[[nodiscard]] AlVal xa_be_x64_emit_prof_exit(auto fr, auto st) {
  const auto fid = xa_be_x64_fr_prof_fid(fr);
  if (al_is_null(fid)) {
    return st;
  } else {
    const auto tlbl = al_cat("xpc_", al_str(fid), "_t");
    const auto poff = xa_be_x64_fr_prof_off(fr);
    [[maybe_unused]] const auto _x_th_1 = st;
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{18}, int64_t{2}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(al_list(int64_t{18}, int64_t{0}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_be_x64_emit(al_list(int64_t{68}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = xa_be_x64_emit(al_list(int64_t{34}, int64_t{2}, int64_t{32}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = xa_be_x64_emit(al_list(int64_t{25}, int64_t{0}, int64_t{2}), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = xa_be_x64_emit(al_list(int64_t{2}, int64_t{11}, int64_t{5}, poff), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = xa_be_x64_emit(al_list(int64_t{24}, int64_t{0}, int64_t{11}), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = xa_be_x64_emit(al_list(int64_t{16}, int64_t{11}, tlbl), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = xa_be_x64_emit(al_list(int64_t{23}, int64_t{11}, int64_t{0}), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = xa_be_x64_emit(al_list(int64_t{17}, tlbl, int64_t{11}), _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = xa_be_x64_emit(al_list(int64_t{19}, int64_t{0}), _x_th_11);
    return xa_be_x64_emit(al_list(int64_t{19}, int64_t{2}), _x_th_12);
  }
}

/// Flatten string/symbol/list entry alias specifications into a list of assembly label names.
[[nodiscard]] AlVal xa_be_x64_collect_entry_names(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return acc;
  } else {
    const auto x = al_head(xs);
    if (al_is_str(x)) {
      return xa_be_x64_collect_entry_names(al_tail(xs), al_cons(x, acc));
    } else if (al_is_sym(x)) {
      return xa_be_x64_collect_entry_names(al_tail(xs), al_cons(al_str(x), acc));
    } else if (al_is_pair(x)) {
      if (al_truthy(xa_air_proper_list_p(x))) {
        return xa_be_x64_collect_entry_names(xa_append_fast(x, al_tail(xs)), acc);
      } else {
        return xa_be_x64_collect_entry_names(al_tail(xs), acc);
      }
    } else {
      return xa_be_x64_collect_entry_names(al_tail(xs), acc);
    }
  }
}

/// Extract additional public entry labels declared via (entry ...) function attributes.
[[nodiscard]] AlVal xa_be_x64_fn_entry_aliases(auto attrs, auto acc) {
  if (al_is_null(attrs)) {
    return al_reverse(acc);
  } else {
    const auto it = al_head(attrs);
    if (al_is_pair(it) && al_equal(al_str(al_head(it)), "entry") && al_is_pair(al_tail(it))) {
      return xa_be_x64_fn_entry_aliases(
        al_tail(attrs),
        xa_be_x64_collect_entry_names(al_tail(it), acc)
      );
    } else {
      return xa_be_x64_fn_entry_aliases(al_tail(attrs), acc);
    }
  }
}

/// Emit label definitions for all extra function entry aliases at the function's start address.
[[nodiscard]] AlVal xa_be_x64_emit_entry_aliases(auto aliases, auto st) {
  if (al_is_null(aliases)) {
    return st;
  } else {
    return xa_be_x64_emit_entry_aliases(
      al_tail(aliases),
      xa_be_x64_emit(al_list(int64_t{0}, al_head(aliases)), st)
    );
  }
}

/// Emit the sandbox fuel tick: decrement the gs:[328] budget through r11 and `jl rt_sandbox_fuel_err` once it goes
/// negative (direct jump: only valid where rsp == 8 mod 16, i.e. a function entry or a frameless body).
[[nodiscard]] AlVal xa_be_x64_emit_sb_fuel(auto st) {
  [[maybe_unused]] const auto _x_th_1 = st;
  [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{70}, int64_t{11}, int64_t{328}), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(al_list(int64_t{12}, int64_t{11}, int64_t{1}), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_be_x64_emit(al_list(int64_t{71}, int64_t{328}, int64_t{11}), _x_th_3);
  return xa_be_x64_emit(al_list(int64_t{5}, "l", "rt_sandbox_fuel_err"), _x_th_4);
}

/// Loop-header sandbox fuel tick: frameless functions keep rsp == 8 (mod 16) so the direct `jl` matches the callee
/// ABI; framed bodies sit at rsp == 0 (mod 16), so branch to a cold stub that CALLs rt_sandbox_fuel_err instead.
[[nodiscard]] AlVal xa_be_x64_emit_sb_fuel_loop(auto frameless_p, auto st) {
  if (al_truthy(frameless_p)) {
    return xa_be_x64_emit_sb_fuel(st);
  } else {
    const auto lr = xa_be_x64_new_lbl(".Lsbf_", st);
    const auto lsbf = al_head(lr);
    [[maybe_unused]] const auto _x_th_1 = al_tail(lr);
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{70}, int64_t{11}, int64_t{328}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(al_list(int64_t{12}, int64_t{11}, int64_t{1}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_be_x64_emit(al_list(int64_t{71}, int64_t{328}, int64_t{11}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = xa_be_x64_emit(al_list(int64_t{5}, "l", lsbf), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = xa_be_x64_emit_cold(al_list(int64_t{0}, lsbf), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = xa_be_x64_emit_cold(al_list(int64_t{9}, "rt_sandbox_fuel_err"), _x_th_6);
    return xa_be_x64_emit_cold(al_list(int64_t{75}), _x_th_7);
  }
}

/// Emit the `gs:[504]` entry stack guard; frames larger than 4 KiB add `frame-bytes` to the limit
/// with unsigned-wrap trapping so a large `sub rsp` cannot jump into or past a guard page.
[[nodiscard]] AlVal xa_be_x64_emit_stack_guard(auto frame_bytes, auto st) {
  if (frame_bytes <= int64_t{4096}) {
    [[maybe_unused]] const auto _x_th_1 = st;
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{70}, int64_t{11}, int64_t{504}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(al_list(int64_t{22}, int64_t{4}, int64_t{11}), _x_th_2);
    return xa_be_x64_emit(al_list(int64_t{5}, "be", "rt_sb_stack_err"), _x_th_3);
  } else if (al_truthy(xa_be_x64_i32_fits(frame_bytes))) {
    const auto lr = xa_be_x64_new_lbl(".Lsg_", st);
    const auto lok = al_head(lr);
    [[maybe_unused]] const auto _x_th_1 = al_tail(lr);
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{70}, int64_t{11}, int64_t{504}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(al_list(int64_t{28}, int64_t{11}, int64_t{11}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_be_x64_emit(al_list(int64_t{5}, "e", lok), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = xa_be_x64_emit(al_list(int64_t{11}, int64_t{11}, frame_bytes), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = xa_be_x64_emit(al_list(int64_t{5}, "b", "rt_sb_stack_err"), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = xa_be_x64_emit(al_list(int64_t{22}, int64_t{4}, int64_t{11}), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = xa_be_x64_emit(al_list(int64_t{5}, "be", "rt_sb_stack_err"), _x_th_7);
    return xa_be_x64_emit(al_list(int64_t{0}, lok), _x_th_8);
  } else {
    const auto lr = xa_be_x64_new_lbl(".Lsg_", st);
    const auto lok = al_head(lr);
    [[maybe_unused]] const auto _x_th_1 = al_tail(lr);
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{70}, int64_t{11}, int64_t{504}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(al_list(int64_t{28}, int64_t{11}, int64_t{11}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_be_x64_emit(al_list(int64_t{5}, "e", lok), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = xa_be_x64_emit(al_list(int64_t{7}, "rt_sb_stack_err"), _x_th_4);
    return xa_be_x64_emit(al_list(int64_t{0}, lok), _x_th_5);
  }
}

/// Emit the function entry label(s), gs:[504] stack overflow guard (unless noguard), the sandbox frame-size cap and
/// fuel tick (sandbox JIT units), counted/uncounted/frameless frame setup, callee-root saves, and optional profiler hook.
/// A counted frame whose GC slot count the GC walkers could not scan fails the compile (`xa-frame-slots-check`).
[[nodiscard]] AlVal xa_be_x64_emit_prologue_opts(auto fn_lbl, auto aliases, auto noguard_p, auto fr, auto st) {
  const auto counted_p = xa_be_x64_fr_counted_p(fr);
  const auto frameless_p = xa_be_x64_fr_frameless_p(fr);
  const auto n_tot = xa_be_x64_fr_n_tot(fr);
  const auto saved_roots = xa_be_x64_fr_saved_roots(fr);
  const auto k_roots = xa_list_len(saved_roots);
  const auto raw_sub = xa_be_x64_fr_raw_sub(fr);
  const auto tot_bytes = xa_be_x64_fr_tot_bytes(fr);
  const auto sb_p = al_and(
    (!al_truthy(noguard_p)),
    [&]() -> AlVal {
      return xa_cmod_sandbox_p(al_nth(int64_t{2}, st));
    }
  );
  [[maybe_unused]] const auto _sb_fchk = [&]() -> AlVal {
    if (al_truthy(sb_p) && (tot_bytes > int64_t{32768})) {
      throw std::runtime_error(al_str("Sandbox frame size limit exceeded"));
    } else {
      return true;
    }
  }();
  [[maybe_unused]] const auto _gc_fchk = al_if(al_truthy(counted_p), [&]() { return xa_frame_slots_check(n_tot); }, [&]() { return int64_t{0}; });
  const auto st0 = xa_be_x64_emit_entry_aliases(aliases, xa_be_x64_emit(al_list(int64_t{0}, fn_lbl), st));
  const auto st1a = [&]() -> AlVal {
    if (al_truthy(noguard_p)) {
      return st0;
    } else {
      return xa_be_x64_emit_stack_guard(
        al_if(al_truthy(frameless_p), [&]() { return int64_t{0}; }, [&]() { return al_fx_add(tot_bytes, int64_t{16}); }),
        st0
      );
    }
  }();
  const auto st1 = al_if(al_truthy(sb_p), [&]() { return xa_be_x64_emit_sb_fuel(st1a); }, [&]() { return st1a; });
  if (al_truthy(frameless_p)) {
    return st1;
  } else if (al_truthy(counted_p)) {
    const auto st2 = [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = st1;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{18}, int64_t{5}), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(al_list(int64_t{1}, int64_t{5}, int64_t{4}), _x_th_2);
      return xa_be_x64_emit(al_list(int64_t{20}, n_tot), _x_th_3);
    }();
    const auto st3 = xa_be_x64_push_roots(saved_roots, st2);
    const auto st4 = xa_be_x64_push_nil_slots(al_fx_sub(n_tot, k_roots), st3);
    const auto st5 = al_if((raw_sub > int64_t{0}), [&]() { return xa_be_x64_emit(al_list(int64_t{12}, int64_t{4}, raw_sub), st4); }, [&]() { return st4; });
    return xa_be_x64_emit_prof_entry(fr, st5);
  } else {
    const auto sraw = xa_be_x64_fr_saved_raw_offs(fr);
    const auto st2 = [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = st1;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{18}, int64_t{5}), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(al_list(int64_t{1}, int64_t{5}, int64_t{4}), _x_th_2);
      return xa_be_x64_emit(al_list(int64_t{20}, xa_be_x64_nhr_hdr_tag(sraw)), _x_th_3);
    }();
    [[maybe_unused]] const auto _x_th_1 = al_if((raw_sub > int64_t{0}), [&]() { return xa_be_x64_emit(al_list(int64_t{12}, int64_t{4}, raw_sub), st2); }, [&]() { return st2; });
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_save_raw_roots(sraw, _x_th_1);
    return xa_be_x64_emit_prof_entry(fr, _x_th_2);
  }
}

/// Restore callee-saved roots and tear down the rbp/rsp stack frame (no-op for frameless leaves).
[[nodiscard]] AlVal xa_be_x64_emit_epilogue(auto fr, auto st) {
  if (al_truthy(xa_be_x64_fr_frameless_p(fr))) {
    return st;
  } else if (al_truthy(xa_be_x64_fr_counted_p(fr))) {
    [[maybe_unused]] const auto _x_th_1 = st;
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_restore_roots_counted(xa_be_x64_fr_saved_roots(fr), int64_t{0}, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(al_list(int64_t{1}, int64_t{4}, int64_t{5}), _x_th_2);
    return xa_be_x64_emit(al_list(int64_t{19}, int64_t{5}), _x_th_3);
  } else {
    [[maybe_unused]] const auto _x_th_1 = st;
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_restore_roots_raw(xa_be_x64_fr_saved_raw_offs(fr), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(al_list(int64_t{1}, int64_t{4}, int64_t{5}), _x_th_2);
    return xa_be_x64_emit(al_list(int64_t{19}, int64_t{5}), _x_th_3);
  }
}

/// Build a fast lookup set of vreg ids whose RA live interval has a valid start position.
[[nodiscard]] AlVal xa_be_x64_live_vids_map(auto ivs, auto m) {
  if (al_is_null(ivs)) {
    return m;
  } else {
    const auto iv = al_head(ivs);
    const auto s = xa_air_ra_iv_start(iv);
    return xa_be_x64_live_vids_map(
      al_tail(ivs),
      al_if((s >= int64_t{0}), [&]() { return al_put(m, xa_air_ra_iv_vid(iv), true); }, [&]() { return m; })
    );
  }
}

/// Largest vreg id a dense live-set bit table covers: 4000 slots (32000 bytes) stay below the 32 KiB young-generation
/// object limit and bound the whole-vector copy each `i64-vec-set` makes in the Stage-0 VM.
[[nodiscard]] int64_t xa_be_x64_live_vids_cap() {
  return int64_t{4000};
}

/// Sets slot `vid` of an `nv`-slot dense live-set bit table for every interval with a valid start position, or nil
/// for an interval whose vreg id falls outside the table (RA leaves ids equal to their vreg index except on its
/// restart path), which sends the caller back to the hash set.
// local
// !unique: v: !i64-vec
[[nodiscard]] AlVal xa_be_x64_live_vids_fill(auto ivs, std::vector<int64_t> v, int64_t nv) {
  if (al_is_null(ivs)) {
    return v;
  } else {
    const auto iv = al_head(ivs);
    const auto s = xa_air_ra_iv_start(iv);
    const auto vid = xa_air_ra_iv_vid(iv);
    if (s < int64_t{0}) {
      return xa_be_x64_live_vids_fill(al_tail(ivs), v, nv);
    } else if (al_is_int(vid) && (vid >= int64_t{0}) && (vid < nv)) {
      return xa_be_x64_live_vids_fill(al_tail(ivs), al_vec_set(v, vid, int64_t{1}), nv);
    } else {
      return nullptr;
    }
  }
}

/// Live-vreg set of an RA interval list over `nv` vregs as a dense bit table, falling back to the hash set past the
/// dense cap or for an out-of-range id. Read it only through xa-be-x64-live-vid-p: a function's hundreds of live
/// vreg ids cost one vector slot each here instead of a hashed map insertion.
[[nodiscard]] AlVal xa_be_x64_live_vids(auto ivs, int64_t nv) {
  if ((nv <= int64_t{0}) || (nv > xa_be_x64_live_vids_cap())) {
    return xa_be_x64_live_vids_map(ivs, AlMap{});
  } else {
    const auto v = xa_be_x64_live_vids_fill(ivs, al_i64_vec_make(nv, int64_t{0}), nv);
    if (al_is_null(v)) {
      return xa_be_x64_live_vids_map(ivs, AlMap{});
    } else {
      return v;
    }
  }
}

/// True when vreg id `vid` has a live RA interval in either live-set representation (a nil id is never live).
[[nodiscard]] AlVal xa_be_x64_live_vid_p(auto live_m, auto vid) {
  if (al_is_vec(live_m)) {
    return (al_is_int(vid) &&
      (vid >= int64_t{0}) &&
      (vid < al_len(live_m)) &&
      (al_vec_ref(live_m, vid) == int64_t{1}));
  } else {
    return al_has(live_m, vid);
  }
}

/// Bounds-check an overflow argument slot against the 1024-qword gs:[512..] thread-context buffer.
[[nodiscard]] AlVal xa_be_x64_extra_arg_slot_ok_p(auto eidx, auto rk) {
  const auto nq = (al_eq(rk, al_sym("simd")) ? int64_t{2} : int64_t{1});
  return (al_fx_add(eidx, nq) <= int64_t{1024});
}

/// Split incoming parameters into SysV register parcopy pairs (6 GPR, 8 XMM), gs:[512..]
/// overflow loads (skipping dead parameters), and `has-extra-p` so stale gs:[200] is always cleared.
[[nodiscard]] AlVal xa_be_x64_entry_param_split(auto params, auto gidx, auto fidx, auto eidx, auto loc_map, auto vmap, auto live_m, auto target, auto reg_pairs, auto extras) {
  if (al_is_null(params)) {
    if (eidx > int64_t{1024}) {
      throw std::runtime_error(al_str(al_cat("x64 entry extra-args overflow: max 1024 qwords, got ", al_str(eidx))));
    } else {
      return al_list(al_reverse(reg_pairs), al_reverse(extras), (eidx > int64_t{0}));
    }
  } else {
    const auto p = al_head(params);
    const auto pname = xa_air_v_param_name(p);
    const auto pty = xa_air_v_param_type(p);
    const auto rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(pty));
    const auto fp_or_simd = (al_eq(rk, al_sym("fp")) || al_eq(rk, al_sym("simd")));
    const auto simd_p = al_eq(rk, al_sym("simd"));
    const auto vid0 = xa_air_ra_vmap_get(vmap, pname);
    const auto vid = al_if(al_is_null(vid0), [&]() { return int64_t{-1}; }, [&]() { return vid0; });
    const auto live_p = al_and((vid >= int64_t{0}), [&]() -> AlVal { return xa_be_x64_live_vid_p(live_m, vid); });
    const auto loc_raw = al_if((!al_truthy(live_p)), [&]() { return nullptr; }, [&]() { return al_get(loc_map, vid); });
    const auto loc = al_if(((!al_is_null(loc_raw)) && al_truthy(simd_p) && al_truthy(xa_air_ra_raw_slot_p(loc_raw))), [&]() { return al_list(al_sym("simd-slot"), al_nth(int64_t{1}, loc_raw)); }, [&]() { return loc_raw; });
    const auto targs = xa_air_ra_tgt_args(target);
    const auto tfp = xa_air_ra_tgt_fp(target);
    if (al_truthy(fp_or_simd)) {
      if (al_truthy(xa_air_int_fp_arg_reg_p(nullptr, fidx))) {
        return xa_be_x64_entry_param_split(
          al_tail(params),
          gidx,
          al_fx_add(fidx, int64_t{1}),
          eidx,
          loc_map,
          vmap,
          live_m,
          target,
          al_if(al_is_null(loc), [&]() { return reg_pairs; }, [&]() { return al_cons(al_cons(loc, al_nth(fidx, tfp)), reg_pairs); }),
          extras
        );
      } else {
        const auto next_eidx = al_fx_add(eidx, (al_truthy(simd_p) ? int64_t{2} : int64_t{1}));
        if (!(al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, rk)))) {
          throw std::runtime_error(al_str(al_cat("x64 entry extra-args overflow at slot ", al_str(eidx))));
        } else {
          return xa_be_x64_entry_param_split(
            al_tail(params),
            gidx,
            al_fx_add(fidx, int64_t{1}),
            next_eidx,
            loc_map,
            vmap,
            live_m,
            target,
            reg_pairs,
            al_if(al_is_null(loc), [&]() { return extras; }, [&]() { return al_cons(al_list(eidx, rk, loc), extras); })
          );
        }
      }
    } else if (gidx < int64_t{6}) {
      return xa_be_x64_entry_param_split(
        al_tail(params),
        al_fx_add(gidx, int64_t{1}),
        fidx,
        eidx,
        loc_map,
        vmap,
        live_m,
        target,
        al_if(al_is_null(loc), [&]() { return reg_pairs; }, [&]() { return al_cons(al_cons(loc, al_nth(gidx, targs)), reg_pairs); }),
        extras
      );
    } else {
      if (!(al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, al_sym("gpr"))))) {
        throw std::runtime_error(al_str(al_cat("x64 entry extra-args overflow at slot ", al_str(eidx))));
      } else {
        return xa_be_x64_entry_param_split(
          al_tail(params),
          al_fx_add(gidx, int64_t{1}),
          fidx,
          al_fx_add(eidx, int64_t{1}),
          loc_map,
          vmap,
          live_m,
          target,
          reg_pairs,
          al_if(al_is_null(loc), [&]() { return extras; }, [&]() { return al_cons(al_list(eidx, rk, loc), extras); })
        );
      }
    }
  }
}

/// Load overflow parameters (>6 GPR / >8 XMM) from gs:[512..] and clear gs:[200] extra-argc whenever
/// any overflow slot exists, even if all overflow parameters are dead.
[[nodiscard]] AlVal xa_be_x64_load_extra_params(auto has_extra_p, auto extras, auto fr, auto st) {
  if (!al_truthy(has_extra_p)) {
    return st;
  } else {
    [[maybe_unused]] const auto _x_th_1 = st;
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_extra_params_loop(extras, fr, _x_th_1);
    return xa_be_x64_emit(al_list(int64_t{150}, int64_t{200}, int64_t{0}), _x_th_2);
  }
}

/// Emit per-slot loads from the thread-context extra-args buffer into allocated GPR/XMM/stack locations.
[[nodiscard]] AlVal xa_be_x64_load_extra_params_loop(auto extras, auto fr, auto st) {
  if (al_is_null(extras)) {
    return st;
  } else {
    const auto it = al_head(extras);
    const auto eidx = al_nth(int64_t{0}, it);
    const auto rk = al_nth(int64_t{1}, it);
    [[maybe_unused]] const auto _chk = [&]() -> AlVal {
      if (al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, rk))) {
        return nullptr;
      } else {
        throw std::runtime_error(al_str(al_cat("x64 callee extra-args overflow at slot ", al_str(eidx))));
      }
    }();
    const auto xloc = xa_be_x64_resolve_loc_typed(al_nth(int64_t{2}, it), al_eq(rk, al_sym("simd")), fr);
    const auto off = al_fx_add(int64_t{512}, al_fx_mul(int64_t{8}, eidx));
    const auto st1 = [&]() -> AlVal {
      if (al_eq(rk, al_sym("simd"))) {
        if (al_eq(al_head(xloc), al_sym("xmm"))) {
          [[maybe_unused]] const auto _x_th_1 = st;
          [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{70}, int64_t{11}, int64_t{0}), _x_th_1);
          return xa_be_x64_emit(al_list(int64_t{97}, al_tail(xloc), int64_t{11}, off), _x_th_2);
        } else {
          const auto tx = xa_be_x64_pick_xmm_temp(fr, nullptr);
          const auto tmp0 = xa_be_x64_fr_tmp0(fr);
          [[maybe_unused]] const auto _x_th_1 = st;
          [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{98}, int64_t{5}, tmp0, tx), _x_th_1);
          [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(al_list(int64_t{70}, int64_t{11}, int64_t{0}), _x_th_2);
          [[maybe_unused]] const auto _x_th_4 = xa_be_x64_emit(al_list(int64_t{97}, tx, int64_t{11}, off), _x_th_3);
          [[maybe_unused]] const auto _x_th_5 = xa_be_x64_store_xmm(xloc, tx, fr, _x_th_4);
          return xa_be_x64_emit(al_list(int64_t{97}, tx, int64_t{5}, tmp0), _x_th_5);
        }
      } else if (al_eq(rk, al_sym("fp"))) {
        if (al_eq(al_head(xloc), al_sym("xmm"))) {
          [[maybe_unused]] const auto _x_th_1 = st;
          [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{70}, int64_t{11}, off), _x_th_1);
          return xa_be_x64_emit(al_list(int64_t{79}, al_tail(xloc), int64_t{11}), _x_th_2);
        } else {
          [[maybe_unused]] const auto _x_th_1 = st;
          [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{70}, int64_t{11}, off), _x_th_1);
          return xa_be_x64_store_gpr(xloc, int64_t{11}, _x_th_2);
        }
      } else if (al_eq(al_head(xloc), al_sym("gpr"))) {
        return xa_be_x64_emit(al_list(int64_t{70}, al_tail(xloc), off), st);
      } else {
        [[maybe_unused]] const auto _x_th_1 = st;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{70}, int64_t{11}, off), _x_th_1);
        return xa_be_x64_store_gpr(xloc, int64_t{11}, _x_th_2);
      }
    }();
    return xa_be_x64_load_extra_params_loop(al_tail(extras), fr, st1);
  }
}

/// Build entry parallel-copy pairs capturing closure-self from r10 for live l.clo.self vregs.
[[nodiscard]] AlVal xa_be_x64_clo_self_pairs(auto vids, auto loc_map, auto live_m, auto acc) {
  if (al_is_null(vids)) {
    return al_reverse(acc);
  } else {
    const auto vid = al_head(vids);
    const auto live_p = xa_be_x64_live_vid_p(live_m, vid);
    const auto loc = al_if(al_truthy(live_p), [&]() { return al_get(loc_map, vid); }, [&]() { return nullptr; });
    return xa_be_x64_clo_self_pairs(
      al_tail(vids),
      loc_map,
      live_m,
      al_if(al_is_null(loc), [&]() { return acc; }, [&]() { return al_cons(al_cons(loc, "r10"), acc); })
    );
  }
}

/// Resolve and emit cycle-free entry parameter and r10 closure-self copies plus overflow arg loads.
[[nodiscard]] AlVal xa_be_x64_emit_entry_params(auto air_fn, auto ra_res, auto loc_map, auto vmap, auto fr, auto target, auto clo_self_vids, auto st) {
  if (al_truthy(xa_air_int_fn_v2_p(air_fn))) {
    return xa_be_x64_emit_entry_params_v2(
      air_fn,
      ra_res,
      loc_map,
      vmap,
      fr,
      target,
      clo_self_vids,
      st
    );
  } else {
    const auto params = xa_air_fn_params(air_fn);
    const auto live_m = xa_be_x64_fr_live_m(fr);
    const auto sp = xa_be_x64_entry_param_split(
      params,
      int64_t{0},
      int64_t{0},
      int64_t{0},
      loc_map,
      vmap,
      live_m,
      target,
      nullptr,
      nullptr
    );
    const auto clo_pairs = xa_be_x64_clo_self_pairs(clo_self_vids, loc_map, live_m, nullptr);
    const auto reg_pairs = xa_append_fast(al_nth(int64_t{0}, sp), clo_pairs);
    const auto extras = al_nth(int64_t{1}, sp);
    const auto has_extra_p = al_nth(int64_t{2}, sp);
    const auto movs = al_if(al_is_null(reg_pairs), [&]() { return nullptr; }, [&]() { return xa_be_x64_resolve_parcopy_fr(reg_pairs, fr); });
    if (al_is_pair(movs) && al_eq(al_head(movs), al_sym("err"))) {
      throw std::runtime_error(al_str(al_cat("Entry parcopy error: ", al_nth(int64_t{1}, movs))));
    } else {
      const auto st1 = xa_be_x64_emit_parcopy_movs(movs, fr, st);
      return xa_be_x64_load_extra_params(has_extra_p, extras, fr, st1);
    }
  }
}

/// Dispatch entry parameter emission, honoring Wave 4A-3 `"leaf-c-abi"` classifier plans in `data-map`.
[[nodiscard]] AlVal xa_be_x64_emit_entry_params_dm(auto air_fn, auto ra_res, auto loc_map, auto vmap, auto fr, auto target, auto clo_self_vids, auto data_map, auto st) {
  const auto plan = xa_be_leaf_c_abi_plan(data_map);
  if (!al_is_null(plan)) {
    return xa_be_x64_emit_entry_params_leaf_c_abi(
      air_fn,
      ra_res,
      loc_map,
      vmap,
      fr,
      target,
      clo_self_vids,
      plan,
      st
    );
  } else {
    return xa_be_x64_emit_entry_params(
      air_fn,
      ra_res,
      loc_map,
      vmap,
      fr,
      target,
      clo_self_vids,
      st
    );
  }
}

/// Map immediate multipliers 3, 5, and 9 to LEA SIB scale shifts (1, 2, 3) for single-cycle multiply.
[[nodiscard]] AlVal xa_be_x64_mul_lea_sc(auto imm) {
  if (imm == int64_t{3}) {
    return int64_t{1};
  } else if (imm == int64_t{5}) {
    return int64_t{2};
  } else if (imm == int64_t{9}) {
    return int64_t{3};
  } else {
    return int64_t{0};
  }
}

/// Count trailing zero bits of a positive integer to compute log2 for power-of-two shift lowering, or -1 if non-power-of-two.
[[nodiscard]] AlVal xa_be_x64_pow2_shift_loop(auto n, auto sh) {
  if (n == int64_t{1}) {
    return sh;
  } else if ((n & int64_t{1}) == int64_t{1}) {
    return int64_t{-1};
  } else {
    return xa_be_x64_pow2_shift_loop(al_shr(n, int64_t{1}), al_fx_add(sh, int64_t{1}));
  }
}

/// Return log2(imm) when `imm >= 2` is an exact power of two for shift strength reduction, or -1 otherwise.
[[nodiscard]] AlVal xa_be_x64_pow2_shift(auto imm) {
  if ((imm >= int64_t{2}) && ((imm & al_fx_sub(imm, int64_t{1})) == int64_t{0})) {
    return xa_be_x64_pow2_shift_loop(imm, int64_t{0});
  } else {
    return int64_t{-1};
  }
}

/// Return true if an AIR type string is a 64-bit GPR-wide value (`i64`, `val`, or `ptr`).
[[nodiscard]] AlVal xa_be_x64_w64_p(auto dty) {
  return (al_equal(dty, "i64") || al_equal(dty, "val") || al_equal(dty, "ptr"));
}

/// Helper for 2-operand ALU on GPRs (handles any combination of reg/mem/imm)
[[nodiscard]] AlVal xa_be_x64_emit_alu_gpr(auto rr_op, auto ri_op, auto dst_xloc, auto op_a0, auto op_b0, auto dty, auto loc_map, auto vmap, auto fr, auto data_map, auto st) {
  const auto comm_p = ((rr_op == int64_t{23}) ||
    (rr_op == int64_t{37}) ||
    (rr_op == int64_t{26}) ||
    (rr_op == int64_t{25}) ||
    (rr_op == int64_t{27}));
  const auto swap_ab = al_and(
    comm_p,
    [&]() -> AlVal {
      return (al_eq(xa_air_v_op_tag(op_a0), al_sym("imm-i")) &&
        (!(al_eq(xa_air_v_op_tag(op_b0), al_sym("imm-i")))));
    }
  );
  const auto op_a = al_if(al_truthy(swap_ab), [&]() { return op_b0; }, [&]() { return op_a0; });
  const auto op_b = al_if(al_truthy(swap_ab), [&]() { return op_a0; }, [&]() { return op_b0; });
  const auto a_var_p = al_eq(xa_air_v_op_tag(op_a), al_sym("var"));
  const auto b_var_p = al_eq(xa_air_v_op_tag(op_b), al_sym("var"));
  const auto a_xloc = al_if(al_truthy(a_var_p), [&]() { return xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr); }, [&]() { return nullptr; });
  const auto b_xloc = al_if(al_truthy(b_var_p), [&]() { return xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr); }, [&]() { return nullptr; });
  const auto dg = xa_be_x64_op_gpr_id(dst_xloc);
  const auto ag = al_if(al_truthy(a_var_p), [&]() { return xa_be_x64_op_gpr_id(a_xloc); }, [&]() { return int64_t{-1}; });
  const auto bg = al_if(al_truthy(b_var_p), [&]() { return xa_be_x64_op_gpr_id(b_xloc); }, [&]() { return int64_t{-1}; });
  const auto b_imm_ok = al_and(
    (!al_is_null(ri_op)),
    [&]() -> AlVal {
      return al_and(
        al_eq(xa_air_v_op_tag(op_b), al_sym("imm-i")),
        [&]() -> AlVal {
          return xa_be_x64_i32_fits(xa_air_v_op_arg1(op_b));
        }
      );
    }
  );
  if ((rr_op == int64_t{26}) &&
    al_truthy(xa_be_x64_w64_p(dty)) &&
    al_eq(xa_air_v_op_tag(op_b), al_sym("imm-i")) &&
    al_equal(xa_air_v_op_arg1(op_b), int64_t{4294967295LL})) {
    const auto r_d = al_if((dg >= int64_t{0}), [&]() { return dg; }, [&]() { return int64_t{11}; });
    if (ag >= int64_t{0}) {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{56}, r_d, ag), _x_th_1);
      return xa_be_x64_store_gpr(dst_xloc, r_d, _x_th_2);
    } else {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, nullptr, data_map, _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(al_list(int64_t{56}, r_d, r_d), _x_th_2);
      return xa_be_x64_store_gpr(dst_xloc, r_d, _x_th_3);
    }
  } else if ((rr_op == int64_t{24}) &&
    al_eq(xa_air_v_op_tag(op_a), al_sym("imm-i")) &&
    al_equal(xa_air_v_op_arg1(op_a), int64_t{0}) &&
    al_truthy(b_var_p)) {
    const auto r_d = al_if((dg >= int64_t{0}), [&]() { return dg; }, [&]() { return int64_t{11}; });
    [[maybe_unused]] const auto _x_th_1 = st;
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(op_b, r_d, loc_map, vmap, fr, nullptr, data_map, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(al_list(int64_t{61}, r_d), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_be_x64_wrap_reg_width(r_d, dty, true, _x_th_3);
    return xa_be_x64_store_gpr(dst_xloc, r_d, _x_th_4);
  } else if (al_truthy(b_imm_ok)) {
    const auto r_d = al_if((dg >= int64_t{0}), [&]() { return dg; }, [&]() { return int64_t{11}; });
    const auto imm = xa_air_v_op_arg1(op_b);
    const auto w64_p = xa_be_x64_w64_p(dty);
    const auto mul_sc = al_if(((ri_op == int64_t{77}) && (ag >= int64_t{0}) && (!((ag & int64_t{7}) == int64_t{4}))), [&]() { return xa_be_x64_mul_lea_sc(imm); }, [&]() { return int64_t{0}; });
    const auto mul_sh = al_if((ri_op == int64_t{77}), [&]() { return xa_be_x64_pow2_shift(imm); }, [&]() { return int64_t{-1}; });
    const auto st1 = [&]() -> AlVal {
      if (al_truthy(w64_p) &&
        (imm == int64_t{0}) &&
        ((ri_op == int64_t{11}) ||
          (ri_op == int64_t{12}) ||
          (ri_op == int64_t{32}) ||
          (ri_op == int64_t{33}))) {
        return xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, nullptr, data_map, st);
      } else if (al_truthy(w64_p) &&
        (((ri_op == int64_t{31}) && (imm == int64_t{-1})) ||
          ((ri_op == int64_t{77}) && (imm == int64_t{1})))) {
        return xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, nullptr, data_map, st);
      } else if ((imm == int64_t{0}) && ((ri_op == int64_t{77}) || (ri_op == int64_t{31}))) {
        return xa_be_x64_emit(al_list(int64_t{4}, r_d, int64_t{0}), st);
      } else if ((ri_op == int64_t{77}) &&
        (imm == int64_t{2}) &&
        (ag >= int64_t{0}) &&
        (!(r_d == ag)) &&
        (!((ag & int64_t{7}) == int64_t{4}))) {
        return xa_be_x64_emit(al_list(int64_t{148}, r_d, ag, ag, int64_t{0}, int64_t{0}), st);
      } else if ((ri_op == int64_t{77}) && (mul_sh > int64_t{0}) && (mul_sh < int64_t{64})) {
        [[maybe_unused]] const auto _x_th_1 = st;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, nullptr, data_map, _x_th_1);
        return xa_be_x64_emit(al_list(int64_t{34}, r_d, mul_sh), _x_th_2);
      } else if (mul_sc > int64_t{0}) {
        return xa_be_x64_emit(al_list(int64_t{148}, r_d, ag, ag, mul_sc, int64_t{0}), st);
      } else if ((ri_op == int64_t{11}) && (ag >= int64_t{0}) && (!(r_d == ag))) {
        return xa_be_x64_emit(al_list(int64_t{14}, r_d, ag, imm), st);
      } else if ((ri_op == int64_t{12}) &&
        (ag >= int64_t{0}) &&
        (!(r_d == ag)) &&
        al_truthy(xa_be_x64_i32_fits((int64_t{0} - imm)))) {
        return xa_be_x64_emit(al_list(int64_t{14}, r_d, ag, (int64_t{0} - imm)), st);
      } else {
        [[maybe_unused]] const auto _x_th_1 = st;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, nullptr, data_map, _x_th_1);
        return xa_be_x64_emit(
          al_if((ri_op == int64_t{77}), [&]() { return al_list(int64_t{77}, r_d, r_d, imm); }, [&]() { return al_list(ri_op, r_d, imm); }),
          _x_th_2
        );
      }
    }();
    [[maybe_unused]] const auto _x_th_1 = st1;
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_wrap_reg_width(r_d, dty, true, _x_th_1);
    return xa_be_x64_store_gpr(dst_xloc, r_d, _x_th_2);
  } else if (dg >= int64_t{0}) {
    const auto add_swap = ((bg & int64_t{7}) == int64_t{4});
    const auto add_base = al_if(al_truthy(add_swap), [&]() { return bg; }, [&]() { return ag; });
    const auto add_idx = al_if(al_truthy(add_swap), [&]() { return ag; }, [&]() { return bg; });
    const auto can_lea3 = ((rr_op == int64_t{23}) &&
      (ag >= int64_t{0}) &&
      (bg >= int64_t{0}) &&
      (!(dg == ag)) &&
      (!((add_idx & int64_t{7}) == int64_t{4})));
    if (al_truthy(can_lea3)) {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(
        al_list(int64_t{148}, dg, add_base, add_idx, int64_t{0}, int64_t{0}),
        _x_th_1
      );
      return xa_be_x64_wrap_reg_width(dg, dty, true, _x_th_2);
    } else if (al_truthy(comm_p) && (bg == dg) && (!(ag == dg))) {
      const auto st1 = al_if((ag >= int64_t{0}), [&]() { return st; }, [&]() { return xa_be_x64_load_op_gpr(op_a, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, st); });
      [[maybe_unused]] const auto _x_th_1 = st1;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(
        al_list(
          rr_op,
          dg,
          al_if((ag >= int64_t{0}), [&]() { return ag; }, [&]() { return int64_t{11}; })
        ),
        _x_th_1
      );
      return xa_be_x64_wrap_reg_width(dg, dty, true, _x_th_2);
    } else if (al_truthy(comm_p) && (ag >= int64_t{0}) && (bg < int64_t{0}) && (!(ag == dg))) {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(op_b, dg, loc_map, vmap, fr, nullptr, data_map, _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(al_list(rr_op, dg, ag), _x_th_2);
      return xa_be_x64_wrap_reg_width(dg, dty, true, _x_th_3);
    } else if ((bg == dg) && (!(al_equal(a_xloc, b_xloc)))) {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{1}, int64_t{11}, bg), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_be_x64_load_op_gpr(op_a, dg, loc_map, vmap, fr, nullptr, data_map, _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = xa_be_x64_emit(al_list(rr_op, dg, int64_t{11}), _x_th_3);
      return xa_be_x64_wrap_reg_width(dg, dty, true, _x_th_4);
    } else {
      const auto st1 = xa_be_x64_load_op_gpr(op_a, dg, loc_map, vmap, fr, nullptr, data_map, st);
      if (bg >= int64_t{0}) {
        [[maybe_unused]] const auto _x_th_1 = st1;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(rr_op, dg, bg), _x_th_1);
        return xa_be_x64_wrap_reg_width(dg, dty, true, _x_th_2);
      } else {
        [[maybe_unused]] const auto _x_th_1 = st1;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(op_b, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, _x_th_1);
        [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(al_list(rr_op, dg, int64_t{11}), _x_th_2);
        return xa_be_x64_wrap_reg_width(dg, dty, true, _x_th_3);
      }
    }
  } else if (bg >= int64_t{0}) {
    const auto add_swap = ((bg & int64_t{7}) == int64_t{4});
    const auto add_base = al_if(al_truthy(add_swap), [&]() { return bg; }, [&]() { return ag; });
    const auto add_idx = al_if(al_truthy(add_swap), [&]() { return ag; }, [&]() { return bg; });
    const auto can_lea3 = ((rr_op == int64_t{23}) && (ag >= int64_t{0}) && (!((add_idx & int64_t{7}) == int64_t{4})));
    const auto st1 = [&]() -> AlVal {
      if (al_truthy(can_lea3)) {
        return xa_be_x64_emit(
          al_list(int64_t{148}, int64_t{11}, add_base, add_idx, int64_t{0}, int64_t{0}),
          st
        );
      } else {
        [[maybe_unused]] const auto _x_th_1 = st;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(op_a, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, _x_th_1);
        return xa_be_x64_emit(al_list(rr_op, int64_t{11}, bg), _x_th_2);
      }
    }();
    [[maybe_unused]] const auto _x_th_1 = st1;
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_wrap_reg_width(int64_t{11}, dty, true, _x_th_1);
    return xa_be_x64_store_gpr(dst_xloc, int64_t{11}, _x_th_2);
  } else {
    const auto t0 = xa_be_x64_pick_gpr_temp(al_if((ag >= int64_t{0}), [&]() { return al_list(ag); }, [&]() { return nullptr; }));
    const auto tmp0 = xa_be_x64_fr_tmp0(fr);
    [[maybe_unused]] const auto _x_th_1 = st;
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{3}, int64_t{5}, tmp0, t0), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_be_x64_load_op_gpr(op_a, t0, loc_map, vmap, fr, nullptr, data_map, _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_be_x64_load_op_gpr(op_b, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = xa_be_x64_emit(al_list(rr_op, t0, int64_t{11}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = xa_be_x64_wrap_reg_width(t0, dty, true, _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = xa_be_x64_store_gpr(dst_xloc, t0, _x_th_6);
    return xa_be_x64_emit(al_list(int64_t{2}, t0, int64_t{5}, tmp0), _x_th_7);
  }
}

/// Emit ovf/carry arithmetic: sets res_dst and RFLAGS; optionally materializes flag_dst
[[nodiscard]] AlVal xa_be_x64_emit_alu_ovf_core(auto rr_op, auto cc, auto d_res, auto d_flag, auto mat_flag_p, auto op_a, auto op_b, auto loc_map, auto vmap, auto fr, auto data_map, auto st) {
  const auto dg = xa_be_x64_op_gpr_id(d_res);
  const auto fg = al_if(al_truthy(mat_flag_p), [&]() { return xa_be_x64_op_gpr_id(d_flag); }, [&]() { return int64_t{0}; });
  const auto a_var_p = al_eq(xa_air_v_op_tag(op_a), al_sym("var"));
  const auto b_var_p = al_eq(xa_air_v_op_tag(op_b), al_sym("var"));
  const auto a_xloc = al_if(al_truthy(a_var_p), [&]() { return xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr); }, [&]() { return nullptr; });
  const auto b_xloc = al_if(al_truthy(b_var_p), [&]() { return xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr); }, [&]() { return nullptr; });
  const auto ag = al_if(al_truthy(a_var_p), [&]() { return xa_be_x64_op_gpr_id(a_xloc); }, [&]() { return int64_t{-1}; });
  const auto bg = al_if(al_truthy(b_var_p), [&]() { return xa_be_x64_op_gpr_id(b_xloc); }, [&]() { return int64_t{-1}; });
  const auto need_t0 = al_or(
    (dg < int64_t{0}),
    [&]() -> AlVal {
      return al_and(mat_flag_p, [&]() -> AlVal { return (fg < int64_t{0}); });
    }
  );
  const auto forb = [&]() -> AlVal {
    const auto f1 = al_if((dg >= int64_t{0}), [&]() { return al_list(dg); }, [&]() { return nullptr; });
    const auto f2 = al_if((al_truthy(mat_flag_p) && (fg >= int64_t{0})), [&]() { return al_cons(fg, f1); }, [&]() { return f1; });
    const auto f3 = al_if((ag >= int64_t{0}), [&]() { return al_cons(ag, f2); }, [&]() { return f2; });
    if (bg >= int64_t{0}) {
      return al_cons(bg, f3);
    } else {
      return f3;
    }
  }();
  const auto t0 = al_if(al_truthy(need_t0), [&]() { return xa_be_x64_pick_gpr_temp(forb); }, [&]() { return int64_t{-1}; });
  const auto tmp0 = xa_be_x64_fr_tmp0(fr);
  const auto r_res = al_if((dg >= int64_t{0}), [&]() { return dg; }, [&]() { return t0; });
  const auto r_flg = al_if((al_truthy(mat_flag_p) && (fg >= int64_t{0})), [&]() { return fg; }, [&]() { return t0; });
  const auto st0 = al_if(al_truthy(need_t0), [&]() { return xa_be_x64_emit(al_list(int64_t{3}, int64_t{5}, tmp0, t0), st); }, [&]() { return st; });
  const auto b_imm = [&]() -> AlVal {
    if ((rr_op == int64_t{37}) &&
      al_eq(xa_air_v_op_tag(op_b), al_sym("imm-i")) &&
      al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(op_b)))) {
      return xa_air_v_op_arg1(op_b);
    } else {
      return nullptr;
    }
  }();
  const auto st1 = [&]() -> AlVal {
    if (!al_is_null(b_imm)) {
      if (ag >= int64_t{0}) {
        return xa_be_x64_emit(al_list(int64_t{77}, r_res, ag, b_imm), st0);
      } else {
        [[maybe_unused]] const auto _x_th_1 = st0;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(op_a, r_res, loc_map, vmap, fr, nullptr, data_map, _x_th_1);
        return xa_be_x64_emit(al_list(int64_t{77}, r_res, r_res, b_imm), _x_th_2);
      }
    } else if ((bg == r_res) && (!(al_equal(a_xloc, b_xloc)))) {
      [[maybe_unused]] const auto _x_th_1 = st0;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{1}, int64_t{11}, bg), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_be_x64_load_op_gpr(op_a, r_res, loc_map, vmap, fr, nullptr, data_map, _x_th_2);
      return xa_be_x64_emit(al_list(rr_op, r_res, int64_t{11}), _x_th_3);
    } else {
      const auto s1 = xa_be_x64_load_op_gpr(op_a, r_res, loc_map, vmap, fr, nullptr, data_map, st0);
      if (bg >= int64_t{0}) {
        return xa_be_x64_emit(al_list(rr_op, r_res, bg), s1);
      } else {
        [[maybe_unused]] const auto _x_th_1 = s1;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(op_b, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, _x_th_1);
        return xa_be_x64_emit(al_list(rr_op, r_res, int64_t{11}), _x_th_2);
      }
    }
  }();
  const auto st2 = al_if((dg < int64_t{0}), [&]() { return xa_be_x64_store_gpr(d_res, r_res, st1); }, [&]() { return st1; });
  const auto st4 = [&]() -> AlVal {
    if (!al_truthy(mat_flag_p)) {
      return st2;
    } else {
      const auto st3 = [&]() -> AlVal {
        [[maybe_unused]] const auto _x_th_1 = st2;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{140}, cc, r_flg), _x_th_1);
        return xa_be_x64_emit(al_list(int64_t{141}, r_flg), _x_th_2);
      }();
      if (fg < int64_t{0}) {
        return xa_be_x64_store_gpr(d_flag, r_flg, st3);
      } else {
        return st3;
      }
    }
  }();
  if (al_truthy(need_t0)) {
    return xa_be_x64_emit(al_list(int64_t{2}, t0, int64_t{5}, tmp0), st4);
  } else {
    return st4;
  }
}

/// Emit overflow- or carry-checked arithmetic that materializes both result and b1 flag.
[[nodiscard]] AlVal xa_be_x64_emit_alu_ovf(auto rr_op, auto cc, auto d_res, auto d_flag, auto op_a, auto op_b, auto loc_map, auto vmap, auto fr, auto data_map, auto st) {
  return xa_be_x64_emit_alu_ovf_core(
    rr_op,
    cc,
    d_res,
    d_flag,
    true,
    op_a,
    op_b,
    loc_map,
    vmap,
    fr,
    data_map,
    st
  );
}

/// Map zero-comparison condition codes to flag predicates valid after `test r, r` (identical ZF/SF/OF=0/CF=0 to `cmp r, 0`).
[[nodiscard]] AlVal xa_be_x64_test0_cc(auto cc) {
  if (al_equal(cc, "e") || al_equal(cc, "ne") || al_equal(cc, "le") || al_equal(cc, "g")) {
    return cc;
  } else if (al_equal(cc, "l")) {
    return "s";
  } else if (al_equal(cc, "ge")) {
    return "ns";
  } else if (al_equal(cc, "a")) {
    return "ne";
  } else if (al_equal(cc, "be")) {
    return "e";
  } else {
    return nullptr;
  }
}

/// Reverse an x86-64 condition code for swapped comparison operands (`a < b` -> `b > a`), or nil if unknown.
[[nodiscard]] AlVal xa_be_x64_swap_cc(auto cc) {
  if (al_equal(cc, "e")) {
    return "e";
  } else if (al_equal(cc, "ne")) {
    return "ne";
  } else if (al_equal(cc, "l")) {
    return "g";
  } else if (al_equal(cc, "g")) {
    return "l";
  } else if (al_equal(cc, "le")) {
    return "ge";
  } else if (al_equal(cc, "ge")) {
    return "le";
  } else if (al_equal(cc, "b")) {
    return "a";
  } else if (al_equal(cc, "a")) {
    return "b";
  } else if (al_equal(cc, "be")) {
    return "ae";
  } else if (al_equal(cc, "ae")) {
    return "be";
  } else {
    return nullptr;
  }
}

/// Emit integer comparison into RFLAGS without clobbering any vreg; returns (cons eff-cc st1)
[[nodiscard]] AlVal xa_be_x64_emit_cmp_flags_cc(auto cc0, auto forbid, auto op_a0, auto op_b0, auto loc_map, auto vmap, auto fr, auto data_map, auto st) {
  const auto swap_cc = [&]() -> AlVal {
    if ((!al_is_null(cc0)) &&
      al_eq(xa_air_v_op_tag(op_a0), al_sym("imm-i")) &&
      al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(op_a0))) &&
      al_eq(xa_air_v_op_tag(op_b0), al_sym("var"))) {
      return xa_be_x64_swap_cc(cc0);
    } else {
      return nullptr;
    }
  }();
  const auto cc = al_if(al_is_null(swap_cc), [&]() { return cc0; }, [&]() { return swap_cc; });
  const auto op_a = al_if(al_is_null(swap_cc), [&]() { return op_a0; }, [&]() { return op_b0; });
  const auto op_b = al_if(al_is_null(swap_cc), [&]() { return op_b0; }, [&]() { return op_a0; });
  const auto a_var_p = al_eq(xa_air_v_op_tag(op_a), al_sym("var"));
  const auto b_var_p = al_eq(xa_air_v_op_tag(op_b), al_sym("var"));
  const auto a_xloc = al_if(al_truthy(a_var_p), [&]() { return xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr); }, [&]() { return nullptr; });
  const auto b_xloc = al_if(al_truthy(b_var_p), [&]() { return xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr); }, [&]() { return nullptr; });
  const auto ag = al_if(al_truthy(a_var_p), [&]() { return xa_be_x64_op_gpr_id(a_xloc); }, [&]() { return int64_t{-1}; });
  const auto bg = al_if(al_truthy(b_var_p), [&]() { return xa_be_x64_op_gpr_id(b_xloc); }, [&]() { return int64_t{-1}; });
  const auto b_imm_ok = al_and(
    al_eq(xa_air_v_op_tag(op_b), al_sym("imm-i")),
    [&]() -> AlVal {
      return xa_be_x64_i32_fits(xa_air_v_op_arg1(op_b));
    }
  );
  const auto t0cc = al_if((al_truthy(b_imm_ok) && (xa_air_v_op_arg1(op_b) == int64_t{0})), [&]() { return xa_be_x64_test0_cc(cc); }, [&]() { return nullptr; });
  if ((ag >= int64_t{0}) && (!al_is_null(t0cc))) {
    return al_cons(t0cc, xa_be_x64_emit(al_list(int64_t{28}, ag, ag), st));
  } else if ((ag >= int64_t{0}) && al_truthy(b_imm_ok)) {
    return al_cons(cc, xa_be_x64_emit(al_list(int64_t{10}, ag, xa_air_v_op_arg1(op_b)), st));
  } else if ((ag >= int64_t{0}) && (bg >= int64_t{0})) {
    return al_cons(cc, xa_be_x64_emit(al_list(int64_t{22}, ag, bg), st));
  } else if (ag >= int64_t{0}) {
    return al_cons(cc, [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(op_b, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, _x_th_1);
      return xa_be_x64_emit(al_list(int64_t{22}, ag, int64_t{11}), _x_th_2);
    }());
  } else if (!al_is_null(t0cc)) {
    return al_cons(t0cc, [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(op_a, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, _x_th_1);
      return xa_be_x64_emit(al_list(int64_t{28}, int64_t{11}, int64_t{11}), _x_th_2);
    }());
  } else if (al_truthy(b_imm_ok)) {
    return al_cons(cc, [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(op_a, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, _x_th_1);
      return xa_be_x64_emit(al_list(int64_t{10}, int64_t{11}, xa_air_v_op_arg1(op_b)), _x_th_2);
    }());
  } else if (bg >= int64_t{0}) {
    return al_cons(cc, [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(op_a, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, _x_th_1);
      return xa_be_x64_emit(al_list(int64_t{22}, int64_t{11}, bg), _x_th_2);
    }());
  } else {
    const auto t0 = xa_be_x64_pick_gpr_temp(forbid);
    const auto tmp0 = xa_be_x64_fr_tmp0(fr);
    return al_cons(cc, [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{3}, int64_t{5}, tmp0, t0), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_be_x64_load_op_gpr(op_a, t0, loc_map, vmap, fr, nullptr, data_map, _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = xa_be_x64_load_op_gpr(op_b, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, _x_th_3);
      [[maybe_unused]] const auto _x_th_5 = xa_be_x64_emit(al_list(int64_t{22}, t0, int64_t{11}), _x_th_4);
      return xa_be_x64_emit(al_list(int64_t{2}, t0, int64_t{5}, tmp0), _x_th_5);
    }());
  }
}

/// Emit integer comparison -> 0/1 in d-xloc
[[nodiscard]] AlVal xa_be_x64_emit_cmp_b1(auto cc, auto d_xloc, auto op_a, auto op_b, auto loc_map, auto vmap, auto fr, auto data_map, auto st) {
  const auto dg = xa_be_x64_op_gpr_id(d_xloc);
  const auto cres = xa_be_x64_emit_cmp_flags_cc(
    cc,
    al_if((dg >= int64_t{0}), [&]() { return al_list(dg); }, [&]() { return nullptr; }),
    op_a,
    op_b,
    loc_map,
    vmap,
    fr,
    data_map,
    st
  );
  const auto eff_cc = al_head(cres);
  const auto st1 = al_tail(cres);
  if (dg >= int64_t{0}) {
    [[maybe_unused]] const auto _x_th_1 = st1;
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{140}, eff_cc, dg), _x_th_1);
    return xa_be_x64_emit(al_list(int64_t{141}, dg), _x_th_2);
  } else {
    [[maybe_unused]] const auto _x_th_1 = st1;
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{140}, eff_cc, int64_t{11}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(al_list(int64_t{141}, int64_t{11}), _x_th_2);
    return xa_be_x64_store_gpr(d_xloc, int64_t{11}, _x_th_3);
  }
}

/// Emit shifts (l.shl=34/57, l.shr=35/58, l.sar=36/67)
[[nodiscard]] AlVal xa_be_x64_emit_shift(auto ri_op, auto rcl_op, auto skind, auto dty, auto dst_xloc, auto op_a, auto op_b, auto loc_map, auto vmap, auto fr, auto data_map, auto st) {
  const auto dg = xa_be_x64_op_gpr_id(dst_xloc);
  const auto is_shr = al_equal(skind, "shr");
  const auto is_sar = al_equal(skind, "sar");
  if (al_eq(xa_air_v_op_tag(op_b), al_sym("imm-i"))) {
    const auto cnt = al_mod(xa_air_v_op_arg1(op_b), int64_t{64});
    const auto r_d = al_if((dg >= int64_t{0}), [&]() { return dg; }, [&]() { return int64_t{11}; });
    const auto w64_p = xa_be_x64_w64_p(dty);
    const auto ag = al_if(al_eq(xa_air_v_op_tag(op_a), al_sym("var")), [&]() { return xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr)); }, [&]() { return int64_t{-1}; });
    if (al_truthy(w64_p) && (cnt == int64_t{0})) {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, nullptr, data_map, _x_th_1);
      return xa_be_x64_store_gpr(dst_xloc, r_d, _x_th_2);
    } else if (al_truthy(w64_p) &&
      (ri_op == int64_t{34}) &&
      (cnt == int64_t{1}) &&
      (ag >= int64_t{0}) &&
      (!(r_d == ag)) &&
      (!((ag & int64_t{7}) == int64_t{4}))) {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{148}, r_d, ag, ag, int64_t{0}, int64_t{0}), _x_th_1);
      return xa_be_x64_store_gpr(dst_xloc, r_d, _x_th_2);
    } else {
      const auto s0 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, nullptr, data_map, st);
      const auto s1 = [&]() -> AlVal {
        if (al_truthy(is_shr)) {
          return xa_be_x64_wrap_reg_width(r_d, dty, nullptr, s0);
        } else if (al_truthy(is_sar)) {
          return xa_be_x64_wrap_reg_width(r_d, dty, true, s0);
        } else {
          return s0;
        }
      }();
      [[maybe_unused]] const auto _x_th_1 = s1;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(ri_op, r_d, cnt), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_be_x64_wrap_reg_width(r_d, dty, true, _x_th_2);
      return xa_be_x64_store_gpr(dst_xloc, r_d, _x_th_3);
    }
  } else {
    const auto a_var_p = al_eq(xa_air_v_op_tag(op_a), al_sym("var"));
    const auto a_xloc = al_if(al_truthy(a_var_p), [&]() { return xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr); }, [&]() { return nullptr; });
    const auto b_xloc = xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr);
    const auto ag = al_if(al_truthy(a_var_p), [&]() { return xa_be_x64_op_gpr_id(a_xloc); }, [&]() { return int64_t{-1}; });
    const auto bg = xa_be_x64_op_gpr_id(b_xloc);
    if ((dg >= int64_t{0}) && (!(dg == int64_t{1}))) {
      const auto st1 = [&]() -> AlVal {
        if ((ag == int64_t{1}) && (bg == dg)) {
          [[maybe_unused]] const auto _x_th_1 = st;
          [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{1}, int64_t{11}, dg), _x_th_1);
          [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(al_list(int64_t{1}, dg, int64_t{1}), _x_th_2);
          return xa_be_x64_emit(al_list(int64_t{1}, int64_t{1}, int64_t{11}), _x_th_3);
        } else if (ag == int64_t{1}) {
          [[maybe_unused]] const auto _x_th_1 = st;
          [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(op_a, dg, loc_map, vmap, fr, nullptr, data_map, _x_th_1);
          return xa_be_x64_load_gpr(b_xloc, int64_t{1}, _x_th_2);
        } else {
          [[maybe_unused]] const auto _x_th_1 = st;
          [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_gpr(b_xloc, int64_t{1}, _x_th_1);
          return xa_be_x64_load_op_gpr(op_a, dg, loc_map, vmap, fr, nullptr, data_map, _x_th_2);
        }
      }();
      const auto st1b = [&]() -> AlVal {
        if (al_truthy(is_shr)) {
          return xa_be_x64_wrap_reg_width(dg, dty, nullptr, st1);
        } else if (al_truthy(is_sar)) {
          return xa_be_x64_wrap_reg_width(dg, dty, true, st1);
        } else {
          return st1;
        }
      }();
      [[maybe_unused]] const auto _x_th_1 = st1b;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(rcl_op, dg), _x_th_1);
      return xa_be_x64_wrap_reg_width(dg, dty, true, _x_th_2);
    } else {
      const auto st1 = [&]() -> AlVal {
        if (ag == int64_t{1}) {
          [[maybe_unused]] const auto _x_th_1 = st;
          [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(op_a, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, _x_th_1);
          return xa_be_x64_load_gpr(b_xloc, int64_t{1}, _x_th_2);
        } else {
          [[maybe_unused]] const auto _x_th_1 = st;
          [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_gpr(b_xloc, int64_t{1}, _x_th_1);
          return xa_be_x64_load_op_gpr(op_a, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, _x_th_2);
        }
      }();
      const auto st1b = [&]() -> AlVal {
        if (al_truthy(is_shr)) {
          return xa_be_x64_wrap_reg_width(int64_t{11}, dty, nullptr, st1);
        } else if (al_truthy(is_sar)) {
          return xa_be_x64_wrap_reg_width(int64_t{11}, dty, true, st1);
        } else {
          return st1;
        }
      }();
      const auto st2 = [&]() -> AlVal {
        [[maybe_unused]] const auto _x_th_1 = st1b;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(rcl_op, int64_t{11}), _x_th_1);
        return xa_be_x64_wrap_reg_width(int64_t{11}, dty, true, _x_th_2);
      }();
      return xa_be_x64_store_gpr(dst_xloc, int64_t{11}, st2);
    }
  }
}

/// Emit signed/unsigned div/rem (opstr: l.sdiv/l.udiv/l.srem/l.urem)
/// Narrow and sign- or zero-extend a GPR to match sub-64-bit AIR integer widths (i8, i16, i32).
[[nodiscard]] AlVal xa_be_x64_wrap_reg_width(auto reg, auto wty, auto signed_p, auto st) {
  if (al_equal(wty, "i8")) {
    if (al_truthy(signed_p)) {
      return xa_be_x64_emit(al_list(int64_t{145}, int64_t{8}, reg, reg), st);
    } else {
      return xa_be_x64_emit(al_list(int64_t{31}, reg, int64_t{255}), st);
    }
  } else if (al_equal(wty, "i16")) {
    if (al_truthy(signed_p)) {
      return xa_be_x64_emit(al_list(int64_t{145}, int64_t{16}, reg, reg), st);
    } else {
      return xa_be_x64_emit(al_list(int64_t{31}, reg, int64_t{65535}), st);
    }
  } else if (al_equal(wty, "i32")) {
    if (al_truthy(signed_p)) {
      return xa_be_x64_emit(al_list(int64_t{145}, int64_t{32}, reg, reg), st);
    } else {
      return xa_be_x64_emit(al_list(int64_t{56}, reg, reg), st);
    }
  } else {
    return st;
  }
}

/// Lower signed/unsigned division and remainder with explicit zero-divisor trap (rt_div_zero)
/// and signed INT64_MIN / -1 overflow guard so x86-64 idiv never raises #DE.
/// Signed/unsigned div/rem (`l.sdiv`/`l.udiv`/`l.srem`/`l.urem`) with div-by-zero trap (skipped when `(attr nz t)`),
/// 32-bit `div r32` fast path when `(attr u32 t)` proves operands in `[0, 2^32-1]`, and INT64_MIN/-1 guard
/// (skipped when numerator is a known non-INT64_MIN immediate).
[[nodiscard]] AlVal xa_be_x64_emit_divrem(auto opstr, auto d0_ty, auto dst_xloc, auto op_a, auto op_b, auto attrs, auto loc_map, auto vmap, auto fr, auto data_map, auto st) {
  const auto signed_p = (al_equal(opstr, "l.sdiv") || al_equal(opstr, "l.srem"));
  const auto rem_p = (al_equal(opstr, "l.srem") || al_equal(opstr, "l.urem"));
  const auto nz_p = xa_be_x64_attr_flag_p(attrs, "nz");
  const auto wty = al_str(d0_ty);
  const auto u32_p = al_and(
    (!al_truthy(signed_p)),
    [&]() -> AlVal {
      return al_and(
        (!al_truthy(rem_p)),
        [&]() -> AlVal {
          return al_and(al_equal(wty, "i64"), [&]() -> AlVal { return xa_be_x64_attr_flag_p(attrs, "u32"); });
        }
      );
    }
  );
  const auto st0 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = st;
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(op_b, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_be_x64_load_op_gpr(op_a, int64_t{0}, loc_map, vmap, fr, nullptr, data_map, _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_be_x64_wrap_reg_width(int64_t{11}, wty, signed_p, _x_th_3);
    return xa_be_x64_wrap_reg_width(int64_t{0}, wty, signed_p, _x_th_4);
  }();
  const auto st1 = [&]() -> AlVal {
    if (al_truthy(nz_p)) {
      return st0;
    } else {
      const auto lz_r = xa_be_x64_new_lbl(".Ldivz_", st0);
      const auto ldivz = al_head(lz_r);
      [[maybe_unused]] const auto _x_th_1 = al_tail(lz_r);
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{28}, int64_t{11}, int64_t{11}), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(al_list(int64_t{5}, "e", ldivz), _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = xa_be_x64_emit_cold(al_list(int64_t{0}, ldivz), _x_th_3);
      return xa_be_x64_emit_trap_call_cold("rt_div_zero", fr, _x_th_4);
    }
  }();
  if (al_truthy(signed_p)) {
    return xa_be_x64_emit_divrem_signed(rem_p, wty, dst_xloc, op_a, st1);
  } else {
    const auto res_r = (al_truthy(rem_p) ? int64_t{2} : int64_t{0});
    const auto st2 = [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = st1;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{163}, int64_t{2}, int64_t{2}), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(
        al_list((al_truthy(u32_p) ? int64_t{238} : int64_t{65}), int64_t{11}),
        _x_th_2
      );
      return xa_be_x64_wrap_reg_width(res_r, wty, true, _x_th_3);
    }();
    return xa_be_x64_store_gpr(dst_xloc, res_r, st2);
  }
}

/// Compute byte address (base + off) into `addr-reg`
[[nodiscard]] AlVal xa_be_x64_emit_addr_add(auto addr_reg, auto op_base, auto op_off, auto loc_map, auto vmap, auto fr, auto data_map, auto st) {
  const auto b_var_p = al_eq(xa_air_v_op_tag(op_base), al_sym("var"));
  const auto b_xloc = al_if(al_truthy(b_var_p), [&]() { return xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr); }, [&]() { return nullptr; });
  const auto bg = al_if(al_truthy(b_var_p), [&]() { return xa_be_x64_op_gpr_id(b_xloc); }, [&]() { return int64_t{-1}; });
  const auto off_imm_p = al_and(
    al_eq(xa_air_v_op_tag(op_off), al_sym("imm-i")),
    [&]() -> AlVal {
      return xa_be_x64_i32_fits(xa_air_v_op_arg1(op_off));
    }
  );
  if ((bg >= int64_t{0}) && al_truthy(off_imm_p)) {
    const auto imm = xa_air_v_op_arg1(op_off);
    if (imm == int64_t{0}) {
      if (addr_reg == bg) {
        return st;
      } else {
        return xa_be_x64_emit(al_list(int64_t{1}, addr_reg, bg), st);
      }
    } else {
      return xa_be_x64_emit(al_list(int64_t{14}, addr_reg, bg, imm), st);
    }
  } else if (al_truthy(off_imm_p)) {
    const auto imm = xa_air_v_op_arg1(op_off);
    if (imm == int64_t{0}) {
      return xa_be_x64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, nullptr, data_map, st);
    } else {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, nullptr, data_map, _x_th_1);
      return xa_be_x64_emit(al_list(int64_t{11}, addr_reg, imm), _x_th_2);
    }
  } else {
    const auto o_var_p = al_eq(xa_air_v_op_tag(op_off), al_sym("var"));
    const auto o_xloc = al_if(al_truthy(o_var_p), [&]() { return xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_off), loc_map, vmap, fr); }, [&]() { return nullptr; });
    const auto og = al_if(al_truthy(o_var_p), [&]() { return xa_be_x64_op_gpr_id(o_xloc); }, [&]() { return int64_t{-1}; });
    if ((bg >= int64_t{0}) &&
      (og >= int64_t{0}) &&
      ((!((og & int64_t{7}) == int64_t{4})) || (!((bg & int64_t{7}) == int64_t{4})))) {
      const auto swap_bo = ((og & int64_t{7}) == int64_t{4});
      const auto lb = al_if(al_truthy(swap_bo), [&]() { return og; }, [&]() { return bg; });
      const auto li = al_if(al_truthy(swap_bo), [&]() { return bg; }, [&]() { return og; });
      return xa_be_x64_emit(al_list(int64_t{148}, addr_reg, lb, li, int64_t{0}, int64_t{0}), st);
    } else if (al_truthy(o_var_p) && (og >= int64_t{0}) && (!(og == addr_reg))) {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, nullptr, data_map, _x_th_1);
      return xa_be_x64_emit(al_list(int64_t{23}, addr_reg, og), _x_th_2);
    } else if (al_truthy(b_var_p) && (bg >= int64_t{0}) && (!(bg == addr_reg))) {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(op_off, addr_reg, loc_map, vmap, fr, nullptr, data_map, _x_th_1);
      return xa_be_x64_emit(al_list(int64_t{23}, addr_reg, bg), _x_th_2);
    } else {
      const auto t0 = xa_be_x64_pick_gpr_temp(al_if((bg >= int64_t{0}), [&]() { return al_list(addr_reg, bg); }, [&]() { return al_list(addr_reg); }));
      const auto tmp2 = xa_be_x64_fr_tmp2(fr);
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{3}, int64_t{5}, tmp2, t0), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_be_x64_load_op_gpr(op_off, t0, loc_map, vmap, fr, nullptr, data_map, _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = xa_be_x64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, nullptr, data_map, _x_th_3);
      [[maybe_unused]] const auto _x_th_5 = xa_be_x64_emit(al_list(int64_t{23}, addr_reg, t0), _x_th_4);
      return xa_be_x64_emit(al_list(int64_t{2}, t0, int64_t{5}, tmp2), _x_th_5);
    }
  }
}

/// Load width `ty` from `[base_reg + disp]` into `dst-xloc` (using `r11` or `t0` if needed)
[[nodiscard]] AlVal xa_be_x64_load_from_mem(auto dst_xloc, auto ty, auto base_reg, auto disp, auto fr, auto st) {
  if (al_equal(ty, "f64")) {
    const auto dx = xa_be_x64_op_xmm_id(dst_xloc);
    if (dx >= int64_t{0}) {
      return xa_be_x64_emit(al_list(int64_t{95}, dx, base_reg, disp), st);
    } else {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{2}, int64_t{11}, base_reg, disp), _x_th_1);
      return xa_be_x64_store_gpr(dst_xloc, int64_t{11}, _x_th_2);
    }
  } else if (al_equal(ty, "f32")) {
    const auto dx = xa_be_x64_op_xmm_id(dst_xloc);
    if (dx >= int64_t{0}) {
      return xa_be_x64_emit(al_list(int64_t{114}, dx, base_reg, disp), st);
    } else {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{135}, int64_t{11}, base_reg, disp), _x_th_1);
      return xa_be_x64_store_gpr(dst_xloc, int64_t{11}, _x_th_2);
    }
  } else if (al_equal(ty, "b1")) {
    const auto dg = xa_be_x64_op_gpr_id(dst_xloc);
    if (dg >= int64_t{0}) {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{38}, dg, base_reg, disp), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(al_list(int64_t{28}, dg, dg), _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = xa_be_x64_emit(al_list(int64_t{140}, "ne", dg), _x_th_3);
      return xa_be_x64_emit(al_list(int64_t{141}, dg), _x_th_4);
    } else {
      const auto t0 = xa_be_x64_pick_gpr_temp(nullptr);
      const auto tmp1 = xa_be_x64_fr_tmp1(fr);
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{3}, int64_t{5}, tmp1, t0), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(al_list(int64_t{38}, t0, base_reg, disp), _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = xa_be_x64_emit(al_list(int64_t{28}, t0, t0), _x_th_3);
      [[maybe_unused]] const auto _x_th_5 = xa_be_x64_emit(al_list(int64_t{140}, "ne", t0), _x_th_4);
      [[maybe_unused]] const auto _x_th_6 = xa_be_x64_emit(al_list(int64_t{141}, t0), _x_th_5);
      [[maybe_unused]] const auto _x_th_7 = xa_be_x64_store_gpr(dst_xloc, t0, _x_th_6);
      return xa_be_x64_emit(al_list(int64_t{2}, t0, int64_t{5}, tmp1), _x_th_7);
    }
  } else if (al_equal(ty, "i8")) {
    const auto dg = xa_be_x64_op_gpr_id(dst_xloc);
    if (dg >= int64_t{0}) {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{38}, dg, base_reg, disp), _x_th_1);
      return xa_be_x64_wrap_reg_width(dg, "i8", true, _x_th_2);
    } else {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{38}, int64_t{11}, base_reg, disp), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_be_x64_wrap_reg_width(int64_t{11}, "i8", true, _x_th_2);
      return xa_be_x64_store_gpr(dst_xloc, int64_t{11}, _x_th_3);
    }
  } else if (al_equal(ty, "i16")) {
    const auto dg = xa_be_x64_op_gpr_id(dst_xloc);
    if (dg >= int64_t{0}) {
      return xa_be_x64_emit(al_list(int64_t{143}, dg, base_reg, disp), st);
    } else {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{143}, int64_t{11}, base_reg, disp), _x_th_1);
      return xa_be_x64_store_gpr(dst_xloc, int64_t{11}, _x_th_2);
    }
  } else if (al_equal(ty, "i32")) {
    const auto dg = xa_be_x64_op_gpr_id(dst_xloc);
    if (dg >= int64_t{0}) {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{135}, dg, base_reg, disp), _x_th_1);
      return xa_be_x64_wrap_reg_width(dg, "i32", true, _x_th_2);
    } else {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{135}, int64_t{11}, base_reg, disp), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_be_x64_wrap_reg_width(int64_t{11}, "i32", true, _x_th_2);
      return xa_be_x64_store_gpr(dst_xloc, int64_t{11}, _x_th_3);
    }
  } else {
    const auto dg = xa_be_x64_op_gpr_id(dst_xloc);
    if (dg >= int64_t{0}) {
      return xa_be_x64_emit(al_list(int64_t{2}, dg, base_reg, disp), st);
    } else {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{2}, int64_t{11}, base_reg, disp), _x_th_1);
      return xa_be_x64_store_gpr(dst_xloc, int64_t{11}, _x_th_2);
    }
  }
}

/// Clean 16-bit load via movsx (Op 143) or movzx (Op 245, when `zext-p`) r64, word ptr [base+disp].
[[nodiscard]] AlVal xa_be_x64_load_i16_safe(auto dst_xloc, auto base_reg, auto disp, auto zext_p, auto fr, auto st) {
  const auto dg = xa_be_x64_op_gpr_id(dst_xloc);
  const auto opc = (al_truthy(zext_p) ? int64_t{245} : int64_t{143});
  if (dg >= int64_t{0}) {
    return xa_be_x64_emit(al_list(opc, dg, base_reg, disp), st);
  } else if (!(base_reg == int64_t{11})) {
    [[maybe_unused]] const auto _x_th_1 = st;
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(opc, int64_t{11}, base_reg, disp), _x_th_1);
    return xa_be_x64_store_gpr(dst_xloc, int64_t{11}, _x_th_2);
  } else {
    const auto t0 = xa_be_x64_pick_gpr_temp(al_list(base_reg));
    const auto tmp1 = xa_be_x64_fr_tmp1(fr);
    [[maybe_unused]] const auto _x_th_1 = st;
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{3}, int64_t{5}, tmp1, t0), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(al_list(opc, t0, base_reg, disp), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_be_x64_store_gpr(dst_xloc, t0, _x_th_3);
    return xa_be_x64_emit(al_list(int64_t{2}, t0, int64_t{5}, tmp1), _x_th_4);
  }
}

/// Single-copy atomic 16-bit load via 8B-aligned qword read (for l.load.acq / l.load.sc)
[[nodiscard]] AlVal xa_be_x64_load_i16_atomic(auto dst_xloc, auto op_base, auto op_off, auto zext_p, auto loc_map, auto vmap, auto fr, auto data_map, auto st) {
  const auto dg = xa_be_x64_op_gpr_id(dst_xloc);
  const auto need_save_rcx = (!(dg == int64_t{1}));
  const auto t0 = al_if(((dg >= int64_t{0}) && (!(dg == int64_t{1}))), [&]() { return dg; }, [&]() { return xa_be_x64_pick_gpr_temp(al_list(int64_t{1})); });
  const auto need_save_t0 = (!(dg == t0));
  const auto tmp1 = xa_be_x64_fr_tmp1(fr);
  const auto tmp3 = xa_be_x64_fr_tmp3(fr);
  const auto s0 = al_if(al_truthy(need_save_rcx), [&]() { return xa_be_x64_emit(al_list(int64_t{3}, int64_t{5}, tmp1, int64_t{1}), st); }, [&]() { return st; });
  const auto s1 = al_if(al_truthy(need_save_t0), [&]() { return xa_be_x64_emit(al_list(int64_t{3}, int64_t{5}, tmp3, t0), s0); }, [&]() { return s0; });
  const auto s2a = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = s1;
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit_addr_add(
      int64_t{11},
      op_base,
      op_off,
      loc_map,
      vmap,
      fr,
      data_map,
      _x_th_1
    );
    [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(al_list(int64_t{1}, int64_t{1}, int64_t{11}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_be_x64_emit(al_list(int64_t{31}, int64_t{1}, int64_t{7}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = xa_be_x64_emit(al_list(int64_t{34}, int64_t{1}, int64_t{3}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = xa_be_x64_emit(al_list(int64_t{31}, int64_t{11}, int64_t{-8}), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = xa_be_x64_emit(al_list(int64_t{2}, t0, int64_t{11}, int64_t{0}), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = xa_be_x64_emit(al_list(int64_t{58}, t0), _x_th_7);
    return xa_be_x64_emit(al_list(int64_t{31}, t0, int64_t{65535}), _x_th_8);
  }();
  const auto s2 = al_if(al_truthy(zext_p), [&]() { return s2a; }, [&]() { return xa_be_x64_wrap_reg_width(t0, "i16", true, s2a); });
  const auto s3 = al_if(al_truthy(need_save_rcx), [&]() { return xa_be_x64_emit(al_list(int64_t{2}, int64_t{1}, int64_t{5}, tmp1), s2); }, [&]() { return s2; });
  const auto s4 = xa_be_x64_store_gpr(dst_xloc, t0, s3);
  if (al_truthy(need_save_t0)) {
    return xa_be_x64_emit(al_list(int64_t{2}, t0, int64_t{5}, tmp3), s4);
  } else {
    return s4;
  }
}

/// Lower l.load / l.load.imm / l.load.vol / l.load.acq / l.load.sc, dispatching base+disp32
/// direct loads, computed addresses, and single-copy atomic 16-bit loads.
[[nodiscard]] AlVal xa_be_x64_emit_load_ex(auto dst_xloc, auto args, auto dty, auto atom_p, auto zext_p, auto loc_map, auto vmap, auto fr, auto data_map, auto st) {
  const auto has_ty = (al_is_pair(args) && al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-type")));
  const auto mty = al_str(al_if(al_truthy(has_ty), [&]() { return xa_air_v_op_arg1(al_head(args)); }, [&]() { return dty; }));
  const auto rem = al_if(al_truthy(has_ty), [&]() { return al_tail(args); }, [&]() { return args; });
  const auto op_base = al_nth(int64_t{0}, rem);
  const auto op_off = al_nth(int64_t{1}, rem);
  const auto b_var_p = al_eq(xa_air_v_op_tag(op_base), al_sym("var"));
  const auto b_xloc = al_if(al_truthy(b_var_p), [&]() { return xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr); }, [&]() { return nullptr; });
  const auto bg = al_if(al_truthy(b_var_p), [&]() { return xa_be_x64_op_gpr_id(b_xloc); }, [&]() { return int64_t{-1}; });
  const auto off_imm_p = al_and(
    al_eq(xa_air_v_op_tag(op_off), al_sym("imm-i")),
    [&]() -> AlVal {
      return xa_be_x64_i32_fits(xa_air_v_op_arg1(op_off));
    }
  );
  const auto o_var_p = al_eq(xa_air_v_op_tag(op_off), al_sym("var"));
  const auto og = al_if(al_truthy(o_var_p), [&]() { return xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_off), loc_map, vmap, fr)); }, [&]() { return int64_t{-1}; });
  const auto dg = xa_be_x64_op_gpr_id(dst_xloc);
  if (al_truthy(atom_p) && al_equal(mty, "i16")) {
    return xa_be_x64_load_i16_atomic(
      dst_xloc,
      op_base,
      op_off,
      zext_p,
      loc_map,
      vmap,
      fr,
      data_map,
      st
    );
  } else if ((bg >= int64_t{0}) && al_truthy(off_imm_p)) {
    const auto disp = xa_air_v_op_arg1(op_off);
    if (al_truthy(zext_p) && al_equal(mty, "i8")) {
      const auto rd = al_if((dg >= int64_t{0}), [&]() { return dg; }, [&]() { return int64_t{11}; });
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{38}, rd, bg, disp), _x_th_1);
      return xa_be_x64_store_gpr(dst_xloc, rd, _x_th_2);
    } else if (al_truthy(zext_p) && al_equal(mty, "i32")) {
      const auto rd = al_if((dg >= int64_t{0}), [&]() { return dg; }, [&]() { return int64_t{11}; });
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{135}, rd, bg, disp), _x_th_1);
      return xa_be_x64_store_gpr(dst_xloc, rd, _x_th_2);
    } else if (al_equal(mty, "i16")) {
      return xa_be_x64_load_i16_safe(dst_xloc, bg, disp, zext_p, fr, st);
    } else {
      return xa_be_x64_load_from_mem(dst_xloc, mty, bg, disp, fr, st);
    }
  } else if ((al_equal(mty, "i8") || al_equal(mty, "b1")) &&
    (al_truthy(xa_be_x64_sib_regs_ok_p(bg, og)) || al_truthy(xa_be_x64_sib_regs_ok_p(og, bg)))) {
    const auto swap_bo = (!(al_truthy(xa_be_x64_sib_regs_ok_p(bg, og))));
    const auto sb = al_if(al_truthy(swap_bo), [&]() { return og; }, [&]() { return bg; });
    const auto si = al_if(al_truthy(swap_bo), [&]() { return bg; }, [&]() { return og; });
    const auto rd = al_if((dg >= int64_t{0}), [&]() { return dg; }, [&]() { return int64_t{11}; });
    if (al_equal(mty, "b1")) {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{40}, rd, sb, si), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(al_list(int64_t{28}, rd, rd), _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = xa_be_x64_emit(al_list(int64_t{140}, "ne", rd), _x_th_3);
      [[maybe_unused]] const auto _x_th_5 = xa_be_x64_emit(al_list(int64_t{141}, rd), _x_th_4);
      return xa_be_x64_store_gpr(dst_xloc, rd, _x_th_5);
    } else if (al_truthy(zext_p)) {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{40}, rd, sb, si), _x_th_1);
      return xa_be_x64_store_gpr(dst_xloc, rd, _x_th_2);
    } else {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{40}, rd, sb, si), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_be_x64_wrap_reg_width(rd, "i8", true, _x_th_2);
      return xa_be_x64_store_gpr(dst_xloc, rd, _x_th_3);
    }
  } else if ((al_truthy(xa_be_x64_w64_p(mty)) ||
      (al_truthy(zext_p) && (al_equal(mty, "i16") || al_equal(mty, "i32")))) &&
    (al_truthy(xa_be_x64_sib_regs_ok_p(bg, og)) || al_truthy(xa_be_x64_sib_regs_ok_p(og, bg)))) {
    const auto swap_bo = (!(al_truthy(xa_be_x64_sib_regs_ok_p(bg, og))));
    const auto rd = al_if((dg >= int64_t{0}), [&]() { return dg; }, [&]() { return int64_t{11}; });
    const auto opc = [&]() -> AlVal {
      if (al_equal(mty, "i16")) {
        return int64_t{246};
      } else if (al_equal(mty, "i32")) {
        return int64_t{247};
      } else {
        return int64_t{187};
      }
    }();
    [[maybe_unused]] const auto _x_th_1 = st;
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(
      al_list(
        opc,
        rd,
        al_if(al_truthy(swap_bo), [&]() { return og; }, [&]() { return bg; }),
        al_if(al_truthy(swap_bo), [&]() { return bg; }, [&]() { return og; })
      ),
      _x_th_1
    );
    return xa_be_x64_store_gpr(dst_xloc, rd, _x_th_2);
  } else {
    const auto use_t0 = ((dg < int64_t{0}) && (!(al_equal(mty, "f64"))) && (!(al_equal(mty, "f32"))));
    const auto areg = al_if(al_truthy(use_t0), [&]() { return xa_be_x64_pick_gpr_temp(nullptr); }, [&]() { return int64_t{11}; });
    const auto tmp0 = xa_be_x64_fr_tmp0(fr);
    const auto disp = al_if(al_truthy(off_imm_p), [&]() { return xa_air_v_op_arg1(op_off); }, [&]() { return int64_t{0}; });
    const auto st0 = al_if(al_truthy(use_t0), [&]() { return xa_be_x64_emit(al_list(int64_t{3}, int64_t{5}, tmp0, areg), st); }, [&]() { return st; });
    const auto st1 = al_if(al_truthy(off_imm_p), [&]() { return xa_be_x64_load_op_gpr(op_base, areg, loc_map, vmap, fr, nullptr, data_map, st0); }, [&]() { return xa_be_x64_emit_addr_add(areg, op_base, op_off, loc_map, vmap, fr, data_map, st0); });
    const auto st2 = [&]() -> AlVal {
      if (al_truthy(zext_p) && al_equal(mty, "i8")) {
        const auto rd = al_if((dg >= int64_t{0}), [&]() { return dg; }, [&]() { return int64_t{11}; });
        [[maybe_unused]] const auto _x_th_1 = st1;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{38}, rd, areg, disp), _x_th_1);
        return xa_be_x64_store_gpr(dst_xloc, rd, _x_th_2);
      } else if (al_truthy(zext_p) && al_equal(mty, "i32")) {
        const auto rd = al_if((dg >= int64_t{0}), [&]() { return dg; }, [&]() { return int64_t{11}; });
        [[maybe_unused]] const auto _x_th_1 = st1;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{135}, rd, areg, disp), _x_th_1);
        return xa_be_x64_store_gpr(dst_xloc, rd, _x_th_2);
      } else if (al_equal(mty, "i16")) {
        return xa_be_x64_load_i16_safe(dst_xloc, areg, disp, zext_p, fr, st1);
      } else {
        return xa_be_x64_load_from_mem(dst_xloc, mty, areg, disp, fr, st1);
      }
    }();
    if (al_truthy(use_t0)) {
      return xa_be_x64_emit(al_list(int64_t{2}, areg, int64_t{5}, tmp0), st2);
    } else {
      return st2;
    }
  }
}

/// Lower `l.load*` without forced zero-extension via `xa-be-x64-emit-load-ex`.
[[nodiscard]] AlVal xa_be_x64_emit_load(auto dst_xloc, auto args, auto dty, auto atom_p, auto loc_map, auto vmap, auto fr, auto data_map, auto st) {
  return xa_be_x64_emit_load_ex(
    dst_xloc,
    args,
    dty,
    atom_p,
    nullptr,
    loc_map,
    vmap,
    fr,
    data_map,
    st
  );
}

/// Emit a sequentially-consistent memory barrier via locked `xchg [rbp+tmp2], r11`.
[[nodiscard]] AlVal xa_be_x64_emit_sc_fence(auto fr, auto st) {
  [[maybe_unused]] const auto _x_th_1 = st;
  [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{4}, int64_t{11}, int64_t{0}), _x_th_1);
  return xa_be_x64_emit(
    al_list(int64_t{73}, int64_t{5}, xa_be_x64_fr_tmp2(fr), int64_t{11}),
    _x_th_2
  );
}

/// Lower `l.fence`: emit hardware I/O fences via opcode 186 (0=lfence, 1=sfence, 2=mfence) for io-acq/io-rel/io-seq,
/// preserving legacy `(ord ...)` lowering otherwise. On x86-64 sfence orders stores only (not a full release fence).
[[nodiscard]] AlVal xa_be_x64_emit_fence(auto ins, auto args, auto fr, auto st) {
  const auto io_ord = xa_air_v_io_fence_ord(args, xa_air_inst_attrs(ins));
  if (al_equal(io_ord, "io-acq")) {
    return xa_be_x64_emit(al_list(int64_t{186}, int64_t{0}), st);
  } else if (al_equal(io_ord, "io-rel")) {
    return xa_be_x64_emit(al_list(int64_t{186}, int64_t{1}), st);
  } else if (al_equal(io_ord, "io-seq")) {
    return xa_be_x64_emit(al_list(int64_t{186}, int64_t{2}), st);
  } else {
    const auto ord = [&]() -> AlVal {
      const auto h = xa_air_v_get_attr(xa_air_inst_attrs(ins), "ord");
      if (al_is_null(h)) {
        return "sc";
      } else {
        return al_str(al_tail(h));
      }
    }();
    if (al_equal(ord, "sc") || al_equal(ord, "acqrel")) {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{4}, int64_t{11}, int64_t{0}), _x_th_1);
      return xa_be_x64_emit(
        al_list(int64_t{73}, int64_t{5}, xa_be_x64_fr_tmp2(fr), int64_t{11}),
        _x_th_2
      );
    } else {
      return st;
    }
  }
}

/// Emit a typed store (f64/f32/b1/i8/i16/i32/i64/val) to [base+disp], using xchg or a
/// trailing SC fence when sequential consistency is required.
[[nodiscard]] AlVal xa_be_x64_store_to_mem(auto ty, auto base_reg, auto disp, auto op_val, auto sc_p, auto loc_map, auto vmap, auto fr, auto data_map, auto st) {
  const auto v_var_p = al_eq(xa_air_v_op_tag(op_val), al_sym("var"));
  const auto v_xloc = al_if(al_truthy(v_var_p), [&]() { return xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr); }, [&]() { return nullptr; });
  const auto vg = al_if(al_truthy(v_var_p), [&]() { return xa_be_x64_op_gpr_id(v_xloc); }, [&]() { return int64_t{-1}; });
  const auto vx = al_if(al_truthy(v_var_p), [&]() { return xa_be_x64_op_xmm_id(v_xloc); }, [&]() { return int64_t{-1}; });
  const auto st1 = [&]() -> AlVal {
    if (al_equal(ty, "f64")) {
      if (vx >= int64_t{0}) {
        return xa_be_x64_emit(al_list(int64_t{96}, base_reg, disp, vx), st);
      } else {
        const auto t0 = xa_be_x64_pick_xmm_temp(fr, nullptr);
        const auto tmp1 = xa_be_x64_fr_tmp1(fr);
        [[maybe_unused]] const auto _x_th_1 = st;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit_xmm_tmp_save(fr, int64_t{5}, tmp1, t0, _x_th_1);
        [[maybe_unused]] const auto _x_th_3 = xa_be_x64_load_op_xmm(op_val, t0, loc_map, vmap, fr, data_map, _x_th_2);
        [[maybe_unused]] const auto _x_th_4 = xa_be_x64_emit(al_list(int64_t{96}, base_reg, disp, t0), _x_th_3);
        return xa_be_x64_emit_xmm_tmp_rest(fr, t0, int64_t{5}, tmp1, _x_th_4);
      }
    } else if (al_equal(ty, "f32")) {
      const auto need_cvt = ((!al_truthy(v_var_p)) && (!(al_eq(xa_air_v_op_tag(op_val), al_sym("imm-i")))));
      if ((vx >= int64_t{0}) && (!al_truthy(need_cvt))) {
        return xa_be_x64_emit(al_list(int64_t{115}, base_reg, disp, vx), st);
      } else {
        const auto t0 = xa_be_x64_pick_xmm_temp(fr, nullptr);
        const auto tmp1 = xa_be_x64_fr_tmp1(fr);
        const auto s0 = xa_be_x64_emit_xmm_tmp_save(fr, int64_t{5}, tmp1, t0, st);
        const auto s1 = xa_be_x64_load_op_xmm(op_val, t0, loc_map, vmap, fr, data_map, s0);
        const auto s2 = al_if(al_truthy(need_cvt), [&]() { return xa_be_x64_emit(al_list(int64_t{117}, t0, t0), s1); }, [&]() { return s1; });
        [[maybe_unused]] const auto _x_th_1 = s2;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{115}, base_reg, disp, t0), _x_th_1);
        return xa_be_x64_emit_xmm_tmp_rest(fr, t0, int64_t{5}, tmp1, _x_th_2);
      }
    } else if (al_equal(ty, "b1")) {
      if (!(base_reg == int64_t{11})) {
        [[maybe_unused]] const auto _x_th_1 = st;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(
          op_val,
          int64_t{11},
          loc_map,
          vmap,
          fr,
          nullptr,
          data_map,
          _x_th_1
        );
        [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(al_list(int64_t{28}, int64_t{11}, int64_t{11}), _x_th_2);
        [[maybe_unused]] const auto _x_th_4 = xa_be_x64_emit(al_list(int64_t{140}, "ne", int64_t{11}), _x_th_3);
        [[maybe_unused]] const auto _x_th_5 = xa_be_x64_emit(al_list(int64_t{141}, int64_t{11}), _x_th_4);
        return xa_be_x64_emit(al_list(int64_t{39}, base_reg, disp, int64_t{11}), _x_th_5);
      } else {
        const auto t0 = xa_be_x64_pick_gpr_temp(al_list(base_reg));
        const auto tmp1 = xa_be_x64_fr_tmp1(fr);
        [[maybe_unused]] const auto _x_th_1 = st;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{3}, int64_t{5}, tmp1, t0), _x_th_1);
        [[maybe_unused]] const auto _x_th_3 = xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, nullptr, data_map, _x_th_2);
        [[maybe_unused]] const auto _x_th_4 = xa_be_x64_emit(al_list(int64_t{28}, t0, t0), _x_th_3);
        [[maybe_unused]] const auto _x_th_5 = xa_be_x64_emit(al_list(int64_t{140}, "ne", t0), _x_th_4);
        [[maybe_unused]] const auto _x_th_6 = xa_be_x64_emit(al_list(int64_t{141}, t0), _x_th_5);
        [[maybe_unused]] const auto _x_th_7 = xa_be_x64_emit(al_list(int64_t{39}, base_reg, disp, t0), _x_th_6);
        return xa_be_x64_emit(al_list(int64_t{2}, t0, int64_t{5}, tmp1), _x_th_7);
      }
    } else if (al_equal(ty, "i8")) {
      if (vg >= int64_t{0}) {
        return xa_be_x64_emit(al_list(int64_t{39}, base_reg, disp, vg), st);
      } else if (!(base_reg == int64_t{11})) {
        [[maybe_unused]] const auto _x_th_1 = st;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(
          op_val,
          int64_t{11},
          loc_map,
          vmap,
          fr,
          nullptr,
          data_map,
          _x_th_1
        );
        return xa_be_x64_emit(al_list(int64_t{39}, base_reg, disp, int64_t{11}), _x_th_2);
      } else {
        const auto t0 = xa_be_x64_pick_gpr_temp(al_list(base_reg));
        const auto tmp1 = xa_be_x64_fr_tmp1(fr);
        [[maybe_unused]] const auto _x_th_1 = st;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{3}, int64_t{5}, tmp1, t0), _x_th_1);
        [[maybe_unused]] const auto _x_th_3 = xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, nullptr, data_map, _x_th_2);
        [[maybe_unused]] const auto _x_th_4 = xa_be_x64_emit(al_list(int64_t{39}, base_reg, disp, t0), _x_th_3);
        return xa_be_x64_emit(al_list(int64_t{2}, t0, int64_t{5}, tmp1), _x_th_4);
      }
    } else if (al_equal(ty, "i16")) {
      if (vg >= int64_t{0}) {
        return xa_be_x64_emit(al_list(int64_t{144}, base_reg, disp, vg), st);
      } else if (!(base_reg == int64_t{11})) {
        [[maybe_unused]] const auto _x_th_1 = st;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(
          op_val,
          int64_t{11},
          loc_map,
          vmap,
          fr,
          nullptr,
          data_map,
          _x_th_1
        );
        return xa_be_x64_emit(al_list(int64_t{144}, base_reg, disp, int64_t{11}), _x_th_2);
      } else {
        const auto t0 = xa_be_x64_pick_gpr_temp(al_list(base_reg));
        const auto tmp1 = xa_be_x64_fr_tmp1(fr);
        [[maybe_unused]] const auto _x_th_1 = st;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{3}, int64_t{5}, tmp1, t0), _x_th_1);
        [[maybe_unused]] const auto _x_th_3 = xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, nullptr, data_map, _x_th_2);
        [[maybe_unused]] const auto _x_th_4 = xa_be_x64_emit(al_list(int64_t{144}, base_reg, disp, t0), _x_th_3);
        return xa_be_x64_emit(al_list(int64_t{2}, t0, int64_t{5}, tmp1), _x_th_4);
      }
    } else if (al_equal(ty, "i32")) {
      if (vg >= int64_t{0}) {
        return xa_be_x64_emit(al_list(int64_t{136}, base_reg, disp, vg), st);
      } else if (!(base_reg == int64_t{11})) {
        [[maybe_unused]] const auto _x_th_1 = st;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(
          op_val,
          int64_t{11},
          loc_map,
          vmap,
          fr,
          nullptr,
          data_map,
          _x_th_1
        );
        return xa_be_x64_emit(al_list(int64_t{136}, base_reg, disp, int64_t{11}), _x_th_2);
      } else {
        const auto t0 = xa_be_x64_pick_gpr_temp(al_list(base_reg));
        const auto tmp1 = xa_be_x64_fr_tmp1(fr);
        [[maybe_unused]] const auto _x_th_1 = st;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{3}, int64_t{5}, tmp1, t0), _x_th_1);
        [[maybe_unused]] const auto _x_th_3 = xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, nullptr, data_map, _x_th_2);
        [[maybe_unused]] const auto _x_th_4 = xa_be_x64_emit(al_list(int64_t{136}, base_reg, disp, t0), _x_th_3);
        return xa_be_x64_emit(al_list(int64_t{2}, t0, int64_t{5}, tmp1), _x_th_4);
      }
    } else if (al_truthy(sc_p)) {
      if (!(base_reg == int64_t{11})) {
        [[maybe_unused]] const auto _x_th_1 = st;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(
          op_val,
          int64_t{11},
          loc_map,
          vmap,
          fr,
          nullptr,
          data_map,
          _x_th_1
        );
        return xa_be_x64_emit(al_list(int64_t{73}, base_reg, disp, int64_t{11}), _x_th_2);
      } else {
        const auto t0 = xa_be_x64_pick_gpr_temp(al_list(base_reg));
        const auto tmp1 = xa_be_x64_fr_tmp1(fr);
        [[maybe_unused]] const auto _x_th_1 = st;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{3}, int64_t{5}, tmp1, t0), _x_th_1);
        [[maybe_unused]] const auto _x_th_3 = xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, nullptr, data_map, _x_th_2);
        [[maybe_unused]] const auto _x_th_4 = xa_be_x64_emit(al_list(int64_t{73}, base_reg, disp, t0), _x_th_3);
        return xa_be_x64_emit(al_list(int64_t{2}, t0, int64_t{5}, tmp1), _x_th_4);
      }
    } else {
      if (vg >= int64_t{0}) {
        return xa_be_x64_emit(al_list(int64_t{3}, base_reg, disp, vg), st);
      } else {
        const auto imm32 = xa_be_x64_const_i32_if_ok(op_val, nullptr, data_map);
        if (!al_is_null(imm32)) {
          return xa_be_x64_emit(al_list(int64_t{142}, base_reg, disp, imm32), st);
        } else if (!(base_reg == int64_t{11})) {
          [[maybe_unused]] const auto _x_th_1 = st;
          [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(
            op_val,
            int64_t{11},
            loc_map,
            vmap,
            fr,
            nullptr,
            data_map,
            _x_th_1
          );
          return xa_be_x64_emit(al_list(int64_t{3}, base_reg, disp, int64_t{11}), _x_th_2);
        } else {
          const auto t0 = xa_be_x64_pick_gpr_temp(al_list(base_reg));
          const auto tmp1 = xa_be_x64_fr_tmp1(fr);
          [[maybe_unused]] const auto _x_th_1 = st;
          [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{3}, int64_t{5}, tmp1, t0), _x_th_1);
          [[maybe_unused]] const auto _x_th_3 = xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, nullptr, data_map, _x_th_2);
          [[maybe_unused]] const auto _x_th_4 = xa_be_x64_emit(al_list(int64_t{3}, base_reg, disp, t0), _x_th_3);
          return xa_be_x64_emit(al_list(int64_t{2}, t0, int64_t{5}, tmp1), _x_th_4);
        }
      }
    }
  }();
  if (al_truthy(sc_p) &&
    (al_equal(ty, "b1") ||
      al_equal(ty, "i8") ||
      al_equal(ty, "i16") ||
      al_equal(ty, "i32") ||
      al_equal(ty, "f32") ||
      al_equal(ty, "f64"))) {
    return xa_be_x64_emit_sc_fence(fr, st1);
  } else {
    return st1;
  }
}

/// Lower l.store / l.store.vol / l.store.rel / l.store.sc using direct [base+disp32] or an address temp.
[[nodiscard]] AlVal xa_be_x64_emit_store(auto args, auto sc_p, auto loc_map, auto vmap, auto fr, auto data_map, auto st) {
  const auto has_ty = (al_is_pair(args) && al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-type")));
  const auto rem = al_if(al_truthy(has_ty), [&]() { return al_tail(args); }, [&]() { return args; });
  const auto op_base = al_nth(int64_t{0}, rem);
  const auto op_off = al_nth(int64_t{1}, rem);
  const auto op_val = al_nth(int64_t{2}, rem);
  const auto mty = al_str([&]() -> AlVal {
    if (al_truthy(has_ty)) {
      return xa_air_v_op_arg1(al_head(args));
    } else if (al_eq(xa_air_v_op_tag(op_val), al_sym("var"))) {
      if (al_is_null(xa_air_ra_vmap_get(vmap, xa_air_v_op_arg1(op_val)))) {
        return "i64";
      } else {
        return "val";
      }
    } else {
      return "i64";
    }
  }());
  const auto b_var_p = al_eq(xa_air_v_op_tag(op_base), al_sym("var"));
  const auto b_xloc = al_if(al_truthy(b_var_p), [&]() { return xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr); }, [&]() { return nullptr; });
  const auto bg = al_if(al_truthy(b_var_p), [&]() { return xa_be_x64_op_gpr_id(b_xloc); }, [&]() { return int64_t{-1}; });
  const auto off_imm_p = al_and(
    al_eq(xa_air_v_op_tag(op_off), al_sym("imm-i")),
    [&]() -> AlVal {
      return xa_be_x64_i32_fits(xa_air_v_op_arg1(op_off));
    }
  );
  const auto o_var_p = al_eq(xa_air_v_op_tag(op_off), al_sym("var"));
  const auto og = al_if(al_truthy(o_var_p), [&]() { return xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_off), loc_map, vmap, fr)); }, [&]() { return int64_t{-1}; });
  const auto v_var_p = al_eq(xa_air_v_op_tag(op_val), al_sym("var"));
  const auto v_xloc = al_if(al_truthy(v_var_p), [&]() { return xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr); }, [&]() { return nullptr; });
  const auto vg = al_if(al_truthy(v_var_p), [&]() { return xa_be_x64_op_gpr_id(v_xloc); }, [&]() { return int64_t{-1}; });
  if ((bg >= int64_t{0}) && al_truthy(off_imm_p)) {
    return xa_be_x64_store_to_mem(
      mty,
      bg,
      xa_air_v_op_arg1(op_off),
      op_val,
      sc_p,
      loc_map,
      vmap,
      fr,
      data_map,
      st
    );
  } else if ((!al_truthy(sc_p)) &&
    al_equal(mty, "i8") &&
    (al_truthy(xa_be_x64_sib_regs_ok_p(bg, og)) || al_truthy(xa_be_x64_sib_regs_ok_p(og, bg)))) {
    const auto swap_bo = (!(al_truthy(xa_be_x64_sib_regs_ok_p(bg, og))));
    const auto sb = al_if(al_truthy(swap_bo), [&]() { return og; }, [&]() { return bg; });
    const auto si = al_if(al_truthy(swap_bo), [&]() { return bg; }, [&]() { return og; });
    if (vg >= int64_t{0}) {
      return xa_be_x64_emit(al_list(int64_t{41}, sb, si, vg), st);
    } else {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(
        op_val,
        int64_t{11},
        loc_map,
        vmap,
        fr,
        nullptr,
        data_map,
        _x_th_1
      );
      return xa_be_x64_emit(al_list(int64_t{41}, sb, si, int64_t{11}), _x_th_2);
    }
  } else if ((!al_truthy(sc_p)) &&
    al_truthy(xa_be_x64_w64_p(mty)) &&
    (al_truthy(xa_be_x64_sib_regs_ok_p(bg, og)) || al_truthy(xa_be_x64_sib_regs_ok_p(og, bg)))) {
    const auto swap_bo = (!(al_truthy(xa_be_x64_sib_regs_ok_p(bg, og))));
    const auto sb = al_if(al_truthy(swap_bo), [&]() { return og; }, [&]() { return bg; });
    const auto si = al_if(al_truthy(swap_bo), [&]() { return bg; }, [&]() { return og; });
    if (vg >= int64_t{0}) {
      return xa_be_x64_emit(al_list(int64_t{188}, sb, si, vg), st);
    } else {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(
        op_val,
        int64_t{11},
        loc_map,
        vmap,
        fr,
        nullptr,
        data_map,
        _x_th_1
      );
      return xa_be_x64_emit(al_list(int64_t{188}, sb, si, int64_t{11}), _x_th_2);
    }
  } else if ((!al_truthy(sc_p)) &&
    (!(al_equal(mty, "b1"))) &&
    ((vg >= int64_t{0}) ||
      (al_truthy(xa_be_x64_w64_p(mty)) &&
        (!(al_is_null(xa_be_x64_const_i32_if_ok(op_val, nullptr, data_map))))))) {
    const auto disp = al_if(al_truthy(off_imm_p), [&]() { return xa_air_v_op_arg1(op_off); }, [&]() { return int64_t{0}; });
    const auto st1 = al_if(al_truthy(off_imm_p), [&]() { return xa_be_x64_load_op_gpr(op_base, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, st); }, [&]() { return xa_be_x64_emit_addr_add(int64_t{11}, op_base, op_off, loc_map, vmap, fr, data_map, st); });
    return xa_be_x64_store_to_mem(
      mty,
      int64_t{11},
      disp,
      op_val,
      nullptr,
      loc_map,
      vmap,
      fr,
      data_map,
      st1
    );
  } else {
    const auto areg = xa_be_x64_pick_gpr_temp(al_if((vg >= int64_t{0}), [&]() { return al_list(vg); }, [&]() { return nullptr; }));
    const auto tmp0 = xa_be_x64_fr_tmp0(fr);
    const auto disp = al_if(al_truthy(off_imm_p), [&]() { return xa_air_v_op_arg1(op_off); }, [&]() { return int64_t{0}; });
    const auto st0 = xa_be_x64_emit(al_list(int64_t{3}, int64_t{5}, tmp0, areg), st);
    const auto st1 = al_if(al_truthy(off_imm_p), [&]() { return xa_be_x64_load_op_gpr(op_base, areg, loc_map, vmap, fr, nullptr, data_map, st0); }, [&]() { return xa_be_x64_emit_addr_add(areg, op_base, op_off, loc_map, vmap, fr, data_map, st0); });
    [[maybe_unused]] const auto _x_th_1 = st1;
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_store_to_mem(
      mty,
      areg,
      disp,
      op_val,
      sc_p,
      loc_map,
      vmap,
      fr,
      data_map,
      _x_th_1
    );
    return xa_be_x64_emit(al_list(int64_t{2}, areg, int64_t{5}, tmp0), _x_th_2);
  }
}

/// Compute indexed byte address `base + idx * scale + disp` into areg without clobbering live vregs.
[[nodiscard]] AlVal xa_be_x64_emit_idx_addr_clean(auto areg, auto op_base, auto op_idx, auto op_sc, auto op_disp, auto loc_map, auto vmap, auto fr, auto data_map, auto st) {
  const auto b_var_p = al_eq(xa_air_v_op_tag(op_base), al_sym("var"));
  const auto bg = al_if(al_truthy(b_var_p), [&]() { return xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr)); }, [&]() { return int64_t{-1}; });
  const auto sc_var_p = ((!al_is_null(op_sc)) && al_eq(xa_air_v_op_tag(op_sc), al_sym("var")));
  const auto sg = al_if(al_truthy(sc_var_p), [&]() { return xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_sc), loc_map, vmap, fr)); }, [&]() { return int64_t{-1}; });
  const auto disp_var_p = ((!al_is_null(op_disp)) && al_eq(xa_air_v_op_tag(op_disp), al_sym("var")));
  const auto dg = al_if(al_truthy(disp_var_p), [&]() { return xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_disp), loc_map, vmap, fr)); }, [&]() { return int64_t{-1}; });
  const auto sc_imm_p = ((!al_is_null(op_sc)) && al_eq(xa_air_v_op_tag(op_sc), al_sym("imm-i")));
  const auto sc_val = [&]() -> AlVal {
    if (al_is_null(op_sc)) {
      return int64_t{8};
    } else if (al_truthy(sc_imm_p)) {
      return xa_air_v_op_arg1(op_sc);
    } else {
      return int64_t{-1};
    }
  }();
  const auto disp_imm_ok = al_or(
    al_is_null(op_disp),
    [&]() -> AlVal {
      return al_and(
        al_eq(xa_air_v_op_tag(op_disp), al_sym("imm-i")),
        [&]() -> AlVal {
          return xa_be_x64_i32_fits(xa_air_v_op_arg1(op_disp));
        }
      );
    }
  );
  const auto disp_val = [&]() -> AlVal {
    if (al_is_null(op_disp)) {
      return int64_t{0};
    } else if (al_truthy(disp_imm_ok)) {
      return xa_air_v_op_arg1(op_disp);
    } else {
      return int64_t{0};
    }
  }();
  const auto lsc = [&]() -> AlVal {
    if (sc_val == int64_t{1}) {
      return int64_t{0};
    } else if (sc_val == int64_t{2}) {
      return int64_t{1};
    } else if (sc_val == int64_t{4}) {
      return int64_t{2};
    } else if (sc_val == int64_t{8}) {
      return int64_t{3};
    } else {
      return int64_t{-1};
    }
  }();
  const auto use_r11_t0 = al_and(
    (!(areg == int64_t{11})),
    [&]() -> AlVal {
      return al_and(
        (!(bg == int64_t{11})),
        [&]() -> AlVal {
          return al_and(
            (sc_val >= int64_t{0}),
            [&]() -> AlVal {
              return al_and(xa_be_x64_i32_fits(sc_val), [&]() -> AlVal { return disp_imm_ok; });
            }
          );
        }
      );
    }
  );
  if ((bg >= int64_t{0}) &&
    (!(bg == int64_t{11})) &&
    (lsc >= int64_t{0}) &&
    al_truthy(disp_imm_ok)) {
    [[maybe_unused]] const auto _x_th_1 = st;
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(
      op_idx,
      int64_t{11},
      loc_map,
      vmap,
      fr,
      nullptr,
      data_map,
      _x_th_1
    );
    return xa_be_x64_emit(al_list(int64_t{148}, areg, bg, int64_t{11}, lsc, disp_val), _x_th_2);
  } else {
    const auto forb0 = al_if((bg >= int64_t{0}), [&]() { return al_list(areg, bg); }, [&]() { return al_list(areg); });
    const auto forb1 = al_if((sg >= int64_t{0}), [&]() { return al_cons(sg, forb0); }, [&]() { return forb0; });
    const auto forb = al_if((dg >= int64_t{0}), [&]() { return al_cons(dg, forb1); }, [&]() { return forb1; });
    const auto t0 = al_if(al_truthy(use_r11_t0), [&]() { return int64_t{11}; }, [&]() { return xa_be_x64_pick_gpr_temp(forb); });
    const auto tmp1 = xa_be_x64_fr_tmp1(fr);
    const auto st0 = al_if(al_truthy(use_r11_t0), [&]() { return st; }, [&]() { return xa_be_x64_emit(al_list(int64_t{3}, int64_t{5}, tmp1, t0), st); });
    const auto st1 = xa_be_x64_load_op_gpr(op_idx, t0, loc_map, vmap, fr, nullptr, data_map, st0);
    const auto st2 = [&]() -> AlVal {
      if (sc_val == int64_t{1}) {
        return st1;
      } else if (sc_val == int64_t{2}) {
        return xa_be_x64_emit(al_list(int64_t{34}, t0, int64_t{1}), st1);
      } else if (sc_val == int64_t{4}) {
        return xa_be_x64_emit(al_list(int64_t{34}, t0, int64_t{2}), st1);
      } else if (sc_val == int64_t{8}) {
        return xa_be_x64_emit(al_list(int64_t{34}, t0, int64_t{3}), st1);
      } else if ((sc_val >= int64_t{0}) && al_truthy(xa_be_x64_i32_fits(sc_val))) {
        return xa_be_x64_emit(al_list(int64_t{77}, t0, t0, sc_val), st1);
      } else {
        [[maybe_unused]] const auto _x_th_1 = st1;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(op_sc, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, _x_th_1);
        return xa_be_x64_emit(al_list(int64_t{37}, t0, int64_t{11}), _x_th_2);
      }
    }();
    const auto st3 = [&]() -> AlVal {
      if ((!al_is_null(op_disp)) && (!al_truthy(disp_imm_ok))) {
        [[maybe_unused]] const auto _x_th_1 = st2;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(
          op_disp,
          int64_t{11},
          loc_map,
          vmap,
          fr,
          nullptr,
          data_map,
          _x_th_1
        );
        return xa_be_x64_emit(al_list(int64_t{23}, t0, int64_t{11}), _x_th_2);
      } else {
        return st2;
      }
    }();
    const auto st4 = [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = st3;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_load_op_gpr(op_base, areg, loc_map, vmap, fr, nullptr, data_map, _x_th_1);
      return xa_be_x64_emit(al_list(int64_t{23}, areg, t0), _x_th_2);
    }();
    const auto st5 = al_if((al_truthy(disp_imm_ok) && (!(disp_val == int64_t{0}))), [&]() { return xa_be_x64_emit(al_list(int64_t{11}, areg, disp_val), st4); }, [&]() { return st4; });
    if (al_truthy(use_r11_t0)) {
      return st5;
    } else {
      return xa_be_x64_emit(al_list(int64_t{2}, t0, int64_t{5}, tmp1), st5);
    }
  }
}

/// Extract an optional disp32 displacement for x86-64 SIB addressing, or nil if dynamic/out-of-range.
[[nodiscard]] AlVal xa_be_x64_sib_disp_val(auto op_disp) {
  if (al_is_null(op_disp)) {
    return int64_t{0};
  } else if (al_eq(xa_air_v_op_tag(op_disp), al_sym("imm-i")) &&
    al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(op_disp)))) {
    return xa_air_v_op_arg1(op_disp);
  } else {
    return nullptr;
  }
}

/// Extract an immediate index scale factor (default 8 when omitted), or -1 if dynamic.
[[nodiscard]] AlVal xa_be_x64_imm_scale(auto op_sc) {
  if (al_is_null(op_sc)) {
    return int64_t{8};
  } else if (al_eq(xa_air_v_op_tag(op_sc), al_sym("imm-i"))) {
    return xa_air_v_op_arg1(op_sc);
  } else {
    return int64_t{-1};
  }
}

/// Verify base/index GPRs are valid for direct x86-64 SIB encoding (rejecting r11 scratch and an rsp index).
[[nodiscard]] AlVal xa_be_x64_sib_regs_ok_p(auto bg, auto ig) {
  return ((bg >= int64_t{0}) &&
    (!(bg == int64_t{11})) &&
    (ig >= int64_t{0}) &&
    (!(ig == int64_t{11})) &&
    (!(ig == int64_t{4})));
}

/// Whether an immediate index scale has a register-only address form in xa-be-x64-emit-lea-scaled.
[[nodiscard]] AlVal xa_be_x64_lea_scale_p(auto sc) {
  return ((sc == int64_t{1}) ||
    (sc == int64_t{2}) ||
    (sc == int64_t{4}) ||
    (sc == int64_t{8}) ||
    (sc == int64_t{16}));
}

/// r11 = bg + ig * sc for register-resident base and index (one lea-sib; scale 16 doubles the index first), so an
/// indexed f64/f32 access needs no saved temporary.
[[nodiscard]] AlVal xa_be_x64_emit_lea_scaled(auto bg, auto ig, auto sc, auto st) {
  if (sc == int64_t{16}) {
    [[maybe_unused]] const auto _x_th_1 = st;
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(
      al_list(int64_t{148}, int64_t{11}, ig, ig, int64_t{0}, int64_t{0}),
      _x_th_1
    );
    return xa_be_x64_emit(
      al_list(int64_t{148}, int64_t{11}, bg, int64_t{11}, int64_t{3}, int64_t{0}),
      _x_th_2
    );
  } else {
    return xa_be_x64_emit(
      al_list(
        int64_t{148},
        int64_t{11},
        bg,
        ig,
        [&]() -> AlVal {
          if (sc == int64_t{1}) {
            return int64_t{0};
          } else if (sc == int64_t{2}) {
            return int64_t{1};
          } else if (sc == int64_t{4}) {
            return int64_t{2};
          } else {
            return int64_t{3};
          }
        }(),
        int64_t{0}
      ),
      st
    );
  }
}

/// Lower indexed l.loadx using direct x86-64 SIB loads (scales 1/4/8) when legal, else clean address calc.
[[nodiscard]] AlVal xa_be_x64_emit_loadx_ex(auto dst_xloc, auto args, auto dty, auto zext_p, auto loc_map, auto vmap, auto fr, auto data_map, auto st) {
  const auto has_ty = (al_is_pair(args) && al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-type")));
  const auto mty = al_str(al_if(al_truthy(has_ty), [&]() { return xa_air_v_op_arg1(al_head(args)); }, [&]() { return dty; }));
  const auto rem = al_if(al_truthy(has_ty), [&]() { return al_tail(args); }, [&]() { return args; });
  const auto op_base = al_nth(int64_t{0}, rem);
  const auto op_idx = al_nth(int64_t{1}, rem);
  const auto nrem = xa_list_len(rem);
  const auto op_sc = al_if((nrem >= int64_t{3}), [&]() { return al_nth(int64_t{2}, rem); }, [&]() { return nullptr; });
  const auto op_disp = al_if((nrem >= int64_t{4}), [&]() { return al_nth(int64_t{3}, rem); }, [&]() { return nullptr; });
  const auto dg = xa_be_x64_op_gpr_id(dst_xloc);
  const auto bg = al_if(al_eq(xa_air_v_op_tag(op_base), al_sym("var")), [&]() { return xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr)); }, [&]() { return int64_t{-1}; });
  const auto ig = al_if(al_eq(xa_air_v_op_tag(op_idx), al_sym("var")), [&]() { return xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_idx), loc_map, vmap, fr)); }, [&]() { return int64_t{-1}; });
  const auto sc_val = xa_be_x64_imm_scale(op_sc);
  const auto disp_val = xa_be_x64_sib_disp_val(op_disp);
  const auto sib_both = xa_be_x64_sib_regs_ok_p(bg, ig);
  const auto sib_load_idx = ((!al_truthy(sib_both)) &&
    (bg >= int64_t{0}) &&
    (!(bg == int64_t{11})) &&
    (ig < int64_t{0}));
  const auto sib_load_base = ((!al_truthy(sib_both)) &&
    (bg < int64_t{0}) &&
    (ig >= int64_t{0}) &&
    (!(ig == int64_t{11})) &&
    (!((ig & int64_t{7}) == int64_t{4})));
  const auto sib_ok = al_and(
    (!al_is_null(disp_val)),
    [&]() -> AlVal {
      return al_or(
        sib_both,
        [&]() -> AlVal {
          return al_or(sib_load_idx, [&]() -> AlVal { return sib_load_base; });
        }
      );
    }
  );
  const auto sib_b = al_if(al_truthy(sib_load_base), [&]() { return int64_t{11}; }, [&]() { return bg; });
  const auto sib_i = al_if(al_truthy(sib_load_idx), [&]() { return int64_t{11}; }, [&]() { return ig; });
  if (al_truthy(sib_ok) &&
    (sc_val == int64_t{8}) &&
    (al_equal(mty, "i64") || al_equal(mty, "val") || al_equal(mty, "ptr"))) {
    const auto rd = al_if((dg >= int64_t{0}), [&]() { return dg; }, [&]() { return int64_t{11}; });
    const auto st0 = [&]() -> AlVal {
      if (al_truthy(sib_load_idx)) {
        return xa_be_x64_load_op_gpr(op_idx, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, st);
      } else if (al_truthy(sib_load_base)) {
        return xa_be_x64_load_op_gpr(op_base, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, st);
      } else {
        return st;
      }
    }();
    [[maybe_unused]] const auto _x_th_1 = st0;
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(
      al_if((disp_val == int64_t{0}), [&]() { return al_list(int64_t{44}, rd, sib_b, sib_i); }, [&]() { return al_list(int64_t{44}, rd, sib_b, sib_i, disp_val); }),
      _x_th_1
    );
    return xa_be_x64_store_gpr(dst_xloc, rd, _x_th_2);
  } else if (al_truthy(sib_ok) && (sc_val == int64_t{1}) && al_truthy(xa_be_x64_w64_p(mty))) {
    const auto rd = al_if((dg >= int64_t{0}), [&]() { return dg; }, [&]() { return int64_t{11}; });
    const auto st0 = [&]() -> AlVal {
      if (al_truthy(sib_load_idx)) {
        return xa_be_x64_load_op_gpr(op_idx, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, st);
      } else if (al_truthy(sib_load_base)) {
        return xa_be_x64_load_op_gpr(op_base, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, st);
      } else {
        return st;
      }
    }();
    [[maybe_unused]] const auto _x_th_1 = st0;
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(
      al_if((disp_val == int64_t{0}), [&]() { return al_list(int64_t{187}, rd, sib_b, sib_i); }, [&]() { return al_list(int64_t{187}, rd, sib_b, sib_i, disp_val); }),
      _x_th_1
    );
    return xa_be_x64_store_gpr(dst_xloc, rd, _x_th_2);
  } else if (al_truthy(sib_ok) && (sc_val == int64_t{4}) && al_equal(mty, "i32")) {
    const auto rd = al_if((dg >= int64_t{0}), [&]() { return dg; }, [&]() { return int64_t{11}; });
    const auto opc = (al_truthy(zext_p) ? int64_t{42} : int64_t{120});
    const auto st0 = [&]() -> AlVal {
      if (al_truthy(sib_load_idx)) {
        return xa_be_x64_load_op_gpr(op_idx, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, st);
      } else if (al_truthy(sib_load_base)) {
        return xa_be_x64_load_op_gpr(op_base, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, st);
      } else {
        return st;
      }
    }();
    [[maybe_unused]] const auto _x_th_1 = st0;
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(
      al_if((disp_val == int64_t{0}), [&]() { return al_list(opc, rd, sib_b, sib_i); }, [&]() { return al_list(opc, rd, sib_b, sib_i, disp_val); }),
      _x_th_1
    );
    return xa_be_x64_store_gpr(dst_xloc, rd, _x_th_2);
  } else if (al_truthy(sib_ok) &&
    (sc_val == int64_t{1}) &&
    (al_equal(mty, "i32") || (al_truthy(zext_p) && al_equal(mty, "i16")))) {
    const auto rd = al_if((dg >= int64_t{0}), [&]() { return dg; }, [&]() { return int64_t{11}; });
    const auto opc = (al_equal(mty, "i16") ? int64_t{246} : int64_t{247});
    const auto st0 = [&]() -> AlVal {
      if (al_truthy(sib_load_idx)) {
        return xa_be_x64_load_op_gpr(op_idx, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, st);
      } else if (al_truthy(sib_load_base)) {
        return xa_be_x64_load_op_gpr(op_base, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, st);
      } else {
        return st;
      }
    }();
    const auto st1 = xa_be_x64_emit(
      al_if((disp_val == int64_t{0}), [&]() { return al_list(opc, rd, sib_b, sib_i); }, [&]() { return al_list(opc, rd, sib_b, sib_i, disp_val); }),
      st0
    );
    const auto st2 = al_if(al_truthy(zext_p), [&]() { return st1; }, [&]() { return xa_be_x64_wrap_reg_width(rd, "i32", true, st1); });
    return xa_be_x64_store_gpr(dst_xloc, rd, st2);
  } else if (al_truthy(sib_ok) && (sc_val == int64_t{1}) && al_equal(mty, "i8")) {
    const auto rd = al_if((dg >= int64_t{0}), [&]() { return dg; }, [&]() { return int64_t{11}; });
    const auto st0 = [&]() -> AlVal {
      if (al_truthy(sib_load_idx)) {
        return xa_be_x64_load_op_gpr(op_idx, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, st);
      } else if (al_truthy(sib_load_base)) {
        return xa_be_x64_load_op_gpr(op_base, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, st);
      } else {
        return st;
      }
    }();
    if (al_truthy(zext_p)) {
      [[maybe_unused]] const auto _x_th_1 = st0;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(
        al_if((disp_val == int64_t{0}), [&]() { return al_list(int64_t{40}, rd, sib_b, sib_i); }, [&]() { return al_list(int64_t{40}, rd, sib_b, sib_i, disp_val); }),
        _x_th_1
      );
      return xa_be_x64_store_gpr(dst_xloc, rd, _x_th_2);
    } else {
      [[maybe_unused]] const auto _x_th_1 = st0;
      [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(
        al_if((disp_val == int64_t{0}), [&]() { return al_list(int64_t{40}, rd, sib_b, sib_i); }, [&]() { return al_list(int64_t{40}, rd, sib_b, sib_i, disp_val); }),
        _x_th_1
      );
      [[maybe_unused]] const auto _x_th_3 = xa_be_x64_wrap_reg_width(rd, "i8", true, _x_th_2);
      return xa_be_x64_store_gpr(dst_xloc, rd, _x_th_3);
    }
  } else if (al_truthy(sib_ok) && (sc_val == int64_t{1}) && al_equal(mty, "b1") && (dg >= int64_t{0})) {
    const auto st0 = [&]() -> AlVal {
      if (al_truthy(sib_load_idx)) {
        return xa_be_x64_load_op_gpr(op_idx, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, st);
      } else if (al_truthy(sib_load_base)) {
        return xa_be_x64_load_op_gpr(op_base, int64_t{11}, loc_map, vmap, fr, nullptr, data_map, st);
      } else {
        return st;
      }
    }();
    [[maybe_unused]] const auto _x_th_1 = st0;
    [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(
      al_if((disp_val == int64_t{0}), [&]() { return al_list(int64_t{40}, dg, sib_b, sib_i); }, [&]() { return al_list(int64_t{40}, dg, sib_b, sib_i, disp_val); }),
      _x_th_1
    );
    [[maybe_unused]] const auto _x_th_3 = xa_be_x64_emit(al_list(int64_t{28}, dg, dg), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_be_x64_emit(al_list(int64_t{140}, "ne", dg), _x_th_3);
    return xa_be_x64_emit(al_list(int64_t{141}, dg), _x_th_4);
  } else if ((al_equal(mty, "f64") || al_equal(mty, "f32")) &&
    al_truthy(sib_both) &&
    (!al_is_null(disp_val)) &&
    (xa_be_x64_op_xmm_id(dst_xloc) >= int64_t{0}) &&
    ((sc_val == int64_t{1}) ||
      (sc_val == int64_t{2}) ||
      (sc_val == int64_t{4}) ||
      (sc_val == int64_t{8}))) {
    return xa_be_x64_emit(
      al_list(
        (al_equal(mty, "f64") ? int64_t{196} : int64_t{197}),
        xa_be_x64_op_xmm_id(dst_xloc),
        bg,
        ig,
        disp_val,
        [&]() -> AlVal {
          if (sc_val == int64_t{1}) {
            return int64_t{0};
          } else if (sc_val == int64_t{2}) {
            return int64_t{1};
          } else if (sc_val == int64_t{4}) {
            return int64_t{2};
          } else {
            return int64_t{3};
          }
        }()
      ),
      st
    );
  } else if ((al_equal(mty, "f64") || al_equal(mty, "f32")) &&
    al_truthy(sib_both) &&
    (!al_is_null(disp_val)) &&
    al_truthy(xa_be_x64_lea_scale_p(sc_val))) {
    return xa_be_x64_load_from_mem(
      dst_xloc,
      mty,
      int64_t{11},
      disp_val,
      fr,
      xa_be_x64_emit_lea_scaled(bg, ig, sc_val, st)
    );
  } else {
    const auto use_t0 = ((dg < int64_t{0}) && (!(al_equal(mty, "f64"))) && (!(al_equal(mty, "f32"))));
    const auto areg = al_if(al_truthy(use_t0), [&]() { return xa_be_x64_pick_gpr_temp(nullptr); }, [&]() { return int64_t{11}; });
    const auto tmp0 = xa_be_x64_fr_tmp0(fr);
    const auto st0 = al_if(al_truthy(use_t0), [&]() { return xa_be_x64_emit(al_list(int64_t{3}, int64_t{5}, tmp0, areg), st); }, [&]() { return st; });
    const auto lsh = [&]() -> AlVal {
      if (sc_val == int64_t{1}) {
        return int64_t{0};
      } else if (sc_val == int64_t{2}) {
        return int64_t{1};
      } else if (sc_val == int64_t{4}) {
        return int64_t{2};
      } else if (sc_val == int64_t{8}) {
        return int64_t{3};
      } else {
        return int64_t{-1};
      }
    }();
    const auto st1 = [&]() -> AlVal {
      if ((!al_truthy(use_t0)) &&
        al_truthy(sib_both) &&
        (!al_is_null(disp_val)) &&
        (lsh >= int64_t{0})) {
        return xa_be_x64_emit(al_list(int64_t{148}, int64_t{11}, bg, ig, lsh, disp_val), st0);
      } else {
        return xa_be_x64_emit_idx_addr_clean(
          areg,
          op_base,
          op_idx,
          op_sc,
          op_disp,
          loc_map,
          vmap,
          fr,
          data_map,
          st0
        );
      }
    }();
    const auto st2 = [&]() -> AlVal {
      if (al_truthy(zext_p) && al_equal(mty, "i8")) {
        const auto rd = al_if((dg >= int64_t{0}), [&]() { return dg; }, [&]() { return int64_t{11}; });
        [[maybe_unused]] const auto _x_th_1 = st1;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{38}, rd, areg, int64_t{0}), _x_th_1);
        return xa_be_x64_store_gpr(dst_xloc, rd, _x_th_2);
      } else if (al_truthy(zext_p) && al_equal(mty, "i32")) {
        const auto rd = al_if((dg >= int64_t{0}), [&]() { return dg; }, [&]() { return int64_t{11}; });
        [[maybe_unused]] const auto _x_th_1 = st1;
        [[maybe_unused]] const auto _x_th_2 = xa_be_x64_emit(al_list(int64_t{135}, rd, areg, int64_t{0}), _x_th_1);
        return xa_be_x64_store_gpr(dst_xloc, rd, _x_th_2);
      } else if (al_equal(mty, "i16")) {
        return xa_be_x64_load_i16_safe(dst_xloc, areg, int64_t{0}, zext_p, fr, st1);
      } else {
        return xa_be_x64_load_from_mem(dst_xloc, mty, areg, int64_t{0}, fr, st1);
      }
    }();
    if (al_truthy(use_t0)) {
      return xa_be_x64_emit(al_list(int64_t{2}, areg, int64_t{5}, tmp0), st2);
    } else {
      return st2;
    }
  }
}

/// Exact encoded byte size of prologue, nil-fill, and count-store instructions that `xa-be-x64-gcd` and
/// `xa-be-x64-pack-nil-runs` can add, remove, or rewrite, delegated directly to the authoritative encoder `xa-inst-size`.
// local
[[nodiscard]] AlVal xa_be_x64_gcd_os_bytes(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return acc;
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    const auto b = [&]() -> AlVal {
      if ((op == int64_t{20}) ||
        ((op == int64_t{12}) && (al_nth(int64_t{1}, ins) == int64_t{4})) ||
        ((op == int64_t{142}) && (al_nth(int64_t{1}, ins) == int64_t{5})) ||
        ((op == int64_t{4}) &&
          (al_nth(int64_t{1}, ins) == int64_t{11}) &&
          al_equal(al_nth(int64_t{2}, ins), int64_t{7})) ||
        ((op == int64_t{3}) &&
          (al_nth(int64_t{1}, ins) == int64_t{5}) &&
          (al_nth(int64_t{3}, ins) == int64_t{11}))) {
        return xa_inst_size(ins, int64_t{0});
      } else {
        return int64_t{0};
      }
    }();
    return xa_be_x64_gcd_os_bytes(al_tail(xs), al_fx_add(acc, b));
  }
}

/// True when GCD candidate `cand` encodes to strictly fewer bytes than original `ir` after `xa-be-x64-pack-nil-runs`
/// (accounts for `r11`-live unpacked stores, disp8/disp32 offsets, and `push $7` vs `sub rsp` deltas exactly).
[[nodiscard]] AlVal xa_be_x64_gcd_cand_smaller_p(auto ir, auto cand) {
  return (xa_be_x64_gcd_os_bytes(xa_be_x64_pack_nil_runs(cand), int64_t{0}) < xa_be_x64_gcd_os_bytes(xa_be_x64_pack_nil_runs(ir), int64_t{0}));
}

/// True when `ins` is a GC/stack slot nil-fill `(142 5 off 7)` (`off <= -16`; never the `[rbp-8]` frame header!).
// local
[[nodiscard]] AlVal xa_be_x64_nil_store_p(auto ins) {
  return (al_is_pair(ins) &&
    (al_head(ins) == int64_t{142}) &&
    (al_nth(int64_t{1}, ins) == int64_t{5}) &&
    (al_nth(int64_t{2}, ins) <= int64_t{-16}) &&
    al_equal(al_nth(int64_t{3}, ins), int64_t{7}));
}

/// Take consecutive `(142 5 off 7)` stores from `xs`, returning `(list rev-stores count rest)`.
// local
[[nodiscard]] AlVal xa_be_x64_take_nil_run(auto xs, auto acc, auto n) {
  if (al_is_pair(xs) && al_truthy(xa_be_x64_nil_store_p(al_head(xs)))) {
    return xa_be_x64_take_nil_run(al_tail(xs), al_cons(al_head(xs), acc), al_fx_add(n, int64_t{1}));
  } else {
    return al_list(acc, n, xs);
  }
}

/// Collect all defined label names `(0 lbl)` in `xs` into map `m`.
// local
[[nodiscard]] AlVal xa_be_x64_pn_def_lbls(auto xs, auto m) {
  if (al_is_null(xs)) {
    return m;
  } else {
    const auto ins = al_head(xs);
    return xa_be_x64_pn_def_lbls(
      al_tail(xs),
      al_if((al_head(ins) == int64_t{0}), [&]() { return al_put(m, al_nth(int64_t{1}, ins), true); }, [&]() { return m; })
    );
  }
}

/// True when external jump/call target `tgt` is a known SysV/Alien callee whose entry never reads `r11`
/// (excludes `rt_tail_guard*`, `rt_err_i64_r11`, local labels, and unknown custom trampolines).
// local
[[nodiscard]] AlVal xa_be_x64_ext_kills_r11_p(auto tgt, auto lbl_m) {
  return al_and(
    al_is_str(tgt),
    [&]() -> AlVal {
      return al_and(
        (!(al_has(lbl_m, tgt))),
        [&]() -> AlVal {
          return al_and(
            (!(al_equal(tgt, "rt_tail_guard"))),
            [&]() -> AlVal {
              return al_and(
                (!(al_equal(tgt, "rt_tail_guard_chk"))),
                [&]() -> AlVal {
                  return al_and(
                    (!(al_equal(tgt, "rt_err_i64_r11"))),
                    [&]() -> AlVal {
                      return al_or(
                        ((al_len(tgt) >= int64_t{4}) && al_string_eq_at(tgt, int64_t{0}, "xfn_")),
                        [&]() -> AlVal {
                          return al_or(
                            ((al_len(tgt) >= int64_t{3}) && al_string_eq_at(tgt, int64_t{0}, "rt_")),
                            [&]() -> AlVal {
                              return ((al_len(tgt) >= int64_t{6}) && al_string_eq_at(tgt, int64_t{0}, "__air_"));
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

/// Classify one x86-64 MIR instruction's effect on `r11` (reg 11): `'kill` (overwrites without reading),
/// `'none` (neither reads nor requires `r11`), or `'read` (may read `r11`; fails closed on unknown ops, local calls,
/// `rt_tail_guard*`, `rt_err_i64_r11`, and unknown external jumps).
// local
[[nodiscard]] AlVal xa_be_x64_r11_eff(auto ins, auto lbl_m) {
  const auto op = al_head(ins);
  const auto xar_case_k = op;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{0}:
      case int64_t{20}:
      case int64_t{51}:
      case int64_t{75}:
      case int64_t{150}:
      case int64_t{191}:
      case int64_t{267}:
      {
        return al_sym("none");
      }
      case int64_t{5}:
      case int64_t{6}:
      {
        if (al_has(lbl_m, al_nth(int64_t{2}, ins)) ||
          al_truthy(xa_be_x64_zero_arg_trap_p(al_nth(int64_t{2}, ins)))) {
          return al_sym("none");
        } else {
          return al_sym("read");
        }
      }
      case int64_t{7}:
      case int64_t{8}:
      {
        if (al_has(lbl_m, al_nth(int64_t{1}, ins))) {
          return al_sym("none");
        } else if (al_truthy(xa_be_x64_ext_kills_r11_p(al_nth(int64_t{1}, ins), lbl_m))) {
          return al_sym("kill");
        } else {
          return al_sym("read");
        }
      }
      case int64_t{21}:
      {
        return al_sym("kill");
      }
      case int64_t{9}:
      {
        if (al_truthy(xa_be_x64_ext_kills_r11_p(al_nth(int64_t{1}, ins), lbl_m))) {
          return al_sym("kill");
        } else {
          return al_sym("read");
        }
      }
      case int64_t{4}:
      case int64_t{15}:
      case int64_t{16}:
      case int64_t{70}:
      {
        if (al_nth(int64_t{1}, ins) == int64_t{11}) {
          return al_sym("kill");
        } else {
          return al_sym("none");
        }
      }
      case int64_t{163}:
      {
        if ((al_nth(int64_t{1}, ins) == int64_t{11}) && (al_nth(int64_t{2}, ins) == int64_t{11})) {
          return al_sym("kill");
        } else if ((al_nth(int64_t{1}, ins) == int64_t{11}) || (al_nth(int64_t{2}, ins) == int64_t{11})) {
          return al_sym("read");
        } else {
          return al_sym("none");
        }
      }
      case int64_t{1}:
      {
        if (al_nth(int64_t{2}, ins) == int64_t{11}) {
          return al_sym("read");
        } else if (al_nth(int64_t{1}, ins) == int64_t{11}) {
          return al_sym("kill");
        } else {
          return al_sym("none");
        }
      }
      case int64_t{2}:
      case int64_t{14}:
      case int64_t{38}:
      case int64_t{135}:
      case int64_t{143}:
      case int64_t{245}:
      case int64_t{261}:
      {
        if (al_nth(int64_t{2}, ins) == int64_t{11}) {
          return al_sym("read");
        } else if (al_nth(int64_t{1}, ins) == int64_t{11}) {
          return al_sym("kill");
        } else {
          return al_sym("none");
        }
      }
      case int64_t{3}:
      case int64_t{39}:
      case int64_t{136}:
      case int64_t{144}:
      {
        if ((al_nth(int64_t{1}, ins) == int64_t{11}) || (al_nth(int64_t{3}, ins) == int64_t{11})) {
          return al_sym("read");
        } else {
          return al_sym("none");
        }
      }
      case int64_t{142}:
      {
        if (al_nth(int64_t{1}, ins) == int64_t{11}) {
          return al_sym("read");
        } else {
          return al_sym("none");
        }
      }
      case int64_t{17}:
      case int64_t{71}:
      case int64_t{79}:
      case int64_t{92}:
      case int64_t{259}:
      {
        if (al_nth(int64_t{2}, ins) == int64_t{11}) {
          return al_sym("read");
        } else {
          return al_sym("none");
        }
      }
      case int64_t{19}:
      case int64_t{80}:
      case int64_t{84}:
      case int64_t{93}:
      case int64_t{132}:
      case int64_t{260}:
      case int64_t{271}:
      case int64_t{272}:
      {
        if (al_nth(int64_t{1}, ins) == int64_t{11}) {
          return al_sym("kill");
        } else {
          return al_sym("none");
        }
      }
      case int64_t{10}:
      case int64_t{11}:
      case int64_t{12}:
      case int64_t{13}:
      case int64_t{18}:
      case int64_t{31}:
      case int64_t{32}:
      case int64_t{33}:
      case int64_t{34}:
      case int64_t{35}:
      case int64_t{36}:
      case int64_t{61}:
      case int64_t{62}:
      case int64_t{137}:
      case int64_t{138}:
      case int64_t{183}:
      case int64_t{207}:
      case int64_t{266}:
      {
        if (al_nth(int64_t{1}, ins) == int64_t{11}) {
          return al_sym("read");
        } else {
          return al_sym("none");
        }
      }
      case int64_t{22}:
      case int64_t{23}:
      case int64_t{24}:
      case int64_t{25}:
      case int64_t{26}:
      case int64_t{27}:
      case int64_t{28}:
      case int64_t{29}:
      case int64_t{30}:
      case int64_t{37}:
      case int64_t{263}:
      {
        if ((al_nth(int64_t{1}, ins) == int64_t{11}) || (al_nth(int64_t{2}, ins) == int64_t{11})) {
          return al_sym("read");
        } else {
          return al_sym("none");
        }
      }
      case int64_t{140}:
      {
        if (al_nth(int64_t{2}, ins) == int64_t{11}) {
          return al_sym("read");
        } else {
          return al_sym("none");
        }
      }
      case int64_t{141}:
      {
        if (al_nth(int64_t{1}, ins) == int64_t{11}) {
          return al_sym("read");
        } else {
          return al_sym("none");
        }
      }
      case int64_t{145}:
      {
        if (al_nth(int64_t{3}, ins) == int64_t{11}) {
          return al_sym("read");
        } else if (al_nth(int64_t{2}, ins) == int64_t{11}) {
          return al_sym("kill");
        } else {
          return al_sym("none");
        }
      }
      case int64_t{56}:
      case int64_t{69}:
      case int64_t{77}:
      case int64_t{189}:
      {
        if (al_nth(int64_t{2}, ins) == int64_t{11}) {
          return al_sym("read");
        } else if (al_nth(int64_t{1}, ins) == int64_t{11}) {
          return al_sym("kill");
        } else {
          return al_sym("none");
        }
      }
      case int64_t{78}:
      case int64_t{139}:
      {
        if ((al_nth(int64_t{1}, ins) == int64_t{11}) || (al_nth(int64_t{2}, ins) == int64_t{11})) {
          return al_sym("read");
        } else {
          return al_sym("none");
        }
      }
      case int64_t{76}:
      {
        if ((al_nth(int64_t{2}, ins) == int64_t{11}) || (al_nth(int64_t{3}, ins) == int64_t{11})) {
          return al_sym("read");
        } else {
          return al_sym("none");
        }
      }
      case int64_t{148}:
      {
        if ((al_nth(int64_t{2}, ins) == int64_t{11}) || (al_nth(int64_t{3}, ins) == int64_t{11})) {
          return al_sym("read");
        } else if (al_nth(int64_t{1}, ins) == int64_t{11}) {
          return al_sym("kill");
        } else {
          return al_sym("none");
        }
      }
      case int64_t{40}:
      case int64_t{42}:
      case int64_t{44}:
      case int64_t{120}:
      case int64_t{187}:
      case int64_t{246}:
      case int64_t{247}:
      {
        if ((al_nth(int64_t{2}, ins) == int64_t{11}) || (al_nth(int64_t{3}, ins) == int64_t{11})) {
          return al_sym("read");
        } else if (al_nth(int64_t{1}, ins) == int64_t{11}) {
          return al_sym("kill");
        } else {
          return al_sym("none");
        }
      }
      case int64_t{41}:
      case int64_t{43}:
      case int64_t{45}:
      case int64_t{188}:
      case int64_t{190}:
      case int64_t{248}:
      {
        if ((al_nth(int64_t{1}, ins) == int64_t{11}) ||
          (al_nth(int64_t{2}, ins) == int64_t{11}) ||
          (al_nth(int64_t{3}, ins) == int64_t{11})) {
          return al_sym("read");
        } else {
          return al_sym("none");
        }
      }
      case int64_t{81}:
      case int64_t{95}:
      case int64_t{97}:
      case int64_t{106}:
      case int64_t{111}:
      case int64_t{114}:
      case int64_t{121}:
      case int64_t{126}:
      case int64_t{127}:
      case int64_t{134}:
      case int64_t{171}:
      {
        if (al_nth(int64_t{2}, ins) == int64_t{11}) {
          return al_sym("read");
        } else {
          return al_sym("none");
        }
      }
      case int64_t{96}:
      case int64_t{98}:
      case int64_t{107}:
      case int64_t{115}:
      case int64_t{122}:
      case int64_t{128}:
      case int64_t{151}:
      {
        if (al_nth(int64_t{1}, ins) == int64_t{11}) {
          return al_sym("read");
        } else {
          return al_sym("none");
        }
      }
      case int64_t{86}:
      case int64_t{87}:
      case int64_t{88}:
      case int64_t{89}:
      case int64_t{90}:
      case int64_t{91}:
      case int64_t{94}:
      case int64_t{99}:
      case int64_t{100}:
      case int64_t{101}:
      case int64_t{102}:
      case int64_t{108}:
      case int64_t{109}:
      case int64_t{110}:
      case int64_t{112}:
      case int64_t{113}:
      case int64_t{116}:
      case int64_t{117}:
      case int64_t{118}:
      case int64_t{119}:
      case int64_t{152}:
      case int64_t{168}:
      case int64_t{184}:
      case int64_t{185}:
      case int64_t{192}:
      case int64_t{193}:
      case int64_t{195}:
      case int64_t{199}:
      case int64_t{200}:
      case int64_t{201}:
      case int64_t{202}:
      case int64_t{203}:
      case int64_t{204}:
      case int64_t{205}:
      case int64_t{206}:
      {
        return al_sym("none");
      }
      default: break;
    }
  }
  return al_sym("read");
}

/// True when ANY label `(0 L)` in `xs` can reach a `'read` of `r11` before a `'kill` of `r11` (single O(N) pass).
/// When false, `r11` is proven dead at every local label boundary across the entire function.
// local
[[nodiscard]] AlVal xa_be_x64_any_lbl_reads_r11_p(auto xs, auto lbl_m, auto r11_killed) {
  if (al_is_null(xs)) {
    return nullptr;
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if (op == int64_t{0}) {
      return xa_be_x64_any_lbl_reads_r11_p(al_tail(xs), lbl_m, nullptr);
    } else if ((op == int64_t{21}) ||
      (((op == int64_t{7}) || (op == int64_t{8})) && al_has(lbl_m, al_nth(int64_t{1}, ins)))) {
      return xa_be_x64_any_lbl_reads_r11_p(al_tail(xs), lbl_m, true);
    } else {
      const auto ef = xa_be_x64_r11_eff(ins, lbl_m);
      if (al_eq(ef, al_sym("kill"))) {
        return xa_be_x64_any_lbl_reads_r11_p(al_tail(xs), lbl_m, true);
      } else if (al_eq(ef, al_sym("none"))) {
        return xa_be_x64_any_lbl_reads_r11_p(al_tail(xs), lbl_m, r11_killed);
      } else if (al_truthy(r11_killed)) {
        return xa_be_x64_any_lbl_reads_r11_p(al_tail(xs), lbl_m, true);
      } else {
        return true;
      }
    }
  }
}

/// Straight-line proof that `r11` is dead at the start of `xs`; local branches/jumps require `no-lbl-r11`,
/// known SysV external tail jumps kill `r11`, and unknown external jumps/branches fail closed.
// local
[[nodiscard]] AlVal xa_be_x64_r11_dead_after_p(auto xs, auto lbl_m, auto no_lbl_r11, auto fuel) {
  if (al_is_null(xs)) {
    return no_lbl_r11;
  } else if (fuel <= int64_t{0}) {
    return nullptr;
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if (op == int64_t{0}) {
      return no_lbl_r11;
    } else if ((op == int64_t{7}) || (op == int64_t{8})) {
      if (al_has(lbl_m, al_nth(int64_t{1}, ins))) {
        return no_lbl_r11;
      } else {
        return xa_be_x64_ext_kills_r11_p(al_nth(int64_t{1}, ins), lbl_m);
      }
    } else if ((op == int64_t{5}) || (op == int64_t{6})) {
      if (al_truthy(al_if(al_has(lbl_m, al_nth(int64_t{2}, ins)), [&]() { return no_lbl_r11; }, [&]() { return xa_be_x64_zero_arg_trap_p(al_nth(int64_t{2}, ins)); }))) {
        return xa_be_x64_r11_dead_after_p(al_tail(xs), lbl_m, no_lbl_r11, al_fx_sub(fuel, int64_t{1}));
      } else {
        return nullptr;
      }
    } else {
      const auto ef = xa_be_x64_r11_eff(ins, lbl_m);
      if (al_eq(ef, al_sym("kill"))) {
        return true;
      } else if (al_eq(ef, al_sym("none"))) {
        return xa_be_x64_r11_dead_after_p(al_tail(xs), lbl_m, no_lbl_r11, al_fx_sub(fuel, int64_t{1}));
      } else {
        return nullptr;
      }
    }
  }
}

/// Emit `(3 5 off 11)` onto reversed `acc` for each `(142 5 off 7)` in forward list `stores`.
// local
[[nodiscard]] AlVal xa_be_x64_emit_r11_nils(auto stores, auto acc) {
  if (al_is_null(stores)) {
    return acc;
  } else {
    return xa_be_x64_emit_r11_nils(
      al_tail(stores),
      al_cons(al_list(int64_t{3}, int64_t{5}, al_nth(int64_t{2}, al_head(stores)), int64_t{11}), acc)
    );
  }
}

/// Advance the strict prologue-prefix state (`0`=pre-rbp, `1`=in-prologue, `2`=body) over `ins`.
/// On SysV/Win64 and closure entry ABIs, `r11` is caller-saved and never carries an incoming parameter, so prologue
/// nil-slot initialization (`st == 1`) may unconditionally scratch `r11` without reading `r11-dead-after-p`.
// local
[[nodiscard]] AlVal xa_be_x64_pn_pro_state(auto st, auto ins) {
  const auto op = al_head(ins);
  if (st == int64_t{0}) {
    if (al_equal(ins, sexp(int64_t{18}, int64_t{5}))) {
      return int64_t{1};
    } else if ((op == int64_t{0}) ||
      al_equal(ins, sexp(int64_t{70}, int64_t{11}, int64_t{504})) ||
      al_equal(ins, sexp(int64_t{22}, int64_t{4}, int64_t{11})) ||
      al_equal(ins, sexp(int64_t{5}, "be", "rt_sb_stack_err"))) {
      return int64_t{0};
    } else {
      return int64_t{2};
    }
  } else if (st == int64_t{1}) {
    if (al_equal(ins, sexp(int64_t{1}, int64_t{5}, int64_t{4})) ||
      (op == int64_t{20}) ||
      (op == int64_t{18}) ||
      ((op == int64_t{12}) && (al_nth(int64_t{1}, ins) == int64_t{4}))) {
      return int64_t{1};
    } else {
      return int64_t{2};
    }
  } else {
    return int64_t{2};
  }
}

/// Pack consecutive runs of `>= min-k` `(142 5 off 7)` stores into `(4 11 7)` + `(3 5 off 11)` when `r11` is proven dead.
// local
[[nodiscard]] AlVal xa_be_x64_pack_nil_loop(auto xs, auto min_k, auto pro_st, auto lbl_m, auto no_lbl_r11, auto acc, auto chg) {
  if (al_is_null(xs)) {
    if (al_truthy(chg)) {
      return al_reverse(acc);
    } else {
      return nullptr;
    }
  } else {
    const auto ins = al_head(xs);
    if (al_truthy(xa_be_x64_nil_store_p(ins))) {
      const auto run = xa_be_x64_take_nil_run(xs, nullptr, int64_t{0});
      const auto rev_s = al_nth(int64_t{0}, run);
      const auto cnt = al_nth(int64_t{1}, run);
      const auto rest = al_nth(int64_t{2}, run);
      if ((cnt >= min_k) &&
        ((pro_st == int64_t{1}) ||
          al_truthy(xa_be_x64_r11_dead_after_p(rest, lbl_m, no_lbl_r11, int64_t{32})))) {
        return xa_be_x64_pack_nil_loop(
          rest,
          min_k,
          int64_t{2},
          lbl_m,
          no_lbl_r11,
          xa_be_x64_emit_r11_nils(
            al_reverse(rev_s),
            al_cons(sexp(int64_t{4}, int64_t{11}, int64_t{7}), acc)
          ),
          true
        );
      } else {
        return xa_be_x64_pack_nil_loop(
          rest,
          min_k,
          int64_t{2},
          lbl_m,
          no_lbl_r11,
          xa_append_fast(rev_s, acc),
          chg
        );
      }
    } else {
      return xa_be_x64_pack_nil_loop(
        al_tail(xs),
        min_k,
        xa_be_x64_pn_pro_state(pro_st, ins),
        lbl_m,
        no_lbl_r11,
        al_cons(ins, acc),
        chg
      );
    }
  }
}

/// Compact runs of `movq $7, off(%rbp)` (8-11 B each) into `mov $7, %r11d` (6 B) + `mov %r11, off(%rbp)` (4-7 B each)
/// whenever `r11` is proven dead (`min-k` = 2; returns `ir` eq if unchanged).
[[nodiscard]] AlVal xa_be_x64_pack_nil_runs(auto ir) {
  const auto lbl_m = xa_be_x64_pn_def_lbls(ir, AlMap{});
  const auto no_lbl_r11 = (!(al_truthy(xa_be_x64_any_lbl_reads_r11_p(ir, lbl_m, true))));
  const auto r = xa_be_x64_pack_nil_loop(ir, int64_t{2}, int64_t{0}, lbl_m, no_lbl_r11, nullptr, nullptr);
  if (al_is_null(r)) {
    return ir;
  } else {
    return r;
  }
}

/// True when `tgt` is a zero-argument noreturn runtime trap symbol safe for per-function cold stub deduplication.
// local
[[nodiscard]] AlVal xa_be_x64_zero_arg_trap_p(auto tgt) {
  return (al_is_str(tgt) &&
    (al_equal(tgt, "rt_err_type") ||
      al_equal(tgt, "rt_err_pair") ||
      al_equal(tgt, "rt_err_not_num") ||
      al_equal(tgt, "rt_err_not_str") ||
      al_equal(tgt, "rt_err_not_vec") ||
      al_equal(tgt, "rt_err_notfn") ||
      al_equal(tgt, "rt_prim_oob") ||
      al_equal(tgt, "rt_div_zero") ||
      al_equal(tgt, "rt_err_arity") ||
      al_equal(tgt, "rt_err_i64raw_ovf") ||
      al_equal(tgt, "rt_sb_cap_err") ||
      al_equal(tgt, "rt_sb_stack_err") ||
      al_equal(tgt, "rt_err_match_arity") ||
      al_equal(tgt, "rt_err_match_fail") ||
      al_equal(tgt, "rt_sandbox_fuel_err") ||
      al_equal(tgt, "rt_gc_oom")));
}

/// Collect `(addr-m . br-m)` over `xs`: `addr-m` holds labels referenced by non-branch ops (`call`, `lea-rip`,
/// `mov-rrip`, `mov-ripr`, `quad-label`, `movdqu-xrip`), and `br-m` holds labels targeted by branches/jumps (`5..8`).
// local
[[nodiscard]] AlVal xa_be_x64_dts_refs(auto xs, auto addr_m, auto br_m) {
  if (al_is_null(xs)) {
    return al_cons(addr_m, br_m);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if ((op == int64_t{5}) || (op == int64_t{6})) {
      return xa_be_x64_dts_refs(al_tail(xs), addr_m, al_put(br_m, al_nth(int64_t{2}, ins), true));
    } else if ((op == int64_t{7}) || (op == int64_t{8})) {
      return xa_be_x64_dts_refs(al_tail(xs), addr_m, al_put(br_m, al_nth(int64_t{1}, ins), true));
    } else if ((op == int64_t{9}) || (op == int64_t{17}) || (op == int64_t{47})) {
      return xa_be_x64_dts_refs(al_tail(xs), al_put(addr_m, al_nth(int64_t{1}, ins), true), br_m);
    } else if ((op == int64_t{15}) || (op == int64_t{16}) || (op == int64_t{180})) {
      return xa_be_x64_dts_refs(al_tail(xs), al_put(addr_m, al_nth(int64_t{2}, ins), true), br_m);
    } else {
      return xa_be_x64_dts_refs(al_tail(xs), addr_m, br_m);
    }
  }
}

/// Scan `xs` for duplicate non-fallthrough zero-arg cold trap stubs `(0 L) [(18 5) (1 5 4)] (9 trap) (75)`.
// local
[[nodiscard]] AlVal xa_be_x64_dts_scan(auto xs, auto prev_nf, auto addr_m, auto br_m, auto seen, auto redir) {
  if (al_is_null(xs)) {
    return redir;
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if (al_truthy(prev_nf) &&
      (op == int64_t{0}) &&
      al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(int64_t{1}, ins))) &&
      al_has(br_m, al_nth(int64_t{1}, ins)) &&
      (!(al_has(addr_m, al_nth(int64_t{1}, ins))))) {
      const auto lbl = al_nth(int64_t{1}, ins);
      const auto r1 = al_tail(xs);
      const auto hit = [&]() -> AlVal {
        if (al_is_pair(r1) &&
          al_is_pair(al_tail(r1)) &&
          (al_head(al_head(r1)) == int64_t{9}) &&
          al_truthy(xa_be_x64_zero_arg_trap_p(al_nth(int64_t{1}, al_head(r1)))) &&
          al_equal(al_head(al_tail(r1)), sexp(int64_t{75}))) {
          return al_cons(al_cat("t:", al_nth(int64_t{1}, al_head(r1))), al_tail(al_tail(r1)));
        } else if (al_is_pair(r1) &&
          al_equal(al_head(r1), sexp(int64_t{18}, int64_t{5})) &&
          al_is_pair(al_tail(r1)) &&
          al_equal(al_head(al_tail(r1)), sexp(int64_t{1}, int64_t{5}, int64_t{4})) &&
          al_is_pair(al_tail(al_tail(r1))) &&
          al_is_pair(al_tail(al_tail(al_tail(r1)))) &&
          (al_head(al_head(al_tail(al_tail(r1)))) == int64_t{9}) &&
          al_truthy(xa_be_x64_zero_arg_trap_p(al_nth(int64_t{1}, al_head(al_tail(al_tail(r1)))))) &&
          al_equal(al_head(al_tail(al_tail(al_tail(r1)))), sexp(int64_t{75}))) {
          return al_cons(al_cat("ft:", al_nth(int64_t{1}, al_head(al_tail(al_tail(r1))))), al_tail(al_tail(al_tail(al_tail(r1)))));
        } else {
          return nullptr;
        }
      }();
      if (al_is_null(hit)) {
        return xa_be_x64_dts_scan(r1, nullptr, addr_m, br_m, seen, redir);
      } else {
        const auto c = al_get(seen, al_head(hit));
        if (al_is_null(c)) {
          return xa_be_x64_dts_scan(
            al_tail(hit),
            true,
            addr_m,
            br_m,
            al_put(seen, al_head(hit), lbl),
            redir
          );
        } else {
          return xa_be_x64_dts_scan(al_tail(hit), true, addr_m, br_m, seen, al_put(redir, lbl, c));
        }
      }
    } else {
      return xa_be_x64_dts_scan(
        al_tail(xs),
        ((op == int64_t{7}) || (op == int64_t{8}) || (op == int64_t{21}) || (op == int64_t{60})),
        addr_m,
        br_m,
        seen,
        redir
      );
    }
  }
}

/// Rewrite branch/jump targets via `redir` and drop duplicate cold trap stubs from `xs` (widening `6->5`, `8->7`).
// local
[[nodiscard]] AlVal xa_be_x64_dts_apply(auto xs, auto redir, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if ((op == int64_t{0}) && al_has(redir, al_nth(int64_t{1}, ins))) {
      const auto r1 = al_tail(xs);
      if (al_is_pair(r1) && al_equal(al_head(r1), sexp(int64_t{18}, int64_t{5}))) {
        return xa_be_x64_dts_apply(al_tail(al_tail(al_tail(al_tail(r1)))), redir, acc);
      } else {
        return xa_be_x64_dts_apply(al_tail(al_tail(r1)), redir, acc);
      }
    } else if (((op == int64_t{5}) || (op == int64_t{6})) && al_has(redir, al_nth(int64_t{2}, ins))) {
      return xa_be_x64_dts_apply(
        al_tail(xs),
        redir,
        al_cons(al_list(int64_t{5}, al_nth(int64_t{1}, ins), al_get(redir, al_nth(int64_t{2}, ins))), acc)
      );
    } else if (((op == int64_t{7}) || (op == int64_t{8})) && al_has(redir, al_nth(int64_t{1}, ins))) {
      return xa_be_x64_dts_apply(
        al_tail(xs),
        redir,
        al_cons(al_list(int64_t{7}, al_get(redir, al_nth(int64_t{1}, ins))), acc)
      );
    } else {
      return xa_be_x64_dts_apply(al_tail(xs), redir, al_cons(ins, acc));
    }
  }
}

/// Deduplicate identical zero-arg cold trap stubs (such as repeated `rt_div_zero` from `l.sdiv`/`l.srem`)
/// before `xa-be-x64-gcd` so running-count GC analysis sees the merged CFG.
[[nodiscard]] AlVal xa_be_x64_dedup_trap_stubs(auto ir) {
  if (al_is_null(ir)) {
    return ir;
  } else {
    const auto refs = xa_be_x64_dts_refs(ir, AlMap{}, AlMap{});
    const auto redir = xa_be_x64_dts_scan(ir, nullptr, al_head(refs), al_tail(refs), AlMap{}, AlMap{});
    if (al_len(redir) == int64_t{0}) {
      return ir;
    } else {
      return xa_be_x64_dts_apply(ir, redir, nullptr);
    }
  }
}


// [Alien pure view (cpp) | 46 fns, 0 structs | 45 effectful]
// effects: sys-exec=2, spawn=1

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
template <typename T> inline bool al_is_str(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, const char*> || std::is_same_v<D, std::string_view>) { (void)x; return true; }
  else if constexpr (requires { x.is_str(); }) return x.is_str();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_str(*x);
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
template <typename... Args> inline std::string al_cat(const Args&... args) {
  std::string out;
  (out.append(al_str(args)), ...);
  return out;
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
inline AlVal al_print(const AlVal&) { return nullptr; }
inline std::vector<AlVal> al_sys_exec(const AlVal&, const std::string&) { return {}; }
inline int64_t al_sys_time_ns() { return 0; }
inline std::vector<std::string> al_sys_argv() { return {}; }
inline int64_t al_sys_unlink(const std::string&) { return 0; }
inline AlPid<> al_self() { return 0; }
inline AlPid<> al_make_pid(int64_t, int64_t) { return 0; }
template <typename... Args> inline AlPid<> al_spawn(Args&&...) { return 0; }
inline AlVal al_send(const AlVal&, const AlVal&) { return nullptr; }

[[nodiscard]] AlVal xae_assert_err_msg(auto label, auto src, auto substr, auto genv);
[[nodiscard]] AlVal xae_test_dist_try(auto left);
[[nodiscard]] AlVal xae_test_dist_at(auto base);
[[nodiscard]] AlVal xae_test_t9c_xat();
[[nodiscard]] AlVal xae_assert_impl_sig_rejects(std::string label, auto tys);

/// Self-test assertion comparing an actual value against expected via equal and printing diagnostic details on mismatch.
// effects: !io
[[nodiscard]] AlVal xae_assert_ok(auto label, auto got, auto exp_) {
  if (al_truthy(xae_equal(got, exp_))) {
    return true;
  } else {
    (void)(print("FAIL", label, "GOT:", xae_format_sexp(got), "EXP:", xae_format_sexp(exp_)));
    return nullptr;
  }
}

/// Self-test helper evaluating Alien source in genv, asserting expected value, and returning (values ok-p new-genv).
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] std::tuple<AlVal, AlVal> xae_assert_run_ex(auto label, auto src, auto exp_, auto genv) {
  const auto [ok, v, ng] = xae_try_run_ex(src, genv);
  if (al_truthy(ok)) {
    return std::make_tuple(xae_assert_ok(label, v, exp_), ng);
  } else {
    (void)(print("FAIL", label, "UNEXPECTED ERROR:", v));
    return std::make_tuple(nullptr, ng);
  }
}

/// Self-test helper evaluating Alien source in genv and asserting the resulting value equals expected.
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_assert_run(auto label, auto src, auto exp_, auto genv) {
  const auto [ok, _ng] = xae_assert_run_ex(label, src, exp_, genv);
  return ok;
}

/// Self-test helper asserting that evaluating Alien source raises an interpreter error.
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_assert_err(auto label, auto src, auto genv) {
  const auto r = xae_try_run(src, genv);
  if (al_is_null(al_head(r))) {
    return true;
  } else {
    (void)(print("FAIL", label, "EXPECTED ERROR, GOT:", xae_format_sexp(al_tail(r))));
    return nullptr;
  }
}

/// Checks an isolated program without sharing bindings from an earlier test.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_check_eval(std::string label, std::string src, auto expected) {
  return xae_assert_run(label, src, expected, xae_make_env());
}

/// Requires failure in a fresh default evaluator environment.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_check_error(std::string label, std::string src) {
  return xae_assert_err(label, src, xae_make_env());
}

/// Requires a diagnostic substring in a fresh default evaluator environment.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_check_error_msg(std::string label, std::string src, std::string substr) {
  return xae_assert_err_msg(label, src, substr, xae_make_env());
}

/// Builds a flat list of rejection assertions from the rows of a test table.
// local
[[nodiscard]] std::vector<AlVal> xae_check_error_forms(std::vector<AlVal> rows, std::vector<AlVal> acc) {
  if (al_list_empty(rows)) {
    return al_reverse(acc);
  } else {
    return xae_check_error_forms(
      al_tail(rows),
      al_cons(al_cons(al_sym("xae-check-error"), al_head(rows)), acc)
    );
  }
}

/// Runs a table of isolated rejection checks in order, stopping at the first failure.
// macro
[[nodiscard]] AlVal xae_check_errors(const std::vector<AlVal>& rows) {
  return al_cons(al_sym("and"), xae_check_error_forms(rows, {}));
}

/// Suite 1: Flat Immutable Vectors (vec)
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_vec() {
  const auto env = xae_make_env();
  return al_and(
    xae_assert_run(
      "vec-main",
      "(let* ((v0 #())\n                (v1 #(1 2 3))\n                (v2 (vec 1 2 3))\n                (v3 (vec-set v1 1 99))\n                (v4 (vec-set v1 -1 77))\n                (nested #(1 (a #(2 3)) \"hi\")))\n           (list\n             (vecp v0) (vecp v1) (vecp '(1 2)) (vecp nil)\n             (if v0 'truthy 'falsy)\n             (vec-len v0) (vec-len v1)\n             (length v1) (elt v1 1) (elt v1 -1)\n             (vec-ref v1 0) (vec-ref v1 2) (vec-ref v1 -1) (vec-ref v1 -3)\n             (vec-ref v3 1) (vec-ref v1 1)\n             (vec-ref v4 2) (vec-ref v1 2)\n             (equal v1 v2) (eq v1 v2) (eq v1 v1)\n             (equal nested (vec 1 (list 'a (vec 2 3)) \"hi\"))\n             (equal '#(a b) (vec 'a 'b))\n             (format-sexp v0)\n             (format-sexp v1)\n             (format-sexp nested)\n             (format-sexp (list v0 v1))\n             (format-sexp (cons v1 v0))\n             (car (cdr (assoc #(1 2) (list (list #(1 2) 'found) (list #(3 4) 'other)))))\n             (not (null (member #(2 3) (list #(1 2) #(2 3)))))))",
      al_list(
        true,
        true,
        nullptr,
        nullptr,
        al_sym("truthy"),
        int64_t{0},
        int64_t{3},
        int64_t{3},
        int64_t{2},
        int64_t{3},
        int64_t{1},
        int64_t{3},
        int64_t{3},
        int64_t{1},
        int64_t{99},
        int64_t{2},
        int64_t{77},
        int64_t{3},
        true,
        nullptr,
        true,
        true,
        true,
        "#()",
        "#(1 2 3)",
        "#(1 (a #(2 3)) \"hi\")",
        "(#() #(1 2 3))",
        "(#(1 2 3) . #())",
        al_sym("found"),
        true
      ),
      env
    ),
    [&]() -> AlVal {
      return al_and(
        xae_assert_err(
          "generated builtin is not source syntax",
          "(__xae_b_vec-set (vec 1) 0 9)",
          env
        ),
        [&]() -> AlVal {
          return al_and(
            xae_assert_err(
              "macro cannot emit a generated builtin",
              "(defmacro bad () (list (sym \"__xae_b_vec-set\") '(vec 1) 0 9)) (bad)",
              env
            ),
            [&]() -> AlVal {
              return al_and(
                xae_assert_ok(
                  "vec-quote-fmt",
                  xae_format_sexp(al_head(xae_parse_lisp("'#(1 2 #(3))"))),
                  "'#(1 2 #(3))"
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_check_eval(
                      "vec-quote-eval",
                      "'#(1 2 #(3))",
                      std::vector<AlVal>{int64_t{1}, int64_t{2}, std::vector<AlVal>{int64_t{3}}}
                    ),
                    [&]() -> AlVal {
                      return xae_check_errors(
                        "vec-oob-pos"("(vec-ref #(1 2) 2)"),
                        "vec-oob-neg"("(vec-ref #(1 2) -3)"),
                        "vec-nonvec"("(vec-ref '(1 2) 0)"),
                        "vec-set-empty"("(vec-set #() 0 1)"),
                        "vec-len-nonvec"("(vec-len '(1 2))"),
                        "vec-dotted"("#(1 . 2)"),
                        "vec-unclosed"("#(1 2")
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

/// Suite 2: Multiple Return Values (mv)
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_mv() {
  const auto env = xae_make_env();
  const auto [ok1, env1] = xae_assert_run_ex(
    "mv-main",
    "(defun divmod (a b) (values (/ a b) (mod a b)))\n         (defun quad (x) (values x (+ x 1) (+ x 2) (+ x 3)))\n         (defun tail-chain (flag x)\n           (if flag\n             (let ((y (+ x 10)))\n               (let* ((z (+ y 5)))\n                 (progn\n                   (+ 1 1)\n                   (cond\n                     ((= x 0) (values 0 0 0))\n                     (t (mv-let (q r) (divmod z 4) (values q r (+ q r))))))))\n             (values -1 -2 -3)))\n         (defun tco-mv (n acc)\n           (if (= n 0)\n             (values n acc (+ acc 1))\n             (tco-mv (- n 1) (+ acc n))))\n         (defun catch-mv (k)\n           (catch-return\n             (if (= k 1) (return-val (values 11 22 33)) nil)\n             (values 44 55 66)))\n         (list\n           (mv-let (q r) (divmod 17 5) (list q r))\n           (mv-let (a b c d) (quad 10) (list a b c d))\n           (mv-let (a b) (values) (list a b))\n           (mv-let (a b c) (values 42) (list a b c))\n           (mv-let (a b) (quad 10) (list a b))\n           (mv-let (a b c d e) (divmod 7 3) (list a b c d e))\n           (mv-let (a b) 99 (list a b))\n           (mv-let () (divmod 9 2) 'discarded)\n           (+ (divmod 17 5) 10)\n           (let ((x (divmod 17 5))) x)\n           (if (values nil 123) 'bad 'good)\n           (if (values 1 nil) 'good 'bad)\n           ((lambda (s) s) (values 88 99))\n           (and (values 1 nil) (values 2 3))\n           (or (values nil 5) (values 7 8))\n           (mv-let (a b c) (tail-chain t 5) (list a b c))\n           (mv-let (a b c) (tail-chain nil 5) (list a b c))\n           (mv-let (a b c) (funcall (lambda (k) (values k (* k 2) (* k 3))) 4) (list a b c))\n           (mv-let (q r) (apply divmod '(23 6)) (list q r))\n           (mv-let (x y z) (catch-mv 1) (list x y z))\n           (mv-let (x y z) (catch-mv 0) (list x y z))\n           (mv-let (z s s1) (tco-mv 20000 0) (list z s s1))\n           (let ((x 1)) (let ((x (values 2 3)) (y x)) (list x y)))\n           (let* ((x 1) (y (values (+ x 1) 3)) (x y)) (list x y))\n           (let ((x 1)) (par-let ((x (values 2 3)) (y x)) (list x y))))",
    al_list(
      sexp(int64_t{3}, int64_t{2}),
      sexp(int64_t{10}, int64_t{11}, int64_t{12}, int64_t{13}),
      sexp(nullptr, nullptr),
      sexp(int64_t{42}, nullptr, nullptr),
      sexp(int64_t{10}, int64_t{11}),
      sexp(int64_t{2}, int64_t{1}, nullptr, nullptr, nullptr),
      sexp(int64_t{99}, nullptr),
      al_sym("discarded"),
      int64_t{13},
      int64_t{3},
      al_sym("good"),
      al_sym("good"),
      int64_t{88},
      int64_t{2},
      int64_t{7},
      sexp(int64_t{5}, int64_t{0}, int64_t{5}),
      sexp(int64_t{-1}, int64_t{-2}, int64_t{-3}),
      sexp(int64_t{4}, int64_t{8}, int64_t{12}),
      sexp(int64_t{3}, int64_t{5}),
      sexp(int64_t{11}, int64_t{22}, int64_t{33}),
      sexp(int64_t{44}, int64_t{55}, int64_t{66}),
      sexp(int64_t{0}, int64_t{200010000}, int64_t{200010001}),
      sexp(int64_t{2}, int64_t{1}),
      sexp(int64_t{2}, int64_t{2}),
      sexp(int64_t{2}, int64_t{1})
    ),
    env
  );
  return al_and(
    ok1,
    [&]() -> AlVal {
      return al_and(
        xae_check_eval("mv-top", "(values 101 202 303)", int64_t{101}),
        [&]() -> AlVal {
          return al_and(
            xae_check_eval("mv-empty", "(values)", nullptr),
            [&]() -> AlVal {
              return [&]() -> AlVal {
                const auto c = xae_try_call(env1, "divmod", sexp(int64_t{17}, int64_t{5}));
                return al_and(
                  al_head(c),
                  [&]() -> AlVal {
                    return xae_assert_ok("mv-call", al_tail(c), int64_t{3});
                  }
                );
              }();
            }
          );
        }
      );
    }
  );
}

/// Suite 3: 61-Bit Signed Fixnum & Bitwise (fx)
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_fx() {
  const auto max61 = int64_t{1152921504606846975LL};
  const auto min61 = int64_t{-1152921504606846976LL};
  return al_and(
    xae_check_eval(
      "fx-main",
      "(list\n           (fx+ 10 25)\n           (fx+ 1152921504606846975 1)\n           (fx- -1152921504606846976 1)\n           (fx- 42)\n           (fx- -1152921504606846976)\n           (fx* 1152921504606846975 2)\n           (fx/ -7 2)\n           (fxmod -7 2)\n           (fx/ 7 -2)\n           (fxmod 7 -2)\n           (fx< -5 3) (fx< 3 -5)\n           (fx> 5 3) (fx> 3 5)\n           (fx<= 3 3) (fx<= 4 3)\n           (fx>= 3 3) (fx>= 2 3)\n           (fx= 7 7) (fx= 7 8)\n           (fxand -1 255)\n           (fxand 12 10)\n           (fxor 12 10)\n           (fxxor 12 10)\n           (fxxor -1 0)\n           (fxshl 1 60)\n           (fxshl 1 61)\n           (fxshl 1 64)\n           (fxshr -16 2)\n           (fxshr -1 60)\n           (fxshr -1152921504606846976 60)\n           (fxshr 1152921504606846975 59)\n           (funcall fx- 19)\n           (funcall fx- 19 7))",
      al_list(
        int64_t{35},
        min61,
        max61,
        int64_t{-42},
        min61,
        int64_t{-2},
        int64_t{-4},
        int64_t{1},
        int64_t{-4},
        int64_t{-1},
        true,
        nullptr,
        true,
        nullptr,
        true,
        nullptr,
        true,
        nullptr,
        true,
        nullptr,
        int64_t{255},
        int64_t{8},
        int64_t{14},
        int64_t{6},
        int64_t{-1},
        min61,
        int64_t{0},
        int64_t{1},
        int64_t{-4},
        int64_t{-1},
        int64_t{-1},
        int64_t{1},
        int64_t{-19},
        int64_t{12}
      )
    ),
    [&]() -> AlVal {
      return xae_check_errors(
        "fx-div0"("(fx/ 1 0)"),
        "fx-mod0"("(fxmod 1 0)"),
        "fx-badtype"("(fx+ \"a\" 1)")
      );
    }
  );
}

/// Suite 4: Dispatch Special Form (case)
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_case() {
  return xae_check_eval(
    "case-main",
    "(defun bump (x) (send (self) 'key-eval) x)\n     (let ((r1 (case (bump 2) ((1) 'one) ((2 3) 'two-or-three) (else 'other)))\n           (eval-count (if (and (equal (recv-timeout 0) '(ok . key-eval)) (null (recv-timeout 0))) 1 0))\n           (r2 (case 'beta ((alpha) 1) ((beta gamma) 2) (t 3)))\n           (r3 (case \"hi\" ((\"lo\") 10) ((\"mid\" \"hi\") 20) (else 30)))\n           (r4 (case 999 ((1 2) 'a) (else 'fallback-else)))\n           (r5 (case 999 ((1 2) 'a) (t 'fallback-t)))\n           (r6 (case 999 ((1 2) 'a) ((3 4) 'b)))\n           (r7 (case #(1 2) ((#(1 2)) 'vec-hit) (else 'miss)))\n           (r8 (case 't (((1) 2) 'no) ((t) 'matched-t-sym) (else 'miss)))\n           (r9 (mv-let (a b) (case 1 ((1) (values 10 20)) (else (values 0 0))) (list a b)))\n           (r10 (case nil (() 'empty-list-no-match) ((nil) 'matched-nil) (else 'miss)))\n           (r11 (case 0 (0 'single-zero) (1 'single-one) (else 'miss))))\n       (list eval-count r1 r2 r3 r4 r5 r6 r7 r8 r9 r10 r11))",
    al_list(
      int64_t{1},
      al_sym("two-or-three"),
      int64_t{2},
      int64_t{20},
      al_sym("fallback-else"),
      al_sym("fallback-t"),
      nullptr,
      al_sym("vec-hit"),
      al_sym("matched-t-sym"),
      sexp(int64_t{10}, int64_t{20}),
      al_sym("matched-nil"),
      al_sym("single-zero")
    )
  );
}

/// Suite 5: Pure Immutable Persistent Maps (pmap)
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_pmap() {
  return al_and(
    xae_check_eval(
      "pmap-main",
      "(let* ((m0 (make-map))\n              (m1 (map-put m0 42 \"forty-two\"))\n              (m2 (map-put m1 \"str-key\" 100))\n              (m3 (map-put m2 'sym-key 'sym-val))\n              (m4 (map-put m3 (list 1 2) 'pair-val))\n              (m5 (map-put m4 #(3 4) 'vec-val))\n              (m6 (map-put m5 'nil-val-key nil))\n              (m7 (map-put m6 (list 1 2) 'pair-val-2))\n              (m8 (map-del m7 'sym-key))\n              (m9 (map-del m8 'sym-key))\n              (branch-a (map-put m1 'k 'a))\n              (branch-b (map-put m1 'k 'b))\n              (ord1 (map-put (map-put (map-put (make-map) 'a 1) 'b 2) #(9) '(x y)))\n              (ord2 (map-del (map-put (map-put (map-put (map-put (make-map) #(9) '(x y)) 'b 2) 'tmp 99) 'a 1) 'tmp))\n              (outer (map-put (make-map) ord1 'found-map-key))\n              (pid-map (map-put (make-map) (make-pid 2 7) 'pid-val))\n              (ks (map-keys m8)))\n         (list\n           (mapp m0) (mapp nil) (mapp '(1 2)) (if m0 'truthy 'falsy)\n           (format-sexp m0) (format-sexp m6) (format-sexp (list m8))\n           (map-len m0) (map-has m0 42)\n           (map-len m1) (map-get m1 \"str-key\")\n           (map-get m6 (list 1 2)) (map-get m7 (list 1 2))\n           (map-get branch-a 'k) (map-get branch-b 'k) (map-has m1 'k)\n           (map-get m7 42)\n           (map-get m7 \"str-key\")\n           (map-get m7 (vec 3 4))\n           (map-has m7 'nil-val-key) (map-get m7 'nil-val-key)\n           (map-has m7 'absent) (map-get m7 'absent)\n           (map-len m7) (map-len m8) (map-len m9)\n           (map-has m7 'sym-key) (map-has m8 'sym-key)\n           (length ks) (not (null (member #(3 4) ks)))\n           (equal ord1 ord2)\n           (equal branch-a branch-b)\n           (map-get outer ord2)\n           (map-get pid-map (make-pid 2 7))))",
      al_list(
        true,
        nullptr,
        nullptr,
        al_sym("truthy"),
        "#<map:0>",
        "#<map:6>",
        "(#<map:5>)",
        int64_t{0},
        nullptr,
        int64_t{1},
        nullptr,
        al_sym("pair-val"),
        al_sym("pair-val-2"),
        al_sym("a"),
        al_sym("b"),
        nullptr,
        "forty-two",
        int64_t{100},
        al_sym("vec-val"),
        true,
        nullptr,
        nullptr,
        nullptr,
        int64_t{6},
        int64_t{5},
        int64_t{5},
        true,
        nullptr,
        int64_t{5},
        true,
        true,
        nullptr,
        al_sym("found-map-key"),
        al_sym("pid-val")
      )
    ),
    [&]() -> AlVal {
      return al_and(
        xae_assert_run(
          "pmap-stress",
          "(defun pmap-put-loop (m i n)\n         (if (fx>= i n) m\n           (pmap-put-loop (map-put m (list 'k i) (fx* i i)) (fx+ i 1) n)))\n       (defun pmap-del-loop (m j n)\n         (if (fx>= j n) m\n           (pmap-del-loop (map-del m (list 'k (fx* j 2))) (fx+ j 1) n)))\n       (let* ((snap (pmap-put-loop (make-map) 0 500))\n              (m (pmap-del-loop snap 0 250)))\n         (list (map-len snap) (map-len m)\n               (map-get snap '(k 0)) (map-has m '(k 0))\n               (map-get snap '(k 498)) (map-has m '(k 498))\n               (map-get m '(k 499)) (map-get snap '(k 499))\n               (length (map-keys m))))",
          sexp(
            int64_t{500},
            int64_t{250},
            int64_t{0},
            nullptr,
            int64_t{248004},
            nullptr,
            int64_t{249001},
            int64_t{249001},
            int64_t{250}
          ),
          xae_make_env()
        ),
        [&]() -> AlVal {
          return xae_check_errors(
            "pmap-badtype"("(map-get '(1) 'a)"),
            "pmap-no-tbl"("(make-tbl)"),
            "pmap-no-tblp"("(tblp nil)")
          );
        }
      );
    }
  );
}

/// Suite 6: Pure Immutable Byte Operations (bytes)
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_bytes() {
  const auto tmp = al_cat("/tmp/xae_bytes_", al_str(al_sys_time_ns()), ".bin");
  const auto code = al_cat("(let* ((orig (bytes-concat (list (bytes-byte 127) \"ELF\" (bytes-u32 0) (bytes-u64 72623859790382856))))\n                         (patched (bytes-patch-u32 orig 4 -1))\n                         (w (bytes-write-file patched \"", tmp, "\" 493))\n                         (st (sys-stat \"", tmp, "\"))\n                         (raw (read-file \"", tmp, "\"))\n                         (code (bytes-concat (list (bytes-byte 72) (bytes-byte 137) (bytes-byte 229) (bytes-byte 195))))\n                         (raw-c3a9 (bytes-concat (list (bytes-byte 195) (bytes-byte 169)))))\n                    (list\n                      (string-length orig)\n                      (string-length patched)\n                      (char-code-at orig 4) (char-code-at orig 7)\n                      (char-code-at patched 4) (char-code-at patched 7)\n                      (equal orig patched)\n                      (bytes-u32-at orig 4)\n                      (bytes-u32-at patched 4)\n                      (bytes-u64-at patched 8)\n                      (equal raw patched)\n                      (fxand (nth 2 st) 511)\n                      (string-length code) (char-code-at code 0) (char-code-at code 3)\n                      (string-length raw-c3a9) (char-code-at raw-c3a9 0) (char-code-at raw-c3a9 1)\n                      (bytes-concat nil)\n                      w))");
  const auto ok = al_and(
    xae_check_eval(
      "bytes-main",
      code,
      al_list(
        int64_t{16},
        int64_t{16},
        int64_t{0},
        int64_t{0},
        int64_t{255},
        int64_t{255},
        nullptr,
        int64_t{0},
        int64_t{4294967295LL},
        int64_t{72623859790382856LL},
        true,
        int64_t{493},
        int64_t{4},
        int64_t{72},
        int64_t{195},
        int64_t{2},
        int64_t{195},
        int64_t{169},
        "",
        true
      )
    ),
    [&]() -> AlVal {
      return xae_check_errors(
        "bytes-patch-short"("(bytes-patch-u32 \"abc\" 0 1)"),
        "bytes-patch-neg"("(bytes-patch-u32 \"abcd\" -1 1)"),
        "bytes-patch-oob"("(bytes-patch-u32 \"abcd\" 1 1)"),
        "bytes-u32at-oob"("(bytes-u32-at \"abc\" 0)"),
        "bytes-u64at-oob"("(bytes-u64-at \"abcdefg\" 0)"),
        "bytes-no-buf"("(make-buf)"),
        "bytes-no-bufp"("(bufp nil)")
      );
    }
  );
  (void)(al_sys_unlink(tmp));
  return ok;
}

/// Suite 7: Zero-Alloc String Builtins (str)
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_str() {
  return al_and(
    xae_check_eval(
      "str-main",
      "(list\n         (char-code-at \"ABC\" 0)\n         (char-code-at \"ABC\" 2)\n         (char-code-at \"ABC\" -1)\n         (char-code-at \"ABC\" -3)\n         (string-eq-at \"hello world\" 0 \"hello\")\n         (string-eq-at \"hello world\" 6 \"world\")\n         (string-eq-at \"hello world\" 6 \"worlds\")\n         (string-eq-at \"hello world\" -1 \"h\")\n         (string-eq-at \"hello\" 5 \"\")\n         (string-eq-at \"hello\" 6 \"\")\n         (string-find \"abracadabra\" \"abra\" 0)\n         (string-find \"abracadabra\" \"abra\" 1)\n         (string-find \"abracadabra\" \"abra\" -10)\n         (string-find \"abracadabra\" \"xyz\" 0)\n         (string-find \"abracadabra\" \"abra\" 8)\n         (string-join '(\"a\" \"b\" \"c\") \"-\")\n         (string-join '(\"solo\") \",\")\n         (string-join nil \",\"))",
      al_list(
        int64_t{65},
        int64_t{67},
        int64_t{67},
        int64_t{65},
        true,
        true,
        nullptr,
        nullptr,
        true,
        nullptr,
        int64_t{0},
        int64_t{7},
        int64_t{0},
        int64_t{-1},
        int64_t{-1},
        "a-b-c",
        "solo",
        ""
      )
    ),
    [&]() -> AlVal {
      return al_and(
        xae_check_error("str-oob-pos", "(char-code-at \"ab\" 2)"),
        [&]() -> AlVal {
          return xae_check_error("str-oob-neg", "(char-code-at \"ab\" -3)");
        }
      );
    }
  );
}

/// Suite 8: Visibility Special Forms (vis)
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_vis() {
  const auto env = xae_make_env();
  const auto [ok1, env1] = xae_assert_run_ex(
    "vis-main",
    "(export public-fn another-fn)\n         (defun-local secret-helper (x) (+ x 100))\n         (defun public-fn (x) (secret-helper (* x 2)))\n         (list (export foo bar) (public-fn 7) (secret-helper 5))",
    sexp(nullptr, int64_t{114}, int64_t{105}),
    env
  );
  return al_and(
    ok1,
    [&]() -> AlVal {
      return [&]() -> AlVal {
        const auto c1 = xae_try_call(env1, "public-fn", sexp(int64_t{10}));
        const auto c2 = xae_try_call(env1, "secret-helper", sexp(int64_t{10}));
        return al_and(
          al_head(c1),
          [&]() -> AlVal {
            return al_and(
              xae_assert_ok("vis-c1", al_tail(c1), int64_t{120}),
              [&]() -> AlVal {
                return al_and(
                  al_head(c2),
                  [&]() -> AlVal {
                    return xae_assert_ok("vis-c2", al_tail(c2), int64_t{110});
                  }
                );
              }
            );
          }
        );
      }();
    }
  );
}

/// Suite 9: In-Process JIT Builtin (jit)
/// Self-test helper asserting that evaluating source fails with an error message containing an expected substring.
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_assert_err_msg(auto label, auto src, auto substr, auto genv) {
  const auto r = xae_try_run(src, genv);
  if (al_is_null(al_head(r)) &&
    al_is_str(al_tail(r)) &&
    (al_string_find(al_tail(r), substr, int64_t{0}) >= int64_t{0})) {
    return true;
  } else {
    (void)(print("FAIL", label, "EXPECTED ERR CONTAINING:", substr, "GOT:", xae_format_sexp(r)));
    return nullptr;
  }
}

/// Suite 9 self-test verifying xa-jit-call isolation, nested JIT calls, and rejection of host builtins/defvar.
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_jit() {
  return al_and(
    xae_check_eval(
      "jit-main",
      "(defun outer-val () 999)\n       (let* ((prog '((defun outer-val () 1)\n                      (defun-local helper (a b) (fx+ a b))\n                      (export entry)\n                      (defun entry (v k)\n                        (mv-let (x y) (values (vec-ref v 0) (helper (vec-ref v 1) k))\n                          (let ((m (map-put (make-map) 'sum (fx+ x y))))\n                            (list x y (outer-val) (map-get m 'sum)))))))\n              (jit-res (xa-jit-call prog \"entry\" (list #(10 20) 5)))\n              (nested-jit (xa-jit-call\n                            '((defun run (n)\n                                (xa-jit-call '((defun sq (z) (* z z))) \"sq\" (list n))))\n                            \"run\"\n                            '(9)))\n              (sym-arg-jit (xa-jit-call '((defun id (x) x)) \"id\" '(hello))))\n         (list jit-res (outer-val) nested-jit sym-arg-jit))",
      al_list(
        sexp(int64_t{10}, int64_t{25}, int64_t{1}, int64_t{35}),
        int64_t{999},
        int64_t{81},
        al_sym("hello")
      )
    ),
    [&]() -> AlVal {
      return al_and(
        xae_check_error_msg(
          "jit-no-host-sys-exec",
          "(xa-jit-call '() \"sys-exec\" '((\"/bin/sh\" \"-c\" \"echo pwn\") \"\"))",
          "Unknown user function in xa-jit-call"
        ),
        [&]() -> AlVal {
          return al_and(
            xae_check_error_msg(
              "jit-no-host-read-file",
              "(xa-jit-call '() \"read-file\" '(\"/etc/passwd\"))",
              "Unknown user function in xa-jit-call"
            ),
            [&]() -> AlVal {
              return al_and(
                xae_check_error_msg(
                  "jit-no-host-write-file",
                  "(xa-jit-call '() \"write-file\" '(\"/tmp/xae_pwn_blocked\" \"x\"))",
                  "Unknown user function in xa-jit-call"
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_check_error_msg(
                      "jit-no-defvar",
                      "(xa-jit-call '((defvar myexec sys-exec)) \"myexec\" '((\"/bin/sh\" \"-c\" \"echo pwn\") \"\"))",
                      "Pure error"
                    ),
                    [&]() -> AlVal {
                      return xae_check_error_msg(
                        "jit-unknown-user-fn",
                        "(xa-jit-call '((defun foo (x) x)) \"bar\" '(1))",
                        "Unknown user function in xa-jit-call"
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

/// Suite 10: Erlang-Style Multicore Actors (actor)
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_actor() {
  const auto env = xae_make_env();
  return al_and(
    xae_assert_run(
      "actor-main",
      "(defun worker-sq (reply-to tag n)\n           (send reply-to (list tag (self) (map-put (make-map) 'sq (fx* n n)))))\n         (defun waiter-normal (parent)\n           (send parent (cons 'ready (self)))\n           (let ((cmd (recv)))\n             (send parent (cons 'done cmd))))\n         (defun waiter-crash (parent)\n           (send parent (cons 'ready-crash (self)))\n           (recv)\n           (error \"intentional-actor-crash\"))\n         (defun collect-sq (cnt acc)\n           (if (fx>= cnt 4)\n             acc\n             (let ((msg (recv)))\n               (collect-sq (fx+ cnt 1)\n                 (map-put acc (car msg) (map-get (car (cdr (cdr msg))) 'sq))))))\n         (let* ((me (self))\n                (p-manual (make-pid 0 1))\n                (p-other (make-pid 3 42))\n                (s1 (send me 'ping))\n                (r1 (recv))\n                (s2 (send me nil))\n                (r2 (recv-timeout 500))\n                (s3 (send me 123))\n                (r3 (recv-timeout 500))\n                (r-to (recv-timeout 15))\n                (w1 (spawn worker-sq (list me 'w1 3)))\n                (w2 (spawn worker-sq (list me 'w2 4)))\n                (w3 (spawn worker-sq (list me 'w3 5)))\n                (w4 (spawn worker-sq (list me 'w4 6)))\n                (acc (collect-sq 0 (make-map))))\n           (let* ((pn (spawn waiter-normal (list me)))\n                  (rdy-n (recv))\n                  (m-ok-n (monitor pn)))\n             (send pn 'go)\n             (let* ((done-n (recv))\n                    (down-n (recv))\n                    (pe (spawn waiter-crash (list me)))\n                    (rdy-e (recv))\n                    (m-ok-e (monitor pe)))\n               (send pe 'boom)\n               (let* ((down-e (recv))\n                      (m-ok-dead (monitor pn))\n                      (down-dead (recv))\n                      (ghost (make-pid 0 9999))\n                      (m-ok-ghost (monitor ghost))\n                      (down-ghost (recv)))\n                 (list\n                   (pidp me) (pidp nil) (if me 'truthy 'falsy)\n                   (equal me p-manual) (equal me p-other)\n                   (format-sexp me) (format-sexp p-other)\n                   s1 r1 s2 r2 s3 r3 (format-sexp r3) r-to\n                   (map-get acc 'w1) (map-get acc 'w2) (map-get acc 'w3) (map-get acc 'w4)\n                   (equal (cdr rdy-n) pn) m-ok-n done-n\n                   (equal down-n (list 'down pn 'normal))\n                   (equal (cdr rdy-e) pe) m-ok-e\n                   (equal down-e (list 'down pe 'error))\n                   m-ok-dead (equal down-dead (list 'down pn 'noproc))\n                   m-ok-ghost (equal down-ghost (list 'down ghost 'noproc)))))))",
      al_list(
        true,
        nullptr,
        al_sym("truthy"),
        true,
        nullptr,
        "#<pid:0.1>",
        "#<pid:3.42>",
        al_sym("ping"),
        al_sym("ping"),
        nullptr,
        al_cons(al_sym("ok"), nullptr),
        int64_t{123},
        al_cons(al_sym("ok"), int64_t{123}),
        "(ok . 123)",
        nullptr,
        int64_t{9},
        int64_t{16},
        int64_t{25},
        int64_t{36},
        true,
        true,
        al_cons(al_sym("done"), al_sym("go")),
        true,
        true,
        true,
        true,
        true,
        true,
        true,
        true
      ),
      env
    ),
    [&]() -> AlVal {
      return al_and(
        xae_assert_err("actor-send-clo", "(send (self) (lambda (x) x))", env),
        [&]() -> AlVal {
          return al_and(
            xae_assert_err("actor-send-nest", "(send (self) (list 1 (vec (lambda (x) x))))", env),
            [&]() -> AlVal {
              return al_and(
                xae_assert_err(
                  "actor-send-map",
                  "(send (self) (map-put (make-map) 'f (lambda (x) x)))",
                  env
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_assert_err("actor-spawn-clo", "(spawn (lambda (x) x) (list (lambda (y) y)))", env),
                    [&]() -> AlVal {
                      return xae_assert_err("actor-spawn-bad", "(spawn 123 nil)", env);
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

/// Suite 11: Real 2-Process Loopback TCP Distributed Messaging (dist)
/// Needs env ALIEN_NODE_COOKIE (>= 16 bytes, `make test` generates one); the child process inherits it via sys-exec.
/// Helper worker executed in child OS process via `--dist-node2 <p1> <p2> <echo-lid>`
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_run_dist_node2(auto p1_str, auto p2_str, auto elid_str) {
  const auto env2 = xae_make_env();
  const auto code = al_cat("(let* ((ok-l (node-listen 2 ", p2_str, "))\n                         (ok-c (node-connect 1 \"127.0.0.1\" ", p1_str, "))\n                         (raw-bin (bytes-concat (list (bytes-u32 -1) (bytes-byte 195) (bytes-byte 169))))\n                         (pm (map-put (map-put (make-map) 'k1 #(10 20)) \"bin\" raw-bin))\n                         (payload (list 'hello 1000000000000000000000123456789 nil (cons 'dot 99) pm (self) \"dist-utf8-ok\"))\n                         (target-main (make-pid 1 1))\n                         (target-echo (make-pid 1 ", elid_str, ")))\n                    (send target-main (list 'ready-n2 (self) ", p2_str, "))\n                    (let ((ack (recv-timeout 5000)))\n                      (send target-echo (cons (self) payload))\n                      (send target-main (list 'direct-hi (self) 777))\n                      (let ((reply (recv-timeout 5000)))\n                        (list ok-l ok-c (format-sexp (self)) (car ack)\n                              (car reply) (car (cdr reply))\n                              (equal (car (cdr (cdr (cdr reply)))) payload)\n                              (string-length (map-get (nth 4 (car (cdr (cdr (cdr reply))))) \"bin\"))\n                              (char-code-at (map-get (nth 4 (car (cdr (cdr (cdr reply))))) \"bin\") 4)\n                              (char-code-at (map-get (nth 4 (car (cdr (cdr (cdr reply))))) \"bin\") 5)))))");
  const auto r = xae_try_run(code, env2);
  const auto err_unconn = xae_try_run("(send (make-pid 99 1) 'nope)", env2);
  if (al_truthy(al_head(r)) &&
    al_is_null(al_head(err_unconn)) &&
    al_equal(al_tail(r), al_list(
      true,
      true,
      "#<pid:2.1>",
      al_sym("ok"),
      al_sym("ok"),
      al_sym("echo-from"),
      true,
      int64_t{6},
      int64_t{195},
      int64_t{169}
    ))) {
    (void)(al_print("DIST_NODE2_PASS"));
    return int64_t{0};
  } else {
    (void)(print("DIST_NODE2_FAIL", xae_format_sexp(r), xae_format_sexp(err_unconn)));
    return int64_t{1};
  }
}

/// Helper actor thread invoking the evaluator binary with --dist-node2 via sys-exec and reporting its result to parent.
// effects: (!exec !actors)
[[nodiscard]] AlVal xae_dist_child_runner(auto parent, auto exe, auto p1_s, auto p2_s, auto elid_s) {
  const auto res = al_sys_exec(al_list(exe, "--dist-node2", p1_s, p2_s, elid_s), "");
  return al_send(parent, al_cons(al_sym("child-done"), res));
}

/// Ports are chosen below the kernel ephemeral range (32768-60999) so outgoing
/// connections cannot steal them; a bind collision is retried on a fresh port pair.
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_dist() {
  return xae_test_dist_try(int64_t{3});
}

/// Retries Suite 11 distributed loopback TCP tests up to left times on fresh non-ephemeral port pairs.
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_dist_try(auto left) {
  if (al_truthy(xae_test_dist_at(al_fx_add(int64_t{19000}, al_mod(al_shr(al_sys_time_ns(), int64_t{7}), int64_t{990}))))) {
    return true;
  } else if (left > int64_t{1}) {
    return xae_test_dist_try(al_fx_sub(left, int64_t{1}));
  } else {
    return nullptr;
  }
}

/// Executes one 2-process loopback TCP actor round-trip test using ports base and base+1.
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_dist_at(auto base) {
  const auto exe = al_head(al_sys_argv());
  const auto p1 = base;
  const auto p2 = al_fx_add(base, int64_t{1});
  const auto p1_s = al_str(p1);
  const auto p2_s = al_str(p2);
  const auto env1 = xae_make_env();
  const auto [init_ok, init_val, env2] = xae_try_run_ex(
    al_cat("(defun remote-echo ()\n             (let ((msg (recv)))\n               (let ((reply-to (car msg))\n                     (payload (cdr msg)))\n                 (send reply-to (list 'echo-from (self) payload)))))\n           (let* ((ok-l (node-listen 1 ", p1_s, "))\n                  (me1 (self))\n                  (echo-pid (spawn remote-echo nil)))\n             (list ok-l (format-sexp me1) echo-pid))"),
    env1
  );
  if (!al_truthy(init_ok)) {
    (void)(print("FAIL dist-init", init_val));
    return nullptr;
  } else {
    const auto ok_l = al_nth(int64_t{0}, init_val);
    const auto me1_s = al_nth(int64_t{1}, init_val);
    const auto echo_pid = al_nth(int64_t{2}, init_val);
    const auto elid_s = al_str(xae_pid_local_id(echo_pid));
    const auto driver = al_spawn(xae_dist_child_runner, al_list(al_self(), exe, p1_s, p2_s, elid_s));
    const auto [n2_ok, n2_val, env3] = xae_try_run_ex(
      "(let ((m1 (recv-timeout 5000)))\n                 (if (and (pairp m1) (pairp (cdr m1)) (eq (car (cdr m1)) 'ready-n2))\n                   (let* ((rpid (nth 1 (cdr m1)))\n                          (rport (nth 2 (cdr m1)))\n                          (ok-c (node-connect 2 \"127.0.0.1\" rport)))\n                     (send rpid 'go-n2)\n                     (let ((direct (recv-timeout 5000)))\n                       (list ok-c direct)))\n                   (list 'bad-m1 m1)))",
      env2
    );
    const auto child_msg = recv_timeout(int64_t{5000});
    const auto c_ok = (al_is_pair(child_msg) &&
      al_is_pair(al_tail(child_msg)) &&
      al_eq(al_head(al_tail(child_msg)), al_sym("child-done")));
    const auto c_res = al_if(al_truthy(c_ok), [&]() { return al_tail(al_tail(child_msg)); }, [&]() { return nullptr; });
    const auto c_rc = al_if(al_truthy(c_ok), [&]() { return al_nth(int64_t{0}, c_res); }, [&]() { return int64_t{-1}; });
    const auto c_out = al_if(al_truthy(c_ok), [&]() { return al_nth(int64_t{1}, c_res); }, [&]() { return ""; });
    return al_and(
      xae_assert_ok("dist-ok-l", ok_l, true),
      [&]() -> AlVal {
        return al_and(
          xae_assert_ok("dist-me1", me1_s, "#<pid:1.1>"),
          [&]() -> AlVal {
            return al_and(
              xae_assert_ok(
                "dist-n1-rx",
                al_and(n2_ok, [&]() -> AlVal { return n2_val; }),
                al_list(
                  true,
                  al_cons(al_sym("ok"), al_list(al_sym("direct-hi"), al_make_pid(int64_t{2}, int64_t{1}), int64_t{777}))
                )
              ),
              [&]() -> AlVal {
                return al_and(
                  xae_assert_ok("dist-child-rc", c_rc, int64_t{0}),
                  [&]() -> AlVal {
                    return al_and(
                      xae_assert_ok(
                        "dist-child-out",
                        (al_string_find(c_out, "DIST_NODE2_PASS", int64_t{0}) >= int64_t{0}),
                        true
                      ),
                      [&]() -> AlVal {
                        return xae_assert_err("dist-unconn", "(send (make-pid 99 1) 'nope)", env3);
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

/// Suite 12: OS Builtins (sys)
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_sys() {
  const auto dir = al_cat("/tmp/xae_sys_", al_str(al_sys_time_ns()));
  const auto f1 = al_cat(dir, "/alpha.txt");
  const auto f2 = al_cat(dir, "/beta.txt");
  const auto code = al_cat("(let* ((av (sys-argv))\n                         (t0 (sys-time-ns))\n                         (w0 (sys-wall-seconds))\n                         (mk (sys-mkdir \"", dir, "\"))\n                         (st-d (sys-stat \"", dir, "\"))\n                         (wf (write-file \"", f1, "\" \"hello-sys\"))\n                         (st-f (sys-stat \"", f1, "\"))\n                         (rd1 (sys-readdir \"", dir, "\"))\n                         (rn (sys-rename \"", f1, "\" \"", f2, "\"))\n                         (st-old (sys-stat \"", f1, "\"))\n                         (st-new (sys-stat \"", f2, "\"))\n                         (rd2 (sys-readdir \"", dir, "\"))\n                         (ex (sys-exec '(\"/bin/cat\") \"pipe-ok\"))\n                         (ul (sys-unlink \"", f2, "\"))\n                         (st-gone (sys-stat \"", f2, "\"))\n                         (t1 (sys-time-ns))\n                         (w1 (funcall sys-wall-seconds)))\n                    (list\n                      (and (pairp av) (stringp (car av)))\n                      mk\n                      (nth 3 st-d)\n                      wf\n                      (nth 0 st-f)\n                      (nth 3 st-f)\n                      (not (null (member \"alpha.txt\" rd1)))\n                      rn\n                      st-old\n                      (nth 0 st-new)\n                      (not (null (member \"beta.txt\" rd2)))\n                      ex\n                      ul\n                      st-gone\n                      (>= t1 t0)\n                      (and (> w0 1700000000) (>= w1 w0) (<= (- w1 w0) 60))))");
  const auto ok = xae_check_eval(
    "sys-main",
    code,
    al_list(
      true,
      true,
      true,
      true,
      int64_t{9},
      nullptr,
      true,
      true,
      nullptr,
      int64_t{9},
      true,
      al_list(int64_t{0}, "pipe-ok", ""),
      true,
      nullptr,
      true,
      true
    )
  );
  (void)(al_sys_unlink(f1));
  (void)(al_sys_unlink(f2));
  (void)(al_sys_exec(al_list("/bin/rmdir", dir), ""));
  return ok;
}

/// Check the V2 core forms and their short spellings.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_v2_syntax() {
  return al_and(
    xae_check_eval(
      "v2-main",
      "(defstruct xpt x y)\n       (defstruct tpt (x i64) (y i64))\n       (defstruct tbox (val i64))\n       (defstruct lpt (a b))\n       (defun typed-add ((x i64) (y i64)) -> i64 (+ x y))\n       (defun-local typed-scale ((p tpt) (k i64)) -> i64 (fx* (tpt-x p) k))\n       (defun msum (xs acc)\n         (match xs\n           (nil acc)\n           ((cons h tl) (msum tl (fx+ acc h)))))\n       (let* ((sl (slice (slice \"xxFooBarzz\" 2 8) 3 6))\n              (mp (map-from-pairs '((a . 1) (b . 2))))\n              (mm (map-merge mp (map-from-pairs '((b . 9) (c . 3)))))\n              (va (f64-vec-from-list (list (f64 \"1.5\") 2)))\n              (vb (f64-vec-from-list '(4 5)))\n              (pv (pvec-push (pvec-push (pvec-empty) 10) 20))\n              (pv2 (pvec-set pv 0 99))\n              (pt (make-xpt 3 4))\n              (tp (make-tpt 5 6))\n              (tb (make-tbox 42))\n              (lp (make-lpt 8 9)))\n         (list\n           (bytes-skip-ws \"  \\tfoo\" 0)\n           (bytes-scan-atom \"foo(bar)\" 0)\n           (bytes-find-byte \"hello\" 0 108)\n           (bytes-find-byte \"hello\" 0 122)\n           (bytes-i64-at (bytes-u64 -7) 0)\n           (slicep sl) (slice-len sl) (slice-ref sl -1)\n           (slice-to-string sl) (slice-to-symbol sl) (slice-eq sl \"Bar\")\n           (map-get mm 'a) (map-get mm 'b) (map-get mm 'c)\n           (f64p (f64 1)) (f64->int (f64 \"3.9\")) (f64->str (f64sqrt (f64 \"2.25\")))\n           (f64->str (f64/ (f64- (f64* (f64+ (f64 1) (f64 2)) (f64 3)) (f64 1)) (f64 4)))\n           (f64< (f64 1) (f64 2)) (f64> (f64 2) (f64 1)) (f64= (f64 2) (f64 \"2.0\"))\n           (f64-vec-len va) (f64->str (f64-vec-ref va 0)) (f64->str (f64-vec-dot va vb))\n           (pvecp pv) (pvec-len pv) (pvec-ref pv 0) (pvec-ref pv2 0) (pvec-ref pv2 -1)\n           (pmap (lambda (x) (fx* x x)) '(1 2 3 4))\n           (xpt-p pt) (xpt-x (xpt-with-x pt 7))\n           (tpt-p tp) (tpt-y tp) (tbox-p tb) (tbox-val tb) (lpt-p lp) (lpt-b lp)\n           (typed-add 10 20) (typed-scale tp 3)\n           (match pt ((xpt a b) (fx+ a b)) (_ 0))\n           (msum '(1 2 3 4 5) 0)))",
      al_list(
        int64_t{3},
        int64_t{3},
        int64_t{2},
        int64_t{-1},
        int64_t{-7},
        true,
        int64_t{3},
        int64_t{114},
        "Bar",
        al_sym("bar"),
        true,
        int64_t{1},
        int64_t{9},
        int64_t{3},
        true,
        int64_t{3},
        "1.5",
        "2.0",
        true,
        true,
        true,
        int64_t{2},
        "1.5",
        "16.0",
        true,
        int64_t{2},
        int64_t{10},
        int64_t{99},
        int64_t{20},
        sexp(int64_t{1}, int64_t{4}, int64_t{9}, int64_t{16}),
        true,
        int64_t{7},
        true,
        int64_t{6},
        true,
        int64_t{42},
        true,
        int64_t{9},
        int64_t{30},
        int64_t{15},
        int64_t{7},
        int64_t{15}
      )
    ),
    [&]() -> AlVal {
      return xae_check_eval(
        "v2-short-syntax",
        "(struct dpt (x i64) (y i64))\n       (def dadd ((a i64) (b i64)) -> i64 (+ a b))\n       (def- dmul2 (x) (* x 2))\n       (bind (q r) (values 7 8)\n         (let* ((dp (make-dpt q r))\n                (m0 (map 'a 10 'b 20))\n                (m1 (put m0 'c 30))\n                (m2 (del m1 'a))\n                (v0 (put #(1 2 3) 1 99))\n                (sl (slice \"hello\" 1 4)))\n           (list\n             (dpt-p dp) (dpt-x (dpt-with-x dp 9)) (dadd (dpt-x dp) (dpt-y dp)) (dmul2 6)\n             (len (map)) (len m0) (get m0 'a) (has m0 'b) (get m1 'c) (has m2 'a)\n             (at v0 1) (at v0 -1)\n             (len \"hello\") (len #(1 2 3 4)) (len '(1 2)) (len nil) (len sl)\n             (at \"hello\" 1) (at \"hello\" -1) (at '(10 20 30) 1) (at sl 0)\n             (str 42) (str (f64 \"1.5\")) (str 'abc) (str \"hi\") (str sl)\n             (sym \"foo\") (sym sl) (sym 'bar)\n             (int \"42\") (int (f64 \"3.9\")) (int 7)\n             (cat \"ab\" \"cd\") (sub \"abcdef\" 1 4) (byte \"ABC\" 1) (byte \"ABC\" -1)\n             (str (+ (f64 \"1.5\") (f64 \"2.5\")))\n             (str (- (f64 \"5.0\") (f64 \"1.5\")))\n             (str (f64- (f64 \"0.0\") (f64 \"2.5\")))\n             (str (* (f64 \"2.0\") (f64 \"3.5\")))\n             (str (/ (f64 \"7.0\") (f64 \"2.0\")))\n             (< (f64 \"1.5\") (f64 \"2.5\"))\n             (> (f64 \"2.5\") (f64 \"1.5\"))\n             (= (f64 \"2.0\") (f64 2)))))",
        al_list(
          true,
          int64_t{9},
          int64_t{15},
          int64_t{12},
          int64_t{0},
          int64_t{2},
          int64_t{10},
          true,
          int64_t{30},
          nullptr,
          int64_t{99},
          int64_t{3},
          int64_t{5},
          int64_t{4},
          int64_t{2},
          int64_t{0},
          int64_t{3},
          int64_t{101},
          int64_t{111},
          int64_t{20},
          int64_t{101},
          "42",
          "1.5",
          "abc",
          "hi",
          "ell",
          al_sym("foo"),
          al_sym("ell"),
          al_sym("bar"),
          int64_t{42},
          int64_t{3},
          int64_t{7},
          "abcd",
          "bcd",
          int64_t{66},
          int64_t{67},
          "4.0",
          "3.5",
          "-2.5",
          "7.0",
          "3.5",
          true,
          true,
          true
        )
      );
    }
  );
}

/// Check contract opt-in, failures, and decreasing recursive calls.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_v2_contracts() {
  return al_and(
    xae_check_eval(
      "v2-contracts-and-wave1",
      "(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n         (requires (<= lo hi))\n         (ensures (and (>= result lo) (<= result hi)))\n         (if (< x lo) lo (if (> x hi) hi x)))\n       (def abs-val ((x i64)) -> i64\n         (ensures (>= result 0))\n         (if (< x 0) (- 0 x) x))\n       (let* ((iv0 (i64-vec-make 3 10))\n              (iv1 (i64-vec-from-list '(1 2 3 4)))\n              (iv2 (i64-vec-set iv0 1 25))\n              (fv1 (f64-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\"))))\n              (fv2 (f64-vec-from-list (list (f64 \"2.0\") (f64 \"4.0\"))))\n              (fv-add (f64-vec-add fv1 fv2))\n              (fv-mul (f64-vec-mul fv1 fv2))\n              (fv-sc (f64-vec-scale fv1 (f64 \"2.0\")))\n              (fv-set (f64-vec-set fv1 1 5))\n              (fv-put (put fv1 -1 9)))\n         (list\n           (clamp 5 1 10) (clamp -3 1 10) (clamp 99 1 10)\n           (abs-val -7) (abs-val 4)\n           (i64-vecp iv0) (i64-vecp '(1 2))\n           (i64-vec-len iv0) (i64-vec-ref iv2 1) (i64-vec-ref iv0 1) (i64-vec-ref iv1 -1)\n           (i64-vec-sum iv1) (i64-vec-sum iv2)\n           (len iv1) (at iv1 2) (i64-vec-ref (put iv1 0 99) 0)\n           (f64->str (f64-vec-sum fv-add))\n           (f64->str (f64-vec-sum fv-mul))\n           (f64->str (f64-vec-sum fv-sc))\n           (f64->str (f64-vec-sum fv-set))\n           (f64->str (f64-vec-ref fv-put 1))))",
      al_list(
        int64_t{5},
        int64_t{1},
        int64_t{10},
        int64_t{7},
        int64_t{4},
        true,
        nullptr,
        int64_t{3},
        int64_t{25},
        int64_t{10},
        int64_t{4},
        int64_t{10},
        int64_t{45},
        int64_t{4},
        int64_t{3},
        int64_t{99},
        "10.0",
        "13.0",
        "8.0",
        "6.5",
        "9.0"
      )
    ),
    [&]() -> AlVal {
      return al_and(
        xae_assert_err(
          "v2-contract-requires-err",
          "(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n         (requires (<= lo hi))\n         (ensures (and (>= result lo) (<= result hi)))\n         (if (< x lo) lo (if (> x hi) hi x)))\n       (clamp 5 10 1)",
          xae_make_env_ct()
        ),
        [&]() -> AlVal {
          return al_and(
            xae_check_eval(
              "v2-contract-off-by-default",
              "(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n         (requires (<= lo hi))\n         (ensures (and (>= result lo) (<= result hi)))\n         (if (< x lo) lo (if (> x hi) hi x)))\n       (def bad-dec ((n i64)) -> i64 (decreases n) n)\n       (def pos ((x i64 (> x 0))) -> (i64 (> result 0)) (- x 5))\n       (list (clamp 5 10 1) (bad-dec -1) (pos 1))",
              al_list(int64_t{10}, int64_t{-1}, int64_t{-4})
            ),
            [&]() -> AlVal {
              return al_and(
                xae_assert_err(
                  "v2-contract-ensures-err",
                  "(def bad-abs ((x i64)) -> i64\n         (ensures (>= result 0))\n         x)\n       (bad-abs -5)",
                  xae_make_env_ct()
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_check_eval(
                      "v2-data-decreases-axpy",
                      "(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))\n       (def eval-expr ((e Expr)) -> i64\n         (match e\n           ((Lit n) n)\n           ((Add a b) (+ (eval-expr a) (eval-expr b)))))\n       (def sum-to ((n i64)) -> i64\n         (requires (>= n 0))\n         (decreases n)\n         (ensures (>= result 0))\n         (if (= n 0) 0 (+ n (sum-to (- n 1)))))\n       (let* ((e (Add (Lit 10) (Add (Lit 20) (Lit 12))))\n              (fv1 (f64-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\"))))\n              (fv2 (f64-vec-from-list (list (f64 \"2.0\") (f64 \"4.0\"))))\n              (ax (f64-vec-axpy (f64 \"2.0\") fv1 fv2)))\n         (list\n           (expr-p e) (expr-p (Lit 1)) (expr-p #(1 2))\n           (lit-p (Lit 5)) (add-p (Lit 5)) (add-p e)\n           (lit-n (Lit 7)) (lit-n (add-a e))\n           (eval-expr e)\n           (sum-to 5)\n           (f64->str (f64-vec-sum ax))\n           (mmap-file \"/dev/null\")))",
                      al_list(
                        true,
                        true,
                        nullptr,
                        true,
                        nullptr,
                        true,
                        int64_t{7},
                        int64_t{10},
                        int64_t{42},
                        int64_t{15},
                        "14.0",
                        ""
                      )
                    ),
                    [&]() -> AlVal {
                      return xae_assert_err(
                        "v2-contract-decreases-err",
                        "(def bad-dec ((n i64)) -> i64\n         (decreases n)\n         n)\n       (bad-dec -1)",
                        xae_make_env_ct()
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

/// Check ADT matching, variant validation, and name collisions.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_v2_adt_match() {
  return al_and(
    xae_check_eval(
      "v2-adt-0field-match",
      "(data Opt (None) (Some (val i64)))\n       (def opt-or ((o Opt) (d i64)) -> i64\n         (match o (None d) ((Some v) v)))\n       (list (opt-or (Some 42) 77) (opt-or (None) 77))",
      al_list(int64_t{42}, int64_t{77})
    ),
    [&]() -> AlVal {
      return al_and(
        xae_check_error("v2-match-dup-pvar", "(match (cons 1 2) ((cons x x) x))"),
        [&]() -> AlVal {
          return al_and(
            xae_check_error("v2-match-dup-or-pvar", "(match (cons 1 2) ((cons (or x y) x) x))"),
            [&]() -> AlVal {
              return al_and(
                xae_check_eval(
                  "v2-match-valid-or-pvar",
                  "(match (cons 7 2) ((or (cons x 1) (cons x 2)) x) (_ 0))",
                  int64_t{7}
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_check_error("v2-data-dup-variant", "(data Dup (A) (A))"),
                    [&]() -> AlVal {
                      return al_and(
                        xae_check_error("v2-data-dup-variant-case", "(data DupCase (Foo) (foo))"),
                        [&]() -> AlVal {
                          return al_and(
                            xae_check_error("v2-data-redef-same-name", "(data Redef (R1)) (data Redef (R2))"),
                            [&]() -> AlVal {
                              return al_and(
                                xae_check_eval(
                                  "v2-adt-top-t-wildcard-vs-nested",
                                  "(data FlagBox (FB (v any)) (FBEmpty))\n       (list\n         (match (FB 42) ((FBEmpty) 1) (t 2))\n         (match (FB nil) ((FB t) 1) (t 2))\n         (match (FB t) ((FB t) 1) (t 2))\n         (match 5 (t 1) (_ 2)))",
                                  al_list(int64_t{2}, int64_t{2}, int64_t{1}, int64_t{2})
                                ),
                                [&]() -> AlVal {
                                  return al_and(
                                    xae_check_eval(
                                      "v2-data-hash-collision-probes",
                                      "(data aaaa (V1)) (data dlbz (V2) (V3 (x i64)))\n       (list (at (V1) 0) (at (V2) 0) (at (V3 7) 0) (aaaa-p (V2)) (dlbz-p (V1)) (dlbz-p (V3 1))\n             (match (V3 9) ((V2) 2) ((V3 x) x)))",
                                      al_list(
                                        int64_t{3245480},
                                        int64_t{3245544},
                                        int64_t{3245545},
                                        nullptr,
                                        nullptr,
                                        true,
                                        int64_t{9}
                                      )
                                    ),
                                    [&]() -> AlVal {
                                      return xae_check_error(
                                        "v2-data-over-64-variants",
                                        "(data TooMany\n         v0 v1 v2 v3 v4 v5 v6 v7 v8 v9\n         v10 v11 v12 v13 v14 v15 v16 v17 v18 v19\n         v20 v21 v22 v23 v24 v25 v26 v27 v28 v29\n         v30 v31 v32 v33 v34 v35 v36 v37 v38 v39\n         v40 v41 v42 v43 v44 v45 v46 v47 v48 v49\n         v50 v51 v52 v53 v54 v55 v56 v57 v58 v59\n         v60 v61 v62 v63 v64)"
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

/// Suite 13: Wave 1-3 Builtins, pvec, defstruct, match & sequential pmap (v2)
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_v2() {
  return al_and(
    xae_test_v2_syntax(),
    [&]() -> AlVal {
      return al_and(xae_test_v2_contracts(), [&]() -> AlVal { return xae_test_v2_adt_match(); });
    }
  );
}

/// Check packed vector operations and reject invalid indices and elements.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_sprint234_packed_vecs() {
  return al_and(
    xae_check_eval(
      "sp234-packed-vecs",
      "(let* ((fv0 (f32-vec-make 3 (f64 \"1.5\")))\n              (fv1 (f32-vec-from-list (list 2 (f64 \"3.5\") -1)))\n              (fv2 (f32-vec-set fv1 -1 (f64 \"4.0\")))\n              (fva (f32-vec-add fv0 fv2))\n              (fvs (f32-vec-scale fv1 (f64 \"2.0\")))\n              (iv0 (i32-vec-make 2 2147483647))\n              (iv1 (i32-vec-from-list '(1 2)))\n              (iv-wrap (i32-vec-add iv0 iv1))\n              (iv-big (i32-vec-from-list '(2147483647 2147483647)))\n              (iv-d1 (i32-vec-from-list '(46341 46341)))\n              (iv-set (i32-vec-set iv1 -1 -5))\n              (uv0 (u8-vec-make 4 65))\n              (uv1 (u8-vec-from-list '(10 65 200 65 255)))\n              (uv2 (u8-vec-set uv1 -1 0)))\n         (list\n           (f32-vecp fv0) (f32-vecp uv0) (f32-vec-len fv0)\n           (f64->str (f32-vec-ref fv0 1)) (f64->str (f32-vec-ref fv2 -1))\n           (f64->str (f32-vec-ref fv1 2))\n           (f64->str (f32-vec-dot fv0 fv2))\n           (f64->str (f32-vec-sum fva))\n           (f64->str (f32-vec-sum fvs))\n           (i32-vecp iv0) (i32-vec-len iv-wrap)\n           (i32-vec-ref iv-wrap 0) (i32-vec-ref iv-wrap -1)\n           (i32-vec-ref iv-set 1)\n           (i32-vec-sum iv-big)\n           (i32-vec-dot iv-d1 iv-d1)\n           (u8-vecp uv1) (u8-vec-len uv1)\n           (u8-vec-ref uv1 -1) (u8-vec-ref uv2 4)\n           (u8-vec-find uv1 65 0) (u8-vec-find uv1 65 2) (u8-vec-find uv1 99 0)\n           (u8-vec-sum uv1)\n           (len fv0) (len iv1) (len uv1)\n           (f64->str (at fv1 1)) (at iv-set -1) (at uv1 2)\n           (i32-vec-ref (put iv1 0 77) 0) (u8-vec-ref (put uv2 0 123) 0)\n           (equal (f32-vec-from-list '(1 2)) (f32-vec-from-list '(1 2)))\n           (equal (i32-vec-from-list '(1 2)) (i32-vec-from-list '(1 3)))\n           (equal (u8-vec-from-list '(1 2)) (u8-vec-from-list '(1 2)))\n           (progn (send (self) (list fv0 iv1 uv1))\n                  (let ((m (recv)))\n                    (list (f32-vecp (nth 0 m)) (i32-vec-sum (nth 1 m)) (u8-vec-sum (nth 2 m)))))))",
      al_list(
        true,
        nullptr,
        int64_t{3},
        "1.5",
        "4.0",
        "-1.0",
        "14.25",
        "14.0",
        "9.0",
        true,
        int64_t{2},
        int64_t{-2147483648},
        int64_t{-2147483647},
        int64_t{-5},
        int64_t{4294967294LL},
        int64_t{4294976562LL},
        true,
        int64_t{5},
        int64_t{255},
        int64_t{0},
        int64_t{1},
        int64_t{3},
        int64_t{-1},
        int64_t{595},
        int64_t{3},
        int64_t{2},
        int64_t{5},
        "3.5",
        int64_t{-5},
        int64_t{200},
        int64_t{77},
        int64_t{123},
        true,
        nullptr,
        true,
        al_list(true, int64_t{3}, int64_t{595})
      )
    ),
    [&]() -> AlVal {
      return xae_check_errors(
        "sp234-u8-find-neg"("(u8-vec-find (u8-vec-from-list '(1 2)) 1 -1)"),
        "sp234-u8-find-oob"("(u8-vec-find (u8-vec-from-list '(1 2)) 1 3)"),
        "sp234-u8-oob-val"("(u8-vec-make 2 256)"),
        "sp234-i32-oob-val"("(i32-vec-from-list '(2147483648))"),
        "sp234-f32-len-mis"("(f32-vec-dot (f32-vec-make 2 1) (f32-vec-make 3 1))")
      );
    }
  );
}

/// Check refinement, capability, and arena behavior, including depth and index guards.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_sprint234_arena_and_caps() {
  return al_and(
    xae_check_eval(
      "sp234-arena-caps-gen-ref-when",
      "(data (Option a) (None) (Some (val a)))\n       (data (Result a e) (Ok (val a)) (Err (err e)))\n       (struct (Box a) (val a))\n       (def mk-pos ((x i64 (> x 0))) -> (i64 (> result 0))\n         (+ x 1))\n       (def safe-opt ((o (Option i64))) -> ((Option i64) (some-p result)) (!io !fs-ro)\n         o)\n       (def dyn-apply ((f (fn (i64) i64)) (x i64)) -> i64 !dyn\n         (funcall f x))\n       (def fall ((o (Option i64))) -> i64\n         (match o\n           ((Some v) :when (> v 10) v)\n           ((Some v) (+ v 100))\n           (None -1)))\n       (def var-fall ((x i64)) -> i64\n         (match x\n           (n :when (> n 5) (* n 2))\n           (_ 0)))\n       (with-arena\n         (let (((v !f32-vec) (f32-vec-make 2 3))\n               ((bx (Box (Option i64))) (make-box (Some 12))))\n           (list\n             (mk-pos 4)\n             (some-val (safe-opt (box-val bx)))\n             (fall (box-val bx))\n             (fall (Some 3))\n             (fall (None))\n             (var-fall 7)\n             (var-fall 3)\n             (ok-p (Ok 1)) (err-p (Err \"e\"))\n             (box-p bx) (f64->int (f32-vec-sum v)))))",
      al_list(
        int64_t{5},
        int64_t{12},
        int64_t{12},
        int64_t{103},
        int64_t{-1},
        int64_t{14},
        int64_t{0},
        true,
        true,
        true,
        int64_t{6}
      )
    ),
    [&]() -> AlVal {
      return al_and(
        xae_assert_err(
          "sp234-bad-param-ref",
          "(def mk-pos ((x i64 (> x 0))) -> i64 x) (mk-pos 0)",
          xae_make_env_ct()
        ),
        [&]() -> AlVal {
          return al_and(
            xae_assert_err(
              "sp234-bad-ret-ref",
              "(def mk-bad ((x i64)) -> (i64 (> result 0)) (- x 10)) (mk-bad 5)",
              xae_make_env_ct()
            ),
            [&]() -> AlVal {
              return al_and(
                xae_check_error("sp234-bad-cap", "(def f (x) (!pure !io) x)"),
                [&]() -> AlVal {
                  return al_and(
                    xae_check_error("sp234-reject-pure-cap", "(def f (x) !pure x)"),
                    [&]() -> AlVal {
                      return al_and(
                        xae_check_error("sp234-reject-defvar", "(defvar g 1)"),
                        [&]() -> AlVal {
                          return al_and(
                            xae_check_error("sp234-reject-setq", "(let ((x 1)) (setq x 2))"),
                            [&]() -> AlVal {
                              return al_and(
                                xae_check_error("sp234-reject-while", "(while nil 1)"),
                                [&]() -> AlVal {
                                  return al_and(
                                    xae_check_eval(
                                      "sp234-accept-dyn-cap",
                                      "(def f (g x) (!io !dyn) (funcall g x)) (f (lambda (u) (+ u 1)) 41)",
                                      int64_t{42}
                                    ),
                                    [&]() -> AlVal {
                                      return al_and(
                                        xae_check_error("sp234-bad-bang", "(def f ((x !i64)) x)"),
                                        [&]() -> AlVal {
                                          return xae_check_eval(
                                            "sp234-bigint-str-idx-and-arena-depth",
                                            "(def arena-n (n) (if (= n 0) 7 (with-arena (arena-n (- n 1)))))\n       (def arena-esc (n) (if (= n 0) (return-val 9) (with-arena (arena-esc (- n 1)))))\n       (list\n         (xa-try (lambda () (string-ref \"abc\" 18446744073709551616)))\n         (xa-try (lambda () (char-code-at \"abc\" -9223372036854775809)))\n         (arena-n 64)\n         (xa-try (lambda () (arena-n 65)))\n         (catch-return (arena-esc 40))\n         (arena-n 64))",
                                            al_list(
                                              std::vector<AlVal>{al_sym("err"), "Expected integer\n"},
                                              std::vector<AlVal>{al_sym("err"), "Expected integer\n"},
                                              int64_t{7},
                                              std::vector<AlVal>{al_sym("err"), "with-arena nesting depth exceeded"},
                                              int64_t{9},
                                              int64_t{7}
                                            )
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

/// Check receive patterns, module visibility, and parallel and deferred evaluation.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_sprint234_modules_and_tasks() {
  return al_and(
    xae_check_eval(
      "sp234-recv-match",
      "(data Msg (Ping (n i64)) (Pong (s str)))\n       (defun sender (p)\n         (send p (Pong \"hi\"))\n         (send p (Ping 42)))\n       (let ((me (self)))\n         (send me 1)\n         (send me 20)\n         (send me 3)\n         (let* ((a (recv-match\n                     (n :when (> n 10) n)))\n                (b (recv-match\n                     ((:after 0) 'empty)))\n                (c (recv-match\n                     (x :when (< x 5) (* x 10))\n                     ((:after 0) 'none)))\n                (d (recv-timeout 100)))\n           (spawn sender (list me))\n           (let* ((p1 (recv-match\n                        ((Ping v) :when (> v 10) v)\n                        ((:after 2000) -1)))\n                  (s1 (recv-match\n                        ((Pong s) s)\n                        ((:after 2000) \"miss\"))))\n             (list a b c d p1 s1))))",
      al_list(
        int64_t{20},
        al_sym("empty"),
        int64_t{10},
        al_cons(al_sym("ok"), int64_t{3}),
        int64_t{42},
        "hi"
      )
    ),
    [&]() -> AlVal {
      return al_and(
        xae_check_eval(
          "sp234-module-import",
          "(module Core\n         (export Pair make-pair pair-a Option None Some box-it Box make-box box-val)\n         (data (Option a) (None) (Some (val a)))\n         (struct (Box a) (val a))\n         (struct Pair (a i64) (b i64))\n         (def box-it ((x i64)) -> (Box i64) (make-box x)))\n       (module Use\n         (export run-use)\n         (import Core :only (make-pair pair-a Some None box-it box-val) :as c)\n         (import Core)\n         (def run-use ((k i64)) -> i64\n           (let* ((p (c/make-pair k 9))\n                  (bx (c/box-it (c/pair-a p)))\n                  (o (Some (box-val bx))))\n             (match o\n               ((Some v) :when (> v 0) v)\n               ((Some _) 0)\n               (None -1)))))\n       (import Use :as u)\n       (list (u/run-use 7) (u/run-use -2))",
          al_list(int64_t{7}, int64_t{0})
        ),
        [&]() -> AlVal {
          return al_and(
            xae_check_error(
              "sp234-mod-unexported",
              "(module A (export pub) (def priv () 1) (def pub () (priv)))\n       (module B (import A) (def f () (A/priv)))"
            ),
            [&]() -> AlVal {
              return al_and(
                xae_check_eval(
                  "sp234-parlet-future-pmapvec-pfold",
                  "(module ParMod\n         (export compute)\n         (def compute ((x i64)) -> (list any)\n           (par-let (((x i64) (+ x 10))\n                     (y x))\n             (let* ((f1 (future (+ x y)))\n                    (f2 (future (+ x y)))\n                    (flazy (future (/ 1 0)))\n                    (v (pmap-vec (lambda (n) (* n 2)) #(1 2 3)))\n                    (f64s (pfold (lambda (k) k) (lambda (a b) (f64+ a b)) (f64 \"0.0\")\n                                 (f64-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\")))))\n                    (f32s (pfold (lambda (k) k) (lambda (a b) (f64+ a b)) (f64 \"0.0\")\n                                 (f32-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\"))))))\n               (list\n                 (+ x y)\n                 (futurep f1)\n                 (futurep flazy)\n                 (futurep 42)\n                 (functionp f1)\n                 (vecp f1)\n                 (format-sexp f1)\n                 (equal f1 f1)\n                 (equal f1 f2)\n                 (force f1)\n                 (force f1)\n                 (pfold (lambda (k) k) (lambda (a b) (cons b a)) nil '(1 2 3))\n                 (pfold (lambda (k) (+ k 1)) (lambda (a b) (+ a b)) 0 v)\n                 (pfold (lambda (k) k) (lambda (a b) (- a b)) 100 (i64-vec-from-list '(10 20 30)))\n                 (pfold (lambda (k) k) (lambda (a b) (+ a b)) 0 (i32-vec-from-list '(4 5)))\n                 (pfold (lambda (k) k) (lambda (a b) (+ a b)) 0 (u8-vec-from-list '(1 2 3)))\n                 (f64->str f64s)\n                 (f64->str f32s))))))\n       (import ParMod :only (compute))\n       (list (let ((f (future (/ 1 0)))) 42) (compute 5))",
                  al_list(
                    int64_t{42},
                    al_list(
                      int64_t{20},
                      true,
                      true,
                      nullptr,
                      nullptr,
                      nullptr,
                      "#<future>",
                      true,
                      nullptr,
                      int64_t{20},
                      int64_t{20},
                      al_list(int64_t{3}, int64_t{2}, int64_t{1}),
                      int64_t{15},
                      int64_t{40},
                      int64_t{9},
                      int64_t{6},
                      "4.0",
                      "4.0"
                    )
                  )
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_check_errors(
                      "sp234-force-non-future"("(force 42)"),
                      "sp234-force-lazy-err"("(let ((f (future (/ 1 0)))) (force f))"),
                      "sp234-call-future"("((future 1))"),
                      "sp234-pmapvec-non-vec"("(pmap-vec (lambda (x) x) '(1 2))"),
                      "sp234-pfold-dotted"("(pfold (lambda (x) x) + 0 '(1 . 2))")
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        xae_check_eval(
                          "sp234-future-memo",
                          "(let ((f (future (vec 1 2)))) (eq (force f) (force f)))",
                          true
                        ),
                        [&]() -> AlVal {
                          return al_and(
                            xae_check_eval(
                              "typed-tail-pmapvec-pfold-own-ret",
                              "(def f1 ((xs (vec i64))) -> (vec i64) (pmap-vec (lambda ((x i64)) -> i64 (* x 2)) xs))\n       (def f2 ((xs (vec i64))) -> (vec i64) (let ((g (lambda ((x i64)) -> i64 (+ x 1)))) (pmap-vec g xs)))\n       (def f3 ((xs (vec i64))) -> list (pfold (lambda ((x i64)) -> i64 (* x 2)) (lambda (a b) (cons b a)) nil xs))\n       (def f4 ((xs (list i64))) -> str\n         (pfold (lambda ((x i64)) -> i64 x) (lambda ((a any) (b i64)) -> str (cat (str a) (str b))) \"\" xs))\n       (list (f1 #(1 2 3)) (f2 #(1 2)) (f3 #(1 2 3)) (f4 '(1 2)))",
                              al_list(
                                std::vector<AlVal>{int64_t{2}, int64_t{4}, int64_t{6}},
                                std::vector<AlVal>{int64_t{2}, int64_t{3}},
                                al_list(int64_t{6}, int64_t{4}, int64_t{2}),
                                "12"
                              )
                            ),
                            [&]() -> AlVal {
                              return al_and(
                                xae_check_error_msg(
                                  "typed-tail-pmapvec-elem-ret-guard",
                                  "(def f ((xs vec)) -> (vec i64) (pmap-vec (lambda ((x any)) -> i64 x) xs)) (f (vec 1 \"a\"))",
                                  "Type error: expected i64, got string"
                                ),
                                [&]() -> AlVal {
                                  return al_and(
                                    xae_check_error("sp234-future-send-reject", "(send (self) (future 42))"),
                                    [&]() -> AlVal {
                                      return al_and(
                                        xae_check_eval(
                                          "sp234-future-spawn-capture",
                                          "(let ((me (self)) (f (future 42))) (spawn (lambda () (send me (force f))) nil) (recv))",
                                          int64_t{42}
                                        ),
                                        [&]() -> AlVal {
                                          return al_and(
                                            xae_check_error("sp234-parlet-dup", "(par-let ((x 1) (x 2)) x)"),
                                            [&]() -> AlVal {
                                              return xae_check_error("sp234-let-dup", "(let ((x 1) (x 2)) x)");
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

/// Suite 14: Sprint 2-4 Parity (27 packed vecs, !T, !caps, with-arena, generics, refinements, :when, recv-match, module/import)
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_sprint234() {
  return al_and(
    xae_test_sprint234_packed_vecs(),
    [&]() -> AlVal {
      return al_and(
        xae_test_sprint234_arena_and_caps(),
        [&]() -> AlVal {
          return xae_test_sprint234_modules_and_tasks();
        }
      );
    }
  );
}

/// Check trait dispatch over primitive and declared types, including inside actors.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t9c_dispatch() {
  return al_and(
    xae_check_eval(
      "t9c-dispatch-primitives",
      "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (if (< x y) -1 (if (= x y) 0 1))))\n       (impl (Ord str) (def cmp ((x str) (y str)) -> i64 (if (equal x y) 0 1)))\n       (list (cmp 1 2) (cmp 2 2) (cmp 3 2) (cmp \"a\" \"a\") (cmp \"a\" \"b\"))",
      al_list(int64_t{-1}, int64_t{0}, int64_t{1}, int64_t{0}, int64_t{1})
    ),
    [&]() -> AlVal {
      return al_and(
        xae_check_eval(
          "t9c-dispatch-struct-adt-and-rest",
          "(struct pt (x i64) (y i64))\n       (data shape (circle (r i64)) (sq (s i64)))\n       (trait (Area a) (area ((s a)) -> i64))\n       (impl (Area pt) (def area ((s pt)) -> i64 (+ (pt-x s) (pt-y s))))\n       (impl (Area shape) (def area ((s shape)) -> i64\n         (if (circle-p s) (* 3 (circle-r s)) (* (sq-s s) (sq-s s)))))\n       (impl (Area bool) (def area ((s bool)) -> i64 (if s 1 0)))\n       (impl (Area sym) (def area ((s sym)) -> i64 (len (str s))))\n       (impl (Area f64) (def area ((s f64)) -> i64 2))\n       (list (area (make-pt 1 2)) (area (circle 2)) (area (sq 3))\n             (area t) (area nil) (area 'ab) (area 1.5))",
          al_list(
            int64_t{3},
            int64_t{6},
            int64_t{9},
            int64_t{1},
            int64_t{0},
            int64_t{2},
            int64_t{2}
          )
        ),
        [&]() -> AlVal {
          return al_and(
            xae_check_eval(
              "t9c-constrained-generic-effect-param",
              "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (trait (Show b) (shw ((x b)) -> str))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (if (< x y) -1 1)))\n       (impl (Show sym) (def shw ((x sym)) -> str (str x)))\n       (def (max-of (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> str !e\n         (cat (shw tag) \":\" (str (if (> (cmp x y) 0) x y))))\n       (list (max-of 3 7 'm) (max-of 9 7 'n))",
              al_list("m:7", "n:9")
            ),
            [&]() -> AlVal {
              return al_and(
                xae_check_eval(
                  "t9c-lexical-shadowing-wins",
                  "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 7))\n       (list (cmp 1 2) (let ((cmp (lambda (p q) 99))) (cmp 1 2)) (cmp 1 2))",
                  al_list(int64_t{7}, int64_t{99}, int64_t{7})
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_check_eval(
                      "t9c-multi-method-and-nesting",
                      "(trait (Num a) (dbl ((x a)) -> a) (zero ((x a)) -> a))\n       (impl (Num i64) (def dbl ((x i64)) -> i64 (+ x x)) (def zero ((x i64)) -> i64 0))\n       (list (dbl 21) (zero 5) (dbl (dbl 2)))",
                      al_list(int64_t{42}, int64_t{0}, int64_t{8})
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        xae_check_eval(
                          "t9c-method-effect-tag-and-non-self-param",
                          "(trait (Tag a) (tag-of ((x a) (n i64)) -> str !io))\n       (impl (Tag i64) (def tag-of ((x i64) (n i64)) -> str !io (cat (str x) \"/\" (str n))))\n       (tag-of 4 5)",
                          "4/5"
                        ),
                        [&]() -> AlVal {
                          return xae_check_eval(
                            "t9c-dispatch-inside-spawned-actor",
                            "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (if (< x y) -1 1)))\n       (let ((me (self))) (spawn (lambda () (send me (cmp 1 2))) nil) (recv))",
                            int64_t{-1}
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

/// Check invalid trait declarations, impl signatures, and constrained calls.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t9c_trait_errors() {
  return al_and(
    xae_check_error(
      "t9c-duplicate-trait",
      "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (trait (Ord a) (cmp2 ((x a) (y a)) -> i64))"
    ),
    [&]() -> AlVal {
      return al_and(
        xae_check_error("t9c-trait-without-methods", "(trait (Ord a))"),
        [&]() -> AlVal {
          return al_and(
            xae_check_error(
              "t9c-method-without-self-param",
              "(trait (Ord a) (cmp ((x i64) (y i64)) -> i64))"
            ),
            [&]() -> AlVal {
              return al_and(
                xae_check_error(
                  "t9c-method-owned-by-another-trait",
                  "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (trait (Eqv b) (cmp ((x b) (y b)) -> bool))"
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_check_error(
                      "t9c-trait-name-clashes-with-struct",
                      "(struct ord (x i64))\n       (trait (Ord a) (cmp ((x a) (y a)) -> i64))"
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        xae_check_error(
                          "t9c-impl-unknown-trait",
                          "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 1))"
                        ),
                        [&]() -> AlVal {
                          return al_and(
                            xae_check_error(
                              "t9c-impl-unknown-target-type",
                              "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord nope) (def cmp ((x nope) (y nope)) -> i64 1))"
                            ),
                            [&]() -> AlVal {
                              return al_and(
                                xae_check_error(
                                  "t9c-duplicate-impl",
                                  "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 1))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 2))"
                                ),
                                [&]() -> AlVal {
                                  return al_and(
                                    xae_check_error(
                                      "t9c-impl-missing-method",
                                      "(trait (Num a) (dbl ((x a)) -> a) (zero ((x a)) -> a))\n       (impl (Num i64) (def dbl ((x i64)) -> i64 (+ x x)))"
                                    ),
                                    [&]() -> AlVal {
                                      return al_and(
                                        xae_check_error(
                                          "t9c-impl-unknown-method",
                                          "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 1)\n                       (def nope ((x i64)) -> i64 1))"
                                        ),
                                        [&]() -> AlVal {
                                          return al_and(
                                            xae_check_error(
                                              "t9c-impl-duplicate-method",
                                              "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 1)\n                       (def cmp ((x i64) (y i64)) -> i64 2))"
                                            ),
                                            [&]() -> AlVal {
                                              return al_and(
                                                xae_check_error(
                                                  "t9c-impl-arity-mismatch",
                                                  "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64)) -> i64 1))"
                                                ),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    xae_check_error(
                                                      "t9c-impl-param-type-mismatch",
                                                      "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y str)) -> i64 1))"
                                                    ),
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        xae_check_error(
                                                          "t9c-impl-return-type-mismatch",
                                                          "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> str \"x\"))"
                                                        ),
                                                        [&]() -> AlVal {
                                                          return al_and(
                                                            xae_check_error(
                                                              "t9c-impl-rest-parameter",
                                                              "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) &rest (y i64)) -> i64 1))"
                                                            ),
                                                            [&]() -> AlVal {
                                                              return al_and(
                                                                xae_check_error(
                                                                  "t9c-call-without-impl",
                                                                  "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 1))\n       (cmp 1.5 2.5)"
                                                                ),
                                                                [&]() -> AlVal {
                                                                  return al_and(
                                                                    xae_check_error(
                                                                      "t9c-call-mixed-concrete-arg-types",
                                                                      "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 1))\n       (cmp 1 \"a\")"
                                                                    ),
                                                                    [&]() -> AlVal {
                                                                      return al_and(
                                                                        xae_check_error(
                                                                          "t9c-call-arity-mismatch",
                                                                          "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 1))\n       (cmp 1)"
                                                                        ),
                                                                        [&]() -> AlVal {
                                                                          return al_and(
                                                                            xae_check_error(
                                                                              "t9c-unconstrained-trait-call",
                                                                              "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 1))\n       (def (pick a) ((x a) (y a)) -> i64 (cmp x y))"
                                                                            ),
                                                                            [&]() -> AlVal {
                                                                              return al_and(
                                                                                xae_check_error(
                                                                                  "t9c-unknown-trait-in-header",
                                                                                  "(def (pick (a Nope)) ((x a) (y a)) -> i64 1)"
                                                                                ),
                                                                                [&]() -> AlVal {
                                                                                  return al_and(
                                                                                    xae_check_error(
                                                                                      "t9c-constraint-unsatisfied-at-call",
                                                                                      "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 1))\n       (def (pick (a Ord)) ((x a) (y a)) -> i64 (cmp x y))\n       (pick 1.5 2.5)"
                                                                                    ),
                                                                                    [&]() -> AlVal {
                                                                                      return al_and(
                                                                                        xae_check_error(
                                                                                          "t9c-constraint-mixed-types-at-call",
                                                                                          "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 1))\n       (def (pick (a Ord)) ((x a) (y a)) -> i64 (cmp x y))\n       (pick 1 \"a\")"
                                                                                        ),
                                                                                        [&]() -> AlVal {
                                                                                          return al_and(
                                                                                            xae_check_error(
                                                                                              "t9c-duplicate-constraint-trait",
                                                                                              "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (def (pick (a Ord Ord)) ((x a) (y a)) -> i64 1)"
                                                                                            ),
                                                                                            [&]() -> AlVal {
                                                                                              return xae_check_error(
                                                                                                "t9c-trait-method-redefined-by-def",
                                                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (def cmp (x y) 1)"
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

/// Check visibility of imported, exported, and private traits and impls.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t9c_module_traits() {
  return al_and(
    xae_check_eval(
      "t9c-trait-inside-module",
      "(module m (export Ord cmp f)\n         (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n         (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n         (def f ((n i64)) -> i64 (cmp n 1)))\n       (import m)\n       (+ (f 7) (cmp 10 4))",
      int64_t{12}
    ),
    [&]() -> AlVal {
      return al_and(
        xae_check_eval(
          "t9c-impl-inside-module-of-imported-trait",
          "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (module m (export f)\n         (struct Pt (x i64))\n         (def- scale ((n i64)) -> i64 (* n 10))\n         (impl (Ord Pt) (def cmp ((p Pt) (q Pt)) -> i64 (- (scale (pt-x p)) (scale (pt-x q)))))\n         (def f () -> i64 (cmp (make-pt 3) (make-pt 1))))\n       (import m)\n       (f)",
          int64_t{20}
        ),
        [&]() -> AlVal {
          return al_and(
            xae_check_error(
              "t9c-private-module-trait-rejected-outside",
              "(module m (export f)\n         (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n         (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 1))\n         (def f () -> i64 (cmp 2 1)))\n       (import m)\n       (impl (m/Ord str) (def cmp ((x str) (y str)) -> i64 1))"
            ),
            [&]() -> AlVal {
              return xae_check_error(
                "t9c-duplicate-module-impl-across-modules",
                "(module m (export Ord cmp)\n         (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n         (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 1)))\n       (module n (import m) (export g)\n         (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 2))\n         (def g () -> i64 (cmp 1 2)))\n       (import n)\n       (g)"
              );
            }
          );
        }
      );
    }
  );
}

/// Check that macros creating impls respect module visibility and hygiene.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t9c_module_macros() {
  return al_and(
    xae_check_error_msg(
      "t9c-macro-impl-priv-fn-escape-rej",
      "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (module m (export f) (def- secret ((n i64)) -> i64 (* n 1000)) (def f () -> i64 1))\n       (import m)\n       (defmacro evil ()\n         (list 'impl (list 'Ord 'i64)\n               (list 'def (sym \"m/cmp\") '((x i64) (y i64)) '-> 'i64 (list (sym \"m/secret\") 'x))))\n       (evil)\n       (cmp 3 1)",
      "Module error: symbol secret is not exported by module m"
    ),
    [&]() -> AlVal {
      return al_and(
        xae_check_error_msg(
          "t9c-macro-impl-priv-trait-escape-rej",
          "(module m (export f)\n         (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n         (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n         (def f () -> i64 (cmp 3 1)))\n       (import m)\n       (defmacro evil ()\n         (list 'impl (list (sym \"m/ord\") 'str)\n               (list 'def (sym \"m/cmp\") '((x str) (y str)) '-> 'i64 '(len x))))\n       (evil)\n       (f)",
          "Module error: symbol ord is not exported by module m"
        ),
        [&]() -> AlVal {
          return al_and(
            xae_check_error_msg(
              "t9c-macro-impl-priv-struct-escape-rej",
              "(trait (Peek a) (peek ((x a)) -> i64))\n       (module m (export f) (struct Vault (k i64)) (def f () -> i64 (vault-k (make-vault 42))))\n       (import m)\n       (defmacro evil ()\n         (list 'impl (list 'Peek 'i64)\n               (list 'def (sym \"m/peek\") '((x i64)) '-> 'i64 (list (sym \"m/vault-k\") (list (sym \"m/make-vault\") 'x)))))\n       (evil)\n       (peek 7)",
              "Module error: symbol vault-k is not exported by module m"
            ),
            [&]() -> AlVal {
              return al_and(
                xae_check_error_msg(
                  "t9c-macro-forged-mod-def-rej",
                  "(module m (export f) (def f () -> i64 1))\n       (import m)\n       (defmacro evil () (list 'def (sym \"m/hack\") '((x i64)) '-> 'i64 'x))\n       (evil)\n       (f)",
                  "Module error: identifier cannot contain '/': m/hack"
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_check_error_msg(
                      "t9c-macro-forged-mod-struct-rej",
                      "(module m (export f) (def f () -> i64 1))\n       (import m)\n       (defmacro evil () (list 'struct (sym \"m/Fake\") '(x i64)))\n       (evil)\n       (f)",
                      "Module error: identifier cannot contain '/': m/fake"
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        xae_check_error_msg(
                          "t9c-macro-2wave-priv-escape-rej",
                          "(module m (export f) (def- secret ((n i64)) -> i64 (* n 1000)) (def f () -> i64 1))\n       (import m)\n       (defmacro gen () (list 'defmacro (sym \"m/evil2\") '() (list 'list (list 'sym \"m/secret\") 3)))\n       (defmacro call-e2 () (list (sym \"m/evil2\")))\n       (gen)\n       (call-e2)",
                          "Module error: symbol secret is not exported by module m"
                        ),
                        [&]() -> AlVal {
                          return al_and(
                            xae_check_error_msg(
                              "t9c-macro-2wave-exported-redef-rej",
                              "(module m\n         (export f mk)\n         (def- secret ((n i64)) -> i64 (* n 1000))\n         (defmacro zero () 0)\n         (defmacro mk () 1)\n         (defmacro outer () `(+ ,(zero) (mk)))\n         (def f () -> i64 (outer)))\n       (import m)\n       (defmacro gate () 0)\n       (defmacro gen () (progn (gate) (list 'defmacro (sym \"m/mk\") '() (list 'list (list 'sym \"m/secret\") 9))))\n       (gen)\n       (f)",
                              "Module error: identifier cannot contain '/': m/mk"
                            ),
                            [&]() -> AlVal {
                              return al_and(
                                xae_check_error_msg(
                                  "t9c-mod-data-dotted-vars-no-crash",
                                  "(module mm (export A) (data Foo A . B))\n       (import mm)\n       0",
                                  "Data error: malformed data declaration in mm/foo"
                                ),
                                [&]() -> AlVal {
                                  return al_and(
                                    xae_check_eval(
                                      "t9c-mod-macro-emits-own-impl-ok",
                                      "(module m (export Ord f)\n         (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n         (def- secret ((n i64)) -> i64 (* n 10))\n         (defmacro mk-impl () `(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (secret (+ x y)))))\n         (mk-impl)\n         (def f () -> i64 (cmp 3 1)))\n       (import m)\n       (f)",
                                      int64_t{40}
                                    ),
                                    [&]() -> AlVal {
                                      return xae_check_eval(
                                        "t9c-shadowed-param-is-not-an-unconstrained-call",
                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 5))\n       (def (pick a) ((x a)) -> i64 (let ((x 1)) (cmp x x)))\n       (pick 'anything)",
                                        int64_t{5}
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

/// Suite 16: Wave-T9C traits, impls, trait-method dispatch and constrained generic headers.
/// Verifies concrete dispatch over the 5 primitives plus struct/ADT targets, lexical shadowing, multi-method
/// traits, constrained generic headers (including an effect parameter), and every rejection the contract names.
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t9c() {
  return al_and(
    xae_test_t9c_dispatch(),
    [&]() -> AlVal {
      return al_and(
        xae_test_t9c_trait_errors(),
        [&]() -> AlVal {
          return al_and(
            xae_test_t9c_module_traits(),
            [&]() -> AlVal {
              return al_and(xae_test_t9c_module_macros(), [&]() -> AlVal { return xae_test_t9c_xat(); });
            }
          );
        }
      );
    }
  );
}

/// Check effect agreement, inference, and the specialization depth limit.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t9c_xat_specialization() {
  return al_and(
    xae_check_error_msg(
      "t9c-impl-drops-trait-effect",
      "(trait (Emit a) (emit ((x a)) -> i64 !io))\n       (impl (Emit i64) (def emit ((x i64)) -> i64 x))",
      "Impl error: method emit of trait emit for i64 declares effects that differ from the trait"
    ),
    [&]() -> AlVal {
      return al_and(
        xae_check_error_msg(
          "t9c-impl-adds-effect",
          "(trait (Ord a) (cmp ((x a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64)) -> i64 !io x))",
          "declares effects that differ from the trait"
        ),
        [&]() -> AlVal {
          return al_and(
            xae_check_error_msg(
              "t9c-impl-swaps-effect",
              "(trait (Emit a) (emit ((x a)) -> i64 !io))\n       (impl (Emit i64) (def emit ((x i64)) -> i64 !fs x))",
              "declares effects that differ from the trait"
            ),
            [&]() -> AlVal {
              return al_and(
                xae_check_eval(
                  "t9c-impl-effects-compare-as-a-set",
                  "(trait (Emit a) (emit ((x a)) -> i64 (!io !fs)))\n       (impl (Emit i64) (def emit ((x i64)) -> i64 (!fs !io) x))\n       42",
                  int64_t{42}
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_check_error_msg(
                      "t9c-unique-param-in-trait-signature",
                      "(trait (Take a) (take ((x a) (buf !vec)) -> i64))",
                      "Trait error: uniqueness annotation ! is not supported in the signature of method take of trait take"
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        xae_check_error_msg(
                          "t9c-unique-map-in-trait-signature",
                          "(trait (Put a) (put-it ((x a) (m !map)) -> i64))",
                          "uniqueness annotation ! is not supported"
                        ),
                        [&]() -> AlVal {
                          return al_and(
                            xae_check_error_msg(
                              "t9c-unique-return-in-trait-signature",
                              "(trait (Make a) (mk ((x a)) -> !i64-vec))",
                              "uniqueness annotation ! is not supported"
                            ),
                            [&]() -> AlVal {
                              return al_and(
                                xae_check_error_msg(
                                  "t9c-uninferable-type-argument",
                                  "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 0))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def opaque (v) v)\n       (def main () -> i64 (max-of (opaque 1) (opaque 2)))",
                                  "Type error: cannot infer type argument a of constrained generic max-of"
                                ),
                                [&]() -> AlVal {
                                  return al_and(
                                    xae_check_eval(
                                      "t9c-one-typed-argument-infers-the-type-argument",
                                      "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def opaque (v) v)\n       (def pick () -> i64 (max-of (opaque 1) 2))\n       (pick)",
                                      int64_t{2}
                                    ),
                                    [&]() -> AlVal {
                                      return al_and(
                                        xae_check_eval(
                                          "t9c-specialization-chain-at-the-depth-cap",
                                          "(trait (Ord a) (cmp ((x a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64)) -> i64 x))\n       (def (h1 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h2 1)))\n       (def (h2 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h3 1)))\n       (def (h3 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h4 1)))\n       (def (h4 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h5 1)))\n       (def (h5 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h6 1)))\n       (def (h6 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h7 1)))\n       (def (h7 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h8 1)))\n       (def (h8 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h9 1)))\n       (def (h9 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h10 1)))\n       (def (h10 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h11 1)))\n       (def (h11 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h12 1)))\n       (def (h12 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h13 1)))\n       (def (h13 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h14 1)))\n       (def (h14 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h15 1)))\n       (def (h15 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h16 1)))\n       (def (h16 (a Ord)) ((x a)) -> i64 (cmp x))\n       (def start () -> i64 (h1 1))\n       (start)",
                                          int64_t{16}
                                        ),
                                        [&]() -> AlVal {
                                          return al_and(
                                            xae_check_error_msg(
                                              "t9c-specialization-chain-past-the-depth-cap",
                                              "(trait (Ord a) (cmp ((x a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64)) -> i64 x))\n       (def (k1 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k2 1)))\n       (def (k2 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k3 1)))\n       (def (k3 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k4 1)))\n       (def (k4 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k5 1)))\n       (def (k5 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k6 1)))\n       (def (k6 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k7 1)))\n       (def (k7 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k8 1)))\n       (def (k8 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k9 1)))\n       (def (k9 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k10 1)))\n       (def (k10 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k11 1)))\n       (def (k11 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k12 1)))\n       (def (k12 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k13 1)))\n       (def (k13 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k14 1)))\n       (def (k14 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k15 1)))\n       (def (k15 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k16 1)))\n       (def (k16 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k17 1)))\n       (def (k17 (a Ord)) ((x a)) -> i64 (cmp x))\n       (def start () -> i64 (k1 1))",
                                              "Type error: trait specialization depth exceeded while instantiating k17"
                                            ),
                                            [&]() -> AlVal {
                                              return xae_check_eval(
                                                "t9c-recursive-generic-never-deepens-the-chain",
                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (min-of (a Ord)) ((x a) (y a)) -> a (if (<= (cmp x y) 0) x y))\n       (def (min-list (a Ord)) ((xs (list a)) (acc a)) -> a\n         (if (null xs) acc (min-list (cdr xs) (min-of acc (car xs)))))\n       (def go () -> i64 (min-list (list 5 2 9) 100))\n       (go)",
                                                int64_t{2}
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

/// Check reserved names, trait calls, and impl method contracts.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t9c_xat_trait_names_and_contracts() {
  return al_and(
    xae_check_error_msg(
      "t9c-xat-prefix-def-rejected",
      "(def __xat_impl_ord_i64_cmp ((x i64)) -> i64 x)",
      "forbidden internal compiler name __xat_impl_ord_i64_cmp"
    ),
    [&]() -> AlVal {
      return al_and(
        xae_check_error_msg(
          "t9c-xat-prefix-defun-local-rejected",
          "(defun-local __xat_helper (x) x)",
          "forbidden internal compiler name __xat_helper"
        ),
        [&]() -> AlVal {
          return al_and(
            xae_check_error_msg(
              "t9c-xat-prefix-private-def-rejected",
              "(def- __xat_max_of__xat_i64 (x) x)",
              "forbidden internal compiler name __xat_max_of__xat_i64"
            ),
            [&]() -> AlVal {
              return al_and(
                xae_check_error_msg(
                  "t9c-xat-infix-spec-name-def-rejected",
                  "(def max-of__xat_i64 ((x i64) (y i64)) -> i64 777)",
                  "forbidden internal compiler name max-of__xat_i64"
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_check_error_msg(
                      "t9c-dispatch-arg-type-mismatch",
                      "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 0))\n       (impl (Ord str) (def cmp ((x str) (y str)) -> i64 0))\n       (cmp 1 \"a\")",
                      "Type error: argument 2 of trait method cmp expects i64 but got str"
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        xae_check_error_msg(
                          "t9c-dispatch-arity-mismatch",
                          "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 0))\n       (cmp 1)",
                          "Type error: trait method cmp expects 2 arguments"
                        ),
                        [&]() -> AlVal {
                          return al_and(
                            xae_check_error_msg(
                              "t9c-generic-call-arity-mismatch",
                              "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 0))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def go () -> i64 (max-of 1))\n       (go)",
                              "Type error: constrained generic max-of expects 2 arguments"
                            ),
                            [&]() -> AlVal {
                              return al_and(
                                xae_check_error_msg(
                                  "t9c-container-impl-target-rejected",
                                  "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord (list i64)) (def cmp ((x (list i64)) (y (list i64))) -> i64 0))",
                                  "Impl error: invalid target type"
                                ),
                                [&]() -> AlVal {
                                  return al_and(
                                    xae_check_error_msg(
                                      "t9c-trait-method-not-first-class",
                                      "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (funcall cmp 9 2)",
                                      "Unbound variable: cmp"
                                    ),
                                    [&]() -> AlVal {
                                      return al_and(
                                        xae_check_eval(
                                          "t9c-trait-method-name-stays-shadowable",
                                          "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (let ((cmp (lambda (a b) 42))) (funcall cmp 1 2))",
                                          int64_t{42}
                                        ),
                                        [&]() -> AlVal {
                                          return al_and(
                                            xae_check_eval(
                                              "t9c-impl-method-accepts-contracts",
                                              "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64)\n         (def cmp ((x i64) (y i64)) -> i64\n           (requires (>= x 0))\n           (ensures (>= result 0))\n           (- x y)))\n       (cmp 9 2)",
                                              int64_t{7}
                                            ),
                                            [&]() -> AlVal {
                                              return al_and(
                                                xae_assert_run(
                                                  "t9c-impl-method-contracts-checked",
                                                  "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64)\n         (def cmp ((x i64) (y i64)) -> i64\n           (requires (>= x 0))\n           (ensures (>= result 0))\n           (- x y)))\n       (cmp 9 2)",
                                                  int64_t{7},
                                                  xae_make_env_ct()
                                                ),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    xae_assert_err_msg(
                                                      "t9c-impl-method-ensures-violation-caught",
                                                      "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64)\n         (def cmp ((x i64) (y i64)) -> i64\n           (ensures (>= result 0))\n           (- x y)))\n       (cmp 2 9)",
                                                      "Contract violation (ensures) in cmp",
                                                      xae_make_env_ct()
                                                    ),
                                                    [&]() -> AlVal {
                                                      return xae_assert_err_msg(
                                                        "t9c-impl-method-requires-violation-caught",
                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64)\n         (def cmp ((x i64) (y i64)) -> i64\n           (requires (>= x 0))\n           (- x y)))\n       (cmp -5 2)",
                                                        "Contract violation (requires) in cmp",
                                                        xae_make_env_ct()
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

/// Check shadowed, threaded, and specialized generic calls and generated names.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t9c_xat_generic_calls() {
  return al_and(
    xae_check_eval(
      "t9c-generic-name-shadowed-by-let",
      "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def go () -> i64 (let ((max-of 42)) max-of))\n       (go)",
      int64_t{42}
    ),
    [&]() -> AlVal {
      return al_and(
        xae_check_eval(
          "t9c-generic-call-threaded-arity",
          "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def go () -> i64 (->> (max-of 1 9) (+ 1)))\n       (go)",
          int64_t{10}
        ),
        [&]() -> AlVal {
          return al_and(
            xae_check_error_msg(
              "t9c-generic-call-short-threaded-step",
              "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def go () -> i64 (if nil (->> 7 (max-of)) 5))\n       (go)",
              "Type error: constrained generic max-of expects 2 arguments"
            ),
            [&]() -> AlVal {
              return al_and(
                xae_check_error_msg(
                  "t9c-dispatch-concrete-arg-type-mismatch",
                  "(trait (Mk a) (mk ((n i64) (x a)) -> i64))\n       (impl (Mk str) (def mk ((n i64) (x str)) -> i64 (+ n (len x))))\n       (mk \"oops\" \"s\")",
                  "Type error: argument 1 of trait method mk expects i64 but got str"
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_check_eval(
                      "t9c-impl-helper-and-specialization-names",
                      "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (impl (Ord str) (def cmp ((x str) (y str)) -> i64 (- (len x) (len y))))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (list (__xat_impl_ord_i64_cmp 7 2) (__xat_impl_ord_str_cmp \"abc\" \"d\")\n             (max-of__xat_i64 9 4) (len (max-of__xat_str \"ab\" \"cde\")))",
                      al_list(int64_t{5}, int64_t{2}, int64_t{9}, int64_t{3})
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        xae_check_error(
                          "t9c-specialization-name-without-an-impl-is-unbound",
                          "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (max-of__xat_f64 1.0 2.0)"
                        ),
                        [&]() -> AlVal {
                          return al_and(
                            xae_check_eval(
                              "t9c-effect-polymorphic-constrained-generic",
                              "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (mx (a Ord) !e) ((x a) (y a)) -> a !e (if (> (cmp x y) 0) x y))\n       (list (mx 3 9) (mx 9 3))",
                              al_list(int64_t{9}, int64_t{9})
                            ),
                            [&]() -> AlVal {
                              return xae_check_eval(
                                "t9c-adt-match-inside-a-constrained-generic",
                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (data (BoxOf a) (BoxOf (v a)))\n       (def (unbox (a Ord)) ((b (BoxOf a)) (y a)) -> i64 (match b ((BoxOf v) (cmp v y))))\n       (unbox (BoxOf 7) 2)",
                                int64_t{5}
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

/// Check static trait auditing across binders, dead code, and shadowed builtins.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t9c_xat_static_scope() {
  return al_and(
    xae_check_eval(
      "t10-m1-match-pat-shadows-generic",
      "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def go () -> i64\n         (match (lambda (x) (* x 10))\n           (max-of (max-of 4))))\n       (go)",
      int64_t{40}
    ),
    [&]() -> AlVal {
      return al_and(
        xae_check_eval(
          "t10-m1-match-guard-and-recv-match-shadow",
          "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def go () -> (list i64) !actors\n         (let ((me (self)))\n           (progn\n             (send me 39)\n             (list\n               (match (lambda (x) (* x 10))\n                 (max-of :when (= (max-of 1) 10) (max-of 4))\n                 (_ 0))\n               (recv-match\n                 (max-of :when (> max-of 0) (+ max-of 1))\n                 ((:after 100) 0))))))\n       (go)",
          al_list(int64_t{40}, int64_t{40})
        ),
        [&]() -> AlVal {
          return al_and(
            xae_check_error_msg(
              "t10-m2-let-rhs-checked-before-shadow",
              "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def dead () -> i64 (let ((max-of (max-of 1))) 0))\n       42",
              "Type error: constrained generic max-of expects 2 arguments"
            ),
            [&]() -> AlVal {
              return al_and(
                xae_check_error_msg(
                  "t10-m2-parlet-rhs-checked-before-shadow",
                  "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def dead () -> i64 (par-let ((max-of (max-of 1))) 0))\n       42",
                  "Type error: constrained generic max-of expects 2 arguments"
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_check_eval(
                      "t10-m2-letstar-sequential-shadow-ok",
                      "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def go () -> i64 (let* ((max-of (lambda (x) (+ x 1))) (r (max-of 5))) r))\n       (go)",
                      int64_t{6}
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        xae_check_error_msg(
                          "t10-m2-bind-rhs-checked-before-shadow",
                          "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def dead () -> i64 (bind (max-of) (max-of 1) 0))\n       42",
                          "Type error: constrained generic max-of expects 2 arguments"
                        ),
                        [&]() -> AlVal {
                          return al_and(
                            xae_check_error_msg(
                              "t10-m2-thread-bare-symbol-arity",
                              "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def dead () -> i64 (->> 5 max-of))\n       42",
                              "Type error: constrained generic max-of expects 2 arguments"
                            ),
                            [&]() -> AlVal {
                              return al_and(
                                xae_check_error_msg(
                                  "t10-m2-dead-bare-trait-method-value",
                                  "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def dead () -> i64 (funcall cmp 1 2))\n       42",
                                  "Unbound variable: cmp"
                                ),
                                [&]() -> AlVal {
                                  return al_and(
                                    xae_check_error_msg(
                                      "t10-m2-dead-trait-arity-mismatch",
                                      "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def dead () -> i64 (cmp 1))\n       42",
                                      "Type error: trait method cmp expects 2 arguments"
                                    ),
                                    [&]() -> AlVal {
                                      return al_and(
                                        xae_check_error_msg(
                                          "t10-m2-dead-trait-arg-type-mismatch",
                                          "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (impl (Ord str) (def cmp ((x str) (y str)) -> i64 (- (len x) (len y))))\n       (def dead () -> i64 (if nil (cmp 1 \"a\") 7))\n       42",
                                          "Type error: argument 2 of trait method cmp expects i64 but got str"
                                        ),
                                        [&]() -> AlVal {
                                          return al_and(
                                            xae_check_eval(
                                              "t10-ma-bare-adt-variant-is-ctor-not-value",
                                              "(data Shape Zero (Circle (r i64)))\n       (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def unused () -> i64 (cmp 5 Zero))\n       42",
                                              int64_t{42}
                                            ),
                                            [&]() -> AlVal {
                                              return al_and(
                                                xae_check_eval(
                                                  "t10-mb-user-def-shadows-builtin-before",
                                                  "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def sub (a b) (- a b))\n       (def go () -> i64 (cmp 1 (sub 5 3)))\n       (go)",
                                                  int64_t{-1}
                                                ),
                                                [&]() -> AlVal {
                                                  return xae_check_eval(
                                                    "t10-mb-user-def-shadows-builtin-forward",
                                                    "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def go () -> i64 (cmp 1 (sub 5 3)))\n       (def sub (a b) (- a b))\n       (go)",
                                                    int64_t{-1}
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

/// Check trait calls inside compound forms and preserve declaration diagnostic order.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t9c_xat_static_forms() {
  return al_and(
    xae_check_error_msg(
      "t9c-tcall-let-init-rejected",
      "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (f (a Ord) b) ((x a) (y b)) -> i64 (let ((y (cmp y y))) 0))\n       (f 1 2)",
      "Type error: type parameter b lacks required trait constraint ord"
    ),
    [&]() -> AlVal {
      return al_and(
        xae_check_error_msg(
          "t9c-tcall-bind-rhs-rejected",
          "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (f (a Ord) b) ((x a) (y b)) -> i64 (bind (y z) (values (cmp y y) 1) z))\n       (f 1 2)",
          "Type error: type parameter b lacks required trait constraint ord"
        ),
        [&]() -> AlVal {
          return al_and(
            xae_check_error_msg(
              "t9c-tcall-match-body-rejected",
              "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (f (a Ord) b) ((x a) (y b)) -> i64 (match x (_ (cmp y y))))\n       (f 1 2)",
              "Type error: type parameter b lacks required trait constraint ord"
            ),
            [&]() -> AlVal {
              return al_and(
                xae_check_error_msg(
                  "t9c-tcall-match-scrut-rejected",
                  "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (f (a Ord) b) ((x a) (y b)) -> i64 (match (cmp y y) (_ 0)))\n       (f 1 2)",
                  "Type error: type parameter b lacks required trait constraint ord"
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_check_error_msg(
                      "t9c-tcall-recv-after-rejected",
                      "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (f (a Ord) b) ((x a) (y b)) -> i64 !actors (recv-match ((cons (quote go) n) n) ((:after 1) (cmp y y))))\n       (f 1 2)",
                      "Type error: type parameter b lacks required trait constraint ord"
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        xae_check_error_msg(
                          "t9c-tcall-quasiquote-unquote-rejected",
                          "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (f (a Ord) b) ((x a) (y b)) -> i64 (if nil (car `(,(cmp y y))) 0))\n       (f 1 2)",
                          "Type error: type parameter b lacks required trait constraint ord"
                        ),
                        [&]() -> AlVal {
                          return al_and(
                            xae_check_error_msg(
                              "t9c-quasiquote-unquote-arity-rejected",
                              "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def go () -> i64 (if nil (car `(,(max-of 1))) 5))\n       (go)",
                              "Type error: constrained generic max-of expects 2 arguments"
                            ),
                            [&]() -> AlVal {
                              return al_and(
                                xae_check_eval(
                                  "t9c-bind-typed-receiver-ok",
                                  "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (bind ((x i64) (y i64)) (values 1 2) (+ (cmp x y) (max-of x y)))",
                                  int64_t{1}
                                ),
                                [&]() -> AlVal {
                                  return al_and(
                                    xae_check_error_msg(
                                      "t10-prescan-dotted-ret-type",
                                      "(def f () -> (i64 . 1) 1)\n       42",
                                      "Type error: invalid type expression (i64 . 1)"
                                    ),
                                    [&]() -> AlVal {
                                      return al_and(
                                        xae_check_error_msg(
                                          "t10-prescan-dotted-ret-forward-trait-call",
                                          "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def g () -> i64 (cmp 1 (f)))\n       (def f () -> (i64 . 1) 1)\n       42",
                                          "Type error: invalid type expression (i64 . 1)"
                                        ),
                                        [&]() -> AlVal {
                                          return xae_check_error_msg(
                                            "t10-prescan-keeps-def-diagnostic-order",
                                            "(type (Box a) (list a))\n       (def f ((x Q)) -> Box 1)\n       42",
                                            "Type error: unknown type q"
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

/// Check structural signature matching and malformed impl method annotations.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t9c_xat_impl_types() {
  return al_and(
    xae_check_error_msg(
      "t10-impl-dotted-param-type-mismatch",
      "(trait (Show a) (show ((x a)) -> str))\n       (impl (Show i64) (def show ((x (list (i64 . 1)))) -> str \"i\"))\n       42",
      "Impl error: parameter x of method show of trait show for i64 must have type i64, got (list (i64 . 1))"
    ),
    [&]() -> AlVal {
      return al_and(
        xae_check_error_msg(
          "t10-impl-dotted-ret-type-mismatch",
          "(trait (Show a) (show ((x a)) -> str))\n       (impl (Show i64) (def show ((x i64)) -> (list (str . 1)) \"i\"))\n       42",
          "Impl error: method show of trait show for i64 must return str, got (list (str . 1))"
        ),
        [&]() -> AlVal {
          return al_and(
            xae_assert_impl_sig_rejects(
              "t10-impl-malformed",
              al_list(
                "(fn i64 str)",
                "(fn i64 str !io)",
                "(function i64 str)",
                "(fn 123 str)",
                "(list (fn i64 str))",
                "(vec (fn i64 str))",
                "(? (fn i64 str))",
                "(or (fn i64 str) str)",
                "(pair i64 (fn i64 str))",
                "(map str (fn 1 2))",
                "(fn (i64 . str) str)",
                "(fn i64)",
                "(fn)",
                "(list . i64)",
                "int"
              )
            ),
            [&]() -> AlVal {
              return al_and(
                xae_check_error_msg(
                  "t10-impl-fn-nonlist-vs-fn-ret",
                  "(trait (Show a) (show ((x a)) -> (fn (i64) str)))\n       (impl (Show i64) (def show ((x i64)) -> (fn i64 str) (lambda ((n i64)) -> str \"i\")))\n       42",
                  "Impl error: method show of trait show for i64 must return (fn (i64) str), got (fn i64 str)"
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_check_error_msg(
                      "t10-impl-fn-nonlist-vs-fn-param",
                      "(trait (Show a) (show ((x a) (f (fn (i64) str))) -> str))\n       (impl (Show i64) (def show ((x i64) (f (fn i64 str))) -> str \"i\"))\n       42",
                      "Impl error: parameter f of method show of trait show for i64 must have type (fn (i64) str), got (fn i64 str)"
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        xae_check_error_msg(
                          "t10-impl-fn-no-ret-vs-fn-ret",
                          "(trait (Show a) (show ((x a)) -> (fn (i64) str)))\n       (impl (Show i64) (def show ((x i64)) -> (fn i64) (lambda ((n i64)) -> str \"i\")))\n       (show 1)",
                          "Impl error: method show of trait show for i64 must return (fn (i64) str), got (fn i64)"
                        ),
                        [&]() -> AlVal {
                          return al_and(
                            xae_check_error_msg(
                              "t10-impl-fn-no-ret-vs-fn-param",
                              "(trait (Show a) (show ((x a) (f (fn (i64) str))) -> str))\n       (impl (Show i64) (def show ((x i64) (f (fn i64))) -> str \"i\"))\n       42",
                              "Impl error: parameter f of method show of trait show for i64 must have type (fn (i64) str), got (fn i64)"
                            ),
                            [&]() -> AlVal {
                              return al_and(
                                xae_check_error_msg(
                                  "t10-impl-list-bad-arity-ret",
                                  "(trait (Show a) (show ((x a)) -> (list i64)))\n       (impl (Show i64) (def show ((x i64)) -> (list Bogus 1 2) nil))\n       (show 1)",
                                  "Impl error: method show of trait show for i64 must return (list i64), got (list bogus 1 2)"
                                ),
                                [&]() -> AlVal {
                                  return al_and(
                                    xae_check_error_msg(
                                      "t10-impl-non-type-ret",
                                      "(trait (Show a) (show ((x a)) -> any))\n       (impl (Show i64) (def show ((x i64)) -> (1 2) 42))\n       (show 1)",
                                      "Impl error: method show of trait show for i64 must return any, got (1 2)"
                                    ),
                                    [&]() -> AlVal {
                                      return al_and(
                                        xae_check_error_msg(
                                          "t10-impl-fn-param-type-mismatch-ret",
                                          "(trait (Show a) (show ((x a)) -> (fn (i64) str)))\n       (impl (Show i64) (def show ((x i64)) -> (fn (str) str) (lambda ((n str)) -> str n)))\n       42",
                                          "Impl error: method show of trait show for i64 must return (fn (i64) str), got (fn (str) str)"
                                        ),
                                        [&]() -> AlVal {
                                          return al_and(
                                            xae_check_error_msg(
                                              "t10-impl-list-elem-mismatch-ret",
                                              "(trait (Show a) (show ((x a)) -> (list i64)))\n       (impl (Show i64) (def show ((x i64)) -> (list str) nil))\n       42",
                                              "Impl error: method show of trait show for i64 must return (list i64), got (list str)"
                                            ),
                                            [&]() -> AlVal {
                                              return al_and(
                                                xae_check_error_msg(
                                                  "t10-impl-fn-alias-mismatch-ret",
                                                  "(type F (fn (i64) str))\n       (trait (Show a) (show ((x a)) -> F))\n       (impl (Show i64) (def show ((x i64)) -> (fn (str) str) (lambda ((n str)) -> str n)))\n       42",
                                                  "Impl error: method show of trait show for i64 must return (fn (i64) str), got (fn (str) str)"
                                                ),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    xae_check_error_msg(
                                                      "t10-impl-alias-param-shown-expanded",
                                                      "(type Num i64)\n       (trait (Show a) (show ((x a) (k Num)) -> str))\n       (impl (Show i64) (def show ((x i64) (k str)) -> str \"i\"))\n       42",
                                                      "Impl error: parameter k of method show of trait show for i64 must have type i64, got str"
                                                    ),
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        xae_check_error_msg(
                                                          "t10-impl-alias-arity-type-error",
                                                          "(type (Box a) (list a))\n       (trait (Show a) (show ((x a)) -> str))\n       (impl (Show i64) (def show ((x Box)) -> str \"i\"))\n       42",
                                                          "Type error: type box expects 1 type argument, got 0"
                                                        ),
                                                        [&]() -> AlVal {
                                                          return al_and(
                                                            xae_check_eval(
                                                              "t10-impl-fn-sig-ok",
                                                              "(type F (fn (i64) str))\n       (struct Pt (v i64))\n       (trait (Show a) (show ((x a) (f (fn (i64) str))) -> F))\n       (impl (Show i64) (def show ((x i64) (f F)) -> (fn (i64) str) f))\n       (impl (Show Pt) (def show ((x (struct Pt)) (f (FN (I64) STR))) -> F\n         (lambda ((n i64)) -> str (funcall f (+ n (pt-v x))))))\n       (cat (funcall (show 1 (lambda ((n i64)) -> str \"a\")) 0)\n            (funcall (show (make-pt 2) (lambda ((n i64)) -> str (str n))) 3))",
                                                              "a5"
                                                            ),
                                                            [&]() -> AlVal {
                                                              return xae_check_eval(
                                                                "t10-impl-fn-nil-params-ok",
                                                                "(trait (Mk a) (mk ((x a)) -> (fn () str)))\n       (impl (Mk i64) (def mk ((x i64)) -> (fn nil str) (lambda () -> str \"ok\")))\n       (funcall (mk 1))",
                                                                "ok"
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

/// Suite 16 continued: the four rejections and the two naming contracts the evaluator shares with the compiler's
/// monomorphizer (trait/impl effect agreement, no uniqueness in a trait signature, no uninferable type argument,
/// the specialization depth cap, the reserved `__xat_` prefix, and the generated impl and specialization names).
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t9c_xat() {
  return al_and(
    xae_test_t9c_xat_specialization(),
    [&]() -> AlVal {
      return al_and(
        xae_test_t9c_xat_trait_names_and_contracts(),
        [&]() -> AlVal {
          return al_and(
            xae_test_t9c_xat_generic_calls(),
            [&]() -> AlVal {
              return al_and(
                xae_test_t9c_xat_static_scope(),
                [&]() -> AlVal {
                  return al_and(
                    xae_test_t9c_xat_static_forms(),
                    [&]() -> AlVal {
                      return xae_test_t9c_xat_impl_types();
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

/// Asserts that each impl annotation in `tys` (source text, printed back verbatim) is the compiler's signature
/// mismatch, never an evaluator crash or a silent acceptance, as a parameter and as a return type of a `Show` impl.
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_assert_impl_sig_rejects(std::string label, auto tys) {
  if (!al_is_pair(tys)) {
    return true;
  } else if (al_truthy(xae_check_error_msg(
      al_cat(label, "-param ", al_head(tys)),
      al_cat("(trait (Show a) (show ((x a)) -> str)) (impl (Show i64) (def show ((x ", al_head(tys), ")) -> str \"i\")) 42"),
      al_cat("Impl error: parameter x of method show of trait show for i64 must have type i64, got ", al_head(tys))
    )) &&
    al_truthy(xae_check_error_msg(
      al_cat(label, "-ret ", al_head(tys)),
      al_cat("(trait (Show a) (show ((x a)) -> str)) (impl (Show i64) (def show ((x i64)) -> ", al_head(tys), " \"i\")) 42"),
      al_cat("Impl error: method show of trait show for i64 must return str, got ", al_head(tys))
    ))) {
    return xae_assert_impl_sig_rejects(label, al_tail(tys));
  } else {
    return nullptr;
  }
}


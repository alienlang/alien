// [Alien pure view (cpp) | 95 fns, 0 structs | 61 effectful]
// effects: sys-exec=23, spawn=11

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
template <typename K, typename C> inline AlVal al_assoc(const K&, const C&) { return nullptr; }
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
[[noreturn]] inline AlVal al_big_int(const char* s) { throw std::overflow_error(std::string("Alien integer literal ") + s + " exceeds the C++20 view's 64-bit range"); }
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline std::string al_format_sexp(const AlVal&) { return {}; }
template <typename C> inline std::string al_string_join(const C& xs, const std::string& sep) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; bool first = true;
    for (const auto& s : xs) { if (!first) out += sep; first = false; out += al_str(s); }
    return out;
  } else { (void)xs; (void)sep; return {}; }
}
inline int64_t al_string_find(const std::string& s, const std::string& pat, int64_t start) {
  if (start < 0 || static_cast<std::size_t>(start) > s.size()) return -1;
  const auto pos = s.find(pat, static_cast<std::size_t>(start));
  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);
}
inline AlVal al_print(const AlVal&) { return nullptr; }
template <typename C> inline std::string al_bytes_concat(const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; for (const auto& s : xs) out += al_str(s); return out;
  } else { (void)xs; return {}; }
}
inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }
inline int64_t al_bytes_u32_at(const std::string& s, int64_t i) {
  if (i < 0 || static_cast<std::size_t>(i) + 4 > s.size()) return 0;
  const auto k = static_cast<std::size_t>(i);
  return static_cast<int64_t>(static_cast<uint32_t>(static_cast<unsigned char>(s[k])) |
    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 1])) << 8) |
    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 2])) << 16) |
    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 3])) << 24));
}
inline std::string al_bytes_u32(int64_t) { return std::string(4, '\0'); }
inline std::string al_bytes_u64(int64_t) { return std::string(8, '\0'); }
inline AlVal al_parse_lisp(const std::string&) { return {}; }
inline std::string al_read_file(const std::string&) { return {}; }
inline AlVal al_write_file(const std::string&, const std::string&) { return nullptr; }
inline std::vector<AlVal> al_sys_exec(const AlVal&, const std::string&) { return {}; }
inline int64_t al_sys_time_ns() { return 0; }
inline int64_t al_sys_wall_seconds() { return 0; }
inline AlVal al_sys_stat(const std::string&) { return nullptr; }
inline std::vector<std::string> al_sys_argv() { return {}; }
inline int64_t al_sys_mkdir(const std::string&) { return 0; }
inline int64_t al_sys_unlink(const std::string&) { return 0; }
inline AlPid<> al_self() { return 0; }
template <typename... Args> inline AlPid<> al_spawn(Args&&...) { return 0; }
inline AlVal al_send(const AlVal&, const AlVal&) { return nullptr; }

[[nodiscard]] AlVal xat_sec_kat_rep(auto s, auto n);
[[nodiscard]] AlVal xat_sec_kat_run(auto comp, auto eval_bin, auto td);
[[nodiscard]] AlVal xat_sec_net_hs(auto comp, auto bin, auto td);

/// Emit GAS assembly for the direct IR opcode test, assemble/link with `as`/`ld`, run it, and check `ldd`/`objdump`.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xat_run_ir_gas(auto comp, auto args_s, auto s_p, auto o_p, auto gas_bin) {
  return xat_bind_ok(
    ok1(out1, err1),
    xat_exec_check(
      al_list(comp, "--call", "xa-emit-gas", "--args", args_s, "--raw", "--out", s_p),
      "",
      "Phase1 IR xa-emit-gas"
    ),
    xat_bind_ok(
      ok2(out2, err2),
      xat_exec_check(al_list(xat_which("as"), "--64", s_p, "-o", o_p), "", "Phase1 IR as"),
      xat_bind_ok(
        ok3(out3, err3),
        xat_exec_check(al_list(xat_which("ld"), o_p, "-o", gas_bin), "", "Phase1 IR ld"),
        [&]() -> AlVal {
          const auto rg = al_sys_exec(al_list(gas_bin), "");
          if (!((al_head(rg) == int64_t{42}) && al_equal(al_head(al_tail(rg)), "OK:385\n"))) {
            return al_cat("Phase1 IR GAS bad result rc=", al_str(al_head(rg)), " out=", al_head(al_tail(rg)));
          } else {
            return xat_first_err(
              al_list(
                xat_check_ldd_static(gas_bin, "IR GAS"),
                xat_check_objdump_gas(gas_bin, "IR GAS")
              )
            );
          }
        }()
      )
    )
  );
}

/// Run the direct IR opcode suite on both GAS (when available) and direct ELF64 backends, asserting rc=42 and `OK:385`.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xat_run_ir_opcodes(auto comp, auto td) {
  const auto args_s = xat_ir_test_args_str();
  const auto s_p = xat_path_join(td, "ir_op.s");
  const auto o_p = xat_path_join(td, "ir_op.o");
  const auto gas_bin = xat_path_join(td, "ir_op_gas");
  const auto elf_bin = xat_path_join(td, "ir_op_elf");
  return al_or(
    [&]() -> AlVal {
      if (al_truthy(xat_gas_available())) {
        return xat_run_ir_gas(comp, args_s, s_p, o_p, gas_bin);
      } else {
        return xat_skip(
          (al_equal(xat_which("as"), "") ? "as" : "ld"),
          "Phase1 IR GAS backend (as/ld)",
          td
        );
      }
    }(),
    [&]() -> AlVal {
      return xat_bind_ok(
        ok4(out4, err4),
        xat_exec_check(
          al_list(comp, "--call", "xa-emit-elf-packed", "--args", args_s, "--out-elf", elf_bin),
          "",
          "Phase1 IR xa-emit-elf-packed"
        ),
        [&]() -> AlVal {
          const auto re = al_sys_exec(al_list(elf_bin), "");
          if (!((al_head(re) == int64_t{42}) && al_equal(al_head(al_tail(re)), "OK:385\n"))) {
            return al_cat("Phase1 IR ELF64 bad result rc=", al_str(al_head(re)), " out=", al_head(al_tail(re)));
          } else {
            return xat_first_err(
              al_list(
                xat_check_ldd_static(elf_bin, "IR ELF64"),
                xat_check_objdump_elf(elf_bin, "IR ELF64")
              )
            );
          }
        }()
      );
    }
  );
}

/// Return the Phase 1 Lisp workload covering mutual/8-arg/higher-order TCO, closures, BigInt divmod, inlining, builtins, and Cheney GC.
[[nodiscard]] AlVal xat_parity_lisp_src() {
  return al_string_join(al_list(
    "(defun g-pairs () '((alpha . 1) (beta . \"two\") (gamma 3 4)))",
    "(defun sum-to (n acc) (if (<= n 0) acc (sum-to (- n 1) (+ acc n))))",
    "(defun even-p (n) (if (= n 0) t (odd-p (- n 1))))",
    "(defun odd-p (n) (if (= n 0) nil (even-p (- n 1))))",
    "(defun mut-a (n acc) (if (<= n 0) acc (mut-b (- n 1) acc 1)))",
    "(defun mut-b (n acc step) (if (<= n 0) acc (mut-c (- n 1) (+ acc step) step 2)))",
    "(defun mut-c (n acc s1 s2) (if (<= n 0) acc (mut-a (- n 1) (+ acc s2))))",
    "(defun sum8 (a b c d e f g h) (if (<= a 0) (+ b c d e f g h) (sum8 (- a 1) (+ b 1) c d e f g (+ h 2))))",
    "(defun make-acc (start) (let ((x start)) (list (lambda (d) (+ x d)) (lambda () (let ((inner (lambda (k) (+ x k)))) (funcall inner 10))))))",
    "(defun test-closures () (let* ((pair (make-acc 5)) (inc (car pair)) (bump (cadr pair)) (a (funcall inc 3)) (b (funcall bump)) (c (apply inc (list 2)))) (list a b c)))",
    "(defun test-forms () (let ((x 10) (y 20)) (let ((x y) (y x)) (let* ((z (+ x y)) (w (* z 2))) (let ((t 42)) (list x y z w t (cond ((= 1 2) 'no) ((= 2 2) 'yes) (t 'other)) (and 1 2 3) (and 1 nil 3) (or nil nil 99 100) (or nil nil) (progn (+ 100 7) (+ 100 7))))))))",
    "(defun test-rec-catch-loop (i n acc) (if (< i n) (let ((acc1 (cons i acc)) (i1 (+ i 1))) (if (= i1 15) (return-val (list 'early i1 (length acc1))) (test-rec-catch-loop i1 n acc1))) (list 'done i (length acc))))",
    "(defun test-rec-catch (n) (catch-return (test-rec-catch-loop 0 n nil)))",
    "(defun test-divmod () (let ((big1 (+ (* 100000000000000000000 100000000000000000000) 7)) (big2 (+ 100000000000000000000 3)) (m17 -17) (m16 -16) (m1 -1) (p4294 4294967297)) (list (/ m17 5) (mod m17 5) (/ -15 5) (mod -15 5) (/ 17 -5) (mod 17 -5) (/ -17 -5) (mod -17 -5) (/ m17 8) (mod m17 8) (/ m16 8) (mod m16 8) (/ m1 16) (mod m1 16) (/ m1 4294967296) (mod m1 4294967296) (/ p4294 4294967296) (mod p4294 4294967296) (/ m1 1) (mod m1 1) (* 1000000000000000000 1000) (/ big1 16) (mod big1 16) (/ (- big1) 4294967296) (mod (- big1) 4294967296) (/ (- big1) 997) (mod (- big1) 997) (/ big1 big2) (mod big1 big2) (/ (- big1) big2) (mod (- big1) big2) (/ big1 (- big2)) (mod big1 (- big2)) (/ (- big1) (- big2)) (mod (- big1) (- big2)))))",
    "(defun leaf-get3 (r) (nth 3 r))",
    "(defun leaf-cmp3 (a b c) (if (and (< a b) (<= b c)) 'sorted 'unsorted))",
    "(defun leaf-ch (s i) (char-code (string-ref s i)))",
    "(defun test-opt-edges () (let ((xs '(10 20 30 40 50 60 70 80)) (s1 (string-append \"ab\" \"c\")) (s2 (string-append \"ab\" \"d\")) (e0 (substring \"hi\" 1 1))) (list (leaf-get3 xs) (leaf-get3 '(1 2)) (leaf-get3 nil) (leaf-get3 99) (nth 0 xs) (nth 7 xs) (nth 7 '(1 2)) (nth 0 nil) (leaf-cmp3 1 2 3) (leaf-cmp3 3 2 1) (leaf-ch \"Hello\" 0) (leaf-ch \"Hello\" -1) (char-code (string-ref \"XYZ\" 2)) (string-ref \"XYZ\" 0) (string-ref \"XYZ\" -1) (if (equal s1 \"abc\") 1 0) (if (equal s2 \"abc\") 1 0) (if (equal 42 \"abc\") 1 0) (if (equal e0 \"\") 1 0) (if (equal \"x\" \"\") 1 0) (if (equal (string-ref \"abc\" 1) \"b\") 1 0) (if (equal (string-ref \"abc\" 1) \"c\") 1 0) (if (not (null (pairp xs))) 'yes 'no) (list 1 2 3 4 5 6))))",
    "(defun fact-tail (n acc) (if (<= n 1) acc (fact-tail (- n 1) (* acc n))))",
    "(defun test-builtins () (let* ((xs (list 1 2 3 4 5)) (rev (reverse xs)) (app (append '(a b) '(c) '(d e))) (al '((k1 . 10) (\"k2\" . 20) ((1 2) . 30))) (big-ov (+ 1152921504606846975 1)) (demoted (- big-ov 1))) (list (car '(9 8)) (cdr '(9 8)) (cadr '(9 8 7)) (cddr '(9 8 7)) (caar '((5) 6)) (cdar '((5 . 6) 7)) (null nil) (null 0) (not nil) (not t) (pairp '(1)) (symbolp 'foo) (symbolp t) (symbolp nil) (stringp \"hi\") (numberp 42) (numberp (fact-tail 50 1)) (functionp sum-to) (functionp +) (eq 'foo (string-to-symbol \"FOO\")) (eq t (string-to-symbol \"T\")) (equal '((1 \"a\") . 2) (cons (list 1 (string-append \"a\" \"\")) 2)) (length xs) (length \"hello\") (nth 2 xs) (elt xs 3) (elt \"abcd\" 2) rev app (assoc \"k2\" al) (assoc '(1 2) al) (member 3 xs) (string-length \"hello\") (string-ref \"hello\" 1) (substring \"hello world\" 2 7) (string-append \"a\" \"b\" \"c\" \"d\") (string-downcase \"HeLLo!\") (char-code \"A\") (symbol-to-string 'hello) (symbol-to-string nil) (symbol-to-string t) (string-to-number \"-123456789012345678901234567890\") (number-to-string -98765432109876543210987654321) (apply + '(10 20 30 40)) (apply string-append \"x\" '(\"y\" \"z\")) (format-sexp '(a (quote b) \"hi\\n\" (1 . 2))) (= demoted 1152921504606846975) (g-pairs))))",
    "(defun ho-loop (fn n acc) (if (<= n 0) acc (funcall fn fn (- n 1) (+ acc 1))))",
    "(defun test-ho-tco (n) (let ((step (lambda (self k a) (if (<= k 0) a (funcall self self (- k 1) (+ a 2)))))) (ho-loop step n 0)))",
    "(defun inl-val () 100)",
    "(defun inl-add-g (a) (+ a (inl-val)))",
    "(defun inl-in-range (n lo hi) (and (>= n lo) (<= n hi)))",
    "(defun inl-nested (x) (let ((y (* x 3))) (+ (inl-add-g y) 1)))",
    "(defun inl-hygiene (x) (let ((a 999)) (list a (inl-add-g x))))",
    "(defun check-dm-one (n) (list (/ n 1) (mod n 1) (/ n 2) (mod n 2) (/ n 3) (mod n 3) (/ n 5) (mod n 5) (/ n 6) (mod n 6) (/ n 7) (mod n 7) (/ n 10) (mod n 10) (/ n 26) (mod n 26) (/ n 997) (mod n 997) (/ n 1000000007) (mod n 1000000007)))",
    "(defun check-dm-loop (ns acc) (if (null ns) (reverse acc) (check-dm-loop (cdr ns) (cons (check-dm-one (car ns)) acc))))",
    "(defun test-pass2-opt () (let ((a (list 1 2 3)) (b (string-append \"hi\" \"jit\")) (dm (check-dm-loop (list 0 1 -1 3 -3 5 -5 6 -6 7 -7 10 -10 26 -26 997 -997 1000000007 -1000000007 1152921504606846975 -1152921504606846976 1152921504606846976 -1152921504606846977) nil))) (list (if (inl-in-range 20 5 50) (list b a (inl-nested 20) (inl-hygiene 20)) 'oob) (if (inl-in-range 2 5 50) 'in 'out) dm)))",
    "(defun gc-build (n acc) (if (<= n 0) acc (gc-build (- n 1) (cons n acc))))",
    "(defun gc-churn (n) (if (<= n 0) 0 (progn (cons n nil) (gc-churn (- n 1)))))",
    "(defun gc-sum (xs acc) (if (null xs) acc (gc-sum (cdr xs) (+ acc (car xs)))))",
    "(defun gc-torture (live-n junk-n) (let ((live (gc-build live-n nil))) (gc-churn junk-n) (gc-sum live 0)))",
    "(defun run-all-parity () (list (sum-to 10000 0) (even-p 10000) (odd-p 10001) (mut-a 9000 0) (sum8 500 1 2 3 4 5 6 7) (test-closures) (test-forms) (test-rec-catch 50) (test-divmod) (test-opt-edges) (fact-tail 100 1) (test-builtins) (test-ho-tco 5000) (test-pass2-opt)))"
  ), "\n");
}

/// Validate a compiled Phase 1 parity binary: static/objdump checks, 64KB GC stats, 1M/300k/200k TCO runs, and GC torture.
// effects: (!io !fs-ro !fs-rw !exec)
[[nodiscard]] std::tuple<AlVal, AlVal> xat_verify_parity_bin(auto bin, auto label, auto is_gas) {
  const auto e_static = xat_check_ldd_static(bin, label);
  const auto e_dis = al_if(al_truthy(is_gas), [&]() { return xat_check_objdump_gas(bin, label); }, [&]() { return xat_check_objdump_elf(bin, label); });
  if (!al_is_null(e_static)) {
    return std::make_tuple(nullptr, e_static);
  } else if (!al_is_null(e_dis)) {
    return std::make_tuple(nullptr, e_dis);
  } else {
    const auto [ok1, out1, err1] = xat_exec_check(
      al_list(bin, "--gc-size", "65536", "--gc-stats", "--call", "run-all-parity"),
      "",
      al_cat(label, " run-all-parity")
    );
    if (al_is_null(ok1)) {
      return std::make_tuple(nullptr, out1);
    } else {
      const auto par_s = xat_rstrip_nl(out1);
      const auto f100 = "93326215443944152681699238856266700490715968264381621468592963895217599993229915608941463976156518286253697920827223758251185210916864000000000000000000000000";
      const auto tok_err = xat_check_all_tokens(
        par_s,
        al_list(
          "50005000 t t 9000 1528 (8 15 7)",
          "(20 10 30 60 42 yes 3 nil 99 nil 107)",
          "(early 15 15)",
          "99999999999999999997 16 -99999999999999999998 99999999999999999987 -99999999999999999998 -99999999999999999987 99999999999999999997 -16",
          f100,
          "9999",
          "(\"hijit\" (1 2 3) 161 (999 120)) out"
        )
      );
      if (!al_is_null(tok_err)) {
        return std::make_tuple(nullptr, al_cat(label, " parity check: ", tok_err));
      } else if (!(al_truthy(xat_contains(err1, "GC_COLLECTIONS=")))) {
        return std::make_tuple(nullptr, al_cat(label, " missing GC_COLLECTIONS"));
      } else {
        const auto [ok2, out2, err2] = xat_exec_check(
          al_list(bin, "--call", "sum-to", "--args", "(1000000 0)"),
          "",
          al_cat(label, " sum-to 1M")
        );
        if (al_is_null(ok2) || (!(al_equal(xat_trim(out2), "500000500000")))) {
          return std::make_tuple(nullptr, al_cat(label, " sum-to(1M) mismatch: ", out2));
        } else {
          const auto [ok3, out3, err3] = xat_exec_check(
            al_list(bin, "--call", "even-p", "--args", "(1000000)"),
            "",
            al_cat(label, " even-p 1M")
          );
          if (al_is_null(ok3) || (!(al_equal(xat_trim(out3), "t")))) {
            return std::make_tuple(nullptr, al_cat(label, " even-p(1M) mismatch: ", out3));
          } else {
            const auto [ok4, out4, err4] = xat_exec_check(
              al_list(bin, "--call", "mut-a", "--args", "(300000 0)"),
              "",
              al_cat(label, " mut-a 300k")
            );
            if (al_is_null(ok4) || (!(al_equal(xat_trim(out4), "300000")))) {
              return std::make_tuple(nullptr, al_cat(label, " mut-a(300k) mismatch: ", out4));
            } else {
              const auto [ok5, out5, err5] = xat_exec_check(
                al_list(bin, "--call", "test-ho-tco", "--args", "(200000)"),
                "",
                al_cat(label, " ho-tco 200k")
              );
              if (al_is_null(ok5) || (!(al_equal(xat_trim(out5), "399999")))) {
                return std::make_tuple(nullptr, al_cat(label, " ho-tco(200k) mismatch: ", out5));
              } else {
                const auto [ok6, out6, err6] = xat_exec_check(
                  al_list(
                    bin,
                    "--gc-size",
                    "65536",
                    "--gc-stats",
                    "--call",
                    "gc-torture",
                    "--args",
                    "(1000 100000)"
                  ),
                  "",
                  al_cat(label, " gc-torture")
                );
                if (al_is_null(ok6) || (!(al_equal(xat_trim(out6), "500500")))) {
                  return std::make_tuple(nullptr, al_cat(label, " gc-torture mismatch: ", out6));
                } else {
                  const auto gc_n = xat_extract_int_after(err6, "GC_COLLECTIONS=");
                  if (gc_n < int64_t{10}) {
                    return std::make_tuple(nullptr, al_cat(label, " expected >=10 GCs, got ", al_str(gc_n)));
                  } else {
                    return std::make_tuple(true, par_s);
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}

/// Run the optional reference-evaluator oracle on Phase 1 parity output and print the Phase 1 PASS line.
// effects: (!io !fs !exec)
[[nodiscard]] std::tuple<AlVal, AlVal> xat_phase1_finish(auto t0, auto eval_bin, auto par_lp, auto oute) {
  const auto o_err = xat_oracle_check(eval_bin, par_lp, "run-all-parity", "()", oute, "Phase1");
  if (!al_is_null(o_err)) {
    return std::make_tuple(o_err, "");
  } else {
    (void)(al_print(al_cat("  [PASS] Phase 1 (", al_str(xat_ms_since(t0)), " ms): ", "IR 0..75 (popcnt/lock/pause) ELF64 rc=42 OK:385", al_cat(", ldd=static, ", xat_objdump_note(), ", "), "1M self/mut & 300k/200k TCO, 100!+BigInt divmod, 64KB Cheney GC OK")));
    return std::make_tuple(nullptr, oute);
  }
}

/// Phase 1: run IR opcode tests, then compile the parity workload and check its TCO/GC/BigInt output and the oracle.
// effects: (!io !fs !exec)
[[nodiscard]] std::tuple<AlVal, AlVal> xat_run_phase1(auto cfg, auto td) {
  const auto t0 = al_sys_time_ns();
  const auto comp = al_get(cfg, "compiler");
  const auto eval_bin = al_get(cfg, "eval");
  const auto ir_err = xat_run_ir_opcodes(comp, td);
  if (!al_is_null(ir_err)) {
    return std::make_tuple(ir_err, "");
  } else {
    const auto par_lp = xat_put_file(td, "parity.aln", xat_parity_lisp_src());
    const auto par_elf = xat_path_join(td, "parity_elf");
    const auto ce = xat_compile_elf(
      comp,
      "xa-compile-air-m4b-elf-packed",
      par_lp,
      par_elf,
      "Phase1 parity ELF64"
    );
    if (!al_is_null(ce)) {
      return std::make_tuple(ce, "");
    } else {
      const auto [oke, oute] = xat_verify_parity_bin(par_elf, "Phase1 ELF64", nullptr);
      if (al_is_null(oke)) {
        return std::make_tuple(oute, "");
      } else {
        return xat_phase1_finish(t0, eval_bin, par_lp, oute);
      }
    }
  }
}

/// Phase 2: self-compile the compiler in RAW and HEX modes to certify exact Stage-2 == Stage-3 fixed point and optional bijection round-trip.
// effects: (!io !fs-ro !fs-rw !exec)
[[nodiscard]] AlVal xat_run_phase2(auto cfg, auto td) {
  const auto t0 = al_sys_time_ns();
  const auto dir = al_get(cfg, "dir");
  const auto parent_dir = xat_dirname(dir);
  const auto comp = al_get(cfg, "compiler");
  const auto all_path = xat_path_join(dir, "xa_compiler_all.aln");
  const auto s3_raw = xat_path_join(td, "xa_s3_raw");
  const auto s3_hex = xat_path_join(td, "xa_s3_hex");
  return xat_bind_ok(
    ok1(out1, err1),
    xat_exec_check(
      al_list(
        comp,
        "--gc-stats",
        "--call",
        "xa-compile-air-m4b-elf-packed",
        "--aln-file-arg",
        all_path,
        "--out-elf",
        s3_raw
      ),
      "",
      "Phase2 Stage3 RAW"
    ),
    xat_bind_ok(
      ok2(out2, err2),
      xat_exec_check(
        al_list(
          comp,
          "--call",
          "xa-compile-air-m4b-elf",
          "--aln-file-arg",
          all_path,
          "--out-elf-hex",
          s3_hex
        ),
        "",
        "Phase2 Stage3 HEX"
      ),
      [&]() -> AlVal {
        const auto b_s2 = al_read_file(comp);
        const auto b_raw = al_read_file(s3_raw);
        const auto b_hex = al_read_file(s3_hex);
        if (!(al_equal(b_s2, b_raw))) {
          return al_cat("Phase 2 FIXED POINT MISMATCH: Stage-2 (", al_str(al_len(b_s2)), " B) != Stage-3 RAW (", al_str(al_len(b_raw)), " B)");
        } else if (!(al_equal(b_raw, b_hex))) {
          return al_cat("Phase 2 HEX MISMATCH: Stage-3 RAW (", al_str(al_len(b_raw)), " B) != Stage-3 HEX (", al_str(al_len(b_hex)), " B)");
        } else {
          return al_or(
            xat_first_err(
              al_list(
                xat_check_ldd_static(s3_raw, "Stage3 RAW"),
                xat_check_objdump_elf(s3_raw, "Stage3 RAW")
              )
            ),
            [&]() -> AlVal {
              return [&]() -> AlVal {
                const auto bij_lp = xat_path_join(parent_dir, "en_lisp_bijection.aln");
                const auto bij_bin = xat_path_join(td, "el_bij_elf");
                if (!al_truthy(xat_stat_exists(bij_lp))) {
                  return xat_pass(
                    t0,
                    "Phase 2",
                    al_cat("Stage-2 == Stage-3 RAW == Stage-3 HEX (", al_str(al_len(b_raw)), " B, exact byte-for-byte!), ldd=static, ", xat_objdump_note())
                  );
                } else {
                  return al_or(
                    xat_compile_elf(
                      comp,
                      "xa-compile-air-m4b-elf-packed",
                      bij_lp,
                      bij_bin,
                      "Phase2 bijection compile"
                    ),
                    [&]() -> AlVal {
                      return xat_bind_ok(
                        okb(outb, errb),
                        xat_exec_check(
                          al_list(bij_bin, "--call", "el-roundtrip-file", "--arg", all_path, "--raw"),
                          "",
                          "Phase2 el-roundtrip-file"
                        ),
                        [&]() -> AlVal {
                          const auto bt = xat_trim(outb);
                          if (!(al_truthy(xat_startswith(bt, "OK ")) &&
                            al_truthy(xat_contains(bt, "parens=0")) &&
                            al_truthy(xat_contains(bt, "exact=true")))) {
                            return al_cat("Phase 2 bijection failed: ", bt);
                          } else {
                            return xat_pass(
                              t0,
                              "Phase 2",
                              al_cat("Stage-2 == Stage-3 RAW == Stage-3 HEX (", al_str(al_len(b_raw)), " B, exact byte-for-byte!), ldd=static, ", xat_objdump_note(), ", ", "bijection=", bt)
                            );
                          }
                        }()
                      );
                    }
                  );
                }
              }();
            }
          );
        }
      }()
    )
  );
}

/// Unescape a JSON string literal (`\n`, `\t`, `\r`, `\"`, `\\`) up to its closing quote.
[[nodiscard]] AlVal xat_json_unesc_loop(auto s, auto idx, auto n, auto acc) {
  if (idx >= n) {
    return al_string_join(al_reverse(acc), "");
  } else {
    const auto cc = al_at(s, idx);
    if (cc == int64_t{34}) {
      return al_string_join(al_reverse(acc), "");
    } else if ((cc == int64_t{92}) && (al_fx_add(idx, int64_t{1}) < n)) {
      const auto nc = al_at(s, al_fx_add(idx, int64_t{1}));
      const auto rep = [&]() -> AlVal {
        if (nc == int64_t{110}) {
          return "\n";
        } else if (nc == int64_t{116}) {
          return "\t";
        } else if (nc == int64_t{114}) {
          return "\r";
        } else if (nc == int64_t{34}) {
          return "\"";
        } else if (nc == int64_t{92}) {
          return "\\";
        } else {
          return al_sub(s, al_fx_add(idx, int64_t{1}), al_fx_add(idx, int64_t{2}));
        }
      }();
      return xat_json_unesc_loop(s, al_fx_add(idx, int64_t{2}), n, al_cons(rep, acc));
    } else {
      return xat_json_unesc_loop(
        s,
        al_fx_add(idx, int64_t{1}),
        n,
        al_cons(al_sub(s, idx, al_fx_add(idx, int64_t{1})), acc)
      );
    }
  }
}

/// Extract the `H2_stroop_rpn_cipher` prose payload from `hard_cases.json` for the cipher_lang workload.
// effects: !fs-ro
[[nodiscard]] AlVal xat_extract_h2_prose(auto json_path) {
  const auto raw = al_read_file(json_path);
  const auto p_id = al_string_find(raw, "H2_stroop_rpn_cipher", int64_t{0});
  if (p_id < int64_t{0}) {
    return nullptr;
  } else {
    const auto p_pr = al_string_find(raw, "\"prose\"", p_id);
    if (p_pr < int64_t{0}) {
      return nullptr;
    } else {
      const auto p_col = al_string_find(raw, ":", al_fx_add(p_pr, int64_t{7}));
      if (p_col < int64_t{0}) {
        return nullptr;
      } else {
        const auto p_q = al_string_find(raw, "\"", al_fx_add(p_col, int64_t{1}));
        if (p_q < int64_t{0}) {
          return nullptr;
        } else {
          return xat_json_unesc_loop(raw, al_fx_add(p_q, int64_t{1}), al_len(raw), nullptr);
        }
      }
    }
  }
}

/// Phase 3: verify W^X `--jit-aln` parity under 64KB GC (plus `self_hosted_v2` and `cipher_lang` AOT==JIT when present).
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xat_run_phase3(auto cfg, auto td, auto parity_exp) {
  const auto t0 = al_sys_time_ns();
  const auto dir = al_get(cfg, "dir");
  const auto parent_dir = xat_dirname(dir);
  const auto comp = al_get(cfg, "compiler");
  const auto v2_lp = xat_path_join(parent_dir, "self_hosted_v2.aln");
  const auto comp_en = xat_path_join(parent_dir, "composer.en");
  if (!(al_truthy(xat_stat_exists(v2_lp)) && al_truthy(xat_stat_exists(comp_en)))) {
    const auto par_lp = xat_path_join(td, "parity.aln");
    return xat_bind_ok(
      ok_pj(out_pj, err_pj),
      xat_exec_check(
        al_list(
          comp,
          "--gc-size",
          "65536",
          "--gc-stats",
          "--jit-aln",
          par_lp,
          "--call",
          "run-all-parity"
        ),
        "",
        "Phase3 JIT parity 64KB"
      ),
      [&]() -> AlVal {
        if (!(al_equal(xat_rstrip_nl(out_pj), parity_exp))) {
          return "Phase 3 W^X JIT parity 64KB != Phase 1 AOT!";
        } else if (!(al_truthy(xat_contains(err_pj, "GC_COLLECTIONS=")))) {
          return "Phase 3 W^X JIT parity missing GC_COLLECTIONS";
        } else {
          return xat_pass(t0, "Phase 3", "W^X JIT parity(64KB GC)==EXACT (standalone Alien mode)");
        }
      }()
    );
  } else {
    const auto v2_bin = xat_path_join(td, "v2_elf");
    return al_or(
      xat_compile_elf(
        comp,
        "xa-compile-air-m4b-elf-packed",
        v2_lp,
        v2_bin,
        "Phase3 v2 compile"
      ),
      [&]() -> AlVal {
        return xat_bind_ok(
          ok_va(out_va, err_va),
          xat_exec_check(
            al_list(v2_bin, "--call", "parse-english", "--file-arg", comp_en, "--format-program"),
            "",
            "Phase3 v2 AOT"
          ),
          xat_bind_ok(
            ok_vj(out_vj, err_vj),
            xat_exec_check(
              al_list(
                comp,
                "--jit-aln",
                v2_lp,
                "--call",
                "parse-english",
                "--file-arg",
                comp_en,
                "--format-program"
              ),
              "",
              "Phase3 v2 JIT"
            ),
            [&]() -> AlVal {
              if ((al_len(out_va) < int64_t{1000}) || (!(al_equal(out_va, out_vj)))) {
                return al_cat("Phase 3 self_hosted_v2 AOT!=JIT (", al_str(al_len(out_va)), " vs ", al_str(al_len(out_vj)), ")");
              } else {
                const auto cl_lp = xat_path_join(parent_dir, "cipher_lang.aln");
                const auto cl_bin = xat_path_join(td, "cipher_elf");
                const auto hc_json = xat_path_join(
                  xat_path_join(xat_path_join(parent_dir, "llm_mysteries"), "hard_tier"),
                  "hard_cases.json"
                );
                const auto h2_prose = al_if(al_truthy(xat_stat_exists(hc_json)), [&]() { return xat_extract_h2_prose(hc_json); }, [&]() { return nullptr; });
                const auto h2_file = xat_path_join(td, "h2_story.en");
                if (al_is_null(h2_prose)) {
                  return "Phase 3 failed to extract H2_stroop_rpn_cipher prose from hard_cases.json";
                } else {
                  (void)(al_write_file(h2_file, h2_prose));
                  return al_or(
                    xat_compile_elf(
                      comp,
                      "xa-compile-air-m4b-elf-packed",
                      cl_lp,
                      cl_bin,
                      "Phase3 cipher_lang compile"
                    ),
                    [&]() -> AlVal {
                      return xat_bind_ok(
                        ok_ca(out_ca, err_ca),
                        xat_exec_check(
                          al_list(cl_bin, "--call", "cl-solve-story", "--file-arg", h2_file),
                          "",
                          "Phase3 cipher_lang AOT"
                        ),
                        xat_bind_ok(
                          ok_cj(out_cj, err_cj),
                          xat_exec_check(
                            al_list(comp, "--jit-aln", cl_lp, "--call", "cl-solve-story", "--file-arg", h2_file),
                            "",
                            "Phase3 cipher_lang JIT"
                          ),
                          [&]() -> AlVal {
                            if (!(al_equal(out_ca, out_cj))) {
                              return "Phase 3 cipher_lang AOT != W^X JIT!";
                            } else if ((!(al_truthy(xat_contains(out_ca, "760")))) ||
                              (!(al_truthy(xat_contains(out_ca, "1350"))))) {
                              return al_cat("Phase 3 cipher_lang H2 missing 760/1350: ", xat_trunc(out_ca, int64_t{200}));
                            } else {
                              const auto par_lp = xat_path_join(td, "parity.aln");
                              return xat_bind_ok(
                                ok_pj(out_pj, err_pj),
                                xat_exec_check(
                                  al_list(
                                    comp,
                                    "--gc-size",
                                    "65536",
                                    "--gc-stats",
                                    "--jit-aln",
                                    par_lp,
                                    "--call",
                                    "run-all-parity"
                                  ),
                                  "",
                                  "Phase3 JIT parity 64KB"
                                ),
                                [&]() -> AlVal {
                                  if (!(al_equal(xat_rstrip_nl(out_pj), parity_exp))) {
                                    return "Phase 3 W^X JIT parity 64KB != Phase 1 AOT!";
                                  } else if (!(al_truthy(xat_contains(err_pj, "GC_COLLECTIONS=")))) {
                                    return "Phase 3 W^X JIT parity missing GC_COLLECTIONS";
                                  } else {
                                    return xat_pass(
                                      t0,
                                      "Phase 3",
                                      al_cat("self_hosted_v2(composer.en) AOT==JIT (", al_str(al_len(out_va)), " B), ", "cipher_lang(H2) AOT==JIT (760/1350), ", "W^X JIT parity(64KB GC)==EXACT")
                                    );
                                  }
                                }()
                              );
                            }
                          }()
                        )
                      );
                    }
                  );
                }
              }
            }()
          )
        );
      }
    );
  }
}

/// Return the Phase 4 codegen workload testing 130-arg calls, 61-bit fixnum overflow, shadowed inlining, and 65-byte qword string equality.
[[nodiscard]] AlVal xat_p3_codegen_src() {
  const auto args130 = xat_gen_prefixed_loop("a", int64_t{0}, int64_t{130}, nullptr);
  const auto vals130 = xat_gen_range_loop(int64_t{1}, int64_t{130}, nullptr);
  return al_string_join(al_list(
    "(defun inl-cmp (x) (and (>= x 10) (<= x 20)))",
    "(defun inl-add1 (x) (+ x 1))",
    al_cat("(defun sum130 (", args130, ") (+ a0 a69 a70 a110 a129))"),
    "(defun test-p3-codegen ()",
    "  (let* ((a 1152921504606846975)",
    "         (b (- 0 1152921504606846976))",
    "         (ov1 (+ a 1)) (ov2 (- b 1)) (ov3 (* a 2)) (ov4 (* a a))",
    "         (c (char-code \"A\")) (l (string-length \"hello world 1234567890\"))",
    "         (sh1 (let ((x 15)) (let ((x ov1)) (list (> x 10) (< x 20) (inl-cmp x) (+ x 1) (* x 2) (/ x 3) (mod x 3)))))",
    "         (sh2 (let* ((x 15) (x ov1)) (list (> x 10) (= x ov1) (+ x 0) (* x 1))))",
    "         (sh3 (list (inl-cmp 15) (inl-cmp 5) (inl-cmp ov1) (inl-add1 a) (inl-add1 41)))",
    "         (s65 \"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdefX\")",
    "         (s65b (string-append \"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef\" \"X\"))",
    "         (s65d (string-append \"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef\" \"Y\"))",
    al_cat("         (r130 (sum130 ", vals130, ")))"),
    "    (list ov1 ov2 ov3 ov4 (/ l 3) (mod l 3) (/ c 4) (mod c 4) sh1 sh2 sh3 (equal s65 s65b) (equal s65 s65d) r130)))"
  ), "\n");
}

/// Return the Phase 4 GC workload testing 2-generation write barriers, >6MB direct-tenured strings, and 30k weak-symbol sweeping.
[[nodiscard]] AlVal xat_p3_gc_src() {
  return al_string_join(al_list(
    "(defun make-junk (n acc) (if (<= n 0) acc (make-junk (- n 1) (cons n acc))))",
    "(defun test-wb-loop (i n prev getter ok)",
    "  (if (>= i n)",
    "    (list ok (car prev) (cadr prev))",
    "    (let* ((fresh (list i (string-append \"v-\" (number-to-string i))))",
    "           (chk (funcall getter)))",
    "      (make-junk 60 nil)",
    "      (let ((ok1 (and ok (and (= (car chk) 0) (equal (cadr chk) \"init\")))))",
    "        (test-wb-loop (+ i 1) n fresh getter ok1)))))",
    "(defun test-wb ()",
    "  (let* ((box (list 0 \"init\"))",
    "         (getter (lambda () box)))",
    "    (make-junk 4000 nil)",
    "    (test-wb-loop 0 1500 box getter t)))",
    "(defun test-large-loop (i s)",
    "  (if (< i 20) (test-large-loop (+ i 1) (string-append s s)) s))",
    "(defun test-large ()",
    "  (let ((s (test-large-loop 0 \"abcdef\")))",
    "    (list (string-length s) (substring s 0 6) (substring s 6291450 6291456))))",
    "(defun test-weak-live (i n acc)",
    "  (if (< i n)",
    "    (test-weak-live (+ i 1) n (cons (string-to-symbol (string-append \"LIVE-SYM-\" (number-to-string i))) acc))",
    "    acc))",
    "(defun test-weak-churn (j n)",
    "  (if (< j n)",
    "    (progn (string-to-symbol (string-append \"ephemeral-sym-\" (number-to-string j))) (test-weak-churn (+ j 1) n))",
    "    nil))",
    "(defun test-weak-chk (cur k ok)",
    "  (if (pairp cur)",
    "    (let* ((sym (car cur))",
    "           (again (string-to-symbol (string-append \"LIVE-SYM-\" (number-to-string k))))",
    "           (ok1 (and ok (and (symbolp sym) (and (eq sym again) (equal (symbol-to-string sym) (string-append \"live-sym-\" (number-to-string k))))))))",
    "      (test-weak-chk (cdr cur) (- k 1) ok1))",
    "    ok))",
    "(defun test-weak ()",
    "  (let ((live (test-weak-live 0 10 nil)))",
    "    (test-weak-churn 0 30000)",
    "    (let ((ok (test-weak-chk live 9 t)))",
    "      (list ok (eq (string-to-symbol \"ephemeral-sym-7\") (string-to-symbol \"EPHEMERAL-SYM-7\")) (eq 'imm (string-to-symbol \"IMM\"))))))"
  ), "\n");
}

/// Return the Phase 4 backtrace fixture producing multi-frame `error` and runtime `car` fatal traps.
[[nodiscard]] AlVal xat_p3_bt_src() {
  return al_string_join(al_list(
    "(defun bt-boom (x) (let ((y (+ x 1))) (error \"kaboom\" y)))",
    "(defun bt-inner (a b c d) (cons a (bt-boom (+ b c d))))",
    "(defun bt-middle (a b c d) (cons a (bt-inner a b c d)))",
    "(defun bt-outer (x) (car (bt-middle 0 x 0 0)))",
    "(defun bt-badcar (x) (cons 1 (car x)))"
  ), "\n");
}

/// Phase 4 part 1: compile and verify the 130-arg / 61-bit overflow / qword-eq codegen fixture against expected output and oracle.
// effects: (!fs !exec)
[[nodiscard]] AlVal xat_run_phase4_part1(auto comp, auto eval_bin, auto td) {
  const auto cg_lp = xat_put_file(td, "p3_codegen.aln", xat_p3_codegen_src());
  const auto cg_bin = xat_path_join(td, "p3_codegen_elf");
  const auto exp_cg = "(1152921504606846976 -1152921504606846977 2305843009213693950 1329227995784915870597964051066650625 7 1 16 1 (t nil nil 1152921504606846977 2305843009213693952 384307168202282325 1) (t t 1152921504606846976 1152921504606846976) (t nil nil 1152921504606846976 42) t nil 383)";
  return al_or(
    xat_compile_elf(
      comp,
      "xa-compile-air-m4b-elf-packed",
      cg_lp,
      cg_bin,
      "Phase4 p3_codegen"
    ),
    [&]() -> AlVal {
      return xat_bind_ok(
        ok(out, err),
        xat_exec_check(
          al_list(cg_bin, "--call", "test-p3-codegen"),
          "",
          "Phase4 test-p3-codegen"
        ),
        [&]() -> AlVal {
          const auto got = xat_trim(out);
          if (!(al_equal(got, exp_cg))) {
            return al_cat("Phase4 p3_codegen mismatch:\n  GOT=", got, "\n  EXP=", exp_cg);
          } else {
            return xat_oracle_check(eval_bin, cg_lp, "test-p3-codegen", "()", got, "Phase4 p3_codegen");
          }
        }()
      );
    }
  );
}

/// Phase 4 part 2: verify 2-gen write barriers, 6MB tenured strings, and >=25k swept weak symbols under 64KB GC.
// effects: (!fs !exec)
[[nodiscard]] AlVal xat_run_phase4_part2(auto comp, auto td) {
  const auto gc_lp = xat_put_file(td, "p3_gc.aln", xat_p3_gc_src());
  const auto gc_bin = xat_path_join(td, "p3_gc_elf");
  return al_or(
    xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", gc_lp, gc_bin, "Phase4 p3_gc"),
    [&]() -> AlVal {
      return [&]() -> AlVal {
        const auto [ok1, out1, err1] = xat_exec_check(
          al_list(gc_bin, "--call", "test-wb", "--gc-size", "65536", "--gc-stats"),
          "",
          "Phase4 test-wb"
        );
        if (al_is_null(ok1) || (!(al_equal(xat_trim(out1), "(t 1499 \"v-1499\")")))) {
          return al_cat("Phase4 test-wb failed: ", out1);
        } else {
          const auto [ok2, out2, err2] = xat_exec_check(
            al_list(gc_bin, "--call", "test-large", "--gc-size", "65536"),
            "",
            "Phase4 test-large"
          );
          if (al_is_null(ok2) || (!(al_equal(xat_trim(out2), "(6291456 \"abcdef\" \"abcdef\")")))) {
            return al_cat("Phase4 test-large failed: ", out2);
          } else {
            const auto [ok3, out3, err3] = xat_exec_check(
              al_list(gc_bin, "--call", "test-weak", "--gc-size", "65536", "--gc-stats"),
              "",
              "Phase4 test-weak"
            );
            if (al_is_null(ok3) || (!(al_equal(xat_trim(out3), "(t t t)")))) {
              return al_cat("Phase4 test-weak failed: ", out3);
            } else {
              const auto swept = xat_extract_int_after(err3, "WEAK_SWEPT=");
              if (swept < int64_t{25000}) {
                return al_cat("Phase4 WEAK_SWEPT too small: ", al_str(swept));
              } else {
                return nullptr;
              }
            }
          }
        }
      }();
    }
  );
}

/// Phase 4 part 3: verify full symbolic stack backtraces on both AOT, W^X JIT, and `rt_fatal` bad-car errors.
// effects: (!fs !exec)
[[nodiscard]] AlVal xat_run_phase4_part3(auto comp, auto td) {
  const auto bt_lp = xat_put_file(td, "p3_bt.aln", xat_p3_bt_src());
  const auto bt_bin = xat_path_join(td, "p3_bt_elf");
  const auto req = al_list(
    "LispError: kaboom 42",
    "Backtrace:",
    "  at bt-boom",
    "  at bt-inner",
    "  at bt-middle",
    "  at bt-outer"
  );
  return al_or(
    xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", bt_lp, bt_bin, "Phase4 p3_bt"),
    [&]() -> AlVal {
      return [&]() -> AlVal {
        const auto r_aot = al_sys_exec(al_list(bt_bin, "--call", "bt-outer", "--int-arg", "41"), "");
        const auto r_jit = al_sys_exec(al_list(comp, "--jit-aln", bt_lp, "--call", "bt-outer", "--int-arg", "41"), "");
        const auto r_bad = al_sys_exec(al_list(bt_bin, "--call", "bt-badcar", "--int-arg", "42"), "");
        if (!(al_head(r_aot) == int64_t{1})) {
          return al_cat("Phase4 AOT bt expected rc=1 got ", al_str(al_head(r_aot)));
        } else {
          const auto ea = xat_check_all_tokens(al_nth(int64_t{2}, r_aot), req);
          if (!al_is_null(ea)) {
            return al_cat("Phase4 AOT bt: ", ea);
          } else if (!(al_head(r_jit) == int64_t{1})) {
            return al_cat("Phase4 JIT bt expected rc=1 got ", al_str(al_head(r_jit)));
          } else {
            const auto ej = xat_check_all_tokens(al_nth(int64_t{2}, r_jit), req);
            if (!al_is_null(ej)) {
              return al_cat("Phase4 JIT bt: ", ej);
            } else if (!((al_head(r_bad) == int64_t{1}) &&
              al_truthy(xat_contains(al_nth(int64_t{2}, r_bad), "Expected pair")) &&
              al_truthy(xat_contains(al_nth(int64_t{2}, r_bad), "  at bt-badcar")))) {
              return al_cat("Phase4 rt_fatal badcar mismatch: ", al_nth(int64_t{2}, r_bad));
            } else {
              return nullptr;
            }
          }
        }
      }();
    }
  );
}

/// Phase 4 part 4: verify multi-file `--aln-manifest` compilation, wire-compatible `--repl-*` turns, and `--script-file` mode.
// effects: (!fs !exec)
[[nodiscard]] AlVal xat_run_phase4_part4(auto comp, auto td) {
  const auto m1 = xat_put_file(
    td,
    "m1.aln",
    "(defun d-init () (cons 0 \"boot\"))\n(defun d-step (cmd st) (let ((n (+ (car st) 1))) (cons n (string-append \"t\" (number-to-string n) \":\" cmd))))\n"
  );
  const auto m2 = xat_put_file(td, "m2.aln", "(defun d-reply (st) (cdr st))\n");
  const auto man = xat_put_file(td, "manifest.txt", al_cat("# manifest\n", m1, "\n\n", m2, "\n"));
  const auto repl_bin = xat_path_join(td, "p3_repl_elf");
  const auto sf = xat_path_join(td, "script.txt");
  return xat_bind_ok(
    okc(outc, errc),
    xat_exec_check(
      al_list(
        comp,
        "--call",
        "xa-compile-air-m4b-elf-packed",
        "--aln-manifest",
        man,
        "--out-elf",
        repl_bin
      ),
      "",
      "Phase4 manifest compile"
    ),
    [&]() -> AlVal {
      const auto repl_in = "hello\n===ENDTURN===\nline1\nline2\n===ENDTURN===\ndone\n===ENDTURN===\nQUIT\n===ENDTURN===\n";
      const auto repl_exp = "===TURN 1===\nt1:hello\n===END_TURN 1===\n===TURN 2===\nt2:line1\nline2\n===END_TURN 2===\n===TURN 3===\nt3:done\n===END_TURN 3===\n";
      return xat_bind_ok(
        okr(outr, errr),
        xat_exec_check(
          al_list(
            repl_bin,
            "--repl-init",
            "d-init",
            "--repl-step",
            "d-step",
            "--repl-reply",
            "d-reply",
            "--turn-sep",
            "===ENDTURN===",
            "--gc-size",
            "65536",
            "--gc-stats"
          ),
          repl_in,
          "Phase4 --repl-*"
        ),
        [&]() -> AlVal {
          if (!(al_equal(outr, repl_exp))) {
            return al_cat("Phase4 --repl-* output mismatch:\nGOT=", outr, "\nEXP=", repl_exp);
          } else {
            (void)(al_write_file(sf, "# skip\nalpha\nexit\nbeta\n"));
            return xat_bind_ok(
              oks(outs, errs),
              xat_exec_check(
                al_list(
                  repl_bin,
                  "--repl-init",
                  "d-init",
                  "--repl-step",
                  "d-step",
                  "--repl-reply",
                  "d-reply",
                  "--script-file",
                  sf,
                  "--raw"
                ),
                "",
                "Phase4 --script-file"
              ),
              [&]() -> AlVal {
                if (!(al_equal(outs, "t1:alpha\n"))) {
                  return al_cat("Phase4 --script-file mismatch: ", outs);
                } else {
                  return nullptr;
                }
              }()
            );
          }
        }()
      );
    }()
  );
}

/// Phase 4 part 5 -- runtime guards: stack overflow -> LispError, CLI flag validation,
/// read-file/mmap-file on non-regular files, valid-UTF-8 --trace JSON.
/// Return the Phase 4 part 5 fixture covering stack overflows (main/actor/pool/codec), non-regular file I/O, and UTF-8 `--trace` bytes.
[[nodiscard]] AlVal xat_p4g_src() {
  return al_string_join(al_list(
    "(def so-deep (n) (if (= n 0) 0 (+ 1 (so-deep (- n 1)))))",
    "(def so-ok () (so-deep 1000))",
    "(def so-run () (so-deep 100000000))",
    "(def so-worker (parent) !actors (send parent (so-deep 100000000)))",
    "(def so-actor () !actors (let ((p (spawn so-worker (list (self))))) (progn (monitor p) (recv-timeout 30000))))",
    "(def so-mk (n acc) (if (= n 0) acc (so-mk (- n 1) (list acc))))",
    "(def so-send () !actors (progn (send (self) (so-mk 3000000 nil)) 1))",
    "(def so-pool () !actors (pmap (lambda (i) (so-deep 100000000)) (list 1 2)))",
    "(def rf-len (p) !fs-ro (len (read-file p)))",
    "(def mm-len (p) !fs-ro (len (mmap-file p)))",
    "(def rf-proc (p) !fs-ro (if (> (len (read-file p)) 100) \"proc-ok\" \"proc-bad\"))",
    "(def mm-proc (p) !fs-ro (if (> (len (mmap-file p)) 100) \"proc-ok\" \"proc-bad\"))",
    "(def tr-id (s) s)",
    "(def tr-cases ()",
    "  (list (tr-id (bytes-u32 1118421825)) (tr-id (bytes-u32 1111589602)) (tr-id (bytes-u32 1111589056))",
    "        (tr-id (bytes-u32 1098948845)) (tr-id (bytes-u32 1128415733)) (tr-id (bytes-u32 1128415743))",
    "        (tr-id (bytes-u32 1101824738)) (tr-id (bytes-u32 1128415489)) (tr-id (bytes-u32 2157486064))))"
  ), "\n");
}

/// Execute a Phase 4 guard command under a 300s timeout and assert exact exit code plus required output tokens.
// effects: !exec
[[nodiscard]] AlVal xat_p4g_run(auto argv, auto stdin_str, auto want_rc, auto toks, auto label) {
  const auto res = al_sys_exec(al_append(al_list(
    "/bin/sh",
    "-c",
    "if [ -x /usr/bin/timeout ]; then exec /usr/bin/timeout 300 \"$@\"; else exec \"$@\"; fi",
    "sh"
  ), argv), stdin_str);
  const auto rc = al_head(res);
  const auto out = al_head(al_tail(res));
  const auto err = al_nth(int64_t{2}, res);
  if (!(rc == want_rc)) {
    return al_cat(label, " expected rc=", al_str(want_rc), " got ", al_str(rc), " stdout=", xat_trunc(out, int64_t{120}), " stderr=", xat_trunc(err, int64_t{200}));
  } else {
    const auto miss = xat_check_all_tokens(al_cat(out, err), toks);
    if (al_is_null(miss)) {
      return nullptr;
    } else {
      return al_cat(label, " ", miss, " in: ", xat_trunc(al_cat(out, err), int64_t{240}));
    }
  }
}

/// Verify stack overflow cleanly raises `LispError: Stack overflow` across -O1, -O2, GC64K, JIT, actors and pool workers, and
/// that the message codec rejects a 3M-deep message cleanly (rc 1, `Unserializable message value`: 256-level depth cap).
// effects: !exec
[[nodiscard]] AlVal xat_p4g_stack(auto comp, auto bin1, auto bin2, auto lp) {
  return xat_first_err(
    al_list(
      xat_p4g_run(
        al_list(bin1, "--call", "so-ok"),
        "",
        int64_t{0},
        al_list("1000"),
        "Phase4 stack ok"
      ),
      xat_p4g_run(
        al_list(bin1, "--call", "so-run"),
        "",
        int64_t{1},
        al_list("LispError: Stack overflow", "Backtrace:", "  at so-deep"),
        "Phase4 stack overflow -O1"
      ),
      xat_p4g_run(
        al_list(bin2, "--call", "so-run"),
        "",
        int64_t{1},
        al_list("LispError: Stack overflow", "  at so-deep"),
        "Phase4 stack overflow -O2"
      ),
      xat_p4g_run(
        al_list(bin1, "--gc-size", "65536", "--call", "so-run"),
        "",
        int64_t{1},
        al_list("LispError: Stack overflow"),
        "Phase4 stack overflow GC64K"
      ),
      xat_p4g_run(
        al_list(comp, "--jit-aln", lp, "--call", "so-run"),
        "",
        int64_t{1},
        al_list("LispError: Stack overflow", "  at so-deep"),
        "Phase4 stack overflow JIT"
      ),
      xat_p4g_run(
        al_list(bin1, "--call", "so-actor"),
        "",
        int64_t{0},
        al_list("down"),
        "Phase4 stack overflow actor thread (actor dies alone, monitor gets down)"
      ),
      xat_p4g_run(
        al_list(bin1, "--call", "so-pool"),
        "",
        int64_t{1},
        al_list("LispError: Stack overflow"),
        "Phase4 stack overflow pool thread"
      ),
      xat_p4g_run(
        al_list(bin1, "--call", "so-send"),
        "",
        int64_t{1},
        al_list("LispError: Unserializable message value"),
        "Phase4 deep message codec"
      ),
      xat_p4g_run(
        al_list(comp, "--jit-aln", lp, "--call", "so-send"),
        "",
        int64_t{1},
        al_list("LispError: Unserializable message value"),
        "Phase4 deep message codec JIT"
      )
    )
  );
}

/// Verify runtime CLI flag validation (`--gc-size`, `--bench`, `--call`, `--args`, `--`, unknown/overflow values).
// effects: !exec
[[nodiscard]] AlVal xat_p4g_flags(auto bin) {
  return xat_first_err(
    al_list(
      xat_p4g_run(
        al_list(bin, "--call", "so-ok", "--gc-size", "65536"),
        "",
        int64_t{0},
        al_list("1000"),
        "Phase4 flags --gc-size 65536"
      ),
      xat_p4g_run(
        al_list(bin, "--gc-size", "0", "--call", "so-ok"),
        "",
        int64_t{0},
        al_list("1000"),
        "Phase4 flags --gc-size 0"
      ),
      xat_p4g_run(
        al_list(bin, "--call", "so-ok", "--bench", "2"),
        "",
        int64_t{0},
        al_list("BENCH_MS"),
        "Phase4 flags --bench 2"
      ),
      xat_p4g_run(
        al_list(bin, "--call", "so-ok", "--", "--bogus", "x"),
        "",
        int64_t{0},
        al_list("1000"),
        "Phase4 flags user args after --"
      ),
      xat_p4g_run(
        al_list(bin, "--call", "so-ok", "--gc-size", "abc"),
        "",
        int64_t{2},
        al_list("invalid value 'abc' for '--gc-size'"),
        "Phase4 flags --gc-size abc"
      ),
      xat_p4g_run(
        al_list(bin, "--call", "so-ok", "--gc-size", "-1"),
        "",
        int64_t{2},
        al_list("invalid value '-1'"),
        "Phase4 flags --gc-size -1"
      ),
      xat_p4g_run(
        al_list(bin, "--call", "so-ok", "--gc-size", "1e9"),
        "",
        int64_t{2},
        al_list("invalid value '1e9'"),
        "Phase4 flags --gc-size 1e9"
      ),
      xat_p4g_run(
        al_list(bin, "--call", "so-ok", "--gc-size", ""),
        "",
        int64_t{2},
        al_list("invalid value ''"),
        "Phase4 flags --gc-size empty"
      ),
      xat_p4g_run(
        al_list(bin, "--call", "so-ok", "--gc-size", "99999999999999999999"),
        "",
        int64_t{2},
        al_list("invalid value"),
        "Phase4 flags --gc-size overflow"
      ),
      xat_p4g_run(
        al_list(bin, "--gc-size", "18446744073709551615", "--call", "so-ok", "--", "x"),
        "",
        int64_t{2},
        al_list("invalid value"),
        "Phase4 flags --gc-size u64max no wrap"
      ),
      xat_p4g_run(
        al_list(bin, "--gc-size", "9999999999999999999", "--call", "so-ok"),
        "",
        int64_t{2},
        al_list("invalid value"),
        "Phase4 flags --gc-size 19-digit no mmap crash"
      ),
      xat_p4g_run(
        al_list(bin, "--call", "so-ok", "--gc-size"),
        "",
        int64_t{2},
        al_list("missing value for '--gc-size'"),
        "Phase4 flags --gc-size missing"
      ),
      xat_p4g_run(
        al_list(bin, "--call", "so-ok", "--bench", "x"),
        "",
        int64_t{2},
        al_list("invalid value 'x' for '--bench'"),
        "Phase4 flags --bench bad"
      ),
      xat_p4g_run(
        al_list(bin, "--call", "so-ok", "--bench"),
        "",
        int64_t{2},
        al_list("missing value for '--bench'"),
        "Phase4 flags --bench missing"
      ),
      xat_p4g_run(
        al_list(bin, "--call"),
        "",
        int64_t{2},
        al_list("missing value for '--call'"),
        "Phase4 flags --call missing"
      ),
      xat_p4g_run(
        al_list(bin, "--call", "so-ok", "--args"),
        "",
        int64_t{2},
        al_list("missing value for '--args'"),
        "Phase4 flags --args missing"
      ),
      xat_p4g_run(
        al_list(bin, "--call", "so-ok", "--bogus"),
        "",
        int64_t{2},
        al_list("unknown option '--bogus'", "usage:"),
        "Phase4 flags unknown option"
      ),
      xat_p4g_run(
        al_list(bin, "--call", "so-ok", "stray"),
        "",
        int64_t{2},
        al_list("unknown option 'stray'"),
        "Phase4 flags stray argument"
      )
    )
  );
}

/// Verify `read-file` and `mmap-file` behavior on regular files, pipes, `/proc/self/status`, `/dev/zero`, and directories.
// effects: (!fs !exec)
[[nodiscard]] AlVal xat_p4g_files(auto bin, auto td) {
  const auto reg = xat_put_file(td, "p4g_reg.txt", "hello");
  const auto emp = xat_put_file(td, "p4g_empty.txt", "");
  return xat_first_err(
    al_list(
      xat_p4g_run(
        al_list(bin, "--call", "rf-len", "--args", al_cat("(\"", reg, "\")")),
        "",
        int64_t{0},
        al_list("5"),
        "Phase4 read-file regular"
      ),
      xat_p4g_run(
        al_list(bin, "--call", "rf-len", "--args", al_cat("(\"", emp, "\")")),
        "",
        int64_t{0},
        al_list("0"),
        "Phase4 read-file empty regular"
      ),
      xat_p4g_run(
        al_list(bin, "--call", "rf-len", "--args", "(\"/dev/stdin\")"),
        "hello\nworld",
        int64_t{0},
        al_list("11"),
        "Phase4 read-file pipe /dev/stdin"
      ),
      xat_p4g_run(
        al_list(bin, "--call", "rf-len", "--args", "(\"/dev/stdin\")"),
        "",
        int64_t{0},
        al_list("0"),
        "Phase4 read-file empty pipe"
      ),
      xat_p4g_run(
        al_list(bin, "--call", "rf-proc", "--args", "(\"/proc/self/status\")"),
        "",
        int64_t{0},
        al_list("proc-ok"),
        "Phase4 read-file /proc size 0"
      ),
      xat_p4g_run(
        al_list(bin, "--call", "rf-len", "--args", "(\"/dev/zero\")"),
        "",
        int64_t{1},
        al_list("67108864-byte limit"),
        "Phase4 read-file /dev/zero capped"
      ),
      xat_p4g_run(
        al_list(bin, "--call", "rf-len", "--args", al_cat("(\"", td, "\")")),
        "",
        int64_t{1},
        al_list("File I/O error"),
        "Phase4 read-file directory"
      ),
      xat_p4g_run(
        al_list(bin, "--call", "mm-len", "--args", al_cat("(\"", reg, "\")")),
        "",
        int64_t{0},
        al_list("5"),
        "Phase4 mmap-file regular"
      ),
      xat_p4g_run(
        al_list(bin, "--call", "mm-len", "--args", al_cat("(\"", emp, "\")")),
        "",
        int64_t{0},
        al_list("0"),
        "Phase4 mmap-file empty regular"
      ),
      xat_p4g_run(
        al_list(bin, "--call", "mm-proc", "--args", "(\"/proc/self/status\")"),
        "",
        int64_t{0},
        al_list("proc-ok"),
        "Phase4 mmap-file /proc falls back to read"
      ),
      xat_p4g_run(
        al_list(bin, "--call", "mm-len", "--args", "(\"/dev/zero\")"),
        "",
        int64_t{1},
        al_list("mmap-file: not a regular file"),
        "Phase4 mmap-file /dev/zero rejected"
      ),
      xat_p4g_run(
        al_list(bin, "--call", "mm-len", "--args", "(\"/dev/stdin\")"),
        "abc",
        int64_t{1},
        al_list("mmap-file: not a regular file"),
        "Phase4 mmap-file pipe rejected"
      ),
      xat_p4g_run(
        al_list(bin, "--call", "mm-len", "--args", al_cat("(\"", td, "\")")),
        "",
        int64_t{1},
        al_list("mmap-file: not a regular file"),
        "Phase4 mmap-file directory rejected"
      )
    )
  );
}

/// Verify `--trace` JSON escapes invalid UTF-8 bytes in values and function names and composes with `(export)` and `--shake`.
// effects: (!fs !exec)
[[nodiscard]] AlVal xat_p4g_trace(auto cli_bin, auto comp, auto lp, auto td) {
  const auto exp_p = xat_put_file(td, "p4g_tr_exp.aln", "(export tr-exp)\n(def tr-exp (x) (+ x 1))\n");
  const auto fn_p = xat_path_join(td, "p4g_tr_fn.aln");
  const auto bad_fn = al_cat("f", al_sub(al_bytes_u32(int64_t{255}), int64_t{0}, int64_t{1}));
  [[maybe_unused]] const auto _w2 = al_write_file(fn_p, al_cat("(def ", bad_fn, " () 7)\n(def tr-run () (", bad_fn, "))\n"));
  const auto res = al_sys_exec(al_list(
    cli_bin,
    "--compiler",
    comp,
    "--file",
    lp,
    "--trace",
    "tr-id",
    "--run",
    "tr-cases"
  ), "");
  const auto err = al_nth(int64_t{2}, res);
  if (!(al_head(res) == int64_t{0})) {
    return al_cat("Phase4 --trace JSON run failed rc=", al_str(al_head(res)), " ", xat_trunc(err, int64_t{200}));
  } else {
    const auto miss = xat_check_all_tokens(
      err,
      al_list(
        "TRACE {\"fn\":\"tr-id\"",
        "\\u00e2\\u0082AB",
        "\\u00c0\\u0080AB",
        "\\u00ed\\u00a0\\u0080A",
        "\\u00f5ABC",
        "\\u00ffABC",
        "\\u0001ABC",
        al_bytes_u32(int64_t{1118421825}),
        al_bytes_u32(int64_t{1101824738}),
        al_bytes_u32(int64_t{2157486064LL})
      )
    );
    if (!al_is_null(miss)) {
      return al_cat("Phase4 --trace JSON ", miss, " in: ", xat_trunc(err, int64_t{300}));
    } else if (al_truthy(xat_contains(err, al_bytes_u32(int64_t{1128415743}))) ||
      al_truthy(xat_contains(err, al_bytes_u32(int64_t{1111589602}))) ||
      al_truthy(xat_contains(err, al_bytes_u32(int64_t{1111589056}))) ||
      al_truthy(xat_contains(err, al_bytes_u32(int64_t{1098948845}))) ||
      al_truthy(xat_contains(err, al_bytes_u32(int64_t{1128415733})))) {
      return "Phase4 --trace JSON leaked raw invalid UTF-8 bytes";
    } else {
      return xat_first_err(
        al_list(
          xat_p4g_run(
            al_list(
              cli_bin,
              "--compiler",
              comp,
              "--file",
              exp_p,
              "--trace",
              "tr-exp",
              "--run",
              "tr-exp",
              "--args",
              "(41)"
            ),
            "",
            int64_t{0},
            al_list("42", "TRACE {\"fn\":\"tr-exp\""),
            "Phase4 --trace + (export)"
          ),
          xat_p4g_run(
            al_list(
              cli_bin,
              "--compiler",
              comp,
              "--file",
              exp_p,
              "--shake",
              "--trace",
              "tr-exp",
              "--run",
              "tr-exp",
              "--args",
              "(41)"
            ),
            "",
            int64_t{0},
            al_list("42", "TRACE {\"fn\":\"tr-exp\""),
            "Phase4 --trace + --shake"
          ),
          [&]() -> AlVal {
            const auto rfn = al_sys_exec(al_list(cli_bin, "--compiler", comp, "--file", fn_p, "--trace", "*", "--run", "tr-run"), "");
            if (!(al_head(rfn) == int64_t{0})) {
              return al_cat("Phase4 --trace invalid-UTF8 fn name failed rc=", al_str(al_head(rfn)), " ", xat_trunc(al_nth(int64_t{2}, rfn), int64_t{200}));
            } else if ((!(al_truthy(xat_contains(al_nth(int64_t{2}, rfn), "TRACE {\"fn\":\"f\\u00ff\"")))) ||
              al_truthy(xat_contains(al_nth(int64_t{2}, rfn), bad_fn))) {
              return al_cat("Phase4 --trace invalid-UTF8 fn name leaked raw bytes: ", xat_trunc(al_nth(int64_t{2}, rfn), int64_t{200}));
            } else {
              return nullptr;
            }
          }()
        )
      );
    }
  }
}

/// Phase 4 part 5: compile the runtime-guards fixture at -O1/-O2 and run stack, flag, file-I/O, and trace-JSON checks.
// effects: (!fs !exec)
[[nodiscard]] AlVal xat_run_phase4_part5(auto cli_bin, auto comp, auto td) {
  const auto lp = xat_put_file(td, "p4g_guards.aln", xat_p4g_src());
  const auto b1 = xat_path_join(td, "p4g_o1");
  const auto b2 = xat_path_join(td, "p4g_o2");
  return al_or(
    xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", lp, b1, "Phase4 guards -O1"),
    [&]() -> AlVal {
      return al_or(
        xat_compile_elf(comp, "xa-compile-air-m4b-elf-o2", lp, b2, "Phase4 guards -O2"),
        [&]() -> AlVal {
          return xat_first_err(
            al_list(
              xat_p4g_stack(comp, b1, b2, lp),
              xat_p4g_flags(b1),
              xat_p4g_files(b1, td),
              xat_p4g_trace(cli_bin, comp, lp, td)
            )
          );
        }
      );
    }
  );
}

/// Phase 4: run all 5 Pass-3 runtime, GC, backtrace, manifest/REPL, and runtime-guard verification parts.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xat_run_phase4(auto cfg, auto td) {
  const auto t0 = al_sys_time_ns();
  const auto comp = al_get(cfg, "compiler");
  const auto eval_bin = al_get(cfg, "eval");
  return al_or(
    xat_first_err(
      al_list(
        xat_run_phase4_part1(comp, eval_bin, td),
        xat_run_phase4_part2(comp, td),
        xat_run_phase4_part3(comp, td),
        xat_run_phase4_part4(comp, td),
        xat_run_phase4_part5(al_get(cfg, "cli"), comp, td)
      )
    ),
    [&]() -> AlVal {
      return xat_pass(
        t0,
        "Phase 4",
        al_cat("Pass-3 130-arg+61b overflow+qword eq, 2-Gen WB+>6MB tenured+30k weak-sym, ", "real backtraces AOT+JIT+fatal, --aln-manifest & --repl-*, stack-overflow LispError, runtime flag validation, non-regular read-file/mmap-file, UTF-8-safe --trace OK")
      );
    }
  );
}

/// Return the Phase 5 pure-by-default dialect fixture exercising vectors, `values`/`mv-let`, `fx*`, `case`, HAMT maps, and byte ops.
[[nodiscard]] AlVal xat_p5_dialect_src(auto bytes_out) {
  return al_string_join(al_list(
    "(defun p5-vec (v)",
    "  (let* ((a #(10 20 30)) (b (vec 1 2 3 4)) (c (vec-set b 2 99)) (d (vec-set c -1 77))",
    "         (e '#(foo #(1 \"bar\") (x y))))",
    "    (list (vecp a) (vecp #()) (vecp '(1)) (vec-len a) (length b) (elt b 2)",
    "          (vec-ref a -1) (vec-ref b 2) (vec-ref c 2) (vec-ref d 3)",
    "          (equal a v) (equal b c) (format-sexp e) (format-sexp (list a #())))))",
    "(defun p5-ret2 (a b) (values (fx+ a b) (fx- a b)))",
    "(defun p5-ret8 (x) (values x (fx+ x 1) (fx+ x 2) (fx+ x 3) (fx+ x 4) (fx+ x 5) (fx+ x 6) (fx+ x 7)))",
    "(defun p5-mv-tco (n a b) (if (fx= n 0) (values a b (fx+ a b)) (p5-mv-tco (fx- n 1) b (fx+ a b))))",
    "(defun p5-mv-catch (k) (catch-return (progn (if (fx= k 1) (return-val (values 11 22 33)) nil) (values 44 55 66))))",
    "(defun p5-prod6-mv (a b c d e f) (values (fx+ a b) (fx+ c d) (fx+ e f) f))",
    "(defun p5-prod6-one (a b c d e f) (fx+ (fx+ a b) (fx+ (fx+ c d) (fx+ e (fx* f 100)))))",
    "(defun p5-prod8-mv (a b c d e f g h) (values (fx+ a f) (fx+ g h) f h))",
    "(defun p5-mv ()",
    "  (list",
    "    (mv-let (a b c) (p5-ret2 10 3) (list a b c))",
    "    (mv-let (a b) (values) (list a b))",
    "    (mv-let (a b) (let ((x (p5-ret2 10 3))) 99) (list a b))",
    "    (mv-let (v0 v1 v2 v3 v4 v5 v6 v7 v8) (p5-ret8 10) (list v0 v1 v2 v3 v4 v5 v6 v7 v8))",
    "    (mv-let (x y z) (p5-mv-tco 8 1 2) (list x y z))",
    "    (mv-let (x y z) (p5-mv-catch 1) (list x y z))",
    "    (mv-let (x y z) (p5-mv-catch 0) (list x y z))",
    "    (let ((f (lambda (u) (values (fx* u 2) (fx* u 3)))))",
    "      (mv-let (p q) (funcall f 7) (mv-let (r s) (apply f '(9)) (list p q r s))))",
    "    (mv-let (x y z w) (p5-prod6-mv 1 2 3 4 5 99) (list x y z w))",
    "    (mv-let (x y) (p5-prod6-one 1 2 3 4 5 7) (list x y))",
    "    (mv-let (p q r s) (p5-prod8-mv 10 20 30 40 50 60 70 80) (list p q r s))))",
    "(defun p5-fx (a b)",
    "  (list (fx+ a b) (fx- a b) (fx- a) (fx* a b) (fx/ a b) (fxmod a b)",
    "        (fxand a b) (fxor a b) (fxxor a b) (fxshl a 3) (fxshr a 2)",
    "        (fxshl a (fxand b 7)) (fxshr a (fxand b 7))",
    "        (if (fx< a b) 1 0) (if (fx<= a b) 1 0) (if (fx= a b) 1 0)",
    "        (funcall fx- a) (funcall fx- a b) (funcall fx/ a b) (funcall fxmod a b)))",
    "(defun p5-case-i (k) (case k ((-2 -1) \"neg\") (0 \"z\") (1 \"one\") (3 \"three\") (5 \"five\") (else \"other\")))",
    "(defun p5-case-s (s) (case s ((a b) 1) (\"hi\" 2) (t 9)))",
    "(defun p5-case () (list (p5-case-i -2) (p5-case-i 0) (p5-case-i 2) (p5-case-i 5) (p5-case-i \"x\") (p5-case-s 'b) (p5-case-s \"hi\") (p5-case-s 'z)))",
    "(defun p5-map-build (i n m) (if (fx>= i n) m (p5-map-build (fx+ i 1) n (map-put m (string-append \"k\" (number-to-string i)) (list i (fx* i i))))))",
    "(defun p5-map-build-rev (i m) (if (fx< i 0) m (p5-map-build-rev (fx- i 1) (map-put m (string-append \"k\" (number-to-string i)) (list i (fx* i i))))))",
    "(defun p5-map (n)",
    "  (let* ((m0 (make-map)) (m1 (p5-map-build 0 n m0)) (m1r (p5-map-build-rev (fx- n 1) m0))",
    "         (m2 (map-put (map-put (map-put (map-del m1 \"k0\") \"nil-v\" nil) #(1 2) 888) '(p q) 999))",
    "         (m3 (map-put m0 m1 \"nested-ok\")))",
    "    (list (mapp m0) (mapp '(1)) (map-len m0) (map-len m1) (map-len m2)",
    "          (equal m1 m1r) (equal m1 m2)",
    "          (map-has m1 \"k0\") (map-has m2 \"k0\") (map-has m2 \"nil-v\") (map-get m2 \"nil-v\")",
    "          (map-get m2 \"k1\") (map-get m2 #(1 2)) (map-get m2 '(p q)) (map-get m3 m1r)",
    "          (length (map-keys m2)) (format-sexp m0) (format-sexp m1))))",
    "(defun p5-bytes-str () !fs",
    "  (let* ((raw (bytes-concat (list (bytes-byte 65) \"bc\" (bytes-u32 0) (bytes-u64 287454020))))",
    "         (s (bytes-patch-u32 raw 3 1145258561)))",
    "    (list (string-length raw) (string-length s) (char-code-at raw 3) (char-code-at s 3)",
    "          (substring s 0 7) (char-code-at s 0) (char-code-at s -1)",
    "          (string-eq-at \"abcdefghijklmnop\" 0 \"abcdefghijkl\")",
    "          (string-find \"hello world\" \"world\" 0)",
    "          (string-find \"hello world\" \"zzz\" 0)",
    "          (string-join '(\"x\" \"yy\" \"z\") \"-\")",
    al_cat("          (bytes-write-file s \"", bytes_out, "\" 493))))")
  ), "\n");
}

/// Verify every Phase 5 dialect call produces identical expected output across AOT, GC64K, W^X JIT, and reference evaluator.
// effects: (!fs-ro !exec)
[[nodiscard]] AlVal xat_check_p5_calls(auto comp, auto eval_bin, auto lp, auto bp, auto calls) {
  if (al_is_null(calls)) {
    return nullptr;
  } else {
    const auto c = al_head(calls);
    const auto fn = al_head(c);
    const auto astr = al_head(al_tail(c));
    const auto exp_ = al_nth(int64_t{2}, c);
    const auto [ok1, out1, err1] = xat_exec_check(al_list(bp, "--call", fn, "--args", astr), "", al_cat("P5 AOT ", fn));
    if (al_is_null(ok1) || (!(al_equal(xat_trim(out1), exp_)))) {
      return al_cat("Phase5 AOT ", fn, astr, " mismatch:\n  GOT=", xat_trim(out1), "\n  EXP=", exp_);
    } else {
      const auto [ok2, out2, err2] = xat_exec_check(
        al_list(bp, "--gc-size", "65536", "--call", fn, "--args", astr),
        "",
        al_cat("P5 GC64K ", fn)
      );
      if (al_is_null(ok2) || (!(al_equal(xat_trim(out2), exp_)))) {
        return al_cat("Phase5 GC64K ", fn, astr, " mismatch:\n  GOT=", xat_trim(out2), "\n  EXP=", exp_);
      } else {
        const auto [ok3, out3, err3] = xat_exec_check(
          al_list(comp, "--jit-aln", lp, "--call", fn, "--args", astr),
          "",
          al_cat("P5 JIT ", fn)
        );
        if (al_is_null(ok3) || (!(al_equal(xat_trim(out3), exp_)))) {
          return al_cat("Phase5 JIT ", fn, astr, " mismatch:\n  GOT=", xat_trim(out3), "\n  EXP=", exp_);
        } else {
          return al_or(
            xat_oracle_check(eval_bin, lp, fn, astr, exp_, al_cat("Phase5 ", fn)),
            [&]() -> AlVal {
              return xat_check_p5_calls(comp, eval_bin, lp, bp, al_tail(calls));
            }
          );
        }
      }
    }
  }
}

/// Phase 5 dialect check: compile and cross-verify pure dialect builtins and `bytes-write-file` mode 0755.
// effects: (!fs !exec)
[[nodiscard]] AlVal xat_run_phase5_dialect(auto comp, auto eval_bin, auto td) {
  const auto bytes_out = xat_path_join(td, "p5_bytes_out.bin");
  const auto lp = xat_put_file(td, "p5_dialect.aln", xat_p5_dialect_src(bytes_out));
  const auto bp = xat_path_join(td, "p5_dialect_elf");
  return al_or(
    xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", lp, bp, "Phase5 dialect"),
    [&]() -> AlVal {
      return al_or(
        xat_check_p5_calls(
          comp,
          eval_bin,
          lp,
          bp,
          al_list(
            al_list(
              "p5-vec",
              "(#(10 20 30))",
              "(t t nil 3 4 3 30 3 99 77 t nil \"#(foo #(1 \\\"bar\\\") (x y))\" \"(#(10 20 30) #())\")"
            ),
            al_list(
              "p5-mv",
              "()",
              "((13 7 nil) (nil nil) (99 nil) (10 11 12 13 14 15 16 17 nil) (55 89 144) (11 22 33) (44 55 66) (14 21 18 27) (3 7 104 99) (715 nil) (70 150 60 80))"
            ),
            al_list(
              "p5-fx",
              "(-17 5)",
              "(-12 -22 17 -85 -4 3 5 -17 -22 -136 -5 -544 -1 1 1 0 17 -22 -4 3)"
            ),
            al_list(
              "p5-fx",
              "(17 -5)",
              "(12 22 -17 -85 -4 -3 17 -5 -22 136 4 136 2 0 0 0 -17 22 -4 -3)"
            ),
            al_list("p5-case", "()", "(\"neg\" \"z\" \"other\" \"five\" \"other\" 1 2 9)"),
            al_list(
              "p5-map",
              "(150)",
              "(t nil 0 150 152 t nil t nil t nil (1 1) 888 999 \"nested-ok\" 152 \"#<map:0>\" \"#<map:150>\")"
            ),
            al_list("p5-bytes-str", "()", "(15 15 0 65 \"AbcABCD\" 65 0 t 6 -1 \"x-yy-z\" t)")
          )
        ),
        [&]() -> AlVal {
          return [&]() -> AlVal {
            const auto st = al_sys_stat(bytes_out);
            if (al_is_null(st) || (!((al_nth(int64_t{2}, st) & int64_t{511}) == int64_t{493}))) {
              return "Phase5 bytes-write-file mode != 0o755 (493)";
            } else {
              return nullptr;
            }
          }();
        }
      );
    }
  );
}

/// Verify pure-by-default compilation rejects legacy imperative constructs (`defvar`, `setq`, `while`, `!pure`) with expected errors.
// effects: (!fs !exec)
[[nodiscard]] AlVal xat_check_pure_rejects(auto comp, auto td, auto cases) {
  if (al_is_null(cases)) {
    return nullptr;
  } else {
    const auto c = al_head(cases);
    const auto lbl = al_head(c);
    const auto src = al_head(al_tail(c));
    const auto tok = al_nth(int64_t{2}, c);
    const auto lp = xat_put_file(td, al_cat("p5_bad_", lbl, ".aln"), src);
    const auto bp = xat_path_join(td, al_cat("p5_bad_", lbl, "_elf"));
    const auto res = al_sys_exec(al_list(
      comp,
      "--call",
      "xa-compile-air-m4b-elf-packed",
      "--aln-file-arg",
      lp,
      "--out-elf",
      bp
    ), "");
    const auto rc = al_head(res);
    const auto err = al_nth(int64_t{2}, res);
    if ((rc == int64_t{0}) || (!(al_truthy(xat_contains(err, tok))))) {
      return al_cat("Phase5 pure-by-default did not reject ", lbl, " (want ", tok, "): rc=", al_str(rc), " err=", err);
    } else {
      return xat_check_pure_rejects(comp, td, al_tail(cases));
    }
  }
}

/// Phase 5 tooling check: verify `--shake`, `--profile`, `xa-jit-call` GC evacuation, and `--compile-daemon`.
// effects: (!fs !exec)
[[nodiscard]] AlVal xat_run_phase5_tools(auto comp, auto td) {
  const auto sh_lp = xat_put_file(
    td,
    "p5_shake.aln",
    "(export entry)\n(defun-local loop-sum (n acc) (if (<= n 0) acc (loop-sum (- n 1) (+ acc n))))\n(defun dead-fn (x) \"DEAD_SHAKEN_MARKER\")\n(defun entry (n) (loop-sum (+ n 0) 0))\n"
  );
  const auto sh_bp = xat_path_join(td, "p5_shake_elf");
  const auto pr_bp = xat_path_join(td, "p5_prof_elf");
  const auto jc_lp = xat_path_join(td, "p5_jitcall.aln");
  const auto dm_lp = xat_path_join(td, "p5_dm.aln");
  const auto dm_bp = xat_path_join(td, "p5_dm_elf");
  return al_or(
    xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", sh_lp, sh_bp, "Phase5 --shake"),
    [&]() -> AlVal {
      return [&]() -> AlVal {
        const auto [ok1, out1, err1] = xat_exec_check(
          al_list(sh_bp, "--call", "entry", "--args", "(100)"),
          "",
          "Phase5 shaken entry"
        );
        if (al_is_null(ok1) || (!(al_equal(xat_trim(out1), "5050")))) {
          return al_cat("Phase5 shaken entry mismatch: ", out1);
        } else {
          const auto r_dead = al_sys_exec(al_list(sh_bp, "--call", "dead-fn", "--args", "(1)"), "");
          if (al_head(r_dead) == int64_t{0}) {
            return "Phase5 shaken dead-fn should fail!";
          } else if (al_truthy(xat_contains(al_read_file(sh_bp), "DEAD_SHAKEN_MARKER"))) {
            return "Phase5 DEAD_SHAKEN_MARKER still in shaken binary!";
          } else {
            return xat_bind_ok(
              okp(outp, errp),
              xat_exec_check(
                al_list(
                  comp,
                  "--call",
                  "xa-compile-air-m4b-elf-full-prof",
                  "--aln-file-arg",
                  sh_lp,
                  "--args",
                  "(\"all\" t t t nil nil nil)",
                  "--out-elf",
                  pr_bp
                ),
                "",
                "Phase5 --profile"
              ),
              [&]() -> AlVal {
                const auto [ok2, out2, err2] = xat_exec_check(
                  al_list(pr_bp, "--profile", "--call", "entry", "--args", "(200)"),
                  "",
                  "Phase5 profile run"
                );
                if (al_is_null(ok2) ||
                  (!(al_equal(xat_trim(out2), "20100"))) ||
                  (!(al_truthy(xat_contains(err2, "PROFILE_TOP:")))) ||
                  (!(al_truthy(xat_contains(err2, "loop-sum calls=1 "))))) {
                  return al_cat("Phase5 --profile mismatch out=", out2, " err=", err2);
                } else {
                  (void)(al_write_file(jc_lp, al_cat("(defun churn-jc (i g) (if (fx< i 3000) (churn-jc (fx+ i 1) (cons i g)) g))\n", "(defun run-jc () !jit (let ((r (xa-jit-call '((defun mk (n) (list (fx+ n 1) \"jit-evac-ok\" (vec \"vstr\" n) (map-put (make-map) 'k n)))) \"mk\" '(41))) (_c (churn-jc 0 nil))) (list (nth 0 r) (nth 1 r) (nth 2 r) (map-get (nth 3 r) 'k))))\n")));
                  const auto [ok3, out3, err3] = xat_exec_check(
                    al_list(comp, "--gc-size", "65536", "--jit-aln", jc_lp, "--call", "run-jc"),
                    "",
                    "Phase5 xa-jit-call"
                  );
                  if (al_is_null(ok3) || (!(al_equal(xat_trim(out3), "(42 \"jit-evac-ok\" #(\"vstr\" 41) 41)")))) {
                    return al_cat("Phase5 xa-jit-call evac mismatch: ", out3);
                  } else {
                    (void)(al_write_file(dm_lp, "(defun sq (x) (fx* x x))\n"));
                    const auto [ok4, out4, err4] = xat_exec_check(
                      al_list(comp, "--compile-daemon"),
                      al_cat("file\t", dm_lp, "\t", dm_bp, "\nquit\n"),
                      "Phase5 --compile-daemon"
                    );
                    if (al_is_null(ok4) || (!(al_truthy(xat_contains(out4, al_cat("OK ", dm_bp)))))) {
                      return al_cat("Phase5 --compile-daemon failed: ", out4);
                    } else {
                      const auto [ok5, out5, err5] = xat_exec_check(
                        al_list(dm_bp, "--call", "sq", "--args", "(11)"),
                        "",
                        "Phase5 daemon binary"
                      );
                      if (al_is_null(ok5) || (!(al_equal(xat_trim(out5), "121")))) {
                        return al_cat("Phase5 daemon sq(11) mismatch: ", out5);
                      } else {
                        return nullptr;
                      }
                    }
                  }
                }
              }()
            );
          }
        }
      }();
    }
  );
}

/// Return the Phase 5 actor fixture covering spawn/send/recv/monitor, 2500-hop ring, nested closure capture safety, and 1MiB zero-copy.
[[nodiscard]] AlVal xat_p5_actors_src() {
  return al_string_join(al_list(
    "(defun p5-worker-sq (parent id n) !actors (send parent (vec id (self) (map-put (map-put (make-map) 'id id) 'val (* n n)))))",
    "(defun p5-collect (k acc) !actors (if (fx<= k 0) acc (p5-collect (fx- k 1) (cons (recv) acc))))",
    "(defun p5-sum-vals (xs acc) (if (null xs) acc (p5-sum-vals (cdr xs) (+ acc (map-get (vec-ref (car xs) 2) 'val)))))",
    "(defun p5-actors () (!net !actors)",
    "  (let* ((me (self))",
    "         (p1 (spawn p5-worker-sq (list me 1 11)))",
    "         (p2 (spawn p5-worker-sq (list me 2 12)))",
    "         (p3 (spawn p5-worker-sq (list me 3 13)))",
    "         (p4 (spawn p5-worker-sq (list me 4 14)))",
    "         (res (p5-collect 4 nil))",
    "         (to0 (recv-timeout 10))",
    "         (mon-dead (progn (monitor (make-pid 0 99999)) (recv)))",
    "         (p5 (spawn (lambda (par) (progn (recv) (send par 'hi-mon))) (list me)))",
    "         (_m (monitor p5)) (_go (send p5 'go))",
    "         (mA (recv)) (mB (recv))",
    "         (got-hi (or (equal mA 'hi-mon) (equal mB 'hi-mon)))",
    "         (got-down (or (and (pairp mA) (eq (car mA) 'down) (eq (nth 2 mA) 'normal))",
    "                       (and (pairp mB) (eq (car mB) 'down) (eq (nth 2 mB) 'normal))))",
    "         (_s (send me 'queued))",
    "         (to1 (recv-timeout 50)))",
    "    (list (pidp me) (pidp p1) (pidp 42) (p5-sum-vals res 0) to0",
    "          (list (car mon-dead) (nth 2 mon-dead)) got-hi got-down to1)))",
    "(defun p5-ring-hop (next rem) !actors (if (fx<= rem 0) nil (let ((x (recv))) (send next (fx+ x 1)) (p5-ring-hop next (fx- rem 1)))))",
    "(defun p5-ring-drv (t0 k acc) !actors (if (fx<= k 0) acc (progn (send t0 acc) (p5-ring-drv t0 (fx- k 1) (recv)))))",
    "(defun p5-ring () !actors (let* ((me (self)) (p (spawn p5-ring-hop (list me 2500)))) (p5-ring-drv p 2500 0)))",
    "(defun p5-capture-list (n acc)",
    "  (if (fx<= n 0) acc (p5-capture-list (fx- n 1) (cons n acc))))",
    "(defun p5-capture-grandchild (me a holder) !actors",
    "  (recv)",
    "  (send me (list (eq a (at holder 0)) (car a) (len (p5-capture-list 12000 nil)))))",
    "(defun p5-capture-nested () !actors",
    "  (let* ((me (self)) (a (p5-capture-list 6000 nil)) (holder (vec a))",
    "         (p (spawn (lambda ()",
    "              (recv)",
    "              (send me (spawn (lambda () (p5-capture-grandchild me a holder)) nil))) nil)))",
    "    (monitor p) (send p 'go)",
    "    (let ((child (recv-timeout 2000)) (down (recv-timeout 2000)))",
    "      (if (and (eq (car child) 'ok) (pidp (cdr child)) (eq (nth 3 down) 'normal))",
    "        (progn (send (cdr child) 'go) (recv-timeout 2000))",
    "        (list child down)))))",
    "(defun p5-capture-repeat (n a holder) !actors",
    "  (if (fx<= n 0) 'capture-ok",
    "    (let* ((me (self)) (p (spawn (lambda ()",
    "              (recv) (send me (eq a (at holder 0)))) nil)))",
    "      (monitor p) (send p 'go)",
    "      (let ((same (recv-timeout 2000)) (down (recv-timeout 2000)))",
    "        (if (and (equal same '(ok . t)) (eq (nth 3 down) 'normal))",
    "          (p5-capture-repeat (fx- n 1) a holder)",
    "          (list same down))))))",
    "(defun p5-capture-decode () !actors",
    "  (let* ((me (self)) (a (p5-capture-list 1000 nil)) (holder (vec a))",
    "         (args (p5-capture-list 14000 nil)))",
    "    (spawn (lambda (xs)",
    "      (send me (list (eq a (at holder 0)) (car a) (len xs) (at xs 13999))))",
    "      (list args))",
    "    (recv-timeout 2000)))",
    "(defun p5-statm-space (s i)",
    "  (if (fx= (at s i) 32) i (p5-statm-space s (fx+ i 1))))",
    "(defun p5-vm-pages () !fs-ro",
    "  (let ((s (read-file \"/proc/self/statm\"))) (int (sub s 0 (p5-statm-space s 0)))))",
    "(defun p5-captures () (!actors !fs-ro)",
    "  (let* ((nested (p5-capture-nested)) (decoded (p5-capture-decode))",
    "         (a (p5-capture-list 4500 nil)) (holder (vec a))",
    "         (warm (p5-capture-repeat 5 a holder)) (_ (recv-timeout 20)) (before (p5-vm-pages))",
    "         (repeat (p5-capture-repeat 180 a holder)) (_ (recv-timeout 20))",
    "         (growth (fx- (p5-vm-pages) before)))",
    "    (list nested decoded warm repeat (fx< growth 4096))))",
    "(defun p5-dbl (s k) (if (fx<= k 0) s (p5-dbl (string-append s s) (fx- k 1))))",
    "(defun p5-echo-bin (par) !actors (let ((b (recv))) (send par (list (string-length b) (char-code-at b 0) (char-code-at b -1) b))))",
    "(defun p5-zerocopy () !actors",
    "  (let* ((me (self)) (big (p5-dbl \"ABCDEFGH\" 17)) (_ (send me big)) (sb (recv))",
    "         (w1 (spawn p5-echo-bin (list me))) (w2 (spawn p5-echo-bin (list me))))",
    "    (send w1 sb) (send w2 sb)",
    "    (let* ((r1 (recv)) (r2 (recv)) (b1 (nth 3 r1)) (b2 (nth 3 r2)))",
    "      (list (car r1) (cadr r1) (nth 2 r1) (eq sb b1) (eq b1 b2) (equal b1 big)))))"
  ), "\n");
}

/// Background actor spawning a JIT Node-1 TCP server process and forwarding its exit result to the test coordinator.
// effects: (!actors !exec)
[[nodiscard]] AlVal xat_tcp_n1_worker(auto parent, auto comp, auto n1_lp) {
  return al_send(parent, al_sys_exec(al_list(comp, "--jit-aln", n1_lp, "--call", "run-n1"), ""));
}

/// Run a two-process TCP exchange: spawn the JIT node 1 from `n1-lp`, run the node 2 binary `n2-bp`, and require
/// both to exit 0 with node 2 printing `exp-n2` and node 1 printing `bye`; returns nil or a labeled error.
// effects: (!actors !exec)
[[nodiscard]] AlVal xat_tcp_pair_run(auto comp, auto n1_lp, auto n2_bp, auto exp_n2, auto label) {
  const auto me = al_self();
  [[maybe_unused]] const auto _w = al_spawn(xat_tcp_n1_worker, al_list(me, comp, n1_lp));
  const auto early = recv_timeout(int64_t{750});
  if (!al_is_null(early)) {
    return al_cat(label, " TCP Node1 exited prematurely: ", al_format_sexp(early));
  } else {
    const auto r_n2 = al_sys_exec(al_list(n2_bp, "--call", "run-n2"), "");
    const auto m_n1 = recv_timeout(int64_t{15000});
    if (al_is_null(m_n1)) {
      return al_cat(label, " TCP Node1 timed out!");
    } else {
      const auto r_n1 = al_tail(m_n1);
      if (!(al_head(r_n1) == int64_t{0})) {
        return al_cat(label, " TCP Node1 rc=", al_str(al_head(r_n1)), " err=", al_nth(int64_t{2}, r_n1));
      } else if (!(al_head(r_n2) == int64_t{0})) {
        return al_cat(label, " TCP Node2 rc=", al_str(al_head(r_n2)), " err=", al_nth(int64_t{2}, r_n2));
      } else if (!(al_equal(xat_trim(al_head(al_tail(r_n2))), exp_n2))) {
        return al_cat(label, " TCP Node2 mismatch: ", al_head(al_tail(r_n2)));
      } else if (!(al_equal(xat_trim(al_head(al_tail(r_n1))), "bye"))) {
        return al_cat(label, " TCP Node1 stdout mismatch: ", al_head(al_tail(r_n1)));
      } else {
        return nullptr;
      }
    }
  }
}

/// Run the closure-capture GC/VM-growth actor check under 64KB GC to verify captures survive parent exit without leaking memory.
// effects: !exec
[[nodiscard]] AlVal xat_check_p5_actor_captures(auto bin) {
  return xat_bind_ok(
    ok(out, err),
    xat_exec_check(
      al_list(bin, "--gc-size", "65536", "--call", "p5-captures"),
      "",
      "Phase5 closure captures"
    ),
    [&]() -> AlVal {
      if (al_equal(xat_trim(out), "((ok t 1 12000) (ok t 1 14000 14000) capture-ok capture-ok t)")) {
        return nullptr;
      } else {
        return al_cat("Phase5 closure captures mismatch: ", out);
      }
    }()
  );
}

/// Phase 5 actors & distributed TCP check: verify local actors, ring, zero-copy binaries, and 2-process TCP remote JIT.
// effects: (!io !fs !exec !actors)
[[nodiscard]] AlVal xat_run_phase5_actors_tcp(auto comp, auto eval_bin, auto td) {
  const auto act_lp = xat_put_file(td, "p5_actors.aln", xat_p5_actors_src());
  const auto act_bp = xat_path_join(td, "p5_actors_elf");
  return al_or(
    xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", act_lp, act_bp, "Phase5 actors"),
    [&]() -> AlVal {
      return al_or(
        xat_check_p5_calls(
          comp,
          eval_bin,
          act_lp,
          act_bp,
          al_list(al_list("p5-actors", "()", "(t t nil 630 nil (down noproc) t t (ok . queued))"))
        ),
        [&]() -> AlVal {
          return al_or(
            xat_check_p5_actor_captures(act_bp),
            [&]() -> AlVal {
              return [&]() -> AlVal {
                const auto [ok_r, out_r, err_r] = xat_exec_check(
                  al_list(act_bp, "--gc-size", "65536", "--call", "p5-ring"),
                  "",
                  "Phase5 p5-ring"
                );
                if (al_is_null(ok_r) || (!(al_equal(xat_trim(out_r), "2500")))) {
                  return al_cat("Phase5 p5-ring mismatch: ", out_r);
                } else {
                  const auto [ok_z, out_z, err_z] = xat_exec_check(
                    al_list(act_bp, "--gc-size", "65536", "--call", "p5-zerocopy"),
                    "",
                    "Phase5 p5-zerocopy"
                  );
                  if (al_is_null(ok_z) || (!(al_equal(xat_trim(out_z), "(1048576 65 72 t t t)")))) {
                    return al_cat("Phase5 p5-zerocopy mismatch: ", out_z);
                  } else {
                    const auto base = (int64_t{29500} + al_mod(al_sys_time_ns(), int64_t{3000}));
                    const auto p1_s = al_str(base);
                    const auto p2_s = al_str((base + int64_t{1}));
                    const auto n1_lp = xat_put_file(
                      td,
                      "p5_n1.aln",
                      al_cat("(defun run-n1 () (!net !actors !jit) (progn (node-listen 1 ", p1_s, ") ", "(let* ((msg (recv)) (rpid (nth 0 msg)) (rport (nth 1 msg)) ", "(code (nth 2 msg)) (fn (nth 3 msg)) (pay (nth 4 msg)) ", "(ans (xa-jit-call code fn (list pay)))) ", "(node-connect 2 \"127.0.0.1\" rport) ", "(send rpid (list 'dist-ok (self) ans)) (recv))))\n")
                    );
                    const auto n2_lp = xat_put_file(
                      td,
                      "p5_n2.aln",
                      al_cat("(defun run-n2 () (!net !actors) (progn (node-listen 2 ", p2_s, ") ", "(node-connect 1 \"127.0.0.1\" ", p1_s, ") ", "(node-connect 1 \"127.0.0.1\" ", p1_s, ") ", "(let* ((rm (make-pid 1 1)) ", "(code '((defun rev (m) (list (map-get m 'k) (* (map-get m 'n) 2) (f64-vecp (map-get m 'fv)) (len (map-get m 'fv)) (f64->int (f64-vec-sum (map-get m 'fv))) (f64-vecp (map-get m 'fv0)) (len (map-get m 'fv0)) (len (map-get m 'big)))))) ", "(m (map-put (map-put (map-put (map-put (map-put (make-map) 'k 'tcp) 'n 1000000000000000000000000000000) 'fv (f64-vec-from-list (list (f64/ (f64 3) (f64 2)) (f64/ (f64 5) (f64 2))))) 'fv0 (f64-vec-from-list nil)) 'big (u8-vec-make 4194304 65)))) ", "(send rm (list (self) ", p2_s, " code \"rev\" m)) ", "(let ((ans (recv))) (send rm 'bye) ans))))\n")
                    );
                    const auto n2_bp = xat_path_join(td, "p5_n2_elf");
                    return al_or(
                      xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", n2_lp, n2_bp, "Phase5 n2"),
                      [&]() -> AlVal {
                        return xat_tcp_pair_run(
                          comp,
                          n1_lp,
                          n2_bp,
                          "(dist-ok #<pid:1.1> (tcp 2000000000000000000000000000000 t 2 4 t 0 4194304))",
                          "Phase5"
                        );
                      }
                    );
                  }
                }
              }();
            }
          );
        }
      );
    }
  );
}

/// Convert a 0..15 nibble to an uppercase hex digit for `/proc/net/tcp` port matching.
[[nodiscard]] AlVal xat_sec_net_hexd(auto n) {
  return al_sub("0123456789ABCDEF", n, al_fx_add(n, int64_t{1}));
}

/// Format a 16-bit TCP port as 4 uppercase hex digits matching `/proc/net/tcp`.
[[nodiscard]] AlVal xat_sec_net_hex4(auto n) {
  return al_cat(xat_sec_net_hexd((al_shr(n, int64_t{12}) & int64_t{15})), xat_sec_net_hexd((al_shr(n, int64_t{8}) & int64_t{15})), xat_sec_net_hexd((al_shr(n, int64_t{4}) & int64_t{15})), xat_sec_net_hexd((n & int64_t{15})));
}

/// Return the SecNet TCP actor listener/client fixture collecting all received messages up to `"good"`.
[[nodiscard]] AlVal xat_sec_net_src() {
  return al_string_join(al_list(
    "(def sec-net-drain (acc) !actors",
    "  (let ((m (recv-timeout 400)))",
    "    (if (null m) (reverse acc) (sec-net-drain (cons (cdr m) acc)))))",
    "(def sec-net-loop (acc ms) !actors",
    "  (let ((m (recv-timeout ms)))",
    "    (if (null m)",
    "      (reverse acc)",
    "      (if (equal (cdr m) \"good\")",
    "        (sec-net-drain (cons (cdr m) acc))",
    "        (sec-net-loop (cons (cdr m) acc) ms)))))",
    "(def sec-net-srv (port ms) (!net !actors) (progn (node-listen 7 port) (sec-net-loop nil ms)))",
    "(def sec-net-cli (tag port) (!net !actors)",
    "  (progn (node-connect 7 \"127.0.0.1\" port) (send (make-pid 7 1) tag) (recv-timeout 300) 1))"
  ), "\n");
}

/// Build an `env` command invoking a binary with controlled `ALIEN_NODE_COOKIE` and cleared/overridden `ALIEN_NODE_BIND`.
[[nodiscard]] AlVal xat_sec_net_argv(auto cookie, auto extra, auto bin, auto args) {
  return al_cons("/usr/bin/env", al_cons("-u", al_cons("ALIEN_NODE_BIND", al_cons(al_cat("ALIEN_NODE_COOKIE=", cookie), al_append(extra, al_cons(bin, args))))));
}

/// Actor wrapper executing a SecNet server or fake peer subprocess and sending its tagged result back.
// effects: (!actors !exec)
[[nodiscard]] AlVal xat_sec_net_srv_worker(auto parent, auto tag, auto argv) {
  return al_send(parent, al_list(tag, al_sys_exec(argv, "")));
}

/// Actor opening a raw TCP connection that reads the challenge and stays idle to verify the ~5s handshake timeout.
// effects: (!io !exec !actors)
[[nodiscard]] AlVal xat_sec_net_idle_worker(auto parent, auto port) {
  const auto t0 = al_sys_time_ns();
  const auto res = al_sys_exec(al_list(
    "/bin/bash",
    "-c",
    al_cat("exec 3<>/dev/tcp/127.0.0.1/", al_str(port), "; head -c 40 <&3 >/dev/null; read -t 12 -n 1 -u 3 x; exit $?")
  ), "");
  return al_send(parent, al_list(al_sym("idle"), al_list(al_head(res), xat_ms_since(t0))));
}

/// Inject an unauthenticated raw actor frame over `/dev/tcp` to verify listeners drop unauthenticated payloads.
// effects: !exec
[[nodiscard]] AlVal xat_sec_net_inject(auto port) {
  return al_sys_exec(al_list(
    "/bin/bash",
    "-c",
    al_cat("exec 3<>/dev/tcp/127.0.0.1/", al_str(port), "; ", "printf '\\x45\\x00\\x00\\x00\\x01\\x00\\x00\\x00\\x07\\x00\\x00\\x00\\x03\\x40\\x00\\x00\\x00INJECTED-FROM-NETWORK-0123456789abcdefghijklmnopqrstuvwxyzABCDEF' >&3; sleep 0.3")
  ), "");
}

/// Invoke the compiled SecNet client with a given cookie, tag, and port.
// effects: !exec
[[nodiscard]] AlVal xat_sec_net_client(auto bin, auto cookie, auto tag, auto port) {
  return al_sys_exec(xat_sec_net_argv(
    cookie,
    nullptr,
    bin,
    al_list("--call", "sec-net-cli", "--args", al_cat("(\"", tag, "\" ", al_str(port), ")"))
  ), "");
}

/// Invoke the reference evaluator's SecNet client with a given cookie, tag, and port.
// effects: !exec
[[nodiscard]] AlVal xat_sec_net_eval_client(auto eval_bin, auto lp, auto cookie, auto tag, auto port) {
  return al_sys_exec(xat_sec_net_argv(
    cookie,
    nullptr,
    eval_bin,
    al_list(
      "--eval-file",
      lp,
      "--call",
      "sec-net-cli",
      "--args",
      al_cat("(\"", tag, "\" ", al_str(port), ")")
    )
  ), "");
}

/// Fire raw-frame injection, wrong-cookie, and wrong-length-cookie attack attempts at a SecNet listener.
// effects: !exec
[[nodiscard]] AlVal xat_sec_net_battery(auto bin, auto port, auto ck) {
  [[maybe_unused]] const auto _a = xat_sec_net_inject(port);
  [[maybe_unused]] const auto _b = xat_sec_net_client(bin, al_cat(ck, "B"), "bad-cookie", port);
  [[maybe_unused]] const auto _c = xat_sec_net_client(bin, al_cat(ck, "AA"), "bad-length", port);
  return true;
}

/// Check whether `/proc/net/tcp` text contains every expected listening socket entry.
[[nodiscard]] AlVal xat_sec_net_all_in(auto txt, auto keys) {
  if (al_is_null(keys)) {
    return true;
  } else if (al_truthy(xat_contains(txt, al_head(keys)))) {
    return xat_sec_net_all_in(txt, al_tail(keys));
  } else {
    return nullptr;
  }
}

/// Poll `/proc/net/tcp` until all expected test listeners enter LISTEN state (or retries expire).
// effects: !exec
[[nodiscard]] AlVal xat_sec_net_wait_listen(auto keys, auto n) {
  if (n <= int64_t{0}) {
    return nullptr;
  } else {
    const auto txt = al_head(al_tail(al_sys_exec(al_list("/bin/cat", "/proc/net/tcp"), "")));
    if (al_truthy(xat_sec_net_all_in(txt, keys))) {
      return txt;
    } else {
      (void)(al_sys_exec(al_list("sleep", "0.1"), ""));
      return xat_sec_net_wait_listen(keys, al_fx_sub(n, int64_t{1}));
    }
  }
}

/// Check whether all required worker tags have reported back into the accumulator alist.
[[nodiscard]] AlVal xat_sec_net_have_all(auto needs, auto acc) {
  if (al_is_null(needs)) {
    return true;
  } else if (al_is_null(al_assoc(al_head(needs), acc))) {
    return nullptr;
  } else {
    return xat_sec_net_have_all(al_tail(needs), acc);
  }
}

/// Receive tagged worker results until every expected tag arrives or the 30s timeout expires.
// effects: !actors
[[nodiscard]] AlVal xat_sec_net_collect(auto needs, auto acc) {
  if (al_truthy(xat_sec_net_have_all(needs, acc))) {
    return acc;
  } else {
    const auto m = recv_timeout(int64_t{30000});
    if (al_is_null(m)) {
      return acc;
    } else {
      return xat_sec_net_collect(needs, al_cons(al_tail(m), acc));
    }
  }
}

/// Verify a SecNet listener exited cleanly and delivered solely the single authenticated `"good"` message.
[[nodiscard]] AlVal xat_sec_net_srv_ok(auto acc, auto tag) {
  const auto e = al_assoc(tag, acc);
  if (al_is_null(e)) {
    return al_cat("SecNet ", al_str(tag), " server never finished");
  } else {
    const auto res = al_head(al_tail(e));
    if (!(al_head(res) == int64_t{0})) {
      return al_cat("SecNet ", al_str(tag), " server rc=", al_str(al_head(res)), " err=", xat_trunc(al_nth(int64_t{2}, res), int64_t{200}));
    } else if (al_equal(xat_trim(al_head(al_tail(res))), "(\"good\")")) {
      return nullptr;
    } else {
      return al_cat("SecNet ", al_str(tag), " delivered ", xat_trunc(al_head(al_tail(res)), int64_t{200}), " (expected only the authenticated message)");
    }
  }
}

/// Verify `node-listen` and `node-connect` reject missing/short cookies and invalid `ALIEN_NODE_BIND` addresses.
// effects: (!fs-ro !exec)
[[nodiscard]] AlVal xat_sec_net_neg(auto bin, auto eval_bin, auto lp) {
  const auto arg = al_list("--call", "sec-net-srv", "--args", "(29990 100)");
  const auto carg = al_list("--call", "sec-net-cli", "--args", "(\"x\" 29990)");
  return xat_first_err(
    al_list(
      xat_expect_fail_tokens(
        al_cons("/usr/bin/env", al_cons("-u", al_cons("ALIEN_NODE_COOKIE", al_cons(bin, arg)))),
        al_list("ALIEN_NODE_COOKIE"),
        "SecNet node-listen without cookie"
      ),
      xat_expect_fail_tokens(
        xat_sec_net_argv("", nullptr, bin, arg),
        al_list("ALIEN_NODE_COOKIE"),
        "SecNet node-listen empty cookie"
      ),
      xat_expect_fail_tokens(
        xat_sec_net_argv("0123456789abcde", nullptr, bin, arg),
        al_list("ALIEN_NODE_COOKIE"),
        "SecNet node-listen 15-byte cookie"
      ),
      xat_expect_fail_tokens(
        al_cons("/usr/bin/env", al_cons("-u", al_cons("ALIEN_NODE_COOKIE", al_cons(bin, carg)))),
        al_list("ALIEN_NODE_COOKIE"),
        "SecNet node-connect without cookie"
      ),
      xat_expect_fail_tokens(
        xat_sec_net_argv("short", nullptr, bin, carg),
        al_list("ALIEN_NODE_COOKIE"),
        "SecNet node-connect short cookie"
      ),
      xat_expect_fail_tokens(
        xat_sec_net_argv("0123456789abcdef", al_list("ALIEN_NODE_BIND=not-an-ip"), bin, arg),
        al_list("ALIEN_NODE_BIND"),
        "SecNet node-listen invalid ALIEN_NODE_BIND"
      ),
      [&]() -> AlVal {
        if ((!(al_equal(eval_bin, ""))) && al_truthy(xat_stat_exists(eval_bin))) {
          return xat_expect_fail_tokens(
            al_cons("/usr/bin/env", al_cons("-u", al_cons("ALIEN_NODE_COOKIE", al_cons(eval_bin, al_list("--eval-file", lp, "--call", "sec-net-srv", "--args", "(29990 100)"))))),
            al_list("ALIEN_NODE_COOKIE"),
            "SecNet evaluator node-listen without cookie"
          );
        } else {
          return nullptr;
        }
      }()
    )
  );
}

/// TCP port bands are disjoint and below the kernel ephemeral range (32768+) so phases can run
/// in parallel: 5/hs 12000-18902, 6/eval 19000-19990, 5/pos 20000-24903, 16 25000-28499,
/// 23 regress 28902-28903, 5/actors 29500-32500.
/// Verify default loopback binding, explicit `ALIEN_NODE_BIND=0.0.0.0`, attack rejection, 5s idle timeout, and authenticated delivery.
// effects: (!io !fs-ro !exec !actors)
[[nodiscard]] AlVal xat_sec_net_pos(auto bin, auto eval_bin, auto lp) {
  const auto have_eval = al_and((!(al_equal(eval_bin, ""))), [&]() -> AlVal { return xat_stat_exists(eval_bin); });
  const auto base = al_fx_add(int64_t{20000}, al_mod(al_shr(al_sys_time_ns(), int64_t{7}), int64_t{4901}));
  const auto p1 = base;
  const auto p2 = al_fx_add(base, int64_t{1});
  const auto p3 = al_fx_add(base, int64_t{2});
  const auto p4 = al_fx_add(base, int64_t{3});
  const auto ckb = al_cat("sec-net-cookie-", al_str(al_sys_time_ns()), "-");
  const auto ck = al_cat(ckb, "A");
  const auto me = al_self();
  const auto k1 = al_cat("0100007F:", xat_sec_net_hex4(p1), " 00000000:0000 0A");
  const auto k1_any = al_cat("00000000:", xat_sec_net_hex4(p1), " 00000000:0000 0A");
  const auto k2_any = al_cat("00000000:", xat_sec_net_hex4(p2), " 00000000:0000 0A");
  const auto k3 = al_cat("0100007F:", xat_sec_net_hex4(p3), " 00000000:0000 0A");
  const auto k4 = al_cat("0100007F:", xat_sec_net_hex4(p4), " 00000000:0000 0A");
  [[maybe_unused]] const auto _w1 = al_spawn(xat_sec_net_srv_worker, al_list(
    me,
    al_sym("w1"),
    xat_sec_net_argv(
      ck,
      nullptr,
      bin,
      al_list("--call", "sec-net-srv", "--args", al_cat("(", al_str(p1), " 20000)"))
    )
  ));
  [[maybe_unused]] const auto _w2 = al_spawn(xat_sec_net_srv_worker, al_list(
    me,
    al_sym("w2"),
    xat_sec_net_argv(
      ck,
      al_list("ALIEN_NODE_BIND=0.0.0.0"),
      bin,
      al_list("--call", "sec-net-srv", "--args", al_cat("(", al_str(p2), " 20000)"))
    )
  ));
  [[maybe_unused]] const auto _w3 = al_spawn(xat_sec_net_srv_worker, al_list(
    me,
    al_sym("w3"),
    xat_sec_net_argv(
      ck,
      nullptr,
      bin,
      al_list("--call", "sec-net-srv", "--args", al_cat("(", al_str(p3), " 20000)"))
    )
  ));
  [[maybe_unused]] const auto _w4 = [&]() -> AlVal {
    if (al_truthy(have_eval)) {
      return al_spawn(xat_sec_net_srv_worker, al_list(
        me,
        al_sym("w4"),
        xat_sec_net_argv(
          ck,
          nullptr,
          eval_bin,
          al_list(
            "--eval-file",
            lp,
            "--call",
            "sec-net-srv",
            "--args",
            al_cat("(", al_str(p4), " 20000)")
          )
        )
      ));
    } else {
      return nullptr;
    }
  }();
  const auto tcp = xat_sec_net_wait_listen(
    al_if(al_truthy(have_eval), [&]() { return al_list(k1, k2_any, k3, k4); }, [&]() { return al_list(k1, k2_any, k3); }),
    int64_t{80}
  );
  if (al_is_null(tcp)) {
    return al_cat("SecNet listeners (127.0.0.1:", al_str(p1), ", ALIEN_NODE_BIND 0.0.0.0:", al_str(p2), ", 127.0.0.1:", al_str(p3), ") not found in /proc/net/tcp");
  } else if (al_truthy(xat_contains(tcp, k1_any))) {
    return al_cat("SecNet node-listen bound 0.0.0.0:", al_str(p1), " by default (must be loopback only)");
  } else {
    [[maybe_unused]] const auto _idle = al_spawn(xat_sec_net_idle_worker, al_list(me, p3));
    [[maybe_unused]] const auto _a = xat_sec_net_battery(bin, p1, ckb);
    [[maybe_unused]] const auto _d = xat_sec_net_client(bin, ck, "good", p1);
    [[maybe_unused]] const auto _e = xat_sec_net_client(bin, ck, "good", p2);
    [[maybe_unused]] const auto _g = [&]() -> AlVal {
      if (al_truthy(have_eval)) {
        (void)(xat_sec_net_battery(bin, p4, ckb));
        (void)(xat_sec_net_eval_client(eval_bin, lp, al_cat(ckb, "B"), "bad-cookie", p4));
        return xat_sec_net_client(bin, ck, "good", p4);
      } else {
        return nullptr;
      }
    }();
    const auto acc1 = xat_sec_net_collect(al_list(al_sym("idle")), nullptr);
    [[maybe_unused]] const auto _f = al_if(al_truthy(have_eval), [&]() { return xat_sec_net_eval_client(eval_bin, lp, ck, "good", p3); }, [&]() { return xat_sec_net_client(bin, ck, "good", p3); });
    const auto acc = xat_sec_net_collect(
      al_if(al_truthy(have_eval), [&]() { return al_list(al_sym("w1"), al_sym("w2"), al_sym("w3"), al_sym("w4"), al_sym("idle")); }, [&]() { return al_list(al_sym("w1"), al_sym("w2"), al_sym("w3"), al_sym("idle")); }),
      acc1
    );
    const auto idle = al_assoc(al_sym("idle"), acc);
    return xat_first_err(
      al_list(
        xat_sec_net_srv_ok(acc, al_sym("w1")),
        xat_sec_net_srv_ok(acc, al_sym("w2")),
        xat_sec_net_srv_ok(acc, al_sym("w3")),
        al_if(al_truthy(have_eval), [&]() { return xat_sec_net_srv_ok(acc, al_sym("w4")); }, [&]() { return nullptr; }),
        [&]() -> AlVal {
          if (al_is_null(idle)) {
            return "SecNet idle unauthenticated connection result missing";
          } else {
            const auto rc = al_head(al_head(al_tail(idle)));
            const auto ms = al_head(al_tail(al_head(al_tail(idle))));
            if (!(rc == int64_t{1})) {
              return al_cat("SecNet idle unauthenticated socket was not closed by the listener (rc=", al_str(rc), ")");
            } else if ((ms < int64_t{3500}) || (ms > int64_t{7500})) {
              return al_cat("SecNet handshake timeout not ~5 s: closed after ", al_str(ms), " ms");
            } else {
              return nullptr;
            }
          }
        }()
      )
    );
  }
}

/// Compile the SecNet fixture and run negative, positive, mutual-handshake, and SHA-256/HMAC KAT security suites.
// effects: (!io !fs !exec !actors)
[[nodiscard]] AlVal xat_sec_net_run(auto comp, auto eval_bin, auto td) {
  const auto lp = xat_path_join(td, "sec_net.aln");
  const auto bp = xat_path_join(td, "sec_net_elf");
  if (!al_truthy(xat_stat_exists("/bin/bash"))) {
    return "SecNet needs /bin/bash (/dev/tcp raw client)";
  } else {
    (void)(al_write_file(lp, xat_sec_net_src()));
    return al_or(
      xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", lp, bp, "SecNet compile"),
      [&]() -> AlVal {
        return xat_first_err(
          al_list(
            xat_sec_net_neg(bp, eval_bin, lp),
            xat_sec_net_pos(bp, eval_bin, lp),
            xat_sec_net_hs(comp, bp, td),
            xat_sec_kat_run(comp, eval_bin, td)
          )
        );
      }
    );
  }
}

/// Return the FIPS 180-4 SHA-256 and RFC 4231 HMAC-SHA256 known-answer, reference-parity, type-error, and sandbox fuel fixture.
[[nodiscard]] AlVal xat_sec_kat_src() {
  return al_string_join(al_list(
    "(def hx-d (n) (substring \"0123456789abcdef\" n (+ n 1)))",
    "(def hx-loop (s i n acc)",
    "  (if (>= i n)",
    "    (bytes-concat (reverse acc))",
    "    (let ((c (char-code-at s i)))",
    "      (hx-loop s (+ i 1) n (cons (hx-d (fxand c 15)) (cons (hx-d (fxshr c 4)) acc))))))",
    "(def hx (s) (hx-loop s 0 (string-length s) nil))",
    "(def rep-n (s n)",
    "  (if (<= n 0)",
    "    \"\"",
    "    (if (= n 1)",
    "      s",
    "      (let ((h (rep-n s (fxshr n 1))))",
    "        (if (= (fxand n 1) 1) (cat h h s) (cat h h))))))",
    "(def ramp-loop (i n acc)",
    "  (if (> i n) (bytes-concat (reverse acc)) (ramp-loop (+ i 1) n (cons (bytes-byte i) acc))))",
    "(def sec-kat ()",
    "  (list",
    "    (equal (hx (sha256 \"\")) \"e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855\")",
    "    (equal (hx (sha256 \"abc\")) \"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad\")",
    "    (equal (hx (sha256 \"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq\")) \"248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1\")",
    "    (equal (hx (sha256 \"abcdefghbcdefghicdefghijdefghijkefghijklfghijklmghijklmnhijklmnoijklmnopjklmnopqklmnopqrlmnopqrsmnopqrstnopqrstu\")) \"cf5b16a778af8380036ce59e7b0492370b249b11e8f07a51afac45037afee9d1\")",
    "    (equal (hx (sha256 (rep-n \"a\" 1000000))) \"cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0\")",
    "    (equal (hx (hmac-sha256 (rep-n (bytes-byte 11) 20) \"Hi There\")) \"b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7\")",
    "    (equal (hx (hmac-sha256 \"Jefe\" \"what do ya want for nothing?\")) \"5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843\")",
    "    (equal (hx (hmac-sha256 (rep-n (bytes-byte 170) 20) (rep-n (bytes-byte 221) 50))) \"773ea91e36800e46854db8ebd09181a72959098b3ef8c122d9635514ced565fe\")",
    "    (equal (hx (hmac-sha256 (ramp-loop 1 25 nil) (rep-n (bytes-byte 205) 50))) \"82558a389a443c0ea4cc819899f2083a85f0faa3e578f8077a2e3ff46729665b\")",
    "    (equal (hx (hmac-sha256 (rep-n (bytes-byte 170) 131) \"Test Using Larger Than Block-Size Key - Hash Key First\")) \"60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54\")",
    "    (equal (hx (hmac-sha256 (rep-n (bytes-byte 170) 131) \"This is a test using a larger than block-size key and a larger than block-size data. The key needs to be hashed before being used by the HMAC algorithm.\")) \"9b09ffa71b942fcb27635fbcd5b0e944bfdc63644f0713938a7f51535c3a35e2\")))",
    "(def lens-loop (ns acc)",
    "  (if (null ns) (reverse acc) (lens-loop (cdr ns) (cons (hx (sha256 (rep-n \"a\" (car ns)))) acc))))",
    "(def sec-kat-lens () (lens-loop '(0 1 54 55 56 57 63 64 65 119 120 127 128 129 1000 4097) nil))",
    "(def kb (k)",
    "  (let ((k2 (if (> (string-length k) 64) (sha256 k) k)))",
    "    (cat k2 (rep-n (bytes-byte 0) (- 64 (string-length k2))))))",
    "(def xorpad (kk c i acc)",
    "  (if (>= i 64)",
    "    (bytes-concat (reverse acc))",
    "    (xorpad kk c (+ i 1) (cons (bytes-byte (fxxor (char-code-at kk i) c)) acc))))",
    "(def hmac-ref (k m)",
    "  (let ((kk (kb k)))",
    "    (sha256 (cat (xorpad kk 92 0 nil) (sha256 (cat (xorpad kk 54 0 nil) m))))))",
    "(def ref-one (kl ml)",
    "  (let ((k (rep-n (bytes-byte 7) kl)) (m (rep-n \"xy\" ml)))",
    "    (equal (hmac-ref k m) (hmac-sha256 k m))))",
    "(def ref-row (kl mls acc)",
    "  (if (null mls) acc (ref-row kl (cdr mls) (cons (ref-one kl (car mls)) acc))))",
    "(def ref-all (kls mls acc)",
    "  (if (null kls) acc (ref-all (cdr kls) mls (ref-row (car kls) mls acc))))",
    "(def all-t (xs) (if (null xs) t (if (equal (car xs) t) (all-t (cdr xs)) nil)))",
    "(def sec-kat-ref-ok ()",
    "  (all-t (ref-all '(0 1 31 32 33 63 64 65 100 128 255 256) '(0 1 27 28 55 56 64 65 200) nil)))",
    "(def sec-kat-sb () !jit",
    "  (let ((r (xa-jit-sandbox '((def mk () (sha256 \"abc\"))) \"mk\" nil \"none\" 1048576 100000)))",
    "    (list (at r 0) (hx (at r 1)))))",
    "(def sec-kat-sb-fuel () !jit",
    "  (let ((r (xa-jit-sandbox '((def dbl (s k) (if (<= k 0) s (dbl (string-append s s) (- k 1))))",
    "                             (def mk () (let ((big (dbl \"abcdefgh\" 16))) (list (len (sha256 big)) (len (sha256 big)) (len (sha256 big)) (len (sha256 big)))))",
    "                             ) \"mk\" nil \"none\" 4194304 20000)))",
    "    (list (at r 0) (at r 1))))",
    "(def sec-kat-sb-fuel-ok () !jit",
    "  (let ((r (xa-jit-sandbox '((def dbl (s k) (if (<= k 0) s (dbl (string-append s s) (- k 1))))",
    "                             (def mk () (let ((big (dbl \"abcdefgh\" 4))) (list (len (sha256 big)) (len (hmac-sha256 big big)))))",
    "                             ) \"mk\" nil \"none\" 4194304 20000)))",
    "    (list (at r 0) (at r 1))))",
    "(def sec-kat-types () !try",
    "  (list (at (xa-try (lambda () (sha256 42))) 0)",
    "        (at (xa-try (lambda () (hmac-sha256 \"k\" 42))) 0)",
    "        (at (xa-try (lambda () (hmac-sha256 7 \"k\"))) 0)))"
  ), "\n");
}

/// Compute expected SHA-256 hex digests across padding boundary lengths using host `sha256sum`.
// effects: !exec
[[nodiscard]] AlVal xat_sec_kat_expect_lens_loop(auto ns, auto acc) {
  if (al_is_null(ns)) {
    return al_cat("(", al_string_join(al_reverse(acc), " "), ")");
  } else {
    const auto res = al_sys_exec(al_list("sha256sum"), xat_sec_kat_rep("a", al_head(ns)));
    const auto hex = al_sub(al_head(al_tail(res)), int64_t{0}, int64_t{64});
    return xat_sec_kat_expect_lens_loop(al_tail(ns), al_cons(al_cat("\"", hex, "\""), acc));
  }
}

/// Repeat a string `n` times via doubling for SHA-256 boundary-length test inputs.
[[nodiscard]] AlVal xat_sec_kat_rep(auto s, auto n) {
  if (n <= int64_t{0}) {
    return "";
  } else if (n == int64_t{1}) {
    return s;
  } else {
    const auto h = xat_sec_kat_rep(s, al_shr(n, int64_t{1}));
    if ((n & int64_t{1}) == int64_t{1}) {
      return al_cat(h, h, s);
    } else {
      return al_cat(h, h);
    }
  }
}

/// Verify SHA-256/HMAC-SHA256 KATs, Lisp reference parity, GC64K, type checks, sandbox fuel metering, `sha256sum`, and evaluator parity.
// effects: (!fs-ro !exec)
[[nodiscard]] AlVal xat_sec_kat_all(auto bin, auto eval_bin, auto lp, auto comp) {
  const auto all_t = "(t t t t t t t t t t t)";
  return xat_first_err(
    al_list(
      xat_call_ok(
        bin,
        "sec-kat",
        all_t,
        "SecKat sha256/hmac-sha256 FIPS 180-4 + RFC 4231 (-O1)"
      ),
      xat_cmd_call_ok(
        bin,
        "--gc-size",
        "65536",
        "sec-kat-ref-ok",
        "t",
        "SecKat hmac vs Lisp reference GC64K"
      ),
      xat_call_ok(
        bin,
        "sec-kat-ref-ok",
        "t",
        "SecKat hmac vs Lisp reference (key/msg lengths 0..256)"
      ),
      xat_call_ok(
        bin,
        "sec-kat-types",
        "(err err err)",
        "SecKat non-string args are type errors"
      ),
      xat_cmd_call_ok(
        comp,
        "--jit-aln",
        lp,
        "sec-kat-sb",
        "(ok \"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad\")",
        "SecKat sha256 inside xa-jit-sandbox caps none"
      ),
      xat_cmd_call_ok(
        comp,
        "--jit-aln",
        lp,
        "sec-kat-sb-fuel",
        "(err \"Sandbox fuel limit exceeded\")",
        "SecKat sandbox charges fuel per hashed 64-byte block"
      ),
      xat_cmd_call_ok(
        comp,
        "--jit-aln",
        lp,
        "sec-kat-sb-fuel-ok",
        "(ok (32 32))",
        "SecKat sandbox small hash within fuel"
      ),
      xat_call_ok(
        bin,
        "sec-kat-lens",
        xat_sec_kat_expect_lens_loop(
          sexp(
            int64_t{0},
            int64_t{1},
            int64_t{54},
            int64_t{55},
            int64_t{56},
            int64_t{57},
            int64_t{63},
            int64_t{64},
            int64_t{65},
            int64_t{119},
            int64_t{120},
            int64_t{127},
            int64_t{128},
            int64_t{129},
            int64_t{1000},
            int64_t{4097}
          ),
          nullptr
        ),
        "SecKat padding boundaries vs sha256sum"
      ),
      [&]() -> AlVal {
        if ((!(al_equal(eval_bin, ""))) && al_truthy(xat_stat_exists(eval_bin))) {
          return xat_first_err(
            al_list(
              xat_cmd_call_ok(
                eval_bin,
                "--eval-file",
                lp,
                "sec-kat",
                all_t,
                "SecKat reference interpreter"
              ),
              xat_cmd_call_ok(
                eval_bin,
                "--eval-file",
                lp,
                "sec-kat-ref-ok",
                "t",
                "SecKat reference interpreter hmac"
              )
            )
          );
        } else {
          return nullptr;
        }
      }()
    )
  );
}

/// Compile the SHA-256/HMAC fixture at -O1/-O2 and run the full cryptographic KAT verification suite.
// effects: (!fs !exec)
[[nodiscard]] AlVal xat_sec_kat_run(auto comp, auto eval_bin, auto td) {
  const auto lp = xat_put_file(td, "sec_kat.aln", xat_sec_kat_src());
  const auto b1 = xat_path_join(td, "sec_kat_o1");
  const auto b2 = xat_path_join(td, "sec_kat_o2");
  const auto c1 = xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", lp, b1, "SecKat compile -O1");
  const auto c2 = xat_compile_elf(comp, "xa-compile-air-m4b-elf-o2", lp, b2, "SecKat compile -O2");
  return xat_first_err(
    al_list(
      c1,
      c2,
      xat_sec_kat_all(b1, eval_bin, lp, comp),
      xat_call_ok(b2, "sec-kat", "(t t t t t t t t t t t)", "SecKat -O2"),
      xat_cmd_call_ok(b2, "--gc-size", "65536", "sec-kat-ref-ok", "t", "SecKat -O2 GC64K")
    )
  );
}

/// Fake peers are tiny raw-IR ELFs (no libc, no Python): fake0 listens, sends "ALNODE02"|Ns(fixed), reads 64 bytes,
/// answers with 32 zero bytes (a forged server MAC), then dumps every byte it received to stdout; fake1 accepts and
/// stays silent for 8 s, then dumps whatever arrived.
/// Byte-swap a 16-bit TCP port to network (big-endian) order for raw-IR `sockaddr_in` structs.
[[nodiscard]] AlVal xat_sec_net_be16(auto p) {
  return (al_shl((p & int64_t{255}), int64_t{8}) | al_shr(p, int64_t{8}));
}

/// Emit raw x86-64 IR prologue for a minimal fake TCP peer that binds, listens, and accepts one loopback connection.
[[nodiscard]] AlVal xat_sec_net_fake_head(auto port) {
  return al_list(
    sexp("label", "_start"),
    sexp("lea-rip", int64_t{15}, "xa_bss_base"),
    sexp("mov-ri", int64_t{0}, int64_t{41}),
    sexp("mov-ri", int64_t{7}, int64_t{2}),
    sexp("mov-ri", int64_t{6}, int64_t{1}),
    sexp("mov-ri", int64_t{2}, int64_t{0}),
    sexp("syscall"),
    sexp("mov-rr", int64_t{14}, int64_t{0}),
    sexp("mov-ri", int64_t{0}, int64_t{1}),
    sexp("mov-mr", int64_t{15}, int64_t{0}, int64_t{0}),
    sexp("mov-rr", int64_t{7}, int64_t{14}),
    sexp("mov-ri", int64_t{6}, int64_t{1}),
    sexp("mov-ri", int64_t{2}, int64_t{2}),
    sexp("mov-rr", int64_t{10}, int64_t{15}),
    sexp("mov-ri", int64_t{8}, int64_t{4}),
    sexp("mov-ri", int64_t{0}, int64_t{54}),
    sexp("syscall"),
    al_list(
      "mov-ri",
      int64_t{0},
      al_fx_add(int64_t{2}, al_fx_add(al_shl(xat_sec_net_be16(port), int64_t{16}), al_shl(int64_t{16777343}, int64_t{32})))
    ),
    sexp("mov-mr", int64_t{15}, int64_t{16}, int64_t{0}),
    sexp("mov-ri", int64_t{0}, int64_t{0}),
    sexp("mov-mr", int64_t{15}, int64_t{24}, int64_t{0}),
    sexp("mov-rr", int64_t{7}, int64_t{14}),
    sexp("mov-rr", int64_t{6}, int64_t{15}),
    sexp("add-ri", int64_t{6}, int64_t{16}),
    sexp("mov-ri", int64_t{2}, int64_t{16}),
    sexp("mov-ri", int64_t{0}, int64_t{49}),
    sexp("syscall"),
    sexp("mov-rr", int64_t{7}, int64_t{14}),
    sexp("mov-ri", int64_t{6}, int64_t{4}),
    sexp("mov-ri", int64_t{0}, int64_t{50}),
    sexp("syscall"),
    sexp("mov-rr", int64_t{7}, int64_t{14}),
    sexp("mov-ri", int64_t{6}, int64_t{0}),
    sexp("mov-ri", int64_t{2}, int64_t{0}),
    sexp("mov-ri", int64_t{0}, int64_t{43}),
    sexp("syscall"),
    sexp("mov-rr", int64_t{13}, int64_t{0})
  );
}

/// Emit raw IR for fake peer 0: send a fixed challenge, capture 64 client bytes, send a forged zero MAC, and dump received bytes.
[[nodiscard]] AlVal xat_sec_net_fake_tail0() {
  return al_list(
    sexp("mov-ri", int64_t{0}, int64_t{842024260}),
    sexp("shl-ri", int64_t{0}, int64_t{32}),
    sexp("mov-ri", int64_t{1}, int64_t{1330531393}),
    sexp("or-rr", int64_t{0}, int64_t{1}),
    sexp("mov-mr", int64_t{15}, int64_t{64}, int64_t{0}),
    sexp("mov-ri", int64_t{0}, int64_t{1229782938247303441LL}),
    sexp("mov-mr", int64_t{15}, int64_t{72}, int64_t{0}),
    sexp("mov-mr", int64_t{15}, int64_t{80}, int64_t{0}),
    sexp("mov-mr", int64_t{15}, int64_t{88}, int64_t{0}),
    sexp("mov-mr", int64_t{15}, int64_t{96}, int64_t{0}),
    sexp("mov-rr", int64_t{7}, int64_t{13}),
    sexp("mov-rr", int64_t{6}, int64_t{15}),
    sexp("add-ri", int64_t{6}, int64_t{64}),
    sexp("mov-ri", int64_t{2}, int64_t{40}),
    sexp("mov-ri", int64_t{0}, int64_t{1}),
    sexp("syscall"),
    sexp("mov-ri", int64_t{8}, int64_t{0}),
    sexp("label", "rd"),
    sexp("mov-rr", int64_t{7}, int64_t{13}),
    sexp("mov-rr", int64_t{6}, int64_t{15}),
    sexp("add-ri", int64_t{6}, int64_t{256}),
    sexp("add-rr", int64_t{6}, int64_t{8}),
    sexp("mov-ri", int64_t{2}, int64_t{64}),
    sexp("sub-rr", int64_t{2}, int64_t{8}),
    sexp("mov-ri", int64_t{0}, int64_t{0}),
    sexp("syscall"),
    sexp("cmp-ri", int64_t{0}, int64_t{0}),
    sexp("jcc", "le", "dump"),
    sexp("add-rr", int64_t{8}, int64_t{0}),
    sexp("cmp-ri", int64_t{8}, int64_t{64}),
    sexp("jcc", "l", "rd"),
    sexp("mov-rr", int64_t{7}, int64_t{13}),
    sexp("mov-rr", int64_t{6}, int64_t{15}),
    sexp("add-ri", int64_t{6}, int64_t{512}),
    sexp("mov-ri", int64_t{2}, int64_t{32}),
    sexp("mov-ri", int64_t{0}, int64_t{1}),
    sexp("syscall"),
    sexp("label", "dump"),
    sexp("mov-ri", int64_t{7}, int64_t{1}),
    sexp("mov-rr", int64_t{6}, int64_t{15}),
    sexp("add-ri", int64_t{6}, int64_t{256}),
    sexp("mov-rr", int64_t{2}, int64_t{8}),
    sexp("mov-ri", int64_t{0}, int64_t{1}),
    sexp("syscall"),
    sexp("label", "more"),
    sexp("mov-rr", int64_t{7}, int64_t{13}),
    sexp("mov-rr", int64_t{6}, int64_t{15}),
    sexp("add-ri", int64_t{6}, int64_t{1024}),
    sexp("mov-ri", int64_t{2}, int64_t{1024}),
    sexp("mov-ri", int64_t{0}, int64_t{0}),
    sexp("syscall"),
    sexp("cmp-ri", int64_t{0}, int64_t{0}),
    sexp("jcc", "le", "fin"),
    sexp("mov-rr", int64_t{2}, int64_t{0}),
    sexp("mov-ri", int64_t{7}, int64_t{1}),
    sexp("mov-rr", int64_t{6}, int64_t{15}),
    sexp("add-ri", int64_t{6}, int64_t{1024}),
    sexp("mov-ri", int64_t{0}, int64_t{1}),
    sexp("syscall"),
    sexp("jmp", "more"),
    sexp("label", "fin"),
    sexp("mov-ri", int64_t{0}, int64_t{231}),
    sexp("mov-ri", int64_t{7}, int64_t{0}),
    sexp("syscall")
  );
}

/// Emit raw IR for fake peer 1: accept, sleep 8s silently, then dump any bytes sent by the connector.
[[nodiscard]] AlVal xat_sec_net_fake_tail1() {
  return al_list(
    sexp("mov-ri", int64_t{0}, int64_t{8}),
    sexp("mov-mr", int64_t{15}, int64_t{0}, int64_t{0}),
    sexp("mov-ri", int64_t{0}, int64_t{0}),
    sexp("mov-mr", int64_t{15}, int64_t{8}, int64_t{0}),
    sexp("mov-rr", int64_t{7}, int64_t{15}),
    sexp("mov-ri", int64_t{6}, int64_t{0}),
    sexp("mov-ri", int64_t{0}, int64_t{35}),
    sexp("syscall"),
    sexp("mov-rr", int64_t{7}, int64_t{13}),
    sexp("mov-rr", int64_t{6}, int64_t{15}),
    sexp("add-ri", int64_t{6}, int64_t{256}),
    sexp("mov-ri", int64_t{2}, int64_t{512}),
    sexp("mov-ri", int64_t{10}, int64_t{64}),
    sexp("mov-ri", int64_t{8}, int64_t{0}),
    sexp("mov-ri", int64_t{9}, int64_t{0}),
    sexp("mov-ri", int64_t{0}, int64_t{45}),
    sexp("syscall"),
    sexp("cmp-ri", int64_t{0}, int64_t{0}),
    sexp("jcc", "le", "fin"),
    sexp("mov-rr", int64_t{2}, int64_t{0}),
    sexp("mov-ri", int64_t{7}, int64_t{1}),
    sexp("mov-rr", int64_t{6}, int64_t{15}),
    sexp("add-ri", int64_t{6}, int64_t{256}),
    sexp("mov-ri", int64_t{0}, int64_t{1}),
    sexp("syscall"),
    sexp("label", "fin"),
    sexp("mov-ri", int64_t{0}, int64_t{231}),
    sexp("mov-ri", int64_t{7}, int64_t{0}),
    sexp("syscall")
  );
}

/// Emit a standalone raw-IR ELF binary for fake peer 0 (forged MAC) or fake peer 1 (silent listener).
// effects: !exec
[[nodiscard]] AlVal xat_sec_net_mk_fake(auto comp, auto td, auto name, auto port, auto mode) {
  const auto args = al_format_sexp(al_list(
    al_append(xat_sec_net_fake_head(port), al_if((mode == int64_t{0}), [&]() { return xat_sec_net_fake_tail0(); }, [&]() { return xat_sec_net_fake_tail1(); })),
    al_list(sexp("label", "d0"), sexp("quad-data", int64_t{0})),
    int64_t{8192}
  ));
  const auto [ok, out, err] = xat_exec_check(
    al_list(
      comp,
      "--call",
      "xa-emit-elf-packed",
      "--args",
      args,
      "--out-elf",
      xat_path_join(td, name)
    ),
    "",
    al_cat("SecNet fake peer ", name)
  );
  if (al_truthy(ok)) {
    return nullptr;
  } else {
    return out;
  }
}

/// Hex-escape raw bytes as `\xHH` for bash `printf` in `/dev/tcp` handshake tests.
[[nodiscard]] AlVal xat_sec_net_esc_loop(auto s, auto i, auto n, auto acc) {
  if (i >= n) {
    return al_string_join(al_reverse(acc), "");
  } else {
    const auto c = al_at(s, i);
    return xat_sec_net_esc_loop(
      s,
      al_fx_add(i, int64_t{1}),
      n,
      al_cons(al_cat("\\x", xat_sec_net_hexd(al_shr(c, int64_t{4})), xat_sec_net_hexd((c & int64_t{15}))), acc)
    );
  }
}

/// Raw (bash /dev/tcp) peer: read the 40-byte challenge, send `payload`, count what the listener sends back afterwards.
/// stdout = "<80 hex chars of the challenge>\n<bytes received after payload>\n".
// effects: !exec
[[nodiscard]] AlVal xat_sec_net_chat(auto port, auto payload) {
  return al_head(al_tail(al_sys_exec(al_list(
    "/bin/bash",
    "-c",
    al_cat("exec 3<>/dev/tcp/127.0.0.1/", al_str(port), "; head -c 40 <&3 | od -An -tx1 | tr -d ' \\n'; echo; ", "printf '", xat_sec_net_esc_loop(payload, int64_t{0}, al_len(payload), nullptr), "' >&3; ", "timeout 4 cat <&3 | wc -c")
  ), "")));
}

/// Build a forged raw actor wire frame used in handshake replay and garbage-MAC probing.
[[nodiscard]] AlVal xat_sec_net_frame() {
  const auto payload = al_cat(al_bytes_byte(int64_t{3}), al_bytes_u32(int64_t{64}), "INJECTED-FROM-NETWORK-0123456789abcdefghijklmnopqrstuvwxyzABCDEF");
  return al_cat(al_bytes_u32(al_len(payload)), al_bytes_u64(al_fx_add(al_shl(int64_t{7}, int64_t{32}), int64_t{1})), payload);
}

/// Run a SecNet client in an actor and report its exit code, stderr, and elapsed ms for timeout assertions.
// effects: (!io !exec !actors)
[[nodiscard]] AlVal xat_sec_net_timed_client(auto bin, auto cookie, auto tag, auto port, auto parent, auto msgtag) {
  const auto t0 = al_sys_time_ns();
  const auto res = xat_sec_net_client(bin, cookie, tag, port);
  return al_send(parent, al_list(msgtag, al_list(al_head(res), al_nth(int64_t{2}, res), xat_ms_since(t0))));
}

/// Assert mutual HMAC authentication: fake MAC rejected, cookie never on wire, replay/garbage MAC dropped, unique nonces, 5s timeout.
[[nodiscard]] AlVal xat_sec_net_hs_checks(auto acc, auto ck, auto chal1, auto chal2, auto cap, auto r0, auto rpl, auto dial, auto rwrong, auto rwrong2, auto w5_ok) {
  const auto w6 = al_assoc(al_sym("w6"), acc);
  const auto f1 = al_assoc(al_sym("f1"), acc);
  const auto c1 = al_assoc(al_sym("c1"), acc);
  return xat_first_err(
    al_list(
      [&]() -> AlVal {
        if (al_head(r0) == int64_t{0}) {
          return "SecNet handshake: node-connect to a fake listener (forged server MAC) was accepted";
        } else if (al_truthy(xat_contains(al_nth(int64_t{2}, r0), "authentication"))) {
          return nullptr;
        } else {
          return al_cat("SecNet fake-listener error text: ", xat_trunc(al_nth(int64_t{2}, r0), int64_t{160}));
        }
      }(),
      al_if((al_len(cap) == int64_t{64}), [&]() { return nullptr; }, [&]() { return al_cat("SecNet fake listener should receive exactly Nc|MAC (64 bytes), got ", al_str(al_len(cap))); }),
      al_if(al_truthy(xat_contains(cap, ck)), [&]() { return "SecNet COOKIE LEAKED to a fake listener"; }, [&]() { return nullptr; }),
      al_if(((al_len(rpl) == int64_t{83}) && al_truthy(xat_endswith(rpl, "\n0\n"))), [&]() { return nullptr; }, [&]() { return al_cat("SecNet replayed handshake got a reply / was accepted: ", xat_trunc(rpl, int64_t{120})); }),
      al_if(al_equal(chal1, chal2), [&]() { return "SecNet listener reused its challenge nonce"; }, [&]() { return nullptr; }),
      al_if(((al_len(dial) == int64_t{83}) && al_truthy(xat_endswith(dial, "\n0\n"))), [&]() { return nullptr; }, [&]() { return al_cat("SecNet garbage-MAC dialer got more than the challenge: ", xat_trunc(dial, int64_t{120})); }),
      al_if((al_head(rwrong) == int64_t{0}), [&]() { return "SecNet node-connect with the wrong cookie succeeded"; }, [&]() { return nullptr; }),
      al_if((al_head(rwrong2) == int64_t{0}), [&]() { return "SecNet node-connect to a listener holding another cookie succeeded"; }, [&]() { return nullptr; }),
      al_if(al_truthy(xat_contains(al_nth(int64_t{2}, rwrong2), "authentication")), [&]() { return nullptr; }, [&]() { return al_cat("SecNet wrong-listener-cookie error text: ", xat_trunc(al_nth(int64_t{2}, rwrong2), int64_t{160})); }),
      w5_ok,
      [&]() -> AlVal {
        if (al_is_null(w6)) {
          return "SecNet wrong-cookie listener never finished";
        } else {
          const auto res = al_head(al_tail(w6));
          if ((al_head(res) == int64_t{0}) && al_equal(xat_trim(al_head(al_tail(res))), "nil")) {
            return nullptr;
          } else {
            return al_cat("SecNet listener with a different cookie delivered/failed: ", xat_trunc(al_head(al_tail(res)), int64_t{160}), xat_trunc(al_nth(int64_t{2}, res), int64_t{160}));
          }
        }
      }(),
      [&]() -> AlVal {
        if (al_is_null(c1)) {
          return "SecNet silent-listener connector result missing";
        } else {
          const auto rc = al_head(al_head(al_tail(c1)));
          const auto ms = al_nth(int64_t{2}, al_head(al_tail(c1)));
          if (rc == int64_t{0}) {
            return "SecNet node-connect to a silent listener did not fail";
          } else if ((ms < int64_t{3500}) || (ms > int64_t{7800})) {
            return al_cat("SecNet connector handshake timeout not ~5 s: ", al_str(ms), " ms");
          } else {
            return nullptr;
          }
        }
      }(),
      [&]() -> AlVal {
        if (al_is_null(f1)) {
          return "SecNet silent fake listener result missing";
        } else if (al_equal(al_head(al_tail(al_head(al_tail(f1)))), "")) {
          return nullptr;
        } else {
          return "SecNet connector sent bytes to a listener that never spoke (cookie/data leak)";
        }
      }()
    )
  );
}

/// Orchestrate fake peers and real listeners to verify the mutual HMAC-SHA256 TCP handshake end to end.
// effects: (!io !exec !actors)
[[nodiscard]] AlVal xat_sec_net_hs(auto comp, auto bin, auto td) {
  const auto base = al_fx_add(int64_t{12000}, al_mod(al_shr(al_sys_time_ns(), int64_t{7}), int64_t{6900}));
  const auto pf0 = base;
  const auto pf1 = al_fx_add(base, int64_t{1});
  const auto p5 = al_fx_add(base, int64_t{2});
  const auto p6 = al_fx_add(base, int64_t{3});
  const auto ckb = al_cat("sec-hs-cookie-", al_str(al_sys_time_ns()), "-");
  const auto ck = al_cat(ckb, "A");
  const auto ckw = al_cat(ckb, "W");
  const auto me = al_self();
  const auto e0 = xat_sec_net_mk_fake(comp, td, "sec_fake0", pf0, int64_t{0});
  const auto e1 = xat_sec_net_mk_fake(comp, td, "sec_fake1", pf1, int64_t{1});
  if (!al_is_null(e0)) {
    return e0;
  } else if (!al_is_null(e1)) {
    return e1;
  } else {
    [[maybe_unused]] const auto _f0 = al_spawn(xat_sec_net_srv_worker, al_list(me, al_sym("f0"), al_list(xat_path_join(td, "sec_fake0"))));
    [[maybe_unused]] const auto _f1 = al_spawn(xat_sec_net_srv_worker, al_list(me, al_sym("f1"), al_list(xat_path_join(td, "sec_fake1"))));
    [[maybe_unused]] const auto _w5 = al_spawn(xat_sec_net_srv_worker, al_list(
      me,
      al_sym("w5"),
      xat_sec_net_argv(
        ck,
        nullptr,
        bin,
        al_list("--call", "sec-net-srv", "--args", al_cat("(", al_str(p5), " 20000)"))
      )
    ));
    [[maybe_unused]] const auto _w6 = al_spawn(xat_sec_net_srv_worker, al_list(
      me,
      al_sym("w6"),
      xat_sec_net_argv(
        ckw,
        nullptr,
        bin,
        al_list("--call", "sec-net-srv", "--args", al_cat("(", al_str(p6), " 6000)"))
      )
    ));
    const auto keys = al_list(
      al_cat("0100007F:", xat_sec_net_hex4(pf0), " 00000000:0000 0A"),
      al_cat("0100007F:", xat_sec_net_hex4(pf1), " 00000000:0000 0A"),
      al_cat("0100007F:", xat_sec_net_hex4(p5), " 00000000:0000 0A"),
      al_cat("0100007F:", xat_sec_net_hex4(p6), " 00000000:0000 0A")
    );
    const auto tcp = xat_sec_net_wait_listen(keys, int64_t{80});
    if (al_is_null(tcp)) {
      return "SecNet handshake test listeners did not come up";
    } else {
      [[maybe_unused]] const auto _c1 = al_spawn(xat_sec_net_timed_client, al_list(bin, ck, "silent", pf1, me, al_sym("c1")));
      const auto r0 = xat_sec_net_client(bin, ck, "to-fake", pf0);
      const auto accf = xat_sec_net_collect(al_list(al_sym("f0")), nullptr);
      const auto cap = [&]() -> AlVal {
        const auto e = al_assoc(al_sym("f0"), accf);
        if (al_is_null(e)) {
          return "";
        } else {
          return al_head(al_tail(al_head(al_tail(e))));
        }
      }();
      const auto rpl = xat_sec_net_chat(p5, al_cat(cap, xat_sec_net_frame()));
      const auto dial = xat_sec_net_chat(p5, al_cat(xat_sec_kat_rep("Z", int64_t{64}), xat_sec_net_frame()));
      const auto chal1 = al_sub(rpl, int64_t{0}, ((al_len(rpl) < int64_t{80}) ? al_len(rpl) : int64_t{80}));
      const auto chal2 = al_sub(dial, int64_t{0}, ((al_len(dial) < int64_t{80}) ? al_len(dial) : int64_t{80}));
      const auto rwrong = xat_sec_net_client(bin, al_cat(ckb, "B"), "bad-cookie", p5);
      const auto rwrong2 = xat_sec_net_client(bin, ck, "to-wrong-listener", p6);
      [[maybe_unused]] const auto _g = xat_sec_net_client(bin, ck, "good", p5);
      const auto acc = xat_sec_net_collect(
        al_list(al_sym("w5"), al_sym("w6"), al_sym("f1"), al_sym("c1")),
        accf
      );
      return xat_sec_net_hs_checks(
        acc,
        ck,
        chal1,
        chal2,
        cap,
        r0,
        rpl,
        dial,
        rwrong,
        rwrong2,
        xat_sec_net_srv_ok(acc, al_sym("w5"))
      );
    }
  }
}

/// Find a top-level `(def name ...)` form by symbol in a parsed example file.
[[nodiscard]] AlVal xat_p5_find_def(auto forms, auto name) {
  if (al_is_null(forms)) {
    return nullptr;
  } else {
    const auto form = al_head(forms);
    if (al_is_pair(form) &&
      al_eq(al_head(form), al_sym("def")) &&
      al_eq(al_head(al_tail(form)), name)) {
      return form;
    } else {
      return xat_p5_find_def(al_tail(forms), name);
    }
  }
}

/// The callback's connection and send must both be inside xa-try, with the
/// continuation outside it so service resumes after either operation fails.
// effects: !fs-ro
[[nodiscard]] AlVal xat_check_p5_jit_callback(auto dir) {
  const auto example = xat_path_join(dir, "../examples/remote_jit_tcp.aln");
  const auto server = xat_p5_find_def(al_parse_lisp(al_read_file(example)), al_sym("srv-loop"));
  const auto dispatch = al_nth(int64_t{4}, server);
  const auto request = al_nth(int64_t{2}, dispatch);
  const auto body = al_nth(int64_t{3}, request);
  if (al_eq(al_head(dispatch), al_sym("recv-match")) &&
    al_eq(al_head(al_head(request)), al_sym("jitreq")) &&
    al_eq(al_head(body), al_sym("let*")) &&
    al_equal(al_nth(int64_t{2}, body), sexp(
      al_sym("xa-try"),
      sexp(
        al_sym("lambda"),
        nullptr,
        sexp(al_sym("node-connect"), int64_t{2}, "127.0.0.1", al_sym("reply-port")),
        sexp(
          al_sym("send"),
          al_sym("reply-pid"),
          sexp(
            al_sym("jitresp"),
            sexp(al_sym("quote"), al_sym("remote-jit-ok")),
            sexp(al_sym("self")),
            al_sym("jit-ans")
          )
        )
      )
    )) &&
    al_equal(al_nth(int64_t{3}, body), sexp(al_sym("srv-loop")))) {
    return nullptr;
  } else {
    return "Phase5 remote JIT must catch callback failures and resume receiving";
  }
}

/// Phase 5: run dialect, pure rejects, tooling, actors/TCP, remote-JIT callback check, and SecNet/KAT suites.
// effects: (!io !fs !exec !actors)
[[nodiscard]] AlVal xat_run_phase5(auto cfg, auto td) {
  const auto t0 = al_sys_time_ns();
  const auto comp = al_get(cfg, "compiler");
  const auto eval_bin = al_get(cfg, "eval");
  return al_or(
    xat_first_err(
      al_list(
        xat_run_phase5_dialect(comp, eval_bin, td),
        xat_check_pure_rejects(
          comp,
          td,
          al_list(
            al_list("defvar", "(defvar *g* 1)\n(defun f () *g*)\n", "Pure error"),
            al_list("global-setq", "(defun f () (setq *x* 2))\n", "Pure error"),
            al_list(
              "captured-setq",
              "(defun f (n) (let ((x n)) (lambda (d) (setq x (+ x d)) x)))\n",
              "Pure error"
            ),
            al_list("while", "(defun f () (while t 1))\n", "Pure error"),
            al_list("bang-pure", "(defun f (x) !pure x)\n", "Capability error")
          )
        ),
        xat_run_phase5_tools(comp, td),
        xat_run_phase5_actors_tcp(comp, eval_bin, td),
        xat_check_p5_jit_callback(al_get(cfg, "dir")),
        xat_sec_net_run(comp, eval_bin, td)
      )
    ),
    [&]() -> AlVal {
      return xat_pass(
        t0,
        "Phase 5",
        al_cat("Pass-5 pure-by-default dialect (vec/values/fx/case/HAMT/bytes), 5 legacy rejects, ", "--shake/--profile/xa-jit-call/--compile-daemon, ", "actors+5k ring+1MiB zero-copy eq=(t t t), 2-proc TCP remote JIT OK, ", "TCP transport loopback + mutual HMAC-SHA256 handshake (no cookie on the wire, replay/fake-peer rejected) + SHA-256/HMAC KATs OK")
      );
    }
  );
}

/// Verify Pass-6 OS and binary builtins (`sys-argv`, `sys-mkdir/stat/readdir/rename/unlink`, `sys-time-ns`, `sys-wall-seconds`, `sys-exec`, `bytes-u32/u64-at`).
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xat_verify_os_builtins(auto td) {
  const auto av = al_sys_argv();
  const auto t1 = al_sys_time_ns();
  const auto w1 = al_sys_wall_seconds();
  const auto sub = xat_path_join(td, "os_sub");
  const auto f1 = xat_path_join(sub, "f1.txt");
  const auto f2 = xat_path_join(sub, "f2.txt");
  if (al_is_null(al_is_pair(av)) || al_is_null(al_is_str(al_head(av)))) {
    return "Phase6 sys-argv invalid";
  } else if (al_is_null(al_sys_mkdir(sub))) {
    return "Phase6 sys-mkdir failed";
  } else {
    const auto st_d = al_sys_stat(sub);
    if (al_is_null(st_d) || al_is_null(al_nth(int64_t{3}, st_d))) {
      return "Phase6 sys-stat dir failed";
    } else {
      (void)(al_write_file(f1, "hello-p6!"));
      const auto st_f = al_sys_stat(f1);
      const auto rd = sys_readdir(sub);
      if (al_is_null(st_f) ||
        (!(al_head(st_f) == int64_t{9})) ||
        (al_head(al_tail(st_f)) <= int64_t{0}) ||
        (!(al_is_null(al_nth(int64_t{3}, st_f))))) {
        return "Phase6 sys-stat file failed";
      } else if ((!(al_equal(xat_list_len(rd), int64_t{1}))) || (!(al_equal(al_head(rd), "f1.txt")))) {
        return al_cat("Phase6 sys-readdir mismatch: ", al_format_sexp(rd));
      } else if (al_is_null(sys_rename(f1, f2))) {
        return "Phase6 sys-rename failed";
      } else if ((!al_is_null(al_sys_stat(f1))) || al_is_null(al_sys_stat(f2))) {
        return "Phase6 sys-rename post-stat failed";
      } else if (al_is_null(al_sys_unlink(f2))) {
        return "Phase6 sys-unlink failed";
      } else if (!al_is_null(al_sys_stat(f2))) {
        return "Phase6 sys-unlink post-stat failed";
      } else {
        const auto t2 = al_sys_time_ns();
        const auto w2 = al_sys_wall_seconds();
        const auto ex_ok = al_sys_exec(al_list("cat"), "pipe-ok-42");
        const auto ex_fl = al_sys_exec(al_list("false"), "");
        const auto raw = al_bytes_concat(al_list(
          al_bytes_u32(int64_t{305419896}),
          al_bytes_u64(int64_t{1147797409030816545LL}),
          al_bytes_u64(al_big_int("18446744073709551615"))
        ));
        const auto u32v = al_bytes_u32_at(raw, int64_t{0});
        const auto u64a = bytes_u64_at(raw, int64_t{4});
        const auto u64b = bytes_u64_at(raw, int64_t{12});
        if (!(al_is_int(t1) && (t1 > int64_t{0}) && (t2 >= t1))) {
          return "Phase6 sys-time-ns non-monotonic";
        } else if (!(al_is_int(w1) && (w1 > int64_t{1700000000}) && (w2 >= w1) && ((w2 - w1) <= int64_t{60}))) {
          return "Phase6 sys-wall-seconds invalid";
        } else if (!((al_head(ex_ok) == int64_t{0}) &&
          al_equal(al_head(al_tail(ex_ok)), "pipe-ok-42") &&
          al_equal(al_nth(int64_t{2}, ex_ok), ""))) {
          return "Phase6 sys-exec cat mismatch";
        } else if (!(al_head(ex_fl) == int64_t{1})) {
          return "Phase6 sys-exec false expected rc=1";
        } else if (!((u32v == int64_t{305419896}) &&
          (u64a == int64_t{1147797409030816545LL}) &&
          (u64b == al_big_int("18446744073709551615")))) {
          return "Phase6 bytes-u32-at / bytes-u64-at mismatch";
        } else {
          return nullptr;
        }
      }
    }
  }
}

/// Forward each `[SKIP]` line a child self-test printed to the phase's skips.log under tool tag "=" (printed verbatim),
/// so a skipped child check makes the phase PASS-WITH-SKIPS instead of vanishing behind its PASS.
// effects: (!io !fs)
[[nodiscard]] AlVal xat_forward_child_skips(auto lines, auto td) {
  if (al_is_null(lines)) {
    return nullptr;
  } else {
    const auto ln = xat_trim(al_head(lines));
    const auto sk = xat_td_of(td);
    if (al_truthy(xat_startswith(ln, "[SKIP] ")) && (!(al_equal(sk, "")))) {
      (void)(al_print(al_cat("  ", ln)));
      (void)(append_file(
        al_cat(sk, "/skips.log"),
        al_cat("=|", al_sub(ln, int64_t{7}, al_len(ln)), "\n")
      ));
    }
    return xat_forward_child_skips(al_tail(lines), td);
  }
}

/// Run `alien-eval --self-test` when the evaluator binary is present; a missing binary is logged as a skip.
// effects: (!io !fs !fs-ro !exec)
[[nodiscard]] std::tuple<AlVal, AlVal> xat_verify_eval_bin(auto eval_bin, auto td) {
  if (al_equal(eval_bin, "") || al_is_null(xat_stat_exists(eval_bin))) {
    (void)(xat_skip("alien-eval", "Phase 6 alien-eval --self-test", td));
    return std::make_tuple(nullptr, "eval:skip");
  } else {
    const auto [ok, out, err] = xat_exec_check(al_list(eval_bin, "--self-test"), "", "Phase6 eval --self-test");
    if (al_truthy(ok)) {
      return std::make_tuple(nullptr, "eval:PASS");
    } else {
      return std::make_tuple(out, "eval:FAIL");
    }
  }
}

/// Run `alien-link --self-test` (with this phase's compiler, its [SKIP] lines forwarded) plus cold, warm, and 1-file-edit
/// incremental XAO link verification; a missing linker binary is logged as a skip.
// effects: (!io !fs !exec)
[[nodiscard]] std::tuple<AlVal, AlVal> xat_verify_linker_bin(auto linker_bin, auto comp, auto td) {
  if (al_equal(linker_bin, "") || al_is_null(xat_stat_exists(linker_bin))) {
    (void)(xat_skip("alien-link", "Phase 6 alien-link --self-test and XAO links", td));
    return std::make_tuple(nullptr, "linker:skip");
  } else {
    const auto [ok0, out0, err0] = xat_exec_check(
      al_list(linker_bin, "--self-test", "--compiler", comp),
      "",
      "Phase6 linker --self-test"
    );
    if (al_is_null(ok0)) {
      return std::make_tuple(out0, "linker:FAIL");
    } else {
      [[maybe_unused]] const auto _sk = xat_forward_child_skips(
        xat_split_lines_loop(out0, int64_t{0}, al_len(out0), nullptr),
        td
      );
      const auto xa = xat_put_file(
        td,
        "xao_a.aln",
        "(defun bias () 10)\n(defun-local h (x) (fx+ x 1))\n(defun fa (x) (fx+ (h x) (bias)))\n"
      );
      const auto xb = xat_put_file(
        td,
        "xao_b.aln",
        "(defun-local h (x) (fx* x 2))\n(defun fb (x) (fx+ (fa x) (h x)))\n"
      );
      const auto xm = xat_put_file(td, "xao.manifest", al_cat(xa, "\n", xb, "\n"));
      const auto xc = xat_path_join(td, "xao_cache");
      const auto xe = xat_path_join(td, "xao_linked_elf");
      const auto [ok1, out1, err1] = xat_exec_check(
        al_list(
          linker_bin,
          "--manifest",
          xm,
          "--out-elf",
          xe,
          "--compiler",
          comp,
          "--cache-dir",
          xc,
          "--workers",
          "2"
        ),
        "",
        "Phase6 linker cold"
      );
      if (al_is_null(ok1)) {
        return std::make_tuple(out1, "linker:FAIL");
      } else {
        const auto [okr1, outr1, errr1] = xat_exec_check(al_list(xe, "--call", "fb", "--args", "(5)"), "", "Phase6 linker run1");
        if (al_is_null(okr1) || (!(al_equal(xat_trim(outr1), "26")))) {
          return std::make_tuple(al_cat("Phase6 linker run1 expected 26 got ", outr1), "linker:FAIL");
        } else {
          const auto [ok2, out2, err2] = xat_exec_check(
            al_list(
              linker_bin,
              "--manifest",
              xm,
              "--out-elf",
              xe,
              "--compiler",
              comp,
              "--cache-dir",
              xc,
              "--workers",
              "2"
            ),
            "",
            "Phase6 linker warm"
          );
          if (al_is_null(ok2)) {
            return std::make_tuple(out2, "linker:FAIL");
          } else {
            (void)(al_write_file(xb, "(defun-local h (x) (fx* x 3))\n(defun fb (x) (fx+ (fa x) (h x)))\n"));
            const auto [ok3, out3, err3] = xat_exec_check(
              al_list(
                linker_bin,
                "--manifest",
                xm,
                "--out-elf",
                xe,
                "--compiler",
                comp,
                "--cache-dir",
                xc,
                "--workers",
                "2"
              ),
              "",
              "Phase6 linker 1-edit"
            );
            if (al_is_null(ok3)) {
              return std::make_tuple(out3, "linker:FAIL");
            } else {
              const auto [okr2, outr2, errr2] = xat_exec_check(al_list(xe, "--call", "fb", "--args", "(5)"), "", "Phase6 linker run2");
              if (al_is_null(okr2) || (!(al_equal(xat_trim(outr2), "31")))) {
                return std::make_tuple(al_cat("Phase6 linker run2 expected 31 got ", outr2), "linker:FAIL");
              } else {
                return std::make_tuple(nullptr, "linker:PASS");
              }
            }
          }
        }
      }
    }
  }
}

/// Cross-module interface regression (structs, ADTs + match, uniqueness, static types, cache exactness)
/// Replace the first occurrence of a substring in a string to synthesize incremental source edits.
[[nodiscard]] AlVal xat_replace_first(auto s, auto old, auto new_) {
  const auto i = al_string_find(s, old, int64_t{0});
  if (i < int64_t{0}) {
    return s;
  } else {
    return al_cat(al_sub(s, int64_t{0}, i), new_, al_sub(s, al_fx_add(i, al_len(old)), al_len(s)));
  }
}

/// Construct the `alien-link --json` argument vector for cross-module XAO regression tests.
[[nodiscard]] AlVal xat_xm_link_argv(auto linker, auto comp, auto man, auto elf, auto cache) {
  return al_list(
    linker,
    "--manifest",
    man,
    "--out-elf",
    elf,
    "--compiler",
    comp,
    "--cache-dir",
    cache,
    "--workers",
    "2",
    "--json"
  );
}

/// Link must succeed and report exactly `want-umiss` user-object recompiles; returns nil or an error string
// effects: !exec
[[nodiscard]] AlVal xat_xm_link(auto linker, auto comp, auto man, auto elf, auto cache, auto want_umiss, auto label) {
  return xat_bind_ok(
    ok(out, err),
    xat_exec_check(xat_xm_link_argv(linker, comp, man, elf, cache), "", label),
    [&]() -> AlVal {
      if (al_truthy(want_umiss) &&
        (!(al_truthy(xat_contains(out, al_cat("\"user_misses\": ", al_str(want_umiss), ",")))))) {
        return al_cat(label, " expected user_misses=", al_str(want_umiss), " got: ", xat_trunc(out, int64_t{400}));
      } else {
        return nullptr;
      }
    }()
  );
}

/// Execute a cross-module linked binary's 0-arg entry function and assert exact trimmed output.
// effects: !exec
[[nodiscard]] AlVal xat_xm_run(auto elf, auto fn, auto want, auto label) {
  const auto [ok, out, err] = xat_exec_check(al_list(elf, "--call", fn, "--args", "()"), "", label);
  if (al_is_null(ok) || (!(al_equal(xat_trim(out), want)))) {
    return al_cat(label, " expected ", want, " got ", xat_trunc(out, int64_t{160}));
  } else {
    return nullptr;
  }
}

/// Assert that `alien-link` fails with expected error tokens on an invalid cross-module build.
// effects: !exec
[[nodiscard]] AlVal xat_xm_reject(auto linker, auto comp, auto man, auto elf, auto cache, auto toks, auto label) {
  return xat_expect_fail_tokens(xat_xm_link_argv(linker, comp, man, elf, cache), toks, label);
}

/// Return cross-module base unit A defining structs, generic `Box`/`Opt`, ADT `E`, unique `mut`, and typed `fa`.
[[nodiscard]] AlVal xat_xm_a0() {
  return al_string_join(al_list(
    "(struct P (x any) (y any))",
    "(struct Q (a i64) (b i64))",
    "(struct V (x f64) (y f64))",
    "(struct (Box a) (v a))",
    "(data E (Lit (n i64)) (Neg (e E)) Zero)",
    "(data (Opt a) (Some (v a)) None)",
    "(def mut ((v !vec)) -> !vec (vec-set v 0 99))",
    "(def fa ((x i64)) -> i64 (+ x 1))",
    ""
  ), "\n");
}

/// Return cross-module consumer unit B exercising A's structs, ADTs, match, predicates, uniqueness, and generics.
[[nodiscard]] AlVal xat_xm_b() {
  return al_string_join(al_list(
    "(def tb ()",
    "  (let ((p (make-P 1 2)) (q (make-Q 3 4)) (v (make-V (f64 3) (f64 5))) (e (Neg (Lit 5))))",
    "    (+ (+ (P-x p) (Q-b q)) (+ (match e ((Neg (Lit n)) n) (_ 0)) (if (f64> (V-y v) (f64 2)) 100 0)))))",
    "(def tp () (if (and (P-p (make-P 1 2)) (and (E-p (Zero)) (Lit-p (Lit 1)))) 1 0))",
    "(def t2 () (vec-ref (mut (vec 1 2 3)) 0))",
    "(def tg () (let ((b (make-Box 7)) (o (Some 8))) (+ (Box-v b) (match o ((Some z) z) (None 0)))))",
    "(def tq ((q Q)) -> i64 (Q-a q))",
    "(def tqq () (tq (make-Q 9 1)))",
    ""
  ), "\n");
}

/// Verify cross-module XAO linking: structs/ADTs/generics/uniqueness, body-edit caching, interface invalidation, and cross-module type/uniqueness rejects.
// effects: (!fs !exec)
[[nodiscard]] AlVal xat_verify_linker_xmod(auto linker_bin, auto comp, auto td) {
  if (al_equal(linker_bin, "") || al_is_null(xat_stat_exists(linker_bin))) {
    return nullptr;
  } else {
    const auto xa = xat_path_join(td, "xm_a.aln");
    const auto xn = xat_path_join(td, "xm_n.aln");
    const auto xm = xat_path_join(td, "xm.manifest");
    const auto xc = xat_path_join(td, "xao_cache");
    const auto xe = xat_path_join(td, "xm_elf");
    const auto a0 = xat_xm_a0();
    const auto xb = xat_put_file(td, "xm_b.aln", xat_xm_b());
    const auto xd = xat_put_file(td, "xm_d.aln", "(def dd () 5)\n");
    const auto xmn = xat_put_file(td, "xm_n.manifest", al_cat(xa, "\n", xn, "\n"));
    (void)(al_write_file(xa, a0));
    (void)(al_write_file(xm, al_cat(xa, "\n", xb, "\n", xd, "\n")));
    return al_or(
      xat_xm_link(linker_bin, comp, xm, xe, xc, nullptr, "Phase6 xmod cold"),
      [&]() -> AlVal {
        return al_or(
          xat_xm_run(xe, "tb", "110", "Phase6 xmod struct/ADT/match"),
          [&]() -> AlVal {
            return al_or(
              xat_xm_run(xe, "tp", "1", "Phase6 xmod predicates"),
              [&]() -> AlVal {
                return al_or(
                  xat_xm_run(xe, "t2", "99", "Phase6 xmod unique call"),
                  [&]() -> AlVal {
                    return al_or(
                      xat_xm_run(xe, "tg", "15", "Phase6 xmod generic struct/data"),
                      [&]() -> AlVal {
                        return al_or(
                          xat_xm_run(xe, "tqq", "9", "Phase6 xmod typed struct param"),
                          [&]() -> AlVal {
                            return [&]() -> AlVal {
                              (void)(al_write_file(xa, al_cat(a0, ";; body-only edit\n(def fz () 3)\n")));
                              return al_or(
                                xat_xm_link(linker_bin, comp, xm, xe, xc, int64_t{1}, "Phase6 xmod 1-edit (body)"),
                                [&]() -> AlVal {
                                  return al_or(
                                    xat_xm_run(xe, "tb", "110", "Phase6 xmod after body edit"),
                                    [&]() -> AlVal {
                                      return [&]() -> AlVal {
                                        (void)(al_write_file(xa, xat_replace_first(
                                          a0,
                                          "(struct P (x any) (y any))",
                                          "(struct P (x any) (y any) (z any))"
                                        )));
                                        return al_or(
                                          xat_xm_reject(
                                            linker_bin,
                                            comp,
                                            xm,
                                            xe,
                                            xc,
                                            al_list("make-p"),
                                            "Phase6 xmod interface edit reaches B"
                                          ),
                                          [&]() -> AlVal {
                                            return [&]() -> AlVal {
                                              (void)(al_write_file(xa, a0));
                                              return al_or(
                                                xat_xm_link(
                                                  linker_bin,
                                                  comp,
                                                  xm,
                                                  xe,
                                                  xc,
                                                  int64_t{0},
                                                  "Phase6 xmod revert reuses objects"
                                                ),
                                                [&]() -> AlVal {
                                                  return al_or(
                                                    xat_xm_run(xe, "tb", "110", "Phase6 xmod after revert"),
                                                    [&]() -> AlVal {
                                                      return [&]() -> AlVal {
                                                        (void)(al_write_file(xn, "(def t1 () (let ((s (vec 1 2 3))) (list (mut s) s)))\n"));
                                                        return al_or(
                                                          xat_xm_reject(
                                                            linker_bin,
                                                            comp,
                                                            xmn,
                                                            xe,
                                                            xc,
                                                            al_list("Uniqueness error"),
                                                            "Phase6 xmod uniqueness (shared vec)"
                                                          ),
                                                          [&]() -> AlVal {
                                                            return [&]() -> AlVal {
                                                              (void)(al_write_file(xn, "(def t5 () (let ((f mut)) 1))\n"));
                                                              return al_or(
                                                                xat_xm_reject(
                                                                  linker_bin,
                                                                  comp,
                                                                  xmn,
                                                                  xe,
                                                                  xc,
                                                                  al_list("first-class"),
                                                                  "Phase6 xmod uniqueness (first-class)"
                                                                ),
                                                                [&]() -> AlVal {
                                                                  return [&]() -> AlVal {
                                                                    (void)(al_write_file(xn, "(def t6 () (fa \"str\"))\n"));
                                                                    return al_or(
                                                                      xat_xm_reject(
                                                                        linker_bin,
                                                                        comp,
                                                                        xmn,
                                                                        xe,
                                                                        xc,
                                                                        al_list("Type error"),
                                                                        "Phase6 xmod static type error"
                                                                      ),
                                                                      [&]() -> AlVal {
                                                                        return [&]() -> AlVal {
                                                                          (void)(al_write_file(xa, xat_replace_first(a0, "(def mut ((v !vec)) -> !vec", "(def mut ((v vec)) -> vec")));
                                                                          (void)(al_write_file(xn, "(def t1 () (let ((s (vec 1 2 3))) (list (mut s) s)))\n"));
                                                                          return xat_xm_link(
                                                                            linker_bin,
                                                                            comp,
                                                                            xmn,
                                                                            xe,
                                                                            xc,
                                                                            nullptr,
                                                                            "Phase6 xmod unique->plain signature change"
                                                                          );
                                                                        }();
                                                                      }
                                                                    );
                                                                  }();
                                                                }
                                                              );
                                                            }();
                                                          }
                                                        );
                                                      }();
                                                    }
                                                  );
                                                }
                                              );
                                            }();
                                          }
                                        );
                                      }();
                                    }
                                  );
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
            );
          }
        );
      }
    );
  }
}

/// Verify the standalone `alien` CLI compiles and runs a program; a missing CLI binary is logged as a skip.
// effects: (!io !fs !exec)
[[nodiscard]] std::tuple<AlVal, AlVal> xat_verify_cli_bin(auto cli_bin, auto comp, auto td) {
  if (al_equal(cli_bin, "") || al_is_null(xat_stat_exists(cli_bin))) {
    (void)(xat_skip("alien", "Phase 6 alien CLI ELF run", td));
    return std::make_tuple(nullptr, "cli:skip");
  } else {
    const auto src = xat_put_file(
      td,
      "cli_demo.aln",
      al_cat("(defun sq-sum (n acc) (if (<= n 0) acc (sq-sum (- n 1) (+ acc (* n n)))))\n", "(def wall-clo () -> i64 (!io !dyn) (let* ((f sys-wall-seconds) (w (funcall f))) (if (fx> w 1700000000) 1 0)))\n")
    );
    const auto [ok1, out1, err1] = xat_exec_check(
      al_list(
        cli_bin,
        "--native-compiler",
        comp,
        "--file",
        src,
        "--run",
        "sq-sum",
        "--args",
        "(100 0)"
      ),
      "",
      "Phase6 cli ELF"
    );
    if (al_is_null(ok1) || (!(al_equal(xat_last_nonempty_line(out1), "338350")))) {
      return std::make_tuple(al_cat("Phase6 cli ELF mismatch: ", out1), "cli:FAIL");
    } else {
      const auto [ok2, out2, err2] = xat_exec_check(
        al_list(cli_bin, "--native-compiler", comp, "--file", src, "--run", "wall-clo"),
        "",
        "Phase6 cli wall-clo ELF"
      );
      if (al_is_null(ok2) || (!(al_equal(xat_last_nonempty_line(out2), "1")))) {
        return std::make_tuple(al_cat("Phase6 cli wall-clo mismatch: ", out2), "cli:FAIL");
      } else {
        return std::make_tuple(nullptr, "cli:PASS");
      }
    }
  }
}

/// Phase 6: verify Pass-6 OS/binary builtins, `alien-eval`, `alien-link` (+ cross-module), and `alien` CLI integration.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xat_run_phase6(auto cfg, auto td) {
  const auto t0 = al_sys_time_ns();
  const auto comp = al_get(cfg, "compiler");
  return al_or(
    xat_verify_os_builtins(td),
    [&]() -> AlVal {
      return xat_bind_err(
        e_ev(s_ev),
        xat_verify_eval_bin(al_get(cfg, "eval"), td),
        xat_bind_err(
          e_lk(s_lk),
          xat_verify_linker_bin(al_get(cfg, "linker"), comp, td),
          xat_bind_err(
            e_cl(s_cl),
            xat_verify_cli_bin(al_get(cfg, "cli"), comp, td),
            al_or(
              xat_verify_linker_xmod(al_get(cfg, "linker"), comp, td),
              [&]() -> AlVal {
                return xat_pass(
                  t0,
                  "Phase 6",
                  al_cat("10/10 Pass-6 OS/binary builtins OK, ", s_ev, ", ", s_lk, "+xmod, ", s_cl)
                );
              }
            )
          )
        )
      );
    }
  );
}

/// First half of the Phase 7 fixture string list: structs, repeat helpers, SSE2 scanners, slice+GC and HAMT.
// local
[[nodiscard]] AlVal xat_p7_v2_src_a() {
  return al_list(
    "(defstruct p7-pt x y)",
    "(defstruct p7-box tag val)",
    "(defun p7-rep-loop (s k acc) (if (fx<= k 0) (bytes-concat acc) (p7-rep-loop s (fx- k 1) (cons s acc))))",
    "(defun p7-rep (s k) (p7-rep-loop s k nil))",
    "(defun p7-churn (n acc) (if (fx<= n 0) (car acc) (p7-churn (fx- n 1) (cons (list n (string-append \"g\" (number-to-string n))) nil))))",
    "(defun p7-sse ()",
    "  (let* ((ws70 (p7-rep \" \" 70))",
    "         (ws-long (string-append ws70 \"atom;end\"))",
    "         (a72 (p7-rep \"x\" 72))",
    "         (sa-long (string-append a72 \";comment\"))",
    "         (fb-long (string-append (p7-rep \"a\" 65) \"Z\" (p7-rep \"b\" 10)))",
    "         (b (bytes-concat (list (bytes-u64 123456789012345) (bytes-u64 -42) (bytes-u64 18446744073709551615) (bytes-u64 9223372036854775808)))))",
    "    (list",
    "      (bytes-skip-ws \"  \\t\\nhello\" 0)",
    "      (bytes-skip-ws \"  \\t\\nhello\" 4)",
    "      (bytes-skip-ws \"   \\t\\r\\n\" 0)",
    "      (bytes-skip-ws ws-long 0)",
    "      (bytes-skip-ws ws-long 15)",
    "      (bytes-skip-ws ws70 0)",
    "      (bytes-scan-atom \"hello-world(1)\" 0)",
    "      (bytes-scan-atom \"  foo)bar\" 2)",
    "      (bytes-scan-atom \"(abc)\" 0)",
    "      (bytes-scan-atom \"plain\" 0)",
    "      (bytes-scan-atom sa-long 0)",
    "      (bytes-scan-atom sa-long 50)",
    "      (bytes-scan-atom a72 0)",
    "      (bytes-find-byte \"hello!\" 0 111)",
    "      (bytes-find-byte \"hello!\" 5 111)",
    "      (bytes-find-byte \"hello!\" 0 122)",
    "      (bytes-find-byte fb-long 0 90)",
    "      (bytes-find-byte fb-long 65 90)",
    "      (bytes-find-byte fb-long 66 90)",
    "      (bytes-find-byte fb-long 0 113)",
    "      (bytes-i64-at b 0)",
    "      (bytes-i64-at b 8)",
    "      (bytes-i64-at b 16)",
    "      (bytes-i64-at b 24))))",
    "(defun p7-slice ()",
    "  (let* ((dyn (string-append (p7-rep \"X\" 40) \"FooBarBaz\" (p7-rep \"Y\" 40)))",
    "         (s1 (slice dyn 38 52))",
    "         (s2 (slice s1 2 11))",
    "         (s3 (slice s2 3 6))",
    "         (s0 (slice s2 0 0))",
    "         (sch (slice s2 0 1))",
    "         (_gc (p7-churn 12000 nil)))",
    "    (list",
    "      (slicep s2) (slicep dyn) (slicep nil)",
    "      (slice-len s0) (slice-len s1) (slice-len s2) (slice-len s3)",
    "      (slice-ref s2 0) (slice-ref s2 8) (slice-ref s2 -1) (slice-ref s2 -9)",
    "      (slice-to-string s0) (slice-to-string sch) (slice-to-string s3)",
    "      (eq (slice-to-symbol s3) 'bar)",
    "      (eq (slice-to-symbol (slice s2 0 3)) 'foo)",
    "      (slice-eq s3 \"Bar\")",
    "      (slice-eq \"Bar\" s3)",
    "      (slice-eq s3 (slice \"zzBarww\" 2 5))",
    "      (slice-eq s3 \"Baz\")",
    "      (slice-eq s2 s3)",
    "      (equal s3 (slice \"zzBarww\" 2 5)))))",
    "(defun p7-hamt-build (i n m) (if (fx>= i n) m (p7-hamt-build (fx+ i 1) n (map-put m (string-append \"k\" (number-to-string i)) (fx* i i)))))",
    "(defun p7-hamt-sum (i n m acc) (if (fx>= i n) acc (p7-hamt-sum (fx+ i 1) n m (fx+ acc (map-get m (string-append \"k\" (number-to-string i)))))))",
    "(defun p7-hamt-del-evens (i n m) (if (fx>= i n) m (p7-hamt-del-evens (fx+ i 2) n (map-del m (string-append \"k\" (number-to-string i))))))",
    "(defun p7-hamt ()",
    "  (let* ((m500 (p7-hamt-build 0 500 (make-map)))",
    "         (tot (p7-hamt-sum 0 500 m500 0))",
    "         (m250 (p7-hamt-del-evens 0 500 m500))",
    "         (m-noop (map-put m500 \"k42\" 1764))",
    "         (ma (map-put (make-map) 'alpha 123))",
    "         (ma-noop (map-put ma 'alpha 123))",
    "         (ma-diff (map-put ma 'alpha 124))",
    "         (mp (map-from-pairs (list (cons 'x 10) (cons \"y\" 20) (cons 'x 77))))",
    "         (me (map-from-pairs nil))",
    "         (mm (map-merge (map-from-pairs '((a . 1) (b . 2))) (map-from-pairs '((b . 99) (c . 3))))))",
    "    (list",
    "      (map-len m500) tot (map-len m250)",
    "      (map-has m250 \"k0\") (map-has m250 \"k498\") (map-get m250 \"k499\")",
    "      (map-len m500) (map-get m500 \"k100\")",
    "      (eq m500 m-noop) (eq ma ma-noop) (eq ma ma-diff)",
    "      (map-len mp) (map-get mp 'x) (map-get mp \"y\") (map-len me)",
    "      (map-len mm) (map-get mm 'a) (map-get mm 'b) (map-get mm 'c)",
    "      (equal (map-merge mm (make-map)) mm))))"
  );
}

/// Second half of the Phase 7 fixture string list: f64, match, pvec, pmap and 8-actor sys-exec probes.
// local
[[nodiscard]] AlVal xat_p7_v2_src_b() {
  return al_list(
    "(defun p7-f64 ()",
    "  (let* ((v0 (f64-vec-from-list nil))",
    "         (va (f64-vec-from-list (list (f64 \"1.5\") 2 (f64 \"-3.0\"))))",
    "         (vb (f64-vec-from-list (list 4 (f64 \"5.0\") 6))))",
    "    (list",
    "      (f64p (f64 5)) (f64p 5) (f64p \"5.0\")",
    "      (f64->str (f64 42)) (f64->str (f64 \"-3.25\"))",
    "      (f64->int (f64 \"3.75\")) (f64->int (f64 \"-3.75\"))",
    "      (f64->str (f64+ (f64 \"1.5\") (f64 \"2.25\")))",
    "      (f64->str (f64- (f64 10) (f64 \"3.5\")))",
    "      (f64->str (f64* (f64 \"2.5\") (f64 4)))",
    "      (f64->str (f64/ (f64 9) (f64 4)))",
    "      (f64->str (f64sqrt (f64 \"2.25\")))",
    "      (f64< (f64 \"1.5\") (f64 \"2.0\")) (f64< (f64 \"2.0\") (f64 \"1.5\"))",
    "      (f64> (f64 \"2.0\") (f64 \"1.5\")) (f64> (f64 \"1.5\") (f64 \"2.0\"))",
    "      (f64= (f64 \"3.5\") (f64+ (f64 1) (f64 \"2.5\"))) (f64= (f64 1) (f64 2))",
    "      (equal (f64 \"3.5\") (f64+ (f64 1) (f64 \"2.5\")))",
    "      (f64-vec-len v0) (f64-vec-len va)",
    "      (f64->str (f64-vec-ref va 0)) (f64->str (f64-vec-ref va 2))",
    "      (f64->str (f64-vec-dot va vb)))))",
    "(defun p7-match-sum (xs acc) (match xs (nil acc) ((cons h tl) (p7-match-sum tl (fx+ acc h)))))",
    "(defun p7-match-cnt (n acc) (match n (0 acc) (_ (p7-match-cnt (fx- n 1) (fx+ acc 1)))))",
    "(defun p7-struct-match ()",
    "  (let* ((p1 (make-p7-pt 10 20))",
    "         (p2 (p7-pt-with-x p1 99))",
    "         (bx (make-p7-box 'ok p1)))",
    "    (list",
    "      (p7-pt-p p1) (p7-pt-p '(1 2))",
    "      (p7-pt-x p1) (p7-pt-y p1) (p7-pt-x p2) (p7-pt-y p2)",
    "      (match bx ((p7-box 'ok (p7-pt a b)) (fx+ a b)) (_ -1))",
    "      (match '(10 20 30) ((list a b c) (fx+ a (fx* b c))) (_ 0))",
    "      (match '(7 8 9) ((cons h (cons m _)) (fx+ h m)) (_ 0))",
    "      (match 'unmatched ((list x) x) (_ 'wild-hit))",
    "      (p7-match-sum '(1 2 3 4 5 6 7 8 9 10) 0)",
    "      (p7-match-cnt 100000 0))))",
    "(defun p7-pvec-build (i n pv) (if (fx>= i n) pv (p7-pvec-build (fx+ i 1) n (pvec-push pv i))))",
    "(defun p7-pvec ()",
    "  (let* ((pv0 (pvec-empty))",
    "         (pv1 (p7-pvec-build 0 1500 pv0))",
    "         (pv2 (pvec-set pv1 500 999999))",
    "         (pv3 (pvec-set pv2 -1 888888)))",
    "    (list",
    "      (pvecp pv0) (pvecp #(1 2)) (pvecp nil)",
    "      (pvec-len pv0) (pvec-len pv1) (pvec-len pv3)",
    "      (pvec-ref pv1 0) (pvec-ref pv1 31) (pvec-ref pv1 32)",
    "      (pvec-ref pv1 500) (pvec-ref pv1 1023) (pvec-ref pv1 1024)",
    "      (pvec-ref pv1 1055) (pvec-ref pv1 1056) (pvec-ref pv1 1499)",
    "      (pvec-ref pv1 -1) (pvec-ref pv1 -1500)",
    "      (pvec-ref pv2 500) (pvec-ref pv2 1499)",
    "      (pvec-ref pv3 500) (pvec-ref pv3 -1))))",
    "(defun p7-row-add10 (row) (if (null row) nil (cons (fx+ (car row) 10) (p7-row-add10 (cdr row)))))",
    "(defun p7-pmap () !actors",
    "  (list",
    "    (pmap (lambda (x) (fx* x x)) '(1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16))",
    "    (pmap p7-row-add10 '((1 2 3 4) (5 6 7 8) (9 10 11 12) (13 14 15 16)))",
    "    (pmap (lambda (x) (fx+ x 1)) nil)",
    "    (pmap (lambda (x) (fx+ x 1)) '(41))))",
    "(defun p7-exec-loop (id k) !exec",
    "  (if (fx<= k 0) t",
    "    (let* ((pay (string-append \"w\" (number-to-string id) \"-\" (number-to-string k)))",
    "           (res (sys-exec (list \"cat\") pay)))",
    "      (if (and (fx= (car res) 0) (equal (cadr res) pay) (equal (nth 2 res) \"\"))",
    "        (p7-exec-loop id (fx- k 1)) nil))))",
    "(defun p7-exec-worker (parent id) (!actors !exec) (send parent (cons id (p7-exec-loop id 4))))",
    "(defun p7-spawn8 (me i) (!actors !exec) (if (fx>= i 8) nil (progn (spawn p7-exec-worker (list me i)) (p7-spawn8 me (fx+ i 1)))))",
    "(defun p7-collect8 (rem okc) !actors (if (fx<= rem 0) okc (let ((m (recv))) (p7-collect8 (fx- rem 1) (if (cdr m) (fx+ okc 1) okc)))))",
    "(defun p7-exec-actors () (!actors !exec) (let ((me (self))) (p7-spawn8 me 0) (let ((n (p7-collect8 8 0))) (list (fx= n 8) n))))"
  );
}

/// Return the Phase 7 Wave 1-3 fixture testing SSE2 scanners, slices+GC, HAMT, f64, `defstruct`+`match`, 32-way `pvec`, `pmap`, and 8-actor `sys-exec`.
[[nodiscard]] AlVal xat_p7_v2_src() {
  return al_string_join(al_append(xat_p7_v2_src_a(), xat_p7_v2_src_b()), "\n");
}

/// Verify every Phase 7 feature call matches expected output under both normal heap and 64KB GC.
// effects: !exec
[[nodiscard]] AlVal xat_check_p7_calls(auto bp, auto calls) {
  if (al_is_null(calls)) {
    return nullptr;
  } else {
    const auto c = al_head(calls);
    const auto fn = al_head(c);
    const auto exp_ = al_head(al_tail(c));
    const auto [ok1, out1, err1] = xat_exec_check(al_list(bp, "--call", fn), "", al_cat("P7 AOT ", fn));
    if (al_is_null(ok1) || (!(al_equal(xat_trim(out1), exp_)))) {
      return al_cat("Phase7 AOT ", fn, " mismatch:\n  GOT=", xat_trim(out1), "\n  EXP=", exp_);
    } else {
      const auto [ok2, out2, err2] = xat_exec_check(
        al_list(bp, "--gc-size", "65536", "--call", fn),
        "",
        al_cat("P7 GC64K ", fn)
      );
      if (al_is_null(ok2) || (!(al_equal(xat_trim(out2), exp_)))) {
        return al_cat("Phase7 GC64K ", fn, " mismatch:\n  GOT=", xat_trim(out2), "\n  EXP=", exp_);
      } else {
        return xat_check_p7_calls(bp, al_tail(calls));
      }
    }
  }
}

/// Phase 7: compile and verify all Wave 1-3 Alien v2 runtime capabilities, static/objdump checks, and slice GC survival.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xat_run_phase7(auto cfg, auto td) {
  const auto t0 = al_sys_time_ns();
  const auto comp = al_get(cfg, "compiler");
  const auto lp = xat_put_file(td, "p7_v2.aln", xat_p7_v2_src());
  const auto bp = xat_path_join(td, "p7_v2_elf");
  return al_or(
    xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", lp, bp, "Phase7 v2"),
    [&]() -> AlVal {
      return al_or(
        xat_first_err(
          al_list(
            xat_check_ldd_static(bp, "Phase7 ELF64"),
            xat_check_objdump_elf(bp, "Phase7 ELF64")
          )
        ),
        [&]() -> AlVal {
          return [&]() -> AlVal {
            const auto exp_sse = "(4 4 6 70 70 70 11 5 0 5 72 72 72 4 -1 -1 65 65 -1 -1 123456789012345 -42 -1 -9223372036854775808)";
            const auto exp_sl = "(t nil nil 0 14 9 3 70 122 122 70 \"\" \"F\" \"Bar\" t t t t t nil nil t)";
            const auto exp_hm = "(500 41541750 250 nil nil 249001 500 10000 t t nil 2 77 20 0 3 1 99 3 t)";
            const auto exp_f64 = "(t nil nil \"42.0\" \"-3.25\" 3 -3 \"3.75\" \"6.5\" \"10.0\" \"2.25\" \"1.5\" t nil t nil t nil t 0 3 \"1.5\" \"-3.0\" \"-2.0\")";
            const auto exp_sm = "(t nil 10 20 99 20 30 610 15 wild-hit 55 100000)";
            const auto exp_pv = "(t nil nil 0 1500 1500 0 31 32 500 1023 1024 1055 1056 1499 1499 0 999999 1499 999999 888888)";
            const auto exp_pm = "((1 4 9 16 25 36 49 64 81 100 121 144 169 196 225 256) ((11 12 13 14) (15 16 17 18) (19 20 21 22) (23 24 25 26)) nil (42))";
            const auto exp_ex = "(t 8)";
            return al_or(
              xat_check_p7_calls(
                bp,
                al_list(
                  al_list("p7-sse", exp_sse),
                  al_list("p7-slice", exp_sl),
                  al_list("p7-hamt", exp_hm),
                  al_list("p7-f64", exp_f64),
                  al_list("p7-struct-match", exp_sm),
                  al_list("p7-pvec", exp_pv),
                  al_list("p7-pmap", exp_pm),
                  al_list("p7-exec-actors", exp_ex)
                )
              ),
              [&]() -> AlVal {
                return [&]() -> AlVal {
                  const auto [ok_g, out_g, err_g] = xat_exec_check(
                    al_list(bp, "--gc-size", "65536", "--gc-stats", "--call", "p7-slice"),
                    "",
                    "Phase7 slice GC stats"
                  );
                  if (al_is_null(ok_g) || (!(al_equal(xat_trim(out_g), exp_sl)))) {
                    return al_cat("Phase7 slice GC64K stats mismatch: ", out_g);
                  } else {
                    const auto gc_n = xat_extract_int_after(err_g, "GC_COLLECTIONS=");
                    if (gc_n < int64_t{3}) {
                      return al_cat("Phase7 slice expected >=3 GCs, got ", al_str(gc_n));
                    } else {
                      return xat_pass(
                        t0,
                        "Phase 7",
                        al_cat("Wave 1-3 pure-by-default + ", xat_objdump_note(), ": SSE2, slice+GC(", al_str(gc_n), "), ", "HAMT(eq-noop/merge), f64+vec, defstruct+match(100k TCO), ", "pvec(1500), pmap(pool+nested), 8-actor sys-exec OK")
                      );
                    }
                  }
                }();
              }
            );
          }();
        }
      );
    }
  );
}

/// Return the Phase 8 -O2 differential fixture exercising leaf TCO, escape slices, FBIP spine reuse, `mv-let`, 6-arg TCO, cons batching, and peel inlining.
[[nodiscard]] AlVal xat_p8_o2_src() {
  return al_string_join(al_list(
    "(defun o2-make-alist (n acc)",
    "  (if (fx<= n 0) acc",
    "    (o2-make-alist (fx- n 1)",
    "      (cons (cons (string-to-symbol (string-append \"k\" (number-to-string n))) (fx* n 3)) acc))))",
    "(defun o2-lenv-find (key env)",
    "  (if (null env) nil",
    "    (if (eq (car (car env)) key)",
    "      (cdr (car env))",
    "      (o2-lenv-find key (cdr env)))))",
    "(defun o2-sum-bytes (s i n acc)",
    "  (if (fx>= i n) acc",
    "    (o2-sum-bytes s (fx+ i 1) n (fx+ acc (char-code-at s i)))))",
    "(defun o2-swap-loop (n a b)",
    "  (if (fx<= n 0) (list a b)",
    "    (o2-swap-loop (fx- n 1) b (fx+ a 1))))",
    "(defun o2-slice-sym (s i j)",
    "  (let ((sl (slice s i j)))",
    "    (slice-to-symbol sl)))",
    "(defun o2-slice-branch (s i j flag tbl)",
    "  (let ((sl (slice s i j)))",
    "    (if flag (slice-to-symbol sl) (map-get tbl sl))))",
    "(defun o2-slice-sink (s i j tbl val)",
    "  (let ((sl (slice s i j)))",
    "    (if (map-has tbl sl)",
    "      (map-get tbl sl)",
    "      (let ((m2 (map-put tbl sl val)))",
    "        (list (map-len m2) (map-get m2 (substring s i j)))))))",
    "(defun o2-slice-eq-check (s i j)",
    "  (let ((sl (slice s i j)))",
    "    (list (slice-eq sl \"Gamma\") (slice-eq \"Gamma\" sl) (slice-eq sl \"Delta\"))))",
    "(defun-local o2-fbip-loop (n stk acc)",
    "  (if (fx<= n 0)",
    "    (list acc (car (car stk)))",
    "    (if (fx= (fxmod n 3) 0)",
    "      (o2-fbip-loop (fx- n 1) (cons nil stk) (fx+ acc 1))",
    "      (o2-fbip-loop (fx- n 1) (cons (cons n (car stk)) (cdr stk)) (fx+ acc (fxmod n 7))))))",
    "(defun-local o2-fbip-nil-guard (n stk acc)",
    "  (if (fx<= n 0)",
    "    (list acc (car stk))",
    "    (o2-fbip-nil-guard (fx- n 1) (cons n (cdr stk)) (fx+ acc n))))",
    "(defun o2-mv-leaf (x)",
    "  (if (fx< x 0)",
    "    (error \"o2-mv-leaf: negative\")",
    "    (values (fx+ x 1) (fx* x 2) (fx- x 3))))",
    "(defun o2-mv3 (x)",
    "  (if (fx= x 0)",
    "    (values 0 0 0)",
    "    (o2-mv-leaf x)))",
    "(defun o2-mv-use (x)",
    "  (mv-let (a b c) (o2-mv3 x)",
    "    (list a b c)))",
    "(defun o2-tco6 (n idx a b c d)",
    "  (if (fx<= n 0)",
    "    (list idx a b c d)",
    "    (let* ((p (cons (fx+ n a) (fx+ idx b)))",
    "           (u (car p))",
    "           (v (cdr p)))",
    "      (o2-tco6 (fx- n 1) (fx+ idx (fxmod (fx+ u v) 7)) a b c d))))",
    "(defun o2-cons-batch (n acc)",
    "  (if (fx<= n 0)",
    "    (list (car (car acc)) (cdr (car acc)) (car (cdr acc)))",
    "    (o2-cons-batch (fx- n 1) (cons (cons n (fx+ n 1)) (cons (fx* n 2) acc)))))",
    "(defun o2-skip-line (s i n)",
    "  (if (fx>= i n) i",
    "    (if (fx= (char-code-at s i) 10) (fx+ i 1)",
    "      (o2-skip-line s (fx+ i 1) n))))",
    "(defun o2-skip-ws (s i n)",
    "  (if (fx>= i n) i",
    "    (let ((c (char-code-at s i)))",
    "      (if (or (fx= c 32) (or (fx= c 9) (or (fx= c 10) (fx= c 13))))",
    "        (o2-skip-ws s (fx+ i 1) n)",
    "        (if (fx= c 59)",
    "          (o2-skip-ws s (o2-skip-line s (fx+ i 1) n) n)",
    "          i)))))",
    "(defun o2-run-all ()",
    "  (let* ((env (o2-make-alist 50 nil))",
    "         (tbl0 (map-put (map-put (make-map) \"Alpha\" 123) \"Gamma\" 456))",
    "         (tbls (map-put (map-put (make-map) (slice \"zzAlphaww\" 2 7) 888) (slice \"qqGammaee\" 2 7) 999))",
    "         (s-ws \"  \\t; skip comment\\n  ; second\\n  target\")",
    "         (pos (o2-skip-ws s-ws 0 (string-length s-ws))))",
    "    (list",
    "      (o2-lenv-find 'k1 env) (o2-lenv-find 'k25 env) (o2-lenv-find 'k50 env) (o2-lenv-find 'nope env)",
    "      (o2-sum-bytes \"Hello-O2!\" 0 9 0)",
    "      (o2-swap-loop 101 10 20)",
    "      (eq (o2-slice-sym \"xxAlphayy\" 2 7) 'alpha)",
    "      (eq (o2-slice-branch \"xxAlphayy\" 2 7 t tbl0) 'alpha)",
    "      (o2-slice-branch \"xxAlphayy\" 2 7 nil tbl0)",
    "      (o2-slice-branch \"xxAlphayy\" 2 7 nil tbls)",
    "      (o2-slice-branch \"xxMissing\" 2 9 nil tbls)",
    "      (o2-slice-sink \"xxAlphayy\" 2 7 tbl0 99)",
    "      (o2-slice-sink \"xxBetayy\" 2 6 tbl0 777)",
    "      (o2-slice-eq-check \"zzGammaww\" 2 7)",
    "      (o2-fbip-loop 5000 (list nil) 0)",
    "      (o2-fbip-nil-guard 10 nil 0)",
    "      (o2-mv-use 0)",
    "      (o2-mv-use 7)",
    "      (o2-tco6 200 1 11 22 33 44)",
    "      (o2-cons-batch 4000 nil)",
    "      pos",
    "      (substring s-ws pos (string-length s-ws)))))"
  ), "\n");
}

/// Verify `alien -O2` produces a binary whose output matches the Phase 8 differential baseline.
// effects: (!fs-ro !exec)
[[nodiscard]] std::tuple<AlVal, AlVal> xat_verify_cli_o2(auto cli_bin, auto comp, auto lp, auto bp_cli, auto exp_out) {
  if (al_equal(cli_bin, "") || al_is_null(xat_stat_exists(cli_bin))) {
    return std::make_tuple(nullptr, "cli-o2:skip");
  } else {
    const auto [ok1, out1, err1] = xat_exec_check(
      al_list(cli_bin, "--native-compiler", comp, "--file", lp, "-O2", "--out-elf", bp_cli),
      "",
      "Phase8 cli -O2 build"
    );
    if (al_is_null(ok1)) {
      return std::make_tuple(al_cat("Phase8 cli -O2 build failed: ", out1), "cli-o2:FAIL");
    } else {
      const auto [ok2, out2, err2] = xat_exec_check(al_list(bp_cli, "--call", "o2-run-all"), "", "Phase8 cli -O2 run");
      if (al_is_null(ok2) || (!(al_equal(xat_trim(out2), exp_out)))) {
        return std::make_tuple(al_cat("Phase8 cli -O2 parity mismatch:\n  GOT=", xat_trim(out2), "\n  EXP=", exp_out), "cli-o2:FAIL");
      } else {
        return std::make_tuple(nullptr, "cli-o2:PASS");
      }
    }
  }
}

/// Phase 8: compile the -O2 suite at -O1 and -O2 and verify exact `-O1 == -O2 == GC64K == cli -O2` parity plus objdump.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xat_run_phase8(auto cfg, auto td) {
  const auto t0 = al_sys_time_ns();
  const auto comp = al_get(cfg, "compiler");
  const auto cli_bin = al_get(cfg, "cli");
  const auto lp = xat_put_file(td, "p8_o2.aln", xat_p8_o2_src());
  const auto bp1 = xat_path_join(td, "p8_o1_elf");
  const auto bp2 = xat_path_join(td, "p8_o2_elf");
  const auto bp_cli = xat_path_join(td, "p8_cli_o2_elf");
  const auto ce1 = xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", lp, bp1, "Phase8 -O1");
  const auto ce2 = xat_compile_elf(comp, "xa-compile-air-m4b-elf-o2", lp, bp2, "Phase8 -O2");
  return al_or(
    xat_first_err(al_list(ce1, ce2)),
    [&]() -> AlVal {
      return al_or(
        xat_first_err(
          al_list(
            xat_check_ldd_static(bp2, "Phase8 -O2 ELF64"),
            xat_check_objdump_elf(bp2, "Phase8 -O2 ELF64")
          )
        ),
        [&]() -> AlVal {
          return xat_bind_ok(
            ok1(out1, err1),
            xat_exec_check(al_list(bp1, "--call", "o2-run-all"), "", "Phase8 -O1 run"),
            xat_bind_ok(
              ok2(out2, err2),
              xat_exec_check(al_list(bp2, "--call", "o2-run-all"), "", "Phase8 -O2 run"),
              [&]() -> AlVal {
                const auto s1 = xat_trim(out1);
                const auto s2 = xat_trim(out2);
                if (!(al_equal(s1, s2))) {
                  return al_cat("Phase8 -O1 vs -O2 parity mismatch:\n  O1=", s1, "\n  O2=", s2);
                } else {
                  const auto [ok1g, out1g, err1g] = xat_exec_check(
                    al_list(bp1, "--gc-size", "65536", "--call", "o2-run-all"),
                    "",
                    "Phase8 -O1 GC64K"
                  );
                  if (al_is_null(ok1g) || (!(al_equal(xat_trim(out1g), s1)))) {
                    return al_cat("Phase8 -O1 GC64K mismatch: ", out1g);
                  } else {
                    const auto [ok2g, out2g, err2g] = xat_exec_check(
                      al_list(bp2, "--gc-size", "65536", "--gc-stats", "--call", "o2-run-all"),
                      "",
                      "Phase8 -O2 GC64K"
                    );
                    if (al_is_null(ok2g) || (!(al_equal(xat_trim(out2g), s1)))) {
                      return al_cat("Phase8 -O2 GC64K mismatch: ", out2g);
                    } else {
                      return xat_bind_err(
                        e_cli(s_cli),
                        xat_verify_cli_o2(cli_bin, comp, lp, bp_cli, s1),
                        [&]() -> AlVal {
                          const auto gc_n = xat_extract_int_after(err2g, "GC_COLLECTIONS=");
                          const auto ms = xat_ms_since(t0);
                          (void)(al_print(al_cat("  [PASS] Phase 8 (", al_str(ms), " ms): ", "-O1 == -O2 exact parity + ", xat_objdump_note(), " + GC64K(", al_str(gc_n), "): ", "leaf-TCO, escape-slice, FBIP(5000+nil-guard), mv3, tco6, cons2, peel-inline, ", s_cli)));
                          return nullptr;
                        }()
                      );
                    }
                  }
                }
              }()
            )
          );
        }
      );
    }
  );
}

/// Return the Phase 9 gradual-typing fixture exercising typed structs, unboxed f64 ops, polymorphic `len`/`at`/`put`/`str`/`sym`/`int`, and dynamic ops.
[[nodiscard]] AlVal xat_p9_types_src() {
  return al_string_join(al_list(
    "(defstruct pt2 (x i64) (y i64))",
    "(defstruct vec3 (x f64) (y f64) (z f64))",
    "(defstruct box1 (val i64))",
    "(defstruct leg2 (a b))",
    "(struct seg (s str) (a i64) (b i64))",
    "(defun p9-add-i64 ((a i64) (b i64)) -> i64 (fx+ a b))",
    "(defun-local p9-str-sum ((s str) (i i64) (n i64) (acc i64)) -> i64",
    "  (if (fx>= i n) acc",
    "    (p9-str-sum s (fx+ i 1) n (fx+ acc (char-code-at s i)))))",
    "(defun p9-dot3 ((a vec3) (b vec3)) -> f64",
    "  (f64+ (f64* (vec3-x a) (vec3-x b))",
    "        (f64+ (f64* (vec3-y a) (vec3-y b))",
    "              (f64* (vec3-z a) (vec3-z b)))))",
    "(def- p9-f64-overload ((a vec3) (b vec3)) -> f64",
    "  (+ (* (vec3-x a) (vec3-x b)) (* (vec3-y a) (vec3-y b)) (* (vec3-z a) (vec3-z b))))",
    "(def- p9-f64-ops ((x f64) (y f64))",
    "  (list (int (+ x y)) (int (- x y)) (int (* x y)) (int (/ x y))",
    "        (< x y) (> x y) (= x y)",
    "        (if (< x y) 11 12)",
    "        (if (> x y) 21 22)",
    "        (if (= x x) 31 32)",
    "        (if (= x y) 41 42)))",
    "(defun p9-pair-sum ((p pair)) -> i64 (fx+ (car p) (cdr p)))",
    "(defun p9-vec-second ((v vec)) -> i64 (vec-ref v 2))",
    "(defun-local p9-f64vec-sum ((fv f64-vec) (i i64) (n i64) (acc f64)) -> f64",
    "  (if (fx>= i n) acc",
    "    (p9-f64vec-sum fv (fx+ i 1) n (f64+ acc (f64-vec-ref fv i)))))",
    "(defun p9-typed-lets ((n i64)) -> i64",
    "  (let (((x i64) (fx+ n 5))",
    "        ((y f64) (f64 3)))",
    "    (let* (((a i64) (fx* x 2))",
    "           ((b f64) (f64+ (f64 a) y)))",
    "      (f64->int b))))",
    "(defun p9-vec-arities ()",
    "  (let* ((v0 (vec))",
    "         (v1a (vec 10)) (v1b (vec (fx+ 5 5)))",
    "         (v2a (vec 1 2)) (v2b (vec (fx+ 0 1) (fx+ 1 1)))",
    "         (v3a (vec 1 2 3)) (v3b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2)))",
    "         (v4a (vec 1 2 3 4)) (v4b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2) (fx+ 2 2)))",
    "         (v5a (vec 1 2 3 4 5)) (v5b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2) (fx+ 2 2) (fx+ 2 3)))",
    "         (v6a (vec 1 2 3 4 5 6)) (v6b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2) (fx+ 2 2) (fx+ 2 3) (fx+ 3 3))))",
    "    (list (vec-len v0) (vec-ref v1a 0) (vec-ref v1b 0)",
    "          (vec-ref v2a 1) (vec-ref v2b 1)",
    "          (vec-ref v3a 2) (vec-ref v3b 2)",
    "          (vec-ref v4a 3) (vec-ref v4b 3)",
    "          (vec-ref v5a 4) (vec-ref v5b 4)",
    "          (vec-ref v6a 5) (vec-ref v6b 5))))",
    "(defun-local p9-churn-loop ((i i64) (acc i64)) -> i64",
    "  (if (fx<= i 0) acc",
    "    (let* (((p pt2) (make-pt2 i (fx+ i 1)))",
    "           ((b box1) (make-box1 (pt2-x p)))",
    "           ((v vec) (vec i (pt2-y p) (box1-val b))))",
    "      (p9-churn-loop (fx- i 1) (fx+ acc (fx+ (vec-ref v 0) (vec-ref v 2)))))))",
    "(defun p9-f64-cmp ()",
    "  (list (f64< (f64 1) (f64 2)) (f64> (f64 1) (f64 2)) (f64= (f64 5) (f64 5))",
    "        (if (f64< (f64 2) (f64 5)) 11 22)",
    "        (if (f64> (f64 2) (f64 5)) 11 22)",
    "        (if (f64= (f64 5) (f64 5)) 33 44)))",
    "(defun p9-preds ((n i64))",
    "  (let ((anyv (if (fx= (p9-add-i64 n 2) 5) \"hi\" 0)))",
    "    (list (stringp \"ok\") (stringp anyv)",
    "          (vecp (make-pt2 1 2)) (pairp (cons 1 2))",
    "          (f64p (f64 1)) (numberp 42) (numberp anyv))))",
    "(defun p9-opt-checks ((x i64)) -> i64",
    "  (let ((dead (cons x 99))",
    "        (p (cons (fx+ x 0) (fx* 1 20)))",
    "        (k (fx* x 1))",
    "        (z (fx* x 0)))",
    "    (let* ((a x)",
    "           (b a)",
    "           (dead2 (vec a b 3))",
    "           (c (if (not (fx< b 5)) (vec-ref (vec 100 b 300) 1) 999))",
    "           (d (if (null (fx= b 10)) 888 (vec-len (vec b 1 2 3))))",
    "           (e (fx+ (car (cons c 0)) (cdr (cons 0 d)))))",
    "      (fx+ (fx+ (car p) (cdr p))",
    "           (fx+ (fx+ k z)",
    "                (fx+ e (fx+ (if (not nil) 7 8) (if (not t) 7 8))))))))",
    "(def- p9-mv-pair ((x i64)) (values (+ x 10) (* x 2)))",
    "(def- p9-dyn ((x any)) -> any x)\n(def- p9-poly-static ((s str) (v vec) (sg seg) (m map) (sl slice) (fv f64-vec) (pr pair) (ls list))",
    "  (let* (((m0 map) (map))",
    "         ((m2 map) (put m 'k4 40))",
    "         ((m3 map) (del m2 'k1))",
    "         ((v2 vec) (put v 1 88))",
    "         ((sg2 vec) (put (p9-dyn sg) 2 99))",
    "         ((n0 i64) 55)",
    "         ((x0 f64) (f64 3))",
    "         ((sy sym) 'bar))",
    "    (list",
    "      (list (len s) (len v) (len sg) (len m0) (len m) (len sl) (len fv) (len pr) (len ls))",
    "      (list (at s 1) (at v 2) (at sg 3) (at sl 1) (int (at fv 2)) (at pr 1) (at ls 2))",
    "      (list (len m2) (get m2 'k4) (has m 'k1) (has m3 'k1) (len m3) (at v2 1) (at sg2 2) (seg-a sg))",
    "      (list (str n0) (str x0) (str 'ok) (str sl) (str s))",
    "      (list (sym \"foo\") (sym (slice s 1 4)) (sym sy))",
    "      (list (int x0) (int \"123\") (int n0))",
    "      (list (cat) (cat \"x\") (cat \"a\" \"b\") (cat \"a\" \"b\" \"c\" \"d\"))",
    "      (list (sub s 1 4) (byte s 0)))))",
    "(def- p9-slice-escape ((s str) (i i64) (j i64) (m map))",
    "  (list (sym (slice s i j)) (str (slice s i j)) (get m (slice s i j))))",
    "(def- p9-dyn-ops (c i m)",
    "  (list (len c) (at c i) (str i) (sym \"DynSym\") (int \"42\")",
    "        (len (put m 'z 99)) (funcall len c) (apply cat (list \"a\" \"b\" \"c\"))))",
    "(def p9-run-all ()",
    "  (let* (((va vec3) (make-vec3 (f64 3) (f64 4) (f64 0)))",
    "         ((vb vec3) (make-vec3 (f64 3) (f64 4) (f64 12)))",
    "         ((d f64) (p9-dot3 va vb))",
    "         ((fv f64-vec) (f64-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4))))",
    "         (sl (slice \"abcdef\" 1 5))",
    "         (lg (make-leg2 13 29))",
    "         ((sg seg) (make-seg \"abcdef\" 1 4))",
    "         ((m1 map) (map 'k1 10 'k2 20 'k3 30))",
    "         ((ms map) (map (slice \"xxbcdyy\" 2 5) 77 (slice \"qqefzz\" 2 4) 88))",
    "         (v3 (vec 10 20 30))",
    "         (pr (cons 11 (cons 22 nil)))",
    "         (ls (list 11 22 33)))",
    "    (bind (u v) (p9-mv-pair 7)",
    "      (list",
    "        (p9-add-i64 19 23)",
    "        (p9-str-sum \"ABC\" 0 (len \"ABC\") 0)",
    "        (f64->int (f64sqrt d))",
    "        (p9-pair-sum (cons 17 25))",
    "        (p9-typed-lets 10)",
    "        (p9-vec-arities)",
    "        (p9-churn-loop 3000 0)",
    "        (p9-f64-cmp)",
    "        (f64->int (p9-f64vec-sum fv 0 4 (f64 0)))",
    "        (list (slice-ref sl 0) (slice-ref sl 3) (slice-ref sl -1) (slice-ref sl -4))",
    "        (p9-preds 3)",
    "        (p9-opt-checks 10)",
    "        (pt2-x (make-pt2 7 9))",
    "        (if (not nil) 9)",
    "        (if (not t) 9)",
    "        (list (fxand 15 6) (fxor 8 3) (fxxor 12 10) (fxshl 3 4) (fxshr 64 3))",
    "        (fx+ (leg2-a lg) (leg2-b lg))",
    "        (p9-vec-second (make-pt2 33 77))",
    "        (+ u v)",
    "        (int (p9-f64-overload va vb))",
    "        (p9-f64-ops (f64 6) (f64 3))",
    "        (p9-poly-static \"abcdef\" v3 sg m1 sl fv pr ls)",
    "        (p9-slice-escape \"abcdef\" 1 4 ms)",
    "        (list (p9-dyn-ops \"ABCD\" 2 (map 'a 1))",
    "              (p9-dyn-ops v3 1 (map))",
    "              (p9-dyn-ops ls 2 (map 'k 5))",
    "              (p9-dyn-ops sl 0 (map)))))))"
  ), "\n");
}


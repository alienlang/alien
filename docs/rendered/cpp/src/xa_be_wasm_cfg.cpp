// [Alien pure view (cpp) | 155 fns, 0 structs | 4 effectful]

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
inline std::string al_format_sexp(const AlVal&) { return {}; }
inline std::string al_string_downcase(std::string s) {
  for (char& c : s) { if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32); }
  return s;
}
inline bool al_string_eq_at(const std::string& s, int64_t pos, const std::string& pat) {
  if (pos < 0 || static_cast<std::size_t>(pos) + pat.size() > s.size()) return false;
  return s.compare(static_cast<std::size_t>(pos), pat.size(), pat) == 0;
}
inline AlVal al_print(const AlVal&) { return nullptr; }
template <typename C> inline std::string al_bytes_concat(const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; for (const auto& s : xs) out += al_str(s); return out;
  } else { (void)xs; return {}; }
}
inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }
inline std::string al_bytes_u32(int64_t) { return std::string(4, '\0'); }
inline std::string al_bytes_u64(int64_t) { return std::string(8, '\0'); }
template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }
inline std::vector<std::string> al_sys_argv() { return {}; }

[[nodiscard]] AlVal xa_be_wasm_scfg_loop_bfs_ps(auto ps, auto wl, auto rpreds, auto body);
[[nodiscard]] AlVal xa_be_wasm_scfg_preds_from_succs(auto i, auto nr, auto succs, auto preds);
[[nodiscard]] AlVal xa_be_wasm_q_need_all(auto quos, auto mx);
[[nodiscard]] AlVal xa_be_wasm_qs_qid_map(auto sq, auto m);
[[nodiscard]] AlVal xa_be_wasm_diet_blks_call_p(auto blks, auto bi, auto nb, auto callee);
[[nodiscard]] AlVal xa_be_wasm_diet_insts_call_p(auto insts, auto i, auto ni, auto callee);

/// Append unique elements of `xs` onto `acc` (preserving order of first appearance).
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_uniq(auto xs, auto seen, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else if (!(al_is_null(al_get(seen, al_head(xs))))) {
    return xa_be_wasm_scfg_uniq(al_tail(xs), seen, acc);
  } else {
    return xa_be_wasm_scfg_uniq(
      al_tail(xs),
      al_put(seen, al_head(xs), true),
      al_cons(al_head(xs), acc)
    );
  }
}

/// Build unique block-index successor map `bi -> (list succ-idx ...)` for blocks `i..nb-1`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_succs(auto blks, auto i, auto nb, auto bidx, auto m) {
  if (i >= nb) {
    return m;
  } else {
    const auto tm = xa_air_blk_term(xa_air_v_blk_at(blks, i));
    const auto s0 = al_if(al_is_null(tm), [&]() { return nullptr; }, [&]() { return xa_be_wasm_names_to_idx(xa_be_wasm_term_succs(tm), bidx, nullptr); });
    return xa_be_wasm_scfg_succs(
      blks,
      al_fx_add(i, int64_t{1}),
      nb,
      bidx,
      al_put(m, i, xa_be_wasm_scfg_uniq(s0, AlMap{}, nullptr))
    );
  }
}

/// Push unvisited children of `u` onto DFS stack and record active-stack back-edges `(u . v)`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_dfs_kids(auto u, auto kids, auto vis, auto on_stk, auto push_rev, auto back) {
  if (al_is_null(kids)) {
    return al_cons(push_rev, back);
  } else {
    const auto v = al_head(kids);
    if (!(al_is_null(al_get(on_stk, v)))) {
      return xa_be_wasm_scfg_dfs_kids(
        u,
        al_tail(kids),
        vis,
        on_stk,
        push_rev,
        al_cons(al_cons(u, v), back)
      );
    } else if (al_is_null(al_get(vis, v))) {
      return xa_be_wasm_scfg_dfs_kids(
        u,
        al_tail(kids),
        vis,
        on_stk,
        al_cons(al_cons(al_sym("enter"), v), push_rev),
        back
      );
    } else {
      return xa_be_wasm_scfg_dfs_kids(u, al_tail(kids), vis, on_stk, push_rev, back);
    }
  }
}

/// Prepend reversed list `xs` onto `ys` (preserving original order of `xs` at front of `ys`).
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_push_rev(auto xs, auto ys) {
  if (al_is_null(xs)) {
    return ys;
  } else {
    return xa_be_wasm_scfg_push_rev(al_tail(xs), al_cons(al_head(xs), ys));
  }
}

/// Iterative DFS from block 0 producing `(list rpo vis back-edges)`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_dfs(auto stk, auto succs, auto vis, auto on_stk, auto rpo, auto back) {
  if (al_is_null(stk)) {
    return al_list(rpo, vis, back);
  } else {
    const auto top = al_head(stk);
    const auto rem = al_tail(stk);
    const auto tag = al_head(top);
    const auto u = al_tail(top);
    if (al_eq(tag, al_sym("exit"))) {
      return xa_be_wasm_scfg_dfs(rem, succs, vis, al_put(on_stk, u, nullptr), al_cons(u, rpo), back);
    } else if (!(al_is_null(al_get(vis, u)))) {
      return xa_be_wasm_scfg_dfs(rem, succs, vis, on_stk, rpo, back);
    } else {
      const auto vis1 = al_put(vis, u, true);
      const auto on1 = al_put(on_stk, u, true);
      const auto kr = xa_be_wasm_scfg_dfs_kids(u, al_get(succs, u), vis1, on1, nullptr, back);
      const auto stk1 = xa_be_wasm_scfg_push_rev(
        al_reverse(al_head(kr)),
        al_cons(al_cons(al_sym("exit"), u), rem)
      );
      return xa_be_wasm_scfg_dfs(stk1, succs, vis1, on1, rpo, al_tail(kr));
    }
  }
}

/// Map each reachable block index in `rpo` to its RPO number `0..nr-1`, returning the `orig-bi -> rpo-idx` map.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_rpo_pos(auto rpo, auto i, auto m) {
  if (al_is_null(rpo)) {
    return m;
  } else {
    return xa_be_wasm_scfg_rpo_pos(
      al_tail(rpo),
      al_fx_add(i, int64_t{1}),
      al_put(m, al_head(rpo), i)
    );
  }
}

/// Remap a single successor list from original block indices to RPO indices.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_map_idxs(auto xs, auto rpos, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto ri = al_get(rpos, al_head(xs));
    return xa_be_wasm_scfg_map_idxs(
      al_tail(xs),
      rpos,
      al_if(al_is_null(ri), [&]() { return acc; }, [&]() { return al_cons(ri, acc); })
    );
  }
}

/// Record RPO predecessor `u` onto every RPO successor in `vs` inside `rpreds`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_add_preds(auto u, auto vs, auto rpreds) {
  if (al_is_null(vs)) {
    return rpreds;
  } else {
    const auto v = al_head(vs);
    const auto cur = al_get(rpreds, v);
    return xa_be_wasm_scfg_add_preds(
      u,
      al_tail(vs),
      al_put(rpreds, v, al_cons(u, al_if(al_is_null(cur), [&]() { return nullptr; }, [&]() { return cur; })))
    );
  }
}

/// Populate RPO-indexed `rsuccs` and `rpreds` across `rpo` list from index `ri`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_rgraph(auto rpo, auto ri, auto rpos, auto succs, auto rsuccs, auto rpreds) {
  if (al_is_null(rpo)) {
    return al_cons(rsuccs, rpreds);
  } else {
    const auto vs = xa_be_wasm_scfg_map_idxs(al_get(succs, al_head(rpo)), rpos, nullptr);
    return xa_be_wasm_scfg_rgraph(
      al_tail(rpo),
      al_fx_add(ri, int64_t{1}),
      rpos,
      succs,
      al_put(rsuccs, ri, vs),
      xa_be_wasm_scfg_add_preds(ri, vs, rpreds)
    );
  }
}

/// Intersect two dominator tree paths in RPO indices (`a`, `b`) until they meet.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_dom_inter(auto a, auto b, auto idom) {
  if (a == b) {
    return a;
  } else if (a > b) {
    return xa_be_wasm_scfg_dom_inter(al_get(idom, a), b, idom);
  } else {
    return xa_be_wasm_scfg_dom_inter(a, al_get(idom, b), idom);
  }
}

/// Compute candidate immediate dominator of RPO node `i` from its processed predecessors `ps`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_idom_node(auto ps, auto idom, auto cur) {
  if (al_is_null(ps)) {
    return cur;
  } else {
    const auto p = al_head(ps);
    if (al_is_null(al_get(idom, p))) {
      return xa_be_wasm_scfg_idom_node(al_tail(ps), idom, cur);
    } else if (al_is_null(cur)) {
      return xa_be_wasm_scfg_idom_node(al_tail(ps), idom, p);
    } else {
      return xa_be_wasm_scfg_idom_node(al_tail(ps), idom, xa_be_wasm_scfg_dom_inter(p, cur, idom));
    }
  }
}

/// One Cooper-Harvey-Kennedy sweep updating `idom` across RPO indices `1..nr-1`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_idom_sweep(auto i, auto nr, auto rpreds, auto idom, auto changed) {
  if (i >= nr) {
    return al_cons(idom, changed);
  } else {
    const auto ni = xa_be_wasm_scfg_idom_node(al_get(rpreds, i), idom, nullptr);
    const auto old = al_get(idom, i);
    const auto ch = ((!al_is_null(ni)) && (!(al_equal(ni, old))));
    return xa_be_wasm_scfg_idom_sweep(
      al_fx_add(i, int64_t{1}),
      nr,
      rpreds,
      al_if(al_truthy(ch), [&]() { return al_put(idom, i, ni); }, [&]() { return idom; }),
      al_or(changed, [&]() -> AlVal { return ch; })
    );
  }
}

/// Iterate dominator sweeps until fixed point.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_idom_fix(auto nr, auto rpreds, auto idom) {
  const auto r = xa_be_wasm_scfg_idom_sweep(int64_t{1}, nr, rpreds, idom, nullptr);
  if (al_truthy(al_tail(r))) {
    return xa_be_wasm_scfg_idom_fix(nr, rpreds, al_head(r));
  } else {
    return al_head(r);
  }
}

/// True when RPO node `a` dominates RPO node `b` in dominator tree `idom`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_dom_p(auto a, auto b, auto idom) {
  if (a == b) {
    return true;
  } else if ((b < a) || (b == int64_t{0})) {
    return nullptr;
  } else {
    return xa_be_wasm_scfg_dom_p(a, al_get(idom, b), idom);
  }
}

/// Verify reducibility: every DFS retreating edge `(u . v)` must have `v` dominating `u`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_red_p(auto back, auto rpos, auto idom) {
  if (al_is_null(back)) {
    return true;
  } else if (al_truthy(xa_be_wasm_scfg_dom_p(
    al_get(rpos, al_tail(al_head(back))),
    al_get(rpos, al_head(al_head(back))),
    idom
  ))) {
    return xa_be_wasm_scfg_red_p(al_tail(back), rpos, idom);
  } else {
    return nullptr;
  }
}

/// Partition outgoing edges of RPO node `u` into DAG edges (`dsuccs`/`indeg`) and natural back-edges (`nbacks`).
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_split_u(auto u, auto vs, auto idom, auto dacc, auto indeg, auto nbacks) {
  if (al_is_null(vs)) {
    return al_list(al_reverse(dacc), indeg, nbacks);
  } else {
    const auto v = al_head(vs);
    if (al_truthy(xa_be_wasm_scfg_dom_p(v, u, idom))) {
      return xa_be_wasm_scfg_split_u(
        u,
        al_tail(vs),
        idom,
        dacc,
        indeg,
        al_cons(al_cons(u, v), nbacks)
      );
    } else {
      const auto c = al_get(indeg, v);
      return xa_be_wasm_scfg_split_u(
        u,
        al_tail(vs),
        idom,
        al_cons(v, dacc),
        al_put(indeg, v, al_if(al_is_null(c), [&]() { return int64_t{1}; }, [&]() { return al_fx_add(c, int64_t{1}); })),
        nbacks
      );
    }
  }
}

/// Partition all edges across RPO nodes `i..nr-1` into `(list dsuccs indeg nbacks)`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_split_edges(auto i, auto nr, auto rsuccs, auto idom, auto dsuccs, auto indeg, auto nbacks) {
  if (i >= nr) {
    return al_list(dsuccs, indeg, nbacks);
  } else {
    const auto r = xa_be_wasm_scfg_split_u(i, al_get(rsuccs, i), idom, nullptr, indeg, nbacks);
    return xa_be_wasm_scfg_split_edges(
      al_fx_add(i, int64_t{1}),
      nr,
      rsuccs,
      idom,
      al_put(dsuccs, i, al_nth(int64_t{0}, r)),
      al_nth(int64_t{1}, r),
      al_nth(int64_t{2}, r)
    );
  }
}

/// Backward BFS collecting all RPO nodes belonging to the natural loop of `(u -> h)` into `body`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_loop_bfs(auto wl, auto rpreds, auto body) {
  if (al_is_null(wl)) {
    return body;
  } else {
    const auto ps = al_get(rpreds, al_head(wl));
    return xa_be_wasm_scfg_loop_bfs_ps(ps, al_tail(wl), rpreds, body);
  }
}

/// Push unvisited predecessors `ps` onto backward BFS worklist `wl` and `body` set.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_loop_bfs_ps(auto ps, auto wl, auto rpreds, auto body) {
  if (al_is_null(ps)) {
    return xa_be_wasm_scfg_loop_bfs(wl, rpreds, body);
  } else {
    const auto p = al_head(ps);
    if (al_is_null(al_get(body, p))) {
      return xa_be_wasm_scfg_loop_bfs_ps(al_tail(ps), al_cons(p, wl), rpreds, al_put(body, p, true));
    } else {
      return xa_be_wasm_scfg_loop_bfs_ps(al_tail(ps), wl, rpreds, body);
    }
  }
}

/// Build natural loop body sets `loops[h]` for every natural back-edge `(u . h)` in `nbacks`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_build_loops(auto nbacks, auto rpreds, auto loops) {
  if (al_is_null(nbacks)) {
    return loops;
  } else {
    const auto u = al_head(al_head(nbacks));
    const auto h = al_tail(al_head(nbacks));
    const auto cur = [&]() -> AlVal {
      const auto b = al_get(loops, h);
      if (al_is_null(b)) {
        return al_put(AlMap{}, h, true);
      } else {
        return b;
      }
    }();
    const auto b1 = al_if(al_is_null(al_get(cur, u)), [&]() { return xa_be_wasm_scfg_loop_bfs(al_list(u), rpreds, al_put(cur, u, true)); }, [&]() { return cur; });
    return xa_be_wasm_scfg_build_loops(al_tail(nbacks), rpreds, al_put(loops, h, b1));
  }
}

/// Find the innermost enclosing loop header `h != x` containing `x` (or -1 if top-level).
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_parent_of(auto x, auto hs, auto loops, auto best, auto best_sz) {
  if (al_is_null(hs)) {
    return best;
  } else {
    const auto h = al_head(hs);
    const auto b = al_get(loops, h);
    const auto sz = al_len(b);
    if ((!(h == x)) && (!(al_is_null(al_get(b, x)))) && (sz < best_sz)) {
      return xa_be_wasm_scfg_parent_of(x, al_tail(hs), loops, h, sz);
    } else {
      return xa_be_wasm_scfg_parent_of(x, al_tail(hs), loops, best, best_sz);
    }
  }
}

/// Map every RPO node `0..nr-1` to its innermost enclosing scope (`-1` or parent loop header).
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_parents(auto i, auto nr, auto hs, auto loops, auto m) {
  if (i >= nr) {
    return m;
  } else {
    return xa_be_wasm_scfg_parents(
      al_fx_add(i, int64_t{1}),
      nr,
      hs,
      loops,
      al_put(m, i, xa_be_wasm_scfg_parent_of(i, hs, loops, int64_t{-1}, int64_t{1000000000}))
    );
  }
}

/// Pick the best ready node from queue `rq`: defer cold dead-end blocks (`dsuccs == nil`), else smallest RPO index.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_pick_best(auto rq, auto cold, auto dsuccs, auto best) {
  if (al_is_null(rq)) {
    return best;
  } else {
    const auto x = al_head(rq);
    const auto xc = ((!(al_is_null(al_get(cold, x)))) && al_is_null(al_get(dsuccs, x)));
    const auto bc = (al_is_null(best) ? true : ((!(al_is_null(al_get(cold, best)))) && al_is_null(al_get(dsuccs, best))));
    const auto better = al_or(
      al_is_null(best),
      [&]() -> AlVal {
        return al_or(
          al_and((!al_truthy(xc)), [&]() -> AlVal { return bc; }),
          [&]() -> AlVal {
            return (al_eq(xc, bc) && (x < best));
          }
        );
      }
    );
    return xa_be_wasm_scfg_pick_best(
      al_tail(rq),
      cold,
      dsuccs,
      al_if(al_truthy(better), [&]() { return x; }, [&]() { return best; })
    );
  }
}

/// Remove element `target` from list `xs`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_del(auto xs, auto target, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else if (al_head(xs) == target) {
    return xa_be_wasm_scfg_push_rev(acc, al_tail(xs));
  } else {
    return xa_be_wasm_scfg_del(al_tail(xs), target, al_cons(al_head(xs), acc));
  }
}

/// Decrement DAG in-degrees of `vs` and enqueue newly zero-in-degree nodes into their scope's ready queue.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_release(auto vs, auto indeg, auto ready, auto parents) {
  if (al_is_null(vs)) {
    return al_cons(indeg, ready);
  } else {
    const auto v = al_head(vs);
    const auto d = al_fx_sub(al_get(indeg, v), int64_t{1});
    const auto ind1 = al_put(indeg, v, d);
    if (d == int64_t{0}) {
      const auto sc = al_get(parents, v);
      const auto rq = al_get(ready, sc);
      return xa_be_wasm_scfg_release(
        al_tail(vs),
        ind1,
        al_put(ready, sc, al_cons(v, al_if(al_is_null(rq), [&]() { return nullptr; }, [&]() { return rq; }))),
        parents
      );
    } else {
      return xa_be_wasm_scfg_release(al_tail(vs), ind1, ready, parents);
    }
  }
}

/// Scope-respecting Kahn topological sort emitting every natural loop contiguously: `(list ord lstart lend)`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_kahn(auto active, auto ready, auto indeg, auto dsuccs, auto loops, auto parents, auto cold, auto pos, auto emitted, auto lstart, auto lend) {
  if (al_is_null(active)) {
    return al_list(al_reverse(emitted), lstart, lend);
  } else {
    const auto sc = al_head(active);
    const auto rq = al_get(ready, sc);
    if (al_is_null(rq)) {
      return xa_be_wasm_scfg_kahn(
        al_tail(active),
        ready,
        indeg,
        dsuccs,
        loops,
        parents,
        cold,
        pos,
        emitted,
        lstart,
        al_if((sc >= int64_t{0}), [&]() { return al_put(lend, sc, al_fx_sub(pos, int64_t{1})); }, [&]() { return lend; })
      );
    } else {
      const auto u = xa_be_wasm_scfg_pick_best(rq, cold, dsuccs, nullptr);
      const auto rdy0 = al_put(ready, sc, xa_be_wasm_scfg_del(rq, u, nullptr));
      const auto rel = xa_be_wasm_scfg_release(al_get(dsuccs, u), indeg, rdy0, parents);
      const auto is_hdr = (!(al_is_null(al_get(loops, u))));
      return xa_be_wasm_scfg_kahn(
        al_if(al_truthy(is_hdr), [&]() { return al_cons(u, active); }, [&]() { return active; }),
        al_tail(rel),
        al_head(rel),
        dsuccs,
        loops,
        parents,
        cold,
        al_fx_add(pos, int64_t{1}),
        al_cons(u, emitted),
        al_if(al_truthy(is_hdr), [&]() { return al_put(lstart, u, pos); }, [&]() { return lstart; }),
        lend
      );
    }
  }
}

/// Map RPO indices `0..nr-1` to whether the corresponding original block carries `(attrs cold)`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_cold_map(auto rpo, auto ri, auto blks, auto m) {
  if (al_is_null(rpo)) {
    return m;
  } else {
    const auto b = xa_air_v_blk_at(blks, al_head(rpo));
    return xa_be_wasm_scfg_cold_map(
      al_tail(rpo),
      al_fx_add(ri, int64_t{1}),
      blks,
      al_if(al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(b), "cold")), [&]() { return al_put(m, ri, true); }, [&]() { return m; })
    );
  }
}

/// Build reordered block list from Kahn RPO order `ord` and RPO-to-orig vector `rpo-vec`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_reorder_blks(auto ord, auto rpo_vec, auto blks, auto acc) {
  if (al_is_null(ord)) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    return xa_be_wasm_scfg_reorder_blks(
      al_tail(ord),
      rpo_vec,
      blks,
      al_cons(xa_air_v_blk_at(blks, al_vec_ref(rpo_vec, al_head(ord))), acc)
    );
  }
}

/// Translate `lstart`/`lend` from RPO header keys to new emitted positions `new-pos -> new-end`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_remap_loops(auto hs, auto lstart, auto lend, auto m) {
  if (al_is_null(hs)) {
    return m;
  } else {
    const auto h = al_head(hs);
    const auto s = al_get(lstart, h);
    const auto e = al_get(lend, h);
    return xa_be_wasm_scfg_remap_loops(
      al_tail(hs),
      lstart,
      lend,
      al_if((al_is_null(s) || al_is_null(e)), [&]() { return m; }, [&]() { return al_put(m, s, e); })
    );
  }
}

/// Certify every edge `u -> v` of `blks1` is either strictly forward (`v > u`) or a back-edge inside `[v, lend[v]]`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_cert_vs(auto u, auto vs, auto lend) {
  if (al_is_null(vs)) {
    return true;
  } else if (al_head(vs) > u) {
    return xa_be_wasm_scfg_cert_vs(u, al_tail(vs), lend);
  } else if (al_truthy([&]() -> AlVal {
    const auto e = al_get(lend, al_head(vs));
    return ((!al_is_null(e)) && (u <= e));
  }())) {
    return xa_be_wasm_scfg_cert_vs(u, al_tail(vs), lend);
  } else {
    return nullptr;
  }
}

/// Certify all blocks `i..nr-1` in `blks1` satisfy the structured edge invariant.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_cert_edges(auto i, auto nr, auto succs1, auto lend) {
  if (i >= nr) {
    return true;
  } else if (al_truthy(xa_be_wasm_scfg_cert_vs(i, al_get(succs1, i), lend))) {
    return xa_be_wasm_scfg_cert_edges(al_fx_add(i, int64_t{1}), nr, succs1, lend);
  } else {
    return nullptr;
  }
}

/// Certify loop intervals `lend` are pairwise disjoint or strictly nested (`h1 < h2` -> `e1 < h2` or `e2 <= e1`).
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_cert_pair(auto h1, auto e1, auto hs, auto lend) {
  if (al_is_null(hs)) {
    return true;
  } else {
    const auto h2 = al_head(hs);
    const auto e2 = al_get(lend, h2);
    const auto ok = [&]() -> AlVal {
      if (h1 == h2) {
        return true;
      } else if (h1 < h2) {
        return ((e1 < h2) || (e2 <= e1));
      } else {
        return ((e2 < h1) || (e1 <= e2));
      }
    }();
    if (al_truthy(ok)) {
      return xa_be_wasm_scfg_cert_pair(h1, e1, al_tail(hs), lend);
    } else {
      return nullptr;
    }
  }
}

/// Certify all loop intervals in `hs` are properly nested.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_cert_loops(auto hs, auto all_hs, auto lend) {
  if (al_is_null(hs)) {
    return true;
  } else if (al_truthy(xa_be_wasm_scfg_cert_pair(al_head(hs), al_get(lend, al_head(hs)), all_hs, lend))) {
    return xa_be_wasm_scfg_cert_loops(al_tail(hs), all_hs, lend);
  } else {
    return nullptr;
  }
}

/// Mark forward targets `j >= min-j` in `blks1` needing a structured `(block` label, skipping inlined diamond joins.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_mark_vs(auto vs, auto min_j, auto skip_j, auto m) {
  if (al_is_null(vs)) {
    return m;
  } else {
    const auto v = al_head(vs);
    return xa_be_wasm_scfg_mark_vs(
      al_tail(vs),
      min_j,
      skip_j,
      al_if(((v >= min_j) && (!(al_equal(v, skip_j)))), [&]() { return al_put(m, v, true); }, [&]() { return m; })
    );
  }
}

/// Collect all forward label targets across blocks `i..nr-1` of `blks1`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_need_lbls(auto blks1, auto succs1, auto inlif, auto i, auto nr, auto m) {
  if (i >= nr) {
    return m;
  } else {
    const auto tm = xa_air_blk_term(xa_air_v_blk_at(blks1, i));
    const auto min_j = al_if(((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "switch")), [&]() { return al_fx_add(i, int64_t{1}); }, [&]() { return al_fx_add(i, int64_t{2}); });
    const auto il = al_get(inlif, i);
    const auto skip_j = al_if(al_is_null(il), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{1}, il); });
    return xa_be_wasm_scfg_need_lbls(
      blks1,
      succs1,
      inlif,
      al_fx_add(i, int64_t{1}),
      nr,
      xa_be_wasm_scfg_mark_vs(al_get(succs1, i), min_j, skip_j, m)
    );
  }
}

/// Build a set of block indices that are the closing end of any loop in `lend`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_end_set(auto hs, auto lend, auto m) {
  if (al_is_null(hs)) {
    return m;
  } else {
    return xa_be_wasm_scfg_end_set(al_tail(hs), lend, al_put(m, al_get(lend, al_head(hs)), true));
  }
}

/// True when `mid`'s terminator can be emitted cleanly inline inside `(if 64 ... end)` falling through to `join`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_inlif_tm_ok_p(auto tm, auto bidx1, auto mid, auto join) {
  if (al_is_null(tm)) {
    return nullptr;
  } else {
    const auto op = al_str(xa_air_term_op(tm));
    const auto args = xa_air_term_args(tm);
    if (al_equal(op, "trap") || al_equal(op, "ret") || al_equal(op, "unreachable")) {
      return true;
    } else if (al_equal(op, "jump")) {
      return (al_get(bidx1, xa_air_v_op_arg1(al_head(args))) == join);
    } else if (al_equal(op, "br")) {
      const auto bt = al_nth(int64_t{1}, args);
      const auto bf = al_nth(int64_t{2}, args);
      const auto ti = al_get(bidx1, xa_air_v_op_arg1(bt));
      const auto fi = al_get(bidx1, xa_air_v_op_arg1(bf));
      return (((ti == join) && (!(fi == join)) && (!(fi == mid)) && al_is_null(xa_air_v_op_arg2(bf))) ||
        ((fi == join) && (!(ti == join)) && (!(ti == mid)) && al_is_null(xa_air_v_op_arg2(bt))));
    } else {
      return nullptr;
    }
  }
}

/// Detect 1-block acyclic `if` diamonds `(bi, mid=bi+1, join=bi+2)` eligible for inline `(if 64 ... end)` emission.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_inlif_scan(auto blks1, auto bidx1, auto preds1, auto lend, auto ends, auto i, auto nr, auto inlif, auto skip) {
  if (al_fx_add(i, int64_t{2}) >= nr) {
    return al_cons(inlif, skip);
  } else if (!(al_is_null(al_get(skip, i)))) {
    return xa_be_wasm_scfg_inlif_scan(
      blks1,
      bidx1,
      preds1,
      lend,
      ends,
      al_fx_add(i, int64_t{1}),
      nr,
      inlif,
      skip
    );
  } else {
    const auto bi = i;
    const auto mid = al_fx_add(i, int64_t{1});
    const auto join = al_fx_add(i, int64_t{2});
    const auto tm = xa_air_blk_term(xa_air_v_blk_at(blks1, bi));
    const auto ok0 = al_and(
      (!al_is_null(tm)),
      [&]() -> AlVal {
        return al_and(
          al_equal(al_str(xa_air_term_op(tm)), "br"),
          [&]() -> AlVal {
            return al_and(
              al_equal(al_get(preds1, mid), al_list(bi)),
              [&]() -> AlVal {
                return al_and(
                  al_is_null(xa_air_blk_params(xa_air_v_blk_at(blks1, mid))),
                  [&]() -> AlVal {
                    return al_and(
                      al_is_null(al_get(lend, mid)),
                      [&]() -> AlVal {
                        return al_and(
                          al_is_null(al_get(lend, join)),
                          [&]() -> AlVal {
                            return al_and(
                              al_is_null(al_get(ends, bi)),
                              [&]() -> AlVal {
                                return al_and(
                                  al_is_null(al_get(ends, mid)),
                                  [&]() -> AlVal {
                                    return xa_be_wasm_scfg_inlif_tm_ok_p(
                                      xa_air_blk_term(xa_air_v_blk_at(blks1, mid)),
                                      bidx1,
                                      mid,
                                      join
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
    if (!al_truthy(ok0)) {
      return xa_be_wasm_scfg_inlif_scan(
        blks1,
        bidx1,
        preds1,
        lend,
        ends,
        al_fx_add(i, int64_t{1}),
        nr,
        inlif,
        skip
      );
    } else {
      const auto args = xa_air_term_args(tm);
      const auto bt = al_nth(int64_t{1}, args);
      const auto bf = al_nth(int64_t{2}, args);
      const auto ti = al_get(bidx1, xa_air_v_op_arg1(bt));
      const auto fi = al_get(bidx1, xa_air_v_op_arg1(bf));
      const auto case1 = ((ti == join) && (fi == mid) && al_is_null(xa_air_v_op_arg2(bf)));
      const auto case2 = ((fi == join) && (ti == mid) && al_is_null(xa_air_v_op_arg2(bt)));
      if (al_truthy(case1) || al_truthy(case2)) {
        const auto ej = al_if(al_truthy(case1), [&]() { return bt; }, [&]() { return bf; });
        const auto inv_p = case1;
        return xa_be_wasm_scfg_inlif_scan(
          blks1,
          bidx1,
          preds1,
          lend,
          ends,
          al_fx_add(i, int64_t{2}),
          nr,
          al_put(inlif, bi, al_list(mid, join, ej, inv_p)),
          al_put(skip, mid, true)
        );
      } else {
        return xa_be_wasm_scfg_inlif_scan(
          blks1,
          bidx1,
          preds1,
          lend,
          ends,
          al_fx_add(i, int64_t{1}),
          nr,
          inlif,
          skip
        );
      }
    }
  }
}

/// Build `(cons inlif inlif-skip)` map of inlineable 1-block acyclic `if` diamonds for `blks1`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_inlif_plan(auto blks1, auto bidx1, auto succs1, auto lend, auto nr) {
  const auto preds1 = xa_be_wasm_scfg_preds_from_succs(int64_t{0}, nr, succs1, AlMap{});
  const auto ends = xa_be_wasm_scfg_end_set(al_map_keys(lend), lend, AlMap{});
  return xa_be_wasm_scfg_inlif_scan(
    blks1,
    bidx1,
    preds1,
    lend,
    ends,
    int64_t{0},
    nr,
    AlMap{},
    AlMap{}
  );
}

/// Build predecessor map `preds[v]` from successor map `succs[i]` across `i..nr-1`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_preds_from_succs(auto i, auto nr, auto succs, auto preds) {
  if (i >= nr) {
    return preds;
  } else {
    return xa_be_wasm_scfg_preds_from_succs(
      al_fx_add(i, int64_t{1}),
      nr,
      succs,
      xa_be_wasm_scfg_add_preds(i, al_get(succs, i), preds)
    );
  }
}

/// Emit the terminator of an inlined `mid` block inside `(if 64 ... end)` at nesting offset `d = 1`, falling out to `join`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_emit_mid_term(auto tm, auto mid, auto join, auto fx, auto mc, auto acc) {
  const auto op = al_str(xa_air_term_op(tm));
  const auto args = xa_air_term_args(tm);
  if (al_equal(op, "jump")) {
    return xa_be_wasm_edge_copy(al_head(args), join, fx, mc, acc);
  } else if (al_equal(op, "br")) {
    const auto c0 = al_nth(int64_t{0}, args);
    const auto bt = al_nth(int64_t{1}, args);
    const auto bf = al_nth(int64_t{2}, args);
    const auto ti = xa_be_wasm_edge_idx(bt, fx);
    const auto other = al_if((ti == join), [&]() { return bf; }, [&]() { return bt; });
    const auto jedge = al_if((ti == join), [&]() { return bt; }, [&]() { return bf; });
    const auto r0 = xa_be_wasm_push_br_cond(c0, (ti == join), fx, mc, acc);
    const auto a1 = xa_be_wasm_brif(other, mid, int64_t{1}, fx, al_head(r0));
    return xa_be_wasm_edge_copy(jedge, join, fx, al_tail(r0), a1);
  } else {
    return xa_be_wasm_lower_term(tm, mid, fx, mc, acc);
  }
}

/// Emit block `bi` together with its inlined single-pred `mid = bi + 1` diamond inside `(if 64 ... end)`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_emit_inlif(auto blks, auto bi, auto il, auto fx, auto mc, auto acc) {
  const auto mid = al_nth(int64_t{0}, il);
  const auto join = al_nth(int64_t{1}, il);
  const auto ej = al_nth(int64_t{2}, il);
  const auto inv_p = al_nth(int64_t{3}, il);
  const auto b0 = xa_air_v_blk_at(blks, bi);
  const auto i0 = xa_air_blk_insts(b0);
  const auto r0 = xa_be_wasm_emit_insts(i0, int64_t{0}, xa_air_v_ninsts(i0), bi, fx, mc, acc);
  const auto r1 = xa_be_wasm_edge_copy(ej, join, fx, al_tail(r0), al_head(r0));
  const auto c0 = al_nth(int64_t{0}, xa_air_term_args(xa_air_blk_term(b0)));
  const auto r2 = xa_be_wasm_push_br_cond(c0, inv_p, fx, al_tail(r1), al_head(r1));
  const auto bm = xa_air_v_blk_at(blks, mid);
  const auto im = xa_air_blk_insts(bm);
  const auto r3 = xa_be_wasm_emit_insts(
    im,
    int64_t{0},
    xa_air_v_ninsts(im),
    mid,
    al_put(fx, "cur-bi", mid),
    al_tail(r2),
    xa_obj_wasm_if(int64_t{64}, al_head(r2))
  );
  const auto r4 = xa_be_wasm_scfg_emit_mid_term(
    xa_air_blk_term(bm),
    mid,
    join,
    al_put(fx, "cur-bi", mid),
    al_tail(r3),
    al_head(r3)
  );
  return al_cons(xa_obj_wasm_end(al_head(r4)), al_tail(r4));
}

/// Find largest loop header `h < t` with `t <= lend[h]`, or `-1` if `t` belongs to root scope.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_owner(auto t0, auto hs, auto lend, auto best) {
  if (al_is_null(hs)) {
    return best;
  } else {
    const auto h = al_head(hs);
    const auto e = al_get(lend, h);
    return xa_be_wasm_scfg_owner(
      t0,
      al_tail(hs),
      lend,
      al_if(((h < t0) && (t0 <= e) && (h > best)), [&]() { return h; }, [&]() { return best; })
    );
  }
}

/// Insert integer `x` into descending-sorted list `xs`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_ins_desc(auto x, auto xs, auto acc) {
  if (al_is_null(xs)) {
    return xa_be_wasm_scfg_push_rev(acc, al_list(x));
  } else if (x > al_head(xs)) {
    return xa_be_wasm_scfg_push_rev(acc, al_cons(x, xs));
  } else {
    return xa_be_wasm_scfg_ins_desc(x, al_tail(xs), al_cons(al_head(xs), acc));
  }
}

/// Group forward target blocks `ts` into `scope-targets[owner]`, sorted descending (largest opened outermost).
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_scope_tgts(auto ts, auto hs, auto lend, auto m) {
  if (al_is_null(ts)) {
    return m;
  } else {
    const auto t0 = al_head(ts);
    const auto ow = xa_be_wasm_scfg_owner(t0, hs, lend, int64_t{-1});
    const auto cur = [&]() -> AlVal {
      const auto c = al_get(m, ow);
      if (al_is_null(c)) {
        return nullptr;
      } else {
        return c;
      }
    }();
    return xa_be_wasm_scfg_scope_tgts(
      al_tail(ts),
      hs,
      lend,
      al_put(m, ow, xa_be_wasm_scfg_ins_desc(t0, cur, nullptr))
    );
  }
}

/// Mark all non-cold blocks inside any loop `[h, lend[h]]` into `m`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_in_loop_range(auto i, auto e, auto blks1, auto m) {
  if (i > e) {
    return m;
  } else {
    const auto b = xa_air_v_blk_at(blks1, i);
    return xa_be_wasm_scfg_in_loop_range(
      al_fx_add(i, int64_t{1}),
      e,
      blks1,
      al_if(al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(b), "cold")), [&]() { return m; }, [&]() { return al_put(m, i, true); })
    );
  }
}

/// Build set of non-cold loop blocks across all loop headers `hs`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_in_loops(auto hs, auto lend, auto blks1, auto m) {
  if (al_is_null(hs)) {
    return m;
  } else {
    return xa_be_wasm_scfg_in_loops(
      al_tail(hs),
      lend,
      blks1,
      xa_be_wasm_scfg_in_loop_range(al_head(hs), al_get(lend, al_head(hs)), blks1, m)
    );
  }
}

/// Plan reducible structured CFG for `blks`: returns `(list blks1 lend need-lbl scope-tgts in-loop-blks)` or `nil`.
[[nodiscard]] AlVal xa_be_wasm_scfg_plan(auto blks, auto nb, auto has_hnd) {
  if (al_truthy(has_hnd) || (nb <= int64_t{0})) {
    return nullptr;
  } else {
    const auto bidx0 = xa_be_wasm_bidx_loop(blks, int64_t{0}, nb, AlMap{});
    const auto succs0 = xa_be_wasm_scfg_succs(blks, int64_t{0}, nb, bidx0, AlMap{});
    const auto dr = xa_be_wasm_scfg_dfs(
      al_list(al_cons(al_sym("enter"), int64_t{0})),
      succs0,
      AlMap{},
      AlMap{},
      nullptr,
      nullptr
    );
    const auto rpo = al_nth(int64_t{0}, dr);
    const auto nr = xa_list_len(rpo);
    const auto rpos = xa_be_wasm_scfg_rpo_pos(rpo, int64_t{0}, AlMap{});
    const auto rg = xa_be_wasm_scfg_rgraph(rpo, int64_t{0}, rpos, succs0, AlMap{}, AlMap{});
    const auto idom = xa_be_wasm_scfg_idom_fix(nr, al_tail(rg), al_put(AlMap{}, int64_t{0}, int64_t{0}));
    if (!(al_truthy(xa_be_wasm_scfg_red_p(al_nth(int64_t{2}, dr), rpos, idom)))) {
      return nullptr;
    } else {
      const auto sp = xa_be_wasm_scfg_split_edges(
        int64_t{0},
        nr,
        al_head(rg),
        idom,
        AlMap{},
        AlMap{},
        nullptr
      );
      const auto loops = xa_be_wasm_scfg_build_loops(al_nth(int64_t{2}, sp), al_tail(rg), AlMap{});
      const auto hs = al_map_keys(loops);
      const auto parents = xa_be_wasm_scfg_parents(int64_t{0}, nr, hs, loops, AlMap{});
      const auto cold = xa_be_wasm_scfg_cold_map(rpo, int64_t{0}, blks, AlMap{});
      const auto kr = xa_be_wasm_scfg_kahn(
        al_list(int64_t{-1}),
        al_put(AlMap{}, int64_t{-1}, al_list(int64_t{0})),
        al_nth(int64_t{1}, sp),
        al_nth(int64_t{0}, sp),
        loops,
        parents,
        cold,
        int64_t{0},
        nullptr,
        AlMap{},
        AlMap{}
      );
      const auto ord = al_nth(int64_t{0}, kr);
      if (!((xa_list_len(ord) == nr) && al_is_pair(ord) && (al_head(ord) == int64_t{0}))) {
        return nullptr;
      } else {
        const auto blks1 = xa_be_wasm_scfg_reorder_blks(ord, xa_air_list_to_vec(rpo), blks, nullptr);
        const auto lend = xa_be_wasm_scfg_remap_loops(hs, al_nth(int64_t{1}, kr), al_nth(int64_t{2}, kr), AlMap{});
        const auto bidx1 = xa_be_wasm_bidx_loop(blks1, int64_t{0}, nr, AlMap{});
        const auto succs1 = xa_be_wasm_scfg_succs(blks1, int64_t{0}, nr, bidx1, AlMap{});
        const auto lhs = al_map_keys(lend);
        if (al_truthy(xa_be_wasm_scfg_cert_edges(int64_t{0}, nr, succs1, lend)) &&
          al_truthy(xa_be_wasm_scfg_cert_loops(lhs, lhs, lend))) {
          const auto ilp = xa_be_wasm_scfg_inlif_plan(blks1, bidx1, succs1, lend, nr);
          const auto nlbl = xa_be_wasm_scfg_need_lbls(blks1, succs1, al_head(ilp), int64_t{0}, nr, AlMap{});
          const auto stgts = xa_be_wasm_scfg_scope_tgts(al_map_keys(nlbl), lhs, lend, AlMap{});
          const auto ilb = xa_be_wasm_scfg_in_loops(lhs, lend, blks1, AlMap{});
          return al_list(blks1, lend, nlbl, stgts, ilb, al_head(ilp), al_tail(ilp));
        } else {
          return nullptr;
        }
      }
    }
  }
}

/// Look up Wasm branch depth of `(cons kind target)` on label stack `lstack`, adding nesting offset `d`.
[[nodiscard]] AlVal xa_be_wasm_scfg_depth(auto kind, auto target, auto d, auto lstack) {
  if (al_is_null(lstack)) {
    throw std::runtime_error(al_str(al_cat("xa-be-wasm: missing structured label ", al_str(target))));
  } else if (al_eq(al_head(al_head(lstack)), kind) && (al_tail(al_head(lstack)) == target)) {
    return d;
  } else {
    return xa_be_wasm_scfg_depth(kind, target, al_fx_add(d, int64_t{1}), al_tail(lstack));
  }
}

/// Open `(block 64)` for each target in `ts` (already descending), pushing `(cons 'blk t)` onto `lstack`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_open_blks(auto ts, auto lstack, auto acc) {
  if (al_is_null(ts)) {
    return al_cons(lstack, acc);
  } else {
    return xa_be_wasm_scfg_open_blks(
      al_tail(ts),
      al_cons(al_cons(al_sym("blk"), al_head(ts)), lstack),
      xa_obj_wasm_block(int64_t{64}, acc)
    );
  }
}

/// Close any loops on top of `lstack` whose `lend` equals `bi`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_close_loops(auto bi, auto lend, auto lstack, auto acc) {
  if (al_is_pair(lstack) &&
    al_eq(al_head(al_head(lstack)), al_sym("loop")) &&
    (al_get(lend, al_tail(al_head(lstack))) == bi)) {
    return xa_be_wasm_scfg_close_loops(bi, lend, al_tail(lstack), xa_obj_wasm_end(acc));
  } else {
    return al_cons(lstack, acc);
  }
}

/// Emit blocks `bi..nb-1` of a certified structured CFG, maintaining exact Wasm label stack `lstack`.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_emit_blks(auto blks, auto bi, auto nb, auto lend, auto nlbl, auto stgts, auto inlif, auto iskip, auto lstack, auto fx, auto mc, auto acc) {
  if (bi >= nb) {
    if (al_is_null(lstack)) {
      return al_cons(acc, mc);
    } else {
      throw std::runtime_error(al_str("xa-be-wasm: unclosed structured CFG labels at end of function"));
    }
  } else if (!(al_is_null(al_get(iskip, bi)))) {
    return xa_be_wasm_scfg_emit_blks(
      blks,
      al_fx_add(bi, int64_t{1}),
      nb,
      lend,
      nlbl,
      stgts,
      inlif,
      iskip,
      lstack,
      fx,
      mc,
      acc
    );
  } else {
    const auto close_b = (al_is_pair(lstack) &&
      al_eq(al_head(al_head(lstack)), al_sym("blk")) &&
      (al_tail(al_head(lstack)) == bi));
    [[maybe_unused]] const auto _chk = [&]() -> AlVal {
      if ((!(al_is_null(al_get(nlbl, bi)))) && (!al_truthy(close_b))) {
        throw std::runtime_error(al_str("xa-be-wasm: misaligned structured block label"));
      } else {
        return true;
      }
    }();
    const auto ls1 = al_if(al_truthy(close_b), [&]() { return al_tail(lstack); }, [&]() { return lstack; });
    const auto a1 = al_if(al_truthy(close_b), [&]() { return xa_obj_wasm_end(acc); }, [&]() { return acc; });
    const auto is_lp = (!(al_is_null(al_get(lend, bi))));
    const auto ls2 = al_if(al_truthy(is_lp), [&]() { return al_cons(al_cons(al_sym("loop"), bi), ls1); }, [&]() { return ls1; });
    const auto a2 = al_if(al_truthy(is_lp), [&]() { return xa_obj_wasm_loop(int64_t{64}, a1); }, [&]() { return a1; });
    const auto opn = al_if(al_truthy(is_lp), [&]() { return xa_be_wasm_scfg_open_blks(al_get(stgts, bi), ls2, a2); }, [&]() { return al_cons(ls2, a2); });
    const auto fx1 = al_put(al_put(fx, "lstack", al_head(opn)), "cur-bi", bi);
    const auto il = al_get(inlif, bi);
    const auto r = al_if(al_is_null(il), [&]() { return xa_be_wasm_emit_blk(xa_air_v_blk_at(blks, bi), bi, fx1, mc, al_tail(opn)); }, [&]() { return xa_be_wasm_scfg_emit_inlif(blks, bi, il, fx1, mc, al_tail(opn)); });
    const auto cl = xa_be_wasm_scfg_close_loops(bi, lend, al_head(opn), al_head(r));
    return xa_be_wasm_scfg_emit_blks(
      blks,
      al_fx_add(bi, int64_t{1}),
      nb,
      lend,
      nlbl,
      stgts,
      inlif,
      iskip,
      al_head(cl),
      fx,
      al_tail(r),
      al_tail(cl)
    );
  }
}

/// Emit a function body using its certified reducible structured CFG plan (zero `$tpc`, zero `br_table`).
[[nodiscard]] AlVal xa_be_wasm_scfg_emit_body(auto fn, auto fx, auto mc) {
  const auto scfg = al_get(fx, "scfg");
  const auto blks = al_nth(int64_t{0}, scfg);
  const auto lend = al_nth(int64_t{1}, scfg);
  const auto nlbl = al_nth(int64_t{2}, scfg);
  const auto stgts = al_nth(int64_t{3}, scfg);
  const auto inlif = al_nth(int64_t{5}, scfg);
  const auto iskip = al_nth(int64_t{6}, scfg);
  const auto a0 = xa_be_wasm_init_slot_params(
    fn,
    fx,
    xa_be_wasm_pro(fx, mc, xa_be_wasm_alloc_pro(xa_air_fn_name(fn), mc, nullptr))
  );
  const auto a0b = [&]() -> AlVal {
    if (al_truthy(al_get(fx, "use-tlim8"))) {
      return xa_obj_wasm_local_set(
        al_get(fx, "tlim8"),
        xa_obj_wasm_global_get(xa_be_wasm_g_lim(int64_t{8}), a0)
      );
    } else {
      return a0;
    }
  }();
  const auto opn = xa_be_wasm_scfg_open_blks(al_get(stgts, int64_t{-1}), nullptr, a0b);
  const auto r = xa_be_wasm_scfg_emit_blks(
    blks,
    int64_t{0},
    al_get(fx, "nb"),
    lend,
    nlbl,
    stgts,
    inlif,
    iskip,
    al_head(opn),
    fx,
    mc,
    al_tail(opn)
  );
  return al_cons(xa_obj_wasm_unreachable(al_head(r)), al_tail(r));
}

/// AIR fixture testing 2-deep nested natural loops, phi-swap diamonds, and 2-entry irreducible CFG fallback.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_fixture() {
  return sexp(
    al_sym("air-module"),
    al_sym("wasmscfg"),
    sexp(
      al_sym("func"),
      al_sym("nested2"),
      sexp(sexp(al_sym("n"), al_sym("i64")), sexp(al_sym("m"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), sexp(al_sym("effects"), al_sym("div")), sexp(al_sym("caps"))),
      sexp(
        al_sym("block"),
        al_sym("entry"),
        sexp(sexp(al_sym("n"), al_sym("i64")), sexp(al_sym("m"), al_sym("i64"))),
        sexp(
          al_sym("jump"),
          sexp(al_sym("outer"), sexp(al_sym("i"), int64_t{0}), sexp(al_sym("i"), int64_t{0}))
        )
      ),
      sexp(
        al_sym("block"),
        al_sym("outer"),
        sexp(sexp(al_sym("i"), al_sym("i64")), sexp(al_sym("acc"), al_sym("i64"))),
        sexp(
          al_sym("="),
          sexp(al_sym("co"), al_sym("b1")),
          sexp(al_sym("l.lt"), al_sym("i"), al_sym("n"))
        ),
        sexp(
          al_sym("br"),
          al_sym("co"),
          sexp(al_sym("inner"), sexp(al_sym("i"), int64_t{0}), al_sym("acc")),
          sexp(al_sym("done"), al_sym("acc"))
        )
      ),
      sexp(
        al_sym("block"),
        al_sym("inner"),
        sexp(sexp(al_sym("j"), al_sym("i64")), sexp(al_sym("s"), al_sym("i64"))),
        sexp(
          al_sym("="),
          sexp(al_sym("ci"), al_sym("b1")),
          sexp(al_sym("l.lt"), al_sym("j"), al_sym("m"))
        ),
        sexp(al_sym("br"), al_sym("ci"), al_sym("step"), al_sym("next"))
      ),
      sexp(
        al_sym("block"),
        al_sym("step"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("p"), al_sym("i64")),
          sexp(al_sym("l.mul"), al_sym("i"), al_sym("j"))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("s1"), al_sym("i64")),
          sexp(al_sym("l.add"), al_sym("s"), al_sym("p"))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("j1"), al_sym("i64")),
          sexp(al_sym("l.add"), al_sym("j"), sexp(al_sym("i"), int64_t{1}))
        ),
        sexp(al_sym("jump"), sexp(al_sym("inner"), al_sym("j1"), al_sym("s1")))
      ),
      sexp(
        al_sym("block"),
        al_sym("next"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("i1"), al_sym("i64")),
          sexp(al_sym("l.add"), al_sym("i"), sexp(al_sym("i"), int64_t{1}))
        ),
        sexp(al_sym("jump"), sexp(al_sym("outer"), al_sym("i1"), al_sym("s")))
      ),
      sexp(
        al_sym("block"),
        al_sym("done"),
        sexp(sexp(al_sym("r"), al_sym("i64"))),
        sexp(al_sym("ret"), al_sym("r"))
      )
    ),
    sexp(
      al_sym("func"),
      al_sym("irred"),
      sexp(sexp(al_sym("c"), al_sym("b1")), sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), sexp(al_sym("effects"), al_sym("div")), sexp(al_sym("caps"))),
      sexp(
        al_sym("block"),
        al_sym("entry"),
        sexp(sexp(al_sym("c"), al_sym("b1")), sexp(al_sym("n"), al_sym("i64"))),
        sexp(
          al_sym("br"),
          al_sym("c"),
          sexp(al_sym("ba"), al_sym("n"), sexp(al_sym("i"), int64_t{1})),
          sexp(al_sym("bb"), al_sym("n"), sexp(al_sym("i"), int64_t{2}))
        )
      ),
      sexp(
        al_sym("block"),
        al_sym("ba"),
        sexp(sexp(al_sym("ka"), al_sym("i64")), sexp(al_sym("sa"), al_sym("i64"))),
        sexp(
          al_sym("="),
          sexp(al_sym("da"), al_sym("b1")),
          sexp(al_sym("l.le"), al_sym("ka"), sexp(al_sym("i"), int64_t{0}))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("ka1"), al_sym("i64")),
          sexp(al_sym("l.sub"), al_sym("ka"), sexp(al_sym("i"), int64_t{1}))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("sa1"), al_sym("i64")),
          sexp(al_sym("l.add"), al_sym("sa"), sexp(al_sym("i"), int64_t{10}))
        ),
        sexp(
          al_sym("br"),
          al_sym("da"),
          sexp(al_sym("exit"), al_sym("sa")),
          sexp(al_sym("bb"), al_sym("ka1"), al_sym("sa1"))
        )
      ),
      sexp(
        al_sym("block"),
        al_sym("bb"),
        sexp(sexp(al_sym("kb"), al_sym("i64")), sexp(al_sym("sb"), al_sym("i64"))),
        sexp(
          al_sym("="),
          sexp(al_sym("db"), al_sym("b1")),
          sexp(al_sym("l.le"), al_sym("kb"), sexp(al_sym("i"), int64_t{0}))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("kb1"), al_sym("i64")),
          sexp(al_sym("l.sub"), al_sym("kb"), sexp(al_sym("i"), int64_t{1}))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("sb1"), al_sym("i64")),
          sexp(al_sym("l.add"), al_sym("sb"), sexp(al_sym("i"), int64_t{3}))
        ),
        sexp(
          al_sym("br"),
          al_sym("db"),
          sexp(al_sym("exit"), al_sym("sb")),
          sexp(al_sym("ba"), al_sym("kb1"), al_sym("sb1"))
        )
      ),
      sexp(
        al_sym("block"),
        al_sym("exit"),
        sexp(sexp(al_sym("r"), al_sym("i64"))),
        sexp(al_sym("ret"), al_sym("r"))
      )
    ),
    sexp(
      al_sym("func"),
      al_sym("phi_swap"),
      sexp(
        sexp(al_sym("n"), al_sym("i64")),
        sexp(al_sym("a"), al_sym("i64")),
        sexp(al_sym("b"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), sexp(al_sym("effects"), al_sym("div")), sexp(al_sym("caps"))),
      sexp(
        al_sym("block"),
        al_sym("entry"),
        sexp(
          sexp(al_sym("n"), al_sym("i64")),
          sexp(al_sym("a"), al_sym("i64")),
          sexp(al_sym("b"), al_sym("i64"))
        ),
        sexp(al_sym("jump"), sexp(al_sym("hdr"), al_sym("n"), al_sym("a"), al_sym("b")))
      ),
      sexp(
        al_sym("block"),
        al_sym("hdr"),
        sexp(
          sexp(al_sym("k"), al_sym("i64")),
          sexp(al_sym("x"), al_sym("i64")),
          sexp(al_sym("y"), al_sym("i64"))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("z"), al_sym("b1")),
          sexp(al_sym("l.le"), al_sym("k"), sexp(al_sym("i"), int64_t{0}))
        ),
        sexp(al_sym("br"), al_sym("z"), al_sym("done"), al_sym("step"))
      ),
      sexp(
        al_sym("block"),
        al_sym("step"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("k1"), al_sym("i64")),
          sexp(al_sym("l.sub"), al_sym("k"), sexp(al_sym("i"), int64_t{1}))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("ny"), al_sym("i64")),
          sexp(al_sym("l.add"), al_sym("x"), al_sym("y"))
        ),
        sexp(al_sym("jump"), sexp(al_sym("hdr"), al_sym("k1"), al_sym("y"), al_sym("ny")))
      ),
      sexp(al_sym("block"), al_sym("done"), nullptr, sexp(al_sym("ret"), al_sym("x")))
    )
  );
}

/// Lower one fixture function from `xa-be-wasm-scfg-fixture`, verifying expected structured-vs-fallback dispatch mode.
// local
[[nodiscard]] AlVal xa_be_wasm_scfg_fixture_fn(auto fn, auto type_i, auto expect_scfg) {
  const auto mc = al_put(AlMap{}, "nogc", AlMap{});
  const auto fx = xa_be_wasm_mk_fx(fn, nullptr, nullptr, nullptr, mc);
  const auto has_scfg = (!(al_is_null(al_get(fx, "scfg"))));
  const auto has_disp = (!(al_is_null(al_get(fx, "dispatch-depths"))));
  (void)([&]() -> AlVal {
    if (al_eq(has_scfg, expect_scfg) && al_eq(has_disp, (!al_truthy(expect_scfg)))) {
      return true;
    } else {
      throw std::runtime_error(al_str(al_cat("scfg fixture mode mismatch for ", al_str(xa_air_fn_name(fn)))));
    }
  }());
  const auto r = xa_be_wasm_emit_body(fn, fx, mc);
  const auto pv = xa_be_wasm_param_vts(xa_air_fn_params(fn), nullptr);
  const auto pp = xa_obj_wasm_pp_body(
    al_reverse(al_head(r)),
    xa_list_len(pv),
    al_reverse(al_get(fx, "ltypes")),
    al_list(int64_t{126}),
    int64_t{0}
  );
  return al_list(
    type_i,
    al_nth(int64_t{2}, pp),
    xa_obj_wasm_pp_fix(al_nth(int64_t{0}, pp), AlMap{}, al_nth(int64_t{3}, pp), nullptr)
  );
}

/// Emit the structured-CFG + irreducible-fallback selftest Wasm module to the path passed after `--`.
// effects: (!io !fs)
[[nodiscard]] AlVal xa_be_wasm_scfg_selftest_cli() {
  const auto av = xa_obj_cli_after_dd(al_sys_argv());
  const auto parsed = xa_air_parse_mod(xa_be_wasm_scfg_fixture());
  const auto m = [&]() -> AlVal {
    if (al_truthy(xa_air_err_p(parsed))) {
      throw std::runtime_error(al_str(al_tail(parsed)));
    } else {
      return al_tail(parsed);
    }
  }();
  const auto chk = xa_air_verify_mod_opts(m, true);
  const auto fs = [&]() -> AlVal {
    if (al_truthy(al_head(chk))) {
      return xa_air_mod_funcs(m);
    } else {
      throw std::runtime_error(al_str(xa_air_drv_join_errs(al_nth(int64_t{1}, chk), "")));
    }
  }();
  const auto bytes = xa_obj_wasm_emit(
    al_list(
      al_cons(al_sym("types"), al_list(
        al_list(al_list(int64_t{126}, int64_t{126}), al_list(int64_t{126})),
        al_list(al_list(int64_t{127}, int64_t{126}), al_list(int64_t{126})),
        al_list(al_list(int64_t{126}, int64_t{126}, int64_t{126}), al_list(int64_t{126}))
      )),
      al_cons(al_sym("funcs"), al_list(
        xa_be_wasm_scfg_fixture_fn(al_nth(int64_t{0}, fs), int64_t{0}, true),
        xa_be_wasm_scfg_fixture_fn(al_nth(int64_t{1}, fs), int64_t{1}, nullptr),
        xa_be_wasm_scfg_fixture_fn(al_nth(int64_t{2}, fs), int64_t{2}, true)
      )),
      al_cons(al_sym("memory"), al_list(int64_t{1}, int64_t{1})),
      al_cons(al_sym("globals"), xa_be_wasm_globals(int64_t{61440}, int64_t{0}, int64_t{0}, AlMap{})),
      al_cons(al_sym("exports"), al_list(
        al_list("nested2", int64_t{0}, int64_t{0}),
        al_list("irred", int64_t{0}, int64_t{1}),
        al_list("phi_swap", int64_t{0}, int64_t{2}),
        al_list("memory", int64_t{2}, int64_t{0})
      ))
    )
  );
  (void)(xa_obj_write_file(al_head(av), bytes));
  return int64_t{0};
}

/// True when instruction `ins` may grow linear memory (requiring `$tlim8` refresh when hoisted).
[[nodiscard]] AlVal xa_be_wasm_may_grow_p(auto ins, auto ng) {
  const auto op = al_str(xa_air_inst_op(ins));
  if (al_truthy(xa_be_wasm_safepoint_p(ins, ng))) {
    return true;
  } else if (al_equal(op, "call.ext.raw") ||
    al_equal(op, "l.sys") ||
    al_equal(op, "l.store.wb") ||
    al_equal(op, "call") ||
    al_equal(op, "call.u") ||
    al_equal(op, "call.clo")) {
    return true;
  } else if (al_equal(op, "call.rt")) {
    const auto nm = xa_air_v_callee_name(xa_air_inst_args(ins));
    return (!(al_equal(nm, "rt_w1d_vec_writable") || al_equal(nm, "rt_w1d_in_nursery")));
  } else {
    return nullptr;
  }
}

/// Key string for an indexed `l.loadx`/`l.storex` access `(base, idx, scale)` in `mchk` maps (NUL-separated).
// local
[[nodiscard]] AlVal xa_be_wasm_mchk_xkey(auto bnm, auto inm, auto sc) {
  return al_cat(al_str(bnm), al_cat(al_bytes_byte(int64_t{0}), al_cat(al_str(inm), al_cat(al_bytes_byte(int64_t{0}), al_str(sc)))));
}

/// Extract `(list key const-off width is-load)` for a fixed-offset or indexed `l.load*`/`l.store*`, or `nil`.
// local
[[nodiscard]] AlVal xa_be_wasm_mchk_access(auto ins, auto valtbl) {
  const auto op = al_str(xa_air_inst_op(ins));
  if (al_equal(op, "l.load") ||
    al_equal(op, "l.load.imm") ||
    al_equal(op, "l.load.acq") ||
    al_equal(op, "l.load.sc")) {
    const auto args = xa_air_inst_args(ins);
    const auto ty = xa_be_wasm_imm_type(args);
    const auto rest = al_if(al_is_null(ty), [&]() { return args; }, [&]() { return al_tail(args); });
    const auto bop = al_nth(int64_t{0}, rest);
    const auto off = al_if(al_is_pair(al_tail(rest)), [&]() { return al_nth(int64_t{1}, rest); }, [&]() { return al_list(al_sym("imm-i"), int64_t{0}); });
    const auto d = al_head(xa_air_inst_dsts(ins));
    const auto mty = al_if(al_is_null(ty), [&]() { return xa_be_wasm_tyname(xa_air_v_dst_type(d)); }, [&]() { return ty; });
    if (al_eq(xa_air_v_op_tag(bop), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(off), al_sym("imm-i")) &&
      (xa_air_v_op_arg1(off) >= int64_t{-2147483648}) &&
      (xa_air_v_op_arg1(off) <= int64_t{2147483647})) {
      return al_list(
        al_str(xa_air_v_op_arg1(bop)),
        xa_air_v_op_arg1(off),
        xa_be_wasm_mem_width(mty),
        true
      );
    } else {
      return nullptr;
    }
  } else if (al_equal(op, "l.store") || al_equal(op, "l.store.rel") || al_equal(op, "l.store.sc")) {
    const auto args = xa_air_inst_args(ins);
    const auto ty = xa_be_wasm_imm_type(args);
    const auto rest = al_if(al_is_null(ty), [&]() { return args; }, [&]() { return al_tail(args); });
    const auto bop = al_nth(int64_t{0}, rest);
    const auto off = al_nth(int64_t{1}, rest);
    const auto vop = al_nth(int64_t{2}, rest);
    const auto mty = al_if(al_is_null(ty), [&]() { return xa_be_wasm_tyname(xa_air_v_op_type(vop, valtbl)); }, [&]() { return ty; });
    if (al_eq(xa_air_v_op_tag(bop), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(off), al_sym("imm-i")) &&
      (xa_air_v_op_arg1(off) >= int64_t{-2147483648}) &&
      (xa_air_v_op_arg1(off) <= int64_t{2147483647})) {
      return al_list(
        al_str(xa_air_v_op_arg1(bop)),
        xa_air_v_op_arg1(off),
        xa_be_wasm_mem_width(mty),
        nullptr
      );
    } else {
      return nullptr;
    }
  } else if (al_equal(op, "l.loadx")) {
    const auto args = xa_air_inst_args(ins);
    const auto ty = xa_be_wasm_imm_type(args);
    const auto rest = al_if(al_is_null(ty), [&]() { return args; }, [&]() { return al_tail(args); });
    const auto bop = al_nth(int64_t{0}, rest);
    const auto iop = al_nth(int64_t{1}, rest);
    const auto sop = al_nth(int64_t{2}, rest);
    const auto off = al_if((xa_list_len(rest) >= int64_t{4}), [&]() { return al_nth(int64_t{3}, rest); }, [&]() { return al_list(al_sym("imm-i"), int64_t{0}); });
    const auto d = al_head(xa_air_inst_dsts(ins));
    const auto mty = al_if(al_is_null(ty), [&]() { return xa_be_wasm_tyname(xa_air_v_dst_type(d)); }, [&]() { return ty; });
    if (al_eq(xa_air_v_op_tag(bop), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(iop), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(sop), al_sym("imm-i")) &&
      al_eq(xa_air_v_op_tag(off), al_sym("imm-i")) &&
      (xa_air_v_op_arg1(off) >= int64_t{-2147483648}) &&
      (xa_air_v_op_arg1(off) <= int64_t{2147483647})) {
      return al_list(
        xa_be_wasm_mchk_xkey(
          xa_air_v_op_arg1(bop),
          xa_air_v_op_arg1(iop),
          xa_air_v_op_arg1(sop)
        ),
        xa_air_v_op_arg1(off),
        xa_be_wasm_mem_width(mty),
        nullptr
      );
    } else {
      return nullptr;
    }
  } else if (al_equal(op, "l.storex")) {
    const auto args = xa_air_inst_args(ins);
    const auto ty = xa_be_wasm_imm_type(args);
    const auto rest = al_if(al_is_null(ty), [&]() { return args; }, [&]() { return al_tail(args); });
    const auto n = xa_list_len(rest);
    const auto bop = al_nth(int64_t{0}, rest);
    const auto iop = al_nth(int64_t{1}, rest);
    const auto sop = al_nth(int64_t{2}, rest);
    const auto off = al_if((n >= int64_t{5}), [&]() { return al_nth(int64_t{3}, rest); }, [&]() { return al_list(al_sym("imm-i"), int64_t{0}); });
    const auto vop = al_nth(al_fx_sub(n, int64_t{1}), rest);
    const auto mty = al_if(al_is_null(ty), [&]() { return xa_be_wasm_tyname(xa_air_v_op_type(vop, valtbl)); }, [&]() { return ty; });
    if (al_eq(xa_air_v_op_tag(bop), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(iop), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(sop), al_sym("imm-i")) &&
      al_eq(xa_air_v_op_tag(off), al_sym("imm-i")) &&
      (xa_air_v_op_arg1(off) >= int64_t{-2147483648}) &&
      (xa_air_v_op_arg1(off) <= int64_t{2147483647})) {
      return al_list(
        xa_be_wasm_mchk_xkey(
          xa_air_v_op_arg1(bop),
          xa_air_v_op_arg1(iop),
          xa_air_v_op_arg1(sop)
        ),
        xa_air_v_op_arg1(off),
        xa_be_wasm_mem_width(mty),
        nullptr
      );
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// True when offset map `om` (`off -> width`) covers `[k, k + w)`.
// local
[[nodiscard]] AlVal xa_be_wasm_mchk_covered_p(auto ks, auto om, auto k, auto w) {
  if (al_is_null(ks)) {
    return nullptr;
  } else {
    const auto k0 = al_head(ks);
    const auto w0 = al_get(om, k0);
    if ((k0 <= k) && ((k + w) <= (k0 + w0))) {
      return true;
    } else {
      return xa_be_wasm_mchk_covered_p(al_tail(ks), om, k, w);
    }
  }
}

/// Record proven checked span `[k, k + w)` for base `bnm` in check map `cm`.
// local
[[nodiscard]] AlVal xa_be_wasm_mchk_add(auto cm, auto bnm, auto k, auto w) {
  const auto om = [&]() -> AlVal {
    const auto v = al_get(cm, bnm);
    if (al_is_null(v)) {
      return AlMap{};
    } else {
      return v;
    }
  }();
  const auto old = al_get(om, k);
  return al_put(cm, bnm, al_put(om, k, al_if((al_is_null(old) || (w > old)), [&]() { return w; }, [&]() { return old; })));
}

/// Intersect two offset maps `om1` and `om2` (`off -> min(w1, w2)`).
// local
[[nodiscard]] AlVal xa_be_wasm_mchk_inter_om(auto ks, auto om1, auto om2, auto acc) {
  if (al_is_null(ks)) {
    return acc;
  } else {
    const auto k = al_head(ks);
    const auto w1 = al_get(om1, k);
    const auto w2 = al_get(om2, k);
    return xa_be_wasm_mchk_inter_om(
      al_tail(ks),
      om1,
      om2,
      al_if(al_is_null(w2), [&]() { return acc; }, [&]() { return al_put(acc, k, al_if((w1 < w2), [&]() { return w1; }, [&]() { return w2; })); })
    );
  }
}

/// Intersect two base-check maps `cm1` and `cm2`.
// local
[[nodiscard]] AlVal xa_be_wasm_mchk_inter(auto ks, auto cm1, auto cm2, auto acc) {
  if (al_is_null(ks)) {
    return acc;
  } else {
    const auto b = al_head(ks);
    const auto om2 = al_get(cm2, b);
    if (al_is_null(om2)) {
      return xa_be_wasm_mchk_inter(al_tail(ks), cm1, cm2, acc);
    } else {
      const auto om = xa_be_wasm_mchk_inter_om(al_map_keys(al_get(cm1, b)), al_get(cm1, b), om2, AlMap{});
      return xa_be_wasm_mchk_inter(
        al_tail(ks),
        cm1,
        cm2,
        al_if((al_len(om) > int64_t{0}), [&]() { return al_put(acc, b, om); }, [&]() { return acc; })
      );
    }
  }
}

/// Meet proven check maps across all strictly-preceding predecessors `ps` of block `bi`.
// local
[[nodiscard]] AlVal xa_be_wasm_mchk_meet(auto ps, auto bi, auto outs, auto found, auto cur) {
  if (al_is_null(ps)) {
    if (al_truthy(found)) {
      return cur;
    } else {
      return AlMap{};
    }
  } else {
    const auto p = al_head(ps);
    if (p >= bi) {
      return AlMap{};
    } else {
      const auto om = al_get(outs, p);
      if (al_is_null(om)) {
        return AlMap{};
      } else {
        return xa_be_wasm_mchk_meet(
          al_tail(ps),
          bi,
          outs,
          true,
          al_if((!al_truthy(found)), [&]() { return om; }, [&]() { return xa_be_wasm_mchk_inter(al_map_keys(cur), cur, om, AlMap{}); })
        );
      }
    }
  }
}

/// True when `ins` is a pure, non-trapping, non-memory instruction safe to cross when coalescing loads on one base.
// local
[[nodiscard]] AlVal xa_be_wasm_mchk_pure_p(auto ins) {
  const auto op = al_str(xa_air_inst_op(ins));
  return xa_be_wasm_str_case(
    op,
    ("h.const"("h.refine", "l.mov", "l.val.bits", "l.fix.word", "l.tag", "l.untag", "l.addr", "l.ptr.add", "l.i64.to.ptr", "l.ptr.to.i64", "l.add", "l.sub", "l.mul", "l.and", "l.or", "l.xor", "l.shl", "l.shr", "l.sar", "l.eq", "l.ne", "l.lt", "l.le", "l.gt", "l.ge", "l.ult", "l.ule", "l.ugt", "l.uge", "l.select", "l.zext", "l.sext", "l.trunc", "l.bitcast", "l.not", "l.neg", "l.clz", "l.ctz", "l.popcnt", "l.bswap", "l.fadd", "l.fsub", "l.fmul", "l.fdiv", "l.fcmp", "l.fmin", "l.fmax", "l.fsqrt", "l.cvt.i64.f64", "l.cvt.f64.i64", "l.cvt.f32.f64", "l.cvt.f64.f32", "l.tc.load", "l.cpu.has"))(true),
    else_(nullptr)
  );
}

/// Look ahead across consecutive pure ops and loads on the same base `bnm` to compute coalescable `[lo, hi)`.
// local
[[nodiscard]] AlVal xa_be_wasm_mchk_span_ahead(auto insts, auto j, auto n, auto bnm, auto lo, auto hi, auto cnt, auto valtbl) {
  if (j >= n) {
    if ((cnt >= int64_t{2}) && ((hi - lo) <= int64_t{4096})) {
      return al_cons(lo, (hi - lo));
    } else {
      return nullptr;
    }
  } else {
    const auto ins = xa_air_v_inst_at(insts, j);
    const auto acc = xa_be_wasm_mchk_access(ins, valtbl);
    if ((!al_is_null(acc)) &&
      al_truthy(al_nth(int64_t{3}, acc)) &&
      al_equal(al_nth(int64_t{0}, acc), bnm)) {
      const auto k = al_nth(int64_t{1}, acc);
      const auto e = (k + al_nth(int64_t{2}, acc));
      const auto nlo = al_if((k < lo), [&]() { return k; }, [&]() { return lo; });
      const auto nhi = al_if((e > hi), [&]() { return e; }, [&]() { return hi; });
      if ((nhi - nlo) <= int64_t{4096}) {
        return xa_be_wasm_mchk_span_ahead(
          insts,
          al_fx_add(j, int64_t{1}),
          n,
          bnm,
          nlo,
          nhi,
          al_fx_add(cnt, int64_t{1}),
          valtbl
        );
      } else if (cnt >= int64_t{2}) {
        return al_cons(lo, (hi - lo));
      } else {
        return nullptr;
      }
    } else if (al_truthy(xa_be_wasm_mchk_pure_p(ins))) {
      return xa_be_wasm_mchk_span_ahead(insts, al_fx_add(j, int64_t{1}), n, bnm, lo, hi, cnt, valtbl);
    } else {
      if ((cnt >= int64_t{2}) && ((hi - lo) <= int64_t{4096})) {
        return al_cons(lo, (hi - lo));
      } else {
        return nullptr;
      }
    }
  }
}

/// Scan instructions `ii..n-1` of block `bi` recording redundant checks (`skip`) and coalesced spans (`spans`).
// local
[[nodiscard]] AlVal xa_be_wasm_mchk_insts(auto insts, auto ii, auto n, auto bi, auto cur, auto skip, auto spans, auto ng, auto valtbl) {
  if (ii >= n) {
    return al_list(cur, skip, spans);
  } else {
    const auto ins = xa_air_v_inst_at(insts, ii);
    if (al_truthy(xa_be_wasm_safepoint_p(ins, ng))) {
      return xa_be_wasm_mchk_insts(
        insts,
        al_fx_add(ii, int64_t{1}),
        n,
        bi,
        AlMap{},
        skip,
        spans,
        ng,
        valtbl
      );
    } else {
      const auto acc = xa_be_wasm_mchk_access(ins, valtbl);
      if (al_is_null(acc)) {
        return xa_be_wasm_mchk_insts(
          insts,
          al_fx_add(ii, int64_t{1}),
          n,
          bi,
          cur,
          skip,
          spans,
          ng,
          valtbl
        );
      } else {
        const auto bnm = al_nth(int64_t{0}, acc);
        const auto k = al_nth(int64_t{1}, acc);
        const auto w = al_nth(int64_t{2}, acc);
        const auto is_ld = al_nth(int64_t{3}, acc);
        const auto om = al_get(cur, bnm);
        const auto key = al_fx_add(al_fx_mul(bi, int64_t{4294967296LL}), ii);
        if ((!al_is_null(om)) && al_truthy(xa_be_wasm_mchk_covered_p(al_map_keys(om), om, k, w))) {
          return xa_be_wasm_mchk_insts(
            insts,
            al_fx_add(ii, int64_t{1}),
            n,
            bi,
            cur,
            al_put(skip, key, true),
            spans,
            ng,
            valtbl
          );
        } else {
          const auto sp = [&]() -> AlVal {
            if (al_truthy(is_ld)) {
              return xa_be_wasm_mchk_span_ahead(
                insts,
                al_fx_add(ii, int64_t{1}),
                n,
                bnm,
                k,
                (k + w),
                int64_t{1},
                valtbl
              );
            } else {
              return nullptr;
            }
          }();
          if ((!al_is_null(sp)) && (al_tail(sp) > w)) {
            return xa_be_wasm_mchk_insts(
              insts,
              al_fx_add(ii, int64_t{1}),
              n,
              bi,
              xa_be_wasm_mchk_add(cur, bnm, al_head(sp), al_tail(sp)),
              skip,
              al_put(spans, key, sp),
              ng,
              valtbl
            );
          } else {
            return xa_be_wasm_mchk_insts(
              insts,
              al_fx_add(ii, int64_t{1}),
              n,
              bi,
              xa_be_wasm_mchk_add(cur, bnm, k, w),
              skip,
              spans,
              ng,
              valtbl
            );
          }
        }
      }
    }
  }
}

/// Run forward bounds-check elimination and intra-block load-span coalescing across blocks `bi..nb-1`.
// local
[[nodiscard]] AlVal xa_be_wasm_mchk_blks(auto blks, auto bi, auto nb, auto preds, auto lend, auto outs, auto skip, auto spans, auto ng, auto valtbl) {
  if (bi >= nb) {
    return al_cons(skip, spans);
  } else {
    const auto in_m = al_if(((bi == int64_t{0}) || (!(al_is_null(al_get(lend, bi))))), [&]() { return AlMap{}; }, [&]() { return xa_be_wasm_mchk_meet(al_get(preds, bi), bi, outs, nullptr, AlMap{}); });
    const auto insts = xa_air_blk_insts(xa_air_v_blk_at(blks, bi));
    const auto r = xa_be_wasm_mchk_insts(
      insts,
      int64_t{0},
      xa_air_v_ninsts(insts),
      bi,
      in_m,
      skip,
      spans,
      ng,
      valtbl
    );
    return xa_be_wasm_mchk_blks(
      blks,
      al_fx_add(bi, int64_t{1}),
      nb,
      preds,
      lend,
      al_put(outs, bi, al_nth(int64_t{0}, r)),
      al_nth(int64_t{1}, r),
      al_nth(int64_t{2}, r),
      ng,
      valtbl
    );
  }
}

/// Build `(cons skip-chk span-chk)` bounds-check plan for a function.
[[nodiscard]] AlVal xa_be_wasm_mchk_plan(auto blks, auto infos, auto nb, auto scfg, auto ng, auto valtbl) {
  const auto preds = xa_be_wasm_ssync_preds(infos, int64_t{0}, nb, AlMap{});
  const auto lend = al_if(al_is_null(scfg), [&]() { return AlMap{}; }, [&]() { return al_nth(int64_t{1}, scfg); });
  return xa_be_wasm_mchk_blks(
    blks,
    int64_t{0},
    nb,
    preds,
    lend,
    AlMap{},
    AlMap{},
    AlMap{},
    ng,
    valtbl
  );
}

/// True when the current block should emit inline biased bounds checks rather than outlined `__wasm_chk*`/`ld64` calls.
[[nodiscard]] AlVal xa_be_wasm_inline_mem_p(auto bi, auto fx, auto mc) {
  return al_and(
    (!(al_truthy(xa_be_wasm_o(mc, "compact")))),
    [&]() -> AlVal {
      return al_and(
        (!(al_truthy(al_get(fx, "rt-p")))),
        [&]() -> AlVal {
          return [&]() -> AlVal {
            const auto ilb = al_get(fx, "in-loop-blks");
            return ((!al_is_null(ilb)) && (!(al_is_null(al_get(ilb, bi)))));
          }();
        }
      );
    }
  );
}

/// Compare `addr - 4096` on the stack against the `nb`-byte limit, reading hoisted `$tlim8` when active.
[[nodiscard]] AlVal xa_be_wasm_chk_limit_fx(auto nb, auto fx, auto acc) {
  if ((nb == int64_t{8}) && al_truthy(al_get(fx, "use-tlim8"))) {
    return xa_obj_wasm_op(int64_t{86}, xa_obj_wasm_local_get(al_get(fx, "tlim8"), acc));
  } else {
    return xa_be_wasm_chk_limit(nb, xa_be_wasm_g_lim(nb), acc);
  }
}

/// Inline biased address check using `$tlim8` when hoisted: leaves biased i32 (`addr - 4096` if `bias-p`, else `addr`).
[[nodiscard]] AlVal xa_be_wasm_addr_inline(auto base, auto off, auto nb, auto fx, auto mc, auto acc) {
  const auto ta = al_get(fx, "ta");
  if (al_truthy(xa_be_wasm_bias_p(off))) {
    const auto r0 = xa_be_wasm_op(base, int64_t{126}, nullptr, fx, mc, acc);
    return al_cons([&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = al_head(r0);
      [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_i64_const((xa_air_v_op_arg1(off) - int64_t{4096}), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_op(int64_t{124}, _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_local_tee(ta, _x_th_3);
      [[maybe_unused]] const auto _x_th_5 = xa_be_wasm_chk_limit_fx(nb, fx, _x_th_4);
      [[maybe_unused]] const auto _x_th_6 = xa_be_wasm_oob_br(_x_th_5);
      [[maybe_unused]] const auto _x_th_7 = xa_obj_wasm_local_get(ta, _x_th_6);
      return xa_obj_wasm_op(int64_t{167}, _x_th_7);
    }(), al_tail(r0));
  } else {
    const auto r0 = xa_be_wasm_op(base, int64_t{126}, nullptr, fx, mc, acc);
    const auto r1 = [&]() -> AlVal {
      if (al_eq(xa_air_v_op_tag(off), al_sym("imm-i")) && (xa_air_v_op_arg1(off) == int64_t{0})) {
        return r0;
      } else {
        const auto ro = xa_be_wasm_op(off, int64_t{126}, nullptr, fx, al_tail(r0), al_head(r0));
        return al_cons(al_cons(int64_t{124}, al_head(ro)), al_tail(ro));
      }
    }();
    return al_cons([&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = al_head(r1);
      [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_local_tee(ta, _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_i64_const(int64_t{4096}, _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_op(int64_t{125}, _x_th_3);
      [[maybe_unused]] const auto _x_th_5 = xa_be_wasm_chk_limit_fx(nb, fx, _x_th_4);
      [[maybe_unused]] const auto _x_th_6 = xa_be_wasm_oob_br(_x_th_5);
      [[maybe_unused]] const auto _x_th_7 = xa_obj_wasm_local_get(ta, _x_th_6);
      return xa_obj_wasm_op(int64_t{167}, _x_th_7);
    }(), al_tail(r1));
  }
}

/// Inline indexed address check (`base + idx*scale + off`) using `$tlim8` when hoisted and biased memarg offset.
[[nodiscard]] AlVal xa_be_wasm_addrx_inline(auto base, auto idx, auto scale, auto off, auto nb, auto fx, auto mc, auto acc) {
  const auto ta = al_get(fx, "ta");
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
  if (al_truthy(xa_be_wasm_bias_p(off))) {
    return al_cons([&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = a2;
      [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_i64_const((xa_air_v_op_arg1(off) - int64_t{4096}), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_op(int64_t{124}, _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_local_tee(ta, _x_th_3);
      [[maybe_unused]] const auto _x_th_5 = xa_be_wasm_chk_limit_fx(nb, fx, _x_th_4);
      [[maybe_unused]] const auto _x_th_6 = xa_be_wasm_oob_br(_x_th_5);
      [[maybe_unused]] const auto _x_th_7 = xa_obj_wasm_local_get(ta, _x_th_6);
      return xa_obj_wasm_op(int64_t{167}, _x_th_7);
    }(), al_tail(r2));
  } else {
    const auto r3 = [&]() -> AlVal {
      if (al_eq(xa_air_v_op_tag(off), al_sym("imm-i")) && (xa_air_v_op_arg1(off) == int64_t{0})) {
        return al_cons(a2, al_tail(r2));
      } else {
        const auto ro = xa_be_wasm_op(off, int64_t{126}, nullptr, fx, al_tail(r2), a2);
        return al_cons(al_cons(int64_t{124}, al_head(ro)), al_tail(ro));
      }
    }();
    return al_cons([&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = al_head(r3);
      [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_local_tee(ta, _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_i64_const(int64_t{4096}, _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_op(int64_t{125}, _x_th_3);
      [[maybe_unused]] const auto _x_th_5 = xa_be_wasm_chk_limit_fx(nb, fx, _x_th_4);
      [[maybe_unused]] const auto _x_th_6 = xa_be_wasm_oob_br(_x_th_5);
      [[maybe_unused]] const auto _x_th_7 = xa_obj_wasm_local_get(ta, _x_th_6);
      return xa_obj_wasm_op(int64_t{167}, _x_th_7);
    }(), al_tail(r3));
  }
}

/// Push an already-proven-safe i32 address; when `0 <= k <= 4096`, `k` folds into the Wasm memarg offset (0 extra ops).
// local
[[nodiscard]] AlVal xa_be_wasm_unchecked_addr(auto base, auto k, auto fx, auto mc, auto acc) {
  const auto r0 = xa_be_wasm_op(base, int64_t{126}, nullptr, fx, mc, acc);
  const auto a1 = xa_obj_wasm_op(int64_t{167}, al_head(r0));
  return al_cons(al_if(((k >= int64_t{0}) && (k <= int64_t{4096})), [&]() { return a1; }, [&]() { return xa_obj_wasm_op(int64_t{106}, xa_obj_wasm_i32_const(k, a1)); }), al_tail(r0));
}

/// Memarg offset paired with `xa-be-wasm-unchecked-addr` / `xa-be-wasm-unchecked-addrx`.
// local
[[nodiscard]] AlVal xa_be_wasm_unchecked_moff(auto k) {
  if ((k >= int64_t{0}) && (k <= int64_t{4096})) {
    return k;
  } else {
    return int64_t{0};
  }
}

/// Push an already-proven-safe i32 indexed address `(wrap(base) + wrap(idx)*scale)` (+ k when outside 0..4096).
// local
[[nodiscard]] AlVal xa_be_wasm_unchecked_addrx(auto base, auto idx, auto scale, auto k, auto fx, auto mc, auto acc) {
  const auto r0 = xa_be_wasm_op(base, int64_t{126}, nullptr, fx, mc, acc);
  const auto a0 = xa_obj_wasm_op(int64_t{167}, al_head(r0));
  const auto r1 = xa_be_wasm_op(idx, int64_t{126}, nullptr, fx, al_tail(r0), a0);
  const auto a1 = xa_obj_wasm_op(int64_t{167}, al_head(r1));
  const auto sk = al_if(al_eq(xa_air_v_op_tag(scale), al_sym("imm-i")), [&]() { return xa_air_v_op_arg1(scale); }, [&]() { return int64_t{0}; });
  const auto a2 = [&]() -> AlVal {
    if (sk == int64_t{1}) {
      return a1;
    } else if (sk == int64_t{2}) {
      return xa_obj_wasm_op(int64_t{116}, xa_obj_wasm_i32_const(int64_t{1}, a1));
    } else if (sk == int64_t{4}) {
      return xa_obj_wasm_op(int64_t{116}, xa_obj_wasm_i32_const(int64_t{2}, a1));
    } else if (sk == int64_t{8}) {
      return xa_obj_wasm_op(int64_t{116}, xa_obj_wasm_i32_const(int64_t{3}, a1));
    } else {
      return xa_obj_wasm_op(int64_t{108}, xa_obj_wasm_i32_const(sk, a1));
    }
  }();
  const auto a3 = xa_obj_wasm_op(int64_t{106}, a2);
  return al_cons(al_if(((k >= int64_t{0}) && (k <= int64_t{4096})), [&]() { return a3; }, [&]() { return xa_obj_wasm_op(int64_t{106}, xa_obj_wasm_i32_const(k, a3)); }), al_tail(r1));
}

/// Check coalesced span `[base + k-min, base + k-min + span)` once and return biased i32 `wrap(base + k-min - 4096)`.
// local
[[nodiscard]] AlVal xa_be_wasm_span_addr(auto base, auto k_min, auto span, auto fx, auto mc, auto acc) {
  const auto ta = al_get(fx, "ta");
  const auto r0 = xa_be_wasm_op(base, int64_t{126}, nullptr, fx, mc, acc);
  const auto a1 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_head(r0);
    [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_i64_const((k_min - int64_t{4096}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_op(int64_t{124}, _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_local_tee(ta, _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = xa_obj_wasm_global_get(xa_be_wasm_g_memlim(), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = xa_be_wasm_chk_span(span, _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = xa_be_wasm_oob_br(_x_th_6);
    [[maybe_unused]] const auto _x_th_8 = xa_obj_wasm_local_get(ta, _x_th_7);
    return xa_obj_wasm_op(int64_t{167}, _x_th_8);
  }();
  return al_cons(a1, al_tail(r0));
}

/// Optimized `l.load*` lowering: skips dominated redundant checks, coalesces same-base spans, inlines in hot loops.
[[nodiscard]] AlVal xa_be_wasm_emit_load_opt(auto ins, auto bi, auto ii, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto ty = xa_be_wasm_imm_type(args);
  const auto rest = al_if(al_is_null(ty), [&]() { return args; }, [&]() { return al_tail(args); });
  const auto d = al_head(xa_air_inst_dsts(ins));
  const auto mty = al_if(al_is_null(ty), [&]() { return xa_be_wasm_tyname(xa_air_v_dst_type(d)); }, [&]() { return ty; });
  const auto off = al_if(al_is_pair(al_tail(rest)), [&]() { return al_nth(int64_t{1}, rest); }, [&]() { return al_list(al_sym("imm-i"), int64_t{0}); });
  const auto key = al_fx_add(al_fx_mul(bi, int64_t{4294967296LL}), ii);
  const auto skip = al_get(fx, "mchk-skip");
  const auto spans = al_get(fx, "mchk-span");
  if ((!al_is_null(skip)) && (!(al_is_null(al_get(skip, key))))) {
    const auto k = xa_air_v_op_arg1(off);
    const auto r = xa_be_wasm_unchecked_addr(al_nth(int64_t{0}, rest), k, fx, mc, acc);
    return al_cons(xa_be_wasm_set(
      xa_air_v_dst_name(d),
      xa_be_wasm_mem_vt(mty),
      fx,
      xa_be_wasm_load_ty_o(mty, xa_be_wasm_unchecked_moff(k), al_head(r))
    ), al_tail(r));
  } else if ((!al_is_null(spans)) && (!(al_is_null(al_get(spans, key))))) {
    const auto sp = al_get(spans, key);
    const auto r = xa_be_wasm_span_addr(al_nth(int64_t{0}, rest), al_head(sp), al_tail(sp), fx, mc, acc);
    const auto mo = (int64_t{4096} + (xa_air_v_op_arg1(off) - al_head(sp)));
    return al_cons(xa_be_wasm_set(
      xa_air_v_dst_name(d),
      xa_be_wasm_mem_vt(mty),
      fx,
      xa_be_wasm_load_ty_o(mty, mo, al_head(r))
    ), al_tail(r));
  } else if (al_truthy(xa_be_wasm_inline_mem_p(bi, fx, mc))) {
    const auto r = xa_be_wasm_addr_inline(
      al_nth(int64_t{0}, rest),
      off,
      xa_be_wasm_mem_width(mty),
      fx,
      mc,
      acc
    );
    return al_cons(xa_be_wasm_set(
      xa_air_v_dst_name(d),
      xa_be_wasm_mem_vt(mty),
      fx,
      xa_be_wasm_load_ty_o(mty, xa_be_wasm_moff(off), al_head(r))
    ), al_tail(r));
  } else {
    return xa_be_wasm_emit_load(ins, fx, mc, acc);
  }
}

/// Optimized `l.store*` lowering: skips dominated redundant checks and inlines bounds checks in hot loops.
[[nodiscard]] AlVal xa_be_wasm_emit_store_opt(auto ins, auto bi, auto ii, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto ty = xa_be_wasm_imm_type(args);
  const auto rest = al_if(al_is_null(ty), [&]() { return args; }, [&]() { return al_tail(args); });
  const auto off = al_nth(int64_t{1}, rest);
  const auto vop = al_nth(int64_t{2}, rest);
  const auto mty = al_if(al_is_null(ty), [&]() { return xa_be_wasm_opty(vop, fx); }, [&]() { return ty; });
  const auto key = al_fx_add(al_fx_mul(bi, int64_t{4294967296LL}), ii);
  const auto skip = al_get(fx, "mchk-skip");
  if ((!al_is_null(skip)) && (!(al_is_null(al_get(skip, key))))) {
    const auto k = xa_air_v_op_arg1(off);
    const auto r0 = xa_be_wasm_unchecked_addr(al_nth(int64_t{0}, rest), k, fx, mc, acc);
    const auto r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), nullptr, fx, al_tail(r0), al_head(r0));
    return al_cons(xa_be_wasm_store_ty_o(mty, xa_be_wasm_unchecked_moff(k), al_head(r1)), al_tail(r1));
  } else if (al_truthy(xa_be_wasm_inline_mem_p(bi, fx, mc))) {
    const auto r0 = xa_be_wasm_addr_inline(
      al_nth(int64_t{0}, rest),
      off,
      xa_be_wasm_mem_width(mty),
      fx,
      mc,
      acc
    );
    const auto r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), nullptr, fx, al_tail(r0), al_head(r0));
    return al_cons(xa_be_wasm_store_ty_o(mty, xa_be_wasm_moff(off), al_head(r1)), al_tail(r1));
  } else {
    return xa_be_wasm_emit_store(ins, fx, mc, acc);
  }
}

/// Optimized `l.loadx` lowering: skips dominated redundant indexed checks and inlines checks in hot loops.
[[nodiscard]] AlVal xa_be_wasm_emit_loadx_opt(auto ins, auto bi, auto ii, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto ty = xa_be_wasm_imm_type(args);
  const auto rest = al_if(al_is_null(ty), [&]() { return args; }, [&]() { return al_tail(args); });
  const auto d = al_head(xa_air_inst_dsts(ins));
  const auto mty = al_if(al_is_null(ty), [&]() { return xa_be_wasm_tyname(xa_air_v_dst_type(d)); }, [&]() { return ty; });
  const auto off = al_if((xa_list_len(rest) >= int64_t{4}), [&]() { return al_nth(int64_t{3}, rest); }, [&]() { return al_list(al_sym("imm-i"), int64_t{0}); });
  const auto key = al_fx_add(al_fx_mul(bi, int64_t{4294967296LL}), ii);
  const auto skip = al_get(fx, "mchk-skip");
  if ((!al_is_null(skip)) && (!(al_is_null(al_get(skip, key))))) {
    const auto k = xa_air_v_op_arg1(off);
    const auto r = xa_be_wasm_unchecked_addrx(
      al_nth(int64_t{0}, rest),
      al_nth(int64_t{1}, rest),
      al_nth(int64_t{2}, rest),
      k,
      fx,
      mc,
      acc
    );
    return al_cons(xa_be_wasm_set(
      xa_air_v_dst_name(d),
      xa_be_wasm_mem_vt(mty),
      fx,
      xa_be_wasm_load_ty_o(mty, xa_be_wasm_unchecked_moff(k), al_head(r))
    ), al_tail(r));
  } else if (al_truthy(xa_be_wasm_inline_mem_p(bi, fx, mc))) {
    const auto r = xa_be_wasm_addrx_inline(
      al_nth(int64_t{0}, rest),
      al_nth(int64_t{1}, rest),
      al_nth(int64_t{2}, rest),
      off,
      xa_be_wasm_mem_width(mty),
      fx,
      mc,
      acc
    );
    return al_cons(xa_be_wasm_set(
      xa_air_v_dst_name(d),
      xa_be_wasm_mem_vt(mty),
      fx,
      xa_be_wasm_load_ty_o(mty, xa_be_wasm_moff(off), al_head(r))
    ), al_tail(r));
  } else {
    return xa_be_wasm_emit_loadx_diet(ins, fx, mc, acc);
  }
}

/// Optimized `l.storex` lowering: skips dominated redundant indexed checks and inlines checks in hot loops.
[[nodiscard]] AlVal xa_be_wasm_emit_storex_opt(auto ins, auto bi, auto ii, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto ty = xa_be_wasm_imm_type(args);
  const auto rest = al_if(al_is_null(ty), [&]() { return args; }, [&]() { return al_tail(args); });
  const auto n = xa_list_len(rest);
  const auto vop = al_nth(al_fx_sub(n, int64_t{1}), rest);
  const auto off = al_if((n >= int64_t{5}), [&]() { return al_nth(int64_t{3}, rest); }, [&]() { return al_list(al_sym("imm-i"), int64_t{0}); });
  const auto mty = al_if(al_is_null(ty), [&]() { return xa_be_wasm_opty(vop, fx); }, [&]() { return ty; });
  const auto key = al_fx_add(al_fx_mul(bi, int64_t{4294967296LL}), ii);
  const auto skip = al_get(fx, "mchk-skip");
  if ((!al_is_null(skip)) && (!(al_is_null(al_get(skip, key))))) {
    const auto k = xa_air_v_op_arg1(off);
    const auto r0 = xa_be_wasm_unchecked_addrx(
      al_nth(int64_t{0}, rest),
      al_nth(int64_t{1}, rest),
      al_nth(int64_t{2}, rest),
      k,
      fx,
      mc,
      acc
    );
    const auto r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), nullptr, fx, al_tail(r0), al_head(r0));
    return al_cons(xa_be_wasm_store_ty_o(mty, xa_be_wasm_unchecked_moff(k), al_head(r1)), al_tail(r1));
  } else if (al_truthy(xa_be_wasm_inline_mem_p(bi, fx, mc))) {
    const auto r0 = xa_be_wasm_addrx_inline(
      al_nth(int64_t{0}, rest),
      al_nth(int64_t{1}, rest),
      al_nth(int64_t{2}, rest),
      off,
      xa_be_wasm_mem_width(mty),
      fx,
      mc,
      acc
    );
    const auto r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), nullptr, fx, al_tail(r0), al_head(r0));
    return al_cons(xa_be_wasm_store_ty_o(mty, xa_be_wasm_moff(off), al_head(r1)), al_tail(r1));
  } else {
    return xa_be_wasm_emit_storex_diet(ins, fx, mc, acc);
  }
}

/// Inline Wasm32 fast path for `call.rt rt_w1d_vec_writable(obj)` and `rt_w1d_in_nursery(obj)` (zero call overhead).
/// Semantics match `src/xa_air_rt_w1_data.aln` exactly (with Wasm32 `tc[sandbox] == 0`); returns `(acc . mc)` or `nil`.
[[nodiscard]] AlVal xa_be_wasm_emit_call_inline(auto ins, [[maybe_unused]] auto bi, auto fx, auto mc, auto acc) {
  const auto op = al_str(xa_air_inst_op(ins));
  const auto args = xa_air_inst_args(ins);
  const auto nm = xa_air_v_callee_name(args);
  const auto ds = xa_air_inst_dsts(ins);
  const auto vw_p = al_equal(nm, "rt_w1d_vec_writable");
  const auto in_p = al_equal(nm, "rt_w1d_in_nursery");
  if (al_equal(op, "call.rt") &&
    (al_truthy(vw_p) || al_truthy(in_p)) &&
    (xa_list_len(args) == int64_t{2}) &&
    al_is_pair(ds) &&
    al_is_null(al_tail(ds)) &&
    (!(al_truthy(xa_be_wasm_o(mc, "compact")))) &&
    (!(al_truthy(al_get(fx, "rt-p"))))) {
    const auto ta = al_get(fx, "ta");
    const auto tb = al_get(fx, "tb");
    const auto b0 = xa_be_wasm_tc_base();
    const auto ns = (b0 + al_nth(int64_t{0}, xa_air_tc_slot_info("nursery-start")));
    const auto ab = (b0 + al_nth(int64_t{0}, xa_air_tc_slot_info("arena-base")));
    const auto ne = (b0 + al_nth(int64_t{0}, xa_air_tc_slot_info("nursery-end")));
    const auto ad = (b0 + al_nth(int64_t{0}, xa_air_tc_slot_info("arena-depth")));
    const auto os = (b0 + al_nth(int64_t{0}, xa_air_tc_slot_info("old-start")));
    const auto ob = (b0 + al_nth(int64_t{0}, xa_air_tc_slot_info("old-bump")));
    const auto r0 = xa_be_wasm_op(al_nth(int64_t{1}, args), int64_t{126}, nullptr, fx, mc, acc);
    const auto a_nur = xa_be_wasm_asm(
      al_head(r0),
      ltee(ta),
      i32(ns),
      mem(int64_t{41}, int64_t{3}, int64_t{0}),
      op(int64_t{90}),
      lget(ta),
      i32(ab),
      mem(int64_t{41}, int64_t{3}, int64_t{0}),
      ltee(tb),
      op(int64_t{90}),
      op(int64_t{113}),
      lget(ta),
      i32(ne),
      mem(int64_t{41}, int64_t{3}, int64_t{0}),
      op(int64_t{84}),
      op(int64_t{113})
    );
    const auto a_res = [&]() -> AlVal {
      if (al_truthy(in_p)) {
        return xa_obj_wasm_op(int64_t{173}, a_nur);
      } else {
        return xa_be_wasm_asm(
          a_nur,
          if_(int64_t{126}),
          i64(int64_t{1}),
          else_(),
          lget(tb),
          i32(ad),
          mem(int64_t{41}, int64_t{3}, int64_t{0}),
          op(int64_t{132}),
          op(int64_t{80}),
          lget(ta),
          i32(os),
          mem(int64_t{41}, int64_t{3}, int64_t{0}),
          op(int64_t{90}),
          op(int64_t{113}),
          lget(ta),
          i32(ob),
          mem(int64_t{41}, int64_t{3}, int64_t{0}),
          op(int64_t{84}),
          op(int64_t{113}),
          op(int64_t{173}),
          end()
        );
      }
    }();
    return al_cons(xa_be_wasm_set(xa_air_v_dst_name(al_head(ds)), int64_t{126}, fx, a_res), al_tail(r0));
  } else {
    return nullptr;
  }
}

/// Push `(cons (fx+ d 1) elem)` onto `stk` for each element of a quoted list spine `xs`.
// local
[[nodiscard]] AlVal xa_be_wasm_q_need_list(auto xs, auto d, auto stk) {
  if (al_is_null(xs)) {
    return stk;
  } else {
    return xa_be_wasm_q_need_list(
      al_tail(xs),
      d,
      al_cons(al_cons(al_fx_add(d, int64_t{1}), al_head(xs)), stk)
    );
  }
}

/// Push `(cons k elem)` for each element of a quoted vector `xs` from slot `k` upward.
// local
[[nodiscard]] AlVal xa_be_wasm_q_need_vec(auto xs, auto k, auto stk) {
  if (al_is_null(xs)) {
    return stk;
  } else {
    return xa_be_wasm_q_need_vec(
      al_tail(xs),
      al_fx_add(k, int64_t{1}),
      al_cons(al_cons(k, al_head(xs)), stk)
    );
  }
}

/// Push `(visit (d+1) elem)` + `(vset d i)` tasks for an in-place O(1)-slot quoted vector (`rev-elems` is reversed).
[[nodiscard]] AlVal xa_be_wasm_q_vec_fill(auto rev_elems, auto d, auto i, auto rest) {
  if (al_is_null(rev_elems)) {
    return rest;
  } else {
    return xa_be_wasm_q_vec_fill(
      al_tail(rev_elems),
      d,
      al_fx_sub(i, int64_t{1}),
      al_cons(al_list(al_sym("visit"), al_fx_add(d, int64_t{1}), al_head(rev_elems)), al_cons(al_list(al_sym("vset"), d, i), rest))
    );
  }
}

/// Fail closed at compile time if `nslots` startup shadow slots exceed usable Wasm32 shadow-stack capacity.
[[nodiscard]] AlVal xa_be_wasm_q_check_cap(auto nslots, auto mc) {
  const auto need = al_fx_mul(int64_t{8}, al_fx_add(nslots, int64_t{2}));
  const auto avail = al_fx_sub(al_fx_sub(xa_be_wasm_shadow_hi(mc), xa_be_wasm_shadow_soft()), int64_t{16384});
  if (need > avail) {
    throw std::runtime_error(al_str(al_cat("unsupported on wasm32: quoted literal requires ", al_str(nslots), " startup shadow slots (exceeds shadow stack capacity)")));
  } else {
    return true;
  }
}

/// Tail-recursive worklist computing peak startup shadow-slot count needed by `xa-be-wasm-q-work`.
// local
[[nodiscard]] AlVal xa_be_wasm_q_need_loop(auto stk, auto mx) {
  if (al_is_null(stk)) {
    return mx;
  } else {
    const auto top = al_head(stk);
    const auto d = al_head(top);
    const auto qv = al_tail(top);
    const auto rem = al_tail(stk);
    const auto mx1 = al_if((al_fx_add(d, int64_t{1}) > mx), [&]() { return al_fx_add(d, int64_t{1}); }, [&]() { return mx; });
    if (al_is_pair(qv) && al_eq(al_head(qv), al_sym("__xa_vec_lit"))) {
      const auto n = xa_list_len(al_tail(qv));
      if (n >= int64_t{32}) {
        const auto mx2 = al_if((al_fx_add(d, int64_t{2}) > mx1), [&]() { return al_fx_add(d, int64_t{2}); }, [&]() { return mx1; });
        return xa_be_wasm_q_need_loop(xa_be_wasm_q_need_list(al_tail(qv), d, rem), mx2);
      } else {
        const auto need = al_fx_add(al_fx_add(d, n), int64_t{1});
        const auto mx2 = al_if((need > mx1), [&]() { return need; }, [&]() { return mx1; });
        return xa_be_wasm_q_need_loop(
          xa_be_wasm_q_need_vec(al_tail(qv), al_fx_add(d, int64_t{1}), rem),
          mx2
        );
      }
    } else if (al_is_pair(qv) && al_eq(al_head(qv), al_sym("__xa_map_lit"))) {
      return xa_be_wasm_q_need_loop(
        al_cons(al_cons(al_fx_add(d, int64_t{1}), al_tail(qv)), rem),
        mx1
      );
    } else if (al_is_pair(qv)) {
      const auto sp = xa_qpair_split(qv, nullptr);
      return xa_be_wasm_q_need_loop(
        al_cons(al_cons(d, al_tail(sp)), xa_be_wasm_q_need_list(al_head(sp), d, rem)),
        mx1
      );
    } else {
      return xa_be_wasm_q_need_loop(rem, mx1);
    }
  }
}

/// Compute exact startup shadow-slot count (minimum 16) needed across eager quotes `quos`.
[[nodiscard]] AlVal xa_be_wasm_q_need_slots(auto quos) {
  return xa_be_wasm_q_need_all(quos, int64_t{16});
}

/// Accumulate peak shadow-slot count across quote entries `quos` into `mx`.
// local
[[nodiscard]] AlVal xa_be_wasm_q_need_all(auto quos, auto mx) {
  if (al_is_null(quos)) {
    return mx;
  } else {
    return xa_be_wasm_q_need_all(
      al_tail(quos),
      xa_be_wasm_q_need_loop(al_list(al_cons(int64_t{0}, al_tail(al_head(quos)))), mx)
    );
  }
}

/// Intern a Wasm32 static-quote source label into `st`, returning `(u32-word . st2)` with `(idx << 3) | tag`.
/// `st` is `#(mod src-map src-rev nsrc wide-map wide-rev nwide f64-map f64-rev nf64 hc-fast hc-slow bytes-rev ncells)`.
// local
[[nodiscard]] AlVal xa_be_wasm_qs_src_word(auto lbl, auto tag, auto st) {
  const auto hit = al_get(al_at_c<1>(st), lbl);
  if (al_is_null(hit)) {
    const auto idx = al_at_c<3>(st);
    if (idx >= int64_t{536870912}) {
      throw std::runtime_error(al_str("xa-be-wasm-qs: source table exceeds 29-bit index limit"));
    } else {
      const auto st1 = al_put(al_put(al_put(st, int64_t{1}, al_put(al_at_c<1>(st), lbl, idx)), int64_t{2}, al_cons(lbl, al_at_c<2>(st))), int64_t{3}, al_fx_add(idx, int64_t{1}));
      return al_cons((al_shl(idx, int64_t{3}) | tag), st1);
    }
  } else {
    return al_cons((al_shl(hit, int64_t{3}) | tag), st);
  }
}

/// Intern a wide 61-bit fixnum into a deduplicated 8-byte data slot `xqw_<i>` for Wasm32 static quotes.
// local
[[nodiscard]] AlVal xa_be_wasm_qs_wide_word(auto x, auto st) {
  const auto hit = al_get(al_at_c<4>(st), x);
  if (!al_is_null(hit)) {
    return xa_be_wasm_qs_src_word(hit, int64_t{2}, st);
  } else {
    const auto wi = al_at_c<6>(st);
    const auto lbl = xa_obj_sym("xqw_", wi, al_at_c<0>(st));
    const auto st1 = al_put(al_put(al_put(st, int64_t{4}, al_put(al_at_c<4>(st), x, lbl)), int64_t{5}, al_cons(al_cons(lbl, (x * int64_t{8})), al_at_c<5>(st))), int64_t{6}, al_fx_add(wi, int64_t{1}));
    return xa_be_wasm_qs_src_word(lbl, int64_t{2}, st1);
  }
}

/// Intern a static boxed f64 `(4312, bits)` into `xbw_qsf64_<i>`, returning tag-5 source word `(word . st2)`.
// local
[[nodiscard]] AlVal xa_be_wasm_qs_f64_word(auto x, auto st) {
  const auto bits = xa_be_a64_f64_to_bits(x);
  const auto hit = al_get(al_at_c<7>(st), bits);
  if (!al_is_null(hit)) {
    return xa_be_wasm_qs_src_word(hit, int64_t{5}, st);
  } else {
    const auto fi = al_at_c<9>(st);
    const auto lbl = xa_obj_sym("xbw_qsf64_", fi, al_at_c<0>(st));
    const auto st1 = al_put(al_put(al_put(st, int64_t{7}, al_put(al_at_c<7>(st), bits, lbl)), int64_t{8}, al_cons(al_cons(lbl, bits), al_at_c<8>(st))), int64_t{9}, al_fx_add(fi, int64_t{1}));
    return xa_be_wasm_qs_src_word(lbl, int64_t{5}, st1);
  }
}

/// Encode one non-pair atom into a 32-bit Wasm32 DAG field word (`0..2^32-1`), returning `(word . st2)`.
// local
[[nodiscard]] AlVal xa_be_wasm_qs_enc_atom(auto x, auto st) {
  if (al_is_null(x)) {
    return al_cons(int64_t{7}, st);
  } else if (al_is_f64(x)) {
    return xa_be_wasm_qs_f64_word(x, st);
  } else if (al_is_int(x)) {
    if ((x >= int64_t{-268435456}) && (x <= int64_t{268435455})) {
      const auto w0 = al_fx_mul(x, int64_t{8});
      return al_cons(al_if((w0 < int64_t{0}), [&]() { return (w0 + int64_t{4294967296LL}); }, [&]() { return w0; }), st);
    } else if (al_truthy(xa_be_a64_fixnum_fits(x))) {
      return xa_be_wasm_qs_wide_word(x, st);
    } else {
      const auto pr = xa_cmod_intern_big(al_str(x), al_at_c<0>(st));
      return xa_be_wasm_qs_src_word(
        xa_obj_sym("xbig_", al_head(pr), al_tail(pr)),
        int64_t{2},
        al_put(st, int64_t{0}, al_tail(pr))
      );
    }
  } else if (al_is_str(x)) {
    if (al_len(x) == int64_t{0}) {
      return xa_be_wasm_qs_src_word("rt_val_empty_str", int64_t{2}, st);
    } else {
      const auto pr = xa_cmod_intern_str(x, al_at_c<0>(st));
      return xa_be_wasm_qs_src_word(
        xa_obj_sym("xstr_", al_head(pr), al_tail(pr)),
        int64_t{4},
        al_put(st, int64_t{0}, al_tail(pr))
      );
    }
  } else {
    const auto low = al_string_downcase(al_str(x));
    if (al_equal(low, "t")) {
      return xa_be_wasm_qs_src_word("rt_val_t", int64_t{2}, st);
    } else {
      const auto pr = xa_cmod_intern_sym(low, al_at_c<0>(st));
      return xa_be_wasm_qs_src_word(
        xa_obj_sym("xsym_", al_head(pr), al_tail(pr)),
        int64_t{2},
        al_put(st, int64_t{0}, al_tail(pr))
      );
    }
  }
}

/// Append packed 8-byte little-endian `[car-w LE32][cdr-w LE32]` onto reversed chunk list `acc`.
// local
[[nodiscard]] AlVal xa_be_wasm_qs_push_cell(auto car_w, auto cdr_w, auto acc) {
  if (cdr_w < int64_t{268435456}) {
    return al_cons(al_bytes_u64((car_w | al_shl(cdr_w, int64_t{32}))), acc);
  } else {
    return al_cons(al_bytes_u32(cdr_w), al_cons(al_bytes_u32(car_w), acc));
  }
}

/// Hash-cons one pair `(car-w, cdr-w)` into the Wasm32 global DAG in `st`, returning `(cell-field-word . st2)`.
// local
[[nodiscard]] AlVal xa_be_wasm_qs_intern_pair(auto car_w, auto cdr_w, auto st) {
  const auto fast_p = ((car_w < int64_t{1073741824}) && (cdr_w < int64_t{1073741824}));
  const auto k = al_if(al_truthy(fast_p), [&]() { return (al_shl(car_w, int64_t{30}) | cdr_w); }, [&]() { return ((car_w * int64_t{4294967296LL}) + cdr_w); });
  const auto slot = (al_truthy(fast_p) ? int64_t{10} : int64_t{11});
  const auto tbl = al_at(st, slot);
  const auto hit = al_get(tbl, k);
  if (!al_is_null(hit)) {
    return al_cons((al_shl(hit, int64_t{3}) | int64_t{1}), st);
  } else {
    const auto idx = al_at_c<13>(st);
    if (idx >= int64_t{536870912}) {
      throw std::runtime_error(al_str("xa-be-wasm-qs: static DAG exceeds 29-bit cell limit"));
    } else {
      const auto b1 = xa_be_wasm_qs_push_cell(car_w, cdr_w, al_at_c<12>(st));
      const auto st1 = al_put(al_put(al_put(st, slot, al_put(tbl, k, idx)), int64_t{12}, b1), int64_t{13}, al_fx_add(idx, int64_t{1}));
      return al_cons((al_shl(idx, int64_t{3}) | int64_t{1}), st1);
    }
  }
}

/// Bottom-up iterative postorder hash-consing of one static quote into the Wasm32 DAG; returns `(root-idx . st2)`.
// local
[[nodiscard]] AlVal xa_be_wasm_qs_hc_loop(auto stk, auto w_stk, auto st) {
  if (al_is_null(stk)) {
    return al_cons(al_shr(al_head(w_stk), int64_t{3}), st);
  } else {
    const auto top = al_head(stk);
    const auto rem = al_tail(stk);
    if (al_head(top) == int64_t{0}) {
      const auto x = al_tail(top);
      if (al_is_pair(x)) {
        return xa_be_wasm_qs_hc_loop(
          al_cons(al_cons(int64_t{0}, al_head(x)), al_cons(al_cons(int64_t{0}, al_tail(x)), al_cons(al_cons(int64_t{1}, nullptr), rem))),
          w_stk,
          st
        );
      } else {
        const auto r = xa_be_wasm_qs_enc_atom(x, st);
        return xa_be_wasm_qs_hc_loop(rem, al_cons(al_head(r), w_stk), al_tail(r));
      }
    } else {
      const auto cdr_w = al_head(w_stk);
      const auto car_w = al_head(al_tail(w_stk));
      const auto r = xa_be_wasm_qs_intern_pair(car_w, cdr_w, st);
      return xa_be_wasm_qs_hc_loop(rem, al_cons(al_head(r), al_tail(al_tail(w_stk))), al_tail(r));
    }
  }
}

/// Hash-cons every static quote of `sq` into one shared Wasm32 DAG; returns `(cons roots-fwd st)`.
// local
[[nodiscard]] AlVal xa_be_wasm_qs_images_loop(auto sq, auto roots_rev, auto st) {
  if (al_is_null(sq)) {
    return al_cons(al_reverse(roots_rev), st);
  } else {
    const auto ent = al_head(sq);
    const auto r = xa_be_wasm_qs_hc_loop(al_list(al_cons(int64_t{0}, al_tail(ent))), nullptr, st);
    return xa_be_wasm_qs_images_loop(
      al_tail(sq),
      al_cons(al_cons(al_head(ent), al_head(r)), roots_rev),
      al_tail(r)
    );
  }
}

/// Prepend wide-fixnum 8-byte slots onto reversed data accumulator `acc`.
// local
[[nodiscard]] AlVal xa_be_wasm_qs_wide_items(auto ws, auto acc) {
  if (al_is_null(ws)) {
    return acc;
  } else {
    const auto w = al_head(ws);
    return xa_be_wasm_qs_wide_items(
      al_tail(ws),
      al_cons(al_list(int64_t{48}, xa_qs_word_bytes(al_tail(w))), al_cons(al_list(int64_t{0}, al_head(w)), acc))
    );
  }
}

/// Prepend static boxed f64 `(4312, bits)` records onto reversed data accumulator `acc`.
// local
[[nodiscard]] AlVal xa_be_wasm_qs_f64_items(auto fs, auto acc) {
  if (al_is_null(fs)) {
    return acc;
  } else {
    const auto f = al_head(fs);
    return xa_be_wasm_qs_f64_items(
      al_tail(fs),
      al_cons(al_list(int64_t{46}, al_tail(f)), al_cons(al_list(int64_t{46}, int64_t{4312}), al_cons(al_list(int64_t{0}, al_head(f)), al_cons(al_list(int64_t{50}), acc))))
    );
  }
}

/// Prepend `(root-byte-off+1, &xq_<qid>)` quad pairs onto reversed data accumulator `acc`.
// local
[[nodiscard]] AlVal xa_be_wasm_qs_root_items(auto roots, auto mod, auto acc) {
  if (al_is_null(roots)) {
    return acc;
  } else {
    const auto r = al_head(roots);
    return xa_be_wasm_qs_root_items(
      al_tail(roots),
      mod,
      al_cons(al_list(int64_t{47}, xa_obj_sym("xq_", al_head(r), mod)), al_cons(al_list(int64_t{46}, al_fx_add(al_fx_mul(al_tail(r), int64_t{24}), int64_t{1})), acc))
    );
  }
}

/// Build Wasm32 static-quote DAG plan for live quotes `lquos`.
/// Returns `(list equos qs-bss-rev qs-data-rev ncells nroots mc2)` (`ncells = 0` when no quotes qualify).
[[nodiscard]] AlVal xa_be_wasm_qs_build(auto lquos, auto mc) {
  const auto sq = xa_qs_static_quos(lquos, nullptr);
  if (al_is_null(sq)) {
    return al_list(lquos, nullptr, nullptr, int64_t{0}, int64_t{0}, mc);
  } else {
    const auto sqm = xa_be_wasm_qs_qid_map(sq, AlMap{});
    const auto equos = xa_qs_eager_quos(lquos, sqm, nullptr);
    const auto st0 = std::vector<AlVal>{
      al_get(mc, "cmod"),
      AlMap{},
      nullptr,
      int64_t{0},
      AlMap{},
      nullptr,
      int64_t{0},
      AlMap{},
      nullptr,
      int64_t{0},
      AlMap{},
      AlMap{},
      nullptr,
      int64_t{0},
    };
    const auto res = xa_be_wasm_qs_images_loop(sq, nullptr, st0);
    const auto roots = al_head(res);
    const auto st = al_tail(res);
    const auto mod = al_at_c<0>(st);
    const auto ncells = al_at_c<13>(st);
    const auto nroots = xa_list_len(roots);
    const auto bss_bytes = (al_fx_add(al_fx_mul(ncells, int64_t{24}), int64_t{15}) & int64_t{-16});
    const auto packed = al_bytes_concat(al_reverse(al_at_c<12>(st)));
    const auto qbss = al_list(
      al_list(int64_t{49}, bss_bytes),
      al_list(int64_t{0}, "xa_qs_cells"),
      al_list(int64_t{51})
    );
    const auto qdata = [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = al_list(al_list(int64_t{50}));
      [[maybe_unused]] const auto _x_th_2 = xa_be_wasm_qs_wide_items(al_reverse(al_at_c<5>(st)), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_be_wasm_qs_f64_items(al_reverse(al_at_c<8>(st)), _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = al_cons(al_list(int64_t{50}), _x_th_3);
      [[maybe_unused]] const auto _x_th_5 = al_cons(al_list(int64_t{0}, "xa_qs_src"), _x_th_4);
      [[maybe_unused]] const auto _x_th_6 = xa_qs_src_items(al_reverse(al_at_c<2>(st)), _x_th_5);
      [[maybe_unused]] const auto _x_th_7 = al_cons(al_list(int64_t{0}, "xa_qs_roots"), _x_th_6);
      [[maybe_unused]] const auto _x_th_8 = xa_be_wasm_qs_root_items(roots, mod, _x_th_7);
      [[maybe_unused]] const auto _x_th_9 = al_cons(al_list(int64_t{0}, "xqp_all"), _x_th_8);
      return al_cons(al_list(int64_t{48}, packed), _x_th_9);
    }();
    return al_list(equos, qbss, qdata, ncells, nroots, al_put(mc, "cmod", mod));
  }
}

/// Build QID lookup map for static quote entries `sq`.
// local
[[nodiscard]] AlVal xa_be_wasm_qs_qid_map(auto sq, auto m) {
  if (al_is_null(sq)) {
    return m;
  } else {
    return xa_be_wasm_qs_qid_map(al_tail(sq), al_put(m, al_head(al_head(sq)), true));
  }
}

/// Emit one field decode of `rt_wasm_qs_unpack`: load u32 `[xqp+src-off]`, decode tag 1/2/4/5/0/7, store at `[dst+dst-off]`.
/// Params: 0=cells_p, 1=xqp_p, 2=ncells, 3=src_p, 4=roots_p, 5=nroots. Locals: 6=dst, 7=w, 8=tag, 9=k.
// local
[[nodiscard]] AlVal xa_be_wasm_qs_unpack_field(auto src_off, auto dst_off, auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_local_get(int64_t{6}, _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_local_get(int64_t{1}, _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_mem(int64_t{40}, int64_t{2}, src_off, _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = xa_obj_wasm_local_tee(int64_t{7}, _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = xa_obj_wasm_i32_const(int64_t{7}, _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = xa_obj_wasm_op(int64_t{113}, _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = xa_obj_wasm_local_tee(int64_t{8}, _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = xa_obj_wasm_i32_const(int64_t{1}, _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = xa_obj_wasm_op(int64_t{70}, _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = xa_obj_wasm_if(int64_t{126}, _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = xa_obj_wasm_local_get(int64_t{0}, _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = xa_obj_wasm_local_get(int64_t{7}, _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = xa_obj_wasm_i32_const(int64_t{3}, _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = xa_obj_wasm_op(int64_t{118}, _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = xa_obj_wasm_i32_const(int64_t{24}, _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = xa_obj_wasm_op(int64_t{108}, _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = xa_obj_wasm_op(int64_t{106}, _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = xa_obj_wasm_op(int64_t{173}, _x_th_18);
  [[maybe_unused]] const auto _x_th_20 = xa_obj_wasm_i64_const(int64_t{1}, _x_th_19);
  [[maybe_unused]] const auto _x_th_21 = xa_obj_wasm_op(int64_t{132}, _x_th_20);
  [[maybe_unused]] const auto _x_th_22 = xa_obj_wasm_else(_x_th_21);
  [[maybe_unused]] const auto _x_th_23 = xa_obj_wasm_local_get(int64_t{8}, _x_th_22);
  [[maybe_unused]] const auto _x_th_24 = xa_obj_wasm_i32_const(int64_t{2}, _x_th_23);
  [[maybe_unused]] const auto _x_th_25 = xa_obj_wasm_op(int64_t{70}, _x_th_24);
  [[maybe_unused]] const auto _x_th_26 = xa_obj_wasm_if(int64_t{126}, _x_th_25);
  [[maybe_unused]] const auto _x_th_27 = xa_obj_wasm_local_get(int64_t{3}, _x_th_26);
  [[maybe_unused]] const auto _x_th_28 = xa_obj_wasm_local_get(int64_t{7}, _x_th_27);
  [[maybe_unused]] const auto _x_th_29 = xa_obj_wasm_i32_const(int64_t{-8}, _x_th_28);
  [[maybe_unused]] const auto _x_th_30 = xa_obj_wasm_op(int64_t{113}, _x_th_29);
  [[maybe_unused]] const auto _x_th_31 = xa_obj_wasm_op(int64_t{106}, _x_th_30);
  [[maybe_unused]] const auto _x_th_32 = xa_obj_wasm_mem(int64_t{40}, int64_t{2}, int64_t{0}, _x_th_31);
  [[maybe_unused]] const auto _x_th_33 = xa_obj_wasm_mem(int64_t{41}, int64_t{3}, int64_t{0}, _x_th_32);
  [[maybe_unused]] const auto _x_th_34 = xa_obj_wasm_else(_x_th_33);
  [[maybe_unused]] const auto _x_th_35 = xa_obj_wasm_local_get(int64_t{8}, _x_th_34);
  [[maybe_unused]] const auto _x_th_36 = xa_obj_wasm_i32_const(int64_t{4}, _x_th_35);
  [[maybe_unused]] const auto _x_th_37 = xa_obj_wasm_op(int64_t{70}, _x_th_36);
  [[maybe_unused]] const auto _x_th_38 = xa_obj_wasm_if(int64_t{126}, _x_th_37);
  [[maybe_unused]] const auto _x_th_39 = xa_obj_wasm_local_get(int64_t{3}, _x_th_38);
  [[maybe_unused]] const auto _x_th_40 = xa_obj_wasm_local_get(int64_t{7}, _x_th_39);
  [[maybe_unused]] const auto _x_th_41 = xa_obj_wasm_i32_const(int64_t{-8}, _x_th_40);
  [[maybe_unused]] const auto _x_th_42 = xa_obj_wasm_op(int64_t{113}, _x_th_41);
  [[maybe_unused]] const auto _x_th_43 = xa_obj_wasm_op(int64_t{106}, _x_th_42);
  [[maybe_unused]] const auto _x_th_44 = xa_obj_wasm_mem(int64_t{40}, int64_t{2}, int64_t{0}, _x_th_43);
  [[maybe_unused]] const auto _x_th_45 = xa_obj_wasm_op(int64_t{173}, _x_th_44);
  [[maybe_unused]] const auto _x_th_46 = xa_obj_wasm_i64_const(int64_t{2}, _x_th_45);
  [[maybe_unused]] const auto _x_th_47 = xa_obj_wasm_op(int64_t{132}, _x_th_46);
  [[maybe_unused]] const auto _x_th_48 = xa_obj_wasm_else(_x_th_47);
  [[maybe_unused]] const auto _x_th_49 = xa_obj_wasm_local_get(int64_t{8}, _x_th_48);
  [[maybe_unused]] const auto _x_th_50 = xa_obj_wasm_i32_const(int64_t{5}, _x_th_49);
  [[maybe_unused]] const auto _x_th_51 = xa_obj_wasm_op(int64_t{70}, _x_th_50);
  [[maybe_unused]] const auto _x_th_52 = xa_obj_wasm_if(int64_t{126}, _x_th_51);
  [[maybe_unused]] const auto _x_th_53 = xa_obj_wasm_local_get(int64_t{3}, _x_th_52);
  [[maybe_unused]] const auto _x_th_54 = xa_obj_wasm_local_get(int64_t{7}, _x_th_53);
  [[maybe_unused]] const auto _x_th_55 = xa_obj_wasm_i32_const(int64_t{-8}, _x_th_54);
  [[maybe_unused]] const auto _x_th_56 = xa_obj_wasm_op(int64_t{113}, _x_th_55);
  [[maybe_unused]] const auto _x_th_57 = xa_obj_wasm_op(int64_t{106}, _x_th_56);
  [[maybe_unused]] const auto _x_th_58 = xa_obj_wasm_mem(int64_t{40}, int64_t{2}, int64_t{0}, _x_th_57);
  [[maybe_unused]] const auto _x_th_59 = xa_obj_wasm_op(int64_t{173}, _x_th_58);
  [[maybe_unused]] const auto _x_th_60 = xa_obj_wasm_i64_const(int64_t{5}, _x_th_59);
  [[maybe_unused]] const auto _x_th_61 = xa_obj_wasm_op(int64_t{132}, _x_th_60);
  [[maybe_unused]] const auto _x_th_62 = xa_obj_wasm_else(_x_th_61);
  [[maybe_unused]] const auto _x_th_63 = xa_obj_wasm_local_get(int64_t{7}, _x_th_62);
  [[maybe_unused]] const auto _x_th_64 = xa_obj_wasm_op(int64_t{172}, _x_th_63);
  [[maybe_unused]] const auto _x_th_65 = xa_obj_wasm_end(_x_th_64);
  [[maybe_unused]] const auto _x_th_66 = xa_obj_wasm_end(_x_th_65);
  [[maybe_unused]] const auto _x_th_67 = xa_obj_wasm_end(_x_th_66);
  [[maybe_unused]] const auto _x_th_68 = xa_obj_wasm_end(_x_th_67);
  return xa_obj_wasm_mem(int64_t{55}, int64_t{3}, dst_off, _x_th_68);
}

/// Wasm32 stub body of `rt_wasm_qs_unpack(cells_p, xqp_p, ncells, src_p, roots_p, nroots)` (zero GC/allocs).
[[nodiscard]] AlVal xa_be_wasm_qs_unpack_body() {
  const auto a0 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = nullptr;
    [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_local_get(int64_t{0}, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_local_set(int64_t{6}, _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_local_get(int64_t{2}, _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = xa_obj_wasm_local_set(int64_t{9}, _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = xa_obj_wasm_block(int64_t{64}, _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = xa_obj_wasm_loop(int64_t{64}, _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = xa_obj_wasm_local_get(int64_t{9}, _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = xa_obj_wasm_op(int64_t{69}, _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = xa_obj_wasm_br_if(int64_t{1}, _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = xa_obj_wasm_local_get(int64_t{6}, _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = xa_obj_wasm_i64_const(int64_t{6152}, _x_th_11);
    return xa_obj_wasm_mem(int64_t{55}, int64_t{3}, int64_t{0}, _x_th_12);
  }();
  const auto a1 = xa_be_wasm_qs_unpack_field(
    int64_t{4},
    int64_t{16},
    xa_be_wasm_qs_unpack_field(int64_t{0}, int64_t{8}, a0)
  );
  const auto a2 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = a1;
    [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_local_get(int64_t{1}, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_i32_const(int64_t{8}, _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_op(int64_t{106}, _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = xa_obj_wasm_local_set(int64_t{1}, _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = xa_obj_wasm_local_get(int64_t{6}, _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = xa_obj_wasm_i32_const(int64_t{24}, _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = xa_obj_wasm_op(int64_t{106}, _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = xa_obj_wasm_local_set(int64_t{6}, _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = xa_obj_wasm_local_get(int64_t{9}, _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = xa_obj_wasm_i32_const(int64_t{1}, _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = xa_obj_wasm_op(int64_t{107}, _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = xa_obj_wasm_local_set(int64_t{9}, _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = xa_obj_wasm_br(int64_t{0}, _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = xa_obj_wasm_end(_x_th_14);
    [[maybe_unused]] const auto _x_th_16 = xa_obj_wasm_end(_x_th_15);
    [[maybe_unused]] const auto _x_th_17 = xa_obj_wasm_local_get(int64_t{5}, _x_th_16);
    [[maybe_unused]] const auto _x_th_18 = xa_obj_wasm_local_set(int64_t{9}, _x_th_17);
    [[maybe_unused]] const auto _x_th_19 = xa_obj_wasm_block(int64_t{64}, _x_th_18);
    [[maybe_unused]] const auto _x_th_20 = xa_obj_wasm_loop(int64_t{64}, _x_th_19);
    [[maybe_unused]] const auto _x_th_21 = xa_obj_wasm_local_get(int64_t{9}, _x_th_20);
    [[maybe_unused]] const auto _x_th_22 = xa_obj_wasm_op(int64_t{69}, _x_th_21);
    [[maybe_unused]] const auto _x_th_23 = xa_obj_wasm_br_if(int64_t{1}, _x_th_22);
    [[maybe_unused]] const auto _x_th_24 = xa_obj_wasm_local_get(int64_t{4}, _x_th_23);
    [[maybe_unused]] const auto _x_th_25 = xa_obj_wasm_mem(int64_t{40}, int64_t{2}, int64_t{8}, _x_th_24);
    [[maybe_unused]] const auto _x_th_26 = xa_obj_wasm_local_get(int64_t{0}, _x_th_25);
    [[maybe_unused]] const auto _x_th_27 = xa_obj_wasm_local_get(int64_t{4}, _x_th_26);
    [[maybe_unused]] const auto _x_th_28 = xa_obj_wasm_mem(int64_t{40}, int64_t{2}, int64_t{0}, _x_th_27);
    [[maybe_unused]] const auto _x_th_29 = xa_obj_wasm_op(int64_t{106}, _x_th_28);
    [[maybe_unused]] const auto _x_th_30 = xa_obj_wasm_op(int64_t{173}, _x_th_29);
    [[maybe_unused]] const auto _x_th_31 = xa_obj_wasm_mem(int64_t{55}, int64_t{3}, int64_t{0}, _x_th_30);
    [[maybe_unused]] const auto _x_th_32 = xa_obj_wasm_local_get(int64_t{4}, _x_th_31);
    [[maybe_unused]] const auto _x_th_33 = xa_obj_wasm_i32_const(int64_t{16}, _x_th_32);
    [[maybe_unused]] const auto _x_th_34 = xa_obj_wasm_op(int64_t{106}, _x_th_33);
    [[maybe_unused]] const auto _x_th_35 = xa_obj_wasm_local_set(int64_t{4}, _x_th_34);
    [[maybe_unused]] const auto _x_th_36 = xa_obj_wasm_local_get(int64_t{9}, _x_th_35);
    [[maybe_unused]] const auto _x_th_37 = xa_obj_wasm_i32_const(int64_t{1}, _x_th_36);
    [[maybe_unused]] const auto _x_th_38 = xa_obj_wasm_op(int64_t{107}, _x_th_37);
    [[maybe_unused]] const auto _x_th_39 = xa_obj_wasm_local_set(int64_t{9}, _x_th_38);
    [[maybe_unused]] const auto _x_th_40 = xa_obj_wasm_br(int64_t{0}, _x_th_39);
    [[maybe_unused]] const auto _x_th_41 = xa_obj_wasm_end(_x_th_40);
    return xa_obj_wasm_end(_x_th_41);
  }();
  return al_list(al_list(int64_t{127}, int64_t{127}, int64_t{127}, int64_t{127}), a2);
}

/// Intern string `s` into `.debug_str` state `(list tbl parts-rev pos)`, returning `(cons off st2)`.
// local
[[nodiscard]] AlVal xa_be_wasm_dw_str(auto s, auto st) {
  const auto hit = al_get(al_nth(int64_t{0}, st), s);
  if (!al_is_null(hit)) {
    return al_cons(hit, st);
  } else {
    const auto pos = al_nth(int64_t{2}, st);
    const auto cs = xa_dw_cstr(s);
    const auto st1 = al_list(
      al_put(al_nth(int64_t{0}, st), s, pos),
      al_cons(cs, al_nth(int64_t{1}, st)),
      al_fx_add(pos, al_len(cs))
    );
    return al_cons(pos, st1);
  }
}

/// Map surviving pre-shake user function indices `[i, end)` through `remap` into a post-shake membership set.
// local
[[nodiscard]] AlVal xa_be_wasm_dw_user_set(auto i, auto end, auto remap, auto m) {
  if (i >= end) {
    return m;
  } else {
    const auto ni = al_get(remap, i);
    return xa_be_wasm_dw_user_set(
      al_fx_add(i, int64_t{1}),
      end,
      remap,
      al_if(al_is_null(ni), [&]() { return m; }, [&]() { return al_put(m, ni, true); })
    );
  }
}

/// Look up `(file . line)` for Wasm debug function name `nm` in source scan `lmap`, returning `nil` if unresolved.
// local
[[nodiscard]] AlVal xa_be_wasm_dw_fl(auto nm, auto lmap) {
  const auto k = xa_dw_line_key(nm);
  const auto h = al_get(lmap, nm);
  if (al_is_null(h)) {
    return al_get(lmap, k);
  } else {
    return h;
  }
}

/// Build DWARF subprogram records `(list name file line low-pc size stmts)` strictly for resolved user functions.
// local
[[nodiscard]] AlVal xa_be_wasm_dw_subs(auto spans, auto names, auto drows, auto user_set, auto lmap, auto idx, auto acc) {
  if (al_is_null(spans)) {
    return al_reverse(acc);
  } else {
    const auto sp = al_head(spans);
    const auto low = al_head(sp);
    const auto sz = al_tail(sp);
    const auto nm = al_if(al_is_pair(names), [&]() { return al_head(names); }, [&]() { return nullptr; });
    const auto stmts = al_if(al_is_pair(drows), [&]() { return al_head(drows); }, [&]() { return nullptr; });
    const auto fl = al_if(((!(al_is_null(al_get(user_set, idx)))) && al_is_str(nm) && (sz > int64_t{0})), [&]() { return xa_be_wasm_dw_fl(nm, lmap); }, [&]() { return nullptr; });
    return xa_be_wasm_dw_subs(
      al_tail(spans),
      al_if(al_is_pair(names), [&]() { return al_tail(names); }, [&]() { return nullptr; }),
      al_if(al_is_pair(drows), [&]() { return al_tail(drows); }, [&]() { return nullptr; }),
      user_set,
      lmap,
      al_fx_add(idx, int64_t{1}),
      al_if(al_is_null(fl), [&]() { return acc; }, [&]() { return al_cons(al_list(nm, al_head(fl), al_tail(fl), low, sz, stmts), acc); })
    );
  }
}

/// Compute `(cons min-low max-end)` across subprogram records `subs`.
// local
[[nodiscard]] AlVal xa_be_wasm_dw_bounds(auto subs, auto lo, auto hi) {
  if (al_is_null(subs)) {
    return al_cons(lo, hi);
  } else {
    const auto s = al_head(subs);
    const auto a = al_nth(int64_t{3}, s);
    const auto b = al_fx_add(a, al_nth(int64_t{4}, s));
    return xa_be_wasm_dw_bounds(
      al_tail(subs),
      al_if((a < lo), [&]() { return a; }, [&]() { return lo; }),
      al_if((b > hi), [&]() { return b; }, [&]() { return hi; })
    );
  }
}

/// Standard DWARF v4 `.debug_abbrev` for WebAssembly (`DW_TAG_compile_unit` + `DW_TAG_subprogram`, 32-bit PCs).
// local
[[nodiscard]] AlVal xa_be_wasm_dw_abbrev() {
  return xa_dw_join(
    al_list(
      xa_dw_u8(int64_t{1}),
      xa_dw_u8(int64_t{17}),
      xa_dw_u8(int64_t{1}),
      xa_dw_u8(int64_t{37}),
      xa_dw_u8(int64_t{14}),
      xa_dw_u8(int64_t{19}),
      xa_dw_u8(int64_t{5}),
      xa_dw_u8(int64_t{3}),
      xa_dw_u8(int64_t{14}),
      xa_dw_u8(int64_t{27}),
      xa_dw_u8(int64_t{14}),
      xa_dw_u8(int64_t{16}),
      xa_dw_u8(int64_t{23}),
      xa_dw_u8(int64_t{17}),
      xa_dw_u8(int64_t{1}),
      xa_dw_u8(int64_t{18}),
      xa_dw_u8(int64_t{6}),
      xa_dw_u8(int64_t{0}),
      xa_dw_u8(int64_t{0}),
      xa_dw_u8(int64_t{2}),
      xa_dw_u8(int64_t{46}),
      xa_dw_u8(int64_t{0}),
      xa_dw_u8(int64_t{3}),
      xa_dw_u8(int64_t{14}),
      xa_dw_u8(int64_t{58}),
      xa_dw_u8(int64_t{6}),
      xa_dw_u8(int64_t{59}),
      xa_dw_u8(int64_t{6}),
      xa_dw_u8(int64_t{17}),
      xa_dw_u8(int64_t{1}),
      xa_dw_u8(int64_t{18}),
      xa_dw_u8(int64_t{6}),
      xa_dw_u8(int64_t{0}),
      xa_dw_u8(int64_t{0}),
      xa_dw_u8(int64_t{0})
    )
  );
}

/// Encode all `DW_TAG_subprogram` DIEs into reversed byte-string chunks, updating `.debug_str` state `st`.
// local
[[nodiscard]] AlVal xa_be_wasm_dw_sub_dies(auto subs, auto st, auto acc) {
  if (al_is_null(subs)) {
    return al_cons(al_reverse(acc), st);
  } else {
    const auto s = al_head(subs);
    const auto sr = xa_be_wasm_dw_str(al_nth(int64_t{0}, s), st);
    const auto die = xa_dw_join(
      al_list(
        xa_dw_u8(int64_t{2}),
        xa_dw_u32(al_head(sr)),
        xa_dw_u32(al_nth(int64_t{1}, s)),
        xa_dw_u32(al_nth(int64_t{2}, s)),
        xa_dw_u32(al_nth(int64_t{3}, s)),
        xa_dw_u32(al_nth(int64_t{4}, s))
      )
    );
    return xa_be_wasm_dw_sub_dies(al_tail(subs), al_tail(sr), al_cons(die, acc));
  }
}

/// Emit statement-level line-program opcodes for one subprogram's exact `(rel-off . src)` list.
// local
[[nodiscard]] AlVal xa_be_wasm_dw_line_stmts(auto stmts, auto sz, auto cur_rel, auto cur_file, auto cur_line, auto acc) {
  if (al_is_null(stmts)) {
    return al_cons(cur_rel, acc);
  } else {
    const auto r = al_head(stmts);
    const auto ro = al_head(r);
    const auto src = al_tail(r);
    const auto f = xa_dws_src_file(src);
    const auto l = xa_dws_src_line(src);
    if ((ro <= cur_rel) ||
      (ro >= sz) ||
      (f <= int64_t{0}) ||
      (l <= int64_t{0}) ||
      ((f == cur_file) && (l == cur_line))) {
      return xa_be_wasm_dw_line_stmts(al_tail(stmts), sz, cur_rel, cur_file, cur_line, acc);
    } else {
      const auto a1 = al_if((f == cur_file), [&]() { return acc; }, [&]() { return al_cons(xa_dw_uleb(f), al_cons(xa_dw_u8(int64_t{4}), acc)); });
      const auto a2 = al_if((l == cur_line), [&]() { return a1; }, [&]() { return al_cons(xa_dw_sleb(al_fx_sub(l, cur_line)), al_cons(xa_dw_u8(int64_t{3}), a1)); });
      const auto a3 = al_cons(xa_dw_u8(int64_t{1}), al_cons(xa_dw_uleb(al_fx_sub(ro, cur_rel)), al_cons(xa_dw_u8(int64_t{2}), a2)));
      return xa_be_wasm_dw_line_stmts(al_tail(stmts), sz, ro, f, l, a3);
    }
  }
}

/// Emit `.debug_line` sequences for all subprograms `subs` (`addr_size = 4`, Code-section-relative PCs).
// local
[[nodiscard]] AlVal xa_be_wasm_dw_line_seqs(auto subs, auto acc) {
  if (al_is_null(subs)) {
    return xa_dw_join(al_reverse(acc));
  } else {
    const auto s = al_head(subs);
    const auto f = al_nth(int64_t{1}, s);
    const auto l = al_nth(int64_t{2}, s);
    const auto low = al_nth(int64_t{3}, s);
    const auto sz = al_nth(int64_t{4}, s);
    const auto stmts = al_nth(int64_t{5}, s);
    const auto a0 = al_cons(xa_dw_u8(int64_t{1}), al_cons(xa_dw_sleb(al_fx_sub(l, int64_t{1})), al_cons(xa_dw_u8(int64_t{3}), al_cons(xa_dw_uleb(f), al_cons(xa_dw_u8(int64_t{4}), al_cons(xa_dw_u32(low), al_cons(xa_dw_u8(int64_t{2}), al_cons(xa_dw_u8(int64_t{5}), al_cons(xa_dw_u8(int64_t{0}), acc)))))))));
    const auto sr = xa_be_wasm_dw_line_stmts(stmts, sz, int64_t{0}, f, l, a0);
    const auto a1 = al_cons(xa_dw_u8(int64_t{1}), al_cons(xa_dw_u8(int64_t{1}), al_cons(xa_dw_u8(int64_t{0}), al_cons(xa_dw_uleb(al_fx_sub(sz, al_head(sr))), al_cons(xa_dw_u8(int64_t{2}), al_tail(sr))))));
    return xa_be_wasm_dw_line_seqs(al_tail(subs), a1);
  }
}

/// Build DWARF v4 `.debug_line` payload for `subs` and source file list `usrcs`.
// local
[[nodiscard]] AlVal xa_be_wasm_dw_line(auto subs, auto usrcs) {
  const auto files = al_if(al_is_null(usrcs), [&]() { return al_list("<alien>"); }, [&]() { return usrcs; });
  const auto pro = xa_dw_join(
    al_list(
      xa_dw_u8(int64_t{1}),
      xa_dw_u8(int64_t{1}),
      xa_dw_u8(int64_t{1}),
      xa_dw_u8(int64_t{251}),
      xa_dw_u8(int64_t{14}),
      xa_dw_u8(int64_t{13}),
      xa_dw_u8(int64_t{0}),
      xa_dw_u8(int64_t{1}),
      xa_dw_u8(int64_t{1}),
      xa_dw_u8(int64_t{1}),
      xa_dw_u8(int64_t{1}),
      xa_dw_u8(int64_t{0}),
      xa_dw_u8(int64_t{0}),
      xa_dw_u8(int64_t{0}),
      xa_dw_u8(int64_t{1}),
      xa_dw_u8(int64_t{0}),
      xa_dw_u8(int64_t{0}),
      xa_dw_u8(int64_t{1}),
      xa_dw_u8(int64_t{0}),
      xa_dw_line_files(files, nullptr)
    )
  );
  const auto prog = xa_be_wasm_dw_line_seqs(subs, nullptr);
  const auto ulen = al_fx_add(al_fx_add(int64_t{6}, al_len(pro)), al_len(prog));
  return xa_dw_join(al_list(xa_dw_u32(ulen), xa_dw_u16(int64_t{4}), xa_dw_u32(al_len(pro)), pro, prog));
}

/// Build WebAssembly DWARF v4 custom sections (`.debug_abbrev`, `.debug_info`, `.debug_line`, `.debug_str`)
/// when `-g` (`dbg`) is active; returns `nil` (zero bytes) when `dbg` is `nil`.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xa_be_wasm_dwarf_customs(auto funcs, auto all_names, auto dbg_rows, auto nimp, auto u_start, auto u_end, auto remap, auto dbg) {
  if (al_is_null(dbg)) {
    return nullptr;
  } else {
    const auto disp = xa_dw_display(dbg);
    const auto cdir = al_at_c<0>(disp);
    const auto usrcs = al_at_c<1>(disp);
    const auto scan = xa_dw_scan_sources(al_nth(int64_t{1}, dbg));
    const auto lmap = al_at_c<0>(scan);
    const auto spans = xa_obj_wasm_code_spans(funcs);
    const auto kept = xa_be_wasm_keep_names(all_names, int64_t{0}, remap, nullptr);
    const auto fnames = xa_be_wasm_drop_n(kept, nimp);
    const auto uset = xa_be_wasm_dw_user_set(u_start, u_end, remap, AlMap{});
    const auto subs = xa_be_wasm_dw_subs(spans, fnames, dbg_rows, uset, lmap, nimp, nullptr);
    const auto bnds = al_if(al_is_null(subs), [&]() { return al_cons(int64_t{0}, int64_t{0}); }, [&]() { return xa_be_wasm_dw_bounds(subs, al_nth(int64_t{3}, al_head(subs)), int64_t{0}); });
    const auto cu_lo = al_head(bnds);
    const auto cu_sz = al_fx_sub(al_tail(bnds), cu_lo);
    const auto st0 = al_list(al_put(AlMap{}, "", int64_t{0}), al_list(xa_dw_u8(int64_t{0})), int64_t{1});
    const auto p0 = xa_be_wasm_dw_str(xa_dw_producer(), st0);
    const auto p1 = xa_be_wasm_dw_str(
      al_if(al_is_pair(usrcs), [&]() { return al_head(usrcs); }, [&]() { return "<alien>"; }),
      al_tail(p0)
    );
    const auto p2 = xa_be_wasm_dw_str(cdir, al_tail(p1));
    const auto sd = xa_be_wasm_dw_sub_dies(subs, al_tail(p2), nullptr);
    const auto cu_die = xa_dw_join(
      al_list(
        xa_dw_u8(int64_t{1}),
        xa_dw_u32(al_head(p0)),
        xa_dw_u16(xa_dw_lang()),
        xa_dw_u32(al_head(p1)),
        xa_dw_u32(al_head(p2)),
        xa_dw_u32(int64_t{0}),
        xa_dw_u32(cu_lo),
        xa_dw_u32(cu_sz)
      )
    );
    const auto body = xa_dw_join(al_cons(cu_die, xa_append_fast(al_head(sd), al_list(xa_dw_u8(int64_t{0})))));
    const auto info = xa_dw_join(
      al_list(
        xa_dw_u32(al_fx_add(int64_t{7}, al_len(body))),
        xa_dw_u16(int64_t{4}),
        xa_dw_u32(int64_t{0}),
        xa_dw_u8(int64_t{4}),
        body
      )
    );
    const auto abbrev = xa_be_wasm_dw_abbrev();
    const auto line = xa_be_wasm_dw_line(subs, usrcs);
    const auto dstr = xa_dw_join(al_reverse(al_nth(int64_t{1}, al_tail(sd))));
    return al_list(
      al_list(".debug_abbrev", abbrev),
      al_list(".debug_info", info),
      al_list(".debug_line", line),
      al_list(".debug_str", dstr)
    );
  }
}

/// AIR fixture testing indexed `mchk-skip` firing on same-width RMW and NOT firing on mixed-width accesses.
// local
[[nodiscard]] AlVal xa_be_wasm_p4_mchk_fixture() {
  return sexp(
    al_sym("air-module"),
    al_sym("wasmp4mchk"),
    sexp(
      al_sym("func"),
      al_sym("rmw_same"),
      sexp(sexp(al_sym("p"), al_sym("ptr")), sexp(al_sym("i"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(
        al_sym("attrs"),
        sexp(al_sym("effects"), al_sym("read"), al_sym("write"), al_sym("trap")),
        sexp(al_sym("caps"))
      ),
      sexp(
        al_sym("block"),
        al_sym("entry"),
        sexp(sexp(al_sym("p"), al_sym("ptr")), sexp(al_sym("i"), al_sym("i64"))),
        sexp(
          al_sym("="),
          sexp(al_sym("x"), al_sym("i64")),
          sexp(
            al_sym("l.loadx"),
            sexp(al_sym("type"), al_sym("i64")),
            al_sym("p"),
            al_sym("i"),
            sexp(al_sym("i"), int64_t{8}),
            sexp(al_sym("i"), int64_t{16})
          )
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("y"), al_sym("i64")),
          sexp(al_sym("l.add"), al_sym("x"), sexp(al_sym("i"), int64_t{1}))
        ),
        sexp(
          al_sym("l.storex"),
          sexp(al_sym("type"), al_sym("i64")),
          al_sym("p"),
          al_sym("i"),
          sexp(al_sym("i"), int64_t{8}),
          sexp(al_sym("i"), int64_t{16}),
          al_sym("y")
        ),
        sexp(al_sym("ret"), al_sym("y"))
      )
    ),
    sexp(
      al_sym("func"),
      al_sym("rmw_diff"),
      sexp(
        sexp(al_sym("p"), al_sym("ptr")),
        sexp(al_sym("i"), al_sym("i64")),
        sexp(al_sym("j"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(
        al_sym("attrs"),
        sexp(al_sym("effects"), al_sym("read"), al_sym("write"), al_sym("trap")),
        sexp(al_sym("caps"))
      ),
      sexp(
        al_sym("block"),
        al_sym("entry"),
        sexp(
          sexp(al_sym("p"), al_sym("ptr")),
          sexp(al_sym("i"), al_sym("i64")),
          sexp(al_sym("j"), al_sym("i64"))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("x"), al_sym("i64")),
          sexp(
            al_sym("l.loadx"),
            sexp(al_sym("type"), al_sym("i64")),
            al_sym("p"),
            al_sym("i"),
            sexp(al_sym("i"), int64_t{8}),
            sexp(al_sym("i"), int64_t{16})
          )
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("y"), al_sym("i64")),
          sexp(al_sym("l.add"), al_sym("x"), sexp(al_sym("i"), int64_t{1}))
        ),
        sexp(
          al_sym("l.storex"),
          sexp(al_sym("type"), al_sym("i64")),
          al_sym("p"),
          al_sym("j"),
          sexp(al_sym("i"), int64_t{8}),
          sexp(al_sym("i"), int64_t{16}),
          al_sym("y")
        ),
        sexp(al_sym("ret"), al_sym("y"))
      )
    ),
    sexp(
      al_sym("func"),
      al_sym("mix_idx"),
      sexp(sexp(al_sym("p"), al_sym("ptr")), sexp(al_sym("i"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(
        al_sym("attrs"),
        sexp(al_sym("effects"), al_sym("read"), al_sym("write"), al_sym("trap")),
        sexp(al_sym("caps"))
      ),
      sexp(
        al_sym("block"),
        al_sym("entry"),
        sexp(sexp(al_sym("p"), al_sym("ptr")), sexp(al_sym("i"), al_sym("i64"))),
        sexp(
          al_sym("="),
          sexp(al_sym("b"), al_sym("i8")),
          sexp(
            al_sym("l.loadx"),
            sexp(al_sym("type"), al_sym("i8")),
            al_sym("p"),
            al_sym("i"),
            sexp(al_sym("i"), int64_t{1}),
            sexp(al_sym("i"), int64_t{16})
          )
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("x"), al_sym("i64")),
          sexp(al_sym("l.zext"), sexp(al_sym("type"), al_sym("i64")), al_sym("b"))
        ),
        sexp(
          al_sym("l.storex"),
          sexp(al_sym("type"), al_sym("i64")),
          al_sym("p"),
          al_sym("i"),
          sexp(al_sym("i"), int64_t{1}),
          sexp(al_sym("i"), int64_t{16}),
          al_sym("x")
        ),
        sexp(al_sym("ret"), al_sym("x"))
      )
    ),
    sexp(
      al_sym("func"),
      al_sym("mix_fix"),
      sexp(sexp(al_sym("p"), al_sym("ptr"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(
        al_sym("attrs"),
        sexp(al_sym("effects"), al_sym("read"), al_sym("write"), al_sym("trap")),
        sexp(al_sym("caps"))
      ),
      sexp(
        al_sym("block"),
        al_sym("entry"),
        sexp(sexp(al_sym("p"), al_sym("ptr"))),
        sexp(
          al_sym("="),
          sexp(al_sym("b"), al_sym("i8")),
          sexp(
            al_sym("l.load"),
            sexp(al_sym("type"), al_sym("i8")),
            al_sym("p"),
            sexp(al_sym("i"), int64_t{16})
          )
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("x"), al_sym("i64")),
          sexp(al_sym("l.zext"), sexp(al_sym("type"), al_sym("i64")), al_sym("b"))
        ),
        sexp(
          al_sym("l.store"),
          sexp(al_sym("type"), al_sym("i64")),
          al_sym("p"),
          sexp(al_sym("i"), int64_t{16}),
          al_sym("x")
        ),
        sexp(al_sym("ret"), al_sym("x"))
      )
    )
  );
}

/// Count `mchk-skip` entries for AIR function `fn`.
// local
[[nodiscard]] AlVal xa_be_wasm_p4_skip_cnt(auto fn) {
  const auto mc = al_put(AlMap{}, "nogc", AlMap{});
  const auto fx = xa_be_wasm_mk_fx(fn, nullptr, nullptr, nullptr, mc);
  const auto sk = al_get(fx, "mchk-skip");
  if (al_is_null(sk)) {
    return int64_t{0};
  } else {
    return al_len(sk);
  }
}

/// CLI self-test (`alien-compiler --call xa-be-wasm-p4-selftest-cli`) verifying indexed check skip, mixed-width guard,
/// and compile-time shadow-stack capacity fail-closed check under `--wasm-compact` and default builds.
// effects: (!io !try)
[[nodiscard]] AlVal xa_be_wasm_p4_selftest_cli() {
  const auto parsed = xa_air_parse_mod(xa_be_wasm_p4_mchk_fixture());
  const auto m = [&]() -> AlVal {
    if (al_truthy(xa_air_err_p(parsed))) {
      throw std::runtime_error(al_str(al_tail(parsed)));
    } else {
      return al_tail(parsed);
    }
  }();
  const auto chk = xa_air_verify_mod_opts(m, true);
  const auto fs = [&]() -> AlVal {
    if (al_truthy(al_head(chk))) {
      return xa_air_mod_funcs(m);
    } else {
      throw std::runtime_error(al_str(xa_air_drv_join_errs(al_nth(int64_t{1}, chk), "")));
    }
  }();
  const auto c_same = xa_be_wasm_p4_skip_cnt(al_nth(int64_t{0}, fs));
  const auto c_diff = xa_be_wasm_p4_skip_cnt(al_nth(int64_t{1}, fs));
  const auto c_mixi = xa_be_wasm_p4_skip_cnt(al_nth(int64_t{2}, fs));
  const auto c_mixf = xa_be_wasm_p4_skip_cnt(al_nth(int64_t{3}, fs));
  const auto mc_cmp = al_put(AlMap{}, "wo", al_put(AlMap{}, "compact", true));
  const auto mc_def = al_put(AlMap{}, "wo", AlMap{});
  [[maybe_unused]] const auto _1 = [&]() -> AlVal {
    if ((c_same == int64_t{1}) &&
      (c_diff == int64_t{0}) &&
      (c_mixi == int64_t{0}) &&
      (c_mixf == int64_t{0})) {
      return true;
    } else {
      throw std::runtime_error(al_str(al_cat("p4 mchk-skip mismatch: ", al_format_sexp(al_list(c_same, c_diff, c_mixi, c_mixf)))));
    }
  }();
  [[maybe_unused]] const auto _2 = xa_be_wasm_q_check_cap(int64_t{16}, mc_cmp);
  [[maybe_unused]] const auto _3 = xa_be_wasm_q_check_cap(int64_t{20000}, mc_def);
  const auto r_cmp = al_try([=]() -> AlVal {
    return xa_be_wasm_q_check_cap(int64_t{20000}, mc_cmp);
  });
  const auto r_def = al_try([=]() -> AlVal {
    return xa_be_wasm_q_check_cap(int64_t{150000}, mc_def);
  });
  if (al_eq(al_at_c<0>(r_cmp), al_sym("err")) && al_eq(al_at_c<0>(r_def), al_sym("err"))) {
    (void)(al_print("[PASS] wasm p4 mchk-skip + mixed-width + shadow-cap self-test"));
    return int64_t{0};
  } else {
    throw std::runtime_error(al_str(al_cat("p4 shadow-cap guard did not fail closed: ", al_format_sexp(al_list(r_cmp, r_def)))));
  }
}

/// Verify a 0-param non-handler 1-inst compare-and-branch block `(= (c b1) (op (var lhs) (imm-i imm))) ; (br c ok err)`.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_adt_cmp_br_p(auto blk, auto op, auto lhs, auto imm, auto ok, auto err, auto uc) {
  if (al_is_null(blk) ||
    al_is_pair(xa_air_blk_params(blk)) ||
    al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")) ||
    (!(xa_air_v_ninsts(xa_air_blk_insts(blk)) == int64_t{1}))) {
    return nullptr;
  } else {
    const auto i0 = xa_air_v_inst_at(xa_air_blk_insts(blk), int64_t{0});
    const auto c = xa_be_wasm_gd_dst(i0);
    const auto a0 = xa_air_inst_args(i0);
    const auto tm = xa_air_blk_term(blk);
    const auto ta = al_if(((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "br")), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
    return al_and(
      c,
      [&]() -> AlVal {
        return (al_equal(al_get(uc, c), int64_t{1}) &&
          al_equal(al_str(xa_air_inst_op(i0)), op) &&
          (xa_list_len(a0) == int64_t{2}) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a0)), al_sym("var")) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a0)), lhs) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a0)), al_sym("imm-i")) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a0)), imm) &&
          (xa_list_len(ta) == int64_t{3}) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, ta)), al_sym("var")) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, ta)), c) &&
          al_equal(al_nth(int64_t{1}, al_nth(int64_t{1}, ta)), ok) &&
          al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, ta))) &&
          al_equal(al_nth(int64_t{1}, al_nth(int64_t{2}, ta)), err) &&
          al_is_null(al_nth(int64_t{2}, al_nth(int64_t{2}, ta))));
      }
    );
  }
}

/// Verify a 0-param non-handler 3-inst BigInt compare block (`call.rt rnm a0 a1; l.val.bits; l.ne 7; br ok err`).
// local
[[nodiscard]] AlVal xa_be_wasm_gd_adt_rt_br_p(auto blk, auto rnm, auto a0, auto a1, auto ok, auto err, auto uc) {
  if (al_is_null(blk) ||
    al_is_pair(xa_air_blk_params(blk)) ||
    al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")) ||
    (!(xa_air_v_ninsts(xa_air_blk_insts(blk)) == int64_t{3}))) {
    return nullptr;
  } else {
    const auto is = xa_air_blk_insts(blk);
    const auto i0 = xa_air_v_inst_at(is, int64_t{0});
    const auto i1 = xa_air_v_inst_at(is, int64_t{1});
    const auto i2 = xa_air_v_inst_at(is, int64_t{2});
    const auto r = xa_be_wasm_gd_dst(i0);
    const auto w = xa_be_wasm_gd_dst(i1);
    const auto c = xa_be_wasm_gd_dst(i2);
    const auto g0 = xa_air_inst_args(i0);
    const auto g1 = xa_air_inst_args(i1);
    const auto g2 = xa_air_inst_args(i2);
    const auto tm = xa_air_blk_term(blk);
    const auto ta = al_if(((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "br")), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
    return al_and(
      r,
      [&]() -> AlVal {
        return al_and(
          w,
          [&]() -> AlVal {
            return al_and(
              c,
              [&]() -> AlVal {
                return (al_equal(al_get(uc, r), int64_t{1}) &&
                  al_equal(al_get(uc, w), int64_t{1}) &&
                  al_equal(al_get(uc, c), int64_t{1}) &&
                  al_equal(al_str(xa_air_inst_op(i0)), "call.rt") &&
                  (xa_list_len(g0) == int64_t{3}) &&
                  al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, g0)), al_sym("imm-sym")) &&
                  al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, g0))), rnm) &&
                  al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, g0)), al_sym("var")) &&
                  al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, g0)), a0) &&
                  al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, g0)), al_sym("var")) &&
                  al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, g0)), a1) &&
                  al_equal(al_str(xa_air_inst_op(i1)), "l.val.bits") &&
                  (xa_list_len(g1) == int64_t{1}) &&
                  al_eq(xa_air_v_op_tag(al_head(g1)), al_sym("var")) &&
                  al_equal(xa_air_v_op_arg1(al_head(g1)), r) &&
                  al_equal(al_str(xa_air_inst_op(i2)), "l.ne") &&
                  (xa_list_len(g2) == int64_t{2}) &&
                  al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, g2)), al_sym("var")) &&
                  al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, g2)), w) &&
                  al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, g2)), al_sym("imm-i")) &&
                  al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, g2)), int64_t{7}) &&
                  (xa_list_len(ta) == int64_t{3}) &&
                  al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, ta)), al_sym("var")) &&
                  al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, ta)), c) &&
                  al_equal(al_nth(int64_t{1}, al_nth(int64_t{1}, ta)), ok) &&
                  al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, ta))) &&
                  al_equal(al_nth(int64_t{1}, al_nth(int64_t{2}, ta)), err) &&
                  al_is_null(al_nth(int64_t{2}, al_nth(int64_t{2}, ta))));
              }
            );
          }
        );
      }
    );
  }
}

/// Verify upper-bound tail `b14 -> {b15, blt} -> {ok, err}` of the ADT slow BigInt range check.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_adt_hi_ok_p(auto b14, auto tv, auto hi_w, auto ok, auto err, auto bmap, auto uc) {
  if (al_is_null(b14) ||
    al_is_pair(xa_air_blk_params(b14)) ||
    al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(b14), "handler")) ||
    (!(xa_air_v_ninsts(xa_air_blk_insts(b14)) == int64_t{4}))) {
    return nullptr;
  } else {
    const auto is = xa_air_blk_insts(b14);
    const auto n0 = xa_air_v_inst_at(is, int64_t{0});
    const auto n1 = xa_air_v_inst_at(is, int64_t{1});
    const auto n2 = xa_air_v_inst_at(is, int64_t{2});
    const auto n3 = xa_air_v_inst_at(is, int64_t{3});
    const auto v21 = xa_be_wasm_gd_dst(n0);
    const auto w14 = xa_be_wasm_gd_dst(n1);
    const auto t14 = xa_be_wasm_gd_dst(n2);
    const auto c14 = xa_be_wasm_gd_dst(n3);
    const auto a0 = xa_air_inst_args(n0);
    const auto a1 = xa_air_inst_args(n1);
    const auto a2 = xa_air_inst_args(n2);
    const auto a3 = xa_air_inst_args(n3);
    const auto tm = xa_air_blk_term(b14);
    const auto ta = al_if(((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "br")), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
    return al_and(
      v21,
      [&]() -> AlVal {
        return al_and(
          w14,
          [&]() -> AlVal {
            return al_and(
              t14,
              [&]() -> AlVal {
                return al_and(
                  c14,
                  [&]() -> AlVal {
                    return al_and(
                      al_equal(al_get(uc, v21), int64_t{1}),
                      [&]() -> AlVal {
                        return al_and(
                          al_equal(al_get(uc, w14), int64_t{2}),
                          [&]() -> AlVal {
                            return al_and(
                              al_equal(al_get(uc, t14), int64_t{1}),
                              [&]() -> AlVal {
                                return al_and(
                                  al_equal(al_get(uc, c14), int64_t{1}),
                                  [&]() -> AlVal {
                                    return al_and(
                                      al_equal(al_str(xa_air_inst_op(n0)), "h.const"),
                                      [&]() -> AlVal {
                                        return al_and(
                                          (xa_list_len(a0) == int64_t{1}),
                                          [&]() -> AlVal {
                                            return al_and(
                                              al_eq(xa_air_v_op_tag(al_head(a0)), al_sym("imm-i")),
                                              [&]() -> AlVal {
                                                return al_and(
                                                  al_equal(xa_air_v_op_arg1(al_head(a0)), al_shr(hi_w, int64_t{3})),
                                                  [&]() -> AlVal {
                                                    return al_and(
                                                      al_equal(al_str(xa_air_inst_op(n1)), "l.val.bits"),
                                                      [&]() -> AlVal {
                                                        return al_and(
                                                          (xa_list_len(a1) == int64_t{1}),
                                                          [&]() -> AlVal {
                                                            return al_and(
                                                              al_eq(xa_air_v_op_tag(al_head(a1)), al_sym("var")),
                                                              [&]() -> AlVal {
                                                                return al_and(
                                                                  al_equal(xa_air_v_op_arg1(al_head(a1)), tv),
                                                                  [&]() -> AlVal {
                                                                    return al_and(
                                                                      al_equal(al_str(xa_air_inst_op(n2)), "l.and"),
                                                                      [&]() -> AlVal {
                                                                        return al_and(
                                                                          (xa_list_len(a2) == int64_t{2}),
                                                                          [&]() -> AlVal {
                                                                            return al_and(
                                                                              al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a2)), al_sym("var")),
                                                                              [&]() -> AlVal {
                                                                                return al_and(
                                                                                  al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a2)), w14),
                                                                                  [&]() -> AlVal {
                                                                                    return al_and(
                                                                                      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a2)), al_sym("imm-i")),
                                                                                      [&]() -> AlVal {
                                                                                        return al_and(
                                                                                          al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a2)), int64_t{7}),
                                                                                          [&]() -> AlVal {
                                                                                            return al_and(
                                                                                              al_equal(al_str(xa_air_inst_op(n3)), "l.eq"),
                                                                                              [&]() -> AlVal {
                                                                                                return al_and(
                                                                                                  (xa_list_len(a3) == int64_t{2}),
                                                                                                  [&]() -> AlVal {
                                                                                                    return al_and(
                                                                                                      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a3)), al_sym("var")),
                                                                                                      [&]() -> AlVal {
                                                                                                        return al_and(
                                                                                                          al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a3)), t14),
                                                                                                          [&]() -> AlVal {
                                                                                                            return al_and(
                                                                                                              al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a3)), al_sym("imm-i")),
                                                                                                              [&]() -> AlVal {
                                                                                                                return al_and(
                                                                                                                  al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a3)), int64_t{0}),
                                                                                                                  [&]() -> AlVal {
                                                                                                                    return al_and(
                                                                                                                      (xa_list_len(ta) == int64_t{3}),
                                                                                                                      [&]() -> AlVal {
                                                                                                                        return al_and(
                                                                                                                          al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, ta)), al_sym("var")),
                                                                                                                          [&]() -> AlVal {
                                                                                                                            return al_and(
                                                                                                                              al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, ta)), c14),
                                                                                                                              [&]() -> AlVal {
                                                                                                                                return al_and(
                                                                                                                                  al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, ta))),
                                                                                                                                  [&]() -> AlVal {
                                                                                                                                    return al_and(
                                                                                                                                      al_is_null(al_nth(int64_t{2}, al_nth(int64_t{2}, ta))),
                                                                                                                                      [&]() -> AlVal {
                                                                                                                                        return al_and(
                                                                                                                                          xa_be_wasm_gd_adt_cmp_br_p(
                                                                                                                                            al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{1}, ta))),
                                                                                                                                            "l.lt",
                                                                                                                                            w14,
                                                                                                                                            hi_w,
                                                                                                                                            ok,
                                                                                                                                            err,
                                                                                                                                            uc
                                                                                                                                          ),
                                                                                                                                          [&]() -> AlVal {
                                                                                                                                            return xa_be_wasm_gd_adt_rt_br_p(
                                                                                                                                              al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{2}, ta))),
                                                                                                                                              "rt_b_lt",
                                                                                                                                              tv,
                                                                                                                                              v21,
                                                                                                                                              ok,
                                                                                                                                              err,
                                                                                                                                              uc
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
}

/// Verify every block, operand, truth conversion, and use-count in the ADT slow BigInt range check
/// (`b_big -> b_j -> b_a13 -> {b12, bge} -> b14 -> {b15, blt}`) so tag-6 BigInts are provably rejected.
[[nodiscard]] AlVal xa_be_wasm_gd_adt_slow_ok_p(auto b_big, auto b_j, auto bj_nm, auto tv, auto tb, auto ta, auto ct0, auto lo_w, auto hi_w, auto ok, auto err, auto bmap, auto uc) {
  if (al_is_null(b_big) ||
    al_is_null(b_j) ||
    al_is_pair(xa_air_blk_params(b_big)) ||
    al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(b_big), "handler")) ||
    al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(b_j), "handler")) ||
    (!(xa_air_v_ninsts(xa_air_blk_insts(b_big)) == int64_t{1})) ||
    (!(xa_list_len(xa_air_blk_params(b_j)) == int64_t{1})) ||
    (!(xa_air_v_ninsts(xa_air_blk_insts(b_j)) == int64_t{0}))) {
    return nullptr;
  } else {
    const auto j0 = xa_air_v_inst_at(xa_air_blk_insts(b_big), int64_t{0});
    const auto j0d = xa_be_wasm_gd_dst(j0);
    const auto ja0 = xa_air_inst_args(j0);
    const auto jp = al_head(al_head(xa_air_blk_params(b_j)));
    const auto tm1 = xa_air_blk_term(b_big);
    const auto tm2 = xa_air_blk_term(b_j);
    const auto t2a = al_if(((!al_is_null(tm2)) && al_equal(al_str(xa_air_term_op(tm2)), "br")), [&]() { return xa_air_term_args(tm2); }, [&]() { return nullptr; });
    const auto tm2_ok = (al_equal(al_get(uc, jp), int64_t{1}) &&
      (xa_list_len(t2a) == int64_t{3}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, t2a)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, t2a)), jp) &&
      al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, t2a))) &&
      al_equal(al_nth(int64_t{1}, al_nth(int64_t{2}, t2a)), err) &&
      al_is_null(al_nth(int64_t{2}, al_nth(int64_t{2}, t2a))));
    const auto a13_nm = al_if(al_truthy(tm2_ok), [&]() { return al_nth(int64_t{1}, al_nth(int64_t{1}, t2a)); }, [&]() { return nullptr; });
    const auto tm1_op = al_if(al_is_null(tm1), [&]() { return ""; }, [&]() { return al_str(xa_air_term_op(tm1)); });
    const auto t1a = al_if(al_is_null(tm1), [&]() { return nullptr; }, [&]() { return xa_air_term_args(tm1); });
    const auto tm1_ok = al_and(
      j0d,
      [&]() -> AlVal {
        return (al_equal(al_get(uc, j0d), int64_t{1}) &&
          ((al_equal(tm1_op, "jump") &&
              (xa_list_len(t1a) == int64_t{1}) &&
              al_eq(al_head(al_head(t1a)), al_sym("blk-ref")) &&
              al_equal(al_nth(int64_t{1}, al_head(t1a)), bj_nm) &&
              (xa_list_len(al_nth(int64_t{2}, al_head(t1a))) == int64_t{1}) &&
              al_eq(xa_air_v_op_tag(al_head(al_nth(int64_t{2}, al_head(t1a)))), al_sym("var")) &&
              al_equal(xa_air_v_op_arg1(al_head(al_nth(int64_t{2}, al_head(t1a)))), j0d)) ||
            (al_equal(tm1_op, "br") &&
              (xa_list_len(t1a) == int64_t{3}) &&
              al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, t1a)), al_sym("var")) &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, t1a)), j0d) &&
              al_equal(al_nth(int64_t{1}, al_nth(int64_t{1}, t1a)), a13_nm) &&
              al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, t1a))) &&
              al_equal(al_nth(int64_t{1}, al_nth(int64_t{2}, t1a)), err) &&
              al_is_null(al_nth(int64_t{2}, al_nth(int64_t{2}, t1a))))));
      }
    );
    const auto b_a13 = [&]() -> AlVal {
      if (al_truthy(tm1_ok) &&
        al_truthy(tm2_ok) &&
        al_equal(al_str(xa_air_inst_op(j0)), "l.eq") &&
        (xa_list_len(ja0) == int64_t{2}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, ja0)), al_sym("var")) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, ja0)), ta) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, ja0)), al_sym("imm-i")) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, ja0)), int64_t{6})) {
        return al_get(bmap, a13_nm);
      } else {
        return nullptr;
      }
    }();
    if ((!al_is_null(b_a13)) &&
      al_is_null(xa_air_blk_params(b_a13)) &&
      (!(al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(b_a13), "handler")))) &&
      (xa_air_v_ninsts(xa_air_blk_insts(b_a13)) == int64_t{1})) {
      const auto k0 = xa_air_v_inst_at(xa_air_blk_insts(b_a13), int64_t{0});
      const auto v19 = xa_be_wasm_gd_dst(k0);
      const auto ka0 = xa_air_inst_args(k0);
      const auto tm3 = xa_air_blk_term(b_a13);
      const auto t3a = al_if(((!al_is_null(tm3)) && al_equal(al_str(xa_air_term_op(tm3)), "br")), [&]() { return xa_air_term_args(tm3); }, [&]() { return nullptr; });
      if (al_truthy(v19) &&
        al_equal(al_get(uc, v19), int64_t{1}) &&
        al_equal(al_str(xa_air_inst_op(k0)), "h.const") &&
        (xa_list_len(ka0) == int64_t{1}) &&
        al_eq(xa_air_v_op_tag(al_head(ka0)), al_sym("imm-i")) &&
        al_equal(xa_air_v_op_arg1(al_head(ka0)), al_shr(lo_w, int64_t{3})) &&
        (xa_list_len(t3a) == int64_t{3}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, t3a)), al_sym("var")) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, t3a)), ct0) &&
        al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, t3a))) &&
        al_is_null(al_nth(int64_t{2}, al_nth(int64_t{2}, t3a)))) {
        const auto b12 = al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{1}, t3a)));
        const auto bge = al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{2}, t3a)));
        const auto t12 = [&]() -> AlVal {
          if ((!al_is_null(b12)) &&
            (!al_is_null(xa_air_blk_term(b12))) &&
            al_equal(al_str(xa_air_term_op(xa_air_blk_term(b12))), "br")) {
            return xa_air_term_args(xa_air_blk_term(b12));
          } else {
            return nullptr;
          }
        }();
        const auto b14_nm = al_if((xa_list_len(t12) == int64_t{3}), [&]() { return al_nth(int64_t{1}, al_nth(int64_t{1}, t12)); }, [&]() { return nullptr; });
        return al_and(
          (!al_is_null(b14_nm)),
          [&]() -> AlVal {
            return al_and(
              xa_be_wasm_gd_adt_cmp_br_p(b12, "l.ge", tb, lo_w, b14_nm, err, uc),
              [&]() -> AlVal {
                return al_and(
                  xa_be_wasm_gd_adt_rt_br_p(bge, "rt_b_ge", tv, v19, b14_nm, err, uc),
                  [&]() -> AlVal {
                    return xa_be_wasm_gd_adt_hi_ok_p(al_get(bmap, b14_nm), tv, hi_w, ok, err, bmap, uc);
                  }
                );
              }
            );
          }
        );
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// Increment incoming edge counts in `m` for every `(blk-ref tgt ...)` operand in terminator args `ops`.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_pred_ops(auto ops, auto m) {
  if (al_is_null(ops)) {
    return m;
  } else {
    const auto x = al_head(ops);
    if (al_is_pair(x) && al_eq(al_head(x), al_sym("blk-ref"))) {
      const auto tn = al_nth(int64_t{1}, x);
      const auto c = al_get(m, tn);
      return xa_be_wasm_gd_pred_ops(
        al_tail(ops),
        al_put(m, tn, al_if(al_is_null(c), [&]() { return int64_t{1}; }, [&]() { return al_fx_add(c, int64_t{1}); }))
      );
    } else if (al_is_pair(x) &&
      al_eq(al_head(x), al_sym("sw-arm")) &&
      al_is_pair(al_nth(int64_t{2}, x)) &&
      al_eq(al_head(al_nth(int64_t{2}, x)), al_sym("blk-ref"))) {
      const auto tn = al_nth(int64_t{1}, al_nth(int64_t{2}, x));
      const auto c = al_get(m, tn);
      return xa_be_wasm_gd_pred_ops(
        al_tail(ops),
        al_put(m, tn, al_if(al_is_null(c), [&]() { return int64_t{1}; }, [&]() { return al_fx_add(c, int64_t{1}); }))
      );
    } else {
      return xa_be_wasm_gd_pred_ops(al_tail(ops), m);
    }
  }
}

/// Count incoming terminator edge references for every block across `blks[bi..nb-1]`.
[[nodiscard]] AlVal xa_be_wasm_gd_pred_counts(auto blks, auto bi, auto nb, auto m) {
  if (bi >= nb) {
    return m;
  } else {
    const auto tm = xa_air_blk_term(xa_air_v_blk_at(blks, bi));
    return xa_be_wasm_gd_pred_counts(
      blks,
      al_fx_add(bi, int64_t{1}),
      nb,
      al_if(al_is_null(tm), [&]() { return m; }, [&]() { return xa_be_wasm_gd_pred_ops(xa_air_term_args(tm), m); })
    );
  }
}

/// Match a 0-param 1-inst non-handler jump block `(= (r val) (l.load (type val) v (i off))) ; (jump j r)` with `uc[r]==1`.
[[nodiscard]] AlVal xa_be_wasm_dm_load_jump(auto blk, auto uc) {
  if (al_is_null(blk) ||
    al_is_pair(xa_air_blk_params(blk)) ||
    al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")) ||
    (!(xa_air_v_ninsts(xa_air_blk_insts(blk)) == int64_t{1}))) {
    return nullptr;
  } else {
    const auto i0 = xa_air_v_inst_at(xa_air_blk_insts(blk), int64_t{0});
    const auto dn = xa_be_wasm_gd_dst(i0);
    const auto a0 = xa_air_inst_args(i0);
    const auto tm = xa_air_blk_term(blk);
    const auto ta = al_if(((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "jump")), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
    if (al_truthy(dn) &&
      al_equal(al_get(uc, dn), int64_t{1}) &&
      al_equal(al_str(xa_air_inst_op(i0)), "l.load") &&
      (xa_list_len(a0) == int64_t{3}) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a0)), "val") &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a0)), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, a0)), al_sym("imm-i")) &&
      (xa_list_len(ta) == int64_t{1}) &&
      al_eq(al_head(al_head(ta)), al_sym("blk-ref")) &&
      (xa_list_len(al_nth(int64_t{2}, al_head(ta))) == int64_t{1}) &&
      al_eq(xa_air_v_op_tag(al_head(al_nth(int64_t{2}, al_head(ta)))), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_head(al_nth(int64_t{2}, al_head(ta)))), dn)) {
      return al_list(
        xa_air_v_op_arg1(al_nth(int64_t{1}, a0)),
        xa_air_v_op_arg1(al_nth(int64_t{2}, a0)),
        al_nth(int64_t{1}, al_head(ta))
      );
    } else {
      return nullptr;
    }
  }
}

/// Match a 0-param 1-inst non-handler jump block `(= (r val) (call.rt (sym rnm) args...)) ; (jump j r [(i 0)])` with `uc[r]==1`.
[[nodiscard]] AlVal xa_be_wasm_dm_rt_jump(auto blk, auto uc) {
  if (al_is_null(blk) ||
    al_is_pair(xa_air_blk_params(blk)) ||
    al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")) ||
    (!(xa_air_v_ninsts(xa_air_blk_insts(blk)) == int64_t{1}))) {
    return nullptr;
  } else {
    const auto i0 = xa_air_v_inst_at(xa_air_blk_insts(blk), int64_t{0});
    const auto dn = xa_be_wasm_gd_dst(i0);
    const auto a0 = xa_air_inst_args(i0);
    const auto tm = xa_air_blk_term(blk);
    const auto ta = al_if(((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "jump")), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
    const auto ja = al_if(((xa_list_len(ta) == int64_t{1}) && al_eq(al_head(al_head(ta)), al_sym("blk-ref"))), [&]() { return al_nth(int64_t{2}, al_head(ta)); }, [&]() { return nullptr; });
    const auto ex = al_if(al_is_pair(ja), [&]() { return al_tail(ja); }, [&]() { return nullptr; });
    if (al_truthy(dn) &&
      al_equal(al_get(uc, dn), int64_t{1}) &&
      al_equal(al_str(xa_air_inst_op(i0)), "call.rt") &&
      al_is_pair(a0) &&
      al_eq(xa_air_v_op_tag(al_head(a0)), al_sym("imm-sym")) &&
      al_is_pair(ja) &&
      al_eq(xa_air_v_op_tag(al_head(ja)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_head(ja)), dn) &&
      (al_is_null(ex) ||
        (al_is_null(al_tail(ex)) &&
          al_eq(xa_air_v_op_tag(al_head(ex)), al_sym("imm-i")) &&
          al_equal(xa_air_v_op_arg1(al_head(ex)), int64_t{0})))) {
      return al_list(
        al_str(xa_air_v_op_arg1(al_head(a0))),
        al_tail(a0),
        al_nth(int64_t{1}, al_head(ta)),
        ex
      );
    } else {
      return nullptr;
    }
  }
}

/// Match a 0-param non-handler 1-inst `l.eq` branch block `(= (c b1) (l.eq (var lhs) (imm-i imm))) ; (br c t f)` with `uc[c]==1`.
// local
[[nodiscard]] AlVal xa_be_wasm_dm_eq_br(auto blk, auto lhs, auto imm, auto uc) {
  if (al_is_null(blk) ||
    al_is_pair(xa_air_blk_params(blk)) ||
    al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")) ||
    (!(xa_air_v_ninsts(xa_air_blk_insts(blk)) == int64_t{1}))) {
    return nullptr;
  } else {
    const auto i0 = xa_air_v_inst_at(xa_air_blk_insts(blk), int64_t{0});
    const auto c = xa_be_wasm_gd_dst(i0);
    const auto a0 = xa_air_inst_args(i0);
    const auto tm = xa_air_blk_term(blk);
    const auto ta = al_if(((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "br")), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
    if (al_truthy(c) &&
      al_equal(al_get(uc, c), int64_t{1}) &&
      al_equal(al_str(xa_air_inst_op(i0)), "l.eq") &&
      (xa_list_len(a0) == int64_t{2}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a0)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a0)), lhs) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a0)), al_sym("imm-i")) &&
      (al_is_null(imm) || al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a0)), imm)) &&
      (xa_list_len(ta) == int64_t{3}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, ta)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, ta)), c) &&
      al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, ta))) &&
      al_is_null(al_nth(int64_t{2}, al_nth(int64_t{2}, ta)))) {
      return al_list(
        xa_air_v_op_arg1(al_nth(int64_t{1}, a0)),
        al_nth(int64_t{1}, al_nth(int64_t{1}, ta)),
        al_nth(int64_t{1}, al_nth(int64_t{2}, ta))
      );
    } else {
      return nullptr;
    }
  }
}

/// Match a 2-arm 1-field ADT dispatch starting at `b` with zero escaping defs and single-predecessor `bt`.
/// Returns `(list v-op vlen-op t0-imm t1-imm ma-str mf-str arm0 arm1)` or nil.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_match2_check(auto is, auto ni, auto ta, auto entry, auto bmap, auto uc, auto in_cnt) {
  if ((ni < int64_t{2}) ||
    (!(xa_list_len(ta) == int64_t{3})) ||
    (!(al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, ta)), al_sym("var")))) ||
    (!(al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, ta))))) ||
    (!(al_is_null(al_nth(int64_t{2}, al_nth(int64_t{2}, ta)))))) {
    return nullptr;
  } else {
    const auto i0 = xa_air_v_inst_at(is, al_fx_sub(ni, int64_t{2}));
    const auto i1 = xa_air_v_inst_at(is, al_fx_sub(ni, int64_t{1}));
    const auto lb = xa_be_wasm_gd_dst(i0);
    const auto c0 = xa_be_wasm_gd_dst(i1);
    const auto a0 = xa_air_inst_args(i0);
    const auto a1 = xa_air_inst_args(i1);
    const auto rt0_nm = al_nth(int64_t{1}, al_nth(int64_t{1}, ta));
    const auto err_nm = al_nth(int64_t{1}, al_nth(int64_t{2}, ta));
    const auto rt0 = xa_be_wasm_dm_rt_jump(al_get(bmap, rt0_nm), uc);
    const auto mf = xa_be_wasm_gd_err_str(al_get(bmap, err_nm));
    const auto bt_nm = al_if(al_is_null(rt0), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{2}, rt0); });
    const auto bt = [&]() -> AlVal {
      if (al_truthy(lb) &&
        al_truthy(c0) &&
        al_truthy(rt0) &&
        al_truthy(mf) &&
        al_equal(al_get(uc, lb), int64_t{3}) &&
        al_equal(al_get(uc, c0), int64_t{1}) &&
        al_equal(al_str(xa_air_inst_op(i0)), "l.val.bits") &&
        (xa_list_len(a0) == int64_t{1}) &&
        al_eq(xa_air_v_op_tag(al_head(a0)), al_sym("var")) &&
        al_equal(al_str(xa_air_inst_op(i1)), "l.ge") &&
        (xa_list_len(a1) == int64_t{2}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a1)), al_sym("var")) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a1)), lb) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a1)), al_sym("imm-i")) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a1)), int64_t{8}) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, ta)), c0) &&
        al_equal(al_nth(int64_t{0}, rt0), "rt_wasm_vref0") &&
        (xa_list_len(al_nth(int64_t{1}, rt0)) == int64_t{1}) &&
        al_eq(xa_air_v_op_tag(al_head(al_nth(int64_t{1}, rt0))), al_sym("var")) &&
        al_is_null(al_nth(int64_t{3}, rt0)) &&
        (!(al_equal(bt_nm, entry))) &&
        al_equal(al_get(in_cnt, bt_nm), int64_t{1})) {
        return al_get(bmap, bt_nm);
      } else {
        return nullptr;
      }
    }();
    if ((!al_is_null(bt)) &&
      (!(al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(bt), "handler")))) &&
      (xa_list_len(xa_air_blk_params(bt)) == int64_t{1}) &&
      (xa_air_v_ninsts(xa_air_blk_insts(bt)) == int64_t{2}) &&
      (!al_is_null(xa_air_blk_term(bt))) &&
      al_equal(al_str(xa_air_term_op(xa_air_blk_term(bt))), "br")) {
      const auto tp = al_head(al_head(xa_air_blk_params(bt)));
      const auto tis = xa_air_blk_insts(bt);
      const auto tta = xa_air_term_args(xa_air_blk_term(bt));
      const auto t0 = xa_air_v_inst_at(tis, int64_t{0});
      const auto t1 = xa_air_v_inst_at(tis, int64_t{1});
      const auto eb = xa_be_wasm_gd_dst(t0);
      const auto ce0 = xa_be_wasm_gd_dst(t1);
      const auto ta0 = xa_air_inst_args(t0);
      const auto ta1 = xa_air_inst_args(t1);
      const auto bt_ok = al_and(
        eb,
        [&]() -> AlVal {
          return al_and(
            ce0,
            [&]() -> AlVal {
              return (al_equal(al_get(uc, tp), int64_t{1}) &&
                al_equal(al_get(uc, eb), int64_t{2}) &&
                al_equal(al_get(uc, ce0), int64_t{1}) &&
                al_equal(al_str(xa_air_inst_op(t0)), "l.val.bits") &&
                (xa_list_len(ta0) == int64_t{1}) &&
                al_eq(xa_air_v_op_tag(al_head(ta0)), al_sym("var")) &&
                al_equal(xa_air_v_op_arg1(al_head(ta0)), tp) &&
                al_equal(al_str(xa_air_inst_op(t1)), "l.eq") &&
                (xa_list_len(ta1) == int64_t{2}) &&
                al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, ta1)), al_sym("var")) &&
                al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, ta1)), eb) &&
                al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, ta1)), al_sym("imm-i")) &&
                (xa_list_len(tta) == int64_t{3}) &&
                al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, tta)), al_sym("var")) &&
                al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, tta)), ce0) &&
                al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, tta))) &&
                al_is_null(al_nth(int64_t{2}, al_nth(int64_t{2}, tta))));
            }
          );
        }
      );
      const auto ch0_nm = al_if(al_truthy(bt_ok), [&]() { return al_nth(int64_t{1}, al_nth(int64_t{1}, tta)); }, [&]() { return nullptr; });
      const auto cx1_nm = al_if(al_truthy(bt_ok), [&]() { return al_nth(int64_t{1}, al_nth(int64_t{2}, tta)); }, [&]() { return nullptr; });
      const auto m_ch0 = al_if(al_truthy(bt_ok), [&]() { return xa_be_wasm_dm_eq_br(al_get(bmap, ch0_nm), lb, int64_t{16}, uc); }, [&]() { return nullptr; });
      const auto m_cx1 = al_if((!al_is_null(m_ch0)), [&]() { return xa_be_wasm_dm_eq_br(al_get(bmap, cx1_nm), eb, nullptr, uc); }, [&]() { return nullptr; });
      const auto ch1_nm = al_if(((!al_is_null(m_cx1)) && al_equal(al_nth(int64_t{2}, m_cx1), err_nm)), [&]() { return al_nth(int64_t{1}, m_cx1); }, [&]() { return nullptr; });
      const auto m_ch1 = al_if(al_is_null(ch1_nm), [&]() { return nullptr; }, [&]() { return xa_be_wasm_dm_eq_br(al_get(bmap, ch1_nm), lb, int64_t{16}, uc); });
      const auto ma0 = al_if(al_is_null(m_ch0), [&]() { return nullptr; }, [&]() { return xa_be_wasm_gd_err_str(al_get(bmap, al_nth(int64_t{2}, m_ch0))); });
      const auto ma1 = al_if(al_is_null(m_ch1), [&]() { return nullptr; }, [&]() { return xa_be_wasm_gd_err_str(al_get(bmap, al_nth(int64_t{2}, m_ch1))); });
      if (al_truthy(ma0) && al_equal(ma1, ma0)) {
        const auto arm0 = al_nth(int64_t{1}, m_ch0);
        const auto arm1 = al_nth(int64_t{1}, m_ch1);
        if (al_equal(arm0, rt0_nm) ||
          al_equal(arm0, bt_nm) ||
          al_equal(arm0, ch0_nm) ||
          al_equal(arm0, cx1_nm) ||
          al_equal(arm0, ch1_nm) ||
          al_equal(arm1, rt0_nm) ||
          al_equal(arm1, bt_nm) ||
          al_equal(arm1, ch0_nm) ||
          al_equal(arm1, cx1_nm) ||
          al_equal(arm1, ch1_nm)) {
          return nullptr;
        } else {
          return al_list(
            al_head(al_nth(int64_t{1}, rt0)),
            al_head(a0),
            xa_air_v_op_arg1(al_nth(int64_t{1}, ta1)),
            al_nth(int64_t{0}, m_cx1),
            ma0,
            mf,
            arm0,
            arm1
          );
        }
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// Collapse 2-arm 1-field ADT `match` (`l.val.bits vlen; l.ge 8 -> rt_wasm_vref0 -> ==t0/==16 | ==t1/==16`)
/// into one `rt_wasm_match_adt2` call across `blks[bi..nb-1]`.
[[nodiscard]] AlVal xa_be_wasm_gd_match2_blks(auto blks, auto bi, auto nb, auto entry, auto bmap, auto uc, auto in_cnt, auto vt, auto nid, auto acc) {
  if (bi >= nb) {
    return al_list(xa_air_list_to_vec(al_reverse(acc)), vt, nid);
  } else {
    const auto b = xa_air_v_blk_at(blks, bi);
    const auto is = xa_air_blk_insts(b);
    const auto ni = xa_air_v_ninsts(is);
    const auto tm = xa_air_blk_term(b);
    const auto ta = al_if(((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "br")), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
    const auto m2 = al_if(al_is_null(ta), [&]() { return nullptr; }, [&]() { return xa_be_wasm_gd_match2_check(is, ni, ta, entry, bmap, uc, in_cnt); });
    if (al_is_null(m2)) {
      return xa_be_wasm_gd_match2_blks(
        blks,
        al_fx_add(bi, int64_t{1}),
        nb,
        entry,
        bmap,
        uc,
        in_cnt,
        vt,
        nid,
        al_cons(b, acc)
      );
    } else {
      const auto tsrc = xa_air_term_src(tm);
      const auto vma = al_cat("__wm2a_", al_str(nid));
      const auto vmf = al_cat("__wm2f_", al_str(nid));
      const auto vr = al_cat("__wm2r_", al_str(nid));
      const auto vc = al_cat("__wm2c_", al_str(nid));
      const auto p0 = xa_be_wasm_gd_prefix_rev(is, int64_t{0}, al_fx_sub(ni, int64_t{2}), nullptr);
      const auto p1 = al_cons(xa_air_mk_inst(
        al_list(al_list(vc, "b1")),
        "l.ne",
        al_list(al_list(al_sym("var"), vr), al_list(al_sym("imm-i"), int64_t{0})),
        nullptr,
        tsrc,
        nullptr
      ), al_cons(xa_air_mk_inst(
        al_list(al_list(vr, "i64")),
        "call.rt",
        al_list(
          al_list(al_sym("imm-sym"), "rt_wasm_match_adt2"),
          al_nth(int64_t{0}, m2),
          al_nth(int64_t{1}, m2),
          al_list(al_sym("imm-i"), al_nth(int64_t{2}, m2)),
          al_list(al_sym("imm-i"), al_nth(int64_t{3}, m2)),
          al_list(al_sym("var"), vma),
          al_list(al_sym("var"), vmf)
        ),
        nullptr,
        tsrc,
        nullptr
      ), al_cons(xa_air_mk_inst(
        al_list(al_list(vmf, "val")),
        "h.const",
        al_list(al_list(al_sym("imm-data"), al_nth(int64_t{5}, m2))),
        nullptr,
        tsrc,
        nullptr
      ), al_cons(xa_air_mk_inst(
        al_list(al_list(vma, "val")),
        "h.const",
        al_list(al_list(al_sym("imm-data"), al_nth(int64_t{4}, m2))),
        nullptr,
        tsrc,
        nullptr
      ), p0))));
      const auto vt1 = al_put(al_put(al_put(al_put(vt, vma, al_list(vma, "val", nullptr)), vmf, al_list(vmf, "val", nullptr)), vr, al_list(vr, "i64", nullptr)), vc, al_list(vc, "b1", nullptr));
      return xa_be_wasm_gd_match2_blks(
        blks,
        al_fx_add(bi, int64_t{1}),
        nb,
        entry,
        bmap,
        uc,
        in_cnt,
        vt1,
        al_fx_add(nid, int64_t{1}),
        al_cons(xa_air_mk_blk(
          xa_air_blk_id(b),
          xa_air_blk_name(b),
          xa_air_blk_params(b),
          xa_air_list_to_vec(al_reverse(p1)),
          xa_air_mk_term(
            "br",
            al_list(
              al_list(al_sym("var"), vc),
              al_list(al_sym("blk-ref"), al_nth(int64_t{6}, m2), nullptr),
              al_list(al_sym("blk-ref"), al_nth(int64_t{7}, m2), nullptr)
            ),
            tsrc,
            nullptr
          ),
          xa_air_blk_attrs(b)
        ), acc)
      );
    }
  }
}

/// Scan `insts[i..n-1]` collecting `h.const (i k)` (`icm`), `l.load -5` (`hdrm`), `l.and 248` (`subm`),
/// `l.eq 104` (`s104m`), `l.val.bits` (`vbitsm`), `l.sar 3` of `val.bits` (`usarm`), and `l.fix.word` (`fixm`).
// local
[[nodiscard]] AlVal xa_be_wasm_dm_scan_insts(auto insts, auto i, auto n, auto icm, auto hdrm, auto subm, auto s104m, auto vbitsm, auto usarm, auto fixm) {
  if (i >= n) {
    return al_list(icm, hdrm, subm, s104m, vbitsm, usarm, fixm);
  } else {
    const auto ins = xa_air_v_inst_at(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto dn = xa_be_wasm_gd_dst(ins);
    const auto a = xa_air_inst_args(ins);
    const auto icm1 = [&]() -> AlVal {
      if (al_truthy(dn) &&
        al_equal(op, "h.const") &&
        (xa_list_len(a) == int64_t{1}) &&
        al_eq(xa_air_v_op_tag(al_head(a)), al_sym("imm-i")) &&
        al_is_int(xa_air_v_op_arg1(al_head(a)))) {
        return al_put(icm, dn, xa_air_v_op_arg1(al_head(a)));
      } else {
        return icm;
      }
    }();
    const auto hdrm1 = [&]() -> AlVal {
      if (al_truthy(dn) &&
        al_equal(op, "l.load") &&
        (xa_list_len(a) == int64_t{3}) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a)), "i64") &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a)), al_sym("var")) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, a)), al_sym("imm-i")) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, a)), int64_t{-5})) {
        return al_put(hdrm, dn, xa_air_v_op_arg1(al_nth(int64_t{1}, a)));
      } else {
        return hdrm;
      }
    }();
    const auto subm1 = [&]() -> AlVal {
      if (al_truthy(dn) &&
        al_equal(op, "l.and") &&
        (xa_list_len(a) == int64_t{2}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a)), al_sym("var")) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a)), al_sym("imm-i")) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a)), int64_t{248})) {
        const auto v = al_get(hdrm1, xa_air_v_op_arg1(al_nth(int64_t{0}, a)));
        if (al_is_null(v)) {
          return subm;
        } else {
          return al_put(subm, dn, v);
        }
      } else {
        return subm;
      }
    }();
    const auto s104m1 = [&]() -> AlVal {
      if (al_truthy(dn) &&
        al_equal(op, "l.eq") &&
        (xa_list_len(a) == int64_t{2}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a)), al_sym("var")) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a)), al_sym("imm-i")) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a)), int64_t{104})) {
        const auto v = al_get(subm1, xa_air_v_op_arg1(al_nth(int64_t{0}, a)));
        if (al_is_null(v)) {
          return s104m;
        } else {
          return al_put(s104m, dn, v);
        }
      } else {
        return s104m;
      }
    }();
    const auto vbitsm1 = [&]() -> AlVal {
      if (al_truthy(dn) &&
        al_equal(op, "l.val.bits") &&
        (xa_list_len(a) == int64_t{1}) &&
        al_eq(xa_air_v_op_tag(al_head(a)), al_sym("var"))) {
        return al_put(vbitsm, dn, xa_air_v_op_arg1(al_head(a)));
      } else {
        return vbitsm;
      }
    }();
    const auto usarm1 = [&]() -> AlVal {
      if (al_truthy(dn) &&
        al_equal(op, "l.sar") &&
        (xa_list_len(a) == int64_t{2}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a)), al_sym("var")) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a)), al_sym("imm-i")) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a)), int64_t{3})) {
        const auto v = al_get(vbitsm1, xa_air_v_op_arg1(al_nth(int64_t{0}, a)));
        if (al_is_null(v)) {
          return usarm;
        } else {
          return al_put(usarm, dn, v);
        }
      } else {
        return usarm;
      }
    }();
    const auto fixm1 = [&]() -> AlVal {
      if (al_truthy(dn) &&
        al_equal(op, "l.fix.word") &&
        (xa_list_len(a) == int64_t{1}) &&
        al_eq(xa_air_v_op_tag(al_head(a)), al_sym("var"))) {
        return al_put(fixm, dn, xa_air_v_op_arg1(al_head(a)));
      } else {
        return fixm;
      }
    }();
    return xa_be_wasm_dm_scan_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      icm1,
      hdrm1,
      subm1,
      s104m1,
      vbitsm1,
      usarm1,
      fixm1
    );
  }
}

/// Collect `(list icm hdrm subm s104m vbitsm usarm fixm)` across blocks `blks[bi..nb-1]`.
// local
[[nodiscard]] AlVal xa_be_wasm_dm_scan_blks(auto blks, auto bi, auto nb, auto icm, auto hdrm, auto subm, auto s104m, auto vbitsm, auto usarm, auto fixm) {
  if (bi >= nb) {
    return al_list(icm, hdrm, subm, s104m, vbitsm, usarm, fixm);
  } else {
    const auto is = xa_air_blk_insts(xa_air_v_blk_at(blks, bi));
    const auto r = xa_be_wasm_dm_scan_insts(
      is,
      int64_t{0},
      xa_air_v_ninsts(is),
      icm,
      hdrm,
      subm,
      s104m,
      vbitsm,
      usarm,
      fixm
    );
    return xa_be_wasm_dm_scan_blks(
      blks,
      al_fx_add(bi, int64_t{1}),
      nb,
      al_nth(int64_t{0}, r),
      al_nth(int64_t{1}, r),
      al_nth(int64_t{2}, r),
      al_nth(int64_t{3}, r),
      al_nth(int64_t{4}, r),
      al_nth(int64_t{5}, r),
      al_nth(int64_t{6}, r)
    );
  }
}

/// Match `b_104` / `b_raw` blocks of a `vec-len` diamond for `v` -> `j` with exact 1-arg joins and no escaping defs.
// local
[[nodiscard]] AlVal xa_be_wasm_dm_veclen_arms_p(auto b104, auto braw, auto v, auto hv, auto j, auto uc) {
  if (al_is_null(b104) ||
    al_is_null(braw) ||
    al_is_pair(xa_air_blk_params(b104)) ||
    al_is_pair(xa_air_blk_params(braw)) ||
    al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(b104), "handler")) ||
    al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(braw), "handler")) ||
    (!(xa_air_v_ninsts(xa_air_blk_insts(b104)) == int64_t{3})) ||
    (!(xa_air_v_ninsts(xa_air_blk_insts(braw)) == int64_t{3}))) {
    return nullptr;
  } else {
    const auto is1 = xa_air_blk_insts(b104);
    const auto tm1 = xa_air_blk_term(b104);
    const auto is2 = xa_air_blk_insts(braw);
    const auto tm2 = xa_air_blk_term(braw);
    const auto p0 = xa_air_v_inst_at(is1, int64_t{0});
    const auto p1 = xa_air_v_inst_at(is1, int64_t{1});
    const auto p2 = xa_air_v_inst_at(is1, int64_t{2});
    const auto q0 = xa_air_v_inst_at(is2, int64_t{0});
    const auto q1 = xa_air_v_inst_at(is2, int64_t{1});
    const auto q2 = xa_air_v_inst_at(is2, int64_t{2});
    const auto d0 = xa_be_wasm_gd_dst(p0);
    const auto d1 = xa_be_wasm_gd_dst(p1);
    const auto d2 = xa_be_wasm_gd_dst(p2);
    const auto e0 = xa_be_wasm_gd_dst(q0);
    const auto e1 = xa_be_wasm_gd_dst(q1);
    const auto e2 = xa_be_wasm_gd_dst(q2);
    const auto t1a = al_if(((!al_is_null(tm1)) && al_equal(al_str(xa_air_term_op(tm1)), "jump")), [&]() { return xa_air_term_args(tm1); }, [&]() { return nullptr; });
    const auto t2a = al_if(((!al_is_null(tm2)) && al_equal(al_str(xa_air_term_op(tm2)), "jump")), [&]() { return xa_air_term_args(tm2); }, [&]() { return nullptr; });
    return al_and(
      d0,
      [&]() -> AlVal {
        return al_and(
          d1,
          [&]() -> AlVal {
            return al_and(
              d2,
              [&]() -> AlVal {
                return al_and(
                  e0,
                  [&]() -> AlVal {
                    return al_and(
                      e1,
                      [&]() -> AlVal {
                        return al_and(
                          e2,
                          [&]() -> AlVal {
                            return (al_equal(al_get(uc, d0), int64_t{1}) &&
                              al_equal(al_get(uc, d1), int64_t{1}) &&
                              al_equal(al_get(uc, d2), int64_t{1}) &&
                              al_equal(al_get(uc, e0), int64_t{1}) &&
                              al_equal(al_get(uc, e1), int64_t{1}) &&
                              al_equal(al_get(uc, e2), int64_t{1}) &&
                              al_equal(al_str(xa_air_inst_op(p0)), "l.load") &&
                              (xa_list_len(xa_air_inst_args(p0)) == int64_t{3}) &&
                              al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, xa_air_inst_args(p0))), "i64") &&
                              al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, xa_air_inst_args(p0))), al_sym("var")) &&
                              al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, xa_air_inst_args(p0))), v) &&
                              al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, xa_air_inst_args(p0))), al_sym("imm-i")) &&
                              al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, xa_air_inst_args(p0))), int64_t{3}) &&
                              al_equal(al_str(xa_air_inst_op(p1)), "l.shl") &&
                              (xa_list_len(xa_air_inst_args(p1)) == int64_t{2}) &&
                              al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, xa_air_inst_args(p1))), al_sym("var")) &&
                              al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, xa_air_inst_args(p1))), d0) &&
                              al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, xa_air_inst_args(p1))), al_sym("imm-i")) &&
                              al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, xa_air_inst_args(p1))), int64_t{3}) &&
                              al_equal(al_str(xa_air_inst_op(p2)), "l.fix.word") &&
                              (xa_list_len(xa_air_inst_args(p2)) == int64_t{1}) &&
                              al_eq(xa_air_v_op_tag(al_head(xa_air_inst_args(p2))), al_sym("var")) &&
                              al_equal(xa_air_v_op_arg1(al_head(xa_air_inst_args(p2))), d1) &&
                              (xa_list_len(t1a) == int64_t{1}) &&
                              al_eq(al_head(al_head(t1a)), al_sym("blk-ref")) &&
                              al_equal(al_nth(int64_t{1}, al_head(t1a)), j) &&
                              (xa_list_len(al_nth(int64_t{2}, al_head(t1a))) == int64_t{1}) &&
                              al_eq(xa_air_v_op_tag(al_head(al_nth(int64_t{2}, al_head(t1a)))), al_sym("var")) &&
                              al_equal(xa_air_v_op_arg1(al_head(al_nth(int64_t{2}, al_head(t1a)))), d2) &&
                              al_equal(al_str(xa_air_inst_op(q0)), "l.shr") &&
                              (xa_list_len(xa_air_inst_args(q0)) == int64_t{2}) &&
                              al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, xa_air_inst_args(q0))), al_sym("var")) &&
                              al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, xa_air_inst_args(q0))), hv) &&
                              al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, xa_air_inst_args(q0))), al_sym("imm-i")) &&
                              al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, xa_air_inst_args(q0))), int64_t{8}) &&
                              al_equal(al_str(xa_air_inst_op(q1)), "l.sub") &&
                              (xa_list_len(xa_air_inst_args(q1)) == int64_t{2}) &&
                              al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, xa_air_inst_args(q1))), al_sym("var")) &&
                              al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, xa_air_inst_args(q1))), e0) &&
                              al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, xa_air_inst_args(q1))), al_sym("imm-i")) &&
                              al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, xa_air_inst_args(q1))), int64_t{8}) &&
                              al_equal(al_str(xa_air_inst_op(q2)), "l.fix.word") &&
                              (xa_list_len(xa_air_inst_args(q2)) == int64_t{1}) &&
                              al_eq(xa_air_v_op_tag(al_head(xa_air_inst_args(q2))), al_sym("var")) &&
                              al_equal(xa_air_v_op_arg1(al_head(xa_air_inst_args(q2))), e1) &&
                              (xa_list_len(t2a) == int64_t{1}) &&
                              al_eq(al_head(al_head(t2a)), al_sym("blk-ref")) &&
                              al_equal(al_nth(int64_t{1}, al_head(t2a)), j) &&
                              (xa_list_len(al_nth(int64_t{2}, al_head(t2a))) == int64_t{1}) &&
                              al_eq(xa_air_v_op_tag(al_head(al_nth(int64_t{2}, al_head(t2a)))), al_sym("var")) &&
                              al_equal(xa_air_v_op_arg1(al_head(al_nth(int64_t{2}, al_head(t2a)))), e2));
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

/// Return byte width (`1`/`2`/`4`/`8`) for the 4 FBIP strbuf scalar push runtime helpers, else 0.
// local
[[nodiscard]] AlVal xa_be_wasm_dm_sbpush_width(auto rnm) {
  if (al_equal(rnm, "rt_fbip_strbuf_push_byte")) {
    return int64_t{1};
  } else if (al_equal(rnm, "rt_fbip_strbuf_push_u16")) {
    return int64_t{2};
  } else if (al_equal(rnm, "rt_fbip_strbuf_push_u32")) {
    return int64_t{4};
  } else if (al_equal(rnm, "rt_fbip_strbuf_push_u64")) {
    return int64_t{8};
  } else {
    return int64_t{0};
  }
}

/// Verify `sis[0..r-end-1]` computes `raw-op == sar(val.bits(xv), 3)` with zero extra instructions or escaping defs.
// local
[[nodiscard]] AlVal xa_be_wasm_dm_sbpush_raw_p(auto sis, auto r_end, auto raw_op, auto xv, auto xc, auto uc, auto vbitsm, auto usarm, auto fixm) {
  if (r_end == int64_t{0}) {
    return ((al_eq(xa_air_v_op_tag(raw_op), al_sym("imm-i")) &&
        (!al_is_null(xc)) &&
        al_equal(xa_air_v_op_arg1(raw_op), xc)) ||
      (al_eq(xa_air_v_op_tag(raw_op), al_sym("var")) &&
        al_equal(al_get(usarm, xa_air_v_op_arg1(raw_op)), xv)));
  } else if (r_end == int64_t{1}) {
    const auto i0 = xa_air_v_inst_at(sis, int64_t{0});
    const auto rv = xa_be_wasm_gd_dst(i0);
    const auto a0 = xa_air_inst_args(i0);
    return al_and(
      rv,
      [&]() -> AlVal {
        return al_and(
          al_equal(al_get(uc, rv), int64_t{1}),
          [&]() -> AlVal {
            return al_and(
              al_eq(xa_air_v_op_tag(raw_op), al_sym("var")),
              [&]() -> AlVal {
                return al_and(
                  al_equal(xa_air_v_op_arg1(raw_op), rv),
                  [&]() -> AlVal {
                    return al_and(
                      al_equal(al_str(xa_air_inst_op(i0)), "l.sar"),
                      [&]() -> AlVal {
                        return al_and(
                          (xa_list_len(a0) == int64_t{2}),
                          [&]() -> AlVal {
                            return al_and(
                              al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a0)), al_sym("var")),
                              [&]() -> AlVal {
                                return al_and(
                                  [&]() -> AlVal {
                                    const auto xw = xa_air_v_op_arg1(al_nth(int64_t{0}, a0));
                                    return (al_equal(al_get(vbitsm, xw), xv) || al_equal(al_get(fixm, xv), xw));
                                  }(),
                                  [&]() -> AlVal {
                                    return (al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a0)), al_sym("imm-i")) &&
                                      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a0)), int64_t{3}));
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
  } else if (r_end == int64_t{2}) {
    const auto i0 = xa_air_v_inst_at(sis, int64_t{0});
    const auto i1 = xa_air_v_inst_at(sis, int64_t{1});
    const auto xw = xa_be_wasm_gd_dst(i0);
    const auto rv = xa_be_wasm_gd_dst(i1);
    const auto a0 = xa_air_inst_args(i0);
    const auto a1 = xa_air_inst_args(i1);
    return al_and(
      xw,
      [&]() -> AlVal {
        return al_and(
          rv,
          [&]() -> AlVal {
            return (al_equal(al_get(uc, xw), int64_t{1}) &&
              al_equal(al_get(uc, rv), int64_t{1}) &&
              al_eq(xa_air_v_op_tag(raw_op), al_sym("var")) &&
              al_equal(xa_air_v_op_arg1(raw_op), rv) &&
              al_equal(al_str(xa_air_inst_op(i0)), "l.val.bits") &&
              (xa_list_len(a0) == int64_t{1}) &&
              al_eq(xa_air_v_op_tag(al_head(a0)), al_sym("var")) &&
              al_equal(xa_air_v_op_arg1(al_head(a0)), xv) &&
              al_equal(al_str(xa_air_inst_op(i1)), "l.sar") &&
              (xa_list_len(a1) == int64_t{2}) &&
              al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a1)), al_sym("var")) &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a1)), xw) &&
              al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a1)), al_sym("imm-i")) &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a1)), int64_t{3}));
          }
        );
      }
    );
  } else {
    return nullptr;
  }
}

/// Verify every instruction, store width/address/payload, length bump, and join edge of fast strbuf store block `bst`.
// local
[[nodiscard]] AlVal xa_be_wasm_dm_sbpush_store_p(auto bst, auto sb, auto xv, auto nr, auto endr, auto k, auto j, auto ex, auto uc, auto icm, auto vbitsm, auto usarm, auto fixm) {
  if (al_is_null(bst) ||
    al_is_pair(xa_air_blk_params(bst)) ||
    al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(bst), "handler"))) {
    return nullptr;
  } else {
    const auto sis = xa_air_blk_insts(bst);
    const auto sni = xa_air_v_ninsts(sis);
    const auto stm = xa_air_blk_term(bst);
    const auto sta = al_if(((!al_is_null(stm)) && al_equal(al_str(xa_air_term_op(stm)), "jump")), [&]() { return xa_air_term_args(stm); }, [&]() { return nullptr; });
    const auto ja = [&]() -> AlVal {
      if ((xa_list_len(sta) == int64_t{1}) &&
        al_eq(al_head(al_head(sta)), al_sym("blk-ref")) &&
        al_equal(al_nth(int64_t{1}, al_head(sta)), j)) {
        return al_nth(int64_t{2}, al_head(sta));
      } else {
        return nullptr;
      }
    }();
    const auto ja_ok = al_and(
      al_is_pair(ja),
      [&]() -> AlVal {
        return al_and(
          al_eq(xa_air_v_op_tag(al_head(ja)), al_sym("var")),
          [&]() -> AlVal {
            return al_and(
              al_equal(xa_air_v_op_arg1(al_head(ja)), sb),
              [&]() -> AlVal {
                return [&]() -> AlVal {
                  if (al_is_null(ex)) {
                    return al_is_null(al_tail(ja));
                  } else {
                    return ((xa_list_len(ja) == int64_t{2}) &&
                      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, ja)), al_sym("imm-i")) &&
                      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, ja)), int64_t{1}));
                  }
                }();
              }
            );
          }
        );
      }
    );
    const auto st_len = al_if((al_truthy(ja_ok) && (sni >= int64_t{2})), [&]() { return xa_air_v_inst_at(sis, al_fx_sub(sni, int64_t{1})); }, [&]() { return nullptr; });
    const auto la = al_if(al_is_null(st_len), [&]() { return nullptr; }, [&]() { return xa_air_inst_args(st_len); });
    const auto n1 = [&]() -> AlVal {
      if ((!al_is_null(st_len)) &&
        al_is_null(xa_air_inst_dsts(st_len)) &&
        al_equal(al_str(xa_air_inst_op(st_len)), "l.store") &&
        (xa_list_len(la) == int64_t{4}) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, la)), "i64") &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, la)), al_sym("var")) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, la)), sb) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, la)), al_sym("imm-i")) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, la)), int64_t{3}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{3}, la)), al_sym("var"))) {
        return xa_air_v_op_arg1(al_nth(int64_t{3}, la));
      } else {
        return nullptr;
      }
    }();
    const auto si = [&]() -> AlVal {
      if (al_is_null(n1)) {
        return int64_t{-1};
      } else if ((!al_is_null(endr)) &&
        al_equal(n1, endr) &&
        al_equal(al_get(uc, nr), int64_t{2}) &&
        al_equal(al_get(uc, endr), int64_t{2})) {
        return al_fx_sub(sni, int64_t{2});
      } else if ((sni >= int64_t{3}) &&
        al_equal(al_get(uc, nr), int64_t{3}) &&
        (al_is_null(endr) || al_equal(al_get(uc, endr), int64_t{1}))) {
        const auto ai = xa_air_v_inst_at(sis, al_fx_sub(sni, int64_t{2}));
        const auto aa = xa_air_inst_args(ai);
        if (al_equal(xa_be_wasm_gd_dst(ai), n1) &&
          al_equal(al_get(uc, n1), int64_t{1}) &&
          al_equal(al_str(xa_air_inst_op(ai)), "l.add") &&
          (xa_list_len(aa) == int64_t{2}) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, aa)), al_sym("var")) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, aa)), nr) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, aa)), al_sym("imm-i")) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, aa)), k)) {
          return al_fx_sub(sni, int64_t{3});
        } else {
          return int64_t{-1};
        }
      } else {
        return int64_t{-1};
      }
    }();
    const auto sty = [&]() -> AlVal {
      if (k == int64_t{1}) {
        return "i8";
      } else if (k == int64_t{2}) {
        return "i16";
      } else if (k == int64_t{4}) {
        return "i32";
      } else {
        return "i64";
      }
    }();
    const auto st_v = al_if((si >= int64_t{0}), [&]() { return xa_air_v_inst_at(sis, si); }, [&]() { return nullptr; });
    const auto va = al_if(al_is_null(st_v), [&]() { return nullptr; }, [&]() { return xa_air_inst_args(st_v); });
    if ((!al_is_null(st_v)) &&
      al_is_null(xa_air_inst_dsts(st_v)) &&
      al_equal(al_str(xa_air_inst_op(st_v)), "l.storex") &&
      (xa_list_len(va) == int64_t{6}) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, va)), sty) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, va)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, va)), sb) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, va)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, va)), nr) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{3}, va)), al_sym("imm-i")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{3}, va)), int64_t{1}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{4}, va)), al_sym("imm-i")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{4}, va)), int64_t{19})) {
      const auto vop = al_nth(int64_t{5}, va);
      const auto xc = al_get(icm, xv);
      if (k == int64_t{8}) {
        return xa_be_wasm_dm_sbpush_raw_p(sis, si, vop, xv, xc, uc, vbitsm, usarm, fixm);
      } else if ((si == int64_t{0}) && al_eq(xa_air_v_op_tag(vop), al_sym("imm-i")) && (!al_is_null(xc))) {
        const auto mask = [&]() -> AlVal {
          if (k == int64_t{1}) {
            return int64_t{255};
          } else if (k == int64_t{2}) {
            return int64_t{65535};
          } else {
            return int64_t{4294967295LL};
          }
        }();
        return al_equal((xa_air_v_op_arg1(vop) & mask), (xc & mask));
      } else if (si >= int64_t{1}) {
        const auto ti = xa_air_v_inst_at(sis, al_fx_sub(si, int64_t{1}));
        const auto tr = xa_be_wasm_gd_dst(ti);
        const auto ta = xa_air_inst_args(ti);
        return al_and(
          tr,
          [&]() -> AlVal {
            return al_and(
              al_equal(al_get(uc, tr), int64_t{1}),
              [&]() -> AlVal {
                return al_and(
                  al_eq(xa_air_v_op_tag(vop), al_sym("var")),
                  [&]() -> AlVal {
                    return al_and(
                      al_equal(xa_air_v_op_arg1(vop), tr),
                      [&]() -> AlVal {
                        return al_and(
                          al_equal(al_str(xa_air_inst_op(ti)), "l.trunc"),
                          [&]() -> AlVal {
                            return al_and(
                              (xa_list_len(ta) == int64_t{2}),
                              [&]() -> AlVal {
                                return al_and(
                                  al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, ta)), sty),
                                  [&]() -> AlVal {
                                    return xa_be_wasm_dm_sbpush_raw_p(
                                      sis,
                                      al_fx_sub(si, int64_t{1}),
                                      al_nth(int64_t{1}, ta),
                                      xv,
                                      xc,
                                      uc,
                                      vbitsm,
                                      usarm,
                                      fixm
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
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// Verify ownership probe block `bw` (`[val.bits sb;] sub 5; rt_w1d_vec_writable; ne 0; br bcap bc`); return `bcap-nm` or nil.
// local
[[nodiscard]] AlVal xa_be_wasm_dm_sbpush_own(auto bw, auto bc_nm, auto sb, auto uc, auto vbitsm) {
  const auto wni = [&]() -> AlVal {
    if (al_is_null(bw) ||
      al_is_pair(xa_air_blk_params(bw)) ||
      al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(bw), "handler"))) {
      return int64_t{-1};
    } else {
      return xa_air_v_ninsts(xa_air_blk_insts(bw));
    }
  }();
  if ((!(wni == int64_t{3})) && (!(wni == int64_t{4}))) {
    return nullptr;
  } else {
    const auto wis = xa_air_blk_insts(bw);
    const auto o = al_fx_sub(wni, int64_t{3});
    const auto w0 = xa_air_v_inst_at(wis, int64_t{0});
    const auto wsub = xa_air_v_inst_at(wis, o);
    const auto wcall = xa_air_v_inst_at(wis, al_fx_add(o, int64_t{1}));
    const auto wne = xa_air_v_inst_at(wis, al_fx_add(o, int64_t{2}));
    const auto dsub = xa_be_wasm_gd_dst(wsub);
    const auto dcall = xa_be_wasm_gd_dst(wcall);
    const auto dne = xa_be_wasm_gd_dst(wne);
    const auto asub = xa_air_inst_args(wsub);
    const auto acall = xa_air_inst_args(wcall);
    const auto ane = xa_air_inst_args(wne);
    const auto wtm = xa_air_blk_term(bw);
    const auto wta = al_if(((!al_is_null(wtm)) && al_equal(al_str(xa_air_term_op(wtm)), "br")), [&]() { return xa_air_term_args(wtm); }, [&]() { return nullptr; });
    const auto vw_ok = [&]() -> AlVal {
      if (wni == int64_t{4}) {
        const auto d0 = xa_be_wasm_gd_dst(w0);
        const auto a0 = xa_air_inst_args(w0);
        return al_and(
          d0,
          [&]() -> AlVal {
            return (al_equal(al_get(uc, d0), int64_t{1}) &&
              al_equal(al_str(xa_air_inst_op(w0)), "l.val.bits") &&
              (xa_list_len(a0) == int64_t{1}) &&
              al_eq(xa_air_v_op_tag(al_head(a0)), al_sym("var")) &&
              al_equal(xa_air_v_op_arg1(al_head(a0)), sb) &&
              al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, asub)), al_sym("var")) &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, asub)), d0));
          }
        );
      } else {
        return (al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, asub)), al_sym("var")) &&
          al_equal(al_get(vbitsm, xa_air_v_op_arg1(al_nth(int64_t{0}, asub))), sb));
      }
    }();
    if (al_truthy(vw_ok) &&
      al_truthy(dsub) &&
      al_truthy(dcall) &&
      al_truthy(dne) &&
      al_equal(al_get(uc, dsub), int64_t{1}) &&
      al_equal(al_get(uc, dcall), int64_t{1}) &&
      al_equal(al_get(uc, dne), int64_t{1}) &&
      al_equal(al_str(xa_air_inst_op(wsub)), "l.sub") &&
      (xa_list_len(asub) == int64_t{2}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, asub)), al_sym("imm-i")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, asub)), int64_t{5}) &&
      al_equal(al_str(xa_air_inst_op(wcall)), "call.rt") &&
      (xa_list_len(acall) == int64_t{2}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, acall)), al_sym("imm-sym")) &&
      al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, acall))), "rt_w1d_vec_writable") &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, acall)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, acall)), dsub) &&
      al_equal(al_str(xa_air_inst_op(wne)), "l.ne") &&
      (xa_list_len(ane) == int64_t{2}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, ane)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, ane)), dcall) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, ane)), al_sym("imm-i")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, ane)), int64_t{0}) &&
      (xa_list_len(wta) == int64_t{3}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, wta)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, wta)), dne) &&
      al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, wta))) &&
      al_equal(al_nth(int64_t{1}, al_nth(int64_t{2}, wta)), bc_nm) &&
      al_is_null(al_nth(int64_t{2}, al_nth(int64_t{2}, wta)))) {
      return al_nth(int64_t{1}, al_nth(int64_t{1}, wta));
    } else {
      return nullptr;
    }
  }
}

/// Verify full `bw -> bcap -> bst -> jump j (sb [1])` body of a `strbuf-push-{byte,u16,u32,u64}` diamond; return `bcap-nm` or nil.
// local
[[nodiscard]] AlVal xa_be_wasm_dm_sbpush_body(auto bw_nm, auto bc_nm, auto k, auto sb, auto xv, auto j, auto ex, auto bmap, auto uc, auto icm, auto vbitsm, auto usarm, auto fixm) {
  const auto jb = al_get(bmap, j);
  const auto jps = al_if(al_is_null(jb), [&]() { return nullptr; }, [&]() { return xa_air_blk_params(jb); });
  const auto jp_ok = al_and(
    (!al_is_null(jb)),
    [&]() -> AlVal {
      return [&]() -> AlVal {
        if (al_is_null(ex)) {
          return (xa_list_len(jps) == int64_t{1});
        } else {
          return ((xa_list_len(jps) == int64_t{2}) &&
            al_equal(al_nth(int64_t{1}, al_nth(int64_t{1}, jps)), "i64") &&
            al_string_eq_at(al_head(al_nth(int64_t{1}, jps)), int64_t{0}, "pwf_"));
        }
      }();
    }
  );
  const auto bcap_nm = al_if(al_truthy(jp_ok), [&]() { return xa_be_wasm_dm_sbpush_own(al_get(bmap, bw_nm), bc_nm, sb, uc, vbitsm); }, [&]() { return nullptr; });
  const auto bc = al_if(al_is_null(bcap_nm), [&]() { return nullptr; }, [&]() { return al_get(bmap, bcap_nm); });
  const auto cni = [&]() -> AlVal {
    if (al_is_null(bc) ||
      al_is_pair(xa_air_blk_params(bc)) ||
      al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(bc), "handler"))) {
      return int64_t{-1};
    } else {
      return xa_air_v_ninsts(xa_air_blk_insts(bc));
    }
  }();
  const auto want_cni = ((k == int64_t{1}) ? int64_t{3} : int64_t{4});
  if (!(cni == want_cni)) {
    return nullptr;
  } else {
    const auto cis = xa_air_blk_insts(bc);
    const auto c0 = xa_air_v_inst_at(cis, int64_t{0});
    const auto c1 = xa_air_v_inst_at(cis, int64_t{1});
    const auto nr = xa_be_wasm_gd_dst(c0);
    const auto cap = xa_be_wasm_gd_dst(c1);
    const auto a0 = xa_air_inst_args(c0);
    const auto a1 = xa_air_inst_args(c1);
    const auto ctm = xa_air_blk_term(bc);
    const auto cta = al_if(((!al_is_null(ctm)) && al_equal(al_str(xa_air_term_op(ctm)), "br")), [&]() { return xa_air_term_args(ctm); }, [&]() { return nullptr; });
    const auto hdr_ok = al_and(
      nr,
      [&]() -> AlVal {
        return al_and(
          cap,
          [&]() -> AlVal {
            return (al_equal(al_get(uc, cap), int64_t{1}) &&
              al_equal(al_str(xa_air_inst_op(c0)), "l.load") &&
              (xa_list_len(a0) == int64_t{3}) &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a0)), "i64") &&
              al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a0)), al_sym("var")) &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a0)), sb) &&
              al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, a0)), al_sym("imm-i")) &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, a0)), int64_t{3}) &&
              al_equal(al_str(xa_air_inst_op(c1)), "l.load") &&
              (xa_list_len(a1) == int64_t{3}) &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a1)), "i64") &&
              al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a1)), al_sym("var")) &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a1)), sb) &&
              al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, a1)), al_sym("imm-i")) &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, a1)), int64_t{11}) &&
              (xa_list_len(cta) == int64_t{3}) &&
              al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, cta)), al_sym("var")) &&
              al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, cta))) &&
              al_equal(al_nth(int64_t{1}, al_nth(int64_t{2}, cta)), bc_nm) &&
              al_is_null(al_nth(int64_t{2}, al_nth(int64_t{2}, cta))));
          }
        );
      }
    );
    const auto cap_res = [&]() -> AlVal {
      if (!al_truthy(hdr_ok)) {
        return nullptr;
      } else if (k == int64_t{1}) {
        const auto c2 = xa_air_v_inst_at(cis, int64_t{2});
        const auto cc = xa_be_wasm_gd_dst(c2);
        const auto a2 = xa_air_inst_args(c2);
        if (al_truthy(cc) &&
          al_equal(al_get(uc, cc), int64_t{1}) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, cta)), cc) &&
          al_equal(al_str(xa_air_inst_op(c2)), "l.ult") &&
          (xa_list_len(a2) == int64_t{2}) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a2)), al_sym("var")) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a2)), nr) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a2)), al_sym("var")) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a2)), cap)) {
          return al_cons(true, nullptr);
        } else {
          return nullptr;
        }
      } else {
        const auto c2 = xa_air_v_inst_at(cis, int64_t{2});
        const auto c3 = xa_air_v_inst_at(cis, int64_t{3});
        const auto endr = xa_be_wasm_gd_dst(c2);
        const auto cc = xa_be_wasm_gd_dst(c3);
        const auto a2 = xa_air_inst_args(c2);
        const auto a3 = xa_air_inst_args(c3);
        if (al_truthy(endr) &&
          al_truthy(cc) &&
          al_equal(al_get(uc, cc), int64_t{1}) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, cta)), cc) &&
          al_equal(al_str(xa_air_inst_op(c2)), "l.add") &&
          (xa_list_len(a2) == int64_t{2}) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a2)), al_sym("var")) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a2)), nr) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a2)), al_sym("imm-i")) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a2)), k) &&
          al_equal(al_str(xa_air_inst_op(c3)), "l.ule") &&
          (xa_list_len(a3) == int64_t{2}) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a3)), al_sym("var")) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a3)), endr) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a3)), al_sym("var")) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a3)), cap)) {
          return al_cons(true, endr);
        } else {
          return nullptr;
        }
      }
    }();
    if ((!al_is_null(cap_res)) &&
      al_truthy(xa_be_wasm_dm_sbpush_store_p(
        al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{1}, cta))),
        sb,
        xv,
        nr,
        al_tail(cap_res),
        k,
        j,
        ex,
        uc,
        icm,
        vbitsm,
        usarm,
        fixm
      ))) {
      return bcap_nm;
    } else {
      return nullptr;
    }
  }
}

/// True when `i0`/`i1` are `sv = l.tc.load sandbox; cv = l.ne sv 2` with `cv == cn` and single uses.
// local
[[nodiscard]] AlVal xa_be_wasm_dm_sandbox_pair_p(auto i0, auto i1, auto cn, auto uc) {
  const auto sv = xa_be_wasm_gd_dst(i0);
  const auto cv = xa_be_wasm_gd_dst(i1);
  const auto a0 = xa_air_inst_args(i0);
  const auto a1 = xa_air_inst_args(i1);
  return al_and(
    sv,
    [&]() -> AlVal {
      return al_and(
        cv,
        [&]() -> AlVal {
          return (al_equal(cv, cn) &&
            al_equal(al_get(uc, sv), int64_t{1}) &&
            al_equal(al_get(uc, cv), int64_t{1}) &&
            al_equal(al_str(xa_air_inst_op(i0)), "l.tc.load") &&
            (xa_list_len(a0) == int64_t{2}) &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a0)), "i64") &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a0)), al_sym("imm-sym")) &&
            al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{1}, a0))), "sandbox") &&
            al_equal(al_str(xa_air_inst_op(i1)), "l.ne") &&
            (xa_list_len(a1) == int64_t{2}) &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a1)), al_sym("var")) &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a1)), sv) &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a1)), al_sym("imm-i")) &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a1)), int64_t{2}));
        }
      );
    }
  );
}

/// Match direct `(l.tc.load sandbox; l.ne 2; br bw bc)` or `pwf` `(l.eq pwf_* 0; br pwfb bcap)` strbuf-push diamond.
// local
[[nodiscard]] AlVal xa_be_wasm_dm_match_sbpush(auto insts, auto ni, auto cn, auto t1, auto f1, auto bmap, auto uc, auto icm, auto vbitsm, auto usarm, auto fixm) {
  const auto rtj = xa_be_wasm_dm_rt_jump(al_get(bmap, f1), uc);
  const auto k1 = al_if(al_is_null(rtj), [&]() { return int64_t{0}; }, [&]() { return xa_be_wasm_dm_sbpush_width(al_nth(int64_t{0}, rtj)); });
  if ((ni >= int64_t{2}) &&
    (k1 > int64_t{0}) &&
    (xa_list_len(al_nth(int64_t{1}, rtj)) == int64_t{2}) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, al_nth(int64_t{1}, rtj))), al_sym("var")) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, al_nth(int64_t{1}, rtj))), al_sym("var")) &&
    al_truthy(xa_be_wasm_dm_sandbox_pair_p(
      xa_air_v_inst_at(insts, al_fx_sub(ni, int64_t{2})),
      xa_air_v_inst_at(insts, al_fx_sub(ni, int64_t{1})),
      cn,
      uc
    )) &&
    (!(al_is_null(xa_be_wasm_dm_sbpush_body(
      t1,
      f1,
      k1,
      xa_air_v_op_arg1(al_nth(int64_t{0}, al_nth(int64_t{1}, rtj))),
      xa_air_v_op_arg1(al_nth(int64_t{1}, al_nth(int64_t{1}, rtj))),
      al_nth(int64_t{2}, rtj),
      al_nth(int64_t{3}, rtj),
      bmap,
      uc,
      icm,
      vbitsm,
      usarm,
      fixm
    ))))) {
    return al_cons(int64_t{2}, rtj);
  } else if ((ni >= int64_t{1}) &&
    al_truthy([&]() -> AlVal {
      const auto i0 = xa_air_v_inst_at(insts, al_fx_sub(ni, int64_t{1}));
      const auto pv = xa_be_wasm_gd_dst(i0);
      const auto a0 = xa_air_inst_args(i0);
      const auto pwfb = al_get(bmap, t1);
      return al_and(
        pv,
        [&]() -> AlVal {
          return (al_equal(pv, cn) &&
            al_equal(al_get(uc, pv), int64_t{1}) &&
            al_equal(al_str(xa_air_inst_op(i0)), "l.eq") &&
            (xa_list_len(a0) == int64_t{2}) &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a0)), al_sym("var")) &&
            al_string_eq_at(xa_air_v_op_arg1(al_nth(int64_t{0}, a0)), int64_t{0}, "pwf_") &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a0)), al_sym("imm-i")) &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a0)), int64_t{0}) &&
            (!al_is_null(pwfb)) &&
            al_is_null(xa_air_blk_params(pwfb)) &&
            (!(al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(pwfb), "handler")))) &&
            (xa_air_v_ninsts(xa_air_blk_insts(pwfb)) == int64_t{2}) &&
            (!al_is_null(xa_air_blk_term(pwfb))) &&
            al_equal(al_str(xa_air_term_op(xa_air_blk_term(pwfb))), "br"));
        }
      );
    }())) {
    const auto pwfb = al_get(bmap, t1);
    const auto pta = xa_air_term_args(xa_air_blk_term(pwfb));
    const auto p0 = xa_air_v_inst_at(xa_air_blk_insts(pwfb), int64_t{0});
    const auto p1 = xa_air_v_inst_at(xa_air_blk_insts(pwfb), int64_t{1});
    const auto pcn = [&]() -> AlVal {
      if ((xa_list_len(pta) == int64_t{3}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, pta)), al_sym("var")) &&
        al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, pta))) &&
        al_is_null(al_nth(int64_t{2}, al_nth(int64_t{2}, pta)))) {
        return xa_air_v_op_arg1(al_nth(int64_t{0}, pta));
      } else {
        return nullptr;
      }
    }();
    const auto rtj2 = al_if(al_is_null(pcn), [&]() { return nullptr; }, [&]() { return xa_be_wasm_dm_rt_jump(al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{2}, pta))), uc); });
    const auto k2 = al_if(al_is_null(rtj2), [&]() { return int64_t{0}; }, [&]() { return xa_be_wasm_dm_sbpush_width(al_nth(int64_t{0}, rtj2)); });
    if ((k2 > int64_t{0}) &&
      (xa_list_len(al_nth(int64_t{1}, rtj2)) == int64_t{2}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, al_nth(int64_t{1}, rtj2))), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, al_nth(int64_t{1}, rtj2))), al_sym("var")) &&
      al_truthy(xa_be_wasm_dm_sandbox_pair_p(p0, p1, pcn, uc)) &&
      al_equal(xa_be_wasm_dm_sbpush_body(
        al_nth(int64_t{1}, al_nth(int64_t{1}, pta)),
        al_nth(int64_t{1}, al_nth(int64_t{2}, pta)),
        k2,
        xa_air_v_op_arg1(al_nth(int64_t{0}, al_nth(int64_t{1}, rtj2))),
        xa_air_v_op_arg1(al_nth(int64_t{1}, al_nth(int64_t{1}, rtj2))),
        al_nth(int64_t{2}, rtj2),
        al_nth(int64_t{3}, rtj2),
        bmap,
        uc,
        icm,
        vbitsm,
        usarm,
        fixm
      ), f1)) {
      return al_cons(int64_t{1}, rtj2);
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Verify bounds-check block `bt` (`lr = l.load i64 v 3; bc = (k < lr); br bc load_blk trap_bounds`) for exact index `k >= 0`.
// local
[[nodiscard]] AlVal xa_be_wasm_dm_bounds_blk_p(auto bt, auto v, auto k, auto j, auto bmap, auto uc) {
  if (al_is_null(bt) ||
    al_is_pair(xa_air_blk_params(bt)) ||
    al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(bt), "handler")) ||
    (!(xa_air_v_ninsts(xa_air_blk_insts(bt)) == int64_t{2}))) {
    return nullptr;
  } else {
    const auto bis = xa_air_blk_insts(bt);
    const auto b0 = xa_air_v_inst_at(bis, int64_t{0});
    const auto b1 = xa_air_v_inst_at(bis, int64_t{1});
    const auto lr = xa_be_wasm_gd_dst(b0);
    const auto bc = xa_be_wasm_gd_dst(b1);
    const auto a0 = xa_air_inst_args(b0);
    const auto a1 = xa_air_inst_args(b1);
    const auto op1 = al_str(xa_air_inst_op(b1));
    const auto cmp_ok = ((xa_list_len(a1) == int64_t{2}) &&
      (((al_equal(op1, "l.ult") || al_equal(op1, "l.lt")) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a1)), al_sym("imm-i")) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a1)), k) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a1)), al_sym("var")) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a1)), lr)) ||
        ((al_equal(op1, "l.ugt") || al_equal(op1, "l.gt")) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a1)), al_sym("var")) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a1)), lr) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a1)), al_sym("imm-i")) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a1)), k))));
    const auto btm = xa_air_blk_term(bt);
    const auto bta = al_if(((!al_is_null(btm)) && al_equal(al_str(xa_air_term_op(btm)), "br")), [&]() { return xa_air_term_args(btm); }, [&]() { return nullptr; });
    const auto lj1 = [&]() -> AlVal {
      if ((xa_list_len(bta) == int64_t{3}) &&
        al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, bta))) &&
        al_is_null(al_nth(int64_t{2}, al_nth(int64_t{2}, bta)))) {
        return xa_be_wasm_dm_load_jump(al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{1}, bta))), uc);
      } else {
        return nullptr;
      }
    }();
    const auto eb = al_if(al_is_null(lj1), [&]() { return nullptr; }, [&]() { return al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{2}, bta))); });
    return al_and(
      lr,
      [&]() -> AlVal {
        return al_and(
          bc,
          [&]() -> AlVal {
            return al_and(
              cmp_ok,
              [&]() -> AlVal {
                return (al_equal(al_get(uc, lr), int64_t{1}) &&
                  al_equal(al_get(uc, bc), int64_t{1}) &&
                  al_equal(al_str(xa_air_inst_op(b0)), "l.load") &&
                  (xa_list_len(a0) == int64_t{3}) &&
                  al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a0)), "i64") &&
                  al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a0)), al_sym("var")) &&
                  al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a0)), v) &&
                  al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, a0)), al_sym("imm-i")) &&
                  al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, a0)), int64_t{3}) &&
                  al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, bta)), al_sym("var")) &&
                  al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, bta)), bc) &&
                  (!al_is_null(lj1)) &&
                  al_equal(al_nth(int64_t{0}, lj1), v) &&
                  al_equal(al_nth(int64_t{1}, lj1), al_fx_add(int64_t{11}, al_fx_mul(int64_t{8}, k))) &&
                  al_equal(al_nth(int64_t{2}, lj1), j) &&
                  (!al_is_null(eb)) &&
                  al_is_null(xa_air_blk_params(eb)) &&
                  (!(al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(eb), "handler")))) &&
                  (xa_air_v_ninsts(xa_air_blk_insts(eb)) == int64_t{0}) &&
                  (!al_is_null(xa_air_blk_term(eb))) &&
                  al_equal(al_str(xa_air_term_op(xa_air_blk_term(eb))), "trap") &&
                  (xa_list_len(xa_air_term_args(xa_air_blk_term(eb))) == int64_t{1}) &&
                  al_equal(al_str(xa_air_v_op_arg1(al_head(xa_air_term_args(xa_air_blk_term(eb))))), "bounds"));
              }
            );
          }
        );
      }
    );
  }
}

/// Verify `b120 -> b152 -> {braw-nm, bc-nm}` raw-struct subtag dispatch on `sv`; return `braw-nm` or nil.
// local
[[nodiscard]] AlVal xa_be_wasm_dm_raw_sub_chain(auto f1, auto sv, auto bc_nm, auto bmap, auto uc) {
  const auto m120 = xa_be_wasm_dm_eq_br(al_get(bmap, f1), sv, int64_t{120}, uc);
  if (al_is_null(m120)) {
    return nullptr;
  } else {
    const auto braw_nm = al_nth(int64_t{1}, m120);
    const auto m152 = xa_be_wasm_dm_eq_br(al_get(bmap, al_nth(int64_t{2}, m120)), sv, int64_t{152}, uc);
    if ((!al_is_null(m152)) &&
      al_equal(al_nth(int64_t{1}, m152), braw_nm) &&
      al_equal(al_nth(int64_t{2}, m152), bc_nm)) {
      return braw_nm;
    } else {
      return nullptr;
    }
  }
}

/// Match full `tag==5 -> sub==104[/120/152] -> [bounds] -> load` vs `cold rt_b_vec_ref` / `rt_b_vec_len`; return `(list rnm args j nil)` or nil.
// local
[[nodiscard]] AlVal xa_be_wasm_dm_match_tag5_vec(auto v, auto bsub_nm, auto bc_nm, auto bmap, auto uc, auto icm) {
  const auto rtj = xa_be_wasm_dm_rt_jump(al_get(bmap, bc_nm), uc);
  const auto rnm = al_if(al_is_null(rtj), [&]() { return ""; }, [&]() { return al_nth(int64_t{0}, rtj); });
  const auto ra = al_if(al_is_null(rtj), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{1}, rtj); });
  const auto j = al_if(al_is_null(rtj), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{2}, rtj); });
  const auto bsub = al_get(bmap, bsub_nm);
  if (al_is_null(rtj) ||
    (!(al_is_null(al_nth(int64_t{3}, rtj)))) ||
    al_is_null(bsub) ||
    al_is_pair(xa_air_blk_params(bsub)) ||
    al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(bsub), "handler")) ||
    (!(xa_air_v_ninsts(xa_air_blk_insts(bsub)) == int64_t{3})) ||
    al_is_null(xa_air_blk_term(bsub)) ||
    (!(al_equal(al_str(xa_air_term_op(xa_air_blk_term(bsub))), "br"))) ||
    (!al_is_pair(ra)) ||
    (!(al_eq(xa_air_v_op_tag(al_head(ra)), al_sym("var")))) ||
    (!(al_equal(xa_air_v_op_arg1(al_head(ra)), v)))) {
    return nullptr;
  } else {
    const auto is = xa_air_blk_insts(bsub);
    const auto ta = xa_air_term_args(xa_air_blk_term(bsub));
    const auto i0 = xa_air_v_inst_at(is, int64_t{0});
    const auto i1 = xa_air_v_inst_at(is, int64_t{1});
    const auto i2 = xa_air_v_inst_at(is, int64_t{2});
    const auto hv = xa_be_wasm_gd_dst(i0);
    const auto sv = xa_be_wasm_gd_dst(i1);
    const auto c1 = xa_be_wasm_gd_dst(i2);
    const auto a0 = xa_air_inst_args(i0);
    const auto a1 = xa_air_inst_args(i1);
    const auto a2 = xa_air_inst_args(i2);
    const auto ok_hdr = al_and(
      hv,
      [&]() -> AlVal {
        return al_and(
          sv,
          [&]() -> AlVal {
            return al_and(
              c1,
              [&]() -> AlVal {
                return (al_equal(al_get(uc, c1), int64_t{1}) &&
                  al_equal(al_str(xa_air_inst_op(i0)), "l.load") &&
                  (xa_list_len(a0) == int64_t{3}) &&
                  al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a0)), "i64") &&
                  al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a0)), al_sym("var")) &&
                  al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a0)), v) &&
                  al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, a0)), al_sym("imm-i")) &&
                  al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, a0)), int64_t{-5}) &&
                  al_equal(al_str(xa_air_inst_op(i1)), "l.and") &&
                  (xa_list_len(a1) == int64_t{2}) &&
                  al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a1)), al_sym("var")) &&
                  al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a1)), hv) &&
                  al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a1)), al_sym("imm-i")) &&
                  al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a1)), int64_t{248}) &&
                  al_equal(al_str(xa_air_inst_op(i2)), "l.eq") &&
                  (xa_list_len(a2) == int64_t{2}) &&
                  al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a2)), al_sym("var")) &&
                  al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a2)), sv) &&
                  al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a2)), al_sym("imm-i")) &&
                  al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a2)), int64_t{104}) &&
                  (xa_list_len(ta) == int64_t{3}) &&
                  al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, ta)), al_sym("var")) &&
                  al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, ta)), c1) &&
                  al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, ta))) &&
                  al_is_null(al_nth(int64_t{2}, al_nth(int64_t{2}, ta))));
              }
            );
          }
        );
      }
    );
    const auto t1 = al_if(al_truthy(ok_hdr), [&]() { return al_nth(int64_t{1}, al_nth(int64_t{1}, ta)); }, [&]() { return nullptr; });
    const auto f1 = al_if(al_truthy(ok_hdr), [&]() { return al_nth(int64_t{1}, al_nth(int64_t{2}, ta)); }, [&]() { return nullptr; });
    if (!al_truthy(ok_hdr)) {
      return nullptr;
    } else if (al_equal(rnm, "rt_b_vec_len") &&
      (xa_list_len(ra) == int64_t{1}) &&
      al_equal(al_get(uc, hv), int64_t{2}) &&
      al_equal(al_get(uc, sv), int64_t{3})) {
      const auto braw_nm = xa_be_wasm_dm_raw_sub_chain(f1, sv, bc_nm, bmap, uc);
      if ((!al_is_null(braw_nm)) &&
        al_truthy(xa_be_wasm_dm_veclen_arms_p(al_get(bmap, t1), al_get(bmap, braw_nm), v, hv, j, uc))) {
        return rtj;
      } else {
        return nullptr;
      }
    } else if (al_equal(rnm, "rt_b_vec_ref") &&
      (xa_list_len(ra) == int64_t{2}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, ra)), al_sym("var"))) {
      const auto k0 = al_get(icm, xa_air_v_op_arg1(al_nth(int64_t{1}, ra)));
      const auto k = al_if(((!al_is_null(k0)) && (k0 >= int64_t{0})), [&]() { return k0; }, [&]() { return nullptr; });
      const auto bt = al_get(bmap, t1);
      const auto lj0 = al_if(al_is_null(k), [&]() { return nullptr; }, [&]() { return xa_be_wasm_dm_load_jump(bt, uc); });
      const auto t_ok = al_and(
        (!al_is_null(k)),
        [&]() -> AlVal {
          return al_or(
            ((!al_is_null(lj0)) &&
              al_equal(al_nth(int64_t{0}, lj0), v) &&
              al_equal(al_nth(int64_t{1}, lj0), al_fx_add(int64_t{11}, al_fx_mul(int64_t{8}, k))) &&
              al_equal(al_nth(int64_t{2}, lj0), j)),
            [&]() -> AlVal {
              return xa_be_wasm_dm_bounds_blk_p(bt, v, k, j, bmap, uc);
            }
          );
        }
      );
      if (!al_truthy(t_ok)) {
        return nullptr;
      } else if (al_equal(f1, bc_nm) &&
        al_equal(al_get(uc, hv), int64_t{1}) &&
        al_equal(al_get(uc, sv), int64_t{1})) {
        if (k == int64_t{1}) {
          return al_list("rt_wasm_vref1", al_list(al_head(ra)), j, nullptr);
        } else {
          return rtj;
        }
      } else if ((k == int64_t{0}) &&
        al_equal(al_get(uc, hv), int64_t{1}) &&
        al_equal(al_get(uc, sv), int64_t{3})) {
        const auto braw_nm = xa_be_wasm_dm_raw_sub_chain(f1, sv, bc_nm, bmap, uc);
        const auto ljr = al_if(al_is_null(braw_nm), [&]() { return nullptr; }, [&]() { return xa_be_wasm_dm_load_jump(al_get(bmap, braw_nm), uc); });
        if ((!al_is_null(ljr)) &&
          al_equal(al_nth(int64_t{0}, ljr), v) &&
          al_equal(al_nth(int64_t{1}, ljr), int64_t{3}) &&
          al_equal(al_nth(int64_t{2}, ljr), j)) {
          return rtj;
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// Construct rewritten block ending with `(= (rv val) (call.rt (sym rnm) args...))` and `(jump (blk-ref j (rv . extra)))`.
// local
[[nodiscard]] AlVal xa_be_wasm_dm_mk_blk(auto b, auto p0, auto rv, auto rnm, auto args, auto j, auto ex, auto tsrc) {
  const auto p1 = al_cons(xa_air_mk_inst(
    al_list(al_list(rv, "val")),
    "call.rt",
    al_cons(al_list(al_sym("imm-sym"), rnm), args),
    nullptr,
    tsrc,
    nullptr
  ), p0);
  return xa_air_mk_blk(
    xa_air_blk_id(b),
    xa_air_blk_name(b),
    xa_air_blk_params(b),
    xa_air_list_to_vec(al_reverse(p1)),
    xa_air_mk_term(
      "jump",
      al_list(al_list(al_sym("blk-ref"), j, al_cons(al_list(al_sym("var"), rv), ex))),
      tsrc,
      nullptr
    ),
    xa_air_blk_attrs(b)
  );
}

/// Pass 1 of diamond outlining: collapse fast `vref`/`vref0`, full `vec-ref`/`vec-len`, and `strbuf-push-*` diamonds.
// local
[[nodiscard]] AlVal xa_be_wasm_dm_pass1(auto blks, auto bi, auto nb, auto bmap, auto uc, auto icm, auto s104m, auto vbitsm, auto usarm, auto fixm, auto vt, auto nid, auto acc) {
  if (bi >= nb) {
    return al_list(xa_air_list_to_vec(al_reverse(acc)), vt, nid);
  } else {
    const auto b = xa_air_v_blk_at(blks, bi);
    const auto insts = xa_air_blk_insts(b);
    const auto ni = xa_air_v_ninsts(insts);
    const auto tm = xa_air_blk_term(b);
    const auto ta = al_if(((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "br")), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
    const auto br_ok = ((xa_list_len(ta) == int64_t{3}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, ta)), al_sym("var")) &&
      al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, ta))) &&
      al_is_null(al_nth(int64_t{2}, al_nth(int64_t{2}, ta))));
    const auto cn = al_if(al_truthy(br_ok), [&]() { return xa_air_v_op_arg1(al_nth(int64_t{0}, ta)); }, [&]() { return nullptr; });
    const auto t1 = al_if(al_truthy(br_ok), [&]() { return al_nth(int64_t{1}, al_nth(int64_t{1}, ta)); }, [&]() { return nullptr; });
    const auto f1 = al_if(al_truthy(br_ok), [&]() { return al_nth(int64_t{1}, al_nth(int64_t{2}, ta)); }, [&]() { return nullptr; });
    const auto tsrc = al_if(al_is_null(tm), [&]() { return nullptr; }, [&]() { return xa_air_term_src(tm); });
    const auto sbm = al_if(al_truthy(br_ok), [&]() { return xa_be_wasm_dm_match_sbpush(insts, ni, cn, t1, f1, bmap, uc, icm, vbitsm, usarm, fixm); }, [&]() { return nullptr; });
    const auto tt = al_if((al_truthy(br_ok) && al_is_null(sbm)), [&]() { return xa_be_wasm_gd_tag_tail(insts, ni); }, [&]() { return nullptr; });
    const auto t5m = [&]() -> AlVal {
      if ((!al_is_null(tt)) &&
        al_equal(al_nth(int64_t{3}, tt), cn) &&
        (al_nth(int64_t{4}, tt) == int64_t{5})) {
        return xa_be_wasm_dm_match_tag5_vec(al_nth(int64_t{0}, tt), t1, f1, bmap, uc, icm);
      } else {
        return nullptr;
      }
    }();
    const auto lj1 = al_if((al_truthy(br_ok) && al_is_null(sbm) && al_is_null(t5m)), [&]() { return xa_be_wasm_dm_load_jump(al_get(bmap, t1), uc); }, [&]() { return nullptr; });
    const auto rtj = al_if((!al_is_null(lj1)), [&]() { return xa_be_wasm_dm_rt_jump(al_get(bmap, f1), uc); }, [&]() { return nullptr; });
    const auto lj2 = al_if(((!al_is_null(lj1)) && al_is_null(rtj)), [&]() { return xa_be_wasm_dm_load_jump(al_get(bmap, f1), uc); }, [&]() { return nullptr; });
    const auto rv = al_cat("__wdm_", al_str(nid));
    if (!al_is_null(sbm)) {
      return xa_be_wasm_dm_pass1(
        blks,
        al_fx_add(bi, int64_t{1}),
        nb,
        bmap,
        uc,
        icm,
        s104m,
        vbitsm,
        usarm,
        fixm,
        al_put(vt, rv, al_list(rv, "val", nullptr)),
        al_fx_add(nid, int64_t{1}),
        al_cons(xa_be_wasm_dm_mk_blk(
          b,
          xa_be_wasm_gd_prefix_rev(
            insts,
            int64_t{0},
            al_fx_sub(ni, al_nth(int64_t{0}, sbm)),
            nullptr
          ),
          rv,
          al_nth(int64_t{1}, sbm),
          al_nth(int64_t{2}, sbm),
          al_nth(int64_t{3}, sbm),
          al_nth(int64_t{4}, sbm),
          tsrc
        ), acc)
      );
    } else if (!al_is_null(t5m)) {
      const auto p0 = xa_be_wasm_gd_keep_tail(
        insts,
        ni,
        al_nth(int64_t{1}, tt),
        al_nth(int64_t{2}, tt),
        al_nth(int64_t{3}, tt),
        uc,
        xa_be_wasm_gd_prefix_rev(insts, int64_t{0}, al_fx_sub(ni, int64_t{3}), nullptr)
      );
      return xa_be_wasm_dm_pass1(
        blks,
        al_fx_add(bi, int64_t{1}),
        nb,
        bmap,
        uc,
        icm,
        s104m,
        vbitsm,
        usarm,
        fixm,
        al_put(vt, rv, al_list(rv, "val", nullptr)),
        al_fx_add(nid, int64_t{1}),
        al_cons(xa_be_wasm_dm_mk_blk(
          b,
          p0,
          rv,
          al_nth(int64_t{0}, t5m),
          al_nth(int64_t{1}, t5m),
          al_nth(int64_t{2}, t5m),
          nullptr,
          tsrc
        ), acc)
      );
    } else if ((!al_is_null(lj1)) &&
      (!al_is_null(rtj)) &&
      al_is_null(al_nth(int64_t{3}, rtj)) &&
      al_equal(al_get(s104m, cn), al_nth(int64_t{0}, lj1)) &&
      al_equal(al_nth(int64_t{0}, rtj), "rt_b_vec_ref") &&
      (xa_list_len(al_nth(int64_t{1}, rtj)) == int64_t{2}) &&
      al_eq(xa_air_v_op_tag(al_head(al_nth(int64_t{1}, rtj))), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_head(al_nth(int64_t{1}, rtj))), al_nth(int64_t{0}, lj1)) &&
      al_equal(al_nth(int64_t{2}, rtj), al_nth(int64_t{2}, lj1)) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, al_nth(int64_t{1}, rtj))), al_sym("var")) &&
      al_truthy([&]() -> AlVal {
        const auto k = al_get(icm, xa_air_v_op_arg1(al_nth(int64_t{1}, al_nth(int64_t{1}, rtj))));
        return ((!al_is_null(k)) &&
          (k >= int64_t{1}) &&
          al_equal(al_nth(int64_t{1}, lj1), al_fx_add(int64_t{11}, al_fx_mul(int64_t{8}, k))));
      }())) {
      const auto k = al_get(icm, xa_air_v_op_arg1(al_nth(int64_t{1}, al_nth(int64_t{1}, rtj))));
      return xa_be_wasm_dm_pass1(
        blks,
        al_fx_add(bi, int64_t{1}),
        nb,
        bmap,
        uc,
        icm,
        s104m,
        vbitsm,
        usarm,
        fixm,
        al_put(vt, rv, al_list(rv, "val", nullptr)),
        al_fx_add(nid, int64_t{1}),
        al_cons(xa_be_wasm_dm_mk_blk(
          b,
          xa_be_wasm_gd_prefix_rev(insts, int64_t{0}, ni, nullptr),
          rv,
          ((k == int64_t{1}) ? "rt_wasm_vref1" : "rt_b_vec_ref"),
          al_if((k == int64_t{1}), [&]() { return al_list(al_head(al_nth(int64_t{1}, rtj))); }, [&]() { return al_nth(int64_t{1}, rtj); }),
          al_nth(int64_t{2}, lj1),
          nullptr,
          tsrc
        ), acc)
      );
    } else if ((!al_is_null(lj1)) &&
      (!al_is_null(lj2)) &&
      al_equal(al_nth(int64_t{0}, lj1), al_get(s104m, cn)) &&
      al_equal(al_nth(int64_t{0}, lj2), al_nth(int64_t{0}, lj1)) &&
      al_equal(al_nth(int64_t{2}, lj1), al_nth(int64_t{2}, lj2)) &&
      al_equal(al_nth(int64_t{1}, lj1), int64_t{11}) &&
      al_equal(al_nth(int64_t{1}, lj2), int64_t{3})) {
      return xa_be_wasm_dm_pass1(
        blks,
        al_fx_add(bi, int64_t{1}),
        nb,
        bmap,
        uc,
        icm,
        s104m,
        vbitsm,
        usarm,
        fixm,
        al_put(vt, rv, al_list(rv, "val", nullptr)),
        al_fx_add(nid, int64_t{1}),
        al_cons(xa_be_wasm_dm_mk_blk(
          b,
          xa_be_wasm_gd_prefix_rev(insts, int64_t{0}, ni, nullptr),
          rv,
          "rt_wasm_vref0",
          al_list(al_list(al_sym("var"), al_nth(int64_t{0}, lj1))),
          al_nth(int64_t{2}, lj1),
          nullptr,
          tsrc
        ), acc)
      );
    } else {
      return xa_be_wasm_dm_pass1(
        blks,
        al_fx_add(bi, int64_t{1}),
        nb,
        bmap,
        uc,
        icm,
        s104m,
        vbitsm,
        usarm,
        fixm,
        vt,
        nid,
        al_cons(b, acc)
      );
    }
  }
}

/// Pass 2 of diamond outlining: collapse known-vec `sub == 104` `vec-len` diamonds once `is104` has no external uses.
// local
[[nodiscard]] AlVal xa_be_wasm_dm_pass2(auto blks, auto bi, auto nb, auto bmap, auto uc, auto vt, auto nid, auto acc) {
  if (bi >= nb) {
    return al_list(xa_air_list_to_vec(al_reverse(acc)), vt, nid);
  } else {
    const auto b = xa_air_v_blk_at(blks, bi);
    const auto insts = xa_air_blk_insts(b);
    const auto ni = xa_air_v_ninsts(insts);
    const auto tm = xa_air_blk_term(b);
    const auto ta = al_if(((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "br")), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
    const auto hit = [&]() -> AlVal {
      if ((ni >= int64_t{3}) &&
        (xa_list_len(ta) == int64_t{3}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, ta)), al_sym("var")) &&
        al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, ta))) &&
        al_is_null(al_nth(int64_t{2}, al_nth(int64_t{2}, ta)))) {
        const auto i0 = xa_air_v_inst_at(insts, al_fx_sub(ni, int64_t{3}));
        const auto i1 = xa_air_v_inst_at(insts, al_fx_sub(ni, int64_t{2}));
        const auto i2 = xa_air_v_inst_at(insts, al_fx_sub(ni, int64_t{1}));
        const auto hv = xa_be_wasm_gd_dst(i0);
        const auto sv = xa_be_wasm_gd_dst(i1);
        const auto c1 = xa_be_wasm_gd_dst(i2);
        const auto a0 = xa_air_inst_args(i0);
        const auto a1 = xa_air_inst_args(i1);
        const auto a2 = xa_air_inst_args(i2);
        const auto b104 = al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{1}, ta)));
        const auto braw = al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{2}, ta)));
        const auto j = [&]() -> AlVal {
          if ((!al_is_null(b104)) &&
            (!al_is_null(xa_air_blk_term(b104))) &&
            al_equal(al_str(xa_air_term_op(xa_air_blk_term(b104))), "jump")) {
            return al_nth(int64_t{1}, al_head(xa_air_term_args(xa_air_blk_term(b104))));
          } else {
            return nullptr;
          }
        }();
        if (al_truthy(hv) &&
          al_truthy(sv) &&
          al_truthy(c1) &&
          al_truthy(j) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, ta)), c1) &&
          al_equal(al_get(uc, hv), int64_t{2}) &&
          al_equal(al_get(uc, sv), int64_t{1}) &&
          al_equal(al_get(uc, c1), int64_t{1}) &&
          al_equal(al_str(xa_air_inst_op(i0)), "l.load") &&
          (xa_list_len(a0) == int64_t{3}) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a0)), "i64") &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a0)), al_sym("var")) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, a0)), al_sym("imm-i")) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, a0)), int64_t{-5}) &&
          al_equal(al_str(xa_air_inst_op(i1)), "l.and") &&
          (xa_list_len(a1) == int64_t{2}) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a1)), al_sym("var")) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a1)), hv) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a1)), al_sym("imm-i")) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a1)), int64_t{248}) &&
          al_equal(al_str(xa_air_inst_op(i2)), "l.eq") &&
          (xa_list_len(a2) == int64_t{2}) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a2)), al_sym("var")) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a2)), sv) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a2)), al_sym("imm-i")) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a2)), int64_t{104}) &&
          al_truthy(xa_be_wasm_dm_veclen_arms_p(
            b104,
            braw,
            xa_air_v_op_arg1(al_nth(int64_t{1}, a0)),
            hv,
            j,
            uc
          ))) {
          return al_cons(xa_air_v_op_arg1(al_nth(int64_t{1}, a0)), j);
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    }();
    if (!al_is_null(hit)) {
      const auto rv = al_cat("__wdm_", al_str(nid));
      return xa_be_wasm_dm_pass2(
        blks,
        al_fx_add(bi, int64_t{1}),
        nb,
        bmap,
        uc,
        al_put(vt, rv, al_list(rv, "val", nullptr)),
        al_fx_add(nid, int64_t{1}),
        al_cons(xa_be_wasm_dm_mk_blk(
          b,
          xa_be_wasm_gd_prefix_rev(insts, int64_t{0}, al_fx_sub(ni, int64_t{3}), nullptr),
          rv,
          "rt_b_vec_len",
          al_list(al_list(al_sym("var"), al_head(hit))),
          al_tail(hit),
          nullptr,
          xa_air_term_src(tm)
        ), acc)
      );
    } else {
      return xa_be_wasm_dm_pass2(
        blks,
        al_fx_add(bi, int64_t{1}),
        nb,
        bmap,
        uc,
        vt,
        nid,
        al_cons(b, acc)
      );
    }
  }
}

/// Apply compact Wasm32 fast/slow diamond outlining across all functions in `fns`.
[[nodiscard]] AlVal xa_be_wasm_diet_diamonds_fns(auto fns, auto acc) {
  if (al_is_null(fns)) {
    return al_reverse(acc);
  } else {
    const auto fn = al_head(fns);
    const auto blks0 = xa_air_fn_blocks(fn);
    const auto nb = xa_air_v_nblks(blks0);
    return xa_be_wasm_diet_diamonds_fns(
      al_tail(fns),
      al_cons([&]() -> AlVal {
        if (nb <= int64_t{1}) {
          return fn;
        } else {
          const auto sc0 = xa_be_wasm_gd_scan_blks(blks0, int64_t{0}, nb, AlMap{}, AlMap{});
          const auto dm0 = xa_be_wasm_dm_scan_blks(
            blks0,
            int64_t{0},
            nb,
            AlMap{},
            AlMap{},
            AlMap{},
            AlMap{},
            AlMap{},
            AlMap{},
            AlMap{}
          );
          const auto vt0 = [&]() -> AlVal {
            const auto v = xa_air_fn_valtbl(fn);
            if (al_is_null(v)) {
              return AlMap{};
            } else {
              return v;
            }
          }();
          const auto r1 = xa_be_wasm_dm_pass1(
            blks0,
            int64_t{0},
            nb,
            al_head(sc0),
            al_tail(sc0),
            al_nth(int64_t{0}, dm0),
            al_nth(int64_t{3}, dm0),
            al_nth(int64_t{4}, dm0),
            al_nth(int64_t{5}, dm0),
            al_nth(int64_t{6}, dm0),
            vt0,
            int64_t{0},
            nullptr
          );
          const auto sc1 = xa_be_wasm_gd_scan_blks(al_nth(int64_t{0}, r1), int64_t{0}, nb, AlMap{}, AlMap{});
          const auto r2 = xa_be_wasm_dm_pass2(
            al_nth(int64_t{0}, r1),
            int64_t{0},
            nb,
            al_head(sc1),
            al_tail(sc1),
            al_nth(int64_t{1}, r1),
            al_nth(int64_t{2}, r1),
            nullptr
          );
          return xa_air_mk_fn(
            xa_air_fn_name(fn),
            xa_air_fn_params(fn),
            xa_air_fn_rets(fn),
            xa_air_fn_effects(fn),
            xa_air_fn_caps(fn),
            al_nth(int64_t{0}, r2),
            al_nth(int64_t{1}, r2),
            xa_air_fn_valord(fn),
            xa_air_fn_blkidx(fn),
            xa_air_fn_attrs(fn)
          );
        }
      }(), acc)
    );
  }
}

/// AIR fixture (part A) with negative diamond/bounds/strbuf/veclen counterexamples that MUST NOT outline.
// local
[[nodiscard]] AlVal xa_be_wasm_diet_neg_fixture_a() {
  return sexp(
    al_sym("air-module"),
    al_sym("wasmdietnega"),
    sexp(
      al_sym("func"),
      al_sym("neg_stricter_bounds"),
      sexp(sexp(al_sym("v"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("attrs"),
        sexp(
          al_sym("effects"),
          al_sym("read"),
          al_sym("write"),
          al_sym("alloc"),
          al_sym("move"),
          al_sym("hp"),
          al_sym("trap"),
          al_sym("div"),
          al_sym("noreturn")
        ),
        sexp(al_sym("caps"))
      ),
      sexp(
        al_sym("block"),
        al_sym("entry"),
        sexp(sexp(al_sym("v"), al_sym("val"))),
        sexp(
          al_sym("="),
          sexp(al_sym("c1"), al_sym("val")),
          sexp(al_sym("h.const"), sexp(al_sym("i"), int64_t{1}))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("w"), al_sym("i64")),
          sexp(al_sym("l.val.bits"), al_sym("v"))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("tg"), al_sym("i64")),
          sexp(al_sym("l.and"), al_sym("w"), sexp(al_sym("i"), int64_t{7}))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("is5"), al_sym("b1")),
          sexp(al_sym("l.eq"), al_sym("tg"), sexp(al_sym("i"), int64_t{5}))
        ),
        sexp(al_sym("br"), al_sym("is5"), al_sym("bsub"), al_sym("bc"))
      ),
      sexp(
        al_sym("block"),
        al_sym("bsub"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("h"), al_sym("i64")),
          sexp(
            al_sym("l.load"),
            sexp(al_sym("type"), al_sym("i64")),
            al_sym("v"),
            sexp(al_sym("i"), int64_t{-5})
          )
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("s"), al_sym("i64")),
          sexp(al_sym("l.and"), al_sym("h"), sexp(al_sym("i"), int64_t{248}))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("i104"), al_sym("b1")),
          sexp(al_sym("l.eq"), al_sym("s"), sexp(al_sym("i"), int64_t{104}))
        ),
        sexp(al_sym("br"), al_sym("i104"), al_sym("bt"), al_sym("bc"))
      ),
      sexp(
        al_sym("block"),
        al_sym("bt"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("ln"), al_sym("i64")),
          sexp(
            al_sym("l.load"),
            sexp(al_sym("type"), al_sym("i64")),
            al_sym("v"),
            sexp(al_sym("i"), int64_t{3})
          )
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("ok"), al_sym("b1")),
          sexp(al_sym("l.ult"), sexp(al_sym("i"), int64_t{2}), al_sym("ln"))
        ),
        sexp(al_sym("br"), al_sym("ok"), al_sym("bld"), al_sym("btr"))
      ),
      sexp(
        al_sym("block"),
        al_sym("bld"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("r"), al_sym("val")),
          sexp(
            al_sym("l.load"),
            sexp(al_sym("type"), al_sym("val")),
            al_sym("v"),
            sexp(al_sym("i"), int64_t{19})
          )
        ),
        sexp(al_sym("jump"), al_sym("bj"), al_sym("r"))
      ),
      sexp(
        al_sym("block"),
        al_sym("btr"),
        nullptr,
        sexp(al_sym("trap"), sexp(al_sym("sym"), al_sym("bounds")))
      ),
      sexp(
        al_sym("block"),
        al_sym("bc"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("r2"), al_sym("val")),
          sexp(
            al_sym("call.rt"),
            sexp(al_sym("sym"), al_sym("rt_b_vec_ref")),
            al_sym("v"),
            al_sym("c1")
          )
        ),
        sexp(al_sym("jump"), al_sym("bj"), al_sym("r2"))
      ),
      sexp(
        al_sym("block"),
        al_sym("bj"),
        sexp(sexp(al_sym("res"), al_sym("val"))),
        sexp(al_sym("ret"), al_sym("res"))
      )
    ),
    sexp(
      al_sym("func"),
      al_sym("neg_k1_unrel"),
      sexp(sexp(al_sym("v"), al_sym("val")), sexp(al_sym("p"), al_sym("b1"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("attrs"),
        sexp(
          al_sym("effects"),
          al_sym("read"),
          al_sym("write"),
          al_sym("alloc"),
          al_sym("move"),
          al_sym("hp"),
          al_sym("trap"),
          al_sym("div"),
          al_sym("noreturn")
        ),
        sexp(al_sym("caps"))
      ),
      sexp(
        al_sym("block"),
        al_sym("entry"),
        sexp(sexp(al_sym("v"), al_sym("val")), sexp(al_sym("p"), al_sym("b1"))),
        sexp(
          al_sym("="),
          sexp(al_sym("c1"), al_sym("val")),
          sexp(al_sym("h.const"), sexp(al_sym("i"), int64_t{1}))
        ),
        sexp(al_sym("br"), al_sym("p"), al_sym("bld"), al_sym("bc"))
      ),
      sexp(
        al_sym("block"),
        al_sym("bld"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("r"), al_sym("val")),
          sexp(
            al_sym("l.load"),
            sexp(al_sym("type"), al_sym("val")),
            al_sym("v"),
            sexp(al_sym("i"), int64_t{19})
          )
        ),
        sexp(al_sym("jump"), al_sym("bj"), al_sym("r"))
      ),
      sexp(
        al_sym("block"),
        al_sym("bc"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("r2"), al_sym("val")),
          sexp(
            al_sym("call.rt"),
            sexp(al_sym("sym"), al_sym("rt_b_vec_ref")),
            al_sym("v"),
            al_sym("c1")
          )
        ),
        sexp(al_sym("jump"), al_sym("bj"), al_sym("r2"))
      ),
      sexp(
        al_sym("block"),
        al_sym("bj"),
        sexp(sexp(al_sym("res"), al_sym("val"))),
        sexp(al_sym("ret"), al_sym("res"))
      )
    ),
    sexp(
      al_sym("func"),
      al_sym("neg_veclen_2arg"),
      sexp(sexp(al_sym("v"), al_sym("val")), sexp(al_sym("ex"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), sexp(al_sym("effects"), al_sym("read")), sexp(al_sym("caps"))),
      sexp(
        al_sym("block"),
        al_sym("entry"),
        sexp(sexp(al_sym("v"), al_sym("val")), sexp(al_sym("ex"), al_sym("i64"))),
        sexp(
          al_sym("="),
          sexp(al_sym("h"), al_sym("i64")),
          sexp(
            al_sym("l.load"),
            sexp(al_sym("type"), al_sym("i64")),
            al_sym("v"),
            sexp(al_sym("i"), int64_t{-5})
          )
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("s"), al_sym("i64")),
          sexp(al_sym("l.and"), al_sym("h"), sexp(al_sym("i"), int64_t{248}))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("i104"), al_sym("b1")),
          sexp(al_sym("l.eq"), al_sym("s"), sexp(al_sym("i"), int64_t{104}))
        ),
        sexp(al_sym("br"), al_sym("i104"), al_sym("b104"), al_sym("braw"))
      ),
      sexp(
        al_sym("block"),
        al_sym("b104"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("d0"), al_sym("i64")),
          sexp(
            al_sym("l.load"),
            sexp(al_sym("type"), al_sym("i64")),
            al_sym("v"),
            sexp(al_sym("i"), int64_t{3})
          )
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("d1"), al_sym("i64")),
          sexp(al_sym("l.shl"), al_sym("d0"), sexp(al_sym("i"), int64_t{3}))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("d2"), al_sym("val")),
          sexp(al_sym("l.fix.word"), al_sym("d1"))
        ),
        sexp(al_sym("jump"), al_sym("bj"), al_sym("d2"), al_sym("ex"))
      ),
      sexp(
        al_sym("block"),
        al_sym("braw"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("e0"), al_sym("i64")),
          sexp(al_sym("l.shr"), al_sym("h"), sexp(al_sym("i"), int64_t{8}))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("e1"), al_sym("i64")),
          sexp(al_sym("l.sub"), al_sym("e0"), sexp(al_sym("i"), int64_t{8}))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("e2"), al_sym("val")),
          sexp(al_sym("l.fix.word"), al_sym("e1"))
        ),
        sexp(al_sym("jump"), al_sym("bj"), al_sym("e2"), al_sym("ex"))
      ),
      sexp(
        al_sym("block"),
        al_sym("bj"),
        sexp(sexp(al_sym("res"), al_sym("val")), sexp(al_sym("y"), al_sym("i64"))),
        sexp(al_sym("ret"), al_sym("res"))
      )
    ),
    sexp(
      al_sym("func"),
      al_sym("neg_sb_extra"),
      sexp(sexp(al_sym("sb"), al_sym("val")), sexp(al_sym("x"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("attrs"),
        sexp(
          al_sym("effects"),
          al_sym("read"),
          al_sym("write"),
          al_sym("alloc"),
          al_sym("move"),
          al_sym("hp"),
          al_sym("trap"),
          al_sym("div"),
          al_sym("noreturn")
        ),
        sexp(al_sym("caps"))
      ),
      sexp(
        al_sym("block"),
        al_sym("entry"),
        sexp(sexp(al_sym("sb"), al_sym("val")), sexp(al_sym("x"), al_sym("val"))),
        sexp(
          al_sym("="),
          sexp(al_sym("s0"), al_sym("i64")),
          sexp(
            al_sym("l.tc.load"),
            sexp(al_sym("type"), al_sym("i64")),
            sexp(al_sym("sym"), al_sym("sandbox"))
          )
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("c0"), al_sym("b1")),
          sexp(al_sym("l.ne"), al_sym("s0"), sexp(al_sym("i"), int64_t{2}))
        ),
        sexp(al_sym("br"), al_sym("c0"), al_sym("bw"), al_sym("bc"))
      ),
      sexp(
        al_sym("block"),
        al_sym("bw"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("vw"), al_sym("i64")),
          sexp(al_sym("l.val.bits"), al_sym("sb"))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("ob"), al_sym("i64")),
          sexp(al_sym("l.sub"), al_sym("vw"), sexp(al_sym("i"), int64_t{5}))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("ow"), al_sym("i64")),
          sexp(
            al_sym("call.rt"),
            sexp(al_sym("sym"), al_sym("rt_w1d_vec_writable")),
            al_sym("ob")
          )
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("cw"), al_sym("b1")),
          sexp(al_sym("l.ne"), al_sym("ow"), sexp(al_sym("i"), int64_t{0}))
        ),
        sexp(al_sym("br"), al_sym("cw"), al_sym("bcap"), al_sym("bc"))
      ),
      sexp(
        al_sym("block"),
        al_sym("bcap"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("nr"), al_sym("i64")),
          sexp(
            al_sym("l.load"),
            sexp(al_sym("type"), al_sym("i64")),
            al_sym("sb"),
            sexp(al_sym("i"), int64_t{3})
          )
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("cp"), al_sym("i64")),
          sexp(
            al_sym("l.load"),
            sexp(al_sym("type"), al_sym("i64")),
            al_sym("sb"),
            sexp(al_sym("i"), int64_t{11})
          )
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("cc"), al_sym("b1")),
          sexp(al_sym("l.ult"), al_sym("nr"), al_sym("cp"))
        ),
        sexp(al_sym("br"), al_sym("cc"), al_sym("bst"), al_sym("bc"))
      ),
      sexp(
        al_sym("block"),
        al_sym("bst"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("b8"), al_sym("i8")),
          sexp(
            al_sym("l.trunc"),
            sexp(al_sym("type"), al_sym("i8")),
            sexp(al_sym("i"), int64_t{99})
          )
        ),
        sexp(
          al_sym("l.storex"),
          sexp(al_sym("type"), al_sym("i8")),
          al_sym("sb"),
          al_sym("nr"),
          sexp(al_sym("i"), int64_t{1}),
          sexp(al_sym("i"), int64_t{19}),
          al_sym("b8")
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("n1"), al_sym("i64")),
          sexp(al_sym("l.add"), al_sym("nr"), sexp(al_sym("i"), int64_t{1}))
        ),
        sexp(
          al_sym("l.store"),
          sexp(al_sym("type"), al_sym("i64")),
          al_sym("sb"),
          sexp(al_sym("i"), int64_t{3}),
          al_sym("n1")
        ),
        sexp(al_sym("jump"), al_sym("bj"), al_sym("sb"))
      ),
      sexp(
        al_sym("block"),
        al_sym("bc"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("r"), al_sym("val")),
          sexp(
            al_sym("call.rt"),
            sexp(al_sym("sym"), al_sym("rt_fbip_strbuf_push_byte")),
            al_sym("sb"),
            al_sym("x")
          )
        ),
        sexp(al_sym("jump"), al_sym("bj"), al_sym("r"))
      ),
      sexp(
        al_sym("block"),
        al_sym("bj"),
        sexp(sexp(al_sym("res"), al_sym("val"))),
        sexp(al_sym("ret"), al_sym("res"))
      )
    ),
    sexp(
      al_sym("func"),
      al_sym("neg_sb_nonpwf"),
      sexp(sexp(al_sym("sb"), al_sym("val")), sexp(al_sym("x"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("attrs"),
        sexp(
          al_sym("effects"),
          al_sym("read"),
          al_sym("write"),
          al_sym("alloc"),
          al_sym("move"),
          al_sym("hp"),
          al_sym("trap"),
          al_sym("div"),
          al_sym("noreturn")
        ),
        sexp(al_sym("caps"))
      ),
      sexp(
        al_sym("block"),
        al_sym("entry"),
        sexp(sexp(al_sym("sb"), al_sym("val")), sexp(al_sym("x"), al_sym("val"))),
        sexp(
          al_sym("="),
          sexp(al_sym("s0"), al_sym("i64")),
          sexp(
            al_sym("l.tc.load"),
            sexp(al_sym("type"), al_sym("i64")),
            sexp(al_sym("sym"), al_sym("sandbox"))
          )
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("c0"), al_sym("b1")),
          sexp(al_sym("l.ne"), al_sym("s0"), sexp(al_sym("i"), int64_t{2}))
        ),
        sexp(al_sym("br"), al_sym("c0"), al_sym("bw"), al_sym("bc"))
      ),
      sexp(
        al_sym("block"),
        al_sym("bw"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("vw"), al_sym("i64")),
          sexp(al_sym("l.val.bits"), al_sym("sb"))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("ob"), al_sym("i64")),
          sexp(al_sym("l.sub"), al_sym("vw"), sexp(al_sym("i"), int64_t{5}))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("ow"), al_sym("i64")),
          sexp(
            al_sym("call.rt"),
            sexp(al_sym("sym"), al_sym("rt_w1d_vec_writable")),
            al_sym("ob")
          )
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("cw"), al_sym("b1")),
          sexp(al_sym("l.ne"), al_sym("ow"), sexp(al_sym("i"), int64_t{0}))
        ),
        sexp(al_sym("br"), al_sym("cw"), al_sym("bcap"), al_sym("bc"))
      ),
      sexp(
        al_sym("block"),
        al_sym("bcap"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("nr"), al_sym("i64")),
          sexp(
            al_sym("l.load"),
            sexp(al_sym("type"), al_sym("i64")),
            al_sym("sb"),
            sexp(al_sym("i"), int64_t{3})
          )
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("cp"), al_sym("i64")),
          sexp(
            al_sym("l.load"),
            sexp(al_sym("type"), al_sym("i64")),
            al_sym("sb"),
            sexp(al_sym("i"), int64_t{11})
          )
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("cc"), al_sym("b1")),
          sexp(al_sym("l.ult"), al_sym("nr"), al_sym("cp"))
        ),
        sexp(al_sym("br"), al_sym("cc"), al_sym("bst"), al_sym("bc"))
      ),
      sexp(
        al_sym("block"),
        al_sym("bst"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("xw"), al_sym("i64")),
          sexp(al_sym("l.val.bits"), al_sym("x"))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("rv"), al_sym("i64")),
          sexp(al_sym("l.sar"), al_sym("xw"), sexp(al_sym("i"), int64_t{3}))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("b8"), al_sym("i8")),
          sexp(al_sym("l.trunc"), sexp(al_sym("type"), al_sym("i8")), al_sym("rv"))
        ),
        sexp(
          al_sym("l.storex"),
          sexp(al_sym("type"), al_sym("i8")),
          al_sym("sb"),
          al_sym("nr"),
          sexp(al_sym("i"), int64_t{1}),
          sexp(al_sym("i"), int64_t{19}),
          al_sym("b8")
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("n1"), al_sym("i64")),
          sexp(al_sym("l.add"), al_sym("nr"), sexp(al_sym("i"), int64_t{1}))
        ),
        sexp(
          al_sym("l.store"),
          sexp(al_sym("type"), al_sym("i64")),
          al_sym("sb"),
          sexp(al_sym("i"), int64_t{3}),
          al_sym("n1")
        ),
        sexp(al_sym("jump"), al_sym("bj"), al_sym("sb"), sexp(al_sym("i"), int64_t{42}))
      ),
      sexp(
        al_sym("block"),
        al_sym("bc"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("r"), al_sym("val")),
          sexp(
            al_sym("call.rt"),
            sexp(al_sym("sym"), al_sym("rt_fbip_strbuf_push_byte")),
            al_sym("sb"),
            al_sym("x")
          )
        ),
        sexp(al_sym("jump"), al_sym("bj"), al_sym("r"), sexp(al_sym("i"), int64_t{0}))
      ),
      sexp(
        al_sym("block"),
        al_sym("bj"),
        sexp(sexp(al_sym("res"), al_sym("val")), sexp(al_sym("liveflag"), al_sym("i64"))),
        sexp(al_sym("ret"), al_sym("res"))
      )
    )
  );
}

/// AIR fixture (part B) with negative match2/ADT/const-ret counterexamples and valid positive patterns.
// local
[[nodiscard]] AlVal xa_be_wasm_diet_neg_fixture_b() {
  return sexp(
    al_sym("air-module"),
    al_sym("wasmdietnegb"),
    sexp(al_sym("data"), al_sym("str_rt"), al_sym("string"), "Runtime type error"),
    sexp(al_sym("data"), al_sym("str_ma"), al_sym("string"), "corrupted ADT arity"),
    sexp(al_sym("data"), al_sym("str_mf"), al_sym("string"), "Match failure"),
    sexp(
      al_sym("func"),
      al_sym("neg_match2_esc"),
      sexp(sexp(al_sym("v"), al_sym("val")), sexp(al_sym("vl"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("attrs"),
        sexp(
          al_sym("effects"),
          al_sym("read"),
          al_sym("write"),
          al_sym("alloc"),
          al_sym("move"),
          al_sym("hp"),
          al_sym("trap"),
          al_sym("div"),
          al_sym("noreturn")
        ),
        sexp(al_sym("caps"))
      ),
      sexp(
        al_sym("block"),
        al_sym("entry"),
        sexp(sexp(al_sym("v"), al_sym("val")), sexp(al_sym("vl"), al_sym("val"))),
        sexp(
          al_sym("="),
          sexp(al_sym("lb"), al_sym("i64")),
          sexp(al_sym("l.val.bits"), al_sym("vl"))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("c0"), al_sym("b1")),
          sexp(al_sym("l.ge"), al_sym("lb"), sexp(al_sym("i"), int64_t{8}))
        ),
        sexp(al_sym("br"), al_sym("c0"), al_sym("brt"), al_sym("bmf"))
      ),
      sexp(
        al_sym("block"),
        al_sym("brt"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("r"), al_sym("val")),
          sexp(al_sym("call.rt"), sexp(al_sym("sym"), al_sym("rt_wasm_vref0")), al_sym("v"))
        ),
        sexp(al_sym("jump"), al_sym("bt"), al_sym("r"))
      ),
      sexp(
        al_sym("block"),
        al_sym("bt"),
        sexp(sexp(al_sym("tp"), al_sym("val"))),
        sexp(
          al_sym("="),
          sexp(al_sym("eb"), al_sym("i64")),
          sexp(al_sym("l.val.bits"), al_sym("tp"))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("ce0"), al_sym("b1")),
          sexp(al_sym("l.eq"), al_sym("eb"), sexp(al_sym("i"), int64_t{80}))
        ),
        sexp(al_sym("br"), al_sym("ce0"), al_sym("ch0"), al_sym("cx1"))
      ),
      sexp(
        al_sym("block"),
        al_sym("ch0"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("ci0"), al_sym("b1")),
          sexp(al_sym("l.eq"), al_sym("lb"), sexp(al_sym("i"), int64_t{16}))
        ),
        sexp(al_sym("br"), al_sym("ci0"), al_sym("a0"), al_sym("bma"))
      ),
      sexp(
        al_sym("block"),
        al_sym("cx1"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("xi1"), al_sym("b1")),
          sexp(al_sym("l.eq"), al_sym("eb"), sexp(al_sym("i"), int64_t{88}))
        ),
        sexp(al_sym("br"), al_sym("xi1"), al_sym("ch1"), al_sym("bmf"))
      ),
      sexp(
        al_sym("block"),
        al_sym("ch1"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("ci1"), al_sym("b1")),
          sexp(al_sym("l.eq"), al_sym("lb"), sexp(al_sym("i"), int64_t{16}))
        ),
        sexp(al_sym("br"), al_sym("ci1"), al_sym("a1"), al_sym("bma"))
      ),
      sexp(al_sym("block"), al_sym("a0"), nullptr, sexp(al_sym("ret"), al_sym("tp"))),
      sexp(al_sym("block"), al_sym("a1"), nullptr, sexp(al_sym("ret"), al_sym("v"))),
      sexp(
        al_sym("block"),
        al_sym("bma"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("em"), al_sym("val")),
          sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("str_ma")))
        ),
        sexp(al_sym("trap"), sexp(al_sym("sym"), al_sym("user")), al_sym("em"))
      ),
      sexp(
        al_sym("block"),
        al_sym("bmf"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("ef"), al_sym("val")),
          sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("str_mf")))
        ),
        sexp(al_sym("trap"), sexp(al_sym("sym"), al_sym("user")), al_sym("ef"))
      )
    ),
    sexp(
      al_sym("func"),
      al_sym("neg_adt_inv"),
      sexp(sexp(al_sym("a"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("attrs"),
        sexp(
          al_sym("effects"),
          al_sym("read"),
          al_sym("write"),
          al_sym("alloc"),
          al_sym("move"),
          al_sym("hp"),
          al_sym("trap"),
          al_sym("div"),
          al_sym("noreturn")
        ),
        sexp(al_sym("caps"))
      ),
      sexp(
        al_sym("block"),
        al_sym("entry"),
        sexp(sexp(al_sym("a"), al_sym("val"))),
        sexp(
          al_sym("="),
          sexp(al_sym("l0"), al_sym("i64")),
          sexp(al_sym("l.val.bits"), al_sym("a"))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("l1"), al_sym("i64")),
          sexp(al_sym("l.and"), al_sym("l0"), sexp(al_sym("i"), int64_t{7}))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("l2"), al_sym("b1")),
          sexp(al_sym("l.eq"), al_sym("l1"), sexp(al_sym("i"), int64_t{5}))
        ),
        sexp(al_sym("br"), al_sym("l2"), al_sym("lb0"), al_sym("els1"))
      ),
      sexp(
        al_sym("block"),
        al_sym("lb0"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("l3"), al_sym("i64")),
          sexp(
            al_sym("l.load"),
            sexp(al_sym("type"), al_sym("i64")),
            al_sym("a"),
            sexp(al_sym("i"), int64_t{-5})
          )
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("l4"), al_sym("i64")),
          sexp(al_sym("l.and"), al_sym("l3"), sexp(al_sym("i"), int64_t{248}))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("l5"), al_sym("b1")),
          sexp(al_sym("l.eq"), al_sym("l4"), sexp(al_sym("i"), int64_t{104}))
        ),
        sexp(al_sym("br"), al_sym("l5"), al_sym("and2"), al_sym("els1"))
      ),
      sexp(
        al_sym("block"),
        al_sym("and2"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("l8"), al_sym("i64")),
          sexp(
            al_sym("l.load"),
            sexp(al_sym("type"), al_sym("i64")),
            al_sym("a"),
            sexp(al_sym("i"), int64_t{3})
          )
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("c8"), al_sym("b1")),
          sexp(al_sym("l.ge"), al_sym("l8"), sexp(al_sym("i"), int64_t{1}))
        ),
        sexp(al_sym("br"), al_sym("c8"), al_sym("and4"), al_sym("els1"))
      ),
      sexp(
        al_sym("block"),
        al_sym("and4"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("v10"), al_sym("val")),
          sexp(
            al_sym("l.load"),
            sexp(al_sym("type"), al_sym("val")),
            al_sym("a"),
            sexp(al_sym("i"), int64_t{11})
          )
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("l11"), al_sym("i64")),
          sexp(al_sym("l.val.bits"), al_sym("v10"))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("l12"), al_sym("i64")),
          sexp(al_sym("l.and"), al_sym("l11"), sexp(al_sym("i"), int64_t{7}))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("c11"), al_sym("b1")),
          sexp(al_sym("l.eq"), al_sym("l12"), sexp(al_sym("i"), int64_t{0}))
        ),
        sexp(al_sym("br"), al_sym("c11"), al_sym("and6"), al_sym("lb3"))
      ),
      sexp(
        al_sym("block"),
        al_sym("and6"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("c14"), al_sym("b1")),
          sexp(al_sym("l.ge"), al_sym("l11"), sexp(al_sym("i"), int64_t{80}))
        ),
        sexp(al_sym("br"), al_sym("c14"), al_sym("and7"), sexp(al_sym("lb4"), al_sym("c11")))
      ),
      sexp(
        al_sym("block"),
        al_sym("and7"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("c16"), al_sym("b1")),
          sexp(al_sym("l.lt"), al_sym("l11"), sexp(al_sym("i"), int64_t{96}))
        ),
        sexp(al_sym("br"), al_sym("c16"), al_sym("ok"), sexp(al_sym("lb4"), al_sym("c11")))
      ),
      sexp(
        al_sym("block"),
        al_sym("lb3"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("l18"), al_sym("b1")),
          sexp(al_sym("l.eq"), al_sym("l12"), sexp(al_sym("i"), int64_t{6}))
        ),
        sexp(al_sym("br"), al_sym("l18"), al_sym("and8"), al_sym("els1"))
      ),
      sexp(
        al_sym("block"),
        al_sym("lb4"),
        sexp(sexp(al_sym("l19"), al_sym("b1"))),
        sexp(al_sym("br"), al_sym("l19"), al_sym("and8"), al_sym("els1"))
      ),
      sexp(
        al_sym("block"),
        al_sym("and8"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("v19"), al_sym("val")),
          sexp(al_sym("h.const"), sexp(al_sym("i"), int64_t{10}))
        ),
        sexp(al_sym("br"), al_sym("c11"), al_sym("lb5"), al_sym("lb6"))
      ),
      sexp(
        al_sym("block"),
        al_sym("lb5"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("l26"), al_sym("b1")),
          sexp(al_sym("l.ge"), al_sym("l11"), sexp(al_sym("i"), int64_t{80}))
        ),
        sexp(al_sym("br"), al_sym("l26"), al_sym("and9"), al_sym("els1"))
      ),
      sexp(
        al_sym("block"),
        al_sym("lb6"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("l27"), al_sym("val")),
          sexp(
            al_sym("call.rt"),
            sexp(al_sym("sym"), al_sym("rt_b_ge")),
            al_sym("v10"),
            al_sym("v19")
          )
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("l28"), al_sym("i64")),
          sexp(al_sym("l.val.bits"), al_sym("l27"))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("l29"), al_sym("b1")),
          sexp(al_sym("l.ne"), al_sym("l28"), sexp(al_sym("i"), int64_t{7}))
        ),
        sexp(al_sym("br"), al_sym("l29"), al_sym("and9"), al_sym("els1"))
      ),
      sexp(
        al_sym("block"),
        al_sym("and9"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("v21"), al_sym("val")),
          sexp(al_sym("h.const"), sexp(al_sym("i"), int64_t{12}))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("l30"), al_sym("i64")),
          sexp(al_sym("l.val.bits"), al_sym("v10"))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("l31"), al_sym("i64")),
          sexp(al_sym("l.and"), al_sym("l30"), sexp(al_sym("i"), int64_t{7}))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("l32"), al_sym("b1")),
          sexp(al_sym("l.eq"), al_sym("l31"), sexp(al_sym("i"), int64_t{0}))
        ),
        sexp(al_sym("br"), al_sym("l32"), al_sym("lb8"), al_sym("lb9"))
      ),
      sexp(
        al_sym("block"),
        al_sym("lb8"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("l33"), al_sym("b1")),
          sexp(al_sym("l.lt"), al_sym("l30"), sexp(al_sym("i"), int64_t{96}))
        ),
        sexp(al_sym("br"), al_sym("l33"), al_sym("ok"), al_sym("els1"))
      ),
      sexp(
        al_sym("block"),
        al_sym("lb9"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("l34"), al_sym("val")),
          sexp(
            al_sym("call.rt"),
            sexp(al_sym("sym"), al_sym("rt_b_lt")),
            al_sym("v10"),
            al_sym("v21")
          )
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("l35"), al_sym("i64")),
          sexp(al_sym("l.val.bits"), al_sym("l34"))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("l36"), al_sym("b1")),
          sexp(al_sym("l.eq"), al_sym("l35"), sexp(al_sym("i"), int64_t{7}))
        ),
        sexp(al_sym("br"), al_sym("l36"), al_sym("ok"), al_sym("els1"))
      ),
      sexp(al_sym("block"), al_sym("ok"), nullptr, sexp(al_sym("ret"), al_sym("a"))),
      sexp(
        al_sym("block"),
        al_sym("els1"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("er"), al_sym("val")),
          sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("str_rt")))
        ),
        sexp(al_sym("trap"), sexp(al_sym("sym"), al_sym("user")), al_sym("er"))
      )
    ),
    sexp(
      al_sym("func"),
      al_sym("neg_constret_coll"),
      sexp(sexp(al_sym("p"), al_sym("b1"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("attrs"),
        sexp(
          al_sym("effects"),
          al_sym("read"),
          al_sym("write"),
          al_sym("alloc"),
          al_sym("move"),
          al_sym("hp"),
          al_sym("trap"),
          al_sym("div"),
          al_sym("noreturn")
        ),
        sexp(al_sym("caps"))
      ),
      sexp(
        al_sym("block"),
        al_sym("entry"),
        sexp(sexp(al_sym("p"), al_sym("b1"))),
        sexp(al_sym("br"), al_sym("p"), al_sym("b0"), al_sym("b1"))
      ),
      sexp(
        al_sym("block"),
        al_sym("b0"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("x0"), al_sym("val")),
          sexp(al_sym("h.const"), sexp(al_sym("sym"), al_sym("a,s:b")))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("x1"), al_sym("val")),
          sexp(al_sym("h.const"), sexp(al_sym("sym"), al_sym("c")))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("r0"), al_sym("val")),
          sexp(
            al_sym("call.rt"),
            sexp(al_sym("sym"), al_sym("rt_alloc_vec2_wasm")),
            al_sym("x0"),
            al_sym("x1")
          )
        ),
        sexp(al_sym("ret"), al_sym("r0"))
      ),
      sexp(
        al_sym("block"),
        al_sym("b1"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("y0"), al_sym("val")),
          sexp(al_sym("h.const"), sexp(al_sym("sym"), al_sym("a")))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("y1"), al_sym("val")),
          sexp(al_sym("h.const"), sexp(al_sym("sym"), al_sym("b,s:c")))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("r1"), al_sym("val")),
          sexp(
            al_sym("call.rt"),
            sexp(al_sym("sym"), al_sym("rt_alloc_vec2_wasm")),
            al_sym("y0"),
            al_sym("y1")
          )
        ),
        sexp(al_sym("ret"), al_sym("r1"))
      )
    ),
    sexp(
      al_sym("func"),
      al_sym("pos_constret_same"),
      sexp(sexp(al_sym("p"), al_sym("b1"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), sexp(al_sym("effects")), sexp(al_sym("caps"))),
      sexp(
        al_sym("block"),
        al_sym("entry"),
        sexp(sexp(al_sym("p"), al_sym("b1"))),
        sexp(al_sym("br"), al_sym("p"), al_sym("b0"), al_sym("b1"))
      ),
      sexp(
        al_sym("block"),
        al_sym("b0"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("x0"), al_sym("val")),
          sexp(al_sym("h.const"), sexp(al_sym("i"), int64_t{7}))
        ),
        sexp(al_sym("ret"), al_sym("x0"))
      ),
      sexp(
        al_sym("block"),
        al_sym("b1"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("x1"), al_sym("val")),
          sexp(al_sym("h.const"), sexp(al_sym("i"), int64_t{7}))
        ),
        sexp(al_sym("ret"), al_sym("x1"))
      )
    ),
    sexp(
      al_sym("func"),
      al_sym("pos_match2_ok"),
      sexp(sexp(al_sym("v"), al_sym("val")), sexp(al_sym("vl"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("attrs"),
        sexp(
          al_sym("effects"),
          al_sym("read"),
          al_sym("write"),
          al_sym("alloc"),
          al_sym("move"),
          al_sym("hp"),
          al_sym("trap"),
          al_sym("div"),
          al_sym("noreturn")
        ),
        sexp(al_sym("caps"))
      ),
      sexp(
        al_sym("block"),
        al_sym("entry"),
        sexp(sexp(al_sym("v"), al_sym("val")), sexp(al_sym("vl"), al_sym("val"))),
        sexp(
          al_sym("="),
          sexp(al_sym("lb"), al_sym("i64")),
          sexp(al_sym("l.val.bits"), al_sym("vl"))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("c0"), al_sym("b1")),
          sexp(al_sym("l.ge"), al_sym("lb"), sexp(al_sym("i"), int64_t{8}))
        ),
        sexp(al_sym("br"), al_sym("c0"), al_sym("brt"), al_sym("bmf"))
      ),
      sexp(
        al_sym("block"),
        al_sym("brt"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("r"), al_sym("val")),
          sexp(al_sym("call.rt"), sexp(al_sym("sym"), al_sym("rt_wasm_vref0")), al_sym("v"))
        ),
        sexp(al_sym("jump"), al_sym("bt"), al_sym("r"))
      ),
      sexp(
        al_sym("block"),
        al_sym("bt"),
        sexp(sexp(al_sym("tp"), al_sym("val"))),
        sexp(
          al_sym("="),
          sexp(al_sym("eb"), al_sym("i64")),
          sexp(al_sym("l.val.bits"), al_sym("tp"))
        ),
        sexp(
          al_sym("="),
          sexp(al_sym("ce0"), al_sym("b1")),
          sexp(al_sym("l.eq"), al_sym("eb"), sexp(al_sym("i"), int64_t{80}))
        ),
        sexp(al_sym("br"), al_sym("ce0"), al_sym("ch0"), al_sym("cx1"))
      ),
      sexp(
        al_sym("block"),
        al_sym("ch0"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("ci0"), al_sym("b1")),
          sexp(al_sym("l.eq"), al_sym("lb"), sexp(al_sym("i"), int64_t{16}))
        ),
        sexp(al_sym("br"), al_sym("ci0"), al_sym("a0"), al_sym("bma"))
      ),
      sexp(
        al_sym("block"),
        al_sym("cx1"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("xi1"), al_sym("b1")),
          sexp(al_sym("l.eq"), al_sym("eb"), sexp(al_sym("i"), int64_t{88}))
        ),
        sexp(al_sym("br"), al_sym("xi1"), al_sym("ch1"), al_sym("bmf"))
      ),
      sexp(
        al_sym("block"),
        al_sym("ch1"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("ci1"), al_sym("b1")),
          sexp(al_sym("l.eq"), al_sym("lb"), sexp(al_sym("i"), int64_t{16}))
        ),
        sexp(al_sym("br"), al_sym("ci1"), al_sym("a1"), al_sym("bma"))
      ),
      sexp(al_sym("block"), al_sym("a0"), nullptr, sexp(al_sym("ret"), al_sym("v"))),
      sexp(al_sym("block"), al_sym("a1"), nullptr, sexp(al_sym("ret"), al_sym("vl"))),
      sexp(
        al_sym("block"),
        al_sym("bma"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("em"), al_sym("val")),
          sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("str_ma")))
        ),
        sexp(al_sym("trap"), sexp(al_sym("sym"), al_sym("user")), al_sym("em"))
      ),
      sexp(
        al_sym("block"),
        al_sym("bmf"),
        nullptr,
        sexp(
          al_sym("="),
          sexp(al_sym("ef"), al_sym("val")),
          sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("str_mf")))
        ),
        sexp(al_sym("trap"), sexp(al_sym("sym"), al_sym("user")), al_sym("ef"))
      )
    )
  );
}

/// Return true iff AIR function `fn` contains a `call.rt` to `callee`.
// local
[[nodiscard]] AlVal xa_be_wasm_diet_fn_calls_p(auto fn, auto callee) {
  const auto blks = xa_air_fn_blocks(fn);
  const auto nb = xa_air_v_nblks(blks);
  return xa_be_wasm_diet_blks_call_p(blks, int64_t{0}, nb, callee);
}

/// Scan `blks[bi..nb-1]` for a `call.rt` to `callee`.
// local
[[nodiscard]] AlVal xa_be_wasm_diet_blks_call_p(auto blks, auto bi, auto nb, auto callee) {
  if (bi >= nb) {
    return nullptr;
  } else {
    const auto is = xa_air_blk_insts(xa_air_v_blk_at(blks, bi));
    const auto ni = xa_air_v_ninsts(is);
    if (al_truthy(xa_be_wasm_diet_insts_call_p(is, int64_t{0}, ni, callee))) {
      return true;
    } else {
      return xa_be_wasm_diet_blks_call_p(blks, al_fx_add(bi, int64_t{1}), nb, callee);
    }
  }
}

/// Scan `insts[i..ni-1]` for a `call.rt` to `callee`.
// local
[[nodiscard]] AlVal xa_be_wasm_diet_insts_call_p(auto insts, auto i, auto ni, auto callee) {
  if (i >= ni) {
    return nullptr;
  } else {
    const auto ins = xa_air_v_inst_at(insts, i);
    const auto a = xa_air_inst_args(ins);
    if (al_equal(al_str(xa_air_inst_op(ins)), "call.rt") &&
      al_is_pair(a) &&
      al_eq(xa_air_v_op_tag(al_head(a)), al_sym("imm-sym")) &&
      al_equal(al_str(xa_air_v_op_arg1(al_head(a))), callee)) {
      return true;
    } else {
      return xa_be_wasm_diet_insts_call_p(insts, al_fx_add(i, int64_t{1}), ni, callee);
    }
  }
}

/// Normalize internal `"user_str"` traps back to `"user"` across `blks[bi..nb-1]` for post-diet AIR verification.
// local
[[nodiscard]] AlVal xa_be_wasm_diet_norm_ustr_blks(auto blks, auto bi, auto nb, auto acc) {
  if (bi >= nb) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    const auto b = xa_air_v_blk_at(blks, bi);
    const auto tm = xa_air_blk_term(b);
    const auto ta = al_if(((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "trap")), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
    const auto ntm = [&]() -> AlVal {
      if ((xa_list_len(ta) == int64_t{2}) &&
        al_equal(al_str(xa_air_v_op_arg1(al_head(ta))), "user_str")) {
        return xa_air_mk_term(
          "trap",
          al_list(al_list(al_sym("imm-sym"), "user"), al_nth(int64_t{1}, ta)),
          xa_air_term_src(tm),
          xa_air_term_attrs(tm)
        );
      } else {
        return tm;
      }
    }();
    return xa_be_wasm_diet_norm_ustr_blks(
      blks,
      al_fx_add(bi, int64_t{1}),
      nb,
      al_cons(xa_air_mk_blk(
        xa_air_blk_id(b),
        xa_air_blk_name(b),
        xa_air_blk_params(b),
        xa_air_blk_insts(b),
        ntm,
        xa_air_blk_attrs(b)
      ), acc)
    );
  }
}

/// Normalize `"user_str"` traps across all functions in `fns` for post-diet AIR verification.
// local
[[nodiscard]] AlVal xa_be_wasm_diet_norm_ustr_fns(auto fns, auto acc) {
  if (al_is_null(fns)) {
    return al_reverse(acc);
  } else {
    const auto fn = al_head(fns);
    const auto bs = xa_air_fn_blocks(fn);
    return xa_be_wasm_diet_norm_ustr_fns(
      al_tail(fns),
      al_cons(xa_air_mk_fn(
        xa_air_fn_name(fn),
        xa_air_fn_params(fn),
        xa_air_fn_rets(fn),
        xa_air_fn_effects(fn),
        xa_air_fn_caps(fn),
        xa_be_wasm_diet_norm_ustr_blks(bs, int64_t{0}, xa_air_v_nblks(bs), nullptr),
        xa_air_fn_valtbl(fn),
        xa_air_fn_valord(fn),
        xa_air_fn_blkidx(fn),
        xa_air_fn_attrs(fn)
      ), acc)
    );
  }
}

/// Verify post-diet AIR module `m` with `xa-air-verify-mod-opts` after normalizing internal `user_str` traps.
// local
[[nodiscard]] AlVal xa_be_wasm_diet_verify_post(auto m) {
  const auto m1 = xa_air_mk_mod(
    xa_air_mod_name(m),
    xa_air_mod_data(m),
    xa_be_wasm_diet_norm_ustr_fns(xa_air_mod_funcs(m), nullptr),
    xa_air_mod_attrs(m)
  );
  const auto chk = xa_air_verify_mod_opts(m1, true);
  if (al_truthy(al_head(chk))) {
    return true;
  } else {
    throw std::runtime_error(al_str(al_cat("post-diet AIR verify failed: ", xa_air_drv_join_errs(al_nth(int64_t{1}, chk), ""))));
  }
}

/// CLI self-test (`alien-compiler --call xa-be-wasm-diet-neg-selftest-cli`) verifying all negative diamond/guard/dedup
/// counterexamples stay un-rewritten and positive rewrites pass `xa-air-verify-mod-opts` post-diet.
// effects: (!io !try)
[[nodiscard]] AlVal xa_be_wasm_diet_neg_selftest_cli() {
  const auto pa = xa_air_parse_mod(xa_be_wasm_diet_neg_fixture_a());
  const auto ma = [&]() -> AlVal {
    if (al_truthy(xa_air_err_p(pa))) {
      throw std::runtime_error(al_str(al_tail(pa)));
    } else {
      return al_tail(pa);
    }
  }();
  const auto ca = xa_air_verify_mod_opts(ma, true);
  [[maybe_unused]] const auto _a0 = [&]() -> AlVal {
    if (al_truthy(al_head(ca))) {
      return true;
    } else {
      throw std::runtime_error(al_str(xa_air_drv_join_errs(al_nth(int64_t{1}, ca), "")));
    }
  }();
  const auto pb = xa_air_parse_mod(xa_be_wasm_diet_neg_fixture_b());
  const auto mb0 = [&]() -> AlVal {
    if (al_truthy(xa_air_err_p(pb))) {
      throw std::runtime_error(al_str(al_tail(pb)));
    } else {
      return al_tail(pb);
    }
  }();
  const auto cb = xa_air_verify_mod_opts(mb0, true);
  [[maybe_unused]] const auto _b0 = [&]() -> AlVal {
    if (al_truthy(al_head(cb))) {
      return true;
    } else {
      throw std::runtime_error(al_str(xa_air_drv_join_errs(al_nth(int64_t{1}, cb), "")));
    }
  }();
  const auto dmb = xa_air_build_data_map_loop(xa_air_mod_data(mb0), AlMap{});
  const auto mb = xa_be_wasm_spec_print_mod(mb0, dmb);
  const auto td_cmp = al_list(
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    al_put(AlMap{}, "compact", true)
  );
  const auto td_dbg = al_list(
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    al_put(al_put(AlMap{}, "compact", true), "dbg", true)
  );
  const auto oa = xa_be_wasm_spec_f64_mod(ma, nullptr, td_cmp);
  const auto ob = xa_be_wasm_spec_f64_mod(mb, nullptr, td_cmp);
  const auto obd = xa_be_wasm_spec_f64_mod(mb, nullptr, td_dbg);
  [[maybe_unused]] const auto _v1 = xa_be_wasm_diet_verify_post(oa);
  [[maybe_unused]] const auto _v2 = xa_be_wasm_diet_verify_post(ob);
  [[maybe_unused]] const auto _v3 = xa_be_wasm_diet_verify_post(obd);
  const auto fa = xa_air_mod_funcs(oa);
  const auto fb = xa_air_mod_funcs(ob);
  const auto fbd = xa_air_mod_funcs(obd);
  const auto ok = al_and(
    (!(al_truthy(xa_be_wasm_diet_fn_calls_p(al_nth(int64_t{0}, fa), "rt_wasm_vref1")))),
    [&]() -> AlVal {
      return al_and(
        (!(al_truthy(xa_be_wasm_diet_fn_calls_p(al_nth(int64_t{1}, fa), "rt_wasm_vref1")))),
        [&]() -> AlVal {
          return al_and(
            (!(al_truthy(xa_be_wasm_diet_fn_calls_p(al_nth(int64_t{2}, fa), "rt_b_vec_len")))),
            [&]() -> AlVal {
              return al_and(
                (xa_air_v_nblks(xa_air_fn_blocks(al_nth(int64_t{3}, fa))) == int64_t{6}),
                [&]() -> AlVal {
                  return al_and(
                    (xa_air_v_nblks(xa_air_fn_blocks(al_nth(int64_t{4}, fa))) == int64_t{6}),
                    [&]() -> AlVal {
                      return al_and(
                        (!(al_truthy(xa_be_wasm_diet_fn_calls_p(al_nth(int64_t{0}, fb), "rt_wasm_match_adt2")))),
                        [&]() -> AlVal {
                          return al_and(
                            (!(al_truthy(xa_be_wasm_diet_fn_calls_p(al_nth(int64_t{1}, fb), "rt_wasm_chk_adt")))),
                            [&]() -> AlVal {
                              return al_and(
                                (xa_air_v_nblks(xa_air_fn_blocks(al_nth(int64_t{2}, fb))) == int64_t{3}),
                                [&]() -> AlVal {
                                  return al_and(
                                    (xa_air_v_nblks(xa_air_fn_blocks(al_nth(int64_t{3}, fb))) == int64_t{2}),
                                    [&]() -> AlVal {
                                      return al_and(
                                        (xa_air_v_nblks(xa_air_fn_blocks(al_nth(int64_t{3}, fbd))) == int64_t{3}),
                                        [&]() -> AlVal {
                                          return xa_be_wasm_diet_fn_calls_p(al_nth(int64_t{4}, fb), "rt_wasm_match_adt2");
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
    (void)(al_print("[PASS] wasm compact diet negative/positive + post-diet AIR verify self-test"));
    return int64_t{0};
  } else {
    throw std::runtime_error(al_str("wasm compact diet negative/positive assertion failed"));
  }
}


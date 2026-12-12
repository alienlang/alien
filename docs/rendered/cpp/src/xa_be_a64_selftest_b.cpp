// [Alien pure view (cpp) | 63 fns, 0 structs | 0 effectful]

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
template <typename C1, typename C2> inline auto al_append(C1 a, const C2& b) {
  if constexpr (requires { a.insert(a.end(), b.begin(), b.end()); }) a.insert(a.end(), b.begin(), b.end());
  else { (void)b; }
  return a;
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
[[noreturn]] inline AlVal al_big_int(const char* s) { throw std::overflow_error(std::string("Alien integer literal ") + s + " exceeds the C++20 view's 64-bit range"); }
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline std::string al_format_sexp(const AlVal&) { return {}; }
inline int64_t al_string_find(const std::string& s, const std::string& pat, int64_t start) {
  if (start < 0 || static_cast<std::size_t>(start) > s.size()) return -1;
  const auto pos = s.find(pat, static_cast<std::size_t>(start));
  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);
}

[[nodiscard]] AlVal xa_be_a64_r6_codegen_selftest_branch_sensitive_const_tag();
[[nodiscard]] AlVal xa_be_a64_r6_codegen_selftest_tco_esc_out(auto fr_tco);
[[nodiscard]] AlVal xa_be_a64_r6_codegen_selftest_cold_call_shrink_wrap(auto kt_out, auto tag_out, auto rng_out, auto rng2_out, auto rng_bad_out, auto madd_out, auto sink_out, auto mv_fwd_out, auto mv_bwd_out, auto mv_keep_out, auto fr_tco, auto tco_out, auto tco_esc_out);
[[nodiscard]] AlVal xa_be_a64_selftest_encoder_bit_pattern_spot();
[[nodiscard]] AlVal xa_be_a64_selftest_raw_string_data_records(auto cmod0, auto fmap, auto cas_ir);
[[nodiscard]] AlVal xa_be_a64_selftest_audit_backstops_root_gating(auto cmod0, auto fmap, auto mfr, auto m4b_sys_ok, auto ir_al, auto ir_fl, auto ir_sy, auto tr_ir, auto tr_stubs);
[[nodiscard]] AlVal xa_be_a64_selftest_r3_checks_combined_rt(auto shk_u, auto rx_l64, auto rx_l32, auto rx_l1, auto rx_lf64, auto rx_s64, auto rx_s32, auto rx_d16, auto rx_sc3);
[[nodiscard]] AlVal xa_be_a64_selftest_r4_perf_codegen_checks(auto lmod, auto cmod0, auto fmap, auto irs, auto ir_arith, auto ir_reg, auto mfn, auto tr_ir, auto cbz_lbls, auto w_cbz, auto w_cbnz, auto w_cbz_far, auto bad_cbz, auto widen_cbz, auto rt_full_pr, auto rt_shk_pr, auto r3_mod);
[[nodiscard]] AlVal xa_be_a64_selftest_r5_irs(auto cmod0, auto mfr, auto rx_vm, auto rx_lm);
[[nodiscard]] AlVal xa_be_a64_selftest_r5_ok(auto cmod0, auto er_nojit, auto sb_tr_ir, auto ir_clo, auto abi_f64str, auto bm0, auto imm_bm0, auto peep_out, auto sd16_ir, auto ovf_add_r, auto addc_neg_r, auto fma_ir, auto r5_mod, auto r5_irs, auto ir_r5_tst);
[[nodiscard]] AlVal xa_be_a64_selftest_adversarial_audit_regressions_bjoin(auto cmod0, auto sb_tr_ir);
[[nodiscard]] AlVal xa_be_a64_rotate_selftest();
[[nodiscard]] AlVal xa_be_a64_mmio_selftest();
[[nodiscard]] AlVal xa_be_a64_w13a_op_flags_insts(auto ms, auto j, auto op);
[[nodiscard]] AlVal xa_be_a64_w256_selftest();
[[nodiscard]] AlVal xa_be_a64_scalar_dens_selftest();
[[nodiscard]] AlVal xa_be_a64_opt_codegen_selftest();

/// Regression: GPR moves to or from the 16-byte FP parcopy temps (`mem-16tmp`/`mem-simd`) lower to 8-byte `ldur`/`stur`
/// instead of being dropped, so mixed GPR/FP cycles closed through shared raw slots deliver every value.
[[nodiscard]] AlVal xa_be_a64_parcopy_mixed_selftest() {
  const auto fr = std::vector<AlVal>{
    al_sym("a64-frame"),
    nullptr,
    nullptr,
    int64_t{0},
    int64_t{0},
    int64_t{0},
    int64_t{0},
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    al_put(al_put(AlMap{}, int64_t{0}, int64_t{-96}), int64_t{1}, int64_t{-104}),
    int64_t{-32},
    int64_t{-48},
    int64_t{-64},
    int64_t{-80},
    int64_t{112},
    AlMap{},
    nullptr,
    AlMap{},
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    AlMap{},
  };
  const auto s0 = al_list(nullptr, nullptr, nullptr);
  const auto c1 = al_list(
    al_cons("d3", al_list(al_sym("raw-slot"), int64_t{0})),
    al_cons(al_list(al_sym("raw-slot"), int64_t{0}), "x5"),
    al_cons("x5", "d3")
  );
  const auto c2 = al_list(
    al_cons("x5", al_list(al_sym("raw-slot"), int64_t{0})),
    al_cons(al_list(al_sym("raw-slot"), int64_t{0}), "d3"),
    al_cons("d3", "x5")
  );
  const auto c3 = al_list(
    al_cons("x5", al_list(al_sym("raw-slot"), int64_t{1})),
    al_cons(al_list(al_sym("raw-slot"), int64_t{1}), "d2"),
    al_cons("d2", al_list(al_sym("raw-slot"), int64_t{0})),
    al_cons(al_list(al_sym("raw-slot"), int64_t{0}), "x5"),
    al_cons("x6", "x7"),
    al_cons("x7", "x6")
  );
  return al_and(
    al_equal(al_head(xa_be_a64_mov_xloc(
      al_cons(al_sym("gpr"), int64_t{5}),
      al_cons(al_sym("mem-16tmp"), int64_t{-32}),
      fr,
      s0
    )), sexp(sexp(al_sym("ldur-x"), int64_t{5}, int64_t{29}, int64_t{-32}))),
    [&]() -> AlVal {
      return al_and(
        al_equal(al_head(xa_be_a64_mov_xloc(
          al_cons(al_sym("mem-16tmp"), int64_t{-48}),
          al_cons(al_sym("gpr"), int64_t{6}),
          fr,
          s0
        )), sexp(sexp(al_sym("stur-x"), int64_t{6}, int64_t{29}, int64_t{-48}))),
        [&]() -> AlVal {
          return al_and(
            al_equal(al_head(xa_be_a64_mov_xloc(
              al_cons(al_sym("gpr"), int64_t{7}),
              al_cons(al_sym("mem-simd"), int64_t{-64}),
              fr,
              s0
            )), sexp(sexp(al_sym("ldur-x"), int64_t{7}, int64_t{29}, int64_t{-64}))),
            [&]() -> AlVal {
              return al_and(
                al_equal(al_head(xa_be_a64_mov_xloc(
                  al_cons(al_sym("mem-simd"), int64_t{-80}),
                  al_cons(al_sym("gpr"), int64_t{8}),
                  fr,
                  s0
                )), sexp(sexp(al_sym("stur-x"), int64_t{8}, int64_t{29}, int64_t{-80}))),
                [&]() -> AlVal {
                  return al_and(
                    xa_be_a64_pcmix_run(c1, fr),
                    [&]() -> AlVal {
                      return al_and(xa_be_a64_pcmix_run(c2, fr), [&]() -> AlVal { return xa_be_a64_pcmix_run(c3, fr); });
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

/// Peephole a single `and-bm x9, x10, #1; cmp x9, #0` test followed by `tail` (and a `.Lc0` flag-dead exit).
[[nodiscard]] AlVal xa_be_a64_cmp0_tst_case(auto tail) {
  return xa_be_a64_peephole(
    al_append(al_list(
      al_list(al_sym("lbl"), "cmp0_fn"),
      al_list(al_sym("and-bm"), int64_t{9}, int64_t{10}, int64_t{0}, int64_t{0}),
      al_list(al_sym("cmp-i"), int64_t{9}, int64_t{0})
    ), tail)
  );
}

/// Regression: the forward pass drops label 34's repeated `cmp x9, x23` (its only edge already set those flags), so
/// the backward pass must keep `lsl + cmp + b.le 34` unfused: a swapped `cmp-r-lsl` would invert what 34's reader sees.
[[nodiscard]] AlVal xa_be_a64_shcmp_reuse_selftest() {
  const auto out = xa_be_a64_peephole(
    al_list(
      al_list(al_sym("lbl"), "shcmp_reuse"),
      al_list(al_sym("ldur-x"), int64_t{4}, int64_t{19}, int64_t{3}),
      al_list(al_sym("ubfm"), int64_t{9}, int64_t{4}, int64_t{61}, int64_t{60}),
      al_list(al_sym("cmp-r"), int64_t{9}, int64_t{23}),
      al_list(al_sym("bcond"), "le", int64_t{34}),
      al_list(al_sym("movn"), int64_t{0}, int64_t{63}, int64_t{0}),
      al_list(al_sym("b"), int64_t{44}),
      al_list(al_sym("lbl"), int64_t{34}),
      al_list(al_sym("cmp-r"), int64_t{9}, int64_t{23}),
      al_list(al_sym("bcond"), "lt", int64_t{35}),
      al_list(al_sym("movn"), int64_t{0}, int64_t{31}, int64_t{0}),
      al_list(al_sym("b"), int64_t{44}),
      al_list(al_sym("lbl"), int64_t{35}),
      al_list(al_sym("movz"), int64_t{0}, int64_t{8}, int64_t{0}),
      al_list(al_sym("lbl"), int64_t{44}),
      al_list(al_sym("ret"))
    )
  );
  if ((!(al_truthy(xa_be_a64_ir_has_op_p(out, al_sym("cmp-r-lsl"))))) &&
    al_truthy(xa_be_a64_ir_has_exact_op_p(out, al_list(al_sym("cmp-r"), int64_t{9}, int64_t{23}))) &&
    al_truthy(xa_be_a64_ir_has_exact_op_p(out, al_list(al_sym("bcond"), "le", int64_t{34})))) {
    return true;
  } else {
    throw std::runtime_error(al_str(al_cat("a64 shifted-compare flag-reuse selftest failed: ", al_format_sexp(out))));
  }
}

/// Regression: `and-bm d; cmp-i d 0` -> `tst-bm` clears C (cmp #0 leaves C=1), so it must not fire before a
/// carry-dependent reader (b.hi/b.ls/b.hs/b.lo, cset/csel) or a branch whose local target reads the flags.
[[nodiscard]] AlVal xa_be_a64_cmp0_tst_selftest() {
  const auto exit_tail = al_list(
    al_list(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), ".Lc0"),
    al_list(al_sym("movz"), int64_t{0}, int64_t{2}, int64_t{0}),
    al_list(al_sym("ret"))
  );
  const auto r_hi = xa_be_a64_cmp0_tst_case(al_cons(al_list(al_sym("bcond"), "hi", ".Lc0"), exit_tail));
  const auto r_ls = xa_be_a64_cmp0_tst_case(al_cons(al_list(al_sym("bcond"), "ls", ".Lc0"), exit_tail));
  const auto r_hs = xa_be_a64_cmp0_tst_case(al_cons(al_list(al_sym("bcond"), "hs", ".Lc0"), exit_tail));
  const auto r_lo = xa_be_a64_cmp0_tst_case(al_cons(al_list(al_sym("bcond"), "lo", ".Lc0"), exit_tail));
  const auto r_cset = xa_be_a64_cmp0_tst_case(al_list(al_list(al_sym("cset"), int64_t{0}, "hs"), al_list(al_sym("ret"))));
  const auto r_csel = xa_be_a64_cmp0_tst_case(
    al_list(
      al_list(al_sym("csel"), int64_t{0}, int64_t{1}, int64_t{2}, "hi"),
      al_list(al_sym("ret"))
    )
  );
  const auto r_tgt = xa_be_a64_cmp0_tst_case(
    al_list(
      al_list(al_sym("bcond"), "gt", ".Lc1"),
      al_list(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}),
      al_list(al_sym("ret")),
      al_list(al_sym("lbl"), ".Lc1"),
      al_list(al_sym("cset"), int64_t{0}, "hi"),
      al_list(al_sym("ret"))
    )
  );
  const auto r_gt = xa_be_a64_cmp0_tst_case(al_cons(al_list(al_sym("bcond"), "gt", ".Lc0"), exit_tail));
  const auto r_cs_ne = xa_be_a64_cmp0_tst_case(al_list(al_list(al_sym("cset"), int64_t{0}, "ne"), al_list(al_sym("ret"))));
  const auto bad = [&]() -> AlVal {
    if (al_truthy(xa_be_a64_ir_has_op_p(r_hi, al_sym("tst-bm")))) {
      return al_sym("hi");
    } else if (al_truthy(xa_be_a64_ir_has_op_p(r_ls, al_sym("tst-bm")))) {
      return al_sym("ls");
    } else if (al_truthy(xa_be_a64_ir_has_op_p(r_hs, al_sym("tst-bm")))) {
      return al_sym("hs");
    } else if (al_truthy(xa_be_a64_ir_has_op_p(r_lo, al_sym("tst-bm")))) {
      return al_sym("lo");
    } else if (al_truthy(xa_be_a64_ir_has_op_p(r_cset, al_sym("tst-bm")))) {
      return al_sym("cset-hs");
    } else if (al_truthy(xa_be_a64_ir_has_op_p(r_csel, al_sym("tst-bm")))) {
      return al_sym("csel-hi");
    } else if (al_truthy(xa_be_a64_ir_has_op_p(r_tgt, al_sym("tst-bm")))) {
      return al_sym("target-hi");
    } else if (!(al_truthy(xa_be_a64_ir_has_exact_op_p(
      r_gt,
      al_list(al_sym("tst-bm"), int64_t{10}, int64_t{0}, int64_t{0})
    )))) {
      return al_sym("gt-fold");
    } else if (!(al_equal(r_cs_ne, al_list(
      al_list(al_sym("lbl"), "cmp0_fn"),
      al_list(al_sym("and-bm"), int64_t{0}, int64_t{10}, int64_t{0}, int64_t{0}),
      al_list(al_sym("ret"))
    )))) {
      return al_sym("cset-ne-fold");
    } else {
      return nullptr;
    }
  }();
  if (al_is_null(bad)) {
    return true;
  } else {
    throw std::runtime_error(al_str(al_cat("a64 cmp0->tst carry selftest failed: ", al_format_sexp(al_list(bad, r_hi, r_ls, r_hs, r_lo, r_cset, r_csel, r_tgt, r_gt, r_cs_ne)))));
  }
}

/// Add one write to each of `k` consecutive 8-byte frame slots starting at offset `off` in the write-count map `m`.
[[nodiscard]] AlVal xa_be_a64_r11_nil_bump(auto m, auto off, auto k) {
  if (k <= int64_t{0}) {
    return m;
  } else {
    const auto c = al_get(m, off);
    return xa_be_a64_r11_nil_bump(
      al_put(m, off, al_if(al_is_null(c), [&]() { return int64_t{1}; }, [&]() { return al_fx_add(c, int64_t{1}); })),
      al_fx_add(off, int64_t{8}),
      al_fx_sub(k, int64_t{1})
    );
  }
}

/// Record the slots one entry nil-init store writes for nil GPR `nreg` and address scratch `areg` (`16`/`17`);
/// returns `(cons m abase)`, or nil for a form, register or out-of-range immediate the prologue must never emit.
// local
[[nodiscard]] AlVal xa_be_a64_r11_nil_mark_reg(auto ins, auto m, auto abase, auto nreg, auto areg) {
  const auto op = al_head(ins);
  if (al_eq(op, al_sym("stur-x")) &&
    al_equal(al_nth(int64_t{1}, ins), nreg) &&
    al_equal(al_nth(int64_t{2}, ins), int64_t{29}) &&
    (al_nth(int64_t{3}, ins) >= int64_t{-256}) &&
    (al_nth(int64_t{3}, ins) <= int64_t{255})) {
    return al_cons(xa_be_a64_r11_nil_bump(m, al_nth(int64_t{3}, ins), int64_t{1}), abase);
  } else if (al_eq(op, al_sym("stp-off")) &&
    al_equal(al_nth(int64_t{1}, ins), nreg) &&
    al_equal(al_nth(int64_t{2}, ins), nreg) &&
    al_equal(al_nth(int64_t{3}, ins), int64_t{29}) &&
    (al_nth(int64_t{4}, ins) >= int64_t{-64}) &&
    (al_nth(int64_t{4}, ins) <= int64_t{63})) {
    return al_cons(xa_be_a64_r11_nil_bump(m, al_fx_mul(al_nth(int64_t{4}, ins), int64_t{8}), int64_t{2}), abase);
  } else if (al_eq(op, al_sym("stp-q-off")) &&
    al_equal(al_nth(int64_t{1}, ins), int64_t{31}) &&
    al_equal(al_nth(int64_t{2}, ins), int64_t{31}) &&
    al_equal(al_nth(int64_t{3}, ins), int64_t{29}) &&
    (al_nth(int64_t{4}, ins) >= int64_t{-64}) &&
    (al_nth(int64_t{4}, ins) <= int64_t{63})) {
    return al_cons(xa_be_a64_r11_nil_bump(m, al_fx_mul(al_nth(int64_t{4}, ins), int64_t{16}), int64_t{4}), abase);
  } else if (al_eq(op, al_sym("sub-i")) &&
    al_equal(al_nth(int64_t{1}, ins), areg) &&
    al_equal(al_nth(int64_t{2}, ins), int64_t{29})) {
    return al_cons(m, al_fx_sub(int64_t{0}, al_nth(int64_t{3}, ins)));
  } else if (al_eq(op, al_sym("str-x")) &&
    al_equal(al_nth(int64_t{1}, ins), nreg) &&
    al_equal(al_nth(int64_t{2}, ins), areg) &&
    (!al_is_null(abase))) {
    return al_cons(xa_be_a64_r11_nil_bump(m, al_fx_add(abase, al_nth(int64_t{3}, ins)), int64_t{1}), abase);
  } else {
    return nullptr;
  }
}

/// Record the slots one entry nil-init store writes, tracking the `x17 = x29 - k` base of large offsets; returns
/// `(cons m x17)`, or nil for a form, register or out-of-range immediate the prologue must never emit.
[[nodiscard]] AlVal xa_be_a64_r11_nil_mark(auto ins, auto m, auto x17) {
  return xa_be_a64_r11_nil_mark_reg(ins, m, x17, int64_t{16}, int64_t{17});
}

/// Walk emitted nil-init instructions for nil GPR `nreg` and address scratch `areg`, requiring broadcast before `stp-q`.
// local
[[nodiscard]] AlVal xa_be_a64_r11_nil_walk_reg(auto xs, auto m, auto abase, auto dup, auto nreg, auto areg) {
  if (al_is_null(xs)) {
    return m;
  } else if (al_equal(al_head(xs), al_list(al_sym("v-dup-gpr"), al_sym("d2"), int64_t{31}, nreg))) {
    return xa_be_a64_r11_nil_walk_reg(al_tail(xs), m, abase, true, nreg, areg);
  } else if (al_eq(al_head(al_head(xs)), al_sym("stp-q-off")) && (!al_truthy(dup))) {
    return nullptr;
  } else {
    const auto r = xa_be_a64_r11_nil_mark_reg(al_head(xs), m, abase, nreg, areg);
    if (al_is_null(r)) {
      return nullptr;
    } else {
      return xa_be_a64_r11_nil_walk_reg(al_tail(xs), al_head(r), al_tail(r), dup, nreg, areg);
    }
  }
}

/// Walk emitted nil-init instructions in order, requiring the nil broadcast before any vector pair store.
/// Returns the slot write-count map, or nil when any instruction is rejected.
[[nodiscard]] AlVal xa_be_a64_r11_nil_walk(auto xs, auto m, auto x17, auto dup) {
  return xa_be_a64_r11_nil_walk_reg(xs, m, x17, dup, int64_t{16}, int64_t{17});
}

/// True when counted slots `idx..lim-1` each have exactly one write in `m`.
[[nodiscard]] AlVal xa_be_a64_r11_nil_once_p(auto m, auto idx, auto lim) {
  if (idx >= lim) {
    return true;
  } else if (al_equal(al_get(m, xa_be_a64_gc_slot_off(idx)), int64_t{1})) {
    return xa_be_a64_r11_nil_once_p(m, al_fx_add(idx, int64_t{1}), lim);
  } else {
    return nullptr;
  }
}

/// True when nil initialization of slots `idx..lim-1` (both `x16` and `x17` nil-register paths) writes each slot once
/// and nothing else: no `N % 4` tail is missed and no store lands past the counted frame.
[[nodiscard]] AlVal xa_be_a64_r11_nil_exact_p(auto idx, auto lim) {
  const auto m16 = xa_be_a64_r11_nil_walk_reg(
    al_reverse(al_nth(int64_t{0}, xa_be_a64_init_nil_slots(idx, lim, al_list(nullptr, nullptr, nullptr)))),
    AlMap{},
    nullptr,
    nullptr,
    int64_t{16},
    int64_t{17}
  );
  const auto m17 = xa_be_a64_r11_nil_walk_reg(
    al_reverse(al_nth(int64_t{0}, xa_be_a64_init_nil_slots_reg(int64_t{17}, idx, lim, al_list(nullptr, nullptr, nullptr)))),
    AlMap{},
    nullptr,
    nullptr,
    int64_t{17},
    int64_t{16}
  );
  return al_and(
    (!al_is_null(m16)),
    [&]() -> AlVal {
      return al_and(
        (al_len(m16) == al_fx_sub(lim, idx)),
        [&]() -> AlVal {
          return al_and(
            xa_be_a64_r11_nil_once_p(m16, idx, lim),
            [&]() -> AlVal {
              return al_and(
                (!al_is_null(m17)),
                [&]() -> AlVal {
                  return al_and(
                    (al_len(m17) == al_fx_sub(lim, idx)),
                    [&]() -> AlVal {
                      return xa_be_a64_r11_nil_once_p(m17, idx, lim);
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

/// Check every root-slot start `idx..9` against every frame size from `lim` through 140 (past the 127-slot imm7 edge).
[[nodiscard]] AlVal xa_be_a64_r11_nil_sweep(auto idx, auto lim) {
  if (idx > int64_t{9}) {
    return true;
  } else if (lim > int64_t{140}) {
    return xa_be_a64_r11_nil_sweep(al_fx_add(idx, int64_t{1}), al_fx_add(idx, int64_t{1}));
  } else if (al_truthy(xa_be_a64_r11_nil_exact_p(idx, lim))) {
    return xa_be_a64_r11_nil_sweep(idx, al_fx_add(lim, int64_t{1}));
  } else {
    return nullptr;
  }
}

/// Build `n` placeholder instructions so latch-search bounds can be exercised.
[[nodiscard]] AlVal xa_be_a64_r11_nops(auto n, auto acc) {
  if (n <= int64_t{0}) {
    return acc;
  } else {
    return xa_be_a64_r11_nops(al_fx_sub(n, int64_t{1}), al_cons(sexp(al_sym("nop")), acc));
  }
}

/// Exercise branch-to-select acceptance for every arm form and each rejection guard (al/nv, cbz, non-unit or SP
/// adds, shifted or wide constants, SP destinations and arms longer than one instruction).
[[nodiscard]] AlVal xa_be_a64_r11_select_edge_p() {
  const auto j = sexp(sexp(al_sym("lbl"), int64_t{12}));
  return (al_equal(xa_be_a64_peep_branch_select(
      sexp(al_sym("bcond"), "lt", int64_t{12}),
      al_cons(sexp(al_sym("mov-rr"), int64_t{3}, int64_t{4}), j),
      int64_t{12}
    ), sexp(al_sym("csel"), int64_t{3}, int64_t{3}, int64_t{4}, "lt")) &&
    al_equal(xa_be_a64_peep_branch_select(
      sexp(al_sym("bcond"), "hi", int64_t{12}),
      al_cons(sexp(al_sym("neg-r"), int64_t{3}, int64_t{4}), j),
      int64_t{12}
    ), sexp(al_sym("csneg"), int64_t{3}, int64_t{3}, int64_t{4}, "hi")) &&
    al_equal(xa_be_a64_peep_branch_select(
      sexp(al_sym("bcond"), "vs", int64_t{12}),
      al_cons(sexp(al_sym("mvn-r"), int64_t{3}, int64_t{3}), j),
      int64_t{12}
    ), sexp(al_sym("csinv"), int64_t{3}, int64_t{3}, int64_t{3}, "vs")) &&
    al_equal(xa_be_a64_peep_branch_select(
      sexp(al_sym("bcond"), "mi", int64_t{12}),
      al_cons(sexp(al_sym("movz"), int64_t{5}, int64_t{0}, int64_t{0}), j),
      int64_t{12}
    ), sexp(al_sym("csel"), int64_t{5}, int64_t{5}, int64_t{31}, "mi")) &&
    al_equal(xa_be_a64_peep_branch_select(
      sexp(al_sym("bcond"), "pl", int64_t{12}),
      al_cons(sexp(al_sym("movz"), int64_t{5}, int64_t{1}, int64_t{0}), j),
      int64_t{12}
    ), sexp(al_sym("csinc"), int64_t{5}, int64_t{5}, int64_t{31}, "pl")) &&
    al_equal(xa_be_a64_peep_branch_select(
      sexp(al_sym("bcond"), "ne", int64_t{12}),
      sexp(
        sexp(al_sym("mov-rr"), int64_t{3}, int64_t{4}),
        sexp(al_sym("lbl"), int64_t{13}),
        sexp(al_sym("lbl"), int64_t{12})
      ),
      int64_t{12}
    ), sexp(al_sym("csel"), int64_t{3}, int64_t{3}, int64_t{4}, "ne")) &&
    al_is_null(xa_be_a64_peep_branch_select(
      sexp(al_sym("bcond"), "al", int64_t{12}),
      al_cons(sexp(al_sym("mov-rr"), int64_t{3}, int64_t{4}), j),
      int64_t{12}
    )) &&
    al_is_null(xa_be_a64_peep_branch_select(
      sexp(al_sym("bcond"), "nv", int64_t{12}),
      al_cons(sexp(al_sym("mov-rr"), int64_t{3}, int64_t{4}), j),
      int64_t{12}
    )) &&
    al_is_null(xa_be_a64_peep_branch_select(
      sexp(al_sym("cbz"), int64_t{3}, int64_t{12}),
      al_cons(sexp(al_sym("mov-rr"), int64_t{3}, int64_t{4}), j),
      int64_t{12}
    )) &&
    al_is_null(xa_be_a64_peep_branch_select(
      sexp(al_sym("bcond"), "eq", int64_t{12}),
      al_cons(sexp(al_sym("add-i"), int64_t{3}, int64_t{4}, int64_t{2}), j),
      int64_t{12}
    )) &&
    al_is_null(xa_be_a64_peep_branch_select(
      sexp(al_sym("bcond"), "eq", int64_t{12}),
      al_cons(sexp(al_sym("add-i"), int64_t{3}, int64_t{31}, int64_t{1}), j),
      int64_t{12}
    )) &&
    al_is_null(xa_be_a64_peep_branch_select(
      sexp(al_sym("bcond"), "eq", int64_t{12}),
      al_cons(sexp(al_sym("mov-rr"), int64_t{31}, int64_t{4}), j),
      int64_t{12}
    )) &&
    al_is_null(xa_be_a64_peep_branch_select(
      sexp(al_sym("bcond"), "eq", int64_t{12}),
      al_cons(sexp(al_sym("movz"), int64_t{3}, int64_t{1}, int64_t{1}), j),
      int64_t{12}
    )) &&
    al_is_null(xa_be_a64_peep_branch_select(
      sexp(al_sym("bcond"), "eq", int64_t{12}),
      al_cons(sexp(al_sym("movz"), int64_t{3}, int64_t{2}, int64_t{0}), j),
      int64_t{12}
    )) &&
    al_is_null(xa_be_a64_peep_branch_select(
      sexp(al_sym("bcond"), "eq", int64_t{12}),
      al_cons(sexp(al_sym("movn"), int64_t{3}, int64_t{1}, int64_t{0}), j),
      int64_t{12}
    )) &&
    al_is_null(xa_be_a64_peep_branch_select(
      sexp(al_sym("bcond"), "eq", int64_t{12}),
      al_cons(sexp(al_sym("sub-i"), int64_t{3}, int64_t{4}, int64_t{1}), j),
      int64_t{12}
    )) &&
    al_is_null(xa_be_a64_peep_branch_select(
      sexp(al_sym("bcond"), "eq", int64_t{12}),
      sexp(
        sexp(al_sym("mov-rr"), int64_t{3}, int64_t{4}),
        sexp(al_sym("add-i"), int64_t{3}, int64_t{3}, int64_t{1}),
        sexp(al_sym("lbl"), int64_t{12})
      ),
      int64_t{12}
    )));
}

/// Exercise loop rotation for cbz tests and terminator predecessors, and its al, compare-fuel, foreign-label,
/// latch-adjacency and latch-distance guards.
[[nodiscard]] AlVal xa_be_a64_r11_rotate_edge_p() {
  const auto cbz_ir = sexp(
    sexp(al_sym("lbl"), "f"),
    sexp(al_sym("movz"), int64_t{0}, int64_t{3}, int64_t{0}),
    sexp(al_sym("lbl"), int64_t{10}),
    sexp(al_sym("cbz"), int64_t{0}, int64_t{12}),
    sexp(al_sym("lbl"), int64_t{11}),
    sexp(al_sym("sub-i"), int64_t{0}, int64_t{0}, int64_t{1}),
    sexp(al_sym("b"), int64_t{10}),
    sexp(al_sym("lbl"), int64_t{12}),
    sexp(al_sym("ret"))
  );
  const auto cbz_out = sexp(
    sexp(al_sym("lbl"), "f"),
    sexp(al_sym("movz"), int64_t{0}, int64_t{3}, int64_t{0}),
    sexp(al_sym("b"), int64_t{10}),
    sexp(al_sym("lbl"), int64_t{11}),
    sexp(al_sym("sub-i"), int64_t{0}, int64_t{0}, int64_t{1}),
    sexp(al_sym("lbl"), int64_t{10}),
    sexp(al_sym("cbnz"), int64_t{0}, int64_t{11}),
    sexp(al_sym("lbl"), int64_t{12}),
    sexp(al_sym("ret"))
  );
  const auto ret_ir = sexp(
    sexp(al_sym("lbl"), "f"),
    sexp(al_sym("ret")),
    sexp(al_sym("lbl"), int64_t{10}),
    sexp(al_sym("cmp-i"), int64_t{0}, int64_t{3}),
    sexp(al_sym("bcond"), "ge", int64_t{12}),
    sexp(al_sym("lbl"), int64_t{11}),
    sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{1}),
    sexp(al_sym("b"), int64_t{10}),
    sexp(al_sym("lbl"), int64_t{12}),
    sexp(al_sym("ret"))
  );
  const auto ret_out = sexp(
    sexp(al_sym("lbl"), "f"),
    sexp(al_sym("ret")),
    sexp(al_sym("lbl"), int64_t{11}),
    sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{1}),
    sexp(al_sym("lbl"), int64_t{10}),
    sexp(al_sym("cmp-i"), int64_t{0}, int64_t{3}),
    sexp(al_sym("bcond"), "lt", int64_t{11}),
    sexp(al_sym("lbl"), int64_t{12}),
    sexp(al_sym("ret"))
  );
  const auto al_ir = sexp(
    sexp(al_sym("lbl"), "f"),
    sexp(al_sym("lbl"), int64_t{10}),
    sexp(al_sym("cmp-i"), int64_t{0}, int64_t{3}),
    sexp(al_sym("bcond"), "al", int64_t{12}),
    sexp(al_sym("lbl"), int64_t{11}),
    sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{1}),
    sexp(al_sym("b"), int64_t{10}),
    sexp(al_sym("lbl"), int64_t{12}),
    sexp(al_sym("ret"))
  );
  const auto fuel_ir = sexp(
    sexp(al_sym("lbl"), "f"),
    sexp(al_sym("lbl"), int64_t{10}),
    sexp(al_sym("cmp-i"), int64_t{0}, int64_t{3}),
    sexp(al_sym("cmp-i"), int64_t{1}, int64_t{3}),
    sexp(al_sym("tst-r"), int64_t{0}, int64_t{1}),
    sexp(al_sym("bcond"), "ge", int64_t{12}),
    sexp(al_sym("lbl"), int64_t{11}),
    sexp(al_sym("b"), int64_t{10}),
    sexp(al_sym("lbl"), int64_t{12}),
    sexp(al_sym("ret"))
  );
  const auto ext_ir = sexp(
    sexp(al_sym("lbl"), "f"),
    sexp(al_sym("lbl"), int64_t{10}),
    sexp(al_sym("cmp-i"), int64_t{0}, int64_t{3}),
    sexp(al_sym("bcond"), "ge", int64_t{12}),
    sexp(al_sym("lbl"), int64_t{11}),
    sexp(al_sym("lbl"), "g"),
    sexp(al_sym("b"), int64_t{10}),
    sexp(al_sym("lbl"), int64_t{12}),
    sexp(al_sym("ret"))
  );
  const auto gap_ir = sexp(
    sexp(al_sym("lbl"), "f"),
    sexp(al_sym("lbl"), int64_t{10}),
    sexp(al_sym("cmp-i"), int64_t{0}, int64_t{3}),
    sexp(al_sym("bcond"), "ge", int64_t{12}),
    sexp(al_sym("lbl"), int64_t{11}),
    sexp(al_sym("b"), int64_t{10}),
    sexp(al_sym("nop")),
    sexp(al_sym("lbl"), int64_t{12}),
    sexp(al_sym("ret"))
  );
  const auto far_ir = al_cons(sexp(al_sym("lbl"), "f"), al_cons(sexp(al_sym("lbl"), int64_t{10}), al_cons(sexp(al_sym("cbz"), int64_t{0}, int64_t{12}), al_cons(sexp(al_sym("lbl"), int64_t{11}), xa_be_a64_r11_nops(
    int64_t{96},
    sexp(
      sexp(al_sym("b"), int64_t{10}),
      sexp(al_sym("lbl"), int64_t{12}),
      sexp(al_sym("ret"))
    )
  )))));
  return (al_equal(xa_be_a64_peep_rotate_loops(cbz_ir, nullptr), cbz_out) &&
    al_equal(xa_be_a64_peep_rotate_loops(ret_ir, nullptr), ret_out) &&
    al_equal(xa_be_a64_peep_rotate_loops(al_ir, nullptr), al_ir) &&
    al_equal(xa_be_a64_peep_rotate_loops(fuel_ir, nullptr), fuel_ir) &&
    al_equal(xa_be_a64_peep_rotate_loops(ext_ir, nullptr), ext_ir) &&
    al_equal(xa_be_a64_peep_rotate_loops(gap_ir, nullptr), gap_ir) &&
    al_equal(xa_be_a64_peep_rotate_loops(far_ir, nullptr), far_ir));
}

/// Exercise address folding across an independent load against aliasing middles (writes to an address component,
/// index reads of the temporary, stores), a stored address, nonzero displacements and a shift/width mismatch.
[[nodiscard]] AlVal xa_be_a64_r11_addr_edge_p() {
  const auto adr = sexp(al_sym("add-r"), int64_t{13}, int64_t{8}, int64_t{12});
  const auto mem = sexp(al_sym("ldur-x"), int64_t{15}, int64_t{13}, int64_t{0});
  return (al_equal(xa_be_a64_peep_bwd_fold_addr_middle(
      adr,
      sexp(al_sym("ldur-x"), int64_t{14}, int64_t{9}, int64_t{8}),
      mem,
      int64_t{0}
    ), sexp(al_sym("ldr-rx"), int64_t{15}, int64_t{8}, int64_t{12}, int64_t{0})) &&
    al_is_null(xa_be_a64_peep_bwd_fold_addr_middle(
      adr,
      sexp(al_sym("ldur-x"), int64_t{12}, int64_t{9}, int64_t{8}),
      mem,
      int64_t{0}
    )) &&
    al_is_null(xa_be_a64_peep_bwd_fold_addr_middle(
      adr,
      sexp(al_sym("ldur-x"), int64_t{13}, int64_t{9}, int64_t{8}),
      mem,
      int64_t{0}
    )) &&
    al_is_null(xa_be_a64_peep_bwd_fold_addr_middle(
      adr,
      sexp(al_sym("ldr-rx"), int64_t{14}, int64_t{9}, int64_t{13}, int64_t{1}),
      mem,
      int64_t{0}
    )) &&
    al_is_null(xa_be_a64_peep_bwd_fold_addr_middle(
      adr,
      sexp(al_sym("str-x"), int64_t{14}, int64_t{9}, int64_t{8}),
      mem,
      int64_t{0}
    )) &&
    al_is_null(xa_be_a64_peep_bwd_fold_addr_middle(
      adr,
      sexp(al_sym("ldur-x"), int64_t{14}, int64_t{9}, int64_t{8}),
      sexp(al_sym("stur-x"), int64_t{13}, int64_t{13}, int64_t{0}),
      int64_t{0}
    )) &&
    al_is_null(xa_be_a64_peep_bwd_fold_addr_middle(
      adr,
      sexp(al_sym("ldur-x"), int64_t{14}, int64_t{9}, int64_t{8}),
      sexp(al_sym("ldur-x"), int64_t{15}, int64_t{13}, int64_t{8}),
      int64_t{0}
    )) &&
    al_is_null(xa_be_a64_peep_bwd_fold_addr_middle(
      sexp(al_sym("add-r-lsl"), int64_t{13}, int64_t{8}, int64_t{12}, int64_t{2}),
      sexp(al_sym("ldur-x"), int64_t{14}, int64_t{9}, int64_t{8}),
      mem,
      int64_t{0}
    )));
}

/// Exercise adjacent frame reload removal against register, width, pair-slot, header-word and alloca-floor mismatches.
[[nodiscard]] AlVal xa_be_a64_r11_reload_edge_p() {
  const auto keep = sexp(
    sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-24}),
    sexp(al_sym("ldur-x"), int64_t{1}, int64_t{29}, int64_t{-24}),
    sexp(al_sym("stur-w"), int64_t{2}, int64_t{29}, int64_t{-32}),
    sexp(al_sym("ldur-x"), int64_t{2}, int64_t{29}, int64_t{-32}),
    sexp(al_sym("stp-off"), int64_t{3}, int64_t{4}, int64_t{29}, int64_t{-6}),
    sexp(al_sym("ldur-x"), int64_t{3}, int64_t{29}, int64_t{-40}),
    sexp(al_sym("stur-x"), int64_t{5}, int64_t{29}, int64_t{-8}),
    sexp(al_sym("ldur-x"), int64_t{5}, int64_t{29}, int64_t{-8}),
    sexp(al_sym("stur-x"), int64_t{6}, int64_t{29}, int64_t{-72}),
    sexp(al_sym("ldur-x"), int64_t{6}, int64_t{29}, int64_t{-72}),
    sexp(al_sym("ret"))
  );
  const auto drop = sexp(
    sexp(al_sym("stp-off"), int64_t{3}, int64_t{3}, int64_t{29}, int64_t{-6}),
    sexp(al_sym("ldur-x"), int64_t{3}, int64_t{29}, int64_t{-40}),
    sexp(al_sym("ldur-x"), int64_t{3}, int64_t{29}, int64_t{-48}),
    sexp(al_sym("ret"))
  );
  return (al_equal(xa_be_a64_peep_final_reloads(keep, int64_t{-64}, nullptr), keep) &&
    al_equal(xa_be_a64_peep_final_reloads(drop, int64_t{-64}, nullptr), sexp(
      sexp(al_sym("stp-off"), int64_t{3}, int64_t{3}, int64_t{29}, int64_t{-6}),
      sexp(al_sym("ret"))
    )));
}

/// Exhaustive and edge-case checks for the R5 late peepholes; returns the name of the first failing family, or nil.
[[nodiscard]] AlVal xa_be_a64_r11_peep_edge_selftest() {
  if (!(al_truthy(xa_be_a64_r11_nil_sweep(int64_t{0}, int64_t{0})))) {
    return "nil-init sweep";
  } else if (!(al_truthy(xa_be_a64_r11_nil_exact_p(int64_t{0}, int64_t{257})) &&
    al_truthy(xa_be_a64_r11_nil_exact_p(int64_t{3}, int64_t{300})) &&
    al_truthy(xa_be_a64_r11_nil_exact_p(int64_t{119}, int64_t{127})) &&
    al_truthy(xa_be_a64_r11_nil_exact_p(int64_t{122}, int64_t{140})) &&
    al_truthy(xa_be_a64_r11_nil_exact_p(int64_t{126}, int64_t{131})) &&
    al_truthy(xa_be_a64_r11_nil_exact_p(int64_t{127}, int64_t{135})))) {
    return "nil-init edges";
  } else if (!al_truthy(xa_be_a64_r11_select_edge_p())) {
    return "branch-select";
  } else if (!al_truthy(xa_be_a64_r11_rotate_edge_p())) {
    return "loop rotation";
  } else if (!al_truthy(xa_be_a64_r11_addr_edge_p())) {
    return "address folding";
  } else if (!al_truthy(xa_be_a64_r11_reload_edge_p())) {
    return "frame reloads";
  } else {
    return nullptr;
  }
}

/// Round 6 AArch64 selftest covering branch-sensitive const/tag propagation, signed range-check fusion,
/// 3-insn mul+pure+add -> madd, movz sinking, CFG [x28+224] MV-clear DSE, sibling TCO, and cold-call shrink-wrapping.
[[nodiscard]] AlVal xa_be_a64_r6_codegen_selftest() {
  [[maybe_unused]] const auto _branch_sensitive_const_tag_vals = xa_be_a64_r6_codegen_selftest_branch_sensitive_const_tag();
  const auto kt_out = al_head(_branch_sensitive_const_tag_vals);
  const auto tag_out = al_nth(int64_t{1}, _branch_sensitive_const_tag_vals);
  const auto rng_out = al_nth(int64_t{2}, _branch_sensitive_const_tag_vals);
  const auto rng2_out = al_nth(int64_t{3}, _branch_sensitive_const_tag_vals);
  const auto rng_bad_out = al_nth(int64_t{4}, _branch_sensitive_const_tag_vals);
  const auto madd_out = al_nth(int64_t{5}, _branch_sensitive_const_tag_vals);
  const auto sink_out = al_nth(int64_t{6}, _branch_sensitive_const_tag_vals);
  const auto mv_fwd_out = al_nth(int64_t{7}, _branch_sensitive_const_tag_vals);
  const auto mv_bwd_out = al_nth(int64_t{8}, _branch_sensitive_const_tag_vals);
  const auto mv_keep_out = al_nth(int64_t{9}, _branch_sensitive_const_tag_vals);
  const auto fr_tco = al_nth(int64_t{10}, _branch_sensitive_const_tag_vals);
  const auto tco_out = al_nth(int64_t{11}, _branch_sensitive_const_tag_vals);
  const auto tco_esc_out = xa_be_a64_r6_codegen_selftest_tco_esc_out(fr_tco);
  [[maybe_unused]] const auto _cold_call_shrink_wrap_vals = xa_be_a64_r6_codegen_selftest_cold_call_shrink_wrap(
    kt_out,
    tag_out,
    rng_out,
    rng2_out,
    rng_bad_out,
    madd_out,
    sink_out,
    mv_fwd_out,
    mv_bwd_out,
    mv_keep_out,
    fr_tco,
    tco_out,
    tco_esc_out
  );
  const auto ok_kt = al_head(_cold_call_shrink_wrap_vals);
  const auto ok_tag = al_nth(int64_t{1}, _cold_call_shrink_wrap_vals);
  const auto ok_rng = al_nth(int64_t{2}, _cold_call_shrink_wrap_vals);
  const auto ok_rng2 = al_nth(int64_t{3}, _cold_call_shrink_wrap_vals);
  const auto ok_rng_bad = al_nth(int64_t{4}, _cold_call_shrink_wrap_vals);
  const auto ok_madd = al_nth(int64_t{5}, _cold_call_shrink_wrap_vals);
  const auto ok_sink = al_nth(int64_t{6}, _cold_call_shrink_wrap_vals);
  const auto ok_mv = al_nth(int64_t{7}, _cold_call_shrink_wrap_vals);
  const auto ok_tco = al_nth(int64_t{8}, _cold_call_shrink_wrap_vals);
  const auto ok_cc = al_nth(int64_t{9}, _cold_call_shrink_wrap_vals);
  const auto ok_adv = al_nth(int64_t{10}, _cold_call_shrink_wrap_vals);
  if (al_truthy(ok_kt) &&
    al_truthy(ok_tag) &&
    al_truthy(ok_rng) &&
    al_truthy(ok_rng2) &&
    al_truthy(ok_rng_bad) &&
    al_truthy(ok_madd) &&
    al_truthy(ok_sink) &&
    al_truthy(ok_mv) &&
    al_truthy(ok_tco) &&
    al_truthy(ok_cc) &&
    al_truthy(ok_adv)) {
    return true;
  } else {
    throw std::runtime_error(al_str(al_cat("a64 R6 codegen selftest failed: ", al_format_sexp(al_list(
  al_sym("kt"),
  ok_kt,
  al_sym("tag"),
  ok_tag,
  al_sym("rng"),
  ok_rng,
  al_sym("rng2"),
  ok_rng2,
  al_sym("rbad"),
  ok_rng_bad,
  al_sym("madd"),
  ok_madd,
  al_sym("sink"),
  ok_sink,
  al_sym("mv"),
  ok_mv,
  al_sym("tco"),
  ok_tco,
  al_sym("cc"),
  ok_cc,
  al_sym("adv"),
  ok_adv
)))));
  }
}

/// Check segment of `xa-be-a64-r6-codegen-selftest`: Branch-sensitive const/tag folding + negative back-edge check
/// Evaluates bindings `kt-ir` through `tco-out` in order and returns the list (kt-out tag-out rng-out rng2-out rng-bad-out madd-out sink-out mv-fwd-out mv-bwd-out mv-keep-out fr-tco tco-out) consumed by later checks.
// local
[[nodiscard]] AlVal xa_be_a64_r6_codegen_selftest_branch_sensitive_const_tag() {
  const auto kt_ir = sexp(
    sexp(al_sym("lbl"), "r6_kt"),
    sexp(al_sym("cbz"), int64_t{0}, int64_t{10}),
    sexp(al_sym("cmp-i"), int64_t{0}, int64_t{0}),
    sexp(al_sym("bcond"), "eq", int64_t{20}),
    sexp(al_sym("ret")),
    sexp(al_sym("lbl"), int64_t{10}),
    sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
    sexp(al_sym("cbz"), int64_t{0}, int64_t{20}),
    sexp(al_sym("movz"), int64_t{0}, int64_t{9}, int64_t{0}),
    sexp(al_sym("lbl"), int64_t{20}),
    sexp(al_sym("ret"))
  );
  const auto kt_out = xa_be_a64_peephole(kt_ir);
  const auto tag_ir = sexp(
    sexp(al_sym("lbl"), "r6_tag"),
    sexp(al_sym("and-bm"), int64_t{1}, int64_t{19}, int64_t{0}, int64_t{2}),
    sexp(al_sym("cmp-i"), int64_t{1}, int64_t{1}),
    sexp(al_sym("bcond"), "ne", int64_t{10}),
    sexp(al_sym("bl"), "rt_b_cons"),
    sexp(al_sym("cmp-i"), int64_t{19}, int64_t{7}),
    sexp(al_sym("bcond"), "eq", int64_t{10}),
    sexp(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}),
    sexp(al_sym("ret")),
    sexp(al_sym("lbl"), int64_t{10}),
    sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
    sexp(al_sym("ret"))
  );
  const auto tag_out = xa_be_a64_peephole(tag_ir);
  const auto rng_ir = sexp(
    sexp(al_sym("lbl"), "r6_rng"),
    sexp(al_sym("cmp-i"), int64_t{0}, int64_t{384}),
    sexp(al_sym("bcond"), "lt", int64_t{20}),
    sexp(al_sym("cmp-i"), int64_t{0}, int64_t{456}),
    sexp(al_sym("bcond"), "le", int64_t{30}),
    sexp(al_sym("lbl"), int64_t{20}),
    sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
    sexp(al_sym("ret")),
    sexp(al_sym("lbl"), int64_t{30}),
    sexp(al_sym("movz"), int64_t{0}, int64_t{8}, int64_t{0}),
    sexp(al_sym("ret"))
  );
  const auto rng_out = xa_be_a64_peephole(rng_ir);
  const auto rng2_ir = sexp(
    sexp(al_sym("lbl"), "r6_rng2"),
    sexp(al_sym("cmp-i"), int64_t{2}, int64_t{776}),
    sexp(al_sym("bcond"), "ge", int64_t{10}),
    sexp(al_sym("b"), int64_t{20}),
    sexp(al_sym("lbl"), int64_t{10}),
    sexp(al_sym("cmp-i"), int64_t{2}, int64_t{976}),
    sexp(al_sym("bcond"), "le", int64_t{30}),
    sexp(al_sym("lbl"), int64_t{20}),
    sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
    sexp(al_sym("ret")),
    sexp(al_sym("lbl"), int64_t{30}),
    sexp(al_sym("movz"), int64_t{0}, int64_t{8}, int64_t{0}),
    sexp(al_sym("ret"))
  );
  const auto rng2_out = xa_be_a64_peephole(rng2_ir);
  const auto rng_bad_ir = sexp(
    sexp(al_sym("lbl"), "r6_rng_bad"),
    sexp(al_sym("movz"), int64_t{16}, int64_t{99}, int64_t{0}),
    sexp(al_sym("cmp-i"), int64_t{0}, int64_t{384}),
    sexp(al_sym("bcond"), "lt", int64_t{20}),
    sexp(al_sym("cmp-i"), int64_t{0}, int64_t{456}),
    sexp(al_sym("bcond"), "le", int64_t{30}),
    sexp(al_sym("lbl"), int64_t{20}),
    sexp(al_sym("mov-rr"), int64_t{0}, int64_t{16}),
    sexp(al_sym("ret")),
    sexp(al_sym("lbl"), int64_t{30}),
    sexp(al_sym("mov-rr"), int64_t{0}, int64_t{16}),
    sexp(al_sym("ret"))
  );
  const auto rng_bad_out = xa_be_a64_peephole(rng_bad_ir);
  const auto madd_ir = sexp(
    sexp(al_sym("lbl"), "r6_madd"),
    sexp(al_sym("mul"), int64_t{9}, int64_t{2}, int64_t{3}),
    sexp(al_sym("sub-i"), int64_t{10}, int64_t{10}, int64_t{384}),
    sexp(al_sym("add-r"), int64_t{0}, int64_t{9}, int64_t{10}),
    sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
    sexp(al_sym("ret"))
  );
  const auto madd_out = xa_be_a64_peephole(madd_ir);
  const auto sink_ir = sexp(
    sexp(al_sym("lbl"), "r6_sink"),
    sexp(al_sym("movz"), int64_t{0}, int64_t{16}, int64_t{0}),
    sexp(al_sym("cbz"), int64_t{1}, int64_t{10}),
    sexp(al_sym("mov-rr"), int64_t{0}, int64_t{2}),
    sexp(al_sym("ret")),
    sexp(al_sym("lbl"), int64_t{10}),
    sexp(al_sym("mov-rr"), int64_t{1}, int64_t{0}),
    sexp(al_sym("mov-rr"), int64_t{0}, int64_t{2}),
    sexp(al_sym("bl"), "rt_b_vec_ref"),
    sexp(al_sym("ret"))
  );
  const auto sink_out = xa_be_a64_peephole(sink_ir);
  const auto mv_fwd_ir = sexp(
    sexp(al_sym("lbl"), "r6_mvf"),
    sexp(al_sym("cbz"), int64_t{0}, int64_t{10}),
    sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
    sexp(al_sym("b"), int64_t{20}),
    sexp(al_sym("lbl"), int64_t{10}),
    sexp(al_sym("bl"), "rt_b_cons"),
    sexp(al_sym("lbl"), int64_t{20}),
    sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
    sexp(al_sym("ret"))
  );
  const auto mv_fwd_out = xa_be_a64_peep_mvclr_opt(mv_fwd_ir, nullptr);
  const auto mv_bwd_ir = sexp(
    sexp(al_sym("lbl"), "r6_mvb"),
    sexp(al_sym("bl"), "xfn_foo"),
    sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
    sexp(al_sym("bl"), "xfn_bar"),
    sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
    sexp(al_sym("ret"))
  );
  const auto mv_bwd_out = xa_be_a64_peep_mvclr_opt(mv_bwd_ir, nullptr);
  const auto mv_keep_ir = sexp(
    sexp(al_sym("lbl"), "r6_mvk"),
    sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
    sexp(al_sym("bl"), "xfn_mv"),
    sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{224}),
    sexp(al_sym("ret"))
  );
  const auto mv_keep_out = xa_be_a64_peep_mvclr_opt(mv_keep_ir, nullptr);
  const auto fr_tco = std::vector<AlVal>{
    al_sym("fr"),
    true,
    nullptr,
    int64_t{1},
    int64_t{0},
    int64_t{1},
    int64_t{0},
    nullptr,
    sexp(al_cons("x19", int64_t{-16})),
    nullptr,
    nullptr,
    nullptr,
    int64_t{0},
    int64_t{0},
    int64_t{0},
    int64_t{0},
    int64_t{16},
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    int64_t{0},
    int64_t{0},
    nullptr,
    int64_t{0},
    nullptr,
  };
  const auto tco_ir = sexp(
    sexp(al_sym("lbl"), "r6_tco"),
    sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
    sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
    sexp(al_sym("bl"), "rt_b_cons"),
    sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
    sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
    sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
    sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
    sexp(al_sym("ret"))
  );
  const auto tco_out = xa_be_a64_peep_sibling_tco(tco_ir, fr_tco, nullptr, nullptr);
  return al_list(
    kt_out,
    tag_out,
    rng_out,
    rng2_out,
    rng_bad_out,
    madd_out,
    sink_out,
    mv_fwd_out,
    mv_bwd_out,
    mv_keep_out,
    fr_tco,
    tco_out
  );
}

/// Runs `tco-esc-ir` (an escaping `x29`) and `tco-raise-ir` (a runtime callee that can raise, whose backtrace needs the
/// caller's frame) through the sibling TCO for `xa-be-a64-r6-codegen-selftest`, returning both outputs appended.
// local
[[nodiscard]] AlVal xa_be_a64_r6_codegen_selftest_tco_esc_out(auto fr_tco) {
  const auto tco_esc_ir = sexp(
    sexp(al_sym("lbl"), "r6_tco_esc"),
    sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
    sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
    sexp(al_sym("add-i"), int64_t{0}, int64_t{29}, int64_t{16}),
    sexp(al_sym("bl"), "rt_b_cons"),
    sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
    sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
    sexp(al_sym("ret"))
  );
  const auto tco_raise_ir = sexp(
    sexp(al_sym("lbl"), "r6_tco_raise"),
    sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
    sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
    sexp(al_sym("bl"), "rt_b_vec_ref"),
    sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
    sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
    sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
    sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
    sexp(al_sym("ret"))
  );
  const auto tco_esc_out = xa_be_a64_peep_sibling_tco(tco_esc_ir, fr_tco, nullptr, nullptr);
  return xa_append_fast(
    tco_esc_out,
    xa_be_a64_peep_sibling_tco(tco_raise_ir, fr_tco, nullptr, nullptr)
  );
}

/// Check segment of `xa-be-a64-r6-codegen-selftest`: Cold-call shrink-wrap (positive frameless hot path + negative cold-setup cs-write guard)
/// Evaluates bindings `cc-ok-ir` through `ok-adv` in order and returns the list (ok-kt ok-tag ok-rng ok-rng2 ok-rng-bad ok-madd ok-sink ok-mv ok-tco ok-cc ok-adv) consumed by later checks.
// local
[[nodiscard]] AlVal xa_be_a64_r6_codegen_selftest_cold_call_shrink_wrap(auto kt_out, auto tag_out, auto rng_out, auto rng2_out, auto rng_bad_out, auto madd_out, auto sink_out, auto mv_fwd_out, auto mv_bwd_out, auto mv_keep_out, auto fr_tco, auto tco_out, auto tco_esc_out) {
  const auto cc_ok_ir = sexp(
    sexp(al_sym("lbl"), "r6_cc_ok"),
    sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
    sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
    sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
    sexp(al_sym("movz"), int64_t{16}, int64_t{1}, int64_t{0}),
    sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-8}),
    sexp(al_sym("stur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
    sexp(al_sym("mov-rr"), int64_t{19}, int64_t{0}),
    sexp(al_sym("cbz"), int64_t{1}, int64_t{10}),
    sexp(al_sym("mov-rr"), int64_t{0}, int64_t{19}),
    sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
    sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
    sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
    sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
    sexp(al_sym("ret")),
    sexp(al_sym("lbl"), int64_t{10}),
    sexp(al_sym("mov-rr"), int64_t{0}, int64_t{19}),
    sexp(al_sym("bl"), "rt_b_char_code_at"),
    sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{19}),
    sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
    sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
    sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
    sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
    sexp(al_sym("ret"))
  );
  const auto cc_ok_out = xa_be_a64_cold_call_sw(cc_ok_ir, fr_tco, nullptr, nullptr, nullptr, xa_cmod_new());
  const auto cc_bad_ir = sexp(
    sexp(al_sym("lbl"), "r6_cc_bad"),
    sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
    sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
    sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
    sexp(al_sym("movz"), int64_t{16}, int64_t{1}, int64_t{0}),
    sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-8}),
    sexp(al_sym("stur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
    sexp(al_sym("mov-rr"), int64_t{19}, int64_t{0}),
    sexp(al_sym("cbz"), int64_t{1}, int64_t{10}),
    sexp(al_sym("mov-rr"), int64_t{0}, int64_t{19}),
    sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
    sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
    sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
    sexp(al_sym("ret")),
    sexp(al_sym("lbl"), int64_t{10}),
    sexp(al_sym("add-i"), int64_t{19}, int64_t{19}, int64_t{8}),
    sexp(al_sym("mov-rr"), int64_t{0}, int64_t{19}),
    sexp(al_sym("bl"), "rt_b_char_code_at"),
    sexp(al_sym("mov-rr"), int64_t{0}, int64_t{19}),
    sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
    sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
    sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
    sexp(al_sym("ret"))
  );
  const auto cc_bad_out = xa_be_a64_cold_call_sw(cc_bad_ir, fr_tco, nullptr, nullptr, nullptr, xa_cmod_new());
  const auto x16_edge_ir = sexp(
    sexp(al_sym("lbl"), "r6_x16e"),
    sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
    sexp(al_sym("cbz"), int64_t{0}, int64_t{10}),
    sexp(al_sym("ret")),
    sexp(al_sym("lbl"), int64_t{10}),
    sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
    sexp(al_sym("mov-rr"), int64_t{0}, int64_t{16}),
    sexp(al_sym("ret"))
  );
  const auto x16_edge_out = xa_be_a64_peephole(x16_edge_ir);
  const auto cc_x16_ir = sexp(
    sexp(al_sym("lbl"), "r6_cc_x16"),
    sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
    sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
    sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
    sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
    sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-8}),
    sexp(al_sym("mul"), int64_t{0}, int64_t{0}, int64_t{16}),
    sexp(al_sym("cbz"), int64_t{1}, int64_t{10}),
    sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
    sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
    sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
    sexp(al_sym("ret")),
    sexp(al_sym("lbl"), int64_t{10}),
    sexp(al_sym("bl"), "rt_b_char_code_at"),
    sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
    sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
    sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
    sexp(al_sym("ret"))
  );
  const auto cc_x16_out = xa_be_a64_cold_call_sw(cc_x16_ir, fr_tco, nullptr, nullptr, nullptr, xa_cmod_new());
  const auto inv_flag_m = al_put(AlMap{}, int64_t{20}, al_list(al_sym("ret"), nullptr, nullptr, true, nullptr));
  const auto inv_flag_bad = xa_be_a64_sw_parse_inv_split(
    int64_t{10},
    sexp(
      sexp(al_sym("bcond"), "le", int64_t{20}),
      sexp(al_sym("cmp-i"), int64_t{0}, int64_t{5}),
      sexp(al_sym("bcond"), "eq", int64_t{20})
    ),
    int64_t{0},
    nullptr,
    nullptr,
    int64_t{0},
    inv_flag_m
  );
  const auto mv_ft_ir = sexp(
    sexp(al_sym("lbl"), "r6_mvft"),
    sexp(al_sym("cbz"), int64_t{0}, int64_t{10}),
    sexp(al_sym("bl"), "xfn_maybe_mv"),
    sexp(al_sym("lbl"), int64_t{10}),
    sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
    sexp(al_sym("ret"))
  );
  const auto mv_ft_out = xa_be_a64_peep_mvclr_opt(mv_ft_ir, nullptr);
  const auto ren0 = al_put(al_put(AlMap{}, int64_t{0}, int64_t{10}), int64_t{3}, int64_t{11});
  const auto st_ret = xa_be_a64_sw_build_direct_stub(
    al_list(al_sym("ret"), nullptr, nullptr, true, nullptr),
    AlMap{},
    ren0,
    int64_t{0},
    nullptr
  );
  const auto st_tail = xa_be_a64_sw_build_direct_stub(
    al_list(al_sym("tail"), nullptr, "xfn_g", nullptr, nullptr),
    AlMap{},
    ren0,
    int64_t{0},
    nullptr
  );
  const auto ok_kt = al_and(
    (!(al_truthy(xa_be_a64_ir_has_exact_op_p(kt_out, al_list(al_sym("cmp-i"), int64_t{0}, int64_t{0}))))),
    [&]() -> AlVal {
      return al_and(
        (!(al_truthy(xa_be_a64_ir_has_exact_op_p(
          kt_out,
          al_list(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0})
        )))),
        [&]() -> AlVal {
          return xa_be_a64_ir_has_exact_op_p(kt_out, al_list(al_sym("b"), int64_t{20}));
        }
      );
    }
  );
  const auto ok_tag = (!(al_truthy(xa_be_a64_ir_has_exact_op_p(tag_out, al_list(al_sym("cmp-i"), int64_t{19}, int64_t{7})))));
  const auto ok_rng = al_and(
    xa_be_a64_ir_has_exact_op_p(
      rng_out,
      al_list(al_sym("sub-i"), int64_t{16}, int64_t{0}, int64_t{384})
    ),
    [&]() -> AlVal {
      return xa_be_a64_ir_has_exact_op_p(rng_out, al_list(al_sym("cmp-i"), int64_t{16}, int64_t{72}));
    }
  );
  const auto ok_rng2 = al_and(
    xa_be_a64_ir_has_exact_op_p(
      rng2_out,
      al_list(al_sym("sub-i"), int64_t{16}, int64_t{2}, int64_t{776})
    ),
    [&]() -> AlVal {
      return xa_be_a64_ir_has_exact_op_p(
        rng2_out,
        al_list(al_sym("cmp-i"), int64_t{16}, int64_t{200})
      );
    }
  );
  const auto ok_rng_bad = (!(al_truthy(xa_be_a64_ir_has_exact_op_p(
    rng_bad_out,
    al_list(al_sym("sub-i"), int64_t{16}, int64_t{0}, int64_t{384})
  ))));
  const auto ok_madd = xa_be_a64_ir_has_exact_op_p(
    madd_out,
    al_list(al_sym("madd"), int64_t{0}, int64_t{2}, int64_t{3}, int64_t{10})
  );
  const auto ok_sink = al_and(
    xa_be_a64_ir_has_exact_op_p(
      sink_out,
      al_list(al_sym("movz"), int64_t{1}, int64_t{16}, int64_t{0})
    ),
    [&]() -> AlVal {
      return (!(al_truthy(xa_be_a64_ir_has_exact_op_p(
        sink_out,
        al_list(al_sym("movz"), int64_t{0}, int64_t{16}, int64_t{0})
      ))));
    }
  );
  const auto ok_mv = ((xa_be_a64_ir_count_op_loop(mv_fwd_out, al_sym("str-x"), int64_t{0}) == int64_t{1}) &&
    (xa_be_a64_ir_count_op_loop(mv_bwd_out, al_sym("str-x"), int64_t{0}) == int64_t{1}) &&
    (xa_be_a64_ir_count_op_loop(mv_keep_out, al_sym("str-x"), int64_t{0}) == int64_t{1}));
  const auto ok_tco = al_and(
    xa_be_a64_ir_has_exact_op_p(tco_out, al_list(al_sym("b"), "rt_b_cons")),
    [&]() -> AlVal {
      return al_and(
        (!(al_truthy(xa_be_a64_ir_has_op_p(tco_out, al_sym("bl"))))),
        [&]() -> AlVal {
          return al_and(
            xa_be_a64_ir_has_exact_op_p(tco_esc_out, al_list(al_sym("bl"), "rt_b_cons")),
            [&]() -> AlVal {
              return al_and(
                xa_be_a64_ir_has_exact_op_p(tco_esc_out, al_list(al_sym("bl"), "rt_b_vec_ref")),
                [&]() -> AlVal {
                  return (!(al_truthy(xa_be_a64_ir_has_exact_op_p(tco_esc_out, al_list(al_sym("b"), "rt_b_vec_ref")))));
                }
              );
            }
          );
        }
      );
    }
  );
  const auto ok_cc = al_and(
    (!(al_equal(al_nth(int64_t{1}, cc_ok_out), sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2})))),
    [&]() -> AlVal {
      return al_and(
        xa_be_a64_ir_has_op_p(cc_ok_out, al_sym("stp-pre")),
        [&]() -> AlVal {
          return al_equal(cc_bad_out, cc_bad_ir);
        }
      );
    }
  );
  const auto ok_adv = al_and(
    xa_be_a64_ir_has_exact_op_p(
      x16_edge_out,
      al_list(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0})
    ),
    [&]() -> AlVal {
      return al_and(
        al_equal(cc_x16_out, cc_x16_ir),
        [&]() -> AlVal {
          return al_and(
            al_is_null(inv_flag_bad),
            [&]() -> AlVal {
              return al_and(
                (xa_be_a64_ir_count_op_loop(mv_ft_out, al_sym("str-x"), int64_t{0}) == int64_t{1}),
                [&]() -> AlVal {
                  return al_and(
                    xa_be_a64_ir_has_exact_op_p(st_ret, al_list(al_sym("mov-rr"), int64_t{0}, int64_t{10})),
                    [&]() -> AlVal {
                      return al_and(
                        (!(al_truthy(xa_be_a64_ir_has_exact_op_p(st_ret, al_list(al_sym("mov-rr"), int64_t{3}, int64_t{11}))))),
                        [&]() -> AlVal {
                          return al_and(
                            xa_be_a64_ir_has_exact_op_p(st_tail, al_list(al_sym("mov-rr"), int64_t{0}, int64_t{10})),
                            [&]() -> AlVal {
                              return xa_be_a64_ir_has_exact_op_p(st_tail, al_list(al_sym("mov-rr"), int64_t{3}, int64_t{11}));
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
  return al_list(
    ok_kt,
    ok_tag,
    ok_rng,
    ok_rng2,
    ok_rng_bad,
    ok_madd,
    ok_sink,
    ok_mv,
    ok_tco,
    ok_cc,
    ok_adv
  );
}

/// Scan instructions after an AArch64 unwind landing pad to confirm `x19..x22` are reloaded from
/// `[x29, -16..-40]` before the first `bl` call.
[[nodiscard]] AlVal xa_be_a64_pad_reloads_roots_scan(auto xs, auto mask) {
  if (al_is_null(xs)) {
    return (mask == int64_t{15});
  } else if (al_eq(al_head(al_head(xs)), al_sym("bl"))) {
    return (mask == int64_t{15});
  } else if (al_equal(al_head(xs), al_list(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}))) {
    return xa_be_a64_pad_reloads_roots_scan(al_tail(xs), (mask | int64_t{1}));
  } else if (al_equal(al_head(xs), al_list(al_sym("ldur-x"), int64_t{20}, int64_t{29}, int64_t{-24}))) {
    return xa_be_a64_pad_reloads_roots_scan(al_tail(xs), (mask | int64_t{2}));
  } else if (al_equal(al_head(xs), al_list(al_sym("ldur-x"), int64_t{21}, int64_t{29}, int64_t{-32}))) {
    return xa_be_a64_pad_reloads_roots_scan(al_tail(xs), (mask | int64_t{4}));
  } else if (al_equal(al_head(xs), al_list(al_sym("ldur-x"), int64_t{22}, int64_t{29}, int64_t{-40}))) {
    return xa_be_a64_pad_reloads_roots_scan(al_tail(xs), (mask | int64_t{8}));
  } else {
    return xa_be_a64_pad_reloads_roots_scan(al_tail(xs), mask);
  }
}

/// Locate unwind landing pad `lbl` in trampoline IR and verify `x19..x22` reload before any `bl`.
[[nodiscard]] AlVal xa_be_a64_pad_reloads_roots_p(auto ir, auto lbl) {
  if (al_is_null(ir)) {
    return nullptr;
  } else if (al_equal(al_head(ir), al_list(al_sym("lbl"), lbl))) {
    return xa_be_a64_pad_reloads_roots_scan(al_tail(ir), int64_t{0});
  } else {
    return xa_be_a64_pad_reloads_roots_p(al_tail(ir), lbl);
  }
}

/// Verify Round-12 AArch64 codegen wins (`ccmp-i` encoding/checker, monotonic `ccmp-i`/`csel` MV receive,
/// non-faulting diamond-to-`csel` folding with RAW/`x16`/NZCV/refcount guards, and known-condition jump threading).
[[nodiscard]] AlVal xa_be_a64_r12_selftest() {
  const auto w_ccmp_eq = xa_be_a64_inst_word(
    al_list(al_sym("ccmp-i"), int64_t{17}, int64_t{1}, int64_t{4}, "eq"),
    int64_t{0},
    AlMap{}
  );
  const auto w_ccmp_gt = xa_be_a64_inst_word(
    al_list(al_sym("ccmp-i"), int64_t{17}, int64_t{2}, int64_t{4}, "gt"),
    int64_t{0},
    AlMap{}
  );
  const auto chk_ok = al_head(xa_be_a64_check_ir_full(
    al_list(
      al_list(al_sym("lbl"), "f"),
      al_list(al_sym("ccmp-i"), int64_t{17}, int64_t{1}, int64_t{4}, "eq"),
      al_list(al_sym("ret"))
    ),
    nullptr,
    int64_t{0},
    true,
    int64_t{0}
  ));
  const auto chk_bad_imm = al_is_null(al_head(xa_be_a64_check_ir_full(
    al_list(
      al_list(al_sym("lbl"), "f"),
      al_list(al_sym("ccmp-i"), int64_t{17}, int64_t{32}, int64_t{4}, "eq"),
      al_list(al_sym("ret"))
    ),
    nullptr,
    int64_t{0},
    true,
    int64_t{0}
  )));
  const auto chk_bad_nzcv = al_is_null(al_head(xa_be_a64_check_ir_full(
    al_list(
      al_list(al_sym("lbl"), "f"),
      al_list(al_sym("ccmp-i"), int64_t{17}, int64_t{1}, int64_t{16}, "eq"),
      al_list(al_sym("ret"))
    ),
    nullptr,
    int64_t{0},
    true,
    int64_t{0}
  )));
  const auto fr_mv = std::vector<AlVal>{
    al_sym("a64-frame"),
    true,
    nullptr,
    int64_t{2},
    int64_t{0},
    int64_t{3},
    int64_t{2},
    sexp("x19", "x20"),
    nullptr,
    nullptr,
    nullptr,
    AlMap{},
    int64_t{-48},
    int64_t{-64},
    int64_t{-80},
    int64_t{-96},
    int64_t{96},
    AlMap{},
    nullptr,
    AlMap{},
    nullptr,
    int64_t{0},
    int64_t{0},
    AlMap{},
    int64_t{32},
    AlMap{},
  };
  const auto mv3_ir = al_reverse(al_nth(int64_t{0}, xa_be_a64_emit_mv_gpr_recv_core(
    sexp("x0", "x1", "x2"),
    al_list(
      al_cons(al_sym("gpr"), int64_t{0}),
      al_cons(al_sym("gpr"), int64_t{1}),
      al_cons(al_sym("gpr"), int64_t{2})
    ),
    al_list(true, true, true),
    fr_mv,
    nullptr,
    al_list(nullptr, nullptr, xa_cmod_new())
  )));
  const auto mv4s_ir = al_reverse(al_nth(int64_t{0}, xa_be_a64_emit_mv_gpr_recv_core(
    sexp("x0", "x1", "x2", "x3"),
    al_list(
      al_cons(al_sym("gpr"), int64_t{0}),
      al_cons(al_sym("gpr"), int64_t{1}),
      al_cons(al_sym("gpr"), int64_t{2}),
      al_cons(al_sym("gpr"), int64_t{3})
    ),
    al_list(true, nullptr, true, true),
    fr_mv,
    nullptr,
    al_list(nullptr, nullptr, xa_cmod_new())
  )));
  const auto mv3_ok = al_and(
    xa_be_a64_ir_has_exact_op_p(
      mv3_ir,
      al_list(al_sym("ldp-off"), int64_t{17}, int64_t{16}, int64_t{28}, int64_t{27})
    ),
    [&]() -> AlVal {
      return al_and(
        xa_be_a64_ir_has_exact_op_p(
          mv3_ir,
          al_list(al_sym("ccmp-i"), int64_t{17}, int64_t{1}, int64_t{4}, "eq")
        ),
        [&]() -> AlVal {
          return al_and(
            xa_be_a64_ir_has_exact_op_p(
              mv3_ir,
              al_list(al_sym("ccmp-i"), int64_t{17}, int64_t{2}, int64_t{4}, "gt")
            ),
            [&]() -> AlVal {
              return al_and(
                (xa_be_a64_ir_count_op_loop(mv3_ir, al_sym("csel"), int64_t{0}) == int64_t{2}),
                [&]() -> AlVal {
                  return al_and(
                    (!(al_truthy(xa_be_a64_ir_has_op_p(mv3_ir, al_sym("bcond"))))),
                    [&]() -> AlVal {
                      return al_and(
                        xa_be_a64_ir_has_exact_op_p(
                          mv4s_ir,
                          al_list(al_sym("ldp-off"), int64_t{17}, int64_t{16}, int64_t{28}, int64_t{27})
                        ),
                        [&]() -> AlVal {
                          return al_and(
                            xa_be_a64_ir_has_exact_op_p(
                              mv4s_ir,
                              al_list(al_sym("ccmp-i"), int64_t{17}, int64_t{2}, int64_t{4}, "eq")
                            ),
                            [&]() -> AlVal {
                              return al_and(
                                xa_be_a64_ir_has_exact_op_p(
                                  mv4s_ir,
                                  al_list(al_sym("ccmp-i"), int64_t{17}, int64_t{3}, int64_t{4}, "gt")
                                ),
                                [&]() -> AlVal {
                                  return ((xa_be_a64_ir_count_op_loop(mv4s_ir, al_sym("csel"), int64_t{0}) == int64_t{2}) &&
                                    (!(al_truthy(xa_be_a64_ir_has_op_p(mv4s_ir, al_sym("bcond"))))));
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
  const auto dia_bool = xa_be_a64_peephole(
    al_list(
      al_list(al_sym("cmp-r"), int64_t{1}, int64_t{2}),
      al_list(al_sym("bcond"), "eq", int64_t{10}),
      al_list(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
      al_list(al_sym("b"), int64_t{11}),
      al_list(al_sym("lbl"), int64_t{10}),
      al_list(al_sym("adr-ldr-x"), int64_t{0}, "xsym_t"),
      al_list(al_sym("lbl"), int64_t{11}),
      al_list(al_sym("ret"))
    )
  );
  const auto dia_alu = xa_be_a64_peephole(
    al_list(
      al_list(al_sym("cmp-i"), int64_t{1}, int64_t{0}),
      al_list(al_sym("bcond"), "gt", int64_t{10}),
      al_list(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{8}),
      al_list(al_sym("b"), int64_t{11}),
      al_list(al_sym("lbl"), int64_t{10}),
      al_list(al_sym("sub-i"), int64_t{0}, int64_t{0}, int64_t{8}),
      al_list(al_sym("lbl"), int64_t{11}),
      al_list(al_sym("ret"))
    )
  );
  const auto dia_cbz = xa_be_a64_peephole(
    al_list(
      al_list(al_sym("cbz"), int64_t{1}, int64_t{10}),
      al_list(al_sym("mov-rr"), int64_t{0}, int64_t{2}),
      al_list(al_sym("b"), int64_t{11}),
      al_list(al_sym("lbl"), int64_t{10}),
      al_list(al_sym("mov-rr"), int64_t{0}, int64_t{3}),
      al_list(al_sym("lbl"), int64_t{11}),
      al_list(al_sym("ret"))
    )
  );
  const auto dia_heap_no = xa_be_a64_peephole(
    al_list(
      al_list(al_sym("cmp-i"), int64_t{1}, int64_t{0}),
      al_list(al_sym("bcond"), "eq", int64_t{10}),
      al_list(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
      al_list(al_sym("b"), int64_t{11}),
      al_list(al_sym("lbl"), int64_t{10}),
      al_list(al_sym("ldur-x"), int64_t{0}, int64_t{2}, int64_t{7}),
      al_list(al_sym("lbl"), int64_t{11}),
      al_list(al_sym("ret"))
    )
  );
  const auto dia_nzcv_no = xa_be_a64_peephole(
    al_list(
      al_list(al_sym("cmp-i"), int64_t{4}, int64_t{5}),
      al_list(al_sym("cbz"), int64_t{1}, int64_t{10}),
      al_list(al_sym("mov-rr"), int64_t{0}, int64_t{2}),
      al_list(al_sym("b"), int64_t{11}),
      al_list(al_sym("lbl"), int64_t{10}),
      al_list(al_sym("mov-rr"), int64_t{0}, int64_t{3}),
      al_list(al_sym("lbl"), int64_t{11}),
      al_list(al_sym("csel"), int64_t{0}, int64_t{0}, int64_t{4}, "eq"),
      al_list(al_sym("ret"))
    )
  );
  const auto dia_ok = al_and(
    xa_be_a64_ir_has_op_p(dia_bool, al_sym("csel")),
    [&]() -> AlVal {
      return al_and(
        (!(al_truthy(xa_be_a64_ir_has_op_p(dia_bool, al_sym("bcond"))))),
        [&]() -> AlVal {
          return al_and(
            xa_be_a64_ir_has_op_p(dia_alu, al_sym("csel")),
            [&]() -> AlVal {
              return al_and(
                (!(al_truthy(xa_be_a64_ir_has_op_p(dia_alu, al_sym("bcond"))))),
                [&]() -> AlVal {
                  return al_and(
                    xa_be_a64_ir_has_exact_op_p(
                      dia_cbz,
                      al_list(al_sym("csel"), int64_t{0}, int64_t{3}, int64_t{2}, "eq")
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        (!(al_truthy(xa_be_a64_ir_has_op_p(dia_cbz, al_sym("cbz"))))),
                        [&]() -> AlVal {
                          return al_and(
                            (!(al_truthy(xa_be_a64_ir_has_op_p(dia_heap_no, al_sym("csel"))))),
                            [&]() -> AlVal {
                              return al_and(
                                xa_be_a64_ir_has_op_p(dia_heap_no, al_sym("cbz")),
                                [&]() -> AlVal {
                                  return xa_be_a64_ir_has_op_p(dia_nzcv_no, al_sym("cbz"));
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
  const auto thr_ir = xa_be_a64_peep_thread_jmps(
    al_list(
      al_list(al_sym("cbnz"), int64_t{0}, int64_t{10}),
      al_list(al_sym("cbz"), int64_t{0}, int64_t{10}),
      al_list(al_sym("ret")),
      al_list(al_sym("lbl"), int64_t{10}),
      al_list(al_sym("cbz"), int64_t{0}, int64_t{20}),
      al_list(al_sym("lbl"), int64_t{11}),
      al_list(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}),
      al_list(al_sym("ret")),
      al_list(al_sym("lbl"), int64_t{20}),
      al_list(al_sym("movz"), int64_t{0}, int64_t{2}, int64_t{0}),
      al_list(al_sym("ret"))
    )
  );
  const auto thr_bp_ir = xa_be_a64_peep_thread_jmps_bp(
    al_list(
      al_list(al_sym("tbnz"), int64_t{23}, int64_t{63}, int64_t{10}),
      al_list(al_sym("tbnz"), int64_t{23}, int64_t{63}, int64_t{30}),
      al_list(al_sym("tbnz"), int64_t{23}, int64_t{63}, int64_t{40}),
      al_list(al_sym("ret")),
      al_list(al_sym("lbl"), int64_t{10}),
      al_list(al_sym("tbnz"), int64_t{23}, int64_t{63}, int64_t{20}),
      al_list(al_sym("ret")),
      al_list(al_sym("lbl"), int64_t{30}),
      al_list(al_sym("tbnz"), int64_t{23}, int64_t{63}, int64_t{20}),
      al_list(al_sym("ret")),
      al_list(al_sym("lbl"), int64_t{40}),
      al_list(al_sym("tbnz"), int64_t{23}, int64_t{63}, int64_t{10}),
      al_list(al_sym("ret")),
      al_list(al_sym("lbl"), int64_t{20}),
      al_list(al_sym("ret"))
    ),
    al_put(AlMap{}, int64_t{10}, true)
  );
  const auto thr_ok = al_and(
    xa_be_a64_ir_has_exact_op_p(thr_ir, al_list(al_sym("cbnz"), int64_t{0}, int64_t{11})),
    [&]() -> AlVal {
      return al_and(
        xa_be_a64_ir_has_exact_op_p(thr_ir, al_list(al_sym("cbz"), int64_t{0}, int64_t{20})),
        [&]() -> AlVal {
          return al_and(
            xa_be_a64_ir_has_exact_op_p(
              thr_bp_ir,
              al_list(al_sym("tbnz"), int64_t{23}, int64_t{63}, int64_t{10})
            ),
            [&]() -> AlVal {
              return al_and(
                xa_be_a64_ir_has_exact_op_p(
                  thr_bp_ir,
                  al_list(al_sym("tbnz"), int64_t{23}, int64_t{63}, int64_t{20})
                ),
                [&]() -> AlVal {
                  return xa_be_a64_ir_has_exact_op_p(
                    thr_bp_ir,
                    al_list(al_sym("tbnz"), int64_t{23}, int64_t{63}, int64_t{40})
                  );
                }
              );
            }
          );
        }
      );
    }
  );
  const auto sm_out = xa_be_a64_peephole(
    sexp(
      sexp(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
      sexp(al_sym("cbnz"), int64_t{9}, int64_t{11}),
      sexp(al_sym("and-r"), int64_t{5}, int64_t{8}, int64_t{19}),
      sexp(al_sym("b"), int64_t{12}),
      sexp(al_sym("lbl"), int64_t{13}),
      sexp(al_sym("sub-i"), int64_t{5}, int64_t{0}, int64_t{1}),
      sexp(al_sym("lbl"), int64_t{11}),
      sexp(al_sym("lbl"), int64_t{12}),
      sexp(al_sym("ret"))
    )
  );
  const auto sm_rev = xa_be_a64_peephole(
    sexp(
      sexp(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
      sexp(al_sym("cbnz"), int64_t{9}, int64_t{11}),
      sexp(al_sym("and-r"), int64_t{5}, int64_t{8}, int64_t{19}),
      sexp(al_sym("b"), int64_t{12}),
      sexp(al_sym("lbl"), int64_t{13}),
      sexp(al_sym("sub-i"), int64_t{5}, int64_t{0}, int64_t{1}),
      sexp(al_sym("lbl"), int64_t{12}),
      sexp(al_sym("lbl"), int64_t{11}),
      sexp(al_sym("ret"))
    )
  );
  const auto sm_ent = xa_be_a64_peephole(
    sexp(
      sexp(al_sym("lbl"), int64_t{11}),
      sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{5}),
      sexp(al_sym("cbz"), int64_t{0}, int64_t{12}),
      sexp(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
      sexp(al_sym("cbnz"), int64_t{9}, int64_t{11}),
      sexp(al_sym("movz"), int64_t{5}, int64_t{9}, int64_t{0}),
      sexp(al_sym("lbl"), int64_t{12}),
      sexp(al_sym("ret"))
    )
  );
  const auto sm_ok = ((xa_be_a64_ir_index_exact(
      sm_out,
      al_list(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
      int64_t{0}
    ) >= int64_t{0}) &&
    (xa_be_a64_ir_index_exact(
      sm_out,
      al_list(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
      int64_t{0}
    ) < xa_be_a64_ir_index_exact(
      sm_out,
      al_list(al_sym("cbnz"), int64_t{9}, int64_t{12}),
      int64_t{0}
    )) &&
    (xa_be_a64_ir_index_exact(
      sm_rev,
      al_list(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
      int64_t{0}
    ) >= int64_t{0}) &&
    (xa_be_a64_ir_index_exact(
      sm_rev,
      al_list(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
      int64_t{0}
    ) < xa_be_a64_ir_index_exact(
      sm_rev,
      al_list(al_sym("cbnz"), int64_t{9}, int64_t{11}),
      int64_t{0}
    )) &&
    (xa_be_a64_ir_index_exact(
      sm_ent,
      al_list(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
      int64_t{0}
    ) > xa_be_a64_ir_index_exact(
      sm_ent,
      al_list(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{5}),
      int64_t{0}
    )));
  if (al_equal(w_ccmp_eq, int64_t{4198566436LL}) &&
    al_equal(w_ccmp_gt, int64_t{4198681124LL}) &&
    al_truthy(chk_ok) &&
    al_truthy(chk_bad_imm) &&
    al_truthy(chk_bad_nzcv) &&
    al_truthy(mv3_ok) &&
    al_truthy(dia_ok) &&
    al_truthy(thr_ok) &&
    al_truthy(sm_ok)) {
    return true;
  } else {
    throw std::runtime_error(al_str(al_cat("a64 r12 selftest failed: ", al_format_sexp(al_list(
  al_sym("weq"),
  w_ccmp_eq,
  al_sym("wgt"),
  w_ccmp_gt,
  al_sym("chk"),
  chk_ok,
  al_sym("bimm"),
  chk_bad_imm,
  al_sym("bnzcv"),
  chk_bad_nzcv,
  al_sym("mv3"),
  mv3_ok,
  al_sym("dia"),
  dia_ok,
  al_sym("thr"),
  thr_ok,
  al_sym("sm"),
  sm_ok,
  al_sym("dbool"),
  dia_bool,
  al_sym("dalu"),
  dia_alu,
  al_sym("dcbz"),
  dia_cbz,
  al_sym("dheap"),
  dia_heap_no,
  al_sym("dnzcv"),
  dia_nzcv_no,
  al_sym("smout"),
  sm_out,
  al_sym("smrev"),
  sm_rev,
  al_sym("sment"),
  sm_ent
)))));
  }
}

/// Decode the low word of a small ELF fixture's 64-bit header field using the Stage-0 reader primitives.
// local
[[nodiscard]] AlVal xa_be_a64_test_read_u32(auto s, auto i) {
  return (al_at(s, i) | (al_shl(al_at(s, al_fx_add(i, int64_t{1})), int64_t{8}) | (al_shl(al_at(s, al_fx_add(i, int64_t{2})), int64_t{16}) | al_shl(al_at(s, al_fx_add(i, int64_t{3})), int64_t{24}))));
}

/// Exercise file/memory sizes and a data relocation to a moved standalone buffer.
// local
[[nodiscard]] AlVal xa_be_a64_acr_bss_selftest() {
  const auto forms = sexp(sexp(al_sym("lbl"), "_start"));
  const auto ch = xa_be_a64_stream_finish_chunk(xa_be_a64_stream_add_fn_ir(forms, int64_t{0}, xa_be_a64_stream_new(int64_t{0}, nullptr)));
  const auto rt_data = sexp(sexp(al_sym("lbl"), "rt_unix_fd_tab"), sexp(al_sym("zeros"), int64_t{32768}));
  const auto user_data = sexp(sexp(al_sym("lbl"), "ptr"), sexp(al_sym("addr"), "rt_unix_fd_tab"));
  const auto elf = xa_be_a64_link_acr_packed(al_list(ch), rt_data, user_data);
  const auto s = xa_chunks_to_bytes(al_tail(elf));
  const auto data_off = xa_be_a64_test_read_u32(s, int64_t{128});
  const auto data_va = xa_be_a64_test_read_u32(s, int64_t{136});
  return ((xa_be_a64_test_read_u32(s, int64_t{152}) == int64_t{8}) &&
    (xa_be_a64_test_read_u32(s, int64_t{160}) == int64_t{32784}) &&
    (al_len(s) == al_fx_add(data_off, int64_t{8})) &&
    (xa_be_a64_test_read_u32(s, data_off) == al_fx_add(data_va, int64_t{16})));
}

/// Exercise a split pair, both GPR dependencies, and the signed scaled offset limits.
// local
[[nodiscard]] AlVal xa_be_a64_r16_pair_selftest() {
  const auto split = sexp(
    sexp(al_sym("ldur-x"), int64_t{1}, int64_t{29}, int64_t{-16}),
    sexp(al_sym("add-i"), int64_t{5}, int64_t{2}, int64_t{1}),
    sexp(al_sym("add-i"), int64_t{6}, int64_t{1}, int64_t{2}),
    sexp(al_sym("ldur-x"), int64_t{2}, int64_t{29}, int64_t{-8})
  );
  const auto blocked = sexp(
    sexp(al_sym("ldur-x"), int64_t{1}, int64_t{29}, int64_t{-16}),
    sexp(al_sym("add-i"), int64_t{5}, int64_t{1}, int64_t{1}),
    sexp(al_sym("add-i"), int64_t{6}, int64_t{2}, int64_t{2}),
    sexp(al_sym("ldur-x"), int64_t{2}, int64_t{29}, int64_t{-8})
  );
  const auto out_of_range = sexp(
    sexp(al_sym("ldr-x"), int64_t{1}, int64_t{0}, int64_t{512}),
    sexp(al_sym("movz"), int64_t{4}, int64_t{1}, int64_t{0}),
    sexp(al_sym("movz"), int64_t{5}, int64_t{1}, int64_t{0}),
    sexp(al_sym("ldr-x"), int64_t{2}, int64_t{0}, int64_t{520})
  );
  const auto base_changed = sexp(
    sexp(al_sym("str-x"), int64_t{1}, int64_t{3}, int64_t{0}),
    sexp(al_sym("add-i"), int64_t{3}, int64_t{3}, int64_t{8}),
    sexp(al_sym("movz"), int64_t{4}, int64_t{1}, int64_t{0}),
    sexp(al_sym("str-x"), int64_t{2}, int64_t{3}, int64_t{8})
  );
  return (al_equal(xa_be_a64_peep_pair_ldst(split, nullptr), sexp(
      sexp(al_sym("add-i"), int64_t{5}, int64_t{2}, int64_t{1}),
      sexp(al_sym("ldp-off"), int64_t{1}, int64_t{2}, int64_t{29}, int64_t{-2}),
      sexp(al_sym("add-i"), int64_t{6}, int64_t{1}, int64_t{2})
    )) &&
    al_equal(xa_be_a64_peep_pair_ldst(blocked, nullptr), blocked) &&
    al_equal(xa_be_a64_peep_pair_ldst(base_changed, nullptr), base_changed) &&
    al_equal(xa_be_a64_peep_pair_ldst(out_of_range, nullptr), out_of_range) &&
    al_equal(xa_be_a64_peep_pair_ldst(
      sexp(
        sexp(al_sym("ldr-x"), int64_t{1}, int64_t{0}, int64_t{512}),
        sexp(al_sym("movz"), int64_t{4}, int64_t{1}, int64_t{0}),
        sexp(al_sym("movz"), int64_t{5}, int64_t{1}, int64_t{0}),
        sexp(al_sym("ldr-x"), int64_t{2}, int64_t{0}, int64_t{504})
      ),
      nullptr
    ), sexp(
      sexp(al_sym("movz"), int64_t{4}, int64_t{1}, int64_t{0}),
      sexp(al_sym("movz"), int64_t{5}, int64_t{1}, int64_t{0}),
      sexp(al_sym("ldp-off"), int64_t{2}, int64_t{1}, int64_t{0}, int64_t{63})
    )));
}

/// Place one branch at an exact signed displacement and check both streaming and non-streaming layout.
// local
[[nodiscard]] AlVal xa_be_a64_r16_branch_limit(auto op, auto far_op, auto limit, auto delta) {
  const auto bit_p = al_eq(op, al_sym("tbz"));
  const auto br = al_if(al_truthy(bit_p), [&]() { return al_list(op, int64_t{0}, int64_t{63}, int64_t{2}); }, [&]() { return al_list(op, int64_t{0}, int64_t{2}); });
  const auto forms = [&]() -> AlVal {
    if (delta < int64_t{0}) {
      return al_list(
        al_list(al_sym("lbl"), int64_t{2}),
        al_list(al_sym("ret")),
        al_list(al_sym("zeros"), al_fx_sub(al_fx_sub(int64_t{0}, delta), int64_t{4})),
        br,
        al_list(al_sym("ret"))
      );
    } else {
      return al_list(
        br,
        al_list(al_sym("zeros"), al_fx_sub(delta, int64_t{4})),
        al_list(al_sym("lbl"), int64_t{2}),
        al_list(al_sym("ret"))
      );
    }
  }();
  const auto layout = xa_be_a64_fn_layout_fixpoint(forms, int64_t{0}, int64_t{4194304}, AlMap{}, nullptr);
  const auto raw = xa_be_a64_layout_code_fixpoint(forms, int64_t{0}, int64_t{4194304});
  const auto expected = al_if(((delta >= al_fx_sub(int64_t{0}, limit)) && (delta < limit)), [&]() { return op; }, [&]() { return far_op; });
  const auto pos = ((delta < int64_t{0}) ? int64_t{3} : int64_t{0});
  return (al_eq(al_head(al_nth(pos, al_nth(int64_t{4}, layout))), expected) &&
    al_eq(al_head(al_nth(pos, al_nth(int64_t{2}, raw))), expected));
}

/// Check both endpoints, and require a second layout round when a long CBZ pushes TBZ out of range.
// local
[[nodiscard]] AlVal xa_be_a64_r16_branch_selftest() {
  const auto cascade = sexp(
    sexp(al_sym("tbz"), int64_t{0}, int64_t{63}, int64_t{1}),
    sexp(al_sym("cbnz"), int64_t{1}, int64_t{2}),
    sexp(al_sym("zeros"), int64_t{32756}),
    sexp(al_sym("lbl"), int64_t{1}),
    sexp(al_sym("ret")),
    sexp(al_sym("zeros"), int64_t{1048576}),
    sexp(al_sym("lbl"), int64_t{2}),
    sexp(al_sym("ret"))
  );
  const auto wide = al_nth(int64_t{4}, xa_be_a64_fn_layout_fixpoint(cascade, int64_t{0}, int64_t{4194304}, AlMap{}, nullptr));
  const auto wide_raw = al_nth(int64_t{2}, xa_be_a64_layout_code_fixpoint(cascade, int64_t{0}, int64_t{4194304}));
  return al_and(
    xa_be_a64_r16_branch_limit(
      al_sym("tbz"),
      al_sym("tbz-far"),
      int64_t{32768},
      int64_t{32764}
    ),
    [&]() -> AlVal {
      return al_and(
        xa_be_a64_r16_branch_limit(
          al_sym("tbz"),
          al_sym("tbz-far"),
          int64_t{32768},
          int64_t{32768}
        ),
        [&]() -> AlVal {
          return al_and(
            xa_be_a64_r16_branch_limit(
              al_sym("tbz"),
              al_sym("tbz-far"),
              int64_t{32768},
              int64_t{-32768}
            ),
            [&]() -> AlVal {
              return al_and(
                xa_be_a64_r16_branch_limit(
                  al_sym("tbz"),
                  al_sym("tbz-far"),
                  int64_t{32768},
                  int64_t{-32772}
                ),
                [&]() -> AlVal {
                  return al_and(
                    xa_be_a64_r16_branch_limit(
                      al_sym("cbnz"),
                      al_sym("cbnz-far"),
                      int64_t{1048576},
                      int64_t{1048572}
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        xa_be_a64_r16_branch_limit(
                          al_sym("cbnz"),
                          al_sym("cbnz-far"),
                          int64_t{1048576},
                          int64_t{1048576}
                        ),
                        [&]() -> AlVal {
                          return al_and(
                            xa_be_a64_r16_branch_limit(
                              al_sym("cbnz"),
                              al_sym("cbnz-far"),
                              int64_t{1048576},
                              int64_t{-1048576}
                            ),
                            [&]() -> AlVal {
                              return al_and(
                                xa_be_a64_r16_branch_limit(
                                  al_sym("cbnz"),
                                  al_sym("cbnz-far"),
                                  int64_t{1048576},
                                  int64_t{-1048580}
                                ),
                                [&]() -> AlVal {
                                  return (al_equal(al_head(wide), al_list(al_sym("tbz-far"), int64_t{0}, int64_t{63}, int64_t{1})) &&
                                    al_equal(al_head(al_tail(wide)), al_list(al_sym("cbnz-far"), int64_t{1}, int64_t{2})) &&
                                    al_equal(wide_raw, wide));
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

/// Verify `xa-be-a64-cold-call-sw` never clobbers a later entry-copy source register (`x1..x7`)
/// when remapping an earlier callee-saved register (e.g. `(mov-rr 19 0) (mov-rr 20 7)`).
[[nodiscard]] AlVal xa_be_a64_ccsw_ec_clobber_selftest() {
  const auto fr2 = std::vector<AlVal>{
    al_sym("a64-frame"),
    nullptr,
    nullptr,
    int64_t{0},
    int64_t{0},
    int64_t{0},
    int64_t{0},
    nullptr,
    sexp(al_cons("x19", int64_t{-16}), al_cons("x20", int64_t{-24})),
    nullptr,
    nullptr,
    nullptr,
    int64_t{-48},
    int64_t{-64},
    int64_t{-80},
    int64_t{-96},
    int64_t{32},
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    int64_t{0},
    int64_t{0},
    nullptr,
    int64_t{24},
    nullptr,
    int64_t{0},
    nullptr,
  };
  const auto fr3 = std::vector<AlVal>{
    al_sym("a64-frame"),
    nullptr,
    nullptr,
    int64_t{0},
    int64_t{0},
    int64_t{0},
    int64_t{0},
    nullptr,
    sexp(
      al_cons("x19", int64_t{-16}),
      al_cons("x20", int64_t{-24}),
      al_cons("x21", int64_t{-32})
    ),
    nullptr,
    nullptr,
    nullptr,
    int64_t{-48},
    int64_t{-64},
    int64_t{-80},
    int64_t{-96},
    int64_t{32},
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    int64_t{0},
    int64_t{0},
    nullptr,
    int64_t{32},
    nullptr,
    int64_t{0},
    nullptr,
  };
  const auto body = sexp(
    sexp(al_sym("add-i"), int64_t{8}, int64_t{1}, int64_t{1}),
    sexp(al_sym("add-i"), int64_t{9}, int64_t{2}, int64_t{1}),
    sexp(al_sym("add-i"), int64_t{10}, int64_t{3}, int64_t{1}),
    sexp(al_sym("add-i"), int64_t{11}, int64_t{4}, int64_t{1}),
    sexp(al_sym("add-i"), int64_t{12}, int64_t{4}, int64_t{2}),
    sexp(al_sym("add-r"), int64_t{13}, int64_t{8}, int64_t{9}),
    sexp(al_sym("add-r"), int64_t{14}, int64_t{10}, int64_t{11}),
    sexp(al_sym("add-r"), int64_t{15}, int64_t{12}, int64_t{13}),
    sexp(al_sym("add-r"), int64_t{0}, int64_t{14}, int64_t{15}),
    sexp(al_sym("cbnz"), int64_t{1}, int64_t{99})
  );
  const auto ir2 = xa_append_fast(
    sexp(
      sexp(al_sym("lbl"), "ccsw_ec2"),
      sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
      sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
      sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
      sexp(al_sym("stur-x"), int64_t{31}, int64_t{29}, int64_t{-8}),
      sexp(al_sym("stur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
      sexp(al_sym("stur-x"), int64_t{20}, int64_t{29}, int64_t{-24}),
      sexp(al_sym("mov-rr"), int64_t{19}, int64_t{0}),
      sexp(al_sym("mov-rr"), int64_t{20}, int64_t{7})
    ),
    xa_append_fast(
      body,
      sexp(
        sexp(al_sym("add-r"), int64_t{0}, int64_t{19}, int64_t{20}),
        sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
        sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
        sexp(al_sym("ldur-x"), int64_t{20}, int64_t{29}, int64_t{-24}),
        sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
        sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
        sexp(al_sym("ret")),
        sexp(al_sym("lbl"), int64_t{99}),
        sexp(al_sym("mov-rr"), int64_t{0}, int64_t{19}),
        sexp(al_sym("mov-rr"), int64_t{1}, int64_t{20}),
        sexp(al_sym("bl"), "rt_add2"),
        sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{19}),
        sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{20}),
        sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
        sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
        sexp(al_sym("ldur-x"), int64_t{20}, int64_t{29}, int64_t{-24}),
        sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
        sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
        sexp(al_sym("ret"))
      )
    )
  );
  const auto out2 = xa_be_a64_cold_call_sw(ir2, fr2, nullptr, nullptr, nullptr, xa_cmod_new());
  const auto ok2 = al_and(
    xa_be_a64_ir_has_exact_op_p(out2, sexp(al_sym("mov-rr"), int64_t{6}, int64_t{0})),
    [&]() -> AlVal {
      return al_and(
        (!(al_truthy(xa_be_a64_ir_has_exact_op_p(out2, sexp(al_sym("mov-rr"), int64_t{7}, int64_t{0}))))),
        [&]() -> AlVal {
          return al_and(
            (!(al_truthy(xa_be_a64_ir_has_exact_op_p(out2, sexp(al_sym("mov-rr"), int64_t{6}, int64_t{7}))))),
            [&]() -> AlVal {
              return xa_be_a64_ir_has_exact_op_p(
                out2,
                sexp(al_sym("add-r"), int64_t{0}, int64_t{6}, int64_t{7})
              );
            }
          );
        }
      );
    }
  );
  const auto ir3 = xa_append_fast(
    sexp(
      sexp(al_sym("lbl"), "ccsw_ec3"),
      sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
      sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
      sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
      sexp(al_sym("stur-x"), int64_t{31}, int64_t{29}, int64_t{-8}),
      sexp(al_sym("stur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
      sexp(al_sym("stur-x"), int64_t{20}, int64_t{29}, int64_t{-24}),
      sexp(al_sym("stur-x"), int64_t{21}, int64_t{29}, int64_t{-32}),
      sexp(al_sym("mov-rr"), int64_t{19}, int64_t{0}),
      sexp(al_sym("mov-rr"), int64_t{20}, int64_t{7}),
      sexp(al_sym("mov-rr"), int64_t{21}, int64_t{7})
    ),
    xa_append_fast(
      body,
      sexp(
        sexp(al_sym("add-r"), int64_t{0}, int64_t{19}, int64_t{20}),
        sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{21}),
        sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
        sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
        sexp(al_sym("ldur-x"), int64_t{20}, int64_t{29}, int64_t{-24}),
        sexp(al_sym("ldur-x"), int64_t{21}, int64_t{29}, int64_t{-32}),
        sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
        sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
        sexp(al_sym("ret")),
        sexp(al_sym("lbl"), int64_t{99}),
        sexp(al_sym("mov-rr"), int64_t{0}, int64_t{19}),
        sexp(al_sym("mov-rr"), int64_t{1}, int64_t{20}),
        sexp(al_sym("bl"), "rt_add2"),
        sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{21}),
        sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
        sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
        sexp(al_sym("ldur-x"), int64_t{20}, int64_t{29}, int64_t{-24}),
        sexp(al_sym("ldur-x"), int64_t{21}, int64_t{29}, int64_t{-32}),
        sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
        sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
        sexp(al_sym("ret"))
      )
    )
  );
  const auto out3 = xa_be_a64_cold_call_sw(ir3, fr3, nullptr, nullptr, nullptr, xa_cmod_new());
  const auto ok3 = al_and(
    (!(al_truthy(xa_be_a64_ir_has_exact_op_p(out3, sexp(al_sym("mov-rr"), int64_t{7}, int64_t{0}))))),
    [&]() -> AlVal {
      return al_and(
        xa_be_a64_ir_has_exact_op_p(out3, sexp(al_sym("mov-rr"), int64_t{6}, int64_t{0})),
        [&]() -> AlVal {
          return xa_be_a64_ir_has_exact_op_p(out3, sexp(al_sym("mov-rr"), int64_t{5}, int64_t{7}));
        }
      );
    }
  );
  return al_and(ok2, [&]() -> AlVal { return ok3; });
}

/// Comprehensive AArch64 backend self-test covering ARMv8 word encodings, 2-segment & packed ELF64,
/// full/fast RA, peephole, bitmask N=0, branch widening/fusion, atomics, trampolines, and runtime shaker.
[[nodiscard]] AlVal xa_be_a64_selftest() {
  [[maybe_unused]] const auto _encoder_bit_pattern_spot_vals = xa_be_a64_selftest_encoder_bit_pattern_spot();
  const auto lmod = al_head(_encoder_bit_pattern_spot_vals);
  const auto cmod0 = al_nth(int64_t{1}, _encoder_bit_pattern_spot_vals);
  const auto fmap = al_nth(int64_t{2}, _encoder_bit_pattern_spot_vals);
  const auto irs = al_nth(int64_t{3}, _encoder_bit_pattern_spot_vals);
  const auto ir_arith = al_nth(int64_t{4}, _encoder_bit_pattern_spot_vals);
  const auto ir_reg = al_nth(int64_t{5}, _encoder_bit_pattern_spot_vals);
  const auto mfr = al_nth(int64_t{6}, _encoder_bit_pattern_spot_vals);
  const auto mfn = al_nth(int64_t{7}, _encoder_bit_pattern_spot_vals);
  const auto cas_ir = al_nth(int64_t{8}, _encoder_bit_pattern_spot_vals);
  [[maybe_unused]] const auto _raw_string_data_records_vals = xa_be_a64_selftest_raw_string_data_records(cmod0, fmap, cas_ir);
  const auto bad_chk = al_head(_raw_string_data_records_vals);
  const auto bad_big = al_nth(int64_t{1}, _raw_string_data_records_vals);
  const auto bad_stl = al_nth(int64_t{2}, _raw_string_data_records_vals);
  const auto bad_ord = al_nth(int64_t{3}, _raw_string_data_records_vals);
  const auto m4b_sys_ok = al_nth(int64_t{4}, _raw_string_data_records_vals);
  const auto ir_al = al_nth(int64_t{5}, _raw_string_data_records_vals);
  const auto ir_fl = al_nth(int64_t{6}, _raw_string_data_records_vals);
  const auto ir_sy = al_nth(int64_t{7}, _raw_string_data_records_vals);
  const auto tr_ir = al_nth(int64_t{8}, _raw_string_data_records_vals);
  const auto tr_stubs = al_nth(int64_t{9}, _raw_string_data_records_vals);
  [[maybe_unused]] const auto _audit_backstops_root_gating_vals = xa_be_a64_selftest_audit_backstops_root_gating(
    cmod0,
    fmap,
    mfr,
    m4b_sys_ok,
    ir_al,
    ir_fl,
    ir_sy,
    tr_ir,
    tr_stubs
  );
  const auto shk_u = al_head(_audit_backstops_root_gating_vals);
  const auto m4b_ok = al_nth(int64_t{1}, _audit_backstops_root_gating_vals);
  const auto lim_ok = al_nth(int64_t{2}, _audit_backstops_root_gating_vals);
  const auto er_nojit = al_nth(int64_t{3}, _audit_backstops_root_gating_vals);
  const auto gate_ok = al_nth(int64_t{4}, _audit_backstops_root_gating_vals);
  const auto rx_vm = al_nth(int64_t{5}, _audit_backstops_root_gating_vals);
  const auto rx_lm = al_nth(int64_t{6}, _audit_backstops_root_gating_vals);
  const auto rx_l64 = al_nth(int64_t{7}, _audit_backstops_root_gating_vals);
  const auto rx_l32 = al_nth(int64_t{8}, _audit_backstops_root_gating_vals);
  const auto rx_l1 = al_nth(int64_t{9}, _audit_backstops_root_gating_vals);
  const auto rx_lf64 = al_nth(int64_t{10}, _audit_backstops_root_gating_vals);
  const auto rx_s64 = al_nth(int64_t{11}, _audit_backstops_root_gating_vals);
  const auto rx_s32 = al_nth(int64_t{12}, _audit_backstops_root_gating_vals);
  const auto rx_d16 = al_nth(int64_t{13}, _audit_backstops_root_gating_vals);
  const auto rx_sc3 = al_nth(int64_t{14}, _audit_backstops_root_gating_vals);
  const auto shift_ok = al_nth(int64_t{15}, _audit_backstops_root_gating_vals);
  [[maybe_unused]] const auto _r3_checks_combined_rt_vals = xa_be_a64_selftest_r3_checks_combined_rt(
    shk_u,
    rx_l64,
    rx_l32,
    rx_l1,
    rx_lf64,
    rx_s64,
    rx_s32,
    rx_d16,
    rx_sc3
  );
  const auto rx_ok = al_head(_r3_checks_combined_rt_vals);
  const auto cbz_lbls = al_nth(int64_t{1}, _r3_checks_combined_rt_vals);
  const auto w_cbz = al_nth(int64_t{2}, _r3_checks_combined_rt_vals);
  const auto w_cbnz = al_nth(int64_t{3}, _r3_checks_combined_rt_vals);
  const auto w_cbz_far = al_nth(int64_t{4}, _r3_checks_combined_rt_vals);
  const auto bad_cbz = al_nth(int64_t{5}, _r3_checks_combined_rt_vals);
  const auto widen_cbz = al_nth(int64_t{6}, _r3_checks_combined_rt_vals);
  const auto rt_full_pr = al_nth(int64_t{7}, _r3_checks_combined_rt_vals);
  const auto rt_shk_pr = al_nth(int64_t{8}, _r3_checks_combined_rt_vals);
  const auto r3_mod = al_nth(int64_t{9}, _r3_checks_combined_rt_vals);
  [[maybe_unused]] const auto _r4_perf_codegen_checks_vals = xa_be_a64_selftest_r4_perf_codegen_checks(
    lmod,
    cmod0,
    fmap,
    irs,
    ir_arith,
    ir_reg,
    mfn,
    tr_ir,
    cbz_lbls,
    w_cbz,
    w_cbnz,
    w_cbz_far,
    bad_cbz,
    widen_cbz,
    rt_full_pr,
    rt_shk_pr,
    r3_mod
  );
  const auto ir_leaf_ok = al_head(_r4_perf_codegen_checks_vals);
  const auto ir_leaf_fr = al_nth(int64_t{1}, _r4_perf_codegen_checks_vals);
  const auto ir_mem = al_nth(int64_t{2}, _r4_perf_codegen_checks_vals);
  const auto lf_id_2p = al_nth(int64_t{3}, _r4_perf_codegen_checks_vals);
  const auto r4_ok = al_nth(int64_t{4}, _r4_perf_codegen_checks_vals);
  const auto r3_ok = al_nth(int64_t{5}, _r4_perf_codegen_checks_vals);
  const auto sb_tr_ir = al_nth(int64_t{6}, _r4_perf_codegen_checks_vals);
  const auto ir_clo = al_nth(int64_t{4}, irs);
  const auto abi_f64str = xa_be_a64_rt_abi("rt_f64_to_str_raw");
  const auto bm0 = xa_be_a64_encode_bitmask(int64_t{6148914691236517205LL});
  const auto imm_bm0 = al_reverse(xa_be_a64_emit_imm64_onto(int64_t{0}, int64_t{6148914691236517205LL}, nullptr));
  [[maybe_unused]] const auto _r5_irs_vals = xa_be_a64_selftest_r5_irs(cmod0, mfr, rx_vm, rx_lm);
  const auto peep_out = al_head(_r5_irs_vals);
  const auto sd16_ir = al_nth(int64_t{1}, _r5_irs_vals);
  const auto ovf_add_r = al_nth(int64_t{2}, _r5_irs_vals);
  const auto addc_neg_r = al_nth(int64_t{3}, _r5_irs_vals);
  const auto fma_ir = al_nth(int64_t{4}, _r5_irs_vals);
  const auto r5_mod = al_nth(int64_t{5}, _r5_irs_vals);
  const auto r5_irs = al_nth(int64_t{6}, _r5_irs_vals);
  const auto ir_r5_tst = al_nth(int64_t{0}, r5_irs);
  const auto r5_ok = xa_be_a64_selftest_r5_ok(
    cmod0,
    er_nojit,
    sb_tr_ir,
    ir_clo,
    abi_f64str,
    bm0,
    imm_bm0,
    peep_out,
    sd16_ir,
    ovf_add_r,
    addc_neg_r,
    fma_ir,
    r5_mod,
    r5_irs,
    ir_r5_tst
  );
  [[maybe_unused]] const auto _adversarial_audit_regressions_bjoin_vals = xa_be_a64_selftest_adversarial_audit_regressions_bjoin(cmod0, sb_tr_ir);
  const auto r15_ok = al_head(_adversarial_audit_regressions_bjoin_vals);
  const auto adv_ok = al_nth(int64_t{1}, _adversarial_audit_regressions_bjoin_vals);
  if (al_truthy(xa_be_a64_far_unconditional_selftest()) &&
    al_truthy(xa_be_a64_neon_selftest()) &&
    al_truthy(xa_be_a64_w256_selftest()) &&
    al_truthy(xa_be_a64_scalar_dens_selftest()) &&
    al_truthy(xa_be_a64_opt_codegen_selftest()) &&
    al_truthy(xa_be_a64_p4_codegen_selftest()) &&
    al_truthy(xa_be_a64_r2_codegen_selftest()) &&
    al_truthy(xa_be_a64_r3_codegen_selftest()) &&
    al_truthy(xa_be_a64_cmp0_tst_selftest()) &&
    al_truthy(xa_be_a64_shcmp_reuse_selftest()) &&
    al_truthy(xa_be_a64_r12_selftest()) &&
    al_truthy(xa_be_a64_ccsw_ec_clobber_selftest()) &&
    al_is_str(xa_be_a64_leaf_selftest()) &&
    al_is_null(al_head(bad_chk)) &&
    al_is_null(al_head(bad_big)) &&
    al_is_null(al_head(bad_stl)) &&
    al_is_null(al_head(bad_ord)) &&
    al_truthy(m4b_ok) &&
    al_truthy(lim_ok) &&
    al_truthy(gate_ok) &&
    al_truthy(rx_ok) &&
    al_truthy(shift_ok) &&
    al_truthy(r3_ok) &&
    al_truthy(r4_ok) &&
    al_truthy(r5_ok) &&
    al_truthy(adv_ok)) {
    return true;
  } else {
    throw std::runtime_error(al_str(al_cat("a64 selftest failed: ", al_format_sexp(al_list(
  al_sym("m4b"),
  m4b_ok,
  al_sym("lim"),
  lim_ok,
  al_sym("gate"),
  gate_ok,
  al_sym("rx"),
  rx_ok,
  al_sym("shift"),
  shift_ok,
  al_sym("r3"),
  r3_ok,
  al_sym("r4"),
  r4_ok,
  al_sym("r5"),
  r5_ok,
  al_sym("r15"),
  r15_ok,
  al_sym("wcbz"),
  w_cbz,
  al_sym("wcbnz"),
  w_cbnz,
  al_sym("wcfar"),
  w_cbz_far,
  al_sym("badcbz"),
  al_head(bad_cbz),
  al_sym("widen"),
  xa_be_a64_ir_has_op_p(al_nth(int64_t{2}, widen_cbz), al_sym("cbz-far")),
  al_sym("reg-stp"),
  xa_be_a64_ir_has_op_p(ir_reg, al_sym("stp-pre")),
  al_sym("leaf-stp"),
  xa_be_a64_ir_has_op_p(ir_leaf_ok, al_sym("stp-pre")),
  al_sym("lfr-stp"),
  xa_be_a64_ir_has_op_p(ir_leaf_fr, al_sym("stp-pre")),
  al_sym("lfid"),
  lf_id_2p,
  al_sym("c0id"),
  xa_cmod_xcmid(cmod0),
  al_sym("arith-csel"),
  xa_be_a64_ir_has_op_p(ir_arith, al_sym("csel")),
  al_sym("leaf-csel"),
  xa_be_a64_ir_has_op_p(ir_leaf_ok, al_sym("csel")),
  al_sym("leaf-ir"),
  ir_leaf_ok,
  al_sym("mem-ir"),
  ir_mem,
  al_sym("w64"),
  xa_be_a64_inst_word(
    al_list(al_sym("ldr-rx"), int64_t{0}, int64_t{1}, int64_t{2}, int64_t{1}),
    int64_t{0},
    AlMap{}
  ),
  al_sym("w32"),
  xa_be_a64_inst_word(
    al_list(al_sym("ldrsw-rx"), int64_t{0}, int64_t{1}, int64_t{2}, int64_t{1}),
    int64_t{0},
    AlMap{}
  ),
  al_sym("ws64"),
  xa_be_a64_inst_word(
    al_list(al_sym("str-rx"), int64_t{0}, int64_t{1}, int64_t{2}, int64_t{0}),
    int64_t{0},
    AlMap{}
  ),
  al_sym("l64"),
  rx_l64,
  al_sym("l32"),
  rx_l32,
  al_sym("l1"),
  rx_l1,
  al_sym("lf64"),
  rx_lf64,
  al_sym("s64"),
  rx_s64,
  al_sym("s32"),
  rx_s32,
  al_sym("d16"),
  rx_d16,
  al_sym("sc3"),
  rx_sc3
)))));
  }
}

/// Verify AArch64 `raw-mv` peephole/liveness/RCS invariants: `(str-x 31 28 224)` after an unknown call must NEVER kill
/// live `x1..x7` return lanes, enable `ret1-m` `fold-mov-cmp-br`, or narrow the RCS/peephole `ret` exit-live masks.
/// Every case also runs the legacy (`raw-mv-p = nil`) path and requires it to differ, so no check passes vacuously.
[[nodiscard]] AlVal xa_be_a64_raw_mv_peep_selftest() {
  const auto dce_ir = sexp(
    sexp(al_sym("lbl"), "rmv_dce"),
    sexp(al_sym("bl"), "xfn_rmv_callee"),
    sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
    sexp(al_sym("movz"), int64_t{1}, int64_t{5}, int64_t{0}),
    sexp(al_sym("movz"), int64_t{2}, int64_t{7}, int64_t{0}),
    sexp(al_sym("ret"))
  );
  const auto dce_rmv = xa_be_a64_peephole_core_sv_ex(
    dce_ir,
    int64_t{-1000000000},
    true,
    nullptr,
    nullptr,
    true
  );
  const auto dce_sv = xa_be_a64_peephole_core_sv_ex(
    dce_ir,
    int64_t{-1000000000},
    true,
    nullptr,
    nullptr,
    nullptr
  );
  const auto r1_ir = sexp(
    sexp(al_sym("lbl"), "rmv_ret1"),
    sexp(al_sym("mov-rr"), int64_t{1}, int64_t{0}),
    sexp(al_sym("cmp-i"), int64_t{1}, int64_t{0}),
    sexp(al_sym("bcond"), "eq", int64_t{10}),
    sexp(al_sym("movz"), int64_t{1}, int64_t{9}, int64_t{0}),
    sexp(al_sym("ret")),
    sexp(al_sym("lbl"), int64_t{10}),
    sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
    sexp(al_sym("ret"))
  );
  const auto r1_rmv = xa_be_a64_peephole_core_sv_ex(r1_ir, int64_t{-1000000000}, true, nullptr, nullptr, true);
  const auto r1_sv = xa_be_a64_peephole_core_sv_ex(
    r1_ir,
    int64_t{-1000000000},
    true,
    nullptr,
    nullptr,
    nullptr
  );
  const auto ex_ir = sexp(
    sexp(al_sym("lbl"), "rmv_ex"),
    sexp(al_sym("bl"), "xfn_rmv_callee"),
    sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
    sexp(al_sym("ret"))
  );
  const auto pb_rmv = al_head(al_nth(int64_t{0}, xa_be_a64_peep_split_blks_ex(
    ex_ir,
    int64_t{0},
    nullptr,
    nullptr,
    nullptr,
    int64_t{0},
    int64_t{0},
    int64_t{477630463},
    int64_t{477626369},
    nullptr,
    true,
    nullptr,
    AlMap{},
    nullptr
  )));
  const auto pb_sv = al_head(al_nth(int64_t{0}, xa_be_a64_peep_split_blks_ex(
    ex_ir,
    int64_t{0},
    nullptr,
    nullptr,
    nullptr,
    int64_t{0},
    int64_t{0},
    int64_t{477630463},
    int64_t{477626369},
    nullptr,
    nullptr,
    nullptr,
    AlMap{},
    nullptr
  )));
  const auto rb_rmv = al_head(al_head(xa_be_a64_rcs_split_blks_ex(
    ex_ir,
    int64_t{0},
    nullptr,
    nullptr,
    nullptr,
    int64_t{0},
    int64_t{0},
    int64_t{0},
    nullptr,
    true,
    AlMap{},
    nullptr
  )));
  const auto rb_sv = al_head(al_head(xa_be_a64_rcs_split_blks_ex(
    ex_ir,
    int64_t{0},
    nullptr,
    nullptr,
    nullptr,
    int64_t{0},
    int64_t{0},
    int64_t{0},
    nullptr,
    nullptr,
    AlMap{},
    nullptr
  )));
  return al_and(
    xa_be_a64_ir_has_exact_op_p(
      dce_rmv,
      sexp(al_sym("movz"), int64_t{1}, int64_t{5}, int64_t{0})
    ),
    [&]() -> AlVal {
      return al_and(
        xa_be_a64_ir_has_exact_op_p(
          dce_rmv,
          sexp(al_sym("movz"), int64_t{2}, int64_t{7}, int64_t{0})
        ),
        [&]() -> AlVal {
          return al_and(
            (!(al_truthy(xa_be_a64_ir_has_exact_op_p(
              dce_sv,
              sexp(al_sym("movz"), int64_t{1}, int64_t{5}, int64_t{0})
            )))),
            [&]() -> AlVal {
              return al_and(
                xa_be_a64_ir_has_exact_op_p(r1_rmv, sexp(al_sym("mov-rr"), int64_t{1}, int64_t{0})),
                [&]() -> AlVal {
                  return ((!(al_truthy(xa_be_a64_ir_has_exact_op_p(r1_sv, sexp(al_sym("mov-rr"), int64_t{1}, int64_t{0}))))) &&
                    (al_nth(int64_t{5}, pb_rmv) == int64_t{536346879}) &&
                    (al_nth(int64_t{5}, pb_sv) == int64_t{536346625}) &&
                    (al_nth(int64_t{5}, rb_rmv) == int64_t{536346879}) &&
                    (al_nth(int64_t{5}, rb_sv) == int64_t{536346625}));
                }
              );
            }
          );
        }
      );
    }
  );
}

/// Check segment of `xa-be-a64-selftest`: Encoder bit-pattern spot checks
/// Evaluates bindings `_r16-pair` through `_e4d` in order and returns the list (lmod cmod0 fmap irs ir-arith ir-reg mfr mfn cas-ir) consumed by later checks.
// local
[[nodiscard]] AlVal xa_be_a64_selftest_encoder_bit_pattern_spot() {
  [[maybe_unused]] const auto _r16_pair = [&]() -> AlVal {
    if (al_truthy(xa_be_a64_r16_pair_selftest())) {
      return true;
    } else {
      throw std::runtime_error(al_str("a64 R16 pairing selftest failed"));
    }
  }();
  [[maybe_unused]] const auto _r16_branch = [&]() -> AlVal {
    if (al_truthy(xa_be_a64_r16_branch_selftest())) {
      return true;
    } else {
      throw std::runtime_error(al_str("a64 R16 branch range selftest failed"));
    }
  }();
  [[maybe_unused]] const auto _raw_mv_peep = [&]() -> AlVal {
    if (al_truthy(xa_be_a64_raw_mv_peep_selftest())) {
      return true;
    } else {
      throw std::runtime_error(al_str("a64 raw-mv peephole selftest failed"));
    }
  }();
  [[maybe_unused]] const auto _acr_bss_check = [&]() -> AlVal {
    if (al_truthy(xa_be_a64_acr_bss_selftest())) {
      return true;
    } else {
      throw std::runtime_error(al_str("a64 ACR BSS layout selftest failed"));
    }
  }();
  [[maybe_unused]] const auto _tail_frame_check = xa_be_x64_tail_frame_selftest(true);
  [[maybe_unused]] const auto _local_peep_check = [&]() -> AlVal {
    if (al_truthy(xa_be_a64_r5_local_peep_selftest())) {
      return true;
    } else {
      throw std::runtime_error(al_str("a64 R5 local peephole selftest failed"));
    }
  }();
  [[maybe_unused]] const auto _pc_mixed_check = [&]() -> AlVal {
    if (al_truthy(xa_be_a64_parcopy_mixed_selftest())) {
      return true;
    } else {
      throw std::runtime_error(al_str("a64 mixed GPR/FP parcopy selftest failed"));
    }
  }();
  [[maybe_unused]] const auto _cmp0_tst_check = xa_be_a64_cmp0_tst_selftest();
  [[maybe_unused]] const auto _p9_peep_check = xa_be_a64_p9_peep_selftest();
  [[maybe_unused]] const auto _rotate_check = xa_be_a64_rotate_selftest();
  [[maybe_unused]] const auto _mmio_check = xa_be_a64_mmio_selftest();
  [[maybe_unused]] const auto _r11_peep_fail = xa_be_a64_r11_peep_edge_selftest();
  [[maybe_unused]] const auto _r11_peep_check = [&]() -> AlVal {
    if (al_is_null(_r11_peep_fail)) {
      return true;
    } else {
      throw std::runtime_error(al_str(al_cat("a64 R11 peephole edge selftest failed: ", _r11_peep_fail)));
    }
  }();
  [[maybe_unused]] const auto _r6_check = [&]() -> AlVal {
    if (al_truthy(xa_be_a64_r6_codegen_selftest())) {
      return true;
    } else {
      throw std::runtime_error(al_str("a64 R6 codegen selftest failed"));
    }
  }();
  const auto w_ret = xa_be_a64_inst_word(al_list(al_sym("ret")), int64_t{4194480}, nullptr);
  const auto w_svc = xa_be_a64_inst_word(al_list(al_sym("svc"), int64_t{0}), int64_t{4194480}, nullptr);
  const auto w_cmp_asr63 = xa_be_a64_inst_word(
    al_list(al_sym("cmp-r-asr63"), int64_t{16}, int64_t{0}),
    int64_t{4194480},
    nullptr
  );
  const auto w_cmpsp = xa_be_a64_inst_word(
    al_list(al_sym("cmp-sp"), int64_t{31}, int64_t{16}),
    int64_t{4194480},
    nullptr
  );
  const auto w_cnt = xa_be_a64_inst_word(
    al_list(al_sym("cnt-8b"), int64_t{31}, int64_t{31}),
    int64_t{4194480},
    nullptr
  );
  const auto w_addext = xa_be_a64_inst_word(
    al_list(al_sym("add-ext"), int64_t{31}, int64_t{31}, int64_t{16}),
    int64_t{4194480},
    nullptr
  );
  const auto w_subext = xa_be_a64_inst_word(
    al_list(al_sym("sub-ext"), int64_t{31}, int64_t{31}, int64_t{16}),
    int64_t{4194480},
    nullptr
  );
  const auto w_brk = xa_be_a64_inst_word(al_list(al_sym("brk"), int64_t{1}), int64_t{4194480}, nullptr);
  const auto w_dccvau = xa_be_a64_inst_word(al_list(al_sym("dc-cvau"), int64_t{16}), int64_t{4194480}, nullptr);
  const auto w_icivau = xa_be_a64_inst_word(al_list(al_sym("ic-ivau"), int64_t{16}), int64_t{4194480}, nullptr);
  const auto w_ctr = xa_be_a64_inst_word(
    al_list(al_sym("mrs-ctr-el0"), int64_t{11}),
    int64_t{4194480},
    nullptr
  );
  const auto lbls_t = al_put(AlMap{}, "t", al_cons(int64_t{4259840}, nullptr));
  const auto w_adrp = xa_be_a64_adrp_words(int64_t{0}, "t", int64_t{4194480}, lbls_t);
  const auto enc_ok = ((w_ret == int64_t{3596551104LL}) &&
    (w_svc == int64_t{3556769793LL}) &&
    (w_cmp_asr63 == int64_t{3951099423LL}) &&
    (w_cmpsp == int64_t{3945817087LL}) &&
    (w_cnt == int64_t{237001727}) &&
    (w_addext == int64_t{2335204351LL}) &&
    (w_subext == int64_t{3408946175LL}) &&
    (w_brk == int64_t{3558866976LL}) &&
    (w_dccvau == int64_t{3574299440LL}) &&
    (w_icivau == int64_t{3574297904LL}) &&
    (w_ctr == int64_t{3577413675LL}) &&
    (al_head(w_adrp) == int64_t{2415919232LL}) &&
    (al_tail(w_adrp) == int64_t{2432696320LL}));
  [[maybe_unused]] const auto _e1 = [&]() -> AlVal {
    if (al_truthy(enc_ok)) {
      return nullptr;
    } else {
      throw std::runtime_error(al_str(al_cat("enc-ok failed: cmp-asr63=", al_str(w_cmp_asr63))));
    }
  }();
  const auto raw_elf = xa_be_a64_emit_raw_elf(
    al_list(
      al_list(al_sym("label"), "_start"),
      al_list(al_sym("movz"), int64_t{0}, int64_t{42}, int64_t{0}),
      al_list(al_sym("movz"), int64_t{8}, int64_t{93}, int64_t{0}),
      al_list(al_sym("svc"), int64_t{0}),
      al_list(al_sym("ret"))
    )
  );
  const auto seg2_elf = xa_be_a64_emit_elf(
    al_list(
      al_list(al_sym("lbl"), "_start"),
      al_list(al_sym("adr-lbl"), int64_t{0}, "msg"),
      al_list(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
      al_list(al_sym("movz"), int64_t{8}, int64_t{94}, int64_t{0}),
      al_list(al_sym("svc"), int64_t{0})
    ),
    al_list(
      al_list(al_sym("lbl"), "msg"),
      al_list(al_sym("bytes"), "ok"),
      al_list(al_sym("zeros"), int64_t{6})
    ),
    int64_t{0}
  );
  [[maybe_unused]] const auto _e2 = [&]() -> AlVal {
    if ((al_head(raw_elf) > int64_t{120}) &&
      (al_head(seg2_elf) > int64_t{176}) &&
      (al_head(seg2_elf) < int64_t{65536}) &&
      al_equal(xa_be_a64_data_seg_layout(int64_t{290001}, int64_t{4194304}), al_cons(int64_t{290016}, int64_t{4549856})) &&
      al_equal(xa_be_a64_data_seg_layout(int64_t{65536}, int64_t{4194304}), al_cons(int64_t{65536}, int64_t{4259840}))) {
      return nullptr;
    } else {
      throw std::runtime_error(al_str("elf size check failed"));
    }
  }();
  const auto pr = xa_air_parse_str(xa_be_a64_selftest_src());
  const auto hmod = [&]() -> AlVal {
    if (al_truthy(al_head(pr))) {
      return al_tail(pr);
    } else {
      throw std::runtime_error(al_str(al_cat("selftest parse error: ", al_tail(pr))));
    }
  }();
  const auto lr = xa_air_h2l_mod(hmod);
  const auto lmod = [&]() -> AlVal {
    if (al_truthy(xa_air_err_p(lr))) {
      throw std::runtime_error(al_str(al_tail(lr)));
    } else {
      return al_tail(lr);
    }
  }();
  const auto cmod0 = xa_cmod_new();
  const auto fmap = al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(AlMap{}, "reg_fixes", al_list("xfn_reg_fixes", "xclo_reg_fixes", int64_t{3})), "m3_features", al_list("xfn_m3_features", "xclo_m3_features", int64_t{2})), "tail_fp_swap", al_list("xfn_tail_fp_swap", "xclo_tail_fp_swap", int64_t{2})), "tail_fp_target", al_list("xfn_tail_fp_target", "xclo_tail_fp_target", int64_t{2})), "sys_demo", al_list("xfn_sys_demo", "xclo_sys_demo", int64_t{3})), "arena_catch_mv", al_list("xfn_arena_catch_mv", "xclo_arena_catch_mv", int64_t{2})), "simd_mem", al_list("xfn_simd_mem", "xclo_simd_mem", int64_t{2})), "fp10_mix", al_list("xfn_fp10_mix", "xclo_fp10_mix", int64_t{11})), "arith_ops", al_list("xfn_arith_ops", "xclo_arith_ops", int64_t{4})), "helper", al_list("xfn_helper", "xclo_helper", int64_t{7}));
  const auto cr_full = xa_be_a64_compile_mod_opts(lmod, fmap, cmod0, nullptr, nullptr);
  const auto cr_fast = xa_be_a64_compile_mod_opts(lmod, fmap, cmod0, true, nullptr);
  [[maybe_unused]] const auto _full_chk = [&]() -> AlVal {
    if (al_truthy(xa_air_err_p(cr_full))) {
      throw std::runtime_error(al_str(al_tail(cr_full)));
    } else {
      return nullptr;
    }
  }();
  [[maybe_unused]] const auto _fast_chk = [&]() -> AlVal {
    if (al_truthy(xa_air_err_p(cr_fast))) {
      throw std::runtime_error(al_str(al_tail(cr_fast)));
    } else {
      return nullptr;
    }
  }();
  const auto pr_priv = xa_air_parse_str(xa_be_a64_selftest_priv_src());
  const auto priv_mod = [&]() -> AlVal {
    if (al_truthy(al_head(pr_priv))) {
      return al_tail(pr_priv);
    } else {
      throw std::runtime_error(al_str(al_cat("priv parse error: ", al_tail(pr_priv))));
    }
  }();
  const auto cr_priv = xa_be_a64_compile_mod_opts(priv_mod, fmap, cmod0, nullptr, true);
  [[maybe_unused]] const auto _priv_chk = [&]() -> AlVal {
    if (al_truthy(xa_air_err_p(cr_priv))) {
      throw std::runtime_error(al_str(al_tail(cr_priv)));
    } else {
      return nullptr;
    }
  }();
  const auto irs = al_nth(int64_t{0}, al_tail(cr_full));
  const auto pirs = al_nth(int64_t{0}, al_tail(cr_priv));
  const auto ir_arith = al_nth(int64_t{1}, irs);
  const auto ir_reg = al_nth(int64_t{8}, irs);
  const auto ir_sys = al_nth(int64_t{0}, pirs);
  const auto ir_ok = al_and(
    xa_be_a64_ir_has_op_p(ir_arith, al_sym("smulh")),
    [&]() -> AlVal {
      return al_and(
        xa_be_a64_ir_has_op_p(ir_arith, al_sym("cmp-r-asr63")),
        [&]() -> AlVal {
          return al_and(
            xa_be_a64_ir_has_lbl_ref_p(ir_arith, "rt_sb_stack_err"),
            [&]() -> AlVal {
              return al_and(
                xa_be_a64_ir_has_op_p(ir_arith, al_sym("fadd-d")),
                [&]() -> AlVal {
                  return al_and(
                    xa_be_a64_ir_has_op_p(ir_arith, al_sym("fcvtzs-xd")),
                    [&]() -> AlVal {
                      return al_and(
                        xa_be_a64_ir_has_op_p(ir_sys, al_sym("svc")),
                        [&]() -> AlVal {
                          return al_and(
                            xa_be_a64_ir_has_lbl_def_p(ir_sys, "my_sys_alias"),
                            [&]() -> AlVal {
                              return al_and(
                                (!(al_truthy(xa_be_a64_ir_has_lbl_ref_p(ir_sys, "rt_sb_stack_err")))),
                                [&]() -> AlVal {
                                  return al_and(
                                    xa_be_a64_ir_has_exact_op_p(
                                      ir_reg,
                                      al_list(al_sym("fmov-dx"), int64_t{30}, int64_t{17})
                                    ),
                                    [&]() -> AlVal {
                                      return ((!(al_truthy(xa_be_a64_ir_has_exact_op_p(
                                          ir_reg,
                                          al_list(al_sym("fmov-dx"), int64_t{30}, int64_t{16})
                                        )))) &&
                                        (xa_be_a64_ir_count_op_loop(ir_reg, al_sym("fcvt-ds"), int64_t{0}) == int64_t{1}));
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
  [[maybe_unused]] const auto _e3 = [&]() -> AlVal {
    if (al_truthy(ir_ok)) {
      return nullptr;
    } else {
      throw std::runtime_error(al_str("ir-ok check failed"));
    }
  }();
  const auto mfr = std::vector<AlVal>{
    al_sym("a64-frame"),
    nullptr,
    nullptr,
    int64_t{0},
    int64_t{0},
    int64_t{0},
    int64_t{0},
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    al_put(AlMap{}, int64_t{0}, int64_t{-32}),
    int64_t{-48},
    int64_t{-64},
    int64_t{-80},
    int64_t{-96},
    int64_t{96},
    AlMap{},
    nullptr,
    AlMap{},
    nullptr,
    int64_t{0},
    int64_t{0},
    AlMap{},
    nullptr,
    AlMap{},
  };
  const auto mfn = xa_air_mk_fn(
    "m",
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    AlMap{},
    nullptr,
    AlMap{},
    nullptr
  );
  const auto cvt_vm = al_put(al_put(AlMap{}, "fx", int64_t{1}), "d", int64_t{0});
  const auto cvt_lm = al_put(al_put(AlMap{}, int64_t{1}, "d0"), int64_t{0}, al_list(al_sym("raw-slot"), int64_t{0}));
  const auto cvt_ctx = std::vector<AlVal>{
    fmap,
    AlMap{},
    cvt_lm,
    cvt_vm,
    mfr,
    nullptr,
    AlMap{},
    AlMap{},
    AlMap{},
    nullptr,
  };
  const auto cvt_ins = xa_air_mk_inst(
    al_list(al_list("d", "i64")),
    "l.cvt.i64.f64",
    al_list(al_list(al_sym("var"), "fx")),
    nullptr,
    nullptr,
    nullptr
  );
  const auto cvt_ir = al_reverse(al_nth(int64_t{0}, xa_be_a64_lower_inst(
    cvt_ins,
    int64_t{0},
    mfn,
    cvt_ctx,
    al_list(nullptr, nullptr, cmod0)
  )));
  const auto cvt_ok = al_and(
    xa_be_a64_ir_has_exact_op_p(
      cvt_ir,
      al_list(al_sym("adds-i"), int64_t{31}, int64_t{17}, int64_t{1})
    ),
    [&]() -> AlVal {
      return (!(al_truthy(xa_be_a64_ir_has_exact_op_p(
        cvt_ir,
        al_list(al_sym("adds-i"), int64_t{17}, int64_t{17}, int64_t{1})
      ))));
    }
  );
  [[maybe_unused]] const auto _e4a = [&]() -> AlVal {
    if (al_truthy(cvt_ok)) {
      return nullptr;
    } else {
      throw std::runtime_error(al_str("l.cvt.i64.f64 spilled dst check failed"));
    }
  }();
  const auto cas_vm = al_put(al_put(al_put(al_put(al_put(AlMap{}, "n", int64_t{4}), "o", int64_t{3}), "p", int64_t{2}), "ok", int64_t{1}), "d", int64_t{0});
  const auto cas_lm = al_put(al_put(al_put(al_put(al_put(AlMap{}, int64_t{4}, "x3"), int64_t{3}, "x2"), int64_t{2}, "x11"), int64_t{1}, "x1"), int64_t{0}, "x0");
  const auto cas_ir = al_reverse(al_nth(int64_t{0}, xa_be_a64_emit_atomic(
    "cas",
    "i64",
    al_list(al_list("d", "i64"), al_list("ok", "b1")),
    al_list(
      al_list(al_sym("var"), "p"),
      al_list(al_sym("i"), int64_t{0}),
      al_list(al_sym("var"), "o"),
      al_list(al_sym("var"), "n")
    ),
    cas_lm,
    cas_vm,
    mfr,
    AlMap{},
    al_list(nullptr, nullptr, cmod0)
  )));
  const auto cas_ok = ((!(al_truthy(xa_be_a64_ir_has_exact_op_p(
      cas_ir,
      al_list(al_sym("stur-x"), int64_t{11}, int64_t{29}, int64_t{-48})
    )))) &&
    (!(al_truthy(xa_be_a64_ir_has_exact_op_p(
      cas_ir,
      al_list(al_sym("stur-x"), int64_t{11}, int64_t{29}, int64_t{-64})
    )))) &&
    (!(al_truthy(xa_be_a64_ir_has_exact_op_p(
      cas_ir,
      al_list(al_sym("stur-x"), int64_t{11}, int64_t{29}, int64_t{-80})
    )))) &&
    (!(al_truthy(xa_be_a64_ir_has_exact_op_p(
      cas_ir,
      al_list(al_sym("str-x"), int64_t{11}, int64_t{31}, int64_t{0})
    )))));
  [[maybe_unused]] const auto _e4b = [&]() -> AlVal {
    if (al_truthy(cas_ok)) {
      return nullptr;
    } else {
      throw std::runtime_error(al_str("l.cas x11 preservation check failed"));
    }
  }();
  const auto lep_st = xa_be_a64_load_extra_params(true, nullptr, mfr, al_list(nullptr, nullptr, cmod0));
  [[maybe_unused]] const auto _e4c = [&]() -> AlVal {
    if (al_truthy(xa_be_a64_ir_has_exact_op_p(
      al_nth(int64_t{0}, lep_st),
      al_list(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{200})
    ))) {
      return nullptr;
    } else {
      throw std::runtime_error(al_str("load-extra-params stale [x28+200] check failed"));
    }
  }();
  const auto qf_r = xa_be_a64_init_qval(al_f64(1.5), int64_t{0}, int64_t{0}, cmod0, nullptr);
  const auto qv_r = xa_be_a64_init_qval(
    xa_be_a64_norm_qval(std::vector<AlVal>{int64_t{10}, std::vector<AlVal>{int64_t{20}, int64_t{30}}}),
    int64_t{0},
    int64_t{0},
    cmod0,
    nullptr
  );
  [[maybe_unused]] const auto _e4d = [&]() -> AlVal {
    if (al_is_pair(al_nth(int64_t{2}, qf_r)) &&
      al_truthy([&]() -> AlVal {
        const auto qfi = al_head(al_nth(int64_t{2}, qf_r));
        return (al_eq(al_head(qfi), al_sym("adr-lbl-add")) &&
          al_equal(al_nth(int64_t{1}, qfi), int64_t{0}) &&
          al_equal(al_nth(int64_t{3}, qfi), int64_t{5}));
      }()) &&
      (al_nth(int64_t{0}, qv_r) >= int64_t{4})) {
      return nullptr;
    } else {
      throw std::runtime_error(al_str("init-qval f64/nested-vec check failed"));
    }
  }();
  return al_list(lmod, cmod0, fmap, irs, ir_arith, ir_reg, mfr, mfn, cas_ir);
}

/// Check segment of `xa-be-a64-selftest`: Raw string .data records (rt_d_w2p_proc_task "/proc/self/task/" is 16 bytes) must end 8...
/// Evaluates bindings `sg17-ir` through `tr-stubs` in order and returns the list (bad-chk bad-big bad-stl bad-ord m4b-sys-ok ir-al ir-fl ir-sy tr-ir tr-stubs) consumed by later checks.
// local
[[nodiscard]] AlVal xa_be_a64_selftest_raw_string_data_records(auto cmod0, auto fmap, auto cas_ir) {
  const auto sg17_ir = al_reverse(al_nth(int64_t{0}, xa_be_a64_store_gpr(
    al_cons(al_sym("mem"), int64_t{-300}),
    int64_t{17},
    al_list(nullptr, nullptr, cmod0)
  )));
  [[maybe_unused]] const auto _e4e = [&]() -> AlVal {
    if (al_truthy(xa_be_a64_ir_has_exact_op_p(
        sg17_ir,
        al_list(al_sym("str-x"), int64_t{16}, int64_t{31}, int64_t{0})
      )) &&
      al_truthy(xa_be_a64_ir_has_exact_op_p(
        sg17_ir,
        al_list(al_sym("ldr-x"), int64_t{16}, int64_t{31}, int64_t{0})
      )) &&
      al_truthy(xa_be_a64_ir_has_exact_op_p(
        sg17_ir,
        al_list(al_sym("str-x"), int64_t{17}, int64_t{16}, int64_t{0})
      ))) {
      return nullptr;
    } else {
      throw std::runtime_error(al_str("store-gpr x17 deep-slot x16 save/restore check failed"));
    }
  }();
  [[maybe_unused]] const auto _e4f = [&]() -> AlVal {
    if (al_truthy(xa_be_a64_ir_has_exact_op_p(
        cas_ir,
        al_list(al_sym("stp-pre"), int64_t{14}, int64_t{15}, int64_t{31}, int64_t{-2})
      )) &&
      al_truthy(xa_be_a64_ir_has_exact_op_p(
        cas_ir,
        al_list(al_sym("ldp-post"), int64_t{14}, int64_t{15}, int64_t{31}, int64_t{2})
      )) &&
      (!(al_truthy(xa_be_a64_ir_has_exact_op_p(
        cas_ir,
        al_list(al_sym("stur-x"), int64_t{14}, int64_t{29}, int64_t{-80})
      ))))) {
      return nullptr;
    } else {
      throw std::runtime_error(al_str("emit-atomic t2/t3 stack save check failed"));
    }
  }();
  const auto sp_off_ir = al_reverse(xa_be_a64_emit_store_off_onto(
    al_sym("x"),
    int64_t{17},
    int64_t{31},
    int64_t{-300},
    int64_t{31},
    nullptr
  ));
  [[maybe_unused]] const auto _e4g = [&]() -> AlVal {
    if (al_truthy(xa_be_a64_ir_has_exact_op_p(
      sp_off_ir,
      al_list(al_sym("sub-i"), int64_t{15}, int64_t{31}, int64_t{284})
    ))) {
      return nullptr;
    } else {
      throw std::runtime_error(al_str("emit-store-off-onto rn=31 offset adjust check failed"));
    }
  }();
  [[maybe_unused]] const auto _e4h = [&]() -> AlVal {
    if (al_truthy(xa_be_a64_raw_str_align_ok_p(int64_t{24})) &&
      al_truthy(xa_be_a64_bclo_align_ok_p())) {
      return nullptr;
    } else {
      throw std::runtime_error(al_str("raw string / static closure .data 8-byte alignment check failed"));
    }
  }();
  const auto bad_chk = xa_be_a64_check_ir_opts(
    al_list(al_list(al_sym("lbl"), "f"), al_list(al_sym("ret"))),
    nullptr,
    int64_t{0},
    nullptr
  );
  const auto bad_big = xa_be_a64_check_ir_opts(
    al_list(
      al_list(al_sym("lbl"), "f"),
      al_list(al_sym("movz"), int64_t{0}, al_big_int("184467440737095516160"), int64_t{0}),
      al_list(al_sym("ret"))
    ),
    nullptr,
    int64_t{0},
    true
  );
  const auto bad_stl = xa_be_a64_check_ir_opts(
    al_list(
      al_list(al_sym("lbl"), "f"),
      al_list(al_sym("stlxr-x"), int64_t{8}, int64_t{8}, int64_t{9}),
      al_list(al_sym("ret"))
    ),
    nullptr,
    int64_t{0},
    true
  );
  const auto bad_ord = xa_be_a64_check_ir_opts(
    al_list(
      al_list(al_sym("lbl"), "f"),
      al_list(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
      al_list(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
      al_list(al_sym("ret"))
    ),
    true,
    int64_t{0},
    true
  );
  const auto m4b_sys_ok = (al_equal(xa_be_a64_sys_num("fchmod"), int64_t{52}) &&
    al_equal(xa_be_a64_sys_num("fchmodat"), int64_t{53}) &&
    al_equal(xa_be_a64_sys_num("prctl"), int64_t{167}) &&
    al_equal(xa_be_a64_sys_num("accept4"), int64_t{242}) &&
    al_equal(xa_be_a64_sys_num("prlimit64"), int64_t{261}) &&
    al_equal(xa_be_a64_sys_num("seccomp"), int64_t{277}) &&
    al_equal(xa_be_a64_sys_num("statx"), int64_t{291}) &&
    al_equal(xa_be_a64_sys_num("close_range"), int64_t{436}));
  const auto m4b_src = "(air-module m4b_a64_mod (attrs privileged)\n              (func m4b_alloca_fn ((n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((n i64))\n                  (= (buf0 ptr) (l.alloca (i 24)))\n                  (= (buf1 ptr) (l.alloca (i 16)))\n                  (l.store (type i64) buf0 (i 0) n)\n                  (l.store (type i64) buf1 (i 0) (i 9))\n                  (= (v0 i64) (l.load (type i64) buf0 (i 0)))\n                  (= (v1 i64) (l.load (type i64) buf1 (i 0)))\n                  (= (a0 i64) (l.ptr.to.i64 buf0))\n                  (= (a1 i64) (l.ptr.to.i64 buf1))\n                  (= (s0 i64) (l.add v0 v1))\n                  (= (s1 i64) (l.xor a0 a1))\n                  (= (out i64) (l.add s0 s1))\n                  (ret out)))\n              (func m4b_flush_fn ((p i64) (n i64)) -> (i64)\n                (attrs (effects sync) (caps))\n                (block entry ((p i64) (n i64))\n                  (l.icache.flush p n)\n                  (ret n)))\n              (func m4b_sys_fn ((p i64)) -> (i64)\n                (attrs (effects read write trap div sync) (caps io))\n                (block entry ((p i64))\n                  (= (buf ptr) (l.alloca (i 256)))\n                  (= (bi i64) (l.ptr.to.i64 buf))\n                  (= (s0 i64) (l.sys (sym prctl) (i 0) (i 0) (i 0) (i 0) (i 0)))\n                  (= (s1 i64) (l.sys (sym statx) (i -100) p (i 0) (i 0) bi))\n                  (= (s2 i64) (l.sys (sym seccomp) (i 0) (i 0) (i 0)))\n                  (= (r0 i64) (l.add s0 s1))\n                  (= (out i64) (l.add r0 s2))\n                  (ret out))))";
  const auto m4b_pr = xa_air_parse_str(m4b_src);
  const auto m4b_mod = [&]() -> AlVal {
    if (al_truthy(al_head(m4b_pr))) {
      return al_tail(m4b_pr);
    } else {
      throw std::runtime_error(al_str(al_cat("m4b a64 parse: ", al_tail(m4b_pr))));
    }
  }();
  const auto m4b_cr = xa_be_a64_compile_mod_opts(m4b_mod, fmap, cmod0, nullptr, true);
  [[maybe_unused]] const auto _m4b_chk = [&]() -> AlVal {
    if (al_truthy(xa_air_err_p(m4b_cr))) {
      throw std::runtime_error(al_str(al_tail(m4b_cr)));
    } else {
      return nullptr;
    }
  }();
  const auto m4b_irs = al_nth(int64_t{0}, al_tail(m4b_cr));
  const auto ir_al = al_nth(int64_t{0}, m4b_irs);
  const auto ir_fl = al_nth(int64_t{1}, m4b_irs);
  const auto ir_sy = al_nth(int64_t{2}, m4b_irs);
  const auto tr_ir = xa_be_a64_trampoline_ir();
  const auto tr_stubs = al_list(
    al_list(al_sym("lbl"), "rt_sigaction_ign_pipe"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_init_main_stk"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_w1s_init_heap"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_intern_buf"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "xa_init_program"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_freeze_const_globals"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_w1s_str_from_cstr"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_b_cons"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_sandbox_worker_main"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_find_export"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_b_string_to_number"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_b_parse_lisp"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_cli_args_list"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_b_car"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_b_cdr"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_b_reverse"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_apply_list"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_b_format_sexp"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_write_cstr"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_gc_run"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_err_notfn"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_err_arity"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_err_arity_clo"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_err_type"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_err_i64_val"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_err_not_vec"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_sb_stack_err"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_err_catch_depth"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_arena_unwind_to"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_arena_unwind_to_depth"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_b_vec"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_fatal_str"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_cli_file_arg"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_cli_aln_file_arg"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_cli_aln_manifest"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_cli_env_telemetry"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_cli_validate_flags"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_cli_run_repl"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_cli_run_comp_daemon"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_cli_emit_result"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_print_profile"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_w2s_jit_cli_exec"),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), "rt_w2s_jit_cli_cleanup"),
    al_list(al_sym("ret"))
  );
  return al_list(
    bad_chk,
    bad_big,
    bad_stl,
    bad_ord,
    m4b_sys_ok,
    ir_al,
    ir_fl,
    ir_sy,
    tr_ir,
    tr_stubs
  );
}

/// Check segment of `xa-be-a64-selftest`: Audit backstops, root gating, and reg-offset loadx/storex checks
/// Evaluates bindings `tr-elf` through `shift-ok` in order and returns the list (shk-u m4b-ok lim-ok er-nojit gate-ok rx-vm rx-lm rx-l64 rx-l32 rx-l1 rx-lf64 rx-s64 rx-s32 rx-d16 rx-sc3 shift-ok) consumed by later checks.
// local
[[nodiscard]] AlVal xa_be_a64_selftest_audit_backstops_root_gating(auto cmod0, auto fmap, auto mfr, auto m4b_sys_ok, auto ir_al, auto ir_fl, auto ir_sy, auto tr_ir, auto tr_stubs) {
  const auto tr_elf = xa_be_a64_emit_elf(
    xa_append_fast(tr_ir, tr_stubs),
    xa_append_fast(
      xa_be_a64_rt_data_for(nullptr),
      al_list(
        al_list(al_sym("lbl"), "xa_exports_table"),
        al_list(al_sym("u64"), int64_t{0}),
        al_list(al_sym("u64"), int64_t{0}),
        al_list(al_sym("u64"), int64_t{0}),
        al_list(al_sym("lbl"), "xa_prof_table"),
        al_list(al_sym("u64"), int64_t{0})
      )
    ),
    int64_t{0}
  );
  const auto shk_u_pr = xa_air_parse_str("(air-module shk_u (func f ((a val) (b val)) -> (val) (attrs (effects read write alloc) (caps)) (block entry ((a val) (b val)) (= (p val) (call.rt (sym rt_b_cons) a b)) (ret p))))");
  const auto shk_u = [&]() -> AlVal {
    if (al_truthy(al_head(shk_u_pr))) {
      return al_tail(shk_u_pr);
    } else {
      throw std::runtime_error(al_str("shk_u parse"));
    }
  }();
  const auto shk_rt = xa_be_a64_shake_rt_fns(shk_u, xa_air_rt_core_mod("aarch64"), nullptr);
  const auto shk_fns = xa_air_mod_funcs(shk_rt);
  const auto m4b_ok = al_and(
    m4b_sys_ok,
    [&]() -> AlVal {
      return al_and(
        xa_be_a64_ir_has_op_p(ir_al, al_sym("stp-pre")),
        [&]() -> AlVal {
          return al_and(
            xa_be_a64_ir_has_op_p(ir_al, al_sym("sub-i")),
            [&]() -> AlVal {
              return al_and(
                al_head(xa_be_a64_check_ir_opts(ir_al, nullptr, int64_t{0}, nullptr)),
                [&]() -> AlVal {
                  return al_and(
                    xa_be_a64_ir_has_op_p(ir_fl, al_sym("mrs-ctr-el0")),
                    [&]() -> AlVal {
                      return al_and(
                        xa_be_a64_ir_has_op_p(ir_fl, al_sym("dc-cvau")),
                        [&]() -> AlVal {
                          return al_and(
                            xa_be_a64_ir_has_op_p(ir_fl, al_sym("dsb-ish")),
                            [&]() -> AlVal {
                              return al_and(
                                xa_be_a64_ir_has_op_p(ir_fl, al_sym("ic-ivau")),
                                [&]() -> AlVal {
                                  return al_and(
                                    xa_be_a64_ir_has_op_p(ir_fl, al_sym("isb")),
                                    [&]() -> AlVal {
                                      return al_and(
                                        al_head(xa_be_a64_check_ir_opts(ir_fl, nullptr, int64_t{0}, nullptr)),
                                        [&]() -> AlVal {
                                          return al_and(
                                            xa_be_a64_ir_has_op_p(ir_sy, al_sym("svc")),
                                            [&]() -> AlVal {
                                              return al_and(
                                                al_head(xa_be_a64_check_ir_opts(ir_sy, nullptr, int64_t{0}, nullptr)),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_call_clo"),
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_tail_guard"),
                                                        [&]() -> AlVal {
                                                          return al_and(
                                                            xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_tail_guard_chk"),
                                                            [&]() -> AlVal {
                                                              return al_and(
                                                                xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_call_clo_vec"),
                                                                [&]() -> AlVal {
                                                                  return al_and(
                                                                    xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_clone_thread"),
                                                                    [&]() -> AlVal {
                                                                      return al_and(
                                                                        xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_jit_invoke_tramp"),
                                                                        [&]() -> AlVal {
                                                                          return al_and(
                                                                            xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_sb_longjmp"),
                                                                            [&]() -> AlVal {
                                                                              return al_and(
                                                                                xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_b_xa_try"),
                                                                                [&]() -> AlVal {
                                                                                  return al_and(
                                                                                    xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_try_catch"),
                                                                                    [&]() -> AlVal {
                                                                                      return al_and(
                                                                                        xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_unwind_return"),
                                                                                        [&]() -> AlVal {
                                                                                          return al_and(
                                                                                            (al_head(tr_elf) > int64_t{176}),
                                                                                            [&]() -> AlVal {
                                                                                              return al_and(
                                                                                                al_nth(int64_t{3}, xa_be_a64_rt_abi("rt_b_i64_vec_ref")),
                                                                                                [&]() -> AlVal {
                                                                                                  return al_and(
                                                                                                    al_equal(al_nth(int64_t{1}, xa_be_a64_rt_abi("rt_call_clo_vec")), int64_t{2}),
                                                                                                    [&]() -> AlVal {
                                                                                                      return al_and(
                                                                                                        al_equal(al_nth(int64_t{1}, xa_be_a64_rt_abi("rt_clone_thread")), int64_t{4}),
                                                                                                        [&]() -> AlVal {
                                                                                                          return al_and(
                                                                                                            al_equal(al_nth(int64_t{1}, xa_be_a64_rt_abi("rt_jit_invoke_tramp")), int64_t{7}),
                                                                                                            [&]() -> AlVal {
                                                                                                              return al_and(
                                                                                                                al_equal(al_nth(int64_t{1}, xa_be_a64_rt_abi("rt_sb_longjmp")), int64_t{1}),
                                                                                                                [&]() -> AlVal {
                                                                                                                  return al_and(
                                                                                                                    (!(al_is_null(xa_air_rt_find_fn(shk_fns, "rt_b_cons")))),
                                                                                                                    [&]() -> AlVal {
                                                                                                                      return al_and(
                                                                                                                        (!(al_is_null(xa_air_rt_find_fn(shk_fns, "rt_gc_run")))),
                                                                                                                        [&]() -> AlVal {
                                                                                                                          return al_and(
                                                                                                                            al_is_null(xa_air_rt_find_fn(shk_fns, "rt_b_reverse")),
                                                                                                                            [&]() -> AlVal {
                                                                                                                              return al_and(
                                                                                                                                xa_be_a64_ir_has_exact_op_p(
                                                                                                                                  tr_ir,
                                                                                                                                  al_list(al_sym("movz"), int64_t{17}, int64_t{65520}, int64_t{0})
                                                                                                                                ),
                                                                                                                                [&]() -> AlVal {
                                                                                                                                  return al_and(
                                                                                                                                    xa_be_a64_ir_has_exact_op_p(
                                                                                                                                      tr_ir,
                                                                                                                                      al_list(al_sym("movk"), int64_t{17}, int64_t{253}, int64_t{1})
                                                                                                                                    ),
                                                                                                                                    [&]() -> AlVal {
                                                                                                                                      return al_and(
                                                                                                                                        xa_be_a64_ir_has_exact_op_p(
                                                                                                                                          tr_ir,
                                                                                                                                          al_list(al_sym("str-x"), int64_t{17}, int64_t{16}, int64_t{4040})
                                                                                                                                        ),
                                                                                                                                        [&]() -> AlVal {
                                                                                                                                          return al_and(
                                                                                                                                            xa_be_a64_ir_has_exact_op_p(tr_ir, al_list(al_sym("mov-rr"), int64_t{17}, int64_t{31})),
                                                                                                                                            [&]() -> AlVal {
                                                                                                                                              return al_and(
                                                                                                                                                xa_be_a64_ir_has_exact_op_p(tr_ir, al_list(al_sym("cmp-r"), int64_t{16}, int64_t{17})),
                                                                                                                                                [&]() -> AlVal {
                                                                                                                                                  return al_and(
                                                                                                                                                    (!(al_truthy(xa_be_a64_ir_has_exact_op_p(tr_ir, al_list(al_sym("cmp-r"), int64_t{16}, int64_t{31}))))),
                                                                                                                                                    [&]() -> AlVal {
                                                                                                                                                      return al_and(
                                                                                                                                                        xa_be_a64_ir_has_lbl_def_p(tr_ir, ".La_ccv_nomv"),
                                                                                                                                                        [&]() -> AlVal {
                                                                                                                                                          return al_and(
                                                                                                                                                            xa_be_a64_ir_has_lbl_def_p(tr_ir, ".La_ccv_stk_ok"),
                                                                                                                                                            [&]() -> AlVal {
                                                                                                                                                              return al_and(
                                                                                                                                                                xa_be_a64_ir_has_lbl_def_p(tr_ir, ".La_cli_chk_raw"),
                                                                                                                                                                [&]() -> AlVal {
                                                                                                                                                                  return al_and(
                                                                                                                                                                    xa_be_a64_ir_has_lbl_def_p(xa_be_a64_rt_data_for(nullptr), "rt_opt_sbworker"),
                                                                                                                                                                    [&]() -> AlVal {
                                                                                                                                                                      return xa_be_a64_ir_has_exact_op_p(
                                                                                                                                                                        al_tail(xa_be_a64_init_program_ir(cmod0, "helper", fmap)),
                                                                                                                                                                        al_list(al_sym("bcond"), "ne", ".La_skip_top")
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
  const auto lim_ok = al_and(
    xa_be_a64_mv_off_ok_p(int64_t{11}),
    [&]() -> AlVal {
      return al_and(
        (!al_truthy(xa_be_a64_mv_off_ok_p(int64_t{12}))),
        [&]() -> AlVal {
          return al_and(
            xa_be_a64_fp_ret_count_ok_p(int64_t{8}),
            [&]() -> AlVal {
              return al_and(
                (!al_truthy(xa_be_a64_fp_ret_count_ok_p(int64_t{9}))),
                [&]() -> AlVal {
                  return al_and(
                    xa_be_a64_extra_arg_slot_ok_p(int64_t{1023}, al_sym("gpr")),
                    [&]() -> AlVal {
                      return al_and(
                        (!(al_truthy(xa_be_a64_extra_arg_slot_ok_p(int64_t{1024}, al_sym("gpr"))))),
                        [&]() -> AlVal {
                          return al_and(
                            xa_be_a64_extra_arg_slot_ok_p(int64_t{1022}, al_sym("simd")),
                            [&]() -> AlVal {
                              return (!(al_truthy(xa_be_a64_extra_arg_slot_ok_p(int64_t{1023}, al_sym("simd")))));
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
  const auto er_nojit = xa_be_a64_extra_roots(cmod0, nullptr, nullptr);
  const auto er_jit = xa_be_a64_extra_roots(cmod0, nullptr, true);
  const auto stubs_nj = xa_be_a64_unused_jit_cli_stubs(shk_rt);
  const auto gate_ok = al_and(
    (!(al_truthy(xa_be_a64_in_list_p("rt_sandbox_worker_main", er_nojit)))),
    [&]() -> AlVal {
      return al_and(
        (!(al_truthy(xa_be_a64_in_list_p("rt_w2s_jit_cli_exec", er_nojit)))),
        [&]() -> AlVal {
          return al_and(
            (!(al_truthy(xa_be_a64_in_list_p("rt_w2s_jit_cli_cleanup", er_nojit)))),
            [&]() -> AlVal {
              return al_and(
                xa_be_a64_in_list_p("rt_cli_file_arg", er_nojit),
                [&]() -> AlVal {
                  return al_and(
                    xa_be_a64_in_list_p("rt_cli_aln_file_arg", er_nojit),
                    [&]() -> AlVal {
                      return al_and(
                        xa_be_a64_in_list_p("rt_cli_emit_result", er_nojit),
                        [&]() -> AlVal {
                          return al_and(
                            xa_be_a64_in_list_p("rt_b_format_sexp", er_nojit),
                            [&]() -> AlVal {
                              return al_and(
                                xa_be_a64_in_list_p("rt_b_parse_lisp", er_nojit),
                                [&]() -> AlVal {
                                  return al_and(
                                    xa_be_a64_in_list_p("rt_cli_args_list", er_nojit),
                                    [&]() -> AlVal {
                                      return al_and(
                                        xa_be_a64_in_list_p("rt_sandbox_worker_main", er_jit),
                                        [&]() -> AlVal {
                                          return al_and(
                                            xa_be_a64_in_list_p("rt_w2s_jit_cli_exec", er_jit),
                                            [&]() -> AlVal {
                                              return al_and(
                                                xa_be_a64_in_list_p("rt_w2s_jit_cli_cleanup", er_jit),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    xa_be_a64_ir_has_lbl_def_p(stubs_nj, "rt_sandbox_worker_main"),
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        xa_be_a64_ir_has_lbl_def_p(stubs_nj, "rt_w2s_jit_cli_exec"),
                                                        [&]() -> AlVal {
                                                          return xa_be_a64_ir_has_lbl_def_p(stubs_nj, "rt_w2s_jit_cli_cleanup");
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
  const auto rx_vm = al_put(al_put(al_put(AlMap{}, "v", int64_t{2}), "i", int64_t{1}), "b", int64_t{0});
  const auto rx_lm = al_put(al_put(al_put(AlMap{}, int64_t{2}, "x2"), int64_t{1}, "x1"), int64_t{0}, "x0");
  const auto rx_l64 = al_reverse(al_nth(int64_t{0}, xa_be_a64_emit_loadx(
    al_cons(al_sym("gpr"), int64_t{2}),
    al_list(
      al_list(al_sym("imm-type"), "i64"),
      al_list(al_sym("var"), "b"),
      al_list(al_sym("var"), "i"),
      al_list(al_sym("imm-i"), int64_t{8}),
      al_list(al_sym("imm-i"), int64_t{0})
    ),
    "i64",
    rx_lm,
    rx_vm,
    mfr,
    AlMap{},
    al_list(nullptr, nullptr, cmod0)
  )));
  const auto rx_l32 = al_reverse(al_nth(int64_t{0}, xa_be_a64_emit_loadx(
    al_cons(al_sym("gpr"), int64_t{2}),
    al_list(
      al_list(al_sym("imm-type"), "i32"),
      al_list(al_sym("var"), "b"),
      al_list(al_sym("var"), "i"),
      al_list(al_sym("imm-i"), int64_t{4}),
      al_list(al_sym("imm-i"), int64_t{0})
    ),
    "i32",
    rx_lm,
    rx_vm,
    mfr,
    AlMap{},
    al_list(nullptr, nullptr, cmod0)
  )));
  const auto rx_l1 = al_reverse(al_nth(int64_t{0}, xa_be_a64_emit_loadx(
    al_cons(al_sym("gpr"), int64_t{2}),
    al_list(
      al_list(al_sym("imm-type"), "i64"),
      al_list(al_sym("var"), "b"),
      al_list(al_sym("var"), "i"),
      al_list(al_sym("imm-i"), int64_t{1}),
      al_list(al_sym("imm-i"), int64_t{0})
    ),
    "i64",
    rx_lm,
    rx_vm,
    mfr,
    AlMap{},
    al_list(nullptr, nullptr, cmod0)
  )));
  const auto rx_lf64 = al_reverse(al_nth(int64_t{0}, xa_be_a64_emit_loadx(
    al_cons(al_sym("fpr"), int64_t{0}),
    al_list(
      al_list(al_sym("imm-type"), "f64"),
      al_list(al_sym("var"), "b"),
      al_list(al_sym("var"), "i"),
      al_list(al_sym("imm-i"), int64_t{8}),
      al_list(al_sym("imm-i"), int64_t{0})
    ),
    "f64",
    rx_lm,
    rx_vm,
    mfr,
    AlMap{},
    al_list(nullptr, nullptr, cmod0)
  )));
  const auto rx_s64 = al_reverse(al_nth(int64_t{0}, xa_be_a64_emit_storex(
    al_list(
      al_list(al_sym("imm-type"), "i64"),
      al_list(al_sym("var"), "b"),
      al_list(al_sym("var"), "i"),
      al_list(al_sym("imm-i"), int64_t{8}),
      al_list(al_sym("imm-i"), int64_t{0}),
      al_list(al_sym("var"), "v")
    ),
    AlMap{},
    rx_lm,
    rx_vm,
    mfr,
    AlMap{},
    al_list(nullptr, nullptr, cmod0)
  )));
  const auto rx_s32 = al_reverse(al_nth(int64_t{0}, xa_be_a64_emit_storex(
    al_list(
      al_list(al_sym("imm-type"), "i32"),
      al_list(al_sym("var"), "b"),
      al_list(al_sym("var"), "i"),
      al_list(al_sym("imm-i"), int64_t{4}),
      al_list(al_sym("imm-i"), int64_t{0}),
      al_list(al_sym("var"), "v")
    ),
    AlMap{},
    rx_lm,
    rx_vm,
    mfr,
    AlMap{},
    al_list(nullptr, nullptr, cmod0)
  )));
  const auto rx_d16 = al_reverse(al_nth(int64_t{0}, xa_be_a64_emit_loadx(
    al_cons(al_sym("gpr"), int64_t{2}),
    al_list(
      al_list(al_sym("imm-type"), "i64"),
      al_list(al_sym("var"), "b"),
      al_list(al_sym("var"), "i"),
      al_list(al_sym("imm-i"), int64_t{8}),
      al_list(al_sym("imm-i"), int64_t{16})
    ),
    "i64",
    rx_lm,
    rx_vm,
    mfr,
    AlMap{},
    al_list(nullptr, nullptr, cmod0)
  )));
  const auto rx_sc3 = al_reverse(al_nth(int64_t{0}, xa_be_a64_emit_loadx(
    al_cons(al_sym("gpr"), int64_t{2}),
    al_list(
      al_list(al_sym("imm-type"), "i64"),
      al_list(al_sym("var"), "b"),
      al_list(al_sym("var"), "i"),
      al_list(al_sym("imm-i"), int64_t{3}),
      al_list(al_sym("imm-i"), int64_t{0})
    ),
    "i64",
    rx_lm,
    rx_vm,
    mfr,
    AlMap{},
    al_list(nullptr, nullptr, cmod0)
  )));
  const auto shift_b = al_list(al_sym("var"), "b");
  const auto shift_d = al_cons(al_sym("gpr"), int64_t{2});
  const auto shift_5 = al_list(al_sym("imm-i"), int64_t{5});
  const auto shift_st = al_list(nullptr, nullptr, cmod0);
  const auto shift_ok = (al_equal(al_head(xa_be_a64_emit_shift(
      "shl",
      "i64",
      shift_d,
      shift_b,
      shift_5,
      rx_lm,
      rx_vm,
      mfr,
      AlMap{},
      shift_st
    )), sexp(sexp(al_sym("ubfm"), int64_t{2}, int64_t{0}, int64_t{59}, int64_t{58}))) &&
    al_equal(al_head(xa_be_a64_emit_shift(
      "shr",
      "i64",
      shift_d,
      shift_b,
      shift_5,
      rx_lm,
      rx_vm,
      mfr,
      AlMap{},
      shift_st
    )), sexp(sexp(al_sym("ubfm"), int64_t{2}, int64_t{0}, int64_t{5}, int64_t{63}))) &&
    al_equal(al_head(xa_be_a64_emit_shift(
      "sar",
      "i64",
      shift_d,
      shift_b,
      shift_5,
      rx_lm,
      rx_vm,
      mfr,
      AlMap{},
      shift_st
    )), sexp(sexp(al_sym("sbfm"), int64_t{2}, int64_t{0}, int64_t{5}, int64_t{63}))) &&
    al_equal(al_head(xa_be_a64_emit_shift(
      "sar",
      "i8",
      shift_d,
      shift_b,
      shift_5,
      rx_lm,
      rx_vm,
      mfr,
      AlMap{},
      shift_st
    )), sexp(
      sexp(al_sym("sbfm"), int64_t{2}, int64_t{2}, int64_t{0}, int64_t{7}),
      sexp(al_sym("sbfm"), int64_t{2}, int64_t{2}, int64_t{5}, int64_t{63}),
      sexp(al_sym("sbfm"), int64_t{2}, int64_t{2}, int64_t{0}, int64_t{7}),
      sexp(al_sym("mov-rr"), int64_t{2}, int64_t{0})
    )) &&
    al_equal(al_head(xa_be_a64_emit_shift(
      "shl",
      "i64",
      shift_d,
      shift_b,
      al_list(al_sym("imm-i"), int64_t{64}),
      rx_lm,
      rx_vm,
      mfr,
      AlMap{},
      shift_st
    )), sexp(sexp(al_sym("mov-rr"), int64_t{2}, int64_t{0}))));
  return al_list(
    shk_u,
    m4b_ok,
    lim_ok,
    er_nojit,
    gate_ok,
    rx_vm,
    rx_lm,
    rx_l64,
    rx_l32,
    rx_l1,
    rx_lf64,
    rx_s64,
    rx_s32,
    rx_d16,
    rx_sc3,
    shift_ok
  );
}

/// Check segment of `xa-be-a64-selftest`: R3 checks: combined rt APIs, 2-pass frameless leaf, cbz/cbnz + far, csel, 8B memcpy/mem...
/// Evaluates bindings `rx-ok` through `r3-mod` in order and returns the list (rx-ok cbz-lbls w-cbz w-cbnz w-cbz-far bad-cbz widen-cbz rt-full-pr rt-shk-pr r3-mod) consumed by later checks.
// local
[[nodiscard]] AlVal xa_be_a64_selftest_r3_checks_combined_rt(auto shk_u, auto rx_l64, auto rx_l32, auto rx_l1, auto rx_lf64, auto rx_s64, auto rx_s32, auto rx_d16, auto rx_sc3) {
  const auto rx_ok = al_and(
    al_equal(xa_be_a64_inst_word(
      al_list(al_sym("ldr-rx"), int64_t{0}, int64_t{1}, int64_t{2}, int64_t{1}),
      int64_t{0},
      AlMap{}
    ), int64_t{4167202848LL}),
    [&]() -> AlVal {
      return al_and(
        al_equal(xa_be_a64_inst_word(
          al_list(al_sym("ldrsw-rx"), int64_t{0}, int64_t{1}, int64_t{2}, int64_t{1}),
          int64_t{0},
          AlMap{}
        ), int64_t{3097655328LL}),
        [&]() -> AlVal {
          return al_and(
            al_equal(xa_be_a64_inst_word(
              al_list(al_sym("str-rx"), int64_t{0}, int64_t{1}, int64_t{2}, int64_t{0}),
              int64_t{0},
              AlMap{}
            ), int64_t{4163004448LL}),
            [&]() -> AlVal {
              return al_and(
                xa_be_a64_ir_has_exact_op_p(
                  rx_l64,
                  al_list(al_sym("ldr-rx"), int64_t{2}, int64_t{0}, int64_t{1}, int64_t{1})
                ),
                [&]() -> AlVal {
                  return al_and(
                    (xa_list_len(rx_l64) == int64_t{1}),
                    [&]() -> AlVal {
                      return al_and(
                        xa_be_a64_ir_has_exact_op_p(
                          rx_l32,
                          al_list(al_sym("ldrsw-rx"), int64_t{2}, int64_t{0}, int64_t{1}, int64_t{1})
                        ),
                        [&]() -> AlVal {
                          return al_and(
                            (xa_be_a64_ir_count_op_loop(rx_l32, al_sym("sbfm"), int64_t{0}) == int64_t{0}),
                            [&]() -> AlVal {
                              return al_and(
                                xa_be_a64_ir_has_exact_op_p(
                                  rx_l1,
                                  al_list(al_sym("ldr-rx"), int64_t{2}, int64_t{0}, int64_t{1}, int64_t{0})
                                ),
                                [&]() -> AlVal {
                                  return al_and(
                                    xa_be_a64_ir_has_exact_op_p(
                                      rx_lf64,
                                      al_list(al_sym("ldr-rd"), int64_t{0}, int64_t{0}, int64_t{1}, int64_t{1})
                                    ),
                                    [&]() -> AlVal {
                                      return al_and(
                                        xa_be_a64_ir_has_exact_op_p(
                                          rx_s64,
                                          al_list(al_sym("str-rx"), int64_t{2}, int64_t{0}, int64_t{1}, int64_t{1})
                                        ),
                                        [&]() -> AlVal {
                                          return al_and(
                                            (xa_list_len(rx_s64) == int64_t{1}),
                                            [&]() -> AlVal {
                                              return al_and(
                                                xa_be_a64_ir_has_exact_op_p(
                                                  rx_s32,
                                                  al_list(al_sym("str-rw"), int64_t{2}, int64_t{0}, int64_t{1}, int64_t{1})
                                                ),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    (xa_list_len(rx_s32) == int64_t{1}),
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        xa_be_a64_ir_has_exact_op_p(
                                                          rx_d16,
                                                          al_list(al_sym("add-i"), int64_t{16}, int64_t{0}, int64_t{16})
                                                        ),
                                                        [&]() -> AlVal {
                                                          return al_and(
                                                            xa_be_a64_ir_has_exact_op_p(
                                                              rx_d16,
                                                              al_list(al_sym("ldr-rx"), int64_t{2}, int64_t{16}, int64_t{1}, int64_t{1})
                                                            ),
                                                            [&]() -> AlVal {
                                                              return al_and(
                                                                (!(al_truthy(xa_be_a64_ir_has_op_p(rx_sc3, al_sym("ldr-rx"))))),
                                                                [&]() -> AlVal {
                                                                  return al_and(
                                                                    al_head(xa_be_a64_check_ir_opts(
                                                                      al_cons(al_list(al_sym("lbl"), "f"), xa_append_fast(rx_l64, al_list(al_list(al_sym("ret"))))),
                                                                      nullptr,
                                                                      int64_t{0},
                                                                      true
                                                                    )),
                                                                    [&]() -> AlVal {
                                                                      return al_and(
                                                                        al_head(xa_be_a64_check_ir_opts(
                                                                          al_cons(al_list(al_sym("lbl"), "f"), xa_append_fast(rx_l32, al_list(al_list(al_sym("ret"))))),
                                                                          nullptr,
                                                                          int64_t{0},
                                                                          true
                                                                        )),
                                                                        [&]() -> AlVal {
                                                                          return al_head(xa_be_a64_check_ir_opts(
                                                                            al_cons(al_list(al_sym("lbl"), "f"), xa_append_fast(rx_s64, al_list(al_list(al_sym("ret"))))),
                                                                            nullptr,
                                                                            int64_t{0},
                                                                            true
                                                                          ));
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
  const auto cbz_lbls = al_put(AlMap{}, "t", al_cons(int64_t{4194488}, true));
  const auto w_cbz = xa_be_a64_inst_word(al_list(al_sym("cbz"), int64_t{0}, "t"), int64_t{4194480}, cbz_lbls);
  const auto w_cbnz = xa_be_a64_inst_word(
    al_list(al_sym("cbnz"), int64_t{1}, "t"),
    int64_t{4194480},
    cbz_lbls
  );
  const auto w_cbz_far = xa_be_a64_cbz_far_words(nullptr, int64_t{0}, "t", int64_t{4194480}, cbz_lbls);
  const auto bad_cbz = xa_be_a64_check_ir_opts(
    al_list(
      al_list(al_sym("lbl"), "f"),
      al_list(al_sym("cbz"), int64_t{31}, "f"),
      al_list(al_sym("ret"))
    ),
    nullptr,
    int64_t{0},
    true
  );
  const auto widen_cbz = xa_be_a64_layout_code_fixpoint(
    al_list(
      al_list(al_sym("lbl"), "s"),
      al_list(al_sym("cbz"), int64_t{0}, "far"),
      al_list(al_sym("zeros"), int64_t{1048580}),
      al_list(al_sym("lbl"), "far"),
      al_list(al_sym("ret"))
    ),
    int64_t{0},
    int64_t{0}
  );
  const auto rt_full_pr = xa_air_rt_full_mod_and_lbl_map("aarch64");
  const auto rt_shk_pr = xa_air_rt_shaken_mod_and_lbl_map_opts("aarch64", shk_u, nullptr, nullptr);
  const auto r3_src = "(air-module r3_test (attrs privileged)\n              (func leaf_ok ((x i64) (y i64) (flag b1)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64) (flag b1))\n                  (br flag (bt) (bf)))\n                (block bt ()\n                  (= (z i64) (l.add x y))\n                  (= (c b1) (l.eq z (i 0)))\n                  (br c (bz) (bnz)))\n                (block bf ()\n                  (= (s i64) (l.select flag (i 42) (i 0)))\n                  (ret s))\n                (block bz ()\n                  (ret (i 1)))\n                (block bnz ()\n                  (ret z)))\n              (func leaf_need_frame ((x ptr) (y i64)) -> (i64)\n                (attrs (effects read) (caps))\n                (block entry ((x ptr) (y i64))\n                  (= (h i64) (l.loadx (type i64) x y (i 3) (i 0)))\n                  (= (c b1) (l.eq h (i 0)))\n                  (br c (bt) (bf)))\n                (block bt ()\n                  (ret (i 7)))\n                (block bf ()\n                  (ret h)))\n              (func leaf_mulh ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (h0 i64) (l.mulh x y))\n                  (= (h1 i64) (l.umulh x y))\n                  (= (s i64) (l.add h0 h1))\n                  (ret s)))\n              (func tbz_demo ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (m0 i64) (l.and x (i 8)))\n                  (= (c0 b1) (l.ne m0 (i 0)))\n                  (br c0 (bset) (bclr)))\n                (block bset ()\n                  (= (m1 i64) (l.and y (i 16)))\n                  (= (c1 b1) (l.eq m1 (i 0)))\n                  (br c1 (b1set) (b1clr)))\n                (block bclr ()\n                  (ret (i 0)))\n                (block b1set ()\n                  (ret (i 1)))\n                (block b1clr ()\n                  (ret (i 2))))\n              (func mem_ops ((d ptr) (s ptr) (n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr) (n i64))\n                  (l.memcpy d s n)\n                  (l.memset d (i 65) n)\n                  (ret n))))";
  const auto r3_pr = xa_air_parse_str(r3_src);
  const auto r3_mod = [&]() -> AlVal {
    if (al_truthy(al_head(r3_pr))) {
      return al_tail(r3_pr);
    } else {
      throw std::runtime_error(al_str(al_cat("r3 parse: ", al_tail(r3_pr))));
    }
  }();
  return al_list(
    rx_ok,
    cbz_lbls,
    w_cbz,
    w_cbnz,
    w_cbz_far,
    bad_cbz,
    widen_cbz,
    rt_full_pr,
    rt_shk_pr,
    r3_mod
  );
}

/// Check segment of `xa-be-a64-selftest`: R4 perf & codegen checks:
/// Evaluates bindings `r3-fmap` through `sb-tr-ir` in order and returns the list (ir-leaf-ok ir-leaf-fr ir-mem lf-id-2p r4-ok r3-ok sb-tr-ir) consumed by later checks.
// local
[[nodiscard]] AlVal xa_be_a64_selftest_r4_perf_codegen_checks(auto lmod, auto cmod0, auto fmap, auto irs, auto ir_arith, auto ir_reg, auto mfn, auto tr_ir, auto cbz_lbls, auto w_cbz, auto w_cbnz, auto w_cbz_far, auto bad_cbz, auto widen_cbz, auto rt_full_pr, auto rt_shk_pr, auto r3_mod) {
  const auto r3_fmap = al_put(al_put(al_put(al_put(al_put(AlMap{}, "mem_ops", al_list("xfn_mem_ops", "xclo_mem_ops", int64_t{3})), "tbz_demo", al_list("xfn_tbz_demo", "xclo_tbz_demo", int64_t{2})), "leaf_mulh", al_list("xfn_leaf_mulh", "xclo_leaf_mulh", int64_t{2})), "leaf_need_frame", al_list("xfn_leaf_need_frame", "xclo_leaf_need_frame", int64_t{2})), "leaf_ok", al_list("xfn_leaf_ok", "xclo_leaf_ok", int64_t{3}));
  const auto r3_cr = xa_be_a64_compile_mod_opts(r3_mod, r3_fmap, cmod0, nullptr, true);
  [[maybe_unused]] const auto _r3_chk = [&]() -> AlVal {
    if (al_truthy(xa_air_err_p(r3_cr))) {
      throw std::runtime_error(al_str(al_tail(r3_cr)));
    } else {
      return nullptr;
    }
  }();
  const auto r3_irs = al_nth(int64_t{0}, al_tail(r3_cr));
  const auto ir_leaf_ok = al_nth(int64_t{0}, r3_irs);
  const auto ir_leaf_fr = al_nth(int64_t{1}, r3_irs);
  const auto ir_leaf_mulh = al_nth(int64_t{2}, r3_irs);
  const auto ir_tbz = al_nth(int64_t{3}, r3_irs);
  const auto ir_mem = al_nth(int64_t{4}, r3_irs);
  const auto lf_fn = al_nth(int64_t{1}, xa_air_mod_funcs(r3_mod));
  const auto lf_2p = xa_be_a64_compile_fn_opts(lf_fn, r3_fmap, AlMap{}, cmod0, nullptr, true);
  const auto lf_id_2p = xa_cmod_xcmid(al_nth(int64_t{1}, al_tail(lf_2p)));
  const auto ir_helper = al_nth(int64_t{0}, irs);
  const auto skip_forms = al_list(
    al_list(al_sym("lbl"), "s"),
    al_list(al_sym("bcond"), "eq", "e"),
    al_list(al_sym("zeros"), int64_t{4096}),
    al_list(al_sym("lbl"), "e"),
    al_list(al_sym("ret"))
  );
  const auto skip_lay = xa_be_a64_layout_code_fixpoint(skip_forms, int64_t{0}, int64_t{0});
  const auto w_tbz = xa_be_a64_inst_word(
    al_list(al_sym("tbz"), int64_t{0}, int64_t{3}, "t"),
    int64_t{4194480},
    cbz_lbls
  );
  const auto w_tbnz = xa_be_a64_inst_word(
    al_list(al_sym("tbnz"), int64_t{1}, int64_t{35}, "t"),
    int64_t{4194480},
    cbz_lbls
  );
  const auto w_tbz_far = xa_be_a64_tbz_far_words(
    nullptr,
    int64_t{0},
    int64_t{3},
    "t",
    int64_t{4194480},
    cbz_lbls
  );
  const auto bad_tbz = xa_be_a64_check_ir_opts(
    al_list(
      al_list(al_sym("lbl"), "f"),
      al_list(al_sym("tbz"), int64_t{0}, int64_t{64}, "f"),
      al_list(al_sym("ret"))
    ),
    nullptr,
    int64_t{0},
    true
  );
  const auto bad_numlbl = xa_be_a64_check_ir_opts(
    al_list(
      al_list(al_sym("lbl"), "f"),
      al_list(al_sym("b"), int64_t{999999}),
      al_list(al_sym("ret"))
    ),
    nullptr,
    int64_t{0},
    true
  );
  const auto widen_tbz = xa_be_a64_layout_code_fixpoint(
    al_list(
      al_list(al_sym("lbl"), "s"),
      al_list(al_sym("tbz"), int64_t{0}, int64_t{3}, "far"),
      al_list(al_sym("zeros"), int64_t{32772}),
      al_list(al_sym("lbl"), "far"),
      al_list(al_sym("ret"))
    ),
    int64_t{0},
    int64_t{0}
  );
  const auto lbl_new_r = xa_be_a64_new_lbl(".Ltst_", al_list(nullptr, nullptr, cmod0));
  const auto blk_lbl_r = xa_be_a64_alloc_blk_lbls(int64_t{0}, int64_t{2}, AlMap{}, cmod0);
  const auto xao_tbz_loc = xa_be_a64_enc_text_xao(
    al_list(
      al_list(al_sym("lbl"), "fn_t"),
      al_list(al_sym("lbl"), int64_t{12345}),
      al_list(al_sym("tbz"), int64_t{0}, int64_t{3}, int64_t{12345}),
      al_list(al_sym("ret"))
    )
  );
  const auto xao_tbz_ext = xa_be_a64_enc_text_xao(
    al_list(
      al_list(al_sym("lbl"), "fn_e"),
      al_list(al_sym("tbnz"), int64_t{1}, int64_t{33}, "ext_tgt"),
      al_list(al_sym("ret"))
    )
  );
  const auto mh_vm = al_put(al_put(al_put(AlMap{}, "b", int64_t{2}), "a", int64_t{1}), "d", int64_t{0});
  const auto mh_lm = al_put(al_put(al_put(AlMap{}, int64_t{2}, al_list(al_sym("raw-slot"), int64_t{2})), int64_t{1}, al_list(al_sym("raw-slot"), int64_t{1})), int64_t{0}, al_list(al_sym("raw-slot"), int64_t{0}));
  const auto mh_fr = std::vector<AlVal>{
    al_sym("a64-frame"),
    nullptr,
    nullptr,
    int64_t{0},
    int64_t{0},
    int64_t{0},
    int64_t{0},
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    al_put(al_put(al_put(AlMap{}, int64_t{2}, int64_t{-32}), int64_t{1}, int64_t{-24}), int64_t{0}, int64_t{-16}),
    int64_t{-48},
    int64_t{-64},
    int64_t{-80},
    int64_t{-96},
    int64_t{96},
    AlMap{},
    nullptr,
    AlMap{},
    nullptr,
    int64_t{0},
    int64_t{0},
    AlMap{},
    nullptr,
    AlMap{},
  };
  const auto mh_ctx = std::vector<AlVal>{
    fmap,
    AlMap{},
    mh_lm,
    mh_vm,
    mh_fr,
    nullptr,
    AlMap{},
    AlMap{},
    AlMap{},
    nullptr,
  };
  const auto mh_ins = xa_air_mk_inst(
    al_list(al_list("d", "i64")),
    "l.umulh",
    al_list(al_list(al_sym("var"), "a"), al_list(al_sym("var"), "b")),
    nullptr,
    nullptr,
    nullptr
  );
  const auto mh_ir = al_reverse(al_nth(int64_t{0}, xa_be_a64_lower_inst(mh_ins, int64_t{0}, mfn, mh_ctx, al_list(nullptr, nullptr, cmod0))));
  const auto mir_no_hnd = xa_be_a64_build_mir(
    al_nth(int64_t{0}, xa_air_mod_funcs(r3_mod)),
    xa_air_ra_target_a64()
  );
  const auto mir_w_hnd = xa_be_a64_build_mir(al_nth(int64_t{4}, xa_air_mod_funcs(lmod)), xa_air_ra_target_a64());
  const auto r4_ok = al_and(
    al_eq(al_nth(int64_t{2}, skip_lay), skip_forms),
    [&]() -> AlVal {
      return al_and(
        al_is_int(al_head(lbl_new_r)),
        [&]() -> AlVal {
          return al_and(
            al_is_int(al_get(al_head(blk_lbl_r), int64_t{0})),
            [&]() -> AlVal {
              return al_and(
                al_is_int(al_get(al_head(blk_lbl_r), int64_t{1})),
                [&]() -> AlVal {
                  return al_and(
                    al_equal(al_nth(int64_t{2}, xao_tbz_loc), al_list(al_cons("fn_t", int64_t{0}))),
                    [&]() -> AlVal {
                      return al_and(
                        al_is_null(al_nth(int64_t{3}, xao_tbz_loc)),
                        [&]() -> AlVal {
                          return al_and(
                            al_equal(al_nth(int64_t{3}, xao_tbz_ext), al_list(al_list("TEXT_REL_A64_JUMP26", int64_t{4}, "ext_tgt"))),
                            [&]() -> AlVal {
                              return al_and(
                                al_is_null(al_head(bad_tbz)),
                                [&]() -> AlVal {
                                  return al_and(
                                    al_is_null(al_head(bad_numlbl)),
                                    [&]() -> AlVal {
                                      return al_and(
                                        (w_tbz == int64_t{907542592}),
                                        [&]() -> AlVal {
                                          return al_and(
                                            (w_tbnz == int64_t{3071803457LL}),
                                            [&]() -> AlVal {
                                              return al_and(
                                                (al_head(w_tbz_far) == int64_t{924319808}),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    (al_tail(w_tbz_far) == int64_t{335544321}),
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        xa_be_a64_ir_has_op_p(al_nth(int64_t{2}, widen_tbz), al_sym("tbz-far")),
                                                        [&]() -> AlVal {
                                                          return al_and(
                                                            (!(al_truthy(xa_be_a64_ir_has_op_p(ir_leaf_mulh, al_sym("stp-pre"))))),
                                                            [&]() -> AlVal {
                                                              return al_and(
                                                                xa_be_a64_ir_has_op_p(ir_leaf_mulh, al_sym("smulh")),
                                                                [&]() -> AlVal {
                                                                  return al_and(
                                                                    xa_be_a64_ir_has_op_p(ir_leaf_mulh, al_sym("umulh")),
                                                                    [&]() -> AlVal {
                                                                      return al_and(
                                                                        (!(al_truthy(xa_be_a64_ir_has_op_p(ir_leaf_mulh, al_sym("stur-x"))))),
                                                                        [&]() -> AlVal {
                                                                          return al_and(
                                                                            xa_be_a64_ir_has_exact_op_p(
                                                                              mh_ir,
                                                                              al_list(al_sym("ldur-x"), int64_t{16}, int64_t{29}, int64_t{-24})
                                                                            ),
                                                                            [&]() -> AlVal {
                                                                              return al_and(
                                                                                xa_be_a64_ir_has_exact_op_p(
                                                                                  mh_ir,
                                                                                  al_list(al_sym("ldur-x"), int64_t{17}, int64_t{29}, int64_t{-32})
                                                                                ),
                                                                                [&]() -> AlVal {
                                                                                  return al_and(
                                                                                    xa_be_a64_ir_has_exact_op_p(
                                                                                      mh_ir,
                                                                                      al_list(al_sym("umulh"), int64_t{16}, int64_t{16}, int64_t{17})
                                                                                    ),
                                                                                    [&]() -> AlVal {
                                                                                      return al_and(
                                                                                        xa_be_a64_ir_has_exact_op_p(
                                                                                          mh_ir,
                                                                                          al_list(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-16})
                                                                                        ),
                                                                                        [&]() -> AlVal {
                                                                                          return al_and(
                                                                                            (xa_list_len(mh_ir) == int64_t{4}),
                                                                                            [&]() -> AlVal {
                                                                                              return al_and(
                                                                                                (!(al_truthy(xa_be_a64_ir_has_exact_op_p(
                                                                                                  mh_ir,
                                                                                                  al_list(al_sym("stur-x"), int64_t{11}, int64_t{29}, int64_t{-48})
                                                                                                )))),
                                                                                                [&]() -> AlVal {
                                                                                                  return al_and(
                                                                                                    xa_be_a64_ir_has_exact_op_p(
                                                                                                      ir_leaf_ok,
                                                                                                      al_list(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224})
                                                                                                    ),
                                                                                                    [&]() -> AlVal {
                                                                                                      return al_and(
                                                                                                        xa_be_a64_ir_has_exact_op_p(
                                                                                                          ir_helper,
                                                                                                          al_list(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{224})
                                                                                                        ),
                                                                                                        [&]() -> AlVal {
                                                                                                          return al_and(
                                                                                                            xa_be_a64_ir_has_op_p(ir_helper, al_sym("stp-off")),
                                                                                                            [&]() -> AlVal {
                                                                                                              return al_and(
                                                                                                                xa_be_a64_ir_has_op_p(ir_helper, al_sym("ldp-off")),
                                                                                                                [&]() -> AlVal {
                                                                                                                  return al_and(
                                                                                                                    (!(al_truthy(xa_be_a64_ir_has_op_p(ir_tbz, al_sym("and-bm"))))),
                                                                                                                    [&]() -> AlVal {
                                                                                                                      return al_and(
                                                                                                                        xa_be_a64_ir_has_op_p(ir_tbz, al_sym("tbnz")),
                                                                                                                        [&]() -> AlVal {
                                                                                                                          return al_and(
                                                                                                                            xa_be_a64_ir_has_op_p(ir_tbz, al_sym("tbz")),
                                                                                                                            [&]() -> AlVal {
                                                                                                                              return al_and(
                                                                                                                                xa_be_a64_ir_has_exact_op_p(
                                                                                                                                  tr_ir,
                                                                                                                                  al_list(al_sym("movz"), int64_t{21}, int64_t{64}, int64_t{1})
                                                                                                                                ),
                                                                                                                                [&]() -> AlVal {
                                                                                                                                  return ((!(al_is_null(al_nth(int64_t{0}, mir_no_hnd)))) &&
                                                                                                                                    (!(al_is_null(al_nth(int64_t{0}, mir_w_hnd)))));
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
  const auto r3_ok = al_and(
    (w_cbz == int64_t{3019898944LL}),
    [&]() -> AlVal {
      return al_and(
        (w_cbnz == int64_t{3036676161LL}),
        [&]() -> AlVal {
          return al_and(
            (al_head(w_cbz_far) == int64_t{3036676160LL}),
            [&]() -> AlVal {
              return al_and(
                (al_tail(w_cbz_far) == int64_t{335544321}),
                [&]() -> AlVal {
                  return al_and(
                    al_is_null(al_head(bad_cbz)),
                    [&]() -> AlVal {
                      return al_and(
                        xa_be_a64_ir_has_op_p(al_nth(int64_t{2}, widen_cbz), al_sym("cbz-far")),
                        [&]() -> AlVal {
                          return al_and(
                            al_has(al_tail(rt_full_pr), "rt_call_clo_vec"),
                            [&]() -> AlVal {
                              return al_and(
                                (!(al_is_null(xa_air_rt_find_fn(xa_air_mod_funcs(al_head(rt_shk_pr)), "rt_b_cons")))),
                                [&]() -> AlVal {
                                  return al_and(
                                    al_has(al_tail(rt_shk_pr), "rt_gc_entry"),
                                    [&]() -> AlVal {
                                      return al_and(
                                        (!(al_truthy(xa_be_a64_ir_has_op_p(ir_reg, al_sym("stp-pre"))))),
                                        [&]() -> AlVal {
                                          return al_and(
                                            (!(al_truthy(xa_be_a64_ir_has_op_p(ir_leaf_ok, al_sym("stp-pre"))))),
                                            [&]() -> AlVal {
                                              return al_and(
                                                xa_be_a64_ir_has_op_p(ir_leaf_fr, al_sym("stp-pre")),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    (lf_id_2p == (xa_cmod_xcmid(cmod0) + int64_t{3})),
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        al_or(
                                                          xa_be_a64_ir_has_op_p(ir_leaf_ok, al_sym("cbz")),
                                                          [&]() -> AlVal {
                                                            return xa_be_a64_ir_has_op_p(ir_leaf_ok, al_sym("cbnz"));
                                                          }
                                                        ),
                                                        [&]() -> AlVal {
                                                          return al_and(
                                                            xa_be_a64_ir_has_op_p(ir_arith, al_sym("csel")),
                                                            [&]() -> AlVal {
                                                              return al_and(
                                                                xa_be_a64_ir_has_op_p(ir_leaf_ok, al_sym("csel")),
                                                                [&]() -> AlVal {
                                                                  return al_and(
                                                                    xa_be_a64_ir_has_exact_op_p(
                                                                      ir_leaf_ok,
                                                                      al_list(al_sym("csel"), int64_t{0}, int64_t{16}, int64_t{31}, "ne")
                                                                    ),
                                                                    [&]() -> AlVal {
                                                                      return al_and(
                                                                        xa_be_a64_ir_has_op_p(ir_mem, al_sym("ldr-x")),
                                                                        [&]() -> AlVal {
                                                                          return al_and(
                                                                            xa_be_a64_ir_has_op_p(ir_mem, al_sym("str-x")),
                                                                            [&]() -> AlVal {
                                                                              return al_and(
                                                                                xa_be_a64_ir_has_op_p(ir_mem, al_sym("cbz")),
                                                                                [&]() -> AlVal {
                                                                                  return al_and(
                                                                                    xa_be_a64_ir_has_op_p(ir_mem, al_sym("subs-i")),
                                                                                    [&]() -> AlVal {
                                                                                      return al_and(
                                                                                        xa_be_a64_ir_has_op_p(ir_mem, al_sym("ldr-b")),
                                                                                        [&]() -> AlVal {
                                                                                          return al_and(
                                                                                            xa_be_a64_ir_has_op_p(ir_mem, al_sym("str-b")),
                                                                                            [&]() -> AlVal {
                                                                                              return al_and(
                                                                                                xa_be_a64_rt_nogc_p("rt_b_lt"),
                                                                                                [&]() -> AlVal {
                                                                                                  return al_and(
                                                                                                    xa_be_a64_rt_nogc_p("rt_b_gt"),
                                                                                                    [&]() -> AlVal {
                                                                                                      return al_and(
                                                                                                        xa_be_a64_rt_nogc_p("rt_b_le"),
                                                                                                        [&]() -> AlVal {
                                                                                                          return al_and(
                                                                                                            xa_be_a64_rt_nogc_p("rt_b_ge"),
                                                                                                            [&]() -> AlVal {
                                                                                                              return al_and(
                                                                                                                xa_be_a64_rt_nogc_p("rt_b_num_eq"),
                                                                                                                [&]() -> AlVal {
                                                                                                                  return al_and(
                                                                                                                    xa_be_a64_rt_nogc_p("rt_b_nth"),
                                                                                                                    [&]() -> AlVal {
                                                                                                                      return al_and(
                                                                                                                        xa_be_a64_rt_nogc_p("rt_f64_both"),
                                                                                                                        [&]() -> AlVal {
                                                                                                                          return al_and(
                                                                                                                            xa_be_a64_rt_nogc_p("rt_big_cmp_abs"),
                                                                                                                            [&]() -> AlVal {
                                                                                                                              return al_and(
                                                                                                                                xa_be_a64_rt_nogc_p("rt_el_core"),
                                                                                                                                [&]() -> AlVal {
                                                                                                                                  return al_and(
                                                                                                                                    xa_be_a64_rt_nogc_p("rt_ryu_ent_mv"),
                                                                                                                                    [&]() -> AlVal {
                                                                                                                                      return al_and(
                                                                                                                                        xa_be_a64_rt_nogc_p("rt_ffi_read_i64_fx"),
                                                                                                                                        [&]() -> AlVal {
                                                                                                                                          return al_and(
                                                                                                                                            xa_be_a64_rt_nogc_p("rt_ffi_read_leb128_to"),
                                                                                                                                            [&]() -> AlVal {
                                                                                                                                              return al_and(
                                                                                                                                                xa_be_a64_rt_nogc_p("rt_b_f64_vec_dot_u"),
                                                                                                                                                [&]() -> AlVal {
                                                                                                                                                  return al_and(
                                                                                                                                                    xa_be_a64_rt_nogc_p("rt_b_f64_vec_sum_u"),
                                                                                                                                                    [&]() -> AlVal {
                                                                                                                                                      return ((!al_truthy(xa_be_a64_rt_nogc_p("rt_fbip_f64_vec_axpy_u"))) &&
                                                                                                                                                        (!al_truthy(xa_be_a64_rt_nogc_p("rt_b_int"))) &&
                                                                                                                                                        (!al_truthy(xa_be_a64_rt_nogc_p("rt_b_f64_to_int"))) &&
                                                                                                                                                        (!al_truthy(xa_be_a64_rt_nogc_p("rt_b_string_to_number"))) &&
                                                                                                                                                        (!al_truthy(xa_be_a64_rt_nogc_p("rt_b_string_ref"))) &&
                                                                                                                                                        (!al_truthy(xa_be_a64_rt_nogc_p("rt_b_elt"))));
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
  const auto sb_tr_ir = xa_be_a64_tramp_sb_ir();
  return al_list(ir_leaf_ok, ir_leaf_fr, ir_mem, lf_id_2p, r4_ok, r3_ok, sb_tr_ir);
}

/// Runs bindings `peep-in` through `r5-irs` of `xa-be-a64-selftest` in order and returns the list (peep-out sd16-ir ovf-add-r addc-neg-r fma-ir r5-mod r5-irs) consumed by later checks.
// local
[[nodiscard]] AlVal xa_be_a64_selftest_r5_irs(auto cmod0, auto mfr, auto rx_vm, auto rx_lm) {
  const auto peep_in = al_list(
    al_list(al_sym("lbl"), "fn"),
    al_list(al_sym("mov-rr"), int64_t{0}, int64_t{0}),
    al_list(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{0}),
    al_list(al_sym("sub-i"), int64_t{2}, int64_t{2}, int64_t{0}),
    al_list(al_sym("b"), int64_t{10}),
    al_list(al_sym("lbl"), int64_t{10}),
    al_list(al_sym("stur-x"), int64_t{2}, int64_t{29}, int64_t{-16}),
    al_list(al_sym("ldur-x"), int64_t{3}, int64_t{29}, int64_t{-16}),
    al_list(al_sym("mov-rr"), int64_t{3}, int64_t{2}),
    al_list(al_sym("mov-rr"), int64_t{2}, int64_t{3}),
    al_list(al_sym("stur-x"), int64_t{4}, int64_t{29}, int64_t{-24}),
    al_list(al_sym("ldur-x"), int64_t{4}, int64_t{29}, int64_t{-24}),
    al_list(al_sym("stur-x"), int64_t{31}, int64_t{29}, int64_t{-16}),
    al_list(al_sym("ldur-x"), int64_t{0}, int64_t{29}, int64_t{-16}),
    al_list(al_sym("ret"))
  );
  const auto peep_out = xa_be_a64_peephole(peep_in);
  const auto sd16_ir = al_reverse(al_nth(int64_t{0}, xa_be_a64_emit_storex(
    al_list(
      al_list(al_sym("imm-type"), "i64"),
      al_list(al_sym("var"), "b"),
      al_list(al_sym("var"), "i"),
      al_list(al_sym("imm-i"), int64_t{8}),
      al_list(al_sym("imm-i"), int64_t{16}),
      al_list(al_sym("var"), "v")
    ),
    AlMap{},
    rx_lm,
    rx_vm,
    mfr,
    AlMap{},
    al_list(nullptr, nullptr, cmod0)
  )));
  const auto ovf_add_r = xa_be_a64_emit_alu_ovf_core(
    al_sym("add-ovf"),
    al_cons(al_sym("gpr"), int64_t{0}),
    nullptr,
    nullptr,
    al_list(al_sym("var"), "b"),
    al_list(al_sym("imm-i"), int64_t{42}),
    rx_lm,
    rx_vm,
    mfr,
    AlMap{},
    al_list(nullptr, nullptr, cmod0)
  );
  const auto addc_neg_r = xa_be_a64_emit_alu_ovf_core(
    al_sym("add-c"),
    al_cons(al_sym("gpr"), int64_t{0}),
    nullptr,
    nullptr,
    al_list(al_sym("var"), "b"),
    al_list(al_sym("imm-i"), int64_t{-1}),
    rx_lm,
    rx_vm,
    mfr,
    AlMap{},
    al_list(nullptr, nullptr, cmod0)
  );
  const auto fma_vm = al_put(al_put(al_put(al_put(AlMap{}, "c", int64_t{3}), "b", int64_t{2}), "a", int64_t{1}), "d", int64_t{0});
  const auto fma_lm = al_put(al_put(al_put(al_put(AlMap{}, int64_t{3}, al_list(al_sym("raw-slot"), int64_t{0})), int64_t{2}, "d2"), int64_t{1}, "d1"), int64_t{0}, "d0");
  const auto fma_ir = al_reverse(al_nth(int64_t{0}, xa_be_a64_emit_fma(
    al_cons(al_sym("gpr"), int64_t{-1}),
    "f64",
    al_list(al_sym("var"), "a"),
    al_list(al_sym("var"), "b"),
    al_list(al_sym("var"), "c"),
    fma_lm,
    fma_vm,
    mfr,
    AlMap{},
    al_list(nullptr, nullptr, cmod0)
  )));
  const auto r5_src = "(air-module r5_mod (attrs privileged)\n              (func r5_tst ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (m i64) (l.and x (i 255)))\n                  (= (c b1) (l.eq m (i 0)))\n                  (br c (bz) (bnz)))\n                (block bz () (ret (i 1)))\n                (block bnz () (ret (i 2))))\n              (func r5_mcp24 ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 24))\n                  (ret (i 24))))\n              (func r5_mcp_big ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 1152921504606846976))\n                  (ret (i 0))))\n              (func r5_f64str ((f f64)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps))\n                (block entry ((f f64))\n                  (= (s val) (call.rt (sym rt_f64_to_str_raw) f))\n                  (ret s)))\n              (func r5_trap_leaf ((x val)) -> (val)\n                (attrs (effects trap noreturn) (caps))\n                (block entry ((x val))\n                  (= (ok b1) (l.eq (i 1) (i 0)))\n                  (br ok (bok) (btp)))\n                (block bok () (ret x))\n                (block btp () (attrs cold) (trap (sym i64) x))))";
  const auto r5_pr = xa_air_parse_str(r5_src);
  const auto r5_mod = [&]() -> AlVal {
    if (al_truthy(al_head(r5_pr))) {
      return al_tail(r5_pr);
    } else {
      throw std::runtime_error(al_str(al_cat("r5 parse: ", al_tail(r5_pr))));
    }
  }();
  const auto r5_fmap = al_put(al_put(al_put(al_put(al_put(AlMap{}, "r5_trap_leaf", al_list("xfn_r5_trap_leaf", "xclo_r5_trap_leaf", int64_t{1})), "r5_f64str", al_list("xfn_r5_f64str", "xclo_r5_f64str", int64_t{1})), "r5_mcp_big", al_list("xfn_r5_mcp_big", "xclo_r5_mcp_big", int64_t{2})), "r5_mcp24", al_list("xfn_r5_mcp24", "xclo_r5_mcp24", int64_t{2})), "r5_tst", al_list("xfn_r5_tst", "xclo_r5_tst", int64_t{1}));
  const auto r5_cr = xa_be_a64_compile_mod_opts(r5_mod, r5_fmap, cmod0, nullptr, true);
  [[maybe_unused]] const auto _r5_chk = [&]() -> AlVal {
    if (al_truthy(xa_air_err_p(r5_cr))) {
      throw std::runtime_error(al_str(al_tail(r5_cr)));
    } else {
      return nullptr;
    }
  }();
  const auto r5_irs = al_nth(int64_t{0}, al_tail(r5_cr));
  return al_list(peep_out, sd16_ir, ovf_add_r, addc_neg_r, fma_ir, r5_mod, r5_irs);
}

/// Check segment of `xa-be-a64-selftest`: The packed writer leaves no zero padding between the code and data segments.
/// Evaluates bindings `ir-r5-mcp` through `r5-ok` in order and returns `r5-ok`.
// local
[[nodiscard]] AlVal xa_be_a64_selftest_r5_ok(auto cmod0, auto er_nojit, auto sb_tr_ir, auto ir_clo, auto abi_f64str, auto bm0, auto imm_bm0, auto peep_out, auto sd16_ir, auto ovf_add_r, auto addc_neg_r, auto fma_ir, auto r5_mod, auto r5_irs, auto ir_r5_tst) {
  const auto ir_r5_mcp = al_nth(int64_t{1}, r5_irs);
  const auto ir_r5_mcp_big = al_nth(int64_t{2}, r5_irs);
  const auto ir_r5_f64 = al_nth(int64_t{3}, r5_irs);
  const auto ir_r5_trap = al_nth(int64_t{4}, r5_irs);
  const auto shk_f64 = xa_be_a64_shake_rt_fns(r5_mod, xa_air_rt_full_mod("aarch64"), nullptr);
  const auto r1_src = "(air-module a64_r1_fixes\n              (func r1_cret ((a0 val) (a1 val)) -> (val)\n                (attrs (effects read write move hp trap noreturn) (caps))\n                (block entry ((a0 val) (a1 val))\n                  (h.catch-ret a0 a1)))\n              (func r1_udiv8 ((a i8) (b i8)) -> (i8)\n                (attrs (effects trap) (caps))\n                (block entry ((a i8) (b i8))\n                  (= (q i8) (l.udiv a b))\n                  (ret q)))\n              (func r1_urem16 ((a i16) (b i16)) -> (i16)\n                (attrs (effects trap) (caps))\n                (block entry ((a i16) (b i16))\n                  (= (r i16) (l.urem a b))\n                  (ret r)))\n              (func r1_udiv32 ((a i32) (b i32)) -> (i32)\n                (attrs (effects trap) (caps))\n                (block entry ((a i32) (b i32))\n                  (= (q i32) (l.udiv a b))\n                  (ret q))))";
  const auto r1_pr = xa_air_parse_str(r1_src);
  const auto r1_mod = [&]() -> AlVal {
    if (al_truthy(al_head(r1_pr))) {
      return al_tail(r1_pr);
    } else {
      throw std::runtime_error(al_str(al_cat("r1 parse: ", al_tail(r1_pr))));
    }
  }();
  const auto r1_fmap = al_put(al_put(al_put(al_put(AlMap{}, "r1_udiv32", al_list("xfn_r1_udiv32", "xclo_r1_udiv32", int64_t{2})), "r1_urem16", al_list("xfn_r1_urem16", "xclo_r1_urem16", int64_t{2})), "r1_udiv8", al_list("xfn_r1_udiv8", "xclo_r1_udiv8", int64_t{2})), "r1_cret", al_list("xfn_r1_cret", "xclo_r1_cret", int64_t{2}));
  const auto r1_cr = xa_be_a64_compile_mod_opts(r1_mod, r1_fmap, cmod0, nullptr, true);
  [[maybe_unused]] const auto _r1_chk = [&]() -> AlVal {
    if (al_truthy(xa_air_err_p(r1_cr))) {
      throw std::runtime_error(al_str(al_tail(r1_cr)));
    } else {
      return nullptr;
    }
  }();
  const auto r1_irs = al_nth(int64_t{0}, al_tail(r1_cr));
  const auto ir_r1_cr = al_nth(int64_t{0}, r1_irs);
  const auto ir_r1_u8 = al_nth(int64_t{1}, r1_irs);
  const auto ir_r1_r16 = al_nth(int64_t{2}, r1_irs);
  const auto ir_r1_u32 = al_nth(int64_t{3}, r1_irs);
  const auto r1_auw_idx = xa_be_a64_ir_index_exact(
    ir_r1_cr,
    al_list(al_sym("bl"), "rt_arena_unwind_to"),
    int64_t{0}
  );
  const auto r1_mvc_idx = xa_be_a64_ir_index_exact(
    ir_r1_cr,
    al_list(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{216}),
    int64_t{0}
  );
  const auto r1_mvm_idx = xa_be_a64_ir_index_exact(
    ir_r1_cr,
    al_list(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{224}),
    int64_t{0}
  );
  const auto wb_only_pr = xa_air_parse_str("(air-module wb_only_a64\n                (func wb ((p val) (v val)) -> (val)\n                  (attrs (effects write) (caps))\n                  (block entry ((p val) (v val))\n                    (l.store.wb (type val) p (i 7) v)\n                    (ret p))))");
  const auto wb_only_mod = [&]() -> AlVal {
    if (al_truthy(al_head(wb_only_pr))) {
      return al_tail(wb_only_pr);
    } else {
      throw std::runtime_error(al_str(al_cat("wb parse: ", al_tail(wb_only_pr))));
    }
  }();
  const auto wb_only_refs = xa_be_a64_shake_scan_mod_fns(xa_air_mod_funcs(wb_only_mod), nullptr);
  const auto r1_ok = al_and(
    (r1_auw_idx >= int64_t{0}),
    [&]() -> AlVal {
      return al_and(
        (r1_auw_idx < r1_mvc_idx),
        [&]() -> AlVal {
          return al_and(
            (r1_auw_idx < r1_mvm_idx),
            [&]() -> AlVal {
              return al_and(
                xa_be_a64_in_list_p("rt_rem_slot", wb_only_refs),
                [&]() -> AlVal {
                  return ((xa_be_a64_ir_index_op(ir_r1_u8, al_sym("udiv"), int64_t{0}) >= int64_t{0}) &&
                    (xa_be_a64_ir_index_op(ir_r1_u8, al_sym("udiv"), int64_t{0}) < xa_be_a64_ir_index_op(ir_r1_u8, al_sym("sbfm"), int64_t{0})) &&
                    (xa_be_a64_ir_index_op(ir_r1_r16, al_sym("msub"), int64_t{0}) >= int64_t{0}) &&
                    (xa_be_a64_ir_index_op(ir_r1_r16, al_sym("msub"), int64_t{0}) < xa_be_a64_ir_index_op(ir_r1_r16, al_sym("sbfm"), int64_t{0})) &&
                    (xa_be_a64_ir_index_op(ir_r1_u32, al_sym("udiv"), int64_t{0}) >= int64_t{0}) &&
                    (xa_be_a64_ir_index_op(ir_r1_u32, al_sym("udiv"), int64_t{0}) < xa_be_a64_ir_index_op(ir_r1_u32, al_sym("sbfm"), int64_t{0})));
                }
              );
            }
          );
        }
      );
    }
  );
  const auto btbl_a64 = xa_be_a64_x86data_to_a64_loop(
    al_list(
      al_list(int64_t{0}, "xa_exports_table"),
      al_list(int64_t{46}, int64_t{0}),
      al_list(int64_t{46}, int64_t{1112817986}),
      al_list(int64_t{46}, int64_t{0})
    ),
    nullptr
  );
  const auto pk_sst = xa_be_a64_stream_add_fn_ir(
    al_list(
      al_list(al_sym("lbl"), "_start"),
      al_list(al_sym("lbl"), int64_t{1}),
      al_list(al_sym("adr-lbl"), int64_t{0}, "msg"),
      al_list(al_sym("cbz"), int64_t{0}, int64_t{1}),
      al_list(al_sym("bcond"), "eq", "ext_miss"),
      al_list(al_sym("movz"), int64_t{8}, int64_t{93}, int64_t{0}),
      al_list(al_sym("svc"), int64_t{0})
    ),
    int64_t{0},
    xa_be_a64_stream_new(int64_t{0}, nullptr)
  );
  const auto pk_ch0 = xa_be_a64_stream_finish_chunk(pk_sst);
  const auto pk_ch1 = xa_be_a64_stream_finish_chunk(
    xa_be_a64_stream_add_fn_ir(
      al_list(al_list(al_sym("lbl"), "ext_miss"), al_list(al_sym("ret"))),
      int64_t{0},
      xa_be_a64_stream_new(int64_t{0}, nullptr)
    )
  );
  const auto pk_elf = xa_be_a64_par_merge_packed(
    al_list(pk_ch0, pk_ch1),
    al_list(
      al_list(al_sym("lbl"), "msg"),
      al_list(al_sym("bytes"), "ok"),
      al_list(al_sym("zeros"), int64_t{6})
    ),
    int64_t{0}
  );
  const auto r5_ok = al_and(
    xa_be_a64_packed_far_unconditional_selftest(),
    [&]() -> AlVal {
      return al_and(
        xa_be_a64_ir_has_exact_op_p(
          sb_tr_ir,
          al_list(al_sym("ldur-x"), int64_t{0}, int64_t{29}, int64_t{-240})
        ),
        [&]() -> AlVal {
          return al_and(
            xa_be_a64_ir_has_exact_op_p(sb_tr_ir, al_list(al_sym("bl"), "rt_arena_unwind_to_depth")),
            [&]() -> AlVal {
              return al_and(
                (!(al_truthy(xa_be_a64_ir_has_exact_op_p(sb_tr_ir, al_list(al_sym("bl"), "rt_arena_unwind_to"))))),
                [&]() -> AlVal {
                  return al_and(
                    xa_be_a64_in_list_p("rt_arena_unwind_to_depth", er_nojit),
                    [&]() -> AlVal {
                      return al_and(
                        xa_be_a64_ir_has_exact_op_p(ir_clo, al_list(al_sym("blr"), int64_t{16})),
                        [&]() -> AlVal {
                          return al_and(
                            xa_be_a64_ir_has_exact_op_p(ir_clo, al_list(al_sym("bl"), "rt_call_clo")),
                            [&]() -> AlVal {
                              return al_and(
                                al_equal(al_nth(int64_t{1}, abi_f64str), int64_t{1}),
                                [&]() -> AlVal {
                                  return al_and(
                                    al_is_null(al_nth(int64_t{2}, abi_f64str)),
                                    [&]() -> AlVal {
                                      return al_and(
                                        al_equal(al_nth(int64_t{3}, abi_f64str), true),
                                        [&]() -> AlVal {
                                          return al_and(
                                            (!(al_is_null(xa_air_rt_find_fn(xa_air_mod_funcs(shk_f64), "rt_f64_to_str_raw")))),
                                            [&]() -> AlVal {
                                              return al_and(
                                                (!(al_is_null(xa_air_rt_find_fn(xa_air_mod_funcs(shk_f64), "rt_ryu_format")))),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    al_equal(xa_be_a64_inst_word(
                                                      al_list(al_sym("madd"), int64_t{0}, int64_t{1}, int64_t{2}, int64_t{3}),
                                                      int64_t{0},
                                                      AlMap{}
                                                    ), int64_t{2600602656LL}),
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        (!al_is_null(bm0)),
                                                        [&]() -> AlVal {
                                                          return al_and(
                                                            (al_nth(int64_t{0}, bm0) == int64_t{0}),
                                                            [&]() -> AlVal {
                                                              return al_and(
                                                                (xa_list_len(imm_bm0) == int64_t{1}),
                                                                [&]() -> AlVal {
                                                                  return al_and(
                                                                    xa_be_a64_ir_has_op_p(imm_bm0, al_sym("orr-bm0")),
                                                                    [&]() -> AlVal {
                                                                      return al_and(
                                                                        xa_be_a64_ir_has_exact_op_p(peep_out, al_list(al_sym("mov-rr"), int64_t{3}, int64_t{2})),
                                                                        [&]() -> AlVal {
                                                                          return al_and(
                                                                            (!(al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, al_list(al_sym("mov-rr"), int64_t{0}, int64_t{0}))))),
                                                                            [&]() -> AlVal {
                                                                              return al_and(
                                                                                (!(al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, al_list(al_sym("mov-rr"), int64_t{2}, int64_t{3}))))),
                                                                                [&]() -> AlVal {
                                                                                  return al_and(
                                                                                    (!(al_truthy(xa_be_a64_ir_has_exact_op_p(
                                                                                      peep_out,
                                                                                      al_list(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{0})
                                                                                    )))),
                                                                                    [&]() -> AlVal {
                                                                                      return al_and(
                                                                                        (!(al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, al_list(al_sym("b"), int64_t{10}))))),
                                                                                        [&]() -> AlVal {
                                                                                          return al_and(
                                                                                            (!(al_truthy(xa_be_a64_ir_has_exact_op_p(
                                                                                              peep_out,
                                                                                              al_list(al_sym("ldur-x"), int64_t{4}, int64_t{29}, int64_t{-24})
                                                                                            )))),
                                                                                            [&]() -> AlVal {
                                                                                              return al_and(
                                                                                                xa_be_a64_ir_has_exact_op_p(
                                                                                                  peep_out,
                                                                                                  al_list(al_sym("stur-x"), int64_t{31}, int64_t{29}, int64_t{-16})
                                                                                                ),
                                                                                                [&]() -> AlVal {
                                                                                                  return al_and(
                                                                                                    xa_be_a64_ir_has_exact_op_p(
                                                                                                      peep_out,
                                                                                                      al_list(al_sym("ldur-x"), int64_t{0}, int64_t{29}, int64_t{-16})
                                                                                                    ),
                                                                                                    [&]() -> AlVal {
                                                                                                      return al_and(
                                                                                                        xa_be_a64_ir_has_exact_op_p(
                                                                                                          sd16_ir,
                                                                                                          al_list(al_sym("add-i"), int64_t{16}, int64_t{0}, int64_t{16})
                                                                                                        ),
                                                                                                        [&]() -> AlVal {
                                                                                                          return al_and(
                                                                                                            xa_be_a64_ir_has_exact_op_p(
                                                                                                              sd16_ir,
                                                                                                              al_list(al_sym("str-rx"), int64_t{2}, int64_t{16}, int64_t{1}, int64_t{1})
                                                                                                            ),
                                                                                                            [&]() -> AlVal {
                                                                                                              return al_and(
                                                                                                                xa_be_a64_ir_has_op_p(
                                                                                                                  al_reverse(al_nth(int64_t{0}, al_tail(ovf_add_r))),
                                                                                                                  al_sym("adds-i")
                                                                                                                ),
                                                                                                                [&]() -> AlVal {
                                                                                                                  return al_and(
                                                                                                                    (!(al_truthy(xa_be_a64_ir_has_op_p(
                                                                                                                      al_reverse(al_nth(int64_t{0}, al_tail(addc_neg_r))),
                                                                                                                      al_sym("subs-i")
                                                                                                                    )))),
                                                                                                                    [&]() -> AlVal {
                                                                                                                      return al_and(
                                                                                                                        (!(al_truthy(xa_be_a64_ir_has_op_p(fma_ir, al_sym("stur-d"))))),
                                                                                                                        [&]() -> AlVal {
                                                                                                                          return al_and(
                                                                                                                            xa_be_a64_ir_has_exact_op_p(
                                                                                                                              fma_ir,
                                                                                                                              al_list(al_sym("fmadd-d"), int64_t{30}, int64_t{1}, int64_t{2}, int64_t{30})
                                                                                                                            ),
                                                                                                                            [&]() -> AlVal {
                                                                                                                              return al_and(
                                                                                                                                xa_be_a64_ir_has_op_p(ir_r5_tst, al_sym("tst-bm")),
                                                                                                                                [&]() -> AlVal {
                                                                                                                                  return al_and(
                                                                                                                                    (!(al_truthy(xa_be_a64_ir_has_op_p(ir_r5_tst, al_sym("and-bm"))))),
                                                                                                                                    [&]() -> AlVal {
                                                                                                                                      return al_and(
                                                                                                                                        xa_be_a64_ir_has_op_p(ir_r5_mcp, al_sym("ldp-off")),
                                                                                                                                        [&]() -> AlVal {
                                                                                                                                          return al_and(
                                                                                                                                            xa_be_a64_ir_has_op_p(ir_r5_mcp, al_sym("stp-off")),
                                                                                                                                            [&]() -> AlVal {
                                                                                                                                              return al_and(
                                                                                                                                                xa_be_a64_ir_has_op_p(ir_r5_mcp, al_sym("ldr-x")),
                                                                                                                                                [&]() -> AlVal {
                                                                                                                                                  return al_and(
                                                                                                                                                    xa_be_a64_ir_has_op_p(ir_r5_mcp, al_sym("str-x")),
                                                                                                                                                    [&]() -> AlVal {
                                                                                                                                                      return al_and(
                                                                                                                                                        (!(al_truthy(xa_be_a64_ir_has_op_p(ir_r5_mcp, al_sym("cmp-i"))))),
                                                                                                                                                        [&]() -> AlVal {
                                                                                                                                                          return al_and(
                                                                                                                                                            xa_be_a64_ir_has_op_p(ir_r5_mcp_big, al_sym("cmp-i")),
                                                                                                                                                            [&]() -> AlVal {
                                                                                                                                                              return al_and(
                                                                                                                                                                xa_be_a64_ir_has_exact_op_p(ir_r5_f64, al_list(al_sym("bl"), "rt_f64_to_str_raw")),
                                                                                                                                                                [&]() -> AlVal {
                                                                                                                                                                  return al_and(
                                                                                                                                                                    xa_be_a64_ir_has_exact_op_p(
                                                                                                                                                                      ir_r5_trap,
                                                                                                                                                                      al_list(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2})
                                                                                                                                                                    ),
                                                                                                                                                                    [&]() -> AlVal {
                                                                                                                                                                      return al_and(
                                                                                                                                                                        xa_be_a64_ir_has_exact_op_p(
                                                                                                                                                                          ir_r5_trap,
                                                                                                                                                                          al_list(al_sym("mov-rr"), int64_t{29}, int64_t{31})
                                                                                                                                                                        ),
                                                                                                                                                                        [&]() -> AlVal {
                                                                                                                                                                          return al_and(
                                                                                                                                                                            xa_be_a64_ir_has_exact_op_p(ir_r5_trap, al_list(al_sym("bl"), "rt_err_i64_val")),
                                                                                                                                                                            [&]() -> AlVal {
                                                                                                                                                                              return al_and(
                                                                                                                                                                                xa_be_a64_ir_has_exact_op_p(ir_r5_trap, al_list(al_sym("brk"), int64_t{0})),
                                                                                                                                                                                [&]() -> AlVal {
                                                                                                                                                                                  return al_and(
                                                                                                                                                                                    (!(al_is_null(xa_air_rt_find_fn(xa_air_mod_funcs(shk_f64), "rt_print_backtrace")))),
                                                                                                                                                                                    [&]() -> AlVal {
                                                                                                                                                                                      return al_and(
                                                                                                                                                                                        (!(al_is_null(xa_air_rt_find_fn(xa_air_mod_funcs(shk_f64), "rt_bt_scan_any")))),
                                                                                                                                                                                        [&]() -> AlVal {
                                                                                                                                                                                          return al_and(
                                                                                                                                                                                            (!(al_is_null(xa_air_rt_find_fn(xa_air_mod_funcs(shk_f64), "rt_bt_scan_tbl")))),
                                                                                                                                                                                            [&]() -> AlVal {
                                                                                                                                                                                              return al_and(
                                                                                                                                                                                                al_equal(al_nth(int64_t{2}, btbl_a64), al_list(al_sym("u64"), int64_t{1112817986})),
                                                                                                                                                                                                [&]() -> AlVal {
                                                                                                                                                                                                  return al_and(
                                                                                                                                                                                                    (al_head(pk_elf) > int64_t{176}),
                                                                                                                                                                                                    [&]() -> AlVal {
                                                                                                                                                                                                      return al_and((al_head(pk_elf) < int64_t{65536}), [&]() -> AlVal { return r1_ok; });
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
  return r5_ok;
}

/// Check segment of `xa-be-a64-selftest`: Adversarial audit regressions (bjoin live-edge fusion, cmp-i 0 flag lookahead)
/// Evaluates bindings `bj-pr` through `adv-ok` in order and returns the list (r15-ok adv-ok) consumed by later checks.
// local
[[nodiscard]] AlVal xa_be_a64_selftest_adversarial_audit_regressions_bjoin(auto cmod0, auto sb_tr_ir) {
  const auto bj_pr = xa_air_parse_str("(air-module bj_mod (attrs privileged)\n                     (func bj_bug ((a i64) (b i64)) -> (i64)\n                       (attrs (effects div) (caps))\n                       (block entry ((a i64) (b i64))\n                         (= (c b1) (l.lt a b))\n                         (jump (j c)))\n                       (block j ((p b1))\n                         (br p (exit c) (retry)))\n                       (block retry ()\n                         (= (t1 b1) (l.eq a a))\n                         (jump (j t1)))\n                       (block exit ((res b1))\n                         (= (z i64) (l.zext res))\n                         (ret z))))");
  const auto bj_mod = [&]() -> AlVal {
    if (al_truthy(al_head(bj_pr))) {
      return al_tail(bj_pr);
    } else {
      throw std::runtime_error(al_str(al_cat("a64 bj parse: ", al_tail(bj_pr))));
    }
  }();
  const auto bj_fmap = al_put(AlMap{}, "bj_bug", al_list("xfn_bj_bug", "xclo_bj_bug", int64_t{2}));
  const auto bj_cr = xa_be_a64_compile_mod_opts(bj_mod, bj_fmap, cmod0, nullptr, true);
  const auto bj_ir = al_if(al_truthy(xa_air_err_p(bj_cr)), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{0}, al_nth(int64_t{0}, al_tail(bj_cr))); });
  const auto fl_peep = xa_be_a64_peephole(
    al_list(
      al_list(al_sym("cmp-i"), int64_t{0}, int64_t{0}),
      al_list(al_sym("bcond"), "eq", int64_t{10}),
      al_list(al_sym("mov-rr"), int64_t{2}, int64_t{3}),
      al_list(al_sym("csel"), int64_t{2}, int64_t{1}, int64_t{0}, "eq"),
      al_list(al_sym("lbl"), int64_t{10})
    )
  );
  const auto bigf_pr = xa_air_parse_str("(air-module bigf_mod (attrs privileged)\n                       (func bigf_alloca ((x i64)) -> (i64)\n                         (attrs (effects read write) (caps))\n                         (block entry ((x i64))\n                           (= (buf ptr) (l.alloca (i 8192)))\n                           (l.store (type i64) buf (i 0) x)\n                           (= (v i64) (l.load (type i64) buf (i 0)))\n                           (ret v))))");
  const auto bigf_mod = [&]() -> AlVal {
    if (al_truthy(al_head(bigf_pr))) {
      return al_tail(bigf_pr);
    } else {
      throw std::runtime_error(al_str(al_cat("a64 bigf parse: ", al_tail(bigf_pr))));
    }
  }();
  const auto bigf_fmap = al_put(AlMap{}, "bigf_alloca", al_list("xfn_bigf_alloca", "xclo_bigf_alloca", int64_t{1}));
  const auto bigf_cr = xa_be_a64_compile_mod_opts(bigf_mod, bigf_fmap, cmod0, nullptr, true);
  const auto bigf_ir = al_if(al_truthy(xa_air_err_p(bigf_cr)), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{0}, al_nth(int64_t{0}, al_tail(bigf_cr))); });
  const auto try_tr_ir = xa_be_a64_tramp_try_ir();
  const auto bad_sg_fast = xa_be_a64_check_ir_full(
    al_list(
      al_list(al_sym("lbl"), "f"),
      al_list(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{504}),
      al_list(al_sym("cmp-sp"), int64_t{31}, int64_t{16}),
      al_list(al_sym("bcond"), "ls", "rt_sb_stack_err"),
      al_list(al_sym("ret"))
    ),
    nullptr,
    int64_t{0},
    nullptr,
    int64_t{8208}
  );
  const auto bad_sg_small = xa_be_a64_check_ir_full(
    al_list(
      al_list(al_sym("lbl"), "f"),
      al_list(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{504}),
      al_list(al_sym("cbz"), int64_t{16}, ".Lsg_0"),
      al_list(al_sym("movz"), int64_t{17}, int64_t{4112}, int64_t{0}),
      al_list(al_sym("adds-r"), int64_t{16}, int64_t{16}, int64_t{17}),
      al_list(al_sym("bcond"), "cs", "rt_sb_stack_err"),
      al_list(al_sym("cmp-sp"), int64_t{31}, int64_t{16}),
      al_list(al_sym("bcond"), "ls", "rt_sb_stack_err"),
      al_list(al_sym("lbl"), ".Lsg_0"),
      al_list(al_sym("ret"))
    ),
    nullptr,
    int64_t{0},
    nullptr,
    int64_t{8208}
  );
  const auto bad_sg_skip = xa_be_a64_check_ir_full(
    al_list(
      al_list(al_sym("lbl"), "f"),
      al_list(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{504}),
      al_list(al_sym("cbz"), int64_t{16}, ".Lwrong"),
      al_list(al_sym("movz"), int64_t{17}, int64_t{8208}, int64_t{0}),
      al_list(al_sym("adds-r"), int64_t{16}, int64_t{16}, int64_t{17}),
      al_list(al_sym("bcond"), "cs", "rt_sb_stack_err"),
      al_list(al_sym("cmp-sp"), int64_t{31}, int64_t{16}),
      al_list(al_sym("bcond"), "ls", "rt_sb_stack_err"),
      al_list(al_sym("lbl"), ".Lsg_0"),
      al_list(al_sym("ret"))
    ),
    nullptr,
    int64_t{0},
    nullptr,
    int64_t{8208}
  );
  const auto ok_sg_big = xa_be_a64_check_ir_full(
    al_list(
      al_list(al_sym("lbl"), "f"),
      al_list(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{504}),
      al_list(al_sym("cbz"), int64_t{16}, ".Lsg_0"),
      al_list(al_sym("movz"), int64_t{17}, int64_t{8208}, int64_t{0}),
      al_list(al_sym("adds-r"), int64_t{16}, int64_t{16}, int64_t{17}),
      al_list(al_sym("bcond"), "cs", "rt_sb_stack_err"),
      al_list(al_sym("cmp-sp"), int64_t{31}, int64_t{16}),
      al_list(al_sym("bcond"), "ls", "rt_sb_stack_err"),
      al_list(al_sym("lbl"), ".Lsg_0"),
      al_list(al_sym("ret"))
    ),
    nullptr,
    int64_t{0},
    nullptr,
    int64_t{8208}
  );
  const auto r15_ok = al_and(
    xa_be_a64_pad_reloads_roots_p(try_tr_ir, "rt_try_catch"),
    [&]() -> AlVal {
      return al_and(
        xa_be_a64_pad_reloads_roots_p(sb_tr_ir, "rt_sb_catch_a64"),
        [&]() -> AlVal {
          return al_and(
            xa_be_a64_ir_has_exact_op_p(
              sb_tr_ir,
              al_list(al_sym("add-i12"), int64_t{10}, int64_t{28}, int64_t{16})
            ),
            [&]() -> AlVal {
              return al_and(
                xa_be_a64_ir_has_exact_op_p(
                  sb_tr_ir,
                  al_list(al_sym("add-i"), int64_t{10}, int64_t{10}, int64_t{1088})
                ),
                [&]() -> AlVal {
                  return al_and(
                    xa_be_a64_ir_has_exact_op_p(
                      sb_tr_ir,
                      al_list(al_sym("add-i12"), int64_t{11}, int64_t{28}, int64_t{17})
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        (!al_truthy(xa_air_err_p(bigf_cr))),
                        [&]() -> AlVal {
                          return al_and(
                            xa_be_a64_ir_has_exact_op_p(
                              bigf_ir,
                              al_list(al_sym("adds-r"), int64_t{16}, int64_t{16}, int64_t{17})
                            ),
                            [&]() -> AlVal {
                              return al_and(
                                xa_be_a64_ir_has_exact_op_p(bigf_ir, al_list(al_sym("bcond"), "cs", "rt_sb_stack_err")),
                                [&]() -> AlVal {
                                  return al_and(
                                    xa_be_a64_ir_has_exact_op_p(
                                      bigf_ir,
                                      al_list(al_sym("cmp-sp"), int64_t{31}, int64_t{16})
                                    ),
                                    [&]() -> AlVal {
                                      return al_and(
                                        xa_be_a64_ir_has_exact_op_p(bigf_ir, al_list(al_sym("bcond"), "ls", "rt_sb_stack_err")),
                                        [&]() -> AlVal {
                                          return al_and(
                                            al_is_null(al_head(bad_sg_fast)),
                                            [&]() -> AlVal {
                                              return al_and(
                                                al_is_null(al_head(bad_sg_small)),
                                                [&]() -> AlVal {
                                                  return al_and(al_is_null(al_head(bad_sg_skip)), [&]() -> AlVal { return al_head(ok_sg_big); });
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
  const auto adv_ok = al_and(
    (!al_truthy(xa_air_err_p(bj_cr))),
    [&]() -> AlVal {
      return al_and(
        xa_be_a64_ir_has_op_p(bj_ir, al_sym("cset")),
        [&]() -> AlVal {
          return al_and(
            xa_be_a64_ir_has_exact_op_p(fl_peep, al_list(al_sym("cmp-i"), int64_t{0}, int64_t{0})),
            [&]() -> AlVal {
              return r15_ok;
            }
          );
        }
      );
    }
  );
  return al_list(r15_ok, adv_ok);
}

/// Counts of the 64-bit rotates `(ror-i64 rd rn k)` in an AArch64 IR list, in order.
// local
[[nodiscard]] AlVal xa_be_a64_st_ror64_cnts(auto ir, auto acc) {
  if (al_is_null(ir)) {
    return al_reverse(acc);
  } else if (al_is_pair(al_head(ir)) && al_eq(al_head(al_head(ir)), al_sym("ror-i64"))) {
    return xa_be_a64_st_ror64_cnts(al_tail(ir), al_cons(al_nth(int64_t{3}, al_head(ir)), acc));
  } else {
    return xa_be_a64_st_ror64_cnts(al_tail(ir), acc);
  }
}

/// The rotate idiom of `xa-be-x64-rot-selftest-src` lowers to one `ror xd, xn, #(64-k)` (EXTR, full and fast RA)
/// and the near misses (BigInt shift counts included, Neon 98cef53d MEDIUM-1) get none; the EXTR words match GNU
/// objdump and clang for sample registers and counts.
[[nodiscard]] AlVal xa_be_a64_rotate_selftest() {
  const auto pr = xa_air_parse_str(xa_be_x64_rot_selftest_src());
  const auto full = al_if(al_truthy(al_head(pr)), [&]() { return xa_be_a64_compile_mod_opts(al_tail(pr), AlMap{}, xa_cmod_new(), nullptr, true); }, [&]() { return xa_air_err("rot parse"); });
  const auto fast = al_if(al_truthy(al_head(pr)), [&]() { return xa_be_a64_compile_mod_opts(al_tail(pr), AlMap{}, xa_cmod_new(), true, true); }, [&]() { return xa_air_err("rot parse"); });
  const auto fi = al_if(al_truthy(xa_air_err_p(full)), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{0}, al_tail(full)); });
  const auto ai = al_if(al_truthy(xa_air_err_p(fast)), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{0}, al_tail(fast)); });
  if ((!al_truthy(xa_air_err_p(full))) &&
    (!al_truthy(xa_air_err_p(fast))) &&
    al_equal(xa_be_a64_st_ror64_cnts(al_nth(int64_t{0}, fi), nullptr), al_list(int64_t{33})) &&
    al_equal(xa_be_a64_st_ror64_cnts(al_nth(int64_t{1}, fi), nullptr), al_list(int64_t{1})) &&
    al_equal(xa_be_a64_st_ror64_cnts(al_nth(int64_t{2}, fi), nullptr), al_list(int64_t{57})) &&
    al_equal(xa_be_a64_st_ror64_cnts(al_nth(int64_t{0}, ai), nullptr), al_list(int64_t{33})) &&
    al_equal(xa_be_a64_st_ror64_cnts(al_nth(int64_t{2}, ai), nullptr), al_list(int64_t{57})) &&
    al_is_null(xa_be_a64_st_ror64_cnts(al_nth(int64_t{3}, fi), nullptr)) &&
    al_is_null(xa_be_a64_st_ror64_cnts(al_nth(int64_t{4}, fi), nullptr)) &&
    al_is_null(xa_be_a64_st_ror64_cnts(al_nth(int64_t{5}, fi), nullptr)) &&
    al_is_null(xa_be_a64_st_ror64_cnts(al_nth(int64_t{6}, fi), nullptr)) &&
    al_is_null(xa_be_a64_st_ror64_cnts(al_nth(int64_t{7}, fi), nullptr)) &&
    al_is_null(xa_be_a64_st_ror64_cnts(al_nth(int64_t{8}, fi), nullptr)) &&
    al_is_null(xa_be_a64_st_ror64_cnts(al_nth(int64_t{9}, fi), nullptr)) &&
    al_is_null(xa_be_a64_st_ror64_cnts(al_nth(int64_t{8}, ai), nullptr)) &&
    al_is_null(xa_be_a64_st_ror64_cnts(al_nth(int64_t{9}, ai), nullptr)) &&
    (xa_be_a64_inst_word(
      al_list(al_sym("ror-i64"), int64_t{0}, int64_t{1}, int64_t{33}),
      int64_t{0},
      nullptr
    ) == int64_t{2478933024LL}) &&
    (xa_be_a64_inst_word(
      al_list(al_sym("ror-i64"), int64_t{28}, int64_t{28}, int64_t{1}),
      int64_t{0},
      nullptr
    ) == int64_t{2480670620LL}) &&
    (xa_be_a64_inst_word(
      al_list(al_sym("ror-i64"), int64_t{5}, int64_t{30}, int64_t{63}),
      int64_t{0},
      nullptr
    ) == int64_t{2480865221LL}) &&
    (xa_be_a64_inst_word(
      al_list(al_sym("ror-i64"), int64_t{17}, int64_t{16}, int64_t{32}),
      int64_t{0},
      nullptr
    ) == int64_t{2479915537LL})) {
    return true;
  } else {
    throw std::runtime_error(al_str("a64 selftest: 64-bit rotate idiom (ror/EXTR) regression"));
  }
}

/// Count non-x29/non-x28 64-bit loads (`ldr-x`/`ldur-x`) or stores (`str-x`/`stur-x`) in an AArch64 IR list.
// local
[[nodiscard]] AlVal xa_be_a64_st_nonfp_mem_cnt(auto ir, auto store_p, auto n) {
  if (al_is_null(ir)) {
    return n;
  } else {
    const auto ins = al_head(ir);
    const auto op = al_head(ins);
    const auto rn = al_if((al_is_pair(al_tail(ins)) && al_is_pair(al_tail(al_tail(ins)))), [&]() { return al_nth(int64_t{2}, ins); }, [&]() { return int64_t{-1}; });
    const auto hit = al_and(
      (al_truthy(store_p) ? (al_eq(op, al_sym("str-x")) || al_eq(op, al_sym("stur-x"))) : (al_eq(op, al_sym("ldr-x")) || al_eq(op, al_sym("ldur-x")))),
      [&]() -> AlVal {
        return ((!(al_equal(rn, int64_t{29}))) && (!(al_equal(rn, int64_t{28}))));
      }
    );
    return xa_be_a64_st_nonfp_mem_cnt(
      al_tail(ir),
      store_p,
      al_if(al_truthy(hit), [&]() { return al_fx_add(n, int64_t{1}); }, [&]() { return n; })
    );
  }
}

/// Verify AArch64 lowering, non-pairing volatile guard, and barrier encodings for MMIO ops and hardware I/O fences.
[[nodiscard]] AlVal xa_be_a64_mmio_selftest() {
  const auto pr = xa_air_parse_str(xa_be_x64_mmio_selftest_src());
  const auto full = al_if(al_truthy(al_head(pr)), [&]() { return xa_be_a64_compile_mod_opts(al_tail(pr), AlMap{}, xa_cmod_new(), nullptr, true); }, [&]() { return xa_air_err("mmio parse"); });
  const auto fast = al_if(al_truthy(al_head(pr)), [&]() { return xa_be_a64_compile_mod_opts(al_tail(pr), AlMap{}, xa_cmod_new(), true, true); }, [&]() { return xa_air_err("mmio parse"); });
  const auto fi = al_if(al_truthy(xa_air_err_p(full)), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{0}, al_tail(full)); });
  const auto ai = al_if(al_truthy(xa_air_err_p(fast)), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{0}, al_tail(fast)); });
  const auto rw32 = al_if(al_is_null(fi), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{0}, fi); });
  const auto rw64 = al_if(al_is_null(fi), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{1}, fi); });
  const auto pair64 = al_if(al_is_null(fi), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{2}, fi); });
  const auto leg = al_if(al_is_null(fi), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{3}, fi); });
  const auto rw32_f = al_if(al_is_null(ai), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{0}, ai); });
  const auto rw64_f = al_if(al_is_null(ai), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{1}, ai); });
  if ((!al_truthy(xa_air_err_p(full))) &&
    (!al_truthy(xa_air_err_p(fast))) &&
    (al_truthy(xa_be_a64_ir_has_op_p(rw32, al_sym("str-w"))) ||
      al_truthy(xa_be_a64_ir_has_op_p(rw32, al_sym("stur-w")))) &&
    (al_truthy(xa_be_a64_ir_has_op_p(rw32, al_sym("ldr-w"))) ||
      al_truthy(xa_be_a64_ir_has_op_p(rw32, al_sym("ldur-w")))) &&
    al_truthy(xa_be_a64_ir_has_op_p(rw32, al_sym("dmb-osh"))) &&
    al_truthy(xa_be_a64_ir_has_op_p(rw32, al_sym("dmb-oshld"))) &&
    (!(al_truthy(xa_be_a64_ir_has_op_p(rw32, al_sym("dmb-ish"))))) &&
    (!(al_truthy(xa_be_a64_ir_has_op_p(rw32, al_sym("dmb-ishld"))))) &&
    (!(al_truthy(xa_be_a64_ir_has_op_p(rw32, al_sym("dsb-sy"))))) &&
    al_truthy(xa_be_a64_ir_has_op_p(rw32_f, al_sym("dmb-osh"))) &&
    al_truthy(xa_be_a64_ir_has_op_p(rw32_f, al_sym("dmb-oshld"))) &&
    (!(al_truthy(xa_be_a64_ir_has_op_p(rw32_f, al_sym("dmb-ish"))))) &&
    (!(al_truthy(xa_be_a64_ir_has_op_p(rw32_f, al_sym("dmb-ishld"))))) &&
    (!(al_truthy(xa_be_a64_ir_has_op_p(rw32_f, al_sym("dsb-sy"))))) &&
    al_truthy(xa_be_a64_ir_has_op_p(rw64, al_sym("dsb-sy"))) &&
    al_truthy(xa_be_a64_ir_has_op_p(rw64_f, al_sym("dsb-sy"))) &&
    (!(al_truthy(xa_be_a64_ir_has_op_p(rw64, al_sym("dmb-osh"))))) &&
    (!(al_truthy(xa_be_a64_ir_has_op_p(rw64, al_sym("dmb-oshld"))))) &&
    (!(al_truthy(xa_be_a64_ir_has_op_p(rw64, al_sym("dmb-ish"))))) &&
    (!(al_truthy(xa_be_a64_ir_has_op_p(rw64, al_sym("dmb-ishld"))))) &&
    (!(al_truthy(xa_be_a64_ir_has_op_p(rw64, al_sym("stp-off"))))) &&
    (xa_be_a64_st_nonfp_mem_cnt(rw64, true, int64_t{0}) == int64_t{2}) &&
    (xa_be_a64_st_nonfp_mem_cnt(rw64, nullptr, int64_t{0}) == int64_t{2}) &&
    (!(al_truthy(xa_be_a64_ir_has_op_p(pair64, al_sym("ldp-off"))))) &&
    (xa_be_a64_st_nonfp_mem_cnt(pair64, nullptr, int64_t{0}) == int64_t{2}) &&
    al_truthy(xa_be_a64_ir_has_op_p(leg, al_sym("dmb-ish"))) &&
    (!(al_truthy(xa_be_a64_ir_has_op_p(leg, al_sym("dmb-osh"))))) &&
    (!(al_truthy(xa_be_a64_ir_has_op_p(leg, al_sym("dmb-oshld"))))) &&
    (!(al_truthy(xa_be_a64_ir_has_op_p(leg, al_sym("dmb-ishld"))))) &&
    (!(al_truthy(xa_be_a64_ir_has_op_p(leg, al_sym("dsb-sy"))))) &&
    al_truthy(xa_be_a64_rcs_known_op_p(al_sym("dmb-oshld"))) &&
    al_truthy(xa_be_a64_rcs_known_op_p(al_sym("dmb-osh"))) &&
    al_is_null(xa_be_a64_chk_one_inst(sexp(al_sym("dmb-oshld")), int64_t{0}, nullptr)) &&
    al_is_null(xa_be_a64_chk_one_inst(sexp(al_sym("dmb-osh")), int64_t{0}, nullptr)) &&
    al_is_null(xa_be_a64_chk_one_inst(sexp(al_sym("dsb-sy")), int64_t{0}, nullptr)) &&
    (xa_be_a64_inst_word(sexp(al_sym("dmb-oshld")), int64_t{0}, nullptr) == int64_t{3573756351LL}) &&
    (xa_be_a64_inst_word(sexp(al_sym("dmb-osh")), int64_t{0}, nullptr) == int64_t{3573756863LL}) &&
    (xa_be_a64_inst_word(sexp(al_sym("dmb-ishld")), int64_t{0}, nullptr) == int64_t{3573758399LL}) &&
    (xa_be_a64_inst_word(sexp(al_sym("dmb-ish")), int64_t{0}, nullptr) == int64_t{3573758911LL}) &&
    (xa_be_a64_inst_word(sexp(al_sym("dsb-sy")), int64_t{0}, nullptr) == int64_t{3573759903LL})) {
    return true;
  } else {
    throw std::runtime_error(al_str("a64 selftest: MMIO volatile load/store and hardware I/O fence regression"));
  }
}

/// AIR-L fixture of one function `nm` whose cold block holds the call instruction text `call` (defining `r`), with
/// `x` and `y` live across it; `blk-attr` is the cold block's attribute text (`cold`, or `handler` for the negative).
[[nodiscard]] AlVal xa_be_a64_w13a_fn_src(auto nm, auto call, auto blk_attr) {
  return al_cat("(func ", al_cat(nm, al_cat(" ((x val) (y val) (n i64)) -> (val) (attrs (effects read write alloc move hp trap div)) ", al_cat("(block entry ((x val) (y val) (n i64)) (= (c b1) (l.eq n (i 0))) (br c slow fast)) ", al_cat("(block slow () (attrs ", al_cat(blk_attr, al_cat(") ", al_cat(call, al_cat(" (jump j r)) ", al_cat("(block fast () (jump j y)) ", "(block j ((p val)) (= (lp i64) (l.val.bits p)) (= (s i64) (l.add lp n)) (= (q val) (l.fix.word s)) (ret x)))"))))))))));
}

/// Parsed AIR-L function of xa-be-a64-w13a-fn-src.
[[nodiscard]] AlVal xa_be_a64_w13a_fn(auto nm, auto call, auto blk_attr) {
  return al_tail(xa_air_parse_func(al_head(xa_std_parse_lisp(xa_be_a64_w13a_fn_src(nm, call, blk_attr)))));
}

/// MIR flags of the first instruction named `op` across the MIR blocks `blks` from block `i`, or -1.
[[nodiscard]] AlVal xa_be_a64_w13a_op_flags(auto blks, auto i, auto op) {
  if (i >= al_len(blks)) {
    return int64_t{-1};
  } else {
    const auto r = xa_be_a64_w13a_op_flags_insts(al_at_c<4>(al_vec_ref(blks, i)), int64_t{0}, op);
    if (r >= int64_t{0}) {
      return r;
    } else {
      return xa_be_a64_w13a_op_flags(blks, al_fx_add(i, int64_t{1}), op);
    }
  }
}

/// MIR flags of the first instruction named `op` in minsts from `j`, or -1.
[[nodiscard]] AlVal xa_be_a64_w13a_op_flags_insts(auto ms, auto j, auto op) {
  if (j >= al_len(ms)) {
    return int64_t{-1};
  } else if (al_equal(al_at_c<0>(al_vec_ref(ms, j)), op)) {
    return al_at_c<4>(al_vec_ref(ms, j));
  } else {
    return xa_be_a64_w13a_op_flags_insts(ms, al_fx_add(j, int64_t{1}), op);
  }
}

/// MIR flags of the call `op` of fixture function `f` built with NHR callee map `nhr-m`.
[[nodiscard]] AlVal xa_be_a64_w13a_call_flags(auto f, auto op, auto nhr_m) {
  const auto mir = xa_be_a64_build_mir_with_scan_nhr(f, xa_air_ra_target_a64(), AlMap{}, nhr_m);
  return xa_be_a64_w13a_op_flags(al_at_c<3>(al_nth(int64_t{0}, mir)), int64_t{0}, op);
}

/// True when the call `op` of `f` is (`want-p`) or is not a MIR cold safepoint (flag 256).
[[nodiscard]] AlVal xa_be_a64_w13a_csp_is_p(auto f, auto op, auto nhr_m, auto want_p) {
  const auto fl = xa_be_a64_w13a_call_flags(f, op, nhr_m);
  return al_and(
    (fl >= int64_t{0}),
    [&]() -> AlVal {
      return (al_truthy(want_p) ? ((fl & int64_t{259}) == int64_t{259}) : ((fl & int64_t{256}) == int64_t{0}));
    }
  );
}

/// MIR conversion checks: a safepoint `call.rt` / `call` in a cold block becomes a cold safepoint; a `nogc` runtime
/// call, a `call.clo`, an NHR-demoted call, a hot-block call and any call of a function with a handler block stay
/// ordinary. Returns nil or the first failing label.
[[nodiscard]] AlVal xa_be_a64_w13a_mir_checks() {
  const auto rt = xa_be_a64_w13a_fn("f_rt", "(= (r val) (call.rt (sym rt_add2) x y))", "cold");
  const auto ng = xa_be_a64_w13a_fn("f_ng", "(= (r val) (call.rt (sym rt_b_ge) x y))", "cold");
  const auto cl = xa_be_a64_w13a_fn("f_cl", "(= (r val) (call.clo y x))", "cold");
  const auto us = xa_be_a64_w13a_fn("f_us", "(= (r val) (call (sym g) x y))", "cold");
  const auto hd = xa_be_a64_w13a_fn("f_hd", "(= (r val) (call.rt (sym rt_add2) x y))", "handler");
  const auto ht = xa_be_a64_w13a_fn("f_ht", "(= (r val) (call.rt (sym rt_add2) x y))", "loop-header");
  if (!(al_truthy(xa_be_a64_w13a_csp_is_p(rt, "call.rt", nullptr, true)))) {
    return "cold call.rt is not a cold safepoint";
  } else if (!(al_truthy(xa_be_a64_w13a_csp_is_p(us, "call", nullptr, true)))) {
    return "cold call is not a cold safepoint";
  } else if (!(al_truthy(xa_be_a64_w13a_csp_is_p(ng, "call.rt", nullptr, nullptr)))) {
    return "nogc call.rt became a cold safepoint";
  } else if (!(al_truthy(xa_be_a64_w13a_csp_is_p(cl, "call.clo", nullptr, nullptr)))) {
    return "call.clo became a cold safepoint";
  } else if (!(al_truthy(xa_be_a64_w13a_csp_is_p(us, "call", al_put(AlMap{}, "g", true), nullptr)))) {
    return "NHR-demoted call became a cold safepoint";
  } else if (al_truthy(xa_be_a64_cold_csp_ok_p(hd))) {
    return "handler function admitted cold safepoints";
  } else if (!(al_truthy(xa_be_a64_w13a_csp_is_p(ht, "call.rt", nullptr, nullptr)))) {
    return "hot-block call became a cold safepoint";
  } else if (!(al_truthy(xa_air_ra_tgt_cold_calls_p(xa_air_ra_target_a64())) &&
    al_truthy(xa_air_ra_tgt_cold_calls_p(xa_air_ra_target_x64())) &&
    (!al_truthy(xa_air_ra_tgt_cold_calls_p(xa_air_ra_target_x64_nhr()))))) {
    return "loop-exit cold-call target predicate";
  } else {
    return nullptr;
  }
}

/// Instruction list of the compiled fixture function `f` (checked; `fast-p` selects the O(N) allocator), or nil on a
/// compile error.
[[nodiscard]] AlVal xa_be_a64_w13a_compile(auto f, auto fast_p) {
  const auto r = xa_be_a64_compile_fn_with_tgt(
    f,
    AlMap{},
    AlMap{},
    xa_cmod_new(),
    fast_p,
    true,
    xa_air_ra_target_a64()
  );
  if (al_truthy(xa_air_err_p(r))) {
    return nullptr;
  } else {
    return al_nth(int64_t{0}, al_tail(r));
  }
}

/// Emission and evidence checks on the compiled `f_rt` fixture: the cold block saves every value live across the call,
/// reloads it after the result capture and scrubs its GC slot, and the `csp-v1` evidence records the frame, every call
/// and the site. Returns nil or the first failing label.
[[nodiscard]] AlVal xa_be_a64_w13a_emit_checks() {
  const auto f_rt = xa_be_a64_w13a_fn("f_rt", "(= (r val) (call.rt (sym rt_add2) x y))", "cold");
  const auto ir = xa_be_a64_w13a_compile(f_rt, nullptr);
  const auto ir_fast = xa_be_a64_w13a_compile(f_rt, true);
  const auto v = al_if(al_is_null(ir), [&]() { return std::vector<AlVal>{}; }, [&]() { return xa_air_list_to_vec(ir); });
  const auto ev = al_if(al_is_null(ir), [&]() { return ""; }, [&]() { return xa_be_a64_csp_ev_text(v); });
  const auto pr = xa_std_parse_lisp(ev);
  if (al_is_null(ir)) {
    return "f_rt fixture failed to compile";
  } else if (al_is_null(ir_fast)) {
    return "f_rt fixture failed to compile (and pass the post-RA check) with the O(N) allocator";
  } else if (al_string_find(ev, "(site ", int64_t{0}) < int64_t{0}) {
    return al_cat("no site record in the evidence: ", ev);
  } else if (al_string_find(ev, "(call \"rt_add2\") 1)", int64_t{0}) < int64_t{0}) {
    return al_cat("rt_add2 call record missing: ", ev);
  } else if (!(al_is_pair(pr) && (xa_list_len(al_head(pr)) >= int64_t{7}))) {
    return al_cat("evidence does not parse: ", ev);
  } else if (al_string_find(xa_be_a64_mir_dump_ev(nullptr, ir), " (ev 1 (csp-v1 ", int64_t{0}) < int64_t{0}) {
    return "dump evidence element shape";
  } else if (!(al_equal(xa_be_a64_mir_dump_root(), "xa-air-a64-mir-dump-v2"))) {
    return "dump root is not -v2";
  } else if (al_string_find(xa_be_a64_mir_dump_head("a64-alien-s", nullptr, nullptr), "(xa-air-a64-mir-dump-v2 \"a64-alien-s\" nil nil", int64_t{0}) < int64_t{0}) {
    return "Typed Alien-S dump head";
  } else if (al_truthy(xa_be_a64_csp_mode_ok_p(xa_cmod_new(), true, nullptr))) {
    return "fast-RA / sandbox compile admitted cold safepoints";
  } else if (al_truthy(xa_be_a64_csp_mode_ok_p(
    xa_cmod_new(),
    nullptr,
    xa_sb_put(
      "__acr_b_self",
      al_list("rt_acr_self", "rt_acr_clo_self", int64_t{0}),
      AlMap{}
    )
  ))) {
    return "ACR compile admitted cold safepoints";
  } else if (!(al_truthy(xa_be_a64_csp_mode_ok_p(xa_cmod_new(), nullptr, nullptr)))) {
    return "stock compile refused cold safepoints";
  } else {
    return nullptr;
  }
}

/// Evidence fixture: a counted frame (N = 3), a saved x1 around `bl rt_add2` with reload and scrub, and a noreturn trap.
[[nodiscard]] AlVal xa_be_a64_w13a_ev_fixture() {
  return al_list(
    sexp(al_sym("lbl"), "f"),
    sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
    sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
    sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
    sexp(al_sym("movz"), int64_t{16}, int64_t{3}, int64_t{0}),
    sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
    sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
    sexp(al_sym("stp-off"), int64_t{16}, int64_t{16}, int64_t{29}, int64_t{-4}),
    sexp(al_sym("cbz"), int64_t{0}, int64_t{9}),
    sexp(al_sym("stur-x"), int64_t{1}, int64_t{29}, int64_t{-32}),
    sexp(al_sym("mov-rr"), int64_t{0}, int64_t{19}),
    sexp(al_sym("bl"), "rt_add2"),
    sexp(al_sym("mov-rr"), int64_t{2}, int64_t{0}),
    sexp(al_sym("ldur-x"), int64_t{1}, int64_t{29}, int64_t{-32}),
    sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
    sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-32}),
    sexp(al_sym("mov-rr"), int64_t{0}, int64_t{1}),
    sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
    sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
    sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
    sexp(al_sym("ret")),
    sexp(al_sym("lbl"), int64_t{9}),
    sexp(al_sym("bl"), "rt_err_type"),
    sexp(al_sym("brk"), int64_t{0})
  );
}

/// Producer checks on the hand fixture: frame `(N . PEND)`, call origins and the recognized `val` site.
[[nodiscard]] AlVal xa_be_a64_w13a_ev_checks() {
  const auto v = xa_air_list_to_vec(xa_be_a64_w13a_ev_fixture());
  const auto ev = xa_be_a64_csp_ev_text(v);
  const auto want = al_cat("(csp-v1 3 7 (imap) (def) (use) (calls (11 (call \"rt_add2\") 1) (22 (rt trap) 0))", " (site 11 (plan (\"x1\" val -32))))");
  if (al_equal(ev, want)) {
    return nullptr;
  } else {
    return al_cat("fixture evidence ", ev, " != ", want);
  }
}

/// W13-A selftest: MIR conversion, emission, producer evidence and the AArch64 RA cold-safepoint group; t on success,
/// else an error naming the first failing check.
[[nodiscard]] AlVal xa_be_a64_w13a_csp_selftest() {
  const auto e1 = xa_be_a64_w13a_mir_checks();
  if (!al_is_null(e1)) {
    throw std::runtime_error(al_str(al_cat("w13a csp selftest (MIR): ", e1)));
  } else {
    const auto e2 = xa_be_a64_w13a_emit_checks();
    if (!al_is_null(e2)) {
      throw std::runtime_error(al_str(al_cat("w13a csp selftest (emit): ", e2)));
    } else {
      const auto e3 = xa_be_a64_w13a_ev_checks();
      if (!al_is_null(e3)) {
        throw std::runtime_error(al_str(al_cat("w13a csp selftest (evidence): ", e3)));
      } else {
        return true;
      }
    }
  }
}

/// Minimal dual-width `lv-avx2` AIR-L module (`f64` add map) for `xa-be-a64-w256-selftest`.
// local
[[nodiscard]] AlVal xa_be_a64_w256_selftest_src() {
  return al_cat("(air-module a64_w256\n", "  (func w256_add ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64)) -> (val)\n", "    (attrs (effects read write div sync) loop-opt)\n", "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64))\n", "      (= (l4 i64) (l.sub n (i 4)))\n      (= (l2 i64) (l.sub n (i 2)))\n      (jump sel))\n", "    (block sel () (attrs lv-avx2)\n      (= (hx b1) (l.cpu.has (sym avx2-fma)))\n      (br hx (h4 (i 0)) (h2 (i 0))))\n", "    (block h4 ((i4 i64)) (attrs loop-header)\n      (= (c4 b1) (l.le i4 l4))\n      (br c4 b4 vz))\n", "    (block b4 ()\n      (= (s4 i64) (l.shl i4 (i 3)))\n      (= (o4 i64) (l.add s4 (i 11)))\n", "      (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4))\n      (= (vb (vec f64 4)) (v.load (type (vec f64 4)) b o4))\n", "      (= (vr (vec f64 4)) (v.add va vb))\n      (v.store (type (vec f64 4)) d o4 vr)\n", "      (= (n4 i64) (l.add i4 (i 4)))\n      (jump h4 n4))\n", "    (block vz ()\n      (v.zeroupper)\n      (jump done i4))\n", "    (block h2 ((i2 i64)) (attrs loop-header)\n      (= (c2 b1) (l.le i2 l2))\n      (br c2 b2 (done i2)))\n", "    (block b2 ()\n      (= (s2 i64) (l.shl i2 (i 3)))\n      (= (o2 i64) (l.add s2 (i 11)))\n", "      (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2))\n      (= (vb2 (vec f64 2)) (v.load (type (vec f64 2)) b o2))\n", "      (= (vr2 (vec f64 2)) (v.add va2 vb2))\n      (v.store (type (vec f64 2)) d o2 vr2)\n", "      (= (n2 i64) (l.add i2 (i 2)))\n      (jump h2 n2))\n", "    (block done ((ix i64))\n      (ret d))))\n");
}

/// Mismatched-exit `lv-avx2` fixture (vz exits to `done`, h2 exits to `done2`): must fail closed to 128-bit strip.
// local
[[nodiscard]] AlVal xa_be_a64_w256_bad_exit_src() {
  return al_cat("(air-module a64_w256_bad\n", "  (func w256_bad ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64)) -> (val)\n", "    (attrs (effects read write div sync) loop-opt)\n", "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64))\n", "      (= (l4 i64) (l.sub n (i 4)))\n      (= (l2 i64) (l.sub n (i 2)))\n      (jump sel))\n", "    (block sel () (attrs lv-avx2)\n      (= (hx b1) (l.cpu.has (sym avx2-fma)))\n      (br hx (h4 (i 0)) (h2 (i 0))))\n", "    (block h4 ((i4 i64)) (attrs loop-header)\n      (= (c4 b1) (l.le i4 l4))\n      (br c4 b4 vz))\n", "    (block b4 ()\n      (= (s4 i64) (l.shl i4 (i 3)))\n      (= (o4 i64) (l.add s4 (i 11)))\n", "      (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4))\n", "      (v.store (type (vec f64 4)) d o4 va)\n      (= (n4 i64) (l.add i4 (i 4)))\n      (jump h4 n4))\n", "    (block vz ()\n      (v.zeroupper)\n      (jump done i4))\n", "    (block h2 ((i2 i64)) (attrs loop-header)\n      (= (c2 b1) (l.le i2 l2))\n      (br c2 b2 (done2 i2)))\n", "    (block b2 ()\n      (= (s2 i64) (l.shl i2 (i 3)))\n      (= (o2 i64) (l.add s2 (i 11)))\n", "      (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2))\n", "      (v.store (type (vec f64 2)) d o2 va2)\n      (= (n2 i64) (l.add i2 (i 2)))\n      (jump h2 n2))\n", "    (block done ((ix i64))\n      (ret d))\n", "    (block done2 ((iy i64))\n      (ret a))))\n");
}

/// Preheader-chained `lv-avx2` fixture with intra-header `(len-of d2)` param fact and `v.div` f32 fixture.
// local
[[nodiscard]] AlVal xa_be_a64_w256_lenof_src() {
  return al_cat("(air-module a64_w256_lf\n", "  (func w256_lf ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64)) -> (val)\n", "    (attrs (effects read write div sync) loop-opt)\n", "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64))\n", "      (= (l4 i64) (l.sub n (i 4))) (= (l2 i64) (l.sub n (i 2))) (jump sel))\n", "    (block sel () (attrs lv-avx2) (= (hx b1) (l.cpu.has (sym avx2-fma))) (br hx p4 p2))\n", "    (block p4 () (jump (h4 (i 0) d)))\n", "    (block h4 ((i4 i64 ((len-of d4))) (d4 val ((kind f64-vec)))) (attrs loop-header) (= (c4 b1) (l.le i4 l4)) (br c4 b4 vz))\n", "    (block b4 () (= (s4 i64) (l.shl i4 (i 3))) (= (o4 i64) (l.add s4 (i 11))) (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4)) (v.store (type (vec f64 4)) d4 o4 va) (= (n4 i64) (l.add i4 (i 4))) (jump (h4 n4 d4)))\n", "    (block vz () (v.zeroupper) (jump (done i4)))\n", "    (block p2 () (jump (h2 (i 0) d)))\n", "    (block h2 ((i2 i64 ((len-of d2))) (d2 val ((kind f64-vec)))) (attrs loop-header) (= (c2 b1) (l.le i2 l2)) (br c2 b2 (done i2)))\n", "    (block b2 () (= (s2 i64) (l.shl i2 (i 3))) (= (o2 i64) (l.add s2 (i 11))) (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2)) (v.store (type (vec f64 2)) d2 o2 va2) (= (n2 i64) (l.add i2 (i 2))) (jump (h2 n2 d2)))\n", "    (block done ((ix i64)) (ret d)))\n", "  (func f32_vdiv ((d val ((kind f32-vec))) (a val ((kind f32-vec))) (b val ((kind f32-vec)))) -> (val)\n", "    (attrs (effects read write) loop-opt)\n", "    (block entry ((d val ((kind f32-vec))) (a val ((kind f32-vec))) (b val ((kind f32-vec))))\n", "      (= (va (vec f32 4)) (v.load (type (vec f32 4)) a (i 11))) (= (vb (vec f32 4)) (v.load (type (vec f32 4)) b (i 11)))\n", "      (= (vr (vec f32 4)) (v.div va vb)) (v.store (type (vec f32 4)) d (i 11) vr) (ret d))))\n");
}

/// Self-test for AArch64 dual-128-bit NEON legalization (`xa-be-a64-neon-w256-fn`), `f32` quieting, and `ldp`/`stp q`.
[[nodiscard]] AlVal xa_be_a64_w256_selftest() {
  const auto fwd = xa_be_a64_peep_pair_ldst_ex(
    sexp(
      sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{16}),
      sexp(al_sym("ldr-rq"), int64_t{0}, int64_t{20}, int64_t{1}, int64_t{0}),
      sexp(al_sym("ldr-rq"), int64_t{1}, int64_t{20}, int64_t{2}, int64_t{0})
    ),
    nullptr,
    nullptr
  );
  const auto rev = xa_be_a64_peep_pair_ldst_ex(
    sexp(
      sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{16}),
      sexp(al_sym("ldr-rq"), int64_t{0}, int64_t{20}, int64_t{2}, int64_t{0}),
      sexp(al_sym("ldr-rq"), int64_t{1}, int64_t{20}, int64_t{1}, int64_t{0})
    ),
    nullptr,
    nullptr
  );
  const auto dup_ld = xa_be_a64_peep_pair_ldst_ex(
    sexp(
      sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{16}),
      sexp(al_sym("ldr-rq"), int64_t{0}, int64_t{20}, int64_t{1}, int64_t{0}),
      sexp(al_sym("ldr-rq"), int64_t{0}, int64_t{20}, int64_t{2}, int64_t{0})
    ),
    nullptr,
    nullptr
  );
  const auto dup_st = xa_be_a64_peep_pair_ldst_ex(
    sexp(
      sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{16}),
      sexp(al_sym("str-rq"), int64_t{0}, int64_t{19}, int64_t{1}, int64_t{0}),
      sexp(al_sym("str-rq"), int64_t{0}, int64_t{19}, int64_t{2}, int64_t{0})
    ),
    nullptr,
    nullptr
  );
  const auto clob = xa_be_a64_peep_pair_ldst_ex(
    sexp(
      sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{16}),
      sexp(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{8}),
      sexp(al_sym("ldr-rq"), int64_t{0}, int64_t{20}, int64_t{1}, int64_t{0}),
      sexp(al_sym("ldr-rq"), int64_t{1}, int64_t{20}, int64_t{2}, int64_t{0})
    ),
    nullptr,
    nullptr
  );
  const auto clob_ldp = xa_be_a64_peep_pair_ldst_ex(
    sexp(
      sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{16}),
      sexp(al_sym("ldp-post"), int64_t{5}, int64_t{6}, int64_t{1}, int64_t{16}),
      sexp(al_sym("ldr-rq"), int64_t{0}, int64_t{20}, int64_t{1}, int64_t{0}),
      sexp(al_sym("ldr-rq"), int64_t{1}, int64_t{20}, int64_t{2}, int64_t{0})
    ),
    nullptr,
    nullptr
  );
  const auto clob_stp = xa_be_a64_peep_pair_ldst_ex(
    sexp(
      sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{16}),
      sexp(al_sym("stp-pre"), int64_t{5}, int64_t{6}, int64_t{1}, int64_t{-16}),
      sexp(al_sym("ldr-rq"), int64_t{0}, int64_t{20}, int64_t{1}, int64_t{0}),
      sexp(al_sym("ldr-rq"), int64_t{1}, int64_t{20}, int64_t{2}, int64_t{0})
    ),
    nullptr,
    nullptr
  );
  const auto vol = xa_be_a64_peep_pair_ldst_ex(
    sexp(
      sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{16}),
      sexp(al_sym("ldr-rq"), int64_t{0}, int64_t{20}, int64_t{1}, int64_t{0}),
      sexp(al_sym("ldr-rq"), int64_t{1}, int64_t{20}, int64_t{2}, int64_t{0})
    ),
    nullptr,
    true
  );
  const auto live16 = xa_be_a64_peep_pair_ldst_ex(
    sexp(
      sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{16}),
      sexp(al_sym("movz"), int64_t{16}, int64_t{42}, int64_t{0}),
      sexp(al_sym("ldr-rq"), int64_t{0}, int64_t{20}, int64_t{1}, int64_t{0}),
      sexp(al_sym("ldr-rq"), int64_t{1}, int64_t{20}, int64_t{2}, int64_t{0}),
      sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{16}),
      sexp(al_sym("ret"))
    ),
    nullptr,
    nullptr
  );
  const auto live16_br = xa_be_a64_peep_pair_ldst_ex(
    sexp(
      sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{16}),
      sexp(al_sym("movz"), int64_t{16}, int64_t{42}, int64_t{0}),
      sexp(al_sym("ldr-rq"), int64_t{0}, int64_t{20}, int64_t{1}, int64_t{0}),
      sexp(al_sym("ldr-rq"), int64_t{1}, int64_t{20}, int64_t{2}, int64_t{0}),
      sexp(al_sym("b"), ".Luse16"),
      sexp(al_sym("lbl"), ".Luse16"),
      sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{16}),
      sexp(al_sym("ret"))
    ),
    nullptr,
    nullptr
  );
  const auto dead16_ok = xa_be_a64_peep_pair_ldst_ex(
    sexp(
      sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{16}),
      sexp(al_sym("movz"), int64_t{16}, int64_t{42}, int64_t{0}),
      sexp(al_sym("ldr-rq"), int64_t{0}, int64_t{20}, int64_t{1}, int64_t{0}),
      sexp(al_sym("ldr-rq"), int64_t{1}, int64_t{20}, int64_t{2}, int64_t{0}),
      sexp(al_sym("movz"), int64_t{16}, int64_t{99}, int64_t{0}),
      sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{16}),
      sexp(al_sym("ret"))
    ),
    nullptr,
    nullptr
  );
  const auto pr = xa_air_parse_str(xa_be_a64_w256_selftest_src());
  const auto fn0 = al_if(al_truthy(al_head(pr)), [&]() { return al_head(xa_air_mod_funcs(al_tail(pr))); }, [&]() { return nullptr; });
  const auto fn1 = al_if(al_is_null(fn0), [&]() { return nullptr; }, [&]() { return xa_be_a64_neon_w256_fn(fn0); });
  const auto bpr = xa_air_parse_str(xa_be_a64_w256_bad_exit_src());
  const auto bfn0 = al_if(al_truthy(al_head(bpr)), [&]() { return al_head(xa_air_mod_funcs(al_tail(bpr))); }, [&]() { return nullptr; });
  const auto bfn1 = al_if(al_is_null(bfn0), [&]() { return nullptr; }, [&]() { return xa_be_a64_neon_w256_fn(bfn0); });
  const auto b_strip = al_if(al_is_null(bfn1), [&]() { return nullptr; }, [&]() { return al_equal(xa_air_blk_name(al_at_c<1>(xa_air_fn_blocks(bfn1))), "sel"); });
  const auto b_no_h4 = al_if(al_is_null(bfn1), [&]() { return nullptr; }, [&]() { return al_is_null(al_get(xa_air_fn_blkidx(bfn1), "h4")); });
  const auto lpr = xa_air_parse_str(xa_be_a64_w256_lenof_src());
  const auto lf0 = al_if(al_truthy(al_head(lpr)), [&]() { return al_nth(int64_t{0}, xa_air_mod_funcs(al_tail(lpr))); }, [&]() { return nullptr; });
  const auto lf1 = al_if(al_is_null(lf0), [&]() { return nullptr; }, [&]() { return xa_be_a64_neon_w256_fn(lf0); });
  const auto lp2 = [&]() -> AlVal {
    if (al_is_null(lf1)) {
      return nullptr;
    } else {
      const auto pi = al_get(xa_air_fn_blkidx(lf1), "p2");
      if (al_is_int(pi)) {
        return al_vec_ref(xa_air_fn_blocks(lf1), pi);
      } else {
        return nullptr;
      }
    }
  }();
  const auto lf_ok = ((!al_is_null(lp2)) &&
    al_equal(xa_air_v_param_facts(al_head(xa_air_blk_params(lp2))), al_list(al_list("len-of", xa_air_v_param_name(al_nth(int64_t{1}, xa_air_blk_params(lp2)))))));
  const auto dv0 = al_if(al_truthy(al_head(lpr)), [&]() { return al_nth(int64_t{1}, xa_air_mod_funcs(al_tail(lpr))); }, [&]() { return nullptr; });
  const auto dv1 = al_if(al_is_null(dv0), [&]() { return nullptr; }, [&]() { return xa_be_a64_neon_f32_quiet_fn(dv0); });
  const auto dv_ok = ((!al_is_null(dv1)) &&
    (al_len(xa_air_blk_insts(al_at_c<0>(xa_air_fn_blocks(dv1)))) > al_len(xa_air_blk_insts(al_at_c<0>(xa_air_fn_blocks(dv0))))));
  const auto cr = al_if(al_is_null(fn0), [&]() { return xa_air_err("parse"); }, [&]() { return xa_be_a64_compile_mod_opts(al_tail(pr), AlMap{}, xa_cmod_new(), nullptr, true); });
  const auto ir = al_if(al_truthy(xa_air_err_p(cr)), [&]() { return nullptr; }, [&]() { return al_head(al_nth(int64_t{0}, al_tail(cr))); });
  const auto ok = al_and(
    al_equal(fwd, sexp(
      sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{16}),
      sexp(al_sym("add-r"), int64_t{16}, int64_t{20}, int64_t{1}),
      sexp(al_sym("ldp-q-off"), int64_t{0}, int64_t{1}, int64_t{16}, int64_t{0})
    )),
    [&]() -> AlVal {
      return al_and(
        al_equal(rev, sexp(
          sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{16}),
          sexp(al_sym("add-r"), int64_t{16}, int64_t{20}, int64_t{1}),
          sexp(al_sym("ldp-q-off"), int64_t{1}, int64_t{0}, int64_t{16}, int64_t{0})
        )),
        [&]() -> AlVal {
          return al_and(
            al_equal(dup_ld, sexp(
              sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{16}),
              sexp(al_sym("ldr-rq"), int64_t{0}, int64_t{20}, int64_t{1}, int64_t{0}),
              sexp(al_sym("ldr-rq"), int64_t{0}, int64_t{20}, int64_t{2}, int64_t{0})
            )),
            [&]() -> AlVal {
              return al_and(
                al_equal(dup_st, sexp(
                  sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{16}),
                  sexp(al_sym("add-r"), int64_t{16}, int64_t{19}, int64_t{1}),
                  sexp(al_sym("stp-q-off"), int64_t{0}, int64_t{0}, int64_t{16}, int64_t{0})
                )),
                [&]() -> AlVal {
                  return al_and(
                    al_equal(clob, sexp(
                      sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{16}),
                      sexp(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{8}),
                      sexp(al_sym("ldr-rq"), int64_t{0}, int64_t{20}, int64_t{1}, int64_t{0}),
                      sexp(al_sym("ldr-rq"), int64_t{1}, int64_t{20}, int64_t{2}, int64_t{0})
                    )),
                    [&]() -> AlVal {
                      return al_and(
                        al_equal(clob_ldp, sexp(
                          sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{16}),
                          sexp(al_sym("ldp-post"), int64_t{5}, int64_t{6}, int64_t{1}, int64_t{16}),
                          sexp(al_sym("ldr-rq"), int64_t{0}, int64_t{20}, int64_t{1}, int64_t{0}),
                          sexp(al_sym("ldr-rq"), int64_t{1}, int64_t{20}, int64_t{2}, int64_t{0})
                        )),
                        [&]() -> AlVal {
                          return al_and(
                            al_equal(clob_stp, sexp(
                              sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{16}),
                              sexp(al_sym("stp-pre"), int64_t{5}, int64_t{6}, int64_t{1}, int64_t{-16}),
                              sexp(al_sym("ldr-rq"), int64_t{0}, int64_t{20}, int64_t{1}, int64_t{0}),
                              sexp(al_sym("ldr-rq"), int64_t{1}, int64_t{20}, int64_t{2}, int64_t{0})
                            )),
                            [&]() -> AlVal {
                              return al_and(
                                al_equal(vol, sexp(
                                  sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{16}),
                                  sexp(al_sym("ldr-rq"), int64_t{0}, int64_t{20}, int64_t{1}, int64_t{0}),
                                  sexp(al_sym("ldr-rq"), int64_t{1}, int64_t{20}, int64_t{2}, int64_t{0})
                                )),
                                [&]() -> AlVal {
                                  return al_and(
                                    al_equal(live16, sexp(
                                      sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{16}),
                                      sexp(al_sym("movz"), int64_t{16}, int64_t{42}, int64_t{0}),
                                      sexp(al_sym("ldr-rq"), int64_t{0}, int64_t{20}, int64_t{1}, int64_t{0}),
                                      sexp(al_sym("ldr-rq"), int64_t{1}, int64_t{20}, int64_t{2}, int64_t{0}),
                                      sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{16}),
                                      sexp(al_sym("ret"))
                                    )),
                                    [&]() -> AlVal {
                                      return al_and(
                                        al_equal(live16_br, sexp(
                                          sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{16}),
                                          sexp(al_sym("movz"), int64_t{16}, int64_t{42}, int64_t{0}),
                                          sexp(al_sym("ldr-rq"), int64_t{0}, int64_t{20}, int64_t{1}, int64_t{0}),
                                          sexp(al_sym("ldr-rq"), int64_t{1}, int64_t{20}, int64_t{2}, int64_t{0}),
                                          sexp(al_sym("b"), ".Luse16"),
                                          sexp(al_sym("lbl"), ".Luse16"),
                                          sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{16}),
                                          sexp(al_sym("ret"))
                                        )),
                                        [&]() -> AlVal {
                                          return al_and(
                                            al_equal(dead16_ok, sexp(
                                              sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{16}),
                                              sexp(al_sym("movz"), int64_t{16}, int64_t{42}, int64_t{0}),
                                              sexp(al_sym("add-r"), int64_t{16}, int64_t{20}, int64_t{1}),
                                              sexp(al_sym("ldp-q-off"), int64_t{0}, int64_t{1}, int64_t{16}, int64_t{0}),
                                              sexp(al_sym("movz"), int64_t{16}, int64_t{99}, int64_t{0}),
                                              sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{16}),
                                              sexp(al_sym("ret"))
                                            )),
                                            [&]() -> AlVal {
                                              return al_and(
                                                (!al_is_null(fn1)),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    (!al_truthy(xa_air_opt_lv_avx2_p(fn1))),
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        (!al_is_null(bfn1)),
                                                        [&]() -> AlVal {
                                                          return al_and(
                                                            (!al_truthy(xa_air_opt_lv_avx2_p(bfn1))),
                                                            [&]() -> AlVal {
                                                              return al_and(
                                                                b_strip,
                                                                [&]() -> AlVal {
                                                                  return al_and(
                                                                    b_no_h4,
                                                                    [&]() -> AlVal {
                                                                      return al_and(
                                                                        lf_ok,
                                                                        [&]() -> AlVal {
                                                                          return al_and(
                                                                            dv_ok,
                                                                            [&]() -> AlVal {
                                                                              return al_and(
                                                                                (!al_is_null(ir)),
                                                                                [&]() -> AlVal {
                                                                                  return al_and(
                                                                                    xa_be_a64_ir_has_op_p(ir, al_sym("ldp-q-off")),
                                                                                    [&]() -> AlVal {
                                                                                      return al_and(
                                                                                        xa_be_a64_ir_has_op_p(ir, al_sym("stp-q-off")),
                                                                                        [&]() -> AlVal {
                                                                                          return xa_be_a64_ir_has_op_p(ir, al_sym("v-fadd"));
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
    return true;
  } else {
    throw std::runtime_error(al_str(al_cat("w256 selftest: ", al_format_sexp(al_list(
  al_sym("pr"),
  al_head(pr),
  al_sym("fn1"),
  (!al_is_null(fn1)),
  al_sym("avx2"),
  al_if(al_truthy(fn1), [&]() { return xa_air_opt_lv_avx2_p(fn1); }, [&]() { return al_sym("no"); }),
  al_sym("bpr"),
  al_head(bpr),
  al_sym("b-no-h4"),
  b_no_h4,
  al_sym("lf-ok"),
  lf_ok,
  al_sym("dv-ok"),
  dv_ok,
  al_sym("clob-ldp"),
  clob_ldp,
  al_sym("clob-stp"),
  clob_stp,
  al_sym("cr"),
  al_if(al_truthy(xa_air_err_p(cr)), [&]() { return cr; }, [&]() { return al_sym("ok"); }),
  al_sym("ldp"),
  al_if(al_truthy(ir), [&]() { return xa_be_a64_ir_has_op_p(ir, al_sym("ldp-q-off")); }, [&]() { return nullptr; }),
  al_sym("stp"),
  al_if(al_truthy(ir), [&]() { return xa_be_a64_ir_has_op_p(ir, al_sym("stp-q-off")); }, [&]() { return nullptr; }),
  al_sym("fadd"),
  al_if(al_truthy(ir), [&]() { return xa_be_a64_ir_has_op_p(ir, al_sym("v-fadd")); }, [&]() { return nullptr; })
)))));
  }
}

/// Self-test for branchless boolean/select compaction, tail-diamond hoisting, suffix-aware epilogue merging,
/// dual-imm/x17 store pairing, 1-bit compare merging, narrow-load mask unscaling, and multi-array idx11 sharing.
[[nodiscard]] AlVal xa_be_a64_scalar_dens_selftest() {
  const auto cset_orr = xa_be_a64_peep_post(
    sexp(
      sexp(al_sym("lbl"), "f1"),
      sexp(al_sym("cmp-i"), int64_t{0}, int64_t{1}),
      sexp(al_sym("cset"), int64_t{23}, "eq"),
      sexp(al_sym("adds-r"), int64_t{2}, int64_t{0}, int64_t{1}),
      sexp(al_sym("cset"), int64_t{9}, "vs"),
      sexp(al_sym("orr-r"), int64_t{23}, int64_t{23}, int64_t{9}),
      sexp(al_sym("mov-rr"), int64_t{0}, int64_t{23}),
      sexp(al_sym("ret"))
    )
  );
  const auto cset_and_neg = xa_be_a64_peep_post(
    sexp(
      sexp(al_sym("lbl"), "f2"),
      sexp(al_sym("cmp-i"), int64_t{0}, int64_t{1}),
      sexp(al_sym("cset"), int64_t{9}, "eq"),
      sexp(al_sym("and-r"), int64_t{1}, int64_t{1}, int64_t{9}),
      sexp(al_sym("mov-rr"), int64_t{0}, int64_t{1}),
      sexp(al_sym("ret"))
    )
  );
  const auto cset_tst = xa_be_a64_peep_post(
    sexp(
      sexp(al_sym("lbl"), "f3"),
      sexp(al_sym("cmp-i"), int64_t{0}, int64_t{1}),
      sexp(al_sym("cset"), int64_t{4}, "eq"),
      sexp(al_sym("cmp-i"), int64_t{2}, int64_t{3}),
      sexp(al_sym("cset"), int64_t{9}, "lt"),
      sexp(al_sym("tst-r"), int64_t{4}, int64_t{9}),
      sexp(al_sym("bcond"), "eq", int64_t{10}),
      sexp(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}),
      sexp(al_sym("ret")),
      sexp(al_sym("lbl"), int64_t{10}),
      sexp(al_sym("movz"), int64_t{0}, int64_t{2}, int64_t{0}),
      sexp(al_sym("ret"))
    )
  );
  const auto cset_sink = xa_be_a64_peep_post(
    sexp(
      sexp(al_sym("lbl"), "f4"),
      sexp(al_sym("cmp-r"), int64_t{2}, int64_t{3}),
      sexp(al_sym("cset"), int64_t{9}, "cc"),
      sexp(al_sym("ubfm"), int64_t{2}, int64_t{2}, int64_t{61}, int64_t{60}),
      sexp(al_sym("cbnz"), int64_t{9}, int64_t{10}),
      sexp(al_sym("bl"), "rt_prim_oob"),
      sexp(al_sym("brk"), int64_t{0}),
      sexp(al_sym("lbl"), int64_t{10}),
      sexp(al_sym("mov-rr"), int64_t{0}, int64_t{2}),
      sexp(al_sym("ret"))
    )
  );
  const auto cmp1b = xa_be_a64_peep_post(
    sexp(
      sexp(al_sym("lbl"), "f5"),
      sexp(al_sym("cmp-i"), int64_t{0}, int64_t{65}),
      sexp(al_sym("bcond"), "eq", int64_t{10}),
      sexp(al_sym("cmp-i"), int64_t{0}, int64_t{97}),
      sexp(al_sym("bcond"), "eq", int64_t{10}),
      sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
      sexp(al_sym("ret")),
      sexp(al_sym("lbl"), int64_t{10}),
      sexp(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}),
      sexp(al_sym("ret"))
    )
  );
  const auto cmp1b_neg = xa_be_a64_peep_post(
    sexp(
      sexp(al_sym("lbl"), "f6"),
      sexp(al_sym("cmp-i"), int64_t{0}, int64_t{65}),
      sexp(al_sym("bcond"), "eq", int64_t{10}),
      sexp(al_sym("cmp-i"), int64_t{0}, int64_t{68}),
      sexp(al_sym("bcond"), "eq", int64_t{10}),
      sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
      sexp(al_sym("ret")),
      sexp(al_sym("lbl"), int64_t{10}),
      sexp(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}),
      sexp(al_sym("ret"))
    )
  );
  const auto td = xa_be_a64_peep_post(
    sexp(
      sexp(al_sym("lbl"), "f7"),
      sexp(al_sym("cbz"), int64_t{0}, int64_t{10}),
      sexp(al_sym("mov-rr"), int64_t{1}, int64_t{2}),
      sexp(al_sym("b"), int64_t{11}),
      sexp(al_sym("lbl"), int64_t{10}),
      sexp(al_sym("neg-r"), int64_t{2}, int64_t{2}),
      sexp(al_sym("mov-rr"), int64_t{1}, int64_t{2}),
      sexp(al_sym("lbl"), int64_t{11}),
      sexp(al_sym("mov-rr"), int64_t{0}, int64_t{1}),
      sexp(al_sym("ret"))
    )
  );
  const auto epi_mix = xa_be_a64_peep_pair_ldst(
    sexp(
      sexp(al_sym("lbl"), "xfn_em"),
      sexp(al_sym("cbz"), int64_t{0}, int64_t{10}),
      sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
      sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
      sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
      sexp(al_sym("ret")),
      sexp(al_sym("lbl"), int64_t{10}),
      sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
      sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
      sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
      sexp(al_sym("ret"))
    ),
    nullptr
  );
  const auto st2_ok = xa_be_a64_peep_pair_ldst(
    sexp(
      sexp(al_sym("lbl"), "f8"),
      sexp(al_sym("movz"), int64_t{16}, int64_t{1}, int64_t{0}),
      sexp(al_sym("stur-x"), int64_t{16}, int64_t{0}, int64_t{0}),
      sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
      sexp(al_sym("stur-x"), int64_t{16}, int64_t{0}, int64_t{8}),
      sexp(al_sym("movz"), int64_t{17}, int64_t{0}, int64_t{0}),
      sexp(al_sym("ret"))
    ),
    nullptr
  );
  const auto st2_tc_neg = xa_be_a64_peep_pair_ldst(
    sexp(
      sexp(al_sym("lbl"), "f9"),
      sexp(al_sym("movz"), int64_t{16}, int64_t{1}, int64_t{0}),
      sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{216}),
      sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
      sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{224}),
      sexp(al_sym("movz"), int64_t{17}, int64_t{0}, int64_t{0}),
      sexp(al_sym("ret"))
    ),
    nullptr
  );
  const auto idx11 = xa_be_a64_peep_post(
    sexp(
      sexp(al_sym("lbl"), "f10"),
      sexp(al_sym("add-i"), int64_t{16}, int64_t{20}, int64_t{11}),
      sexp(al_sym("ldr-rd"), int64_t{0}, int64_t{16}, int64_t{0}, int64_t{0}),
      sexp(al_sym("add-i"), int64_t{16}, int64_t{21}, int64_t{11}),
      sexp(al_sym("ldr-rd"), int64_t{1}, int64_t{16}, int64_t{0}, int64_t{0}),
      sexp(al_sym("fadd-d"), int64_t{0}, int64_t{0}, int64_t{1}),
      sexp(al_sym("add-i"), int64_t{16}, int64_t{22}, int64_t{11}),
      sexp(al_sym("str-rd"), int64_t{0}, int64_t{16}, int64_t{0}, int64_t{0}),
      sexp(al_sym("movz"), int64_t{16}, int64_t{0}, int64_t{0}),
      sexp(al_sym("ret"))
    )
  );
  const auto unsc_bm = xa_be_a64_peep_post(
    sexp(
      sexp(al_sym("lbl"), "f11"),
      sexp(al_sym("ldr-rb"), int64_t{9}, int64_t{2}, int64_t{3}, int64_t{0}),
      sexp(al_sym("ubfm"), int64_t{9}, int64_t{9}, int64_t{61}, int64_t{60}),
      sexp(al_sym("and-bm"), int64_t{9}, int64_t{9}, int64_t{55}, int64_t{1}),
      sexp(al_sym("cmp-i"), int64_t{9}, int64_t{1024}),
      sexp(al_sym("bcond"), "ne", int64_t{10}),
      sexp(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}),
      sexp(al_sym("ret")),
      sexp(al_sym("lbl"), int64_t{10}),
      sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
      sexp(al_sym("ret"))
    )
  );
  const auto unsc_b63_neg = xa_be_a64_peep_post(
    sexp(
      sexp(al_sym("lbl"), "f11b"),
      sexp(al_sym("ldrsw-x"), int64_t{9}, int64_t{2}, int64_t{0}),
      sexp(al_sym("ubfm"), int64_t{9}, int64_t{9}, int64_t{61}, int64_t{60}),
      sexp(al_sym("tst-bm"), int64_t{9}, int64_t{1}, int64_t{0}),
      sexp(al_sym("bcond"), "mi", int64_t{10}),
      sexp(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}),
      sexp(al_sym("ret")),
      sexp(al_sym("lbl"), int64_t{10}),
      sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
      sexp(al_sym("ret"))
    )
  );
  const auto mul3 = xa_be_a64_peep_post(
    sexp(
      sexp(al_sym("lbl"), "f12"),
      sexp(al_sym("ubfm"), int64_t{9}, int64_t{0}, int64_t{62}, int64_t{61}),
      sexp(al_sym("sub-r"), int64_t{9}, int64_t{9}, int64_t{0}),
      sexp(al_sym("mov-rr"), int64_t{0}, int64_t{9}),
      sexp(al_sym("movz"), int64_t{9}, int64_t{0}, int64_t{0}),
      sexp(al_sym("ret"))
    )
  );
  const auto cs_id = xa_be_a64_peep_post(
    sexp(
      sexp(al_sym("lbl"), "f13"),
      sexp(al_sym("csel"), int64_t{0}, int64_t{2}, int64_t{2}, "eq"),
      sexp(al_sym("orr-r"), int64_t{0}, int64_t{0}, int64_t{0}),
      sexp(al_sym("ret"))
    )
  );
  const auto movk_neg = xa_be_a64_peep_post(
    sexp(
      sexp(al_sym("lbl"), "f14"),
      sexp(al_sym("movz"), int64_t{13}, int64_t{1}, int64_t{0}),
      sexp(al_sym("movk"), int64_t{13}, int64_t{1}, int64_t{1}),
      sexp(al_sym("cmp-i"), int64_t{1}, int64_t{2}),
      sexp(al_sym("cset"), int64_t{14}, "lt"),
      sexp(al_sym("and-r"), int64_t{9}, int64_t{13}, int64_t{14}),
      sexp(al_sym("mov-rr"), int64_t{0}, int64_t{9}),
      sexp(al_sym("ret"))
    )
  );
  const auto unk_neg = xa_be_a64_peep_post(
    sexp(
      sexp(al_sym("lbl"), "f15"),
      sexp(al_sym("movz"), int64_t{13}, int64_t{1}, int64_t{0}),
      sexp(al_sym("crc32cx"), int64_t{13}, int64_t{13}, int64_t{1}),
      sexp(al_sym("cmp-i"), int64_t{1}, int64_t{2}),
      sexp(al_sym("cset"), int64_t{14}, "lt"),
      sexp(al_sym("and-r"), int64_t{9}, int64_t{13}, int64_t{14}),
      sexp(al_sym("mov-rr"), int64_t{0}, int64_t{9}),
      sexp(al_sym("ret"))
    )
  );
  const auto msr_neg = xa_be_a64_peep_post(
    sexp(
      sexp(al_sym("lbl"), "f16"),
      sexp(al_sym("cmp-r"), int64_t{2}, int64_t{3}),
      sexp(al_sym("cset"), int64_t{9}, "cc"),
      sexp(al_sym("msr-sysreg"), int64_t{2}, int64_t{0}),
      sexp(al_sym("cbnz"), int64_t{9}, int64_t{10}),
      sexp(al_sym("bl"), "rt_prim_oob"),
      sexp(al_sym("brk"), int64_t{0}),
      sexp(al_sym("lbl"), int64_t{10}),
      sexp(al_sym("mov-rr"), int64_t{0}, int64_t{2}),
      sexp(al_sym("ret"))
    )
  );
  const auto x30_sink_neg = xa_be_a64_peep_post(
    sexp(
      sexp(al_sym("lbl"), "f17"),
      sexp(al_sym("and-bm"), int64_t{9}, int64_t{30}, int64_t{0}, int64_t{0}),
      sexp(al_sym("mov-rr"), int64_t{30}, int64_t{0}),
      sexp(al_sym("cbnz"), int64_t{9}, int64_t{10}),
      sexp(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}),
      sexp(al_sym("ret")),
      sexp(al_sym("lbl"), int64_t{10}),
      sexp(al_sym("movz"), int64_t{0}, int64_t{2}, int64_t{0}),
      sexp(al_sym("ret"))
    )
  );
  const auto x29_sink_neg = xa_be_a64_peep_post(
    sexp(
      sexp(al_sym("lbl"), "f18"),
      sexp(al_sym("and-bm"), int64_t{9}, int64_t{29}, int64_t{0}, int64_t{0}),
      sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
      sexp(al_sym("cbnz"), int64_t{9}, int64_t{10}),
      sexp(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}),
      sexp(al_sym("ret")),
      sexp(al_sym("lbl"), int64_t{10}),
      sexp(al_sym("movz"), int64_t{0}, int64_t{2}, int64_t{0}),
      sexp(al_sym("ret"))
    )
  );
  const auto stppre_b1_neg = xa_be_a64_peep_post(
    sexp(
      sexp(al_sym("lbl"), "f19"),
      sexp(al_sym("movz"), int64_t{1}, int64_t{1}, int64_t{0}),
      sexp(al_sym("stp-pre"), int64_t{5}, int64_t{6}, int64_t{1}, int64_t{-16}),
      sexp(al_sym("cmp-i"), int64_t{2}, int64_t{3}),
      sexp(al_sym("cset"), int64_t{9}, "eq"),
      sexp(al_sym("orr-r"), int64_t{0}, int64_t{1}, int64_t{9}),
      sexp(al_sym("ret"))
    )
  );
  const auto stppre_and_neg = xa_be_a64_peep_post(
    sexp(
      sexp(al_sym("lbl"), "f20"),
      sexp(al_sym("and-bm"), int64_t{9}, int64_t{1}, int64_t{0}, int64_t{0}),
      sexp(al_sym("stp-pre"), int64_t{5}, int64_t{6}, int64_t{1}, int64_t{-16}),
      sexp(al_sym("cbnz"), int64_t{9}, int64_t{10}),
      sexp(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}),
      sexp(al_sym("ret")),
      sexp(al_sym("lbl"), int64_t{10}),
      sexp(al_sym("movz"), int64_t{0}, int64_t{2}, int64_t{0}),
      sexp(al_sym("ret"))
    )
  );
  const auto stppre_idx_neg = xa_be_a64_peep_post(
    sexp(
      sexp(al_sym("lbl"), "f21"),
      sexp(al_sym("add-i"), int64_t{16}, int64_t{20}, int64_t{11}),
      sexp(al_sym("ldr-rd"), int64_t{0}, int64_t{16}, int64_t{1}, int64_t{0}),
      sexp(al_sym("stp-pre"), int64_t{5}, int64_t{6}, int64_t{1}, int64_t{-16}),
      sexp(al_sym("add-i"), int64_t{16}, int64_t{21}, int64_t{11}),
      sexp(al_sym("ldr-rd"), int64_t{1}, int64_t{16}, int64_t{1}, int64_t{0}),
      sexp(al_sym("fadd-d"), int64_t{0}, int64_t{0}, int64_t{1}),
      sexp(al_sym("movz"), int64_t{16}, int64_t{0}, int64_t{0}),
      sexp(al_sym("ret"))
    )
  );
  const auto c16_hdr_neg = xa_be_a64_peep_pair_ldst(
    sexp(
      sexp(al_sym("lbl"), "f22"),
      sexp(al_sym("ldur-x"), int64_t{16}, int64_t{29}, int64_t{-40}),
      sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-16}),
      sexp(al_sym("ldur-x"), int64_t{16}, int64_t{29}, int64_t{-32}),
      sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-8}),
      sexp(al_sym("movz"), int64_t{16}, int64_t{0}, int64_t{0}),
      sexp(al_sym("movz"), int64_t{17}, int64_t{0}, int64_t{0}),
      sexp(al_sym("ret"))
    ),
    nullptr
  );
  const auto x18_bl_neg = xa_be_a64_peep_post(
    sexp(
      sexp(al_sym("lbl"), "f23"),
      sexp(al_sym("movz"), int64_t{18}, int64_t{1}, int64_t{0}),
      sexp(al_sym("bl"), "foo"),
      sexp(al_sym("cmp-i"), int64_t{2}, int64_t{3}),
      sexp(al_sym("cset"), int64_t{9}, "eq"),
      sexp(al_sym("orr-r"), int64_t{0}, int64_t{18}, int64_t{9}),
      sexp(al_sym("ret"))
    )
  );
  const auto ok = al_and(
    xa_be_a64_ir_has_exact_op_p(
      cset_orr,
      sexp(al_sym("csinc"), int64_t{23}, int64_t{23}, int64_t{31}, "vc")
    ),
    [&]() -> AlVal {
      return al_and(
        (!(al_truthy(xa_be_a64_ir_has_op_p(cset_and_neg, al_sym("csel"))))),
        [&]() -> AlVal {
          return al_and(
            xa_be_a64_ir_has_exact_op_p(
              cset_tst,
              sexp(al_sym("ccmp-i"), int64_t{4}, int64_t{0}, int64_t{4}, "lt")
            ),
            [&]() -> AlVal {
              return al_and(
                (!(al_truthy(xa_be_a64_ir_has_op_p(cset_sink, al_sym("cset"))))),
                [&]() -> AlVal {
                  return al_and(
                    xa_be_a64_ir_has_exact_op_p(cset_sink, sexp(al_sym("bcond"), "cc", int64_t{10})),
                    [&]() -> AlVal {
                      return al_and(
                        xa_be_a64_ir_has_exact_op_p(
                          cmp1b,
                          sexp(al_sym("orr-bm"), int64_t{16}, int64_t{0}, int64_t{59}, int64_t{0})
                        ),
                        [&]() -> AlVal {
                          return al_and(
                            xa_be_a64_ir_has_exact_op_p(cmp1b, sexp(al_sym("cmp-i"), int64_t{16}, int64_t{97})),
                            [&]() -> AlVal {
                              return al_and(
                                (!(al_truthy(xa_be_a64_ir_has_op_p(cmp1b_neg, al_sym("orr-bm"))))),
                                [&]() -> AlVal {
                                  return al_and(
                                    xa_be_a64_ir_has_exact_op_p(td, sexp(al_sym("cbnz"), int64_t{0}, int64_t{10})),
                                    [&]() -> AlVal {
                                      return al_and(
                                        (!(al_truthy(xa_be_a64_ir_has_op_p(td, al_sym("b"))))),
                                        [&]() -> AlVal {
                                          return al_and(
                                            xa_be_a64_ir_has_exact_op_p(epi_mix, sexp(al_sym("lbl"), ".Ltm_xfn_em_0")),
                                            [&]() -> AlVal {
                                              return al_and(
                                                xa_be_a64_ir_has_exact_op_p(epi_mix, sexp(al_sym("b"), ".Ltm_xfn_em_0")),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    xa_be_a64_ir_has_exact_op_p(
                                                      st2_ok,
                                                      sexp(al_sym("stp-off"), int64_t{17}, int64_t{16}, int64_t{0}, int64_t{0})
                                                    ),
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        (!(al_truthy(xa_be_a64_ir_has_op_p(st2_tc_neg, al_sym("stp-off"))))),
                                                        [&]() -> AlVal {
                                                          return al_and(
                                                            xa_be_a64_ir_has_exact_op_p(
                                                              idx11,
                                                              sexp(al_sym("add-i"), int64_t{16}, int64_t{0}, int64_t{11})
                                                            ),
                                                            [&]() -> AlVal {
                                                              return al_and(
                                                                xa_be_a64_ir_has_exact_op_p(
                                                                  idx11,
                                                                  sexp(al_sym("ldr-rd"), int64_t{1}, int64_t{21}, int64_t{16}, int64_t{0})
                                                                ),
                                                                [&]() -> AlVal {
                                                                  return al_and(
                                                                    xa_be_a64_ir_has_exact_op_p(
                                                                      idx11,
                                                                      sexp(al_sym("str-rd"), int64_t{0}, int64_t{22}, int64_t{16}, int64_t{0})
                                                                    ),
                                                                    [&]() -> AlVal {
                                                                      return al_and(
                                                                        (!(al_truthy(xa_be_a64_ir_has_op_p(unsc_bm, al_sym("ubfm"))))),
                                                                        [&]() -> AlVal {
                                                                          return al_and(
                                                                            xa_be_a64_ir_has_exact_op_p(
                                                                              unsc_bm,
                                                                              sexp(al_sym("and-bm"), int64_t{9}, int64_t{9}, int64_t{58}, int64_t{1})
                                                                            ),
                                                                            [&]() -> AlVal {
                                                                              return al_and(
                                                                                xa_be_a64_ir_has_exact_op_p(unsc_bm, sexp(al_sym("cmp-i"), int64_t{9}, int64_t{128})),
                                                                                [&]() -> AlVal {
                                                                                  return al_and(
                                                                                    xa_be_a64_ir_has_exact_op_p(
                                                                                      unsc_b63_neg,
                                                                                      sexp(al_sym("tst-bm"), int64_t{9}, int64_t{1}, int64_t{0})
                                                                                    ),
                                                                                    [&]() -> AlVal {
                                                                                      return al_and(
                                                                                        xa_be_a64_ir_has_exact_op_p(
                                                                                          mul3,
                                                                                          sexp(al_sym("add-r-lsl"), int64_t{0}, int64_t{0}, int64_t{0}, int64_t{1})
                                                                                        ),
                                                                                        [&]() -> AlVal {
                                                                                          return al_and(
                                                                                            al_equal(cs_id, sexp(
                                                                                              sexp(al_sym("lbl"), "f13"),
                                                                                              sexp(al_sym("mov-rr"), int64_t{0}, int64_t{2}),
                                                                                              sexp(al_sym("ret"))
                                                                                            )),
                                                                                            [&]() -> AlVal {
                                                                                              return al_and(
                                                                                                (!(al_truthy(xa_be_a64_ir_has_op_p(movk_neg, al_sym("csel"))))),
                                                                                                [&]() -> AlVal {
                                                                                                  return al_and(
                                                                                                    (!(al_truthy(xa_be_a64_ir_has_op_p(unk_neg, al_sym("csel"))))),
                                                                                                    [&]() -> AlVal {
                                                                                                      return al_and(
                                                                                                        xa_be_a64_ir_has_op_p(msr_neg, al_sym("cset")),
                                                                                                        [&]() -> AlVal {
                                                                                                          return ((!(al_truthy(xa_be_a64_ir_has_op_p(x30_sink_neg, al_sym("tbnz"))))) &&
                                                                                                            (!(al_truthy(xa_be_a64_ir_has_op_p(x29_sink_neg, al_sym("tbnz"))))) &&
                                                                                                            (!(al_truthy(xa_be_a64_ir_has_op_p(stppre_b1_neg, al_sym("csinc"))))) &&
                                                                                                            (!(al_truthy(xa_be_a64_ir_has_op_p(stppre_and_neg, al_sym("tbnz"))))) &&
                                                                                                            (!(al_truthy(xa_be_a64_ir_has_exact_op_p(
                                                                                                              stppre_idx_neg,
                                                                                                              sexp(al_sym("add-i"), int64_t{16}, int64_t{1}, int64_t{11})
                                                                                                            )))) &&
                                                                                                            (!(al_truthy(xa_be_a64_ir_has_op_p(c16_hdr_neg, al_sym("stp-off"))))) &&
                                                                                                            (!(al_truthy(xa_be_a64_ir_has_op_p(x18_bl_neg, al_sym("csinc"))))));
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
    return true;
  } else {
    throw std::runtime_error(al_str(al_cat("a64 scalar-dens selftest failed: ", al_format_sexp(al_list(
  al_sym("orr"),
  cset_orr,
  al_sym("and-neg"),
  cset_and_neg,
  al_sym("tst"),
  cset_tst,
  al_sym("sink"),
  cset_sink,
  al_sym("c1b"),
  cmp1b,
  al_sym("c1b-neg"),
  cmp1b_neg,
  al_sym("td"),
  td,
  al_sym("epi"),
  epi_mix,
  al_sym("st2"),
  st2_ok,
  al_sym("st2-neg"),
  st2_tc_neg,
  al_sym("idx11"),
  idx11,
  al_sym("unsc"),
  unsc_bm,
  al_sym("mul3"),
  mul3,
  al_sym("cs-id"),
  cs_id
)))));
  }
}

/// Unit & adversarial tests for AArch64 mul.ovf strength reduction, tbz/cbz loop rotation, chunk-local external
/// branch veneer reuse, ubfiz/cset-csel/cset-cbz/and-cmp0/tail-merge peepholes, and NEON i64x2/f64x2 reduce.
[[nodiscard]] AlVal xa_be_a64_opt_codegen_selftest() {
  const auto src = "(air-module opt_cg\n                (func mul8_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i 8)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i -1)))\n                  (block bok () (ret p)))\n                (func mulm1_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i -1)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i 0)))\n                  (block bok () (ret p)))\n                (func mul0_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i 0)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i -1)))\n                  (block bok () (ret p)))\n                (func mul1_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i 1)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i -1)))\n                  (block bok () (ret p)))\n                (func mul3_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i 3)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i 0)))\n                  (block bok () (ret p)))\n                (func red_v2 ((a (vec i64 2)) (b (vec f64 2))) -> (f64)\n                  (attrs (effects) (caps))\n                  (block entry ((a (vec i64 2)) (b (vec f64 2)))\n                    (= (m i64) (v.reduce (sym mul) (type (vec i64 2)) a))\n                    (= (d f64) (v.reduce (sym mul) (type (vec f64 2)) b))\n                    (= (fm f64) (l.cvt.f64.i64 m))\n                    (= (r f64) (l.fadd fm d))\n                    (ret r))))";
  const auto pr = xa_air_parse_str(src);
  const auto m = [&]() -> AlVal {
    if (al_truthy(al_head(pr))) {
      return al_tail(pr);
    } else {
      throw std::runtime_error(al_str(al_cat("opt-cg parse: ", al_tail(pr))));
    }
  }();
  const auto fm = al_put(al_put(al_put(al_put(al_put(al_put(AlMap{}, "red_v2", al_list("xfn_red_v2", "xclo_red_v2", int64_t{2})), "mul3_ovf", al_list("xfn_mul3_ovf", "xclo_mul3_ovf", int64_t{1})), "mul1_ovf", al_list("xfn_mul1_ovf", "xclo_mul1_ovf", int64_t{1})), "mul0_ovf", al_list("xfn_mul0_ovf", "xclo_mul0_ovf", int64_t{1})), "mulm1_ovf", al_list("xfn_mulm1_ovf", "xclo_mulm1_ovf", int64_t{1})), "mul8_ovf", al_list("xfn_mul8_ovf", "xclo_mul8_ovf", int64_t{1}));
  const auto cr = xa_be_a64_compile_mod_opts(m, fm, xa_cmod_new(), nullptr, true);
  [[maybe_unused]] const auto _chk = [&]() -> AlVal {
    if (al_truthy(xa_air_err_p(cr))) {
      throw std::runtime_error(al_str(al_tail(cr)));
    } else {
      return nullptr;
    }
  }();
  const auto irs = al_nth(int64_t{0}, al_tail(cr));
  const auto ir_m8 = al_nth(int64_t{0}, irs);
  const auto ir_mm1 = al_nth(int64_t{1}, irs);
  const auto ir_m0 = al_nth(int64_t{2}, irs);
  const auto ir_m1 = al_nth(int64_t{3}, irs);
  const auto ir_m3 = al_nth(int64_t{4}, irs);
  const auto ir_rv = al_nth(int64_t{5}, irs);
  const auto vfn1 = sexp(
    sexp(al_sym("lbl"), "f1"),
    sexp(al_sym("bcond"), "ls", "rt_sb_stack_err"),
    sexp(al_sym("ret"))
  );
  const auto vfn2 = sexp(
    sexp(al_sym("lbl"), "f2"),
    sexp(al_sym("bcond"), "ls", "rt_sb_stack_err"),
    sexp(al_sym("ret"))
  );
  const auto s0 = xa_be_a64_stream_new(int64_t{0}, AlMap{});
  const auto s1 = xa_be_a64_stream_add_fn_ir(vfn1, int64_t{4194304}, s0);
  const auto s2 = xa_be_a64_stream_add_fn_ir(vfn2, int64_t{4194304}, s1);
  const auto s_far0 = al_list(int64_t{950000}, al_nth(int64_t{1}, s1), nullptr, nullptr, int64_t{0}, nullptr);
  const auto s_far1 = xa_be_a64_stream_add_fn_ir(vfn2, int64_t{4194304}, s_far0);
  const auto ven_ok = ((al_nth(int64_t{0}, s1) == int64_t{12}) &&
    (al_nth(int64_t{0}, s2) == int64_t{20}) &&
    (al_nth(int64_t{0}, s_far1) == int64_t{950012}) &&
    al_has(al_nth(int64_t{1}, s1), ".L_a64ven_rt_sb_stack_err") &&
    (!(al_truthy(xa_be_a64_ir_has_op_p(al_nth(int64_t{5}, s1), ".L_a64ven_rt_sb_stack_err")))));
  const auto rot_ir = xa_be_a64_rot_run(
    sexp(
      sexp(al_sym("lbl"), "rf"),
      sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
      sexp(al_sym("lbl"), int64_t{10}),
      sexp(al_sym("tbz"), int64_t{1}, int64_t{63}, int64_t{20}),
      sexp(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{1}),
      sexp(al_sym("b"), int64_t{10}),
      sexp(al_sym("lbl"), int64_t{20}),
      sexp(al_sym("ret"))
    )
  );
  const auto p_ubf = xa_be_a64_peephole(
    sexp(
      sexp(al_sym("lbl"), "pu"),
      sexp(al_sym("ubfm"), int64_t{0}, int64_t{0}, int64_t{61}, int64_t{60}),
      sexp(al_sym("and-bm"), int64_t{0}, int64_t{0}, int64_t{0}, int64_t{7}),
      sexp(al_sym("ret"))
    )
  );
  const auto p_m17 = xa_be_a64_peephole(
    sexp(
      sexp(al_sym("lbl"), "pm"),
      sexp(al_sym("mov-rr"), int64_t{17}, int64_t{16}),
      sexp(al_sym("stur-x"), int64_t{17}, int64_t{29}, int64_t{-16}),
      sexp(al_sym("ret"))
    )
  );
  const auto p_epi = xa_be_a64_peephole(
    sexp(
      sexp(al_sym("lbl"), "pe"),
      sexp(al_sym("cbz"), int64_t{0}, int64_t{10}),
      sexp(al_sym("adr-ldr-x"), int64_t{0}, "xsym_a"),
      sexp(al_sym("ret")),
      sexp(al_sym("lbl"), int64_t{10}),
      sexp(al_sym("adr-ldr-x"), int64_t{0}, "xsym_a"),
      sexp(al_sym("ret"))
    )
  );
  const auto p_xq = xa_be_a64_peephole(
    sexp(
      sexp(al_sym("lbl"), "px"),
      sexp(al_sym("cbz"), int64_t{0}, int64_t{10}),
      sexp(al_sym("adr-ldr-x"), int64_t{0}, "xq_0"),
      sexp(al_sym("ret")),
      sexp(al_sym("lbl"), int64_t{10}),
      sexp(al_sym("adr-ldr-x"), int64_t{0}, "xq_0"),
      sexp(al_sym("ret"))
    )
  );
  const auto pp_cneg = xa_be_a64_post_peep(
    sexp(
      sexp(al_sym("lbl"), "pc"),
      sexp(al_sym("cmp-i"), int64_t{1}, int64_t{0}),
      sexp(al_sym("neg-r"), int64_t{4}, int64_t{1}),
      sexp(al_sym("cset"), int64_t{3}, "lt"),
      sexp(al_sym("cmp-i"), int64_t{3}, int64_t{0}),
      sexp(al_sym("csel"), int64_t{1}, int64_t{4}, int64_t{1}, "ne"),
      sexp(al_sym("mov-rr"), int64_t{0}, int64_t{1}),
      sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
      sexp(al_sym("ret"))
    ),
    AlMap{},
    nullptr,
    nullptr
  );
  const auto pp_ubw = xa_be_a64_post_peep(
    sexp(
      sexp(al_sym("lbl"), "pw"),
      sexp(al_sym("ubfm"), int64_t{2}, int64_t{0}, int64_t{0}, int64_t{31}),
      sexp(al_sym("stur-w"), int64_t{2}, int64_t{1}, int64_t{32}),
      sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
      sexp(al_sym("ret"))
    ),
    AlMap{},
    nullptr,
    nullptr
  );
  const auto pp_ubw_mv = xa_be_a64_post_peep(
    sexp(
      sexp(al_sym("lbl"), "pw2"),
      sexp(al_sym("ubfm"), int64_t{2}, int64_t{0}, int64_t{0}, int64_t{31}),
      sexp(al_sym("stur-w"), int64_t{2}, int64_t{1}, int64_t{32}),
      sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
      sexp(al_sym("ret"))
    ),
    AlMap{},
    nullptr,
    true
  );
  const auto ok = al_and(
    xa_be_a64_ir_has_exact_op_p(
      ir_m8,
      sexp(al_sym("cmp-r-asr"), int64_t{0}, int64_t{16}, int64_t{3})
    ),
    [&]() -> AlVal {
      return al_and(
        (!(al_truthy(xa_be_a64_ir_has_op_p(ir_m8, al_sym("smulh"))))),
        [&]() -> AlVal {
          return al_and(
            (!(al_truthy(xa_be_a64_ir_has_op_p(ir_m8, al_sym("stp-pre"))))),
            [&]() -> AlVal {
              return al_and(
                xa_be_a64_ir_has_exact_op_p(
                  ir_mm1,
                  sexp(al_sym("subs-r"), int64_t{0}, int64_t{31}, int64_t{0})
                ),
                [&]() -> AlVal {
                  return al_and(
                    (!(al_truthy(xa_be_a64_ir_has_op_p(ir_mm1, al_sym("smulh"))))),
                    [&]() -> AlVal {
                      return al_and(
                        (!(al_truthy(xa_be_a64_ir_has_op_p(ir_m0, al_sym("cmp-r"))))),
                        [&]() -> AlVal {
                          return al_and(
                            (!(al_truthy(xa_be_a64_ir_has_op_p(ir_m0, al_sym("smulh"))))),
                            [&]() -> AlVal {
                              return al_and(
                                (xa_be_a64_ir_count_op_loop(ir_m0, al_sym("bcond"), int64_t{0}) == int64_t{1}),
                                [&]() -> AlVal {
                                  return al_and(
                                    (!(al_truthy(xa_be_a64_ir_has_op_p(ir_m1, al_sym("cmp-r"))))),
                                    [&]() -> AlVal {
                                      return al_and(
                                        (!(al_truthy(xa_be_a64_ir_has_op_p(ir_m1, al_sym("smulh"))))),
                                        [&]() -> AlVal {
                                          return al_and(
                                            (xa_be_a64_ir_count_op_loop(ir_m1, al_sym("bcond"), int64_t{0}) == int64_t{1}),
                                            [&]() -> AlVal {
                                              return al_and(
                                                (!(al_truthy(xa_be_a64_ir_has_op_p(ir_m3, al_sym("stp-pre"))))),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    xa_be_a64_ir_has_op_p(ir_rv, al_sym("v-umov-d")),
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        xa_be_a64_ir_has_op_p(ir_rv, al_sym("v-dup-d")),
                                                        [&]() -> AlVal {
                                                          return al_and(
                                                            (!(al_truthy(xa_be_a64_ir_has_op_p(ir_rv, al_sym("stur-q"))))),
                                                            [&]() -> AlVal {
                                                              return al_and(
                                                                ven_ok,
                                                                [&]() -> AlVal {
                                                                  return al_and(
                                                                    xa_be_a64_ir_has_exact_op_p(
                                                                      rot_ir,
                                                                      sexp(al_sym("tbnz"), int64_t{1}, int64_t{63}, int64_t{10})
                                                                    ),
                                                                    [&]() -> AlVal {
                                                                      return al_and(
                                                                        xa_be_a64_ir_has_exact_op_p(
                                                                          p_ubf,
                                                                          sexp(al_sym("ubfm"), int64_t{0}, int64_t{0}, int64_t{61}, int64_t{4})
                                                                        ),
                                                                        [&]() -> AlVal {
                                                                          return al_and(
                                                                            (!(al_truthy(xa_be_a64_ir_has_op_p(p_ubf, al_sym("and-bm"))))),
                                                                            [&]() -> AlVal {
                                                                              return al_and(
                                                                                xa_be_a64_ir_has_exact_op_p(
                                                                                  p_m17,
                                                                                  sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-16})
                                                                                ),
                                                                                [&]() -> AlVal {
                                                                                  return al_and(
                                                                                    (xa_be_a64_ir_count_op_loop(p_epi, al_sym("adr-ldr-x"), int64_t{0}) == int64_t{1}),
                                                                                    [&]() -> AlVal {
                                                                                      return al_and(
                                                                                        (xa_be_a64_ir_count_op_loop(p_xq, al_sym("adr-ldr-x"), int64_t{0}) == int64_t{2}),
                                                                                        [&]() -> AlVal {
                                                                                          return al_and(
                                                                                            xa_be_a64_ir_has_exact_op_p(
                                                                                              pp_cneg,
                                                                                              sexp(al_sym("csneg"), int64_t{1}, int64_t{1}, int64_t{1}, "ge")
                                                                                            ),
                                                                                            [&]() -> AlVal {
                                                                                              return al_and(
                                                                                                (!(al_truthy(xa_be_a64_ir_has_op_p(pp_cneg, al_sym("cset"))))),
                                                                                                [&]() -> AlVal {
                                                                                                  return al_and(
                                                                                                    xa_be_a64_ir_has_exact_op_p(
                                                                                                      pp_ubw,
                                                                                                      sexp(al_sym("stur-w"), int64_t{0}, int64_t{1}, int64_t{32})
                                                                                                    ),
                                                                                                    [&]() -> AlVal {
                                                                                                      return al_and(
                                                                                                        (!(al_truthy(xa_be_a64_ir_has_op_p(pp_ubw, al_sym("ubfm"))))),
                                                                                                        [&]() -> AlVal {
                                                                                                          return xa_be_a64_ir_has_op_p(pp_ubw_mv, al_sym("ubfm"));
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
    return true;
  } else {
    throw std::runtime_error(al_str(al_cat("a64 opt-codegen selftest failed: ", al_format_sexp(al_list(
  al_sym("m8"),
  ir_m8,
  al_sym("mm1"),
  ir_mm1,
  al_sym("m3"),
  ir_m3,
  al_sym("rv"),
  ir_rv,
  al_sym("ven"),
  ven_ok,
  al_sym("rot"),
  rot_ir,
  al_sym("ubf"),
  p_ubf,
  al_sym("m17"),
  p_m17,
  al_sym("epi"),
  p_epi,
  al_sym("xq"),
  p_xq,
  al_sym("cneg"),
  pp_cneg,
  al_sym("ubw"),
  pp_ubw,
  al_sym("mv"),
  pp_ubw_mv
)))));
  }
}


// [Alien pure view (cpp) | 208 fns, 0 structs | 0 effectful]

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
template <typename T> inline bool al_list_empty(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (requires { x.has_value(); *x; }) return !x.has_value() || al_list_empty(*x);
  else if constexpr (!std::is_same_v<D, std::string> &&
                     requires { typename D::value_type; x.empty(); std::declval<D&>().push_back(std::declval<typename D::value_type>()); }) return x.empty();
  else return al_is_null(x);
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

[[nodiscard]] AlVal xa_rec_str_lt_at(auto a, auto b, auto i);
[[nodiscard]] AlVal xa_rec_low_sym_or(auto x);
[[nodiscard]] AlVal xa_rec_canon_list(auto xs, auto tpctx, auto depth, auto acc);
[[nodiscard]] AlVal xa_rec_canon_rec(auto typ, auto tpctx, auto depth);
[[nodiscard]] AlVal xa_rec_len_names(auto stk, auto acc);
[[nodiscard]] AlVal xa_rec_nonnil_code_p(auto fc);
[[nodiscard]] AlVal xa_rec_exact_guard(auto v, auto nreq, auto opts);
[[nodiscard]] AlVal xa_rec_exact_count(auto v, auto acc, auto opts);
[[nodiscard]] AlVal xa_rec_field_of(auto fields, auto k);
[[nodiscard]] AlVal xa_rec_code_fields(auto c);
[[nodiscard]] AlVal xa_rec_codes_push_list(auto cs, auto stk);
[[nodiscard]] AlVal xa_rec_unique_name(auto base, auto used, auto i);
[[nodiscard]] AlVal xa_rec_len_occs_loop(auto stk, auto acc);
[[nodiscard]] AlVal xa_rec_list_last(auto xs);
[[nodiscard]] AlVal xa_rec_forms_use_loop(auto stk, auto n);
[[nodiscard]] AlVal xa_rec_raw_field_types_loop(auto fields, auto acc);
[[nodiscard]] AlVal xa_rec_sort_raw_list(auto xs, auto acc);
[[nodiscard]] AlVal xa_rec_sort_raw_fields(auto fields, auto acc);
[[nodiscard]] AlVal xa_rec_alias_entry(auto hdr, auto tgt, auto acc);
[[nodiscard]] AlVal xa_rec_hdr_params(auto ps, auto acc);
[[nodiscard]] AlVal xa_rec_refine_target_loop(auto x, auto ratab, auto n);
[[nodiscard]] AlVal xa_rec_palias_p(auto e);
[[nodiscard]] AlVal xa_rec_palias_app(auto e, auto args);
[[nodiscard]] AlVal xa_rec_zip_env(auto ps, auto args, auto acc);
[[nodiscard]] AlVal xa_rec_psubst(auto x, auto env);
[[nodiscard]] AlVal xa_rec_psubst_list(auto xs, auto env, auto acc);
[[nodiscard]] AlVal xa_rec_strip_ref_core(auto typ, auto tnames, auto tpset);
[[nodiscard]] AlVal xa_rec_strip_ref_items(auto items, auto tnames, auto tpset, auto acc);
[[nodiscard]] AlVal xa_rec_refine_one(auto ftype, auto to, auto rtab, auto tnames, auto tpset, auto ctx, auto ratab, auto depth);
[[nodiscard]] AlVal xa_rec_ref_scan_loop(auto stk, auto n);
[[nodiscard]] AlVal xa_rec_ref_scan_items(auto items, auto stk);
[[nodiscard]] AlVal xa_rec_cw_fkind_nonopt(auto fc);
[[nodiscard]] AlVal xa_rec_cw_fields_loop(auto fs, auto acc);
[[nodiscard]] AlVal xa_rec_cw_lit_keys(auto args, auto acc);
[[nodiscard]] AlVal xa_rec_cw_drop_ent(auto k, auto ents, auto acc);
[[nodiscard]] AlVal xa_rec_cw_fields_memo(auto canon, auto ctx);
[[nodiscard]] AlVal xa_rec_cw_memo_fill(auto canon, auto ctx);
[[nodiscard]] AlVal xa_cwh_zip_guards(auto hs, auto gs, auto acc);
[[nodiscard]] AlVal xa_cwh_merge(auto rs, auto ps, auto oks, auto fresh, auto ks, auto hs, auto n, auto racc, auto pacc, auto oacc);
[[nodiscard]] AlVal xa_cwh_aff_bfs(auto wl, auto cs_rem, auto callers, auto dm, AlMap seen, auto acc);
[[nodiscard]] AlVal xa_cwh_iter_inc(auto defs, auto sqs, auto ir, auto cands, auto fn_sigs, auto elig, auto hyps, auto sr0, auto b0, auto round);
[[nodiscard]] AlVal xa_cwh_prune(auto names, auto hyps, auto tr, auto esc, auto changed);
[[nodiscard]] AlVal xa_cwh_keep(auto hs, auto oks, auto acc);
[[nodiscard]] AlVal xa_cwh_seeds(auto defs, auto sqs, auto elig, auto ctx, auto acc);
[[nodiscard]] AlVal xa_cwh_seed_params(auto rnames, auto gs, auto rs, auto ps, auto sq, auto loop_p, auto acc);
[[nodiscard]] AlVal xa_cwh_map_facts(auto ps, auto hs, auto acc);
[[nodiscard]] AlVal xa_cwh_wrap_plain(auto body, auto rnames, auto hs);
[[nodiscard]] AlVal xa_cwh_wrap_plain_loop(auto core, auto rnames, auto hs);
[[nodiscard]] AlVal xa_air_ptw_join_pargs(auto params, auto eargs, auto pst, auto pacc, auto first_p, auto idx);
[[nodiscard]] AlVal xa_air_ptw_add_cs(auto cs, auto acc);

/// Lowercased head name of a record type form (`"record"`, `"!record"` or the Wave-T18 borrow `"&record"`), else nil, so callers can test a raw
/// annotation without parsing it.
[[nodiscard]] AlVal xa_rec_head_name(auto typ) {
  if (al_is_pair(typ) && al_is_sym(al_head(typ)) && (!al_is_null(al_head(typ)))) {
    const auto s = al_string_downcase(al_str(al_head(typ)));
    if (al_equal(s, "record") || al_equal(s, "!record") || al_equal(s, "&record")) {
      return s;
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// True when a raw type annotation is a `(record ...)`, `(!record ...)` or `(&record ...)` form.
[[nodiscard]] AlVal xa_rec_type_p(auto typ) {
  return (!al_is_null(xa_rec_head_name(typ)));
}

/// True when a raw type annotation is the unique (FBIP) record form `(!record ...)`.
[[nodiscard]] AlVal xa_rec_unique_p(auto typ) {
  return al_equal(xa_rec_head_name(typ), "!record");
}

/// True for every byte a record key may carry: printable, and none of the reader's delimiters, so a key always
/// survives the canonical `format-sexp` round trip unchanged.
[[nodiscard]] AlVal xa_rec_key_byte_ok_p(auto c) {
  return ((c > int64_t{32}) &&
    (c < int64_t{127}) &&
    (!(al_equal(c, int64_t{40}))) &&
    (!(al_equal(c, int64_t{41}))) &&
    (!(al_equal(c, int64_t{124}))) &&
    (!(al_equal(c, int64_t{34}))) &&
    (!(al_equal(c, int64_t{39}))) &&
    (!(al_equal(c, int64_t{59}))) &&
    (!(al_equal(c, int64_t{96}))) &&
    (!(al_equal(c, int64_t{92}))));
}

/// Scans the bytes of a key name from index `i`, failing on the first byte `xa-rec-key-byte-ok-p` rejects.
[[nodiscard]] AlVal xa_rec_key_chars_ok_p(auto s, auto i) {
  if (i >= al_len(s)) {
    return true;
  } else if (al_truthy(xa_rec_key_byte_ok_p(al_at(s, i)))) {
    return xa_rec_key_chars_ok_p(s, (i + int64_t{1}));
  } else {
    return nullptr;
  }
}

/// Print name of a keyword symbol usable as a record key (`:host`), else nil. The reader already folded the
/// case, so the name is the exact runtime key.
[[nodiscard]] AlVal xa_rec_kw_name(auto x) {
  if (al_is_sym(x) && (!al_is_null(x)) && (!(al_eq(x, true)))) {
    const auto s = al_str(x);
    if ((al_len(s) >= int64_t{2}) &&
      al_equal(al_at_c<0>(s), int64_t{58}) &&
      al_truthy(xa_rec_key_chars_ok_p(s, int64_t{1}))) {
      return s;
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// True when symbol `x` is spelled `nm` (case-insensitively), used for the `&open` and `:opt` markers.
[[nodiscard]] AlVal xa_rec_sym_is_p(auto x, auto nm) {
  return (al_is_sym(x) && (!al_is_null(x)) && al_equal(al_string_downcase(al_str(x)), nm));
}

/// Byte-wise lexicographic `<` on strings, the canonical field order (no string comparison builtin exists in
/// Stage-0).
[[nodiscard]] AlVal xa_rec_str_lt(auto a, auto b) {
  return xa_rec_str_lt_at(a, b, int64_t{0});
}

/// Worker of `xa-rec-str-lt` comparing from byte `i`.
[[nodiscard]] AlVal xa_rec_str_lt_at(auto a, auto b, auto i) {
  if (i >= al_len(b)) {
    return nullptr;
  } else if (i >= al_len(a)) {
    return true;
  } else if (al_at(a, i) < al_at(b, i)) {
    return true;
  } else if (al_at(a, i) > al_at(b, i)) {
    return nullptr;
  } else {
    return xa_rec_str_lt_at(a, b, (i + int64_t{1}));
  }
}

/// Inserts field `f` (`(key req rawT)`) into the key-sorted field list `xs`, rebuilding the prefix in `pre`.
[[nodiscard]] AlVal xa_rec_insert_field(auto f, auto xs, auto pre) {
  if (al_is_null(xs)) {
    return xa_rev_prepend(pre, al_list(f));
  } else if (al_truthy(xa_rec_str_lt(al_head(f), al_head(al_head(xs))))) {
    return xa_rev_prepend(pre, al_cons(f, xs));
  } else {
    return xa_rec_insert_field(f, al_tail(xs), al_cons(al_head(xs), pre));
  }
}

/// Raises the malformed-field diagnostic of Section 4.8 for record field item `it`.
[[nodiscard]] AlVal xa_rec_malformed(auto it) {
  throw std::runtime_error(al_str(al_cat("Type error: malformed record field ", al_cat(al_format_sexp(it), ", expected (:key T) or (:key :opt T)"))));
}

/// Parses one field item into `(key req rawT)`, rejecting malformed shapes and non-keyword keys.
[[nodiscard]] AlVal xa_rec_parse_field(auto it) {
  if (al_is_null(al_is_pair(it)) || al_is_null(xa_proper_list_p(it))) {
    return xa_rec_malformed(it);
  } else {
    const auto n = xa_list_len(it);
    const auto k = al_head(it);
    if ((!(al_equal(n, int64_t{2}))) &&
      (!(al_equal(n, int64_t{3}) && al_truthy(xa_rec_sym_is_p(al_nth(int64_t{1}, it), ":opt"))))) {
      return xa_rec_malformed(it);
    } else if (al_is_null(xa_rec_kw_name(k))) {
      throw std::runtime_error(al_str(al_cat("Type error: record key must be a keyword symbol, got ", al_format_sexp(k))));
    } else if (al_equal(n, int64_t{2})) {
      return al_list(xa_rec_kw_name(k), true, al_nth(int64_t{1}, it));
    } else {
      return al_list(xa_rec_kw_name(k), nullptr, al_nth(int64_t{2}, it));
    }
  }
}

/// Validates the tail after `&open`: nothing, or one plain row-variable symbol, and nothing after it.
[[nodiscard]] AlVal xa_rec_parse_open_tail(auto rest) {
  if (al_is_null(rest)) {
    return nullptr;
  } else if (al_is_null(al_tail(rest)) &&
    al_is_sym(al_head(rest)) &&
    (!al_is_null(al_head(rest))) &&
    (!(al_eq(al_head(rest), true))) &&
    al_is_null(xa_rec_kw_name(al_head(rest))) &&
    (al_len(al_str(al_head(rest))) > int64_t{0}) &&
    (!(al_equal(al_at_c<0>(al_str(al_head(rest))), int64_t{38}))) &&
    (!(al_equal(al_at_c<0>(al_str(al_head(rest))), int64_t{33})))) {
    return al_string_downcase(al_str(al_head(rest)));
  } else {
    throw std::runtime_error(al_str("Type error: &open must end a record type"));
  }
}

/// Adds field `f` to the key-descending field list `rfs`: one `cons` when its key follows every key so far (the
/// canonical, already sorted order every record code is printed in), else an insertion at its place.
[[nodiscard]] AlVal xa_rec_push_field(auto f, auto rfs) {
  if (al_is_null(rfs) || al_truthy(xa_rec_str_lt(al_head(al_head(rfs)), al_head(f)))) {
    return al_cons(f, rfs);
  } else {
    return al_reverse(xa_rec_insert_field(f, al_reverse(rfs), nullptr));
  }
}

/// Walks the items of a record form into sorted fields, rejecting duplicate keys and a misplaced `&open`;
/// returns `(fields open-p rowvar)`. `rfs` holds the fields in descending key order, so a canonical record code
/// parses in one pass instead of an insertion per field.
[[nodiscard]] AlVal xa_rec_parse_items(auto items, auto rfs, auto seen) {
  if (al_is_null(items)) {
    return al_list(al_reverse(rfs), nullptr, nullptr);
  } else if (al_is_null(al_is_pair(items))) {
    throw std::runtime_error(al_str("Type error: malformed record type"));
  } else if (al_truthy(xa_rec_sym_is_p(al_head(items), "&open"))) {
    return al_list(al_reverse(rfs), true, xa_rec_parse_open_tail(al_tail(items)));
  } else {
    const auto f = xa_rec_parse_field(al_head(items));
    const auto k = al_head(f);
    if (!(al_is_null(xa_sb_has_p(k, seen)))) {
      throw std::runtime_error(al_str(al_cat("Type error: duplicate record key ", k)));
    } else {
      return xa_rec_parse_items(al_tail(items), xa_rec_push_field(f, rfs), xa_avl_put(k, true, seen));
    }
  }
}

/// Parses a record type form into `(fields open-p rowvar unique-p)`; `fields` is sorted by key and each field is
/// `(key required-p raw-type)`.
[[nodiscard]] AlVal xa_rec_parse(auto typ) {
  const auto r = xa_rec_parse_items(al_tail(typ), nullptr, nullptr);
  return al_list(
    al_nth(int64_t{0}, r),
    al_nth(int64_t{1}, r),
    al_nth(int64_t{2}, r),
    xa_rec_unique_p(typ)
  );
}

/// Field list of a parsed record.
[[nodiscard]] AlVal xa_rec_p_fields(auto pr) {
  return al_nth(int64_t{0}, pr);
}

/// Open flag of a parsed record.
[[nodiscard]] AlVal xa_rec_p_open(auto pr) {
  return al_nth(int64_t{1}, pr);
}

/// Row variable name (lowercase) of a parsed record, or nil.
[[nodiscard]] AlVal xa_rec_p_row(auto pr) {
  return al_nth(int64_t{2}, pr);
}

/// Maximum record nesting depth (Section 4.1).
[[nodiscard]] AlVal xa_rec_depth_lim() {
  return int64_t{16};
}

/// Raises the nesting-depth diagnostic once `depth` exceeds the limit.
[[nodiscard]] AlVal xa_rec_chk_depth(auto depth) {
  if (depth > xa_rec_depth_lim()) {
    throw std::runtime_error(al_str("Type error: record type nests deeper than 16 levels"));
  } else {
    return true;
  }
}

/// Key names of a field list, in order.
[[nodiscard]] AlVal xa_rec_field_keys(auto fields, auto acc) {
  if (al_is_null(fields)) {
    return al_reverse(acc);
  } else {
    return xa_rec_field_keys(al_tail(fields), al_cons(al_head(al_head(fields)), acc));
  }
}

/// Joins key names with `", "` for diagnostics (`:host, :port`).
[[nodiscard]] AlVal xa_rec_join_keys(auto ks, auto acc) {
  if (al_is_null(ks)) {
    return acc;
  } else if (al_equal(acc, "")) {
    return xa_rec_join_keys(al_tail(ks), al_head(ks));
  } else {
    return xa_rec_join_keys(al_tail(ks), al_cat(acc, al_cat(", ", al_head(ks))));
  }
}

/// Lowercased symbol of `x` (nil and `t` kept), the spelling every declaration table is keyed by.
[[nodiscard]] AlVal xa_rec_low_sym(auto x) {
  if (al_is_null(x)) {
    return nullptr;
  } else if (al_eq(x, true)) {
    return true;
  } else {
    return al_sym(al_string_downcase(al_str(x)));
  }
}

/// True when a lowercase type name is a type parameter in the normalization context `tpctx`
/// (`(stbl isstypes tpset allow_alltp)`), so the canonical form erases it to `any`.
[[nodiscard]] AlVal xa_rec_tparam_p(auto low, auto tpctx) {
  return al_and(
    (!al_is_null(tpctx)),
    [&]() -> AlVal {
      return al_or(
        ((!(al_is_null(al_nth(int64_t{2}, tpctx)))) &&
          (!(al_is_null(xa_sb_has_p(low, al_nth(int64_t{2}, tpctx)))))),
        [&]() -> AlVal {
          return al_and(
            al_nth(int64_t{3}, tpctx),
            [&]() -> AlVal {
              return xa_all_tparams_type_p(low, al_nth(int64_t{0}, tpctx), al_nth(int64_t{1}, tpctx));
            }
          );
        }
      );
    }
  );
}

/// Canonical form of a type symbol: lowercased, a type parameter erased to `any`.
[[nodiscard]] AlVal xa_rec_canon_sym(auto x, auto tpctx) {
  if (al_is_null(x) || al_eq(x, true)) {
    return x;
  } else {
    const auto low = al_string_downcase(al_str(x));
    if (al_truthy(xa_rec_tparam_p(low, tpctx))) {
      return al_sym("any");
    } else {
      return al_sym(low);
    }
  }
}

/// Canonical form of any type expression: records canonicalized (sorted fields, row erased to `&open`),
/// symbols lowercased, `(struct X)` unwrapped, quoted singletons kept, other applications mapped.
[[nodiscard]] AlVal xa_rec_canon(auto typ, auto tpctx, auto depth) {
  if (al_truthy(xa_rec_type_p(typ))) {
    return xa_rec_canon_rec(typ, tpctx, (depth + int64_t{1}));
  } else if (al_is_sym(typ)) {
    return xa_rec_canon_sym(typ, tpctx);
  } else if (al_is_pair(typ) &&
    al_is_sym(al_head(typ)) &&
    al_truthy(xa_rec_sym_is_p(al_head(typ), "quote")) &&
    al_is_pair(al_tail(typ))) {
    return al_list(al_sym("quote"), xa_rec_low_sym(al_nth(int64_t{1}, typ)));
  } else if (al_is_pair(typ) &&
    al_truthy(xa_rec_sym_is_p(al_head(typ), "struct")) &&
    al_is_pair(al_tail(typ)) &&
    al_is_sym(al_nth(int64_t{1}, typ))) {
    return xa_rec_canon_sym(al_nth(int64_t{1}, typ), tpctx);
  } else if (!al_is_null(xa_vecn_parse(typ))) {
    const auto pr = xa_vecn_parse(typ);
    if (al_equal(al_nth(int64_t{0}, pr), "vec")) {
      return al_list(
        xa_rec_low_sym(al_head(typ)),
        al_head(xa_rec_canon_list(al_list(al_nth(int64_t{1}, pr)), tpctx, depth, nullptr)),
        xa_rec_low_sym_or(al_nth(int64_t{2}, pr))
      );
    } else {
      return al_list(xa_rec_low_sym(al_head(typ)), xa_rec_low_sym_or(al_nth(int64_t{2}, pr)));
    }
  } else if (al_is_pair(typ) && al_truthy(xa_proper_list_p(typ))) {
    return xa_rec_canon_list(typ, tpctx, depth, nullptr);
  } else {
    return typ;
  }
}

/// A length argument kept verbatim (lowercased when it is a symbolic length parameter, never erased: the shared
/// length guard needs its name).
[[nodiscard]] AlVal xa_rec_low_sym_or(auto x) {
  if (al_is_sym(x)) {
    return xa_rec_low_sym(x);
  } else {
    return x;
  }
}

/// Maps `xa-rec-canon` over the elements of a type application.
[[nodiscard]] AlVal xa_rec_canon_list(auto xs, auto tpctx, auto depth, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    return xa_rec_canon_list(
      al_tail(xs),
      tpctx,
      depth,
      al_cons(xa_rec_canon(al_head(xs), tpctx, depth), acc)
    );
  }
}

/// Canonical field entries `(:k T)` / `(:k :opt T)` of a sorted field list.
[[nodiscard]] AlVal xa_rec_canon_fields(auto fields, auto tpctx, auto depth, auto acc) {
  if (al_is_null(fields)) {
    return al_reverse(acc);
  } else {
    const auto f = al_head(fields);
    const auto k = al_sym(al_head(f));
    const auto ct = xa_rec_canon(al_nth(int64_t{2}, f), tpctx, depth);
    return xa_rec_canon_fields(
      al_tail(fields),
      tpctx,
      depth,
      al_cons(al_if(al_truthy(al_nth(int64_t{1}, f)), [&]() { return al_list(k, ct); }, [&]() { return al_list(k, al_sym(":opt"), ct); }), acc)
    );
  }
}

/// Canonical form of one record type at nesting `depth`: `(record <sorted fields> [&open])`, uniqueness dropped
/// (ownership is tracked separately) and the row variable erased.
[[nodiscard]] AlVal xa_rec_canon_rec(auto typ, auto tpctx, auto depth) {
  [[maybe_unused]] const auto _d = xa_rec_chk_depth(depth);
  const auto pr = xa_rec_parse(typ);
  const auto fs = xa_rec_canon_fields(xa_rec_p_fields(pr), tpctx, depth, nullptr);
  return al_cons(al_sym("record"), al_if(al_truthy(xa_rec_p_open(pr)), [&]() { return xa_append_fast(fs, al_list(al_sym("&open"))); }, [&]() { return fs; }));
}

/// Mono code `"rec:<canon>"` of a record type under normalization context `tpctx`.
[[nodiscard]] AlVal xa_rec_code(auto typ, auto tpctx) {
  return al_cat("rec:", al_format_sexp(xa_rec_canon_rec(typ, tpctx, int64_t{1})));
}

/// True for a mono code naming a record (`"rec:<canon>"`).
[[nodiscard]] AlVal xa_typ_rec_code_p(auto c) {
  return (al_is_str(c) && (al_len(c) >= int64_t{4}) && al_string_eq_at(c, int64_t{0}, "rec:"));
}

/// True for mono codes every map operation accepts: plain `"map"` and any record code (records are maps).
[[nodiscard]] AlVal xa_typ_map_like_p(auto c) {
  return al_or(al_equal(c, "map"), [&]() -> AlVal { return xa_typ_rec_code_p(c); });
}

/// Canonical text of a record code (the part after `"rec:"`).
[[nodiscard]] AlVal xa_rec_code_canon(auto c) {
  return al_sub(c, int64_t{4}, al_len(c));
}

/// True for a byte that ends a canonical token.
[[nodiscard]] AlVal xa_rec_rd_delim_p(auto c) {
  return (al_equal(c, int64_t{32}) ||
    al_equal(c, int64_t{40}) ||
    al_equal(c, int64_t{41}) ||
    al_equal(c, int64_t{10}) ||
    al_equal(c, int64_t{9}));
}

/// Index just past the token starting at `i` (a `|...|` token runs to its closing bar).
[[nodiscard]] AlVal xa_rec_rd_tok_end(auto s, auto i, auto n) {
  if (i >= n) {
    return n;
  } else if (al_truthy(xa_rec_rd_delim_p(al_at(s, i)))) {
    return i;
  } else {
    return xa_rec_rd_tok_end(s, (i + int64_t{1}), n);
  }
}

/// Index just past the closing `|` of a barred symbol whose opening bar is at `i - 1`.
[[nodiscard]] AlVal xa_rec_rd_bar_end(auto s, auto i, auto n) {
  if (i >= n) {
    return n;
  } else if (al_equal(al_at(s, i), int64_t{124})) {
    return (i + int64_t{1});
  } else {
    return xa_rec_rd_bar_end(s, (i + int64_t{1}), n);
  }
}

/// True when token text is an optionally signed decimal integer.
[[nodiscard]] AlVal xa_rec_rd_int_p(auto tk, auto i) {
  if (i >= al_len(tk)) {
    return (i > (al_equal(al_at_c<0>(tk), int64_t{45}) ? int64_t{1} : int64_t{0}));
  } else if (al_equal(i, int64_t{0}) && al_equal(al_at_c<0>(tk), int64_t{45})) {
    return xa_rec_rd_int_p(tk, int64_t{1});
  } else if ((al_at(tk, i) >= int64_t{48}) && (al_at(tk, i) <= int64_t{57})) {
    return xa_rec_rd_int_p(tk, (i + int64_t{1}));
  } else {
    return nullptr;
  }
}

/// Datum of one canonical token: an integer, `nil`, `t`, or a symbol.
[[nodiscard]] AlVal xa_rec_rd_atom(auto tk) {
  if (al_equal(tk, "nil")) {
    return nullptr;
  } else if (al_equal(tk, "t")) {
    return true;
  } else if (al_truthy(xa_rec_rd_int_p(tk, int64_t{0}))) {
    if (al_equal(al_at_c<0>(tk), int64_t{45})) {
      return (int64_t{0} - xa_parse_uint_str(al_sub(tk, int64_t{1}, al_len(tk)), int64_t{0}, int64_t{0}));
    } else {
      return xa_parse_uint_str(tk, int64_t{0}, int64_t{0});
    }
  } else {
    return al_sym(tk);
  }
}

/// Reads the token at `i` into `(datum . next-index)`, handling `|...|` symbols.
[[nodiscard]] AlVal xa_rec_rd_token(auto s, auto i, auto n) {
  if (al_equal(al_at(s, i), int64_t{124})) {
    const auto e = xa_rec_rd_bar_end(s, (i + int64_t{1}), n);
    return al_cons(al_sym(al_sub(s, (i + int64_t{1}), (e - int64_t{1}))), e);
  } else {
    const auto e = xa_rec_rd_tok_end(s, i, n);
    return al_cons(xa_rec_rd_atom(al_sub(s, i, e)), e);
  }
}

/// Explicit-stack reader of a canonical type string printed by `format-sexp` (lists, symbols, integers and
/// `'sym` singletons): `cur` is the reversed current list and `stk` the enclosing ones.
[[nodiscard]] AlVal xa_rec_rd_loop(auto s, auto i, auto n, auto cur, auto stk) {
  if (i >= n) {
    return al_head(cur);
  } else if (al_truthy(xa_rec_rd_delim_p(al_at(s, i)))) {
    if (al_equal(al_at(s, i), int64_t{40})) {
      return xa_rec_rd_loop(s, (i + int64_t{1}), n, nullptr, al_cons(cur, stk));
    } else if (al_equal(al_at(s, i), int64_t{41})) {
      return xa_rec_rd_loop(
        s,
        (i + int64_t{1}),
        n,
        al_cons(al_reverse(cur), al_head(stk)),
        al_tail(stk)
      );
    } else {
      return xa_rec_rd_loop(s, (i + int64_t{1}), n, cur, stk);
    }
  } else if (al_equal(al_at(s, i), int64_t{39})) {
    const auto tr = xa_rec_rd_token(s, (i + int64_t{1}), n);
    return xa_rec_rd_loop(
      s,
      al_tail(tr),
      n,
      al_cons(al_list(al_sym("quote"), al_head(tr)), cur),
      stk
    );
  } else {
    const auto tr = xa_rec_rd_token(s, i, n);
    return xa_rec_rd_loop(s, al_tail(tr), n, al_cons(al_head(tr), cur), stk);
  }
}

/// Canonical record tree `(record ...)` of a record mono code.
[[nodiscard]] AlVal xa_rec_code_tree(auto c) {
  const auto s = xa_rec_code_canon(c);
  return xa_rec_rd_loop(s, int64_t{0}, al_len(s), nullptr, nullptr);
}

/// Mono code of a canonical field type: records become their own `"rec:"` code, everything else normalizes
/// through `xa-norm-type-in` without a declaration table (canonical types carry no aliases or parameters).
[[nodiscard]] AlVal xa_rec_field_code(auto ct) {
  return xa_norm_type_in(ct, nullptr, nullptr, xa_rec_len_names(al_list(ct), nullptr), nullptr);
}

/// Set of the symbolic length names a canonical type mentions (every length slot of a length-indexed vector),
/// declared for `xa-norm-type-in` so a field's `(f64-vec n)` keeps its shared-length descriptor.
[[nodiscard]] AlVal xa_rec_len_names(auto stk, auto acc) {
  if (al_is_null(stk)) {
    return acc;
  } else if (al_is_null(al_is_pair(al_head(stk)))) {
    return xa_rec_len_names(al_tail(stk), acc);
  } else {
    const auto x = al_head(stk);
    const auto pr = xa_vecn_parse(x);
    const auto nm = al_if(al_is_null(pr), [&]() { return nullptr; }, [&]() { return xa_vecn_len_sym_name(al_nth(int64_t{2}, pr)); });
    return xa_rec_len_names(
      xa_rev_prepend_safe(x, al_tail(stk)),
      al_if(al_is_null(nm), [&]() { return acc; }, [&]() { return xa_avl_put(nm, true, acc); })
    );
  }
}

/// FNV-1a 32-bit hash of string `s` from byte `i`, in pure fixnum arithmetic (no runtime hash builtin is
/// involved, so cold bootstrap is unaffected).
[[nodiscard]] AlVal xa_rec_fnv32_loop(auto s, auto i, auto h) {
  if (i >= al_len(s)) {
    return h;
  } else {
    return xa_rec_fnv32_loop(
      s,
      (i + int64_t{1}),
      (((h ^ al_at(s, i)) * int64_t{16777619}) & int64_t{4294967295LL})
    );
  }
}

/// FNV-1a 32 of `s`.
[[nodiscard]] AlVal xa_rec_fnv32(auto s) {
  return xa_rec_fnv32_loop(s, int64_t{0}, int64_t{2166136261LL});
}

/// Lowercase hex digit of nibble `d`.
[[nodiscard]] AlVal xa_rec_hex_digit(auto d) {
  if (d < int64_t{10}) {
    return al_str(d);
  } else {
    return al_sub("abcdef", (d - int64_t{10}), (d - int64_t{9}));
  }
}

/// Eight lowercase hex digits of a 32-bit value.
[[nodiscard]] AlVal xa_rec_hex8(auto h, auto i, auto acc) {
  if (i >= int64_t{8}) {
    return acc;
  } else {
    return xa_rec_hex8(
      al_shr(h, int64_t{4}),
      (i + int64_t{1}),
      al_cat(xa_rec_hex_digit((h & int64_t{15})), acc)
    );
  }
}

/// Default unit-local predicate name `__xa_recg_<8 hex FNV-1a of canon>` of a record code.
[[nodiscard]] AlVal xa_rec_default_pred_name(auto c) {
  return al_cat("__xa_recg_", xa_rec_hex8(xa_rec_fnv32(xa_rec_code_canon(c)), int64_t{0}, ""));
}

/// Predicate name of record code `c` in this unit: the collision-resolved name `xa-rec-cmod-add-preds` recorded in
/// the struct-type table, else the default name.
[[nodiscard]] AlVal xa_rec_pred_name(auto c, auto cmod) {
  const auto tt = al_if(al_is_null(cmod), [&]() { return nullptr; }, [&]() { return xa_cmod_typtbl(cmod); });
  const auto st = al_if(al_is_null(tt), [&]() { return nullptr; }, [&]() { return al_head(al_tail(tt)); });
  const auto hit = al_if(al_is_null(st), [&]() { return nullptr; }, [&]() { return xa_sb_get_val(al_cat(" ?recg:", c), st); });
  if (al_is_str(hit)) {
    return hit;
  } else {
    return xa_rec_default_pred_name(c);
  }
}

/// Guard of one field value bound to `__air_rv`, or nil when the field type carries no runtime check. Mode
/// `'inline` (lambda guards, built before module lowering) expands nested records inline; mode `'cmod` calls the
/// unit's predicates for nested records.
[[nodiscard]] AlVal xa_rec_field_guard(auto fc, auto mode, auto ctx) {
  if (al_equal(fc, int64_t{0}) || al_is_null(fc) || al_equal(fc, "bool")) {
    return nullptr;
  } else if (al_eq(mode, al_sym("inline"))) {
    return xa_inline_type_guard_core(al_sym("__air_rv"), fc, ctx);
  } else {
    return al_or(
      xa_air_l_cmod_struct_guard_expr(al_sym("__air_rv"), fc, ctx),
      [&]() -> AlVal {
        return xa_air_l_cmod_member_guard_expr(al_sym("__air_rv"), fc, ctx);
      }
    );
  }
}

/// `(let ((__air_rv (__xa_b_map-get v 'k))) g)`: reads field `k` once for its value guard.
[[nodiscard]] AlVal xa_rec_field_read(auto v, auto qk, auto g) {
  return al_list(
    al_sym("let"),
    al_list(al_list(al_sym("__air_rv"), al_list(al_sym("__xa_b_map-get"), v, qk))),
    g
  );
}

/// Builds the conjuncts of a record guard over `v` for the sorted canonical fields, then the closed-record
/// exactness test; `nreq` counts required keys and `opts` collects optional quoted keys.
[[nodiscard]] AlVal xa_rec_guard_fields(auto fields, auto v, auto mode, auto ctx, auto acc, auto nreq, auto opts, auto open_p) {
  if (al_is_null(fields)) {
    return al_reverse(al_if(al_truthy(open_p), [&]() { return acc; }, [&]() { return al_cons(xa_rec_exact_guard(v, nreq, opts), acc); }));
  } else {
    const auto f = al_head(fields);
    const auto qk = al_list(al_sym("quote"), al_sym(al_head(f)));
    const auto req = al_nth(int64_t{1}, f);
    const auto fc = xa_rec_field_code(al_nth(int64_t{2}, f));
    const auto g = xa_rec_field_guard(fc, mode, ctx);
    if (al_truthy(req)) {
      return xa_rec_guard_fields(
        al_tail(fields),
        v,
        mode,
        ctx,
        [&]() -> AlVal {
          if (al_is_null(g)) {
            return al_cons(al_list(al_sym("__xa_b_map-has"), v, qk), acc);
          } else if (al_truthy(xa_rec_nonnil_code_p(fc))) {
            return al_cons(xa_rec_field_read(v, qk, g), acc);
          } else {
            return al_cons(xa_rec_field_read(v, qk, g), al_cons(al_list(al_sym("__xa_b_map-has"), v, qk), acc));
          }
        }(),
        (nreq + int64_t{1}),
        opts,
        open_p
      );
    } else {
      return xa_rec_guard_fields(
        al_tail(fields),
        v,
        mode,
        ctx,
        [&]() -> AlVal {
          if (al_is_null(g)) {
            return acc;
          } else {
            return al_cons(al_list(
              al_sym("if"),
              al_list(al_sym("__xa_b_map-has"), v, qk),
              xa_rec_field_read(v, qk, g),
              true
            ), acc);
          }
        }(),
        nreq,
        al_cons(qk, opts),
        open_p
      );
    }
  }
}

/// True for a field type code whose runtime guard rejects `nil` (so a missing key, which `map-get` reads as `nil`, fails
/// it): the non-nullable primitive kinds, records, and the plain-vector shapes (structs, tuples, `pvec`, length-indexed
/// vectors), each of whose checks starts with a kind test `nil` never passes. `sym`, `list`, `bool`, `any`, symbol
/// literals, `opt:` codes and unions may accept `nil` and keep their separate `map-has` presence test.
[[nodiscard]] AlVal xa_rec_nonnil_code_p(auto fc) {
  if (al_equal(fc, int64_t{1})) {
    return true;
  } else if (!al_is_str(fc)) {
    return nullptr;
  } else if (al_truthy(xa_typ_rec_code_p(fc))) {
    return true;
  } else if (((al_len(fc) >= int64_t{7}) && al_string_eq_at(fc, int64_t{0}, "struct:")) ||
    ((al_len(fc) >= int64_t{4}) && al_string_eq_at(fc, int64_t{0}, "tup:")) ||
    al_equal(fc, "pvec")) {
    return true;
  } else if (!al_is_null(xa_air_l_vn_spec(fc))) {
    return true;
  } else {
    return xa_air_l_cmod_in_str_list_p(
      fc,
      al_list(
        "i64",
        "int",
        "integer",
        "num",
        "number",
        "f64",
        "str",
        "pair",
        "fn",
        "vec",
        "map",
        "slice",
        "strbuf",
        "ext-bytes",
        "pid",
        "future",
        "i64-vec",
        "f64-vec",
        "f32-vec",
        "i32-vec",
        "u8-vec"
      )
    );
  }
}

/// Exactness conjunct of a closed record: the map holds exactly the required keys plus the present optional ones.
[[nodiscard]] AlVal xa_rec_exact_guard(auto v, auto nreq, auto opts) {
  return al_list(
    al_sym("__xa_b_fx="),
    al_list(al_sym("__xa_b_map-len"), v),
    xa_rec_exact_count(v, nreq, opts)
  );
}

/// Expected `map-len` expression: `nreq` plus one for every present optional key.
[[nodiscard]] AlVal xa_rec_exact_count(auto v, auto acc, auto opts) {
  if (al_is_null(opts)) {
    return acc;
  } else {
    return xa_rec_exact_count(
      v,
      al_list(
        al_sym("__xa_b_fx+"),
        acc,
        al_list(
          al_sym("if"),
          al_list(al_sym("__xa_b_map-has"), v, al_head(opts)),
          int64_t{1},
          int64_t{0}
        )
      ),
      al_tail(opts)
    );
  }
}

/// Mono-pass type of `(get r ':k)` on a record-coded `r`: the field's code when it is a required singleton symbol
/// or closed symbol union (what Wave-T12 exhaustive `case` reads), else `0`. Other field codes are not trusted
/// here, since `-O2` reads mono types and an unguarded binder could hold an unvalidated map under
/// `--no-typecheck`; symbol types enable no unchecked operation.
[[nodiscard]] AlVal xa_rec_mono_get(auto c, auto k) {
  if (al_is_null(xa_typ_rec_code_p(c))) {
    return int64_t{0};
  } else {
    const auto f = xa_rec_field_of(xa_rec_code_fields(c), k);
    if (al_is_null(f) || al_is_null(al_nth(int64_t{1}, f))) {
      return int64_t{0};
    } else {
      const auto fc = xa_rec_field_code(al_nth(int64_t{2}, f));
      if (al_is_null(xa_sym_members_mono(fc))) {
        return int64_t{0};
      } else {
        return fc;
      }
    }
  }
}

/// Field of key `k` in a parsed field list, or nil.
[[nodiscard]] AlVal xa_rec_field_of(auto fields, auto k) {
  if (al_is_null(fields)) {
    return nullptr;
  } else if (al_equal(al_head(al_head(fields)), k)) {
    return al_head(fields);
  } else {
    return xa_rec_field_of(al_tail(fields), k);
  }
}

/// Parsed record `(fields open-p rowvar unique-p)` of a record code: one canonical read and one in-order field pass
/// (xa-rec-push-field), shared by the field, open-flag and guard readers below.
[[nodiscard]] AlVal xa_rec_code_parse(auto c) {
  return xa_rec_parse(xa_rec_code_tree(c));
}

/// Parsed field list `((key req canonT) ...)` of a record code (already sorted canonically).
[[nodiscard]] AlVal xa_rec_code_fields(auto c) {
  return xa_rec_p_fields(xa_rec_code_parse(c));
}

/// Open flag of a record code.
[[nodiscard]] AlVal xa_rec_code_open_p(auto c) {
  return xa_rec_p_open(xa_rec_code_parse(c));
}

/// Runtime guard AST of record code `c` over variable `v` (Section 4.6): `mapp`, each required key present with
/// a valid value, each present optional key valid, and exactness for closed records. Only shadow-proof
/// `__xa_b_*` aliases and the reserved `__air_rv` temporary are referenced.
[[nodiscard]] AlVal xa_rec_guard_ast(auto v, auto c, auto mode, auto ctx) {
  const auto pr = xa_rec_code_parse(c);
  return al_cons(al_sym("and"), al_cons(al_list(al_sym("__xa_b_mapp"), v), xa_rec_guard_fields(
    xa_rec_p_fields(pr),
    v,
    mode,
    ctx,
    nullptr,
    int64_t{0},
    nullptr,
    xa_rec_p_open(pr)
  )));
}

/// Parameter or field guard of record code `c` in a lowered unit: one call to the unit's predicate.
[[nodiscard]] AlVal xa_rec_pred_call(auto v, auto c, auto cmod) {
  return al_list(al_sym(xa_rec_pred_name(c, cmod)), v);
}

/// Pushes every record code reachable inside a mono code (`"rec:"`, `"opt:rec:"`, unions, nullable descriptors)
/// onto worklist `stk`.
[[nodiscard]] AlVal xa_rec_codes_push(auto c, auto stk) {
  if (al_truthy(xa_typ_rec_code_p(c))) {
    return al_cons(c, stk);
  } else if (al_is_str(c) && (al_len(c) >= int64_t{8}) && al_string_eq_at(c, int64_t{0}, "opt:rec:")) {
    return al_cons(al_sub(c, int64_t{4}, al_len(c)), stk);
  } else if (al_is_pair(c) && (al_eq(al_head(c), al_sym("or")) || al_eq(al_head(c), al_sym("or-inf")))) {
    if (al_truthy(xa_proper_list_p(al_tail(c)))) {
      return xa_rec_codes_push_list(al_tail(c), stk);
    } else {
      return stk;
    }
  } else if (al_is_pair(c) && al_eq(al_head(c), al_sym("opt"))) {
    const auto d = al_tail(c);
    if (al_is_pair(d) && al_is_null(al_tail(d)) && (!al_is_sym(al_head(d)))) {
      return xa_rec_codes_push(al_head(d), stk);
    } else {
      return xa_rec_codes_push(d, stk);
    }
  } else {
    return stk;
  }
}

/// `xa-rec-codes-push` over a list of mono codes.
[[nodiscard]] AlVal xa_rec_codes_push_list(auto cs, auto stk) {
  if (al_is_null(cs)) {
    return stk;
  } else {
    return xa_rec_codes_push_list(al_tail(cs), xa_rec_codes_push(al_head(cs), stk));
  }
}

/// Pushes the record codes of every field type of record code `c`.
[[nodiscard]] AlVal xa_rec_codes_push_fields(auto fields, auto stk) {
  if (al_is_null(fields)) {
    return stk;
  } else {
    return xa_rec_codes_push_fields(
      al_tail(fields),
      xa_rec_codes_push(xa_rec_field_code(al_nth(int64_t{2}, al_head(fields))), stk)
    );
  }
}

/// Closes a worklist of record codes under nested field records, returning the distinct codes in a set.
[[nodiscard]] AlVal xa_rec_codes_close(auto stk, auto seen) {
  if (al_is_null(stk)) {
    return seen;
  } else if (!(al_is_null(xa_sb_has_p(al_head(stk), seen)))) {
    return xa_rec_codes_close(al_tail(stk), seen);
  } else {
    return xa_rec_codes_close(
      xa_rec_codes_push_fields(xa_rec_code_fields(al_head(stk)), al_tail(stk)),
      xa_avl_put(al_head(stk), true, seen)
    );
  }
}

/// Pushes the record codes of every signature `(ptypes . rtype)` of the named functions.
[[nodiscard]] AlVal xa_rec_sig_codes(auto names, auto ft, auto stk) {
  if (al_is_null(names)) {
    return stk;
  } else {
    const auto hit = xa_sb_get_val(al_head(names), ft);
    return xa_rec_sig_codes(
      al_tail(names),
      ft,
      [&]() -> AlVal {
        if (al_is_pair(hit)) {
          return xa_rec_codes_push(
            al_tail(hit),
            al_if(al_truthy(xa_proper_list_p(al_head(hit))), [&]() { return xa_rec_codes_push_list(al_head(hit), stk); }, [&]() { return stk; })
          );
        } else {
          return stk;
        }
      }()
    );
  }
}

/// Inserts string `s` into sorted list `xs`.
[[nodiscard]] AlVal xa_rec_insert_str(auto s, auto xs, auto pre) {
  if (al_is_null(xs)) {
    return xa_rev_prepend(pre, al_list(s));
  } else if (al_truthy(xa_rec_str_lt(s, al_head(xs)))) {
    return xa_rev_prepend(pre, al_cons(s, xs));
  } else {
    return xa_rec_insert_str(s, al_tail(xs), al_cons(al_head(xs), pre));
  }
}

/// Sorts a list of strings.
[[nodiscard]] AlVal xa_rec_sort_strs(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return acc;
  } else {
    return xa_rec_sort_strs(al_tail(xs), xa_rec_insert_str(al_head(xs), acc, nullptr));
  }
}

/// Assigns unit-local predicate names to sorted codes: the default FNV name, with a `_2`, `_3` ... suffix when an
/// earlier code (in sorted order) already took it. Returns `(name-table . names-in-order)`.
[[nodiscard]] AlVal xa_rec_assign_names(auto codes, auto used, auto st, auto acc) {
  if (al_is_null(codes)) {
    return al_cons(st, al_reverse(acc));
  } else {
    const auto base = xa_rec_default_pred_name(al_head(codes));
    const auto nm = xa_rec_unique_name(base, used, int64_t{2});
    return xa_rec_assign_names(
      al_tail(codes),
      xa_avl_put(nm, true, used),
      xa_sb_put(al_cat(" ?recg:", al_head(codes)), nm, st),
      al_cons(nm, acc)
    );
  }
}

/// First of `base`, `base_2`, `base_3` ... not yet in `used`.
[[nodiscard]] AlVal xa_rec_unique_name(auto base, auto used, auto i) {
  const auto nm = al_if(al_equal(i, int64_t{2}), [&]() { return base; }, [&]() { return al_cat(base, al_cat("_", al_str((i - int64_t{1})))); });
  if (al_is_null(xa_sb_has_p(nm, used))) {
    return nm;
  } else {
    return xa_rec_unique_name(base, used, (i + int64_t{1}));
  }
}

/// Builds the predicate function records `(id arity (v) (guard))` of the codes, keyed by name into `funs`.
[[nodiscard]] AlVal xa_rec_pred_frecs(auto codes, auto names, auto cmod, auto funs, auto locs) {
  if (al_is_null(codes)) {
    return al_cons(funs, locs);
  } else {
    const auto frec = al_list(
      int64_t{0},
      int64_t{1},
      al_list(al_sym("v")),
      al_list(xa_rec_guard_ast(al_sym("v"), al_head(codes), al_sym("cmod"), cmod))
    );
    return xa_rec_pred_frecs(
      al_tail(codes),
      al_tail(names),
      cmod,
      xa_sb_put(al_head(names), frec, funs),
      xa_sb_put(al_head(names), true, locs)
    );
  }
}

/// Adds one pure, unit-local predicate definition `__xa_recg_<h>` per distinct record code reachable from the
/// unit's function signatures (struct constructors included), so record parameter, return and nested field
/// guards are single calls. Predicates take one untyped parameter, carry no capability and are never exported.
[[nodiscard]] AlVal xa_rec_cmod_add_preds(auto cmod) {
  const auto tt = xa_cmod_typtbl(cmod);
  const auto ft = al_if(al_is_null(tt), [&]() { return nullptr; }, [&]() { return al_head(tt); });
  const auto names = xa_cmod_xcmfunord(cmod);
  const auto stk = al_if(al_is_null(ft), [&]() { return nullptr; }, [&]() { return xa_rec_sig_codes(names, ft, nullptr); });
  if (al_is_null(stk)) {
    return cmod;
  } else {
    const auto set = xa_rec_codes_close(stk, nullptr);
    const auto codes = xa_rec_sort_strs(al_map_keys(set), nullptr);
    const auto st0 = al_if(al_is_null(tt), [&]() { return AlMap{}; }, [&]() { return al_head(al_tail(tt)); });
    const auto an = xa_rec_assign_names(
      codes,
      nullptr,
      al_if(al_is_null(st0), [&]() { return AlMap{}; }, [&]() { return st0; }),
      nullptr
    );
    const auto cmod1 = xa_cmod_set_typtbl(cmod, al_list(ft, al_head(an)));
    const auto fr = xa_rec_pred_frecs(
      codes,
      al_tail(an),
      cmod1,
      xa_cmod_xcmfuns(cmod1),
      xa_cmod_xcmlocals(cmod1)
    );
    const auto v = al_tail(al_tail(al_tail(cmod1)));
    return xa_cmod_with_v(
      cmod1,
      al_put(al_put(al_put(v, int64_t{0}, al_head(fr)), int64_t{1}, xa_append_fast(names, al_tail(an))), int64_t{15}, al_tail(fr))
    );
  }
}

/// Symbolic-length occurrences `(expr name nullable)` of the fields of record code `pt` read from `base` (Wave-T12
/// shared lengths across parameters and record fields). Nested records are walked with an explicit worklist; a
/// field below an optional key or a nullable record is read nil-tolerantly and is itself nullable.
[[nodiscard]] AlVal xa_rec_len_occs(auto base, auto pt) {
  if (al_truthy(xa_typ_rec_code_p(pt))) {
    return xa_rec_len_occs_loop(al_list(al_list(xa_rec_code_fields(pt), base, nullptr)), nullptr);
  } else if (al_is_str(pt) && (al_len(pt) >= int64_t{8}) && al_string_eq_at(pt, int64_t{0}, "opt:rec:")) {
    return xa_rec_len_occs_loop(
      al_list(al_list(xa_rec_code_fields(al_sub(pt, int64_t{4}, al_len(pt))), base, true)),
      nullptr
    );
  } else {
    return nullptr;
  }
}

/// Worker of `xa-rec-len-occs` over `(fields base ancestor-optional)` items.
[[nodiscard]] AlVal xa_rec_len_occs_loop(auto stk, auto acc) {
  if (al_is_null(stk)) {
    return al_reverse(acc);
  } else if (al_is_null(al_nth(int64_t{0}, al_head(stk)))) {
    return xa_rec_len_occs_loop(al_tail(stk), acc);
  } else {
    const auto it = al_head(stk);
    const auto f = al_head(al_nth(int64_t{0}, it));
    const auto base = al_nth(int64_t{1}, it);
    const auto anc = al_nth(int64_t{2}, it);
    const auto qk = al_list(al_sym("quote"), al_sym(al_head(f)));
    const auto rd = [&]() -> AlVal {
      if (al_truthy(anc)) {
        return al_list(
          al_sym("if"),
          al_list(al_sym("__xa_b_null"), base),
          nullptr,
          al_list(al_sym("__xa_b_map-get"), base, qk)
        );
      } else {
        return al_list(al_sym("__xa_b_map-get"), base, qk);
      }
    }();
    const auto fc = xa_rec_field_code(al_nth(int64_t{2}, f));
    const auto opt = al_or(
      anc,
      [&]() -> AlVal {
        return al_or(
          al_is_null(al_nth(int64_t{1}, f)),
          [&]() -> AlVal {
            return (al_is_str(fc) && (al_len(fc) >= int64_t{4}) && al_string_eq_at(fc, int64_t{0}, "opt:"));
          }
        );
      }
    );
    const auto rest = al_cons(al_list(al_tail(al_nth(int64_t{0}, it)), base, anc), al_tail(stk));
    const auto nm = xa_vecn_ptype_sym(fc);
    if (!al_is_null(nm)) {
      return xa_rec_len_occs_loop(rest, al_cons(al_list(rd, nm, opt), acc));
    } else if (al_truthy(xa_typ_rec_code_p(fc))) {
      return xa_rec_len_occs_loop(al_cons(al_list(xa_rec_code_fields(fc), rd, opt), rest), acc);
    } else if (al_is_str(fc) && (al_len(fc) >= int64_t{8}) && al_string_eq_at(fc, int64_t{0}, "opt:rec:")) {
      return xa_rec_len_occs_loop(
        al_cons(al_list(xa_rec_code_fields(al_sub(fc, int64_t{4}, al_len(fc))), rd, true), rest),
        acc
      );
    } else {
      return xa_rec_len_occs_loop(rest, acc);
    }
  }
}

/// Pushes a record form's items onto the vecn role-scan worklist: field types as value types, the row variable after
/// `&open` tagged `'row`, so one signature cannot use a header name both as a row variable and as a type.
[[nodiscard]] AlVal xa_rec_roles_push(auto items, auto rem) {
  if (al_is_null(al_is_pair(items))) {
    return rem;
  } else if (al_is_sym(al_head(items)) &&
    (!al_is_null(al_head(items))) &&
    al_equal(al_string_downcase(al_str(al_head(items))), "&open")) {
    if (al_is_pair(al_tail(items)) && al_is_sym(al_head(al_tail(items)))) {
      return al_cons(al_cons(al_head(al_tail(items)), al_sym("row")), rem);
    } else {
      return rem;
    }
  } else if (al_is_pair(al_head(items)) &&
    al_truthy(xa_proper_list_p(al_head(items))) &&
    al_is_pair(al_tail(al_head(items)))) {
    return xa_rec_roles_push(
      al_tail(items),
      al_cons(al_cons(xa_rec_list_last(al_head(items)), nullptr), rem)
    );
  } else {
    return xa_rec_roles_push(al_tail(items), rem);
  }
}

/// Last element of a non-empty proper list.
[[nodiscard]] AlVal xa_rec_list_last(auto xs) {
  if (al_is_null(al_tail(xs))) {
    return al_head(xs);
  } else {
    return xa_rec_list_last(al_tail(xs));
  }
}

/// Raises when a header name is used both as a row variable (`" row:<n>"` entries of the role scan) and as a value
/// type or a vector length in one signature.
[[nodiscard]] AlVal xa_rec_chk_row_roles(auto keys, auto lens, auto vals, auto fname) {
  if (al_is_null(keys)) {
    return true;
  } else if ((al_len(al_head(keys)) >= int64_t{5}) &&
    al_string_eq_at(al_head(keys), int64_t{0}, " row:")) {
    const auto nm = al_sub(al_head(keys), int64_t{5}, al_len(al_head(keys)));
    if (al_truthy(xa_sb_has_p(nm, vals)) || al_truthy(xa_sb_has_p(nm, lens))) {
      throw std::runtime_error(al_str(al_cat("Type error in ", al_cat(al_str(fname), al_cat(": ", al_cat(nm, " cannot be both a row variable and a type"))))));
    } else {
      return xa_rec_chk_row_roles(al_tail(keys), lens, vals, fname);
    }
  } else {
    return xa_rec_chk_row_roles(al_tail(keys), lens, vals, fname);
  }
}

/// Bounded scan for a `record` / `!record` head anywhere in the forms, the fast-path gate of the record hooks
/// (like `xa-ta-has-alias-p` for aliases); past the node budget it answers t, which only costs speed.
[[nodiscard]] AlVal xa_rec_forms_use_p(auto forms) {
  return xa_rec_forms_use_loop(al_list(forms), int64_t{0});
}

/// Worker of `xa-rec-forms-use-p`.
[[nodiscard]] AlVal xa_rec_forms_use_loop(auto stk, auto n) {
  if (al_is_null(stk)) {
    return nullptr;
  } else if (n > int64_t{2000000}) {
    return true;
  } else {
    const auto x = al_head(stk);
    if (al_is_sym(x) && (!al_is_null(x))) {
      if (al_truthy(xa_str_in(al_string_downcase(al_str(x)), "record", "!record", "&record"))) {
        return true;
      } else {
        return xa_rec_forms_use_loop(al_tail(stk), (n + int64_t{1}));
      }
    } else if (al_is_pair(x)) {
      return xa_rec_forms_use_loop(
        al_cons(al_head(x), al_cons(al_tail(x), al_tail(stk))),
        (n + int64_t{1})
      );
    } else {
      return xa_rec_forms_use_loop(al_tail(stk), (n + int64_t{1}));
    }
  }
}

/// True for a quoted keyword literal `':k`, the only key spelling record literal inference accepts.
[[nodiscard]] AlVal xa_rec_kw_lit_p(auto x) {
  return al_and(
    al_is_pair(x),
    [&]() -> AlVal {
      return al_and(
        xa_rec_sym_is_p(al_head(x), "quote"),
        [&]() -> AlVal {
          return (al_is_pair(al_tail(x)) &&
            al_is_null(al_tail(al_tail(x))) &&
            (!(al_is_null(xa_rec_kw_name(al_nth(int64_t{1}, x))))));
        }
      );
    }
  );
}

/// True for an expanded keyword-key map literal step `(map-put m ':k v)` (the reader expands `(map ':k v ...)` into
/// a `map-put` chain), so the pre-scans route the unit through the generic checker that infers literal records.
[[nodiscard]] AlVal xa_rec_kw_put_p(auto hn, auto args) {
  return al_and(
    al_equal(hn, "map-put"),
    [&]() -> AlVal {
      return al_and(
        al_is_pair(args),
        [&]() -> AlVal {
          return al_and(
            al_is_pair(al_tail(args)),
            [&]() -> AlVal {
              return xa_rec_kw_lit_p(al_nth(int64_t{1}, args));
            }
          );
        }
      );
    }
  );
}

/// Rejects a declared type name that starts with a space: `|...|` symbols can spell one, and names starting with
/// `" rec"` are reserved for the checker's record encoding.
[[nodiscard]] AlVal xa_rec_chk_decl_name(auto nm) {
  if (al_is_str(nm) && (al_len(nm) > int64_t{0}) && al_equal(al_at_c<0>(nm), int64_t{32})) {
    throw std::runtime_error(al_str(al_cat("Type error: type name |", al_cat(nm, "| is reserved: names may not start with a space"))));
  } else {
    return true;
  }
}

/// Raw field types of a record form, in canonical order (used by the surface walkers).
[[nodiscard]] AlVal xa_rec_raw_field_types(auto typ) {
  return xa_rec_raw_field_types_loop(xa_rec_p_fields(xa_rec_parse(typ)), nullptr);
}

/// Worker of `xa-rec-raw-field-types`.
[[nodiscard]] AlVal xa_rec_raw_field_types_loop(auto fields, auto acc) {
  if (al_is_null(fields)) {
    return al_reverse(acc);
  } else {
    return xa_rec_raw_field_types_loop(
      al_tail(fields),
      al_cons(al_nth(int64_t{2}, al_head(fields)), acc)
    );
  }
}

/// Interface spelling of a raw type: every record form inside it gets its fields sorted by key (row variable and
/// field spellings kept), so reordering a record's fields in the source leaves the export interface text unchanged.
[[nodiscard]] AlVal xa_rec_sort_raw(auto typ) {
  if (al_truthy(xa_rec_type_p(typ))) {
    const auto pr = xa_rec_parse(typ);
    return al_cons(al_head(typ), xa_append_fast(
      xa_rec_sort_raw_fields(xa_rec_p_fields(pr), nullptr),
      [&]() -> AlVal {
        if (!al_is_null(xa_rec_p_row(pr))) {
          return al_list(al_sym("&open"), al_sym(xa_rec_p_row(pr)));
        } else if (al_truthy(xa_rec_p_open(pr))) {
          return al_list(al_sym("&open"));
        } else {
          return nullptr;
        }
      }()
    ));
  } else if (al_is_pair(typ) &&
    al_truthy(xa_proper_list_p(typ)) &&
    (!(al_truthy(xa_rec_sym_is_p(al_head(typ), "quote"))))) {
    return xa_rec_sort_raw_list(typ, nullptr);
  } else {
    return typ;
  }
}

/// Maps `xa-rec-sort-raw` over a type application.
[[nodiscard]] AlVal xa_rec_sort_raw_list(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    return xa_rec_sort_raw_list(al_tail(xs), al_cons(xa_rec_sort_raw(al_head(xs)), acc));
  }
}

/// Sorted raw field entries of a parsed record.
[[nodiscard]] AlVal xa_rec_sort_raw_fields(auto fields, auto acc) {
  if (al_is_null(fields)) {
    return al_reverse(acc);
  } else {
    const auto f = al_head(fields);
    const auto k = al_sym(al_head(f));
    const auto rt = xa_rec_sort_raw(al_nth(int64_t{2}, f));
    return xa_rec_sort_raw_fields(
      al_tail(fields),
      al_cons(al_if(al_truthy(al_nth(int64_t{1}, f)), [&]() { return al_list(k, rt); }, [&]() { return al_list(k, al_sym(":opt"), rt); }), acc)
    );
  }
}

/// Interface parameter list with record types in sorted spelling (`xa-rec-sort-raw`); markers kept verbatim.
[[nodiscard]] AlVal xa_rec_sort_raw_params(auto ps, auto acc) {
  if (al_is_null(ps)) {
    return al_reverse(acc);
  } else if (al_is_null(al_is_pair(ps))) {
    return xa_rev_prepend(acc, ps);
  } else if (al_is_pair(al_head(ps)) && al_is_pair(al_tail(al_head(ps)))) {
    return xa_rec_sort_raw_params(
      al_tail(ps),
      al_cons(al_cons(al_head(al_head(ps)), al_cons(xa_rec_sort_raw(al_nth(int64_t{1}, al_head(ps))), al_tail(al_tail(al_head(ps))))), acc)
    );
  } else {
    return xa_rec_sort_raw_params(al_tail(ps), al_cons(al_head(ps), acc));
  }
}

/// Collects the unit's record-valued aliases `(type Name (record ...))` (and plain aliases of them) into a table
/// name -> record form, so the refinement desugar can read a parameter typed `Config` as its record. A
/// parameterized alias `(type (Cfg a) T)` records `(" ?palias" params T)`, instantiated at each `(Cfg X)` use.
[[nodiscard]] AlVal xa_rec_collect_aliases(auto forms, auto acc) {
  if (al_is_null(forms)) {
    return acc;
  } else {
    const auto f = al_head(forms);
    if (al_is_pair(f) &&
      al_is_sym(al_head(f)) &&
      al_equal(al_string_downcase(al_str(al_head(f))), "type") &&
      al_truthy(xa_proper_list_p(f)) &&
      al_equal(xa_list_len(f), int64_t{3})) {
      return xa_rec_collect_aliases(
        al_tail(forms),
        xa_rec_alias_entry(al_nth(int64_t{1}, f), al_nth(int64_t{2}, f), acc)
      );
    } else {
      return xa_rec_collect_aliases(al_tail(forms), acc);
    }
  }
}

/// Adds one `type` declaration (header `hdr`, target `tgt`) to the record alias table when it can denote a
/// record: a plain alias of a record form or a name, or a parameterized alias of a record form, name or application.
[[nodiscard]] AlVal xa_rec_alias_entry(auto hdr, auto tgt, auto acc) {
  if (al_is_sym(hdr) &&
    (!al_is_null(hdr)) &&
    (al_truthy(xa_rec_type_p(tgt)) || (al_is_sym(tgt) && (!al_is_null(tgt))))) {
    return xa_avl_put(al_string_downcase(al_str(hdr)), tgt, acc);
  } else if (al_is_pair(hdr) &&
    al_truthy(xa_proper_list_p(hdr)) &&
    al_is_sym(al_head(hdr)) &&
    (!al_is_null(al_head(hdr))) &&
    al_is_pair(al_tail(hdr)) &&
    (al_truthy(xa_rec_type_p(tgt)) ||
      (al_is_sym(tgt) && (!al_is_null(tgt))) ||
      (al_is_pair(tgt) && al_truthy(xa_proper_list_p(tgt))))) {
    return xa_avl_put(
      al_string_downcase(al_str(al_head(hdr))),
      al_list(" ?palias", xa_rec_hdr_params(al_tail(hdr), nullptr), tgt),
      acc
    );
  } else {
    return acc;
  }
}

/// Lowercased parameter names of a parameterized alias header (a constrained `(a Trait)` parameter by its name).
[[nodiscard]] AlVal xa_rec_hdr_params(auto ps, auto acc) {
  if (al_is_null(al_is_pair(ps))) {
    return al_reverse(acc);
  } else if (al_is_pair(al_head(ps)) && al_is_sym(al_head(al_head(ps)))) {
    return xa_rec_hdr_params(
      al_tail(ps),
      al_cons(al_string_downcase(al_str(al_head(al_head(ps)))), acc)
    );
  } else if (al_is_sym(al_head(ps))) {
    return xa_rec_hdr_params(al_tail(ps), al_cons(al_string_downcase(al_str(al_head(ps))), acc));
  } else {
    return xa_rec_hdr_params(al_tail(ps), al_cons("", acc));
  }
}

/// Record form a raw annotation denotes for refinement purposes: the form itself, or the target of a
/// record-valued alias; nil otherwise.
[[nodiscard]] AlVal xa_rec_refine_target(auto rawt, auto ratab) {
  return xa_rec_refine_target_loop(rawt, ratab, int64_t{0});
}

/// Follows plain alias chains (`(type Cfg2 Cfg1)`) and parameterized alias applications (`(Cfg str)`, its
/// parameters substituted) up to 16 hops to the record form they name, else nil.
[[nodiscard]] AlVal xa_rec_refine_target_loop(auto x, auto ratab, auto n) {
  if (al_truthy(xa_rec_type_p(x))) {
    return x;
  } else if (al_is_null(ratab) || (n >= int64_t{16})) {
    return nullptr;
  } else if (al_is_sym(x) && (!al_is_null(x))) {
    const auto e = xa_sb_get_val(al_string_downcase(al_str(x)), ratab);
    if (al_truthy(xa_rec_palias_p(e))) {
      return nullptr;
    } else {
      return xa_rec_refine_target_loop(e, ratab, (n + int64_t{1}));
    }
  } else if (al_is_pair(x) &&
    al_truthy(xa_proper_list_p(x)) &&
    al_is_sym(al_head(x)) &&
    (!al_is_null(al_head(x)))) {
    return xa_rec_refine_target_loop(
      xa_rec_palias_app(
        xa_sb_get_val(al_string_downcase(al_str(al_head(x))), ratab),
        al_tail(x)
      ),
      ratab,
      (n + int64_t{1})
    );
  } else {
    return nullptr;
  }
}

/// True for a parameterized alias entry of the record alias table.
[[nodiscard]] AlVal xa_rec_palias_p(auto e) {
  return (al_is_pair(e) && al_equal(al_head(e), " ?palias"));
}

/// Body of parameterized alias entry `e` instantiated with type arguments `args`, or nil when `e` is no such
/// entry or the arity differs.
[[nodiscard]] AlVal xa_rec_palias_app(auto e, auto args) {
  if (al_truthy(xa_rec_palias_p(e)) &&
    al_equal(xa_list_len(al_nth(int64_t{1}, e)), xa_list_len(args))) {
    return xa_rec_psubst(
      al_nth(int64_t{2}, e),
      xa_rec_zip_env(al_nth(int64_t{1}, e), args, nullptr)
    );
  } else {
    return nullptr;
  }
}

/// Lookup table parameter name -> type argument.
[[nodiscard]] AlVal xa_rec_zip_env(auto ps, auto args, auto acc) {
  if (al_is_null(ps) || al_is_null(args)) {
    return acc;
  } else {
    return xa_rec_zip_env(al_tail(ps), al_tail(args), xa_avl_put(al_head(ps), al_head(args), acc));
  }
}

/// Raw type `x` with every parameter symbol bound in `env` replaced by its argument (a row name after `&open`
/// stays verbatim, so the record form always parses).
[[nodiscard]] AlVal xa_rec_psubst(auto x, auto env) {
  if (al_is_sym(x) &&
    (!al_is_null(x)) &&
    (!(al_eq(x, true))) &&
    (!(al_is_null(xa_sb_has_p(al_string_downcase(al_str(x)), env))))) {
    return xa_sb_get_val(al_string_downcase(al_str(x)), env);
  } else if (al_is_pair(x) && al_truthy(xa_proper_list_p(x))) {
    return xa_rec_psubst_list(x, env, nullptr);
  } else {
    return x;
  }
}

/// Maps `xa-rec-psubst` over the elements of a raw type application.
[[nodiscard]] AlVal xa_rec_psubst_list(auto xs, auto env, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else if (al_truthy(xa_rec_sym_is_p(al_head(xs), "&open"))) {
    return xa_rev_prepend(acc, xs);
  } else {
    return xa_rec_psubst_list(al_tail(xs), env, al_cons(xa_rec_psubst(al_head(xs), env), acc));
  }
}

/// Base spelling of a raw type for the record refinement lowering: an inline refinement `(i64 p (> p 0))` on a
/// record field (at any record depth, also under `(? ...)`) is replaced by its base, its predicate going to the
/// synthesized contract; every other type is kept verbatim.
[[nodiscard]] AlVal xa_rec_strip_ref(auto typ, auto tnames, auto tpset) {
  const auto uw = xa_ref_unwrap_opt(typ, int64_t{0});
  if (al_equal(al_tail(uw), int64_t{0})) {
    return xa_rec_strip_ref_core(typ, tnames, tpset);
  } else {
    return xa_ref_rewrap_opt(xa_rec_strip_ref_core(al_head(uw), tnames, tpset), al_tail(uw));
  }
}

/// `xa-rec-strip-ref` of a type with its `(? ...)` wrappers already peeled.
[[nodiscard]] AlVal xa_rec_strip_ref_core(auto typ, auto tnames, auto tpset) {
  if (al_truthy(xa_rec_type_p(typ))) {
    return al_cons(al_head(typ), xa_rec_strip_ref_items(al_tail(typ), tnames, tpset, nullptr));
  } else if (!(al_is_null(xa_ref_ctr_parts(typ, tnames)))) {
    return xa_ref_ctr_strip(typ, tnames, tpset);
  } else if (al_equal(xa_ref_spec_kind(typ, tnames, tpset), int64_t{2})) {
    return al_head(typ);
  } else {
    return typ;
  }
}

/// Strips the field types of a record form's items (`(:k T)`, `(:k :opt T)`), keeping `&open` and its row.
[[nodiscard]] AlVal xa_rec_strip_ref_items(auto items, auto tnames, auto tpset, auto acc) {
  if (al_is_null(al_is_pair(items))) {
    return xa_rev_prepend(acc, items);
  } else if (al_truthy(xa_rec_sym_is_p(al_head(items), "&open"))) {
    return xa_rev_prepend(acc, items);
  } else if (al_is_pair(al_head(items)) &&
    al_truthy(xa_proper_list_p(al_head(items))) &&
    al_equal(xa_list_len(al_head(items)), int64_t{2})) {
    return xa_rec_strip_ref_items(
      al_tail(items),
      tnames,
      tpset,
      al_cons(al_list(
        al_head(al_head(items)),
        xa_rec_strip_ref(al_nth(int64_t{1}, al_head(items)), tnames, tpset)
      ), acc)
    );
  } else if (al_is_pair(al_head(items)) &&
    al_truthy(xa_proper_list_p(al_head(items))) &&
    al_equal(xa_list_len(al_head(items)), int64_t{3})) {
    return xa_rec_strip_ref_items(
      al_tail(items),
      tnames,
      tpset,
      al_cons(al_list(
        al_head(al_head(items)),
        al_nth(int64_t{1}, al_head(items)),
        xa_rec_strip_ref(al_nth(int64_t{2}, al_head(items)), tnames, tpset)
      ), acc)
    );
  } else {
    return xa_rec_strip_ref_items(al_tail(items), tnames, tpset, al_cons(al_head(items), acc));
  }
}

/// Fresh local naming a field read below value `to`: distinct from every enclosing one (it extends `to`'s own
/// name), so a nested `null` / `has` test narrows a variable, never a `map-get` expression.
[[nodiscard]] AlVal xa_rec_rf_var(auto to) {
  if (al_is_sym(to) && (!al_is_null(to)) && al_truthy(xa_ref_prefix_p(al_str(to), "__xa_rf"))) {
    return al_sym(al_cat(al_str(to), "_"));
  } else {
    return al_sym("__xa_rf");
  }
}

/// Conjoins the field predicates of a record over local `to`. Each field is read with the shadow-proof
/// `__xa_b_map-get` into a fresh `let` local the field predicate tests; an optional field only checks when its
/// key is present (`(or (not (__xa_b_map-has to ...)) pred)`, which narrows `to`), so an absent field never traps.
[[nodiscard]] AlVal xa_rec_refine_fields(auto fields, auto to, auto rtab, auto tnames, auto tpset, auto ctx, auto ratab, auto depth, auto acc) {
  if (al_is_null(fields)) {
    return acc;
  } else {
    const auto f = al_head(fields);
    const auto qk = al_list(al_sym("quote"), al_sym(al_head(f)));
    const auto v = xa_rec_rf_var(to);
    const auto p0 = xa_rec_refine_one(al_nth(int64_t{2}, f), v, rtab, tnames, tpset, ctx, ratab, depth);
    const auto p = [&]() -> AlVal {
      if (al_is_null(p0)) {
        return nullptr;
      } else {
        return al_list(
          al_sym("let"),
          al_list(al_list(v, al_list(al_sym("__xa_b_map-get"), to, qk))),
          p0
        );
      }
    }();
    const auto gp = [&]() -> AlVal {
      if (al_list_empty(p)) {
        return nullptr;
      } else if (al_truthy(al_nth(int64_t{1}, f))) {
        return p;
      } else {
        return al_list(
          al_sym("or"),
          al_list(al_sym("__xa_b_not"), al_list(al_sym("__xa_b_map-has"), to, qk)),
          p
        );
      }
    }();
    return xa_rec_refine_fields(
      al_tail(fields),
      to,
      rtab,
      tnames,
      tpset,
      ctx,
      ratab,
      depth,
      xa_ref_conj(acc, gp)
    );
  }
}

/// Predicate a field type contributes over `to`: a nested record recurses (bounded by the depth limit), any
/// other type goes through the ordinary refinement split `xa-ref-type-pred`.
[[nodiscard]] AlVal xa_rec_refine_one(auto ftype, auto to, auto rtab, auto tnames, auto tpset, auto ctx, auto ratab, auto depth) {
  const auto rt = xa_rec_refine_target(ftype, ratab);
  if (!al_is_null(rt)) {
    [[maybe_unused]] const auto _d = xa_rec_chk_depth((depth + int64_t{1}));
    return xa_rec_refine_fields(
      xa_rec_p_fields(xa_rec_parse(rt)),
      to,
      rtab,
      tnames,
      tpset,
      ctx,
      ratab,
      (depth + int64_t{1}),
      nullptr
    );
  } else {
    const auto r = xa_ref_type_pred(ftype, to, rtab, tnames, tpset, ctx);
    if (al_is_null(r)) {
      return nullptr;
    } else {
      return al_tail(r);
    }
  }
}

/// Binder contract of a record-typed parameter or return (`(base . pred)`), or nil when no field is refined (or the
/// name is a generic type parameter of `tpset`, which shadows a record alias of the same spelling);
/// the base type keeps its spelling with inline field refinements stripped (`xa-rec-strip-ref`), and alias
/// expansion reduces refined field aliases to their base later.
[[nodiscard]] AlVal xa_rec_refine_pred(auto rawt, auto to, auto rtab, auto tnames, auto tpset, auto ctx, auto ratab) {
  const auto rt = xa_ref_recal_tgt(rawt, ratab, tpset);
  if (al_is_null(rt)) {
    return nullptr;
  } else {
    const auto p = xa_rec_refine_fields(
      xa_rec_p_fields(xa_rec_parse(rt)),
      to,
      rtab,
      tnames,
      tpset,
      ctx,
      ratab,
      int64_t{1},
      nullptr
    );
    if (al_is_null(p)) {
      return nullptr;
    } else {
      return al_cons(xa_rec_strip_ref(rawt, tnames, tpset), p);
    }
  }
}

/// True when a record type (directly, under `(? ...)`, or nested in a field) has a field type that may be an
/// inline refinement spec (a list of 3+ items), so the refinement desugar's shallow scan runs on its unit.
[[nodiscard]] AlVal xa_rec_ref_scan_p(auto typ) {
  return xa_rec_ref_scan_loop(al_list(typ), int64_t{0});
}

/// Worklist worker of `xa-rec-ref-scan-p`, bounded by a node budget.
[[nodiscard]] AlVal xa_rec_ref_scan_loop(auto stk, auto n) {
  if (al_is_null(stk) || (n > int64_t{4096})) {
    return nullptr;
  } else {
    const auto x = al_head(stk);
    if (al_truthy(xa_rec_type_p(x))) {
      return xa_rec_ref_scan_loop(xa_rec_ref_scan_items(al_tail(x), al_tail(stk)), (n + int64_t{1}));
    } else if (al_is_pair(x) &&
      al_truthy(xa_proper_list_p(x)) &&
      al_equal(xa_list_len(x), int64_t{2}) &&
      al_truthy(xa_rec_sym_is_p(al_head(x), "?"))) {
      return xa_rec_ref_scan_loop(al_cons(al_nth(int64_t{1}, x), al_tail(stk)), (n + int64_t{1}));
    } else if ((n > int64_t{0}) && al_truthy(xa_ref_spec_maybe_p(x))) {
      return true;
    } else {
      return xa_rec_ref_scan_loop(al_tail(stk), (n + int64_t{1}));
    }
  }
}

/// Pushes the field type of every `(:k T)` / `(:k :opt T)` item of a record form onto `stk`.
[[nodiscard]] AlVal xa_rec_ref_scan_items(auto items, auto stk) {
  if (al_is_null(al_is_pair(items))) {
    return stk;
  } else if (al_is_pair(al_head(items)) &&
    al_truthy(xa_proper_list_p(al_head(items))) &&
    (xa_list_len(al_head(items)) >= int64_t{2})) {
    return xa_rec_ref_scan_items(al_tail(items), al_cons(al_head(al_reverse(al_head(items))), stk));
  } else {
    return xa_rec_ref_scan_items(al_tail(items), stk);
  }
}

/// Body-wrapping guard `g` of record-typed parameter `p` prefixed by an inline `mapp` test: the predicate call proves
/// nothing to AIR lowering, while the `mapp` conjunct refines `p` to kind `map` for the whole guarded body, so every
/// `get`/`put` on the parameter takes the inline HAMT path. Any other guard is returned unchanged.
[[nodiscard]] AlVal xa_rec_param_guard_refine(auto p, auto pt, auto g) {
  if ((!al_is_null(g)) && al_truthy(xa_typ_rec_code_p(pt))) {
    return al_list(al_sym("and"), al_list(al_sym("__xa_b_mapp"), p), g);
  } else {
    return g;
  }
}

/// True for a closed-world record kind (see `xa-air-l-cw-*`): `(M "<canon>")` for a value that passed, or provably
/// satisfies, the record predicate of canonical text `canon`, or `(L (key . kind) ...)` for a map built by a literal
/// `(map)` / keyword `map-put` chain holding exactly those distinct keys. Both are maps; a guard is never `L`.
[[nodiscard]] AlVal xa_rec_cw_k_p(auto k) {
  return (al_is_pair(k) && (al_eq(al_head(k), al_sym("m")) || al_eq(al_head(k), al_sym("l"))));
}

/// Closed-world kind every value passing the record field guard of field type code `fc` has (mirroring
/// `xa-rec-field-guard`): `'any` when the field has no guard, the AIR kind of a primitive guard, `(M canon)` for a
/// nested record, `(O . k)` for a nullable one, and `'none` (never provable) for every other code. `num`/`number` stay
/// `'none`: a user `Num`/`Number` struct, ADT or alias may shadow them, and the field guard then checks that type.
[[nodiscard]] AlVal xa_rec_cw_fkind(auto fc) {
  if (al_is_str(fc) && (al_len(fc) >= int64_t{5}) && al_string_eq_at(fc, int64_t{0}, "opt:")) {
    const auto ik = xa_rec_cw_fkind_nonopt(xa_air_l_strip_opt_pfx(fc));
    if (al_eq(ik, al_sym("any")) || al_eq(ik, al_sym("none")) || al_equal(ik, "list")) {
      return ik;
    } else {
      return al_cons(al_sym("o"), ik);
    }
  } else {
    return xa_rec_cw_fkind_nonopt(fc);
  }
}

/// `xa-rec-cw-fkind` of a code without an `opt:` prefix.
[[nodiscard]] AlVal xa_rec_cw_fkind_nonopt(auto fc) {
  if (al_equal(fc, int64_t{0}) || al_is_null(fc) || al_equal(fc, "bool")) {
    return al_sym("any");
  } else if (al_equal(fc, int64_t{1})) {
    return "fix";
  } else if (al_truthy(xa_typ_rec_code_p(fc))) {
    return al_list(al_sym("m"), xa_rec_code_canon(fc));
  } else if (!al_is_str(fc)) {
    return al_sym("none");
  } else if (al_truthy(xa_air_l_cmod_in_str_list_p(
    fc,
    al_list(
      "i64",
      "int",
      "integer",
      "f64",
      "str",
      "sym",
      "pair",
      "list",
      "map",
      "fn",
      "i64-vec",
      "f64-vec",
      "f32-vec",
      "i32-vec",
      "u8-vec"
    )
  ))) {
    return xa_air_l_guard_kind_sym(fc);
  } else {
    return al_sym("none");
  }
}

/// Closed-world field table `(open-p (key required-p fkind) ...)` of a record's canonical text.
[[nodiscard]] AlVal xa_rec_cw_fields(auto canon) {
  const auto pr = xa_rec_code_parse(al_cat("rec:", canon));
  return al_cons(xa_rec_p_open(pr), xa_rec_cw_fields_loop(xa_rec_p_fields(pr), nullptr));
}

/// Worker of `xa-rec-cw-fields` over parsed `(key req canonT)` fields.
[[nodiscard]] AlVal xa_rec_cw_fields_loop(auto fs, auto acc) {
  if (al_is_null(fs)) {
    return al_reverse(acc);
  } else {
    const auto f = al_head(fs);
    return xa_rec_cw_fields_loop(
      al_tail(fs),
      al_cons(al_list(
        al_head(f),
        al_nth(int64_t{1}, f),
        xa_rec_cw_fkind(xa_rec_field_code(al_nth(int64_t{2}, f)))
      ), acc)
    );
  }
}

/// True when a value of kind `vk` passes a field guard of closed-world kind `fk`.
[[nodiscard]] AlVal xa_rec_cw_val_ok_p(auto vk, auto fk) {
  if (al_eq(fk, al_sym("any"))) {
    return true;
  } else if (al_eq(fk, al_sym("none"))) {
    return nullptr;
  } else {
    return xa_air_l_cw_sat_p(vk, fk);
  }
}

/// Entry `(key . kind)` of key `k` in a literal kind's entry list, else nil.
[[nodiscard]] AlVal xa_rec_cw_ent(auto k, auto ents) {
  if (al_is_null(ents)) {
    return nullptr;
  } else if (al_equal(al_head(al_head(ents)), k)) {
    return al_head(ents);
  } else {
    return xa_rec_cw_ent(k, al_tail(ents));
  }
}

/// Field `(key req fkind)` of key `k` in a closed-world field list, else nil.
[[nodiscard]] AlVal xa_rec_cw_field(auto k, auto fs) {
  if (al_is_null(fs)) {
    return nullptr;
  } else if (al_equal(al_head(al_head(fs)), k)) {
    return al_head(fs);
  } else {
    return xa_rec_cw_field(k, al_tail(fs));
  }
}

/// True when the literal entries `ents` satisfy every field of `fs`: a required field present, and each present field's
/// value kind passing its guard.
[[nodiscard]] AlVal xa_rec_cw_lit_fields_ok_p(auto fs, auto ents) {
  if (al_is_null(fs)) {
    return true;
  } else {
    const auto f = al_head(fs);
    const auto hit = xa_rec_cw_ent(al_head(f), ents);
    if (al_is_null(hit)) {
      if (al_truthy(al_nth(int64_t{1}, f))) {
        return nullptr;
      } else {
        return xa_rec_cw_lit_fields_ok_p(al_tail(fs), ents);
      }
    } else if (al_truthy(xa_rec_cw_val_ok_p(al_tail(hit), al_nth(int64_t{2}, f)))) {
      return xa_rec_cw_lit_fields_ok_p(al_tail(fs), ents);
    } else {
      return nullptr;
    }
  }
}

/// True when every literal key is a declared field (the exactness a closed record's predicate checks).
[[nodiscard]] AlVal xa_rec_cw_lit_keys_in_p(auto ents, auto fs) {
  if (al_is_null(ents)) {
    return true;
  } else if (al_is_null(xa_rec_cw_field(al_head(al_head(ents)), fs))) {
    return nullptr;
  } else {
    return xa_rec_cw_lit_keys_in_p(al_tail(ents), fs);
  }
}

/// True when every map of literal kind `lk` passes the record predicate of `canon`.
[[nodiscard]] AlVal xa_rec_cw_lit_sat_p(auto lk, auto canon) {
  const auto tb = xa_rec_cw_fields(canon);
  return al_and(
    xa_rec_cw_lit_fields_ok_p(al_tail(tb), al_tail(lk)),
    [&]() -> AlVal {
      return al_or(
        al_head(tb),
        [&]() -> AlVal {
          return xa_rec_cw_lit_keys_in_p(al_tail(lk), al_tail(tb));
        }
      );
    }
  );
}

/// True when every value of kind `k` passes record guard kind `g` (`(M canon)`): the same canonical record, or a literal
/// satisfying it. Distinct canonical texts are never related, so any other shape keeps its guard.
[[nodiscard]] AlVal xa_rec_cw_sat_p(auto k, auto g) {
  if (al_equal(k, g)) {
    return true;
  } else if (!(al_eq(al_head(g), al_sym("m")))) {
    return nullptr;
  } else if (al_is_pair(k) && al_eq(al_head(k), al_sym("l"))) {
    return xa_rec_cw_lit_sat_p(k, al_nth(int64_t{1}, g));
  } else {
    return nullptr;
  }
}

/// Upper bound of two closed-world kinds at least one of which is a record kind: a literal joins the record it
/// satisfies, and every other mix widens to plain `map` (joined on with the other side).
[[nodiscard]] AlVal xa_rec_cw_join_any(auto a, auto b) {
  if (!al_truthy(xa_rec_cw_k_p(b))) {
    return xa_air_l_cw_join_nonopt("map", b);
  } else if (!al_truthy(xa_rec_cw_k_p(a))) {
    return xa_air_l_cw_join_nonopt(a, "map");
  } else if (al_equal(a, b)) {
    return a;
  } else if (al_eq(al_head(a), al_sym("m")) &&
    al_eq(al_head(b), al_sym("l")) &&
    al_truthy(xa_rec_cw_lit_sat_p(b, al_nth(int64_t{1}, a)))) {
    return a;
  } else if (al_eq(al_head(b), al_sym("m")) &&
    al_eq(al_head(a), al_sym("l")) &&
    al_truthy(xa_rec_cw_lit_sat_p(a, al_nth(int64_t{1}, b)))) {
    return b;
  } else {
    return "map";
  }
}

/// Keyword name of a quoted keyword literal argument AST (`':k` -> `":k"`), else nil.
[[nodiscard]] AlVal xa_rec_cw_qkey(auto x) {
  if (al_truthy(xa_rec_kw_lit_p(x))) {
    return xa_rec_kw_name(al_nth(int64_t{1}, x));
  } else {
    return nullptr;
  }
}

/// Closed-world frame of a builtin call: `(rput key bn)` for `put`/`map-put` with a quoted keyword key, `(rget key bn)`
/// for a 2-argument `get`/`map-get` with one, `(rlit keys)` for a keyword-keyed `map` literal (or the empty
/// `(make-map)` its sugar expands from), else `(bi bn argc)`.
[[nodiscard]] AlVal xa_rec_cw_bi_frame(auto bn, auto args, auto argc) {
  if (al_equal(argc, int64_t{3}) &&
    (al_equal(bn, "put") || al_equal(bn, "map-put")) &&
    (!(al_is_null(xa_rec_cw_qkey(al_nth(int64_t{1}, args)))))) {
    return al_list(al_sym("rput"), xa_rec_cw_qkey(al_nth(int64_t{1}, args)), bn);
  } else if (al_equal(argc, int64_t{2}) &&
    (al_equal(bn, "get") || al_equal(bn, "map-get")) &&
    (!(al_is_null(xa_rec_cw_qkey(al_nth(int64_t{1}, args)))))) {
    return al_list(al_sym("rget"), xa_rec_cw_qkey(al_nth(int64_t{1}, args)), bn);
  } else if (al_equal(argc, int64_t{0}) && al_equal(bn, "make-map")) {
    return al_list(al_sym("rlit"), nullptr);
  } else if (al_equal(bn, "map") && (!(al_eq(xa_rec_cw_lit_keys(args, nullptr), al_sym("bad"))))) {
    return al_list(al_sym("rlit"), xa_rec_cw_lit_keys(args, nullptr));
  } else {
    const auto vf = xa_vlin_sv_cw_frame(bn, args, argc);
    if (al_is_null(vf)) {
      return al_list(al_sym("bi"), bn, argc);
    } else {
      return vf;
    }
  }
}

/// Keys of a `(map ':k1 v1 ...)` literal's argument ASTs in order, or `'bad` unless every key is a quoted keyword and
/// the arguments pair up.
[[nodiscard]] AlVal xa_rec_cw_lit_keys(auto args, auto acc) {
  if (al_is_null(args)) {
    return al_reverse(acc);
  } else if ((!al_is_pair(args)) ||
    (!al_is_pair(al_tail(args))) ||
    al_is_null(xa_rec_cw_qkey(al_head(args)))) {
    return al_sym("bad");
  } else {
    return xa_rec_cw_lit_keys(al_tail(al_tail(args)), al_cons(xa_rec_cw_qkey(al_head(args)), acc));
  }
}

/// Literal kind of the entries `keys` with value kinds at the odd positions of `kinds` (push order), inserted in order
/// like the `map-put` chain the literal lowers to, so a repeated key keeps its last value.
[[nodiscard]] AlVal xa_rec_cw_lit_kind(auto keys, auto kinds, auto ents) {
  if (al_is_null(keys) || (!al_is_pair(kinds)) || (!al_is_pair(al_tail(kinds)))) {
    return al_cons(al_sym("l"), ents);
  } else {
    return xa_rec_cw_lit_kind(
      al_tail(keys),
      al_tail(al_tail(kinds)),
      xa_append_fast(
        xa_rec_cw_drop_ent(al_head(keys), ents, nullptr),
        al_list(al_cons(al_head(keys), xa_air_l_cw_k1(al_nth(int64_t{1}, kinds))))
      )
    );
  }
}

/// Kind of a keyword `put` of a value of kind `kv` under key `k` into a map of kind `k0`: a record stays itself when the
/// value passes the field's guard (or the key is an extra key of an open record), a literal records the entry, and
/// anything else takes the builtin's own result kind.
[[nodiscard]] AlVal xa_rec_cw_put_kind(auto k, auto bn, auto ks, auto ctx) {
  const auto k0 = al_head(ks);
  const auto kv = al_nth(int64_t{2}, ks);
  if (al_eq(k0, al_sym("bot"))) {
    return al_sym("bot");
  } else if (al_is_pair(k0) && al_eq(al_head(k0), al_sym("m"))) {
    const auto tb = xa_rec_cw_fields_memo(al_nth(int64_t{1}, k0), ctx);
    const auto f = xa_rec_cw_field(k, al_tail(tb));
    if (al_is_null(f)) {
      if (al_truthy(al_head(tb))) {
        return k0;
      } else {
        return "map";
      }
    } else if (al_truthy(xa_rec_cw_val_ok_p(kv, al_nth(int64_t{2}, f)))) {
      return k0;
    } else {
      return "map";
    }
  } else if (al_is_pair(k0) && al_eq(al_head(k0), al_sym("l"))) {
    return al_cons(al_sym("l"), xa_append_fast(xa_rec_cw_drop_ent(k, al_tail(k0), nullptr), al_list(al_cons(k, kv))));
  } else {
    return xa_air_l_cw_bi_kind(bn, int64_t{3}, ks);
  }
}

/// Literal entries without key `k`.
[[nodiscard]] AlVal xa_rec_cw_drop_ent(auto k, auto ents, auto acc) {
  if (al_is_null(ents)) {
    return al_reverse(acc);
  } else if (al_equal(al_head(al_head(ents)), k)) {
    return xa_rec_cw_drop_ent(k, al_tail(ents), acc);
  } else {
    return xa_rec_cw_drop_ent(k, al_tail(ents), al_cons(al_head(ents), acc));
  }
}

/// Kind of a keyword `get` of key `k` from a map of kind `k0`: a required record field's guard kind (nullable for an
/// optional field), a literal entry's kind (`nil` when absent), else the builtin's own result kind.
[[nodiscard]] AlVal xa_rec_cw_get_kind(auto k, auto bn, auto ks, auto ctx) {
  const auto k0 = al_head(ks);
  if (al_eq(k0, al_sym("bot"))) {
    return al_sym("bot");
  } else if (al_is_pair(k0) && al_eq(al_head(k0), al_sym("m"))) {
    const auto f = xa_rec_cw_field(k, al_tail(xa_rec_cw_fields_memo(al_nth(int64_t{1}, k0), ctx)));
    if (al_is_null(f) ||
      al_eq(al_nth(int64_t{2}, f), al_sym("any")) ||
      al_eq(al_nth(int64_t{2}, f), al_sym("none"))) {
      return al_sym("none");
    } else if (al_truthy(al_nth(int64_t{1}, f))) {
      return al_nth(int64_t{2}, f);
    } else {
      return xa_air_l_cw_join("nil", al_nth(int64_t{2}, f));
    }
  } else if (al_is_pair(k0) && al_eq(al_head(k0), al_sym("l"))) {
    const auto e = xa_rec_cw_ent(k, al_tail(k0));
    if (al_is_null(e)) {
      return "nil";
    } else {
      return al_tail(e);
    }
  } else {
    return xa_air_l_cw_bi_kind(bn, int64_t{2}, ks);
  }
}

/// Run one closed-world record frame (`rput`, `rget`, `rlit`) over kind stack `vs`, returning `(new-stack . ctx)` (the
/// context's field-table memo slot 9 is filled for the record a `put`/`get` reads).
[[nodiscard]] AlVal xa_rec_cw_step(auto fr, auto vs, auto ctx) {
  if (al_eq(al_head(fr), al_sym("vop"))) {
    return xa_vlin_sv_cw_step(fr, vs, ctx);
  } else if (al_eq(al_head(fr), al_sym("rlit"))) {
    const auto pr = xa_air_l_cw_take(
      vs,
      al_fx_mul(int64_t{2}, xa_list_len(al_nth(int64_t{1}, fr))),
      nullptr
    );
    return al_cons(al_cons(xa_rec_cw_lit_kind(al_nth(int64_t{1}, fr), al_head(pr), nullptr), al_tail(pr)), ctx);
  } else {
    const auto put_p = al_eq(al_head(fr), al_sym("rput"));
    const auto pr = xa_air_l_cw_take(vs, (al_truthy(put_p) ? int64_t{3} : int64_t{2}), nullptr);
    const auto ks = xa_air_l_cw_k1_all(al_head(pr), nullptr);
    const auto k0 = al_head(ks);
    const auto ctx1 = al_if((al_is_pair(k0) && al_eq(al_head(k0), al_sym("m"))), [&]() { return xa_rec_cw_memo_fill(al_nth(int64_t{1}, k0), ctx); }, [&]() { return ctx; });
    return al_cons(al_cons(al_if(al_truthy(put_p), [&]() { return xa_rec_cw_put_kind(al_nth(int64_t{1}, fr), al_nth(int64_t{2}, fr), ks, ctx1); }, [&]() { return xa_rec_cw_get_kind(al_nth(int64_t{1}, fr), al_nth(int64_t{2}, fr), ks, ctx1); }), al_tail(pr)), ctx1);
  }
}

/// Closed-world field table of `canon` from the context memo (slot 9), parsing it when absent.
[[nodiscard]] AlVal xa_rec_cw_fields_memo(auto canon, auto ctx) {
  const auto hit = xa_sb_get_val(canon, al_at_c<9>(ctx));
  if (al_is_null(hit)) {
    return xa_rec_cw_fields(canon);
  } else {
    return hit;
  }
}

/// Context with `canon`'s closed-world field table memoized in slot 9 (field tables are never nil).
[[nodiscard]] AlVal xa_rec_cw_memo_fill(auto canon, auto ctx) {
  if (al_truthy(xa_sb_has_p(canon, al_at_c<9>(ctx)))) {
    return ctx;
  } else {
    return xa_air_l_cw_ctx_set(
      ctx,
      int64_t{9},
      xa_sb_put(canon, xa_rec_cw_fields(canon), al_at_c<9>(ctx))
    );
  }
}

/// Struct kind of a raw struct constructor `(__xa_raw_{f64,i64}_struct 'tag f1 ... fn)`: its `n` fields and tag are
/// exactly what the struct guard checks (the plain raw kind when the tag is not a symbol).
[[nodiscard]] AlVal xa_air_l_cw_raw_ctor_kind(auto f64_p, auto args, auto argc) {
  const auto tg = al_if(al_is_pair(args), [&]() { return xa_air_l_unwrap_tag_sym(al_head(args)); }, [&]() { return nullptr; });
  if (al_is_sym(tg) && (!al_is_null(tg)) && (argc >= int64_t{2})) {
    return al_list(
      al_sym("s"),
      (al_truthy(f64_p) ? al_sym("raw-f64-struct") : al_sym("raw-i64-struct")),
      al_fx_sub(argc, int64_t{1}),
      al_str(tg)
    );
  } else if (al_truthy(f64_p)) {
    return "raw-f64-struct";
  } else {
    return "raw-i64-struct";
  }
}

/// Struct/tuple kind of a builtin `(vec x0 ...)` call: boxed struct when `x0` is a quoted non-nil symbol, ADT tag range
/// with exact length when `x0` is a fixnum literal, else plain tuple `(S tup argc)`.
[[nodiscard]] AlVal xa_air_l_cw_vec_lit_kind(auto args, auto argc) {
  const auto a0 = al_if(al_is_pair(args), [&]() { return al_head(args); }, [&]() { return nullptr; });
  if (argc < int64_t{1}) {
    return al_list(al_sym("s"), al_sym("tup"), int64_t{0});
  } else if (al_is_pair(a0) &&
    al_truthy(xa_air_proper_list_p(a0)) &&
    (xa_list_len(a0) == int64_t{2}) &&
    al_truthy(xa_air_l_sym_eq(al_head(a0), "quote")) &&
    al_is_sym(al_nth(int64_t{1}, a0)) &&
    (!(al_is_null(al_nth(int64_t{1}, a0))))) {
    return al_list(
      al_sym("s"),
      al_sym("struct"),
      al_fx_sub(argc, int64_t{1}),
      al_str(al_nth(int64_t{1}, a0))
    );
  } else if (al_is_int(a0) && (!al_is_f64(a0)) && al_truthy(xa_air_l_fixnum_fits(a0))) {
    return al_list(al_sym("r"), a0, a0, argc);
  } else {
    return al_list(al_sym("s"), al_sym("tup"), argc);
  }
}

/// The kind a verified plain-vector hypothesis assumes: a plain boxed vector of unknown length.
[[nodiscard]] AlVal xa_cwh_plain_kind() {
  return al_list(al_sym("s"), al_sym("tup"), nullptr);
}

/// True when every value of closed-world kind `k` is a plain tag-5 boxed vector (subtag 104): a plain vector or tuple,
/// a boxed struct, a `pvec` root, or an ADT value (`(R lo hi ...)`, which also types a vector literal whose first
/// element is a fixnum).
[[nodiscard]] AlVal xa_cwh_plain_k_p(auto k) {
  return (al_is_pair(k) &&
    al_is_pair(al_tail(k)) &&
    (al_eq(al_head(k), al_sym("r")) ||
      (al_eq(al_head(k), al_sym("s")) &&
        (al_eq(al_nth(int64_t{1}, k), al_sym("tup")) ||
          al_eq(al_nth(int64_t{1}, k), al_sym("struct")) ||
          al_eq(al_nth(int64_t{1}, k), al_sym("pvec"))))));
}

/// True when an argument of kind `k` satisfies hypothesis `h` (`'bot`, a value that never arrives, satisfies all).
[[nodiscard]] AlVal xa_cwh_sat_p(auto k, auto h) {
  if (al_eq(k, al_sym("bot"))) {
    return true;
  } else if (al_truthy(xa_cwh_plain_k_p(h))) {
    return xa_cwh_plain_k_p(k);
  } else {
    return xa_air_l_cw_sat_p(k, h);
  }
}

/// Hypothesis-eligible helpers: non-entry `def-` definitions that are neither hook names nor explicitly exported,
/// mapped to their def records (a name defined twice maps to `'dup` and is never eligible). A unit record predicate
/// `__xa_recg_*` never is: synthesized guards call it before their parameter's guard kind holds, which the walk (binding
/// each parameter to its guard kind throughout the body) would otherwise count as a proof.
[[nodiscard]] AlVal xa_cwh_elig(auto defs, auto locals, auto exports, auto tfn, auto acc) {
  if (al_is_null(defs)) {
    return acc;
  } else {
    const auto d = al_head(defs);
    const auto nm = al_nth(int64_t{0}, d);
    return xa_cwh_elig(
      al_tail(defs),
      locals,
      exports,
      tfn,
      [&]() -> AlVal {
        if (!(al_is_str(nm) && al_truthy(xa_sb_get_val(nm, locals)))) {
          return acc;
        } else if (al_truthy(xa_sb_has_p(nm, acc))) {
          return xa_sb_put(nm, al_sym("dup"), acc);
        } else if ((!(al_is_null(al_nth(int64_t{5}, d)))) ||
          al_equal(nm, tfn) ||
          al_truthy(xa_air_l_cw_hook_name_p(nm)) ||
          al_truthy(xa_sb_has_p(nm, exports)) ||
          al_string_eq_at(nm, int64_t{0}, "__xa_recg_")) {
          return acc;
        } else {
          return xa_sb_put(nm, d, acc);
        }
      }()
    );
  }
}

/// True when `nm` is a hypothesis-eligible helper of the closed-world context `ctx`.
[[nodiscard]] AlVal xa_cwh_elig_p(auto nm, auto ctx) {
  const auto eh = al_at_c<10>(ctx);
  return (al_is_pair(eh) && al_is_pair(xa_sb_get_val(nm, al_head(eh))));
}

/// Guard kinds of `nm`'s parameters with each hypothesis of `nm` in force taking its slot's place.
[[nodiscard]] AlVal xa_cwh_guards(auto nm, auto gs, auto ctx) {
  const auto eh = al_at_c<10>(ctx);
  const auto hs = al_if(al_is_pair(eh), [&]() { return xa_sb_get_val(nm, al_tail(eh)); }, [&]() { return nullptr; });
  if (al_is_null(hs)) {
    return gs;
  } else {
    return xa_cwh_zip_guards(hs, gs, nullptr);
  }
}

/// Worker of `xa-cwh-guards`: a hypothesis wins over the guard kind of its slot.
[[nodiscard]] AlVal xa_cwh_zip_guards(auto hs, auto gs, auto acc) {
  if ((!al_is_pair(hs)) && (!al_is_pair(gs))) {
    return al_reverse(acc);
  } else {
    return xa_cwh_zip_guards(
      al_if(al_is_pair(hs), [&]() { return al_tail(hs); }, [&]() { return nullptr; }),
      al_if(al_is_pair(gs), [&]() { return al_tail(gs); }, [&]() { return nullptr; }),
      al_cons([&]() -> AlVal {
        if (al_is_pair(hs) && (!al_is_null(al_head(hs)))) {
          return al_head(hs);
        } else if (al_is_pair(gs)) {
          return al_head(gs);
        } else {
          return nullptr;
        }
      }(), acc)
    );
  }
}

/// Track one direct call of eligible helper `nm` with argument kinds `kinds` in context slot 11.
[[nodiscard]] AlVal xa_cwh_note(auto nm, auto kinds, auto ctx) {
  const auto eh = al_at_c<10>(ctx);
  if ((!al_is_pair(eh)) || (!(al_is_pair(xa_sb_get_val(nm, al_head(eh)))))) {
    return ctx;
  } else {
    const auto tr = al_at_c<11>(ctx);
    const auto old = xa_sb_get_val(nm, tr);
    const auto n = xa_list_len(al_nth(int64_t{1}, xa_sb_get_val(nm, al_head(eh))));
    return xa_air_l_cw_ctx_set(
      ctx,
      int64_t{11},
      xa_sb_put(
        nm,
        xa_cwh_merge(
          xa_air_l_nth_or_nil(old, int64_t{0}),
          xa_air_l_nth_or_nil(old, int64_t{1}),
          xa_air_l_nth_or_nil(old, int64_t{2}),
          al_is_null(old),
          kinds,
          xa_sb_get_val(nm, al_tail(eh)),
          n,
          nullptr,
          nullptr,
          nullptr
        ),
        tr
      )
    );
  }
}

/// Per-parameter call tracking `(recs plains oks)`: the record kind every call passing one passed (`'mix` for two
/// different ones), whether some call passed a plain vector, and whether every call satisfied the slot's hypothesis.
[[nodiscard]] AlVal xa_cwh_merge(auto rs, auto ps, auto oks, auto fresh, auto ks, auto hs, auto n, auto racc, auto pacc, auto oacc) {
  if (n <= int64_t{0}) {
    return al_list(al_reverse(racc), al_reverse(pacc), al_reverse(oacc));
  } else {
    const auto k = al_if(al_is_pair(ks), [&]() { return xa_air_l_cw_k1(al_head(ks)); }, [&]() { return al_sym("none"); });
    const auto r0 = al_if(al_is_pair(rs), [&]() { return al_head(rs); }, [&]() { return nullptr; });
    const auto h = al_if(al_is_pair(hs), [&]() { return al_head(hs); }, [&]() { return nullptr; });
    const auto r1 = [&]() -> AlVal {
      if (!al_truthy(xa_rec_cw_k_p(k))) {
        return r0;
      } else if (al_is_null(r0) || al_equal(r0, k)) {
        return k;
      } else {
        return al_sym("mix");
      }
    }();
    const auto p1 = al_if(((al_is_pair(ps) && al_truthy(al_head(ps))) || al_truthy(xa_cwh_plain_k_p(k))), [&]() { return true; }, [&]() { return nullptr; });
    const auto o1 = [&]() -> AlVal {
      if ((al_truthy(fresh) || (al_is_pair(oks) && al_truthy(al_head(oks)))) &&
        (al_is_null(h) || al_truthy(xa_cwh_sat_p(k, h)))) {
        return true;
      } else {
        return nullptr;
      }
    }();
    return xa_cwh_merge(
      al_if(al_is_pair(rs), [&]() { return al_tail(rs); }, [&]() { return nullptr; }),
      al_if(al_is_pair(ps), [&]() { return al_tail(ps); }, [&]() { return nullptr; }),
      al_if(al_is_pair(oks), [&]() { return al_tail(oks); }, [&]() { return nullptr; }),
      fresh,
      al_if(al_is_pair(ks), [&]() { return al_tail(ks); }, [&]() { return nullptr; }),
      al_if(al_is_pair(hs), [&]() { return al_tail(hs); }, [&]() { return nullptr; }),
      al_fx_sub(n, int64_t{1}),
      al_cons(r1, racc),
      al_cons(p1, pacc),
      al_cons(o1, oacc)
    );
  }
}

/// One closed-world walk under hypotheses `hyps`, returning `(list sr ctx1 logs)` so `xa-cwh-solve` can reuse the base
/// pass's converged return kinds, caller graph, and logs for incremental hypothesis iterations.
// local
[[nodiscard]] AlVal xa_cwh_pass_raw(auto defs, auto sqs, auto ir, auto cands, auto fn_sigs, auto elig, auto hyps) {
  const auto names = al_tail(ir);
  const auto bottoms = xa_air_l_cw_bot_kinds(names, AlMap{});
  const auto eh = al_cons(elig, hyps);
  const auto ctx0 = std::vector<AlVal>{
    cands,
    fn_sigs,
    AlMap{},
    AlMap{},
    bottoms,
    AlMap{},
    nullptr,
    nullptr,
    AlMap{},
    AlMap{},
    eh,
    AlMap{},
    AlMap{},
  };
  const auto fx = xa_air_l_cw_fix(
    names,
    bottoms,
    al_head(ir),
    ctx0,
    al_fx_add(al_fx_mul(int64_t{8}, xa_list_len(names)), int64_t{64}),
    AlMap{}
  );
  const auto ctx1 = al_head(fx);
  const auto sctx = std::vector<AlVal>{
    cands,
    fn_sigs,
    xa_air_l_cw_init_proofs(al_map_keys(cands), cands, AlMap{}),
    AlMap{},
    al_at_c<4>(ctx1),
    AlMap{},
    nullptr,
    nullptr,
    al_at_c<8>(ctx1),
    al_at_c<9>(ctx1),
    eh,
    AlMap{},
    AlMap{},
  };
  const auto sr = al_if(al_is_null(al_tail(fx)), [&]() { return xa_air_l_cw_scan_defs(defs, sqs, sctx, AlMap{}); }, [&]() { return xa_air_l_cw_scan_logged(defs, sqs, al_head(ir), al_tail(fx), sctx, AlMap{}); });
  return al_list(sr, ctx1, al_tail(fx));
}

/// One closed-world walk under hypotheses `hyps` (the return-kind fixpoint, then the final scan), returning its
/// `(ctx . body-kinds)`; `ir` is xa-air-l-cw-infer-defs of `defs`.
[[nodiscard]] AlVal xa_cwh_pass(auto defs, auto sqs, auto ir, auto cands, auto fn_sigs, auto elig, auto hyps) {
  return al_nth(int64_t{0}, xa_cwh_pass_raw(defs, sqs, ir, cands, fn_sigs, elig, hyps));
}

/// Seeds the backward BFS queue and seen set with every hypothesis target in `dm`, then runs `xa-cwh-aff-bfs`.
// local
// !unique: seen: !map
[[nodiscard]] AlVal xa_cwh_aff_seed(auto ks, auto callers, auto dm, auto wl, AlMap seen) {
  if (al_is_null(ks)) {
    return xa_cwh_aff_bfs(wl, nullptr, callers, dm, seen, wl);
  } else {
    const auto nm = al_head(ks);
    if (al_truthy(xa_sb_has_p(nm, dm)) && (!(al_has(seen, nm)))) {
      return xa_cwh_aff_seed(al_tail(ks), callers, dm, al_cons(nm, wl), al_put(seen, nm, true));
    } else {
      return xa_cwh_aff_seed(al_tail(ks), callers, dm, wl, seen);
    }
  }
}

/// Backward BFS over caller graph `callers`: collects every inferred def in `dm` that is in `hyps` or transitively calls
/// one, returning `(aff-list . aff-set)`.
// local
// !unique: seen: !map
[[nodiscard]] AlVal xa_cwh_aff_bfs(auto wl, auto cs_rem, auto callers, auto dm, AlMap seen, auto acc) {
  if (al_is_pair(cs_rem)) {
    const auto c = al_head(cs_rem);
    if (al_truthy(xa_sb_has_p(c, dm)) && (!(al_has(seen, c)))) {
      return xa_cwh_aff_bfs(
        al_cons(c, wl),
        al_tail(cs_rem),
        callers,
        dm,
        al_put(seen, c, true),
        al_cons(c, acc)
      );
    } else {
      return xa_cwh_aff_bfs(wl, al_tail(cs_rem), callers, dm, seen, acc);
    }
  } else if (al_is_null(wl)) {
    return al_cons(acc, seen);
  } else {
    const auto nm = al_head(wl);
    const auto cs = xa_sb_get_val(nm, callers);
    return xa_cwh_aff_bfs(
      al_tail(wl),
      al_if(al_is_null(cs), [&]() { return nullptr; }, [&]() { return al_map_keys(cs); }),
      callers,
      dm,
      seen,
      acc
    );
  }
}

/// Resets return kinds of affected defs `xs` to `'bot` while leaving all unaffected entries of `rk` intact.
// local
[[nodiscard]] AlVal xa_cwh_reset_rk(auto xs, auto rk) {
  if (al_is_null(xs)) {
    return rk;
  } else {
    return xa_cwh_reset_rk(al_tail(xs), xa_sb_put(al_head(xs), al_sym("bot"), rk));
  }
}

/// Incremental closed-world walk under `hyps`: re-runs `xa-air-l-cw-fix` only on the backward-reachable affected subset
/// from `hyps` (reusing `base`'s converged return kinds, caller graph, memo caches, and logs for all unaffected defs).
// local
[[nodiscard]] AlVal xa_cwh_pass_inc(auto defs, auto sqs, auto ir, auto cands, auto fn_sigs, auto elig, auto hyps, auto base) {
  const auto logs0 = al_nth(int64_t{2}, base);
  if (al_is_null(logs0)) {
    return xa_cwh_pass(defs, sqs, ir, cands, fn_sigs, elig, hyps);
  } else {
    const auto dm = al_head(ir);
    const auto names = al_tail(ir);
    const auto ctx_b = al_nth(int64_t{1}, base);
    const auto rk0 = al_at_c<4>(ctx_b);
    const auto callers0 = al_at_c<5>(ctx_b);
    const auto bcache0 = al_at_c<8>(ctx_b);
    const auto rcache0 = al_at_c<9>(ctx_b);
    const auto aff = xa_cwh_aff_seed(al_map_keys(hyps), callers0, dm, nullptr, {});
    const auto aff_list = al_head(aff);
    const auto aff_set = al_tail(aff);
    const auto eh = al_cons(elig, hyps);
    if (al_is_null(aff_list)) {
      const auto sctx = std::vector<AlVal>{
        cands,
        fn_sigs,
        xa_air_l_cw_init_proofs(al_map_keys(cands), cands, AlMap{}),
        AlMap{},
        rk0,
        AlMap{},
        nullptr,
        nullptr,
        bcache0,
        rcache0,
        eh,
        AlMap{},
        AlMap{},
      };
      return xa_air_l_cw_scan_logged(defs, sqs, dm, logs0, sctx, AlMap{});
    } else {
      const auto rk_seed = xa_cwh_reset_rk(aff_list, rk0);
      const auto ctx0 = std::vector<AlVal>{
        cands,
        fn_sigs,
        AlMap{},
        AlMap{},
        rk_seed,
        callers0,
        nullptr,
        nullptr,
        bcache0,
        rcache0,
        eh,
        AlMap{},
        AlMap{},
      };
      const auto fx = xa_air_l_cw_fix(
        aff_list,
        aff_set,
        dm,
        ctx0,
        al_fx_add(al_fx_mul(int64_t{8}, xa_list_len(names)), int64_t{64}),
        logs0
      );
      const auto ctx1 = al_head(fx);
      const auto sctx = std::vector<AlVal>{
        cands,
        fn_sigs,
        xa_air_l_cw_init_proofs(al_map_keys(cands), cands, AlMap{}),
        AlMap{},
        al_at_c<4>(ctx1),
        AlMap{},
        nullptr,
        nullptr,
        al_at_c<8>(ctx1),
        al_at_c<9>(ctx1),
        eh,
        AlMap{},
        AlMap{},
      };
      if (al_is_null(al_tail(fx))) {
        return xa_air_l_cw_scan_defs(defs, sqs, sctx, AlMap{});
      } else {
        return xa_air_l_cw_scan_logged(defs, sqs, dm, al_tail(fx), sctx, AlMap{});
      }
    }
  }
}

/// Closed-world analysis with verified parameter kind hypotheses: the walk without hypotheses when no helper seeds one,
/// else the first walk under which every remaining hypothesis holds (at most 5 rounds, then none).
[[nodiscard]] AlVal xa_cwh_solve(auto defs, auto sqs, auto cands, auto fn_sigs, auto elig) {
  const auto ir = xa_air_l_cw_infer_defs(defs, sqs, AlMap{}, nullptr);
  const auto b0 = xa_cwh_pass_raw(defs, sqs, ir, cands, fn_sigs, elig, AlMap{});
  const auto sr0 = al_nth(int64_t{0}, b0);
  const auto seeds = xa_cwh_seeds(defs, sqs, elig, al_head(sr0), AlMap{});
  if (al_len(seeds) == int64_t{0}) {
    return sr0;
  } else {
    return xa_cwh_iter_inc(defs, sqs, ir, cands, fn_sigs, elig, seeds, sr0, b0, int64_t{0});
  }
}

/// Incremental re-walk under `hyps` until no hypothesis fails; `sr0`/`b0` hold the base walk without hypotheses.
// local
[[nodiscard]] AlVal xa_cwh_iter_inc(auto defs, auto sqs, auto ir, auto cands, auto fn_sigs, auto elig, auto hyps, auto sr0, auto b0, auto round) {
  const auto sr = xa_cwh_pass_inc(defs, sqs, ir, cands, fn_sigs, elig, hyps, b0);
  const auto pr = xa_cwh_prune(
    al_map_keys(hyps),
    hyps,
    al_at_c<11>(al_head(sr)),
    al_at_c<3>(al_head(sr)),
    nullptr
  );
  if (!al_truthy(al_tail(pr))) {
    return sr;
  } else if ((round >= int64_t{4}) || (al_len(al_head(pr)) == int64_t{0})) {
    return sr0;
  } else {
    return xa_cwh_iter_inc(
      defs,
      sqs,
      ir,
      cands,
      fn_sigs,
      elig,
      al_head(pr),
      sr0,
      b0,
      al_fx_add(round, int64_t{1})
    );
  }
}

/// Hypotheses without the ones a call failed (all of a helper that escaped or was never called); `(hyps . changed)`.
[[nodiscard]] AlVal xa_cwh_prune(auto names, auto hyps, auto tr, auto esc, auto changed) {
  if (al_is_null(names)) {
    return al_cons(hyps, changed);
  } else {
    const auto nm = al_head(names);
    const auto te = xa_sb_get_val(nm, tr);
    const auto hs = xa_sb_get_val(nm, hyps);
    const auto nhs = al_if((al_is_null(te) || al_truthy(xa_sb_has_p(nm, esc))), [&]() { return nullptr; }, [&]() { return xa_cwh_keep(hs, al_nth(int64_t{2}, te), nullptr); });
    if (al_equal(nhs, hs)) {
      return xa_cwh_prune(al_tail(names), hyps, tr, esc, changed);
    } else if (al_truthy(xa_air_l_has_nonnil_p(nhs))) {
      return xa_cwh_prune(al_tail(names), xa_sb_put(nm, nhs, hyps), tr, esc, true);
    } else {
      return xa_cwh_prune(al_tail(names), al_del(hyps, nm), tr, esc, true);
    }
  }
}

/// Hypotheses `hs` with each slot every call did not satisfy (`oks`) cleared.
[[nodiscard]] AlVal xa_cwh_keep(auto hs, auto oks, auto acc) {
  if (!al_is_pair(hs)) {
    return al_reverse(acc);
  } else {
    return xa_cwh_keep(
      al_tail(hs),
      al_if(al_is_pair(oks), [&]() { return al_tail(oks); }, [&]() { return nullptr; }),
      al_cons(al_if(((!al_is_null(al_head(hs))) && al_is_pair(oks) && al_truthy(al_head(oks))), [&]() { return al_head(hs); }, [&]() { return nullptr; }), acc)
    );
  }
}

/// Seed hypotheses from the tracking of a walk without them: per eligible, non-escaped helper, its parameters' seeds. A
/// plain-vector seed needs a single-form, setq-free, self-tail loop body: the shape whose entry guards the self-tail
/// bypass (xa-air-l-s1-plan) skips on every iteration.
[[nodiscard]] AlVal xa_cwh_seeds(auto defs, auto sqs, auto elig, auto ctx, auto acc) {
  if (al_is_null(defs)) {
    return acc;
  } else {
    const auto d = al_head(defs);
    const auto nm = al_nth(int64_t{0}, d);
    const auto te = [&]() -> AlVal {
      if (al_is_str(nm) &&
        al_eq(xa_sb_get_val(nm, elig), d) &&
        (!(al_truthy(xa_sb_has_p(nm, al_at_c<3>(ctx)))))) {
        return xa_sb_get_val(nm, al_at_c<11>(ctx));
      } else {
        return nullptr;
      }
    }();
    const auto body = al_nth(int64_t{4}, d);
    const auto sq = al_head(sqs);
    const auto loop_p = al_and(
      al_is_pair(te),
      [&]() -> AlVal {
        return al_and(
          al_is_pair(body),
          [&]() -> AlVal {
            return al_and(
              al_is_null(al_tail(body)),
              [&]() -> AlVal {
                return al_and(
                  (al_is_null(sq) || (al_len(sq) == int64_t{0})),
                  [&]() -> AlVal {
                    return al_and(
                      xa_air_l_cw_tail_self_p(nm, body),
                      [&]() -> AlVal {
                        return xa_air_l_s1_mentions_p(al_list(al_head(body)), al_sym(nm));
                      }
                    );
                  }
                );
              }
            );
          }
        );
      }
    );
    const auto hs = [&]() -> AlVal {
      if (al_is_null(te)) {
        return nullptr;
      } else {
        return xa_cwh_seed_params(
          al_nth(int64_t{9}, d),
          xa_air_l_cw_guards(d),
          al_nth(int64_t{0}, te),
          al_nth(int64_t{1}, te),
          sq,
          loop_p,
          nullptr
        );
      }
    }();
    return xa_cwh_seeds(
      al_tail(defs),
      al_tail(sqs),
      elig,
      ctx,
      al_if(al_truthy(xa_air_l_has_nonnil_p(hs)), [&]() { return xa_sb_put(nm, hs, acc); }, [&]() { return acc; })
    );
  }
}

/// Per-parameter seeds: the record kind every record-passing call agreed on, for an unguarded or `map`-guarded
/// parameter, or the plain-vector kind for an unguarded or `vec`-guarded loop parameter some call passes one; never a
/// parameter the body reassigns (`sq`).
[[nodiscard]] AlVal xa_cwh_seed_params(auto rnames, auto gs, auto rs, auto ps, auto sq, auto loop_p, auto acc) {
  if (!al_is_pair(rnames)) {
    return al_reverse(acc);
  } else {
    const auto pn = al_head(rnames);
    const auto g = al_if(al_is_pair(gs), [&]() { return al_head(gs); }, [&]() { return nullptr; });
    const auto r = al_if(al_is_pair(rs), [&]() { return al_head(rs); }, [&]() { return nullptr; });
    const auto h = [&]() -> AlVal {
      if ((!al_is_str(pn)) || ((!al_is_null(sq)) && al_truthy(xa_sb_has_p(pn, sq)))) {
        return nullptr;
      } else if ((al_is_null(g) || al_equal(g, "map")) && al_truthy(xa_rec_cw_k_p(r))) {
        return r;
      } else if (al_equal(g, "list")) {
        return "plist";
      } else if (al_truthy(loop_p) &&
        al_is_pair(ps) &&
        al_truthy(al_head(ps)) &&
        (al_is_null(g) || al_equal(g, "vec"))) {
        return xa_cwh_plain_kind();
      } else {
        return nullptr;
      }
    }();
    return xa_cwh_seed_params(
      al_tail(rnames),
      al_if(al_is_pair(gs), [&]() { return al_tail(gs); }, [&]() { return nullptr; }),
      al_if(al_is_pair(rs), [&]() { return al_tail(rs); }, [&]() { return nullptr; }),
      al_if(al_is_pair(ps), [&]() { return al_tail(ps); }, [&]() { return nullptr; }),
      sq,
      loop_p,
      al_cons(h, acc)
    );
  }
}

/// Apply verified hypotheses (`eh`, context slot 10) to the rewritten definitions: a `(kind map)` fact on each record
/// parameter, and a never-failing `__xa_plain_vec_p` guard around the body for each plain-vector one.
[[nodiscard]] AlVal xa_cwh_apply_defs(auto defs, auto sqs, auto eh, auto acc) {
  if (al_is_null(defs)) {
    return al_reverse(acc);
  } else {
    const auto d = al_head(defs);
    const auto hs = al_if((al_is_pair(eh) && al_is_str(al_nth(int64_t{0}, d))), [&]() { return xa_sb_get_val(al_nth(int64_t{0}, d), al_tail(eh)); }, [&]() { return nullptr; });
    return xa_cwh_apply_defs(
      al_tail(defs),
      al_tail(sqs),
      eh,
      al_cons([&]() -> AlVal {
        if (al_is_null(hs)) {
          return d;
        } else {
          return xa_dws_def_keep(
            d,
            al_cons(al_nth(int64_t{0}, d), al_cons(xa_cwh_map_facts(al_nth(int64_t{1}, d), hs, nullptr), al_cons(al_nth(int64_t{2}, d), al_cons(al_nth(int64_t{3}, d), al_cons(xa_cwh_wrap_plain(al_nth(int64_t{4}, d), al_nth(int64_t{9}, d), hs), xa_air_l_def_tail(d, int64_t{5}))))))
          );
        }
      }(), acc)
    );
  }
}

/// Parameter specs with `(kind map)` added to each parameter holding a verified record hypothesis.
[[nodiscard]] AlVal xa_cwh_map_facts(auto ps, auto hs, auto acc) {
  if (!al_is_pair(ps)) {
    return al_reverse(acc);
  } else {
    const auto p = al_head(ps);
    const auto f0 = al_if((al_is_pair(p) && al_is_pair(al_tail(p)) && al_is_pair(al_tail(al_tail(p)))), [&]() { return al_nth(int64_t{2}, p); }, [&]() { return nullptr; });
    const auto mf = al_list("kind", "map");
    const auto rec_p = al_and(
      al_is_pair(hs),
      [&]() -> AlVal {
        return al_and(
          xa_rec_cw_k_p(al_head(hs)),
          [&]() -> AlVal {
            return (al_is_pair(p) &&
              al_is_pair(al_tail(p)) &&
              (!(al_truthy(xa_air_h2l_bce_mem_fact_p(mf, f0)))));
          }
        );
      }
    );
    return xa_cwh_map_facts(
      al_tail(ps),
      al_if(al_is_pair(hs), [&]() { return al_tail(hs); }, [&]() { return nullptr; }),
      al_cons(al_if(al_truthy(rec_p), [&]() { return al_list(al_nth(int64_t{0}, p), al_nth(int64_t{1}, p), al_cons(mf, f0)); }, [&]() { return p; }), acc)
    );
  }
}

/// Single-form body wrapped in one `(if (__xa_plain_vec_p p) ... (__xa_b_error ...))` guard per plain-vector parameter,
/// the synthesized guard shape xa-air-l-s1-plan peels.
[[nodiscard]] AlVal xa_cwh_wrap_plain(auto body, auto rnames, auto hs) {
  if ((!al_is_pair(body)) || (!al_is_null(al_tail(body)))) {
    return body;
  } else {
    return al_list(xa_cwh_wrap_plain_loop(al_head(body), rnames, hs));
  }
}

/// Worker of `xa-cwh-wrap-plain`.
[[nodiscard]] AlVal xa_cwh_wrap_plain_loop(auto core, auto rnames, auto hs) {
  if ((!al_is_pair(rnames)) || (!al_is_pair(hs))) {
    return core;
  } else {
    return xa_cwh_wrap_plain_loop(
      [&]() -> AlVal {
        if (al_truthy(xa_cwh_plain_k_p(al_head(hs))) && al_is_str(al_head(rnames))) {
          return al_list(
            al_sym("if"),
            al_list(al_sym("__xa_plain_vec_p"), al_sym(al_head(rnames))),
            core,
            al_list(al_sym("__xa_b_error"), "Runtime type error\n")
          );
        } else {
          return core;
        }
      }(),
      al_tail(rnames),
      al_tail(hs)
    );
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_kind_ok_p(auto k) {
  return (al_eq(k, al_sym("i64")) ||
    al_eq(k, al_sym("f64")) ||
    al_eq(k, al_sym("i32")) ||
    al_eq(k, al_sym("f32")) ||
    al_eq(k, al_sym("u8")));
}

// local
[[nodiscard]] AlVal xa_air_ptw_trap_rt_p(auto rtn) {
  return al_and(
    al_is_str(rtn),
    [&]() -> AlVal {
      return (al_string_eq_at(rtn, int64_t{0}, "rt_err_") ||
        al_string_eq_at(rtn, int64_t{0}, "rt_prim_oob") ||
        al_string_eq_at(rtn, int64_t{0}, "rt_w1d_err_") ||
        al_equal(rtn, "rt_sb_stack_err"));
    }
  );
}

// local
[[nodiscard]] AlVal xa_air_ptw_fbip_rt_p(auto rtn) {
  const auto k = xa_air_pwf_rt_kind(rtn);
  return al_and((!al_is_null(k)), [&]() -> AlVal { return xa_air_ptw_kind_ok_p(k); });
}

/// True when every site in `sites` has an allowed packed-vector kind (rejects strbuf).
// local
[[nodiscard]] AlVal xa_air_ptw_sites_kind_ok_p(auto sites) {
  if (al_is_null(sites)) {
    return true;
  } else if (!(al_truthy(xa_air_ptw_kind_ok_p(al_nth(int64_t{5}, al_head(sites)))))) {
    return nullptr;
  } else {
    return xa_air_ptw_sites_kind_ok_p(al_tail(sites));
  }
}

/// True when any key in `ks` begins with `"ptw_"` (avoids block/SSA name collisions).
// local
[[nodiscard]] AlVal xa_air_ptw_has_pfx_p(auto ks) {
  if (al_is_null(ks)) {
    return nullptr;
  } else if (al_is_str(al_head(ks)) && al_string_eq_at(al_head(ks), int64_t{0}, "ptw_")) {
    return true;
  } else {
    return xa_air_ptw_has_pfx_p(al_tail(ks));
  }
}

/// Scan instructions of one block for strict no-alloc/no-GC/no-sandbox eligibility; returns (ok . callees).
// local
[[nodiscard]] AlVal xa_air_ptw_scan_insts(auto insts, auto i, auto n, auto callees) {
  if (i >= n) {
    return al_cons(true, callees);
  } else {
    const auto ins = xa_air_v_inst_at(insts, i);
    const auto op = xa_air_pwf_op(ins);
    const auto args = xa_air_inst_args(ins);
    if (al_truthy(xa_air_pwf_safe_inst_p(ins))) {
      return xa_air_ptw_scan_insts(insts, al_fx_add(i, int64_t{1}), n, callees);
    } else if (al_equal(op, "call.rt")) {
      const auto rtn = xa_air_v_callee_name(args);
      if (al_truthy(xa_air_ptw_trap_rt_p(rtn)) || al_truthy(xa_air_ptw_fbip_rt_p(rtn))) {
        return xa_air_ptw_scan_insts(insts, al_fx_add(i, int64_t{1}), n, callees);
      } else {
        return al_cons(nullptr, nullptr);
      }
    } else if (al_equal(op, "call") &&
      al_is_pair(args) &&
      al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-sym")) &&
      (!(al_truthy(xa_air_v_has_attr_p(xa_air_inst_attrs(ins), "wproof"))))) {
      return xa_air_ptw_scan_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        al_cons(al_cons(al_str(xa_air_v_op_arg1(al_head(args))), al_tail(args)), callees)
      );
    } else {
      return al_cons(nullptr, nullptr);
    }
  }
}

/// Scan all blocks of fn for no-alloc/no-GC eligibility; returns (ok . callees).
// local
[[nodiscard]] AlVal xa_air_ptw_scan_blks(auto blocks, auto b, auto nb, auto callees) {
  if (b >= nb) {
    return al_cons(true, callees);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto insts = xa_air_blk_insts(blk);
    const auto term = xa_air_blk_term(blk);
    const auto top = al_if(al_is_null(term), [&]() { return ""; }, [&]() { return al_str(xa_air_term_op(term)); });
    const auto targs = al_if(al_is_null(term), [&]() { return nullptr; }, [&]() { return xa_air_term_args(term); });
    if (al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) {
      return al_cons(nullptr, nullptr);
    } else {
      const auto ir = xa_air_ptw_scan_insts(insts, int64_t{0}, xa_air_v_ninsts(insts), callees);
      if (!al_truthy(al_head(ir))) {
        return al_cons(nullptr, nullptr);
      } else if (al_equal(top, "jump") ||
        al_equal(top, "br") ||
        al_equal(top, "switch") ||
        al_equal(top, "ret") ||
        al_equal(top, "trap")) {
        return xa_air_ptw_scan_blks(blocks, al_fx_add(b, int64_t{1}), nb, al_tail(ir));
      } else if (al_equal(top, "tailcall") &&
        al_is_pair(targs) &&
        al_eq(xa_air_v_op_tag(al_head(targs)), al_sym("imm-sym")) &&
        (!(al_truthy(xa_air_v_has_attr_p(xa_air_term_attrs(term), "wproof"))))) {
        return xa_air_ptw_scan_blks(
          blocks,
          al_fx_add(b, int64_t{1}),
          nb,
          al_cons(al_cons(al_str(xa_air_v_op_arg1(al_head(targs))), al_tail(targs)), al_tail(ir))
        );
      } else {
        return al_cons(nullptr, nullptr);
      }
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_has_loop_p(auto blocks, auto b, auto nb) {
  if (b >= nb) {
    return nullptr;
  } else if (al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(al_vec_ref(blocks, b)), "loop-header"))) {
    return true;
  } else {
    return xa_air_ptw_has_loop_p(blocks, al_fx_add(b, int64_t{1}), nb);
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_pick_param(auto params, auto idx) {
  if (al_is_null(params)) {
    return nullptr;
  } else {
    const auto p = al_head(params);
    if (al_equal(al_str(xa_air_v_param_type(p)), "val")) {
      return al_cons(idx, xa_air_v_param_name(p));
    } else {
      return xa_air_ptw_pick_param(al_tail(params), al_fx_add(idx, int64_t{1}));
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_sites_kind(auto sites, auto k) {
  if (al_is_null(sites)) {
    return k;
  } else {
    const auto sk = al_nth(int64_t{5}, al_head(sites));
    if (al_is_null(k)) {
      return xa_air_ptw_sites_kind(al_tail(sites), sk);
    } else if (al_eq(k, sk)) {
      return xa_air_ptw_sites_kind(al_tail(sites), k);
    } else {
      return al_sym("mix");
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_all_names(auto fns, auto acc) {
  if (al_is_null(fns)) {
    return acc;
  } else {
    return xa_air_ptw_all_names(al_tail(fns), al_put(acc, xa_air_fn_name(al_head(fns)), true));
  }
}

/// Analyze one function into candidate record `#(fn pidx pname kind sites callees blkidx rr preds)` or nil.
// local
[[nodiscard]] AlVal xa_air_ptw_analyze_fn(auto fn, auto all_names) {
  const auto fname = xa_air_fn_name(fn);
  const auto flen = al_len(fname);
  const auto attrs = xa_air_fn_attrs(fn);
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = (al_is_vec(blocks) ? al_len(blocks) : int64_t{0});
  const auto elig = al_and(
    (nb >= int64_t{2}),
    [&]() -> AlVal {
      return al_and(
        xa_air_v_has_attr_p(attrs, "loop-opt"),
        [&]() -> AlVal {
          return ((!(al_truthy(xa_air_v_has_attr_p(attrs, "entry")))) &&
            (!(al_truthy(xa_air_v_has_attr_p(attrs, "acr-preempt")))) &&
            (!(al_truthy(xa_air_v_has_attr_p(attrs, "wproof-calls")))) &&
            (!(al_truthy(xa_air_v_has_attr_p(attrs, "ffi-export")))) &&
            (!((flen >= int64_t{5}) && al_string_eq_at(fname, al_fx_sub(flen, int64_t{5}), "__pwf"))) &&
            (!(al_has(all_names, al_cat(fname, "__pwf")))) &&
            (!al_truthy(xa_air_ptw_has_pfx_p(al_map_keys(xa_air_fn_blkidx(fn))))) &&
            (!al_truthy(xa_air_ptw_has_pfx_p(al_map_keys(xa_air_fn_valtbl(fn))))) &&
            (!(al_truthy(xa_air_pwf_entry_loop_p(blocks, int64_t{0}, nb, xa_air_blk_name(al_at_c<0>(blocks)))))));
        }
      );
    }
  );
  if (!al_truthy(elig)) {
    return nullptr;
  } else {
    const auto pp = xa_air_ptw_pick_param(xa_air_blk_params(al_at_c<0>(blocks)), int64_t{0});
    if (al_is_null(pp)) {
      return nullptr;
    } else {
      const auto blkidx = xa_air_fn_blkidx(fn);
      const auto cfg = xa_air_pwf_cfg(blocks, int64_t{0}, nb, blkidx, AlMap{}, AlMap{});
      const auto preds = al_head(cfg);
      const auto defs = xa_air_pwf_defs(blocks, int64_t{0}, nb, nullptr, int64_t{0}, AlMap{});
      const auto uses = xa_air_pwf_uses(blocks, int64_t{0}, nb, AlMap{});
      const auto sites = xa_air_pwf_sites(blocks, int64_t{0}, nb, preds, defs, uses, blkidx, nullptr);
      if (!al_truthy(xa_air_ptw_sites_kind_ok_p(sites))) {
        return nullptr;
      } else {
        const auto sk = xa_air_ptw_sites_kind(sites, nullptr);
        if (al_eq(sk, al_sym("mix"))) {
          return nullptr;
        } else {
          const auto sr = xa_air_ptw_scan_blks(blocks, int64_t{0}, nb, nullptr);
          if (!al_truthy(al_head(sr))) {
            return nullptr;
          } else {
            const auto rr = xa_air_opt_blks_rpo(blocks, blkidx);
            return std::vector<AlVal>{
              fn,
              al_head(pp),
              al_tail(pp),
              sk,
              sites,
              al_tail(sr),
              blkidx,
              rr,
              preds,
            };
          }
        }
      }
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_collect(auto fns, auto all_names, auto acc) {
  if (al_is_null(fns)) {
    return acc;
  } else {
    const auto r = xa_air_ptw_analyze_fn(al_head(fns), all_names);
    return xa_air_ptw_collect(
      al_tail(fns),
      all_names,
      al_if(al_is_null(r), [&]() { return acc; }, [&]() { return al_put(acc, xa_air_fn_name(al_head(fns)), r); })
    );
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_prop_kind_callees(auto cs, auto cands, auto k) {
  if (al_is_null(cs)) {
    return k;
  } else {
    const auto cn = al_head(al_head(cs));
    const auto cr = al_get(cands, cn);
    const auto ck = al_if(al_is_null(cr), [&]() { return nullptr; }, [&]() { return al_at_c<3>(cr); });
    if (al_is_null(ck)) {
      return xa_air_ptw_prop_kind_callees(al_tail(cs), cands, k);
    } else if (al_is_null(k)) {
      return xa_air_ptw_prop_kind_callees(al_tail(cs), cands, ck);
    } else if (al_eq(k, ck)) {
      return xa_air_ptw_prop_kind_callees(al_tail(cs), cands, k);
    } else {
      return al_sym("mix");
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_prop_kinds_step(auto ks, auto cands, auto chg) {
  if (al_is_null(ks)) {
    return al_cons(cands, chg);
  } else {
    const auto nm = al_head(ks);
    const auto r = al_get(cands, nm);
    const auto k0 = al_at_c<3>(r);
    if (!al_is_null(k0)) {
      return xa_air_ptw_prop_kinds_step(al_tail(ks), cands, chg);
    } else {
      const auto nk = xa_air_ptw_prop_kind_callees(al_at_c<5>(r), cands, nullptr);
      if ((!al_is_null(nk)) && (!(al_eq(nk, al_sym("mix"))))) {
        return xa_air_ptw_prop_kinds_step(
          al_tail(ks),
          al_put(cands, nm, std::vector<AlVal>{
            al_at_c<0>(r),
            al_at_c<1>(r),
            al_at_c<2>(r),
            nk,
            al_at_c<4>(r),
            al_at_c<5>(r),
            al_at_c<6>(r),
            al_at_c<7>(r),
            al_at_c<8>(r),
          }),
          true
        );
      } else {
        return xa_air_ptw_prop_kinds_step(al_tail(ks), cands, chg);
      }
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_prop_kinds(auto cands, auto rounds) {
  if (rounds <= int64_t{0}) {
    return cands;
  } else {
    const auto pr = xa_air_ptw_prop_kinds_step(al_map_keys(cands), cands, nullptr);
    if (al_truthy(al_tail(pr))) {
      return xa_air_ptw_prop_kinds(al_head(pr), al_fx_sub(rounds, int64_t{1}));
    } else {
      return al_head(pr);
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_callees_in_p(auto cs, auto cands) {
  if (al_is_null(cs)) {
    return true;
  } else if (!(al_has(cands, al_head(al_head(cs))))) {
    return nullptr;
  } else {
    return xa_air_ptw_callees_in_p(al_tail(cs), cands);
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_prune_callees(auto ks, auto cands, auto chg) {
  if (al_is_null(ks)) {
    return al_cons(cands, chg);
  } else {
    const auto nm = al_head(ks);
    const auto r = al_get(cands, nm);
    if ((!al_is_null(al_at_c<3>(r))) && al_truthy(xa_air_ptw_callees_in_p(al_at_c<5>(r), cands))) {
      return xa_air_ptw_prune_callees(al_tail(ks), cands, chg);
    } else {
      return xa_air_ptw_prune_callees(al_tail(ks), al_del(cands, nm), true);
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_xfer_insts(auto insts, auto i, auto n, auto st, auto cands, auto retp) {
  if (i >= n) {
    return al_cons(true, st);
  } else {
    const auto ins = xa_air_v_inst_at(insts, i);
    const auto op = xa_air_pwf_op(ins);
    const auto args = xa_air_inst_args(ins);
    const auto dst = xa_air_pwf_dst(ins);
    if (al_equal(op, "l.copy") || al_equal(op, "h.refine")) {
      const auto v = al_if(al_is_pair(args), [&]() { return xa_air_pwf_var(al_head(args)); }, [&]() { return nullptr; });
      const auto vk = al_if(al_is_null(v), [&]() { return nullptr; }, [&]() { return al_get(st, v); });
      const auto st1 = [&]() -> AlVal {
        if (al_is_null(dst)) {
          return st;
        } else if (al_is_null(vk)) {
          return xa_air_pwf_kill(st, dst);
        } else {
          return al_put(st, dst, vk);
        }
      }();
      return xa_air_ptw_xfer_insts(insts, al_fx_add(i, int64_t{1}), n, st1, cands, retp);
    } else if (al_equal(op, "call")) {
      const auto cn = al_str(xa_air_v_op_arg1(al_head(args)));
      const auto cr = al_get(cands, cn);
      const auto ca = al_if(al_is_null(cr), [&]() { return nullptr; }, [&]() { return al_nth(al_at_c<1>(cr), al_tail(args)); });
      const auto cv = al_if(al_is_null(ca), [&]() { return nullptr; }, [&]() { return xa_air_pwf_var(ca); });
      const auto ok = ((!al_is_null(cr)) && (!al_is_null(cv)) && al_eq(al_get(st, cv), al_at_c<3>(cr)));
      if (!al_truthy(ok)) {
        return al_cons(nullptr, st);
      } else {
        const auto rk = al_get(retp, cn);
        const auto st1 = [&]() -> AlVal {
          if (al_is_null(dst)) {
            return st;
          } else if (al_is_null(rk)) {
            return xa_air_pwf_kill(st, dst);
          } else {
            return al_put(st, dst, rk);
          }
        }();
        return xa_air_ptw_xfer_insts(insts, al_fx_add(i, int64_t{1}), n, st1, cands, retp);
      }
    } else if (al_equal(op, "call.rt") && al_truthy(xa_air_ptw_fbip_rt_p(xa_air_v_callee_name(args)))) {
      const auto fk = xa_air_pwf_rt_kind(xa_air_v_callee_name(args));
      const auto v = al_if((al_is_pair(args) && al_is_pair(al_tail(args))), [&]() { return xa_air_pwf_var(al_nth(int64_t{1}, args)); }, [&]() { return nullptr; });
      const auto ok = ((!al_is_null(v)) && al_eq(al_get(st, v), fk));
      if (!al_truthy(ok)) {
        return al_cons(nullptr, st);
      } else {
        const auto st1 = al_if(al_is_null(dst), [&]() { return st; }, [&]() { return al_put(st, dst, fk); });
        return xa_air_ptw_xfer_insts(insts, al_fx_add(i, int64_t{1}), n, st1, cands, retp);
      }
    } else {
      return xa_air_ptw_xfer_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        xa_air_pwf_kill(st, dst),
        cands,
        retp
      );
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_meet_two(auto ks, auto m1, auto m2, auto acc) {
  if (al_is_null(ks)) {
    return acc;
  } else {
    const auto k = al_head(ks);
    const auto v1 = al_get(m1, k);
    return xa_air_ptw_meet_two(
      al_tail(ks),
      m1,
      m2,
      al_if(al_eq(v1, al_get(m2, k)), [&]() { return al_put(acc, k, v1); }, [&]() { return acc; })
    );
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_join_edges(auto es, auto exits, auto params, auto pacc, auto st_acc, auto first_p, auto strict_p) {
  if (al_is_null(es)) {
    return al_cons(st_acc, pacc);
  } else {
    const auto e = al_head(es);
    const auto pst0 = al_get(exits, al_nth(int64_t{0}, e));
    if (al_is_null(pst0) && (!al_truthy(strict_p))) {
      return xa_air_ptw_join_edges(al_tail(es), exits, params, pacc, st_acc, first_p, strict_p);
    } else {
      const auto pst = al_if(al_is_null(pst0), [&]() { return AlMap{}; }, [&]() { return pst0; });
      const auto nst = al_if(al_truthy(first_p), [&]() { return pst; }, [&]() { return xa_air_ptw_meet_two(al_map_keys(st_acc), st_acc, pst, AlMap{}); });
      const auto eargs = al_nth(int64_t{2}, e);
      const auto np = xa_air_ptw_join_pargs(params, eargs, pst, pacc, first_p, int64_t{0});
      return xa_air_ptw_join_edges(al_tail(es), exits, params, np, nst, nullptr, strict_p);
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_join_pargs(auto params, auto eargs, auto pst, auto pacc, auto first_p, auto idx) {
  if (al_is_null(params) || al_is_null(eargs)) {
    return pacc;
  } else {
    const auto pn = xa_air_v_param_name(al_head(params));
    const auto av = xa_air_pwf_var(al_head(eargs));
    const auto ak = al_if(al_is_null(av), [&]() { return nullptr; }, [&]() { return al_get(pst, av); });
    const auto np = [&]() -> AlVal {
      if (al_truthy(first_p)) {
        if (al_is_null(ak)) {
          return pacc;
        } else {
          return al_put(pacc, pn, ak);
        }
      } else if (al_eq(al_get(pacc, pn), ak)) {
        return pacc;
      } else {
        return xa_air_pwf_kill(pacc, pn);
      }
    }();
    return xa_air_ptw_join_pargs(
      al_tail(params),
      al_tail(eargs),
      pst,
      np,
      first_p,
      al_fx_add(idx, int64_t{1})
    );
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_merge_params(auto ks, auto pm, auto st) {
  if (al_is_null(ks)) {
    return st;
  } else {
    return xa_air_ptw_merge_params(
      al_tail(ks),
      pm,
      al_put(st, al_head(ks), al_get(pm, al_head(ks)))
    );
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_walk_pass(auto rpo, auto blocks, auto preds, auto cands, auto retp, auto exits, auto entry_st, auto strict_p, auto ok_p, auto ret_k, auto ret_seen) {
  if (al_is_null(rpo) || (!al_truthy(ok_p))) {
    return al_list(ok_p, exits, ret_k, ret_seen);
  } else {
    const auto b = al_head(rpo);
    const auto blk = al_vec_ref(blocks, b);
    const auto es = al_get(preds, b);
    const auto st0 = [&]() -> AlVal {
      if (b == int64_t{0}) {
        return entry_st;
      } else {
        const auto jr = xa_air_ptw_join_edges(
          es,
          exits,
          xa_air_blk_params(blk),
          AlMap{},
          AlMap{},
          true,
          strict_p
        );
        return xa_air_ptw_merge_params(al_map_keys(al_tail(jr)), al_tail(jr), al_head(jr));
      }
    }();
    const auto insts = xa_air_blk_insts(blk);
    const auto xr = xa_air_ptw_xfer_insts(insts, int64_t{0}, xa_air_v_ninsts(insts), st0, cands, retp);
    if (!al_truthy(al_head(xr))) {
      return al_list(nullptr, exits, nullptr, nullptr);
    } else {
      const auto st1 = al_tail(xr);
      const auto term = xa_air_blk_term(blk);
      const auto top = al_if(al_is_null(term), [&]() { return ""; }, [&]() { return al_str(xa_air_term_op(term)); });
      const auto targs = al_if(al_is_null(term), [&]() { return nullptr; }, [&]() { return xa_air_term_args(term); });
      if (al_equal(top, "tailcall")) {
        const auto cn = al_str(xa_air_v_op_arg1(al_head(targs)));
        const auto cr = al_get(cands, cn);
        const auto ca = al_if(al_is_null(cr), [&]() { return nullptr; }, [&]() { return al_nth(al_at_c<1>(cr), al_tail(targs)); });
        const auto cv = al_if(al_is_null(ca), [&]() { return nullptr; }, [&]() { return xa_air_pwf_var(ca); });
        const auto tok = ((!al_is_null(cr)) && (!al_is_null(cv)) && al_eq(al_get(st1, cv), al_at_c<3>(cr)));
        const auto rk = al_if(al_truthy(tok), [&]() { return al_get(retp, cn); }, [&]() { return nullptr; });
        const auto nrk = [&]() -> AlVal {
          if (!al_truthy(ret_seen)) {
            return rk;
          } else if (al_eq(ret_k, rk)) {
            return ret_k;
          } else {
            return nullptr;
          }
        }();
        return xa_air_ptw_walk_pass(
          al_tail(rpo),
          blocks,
          preds,
          cands,
          retp,
          al_put(exits, b, st1),
          entry_st,
          strict_p,
          tok,
          nrk,
          true
        );
      } else if (al_equal(top, "ret")) {
        const auto rv = al_if((al_is_pair(targs) && al_is_null(al_tail(targs))), [&]() { return xa_air_pwf_var(al_head(targs)); }, [&]() { return nullptr; });
        const auto rk = al_if(al_is_null(rv), [&]() { return nullptr; }, [&]() { return al_get(st1, rv); });
        const auto nrk = [&]() -> AlVal {
          if (!al_truthy(ret_seen)) {
            return rk;
          } else if (al_eq(ret_k, rk)) {
            return ret_k;
          } else {
            return nullptr;
          }
        }();
        return xa_air_ptw_walk_pass(
          al_tail(rpo),
          blocks,
          preds,
          cands,
          retp,
          al_put(exits, b, st1),
          entry_st,
          strict_p,
          true,
          nrk,
          true
        );
      } else {
        return xa_air_ptw_walk_pass(
          al_tail(rpo),
          blocks,
          preds,
          cands,
          retp,
          al_put(exits, b, st1),
          entry_st,
          strict_p,
          true,
          ret_k,
          ret_seen
        );
      }
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_sites_ok_p(auto sites, auto exits) {
  if (al_is_null(sites)) {
    return true;
  } else {
    const auto s = al_head(sites);
    const auto st = al_get(exits, al_nth(int64_t{0}, s));
    if ((!al_is_null(st)) && al_eq(al_get(st, al_nth(int64_t{4}, s)), al_nth(int64_t{5}, s))) {
      return xa_air_ptw_sites_ok_p(al_tail(sites), exits);
    } else {
      return nullptr;
    }
  }
}

/// Iterate RPO dataflow until exit maps stabilize (fail-closed if round cap 16 is exhausted).
// local
[[nodiscard]] AlVal xa_air_ptw_verify_fp(auto rpo, auto blocks, auto preds, auto sites, auto cands, auto retp, auto est, auto exits, auto prev_exits, auto rounds) {
  if (rounds <= int64_t{0}) {
    return al_cons(nullptr, nullptr);
  } else {
    const auto pr = xa_air_ptw_walk_pass(
      rpo,
      blocks,
      preds,
      cands,
      retp,
      exits,
      est,
      (!al_is_null(prev_exits)),
      true,
      nullptr,
      nullptr
    );
    if (!(al_truthy(al_nth(int64_t{0}, pr)))) {
      return al_cons(nullptr, nullptr);
    } else {
      const auto nex = al_nth(int64_t{1}, pr);
      if ((!al_is_null(prev_exits)) && al_equal(nex, prev_exits)) {
        if (al_truthy(xa_air_ptw_sites_ok_p(sites, nex))) {
          return al_cons(true, al_nth(int64_t{2}, pr));
        } else {
          return al_cons(nullptr, nullptr);
        }
      } else {
        return xa_air_ptw_verify_fp(
          rpo,
          blocks,
          preds,
          sites,
          cands,
          retp,
          est,
          nex,
          nex,
          al_fx_sub(rounds, int64_t{1})
        );
      }
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_verify_rec(auto rec, auto cands, auto retp) {
  const auto fn = al_at_c<0>(rec);
  const auto blocks = xa_air_fn_blocks(fn);
  const auto rpo = al_head(al_at_c<7>(rec));
  const auto preds = al_at_c<8>(rec);
  const auto sites = al_at_c<4>(rec);
  const auto est = al_put(AlMap{}, al_at_c<2>(rec), al_at_c<3>(rec));
  return xa_air_ptw_verify_fp(
    rpo,
    blocks,
    preds,
    sites,
    cands,
    retp,
    est,
    AlMap{},
    nullptr,
    int64_t{16}
  );
}

/// Synchronous GFP step: every candidate is verified against the same frozen (cands, retp) snapshot.
// local
[[nodiscard]] AlVal xa_air_ptw_gfp_step(auto ks, auto cands, auto retp, auto ncands, auto nretp, auto chg) {
  if (al_is_null(ks)) {
    return al_list(ncands, nretp, chg);
  } else {
    const auto nm = al_head(ks);
    const auto r = al_get(cands, nm);
    const auto vr = xa_air_ptw_verify_rec(r, cands, retp);
    if (!al_truthy(al_head(vr))) {
      return xa_air_ptw_gfp_step(
        al_tail(ks),
        cands,
        retp,
        al_del(ncands, nm),
        xa_air_pwf_kill(nretp, nm),
        true
      );
    } else {
      const auto old_rk = al_get(retp, nm);
      const auto new_rk = al_tail(vr);
      const auto rk_chg = (!(al_eq(old_rk, new_rk)));
      const auto nr2 = al_if(al_is_null(new_rk), [&]() { return xa_air_pwf_kill(nretp, nm); }, [&]() { return al_put(nretp, nm, new_rk); });
      return xa_air_ptw_gfp_step(
        al_tail(ks),
        cands,
        retp,
        ncands,
        nr2,
        al_or(chg, [&]() -> AlVal { return rk_chg; })
      );
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_init_retp(auto ks, auto cands, auto acc) {
  if (al_is_null(ks)) {
    return acc;
  } else {
    const auto nm = al_head(ks);
    const auto r = al_get(cands, nm);
    const auto rets = xa_air_fn_rets(al_at_c<0>(r));
    return xa_air_ptw_init_retp(
      al_tail(ks),
      cands,
      al_if((al_is_pair(rets) && al_is_null(al_tail(rets)) && al_equal(al_str(al_head(rets)), "val")), [&]() { return al_put(acc, nm, al_at_c<3>(r)); }, [&]() { return acc; })
    );
  }
}

/// Fail-closed greatest fixpoint: returns `(map)` if round cap is hit without convergence.
// local
[[nodiscard]] AlVal xa_air_ptw_gfp(auto cands, auto retp, auto rounds) {
  if (al_len(cands) == int64_t{0}) {
    return cands;
  } else if (rounds <= int64_t{0}) {
    return AlMap{};
  } else {
    const auto p0 = xa_air_ptw_prune_callees(al_map_keys(cands), cands, nullptr);
    const auto c1 = al_head(p0);
    const auto st = xa_air_ptw_gfp_step(al_map_keys(c1), c1, retp, c1, retp, al_tail(p0));
    if (al_truthy(al_nth(int64_t{2}, st))) {
      return xa_air_ptw_gfp(
        al_nth(int64_t{0}, st),
        al_nth(int64_t{1}, st),
        al_fx_sub(rounds, int64_t{1})
      );
    } else {
      return al_nth(int64_t{0}, st);
    }
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_called_set(auto ks, auto cands, auto acc) {
  if (al_is_null(ks)) {
    return acc;
  } else {
    return xa_air_ptw_called_set(
      al_tail(ks),
      cands,
      xa_air_ptw_add_cs(al_at_c<5>(al_get(cands, al_head(ks))), acc)
    );
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_add_cs(auto cs, auto acc) {
  if (al_is_null(cs)) {
    return acc;
  } else {
    return xa_air_ptw_add_cs(al_tail(cs), al_put(acc, al_head(al_head(cs)), true));
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_select_twins(auto ks, auto cands, auto called, auto acc) {
  if (al_is_null(ks)) {
    return acc;
  } else {
    const auto nm = al_head(ks);
    const auto r = al_get(cands, nm);
    const auto fn = al_at_c<0>(r);
    const auto blks = xa_air_fn_blocks(fn);
    const auto worth = al_or(
      al_has(called, nm),
      [&]() -> AlVal {
        return al_or(
          al_is_pair(al_at_c<5>(r)),
          [&]() -> AlVal {
            return xa_air_ptw_has_loop_p(blks, int64_t{0}, al_len(blks));
          }
        );
      }
    );
    return xa_air_ptw_select_twins(
      al_tail(ks),
      cands,
      called,
      al_if(al_truthy(worth), [&]() { return al_put(acc, nm, r); }, [&]() { return acc; })
    );
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_retarget_insts(auto insts, auto i, auto n, auto twins, auto acc) {
  if (i >= n) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    const auto ins = xa_air_v_inst_at(insts, i);
    const auto op = xa_air_pwf_op(ins);
    const auto args = xa_air_inst_args(ins);
    const auto nins = [&]() -> AlVal {
      if (al_equal(op, "call") &&
        al_is_pair(args) &&
        al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-sym")) &&
        al_has(twins, al_str(xa_air_v_op_arg1(al_head(args))))) {
        return xa_air_mk_inst(
          xa_air_inst_dsts(ins),
          "call",
          al_cons(al_list(al_sym("imm-sym"), al_cat(al_str(xa_air_v_op_arg1(al_head(args))), "__pwf")), al_tail(args)),
          xa_air_inst_facts(ins),
          xa_air_inst_src(ins),
          xa_air_inst_attrs(ins)
        );
      } else {
        return ins;
      }
    }();
    return xa_air_ptw_retarget_insts(insts, al_fx_add(i, int64_t{1}), n, twins, al_cons(nins, acc));
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_retarget_blks(auto blocks, auto b, auto nb, auto twins, auto acc) {
  if (b >= nb) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto insts = xa_air_blk_insts(blk);
    const auto ninsts = xa_air_ptw_retarget_insts(insts, int64_t{0}, xa_air_v_ninsts(insts), twins, nullptr);
    const auto term = xa_air_blk_term(blk);
    const auto top = al_if(al_is_null(term), [&]() { return ""; }, [&]() { return al_str(xa_air_term_op(term)); });
    const auto targs = al_if(al_is_null(term), [&]() { return nullptr; }, [&]() { return xa_air_term_args(term); });
    const auto nterm = [&]() -> AlVal {
      if (al_equal(top, "tailcall") &&
        al_is_pair(targs) &&
        al_eq(xa_air_v_op_tag(al_head(targs)), al_sym("imm-sym")) &&
        al_has(twins, al_str(xa_air_v_op_arg1(al_head(targs))))) {
        return xa_air_mk_term(
          "tailcall",
          al_cons(al_list(al_sym("imm-sym"), al_cat(al_str(xa_air_v_op_arg1(al_head(targs))), "__pwf")), al_tail(targs)),
          xa_air_term_src(term),
          xa_air_term_attrs(term)
        );
      } else {
        return term;
      }
    }();
    return xa_air_ptw_retarget_blks(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      twins,
      al_cons(xa_air_mk_blk(
        b,
        xa_air_blk_name(blk),
        xa_air_blk_params(blk),
        ninsts,
        nterm,
        xa_air_blk_attrs(blk)
      ), acc)
    );
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_all_decs(auto sites, auto acc) {
  if (al_is_null(sites)) {
    return acc;
  } else {
    return xa_air_ptw_all_decs(al_tail(sites), al_cons(al_cons(al_head(sites), true), acc));
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_twin_attrs(auto attrs, auto acc) {
  if (al_is_null(attrs)) {
    return al_reverse(acc);
  } else {
    const auto a = al_head(attrs);
    return xa_air_ptw_twin_attrs(
      al_tail(attrs),
      al_if(al_equal(a, "entry"), [&]() { return acc; }, [&]() { return al_cons(a, acc); })
    );
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_build_twin(auto rec, auto twins) {
  const auto fn = al_at_c<0>(rec);
  const auto blocks0 = xa_air_fn_blocks(fn);
  const auto nb = al_len(blocks0);
  const auto sites = al_at_c<4>(rec);
  const auto uses = xa_air_pwf_uses(blocks0, int64_t{0}, nb, AlMap{});
  const auto bv1 = [&]() -> AlVal {
    if (al_is_null(sites)) {
      return blocks0;
    } else {
      const auto decs = xa_air_ptw_all_decs(sites, nullptr);
      const auto sr = xa_air_pwf_rw_sites(
        decs,
        blocks0,
        uses,
        al_list(int64_t{0}, nullptr, xa_air_fn_valtbl(fn), xa_air_fn_blkidx(fn), AlMap{}),
        AlMap{},
        nullptr,
        nb
      );
      return xa_air_pwf_assemble(
        blocks0,
        int64_t{0},
        nb,
        al_nth(int64_t{1}, sr),
        al_nth(int64_t{2}, sr),
        nullptr
      );
    }
  }();
  const auto bv2 = xa_air_ptw_retarget_blks(bv1, int64_t{0}, al_len(bv1), twins, nullptr);
  const auto tfn0 = xa_air_mk_fn(
    al_cat(xa_air_fn_name(fn), "__pwf"),
    xa_air_fn_params(fn),
    xa_air_fn_rets(fn),
    xa_air_fn_effects(fn),
    xa_air_fn_caps(fn),
    bv2,
    AlMap{},
    nullptr,
    AlMap{},
    xa_air_ptw_twin_attrs(xa_air_fn_attrs(fn), nullptr)
  );
  return xa_air_opt_l_cfg_dce(xa_air_opt_kb_fn(xa_air_opt_l_cfg_dce(xa_air_opt_rebuild_fn(tfn0, bv2))));
}

// local
[[nodiscard]] AlVal xa_air_ptw_param_vars(auto ps, auto acc) {
  if (al_is_null(ps)) {
    return al_reverse(acc);
  } else {
    return xa_air_ptw_param_vars(
      al_tail(ps),
      al_cons(al_list(al_sym("var"), xa_air_v_param_name(al_head(ps))), acc)
    );
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_shift_blks(auto blocks, auto i, auto nb, auto off, auto acc) {
  if (i >= nb) {
    return al_reverse(acc);
  } else {
    const auto b = al_vec_ref(blocks, i);
    return xa_air_ptw_shift_blks(
      blocks,
      al_fx_add(i, int64_t{1}),
      nb,
      off,
      al_cons(xa_air_mk_blk(
        al_fx_add(i, off),
        xa_air_blk_name(b),
        al_if((i == int64_t{0}), [&]() { return nullptr; }, [&]() { return xa_air_blk_params(b); }),
        xa_air_blk_insts(b),
        xa_air_blk_term(b),
        xa_air_blk_attrs(b)
      ), acc)
    );
  }
}

// local
[[nodiscard]] AlVal xa_air_ptw_wrap_orig(auto rec) {
  const auto fn = al_at_c<0>(rec);
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = al_len(blocks);
  const auto b0 = al_at_c<0>(blocks);
  const auto b0n = xa_air_blk_name(b0);
  const auto wps = xa_air_blk_params(b0);
  const auto wvs = xa_air_ptw_param_vars(wps, nullptr);
  const auto vp = al_nth(al_at_c<1>(rec), wvs);
  const auto sub = xa_air_pwf_subtag(al_at_c<3>(rec));
  const auto fbref = al_list(al_sym("blk-ref"), b0n, nullptr);
  const auto b_sb = xa_air_mk_blk(
    int64_t{0},
    "ptw_sb",
    wps,
    xa_air_list_to_vec(
      al_list(
        xa_air_mk_inst(
          al_list(al_list("ptw_sbv", "i64")),
          "l.tc.load",
          al_list(al_list(al_sym("imm-type"), "i64"), al_list(al_sym("imm-sym"), "sandbox")),
          nullptr,
          nullptr,
          nullptr
        ),
        xa_air_mk_inst(
          al_list(al_list("ptw_sbc", "b1")),
          "l.ne",
          al_list(al_list(al_sym("var"), "ptw_sbv"), al_list(al_sym("imm-i"), int64_t{2})),
          nullptr,
          nullptr,
          nullptr
        )
      )
    ),
    xa_air_mk_term(
      "br",
      al_list(
        al_list(al_sym("var"), "ptw_sbc"),
        al_list(al_sym("blk-ref"), "ptw_tg", nullptr),
        fbref
      ),
      nullptr,
      nullptr
    ),
    nullptr
  );
  const auto b_tg = xa_air_mk_blk(
    int64_t{1},
    "ptw_tg",
    nullptr,
    xa_air_list_to_vec(
      al_list(
        xa_air_mk_inst(
          al_list(al_list("ptw_vb", "i64")),
          "l.val.bits",
          al_list(vp),
          nullptr,
          nullptr,
          nullptr
        ),
        xa_air_mk_inst(
          al_list(al_list("ptw_t", "i64")),
          "l.and",
          al_list(al_list(al_sym("var"), "ptw_vb"), al_list(al_sym("imm-i"), int64_t{7})),
          nullptr,
          nullptr,
          nullptr
        ),
        xa_air_mk_inst(
          al_list(al_list("ptw_tc", "b1")),
          "l.eq",
          al_list(al_list(al_sym("var"), "ptw_t"), al_list(al_sym("imm-i"), int64_t{5})),
          nullptr,
          nullptr,
          nullptr
        )
      )
    ),
    xa_air_mk_term(
      "br",
      al_list(
        al_list(al_sym("var"), "ptw_tc"),
        al_list(al_sym("blk-ref"), "ptw_hd", nullptr),
        fbref
      ),
      nullptr,
      nullptr
    ),
    nullptr
  );
  const auto b_hd = xa_air_mk_blk(
    int64_t{2},
    "ptw_hd",
    nullptr,
    xa_air_list_to_vec(
      al_list(
        xa_air_mk_inst(
          al_list(al_list("ptw_h", "i64")),
          "l.load",
          al_list(al_list(al_sym("imm-type"), "i64"), vp, al_list(al_sym("imm-i"), int64_t{-5})),
          nullptr,
          nullptr,
          nullptr
        ),
        xa_air_mk_inst(
          al_list(al_list("ptw_st", "i64")),
          "l.and",
          al_list(al_list(al_sym("var"), "ptw_h"), al_list(al_sym("imm-i"), int64_t{248})),
          nullptr,
          nullptr,
          nullptr
        ),
        xa_air_mk_inst(
          al_list(al_list("ptw_hc", "b1")),
          "l.eq",
          al_list(al_list(al_sym("var"), "ptw_st"), al_list(al_sym("imm-i"), sub)),
          nullptr,
          nullptr,
          nullptr
        )
      )
    ),
    xa_air_mk_term(
      "br",
      al_list(
        al_list(al_sym("var"), "ptw_hc"),
        al_list(al_sym("blk-ref"), "ptw_ow", nullptr),
        fbref
      ),
      nullptr,
      nullptr
    ),
    nullptr
  );
  const auto b_ow = xa_air_mk_blk(
    int64_t{3},
    "ptw_ow",
    nullptr,
    xa_air_list_to_vec(
      al_list(
        xa_air_mk_inst(
          al_list(al_list("ptw_ob", "i64")),
          "l.sub",
          al_list(al_list(al_sym("var"), "ptw_vb"), al_list(al_sym("imm-i"), int64_t{5})),
          nullptr,
          nullptr,
          nullptr
        ),
        xa_air_mk_inst(
          al_list(al_list("ptw_ow", "i64")),
          "call.rt",
          al_list(
            al_list(al_sym("imm-sym"), "rt_w1d_vec_writable"),
            al_list(al_sym("var"), "ptw_ob")
          ),
          nullptr,
          nullptr,
          nullptr
        ),
        xa_air_mk_inst(
          al_list(al_list("ptw_oc", "b1")),
          "l.ne",
          al_list(al_list(al_sym("var"), "ptw_ow"), al_list(al_sym("imm-i"), int64_t{0})),
          nullptr,
          nullptr,
          nullptr
        )
      )
    ),
    xa_air_mk_term(
      "br",
      al_list(
        al_list(al_sym("var"), "ptw_oc"),
        al_list(al_sym("blk-ref"), "ptw_go", nullptr),
        fbref
      ),
      nullptr,
      nullptr
    ),
    nullptr
  );
  const auto b_go = xa_air_mk_blk(
    int64_t{4},
    "ptw_go",
    nullptr,
    xa_air_list_to_vec(nullptr),
    xa_air_mk_term(
      "tailcall",
      al_cons(al_list(al_sym("imm-sym"), al_cat(xa_air_fn_name(fn), "__pwf")), wvs),
      nullptr,
      nullptr
    ),
    nullptr
  );
  const auto nblks = xa_air_list_to_vec(
    xa_append_fast(
      al_list(b_sb, b_tg, b_hd, b_ow, b_go),
      xa_air_ptw_shift_blks(blocks, int64_t{0}, nb, int64_t{5}, nullptr)
    )
  );
  return xa_air_opt_rebuild_fn(fn, nblks);
}

// local
[[nodiscard]] AlVal xa_air_ptw_apply_fns(auto fns, auto twins, auto acc, auto extra) {
  if (al_is_null(fns)) {
    return xa_append_fast(al_reverse(acc), al_reverse(extra));
  } else {
    const auto fn = al_head(fns);
    const auto r = al_get(twins, xa_air_fn_name(fn));
    if (al_is_null(r)) {
      return xa_air_ptw_apply_fns(al_tail(fns), twins, al_cons(fn, acc), extra);
    } else {
      return xa_air_ptw_apply_fns(
        al_tail(fns),
        twins,
        al_cons(xa_air_ptw_wrap_orig(r), acc),
        al_cons(xa_air_ptw_build_twin(r, twins), extra)
      );
    }
  }
}

[[nodiscard]] AlVal xa_air_opt_l_fn_post(auto fn) {
  return xa_air_wproof_l_check(xa_air_opt_lv_id_tramp_fn(xa_air_opt_pwf_fn(fn)));
}

[[nodiscard]] AlVal xa_air_opt_l_fns_pre_loop(auto fns, auto acc) {
  if (al_is_null(fns)) {
    return al_reverse(acc);
  } else {
    return xa_air_opt_l_fns_pre_loop(al_tail(fns), al_cons(xa_air_opt_l_fn_pre(al_head(fns)), acc));
  }
}

[[nodiscard]] AlVal xa_air_ptw_post_fns(auto fns, auto acc) {
  if (al_is_null(fns)) {
    return al_reverse(acc);
  } else {
    return xa_air_ptw_post_fns(al_tail(fns), al_cons(xa_air_opt_l_fn_post(al_head(fns)), acc));
  }
}

/// Module-wide Proven-Writable Fast Twin pass on finalized AIR-L functions.
[[nodiscard]] AlVal xa_air_ptw_mod_pass(auto fns, [[maybe_unused]] auto mod_data) {
  const auto all_names = xa_air_ptw_all_names(fns, AlMap{});
  const auto c0 = xa_air_ptw_collect(fns, all_names, AlMap{});
  if (al_len(c0) == int64_t{0}) {
    return fns;
  } else {
    const auto c1 = xa_air_ptw_prop_kinds(c0, int64_t{6});
    const auto retp0 = xa_air_ptw_init_retp(al_map_keys(c1), c1, AlMap{});
    const auto conv = xa_air_ptw_gfp(c1, retp0, int64_t{12});
    const auto called = xa_air_ptw_called_set(al_map_keys(conv), conv, AlMap{});
    const auto twins = xa_air_ptw_select_twins(al_map_keys(conv), conv, called, AlMap{});
    if (al_len(twins) == int64_t{0}) {
      return fns;
    } else {
      return xa_air_ptw_apply_fns(fns, twins, nullptr, nullptr);
    }
  }
}


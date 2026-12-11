// [Alien pure view (cpp) | 92 fns, 0 structs | 0 effectful]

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
template <typename C> inline auto al_vec_from_list(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<D, std::string>) return xs;
  else { (void)xs; return std::vector<AlVal>{}; }
}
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

[[nodiscard]] AlVal xa_be_x64_blk_has_fp_get_p(auto insts, auto i, auto n);
[[nodiscard]] AlVal xa_be_x64_ext_match_csum_fold(auto ins, auto r1, auto lrc);
[[nodiscard]] AlVal xa_be_x64_ext_scan_zext32_second(auto m, auto xs, auto lt_m, int64_t fuel, auto acc);
[[nodiscard]] AlVal xa_be_x64_sp_mentions_reg_p(auto ins, auto r);
[[nodiscard]] AlVal xa_be_x64_sp_add_cs_bits(auto dm, auto m, auto rs);
[[nodiscard]] AlVal xa_be_x64_sp_set_cs_idx(auto dm, auto i, auto m, auto rs);
[[nodiscard]] AlVal xa_be_x64_sp_vec_tail(auto v, auto i, auto n, auto acc);
[[nodiscard]] AlVal xa_be_x64_sp_scan_slot_uses(auto v, auto i, auto n, auto lt_m, auto off, auto sidx, auto scnt, auto base_r, auto lcnt);
[[nodiscard]] AlVal xa_be_x64_sp_min_off(auto saves, auto cur);
[[nodiscard]] AlVal xa_be_x64_sp_merge_keys(auto ks, auto m);
[[nodiscard]] AlVal xa_be_x64_sp_trap_lbl_p(auto lbl, auto lt_m);
[[nodiscard]] AlVal xa_be_x64_sp_drop_src_map(auto ks, auto dm, auto m);
[[nodiscard]] AlVal xa_be_x64_sp_try_add_lea_fold(auto v, auto i, auto n, auto lt_m);
[[nodiscard]] AlVal xa_be_x64_sp_scan_add_lea(auto v, auto j, auto n, auto r, auto imm1, auto lt_m, int64_t fuel, auto acc);

/// `(11 d k)` / `(12 d k)` add-ri/sub-ri arm.
[[nodiscard]] AlVal xa_be_x64_peep_arm_11_12(auto ins, auto op, auto r1, auto ref_m, auto safe_slot_min, auto has_jtbl_p, auto copy_m, auto and_m, auto slot_m, auto const_m, auto last_flags, auto back_m, auto edge_cm, auto acc) {
  const auto d = al_head(al_tail(ins));
  const auto d_root = al_if((al_is_null(copy_m) || (d == int64_t{4}) || (d == int64_t{5})), [&]() { return d; }, [&]() { return xa_be_x64_peep_copy_root(d, copy_m, int64_t{4}); });
  const auto disp0 = al_if((op == int64_t{11}), [&]() { return al_nth(int64_t{2}, ins); }, [&]() { return al_fx_sub(int64_t{0}, al_nth(int64_t{2}, ins)); });
  if ((!(d == int64_t{4})) &&
    (!(d == int64_t{5})) &&
    al_is_pair(r1) &&
    ((al_head(al_head(r1)) == int64_t{11}) || (al_head(al_head(r1)) == int64_t{12})) &&
    (al_nth(int64_t{1}, al_head(r1)) == d) &&
    al_truthy([&]() -> AlVal {
      const auto op1 = al_head(al_head(r1));
      const auto d2 = al_if((op1 == int64_t{11}), [&]() { return al_nth(int64_t{2}, al_head(r1)); }, [&]() { return al_fx_sub(int64_t{0}, al_nth(int64_t{2}, al_head(r1))); });
      const auto delta = al_fx_add(disp0, d2);
      return al_and(
        (delta >= int64_t{-2147483647}),
        [&]() -> AlVal {
          return al_and(
            (delta <= int64_t{2147483647}),
            [&]() -> AlVal {
              return xa_be_x64_peep_flags_dead_next_p(al_tail(r1), al_tail(ref_m), int64_t{8});
            }
          );
        }
      );
    }())) {
    const auto op1 = al_head(al_head(r1));
    const auto d2 = al_if((op1 == int64_t{11}), [&]() { return al_nth(int64_t{2}, al_head(r1)); }, [&]() { return al_fx_sub(int64_t{0}, al_nth(int64_t{2}, al_head(r1))); });
    const auto delta = al_fx_add(disp0, d2);
    if (delta == int64_t{0}) {
      return xa_be_x64_peep_run_ex(
        al_tail(r1),
        ref_m,
        safe_slot_min,
        has_jtbl_p,
        copy_m,
        and_m,
        slot_m,
        const_m,
        nullptr,
        back_m,
        edge_cm,
        acc
      );
    } else {
      const auto folded = al_if((delta > int64_t{0}), [&]() { return al_list(int64_t{11}, d, delta); }, [&]() { return al_list(int64_t{12}, d, al_fx_sub(int64_t{0}, delta)); });
      return xa_be_x64_peep_run_ex(
        al_cons(folded, al_tail(r1)),
        ref_m,
        safe_slot_min,
        has_jtbl_p,
        copy_m,
        and_m,
        slot_m,
        const_m,
        nullptr,
        back_m,
        edge_cm,
        acc
      );
    }
  } else if ((!(d_root == d)) &&
    (!(d_root == int64_t{4})) &&
    (!(d_root == int64_t{5})) &&
    (!(disp0 == int64_t{0})) &&
    al_truthy(xa_be_x64_i32_fits(disp0)) &&
    al_truthy(xa_be_x64_peep_flags_dead_next_p(r1, al_tail(ref_m), int64_t{8}))) {
    const auto cm_post = al_if(al_is_null(copy_m), [&]() { return nullptr; }, [&]() { return xa_be_x64_peep_al_del_copy(d, copy_m, nullptr); });
    return xa_be_x64_peep_run_ex(
      al_cons(al_list(int64_t{14}, d, d_root, disp0), r1),
      ref_m,
      safe_slot_min,
      has_jtbl_p,
      cm_post,
      and_m,
      slot_m,
      const_m,
      last_flags,
      back_m,
      edge_cm,
      acc
    );
  } else {
    const auto cm1 = al_if(al_is_null(copy_m), [&]() { return nullptr; }, [&]() { return xa_be_x64_peep_al_del_copy(d, copy_m, nullptr); });
    const auto am1 = al_if(al_is_null(and_m), [&]() { return nullptr; }, [&]() { return xa_be_x64_peep_al_del_and(d, and_m, nullptr); });
    const auto sm1 = xa_be_x64_peep_al_xfer_slot_reg(d, copy_m, slot_m);
    const auto km1 = al_if(al_is_null(const_m), [&]() { return nullptr; }, [&]() { return xa_be_x64_peep_al_del_const(d, const_m, nullptr); });
    return xa_be_x64_peep_run_ex(
      r1,
      ref_m,
      safe_slot_min,
      has_jtbl_p,
      cm1,
      am1,
      sm1,
      km1,
      nullptr,
      back_m,
      edge_cm,
      al_cons(ins, acc)
    );
  }
}

/// Backwards-compatible 9-argument entry point for direct selftests and callers without an initial `const-m`.
[[nodiscard]] AlVal xa_be_x64_peep_run(auto xs, auto ref_m, auto safe_slot_min, auto has_jtbl_p, auto copy_m, auto and_m, auto slot_m, auto last_flags, auto acc) {
  return xa_be_x64_peep_run_ex(
    xs,
    ref_m,
    safe_slot_min,
    has_jtbl_p,
    copy_m,
    and_m,
    slot_m,
    nullptr,
    last_flags,
    nullptr,
    nullptr,
    acc
  );
}

/// Scan all blocks of an AIR function and return `(has-switch-p . has-fp-get-p)` for peephole safety bounds.
[[nodiscard]] AlVal xa_be_x64_fn_has_jtbl_or_fp_p(auto blks, auto i, auto n, auto has_sw, auto has_fp) {
  if (i >= n) {
    return al_cons(has_sw, has_fp);
  } else {
    const auto blk = xa_air_v_blk_at(blks, i);
    const auto tm = xa_air_blk_term(blk);
    const auto sw1 = al_or(
      has_sw,
      [&]() -> AlVal {
        return ((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "switch"));
      }
    );
    const auto fp1 = al_or(
      has_fp,
      [&]() -> AlVal {
        return xa_be_x64_blk_has_fp_get_p(
          xa_air_blk_insts(blk),
          int64_t{0},
          xa_air_v_ninsts(xa_air_blk_insts(blk))
        );
      }
    );
    return xa_be_x64_fn_has_jtbl_or_fp_p(blks, al_fx_add(i, int64_t{1}), n, sw1, fp1);
  }
}

/// Return true if any instruction in a block is `l.fp.get`, which may alias stack slots via raw frame pointers.
[[nodiscard]] AlVal xa_be_x64_blk_has_fp_get_p(auto insts, auto i, auto n) {
  if (i >= n) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto op = xa_air_inst_op(xa_air_v_inst_at(insts, i));
    return (al_eq(op, al_sym("l.fp.get")) || al_equal(op, "l.fp.get"));
  }())) {
    return true;
  } else {
    return xa_be_x64_blk_has_fp_get_p(insts, al_fx_add(i, int64_t{1}), n);
  }
}

/// Collect `(47 lbl)` data-table relocation labels appended between `d-old` and `d-new` into `ref-m`.
[[nodiscard]] AlVal xa_be_x64_peep_collect_data_lbls(auto d_new, auto d_old, auto ref_m) {
  if (al_is_null(d_new) || al_eq(d_new, d_old)) {
    return ref_m;
  } else {
    const auto it = al_head(d_new);
    if (al_is_pair(it) && (al_head(it) == int64_t{47})) {
      const auto l = al_nth(int64_t{1}, it);
      return xa_be_x64_peep_collect_data_lbls(
        al_tail(d_new),
        d_old,
        al_if(al_has(ref_m, l), [&]() { return ref_m; }, [&]() { return al_put(ref_m, l, true); })
      );
    } else {
      return xa_be_x64_peep_collect_data_lbls(al_tail(d_new), d_old, ref_m);
    }
  }
}

/// Scan a block's instructions for direct user calls and record `flbl -> declared-arity` (0..5) in `m`.
[[nodiscard]] AlVal xa_be_x64_collect_blk_arities(auto insts, auto i, auto n, auto fn_lbl_map, auto m) {
  if (i >= n) {
    return m;
  } else {
    const auto ins = xa_air_v_inst_at(insts, i);
    const auto op0 = xa_air_inst_op(ins);
    const auto op = [&]() -> AlVal {
      if (al_is_str(op0)) {
        return op0;
      } else if (al_is_sym(op0)) {
        return al_str(op0);
      } else {
        return al_str(op0);
      }
    }();
    if ((al_len(op) > int64_t{0}) &&
      (al_at_c<0>(op) == int64_t{99}) &&
      (al_equal(op, "call") || al_equal(op, "call.u"))) {
      const auto cname = xa_air_v_callee_name(xa_air_inst_args(ins));
      const auto h = al_if((al_is_null(cname) || al_is_null(fn_lbl_map)), [&]() { return nullptr; }, [&]() { return al_get(fn_lbl_map, cname); });
      if ((!al_is_null(h)) &&
        al_is_int(al_nth(int64_t{2}, h)) &&
        (al_nth(int64_t{2}, h) >= int64_t{0}) &&
        (al_nth(int64_t{2}, h) <= int64_t{5})) {
        return xa_be_x64_collect_blk_arities(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          fn_lbl_map,
          al_put(m, al_nth(int64_t{0}, h), al_nth(int64_t{2}, h))
        );
      } else {
        return xa_be_x64_collect_blk_arities(insts, al_fx_add(i, int64_t{1}), n, fn_lbl_map, m);
      }
    } else {
      return xa_be_x64_collect_blk_arities(insts, al_fx_add(i, int64_t{1}), n, fn_lbl_map, m);
    }
  }
}

/// Collect declared fixed arities (0..5) of direct user callees/tailcallees referenced by one function.
[[nodiscard]] AlVal xa_be_x64_collect_fn_arities(auto blks, auto i, auto n, auto fn_lbl_map, auto m) {
  if ((i >= n) || al_is_null(fn_lbl_map)) {
    return m;
  } else {
    const auto blk = xa_air_v_blk_at(blks, i);
    const auto insts = xa_air_blk_insts(blk);
    const auto m1 = xa_be_x64_collect_blk_arities(insts, int64_t{0}, xa_air_v_ninsts(insts), fn_lbl_map, m);
    const auto tm = xa_air_blk_term(blk);
    if (al_is_null(tm)) {
      return xa_be_x64_collect_fn_arities(blks, al_fx_add(i, int64_t{1}), n, fn_lbl_map, m1);
    } else {
      const auto top0 = xa_air_term_op(tm);
      const auto top = [&]() -> AlVal {
        if (al_is_str(top0)) {
          return top0;
        } else if (al_is_sym(top0)) {
          return al_str(top0);
        } else {
          return al_str(top0);
        }
      }();
      if ((al_len(top) > int64_t{0}) &&
        (al_at_c<0>(top) == int64_t{116}) &&
        (al_equal(top, "tailcall") || al_equal(top, "tailcall.u"))) {
        const auto cname = xa_air_v_callee_name(xa_air_term_args(tm));
        const auto h = al_if(al_is_null(cname), [&]() { return nullptr; }, [&]() { return al_get(fn_lbl_map, cname); });
        if ((!al_is_null(h)) &&
          al_is_int(al_nth(int64_t{2}, h)) &&
          (al_nth(int64_t{2}, h) >= int64_t{0}) &&
          (al_nth(int64_t{2}, h) <= int64_t{5})) {
          return xa_be_x64_collect_fn_arities(
            blks,
            al_fx_add(i, int64_t{1}),
            n,
            fn_lbl_map,
            al_put(m1, al_nth(int64_t{0}, h), al_nth(int64_t{2}, h))
          );
        } else {
          return xa_be_x64_collect_fn_arities(blks, al_fx_add(i, int64_t{1}), n, fn_lbl_map, m1);
        }
      } else {
        return xa_be_x64_collect_fn_arities(blks, al_fx_add(i, int64_t{1}), n, fn_lbl_map, m1);
      }
    }
  }
}

/// Frame facts `fr` for xa-air-ra-resolve-parcopy-fp: nil when the function has SIMD values (their 16-byte XMM moves
/// go through the frame scratch), else `(list "xmm15")` when the RA target reserves the free FP scratch `xmm15` (SysV
/// and Android x86-64), or `(list nil)` (Win64, where `xmm15` is callee-saved and only `r11` may break FP cycles).
[[nodiscard]] AlVal xa_be_x64_parcopy_fpo(auto fr) {
  if (al_truthy(xa_be_x64_fr_has_simd(fr))) {
    return nullptr;
  } else if (al_truthy(xa_be_x64_xmm_free_p(fr, int64_t{15}))) {
    return al_list("xmm15");
  } else {
    return al_list(nullptr);
  }
}

/// Resolves the x86-64 parallel copy `pairs` of a call, entry, result or syscall setup with the frame facts of `fr`, so
/// its cycles break through registers instead of frame scratch slots (xa-air-ra-resolve-parcopy-fp).
[[nodiscard]] AlVal xa_be_x64_resolve_parcopy_fr(auto pairs, auto fr) {
  return xa_air_ra_resolve_parcopy_fp(pairs, "r11", xa_be_x64_parcopy_fpo(fr));
}

/// Count all references (branches, jumps, calls, RIP-relative loads/stores, jump-table `.quad`) to each label.
// local
[[nodiscard]] AlVal xa_be_x64_ext_lbl_refs(auto xs, auto m) {
  if (al_is_null(xs)) {
    return m;
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if ((op == int64_t{5}) ||
      (op == int64_t{6}) ||
      (op == int64_t{15}) ||
      (op == int64_t{16}) ||
      (op == int64_t{180})) {
      const auto l = al_nth(int64_t{2}, ins);
      return xa_be_x64_ext_lbl_refs(
        al_tail(xs),
        al_put(m, l, al_fx_add(al_if(al_has(m, l), [&]() { return al_get(m, l); }, [&]() { return int64_t{0}; }), int64_t{1}))
      );
    } else if ((op == int64_t{7}) ||
      (op == int64_t{8}) ||
      (op == int64_t{9}) ||
      (op == int64_t{17}) ||
      (op == int64_t{47})) {
      const auto l = al_nth(int64_t{1}, ins);
      return xa_be_x64_ext_lbl_refs(
        al_tail(xs),
        al_put(m, l, al_fx_add(al_if(al_has(m, l), [&]() { return al_get(m, l); }, [&]() { return int64_t{0}; }), int64_t{1}))
      );
    } else {
      return xa_be_x64_ext_lbl_refs(al_tail(xs), m);
    }
  }
}

/// True when `xs` contains an indirect register jump (`op 60` `jmp-r`), so CFG/label passes fail closed.
// local
[[nodiscard]] AlVal xa_be_x64_ext_has_indirect_p(auto xs) {
  if (al_is_null(xs)) {
    return nullptr;
  } else if (al_head(al_head(xs)) == int64_t{60}) {
    return true;
  } else {
    return xa_be_x64_ext_has_indirect_p(al_tail(xs));
  }
}

/// Convert unsigned 16-bit constant `k` (`0..65535`) to its sign-extended 64-bit value.
// local
[[nodiscard]] AlVal xa_be_x64_ext_sext16(auto k) {
  if (k >= int64_t{32768}) {
    return (k - int64_t{65536});
  } else {
    return k;
  }
}

/// True when `ins` is a straight-line op that neither reads nor writes GPR `r` (safe inside a u16-skip prefix).
// local
[[nodiscard]] AlVal xa_be_x64_ext_indep_ins_p(auto ins, auto r) {
  const auto op = al_head(ins);
  if ((op == int64_t{51}) || (op == int64_t{191})) {
    return true;
  } else if ((op == int64_t{1}) ||
    (op == int64_t{2}) ||
    (op == int64_t{14}) ||
    (op == int64_t{22}) ||
    (op == int64_t{26}) ||
    (op == int64_t{28}) ||
    (op == int64_t{38}) ||
    (op == int64_t{135}) ||
    (op == int64_t{143}) ||
    (op == int64_t{245})) {
    return ((!(al_head(al_tail(ins)) == r)) && (!(al_nth(int64_t{2}, ins) == r)));
  } else if ((op == int64_t{4}) || (op == int64_t{10}) || (op == int64_t{31}) || (op == int64_t{141})) {
    return (!(al_head(al_tail(ins)) == r));
  } else if (op == int64_t{140}) {
    return (!(al_nth(int64_t{2}, ins) == r));
  } else {
    return nullptr;
  }
}

/// Skip an `r`-independent prefix before `(10 r K)` allowing forward join labels `(0 L)` whose every reference in
/// `lrc-m` originates inside the skipped prefix (zero external predecessors). Returns `(cons rev-prefix tail)` or nil.
// local
[[nodiscard]] AlVal xa_be_x64_ext_skip_u16(auto r, auto xs, auto lt_m, auto lrc_m, auto in_m, auto pend_m, int64_t fuel, auto acc) {
  if (al_is_null(xs) || (fuel <= int64_t{0})) {
    return nullptr;
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if ((op == int64_t{10}) && (al_head(al_tail(ins)) == r)) {
      if (al_len(pend_m) == int64_t{0}) {
        return al_cons(acc, xs);
      } else {
        return nullptr;
      }
    } else if (op == int64_t{0}) {
      const auto l = al_nth(int64_t{1}, ins);
      if (al_has(in_m, l) &&
        (al_get(in_m, l) == al_if(al_has(lrc_m, l), [&]() { return al_get(lrc_m, l); }, [&]() { return int64_t{0}; }))) {
        return xa_be_x64_ext_skip_u16(
          r,
          al_tail(xs),
          lt_m,
          lrc_m,
          in_m,
          al_if(al_has(pend_m, l), [&]() { return al_del(pend_m, l); }, [&]() { return pend_m; }),
          al_fx_sub(fuel, int64_t{1}),
          al_cons(ins, acc)
        );
      } else {
        return nullptr;
      }
    } else if ((op == int64_t{5}) || (op == int64_t{6})) {
      const auto l = al_nth(int64_t{2}, ins);
      const auto in1 = al_put(in_m, l, al_fx_add(al_if(al_has(in_m, l), [&]() { return al_get(in_m, l); }, [&]() { return int64_t{0}; }), int64_t{1}));
      const auto dead_p = xa_be_x64_pp_dead_at_tgt_p(r, l, lt_m, true);
      const auto p1 = al_if(al_truthy(dead_p), [&]() { return pend_m; }, [&]() { return al_put(pend_m, l, true); });
      return xa_be_x64_ext_skip_u16(
        r,
        al_tail(xs),
        lt_m,
        lrc_m,
        in1,
        p1,
        al_fx_sub(fuel, int64_t{1}),
        al_cons(ins, acc)
      );
    } else if (al_truthy(xa_be_x64_ext_indep_ins_p(ins, r))) {
      return xa_be_x64_ext_skip_u16(
        r,
        al_tail(xs),
        lt_m,
        lrc_m,
        in_m,
        pend_m,
        al_fx_sub(fuel, int64_t{1}),
        al_cons(ins, acc)
      );
    } else {
      return nullptr;
    }
  }
}

/// Fold `(143 r b d) (31 r 65535)` across an internal-only join prefix into signed 16-bit equality `cmp`s.
// local
[[nodiscard]] AlVal xa_be_x64_ext_try_u16_join(auto ins, auto r1, auto lt_m, auto lrc_m) {
  const auto r = al_head(al_tail(ins));
  if ((r == int64_t{4}) ||
    (r == int64_t{5}) ||
    al_is_null(r1) ||
    (!(al_head(al_head(r1)) == int64_t{31})) ||
    (!(al_head(al_tail(al_head(r1))) == r)) ||
    (!(al_equal(al_nth(int64_t{2}, al_head(r1)), int64_t{65535}))) ||
    al_is_null(al_tail(r1)) ||
    (!(al_truthy(xa_be_x64_pp_flags_dead_p(al_tail(r1), int64_t{16}))))) {
    return nullptr;
  } else {
    const auto sk = xa_be_x64_ext_skip_u16(
      r,
      al_tail(r1),
      lt_m,
      lrc_m,
      AlMap{},
      AlMap{},
      int64_t{28},
      nullptr
    );
    if (al_is_null(sk)) {
      return nullptr;
    } else {
      const auto pre_rev = al_head(sk);
      const auto c2 = al_tail(sk);
      const auto ci = al_head(c2);
      if (!((al_head(ci) == int64_t{10}) &&
        (al_head(al_tail(ci)) == r) &&
        al_is_int(al_nth(int64_t{2}, ci)) &&
        (al_nth(int64_t{2}, ci) >= int64_t{0}) &&
        (al_nth(int64_t{2}, ci) <= int64_t{65535}) &&
        al_is_pair(al_tail(c2)) &&
        ((al_head(al_head(al_tail(c2))) == int64_t{5}) ||
          (al_head(al_head(al_tail(c2))) == int64_t{6})) &&
        (al_equal(al_head(al_tail(al_head(al_tail(c2)))), "e") ||
          al_equal(al_head(al_tail(al_head(al_tail(c2)))), "ne")) &&
        al_truthy(xa_be_x64_pp_dead_at_tgt_p(r, al_nth(int64_t{2}, al_head(al_tail(c2))), lt_m, true)) &&
        al_truthy(xa_be_x64_pp_flags_dead_p(
          al_get(lt_m, al_nth(int64_t{2}, al_head(al_tail(c2)))),
          int64_t{16}
        )))) {
        return nullptr;
      } else {
        const auto sk1 = xa_be_x64_ext_sext16(al_nth(int64_t{2}, ci));
        const auto j1 = al_head(al_tail(c2));
        const auto r3 = al_tail(al_tail(c2));
        const auto mid = xa_append_fast(pre_rev, al_list(ins));
        if (al_truthy(xa_be_x64_pp_overwrites_soon_p(r, r3, lt_m, int64_t{12})) &&
          al_truthy(xa_be_x64_pp_flags_dead_p(r3, int64_t{16}))) {
          return al_cons(al_cons(j1, al_cons(al_list(int64_t{10}, r, sk1), mid)), r3);
        } else if (al_is_pair(r3) &&
          (al_head(al_head(r3)) == int64_t{10}) &&
          (al_head(al_tail(al_head(r3))) == r) &&
          al_is_int(al_nth(int64_t{2}, al_head(r3))) &&
          (al_nth(int64_t{2}, al_head(r3)) >= int64_t{0}) &&
          (al_nth(int64_t{2}, al_head(r3)) <= int64_t{65535}) &&
          al_is_pair(al_tail(r3)) &&
          ((al_head(al_head(al_tail(r3))) == int64_t{5}) ||
            (al_head(al_head(al_tail(r3))) == int64_t{6})) &&
          (al_equal(al_head(al_tail(al_head(al_tail(r3)))), "e") ||
            al_equal(al_head(al_tail(al_head(al_tail(r3)))), "ne")) &&
          al_truthy(xa_be_x64_pp_dead_at_tgt_p(r, al_nth(int64_t{2}, al_head(al_tail(r3))), lt_m, true)) &&
          al_truthy(xa_be_x64_pp_flags_dead_p(
            al_get(lt_m, al_nth(int64_t{2}, al_head(al_tail(r3)))),
            int64_t{16}
          )) &&
          al_truthy(xa_be_x64_pp_flags_dead_p(al_tail(al_tail(r3)), int64_t{16})) &&
          al_truthy(xa_be_x64_pp_overwrites_soon_p(r, al_tail(al_tail(r3)), lt_m, int64_t{16}))) {
          return al_cons(al_cons(al_head(al_tail(r3)), al_cons(al_list(int64_t{10}, r, xa_be_x64_ext_sext16(al_nth(int64_t{2}, al_head(r3)))), al_cons(j1, al_cons(al_list(int64_t{10}, r, sk1), mid)))), al_tail(al_tail(r3)));
        } else {
          return nullptr;
        }
      }
    }
  }
}

/// Scan from `(143 r1 b1 d1) (31 r1 65535)` to a matching `(143 r2 b2 d2) (31 r2 65535) (22 r1/r2) (jcc e/ne)`
/// rewriting any intermediate `(10 r1 K) (140 e/ne t)` to signed `sext16(K)` and dropping both `and 0xffff` masks.
// local
[[nodiscard]] AlVal xa_be_x64_ext_scan_u16_pair(auto r1, auto xs, auto lt_m, int64_t fuel, auto acc) {
  if (al_is_null(xs) || (fuel <= int64_t{0})) {
    return nullptr;
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    const auto rest = al_tail(xs);
    if ((op == int64_t{143}) &&
      (!(al_head(al_tail(ins)) == r1)) &&
      (!(al_head(al_tail(ins)) == int64_t{4})) &&
      (!(al_head(al_tail(ins)) == int64_t{5})) &&
      (!(al_nth(int64_t{2}, ins) == r1)) &&
      al_is_pair(rest) &&
      (al_head(al_head(rest)) == int64_t{31}) &&
      (al_head(al_tail(al_head(rest))) == al_head(al_tail(ins))) &&
      al_equal(al_nth(int64_t{2}, al_head(rest)), int64_t{65535}) &&
      al_is_pair(al_tail(rest)) &&
      (al_head(al_head(al_tail(rest))) == int64_t{22}) &&
      al_is_pair(al_tail(al_tail(rest))) &&
      ((al_head(al_head(al_tail(al_tail(rest)))) == int64_t{5}) ||
        (al_head(al_head(al_tail(al_tail(rest)))) == int64_t{6})) &&
      (al_equal(al_head(al_tail(al_head(al_tail(al_tail(rest))))), "e") ||
        al_equal(al_head(al_tail(al_head(al_tail(al_tail(rest))))), "ne"))) {
      const auto r2 = al_head(al_tail(ins));
      const auto cmpi = al_head(al_tail(rest));
      const auto jcc = al_head(al_tail(al_tail(rest)));
      const auto tail = al_tail(al_tail(al_tail(rest)));
      const auto ca = al_head(al_tail(cmpi));
      const auto cb = al_nth(int64_t{2}, cmpi);
      if ((((ca == r1) && (cb == r2)) || ((ca == r2) && (cb == r1))) &&
        al_truthy(xa_be_x64_pp_flags_dead_p(tail, int64_t{16})) &&
        al_truthy(xa_be_x64_pp_flags_dead_p(al_get(lt_m, al_nth(int64_t{2}, jcc)), int64_t{16})) &&
        al_truthy(xa_be_x64_pp_dead_at_tgt_p(r1, al_nth(int64_t{2}, jcc), lt_m, true)) &&
        al_truthy(xa_be_x64_pp_dead_at_tgt_p(r2, al_nth(int64_t{2}, jcc), lt_m, true)) &&
        al_truthy(xa_be_x64_pp_overwrites_soon_p(r1, tail, lt_m, int64_t{16})) &&
        al_truthy(xa_be_x64_pp_overwrites_soon_p(r2, tail, lt_m, int64_t{16}))) {
        return al_cons(al_cons(jcc, al_cons(cmpi, al_cons(ins, acc))), tail);
      } else {
        return nullptr;
      }
    } else if ((op == int64_t{10}) &&
      (al_head(al_tail(ins)) == r1) &&
      al_is_int(al_nth(int64_t{2}, ins)) &&
      (al_nth(int64_t{2}, ins) >= int64_t{0}) &&
      (al_nth(int64_t{2}, ins) <= int64_t{65535}) &&
      al_is_pair(rest) &&
      (al_head(al_head(rest)) == int64_t{140}) &&
      (al_equal(al_head(al_tail(al_head(rest))), "e") ||
        al_equal(al_head(al_tail(al_head(rest))), "ne")) &&
      (!(al_nth(int64_t{2}, al_head(rest)) == r1)) &&
      al_truthy(xa_be_x64_pp_flags_dead_p(al_tail(rest), int64_t{16}))) {
      return xa_be_x64_ext_scan_u16_pair(
        r1,
        al_tail(rest),
        lt_m,
        al_fx_sub(fuel, int64_t{2}),
        al_cons(al_head(rest), al_cons(al_list(int64_t{10}, r1, xa_be_x64_ext_sext16(al_nth(int64_t{2}, ins))), acc))
      );
    } else if (((op == int64_t{5}) || (op == int64_t{6})) &&
      al_truthy(xa_be_x64_pp_dead_at_tgt_p(r1, al_nth(int64_t{2}, ins), lt_m, true))) {
      return xa_be_x64_ext_scan_u16_pair(
        r1,
        rest,
        lt_m,
        al_fx_sub(fuel, int64_t{1}),
        al_cons(ins, acc)
      );
    } else if (al_truthy(xa_be_x64_ext_indep_ins_p(ins, r1))) {
      return xa_be_x64_ext_scan_u16_pair(
        r1,
        rest,
        lt_m,
        al_fx_sub(fuel, int64_t{1}),
        al_cons(ins, acc)
      );
    } else {
      return nullptr;
    }
  }
}

/// Try folding paired `movswq + and 65535` equality comparisons (`r1 == r2`) without either 65535 mask.
// local
[[nodiscard]] AlVal xa_be_x64_ext_try_u16_pair(auto ins, auto r1, auto lt_m) {
  const auto r = al_head(al_tail(ins));
  if ((r == int64_t{4}) ||
    (r == int64_t{5}) ||
    al_is_null(r1) ||
    (!(al_head(al_head(r1)) == int64_t{31})) ||
    (!(al_head(al_tail(al_head(r1))) == r)) ||
    (!(al_equal(al_nth(int64_t{2}, al_head(r1)), int64_t{65535}))) ||
    al_is_null(al_tail(r1)) ||
    (!(al_truthy(xa_be_x64_pp_flags_dead_p(al_tail(r1), int64_t{16}))))) {
    return nullptr;
  } else {
    return xa_be_x64_ext_scan_u16_pair(r, al_tail(r1), lt_m, int64_t{24}, al_list(ins));
  }
}

/// Fold `(148 tmp b i 0 d0)` (`lea [b+i+d0]`) into indexed 64-bit/8-bit load/store `(187/188/40/41)` when `tmp` dies.
// local
[[nodiscard]] AlVal xa_be_x64_ext_try_lea_mem(auto ins, auto r1, auto lt_m) {
  if (al_is_null(r1) || (!(al_nth(int64_t{4}, ins) == int64_t{0}))) {
    return nullptr;
  } else {
    const auto tmp = al_nth(int64_t{1}, ins);
    const auto b = al_nth(int64_t{2}, ins);
    const auto ix = al_nth(int64_t{3}, ins);
    const auto d0 = al_nth(int64_t{5}, ins);
    const auto i1 = al_head(r1);
    const auto op1 = al_head(i1);
    const auto r2 = al_tail(r1);
    if ((tmp == int64_t{4}) || (tmp == int64_t{5}) || (ix == int64_t{4})) {
      return nullptr;
    } else if ((op1 == int64_t{38}) &&
      (al_nth(int64_t{2}, i1) == tmp) &&
      (!(tmp == b)) &&
      (!(tmp == ix)) &&
      (!(al_head(al_tail(i1)) == tmp)) &&
      (!(al_head(al_tail(i1)) == b)) &&
      (!(al_head(al_tail(i1)) == ix)) &&
      al_is_pair(r2) &&
      (al_head(al_head(r2)) == int64_t{34}) &&
      (al_head(al_tail(al_head(r2))) == al_head(al_tail(i1))) &&
      al_is_pair(al_tail(r2)) &&
      (al_head(al_head(al_tail(r2))) == int64_t{38}) &&
      (al_head(al_tail(al_head(al_tail(r2)))) == tmp) &&
      (al_nth(int64_t{2}, al_head(al_tail(r2))) == tmp) &&
      al_truthy(xa_be_x64_i32_fits((d0 + al_nth(int64_t{3}, i1)))) &&
      al_truthy(xa_be_x64_i32_fits((d0 + al_nth(int64_t{3}, al_head(al_tail(r2)))))) &&
      (!((b == int64_t{5}) &&
        (((d0 + al_nth(int64_t{3}, i1)) < int64_t{0}) ||
          ((d0 + al_nth(int64_t{3}, al_head(al_tail(r2)))) < int64_t{0}))))) {
      return al_cons(al_list(
        al_list(int64_t{40}, tmp, b, ix, (d0 + al_nth(int64_t{3}, al_head(al_tail(r2))))),
        al_head(r2),
        al_list(int64_t{40}, al_head(al_tail(i1)), b, ix, (d0 + al_nth(int64_t{3}, i1)))
      ), al_tail(al_tail(r2)));
    } else if (((op1 == int64_t{2}) || (op1 == int64_t{38})) &&
      (al_nth(int64_t{2}, i1) == tmp) &&
      al_truthy(xa_be_x64_i32_fits((d0 + al_nth(int64_t{3}, i1)))) &&
      (!((b == int64_t{5}) && ((d0 + al_nth(int64_t{3}, i1)) < int64_t{0}))) &&
      ((al_head(al_tail(i1)) == tmp) ||
        al_truthy(xa_be_x64_pp_overwrites_soon_p(tmp, r2, lt_m, int64_t{12})))) {
      return al_cons(al_list(
        al_list(
          ((op1 == int64_t{2}) ? int64_t{187} : int64_t{40}),
          al_head(al_tail(i1)),
          b,
          ix,
          (d0 + al_nth(int64_t{3}, i1))
        )
      ), r2);
    } else if (((op1 == int64_t{3}) || (op1 == int64_t{39})) &&
      (al_nth(int64_t{1}, i1) == tmp) &&
      (!(al_nth(int64_t{3}, i1) == tmp)) &&
      al_truthy(xa_be_x64_i32_fits((d0 + al_nth(int64_t{2}, i1)))) &&
      (!((b == int64_t{5}) && ((d0 + al_nth(int64_t{2}, i1)) < int64_t{0}))) &&
      al_truthy(xa_be_x64_pp_overwrites_soon_p(tmp, r2, lt_m, int64_t{12}))) {
      return al_cons(al_list(
        al_list(
          ((op1 == int64_t{3}) ? int64_t{188} : int64_t{41}),
          b,
          ix,
          al_nth(int64_t{3}, i1),
          (d0 + al_nth(int64_t{2}, i1))
        )
      ), r2);
    } else {
      return nullptr;
    }
  }
}

/// Linear pass for extended u16-mask elision and `lea` + indexed load/store folding.
// local
[[nodiscard]] AlVal xa_be_x64_ext_u16_lea_loop(auto xs, auto lt_m, auto lrc_m, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    const auto r1 = al_tail(xs);
    if ((op == int64_t{143}) && (!(al_is_null(xa_be_x64_ext_try_u16_join(ins, r1, lt_m, lrc_m))))) {
      const auto m = xa_be_x64_ext_try_u16_join(ins, r1, lt_m, lrc_m);
      return xa_be_x64_ext_u16_lea_loop(al_tail(m), lt_m, lrc_m, al_append(al_head(m), acc));
    } else if ((op == int64_t{148}) && (!(al_is_null(xa_be_x64_ext_try_lea_mem(ins, r1, lt_m))))) {
      const auto m = xa_be_x64_ext_try_lea_mem(ins, r1, lt_m);
      return xa_be_x64_ext_u16_lea_loop(al_tail(m), lt_m, lrc_m, al_append(al_head(m), acc));
    } else {
      return xa_be_x64_ext_u16_lea_loop(r1, lt_m, lrc_m, al_cons(ins, acc));
    }
  }
}

/// Second linear pass for paired `movswq + and 65535` equality comparisons (after internal-join u16 folding).
// local
[[nodiscard]] AlVal xa_be_x64_ext_u16_pair_loop(auto xs, auto lt_m, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    const auto r1 = al_tail(xs);
    if ((op == int64_t{143}) && (!(al_is_null(xa_be_x64_ext_try_u16_pair(ins, r1, lt_m))))) {
      const auto m = xa_be_x64_ext_try_u16_pair(ins, r1, lt_m);
      return xa_be_x64_ext_u16_pair_loop(al_tail(m), lt_m, al_append(al_head(m), acc));
    } else {
      return xa_be_x64_ext_u16_pair_loop(r1, lt_m, al_cons(ins, acc));
    }
  }
}

/// Bitmask of GPRs overwritten by `ins` (65535 for calls/unknown ops so range facts stay conservative).
// local
[[nodiscard]] AlVal xa_be_x64_ext_def_mask(auto ins) {
  const auto op = al_head(ins);
  const auto xar_case_k = op;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{0}:
      case int64_t{3}:
      case int64_t{5}:
      case int64_t{6}:
      case int64_t{7}:
      case int64_t{8}:
      case int64_t{10}:
      case int64_t{13}:
      case int64_t{18}:
      case int64_t{20}:
      case int64_t{21}:
      case int64_t{22}:
      case int64_t{28}:
      case int64_t{39}:
      case int64_t{41}:
      case int64_t{43}:
      case int64_t{45}:
      case int64_t{50}:
      case int64_t{51}:
      case int64_t{71}:
      case int64_t{75}:
      case int64_t{136}:
      case int64_t{142}:
      case int64_t{144}:
      case int64_t{186}:
      case int64_t{188}:
      case int64_t{190}:
      case int64_t{191}:
      case int64_t{210}:
      case int64_t{211}:
      case int64_t{248}:
      {
        return int64_t{0};
      }
      case int64_t{17}:
      {
        return int64_t{2048};
      }
      case int64_t{1}:
      case int64_t{2}:
      case int64_t{4}:
      case int64_t{11}:
      case int64_t{12}:
      case int64_t{14}:
      case int64_t{15}:
      case int64_t{16}:
      case int64_t{19}:
      case int64_t{23}:
      case int64_t{24}:
      case int64_t{25}:
      case int64_t{26}:
      case int64_t{27}:
      case int64_t{29}:
      case int64_t{30}:
      case int64_t{31}:
      case int64_t{32}:
      case int64_t{33}:
      case int64_t{34}:
      case int64_t{35}:
      case int64_t{36}:
      case int64_t{37}:
      case int64_t{38}:
      case int64_t{40}:
      case int64_t{42}:
      case int64_t{44}:
      case int64_t{56}:
      case int64_t{57}:
      case int64_t{58}:
      case int64_t{61}:
      case int64_t{62}:
      case int64_t{67}:
      case int64_t{69}:
      case int64_t{70}:
      case int64_t{77}:
      case int64_t{78}:
      case int64_t{80}:
      case int64_t{84}:
      case int64_t{93}:
      case int64_t{120}:
      case int64_t{132}:
      case int64_t{135}:
      case int64_t{137}:
      case int64_t{138}:
      case int64_t{207}:
      case int64_t{139}:
      case int64_t{141}:
      case int64_t{143}:
      case int64_t{148}:
      case int64_t{163}:
      case int64_t{183}:
      case int64_t{187}:
      case int64_t{189}:
      case int64_t{245}:
      case int64_t{246}:
      case int64_t{247}:
      {
        return al_shl(int64_t{1}, al_nth(int64_t{1}, ins));
      }
      case int64_t{76}:
      case int64_t{140}:
      case int64_t{145}:
      {
        return al_shl(int64_t{1}, al_nth(int64_t{2}, ins));
      }
      case int64_t{52}:
      {
        return int64_t{4};
      }
      case int64_t{63}:
      case int64_t{64}:
      case int64_t{65}:
      case int64_t{66}:
      case int64_t{238}:
      {
        return int64_t{5};
      }
      default: break;
    }
  }
  return int64_t{65535};
}

/// Clear bit `r` from a 16-bit GPR mask.
// local
[[nodiscard]] AlVal xa_be_x64_ext_clr(auto m, auto r) {
  return (m & (int64_t{65535} ^ al_shl(int64_t{1}, r)));
}

/// Update straight-line `(u8 . (u16 . lo))` value-range bitmasks across `ins` (reset at labels/calls).
// local
[[nodiscard]] AlVal xa_be_x64_ext_step_u16m(auto ins, auto u8, auto u16, auto lo) {
  const auto op = al_head(ins);
  if ((op == int64_t{0}) || (op == int64_t{9}) || (op == int64_t{59}) || (op == int64_t{60})) {
    return al_list(int64_t{0}, int64_t{0}, int64_t{0});
  } else if ((op == int64_t{38}) || (op == int64_t{40})) {
    const auto b = al_shl(int64_t{1}, al_head(al_tail(ins)));
    return al_list((u8 | b), (u16 | b), (lo | b));
  } else if ((op == int64_t{31}) &&
    al_is_int(al_nth(int64_t{2}, ins)) &&
    (al_nth(int64_t{2}, ins) >= int64_t{0}) &&
    (al_nth(int64_t{2}, ins) <= int64_t{65535})) {
    const auto d = al_head(al_tail(ins));
    const auto b = al_shl(int64_t{1}, d);
    const auto k = al_nth(int64_t{2}, ins);
    return al_list(
      al_if((k <= int64_t{255}), [&]() { return (u8 | b); }, [&]() { return xa_be_x64_ext_clr(u8, d); }),
      (u16 | b),
      al_if((k <= int64_t{60000}), [&]() { return (lo | b); }, [&]() { return xa_be_x64_ext_clr(lo, d); })
    );
  } else if ((op == int64_t{34}) &&
    al_equal(al_nth(int64_t{2}, ins), int64_t{8}) &&
    (!((u8 & al_shl(int64_t{1}, al_head(al_tail(ins)))) == int64_t{0}))) {
    const auto d = al_head(al_tail(ins));
    const auto b = al_shl(int64_t{1}, d);
    return al_list(xa_be_x64_ext_clr(u8, d), (u16 | b), xa_be_x64_ext_clr(lo, d));
  } else if ((op == int64_t{25}) &&
    (!((u16 & al_shl(int64_t{1}, al_head(al_tail(ins)))) == int64_t{0})) &&
    (!((u16 & al_shl(int64_t{1}, al_nth(int64_t{2}, ins))) == int64_t{0}))) {
    const auto d = al_head(al_tail(ins));
    return al_list(
      xa_be_x64_ext_clr(u8, d),
      (u16 | al_shl(int64_t{1}, d)),
      xa_be_x64_ext_clr(lo, d)
    );
  } else if ((op == int64_t{33}) &&
    al_equal(al_nth(int64_t{2}, ins), int64_t{65535}) &&
    (!((u16 & al_shl(int64_t{1}, al_head(al_tail(ins)))) == int64_t{0}))) {
    const auto d = al_head(al_tail(ins));
    return al_list(
      xa_be_x64_ext_clr(u8, d),
      (u16 | al_shl(int64_t{1}, d)),
      xa_be_x64_ext_clr(lo, d)
    );
  } else if ((op == int64_t{32}) &&
    al_is_int(al_nth(int64_t{2}, ins)) &&
    (al_nth(int64_t{2}, ins) >= int64_t{0}) &&
    (al_nth(int64_t{2}, ins) <= int64_t{65535}) &&
    (!((u16 & al_shl(int64_t{1}, al_head(al_tail(ins)))) == int64_t{0}))) {
    const auto d = al_head(al_tail(ins));
    return al_list(
      xa_be_x64_ext_clr(u8, d),
      (u16 | al_shl(int64_t{1}, d)),
      xa_be_x64_ext_clr(lo, d)
    );
  } else if (op == int64_t{1}) {
    const auto d = al_head(al_tail(ins));
    const auto s = al_nth(int64_t{2}, ins);
    const auto bd = al_shl(int64_t{1}, d);
    const auto bs = al_shl(int64_t{1}, s);
    return al_list(
      al_if(((u8 & bs) == int64_t{0}), [&]() { return xa_be_x64_ext_clr(u8, d); }, [&]() { return (u8 | bd); }),
      al_if(((u16 & bs) == int64_t{0}), [&]() { return xa_be_x64_ext_clr(u16, d); }, [&]() { return (u16 | bd); }),
      al_if(((lo & bs) == int64_t{0}), [&]() { return xa_be_x64_ext_clr(lo, d); }, [&]() { return (lo | bd); })
    );
  } else if ((op == int64_t{14}) &&
    al_is_int(al_nth(int64_t{3}, ins)) &&
    (al_nth(int64_t{3}, ins) >= int64_t{0}) &&
    (al_nth(int64_t{3}, ins) <= int64_t{4096}) &&
    (!((lo & al_shl(int64_t{1}, al_nth(int64_t{2}, ins))) == int64_t{0}))) {
    const auto d = al_head(al_tail(ins));
    const auto b = al_shl(int64_t{1}, d);
    return al_list(xa_be_x64_ext_clr(u8, d), (u16 | b), xa_be_x64_ext_clr(lo, d));
  } else {
    const auto km = (int64_t{65535} ^ xa_be_x64_ext_def_mask(ins));
    return al_list((u8 & km), (u16 & km), (lo & km));
  }
}

/// Fold 16-bit byte-swap `(shr v 8) | ((shl v 8) & 0xff00)` into `(1 a v) (138 a) (35 a 16)` when `v` is proven u16.
// local
[[nodiscard]] AlVal xa_be_x64_ext_bs16_loop(auto xs, auto lt_m, auto lrc, auto u8, auto u16, auto lo, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    const auto r1 = al_tail(xs);
    if ((op == int64_t{28}) &&
      (al_head(al_tail(ins)) == al_nth(int64_t{2}, ins)) &&
      al_is_pair(r1) &&
      ((al_head(al_head(r1)) == int64_t{5}) || (al_head(al_head(r1)) == int64_t{6})) &&
      al_equal(al_head(al_tail(al_head(r1))), "s") &&
      al_is_pair(al_tail(r1)) &&
      (al_head(al_head(al_tail(r1))) == int64_t{10}) &&
      (al_head(al_tail(al_head(al_tail(r1)))) == al_head(al_tail(ins))) &&
      al_is_int(al_nth(int64_t{2}, al_head(al_tail(r1)))) &&
      (al_nth(int64_t{2}, al_head(al_tail(r1))) >= int64_t{0}) &&
      (al_nth(int64_t{2}, al_head(al_tail(r1))) <= int64_t{60000}) &&
      al_is_pair(al_tail(al_tail(r1))) &&
      ((al_head(al_head(al_tail(al_tail(r1)))) == int64_t{5}) ||
        (al_head(al_head(al_tail(al_tail(r1)))) == int64_t{6})) &&
      al_equal(al_head(al_tail(al_head(al_tail(al_tail(r1))))), "g")) {
      const auto b = al_shl(int64_t{1}, al_head(al_tail(ins)));
      return xa_be_x64_ext_bs16_loop(
        al_tail(al_tail(al_tail(r1))),
        lt_m,
        lrc,
        u8,
        (u16 | b),
        (lo | b),
        al_cons(al_head(al_tail(al_tail(r1))), al_cons(al_head(al_tail(r1)), al_cons(al_head(r1), al_cons(ins, acc))))
      );
    } else if ((op == int64_t{10}) &&
      al_is_int(al_nth(int64_t{2}, ins)) &&
      (al_nth(int64_t{2}, ins) >= int64_t{65535}) &&
      (!((u16 & al_shl(int64_t{1}, al_head(al_tail(ins)))) == int64_t{0})) &&
      al_is_pair(r1) &&
      ((al_head(al_head(r1)) == int64_t{5}) || (al_head(al_head(r1)) == int64_t{6})) &&
      al_equal(al_head(al_tail(al_head(r1))), "a") &&
      al_truthy(xa_be_x64_pp_flags_dead_p(al_tail(r1), int64_t{16}))) {
      return xa_be_x64_ext_bs16_loop(al_tail(r1), lt_m, lrc, u8, u16, lo, acc);
    } else if ((op == int64_t{56}) &&
      (!(al_head(al_tail(ins)) == al_nth(int64_t{2}, ins))) &&
      (!(al_is_null(xa_be_x64_ext_match_csum_fold(ins, r1, lrc))))) {
      const auto mf = xa_be_x64_ext_match_csum_fold(ins, r1, lrc);
      const auto res = al_nth(int64_t{0}, mf);
      const auto oth = al_nth(int64_t{1}, mf);
      const auto has_cl = al_nth(int64_t{4}, mf);
      return xa_be_x64_ext_bs16_loop(
        al_nth(int64_t{2}, mf),
        lt_m,
        lrc,
        al_if(al_truthy(has_cl), [&]() { return int64_t{0}; }, [&]() { return xa_be_x64_ext_clr(xa_be_x64_ext_clr(u8, res), oth); }),
        al_if(al_truthy(has_cl), [&]() { return al_shl(int64_t{1}, res); }, [&]() { return (xa_be_x64_ext_clr(u16, oth) | al_shl(int64_t{1}, res)); }),
        al_if(al_truthy(has_cl), [&]() { return int64_t{0}; }, [&]() { return xa_be_x64_ext_clr(xa_be_x64_ext_clr(lo, res), oth); }),
        al_append(al_nth(int64_t{3}, mf), acc)
      );
    } else if ((op == int64_t{1}) &&
      (!(al_head(al_tail(ins)) == al_nth(int64_t{2}, ins))) &&
      (!(al_head(al_tail(ins)) == int64_t{4})) &&
      (!(al_head(al_tail(ins)) == int64_t{5})) &&
      (!((u16 & al_shl(int64_t{1}, al_nth(int64_t{2}, ins))) == int64_t{0})) &&
      al_is_pair(r1) &&
      al_equal(al_head(r1), al_list(int64_t{35}, al_head(al_tail(ins)), int64_t{8})) &&
      al_is_pair(al_tail(r1)) &&
      al_equal(al_head(al_tail(r1)), al_list(int64_t{34}, al_nth(int64_t{2}, ins), int64_t{8})) &&
      al_is_pair(al_tail(al_tail(r1))) &&
      al_equal(al_head(al_tail(al_tail(r1))), al_list(int64_t{31}, al_nth(int64_t{2}, ins), int64_t{65280})) &&
      al_is_pair(al_tail(al_tail(al_tail(r1)))) &&
      al_equal(al_head(al_tail(al_tail(al_tail(r1)))), al_list(int64_t{25}, al_head(al_tail(ins)), al_nth(int64_t{2}, ins))) &&
      al_truthy(xa_be_x64_pp_overwrites_soon_p(
        al_nth(int64_t{2}, ins),
        al_tail(al_tail(al_tail(al_tail(r1)))),
        lt_m,
        int64_t{20}
      )) &&
      al_truthy(xa_be_x64_pp_flags_dead_p(al_tail(al_tail(al_tail(al_tail(r1)))), int64_t{16}))) {
      const auto a = al_head(al_tail(ins));
      const auto v = al_nth(int64_t{2}, ins);
      return xa_be_x64_ext_bs16_loop(
        al_tail(al_tail(al_tail(al_tail(r1)))),
        lt_m,
        lrc,
        xa_be_x64_ext_clr(u8, a),
        (u16 | al_shl(int64_t{1}, a)),
        xa_be_x64_ext_clr(lo, a),
        al_cons(al_list(int64_t{35}, a, int64_t{16}), al_cons(al_list(int64_t{138}, a), al_cons(al_list(int64_t{1}, a, v), acc)))
      );
    } else if ((op == int64_t{1}) &&
      (!(al_head(al_tail(ins)) == al_nth(int64_t{2}, ins))) &&
      (!(al_head(al_tail(ins)) == int64_t{4})) &&
      (!(al_head(al_tail(ins)) == int64_t{5})) &&
      (!((u16 & al_shl(int64_t{1}, al_nth(int64_t{2}, ins))) == int64_t{0})) &&
      al_is_pair(r1) &&
      al_equal(al_head(r1), al_list(int64_t{35}, al_head(al_tail(ins)), int64_t{8})) &&
      al_is_pair(al_tail(r1)) &&
      (al_head(al_head(al_tail(r1))) == int64_t{1}) &&
      (al_nth(int64_t{2}, al_head(al_tail(r1))) == al_nth(int64_t{2}, ins)) &&
      al_truthy([&]() -> AlVal {
        const auto a = al_head(al_tail(ins));
        const auto v = al_nth(int64_t{2}, ins);
        const auto b = al_head(al_tail(al_head(al_tail(r1))));
        const auto r3 = al_tail(al_tail(r1));
        return al_and(
          (!(b == a)),
          [&]() -> AlVal {
            return al_and(
              (!(b == v)),
              [&]() -> AlVal {
                return al_and(
                  (!(b == int64_t{4})),
                  [&]() -> AlVal {
                    return al_and(
                      (!(b == int64_t{5})),
                      [&]() -> AlVal {
                        return al_and(
                          al_is_pair(r3),
                          [&]() -> AlVal {
                            return al_and(
                              al_equal(al_head(r3), al_list(int64_t{34}, b, int64_t{8})),
                              [&]() -> AlVal {
                                return al_and(
                                  al_is_pair(al_tail(r3)),
                                  [&]() -> AlVal {
                                    return al_and(
                                      al_equal(al_head(al_tail(r3)), al_list(int64_t{31}, b, int64_t{65280})),
                                      [&]() -> AlVal {
                                        return al_and(
                                          al_is_pair(al_tail(al_tail(r3))),
                                          [&]() -> AlVal {
                                            return al_and(
                                              al_equal(al_head(al_tail(al_tail(r3))), al_list(int64_t{25}, a, b)),
                                              [&]() -> AlVal {
                                                return al_and(
                                                  xa_be_x64_pp_overwrites_soon_p(b, al_tail(al_tail(al_tail(r3))), lt_m, int64_t{20}),
                                                  [&]() -> AlVal {
                                                    return xa_be_x64_pp_flags_dead_p(al_tail(al_tail(al_tail(r3))), int64_t{16});
                                                  }
                                                );
                                              }
                                            );
                                          }
                                        );
                                      }
                                    );
                                  }
                                );
                              }
                            );
                          }
                        );
                      }
                    );
                  }
                );
              }
            );
          }
        );
      }())) {
      const auto a = al_head(al_tail(ins));
      const auto v = al_nth(int64_t{2}, ins);
      const auto tail = al_tail(al_tail(al_tail(al_tail(al_tail(r1)))));
      return xa_be_x64_ext_bs16_loop(
        tail,
        lt_m,
        lrc,
        xa_be_x64_ext_clr(u8, a),
        (u16 | al_shl(int64_t{1}, a)),
        xa_be_x64_ext_clr(lo, a),
        al_cons(al_list(int64_t{35}, a, int64_t{16}), al_cons(al_list(int64_t{138}, a), al_cons(al_list(int64_t{1}, a, v), acc)))
      );
    } else {
      const auto st = xa_be_x64_ext_step_u16m(ins, u8, u16, lo);
      return xa_be_x64_ext_bs16_loop(
        r1,
        lt_m,
        lrc,
        al_nth(int64_t{0}, st),
        al_nth(int64_t{1}, st),
        al_nth(int64_t{2}, st),
        al_cons(ins, acc)
      );
    }
  }
}

/// Match 4-instruction 16-bit fold step `(1 dst src) (31 dst 65535) (35 src 16) (23 dst src)`; returns `(rev-4 . tail)`.
// local
[[nodiscard]] AlVal xa_be_x64_ext_match_f16(auto xs, auto dst, auto src) {
  if (al_is_pair(xs) &&
    al_equal(al_head(xs), al_list(int64_t{1}, dst, src)) &&
    al_is_pair(al_tail(xs)) &&
    al_equal(al_head(al_tail(xs)), al_list(int64_t{31}, dst, int64_t{65535})) &&
    al_is_pair(al_tail(al_tail(xs))) &&
    al_equal(al_head(al_tail(al_tail(xs))), al_list(int64_t{35}, src, int64_t{16})) &&
    al_is_pair(al_tail(al_tail(al_tail(xs)))) &&
    al_equal(al_head(al_tail(al_tail(al_tail(xs)))), al_list(int64_t{23}, dst, src))) {
    return al_cons(al_list(
      al_head(al_tail(al_tail(al_tail(xs)))),
      al_head(al_tail(al_tail(xs))),
      al_head(al_tail(xs)),
      al_head(xs)
    ), al_tail(al_tail(al_tail(al_tail(xs)))));
  } else {
    return nullptr;
  }
}

/// Match full 64->16-bit 1's-complement fold `(56 d s) (35 s 32) (23 d s)` + 3x `f16` steps (+ optional `xor 0xffff`
/// and single-reference `jne L; mov s, 65535; (0 L)` clamp). Returns `(list res other tail rev has-cl)` or nil.
// local
[[nodiscard]] AlVal xa_be_x64_ext_match_csum_fold(auto ins, auto r1, auto lrc) {
  const auto d = al_head(al_tail(ins));
  const auto s = al_nth(int64_t{2}, ins);
  if (!(al_is_pair(r1) &&
    al_equal(al_head(r1), al_list(int64_t{35}, s, int64_t{32})) &&
    al_is_pair(al_tail(r1)) &&
    al_equal(al_head(al_tail(r1)), al_list(int64_t{23}, d, s)))) {
    return nullptr;
  } else {
    const auto p0 = al_list(al_head(al_tail(r1)), al_head(r1), ins);
    const auto m1 = xa_be_x64_ext_match_f16(al_tail(al_tail(r1)), s, d);
    if (al_is_null(m1)) {
      return nullptr;
    } else {
      const auto m2 = xa_be_x64_ext_match_f16(al_tail(m1), d, s);
      if (al_is_null(m2)) {
        return nullptr;
      } else {
        const auto m3 = xa_be_x64_ext_match_f16(al_tail(m2), s, d);
        if (al_is_null(m3)) {
          return nullptr;
        } else {
          const auto acc0 = al_append(al_head(m3), al_append(al_head(m2), al_append(al_head(m1), p0)));
          const auto t0 = al_tail(m3);
          const auto has_x = (al_is_pair(t0) && al_equal(al_head(t0), al_list(int64_t{33}, s, int64_t{65535})));
          const auto acc1 = al_if(al_truthy(has_x), [&]() { return al_cons(al_head(t0), acc0); }, [&]() { return acc0; });
          const auto t1 = al_if(al_truthy(has_x), [&]() { return al_tail(t0); }, [&]() { return t0; });
          const auto has_cl = al_and(
            has_x,
            [&]() -> AlVal {
              return (al_is_pair(t1) &&
                ((al_head(al_head(t1)) == int64_t{5}) || (al_head(al_head(t1)) == int64_t{6})) &&
                al_equal(al_head(al_tail(al_head(t1))), "ne") &&
                al_is_pair(al_tail(t1)) &&
                al_equal(al_head(al_tail(t1)), al_list(int64_t{4}, s, int64_t{65535})) &&
                al_is_pair(al_tail(al_tail(t1))) &&
                al_equal(al_head(al_tail(al_tail(t1))), al_list(int64_t{0}, al_nth(int64_t{2}, al_head(t1)))) &&
                (al_if(al_has(lrc, al_nth(int64_t{2}, al_head(t1))), [&]() { return al_get(lrc, al_nth(int64_t{2}, al_head(t1))); }, [&]() { return int64_t{0}; }) == int64_t{1}));
            }
          );
          if (al_truthy(has_cl)) {
            return al_list(
              s,
              d,
              al_tail(al_tail(al_tail(t1))),
              al_cons(al_head(al_tail(al_tail(t1))), al_cons(al_head(al_tail(t1)), al_cons(al_head(t1), acc1))),
              true
            );
          } else {
            return al_list(s, d, t1, acc1, nullptr);
          }
        }
      }
    }
  }
}

/// Fold `(4 m 4294967295)` (`0xffffffff`) followed by 1..2 32-bit zero-extension masks (`(1 d s) (26 d m)` and/or
/// `(26 m s2)`) into zero-extending 32-bit `mov r32, r32` (`56`), dropping `(4 m 0xffffffff)` when `m` dies.
// local
[[nodiscard]] AlVal xa_be_x64_ext_try_zext32(auto ins, auto r1, auto lt_m) {
  const auto m = al_head(al_tail(ins));
  if ((m == int64_t{4}) ||
    (m == int64_t{5}) ||
    (!(al_equal(al_nth(int64_t{2}, ins), int64_t{4294967295LL}))) ||
    al_is_null(r1)) {
    return nullptr;
  } else {
    const auto i1 = al_head(r1);
    const auto r2 = al_tail(r1);
    if ((al_head(i1) == int64_t{1}) &&
      (!(al_head(al_tail(i1)) == m)) &&
      (!(al_nth(int64_t{2}, i1) == m)) &&
      (!(al_head(al_tail(i1)) == int64_t{4})) &&
      (!(al_head(al_tail(i1)) == int64_t{5})) &&
      al_is_pair(r2) &&
      (al_head(al_head(r2)) == int64_t{26}) &&
      (al_head(al_tail(al_head(r2))) == al_head(al_tail(i1))) &&
      (al_nth(int64_t{2}, al_head(r2)) == m) &&
      al_truthy(xa_be_x64_pp_flags_dead_p(al_tail(r2), int64_t{16}))) {
      const auto d = al_head(al_tail(i1));
      const auto s = al_nth(int64_t{2}, i1);
      const auto tail = al_tail(r2);
      const auto p2 = xa_be_x64_ext_scan_zext32_second(m, tail, lt_m, int64_t{4}, nullptr);
      if (!al_is_null(p2)) {
        return al_cons(xa_append_fast(al_head(p2), al_list(al_list(int64_t{56}, d, s))), al_tail(p2));
      } else if (al_truthy(xa_be_x64_pp_overwrites_soon_p(m, tail, lt_m, int64_t{12}))) {
        return al_cons(al_list(al_list(int64_t{56}, d, s)), tail);
      } else {
        return nullptr;
      }
    } else if ((al_head(i1) == int64_t{26}) &&
      (al_head(al_tail(i1)) == m) &&
      (!(al_nth(int64_t{2}, i1) == m)) &&
      al_truthy(xa_be_x64_pp_flags_dead_p(r2, int64_t{16}))) {
      return al_cons(al_list(al_list(int64_t{56}, m, al_nth(int64_t{2}, i1))), r2);
    } else {
      return nullptr;
    }
  }
}

/// Scan up to `fuel` `m`-free instructions for `(26 m s2)` (flags dead afterward) to replace with `(56 m s2)`.
// local
[[nodiscard]] AlVal xa_be_x64_ext_scan_zext32_second(auto m, auto xs, auto lt_m, int64_t fuel, auto acc) {
  if (al_is_null(xs) || (fuel <= int64_t{0})) {
    return nullptr;
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    const auto rest = al_tail(xs);
    if ((op == int64_t{26}) &&
      (al_head(al_tail(ins)) == m) &&
      (!(al_nth(int64_t{2}, ins) == m)) &&
      al_truthy(xa_be_x64_pp_flags_dead_p(rest, int64_t{16}))) {
      return al_cons(al_cons(al_list(int64_t{56}, m, al_nth(int64_t{2}, ins)), acc), rest);
    } else if (((op == int64_t{35}) ||
        (op == int64_t{34}) ||
        (op == int64_t{36}) ||
        (op == int64_t{11}) ||
        (op == int64_t{12})) &&
      (!(al_head(al_tail(ins)) == m))) {
      return xa_be_x64_ext_scan_zext32_second(
        m,
        rest,
        lt_m,
        al_fx_sub(fuel, int64_t{1}),
        al_cons(ins, acc)
      );
    } else if (((op == int64_t{23}) ||
        (op == int64_t{24}) ||
        (op == int64_t{25}) ||
        (op == int64_t{27}) ||
        (op == int64_t{1})) &&
      (!(al_head(al_tail(ins)) == m)) &&
      (!(al_nth(int64_t{2}, ins) == m))) {
      return xa_be_x64_ext_scan_zext32_second(
        m,
        rest,
        lt_m,
        al_fx_sub(fuel, int64_t{1}),
        al_cons(ins, acc)
      );
    } else {
      return nullptr;
    }
  }
}

/// Fold `(4 m 0xffffffff)` + `and` into `(56 d s)` and drop local duplicate `(22 a b) (5/6 cc trap)` bounds checks.
// local
[[nodiscard]] AlVal xa_be_x64_ext_zext_dup_loop(auto xs, auto lt_m, auto p_a, auto p_b, auto p_cc, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    const auto r1 = al_tail(xs);
    if ((op == int64_t{4}) && (!(al_is_null(xa_be_x64_ext_try_zext32(ins, r1, lt_m))))) {
      const auto m = xa_be_x64_ext_try_zext32(ins, r1, lt_m);
      return xa_be_x64_ext_zext_dup_loop(
        al_tail(m),
        lt_m,
        int64_t{-1},
        int64_t{-1},
        "",
        al_append(al_head(m), acc)
      );
    } else if ((op == int64_t{22}) &&
      al_is_pair(r1) &&
      ((al_head(al_head(r1)) == int64_t{5}) || (al_head(al_head(r1)) == int64_t{6})) &&
      al_truthy(xa_be_x64_sp_trap_lbl_p(al_nth(int64_t{2}, al_head(r1)), lt_m))) {
      const auto a = al_head(al_tail(ins));
      const auto b = al_nth(int64_t{2}, ins);
      const auto cc = al_head(al_tail(al_head(r1)));
      if ((a == p_a) &&
        (b == p_b) &&
        al_equal(cc, p_cc) &&
        al_truthy(xa_be_x64_pp_flags_dead_p(al_tail(r1), int64_t{16}))) {
        return xa_be_x64_ext_zext_dup_loop(al_tail(r1), lt_m, p_a, p_b, p_cc, acc);
      } else {
        return xa_be_x64_ext_zext_dup_loop(
          al_tail(r1),
          lt_m,
          a,
          b,
          cc,
          al_cons(al_head(r1), al_cons(ins, acc))
        );
      }
    } else if ((op == int64_t{0}) ||
      (op == int64_t{5}) ||
      (op == int64_t{6}) ||
      (op == int64_t{7}) ||
      (op == int64_t{8}) ||
      (op == int64_t{9}) ||
      (op == int64_t{21}) ||
      (op == int64_t{59}) ||
      (op == int64_t{60})) {
      return xa_be_x64_ext_zext_dup_loop(r1, lt_m, int64_t{-1}, int64_t{-1}, "", al_cons(ins, acc));
    } else {
      const auto dm = xa_be_x64_ext_def_mask(ins);
      const auto keep = ((p_a >= int64_t{0}) &&
        ((dm & al_shl(int64_t{1}, p_a)) == int64_t{0}) &&
        ((dm & al_shl(int64_t{1}, p_b)) == int64_t{0}));
      return xa_be_x64_ext_zext_dup_loop(
        r1,
        lt_m,
        al_if(al_truthy(keep), [&]() { return p_a; }, [&]() { return int64_t{-1}; }),
        al_if(al_truthy(keep), [&]() { return p_b; }, [&]() { return int64_t{-1}; }),
        al_if(al_truthy(keep), [&]() { return p_cc; }, [&]() { return ""; }),
        al_cons(ins, acc)
      );
    }
  }
}

/// Extended post-liveness micro-peepholes for `single-ret-p` functions (u16-join/pair, lea+mem, bs16, zext32, dup-cmp).
/// Fails closed if the function contains any indirect register jump (`op 60`).
[[nodiscard]] AlVal xa_be_x64_pp_ext_pass(auto ir) {
  if (al_is_null(ir) || al_truthy(xa_be_x64_ext_has_indirect_p(ir))) {
    return ir;
  } else {
    const auto lt1 = xa_be_x64_pp_lbl_tails(ir, AlMap{});
    const auto lrc1 = xa_be_x64_ext_lbl_refs(ir, AlMap{});
    const auto ir1 = xa_be_x64_ext_u16_lea_loop(ir, lt1, lrc1, nullptr);
    const auto lt2 = xa_be_x64_pp_lbl_tails(ir1, AlMap{});
    const auto ir2 = xa_be_x64_ext_u16_pair_loop(ir1, lt2, nullptr);
    const auto lt3 = xa_be_x64_pp_lbl_tails(ir2, AlMap{});
    const auto lrc3 = xa_be_x64_ext_lbl_refs(ir2, AlMap{});
    const auto ir3 = xa_be_x64_ext_bs16_loop(ir2, lt3, lrc3, int64_t{0}, int64_t{0}, int64_t{0}, nullptr);
    const auto lt4 = xa_be_x64_pp_lbl_tails(ir3, AlMap{});
    return xa_be_x64_ext_zext_dup_loop(ir3, lt4, int64_t{-1}, int64_t{-1}, "", nullptr);
  }
}

/// Mark every `[rbp+off]` slot touched by non-64-bit, address-taking, or overlapping accesses as ineligible.
/// Fails closed (`nil`) if any body op writes `rbp`/`rsp` or reads/escapes `rbp` (5) or `rsp` (4) outside epilogue.
// local
[[nodiscard]] AlVal xa_be_x64_sp_scan_rbp(auto xs, auto bad_m, auto offs_m) {
  if (al_is_null(xs)) {
    return al_cons(bad_m, offs_m);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if ((op == int64_t{2}) && (al_nth(int64_t{2}, ins) == int64_t{5})) {
      if ((al_head(al_tail(ins)) == int64_t{5}) || (al_head(al_tail(ins)) == int64_t{4})) {
        return nullptr;
      } else {
        const auto off = al_nth(int64_t{3}, ins);
        return xa_be_x64_sp_scan_rbp(
          al_tail(xs),
          al_if(((off >= int64_t{-8}) || (!((off & int64_t{7}) == int64_t{0}))), [&]() { return al_put(bad_m, off, true); }, [&]() { return bad_m; }),
          al_put(offs_m, off, al_fx_add(al_if(al_has(offs_m, off), [&]() { return al_get(offs_m, off); }, [&]() { return int64_t{0}; }), int64_t{1}))
        );
      }
    } else if (((op == int64_t{3}) || (op == int64_t{142})) && (al_nth(int64_t{1}, ins) == int64_t{5})) {
      if ((op == int64_t{3}) &&
        ((al_nth(int64_t{3}, ins) == int64_t{5}) || (al_nth(int64_t{3}, ins) == int64_t{4}))) {
        return nullptr;
      } else {
        const auto off = al_nth(int64_t{2}, ins);
        return xa_be_x64_sp_scan_rbp(
          al_tail(xs),
          al_if(((off >= int64_t{-8}) || (!((off & int64_t{7}) == int64_t{0}))), [&]() { return al_put(bad_m, off, true); }, [&]() { return bad_m; }),
          al_put(offs_m, off, al_fx_add(al_if(al_has(offs_m, off), [&]() { return al_get(offs_m, off); }, [&]() { return int64_t{0}; }), int64_t{1}))
        );
      }
    } else if (al_equal(ins, sexp(int64_t{18}, int64_t{5})) ||
      al_equal(ins, sexp(int64_t{19}, int64_t{5})) ||
      al_equal(ins, sexp(int64_t{1}, int64_t{5}, int64_t{4})) ||
      al_equal(ins, sexp(int64_t{1}, int64_t{4}, int64_t{5}))) {
      return xa_be_x64_sp_scan_rbp(al_tail(xs), bad_m, offs_m);
    } else if (al_truthy(xa_be_x64_sp_mentions_reg_p(ins, int64_t{5})) ||
      al_truthy(xa_be_x64_sp_mentions_reg_p(ins, int64_t{4}))) {
      return nullptr;
    } else {
      return xa_be_x64_sp_scan_rbp(al_tail(xs), bad_m, offs_m);
    }
  }
}

/// True when `ins` uses GPR `r` in any explicit operand position (conservative `t` on unknown ops).
// local
[[nodiscard]] AlVal xa_be_x64_sp_mentions_reg_p(auto ins, auto r) {
  const auto op = al_head(ins);
  if ((op == int64_t{0}) ||
    (op == int64_t{5}) ||
    (op == int64_t{6}) ||
    (op == int64_t{7}) ||
    (op == int64_t{8}) ||
    (op == int64_t{9}) ||
    (op == int64_t{20}) ||
    (op == int64_t{21}) ||
    (op == int64_t{50}) ||
    (op == int64_t{51}) ||
    (op == int64_t{52}) ||
    (op == int64_t{75}) ||
    (op == int64_t{186}) ||
    (op == int64_t{191})) {
    return nullptr;
  } else if ((op == int64_t{1}) ||
    (op == int64_t{2}) ||
    (op == int64_t{14}) ||
    (op == int64_t{22}) ||
    (op == int64_t{23}) ||
    (op == int64_t{24}) ||
    (op == int64_t{25}) ||
    (op == int64_t{26}) ||
    (op == int64_t{27}) ||
    (op == int64_t{28}) ||
    (op == int64_t{29}) ||
    (op == int64_t{30}) ||
    (op == int64_t{37}) ||
    (op == int64_t{38}) ||
    (op == int64_t{56}) ||
    (op == int64_t{69}) ||
    (op == int64_t{77}) ||
    (op == int64_t{78}) ||
    (op == int64_t{135}) ||
    (op == int64_t{139}) ||
    (op == int64_t{143}) ||
    (op == int64_t{245}) ||
    (op == int64_t{163}) ||
    (op == int64_t{189})) {
    return ((al_nth(int64_t{1}, ins) == r) || (al_nth(int64_t{2}, ins) == r));
  } else if ((op == int64_t{3}) ||
    (op == int64_t{39}) ||
    (op == int64_t{72}) ||
    (op == int64_t{73}) ||
    (op == int64_t{74}) ||
    (op == int64_t{136}) ||
    (op == int64_t{144})) {
    return ((al_nth(int64_t{1}, ins) == r) || (al_nth(int64_t{3}, ins) == r));
  } else if ((op == int64_t{4}) ||
    (op == int64_t{10}) ||
    (op == int64_t{11}) ||
    (op == int64_t{12}) ||
    (op == int64_t{13}) ||
    (op == int64_t{15}) ||
    (op == int64_t{16}) ||
    (op == int64_t{18}) ||
    (op == int64_t{19}) ||
    (op == int64_t{31}) ||
    (op == int64_t{32}) ||
    (op == int64_t{33}) ||
    (op == int64_t{34}) ||
    (op == int64_t{35}) ||
    (op == int64_t{36}) ||
    (op == int64_t{57}) ||
    (op == int64_t{58}) ||
    (op == int64_t{61}) ||
    (op == int64_t{62}) ||
    (op == int64_t{63}) ||
    (op == int64_t{64}) ||
    (op == int64_t{65}) ||
    (op == int64_t{66}) ||
    (op == int64_t{238}) ||
    (op == int64_t{67}) ||
    (op == int64_t{70}) ||
    (op == int64_t{137}) ||
    (op == int64_t{138}) ||
    (op == int64_t{207}) ||
    (op == int64_t{141}) ||
    (op == int64_t{142}) ||
    (op == int64_t{183})) {
    return (al_nth(int64_t{1}, ins) == r);
  } else if ((op == int64_t{40}) ||
    (op == int64_t{41}) ||
    (op == int64_t{42}) ||
    (op == int64_t{43}) ||
    (op == int64_t{44}) ||
    (op == int64_t{45}) ||
    (op == int64_t{120}) ||
    (op == int64_t{148}) ||
    (op == int64_t{187}) ||
    (op == int64_t{188}) ||
    (op == int64_t{190}) ||
    (op == int64_t{246}) ||
    (op == int64_t{247}) ||
    (op == int64_t{248})) {
    return ((al_nth(int64_t{1}, ins) == r) ||
      (al_nth(int64_t{2}, ins) == r) ||
      (al_nth(int64_t{3}, ins) == r));
  } else if ((op == int64_t{76}) || (op == int64_t{145})) {
    return ((al_nth(int64_t{2}, ins) == r) || (al_nth(int64_t{3}, ins) == r));
  } else if ((op == int64_t{17}) || (op == int64_t{140})) {
    return (al_nth(int64_t{2}, ins) == r);
  } else {
    return true;
  }
}

/// Index instructions into a vector and map each local label `(0 L)` to its vector index.
// local
[[nodiscard]] AlVal xa_be_x64_sp_index_ir(auto xs, auto idx, auto lbl_m, auto acc) {
  if (al_is_null(xs)) {
    return al_cons(al_vec_from_list(al_reverse(acc)), lbl_m);
  } else {
    const auto ins = al_head(xs);
    const auto lm1 = al_if((al_head(ins) == int64_t{0}), [&]() { return al_put(lbl_m, al_nth(int64_t{1}, ins), idx); }, [&]() { return lbl_m; });
    return xa_be_x64_sp_index_ir(al_tail(xs), al_fx_add(idx, int64_t{1}), lm1, al_cons(ins, acc));
  }
}

/// Count definitions of each callee-saved GPR (`3, 12, 13, 14, 15`) across `v` (outside prologue/epilogue saves and direct calls).
// local
[[nodiscard]] AlVal xa_be_x64_sp_cs_defs(auto v, auto i, auto n, auto save_off_m, auto cnt_m, auto idx_m) {
  if (i >= n) {
    return al_cons(cnt_m, idx_m);
  } else {
    const auto ins = al_vec_ref(v, i);
    const auto op = al_head(ins);
    if ((op == int64_t{9}) ||
      ((op == int64_t{2}) &&
        (al_nth(int64_t{2}, ins) == int64_t{5}) &&
        al_has(save_off_m, al_nth(int64_t{3}, ins)))) {
      return xa_be_x64_sp_cs_defs(v, al_fx_add(i, int64_t{1}), n, save_off_m, cnt_m, idx_m);
    } else {
      const auto dm = (xa_be_x64_ext_def_mask(ins) & int64_t{61448});
      if (dm == int64_t{0}) {
        return xa_be_x64_sp_cs_defs(v, al_fx_add(i, int64_t{1}), n, save_off_m, cnt_m, idx_m);
      } else {
        const auto c1 = xa_be_x64_sp_add_cs_bits(
          dm,
          cnt_m,
          sexp(int64_t{3}, int64_t{12}, int64_t{13}, int64_t{14}, int64_t{15})
        );
        const auto ix1 = xa_be_x64_sp_set_cs_idx(
          dm,
          i,
          idx_m,
          sexp(int64_t{3}, int64_t{12}, int64_t{13}, int64_t{14}, int64_t{15})
        );
        return xa_be_x64_sp_cs_defs(v, al_fx_add(i, int64_t{1}), n, save_off_m, c1, ix1);
      }
    }
  }
}

/// Increment def counts for callee-saved regs set in bitmask `dm`.
// local
[[nodiscard]] AlVal xa_be_x64_sp_add_cs_bits(auto dm, auto m, auto rs) {
  if (al_is_null(rs)) {
    return m;
  } else {
    const auto r = al_head(rs);
    return xa_be_x64_sp_add_cs_bits(
      dm,
      al_if(((dm & al_shl(int64_t{1}, r)) == int64_t{0}), [&]() { return m; }, [&]() { return al_put(m, r, al_fx_add(al_if(al_has(m, r), [&]() { return al_get(m, r); }, [&]() { return int64_t{0}; }), int64_t{1})); }),
      al_tail(rs)
    );
  }
}

/// Record instruction index `i` for callee-saved regs set in bitmask `dm`.
// local
[[nodiscard]] AlVal xa_be_x64_sp_set_cs_idx(auto dm, auto i, auto m, auto rs) {
  if (al_is_null(rs)) {
    return m;
  } else {
    const auto r = al_head(rs);
    return xa_be_x64_sp_set_cs_idx(
      dm,
      i,
      al_if(((dm & al_shl(int64_t{1}, r)) == int64_t{0}), [&]() { return m; }, [&]() { return al_put(m, r, i); }),
      al_tail(rs)
    );
  }
}

/// Exact 2-state `(idx . dirty)` BFS from `store-idx + 1` proving zero writes to callee-saved reg `xreg` occur on
/// any CFG path from `store-idx` to any load `(2 _ 5 off)` (stopping at re-definition `store-idx`, `ret`, or traps).
// local
[[nodiscard]] AlVal xa_be_x64_sp_x_clean_p(auto v, auto n, auto lbl_m, auto store_idx, auto off, auto xreg, auto work, auto vis) {
  if (al_is_null(work)) {
    return true;
  } else {
    const auto st = al_head(work);
    const auto i = al_head(st);
    const auto dirty = al_tail(st);
    const auto key = (al_shl(i, int64_t{1}) | dirty);
    const auto rest = al_tail(work);
    if ((i < int64_t{0}) || (i >= n) || (i == store_idx) || al_has(vis, key)) {
      return xa_be_x64_sp_x_clean_p(v, n, lbl_m, store_idx, off, xreg, rest, vis);
    } else {
      const auto vis1 = al_put(vis, key, true);
      const auto ins = al_vec_ref(v, i);
      const auto op = al_head(ins);
      if ((dirty == int64_t{1}) &&
        (op == int64_t{2}) &&
        (al_nth(int64_t{2}, ins) == int64_t{5}) &&
        (al_nth(int64_t{3}, ins) == off)) {
        return nullptr;
      } else if ((op == int64_t{60}) ||
        (op == int64_t{59}) ||
        (op == int64_t{46}) ||
        (op == int64_t{47}) ||
        (op == int64_t{48}) ||
        (op == int64_t{49})) {
        return nullptr;
      } else if (op == int64_t{21}) {
        return xa_be_x64_sp_x_clean_p(v, n, lbl_m, store_idx, off, xreg, rest, vis1);
      } else if (((op == int64_t{7}) || (op == int64_t{8})) &&
        al_truthy(xa_be_x64_noreturn_rt_p(al_nth(int64_t{1}, ins)))) {
        return xa_be_x64_sp_x_clean_p(v, n, lbl_m, store_idx, off, xreg, rest, vis1);
      } else if ((op == int64_t{9}) && al_truthy(xa_be_x64_noreturn_rt_p(al_nth(int64_t{1}, ins)))) {
        return xa_be_x64_sp_x_clean_p(v, n, lbl_m, store_idx, off, xreg, rest, vis1);
      } else if ((op == int64_t{7}) || (op == int64_t{8})) {
        const auto tgt = al_if(al_has(lbl_m, al_nth(int64_t{1}, ins)), [&]() { return al_get(lbl_m, al_nth(int64_t{1}, ins)); }, [&]() { return int64_t{-1}; });
        if (tgt < int64_t{0}) {
          return nullptr;
        } else {
          return xa_be_x64_sp_x_clean_p(
            v,
            n,
            lbl_m,
            store_idx,
            off,
            xreg,
            al_cons(al_cons(tgt, dirty), rest),
            vis1
          );
        }
      } else if ((op == int64_t{5}) || (op == int64_t{6})) {
        const auto tgt = al_nth(int64_t{2}, ins);
        if (al_truthy(xa_be_x64_noreturn_rt_p(tgt))) {
          return xa_be_x64_sp_x_clean_p(
            v,
            n,
            lbl_m,
            store_idx,
            off,
            xreg,
            al_cons(al_cons(al_fx_add(i, int64_t{1}), dirty), rest),
            vis1
          );
        } else if (al_has(lbl_m, tgt)) {
          return xa_be_x64_sp_x_clean_p(
            v,
            n,
            lbl_m,
            store_idx,
            off,
            xreg,
            al_cons(al_cons(al_get(lbl_m, tgt), dirty), al_cons(al_cons(al_fx_add(i, int64_t{1}), dirty), rest)),
            vis1
          );
        } else {
          return nullptr;
        }
      } else {
        const auto writes_x = ((!(op == int64_t{9})) &&
          (!((xa_be_x64_ext_def_mask(ins) & al_shl(int64_t{1}, xreg)) == int64_t{0})));
        const auto d1 = al_if(al_truthy(writes_x), [&]() { return int64_t{1}; }, [&]() { return dirty; });
        return xa_be_x64_sp_x_clean_p(
          v,
          n,
          lbl_m,
          store_idx,
          off,
          xreg,
          al_cons(al_cons(al_fx_add(i, int64_t{1}), d1), rest),
          vis1
        );
      }
    }
  }
}

/// Inspect spill slot `off` in body vector `v`: returns `(list kind store-idx base-r x-r disp)` where `kind` is
/// `'remat` (delete store, emit `lea disp(base-r, x-r, 1)`) or `'fold` (fold `base-r` into store), or nil.
// local
[[nodiscard]] AlVal xa_be_x64_sp_check_add_slot(auto v, auto n, auto lbl_m, auto lt_m, auto off, auto cs_cnt, auto cs_idx) {
  const auto st = xa_be_x64_sp_scan_slot_uses(
    v,
    int64_t{0},
    n,
    lt_m,
    off,
    int64_t{-1},
    int64_t{0},
    int64_t{-1},
    int64_t{0}
  );
  if (al_is_null(st) ||
    (!(al_nth(int64_t{1}, st) == int64_t{1})) ||
    (al_nth(int64_t{3}, st) <= int64_t{0}) ||
    (al_nth(int64_t{2}, st) < int64_t{0})) {
    return nullptr;
  } else {
    const auto sidx = al_nth(int64_t{0}, st);
    const auto base_r = al_nth(int64_t{2}, st);
    if ((sidx <= int64_t{0}) ||
      (!(al_if(al_has(cs_cnt, base_r), [&]() { return al_get(cs_cnt, base_r); }, [&]() { return int64_t{0}; }) == int64_t{1})) ||
      (al_get(cs_idx, base_r) >= sidx)) {
      return nullptr;
    } else {
      const auto sins = al_vec_ref(v, sidx);
      const auto pins = al_vec_ref(v, al_fx_sub(sidx, int64_t{1}));
      if (!((al_head(sins) == int64_t{3}) &&
        (al_nth(int64_t{1}, sins) == int64_t{5}) &&
        (al_nth(int64_t{2}, sins) == off) &&
        (al_head(pins) == int64_t{14}) &&
        (al_head(al_tail(pins)) == al_nth(int64_t{3}, sins)) &&
        (!(al_nth(int64_t{2}, pins) == int64_t{4})) &&
        (!(al_nth(int64_t{2}, pins) == int64_t{5})) &&
        (!(al_nth(int64_t{2}, pins) == base_r)) &&
        (!(al_head(al_tail(pins)) == int64_t{4})) &&
        (!(al_head(al_tail(pins)) == int64_t{5})) &&
        al_truthy(xa_be_x64_i32_fits(al_nth(int64_t{3}, pins))) &&
        al_truthy(xa_be_x64_pp_overwrites_soon_p(
          al_nth(int64_t{3}, sins),
          xa_be_x64_sp_vec_tail(v, al_fx_add(sidx, int64_t{1}), n, nullptr),
          lt_m,
          int64_t{32}
        )))) {
        return nullptr;
      } else {
        const auto xr = al_nth(int64_t{2}, pins);
        const auto disp = al_nth(int64_t{3}, pins);
        if (((xr == int64_t{3}) ||
            (xr == int64_t{12}) ||
            (xr == int64_t{13}) ||
            (xr == int64_t{14}) ||
            (xr == int64_t{15})) &&
          al_truthy(xa_be_x64_sp_x_clean_p(
            v,
            n,
            lbl_m,
            sidx,
            off,
            xr,
            al_list(al_cons(al_fx_add(sidx, int64_t{1}), int64_t{0})),
            AlMap{}
          ))) {
          return al_list(al_sym("remat"), sidx, base_r, xr, disp);
        } else if (al_nth(int64_t{3}, st) >= int64_t{2}) {
          return al_list(al_sym("fold"), sidx, base_r, xr, disp);
        } else {
          return nullptr;
        }
      }
    }
  }
}

/// Build a short tail list of up to 40 instructions from `v` starting at `i` for dead-register/flag checks.
// local
[[nodiscard]] AlVal xa_be_x64_sp_vec_tail(auto v, auto i, auto n, auto acc) {
  if ((i >= n) || (xa_list_len(acc) >= int64_t{40})) {
    return al_reverse(acc);
  } else {
    return xa_be_x64_sp_vec_tail(v, al_fx_add(i, int64_t{1}), n, al_cons(al_vec_ref(v, i), acc));
  }
}

/// Scan all stores and loads of `[rbp+off]` in `v`, verifying every load is `(2 d 5 off) (23 d B)` with same `B`.
// local
[[nodiscard]] AlVal xa_be_x64_sp_scan_slot_uses(auto v, auto i, auto n, auto lt_m, auto off, auto sidx, auto scnt, auto base_r, auto lcnt) {
  if (i >= n) {
    return al_list(sidx, scnt, base_r, lcnt);
  } else {
    const auto ins = al_vec_ref(v, i);
    const auto op = al_head(ins);
    if ((op == int64_t{3}) &&
      (al_nth(int64_t{1}, ins) == int64_t{5}) &&
      (al_nth(int64_t{2}, ins) == off)) {
      return xa_be_x64_sp_scan_slot_uses(
        v,
        al_fx_add(i, int64_t{1}),
        n,
        lt_m,
        off,
        i,
        al_fx_add(scnt, int64_t{1}),
        base_r,
        lcnt
      );
    } else if ((op == int64_t{142}) &&
      (al_nth(int64_t{1}, ins) == int64_t{5}) &&
      (al_nth(int64_t{2}, ins) == off)) {
      return nullptr;
    } else if ((op == int64_t{2}) &&
      (al_nth(int64_t{2}, ins) == int64_t{5}) &&
      (al_nth(int64_t{3}, ins) == off)) {
      if (al_fx_add(i, int64_t{1}) >= n) {
        return nullptr;
      } else {
        const auto nxt = al_vec_ref(v, al_fx_add(i, int64_t{1}));
        const auto d = al_head(al_tail(ins));
        const auto b = al_nth(int64_t{2}, nxt);
        if ((al_head(nxt) == int64_t{23}) &&
          (al_head(al_tail(nxt)) == d) &&
          (!(b == d)) &&
          ((b == int64_t{3}) ||
            (b == int64_t{12}) ||
            (b == int64_t{13}) ||
            (b == int64_t{14}) ||
            (b == int64_t{15})) &&
          ((base_r < int64_t{0}) || (base_r == b)) &&
          al_truthy(xa_be_x64_pp_flags_dead_p(
            xa_be_x64_sp_vec_tail(v, al_fx_add(i, int64_t{2}), n, nullptr),
            int64_t{40}
          ))) {
          return xa_be_x64_sp_scan_slot_uses(
            v,
            al_fx_add(i, int64_t{2}),
            n,
            lt_m,
            off,
            sidx,
            scnt,
            b,
            al_fx_add(lcnt, int64_t{1})
          );
        } else {
          return nullptr;
        }
      }
    } else {
      return xa_be_x64_sp_scan_slot_uses(
        v,
        al_fx_add(i, int64_t{1}),
        n,
        lt_m,
        off,
        sidx,
        scnt,
        base_r,
        lcnt
      );
    }
  }
}

/// Collect eligible `'remat` / `'fold` plans across candidate spill offsets `ks` (`off -> plan`).
// local
[[nodiscard]] AlVal xa_be_x64_sp_collect_add_plans(auto ks, auto bad_m, auto cs_floor, auto v, auto n, auto lbl_m, auto lt_m, auto cs_cnt, auto cs_idx, auto acc) {
  if (al_is_null(ks)) {
    return acc;
  } else {
    const auto off = al_head(ks);
    if ((off >= cs_floor) || al_has(bad_m, off)) {
      return xa_be_x64_sp_collect_add_plans(
        al_tail(ks),
        bad_m,
        cs_floor,
        v,
        n,
        lbl_m,
        lt_m,
        cs_cnt,
        cs_idx,
        acc
      );
    } else {
      const auto pl = xa_be_x64_sp_check_add_slot(v, n, lbl_m, lt_m, off, cs_cnt, cs_idx);
      return xa_be_x64_sp_collect_add_plans(
        al_tail(ks),
        bad_m,
        cs_floor,
        v,
        n,
        lbl_m,
        lt_m,
        cs_cnt,
        cs_idx,
        al_if(al_is_null(pl), [&]() { return acc; }, [&]() { return al_put(acc, off, pl); })
      );
    }
  }
}

/// Apply `'remat` and `'fold` plans (`off -> (list kind sidx base-r xr disp)`) to `v`, returning rewritten IR list.
// local
[[nodiscard]] AlVal xa_be_x64_sp_apply_add_plans(auto v, auto i, auto n, auto plans, auto sidx_m, auto acc) {
  if (i >= n) {
    return al_reverse(acc);
  } else {
    const auto ins = al_vec_ref(v, i);
    const auto op = al_head(ins);
    if (al_has(sidx_m, al_fx_add(i, int64_t{1}))) {
      const auto pl = al_get(sidx_m, al_fx_add(i, int64_t{1}));
      const auto kind = al_nth(int64_t{0}, pl);
      const auto sins = al_vec_ref(v, al_fx_add(i, int64_t{1}));
      if (al_eq(kind, al_sym("remat"))) {
        return xa_be_x64_sp_apply_add_plans(v, al_fx_add(i, int64_t{2}), n, plans, sidx_m, acc);
      } else {
        return xa_be_x64_sp_apply_add_plans(
          v,
          al_fx_add(i, int64_t{2}),
          n,
          plans,
          sidx_m,
          al_cons(sins, al_cons(al_list(
            int64_t{148},
            al_head(al_tail(ins)),
            al_nth(int64_t{2}, pl),
            al_nth(int64_t{3}, pl),
            int64_t{0},
            al_nth(int64_t{4}, pl)
          ), acc))
        );
      }
    } else if ((op == int64_t{2}) &&
      (al_nth(int64_t{2}, ins) == int64_t{5}) &&
      al_has(plans, al_nth(int64_t{3}, ins))) {
      const auto pl = al_get(plans, al_nth(int64_t{3}, ins));
      const auto kind = al_nth(int64_t{0}, pl);
      const auto d = al_head(al_tail(ins));
      if (al_eq(kind, al_sym("remat"))) {
        return xa_be_x64_sp_apply_add_plans(
          v,
          al_fx_add(i, int64_t{2}),
          n,
          plans,
          sidx_m,
          al_cons(al_list(
            int64_t{148},
            d,
            al_nth(int64_t{2}, pl),
            al_nth(int64_t{3}, pl),
            int64_t{0},
            al_nth(int64_t{4}, pl)
          ), acc)
        );
      } else {
        return xa_be_x64_sp_apply_add_plans(
          v,
          al_fx_add(i, int64_t{2}),
          n,
          plans,
          sidx_m,
          al_cons(ins, acc)
        );
      }
    } else {
      return xa_be_x64_sp_apply_add_plans(
        v,
        al_fx_add(i, int64_t{1}),
        n,
        plans,
        sidx_m,
        al_cons(ins, acc)
      );
    }
  }
}

/// Index `plans` by `sidx -> plan` for O(1) lookup at `(sidx - 1)`.
// local
[[nodiscard]] AlVal xa_be_x64_sp_plans_by_sidx(auto ks, auto plans, auto acc) {
  if (al_is_null(ks)) {
    return acc;
  } else {
    const auto pl = al_get(plans, al_head(ks));
    return xa_be_x64_sp_plans_by_sidx(al_tail(ks), plans, al_put(acc, al_nth(int64_t{1}, pl), pl));
  }
}

/// Rematerialize or base-fold single-def `[rbp+off]` spills whose every load immediately adds an entry-constant GPR.
// local
[[nodiscard]] AlVal xa_be_x64_remat_add_spills(auto ir) {
  const auto sp = xa_be_x64_fcs_split_pro(ir, nullptr);
  if (al_is_null(sp)) {
    return ir;
  } else {
    const auto saves = al_nth(int64_t{1}, sp);
    const auto sm = xa_be_x64_fcs_save_maps(saves, AlMap{}, AlMap{});
    const auto cs_floor = xa_be_x64_sp_min_off(saves, int64_t{-8});
    const auto scan = xa_be_x64_sp_scan_rbp(al_nth(int64_t{2}, sp), AlMap{}, AlMap{});
    if (al_is_null(scan)) {
      return ir;
    } else {
      const auto ix = xa_be_x64_sp_index_ir(al_nth(int64_t{2}, sp), int64_t{0}, AlMap{}, nullptr);
      const auto v = al_head(ix);
      const auto lbl_m = al_tail(ix);
      const auto n = al_len(v);
      const auto lt_m = xa_be_x64_pp_lbl_tails(al_nth(int64_t{2}, sp), AlMap{});
      const auto cd = xa_be_x64_sp_cs_defs(v, int64_t{0}, n, al_tail(sm), AlMap{}, AlMap{});
      const auto plans = xa_be_x64_sp_collect_add_plans(
        al_map_keys(al_tail(scan)),
        al_head(scan),
        cs_floor,
        v,
        n,
        lbl_m,
        lt_m,
        al_head(cd),
        al_tail(cd),
        AlMap{}
      );
      if (al_len(plans) == int64_t{0}) {
        return ir;
      } else {
        const auto sidx_m = xa_be_x64_sp_plans_by_sidx(al_map_keys(plans), plans, AlMap{});
        const auto nb = xa_be_x64_sp_apply_add_plans(v, int64_t{0}, n, plans, sidx_m, nullptr);
        return xa_rev_prepend(al_nth(int64_t{0}, sp), nb);
      }
    }
  }
}

/// Minimum negative rbp offset among prologue `saves`, or `cur` when empty.
// local
[[nodiscard]] AlVal xa_be_x64_sp_min_off(auto saves, auto cur) {
  if (al_is_null(saves)) {
    return cur;
  } else {
    const auto o = al_head(al_head(saves));
    return xa_be_x64_sp_min_off(
      al_tail(saves),
      al_if((o < cur), [&]() { return o; }, [&]() { return cur; })
    );
  }
}

/// Extract `(hdr . sub-k)` from reversed prologue prefix `pro-rev`, or nil when not an NHR `sub rsp, K` prologue.
// local
[[nodiscard]] AlVal xa_be_x64_sp_pro_nhr_info(auto pro_rev, auto hdr, auto sub_k) {
  if (al_is_null(pro_rev)) {
    if (al_is_int(hdr) &&
      ((hdr & int64_t{-256}) == int64_t{1515870720}) &&
      al_is_int(sub_k) &&
      (sub_k >= int64_t{48})) {
      return al_cons(hdr, sub_k);
    } else {
      return nullptr;
    }
  } else {
    const auto ins = al_head(pro_rev);
    const auto op = al_head(ins);
    if (op == int64_t{20}) {
      return xa_be_x64_sp_pro_nhr_info(al_tail(pro_rev), al_nth(int64_t{1}, ins), sub_k);
    } else if ((op == int64_t{12}) &&
      (al_nth(int64_t{1}, ins) == int64_t{4}) &&
      al_is_int(al_nth(int64_t{2}, ins))) {
      return xa_be_x64_sp_pro_nhr_info(al_tail(pro_rev), hdr, al_nth(int64_t{2}, ins));
    } else {
      return xa_be_x64_sp_pro_nhr_info(al_tail(pro_rev), hdr, sub_k);
    }
  }
}

/// Verify every `(21)` (`ret`) in framed body `xs` is directly preceded by `(1 4 5) (19 5)`, with zero indirect jumps
/// (`op 60`) and zero external non-noreturn `op 7`/`8` tail-jumps.
// local
[[nodiscard]] AlVal xa_be_x64_sp_all_framed_rets_p(auto xs, auto lbl_m, auto prev2, auto prev1) {
  if (al_is_null(xs)) {
    return true;
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if (op == int64_t{60}) {
      return nullptr;
    } else if (((op == int64_t{7}) || (op == int64_t{8})) &&
      (!(al_has(lbl_m, al_nth(int64_t{1}, ins)))) &&
      (!(al_truthy(xa_be_x64_noreturn_rt_p(al_nth(int64_t{1}, ins)))))) {
      return nullptr;
    } else if ((op == int64_t{21}) &&
      (!(al_equal(prev2, sexp(int64_t{1}, int64_t{4}, int64_t{5})) &&
        al_equal(prev1, sexp(int64_t{19}, int64_t{5}))))) {
      return nullptr;
    } else {
      return xa_be_x64_sp_all_framed_rets_p(al_tail(xs), lbl_m, prev1, ins);
    }
  }
}

/// BFS from index 0 proving zero load `(2 _ 5 off)` is reachable before a store `(3/142 5 off _)`.
/// Fails closed on indirect control flow (`op 59`/`60`) or inline data (`46..49`).
// local
[[nodiscard]] AlVal xa_be_x64_sp_def_before_use_p(auto v, auto n, auto lbl_m, auto off, auto work, auto vis) {
  if (al_is_null(work)) {
    return true;
  } else {
    const auto i = al_head(work);
    const auto rest = al_tail(work);
    if ((i < int64_t{0}) || (i >= n) || al_has(vis, i)) {
      return xa_be_x64_sp_def_before_use_p(v, n, lbl_m, off, rest, vis);
    } else {
      const auto vis1 = al_put(vis, i, true);
      const auto ins = al_vec_ref(v, i);
      const auto op = al_head(ins);
      if ((op == int64_t{2}) &&
        (al_nth(int64_t{2}, ins) == int64_t{5}) &&
        (al_nth(int64_t{3}, ins) == off)) {
        return nullptr;
      } else if ((op == int64_t{60}) ||
        (op == int64_t{59}) ||
        (op == int64_t{46}) ||
        (op == int64_t{47}) ||
        (op == int64_t{48}) ||
        (op == int64_t{49})) {
        return nullptr;
      } else if (((op == int64_t{3}) || (op == int64_t{142})) &&
        (al_nth(int64_t{1}, ins) == int64_t{5}) &&
        (al_nth(int64_t{2}, ins) == off)) {
        return xa_be_x64_sp_def_before_use_p(v, n, lbl_m, off, rest, vis1);
      } else if (op == int64_t{21}) {
        return xa_be_x64_sp_def_before_use_p(v, n, lbl_m, off, rest, vis1);
      } else if (((op == int64_t{7}) || (op == int64_t{8}) || (op == int64_t{9})) &&
        al_truthy(xa_be_x64_noreturn_rt_p(al_nth(int64_t{1}, ins)))) {
        return xa_be_x64_sp_def_before_use_p(v, n, lbl_m, off, rest, vis1);
      } else if ((op == int64_t{7}) || (op == int64_t{8})) {
        const auto tgt = al_if(al_has(lbl_m, al_nth(int64_t{1}, ins)), [&]() { return al_get(lbl_m, al_nth(int64_t{1}, ins)); }, [&]() { return int64_t{-1}; });
        if (tgt < int64_t{0}) {
          return nullptr;
        } else {
          return xa_be_x64_sp_def_before_use_p(v, n, lbl_m, off, al_cons(tgt, rest), vis1);
        }
      } else if ((op == int64_t{5}) || (op == int64_t{6})) {
        const auto tgt = al_nth(int64_t{2}, ins);
        if (al_truthy(xa_be_x64_noreturn_rt_p(tgt))) {
          return xa_be_x64_sp_def_before_use_p(
            v,
            n,
            lbl_m,
            off,
            al_cons(al_fx_add(i, int64_t{1}), rest),
            vis1
          );
        } else if (al_has(lbl_m, tgt)) {
          return xa_be_x64_sp_def_before_use_p(
            v,
            n,
            lbl_m,
            off,
            al_cons(al_get(lbl_m, tgt), al_cons(al_fx_add(i, int64_t{1}), rest)),
            vis1
          );
        } else {
          return nullptr;
        }
      } else {
        return xa_be_x64_sp_def_before_use_p(
          v,
          n,
          lbl_m,
          off,
          al_cons(al_fx_add(i, int64_t{1}), rest),
          vis1
        );
      }
    }
  }
}

/// First unused 8-byte save slot in `(-16 -24 -32 -40 -48)` absent from `used-offs` and within `sub-k`.
// local
[[nodiscard]] AlVal xa_be_x64_sp_free_save_slot(auto cands, auto used_offs, auto min_off) {
  if (al_is_null(cands)) {
    return nullptr;
  } else if ((al_head(cands) >= min_off) && (!(al_has(used_offs, al_head(cands))))) {
    return al_head(cands);
  } else {
    return xa_be_x64_sp_free_save_slot(al_tail(cands), used_offs, min_off);
  }
}

/// Pick the highest-access clean spill slot `off < -48` with `>= 4` accesses and def-before-use proven.
// local
[[nodiscard]] AlVal xa_be_x64_sp_pick_hot_slot(auto ks, auto bad_m, auto offs_m, auto v, auto n, auto lbl_m, auto best_off, auto best_cnt) {
  if (al_is_null(ks)) {
    return best_off;
  } else {
    const auto off = al_head(ks);
    const auto cnt = al_get(offs_m, off);
    if ((off < int64_t{-48}) &&
      (!(al_has(bad_m, off))) &&
      (cnt >= int64_t{4}) &&
      (cnt > best_cnt) &&
      al_truthy(xa_be_x64_sp_def_before_use_p(v, n, lbl_m, off, sexp(int64_t{0}), AlMap{}))) {
      return xa_be_x64_sp_pick_hot_slot(al_tail(ks), bad_m, offs_m, v, n, lbl_m, off, cnt);
    } else {
      return xa_be_x64_sp_pick_hot_slot(al_tail(ks), bad_m, offs_m, v, n, lbl_m, best_off, best_cnt);
    }
  }
}

/// Rewrite body replacing `[rbp+off]` accesses with free callee-saved GPR `reg` and inserting `(2 reg 5 save-off)`
/// before every `(1 4 5) (19 5) (21)` epilogue.
// local
[[nodiscard]] AlVal xa_be_x64_sp_rewrite_body(auto xs, auto off, auto reg, auto save_off, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if (al_equal(ins, sexp(int64_t{1}, int64_t{4}, int64_t{5})) &&
      al_is_pair(al_tail(xs)) &&
      al_equal(al_head(al_tail(xs)), sexp(int64_t{19}, int64_t{5})) &&
      al_is_pair(al_tail(al_tail(xs))) &&
      al_equal(al_head(al_tail(al_tail(xs))), sexp(int64_t{21}))) {
      return xa_be_x64_sp_rewrite_body(
        al_tail(al_tail(al_tail(xs))),
        off,
        reg,
        save_off,
        al_cons(sexp(int64_t{21}), al_cons(sexp(int64_t{19}, int64_t{5}), al_cons(sexp(int64_t{1}, int64_t{4}, int64_t{5}), al_cons(al_list(int64_t{2}, reg, int64_t{5}, save_off), acc))))
      );
    } else if ((op == int64_t{2}) &&
      (al_nth(int64_t{2}, ins) == int64_t{5}) &&
      (al_nth(int64_t{3}, ins) == off)) {
      const auto d = al_head(al_tail(ins));
      return xa_be_x64_sp_rewrite_body(
        al_tail(xs),
        off,
        reg,
        save_off,
        al_if((d == reg), [&]() { return acc; }, [&]() { return al_cons(al_list(int64_t{1}, d, reg), acc); })
      );
    } else if ((op == int64_t{3}) &&
      (al_nth(int64_t{1}, ins) == int64_t{5}) &&
      (al_nth(int64_t{2}, ins) == off)) {
      const auto s = al_nth(int64_t{3}, ins);
      return xa_be_x64_sp_rewrite_body(
        al_tail(xs),
        off,
        reg,
        save_off,
        al_if((s == reg), [&]() { return acc; }, [&]() { return al_cons(al_list(int64_t{1}, reg, s), acc); })
      );
    } else if ((op == int64_t{142}) &&
      (al_nth(int64_t{1}, ins) == int64_t{5}) &&
      (al_nth(int64_t{2}, ins) == off)) {
      const auto k = al_nth(int64_t{3}, ins);
      return xa_be_x64_sp_rewrite_body(
        al_tail(xs),
        off,
        reg,
        save_off,
        al_cons(al_if((al_equal(k, int64_t{0}) && al_truthy(xa_be_x64_pp_flags_dead_p(al_tail(xs), int64_t{16}))), [&]() { return al_list(int64_t{163}, reg, reg); }, [&]() { return al_list(int64_t{4}, reg, k); }), acc)
      );
    } else {
      return xa_be_x64_sp_rewrite_body(al_tail(xs), off, reg, save_off, al_cons(ins, acc));
    }
  }
}

/// Patch reversed prologue prefix updating `(20 hdr)` to `new-hdr` and appending `(3 5 save-off reg)`.
// local
[[nodiscard]] AlVal xa_be_x64_sp_patch_pro(auto pro_rev, auto new_hdr, auto save_off, auto reg, auto acc) {
  if (al_is_null(pro_rev)) {
    return al_cons(al_list(int64_t{3}, int64_t{5}, save_off, reg), al_reverse(acc));
  } else {
    const auto ins = al_head(pro_rev);
    return xa_be_x64_sp_patch_pro(
      al_tail(pro_rev),
      new_hdr,
      save_off,
      reg,
      al_cons(al_if((al_head(ins) == int64_t{20}), [&]() { return al_list(int64_t{20}, new_hdr); }, [&]() { return ins; }), acc)
    );
  }
}

/// Map GPR id in `{3, 12, 13, 14, 15}` to its NHR name string.
// local
[[nodiscard]] AlVal xa_be_x64_sp_cs_name(auto r) {
  if (r == int64_t{3}) {
    return "rbx";
  } else if (r == int64_t{12}) {
    return "r12";
  } else if (r == int64_t{13}) {
    return "r13";
  } else if (r == int64_t{14}) {
    return "r14";
  } else if (r == int64_t{15}) {
    return "r15";
  } else {
    return nullptr;
  }
}

/// Convert prologue `(off . r)` saves plus `(save-off . reg)` to `(reg-name . off)` pairs for `xa-be-x64-nhr-hdr-tag`.
// local
[[nodiscard]] AlVal xa_be_x64_sp_saves_to_named(auto saves, auto acc) {
  if (al_is_null(saves)) {
    return acc;
  } else {
    const auto sv = al_head(saves);
    return xa_be_x64_sp_saves_to_named(
      al_tail(saves),
      al_cons(al_cons(xa_be_x64_sp_cs_name(al_tail(sv)), al_head(sv)), acc)
    );
  }
}

/// Cleanup immediate register copies introduced by spill promotion into `reg` (e.g. `mov reg, r11; mov [b+d], r11`).
// local
[[nodiscard]] AlVal xa_be_x64_sp_cleanup_reg(auto xs, auto reg, auto lt_m, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    const auto r1 = al_tail(xs);
    if ((op == int64_t{2}) &&
      (!(al_head(al_tail(ins)) == reg)) &&
      (!(al_head(al_tail(ins)) == int64_t{4})) &&
      (!(al_head(al_tail(ins)) == int64_t{5})) &&
      al_is_pair(r1) &&
      al_equal(al_head(r1), al_list(int64_t{1}, reg, al_head(al_tail(ins)))) &&
      al_truthy(xa_be_x64_pp_overwrites_soon_p(al_head(al_tail(ins)), al_tail(r1), lt_m, int64_t{12}))) {
      return xa_be_x64_sp_cleanup_reg(
        al_tail(r1),
        reg,
        lt_m,
        al_cons(al_list(int64_t{2}, reg, al_nth(int64_t{2}, ins), al_nth(int64_t{3}, ins)), acc)
      );
    } else if (al_equal(ins, al_list(int64_t{1}, int64_t{11}, reg)) &&
      al_is_pair(r1) &&
      (al_head(al_head(r1)) == int64_t{3}) &&
      (al_nth(int64_t{3}, al_head(r1)) == int64_t{11}) &&
      (!(al_nth(int64_t{1}, al_head(r1)) == int64_t{11})) &&
      al_truthy(xa_be_x64_pp_overwrites_soon_p(int64_t{11}, al_tail(r1), lt_m, int64_t{12}))) {
      return xa_be_x64_sp_cleanup_reg(
        al_tail(r1),
        reg,
        lt_m,
        al_cons(al_list(
          int64_t{3},
          al_nth(int64_t{1}, al_head(r1)),
          al_nth(int64_t{2}, al_head(r1)),
          reg
        ), acc)
      );
    } else if ((op == int64_t{1}) &&
      (al_nth(int64_t{2}, ins) == reg) &&
      (!(al_head(al_tail(ins)) == reg)) &&
      (!(al_head(al_tail(ins)) == int64_t{4})) &&
      (!(al_head(al_tail(ins)) == int64_t{5})) &&
      al_is_pair(r1) &&
      ((al_head(al_head(r1)) == int64_t{23}) || (al_head(al_head(r1)) == int64_t{11})) &&
      (al_head(al_tail(al_head(r1))) == al_head(al_tail(ins))) &&
      ((al_head(al_head(r1)) == int64_t{11}) ||
        (!(al_nth(int64_t{2}, al_head(r1)) == al_head(al_tail(ins))))) &&
      al_is_pair(al_tail(r1)) &&
      al_equal(al_head(al_tail(r1)), al_list(int64_t{1}, reg, al_head(al_tail(ins)))) &&
      al_truthy(xa_be_x64_pp_overwrites_soon_p(
        al_head(al_tail(ins)),
        al_tail(al_tail(r1)),
        lt_m,
        int64_t{12}
      ))) {
      return xa_be_x64_sp_cleanup_reg(
        al_tail(al_tail(r1)),
        reg,
        lt_m,
        al_cons(al_list(al_head(al_head(r1)), reg, al_nth(int64_t{2}, al_head(r1))), acc)
      );
    } else {
      return xa_be_x64_sp_cleanup_reg(r1, reg, lt_m, al_cons(ins, acc));
    }
  }
}

/// Find the first completely unused callee-saved GPR in `cands` absent from `used-mask`.
// local
[[nodiscard]] AlVal xa_be_x64_sp_find_free_cs(auto cands, auto used_mask) {
  if (al_is_null(cands)) {
    return nullptr;
  } else if ((used_mask & al_shl(int64_t{1}, al_head(cands))) == int64_t{0}) {
    return al_head(cands);
  } else {
    return xa_be_x64_sp_find_free_cs(al_tail(cands), used_mask);
  }
}

/// Collect bitmask of callee-saved GPRs referenced in framed body `xs` (ignoring frame-pointer push/pop/mov).
// local
[[nodiscard]] AlVal xa_be_x64_sp_used_cs_mask(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return acc;
  } else {
    const auto ins = al_head(xs);
    if (al_equal(ins, sexp(int64_t{18}, int64_t{5})) ||
      al_equal(ins, sexp(int64_t{19}, int64_t{5})) ||
      al_equal(ins, sexp(int64_t{1}, int64_t{5}, int64_t{4})) ||
      al_equal(ins, sexp(int64_t{1}, int64_t{4}, int64_t{5})) ||
      (al_head(ins) == int64_t{20})) {
      return xa_be_x64_sp_used_cs_mask(al_tail(xs), acc);
    } else {
      return xa_be_x64_sp_used_cs_mask(al_tail(xs), (acc | xa_be_x64_crf_ins_cs_mask(ins)));
    }
  }
}

/// Collect bitmask of callee-saved GPRs already saved in prologue `saves` (`(off . reg)` pairs).
// local
[[nodiscard]] AlVal xa_be_x64_sp_saves_mask(auto saves, auto acc) {
  if (al_is_null(saves)) {
    return acc;
  } else {
    return xa_be_x64_sp_saves_mask(
      al_tail(saves),
      (acc | al_shl(int64_t{1}, al_tail(al_head(saves))))
    );
  }
}

/// Promote the hottest clean def-before-use `[rbp+off]` spill slot into a completely unused NHR callee-saved GPR.
// local
[[nodiscard]] AlVal xa_be_x64_promote_one_spill(auto ir) {
  const auto sp = xa_be_x64_fcs_split_pro(ir, nullptr);
  if (al_is_null(sp)) {
    return ir;
  } else {
    const auto pro_rev = al_nth(int64_t{0}, sp);
    const auto saves = al_nth(int64_t{1}, sp);
    const auto body = al_nth(int64_t{2}, sp);
    const auto nhr_info = xa_be_x64_sp_pro_nhr_info(pro_rev, nullptr, nullptr);
    const auto ix = xa_be_x64_sp_index_ir(body, int64_t{0}, AlMap{}, nullptr);
    if (al_is_null(nhr_info) ||
      (!(al_truthy(xa_be_x64_sp_all_framed_rets_p(body, al_tail(ix), nullptr, nullptr))))) {
      return ir;
    } else {
      const auto used_cs = xa_be_x64_sp_used_cs_mask(body, xa_be_x64_sp_saves_mask(saves, int64_t{0}));
      const auto free_r = xa_be_x64_sp_find_free_cs(
        sexp(int64_t{13}, int64_t{12}, int64_t{3}, int64_t{14}, int64_t{15}),
        used_cs
      );
      if (al_is_null(free_r)) {
        return ir;
      } else {
        const auto scan = xa_be_x64_sp_scan_rbp(body, AlMap{}, AlMap{});
        if (al_is_null(scan)) {
          return ir;
        } else {
          const auto sm = xa_be_x64_fcs_save_maps(saves, AlMap{}, AlMap{});
          const auto used_offs = xa_be_x64_sp_merge_keys(al_map_keys(al_tail(scan)), al_tail(sm));
          const auto save_off = xa_be_x64_sp_free_save_slot(
            sexp(int64_t{-16}, int64_t{-24}, int64_t{-32}, int64_t{-40}, int64_t{-48}),
            used_offs,
            al_fx_sub(int64_t{-8}, al_tail(nhr_info))
          );
          if (al_is_null(save_off)) {
            return ir;
          } else {
            const auto hot_off = xa_be_x64_sp_pick_hot_slot(
              al_map_keys(al_tail(scan)),
              al_head(scan),
              al_tail(scan),
              al_head(ix),
              al_len(al_head(ix)),
              al_tail(ix),
              nullptr,
              int64_t{0}
            );
            if (al_is_null(hot_off)) {
              return ir;
            } else {
              const auto nsaves = al_cons(al_cons(save_off, free_r), saves);
              const auto new_hdr = xa_be_x64_nhr_hdr_tag(xa_be_x64_sp_saves_to_named(nsaves, nullptr));
              const auto npro_rev = xa_be_x64_sp_patch_pro(pro_rev, new_hdr, save_off, free_r, nullptr);
              const auto nb0 = xa_be_x64_sp_rewrite_body(body, hot_off, free_r, save_off, nullptr);
              const auto nb1 = xa_be_x64_sp_cleanup_reg(nb0, free_r, xa_be_x64_pp_lbl_tails(nb0, AlMap{}), nullptr);
              return xa_rev_prepend(npro_rev, nb1);
            }
          }
        }
      }
    }
  }
}

/// Insert every key of list `ks` into map `m` with value `t`.
// local
[[nodiscard]] AlVal xa_be_x64_sp_merge_keys(auto ks, auto m) {
  if (al_is_null(ks)) {
    return m;
  } else {
    return xa_be_x64_sp_merge_keys(al_tail(ks), al_put(m, al_head(ks), true));
  }
}

/// Maximum numeric local label in `xs` (used to mint guaranteed-fresh local labels without `cmod`).
// local
[[nodiscard]] AlVal xa_be_x64_sp_max_lbl(auto xs, auto cur) {
  if (al_is_null(xs)) {
    return cur;
  } else {
    const auto ins = al_head(xs);
    return xa_be_x64_sp_max_lbl(
      al_tail(xs),
      [&]() -> AlVal {
        if ((al_head(ins) == int64_t{0}) &&
          al_is_int(al_nth(int64_t{1}, ins)) &&
          (al_nth(int64_t{1}, ins) > cur)) {
          return al_nth(int64_t{1}, ins);
        } else {
          return cur;
        }
      }()
    );
  }
}

/// True when `xs` starts with a straight-line noreturn trap jump/call `(5/6 "ne" L_trap)` where `L_trap` jumps
/// directly to a noreturn runtime trap (`rt_prim_oob`, etc.).
// local
[[nodiscard]] AlVal xa_be_x64_sp_trap_lbl_p(auto lbl, auto lt_m) {
  if (al_truthy(xa_be_x64_noreturn_rt_p(lbl))) {
    return true;
  } else if (!(al_has(lt_m, lbl))) {
    return nullptr;
  } else {
    const auto tail = al_get(lt_m, lbl);
    return al_and(
      al_is_pair(tail),
      [&]() -> AlVal {
        return al_and(
          ((al_head(al_head(tail)) == int64_t{7}) || (al_head(al_head(tail)) == int64_t{9})),
          [&]() -> AlVal {
            return xa_be_x64_noreturn_rt_p(al_nth(int64_t{1}, al_head(tail)));
          }
        );
      }
    );
  }
}

/// Bitmask of callee-saved GPRs in `rs` whose total non-epilogue def count in `cs-cnt` is exactly 1.
// local
[[nodiscard]] AlVal xa_be_x64_sp_single_cs_mask(auto cs_cnt, auto rs, auto acc) {
  if (al_is_null(rs)) {
    return acc;
  } else {
    const auto r = al_head(rs);
    return xa_be_x64_sp_single_cs_mask(
      cs_cnt,
      al_tail(rs),
      al_if((al_has(cs_cnt, r) && (al_get(cs_cnt, r) == int64_t{1})), [&]() { return (acc | al_shl(int64_t{1}, r)); }, [&]() { return acc; })
    );
  }
}

/// Collect `(cs . mask)` alignment checks `(13 r K) (5/6 "ne" L_trap)` proven in the straight-line entry block
/// ONLY after `cs`'s unique def (`single-m`) has already executed (`seen-def`), or via an unmodified `src -> cs` copy.
// local
[[nodiscard]] AlVal xa_be_x64_sp_entry_tests(auto xs, auto lt_m, auto single_m, auto seen_def, auto src_of_cs, auto acc) {
  if (al_is_null(xs)) {
    return acc;
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    const auto r1 = al_tail(xs);
    if (op == int64_t{0}) {
      return acc;
    } else if ((op == int64_t{1}) &&
      (!(al_head(al_tail(ins)) == al_nth(int64_t{2}, ins))) &&
      (!((single_m & al_shl(int64_t{1}, al_head(al_tail(ins)))) == int64_t{0}))) {
      const auto cs = al_head(al_tail(ins));
      const auto src = al_nth(int64_t{2}, ins);
      const auto cb = al_shl(int64_t{1}, cs);
      const auto sm1 = al_put(xa_be_x64_sp_drop_src_map(al_map_keys(src_of_cs), cb, src_of_cs), src, cs);
      return xa_be_x64_sp_entry_tests(r1, lt_m, single_m, (seen_def | cb), sm1, acc);
    } else if ((op == int64_t{13}) &&
      al_is_int(al_nth(int64_t{2}, ins)) &&
      al_is_pair(r1) &&
      ((al_head(al_head(r1)) == int64_t{5}) || (al_head(al_head(r1)) == int64_t{6})) &&
      al_equal(al_head(al_tail(al_head(r1))), "ne") &&
      al_truthy(xa_be_x64_sp_trap_lbl_p(al_nth(int64_t{2}, al_head(r1)), lt_m))) {
      const auto r = al_head(al_tail(ins));
      const auto k = al_nth(int64_t{2}, ins);
      const auto cs = [&]() -> AlVal {
        if (!((seen_def & al_shl(int64_t{1}, r)) == int64_t{0})) {
          return r;
        } else if (al_has(src_of_cs, r)) {
          return al_get(src_of_cs, r);
        } else {
          return int64_t{-1};
        }
      }();
      return xa_be_x64_sp_entry_tests(
        al_tail(r1),
        lt_m,
        single_m,
        seen_def,
        src_of_cs,
        al_if((cs >= int64_t{0}), [&]() { return al_put(acc, cs, (al_if(al_has(acc, cs), [&]() { return al_get(acc, cs); }, [&]() { return int64_t{0}; }) | k)); }, [&]() { return acc; })
      );
    } else if ((op == int64_t{7}) ||
      (op == int64_t{8}) ||
      (op == int64_t{9}) ||
      (op == int64_t{21}) ||
      (op == int64_t{59}) ||
      (op == int64_t{60})) {
      return acc;
    } else if (((op == int64_t{5}) || (op == int64_t{6})) &&
      (!(al_truthy(xa_be_x64_sp_trap_lbl_p(al_nth(int64_t{2}, ins), lt_m))))) {
      return acc;
    } else {
      const auto dm = xa_be_x64_ext_def_mask(ins);
      return xa_be_x64_sp_entry_tests(
        r1,
        lt_m,
        single_m,
        (seen_def | (dm & single_m)),
        xa_be_x64_sp_drop_src_map(al_map_keys(src_of_cs), dm, src_of_cs),
        acc
      );
    }
  }
}

/// Drop any `src -> cs` entry in `m` whose `src` register is overwritten by `dm`.
// local
[[nodiscard]] AlVal xa_be_x64_sp_drop_src_map(auto ks, auto dm, auto m) {
  if (al_is_null(ks)) {
    return m;
  } else {
    const auto k = al_head(ks);
    return xa_be_x64_sp_drop_src_map(
      al_tail(ks),
      dm,
      al_if(((dm & al_shl(int64_t{1}, k)) == int64_t{0}), [&]() { return m; }, [&]() { return al_del(m, k); })
    );
  }
}

/// Drop dominated redundant `(13 cs K) (5/6 "ne" L_trap)` alignment checks after entry when `(proven & K) == K`.
// local
[[nodiscard]] AlVal xa_be_x64_sp_drop_dom_tests(auto xs, auto lt_m, auto proven, auto seen_lbl, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    const auto r1 = al_tail(xs);
    if (op == int64_t{0}) {
      return xa_be_x64_sp_drop_dom_tests(r1, lt_m, proven, true, al_cons(ins, acc));
    } else if (al_truthy(seen_lbl) &&
      (op == int64_t{13}) &&
      al_has(proven, al_head(al_tail(ins))) &&
      al_is_int(al_nth(int64_t{2}, ins)) &&
      ((al_get(proven, al_head(al_tail(ins))) & al_nth(int64_t{2}, ins)) == al_nth(int64_t{2}, ins)) &&
      al_is_pair(r1) &&
      ((al_head(al_head(r1)) == int64_t{5}) || (al_head(al_head(r1)) == int64_t{6})) &&
      al_equal(al_head(al_tail(al_head(r1))), "ne") &&
      al_truthy(xa_be_x64_sp_trap_lbl_p(al_nth(int64_t{2}, al_head(r1)), lt_m)) &&
      al_truthy(xa_be_x64_pp_flags_dead_p(al_tail(r1), int64_t{16}))) {
      return xa_be_x64_sp_drop_dom_tests(al_tail(r1), lt_m, proven, seen_lbl, acc);
    } else {
      return xa_be_x64_sp_drop_dom_tests(r1, lt_m, proven, seen_lbl, al_cons(ins, acc));
    }
  }
}

/// Eliminate redundant post-entry `(test cs, K; jne trap)` checks already proved in the straight-line entry block.
// local
[[nodiscard]] AlVal xa_be_x64_drop_entry_dom_tests(auto ir) {
  const auto sp = xa_be_x64_fcs_split_pro(ir, nullptr);
  if (al_is_null(sp)) {
    return ir;
  } else {
    const auto body = al_nth(int64_t{2}, sp);
    const auto sm = xa_be_x64_fcs_save_maps(al_nth(int64_t{1}, sp), AlMap{}, AlMap{});
    const auto ix = xa_be_x64_sp_index_ir(body, int64_t{0}, AlMap{}, nullptr);
    const auto cd = xa_be_x64_sp_cs_defs(
      al_head(ix),
      int64_t{0},
      al_len(al_head(ix)),
      al_tail(sm),
      AlMap{},
      AlMap{}
    );
    const auto single_m = xa_be_x64_sp_single_cs_mask(
      al_head(cd),
      sexp(int64_t{3}, int64_t{12}, int64_t{13}, int64_t{14}, int64_t{15}),
      int64_t{0}
    );
    const auto lt_m = xa_be_x64_pp_lbl_tails(body, AlMap{});
    const auto proven = xa_be_x64_sp_entry_tests(body, lt_m, single_m, int64_t{0}, AlMap{}, AlMap{});
    if (al_len(proven) == int64_t{0}) {
      return ir;
    } else {
      return xa_rev_prepend(
        al_nth(int64_t{0}, sp),
        xa_be_x64_sp_drop_dom_tests(body, lt_m, proven, nullptr, nullptr)
      );
    }
  }
}

/// True when `(0 lbl)` appears somewhere ahead in `xs` (ensures forward-only diamond threading).
// local
[[nodiscard]] AlVal xa_be_x64_sp_lbl_ahead_p(auto lbl, auto xs) {
  if (al_is_null(xs)) {
    return nullptr;
  } else if ((al_head(al_head(xs)) == int64_t{0}) && al_equal(al_nth(int64_t{1}, al_head(xs)), lbl)) {
    return true;
  } else {
    return xa_be_x64_sp_lbl_ahead_p(lbl, al_tail(xs));
  }
}

/// Thread a fast-path diamond branch `(1 d1 A) (24 d1 B) (31 d1 M) (3 5 off B) (10 d1 K) (5 "l" L_join)` past
/// `L_join`'s identical re-test `(0 L_join) (1 d2 A) (2 tmp 5 off) (24 d2 tmp) (31 d2 M) (10 d2 K) (5 "ge" L_full)`
/// directly to a fresh label right after `(5 "ge" L_full)` when `d2`, `tmp`, and flags die afterward.
// local
[[nodiscard]] AlVal xa_be_x64_sp_thread_diamond(auto xs, auto lt_m, auto next_lbl, auto ins_m, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    const auto r1 = al_tail(xs);
    if ((op == int64_t{0}) && al_has(ins_m, al_nth(int64_t{1}, ins))) {
      const auto nlbl = al_get(ins_m, al_nth(int64_t{1}, ins));
      const auto i1 = al_head(r1);
      const auto i2 = al_head(al_tail(r1));
      const auto i3 = al_head(al_tail(al_tail(r1)));
      const auto i4 = al_head(al_tail(al_tail(al_tail(r1))));
      const auto i5 = al_head(al_tail(al_tail(al_tail(al_tail(r1)))));
      const auto i6 = al_head(al_tail(al_tail(al_tail(al_tail(al_tail(r1))))));
      const auto tail = al_tail(al_tail(al_tail(al_tail(al_tail(al_tail(r1))))));
      return xa_be_x64_sp_thread_diamond(
        tail,
        lt_m,
        next_lbl,
        al_del(ins_m, al_nth(int64_t{1}, ins)),
        al_cons(al_list(int64_t{0}, nlbl), al_cons(i6, al_cons(i5, al_cons(i4, al_cons(i3, al_cons(i2, al_cons(i1, al_cons(ins, acc))))))))
      );
    } else if ((op == int64_t{1}) &&
      al_is_pair(r1) &&
      (al_head(al_head(r1)) == int64_t{24}) &&
      (al_head(al_tail(al_head(r1))) == al_head(al_tail(ins))) &&
      al_is_pair(al_tail(r1)) &&
      (al_head(al_head(al_tail(r1))) == int64_t{31}) &&
      (al_head(al_tail(al_head(al_tail(r1)))) == al_head(al_tail(ins))) &&
      al_is_pair(al_tail(al_tail(r1))) &&
      (al_head(al_head(al_tail(al_tail(r1)))) == int64_t{3}) &&
      (al_nth(int64_t{1}, al_head(al_tail(al_tail(r1)))) == int64_t{5}) &&
      (al_nth(int64_t{3}, al_head(al_tail(al_tail(r1)))) == al_nth(int64_t{2}, al_head(r1))) &&
      al_is_pair(al_tail(al_tail(al_tail(r1)))) &&
      (al_head(al_head(al_tail(al_tail(al_tail(r1))))) == int64_t{10}) &&
      (al_head(al_tail(al_head(al_tail(al_tail(al_tail(r1)))))) == al_head(al_tail(ins))) &&
      al_is_pair(al_tail(al_tail(al_tail(al_tail(r1))))) &&
      ((al_head(al_head(al_tail(al_tail(al_tail(al_tail(r1)))))) == int64_t{5}) ||
        (al_head(al_head(al_tail(al_tail(al_tail(al_tail(r1)))))) == int64_t{6})) &&
      al_equal(al_head(al_tail(al_head(al_tail(al_tail(al_tail(al_tail(r1))))))), "l")) {
      const auto a = al_nth(int64_t{2}, ins);
      const auto b = al_nth(int64_t{2}, al_head(r1));
      const auto m = al_nth(int64_t{2}, al_head(al_tail(r1)));
      const auto off = al_nth(int64_t{2}, al_head(al_tail(al_tail(r1))));
      const auto k = al_nth(int64_t{2}, al_head(al_tail(al_tail(al_tail(r1)))));
      const auto jcc = al_head(al_tail(al_tail(al_tail(al_tail(r1)))));
      const auto ljoin = al_nth(int64_t{2}, jcc);
      const auto jt = [&]() -> AlVal {
        if ((!(a == b)) &&
          (!(a == al_head(al_tail(ins)))) &&
          (!(b == al_head(al_tail(ins)))) &&
          (!(a == int64_t{5})) &&
          (!(b == int64_t{5})) &&
          (!(al_has(ins_m, ljoin))) &&
          al_has(lt_m, ljoin) &&
          al_truthy(xa_be_x64_sp_lbl_ahead_p(ljoin, al_tail(al_tail(al_tail(al_tail(al_tail(r1)))))))) {
          return al_get(lt_m, ljoin);
        } else {
          return nullptr;
        }
      }();
      if (al_is_pair(jt) &&
        al_is_pair(al_tail(jt)) &&
        al_is_pair(al_tail(al_tail(jt))) &&
        al_is_pair(al_tail(al_tail(al_tail(jt)))) &&
        al_is_pair(al_tail(al_tail(al_tail(al_tail(jt))))) &&
        al_is_pair(al_tail(al_tail(al_tail(al_tail(al_tail(jt)))))) &&
        al_truthy([&]() -> AlVal {
          const auto t1 = al_head(jt);
          const auto t2 = al_head(al_tail(jt));
          const auto t3 = al_head(al_tail(al_tail(jt)));
          const auto t4 = al_head(al_tail(al_tail(al_tail(jt))));
          const auto t5 = al_head(al_tail(al_tail(al_tail(al_tail(jt)))));
          const auto t6 = al_head(al_tail(al_tail(al_tail(al_tail(al_tail(jt))))));
          const auto after = al_tail(al_tail(al_tail(al_tail(al_tail(al_tail(jt))))));
          return al_and(
            (al_head(t1) == int64_t{1}),
            [&]() -> AlVal {
              return al_and(
                (al_nth(int64_t{2}, t1) == a),
                [&]() -> AlVal {
                  return al_and(
                    (al_head(t2) == int64_t{2}),
                    [&]() -> AlVal {
                      return al_and(
                        (al_nth(int64_t{2}, t2) == int64_t{5}),
                        [&]() -> AlVal {
                          return al_and(
                            (al_nth(int64_t{3}, t2) == off),
                            [&]() -> AlVal {
                              return al_and(
                                (!(al_head(al_tail(t2)) == al_head(al_tail(t1)))),
                                [&]() -> AlVal {
                                  return al_and(
                                    (al_head(t3) == int64_t{24}),
                                    [&]() -> AlVal {
                                      return al_and(
                                        (al_head(al_tail(t3)) == al_head(al_tail(t1))),
                                        [&]() -> AlVal {
                                          return al_and(
                                            (al_nth(int64_t{2}, t3) == al_head(al_tail(t2))),
                                            [&]() -> AlVal {
                                              return al_and(
                                                (al_head(t4) == int64_t{31}),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    (al_head(al_tail(t4)) == al_head(al_tail(t1))),
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        al_equal(al_nth(int64_t{2}, t4), m),
                                                        [&]() -> AlVal {
                                                          return al_and(
                                                            (al_head(t5) == int64_t{10}),
                                                            [&]() -> AlVal {
                                                              return al_and(
                                                                (al_head(al_tail(t5)) == al_head(al_tail(t1))),
                                                                [&]() -> AlVal {
                                                                  return al_and(
                                                                    al_equal(al_nth(int64_t{2}, t5), k),
                                                                    [&]() -> AlVal {
                                                                      return al_and(
                                                                        ((al_head(t6) == int64_t{5}) || (al_head(t6) == int64_t{6})),
                                                                        [&]() -> AlVal {
                                                                          return al_and(
                                                                            al_equal(al_head(al_tail(t6)), "ge"),
                                                                            [&]() -> AlVal {
                                                                              return al_and(
                                                                                xa_be_x64_pp_overwrites_soon_p(al_head(al_tail(t1)), after, lt_m, int64_t{16}),
                                                                                [&]() -> AlVal {
                                                                                  return al_and(
                                                                                    xa_be_x64_pp_overwrites_soon_p(al_head(al_tail(t2)), after, lt_m, int64_t{16}),
                                                                                    [&]() -> AlVal {
                                                                                      return xa_be_x64_pp_flags_dead_p(after, int64_t{16});
                                                                                    }
                                                                                  );
                                                                                }
                                                                              );
                                                                            }
                                                                          );
                                                                        }
                                                                      );
                                                                    }
                                                                  );
                                                                }
                                                              );
                                                            }
                                                          );
                                                        }
                                                      );
                                                    }
                                                  );
                                                }
                                              );
                                            }
                                          );
                                        }
                                      );
                                    }
                                  );
                                }
                              );
                            }
                          );
                        }
                      );
                    }
                  );
                }
              );
            }
          );
        }())) {
        const auto nlbl = next_lbl;
        return xa_be_x64_sp_thread_diamond(
          al_tail(al_tail(al_tail(al_tail(al_tail(r1))))),
          lt_m,
          al_fx_add(next_lbl, int64_t{1}),
          al_put(ins_m, ljoin, nlbl),
          al_cons(al_list(al_head(jcc), "l", nlbl), al_cons(al_head(al_tail(al_tail(al_tail(r1)))), al_cons(al_head(al_tail(al_tail(r1))), al_cons(al_head(al_tail(r1)), al_cons(al_head(r1), al_cons(ins, acc))))))
        );
      } else {
        return xa_be_x64_sp_thread_diamond(r1, lt_m, next_lbl, ins_m, al_cons(ins, acc));
      }
    } else {
      return xa_be_x64_sp_thread_diamond(r1, lt_m, next_lbl, ins_m, al_cons(ins, acc));
    }
  }
}

/// Exact CFG BFS proving GPR `r` is never read before being overwritten or returned from index `start` in `v`.
/// Fails closed on indirect control flow (`op 59`/`60`), inline data (`46..49`), and non-scratch regs at `ret`.
// local
[[nodiscard]] AlVal xa_be_x64_sp_reg_dead_bfs(auto v, auto n, auto lbl_m, auto r, auto save_off_m, auto work, auto vis) {
  if (al_is_null(work)) {
    return true;
  } else {
    const auto i = al_head(work);
    const auto rest = al_tail(work);
    if ((i < int64_t{0}) || (i >= n) || al_has(vis, i)) {
      return xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, rest, vis);
    } else {
      const auto vis1 = al_put(vis, i, true);
      const auto ins = al_vec_ref(v, i);
      const auto op = al_head(ins);
      if ((op == int64_t{60}) ||
        (op == int64_t{59}) ||
        (op == int64_t{46}) ||
        (op == int64_t{47}) ||
        (op == int64_t{48}) ||
        (op == int64_t{49})) {
        return nullptr;
      } else if (op == int64_t{21}) {
        if ((r == int64_t{10}) || (r == int64_t{11})) {
          return xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, rest, vis1);
        } else {
          return nullptr;
        }
      } else if (((op == int64_t{7}) || (op == int64_t{8}) || (op == int64_t{9})) &&
        al_truthy(xa_be_x64_noreturn_rt_p(al_nth(int64_t{1}, ins)))) {
        return xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, rest, vis1);
      } else if ((op == int64_t{7}) || (op == int64_t{8})) {
        const auto tgt = al_if(al_has(lbl_m, al_nth(int64_t{1}, ins)), [&]() { return al_get(lbl_m, al_nth(int64_t{1}, ins)); }, [&]() { return int64_t{-1}; });
        if (tgt < int64_t{0}) {
          return nullptr;
        } else {
          return xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, al_cons(tgt, rest), vis1);
        }
      } else if ((op == int64_t{5}) || (op == int64_t{6})) {
        const auto tgt = al_nth(int64_t{2}, ins);
        if (al_truthy(xa_be_x64_noreturn_rt_p(tgt))) {
          return xa_be_x64_sp_reg_dead_bfs(
            v,
            n,
            lbl_m,
            r,
            save_off_m,
            al_cons(al_fx_add(i, int64_t{1}), rest),
            vis1
          );
        } else if (al_has(lbl_m, tgt)) {
          return xa_be_x64_sp_reg_dead_bfs(
            v,
            n,
            lbl_m,
            r,
            save_off_m,
            al_cons(al_get(lbl_m, tgt), al_cons(al_fx_add(i, int64_t{1}), rest)),
            vis1
          );
        } else {
          return nullptr;
        }
      } else if (op == int64_t{9}) {
        if ((r == int64_t{3}) ||
          (r == int64_t{12}) ||
          (r == int64_t{13}) ||
          (r == int64_t{14}) ||
          (r == int64_t{15})) {
          return xa_be_x64_sp_reg_dead_bfs(
            v,
            n,
            lbl_m,
            r,
            save_off_m,
            al_cons(al_fx_add(i, int64_t{1}), rest),
            vis1
          );
        } else {
          return nullptr;
        }
      } else if (((op == int64_t{1}) ||
          (op == int64_t{2}) ||
          (op == int64_t{14}) ||
          (op == int64_t{38}) ||
          (op == int64_t{135}) ||
          (op == int64_t{143}) ||
          (op == int64_t{245})) &&
        (al_head(al_tail(ins)) == r) &&
        (!(al_nth(int64_t{2}, ins) == r))) {
        return xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, rest, vis1);
      } else if (((op == int64_t{40}) ||
          (op == int64_t{42}) ||
          (op == int64_t{44}) ||
          (op == int64_t{120}) ||
          (op == int64_t{148}) ||
          (op == int64_t{187}) ||
          (op == int64_t{246}) ||
          (op == int64_t{247})) &&
        (al_head(al_tail(ins)) == r) &&
        (!(al_nth(int64_t{2}, ins) == r)) &&
        (!(al_nth(int64_t{3}, ins) == r))) {
        return xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, rest, vis1);
      } else if ((op == int64_t{4}) && (al_head(al_tail(ins)) == r)) {
        return xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, rest, vis1);
      } else if (((op == int64_t{27}) || (op == int64_t{163})) &&
        (al_head(al_tail(ins)) == r) &&
        (al_nth(int64_t{2}, ins) == r)) {
        return xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, rest, vis1);
      } else if (al_equal(ins, sexp(int64_t{1}, int64_t{4}, int64_t{5})) ||
        al_equal(ins, sexp(int64_t{19}, int64_t{5}))) {
        return xa_be_x64_sp_reg_dead_bfs(
          v,
          n,
          lbl_m,
          r,
          save_off_m,
          al_cons(al_fx_add(i, int64_t{1}), rest),
          vis1
        );
      } else if (!((xa_be_x64_crf_ins_cs_mask(ins) & al_shl(int64_t{1}, r)) == int64_t{0})) {
        return nullptr;
      } else {
        return xa_be_x64_sp_reg_dead_bfs(
          v,
          n,
          lbl_m,
          r,
          save_off_m,
          al_cons(al_fx_add(i, int64_t{1}), rest),
          vis1
        );
      }
    }
  }
}

/// Fold `(148 r B X 0 D1) (142 r 0 0) (11 X D2) (163 c c) (148 r X B 0 0) (136 r 0 c)` into `(136 r (D2-D1) c)`
/// using exact CFG deadness for callee-saved `X`, plus local duplicate `[rbp+off]` reload and `add+lea` folding.
/// Clause (b) requires non-nil `bad-m` (proving zero `rbp`/`rsp` escapes) and `off` absent from `bad-m`.
// local
[[nodiscard]] AlVal xa_be_x64_sp_post_polish(auto v, auto i, auto n, auto lbl_m, auto lt_m, auto bad_m, auto acc) {
  if (i >= n) {
    return al_reverse(acc);
  } else {
    const auto ins = al_vec_ref(v, i);
    const auto op = al_head(ins);
    if ((op == int64_t{148}) &&
      (al_nth(int64_t{4}, ins) == int64_t{0}) &&
      (al_fx_add(i, int64_t{5}) < n) &&
      al_truthy([&]() -> AlVal {
        const auto r = al_head(al_tail(ins));
        const auto b = al_nth(int64_t{2}, ins);
        const auto x = al_nth(int64_t{3}, ins);
        const auto d1 = al_nth(int64_t{5}, ins);
        const auto st1 = al_vec_ref(v, al_fx_add(i, int64_t{1}));
        const auto addi = al_vec_ref(v, al_fx_add(i, int64_t{2}));
        const auto zro = al_vec_ref(v, al_fx_add(i, int64_t{3}));
        const auto lea2 = al_vec_ref(v, al_fx_add(i, int64_t{4}));
        const auto st2 = al_vec_ref(v, al_fx_add(i, int64_t{5}));
        return al_and(
          (al_head(st1) == int64_t{142}),
          [&]() -> AlVal {
            return al_and(
              (al_nth(int64_t{1}, st1) == r),
              [&]() -> AlVal {
                return al_and(
                  al_equal(al_nth(int64_t{2}, st1), int64_t{0}),
                  [&]() -> AlVal {
                    return al_and(
                      (al_head(addi) == int64_t{11}),
                      [&]() -> AlVal {
                        return al_and(
                          (al_head(al_tail(addi)) == x),
                          [&]() -> AlVal {
                            return al_and(
                              (al_head(zro) == int64_t{163}),
                              [&]() -> AlVal {
                                return al_and(
                                  (al_head(al_tail(zro)) == al_nth(int64_t{2}, zro)),
                                  [&]() -> AlVal {
                                    return al_and(
                                      (!(al_head(al_tail(zro)) == r)),
                                      [&]() -> AlVal {
                                        return al_and(
                                          (al_head(lea2) == int64_t{148}),
                                          [&]() -> AlVal {
                                            return al_and(
                                              (al_head(al_tail(lea2)) == r),
                                              [&]() -> AlVal {
                                                return al_and(
                                                  (al_nth(int64_t{4}, lea2) == int64_t{0}),
                                                  [&]() -> AlVal {
                                                    return al_and(
                                                      al_equal(al_nth(int64_t{5}, lea2), int64_t{0}),
                                                      [&]() -> AlVal {
                                                        return al_and(
                                                          (((al_nth(int64_t{2}, lea2) == x) && (al_nth(int64_t{3}, lea2) == b)) ||
                                                            ((al_nth(int64_t{2}, lea2) == b) && (al_nth(int64_t{3}, lea2) == x))),
                                                          [&]() -> AlVal {
                                                            return al_and(
                                                              (al_head(st2) == int64_t{136}),
                                                              [&]() -> AlVal {
                                                                return al_and(
                                                                  (al_nth(int64_t{1}, st2) == r),
                                                                  [&]() -> AlVal {
                                                                    return al_and(
                                                                      al_equal(al_nth(int64_t{2}, st2), int64_t{0}),
                                                                      [&]() -> AlVal {
                                                                        return al_and(
                                                                          (al_nth(int64_t{3}, st2) == al_head(al_tail(zro))),
                                                                          [&]() -> AlVal {
                                                                            return al_and(
                                                                              (!(r == b)),
                                                                              [&]() -> AlVal {
                                                                                return al_and(
                                                                                  (!(r == x)),
                                                                                  [&]() -> AlVal {
                                                                                    return al_and(
                                                                                      ((x == int64_t{3}) ||
                                                                                        (x == int64_t{12}) ||
                                                                                        (x == int64_t{13}) ||
                                                                                        (x == int64_t{14}) ||
                                                                                        (x == int64_t{15})),
                                                                                      [&]() -> AlVal {
                                                                                        return al_and(
                                                                                          xa_be_x64_i32_fits((al_nth(int64_t{2}, addi) - d1)),
                                                                                          [&]() -> AlVal {
                                                                                            return al_and(
                                                                                              xa_be_x64_sp_reg_dead_bfs(
                                                                                                v,
                                                                                                n,
                                                                                                lbl_m,
                                                                                                x,
                                                                                                nullptr,
                                                                                                al_list(al_fx_add(i, int64_t{6})),
                                                                                                AlMap{}
                                                                                              ),
                                                                                              [&]() -> AlVal {
                                                                                                return xa_be_x64_pp_flags_dead_p(
                                                                                                  xa_be_x64_sp_vec_tail(v, al_fx_add(i, int64_t{6}), n, nullptr),
                                                                                                  int64_t{16}
                                                                                                );
                                                                                              }
                                                                                            );
                                                                                          }
                                                                                        );
                                                                                      }
                                                                                    );
                                                                                  }
                                                                                );
                                                                              }
                                                                            );
                                                                          }
                                                                        );
                                                                      }
                                                                    );
                                                                  }
                                                                );
                                                              }
                                                            );
                                                          }
                                                        );
                                                      }
                                                    );
                                                  }
                                                );
                                              }
                                            );
                                          }
                                        );
                                      }
                                    );
                                  }
                                );
                              }
                            );
                          }
                        );
                      }
                    );
                  }
                );
              }
            );
          }
        );
      }())) {
      const auto r = al_head(al_tail(ins));
      const auto d1 = al_nth(int64_t{5}, ins);
      const auto st1 = al_vec_ref(v, al_fx_add(i, int64_t{1}));
      const auto d2 = al_nth(int64_t{2}, al_vec_ref(v, al_fx_add(i, int64_t{2})));
      const auto zro = al_vec_ref(v, al_fx_add(i, int64_t{3}));
      return xa_be_x64_sp_post_polish(
        v,
        al_fx_add(i, int64_t{6}),
        n,
        lbl_m,
        lt_m,
        bad_m,
        al_cons(al_list(int64_t{136}, r, (d2 - d1), al_head(al_tail(zro))), al_cons(zro, al_cons(st1, al_cons(ins, acc))))
      );
    } else if ((!al_is_null(bad_m)) &&
      (op == int64_t{2}) &&
      (al_nth(int64_t{2}, ins) == int64_t{5}) &&
      (al_fx_add(i, int64_t{5}) < n) &&
      al_truthy([&]() -> AlVal {
        const auto d = al_head(al_tail(ins));
        const auto off = al_nth(int64_t{3}, ins);
        const auto i1 = al_vec_ref(v, al_fx_add(i, int64_t{1}));
        const auto i2 = al_vec_ref(v, al_fx_add(i, int64_t{2}));
        const auto i3 = al_vec_ref(v, al_fx_add(i, int64_t{3}));
        const auto i4 = al_vec_ref(v, al_fx_add(i, int64_t{4}));
        const auto i5 = al_vec_ref(v, al_fx_add(i, int64_t{5}));
        return al_and(
          (!(al_has(bad_m, off))),
          [&]() -> AlVal {
            return al_and(
              (!(d == int64_t{11})),
              [&]() -> AlVal {
                return al_and(
                  (!(d == int64_t{4})),
                  [&]() -> AlVal {
                    return al_and(
                      (!(d == int64_t{5})),
                      [&]() -> AlVal {
                        return al_and(
                          (al_head(i1) == int64_t{31}),
                          [&]() -> AlVal {
                            return al_and(
                              (al_head(al_tail(i1)) == d),
                              [&]() -> AlVal {
                                return al_and(
                                  (al_head(i2) == int64_t{2}),
                                  [&]() -> AlVal {
                                    return al_and(
                                      (al_nth(int64_t{2}, i2) == int64_t{5}),
                                      [&]() -> AlVal {
                                        return al_and(
                                          (!(al_head(al_tail(i2)) == d)),
                                          [&]() -> AlVal {
                                            return al_and(
                                              (!(al_head(al_tail(i2)) == int64_t{11})),
                                              [&]() -> AlVal {
                                                return al_and(
                                                  (al_head(i3) == int64_t{148}),
                                                  [&]() -> AlVal {
                                                    return al_and(
                                                      (al_head(al_tail(i3)) == int64_t{11}),
                                                      [&]() -> AlVal {
                                                        return al_and(
                                                          (al_nth(int64_t{3}, i3) == d),
                                                          [&]() -> AlVal {
                                                            return al_and(
                                                              (!(al_nth(int64_t{2}, i3) == d)),
                                                              [&]() -> AlVal {
                                                                return al_and(
                                                                  (!(al_nth(int64_t{2}, i3) == int64_t{4})),
                                                                  [&]() -> AlVal {
                                                                    return al_and(
                                                                      (!(al_nth(int64_t{2}, i3) == int64_t{5})),
                                                                      [&]() -> AlVal {
                                                                        return al_and(
                                                                          (!(al_nth(int64_t{2}, i3) == int64_t{11})),
                                                                          [&]() -> AlVal {
                                                                            return al_and(
                                                                              (al_head(i4) == int64_t{144}),
                                                                              [&]() -> AlVal {
                                                                                return al_and(
                                                                                  (al_nth(int64_t{1}, i4) == int64_t{11}),
                                                                                  [&]() -> AlVal {
                                                                                    return al_and(
                                                                                      (al_nth(int64_t{3}, i4) == al_head(al_tail(i2))),
                                                                                      [&]() -> AlVal {
                                                                                        return al_and(
                                                                                          al_equal(i5, ins),
                                                                                          [&]() -> AlVal {
                                                                                            return xa_be_x64_pp_flags_dead_p(
                                                                                              xa_be_x64_sp_vec_tail(v, al_fx_add(i, int64_t{6}), n, nullptr),
                                                                                              int64_t{16}
                                                                                            );
                                                                                          }
                                                                                        );
                                                                                      }
                                                                                    );
                                                                                  }
                                                                                );
                                                                              }
                                                                            );
                                                                          }
                                                                        );
                                                                      }
                                                                    );
                                                                  }
                                                                );
                                                              }
                                                            );
                                                          }
                                                        );
                                                      }
                                                    );
                                                  }
                                                );
                                              }
                                            );
                                          }
                                        );
                                      }
                                    );
                                  }
                                );
                              }
                            );
                          }
                        );
                      }
                    );
                  }
                );
              }
            );
          }
        );
      }())) {
      const auto d = al_head(al_tail(ins));
      const auto i1 = al_vec_ref(v, al_fx_add(i, int64_t{1}));
      const auto i2 = al_vec_ref(v, al_fx_add(i, int64_t{2}));
      const auto i3 = al_vec_ref(v, al_fx_add(i, int64_t{3}));
      const auto i4 = al_vec_ref(v, al_fx_add(i, int64_t{4}));
      return xa_be_x64_sp_post_polish(
        v,
        al_fx_add(i, int64_t{6}),
        n,
        lbl_m,
        lt_m,
        bad_m,
        al_cons(i4, al_cons(al_list(
          int64_t{148},
          int64_t{11},
          al_nth(int64_t{2}, i3),
          int64_t{11},
          al_nth(int64_t{4}, i3),
          al_nth(int64_t{5}, i3)
        ), al_cons(i2, al_cons(al_list(int64_t{31}, int64_t{11}, al_nth(int64_t{2}, i1)), al_cons(al_list(int64_t{1}, int64_t{11}, d), al_cons(ins, acc))))))
      );
    } else if ((op == int64_t{11}) &&
      (!(al_head(al_tail(ins)) == int64_t{4})) &&
      (!(al_head(al_tail(ins)) == int64_t{5})) &&
      (!(al_is_null(xa_be_x64_sp_try_add_lea_fold(v, i, n, lt_m))))) {
      const auto m = xa_be_x64_sp_try_add_lea_fold(v, i, n, lt_m);
      return xa_be_x64_sp_post_polish(
        v,
        al_tail(m),
        n,
        lbl_m,
        lt_m,
        bad_m,
        al_append(al_head(m), acc)
      );
    } else {
      return xa_be_x64_sp_post_polish(
        v,
        al_fx_add(i, int64_t{1}),
        n,
        lbl_m,
        lt_m,
        bad_m,
        al_cons(ins, acc)
      );
    }
  }
}

/// Scan up to 5 `r`-free ops after `(11 r imm1)` for `(148 r b r 0 imm2)` (folding `imm1` into the `lea` disp).
// local
[[nodiscard]] AlVal xa_be_x64_sp_try_add_lea_fold(auto v, auto i, auto n, auto lt_m) {
  const auto ins = al_vec_ref(v, i);
  const auto r = al_head(al_tail(ins));
  const auto imm1 = al_nth(int64_t{2}, ins);
  if (!(al_truthy(xa_be_x64_pp_flags_dead_p(
    xa_be_x64_sp_vec_tail(v, al_fx_add(i, int64_t{1}), n, nullptr),
    int64_t{16}
  )))) {
    return nullptr;
  } else {
    return xa_be_x64_sp_scan_add_lea(
      v,
      al_fx_add(i, int64_t{1}),
      n,
      r,
      imm1,
      lt_m,
      int64_t{5},
      nullptr
    );
  }
}

/// Helper walk for `xa-be-x64-sp-try-add-lea-fold`.
// local
[[nodiscard]] AlVal xa_be_x64_sp_scan_add_lea(auto v, auto j, auto n, auto r, auto imm1, auto lt_m, int64_t fuel, auto acc) {
  if ((j >= n) || (fuel <= int64_t{0})) {
    return nullptr;
  } else {
    const auto ins = al_vec_ref(v, j);
    const auto op = al_head(ins);
    if ((op == int64_t{148}) &&
      (al_head(al_tail(ins)) == r) &&
      (al_nth(int64_t{4}, ins) == int64_t{0}) &&
      (((al_nth(int64_t{3}, ins) == r) && (!(al_nth(int64_t{2}, ins) == r))) ||
        ((al_nth(int64_t{2}, ins) == r) && (!(al_nth(int64_t{3}, ins) == r)))) &&
      al_truthy([&]() -> AlVal {
        const auto b = al_if((al_nth(int64_t{3}, ins) == r), [&]() { return al_nth(int64_t{2}, ins); }, [&]() { return al_nth(int64_t{3}, ins); });
        const auto d2 = (imm1 + al_nth(int64_t{5}, ins));
        return al_and(
          xa_be_x64_i32_fits(d2),
          [&]() -> AlVal {
            return (!((b == int64_t{5}) && (d2 < int64_t{0})));
          }
        );
      }())) {
      const auto b = al_if((al_nth(int64_t{3}, ins) == r), [&]() { return al_nth(int64_t{2}, ins); }, [&]() { return al_nth(int64_t{3}, ins); });
      return al_cons(al_cons(al_list(int64_t{148}, r, b, r, int64_t{0}, (imm1 + al_nth(int64_t{5}, ins))), acc), al_fx_add(j, int64_t{1}));
    } else if (((op == int64_t{4}) || (op == int64_t{10}) || (op == int64_t{11}) || (op == int64_t{12})) &&
      (!(al_head(al_tail(ins)) == r))) {
      return xa_be_x64_sp_scan_add_lea(
        v,
        al_fx_add(j, int64_t{1}),
        n,
        r,
        imm1,
        lt_m,
        al_fx_sub(fuel, int64_t{1}),
        al_cons(ins, acc)
      );
    } else if ((op == int64_t{22}) &&
      (!(al_head(al_tail(ins)) == r)) &&
      (!(al_nth(int64_t{2}, ins) == r))) {
      return xa_be_x64_sp_scan_add_lea(
        v,
        al_fx_add(j, int64_t{1}),
        n,
        r,
        imm1,
        lt_m,
        al_fx_sub(fuel, int64_t{1}),
        al_cons(ins, acc)
      );
    } else if (((op == int64_t{5}) || (op == int64_t{6})) &&
      al_truthy(xa_be_x64_sp_trap_lbl_p(al_nth(int64_t{2}, ins), lt_m))) {
      return xa_be_x64_sp_scan_add_lea(
        v,
        al_fx_add(j, int64_t{1}),
        n,
        r,
        imm1,
        lt_m,
        al_fx_sub(fuel, int64_t{1}),
        al_cons(ins, acc)
      );
    } else {
      return nullptr;
    }
  }
}

/// Framed `no-tc`+`noguard` spill optimization: base-add remat/fold, free NHR cs promotion, redundant diamond threading,
/// entry-dominated alignment-check elision, and post-polish (dead-cs lea-delta, dup-reload, add+lea).
/// Fails closed if `ir` contains any indirect register jump (`op 60`).
[[nodiscard]] AlVal xa_be_x64_framed_raw_opt(auto ir, auto allow_p) {
  if (al_is_null(ir) || (!al_truthy(allow_p)) || al_truthy(xa_be_x64_ext_has_indirect_p(ir))) {
    return ir;
  } else {
    const auto ir1 = xa_be_x64_remat_add_spills(ir);
    const auto ir2 = xa_be_x64_promote_one_spill(ir1);
    const auto ir3 = xa_be_x64_drop_entry_dom_tests(ir2);
    const auto lt = xa_be_x64_pp_lbl_tails(ir3, AlMap{});
    const auto mx = al_fx_add(xa_be_x64_sp_max_lbl(ir3, int64_t{100000}), int64_t{1});
    const auto ir4 = xa_be_x64_sp_thread_diamond(ir3, lt, mx, AlMap{}, nullptr);
    const auto sp4 = xa_be_x64_fcs_split_pro(ir4, nullptr);
    const auto sc4 = al_if(al_is_null(sp4), [&]() { return nullptr; }, [&]() { return xa_be_x64_sp_scan_rbp(al_nth(int64_t{2}, sp4), AlMap{}, AlMap{}); });
    const auto bad4 = al_if(al_is_null(sc4), [&]() { return nullptr; }, [&]() { return al_head(sc4); });
    const auto ix = xa_be_x64_sp_index_ir(ir4, int64_t{0}, AlMap{}, nullptr);
    const auto lt4 = xa_be_x64_pp_lbl_tails(ir4, AlMap{});
    return xa_be_x64_sp_post_polish(
      al_head(ix),
      int64_t{0},
      al_len(al_head(ix)),
      al_tail(ix),
      lt4,
      bad4,
      nullptr
    );
  }
}

/// Fold `(23 d s)` (`add d, s`) into a directly following `[d+disp]` load or store as a scale-1 SIB op when `d` and flags die.
[[nodiscard]] AlVal xa_be_x64_lv_fold_add_sib(auto d, auto s, auto o0, auto l0) {
  if ((d == int64_t{4}) ||
    (d == int64_t{5}) ||
    (s == int64_t{4}) ||
    (s == int64_t{5}) ||
    (!((l0 & int64_t{65536}) == int64_t{0}))) {
    return nullptr;
  } else {
    const auto op0 = al_head(o0);
    const auto d_dead = ((l0 & al_shl(int64_t{1}, d)) == int64_t{0});
    if (((op0 == int64_t{11}) || (op0 == int64_t{12})) &&
      (al_nth(int64_t{1}, o0) == d) &&
      al_truthy([&]() -> AlVal {
        const auto dp = al_if((op0 == int64_t{11}), [&]() { return al_nth(int64_t{2}, o0); }, [&]() { return al_fx_sub(int64_t{0}, al_nth(int64_t{2}, o0)); });
        return xa_be_x64_i32_fits(dp);
      }())) {
      return al_list(
        int64_t{148},
        d,
        d,
        s,
        int64_t{0},
        al_if((op0 == int64_t{11}), [&]() { return al_nth(int64_t{2}, o0); }, [&]() { return al_fx_sub(int64_t{0}, al_nth(int64_t{2}, o0)); })
      );
    } else if ((op0 == int64_t{14}) &&
      (al_nth(int64_t{2}, o0) == d) &&
      ((al_nth(int64_t{1}, o0) == d) || al_truthy(d_dead)) &&
      (!(al_nth(int64_t{1}, o0) == int64_t{4})) &&
      (!(al_nth(int64_t{1}, o0) == int64_t{5})) &&
      al_truthy(xa_be_x64_i32_fits(al_nth(int64_t{3}, o0)))) {
      return al_list(int64_t{148}, al_nth(int64_t{1}, o0), d, s, int64_t{0}, al_nth(int64_t{3}, o0));
    } else if (((op0 == int64_t{2}) || (op0 == int64_t{38})) &&
      (al_nth(int64_t{2}, o0) == d) &&
      ((al_nth(int64_t{1}, o0) == d) || al_truthy(d_dead)) &&
      al_truthy(xa_be_x64_i32_fits(al_nth(int64_t{3}, o0)))) {
      const auto nop = ((op0 == int64_t{2}) ? int64_t{187} : int64_t{40});
      const auto dp = al_nth(int64_t{3}, o0);
      if (dp == int64_t{0}) {
        return al_list(nop, al_nth(int64_t{1}, o0), d, s);
      } else {
        return al_list(nop, al_nth(int64_t{1}, o0), d, s, dp);
      }
    } else if (((op0 == int64_t{3}) || (op0 == int64_t{39})) &&
      (al_nth(int64_t{1}, o0) == d) &&
      al_truthy(d_dead) &&
      (!(al_nth(int64_t{3}, o0) == d)) &&
      al_truthy(xa_be_x64_i32_fits(al_nth(int64_t{2}, o0)))) {
      const auto nop = ((op0 == int64_t{3}) ? int64_t{188} : int64_t{41});
      const auto dp = al_nth(int64_t{2}, o0);
      if (dp == int64_t{0}) {
        return al_list(nop, d, s, al_nth(int64_t{3}, o0));
      } else {
        return al_list(nop, d, s, al_nth(int64_t{3}, o0), dp);
      }
    } else {
      return nullptr;
    }
  }
}

/// Fold `(34 a k)` (k in 1..3) into following `(23 d b)`, `(148 d b i 0 disp)`, or (k=3) `(187/188)` scaled SIB op.
[[nodiscard]] AlVal xa_be_x64_lv_fold_shl_add(auto a, auto k, auto o0, auto l0) {
  if ((!al_is_int(k)) ||
    (k < int64_t{1}) ||
    (k > int64_t{3}) ||
    (a == int64_t{4}) ||
    (a == int64_t{5}) ||
    (!((l0 & int64_t{65536}) == int64_t{0}))) {
    return nullptr;
  } else {
    const auto op0 = al_head(o0);
    const auto ad = ((l0 & al_shl(int64_t{1}, a)) == int64_t{0});
    if (op0 == int64_t{23}) {
      const auto d = al_nth(int64_t{1}, o0);
      const auto b = al_nth(int64_t{2}, o0);
      if ((d == int64_t{4}) ||
        (d == int64_t{5}) ||
        (b == int64_t{4}) ||
        (b == int64_t{5}) ||
        (d == b)) {
        return nullptr;
      } else if (d == a) {
        return al_list(int64_t{148}, a, b, a, k, int64_t{0});
      } else if ((b == a) && al_truthy(ad)) {
        return al_list(int64_t{148}, d, d, a, k, int64_t{0});
      } else {
        return nullptr;
      }
    } else if ((op0 == int64_t{148}) &&
      (al_nth(int64_t{4}, o0) == int64_t{0}) &&
      ((al_nth(int64_t{1}, o0) == a) || al_truthy(ad))) {
      const auto b = al_nth(int64_t{2}, o0);
      const auto ix = al_nth(int64_t{3}, o0);
      const auto other = [&]() -> AlVal {
        if ((ix == a) && (!(b == a))) {
          return b;
        } else if ((b == a) && (!(ix == a))) {
          return ix;
        } else {
          return int64_t{-1};
        }
      }();
      if ((other < int64_t{0}) || (other == int64_t{5})) {
        return nullptr;
      } else {
        return al_list(int64_t{148}, al_nth(int64_t{1}, o0), other, a, k, al_nth(int64_t{5}, o0));
      }
    } else if ((k == int64_t{3}) &&
      (op0 == int64_t{187}) &&
      ((al_nth(int64_t{1}, o0) == a) || al_truthy(ad))) {
      const auto b = al_nth(int64_t{2}, o0);
      const auto ix = al_nth(int64_t{3}, o0);
      const auto dp = xa_idx_disp(o0);
      const auto other = [&]() -> AlVal {
        if ((ix == a) && (!(b == a))) {
          return b;
        } else if ((b == a) && (!(ix == a))) {
          return ix;
        } else {
          return int64_t{-1};
        }
      }();
      if ((other < int64_t{0}) || (other == int64_t{5})) {
        return nullptr;
      } else if (dp == int64_t{0}) {
        return al_list(int64_t{44}, al_nth(int64_t{1}, o0), other, a);
      } else {
        return al_list(int64_t{44}, al_nth(int64_t{1}, o0), other, a, dp);
      }
    } else if ((k == int64_t{3}) &&
      (op0 == int64_t{188}) &&
      al_truthy(ad) &&
      (!(al_nth(int64_t{3}, o0) == a))) {
      const auto b = al_nth(int64_t{1}, o0);
      const auto ix = al_nth(int64_t{2}, o0);
      const auto dp = xa_idx_disp(o0);
      const auto other = [&]() -> AlVal {
        if ((ix == a) && (!(b == a))) {
          return b;
        } else if ((b == a) && (!(ix == a))) {
          return ix;
        } else {
          return int64_t{-1};
        }
      }();
      if ((other < int64_t{0}) || (other == int64_t{5})) {
        return nullptr;
      } else if (dp == int64_t{0}) {
        return al_list(int64_t{45}, other, a, al_nth(int64_t{3}, o0));
      } else {
        return al_list(int64_t{45}, other, a, al_nth(int64_t{3}, o0), dp);
      }
    } else {
      return nullptr;
    }
  }
}

/// Fold `(148 d b idx sc disp1)` into a directly following displacement add/lea or matching-scale SIB load/store.
[[nodiscard]] AlVal xa_be_x64_lv_fold_leasib(auto ins, auto o0, auto l0) {
  const auto d = al_nth(int64_t{1}, ins);
  const auto b = al_nth(int64_t{2}, ins);
  const auto ix = al_nth(int64_t{3}, ins);
  const auto sc = al_nth(int64_t{4}, ins);
  const auto dp1 = al_nth(int64_t{5}, ins);
  const auto op0 = al_head(o0);
  const auto d_dead = ((l0 & al_shl(int64_t{1}, d)) == int64_t{0});
  if ((b == int64_t{5}) || (ix == int64_t{4}) || (ix == int64_t{5})) {
    return nullptr;
  } else if (((op0 == int64_t{11}) || (op0 == int64_t{12})) &&
    (al_nth(int64_t{1}, o0) == d) &&
    ((l0 & int64_t{65536}) == int64_t{0})) {
    const auto sum = (dp1 + al_if((op0 == int64_t{11}), [&]() { return al_nth(int64_t{2}, o0); }, [&]() { return al_fx_sub(int64_t{0}, al_nth(int64_t{2}, o0)); }));
    if (al_truthy(xa_be_x64_i32_fits(sum))) {
      return al_list(int64_t{148}, d, b, ix, sc, sum);
    } else {
      return nullptr;
    }
  } else if ((op0 == int64_t{14}) &&
    (al_nth(int64_t{2}, o0) == d) &&
    ((al_nth(int64_t{1}, o0) == d) || al_truthy(d_dead)) &&
    (!(al_nth(int64_t{1}, o0) == int64_t{4})) &&
    (!(al_nth(int64_t{1}, o0) == int64_t{5})) &&
    al_truthy(xa_be_x64_i32_fits((dp1 + al_nth(int64_t{3}, o0))))) {
    return al_list(int64_t{148}, al_nth(int64_t{1}, o0), b, ix, sc, (dp1 + al_nth(int64_t{3}, o0)));
  } else if (((op0 == int64_t{2}) ||
      (op0 == int64_t{38}) ||
      (op0 == int64_t{135}) ||
      (op0 == int64_t{245})) &&
    (al_nth(int64_t{2}, o0) == d) &&
    ((al_nth(int64_t{1}, o0) == d) || al_truthy(d_dead)) &&
    al_truthy(xa_be_x64_i32_fits((dp1 + al_nth(int64_t{3}, o0))))) {
    const auto sum = (dp1 + al_nth(int64_t{3}, o0));
    const auto nop = [&]() -> AlVal {
      if ((op0 == int64_t{2}) && (sc == int64_t{3})) {
        return int64_t{44};
      } else if ((op0 == int64_t{2}) && (sc == int64_t{0})) {
        return int64_t{187};
      } else if ((op0 == int64_t{38}) && (sc == int64_t{0})) {
        return int64_t{40};
      } else if ((op0 == int64_t{245}) && (sc == int64_t{0})) {
        return int64_t{246};
      } else if ((op0 == int64_t{135}) && (sc == int64_t{2})) {
        return int64_t{42};
      } else if ((op0 == int64_t{135}) && (sc == int64_t{0})) {
        return int64_t{247};
      } else {
        return int64_t{0};
      }
    }();
    if (nop == int64_t{0}) {
      return nullptr;
    } else if (sum == int64_t{0}) {
      return al_list(nop, al_nth(int64_t{1}, o0), b, ix);
    } else {
      return al_list(nop, al_nth(int64_t{1}, o0), b, ix, sum);
    }
  } else if (((op0 == int64_t{3}) || (op0 == int64_t{39}) || (op0 == int64_t{136})) &&
    (al_nth(int64_t{1}, o0) == d) &&
    al_truthy(d_dead) &&
    (!(al_nth(int64_t{3}, o0) == d)) &&
    al_truthy(xa_be_x64_i32_fits((dp1 + al_nth(int64_t{2}, o0))))) {
    const auto sum = (dp1 + al_nth(int64_t{2}, o0));
    const auto nop = [&]() -> AlVal {
      if ((op0 == int64_t{3}) && (sc == int64_t{3})) {
        return int64_t{45};
      } else if ((op0 == int64_t{3}) && (sc == int64_t{0})) {
        return int64_t{188};
      } else if ((op0 == int64_t{39}) && (sc == int64_t{0})) {
        return int64_t{41};
      } else if ((op0 == int64_t{136}) && (sc == int64_t{2})) {
        return int64_t{43};
      } else if ((op0 == int64_t{136}) && (sc == int64_t{0})) {
        return int64_t{248};
      } else {
        return int64_t{0};
      }
    }();
    if (nop == int64_t{0}) {
      return nullptr;
    } else if (sum == int64_t{0}) {
      return al_list(nop, b, ix, al_nth(int64_t{3}, o0));
    } else {
      return al_list(nop, b, ix, al_nth(int64_t{3}, o0), sum);
    }
  } else {
    return nullptr;
  }
}

/// Match 1..2 consecutive integer `jcc` ops whose targets keep `r` dead for `shl`+`cmp` chain elision.
// local
[[nodiscard]] AlVal xa_be_x64_lv_shl_cmp_jccs(auto r, auto xs, auto ls, auto lbl_to_bid, auto live_in_m, auto jn, auto acc) {
  if ((jn > int64_t{0}) &&
    al_is_pair(xs) &&
    al_truthy([&]() -> AlVal {
      const auto x = al_head(xs);
      return al_and(
        ((al_head(x) == int64_t{5}) || (al_head(x) == int64_t{6})),
        [&]() -> AlVal {
          return al_and(
            xa_be_x64_invertible_cc_p(al_nth(int64_t{1}, x)),
            [&]() -> AlVal {
              return [&]() -> AlVal {
                const auto tin = xa_be_x64_lv_tgt_in(al_nth(int64_t{2}, x), lbl_to_bid, live_in_m);
                return ((tin >= int64_t{0}) && ((tin & al_shl(int64_t{1}, r)) == int64_t{0}));
              }();
            }
          );
        }
      );
    }())) {
    return xa_be_x64_lv_shl_cmp_jccs(
      r,
      al_tail(xs),
      al_tail(ls),
      lbl_to_bid,
      live_in_m,
      al_fx_sub(jn, int64_t{1}),
      al_cons(al_head(xs), acc)
    );
  } else {
    return al_list(acc, xs, ls);
  }
}

/// Match 1..8 `(10 r K_i)` + `jcc` comparisons right after zero-extended load + `shl r, k` (k in 1..3) with `r` dead at
/// every exit, returning `(list rev-rewritten live-after tail-out tail-lives)` or nil.
[[nodiscard]] AlVal xa_be_x64_lv_shl_cmp_chain(auto r, auto k, auto mask, auto xs, auto ls, auto lbl_to_bid, auto live_in_m, auto n, auto acc) {
  if ((n <= int64_t{0}) || al_is_null(xs)) {
    return nullptr;
  } else {
    const auto x = al_head(xs);
    const auto lx = al_head(ls);
    if ((al_head(x) == int64_t{10}) &&
      (al_nth(int64_t{1}, x) == r) &&
      al_truthy([&]() -> AlVal {
        const auto imm = al_nth(int64_t{2}, x);
        return (al_is_int(imm) && (imm >= int64_t{0}) && ((imm & mask) == int64_t{0}));
      }())) {
      const auto ncmp = al_list(int64_t{10}, r, al_shr(al_nth(int64_t{2}, x), k));
      if ((lx & al_shl(int64_t{1}, r)) == int64_t{0}) {
        if (al_is_null(al_tail(xs)) ||
          (!((al_head(al_head(al_tail(xs))) == int64_t{5}) ||
            (al_head(al_head(al_tail(xs))) == int64_t{6}))) ||
          al_truthy(xa_be_x64_invertible_cc_p(al_nth(int64_t{1}, al_head(al_tail(xs)))))) {
          return al_list(al_cons(ncmp, acc), lx, al_tail(xs), al_tail(ls));
        } else {
          return nullptr;
        }
      } else {
        const auto jr = xa_be_x64_lv_shl_cmp_jccs(
          r,
          al_tail(xs),
          al_tail(ls),
          lbl_to_bid,
          live_in_m,
          int64_t{2},
          al_cons(ncmp, acc)
        );
        if (al_eq(al_nth(int64_t{1}, jr), al_tail(xs))) {
          return nullptr;
        } else {
          return xa_be_x64_lv_shl_cmp_chain(
            r,
            k,
            mask,
            al_nth(int64_t{1}, jr),
            al_nth(int64_t{2}, jr),
            lbl_to_bid,
            live_in_m,
            al_fx_sub(n, int64_t{1}),
            al_nth(int64_t{0}, jr)
          );
        }
      }
    } else {
      return nullptr;
    }
  }
}

/// Return written-GPR bitmask for pure store-free/call-free GPR op inside a cold negative-index stub, or -1 if disallowed.
// local
[[nodiscard]] AlVal xa_be_x64_cc_stub_w(auto ins) {
  const auto op = al_head(ins);
  const auto xar_case_k = op;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{10}:
      case int64_t{22}:
      case int64_t{28}:
      {
        return int64_t{0};
      }
      case int64_t{1}:
      case int64_t{4}:
      case int64_t{11}:
      case int64_t{12}:
      case int64_t{14}:
      case int64_t{23}:
      case int64_t{24}:
      case int64_t{25}:
      case int64_t{26}:
      case int64_t{27}:
      case int64_t{31}:
      case int64_t{32}:
      case int64_t{33}:
      case int64_t{34}:
      case int64_t{35}:
      case int64_t{36}:
      case int64_t{141}:
      case int64_t{148}:
      case int64_t{163}:
      {
        return al_shl(int64_t{1}, al_nth(int64_t{1}, ins));
      }
      case int64_t{140}:
      {
        return al_shl(int64_t{1}, al_nth(int64_t{2}, ins));
      }
      default: break;
    }
  }
  return int64_t{-1};
}

/// Walk at most `lim` pure ops after `(5/6 cc L_cold)` to find an immediate local label `(0 L_ret)` and return `(L_ret . wmask)`.
// local
[[nodiscard]] AlVal xa_be_x64_cc_bridge(auto xs, auto lim, auto wmask) {
  if (al_is_null(xs) || (lim < int64_t{0})) {
    return nullptr;
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if (op == int64_t{0}) {
      if (al_truthy(xa_be_x64_peep_local_lbl_p(al_head(al_tail(ins))))) {
        return al_cons(al_head(al_tail(ins)), wmask);
      } else {
        return nullptr;
      }
    } else if (lim == int64_t{0}) {
      return nullptr;
    } else {
      const auto w = xa_be_x64_cc_stub_w(ins);
      if (w < int64_t{0}) {
        return nullptr;
      } else {
        return xa_be_x64_cc_bridge(al_tail(xs), al_fx_sub(lim, int64_t{1}), (wmask | w));
      }
    }
  }
}

/// Walk at most `lim` pure store-free/call-free ops from `(0 L_cold)` to its return jump `(5/6/7 ... L_ret)`.
// local
[[nodiscard]] AlVal xa_be_x64_cc_stub_end(auto xs, auto lim, auto wmask) {
  if (al_is_null(xs) || (lim <= int64_t{0})) {
    return nullptr;
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if (((op == int64_t{5}) || (op == int64_t{6})) &&
      al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(int64_t{2}, ins)))) {
      return al_cons(al_nth(int64_t{2}, ins), wmask);
    } else if ((op == int64_t{7}) && al_truthy(xa_be_x64_peep_local_lbl_p(al_head(al_tail(ins))))) {
      return al_cons(al_head(al_tail(ins)), wmask);
    } else {
      const auto w = xa_be_x64_cc_stub_w(ins);
      if (w < int64_t{0}) {
        return nullptr;
      } else {
        return xa_be_x64_cc_stub_end(al_tail(xs), al_fx_sub(lim, int64_t{1}), (wmask | w));
      }
    }
  }
}

/// Single linear scan collecting label positions, no-fallthrough flags, jump counts, bridges, and pure cold stubs.
// local
[[nodiscard]] AlVal xa_be_x64_cc_scan(auto xs, auto idx, auto prev_nf, auto pos_m, auto nf_m, auto jcnt_m, auto bad_m, auto br_m, auto st_m) {
  if (al_is_null(xs)) {
    return std::vector<AlVal>{pos_m, nf_m, jcnt_m, bad_m, br_m, st_m};
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    const auto r1 = al_tail(xs);
    if ((op == int64_t{60}) || (op == int64_t{46})) {
      return nullptr;
    } else if (op == int64_t{0}) {
      const auto lbl = al_head(al_tail(ins));
      const auto pm1 = al_put(pos_m, lbl, idx);
      const auto nf1 = al_if(al_truthy(prev_nf), [&]() { return al_put(nf_m, lbl, true); }, [&]() { return nf_m; });
      const auto st1 = [&]() -> AlVal {
        if (al_truthy(prev_nf) && al_truthy(xa_be_x64_peep_local_lbl_p(lbl))) {
          const auto se = xa_be_x64_cc_stub_end(r1, int64_t{8}, int64_t{0});
          if (al_is_null(se)) {
            return st_m;
          } else {
            return al_put(st_m, lbl, se);
          }
        } else {
          return st_m;
        }
      }();
      return xa_be_x64_cc_scan(
        r1,
        al_fx_add(idx, int64_t{1}),
        nullptr,
        pm1,
        nf1,
        jcnt_m,
        bad_m,
        br_m,
        st1
      );
    } else if ((op == int64_t{5}) || (op == int64_t{6})) {
      const auto tgt = al_nth(int64_t{2}, ins);
      const auto jc1 = al_put(jcnt_m, tgt, al_fx_add(al_if(al_has(jcnt_m, tgt), [&]() { return al_get(jcnt_m, tgt); }, [&]() { return int64_t{0}; }), int64_t{1}));
      const auto br1 = [&]() -> AlVal {
        if (al_truthy(xa_be_x64_peep_local_lbl_p(tgt)) && (!(al_has(br_m, tgt)))) {
          const auto b = xa_be_x64_cc_bridge(r1, int64_t{4}, int64_t{0});
          if (al_is_null(b)) {
            return br_m;
          } else {
            return al_put(br_m, tgt, b);
          }
        } else {
          return br_m;
        }
      }();
      return xa_be_x64_cc_scan(
        r1,
        al_fx_add(idx, int64_t{1}),
        nullptr,
        pos_m,
        nf_m,
        jc1,
        bad_m,
        br1,
        st_m
      );
    } else if (op == int64_t{7}) {
      const auto tgt = al_head(al_tail(ins));
      return xa_be_x64_cc_scan(
        r1,
        al_fx_add(idx, int64_t{1}),
        true,
        pos_m,
        nf_m,
        al_put(jcnt_m, tgt, al_fx_add(al_if(al_has(jcnt_m, tgt), [&]() { return al_get(jcnt_m, tgt); }, [&]() { return int64_t{0}; }), int64_t{1})),
        bad_m,
        br_m,
        st_m
      );
    } else if ((op == int64_t{8}) || (op == int64_t{9}) || (op == int64_t{17}) || (op == int64_t{47})) {
      return xa_be_x64_cc_scan(
        r1,
        al_fx_add(idx, int64_t{1}),
        (op == int64_t{8}),
        pos_m,
        nf_m,
        jcnt_m,
        al_put(bad_m, al_head(al_tail(ins)), true),
        br_m,
        st_m
      );
    } else if ((op == int64_t{15}) || (op == int64_t{16})) {
      return xa_be_x64_cc_scan(
        r1,
        al_fx_add(idx, int64_t{1}),
        nullptr,
        pos_m,
        nf_m,
        jcnt_m,
        al_put(bad_m, al_nth(int64_t{2}, ins), true),
        br_m,
        st_m
      );
    } else {
      return xa_be_x64_cc_scan(
        r1,
        al_fx_add(idx, int64_t{1}),
        (op == int64_t{21}),
        pos_m,
        nf_m,
        jcnt_m,
        bad_m,
        br_m,
        st_m
      );
    }
  }
}

/// Populate `pred-m` with `('cold-clob . mask)` for every cold-return diamond label `L_ret` proved store-free.
// local
[[nodiscard]] AlVal xa_be_x64_cc_fill(auto ks, auto pos_m, auto nf_m, auto jcnt_m, auto bad_m, auto br_m, auto st_m, auto ref0, auto pred_m) {
  if (al_is_null(ks)) {
    return pred_m;
  } else {
    const auto lc = al_head(ks);
    const auto se = al_get(st_m, lc);
    const auto lr = al_head(se);
    const auto br = al_get(br_m, lc);
    if (al_has(nf_m, lc) &&
      al_equal(al_get(jcnt_m, lc), int64_t{1}) &&
      (!(al_has(bad_m, lc))) &&
      (!(al_has(ref0, lc))) &&
      (!al_is_null(br)) &&
      al_equal(al_head(br), lr) &&
      al_equal(al_get(jcnt_m, lr), int64_t{1}) &&
      (!(al_has(bad_m, lr))) &&
      (!(al_has(ref0, lr))) &&
      al_has(pos_m, lr) &&
      al_has(pos_m, lc) &&
      (al_get(pos_m, lr) < al_get(pos_m, lc))) {
      return xa_be_x64_cc_fill(
        al_tail(ks),
        pos_m,
        nf_m,
        jcnt_m,
        bad_m,
        br_m,
        st_m,
        ref0,
        al_put(pred_m, lr, al_cons(al_sym("cold-clob"), (al_tail(se) | al_tail(br))))
      );
    } else {
      return xa_be_x64_cc_fill(al_tail(ks), pos_m, nf_m, jcnt_m, bad_m, br_m, st_m, ref0, pred_m);
    }
  }
}

/// Record `('cold-clob . gpr-mask)` in `pred-m` for every bounds-check cold-return diamond so peep preserves
/// `slot-m` and `copy-m` across unmodified registers.
[[nodiscard]] AlVal xa_be_x64_peep_cold_clobs(auto xs, auto ref0, auto pred_m) {
  const auto r0 = al_if(al_is_null(ref0), [&]() { return AlMap{}; }, [&]() { return ref0; });
  const auto pm = al_if(al_is_null(pred_m), [&]() { return AlMap{}; }, [&]() { return pred_m; });
  const auto sc = xa_be_x64_cc_scan(
    xs,
    int64_t{0},
    nullptr,
    AlMap{},
    AlMap{},
    AlMap{},
    AlMap{},
    AlMap{},
    AlMap{}
  );
  if (al_is_null(sc) || (al_len(al_at_c<5>(sc)) == int64_t{0})) {
    return pm;
  } else {
    return xa_be_x64_cc_fill(
      al_map_keys(al_at_c<5>(sc)),
      al_at_c<0>(sc),
      al_at_c<1>(sc),
      al_at_c<2>(sc),
      al_at_c<3>(sc),
      al_at_c<4>(sc),
      al_at_c<5>(sc),
      r0,
      pm
    );
  }
}

/// Filter `copy-m` dropping any entry touching a GPR in `mask` (without relinking).
// local
[[nodiscard]] AlVal xa_be_x64_peep_cm_mask(auto mask, auto al, auto acc) {
  if (al_is_null(al)) {
    return acc;
  } else {
    const auto p = al_head(al);
    return xa_be_x64_peep_cm_mask(
      mask,
      al_tail(al),
      [&]() -> AlVal {
        if (((mask & al_shl(int64_t{1}, al_head(p))) == int64_t{0}) &&
          ((mask & al_shl(int64_t{1}, al_tail(p))) == int64_t{0})) {
          return al_cons(p, acc);
        } else {
          return acc;
        }
      }()
    );
  }
}

/// Filter `slot-m` dropping any entry cached in a GPR in `mask`.
// local
[[nodiscard]] AlVal xa_be_x64_peep_sm_mask(auto mask, auto al, auto acc) {
  if (al_is_null(al)) {
    return acc;
  } else {
    const auto p = al_head(al);
    return xa_be_x64_peep_sm_mask(
      mask,
      al_tail(al),
      al_if(((mask & al_shl(int64_t{1}, al_tail(p))) == int64_t{0}), [&]() { return al_cons(p, acc); }, [&]() { return acc; })
    );
  }
}

/// Drop every `copy-m` and `slot-m` entry mentioning any GPR bit set in `mask`, returning `(cm . sm)`.
[[nodiscard]] AlVal xa_be_x64_peep_kill_mask(auto mask, auto cm, auto sm) {
  if (mask == int64_t{0}) {
    return al_cons(cm, sm);
  } else {
    return al_cons(al_if(al_is_null(cm), [&]() { return nullptr; }, [&]() { return xa_be_x64_peep_cm_mask(mask, cm, nullptr); }), al_if(al_is_null(sm), [&]() { return nullptr; }, [&]() { return xa_be_x64_peep_sm_mask(mask, sm, nullptr); }));
  }
}

/// True when `xs` has zero direct `jcc`/`jmp` edges targeting `"rt_prim_oob"` and every `(9 "rt_prim_oob")` call is
/// immediately followed by `(75)` (`pause` unreachable trap tail).
[[nodiscard]] AlVal xa_be_x64_trap_call_only_p(auto xs) {
  if (al_is_null(xs)) {
    return true;
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    const auto r1 = al_tail(xs);
    if (((op == int64_t{5}) || (op == int64_t{6})) &&
      al_equal(al_nth(int64_t{2}, ins), "rt_prim_oob")) {
      return nullptr;
    } else if (((op == int64_t{7}) || (op == int64_t{8})) &&
      al_equal(al_nth(int64_t{1}, ins), "rt_prim_oob")) {
      return nullptr;
    } else if ((op == int64_t{9}) && al_equal(al_nth(int64_t{1}, ins), "rt_prim_oob")) {
      if (al_is_pair(r1) && al_equal(al_head(r1), sexp(int64_t{75}))) {
        return xa_be_x64_trap_call_only_p(al_tail(r1));
      } else {
        return nullptr;
      }
    } else {
      return xa_be_x64_trap_call_only_p(r1);
    }
  }
}

/// Find maximum numeric local label in `xs` and detect whether `xs` establishes an `rbp` frame (`(18 5) (1 5 4)`).
// local
[[nodiscard]] AlVal xa_be_x64_trap_scan(auto xs, auto mx, auto framed, auto prev) {
  if (al_is_null(xs)) {
    return al_cons(mx, framed);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    const auto mx1 = al_if(((op == int64_t{0}) && al_is_int(al_nth(int64_t{1}, ins)) && (al_nth(int64_t{1}, ins) > mx)), [&]() { return al_nth(int64_t{1}, ins); }, [&]() { return mx; });
    const auto fr1 = al_or(
      framed,
      [&]() -> AlVal {
        return (al_equal(ins, sexp(int64_t{1}, int64_t{5}, int64_t{4})) &&
          al_equal(prev, sexp(int64_t{18}, int64_t{5})));
      }
    );
    return xa_be_x64_trap_scan(al_tail(xs), mx1, fr1, ins);
  }
}

/// Rewrite any collapsed `jcc`/`jmp "rt_prim_oob"` to target local stub label `stub-lbl`, tracking whether any matched.
// local
[[nodiscard]] AlVal xa_be_x64_trap_redir(auto xs, auto stub_lbl, auto hit, auto acc) {
  if (al_is_null(xs)) {
    return al_cons(al_reverse(acc), hit);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if (((op == int64_t{5}) || (op == int64_t{6})) &&
      al_equal(al_nth(int64_t{2}, ins), "rt_prim_oob")) {
      return xa_be_x64_trap_redir(
        al_tail(xs),
        stub_lbl,
        true,
        al_cons(al_list(op, al_nth(int64_t{1}, ins), stub_lbl), acc)
      );
    } else if (((op == int64_t{7}) || (op == int64_t{8})) &&
      al_equal(al_nth(int64_t{1}, ins), "rt_prim_oob")) {
      return xa_be_x64_trap_redir(al_tail(xs), stub_lbl, true, al_cons(al_list(op, stub_lbl), acc));
    } else {
      return xa_be_x64_trap_redir(al_tail(xs), stub_lbl, hit, al_cons(ins, acc));
    }
  }
}

/// Opt-in freestanding trap-call preservation (`keep-call-trap-p`, default `nil`): no-op on hosted builds so preassembled
/// templates stay byte-identical; when true, redirects any collapsed `jcc`/`jmp "rt_prim_oob"` through a local call stub.
[[nodiscard]] AlVal xa_be_x64_peep_keep_call_trap(auto ir, auto keep_call_trap_p) {
  if (al_is_null(keep_call_trap_p) || al_truthy(xa_be_x64_trap_call_only_p(ir))) {
    return ir;
  } else {
    const auto sc = xa_be_x64_trap_scan(ir, int64_t{10000}, nullptr, nullptr);
    const auto stub_lbl = al_fx_add(al_head(sc), int64_t{1});
    const auto framed = al_tail(sc);
    const auto rd = xa_be_x64_trap_redir(ir, stub_lbl, nullptr, nullptr);
    const auto stub = [&]() -> AlVal {
      if (al_truthy(framed)) {
        return al_list(
          al_list(int64_t{0}, stub_lbl),
          sexp(int64_t{9}, "rt_prim_oob"),
          sexp(int64_t{75})
        );
      } else {
        return al_list(
          al_list(int64_t{0}, stub_lbl),
          sexp(int64_t{18}, int64_t{5}),
          sexp(int64_t{1}, int64_t{5}, int64_t{4}),
          sexp(int64_t{9}, "rt_prim_oob"),
          sexp(int64_t{75})
        );
      }
    }();
    const auto out = al_if(al_truthy(al_tail(rd)), [&]() { return xa_append_fast(al_head(rd), stub); }, [&]() { return al_head(rd); });
    if (al_truthy(xa_be_x64_trap_call_only_p(out))) {
      return out;
    } else {
      throw std::runtime_error(al_str("xa-be-x64-peep-keep-call-trap: call rt_prim_oob missing trailing (75) trap tail"));
    }
  }
}


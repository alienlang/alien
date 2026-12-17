// [Alien pure view (cpp) | 77 fns, 0 structs | 0 effectful]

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
template <typename A, typename B> inline auto al_fx_add(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) + static_cast<uint64_t>(static_cast<int64_t>(b)));
  } else { return AlVal(a) + AlVal(b); }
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
template <typename C, typename I> inline auto al_nth(const C& c, const I& i) { return al_at(c, i); }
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
inline int64_t al_string_find(const std::string& s, const std::string& pat, int64_t start) {
  if (start < 0 || static_cast<std::size_t>(start) > s.size()) return -1;
  const auto pos = s.find(pat, static_cast<std::size_t>(start));
  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);
}
inline bool al_string_eq_at(const std::string& s, int64_t pos, const std::string& pat) {
  if (pos < 0 || static_cast<std::size_t>(pos) + pat.size() > s.size()) return false;
  return s.compare(static_cast<std::size_t>(pos), pat.size(), pat) == 0;
}

[[nodiscard]] AlVal xa_air_rt_refs_use_arena_p(auto refs);
[[nodiscard]] AlVal xa_air_rt_refs_use_clo_p(auto refs);
[[nodiscard]] AlVal xa_air_rt_ref_uses_par_p(auto nm);
[[nodiscard]] AlVal xa_air_rt_refs_use_par_p(auto refs);
[[nodiscard]] AlVal xa_air_rt_jit_drop_fpre(auto names, auto p, auto rev);
[[nodiscard]] AlVal xa_air_rt_raw_worklist_indexed_exp(auto wl, auto visited, auto alias_m, auto body_m, auto target, auto bclo_tbl, auto index);
[[nodiscard]] AlVal xa_air_rt_raw_live_data(auto data, auto visited, auto acc);
[[nodiscard]] AlVal xa_air_rt_index_forms_by_name(auto forms, auto m);
[[nodiscard]] AlVal xa_air_rt_names_to_forms(auto names, auto m, auto acc);

/// Accumulate upper capability bits (raws, pvec, map, pfold, pmapv, pmap, jit-sb, cli-gen) for symbol `nm`.
// local
[[nodiscard]] AlVal xa_air_rt_diet_ref_bits_hi(auto nm, auto bits) {
  const auto b8 = [&]() -> AlVal {
    if (al_truthy(xa_air_rt_diet_has_sub_p(nm, "raws")) ||
      al_truthy(xa_air_rt_diet_has_sub_p(nm, "f64_struct")) ||
      al_truthy(xa_air_rt_diet_has_sub_p(nm, "i64_struct"))) {
      return (bits | int64_t{256});
    } else {
      return bits;
    }
  }();
  const auto b9 = al_if(al_truthy(xa_air_rt_diet_has_sub_p(nm, "pvec")), [&]() { return (b8 | int64_t{512}); }, [&]() { return b8; });
  const auto b10 = [&]() -> AlVal {
    if (al_truthy(xa_air_rt_diet_has_sub_p(nm, "map")) ||
      al_truthy(xa_air_rt_diet_has_sub_p(nm, "hnode")) ||
      al_truthy(xa_air_rt_diet_has_sub_p(nm, "json"))) {
      return (b9 | int64_t{1024});
    } else {
      return b9;
    }
  }();
  const auto b11 = [&]() -> AlVal {
    if (al_string_eq_at(nm, int64_t{0}, "rt_b_pfold") ||
      al_string_eq_at(nm, int64_t{0}, "rt_clo_pfold") ||
      al_equal(nm, "rt_acr_pfold")) {
      return (b10 | int64_t{2048});
    } else {
      return b10;
    }
  }();
  const auto b12 = [&]() -> AlVal {
    if (al_string_eq_at(nm, int64_t{0}, "rt_b_pmap_vec") ||
      al_string_eq_at(nm, int64_t{0}, "rt_clo_pmap_vec") ||
      al_equal(nm, "rt_acr_pmap_vec")) {
      return (b11 | int64_t{4096});
    } else {
      return b11;
    }
  }();
  const auto b14 = [&]() -> AlVal {
    if (al_truthy(xa_air_rt_diet_has_sub_p(nm, "xa_jit_sandbox")) ||
      al_truthy(xa_air_rt_diet_has_sub_p(nm, "xa_jit_compile")) ||
      al_truthy(xa_air_rt_diet_has_sub_p(nm, "w2s_sb_common")) ||
      al_equal(nm, "rt_sandbox_worker_main") ||
      al_string_eq_at(nm, int64_t{0}, "rt_b_node_") ||
      al_string_eq_at(nm, int64_t{0}, "rt_clo_node_") ||
      al_string_eq_at(nm, int64_t{0}, "rt_acr_node_") ||
      al_string_eq_at(nm, int64_t{0}, "rt_b_recv") ||
      al_string_eq_at(nm, int64_t{0}, "rt_clo_recv") ||
      al_string_eq_at(nm, int64_t{0}, "rt_acr_recv") ||
      al_equal(nm, "rt_w2p_dec_val") ||
      al_equal(nm, "rt_wire_decode")) {
      return (b12 | int64_t{16384});
    } else {
      return b12;
    }
  }();
  if (al_equal(nm, "rt_cli_validate_flags")) {
    return (b14 | int64_t{32768});
  } else {
    return b14;
  }
}

/// Scan runtime symbol list `refs` into the closed-world diet capability bitmask `bits`.
// local
[[nodiscard]] AlVal xa_air_rt_diet_scan_bits(auto refs, auto bits) {
  if (al_is_null(refs)) {
    return bits;
  } else {
    const auto nm = al_head(refs);
    return xa_air_rt_diet_scan_bits(
      al_tail(refs),
      al_if(al_is_str(nm), [&]() { return xa_air_rt_diet_ref_bits_hi(nm, xa_air_rt_diet_ref_bits_lo(nm, bits)); }, [&]() { return bits; })
    );
  }
}

/// Allowlist of user runtime calls proven not to allocate compound values or need generic formatting/symbol interning.
// local
[[nodiscard]] AlVal xa_air_rt_cli_min_u_ref_ok_p(auto nm) {
  return al_or(
    (!al_is_str(nm)),
    [&]() -> AlVal {
      return xa_set_has(
        nm,
        " rt_b_print_str rt_b_print_err_str rt_b_error_str rt_b_write_stdout rt_b_null rt_b_not rt_b_eq rt_div_zero rt_prim_oob rt_sb_stack_err rt_err_type rt_err_i64_val rt_err_not_num rt_err_pair rt_err_arity rt_err_notfn rt_b_fx_add rt_b_fx_sub rt_b_fx_mul rt_b_fx_div rt_b_fx_mod rt_b_fx_lt rt_b_fx_gt rt_b_fx_le rt_b_fx_ge rt_b_fx_eq rt_b_fxand rt_b_fxor rt_b_fxxor rt_b_fxshl rt_b_fxshr rt_b_string_length rt_b_char_code_at rt_b_string_eq_at rt_b_str_eq rt_b_string_find rt_write_all rt_write_cstr "
      );
    }
  );
}

/// True when every symbol in `u-refs` belongs to the minimal custom-CLI allowlist.
// local
[[nodiscard]] AlVal xa_air_rt_cli_min_u_refs_ok_p(auto refs) {
  if (al_is_null(refs)) {
    return true;
  } else if (al_truthy(xa_air_rt_cli_min_u_ref_ok_p(al_head(refs)))) {
    return xa_air_rt_cli_min_u_refs_ok_p(al_tail(refs));
  } else {
    return nullptr;
  }
}

/// Append closed-world subtype and pool-kind aliases whose capability bit is clear in `bits` onto `acc`.
// local
[[nodiscard]] AlVal xa_air_rt_append_sub_elf_alts(auto bits, auto acc) {
  const auto a0 = al_if(((bits & int64_t{4}) == int64_t{0}), [&]() { return al_cons(al_cons("rt_b_f64_vec_set", "rt_lib_free_perm_slabs"), al_cons(al_cons("rt_b_f64_vec_ref", "rt_lib_free_perm_slabs"), al_cons(al_cons("rt_b_f64_vec_len", "rt_lib_free_perm_slabs"), acc))); }, [&]() { return acc; });
  const auto a1 = al_if(((bits & int64_t{8}) == int64_t{0}), [&]() { return al_cons(al_cons("rt_b_f32_vec_set", "rt_lib_release_msgs"), al_cons(al_cons("rt_b_f32_vec_ref", "rt_lib_release_msgs"), al_cons(al_cons("rt_b_f32_vec_len", "rt_lib_release_msgs"), a0))); }, [&]() { return a0; });
  const auto a2 = al_if(((bits & int64_t{16}) == int64_t{0}), [&]() { return al_cons(al_cons("rt_b_i64_vec_set", "rt_lib_free_orphans_raw"), al_cons(al_cons("rt_b_i64_vec_ref", "rt_lib_free_orphans_raw"), al_cons(al_cons("rt_b_i64_vec_len", "rt_lib_free_orphans_raw"), a1))); }, [&]() { return a1; });
  const auto a3 = al_if(((bits & int64_t{32}) == int64_t{0}), [&]() { return al_cons(al_cons("rt_b_i32_vec_set", "rt_lib_wake_actors"), al_cons(al_cons("rt_b_i32_vec_ref", "rt_lib_wake_actors"), al_cons(al_cons("rt_b_i32_vec_len", "rt_lib_wake_actors"), a2))); }, [&]() { return a2; });
  const auto a4 = al_if(((bits & int64_t{64}) == int64_t{0}), [&]() { return al_cons(al_cons("rt_b_u8_vec_set", "rt_lib_evict_handshakes"), al_cons(al_cons("rt_b_u8_vec_ref", "rt_lib_evict_handshakes"), al_cons(al_cons("rt_b_u8_vec_len", "rt_lib_evict_handshakes"), a3))); }, [&]() { return a3; });
  const auto a5 = al_if(((bits & int64_t{128}) == int64_t{0}), [&]() { return al_cons(al_cons("rt_b_slice_ref", "rt_lib_reap_all"), al_cons(al_cons("rt_b_slice_to_string", "rt_lib_reap_all"), al_cons(al_cons("rt_b_slice_to_symbol", "rt_lib_reap_all"), a4))); }, [&]() { return a4; });
  const auto a6 = al_if(((bits & int64_t{256}) == int64_t{0}), [&]() { return al_cons(al_cons("rt_w1d_raws_at", "rt_lib_stop_pool"), al_cons(al_cons("rt_w1d_eq_cross_struct", "rt_lib_stop_pool"), a5)); }, [&]() { return a5; });
  const auto a7 = al_if(((bits & int64_t{512}) == int64_t{0}), [&]() { return al_cons(al_cons("rt_b_pvec_get", "rt_lib_thr_key_set"), al_cons(al_cons("rt_b_pvec_set", "rt_lib_thr_key_set"), al_cons(al_cons("rt_b_pvec_len", "rt_lib_thr_key_set"), a6))); }, [&]() { return a6; });
  const auto a8 = al_if(((bits & int64_t{1024}) == int64_t{0}), [&]() { return al_cons(al_cons("rt_w1d_map_put_unchecked", "rt_lib_thr_key_clear"), al_cons(al_cons("rt_w1d_hnode_eq", "rt_lib_thr_key_clear"), al_cons(al_cons("rt_w1d_hash_hnode", "rt_lib_thr_key_clear"), a7))); }, [&]() { return a7; });
  const auto a9 = al_if(((bits & int64_t{2048}) == int64_t{0}), [&]() { return al_cons(al_cons("rt_w2p_pfold_chunk_entry", "rt_lib_attach_tc"), a8); }, [&]() { return a8; });
  if ((bits & int64_t{4096}) == int64_t{0}) {
    return al_cons(al_cons("rt_w2p_pmap_chunk_entry", "rt_lib_thread_detach"), a9);
  } else {
    return a9;
  }
}

/// True when any symbol in `refs` invokes `xa-try` (`rt_b_xa_try` / `rt_clo_xa_try`).
[[nodiscard]] AlVal xa_air_rt_refs_use_try_p(auto refs) {
  if (al_is_null(refs)) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto nm = al_head(refs);
    return (al_is_str(nm) && (al_equal(nm, "rt_b_xa_try") || al_equal(nm, "rt_clo_xa_try")));
  }())) {
    return true;
  } else {
    return xa_air_rt_refs_use_try_p(al_tail(refs));
  }
}

/// True when any symbol in `refs` interns or decodes symbols beyond static `t`.
[[nodiscard]] AlVal xa_air_rt_refs_use_sym_p(auto refs) {
  if (al_is_null(refs)) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto nm = al_head(refs);
    return al_and(
      al_is_str(nm),
      [&]() -> AlVal {
        return al_and(
          (al_len(nm) >= int64_t{8}),
          [&]() -> AlVal {
            return al_and(
              al_string_eq_at(nm, int64_t{0}, "rt_"),
              [&]() -> AlVal {
                return xa_set_has(
                  nm,
                  " rt_intern_buf rt_intern_buf_ptr rt_b_string_to_symbol rt_clo_string_to_symbol rt_b_sym rt_clo_sym rt_b_slice_to_symbol rt_clo_slice_to_symbol rt_str_range_to_sym rt_b_parse_lisp rt_clo_parse_lisp rt_parse_lisp rt_b_format_program rt_clo_format_program rt_cli_aln_file_arg rt_cli_aln_manifest "
                );
              }
            );
          }
        );
      }
    );
  }())) {
    return true;
  } else {
    return xa_air_rt_refs_use_sym_p(al_tail(refs));
  }
}

/// True when any symbol in `refs` interns symbols on user hot paths or runtime helpers after init.
// local
[[nodiscard]] AlVal xa_air_rt_refs_use_hot_sym_p(auto refs) {
  if (al_is_null(refs)) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto nm = al_head(refs);
    return al_and(
      al_is_str(nm),
      [&]() -> AlVal {
        return al_and(
          (al_len(nm) >= int64_t{8}),
          [&]() -> AlVal {
            return al_and(
              al_string_eq_at(nm, int64_t{0}, "rt_"),
              [&]() -> AlVal {
                return xa_set_has(
                  nm,
                  " rt_b_string_to_symbol rt_clo_string_to_symbol rt_b_sym rt_clo_sym rt_b_slice_to_symbol rt_clo_slice_to_symbol rt_str_range_to_sym rt_b_parse_lisp rt_clo_parse_lisp rt_parse_lisp rt_b_format_program rt_clo_format_program rt_cli_aln_file_arg rt_cli_aln_manifest "
                );
              }
            );
          }
        );
      }
    );
  }())) {
    return true;
  } else {
    return xa_air_rt_refs_use_hot_sym_p(al_tail(refs));
  }
}

/// True when any symbol in `refs` can create an `ext-bytes` or `mut-bytes` handle (including host-registered `--lib` views).
// local
[[nodiscard]] AlVal xa_air_rt_refs_use_eb_p(auto refs) {
  if (al_is_null(refs)) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto nm = al_head(refs);
    return (al_is_str(nm) &&
      (al_equal(nm, "rt_ext_bytes_from_str") ||
        al_equal(nm, "rt_clo_ext_bytes_from_str") ||
        al_equal(nm, "rt_ffi_ext_bytes_wrap") ||
        al_equal(nm, "rt_clo_ffi_ext_bytes_wrap") ||
        al_equal(nm, "rt_ffi_cmutbytes_to_val") ||
        al_equal(nm, "rt_ffi_cbytes_view_to_val") ||
        al_equal(nm, "rt_b_ext_bytes_from_str") ||
        al_equal(nm, "rt_lib_ext_bytes_register")));
  }())) {
    return true;
  } else {
    return xa_air_rt_refs_use_eb_p(al_tail(refs));
  }
}

/// Conservative predicate: true when runtime symbol `nm` can produce a tag-6 BigInt value.
// local
[[nodiscard]] AlVal xa_air_rt_ref_uses_big_p(auto nm) {
  return al_and(
    al_is_str(nm),
    [&]() -> AlVal {
      return al_or(
        xa_air_rt_diet_has_sub_p(nm, "big"),
        [&]() -> AlVal {
          return al_or(
            xa_air_rt_diet_has_sub_p(nm, "i64_to_val"),
            [&]() -> AlVal {
              return al_or(
                xa_air_rt_diet_has_sub_p(nm, "u64_to_val"),
                [&]() -> AlVal {
                  return al_or(
                    xa_air_rt_diet_has_sub_p(nm, "u64"),
                    [&]() -> AlVal {
                      return al_or(
                        xa_air_rt_diet_has_sub_p(nm, "i64_at"),
                        [&]() -> AlVal {
                          return al_or(
                            xa_air_rt_diet_has_sub_p(nm, "cstr_to_num"),
                            [&]() -> AlVal {
                              return al_or(
                                xa_air_rt_diet_has_sub_p(nm, "string_to_number"),
                                [&]() -> AlVal {
                                  return al_or(
                                    xa_air_rt_diet_has_sub_p(nm, "parse_lisp"),
                                    [&]() -> AlVal {
                                      return al_or(
                                        xa_air_rt_diet_has_sub_p(nm, "f64_to_int"),
                                        [&]() -> AlVal {
                                          return al_or(
                                            xa_air_rt_diet_has_sub_p(nm, "f64_to_bits"),
                                            [&]() -> AlVal {
                                              return al_or(
                                                xa_air_rt_diet_has_sub_p(nm, "read_i64"),
                                                [&]() -> AlVal {
                                                  return al_or(
                                                    xa_air_rt_diet_has_sub_p(nm, "ptr_add"),
                                                    [&]() -> AlVal {
                                                      return al_or(
                                                        xa_air_rt_diet_has_sub_p(nm, "alloc_buf"),
                                                        [&]() -> AlVal {
                                                          return al_or(
                                                            xa_air_rt_diet_has_sub_p(nm, "secret_alloc"),
                                                            [&]() -> AlVal {
                                                              return al_or(
                                                                xa_air_rt_diet_has_sub_p(nm, "sys_time"),
                                                                [&]() -> AlVal {
                                                                  return al_or(
                                                                    xa_air_rt_diet_has_sub_p(nm, "sys_wall"),
                                                                    [&]() -> AlVal {
                                                                      return al_or(
                                                                        xa_air_rt_diet_has_sub_p(nm, "sys_stat"),
                                                                        [&]() -> AlVal {
                                                                          return al_or(
                                                                            xa_air_rt_diet_has_sub_p(nm, "sys_lstat"),
                                                                            [&]() -> AlVal {
                                                                              return al_or(
                                                                                xa_air_rt_diet_has_sub_p(nm, "fd_size"),
                                                                                [&]() -> AlVal {
                                                                                  return al_or(
                                                                                    xa_air_rt_diet_has_sub_p(nm, "fd_mmap"),
                                                                                    [&]() -> AlVal {
                                                                                      return al_or(
                                                                                        xa_air_rt_diet_has_sub_p(nm, "fd_write"),
                                                                                        [&]() -> AlVal {
                                                                                          return al_or(
                                                                                            xa_air_rt_diet_has_sub_p(nm, "uring"),
                                                                                            [&]() -> AlVal {
                                                                                              return al_or(
                                                                                                xa_air_rt_diet_has_sub_p(nm, "proc_spawn"),
                                                                                                [&]() -> AlVal {
                                                                                                  return al_or(
                                                                                                    xa_air_rt_diet_has_sub_p(nm, "shm_ring"),
                                                                                                    [&]() -> AlVal {
                                                                                                      return al_or(
                                                                                                        xa_air_rt_diet_has_sub_p(nm, "xxh64"),
                                                                                                        [&]() -> AlVal {
                                                                                                          return al_or(
                                                                                                            xa_air_rt_diet_has_sub_p(nm, "i128"),
                                                                                                            [&]() -> AlVal {
                                                                                                              return xa_set_has(
                                                                                                                nm,
                                                                                                                " rt_add2 rt_sub2 rt_mul2 rt_div2 rt_mod2 rt_neg rt_add2_fold rt_sub2_fold rt_mul2_fold rt_variadic_add rt_variadic_mul rt_b_add rt_b_sub rt_b_mul rt_b_int rt_clo_add rt_clo_sub rt_clo_mul rt_clo_div rt_clo_mod rt_clo_int rt_b_i32_vec_dot rt_clo_i32_vec_dot rt_b_i32_vec_sum rt_clo_i32_vec_sum rt_vref_i64s rt_b_pfold rt_clo_pfold "
                                                                                                              );
                                                                                                            }
                                                                                                          );
                                                                                                        }
                                                                                                      );
                                                                                                    }
                                                                                                  );
                                                                                                }
                                                                                              );
                                                                                            }
                                                                                          );
                                                                                        }
                                                                                      );
                                                                                    }
                                                                                  );
                                                                                }
                                                                              );
                                                                            }
                                                                          );
                                                                        }
                                                                      );
                                                                    }
                                                                  );
                                                                }
                                                              );
                                                            }
                                                          );
                                                        }
                                                      );
                                                    }
                                                  );
                                                }
                                              );
                                            }
                                          );
                                        }
                                      );
                                    }
                                  );
                                }
                              );
                            }
                          );
                        }
                      );
                    }
                  );
                }
              );
            }
          );
        }
      );
    }
  );
}

/// True when any symbol in `refs` can construct a tag-6 BigInt value.
// local
[[nodiscard]] AlVal xa_air_rt_refs_use_big_p(auto refs) {
  if (al_is_null(refs)) {
    return nullptr;
  } else if (al_truthy(xa_air_rt_ref_uses_big_p(al_head(refs)))) {
    return true;
  } else {
    return xa_air_rt_refs_use_big_p(al_tail(refs));
  }
}

/// True when every compile-time BigInt literal in `bigord` has fewer than `lim` decimal digits.
// local
[[nodiscard]] AlVal xa_air_rt_bigs_all_small_p(auto bigord, auto lim) {
  if (al_is_null(bigord)) {
    return true;
  } else if (al_len(al_tail(al_head(bigord))) >= lim) {
    return nullptr;
  } else {
    return xa_air_rt_bigs_all_small_p(al_tail(bigord), lim);
  }
}

/// True when any string symbol in `refs` appears in space-delimited `set`.
// local
[[nodiscard]] AlVal xa_air_rt_refs_in_p(auto refs, auto set) {
  if (al_is_null(refs)) {
    return nullptr;
  } else if (al_is_str(al_head(refs)) && al_truthy(xa_set_has(al_head(refs), set))) {
    return true;
  } else {
    return xa_air_rt_refs_in_p(al_tail(refs), set);
  }
}

/// True when compiler-module type code `rt` may hold an arbitrary-precision BigInt (not strictly scalar/SIMD).
// local
[[nodiscard]] AlVal xa_air_rt_rt_may_big_p(auto rt) {
  if (al_is_null(rt) || al_equal(rt, int64_t{0})) {
    return true;
  } else if (al_equal(rt, int64_t{1}) ||
    (!al_is_str(rt)) ||
    al_truthy(xa_set_has(rt, " f64 str sym bool nil u8-vec i32-vec i64-vec f32-vec f64-vec "))) {
    return nullptr;
  } else {
    return al_or(
      xa_air_rt_diet_has_sub_p(rt, "int"),
      [&]() -> AlVal {
        return al_or(
          xa_air_rt_diet_has_sub_p(rt, "num"),
          [&]() -> AlVal {
            return al_or(
              xa_air_rt_diet_has_sub_p(rt, "i64b"),
              [&]() -> AlVal {
                return al_or(
                  xa_air_rt_diet_has_sub_p(rt, "any"),
                  [&]() -> AlVal {
                    return al_or(
                      xa_air_rt_diet_has_sub_p(rt, "list"),
                      [&]() -> AlVal {
                        return al_or(
                          xa_air_rt_diet_has_sub_p(rt, "pair"),
                          [&]() -> AlVal {
                            return al_or(
                              xa_air_rt_diet_has_sub_p(rt, "map"),
                              [&]() -> AlVal {
                                return al_or(
                                  xa_air_rt_diet_has_sub_p(rt, "struct:"),
                                  [&]() -> AlVal {
                                    return al_or(
                                      xa_air_rt_diet_has_sub_p(rt, "adt:"),
                                      [&]() -> AlVal {
                                        return al_or(
                                          xa_air_rt_diet_has_sub_p(rt, "pvec"),
                                          [&]() -> AlVal {
                                            return xa_air_rt_diet_has_sub_p(rt, "rec:");
                                          }
                                        );
                                      }
                                    );
                                  }
                                );
                              }
                            );
                          }
                        );
                      }
                    );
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

/// Push every `(var init)` binding init expression from `bs` onto `stk` for `xa-air-rt-trivial-work-p`.
// local
[[nodiscard]] AlVal xa_air_rt_push_let_inits(auto bs, auto stk) {
  if (al_is_null(bs)) {
    return stk;
  } else {
    const auto b = al_head(bs);
    return xa_air_rt_push_let_inits(
      al_tail(bs),
      al_if((al_is_pair(b) && al_is_pair(al_tail(b))), [&]() { return al_cons(al_head(al_tail(b)), stk); }, [&]() { return stk; })
    );
  }
}

/// True when every S-expression in `stk` is a pure constructor/accessor/predicate that cannot synthesize a BigInt.
// local
[[nodiscard]] AlVal xa_air_rt_trivial_work_p(auto stk) {
  if (al_is_null(stk)) {
    return true;
  } else {
    const auto e = al_head(stk);
    if (al_is_null(e) || al_is_sym(e) || al_is_int(e) || al_is_str(e)) {
      return xa_air_rt_trivial_work_p(al_tail(stk));
    } else if (al_is_pair(e) && al_is_sym(al_head(e))) {
      const auto s0 = al_str(al_head(e));
      const auto s = al_if(((al_len(s0) >= int64_t{7}) && al_equal(al_sub(s0, int64_t{0}, int64_t{7}), "__xa_b_")), [&]() { return al_sub(s0, int64_t{7}, al_len(s0)); }, [&]() { return s0; });
      if (al_equal(s, "quote")) {
        return xa_air_rt_trivial_work_p(al_tail(stk));
      } else if ((al_equal(s, "let") || al_equal(s, "let*")) && al_is_pair(al_tail(e))) {
        return xa_air_rt_trivial_work_p(
          xa_air_rt_push_let_inits(
            al_head(al_tail(e)),
            xa_append_fast(al_tail(al_tail(e)), al_tail(stk))
          )
        );
      } else if (al_truthy(xa_set_has(
        s,
        " vec vec-ref vec-set vec-len vecp eq fx= fx>= fx< fx<= fx> and or not if progn error null pairp __xa_vec_lit __xa_plain_vec_p __xa_raw_f64_struct_p __xa_raw_i64_struct_p __xa_raw_f64_struct __xa_raw_i64_struct __xa_raw_f64_ref __xa_raw_i64_ref "
      ))) {
        return xa_air_rt_trivial_work_p(xa_append_fast(al_tail(e), al_tail(stk)));
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// True when any exported function in `cmod` has a BigInt-capable return type and a non-trivial body.
// local
[[nodiscard]] AlVal xa_air_rt_exports_compute_big_loop(auto names, auto cmod, auto funs, auto ftypes) {
  if (al_is_null(names)) {
    return nullptr;
  } else {
    const auto nm = al_head(names);
    if ((!(al_truthy(xa_air_m4b_export_p(cmod, nm)))) ||
      al_truthy(xa_set_has(nm, " vec-get-or pvec-get-or map-get-or get-or list-head-or "))) {
      return xa_air_rt_exports_compute_big_loop(al_tail(names), cmod, funs, ftypes);
    } else {
      const auto rec = xa_sb_get_val(nm, funs);
      const auto thit = xa_sb_get(nm, ftypes);
      const auto rt = al_if((al_is_pair(thit) && al_is_pair(al_tail(thit))), [&]() { return al_tail(al_tail(thit)); }, [&]() { return int64_t{0}; });
      if (al_truthy(xa_air_rt_rt_may_big_p(rt)) &&
        (!(al_truthy(xa_air_rt_trivial_work_p(al_if(al_is_pair(rec), [&]() { return al_nth(int64_t{3}, rec); }, [&]() { return nullptr; })))))) {
        return true;
      } else {
        return xa_air_rt_exports_compute_big_loop(al_tail(names), cmod, funs, ftypes);
      }
    }
  }
}

/// Append sub-quadratic BigInt s2n/fmt dead-shaking aliases onto `acc` when unreachable by module literals, refs, or exports.
// local
[[nodiscard]] AlVal xa_air_rt_append_dc_alts(auto par_p, auto cmod, auto r1, auto r2, auto req_no_quos, auto lib_p, auto acc) {
  if (al_truthy(par_p) ||
    al_is_null(cmod) ||
    (al_truthy(req_no_quos) && (!al_is_null(xa_cmod_xcmquos(cmod))))) {
    return acc;
  } else {
    const auto bigs = xa_cmod_xcmbigord(cmod);
    const auto s2n_set = " rt_b_string_to_number rt_clo_string_to_number rt_b_int rt_clo_int rt_b_parse_lisp rt_clo_parse_lisp rt_b_try_parse_lisp rt_clo_try_parse_lisp ";
    const auto fmt_set = " rt_b_number_to_string rt_clo_number_to_string rt_b_str rt_clo_str rt_b_format_sexp rt_clo_format_sexp rt_b_format_program rt_clo_format_program rt_b_print rt_clo_print rt_b_print_err rt_clo_print_err ";
    const auto a1 = [&]() -> AlVal {
      if (al_truthy(xa_air_rt_bigs_all_small_p(bigs, int64_t{4000})) &&
        (!(al_truthy(xa_air_rt_refs_in_p(r1, s2n_set)))) &&
        (!(al_truthy(xa_air_rt_refs_in_p(r2, s2n_set))))) {
        return al_cons(al_cons("rt_w1n_s2n_dc", "rt_w1n_s2n_big_loop"), acc);
      } else {
        return acc;
      }
    }();
    const auto tt = xa_cmod_typtbl(cmod);
    const auto ft = al_if(al_is_pair(tt), [&]() { return al_head(tt); }, [&]() { return nullptr; });
    const auto no_exp = al_or(
      lib_p,
      [&]() -> AlVal {
        return ((!al_is_null(ft)) &&
          (!(al_truthy(xa_air_rt_exports_compute_big_loop(
            xa_cmod_xcmfunord(cmod),
            cmod,
            xa_cmod_xcmfuns(cmod),
            ft
          )))));
      }
    );
    if (al_truthy(no_exp) &&
      al_truthy(xa_air_rt_bigs_all_small_p(bigs, int64_t{2300})) &&
      (!(al_truthy(xa_air_rt_refs_in_p(r1, fmt_set)))) &&
      (!(al_truthy(xa_air_rt_refs_in_p(r2, fmt_set))))) {
      return al_cons(al_cons("rt_w1n_fmt_big_dc", "rt_w1n_fmt_big_quad"), a1);
    } else {
      return a1;
    }
  }
}

/// Append closed-world generic-CLI zero-arity and scalar-result aliases onto `acc`.
// local
[[nodiscard]] AlVal xa_air_rt_append_cli_zero_alts(auto u_all, auto cmod, auto cli_main_p, auto all_zero_p, auto has_repl_p, auto scalar_p, auto cli_args_p, auto ubits, auto acc) {
  const auto a0 = al_if((al_truthy(cli_main_p) || al_truthy(has_repl_p)), [&]() { return acc; }, [&]() { return al_cons(al_cons("rt_cli_run_repl", "rt_err_arity"), acc); });
  const auto a1 = [&]() -> AlVal {
    if (al_truthy(cli_main_p) || (!al_truthy(all_zero_p))) {
      return a0;
    } else {
      const auto b0 = al_cons(al_cons("rt_cli_file_arg", "rt_err_arity"), al_cons(al_cons("rt_cli_aln_file_arg", "rt_err_arity"), al_cons(al_cons("rt_cli_aln_manifest", "rt_err_arity"), a0)));
      const auto parse_off = (!(al_truthy(xa_air_rt_in_list_p("rt_b_parse_lisp", u_all))));
      const auto cons_off = al_and(
        scalar_p,
        [&]() -> AlVal {
          return ((!al_truthy(cli_args_p)) && (!(al_truthy(xa_air_rt_in_list_p("rt_b_cons", u_all)))));
        }
      );
      const auto cstr_noop = al_and(
        cons_off,
        [&]() -> AlVal {
          return ((!(al_truthy(xa_air_rt_in_list_p("rt_b_sys_argv", u_all)))) &&
            (!(al_truthy(xa_air_rt_in_list_p("rt_w1s_str_from_cstr", u_all)))));
        }
      );
      const auto b1 = al_if(al_truthy(parse_off), [&]() { return al_cons(al_cons("rt_b_parse_lisp", (al_truthy(cstr_noop) ? "rt_cli_parse_zero_args_cstr" : "rt_cli_parse_zero_args")), al_cons(al_cons("rt_cli_args_list", "rt_cli_noop_id"), b0)); }, [&]() { return b0; });
      const auto cstr_off = ((!(al_truthy(xa_air_rt_in_list_p("rt_cstr_to_num", u_all)))) &&
        (al_is_null(cmod) || al_is_null(xa_cmod_xcmbigord(cmod))));
      const auto b2 = al_if(al_truthy(cstr_off), [&]() { return al_cons(al_cons("rt_cstr_to_num", "rt_err_arity"), b1); }, [&]() { return b1; });
      const auto s2n_off = al_and(
        cstr_off,
        [&]() -> AlVal {
          return al_and(
            parse_off,
            [&]() -> AlVal {
              return (((ubits & int64_t{1}) == int64_t{0}) &&
                (!(al_truthy(xa_air_rt_in_list_p("rt_b_string_to_number", u_all)))) &&
                (!(al_truthy(xa_air_rt_in_list_p("rt_b_int", u_all)))));
            }
          );
        }
      );
      const auto b2b = al_if(al_truthy(s2n_off), [&]() { return al_cons(al_cons("rt_b_string_to_number", "rt_err_arity"), b2); }, [&]() { return b2; });
      const auto b3 = al_if(al_truthy(cons_off), [&]() { return al_cons(al_cons("rt_b_cons", "rt_err_arity"), b2b); }, [&]() { return b2b; });
      const auto b4 = al_if(al_truthy(cstr_noop), [&]() { return al_cons(al_cons("rt_w1s_str_from_cstr", "rt_cli_noop_id"), b3); }, [&]() { return b3; });
      const auto b5 = al_if((al_truthy(scalar_p) && (!(al_truthy(xa_air_rt_in_list_p("rt_b_reverse", u_all))))), [&]() { return al_cons(al_cons("rt_b_reverse", "rt_cli_noop_id"), b4); }, [&]() { return b4; });
      const auto b6 = al_if((al_truthy(scalar_p) && (!(al_truthy(xa_air_rt_in_list_p("rt_b_car", u_all))))), [&]() { return al_cons(al_cons("rt_b_car", "rt_err_arity"), b5); }, [&]() { return b5; });
      if (al_truthy(scalar_p) && (!(al_truthy(xa_air_rt_in_list_p("rt_b_cdr", u_all))))) {
        return al_cons(al_cons("rt_b_cdr", "rt_err_arity"), b6);
      } else {
        return b6;
      }
    }
  }();
  if ((!al_truthy(cli_main_p)) && al_truthy(all_zero_p) && al_truthy(scalar_p)) {
    return al_cons(al_cons("rt_cli_emit_result", "rt_cli_emit_result_scalar"), a1);
  } else if ((!al_truthy(cli_main_p)) && al_truthy(xa_air_m4b_exports_no_ret_pair_p(cmod))) {
    return al_cons(al_cons("rt_cli_emit_result", "rt_cli_emit_result_nopair"), a1);
  } else {
    return a1;
  }
}

/// Build the compact standalone ELF alias list with full module/export/profile context (`u-all` = user+bclo+init refs).
[[nodiscard]] AlVal xa_air_rt_compact_elf_alts_ext(auto u_refs, auto u_all, auto extra_roots, auto daemon_p, auto cmod, auto cli_main_p, auto all_zero_p, auto has_repl_p) {
  const auto u_both = xa_append_fast(u_refs, u_all);
  const auto par_p = al_or(
    xa_air_rt_refs_use_par_p(u_both),
    [&]() -> AlVal {
      return xa_air_rt_refs_use_par_p(extra_roots);
    }
  );
  const auto try_p = al_or(par_p, [&]() -> AlVal { return xa_air_rt_refs_use_try_p(u_both); });
  const auto clo_p = al_or(
    par_p,
    [&]() -> AlVal {
      return al_or(try_p, [&]() -> AlVal { return xa_air_rt_refs_use_clo_p(u_both); });
    }
  );
  const auto arena_p = al_or(
    par_p,
    [&]() -> AlVal {
      return al_or(
        xa_air_rt_refs_use_arena_p(u_both),
        [&]() -> AlVal {
          return xa_air_rt_refs_use_arena_p(extra_roots);
        }
      );
    }
  );
  const auto cli_args_p = al_or(
    xa_air_rt_in_list_p("rt_b_cli_args", u_both),
    [&]() -> AlVal {
      return xa_air_rt_in_list_p("rt_clo_cli_args", u_both);
    }
  );
  const auto all_zero_eff = al_and(
    all_zero_p,
    [&]() -> AlVal {
      return (!(al_truthy(xa_air_rt_in_list_p("rt_w2s_jit_cli_exec", extra_roots))));
    }
  );
  const auto a0 = al_cons(al_cons("rt_w1n_fmt_u64_long", "rt_w1n_fmt_u64_long_diet"), [&]() -> AlVal {
    if (al_truthy(xa_air_rt_in_list_p("rt_ffi_alloc_buf", u_both)) ||
      al_truthy(xa_air_rt_in_list_p("rt_clo_ffi_alloc_buf", u_both)) ||
      al_truthy(xa_air_rt_in_list_p("rt_ffi_alloc_buf", extra_roots))) {
      return xa_air_rt_standalone_jit_alts();
    } else {
      return al_cons(al_cons("rt_ffi_slab_shutdown", "rt_lib_stop_threads_nopar"), al_cons(al_cons("rt_ffi_slab_free", "rt_ffi_slab_free_none"), xa_air_rt_standalone_jit_alts()));
    }
  }());
  const auto a1 = [&]() -> AlVal {
    if (al_truthy(par_p)) {
      return a0;
    } else {
      return xa_append_fast(
        sexp(
          al_cons("rt_sb_unlock_locks", "rt_sb_unlock_locks_nopar"),
          al_cons("rt_w1s_acr_arena_unspill", "rt_lib_stop_threads_nopar"),
          al_cons("rt_w2p_poa_drop", "rt_lib_stop_threads_nopar"),
          al_cons("rt_w2p_sbin_drop", "rt_w1s_los_drop"),
          al_cons("rt_w2p_sbin_release_all_tc", "rt_w1s_los_release_all_tc"),
          al_cons("rt_w1s_gc_scan_major_loop_sbin", "rt_w1s_gc_scan_major_loop_sbin_diet")
        ),
        a0
      );
    }
  }();
  const auto a2 = [&]() -> AlVal {
    if (al_truthy(par_p) ||
      al_truthy(xa_air_rt_refs_use_apply_p(u_both)) ||
      al_truthy(xa_air_rt_refs_use_apply_p(extra_roots))) {
      return a1;
    } else if ((!al_truthy(cli_main_p)) && al_truthy(all_zero_p)) {
      return al_cons(al_cons("rt_apply_list", "rt_apply_list_zero"), a1);
    } else {
      return al_cons(al_cons("rt_apply_list", "rt_apply_list_plain"), a1);
    }
  }();
  const auto a3 = [&]() -> AlVal {
    if (al_truthy(daemon_p)) {
      return a2;
    } else {
      return xa_append_fast(
        sexp(
          al_cons("rt_cli_run_comp_daemon", "rt_cli_no_comp_daemon"),
          al_cons("rt_w1s_helper_spawn", "rt_lib_stop_threads_nopar"),
          al_cons("rt_w1s_compile_run_p", "rt_lib_stop_threads_nopar"),
          al_cons("rt_w1s_helper_reap", "rt_pal_futex_table_destroy"),
          al_cons("rt_w1s_prefault_nursery", "rt_freeze_noop"),
          al_cons("rt_w1s_prefault_init", "rt_aot_jit_unwind"),
          al_cons("rt_w1s_nursery_grow_pf", "rt_aot_jit_unwind"),
          al_cons("rt_w1s_exit_detach", "rt_freeze_noop")
        ),
        a2
      );
    }
  }();
  const auto a3b = al_if(((!al_is_null(cmod)) && al_is_null(xa_cmod_xcmprof(cmod))), [&]() { return al_cons(al_cons("rt_print_profile", "rt_print_profile_empty"), a3); }, [&]() { return a3; });
  const auto a3c = al_if(al_truthy(clo_p), [&]() { return a3b; }, [&]() { return al_cons(al_cons("rt_err_arity_clo", "rt_err_arity"), a3b); });
  const auto a3c1 = [&]() -> AlVal {
    if (al_truthy(xa_air_rt_in_list_p("rt_err_i64_val", u_both)) ||
      al_truthy(xa_air_rt_in_list_p("rt_err_i64_val", extra_roots))) {
      return a3c;
    } else {
      return al_cons(al_cons("rt_err_i64_msg", "rt_err_type"), a3c);
    }
  }();
  const auto a3c2 = al_if(al_truthy(arena_p), [&]() { return a3c1; }, [&]() { return xa_append_fast(xa_air_rt_no_arena_elf_alts(), a3c1); });
  const auto a3d = al_if(al_truthy(try_p), [&]() { return a3c2; }, [&]() { return al_cons(al_cons("rt_fatal_str", "rt_fatal_str_plain"), a3c2); });
  const auto ubits = xa_air_rt_diet_scan_bits(u_both, int64_t{0});
  const auto no_consts = ((!al_is_null(cmod)) &&
    al_is_null(xa_cmod_xcmsymord(cmod)) &&
    al_is_null(xa_cmod_xcmbigord(cmod)) &&
    al_is_null(xa_cmod_xcmquos(cmod)));
  const auto no_qs = (al_is_null(cmod) || al_is_null(xa_qs_static_quos(xa_cmod_xcmquos(cmod), nullptr)));
  const auto scalar_p = al_and(
    (!al_truthy(par_p)),
    [&]() -> AlVal {
      return al_and(
        (!al_truthy(try_p)),
        [&]() -> AlVal {
          return al_and(
            (!al_truthy(clo_p)),
            [&]() -> AlVal {
              return al_and(
                (!al_truthy(arena_p)),
                [&]() -> AlVal {
                  return al_and(
                    no_consts,
                    [&]() -> AlVal {
                      return al_and(
                        ((ubits & int64_t{16383}) == int64_t{0}),
                        [&]() -> AlVal {
                          return al_and(
                            ((ubits & int64_t{16384}) == int64_t{0}),
                            [&]() -> AlVal {
                              return xa_air_rt_cli_min_u_refs_ok_p(u_both);
                            }
                          );
                        }
                      );
                    }
                  );
                }
              );
            }
          );
        }
      );
    }
  );
  const auto a3e = xa_air_rt_append_cli_zero_alts(
    u_both,
    cmod,
    cli_main_p,
    all_zero_eff,
    has_repl_p,
    scalar_p,
    cli_args_p,
    ubits,
    a3d
  );
  const auto no_sym_p = al_and(
    (!al_truthy(par_p)),
    [&]() -> AlVal {
      return al_and(
        (!al_truthy(try_p)),
        [&]() -> AlVal {
          return al_and(
            al_or(cli_main_p, [&]() -> AlVal { return all_zero_eff; }),
            [&]() -> AlVal {
              return ((!al_is_null(cmod)) &&
                al_is_null(xa_cmod_xcmsymord(cmod)) &&
                (!al_truthy(xa_air_rt_refs_use_sym_p(u_both))));
            }
          );
        }
      );
    }
  );
  const auto st_sym_p = ((!al_truthy(no_sym_p)) &&
    (!al_truthy(par_p)) &&
    (!al_truthy(xa_air_rt_refs_use_hot_sym_p(u_both))));
  const auto a3f = [&]() -> AlVal {
    if (al_truthy(no_sym_p)) {
      return al_cons(al_cons("rt_intern_buf", "rt_intern_t_only"), al_cons(al_cons("rt_w1s_gc_sweep_syms_2gen", "rt_freeze_noop"), a3e));
    } else if (al_truthy(st_sym_p)) {
      return al_cons(al_cons("rt_intern_buf", "rt_st_intern_buf_ptr"), al_cons(al_cons("rt_intern_buf_ptr", "rt_st_intern_buf_ptr"), al_cons(al_cons("rt_b_string_to_symbol", "rt_st_string_to_symbol"), a3e)));
    } else {
      return a3e;
    }
  }();
  const auto a3g = [&]() -> AlVal {
    if (al_truthy(par_p) || (!al_truthy(no_qs))) {
      return a3f;
    } else if (al_truthy(no_consts) && al_truthy(scalar_p)) {
      return al_cons(al_cons("rt_freeze_const_globals", "rt_freeze_noop"), a3f);
    } else {
      return al_cons(al_cons("rt_freeze_const_globals", "rt_freeze_soft_init"), a3f);
    }
  }();
  const auto bits = al_if(((!al_truthy(cli_main_p)) && (!al_truthy(all_zero_p))), [&]() { return xa_air_rt_diet_scan_bits(extra_roots, ubits); }, [&]() { return ubits; });
  if (!((bits & int64_t{16384}) == int64_t{0})) {
    return a3g;
  } else {
    const auto eb_p = al_or(
      xa_air_rt_refs_use_eb_p(u_both),
      [&]() -> AlVal {
        return xa_air_rt_refs_use_eb_p(extra_roots);
      }
    );
    const auto a3h = al_if(al_truthy(eb_p), [&]() { return a3g; }, [&]() { return al_cons(al_cons("rt_ext_bytes_prescan_no_host", "rt_pal_futex_table_destroy"), al_cons(al_cons("rt_ext_bytes_prescan_no_host_chk", "rt_lib_stop_threads_nopar"), a3g)); });
    const auto a3i = al_if(((!al_truthy(par_p)) && (!al_truthy(eb_p)) && ((bits & int64_t{258}) == int64_t{0})), [&]() { return al_cons(al_cons("rt_w1d_fmt_cold", "rt_w1d_fmt_obj_str"), a3h); }, [&]() { return a3h; });
    const auto a4 = [&]() -> AlVal {
      if ((bits & int64_t{1}) == int64_t{0}) {
        return xa_append_fast(xa_air_rt_no_flt_elf_alts(), a3i);
      } else if (((ubits & int64_t{1}) == int64_t{0}) && al_truthy(xa_air_m4b_exports_no_arg_flt_p(cmod))) {
        return al_cons(al_cons("rt_f64_parse_str", "rt_f64_parse_str_diet"), xa_append_fast(xa_air_rt_no_flt_except_parse_alts(), a3i));
      } else if ((ubits & int64_t{1}) == int64_t{0}) {
        return al_cons(al_cons("rt_f64_parse_str", "rt_f64_parse_str_diet"), al_cons(al_cons("rt_ryu_format", "rt_w1n_ryu_diet"), a3i));
      } else {
        return a3i;
      }
    }();
    const auto a5 = al_if(((bits & int64_t{2}) == int64_t{0}), [&]() { return xa_append_fast(xa_air_rt_no_fut_elf_alts(), a4); }, [&]() { return a4; });
    const auto a5b = al_if(((bits & int64_t{508}) == int64_t{0}), [&]() { return al_cons(al_cons("rt_w1d_eq_rec_pack", "rt_lib_stop_threads_nopar"), al_cons(al_cons("rt_w1d_hash_d_pack", "rt_lib_stop_threads_nopar"), al_cons(al_cons("rt_w1d_key_cmp_pack", "rt_lib_stop_threads_nopar"), a5))); }, [&]() { return a5; });
    const auto a5d = xa_air_rt_append_dc_alts(par_p, cmod, u_both, nullptr, nullptr, nullptr, a5b);
    const auto a6 = xa_air_rt_append_sub_elf_alts(bits, a5d);
    if ((!al_truthy(arena_p)) &&
      (!al_truthy(par_p)) &&
      (!al_truthy(try_p)) &&
      al_truthy(scalar_p) &&
      (al_truthy(cli_main_p) || al_truthy(all_zero_eff))) {
      return xa_append_fast(xa_air_rt_cli_min_elf_alts(), a6);
    } else {
      return a6;
    }
  }
}

/// Append closed-world subtype and pool-kind aliases onto `acc` for relocatable `.o`/`.obj` builds (routes dead
/// branches directly to `rt_err_type` rather than static-only `rt_lib_*` stubs).
// local
[[nodiscard]] AlVal xa_air_rt_append_sub_obj_alts(auto bits, auto acc) {
  const auto a0 = al_if(((bits & int64_t{4}) == int64_t{0}), [&]() { return al_cons(al_cons("rt_b_f64_vec_set", "rt_err_type"), al_cons(al_cons("rt_b_f64_vec_ref", "rt_err_type"), al_cons(al_cons("rt_b_f64_vec_len", "rt_err_type"), acc))); }, [&]() { return acc; });
  const auto a1 = al_if(((bits & int64_t{8}) == int64_t{0}), [&]() { return al_cons(al_cons("rt_b_f32_vec_set", "rt_err_type"), al_cons(al_cons("rt_b_f32_vec_ref", "rt_err_type"), al_cons(al_cons("rt_b_f32_vec_len", "rt_err_type"), a0))); }, [&]() { return a0; });
  const auto a2 = al_if(((bits & int64_t{16}) == int64_t{0}), [&]() { return al_cons(al_cons("rt_b_i64_vec_set", "rt_err_type"), al_cons(al_cons("rt_b_i64_vec_ref", "rt_err_type"), al_cons(al_cons("rt_b_i64_vec_len", "rt_err_type"), a1))); }, [&]() { return a1; });
  const auto a3 = al_if(((bits & int64_t{32}) == int64_t{0}), [&]() { return al_cons(al_cons("rt_b_i32_vec_set", "rt_err_type"), al_cons(al_cons("rt_b_i32_vec_ref", "rt_err_type"), al_cons(al_cons("rt_b_i32_vec_len", "rt_err_type"), a2))); }, [&]() { return a2; });
  const auto a4 = al_if(((bits & int64_t{64}) == int64_t{0}), [&]() { return al_cons(al_cons("rt_b_u8_vec_set", "rt_err_type"), al_cons(al_cons("rt_b_u8_vec_ref", "rt_err_type"), al_cons(al_cons("rt_b_u8_vec_len", "rt_err_type"), a3))); }, [&]() { return a3; });
  const auto a5 = al_if(((bits & int64_t{128}) == int64_t{0}), [&]() { return al_cons(al_cons("rt_b_slice_ref", "rt_err_type"), al_cons(al_cons("rt_b_slice_to_string", "rt_err_type"), al_cons(al_cons("rt_b_slice_to_symbol", "rt_err_type"), a4))); }, [&]() { return a4; });
  const auto a6 = al_if(((bits & int64_t{256}) == int64_t{0}), [&]() { return al_cons(al_cons("rt_w1d_raws_at", "rt_err_type"), al_cons(al_cons("rt_w1d_eq_cross_struct", "rt_err_type"), a5)); }, [&]() { return a5; });
  const auto a7 = al_if(((bits & int64_t{512}) == int64_t{0}), [&]() { return al_cons(al_cons("rt_b_pvec_get", "rt_err_type"), al_cons(al_cons("rt_b_pvec_set", "rt_err_type"), al_cons(al_cons("rt_b_pvec_len", "rt_err_type"), a6))); }, [&]() { return a6; });
  const auto a8 = al_if(((bits & int64_t{1024}) == int64_t{0}), [&]() { return al_cons(al_cons("rt_w1d_map_put_unchecked", "rt_err_type"), al_cons(al_cons("rt_w1d_hnode_eq", "rt_err_type"), al_cons(al_cons("rt_w1d_hash_hnode", "rt_err_type"), a7))); }, [&]() { return a7; });
  const auto a9 = al_if(((bits & int64_t{2048}) == int64_t{0}), [&]() { return al_cons(al_cons("rt_w2p_pfold_chunk_entry", "rt_err_type"), a8); }, [&]() { return a8; });
  if ((bits & int64_t{4096}) == int64_t{0}) {
    return al_cons(al_cons("rt_w2p_pmap_chunk_entry", "rt_err_type"), a9);
  } else {
    return a9;
  }
}

/// True when any symbol in `refs` enters an arena (`rt_arena_enter`).
// local
[[nodiscard]] AlVal xa_air_rt_refs_use_arena_p(auto refs) {
  if (al_is_null(refs)) {
    return nullptr;
  } else if (al_equal(al_head(refs), "rt_arena_enter")) {
    return true;
  } else {
    return xa_air_rt_refs_use_arena_p(al_tail(refs));
  }
}

/// Build closed-world compact aliases for relocatable `.o`/Mach-O/Win64 `.obj` objects with module & BTBL context.
[[nodiscard]] AlVal xa_air_rt_compact_obj_alts_ext_btbl(auto u_refs, auto extra_roots, auto lib_p, auto has_ffi, auto all_val_p, auto ffi_flt_p, auto cmod, auto btbl_p) {
  const auto par_p = al_or(
    xa_air_rt_refs_use_par_p(u_refs),
    [&]() -> AlVal {
      return xa_air_rt_refs_use_par_p(extra_roots);
    }
  );
  const auto try_p = al_or(
    par_p,
    [&]() -> AlVal {
      return al_or(
        xa_air_rt_refs_use_try_p(u_refs),
        [&]() -> AlVal {
          return xa_air_rt_refs_use_try_p(extra_roots);
        }
      );
    }
  );
  const auto clo_p = al_or(
    par_p,
    [&]() -> AlVal {
      return al_or(
        try_p,
        [&]() -> AlVal {
          return al_or(
            xa_air_rt_refs_use_clo_p(u_refs),
            [&]() -> AlVal {
              return xa_air_rt_refs_use_clo_p(extra_roots);
            }
          );
        }
      );
    }
  );
  const auto arena_p = al_or(
    par_p,
    [&]() -> AlVal {
      return al_or(
        xa_air_rt_refs_use_arena_p(u_refs),
        [&]() -> AlVal {
          return xa_air_rt_refs_use_arena_p(extra_roots);
        }
      );
    }
  );
  const auto a0 = al_cons(al_cons("rt_w1n_fmt_u64_long", "rt_w1n_fmt_u64_long_diet"), xa_append_fast(
    xa_air_rt_standalone_jit_alts(),
    xa_append_fast(
      xa_air_rt_nonjit_sb_alts(),
      sexp(
        al_cons("rt_ffi_sb_cap_val", "rt_err_type"),
        al_cons("rt_ffi_sb_cap_i64", "rt_err_type"),
        al_cons("rt_w1s_helper_spawn", "rt_lib_stop_threads_nopar"),
        al_cons("rt_w1s_helper_reap", "rt_aot_jit_unwind"),
        al_cons("rt_w1s_prefault_nursery", "rt_freeze_noop"),
        al_cons("rt_w1s_prefault_init", "rt_aot_jit_unwind"),
        al_cons("rt_w1s_nursery_grow_pf", "rt_aot_jit_unwind"),
        al_cons("rt_w1s_exit_detach", "rt_freeze_noop")
      )
    )
  ));
  const auto a1a = [&]() -> AlVal {
    if (al_truthy(par_p)) {
      return a0;
    } else {
      return xa_append_fast(
        sexp(
          al_cons("rt_w2p_poa_drop", "rt_lib_stop_threads_nopar"),
          al_cons("rt_w2p_sbin_drop", "rt_w1s_los_drop"),
          al_cons("rt_w2p_sbin_release_all_tc", "rt_w1s_los_release_all_tc"),
          al_cons("rt_w1s_gc_scan_major_loop_sbin", "rt_w1s_gc_scan_major_loop_sbin_diet"),
          al_cons("rt_w2p_sym_young_clear", "rt_lib_stop_threads_nopar")
        ),
        xa_append_fast(xa_air_rt_compact_nopar_alts(), a0)
      );
    }
  }();
  const auto daemon_obj_p = al_and(
    (!al_truthy(lib_p)),
    [&]() -> AlVal {
      return al_and(
        (!al_is_null(cmod)),
        [&]() -> AlVal {
          return al_and(
            xa_air_rt_in_list_p("xa-daemon-prefix", xa_cmod_xcmfunord(cmod)),
            [&]() -> AlVal {
              return xa_air_rt_in_list_p("xa-daemon-compile", xa_cmod_xcmfunord(cmod));
            }
          );
        }
      );
    }
  );
  const auto a1b0 = al_if(al_truthy(daemon_obj_p), [&]() { return a1a; }, [&]() { return al_cons(al_cons("rt_w1s_compile_run_p", "rt_lib_stop_threads_nopar"), a1a); });
  const auto a1b = [&]() -> AlVal {
    if (al_truthy(xa_air_rt_in_list_p("rt_ffi_alloc_buf", u_refs)) ||
      al_truthy(xa_air_rt_in_list_p("rt_clo_ffi_alloc_buf", u_refs)) ||
      al_truthy(xa_air_rt_in_list_p("rt_ffi_alloc_buf", extra_roots))) {
      return a1b0;
    } else {
      return al_cons(al_cons("rt_ffi_slab_shutdown", "rt_lib_stop_threads_nopar"), al_cons(al_cons("rt_ffi_slab_free", "rt_ffi_slab_free_none"), a1b0));
    }
  }();
  const auto a1c = [&]() -> AlVal {
    if (!al_truthy(lib_p)) {
      return a1b;
    } else {
      return xa_append_fast(
        sexp(
          al_cons("rt_w1s_env_flag1", "rt_lib_stop_threads_nopar"),
          al_cons("rt_w1s_env_old_va_cap", "rt_lib_stop_threads_nopar"),
          al_cons("rt_w1s_env_max_heap", "rt_ret_neg1"),
          al_cons("rt_w1s_promote_init_prefix", "rt_lib_stop_threads_nopar")
        ),
        a1b
      );
    }
  }();
  const auto a1 = al_if((al_truthy(lib_p) && (!al_truthy(btbl_p))), [&]() { return al_cons(al_cons("rt_print_backtrace", "rt_lib_stop_threads_nopar"), a1c); }, [&]() { return a1c; });
  const auto i64_err_p = al_or(
    xa_air_rt_in_list_p("rt_err_i64_val", u_refs),
    [&]() -> AlVal {
      return xa_air_rt_in_list_p("rt_err_i64_val", extra_roots);
    }
  );
  const auto a2 = al_if(al_truthy(clo_p), [&]() { return a1; }, [&]() { return al_cons(al_cons("rt_err_arity_clo", "rt_err_arity"), a1); });
  const auto a2a = al_if(al_truthy(i64_err_p), [&]() { return a2; }, [&]() { return al_cons(al_cons("rt_err_i64_msg", "rt_err_type"), a2); });
  const auto a2b = [&]() -> AlVal {
    if (al_truthy(arena_p)) {
      return a2a;
    } else {
      return xa_append_fast(
        sexp(
          al_cons("rt_arena_unwind_to", "rt_aot_jit_unwind"),
          al_cons("rt_arena_unwind_to_depth", "rt_aot_jit_unwind"),
          al_cons("rt_w1s_sync_arenas", "rt_aot_jit_unwind"),
          al_cons("rt_w1s_arena_grow", "rt_lib_stop_threads_nopar")
        ),
        a2a
      );
    }
  }();
  const auto a2c = al_if((al_truthy(lib_p) || al_truthy(has_ffi) || al_truthy(par_p) || al_truthy(try_p)), [&]() { return a2b; }, [&]() { return al_cons(al_cons("rt_fatal_str", "rt_fatal_str_plain"), a2b); });
  const auto bits0 = xa_air_rt_diet_scan_bits(extra_roots, xa_air_rt_diet_scan_bits(u_refs, int64_t{0}));
  const auto bits = al_if(al_truthy(ffi_flt_p), [&]() { return (bits0 | int64_t{1}); }, [&]() { return bits0; });
  const auto no_consts = ((!al_is_null(cmod)) &&
    al_is_null(xa_cmod_xcmsymord(cmod)) &&
    al_is_null(xa_cmod_xcmbigord(cmod)) &&
    al_is_null(xa_cmod_xcmquos(cmod)));
  const auto no_sym_p = ((!al_truthy(par_p)) &&
    (!al_truthy(try_p)) &&
    (!al_truthy(all_val_p)) &&
    (!al_is_null(cmod)) &&
    al_is_null(xa_cmod_xcmsymord(cmod)) &&
    (!al_truthy(xa_air_rt_refs_use_sym_p(u_refs))) &&
    (!al_truthy(xa_air_rt_refs_use_sym_p(extra_roots))));
  const auto st_sym_p = ((!al_truthy(no_sym_p)) &&
    (!al_truthy(par_p)) &&
    ((bits & int64_t{16384}) == int64_t{0}) &&
    (!(al_truthy(lib_p) && (al_truthy(try_p) || al_truthy(all_val_p)))) &&
    (!al_truthy(xa_air_rt_refs_use_hot_sym_p(u_refs))) &&
    (!al_truthy(xa_air_rt_refs_use_hot_sym_p(extra_roots))));
  const auto a2d = [&]() -> AlVal {
    if (al_truthy(no_sym_p)) {
      return al_cons(al_cons("rt_intern_buf", "rt_intern_t_only"), al_cons(al_cons("rt_w1s_gc_sweep_syms_2gen", "rt_freeze_noop"), a2c));
    } else if (al_truthy(st_sym_p)) {
      return al_cons(al_cons("rt_intern_buf", "rt_st_intern_buf_ptr"), al_cons(al_cons("rt_intern_buf_ptr", "rt_st_intern_buf_ptr"), al_cons(al_cons("rt_b_string_to_symbol", "rt_st_string_to_symbol"), a2c)));
    } else {
      return a2c;
    }
  }();
  const auto no_alloc_p = al_and(
    no_consts,
    [&]() -> AlVal {
      return al_and(
        (!al_truthy(par_p)),
        [&]() -> AlVal {
          return al_and(
            (!al_truthy(try_p)),
            [&]() -> AlVal {
              return al_and(
                (!al_truthy(clo_p)),
                [&]() -> AlVal {
                  return al_and(
                    (!al_truthy(arena_p)),
                    [&]() -> AlVal {
                      return al_and(
                        (!al_truthy(all_val_p)),
                        [&]() -> AlVal {
                          return al_and(
                            (!al_truthy(ffi_flt_p)),
                            [&]() -> AlVal {
                              return al_and(
                                ((bits0 & int64_t{16383}) == int64_t{0}),
                                [&]() -> AlVal {
                                  return xa_air_rt_cli_min_u_refs_ok_p(u_refs);
                                }
                              );
                            }
                          );
                        }
                      );
                    }
                  );
                }
              );
            }
          );
        }
      );
    }
  );
  const auto no_frz_p = al_and(
    (!al_truthy(par_p)),
    [&]() -> AlVal {
      return al_and(
        no_consts,
        [&]() -> AlVal {
          return al_or(
            (!al_truthy(lib_p)),
            [&]() -> AlVal {
              return al_and(no_sym_p, [&]() -> AlVal { return al_is_null(xa_cmod_xcmtops(cmod)); });
            }
          );
        }
      );
    }
  );
  const auto a2e = [&]() -> AlVal {
    if (!al_truthy(no_frz_p)) {
      return a2d;
    } else if (al_truthy(no_alloc_p)) {
      return al_cons(al_cons("rt_freeze_const_globals", "rt_freeze_noop"), al_cons(al_cons("rt_lib_exit_maybe_trim", "rt_freeze_noop"), a2d));
    } else if (al_truthy(lib_p)) {
      return al_cons(al_cons("rt_freeze_const_globals", "rt_freeze_noop"), a2d);
    } else {
      return al_cons(al_cons("rt_freeze_const_globals", "rt_freeze_soft_init"), a2d);
    }
  }();
  const auto eb_p = al_or(
    xa_air_rt_refs_use_eb_p(u_refs),
    [&]() -> AlVal {
      return xa_air_rt_refs_use_eb_p(extra_roots);
    }
  );
  const auto a2f = al_if((al_truthy(lib_p) && (!al_truthy(eb_p))), [&]() { return al_cons(al_cons("rt_lib_eb_revoke_slot", "rt_lib_stop_threads_nopar"), a2e); }, [&]() { return a2e; });
  if (!((bits & int64_t{16384}) == int64_t{0})) {
    return a2f;
  } else {
    const auto a3 = al_if(((bits & int64_t{2}) == int64_t{0}), [&]() { return xa_append_fast(xa_air_rt_no_fut_elf_alts(), a2f); }, [&]() { return a2f; });
    if (al_truthy(all_val_p)) {
      return a3;
    } else {
      const auto a3b = al_if(al_truthy(eb_p), [&]() { return a3; }, [&]() { return al_cons(al_cons("rt_ext_bytes_prescan_no_host", "rt_aot_jit_unwind"), al_cons(al_cons("rt_ext_bytes_prescan_no_host_chk", "rt_lib_stop_threads_nopar"), a3)); });
      const auto a3c = al_if(((!al_truthy(par_p)) && (!al_truthy(eb_p)) && ((bits & int64_t{258}) == int64_t{0})), [&]() { return al_cons(al_cons("rt_w1d_fmt_cold", "rt_w1d_fmt_obj_str"), a3b); }, [&]() { return a3b; });
      const auto a4 = al_if(((bits & int64_t{1}) == int64_t{0}), [&]() { return xa_append_fast(xa_air_rt_no_flt_elf_alts(), a3c); }, [&]() { return a3c; });
      const auto no_big_p = ((!al_truthy(par_p)) &&
        ((bits & int64_t{16656}) == int64_t{0}) &&
        (!al_is_null(cmod)) &&
        al_is_null(xa_cmod_xcmbigord(cmod)) &&
        (!al_truthy(xa_air_rt_refs_use_big_p(u_refs))) &&
        (!al_truthy(xa_air_rt_refs_use_big_p(extra_roots))));
      const auto a4a = al_if(al_truthy(no_big_p), [&]() { return al_cons(al_cons("rt_w1n_fmt_big", "rt_err_type"), a4); }, [&]() { return a4; });
      const auto a4a3 = xa_air_rt_append_dc_alts(par_p, cmod, u_refs, extra_roots, true, lib_p, a4a);
      const auto a4b = al_if(((bits & int64_t{508}) == int64_t{0}), [&]() { return al_cons(al_cons("rt_w1d_eq_rec_pack", "rt_lib_stop_threads_nopar"), al_cons(al_cons("rt_w1d_hash_d_pack", "rt_lib_stop_threads_nopar"), al_cons(al_cons("rt_w1d_key_cmp_pack", "rt_lib_stop_threads_nopar"), a4a3))); }, [&]() { return a4a3; });
      return xa_air_rt_append_sub_obj_alts(bits, a4b);
    }
  }
}

/// Build closed-world compact aliases for relocatable `.o`/Mach-O/Win64 `.obj` objects (keeping backtraces live).
[[nodiscard]] AlVal xa_air_rt_compact_obj_alts_ext(auto u_refs, auto extra_roots, auto lib_p, auto has_ffi, auto all_val_p, auto ffi_flt_p, auto cmod) {
  return xa_air_rt_compact_obj_alts_ext_btbl(
    u_refs,
    extra_roots,
    lib_p,
    has_ffi,
    all_val_p,
    ffi_flt_p,
    cmod,
    true
  );
}

/// True when a runtime symbol name can invoke a closure indirectly through `rt_call_clo` / `rt_call_clo_vec`.
// local
[[nodiscard]] AlVal xa_air_rt_ref_uses_clo_p(auto nm) {
  return al_and(
    al_is_str(nm),
    [&]() -> AlVal {
      return al_or(
        al_equal(nm, "rt_call_clo"),
        [&]() -> AlVal {
          return al_or(
            al_equal(nm, "rt_call_clo_vec"),
            [&]() -> AlVal {
              return al_or(
                al_equal(nm, "rt_b_apply"),
                [&]() -> AlVal {
                  return al_or(
                    al_equal(nm, "rt_b_funcall"),
                    [&]() -> AlVal {
                      return al_or(
                        al_equal(nm, "rt_b_xa_try"),
                        [&]() -> AlVal {
                          return al_or(
                            al_equal(nm, "rt_b_map_fold"),
                            [&]() -> AlVal {
                              return al_or(
                                al_equal(nm, "rt_b_pvec_fold"),
                                [&]() -> AlVal {
                                  return xa_air_rt_ref_uses_par_p(nm);
                                }
                              );
                            }
                          );
                        }
                      );
                    }
                  );
                }
              );
            }
          );
        }
      );
    }
  );
}

/// True when any symbol in `refs` can invoke a closure indirectly.
// local
[[nodiscard]] AlVal xa_air_rt_refs_use_clo_p(auto refs) {
  if (al_is_null(refs)) {
    return nullptr;
  } else if (al_truthy(xa_air_rt_ref_uses_clo_p(al_head(refs)))) {
    return true;
  } else {
    return xa_air_rt_refs_use_clo_p(al_tail(refs));
  }
}

/// True when a runtime symbol name can initialize or spawn actors, nodes, futures, work-steal pool workers, or ACR threads.
// local
[[nodiscard]] AlVal xa_air_rt_ref_uses_par_p(auto nm) {
  return al_and(
    al_is_str(nm),
    [&]() -> AlVal {
      return (al_string_eq_at(nm, int64_t{0}, "rt_b_spawn") ||
        al_string_eq_at(nm, int64_t{0}, "rt_b_send") ||
        al_string_eq_at(nm, int64_t{0}, "rt_b_recv") ||
        al_string_eq_at(nm, int64_t{0}, "rt_b_self") ||
        al_string_eq_at(nm, int64_t{0}, "rt_b_monitor") ||
        al_string_eq_at(nm, int64_t{0}, "rt_b_node_") ||
        al_string_eq_at(nm, int64_t{0}, "rt_b_par_") ||
        al_string_eq_at(nm, int64_t{0}, "rt_b_pmap") ||
        al_string_eq_at(nm, int64_t{0}, "rt_b_pfold") ||
        al_string_eq_at(nm, int64_t{0}, "rt_b_future") ||
        al_string_eq_at(nm, int64_t{0}, "rt_b_force") ||
        al_string_eq_at(nm, int64_t{0}, "rt_b_make_pid") ||
        al_string_eq_at(nm, int64_t{0}, "rt_acr_") ||
        al_string_eq_at(nm, int64_t{0}, "rt_pal_thread_") ||
        al_equal(nm, "rt_w2p_enter_multicore") ||
        al_equal(nm, "rt_w2p_pool_init"));
    }
  );
}

/// True when any symbol in `refs` can spawn runtime concurrency threads (actors, nodes, futures, or pool).
[[nodiscard]] AlVal xa_air_rt_refs_use_par_p(auto refs) {
  if (al_is_null(refs)) {
    return nullptr;
  } else if (al_truthy(xa_air_rt_ref_uses_par_p(al_head(refs)))) {
    return true;
  } else {
    return xa_air_rt_refs_use_par_p(al_tail(refs));
  }
}

/// True when any `(orig . alt)` edge in `alts` targets routine `tgt`.
[[nodiscard]] AlVal xa_air_rt_alts_has_target_p(auto alts, auto tgt) {
  if (al_is_null(alts)) {
    return nullptr;
  } else if (al_equal(al_tail(al_head(alts)), tgt)) {
    return true;
  } else {
    return xa_air_rt_alts_has_target_p(al_tail(alts), tgt);
  }
}

/// Apply raw alias edges onto `(recs . aliases)` without adding implicit non-JIT defaults.
// local
[[nodiscard]] AlVal xa_air_rt_apply_alias_edges(auto alts, auto recs, auto aliases) {
  if (al_is_null(alts)) {
    return al_cons(recs, aliases);
  } else {
    const auto edge = al_head(alts);
    return xa_air_rt_apply_alias_edges(
      al_tail(alts),
      al_if(al_is_null(recs), [&]() { return nullptr; }, [&]() { return al_del(recs, al_head(edge)); }),
      xa_sb_put(al_head(edge), al_tail(edge), aliases)
    );
  }
}

/// Override old entry names for the runtime dependency walk. When `alts` is non-nil (any non-JIT standalone or
/// compact object build), also installs the unconditional non-JIT sandbox-mode-2 aliases and (when no-par is active)
/// `rt_w1s_fut_weak_sweep -> rt_lib_actor_detach_nopar` so wave preparation and selection stay identical.
[[nodiscard]] AlVal xa_air_rt_standalone_jit_aliases(auto alts, auto recs, auto aliases) {
  if (al_is_null(alts)) {
    return al_cons(recs, aliases);
  } else {
    const auto base = xa_air_rt_nonjit_sb_alts();
    const auto base1 = al_if(al_truthy(xa_air_rt_alts_has_target_p(alts, "rt_sb_unlock_locks_nopar")), [&]() { return al_cons(al_cons("rt_w1s_fut_weak_sweep", "rt_lib_actor_detach_nopar"), base); }, [&]() { return base; });
    const auto p0 = xa_air_rt_apply_alias_edges(base1, recs, aliases);
    return xa_air_rt_apply_alias_edges(alts, al_head(p0), al_tail(p0));
  }
}

/// Select reachable raw routines. A non-nil link mode also trims portable data; `compact` selects no-JIT
/// alternatives, and `compact-lib` (or `(compact-lib . alts)`) additionally drops unused error/arena/concurrency roots
/// for `--lib` objects. Always preserve complete signatures and the original ABI labels.
[[nodiscard]] AlVal xa_air_rt_shaken_raw_from_refs_opts(auto target, auto u_refs, auto extra_roots, auto link_mode, auto index) {
  const auto forms = xa_air_rt_full_merged_forms_for_lazy(target);
  const auto maps = xa_air_rt_raw_build_maps_and_lbls(
    forms,
    AlMap{},
    AlMap{},
    xa_air_rt_default_sigs(),
    nullptr,
    AlMap{}
  );
  const auto body_m = al_nth(int64_t{0}, maps);
  const auto alias_m0 = al_nth(int64_t{1}, maps);
  const auto sigs = al_nth(int64_t{2}, maps);
  const auto err_roots = al_nth(int64_t{3}, maps);
  const auto lbl_map = xa_air_rt_add_tramp_lbls(al_nth(int64_t{4}, maps));
  const auto cl_p = (al_eq(link_mode, al_sym("compact-lib")) ||
    (al_is_pair(link_mode) && al_eq(al_head(link_mode), al_sym("compact-lib"))));
  const auto cmp_p = al_or(
    cl_p,
    [&]() -> AlVal {
      return (al_eq(link_mode, al_sym("compact")) ||
        (al_is_pair(link_mode) && al_eq(al_head(link_mode), al_sym("compact"))));
    }
  );
  const auto cl_clo_p = al_and(
    cl_p,
    [&]() -> AlVal {
      return al_or(
        xa_air_rt_refs_use_clo_p(u_refs),
        [&]() -> AlVal {
          return xa_air_rt_refs_use_clo_p(extra_roots);
        }
      );
    }
  );
  const auto core_roots = [&]() -> AlVal {
    if (al_truthy(cl_p)) {
      if (al_truthy(cl_clo_p)) {
        return al_cons("rt_err_arity_clo", xa_air_rt_compact_lib_core_roots());
      } else {
        return xa_air_rt_compact_lib_core_roots();
      }
    } else if (al_truthy(cmp_p)) {
      return xa_air_rt_compact_core_roots();
    } else {
      return xa_air_rt_shake_core_roots();
    }
  }();
  const auto wl0 = [&]() -> AlVal {
    if (al_truthy(cmp_p)) {
      return xa_rev_prepend(core_roots, xa_rev_prepend(extra_roots, u_refs));
    } else {
      return xa_rev_prepend(
        err_roots,
        xa_rev_prepend(core_roots, xa_rev_prepend(extra_roots, u_refs))
      );
    }
  }();
  const auto alts = [&]() -> AlVal {
    if (al_is_pair(link_mode) &&
      (al_eq(al_head(link_mode), al_sym("compact")) ||
        al_eq(al_head(link_mode), al_sym("compact-lib")))) {
      return al_tail(link_mode);
    } else if (al_truthy(cl_p)) {
      const auto a0 = [&]() -> AlVal {
        if (al_truthy(xa_air_rt_refs_use_par_p(u_refs)) ||
          al_truthy(xa_air_rt_refs_use_par_p(extra_roots))) {
          return xa_air_rt_standalone_jit_alts();
        } else {
          return xa_append_fast(xa_air_rt_standalone_jit_alts(), xa_air_rt_compact_nopar_alts());
        }
      }();
      if (al_truthy(cl_clo_p)) {
        return a0;
      } else {
        return al_cons(al_cons("rt_err_arity_clo", "rt_err_arity"), a0);
      }
    } else if (al_eq(link_mode, al_sym("compact"))) {
      if (al_truthy(xa_air_rt_refs_use_par_p(u_refs)) ||
        al_truthy(xa_air_rt_refs_use_par_p(extra_roots))) {
        return xa_air_rt_standalone_jit_alts();
      } else {
        return xa_append_fast(xa_air_rt_standalone_jit_alts(), xa_air_rt_compact_nopar_alts());
      }
    } else {
      return nullptr;
    }
  }();
  const auto alias_m = al_if(al_is_null(alts), [&]() { return alias_m0; }, [&]() { return al_tail(xa_air_rt_standalone_jit_aliases(alts, nullptr, alias_m0)); });
  const auto bclo_tbl = xa_air_rt_bclo_table();
  const auto vis_pr = [&]() -> AlVal {
    if (al_truthy(link_mode)) {
      return xa_air_rt_raw_worklist_indexed_exp(
        wl0,
        AlMap{},
        alias_m,
        body_m,
        target,
        bclo_tbl,
        index
      );
    } else {
      return al_cons(xa_air_rt_raw_worklist(wl0, AlMap{}, alias_m, body_m, target, bclo_tbl), al_cons(nullptr, nullptr));
    }
  }();
  const auto visited = al_head(vis_pr);
  const auto exp_m = al_head(al_tail(vis_pr));
  const auto exp_cache = al_tail(al_tail(vis_pr));
  const auto kept_forms0 = xa_air_rt_raw_filter_forms_cached(forms, visited, exp_m, exp_cache, nullptr);
  const auto kept_forms = [&]() -> AlVal {
    if (al_truthy(xa_air_rt_static_target_p(target))) {
      return xa_air_rt_drop_pal_data(
        kept_forms0,
        xa_air_rt_pal_data_label_set(xa_air_rt_pal_data(), AlMap{}),
        (!(al_is_null(xa_sb_get("rt_ffi_trap_msg", visited)))),
        nullptr
      );
    } else {
      return kept_forms0;
    }
  }();
  const auto dr = xa_air_rt_split_mod_items(kept_forms, nullptr, nullptr);
  return al_list(
    al_if(al_truthy(link_mode), [&]() { return xa_air_rt_raw_live_data(al_head(dr), visited, nullptr); }, [&]() { return al_head(dr); }),
    al_tail(dr),
    sigs,
    lbl_map,
    visited
  );
}

/// Pre-shakes raw merged runtime routines before lowering with an explicit `link-mode`, returning (rt-mod . full-lbl-map).
[[nodiscard]] AlVal xa_air_rt_shaken_mod_from_refs_mode(auto target, auto u_refs, auto extra_roots, auto fix_eff_p, auto link_mode) {
  const auto raw = xa_air_rt_shaken_raw_from_refs_opts(target, u_refs, extra_roots, link_mode, nullptr);
  const auto fns0 = xa_air_rt_lower_routines(al_nth(int64_t{1}, raw), target, al_nth(int64_t{2}, raw));
  const auto fns = al_if(al_truthy(fix_eff_p), [&]() { return xa_air_l_fix_effects_opts(fns0, true); }, [&]() { return fns0; });
  return al_cons(xa_air_mk_mod("xa_rt_full", al_nth(int64_t{0}, raw), fns, al_list("privileged")), al_nth(int64_t{3}, raw));
}

/// Split the target's complete runtime without lowering it, including its platform-specific stubs.
[[nodiscard]] AlVal xa_air_rt_full_raw_and_lbl_map_for(auto target) {
  const auto forms = xa_air_rt_full_merged_forms_for(target);
  const auto sigs = xa_air_rt_scan_mod_sigs(forms, xa_air_rt_default_sigs());
  const auto dr = xa_air_rt_split_mod_items(forms, nullptr, nullptr);
  return al_list(
    al_head(dr),
    al_tail(dr),
    sigs,
    xa_air_rt_add_tramp_lbls(xa_air_rt_hdr_lbl_loop(forms, AlMap{}))
  );
}

/// Select the x86-64 SysV raw runtime for the template generator and stock x86-64 linker.
[[nodiscard]] AlVal xa_air_rt_full_raw_and_lbl_map() {
  return xa_air_rt_full_raw_and_lbl_map_for("x86-64");
}

/// Analyze feature preconditions over the entire x86-64 runtime, never an individually compiled routine.
[[nodiscard]] AlVal xa_air_rt_fpre_table() {
  return xa_be_x64_fpx_preconds(al_head(xa_air_rt_full_mod_and_lbl_map("x86-64")));
}

/// Builds a name -> t membership map over raw (routine ...) forms (stands in for lowered-function lookups).
[[nodiscard]] AlVal xa_air_rt_rform_names_map(auto rforms, auto m) {
  if (al_is_null(rforms)) {
    return m;
  } else {
    const auto nm = xa_air_rt_routine_name(al_head(rforms));
    return xa_air_rt_rform_names_map(
      al_tail(rforms),
      al_if(al_is_str(nm), [&]() { return xa_sb_put(nm, true, m); }, [&]() { return m; })
    );
  }
}

/// Returns one lowered function's distinct builtin-closure labels in first-occurrence order (per-function slice
/// of `xa-air-rt-collect-fns-bclos`, so parallel workers can scan their own functions).
[[nodiscard]] AlVal xa_air_rt_fn_bclo_list(auto fn, auto tbl) {
  const auto blks = xa_air_fn_blocks(fn);
  return al_reverse(al_tail(xa_air_rt_collect_blks_bclos(
    blks,
    int64_t{0},
    xa_air_v_nblks(blks),
    tbl,
    AlMap{},
    nullptr
  )));
}

/// Appends the not-yet-seen labels of one ordered label list onto a (seen . acc-rev) accumulator pair.
[[nodiscard]] AlVal xa_air_rt_merge_bclo_list(auto xs, auto seen, auto acc) {
  if (al_is_null(xs)) {
    return al_cons(seen, acc);
  } else if (al_truthy(xa_sb_has_p(al_head(xs), seen))) {
    return xa_air_rt_merge_bclo_list(al_tail(xs), seen, acc);
  } else {
    return xa_air_rt_merge_bclo_list(
      al_tail(xs),
      xa_sb_put(al_head(xs), true, seen),
      al_cons(al_head(xs), acc)
    );
  }
}

/// Folds per-function builtin-closure lists (in module function order) into a global (seen . acc-rev) pair,
/// matching a sequential `xa-air-rt-collect-fns-bclos` scan of the same functions.
[[nodiscard]] AlVal xa_air_rt_merge_fn_bclo_lists(auto lists, auto seen, auto acc) {
  if (al_is_null(lists)) {
    return al_cons(seen, acc);
  } else {
    const auto m = xa_air_rt_merge_bclo_list(al_head(lists), seen, acc);
    return xa_air_rt_merge_fn_bclo_lists(al_tail(lists), al_head(m), al_tail(m));
  }
}

/// Same result as `xa-air-rt-collect-bclo-refs` for a runtime module whose functions were scanned per function
/// (`fn-lists`, module order) instead of materialized: then data, `cmod` data and `cmod` quotes are scanned.
[[nodiscard]] AlVal xa_air_rt_bclo_refs_from_fn_lists(auto fn_lists, auto data, auto cmod, auto tbl) {
  const auto r0 = xa_air_rt_merge_fn_bclo_lists(fn_lists, AlMap{}, nullptr);
  const auto r1 = xa_air_rt_scan_sexp_bclos(data, tbl, al_head(r0), al_tail(r0));
  const auto r2 = al_if(al_is_null(cmod), [&]() { return r1; }, [&]() { return xa_air_rt_scan_sexp_bclos(xa_cmod_xcmdata(cmod), tbl, al_head(r1), al_tail(r1)); });
  const auto r3 = al_if(al_is_null(cmod), [&]() { return r2; }, [&]() { return xa_air_rt_scan_sexp_bclos(xa_cmod_xcmquos(cmod), tbl, al_head(r2), al_tail(r2)); });
  return al_reverse(al_tail(r3));
}

/// Pre-shakes and lowers the portable runtime from a user AIR module's references with explicit link mode.
[[nodiscard]] AlVal xa_air_rt_shaken_mod_and_lbl_map_mode(auto target, auto user_lmod, auto extra_roots, auto fix_eff_p, auto link_mode) {
  const auto u_refs = al_if(al_is_null(user_lmod), [&]() { return nullptr; }, [&]() { return xa_air_rt_shake_scan_mod_fns(xa_air_mod_funcs(user_lmod), nullptr); });
  return xa_air_rt_shaken_mod_from_refs_mode(target, u_refs, extra_roots, fix_eff_p, link_mode);
}

/// Pre-shakes and lowers the portable runtime from a user AIR module's references with optional effect fixup.
[[nodiscard]] AlVal xa_air_rt_shaken_mod_and_lbl_map_opts(auto target, auto user_lmod, auto extra_roots, auto fix_eff_p) {
  return xa_air_rt_shaken_mod_and_lbl_map_mode(
    target,
    user_lmod,
    extra_roots,
    fix_eff_p,
    nullptr
  );
}

/// Deduplicates runtime symbol names while preserving stable export order for the JIT symbol table.
[[nodiscard]] AlVal xa_air_rt_jit_syms_dedup(auto xs, auto seen, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto s = al_head(xs);
    if (al_is_str(s) && al_is_null(xa_sb_get(s, seen))) {
      return xa_air_rt_jit_syms_dedup(al_tail(xs), xa_sb_put(s, true, seen), al_cons(s, acc));
    } else {
      return xa_air_rt_jit_syms_dedup(al_tail(xs), seen, acc);
    }
  }
}

/// Emits rt_tail_guard_chk, the standalone return-value check of the x86-64 tail guard: rax = return value
/// (preserved), r11 = guard code (0..21); clears gs:224 (MV marker) and clobbers only r10/r11.
// local
[[nodiscard]] AlVal xa_air_rt_emit_tail_guard_chk_x64_onto(auto acc) {
  return xa_asm(
    acc,
    label("rt_tail_guard_chk"),
    mov_gsi64(int64_t{224}, int64_t{0}),
    cmp_ri(int64_t{11}, int64_t{0}),
    jcc("e", ".Lrt_tg_ok"),
    cmp_ri(int64_t{11}, int64_t{1}),
    jcc("ne", ".Lrt_tg_c6"),
    test_ri(int64_t{0}, int64_t{7}),
    jcc("e", ".Lrt_tg_ok"),
    mov_rr(int64_t{7}, int64_t{0}),
    mov_rr(int64_t{6}, int64_t{0}),
    jmp("rt_err_i64_val"),
    label(".Lrt_tg_c6"),
    cmp_ri(int64_t{11}, int64_t{6}),
    jcc("ne", ".Lrt_tg_c17"),
    cmp_ri(int64_t{0}, int64_t{7}),
    jcc("e", ".Lrt_tg_ok"),
    mov_rr(int64_t{10}, int64_t{0}),
    and_ri(int64_t{10}, int64_t{7}),
    cmp_ri(int64_t{10}, int64_t{1}),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_c17"),
    cmp_ri(int64_t{11}, int64_t{17}),
    jcc("ne", ".Lrt_tg_c7"),
    mov_rr(int64_t{10}, int64_t{0}),
    and_ri(int64_t{10}, int64_t{7}),
    cmp_ri(int64_t{10}, int64_t{0}),
    jcc("e", ".Lrt_tg_ok"),
    cmp_ri(int64_t{10}, int64_t{6}),
    jcc("e", ".Lrt_tg_ok"),
    cmp_ri(int64_t{10}, int64_t{5}),
    jcc("ne", "rt_err_type"),
    mov_rm(int64_t{10}, int64_t{0}, int64_t{-5}),
    and_ri(int64_t{10}, int64_t{248}),
    cmp_ri(int64_t{10}, int64_t{216}),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_c7"),
    cmp_ri(int64_t{11}, int64_t{7}),
    jcc("ne", ".Lrt_tg_tags"),
    mov_rr(int64_t{10}, int64_t{0}),
    and_ri(int64_t{10}, int64_t{7}),
    cmp_ri(int64_t{10}, int64_t{5}),
    jcc("ne", "rt_err_type"),
    mov_rm(int64_t{10}, int64_t{0}, int64_t{-5}),
    and_ri(int64_t{10}, int64_t{248}),
    cmp_ri(int64_t{10}, int64_t{104}),
    jcc("e", ".Lrt_tg_ok"),
    cmp_ri(int64_t{10}, int64_t{120}),
    jcc("e", ".Lrt_tg_ok"),
    cmp_ri(int64_t{10}, int64_t{152}),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_tags"),
    mov_rr(int64_t{10}, int64_t{0}),
    and_ri(int64_t{10}, int64_t{7}),
    cmp_ri(int64_t{11}, int64_t{3}),
    jcc("ne", ".Lrt_tg_t4"),
    cmp_ri(int64_t{10}, int64_t{2}),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_t4"),
    cmp_ri(int64_t{11}, int64_t{4}),
    jcc("ne", ".Lrt_tg_t5"),
    cmp_ri(int64_t{10}, int64_t{3}),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_t5"),
    cmp_ri(int64_t{11}, int64_t{5}),
    jcc("ne", ".Lrt_tg_t9"),
    cmp_ri(int64_t{10}, int64_t{1}),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_t9"),
    cmp_ri(int64_t{11}, int64_t{9}),
    jcc("ne", ".Lrt_tg_t18"),
    cmp_ri(int64_t{10}, int64_t{4}),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_t18"),
    cmp_ri(int64_t{11}, int64_t{18}),
    jcc("ne", ".Lrt_tg_sub"),
    cmp_ri(int64_t{10}, int64_t{6}),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_sub"),
    cmp_ri(int64_t{10}, int64_t{5}),
    jcc("ne", "rt_err_type"),
    mov_rm(int64_t{10}, int64_t{0}, int64_t{-5}),
    and_ri(int64_t{10}, int64_t{248}),
    cmp_ri(int64_t{11}, int64_t{2}),
    jcc("ne", ".Lrt_tg_s8"),
    cmp_ri(int64_t{10}, int64_t{216}),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_s8"),
    cmp_ri(int64_t{11}, int64_t{8}),
    jcc("ne", ".Lrt_tg_s10"),
    cmp_ri(int64_t{10}, int64_t{168}),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_s10"),
    cmp_ri(int64_t{11}, int64_t{10}),
    jcc("ne", ".Lrt_tg_s11"),
    cmp_ri(int64_t{10}, int64_t{200}),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_s11"),
    cmp_ri(int64_t{11}, int64_t{11}),
    jcc("ne", ".Lrt_tg_s12"),
    cmp_ri(int64_t{10}, int64_t{72}),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_s12"),
    cmp_ri(int64_t{11}, int64_t{12}),
    jcc("ne", ".Lrt_tg_s13"),
    cmp_ri(int64_t{10}, int64_t{136}),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_s13"),
    cmp_ri(int64_t{11}, int64_t{13}),
    jcc("ne", ".Lrt_tg_s14"),
    cmp_ri(int64_t{10}, int64_t{56}),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_s14"),
    cmp_ri(int64_t{11}, int64_t{14}),
    jcc("ne", ".Lrt_tg_s15"),
    cmp_ri(int64_t{10}, int64_t{88}),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_s15"),
    cmp_ri(int64_t{11}, int64_t{15}),
    jcc("ne", ".Lrt_tg_s16"),
    cmp_ri(int64_t{10}, int64_t{184}),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_s16"),
    cmp_ri(int64_t{11}, int64_t{16}),
    jcc("ne", ".Lrt_tg_s19"),
    cmp_ri(int64_t{10}, int64_t{248}),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_s19"),
    cmp_ri(int64_t{11}, int64_t{19}),
    jcc("ne", ".Lrt_tg_s20"),
    cmp_ri(int64_t{10}, int64_t{176}),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_s20"),
    cmp_ri(int64_t{11}, int64_t{20}),
    jcc("ne", ".Lrt_tg_s21"),
    cmp_ri(int64_t{10}, int64_t{120}),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_s21"),
    cmp_ri(int64_t{11}, int64_t{21}),
    jcc("ne", ".Lrt_tg_s22"),
    cmp_ri(int64_t{10}, int64_t{152}),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_s22"),
    cmp_ri(int64_t{11}, int64_t{22}),
    jcc("ne", ".Lrt_tg_s23"),
    cmp_ri(int64_t{10}, int64_t{64}),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_s23"),
    cmp_ri(int64_t{11}, int64_t{23}),
    jcc("ne", "rt_err_type"),
    cmp_ri(int64_t{10}, int64_t{96}),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_ok"),
    ret()
  );
}

/// Emits the x86-64 O(1)-stack return-guard and MV-truncation trampoline (`rt_tail_guard`, `rt_tail_guard_ret`,
/// `rt_tail_guard_chk`) onto an xa-asm accumulator.
/// Entry (via jmp after caller epilogue): rdi..r9 = args 0..5, r10 = clo, r11 = target code addr,
/// rax = guard code (0 = MV truncation only, 1..23 = primitive type guard + MV truncation).
/// Pushes at most one 0-GC-slot frame ([rbp-8] = 0, [rbp-16] = 49-bit exact-order guard state):
///   bits  2..23: mask_B  (non-fix guards inner to the most recent fix guard)
///   bit   24   : has_fix (whether code 1 / i64 guard is active)
///   bits 25..48: mask_A  (non-fix guards outer to the most recent fix guard, shifted by 25)
[[nodiscard]] AlVal xa_air_rt_emit_tail_guard_x64_onto(auto acc) {
  return xa_asm(
    acc,
    label("rt_tail_guard"),
    push(int64_t{0}),
    push(int64_t{1}),
    push(int64_t{7}),
    lea_rip(int64_t{7}, "rt_tail_guard_ret"),
    mov_rm(int64_t{1}, int64_t{4}, int64_t{24}),
    cmp_rr(int64_t{1}, int64_t{7}),
    jcc("ne", ".Lrt_tg_push_new"),
    cmp_ri(int64_t{0}, int64_t{0}),
    jcc("e", ".Lrt_tg_go"),
    cmp_ri(int64_t{0}, int64_t{1}),
    jcc("ne", ".Lrt_tg_upd_b"),
    mov_rm(int64_t{1}, int64_t{4}, int64_t{32}),
    mov_rr(int64_t{7}, int64_t{1}),
    and_ri(int64_t{7}, int64_t{16777212}),
    shl_ri(int64_t{7}, int64_t{25}),
    and_ri(int64_t{1}, int64_t{-16777216}),
    or_rr(int64_t{1}, int64_t{7}),
    or_ri(int64_t{1}, int64_t{16777216}),
    mov_mr(int64_t{4}, int64_t{32}, int64_t{1}),
    jmp(".Lrt_tg_go"),
    label(".Lrt_tg_upd_b"),
    mov_rr(int64_t{1}, int64_t{0}),
    mov_ri(int64_t{7}, int64_t{1}),
    shl_rcl(int64_t{7}),
    mov_rm(int64_t{1}, int64_t{4}, int64_t{32}),
    or_rr(int64_t{1}, int64_t{7}),
    mov_mr(int64_t{4}, int64_t{32}, int64_t{1}),
    label(".Lrt_tg_go"),
    pop(int64_t{7}),
    pop(int64_t{1}),
    pop(int64_t{0}),
    jmp_r(int64_t{11}),
    label(".Lrt_tg_push_new"),
    cmp_ri(int64_t{0}, int64_t{0}),
    jcc("e", ".Lrt_tg_push"),
    cmp_ri(int64_t{0}, int64_t{1}),
    jcc("ne", ".Lrt_tg_init_b"),
    mov_ri(int64_t{0}, int64_t{16777216}),
    jmp(".Lrt_tg_push"),
    label(".Lrt_tg_init_b"),
    mov_rr(int64_t{1}, int64_t{0}),
    mov_ri(int64_t{0}, int64_t{1}),
    shl_rcl(int64_t{0}),
    label(".Lrt_tg_push"),
    pop(int64_t{7}),
    pop(int64_t{1}),
    add_ri(int64_t{4}, int64_t{8}),
    push(int64_t{5}),
    mov_rr(int64_t{5}, int64_t{4}),
    push_i(int64_t{0}),
    push(int64_t{0}),
    call_r(int64_t{11}),
    label("rt_tail_guard_ret"),
    mov_rm(int64_t{11}, int64_t{5}, int64_t{-16}),
    and_ri(int64_t{11}, int64_t{16777212}),
    call(".Lrt_tg_chk_mask"),
    mov_rm(int64_t{11}, int64_t{5}, int64_t{-16}),
    test_ri(int64_t{11}, int64_t{16777216}),
    jcc("e", ".Lrt_tg_p3"),
    mov_ri(int64_t{11}, int64_t{1}),
    call("rt_tail_guard_chk"),
    label(".Lrt_tg_p3"),
    mov_rm(int64_t{11}, int64_t{5}, int64_t{-16}),
    shr_ri(int64_t{11}, int64_t{25}),
    call(".Lrt_tg_chk_mask"),
    mov_gsi64(int64_t{224}, int64_t{0}),
    mov_rr(int64_t{4}, int64_t{5}),
    pop(int64_t{5}),
    ret(),
    label(".Lrt_tg_chk_mask"),
    cmp_ri(int64_t{11}, int64_t{0}),
    jcc("e", ".Lrt_tg_cm_done"),
    push(int64_t{11}),
    bsf_rr(int64_t{11}, int64_t{11}),
    call("rt_tail_guard_chk"),
    pop(int64_t{11}),
    lea_rm(int64_t{10}, int64_t{11}, int64_t{-1}),
    and_rr(int64_t{11}, int64_t{10}),
    jmp(".Lrt_tg_chk_mask"),
    label(".Lrt_tg_cm_done"),
    ret(),
    xa_air_rt_emit_tail_guard_chk_x64_onto
  );
}

/// Raw-pointer FD builtins (`sys-fd-read-ptr`, `sys-fd-read-exact-ptr`, `sys-fd-write-ptr`, which need `io` + `ffi`):
/// their entry routines and builtin closures.
[[nodiscard]] AlVal xa_air_rt_raw_fd_ptr_sym_p(auto s) {
  return (al_equal(s, "rt_b_sys_fd_read_ptr") ||
    al_equal(s, "rt_b_sys_fd_read_exact_ptr") ||
    al_equal(s, "rt_b_sys_fd_write_ptr") ||
    al_equal(s, "rt_clo_sys_fd_read_ptr") ||
    al_equal(s, "rt_clo_sys_fd_read_exact_ptr") ||
    al_equal(s, "rt_clo_sys_fd_write_ptr"));
}

/// Predicate excluding --lib/PAL/FFI routines from the static zero-libc ELF64 JIT symbol table. JIT units, Tier-1
/// sandboxes included, are never granted `ffi`, so nothing that touches raw memory is linkable from one: `rt_ffi_*`,
/// the in-place `rt_fbip_ffi_*`, the `rt_clo_ffi_*` builtin closures and the raw-pointer `sys-fd-*-ptr` symbols.
[[nodiscard]] AlVal xa_air_rt_jit_skip_key_p(auto s) {
  return al_and(
    al_is_str(s),
    [&]() -> AlVal {
      return al_or(
        ((al_len(s) >= int64_t{7}) && al_equal(al_sub(s, int64_t{0}, int64_t{7}), "rt_lib_")),
        [&]() -> AlVal {
          return al_or(
            ((al_len(s) >= int64_t{7}) && al_equal(al_sub(s, int64_t{0}, int64_t{7}), "rt_pal_")),
            [&]() -> AlVal {
              return al_or(
                ((al_len(s) >= int64_t{7}) && al_equal(al_sub(s, int64_t{0}, int64_t{7}), "rt_ffi_")),
                [&]() -> AlVal {
                  return al_or(
                    ((al_len(s) >= int64_t{6}) && al_equal(al_sub(s, int64_t{0}, int64_t{6}), "rt_zc_")),
                    [&]() -> AlVal {
                      return al_or(
                        ((al_len(s) >= int64_t{12}) && al_equal(al_sub(s, int64_t{0}, int64_t{12}), "rt_fbip_ffi_")),
                        [&]() -> AlVal {
                          return al_or(
                            ((al_len(s) >= int64_t{11}) && al_equal(al_sub(s, int64_t{0}, int64_t{11}), "rt_clo_ffi_")),
                            [&]() -> AlVal {
                              return al_or(
                                xa_air_rt_raw_fd_ptr_sym_p(s),
                                [&]() -> AlVal {
                                  return al_equal(s, "rt_init_main_tc");
                                }
                              );
                            }
                          );
                        }
                      );
                    }
                  );
                }
              );
            }
          );
        }
      );
    }
  );
}

/// Tail-recursively filters out --lib/PAL/FFI symbols from the static JIT symbol list.
[[nodiscard]] AlVal xa_air_rt_jit_filter_keys(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto x = al_head(xs);
    return xa_air_rt_jit_filter_keys(
      al_tail(xs),
      al_if(al_truthy(xa_air_rt_jit_skip_key_p(x)), [&]() { return acc; }, [&]() { return al_cons(x, acc); })
    );
  }
}

/// Builds the complete exported JIT symbol list (runtime functions, trampolines, BSS globals, and rt_clo_* closures);
/// every source passes the skip filter, so no hand-assembled leaf or RW global in a raw-memory namespace is exported.
// local
[[nodiscard]] AlVal xa_air_rt_split_sp(auto s, int64_t i, int64_t n, auto acc) {
  if (i >= n) {
    return al_reverse(acc);
  } else {
    const auto sp = al_string_find(s, " ", i);
    const auto end = al_if((sp < int64_t{0}), [&]() { return n; }, [&]() { return sp; });
    return xa_air_rt_split_sp(s, al_fx_add(end, int64_t{1}), n, al_cons(al_sub(s, i, end), acc));
  }
}

[[nodiscard]] AlVal xa_air_rt_jit_syms_from(auto lmap) {
  const auto bclo = xa_air_rt_bclo_table();
  const auto ts = "_start rt_gc_entry rt_x64_wr_slow rt_call_clo rt_call_clo_vec rt_tail_guard rt_tail_guard_chk rt_b_xa_try rt_unwind_return rt_bad_ret rt_try_catch rt_clone_thread rt_jit_invoke_tramp rt_sb_longjmp rt_sha256_blocks_shani rt_crc32c_hw rt_x64_detect_avx2_fma rt_x64_detect_avx512vl_dq rt_x64_u8_copy_avx512 rt_x64_u8_copy_fast rt_x64_sys_time_ns rt_vdso_clock_fn rt_x64_detect_sse41 rt_x64_detect_sha_ni rt_aead_hw_probe rt_aead_aes128_ecb_hw rt_aead_aes256_ecb_hw rt_aead_aes_ecb_hw rt_aead_aes128_cbcmac_hw rt_aead_aes128_ctr_hw rt_aead_chacha20_block_hw rt_aead_chacha20_xor_hw rt_aead_aes128_gcm_hw rt_aead_aes256_gcm_hw rt_aead_aes128_gcm_fast_hw rt_aead_aes256_gcm_fast_hw rt_aead_chacha20_avx2 rt_aead_chacha20_avx512 rt_aead_aes256_gcm_siv_hw rt_argon2_fill_block_avx512 rt_argon2_fill_block_avx2 rt_sha512_hw_probe rt_sha512_blocks_hw rt_sha512_blocks_avx512 rt_pqc_hw_probe rt_keccak4x_hw rt_keccak1x_hw rt_keccak1x_avx512 rt_keccak1x_absorb_avx512 rt_ntt_avx2 rt_pqmul_avx2 rt_ecc_hw_probe rt_fe25519_mul_hw rt_fe25519_sq_hw rt_p256_mont_mul_hw rt_p256_mont_sq_hw rt_fe25519_add_hw rt_fe25519_sub_hw rt_p256_add_hw rt_p256_sub_hw rt_p256_dbl_hw rt_p256_madd_hw rt_fe25519_ed_dbl_hw rt_fe25519_ed_add_hw rt_ecc_lookup_hw rt_p384_mont_mul_hw rt_p384_mont_sq_hw rt_p384_add_hw rt_p384_sub_hw rt_p384_lookup_hw rt_modexp_hw_probe rt_mont_mul_hw rt_mont_sqr_hw rt_mont_gather_hw rt_mont_rmodn_hw rt_cons_slow rt_f64_xmm0_to_int rt_bytes_notstr rt_err_i64_r0 rt_err_i64_r1 rt_err_i64_r2 rt_err_i64_r3 rt_err_i64_r4 rt_err_i64_r5 rt_err_i64_r6 rt_err_i64_r7 rt_err_i64_r8 rt_err_i64_r9 rt_err_i64_r10 rt_err_i64_r11 rt_err_i64_r12 rt_err_i64_r13 rt_err_i64_r14 rt_err_i64_r15 xa_bss_base rt_static_roots_start rt_val_t rt_val_empty_str rt_user_cli_list rt_cli_call_args rt_static_roots_end rt_str_empty rt_jit_symtab rt_opt_sbworker rt_dyn_roots_head rt_mut_roots_head rt_const_roots_head rt_arena_stack rt_rem_head rt_arena_epoch_gen rt_cli_argc rt_cli_argv rt_cli_envp rt_main_stk_limit rt_const_frozen rt_perm_lock rt_perm_ptr rt_perm_end rt_sym_lock rt_sym_buckets rt_hash_seed rt_semi_size rt_multicore_active rt_weak_swept rt_node_id rt_next_local_id rt_ffi_handle_next_gen rt_actor_lock rt_actor_buckets rt_mon_fl_lock rt_mon_freelist rt_msg_slab_lock rt_msg_slab_head rt_msg_slab_cnt rt_xf_blk_lock rt_xf_blk_head rt_xf_blk_cnt rt_dead_thr_lock rt_dead_thr_head rt_pool_lock rt_pool_inited rt_pool_nworkers rt_pool_wake_seq rt_pool_l0_lock rt_pool_l0_job rt_pool_l0_gen rt_pool_l0_done rt_pool_l0_scratch rt_pool_l0_inline_job rt_pool_l1_lock rt_pool_l1_job rt_pool_l1_done rt_pool_l1_helpers rt_pool_l1_inline_job rt_pool_fut_lock rt_pool_fut_ring rt_pool_fut_head rt_pool_fut_tail rt_peer_lock rt_peer_buckets rt_listen_fd rt_listen_port rt_tcp_conn_cnt rt_remote_pend rt_cpend_next rt_conn_pend rt_hs_next rt_hs_slots rt_ux_fd_lock rt_ux_fd_generation rt_unix_fd_tab rt_shm_generation rt_shm_tab rt_proc_lock rt_proc_generation rt_rl_stdin_poison rt_media_hw_flags rt_proc_tab rt_has_avx2_fma rt_has_f16c rt_has_sse41 rt_has_avx512vl_dq rt_has_sha_ni rt_has_sse42 rt_mmap_tab rt_uring_tab rt_slab_pool rt_bss_str_cache ";
  const auto tg = xa_air_rt_split_sp(ts, int64_t{0}, al_len(ts), nullptr);
  const auto all = xa_append_fast(al_map_keys(lmap), xa_append_fast(tg, al_map_keys(bclo)));
  return xa_air_rt_jit_syms_dedup(xa_air_rt_jit_filter_keys(all, nullptr), AlMap{}, nullptr);
}

/// Returns the full deduplicated JIT runtime symbol table derived from the full merged label map.
[[nodiscard]] AlVal xa_air_rt_jit_syms() {
  return xa_air_rt_jit_syms_from(xa_air_rt_full_fn_lbl_map());
}

/// Exclude closed-entry x64 routines from the JIT address table; only guarded runtime callers may reach them.
[[nodiscard]] AlVal xa_air_rt_jit_syms_x64(auto lmap, auto p) {
  return xa_air_rt_jit_drop_fpre(xa_air_rt_jit_syms_from(lmap), p, nullptr);
}

/// Preserve export ordering while omitting entries that depend on an incoming feature proof.
// local
[[nodiscard]] AlVal xa_air_rt_jit_drop_fpre(auto names, auto p, auto rev) {
  if (al_is_null(names)) {
    return al_reverse(rev);
  } else {
    const auto nm = al_head(names);
    return xa_air_rt_jit_drop_fpre(
      al_tail(names),
      p,
      al_if(al_truthy(xa_sb_get_val(nm, p)), [&]() { return rev; }, [&]() { return al_cons(nm, rev); })
    );
  }
}

/// Tests whether a symbol references any JIT or sandbox runtime entry point or closure.
[[nodiscard]] AlVal xa_air_rt_jit_ref_p(auto sym) {
  return (al_equal(sym, "rt_b_xa_jit_call") ||
    al_equal(sym, "rt_b_xa_jit_sandbox") ||
    al_equal(sym, "rt_b_xa_jit_sandbox_stats") ||
    al_equal(sym, "rt_b_xa_jit_sandbox_isolated") ||
    al_equal(sym, "rt_build_jit_symalist") ||
    al_equal(sym, "rt_clo_xa_jit_call") ||
    al_equal(sym, "rt_clo_xa_jit_sandbox") ||
    al_equal(sym, "rt_clo_xa_jit_sandbox_stats") ||
    al_equal(sym, "rt_clo_xa_jit_sandbox_isolated"));
}

/// Reports whether any symbol in a reference list invokes JIT or sandbox runtime support.
[[nodiscard]] AlVal xa_air_rt_any_jit_ref_p(auto refs) {
  if (al_is_null(refs)) {
    return nullptr;
  } else if (al_truthy(xa_air_rt_jit_ref_p(al_head(refs)))) {
    return true;
  } else {
    return xa_air_rt_any_jit_ref_p(al_tail(refs));
  }
}

/// Tests whether a compiled module defines a JIT compiler entry function (xa-jit-compile*).
[[nodiscard]] AlVal xa_air_rt_jit_fn_name_p(auto nm) {
  return (al_equal(nm, "xa-jit-compile") ||
    al_equal(nm, "xa-jit-compile-sandbox") ||
    al_equal(nm, "xa_jit_compile") ||
    al_equal(nm, "xa_jit_compile_sandbox"));
}

/// Reports whether any function in a module is a JIT compiler entry point.
[[nodiscard]] AlVal xa_air_rt_any_jit_fn_p(auto fns) {
  if (al_is_null(fns)) {
    return nullptr;
  } else if (al_truthy(xa_air_rt_jit_fn_name_p(xa_air_fn_name(al_head(fns))))) {
    return true;
  } else {
    return xa_air_rt_any_jit_fn_p(al_tail(fns));
  }
}

/// Determines whether a lowered module requires the full JIT symbol table and unshaken runtime exports.
[[nodiscard]] AlVal xa_air_rt_mod_uses_jit_p(auto lmod) {
  if (al_is_null(lmod)) {
    return nullptr;
  } else {
    return al_or(
      xa_air_rt_any_jit_fn_p(xa_air_mod_funcs(lmod)),
      [&]() -> AlVal {
        return al_or(
          xa_air_rt_any_jit_ref_p(xa_air_rt_shake_scan_mod_fns(xa_air_mod_funcs(lmod), nullptr)),
          [&]() -> AlVal {
            return xa_air_rt_any_jit_ref_p(xa_air_rt_collect_bclo_refs(lmod, nullptr));
          }
        );
      }
    );
  }
}

/// Filters candidate JIT symbol names to those actually defined in the linked symbol map.
[[nodiscard]] AlVal xa_air_rt_filter_defined_syms(auto syms, auto def_map, auto acc) {
  if (al_is_null(syms)) {
    return al_reverse(acc);
  } else {
    const auto s = al_head(syms);
    return xa_air_rt_filter_defined_syms(
      al_tail(syms),
      def_map,
      al_if(al_is_null(xa_sb_get(s, def_map)), [&]() { return acc; }, [&]() { return al_cons(s, acc); })
    );
  }
}

/// Builds a name-presence map from a list of AIR functions for subset parity assertions.
[[nodiscard]] AlVal xa_air_rt_fn_names_map(auto fns, auto m) {
  if (al_is_null(fns)) {
    return m;
  } else {
    return xa_air_rt_fn_names_map(al_tail(fns), xa_sb_put(xa_air_fn_name(al_head(fns)), true, m));
  }
}

/// True when the string s is an element of the list xs.
[[nodiscard]] AlVal xa_air_rt_m4b_str_in_p(auto s, auto xs) {
  if (al_is_null(xs)) {
    return nullptr;
  } else if (al_equal(al_head(xs), s)) {
    return true;
  } else {
    return xa_air_rt_m4b_str_in_p(s, al_tail(xs));
  }
}

/// Finds a lowered AIR function by exact string name in a module's function list.
[[nodiscard]] AlVal xa_air_rt_find_fn(auto fns, auto nm) {
  if (al_is_null(fns)) {
    return nullptr;
  } else if (al_equal(xa_air_fn_name(al_head(fns)), nm)) {
    return al_head(fns);
  } else {
    return xa_air_rt_find_fn(al_tail(fns), nm);
  }
}

/// Index each named routine once: keep its first position and last definition, and retain unnamed forms in place.
[[nodiscard]] AlVal xa_air_rt_index_routine_groups(auto groups, auto forms, auto by_name, auto order) {
  if (!al_is_null(forms)) {
    const auto f = al_head(forms);
    const auto nm = xa_air_rt_routine_name(f);
    if (al_is_str(nm)) {
      const auto order1 = al_if(al_has(by_name, nm), [&]() { return order; }, [&]() { return al_cons(nm, order); });
      return xa_air_rt_index_routine_groups(groups, al_tail(forms), al_put(by_name, nm, f), order1);
    } else {
      return xa_air_rt_index_routine_groups(
        groups,
        al_tail(forms),
        by_name,
        al_cons(al_cons(nullptr, f), order)
      );
    }
  } else if (al_is_null(groups)) {
    return al_cons(by_name, order);
  } else {
    return xa_air_rt_index_routine_groups(al_tail(groups), al_head(groups), by_name, order);
  }
}

/// Resolve names in declaration order without rescanning earlier waves; boxed unnamed forms bypass lookup.
[[nodiscard]] AlVal xa_air_rt_emit_routine_groups(auto order, auto by_name, auto acc) {
  if (al_is_null(order)) {
    return acc;
  } else {
    const auto item = al_head(order);
    const auto form = al_if(al_is_str(item), [&]() { return al_get(by_name, item); }, [&]() { return al_tail(item); });
    return xa_air_rt_emit_routine_groups(al_tail(order), by_name, al_cons(form, acc));
  }
}

/// Merge raw runtime waves from an empty base in one index pass and one emission pass.
[[nodiscard]] AlVal xa_air_rt_merge_routine_groups_indexed(auto groups) {
  const auto indexed = xa_air_rt_index_routine_groups(groups, nullptr, AlMap{}, nullptr);
  return xa_air_rt_emit_routine_groups(al_tail(indexed), al_head(indexed), nullptr);
}

/// Compute raw runtime reachability, also recording references to non-routine labels for static-data liveness.
/// Tail worklist helper threading the lazy-expansion table cache across indexed raw routines.
// local
[[nodiscard]] AlVal xa_air_rt_raw_worklist_indexed_loop(auto wl, auto visited, auto alias_m, auto body_m, auto target, auto bclo_tbl, auto index, auto cache, auto exp_m) {
  if (al_is_null(wl)) {
    return al_cons(visited, al_cons(exp_m, cache));
  } else {
    const auto sym = al_head(wl);
    const auto rest = al_tail(wl);
    const auto canon = al_if(al_is_str(sym), [&]() { return xa_sb_get_val(sym, alias_m); }, [&]() { return nullptr; });
    const auto key = al_if(al_is_null(canon), [&]() { return sym; }, [&]() { return canon; });
    if ((!al_is_str(key)) || al_truthy(xa_sb_has_p(key, visited))) {
      return xa_air_rt_raw_worklist_indexed_loop(
        rest,
        visited,
        alias_m,
        body_m,
        target,
        bclo_tbl,
        index,
        cache,
        exp_m
      );
    } else {
      const auto visited1 = xa_sb_put(key, true, visited);
      const auto deps = al_if(al_is_null(canon), [&]() { return nullptr; }, [&]() { return xa_air_m4b_tmpl_deps(index, canon, rest); });
      if (al_is_null(canon)) {
        const auto clo = al_if(((al_len(key) >= int64_t{7}) && al_equal(al_sub(key, int64_t{0}, int64_t{7}), "rt_clo_")), [&]() { return xa_sb_get_val(key, bclo_tbl); }, [&]() { return nullptr; });
        const auto next = al_if(al_is_null(clo), [&]() { return xa_air_rt_tramp_deps(key, rest); }, [&]() { return al_cons(al_head(clo), rest); });
        return xa_air_rt_raw_worklist_indexed_loop(
          next,
          visited1,
          alias_m,
          body_m,
          target,
          bclo_tbl,
          index,
          cache,
          exp_m
        );
      } else if (al_truthy(deps)) {
        return xa_air_rt_raw_worklist_indexed_loop(
          al_tail(deps),
          visited1,
          alias_m,
          body_m,
          target,
          bclo_tbl,
          index,
          cache,
          exp_m
        );
      } else {
        const auto raw_body = xa_sb_get_val(canon, body_m);
        const auto b0 = al_if(al_is_pair(raw_body), [&]() { return al_head(raw_body); }, [&]() { return nullptr; });
        if (al_is_pair(b0) && al_eq(al_head(b0), al_sym("xa-lazy-rt"))) {
          const auto ec = xa_air_rt_w1n_expand_lazy_tag_cached(b0, cache);
          const auto ef = al_head(ec);
          const auto r5 = al_tail(al_tail(al_tail(al_tail(al_tail(ef)))));
          const auto eb = al_if((al_is_pair(r5) && al_is_pair(al_head(r5)) && al_eq(al_head(al_head(r5)), al_sym("attrs"))), [&]() { return al_tail(r5); }, [&]() { return r5; });
          const auto next = xa_air_rt_raw_scan_body(eb, target, bclo_tbl, rest);
          return xa_air_rt_raw_worklist_indexed_loop(
            next,
            visited1,
            alias_m,
            body_m,
            target,
            bclo_tbl,
            index,
            al_tail(ec),
            al_if(al_is_null(exp_m), [&]() { return nullptr; }, [&]() { return xa_sb_put(canon, ef, exp_m); })
          );
        } else {
          const auto next = xa_air_rt_raw_scan_body(raw_body, target, bclo_tbl, rest);
          return xa_air_rt_raw_worklist_indexed_loop(
            next,
            visited1,
            alias_m,
            body_m,
            target,
            bclo_tbl,
            index,
            cache,
            exp_m
          );
        }
      }
    }
  }
}

/// Indexed worklist returning `(visited . (exp-m . cache))` so kept lazy routines are never expanded twice.
[[nodiscard]] AlVal xa_air_rt_raw_worklist_indexed_exp(auto wl, auto visited, auto alias_m, auto body_m, auto target, auto bclo_tbl, auto index) {
  return xa_air_rt_raw_worklist_indexed_loop(
    wl,
    visited,
    alias_m,
    body_m,
    target,
    bclo_tbl,
    index,
    nullptr,
    AlMap{}
  );
}

/// Indexed variant of `xa-air-rt-raw-worklist`: uses template deps when available and scans raw bodies otherwise.
[[nodiscard]] AlVal xa_air_rt_raw_worklist_indexed(auto wl, auto visited, auto alias_m, auto body_m, auto target, auto bclo_tbl, auto index) {
  return al_head(xa_air_rt_raw_worklist_indexed_loop(
    wl,
    visited,
    alias_m,
    body_m,
    target,
    bclo_tbl,
    index,
    nullptr,
    nullptr
  ));
}

/// Filter portable data by label; only data referenced by a kept routine needs eager interning in a static ELF.
[[nodiscard]] AlVal xa_air_rt_raw_live_data(auto data, auto visited, auto acc) {
  if (al_is_null(data)) {
    return al_reverse(acc);
  } else {
    const auto item = al_head(data);
    return xa_air_rt_raw_live_data(
      al_tail(data),
      visited,
      al_if(al_truthy(xa_sb_has_p(al_head(item), visited)), [&]() { return al_cons(item, acc); }, [&]() { return acc; })
    );
  }
}

/// Parse only the portable data a static ELF interns eagerly, straight from the flattened data forms: PAL-only labels
/// (pal-m) and labels the reachability walk never recorded are dropped before parsing, keeping the merged order.
/// Keep live data forms in `visited` while skipping unconditionally dropped PAL labels (`pal-m`) and
/// gating `rt_d_ffi_*` diagnostic strings on `rt_ffi_trap_msg` reachability (matching `xa-air-rt-drop-pal-data`).
[[nodiscard]] AlVal xa_air_rt_live_data_forms(auto forms, auto pal_m, auto visited, auto acc) {
  if (al_is_null(forms)) {
    return al_reverse(acc);
  } else {
    const auto f = al_head(forms);
    const auto lbl = al_if((al_is_pair(f) && al_is_pair(al_tail(f))), [&]() { return al_head(al_tail(f)); }, [&]() { return nullptr; });
    if (al_is_str(lbl) &&
      (al_truthy(xa_sb_has_p(lbl, pal_m)) ||
        (!(al_truthy(xa_sb_has_p(lbl, visited)))) ||
        (al_truthy(xa_air_rt_pal_ffi_str_p(lbl)) &&
          (!(al_truthy(xa_sb_has_p("rt_ffi_trap_msg", visited))))))) {
      return xa_air_rt_live_data_forms(al_tail(forms), pal_m, visited, acc);
    } else {
      const auto dr = xa_air_parse_data(f);
      if (al_truthy(xa_air_err_p(dr))) {
        throw std::runtime_error(al_str(al_tail(dr)));
      } else if (al_truthy(xa_sb_has_p(al_head(al_tail(dr)), visited)) &&
        ((!al_truthy(xa_air_rt_pal_ffi_str_p(al_head(al_tail(dr))))) ||
          al_truthy(xa_sb_has_p("rt_ffi_trap_msg", visited)))) {
        return xa_air_rt_live_data_forms(al_tail(forms), pal_m, visited, al_cons(al_tail(dr), acc));
      } else {
        return xa_air_rt_live_data_forms(al_tail(forms), pal_m, visited, acc);
      }
    }
  }
}

/// The program-independent half of `xa-air-rt-live-data-forms` (a fused wave computes it on a worker): every portable
/// data form but the PAL-only ones (pal-m), parsed, each paired with the builtin-closure labels a scan of the record
/// finds, in scan order. Returns ((label kind payload) . closures) pairs in merged order.
[[nodiscard]] AlVal xa_air_rt_static_data_items(auto forms, auto pal_m, auto tbl, auto acc) {
  if (al_is_null(forms)) {
    return al_reverse(acc);
  } else {
    const auto f = al_head(forms);
    const auto lbl = al_if((al_is_pair(f) && al_is_pair(al_tail(f))), [&]() { return al_head(al_tail(f)); }, [&]() { return nullptr; });
    if (al_is_str(lbl) && al_truthy(xa_sb_has_p(lbl, pal_m))) {
      return xa_air_rt_static_data_items(al_tail(forms), pal_m, tbl, acc);
    } else {
      const auto dr = xa_air_parse_data(f);
      if (al_truthy(xa_air_err_p(dr))) {
        throw std::runtime_error(al_str(al_tail(dr)));
      } else {
        return xa_air_rt_static_data_items(
          al_tail(forms),
          pal_m,
          tbl,
          al_cons(al_cons(al_tail(dr), al_reverse(al_tail(xa_air_rt_scan_sexp_bclos(al_list(al_tail(dr)), tbl, AlMap{}, nullptr)))), acc)
        );
      }
    }
  }
}

/// Keep the `xa-air-rt-static-data-items` records whose label the reachability walk recorded (gating `rt_d_ffi_*`
/// strings on `rt_ffi_trap_msg` reachability), in order. Returns (records . per-record-closure-lists).
[[nodiscard]] AlVal xa_air_rt_live_data_items(auto items, auto visited, auto acc, auto bacc) {
  if (al_is_null(items)) {
    return al_cons(al_reverse(acc), al_reverse(bacc));
  } else {
    const auto it = al_head(items);
    const auto lbl = al_head(al_head(it));
    if (al_truthy(xa_sb_has_p(lbl, visited)) &&
      ((!al_truthy(xa_air_rt_pal_ffi_str_p(lbl))) ||
        al_truthy(xa_sb_has_p("rt_ffi_trap_msg", visited)))) {
      return xa_air_rt_live_data_items(
        al_tail(items),
        visited,
        al_cons(al_head(it), acc),
        al_cons(al_tail(it), bacc)
      );
    } else {
      return xa_air_rt_live_data_items(al_tail(items), visited, acc, bacc);
    }
  }
}

/// `xa-air-rt-bclo-refs-from-fn-lists` without a module, for data records whose closures were scanned per record
/// (`data-lists`, in record order): the same first-occurrence merge without walking the payloads again.
[[nodiscard]] AlVal xa_air_rt_bclo_refs_from_lists(auto fn_lists, auto data_lists) {
  const auto r0 = xa_air_rt_merge_fn_bclo_lists(fn_lists, AlMap{}, nullptr);
  const auto r1 = xa_air_rt_merge_fn_bclo_lists(data_lists, al_head(r0), al_tail(r0));
  return al_reverse(al_tail(r1));
}

/// Map routine names (a template-selected runtime carries names) back to their merged lazy forms; forms pass through.
[[nodiscard]] AlVal xa_air_rt_named_forms(auto rforms) {
  if (al_is_null(rforms) || (!al_is_str(al_head(rforms)))) {
    return rforms;
  } else {
    return xa_air_rt_names_to_forms(
      rforms,
      xa_air_rt_index_forms_by_name(xa_air_rt_full_merged_forms_lazy(), AlMap{}),
      nullptr
    );
  }
}

/// Index the merged raw routine forms by routine name.
[[nodiscard]] AlVal xa_air_rt_index_forms_by_name(auto forms, auto m) {
  if (al_is_null(forms)) {
    return m;
  } else {
    const auto nm = xa_air_rt_routine_name(al_head(forms));
    return xa_air_rt_index_forms_by_name(
      al_tail(forms),
      al_if(al_is_str(nm), [&]() { return xa_sb_put(nm, al_head(forms), m); }, [&]() { return m; })
    );
  }
}

/// Look every name up in the form index, raising on a name that is not a runtime routine.
[[nodiscard]] AlVal xa_air_rt_names_to_forms(auto names, auto m, auto acc) {
  if (al_is_null(names)) {
    return al_reverse(acc);
  } else {
    const auto f = xa_sb_get_val(al_head(names), m);
    if (al_is_null(f)) {
      throw std::runtime_error(al_str(al_cat("xa-air-rt: unknown runtime routine ", al_head(names))));
    } else {
      return xa_air_rt_names_to_forms(al_tail(names), m, al_cons(f, acc));
    }
  }
}


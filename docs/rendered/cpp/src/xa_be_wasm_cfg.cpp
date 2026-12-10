// [Alien pure view (cpp) | 79 fns, 0 structs | 1 effectful]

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
inline std::vector<std::string> al_sys_argv() { return {}; }

[[nodiscard]] AlVal xa_be_wasm_scfg_loop_bfs_ps(auto ps, auto wl, auto rpreds, auto body);
[[nodiscard]] AlVal xa_be_wasm_scfg_preds_from_succs(auto i, auto nr, auto succs, auto preds);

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

/// Extract `(list base-var const-off width is-load)` for a fixed-offset `l.load*`/`l.store*`, or `nil`.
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
      return al_list(xa_air_v_op_arg1(bop), xa_air_v_op_arg1(off), xa_be_wasm_mem_width(mty), true);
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
        xa_air_v_op_arg1(bop),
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

/// Push an already-proven-safe i32 address `(wrap(base) + k) mod 2^32` (zero bounds check, exact for all 64-bit bases).
// local
[[nodiscard]] AlVal xa_be_wasm_unchecked_addr(auto base, auto k, auto fx, auto mc, auto acc) {
  const auto r0 = xa_be_wasm_op(base, int64_t{126}, nullptr, fx, mc, acc);
  const auto a1 = xa_obj_wasm_op(int64_t{167}, al_head(r0));
  return al_cons(al_if((k == int64_t{0}), [&]() { return a1; }, [&]() { return xa_obj_wasm_op(int64_t{106}, xa_obj_wasm_i32_const(k, a1)); }), al_tail(r0));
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
    const auto r = xa_be_wasm_unchecked_addr(al_nth(int64_t{0}, rest), xa_air_v_op_arg1(off), fx, mc, acc);
    return al_cons(xa_be_wasm_set(
      xa_air_v_dst_name(d),
      xa_be_wasm_mem_vt(mty),
      fx,
      xa_be_wasm_load_ty(mty, al_head(r))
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
    const auto r0 = xa_be_wasm_unchecked_addr(al_nth(int64_t{0}, rest), xa_air_v_op_arg1(off), fx, mc, acc);
    const auto r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), nullptr, fx, al_tail(r0), al_head(r0));
    return al_cons(xa_be_wasm_store_ty(mty, al_head(r1)), al_tail(r1));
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

/// Optimized `l.loadx` lowering: inlines biased indexed bounds checks inside hot non-compact loops.
[[nodiscard]] AlVal xa_be_wasm_emit_loadx_opt(auto ins, auto bi, auto fx, auto mc, auto acc) {
  if (!(al_truthy(xa_be_wasm_inline_mem_p(bi, fx, mc)))) {
    return xa_be_wasm_emit_loadx_diet(ins, fx, mc, acc);
  } else {
    const auto args = xa_air_inst_args(ins);
    const auto ty = xa_be_wasm_imm_type(args);
    const auto rest = al_if(al_is_null(ty), [&]() { return args; }, [&]() { return al_tail(args); });
    const auto d = al_head(xa_air_inst_dsts(ins));
    const auto mty = al_if(al_is_null(ty), [&]() { return xa_be_wasm_tyname(xa_air_v_dst_type(d)); }, [&]() { return ty; });
    const auto off = al_if((xa_list_len(rest) >= int64_t{4}), [&]() { return al_nth(int64_t{3}, rest); }, [&]() { return al_list(al_sym("imm-i"), int64_t{0}); });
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
  }
}

/// Optimized `l.storex` lowering: inlines biased indexed bounds checks inside hot non-compact loops.
[[nodiscard]] AlVal xa_be_wasm_emit_storex_opt(auto ins, auto bi, auto fx, auto mc, auto acc) {
  if (!(al_truthy(xa_be_wasm_inline_mem_p(bi, fx, mc)))) {
    return xa_be_wasm_emit_storex_diet(ins, fx, mc, acc);
  } else {
    const auto args = xa_air_inst_args(ins);
    const auto ty = xa_be_wasm_imm_type(args);
    const auto rest = al_if(al_is_null(ty), [&]() { return args; }, [&]() { return al_tail(args); });
    const auto n = xa_list_len(rest);
    const auto vop = al_nth(al_fx_sub(n, int64_t{1}), rest);
    const auto off = al_if((n >= int64_t{5}), [&]() { return al_nth(int64_t{3}, rest); }, [&]() { return al_list(al_sym("imm-i"), int64_t{0}); });
    const auto mty = al_if(al_is_null(ty), [&]() { return xa_be_wasm_opty(vop, fx); }, [&]() { return ty; });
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


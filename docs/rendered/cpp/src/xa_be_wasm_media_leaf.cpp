// [Alien pure view (cpp) | 39 fns, 0 structs | 1 effectful]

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
template <typename... Args> inline std::string al_cat(const Args&... args) {
  std::string out;
  (out.append(al_str(args)), ...);
  return out;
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
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline AlVal al_print(const AlVal&) { return nullptr; }

[[nodiscard]] AlVal xa_be_wasm_diet_blks_call_p(auto blks, auto bi, auto nb, auto callee);
[[nodiscard]] AlVal xa_be_wasm_diet_insts_call_p(auto insts, auto i, auto ni, auto callee);

/// Emit a 0xFD-prefixed SIMD128 memory instruction with `(align, offset)` memarg.
// local
[[nodiscard]] AlVal xa_r4w_vmem(auto sub, auto align, auto off, auto acc) {
  return xa_obj_wasm_uleb(off, xa_obj_wasm_uleb(align, xa_obj_wasm_simd(sub, acc)));
}

/// Emit `v128.load align=0 offset=off`.
// local
[[nodiscard]] AlVal xa_r4w_vld(auto off, auto acc) {
  return xa_r4w_vmem(int64_t{0}, int64_t{0}, off, acc);
}

/// Emit `v128.store align=0 offset=off`.
// local
[[nodiscard]] AlVal xa_r4w_vst(auto off, auto acc) {
  return xa_r4w_vmem(int64_t{11}, int64_t{0}, off, acc);
}

/// Emit `i8x16.shuffle` with 16 lane-index immediate bytes.
// local
[[nodiscard]] AlVal xa_r4w_shuf(auto lanes, auto acc) {
  return xa_obj_wasm_simd_bytes(int64_t{13}, lanes, acc);
}

/// Emit `v128.const` with 16 raw immediate bytes.
// local
[[nodiscard]] AlVal xa_r4w_vconst(auto bs, auto acc) {
  return xa_obj_wasm_simd_bytes(int64_t{12}, bs, acc);
}

/// Emit `v128.const` all-zero vector.
// local
[[nodiscard]] AlVal xa_r4w_vzero(auto acc) {
  return xa_r4w_vconst(
    sexp(
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0}
    ),
    acc
  );
}

/// Emit `local.set dst (i32.wrap_i64 (local.get src))`.
// local
[[nodiscard]] AlVal xa_r4w_wrap(auto src, auto dst, auto acc) {
  return xa_be_wasm_asm(acc, lget(src), op(int64_t{167}), lset(dst));
}

/// Emit `local.set loc (i32.add (local.get loc) (i32.const imm))`.
// local
[[nodiscard]] AlVal xa_r4w_add32(auto loc, auto imm, auto acc) {
  return xa_be_wasm_asm(acc, lget(loc), i32(imm), op(int64_t{106}), lset(loc));
}

/// Emit `if ((local.tee loc (i32.sub (local.get loc) step)) > 0) br_if 0`.
// local
[[nodiscard]] AlVal xa_r4w_loop_dec(auto loc, auto step, auto acc) {
  return xa_be_wasm_asm(
    acc,
    lget(loc),
    i32(step),
    op(int64_t{107}),
    ltee(loc),
    i32(int64_t{0}),
    op(int64_t{74}),
    xa_obj_wasm_br_if(int64_t{0})
  );
}

/// Emit a list of `n` repeated valtype bytes onto `acc`.
// local
[[nodiscard]] AlVal xa_r4w_rep(auto n, auto vt, auto acc) {
  if (n <= int64_t{0}) {
    return acc;
  } else {
    return xa_r4w_rep(al_fx_sub(n, int64_t{1}), vt, al_cons(vt, acc));
  }
}

/// Emit one 16B/iter SIMD128 byte-op loop for `rt_r4_byte_op_hw` (locals: 6=dp, 7=ap, 8=bp, 9=rem, 11=va, 12=vb, 13=vone).
// local
[[nodiscard]] AlVal xa_r4w_byte_op_loop(auto kind, auto acc) {
  const auto a0 = xa_be_wasm_asm(
    acc,
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{6}),
    lget(int64_t{7}),
    xa_r4w_vld(int64_t{0}),
    lget(int64_t{8}),
    xa_r4w_vld(int64_t{0})
  );
  const auto a1 = [&]() -> AlVal {
    if (kind == int64_t{0}) {
      return xa_obj_wasm_simd(int64_t{110}, a0);
    } else if (kind == int64_t{1}) {
      return xa_obj_wasm_simd(int64_t{113}, a0);
    } else if (kind == int64_t{2}) {
      return xa_be_wasm_asm(
        a0,
        lset(int64_t{12}),
        lset(int64_t{11}),
        lget(int64_t{11}),
        lget(int64_t{12}),
        xa_obj_wasm_simd(int64_t{123}),
        lget(int64_t{11}),
        lget(int64_t{12}),
        xa_obj_wasm_simd(int64_t{81}),
        lget(int64_t{13}),
        xa_obj_wasm_simd(int64_t{78}),
        xa_obj_wasm_simd(int64_t{113})
      );
    } else if (kind == int64_t{3}) {
      return xa_be_wasm_asm(
        a0,
        lset(int64_t{12}),
        lset(int64_t{11}),
        lget(int64_t{11}),
        lget(int64_t{12}),
        xa_obj_wasm_simd(int64_t{121}),
        lget(int64_t{11}),
        lget(int64_t{12}),
        xa_obj_wasm_simd(int64_t{119}),
        xa_obj_wasm_simd(int64_t{113})
      );
    } else if (kind == int64_t{4}) {
      return xa_obj_wasm_simd(int64_t{119}, a0);
    } else {
      return xa_obj_wasm_simd(int64_t{121}, a0);
    }
  }();
  return xa_be_wasm_asm(
    a1,
    xa_r4w_vst(int64_t{0}),
    xa_r4w_add32(int64_t{6}, int64_t{16}),
    xa_r4w_add32(int64_t{7}, int64_t{16}),
    xa_r4w_add32(int64_t{8}, int64_t{16}),
    xa_r4w_loop_dec(int64_t{9}, int64_t{16}),
    end()
  );
}

/// Emit `rt_r4_byte_op_hw(op, dst, a, b, cnt16, mode) -> 0` using 16B/iter SIMD128 ops 0..5.
// local
[[nodiscard]] AlVal xa_r4w_byte_op_rec() {
  const auto body = xa_be_wasm_asm(
    nullptr,
    xa_r4w_wrap(int64_t{1}, int64_t{6}),
    xa_r4w_wrap(int64_t{2}, int64_t{7}),
    xa_r4w_wrap(int64_t{3}, int64_t{8}),
    xa_r4w_wrap(int64_t{4}, int64_t{9}),
    xa_r4w_wrap(int64_t{0}, int64_t{10}),
    lget(int64_t{10}),
    op(int64_t{69}),
    if_(int64_t{64}),
    xa_r4w_byte_op_loop(int64_t{0}),
    else_(),
    lget(int64_t{10}),
    i32(int64_t{1}),
    op(int64_t{70}),
    if_(int64_t{64}),
    xa_r4w_byte_op_loop(int64_t{1}),
    else_(),
    lget(int64_t{10}),
    i32(int64_t{2}),
    op(int64_t{70}),
    if_(int64_t{64}),
    i32(int64_t{1}),
    xa_obj_wasm_simd(int64_t{15}),
    lset(int64_t{13}),
    xa_r4w_byte_op_loop(int64_t{2}),
    else_(),
    lget(int64_t{10}),
    i32(int64_t{3}),
    op(int64_t{70}),
    if_(int64_t{64}),
    xa_r4w_byte_op_loop(int64_t{3}),
    else_(),
    lget(int64_t{10}),
    i32(int64_t{4}),
    op(int64_t{70}),
    if_(int64_t{64}),
    xa_r4w_byte_op_loop(int64_t{4}),
    else_(),
    xa_r4w_byte_op_loop(int64_t{5}),
    end(),
    end(),
    end(),
    end(),
    end(),
    i64(int64_t{0})
  );
  return al_list(
    "rt_r4_byte_op_hw",
    xa_r4w_rep(int64_t{6}, int64_t{126}, nullptr),
    al_list(int64_t{126}),
    al_list(
      int64_t{127},
      int64_t{127},
      int64_t{127},
      int64_t{127},
      int64_t{127},
      int64_t{123},
      int64_t{123},
      int64_t{123}
    ),
    body
  );
}

/// Pack one 3-bit swizzle lane `k` (0..3) from local 7 (`perm`) into locals 9 (`idx4`) and 10 (`or4`).
// local
[[nodiscard]] AlVal xa_r4w_swizzle_lane(auto k, auto acc) {
  const auto sh = al_fx_mul(k, int64_t{3});
  const auto bsh = al_fx_mul(k, int64_t{8});
  return xa_be_wasm_asm(
    acc,
    lget(int64_t{7}),
    i32(sh),
    op(int64_t{118}),
    i32(int64_t{7}),
    op(int64_t{113}),
    ltee(int64_t{11}),
    i32(int64_t{4}),
    op(int64_t{72}),
    if_(int64_t{127}),
    lget(int64_t{11}),
    else_(),
    i32(int64_t{255}),
    end(),
    i32(bsh),
    op(int64_t{116}),
    lget(int64_t{9}),
    op(int64_t{114}),
    lset(int64_t{9}),
    lget(int64_t{11}),
    i32(int64_t{5}),
    op(int64_t{70}),
    if_(int64_t{64}),
    lget(int64_t{10}),
    i32(int64_t{255}),
    i32(bsh),
    op(int64_t{116}),
    op(int64_t{114}),
    lset(int64_t{10}),
    end()
  );
}

/// Emit `rt_r4_swizzle4_hw(dst, src, perm, cnt_px4, mode) -> 0` using `i8x16.swizzle` + `v128.or` at 4 px/iter.
// local
[[nodiscard]] AlVal xa_r4w_swizzle4_rec() {
  const auto body = xa_be_wasm_asm(
    nullptr,
    xa_r4w_wrap(int64_t{0}, int64_t{5}),
    xa_r4w_wrap(int64_t{1}, int64_t{6}),
    xa_r4w_wrap(int64_t{2}, int64_t{7}),
    xa_r4w_wrap(int64_t{3}, int64_t{8}),
    xa_r4w_swizzle_lane(int64_t{0}),
    xa_r4w_swizzle_lane(int64_t{1}),
    xa_r4w_swizzle_lane(int64_t{2}),
    xa_r4w_swizzle_lane(int64_t{3}),
    lget(int64_t{9}),
    xa_obj_wasm_simd(int64_t{17}),
    xa_r4w_vconst(
      sexp(
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{4},
        int64_t{4},
        int64_t{4},
        int64_t{4},
        int64_t{8},
        int64_t{8},
        int64_t{8},
        int64_t{8},
        int64_t{12},
        int64_t{12},
        int64_t{12},
        int64_t{12}
      )
    ),
    xa_obj_wasm_simd(int64_t{112}),
    lset(int64_t{12}),
    lget(int64_t{10}),
    xa_obj_wasm_simd(int64_t{17}),
    lset(int64_t{13}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{5}),
    lget(int64_t{6}),
    xa_r4w_vld(int64_t{0}),
    lget(int64_t{12}),
    xa_obj_wasm_simd(int64_t{14}),
    lget(int64_t{13}),
    xa_obj_wasm_simd(int64_t{80}),
    xa_r4w_vst(int64_t{0}),
    xa_r4w_add32(int64_t{5}, int64_t{16}),
    xa_r4w_add32(int64_t{6}, int64_t{16}),
    xa_r4w_loop_dec(int64_t{8}, int64_t{4}),
    end(),
    i64(int64_t{0})
  );
  return al_list(
    "rt_r4_swizzle4_hw",
    xa_r4w_rep(int64_t{5}, int64_t{126}, nullptr),
    al_list(int64_t{126}),
    al_list(
      int64_t{127},
      int64_t{127},
      int64_t{127},
      int64_t{127},
      int64_t{127},
      int64_t{127},
      int64_t{127},
      int64_t{123},
      int64_t{123}
    ),
    body
  );
}

/// Emit the 2-channel 16-pixel deinterleave loop onto `acc` (6=d0, 7=d1, 10=sp, 11=rem, 14=v0, 15=v1).
// local
[[nodiscard]] AlVal xa_r4w_deint2_loop(auto acc) {
  return xa_be_wasm_asm(
    acc,
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{10}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{14}),
    lget(int64_t{10}),
    xa_r4w_vld(int64_t{16}),
    lset(int64_t{15}),
    lget(int64_t{6}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{2},
        int64_t{4},
        int64_t{6},
        int64_t{8},
        int64_t{10},
        int64_t{12},
        int64_t{14},
        int64_t{16},
        int64_t{18},
        int64_t{20},
        int64_t{22},
        int64_t{24},
        int64_t{26},
        int64_t{28},
        int64_t{30}
      )
    ),
    xa_r4w_vst(int64_t{0}),
    lget(int64_t{7}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(
      sexp(
        int64_t{1},
        int64_t{3},
        int64_t{5},
        int64_t{7},
        int64_t{9},
        int64_t{11},
        int64_t{13},
        int64_t{15},
        int64_t{17},
        int64_t{19},
        int64_t{21},
        int64_t{23},
        int64_t{25},
        int64_t{27},
        int64_t{29},
        int64_t{31}
      )
    ),
    xa_r4w_vst(int64_t{0}),
    xa_r4w_add32(int64_t{6}, int64_t{16}),
    xa_r4w_add32(int64_t{7}, int64_t{16}),
    xa_r4w_add32(int64_t{10}, int64_t{32}),
    xa_r4w_loop_dec(int64_t{11}, int64_t{16}),
    end()
  );
}

/// Emit the 3-channel 16-pixel deinterleave loop onto `acc` (6..8=d0..d2, 10=sp, 11=rem, 14..16=v0..v2).
// local
[[nodiscard]] AlVal xa_r4w_deint3_loop(auto acc) {
  return xa_be_wasm_asm(
    acc,
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{10}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{14}),
    lget(int64_t{10}),
    xa_r4w_vld(int64_t{16}),
    lset(int64_t{15}),
    lget(int64_t{10}),
    xa_r4w_vld(int64_t{32}),
    lset(int64_t{16}),
    lget(int64_t{6}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{3},
        int64_t{6},
        int64_t{9},
        int64_t{12},
        int64_t{15},
        int64_t{18},
        int64_t{21},
        int64_t{24},
        int64_t{27},
        int64_t{30},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0}
      )
    ),
    lget(int64_t{16}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{1},
        int64_t{2},
        int64_t{3},
        int64_t{4},
        int64_t{5},
        int64_t{6},
        int64_t{7},
        int64_t{8},
        int64_t{9},
        int64_t{10},
        int64_t{17},
        int64_t{20},
        int64_t{23},
        int64_t{26},
        int64_t{29}
      )
    ),
    xa_r4w_vst(int64_t{0}),
    lget(int64_t{7}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(
      sexp(
        int64_t{1},
        int64_t{4},
        int64_t{7},
        int64_t{10},
        int64_t{13},
        int64_t{16},
        int64_t{19},
        int64_t{22},
        int64_t{25},
        int64_t{28},
        int64_t{31},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0}
      )
    ),
    lget(int64_t{16}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{1},
        int64_t{2},
        int64_t{3},
        int64_t{4},
        int64_t{5},
        int64_t{6},
        int64_t{7},
        int64_t{8},
        int64_t{9},
        int64_t{10},
        int64_t{18},
        int64_t{21},
        int64_t{24},
        int64_t{27},
        int64_t{30}
      )
    ),
    xa_r4w_vst(int64_t{0}),
    lget(int64_t{8}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(
      sexp(
        int64_t{2},
        int64_t{5},
        int64_t{8},
        int64_t{11},
        int64_t{14},
        int64_t{17},
        int64_t{20},
        int64_t{23},
        int64_t{26},
        int64_t{29},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0}
      )
    ),
    lget(int64_t{16}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{1},
        int64_t{2},
        int64_t{3},
        int64_t{4},
        int64_t{5},
        int64_t{6},
        int64_t{7},
        int64_t{8},
        int64_t{9},
        int64_t{16},
        int64_t{19},
        int64_t{22},
        int64_t{25},
        int64_t{28},
        int64_t{31}
      )
    ),
    xa_r4w_vst(int64_t{0}),
    xa_r4w_add32(int64_t{6}, int64_t{16}),
    xa_r4w_add32(int64_t{7}, int64_t{16}),
    xa_r4w_add32(int64_t{8}, int64_t{16}),
    xa_r4w_add32(int64_t{10}, int64_t{48}),
    xa_r4w_loop_dec(int64_t{11}, int64_t{16}),
    end()
  );
}

/// Emit the 4-channel 16-pixel deinterleave loop onto `acc` (6..9=d0..d3, 10=sp, 11=rem, 14..21=v0..v3,t0..t3).
// local
[[nodiscard]] AlVal xa_r4w_deint4_loop(auto acc) {
  const auto lo8 = sexp(
    int64_t{0},
    int64_t{1},
    int64_t{2},
    int64_t{3},
    int64_t{4},
    int64_t{5},
    int64_t{6},
    int64_t{7},
    int64_t{16},
    int64_t{17},
    int64_t{18},
    int64_t{19},
    int64_t{20},
    int64_t{21},
    int64_t{22},
    int64_t{23}
  );
  const auto hi8 = sexp(
    int64_t{8},
    int64_t{9},
    int64_t{10},
    int64_t{11},
    int64_t{12},
    int64_t{13},
    int64_t{14},
    int64_t{15},
    int64_t{24},
    int64_t{25},
    int64_t{26},
    int64_t{27},
    int64_t{28},
    int64_t{29},
    int64_t{30},
    int64_t{31}
  );
  const auto g01 = sexp(
    int64_t{0},
    int64_t{4},
    int64_t{8},
    int64_t{12},
    int64_t{16},
    int64_t{20},
    int64_t{24},
    int64_t{28},
    int64_t{1},
    int64_t{5},
    int64_t{9},
    int64_t{13},
    int64_t{17},
    int64_t{21},
    int64_t{25},
    int64_t{29}
  );
  const auto g23 = sexp(
    int64_t{2},
    int64_t{6},
    int64_t{10},
    int64_t{14},
    int64_t{18},
    int64_t{22},
    int64_t{26},
    int64_t{30},
    int64_t{3},
    int64_t{7},
    int64_t{11},
    int64_t{15},
    int64_t{19},
    int64_t{23},
    int64_t{27},
    int64_t{31}
  );
  return xa_be_wasm_asm(
    acc,
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{10}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{14}),
    lget(int64_t{10}),
    xa_r4w_vld(int64_t{16}),
    lset(int64_t{15}),
    lget(int64_t{10}),
    xa_r4w_vld(int64_t{32}),
    lset(int64_t{16}),
    lget(int64_t{10}),
    xa_r4w_vld(int64_t{48}),
    lset(int64_t{17}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(g01),
    lset(int64_t{18}),
    lget(int64_t{16}),
    lget(int64_t{17}),
    xa_r4w_shuf(g01),
    lset(int64_t{19}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(g23),
    lset(int64_t{20}),
    lget(int64_t{16}),
    lget(int64_t{17}),
    xa_r4w_shuf(g23),
    lset(int64_t{21}),
    lget(int64_t{6}),
    lget(int64_t{18}),
    lget(int64_t{19}),
    xa_r4w_shuf(lo8),
    xa_r4w_vst(int64_t{0}),
    lget(int64_t{7}),
    lget(int64_t{18}),
    lget(int64_t{19}),
    xa_r4w_shuf(hi8),
    xa_r4w_vst(int64_t{0}),
    lget(int64_t{8}),
    lget(int64_t{20}),
    lget(int64_t{21}),
    xa_r4w_shuf(lo8),
    xa_r4w_vst(int64_t{0}),
    lget(int64_t{9}),
    lget(int64_t{20}),
    lget(int64_t{21}),
    xa_r4w_shuf(hi8),
    xa_r4w_vst(int64_t{0}),
    xa_r4w_add32(int64_t{6}, int64_t{16}),
    xa_r4w_add32(int64_t{7}, int64_t{16}),
    xa_r4w_add32(int64_t{8}, int64_t{16}),
    xa_r4w_add32(int64_t{9}, int64_t{16}),
    xa_r4w_add32(int64_t{10}, int64_t{64}),
    xa_r4w_loop_dec(int64_t{11}, int64_t{16}),
    end()
  );
}

/// Emit `rt_r4_deinterleave_hw(dst, dstr, src, ch, cnt16, mode) -> 0` using `i8x16.shuffle` at 16 px/iter.
// local
[[nodiscard]] AlVal xa_r4w_deinterleave_rec() {
  const auto body = xa_be_wasm_asm(
    nullptr,
    xa_r4w_wrap(int64_t{0}, int64_t{6}),
    xa_r4w_wrap(int64_t{1}, int64_t{13}),
    xa_r4w_wrap(int64_t{2}, int64_t{10}),
    xa_r4w_wrap(int64_t{3}, int64_t{12}),
    xa_r4w_wrap(int64_t{4}, int64_t{11}),
    lget(int64_t{6}),
    lget(int64_t{13}),
    op(int64_t{106}),
    ltee(int64_t{7}),
    lget(int64_t{13}),
    op(int64_t{106}),
    ltee(int64_t{8}),
    lget(int64_t{13}),
    op(int64_t{106}),
    lset(int64_t{9}),
    lget(int64_t{12}),
    i32(int64_t{2}),
    op(int64_t{70}),
    if_(int64_t{64}),
    xa_r4w_deint2_loop(),
    else_(),
    lget(int64_t{12}),
    i32(int64_t{3}),
    op(int64_t{70}),
    if_(int64_t{64}),
    xa_r4w_deint3_loop(),
    else_(),
    xa_r4w_deint4_loop(),
    end(),
    end(),
    i64(int64_t{0})
  );
  return al_list(
    "rt_r4_deinterleave_hw",
    xa_r4w_rep(int64_t{6}, int64_t{126}, nullptr),
    al_list(int64_t{126}),
    xa_r4w_rep(int64_t{8}, int64_t{127}, xa_r4w_rep(int64_t{8}, int64_t{123}, nullptr)),
    body
  );
}

/// Emit the 2-channel 16-pixel interleave loop onto `acc` (6=dp, 7=s0, 8=s1, 11=rem, 14=c0, 15=c1).
// local
[[nodiscard]] AlVal xa_r4w_int2_loop(auto acc) {
  return xa_be_wasm_asm(
    acc,
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{7}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{14}),
    lget(int64_t{8}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{15}),
    lget(int64_t{6}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{16},
        int64_t{1},
        int64_t{17},
        int64_t{2},
        int64_t{18},
        int64_t{3},
        int64_t{19},
        int64_t{4},
        int64_t{20},
        int64_t{5},
        int64_t{21},
        int64_t{6},
        int64_t{22},
        int64_t{7},
        int64_t{23}
      )
    ),
    xa_r4w_vst(int64_t{0}),
    lget(int64_t{6}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(
      sexp(
        int64_t{8},
        int64_t{24},
        int64_t{9},
        int64_t{25},
        int64_t{10},
        int64_t{26},
        int64_t{11},
        int64_t{27},
        int64_t{12},
        int64_t{28},
        int64_t{13},
        int64_t{29},
        int64_t{14},
        int64_t{30},
        int64_t{15},
        int64_t{31}
      )
    ),
    xa_r4w_vst(int64_t{16}),
    xa_r4w_add32(int64_t{6}, int64_t{32}),
    xa_r4w_add32(int64_t{7}, int64_t{16}),
    xa_r4w_add32(int64_t{8}, int64_t{16}),
    xa_r4w_loop_dec(int64_t{11}, int64_t{16}),
    end()
  );
}

/// Emit the 3-channel 16-pixel interleave loop onto `acc` (6=dp, 7..9=s0..s2, 11=rem, 14..16=c0..c2).
// local
[[nodiscard]] AlVal xa_r4w_int3_loop(auto acc) {
  return xa_be_wasm_asm(
    acc,
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{7}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{14}),
    lget(int64_t{8}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{15}),
    lget(int64_t{9}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{16}),
    lget(int64_t{6}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{16},
        int64_t{0},
        int64_t{1},
        int64_t{17},
        int64_t{0},
        int64_t{2},
        int64_t{18},
        int64_t{0},
        int64_t{3},
        int64_t{19},
        int64_t{0},
        int64_t{4},
        int64_t{20},
        int64_t{0},
        int64_t{5}
      )
    ),
    lget(int64_t{16}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{1},
        int64_t{16},
        int64_t{3},
        int64_t{4},
        int64_t{17},
        int64_t{6},
        int64_t{7},
        int64_t{18},
        int64_t{9},
        int64_t{10},
        int64_t{19},
        int64_t{12},
        int64_t{13},
        int64_t{20},
        int64_t{15}
      )
    ),
    xa_r4w_vst(int64_t{0}),
    lget(int64_t{6}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(
      sexp(
        int64_t{21},
        int64_t{0},
        int64_t{6},
        int64_t{22},
        int64_t{0},
        int64_t{7},
        int64_t{23},
        int64_t{0},
        int64_t{8},
        int64_t{24},
        int64_t{0},
        int64_t{9},
        int64_t{25},
        int64_t{0},
        int64_t{10},
        int64_t{26}
      )
    ),
    lget(int64_t{16}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{21},
        int64_t{2},
        int64_t{3},
        int64_t{22},
        int64_t{5},
        int64_t{6},
        int64_t{23},
        int64_t{8},
        int64_t{9},
        int64_t{24},
        int64_t{11},
        int64_t{12},
        int64_t{25},
        int64_t{14},
        int64_t{15}
      )
    ),
    xa_r4w_vst(int64_t{16}),
    lget(int64_t{6}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{11},
        int64_t{27},
        int64_t{0},
        int64_t{12},
        int64_t{28},
        int64_t{0},
        int64_t{13},
        int64_t{29},
        int64_t{0},
        int64_t{14},
        int64_t{30},
        int64_t{0},
        int64_t{15},
        int64_t{31},
        int64_t{0}
      )
    ),
    lget(int64_t{16}),
    xa_r4w_shuf(
      sexp(
        int64_t{26},
        int64_t{1},
        int64_t{2},
        int64_t{27},
        int64_t{4},
        int64_t{5},
        int64_t{28},
        int64_t{7},
        int64_t{8},
        int64_t{29},
        int64_t{10},
        int64_t{11},
        int64_t{30},
        int64_t{13},
        int64_t{14},
        int64_t{31}
      )
    ),
    xa_r4w_vst(int64_t{32}),
    xa_r4w_add32(int64_t{6}, int64_t{48}),
    xa_r4w_add32(int64_t{7}, int64_t{16}),
    xa_r4w_add32(int64_t{8}, int64_t{16}),
    xa_r4w_add32(int64_t{9}, int64_t{16}),
    xa_r4w_loop_dec(int64_t{11}, int64_t{16}),
    end()
  );
}

/// Emit the 4-channel 16-pixel interleave loop onto `acc` (6=dp, 7..10=s0..s3, 11=rem, 14..21=c0..c3,t0..t3).
// local
[[nodiscard]] AlVal xa_r4w_int4_loop(auto acc) {
  const auto z0 = sexp(
    int64_t{0},
    int64_t{16},
    int64_t{1},
    int64_t{17},
    int64_t{2},
    int64_t{18},
    int64_t{3},
    int64_t{19},
    int64_t{4},
    int64_t{20},
    int64_t{5},
    int64_t{21},
    int64_t{6},
    int64_t{22},
    int64_t{7},
    int64_t{23}
  );
  const auto z1 = sexp(
    int64_t{8},
    int64_t{24},
    int64_t{9},
    int64_t{25},
    int64_t{10},
    int64_t{26},
    int64_t{11},
    int64_t{27},
    int64_t{12},
    int64_t{28},
    int64_t{13},
    int64_t{29},
    int64_t{14},
    int64_t{30},
    int64_t{15},
    int64_t{31}
  );
  const auto w0 = sexp(
    int64_t{0},
    int64_t{1},
    int64_t{16},
    int64_t{17},
    int64_t{2},
    int64_t{3},
    int64_t{18},
    int64_t{19},
    int64_t{4},
    int64_t{5},
    int64_t{20},
    int64_t{21},
    int64_t{6},
    int64_t{7},
    int64_t{22},
    int64_t{23}
  );
  const auto w1 = sexp(
    int64_t{8},
    int64_t{9},
    int64_t{24},
    int64_t{25},
    int64_t{10},
    int64_t{11},
    int64_t{26},
    int64_t{27},
    int64_t{12},
    int64_t{13},
    int64_t{28},
    int64_t{29},
    int64_t{14},
    int64_t{15},
    int64_t{30},
    int64_t{31}
  );
  return xa_be_wasm_asm(
    acc,
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{7}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{14}),
    lget(int64_t{8}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{15}),
    lget(int64_t{9}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{16}),
    lget(int64_t{10}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{17}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(z0),
    lset(int64_t{18}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(z1),
    lset(int64_t{19}),
    lget(int64_t{16}),
    lget(int64_t{17}),
    xa_r4w_shuf(z0),
    lset(int64_t{20}),
    lget(int64_t{16}),
    lget(int64_t{17}),
    xa_r4w_shuf(z1),
    lset(int64_t{21}),
    lget(int64_t{6}),
    lget(int64_t{18}),
    lget(int64_t{20}),
    xa_r4w_shuf(w0),
    xa_r4w_vst(int64_t{0}),
    lget(int64_t{6}),
    lget(int64_t{18}),
    lget(int64_t{20}),
    xa_r4w_shuf(w1),
    xa_r4w_vst(int64_t{16}),
    lget(int64_t{6}),
    lget(int64_t{19}),
    lget(int64_t{21}),
    xa_r4w_shuf(w0),
    xa_r4w_vst(int64_t{32}),
    lget(int64_t{6}),
    lget(int64_t{19}),
    lget(int64_t{21}),
    xa_r4w_shuf(w1),
    xa_r4w_vst(int64_t{48}),
    xa_r4w_add32(int64_t{6}, int64_t{64}),
    xa_r4w_add32(int64_t{7}, int64_t{16}),
    xa_r4w_add32(int64_t{8}, int64_t{16}),
    xa_r4w_add32(int64_t{9}, int64_t{16}),
    xa_r4w_add32(int64_t{10}, int64_t{16}),
    xa_r4w_loop_dec(int64_t{11}, int64_t{16}),
    end()
  );
}

/// Emit `rt_r4_interleave_hw(dst, src, sstr, ch, cnt16, mode) -> 0` using `i8x16.shuffle` at 16 px/iter.
// local
[[nodiscard]] AlVal xa_r4w_interleave_rec() {
  const auto body = xa_be_wasm_asm(
    nullptr,
    xa_r4w_wrap(int64_t{0}, int64_t{6}),
    xa_r4w_wrap(int64_t{1}, int64_t{7}),
    xa_r4w_wrap(int64_t{2}, int64_t{13}),
    xa_r4w_wrap(int64_t{3}, int64_t{12}),
    xa_r4w_wrap(int64_t{4}, int64_t{11}),
    lget(int64_t{7}),
    lget(int64_t{13}),
    op(int64_t{106}),
    ltee(int64_t{8}),
    lget(int64_t{13}),
    op(int64_t{106}),
    ltee(int64_t{9}),
    lget(int64_t{13}),
    op(int64_t{106}),
    lset(int64_t{10}),
    lget(int64_t{12}),
    i32(int64_t{2}),
    op(int64_t{70}),
    if_(int64_t{64}),
    xa_r4w_int2_loop(),
    else_(),
    lget(int64_t{12}),
    i32(int64_t{3}),
    op(int64_t{70}),
    if_(int64_t{64}),
    xa_r4w_int3_loop(),
    else_(),
    xa_r4w_int4_loop(),
    end(),
    end(),
    i64(int64_t{0})
  );
  return al_list(
    "rt_r4_interleave_hw",
    xa_r4w_rep(int64_t{6}, int64_t{126}, nullptr),
    al_list(int64_t{126}),
    xa_r4w_rep(int64_t{8}, int64_t{127}, xa_r4w_rep(int64_t{8}, int64_t{123}, nullptr)),
    body
  );
}

/// Emit the 7-stride 16B lane loader for `rt_r4_macc_u8_hw` (12=cur_p, 13=stk, 23=v, 27=t0, 28=t1).
// local
[[nodiscard]] AlVal xa_r4w_macc_load(auto acc) {
  return xa_be_wasm_asm(
    acc,
    lget(int64_t{13}),
    i32(int64_t{1}),
    op(int64_t{70}),
    if_(int64_t{64}),
    lget(int64_t{12}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{23}),
    xa_r4w_add32(int64_t{12}, int64_t{16}),
    else_(),
    lget(int64_t{13}),
    i32(int64_t{-4}),
    op(int64_t{70}),
    if_(int64_t{64}),
    lget(int64_t{12}),
    xa_r4w_vld(int64_t{0}),
    ltee(int64_t{27}),
    lget(int64_t{27}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{0},
        int64_t{2},
        int64_t{2},
        int64_t{4},
        int64_t{4},
        int64_t{6},
        int64_t{6},
        int64_t{8},
        int64_t{8},
        int64_t{10},
        int64_t{10},
        int64_t{12},
        int64_t{12},
        int64_t{14},
        int64_t{14}
      )
    ),
    lset(int64_t{23}),
    xa_r4w_add32(int64_t{12}, int64_t{16}),
    else_(),
    lget(int64_t{13}),
    i32(int64_t{-2}),
    op(int64_t{70}),
    if_(int64_t{64}),
    lget(int64_t{12}),
    xa_r4w_vmem(int64_t{93}, int64_t{0}, int64_t{0}),
    ltee(int64_t{27}),
    lget(int64_t{27}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{0},
        int64_t{1},
        int64_t{1},
        int64_t{2},
        int64_t{2},
        int64_t{3},
        int64_t{3},
        int64_t{4},
        int64_t{4},
        int64_t{5},
        int64_t{5},
        int64_t{6},
        int64_t{6},
        int64_t{7},
        int64_t{7}
      )
    ),
    lset(int64_t{23}),
    xa_r4w_add32(int64_t{12}, int64_t{8}),
    else_(),
    lget(int64_t{13}),
    op(int64_t{69}),
    if_(int64_t{64}),
    lget(int64_t{12}),
    xa_r4w_vmem(int64_t{7}, int64_t{0}, int64_t{0}),
    lset(int64_t{23}),
    else_(),
    lget(int64_t{13}),
    i32(int64_t{2}),
    op(int64_t{70}),
    if_(int64_t{64}),
    lget(int64_t{12}),
    xa_r4w_vld(int64_t{0}),
    lget(int64_t{12}),
    xa_r4w_vld(int64_t{16}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{2},
        int64_t{4},
        int64_t{6},
        int64_t{8},
        int64_t{10},
        int64_t{12},
        int64_t{14},
        int64_t{16},
        int64_t{18},
        int64_t{20},
        int64_t{22},
        int64_t{24},
        int64_t{26},
        int64_t{28},
        int64_t{30}
      )
    ),
    lset(int64_t{23}),
    xa_r4w_add32(int64_t{12}, int64_t{32}),
    else_(),
    lget(int64_t{13}),
    i32(int64_t{3}),
    op(int64_t{70}),
    if_(int64_t{64}),
    lget(int64_t{12}),
    xa_r4w_vld(int64_t{0}),
    lget(int64_t{12}),
    xa_r4w_vld(int64_t{16}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{3},
        int64_t{6},
        int64_t{9},
        int64_t{12},
        int64_t{15},
        int64_t{18},
        int64_t{21},
        int64_t{24},
        int64_t{27},
        int64_t{30},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0}
      )
    ),
    lget(int64_t{12}),
    xa_r4w_vld(int64_t{32}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{1},
        int64_t{2},
        int64_t{3},
        int64_t{4},
        int64_t{5},
        int64_t{6},
        int64_t{7},
        int64_t{8},
        int64_t{9},
        int64_t{10},
        int64_t{17},
        int64_t{20},
        int64_t{23},
        int64_t{26},
        int64_t{29}
      )
    ),
    lset(int64_t{23}),
    xa_r4w_add32(int64_t{12}, int64_t{48}),
    else_(),
    lget(int64_t{12}),
    xa_r4w_vld(int64_t{0}),
    lget(int64_t{12}),
    xa_r4w_vld(int64_t{16}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{4},
        int64_t{8},
        int64_t{12},
        int64_t{16},
        int64_t{20},
        int64_t{24},
        int64_t{28},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0}
      )
    ),
    lset(int64_t{27}),
    lget(int64_t{12}),
    xa_r4w_vld(int64_t{32}),
    lget(int64_t{12}),
    xa_r4w_vld(int64_t{48}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{4},
        int64_t{8},
        int64_t{12},
        int64_t{16},
        int64_t{20},
        int64_t{24},
        int64_t{28},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0}
      )
    ),
    lset(int64_t{28}),
    lget(int64_t{27}),
    lget(int64_t{28}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{1},
        int64_t{2},
        int64_t{3},
        int64_t{4},
        int64_t{5},
        int64_t{6},
        int64_t{7},
        int64_t{16},
        int64_t{17},
        int64_t{18},
        int64_t{19},
        int64_t{20},
        int64_t{21},
        int64_t{22},
        int64_t{23}
      )
    ),
    lset(int64_t{23}),
    xa_r4w_add32(int64_t{12}, int64_t{64}),
    end(),
    end(),
    end(),
    end(),
    end(),
    end()
  );
}

/// Emit `acc_loc = i32x4.add(acc_loc, i32x4.mul(extend(src_loc), vc))` for one quarter of 16 bytes.
// local
[[nodiscard]] AlVal xa_r4w_macc_q(auto acc_loc, auto src_loc, auto ext_op, auto acc) {
  return xa_be_wasm_asm(
    acc,
    lget(acc_loc),
    lget(src_loc),
    xa_obj_wasm_simd(ext_op),
    lget(int64_t{24}),
    xa_obj_wasm_simd(int64_t{181}),
    xa_obj_wasm_simd(int64_t{174}),
    lset(acc_loc)
  );
}

/// Emit `rt_r4_macc_u8_hw(dst, ptrs, spec, cnt16, mode) -> 0` with exact 32-bit SIMD128 accumulation at 16 B/iter.
// local
[[nodiscard]] AlVal xa_r4w_macc_u8_rec() {
  const auto body = xa_be_wasm_asm(
    nullptr,
    xa_r4w_wrap(int64_t{0}, int64_t{5}),
    xa_r4w_wrap(int64_t{1}, int64_t{6}),
    xa_r4w_wrap(int64_t{2}, int64_t{7}),
    xa_r4w_wrap(int64_t{3}, int64_t{8}),
    lget(int64_t{6}),
    mem(int64_t{40}, int64_t{2}, int64_t{0}),
    lset(int64_t{14}),
    lget(int64_t{6}),
    mem(int64_t{40}, int64_t{2}, int64_t{8}),
    lset(int64_t{15}),
    lget(int64_t{6}),
    mem(int64_t{40}, int64_t{2}, int64_t{16}),
    lset(int64_t{16}),
    lget(int64_t{6}),
    mem(int64_t{40}, int64_t{2}, int64_t{24}),
    lset(int64_t{17}),
    lget(int64_t{7}),
    mem(int64_t{40}, int64_t{2}, int64_t{0}),
    lset(int64_t{9}),
    lget(int64_t{7}),
    mem(int64_t{40}, int64_t{2}, int64_t{80}),
    xa_obj_wasm_simd(int64_t{17}),
    lset(int64_t{18}),
    lget(int64_t{7}),
    mem(int64_t{40}, int64_t{2}, int64_t{88}),
    lset(int64_t{10}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{18}),
    lset(int64_t{19}),
    lget(int64_t{18}),
    lset(int64_t{20}),
    lget(int64_t{18}),
    lset(int64_t{21}),
    lget(int64_t{18}),
    lset(int64_t{22}),
    i32(int64_t{0}),
    lset(int64_t{11}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{11}),
    op(int64_t{69}),
    if_(int64_t{127}),
    lget(int64_t{14}),
    else_(),
    lget(int64_t{11}),
    i32(int64_t{1}),
    op(int64_t{70}),
    if_(int64_t{127}),
    lget(int64_t{15}),
    else_(),
    lget(int64_t{11}),
    i32(int64_t{2}),
    op(int64_t{70}),
    if_(int64_t{127}),
    lget(int64_t{16}),
    else_(),
    lget(int64_t{17}),
    end(),
    end(),
    end(),
    lset(int64_t{12}),
    lget(int64_t{7}),
    lget(int64_t{11}),
    i32(int64_t{3}),
    op(int64_t{116}),
    op(int64_t{106}),
    mem(int64_t{40}, int64_t{2}, int64_t{48}),
    lset(int64_t{13}),
    xa_r4w_macc_load(),
    lget(int64_t{11}),
    op(int64_t{69}),
    if_(int64_t{64}),
    lget(int64_t{12}),
    lset(int64_t{14}),
    else_(),
    lget(int64_t{11}),
    i32(int64_t{1}),
    op(int64_t{70}),
    if_(int64_t{64}),
    lget(int64_t{12}),
    lset(int64_t{15}),
    else_(),
    lget(int64_t{11}),
    i32(int64_t{2}),
    op(int64_t{70}),
    if_(int64_t{64}),
    lget(int64_t{12}),
    lset(int64_t{16}),
    else_(),
    lget(int64_t{12}),
    lset(int64_t{17}),
    end(),
    end(),
    end(),
    lget(int64_t{7}),
    lget(int64_t{11}),
    i32(int64_t{3}),
    op(int64_t{116}),
    op(int64_t{106}),
    mem(int64_t{40}, int64_t{2}, int64_t{16}),
    xa_obj_wasm_simd(int64_t{17}),
    lset(int64_t{24}),
    lget(int64_t{23}),
    xa_obj_wasm_simd(int64_t{137}),
    lset(int64_t{25}),
    lget(int64_t{23}),
    xa_obj_wasm_simd(int64_t{138}),
    lset(int64_t{26}),
    xa_r4w_macc_q(int64_t{19}, int64_t{25}, int64_t{169}),
    xa_r4w_macc_q(int64_t{20}, int64_t{25}, int64_t{170}),
    xa_r4w_macc_q(int64_t{21}, int64_t{26}, int64_t{169}),
    xa_r4w_macc_q(int64_t{22}, int64_t{26}, int64_t{170}),
    lget(int64_t{11}),
    i32(int64_t{1}),
    op(int64_t{106}),
    ltee(int64_t{11}),
    lget(int64_t{9}),
    op(int64_t{72}),
    xa_obj_wasm_br_if(int64_t{0}),
    end(),
    lget(int64_t{5}),
    lget(int64_t{19}),
    lget(int64_t{10}),
    xa_obj_wasm_simd(int64_t{172}),
    lget(int64_t{20}),
    lget(int64_t{10}),
    xa_obj_wasm_simd(int64_t{172}),
    xa_obj_wasm_simd(int64_t{133}),
    lget(int64_t{21}),
    lget(int64_t{10}),
    xa_obj_wasm_simd(int64_t{172}),
    lget(int64_t{22}),
    lget(int64_t{10}),
    xa_obj_wasm_simd(int64_t{172}),
    xa_obj_wasm_simd(int64_t{133}),
    xa_obj_wasm_simd(int64_t{102}),
    xa_r4w_vst(int64_t{0}),
    xa_r4w_add32(int64_t{5}, int64_t{16}),
    xa_r4w_loop_dec(int64_t{8}, int64_t{16}),
    end(),
    i64(int64_t{0})
  );
  return al_list(
    "rt_r4_macc_u8_hw",
    xa_r4w_rep(int64_t{5}, int64_t{126}, nullptr),
    al_list(int64_t{126}),
    xa_r4w_rep(int64_t{13}, int64_t{127}, xa_r4w_rep(int64_t{11}, int64_t{123}, nullptr)),
    body
  );
}

/// Finalize one 64-bit accumulator lane of `rt_r4_resample_h_hw` and store clamped i32 at `[dp + off]`.
// local
[[nodiscard]] AlVal xa_r4w_rh_store_lane(auto vloc, auto lane, auto off, auto acc) {
  return xa_be_wasm_asm(
    acc,
    lget(int64_t{6}),
    lget(vloc),
    xa_obj_wasm_simd_lane(int64_t{29}, lane),
    lset(int64_t{19}),
    lget(int64_t{13}),
    if_(int64_t{126}),
    lget(int64_t{19}),
    i64(int64_t{8}),
    op(int64_t{134}),
    lget(int64_t{17}),
    op(int64_t{124}),
    lget(int64_t{18}),
    op(int64_t{128}),
    else_(),
    lget(int64_t{19}),
    lget(int64_t{17}),
    op(int64_t{124}),
    lget(int64_t{18}),
    op(int64_t{135}),
    end(),
    ltee(int64_t{19}),
    i64(int64_t{-2147483648}),
    op(int64_t{83}),
    if_(int64_t{126}),
    i64(int64_t{-2147483648}),
    else_(),
    lget(int64_t{19}),
    i64(int64_t{2147483647}),
    op(int64_t{85}),
    if_(int64_t{126}),
    i64(int64_t{2147483647}),
    else_(),
    lget(int64_t{19}),
    end(),
    end(),
    op(int64_t{167}),
    mem(int64_t{54}, int64_t{2}, off)
  );
}

/// Emit `rt_r4_resample_h_hw(dst16, src, tidx, tw, toff, params) -> 0` using exact 64-bit `i64x2.extmul` (ch == 4).
// local
[[nodiscard]] AlVal xa_r4w_resample_h_rec() {
  const auto body = xa_be_wasm_asm(
    nullptr,
    xa_r4w_wrap(int64_t{0}, int64_t{6}),
    xa_r4w_wrap(int64_t{1}, int64_t{7}),
    xa_r4w_wrap(int64_t{2}, int64_t{8}),
    xa_r4w_wrap(int64_t{3}, int64_t{9}),
    xa_r4w_wrap(int64_t{4}, int64_t{10}),
    xa_r4w_wrap(int64_t{5}, int64_t{11}),
    lget(int64_t{11}),
    mem(int64_t{40}, int64_t{2}, int64_t{0}),
    lset(int64_t{12}),
    lget(int64_t{11}),
    mem(int64_t{40}, int64_t{2}, int64_t{16}),
    lset(int64_t{13}),
    lget(int64_t{11}),
    mem(int64_t{41}, int64_t{3}, int64_t{24}),
    lset(int64_t{17}),
    lget(int64_t{11}),
    mem(int64_t{41}, int64_t{3}, int64_t{32}),
    lset(int64_t{18}),
    i32(int64_t{0}),
    lset(int64_t{14}),
    xa_obj_wasm_block(int64_t{64}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{14}),
    lget(int64_t{12}),
    op(int64_t{78}),
    xa_obj_wasm_br_if(int64_t{1}),
    lget(int64_t{10}),
    lget(int64_t{14}),
    i32(int64_t{3}),
    op(int64_t{116}),
    op(int64_t{106}),
    mem(int64_t{40}, int64_t{2}, int64_t{0}),
    lset(int64_t{15}),
    lget(int64_t{10}),
    lget(int64_t{14}),
    i32(int64_t{3}),
    op(int64_t{116}),
    op(int64_t{106}),
    mem(int64_t{40}, int64_t{2}, int64_t{8}),
    lset(int64_t{16}),
    xa_r4w_vzero(),
    lset(int64_t{20}),
    xa_r4w_vzero(),
    lset(int64_t{21}),
    xa_obj_wasm_block(int64_t{64}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{15}),
    lget(int64_t{16}),
    op(int64_t{78}),
    xa_obj_wasm_br_if(int64_t{1}),
    lget(int64_t{7}),
    lget(int64_t{8}),
    lget(int64_t{15}),
    i32(int64_t{3}),
    op(int64_t{116}),
    op(int64_t{106}),
    mem(int64_t{40}, int64_t{2}, int64_t{0}),
    i32(int64_t{2}),
    op(int64_t{116}),
    op(int64_t{106}),
    xa_r4w_vmem(int64_t{92}, int64_t{0}, int64_t{0}),
    xa_obj_wasm_simd(int64_t{137}),
    xa_obj_wasm_simd(int64_t{169}),
    lset(int64_t{22}),
    lget(int64_t{9}),
    lget(int64_t{15}),
    i32(int64_t{3}),
    op(int64_t{116}),
    op(int64_t{106}),
    mem(int64_t{40}, int64_t{2}, int64_t{0}),
    xa_obj_wasm_simd(int64_t{17}),
    lset(int64_t{23}),
    lget(int64_t{20}),
    lget(int64_t{22}),
    lget(int64_t{23}),
    xa_obj_wasm_simd(int64_t{220}),
    xa_obj_wasm_simd(int64_t{206}),
    lset(int64_t{20}),
    lget(int64_t{21}),
    lget(int64_t{22}),
    lget(int64_t{23}),
    xa_obj_wasm_simd(int64_t{221}),
    xa_obj_wasm_simd(int64_t{206}),
    lset(int64_t{21}),
    xa_r4w_add32(int64_t{15}, int64_t{1}),
    br(int64_t{0}),
    end(),
    end(),
    xa_r4w_rh_store_lane(int64_t{20}, int64_t{0}, int64_t{0}),
    xa_r4w_rh_store_lane(int64_t{20}, int64_t{1}, int64_t{4}),
    xa_r4w_rh_store_lane(int64_t{21}, int64_t{0}, int64_t{8}),
    xa_r4w_rh_store_lane(int64_t{21}, int64_t{1}, int64_t{12}),
    xa_r4w_add32(int64_t{6}, int64_t{16}),
    xa_r4w_add32(int64_t{14}, int64_t{1}),
    br(int64_t{0}),
    end(),
    end(),
    i64(int64_t{0})
  );
  return al_list(
    "rt_r4_resample_h_hw",
    xa_r4w_rep(int64_t{6}, int64_t{126}, nullptr),
    al_list(int64_t{126}),
    xa_r4w_rep(
      int64_t{11},
      int64_t{127},
      xa_r4w_rep(int64_t{3}, int64_t{126}, xa_r4w_rep(int64_t{4}, int64_t{123}, nullptr))
    ),
    body
  );
}

/// Finalize one 64-bit accumulator lane of `rt_r4_resample_v16_hw` and store clamped u8 at `[dp + off]`.
// local
[[nodiscard]] AlVal xa_r4w_rv_store_lane(auto vloc, auto lane, auto off, auto acc) {
  return xa_be_wasm_asm(
    acc,
    lget(int64_t{6}),
    lget(vloc),
    xa_obj_wasm_simd_lane(int64_t{29}, lane),
    lget(int64_t{19}),
    op(int64_t{124}),
    lset(int64_t{21}),
    lget(int64_t{14}),
    if_(int64_t{126}),
    lget(int64_t{21}),
    i64(int64_t{0}),
    op(int64_t{87}),
    if_(int64_t{126}),
    i64(int64_t{0}),
    else_(),
    lget(int64_t{21}),
    lget(int64_t{20}),
    op(int64_t{128}),
    end(),
    else_(),
    lget(int64_t{21}),
    lget(int64_t{20}),
    op(int64_t{135}),
    end(),
    ltee(int64_t{21}),
    i64(int64_t{0}),
    op(int64_t{83}),
    if_(int64_t{126}),
    i64(int64_t{0}),
    else_(),
    lget(int64_t{21}),
    i64(int64_t{255}),
    op(int64_t{85}),
    if_(int64_t{126}),
    i64(int64_t{255}),
    else_(),
    lget(int64_t{21}),
    end(),
    end(),
    op(int64_t{167}),
    mem(int64_t{58}, int64_t{0}, off)
  );
}

/// Emit `rt_r4_resample_v16_hw(dst, hbuf, hstr, tidx, tw, desc) -> 0` using exact 64-bit `i64x2.extmul` at 4 B/iter.
// local
[[nodiscard]] AlVal xa_r4w_resample_v16_rec() {
  const auto body = xa_be_wasm_asm(
    nullptr,
    xa_r4w_wrap(int64_t{0}, int64_t{6}),
    xa_r4w_wrap(int64_t{1}, int64_t{7}),
    xa_r4w_wrap(int64_t{2}, int64_t{8}),
    xa_r4w_wrap(int64_t{3}, int64_t{9}),
    xa_r4w_wrap(int64_t{4}, int64_t{10}),
    xa_r4w_wrap(int64_t{5}, int64_t{11}),
    lget(int64_t{11}),
    mem(int64_t{40}, int64_t{2}, int64_t{8}),
    lset(int64_t{12}),
    lget(int64_t{11}),
    mem(int64_t{40}, int64_t{2}, int64_t{16}),
    lset(int64_t{18}),
    lget(int64_t{11}),
    mem(int64_t{40}, int64_t{2}, int64_t{24}),
    lset(int64_t{17}),
    lget(int64_t{11}),
    mem(int64_t{40}, int64_t{2}, int64_t{32}),
    lset(int64_t{13}),
    lget(int64_t{11}),
    mem(int64_t{40}, int64_t{2}, int64_t{40}),
    lset(int64_t{14}),
    lget(int64_t{11}),
    mem(int64_t{41}, int64_t{3}, int64_t{48}),
    lset(int64_t{19}),
    lget(int64_t{11}),
    mem(int64_t{41}, int64_t{3}, int64_t{56}),
    lset(int64_t{20}),
    i32(int64_t{0}),
    lset(int64_t{15}),
    xa_obj_wasm_block(int64_t{64}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{15}),
    lget(int64_t{12}),
    op(int64_t{78}),
    xa_obj_wasm_br_if(int64_t{1}),
    lget(int64_t{18}),
    lset(int64_t{16}),
    xa_r4w_vzero(),
    lset(int64_t{22}),
    xa_r4w_vzero(),
    lset(int64_t{23}),
    xa_obj_wasm_block(int64_t{64}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{16}),
    lget(int64_t{17}),
    op(int64_t{78}),
    xa_obj_wasm_br_if(int64_t{1}),
    lget(int64_t{7}),
    lget(int64_t{9}),
    lget(int64_t{16}),
    i32(int64_t{3}),
    op(int64_t{116}),
    op(int64_t{106}),
    mem(int64_t{40}, int64_t{2}, int64_t{0}),
    lget(int64_t{13}),
    op(int64_t{107}),
    lget(int64_t{8}),
    op(int64_t{108}),
    lget(int64_t{15}),
    op(int64_t{106}),
    i32(int64_t{2}),
    op(int64_t{116}),
    op(int64_t{106}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{24}),
    lget(int64_t{10}),
    lget(int64_t{16}),
    i32(int64_t{3}),
    op(int64_t{116}),
    op(int64_t{106}),
    mem(int64_t{40}, int64_t{2}, int64_t{0}),
    xa_obj_wasm_simd(int64_t{17}),
    lset(int64_t{25}),
    lget(int64_t{22}),
    lget(int64_t{24}),
    lget(int64_t{25}),
    xa_obj_wasm_simd(int64_t{220}),
    xa_obj_wasm_simd(int64_t{206}),
    lset(int64_t{22}),
    lget(int64_t{23}),
    lget(int64_t{24}),
    lget(int64_t{25}),
    xa_obj_wasm_simd(int64_t{221}),
    xa_obj_wasm_simd(int64_t{206}),
    lset(int64_t{23}),
    xa_r4w_add32(int64_t{16}, int64_t{1}),
    br(int64_t{0}),
    end(),
    end(),
    xa_r4w_rv_store_lane(int64_t{22}, int64_t{0}, int64_t{0}),
    xa_r4w_rv_store_lane(int64_t{22}, int64_t{1}, int64_t{1}),
    xa_r4w_rv_store_lane(int64_t{23}, int64_t{0}, int64_t{2}),
    xa_r4w_rv_store_lane(int64_t{23}, int64_t{1}, int64_t{3}),
    xa_r4w_add32(int64_t{6}, int64_t{4}),
    xa_r4w_add32(int64_t{15}, int64_t{4}),
    br(int64_t{0}),
    end(),
    end(),
    i64(int64_t{0})
  );
  return al_list(
    "rt_r4_resample_v16_hw",
    xa_r4w_rep(int64_t{6}, int64_t{126}, nullptr),
    al_list(int64_t{126}),
    xa_r4w_rep(
      int64_t{13},
      int64_t{127},
      xa_r4w_rep(int64_t{3}, int64_t{126}, xa_r4w_rep(int64_t{4}, int64_t{123}, nullptr))
    ),
    body
  );
}

/// Dispatch Wasm32 SIMD128 R4 media leaf routines and `rt_media_hw_probe`; returns nil when not overridden.
[[nodiscard]] AlVal xa_be_wasm_media_leaf_rec(auto nm, auto ns) {
  if (al_equal(nm, "rt_media_hw_probe")) {
    return al_list(
      nm,
      al_list(int64_t{126}),
      al_list(int64_t{126}),
      nullptr,
      xa_obj_wasm_i64_const((al_truthy(ns) ? int64_t{0} : int64_t{1}), nullptr)
    );
  } else if (al_truthy(ns)) {
    return nullptr;
  } else if (al_equal(nm, "rt_r4_byte_op_hw")) {
    return xa_r4w_byte_op_rec();
  } else if (al_equal(nm, "rt_r4_swizzle4_hw")) {
    return xa_r4w_swizzle4_rec();
  } else if (al_equal(nm, "rt_r4_deinterleave_hw")) {
    return xa_r4w_deinterleave_rec();
  } else if (al_equal(nm, "rt_r4_interleave_hw")) {
    return xa_r4w_interleave_rec();
  } else if (al_equal(nm, "rt_r4_macc_u8_hw")) {
    return xa_r4w_macc_u8_rec();
  } else if (al_equal(nm, "rt_r4_resample_h_hw")) {
    return xa_r4w_resample_h_rec();
  } else if (al_equal(nm, "rt_r4_resample_v16_hw")) {
    return xa_r4w_resample_v16_rec();
  } else {
    return nullptr;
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


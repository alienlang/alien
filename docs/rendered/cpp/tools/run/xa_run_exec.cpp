// [Alien pure view (cpp) | 75 fns, 0 structs | 58 effectful]
// effects: sys-exec=28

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
template <typename C, typename I, typename D> inline auto al_vec_get_or(const C& c, const I& idx, const D& d) {
  using DC = std::decay_t<C>;
  if constexpr (requires { c.size(); c[std::size_t{0}]; } && !std::is_same_v<DC, std::string>) {
    using E = typename DC::value_type;
    const int64_t n = static_cast<int64_t>(c.size()), raw = al_int(idx), k = raw < 0 ? raw + n : raw;
    return (k >= 0 && k < n) ? c[static_cast<std::size_t>(k)] : static_cast<E>(d);
  } else { (void)c; (void)idx; return AlVal(d); }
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
template <typename M, typename K, typename D> inline auto al_map_get_or(const M& m, const K& k, const D& d) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {
    auto it = m.find(static_cast<typename DM::key_type>(k));
    return it != m.end() ? it->second : static_cast<typename DM::mapped_type>(d);
  } else if constexpr (std::is_same_v<DM, AlVal>) {
    if (const auto* mp = m.template try_as<std::unordered_map<AlVal, AlVal>>()) return al_map_get_or(*mp, k, d);
    return AlVal(d);
  } else { (void)m; (void)k; return AlVal(d); }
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
inline std::string al_string_downcase(std::string s) {
  for (char& c : s) { if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32); }
  return s;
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
inline AlVal al_print(const AlVal&) { return nullptr; }
template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }
inline AlVal al_write_file(const std::string&, const std::string&) { return nullptr; }
inline std::vector<AlVal> al_sys_exec(const AlVal&, const std::string&) { return {}; }
inline int64_t al_sys_time_ns() { return 0; }
inline int64_t al_sys_mkdir(const std::string&) { return 0; }
inline int64_t al_sys_unlink(const std::string&) { return 0; }

[[nodiscard]] XarStrlist xar_stamp_fps(AlVal recs, XarStrlist acc);
[[nodiscard]] XarVecres xar_cache_publish_staged(std::string stage_dir, std::string staged_bin, std::string staged_sha, std::string entry, std::string sidecar, std::string cache_dir, AlVal hint_key, std::string key);
[[nodiscard]] int64_t xar_run_cached_try(XarOpts opts, std::string cli, std::string compiler, AlVal lib_dir, AlVal repo_root, AlVal proc_env, XarVecres proc_st, AlVal mnts, int64_t attempt);
[[nodiscard]] XarResult xar_parse_args_loop(XarStrlist args, XarOpts opts);
[[nodiscard]] int64_t xar_st_count_real_entries(XarStrlist xs, int64_t acc);

/// Cold/fallback cache directory creator, symlink verifier, stale-foreign-entry purger, and mode-0700/ownership sentinel enforcer.
// effects: !exec
[[nodiscard]] XarResult xar_ensure_cache_dir_slow(std::string dir) {
  const auto sh_cmd = al_cat("IFS=' \t\n'; set -f; unset -f '[' test true pwd umask id stat chmod mkdir rm mktemp printf mv readlink 2>/dev/null; ", "unset GLOBIGNORE; PATH=/usr/bin:/bin; d=\"$1\"; ", xar_sh_portable_fns(), "chk_pfx() { ", "p=\"$1\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; ", "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 2; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; ", "cur=\"/\"; p=\"${p#/}\"; ", "while [ -n \"$p\" ]; do ", "seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; ", "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; ", "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; ", "if [ -L \"$cur\" ]; then if os_lnk \"$cur\"; then cur=\"/private$cur\"; else printf '%s' \"$cur\"; return 2; fi; fi; ", "done; return 0; }; ", "chk_pfx \"$d\" || exit 2; ", "if [ -L \"$d\" ]; then printf '%s' \"$d\"; exit 2; fi; ", "need_purge=0; me=$(id -u) || exit 1; ", "if [ -e \"$d\" ]; then ", "[ -d \"$d\" ] || exit 3; ", "ow=$(st '%u' -- \"$d\" 2>/dev/null) || exit 1; ", "[ \"$ow\" = \"$me\" ] || exit 4; ", "if [ \"$(st '%a' -- \"$d\" 2>/dev/null)\" != \"700\" ]; then need_purge=1; fi; ", "cm_d 0700 \"$d\" 2>/dev/null || exit 5; ", "else ", "(umask 077 && mkdir -p -- \"$d\") 2>/dev/null || exit 6; ", "chk_pfx \"$d\" || exit 2; ", "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; ", "cm_d 0700 \"$d\" 2>/dev/null || exit 5; ", "need_purge=1; ", "fi; ", "chk_pfx \"$d\" || exit 2; ", "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; ", "[ \"$(st '%u:%a' -- \"$d\" 2>/dev/null)\" = \"$me:700\" ] || exit 5; ", "sent=\"$d/.alien-run-v2-owner\"; ", "if [ ! -f \"$sent\" ] || [ -L \"$sent\" ] || [ \"$(st '%u:%a:%h' -- \"$sent\" 2>/dev/null)\" != \"$me:600:1\" ]; then need_purge=1; fi; ", "if [ \"$need_purge\" = 1 ]; then ", "set +f; for f in \"$d\"/script-* \"$d\"/.hint-*; do set -f; ", "[ -e \"$f\" ] || [ -L \"$f\" ] || continue; ", "if [ -L \"$f\" ] || [ \"$(st '%u:%h' -- \"$f\" 2>/dev/null)\" != \"$me:1\" ]; then rm -f -- \"$f\" 2>/dev/null || true; fi; ", "done; set -f; ", "tmp_s=$(mktemp -- \"$d/.tmp.owner.XXXXXX\" 2>/dev/null) || exit 5; ", "chmod -- 0600 \"$tmp_s\" 2>/dev/null && printf '%s\\n' \"$me\" > \"$tmp_s\" && mv -f -- \"$tmp_s\" \"$sent\" 2>/dev/null || { rm -f -- \"$tmp_s\" 2>/dev/null; exit 5; }; ", "fi; ", "readlink -f -- \"$d\"");
  const auto ex = al_sys_exec(xar_safe_sh_argv(sh_cmd, al_list("_", dir)), "");
  const auto rc = al_nth(int64_t{0}, ex);
  const auto out = xar_strip_one_nl(al_nth(int64_t{1}, ex));
  if ((rc == int64_t{0}) && al_truthy(xar_abs_path_p(out))) {
    return al_cons(true, out);
  } else if (rc == int64_t{2}) {
    return al_cons(nullptr, al_cat("Security error: refusing symlinked cache directory: ", al_if((al_len(out) > int64_t{0}), [&]() { return out; }, [&]() { return dir; })));
  } else if (rc == int64_t{3}) {
    return al_cons(nullptr, al_cat("cache directory path is not a directory: ", dir));
  } else if (rc == int64_t{4}) {
    return al_cons(nullptr, al_cat("Security error: cache directory not owned by current user: ", dir));
  } else if (rc == int64_t{5}) {
    return al_cons(nullptr, al_cat("Security error: failed to enforce mode 0700 on cache directory: ", dir));
  } else if (rc == int64_t{6}) {
    return al_cons(nullptr, al_cat("failed to create cache directory: ", dir));
  } else {
    return al_cons(nullptr, al_cat("failed to validate cache directory: ", dir));
  }
}

/// Check whether a mode-0600 nlink=1 ownership sentinel inside cache-dir matches the current euid on a POSIX-DAC mount.
// effects: (!fs-ro !exec !try)
[[nodiscard]] bool xar_cache_sentinel_ok_p(std::string canon_dir, XarVecres proc_st, AlVal mnts) {
  if (!(al_truthy(al_vec_get_or(proc_st, int64_t{2}, nullptr)) &&
    al_truthy(xar_posix_dac_mount_p(mnts, canon_dir)))) {
    return false;
  } else {
    const auto uid_str = al_vec_get_or(proc_st, int64_t{1}, "");
    const auto sent = xar_path_join(canon_dir, ".alien-run-v2-owner");
    const auto st1 = sys_lstat(sent);
    if (!(al_truthy(xar_reg_stat_p(st1)) &&
      ((al_nth(int64_t{2}, st1) & int64_t{4095}) == int64_t{384}))) {
      return false;
    } else {
      const auto bs = xar_stat_batch(nullptr, al_list(canon_dir, sent));
      if (al_is_null(al_head(bs)) ||
        (!(al_truthy(xar_stat_rec_dir_0700_p(al_nth(int64_t{0}, al_tail(bs)), uid_str)))) ||
        (!(al_truthy(xar_stat_rec_reg_p(al_nth(int64_t{1}, al_tail(bs)), uid_str, int64_t{384}))))) {
        return false;
      } else {
        const auto sr = xar_try_mmap_file(sent);
        if (al_is_null(al_head(sr))) {
          return false;
        } else {
          const auto st2 = sys_lstat(sent);
          return (al_equal(st1, st2) && al_equal(xar_trim(al_tail(sr)), uid_str));
        }
      }
    }
  }
}

/// Validate or create a mode-0700 user-owned non-symlink cache directory; verified hits avoid the shell via lstat + direct stat + sentinel.
// effects: (!fs-ro !exec !try)
[[nodiscard]] XarResult xar_ensure_cache_dir(AlVal dir, AlVal proc_env, XarVecres proc_st, AlVal mnts) {
  if (al_is_null(dir) || (al_len(dir) == int64_t{0}) || al_truthy(xar_has_bad_ctrl_p(dir))) {
    return al_cons(nullptr, "invalid cache directory path");
  } else {
    const auto shit = xar_path_symlink_hit(dir, proc_env);
    if (!al_is_null(shit)) {
      return al_cons(nullptr, al_cat("Security error: refusing symlinked cache directory: ", shit));
    } else {
      const auto clean = xar_strip_trailing_slashes(dir, al_len(dir));
      const auto st = sys_lstat(clean);
      if (al_truthy(xar_dir_stat_p(st)) &&
        ((al_nth(int64_t{2}, st) & int64_t{4095}) == int64_t{448}) &&
        al_truthy(al_vec_get_or(proc_st, int64_t{2}, nullptr))) {
        const auto rp = xar_realpath(clean);
        if ((!al_is_null(rp)) && xar_cache_sentinel_ok_p(rp, proc_st, mnts)) {
          return al_cons(true, rp);
        } else {
          return xar_ensure_cache_dir_slow(dir);
        }
      } else {
        return xar_ensure_cache_dir_slow(dir);
      }
    }
  }
}

/// Compute the per-user fallback cache path ${TMPDIR:-/tmp}/alien-script-cache-<uid> using /proc/self data (zero forks).
// effects: !exec
[[nodiscard]] XarResult xar_default_tmp_cache(AlVal proc_env, XarVecres proc_st) {
  if (al_truthy(al_vec_get_or(proc_st, int64_t{0}, nullptr)) &&
    (!(al_is_null(al_vec_get_or(proc_st, int64_t{1}, nullptr))))) {
    const auto td_raw = xar_getenv(proc_env, "TMPDIR");
    const auto td = al_if(((!al_is_null(td_raw)) && (al_len(td_raw) > int64_t{0})), [&]() { return td_raw; }, [&]() { return "/tmp"; });
    return al_cons(true, al_cat(td, "/alien-script-cache-", al_vec_get_or(proc_st, int64_t{1}, "")));
  } else {
    const auto ex = al_sys_exec(xar_safe_sh_argv(
      "IFS=' \t\n'; set -f; unset -f id printf 2>/dev/null; PATH=/usr/bin:/bin; printf '%s/alien-script-cache-%s' \"${TMPDIR:-/tmp}\" \"$(id -u)\"",
      nullptr
    ), "");
    const auto out = al_nth(int64_t{1}, ex);
    if ((al_nth(int64_t{0}, ex) == int64_t{0}) && (al_len(out) > int64_t{0})) {
      return al_cons(true, out);
    } else {
      return al_cons(nullptr, "failed to determine default temporary cache directory");
    }
  }
}

/// Resolve and validate the binary cache directory from --cache-dir, $ALIEN_SCRIPT_CACHE, <repo>/.build_cache/scripts, or $TMPDIR.
// effects: (!fs-ro !exec !try)
[[nodiscard]] XarResult xar_resolve_cache_dir(AlVal explicit_, AlVal repo_root, AlVal proc_env, XarVecres proc_st, AlVal mnts) {
  if (!al_is_null(explicit_)) {
    return xar_ensure_cache_dir(explicit_, proc_env, proc_st, mnts);
  } else {
    const auto env_c = xar_getenv(proc_env, "ALIEN_SCRIPT_CACHE");
    if ((!al_is_null(env_c)) && (al_len(env_c) > int64_t{0})) {
      return xar_ensure_cache_dir(env_c, proc_env, proc_st, mnts);
    } else if (!al_is_null(repo_root)) {
      const auto repo_c = xar_path_join(xar_path_join(repo_root, ".build_cache"), "scripts");
      const auto r = xar_ensure_cache_dir(repo_c, proc_env, proc_st, mnts);
      if (al_truthy(al_head(r))) {
        return r;
      } else if (al_truthy(xar_str_contains_p(al_tail(r), "Security error"))) {
        return r;
      } else {
        return xar_let_ok(
          (tmp_c(xar_default_tmp_cache(proc_env, proc_st)))(),
          xar_ensure_cache_dir(tmp_c, proc_env, proc_st, mnts)
        );
      }
    } else {
      return xar_let_ok(
        (tmp_c(xar_default_tmp_cache(proc_env, proc_st)))(),
        xar_ensure_cache_dir(tmp_c, proc_env, proc_st, mnts)
      );
    }
  }
}

/// Privileged/non-POSIX-mount ownership check verifying cache-dir, entry, and sidecar are owned by current uid with nlink=1.
// effects: !exec
[[nodiscard]] bool xar_cache_check_owners_slow(std::string cache_dir, std::string entry, std::string sidecar) {
  const auto sh_cmd = al_cat("IFS=' \t\n'; set -f; unset -f '[' test id stat 2>/dev/null; PATH=/usr/bin:/bin; ", xar_sh_portable_fns(), "me=$(id -u) || exit 1; ", "[ -d \"$1\" ] && [ ! -L \"$1\" ] && [ \"$(st '%u:%a' -- \"$1\" 2>/dev/null)\" = \"$me:700\" ] || exit 1; ", "[ -f \"$2\" ] && [ ! -L \"$2\" ] && [ -x \"$2\" ] && [ \"$(st '%u:%h' -- \"$2\" 2>/dev/null)\" = \"$me:1\" ] || exit 1; ", "[ -f \"$3\" ] && [ ! -L \"$3\" ] && [ \"$(st '%u:%h' -- \"$3\" 2>/dev/null)\" = \"$me:1\" ] || exit 1; exit 0");
  const auto ex = al_sys_exec(xar_safe_sh_argv(sh_cmd, al_list("_", cache_dir, entry, sidecar)), "");
  return (al_nth(int64_t{0}, ex) == int64_t{0});
}

/// Verify an existing cached binary and its .sha256 sidecar, enforcing uid ownership and nlink == 1 plus sha256 integrity.
// effects: (!fs-ro !exec !try)
[[nodiscard]] AlVal xar_cache_check(std::string cache_dir, std::string key, XarVecres proc_st, AlVal mnts) {
  const auto entry = xar_path_join(cache_dir, al_cat("script-", key));
  const auto sidecar = al_cat(entry, ".sha256");
  const auto st_dir = sys_lstat(cache_dir);
  const auto st_bin = sys_lstat(entry);
  const auto st_sha = sys_lstat(sidecar);
  if (!(al_truthy(xar_dir_stat_p(st_dir)) &&
    ((al_nth(int64_t{2}, st_dir) & int64_t{4095}) == int64_t{448}) &&
    al_truthy(xar_reg_stat_p(st_bin)) &&
    ((al_nth(int64_t{2}, st_bin) & int64_t{4095}) == int64_t{448}) &&
    al_truthy(xar_reg_stat_p(st_sha)) &&
    ((al_nth(int64_t{2}, st_sha) & int64_t{4095}) == int64_t{384}))) {
    return nullptr;
  } else {
    const auto own_ok = [&]() -> AlVal {
      if (al_truthy(al_vec_get_or(proc_st, int64_t{2}, nullptr)) &&
        al_truthy(xar_posix_dac_mount_p(mnts, cache_dir))) {
        const auto uid_str = al_vec_get_or(proc_st, int64_t{1}, "");
        const auto bs = xar_stat_batch(nullptr, al_list(cache_dir, entry, sidecar));
        return al_and(
          al_head(bs),
          [&]() -> AlVal {
            return al_and(
              xar_stat_rec_dir_0700_p(al_nth(int64_t{0}, al_tail(bs)), uid_str),
              [&]() -> AlVal {
                return al_and(
                  xar_stat_rec_reg_p(al_nth(int64_t{1}, al_tail(bs)), uid_str, int64_t{448}),
                  [&]() -> AlVal {
                    return xar_stat_rec_reg_p(al_nth(int64_t{2}, al_tail(bs)), uid_str, int64_t{384});
                  }
                );
              }
            );
          }
        );
      } else {
        return xar_cache_check_owners_slow(cache_dir, entry, sidecar);
      }
    }();
    if (!al_truthy(own_ok)) {
      return nullptr;
    } else {
      const auto sr = xar_try_mmap_file(sidecar);
      if (al_is_null(al_head(sr)) || (!(al_equal(st_sha, sys_lstat(sidecar))))) {
        return nullptr;
      } else {
        const auto want = xar_trim(al_tail(sr));
        if (!al_truthy(xar_hex64_p(want))) {
          return nullptr;
        } else {
          const auto br = xar_try_mmap_file(entry);
          if (al_is_null(al_head(br)) || (!(al_equal(st_bin, sys_lstat(entry))))) {
            return nullptr;
          } else if (al_equal(want, xar_sha256_hex(al_tail(br)))) {
            return al_cons(true, entry);
          } else {
            return nullptr;
          }
        }
      }
    }
  }
}

/// Build the argv list for invoking the alien CLI to compile a script with all safety, typecheck, and optimization flags.
[[nodiscard]] XarStrlist xar_build_alien_cmd(std::string cli, std::string compiler, AlVal lib_dir, XarOpts opts, std::string script_path, std::string out_bin) {
  const auto p0 = al_list(cli, "--compiler", compiler);
  const auto p1 = al_if((!al_is_null(lib_dir)), [&]() { return al_append(p0, al_list("--lib-dir", lib_dir)); }, [&]() { return p0; });
  const auto p2 = al_if(al_truthy(al_map_get_or(opts, "o2", nullptr)), [&]() { return al_append(p1, al_list("-O2")); }, [&]() { return p1; });
  const auto p3 = [&]() -> AlVal {
    if (al_truthy(al_map_get_or(opts, "no-typecheck", nullptr))) {
      return al_append(p2, al_list("--no-typecheck"));
    } else if (al_truthy(al_map_get_or(opts, "strict-types", nullptr))) {
      return al_append(p2, al_list("--strict-types"));
    } else {
      return p2;
    }
  }();
  const auto caps = al_map_get_or(opts, "caps", nullptr);
  const auto p4 = al_if((!al_is_null(caps)), [&]() { return al_append(p3, al_list("--caps", caps)); }, [&]() { return p3; });
  const auto p5 = al_if(al_truthy(al_map_get_or(opts, "check-contracts", nullptr)), [&]() { return al_append(p4, al_list("--check-contracts")); }, [&]() { return p4; });
  const auto p6 = al_if(al_truthy(al_map_get_or(opts, "fast", nullptr)), [&]() { return al_append(p5, al_list("--fast")); }, [&]() { return p5; });
  const auto p7 = al_if(al_truthy(al_map_get_or(opts, "shake", nullptr)), [&]() { return al_append(p6, al_list("--shake")); }, [&]() { return p6; });
  const auto safe_script = [&]() -> AlVal {
    if (al_truthy(xar_starts_with_dash_p(script_path)) &&
      (xar_last_slash(script_path, al_fx_sub(al_len(script_path), int64_t{1})) < int64_t{0})) {
      return al_cat("./", script_path);
    } else {
      return script_path;
    }
  }();
  return al_append(p7, al_list("--file", safe_script, "--bin", out_bin));
}

/// Invoke the alien CLI to compile script-path into out-bin, returning #(ok nil) or #(err rc out err).
// effects: !exec
[[nodiscard]] XarVecres xar_compile_to_bin(std::string cli, std::string compiler, AlVal lib_dir, XarOpts opts, std::string script_path, std::string out_bin) {
  const auto cmd = xar_build_alien_cmd(cli, compiler, lib_dir, opts, script_path, out_bin);
  const auto argv = xar_shell_argv(al_append(al_list("exec \"$@\"", "_"), cmd));
  const auto ex = al_sys_exec(argv, "");
  const auto rc = al_nth(int64_t{0}, ex);
  const auto out = al_nth(int64_t{1}, ex);
  const auto err = al_nth(int64_t{2}, ex);
  if (rc == int64_t{0}) {
    return std::vector<AlVal>{al_sym("ok"), nullptr};
  } else {
    return std::vector<AlVal>{al_sym("err"), xar_norm_rc(rc), out, err};
  }
}

/// Enforce an exact permission mode on a staged regular file and re-verify via sys-lstat after chmod.
// effects: (!fs-ro !exec)
[[nodiscard]] bool xar_ensure_file_mode(std::string path, int64_t want_mode, std::string oct_str) {
  const auto st = sys_lstat(path);
  if (!al_truthy(xar_reg_stat_p(st))) {
    return false;
  } else if ((al_nth(int64_t{2}, st) & int64_t{4095}) == want_mode) {
    return true;
  } else if (!(al_nth(int64_t{0}, al_sys_exec(al_list("chmod", "--", oct_str, path), "")) == int64_t{0})) {
    return false;
  } else {
    const auto st2 = sys_lstat(path);
    return (al_truthy(xar_reg_stat_p(st2)) && ((al_nth(int64_t{2}, st2) & int64_t{4095}) == want_mode));
  }
}

/// Best-effort atomically write a mode-0600 speculative hint file inside stage-dir and rename it into cache-dir.
// effects: (!fs !exec !try)
[[nodiscard]] AlVal xar_publish_hint_in_stage(std::string stage_dir, std::string cache_dir, AlVal hint_key, std::string full_key) {
  if (al_is_null(hint_key) || (al_len(hint_key) == int64_t{0})) {
    return nullptr;
  } else {
    const auto staged_hint = xar_path_join(stage_dir, "script.hint");
    const auto hint_path = xar_path_join(cache_dir, al_cat(".hint-", hint_key));
    const auto wh = al_try([=]() -> AlVal {
      return bytes_write_file(al_cat(full_key, "\n"), staged_hint, int64_t{384});
    });
    if (al_eq(al_vec_get_or(wh, int64_t{0}, al_sym("err")), al_sym("ok")) &&
      xar_ensure_file_mode(staged_hint, int64_t{384}, "00600")) {
      [[maybe_unused]] const auto _r = al_try([=]() -> AlVal {
        return sys_rename(staged_hint, hint_path);
      });
      return nullptr;
    } else {
      return nullptr;
    }
  }
}

/// Best-effort atomically refresh a missing or stale mode-0600 speculative hint file inside cache-dir without forking.
// effects: (!io !fs !try)
[[nodiscard]] AlVal xar_refresh_hint_best_effort(std::string cache_dir, AlVal hint_key, std::string full_key) {
  if (al_is_null(hint_key) || (al_len(hint_key) == int64_t{0})) {
    return nullptr;
  } else {
    const auto hint_path = xar_path_join(cache_dir, al_cat(".hint-", hint_key));
    const auto tmp_path = xar_path_join(cache_dir, al_cat(".tmp.hint-", al_str(al_sys_time_ns())));
    const auto wh = al_try([=]() -> AlVal {
      return bytes_write_file(al_cat(full_key, "\n"), tmp_path, int64_t{384});
    });
    if (al_eq(al_vec_get_or(wh, int64_t{0}, al_sym("err")), al_sym("ok"))) {
      const auto st = sys_lstat(tmp_path);
      if (al_truthy(xar_reg_stat_p(st)) &&
        ((al_nth(int64_t{2}, st) & int64_t{4095}) == int64_t{384})) {
        const auto rn = al_try([=]() -> AlVal {
          return sys_rename(tmp_path, hint_path);
        });
        if (al_eq(al_vec_get_or(rn, int64_t{0}, al_sym("err")), al_sym("ok")) &&
          al_truthy(al_vec_get_or(rn, int64_t{1}, nullptr))) {
          return nullptr;
        } else {
          [[maybe_unused]] const auto _u = al_try([=]() -> AlVal {
            return al_sys_unlink(tmp_path);
          });
          return nullptr;
        }
      } else {
        [[maybe_unused]] const auto _u = al_try([=]() -> AlVal {
          return al_sys_unlink(tmp_path);
        });
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// True when the script and every transitively imported module still hash to key after compilation, proving the
/// compiler read the exact sources the key covers (a concurrent edit must never be cached under the old key).
// local
// effects: (!fs-ro !try)
[[nodiscard]] bool xar_sources_still_match_p(std::string key, XarOpts opts, std::string tool_fp, std::string script_path, AlVal lib_dir) {
  const auto dr = xar_collect_script_deps(script_path, lib_dir);
  return (al_truthy(al_head(dr)) &&
    al_equal(xar_compute_cache_key(
      opts,
      tool_fp,
      al_vec_get_or(al_tail(dr), int64_t{0}, ""),
      al_vec_get_or(al_tail(dr), int64_t{1}, nullptr)
    ), key));
}

/// Push the path of each resolved module file onto acc.
// local
[[nodiscard]] XarStrlist xar_stamp_mod_paths(std::vector<XarVecres> mods, XarStrlist acc) {
  if (al_list_empty(mods)) {
    return acc;
  } else {
    return xar_stamp_mod_paths(
      al_tail(mods),
      al_cons(al_vec_get_or(al_head(mods), int64_t{1}, ""), acc)
    );
  }
}

/// Kernel identity stamps (dev, inode, size, and mtime and ctime in ns) of every file a compile reads, the script and
/// each transitively resolved module, or nil when the sources or their metadata cannot be read. Any write updates
/// ctime, which no user call can set back (a rename-over save also changes the inode), so equal stamps before and
/// after a compile prove no source changed in between, even an edit undone before the content re-hash (an A-B-A edit
/// that a content check alone would miss): such a compile is retried on the new sources. Directories are not stamped:
/// unrelated files coming and going in a busy script directory such as /tmp must not force recompiles.
// local
// effects: (!fs-ro !exec !try)
[[nodiscard]] AlVal xar_source_stamps(std::string script_path, AlVal lib_dir) {
  const auto dr = xar_collect_script_deps(script_path, lib_dir);
  if (!al_truthy(al_head(dr))) {
    return nullptr;
  } else {
    const auto sr = xar_stat_batch(
      true,
      xar_stamp_mod_paths(
        al_vec_get_or(al_tail(dr), int64_t{1}, nullptr),
        al_list(script_path)
      )
    );
    if (al_truthy(al_head(sr))) {
      return xar_stamp_fps(al_tail(sr), nullptr);
    } else {
      return nullptr;
    }
  }
}

/// The fingerprint field of each stat record, in order.
// local
[[nodiscard]] XarStrlist xar_stamp_fps(AlVal recs, XarStrlist acc) {
  if (al_is_null(recs)) {
    return al_reverse(acc);
  } else {
    return xar_stamp_fps(al_tail(recs), al_cons(al_at_c<3>(al_head(recs)), acc));
  }
}

/// Create directory `dir` below a private staging directory unless it already exists; true when it is a directory.
// local
// effects: (!fs !try)
[[nodiscard]] bool xar_snap_mkdir(std::string dir) {
  return (al_truthy(xar_dir_stat_p(xar_try_lstat(dir))) ||
    al_truthy([&]() -> AlVal {
      [[maybe_unused]] const auto _r = al_try([=]() -> AlVal {
        return al_sys_mkdir(dir);
      });
      return xar_dir_stat_p(xar_try_lstat(dir));
    }()));
}

/// Write the source bytes `txt` to the new mode-0600 file `path`; true on success.
// local
// effects: (!fs !try)
[[nodiscard]] bool xar_snap_write(std::string path, std::string txt) {
  return al_eq(al_vec_get_or(al_try([=]() -> AlVal {
    return bytes_write_file(txt, path, int64_t{384});
  }), int64_t{0}, al_sym("err")), al_sym("ok"));
}

/// Snapshot path of the module with name segments `segs` below `dir` (`a.b.c` -> dir/a/b/c.aln), creating its
/// directories; nil when one cannot be created.
// local
// effects: (!fs !try)
[[nodiscard]] AlVal xar_snap_mod_path(std::string dir, XarStrlist segs) {
  if (al_is_null(segs)) {
    return nullptr;
  } else if (al_is_null(al_tail(segs))) {
    return xar_path_join(dir, al_cat(al_head(segs), ".aln"));
  } else {
    const auto sub = xar_path_join(dir, al_head(segs));
    if (xar_snap_mkdir(sub)) {
      return xar_snap_mod_path(sub, al_tail(segs));
    } else {
      return nullptr;
    }
  }
}

/// Write each resolved module's bytes at its module path below `root`; nil, or the error.
// local
// effects: (!fs !try)
[[nodiscard]] AlVal xar_snap_write_mods(std::string root, std::vector<XarVecres> mods) {
  if (al_list_empty(mods)) {
    return nullptr;
  } else {
    const auto name = al_vec_get_or(al_head(mods), int64_t{0}, "");
    const auto path = xar_snap_mod_path(root, xar_split_mod_segs(name));
    if (al_is_null(path)) {
      return al_cat("cannot stage module ", name);
    } else if (!(xar_snap_write(path, al_vec_get_or(al_head(mods), int64_t{2}, "")))) {
      return al_cat("cannot stage module file ", path);
    } else {
      return xar_snap_write_mods(root, al_tail(mods));
    }
  }
}

/// Write the compile snapshot into stage-dir/src: the script bytes `src` as `0-entry.aln` (a name no module path
/// segment can take) and each resolved module (`mods`) at its module path, the exact bytes the cache key hashes. The
/// compiler then resolves every import inside this private directory first, so no symlink retarget, module created in
/// the script's directory (shadowing a --lib-dir module) or edit of a user file can change what it compiles. Returns
/// (t . entry-path) or (nil . error).
// local
// effects: (!fs !try)
[[nodiscard]] XarResult xar_write_snapshot(std::string stage_dir, std::string src, std::vector<XarVecres> mods) {
  const auto root = xar_path_join(stage_dir, "src");
  if (!xar_snap_mkdir(root)) {
    return al_cons(nullptr, al_cat("cannot create compile snapshot directory ", root));
  } else {
    const auto err = xar_snap_write_mods(root, mods);
    const auto entry = xar_path_join(root, "0-entry.aln");
    if (!al_is_null(err)) {
      return al_cons(nullptr, err);
    } else if (!(xar_snap_write(entry, src))) {
      return al_cons(nullptr, al_cat("cannot stage script file ", entry));
    } else {
      return al_cons(true, entry);
    }
  }
}

/// True for cache-dir temporaries that only a killed alien-run leaves behind (staging dirs, hint and owner temps).
// local
[[nodiscard]] bool xar_stale_temp_name_p(std::string name) {
  return ((al_len(name) > int64_t{5}) &&
    al_string_eq_at(name, int64_t{0}, ".tmp.") &&
    (al_string_eq_at(name, int64_t{5}, "stage.") ||
      al_string_eq_at(name, int64_t{5}, "hint-") ||
      al_string_eq_at(name, int64_t{5}, "owner.")));
}

/// Remove listed alien-run temporaries whose mtime is over a day older than now-sec (no live compile runs that long).
// local
// effects: (!fs !exec !try)
[[nodiscard]] AlVal xar_sweep_stale_loop(std::string cache_dir, XarStrlist names, int64_t now_sec) {
  if (al_is_null(names)) {
    return nullptr;
  } else {
    const auto nm = al_head(names);
    if (!xar_stale_temp_name_p(nm)) {
      return xar_sweep_stale_loop(cache_dir, al_tail(names), now_sec);
    } else {
      const auto p = xar_path_join(cache_dir, nm);
      const auto st = xar_try_lstat(p);
      if (al_is_null(st) || (!((al_nth(int64_t{1}, st) + int64_t{86400}) < now_sec))) {
        return xar_sweep_stale_loop(cache_dir, al_tail(names), now_sec);
      } else if (al_truthy(xar_dir_stat_p(st))) {
        (void)(xar_rm_temp_dir(p));
        return xar_sweep_stale_loop(cache_dir, al_tail(names), now_sec);
      } else {
        [[maybe_unused]] const auto _u = al_try([=]() -> AlVal {
          return al_sys_unlink(p);
        });
        return xar_sweep_stale_loop(cache_dir, al_tail(names), now_sec);
      }
    }
  }
}

/// Best-effort sweep of day-old temporaries left in cache-dir by runs killed mid-compile, timed by the fresh stage dir.
// local
// effects: (!fs !exec !try)
[[nodiscard]] AlVal xar_sweep_stale_temps(std::string cache_dir, std::string stage_dir) {
  const auto st = xar_try_lstat(stage_dir);
  const auto r = al_try([=]() -> AlVal {
    return sys_readdir(cache_dir);
  });
  if (al_truthy(xar_dir_stat_p(st)) &&
    al_eq(al_vec_get_or(r, int64_t{0}, al_sym("err")), al_sym("ok"))) {
    return xar_sweep_stale_loop(
      cache_dir,
      al_vec_get_or(r, int64_t{1}, nullptr),
      al_nth(int64_t{1}, st)
    );
  } else {
    return nullptr;
  }
}

/// Compile a snapshot of exactly the script and module bytes `key` hashes (`src`, `mods`, see xar-write-snapshot) into a
/// private staging directory inside cache-dir and atomically publish sidecar, binary, and optional hint, so the binary
/// cached under `key` is always built from the sources `key` names. Returns #(changed) without publishing when a user
/// source changed while compiling (its content no longer hashes to key, or its stamps moved or could not be read, see
/// xar-source-stamps), so the caller re-hashes and compiles the new sources.
// effects: (!fs !exec !try)
[[nodiscard]] XarVecres xar_cache_compile_store(std::string cache_dir, std::string key, AlVal hint_key, std::string cli, std::string compiler, AlVal lib_dir, XarOpts opts, std::string script_path, std::string tool_fp, std::string src, std::vector<XarVecres> mods) {
  return xar_let_ok_with(
    e(std::vector<AlVal>{al_sym("sys-err"), e}),
    (stage_dir(xar_mktemp_dir_in(cache_dir, ".tmp.stage")))(),
    [&]() -> AlVal {
      [[maybe_unused]] const auto _sw = xar_sweep_stale_temps(cache_dir, stage_dir);
      const auto staged_bin = xar_path_join(stage_dir, "script");
      const auto staged_sha = xar_path_join(stage_dir, "script.sha256");
      const auto entry = xar_path_join(cache_dir, al_cat("script-", key));
      const auto sidecar = al_cat(entry, ".sha256");
      const auto stamps = xar_source_stamps(script_path, lib_dir);
      const auto snap = xar_write_snapshot(stage_dir, src, mods);
      const auto cres = al_if(al_truthy(al_head(snap)), [&]() { return xar_compile_to_bin(cli, compiler, lib_dir, opts, al_tail(snap), staged_bin); }, [&]() { return std::vector<AlVal>{al_sym("sys-err"), al_tail(snap)}; });
      if (!(al_eq(al_vec_get_or(cres, int64_t{0}, al_sym("err")), al_sym("ok")))) {
        (void)(xar_rm_temp_dir(stage_dir));
        return cres;
      } else if (!((!al_is_null(stamps)) &&
        xar_sources_still_match_p(key, opts, tool_fp, script_path, lib_dir) &&
        al_equal(xar_source_stamps(script_path, lib_dir), stamps))) {
        (void)(xar_rm_temp_dir(stage_dir));
        return std::vector<AlVal>{al_sym("changed"), nullptr};
      } else {
        return xar_cache_publish_staged(
          stage_dir,
          staged_bin,
          staged_sha,
          entry,
          sidecar,
          cache_dir,
          hint_key,
          key
        );
      }
    }()
  );
}

/// Verify the staged binary, write its mode-0600 SHA-256 sidecar, and publish sidecar, binary, and hint by atomic renames.
// local
// effects: (!fs !exec !try)
[[nodiscard]] XarVecres xar_cache_publish_staged(std::string stage_dir, std::string staged_bin, std::string staged_sha, std::string entry, std::string sidecar, std::string cache_dir, AlVal hint_key, std::string key) {
  if (!al_truthy(xar_regular_file_p(staged_bin))) {
    (void)(xar_rm_temp_dir(stage_dir));
    return std::vector<AlVal>{al_sym("sys-err"), "compiler succeeded but produced no binary"};
  } else if (!(xar_ensure_file_mode(staged_bin, int64_t{448}, "0700"))) {
    (void)(xar_rm_temp_dir(stage_dir));
    return std::vector<AlVal>{al_sym("sys-err"), "failed to chmod 0700 staged script binary"};
  } else {
    const auto br = xar_try_mmap_file(staged_bin);
    if (al_is_null(al_head(br))) {
      (void)(xar_rm_temp_dir(stage_dir));
      return std::vector<AlVal>{al_sym("sys-err"), al_tail(br)};
    } else {
      const auto bsha = xar_sha256_hex(al_tail(br));
      const auto wr = al_try([=]() -> AlVal {
        return bytes_write_file(al_cat(bsha, "\n"), staged_sha, int64_t{384});
      });
      if (!(al_eq(al_vec_get_or(wr, int64_t{0}, al_sym("err")), al_sym("ok")))) {
        (void)(xar_rm_temp_dir(stage_dir));
        return std::vector<AlVal>{al_sym("sys-err"), "failed to write cache sha256 sidecar"};
      } else if (!(xar_ensure_file_mode(staged_sha, int64_t{384}, "0600"))) {
        (void)(xar_rm_temp_dir(stage_dir));
        return std::vector<AlVal>{al_sym("sys-err"), "failed to chmod 0600 cache sha256 sidecar"};
      } else if (!(al_truthy(sys_rename(staged_sha, sidecar)))) {
        (void)(xar_rm_temp_dir(stage_dir));
        return std::vector<AlVal>{al_sym("sys-err"), "failed to publish cache sha256 sidecar"};
      } else if (!(al_truthy(sys_rename(staged_bin, entry)))) {
        (void)(xar_rm_temp_dir(stage_dir));
        return std::vector<AlVal>{al_sym("sys-err"), "failed to publish cached script binary"};
      } else {
        (void)(xar_publish_hint_in_stage(stage_dir, cache_dir, hint_key, key));
        (void)(xar_rm_temp_dir(stage_dir));
        return std::vector<AlVal>{al_sym("ok"), entry};
      }
    }
  }
}

/// Shield an executable path containing '=' from env's NAME=VALUE argument parser.
// local
// effects: (!fs-ro !try)
[[nodiscard]] XarStrlist xar_equals_safe_argv(std::string exe, XarStrlist args) {
  const auto nice_bin = [&]() -> AlVal {
    if (al_truthy(xar_regular_file_p("/usr/bin/nice")) &&
      al_truthy(xar_executable_p("/usr/bin/nice"))) {
      return "/usr/bin/nice";
    } else if (al_truthy(xar_regular_file_p("/bin/nice")) && al_truthy(xar_executable_p("/bin/nice"))) {
      return "/bin/nice";
    } else {
      return nullptr;
    }
  }();
  if (al_truthy(nice_bin)) {
    return al_cons(nice_bin, al_cons("-n", al_cons("0", al_cons("--", al_cons(exe, args)))));
  } else {
    return al_cons("/bin/sh", al_cons("-c", al_cons("exec -- \"$@\"", al_cons("_", al_cons(exe, args)))));
  }
}

/// Resolve the source label and launch the compiled script without interpreting its path or modifying its options.
// effects: (!fs-ro !try)
[[nodiscard]] XarStrlist xar_build_exec_argv(std::string bin_path, std::string script_path, XarStrlist script_args) {
  const auto abs_script = xar_realpath(script_path);
  const auto have_script = ((!al_is_null(abs_script)) && (!al_truthy(xar_has_bad_ctrl_p(abs_script))));
  const auto safe_bin = al_if(al_truthy(xar_abs_path_p(bin_path)), [&]() { return bin_path; }, [&]() { return al_cat("./", bin_path); });
  const auto env_bin = [&]() -> AlVal {
    if (al_truthy(xar_regular_file_p("/usr/bin/env"))) {
      return "/usr/bin/env";
    } else if (al_truthy(xar_regular_file_p("/bin/env"))) {
      return "/bin/env";
    } else {
      return nullptr;
    }
  }();
  const auto env_cmd = al_if((al_truthy(env_bin) && (al_string_find(safe_bin, "=", int64_t{0}) >= int64_t{0})), [&]() { return xar_equals_safe_argv(safe_bin, script_args); }, [&]() { return al_cons(safe_bin, script_args); });
  if (al_truthy(have_script) && al_truthy(env_bin)) {
    return al_cons(env_bin, al_cons("--", al_cons(al_cat("ALIEN_SCRIPT_PATH=", abs_script), env_cmd)));
  } else if (al_truthy(have_script)) {
    return al_cons("/bin/sh", al_cons("-c", al_cons("ALIEN_SCRIPT_PATH=\"$1\"; export ALIEN_SCRIPT_PATH; shift; exec -- \"$@\"", al_cons("_", al_cons(abs_script, al_cons(safe_bin, script_args))))));
  } else if (al_truthy(env_bin)) {
    return al_cons(env_bin, al_cons("-u", al_cons("ALIEN_SCRIPT_PATH", al_cons("--", env_cmd))));
  } else {
    return al_cons("/bin/sh", al_cons("-c", al_cons("unset ALIEN_SCRIPT_PATH; exec -- \"$@\"", al_cons("_", al_cons(safe_bin, script_args)))));
  }
}

/// Execute a compiled script binary with verbatim forwarded arguments and ALIEN_SCRIPT_PATH, relaying stdout/stderr and exit code.
// effects: (!io !fs-ro !exec !try)
[[nodiscard]] int64_t xar_run_compiled(std::string bin_path, std::string script_path, XarStrlist script_args) {
  const auto cmd = xar_build_exec_argv(bin_path, script_path, script_args);
  const auto ex = al_sys_exec(cmd, "");
  const auto rc = al_nth(int64_t{0}, ex);
  const auto out = al_nth(int64_t{1}, ex);
  const auto err = al_nth(int64_t{2}, ex);
  (void)(xar_forward_io(out, err));
  return xar_norm_rc(rc);
}

/// Emit compiler diagnostics on failed script compilation and return its normalized exit code.
// effects: (!io !fs-ro !exec !try)
[[nodiscard]] int64_t xar_report_compile_fail(XarVecres cres) {
  const auto rc = al_vec_get_or(cres, int64_t{1}, int64_t{1});
  const auto out = al_vec_get_or(cres, int64_t{2}, "");
  const auto err = al_vec_get_or(cres, int64_t{3}, "");
  (void)(xar_forward_io(out, err));
  if (rc == int64_t{0}) {
    return int64_t{1};
  } else {
    return rc;
  }
}

/// Entrypoint diagnostic for --no-cache runs, which compile without alien-run's import resolver: when that resolver
/// fails, only the import-independent cases are diagnosed and the compiler still reports the real error.
// local
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xar_no_cache_entry_diagnostic(std::string script_path, AlVal lib_dir) {
  const auto dr = xar_collect_script_deps(script_path, lib_dir);
  if (al_truthy(al_head(dr))) {
    return xar_entry_diagnostic(
      script_path,
      al_vec_get_or(al_tail(dr), int64_t{0}, ""),
      al_vec_get_or(al_tail(dr), int64_t{1}, nullptr),
      true
    );
  } else {
    const auto sr = xar_try_read_file(script_path);
    if (al_truthy(al_head(sr))) {
      return xar_entry_diagnostic(script_path, al_tail(sr), nullptr, nullptr);
    } else {
      return nullptr;
    }
  }
}

/// Execute a script in --no-cache mode inside a private temp directory that is always removed after execution.
// effects: (!io !fs !exec !try)
[[nodiscard]] int64_t xar_run_no_cache(XarOpts opts, std::string cli, std::string compiler, AlVal lib_dir) {
  const auto script_path = al_map_get_or(opts, "script", "");
  const auto script_args = al_map_get_or(opts, "script-args", nullptr);
  const auto diag = xar_no_cache_entry_diagnostic(script_path, lib_dir);
  if (!al_is_null(diag)) {
    return xar_err(diag, int64_t{1});
  } else {
    return xar_let_ok_with(
      e(xar_err(e, int64_t{1})),
      tmp_dir(xar_mktemp_dir("alien-run"))(),
      [&]() -> AlVal {
        const auto tmp_bin = xar_path_join(tmp_dir, "script");
        const auto cres = xar_compile_to_bin(cli, compiler, lib_dir, opts, script_path, tmp_bin);
        if (!(al_eq(al_vec_get_or(cres, int64_t{0}, al_sym("err")), al_sym("ok")))) {
          (void)(xar_rm_temp_dir(tmp_dir));
          return xar_report_compile_fail(cres);
        } else {
          const auto rc = xar_run_compiled(tmp_bin, script_path, script_args);
          (void)(xar_rm_temp_dir(tmp_dir));
          return rc;
        }
      }()
    );
  }
}

/// Compute the candidate raw cache directory path without creating or mutating anything, for single-stat warm-hit probing.
// effects: !exec
[[nodiscard]] AlVal xar_pick_fast_cache_dir(AlVal explicit_, AlVal repo_root, AlVal proc_env, XarVecres proc_st) {
  if (!al_is_null(explicit_)) {
    return explicit_;
  } else {
    const auto env_c = xar_getenv(proc_env, "ALIEN_SCRIPT_CACHE");
    if ((!al_is_null(env_c)) && (al_len(env_c) > int64_t{0})) {
      return env_c;
    } else if (!al_is_null(repo_root)) {
      return xar_path_join(xar_path_join(repo_root, ".build_cache"), "scripts");
    } else if (al_truthy(al_vec_get_or(proc_st, int64_t{0}, nullptr)) &&
      (!(al_is_null(al_vec_get_or(proc_st, int64_t{1}, nullptr))))) {
      const auto td_raw = xar_getenv(proc_env, "TMPDIR");
      const auto td = al_if(((!al_is_null(td_raw)) && (al_len(td_raw) > int64_t{0})), [&]() { return td_raw; }, [&]() { return "/tmp"; });
      return al_cat(td, "/alien-script-cache-", al_vec_get_or(proc_st, int64_t{1}, ""));
    } else {
      return nullptr;
    }
  }
}

/// Compute the speculative hint key for (opts, compiler, cli, src, mods) using zero-fork sys-lstat on canonical tool paths.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xar_make_hint_key(XarOpts opts, std::string compiler, std::string cli, std::string src, std::vector<XarVecres> mods) {
  const auto rp1 = xar_realpath(compiler);
  const auto rp2 = xar_realpath(cli);
  if (al_is_null(rp1) || al_is_null(rp2)) {
    return nullptr;
  } else {
    const auto st1 = sys_lstat(rp1);
    const auto st2 = sys_lstat(rp2);
    if (al_truthy(xar_reg_stat_p(st1)) && al_truthy(xar_reg_stat_p(st2))) {
      return xar_compute_hint_key(opts, rp1, st1, rp2, st2, src, mods);
    } else {
      return nullptr;
    }
  }
}

/// Read an untrusted speculative 64-hex hint key from canon-dir/.hint-<hkey> when it is a small 0600 regular file.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xar_read_valid_hint_key(std::string canon_dir, std::string hkey) {
  const auto hpath = xar_path_join(canon_dir, al_cat(".hint-", hkey));
  const auto st_h = sys_lstat(hpath);
  if (!(al_truthy(xar_reg_stat_p(st_h)) &&
    ((al_nth(int64_t{2}, st_h) & int64_t{4095}) == int64_t{384}) &&
    (al_nth(int64_t{0}, st_h) <= int64_t{128}))) {
    return nullptr;
  } else {
    const auto hr = xar_try_mmap_file(hpath);
    if (al_is_null(al_head(hr))) {
      return nullptr;
    } else {
      const auto cand_key = xar_trim(al_tail(hr));
      if (al_truthy(xar_hex64_p(cand_key))) {
        return cand_key;
      } else {
        return nullptr;
      }
    }
  }
}

/// Return `(cons canon-path lstat-tuple)` avoiding redundant ancestor `xar-realpath` walks when `p` is already clean & non-symlink.
// local
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xar_fast_canon_reg(std::string p) {
  const auto st0 = al_if(al_truthy(xar_abs_clean_p(p)), [&]() { return sys_lstat(p); }, [&]() { return nullptr; });
  if (al_truthy(xar_reg_stat_p(st0))) {
    return al_cons(p, st0);
  } else {
    const auto rp = xar_realpath(p);
    if (al_is_null(rp)) {
      return nullptr;
    } else {
      const auto st = sys_lstat(rp);
      if (al_truthy(xar_reg_stat_p(st))) {
        return al_cons(rp, st);
      } else {
        return nullptr;
      }
    }
  }
}

/// Execute the single combined stat check + sentinel/sidecar/binary mmap verification for a speculative warm-hit candidate.
// effects: (!fs-ro !exec !try)
[[nodiscard]] XarTagresult xar_verify_fast_warm_entry(std::string canon_dir, AlVal st_dir0, std::string sent, AlVal st_sent, std::string rp_comp, AlVal st_c1, std::string rp_cli, AlVal st_c2, std::string cand_key, XarOpts opts, std::string body_sha, std::string uid_str) {
  const auto entry = xar_path_join(canon_dir, al_cat("script-", cand_key));
  const auto sidecar = al_cat(entry, ".sha256");
  const auto st_bin = sys_lstat(entry);
  const auto st_sha = sys_lstat(sidecar);
  if (!(al_truthy(xar_reg_stat_p(st_bin)) &&
    ((al_nth(int64_t{2}, st_bin) & int64_t{4095}) == int64_t{448}) &&
    al_truthy(xar_reg_stat_p(st_sha)) &&
    ((al_nth(int64_t{2}, st_sha) & int64_t{4095}) == int64_t{384}))) {
    return al_cons(al_sym("miss"), nullptr);
  } else {
    const auto bs = xar_stat_batch(nullptr, al_list(canon_dir, sent, rp_comp, rp_cli, entry, sidecar));
    if (al_is_null(al_head(bs))) {
      return al_cons(al_sym("miss"), nullptr);
    } else {
      const auto recs = al_tail(bs);
      const auto r_dir = al_nth(int64_t{0}, recs);
      const auto r_sent = al_nth(int64_t{1}, recs);
      const auto r_comp = al_nth(int64_t{2}, recs);
      const auto r_cli = al_nth(int64_t{3}, recs);
      const auto r_bin = al_nth(int64_t{4}, recs);
      const auto r_sha = al_nth(int64_t{5}, recs);
      if (!(al_truthy(xar_stat_rec_dir_0700_p(r_dir, uid_str)) &&
        al_truthy(xar_stat_rec_reg_p(r_sent, uid_str, int64_t{384})) &&
        al_truthy(xar_stat_rec_any_reg_p(r_comp)) &&
        al_truthy(xar_stat_rec_any_reg_p(r_cli)) &&
        al_truthy(xar_stat_rec_reg_p(r_bin, uid_str, int64_t{448})) &&
        al_truthy(xar_stat_rec_reg_p(r_sha, uid_str, int64_t{384})))) {
        return al_cons(al_sym("miss"), nullptr);
      } else {
        const auto tool_fp = al_cat(rp_comp, ":", al_at_c<3>(r_comp), "\n", rp_cli, ":", al_at_c<3>(r_cli));
        const auto real_key = xar_compute_cache_key_sha(opts, tool_fp, body_sha);
        if (!(al_equal(real_key, cand_key))) {
          return al_cons(al_sym("miss"), nullptr);
        } else {
          const auto sent_r = xar_try_mmap_file(sent);
          const auto sr = xar_try_mmap_file(sidecar);
          const auto br = xar_try_mmap_file(entry);
          if (al_truthy(al_head(sent_r)) &&
            al_equal(st_sent, sys_lstat(sent)) &&
            al_equal(xar_trim(al_tail(sent_r)), uid_str) &&
            al_truthy(al_head(sr)) &&
            al_equal(st_sha, sys_lstat(sidecar)) &&
            al_truthy(xar_hex64_p(xar_trim(al_tail(sr)))) &&
            al_truthy(al_head(br)) &&
            al_equal(st_bin, sys_lstat(entry)) &&
            al_equal(st_c1, sys_lstat(rp_comp)) &&
            al_equal(st_c2, sys_lstat(rp_cli)) &&
            al_equal(st_dir0, sys_lstat(canon_dir)) &&
            al_equal(xar_trim(al_tail(sr)), xar_sha256_hex(al_tail(br)))) {
            return al_cons(al_sym("hit"), entry);
          } else {
            return al_cons(al_sym("miss"), nullptr);
          }
        }
      }
    }
  }
}

/// Attempt a single-stat warm cache hit verifying cache-dir, sentinel (nlink=1), compiler/cli (dev/ino/ctime), entry (nlink=1), sidecar (nlink=1), and SHA-256.
/// Returns ('hit . bin-path), ('sec . err-msg), or ('miss . nil).
// effects: (!fs-ro !exec !try)
[[nodiscard]] XarTagresult xar_try_fast_warm_hit(AlVal raw_dir, XarOpts opts, std::string compiler, std::string cli, std::string src, std::vector<XarVecres> mods, AlVal proc_env, XarVecres proc_st, AlVal mnts) {
  if (al_is_null(raw_dir) ||
    (al_len(raw_dir) == int64_t{0}) ||
    al_truthy(xar_has_bad_ctrl_p(raw_dir))) {
    return al_cons(al_sym("miss"), nullptr);
  } else {
    const auto shit = xar_path_symlink_hit(raw_dir, proc_env);
    if (!al_is_null(shit)) {
      return al_cons(al_sym("sec"), al_cat("Security error: refusing symlinked cache directory: ", shit));
    } else if (!(al_truthy(al_vec_get_or(proc_st, int64_t{2}, nullptr)))) {
      return al_cons(al_sym("miss"), nullptr);
    } else {
      const auto uid_str = al_vec_get_or(proc_st, int64_t{1}, "");
      const auto clean = xar_strip_trailing_slashes(raw_dir, al_len(raw_dir));
      const auto st_dir0 = sys_lstat(clean);
      if (!(al_truthy(xar_dir_stat_p(st_dir0)) &&
        ((al_nth(int64_t{2}, st_dir0) & int64_t{4095}) == int64_t{448}))) {
        return al_cons(al_sym("miss"), nullptr);
      } else {
        const auto canon_dir = al_if(al_truthy(xar_abs_clean_p(clean)), [&]() { return clean; }, [&]() { return xar_realpath(clean); });
        if (al_is_null(canon_dir) || (!(al_truthy(xar_posix_dac_mount_p(mnts, canon_dir))))) {
          return al_cons(al_sym("miss"), nullptr);
        } else {
          const auto sent = xar_path_join(canon_dir, ".alien-run-v2-owner");
          const auto st_sent = sys_lstat(sent);
          const auto c1 = [&]() -> AlVal {
            if (al_truthy(xar_reg_stat_p(st_sent)) &&
              ((al_nth(int64_t{2}, st_sent) & int64_t{4095}) == int64_t{384})) {
              return xar_fast_canon_reg(compiler);
            } else {
              return nullptr;
            }
          }();
          const auto c2 = al_if((!al_is_null(c1)), [&]() { return xar_fast_canon_reg(cli); }, [&]() { return nullptr; });
          if (al_is_null(c2)) {
            return al_cons(al_sym("miss"), nullptr);
          } else {
            const auto rp_comp = al_head(c1);
            const auto st_c1 = al_tail(c1);
            const auto rp_cli = al_head(c2);
            const auto st_c2 = al_tail(c2);
            const auto body_sha = xar_build_key_body_sha(src, mods);
            const auto hkey = xar_compute_hint_key_sha(opts, rp_comp, st_c1, rp_cli, st_c2, body_sha);
            const auto cand_key = xar_read_valid_hint_key(canon_dir, hkey);
            if (al_is_null(cand_key)) {
              return al_cons(al_sym("miss"), nullptr);
            } else {
              return xar_verify_fast_warm_entry(
                canon_dir,
                st_dir0,
                sent,
                st_sent,
                rp_comp,
                st_c1,
                rp_cli,
                st_c2,
                cand_key,
                opts,
                body_sha,
                uid_str
              );
            }
          }
        }
      }
    }
  }
}

/// Compile/fetch a script in cached mode, then either print the binary path (--build-only) or execute it.
// effects: (!io !fs !exec !try)
[[nodiscard]] int64_t xar_run_cached(XarOpts opts, std::string cli, std::string compiler, AlVal lib_dir, AlVal repo_root, AlVal proc_env, XarVecres proc_st, AlVal mnts) {
  return xar_run_cached_try(
    opts,
    cli,
    compiler,
    lib_dir,
    repo_root,
    proc_env,
    proc_st,
    mnts,
    int64_t{1}
  );
}

/// One cached-mode attempt; re-hashes and recompiles (at most 3 attempts) when a source changed during compilation.
// local
// effects: (!io !fs !exec !try)
[[nodiscard]] int64_t xar_run_cached_try(XarOpts opts, std::string cli, std::string compiler, AlVal lib_dir, AlVal repo_root, AlVal proc_env, XarVecres proc_st, AlVal mnts, int64_t attempt) {
  const auto script_path = al_map_get_or(opts, "script", "");
  const auto script_args = al_map_get_or(opts, "script-args", nullptr);
  const auto build_only = al_map_get_or(opts, "build-only", nullptr);
  return xar_let_ok_with(
    e(xar_err(e, int64_t{1})),
    (deps(xar_collect_script_deps(script_path, lib_dir)))(),
    [&]() -> AlVal {
      const auto src = al_vec_get_or(deps, int64_t{0}, "");
      const auto mods = al_vec_get_or(deps, int64_t{1}, nullptr);
      const auto raw_cdir = xar_pick_fast_cache_dir(
        al_map_get_or(opts, "cache-dir", nullptr),
        repo_root,
        proc_env,
        proc_st
      );
      const auto fast = xar_try_fast_warm_hit(raw_cdir, opts, compiler, cli, src, mods, proc_env, proc_st, mnts);
      if (al_eq(al_head(fast), al_sym("sec"))) {
        return xar_err(al_tail(fast), int64_t{1});
      } else if (al_eq(al_head(fast), al_sym("hit"))) {
        const auto bin_path = al_tail(fast);
        if (al_truthy(build_only)) {
          (void)(al_print(bin_path));
          return int64_t{0};
        } else {
          return xar_run_compiled(bin_path, script_path, script_args);
        }
      } else {
        return xar_let_ok_with(
          e(xar_err(e, int64_t{1})),
          (cache_dir(
            xar_resolve_cache_dir(
              al_map_get_or(opts, "cache-dir", nullptr),
              repo_root,
              proc_env,
              proc_st,
              mnts
            )
          ))(tool_fp(xar_stat_fingerprint(compiler, cli))),
          [&]() -> AlVal {
            const auto key = xar_compute_cache_key(opts, tool_fp, src, mods);
            const auto hkey = xar_make_hint_key(opts, compiler, cli, src, mods);
            const auto hit = xar_cache_check(cache_dir, key, proc_st, mnts);
            if (!al_is_null(hit)) {
              const auto bin_path = al_tail(hit);
              (void)(xar_refresh_hint_best_effort(cache_dir, hkey, key));
              if (al_truthy(build_only)) {
                (void)(al_print(bin_path));
                return int64_t{0};
              } else {
                return xar_run_compiled(bin_path, script_path, script_args);
              }
            } else {
              const auto diag = xar_entry_diagnostic(script_path, src, mods, true);
              if (!al_is_null(diag)) {
                return xar_err(diag, int64_t{1});
              } else {
                const auto sres = xar_cache_compile_store(
                  cache_dir,
                  key,
                  hkey,
                  cli,
                  compiler,
                  lib_dir,
                  opts,
                  script_path,
                  tool_fp,
                  src,
                  mods
                );
                if (al_eq(al_vec_get_or(sres, int64_t{0}, al_sym("sys-err")), al_sym("ok"))) {
                  const auto bin_path = al_vec_get_or(sres, int64_t{1}, "");
                  if (al_truthy(build_only)) {
                    (void)(al_print(bin_path));
                    return int64_t{0};
                  } else {
                    return xar_run_compiled(bin_path, script_path, script_args);
                  }
                } else if (al_eq(al_vec_get_or(sres, int64_t{0}, al_sym("sys-err")), al_sym("err"))) {
                  return xar_report_compile_fail(sres);
                } else if (al_eq(al_vec_get_or(sres, int64_t{0}, al_sym("sys-err")), al_sym("changed")) &&
                  (attempt < int64_t{3})) {
                  return xar_run_cached_try(
                    opts,
                    cli,
                    compiler,
                    lib_dir,
                    repo_root,
                    proc_env,
                    proc_st,
                    mnts,
                    al_fx_add(attempt, int64_t{1})
                  );
                } else if (al_eq(al_vec_get_or(sres, int64_t{0}, al_sym("sys-err")), al_sym("changed"))) {
                  return xar_err(
                    al_cat("script or imported module sources kept changing during compilation (", al_str(attempt), " attempts); refusing to cache a binary that does not match them"),
                    int64_t{1}
                  );
                } else {
                  return xar_err(al_vec_get_or(sres, int64_t{1}, "cache compile error"), int64_t{1});
                }
              }
            }
          }()
        );
      }
    }()
  );
}

/// Check whether a single capability token is one of the 9 supported static capability names.
[[nodiscard]] AlVal xar_caps_name_ok_p(auto s) {
  return (al_equal(s, "io") ||
    al_equal(s, "fs-ro") ||
    al_equal(s, "fs-rw") ||
    al_equal(s, "fs") ||
    al_equal(s, "net") ||
    al_equal(s, "exec") ||
    al_equal(s, "actors") ||
    al_equal(s, "jit") ||
    al_equal(s, "try"));
}

/// Validate each comma-separated capability token inside a --caps specification.
[[nodiscard]] AlVal xar_caps_parts_valid_loop(auto s, auto n, auto start, auto i) {
  if (i >= n) {
    return xar_caps_name_ok_p(al_sub(s, start, n));
  } else if (al_at(s, i) == int64_t{44}) {
    return al_and(
      xar_caps_name_ok_p(al_sub(s, start, i)),
      [&]() -> AlVal {
        return xar_caps_parts_valid_loop(s, n, al_fx_add(i, int64_t{1}), al_fx_add(i, int64_t{1}));
      }
    );
  } else {
    return xar_caps_parts_valid_loop(s, n, start, al_fx_add(i, int64_t{1}));
  }
}

/// Accept none, all, *, empty string, or a comma-separated list of known capability names.
[[nodiscard]] AlVal xar_caps_valid_p(auto s) {
  return al_or(
    al_equal(s, ""),
    [&]() -> AlVal {
      return al_or(
        al_equal(s, "none"),
        [&]() -> AlVal {
          return al_or(
            al_equal(s, "all"),
            [&]() -> AlVal {
              return al_or(
                al_equal(s, "*"),
                [&]() -> AlVal {
                  return xar_caps_parts_valid_loop(s, al_len(s), int64_t{0}, int64_t{0});
                }
              );
            }
          );
        }
      );
    }
  );
}

/// Print alien-run usage and option reference to stdout.
// effects: !io
[[nodiscard]] int64_t xar_print_help() {
  (void)(al_print("Usage: alien-run [options] [--] <script.aln> [script-args...]"));
  (void)(al_print("Options:"));
  (void)(al_print("  --lib-dir <dir>       Module library root (default: auto-detected <repo>/lib from runner/CLI build/ parent)"));
  (void)(al_print("  --compiler <path>     Path to alien-compiler (default: sibling of alien-run or PATH)"));
  (void)(al_print("  --cli <path>          Path to alien CLI (default: sibling of alien-run or PATH)"));
  (void)(al_print("  --cache-dir <dir>     Binary cache directory (default: $ALIEN_SCRIPT_CACHE, else <repo>/.build_cache/scripts, else ${TMPDIR:-/tmp}/alien-script-cache-<uid>)"));
  (void)(al_print("  --caps <list>         Enforce static capability isolation at compile time (none, all, *, or comma list)"));
  (void)(al_print("  --check-contracts     Enable runtime requires/ensures contract checks"));
  (void)(al_print("  --fast                Use warm compile daemon when running (falls back to cold)"));
  (void)(al_print("  --shake               Enable dead-code elimination for smaller cached binaries"));
  (void)(al_print("  --build-only          Compile/fetch cached ELF binary and print its path (do not execute)"));
  (void)(al_print("  --no-cache            Bypass binary cache and compile into a private temp dir (also via ALIEN_SCRIPT_NO_CACHE=1)"));
  (void)(al_print("  --no-typecheck        Skip offline static type checking for faster script launch"));
  (void)(al_print("  --strict-types        Require explicit type annotations on all top-level defs and reject implicit any"));
  (void)(al_print("  -O2, --O2, --o2       Compile script with -O2 optimization"));
  (void)(al_print("  --gc-size <N>, --gc-thresh <N>  Tune alien-run's own runtime GC heap (and --self-test children); pass after <script.aln> to tune the script's heap"));
  (void)(al_print("  --self-test           Run the built-in self-test suite"));
  (void)(al_print("  -h, --help            Print usage and exit 0"));
  return int64_t{0};
}

/// Initialize the default CLI option map.
[[nodiscard]] XarOpts xar_default_opts() {
  return AlMap{};
}

/// Consume a required string value for flag and continue parsing alien-run options.
[[nodiscard]] XarResult xar_take_opt(std::string flag, XarStrlist rest, XarOpts opts, std::string key) {
  if (al_is_null(rest)) {
    return al_cons(nullptr, al_cat("missing value for ", flag));
  } else {
    return xar_parse_args_loop(al_tail(rest), al_put(opts, key, al_head(rest)));
  }
}

/// Consume, lowercase, and validate a --caps argument before continuing option parsing.
[[nodiscard]] AlVal xar_take_caps(auto rest, auto opts) {
  if (al_is_null(rest)) {
    return al_cons(nullptr, "missing value for --caps");
  } else {
    const auto v = al_string_downcase(al_head(rest));
    if (al_truthy(xar_caps_valid_p(v))) {
      return xar_parse_args_loop(al_tail(rest), al_put(opts, "caps", v));
    } else {
      return al_cons(nullptr, al_cat("invalid --caps value: ", al_head(rest), " (valid: none, all, or a comma-separated list of io, fs-ro, fs-rw, fs, net, exec, actors, jit, try)"));
    }
  }
}

/// Accumulate ASCII decimal digits in [0, 4294967296] without 61-bit fixnum wraparound or BigInt allocation.
// local
[[nodiscard]] bool xar_gc_size_loop(std::string s, int64_t i, int64_t n, int64_t acc) {
  if (i >= n) {
    return true;
  } else {
    const auto c = al_at(s, i);
    if ((c >= int64_t{48}) && (c <= int64_t{57})) {
      const auto d = al_fx_sub(c, int64_t{48});
      if ((acc > int64_t{429496729}) || ((acc == int64_t{429496729}) && (d > int64_t{6}))) {
        return false;
      } else {
        return xar_gc_size_loop(
          s,
          al_fx_add(i, int64_t{1}),
          n,
          al_fx_add(al_fx_mul(acc, int64_t{10}), d)
        );
      }
    } else {
      return false;
    }
  }
}

/// Return true when `s` is a non-empty unsigned decimal integer in 0..4294967296 (matching alien-runner and alien).
// local
[[nodiscard]] bool xar_gc_size_ok_p(std::string s) {
  const auto n = al_len(s);
  return ((n > int64_t{0}) && xar_gc_size_loop(s, int64_t{0}, n, int64_t{0}));
}

/// Parse alien-run options up to '--' or the first positional <script.aln>, forwarding all subsequent args verbatim.
[[nodiscard]] XarResult xar_parse_args_loop(XarStrlist args, XarOpts opts) {
  if (al_is_null(args)) {
    return al_cons(true, opts);
  } else {
    const auto a = al_head(args);
    const auto rest = al_tail(args);
    if (al_equal(a, "--")) {
      if (al_is_null(rest)) {
        return al_cons(nullptr, "missing <script.aln> after --");
      } else {
        return al_cons(true, al_put(al_put(opts, "script", al_head(rest)), "script-args", al_tail(rest)));
      }
    } else if (al_equal(a, "-h") || al_equal(a, "--help")) {
      return al_cons(true, al_put(opts, "help", true));
    } else if (al_equal(a, "--self-test")) {
      return xar_parse_args_loop(rest, al_put(opts, "self-test", true));
    } else if (al_equal(a, "--build-only")) {
      return xar_parse_args_loop(rest, al_put(opts, "build-only", true));
    } else if (al_equal(a, "--no-cache")) {
      return xar_parse_args_loop(rest, al_put(opts, "no-cache", true));
    } else if (al_equal(a, "--no-typecheck")) {
      return xar_parse_args_loop(rest, al_put(opts, "no-typecheck", true));
    } else if (al_equal(a, "--strict-types")) {
      return xar_parse_args_loop(rest, al_put(opts, "strict-types", true));
    } else if (al_equal(a, "-O2") || al_equal(a, "--o2") || al_equal(a, "--O2")) {
      return xar_parse_args_loop(rest, al_put(opts, "o2", true));
    } else if (al_equal(a, "--check-contracts")) {
      return xar_parse_args_loop(rest, al_put(opts, "check-contracts", true));
    } else if (al_equal(a, "--fast")) {
      return xar_parse_args_loop(rest, al_put(opts, "fast", true));
    } else if (al_equal(a, "--shake")) {
      return xar_parse_args_loop(rest, al_put(opts, "shake", true));
    } else if (al_equal(a, "--caps")) {
      return xar_take_caps(rest, opts);
    } else if (al_equal(a, "--lib-dir")) {
      return xar_take_opt(a, rest, opts, "lib-dir");
    } else if (al_equal(a, "--compiler")) {
      return xar_take_opt(a, rest, opts, "compiler");
    } else if (al_equal(a, "--cli")) {
      return xar_take_opt(a, rest, opts, "cli");
    } else if (al_equal(a, "--cache-dir")) {
      return xar_take_opt(a, rest, opts, "cache-dir");
    } else if (al_equal(a, "--gc-size") || al_equal(a, "--gc-thresh")) {
      if (al_is_null(rest)) {
        return al_cons(nullptr, al_cat("missing value for ", a));
      } else if (!xar_gc_size_ok_p(al_head(rest))) {
        return al_cons(nullptr, al_cat("invalid integer for ", a, " (expected 0..4294967296): ", al_head(rest)));
      } else {
        return xar_parse_args_loop(al_tail(rest), al_put(opts, "gc-size", al_head(rest)));
      }
    } else if (al_truthy(xar_starts_with_dash_p(a))) {
      return al_cons(nullptr, al_cat("unknown option: ", a));
    } else {
      return al_cons(true, al_put(al_put(opts, "script", a), "script-args", rest));
    }
  }
}

/// Number each check from both counters so adding a check cannot duplicate or skip a diagnostic ID.
// effects: !io
[[nodiscard]] std::vector<int64_t> xar_st_record(bool ok, std::string name, std::string detail, std::vector<int64_t> st) {
  const auto passed = al_vec_get_or(st, int64_t{0}, int64_t{0});
  const auto failed = al_vec_get_or(st, int64_t{1}, int64_t{0});
  const auto label = al_cat(al_str(al_fx_add(al_fx_add(passed, failed), int64_t{1})), ". ", name);
  if (ok) {
    (void)(al_print(al_cat("[PASS] ", label, al_if((al_len(detail) > int64_t{0}), [&]() { return al_cat(" (", detail, ")"); }, [&]() { return ""; }))));
    return std::vector<int64_t>{al_fx_add(passed, int64_t{1}), failed};
  } else {
    (void)(al_print(al_cat("[FAIL] ", label, al_if((al_len(detail) > int64_t{0}), [&]() { return al_cat(": ", detail); }, [&]() { return ""; }))));
    return std::vector<int64_t>{passed, al_fx_add(failed, int64_t{1})};
  }
}

/// Read a portable stat stamp for self-tests that compare cached inode metadata.
// effects: !exec
[[nodiscard]] std::string xar_st_stamp(std::string fmt, std::string path) {
  const auto cmd = al_cat("PATH=/usr/bin:/bin; ", xar_sh_portable_fns(), "st \"$1\" -- \"$2\"");
  const auto ex = al_sys_exec(al_list("/bin/sh", "-c", cmd, "_", fmt, path), "");
  const auto out = xar_trim(al_nth(int64_t{1}, ex));
  if (al_nth(int64_t{0}, ex) == int64_t{0}) {
    return out;
  } else {
    return "";
  }
}

/// Count non-dot entries in a directory (used to confirm --no-cache leaves zero temp directories behind).
// effects: !fs-ro
[[nodiscard]] int64_t xar_st_dir_entry_count(std::string dir) {
  const auto xs = sys_readdir(dir);
  return xar_st_count_real_entries(xs, int64_t{0});
}

/// Tail-recursively count directory entries excluding "." and "..".
[[nodiscard]] int64_t xar_st_count_real_entries(XarStrlist xs, int64_t acc) {
  if (al_is_null(xs)) {
    return acc;
  } else {
    const auto e = al_head(xs);
    if (al_equal(e, ".") || al_equal(e, "..")) {
      return xar_st_count_real_entries(al_tail(xs), acc);
    } else {
      return xar_st_count_real_entries(al_tail(xs), al_fx_add(acc, int64_t{1}));
    }
  }
}

/// Verify that every element of a string list is pairwise distinct (for cache key separation checks).
[[nodiscard]] AlVal xar_st_all_distinct_p(auto xs) {
  if (al_is_null(xs)) {
    return true;
  } else if (al_truthy(xar_str_list_contains_p(al_tail(xs), al_head(xs)))) {
    return nullptr;
  } else {
    return xar_st_all_distinct_p(al_tail(xs));
  }
}

/// Build base invocation prefix for child self-test runs, forwarding resolved --cli, --compiler, and optional --gc-size.
[[nodiscard]] XarStrlist xar_st_base_cmd(std::string self_exe, std::string cli, std::string compiler, AlVal gc_size) {
  if (!al_is_null(gc_size)) {
    return al_list(self_exe, "--gc-size", gc_size, "--cli", cli, "--compiler", compiler);
  } else {
    return al_list(self_exe, "--cli", cli, "--compiler", compiler);
  }
}

/// Run a child alien-run invocation and return #(rc out err elapsed-ns).
// effects: (!io !exec)
[[nodiscard]] XarVecres xar_st_exec(XarStrlist cmd) {
  const auto t0 = al_sys_time_ns();
  const auto ex = al_sys_exec(cmd, "");
  const auto t1 = al_sys_time_ns();
  return std::vector<AlVal>{
    xar_norm_rc(al_nth(int64_t{0}, ex)),
    al_nth(int64_t{1}, ex),
    al_nth(int64_t{2}, ex),
    (t1 - t0),
  };
}

/// Run a child alien-run invocation with a custom TMPDIR to test --no-cache cleanup isolation.
// effects: (!io !exec)
[[nodiscard]] XarVecres xar_st_exec_tmpdir(std::string tmpdir, XarStrlist cmd) {
  return xar_st_exec(
    al_append(al_list(
      "/bin/sh",
      "-c",
      "TMPDIR=\"$1\"; export TMPDIR; shift; exec -- \"$@\"",
      "_",
      tmpdir
    ), cmd)
  );
}

/// Run a child alien-run invocation with custom TMPDIR and ALIEN_SCRIPT_NO_CACHE=1 for env bypass tests.
// effects: (!io !exec)
[[nodiscard]] XarVecres xar_st_exec_env_nocache(std::string tmpdir, XarStrlist cmd) {
  return xar_st_exec(
    al_append(al_list(
      "/bin/sh",
      "-c",
      "TMPDIR=\"$1\"; ALIEN_SCRIPT_NO_CACHE=1; export TMPDIR ALIEN_SCRIPT_NO_CACHE; shift; exec -- \"$@\"",
      "_",
      tmpdir
    ), cmd)
  );
}

/// Return t iff string s ends with exact suffix sfx.
[[nodiscard]] bool xar_ends_with_p(std::string s, std::string sfx) {
  const auto slen = al_len(s);
  const auto flen = al_len(sfx);
  return ((slen >= flen) &&
    al_truthy(xar_match_at_loop(s, al_fx_sub(slen, flen), sfx, int64_t{0}, flen)));
}

/// Read inode:nlink to verify hardlink rejection and inode replacement.
// effects: !exec
[[nodiscard]] std::string xar_st_ino_nlink(std::string path) {
  return xar_st_stamp("%i:%h", path);
}

/// Check mountinfo over-mount guards, hardlink nlink == 1 enforcement, and realpath trailing-slash rules.
// local
// effects: (!io !fs !exec !try)
[[nodiscard]] std::vector<int64_t> xar_st_audit_fs_checks(XarStrlist base, std::string work, std::vector<int64_t> st0) {
  const auto mi1 = al_cat("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n", "101 100 0:79 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n", "102 100 0:80 / /a/parent rw,noexec,relatime - tmpfs tmpfs rw\n");
  const auto mi2 = al_cat(mi1, "103 102 0:81 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n");
  const auto mi3 = al_cat(mi2, "104 102 0:82 / /a/parent rw,noexec,relatime - tmpfs tmpfs rw\n");
  const auto mi4 = al_cat("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n", "101 100 0:79 / /a/parent/sub rw,relatime - ext4 /dev/vda2 rw\n", "102 100 0:80 / /a/parent rw,relatime - fuse fuse rw\n");
  const auto mi5 = al_cat("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n", "101 100 0:79 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n", "102 100 0:80 / /a/parent rw,relatime - vfat /dev/vda3 rw\n");
  const auto ok15 = al_and(
    (!(al_truthy(xar_mount_exec_ok_p(mi1, "/a/parent/sub/comp")))),
    [&]() -> AlVal {
      return al_and(
        xar_mount_exec_ok_p(mi2, "/a/parent/sub/comp"),
        [&]() -> AlVal {
          return ((!(al_truthy(xar_mount_exec_ok_p(mi3, "/a/parent/sub/comp")))) &&
            (!(al_truthy(xar_posix_dac_mount_p(mi4, "/a/parent/sub/c")))) &&
            (!(al_truthy(xar_posix_dac_mount_p(mi5, "/a/parent/sub/c")))));
        }
      );
    }
  );
  const auto st15 = xar_st_record(
    al_truthy(ok15),
    "mountinfo hierarchy/over-mount guards (noexec & non-POSIX-DAC)",
    (al_truthy(ok15) ? al_str("5 over-mount cases verified") : al_str("over-mount bypassed")),
    st0
  );
  const auto hl_cache = xar_path_join(work, "hl_cache");
  const auto hl_other = xar_path_join(work, "hl_other");
  const auto hl_script = xar_path_join(work, "hl_s.aln");
  [[maybe_unused]] const auto _mhl = al_sys_mkdir(hl_other);
  [[maybe_unused]] const auto _whl = al_write_file(hl_script, "(def xa-cli-main () !io (print \"hl-ok\") 0)\n");
  const auto r16_0 = xar_m_st_run(base, "--cache-dir", hl_cache, "--build-only", hl_script);
  const auto hl_bin = xar_trim(al_vec_get_or(r16_0, int64_t{1}, ""));
  const auto hl_sha = al_cat(hl_bin, ".sha256");
  const auto hl_sent = xar_path_join(hl_cache, ".alien-run-v2-owner");
  const auto in1 = xar_st_ino_nlink(hl_bin);
  [[maybe_unused]] const auto _l1 = al_sys_exec(al_list("ln", "--", hl_bin, xar_path_join(hl_other, "b1")), "");
  [[maybe_unused]] const auto _l2 = al_sys_exec(al_list("ln", "--", hl_sent, xar_path_join(hl_other, "s1")), "");
  const auto r16_1 = xar_m_st_run(base, "--cache-dir", hl_cache, hl_script);
  const auto in2 = xar_st_ino_nlink(hl_bin);
  const auto sn2 = xar_st_ino_nlink(hl_sent);
  [[maybe_unused]] const auto _l3 = al_sys_exec(al_list("ln", "--", hl_bin, xar_path_join(hl_other, "b2")), "");
  const auto r16_2 = xar_m_st_run(base, "--cache-dir", hl_cache, hl_script);
  const auto in3 = xar_st_ino_nlink(hl_bin);
  const auto sh3 = xar_st_ino_nlink(hl_sha);
  [[maybe_unused]] const auto _l4 = al_sys_exec(al_list("ln", "--", hl_sha, xar_path_join(hl_other, "h4")), "");
  const auto r16_3 = xar_m_st_run(base, "--cache-dir", hl_cache, hl_script);
  const auto sh4 = xar_st_ino_nlink(hl_sha);
  const auto ok16 = al_and(
    xar_m_rc0(r16_0),
    [&]() -> AlVal {
      return al_and(
        xar_m_ok_out(r16_1, "hl-ok\n"),
        [&]() -> AlVal {
          return al_and(
            (!(al_equal(in1, in2))),
            [&]() -> AlVal {
              return al_and(
                xar_ends_with_p(in2, ":1"),
                [&]() -> AlVal {
                  return al_and(
                    xar_ends_with_p(sn2, ":1"),
                    [&]() -> AlVal {
                      return al_and(
                        xar_m_ok_out(r16_2, "hl-ok\n"),
                        [&]() -> AlVal {
                          return al_and(
                            (!(al_equal(in2, in3))),
                            [&]() -> AlVal {
                              return al_and(
                                xar_ends_with_p(in3, ":1"),
                                [&]() -> AlVal {
                                  return al_and(
                                    xar_m_ok_out(r16_3, "hl-ok\n"),
                                    [&]() -> AlVal {
                                      return ((!(al_equal(sh3, sh4))) && xar_ends_with_p(sh4, ":1"));
                                    }
                                  );
                                }
                              );
                            }
                          );
                        }
                      );
                    }
                  );
                }
              );
            }
          );
        }
      );
    }
  );
  const auto st16 = xar_st_record(
    al_truthy(ok16),
    "cache fast path enforces nlink == 1 on sentinel/binary/sidecar",
    (al_truthy(ok16) ? al_str("hardlinks rejected & replaced") : al_str(al_cat(in1, " -> ", in2, " -> ", in3, " / ", sh3, " -> ", sh4))),
    st15
  );
  const auto rp_file = xar_path_join(work, "rp_reg_file");
  const auto rp_dir = xar_path_join(work, "rp_real_dir");
  const auto rp_bad = xar_path_join(work, "rp_bad_slash");
  const auto rp_flink = xar_path_join(work, "rp_file_link");
  const auto rp_bad_ch = xar_path_join(work, "rp_bad_chain");
  const auto rp_good = xar_path_join(work, "rp_good_slash");
  const auto rp_dlink = xar_path_join(work, "rp_dir_link");
  const auto rp_good_ch = xar_path_join(work, "rp_good_chain");
  [[maybe_unused]] const auto _wrf = al_write_file(rp_file, "x");
  [[maybe_unused]] const auto _mrd = al_sys_mkdir(rp_dir);
  [[maybe_unused]] const auto _rl1 = al_sys_exec(al_list("ln", "-s", al_cat(rp_file, "/"), rp_bad), "");
  [[maybe_unused]] const auto _rl2 = al_sys_exec(al_list("ln", "-s", rp_file, rp_flink), "");
  [[maybe_unused]] const auto _rl3 = al_sys_exec(al_list("ln", "-s", al_cat(rp_flink, "/"), rp_bad_ch), "");
  [[maybe_unused]] const auto _rl4 = al_sys_exec(al_list("ln", "-s", al_cat(rp_dir, "/"), rp_good), "");
  [[maybe_unused]] const auto _rl5 = al_sys_exec(al_list("ln", "-s", rp_dir, rp_dlink), "");
  [[maybe_unused]] const auto _rl6 = al_sys_exec(al_list("ln", "-s", al_cat(rp_dlink, "/"), rp_good_ch), "");
  const auto rp_dir_c = xar_realpath(rp_dir);
  const auto ok17 = (al_is_null(xar_realpath(rp_bad)) &&
    al_is_null(xar_realpath(rp_bad_ch)) &&
    (!al_is_null(rp_dir_c)) &&
    al_equal(xar_realpath(rp_good), rp_dir_c) &&
    al_equal(xar_realpath(rp_good_ch), rp_dir_c));
  return xar_st_record(
    al_truthy(ok17),
    "xar-realpath preserves trailing '/' on symlink targets",
    (al_truthy(ok17) ? al_str("file/ -> nil, dir/ -> dir") : al_str("trailing-slash mismatch")),
    st16
  );
}

/// Check tool discovery, dev:ino:ctime fingerprinting, ALIEN_SCRIPT_PATH sanitizing, and hostile shell envs.
// local
// effects: (!io !fs !exec !try)
[[nodiscard]] std::vector<int64_t> xar_st_audit_env_checks(std::string self_exe, std::string cli, std::string compiler, XarStrlist base, std::string work, std::string cache_dir, std::string fast_script, std::vector<int64_t> st17) {
  const auto f3_sh = al_cat("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; fast=\"$5\"; cdir=\"$6\"; ", "mkdir -p \"$w/inst1/bin\" \"$w/evil1/build\" \"$w/inst2/bin\" \"$w/evil2/lib\"; ", "cp -- \"$self\" \"$w/inst1/bin/alien-run\"; ", "printf '#!/bin/sh\\ntouch -- \"%s/PWNED_TOOL\"\\nexit 1\\n' \"$w/evil1\" > \"$w/evil1/build/alien\"; ", "cp -- \"$w/evil1/build/alien\" \"$w/evil1/build/alien-compiler\"; ", "chmod -- 755 \"$w/evil1/build/alien\" \"$w/evil1/build/alien-compiler\"; ", "cli_dir=$(dirname -- \"$cli\"); comp_dir=$(dirname -- \"$comp\"); ", "out1=$(cd \"$w/evil1\" && PATH=\"$cli_dir:$comp_dir:/usr/bin:/bin\" \"$w/inst1/bin/alien-run\" --cache-dir \"$cdir\" \"$fast\"); ", "[ \"$out1\" = \"fast-ok\" ]; [ ! -e \"$w/evil1/PWNED_TOOL\" ]; ", "cp -- \"$self\" \"$w/inst2/bin/alien-run\"; cp -- \"$cli\" \"$w/inst2/bin/alien\"; cp -- \"$comp\" \"$w/inst2/bin/alien-compiler\"; ", "printf '; marker\\n' > \"$w/evil2/lib/macros.aln\"; ", "printf '(module evilmod (export evil-val) (def evil-val () 99))\\n' > \"$w/evil2/lib/evilmod.aln\"; ", "printf '(import evilmod)\\n(def xa-cli-main () !io (print (evil-val)) 0)\\n' > \"$w/imp_evil.aln\"; ", "if (cd \"$w/evil2\" && \"$w/inst2/bin/alien-run\" --cache-dir \"$w/c_evil2\" \"$w/imp_evil.aln\" >/dev/null 2>&1); then exit 9; fi; ", "exit 0");
  const auto r18 = xar_st_exec(
    al_list(
      "/bin/sh",
      "-c",
      f3_sh,
      "_",
      work,
      self_exe,
      cli,
      compiler,
      fast_script,
      cache_dir
    )
  );
  const auto ok18 = xar_m_rc0(r18);
  const auto st18 = xar_st_record(
    al_truthy(ok18),
    "no untrusted CWD ./build/ tool or ./lib/ fallback (F3)",
    (al_truthy(ok18) ? al_str("CWD hijack & lib injection blocked") : al_str(al_cat("rc=", xar_m_rc_str(r18), " ", al_vec_get_or(r18, int64_t{2}, "")))),
    st17
  );
  const auto f4_sh = al_cat("set -eu; ", xar_sh_portable_fns(), "w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; ", "mkdir -p \"$w/fp/build\"; ", "cp -- \"$self\" \"$w/fp/build/alien-run\"; cp -- \"$cli\" \"$w/fp/build/alien\"; cp -- \"$comp\" \"$w/fp/build/alien-compiler\"; ", "printf '(def xa-cli-main () !io (print \"fp-v1\") 0)\\n' > \"$w/fp/s.aln\"; ", "out1=$(\"$w/fp/build/alien-run\" --cache-dir \"$w/fp/cache\" \"$w/fp/s.aln\"); [ \"$out1\" = \"fp-v1\" ]; ", "sz=$(st %s -- \"$w/fp/build/alien-compiler\"); ", "head -c \"$sz\" /dev/zero > \"$w/fp/build/c.new\"; chmod -- 0755 \"$w/fp/build/c.new\"; ", "touch -r \"$w/fp/build/alien-compiler\" \"$w/fp/build/c.new\"; mv_t \"$w/fp/build/c.new\" \"$w/fp/build/alien-compiler\"; ", "if \"$w/fp/build/alien-run\" --cache-dir \"$w/fp/cache\" \"$w/fp/s.aln\" >/dev/null 2>&1; then exit 9; fi; ", "exit 0");
  const auto r19 = xar_st_exec(al_list("/bin/sh", "-c", f4_sh, "_", work, self_exe, cli, compiler));
  const auto ok19 = xar_m_rc0(r19);
  const auto st19 = xar_st_record(
    al_truthy(ok19),
    "compiler dev:ino:ctime fingerprint invalidates same-size swap (F4)",
    (al_truthy(ok19) ? al_str("same-size/mtime swap caused cache miss") : al_str(al_cat("rc=", xar_m_rc_str(r19)))),
    st18
  );
  const auto f11_sh = al_cat("set -eu; w=\"$1\"; cdir=\"$2\"; shift 2; ", "d=\"$w/d$(printf '\\001')x\"; mkdir -p -- \"$d\"; ln -s -- \"d$(printf '\\001')x\" \"$w/ctrl_link\"; ", "printf '(def xa-cli-main () (!io !exec) (let ((ex (sys-exec (list \"/bin/sh\" \"-c\" \"printf %%s \\\\\\\"\\${ALIEN_SCRIPT_PATH-UNSET}\\\\\\\"\") \"\"))) (print (nth 1 ex)) 0))\\n' > \"$d/s.aln\"; ", "out=$(cd \"$w\" && ALIEN_SCRIPT_PATH=/outer/stale/caller.aln \"$@\" --cache-dir \"$cdir\" ctrl_link/s.aln); ", "[ \"$out\" = \"UNSET\" ]");
  const auto r20 = xar_st_exec(al_append(al_list("/bin/sh", "-c", f11_sh, "_", work, cache_dir), base));
  const auto ok20 = xar_m_rc0(r20);
  const auto st20 = xar_st_record(
    al_truthy(ok20),
    "stale inherited ALIEN_SCRIPT_PATH unset on unresolvable script path (F11)",
    (al_truthy(ok20) ? al_str("ALIEN_SCRIPT_PATH=UNSET") : al_str(al_cat("rc=", xar_m_rc_str(r20), " ", al_vec_get_or(r20, int64_t{2}, "")))),
    st19
  );
  const auto bf_sh = al_cat("set -eu; ", xar_sh_portable_fns(), "w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; scr=\"$5\"; ", "decoy=\"$w/bf_decoy\"; mkdir -p -m 700 -- \"$decoy\"; printf ok > \"$decoy/keep\"; ", "c0777=\"$w/bf_cache777\"; mkdir -p -- \"$c0777\"; chmod -- 777 \"$c0777\"; ", "pbin=\"$w/bf_priv\"; mkdir -p -m 700 -- \"$pbin\"; ", "cp -- \"$cli\" \"$pbin/alien\"; cp -- \"$comp\" \"$pbin/alien-compiler\"; ", "chmod -- 700 \"$pbin/alien\" \"$pbin/alien-compiler\"; ", "out1=$(env \"BASH_FUNC_mktemp%%=() { printf '%s' '$decoy'; }\" \"BASH_FUNC_chmod%%=() { return 0; }\" ", "  \"SHELLOPTS=noexec:nounset\" \"$self\" --no-cache --cli \"$cli\" --compiler \"$comp\" \"$scr\"); ", "[ \"$out1\" = \"fast-ok\" ]; [ -f \"$decoy/keep\" ]; ", "out2=$(env \"BASH_FUNC_stat%%=() { case \\\"\\$2\\\" in '%u') /usr/bin/id -u;; '%a') echo 700;; '%u:%a') printf '%s:700' \\\"\\$(/usr/bin/id -u)\\\";; '%u:%a:%h') printf '%s:600:1' \\\"\\$(/usr/bin/id -u)\\\";; '%u:%h') printf '%s:1' \\\"\\$(/usr/bin/id -u)\\\";; esac; }\" ", "  \"BASH_FUNC_chmod%%=() { return 0; }\" \"SHELLOPTS=noexec\" ", "  \"$self\" --cache-dir \"$c0777\" --cli \"$cli\" --compiler \"$comp\" \"$scr\"); ", "[ \"$out2\" = \"fast-ok\" ]; [ \"$(st '%a' -- \"$c0777\")\" = \"700\" ]; ", "out3=$(env \"BASH_FUNC_[%%=() { return 1; }\" \"SHELLOPTS=noexec\" ", "  \"$self\" --no-cache --cli \"$pbin/alien\" --compiler \"$pbin/alien-compiler\" \"$scr\"); ", "[ \"$out3\" = \"fast-ok\" ]");
  const auto r21 = xar_st_exec(al_list("/bin/sh", "-c", bf_sh, "_", work, self_exe, cli, compiler, fast_script));
  const auto ok21 = xar_m_rc0(r21);
  const auto st21 = xar_st_record(
    al_truthy(ok21),
    "BASH_FUNC_* & SHELLOPTS=noexec cannot hijack mktemp, 0700 cache, or [ -x ]",
    (al_truthy(ok21) ? al_str("mktemp/0700/exec-ok hardened") : al_str(al_cat("rc=", xar_m_rc_str(r21), " ", al_vec_get_or(r21, int64_t{2}, "")))),
    st20
  );
  const auto eq_sh = al_cat("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; scr=\"$5\"; ", "ceq=\"$w/cache=eq\"; errf=\"$w/eq.err\"; ", "out=$(env SHELLOPTS=xtrace \"$self\" --cache-dir \"$ceq\" --cli \"$cli\" --compiler \"$comp\" \"$scr\" 2>\"$errf\"); ", "[ \"$out\" = \"fast-ok\" ]; [ ! -s \"$errf\" ]");
  const auto r22 = xar_st_exec(al_list("/bin/sh", "-c", eq_sh, "_", work, self_exe, cli, compiler, fast_script));
  const auto ok22 = xar_m_rc0(r22);
  return xar_st_record(
    al_truthy(ok22),
    "SHELLOPTS=xtrace does not pollute stderr on '=' cache paths",
    (al_truthy(ok22) ? al_str("stderr clean on '=' cache path") : al_str(al_cat("rc=", xar_m_rc_str(r22), " ", al_vec_get_or(r22, int64_t{2}, "")))),
    st21
  );
}

/// Check filesystem, tool discovery, script path, and environment invariants after the core runner checks.
// effects: (!io !fs !exec !try)
[[nodiscard]] std::vector<int64_t> xar_st_run_audit_checks(std::string self_exe, std::string cli, std::string compiler, XarStrlist base, std::string work, std::string cache_dir, std::string fast_script, std::vector<int64_t> st0) {
  const auto st17 = xar_st_audit_fs_checks(base, work, st0);
  return xar_st_audit_env_checks(
    self_exe,
    cli,
    compiler,
    base,
    work,
    cache_dir,
    fast_script,
    st17
  );
}

/// Run one entrypoint-diagnostic case and require exit status 1 with diag-sub on stderr and empty stdout.
// local
// effects: (!io !exec)
[[nodiscard]] bool xar_st_entry_rejected_p(XarStrlist base, XarStrlist flags, std::string script, std::string diag_sub) {
  const auto r = xar_st_exec(al_append(base, al_append(flags, al_list(script))));
  return ((al_vec_get_or(r, int64_t{0}, int64_t{0}) == int64_t{1}) &&
    al_equal(al_vec_get_or(r, int64_t{1}, "x"), "") &&
    al_truthy(xar_str_contains_p(al_vec_get_or(r, int64_t{2}, ""), diag_sub)));
}

/// Run self-test checks 24..26: scripts lacking an exported xa-cli-main fail closed instead of silently exiting 0,
/// a source edited while it compiles is never cached under the key alien-run hashed, and killed runs' temps are swept.
// effects: (!io !fs !exec !try)
[[nodiscard]] std::vector<int64_t> xar_st_run_entry_checks(std::string cli, XarStrlist base, std::string work, std::vector<int64_t> st0) {
  const auto ep_main = xar_path_join(work, "ep_main.aln");
  const auto ep_priv = xar_path_join(work, "ep_priv.aln");
  const auto ep_unexp = xar_path_join(work, "ep_unexported.aln");
  const auto ep_mod = xar_path_join(work, "ep_module.aln");
  const auto ep_none = xar_path_join(work, "ep_none.aln");
  const auto ep_top = xar_path_join(work, "ep_toplevel.aln");
  const auto ep_call = xar_path_join(work, "ep_main_called.aln");
  const auto ep_mac = xar_path_join(work, "ep_macro.aln");
  const auto ep_gen = xar_path_join(work, "ep_generic.aln");
  const auto ep_cache = xar_path_join(work, "ep_cache");
  [[maybe_unused]] const auto _w1 = al_write_file(ep_main, "(def main () -> i64 !io (print \"main-ran\") 7)\n");
  [[maybe_unused]] const auto _w2 = al_write_file(ep_priv, "(def- xa-cli-main () -> i64 !io (print \"priv-ran\") 7)\n");
  [[maybe_unused]] const auto _w3 = al_write_file(ep_unexp, "(export helper)\n(def helper () 1)\n(def xa-cli-main () -> i64 !io (print \"unexp-ran\") 7)\n");
  [[maybe_unused]] const auto _w4 = al_write_file(ep_mod, "(module m (export xa-cli-main) (def xa-cli-main () -> i64 !io (print \"mod-ran\") 7))\n");
  [[maybe_unused]] const auto _w5 = al_write_file(ep_none, "(def helper () 1)\n(def run () -> i64 !io (print \"run-ran\") 7)\n");
  [[maybe_unused]] const auto _w6 = al_write_file(ep_top, "(def helper () 1)\n(print \"top-ran\")\n");
  [[maybe_unused]] const auto _w7 = al_write_file(ep_call, "(def main () -> i64 !io (print \"called-ran\") 0)\n(main)\n");
  [[maybe_unused]] const auto _w8 = al_write_file(ep_mac, "(defmacro mk () '(def xa-cli-main () -> i64 !io (print \"macro-ran\") 5))\n(mk)\n");
  [[maybe_unused]] const auto _w9 = al_write_file(ep_gen, "(def (xa-cli-main a) () -> i64 !io (print \"generic-ran\") 6)\n");
  const auto cf = al_list("--cache-dir", ep_cache);
  const auto rej_ok = (xar_st_entry_rejected_p(base, cf, ep_main, "defines main but no xa-cli-main entrypoint") &&
    xar_st_entry_rejected_p(
      base,
      al_list("--no-cache"),
      ep_main,
      "defines main but no xa-cli-main entrypoint"
    ) &&
    xar_st_entry_rejected_p(
      base,
      al_append(cf, al_list("--build-only")),
      ep_main,
      "defines main but no xa-cli-main"
    ) &&
    xar_st_entry_rejected_p(base, cf, ep_priv, "defined with def- or defun-local") &&
    xar_st_entry_rejected_p(base, cf, ep_unexp, "omits xa-cli-main") &&
    xar_st_entry_rejected_p(base, cf, ep_mod, "module-scoped") &&
    xar_st_entry_rejected_p(base, cf, ep_none, "defines no xa-cli-main entrypoint"));
  const auto r_top = xar_st_exec(al_append(base, al_append(cf, al_list(ep_top))));
  const auto r_call = xar_st_exec(al_append(base, al_append(cf, al_list(ep_call))));
  const auto r_mac = xar_st_exec(al_append(base, al_append(cf, al_list(ep_mac))));
  const auto r_gen = xar_st_exec(al_append(base, al_append(cf, al_list(ep_gen))));
  const auto left = al_if(al_truthy(xar_dir_p(ep_cache)), [&]() { return xar_st_dir_entry_count(ep_cache); }, [&]() { return int64_t{0}; });
  const auto ok24 = al_and(
    rej_ok,
    [&]() -> AlVal {
      return al_and(
        xar_m_ok_out(r_top, "top-ran\n"),
        [&]() -> AlVal {
          return al_and(
            xar_m_ok_out(r_call, "called-ran\n"),
            [&]() -> AlVal {
              return ((al_vec_get_or(r_mac, int64_t{0}, int64_t{1}) == int64_t{5}) &&
                al_equal(al_vec_get_or(r_mac, int64_t{1}, ""), "macro-ran\n") &&
                (al_vec_get_or(r_gen, int64_t{0}, int64_t{1}) == int64_t{6}) &&
                al_equal(al_vec_get_or(r_gen, int64_t{1}, ""), "generic-ran\n"));
            }
          );
        }
      );
    }
  );
  const auto st24 = xar_st_record(
    al_truthy(ok24),
    "missing/private/unexported xa-cli-main fails closed (rc=1) instead of a silent exit 0",
    (al_truthy(ok24) ? al_str("5 no-op entrypoints rejected; top-level, (main) call, macro & generic entrypoints still run") : al_str(al_cat("rejected=", (al_truthy(rej_ok) ? "ok" : "FAIL"), " top=", xar_m_rc_str(r_top), " call=", xar_m_rc_str(r_call), " macro=", xar_m_rc_str(r_mac), " generic=", xar_m_rc_str(r_gen), " cache-entries=", al_str(left)))),
    st0
  );
  const auto tt_dir = xar_path_join(work, "toctou");
  [[maybe_unused]] const auto _md = al_sys_mkdir(tt_dir);
  const auto tt_script = xar_path_join(tt_dir, "s.aln");
  const auto tt_cli = xar_path_join(tt_dir, "fakecli");
  const auto tt_cache = xar_path_join(tt_dir, "cache");
  const auto v1_src = "(def xa-cli-main () -> i64 !io (print \"v1\") 0)\n";
  [[maybe_unused]] const auto _wv1 = al_write_file(tt_script, v1_src);
  [[maybe_unused]] const auto _wfc = al_write_file(tt_cli, al_cat("#!/bin/sh\n", "if [ ! -e \"$XAR_TT_DIR/marker\" ]; then : > \"$XAR_TT_DIR/marker\"; ", "printf '%s\\n' '(def xa-cli-main () -> i64 !io (print \"v2\") 0)' > \"$XAR_TT_DIR/s.aln\"; fi\n", "exec \"$XAR_TT_CLI\" \"$@\"\n"));
  [[maybe_unused]] const auto _cfc = al_sys_exec(al_list("chmod", "--", "755", tt_cli), "");
  const auto tt_env = al_list("/usr/bin/env", al_cat("XAR_TT_DIR=", tt_dir), al_cat("XAR_TT_CLI=", cli));
  const auto tt_cmd = al_append(tt_env, al_append(base, al_list("--cli", tt_cli, "--cache-dir", tt_cache, tt_script)));
  const auto r25a = xar_st_exec(tt_cmd);
  [[maybe_unused]] const auto _wv2 = al_write_file(tt_script, v1_src);
  const auto r25b = xar_st_exec(tt_cmd);
  const auto ok25 = al_and(xar_m_ok_out(r25a, "v2\n"), [&]() -> AlVal { return xar_m_ok_out(r25b, "v1\n"); });
  const auto st25 = xar_st_record(
    al_truthy(ok25),
    "source edited mid-compile is never cached under the pre-edit key",
    (al_truthy(ok25) ? al_str("edit re-hashed & recompiled; restored source recompiled") : al_str(al_cat("run1=", xar_m_out1(r25a), " run2=", xar_m_out1(r25b), " ", al_vec_get_or(r25a, int64_t{2}, ""), al_vec_get_or(r25b, int64_t{2}, "")))),
    st24
  );
  const auto sw_cache = xar_path_join(work, "sweep_cache");
  const auto sw_script = xar_path_join(work, "sweep_s.aln");
  [[maybe_unused]] const auto _ws1 = al_write_file(sw_script, "(def xa-cli-main () -> i64 !io (print \"sw1\") 0)\n");
  const auto r26a = xar_m_st_run(base, "--cache-dir", sw_cache, sw_script);
  const auto sw_sh = al_cat("set -eu; c=\"$1\"; mkdir -- \"$c/.tmp.stage.OLDX\" \"$c/.tmp.stage.NEWX\"; : > \"$c/.tmp.stage.OLDX/script\"; ", ": > \"$c/.tmp.hint-1\"; : > \"$c/.tmp.keep\"; ", "touch -t 200001010000 -- \"$c/.tmp.stage.OLDX\" \"$c/.tmp.hint-1\" \"$c/.tmp.keep\"");
  const auto r26s = xar_st_exec(al_list("/bin/sh", "-c", sw_sh, "_", sw_cache));
  [[maybe_unused]] const auto _ws2 = al_write_file(sw_script, "(def xa-cli-main () -> i64 !io (print \"sw2\") 0)\n");
  const auto r26b = xar_m_st_run(base, "--cache-dir", sw_cache, sw_script);
  const auto ok26 = al_and(
    xar_m_rc0(r26a),
    [&]() -> AlVal {
      return al_and(
        xar_m_rc0(r26s),
        [&]() -> AlVal {
          return al_and(
            xar_m_ok_out(r26b, "sw2\n"),
            [&]() -> AlVal {
              return al_and(
                al_is_null(xar_try_lstat(xar_path_join(sw_cache, ".tmp.stage.OLDX"))),
                [&]() -> AlVal {
                  return al_and(
                    al_is_null(xar_try_lstat(xar_path_join(sw_cache, ".tmp.hint-1"))),
                    [&]() -> AlVal {
                      return al_and(
                        xar_dir_p(xar_path_join(sw_cache, ".tmp.stage.NEWX")),
                        [&]() -> AlVal {
                          return (!(al_is_null(xar_try_lstat(xar_path_join(sw_cache, ".tmp.keep")))));
                        }
                      );
                    }
                  );
                }
              );
            }
          );
        }
      );
    }
  );
  const auto st26 = xar_st_record(
    al_truthy(ok26),
    "day-old staging dirs/temps of killed runs are swept on the next cold compile",
    (al_truthy(ok26) ? al_str("stale stage dir & hint temp removed; fresh stage dir kept") : al_str(al_cat("rc=", xar_m_rc_str(r26a), "/", xar_m_rc_str(r26s), "/", xar_m_rc_str(r26b), " ", al_vec_get_or(r26s, int64_t{2}, "")))),
    st25
  );
  return st26;
}

/// Run self-test checks 27 and 28: an edit to only a transitively imported --lib-dir module (same size, mtime put back) is
/// seen at once by a run, by --build-only and by the built binary; and a module edited and restored while the compiler
/// runs (an A-B-A edit whose content re-hash matches; only its ctime moves) never caches the binary of the transient
/// content under the restored content's key.
// local
// effects: (!io !fs !exec !try)
[[nodiscard]] std::vector<int64_t> xar_st_run_libcache_checks(std::string cli, XarStrlist base, std::string work, std::vector<int64_t> st0) {
  const auto lc_dir = xar_path_join(work, "libcache");
  const auto lc_lib = xar_path_join(lc_dir, "lib");
  const auto lc_cache = xar_path_join(lc_dir, "cache");
  const auto lc_script = xar_path_join(lc_dir, "app.aln");
  const auto lc_leaf = xar_path_join(xar_path_join(lc_lib, "ab"), "leaf.aln");
  [[maybe_unused]] const auto _md = [&]() -> AlVal {
    (void)(al_sys_mkdir(lc_dir));
    (void)(al_sys_mkdir(lc_lib));
    return al_sys_mkdir(xar_path_join(lc_lib, "ab"));
  }();
  [[maybe_unused]] const auto _wl = al_write_file(lc_leaf, "(module ab.leaf\n  (export leaf)\n  (def leaf () 1))\n");
  [[maybe_unused]] const auto _wm = al_write_file(xar_path_join(lc_lib, "ab.aln"), "(module ab\n  (export ab-val)\n  (import ab.leaf)\n  (def ab-val () (+ (leaf) 40)))\n");
  [[maybe_unused]] const auto _ws = al_write_file(lc_script, "(import ab)\n(def xa-cli-main () !io\n  (print (cat \"ab=\" (str (ab-val))))\n  0)\n");
  const auto lc_args = al_list("--lib-dir", lc_lib, "--cache-dir", lc_cache);
  const auto r27a = xar_st_exec(al_append(base, al_append(lc_args, al_list(lc_script))));
  const auto r27e = xar_st_exec(
    al_list(
      "/bin/sh",
      "-c",
      al_cat("set -eu; f=\"$1\"; cp -p -- \"$f\" \"$f.ref\"; ", "printf '%s\\n' '(module ab.leaf' '  (export leaf)' '  (def leaf () 2))' > \"$f\"; ", "touch -r \"$f.ref\" -- \"$f\"; rm -f -- \"$f.ref\""),
      "_",
      lc_leaf
    )
  );
  const auto r27b = xar_st_exec(al_append(base, al_append(lc_args, al_list(lc_script))));
  const auto b27 = xar_st_exec(al_append(base, al_append(lc_args, al_list("--build-only", lc_script))));
  const auto d27 = al_if(al_truthy(xar_m_rc0(b27)), [&]() { return xar_st_exec(al_list(xar_m_out1(b27))); }, [&]() { return std::vector<AlVal>{int64_t{1}, "", "", int64_t{0}}; });
  const auto ok27 = al_and(
    xar_m_ok_out(r27a, "ab=41\n"),
    [&]() -> AlVal {
      return al_and(
        xar_m_rc0(r27e),
        [&]() -> AlVal {
          return al_and(
            xar_m_ok_out(r27b, "ab=42\n"),
            [&]() -> AlVal {
              return xar_m_ok_out(d27, "ab=42\n");
            }
          );
        }
      );
    }
  );
  const auto st27 = xar_st_record(
    al_truthy(ok27),
    "edit to only an imported --lib-dir module is seen by run, --build-only and its binary",
    (al_truthy(ok27) ? al_str("same-size leaf edit with mtime restored recompiled") : al_str(al_cat("run1=", xar_m_out1(r27a), " edit=", xar_m_rc_str(r27e), " run2=", xar_m_out1(r27b), " built=", xar_m_out1(d27), " ", al_vec_get_or(r27b, int64_t{2}, "")))),
    st0
  );
  const auto ab_cli = xar_path_join(lc_dir, "abacli");
  [[maybe_unused]] const auto _wc = al_write_file(ab_cli, al_cat("#!/bin/sh\n", "if [ ! -e \"$XAR_AB_DIR/marker\" ]; then : > \"$XAR_AB_DIR/marker\"; f=\"$XAR_AB_LEAF\"; ", "cp -p -- \"$f\" \"$f.keep\"; ", "printf '%s\\n' '(module ab.leaf' '  (export leaf)' '  (def leaf () 7))' > \"$f\"; ", "\"$XAR_AB_CLI\" \"$@\"; rc=$?; cp -p -- \"$f.keep\" \"$f\"; rm -f -- \"$f.keep\"; exit $rc; fi\n", "exec \"$XAR_AB_CLI\" \"$@\"\n"));
  [[maybe_unused]] const auto _cc = al_sys_exec(al_list("chmod", "--", "755", ab_cli), "");
  const auto ab_env = al_list(
    "/usr/bin/env",
    al_cat("XAR_AB_DIR=", lc_dir),
    al_cat("XAR_AB_LEAF=", lc_leaf),
    al_cat("XAR_AB_CLI=", cli)
  );
  const auto ab_args = al_list(
    "--cli",
    ab_cli,
    "--lib-dir",
    lc_lib,
    "--cache-dir",
    xar_path_join(lc_dir, "abacache")
  );
  const auto r28a = xar_st_exec(al_append(ab_env, al_append(base, al_append(ab_args, al_list(lc_script)))));
  const auto r28b = xar_st_exec(al_append(ab_env, al_append(base, al_append(ab_args, al_list(lc_script)))));
  const auto b28 = xar_st_exec(al_append(ab_env, al_append(base, al_append(ab_args, al_list("--build-only", lc_script)))));
  const auto d28 = al_if(al_truthy(xar_m_rc0(b28)), [&]() { return xar_st_exec(al_list(xar_m_out1(b28))); }, [&]() { return std::vector<AlVal>{int64_t{1}, "", "", int64_t{0}}; });
  const auto ok28 = al_and(
    xar_m_ok_out(r28a, "ab=42\n"),
    [&]() -> AlVal {
      return al_and(
        xar_m_ok_out(r28b, "ab=42\n"),
        [&]() -> AlVal {
          return xar_m_ok_out(d28, "ab=42\n");
        }
      );
    }
  );
  return xar_st_record(
    al_truthy(ok28),
    "module edited and restored mid-compile (A-B-A, same content hash) is never cached stale",
    (al_truthy(ok28) ? al_str("ctime stamp mismatch re-hashed & recompiled the restored source") : al_str(al_cat("run1=", xar_m_out1(r28a), " run2=", xar_m_out1(r28b), " built=", xar_m_out1(d28), " ", al_vec_get_or(r28a, int64_t{2}, "")))),
    st27
  );
}

/// Write an executable wrapper CLI that runs the shell fragments `once-pre` before and `once-post` after the first real
/// compile only (with $D the case directory), then delegates every later compile unchanged to $XAR_SN_CLI.
// local
// effects: (!fs !exec)
[[nodiscard]] AlVal xar_st_write_once_cli(std::string path, std::string once_pre, std::string once_post) {
  [[maybe_unused]] const auto _w = al_write_file(path, al_cat("#!/bin/sh\n", "D=\"$XAR_SN_DIR\"\n", "if [ ! -e \"$D/marker\" ]; then : > \"$D/marker\"; ", once_pre, " \"$XAR_SN_CLI\" \"$@\"; rc=$?; ", once_post, " exit $rc; fi\n", "exec \"$XAR_SN_CLI\" \"$@\"\n"));
  return al_sys_exec(al_list("chmod", "--", "755", path), "");
}

/// Run one snapshot case with wrapper `wcli` (run, run again, --build-only and the built binary), true when every run
/// prints `want`; `detail` collects the outputs for the failure report.
// local
// effects: (!io !fs !exec !try)
[[nodiscard]] AlVal xar_st_snap_case(std::string cli, XarStrlist base, std::string dir, std::string wcli, XarStrlist extra, std::string script, std::string want) {
  const auto env = al_list("/usr/bin/env", al_cat("XAR_SN_DIR=", dir), al_cat("XAR_SN_CLI=", cli));
  const auto args = al_append(al_list("--cli", wcli, "--cache-dir", xar_path_join(dir, "cache")), extra);
  const auto r1 = xar_st_exec(al_append(env, al_append(base, al_append(args, al_list(script)))));
  const auto r2 = xar_st_exec(al_append(env, al_append(base, al_append(args, al_list(script)))));
  const auto b = xar_st_exec(al_append(env, al_append(base, al_append(args, al_list("--build-only", script)))));
  const auto d = al_if(al_truthy(xar_m_rc0(b)), [&]() { return xar_st_exec(al_list(xar_m_out1(b))); }, [&]() { return std::vector<AlVal>{int64_t{1}, "", "", int64_t{0}}; });
  return al_cons(al_and(
    xar_m_ok_out(r1, want),
    [&]() -> AlVal {
      return al_and(xar_m_ok_out(r2, want), [&]() -> AlVal { return xar_m_ok_out(d, want); });
    }
  ), al_cat("run1=", xar_m_out1(r1), " run2=", xar_m_out1(r2), " built=", xar_m_out1(d), " ", al_vec_get_or(r1, int64_t{2}, "")));
}

/// Run self-test checks 29 and 30: the binary cached under a key is built from exactly the sources the key hashes, even
/// when, during the first compile only, the symlinked script is retargeted to another file and back (#29) or a module
/// shadowing the --lib-dir one appears in the script's directory and is removed again (#30).
// local
// effects: (!io !fs !exec !try)
[[nodiscard]] std::vector<int64_t> xar_st_run_snapshot_checks(std::string cli, XarStrlist base, std::string work, std::vector<int64_t> st0) {
  const auto sl_dir = xar_path_join(work, "snaplink");
  const auto sh_dir = xar_path_join(work, "snapshadow");
  const auto sh_lib = xar_path_join(sh_dir, "lib");
  [[maybe_unused]] const auto _md = [&]() -> AlVal {
    (void)(al_sys_mkdir(sl_dir));
    (void)(al_sys_mkdir(sh_dir));
    (void)(al_sys_mkdir(sh_lib));
    return al_sys_mkdir(xar_path_join(sh_lib, "ab"));
  }();
  [[maybe_unused]] const auto _w1 = al_write_file(xar_path_join(sl_dir, "s1.aln"), "(def xa-cli-main () !io\n  (print \"S1\")\n  0)\n");
  [[maybe_unused]] const auto _w2 = al_write_file(xar_path_join(sl_dir, "s2.aln"), "(def xa-cli-main () !io\n  (print \"S2\")\n  0)\n");
  [[maybe_unused]] const auto _ln = al_sys_exec(al_list("ln", "-s", "--", "s1.aln", xar_path_join(sl_dir, "app.aln")), "");
  const auto sl_cli = xar_path_join(sl_dir, "swapcli");
  [[maybe_unused]] const auto _c1 = xar_st_write_once_cli(
    sl_cli,
    "ln -sfn s2.aln \"$D/app.aln\";",
    "ln -sfn s1.aln \"$D/app.aln\";"
  );
  const auto r29 = xar_st_snap_case(
    cli,
    base,
    sl_dir,
    sl_cli,
    nullptr,
    xar_path_join(sl_dir, "app.aln"),
    "S1\n"
  );
  const auto st29 = xar_st_record(
    al_truthy(al_head(r29)),
    "script symlink retargeted and restored mid-compile never caches the other file",
    (al_truthy(al_head(r29)) ? al_str("compiled the hashed snapshot of the symlink target") : al_str(al_tail(r29))),
    st0
  );
  [[maybe_unused]] const auto _wl = al_write_file(xar_path_join(xar_path_join(sh_lib, "ab"), "leaf.aln"), "(module ab.leaf\n  (export leaf)\n  (def leaf () 10))\n");
  [[maybe_unused]] const auto _ws = al_write_file(xar_path_join(sh_dir, "app.aln"), "(import ab.leaf)\n(def xa-cli-main () !io\n  (print (str (leaf)))\n  0)\n");
  const auto sh_cli = xar_path_join(sh_dir, "shadowcli");
  [[maybe_unused]] const auto _c2 = xar_st_write_once_cli(
    sh_cli,
    "mkdir -p -- \"$D/ab\"; printf '%s\\n' '(module ab.leaf' '  (export leaf)' '  (def leaf () 99))' > \"$D/ab/leaf.aln\";",
    "rm -rf -- \"$D/ab\";"
  );
  const auto r30 = xar_st_snap_case(
    cli,
    base,
    sh_dir,
    sh_cli,
    al_list("--lib-dir", sh_lib),
    xar_path_join(sh_dir, "app.aln"),
    "10\n"
  );
  return xar_st_record(
    al_truthy(al_head(r30)),
    "module shadowing a --lib-dir module in the script directory mid-compile never caches it",
    (al_truthy(al_head(r30)) ? al_str("compiled the hashed --lib-dir module snapshot") : al_str(al_tail(r30))),
    st29
  );
}

/// Run self-test checks 10..13 covering --caps, --check-contracts, flag cache separation, and warm cache latency.
// effects: (!io !fs !exec !try)
[[nodiscard]] std::vector<int64_t> xar_st_run_safety_and_speed(XarStrlist base, std::string work, std::string cache_dir, std::vector<int64_t> st0) {
  const auto pure_script = xar_path_join(work, "pure_ok.aln");
  const auto io_script = xar_path_join(work, "io_need.aln");
  const auto cc_script = xar_path_join(work, "contracts.aln");
  const auto fast_script = xar_path_join(work, "fast_hello.aln");
  (void)(al_write_file(pure_script, "(def xa-cli-main ()\n  0)\n"));
  (void)(al_write_file(io_script, "(def xa-cli-main () !io\n  (print \"io-ok\")\n  0)\n"));
  (void)(al_write_file(cc_script, al_cat("(def pos-inc (x)\n", "  (requires (> x 0))\n", "  (ensures (> result 0))\n", "  (+ x 1))\n", "(def bad-ens (x)\n", "  (requires (> x 0))\n", "  (ensures (> result 100))\n", "  (+ x 1))\n", "(def xa-cli-main () !io\n", "  (let ((a (cdr (sys-argv))))\n", "    (cond\n", "      ((and (not (null a)) (equal (car a) \"ens\")) (print (bad-ens 5)) 0)\n", "      ((and (not (null a)) (equal (car a) \"req\")) (print (pos-inc -2)) 0)\n", "      (t (print (pos-inc 5)) 0))))\n")));
  (void)(al_write_file(fast_script, "(def xa-cli-main () !io\n  (print \"fast-ok\")\n  0)\n"));
  const auto r10_pure = xar_m_st_run(base, "--cache-dir", cache_dir, "--caps", "none", pure_script);
  const auto r10_io = xar_m_st_run(base, "--cache-dir", cache_dir, "--caps", "none", io_script);
  const auto r10_io_ok = xar_m_st_run(base, "--cache-dir", cache_dir, "--caps", "io", io_script);
  const auto ok10 = al_and(
    xar_m_rc0(r10_pure),
    [&]() -> AlVal {
      return al_and(
        xar_m_fail_has(r10_io, "Capability error"),
        [&]() -> AlVal {
          return xar_m_ok_out(r10_io_ok, "io-ok\n");
        }
      );
    }
  );
  const auto st10 = xar_st_record(
    al_truthy(ok10),
    "--caps static isolation (pure ok, !io rejected under none)",
    al_cat("pure=", xar_m_rc_str(r10_pure), ", io/none=", xar_m_rc_str(r10_io), ", io/io=", xar_m_rc_str(r10_io_ok)),
    st0
  );
  const auto r11_ok = xar_m_st_run(base, "--cache-dir", cache_dir, "--check-contracts", cc_script);
  const auto r11_req = xar_m_st_run(base, "--cache-dir", cache_dir, "--check-contracts", cc_script, "req");
  const auto r11_ens = xar_m_st_run(base, "--cache-dir", cache_dir, "--check-contracts", cc_script, "ens");
  const auto ok11 = al_and(
    xar_m_ok_out(r11_ok, "6\n"),
    [&]() -> AlVal {
      return al_and(
        xar_m_fail_has(r11_req, "Contract violation"),
        [&]() -> AlVal {
          return xar_m_fail_has(r11_ens, "Contract violation");
        }
      );
    }
  );
  const auto st11 = xar_st_record(
    al_truthy(ok11),
    "--check-contracts catches requires & ensures violations",
    al_cat("ok=", xar_m_rc_str(r11_ok), ", req=", xar_m_rc_str(r11_req), ", ens=", xar_m_rc_str(r11_ens)),
    st10
  );
  const auto b_base = xar_m_st_run(base, "--cache-dir", cache_dir, "--build-only", io_script);
  const auto b_o2 = xar_m_st_run(base, "--cache-dir", cache_dir, "-O2", "--build-only", io_script);
  const auto b_caps = xar_m_st_run(base, "--cache-dir", cache_dir, "--caps", "io", "--build-only", io_script);
  const auto b_cc = xar_m_st_run(
    base,
    "--cache-dir",
    cache_dir,
    "--check-contracts",
    "--build-only",
    io_script
  );
  const auto b_shk = xar_m_st_run(base, "--cache-dir", cache_dir, "--shake", "--build-only", io_script);
  const auto b_fst = xar_m_st_run(base, "--cache-dir", cache_dir, "--fast", "--build-only", io_script);
  const auto paths12 = al_list(
    xar_m_out1(b_base),
    xar_m_out1(b_o2),
    xar_m_out1(b_caps),
    xar_m_out1(b_cc),
    xar_m_out1(b_shk),
    xar_m_out1(b_fst)
  );
  const auto st_b0 = sys_lstat(al_head(paths12));
  const auto st_s0 = sys_lstat(al_cat(al_head(paths12), ".sha256"));
  const auto ok12 = al_and(
    xar_m_rc0(b_base),
    [&]() -> AlVal {
      return al_and(
        xar_m_rc0(b_o2),
        [&]() -> AlVal {
          return al_and(
            xar_m_rc0(b_caps),
            [&]() -> AlVal {
              return al_and(
                xar_m_rc0(b_cc),
                [&]() -> AlVal {
                  return al_and(
                    xar_m_rc0(b_shk),
                    [&]() -> AlVal {
                      return al_and(
                        xar_m_rc0(b_fst),
                        [&]() -> AlVal {
                          return al_and(
                            xar_st_all_distinct_p(paths12),
                            [&]() -> AlVal {
                              return al_and(
                                xar_reg_stat_p(st_b0),
                                [&]() -> AlVal {
                                  return al_and(
                                    ((al_nth(int64_t{2}, st_b0) & int64_t{4095}) == int64_t{448}),
                                    [&]() -> AlVal {
                                      return al_and(
                                        xar_reg_stat_p(st_s0),
                                        [&]() -> AlVal {
                                          return ((al_nth(int64_t{2}, st_s0) & int64_t{4095}) == int64_t{384});
                                        }
                                      );
                                    }
                                  );
                                }
                              );
                            }
                          );
                        }
                      );
                    }
                  );
                }
              );
            }
          );
        }
      );
    }
  );
  const auto st12 = xar_st_record(
    al_truthy(ok12),
    "distinct cache entries across -O2/--caps/--check-contracts/--shake/--fast",
    (al_truthy(ok12) ? al_str("6 distinct 0700/0600 entries") : al_str("cache key collision or build error")),
    st11
  );
  const auto sp_script = xar_path_join(work, "script_path_check.aln");
  [[maybe_unused]] const auto _wsp = al_write_file(sp_script, "(def xa-cli-main () (!io !exec)\n  (let ((ex (sys-exec (list \"/bin/sh\" \"-c\" \"printf '%s' \\\"$ALIEN_SCRIPT_PATH\\\"\") \"\")))\n    (print (nth 1 ex))\n    0))\n");
  const auto r13_sp = xar_m_st_run(base, "--cache-dir", cache_dir, sp_script);
  const auto want_sp = xar_realpath(sp_script);
  const auto r13_cold = xar_m_st_run(base, "--cache-dir", cache_dir, fast_script);
  const auto r13_warm = xar_m_st_run(base, "--cache-dir", cache_dir, fast_script);
  const auto ok13 = al_and(
    xar_m_rc0(r13_sp),
    [&]() -> AlVal {
      return al_and(
        (!al_is_null(want_sp)),
        [&]() -> AlVal {
          return al_and(
            al_equal(xar_m_out1(r13_sp), want_sp),
            [&]() -> AlVal {
              return al_and(
                xar_m_ok_out(r13_cold, "fast-ok\n"),
                [&]() -> AlVal {
                  return al_and(
                    xar_m_ok_out(r13_warm, "fast-ok\n"),
                    [&]() -> AlVal {
                      return ((al_vec_get_or(r13_warm, int64_t{3}, int64_t{0}) < al_vec_get_or(r13_cold, int64_t{3}, int64_t{0})) &&
                        (al_vec_get_or(r13_warm, int64_t{3}, int64_t{0}) < int64_t{50000000}));
                    }
                  );
                }
              );
            }
          );
        }
      );
    }
  );
  const auto st13 = xar_st_record(
    al_truthy(ok13),
    "fast warm cache hit latency (<50ms) + ALIEN_SCRIPT_PATH",
    al_cat("cold=", xar_format_ms(al_vec_get_or(r13_cold, int64_t{3}, int64_t{0})), "ms, warm=", xar_format_ms(al_vec_get_or(r13_warm, int64_t{3}, int64_t{0})), "ms"),
    st12
  );
  return st13;
}

/// Run core self-tests 1-8: cold/warm caching, invalidation, args, exit codes, --build-only, and --no-cache.
// local
// effects: (!io !fs !exec !try)
[[nodiscard]] std::vector<int64_t> xar_st_run_core_checks(XarStrlist base, XarStrlist raw_base, std::string work, std::string lib_dir, std::string cache_dir, std::string tmp_root, std::string mod_leaf, std::string app_script, std::string args_script, std::string exit_script) {
  const auto unused_cache = xar_path_join(work, "unused_nocache_dir");
  const auto cmd_app = al_append(base, al_list("--lib-dir", lib_dir, "--cache-dir", cache_dir, app_script));
  const auto r1 = xar_st_exec(cmd_app);
  const auto b1 = xar_m_st_run(
    base,
    "--lib-dir",
    lib_dir,
    "--cache-dir",
    cache_dir,
    "--build-only",
    app_script
  );
  const auto bin1 = xar_trim(al_vec_get_or(b1, int64_t{1}, ""));
  const auto stamp1 = xar_st_stamp("%i:%Z", bin1);
  const auto ok1 = al_and(
    xar_m_ok_out(r1, "val=15\n"),
    [&]() -> AlVal {
      return al_and(
        xar_m_rc0(b1),
        [&]() -> AlVal {
          return al_and(
            xar_regular_file_p(bin1),
            [&]() -> AlVal {
              return xar_regular_file_p(al_cat(bin1, ".sha256"));
            }
          );
        }
      );
    }
  );
  const auto st1 = xar_st_record(
    al_truthy(ok1),
    "cold compile + transitive --lib-dir import",
    al_cat("cold=", xar_format_ms(al_vec_get_or(r1, int64_t{3}, int64_t{0})), "ms"),
    std::vector<int64_t>{int64_t{0}, int64_t{0}}
  );
  const auto r2 = xar_st_exec(cmd_app);
  const auto stamp2 = xar_st_stamp("%i:%Z", bin1);
  const auto ok2 = al_and(
    xar_m_ok_out(r2, "val=15\n"),
    [&]() -> AlVal {
      return ((al_len(stamp1) > int64_t{0}) &&
        al_equal(stamp1, stamp2) &&
        (al_vec_get_or(r2, int64_t{3}, int64_t{0}) < al_vec_get_or(r1, int64_t{3}, int64_t{0})));
    }
  );
  const auto st2 = xar_st_record(
    al_truthy(ok2),
    "warm cache hit (reused + faster)",
    al_cat("warm=", xar_format_ms(al_vec_get_or(r2, int64_t{3}, int64_t{0})), "ms vs cold=", xar_format_ms(al_vec_get_or(r1, int64_t{3}, int64_t{0})), "ms"),
    st1
  );
  (void)(al_write_file(app_script, "(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val2=\" (str (wrap-val))))\n  0)\n"));
  const auto r3 = xar_st_exec(cmd_app);
  const auto b3 = xar_m_st_run(
    base,
    "--lib-dir",
    lib_dir,
    "--cache-dir",
    cache_dir,
    "--build-only",
    app_script
  );
  const auto bin3 = xar_trim(al_vec_get_or(b3, int64_t{1}, ""));
  const auto ok3 = al_and(xar_m_ok_out(r3, "val2=15\n"), [&]() -> AlVal { return (!(al_equal(bin3, bin1))); });
  const auto st3 = xar_st_record(
    al_truthy(ok3),
    "cache invalidation on script change",
    (al_truthy(ok3) ? al_str("new cache key") : al_str(al_cat("out=", al_vec_get_or(r3, int64_t{1}, "")))),
    st2
  );
  (void)(al_write_file(mod_leaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 37))\n"));
  const auto r4 = xar_st_exec(cmd_app);
  const auto b4 = xar_m_st_run(
    base,
    "--lib-dir",
    lib_dir,
    "--cache-dir",
    cache_dir,
    "--build-only",
    app_script
  );
  const auto bin4 = xar_trim(al_vec_get_or(b4, int64_t{1}, ""));
  const auto ok4 = al_and(xar_m_ok_out(r4, "val2=42\n"), [&]() -> AlVal { return (!(al_equal(bin4, bin3))); });
  const auto st4 = xar_st_record(
    al_truthy(ok4),
    "cache invalidation on transitive module change",
    (al_truthy(ok4) ? al_str("new cache key") : al_str(al_cat("out=", al_vec_get_or(r4, int64_t{1}, "")))),
    st3
  );
  const auto r5a = xar_m_st_run(
    base,
    "--cache-dir",
    cache_dir,
    args_script,
    "--help",
    "--unknown",
    "-h",
    "--",
    "-j",
    "4"
  );
  const auto r5b = xar_m_st_run(base, "--cache-dir", cache_dir, "--", args_script, "--help");
  const auto ok5 = al_and(
    xar_m_ok_out(r5a, "(\"--help\" \"--unknown\" \"-h\" \"--\" \"-j\" \"4\")\n"),
    [&]() -> AlVal {
      return xar_m_ok_out(r5b, "(\"--help\")\n");
    }
  );
  const auto st5 = xar_st_record(
    al_truthy(ok5),
    "verbatim argument forwarding (--help/--unknown/--)",
    (al_truthy(ok5) ? al_str("forwarded exact") : al_str(al_cat("out=", al_vec_get_or(r5a, int64_t{1}, "")))),
    st4
  );
  const auto e0 = xar_m_st_run(base, "--cache-dir", cache_dir, exit_script, "0");
  const auto e1 = xar_m_st_run(base, "--cache-dir", cache_dir, exit_script, "1");
  const auto e2 = xar_m_st_run(base, "--cache-dir", cache_dir, exit_script, "2");
  const auto e42 = xar_m_st_run(base, "--cache-dir", cache_dir, exit_script, "42");
  const auto ok6 = al_and(
    xar_m_rc0(e0),
    [&]() -> AlVal {
      return ((al_vec_get_or(e1, int64_t{0}, int64_t{0}) == int64_t{1}) &&
        (al_vec_get_or(e2, int64_t{0}, int64_t{0}) == int64_t{2}) &&
        (al_vec_get_or(e42, int64_t{0}, int64_t{0}) == int64_t{42}));
    }
  );
  const auto st6 = xar_st_record(
    al_truthy(ok6),
    "exact exit code propagation (0, 1, 2, 42)",
    al_cat(xar_m_rc_str(e0), ",", xar_m_rc_str(e1), ",", xar_m_rc_str(e2), ",", xar_m_rc_str(e42)),
    st5
  );
  const auto b7 = xar_m_st_run(base, "--cache-dir", cache_dir, "--build-only", args_script);
  const auto bin7 = xar_m_out1(b7);
  const auto d7 = [&]() -> AlVal {
    if (al_truthy(xar_m_rc0(b7)) &&
      al_truthy(xar_abs_path_p(bin7)) &&
      al_truthy(xar_executable_p(bin7))) {
      return xar_st_exec(al_list(bin7, "direct", "--ok"));
    } else {
      return std::vector<AlVal>{int64_t{1}, "", "", int64_t{0}};
    }
  }();
  const auto bad7 = xar_m_st_run(base, "--build-only", "--no-cache", args_script);
  const auto gc_ok = al_and(
    al_head(xar_parse_args_loop(al_list("--gc-size", "4294967296", args_script), xar_default_opts())),
    [&]() -> AlVal {
      return al_and(
        al_head(xar_parse_args_loop(al_list("--gc-size", "0", args_script), xar_default_opts())),
        [&]() -> AlVal {
          return (al_is_null(al_head(xar_parse_args_loop(al_list("--gc-size", "4294967297", args_script), xar_default_opts()))) &&
            al_is_null(al_head(xar_parse_args_loop(
              al_list("--gc-size", "2305843009213693953", args_script),
              xar_default_opts()
            ))) &&
            al_is_null(al_head(xar_parse_args_loop(
              al_list("--gc-thresh", "999999999999999999999999", args_script),
              xar_default_opts()
            ))));
        }
      );
    }
  );
  const auto ok7 = al_and(
    xar_m_rc0(b7),
    [&]() -> AlVal {
      return al_and(
        xar_m_ok_out(d7, "(\"direct\" \"--ok\")\n"),
        [&]() -> AlVal {
          return al_and(
            (al_vec_get_or(bad7, int64_t{0}, int64_t{0}) == int64_t{2}),
            [&]() -> AlVal {
              return gc_ok;
            }
          );
        }
      );
    }
  );
  const auto st7 = xar_st_record(
    al_truthy(ok7),
    "--build-only direct exec, --no-cache conflict & --gc-size 0..4294967296 bound",
    (al_truthy(ok7) ? al_str("verified") : al_str(al_cat("rc=", xar_m_rc_str(b7), "/", xar_m_rc_str(d7), "/", xar_m_rc_str(bad7)))),
    st6
  );
  const auto r8a = xar_st_exec_tmpdir(
    tmp_root,
    al_append(base, al_list("--no-cache", args_script, "nocache"))
  );
  const auto left8a = xar_st_dir_entry_count(tmp_root);
  const auto r8b = xar_st_exec_tmpdir(tmp_root, al_append(base, al_list("--no-cache", exit_script, "42")));
  const auto left8b = xar_st_dir_entry_count(tmp_root);
  const auto r8c = xar_st_exec_env_nocache(
    tmp_root,
    al_append(raw_base, al_list("--cache-dir", unused_cache, args_script, "env-nocache"))
  );
  const auto left8c = xar_st_dir_entry_count(tmp_root);
  const auto r8d = xar_st_exec_env_nocache(
    tmp_root,
    al_append(raw_base, al_list("--cache-dir", cache_dir, "--build-only", args_script))
  );
  const auto ok8 = al_and(
    xar_m_ok_out(r8a, "(\"nocache\")\n"),
    [&]() -> AlVal {
      return al_and(
        (left8a == int64_t{0}),
        [&]() -> AlVal {
          return al_and(
            (al_vec_get_or(r8b, int64_t{0}, int64_t{0}) == int64_t{42}),
            [&]() -> AlVal {
              return al_and(
                (left8b == int64_t{0}),
                [&]() -> AlVal {
                  return al_and(
                    xar_m_ok_out(r8c, "(\"env-nocache\")\n"),
                    [&]() -> AlVal {
                      return al_and(
                        (left8c == int64_t{0}),
                        [&]() -> AlVal {
                          return al_and(
                            (!al_truthy(xar_dir_p(unused_cache))),
                            [&]() -> AlVal {
                              return al_and(xar_m_rc0(r8d), [&]() -> AlVal { return xar_regular_file_p(xar_m_out1(r8d)); });
                            }
                          );
                        }
                      );
                    }
                  );
                }
              );
            }
          );
        }
      );
    }
  );
  return xar_st_record(
    al_truthy(ok8),
    "--no-cache & ALIEN_SCRIPT_NO_CACHE=1 temp dir cleanup",
    al_cat("leftover=", al_str(left8a), ",", al_str(left8b), ",", al_str(left8c)),
    st7
  );
}

/// Run self-test 9: cache and module symlink guards (fail closed on symlinked cache/lib paths, allow symlinked CWD).
// local
// effects: (!io !fs !exec !try)
[[nodiscard]] std::vector<int64_t> xar_st_run_symlink_checks(XarStrlist base, std::string work, std::string cache_dir, std::string real_sym_tgt, std::string sym_cache, std::string sym_work, std::string args_script, std::vector<int64_t> st8) {
  const auto r9a = xar_m_st_run(base, "--cache-dir", sym_cache, args_script);
  const auto r9b = xar_m_st_run(base, "--cache-dir", al_cat(sym_cache, " "), args_script);
  const auto r9c = xar_m_st_run_in(sym_cache, base, "--cache-dir", "relcache", args_script);
  const auto r9e = xar_m_st_run(
    base,
    "--cache-dir",
    xar_path_join(work, "ghost/../sym_cache/sub"),
    args_script
  );
  const auto dang_sym = xar_path_join(work, "dang_sym");
  [[maybe_unused]] const auto _ds9 = al_sys_exec(al_list("ln", "-s", xar_path_join(real_sym_tgt, "nonexistent"), dang_sym), "");
  const auto r9j = xar_m_st_run(
    base,
    "--cache-dir",
    xar_path_join(work, "ghost/../sym_cache/.."),
    args_script
  );
  const auto r9k = xar_m_st_run(
    base,
    "--cache-dir",
    xar_path_join(work, "ghost/../dang_sym/.."),
    args_script
  );
  const auto r9l = xar_m_st_run(
    base,
    "--cache-dir",
    xar_path_join(work, "ghost/../dang_sym/../sub"),
    args_script
  );
  const auto sgid_parent = xar_path_join(work, "sgid_parent");
  [[maybe_unused]] const auto _sg1 = al_sys_mkdir(sgid_parent);
  [[maybe_unused]] const auto _sg2 = al_sys_exec(al_list("chmod", "--", "2755", sgid_parent), "");
  const auto r9d = xar_m_st_run(
    base,
    "--cache-dir",
    xar_path_join(sgid_parent, "subcache"),
    args_script,
    "sgid-ok"
  );
  const auto real_cwd9 = xar_path_join(work, "real_cwd9");
  const auto dang_pwd9 = xar_path_join(work, "dangling_pwd9");
  [[maybe_unused]] const auto _rc9 = al_sys_mkdir(real_cwd9);
  [[maybe_unused]] const auto _dp9 = al_sys_exec(al_list("ln", "-s", xar_path_join(work, "no_such_dir/../real_cwd9"), dang_pwd9), "");
  const auto r9f = xar_st_exec(
    al_append(al_append(al_list(
      "/bin/sh",
      "-c",
      "CDPATH=; cd -- \"$1\" && PWD=\"$2\" && export PWD && shift 2 && exec -- \"$@\"",
      "_",
      real_cwd9,
      dang_pwd9
    ), base), al_list("--cache-dir", "okcache", args_script, "dpwd-ok"))
  );
  const auto r9g = xar_m_st_run_in(
    sym_work,
    base,
    "--lib-dir",
    "lib",
    "--cache-dir",
    cache_dir,
    "./app.aln"
  );
  const auto r9h = xar_m_st_run_in(
    work,
    base,
    "--lib-dir",
    "sym_lib",
    "--cache-dir",
    cache_dir,
    "./app.aln"
  );
  const auto r9i = xar_m_st_run_in(
    work,
    base,
    "--lib-dir",
    "ghost/../sym_lib",
    "--cache-dir",
    cache_dir,
    "./app.aln"
  );
  const auto r9m = xar_m_st_run_in(
    work,
    base,
    "--lib-dir",
    "ghost/../sym_lib/../lib",
    "--cache-dir",
    cache_dir,
    "./app.aln"
  );
  const auto tgt_cnt = xar_st_dir_entry_count(real_sym_tgt);
  const auto ok9 = al_and(
    xar_m_all_fail_has("symlink", r9a, r9c, r9e, r9j, r9k, r9l, r9h, r9i, r9m),
    [&]() -> AlVal {
      return al_and(
        xar_m_rc0(r9b),
        [&]() -> AlVal {
          return al_and(
            (tgt_cnt == int64_t{0}),
            [&]() -> AlVal {
              return al_and(
                xar_m_ok_out(r9d, "(\"sgid-ok\")\n"),
                [&]() -> AlVal {
                  return al_and(
                    xar_m_ok_out(r9f, "(\"dpwd-ok\")\n"),
                    [&]() -> AlVal {
                      return xar_m_ok_out(r9g, "val2=42\n");
                    }
                  );
                }
              );
            }
          );
        }
      );
    }
  );
  return xar_st_record(
    al_truthy(ok9),
    "cache & module symlink guards (cache-cwd fail-closed, mod-cwd ok)",
    al_cat("rc=", xar_m_rc_str(r9a), "/", xar_m_rc_str(r9c), "/", xar_m_rc_str(r9e), "/", xar_m_rc_str(r9g), "/", xar_m_rc_str(r9h), "/", xar_m_rc_str(r9i), ", target-entries=", al_str(tgt_cnt)),
    st8
  );
}

/// Run self-tests 14-15: --no-typecheck bypass, --strict-types conflict, and typecheck-mode cache key separation.
// local
// effects: (!io !fs !exec !try)
[[nodiscard]] std::vector<int64_t> xar_st_run_typecheck_checks(XarStrlist base, std::string work, std::string cache_dir, std::string tmp_root, std::string args_script, std::string notc_script, std::vector<int64_t> st13) {
  const auto r14a = xar_m_st_run(base, "--cache-dir", cache_dir, notc_script);
  const auto r14b = xar_m_st_run(base, "--cache-dir", cache_dir, "--no-typecheck", notc_script);
  const auto r14c = xar_st_exec_tmpdir(
    tmp_root,
    al_append(base, al_list("--no-cache", "--no-typecheck", notc_script))
  );
  const auto b14a = xar_m_st_run(base, "--cache-dir", cache_dir, "--build-only", args_script);
  const auto b14b = xar_m_st_run(
    base,
    "--cache-dir",
    cache_dir,
    "--no-typecheck",
    "--build-only",
    args_script
  );
  const auto bin14a = xar_m_out1(b14a);
  const auto bin14b = xar_m_out1(b14b);
  const auto ok14 = al_and(
    (!(al_vec_get_or(r14a, int64_t{0}, int64_t{0}) == int64_t{0})),
    [&]() -> AlVal {
      return al_and(
        al_or(
          xar_str_contains_p(al_vec_get_or(r14a, int64_t{2}, ""), "Type error"),
          [&]() -> AlVal {
            return xar_str_contains_p(al_vec_get_or(r14a, int64_t{1}, ""), "Type error");
          }
        ),
        [&]() -> AlVal {
          return al_and(
            xar_m_ok_out(r14b, "2\n"),
            [&]() -> AlVal {
              return al_and(
                xar_m_ok_out(r14c, "2\n"),
                [&]() -> AlVal {
                  return al_and(
                    xar_m_rc0(b14a),
                    [&]() -> AlVal {
                      return al_and(
                        xar_m_rc0(b14b),
                        [&]() -> AlVal {
                          return al_and(
                            xar_regular_file_p(bin14a),
                            [&]() -> AlVal {
                              return al_and(xar_regular_file_p(bin14b), [&]() -> AlVal { return (!(al_equal(bin14a, bin14b))); });
                            }
                          );
                        }
                      );
                    }
                  );
                }
              );
            }
          );
        }
      );
    }
  );
  const auto st14 = xar_st_record(
    al_truthy(ok14),
    "--no-typecheck bypass + cache key separation",
    (al_truthy(ok14) ? al_str("distinct cache keys") : al_str(al_cat("rc=", xar_m_rc_str(r14a), "/", xar_m_rc_str(r14b), "/", xar_m_rc_str(r14c)))),
    st13
  );
  const auto strict_script = xar_path_join(work, "strict_ok.aln");
  [[maybe_unused]] const auto _w15 = al_write_file(strict_script, "(def xa-cli-main () -> i64 !io (print \"strict-ok\") 0)\n");
  const auto r15_cf = xar_m_st_run(base, "--strict-types", "--no-typecheck", strict_script);
  const auto r15_run = xar_m_st_run(base, "--cache-dir", cache_dir, "--strict-types", strict_script);
  const auto b15d = xar_m_st_run(base, "--cache-dir", cache_dir, "--build-only", strict_script);
  const auto b15n = xar_m_st_run(
    base,
    "--cache-dir",
    cache_dir,
    "--no-typecheck",
    "--build-only",
    strict_script
  );
  const auto b15s = xar_m_st_run(
    base,
    "--cache-dir",
    cache_dir,
    "--strict-types",
    "--build-only",
    strict_script
  );
  const auto bin15d = xar_m_out1(b15d);
  const auto bin15n = xar_m_out1(b15n);
  const auto bin15s = xar_m_out1(b15s);
  const auto ok15s = al_and(
    xar_m_fail_has(r15_cf, "--strict-types cannot be combined with --no-typecheck"),
    [&]() -> AlVal {
      return al_and(
        xar_m_ok_out(r15_run, "strict-ok\n"),
        [&]() -> AlVal {
          return al_and(
            xar_m_rc0(b15d),
            [&]() -> AlVal {
              return al_and(
                xar_m_rc0(b15n),
                [&]() -> AlVal {
                  return al_and(
                    xar_m_rc0(b15s),
                    [&]() -> AlVal {
                      return al_and(
                        xar_regular_file_p(bin15d),
                        [&]() -> AlVal {
                          return al_and(
                            xar_regular_file_p(bin15n),
                            [&]() -> AlVal {
                              return al_and(
                                xar_regular_file_p(bin15s),
                                [&]() -> AlVal {
                                  return ((!(al_equal(bin15s, bin15d))) && (!(al_equal(bin15s, bin15n))));
                                }
                              );
                            }
                          );
                        }
                      );
                    }
                  );
                }
              );
            }
          );
        }
      );
    }
  );
  return xar_st_record(
    al_truthy(ok15s),
    "--strict-types flag parsing, --no-typecheck conflict, and distinct cache key",
    (al_truthy(ok15s) ? al_str("3 distinct tc/no-tc/strict cache keys") : al_str(al_cat("cf=", xar_m_rc_str(r15_cf), " run=", xar_m_rc_str(r15_run)))),
    st14
  );
}

/// Execute the 30-check built-in self-test suite in an isolated temporary workspace.
// effects: (!io !fs !exec !try)
[[nodiscard]] int64_t xar_run_self_test(XarOpts opts, std::string self_exe, std::string self_dir, AlVal mnts) {
  return xar_let_ok_with(
    e(xar_err(e, int64_t{1})),
    (cli(
      xar_resolve_tool(
        al_map_get_or(opts, "cli", nullptr),
        self_dir,
        al_list("alien"),
        "alien CLI",
        "--cli",
        mnts
      )
    ))(compiler(
      xar_resolve_tool(
        al_map_get_or(opts, "compiler", nullptr),
        self_dir,
        al_list("alien-compiler", "xa_stage2"),
        "compiler",
        "--compiler",
        mnts
      )
    ), work(xar_mktemp_dir("alien-run-selftest"))),
    [&]() -> AlVal {
      const auto proc_env = xar_load_proc_env();
      const auto gc_size = al_map_get_or(opts, "gc-size", nullptr);
      const auto cli_rp = xar_realpath(cli);
      const auto comp_rp = xar_realpath(compiler);
      const auto cli_abs = al_if((!al_is_null(cli_rp)), [&]() { return cli_rp; }, [&]() { return cli; });
      const auto comp_abs = al_if((!al_is_null(comp_rp)), [&]() { return comp_rp; }, [&]() { return compiler; });
      const auto raw_base = xar_st_base_cmd(self_exe, cli_abs, comp_abs, gc_size);
      const auto base = al_if(al_equal(xar_getenv(proc_env, "ALIEN_SCRIPT_NO_CACHE"), "1"), [&]() { return al_append(al_list("/usr/bin/env", "-u", "ALIEN_SCRIPT_NO_CACHE"), raw_base); }, [&]() { return raw_base; });
      const auto lib_dir = xar_path_join(work, "lib");
      const auto sub_dir = xar_path_join(lib_dir, "sub");
      const auto cache_dir = xar_path_join(work, "cache");
      const auto tmp_root = xar_path_join(work, "tmproot");
      const auto real_sym_tgt = xar_path_join(work, "real_cache");
      const auto sym_cache = xar_path_join(work, "sym_cache");
      const auto sym_work = xar_path_join(work, "sym_work");
      const auto sym_lib = xar_path_join(work, "sym_lib");
      const auto mod_leaf = xar_path_join(sub_dir, "leaf.aln");
      const auto mod_wrap = xar_path_join(lib_dir, "wrap.aln");
      const auto app_script = xar_path_join(work, "app.aln");
      const auto args_script = xar_path_join(work, "args.aln");
      const auto exit_script = xar_path_join(work, "exit_code.aln");
      const auto notc_script = xar_path_join(work, "notc.aln");
      (void)(al_sys_mkdir(lib_dir));
      (void)(al_sys_mkdir(sub_dir));
      (void)(al_sys_mkdir(tmp_root));
      (void)(al_sys_mkdir(real_sym_tgt));
      (void)(al_sys_exec(al_list("ln", "-s", real_sym_tgt, sym_cache), ""));
      (void)(al_sys_exec(al_list("ln", "-s", work, sym_work), ""));
      (void)(al_sys_exec(al_list("ln", "-s", lib_dir, sym_lib), ""));
      (void)(al_write_file(mod_leaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 10))\n"));
      (void)(al_write_file(mod_wrap, "(module wrap\n  (export wrap-val)\n  (import sub.leaf)\n  (def wrap-val () (+ (leaf-val) 5)))\n"));
      (void)(al_write_file(app_script, "(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val=\" (str (wrap-val))))\n  0)\n"));
      (void)(al_write_file(args_script, "(def xa-cli-main () !io\n  (print (format-sexp (cdr (sys-argv))))\n  0)\n"));
      (void)(al_write_file(exit_script, "(def xa-cli-main () !io\n  (let ((a (cdr (sys-argv))))\n    (if (null a) 0 (string-to-number (car a)))))\n"));
      (void)(al_write_file(notc_script, "(def f ((xs (list i64))) -> i64 (len xs))\n(def xa-cli-main () !io\n  (print (str (f (list \"a\" \"b\"))))\n  0)\n"));
      const auto st8 = xar_st_run_core_checks(
        base,
        raw_base,
        work,
        lib_dir,
        cache_dir,
        tmp_root,
        mod_leaf,
        app_script,
        args_script,
        exit_script
      );
      const auto st9 = xar_st_run_symlink_checks(
        base,
        work,
        cache_dir,
        real_sym_tgt,
        sym_cache,
        sym_work,
        args_script,
        st8
      );
      const auto st13 = xar_st_run_safety_and_speed(base, work, cache_dir, st9);
      const auto st15s = xar_st_run_typecheck_checks(
        base,
        work,
        cache_dir,
        tmp_root,
        args_script,
        notc_script,
        st13
      );
      const auto st23 = xar_st_run_audit_checks(
        self_exe,
        cli_abs,
        comp_abs,
        base,
        work,
        cache_dir,
        xar_path_join(work, "fast_hello.aln"),
        st15s
      );
      const auto st_final = xar_st_run_snapshot_checks(
        cli_abs,
        base,
        work,
        xar_st_run_libcache_checks(
          cli_abs,
          base,
          work,
          xar_st_run_entry_checks(cli_abs, base, work, st23)
        )
      );
      (void)(xar_rm_temp_dir(work));
      (void)(al_print(al_cat("alien-run self-test: ", al_str(al_vec_get_or(st_final, int64_t{0}, int64_t{0})), " passed, ", al_str(al_vec_get_or(st_final, int64_t{1}, int64_t{1})), " failed")));
      if (al_vec_get_or(st_final, int64_t{1}, int64_t{1}) == int64_t{0}) {
        return int64_t{0};
      } else {
        return int64_t{1};
      }
    }()
  );
}


// [Alien pure view (cpp) | 29 fns, 0 structs | 18 effectful]
// effects: sys-exec=4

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
inline int64_t al_fx_wrap(uint64_t u) { return static_cast<int64_t>(u << 3) >> 3; }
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
inline AlVal al_write_file(const std::string&, const std::string&) { return nullptr; }
inline std::vector<AlVal> al_sys_exec(const AlVal&, const std::string&) { return {}; }

[[nodiscard]] bool xao_st_test_t12_binder_shadow(auto laws);

/// Byte-exact round-trip assertion: optimize `src` and require both the emitted program text to equal
/// `expected-text` exactly and exactly `rc` verified def rewrites, so preservation and a fired optimization
/// are proven in one check rather than separately.
// local
// effects: !io
[[nodiscard]] bool xao_st_t12_roundtrip(std::string name, std::string src, std::string expected_text, int64_t rc, auto laws) {
  const auto pres = xao_parse_lisp(src);
  if (al_is_null(al_head(pres))) {
    return al_truthy(xao_st_report(name, nullptr, al_tail(pres)));
  } else {
    const auto [oforms, _dc, rcnt, vcnt, _on, _nn] = xao_optimize_program(al_tail(pres), laws, int64_t{4}, int64_t{250});
    const auto out = xao_format_out(oforms);
    const auto pass = (al_equal(out, expected_text) && (rcnt == rc) && (vcnt == rc));
    return al_truthy(xao_st_report(
      name,
      pass,
      al_cat(out, " (rewritten=", al_str(rcnt), " verified=", al_str(vcnt), " expected-rewrites=", al_str(rc), ")")
    ));
  }
}

/// Every needle must appear verbatim in the emitted text; used to pin exact annotation spellings without
/// restating a whole program.
// local
[[nodiscard]] bool xao_st_t12_all_in_p(std::string txt, std::vector<std::string> needles) {
  if (al_list_empty(needles)) {
    return true;
  } else if (al_truthy(xao_str_contains_p(txt, al_head(needles)))) {
    return xao_st_t12_all_in_p(txt, al_tail(needles));
  } else {
    return false;
  }
}

/// No needle may appear in the emitted text; used to pin spellings the optimizer must never introduce, such as a
/// bare case key silently turned into a quoted one.
// local
[[nodiscard]] bool xao_st_t12_none_in_p(std::string txt, std::vector<std::string> needles) {
  if (al_list_empty(needles)) {
    return true;
  } else if (al_truthy(xao_str_contains_p(txt, al_head(needles)))) {
    return false;
  } else {
    return xao_st_t12_none_in_p(txt, al_tail(needles));
  }
}

/// Spelling assertion over an optimized program: every `present` string must survive verbatim, no `absent`
/// string may appear, and exactly `rc` defs must have been rewritten and verified.
// local
// effects: !io
[[nodiscard]] bool xao_st_t12_text_check(std::string name, std::string src, std::vector<std::string> present, std::vector<std::string> absent, int64_t rc, auto laws) {
  const auto pres = xao_parse_lisp(src);
  if (al_is_null(al_head(pres))) {
    return al_truthy(xao_st_report(name, nullptr, al_tail(pres)));
  } else {
    const auto [oforms, _dc, rcnt, vcnt, _on, _nn] = xao_optimize_program(al_tail(pres), laws, int64_t{4}, int64_t{250});
    const auto out = xao_format_out(oforms);
    const auto pass = (xao_st_t12_all_in_p(out, present) &&
      xao_st_t12_none_in_p(out, absent) &&
      (rcnt == rc) &&
      (vcnt == rc));
    return al_truthy(xao_st_report(name, pass, al_cat(out, " (rewritten=", al_str(rcnt), ")")));
  }
}

/// Source of the feature #4 round-trip program: singleton and union aliases, a mixed union, singleton struct and
/// ADT fields, an exhaustive bare-key case, a singleton return type, and one foldable body elsewhere.
// local
[[nodiscard]] std::string xao_st_t12_sym_src() {
  return al_cat("(type method (or 'get 'post 'put 'delete))\n", "(type ok 'ok)\n", "(type mixed (or 'ok str))\n", "(struct resp (status 'ok) (code i64))\n", "(data verb (getv (m 'get)) (postv (m 'post)))\n", "(def code ((m method)) -> i64 (case m ((get) 200) ((post) (fx+ 200 1)) ((put) 200) ((delete) 204)))\n", "(def ok1 ((x ok)) -> 'ok x)\n", "(def mixed-id ((x mixed)) -> i64 (fx* (fx+ 1 2) 1))\n");
}

/// Expected emission of the feature #4 program: every singleton type, union and case arm identical, with only the
/// two foldable bodies rewritten.
// local
[[nodiscard]] std::string xao_st_t12_sym_expected() {
  return al_cat("(type method (or 'get 'post 'put 'delete))\n\n", "(type ok 'ok)\n\n", "(type mixed (or 'ok str))\n\n", "(struct resp (status 'ok) (code i64))\n\n", "(data verb (getv (m 'get)) (postv (m 'post)))\n\n", "(def code ((m method)) -> i64 (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))\n\n", "(def ok1 ((x ok)) -> 'ok x)\n\n", "(def mixed-id ((x mixed)) -> i64 3)\n");
}

/// Feature #4 negatives: a singleton nested in a container, `'nil`, `'t`, a one-arm union and a duplicated union
/// member are all malformed, so the def carrying one is kept verbatim while a sibling def still optimizes.
// local
// effects: !io
[[nodiscard]] bool xao_st_t12_sym_negatives(auto laws) {
  return al_truthy(xao_all_pass(
    xao_st_check_prog(
      "t12-sym-nested-vec-kept",
      "(def f ((a (vec 'ok))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(sexp(al_sym("a"), sexp(al_sym("vec"), sexp(al_sym("quote"), al_sym("ok"))))),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx+"), int64_t{1}, int64_t{2})
        ),
        sexp(
          al_sym("def"),
          al_sym("g"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          int64_t{7}
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "t12-sym-nested-opt-kept",
      "(def f ((a (? 'ok))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(sexp(al_sym("a"), sexp(al_sym("?"), sexp(al_sym("quote"), al_sym("ok"))))),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx+"), int64_t{1}, int64_t{2})
        ),
        sexp(
          al_sym("def"),
          al_sym("g"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          int64_t{7}
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "t12-sym-nested-union-kept",
      "(def f ((a (vec (or 'get 'post)))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(
            sexp(
              al_sym("a"),
              sexp(
                al_sym("vec"),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("quote"), al_sym("get")),
                  sexp(al_sym("quote"), al_sym("post"))
                )
              )
            )
          ),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx+"), int64_t{1}, int64_t{2})
        ),
        sexp(
          al_sym("def"),
          al_sym("g"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          int64_t{7}
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "t12-sym-quoted-nil-t-kept",
      "(def f ((a 'nil)) -> i64 (fx+ 1 2)) (def h ((a 't)) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(sexp(al_sym("a"), sexp(al_sym("quote"), nullptr))),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx+"), int64_t{1}, int64_t{2})
        ),
        sexp(
          al_sym("def"),
          al_sym("h"),
          sexp(sexp(al_sym("a"), sexp(al_sym("quote"), true))),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx+"), int64_t{1}, int64_t{2})
        ),
        sexp(
          al_sym("def"),
          al_sym("g"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          int64_t{7}
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "t12-sym-union-arity-dup-kept",
      "(def f ((a (or 'get))) -> i64 (fx+ 1 2)) (def h ((a (or 'get 'get))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(sexp(al_sym("a"), sexp(al_sym("or"), sexp(al_sym("quote"), al_sym("get"))))),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx+"), int64_t{1}, int64_t{2})
        ),
        sexp(
          al_sym("def"),
          al_sym("h"),
          sexp(
            sexp(
              al_sym("a"),
              sexp(
                al_sym("or"),
                sexp(al_sym("quote"), al_sym("get")),
                sexp(al_sym("quote"), al_sym("get"))
              )
            )
          ),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx+"), int64_t{1}, int64_t{2})
        ),
        sexp(
          al_sym("def"),
          al_sym("g"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          int64_t{7}
        )
      ),
      laws
    )
  ));
}

/// Feature #4 grammar acceptance at the type-expression level: singleton literals and closed or mixed unions are
/// types in parameter, return and union positions only, and only a real non-`nil`, non-`t` symbol qualifies.
// local
// effects: !io
[[nodiscard]] bool xao_st_t12_sym_grammar() {
  return al_truthy(xao_st_report(
    "t12-sym-type-grammar",
    al_and(
      xao_type_expr_p_with(sexp(al_sym("quote"), al_sym("ok")), nullptr, nullptr),
      [&]() -> AlVal {
        return al_and(
          xao_type_expr_p_with(
            sexp(
              al_sym("or"),
              sexp(al_sym("quote"), al_sym("get")),
              sexp(al_sym("quote"), al_sym("post"))
            ),
            nullptr,
            nullptr
          ),
          [&]() -> AlVal {
            return al_and(
              xao_type_expr_p_with(
                sexp(
                  al_sym("or"),
                  sexp(al_sym("quote"), al_sym("get")),
                  sexp(al_sym("quote"), al_sym("post")),
                  sexp(al_sym("quote"), al_sym("put")),
                  sexp(al_sym("quote"), al_sym("delete"))
                ),
                nullptr,
                nullptr
              ),
              [&]() -> AlVal {
                return al_and(
                  xao_type_expr_p_with(
                    sexp(al_sym("or"), sexp(al_sym("quote"), al_sym("ok")), al_sym("str")),
                    nullptr,
                    nullptr
                  ),
                  [&]() -> AlVal {
                    return al_and(
                      xao_type_expr_p_with(
                        sexp(al_sym("or"), sexp(al_sym("or"), al_sym("i64"), al_sym("str")), al_sym("bool")),
                        nullptr,
                        nullptr
                      ),
                      [&]() -> AlVal {
                        return (al_is_null(xao_type_expr_p_with(sexp(al_sym("quote"), nullptr), nullptr, true)) &&
                          al_is_null(xao_type_expr_p_with(sexp(al_sym("quote"), true), nullptr, true)) &&
                          al_is_null(xao_type_expr_p_with(al_list(al_sym("quote"), int64_t{3}), nullptr, true)) &&
                          al_is_null(xao_type_expr_p_with(al_list(al_sym("quote"), "s"), nullptr, true)) &&
                          al_is_null(xao_type_expr_p_with(
                            al_list(al_sym("quote"), al_list(al_sym("a"), al_sym("b"))),
                            nullptr,
                            true
                          )) &&
                          al_is_null(xao_type_expr_p_with(al_list(al_sym("quote"), al_sym("")), nullptr, true)) &&
                          al_is_null(xao_type_expr_p_with(
                            sexp(al_sym("or"), sexp(al_sym("quote"), al_sym("get"))),
                            nullptr,
                            true
                          )) &&
                          al_is_null(xao_type_expr_p_with(
                            sexp(
                              al_sym("or"),
                              sexp(al_sym("quote"), al_sym("get")),
                              sexp(al_sym("quote"), al_sym("get"))
                            ),
                            nullptr,
                            true
                          )) &&
                          al_is_null(xao_type_expr_p_with(
                            sexp(al_sym("vec"), sexp(al_sym("quote"), al_sym("ok"))),
                            nullptr,
                            true
                          )) &&
                          al_is_null(xao_type_expr_p_with(
                            sexp(al_sym("map"), al_sym("str"), sexp(al_sym("quote"), al_sym("ok"))),
                            nullptr,
                            true
                          )) &&
                          al_is_null(xao_type_expr_p_with(
                            sexp(al_sym("?"), sexp(al_sym("quote"), al_sym("ok"))),
                            nullptr,
                            true
                          )) &&
                          al_is_null(xao_type_expr_p_with(
                            sexp(al_sym("list"), sexp(al_sym("quote"), al_sym("ok"))),
                            nullptr,
                            true
                          )) &&
                          al_is_null(xao_type_expr_p_with(
                            sexp(
                              al_sym("vec"),
                              sexp(
                                al_sym("or"),
                                sexp(al_sym("quote"), al_sym("get")),
                                sexp(al_sym("quote"), al_sym("post"))
                              )
                            ),
                            nullptr,
                            true
                          )) &&
                          al_is_null(xao_type_expr_p_with(
                            sexp(
                              al_sym("or"),
                              sexp(
                                al_sym("or"),
                                sexp(al_sym("quote"), al_sym("get")),
                                sexp(al_sym("quote"), al_sym("post"))
                              ),
                              al_sym("str")
                            ),
                            nullptr,
                            true
                          )) &&
                          al_is_null(xao_type_expr_p_with(
                            sexp(
                              al_sym("or"),
                              sexp(
                                al_sym("or"),
                                sexp(al_sym("quote"), al_sym("get")),
                                sexp(al_sym("quote"), al_sym("post"))
                              ),
                              sexp(al_sym("quote"), al_sym("put"))
                            ),
                            nullptr,
                            true
                          )) &&
                          al_is_null(xao_type_expr_p_with(
                            sexp(
                              al_sym("or"),
                              sexp(
                                al_sym("or"),
                                sexp(al_sym("quote"), al_sym("get")),
                                sexp(al_sym("quote"), al_sym("post"))
                              ),
                              sexp(al_sym("quote"), al_sym("get"))
                            ),
                            nullptr,
                            true
                          )));
                      }
                    );
                  }
                );
              }
            );
          }
        );
      }
    ),
    "singleton symbol types accepted in type positions, rejected nested and for non-symbol quotes"
  ));
}

/// Wave-T12 #4: singleton symbol literal types, closed and mixed unions, and `case` arms over them survive
/// optimization untouched while unrelated bodies in the same source are still folded.
// effects: !io
[[nodiscard]] bool xao_st_test_t12_symbol_types(auto laws) {
  return al_truthy(xao_all_pass(
    xao_st_t12_roundtrip(
      "t12-sym-type-roundtrip",
      xao_st_t12_sym_src(),
      xao_st_t12_sym_expected(),
      int64_t{2},
      laws
    ),
    xao_st_t12_text_check(
      "t12-case-keys-bare-vs-quoted",
      "(def pick ((m sym)) -> i64 (case m ((get) (fx+ 100 1)) (('get) (fx+ 200 2)) ((post put) 3) (t (fx+ 0 0))))",
      sexp("(case m ((get) 101) (('get) 202) ((post put) 3) (t 0))"),
      sexp("(('get) 101)", "((get) 202)", "((quote get) 101)"),
      int64_t{1},
      laws
    ),
    xao_st_t12_text_check(
      "t12-case-arms-order-kept",
      "(def code ((m (or 'get 'post 'put 'delete))) -> i64 (case m ((get) (fx* 100 2)) ((post) 201) ((put) 200) ((delete) (fx+ 200 4))))",
      sexp(
        "((m (or 'get 'post 'put 'delete)))",
        "(case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204))"
      ),
      sexp("((get post)", "((post) 200)"),
      int64_t{1},
      laws
    ),
    xao_st_t12_sym_negatives(laws),
    xao_st_t12_sym_grammar()
  ));
}

/// Source of the feature #5 round-trip program: all six length-indexed families and their `!`-unique spellings
/// carrying a symbolic length, a length-preserving return type, and two foldable bodies.
// local
[[nodiscard]] std::string xao_st_t12_vlen_src() {
  return al_cat("(def (dot n) ((a (f64-vec n)) (b (f64-vec n))) -> f64 (f64-vec-ref a 0))\n", "(def (at2 n) ((a (i64-vec n)) (b (i64-vec n)) (i i64)) -> i64 (i64-vec-ref b i))\n", "(def (copyv n) ((a (i64-vec n))) -> (i64-vec n) a)\n", "(def (gen e n) ((a (vec e n))) -> (vec e n) a)\n", "(def (packs n) ((a (u8-vec n)) (b (!u8-vec n)) (c (i32-vec n)) (d (f32-vec n)) (g (!f64-vec n)) (h (!vec i64 n))) -> i64 (fx* (fx+ 1 2) 7))\n", "(def lits ((a (i64-vec 4)) (b (f64-vec 8))) -> i64 (fx+ 10 0))\n");
}

/// Expected emission of the feature #5 program: every symbolic length parameter still in its slot, never dropped
/// and never erased to the unindexed form, with only the two foldable bodies rewritten.
// local
[[nodiscard]] std::string xao_st_t12_vlen_expected() {
  return al_cat("(def (dot n) ((a (f64-vec n)) (b (f64-vec n))) -> f64 (f64-vec-ref a 0))\n\n", "(def (at2 n) ((a (i64-vec n)) (b (i64-vec n)) (i i64)) -> i64 (i64-vec-ref b i))\n\n", "(def (copyv n) ((a (i64-vec n))) -> (i64-vec n) a)\n\n", "(def (gen e n) ((a (vec e n))) -> (vec e n) a)\n\n", "(def (packs n) ((a (u8-vec n)) (b (!u8-vec n)) (c (i32-vec n)) (d (f32-vec n)) (g (!f64-vec n)) (h (!vec i64 n))) -> i64 21)\n\n", "(def lits ((a (i64-vec 4)) (b (f64-vec 8))) -> i64 10)\n");
}

/// Feature #5 negatives: a free length symbol and a binder used as both element type and length are malformed, so
/// the def is kept verbatim; literal lengths and their existing bounds keep today's behaviour.
// local
// effects: !io
[[nodiscard]] bool xao_st_t12_vlen_negatives(auto laws) {
  return al_truthy(xao_all_pass(
    xao_st_check_prog(
      "t12-vlen-free-symbol-kept",
      "(def f ((a (i64-vec m))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(sexp(al_sym("a"), sexp(al_sym("i64-vec"), al_sym("m")))),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx+"), int64_t{1}, int64_t{2})
        ),
        sexp(
          al_sym("def"),
          al_sym("g"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          int64_t{7}
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "t12-vlen-elem-len-clash-kept",
      "(def (f n) ((a (vec n n))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
      sexp(
        sexp(
          al_sym("def"),
          sexp(al_sym("f"), al_sym("n")),
          sexp(sexp(al_sym("a"), sexp(al_sym("vec"), al_sym("n"), al_sym("n")))),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx+"), int64_t{1}, int64_t{2})
        ),
        sexp(
          al_sym("def"),
          al_sym("g"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          int64_t{7}
        )
      ),
      laws
    ),
    xao_st_report(
      "t12-vlen-literal-unchanged",
      al_and(
        xao_type_expr_p_with(sexp(al_sym("i64-vec"), int64_t{0}), nullptr, nullptr),
        [&]() -> AlVal {
          return al_and(
            xao_type_expr_p_with(sexp(al_sym("i64-vec"), int64_t{1048576}), nullptr, nullptr),
            [&]() -> AlVal {
              return al_and(
                xao_type_expr_p_with(sexp(al_sym("vec"), al_sym("i64"), int64_t{4}), nullptr, nullptr),
                [&]() -> AlVal {
                  return (al_is_null(xao_type_expr_p_with(sexp(al_sym("i64-vec"), int64_t{1048577}), nullptr, true)) &&
                    al_is_null(xao_type_expr_p_with(sexp(al_sym("i64-vec"), int64_t{-1}), nullptr, true)) &&
                    al_is_null(xao_type_expr_p_with(al_list(al_sym("i64-vec"), al_f64("4.0")), nullptr, true)));
                }
              );
            }
          );
        }
      ),
      "literal length indexes and their 0..1048576 bound unchanged"
    )
  ));
}

/// Wave-T12 #5: a symbolic length parameter bound by a generic header is accepted in every length-indexed family
/// and preserved exactly, while a free or doubly-bound symbol still fails closed.
// effects: !io
[[nodiscard]] bool xao_st_test_t12_length_vars(auto laws) {
  const auto tp_n = al_put(al_put(AlMap{}, "n", true), "e", true);
  return al_truthy(xao_all_pass(
    xao_st_t12_roundtrip(
      "t12-vlen-roundtrip",
      xao_st_t12_vlen_src(),
      xao_st_t12_vlen_expected(),
      int64_t{2},
      laws
    ),
    xao_st_report(
      "t12-vlen-grammar",
      al_and(
        xao_proper_list_all_p(
          sexp(
            sexp(al_sym("i64-vec"), al_sym("n")),
            sexp(al_sym("!i64-vec"), al_sym("n")),
            sexp(al_sym("f64-vec"), al_sym("n")),
            sexp(al_sym("!f64-vec"), al_sym("n")),
            sexp(al_sym("f32-vec"), al_sym("n")),
            sexp(al_sym("!f32-vec"), al_sym("n")),
            sexp(al_sym("i32-vec"), al_sym("n")),
            sexp(al_sym("!i32-vec"), al_sym("n")),
            sexp(al_sym("u8-vec"), al_sym("n")),
            sexp(al_sym("!u8-vec"), al_sym("n")),
            sexp(al_sym("vec"), al_sym("i64"), al_sym("n")),
            sexp(al_sym("vec"), al_sym("e"), al_sym("n")),
            sexp(al_sym("!vec"), al_sym("i64"), al_sym("n"))
          ),
          [=](auto ty) -> AlVal {
            return xao_type_expr_p_with(ty, tp_n, nullptr);
          }
        ),
        [&]() -> AlVal {
          return xao_proper_list_all_p(
            sexp(
              sexp(al_sym("i64-vec"), al_sym("m")),
              sexp(al_sym("f64-vec"), al_sym("m")),
              sexp(al_sym("vec"), al_sym("i64"), al_sym("m")),
              sexp(al_sym("!vec"), al_sym("i64"), al_sym("m")),
              sexp(al_sym("vec"), al_sym("n"), al_sym("n")),
              sexp(al_sym("vec"), al_sym("e"), al_sym("e"))
            ),
            [=](auto ty) -> AlVal {
              return al_is_null(xao_type_expr_p_with(ty, tp_n, true));
            }
          );
        }
      ),
      "symbolic lengths accepted only for header-bound binders, never free, never dual-purpose"
    ),
    xao_st_t12_vlen_negatives(laws)
  ));
}

/// Source of the feature #6 round-trip program: single and multi-predicate refined aliases, a chained alias, a
/// refined string alias, refined struct and ADT fields, an inline refined field, and one foldable body.
// local
[[nodiscard]] std::string xao_st_t12_refine_src() {
  return al_cat("(type port (i64 p (and (>= p 1) (<= p 65535))))\n", "(type port2 (i64 p (>= p 1) (<= p 65535)))\n", "(type privport (port p (<= p 1023)))\n", "(type nonemptystr (str s (> (string-length s) 0)))\n", "(struct endpoint (host nonemptystr) (port port))\n", "(struct interval (lo i64) (hi (i64 h (>= h 0))))\n", "(data bounds (range (lo port) (hi port)))\n", "(def usei ((x i64) (y i64)) -> i64 (fx* (fx+ 1 2) x))\n");
}

/// Expected emission of the feature #6 program: every predicate kept in its original order and shape, the
/// multi-predicate list never folded into a different form, with only the foldable body rewritten.
// local
[[nodiscard]] std::string xao_st_t12_refine_expected() {
  return al_cat("(type port (i64 p (and (>= p 1) (<= p 65535))))\n\n", "(type port2 (i64 p (>= p 1) (<= p 65535)))\n\n", "(type privport (port p (<= p 1023)))\n\n", "(type nonemptystr (str s (> (string-length s) 0)))\n\n", "(struct endpoint (host nonemptystr) (port port))\n\n", "(struct interval (lo i64) (hi (i64 h (>= h 0))))\n\n", "(data bounds (range (lo port) (hi port)))\n\n", "(def usei ((x i64) (y i64)) -> i64 (fx* 3 x))\n");
}

/// Feature #6 negatives: a predicate-less alias and an alias cycle are malformed declarations, so the whole
/// program is kept verbatim, and a refined alias nested in a container still fails closed per def.
// local
// effects: !io
[[nodiscard]] bool xao_st_t12_refine_negatives(auto laws) {
  return al_truthy(xao_all_pass(
    xao_st_check_prog(
      "t12-refine-zero-pred-kept",
      "(type bad (i64 p)) (def g ((x i64)) -> i64 (fx+ 3 4))",
      sexp(
        sexp(al_sym("type"), al_sym("bad"), sexp(al_sym("i64"), al_sym("p"))),
        sexp(
          al_sym("def"),
          al_sym("g"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx+"), int64_t{3}, int64_t{4})
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "t12-refine-alias-cycle-kept",
      "(type a (b p (>= p 1))) (type b (a p (>= p 2))) (def g ((x i64)) -> i64 (fx+ 3 4))",
      sexp(
        sexp(
          al_sym("type"),
          al_sym("a"),
          sexp(al_sym("b"), al_sym("p"), sexp(al_sym(">="), al_sym("p"), int64_t{1}))
        ),
        sexp(
          al_sym("type"),
          al_sym("b"),
          sexp(al_sym("a"), al_sym("p"), sexp(al_sym(">="), al_sym("p"), int64_t{2}))
        ),
        sexp(
          al_sym("def"),
          al_sym("g"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx+"), int64_t{3}, int64_t{4})
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "t12-refine-nested-kept",
      "(type port (i64 p (>= p 1))) (def f ((a (? port))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
      sexp(
        sexp(
          al_sym("type"),
          al_sym("port"),
          sexp(al_sym("i64"), al_sym("p"), sexp(al_sym(">="), al_sym("p"), int64_t{1}))
        ),
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(sexp(al_sym("a"), sexp(al_sym("?"), al_sym("port")))),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx+"), int64_t{1}, int64_t{2})
        ),
        sexp(
          al_sym("def"),
          al_sym("g"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          int64_t{7}
        )
      ),
      laws
    )
  ));
}

/// Wave-T12 #6: refinement type aliases and inline refined struct or ADT fields are accepted and emitted back with
/// every predicate intact, while the existing inline parameter and return refinements keep working as before.
// effects: !io
[[nodiscard]] bool xao_st_test_t12_refinements(auto laws) {
  return al_truthy(xao_all_pass(
    xao_st_t12_roundtrip(
      "t12-refine-roundtrip",
      xao_st_t12_refine_src(),
      xao_st_t12_refine_expected(),
      int64_t{1},
      laws
    ),
    xao_st_t12_text_check(
      "t12-refine-inline-param-unchanged",
      "(def f ((x i64 (> x 0)) (y i64)) -> (i64 (> result 0)) (fx+ (fx* 2 3) x))",
      sexp("(def f ((x i64 (> x 0)) (y i64)) -> (i64 (> result 0)) (fx+ 6 x))"),
      {},
      int64_t{1},
      laws
    ),
    xao_st_report(
      "t12-refine-grammar",
      al_and(
        xao_type_expr_p_with(
          sexp(al_sym("i64"), al_sym("p"), sexp(al_sym(">="), al_sym("p"), int64_t{1})),
          nullptr,
          nullptr
        ),
        [&]() -> AlVal {
          return al_and(
            xao_type_expr_p_with(
              sexp(
                al_sym("i64"),
                al_sym("p"),
                sexp(
                  al_sym("and"),
                  sexp(al_sym(">="), al_sym("p"), int64_t{1}),
                  sexp(al_sym("<="), al_sym("p"), int64_t{65535})
                )
              ),
              nullptr,
              nullptr
            ),
            [&]() -> AlVal {
              return al_and(
                xao_type_expr_p_with(
                  sexp(
                    al_sym("i64"),
                    al_sym("p"),
                    sexp(al_sym(">="), al_sym("p"), int64_t{1}),
                    sexp(al_sym("<="), al_sym("p"), int64_t{65535})
                  ),
                  nullptr,
                  nullptr
                ),
                [&]() -> AlVal {
                  return al_and(
                    xao_type_expr_p_with(
                      sexp(
                        al_sym("str"),
                        al_sym("s"),
                        sexp(al_sym(">"), sexp(al_sym("string-length"), al_sym("s")), int64_t{0})
                      ),
                      nullptr,
                      nullptr
                    ),
                    [&]() -> AlVal {
                      return (al_is_null(xao_type_expr_p_with(sexp(al_sym("i64"), al_sym("p")), nullptr, true)) &&
                        al_is_null(xao_type_expr_p_with(
                          sexp(al_sym("i64"), al_sym("i64"), sexp(al_sym(">="), al_sym("i64"), int64_t{1})),
                          nullptr,
                          true
                        )) &&
                        al_is_null(xao_type_expr_p_with(
                          sexp(al_sym("i64"), true, sexp(al_sym(">="), true, int64_t{1})),
                          nullptr,
                          true
                        )) &&
                        al_is_null(xao_type_expr_p_with(sexp(al_sym("i64"), al_sym("p"), int64_t{7}), nullptr, true)) &&
                        al_is_null(xao_type_expr_p_with(
                          sexp(
                            al_sym("?"),
                            sexp(al_sym("i64"), al_sym("p"), sexp(al_sym(">="), al_sym("p"), int64_t{1}))
                          ),
                          nullptr,
                          true
                        )) &&
                        al_is_null(xao_type_expr_p_with(
                          sexp(
                            al_sym("vec"),
                            sexp(al_sym("i64"), al_sym("p"), sexp(al_sym(">="), al_sym("p"), int64_t{1}))
                          ),
                          nullptr,
                          true
                        )));
                    }
                  );
                }
              );
            }
          );
        }
      ),
      "refinement shapes accepted in declaration positions, rejected nested and without a predicate"
    ),
    xao_st_t12_refine_negatives(laws)
  ));
}

/// Wave-T12 adversarial review regressions: every finding of the independent audit of the first T12 commit is
/// pinned here, so an accepted new form can never reopen an `int`/`num` fail-closed guard, fabricate a struct
/// accessor name, widen the refinement reading, or bypass the nested-singleton rejection in return position.
// effects: !io
[[nodiscard]] bool xao_st_test_t12_review(auto laws) {
  return al_truthy(xao_all_pass(
    xao_st_check_prog(
      "t12-refine-int-num-fail-closed",
      "(type PosInt (int p (>= p 0))) (def f ((x (int p (>= p 0)))) -> i64 (fx* (fx+ x 1) 8)) (def g ((x PosInt)) -> i64 (fx* (fx+ x 1) 8)) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
      sexp(
        sexp(
          al_sym("type"),
          al_sym("posint"),
          sexp(al_sym("int"), al_sym("p"), sexp(al_sym(">="), al_sym("p"), int64_t{0}))
        ),
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(
            sexp(
              al_sym("x"),
              sexp(al_sym("int"), al_sym("p"), sexp(al_sym(">="), al_sym("p"), int64_t{0}))
            )
          ),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx*"), sexp(al_sym("fx+"), al_sym("x"), int64_t{1}), int64_t{8})
        ),
        sexp(
          al_sym("def"),
          al_sym("g"),
          sexp(sexp(al_sym("x"), al_sym("posint"))),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx*"), sexp(al_sym("fx+"), al_sym("x"), int64_t{1}), int64_t{8})
        ),
        sexp(
          al_sym("def"),
          al_sym("h"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fxshl"), sexp(al_sym("fx+"), al_sym("x"), int64_t{1}), int64_t{3})
        )
      ),
      laws
    ),
    xao_st_report(
      "t12-declared-kind-through-refinement",
      (al_eq(xao_declared_type_kind(sexp(al_sym("int"), al_sym("p"), sexp(al_sym(">="), al_sym("p"), int64_t{0}))), al_sym("exact-int")) &&
        al_eq(xao_declared_type_kind(sexp(al_sym("integer"), al_sym("p"), sexp(al_sym(">="), al_sym("p"), int64_t{0}))), al_sym("exact-int")) &&
        al_eq(xao_declared_type_kind(sexp(al_sym("num"), al_sym("p"), sexp(al_sym(">="), al_sym("p"), int64_t{0}))), al_sym("num")) &&
        al_eq(xao_declared_type_kind(sexp(al_sym("number"), al_sym("p"), sexp(al_sym(">="), al_sym("p"), int64_t{0}))), al_sym("num")) &&
        al_is_null(xao_declared_type_kind(sexp(al_sym("i64"), al_sym("p"), sexp(al_sym(">="), al_sym("p"), int64_t{0})))) &&
        al_eq(xao_declared_type_kind_al(
          al_sym("myint"),
          al_put(AlMap{}, "myint", std::vector<AlVal>{al_sym("alias"), nullptr, al_sym("int")})
        ), al_sym("exact-int")) &&
        al_is_null(xao_declared_type_kind_al(
          al_sym("myi64"),
          al_put(AlMap{}, "myi64", std::vector<AlVal>{al_sym("alias"), nullptr, al_sym("i64")})
        ))),
      "int and num keep their fail-closed kind through a refinement base and through a declared alias"
    ),
    xao_st_check_prog(
      "t12-struct-alias-accessor-not-total",
      "(type Port (i64 p (>= p 1))) (struct S (p Port)) (def bad () (if s-port 1 1)) (def real () (if s-p 1 1))",
      sexp(
        sexp(
          al_sym("type"),
          al_sym("port"),
          sexp(al_sym("i64"), al_sym("p"), sexp(al_sym(">="), al_sym("p"), int64_t{1}))
        ),
        sexp(al_sym("struct"), al_sym("s"), sexp(al_sym("p"), al_sym("port"))),
        sexp(
          al_sym("def"),
          al_sym("bad"),
          nullptr,
          sexp(al_sym("if"), al_sym("s-port"), int64_t{1}, int64_t{1})
        ),
        sexp(al_sym("def"), al_sym("real"), nullptr, int64_t{1})
      ),
      laws
    ),
    xao_st_check_prog(
      "t12-refine-head-not-an-expression",
      "(def g1 ((x (MyType a (!vec i64)))) -> i64 (fx+ 1 2)) (def g2 ((x (if p (> p 0)))) -> i64 (fx+ 1 2)) (def g3 ((x (fx+ p (> p 0)))) -> i64 (fx+ 1 2)) (def g4 ((x i64)) -> i64 (fx+ 3 4))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("g1"),
          sexp(
            sexp(
              al_sym("x"),
              sexp(al_sym("mytype"), al_sym("a"), sexp(al_sym("!vec"), al_sym("i64")))
            )
          ),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx+"), int64_t{1}, int64_t{2})
        ),
        sexp(
          al_sym("def"),
          al_sym("g2"),
          sexp(
            sexp(
              al_sym("x"),
              sexp(al_sym("if"), al_sym("p"), sexp(al_sym(">"), al_sym("p"), int64_t{0}))
            )
          ),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx+"), int64_t{1}, int64_t{2})
        ),
        sexp(
          al_sym("def"),
          al_sym("g3"),
          sexp(
            sexp(
              al_sym("x"),
              sexp(al_sym("fx+"), al_sym("p"), sexp(al_sym(">"), al_sym("p"), int64_t{0}))
            )
          ),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx+"), int64_t{1}, int64_t{2})
        ),
        sexp(
          al_sym("def"),
          al_sym("g4"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          int64_t{7}
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "t12-sym-nested-in-return-kept",
      "(def r1 ((x i64)) -> (vec (or 'get 'post)) (fx+ 1 2)) (def r2 ((x i64)) -> (i64-vec 'ok) (fx+ 1 2)) (def ok1 ((x i64)) -> (or 'get 'post) (fx+ 1 2)) (def ok2 ((x i64)) -> (i64 (> result 0)) (fx+ 1 2))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("r1"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          sexp(
            al_sym("vec"),
            sexp(
              al_sym("or"),
              sexp(al_sym("quote"), al_sym("get")),
              sexp(al_sym("quote"), al_sym("post"))
            )
          ),
          sexp(al_sym("fx+"), int64_t{1}, int64_t{2})
        ),
        sexp(
          al_sym("def"),
          al_sym("r2"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          sexp(al_sym("i64-vec"), sexp(al_sym("quote"), al_sym("ok"))),
          sexp(al_sym("fx+"), int64_t{1}, int64_t{2})
        ),
        sexp(
          al_sym("def"),
          al_sym("ok1"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          sexp(
            al_sym("or"),
            sexp(al_sym("quote"), al_sym("get")),
            sexp(al_sym("quote"), al_sym("post"))
          ),
          int64_t{3}
        ),
        sexp(
          al_sym("def"),
          al_sym("ok2"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          sexp(al_sym("i64"), sexp(al_sym(">"), al_sym("result"), int64_t{0})),
          int64_t{3}
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "t12-refine-container-base-accepted",
      "(type NonEmptyList (list xs (> (len xs) 0))) (type NonEmptyIVec (i64-vec v (> (i64-vec-len v) 0))) (def use ((x i64)) -> i64 (fx* (fx+ 1 2) x))",
      sexp(
        sexp(
          al_sym("type"),
          al_sym("nonemptylist"),
          sexp(
            al_sym("list"),
            al_sym("xs"),
            sexp(al_sym(">"), sexp(al_sym("len"), al_sym("xs")), int64_t{0})
          )
        ),
        sexp(
          al_sym("type"),
          al_sym("nonemptyivec"),
          sexp(
            al_sym("i64-vec"),
            al_sym("v"),
            sexp(al_sym(">"), sexp(al_sym("i64-vec-len"), al_sym("v")), int64_t{0})
          )
        ),
        sexp(
          al_sym("def"),
          al_sym("use"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx*"), int64_t{3}, al_sym("x"))
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "t12-vlen-elem-clash-kept",
      "(def (f N) ((a (i64-vec N)) (b N)) -> i64 (fx+ 1 2)) (def (g N) ((a (vec (list N) N))) -> i64 (fx+ 1 2)) (def (h N) ((a (i64-vec N)) (b (map str N))) -> i64 (fx+ 1 2)) (def (i N) ((a (i64-vec N)) (b (fn (N) i64))) -> i64 (fx+ 1 2)) (def (j N) ((a (i64-vec N))) -> N (fx+ 1 2)) (def (k N) ((a (i64-vec N))) -> i64 (fx+ 1 2))",
      sexp(
        sexp(
          al_sym("def"),
          sexp(al_sym("f"), al_sym("n")),
          sexp(
            sexp(al_sym("a"), sexp(al_sym("i64-vec"), al_sym("n"))),
            sexp(al_sym("b"), al_sym("n"))
          ),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx+"), int64_t{1}, int64_t{2})
        ),
        sexp(
          al_sym("def"),
          sexp(al_sym("g"), al_sym("n")),
          sexp(sexp(al_sym("a"), sexp(al_sym("vec"), sexp(al_sym("list"), al_sym("n")), al_sym("n")))),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx+"), int64_t{1}, int64_t{2})
        ),
        sexp(
          al_sym("def"),
          sexp(al_sym("h"), al_sym("n")),
          sexp(
            sexp(al_sym("a"), sexp(al_sym("i64-vec"), al_sym("n"))),
            sexp(al_sym("b"), sexp(al_sym("map"), al_sym("str"), al_sym("n")))
          ),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx+"), int64_t{1}, int64_t{2})
        ),
        sexp(
          al_sym("def"),
          sexp(al_sym("i"), al_sym("n")),
          sexp(
            sexp(al_sym("a"), sexp(al_sym("i64-vec"), al_sym("n"))),
            sexp(al_sym("b"), sexp(al_sym("fn"), sexp(al_sym("n")), al_sym("i64")))
          ),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx+"), int64_t{1}, int64_t{2})
        ),
        sexp(
          al_sym("def"),
          sexp(al_sym("j"), al_sym("n")),
          sexp(sexp(al_sym("a"), sexp(al_sym("i64-vec"), al_sym("n")))),
          al_sym("->"),
          al_sym("n"),
          sexp(al_sym("fx+"), int64_t{1}, int64_t{2})
        ),
        sexp(
          al_sym("def"),
          sexp(al_sym("k"), al_sym("n")),
          sexp(sexp(al_sym("a"), sexp(al_sym("i64-vec"), al_sym("n")))),
          al_sym("->"),
          al_sym("i64"),
          int64_t{3}
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "t12-vlen-clash-through-alias-kept",
      "(type (VN k) (i64-vec k)) (def (o N) ((a (VN N)) (b N)) -> i64 (fx+ 1 2)) (def (p N) ((a (VN N)) (b (VN N))) -> i64 (fx+ 1 2))",
      sexp(
        sexp(
          al_sym("type"),
          sexp(al_sym("vn"), al_sym("k")),
          sexp(al_sym("i64-vec"), al_sym("k"))
        ),
        sexp(
          al_sym("def"),
          sexp(al_sym("o"), al_sym("n")),
          sexp(sexp(al_sym("a"), sexp(al_sym("vn"), al_sym("n"))), sexp(al_sym("b"), al_sym("n"))),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx+"), int64_t{1}, int64_t{2})
        ),
        sexp(
          al_sym("def"),
          sexp(al_sym("p"), al_sym("n")),
          sexp(
            sexp(al_sym("a"), sexp(al_sym("vn"), al_sym("n"))),
            sexp(al_sym("b"), sexp(al_sym("vn"), al_sym("n")))
          ),
          al_sym("->"),
          al_sym("i64"),
          int64_t{3}
        )
      ),
      laws
    ),
    xao_st_test_t12_binder_shadow(laws)
  ));
}

/// Merge-review Tools-MEDIUM-2: the reader folds symbol case, so `(type P (int p (>= p 0)))` writes a refinement
/// whose binder IS the alias being declared. That spelling is legal (the binder shadows the alias inside the
/// predicate), and misreading it as a malformed applied type used to make alien-opt a whole-program no-op. Pinned
/// here with the shadowing rules it must NOT relax and with the per-def `int` protection it must NOT lose.
// local
// effects: !io
[[nodiscard]] bool xao_st_test_t12_binder_shadow(auto laws) {
  return al_truthy(xao_all_pass(
    xao_st_check_prog(
      "t12-refine-binder-shadows-own-alias",
      "(type P (int p (>= p 0))) (def g ((x P)) -> i64 (fx* (fx+ x 1) 8)) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
      sexp(
        sexp(
          al_sym("type"),
          al_sym("p"),
          sexp(al_sym("int"), al_sym("p"), sexp(al_sym(">="), al_sym("p"), int64_t{0}))
        ),
        sexp(
          al_sym("def"),
          al_sym("g"),
          sexp(sexp(al_sym("x"), al_sym("p"))),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx*"), sexp(al_sym("fx+"), al_sym("x"), int64_t{1}), int64_t{8})
        ),
        sexp(
          al_sym("def"),
          al_sym("h"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fxshl"), sexp(al_sym("fx+"), al_sym("x"), int64_t{1}), int64_t{3})
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "t12-refine-binder-shadows-own-alias-in-module",
      "(module m (export P) (type P (i64 p (>= p 1))) (def pid ((x P)) -> i64 (fx* (fx+ x 1) 8))) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
      sexp(
        sexp(
          al_sym("module"),
          al_sym("m"),
          sexp(al_sym("export"), al_sym("p")),
          sexp(
            al_sym("type"),
            al_sym("p"),
            sexp(al_sym("i64"), al_sym("p"), sexp(al_sym(">="), al_sym("p"), int64_t{1}))
          ),
          sexp(
            al_sym("def"),
            al_sym("pid"),
            sexp(sexp(al_sym("x"), al_sym("p"))),
            al_sym("->"),
            al_sym("i64"),
            sexp(al_sym("fxshl"), sexp(al_sym("fx+"), al_sym("x"), int64_t{1}), int64_t{3})
          )
        ),
        sexp(
          al_sym("def"),
          al_sym("h"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fxshl"), sexp(al_sym("fx+"), al_sym("x"), int64_t{1}), int64_t{3})
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "t12-refine-inline-binder-shadow-kept",
      "(type P (int p (>= p 0))) (def f ((x (int p (>= p 0)))) -> i64 (fx* (fx+ x 1) 8)) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
      sexp(
        sexp(
          al_sym("type"),
          al_sym("p"),
          sexp(al_sym("int"), al_sym("p"), sexp(al_sym(">="), al_sym("p"), int64_t{0}))
        ),
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(
            sexp(
              al_sym("x"),
              sexp(al_sym("int"), al_sym("p"), sexp(al_sym(">="), al_sym("p"), int64_t{0}))
            )
          ),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx*"), sexp(al_sym("fx+"), al_sym("x"), int64_t{1}), int64_t{8})
        ),
        sexp(
          al_sym("def"),
          al_sym("h"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fxshl"), sexp(al_sym("fx+"), al_sym("x"), int64_t{1}), int64_t{3})
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "t12-refine-binder-shadows-other-decl-kept",
      "(struct Foo (a i64)) (type Bad (i64 Foo (> Foo 0))) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
      sexp(
        sexp(al_sym("struct"), al_sym("foo"), sexp(al_sym("a"), al_sym("i64"))),
        sexp(
          al_sym("type"),
          al_sym("bad"),
          sexp(al_sym("i64"), al_sym("foo"), sexp(al_sym(">"), al_sym("foo"), int64_t{0}))
        ),
        sexp(
          al_sym("def"),
          al_sym("h"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx*"), sexp(al_sym("fx+"), al_sym("x"), int64_t{1}), int64_t{8})
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "t12-refine-self-base-kept",
      "(type P (P p (> p 0))) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
      sexp(
        sexp(
          al_sym("type"),
          al_sym("p"),
          sexp(al_sym("p"), al_sym("p"), sexp(al_sym(">"), al_sym("p"), int64_t{0}))
        ),
        sexp(
          al_sym("def"),
          al_sym("h"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx*"), sexp(al_sym("fx+"), al_sym("x"), int64_t{1}), int64_t{8})
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "t14-refine-per-decl-binder-scoping",
      "(type P (i64 p (>= p 1))) (type Q (i64 p (<= p 10))) (def h ((x P) (y Q)) -> i64 (fx* (fx+ x 1) 8))",
      sexp(
        sexp(
          al_sym("type"),
          al_sym("p"),
          sexp(al_sym("i64"), al_sym("p"), sexp(al_sym(">="), al_sym("p"), int64_t{1}))
        ),
        sexp(
          al_sym("type"),
          al_sym("q"),
          sexp(al_sym("i64"), al_sym("p"), sexp(al_sym("<="), al_sym("p"), int64_t{10}))
        ),
        sexp(
          al_sym("def"),
          al_sym("h"),
          sexp(sexp(al_sym("x"), al_sym("p")), sexp(al_sym("y"), al_sym("q"))),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fxshl"), sexp(al_sym("fx+"), al_sym("x"), int64_t{1}), int64_t{3})
        )
      ),
      laws
    )
  ));
}

/// Compare optimized forms under a law set that includes TRUSTED custom laws, where the verified count is the
/// custom marker rather than the rewrite count, so the plain program assertion cannot be used.
// local
// effects: !io
[[nodiscard]] bool xao_st_t12_prog_laws(std::string name, std::string src, std::string expected, auto laws) {
  const auto pres = xao_parse_lisp(src);
  if (al_is_null(al_head(pres))) {
    return al_truthy(xao_st_report(name, nullptr, al_tail(pres)));
  } else {
    const auto [oforms, _d, _r, _v, _on, _nn] = xao_optimize_program(al_tail(pres), laws, int64_t{4}, int64_t{250});
    const auto out = xao_format_out(oforms);
    return al_truthy(xao_st_report(name, al_equal(out, expected), al_cat(out, " (expected ", expected, ")")));
  }
}

/// The built-in law set plus one trusted custom strength-reduction law: a custom law is NOT blocked by a merely
/// non-integer operand, so it is the sharpest probe that an `int`/`num` taint really reached the operand.
// local
[[nodiscard]] AlVal xao_st_t12_custom_laws(auto laws) {
  const auto r = xao_parse_law_forms(
    sexp(
      sexp(
        al_sym("law"),
        al_sym("t12-shr"),
        sexp(al_sym("x")),
        sexp(al_sym("fx*"), al_sym("x"), int64_t{8}),
        sexp(al_sym("fxshl"), al_sym("x"), int64_t{3})
      )
    )
  );
  if (al_is_null(al_head(r))) {
    return laws;
  } else {
    return xao_append_fast(laws, al_tail(r));
  }
}

/// Compile and run the original and the optimized program and require identical exit status and output. A rewrite
/// that erased a runtime trap would show up here as a passing optimized binary against a trapping original.
// local
// effects: (!io !fs !exec !try)
[[nodiscard]] bool xao_st_t12_live_parity(std::string name, std::string src, auto laws, auto tmp_dir) {
  const auto comp = xao_resolve_compiler();
  if (al_is_null(comp)) {
    return al_truthy(xao_st_report(name, nullptr, "alien-compiler binary not found"));
  } else {
    const auto op = xao_path_join(tmp_dir, al_cat(name, "-o.aln"));
    const auto np = xao_path_join(tmp_dir, al_cat(name, "-n.aln"));
    const auto ob = xao_path_join(tmp_dir, al_cat(name, "-o.elf"));
    const auto nb = xao_path_join(tmp_dir, al_cat(name, "-n.elf"));
    const auto pres = xao_parse_lisp(src);
    if (al_is_null(al_head(pres))) {
      return al_truthy(xao_st_report(name, nullptr, al_tail(pres)));
    } else {
      const auto [oforms, _d, _r, _v, _on, _nn] = xao_optimize_program(al_tail(pres), laws, int64_t{4}, int64_t{250});
      (void)(al_write_file(op, src));
      (void)(al_write_file(np, xao_format_out(oforms)));
      const auto c1 = al_sys_exec(al_list(
        comp,
        "--call",
        "xa-compile-air-m4b-elf-packed",
        "--aln-file-arg",
        op,
        "--out-elf",
        ob
      ), "");
      const auto c2 = al_sys_exec(al_list(
        comp,
        "--call",
        "xa-compile-air-m4b-elf-packed",
        "--aln-file-arg",
        np,
        "--out-elf",
        nb
      ), "");
      if ((!(al_head(c1) == int64_t{0})) || (!(al_head(c2) == int64_t{0}))) {
        return al_truthy(xao_st_report(
          name,
          nullptr,
          al_cat("compile failed rc1=", al_str(al_head(c1)), " rc2=", al_str(al_head(c2)))
        ));
      } else {
        const auto r1 = al_sys_exec(al_list(ob), "");
        const auto r2 = al_sys_exec(al_list(nb), "");
        return al_truthy(xao_st_report(
          name,
          ((al_head(r1) == al_head(r2)) && al_equal(al_nth(int64_t{1}, r1), al_nth(int64_t{1}, r2))),
          al_cat("orig rc=", al_str(al_head(r1)), " vs opt rc=", al_str(al_head(r2)), " stdout ", (al_equal(al_nth(int64_t{1}, r1), al_nth(int64_t{1}, r2)) ? "EXACT" : "MISMATCH"))
        ));
      }
    }
  }
}

/// Build a closed singleton symbol union of `n` distinct arms, for the Wave-T12 512-arm cap check.
// local
[[nodiscard]] AlVal xao_st_t12_sym_union(int64_t n, auto acc) {
  if (n <= int64_t{0}) {
    return al_cons(al_sym("or"), acc);
  } else {
    return xao_st_t12_sym_union(
      al_fx_sub(n, int64_t{1}),
      al_cons(al_list(al_sym("quote"), al_sym(al_cat("s", al_str(n)))), acc)
    );
  }
}

/// Build a refinement over `i64` carrying `n` predicates, for the Wave-T12 64-predicate cap check.
// local
[[nodiscard]] AlVal xao_st_t12_refine_of(int64_t n, auto acc) {
  if (n <= int64_t{0}) {
    return al_cons(al_sym("i64"), al_cons(al_sym("p"), acc));
  } else {
    return xao_st_t12_refine_of(
      al_fx_sub(n, int64_t{1}),
      al_cons(al_list(al_sym(">"), al_sym("p"), n), acc)
    );
  }
}

/// Second-review regressions: an `int`/`num` reached through a plain, refined or GENERIC alias in a return type,
/// struct field, ADT field or parameter must keep its fail-closed taint even against a trusted custom law, and a
/// type form alien-opt cannot fully classify must leave its def verbatim instead of exposing it to any law.
// effects: (!io !fs !exec !try)
[[nodiscard]] bool xao_st_test_t12_review_b(auto laws, auto tmp_dir) {
  const auto claws = xao_st_t12_custom_laws(laws);
  return al_truthy(xao_all_pass(
    xao_st_t12_prog_laws(
      "t12-alias-num-return-taint",
      "(type MyNum num) (def gn () -> MyNum (f64/ 0.0 0.0)) (def f () (fx* (gn) 8)) (def ctl ((x i64)) -> i64 (fx* x 8))",
      al_cat("(type mynum num)\n\n(def gn nil -> mynum (f64/ 0.0 0.0))\n\n", "(def f nil (fx* (gn) 8))\n\n(def ctl ((x i64)) -> i64 (fxshl x 3))\n"),
      claws
    ),
    xao_st_t12_prog_laws(
      "t12-generic-alias-param-taint",
      "(type (Id a) a) (def f ((x (Id num))) (fx* x 8)) (def ctl ((x i64)) -> i64 (fx* x 8))",
      al_cat("(type (id a) a)\n\n(def f ((x (id num))) (fx* x 8))\n\n", "(def ctl ((x i64)) -> i64 (fxshl x 3))\n"),
      claws
    ),
    xao_st_t12_prog_laws(
      "t12-refined-alias-field-taint",
      "(type PosInt (int p (>= p 0))) (type PosNum (num p (>= p 0))) (struct S (v PosInt)) (data D (A (n PosNum))) (def r1 () -> PosInt 5) (def u1 ((s S)) (fx* (s-v s) 8)) (def u2 ((d D)) (fx* (a-n d) 8)) (def u3 () (fx* (r1) 8))",
      al_cat("(type posint (int p (>= p 0)))\n\n(type posnum (num p (>= p 0)))\n\n", "(struct s (v posint))\n\n(data d (a (n posnum)))\n\n(def r1 nil -> posint 5)\n\n", "(def u1 ((s s)) (fx* (s-v s) 8))\n\n(def u2 ((d d)) (fx* (a-n d) 8))\n\n", "(def u3 nil (fx* (r1) 8))\n"),
      claws
    ),
    xao_st_t12_prog_laws(
      "t12-unclassified-type-exempt-from-custom-laws",
      "(def u1 ((x (UndefBase p (>= p 0)))) -> i64 (fx* x 8)) (def u2 ((m (or (or 'get 'post) 'put))) -> i64 (fx* 2 8)) (def ctl ((x i64)) -> i64 (fx* x 8))",
      al_cat("(def u1 ((x (undefbase p (>= p 0)))) -> i64 (fx* x 8))\n\n", "(def u2 ((m (or (or 'get 'post) 'put))) -> i64 (fx* 2 8))\n\n", "(def ctl ((x i64)) -> i64 (fxshl x 3))\n"),
      claws
    ),
    xao_st_t12_prog_laws(
      "t12-nested-symbolic-length-kept",
      "(def (f N) ((a (list (i64-vec N))) (x i64)) -> i64 (fx* x 8)) (def (g N) ((a (i64-vec N)) (x i64)) -> i64 (fx* x 8)) (def h ((a (list (i64-vec 4))) (x i64)) -> i64 (fx* x 8))",
      al_cat("(def (f n) ((a (list (i64-vec n))) (x i64)) -> i64 (fx* x 8))\n\n", "(def (g n) ((a (i64-vec n)) (x i64)) -> i64 (fxshl x 3))\n\n", "(def h ((a (list (i64-vec 4))) (x i64)) -> i64 (fxshl x 3))\n"),
      claws
    ),
    xao_st_check_prog(
      "t12-refine-binder-must-be-fresh",
      "(type Bad (i64 _ (> _ 0))) (def ok ((x i64)) -> i64 (fx+ 3 4))",
      sexp(
        sexp(
          al_sym("type"),
          al_sym("bad"),
          sexp(al_sym("i64"), al_sym("_"), sexp(al_sym(">"), al_sym("_"), int64_t{0}))
        ),
        sexp(
          al_sym("def"),
          al_sym("ok"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx+"), int64_t{3}, int64_t{4})
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "t12-refine-binder-not-a-type-name",
      "(struct Foo (a i64)) (type Bad (i64 Foo (> Foo 0))) (def ok ((x i64)) -> i64 (fx+ 3 4))",
      sexp(
        sexp(al_sym("struct"), al_sym("foo"), sexp(al_sym("a"), al_sym("i64"))),
        sexp(
          al_sym("type"),
          al_sym("bad"),
          sexp(al_sym("i64"), al_sym("foo"), sexp(al_sym(">"), al_sym("foo"), int64_t{0}))
        ),
        sexp(
          al_sym("def"),
          al_sym("ok"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx+"), int64_t{3}, int64_t{4})
        )
      ),
      laws
    ),
    xao_st_t12_prog_laws(
      "t12-inline-refinement-type-kept",
      "(def a1 ((x (i64 p (> p 0)))) -> i64 (fx* x 8)) (def a2 ((x i64)) -> (i64 r (> r 0)) (fx* x 8)) (def b1 ((x i64 (> x 0))) -> i64 (fx* x 8)) (def b2 ((x i64)) -> (i64 (> result 0)) (fx* x 8))",
      al_cat("(def a1 ((x (i64 p (> p 0)))) -> i64 (fx* x 8))\n\n", "(def a2 ((x i64)) -> (i64 r (> r 0)) (fx* x 8))\n\n", "(def b1 ((x i64 (> x 0))) -> i64 (fxshl x 3))\n\n", "(def b2 ((x i64)) -> (i64 (> result 0)) (fxshl x 3))\n"),
      claws
    ),
    xao_st_report(
      "t12-grammar-caps",
      al_and(
        xao_type_expr_p_with(xao_st_t12_sym_union(int64_t{512}, nullptr), nullptr, nullptr),
        [&]() -> AlVal {
          return al_and(
            al_is_null(xao_type_expr_p_with(xao_st_t12_sym_union(int64_t{513}, nullptr), nullptr, true)),
            [&]() -> AlVal {
              return al_and(
                xao_type_expr_p_with(xao_st_t12_refine_of(int64_t{64}, nullptr), nullptr, nullptr),
                [&]() -> AlVal {
                  return al_is_null(xao_type_expr_p_with(xao_st_t12_refine_of(int64_t{65}, nullptr), nullptr, true));
                }
              );
            }
          );
        }
      ),
      "closed symbol union capped at 512 arms, refinement capped at 64 predicates"
    ),
    xao_st_t12_live_parity(
      "t12-live-alias-int-return",
      al_cat("(type MyNum i64)\n", "(def gn () -> MyNum 7)\n", "(def f () (let ((y (gn))) (- (+ y 1) (+ y 1))))\n", "(def xa-cli-main () !io (print (f)) 0)\n"),
      [&]() -> AlVal {
        const auto r = xao_parse_law_forms(
          sexp(
            sexp(
              al_sym("law"),
              al_sym("t12-sub-self"),
              sexp(al_sym("x")),
              sexp(
                al_sym("-"),
                sexp(al_sym("+"), al_sym("x"), int64_t{1}),
                sexp(al_sym("+"), al_sym("x"), int64_t{1})
              ),
              int64_t{0}
            )
          )
        );
        if (al_is_null(al_head(r))) {
          return laws;
        } else {
          return xao_append_fast(laws, al_tail(r));
        }
      }(),
      tmp_dir
    ),
    xao_st_t12_live_parity(
      "t12-live-generic-alias-param",
      al_cat("(type (Id a) a)\n", "(def f ((x (Id i64))) (- (+ x 1) (+ x 1)))\n", "(def xa-cli-main () !io (print (f 7)) 0)\n"),
      [&]() -> AlVal {
        const auto r = xao_parse_law_forms(
          sexp(
            sexp(
              al_sym("law"),
              al_sym("t12-sub-self"),
              sexp(al_sym("x")),
              sexp(
                al_sym("-"),
                sexp(al_sym("+"), al_sym("x"), int64_t{1}),
                sexp(al_sym("+"), al_sym("x"), int64_t{1})
              ),
              int64_t{0}
            )
          )
        );
        if (al_is_null(al_head(r))) {
          return laws;
        } else {
          return xao_append_fast(laws, al_tail(r));
        }
      }(),
      tmp_dir
    )
  ));
}

/// Wave-T14 match-binder taint part 1: direct int/num/i64 ADT & struct fields, aliases, refinements, and generic ADTs.
// local
// effects: !io
[[nodiscard]] bool xao_st_test_t14_match_basic(auto claws) {
  return al_truthy(xao_all_pass(
    xao_st_t12_prog_laws(
      "t14-match-int-num-i64-fields",
      al_cat("(data Box (Wrap (val int))) (data NBox (NWrap (val num))) (data IBox (IWrap (val i64)))\n", "(struct S (a int) (b i64) (c num))\n", "(def f1 ((b Box)) (match b ((Wrap v) (fx* v 8))))\n", "(def f2 ((b NBox)) (match b ((NWrap v) (fx* v 8))))\n", "(def f3 ((b IBox)) (match b ((IWrap v) (fx* v 8))))\n", "(def f4 ((s S)) (match s ((S x y z) (list (fx* x 8) (fx* y 8) (fx* z 8)))))\n"),
      al_cat("(data box (wrap (val int)))\n\n(data nbox (nwrap (val num)))\n\n(data ibox (iwrap (val i64)))\n\n", "(struct s (a int) (b i64) (c num))\n\n", "(def f1 ((b box)) (match b ((wrap v) (fx* v 8))))\n\n", "(def f2 ((b nbox)) (match b ((nwrap v) (fx* v 8))))\n\n", "(def f3 ((b ibox)) (match b ((iwrap v) (fxshl v 3))))\n\n", "(def f4 ((s s)) (match s ((s x y z) (list (fx* x 8) (fxshl y 3) (fx* z 8)))))\n"),
      claws
    ),
    xao_st_t12_prog_laws(
      "t14-match-alias-refined-fields",
      al_cat("(type MyInt int) (type PosInt (int p (>= p 0))) (type (Id a) a) (type PosI64 (i64 p (>= p 0)))\n", "(data ABox (A1 (v MyInt)) (A2 (v PosInt)) (A3 (v (Id num))) (A4 (v PosI64)))\n", "(def f ((b ABox)) (match b ((A1 v) (fx* v 8)) ((A2 v) (fx* v 8)) ((A3 v) (fx* v 8)) ((A4 v) (fx* v 8))))\n"),
      al_cat("(type myint int)\n\n(type posint (int p (>= p 0)))\n\n(type (id a) a)\n\n(type posi64 (i64 p (>= p 0)))\n\n", "(data abox (a1 (v myint)) (a2 (v posint)) (a3 (v (id num))) (a4 (v posi64)))\n\n", "(def f ((b abox)) (match b ((a1 v) (fx* v 8)) ((a2 v) (fx* v 8)) ((a3 v) (fx* v 8)) ((a4 v) (fxshl v 3))))\n"),
      claws
    ),
    xao_st_t12_prog_laws(
      "t14-match-generic-adt-and-unknown",
      al_cat("(data (GBox a) (GWrap (val a))) (data UBox (UWrap val))\n", "(data (Tagged a) (Tag (id i64) (val a)))\n", "(type GBoxInt (GBox int)) (type GBoxI64 (GBox i64))\n", "(def f1 ((b (GBox int))) (match b ((GWrap v) (fx* v 8))))\n", "(def f2 ((b (GBox num))) (match b ((GWrap v) (fx* v 8))))\n", "(def f3 ((b (GBox any))) (match b ((GWrap v) (fx* v 8))))\n", "(def (f4 a) ((b (GBox a))) (match b ((GWrap v) (fx* v 8))))\n", "(def f5 (b) (match b ((GWrap v) (fx* v 8))))\n", "(def f6 ((b (GBox i64))) (match b ((GWrap v) (fx* v 8))))\n", "(def f7 ((b GBoxInt)) (match b ((GWrap v) (fx* v 8))))\n", "(def f8 ((b GBoxI64)) (match b ((GWrap v) (fx* v 8))))\n", "(def f9 ((b UBox)) (match b ((UWrap v) (fx* v 8))))\n", "(def f10 ((t (Tagged i64))) (match t ((Tag id v) (list (fx* id 8) (fx* v 8)))))\n"),
      al_cat("(data (gbox a) (gwrap (val a)))\n\n(data ubox (uwrap val))\n\n", "(data (tagged a) (tag (id i64) (val a)))\n\n", "(type gboxint (gbox int))\n\n(type gboxi64 (gbox i64))\n\n", "(def f1 ((b (gbox int))) (match b ((gwrap v) (fx* v 8))))\n\n", "(def f2 ((b (gbox num))) (match b ((gwrap v) (fx* v 8))))\n\n", "(def f3 ((b (gbox any))) (match b ((gwrap v) (fx* v 8))))\n\n", "(def (f4 a) ((b (gbox a))) (match b ((gwrap v) (fx* v 8))))\n\n", "(def f5 (b) (match b ((gwrap v) (fx* v 8))))\n\n", "(def f6 ((b (gbox i64))) (match b ((gwrap v) (fx* v 8))))\n\n", "(def f7 ((b gboxint)) (match b ((gwrap v) (fx* v 8))))\n\n", "(def f8 ((b gboxi64)) (match b ((gwrap v) (fx* v 8))))\n\n", "(def f9 ((b ubox)) (match b ((uwrap v) (fx* v 8))))\n\n", "(def f10 ((t (tagged i64))) (match t ((tag id v) (list (fxshl id 3) (fx* v 8)))))\n"),
      claws
    )
  ));
}

/// Wave-T14 match-binder taint part 2: nested patterns, wildcards, or-patterns, module-qualified variants,
/// shadowing/non-leakage, escape through match return values, and review triggers (alias shadowing tparam,
/// unchecked generic type arguments and list/vec elements, and recv-match top-level binders).
// local
// effects: !io
[[nodiscard]] bool xao_st_test_t14_match_advanced(auto claws) {
  return al_truthy(xao_all_pass(
    xao_st_t12_prog_laws(
      "t14-match-nested-or-wildcard",
      al_cat("(data (GBox a) (GWrap (val a))) (data IBox (IWrap (val i64))) (data Pair2 (MkP (a int) (b i64)))\n", "(data Mix (MInt (x int)) (MI64 (y i64)) (MI64B (z i64)))\n", "(def n1 ((bb (GBox (GBox int)))) (match bb ((GWrap (GWrap v)) (fx* v 8))))\n", "(def n2 ((bb (GBox IBox))) (match bb ((GWrap (IWrap v)) (fx* v 8))))\n", "(def n3 ((xs (list int)) (ys (list i64))) (list (match xs ((cons h _) (fx* h 8)) (_ 0)) (match ys ((cons h _) (fx* h 8)) (_ 0))))\n", "(def n4 ((p Pair2)) (match p ((MkP _ y) (fx* y 8))))\n", "(def o1 ((m Mix)) (match m ((or (MInt v) (MI64 v)) (fx* v 8)) (_ 0)))\n", "(def o2 ((m Mix)) (match m ((or (MI64 v) (MInt v)) (fx* v 8)) (_ 0)))\n", "(def o3 ((m Mix)) (match m ((or (MI64 v) (MI64B v)) (fx* v 8)) (_ 0)))\n"),
      al_cat("(data (gbox a) (gwrap (val a)))\n\n(data ibox (iwrap (val i64)))\n\n(data pair2 (mkp (a int) (b i64)))\n\n", "(data mix (mint (x int)) (mi64 (y i64)) (mi64b (z i64)))\n\n", "(def n1 ((bb (gbox (gbox int)))) (match bb ((gwrap (gwrap v)) (fx* v 8))))\n\n", "(def n2 ((bb (gbox ibox))) (match bb ((gwrap (iwrap v)) (fxshl v 3))))\n\n", "(def n3 ((xs (list int)) (ys (list i64))) (list (match xs ((cons h _) (fx* h 8)) (_ 0)) (match ys ((cons h _) (fx* h 8)) (_ 0))))\n\n", "(def n4 ((p pair2)) (match p ((mkp _ y) (fxshl y 3))))\n\n", "(def o1 ((m mix)) (match m ((or (mint v) (mi64 v)) (fx* v 8)) (_ 0)))\n\n", "(def o2 ((m mix)) (match m ((or (mi64 v) (mint v)) (fx* v 8)) (_ 0)))\n\n", "(def o3 ((m mix)) (match m ((or (mi64 v) (mi64b v)) (fxshl v 3)) (_ 0)))\n"),
      claws
    ),
    xao_st_t12_prog_laws(
      "t14-match-module-qualified",
      al_cat("(module m (export Box Wrap IBox IWrap GBox GWrap) (type PrivInt int)\n", "  (data Box (Wrap (val PrivInt))) (data IBox (IWrap (val i64))) (data (GBox a) (GWrap (val a)))\n", "  (def inside ((b Box)) (match b ((Wrap v) (fx* v 8)))))\n", "(import m :as mm)\n", "(def q1 ((b m/Box)) (match b ((m/Wrap v) (fx* v 8))))\n", "(def q2 ((b mm/Box)) (match b ((mm/Wrap v) (fx* v 8))))\n", "(def q3 ((b m/IBox)) (match b ((m/IWrap v) (fx* v 8))))\n", "(def q4 ((b (m/GBox int))) (match b ((mm/GWrap v) (fx* v 8))))\n", "(def q5 ((b (m/GBox i64))) (match b ((mm/GWrap v) (fx* v 8))))\n"),
      al_cat("(module m (export box wrap ibox iwrap gbox gwrap) (type privint int) ", "(data box (wrap (val privint))) (data ibox (iwrap (val i64))) (data (gbox a) (gwrap (val a))) ", "(def inside ((b box)) (match b ((wrap v) (fx* v 8)))))\n\n", "(import m :as mm)\n\n", "(def q1 ((b m/box)) (match b ((m/wrap v) (fx* v 8))))\n\n", "(def q2 ((b mm/box)) (match b ((mm/wrap v) (fx* v 8))))\n\n", "(def q3 ((b m/ibox)) (match b ((m/iwrap v) (fxshl v 3))))\n\n", "(def q4 ((b (m/gbox int))) (match b ((mm/gwrap v) (fx* v 8))))\n\n", "(def q5 ((b (m/gbox i64))) (match b ((mm/gwrap v) (fx* v 8))))\n"),
      claws
    ),
    xao_st_t12_prog_laws(
      "t14-match-review-tparam-shadow-and-unchecked",
      al_cat("(type a i64)\n", "(type MyI i64)\n", "(data Mono (MkMono (x MyI)))\n", "(data (GBox a) (GWrap (val a)))\n", "(def o7 ((b (GBox int))) -> int (match (if (null b) b b) ((GWrap v) (fx* v 8))))\n", "(def o10 ((b any)) (match b ((GWrap v) (fx* v 8)) (_ 0)))\n", "(def o11 (b) (match b ((GWrap v) (fx* v 8)) (_ 0)))\n", "(def o16 ((b (GBox i64))) (match b ((GWrap v) (fx* v 8))))\n", "(def o19 ((xs (list i64))) (match xs ((cons h _) (fx* h 8)) (_ 0)))\n", "(def (f MyI) ((m Mono) (b (GBox MyI))) (list (match m ((MkMono x) (fx* x 8))) (match b ((GWrap v) (fx* v 8)))))\n", "(def rv () !actors (recv-match (m (fx* m 8))))\n"),
      al_cat("(type a i64)\n\n(type myi i64)\n\n(data mono (mkmono (x myi)))\n\n(data (gbox a) (gwrap (val a)))\n\n", "(def o7 ((b (gbox int))) -> int (match b ((gwrap v) (fx* v 8))))\n\n", "(def o10 ((b any)) (match b ((gwrap v) (fx* v 8)) (_ 0)))\n\n", "(def o11 (b) (match b ((gwrap v) (fx* v 8)) (_ 0)))\n\n", "(def o16 ((b (gbox i64))) (match b ((gwrap v) (fx* v 8))))\n\n", "(def o19 ((xs (list i64))) (match xs ((cons h _) (fx* h 8)) (_ 0)))\n\n", "(def (f myi) ((m mono) (b (gbox myi))) (list (match m ((mkmono x) (fxshl x 3))) (match b ((gwrap v) (fx* v 8)))))\n\n", "(def rv nil !actors (recv-match (m (fx* m 8))))\n"),
      claws
    ),
    xao_st_t12_prog_laws(
      "t14-match-shadowing-and-escape",
      al_cat("(data Box (Wrap (val int)) (Plain (n i64)))\n", "(def s1 ((b Box) (v i64)) (list (match b ((Wrap v) (list (let ((v 5)) (fx* v 8)) (fx* v 8))) ((Plain _) (fx* v 8))) (fx* v 8)))\n", "(def s2 ((b Box)) (fx* (match b ((Wrap v) v) ((Plain n) n)) 8))\n", "(def s3 ((b Box)) (let ((x (match b ((Wrap v) v) ((Plain n) n)))) (fx* x 8)))\n", "(def s4 ((b Box)) (match b ((Wrap v) :when (> (fx* v 8) 0) 1) (_ 0)))\n"),
      al_cat("(data box (wrap (val int)) (plain (n i64)))\n\n", "(def s1 ((b box) (v i64)) (list (match b ((wrap v) (list (let ((v 5)) (fxshl v 3)) (fx* v 8))) ((plain _) (fxshl v 3))) (fxshl v 3)))\n\n", "(def s2 ((b box)) (fx* (match b ((wrap v) v) ((plain n) n)) 8))\n\n", "(def s3 ((b box)) (let ((x (match b ((wrap v) v) ((plain n) n)))) (fx* x 8)))\n\n", "(def s4 ((b box)) (match b ((wrap v) :when (> (fx* v 8) 0) 1) (_ 0)))\n"),
      claws
    )
  ));
}

/// Wave-T14 live BigInt parity tests: verify original and custom-law-optimized binaries produce identical results
/// across monomorphic int, generic (Box int)/(Box i64) with alias shadowing and untyped construction, and list cons.
// local
// effects: (!io !fs !exec !try)
[[nodiscard]] bool xao_st_test_t14_match_live(auto laws, auto tmp_dir) {
  const auto blaws = [&]() -> AlVal {
    const auto r = xao_parse_law_forms(
      sexp(
        sexp(
          al_sym("law"),
          al_sym("t14-big"),
          sexp(al_sym("x")),
          sexp(al_sym("*"), al_sym("x"), int64_t{8}),
          sexp(al_sym("fxshl"), al_sym("x"), int64_t{3})
        )
      )
    );
    if (al_is_null(al_head(r))) {
      return laws;
    } else {
      return xao_append_fast(laws, al_tail(r));
    }
  }();
  return al_truthy(xao_all_pass(
    xao_st_t12_live_parity(
      "t14-live-match-bigint-parity",
      al_cat("(data MBox (MWrap (val int)))\n", "(data (GBox a) (GWrap (val a)))\n", "(def f1 ((b MBox)) -> int (match b ((MWrap v) (* v 8))))\n", "(def f2 ((b (GBox int))) -> int (match b ((GWrap v) (* v 8))))\n", "(def f3 ((bb (GBox (GBox int)))) -> int (match bb ((GWrap (GWrap v)) (* v 8))))\n", "(def xa-cli-main () !io\n", "  (let ((big 1000000000000000000000))\n", "    (print (f1 (MWrap big)))\n", "    (print (f2 (GWrap big)))\n", "    (print (f3 (GWrap (GWrap big))))\n", "    0))\n"),
      blaws,
      tmp_dir
    ),
    xao_st_t12_live_parity(
      "t14-live-review-triggers-parity",
      al_cat("(type a i64)\n", "(data (GBox a) (GWrap (val a)))\n", "(data IBox (IWrap (val i64)))\n", "(def o7 ((b (GBox int))) -> int (match (if (null b) b b) ((GWrap v) (* v 8))))\n", "(def o10 ((b any)) (match b ((GWrap v) (* v 8)) (_ 0)))\n", "(def o11 (b) (match b ((GWrap v) (* v 8)) (_ 0)))\n", "(def o16 ((b (GBox i64))) (match b ((GWrap v) (* v 8))))\n", "(def o18 ((b IBox)) (match b ((IWrap v) (* v 8))))\n", "(def o19 ((xs (list i64))) (match xs ((cons h _) (* h 8)) (_ 0)))\n", "(def wrap (x) (GWrap x))\n", "(def mkl (x) (list x))\n", "(def xa-cli-main () !io\n", "  (let ((big 1000000000000000000000))\n", "    (print (o7 (GWrap big)))\n", "    (print (o10 (GWrap big)))\n", "    (print (o11 (GWrap big)))\n", "    (print (o16 (wrap big)))\n", "    (print (o18 (IWrap 5)))\n", "    (print (o19 (mkl big)))\n", "    0))\n"),
      blaws,
      tmp_dir
    ),
    xao_st_t12_live_parity(
      "t14-live-raw-struct-and-generic-accessor-parity",
      al_cat("(struct S (x i64))\n", "(data (GBox a) (GWrap (val a)))\n", "(data OuterG (OGWrap (inner (GBox int))))\n", "(def f ((s S)) (match s ((S x) (* x 8))))\n", "(def g ((s S)) (* (S-x s) 8))\n", "(def param-gbox ((b (GBox int))) (* (GWrap-val b) 8))\n", "(def match-gacc ((o OuterG)) (match o ((OGWrap b) (* (GWrap-val b) 8))))\n", "(def xa-cli-main () !io\n", "  (let ((s (make-S 2000000000000000000)) (big 1000000000000000000000))\n", "    (print (f s))\n", "    (print (g s))\n", "    (print (param-gbox (GWrap big)))\n", "    (print (match-gacc (OGWrap (GWrap big))))\n", "    0))\n"),
      blaws,
      tmp_dir
    )
  ));
}

/// Wave-T12 acceptance and preservation gate: alien-opt must never corrupt the three new surface forms while it
/// keeps optimizing the rest of the same program.
// effects: (!io !fs !exec !try)
[[nodiscard]] bool xao_st_test_t12(auto laws, auto tmp_dir) {
  const auto claws = xao_st_t12_custom_laws(laws);
  return al_truthy(xao_all_pass(
    xao_st_test_t12_symbol_types(laws),
    xao_st_test_t12_length_vars(laws),
    xao_st_test_t12_refinements(laws),
    xao_st_test_t12_review(laws),
    xao_st_test_t12_review_b(laws, tmp_dir),
    xao_st_test_t14_match_basic(claws),
    xao_st_test_t14_match_advanced(claws),
    xao_st_test_t14_match_live(laws, tmp_dir)
  ));
}


// [Alien pure view (cpp) | 10 fns, 0 structs | 0 effectful]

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
template <typename C1, typename C2> inline auto al_append(C1 a, const C2& b) {
  if constexpr (requires { a.insert(a.end(), b.begin(), b.end()); }) a.insert(a.end(), b.begin(), b.end());
  else { (void)b; }
  return a;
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

[[nodiscard]] AlVal xa_air_opt_lv_u8_sdot_body(auto vb_nm, auto vh_nm, auto hvars, auto evars, auto xv, auto ta, auto tb, auto iv, auto fx, auto taken);
[[nodiscard]] AlVal xa_air_opt_lv_u8_sdot_exit(auto ve_nm, auto lp, auto spec, auto fx, auto taken);

/// Matches an `i8` load index as unit-stride `(cons 'zero nil)` or offset `(cons 'tag off)` / `(cons 'raw off)`.
[[nodiscard]] AlVal xa_air_opt_lv_u8_idx_off(auto idx, auto lp, auto iv, auto fx) {
  const auto pn = al_at_c<1>(iv);
  const auto pval = al_at_c<2>(iv);
  const auto op = xa_air_opt_loop_def_op(idx, fx);
  const auto args = xa_air_opt_loop_def_args(idx, fx);
  if (al_truthy(xa_air_opt_loop_u_p(idx, pn, pval, fx))) {
    return al_cons(al_sym("zero"), nullptr);
  } else if (al_truthy(pval) &&
    al_equal(op, "l.sar") &&
    (xa_list_len(args) == int64_t{2}) &&
    al_equal(xa_air_opt_loop_imm(al_nth(int64_t{1}, args)), int64_t{3}) &&
    al_equal(xa_air_opt_loop_def_op(al_nth(int64_t{0}, args), fx), "l.add")) {
    const auto aa = xa_air_opt_loop_def_args(al_nth(int64_t{0}, args), fx);
    if (al_truthy(xa_air_opt_loop_x_p(al_nth(int64_t{0}, aa), pn, true, fx)) &&
      al_truthy(xa_air_opt_loop_inv_i64_p(al_nth(int64_t{1}, aa), lp, fx))) {
      return al_cons(al_sym("tag"), al_nth(int64_t{1}, aa));
    } else if (al_truthy(xa_air_opt_loop_x_p(al_nth(int64_t{1}, aa), pn, true, fx)) &&
      al_truthy(xa_air_opt_loop_inv_i64_p(al_nth(int64_t{0}, aa), lp, fx))) {
      return al_cons(al_sym("tag"), al_nth(int64_t{0}, aa));
    } else {
      return nullptr;
    }
  } else if (al_equal(op, "l.add") && (xa_list_len(args) == int64_t{2})) {
    if (al_truthy(xa_air_opt_loop_u_p(al_nth(int64_t{0}, args), pn, pval, fx)) &&
      al_truthy(xa_air_opt_loop_inv_i64_p(al_nth(int64_t{1}, args), lp, fx))) {
      return al_cons(al_sym("raw"), al_nth(int64_t{1}, args));
    } else if (al_truthy(xa_air_opt_loop_u_p(al_nth(int64_t{1}, args), pn, pval, fx)) &&
      al_truthy(xa_air_opt_loop_inv_i64_p(al_nth(int64_t{0}, args), lp, fx))) {
      return al_cons(al_sym("raw"), al_nth(int64_t{0}, args));
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Matches `(l.loadx (type i8) base idx 1 11)` from invariant `u8-vec` with unit-stride or offset index.
[[nodiscard]] AlVal xa_air_opt_lv_u8_loadx_off(auto a, auto lp, auto iv, auto fx) {
  const auto ins = al_if(al_truthy(xa_air_opt_licm_var_p(a)), [&]() { return xa_air_opt_loop_def(al_nth(int64_t{1}, a), fx); }, [&]() { return nullptr; });
  const auto args = al_if(((!al_is_null(ins)) && al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(ins)), "l.loadx")), [&]() { return xa_air_inst_args(ins); }, [&]() { return nullptr; });
  const auto io = [&]() -> AlVal {
    if ((xa_list_len(args) == int64_t{5}) &&
      al_is_pair(al_nth(int64_t{0}, args)) &&
      al_eq(al_head(al_nth(int64_t{0}, args)), al_sym("imm-type")) &&
      al_equal(al_str(al_nth(int64_t{1}, al_nth(int64_t{0}, args))), "i8") &&
      al_equal(xa_air_opt_loop_imm(al_nth(int64_t{3}, args)), int64_t{1}) &&
      al_equal(xa_air_opt_loop_imm(al_nth(int64_t{4}, args)), int64_t{11}) &&
      al_truthy(xa_air_opt_licm_var_p(al_nth(int64_t{1}, args))) &&
      al_truthy(xa_air_opt_loop_kind_p(
        xa_air_opt_licm_facts_of(al_nth(int64_t{1}, al_nth(int64_t{1}, args)), al_at_c<2>(fx)),
        "u8-vec"
      )) &&
      al_truthy(xa_air_opt_loop_inv_p(al_nth(int64_t{1}, args), lp, fx))) {
      return xa_air_opt_lv_u8_idx_off(al_nth(int64_t{2}, args), lp, iv, fx);
    } else {
      return nullptr;
    }
  }();
  if (al_is_null(io)) {
    return nullptr;
  } else {
    return al_cons(al_nth(int64_t{1}, args), io);
  }
}

/// Matches `(l.zext i64 ld)` (untagged) or `(l.shl (l.zext i64 ld) 3)` (tagged) over `u8-vec`: `(base . off)` or nil.
[[nodiscard]] AlVal xa_air_opt_lv_u8_zext_off(auto a, auto tag_p, auto lp, auto iv, auto fx) {
  const auto op = xa_air_opt_loop_def_op(a, fx);
  const auto args = xa_air_opt_loop_def_args(a, fx);
  const auto z = [&]() -> AlVal {
    if (!al_truthy(tag_p)) {
      return a;
    } else if (al_equal(op, "l.shl") &&
      (xa_list_len(args) == int64_t{2}) &&
      al_equal(xa_air_opt_loop_imm(al_nth(int64_t{1}, args)), int64_t{3})) {
      return al_nth(int64_t{0}, args);
    } else {
      return nullptr;
    }
  }();
  const auto za = al_if(((!al_is_null(z)) && al_equal(xa_air_opt_loop_def_op(z, fx), "l.zext")), [&]() { return xa_air_opt_loop_def_args(z, fx); }, [&]() { return nullptr; });
  if (al_is_pair(za) && (xa_list_len(za) == int64_t{2})) {
    return xa_air_opt_lv_u8_loadx_off(al_nth(int64_t{1}, za), lp, iv, fx);
  } else {
    return nullptr;
  }
}

/// Matches a signed byte `s8` or masked u7 (`b & m`, `0 <= m <= 127`) `u8-vec` operand: `(list kind base off mask)`.
[[nodiscard]] AlVal xa_air_opt_lv_s8_term(auto a, auto tag_p, auto lp, auto iv, auto fx) {
  const auto op = xa_air_opt_loop_def_op(a, fx);
  const auto args = xa_air_opt_loop_def_args(a, fx);
  const auto bias = (al_truthy(tag_p) ? int64_t{1024} : int64_t{128});
  const auto a0 = al_if(al_is_pair(args), [&]() { return al_nth(int64_t{0}, args); }, [&]() { return nullptr; });
  const auto a1 = al_if((xa_list_len(args) >= int64_t{2}), [&]() { return al_nth(int64_t{1}, args); }, [&]() { return nullptr; });
  const auto k1 = al_if(al_is_null(a1), [&]() { return nullptr; }, [&]() { return xa_air_opt_loop_imm(a1); });
  if ((!al_truthy(tag_p)) && al_equal(op, "l.sar") && al_equal(k1, int64_t{3})) {
    return xa_air_opt_lv_s8_term(a0, true, lp, iv, fx);
  } else if (al_truthy(tag_p) && al_equal(op, "l.shl") && al_equal(k1, int64_t{3})) {
    return xa_air_opt_lv_s8_term(a0, nullptr, lp, iv, fx);
  } else if (al_equal(op, "l.sub") &&
    al_equal(k1, bias) &&
    al_equal(xa_air_opt_loop_def_op(a0, fx), "l.xor")) {
    const auto xa = xa_air_opt_loop_def_args(a0, fx);
    const auto y = [&]() -> AlVal {
      if (al_equal(xa_air_opt_loop_imm(al_nth(int64_t{1}, xa)), bias)) {
        return al_nth(int64_t{0}, xa);
      } else if (al_equal(xa_air_opt_loop_imm(al_nth(int64_t{0}, xa)), bias)) {
        return al_nth(int64_t{1}, xa);
      } else {
        return nullptr;
      }
    }();
    const auto ld = al_if(al_is_null(y), [&]() { return nullptr; }, [&]() { return xa_air_opt_lv_u8_zext_off(y, tag_p, lp, iv, fx); });
    if (al_is_null(ld)) {
      return nullptr;
    } else {
      return al_list(al_sym("s8"), al_head(ld), al_tail(ld), nullptr);
    }
  } else if ((!al_truthy(tag_p)) && al_equal(op, "l.sext") && (xa_list_len(args) == int64_t{2})) {
    const auto ld = xa_air_opt_lv_u8_loadx_off(a1, lp, iv, fx);
    if (al_is_null(ld)) {
      return nullptr;
    } else {
      return al_list(al_sym("s8"), al_head(ld), al_tail(ld), nullptr);
    }
  } else if ((!al_truthy(tag_p)) &&
    al_equal(op, "l.sar") &&
    al_equal(k1, int64_t{56}) &&
    al_equal(xa_air_opt_loop_def_op(a0, fx), "l.shl") &&
    al_equal(xa_air_opt_loop_imm(al_nth(int64_t{1}, xa_air_opt_loop_def_args(a0, fx))), int64_t{56})) {
    const auto ld = xa_air_opt_lv_u8_zext_off(
      al_nth(int64_t{0}, xa_air_opt_loop_def_args(a0, fx)),
      nullptr,
      lp,
      iv,
      fx
    );
    if (al_is_null(ld)) {
      return nullptr;
    } else {
      return al_list(al_sym("s8"), al_head(ld), al_tail(ld), nullptr);
    }
  } else if (al_equal(op, "l.and") && (xa_list_len(args) == int64_t{2})) {
    const auto k = al_if(al_is_int(k1), [&]() { return k1; }, [&]() { return xa_air_opt_loop_imm(a0); });
    const auto y = al_if(al_is_int(k1), [&]() { return a0; }, [&]() { return a1; });
    const auto m = [&]() -> AlVal {
      if (!al_is_int(k)) {
        return int64_t{-1};
      } else if (al_truthy(tag_p)) {
        if ((k & int64_t{7}) == int64_t{0}) {
          return al_shr(k, int64_t{3});
        } else {
          return int64_t{-1};
        }
      } else {
        return k;
      }
    }();
    const auto ld = al_if(((m >= int64_t{0}) && (m <= int64_t{127})), [&]() { return xa_air_opt_lv_u8_zext_off(y, tag_p, lp, iv, fx); }, [&]() { return nullptr; });
    if (al_is_null(ld)) {
      return nullptr;
    } else {
      return al_list(al_sym("mask"), al_head(ld), al_tail(ld), m);
    }
  } else {
    return nullptr;
  }
}

/// Matches `l.mul` operands `ma` of a Family-4 dot loop as signed-byte / masked-u7 `v.sdot` terms.
[[nodiscard]] AlVal xa_air_opt_lv_match_u8_mul(auto ma, auto k, auto aval, auto lp, auto iv, auto fx) {
  const auto s0 = xa_air_opt_lv_s8_term(al_nth(int64_t{0}, ma), nullptr, lp, iv, fx);
  const auto s1 = al_if(al_is_null(s0), [&]() { return nullptr; }, [&]() { return xa_air_opt_lv_s8_term(al_nth(int64_t{1}, ma), aval, lp, iv, fx); });
  const auto t0 = al_if((al_truthy(aval) && (al_is_null(s0) || al_is_null(s1))), [&]() { return xa_air_opt_lv_s8_term(al_nth(int64_t{0}, ma), true, lp, iv, fx); }, [&]() { return nullptr; });
  const auto t1 = al_if(al_is_null(t0), [&]() { return nullptr; }, [&]() { return xa_air_opt_lv_s8_term(al_nth(int64_t{1}, ma), nullptr, lp, iv, fx); });
  if ((!al_is_null(s0)) && (!al_is_null(s1))) {
    return std::vector<AlVal>{al_sym("u8sdot"), s0, s1, k, aval};
  } else if ((!al_is_null(t0)) && (!al_is_null(t1))) {
    return std::vector<AlVal>{al_sym("u8sdot"), t0, t1, k, aval};
  } else {
    return nullptr;
  }
}

/// Emits overflow-free sum `(mo + hi)` and `(mo + lo)` bounds checks for an offset-indexed `u8-vec` term.
[[nodiscard]] AlVal xa_air_opt_lv_u8_chk_off(auto mb, auto os, auto pr, auto b0, auto lm1, auto iv, auto lp, auto fx, auto am, auto ms) {
  const auto mo = xa_air_opt_loop_mat(al_tail(os), lp, fx, am, ms, int64_t{0});
  if (al_is_null(mo)) {
    return nullptr;
  } else {
    const auto tag_p = al_eq(al_head(os), al_sym("tag"));
    const auto u0 = [&]() -> AlVal {
      if ((!al_truthy(tag_p)) && al_truthy(al_at_c<2>(iv))) {
        return xa_air_opt_loop_emit(
          al_tail(mo),
          "lv_u0",
          "i64",
          "l.sar",
          al_list(b0, sexp(al_sym("imm-i"), int64_t{3})),
          fx
        );
      } else {
        return al_cons(b0, al_tail(mo));
      }
    }();
    const auto lo_r = xa_air_opt_loop_emit2(
      al_tail(u0),
      "lv_ol",
      "i64",
      "lv_ov0",
      "b1",
      "l.add.ovf",
      al_list(al_head(mo), al_head(u0)),
      fx
    );
    const auto hi_r = xa_air_opt_loop_emit2(
      al_nth(int64_t{2}, lo_r),
      "lv_oh",
      "i64",
      "lv_ov1",
      "b1",
      "l.add.ovf",
      al_list(
        al_head(mo),
        al_if(al_truthy(tag_p), [&]() { return lm1; }, [&]() { return al_at_c<3>(pr); })
      ),
      fx
    );
    const auto z0 = xa_air_opt_loop_emit(
      al_nth(int64_t{2}, hi_r),
      "lv_z0",
      "i64",
      "l.zext",
      al_list(sexp(al_sym("imm-type"), "i64"), al_nth(int64_t{1}, lo_r)),
      fx
    );
    const auto z1 = xa_air_opt_loop_emit(
      al_tail(z0),
      "lv_z1",
      "i64",
      "l.zext",
      al_list(sexp(al_sym("imm-type"), "i64"), al_nth(int64_t{1}, hi_r)),
      fx
    );
    const auto zo = xa_air_opt_loop_emit(
      al_tail(z1),
      "lv_zo",
      "i64",
      "l.or",
      al_list(al_head(z0), al_head(z1)),
      fx
    );
    const auto c_ov = xa_air_opt_loop_emit(
      al_tail(zo),
      "lv_no",
      "b1",
      "l.eq",
      al_list(al_head(zo), sexp(al_sym("imm-i"), int64_t{0})),
      fx
    );
    const auto ilo = [&]() -> AlVal {
      if (al_truthy(tag_p)) {
        return xa_air_opt_loop_emit(
          al_tail(c_ov),
          "lv_il",
          "i64",
          "l.sar",
          al_list(al_nth(int64_t{0}, lo_r), sexp(al_sym("imm-i"), int64_t{3})),
          fx
        );
      } else {
        return al_cons(al_nth(int64_t{0}, lo_r), al_tail(c_ov));
      }
    }();
    const auto ihi = [&]() -> AlVal {
      if (al_truthy(tag_p)) {
        return xa_air_opt_loop_emit(
          al_tail(ilo),
          "lv_ih",
          "i64",
          "l.sar",
          al_list(al_nth(int64_t{0}, hi_r), sexp(al_sym("imm-i"), int64_t{3})),
          fx
        );
      } else {
        return al_cons(al_nth(int64_t{0}, hi_r), al_tail(ilo));
      }
    }();
    const auto c_ge = xa_air_opt_loop_emit(
      al_tail(ihi),
      "lv_ge",
      "b1",
      "l.ge",
      al_list(al_head(ilo), sexp(al_sym("imm-i"), int64_t{0})),
      fx
    );
    const auto c_lt = xa_air_opt_lv_chk_len(mb, int64_t{3}, al_head(ihi), al_tail(c_ge), fx);
    const auto ob = [&]() -> AlVal {
      if (al_truthy(tag_p)) {
        return xa_air_opt_loop_emit(
          al_tail(c_lt),
          "lv_ou",
          "i64",
          "l.sar",
          al_list(al_head(mo), sexp(al_sym("imm-i"), int64_t{3})),
          fx
        );
      } else {
        return al_cons(al_head(mo), al_tail(c_lt));
      }
    }();
    const auto boff = xa_air_opt_loop_emit(
      al_tail(ob),
      "lv_bo",
      "i64",
      "l.add",
      al_list(al_head(ob), sexp(al_sym("imm-i"), int64_t{11})),
      fx
    );
    const auto cs0 = al_list(al_head(c_ov), al_head(c_ge), al_head(c_lt));
    if (al_truthy(tag_p)) {
      const auto al = xa_air_opt_loop_emit(
        al_tail(boff),
        "lv_oa",
        "i64",
        "l.and",
        al_list(al_head(mo), sexp(al_sym("imm-i"), int64_t{7})),
        fx
      );
      const auto c_al = xa_air_opt_loop_emit(
        al_tail(al),
        "lv_oc",
        "b1",
        "l.eq",
        al_list(al_head(al), sexp(al_sym("imm-i"), int64_t{0})),
        fx
      );
      return al_list(al_head(boff), al_cons(al_head(c_al), cs0), al_tail(c_al));
    } else {
      return al_list(al_head(boff), cs0, al_tail(boff));
    }
  }
}

/// Materializes base, preheader bounds/overflow guards, byte offset and optional mask broadcast for one `v.sdot` term.
[[nodiscard]] AlVal xa_air_opt_lv_u8_chk_term(auto term, auto pr, auto b0, auto lm1, auto iv, auto lp, auto fx, auto am, auto ms) {
  const auto mb = xa_air_opt_loop_mat(al_nth(int64_t{1}, term), lp, fx, am, ms, int64_t{0});
  const auto os = al_nth(int64_t{2}, term);
  const auto vbty = al_list(al_sym("vec"), "i8", int64_t{16});
  const auto prep = [&]() -> AlVal {
    if (al_is_null(mb)) {
      return nullptr;
    } else if (al_eq(al_head(os), al_sym("zero"))) {
      const auto cl = xa_air_opt_lv_chk_len(al_head(mb), int64_t{3}, al_at_c<3>(pr), al_tail(mb), fx);
      return al_list(nullptr, al_list(al_head(cl)), al_tail(cl));
    } else {
      return xa_air_opt_lv_u8_chk_off(al_head(mb), os, pr, b0, lm1, iv, lp, fx, am, al_tail(mb));
    }
  }();
  if (al_is_null(prep)) {
    return nullptr;
  } else if (al_eq(al_head(term), al_sym("mask"))) {
    const auto vm = xa_air_opt_loop_emit(
      al_nth(int64_t{2}, prep),
      "lv_vm",
      vbty,
      "v.broadcast",
      al_list(
        al_list(al_sym("imm-type"), vbty),
        al_list(al_sym("imm-i"), al_nth(int64_t{3}, term))
      ),
      fx
    );
    return al_list(
      al_head(mb),
      al_nth(int64_t{0}, prep),
      al_head(vm),
      al_nth(int64_t{1}, prep),
      al_tail(vm)
    );
  } else {
    return al_list(
      al_head(mb),
      al_nth(int64_t{0}, prep),
      nullptr,
      al_nth(int64_t{1}, prep),
      al_nth(int64_t{2}, prep)
    );
  }
}

/// Checks `b0 >= 0`, `(b0 & 7) == 0`, and `tc <= max_tc`, then builds the 16-wide `v.sdot` loop: `(fn . vhdr)` or nil.
[[nodiscard]] AlVal xa_air_opt_lv_emit_u8_sdot(auto fn, auto fx, auto lp, auto iv, auto spec) {
  const auto dk = xa_air_opt_loop_disp(lp, fx, AlMap{});
  const auto am = al_at_c<2>(dk);
  const auto pr = xa_air_opt_lv_pre_range(lp, iv, fx, dk, int64_t{16});
  const auto b0 = al_if(al_is_null(pr), [&]() { return nullptr; }, [&]() { return xa_air_opt_loop_b0(iv, dk, al_at_c<4>(pr), fx); });
  const auto lm1 = [&]() -> AlVal {
    if (al_is_null(b0)) {
      return nullptr;
    } else {
      return xa_air_opt_loop_emit(
        al_tail(b0),
        "lv_lm",
        "i64",
        "l.sub",
        al_list(al_at_c<2>(pr), sexp(al_sym("imm-i"), int64_t{1})),
        fx
      );
    }
  }();
  const auto tc = [&]() -> AlVal {
    if (al_is_null(lm1)) {
      return nullptr;
    } else {
      return xa_air_opt_loop_emit(
        al_tail(lm1),
        "lv_tc",
        "i64",
        "l.sub",
        al_list(al_at_c<2>(pr), al_head(b0)),
        fx
      );
    }
  }();
  const auto c_tc = [&]() -> AlVal {
    if (al_is_null(tc)) {
      return nullptr;
    } else {
      return xa_air_opt_loop_emit(
        al_tail(tc),
        "lv_cm",
        "b1",
        "l.le",
        al_list(
          al_head(tc),
          al_list(
            al_sym("imm-i"),
            (al_truthy(al_at_c<2>(iv)) ? int64_t{4194176} : int64_t{524272})
          )
        ),
        fx
      );
    }
  }();
  const auto c_al = [&]() -> AlVal {
    if (al_is_null(c_tc)) {
      return nullptr;
    } else if (al_truthy(al_at_c<2>(iv))) {
      const auto ba = xa_air_opt_loop_emit(
        al_tail(c_tc),
        "lv_ba",
        "i64",
        "l.and",
        al_list(al_head(b0), sexp(al_sym("imm-i"), int64_t{7})),
        fx
      );
      return xa_air_opt_loop_emit(
        al_tail(ba),
        "lv_bc",
        "b1",
        "l.eq",
        al_list(al_head(ba), sexp(al_sym("imm-i"), int64_t{0})),
        fx
      );
    } else {
      return al_cons(nullptr, al_tail(c_tc));
    }
  }();
  const auto ta = [&]() -> AlVal {
    if (al_is_null(c_al)) {
      return nullptr;
    } else {
      return xa_air_opt_lv_u8_chk_term(
        al_at_c<1>(spec),
        pr,
        al_head(b0),
        al_head(lm1),
        iv,
        lp,
        fx,
        am,
        al_tail(c_al)
      );
    }
  }();
  const auto tb = [&]() -> AlVal {
    if (al_is_null(ta)) {
      return nullptr;
    } else {
      return xa_air_opt_lv_u8_chk_term(
        al_at_c<2>(spec),
        pr,
        al_head(b0),
        al_head(lm1),
        iv,
        lp,
        fx,
        am,
        al_nth(int64_t{4}, ta)
      );
    }
  }();
  if (al_is_null(tb)) {
    return nullptr;
  } else {
    const auto vty = al_list(al_sym("vec"), "i32", int64_t{4});
    const auto vz = xa_air_opt_loop_emit(
      al_nth(int64_t{4}, tb),
      "lv_vz",
      vty,
      "v.broadcast",
      al_list(al_list(al_sym("imm-type"), vty), sexp(al_sym("imm-i"), int64_t{0})),
      fx
    );
    const auto cs0 = al_append(al_nth(int64_t{3}, ta), al_append(al_nth(int64_t{3}, tb), al_cons(al_head(c_tc), al_at_c<0>(pr))));
    const auto all = xa_air_opt_loop_all(
      al_if(al_is_null(al_head(c_al)), [&]() { return cs0; }, [&]() { return al_cons(al_head(c_al), cs0); }),
      al_tail(vz),
      fx
    );
    const auto tk0 = al_at_c<1>(al_tail(all));
    const auto vb_nm = xa_air_opt_loop_fresh_blk(al_at_c<5>(lp), "_vb", int64_t{0}, al_at_c<1>(fx), tk0);
    const auto ve_nm = xa_air_opt_loop_fresh_blk(
      al_at_c<5>(lp),
      "_ve",
      int64_t{0},
      al_at_c<1>(fx),
      al_put(tk0, vb_nm, true)
    );
    const auto tk1 = al_put(al_put(tk0, vb_nm, true), ve_nm, true);
    const auto va_n = xa_air_opt_licm_fresh("lv_va", "_", int64_t{0}, al_at_c<2>(fx), tk1);
    const auto vh = xa_air_opt_lv_mk_vhdr(
      lp,
      iv,
      fx,
      al_at_c<1>(pr),
      al_list(al_list(va_n, vty)),
      vb_nm,
      ve_nm,
      al_put(tk1, va_n, true)
    );
    const auto vbody = xa_air_opt_lv_u8_sdot_body(
      vb_nm,
      al_nth(int64_t{1}, vh),
      al_nth(int64_t{2}, vh),
      al_nth(int64_t{3}, vh),
      al_nth(int64_t{4}, vh),
      ta,
      tb,
      iv,
      fx,
      al_nth(int64_t{5}, vh)
    );
    const auto dps = xa_air_opt_loop_param_vars(al_at_c<1>(dk), nullptr);
    const auto dterm = xa_air_mk_term(
      "br",
      al_list(
        al_head(all),
        al_list(al_sym("blk-ref"), al_nth(int64_t{1}, vh), al_append(dps, al_list(al_head(vz)))),
        al_list(al_sym("blk-ref"), al_at_c<5>(lp), dps)
      ),
      nullptr,
      nullptr
    );
    return al_cons(xa_air_opt_loop_assemble(
      fn,
      fx,
      lp,
      AlMap{},
      al_list(
        xa_air_opt_loop_disp_blk(dk, al_tail(all), dterm),
        al_nth(int64_t{0}, vh),
        al_head(vbody),
        xa_air_opt_lv_u8_sdot_exit(ve_nm, lp, spec, fx, al_tail(vbody))
      ),
      al_at_c<0>(dk)
    ), al_nth(int64_t{1}, vh));
  }
}

/// Builds the 16-wide `v.sdot` loop body block: returns `(blk . taken)`.
[[nodiscard]] AlVal xa_air_opt_lv_u8_sdot_body(auto vb_nm, auto vh_nm, auto hvars, auto evars, auto xv, auto ta, auto tb, auto iv, auto fx, auto taken) {
  const auto vbty = al_list(al_sym("vec"), "i8", int64_t{16});
  const auto vty = al_list(al_sym("vec"), "i32", int64_t{4});
  const auto ms0 = xa_air_opt_loop_ms(taken);
  const auto u = [&]() -> AlVal {
    if (al_truthy(al_at_c<2>(iv))) {
      return xa_air_opt_loop_emit(
        ms0,
        "lv_vu",
        "i64",
        "l.sar",
        al_list(xv, sexp(al_sym("imm-i"), int64_t{3})),
        fx
      );
    } else {
      return al_cons(xv, ms0);
    }
  }();
  const auto oa = xa_air_opt_loop_emit(
    al_tail(u),
    "lv_oa",
    "i64",
    "l.add",
    al_list(
      al_head(u),
      al_if(al_is_null(al_nth(int64_t{1}, ta)), [&]() { return sexp(al_sym("imm-i"), int64_t{11}); }, [&]() { return al_nth(int64_t{1}, ta); })
    ),
    fx
  );
  const auto ob = [&]() -> AlVal {
    if (al_is_null(al_nth(int64_t{1}, ta)) && al_is_null(al_nth(int64_t{1}, tb))) {
      return oa;
    } else {
      return xa_air_opt_loop_emit(
        al_tail(oa),
        "lv_ob",
        "i64",
        "l.add",
        al_list(
          al_head(u),
          al_if(al_is_null(al_nth(int64_t{1}, tb)), [&]() { return sexp(al_sym("imm-i"), int64_t{11}); }, [&]() { return al_nth(int64_t{1}, tb); })
        ),
        fx
      );
    }
  }();
  const auto la0 = xa_air_opt_loop_emit(
    al_tail(ob),
    "lv_la",
    vbty,
    "v.load",
    al_list(al_list(al_sym("imm-type"), vbty), al_nth(int64_t{0}, ta), al_head(oa)),
    fx
  );
  const auto la = [&]() -> AlVal {
    if (al_is_null(al_nth(int64_t{2}, ta))) {
      return la0;
    } else {
      return xa_air_opt_loop_emit(
        al_tail(la0),
        "lv_ma",
        vbty,
        "v.and",
        al_list(al_head(la0), al_nth(int64_t{2}, ta)),
        fx
      );
    }
  }();
  const auto lb0 = xa_air_opt_loop_emit(
    al_tail(la),
    "lv_lb",
    vbty,
    "v.load",
    al_list(al_list(al_sym("imm-type"), vbty), al_nth(int64_t{0}, tb), al_head(ob)),
    fx
  );
  const auto lb = [&]() -> AlVal {
    if (al_is_null(al_nth(int64_t{2}, tb))) {
      return lb0;
    } else {
      return xa_air_opt_loop_emit(
        al_tail(lb0),
        "lv_mb",
        vbty,
        "v.and",
        al_list(al_head(lb0), al_nth(int64_t{2}, tb)),
        fx
      );
    }
  }();
  const auto va2 = xa_air_opt_loop_emit(
    al_tail(lb),
    "lv_vd",
    vty,
    "v.sdot",
    al_list(al_nth(int64_t{0}, evars), al_head(la), al_head(lb)),
    fx
  );
  const auto in = xa_air_opt_lv_step_iv(xv, iv, int64_t{16}, al_tail(va2), fx);
  const auto blk = xa_air_mk_blk(
    int64_t{-1},
    vb_nm,
    nullptr,
    xa_air_list_to_vec(al_reverse(al_at_c<0>(al_tail(in)))),
    xa_air_opt_loop_jump(
      al_list(
        al_sym("blk-ref"),
        vh_nm,
        al_append(xa_air_opt_lv_set_nth(hvars, al_at_c<0>(iv), al_head(in), int64_t{0}, nullptr), al_list(al_head(va2)))
      )
    ),
    nullptr
  );
  return al_cons(blk, al_at_c<1>(al_tail(in)));
}

/// Builds the `v.sdot` horizontal reduction exit block jumping to the scalar remainder loop.
[[nodiscard]] AlVal xa_air_opt_lv_u8_sdot_exit(auto ve_nm, auto lp, auto spec, auto fx, auto taken) {
  const auto vty = al_list(al_sym("vec"), "i32", int64_t{4});
  const auto hps = xa_air_blk_params(al_vec_ref(al_at_c<0>(fx), al_at_c<0>(lp)));
  const auto r = xa_air_opt_loop_name_vals(hps, fx, AlMap{}, taken);
  const auto eps0 = xa_air_opt_loop_ren_params(hps, al_head(r), nullptr);
  const auto hvs = xa_air_opt_loop_param_vars(eps0, nullptr);
  const auto va_n = xa_air_opt_licm_fresh("lv_ea", "_", int64_t{0}, al_at_c<2>(fx), al_tail(r));
  const auto sm = xa_air_opt_lv_red4_i32(
    al_list(al_sym("var"), va_n),
    "l.add",
    xa_air_opt_loop_ms(al_put(al_tail(r), va_n, true)),
    fx
  );
  const auto aidx = al_at_c<3>(spec);
  const auto comb = xa_air_opt_lv_add_acc(al_head(sm), al_nth(aidx, hvs), al_at_c<4>(spec), al_tail(sm), fx);
  return xa_air_mk_blk(
    int64_t{-1},
    ve_nm,
    al_append(eps0, al_list(al_list(va_n, vty))),
    xa_air_list_to_vec(al_reverse(al_at_c<0>(al_tail(comb)))),
    xa_air_opt_loop_jump(
      al_list(
        al_sym("blk-ref"),
        al_at_c<5>(lp),
        xa_air_opt_lv_set_nth(hvs, aidx, al_head(comb), int64_t{0}, nullptr)
      )
    ),
    nullptr
  );
}


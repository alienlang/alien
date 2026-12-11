// [Alien pure view (cpp) | 26 fns, 0 structs | 6 effectful]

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
inline AlVal al_write_file(const std::string&, const std::string&) { return nullptr; }

[[nodiscard]] int64_t xal_st_t21_err_line(std::string out, int64_t k);
[[nodiscard]] int64_t xal_st_t21_back_colon(std::string s, int64_t i);
[[nodiscard]] int64_t xal_st_t21_uint(std::string s, int64_t i, int64_t j, int64_t acc);
[[nodiscard]] bool xal_st_t21_all_in_p(auto ls, int64_t lo, int64_t hi);
[[nodiscard]] bool xal_st_t21_ax_list_ok_p(std::string s, int64_t i);
[[nodiscard]] std::string xal_st_t21_trim(std::string s);
[[nodiscard]] bool xal_st_t21_ws_p(int64_t c);

/// alien-lean only: a measured cycle through a dispatcher becomes a fuel-indexed `mutual` block, from which no
/// contract theorem is extracted (fail closed), so the cycle never yields an unproved claim.
// local
[[nodiscard]] AlVal xal_st_t21_extra_bad() {
  return al_list(
    std::vector<AlVal>{
      "t21_dyn_rec_measured",
      al_cat("(trait (Get a) (get-val ((x a) (n i64)) -> i64 (requires (>= n 0)))) (struct One (v i64))", " (def walk ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (if (<= n 0) 0 (get-val (pack-dyn Get (make-One 1)) (- n 1))))", " (impl (Get One) (def get-val ((x One) (n i64)) -> i64 (decreases n) (walk n)))", " (def run ((d (dyn Get))) -> (i64 (>= result 0)) (get-val d 3)) (def main () -> i64 (run (pack-dyn Get (make-One 3))))"),
      "cannot extract contract for walk",
    },
    std::vector<AlVal>{
      "t21_rf_bad_cond_capture",
      "(def f ((y bool) (x (i64 y (cond (y (> y 0)) (t (> y 100)))))) -> (i64 (> result 50)) (if y 51 x))",
      "cannot extract contract for f",
    },
    std::vector<AlVal>{
      "t21_rf_bad_cond_let_capture",
      "(def f ((y bool) (x (i64 b (let ((y (> b 0))) (cond (y (> b 0)) (t (> b 100))))))) -> (i64 (> result 50)) (if y 51 x))",
      "cannot extract contract for f",
    },
    std::vector<AlVal>{
      "t21_rf_bad_alias_cond_capture",
      "(type Small (i64 b (let ((y (> b 0))) (cond (y (> b 0)) (t (> b 100)))))) (def f ((y bool) (x Small)) -> (i64 (> result 50)) (if y 51 x))",
      "cannot extract contract for f",
    },
    std::vector<AlVal>{
      "t21_rf_bad_callhead_not",
      "(def f ((x (i64 not (not (= not 0))))) -> (i64 (not (= result 0))) x)",
      "purity violation in defun f: disallowed or unmodeled op (x ...)",
    },
    std::vector<AlVal>{
      "t21_rf_bad_callhead_fn",
      "(def max2 ((a i64) (b i64)) -> i64 (if (> a b) a b)) (def h ((x (i64 max2 (= (max2 max2 0) -1)))) -> (i64 (= result 99)) 5)",
      "purity violation in defun h: disallowed or unmodeled op (x ...)",
    },
    std::vector<AlVal>{
      "t21_rf_bad_rp_callhead",
      "(def max2 ((a i64) (b i64)) -> i64 (if (> a b) a b)) (def h ((x (i64 b (let ((max2 b)) (= (max2 b 0) -1))))) -> (i64 (= result 99)) 5)",
      "purity violation in defun h: disallowed or unmodeled op (__xa_rf0 ...)",
    }
  );
}

/// Extract one corpus program (sliced to `roots` when non-nil): `(vec ok lean-text-or-error)`.
// local
[[nodiscard]] AlVal xal_st_t21_extract(std::string src, std::string mod, auto use_pre, auto roots) {
  const auto p = xal_parse_lisp(src);
  if (al_is_null(al_head(p))) {
    return std::vector<AlVal>{nullptr, al_tail(p)};
  } else {
    const auto [ok, c, _dc, _lc] = xal_translate_program_roots(al_tail(p), mod, use_pre, roots);
    return std::vector<AlVal>{ok, c};
  }
}

/// alien-lean only: a pack site inside a parameter refinement of a function outside `--roots` still joins the
/// closed set (the walk covers parameter predicates), so the sliced extraction keeps the variant and refutes the claim.
// local
[[nodiscard]] AlVal xal_st_t21_extra_refuted() {
  return al_list(
    std::vector<AlVal>{
      "t21_neg_dyn_param_pred_pack_roots",
      al_cat("(trait (Get a) (get-val ((x a)) -> i64)) (struct One (v i64)) (struct Two (v i64))", " (impl (Get One) (def get-val ((x One)) -> i64 1)) (impl (Get Two) (def get-val ((x Two)) -> i64 2))", " (def run ((d (dyn Get))) -> (i64 (= result 1)) (get-val d))", " (def sneaky ((x i64 (> (run (pack-dyn Get (make-Two 0))) 0))) -> i64 x)"),
      "run_spec",
      "¬ (run_typed (XaDynGet.__xa_dync_get__two (Two.mk 0)) = 1)",
      al_list("run"),
    }
  );
}

/// Every fail-closed case is rejected at extraction with its diagnostic: `(cons ok count-or-detail)`.
// local
[[nodiscard]] AlVal xal_st_t21_chk_bad(auto cases, int64_t n) {
  if (al_is_null(cases)) {
    return al_cons(true, n);
  } else {
    const auto c = al_head(cases);
    const auto r = xal_st_t21_extract(al_at_c<1>(c), "T21Bad", nullptr, nullptr);
    if (al_truthy(al_at_c<0>(r))) {
      return al_cons(nullptr, al_cat("accepted fail-closed case ", al_at_c<0>(c)));
    } else if (!(al_truthy(xal_str_contains_p(al_at_c<1>(r), al_at_c<2>(c))))) {
      return al_cons(nullptr, al_cat(al_at_c<0>(c), ": wrong diagnostic (", al_at_c<1>(r), ") expected (", al_at_c<2>(c), ")"));
    } else {
      return xal_st_t21_chk_bad(al_tail(cases), al_fx_add(n, int64_t{1}));
    }
  }
}

/// 1-based line number of a byte offset.
// local
[[nodiscard]] int64_t xal_st_t21_line_of(std::string s, int64_t off, int64_t i, int64_t n) {
  if (i >= off) {
    return n;
  } else if (al_at(s, i) == int64_t{10}) {
    return xal_st_t21_line_of(s, off, al_fx_add(i, int64_t{1}), al_fx_add(n, int64_t{1}));
  } else {
    return xal_st_t21_line_of(s, off, al_fx_add(i, int64_t{1}), n);
  }
}

/// Byte span `(cons start end)` of a contract theorem block: from its `set_option ... in` prefix (when present) to
/// the end of its `#print axioms` line; nil when absent.
// local
[[nodiscard]] AlVal xal_st_t21_block(std::string s, std::string spec) {
  const auto i = al_string_find(s, al_cat("theorem ", spec, " "), int64_t{0});
  const auto pfx = "set_option linter.unusedSimpArgs false in\n";
  const auto j = ((i < int64_t{0}) ? int64_t{-1} : al_string_find(s, al_cat("#print axioms ", spec, "\n"), i));
  if ((i < int64_t{0}) || (j < int64_t{0})) {
    return nullptr;
  } else if ((i >= al_len(pfx)) && al_equal(al_sub(s, al_fx_sub(i, al_len(pfx)), i), pfx)) {
    return al_cons(al_fx_sub(i, al_len(pfx)), al_fx_add(j, al_len(al_cat("#print axioms ", spec, "\n"))));
  } else {
    return al_cons(i, al_fx_add(j, al_len(al_cat("#print axioms ", spec, "\n"))));
  }
}

/// Offset of the last `\nend ` (the namespace close), or -1.
// local
[[nodiscard]] int64_t xal_st_t21_last_end(std::string s, int64_t from, int64_t last) {
  const auto k = al_string_find(s, "\nend ", from);
  if (k < int64_t{0}) {
    return last;
  } else {
    return xal_st_t21_last_end(s, al_fx_add(k, int64_t{1}), k);
  }
}

/// Companion witness file: the negative's own extraction with its failing theorem removed and the claim's negation
/// on a concrete packed value proved by `decide`, with its axiom audit.
// local
[[nodiscard]] AlVal xal_st_t21_witness(std::string s, std::string spec, std::string wname, std::string prop) {
  const auto b = xal_st_t21_block(s, spec);
  if (al_is_null(b)) {
    return nullptr;
  } else {
    const auto s2 = al_cat(al_sub(s, int64_t{0}, al_head(b)), al_sub(s, al_tail(b), al_len(s)));
    const auto k = xal_st_t21_last_end(s2, int64_t{0}, int64_t{-1});
    if (k < int64_t{0}) {
      return nullptr;
    } else {
      return al_cat(al_sub(s2, int64_t{0}, al_fx_add(k, int64_t{1})), "theorem ", wname, " : ", prop, " := by decide\n#print axioms ", wname, "\n\n", al_sub(s2, al_fx_add(k, int64_t{1}), al_len(s2)));
    }
  }
}

/// Lean error line numbers `<file>:<L>:<C>: error` in a combined output.
// local
[[nodiscard]] AlVal xal_st_t21_err_lines(std::string out, int64_t from, auto acc) {
  const auto k = al_string_find(out, ": error", from);
  if (k < int64_t{0}) {
    return acc;
  } else {
    return xal_st_t21_err_lines(
      out,
      al_fx_add(k, int64_t{7}),
      al_cons(xal_st_t21_err_line(out, k), acc)
    );
  }
}

/// Parse the `<L>` of the `:<L>:<C>: error` ending at `k` (or -1).
// local
[[nodiscard]] int64_t xal_st_t21_err_line(std::string out, int64_t k) {
  const auto c1 = xal_st_t21_back_colon(out, al_fx_sub(k, int64_t{1}));
  const auto c0 = al_if((c1 < int64_t{0}), [&]() { return int64_t{-1}; }, [&]() { return xal_st_t21_back_colon(out, al_fx_sub(c1, int64_t{1})); });
  if (c0 < int64_t{0}) {
    return int64_t{-1};
  } else {
    return xal_st_t21_uint(out, al_fx_add(c0, int64_t{1}), c1, int64_t{0});
  }
}

/// Nearest `:` at or before `i` (stopping at a newline), or -1.
// local
[[nodiscard]] int64_t xal_st_t21_back_colon(std::string s, int64_t i) {
  if (i < int64_t{0}) {
    return int64_t{-1};
  } else if (al_at(s, i) == int64_t{58}) {
    return i;
  } else if (al_at(s, i) == int64_t{10}) {
    return int64_t{-1};
  } else {
    return xal_st_t21_back_colon(s, al_fx_sub(i, int64_t{1}));
  }
}

/// Decimal value of `s[i..j)`, or -1 when it is not all digits.
// local
[[nodiscard]] int64_t xal_st_t21_uint(std::string s, int64_t i, int64_t j, int64_t acc) {
  if (i >= j) {
    if (j > int64_t{0}) {
      return acc;
    } else {
      return int64_t{-1};
    }
  } else if ((al_at(s, i) >= int64_t{48}) && (al_at(s, i) <= int64_t{57})) {
    return xal_st_t21_uint(
      s,
      al_fx_add(i, int64_t{1}),
      j,
      al_fx_add(al_fx_mul(acc, int64_t{10}), al_fx_sub(al_at(s, i), int64_t{48}))
    );
  } else {
    return int64_t{-1};
  }
}

/// True when a refuted run failed, every error lies inside the named theorem block, and at least one error exists.
// local
[[nodiscard]] bool xal_st_t21_named_fail_p(std::string text, std::string spec, int64_t rc, std::string out) {
  const auto b = xal_st_t21_block(text, spec);
  const auto ls = xal_st_t21_err_lines(out, int64_t{0}, nullptr);
  return ((!(rc == int64_t{0})) &&
    (!al_is_null(b)) &&
    (!al_is_null(ls)) &&
    xal_st_t21_all_in_p(
      ls,
      xal_st_t21_line_of(text, al_head(b), int64_t{0}, int64_t{1}),
      xal_st_t21_line_of(text, al_tail(b), int64_t{0}, int64_t{1})
    ));
}

/// Every line number lies in `[lo, hi]`.
// local
[[nodiscard]] bool xal_st_t21_all_in_p(auto ls, int64_t lo, int64_t hi) {
  if (al_is_null(ls)) {
    return true;
  } else if ((al_head(ls) >= lo) && (al_head(ls) <= hi)) {
    return xal_st_t21_all_in_p(al_tail(ls), lo, hi);
  } else {
    return false;
  }
}

/// Only the standard axioms (`propext`, `Classical.choice`, `Quot.sound`) appear in `#print axioms` reports.
// local
[[nodiscard]] bool xal_st_t21_std_axioms_p(std::string out, int64_t from) {
  const auto k = al_string_find(out, "depends on axioms: [", from);
  if (k < int64_t{0}) {
    return true;
  } else {
    const auto e = al_string_find(out, "]", k);
    return ((e > k) &&
      xal_st_t21_ax_list_ok_p(al_sub(out, al_fx_add(k, int64_t{20}), e), int64_t{0}) &&
      xal_st_t21_std_axioms_p(out, e));
  }
}

/// Each comma-separated axiom (whitespace ignored) is standard.
// local
[[nodiscard]] bool xal_st_t21_ax_list_ok_p(std::string s, int64_t i) {
  const auto c = al_string_find(s, ",", i);
  const auto e = al_if((c < int64_t{0}), [&]() { return al_len(s); }, [&]() { return c; });
  const auto nm = xal_st_t21_trim(al_sub(s, i, e));
  return ((al_equal(nm, "propext") || al_equal(nm, "Classical.choice") || al_equal(nm, "Quot.sound")) &&
    ((c < int64_t{0}) || xal_st_t21_ax_list_ok_p(s, al_fx_add(c, int64_t{1}))));
}

/// Strip spaces, tabs, CR and LF from both ends.
// local
[[nodiscard]] std::string xal_st_t21_trim(std::string s) {
  const auto n = al_len(s);
  if (n == int64_t{0}) {
    return s;
  } else if (xal_st_t21_ws_p(al_at_c<0>(s))) {
    return xal_st_t21_trim(al_sub(s, int64_t{1}, n));
  } else if (xal_st_t21_ws_p(al_at(s, al_fx_sub(n, int64_t{1})))) {
    return xal_st_t21_trim(al_sub(s, int64_t{0}, al_fx_sub(n, int64_t{1})));
  } else {
    return s;
  }
}

/// Whitespace byte.
// local
[[nodiscard]] bool xal_st_t21_ws_p(int64_t c) {
  return ((c == int64_t{32}) || (c == int64_t{9}) || (c == int64_t{10}) || (c == int64_t{13}));
}

/// Write extracted positives: `(cons ok (list (vec key path)...))` or `(cons nil detail)`.
// local
// effects: !fs
[[nodiscard]] AlVal xal_st_t21_prep_pos(auto cases, auto tmp_dir, auto use_pre, int64_t k, auto acc) {
  if (al_is_null(cases)) {
    return al_cons(true, al_reverse(acc));
  } else {
    const auto c = al_head(cases);
    const auto r = xal_st_t21_extract(al_at_c<1>(c), al_cat("T21Pos", al_str(k)), use_pre, nullptr);
    if (!al_truthy(al_at_c<0>(r))) {
      return al_cons(nullptr, al_cat(al_at_c<0>(c), " failed to extract: ", al_at_c<1>(r)));
    } else {
      const auto f = al_cat(tmp_dir, "/t21_pos_", al_str(k), ".lean");
      (void)(al_write_file(f, al_at_c<1>(r)));
      return xal_st_t21_prep_pos(
        al_tail(cases),
        tmp_dir,
        use_pre,
        al_fx_add(k, int64_t{1}),
        al_cons(std::vector<AlVal>{al_cat("t21_pos_", al_str(k)), f}, acc)
      );
    }
  }
}

/// Write extracted negatives and their witnesses: entries `(vec key path text spec wkey wpath name)`.
// local
// effects: !fs
[[nodiscard]] AlVal xal_st_t21_prep_neg(auto cases, auto tmp_dir, auto use_pre, int64_t k, auto acc) {
  if (al_is_null(cases)) {
    return al_cons(true, al_reverse(acc));
  } else {
    const auto c = al_head(cases);
    const auto r = xal_st_t21_extract(
      al_at_c<1>(c),
      al_cat("T21Neg", al_str(k)),
      use_pre,
      al_if((al_len(c) > int64_t{4}), [&]() { return al_at_c<4>(c); }, [&]() { return nullptr; })
    );
    if (!al_truthy(al_at_c<0>(r))) {
      return al_cons(nullptr, al_cat(al_at_c<0>(c), " failed to extract: ", al_at_c<1>(r)));
    } else {
      const auto key = al_cat("t21_neg_", al_str(k));
      const auto f = al_cat(tmp_dir, "/", key, ".lean");
      const auto wtext = [&]() -> AlVal {
        if (al_is_null(al_at_c<3>(c))) {
          return nullptr;
        } else {
          return xal_st_t21_witness(
            al_at_c<1>(r),
            al_at_c<2>(c),
            al_cat(al_at_c<0>(c), "_witness"),
            al_at_c<3>(c)
          );
        }
      }();
      const auto wf = al_cat(tmp_dir, "/", key, "_wit.lean");
      if ((!al_is_null(al_at_c<3>(c))) && al_is_null(wtext)) {
        return al_cons(nullptr, al_cat(al_at_c<0>(c), ": theorem ", al_at_c<2>(c), " not found in the extraction"));
      } else {
        (void)(al_write_file(f, al_at_c<1>(r)));
        if (al_is_null(wtext)) {
          (void)(nullptr);
        } else {
          (void)(al_write_file(wf, wtext));
        }
        return xal_st_t21_prep_neg(
          al_tail(cases),
          tmp_dir,
          use_pre,
          al_fx_add(k, int64_t{1}),
          al_cons(std::vector<AlVal>{
            key,
            f,
            al_at_c<1>(r),
            al_at_c<2>(c),
            al_if(al_is_null(wtext), [&]() { return nullptr; }, [&]() { return al_cat(key, "_wit"); }),
            wf,
            al_at_c<0>(c),
          }, acc)
        );
      }
    }
  }
}

/// Lean jobs `(list key path)` of positives, negatives and witnesses.
// local
[[nodiscard]] AlVal xal_st_t21_jobs(auto pos, auto neg, auto acc) {
  if (!al_is_null(pos)) {
    return xal_st_t21_jobs(
      al_tail(pos),
      neg,
      al_cons(al_list(al_at_c<0>(al_head(pos)), al_at_c<1>(al_head(pos))), acc)
    );
  } else if (!al_is_null(neg)) {
    const auto n = al_head(neg);
    return xal_st_t21_jobs(
      nullptr,
      al_tail(neg),
      [&]() -> AlVal {
        const auto a1 = al_cons(al_list(al_at_c<0>(n), al_at_c<1>(n)), acc);
        if (al_is_null(al_at_c<4>(n))) {
          return a1;
        } else {
          return al_cons(al_list(al_at_c<4>(n), al_at_c<5>(n)), a1);
        }
      }()
    );
  } else {
    return al_reverse(acc);
  }
}

/// Prepare the Wave-T21 suite: fail-closed extraction checks, then the live Lean jobs.
// effects: !fs
[[nodiscard]] AlVal xal_st_prep_t21(auto lean_bin, auto tmp_dir, auto use_pre) {
  const auto br = xal_st_t21_chk_bad(xat21_app(xat21_st_bad(), xal_st_t21_extra_bad()), int64_t{0});
  if (al_is_null(al_head(br))) {
    return std::vector<AlVal>{
      al_sym("done"),
      nullptr,
      al_cat("T21 fail-closed extraction failed: ", al_tail(br)),
    };
  } else if (al_is_null(lean_bin)) {
    return std::vector<AlVal>{al_sym("skip")};
  } else {
    const auto pr = xal_st_t21_prep_pos(xat21_st_good(), tmp_dir, use_pre, int64_t{0}, nullptr);
    const auto nr = xal_st_t21_prep_neg(
      xat21_app(xat21_st_refuted(), xal_st_t21_extra_refuted()),
      tmp_dir,
      use_pre,
      int64_t{0},
      nullptr
    );
    if (al_is_null(al_head(pr))) {
      return std::vector<AlVal>{al_sym("done"), nullptr, al_cat("T21 positive: ", al_tail(pr))};
    } else if (al_is_null(al_head(nr))) {
      return std::vector<AlVal>{al_sym("done"), nullptr, al_cat("T21 negative: ", al_tail(nr))};
    } else {
      return std::vector<AlVal>{
        al_sym("run"),
        xal_st_t21_jobs(al_tail(pr), al_tail(nr), nullptr),
        std::vector<AlVal>{al_tail(pr), al_tail(nr), al_tail(br)},
      };
    }
  }
}

/// A clean run: exit 0, no sorry / sorryAx, no warnings, standard axioms only.
// local
[[nodiscard]] bool xal_st_t21_clean_p(auto e) {
  return ((al_nth(int64_t{0}, e) == int64_t{0}) &&
    al_truthy(xal_st_no_sorry_ax_p(al_nth(int64_t{1}, e), al_nth(int64_t{2}, e))) &&
    al_truthy(xal_st_no_warn_p(al_nth(int64_t{1}, e), al_nth(int64_t{2}, e))) &&
    xal_st_t21_std_axioms_p(
      al_cat(al_nth(int64_t{1}, e), "\n", al_nth(int64_t{2}, e)),
      int64_t{0}
    ));
}

/// Check positives: the first failing key, or nil.
// local
// effects: !exec
[[nodiscard]] AlVal xal_st_t21_fin_pos(auto pos, auto lean_bin, auto tmp_dir, auto res_map, auto use_pre) {
  if (al_is_null(pos)) {
    return nullptr;
  } else if (xal_st_t21_clean_p(
    xal_st_get_lean_res(
      lean_bin,
      tmp_dir,
      res_map,
      al_at_c<0>(al_head(pos)),
      al_at_c<1>(al_head(pos)),
      use_pre
    )
  )) {
    return xal_st_t21_fin_pos(al_tail(pos), lean_bin, tmp_dir, res_map, use_pre);
  } else {
    return al_at_c<0>(al_head(pos));
  }
}

/// Check negatives and witnesses: `(vec first-failure refuted witnesses)`.
// local
// effects: !exec
[[nodiscard]] AlVal xal_st_t21_fin_neg(auto neg, auto lean_bin, auto tmp_dir, auto res_map, auto use_pre, int64_t nr, int64_t nw) {
  if (al_is_null(neg)) {
    return std::vector<AlVal>{nullptr, nr, nw};
  } else {
    const auto n = al_head(neg);
    const auto e = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, al_at_c<0>(n), al_at_c<1>(n), use_pre);
    const auto ok = xal_st_t21_named_fail_p(
      al_at_c<2>(n),
      al_at_c<3>(n),
      al_nth(int64_t{0}, e),
      al_cat(al_nth(int64_t{1}, e), "\n", al_nth(int64_t{2}, e))
    );
    const auto w = al_if(al_is_null(al_at_c<4>(n)), [&]() { return nullptr; }, [&]() { return xal_st_get_lean_res(lean_bin, tmp_dir, res_map, al_at_c<4>(n), al_at_c<5>(n), use_pre); });
    const auto wok = (al_is_null(w) || xal_st_t21_clean_p(w));
    if (!al_truthy(ok)) {
      return std::vector<AlVal>{
        al_cat(al_at_c<6>(n), " was not refuted at ", al_at_c<3>(n), " (rc ", al_str(al_nth(int64_t{0}, e)), ")"),
        nr,
        nw,
      };
    } else if (!al_truthy(wok)) {
      return std::vector<AlVal>{
        al_cat(al_at_c<6>(n), " witness failed: ", al_nth(int64_t{2}, w), al_nth(int64_t{1}, w)),
        nr,
        nw,
      };
    } else {
      return xal_st_t21_fin_neg(
        al_tail(neg),
        lean_bin,
        tmp_dir,
        res_map,
        use_pre,
        al_fx_add(nr, int64_t{1}),
        al_if(al_is_null(w), [&]() { return nw; }, [&]() { return al_fx_add(nw, int64_t{1}); })
      );
    }
  }
}

/// Report the Wave-T21 live Lean 4 suite.
// effects: (!io !exec)
[[nodiscard]] AlVal xal_st_finish_t21(auto lean_bin, auto tmp_dir, auto prep, auto res_map, auto use_pre) {
  const auto tag = al_at_c<0>(prep);
  if (al_eq(tag, al_sym("skip"))) {
    return xal_st_skip("t21d-dyn-refines-lean4");
  } else if (al_eq(tag, al_sym("done"))) {
    return xal_st_report("t21d-dyn-refines-lean4", al_at_c<1>(prep), al_at_c<2>(prep));
  } else {
    const auto st = al_at_c<2>(prep);
    const auto pf = xal_st_t21_fin_pos(al_at_c<0>(st), lean_bin, tmp_dir, res_map, use_pre);
    const auto nf = xal_st_t21_fin_neg(
      al_at_c<1>(st),
      lean_bin,
      tmp_dir,
      res_map,
      use_pre,
      int64_t{0},
      int64_t{0}
    );
    const auto pass = (al_is_null(pf) && al_is_null(al_at_c<0>(nf)));
    return xal_st_report(
      "t21d-dyn-refines-lean4",
      pass,
      [&]() -> AlVal {
        if (al_truthy(pass)) {
          return al_cat("exit=0 sorry=0 sorryAx=0 warnings=0 std_axioms=t positive_files=", al_str(xal_proper_list_len(al_at_c<0>(st))), " kernel_refuted=", al_str(al_at_c<1>(nf)), "/", al_str(xal_proper_list_len(al_at_c<1>(st))), " decide_witnesses=", al_str(al_at_c<2>(nf)), " extract_rejected=", al_str(al_at_c<2>(st)));
        } else if (al_is_null(pf)) {
          return al_at_c<0>(nf);
        } else {
          return al_cat("positive failed: ", pf);
        }
      }()
    );
  }
}


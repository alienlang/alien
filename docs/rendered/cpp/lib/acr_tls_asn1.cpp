// [Alien pure view (cpp) | 42 fns, 4 structs | 3 effectful]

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
template <typename A, typename B> inline auto al_div(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_floating_point_v<DA> && std::is_floating_point_v<DB>) {
    return static_cast<double>(a) / static_cast<double>(b);
  } else if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    const int64_t x = static_cast<int64_t>(a), y = static_cast<int64_t>(b);
    if (y == 0) throw std::runtime_error("division by zero");
    if (x == (-9223372036854775807LL - 1) && y == -1) return static_cast<int64_t>(-9223372036854775807LL - 1);
    const int64_t q = x / y, r = x % y;
    return (r != 0 && ((x < 0) != (y < 0))) ? (q - 1) : q;
  } else { (void)a; (void)b; return AlVal{}; }
}
template <typename A, typename B> inline auto al_fx_div(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(al_div(a, b)));
  } else { return al_div(a, b); }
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
template <typename C> inline std::string al_bytes_concat(const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; for (const auto& s : xs) out += al_str(s); return out;
  } else { (void)xs; return {}; }
}
inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }
template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }
inline std::string al_read_file(const std::string&) { return {}; }
inline int64_t al_sys_wall_seconds() { return 0; }

// Alien `int` is an exact integer; this C++20 view spells it as 64-bit AlInt: int arithmetic is checked and
// throws std::overflow_error past the int64_t range, as does evaluating an integer literal beyond it.
using AlInt = int64_t;

namespace acr_tls_asn1 {

// export: hostname-ip-literal, x509-endpoint-match, x509-hostname-match, pem-parse-certs, pem-load-system-ca, pem-parse-ec-key, x509-self-check, x509publickey, make-x509publickey, x509publickey-kind, x509publickey-key, x509publickey-exponent, x509certificate, x509certificate-tbs, x509certificate-sig-alg, x509certificate-signature, x509certificate-common-name, x509certificate-san-dns-names, x509certificate-san-ip-names, x509certificate-san-present, x509certificate-public-key, tls-extract-cert-ed25519-pub, x509-cert-pubkey, decimal-at, x509-now-seconds, x509-time-valid, x509pathres, make-x509pathres, x509pathres-ok, x509pathres-budget, x509-max-sig-checks, x509-issuer-eligible, x509-eku-permits, x509-without, x509-leaf-usage-ok, x509-parse-list, x509-parse-roots, x509-load-ca-argument, tls-extract-leaf-cert, tls-extract-cert-chain, x509extensions

// using namespace acr_net  (import acr_net)
// using namespace acr_tls_crypto  (import acr_tls_crypto)
// namespace r = result  (import result)
// namespace pem = pem  (import pem)
// namespace x509 = x509  (import x509)
// namespace xcrypto = x509_crypto  (import x509_crypto)
// namespace xext = x509_ext  (import x509_ext)
// namespace pqc = x509_pqc  (import x509_pqc)

/// Public-key material decoded from SubjectPublicKeyInfo.
struct X509PublicKey {
  AlSym kind;
  std::string key;
  int64_t exponent;
};

[[nodiscard]] inline X509PublicKey make_x509publickey(AlSym kind, std::string key, int64_t exponent) {
  return X509PublicKey{std::move(kind), std::move(key), std::move(exponent)};
}

/// Parsed extension summary exposed for TLS self-checks and adapter compatibility.
struct X509Extensions {
  std::vector<std::string> san_dns_names;
  std::vector<std::string> san_ip_names;
  bool san_present;
  bool is_ca;
  int64_t path_len;
  bool key_usage_present;
  bool key_cert_sign;
  bool digital_signature;
  bool eku_server_auth;
  bool eku_client_auth;
};

[[nodiscard]] inline X509Extensions make_x509extensions(std::vector<std::string> san_dns_names, std::vector<std::string> san_ip_names, bool san_present, bool is_ca, int64_t path_len, bool key_usage_present, bool key_cert_sign, bool digital_signature, bool eku_server_auth, bool eku_client_auth) {
  return X509Extensions{std::move(san_dns_names), std::move(san_ip_names), std::move(san_present), std::move(is_ca), std::move(path_len), std::move(key_usage_present), std::move(key_cert_sign), std::move(digital_signature), std::move(eku_server_auth), std::move(eku_client_auth)};
}

/// Parsed certificate fields required by TLS path and endpoint validation.
struct X509Certificate {
  std::string der;
  std::string tbs;
  AlSym sig_alg;
  std::string signature;
  std::string issuer;
  std::string subject;
  int64_t not_before;
  int64_t not_after;
  std::string common_name;
  std::vector<std::string> san_dns_names;
  std::vector<std::string> san_ip_names;
  bool san_present;
  bool is_ca;
  int64_t path_len;
  bool key_usage_present;
  bool key_cert_sign;
  bool digital_signature;
  bool eku_server_auth;
  X509PublicKey public_key;
  bool eku_client_auth;
};

[[nodiscard]] inline X509Certificate make_x509certificate(std::string der, std::string tbs, AlSym sig_alg, std::string signature, std::string issuer, std::string subject, int64_t not_before, int64_t not_after, std::string common_name, std::vector<std::string> san_dns_names, std::vector<std::string> san_ip_names, bool san_present, bool is_ca, int64_t path_len, bool key_usage_present, bool key_cert_sign, bool digital_signature, bool eku_server_auth, X509PublicKey public_key, bool eku_client_auth) {
  return X509Certificate{std::move(der), std::move(tbs), std::move(sig_alg), std::move(signature), std::move(issuer), std::move(subject), std::move(not_before), std::move(not_after), std::move(common_name), std::move(san_dns_names), std::move(san_ip_names), std::move(san_present), std::move(is_ca), std::move(path_len), std::move(key_usage_present), std::move(key_cert_sign), std::move(digital_signature), std::move(eku_server_auth), std::move(public_key), std::move(eku_client_auth)};
}

/// Outcome of one path search: ok when a trusted path was found, budget the signature-verification
/// allowance left, so an exhaustive search can never cost more checks than it started with.
struct X509PathRes {
  bool ok;
  int64_t budget;
};

[[nodiscard]] inline X509PathRes make_x509pathres(bool ok, int64_t budget) {
  return X509PathRes{std::move(ok), std::move(budget)};
}

struct X509PublicKey;
struct X509Extensions;
struct X509Certificate;
struct X509PathRes;
[[nodiscard]] bool x509_issuer_valid(X509Certificate cert, int64_t now);

/// Parse an IPv4 or IPv6 literal (allowing RFC 3986 brackets around IPv6) into 4 or 16 raw bytes, or nil.
// local
[[nodiscard]] std::optional<std::string> parse_ip_literal(std::string s) {
  const auto n = al_len(s);
  if ((n >= int64_t{2}) &&
    (al_at_c<0>(s) == int64_t{91}) &&
    (al_at(s, al_fx_sub(n, int64_t{1})) == int64_t{93})) {
    (void)(xext::x509_parse_ip_bytes(al_sub(s, int64_t{1}, al_fx_sub(n, int64_t{1}))));
    if (false) {
      if (al_len(raw) == int64_t{16}) {
        return raw;
      } else {
        return std::nullopt;
      }
    }
    if (false) {
      return std::nullopt;
    }
    return std::nullopt;
  } else {
    (void)(xext::x509_parse_ip_bytes(s));
    if (false) {
      return raw;
    }
    if (false) {
      return std::nullopt;
    }
    return std::nullopt;
  }
}

/// Return true when s is an IPv4 or IPv6 literal (including bracketed IPv6).
[[nodiscard]] bool hostname_ip_literal(std::string s) {
  return (!al_is_null(parse_ip_literal(s)));
}

/// Match one RFC 6125 IP identity by canonical 4- or 16-byte equality.
// local
[[nodiscard]] bool hostname_ip_pattern_match(std::string host, std::string pattern) {
  const auto hb = parse_ip_literal(host);
  const auto pb = parse_ip_literal(pattern);
  return ((!al_is_null(hb)) && (!al_is_null(pb)) && al_equal(hb, pb));
}

/// Match a DNS host against any presented dNSName SAN identity via x509_ext.
// local
[[nodiscard]] bool hostname_dns_any_match(std::string host, std::vector<std::string> names) {
  return ((!al_list_empty(names)) &&
    (al_truthy(xext::x509_match_hostname(al_head(names), host)) ||
      hostname_dns_any_match(host, al_tail(names))));
}

/// Match an IP literal against any presented iPAddress SAN identity.
// local
[[nodiscard]] bool hostname_ip_any_match(std::string host, std::vector<std::string> names) {
  return ((!al_list_empty(names)) &&
    (hostname_ip_pattern_match(host, al_head(names)) ||
      hostname_ip_any_match(host, al_tail(names))));
}

/// Match an endpoint against typed SAN dNSName and iPAddress lists per RFC 6125 section 6.4.4.
[[nodiscard]] bool x509_endpoint_match(std::string host, std::vector<std::string> san_dns, std::vector<std::string> san_ips, std::string common_name, bool san_present) {
  if (hostname_ip_literal(host)) {
    return hostname_ip_any_match(host, san_ips);
  } else if (san_present) {
    return hostname_dns_any_match(host, san_dns);
  } else {
    return al_truthy(xext::x509_match_hostname(common_name, host));
  }
}

/// Match a host against SAN identities, falling back to CN only when SAN is absent.
[[nodiscard]] bool x509_hostname_match(std::string host, std::vector<std::string> san_names, std::string common_name, bool san_present) {
  if (hostname_ip_literal(host)) {
    return (san_present && hostname_ip_any_match(host, san_names));
  } else if (san_present) {
    return hostname_dns_any_match(host, san_names);
  } else {
    return al_truthy(xext::x509_match_hostname(common_name, host));
  }
}

/// Collect DER bytes of all CERTIFICATE blocks from decoded PEM blocks in order.
// local
[[nodiscard]] std::vector<std::string> collect_cert_blocks(std::vector<pem::Pemblock> blks, std::vector<std::string> acc) {
  if (al_list_empty(blks)) {
    return al_reverse(acc);
  } else if (al_equal(pem::pemblock_label(al_head(blks)), "CERTIFICATE")) {
    return collect_cert_blocks(al_tail(blks), al_cons(pem::pemblock_bytes(al_head(blks)), acc));
  } else {
    return collect_cert_blocks(al_tail(blks), acc);
  }
}

/// Extract every CERTIFICATE PEM block into raw DER byte strings (empty list on malformed PEM).
[[nodiscard]] std::vector<std::string> pem_parse_certs(std::string pem_text) {
  (void)(pem::pem_decode_all(pem_text));
  if (false) {
    return collect_cert_blocks(blks, {});
  }
  if (false) {
    return {};
  }
  return {};
}

/// Load the conventional system CA bundle, preferring Debian-style then Red Hat-style paths.
// effects: (!fs-ro !try)
[[nodiscard]] std::string pem_load_system_ca() {
  const auto first = al_try([=]() -> AlVal {
    return al_read_file("/etc/ssl/certs/ca-certificates.crt");
  });
  if (al_eq(al_at_c<0>(first), al_sym("ok"))) {
    return al_at_c<1>(first);
  } else {
    const auto second = al_try([=]() -> AlVal {
      return al_read_file("/etc/pki/tls/certs/ca-bundle.crt");
    });
    if (al_eq(al_at_c<0>(second), al_sym("ok"))) {
      return al_at_c<1>(second);
    } else {
      return "";
    }
  }
}

/// Convert a parsed x509/X509PrivateKey into the TLS key pair ('p256/'ed25519/'mldsaNN . raw-secret).
// local
[[nodiscard]] std::optional<std::pair<AlSym, std::string>> map_private_key(x509::X509privatekey k) {
  (void)(k);
  if (false) {
    return al_cons(al_sym("p256"), d);
  }
  if (false) {
    return al_cons(al_sym("ed25519"), seed);
  }
  if (false) {
    if (al_len(pqc::mldsaprivkey_seed(mk)) == int64_t{32}) {
      return al_cons(pqc::mldsa_kind(pqc::mldsaprivkey_level(mk)), pqc::mldsaprivkey_seed(mk));
    } else {
      return std::nullopt;
    }
  }
  if (false) {
    return std::nullopt;
  }
  return std::nullopt;
}

/// Find the first PEM block matching label (for multi-block bundles containing certs + key).
// local
[[nodiscard]] std::optional<pem::Pemblock> find_pem_block(std::vector<pem::Pemblock> blks, std::string label) {
  if (al_list_empty(blks)) {
    return std::nullopt;
  } else if (al_equal(pem::pemblock_label(al_head(blks)), label)) {
    return al_head(blks);
  } else {
    return find_pem_block(al_tail(blks), label);
  }
}

/// Parse a single PEM block through x509/pkcs8-parse-pem, rejecting encrypted/legacy headers.
// local
[[nodiscard]] std::optional<std::pair<AlSym, std::string>> parse_key_block(std::optional<pem::Pemblock> blk) {
  if (al_is_null(blk) || (!al_is_null(pem::pemblock_headers(blk)))) {
    return std::nullopt;
  } else {
    (void)(pem::pem_encode(pem::pemblock_label(blk), pem::pemblock_bytes(blk)));
    if (false) {
      return std::nullopt;
    }
    if (false) {
      (void)(x509::pkcs8_parse_pem(one_pem));
      if (false) {
        return map_private_key(k);
      }
      if (false) {
        return std::nullopt;
      }
      return std::nullopt;
    }
    return std::nullopt;
  }
}

/// Parse an unencrypted PEM private key: SEC 1 "EC PRIVATE KEY" (P-256) or PKCS #8 "PRIVATE KEY"
/// (P-256, Ed25519 or seed-bearing ML-DSA). Returns (cons 'p256 d), (cons 'ed25519 seed) or
/// (cons 'mldsa44/'mldsa65/'mldsa87 seed), or nil for anything else.
[[nodiscard]] std::optional<std::pair<AlSym, std::string>> pem_parse_ec_key(std::string pem_text) {
  (void)(pem::pem_decode_all(pem_text));
  if (false) {
    return std::nullopt;
  }
  if (false) {
    const auto ec = find_pem_block(blks, "EC PRIVATE KEY");
    if (!al_is_null(ec)) {
      return parse_key_block(ec);
    } else {
      return parse_key_block(find_pem_block(blks, "PRIVATE KEY"));
    }
  }
  return std::nullopt;
}

/// Map x509_ext SigAlg into the TLS certificate signature algorithm symbol (requiring SHA-256 PSS params).
// local
[[nodiscard]] std::optional<AlSym> map_sig_alg(xext::Sigalg sa) {
  const auto k = xext::sigalg_kind(sa);
  if (al_eq(k, al_sym("ed25519")) ||
    al_eq(k, al_sym("ecdsa-sha256")) ||
    al_eq(k, al_sym("rsa-sha256")) ||
    al_eq(k, al_sym("mldsa44")) ||
    al_eq(k, al_sym("mldsa65")) ||
    al_eq(k, al_sym("mldsa87"))) {
    return k;
  } else if (al_eq(k, al_sym("rsa-pss"))) {
    const auto pp = xext::sigalg_pss(sa);
    if ((!al_is_null(pp)) &&
      al_eq(xext::pssparams_hash_alg(pp), al_sym("sha256")) &&
      al_eq(xext::pssparams_mgf_hash(pp), al_sym("sha256")) &&
      (xext::pssparams_salt_len(pp) == int64_t{32})) {
      return al_sym("rsa-pss-sha256");
    } else {
      return std::nullopt;
    }
  } else {
    return std::nullopt;
  }
}

/// Convert a positive BigInt modulus into big-endian bytes of exact byte width nlen.
// local
[[nodiscard]] std::optional<std::string> rsa_mod_bytes(AlInt n, int64_t bits) {
  const auto nb = al_fx_div(al_fx_add(bits, int64_t{7}), int64_t{8});
  if ((nb < int64_t{256}) || (nb > int64_t{512})) {
    return std::nullopt;
  } else {
    (void)(xcrypto::uint_to_bytes_be(n, nb));
    if (false) {
      return std::nullopt;
    }
    if (false) {
      if ((al_len(raw) == nb) && (al_at_c<0>(raw) >= int64_t{128})) {
        return raw;
      } else {
        return std::nullopt;
      }
    }
    return std::nullopt;
  }
}

/// Map x509_ext X509PublicKey into TLS X509PublicKey, enforcing uncompressed P-256 and 2048..4096-bit RSA.
// local
[[nodiscard]] std::optional<X509PublicKey> map_spki(xext::X509publickey pk) {
  (void)(pk);
  if (false) {
    if (al_len(k) == int64_t{32}) {
      return make_x509publickey(al_sym("ed25519"), k, int64_t{0});
    } else {
      return std::nullopt;
    }
  }
  if (false) {
    if (al_eq(curve, al_sym("p256")) && (!al_is_null(p256_decode_public(pt)))) {
      return make_x509publickey(al_sym("p256"), pt, int64_t{0});
    } else {
      return std::nullopt;
    }
  }
  if (false) {
    if ((e < int64_t{3}) || (e > int64_t{4294967295LL})) {
      return std::nullopt;
    } else {
      const auto ei = al_int(al_f64(e));
      const auto nb = rsa_mod_bytes(n, bits);
      if (al_is_null(nb) || ((ei & int64_t{1}) == int64_t{0})) {
        return std::nullopt;
      } else {
        return make_x509publickey(al_sym("rsa"), nb, ei);
      }
    }
  }
  if (false) {
    return std::nullopt;
  }
  if (false) {
    if (al_len(k) == pqc::mldsa_pk_len(lvl)) {
      return make_x509publickey(pqc::mldsa_kind(lvl), k, int64_t{0});
    } else {
      return std::nullopt;
    }
  }
  if (false) {
    return std::nullopt;
  }
  return std::nullopt;
}

/// True when oid appears in eku-oids (or oid-eku-any is present).
// local
[[nodiscard]] bool eku_has_oid(std::vector<std::string> oids, std::string want) {
  if (al_list_empty(oids)) {
    return false;
  } else if (al_equal(al_head(oids), want) || al_equal(al_head(oids), xext::oid_eku_any())) {
    return true;
  } else {
    return eku_has_oid(al_tail(oids), want);
  }
}

/// Fail closed on any critical extension that acr_tls does not enforce (only BC, KU, EKU, SAN are enforced).
// local
[[nodiscard]] bool has_unhandled_critical_ext(std::vector<xext::Rawextension> exts) {
  if (al_list_empty(exts)) {
    return false;
  } else {
    const auto e = al_head(exts);
    const auto oid = xext::rawextension_oid(e);
    if (al_truthy(xext::rawextension_critical_p(e)) &&
      (!(al_equal(oid, xext::oid_ext_basic_constraints()) ||
        al_equal(oid, xext::oid_ext_key_usage()) ||
        al_equal(oid, xext::oid_ext_eku()) ||
        al_equal(oid, xext::oid_ext_san())))) {
      return true;
    } else {
      return has_unhandled_critical_ext(al_tail(exts));
    }
  }
}

/// Parse an X.509 DER certificate via lib/x509.aln and project it into X509Certificate.
// local
[[nodiscard]] std::optional<X509Certificate> x509_parse_certificate(std::string der) {
  (void)(x509::x509_parse_der(der));
  if (false) {
    return std::nullopt;
  }
  if (false) {
    const auto kind = map_sig_alg(xext::x509cert_sig_alg(c));
    const auto key = map_spki(xext::x509cert_spki(c));
    const auto nb = xext::x509cert_not_before_unix(c);
    const auto na = xext::x509cert_not_after_unix(c);
    const auto ext = xext::x509cert_extensions(c);
    const auto nc = xext::x509extensions_name_constraints(ext);
    const auto mldsa_ku_bad = [&]() -> AlVal {
      (void)(xext::x509cert_spki(c));
      if (false) {
        return al_and(
          xext::x509extensions_has_key_usage_p(ext),
          [&]() -> AlVal {
            return (!al_truthy(pqc::mldsa_ku_allowed_p(xext::x509extensions_key_usage_bits(ext))));
          }
        );
      }
      return nullptr;
    }();
    if (al_is_null(kind) ||
      al_is_null(key) ||
      (nb < int64_t{0}) ||
      (na < int64_t{0}) ||
      (nb > na) ||
      al_truthy(mldsa_ku_bad) ||
      al_truthy(xext::nameconstraints_present_p(nc)) ||
      has_unhandled_critical_ext(xext::x509extensions_all_extensions(ext))) {
      return std::nullopt;
    } else {
      const auto san = xext::x509extensions_san(ext);
      const auto bc = xext::x509extensions_basic_constraints(ext);
      const auto ekus = xext::x509extensions_eku_oids(ext);
      const auto eku_any = al_is_null(ekus);
      const auto cn_opt = xext::x509_name_cn(xext::x509cert_subject(c));
      return make_x509certificate(
        der,
        xext::x509cert_tbs_der(c),
        kind,
        xext::x509cert_sig_bytes(c),
        xext::x509name_raw_der(xext::x509cert_issuer(c)),
        xext::x509name_raw_der(xext::x509cert_subject(c)),
        nb,
        na,
        al_if(al_is_null(cn_opt), [&]() { return ""; }, [&]() { return cn_opt; }),
        xext::subjectaltname_dns_names(san),
        xext::subjectaltname_ip_strings(san),
        xext::subjectaltname_present_p(san),
        xext::basicconstraints_ca_p(bc),
        al_if(al_truthy(xext::basicconstraints_has_path_len_p(bc)), [&]() { return xext::basicconstraints_path_len(bc); }, [&]() { return int64_t{-1}; }),
        xext::x509extensions_has_key_usage_p(ext),
        xext::x509_has_key_usage_p(c, xext::ku_key_cert_sign()),
        xext::x509_has_key_usage_p(c, xext::ku_digital_signature()),
        al_or(eku_any, [&]() -> AlVal { return eku_has_oid(ekus, xext::oid_eku_server_auth()); }),
        key,
        al_or(eku_any, [&]() -> AlVal { return eku_has_oid(ekus, xext::oid_eku_client_auth()); })
      );
    }
  }
  return std::nullopt;
}

/// Extract Ed25519 32-byte public key structurally from an X.509 DER certificate via lib/x509.aln.
[[nodiscard]] std::optional<std::string> tls_extract_cert_ed25519_pub(std::string cert_der) {
  (void)(x509::x509_parse_der(cert_der));
  if (false) {
    return std::nullopt;
  }
  if (false) {
    (void)(xext::x509cert_spki(c));
    if (false) {
      if (al_len(k) == int64_t{32}) {
        return k;
      } else {
        return std::nullopt;
      }
    }
    return std::nullopt;
  }
  return std::nullopt;
}

/// Public helper returning the 32-byte Ed25519 SPKI public key from an X.509 DER certificate (or nil).
[[nodiscard]] std::optional<std::string> x509_cert_pubkey(std::string cert_der) {
  return tls_extract_cert_ed25519_pub(cert_der);
}

/// Wrap a raw BasicConstraints extnValue byte list inside an Extensions SEQUENCE and parse via x509_ext.
// local
[[nodiscard]] std::optional<xext::Basicconstraints> x509_bc_probe(std::vector<int64_t> bytes, std::vector<std::string> acc) {
  if (al_list_empty(bytes)) {
    const auto val = al_bytes_concat(al_reverse(acc));
    const auto ext = al_cat(al_bytes_byte(int64_t{48}), al_bytes_byte(al_fx_add(int64_t{7}, al_len(val))), al_bytes_byte(int64_t{6}), al_bytes_byte(int64_t{3}), al_bytes_byte(int64_t{85}), al_bytes_byte(int64_t{29}), al_bytes_byte(int64_t{19}), al_bytes_byte(int64_t{4}), al_bytes_byte(al_len(val)), val);
    const auto seq = al_cat(al_bytes_byte(int64_t{48}), al_bytes_byte(al_len(ext)), ext);
    (void)(xext::parse_extensions_der(
      seq,
      int64_t{0},
      al_len(seq),
      xext::x509_default_limits(),
      true
    ));
    if (false) {
      return xext::x509extensions_basic_constraints(ex);
    }
    if (false) {
      return std::nullopt;
    }
    return std::nullopt;
  } else {
    return x509_bc_probe(al_tail(bytes), al_cons(al_bytes_byte(al_head(bytes)), acc));
  }
}

/// A CA certificate stub valid from nb through na, for validity-window checks.
// local
[[nodiscard]] X509Certificate x509_window_cert(int64_t nb, int64_t na) {
  return make_x509certificate(
    "",
    "",
    al_sym("none"),
    "",
    "",
    "",
    nb,
    na,
    "",
    nullptr,
    nullptr,
    nullptr,
    true,
    int64_t{-1},
    nullptr,
    nullptr,
    nullptr,
    true,
    make_x509publickey(al_sym("none"), "", int64_t{0}),
    true
  );
}

/// Regression checks for strict BasicConstraints DER, RFC 6125 DNS identities, dotted-quad IPv6 literals and the
/// certificate validity window under the trailing epoch clock.
[[nodiscard]] bool x509_self_check() {
  const auto empty = x509_bc_probe(std::vector<int64_t>{int64_t{48}, int64_t{0}}, {});
  const auto ca = x509_bc_probe(
    std::vector<int64_t>{int64_t{48}, int64_t{3}, int64_t{1}, int64_t{1}, int64_t{255}},
    {}
  );
  const auto ca0 = x509_bc_probe(
    std::vector<int64_t>{
      int64_t{48},
      int64_t{6},
      int64_t{1},
      int64_t{1},
      int64_t{255},
      int64_t{2},
      int64_t{1},
      int64_t{0},
    },
    {}
  );
  const auto v6 = parse_ip_literal("::ffff:127.0.0.1");
  return ((!al_is_null(empty)) &&
    (!al_truthy(xext::basicconstraints_ca_p(empty))) &&
    (!al_truthy(xext::basicconstraints_has_path_len_p(empty))) &&
    (!al_is_null(ca)) &&
    al_truthy(xext::basicconstraints_ca_p(ca)) &&
    (!al_truthy(xext::basicconstraints_has_path_len_p(ca))) &&
    (!al_is_null(ca0)) &&
    al_truthy(xext::basicconstraints_ca_p(ca0)) &&
    al_truthy(xext::basicconstraints_has_path_len_p(ca0)) &&
    (xext::basicconstraints_path_len(ca0) == int64_t{0}) &&
    al_is_null(x509_bc_probe(
      std::vector<int64_t>{int64_t{48}, int64_t{2}, int64_t{255}, int64_t{255}},
      {}
    )) &&
    al_is_null(x509_bc_probe(
      std::vector<int64_t>{int64_t{48}, int64_t{3}, int64_t{1}, int64_t{1}, int64_t{1}},
      {}
    )) &&
    al_is_null(x509_bc_probe(
      std::vector<int64_t>{
        int64_t{48},
        int64_t{4},
        int64_t{1},
        int64_t{2},
        int64_t{255},
        int64_t{255},
      },
      {}
    )) &&
    al_is_null(x509_bc_probe(
      std::vector<int64_t>{
        int64_t{48},
        int64_t{5},
        int64_t{1},
        int64_t{1},
        int64_t{255},
        int64_t{255},
        int64_t{255},
      },
      {}
    )) &&
    al_is_null(x509_bc_probe(
      std::vector<int64_t>{
        int64_t{48},
        int64_t{8},
        int64_t{1},
        int64_t{1},
        int64_t{255},
        int64_t{2},
        int64_t{1},
        int64_t{0},
        int64_t{5},
        int64_t{0},
      },
      {}
    )) &&
    al_is_null(x509_bc_probe(
      std::vector<int64_t>{int64_t{48}, int64_t{3}, int64_t{4}, int64_t{1}, int64_t{0}},
      {}
    )) &&
    (!(al_truthy(xext::x509_match_hostname("*.com.", "bank.com.")))) &&
    (!(al_truthy(xext::x509_match_hostname("*.com", "bank.com")))) &&
    (!(al_truthy(xext::x509_match_hostname("*..com", "a..com")))) &&
    (!(al_truthy(xext::x509_match_hostname("*.*.com", "a.b.com")))) &&
    (!(al_truthy(xext::x509_match_hostname("127.0.0.1.", "127.0.0.1.")))) &&
    (!(al_truthy(xext::x509_match_hostname("www.example.com", "www.example.com..")))) &&
    al_truthy(xext::x509_match_hostname("www.example.com", "www.example.com.")) &&
    al_truthy(xext::x509_match_hostname("*.example.com.", "a.example.com")) &&
    (!al_is_null(v6)) &&
    al_equal(v6, parse_ip_literal("0:0:0:0:0:ffff:7f00:1")) &&
    (!al_is_null(parse_ip_literal("[::1.2.3.4]"))) &&
    al_equal(parse_ip_literal("[::1.2.3.4]"), parse_ip_literal("::102:304")) &&
    al_is_null(parse_ip_literal("::ffff:127.0.0.256")) &&
    al_is_null(parse_ip_literal("1:2:3:4:5:6:7:1.2.3.4")) &&
    al_is_null(parse_ip_literal("::ffff:1.2.3.4:5")) &&
    al_is_null(parse_ip_literal("[1.2.3.4]")) &&
    x509_issuer_valid(x509_window_cert(int64_t{1001}, int64_t{2000}), int64_t{1000}) &&
    (!(x509_issuer_valid(x509_window_cert(int64_t{1002}, int64_t{2000}), int64_t{1000}))) &&
    x509_issuer_valid(x509_window_cert(int64_t{0}, int64_t{1000}), int64_t{1000}) &&
    (!(x509_issuer_valid(x509_window_cert(int64_t{0}, int64_t{999}), int64_t{1000}))));
}

/// Parse a decimal integer beginning at off, stopping at the first nondigit.
[[nodiscard]] int64_t decimal_at(std::string s, int64_t off, int64_t v) {
  if (off >= al_len(s)) {
    return v;
  } else {
    const auto c = al_at(s, off);
    if ((c >= int64_t{48}) && (c <= int64_t{57})) {
      return decimal_at(
        s,
        al_fx_add(off, int64_t{1}),
        al_fx_add(al_fx_mul(v, int64_t{10}), al_fx_sub(c, int64_t{48}))
      );
    } else {
      return v;
    }
  }
}

/// Obtain current Unix epoch seconds via CLOCK_REALTIME (Linux vDSO under --acr, clock_gettime / OS PAL elsewhere);
/// returns -1 on error so certificate and ticket validity checks fail closed.
// effects: !io
[[nodiscard]] int64_t x509_now_seconds() {
  return al_sys_wall_seconds();
}

/// Whole seconds of slack for cross-process certificate issuance within the same clock tick.
// local
[[nodiscard]] int64_t x509_clock_slack() {
  return int64_t{1};
}

/// Return t if now is a valid non-negative Unix timestamp and cert's validity period contains [now, now + slack]
/// (notAfter keeps the strict lower bound). Negative clock error sentinel (-1) fails closed even for notBefore == 0.
[[nodiscard]] bool x509_time_valid(X509Certificate cert, int64_t now) {
  return ((now >= int64_t{0}) &&
    (al_fx_add(now, x509_clock_slack()) >= cert.not_before) &&
    (now <= cert.not_after));
}

/// Require current validity and CA/keyCertSign constraints for an issuing certificate.
// local
[[nodiscard]] bool x509_issuer_valid(X509Certificate cert, int64_t now) {
  return (x509_time_valid(cert, now) &&
    al_truthy(cert.is_ca) &&
    ((!al_truthy(cert.key_usage_present)) || al_truthy(cert.key_cert_sign)));
}

/// Signature verifications one chain validation may spend in total (matching Go's crypto/x509 budget).
/// Colliding CA candidates would otherwise make path building factorial in the chain length.
[[nodiscard]] int64_t x509_max_sig_checks() {
  return int64_t{100};
}

/// Signature-free issuer preconditions: name chaining, validity, CA role and pathLenConstraint.
[[nodiscard]] bool x509_issuer_eligible(X509Certificate cert, X509Certificate issuer, int64_t now, int64_t ca_below) {
  return (al_equal(cert.issuer, issuer.subject) &&
    x509_issuer_valid(issuer, now) &&
    ((issuer.path_len < int64_t{0}) || (ca_below <= issuer.path_len)));
}

/// EKU permits purpose: clientAuth when client-auth, else serverAuth (both hold when EKU is absent).
[[nodiscard]] bool x509_eku_permits(X509Certificate cert, bool client_auth) {
  if (client_auth) {
    return al_truthy(cert.eku_client_auth);
  } else {
    return al_truthy(cert.eku_server_auth);
  }
}

/// Drop every intermediate whose DER equals used, so a path never revisits a certificate.
[[nodiscard]] std::vector<X509Certificate> x509_without(std::vector<X509Certificate> certs, X509Certificate used, std::vector<X509Certificate> acc) {
  if (al_list_empty(certs)) {
    return al_reverse(acc);
  } else if (al_equal(al_head(certs).der, used.der)) {
    return x509_without(al_tail(certs), used, acc);
  } else {
    return x509_without(al_tail(certs), used, al_cons(al_head(certs), acc));
  }
}

/// Require leaf digitalSignature when keyUsage is present and the purpose EKU when EKU is present.
[[nodiscard]] bool x509_leaf_usage_ok(X509Certificate cert, bool client_auth) {
  return (((!al_truthy(cert.key_usage_present)) || al_truthy(cert.digital_signature)) &&
    x509_eku_permits(cert, client_auth));
}

/// Parse all certificates in a DER list, failing closed if any is malformed.
[[nodiscard]] std::optional<std::vector<X509Certificate>> x509_parse_list(std::vector<std::string> ders, std::vector<X509Certificate> acc) {
  if (al_list_empty(ders)) {
    return al_reverse(acc);
  } else {
    const auto cert = x509_parse_certificate(al_head(ders));
    if (al_is_null(cert)) {
      return std::nullopt;
    } else {
      return x509_parse_list(al_tail(ders), al_cons(cert, acc));
    }
  }
}

/// Parse usable anchors from a heterogeneous system bundle, skipping unsupported algorithms.
[[nodiscard]] std::vector<X509Certificate> x509_parse_roots(std::vector<std::string> ders, std::vector<X509Certificate> acc) {
  if (al_list_empty(ders)) {
    return al_reverse(acc);
  } else {
    const auto cert = x509_parse_certificate(al_head(ders));
    return x509_parse_roots(
      al_tail(ders),
      al_if(al_is_null(cert), [&]() { return acc; }, [&]() { return al_cons(cert, acc); })
    );
  }
}

/// Read a CA argument as inline PEM when marked, empty string as empty, otherwise as a filesystem path.
// effects: !fs-ro
[[nodiscard]] std::string x509_load_ca_argument(std::string pem_or_path) {
  if (al_len(pem_or_path) == int64_t{0}) {
    return "";
  } else if (al_string_find(pem_or_path, "-----BEGIN CERTIFICATE-----", int64_t{0}) >= int64_t{0}) {
    return pem_or_path;
  } else {
    return al_read_file(pem_or_path);
  }
}

/// Check each CertificateEntry length without treating the chain as PKI trust. This client requests
/// no status_request or SCT, so any CertificateEntry extension is unsolicited and rejected (RFC 8446 4.4.2).
// local
[[nodiscard]] bool tls_cert_entries_ok(std::string msg, int64_t i, int64_t end) {
  if (i == end) {
    return true;
  } else if (al_fx_add(i, int64_t{5}) > end) {
    return false;
  } else {
    const auto n = u24_be_at(msg, i);
    const auto ext = al_fx_add(al_fx_add(i, int64_t{3}), n);
    const auto off = al_fx_add(ext, int64_t{2});
    return ((n > int64_t{0}) &&
      (off <= end) &&
      (u16_be_at(msg, ext) == int64_t{0}) &&
      tls_cert_entries_ok(msg, off, end));
  }
}

/// Extract leaf DER only from a well-framed server Certificate with an empty request context.
[[nodiscard]] std::optional<std::string> tls_extract_leaf_cert(std::string msg) {
  const auto n = al_len(msg);
  if ((n >= int64_t{14}) &&
    (al_at_c<4>(msg) == int64_t{0}) &&
    (u24_be_at(msg, int64_t{5}) == al_fx_sub(n, int64_t{8})) &&
    tls_cert_entries_ok(msg, int64_t{8}, n)) {
    return al_sub(msg, int64_t{11}, al_fx_add(int64_t{11}, u24_be_at(msg, int64_t{8})));
  } else {
    return std::nullopt;
  }
}

/// Collect every DER certificate from a validated TLS Certificate list.
// local
[[nodiscard]] std::vector<std::string> tls_cert_list_loop(std::string msg, int64_t i, int64_t end, std::vector<std::string> acc) {
  if (i == end) {
    return al_reverse(acc);
  } else {
    const auto n = u24_be_at(msg, i);
    const auto cert_end = al_fx_add(al_fx_add(i, int64_t{3}), n);
    const auto next = al_fx_add(al_fx_add(cert_end, int64_t{2}), u16_be_at(msg, cert_end));
    return tls_cert_list_loop(
      msg,
      next,
      end,
      al_cons(al_sub(msg, al_fx_add(i, int64_t{3}), cert_end), acc)
    );
  }
}

/// Extract a complete, nonempty DER chain from a framed TLS Certificate message.
[[nodiscard]] std::optional<std::vector<std::string>> tls_extract_cert_chain(std::string msg) {
  const auto n = al_len(msg);
  if ((n >= int64_t{14}) &&
    (al_at_c<4>(msg) == int64_t{0}) &&
    (u24_be_at(msg, int64_t{5}) == al_fx_sub(n, int64_t{8})) &&
    tls_cert_entries_ok(msg, int64_t{8}, n)) {
    const auto out = tls_cert_list_loop(msg, int64_t{8}, n, {});
    if (al_list_empty(out)) {
      return std::nullopt;
    } else {
      return out;
    }
  } else {
    return std::nullopt;
  }
}

}  // namespace acr_tls_asn1


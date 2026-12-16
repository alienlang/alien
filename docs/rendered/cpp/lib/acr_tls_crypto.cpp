// [Alien pure view (cpp) | 70 fns, 2 structs | 0 effectful]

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
template <typename A, typename B> inline auto al_mod(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    const int64_t x = static_cast<int64_t>(a), y = static_cast<int64_t>(b);
    if (y == 0) throw std::runtime_error("modulo by zero");
    if (x == (-9223372036854775807LL - 1) && y == -1) return int64_t{0};
    const int64_t m = x % y;
    return (m != 0 && ((m < 0) != (y < 0))) ? (m + y) : m;
  } else { (void)a; (void)b; return AlVal{}; }
}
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
template <typename A, typename B> inline auto al_fx_mul(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) * static_cast<uint64_t>(static_cast<int64_t>(b)));
  } else { return AlVal(a) * AlVal(b); }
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
[[noreturn]] inline AlVal al_big_int(const char* s) { throw std::overflow_error(std::string("Alien integer literal ") + s + " exceeds the C++20 view's 64-bit range"); }
inline std::string al_sha256(const std::string&) { return std::string(32, '\0'); }
inline std::string al_hmac_sha256(const std::string&, const std::string&) { return std::string(32, '\0'); }
inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }
inline int64_t al_bytes_u32_at(const std::string& s, int64_t i) {
  if (i < 0 || static_cast<std::size_t>(i) + 4 > s.size()) return 0;
  const auto k = static_cast<std::size_t>(i);
  return static_cast<int64_t>(static_cast<uint32_t>(static_cast<unsigned char>(s[k])) |
    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 1])) << 8) |
    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 2])) << 16) |
    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 3])) << 24));
}
inline std::string al_bytes_u64(int64_t) { return std::string(8, '\0'); }

namespace acr_tls_crypto {

// export: bytes-ct-eq, ascii-lower-byte, bytes-xor, bytes-u16-be, bytes-u24-be, bytes-u32-be, word64, make-word64, word64-hi, word64-lo, word64-be, u16-be-at, u24-be-at, decimal-to-le32, le32-decimal, u32, zero-bytes, tls-cipher-key-len, tls-cipher-hash-len, tls-hash, tls-th, tls-hmac, tls-traffic-key, tls-traffic-iv, tls-key-cipher, hkdf-extract-impl, hkdf-expand-impl, hkdf-expand-label-impl, derive-secret-impl, zero-key, hkdf-extract-h, hkdf-expand-label-h, derive-secret-h, sha384-impl, hmac-sha384-impl, tls13-derive-hs-secrets, tls13-derive-app-secrets, tls13-finished-verify, word64-add, sha512-impl, ed-expand-secret, ed-hash-to-scalar, p256-decode-public, ecdsa-p256-verify-impl, p256-scalar-ok, ecdsa-p256-public-key-impl, ecdsa-p256-sign-impl, mgf1-h, mgf1-sha256, rsa-pss-sha256-verify-impl, rsa-pkcs1-sha256-verify-impl, der-wrap, der-seq, der-bitstring, ed25519-oid, p256point

// using namespace crypto_scalar25519  (import crypto_scalar25519)
// namespace r = result  (import result)
// namespace x509c = x509_crypto  (import x509_crypto)

/// Represent an unsigned 64-bit word as two independent fixnum lanes.
struct Word64 {
  int64_t hi;
  int64_t lo;
};

[[nodiscard]] inline Word64 make_word64(int64_t hi, int64_t lo) {
  return Word64{std::move(hi), std::move(lo)};
}

/// Jacobian P-256 point. Decimal coordinates keep BigInts out of typed fields: each function parses the coordinates
/// it needs into local exact integers and binds the field prime p (115792...) or the group order n locally.
struct P256Point {
  std::string x;
  std::string y;
  std::string z;
};

[[nodiscard]] inline P256Point make_p256point(std::string x, std::string y, std::string z) {
  return P256Point{std::move(x), std::move(y), std::move(z)};
}

struct Word64;
struct P256Point;
[[nodiscard]] std::string hkdf_expand_label_h(int64_t hl, std::string secret, std::string label, std::string context, int64_t length);
[[nodiscard]] std::string sha384_impl(std::string msg);
[[nodiscard]] std::string hmac_sha384_impl(std::string key, std::string msg);
[[nodiscard]] bool rsa_pkcs_padding_ok(std::string em, int64_t i, int64_t end);
[[nodiscard]] std::string der_wrap(int64_t tag, std::string content);
[[nodiscard]] std::string der_seq(std::string content);

/// Accumulate differences in four lanes where possible; the trip count depends only on length.
// local
[[nodiscard]] bool bytes_ct_eq_loop(std::string a, std::string b, int64_t i, int64_t n, int64_t diff) {
  if (i >= n) {
    return (diff == int64_t{0});
  } else if (al_fx_add(i, int64_t{4}) <= n) {
    return bytes_ct_eq_loop(
      a,
      b,
      al_fx_add(i, int64_t{4}),
      n,
      (diff | (al_bytes_u32_at(a, i) ^ al_bytes_u32_at(b, i)))
    );
  } else {
    return bytes_ct_eq_loop(
      a,
      b,
      al_fx_add(i, int64_t{1}),
      n,
      (diff | (al_at(a, i) ^ al_at(b, i)))
    );
  }
}

/// Constant-time byte-string equality comparison for MAC/Finished verification.
[[nodiscard]] bool bytes_ct_eq(std::string a, std::string b) {
  const auto na = al_len(a);
  const auto nb = al_len(b);
  if (!(na == nb)) {
    return false;
  } else {
    return bytes_ct_eq_loop(a, b, int64_t{0}, na, int64_t{0});
  }
}

/// Lowercase one ASCII byte while leaving nonletters unchanged.
[[nodiscard]] int64_t ascii_lower_byte(int64_t c) {
  if ((c >= int64_t{65}) && (c <= int64_t{90})) {
    return al_fx_add(c, int64_t{32});
  } else {
    return c;
  }
}

/// XOR equal-length byte strings into sb without secret-indexed table lookups.
// local
// !unique: sb: !strbuf
[[nodiscard]] std::string bytes_xor_loop(std::string a, std::string b, int64_t i, int64_t n, Strbuf sb) {
  if (i >= n) {
    return strbuf_to_str(sb);
  } else {
    return bytes_xor_loop(
      a,
      b,
      al_fx_add(i, int64_t{1}),
      n,
      strbuf_push_byte_bang(sb, (al_at(a, i) ^ al_at(b, i)))
    );
  }
}

/// XOR equal-length byte strings for the per-record nonce.
[[nodiscard]] std::string bytes_xor(std::string a, std::string b) {
  const auto n = al_len(a);
  return bytes_xor_loop(a, b, int64_t{0}, n, strbuf_new(n));
}

/// Encode 16-bit big-endian.
[[nodiscard]] std::string bytes_u16_be(int64_t v) {
  return al_cat(al_bytes_byte((al_shr(v, int64_t{8}) & int64_t{255})), al_bytes_byte((v & int64_t{255})));
}

/// Encode 24-bit big-endian.
[[nodiscard]] std::string bytes_u24_be(int64_t v) {
  return al_cat(al_bytes_byte((al_shr(v, int64_t{16}) & int64_t{255})), al_bytes_byte((al_shr(v, int64_t{8}) & int64_t{255})), al_bytes_byte((v & int64_t{255})));
}

/// Serialize an unsigned 32-bit word without shifting BigInts.
[[nodiscard]] std::string bytes_u32_be(int64_t v) {
  return al_cat(al_bytes_byte(al_shr(v, int64_t{24})), al_bytes_byte(al_shr(v, int64_t{16})), al_bytes_byte(al_shr(v, int64_t{8})), al_bytes_byte(v));
}

/// Serialize the two lanes most-significant first, including values beyond the fixnum range.
[[nodiscard]] std::string word64_be(Word64 v) {
  return al_cat(bytes_u32_be(v.hi), bytes_u32_be(v.lo));
}

/// Read 16-bit big-endian from string.
[[nodiscard]] int64_t u16_be_at(std::string s, int64_t i) {
  return bytes_u16be_at(s, i);
}

/// Read 24-bit big-endian from string.
[[nodiscard]] int64_t u24_be_at(std::string s, int64_t i) {
  return (al_shl(al_at(s, i), int64_t{16}) | (al_shl(al_at(s, al_fx_add(i, int64_t{1})), int64_t{8}) | al_at(s, al_fx_add(i, int64_t{2}))));
}

/// Encode the exact integer written in decimal text as 32 little-endian bytes, for public constants in self-checks
/// (strict typing has no BigInt type; secret Ed25519 scalars use crypto_scalar25519 instead).
[[nodiscard]] std::string decimal_to_le32(std::string dec) {
  const auto number = al_int(dec);
  const auto radix = al_big_int("18446744073709551616");
  const auto hi = al_div(number, radix);
  const auto hi2 = al_div(hi, radix);
  return al_cat(al_bytes_u64(al_mod(number, radix)), al_bytes_u64(al_mod(hi, radix)), al_bytes_u64(al_mod(hi2, radix)), al_bytes_u64(al_div(hi2, radix)));
}

/// Decode four exact little-endian words as decimal text, without introducing a fixnum guard on the value.
[[nodiscard]] std::string le32_decimal(std::string input) {
  const auto radix = al_big_int("18446744073709551616");
  return al_str((bytes_u64_at(input, int64_t{0}) + (radix * (bytes_u64_at(input, int64_t{8}) + (radix * (bytes_u64_at(input, int64_t{16}) + (radix * bytes_u64_at(input, int64_t{24}))))))));
}

/// Mask a fixnum to the low 32 bits.
[[nodiscard]] int64_t u32(int64_t x) {
  return (x & int64_t{4294967295LL});
}

/// Fill n zero bytes into an exact-sized affine strbuf (CT-clean, zero bytes-u64 or sub calls).
// local
// !unique: sb: !strbuf
[[nodiscard]] std::string zero_bytes_loop(int64_t n, Strbuf sb) {
  if (n <= int64_t{0}) {
    return strbuf_to_str(sb);
  } else if (n >= int64_t{4}) {
    return zero_bytes_loop(al_fx_sub(n, int64_t{4}), strbuf_push_u32_bang(sb, int64_t{0}));
  } else {
    return zero_bytes_loop(al_fx_sub(n, int64_t{1}), strbuf_push_byte_bang(sb, int64_t{0}));
  }
}

/// Build the zero padding bytes needed by HKDF, SHA-512 and AEAD.
[[nodiscard]] std::string zero_bytes(int64_t n) {
  if (n <= int64_t{0}) {
    return "";
  } else {
    return zero_bytes_loop(n, strbuf_new(n));
  }
}

/// AEAD key length of a supported TLS 1.3 suite: 16 for TLS_AES_128_GCM_SHA256 (0x1301), else 32
/// (TLS_AES_256_GCM_SHA384 0x1302 and TLS_CHACHA20_POLY1305_SHA256 0x1303).
[[nodiscard]] int64_t tls_cipher_key_len(int64_t cipher) {
  if (cipher == int64_t{4865}) {
    return int64_t{16};
  } else {
    return int64_t{32};
  }
}

/// Hash.length of a suite's transcript hash and HKDF: 48 for TLS_AES_256_GCM_SHA384 (0x1302), else 32.
[[nodiscard]] int64_t tls_cipher_hash_len(int64_t cipher) {
  if (cipher == int64_t{4866}) {
    return int64_t{48};
  } else {
    return int64_t{32};
  }
}

/// Hash msg with SHA-384 when hl is 48 and SHA-256 otherwise.
[[nodiscard]] std::string tls_hash(int64_t hl, std::string msg) {
  if (hl == int64_t{48}) {
    return sha384_impl(msg);
  } else {
    return al_sha256(msg);
  }
}

/// Transcript-Hash(msgs) under the negotiated suite's hash.
[[nodiscard]] std::string tls_th(int64_t cipher, std::string msgs) {
  return tls_hash(tls_cipher_hash_len(cipher), msgs);
}

/// HMAC with SHA-384 when hl is 48 and SHA-256 otherwise.
[[nodiscard]] std::string tls_hmac(int64_t hl, std::string key, std::string msg) {
  if (hl == int64_t{48}) {
    return hmac_sha384_impl(key, msg);
  } else {
    return al_hmac_sha256(key, msg);
  }
}

/// Record protection key from a traffic secret. An AES-256-GCM key carries one trailing 0x02 suite byte
/// (33 bytes), so record sealing and the RFC 8446 5.5 budget dispatch on key length alone:
/// 16 AES-128-GCM, 32 ChaCha20-Poly1305, 33 AES-256-GCM.
[[nodiscard]] std::string tls_traffic_key(int64_t cipher, std::string secret) {
  const auto k = hkdf_expand_label_h(
    tls_cipher_hash_len(cipher),
    secret,
    "key",
    "",
    tls_cipher_key_len(cipher)
  );
  if (cipher == int64_t{4866}) {
    return al_cat(k, al_bytes_byte(int64_t{2}));
  } else {
    return k;
  }
}

/// Record protection IV (12 bytes) from a traffic secret under the suite's hash.
[[nodiscard]] std::string tls_traffic_iv(int64_t cipher, std::string secret) {
  return hkdf_expand_label_h(tls_cipher_hash_len(cipher), secret, "iv", "", int64_t{12});
}

/// Suite of a record key as tls-traffic-key builds it: 16 bytes 0x1301, 33 bytes 0x1302, else 0x1303.
[[nodiscard]] int64_t tls_key_cipher(std::string key) {
  if (al_len(key) == int64_t{16}) {
    return int64_t{4865};
  } else if (al_len(key) == int64_t{33}) {
    return int64_t{4866};
  } else {
    return int64_t{4867};
  }
}

/// HKDF-Extract(salt, ikm) = HMAC-Hash(salt, ikm) with the hl-byte hash.
[[nodiscard]] std::string hkdf_extract_h(int64_t hl, std::string salt, std::string ikm) {
  return tls_hmac(hl, salt, ikm);
}

/// HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm).
[[nodiscard]] std::string hkdf_extract_impl(std::string salt, std::string ikm) {
  return al_hmac_sha256(salt, ikm);
}

/// Derive HKDF blocks with a one-byte counter into an exact-sized affine strbuf (zero 1-byte sub interning).
// local
// !unique: sb: !strbuf
[[nodiscard]] std::string hkdf_expand_loop(int64_t hl, int64_t bsz, std::string prk, std::string info, int64_t n, int64_t done, int64_t i, std::string prev, Strbuf sb) {
  if (done >= n) {
    return strbuf_to_str(sb);
  } else {
    const Strbuf mb = strbuf_new(al_fx_add(al_fx_add(al_len(prev), al_len(info)), int64_t{1})); // !unique
    const Strbuf mb_2 = strbuf_push_str_bang(mb, prev); // !unique
    const Strbuf mb_3 = strbuf_push_str_bang(mb_2, info); // !unique
    const Strbuf mb_4 = strbuf_push_byte_bang(mb_3, i); // !unique
    const auto block = tls_hmac(hl, prk, strbuf_to_str(mb_4));
    const auto rem = al_fx_sub(n, done);
    if (rem >= bsz) {
      const Strbuf sb1 = strbuf_push_str_bang(sb, block); // !unique
      return hkdf_expand_loop(
        hl,
        bsz,
        prk,
        info,
        n,
        al_fx_add(done, bsz),
        al_fx_add(i, int64_t{1}),
        block,
        sb1
      );
    } else {
      const Strbuf sb1 = strbuf_push_slice_bang(sb, block, int64_t{0}, rem); // !unique
      return strbuf_to_str(sb1);
    }
  }
}

/// Expand up to 255 hash blocks as required by RFC 5869 (stack-only native path for SHA-256, CT strbuf for SHA-384).
// local
[[nodiscard]] std::string hkdf_expand_h(int64_t hl, std::string prk, std::string info, int64_t length) {
  if (!((hl == int64_t{32}) || (hl == int64_t{48}))) {
    throw std::runtime_error(al_str("Invalid HKDF hash length"));
  } else if ((length < int64_t{0}) || (length > al_fx_mul(int64_t{255}, hl))) {
    throw std::runtime_error(al_str("Invalid HKDF output length"));
  } else if (hl == int64_t{32}) {
    return bytes_hkdf_sha256_expand(prk, info, length);
  } else {
    return hkdf_expand_loop(
      hl,
      hl,
      prk,
      info,
      length,
      int64_t{0},
      int64_t{1},
      "",
      strbuf_new(length)
    );
  }
}

/// Expand up to 255 SHA-256 blocks as required by RFC 5869 (stack-only native kernel).
[[nodiscard]] std::string hkdf_expand_impl(std::string prk, std::string info, int64_t length) {
  if ((length < int64_t{0}) || (length > int64_t{8160})) {
    throw std::runtime_error(al_str("Invalid HKDF output length"));
  } else {
    return bytes_hkdf_sha256_expand(prk, info, length);
  }
}

/// Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding, with the hl-byte hash.
[[nodiscard]] std::string hkdf_expand_label_h(int64_t hl, std::string secret, std::string label, std::string context, int64_t length) {
  if (!((hl == int64_t{32}) || (hl == int64_t{48}))) {
    throw std::runtime_error(al_str("Invalid HKDF hash length"));
  } else if (al_equal(label, "") ||
    (al_len(label) > int64_t{249}) ||
    (al_len(context) > int64_t{255}) ||
    (length < int64_t{0}) ||
    (length > al_fx_mul(int64_t{255}, hl))) {
    throw std::runtime_error(al_str("Invalid TLS HKDF label or length"));
  } else if (hl == int64_t{32}) {
    return bytes_hkdf_sha256_expand_label(secret, label, context, length);
  } else {
    const auto tls_label = al_cat("tls13 ", label);
    const Strbuf ib = strbuf_new(al_fx_add(int64_t{4}, al_fx_add(al_len(tls_label), al_len(context)))); // !unique
    const Strbuf ib_2 = strbuf_push_byte_bang(ib, (al_shr(length, int64_t{8}) & int64_t{255})); // !unique
    const Strbuf ib_3 = strbuf_push_byte_bang(ib_2, (length & int64_t{255})); // !unique
    const Strbuf ib_4 = strbuf_push_byte_bang(ib_3, al_len(tls_label)); // !unique
    const Strbuf ib_5 = strbuf_push_str_bang(ib_4, tls_label); // !unique
    const Strbuf ib_6 = strbuf_push_byte_bang(ib_5, al_len(context)); // !unique
    const Strbuf ib_7 = strbuf_push_str_bang(ib_6, context); // !unique
    return hkdf_expand_h(hl, secret, strbuf_to_str(ib_7), length);
  }
}

/// Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding (SHA-256, zero intermediate allocs).
[[nodiscard]] std::string hkdf_expand_label_impl(std::string secret, std::string label, std::string context, int64_t length) {
  if (al_equal(label, "") ||
    (al_len(label) > int64_t{249}) ||
    (al_len(context) > int64_t{255}) ||
    (length < int64_t{0}) ||
    (length > int64_t{8160})) {
    throw std::runtime_error(al_str("Invalid TLS HKDF label or length"));
  } else {
    return bytes_hkdf_sha256_expand_label(secret, label, context, length);
  }
}

/// Derive-Secret(secret, label, messages) for the hl-byte hash.
[[nodiscard]] std::string derive_secret_h(int64_t hl, std::string secret, std::string label, std::string messages) {
  return hkdf_expand_label_h(hl, secret, label, tls_hash(hl, messages), hl);
}

/// Derive-Secret for TLS 1.3 key schedule.
[[nodiscard]] std::string derive_secret_impl(std::string secret, std::string label, std::string messages) {
  return derive_secret_h(int64_t{32}, secret, label, messages);
}

/// 32 zero bytes for HKDF inputs.
[[nodiscard]] std::string zero_key() {
  return zero_bytes(int64_t{32});
}

/// Derive TLS 1.3 handshake secrets; key-len is the suite AEAD key size (16 AES-128-GCM, 32 ChaCha20).
[[nodiscard]] std::unordered_map<AlSym, std::string> tls13_derive_hs_secrets(std::string shared_secret, std::string hello_hash, int64_t key_len) {
  const auto early_secret = hkdf_extract_impl(zero_key(), zero_key());
  const auto derived = derive_secret_impl(early_secret, "derived", "");
  const auto hs_secret = hkdf_extract_impl(derived, shared_secret);
  const auto c_hs = hkdf_expand_label_impl(hs_secret, "c hs traffic", hello_hash, int64_t{32});
  const auto s_hs = hkdf_expand_label_impl(hs_secret, "s hs traffic", hello_hash, int64_t{32});
  const auto c_key = hkdf_expand_label_impl(c_hs, "key", "", key_len);
  const auto c_iv = hkdf_expand_label_impl(c_hs, "iv", "", int64_t{12});
  const auto s_key = hkdf_expand_label_impl(s_hs, "key", "", key_len);
  const auto s_iv = hkdf_expand_label_impl(s_hs, "iv", "", int64_t{12});
  return AlMap{
    {al_sym("hs-secret"), hs_secret},
    {al_sym("c-hs"), c_hs},
    {al_sym("s-hs"), s_hs},
    {al_sym("c-key"), c_key},
    {al_sym("c-iv"), c_iv},
    {al_sym("s-key"), s_key},
    {al_sym("s-iv"), s_iv},
  };
}

/// Derive TLS 1.3 application secrets and record keys of cipher from the hash through server Finished.
[[nodiscard]] std::unordered_map<AlSym, std::string> tls13_derive_app_secrets(std::string hs_secret, std::string full_hash, int64_t cipher) {
  const auto hl = tls_cipher_hash_len(cipher);
  const auto derived = derive_secret_h(hl, hs_secret, "derived", "");
  const auto master = hkdf_extract_h(hl, derived, zero_bytes(hl));
  const auto c_ap = hkdf_expand_label_h(hl, master, "c ap traffic", full_hash, hl);
  const auto s_ap = hkdf_expand_label_h(hl, master, "s ap traffic", full_hash, hl);
  return AlMap{
    {al_sym("c-key"), tls_traffic_key(cipher, c_ap)},
    {al_sym("c-iv"), tls_traffic_iv(cipher, c_ap)},
    {al_sym("s-key"), tls_traffic_key(cipher, s_ap)},
    {al_sym("s-iv"), tls_traffic_iv(cipher, s_ap)},
    {al_sym("c-ap"), c_ap},
    {al_sym("s-ap"), s_ap},
  };
}

/// Compute Finished verify_data; a 48-byte base key is a SHA-384 traffic secret, any other a SHA-256 one.
[[nodiscard]] std::string tls13_finished_verify(std::string base_key, std::string th) {
  const auto hl = ((al_len(base_key) == int64_t{48}) ? int64_t{48} : int64_t{32});
  const auto fk = hkdf_expand_label_h(hl, base_key, "finished", "", hl);
  return tls_hmac(hl, fk, th);
}

/// Add two SHA-512 words, propagating the low-lane carry before truncating.
[[nodiscard]] Word64 word64_add(Word64 a, Word64 b) {
  const auto lo = al_fx_add(a.lo, b.lo);
  return make_word64(u32(al_fx_add(al_fx_add(a.hi, b.hi), al_shr(lo, int64_t{32}))), u32(lo));
}

/// Compute the raw, 64-byte SHA-512 digest (`bytes-sha512` runtime builtin).
[[nodiscard]] std::string sha512_impl(std::string msg) {
  return bytes_sha512(msg);
}

/// Compute the raw, 48-byte SHA-384 digest (`bytes-sha384` runtime builtin).
[[nodiscard]] std::string sha384_impl(std::string msg) {
  return bytes_sha384(msg);
}

/// XOR every byte of s[0..n) with the constant c without secret-indexed table lookups.
// local
// !unique: sb: !strbuf
[[nodiscard]] std::string xor_const_bytes(std::string s, int64_t c, int64_t i, int64_t n, Strbuf sb) {
  if (i >= n) {
    return strbuf_to_str(sb);
  } else {
    return xor_const_bytes(
      s,
      c,
      al_fx_add(i, int64_t{1}),
      n,
      strbuf_push_byte_bang(sb, (al_at(s, i) ^ c))
    );
  }
}

/// RFC 2104 / RFC 4231 HMAC-SHA384 (128-byte block; longer keys are hashed first).
[[nodiscard]] std::string hmac_sha384_impl(std::string key, std::string msg) {
  const auto k = al_if((al_len(key) > int64_t{128}), [&]() { return sha384_impl(key); }, [&]() { return key; });
  const auto kb = al_cat(k, zero_bytes(al_fx_sub(int64_t{128}, al_len(k))));
  return sha384_impl(al_cat(xor_const_bytes(kb, int64_t{92}, int64_t{0}, int64_t{128}, strbuf_new(int64_t{128})), sha384_impl(al_cat(xor_const_bytes(kb, int64_t{54}, int64_t{0}, int64_t{128}, strbuf_new(int64_t{128})), msg))));
}

/// Expand Ed25519 secret: returns (cons scalar prefix).
[[nodiscard]] std::pair<std::string, std::string> ed_expand_secret(std::string seed) {
  const auto h = sha512_impl(seed);
  const auto a_bytes = al_sub(h, int64_t{0}, int64_t{32});
  const auto b0 = (al_at_c<0>(a_bytes) & int64_t{248});
  const auto b31 = ((al_at_c<31>(a_bytes) & int64_t{63}) | int64_t{64});
  const auto a = al_cat(al_bytes_byte(b0), al_sub(a_bytes, int64_t{1}, int64_t{31}), al_bytes_byte(b31));
  return std::pair<std::string, std::string>{a, al_sub(h, int64_t{32}, int64_t{64})};
}

/// Reduce the 64-byte little-endian hash modulo the group order with the constant-time fixed-limb
/// crypto_scalar25519 reduction (no BigInt or decimal-string conversion of secret nonces).
[[nodiscard]] std::string ed_hash_to_scalar(std::string h) {
  return ed_reduce64_ct(h);
}

/// Return the P-256 identity point.
// local
[[nodiscard]] P256Point p256_infinity() {
  return make_p256point("0", "1", "0");
}

/// Double a Jacobian point using the a=-3 formulas from SEC 1.
// local
[[nodiscard]] P256Point p256_double(P256Point p) {
  const auto y = al_int(p.y);
  const auto z = al_int(p.z);
  if ((z == int64_t{0}) || (y == int64_t{0})) {
    return p256_infinity();
  } else {
    const auto pp = al_big_int("115792089210356248762697446949407573530086143415290314195533631308867097853951");
    const auto x = al_int(p.x);
    const auto yy = al_mod((y * y), pp);
    const auto yyyy = al_mod((yy * yy), pp);
    const auto zz = al_mod((z * z), pp);
    const auto s = al_mod((int64_t{4} * (x * yy)), pp);
    const auto m = al_mod((int64_t{3} * (al_mod((x - zz), pp) * al_mod((x + zz), pp))), pp);
    const auto nx = al_mod(((m * m) - (int64_t{2} * s)), pp);
    const auto ny = al_mod(((m * al_mod((s - nx), pp)) - (int64_t{8} * yyyy)), pp);
    const auto nz = al_mod((int64_t{2} * (y * z)), pp);
    return make_p256point(al_str(nx), al_str(ny), al_str(nz));
  }
}

/// Add two Jacobian points, handling identity, equality and opposite points explicitly.
// local
[[nodiscard]] P256Point p256_add(P256Point p, P256Point q) {
  const auto pz = al_int(p.z);
  const auto qz = al_int(q.z);
  if (pz == int64_t{0}) {
    return q;
  } else if (qz == int64_t{0}) {
    return p;
  } else {
    const auto pp = al_big_int("115792089210356248762697446949407573530086143415290314195533631308867097853951");
    const auto z1z1 = al_mod((pz * pz), pp);
    const auto z2z2 = al_mod((qz * qz), pp);
    const auto u1 = al_mod((al_int(p.x) * z2z2), pp);
    const auto u2 = al_mod((al_int(q.x) * z1z1), pp);
    const auto s1 = al_mod((al_int(p.y) * (qz * z2z2)), pp);
    const auto s2 = al_mod((al_int(q.y) * (pz * z1z1)), pp);
    if (u1 == u2) {
      if (s1 == s2) {
        return p256_double(p);
      } else {
        return p256_infinity();
      }
    } else {
      const auto h = al_mod((u2 - u1), pp);
      const auto r_2 = al_mod((s2 - s1), pp);
      const auto hh = al_mod((h * h), pp);
      const auto hhh = al_mod((h * hh), pp);
      const auto v = al_mod((u1 * hh), pp);
      const auto nx = al_mod((((r_2 * r_2) - hhh) - (int64_t{2} * v)), pp);
      const auto ny = al_mod(((r_2 * al_mod((v - nx), pp)) - (s1 * hhh)), pp);
      const auto nz = al_mod((h * (pz * qz)), pp);
      return make_p256point(al_str(nx), al_str(ny), al_str(nz));
    }
  }
}

/// Multiply a public P-256 point with double-and-add using a serialized scalar.
// local
[[nodiscard]] P256Point p256_mul_loop(std::string k_str, P256Point p, P256Point acc) {
  const auto k = al_int(k_str);
  if (k == int64_t{0}) {
    return acc;
  } else {
    return p256_mul_loop(
      al_str(al_div(k, int64_t{2})),
      p256_double(p),
      al_if((al_mod(k, int64_t{2}) == int64_t{1}), [&]() { return p256_add(acc, p); }, [&]() { return acc; })
    );
  }
}

/// Convert a non-infinity Jacobian x coordinate to serialized affine form.
// local
[[nodiscard]] std::string p256_affine_x(P256Point p) {
  const auto pp = al_big_int("115792089210356248762697446949407573530086143415290314195533631308867097853951");
  const auto zi = x509c::mod_pow(al_mod(al_int(p.z), pp), (pp - int64_t{2}), pp);
  const auto zi2 = al_mod((zi * zi), pp);
  return al_str(al_mod((al_int(p.x) * zi2), pp));
}

/// Validate and decode an uncompressed SEC1 P-256 public point.
[[nodiscard]] std::optional<P256Point> p256_decode_public(std::string wire) {
  if ((!(al_len(wire) == int64_t{65})) || (!(al_at_c<0>(wire) == int64_t{4}))) {
    return std::nullopt;
  } else {
    const auto pp = al_big_int("115792089210356248762697446949407573530086143415290314195533631308867097853951");
    const auto x = x509c::bytes_to_uint(al_sub(wire, int64_t{1}, int64_t{33}));
    const auto y = x509c::bytes_to_uint(al_sub(wire, int64_t{33}, int64_t{65}));
    if ((x >= pp) ||
      (y >= pp) ||
      (!(al_mod((y * y), pp) == al_mod(((((x * x) * x) - (int64_t{3} * x)) + al_big_int("41058363725152142129326129780047268409114441015993725554835256314039467401291")), pp)))) {
      return std::nullopt;
    } else {
      return make_p256point(al_str(x), al_str(y), "1");
    }
  }
}

/// Parse one canonical positive DER INTEGER and return its value and next offset.
// local
[[nodiscard]] std::optional<std::pair<std::string, int64_t>> der_positive_integer(std::string s, int64_t off, int64_t end) {
  if ((al_fx_add(off, int64_t{2}) > end) || (!(al_at(s, off) == int64_t{2}))) {
    return std::nullopt;
  } else {
    const auto n = al_at(s, al_fx_add(off, int64_t{1}));
    const auto start = al_fx_add(off, int64_t{2});
    const auto next = al_fx_add(start, n);
    if ((n == int64_t{0}) ||
      (n >= int64_t{128}) ||
      (next > end) ||
      (!((al_at(s, start) & int64_t{128}) == int64_t{0})) ||
      ((n > int64_t{1}) &&
        (al_at(s, start) == int64_t{0}) &&
        ((al_at(s, al_fx_add(start, int64_t{1})) & int64_t{128}) == int64_t{0}))) {
      return std::nullopt;
    } else {
      return al_cons(al_str(x509c::bytes_to_uint(al_sub(s, start, next))), next);
    }
  }
}

/// Parse a strict ECDSA-Sig-Value SEQUENCE containing exactly canonical r and s.
// local
[[nodiscard]] std::optional<std::pair<std::string, std::string>> ecdsa_der_rs(std::string sig) {
  if ((al_len(sig) < int64_t{6}) ||
    (!(al_at_c<0>(sig) == int64_t{48})) ||
    (!(al_at_c<1>(sig) == al_fx_sub(al_len(sig), int64_t{2}))) ||
    (al_len(sig) >= int64_t{128})) {
    return std::nullopt;
  } else {
    const auto r_2 = der_positive_integer(sig, int64_t{2}, al_len(sig));
    if (al_is_null(r_2)) {
      return std::nullopt;
    } else {
      const auto s = der_positive_integer(sig, al_tail(r_2), al_len(sig));
      if (al_is_null(s) || (!(al_tail(s) == al_len(sig)))) {
        return std::nullopt;
      } else {
        return al_cons(al_head(r_2), al_head(s));
      }
    }
  }
}

/// Verify ASN.1 DER ECDSA-P256-SHA256 with strict point, scalar and integer validation (n is the group order).
[[nodiscard]] bool ecdsa_p256_verify_impl(std::string public_key, std::string msg, std::string signature) {
  const auto q = p256_decode_public(public_key);
  const auto rs = ecdsa_der_rs(signature);
  if (al_is_null(q) || al_is_null(rs)) {
    return false;
  } else {
    const auto pn = al_big_int("115792089210356248762697446949407573529996955224135760342422259061068512044369");
    const auto r_2 = al_int(al_head(rs));
    const auto s = al_int(al_tail(rs));
    if ((r_2 <= int64_t{0}) || (r_2 >= pn) || (s <= int64_t{0}) || (s >= pn)) {
      return false;
    } else {
      const auto w = x509c::mod_pow(al_mod(s, pn), (pn - int64_t{2}), pn);
      const auto z = x509c::bytes_to_uint(al_sha256(msg));
      const auto u1 = al_mod((z * w), pn);
      const auto u2 = al_mod((r_2 * w), pn);
      const auto g = make_p256point(
        "48439561293906451759052585252797914202762949526041747995844080717082404635286",
        "36134250956749795798585127919587881956611106672985015071877198253568414405109",
        "1"
      );
      const auto rpoint = p256_add(
        p256_mul_loop(al_str(u1), g, p256_infinity()),
        p256_mul_loop(al_str(u2), (*q), p256_infinity())
      );
      return ((!(al_int(rpoint.z) == int64_t{0})) && (al_mod(al_int(p256_affine_x(rpoint)), pn) == r_2));
    }
  }
}

/// A usable P-256 private scalar is exactly 32 big-endian bytes encoding 1 <= d < n, checked branch-free on fixed
/// radix-2^52 limbs by x509_crypto (no BigInt conversion of the secret; only the accept bit is released).
[[nodiscard]] bool p256_scalar_ok(std::string d) {
  return al_truthy(x509c::p256_scalar_ok_p(d));
}

/// Derive the uncompressed SEC1 public point d*G for a 32-byte P-256 private key, or nil if d is out of range,
/// with the constant-time fixed-window Montgomery ladder of x509_crypto.
[[nodiscard]] std::optional<std::string> ecdsa_p256_public_key_impl(std::string private_key) {
  (void)(x509c::p256_public_key(private_key));
  if (false) {
    return pub;
  }
  if (false) {
    return std::nullopt;
  }
  return std::nullopt;
}

/// Minimal positive DER INTEGER for a 32-byte unsigned big-endian public value (zero bytes stripped from i).
// local
[[nodiscard]] std::string der_uint32_bytes(std::string v, int64_t i) {
  if ((i < int64_t{31}) && (al_at(v, i) == int64_t{0})) {
    return der_uint32_bytes(v, al_fx_add(i, int64_t{1}));
  } else if (al_at(v, i) >= int64_t{128}) {
    return der_wrap(int64_t{2}, al_cat(al_bytes_byte(int64_t{0}), al_sub(v, i, int64_t{32})));
  } else {
    return der_wrap(int64_t{2}, al_sub(v, i, int64_t{32}));
  }
}

/// Deterministic ECDSA-P256-SHA256 (RFC 6979) returning a DER signature, or nil for a private key outside
/// 1 <= d < n. The secret scalars d, k, k^-1 and s stay in x509_crypto fixed-limb Montgomery arithmetic.
[[nodiscard]] std::optional<std::string> ecdsa_p256_sign_impl(std::string private_key, std::string msg) {
  (void)(x509c::p256_sign(private_key, msg));
  if (false) {
    return der_seq(al_cat(der_uint32_bytes(al_head(rs), int64_t{0}), der_uint32_bytes(al_tail(rs), int64_t{0})));
  }
  if (false) {
    return std::nullopt;
  }
  return std::nullopt;
}

/// Expand RFC 8017 MGF1 blocks (hl=32 SHA-256 or hl=48 SHA-384) into an exact-sized affine strbuf (zero sub interning).
// local
// !unique: sb: !strbuf
[[nodiscard]] std::string mgf1_loop(int64_t hl, std::string seed, int64_t mask_len, int64_t done, int64_t counter, Strbuf sb) {
  if (done >= mask_len) {
    return strbuf_to_str(sb);
  } else {
    const Strbuf mb = strbuf_new(al_fx_add(al_len(seed), int64_t{4})); // !unique
    const Strbuf mb_2 = strbuf_push_str_bang(mb, seed); // !unique
    const Strbuf mb_3 = strbuf_push_byte_bang(mb_2, (al_shr(counter, int64_t{24}) & int64_t{255})); // !unique
    const Strbuf mb_4 = strbuf_push_byte_bang(mb_3, (al_shr(counter, int64_t{16}) & int64_t{255})); // !unique
    const Strbuf mb_5 = strbuf_push_byte_bang(mb_4, (al_shr(counter, int64_t{8}) & int64_t{255})); // !unique
    const Strbuf mb_6 = strbuf_push_byte_bang(mb_5, (counter & int64_t{255})); // !unique
    const auto block = tls_hash(hl, strbuf_to_str(mb_6));
    const auto rem = al_fx_sub(mask_len, done);
    if (rem >= hl) {
      const Strbuf sb1 = strbuf_push_str_bang(sb, block); // !unique
      return mgf1_loop(hl, seed, mask_len, al_fx_add(done, hl), al_fx_add(counter, int64_t{1}), sb1);
    } else {
      const Strbuf sb1 = strbuf_push_slice_bang(sb, block, int64_t{0}, rem); // !unique
      return strbuf_to_str(sb1);
    }
  }
}

/// RFC 8017 MGF1 using SHA-256 (hl=32) or SHA-384 (hl=48) with exact pre-sized strbuf output.
[[nodiscard]] std::string mgf1_h(int64_t hl, std::string seed, int64_t mask_len) {
  if (!((hl == int64_t{32}) || (hl == int64_t{48}))) {
    throw std::runtime_error(al_str("Invalid MGF1 hash length"));
  } else if ((mask_len < int64_t{0}) || (mask_len > al_fx_mul(int64_t{4294967296LL}, hl))) {
    throw std::runtime_error(al_str("Invalid MGF1 mask length"));
  } else if (mask_len == int64_t{0}) {
    return "";
  } else {
    return mgf1_loop(hl, seed, mask_len, int64_t{0}, int64_t{0}, strbuf_new(mask_len));
  }
}

/// MGF1 with SHA-256.
[[nodiscard]] std::string mgf1_sha256(std::string seed, int64_t mask_len) {
  return mgf1_h(int64_t{32}, seed, mask_len);
}

/// Require a run of zero bytes followed by the PSS 0x01 delimiter.
// local
[[nodiscard]] bool pss_db_prefix_ok(std::string db, int64_t i, int64_t one) {
  if (i == one) {
    return (al_at(db, i) == int64_t{1});
  } else if (!(al_at(db, i) == int64_t{0})) {
    return false;
  } else {
    return pss_db_prefix_ok(db, al_fx_add(i, int64_t{1}), one);
  }
}

/// Recover a fixed-width RSA encoded message using binary BigInt arithmetic after checking lengths up front.
// local
[[nodiscard]] std::optional<std::string> rsa_recover(std::string modulus, int64_t exponent, std::string signature) {
  const auto k = al_len(modulus);
  if ((k < int64_t{256}) ||
    (k > int64_t{512}) ||
    (!(al_len(signature) == k)) ||
    (exponent <= int64_t{1}) ||
    ((exponent & int64_t{1}) == int64_t{0}) ||
    (!((al_at_c<0>(modulus) & int64_t{128}) == int64_t{128})) ||
    ((al_at(modulus, al_fx_sub(k, int64_t{1})) & int64_t{1}) == int64_t{0})) {
    return std::nullopt;
  } else {
    const auto n = x509c::bytes_to_uint(modulus);
    const auto s = x509c::bytes_to_uint(signature);
    if ((s >= n) || (n == int64_t{0})) {
      return std::nullopt;
    } else {
      (void)(x509c::uint_to_bytes_be(x509c::mod_pow(s, exponent, n), k));
      if (false) {
        return b;
      }
      if (false) {
        return std::nullopt;
      }
      return std::nullopt;
    }
  }
}

/// Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt.
[[nodiscard]] bool rsa_pss_sha256_verify_impl(std::string modulus, int64_t exponent, std::string msg, std::string signature) {
  const auto em = rsa_recover(modulus, exponent, signature);
  if (al_is_null(em)) {
    return false;
  } else {
    const auto em_len = al_len(em);
    const auto em_bits = al_fx_sub(al_fx_mul(em_len, int64_t{8}), int64_t{1});
    const auto unused = al_fx_sub(al_fx_mul(em_len, int64_t{8}), em_bits);
    const auto db_len = al_fx_sub(em_len, int64_t{33});
    if ((db_len <= int64_t{32}) ||
      (unused < int64_t{1}) ||
      (unused > int64_t{8}) ||
      (!(al_at(em, al_fx_sub(em_len, int64_t{1})) == int64_t{188}))) {
      return false;
    } else {
      const auto masked = al_sub(em, int64_t{0}, db_len);
      const auto h = al_sub(em, db_len, al_fx_sub(em_len, int64_t{1}));
      const auto mask = mgf1_sha256(h, db_len);
      const auto db0 = bytes_xor(masked, mask);
      const auto top_mask = al_shr(int64_t{255}, unused);
      const auto db = al_cat(al_bytes_byte((al_at_c<0>(db0) & top_mask)), al_sub(db0, int64_t{1}, db_len));
      const auto one = al_fx_sub(db_len, int64_t{33});
      const auto salt = al_sub(db, al_fx_sub(db_len, int64_t{32}), db_len);
      const auto hp = al_sha256(al_cat(zero_bytes(int64_t{8}), al_sha256(msg), salt));
      return (((al_at_c<0>(masked) & (top_mask ^ int64_t{255})) == int64_t{0}) &&
        pss_db_prefix_ok(db, int64_t{0}, one) &&
        bytes_ct_eq(h, hp));
    }
  }
}

/// Verify the exact SHA-256 DigestInfo tail of an EMSA-PKCS1-v1_5 block.
[[nodiscard]] bool rsa_pkcs1_sha256_verify_impl(std::string modulus, int64_t exponent, std::string msg, std::string signature) {
  const auto em = rsa_recover(modulus, exponent, signature);
  const auto prefix = al_cat(al_bytes_byte(int64_t{48}), al_bytes_byte(int64_t{49}), al_bytes_byte(int64_t{48}), al_bytes_byte(int64_t{13}), al_bytes_byte(int64_t{6}), al_bytes_byte(int64_t{9}), al_bytes_byte(int64_t{96}), al_bytes_byte(int64_t{134}), al_bytes_byte(int64_t{72}), al_bytes_byte(int64_t{1}), al_bytes_byte(int64_t{101}), al_bytes_byte(int64_t{3}), al_bytes_byte(int64_t{4}), al_bytes_byte(int64_t{2}), al_bytes_byte(int64_t{1}), al_bytes_byte(int64_t{5}), al_bytes_byte(int64_t{0}), al_bytes_byte(int64_t{4}), al_bytes_byte(int64_t{32}));
  if (al_is_null(em)) {
    return false;
  } else {
    const auto tail = al_cat(prefix, al_sha256(msg));
    const auto sep = al_fx_sub(al_len(em), al_len(tail));
    const auto ps_end = al_fx_sub(sep, int64_t{1});
    return ((ps_end >= int64_t{10}) &&
      (al_at_c<0>(em) == int64_t{0}) &&
      (al_at_c<1>(em) == int64_t{1}) &&
      rsa_pkcs_padding_ok((*em), int64_t{2}, ps_end) &&
      (al_at(em, ps_end) == int64_t{0}) &&
      bytes_ct_eq(al_sub(em, sep, al_len(em)), tail));
  }
}

/// Check every PKCS1 v1.5 padding byte is 0xff.
// local
[[nodiscard]] bool rsa_pkcs_padding_ok(std::string em, int64_t i, int64_t end) {
  return ((i >= end) ||
    ((al_at(em, i) == int64_t{255}) && rsa_pkcs_padding_ok(em, al_fx_add(i, int64_t{1}), end)));
}

/// DER encode length.
// local
[[nodiscard]] std::string der_length(int64_t n) {
  if (n < int64_t{128}) {
    return al_bytes_byte(n);
  } else if (n < int64_t{256}) {
    return al_cat(al_bytes_byte(int64_t{129}), al_bytes_byte(n));
  } else {
    return al_cat(al_bytes_byte(int64_t{130}), bytes_u16_be(n));
  }
}

/// DER wrap content with tag.
[[nodiscard]] std::string der_wrap(int64_t tag, std::string content) {
  return al_cat(al_bytes_byte(tag), der_length(al_len(content)), content);
}

/// DER SEQUENCE.
[[nodiscard]] std::string der_seq(std::string content) {
  return der_wrap(int64_t{48}, content);
}

/// DER BIT STRING with 0 unused bits.
[[nodiscard]] std::string der_bitstring(std::string content) {
  return der_wrap(int64_t{3}, al_cat(al_bytes_byte(int64_t{0}), content));
}

/// Ed25519 OID: 1.3.101.112.
[[nodiscard]] std::string ed25519_oid() {
  return al_cat(al_bytes_byte(int64_t{6}), al_bytes_byte(int64_t{3}), al_bytes_byte(int64_t{43}), al_bytes_byte(int64_t{101}), al_bytes_byte(int64_t{112}));
}

}  // namespace acr_tls_crypto


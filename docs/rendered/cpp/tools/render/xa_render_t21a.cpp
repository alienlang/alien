// [Alien pure view (cpp) | 30 fns, 0 structs | 0 effectful]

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
template <typename M, typename K> inline bool al_has(const M& m, const K& k) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; m.find(static_cast<typename DM::key_type>(k)); }) {
    return m.find(static_cast<typename DM::key_type>(k)) != m.end();
  } else if constexpr (std::is_same_v<DM, AlVal>) {
    if (const auto* mp = m.template try_as<std::unordered_map<AlVal, AlVal>>()) return al_has(*mp, k);
    return false;
  } else { (void)m; (void)k; return false; }
}
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
template <typename C> inline std::string al_string_join(const C& xs, const std::string& sep) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; bool first = true;
    for (const auto& s : xs) { if (!first) out += sep; first = false; out += al_str(s); }
    return out;
  } else { (void)xs; (void)sep; return {}; }
}
inline std::string al_string_downcase(std::string s) {
  for (char& c : s) { if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32); }
  return s;
}

[[nodiscard]] AlVal xar_t21a_resolve_erl_call(std::string hn, auto env, auto stbl);

/// True when `f` is a well-formed `(newtype Hdr Base [field])` declaration.
[[nodiscard]] bool xar_t21a_newtype_form_p(auto f) {
  return (al_is_pair(f) &&
    al_is_sym(al_head(f)) &&
    al_equal(al_str(al_head(f)), "newtype") &&
    (xar_proper_list_len(f) >= int64_t{3}) &&
    al_truthy(xar_core_m_type_hdr_p(al_head(al_tail(f)))));
}

/// Extract the lowercased field name of a `(newtype Hdr Base [field])` form (default `"val"`).
[[nodiscard]] std::string xar_t21a_field_name(auto f) {
  if ((xar_proper_list_len(f) >= int64_t{4}) &&
    al_is_sym(al_nth(int64_t{3}, f)) &&
    (!(al_is_null(al_nth(int64_t{3}, f))))) {
    return al_string_downcase(al_str(al_nth(int64_t{3}, f)));
  } else {
    return "val";
  }
}

/// Unwrap a refinement `(Base x pred ...)` and detect `!`-prefixed affine bases, returning `(values base-clean is-affine)`.
[[nodiscard]] std::tuple<AlVal, AlVal> xar_t21a_unwrap_base(auto base, auto stbl, auto mod_ctx) {
  const auto b1 = al_if(al_truthy(xar_t12_refine_p(base, stbl, mod_ctx)), [&]() { return xar_t12_refine_base(base); }, [&]() { return base; });
  const auto is_aff = [&]() -> AlVal {
    if (al_is_sym(b1) && (!al_is_null(b1))) {
      const auto s = al_str(b1);
      return ((al_len(s) > int64_t{1}) && (al_at_c<0>(s) == int64_t{33}));
    } else if (al_is_pair(b1) && al_is_sym(al_head(b1)) && (!al_is_null(al_head(b1)))) {
      const auto s = al_str(al_head(b1));
      return ((al_len(s) > int64_t{1}) && (al_at_c<0>(s) == int64_t{33}));
    } else {
      return nullptr;
    }
  }();
  return std::make_tuple(b1, is_aff);
}

/// Prescan a `(newtype Hdr Base [field])` declaration into `stbl` with its type header and generated helper keys.
[[nodiscard]] AlVal xar_t21a_prescan_newtype(auto f, auto stbl, auto cases, auto mod_pfx) {
  const auto [_nsym, nraw, tps] = xar_split_type_hdr(al_head(al_tail(f)));
  const auto nlow = al_string_downcase(nraw);
  const auto pbase = xar_pascal_base_for(nraw, cases);
  const auto field = xar_t21a_field_name(f);
  const auto base = al_nth(int64_t{2}, f);
  const auto key = al_if(al_is_null(mod_pfx), [&]() { return nlow; }, [&]() { return al_cat(mod_pfx, "/", nlow); });
  const auto mk_key = al_if(al_is_null(mod_pfx), [&]() { return al_cat("make-", nlow); }, [&]() { return al_cat(mod_pfx, "/make-", nlow); });
  const auto acc_key = al_cat(key, "-", field);
  const auto upd_key = al_cat(key, "-with-", field);
  const auto pred_key = al_cat(key, "-p");
  const auto rec = std::vector<AlVal>{nraw, tps, base, field};
  const auto st00 = al_put(al_put(al_put(al_put(stbl, "__has_newtype", true), al_cat("__type_", key), true), al_cat("__is_newtype_", key), rec), al_cat("__pascal_", key), pbase);
  const auto st0 = al_put(al_put(al_put(al_put(al_put(st00, al_cat((al_is_null(mod_pfx) ? "__top_type_" : "__mod_type_"), key), true), al_cat("__nt_make_", mk_key), key), al_cat("__nt_acc_", acc_key), key), al_cat("__nt_with_", upd_key), key), al_cat("__nt_pred_", pred_key), key);
  const auto st1 = al_if(al_is_null(tps), [&]() { return st0; }, [&]() { return xar_add_tparams_map(tps, al_put(st0, al_cat("__type_tparams_", key), tps)); });
  const auto st2 = xar_mod_put_def(
    xar_mod_put_def(
      xar_mod_put_def(
        xar_mod_put_def(xar_mod_put_def(st1, mod_pfx, nlow), mod_pfx, al_cat("make-", nlow)),
        mod_pfx,
        al_cat(nlow, "-p")
      ),
      mod_pfx,
      al_cat(nlow, "-", field)
    ),
    mod_pfx,
    al_cat(nlow, "-with-", field)
  );
  return st2;
}

/// Register newtype helper names in the compact-mode top-level shadow set so they are never renamed.
[[nodiscard]] AlVal xar_t21a_compact_add_topfns(auto f, auto acc) {
  const auto [_nsym, nraw, _tps] = xar_split_type_hdr(al_head(al_tail(f)));
  if (al_len(nraw) == int64_t{0}) {
    return acc;
  } else {
    const auto sn = al_string_downcase(nraw);
    const auto fn = xar_t21a_field_name(f);
    return al_put(al_put(al_put(al_put(acc, al_cat("make-", sn), true), al_cat(sn, "-p"), true), al_cat(sn, "-", fn), true), al_cat(sn, "-with-", fn), true);
  }
}

/// Look up canonical key `k` across `__nt_make_`, `__nt_acc_`, `__nt_with_`, `__nt_pred_` in `stbl`.
// local
[[nodiscard]] AlVal xar_t21a_lookup_helper_key(std::string k, auto stbl) {
  if (al_has(stbl, al_cat("__nt_make_", k))) {
    const auto nk = al_get(stbl, al_cat("__nt_make_", k));
    return std::vector<AlVal>{al_sym("make"), nk, al_get(stbl, al_cat("__is_newtype_", nk))};
  } else if (al_has(stbl, al_cat("__nt_acc_", k))) {
    const auto nk = al_get(stbl, al_cat("__nt_acc_", k));
    return std::vector<AlVal>{al_sym("acc"), nk, al_get(stbl, al_cat("__is_newtype_", nk))};
  } else if (al_has(stbl, al_cat("__nt_with_", k))) {
    const auto nk = al_get(stbl, al_cat("__nt_with_", k));
    return std::vector<AlVal>{al_sym("with"), nk, al_get(stbl, al_cat("__is_newtype_", nk))};
  } else if (al_has(stbl, al_cat("__nt_pred_", k))) {
    const auto nk = al_get(stbl, al_cat("__nt_pred_", k));
    return std::vector<AlVal>{al_sym("pred"), nk, al_get(stbl, al_cat("__is_newtype_", nk))};
  } else {
    return nullptr;
  }
}

/// Resolve a call head `hn` (qualified, module-local, unqualified import, or top-level) to `#(kind nt-key nt-rec)` or nil.
[[nodiscard]] AlVal xar_t21a_resolve_call(std::string hn, auto env, auto stbl) {
  if (al_is_null(stbl) || (!(al_has(stbl, "__has_newtype"))) || (!al_is_str(hn))) {
    return nullptr;
  } else {
    const auto n = al_len(hn);
    const auto sl = al_if((al_equal(hn, "/") || al_equal(hn, "fx/") || al_equal(hn, "f64/")), [&]() { return int64_t{-1}; }, [&]() { return xar_last_slash_loop(hn, int64_t{0}, n, int64_t{-1}); });
    if ((sl > int64_t{0}) && (al_fx_add(sl, int64_t{1}) < n)) {
      const auto pfx = al_string_downcase(al_sub(hn, int64_t{0}, sl));
      const auto meml = al_string_downcase(al_sub(hn, al_fx_add(sl, int64_t{1}), n));
      const auto al = al_if(al_is_null(env), [&]() { return nullptr; }, [&]() { return xar_env_aliases(env); });
      const auto tm = al_if(al_is_null(al), [&]() { return pfx; }, [&]() { return al_map_get_or(al, pfx, pfx); });
      return xar_t21a_lookup_helper_key(al_cat(tm, "/", meml), stbl);
    } else {
      const auto low = al_string_downcase(hn);
      const auto cm = al_if(al_is_null(env), [&]() { return nullptr; }, [&]() { return xar_env_curmod(env); });
      const auto h1 = al_if(al_is_null(cm), [&]() { return nullptr; }, [&]() { return xar_t21a_lookup_helper_key(al_cat(cm, "/", low), stbl); });
      if (!al_is_null(h1)) {
        return h1;
      } else {
        const auto uq = al_if(al_is_null(env), [&]() { return nullptr; }, [&]() { return xar_env_unqual(env); });
        const auto tm = al_if(al_is_null(uq), [&]() { return nullptr; }, [&]() { return al_get(uq, low); });
        const auto h2 = al_if(al_is_null(tm), [&]() { return nullptr; }, [&]() { return xar_t21a_lookup_helper_key(al_cat(tm, "/", low), stbl); });
        if (!al_is_null(h2)) {
          return h2;
        } else {
          return xar_t21a_lookup_helper_key(low, stbl);
        }
      }
    }
  }
}

/// True when `hn` is an unshadowed call to a declared newtype helper (`make-<n>`, `<n>-<f>`, `<n>-with-<f>`, `<n>-p`).
[[nodiscard]] bool xar_t21a_call_p(std::string hn, auto env, auto stbl) {
  return ((!al_is_null(stbl)) &&
    al_has(stbl, "__has_newtype") &&
    al_is_null(al_get(xar_env_rmap(env), hn)) &&
    (!(al_is_null(xar_t21a_resolve_call(hn, env, stbl)))));
}

/// True when `hn` is an unshadowed Erlang call to a declared newtype helper.
[[nodiscard]] bool xar_t21a_erl_call_p(std::string hn, auto env, auto stbl) {
  return ((!al_is_null(stbl)) &&
    al_has(stbl, "__has_newtype") &&
    al_is_null(al_get(xar_erl_env_rmap(env), hn)) &&
    (!(al_is_null(xar_t21a_resolve_erl_call(hn, env, stbl)))));
}

/// Resolve an Erlang call head `hn` against Erlang's `env` aliases/curmod/unqual to `#(kind nt-key nt-rec)` or nil.
[[nodiscard]] AlVal xar_t21a_resolve_erl_call(std::string hn, auto env, auto stbl) {
  if (al_is_null(stbl) || (!(al_has(stbl, "__has_newtype"))) || (!al_is_str(hn))) {
    return nullptr;
  } else {
    const auto n = al_len(hn);
    const auto sl = al_if((al_equal(hn, "/") || al_equal(hn, "fx/") || al_equal(hn, "f64/")), [&]() { return int64_t{-1}; }, [&]() { return xar_last_slash_loop(hn, int64_t{0}, n, int64_t{-1}); });
    if ((sl > int64_t{0}) && (al_fx_add(sl, int64_t{1}) < n)) {
      const auto pfx = al_string_downcase(al_sub(hn, int64_t{0}, sl));
      const auto meml = al_string_downcase(al_sub(hn, al_fx_add(sl, int64_t{1}), n));
      const auto al = xar_erl_env_aliases(env);
      const auto tm = al_if(al_is_null(al), [&]() { return pfx; }, [&]() { return al_map_get_or(al, pfx, pfx); });
      return xar_t21a_lookup_helper_key(al_cat(tm, "/", meml), stbl);
    } else {
      const auto low = al_string_downcase(hn);
      const auto cm = xar_erl_env_curmod(env);
      const auto h1 = al_if(al_is_null(cm), [&]() { return nullptr; }, [&]() { return xar_t21a_lookup_helper_key(al_cat(cm, "/", low), stbl); });
      if (!al_is_null(h1)) {
        return h1;
      } else {
        const auto uq = xar_erl_env_unqual(env);
        const auto tm = al_if(al_is_null(uq), [&]() { return nullptr; }, [&]() { return al_get(uq, low); });
        const auto h2 = al_if(al_is_null(tm), [&]() { return nullptr; }, [&]() { return xar_t21a_lookup_helper_key(al_cat(tm, "/", low), stbl); });
        if (!al_is_null(h2)) {
          return h2;
        } else {
          return xar_t21a_lookup_helper_key(low, stbl);
        }
      }
    }
  }
}

/// Classify a clean newtype base type into `'int`, `'bool`, `'float`, `'str`, `'fn`, `'tparam`, or `'heap`.
// local
[[nodiscard]] AlSym xar_t21a_base_kind(auto base, auto tpset, auto stbl, int64_t depth) {
  if (depth > int64_t{16}) {
    return al_sym("heap");
  } else if (al_is_sym(base) && (!al_is_null(base))) {
    const auto raw = al_string_downcase(al_str(base));
    const auto s = al_if(((al_len(raw) > int64_t{1}) && (al_at_c<0>(raw) == int64_t{33})), [&]() { return al_sub(raw, int64_t{1}, al_len(raw)); }, [&]() { return raw; });
    if ((!al_is_null(tpset)) && al_has(tpset, s)) {
      return al_sym("tparam");
    } else if (al_equal(s, "i64") || al_equal(s, "int") || al_equal(s, "fixnum")) {
      return al_sym("int");
    } else if (al_equal(s, "bool") || al_equal(s, "boolean")) {
      return al_sym("bool");
    } else if (al_equal(s, "f64") ||
      al_equal(s, "float") ||
      al_equal(s, "f32") ||
      al_equal(s, "num") ||
      al_equal(s, "number")) {
      return al_sym("float");
    } else if (al_equal(s, "str") || al_equal(s, "string") || al_equal(s, "sym") || al_equal(s, "symbol")) {
      return al_sym("str");
    } else if ((!al_is_null(stbl)) && al_has(stbl, al_cat("__is_newtype_", s))) {
      const auto nr = al_get(stbl, al_cat("__is_newtype_", s));
      return xar_t21a_base_kind(al_at_c<2>(nr), AlMap{}, stbl, al_fx_add(depth, int64_t{1}));
    } else if ((!al_is_null(stbl)) && al_has(stbl, al_cat("__type_target_", s))) {
      return xar_t21a_base_kind(
        al_get(stbl, al_cat("__type_target_", s)),
        AlMap{},
        stbl,
        al_fx_add(depth, int64_t{1})
      );
    } else {
      return al_sym("heap");
    }
  } else if (al_is_pair(base) && al_is_sym(al_head(base)) && (!al_is_null(al_head(base)))) {
    const auto raw = al_string_downcase(al_str(al_head(base)));
    const auto s = al_if(((al_len(raw) > int64_t{1}) && (al_at_c<0>(raw) == int64_t{33})), [&]() { return al_sub(raw, int64_t{1}, al_len(raw)); }, [&]() { return raw; });
    if (al_equal(s, "fn") || al_equal(s, "function")) {
      return al_sym("fn");
    } else if ((!al_is_null(stbl)) && al_has(stbl, al_cat("__is_newtype_", s))) {
      const auto nr = al_get(stbl, al_cat("__is_newtype_", s));
      return xar_t21a_base_kind(al_at_c<2>(nr), AlMap{}, stbl, al_fx_add(depth, int64_t{1}));
    } else {
      return al_sym("heap");
    }
  } else {
    return al_sym("heap");
  }
}

/// True when `tvlow` occurs as a free type symbol inside `expr`.
// local
[[nodiscard]] bool xar_t21a_sym_occurs_p(std::string tvlow, auto expr) {
  if (al_is_sym(expr) && (!al_is_null(expr))) {
    return al_equal(al_string_downcase(al_str(expr)), tvlow);
  } else if (al_is_pair(expr)) {
    return (xar_t21a_sym_occurs_p(tvlow, al_head(expr)) || xar_t21a_sym_occurs_p(tvlow, al_tail(expr)));
  } else {
    return false;
  }
}

/// Return the rendered PascalCase type vars of `tparams` that do not appear in `base` (Rust PhantomData slots).
// local
[[nodiscard]] AlVal xar_t21a_phantom_tvars(auto vtps, auto tvars, auto base, auto acc) {
  if (al_is_null(vtps) || al_is_null(tvars)) {
    return al_reverse(acc);
  } else {
    return xar_t21a_phantom_tvars(
      al_tail(vtps),
      al_tail(tvars),
      base,
      al_if(xar_t21a_sym_occurs_p(al_string_downcase(al_head(vtps)), base), [&]() { return acc; }, [&]() { return al_cons(al_head(tvars), acc); })
    );
  }
}

/// Build the Rust `#[derive(...)]` attribute line gated by Section 8.2 rules for `base-clean` and `is-affine`.
// local
[[nodiscard]] std::string xar_t21a_rust_derive_line(auto base_clean, bool is_affine, auto tpset, auto stbl) {
  const auto bk = xar_t21a_base_kind(base_clean, tpset, stbl, int64_t{0});
  if (al_eq(bk, al_sym("fn"))) {
    return "";
  } else if (is_affine) {
    return "#[derive(Debug)]\n";
  } else if (al_eq(bk, al_sym("int")) || al_eq(bk, al_sym("bool"))) {
    return "#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]\n";
  } else if (al_eq(bk, al_sym("float"))) {
    return "#[derive(Clone, Copy, Debug, PartialEq)]\n";
  } else if (al_eq(bk, al_sym("str"))) {
    return "#[derive(Clone, Debug, PartialEq, Eq, Hash)]\n";
  } else {
    return "#[derive(Clone, Debug, PartialEq)]\n";
  }
}

/// Format a Rust `PhantomData<...>` tuple field suffix for unused generic type parameters, or `""` when none.
// local
[[nodiscard]] std::string xar_t21a_rust_phantom_field(auto ptvs) {
  if (al_is_null(ptvs)) {
    return "";
  } else if (al_is_null(al_tail(ptvs))) {
    return al_cat(", pub std::marker::PhantomData<", al_head(ptvs), ">");
  } else {
    return al_cat(", pub std::marker::PhantomData<(", al_string_join(ptvs, ", "), ")>");
  }
}

/// True when a declared newtype has any phantom value type parameters (for Rust constructor calls).
// local
[[nodiscard]] bool xar_t21a_has_phantom_p(auto nt_rec, auto stbl, auto mod_ctx) {
  const auto vtps = xar_value_tparams(al_at_c<1>(nt_rec));
  if (al_is_null(vtps)) {
    return false;
  } else {
    const auto [bclean, _aff] = xar_t21a_unwrap_base(al_at_c<2>(nt_rec), stbl, mod_ctx);
    return (!(al_is_null(xar_t21a_phantom_tvars(vtps, vtps, bclean, nullptr))));
  }
}

/// Render `(newtype Hdr Base [field])` in Python, JavaScript, TypeScript, or Rust.
[[nodiscard]] std::string xar_t21a_render_pjtr_decl(auto form, auto env, auto stbl, auto lang) {
  const auto [_nsym, nraw, tparams] = xar_split_type_hdr(al_head(al_tail(form)));
  const auto [bclean, is_aff] = xar_t21a_unwrap_base(al_nth(int64_t{2}, form), stbl, xar_env_to_mod_ctx(env));
  const auto kw = xar_env_kw(env);
  const auto cname = xar_lookup_pascal_in(nraw, env, stbl, kw, lang);
  const auto [tvars, tpset] = xar_disambig_tparams(tparams, kw, nullptr);
  const auto stbl_tp = xar_stbl_rust_dyn(xar_stbl_with_hdr_params(stbl, tpset, tparams), lang);
  const auto rhs0 = xar_render_type_in(bclean, lang, kw, env, stbl_tp);
  const auto tgen = al_if(al_is_null(tvars), [&]() { return ""; }, [&]() { return al_cat("<", al_string_join(tvars, ", "), ">"); });
  if (al_equal(lang, "py")) {
    const auto py_rhs = al_if(al_eq(xar_t21a_base_kind(bclean, tpset, stbl, int64_t{0}), al_sym("tparam")), [&]() { return "Any"; }, [&]() { return rhs0; });
    return al_cat(cname, " = NewType(\"", cname, "\", ", py_rhs, ")\n\n");
  } else if (al_equal(lang, "js")) {
    const auto tmpl = al_if(al_is_null(tvars), [&]() { return ""; }, [&]() { return al_cat("@template ", al_string_join(tvars, ", "), " "); });
    return al_cat("/** ", tmpl, "@typedef {", xar_sanitize_comment(rhs0, true), "} ", xar_sanitize_comment(cname, true), " */\n\n");
  } else if (al_equal(lang, "ts")) {
    return al_cat("export type ", cname, tgen, " = ", rhs0, " & { readonly __brand: \"", cname, "\" };\n\n");
  } else {
    const auto drv = xar_t21a_rust_derive_line(bclean, al_truthy(is_aff), tpset, stbl);
    const auto ptvs = xar_t21a_phantom_tvars(xar_value_tparams(tparams), tvars, bclean, nullptr);
    const auto ph = xar_t21a_rust_phantom_field(ptvs);
    return al_cat("#[repr(transparent)]\n", drv, "pub struct ", cname, tgen, "(pub ", rhs0, ph, ");\n\n");
  }
}

/// Render `(newtype Hdr Base [field])` in Go (`type UserId int64`, or generic `type Tagged[A any] struct{ Val A }` + constructor).
[[nodiscard]] std::string xar_t21a_render_go_decl(auto form, auto env, auto stbl) {
  const auto [_nsym, nraw, tparams] = xar_split_type_hdr(al_head(al_tail(form)));
  const auto [bclean, _aff] = xar_t21a_unwrap_base(al_nth(int64_t{2}, form), stbl, xar_env_to_mod_ctx(env));
  const auto kw = xar_env_kw(env);
  const auto cname = xar_go_lookup_pascal(nraw, env, stbl, kw);
  const auto fraw = xar_t21a_field_name(form);
  const auto [tvars, tpset] = xar_disambig_tparams(tparams, kw, nullptr);
  const auto stbl_tp = xar_stbl_with_hdr_params(stbl, tpset, tparams);
  const auto rhs = xar_strip_blk_cmts(xar_go_render_type_tp(bclean, kw, env, stbl_tp, tpset));
  if (al_is_null(tvars)) {
    return al_cat("type ", cname, " ", rhs, "\n\n");
  } else {
    const auto fnm = xar_pascal_ident(fraw, kw);
    const auto tdecl = al_cat("[", al_string_join(xar_map_list(
      tvars,
      [=](auto tv) -> AlVal {
        return al_cat(tv, " any");
      }
    ), ", "), "]");
    const auto targs = al_cat("[", al_string_join(tvars, ", "), "]");
    const auto mk_name = xar_go_sanitize_ident(al_cat("make-", nraw), kw);
    return al_cat("type ", cname, tdecl, " struct{ ", fnm, " ", rhs, " }\n\n", "func ", mk_name, tdecl, "(v ", rhs, ") ", cname, targs, " {\n", "\treturn ", cname, targs, "{", fnm, ": v}\n}\n\n");
  }
}

/// Render `(newtype Hdr Base [field])` in C++20 (`struct UserId { int64_t val; bool operator==(...) const = default; };`).
[[nodiscard]] std::string xar_t21a_render_cpp_decl(auto form, auto env, auto stbl) {
  const auto [_nsym, nraw, tparams] = xar_split_type_hdr(al_head(al_tail(form)));
  const auto [bclean, _aff] = xar_t21a_unwrap_base(al_nth(int64_t{2}, form), stbl, xar_env_to_mod_ctx(env));
  const auto kw = xar_env_kw(env);
  const auto cm = xar_env_curmod(env);
  const auto cname = xar_cpp_decl_pascal(nraw, cm, stbl, kw);
  const auto fraw = xar_t21a_field_name(form);
  const auto fnm = xar_cpp_sanitize_ident(fraw, kw);
  const auto [tvars, tpset] = xar_disambig_tparams(tparams, kw, nullptr);
  const auto stbl_tp = xar_stbl_with_hdr_params(stbl, tpset, tparams);
  const auto rhs = xar_strip_blk_cmts(xar_cpp_render_type_tp(bclean, kw, env, stbl_tp, tpset));
  const auto tdecl = [&]() -> AlVal {
    if (al_is_null(tvars)) {
      return "";
    } else {
      return al_cat("template <", al_string_join(xar_map_list(
        tvars,
        [=](auto tv) -> AlVal {
          return al_cat("typename ", tv);
        }
      ), ", "), ">\n");
    }
  }();
  const auto eq_op = al_if(al_eq(xar_t21a_base_kind(bclean, tpset, stbl, int64_t{0}), al_sym("fn")), [&]() { return ""; }, [&]() { return al_cat(" bool operator==(const ", cname, "&) const = default;"); });
  return al_cat(tdecl, "struct ", cname, " { ", rhs, " ", fnm, ";", eq_op, " };\n\n");
}

/// Render `(newtype Hdr Base [field])` in Swift (`struct UserId: Hashable { var val: Int64 }`, `Equatable` for floats).
[[nodiscard]] std::string xar_t21a_render_sw_decl(auto form, int64_t lvl, auto env, auto stbl) {
  const auto [_nsym, nraw, tparams] = xar_split_type_hdr(al_head(al_tail(form)));
  const auto [bclean, _aff] = xar_t21a_unwrap_base(al_nth(int64_t{2}, form), stbl, xar_env_to_mod_ctx(env));
  const auto kw = xar_env_kw(env);
  const auto pad = xar_sw_indent(lvl);
  const auto cname = xar_sw_lookup_pascal(nraw, env, stbl, kw);
  const auto fraw = xar_t21a_field_name(form);
  const auto fnm = xar_sw_sanitize_ident(fraw, kw);
  const auto [tvars, tpset] = xar_disambig_tparams(tparams, kw, nullptr);
  const auto stbl_tp = xar_stbl_with_hdr_params(stbl, tpset, tparams);
  const auto rhs = xar_strip_blk_cmts(xar_sw_render_type_tp(bclean, kw, env, stbl_tp, tpset));
  const auto tgen = al_if(al_is_null(tvars), [&]() { return ""; }, [&]() { return al_cat("<", al_string_join(tvars, ", "), ">"); });
  const auto bk = xar_t21a_base_kind(bclean, tpset, stbl, int64_t{0});
  const auto proto = [&]() -> AlVal {
    if (al_eq(bk, al_sym("fn")) || al_eq(bk, al_sym("tparam"))) {
      return "";
    } else if (al_eq(bk, al_sym("float"))) {
      return ": Equatable";
    } else {
      return ": Hashable";
    }
  }();
  return al_cat(pad, "struct ", cname, tgen, proto, " { var ", fnm, ": ", rhs, " }\n\n");
}

/// Format a Kotlin newtype property name, backtick-quoting `val` (and other Kotlin keywords) per Section 8.2.
// local
[[nodiscard]] std::string xar_t21a_kt_field_ident(std::string fraw, auto kw) {
  if (al_equal(fraw, "val") || al_has(kw, fraw)) {
    return al_cat("`", fraw, "`");
  } else {
    return xar_kt_sanitize_ident(fraw, kw);
  }
}

/// Render `(newtype Hdr Base [field])` in Kotlin (`@JvmInline value class UserId(val \`val\`: Long)`).
[[nodiscard]] std::string xar_t21a_render_kt_decl(auto form, int64_t lvl, auto env, auto stbl) {
  const auto [_nsym, nraw, tparams] = xar_split_type_hdr(al_head(al_tail(form)));
  const auto [bclean, _aff] = xar_t21a_unwrap_base(al_nth(int64_t{2}, form), stbl, xar_env_to_mod_ctx(env));
  const auto kw = xar_env_kw(env);
  const auto pad = xar_kt_indent(lvl);
  const auto cname = xar_kt_lookup_pascal(nraw, env, stbl, kw);
  const auto fraw = xar_t21a_field_name(form);
  const auto fnm = xar_t21a_kt_field_ident(fraw, kw);
  const auto [tvars, tpset] = xar_disambig_tparams(tparams, kw, nullptr);
  const auto stbl_tp = xar_stbl_with_hdr_params(stbl, tpset, tparams);
  const auto rhs = xar_strip_blk_cmts(xar_kt_render_type_tp(bclean, kw, env, stbl_tp, tpset));
  const auto tgen = al_if(al_is_null(tvars), [&]() { return ""; }, [&]() { return al_cat("<", al_string_join(tvars, ", "), ">"); });
  return al_cat(pad, "@JvmInline value class ", cname, tgen, "(val ", fnm, ": ", rhs, ")\n\n");
}

/// Render `(newtype Hdr Base [field])` in Erlang (`-opaque userid() :: integer().`).
[[nodiscard]] std::string xar_t21a_render_erl_decl(auto form, auto env, auto stbl, auto doc, auto annotate, auto pos_key) {
  const auto [_nsym, nraw, tparams0] = xar_split_type_hdr(al_head(al_tail(form)));
  const auto [tparams, _evs] = xar_partition_tparams(tparams0);
  const auto [bclean, _aff] = xar_t21a_unwrap_base(al_nth(int64_t{2}, form), stbl, xar_env_to_mod_ctx(env));
  const auto kw = xar_erl_env_kw(env);
  const auto cm = xar_erl_env_curmod(env);
  const auto tatom = xar_erl_flat_fn_name(nraw, cm, kw, stbl);
  const auto tpset = al_if(al_is_null(tparams), [&]() { return nullptr; }, [&]() { return xar_tparam_strs_to_set(tparams, AlMap{}); });
  const auto stbl_tp = xar_stbl_with_hdr_params(stbl, tpset, tparams0);
  const auto tvars = xar_erl_alias_tparams_vars(tparams, bclean, nullptr);
  const auto rhs = xar_erl_render_type(bclean, env, stbl_tp, tpset);
  const auto ann = al_if(al_truthy(annotate), [&]() { return xar_erl_annotate_line(form); }, [&]() { return ""; });
  const auto spos = al_if(al_is_null(stbl), [&]() { return nullptr; }, [&]() { return al_get(stbl, "__erl_safe_pos"); });
  const auto pfx = (((!al_is_null(spos)) && al_has(spos, pos_key)) ? "-opaque " : "%% -opaque ");
  return al_cat(ann, doc, pfx, tatom, "(", al_string_join(tvars, ", "), ") :: ", rhs, ".\n\n");
}

/// Render a base representation predicate check in Python/JS/TS for `(<n>-p v)`.
// local
[[nodiscard]] std::string xar_t21a_pjtr_pred(std::string v, auto base_clean, auto tpset, auto stbl, std::string lang) {
  const auto bk = xar_t21a_base_kind(base_clean, tpset, stbl, int64_t{0});
  if (al_equal(lang, "py")) {
    if (al_eq(bk, al_sym("int"))) {
      return al_cat("(isinstance(", v, ", int) and not isinstance(", v, ", bool))");
    } else if (al_eq(bk, al_sym("float"))) {
      return al_cat("isinstance(", v, ", float)");
    } else if (al_eq(bk, al_sym("bool"))) {
      return al_cat("isinstance(", v, ", bool)");
    } else if (al_eq(bk, al_sym("str"))) {
      return al_cat("isinstance(", v, ", str)");
    } else if (al_eq(bk, al_sym("tparam"))) {
      return "True";
    } else {
      return "True";
    }
  } else if (al_truthy(xar_str_eq2(lang, "js", "ts"))) {
    if (al_eq(bk, al_sym("int"))) {
      return al_cat("(typeof ", v, " === \"bigint\")");
    } else if (al_eq(bk, al_sym("float"))) {
      return al_cat("(typeof ", v, " === \"number\")");
    } else if (al_eq(bk, al_sym("bool"))) {
      return al_cat("(typeof ", v, " === \"boolean\")");
    } else if (al_eq(bk, al_sym("str"))) {
      return al_cat("(typeof ", v, " === \"string\")");
    } else {
      return "true";
    }
  } else {
    return "true";
  }
}

/// Render a newtype helper call (`make-<n>`, `<n>-<field>`, `<n>-with-<field>`, `<n>-p`) in Python, JS, TS, or Rust.
[[nodiscard]] std::string xar_t21a_pjtr_call(std::string hn, auto args, auto env, auto stbl, std::string lang) {
  const auto hit = xar_t21a_resolve_call(hn, env, stbl);
  const auto kind = al_at_c<0>(hit);
  const auto nkey = al_at_c<1>(hit);
  const auto rec = al_at_c<2>(hit);
  const auto kw = xar_env_kw(env);
  const auto cname = xar_lookup_pascal_in(nkey, env, stbl, kw, lang);
  const auto tparams = al_at_c<1>(rec);
  const auto tpset = xar_tparam_strs_to_set(xar_value_tparams(tparams), AlMap{});
  const auto vals = xar_render_expr_list(args, env, stbl, lang, nullptr);
  const auto a0 = al_if(al_is_pair(vals), [&]() { return al_head(vals); }, [&]() { return ""; });
  const auto a1 = al_if((al_is_pair(vals) && al_is_pair(al_tail(vals))), [&]() { return al_head(al_tail(vals)); }, [&]() { return a0; });
  const auto [bclean, _aff] = xar_t21a_unwrap_base(al_at_c<2>(rec), stbl, xar_env_to_mod_ctx(env));
  if (al_eq(kind, al_sym("make")) || al_eq(kind, al_sym("with"))) {
    const auto v = al_if(al_eq(kind, al_sym("make")), [&]() { return a0; }, [&]() { return a1; });
    if (al_equal(lang, "py")) {
      return al_cat(cname, "(", v, ")");
    } else if (al_equal(lang, "js")) {
      return v;
    } else if (al_equal(lang, "ts")) {
      const auto vtps = xar_value_tparams(tparams);
      const auto targs = [&]() -> AlVal {
        if (al_is_null(vtps)) {
          return "";
        } else {
          return al_cat("<", al_string_join(xar_map_list(
            vtps,
            [=]([[maybe_unused]] auto _t) -> AlVal {
              return "any";
            }
          ), ", "), ">");
        }
      }();
      return al_cat("(", v, " as ", cname, targs, ")");
    } else {
      if (xar_t21a_has_phantom_p(rec, stbl, xar_env_to_mod_ctx(env))) {
        return al_cat(cname, "(", v, ", std::marker::PhantomData)");
      } else {
        return al_cat(cname, "(", v, ")");
      }
    }
  } else if (al_eq(kind, al_sym("acc"))) {
    if (al_equal(lang, "py") || al_equal(lang, "js")) {
      return a0;
    } else if (al_equal(lang, "ts")) {
      const auto bstr = al_if(al_eq(xar_t21a_base_kind(bclean, tpset, stbl, int64_t{0}), al_sym("tparam")), [&]() { return "any"; }, [&]() { return xar_render_type_in(bclean, "ts", kw, env, stbl); });
      return al_cat("(", a0, " as ", bstr, ")");
    } else {
      return al_cat(xar_wrap_recv(a0), ".0");
    }
  } else {
    return xar_t21a_pjtr_pred(a0, bclean, tpset, stbl, lang);
  }
}

/// Render a newtype helper call in Go (`UserId(x)` / `int64(u)` for non-generic; `makeTagged(x)` / `u.Val` for generic).
[[nodiscard]] std::string xar_t21a_go_call(std::string hn, auto args, auto env, auto stbl) {
  const auto hit = xar_t21a_resolve_call(hn, env, stbl);
  const auto kind = al_at_c<0>(hit);
  const auto nkey = al_at_c<1>(hit);
  const auto rec = al_at_c<2>(hit);
  const auto kw = xar_env_kw(env);
  const auto cname = xar_go_lookup_pascal(nkey, env, stbl, kw);
  const auto vtps = xar_value_tparams(al_at_c<1>(rec));
  const auto is_gen = (!al_is_null(vtps));
  const auto fnm = xar_pascal_ident(al_at_c<3>(rec), kw);
  const auto vals = xar_go_render_expr_list(args, env, stbl, nullptr);
  const auto a0 = al_if(al_is_pair(vals), [&]() { return al_head(vals); }, [&]() { return ""; });
  const auto a1 = al_if((al_is_pair(vals) && al_is_pair(al_tail(vals))), [&]() { return al_head(al_tail(vals)); }, [&]() { return a0; });
  const auto [bclean, _aff] = xar_t21a_unwrap_base(al_at_c<2>(rec), stbl, xar_env_to_mod_ctx(env));
  if (al_eq(kind, al_sym("make")) || al_eq(kind, al_sym("with"))) {
    const auto raw_a = [&]() -> AlVal {
      if (al_eq(kind, al_sym("make"))) {
        if (al_is_pair(args)) {
          return al_head(args);
        } else {
          return nullptr;
        }
      } else if (al_is_pair(args) && al_is_pair(al_tail(args))) {
        return al_head(al_tail(args));
      } else {
        return nullptr;
      }
    }();
    const auto v0 = al_if(al_eq(kind, al_sym("make")), [&]() { return a0; }, [&]() { return a1; });
    const auto v = al_if((al_truthy(is_gen) && al_is_int(raw_a)), [&]() { return al_cat("int64(", v0, ")"); }, [&]() { return v0; });
    if (al_truthy(is_gen)) {
      return al_cat(xar_go_sanitize_ident(al_cat("make-", al_at_c<0>(rec)), kw), "(", v, ")");
    } else {
      return al_cat(cname, "(", v, ")");
    }
  } else if (al_eq(kind, al_sym("acc"))) {
    if (al_truthy(is_gen)) {
      return al_cat(xar_go_wrap_recv(a0), ".", fnm);
    } else {
      const auto bstr = xar_strip_blk_cmts(xar_go_render_type(bclean, kw, env, stbl));
      return al_cat(bstr, "(", a0, ")");
    }
  } else {
    return "true";
  }
}

/// Render a newtype helper call in C++20 (`UserId{x}` / `u.val`).
[[nodiscard]] std::string xar_t21a_cpp_call(std::string hn, auto args, auto env, auto stbl) {
  const auto hit = xar_t21a_resolve_call(hn, env, stbl);
  const auto kind = al_at_c<0>(hit);
  const auto nkey = al_at_c<1>(hit);
  const auto rec = al_at_c<2>(hit);
  const auto kw = xar_env_kw(env);
  const auto cname = xar_cpp_lookup_pascal(nkey, env, stbl, kw);
  const auto fnm = xar_cpp_sanitize_ident(al_at_c<3>(rec), kw);
  const auto vals = xar_cpp_render_expr_list(args, env, stbl, nullptr);
  const auto a0 = al_if(al_is_pair(vals), [&]() { return al_head(vals); }, [&]() { return ""; });
  const auto a1 = al_if((al_is_pair(vals) && al_is_pair(al_tail(vals))), [&]() { return al_head(al_tail(vals)); }, [&]() { return a0; });
  if (al_eq(kind, al_sym("make")) || al_eq(kind, al_sym("with"))) {
    const auto v = al_if(al_eq(kind, al_sym("make")), [&]() { return a0; }, [&]() { return a1; });
    const auto has_ph = xar_t21a_has_phantom_p(rec, stbl, xar_env_to_mod_ctx(env));
    const auto targs = [&]() -> AlVal {
      if (al_truthy(has_ph)) {
        return al_cat("<", al_string_join(xar_map_list(
          xar_value_tparams(al_at_c<1>(rec)),
          [=]([[maybe_unused]] auto _t) -> AlVal {
            return "AlVal";
          }
        ), ", "), ">");
      } else {
        return "";
      }
    }();
    return al_cat(cname, targs, "{", v, "}");
  } else if (al_eq(kind, al_sym("acc"))) {
    return al_cat(xar_cpp_wrap_recv(a0), ".", fnm);
  } else {
    return "true";
  }
}

/// Render a newtype helper call in Swift (`UserId(val: x)` / `u.val`).
[[nodiscard]] std::string xar_t21a_sw_call(std::string hn, auto args, auto env, auto stbl) {
  const auto hit = xar_t21a_resolve_call(hn, env, stbl);
  const auto kind = al_at_c<0>(hit);
  const auto nkey = al_at_c<1>(hit);
  const auto rec = al_at_c<2>(hit);
  const auto kw = xar_env_kw(env);
  const auto cname = xar_sw_lookup_pascal(nkey, env, stbl, kw);
  const auto fnm = xar_sw_sanitize_ident(al_at_c<3>(rec), kw);
  const auto vals = xar_sw_render_expr_list(args, env, stbl, nullptr);
  const auto a0 = al_if(al_is_pair(vals), [&]() { return al_head(vals); }, [&]() { return ""; });
  const auto a1 = al_if((al_is_pair(vals) && al_is_pair(al_tail(vals))), [&]() { return al_head(al_tail(vals)); }, [&]() { return a0; });
  if (al_eq(kind, al_sym("make")) || al_eq(kind, al_sym("with"))) {
    const auto v = al_if(al_eq(kind, al_sym("make")), [&]() { return a0; }, [&]() { return a1; });
    return al_cat(cname, "(", fnm, ": ", v, ")");
  } else if (al_eq(kind, al_sym("acc"))) {
    return al_cat(xar_sw_wrap_recv(a0), ".", fnm);
  } else {
    return "true";
  }
}

/// Render a newtype helper call in Kotlin (`UserId(x)` / ``u.`val` ``).
[[nodiscard]] std::string xar_t21a_kt_call(std::string hn, auto args, auto env, auto stbl) {
  const auto hit = xar_t21a_resolve_call(hn, env, stbl);
  const auto kind = al_at_c<0>(hit);
  const auto nkey = al_at_c<1>(hit);
  const auto rec = al_at_c<2>(hit);
  const auto kw = xar_env_kw(env);
  const auto cname = xar_kt_lookup_pascal(nkey, env, stbl, kw);
  const auto fnm = xar_t21a_kt_field_ident(al_at_c<3>(rec), kw);
  const auto vals = xar_kt_render_expr_list(args, env, stbl, nullptr);
  const auto a0 = al_if(al_is_pair(vals), [&]() { return al_head(vals); }, [&]() { return ""; });
  const auto a1 = al_if((al_is_pair(vals) && al_is_pair(al_tail(vals))), [&]() { return al_head(al_tail(vals)); }, [&]() { return a0; });
  if (al_eq(kind, al_sym("make")) || al_eq(kind, al_sym("with"))) {
    const auto v = al_if(al_eq(kind, al_sym("make")), [&]() { return a0; }, [&]() { return a1; });
    return al_cat(cname, "(", v, ")");
  } else if (al_eq(kind, al_sym("acc"))) {
    return al_cat(xar_kt_wrap_recv(a0), ".", fnm);
  } else {
    return "true";
  }
}

/// Render a newtype helper call in Erlang (`make`/`acc`/`with` erase to identity, `pred` to base guard).
[[nodiscard]] std::tuple<AlVal, AlVal> xar_t21a_erl_call(std::string hn, auto args, auto env, auto stbl) {
  const auto hit = xar_t21a_resolve_erl_call(hn, env, stbl);
  const auto kind = al_at_c<0>(hit);
  const auto rec = al_at_c<2>(hit);
  const auto tpset = xar_tparam_strs_to_set(xar_value_tparams(al_at_c<1>(rec)), AlMap{});
  const auto [avals, u1] = xar_erl_expr_list(args, env, stbl, nullptr);
  const auto a0 = al_if(al_is_pair(avals), [&]() { return al_head(avals); }, [&]() { return "nil"; });
  const auto a1 = al_if((al_is_pair(avals) && al_is_pair(al_tail(avals))), [&]() { return al_head(al_tail(avals)); }, [&]() { return "nil"; });
  const auto [bclean, _aff] = xar_t21a_unwrap_base(al_at_c<2>(rec), stbl, xar_env_to_mod_ctx(env));
  if (al_eq(kind, al_sym("make")) || al_eq(kind, al_sym("acc"))) {
    return std::make_tuple(a0, u1);
  } else if (al_eq(kind, al_sym("with"))) {
    return std::make_tuple(a1, u1);
  } else {
    const auto bk = xar_t21a_base_kind(bclean, tpset, stbl, int64_t{0});
    return std::make_tuple([&]() -> AlVal {
      if (al_eq(bk, al_sym("int"))) {
        return al_cat("is_integer(", a0, ")");
      } else if (al_eq(bk, al_sym("float"))) {
        return al_cat("is_float(", a0, ")");
      } else if (al_eq(bk, al_sym("bool"))) {
        return al_cat("is_boolean(", a0, ")");
      } else if (al_eq(bk, al_sym("str"))) {
        return al_cat("is_list(", a0, ")");
      } else {
        return "true";
      }
    }(), u1);
  }
}


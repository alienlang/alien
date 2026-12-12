// [Alien pure view (cpp) | 31 fns, 0 structs | 0 effectful]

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
template <typename M, typename K> inline auto al_del(const M& m, const K& k) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {
    DM r = m; r.erase(static_cast<typename DM::key_type>(k)); return r;
  } else if constexpr (std::is_same_v<DM, AlVal>) {
    if (const auto* mp = m.template try_as<std::unordered_map<AlVal, AlVal>>()) return al_del(*mp, k);
    return AlMap{};
  } else { (void)m; (void)k; return AlMap{}; }
}
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline std::string al_format_sexp(const AlVal&) { return {}; }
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
inline int64_t al_string_find(const std::string& s, const std::string& pat, int64_t start) {
  if (start < 0 || static_cast<std::size_t>(start) > s.size()) return -1;
  const auto pos = s.find(pat, static_cast<std::size_t>(start));
  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);
}

[[nodiscard]] AlVal xar_t21_pat_binders(auto pat, auto acc);

/// True for any `&`-prefixed borrow head (built-in or user type), excluding `&rest` and `&open`.
[[nodiscard]] bool xar_t21_bor_head_p(std::string s) {
  return (al_is_str(s) &&
    (al_len(s) > int64_t{1}) &&
    (al_at_c<0>(s) == int64_t{38}) &&
    (!(al_equal(s, "&rest"))) &&
    (!(al_equal(s, "&open"))));
}

/// True when a raw Alien type expression is a read-only borrow type (`&i64-vec`, `(&vec T)`, `&Buf`, ...).
[[nodiscard]] bool xar_t21_bor_type_p(auto ty) {
  if (al_is_sym(ty) && (!al_is_null(ty))) {
    return xar_t21_bor_head_p(al_string_downcase(al_str(ty)));
  } else if (al_is_pair(ty) && al_is_sym(al_head(ty)) && (!al_is_null(al_head(ty)))) {
    return xar_t21_bor_head_p(al_string_downcase(al_str(al_head(ty))));
  } else {
    return false;
  }
}

/// Lowercased base head name of a borrow type with its leading `&` removed (`(&vec i64)` -> `"vec"`).
[[nodiscard]] std::string xar_t21_bor_base_head(auto ty) {
  const auto s = al_string_downcase(al_str(al_if(al_is_pair(ty), [&]() { return al_head(ty); }, [&]() { return ty; })));
  if (xar_t21_bor_head_p(s)) {
    return al_sub(s, int64_t{1}, al_len(s));
  } else {
    return s;
  }
}

/// Strip the leading `&` from a borrow type while preserving original symbol casing (`&Buf` -> `Buf`).
[[nodiscard]] AlVal xar_t21_bor_erase(auto ty) {
  if (al_is_sym(ty) && (!al_is_null(ty)) && xar_t21_bor_head_p(al_string_downcase(al_str(ty)))) {
    const auto s = al_str(ty);
    return al_sym(al_sub(s, int64_t{1}, al_len(s)));
  } else if (al_is_pair(ty) &&
    al_is_sym(al_head(ty)) &&
    (!al_is_null(al_head(ty))) &&
    xar_t21_bor_head_p(al_string_downcase(al_str(al_head(ty))))) {
    const auto s = al_str(al_head(ty));
    return al_cons(al_sym(al_sub(s, int64_t{1}, al_len(s))), al_tail(ty));
  } else {
    return ty;
  }
}

/// Wrap a Python borrowed sequence type with `Annotated[..., N]` when a vector length annotation is present.
// local
[[nodiscard]] std::string xar_t21_py_sized(std::string base, int64_t vlen, std::string slen) {
  if (al_len(slen) > int64_t{0}) {
    return xar_t12_sym_len_str(base, "", "", slen, "py", true);
  } else if (vlen >= int64_t{0}) {
    return al_cat("Annotated[", base, ", ", al_str(vlen), "]");
  } else {
    return base;
  }
}

/// Render a borrowed parameter type in Python (`Sequence[T]`, `Mapping[K, V]`, `Strbuf`, record/newtype).
// local
[[nodiscard]] std::string xar_t21_bor_view_py(auto ety, std::string head, auto kw, auto env, auto stbl) {
  const auto stbl_sub = xar_stbl_rust_dyn(stbl, "py");
  if (al_equal(head, "vec")) {
    if (al_is_pair(ety)) {
      const auto args = xar_strip_eff_type_args(al_tail(ety), "vec", stbl, xar_env_to_mod_ctx(env));
      const auto elem = al_if(al_is_pair(args), [&]() { return xar_render_type_in(al_head(args), "py", kw, env, stbl_sub); }, [&]() { return "Any"; });
      const auto vlen = xar_vec_tail_len(args);
      const auto slen = xar_t12_len_ident(
        xar_t12_vec_tail_len_sym(args, stbl, xar_eff_tpset(nullptr, stbl)),
        kw
      );
      return xar_t21_py_sized(al_cat("Sequence[", elem, "]"), vlen, slen);
    } else {
      return "Sequence[Any]";
    }
  } else if (al_equal(head, "map")) {
    if (al_is_pair(ety)) {
      const auto args = xar_strip_eff_type_args(al_tail(ety), "map", stbl, xar_env_to_mod_ctx(env));
      const auto kt = al_if(al_is_pair(args), [&]() { return xar_render_type_in(al_head(args), "py", kw, env, stbl_sub); }, [&]() { return "Any"; });
      const auto vt = al_if((al_is_pair(args) && al_is_pair(al_tail(args))), [&]() { return xar_render_type_in(al_head(al_tail(args)), "py", kw, env, stbl_sub); }, [&]() { return "Any"; });
      return al_cat("Mapping[", kt, ", ", vt, "]");
    } else {
      return "Mapping[Any, Any]";
    }
  } else if (al_equal(head, "i64-vec") ||
    al_equal(head, "i32-vec") ||
    al_equal(head, "u8-vec") ||
    al_equal(head, "f64-vec") ||
    al_equal(head, "f32-vec")) {
    const auto base = ((al_equal(head, "f64-vec") || al_equal(head, "f32-vec")) ? "Sequence[float]" : "Sequence[int]");
    const auto args = al_if(al_is_pair(ety), [&]() { return al_tail(ety); }, [&]() { return nullptr; });
    const auto vlen = al_if(al_is_pair(ety), [&]() { return xar_prim_vec_len(args); }, [&]() { return int64_t{-1}; });
    const auto slen = [&]() -> AlVal {
      if (al_is_pair(ety)) {
        return xar_t12_len_ident(
          xar_t12_prim_vec_len_sym(args, stbl, xar_eff_tpset(nullptr, stbl)),
          kw
        );
      } else {
        return "";
      }
    }();
    return xar_t21_py_sized(base, vlen, slen);
  } else {
    return xar_render_type_in(ety, "py", kw, env, stbl);
  }
}

/// Append an optional length comment to a TypeScript borrowed packed-vector view.
// local
[[nodiscard]] std::string xar_t21_ts_sized(std::string base, auto ety, auto kw, auto stbl) {
  if (!al_is_pair(ety)) {
    return base;
  } else {
    const auto args = al_tail(ety);
    const auto vlen = xar_prim_vec_len(args);
    const auto slen = xar_t12_len_ident(
      xar_t12_prim_vec_len_sym(args, stbl, xar_eff_tpset(nullptr, stbl)),
      kw
    );
    if (al_len(slen) > int64_t{0}) {
      return xar_t12_sym_len_str(base, "", "", slen, "ts", true);
    } else if (vlen >= int64_t{0}) {
      return al_cat(base, xar_len_cmt(vlen));
    } else {
      return base;
    }
  }
}

/// Render a borrowed parameter type in TypeScript (`readonly T[]`, `ReadonlyMap<K, V>`, `Readonly<...>`).
// local
[[nodiscard]] std::string xar_t21_bor_view_ts(auto ety, std::string head, auto kw, auto env, auto stbl) {
  if (al_equal(head, "vec") || al_equal(head, "map")) {
    return xar_render_type_in(ety, "ts", kw, env, stbl);
  } else if (al_equal(head, "i64-vec")) {
    return xar_t21_ts_sized("readonly bigint[]", ety, kw, stbl);
  } else if (al_equal(head, "u8-vec")) {
    return xar_t21_ts_sized("Readonly<Uint8Array>", ety, kw, stbl);
  } else if (al_equal(head, "i32-vec")) {
    return xar_t21_ts_sized("Readonly<Int32Array>", ety, kw, stbl);
  } else if (al_equal(head, "f64-vec")) {
    return xar_t21_ts_sized("Readonly<Float64Array>", ety, kw, stbl);
  } else if (al_equal(head, "f32-vec")) {
    return xar_t21_ts_sized("Readonly<Float32Array>", ety, kw, stbl);
  } else if (al_equal(head, "record")) {
    const auto r = xar_render_type_in(ety, "ts", kw, env, stbl);
    if ((al_len(r) >= int64_t{12}) && al_equal(al_sub(r, int64_t{0}, int64_t{12}), "ReadonlyMap<")) {
      return r;
    } else {
      return al_cat("Readonly<", r, ">");
    }
  } else {
    return al_cat("Readonly<", xar_render_type_in(ety, "ts", kw, env, stbl), ">");
  }
}

/// Render a borrowed parameter type in Rust (`&[T]`, `&HashMap<K, V>`, `&HashMap<Val, Val>`, `&Strbuf`, `&Buf`).
// local
[[nodiscard]] std::string xar_t21_bor_view_rust(auto ety, std::string head, auto kw, auto env, auto stbl) {
  const auto stbl_sub = xar_stbl_rust_dyn(stbl, "rust");
  if (al_equal(head, "vec")) {
    if (al_is_pair(ety)) {
      const auto args = xar_strip_eff_type_args(al_tail(ety), "vec", stbl, xar_env_to_mod_ctx(env));
      const auto elem = al_if(al_is_pair(args), [&]() { return xar_render_type_in(al_head(args), "rust", kw, env, stbl_sub); }, [&]() { return "Val"; });
      return al_cat("&[", elem, "]");
    } else {
      return "&[Val]";
    }
  } else if (al_equal(head, "i64-vec")) {
    return "&[i64]";
  } else if (al_equal(head, "u8-vec")) {
    return "&[u8]";
  } else if (al_equal(head, "i32-vec")) {
    return "&[i32]";
  } else if (al_equal(head, "f64-vec")) {
    return "&[f64]";
  } else if (al_equal(head, "f32-vec")) {
    return "&[f32]";
  } else {
    return al_cat("&", xar_render_type_in(ety, "rust", kw, env, stbl));
  }
}

/// Render a parameter type for shared targets (`py`, `js`, `ts`, `rust`), applying idiomatic borrow views for `&T`.
[[nodiscard]] std::string xar_t21_bor_view(auto ty, std::string lang, auto kw, auto env, auto stbl) {
  if (!xar_t21_bor_type_p(ty)) {
    return xar_render_type_in(ty, lang, kw, env, stbl);
  } else {
    const auto ety = xar_t21_bor_erase(ty);
    const auto head = xar_t21_bor_base_head(ty);
    if (al_equal(lang, "py")) {
      return xar_t21_bor_view_py(ety, head, kw, env, stbl);
    } else if (al_equal(lang, "ts")) {
      return xar_t21_bor_view_ts(ety, head, kw, env, stbl);
    } else if (al_equal(lang, "rust")) {
      return xar_t21_bor_view_rust(ety, head, kw, env, stbl);
    } else {
      return xar_render_type_in(ety, lang, kw, env, stbl);
    }
  }
}

/// Index of the first ` /* ` comment outside every `<...>` and `(...)` of rendered C++ type `b` (the trailing record
/// or length note that must follow the `&`), or -1. Element comments such as `std::vector<AlMap /* record */>` stay put.
// local
[[nodiscard]] int64_t xar_t21_cpp_top_cmt(std::string b, int64_t i, int64_t depth) {
  if (al_fx_add(i, int64_t{1}) >= al_len(b)) {
    return int64_t{-1};
  } else if ((al_at(b, i) == int64_t{47}) && (al_at(b, al_fx_add(i, int64_t{1})) == int64_t{42})) {
    if (depth == int64_t{0}) {
      if ((i > int64_t{0}) && (al_at(b, al_fx_sub(i, int64_t{1})) == int64_t{32})) {
        return al_fx_sub(i, int64_t{1});
      } else {
        return i;
      }
    } else {
      const auto e = al_string_find(b, "*/", al_fx_add(i, int64_t{2}));
      if (e < int64_t{0}) {
        return int64_t{-1};
      } else {
        return xar_t21_cpp_top_cmt(b, al_fx_add(e, int64_t{2}), depth);
      }
    }
  } else if ((al_at(b, i) == int64_t{60}) || (al_at(b, i) == int64_t{40})) {
    return xar_t21_cpp_top_cmt(b, al_fx_add(i, int64_t{1}), al_fx_add(depth, int64_t{1}));
  } else if (((al_at(b, i) == int64_t{62}) &&
      (!((i > int64_t{0}) && (al_at(b, al_fx_sub(i, int64_t{1})) == int64_t{45})))) ||
    (al_at(b, i) == int64_t{41})) {
    return xar_t21_cpp_top_cmt(b, al_fx_add(i, int64_t{1}), al_fx_sub(depth, int64_t{1}));
  } else {
    return xar_t21_cpp_top_cmt(b, al_fx_add(i, int64_t{1}), depth);
  }
}

/// Render a borrowed C++20 parameter type as `const T&`, keeping a trailing top-level block comment outside `&`.
[[nodiscard]] std::string xar_t21_bor_view_cpp(auto ty, auto kw, auto env, auto stbl) {
  const auto b = xar_cpp_render_type(xar_t21_bor_erase(ty), kw, env, stbl);
  const auto cpos = xar_t21_cpp_top_cmt(b, int64_t{0}, int64_t{0});
  if (cpos >= int64_t{0}) {
    return al_cat("const ", al_sub(b, int64_t{0}, cpos), "&", al_sub(b, cpos, al_len(b)));
  } else {
    return al_cat("const ", b, "&");
  }
}

/// Emit Python `from collections.abc import ...` line when rendered output uses `Sequence[` or `Mapping[`.
[[nodiscard]] std::string xar_t21_py_bor_imports(std::string body) {
  const auto has_seq = xar_str_contains_p(body, "Sequence[");
  const auto has_map = xar_str_contains_p(body, "Mapping[");
  if (al_truthy(has_seq) && al_truthy(has_map)) {
    return "from collections.abc import Mapping, Sequence\n";
  } else if (al_truthy(has_seq)) {
    return "from collections.abc import Sequence\n";
  } else if (al_truthy(has_map)) {
    return "from collections.abc import Mapping\n";
  } else {
    return "";
  }
}

/// Collect `"name: &type"` labels for every borrowed parameter of a `def` parameter list.
// local
[[nodiscard]] AlVal xar_t21_bor_param_notes(auto params, auto pnames, auto acc) {
  if ((!al_is_pair(params)) || (!al_is_pair(pnames))) {
    return al_reverse(acc);
  } else if (al_is_sym(al_head(params)) &&
    al_equal(al_string_downcase(al_str(al_head(params))), "&rest")) {
    return xar_t21_bor_param_notes(al_tail(params), pnames, acc);
  } else {
    const auto [_sym, has_ty, ty, _hp, _pr] = xar_split_typed_param(al_head(params));
    return xar_t21_bor_param_notes(
      al_tail(params),
      al_tail(pnames),
      al_if((al_truthy(has_ty) && xar_t21_bor_type_p(ty)), [&]() { return al_cons(al_cat(al_head(pnames), ": ", al_format_sexp(ty)), acc); }, [&]() { return acc; })
    );
  }
}

/// Build one comment line naming borrowed parameters for Go (`// &borrow: ...`) or Erlang (`% &borrow: ...`), or `""`.
[[nodiscard]] std::string xar_t21_bor_comment(auto params, auto pnames, std::string pfx) {
  const auto notes = xar_t21_bor_param_notes(params, pnames, nullptr);
  if (al_is_null(notes)) {
    return "";
  } else {
    return al_cat(pfx, xar_sanitize_comment(al_string_join(notes, ", "), nullptr), "\n");
  }
}

/// Build the per-parameter boolean list indicating which parameter positions of a `def` are `&` borrows.
// local
[[nodiscard]] AlVal xar_t21_param_bor_flags(auto ps, auto acc) {
  if (!al_is_pair(ps)) {
    return al_reverse(acc);
  } else if (al_is_sym(al_head(ps)) && al_equal(al_string_downcase(al_str(al_head(ps))), "&rest")) {
    return xar_t21_param_bor_flags(al_tail(ps), acc);
  } else {
    const auto [_sym, has_ty, ty, _hp, _pr] = xar_split_typed_param(al_head(ps));
    return xar_t21_param_bor_flags(
      al_tail(ps),
      al_cons(al_and(has_ty, [&]() -> AlVal { return xar_t21_bor_type_p(ty); }), acc)
    );
  }
}

/// True when any entry in boolean list `xs` is non-nil.
// local
[[nodiscard]] bool xar_t21_any_true_p(auto xs) {
  if (al_is_null(xs)) {
    return false;
  } else if (al_truthy(al_head(xs))) {
    return true;
  } else {
    return xar_t21_any_true_p(al_tail(xs));
  }
}

/// Prescan all top-level and module definitions to record `__borfn_<key>` borrow-slot flags in `stbl`.
[[nodiscard]] AlVal xar_t21_prescan_borfns(auto forms, auto stbl, auto mod_pfx) {
  if (!al_is_pair(forms)) {
    return stbl;
  } else {
    const auto f = al_head(forms);
    const auto rem = al_tail(forms);
    if (!(al_is_pair(f) && al_is_sym(al_head(f)))) {
      return xar_t21_prescan_borfns(rem, stbl, mod_pfx);
    } else {
      const auto hn = al_string_downcase(al_str(al_head(f)));
      const auto flen = xar_proper_list_len(f);
      if (al_equal(hn, "module") && (flen >= int64_t{2}) && al_is_sym(al_head(al_tail(f)))) {
        return xar_t21_prescan_borfns(
          rem,
          xar_t21_prescan_borfns(
            al_tail(al_tail(f)),
            stbl,
            al_string_downcase(al_str(al_head(al_tail(f))))
          ),
          mod_pfx
        );
      } else if ((flen >= int64_t{3}) &&
        (al_equal(hn, "def") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun-local")) &&
        al_truthy(xar_fn_hdr_p(al_head(al_tail(f)))) &&
        al_is_pair(al_head(al_tail(al_tail(f))))) {
        const auto [_fsym, fraw, _tps] = xar_split_fn_hdr(al_head(al_tail(f)));
        const auto flags = xar_t21_param_bor_flags(al_head(al_tail(al_tail(f))), nullptr);
        const auto low = al_string_downcase(fraw);
        const auto key = al_if(al_is_null(mod_pfx), [&]() { return low; }, [&]() { return al_cat(mod_pfx, "/", low); });
        return xar_t21_prescan_borfns(
          rem,
          al_if(xar_t21_any_true_p(flags), [&]() { return al_put(stbl, al_cat("__borfn_", key), flags); }, [&]() { return stbl; }),
          mod_pfx
        );
      } else {
        return xar_t21_prescan_borfns(rem, stbl, mod_pfx);
      }
    }
  }
}

/// Resolve the `__borfn_<key>` borrow-slot list for callee `raw` in `env`/`stbl`, or `nil` if none or locally shadowed.
[[nodiscard]] AlVal xar_t21_rust_bor_slots(std::string raw, auto env, auto stbl) {
  if (al_is_null(stbl) ||
    (!al_is_str(raw)) ||
    ((!al_is_null(env)) &&
      al_truthy([&]() -> AlVal {
        const auto u = xar_env_used(env);
        return ((!al_is_null(u)) && al_has(u, al_cat("__xar_loc_", raw)));
      }()))) {
    return nullptr;
  } else {
    const auto low = al_string_downcase(raw);
    const auto sl = xar_last_slash_loop(low, int64_t{0}, al_len(low), int64_t{-1});
    if (sl > int64_t{0}) {
      const auto pfx = al_sub(low, int64_t{0}, sl);
      const auto mem = al_sub(low, al_fx_add(sl, int64_t{1}), al_len(low));
      const auto al = al_if(al_is_null(env), [&]() { return nullptr; }, [&]() { return xar_env_aliases(env); });
      const auto tm = al_if(al_is_null(al), [&]() { return pfx; }, [&]() { return al_map_get_or(al, pfx, pfx); });
      return al_or(
        al_get(stbl, al_cat("__borfn_", tm, "/", mem)),
        [&]() -> AlVal {
          return al_get(stbl, al_cat("__borfn_", low));
        }
      );
    } else {
      const auto cm = al_if(al_is_null(env), [&]() { return nullptr; }, [&]() { return xar_env_curmod(env); });
      const auto hcm = al_if(al_is_null(cm), [&]() { return nullptr; }, [&]() { return al_get(stbl, al_cat("__borfn_", cm, "/", low)); });
      if (!al_is_null(hcm)) {
        return hcm;
      } else {
        const auto uq = al_if(al_is_null(env), [&]() { return nullptr; }, [&]() { return xar_env_unqual(env); });
        const auto tm = al_if(al_is_null(uq), [&]() { return nullptr; }, [&]() { return al_get(uq, low); });
        const auto huq = al_if(al_is_null(tm), [&]() { return nullptr; }, [&]() { return al_get(stbl, al_cat("__borfn_", tm, "/", low)); });
        if (!al_is_null(huq)) {
          return huq;
        } else {
          return al_get(stbl, al_cat("__borfn_", low));
        }
      }
    }
  }
}

/// Build the initial `__cur_bor_vars` map (`low-name -> base-head`) from a Rust function's parameters.
// local
[[nodiscard]] AlVal xar_t21_bor_vars_loop(auto ps, auto acc) {
  if (!al_is_pair(ps)) {
    return acc;
  } else if (al_is_sym(al_head(ps)) && al_equal(al_string_downcase(al_str(al_head(ps))), "&rest")) {
    return xar_t21_bor_vars_loop(al_tail(ps), acc);
  } else {
    const auto [sym, has_ty, ty, _hp, _pr] = xar_split_typed_param(al_head(ps));
    const auto nm = al_string_downcase(al_str(sym));
    return xar_t21_bor_vars_loop(
      al_tail(ps),
      al_if((al_truthy(has_ty) && xar_t21_bor_type_p(ty)), [&]() { return al_put(acc, nm, xar_t21_bor_base_head(ty)); }, [&]() { return acc; })
    );
  }
}

/// Attach `__cur_bor_vars` to `stbl` for a Rust function body (clearing any enclosing borrow-var map).
[[nodiscard]] AlVal xar_t21_rust_bor_vars(auto params, auto stbl) {
  const auto bm = xar_t21_bor_vars_loop(params, AlMap{});
  return al_put(al_if(al_is_null(stbl), [&]() { return AlMap{}; }, [&]() { return stbl; }), "__cur_bor_vars", bm);
}

/// Update `__cur_bor_vars` across a Rust `let` or `par-let` binding list (propagating borrow aliases, clearing shadows).
// local
[[nodiscard]] AlVal xar_t21_bor_let_loop(auto bnds, auto outer_bm, auto acc) {
  if (!al_is_pair(bnds)) {
    return acc;
  } else {
    const auto b = al_head(bnds);
    const auto lhs = al_if(al_is_pair(b), [&]() { return al_head(b); }, [&]() { return b; });
    const auto rhs = al_if((al_is_pair(b) && al_is_pair(al_tail(b))), [&]() { return al_head(al_tail(b)); }, [&]() { return nullptr; });
    const auto [sym, _ht, _ty] = xar_split_let_lhs(lhs);
    const auto nm = al_string_downcase(al_str(sym));
    const auto rtag = al_if((al_is_sym(rhs) && (!al_is_null(rhs))), [&]() { return al_get(outer_bm, al_string_downcase(al_str(rhs))); }, [&]() { return nullptr; });
    return xar_t21_bor_let_loop(
      al_tail(bnds),
      outer_bm,
      al_if(al_is_str(rtag), [&]() { return al_put(acc, nm, rtag); }, [&]() { return al_del(acc, nm); })
    );
  }
}

/// Update `__cur_bor_vars` sequentially across a Rust `let*` binding list.
// local
[[nodiscard]] AlVal xar_t21_bor_letstar_loop(auto bnds, auto bm) {
  if (!al_is_pair(bnds)) {
    return bm;
  } else {
    const auto b = al_head(bnds);
    const auto lhs = al_if(al_is_pair(b), [&]() { return al_head(b); }, [&]() { return b; });
    const auto rhs = al_if((al_is_pair(b) && al_is_pair(al_tail(b))), [&]() { return al_head(al_tail(b)); }, [&]() { return nullptr; });
    const auto [sym, _ht, _ty] = xar_split_let_lhs(lhs);
    const auto nm = al_string_downcase(al_str(sym));
    const auto rtag = al_if((al_is_sym(rhs) && (!al_is_null(rhs))), [&]() { return al_get(bm, al_string_downcase(al_str(rhs))); }, [&]() { return nullptr; });
    return xar_t21_bor_letstar_loop(
      al_tail(bnds),
      al_if(al_is_str(rtag), [&]() { return al_put(bm, nm, rtag); }, [&]() { return al_del(bm, nm); })
    );
  }
}

/// Propagate or shadow `__cur_bor_vars` in `stbl` for Rust `let` / `par-let` / `let*` scopes.
[[nodiscard]] AlVal xar_t21_rust_bor_let_vars(auto stbl, auto bnds, bool is_star) {
  if (al_is_null(stbl) || (!(al_has(stbl, "__cur_bor_vars")))) {
    return stbl;
  } else {
    const auto bm = al_get(stbl, "__cur_bor_vars");
    if (al_is_null(bm) || (al_len(bm) == int64_t{0})) {
      return stbl;
    } else {
      return al_put(stbl, "__cur_bor_vars", al_if(is_star, [&]() { return xar_t21_bor_letstar_loop(bnds, bm); }, [&]() { return xar_t21_bor_let_loop(bnds, bm, bm); }));
    }
  }
}

/// Clear shadowed parameter names from `__cur_bor_vars` inside a Rust `lambda` or `mv-let`.
// local
[[nodiscard]] AlVal xar_t21_bor_del_params(auto ps, auto bm) {
  if (!al_is_pair(ps)) {
    return bm;
  } else if (al_is_sym(al_head(ps)) && al_equal(al_string_downcase(al_str(al_head(ps))), "&rest")) {
    return xar_t21_bor_del_params(al_tail(ps), bm);
  } else {
    const auto [sym, _ht, _ty] = xar_split_typed_item(al_head(ps));
    return xar_t21_bor_del_params(al_tail(ps), al_del(bm, al_string_downcase(al_str(sym))));
  }
}

/// Remove shadowed binder names from `__cur_bor_vars` in `stbl`.
[[nodiscard]] AlVal xar_t21_rust_bor_shadow(auto stbl, auto ps) {
  if (al_is_null(stbl) || (!(al_has(stbl, "__cur_bor_vars")))) {
    return stbl;
  } else {
    const auto bm = al_get(stbl, "__cur_bor_vars");
    if (al_is_null(bm) || (al_len(bm) == int64_t{0})) {
      return stbl;
    } else {
      return al_put(stbl, "__cur_bor_vars", xar_t21_bor_del_params(ps, bm));
    }
  }
}

/// Collect binder variable symbols from a list of match sub-patterns.
// local
[[nodiscard]] AlVal xar_t21_pat_binders_list(auto ps, auto acc) {
  if (!al_is_pair(ps)) {
    return acc;
  } else {
    return xar_t21_pat_binders_list(al_tail(ps), xar_t21_pat_binders(al_head(ps), acc));
  }
}

/// Collect binder variable symbols from `(record ...)` pattern fields (supporting `:k`, `(:k)`, `(:k pat)`, and `:opt`).
// local
[[nodiscard]] AlVal xar_t21_pat_rec_binders(auto fs, auto acc) {
  if (!al_is_pair(fs)) {
    return acc;
  } else {
    const auto f = al_head(fs);
    return xar_t21_pat_rec_binders(
      al_tail(fs),
      [&]() -> AlVal {
        if (al_eq(f, al_sym("&open"))) {
          return acc;
        } else if (al_is_sym(f) && (al_len(al_str(f)) > int64_t{1}) && (al_at_c<0>(al_str(f)) == int64_t{58})) {
          return al_cons(al_sym(al_sub(al_str(f), int64_t{1}, al_len(al_str(f)))), acc);
        } else if (al_is_pair(f)) {
          const auto n = xar_proper_list_len(f);
          const auto k = al_head(f);
          const auto ks = al_if(al_is_sym(k), [&]() { return al_str(k); }, [&]() { return ""; });
          const auto opt = (al_is_pair(al_tail(f)) && al_eq(al_head(al_tail(f)), al_sym(":opt")));
          if ((n == int64_t{1}) && (al_len(ks) > int64_t{1}) && (al_at_c<0>(ks) == int64_t{58})) {
            return al_cons(al_sym(al_sub(ks, int64_t{1}, al_len(ks))), acc);
          } else if (al_truthy(opt) && al_is_pair(al_tail(al_tail(f)))) {
            return xar_t21_pat_binders(al_nth(int64_t{2}, f), acc);
          } else if ((!al_truthy(opt)) && al_is_pair(al_tail(f))) {
            return xar_t21_pat_binders(al_head(al_tail(f)), acc);
          } else {
            return acc;
          }
        } else {
          return acc;
        }
      }()
    );
  }
}

/// Collect all binder variable symbols introduced by a `match`/`recv-match` pattern so shadowed Rust borrows are cleared.
[[nodiscard]] AlVal xar_t21_pat_binders(auto pat, auto acc) {
  if (al_is_null(pat) || al_eq(pat, true) || al_is_int(pat) || al_is_str(pat)) {
    return acc;
  } else if (al_is_sym(pat)) {
    const auto s = al_str(pat);
    if (al_equal(s, "_") ||
      al_equal(s, "else") ||
      al_equal(s, "nil") ||
      al_equal(s, "t") ||
      ((al_len(s) > int64_t{0}) && (al_at_c<0>(s) == int64_t{58}))) {
      return acc;
    } else {
      return al_cons(pat, acc);
    }
  } else if (al_is_pair(pat) && al_is_sym(al_head(pat))) {
    const auto hn = al_string_downcase(al_str(al_head(pat)));
    const auto args = al_tail(pat);
    if (al_equal(hn, "quote") || al_equal(hn, "quasiquote")) {
      return acc;
    } else if (al_equal(hn, ":")) {
      if (al_is_pair(args)) {
        return xar_t21_pat_binders(al_head(args), acc);
      } else {
        return acc;
      }
    } else if (al_equal(hn, "record")) {
      return xar_t21_pat_rec_binders(args, acc);
    } else {
      return xar_t21_pat_binders_list(args, acc);
    }
  } else if (al_is_pair(pat)) {
    return xar_t21_pat_binders_list(pat, acc);
  } else {
    return acc;
  }
}

/// True when raw expression `arg` is a borrowed variable in the current Rust function (`__cur_bor_vars`).
[[nodiscard]] bool xar_t21_rust_is_bor_var_p(auto arg, auto stbl) {
  return (al_is_sym(arg) &&
    (!al_is_null(arg)) &&
    (!al_is_null(stbl)) &&
    al_truthy([&]() -> AlVal {
      const auto bm = al_get(stbl, "__cur_bor_vars");
      return ((!al_is_null(bm)) && al_is_str(al_get(bm, al_string_downcase(al_str(arg)))));
    }()));
}

/// Wrap Rust call arguments in `&arg` for `&` borrow slots, leaving re-lent borrowed variables bare.
[[nodiscard]] AlVal xar_t21_rust_bor_call_args(auto raw_args, auto vals, auto slots, auto stbl, auto acc) {
  if (al_is_null(vals)) {
    return al_reverse(acc);
  } else {
    const auto raw = al_if(al_is_pair(raw_args), [&]() { return al_head(raw_args); }, [&]() { return nullptr; });
    const auto v = al_head(vals);
    const auto is_bor = al_and(al_is_pair(slots), [&]() -> AlVal { return al_head(slots); });
    const auto nv = al_if((al_truthy(is_bor) && (!(xar_t21_rust_is_bor_var_p(raw, stbl)))), [&]() { return al_cat("&", xar_wrap_recv(v)); }, [&]() { return v; });
    return xar_t21_rust_bor_call_args(
      al_if(al_is_pair(raw_args), [&]() { return al_tail(raw_args); }, [&]() { return nullptr; }),
      al_tail(vals),
      al_if(al_is_pair(slots), [&]() { return al_tail(slots); }, [&]() { return nullptr; }),
      stbl,
      al_cons(nv, acc)
    );
  }
}


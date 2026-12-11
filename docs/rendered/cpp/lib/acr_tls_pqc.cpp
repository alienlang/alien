// [Alien pure view (cpp) | 20 fns, 0 structs | 0 effectful]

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
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
template <typename C> inline std::string al_bytes_concat(const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; for (const auto& s : xs) out += al_str(s); return out;
  } else { (void)xs; return {}; }
}
inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }

namespace acr_tls_pqc {

// export: tls-record-seal, tls-record-open, tls-next-traffic, tls-mldsa-level, tls-mldsa-scheme-kind, tls-mldsa-sign, tls-mldsa-verify, tls-pqc-self-check, tls-slot-alg, tls-slot-klen-tag, tls-slot-from-key, tls-slot-seal, tls-slot-open, tls-slot-next-traffic, tls-slot-wipe-all!

// using namespace acr_tls_crypto  (import acr_tls_crypto)
// namespace r = result  (import result)
// namespace mldsa = crypto_mldsa  (import crypto_mldsa)

/// AEAD inputs inside the RFC 8446 / SP 800-38D limits for a record key: 12-byte nonce, plaintext under 2^32-2 blocks.
// local
[[nodiscard]] bool record_inputs_ok(std::string key, std::string nonce, int64_t n) {
  const auto kl = al_len(key);
  return (((kl == int64_t{16}) ||
      (kl == int64_t{32}) ||
      ((kl == int64_t{33}) && (al_at_c<32>(key) == int64_t{2}))) &&
    (al_len(nonce) == int64_t{12}) &&
    (n >= int64_t{0}) &&
    (n <= int64_t{68719476704LL}));
}

/// Seal plaintext as ciphertext || 16-byte tag under the record key's suite: AES-128-GCM (16 bytes),
/// ChaCha20-Poly1305 (32 bytes) or AES-256-GCM (32 key bytes plus the 0x02 suite byte); errors on invalid inputs.
[[nodiscard]] std::string tls_record_seal(std::string key, std::string nonce, std::string aad, std::string plaintext) {
  if (!(record_inputs_ok(key, nonce, al_len(plaintext)))) {
    throw std::runtime_error(al_str("TLS record AEAD: invalid key or nonce"));
  } else if (al_len(key) == int64_t{16}) {
    return bytes_aes128_gcm_seal(key, nonce, aad, plaintext);
  } else if (al_len(key) == int64_t{33}) {
    return bytes_aes256_gcm_seal(al_sub(key, int64_t{0}, int64_t{32}), nonce, aad, plaintext);
  } else {
    return bytes_chacha20_poly1305_seal(key, nonce, aad, plaintext);
  }
}

/// Open ciphertext || tag under the record key's suite; nil on malformed input or authentication failure.
[[nodiscard]] std::optional<std::string> tls_record_open(std::string key, std::string nonce, std::string aad, std::string ct) {
  if ((al_len(ct) < int64_t{16}) ||
    (!(record_inputs_ok(key, nonce, al_fx_sub(al_len(ct), int64_t{16}))))) {
    return std::nullopt;
  } else if (al_len(key) == int64_t{16}) {
    return bytes_aes128_gcm_open(key, nonce, aad, ct);
  } else if (al_len(key) == int64_t{33}) {
    return bytes_aes256_gcm_open(al_sub(key, int64_t{0}, int64_t{32}), nonce, aad, ct);
  } else {
    return bytes_chacha20_poly1305_open(key, nonce, aad, ct);
  }
}

/// RFC 8446 7.2 KeyUpdate for the suite of record key key: the "traffic upd" successor of secret (Hash.length
/// bytes) with its record key and IV, as #(secret key iv).
[[nodiscard]] std::tuple<std::string, std::string, std::string> tls_next_traffic(std::string secret, std::string key) {
  const auto cipher = tls_key_cipher(key);
  const auto hl = tls_cipher_hash_len(cipher);
  const auto next = hkdf_expand_label_h(hl, secret, "traffic upd", "", hl);
  return std::make_tuple(next, tls_traffic_key(cipher, next), tls_traffic_iv(cipher, next));
}

/// SecretSlot AEAD alg ID for a TLS 1.3 cipher suite: 4865->1 (AES-128-GCM), 4866->2 (AES-256-GCM), 4867->3 (ChaCha20).
[[nodiscard]] int64_t tls_slot_alg(int64_t cipher) {
  if (cipher == int64_t{4865}) {
    return int64_t{1};
  } else if (cipher == int64_t{4866}) {
    return int64_t{2};
  } else {
    return int64_t{3};
  }
}

/// Tagged key length matching tls-record-limit: 16 (AES-128-GCM), 33 (AES-256-GCM), 32 (ChaCha20-Poly1305).
[[nodiscard]] int64_t tls_slot_klen_tag(int64_t cipher) {
  if (cipher == int64_t{4865}) {
    return int64_t{16};
  } else if (cipher == int64_t{4866}) {
    return int64_t{33};
  } else {
    return int64_t{32};
  }
}

/// Build an RFC 8446 Section 7.1 HkdfLabel info string for secret-slot-hkdf-expand / -iv12.
// local
[[nodiscard]] std::string tls_hkdf_label_info(int64_t out_len, std::string label) {
  const auto full = al_cat("tls13 ", label);
  return al_cat(al_bytes_byte((al_shr(out_len, int64_t{8}) & int64_t{255})), al_bytes_byte((out_len & int64_t{255})), al_bytes_byte(al_len(full)), full, al_bytes_byte(int64_t{0}));
}

/// Move a TLS traffic key (16 B, 32 B, or 33 B tagged AES-256) into a non-moving SecretSlot (0 if empty).
[[nodiscard]] int64_t tls_slot_from_key(std::string k) {
  const auto n = al_len(k);
  if (n == int64_t{0}) {
    return int64_t{0};
  } else if (n == int64_t{33}) {
    return secret_slot_from_bytes(al_sub(k, int64_t{0}, int64_t{32}));
  } else {
    return secret_slot_from_bytes(k);
  }
}

/// Seal a TLS record reading the key directly from non-moving SecretSlot (zero GC-heap key copy).
[[nodiscard]] std::string tls_slot_seal(int64_t cipher, int64_t slot, std::string nonce, std::string aad, std::string plaintext) {
  if ((slot <= int64_t{0}) ||
    (!(al_len(nonce) == int64_t{12})) ||
    (al_len(plaintext) > int64_t{68719476704LL})) {
    throw std::runtime_error(al_str("TLS slot AEAD: invalid slot or nonce"));
  } else {
    return secret_slot_aead_seal(tls_slot_alg(cipher), slot, nonce, aad, plaintext);
  }
}

/// Open a TLS record reading the key directly from non-moving SecretSlot; nil on auth failure.
[[nodiscard]] std::optional<std::string> tls_slot_open(int64_t cipher, int64_t slot, std::string nonce, std::string aad, std::string ct) {
  if ((slot <= int64_t{0}) || (al_len(ct) < int64_t{16}) || (!(al_len(nonce) == int64_t{12}))) {
    return std::nullopt;
  } else {
    return secret_slot_aead_open(tls_slot_alg(cipher), slot, nonce, aad, ct);
  }
}

/// RFC 8446 Section 7.2 KeyUpdate directly SecretSlot -> SecretSlot: derives next traffic secret, key, and 12-B IV
/// without materializing any secret or key on the GC heap, then deterministically wipes old sec-slot and key-slot.
[[nodiscard]] std::tuple<int64_t, int64_t, std::string> tls_slot_next_traffic(int64_t cipher, int64_t sec_slot, int64_t key_slot) {
  const auto halg = ((cipher == int64_t{4866}) ? int64_t{2} : int64_t{1});
  const auto hl = ((cipher == int64_t{4866}) ? int64_t{48} : int64_t{32});
  const auto kl = ((cipher == int64_t{4865}) ? int64_t{16} : int64_t{32});
  const auto nsec = secret_slot_hkdf_expand(halg, sec_slot, tls_hkdf_label_info(hl, "traffic upd"), hl);
  const auto nkey = secret_slot_hkdf_expand(halg, nsec, tls_hkdf_label_info(kl, "key"), kl);
  const auto niv = secret_slot_hkdf_iv12(halg, nsec, tls_hkdf_label_info(int64_t{12}, "iv"));
  [[maybe_unused]] const auto _w1 = al_if((key_slot > int64_t{0}), [&]() { return secret_slot_wipe_bang(key_slot); }, [&]() { return nullptr; });
  [[maybe_unused]] const auto _w2 = al_if((sec_slot > int64_t{0}), [&]() { return secret_slot_wipe_bang(sec_slot); }, [&]() { return nullptr; });
  return std::make_tuple(nsec, nkey, niv);
}

/// Deterministically wipe up to four SecretSlots (0 entries are no-ops).
[[nodiscard]] bool tls_slot_wipe_all_bang(int64_t s1, int64_t s2, int64_t s3, int64_t s4) {
  [[maybe_unused]] const auto _1 = al_if((s1 > int64_t{0}), [&]() { return secret_slot_wipe_bang(s1); }, [&]() { return nullptr; });
  [[maybe_unused]] const auto _2 = al_if((s2 > int64_t{0}), [&]() { return secret_slot_wipe_bang(s2); }, [&]() { return nullptr; });
  [[maybe_unused]] const auto _3 = al_if((s3 > int64_t{0}), [&]() { return secret_slot_wipe_bang(s3); }, [&]() { return nullptr; });
  [[maybe_unused]] const auto _4 = al_if((s4 > int64_t{0}), [&]() { return secret_slot_wipe_bang(s4); }, [&]() { return nullptr; });
  return true;
}

/// FIPS 204 parameter set of an ML-DSA key kind ('mldsa44, 'mldsa65, 'mldsa87), else 0.
[[nodiscard]] int64_t tls_mldsa_level(AlSym kind) {
  if (al_eq(kind, al_sym("mldsa44"))) {
    return int64_t{44};
  } else if (al_eq(kind, al_sym("mldsa65"))) {
    return int64_t{65};
  } else if (al_eq(kind, al_sym("mldsa87"))) {
    return int64_t{87};
  } else {
    return int64_t{0};
  }
}

/// Key kind of an ML-DSA SignatureScheme (0x0904, 0x0905, 0x0906), else 'none.
[[nodiscard]] AlSym tls_mldsa_scheme_kind(int64_t scheme) {
  if (scheme == int64_t{2308}) {
    return al_sym("mldsa44");
  } else if (scheme == int64_t{2309}) {
    return al_sym("mldsa65");
  } else if (scheme == int64_t{2310}) {
    return al_sym("mldsa87");
  } else {
    return al_sym("none");
  }
}

/// Hedged pure ML-DSA signature (empty context) over the RFC 8446 4.4.3 CertificateVerify content msg with the
/// 32-byte seed xi and a fresh 32-byte rnd; nil for a non-ML-DSA kind or malformed key.
[[nodiscard]] std::optional<std::string> tls_mldsa_sign(AlSym kind, std::string xi, std::string msg, std::string rnd) {
  const auto lvl = tls_mldsa_level(kind);
  if ((lvl == int64_t{0}) || (!(al_len(xi) == int64_t{32})) || (!(al_len(rnd) == int64_t{32}))) {
    return std::nullopt;
  } else {
    (void)(mldsa::mldsa_sign(lvl, xi, msg, "", rnd));
    if (false) {
      return sig;
    }
    if (false) {
      return std::nullopt;
    }
    return std::nullopt;
  }
}

/// Verify a pure ML-DSA signature (empty context) of kind over msg with public key pk (strict FIPS 204 lengths).
[[nodiscard]] bool tls_mldsa_verify(AlSym kind, std::string pk, std::string msg, std::string sig) {
  const auto lvl = tls_mldsa_level(kind);
  return ((lvl > int64_t{0}) && al_truthy(mldsa::mldsa_verify(lvl, pk, msg, "", sig)));
}

/// Value of one ASCII hex digit.
// local
[[nodiscard]] int64_t hex_val(int64_t c) {
  if (c <= int64_t{57}) {
    return al_fx_sub(c, int64_t{48});
  } else {
    return al_fx_sub(c, int64_t{87});
  }
}

/// Decode a lowercase hex fixture.
// local
[[nodiscard]] std::string unhex(std::string s, int64_t i, std::vector<std::string> acc) {
  if (i >= al_len(s)) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    return unhex(
      s,
      al_fx_add(i, int64_t{2}),
      al_cons(al_bytes_byte((al_shl(hex_val(al_at(s, i)), int64_t{4}) | hex_val(al_at(s, al_fx_add(i, int64_t{1}))))), acc)
    );
  }
}

/// n copies of byte b.
// local
[[nodiscard]] std::string bytes_repeat_byte(int64_t b, int64_t n) {
  if (n <= int64_t{0}) {
    return "";
  } else {
    return al_cat(al_bytes_byte(b), bytes_repeat_byte(b, al_fx_sub(n, int64_t{1})));
  }
}

/// FIPS 180-4 SHA-384 "abc", RFC 4231 HMAC-SHA384 test cases 1 and 6, NIST GCM test cases 13 and 14 (AES-256),
/// tagged-key tamper and untagged 33-byte key rejection, and the SHA-384 KeyUpdate successor lengths.
[[nodiscard]] bool tls_pqc_self_check() {
  const auto k = al_cat(zero_bytes(int64_t{32}), al_bytes_byte(int64_t{2}));
  const auto iv = zero_bytes(int64_t{12});
  const auto tc13 = tls_record_seal(k, iv, "", "");
  const auto tc14 = tls_record_seal(k, iv, "", zero_bytes(int64_t{16}));
  const auto bad = al_cat(al_sub(tc14, int64_t{0}, int64_t{31}), al_bytes_byte((al_at_c<31>(tc14) ^ int64_t{1})));
  const auto sec = zero_bytes(int64_t{48});
  const auto nx = tls_next_traffic(sec, k);
  return (al_equal(sha384_impl("abc"), unhex(
      al_cat("cb00753f45a35e8bb5a03d699ac65007272c32ab0eded1631a8b605a43ff5bed", "8086072ba1e7cc2358baeca134c825a7"),
      int64_t{0},
      {}
    )) &&
    al_equal(hmac_sha384_impl(
      unhex("0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b", int64_t{0}, {}),
      "Hi There"
    ), unhex(
      al_cat("afd03944d84895626b0825f4ab46907f15f9dadbe4101ec682aa034c7cebc59c", "faea9ea9076ede7f4af152e8b2fa9cb6"),
      int64_t{0},
      {}
    )) &&
    al_equal(hmac_sha384_impl(
      bytes_repeat_byte(int64_t{170}, int64_t{131}),
      "Test Using Larger Than Block-Size Key - Hash Key First"
    ), unhex(
      al_cat("4ece084485813e9088d2c63a041bc5b44f9ef1012a2b588f3cd11f05033ac4c6", "0c2ef6ab4030fe8296248df163f44952"),
      int64_t{0},
      {}
    )) &&
    al_equal(tc13, unhex("530f8afbc74536b9a963b4f1c4cb738b", int64_t{0}, {})) &&
    al_equal(tc14, unhex(
      "cea7403d4d606b6e074ec5d3baf39d18d0d1c8a799996bf0265b98b5d48ab919",
      int64_t{0},
      {}
    )) &&
    al_equal(tls_record_open(k, iv, "", tc14), zero_bytes(int64_t{16})) &&
    al_is_null(tls_record_open(k, iv, "", bad)) &&
    al_is_null(tls_record_open(k, iv, "x", tc14)) &&
    al_is_null(tls_record_open(
      al_cat(zero_bytes(int64_t{32}), al_bytes_byte(int64_t{1})),
      iv,
      "",
      tc14
    )) &&
    (tls_key_cipher(k) == int64_t{4866}) &&
    (al_len(al_at_c<0>(nx)) == int64_t{48}) &&
    (al_len(al_at_c<1>(nx)) == int64_t{33}) &&
    (al_len(al_at_c<2>(nx)) == int64_t{12}) &&
    al_equal(al_at_c<0>(nx), hkdf_expand_label_h(int64_t{48}, sec, "traffic upd", "", int64_t{48})) &&
    (tls_mldsa_level(tls_mldsa_scheme_kind(int64_t{2309})) == int64_t{65}) &&
    al_eq(tls_mldsa_scheme_kind(int64_t{2055}), al_sym("none")));
}

}  // namespace acr_tls_pqc


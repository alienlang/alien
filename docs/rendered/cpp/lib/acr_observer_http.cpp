// [Alien pure view (cpp) | 21 fns, 1 structs | 0 effectful]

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
template <typename C> inline std::string al_bytes_concat(const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; for (const auto& s : xs) out += al_str(s); return out;
  } else { (void)xs; return {}; }
}
inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }

namespace acr_observer_http {

// export: queryparamres, qpmissing, qpfound, qpduplicate, parse-nonneg-i64, parse-pos-i64, const-time-eq-p, origin-loopback-syntax-p, allowed-origin-p, host-header-ok-p, parse-unique-query-param, json-escape-str, json-str, html-escape-str, bytes-to-hex

/// Result of parsing a unique HTTP query parameter (distinguishing missing, found, and duplicate).
struct QpMissing {};

struct QpFound {
  std::string val;
};

struct QpDuplicate {};

using QueryParamRes = std::variant<QpMissing, QpFound, QpDuplicate>;

/// Convert a 4-bit nibble 0..15 into its lowercase hexadecimal ASCII character.
// local
[[nodiscard]] std::string hex_digit(int64_t n) {
  return al_bytes_byte(al_if((n < int64_t{10}), [&]() { return al_fx_add(int64_t{48}, n); }, [&]() { return al_fx_add(int64_t{87}, n); }));
}

/// Escape a single byte according to RFC 8259 JSON string rules.
// local
[[nodiscard]] std::string json_escape_byte(int64_t b) {
  if (b == int64_t{34}) {
    return "\\\"";
  } else if (b == int64_t{92}) {
    return "\\\\";
  } else if (b == int64_t{8}) {
    return "\\b";
  } else if (b == int64_t{12}) {
    return "\\f";
  } else if (b == int64_t{10}) {
    return "\\n";
  } else if (b == int64_t{13}) {
    return "\\r";
  } else if (b == int64_t{9}) {
    return "\\t";
  } else if (b < int64_t{32}) {
    return al_cat("\\u00", hex_digit(al_shr(b, int64_t{4})), hex_digit((b & int64_t{15})));
  } else {
    return al_bytes_byte(b);
  }
}

/// Tail-recursively escape bytes of s for RFC 8259 JSON string output.
// local
[[nodiscard]] std::string json_escape_loop(std::string s, int64_t i, int64_t n, std::vector<std::string> acc) {
  if (i >= n) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    return json_escape_loop(
      s,
      al_fx_add(i, int64_t{1}),
      n,
      al_cons(json_escape_byte(al_at(s, i)), acc)
    );
  }
}

/// Escape string s for safe embedding inside double-quoted RFC 8259 JSON strings.
[[nodiscard]] std::string json_escape_str(std::string s) {
  return json_escape_loop(s, int64_t{0}, al_len(s), {});
}

/// Wrap string s in double quotes with full RFC 8259 JSON escaping.
[[nodiscard]] std::string json_str(std::string s) {
  return al_cat("\"", json_escape_str(s), "\"");
}

/// Escape a single byte for safe HTML text and attribute rendering (XSS prevention).
// local
[[nodiscard]] std::string html_escape_byte(int64_t b) {
  if (b == int64_t{38}) {
    return "&amp;";
  } else if (b == int64_t{60}) {
    return "&lt;";
  } else if (b == int64_t{62}) {
    return "&gt;";
  } else if (b == int64_t{34}) {
    return "&quot;";
  } else if (b == int64_t{39}) {
    return "&#39;";
  } else {
    return al_bytes_byte(b);
  }
}

/// Tail-recursively escape bytes of s for HTML XSS safety.
// local
[[nodiscard]] std::string html_escape_loop(std::string s, int64_t i, int64_t n, std::vector<std::string> acc) {
  if (i >= n) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    return html_escape_loop(
      s,
      al_fx_add(i, int64_t{1}),
      n,
      al_cons(html_escape_byte(al_at(s, i)), acc)
    );
  }
}

/// Escape HTML metacharacters (&, <, >, ", ') to prevent XSS injection.
[[nodiscard]] std::string html_escape_str(std::string s) {
  return html_escape_loop(s, int64_t{0}, al_len(s), {});
}

/// Encode raw binary bytes as a lowercase hexadecimal string.
// local
[[nodiscard]] std::string bytes_to_hex_loop(std::string b, int64_t i, int64_t n, std::vector<std::string> acc) {
  if (i >= n) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    const auto v = al_at(b, i);
    return bytes_to_hex_loop(
      b,
      al_fx_add(i, int64_t{1}),
      n,
      al_cons(hex_digit((v & int64_t{15})), al_cons(hex_digit(al_shr(v, int64_t{4})), acc))
    );
  }
}

/// Encode raw bytes as lowercase hexadecimal (two characters per byte, high nibble first).
[[nodiscard]] std::string bytes_to_hex(std::string b) {
  return bytes_to_hex_loop(b, int64_t{0}, al_len(b), {});
}

/// Constant-time byte comparison loop accumulating XOR differences across all bytes.
// local
[[nodiscard]] bool const_time_eq_loop(std::string a, std::string b, int64_t i, int64_t n, int64_t diff) {
  if (i >= n) {
    return (diff == int64_t{0});
  } else {
    return const_time_eq_loop(
      a,
      b,
      al_fx_add(i, int64_t{1}),
      n,
      (diff | (al_at(a, i) ^ al_at(b, i)))
    );
  }
}

/// Constant-time equality check for non-empty secret tokens; returns nil if empty or length differs.
[[nodiscard]] bool const_time_eq_p(std::string a, std::string b) {
  const auto na = al_len(a);
  const auto nb = al_len(b);
  if ((na <= int64_t{0}) || (!(na == nb))) {
    return false;
  } else {
    return const_time_eq_loop(a, b, int64_t{0}, na, int64_t{0});
  }
}

/// Parse a non-negative base-10 ASCII integer strictly within signed 61-bit fixnum (<= 2^60 - 1).
/// Returns -1 on non-digit bytes or overflow (never wraps 2^61 + 1 to 1).
// local
[[nodiscard]] int64_t parse_nonneg_i64_loop(std::string s, int64_t i, int64_t n, int64_t acc) {
  if (i >= n) {
    return acc;
  } else {
    const auto c = al_at(s, i);
    if ((c < int64_t{48}) || (c > int64_t{57})) {
      return int64_t{-1};
    } else {
      const auto d = al_fx_sub(c, int64_t{48});
      if ((acc > int64_t{115292150460684697LL}) ||
        ((acc == int64_t{115292150460684697LL}) && (d > int64_t{5}))) {
        return int64_t{-1};
      } else {
        return parse_nonneg_i64_loop(
          s,
          al_fx_add(i, int64_t{1}),
          n,
          al_fx_add(al_fx_mul(acc, int64_t{10}), d)
        );
      }
    }
  }
}

/// Parse s as a non-negative 61-bit fixnum, returning -1 on empty, non-decimal, or overflow.
[[nodiscard]] int64_t parse_nonneg_i64(std::string s) {
  if (al_len(s) <= int64_t{0}) {
    return int64_t{-1};
  } else {
    return parse_nonneg_i64_loop(s, int64_t{0}, al_len(s), int64_t{0});
  }
}

/// Parse s as a strictly positive 61-bit fixnum (1 .. 2^60 - 1), returning -1 on invalid/overflow.
[[nodiscard]] int64_t parse_pos_i64(std::string s) {
  const auto v = parse_nonneg_i64(s);
  if (v <= int64_t{0}) {
    return int64_t{-1};
  } else {
    return v;
  }
}

/// Validate that an Origin header (if non-empty) has valid loopback http:// syntax with port 1..65535.
[[nodiscard]] bool origin_loopback_syntax_p(std::string origin) {
  const auto n = al_len(origin);
  if (n == int64_t{0}) {
    return true;
  } else {
    const auto port_str = [&]() -> AlVal {
      if ((n > int64_t{17}) &&
        al_equal(al_sub(origin, int64_t{0}, int64_t{17}), "http://127.0.0.1:")) {
        return al_sub(origin, int64_t{17}, n);
      } else if ((n > int64_t{17}) &&
        al_equal(al_sub(origin, int64_t{0}, int64_t{17}), "http://localhost:")) {
        return al_sub(origin, int64_t{17}, n);
      } else if ((n > int64_t{13}) && al_equal(al_sub(origin, int64_t{0}, int64_t{13}), "http://[::1]:")) {
        return al_sub(origin, int64_t{13}, n);
      } else if (al_equal(origin, "http://127.0.0.1") ||
        al_equal(origin, "http://localhost") ||
        al_equal(origin, "http://[::1]")) {
        return "80";
      } else {
        return "";
      }
    }();
    const auto p = parse_pos_i64(port_str);
    return ((p >= int64_t{1}) && (p <= int64_t{65535}));
  }
}

/// Validate that an Origin header (if non-empty) exactly matches our bound loopback HTTP origin.
[[nodiscard]] bool allowed_origin_p(std::string origin, int64_t http_port) {
  if (al_len(origin) == int64_t{0}) {
    return true;
  } else if ((http_port <= int64_t{0}) || (http_port > int64_t{65535})) {
    return false;
  } else {
    const auto pstr = al_str(http_port);
    return (al_equal(origin, al_cat("http://127.0.0.1:", pstr)) ||
      al_equal(origin, al_cat("http://localhost:", pstr)) ||
      al_equal(origin, al_cat("http://[::1]:", pstr)) ||
      ((http_port == int64_t{80}) &&
        (al_equal(origin, "http://127.0.0.1") ||
          al_equal(origin, "http://localhost") ||
          al_equal(origin, "http://[::1]"))));
  }
}

/// Accept a non-empty loopback Host (127.0.0.1, localhost, [::1], optional port 1..65535) so a
/// DNS-rebinding page (Host: attacker.example) cannot read the dashboard, its kill token, or the JSON APIs.
// local
[[nodiscard]] bool loopback_host_p(std::string host0) {
  const auto host = al_string_downcase(host0);
  const auto n = al_len(host);
  const auto c = [&]() -> AlVal {
    if (al_string_eq_at(host, int64_t{0}, "127.0.0.1")) {
      return int64_t{9};
    } else if (al_string_eq_at(host, int64_t{0}, "localhost")) {
      return int64_t{9};
    } else if (al_string_eq_at(host, int64_t{0}, "[::1]")) {
      return int64_t{5};
    } else {
      return int64_t{-1};
    }
  }();
  return ((c >= int64_t{0}) &&
    ((n == c) ||
      ((al_at(host, c) == int64_t{58}) &&
        (parse_pos_i64(al_sub(host, al_fx_add(c, int64_t{1}), n)) <= int64_t{65535}) &&
        (parse_pos_i64(al_sub(host, al_fx_add(c, int64_t{1}), n)) > int64_t{0}))));
}

/// Accept an absent Host field (HTTP/1.0, already gated by the HTTP parser) or a loopback one, and refuse
/// an explicitly empty "Host:" value, which carries no authority the loopback check could vouch for.
[[nodiscard]] bool host_header_ok_p(bool present, std::string host) {
  return ((!present) || ((al_len(host) > int64_t{0}) && loopback_host_p(host)));
}

/// Scan an entire HTTP query string for key, detecting missing, unique, or duplicate occurrences.
// local
[[nodiscard]] QueryParamRes find_unique_query_param_loop(std::string q, int64_t pos, int64_t qlen, std::string key, int64_t klen, std::string prefix, int64_t plen, bool found, std::string val) {
  if (pos >= qlen) {
    if (found) {
      return QpFound{val};
    } else {
      return QpMissing{};
    }
  } else {
    const auto amp = al_string_find(q, "&", pos);
    const auto seg_end = al_if((amp >= int64_t{0}), [&]() { return amp; }, [&]() { return qlen; });
    const auto seg_len = al_fx_sub(seg_end, pos);
    const auto next_pos = al_if((amp >= int64_t{0}), [&]() { return al_fx_add(amp, int64_t{1}); }, [&]() { return qlen; });
    const auto is_kv = ((seg_len >= plen) && al_equal(al_sub(q, pos, al_fx_add(pos, plen)), prefix));
    const auto is_bare = ((seg_len == klen) && al_equal(al_sub(q, pos, seg_end), key));
    if (al_truthy(is_kv) || al_truthy(is_bare)) {
      if (found) {
        return QpDuplicate{};
      } else {
        return find_unique_query_param_loop(
          q,
          next_pos,
          qlen,
          key,
          klen,
          prefix,
          plen,
          true,
          (al_truthy(is_kv) ? al_str(al_sub(q, al_fx_add(pos, plen), seg_end)) : al_str(""))
        );
      }
    } else {
      return find_unique_query_param_loop(q, next_pos, qlen, key, klen, prefix, plen, found, val);
    }
  }
}

/// Extract a unique query parameter value for key, returning QpDuplicate if repeated.
[[nodiscard]] QueryParamRes parse_unique_query_param(std::string q, std::string key) {
  const auto prefix = al_cat(key, "=");
  return find_unique_query_param_loop(
    q,
    int64_t{0},
    al_len(q),
    key,
    al_len(key),
    prefix,
    al_len(prefix),
    false,
    ""
  );
}

}  // namespace acr_observer_http


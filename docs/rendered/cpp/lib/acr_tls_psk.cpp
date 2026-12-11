// [Alien pure view (cpp) | 28 fns, 3 structs | 0 effectful]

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
template <typename T> inline bool al_list_empty(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (requires { x.has_value(); *x; }) return !x.has_value() || al_list_empty(*x);
  else if constexpr (!std::is_same_v<D, std::string> &&
                     requires { typename D::value_type; x.empty(); std::declval<D&>().push_back(std::declval<typename D::value_type>()); }) return x.empty();
  else return al_is_null(x);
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
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline std::string al_sha256(const std::string&) { return std::string(32, '\0'); }
inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }

namespace acr_tls_psk {

// export: tlsclientticket, make-tlsclientticket, tlsclientticket-cipher, tlsclientticket-psk, tlsclientticket-peer-cert, tlsclientticket-alpn, tlsserverticket, make-tlsserverticket, tlsserverticket-psk, tlsserverticket-peer-cert, tlschpsk, tls-psk-max-lifetime, tls-psk-len, tls-psk-derive-hs-secrets, tls-psk-resumption-master, tls-psk-from-nonce, tls-psk-binder-key, tls-psk-compute-binder, tls-psk-kex-modes-ext, tls-psk-seal-server-ticket, tls-psk-open-server-ticket, tls-psk-build-nst, tls-psk-parse-nst, tls-psk-encode-client-ticket, tls-psk-decode-client-ticket, tls-psk-client-fresh-p, tls-psk-append-ch-ext, tls-psk-parse-ch-ext, tls-psk-check-last-ext, tls-psk-select-identity, tls-psk-ticket-key-32

// using namespace acr_tls_crypto  (import acr_tls_crypto)

/// Client-side stored resumption ticket parsed from NewSessionTicket + handshake state.
struct TLSClientTicket {
  int64_t cipher;
  int64_t received_at;
  int64_t lifetime;
  int64_t age_add;
  std::string psk;
  std::string alpn;
  std::string ticket;
  std::string peer_cert;
};

[[nodiscard]] inline TLSClientTicket make_tlsclientticket(int64_t cipher, int64_t received_at, int64_t lifetime, int64_t age_add, std::string psk, std::string alpn, std::string ticket, std::string peer_cert) {
  return TLSClientTicket{std::move(cipher), std::move(received_at), std::move(lifetime), std::move(age_add), std::move(psk), std::move(alpn), std::move(ticket), std::move(peer_cert)};
}

/// Decrypted and authenticated server-side ticket payload.
struct TLSServerTicket {
  int64_t cipher;
  int64_t issued_at;
  int64_t lifetime;
  int64_t age_add;
  std::string psk;
  std::string alpn;
  std::string peer_cert;
};

[[nodiscard]] inline TLSServerTicket make_tlsserverticket(int64_t cipher, int64_t issued_at, int64_t lifetime, int64_t age_add, std::string psk, std::string alpn, std::string peer_cert) {
  return TLSServerTicket{std::move(cipher), std::move(issued_at), std::move(lifetime), std::move(age_add), std::move(psk), std::move(alpn), std::move(peer_cert)};
}

/// Parsed ClientHello pre_shared_key extension: identities (list of (identity . obfuscated-age)),
/// binders (list of binder strings), and truncated ClientHello byte length for binder HMAC.
struct TLSChPsk {
  std::vector<std::pair<std::string, int64_t>> identities;
  std::vector<std::string> binders;
  int64_t trunc_len;
};

[[nodiscard]] inline TLSChPsk make_tlschpsk(std::vector<std::pair<std::string, int64_t>> identities, std::vector<std::string> binders, int64_t trunc_len) {
  return TLSChPsk{std::move(identities), std::move(binders), std::move(trunc_len)};
}

/// RFC 8446 §4.6.1 maximum ticket_lifetime: 7 days (604800 seconds).
[[nodiscard]] int64_t tls_psk_max_lifetime() {
  return int64_t{604800};
}

/// Encode an unsigned 64-bit non-negative integer as 8 big-endian bytes.
// local
[[nodiscard]] std::string u64_be(int64_t v) {
  return al_cat(bytes_u32_be(al_shr(v, int64_t{32})), bytes_u32_be((v & int64_t{4294967295LL})));
}

/// Decode 8 big-endian bytes at offset off as a fixnum (valid for epoch timestamps).
// local
[[nodiscard]] int64_t u64_be_at(std::string s, int64_t off) {
  return (al_shl(bytes_u32be_at(s, off), int64_t{32}) | bytes_u32be_at(s, al_fx_add(off, int64_t{4})));
}

/// Derive a 32-byte server ticket encryption key from a raw 32-byte key or arbitrary passphrase.
[[nodiscard]] std::string tls_psk_ticket_key_32(std::string raw) {
  if (al_len(raw) == int64_t{32}) {
    return raw;
  } else {
    return al_sha256(al_cat("alien-tls13-ticket-key:", raw));
  }
}

/// Resumption PSK length (the suite's Hash.length): 48 for TLS_AES_256_GCM_SHA384, else 32.
[[nodiscard]] int64_t tls_psk_len(int64_t cipher) {
  return tls_cipher_hash_len(cipher);
}

/// Hash length of a secret: 48 for a SHA-384 secret, 32 for any other.
// local
[[nodiscard]] int64_t secret_hl(std::string secret) {
  if (al_len(secret) == int64_t{48}) {
    return int64_t{48};
  } else {
    return int64_t{32};
  }
}

/// Derive cipher's TLS 1.3 handshake secrets and record keys from a Hash.length PSK ("" for a full handshake,
/// which uses the all-zero PSK) and the (EC)DHE shared secret (psk_dhe_ke forward secrecy).
[[nodiscard]] std::unordered_map<AlSym, std::string> tls_psk_derive_hs_secrets(std::string psk, std::string shared, std::string ch_sh_hash, int64_t cipher) {
  const auto hl = tls_cipher_hash_len(cipher);
  const auto early = hkdf_extract_h(
    hl,
    zero_bytes(hl),
    al_if(al_equal(psk, ""), [&]() { return zero_bytes(hl); }, [&]() { return psk; })
  );
  const auto derived = derive_secret_h(hl, early, "derived", "");
  const auto hs = hkdf_extract_h(hl, derived, shared);
  const auto c_hs = hkdf_expand_label_h(hl, hs, "c hs traffic", ch_sh_hash, hl);
  const auto s_hs = hkdf_expand_label_h(hl, hs, "s hs traffic", ch_sh_hash, hl);
  return AlMap{
    {al_sym("hs-secret"), hs},
    {al_sym("c-hs"), c_hs},
    {al_sym("s-hs"), s_hs},
    {al_sym("c-key"), tls_traffic_key(cipher, c_hs)},
    {al_sym("c-iv"), tls_traffic_iv(cipher, c_hs)},
    {al_sym("s-key"), tls_traffic_key(cipher, s_hs)},
    {al_sym("s-iv"), tls_traffic_iv(cipher, s_hs)},
  };
}

/// Derive resumption_master_secret from handshake_secret and transcript hash through client Finished.
[[nodiscard]] std::string tls_psk_resumption_master(std::string hs_secret, std::string full_th) {
  const auto hl = secret_hl(hs_secret);
  const auto derived = derive_secret_h(hl, hs_secret, "derived", "");
  const auto master = hkdf_extract_h(hl, derived, zero_bytes(hl));
  return hkdf_expand_label_h(hl, master, "res master", full_th, hl);
}

/// Derive per-ticket resumption PSK: HKDF-Expand-Label(resumption_master_secret, "resumption", nonce, Hash.length).
[[nodiscard]] std::string tls_psk_from_nonce(std::string res_master, std::string nonce) {
  const auto hl = secret_hl(res_master);
  return hkdf_expand_label_h(hl, res_master, "resumption", nonce, hl);
}

/// Derive the resumption PSK binder finished_key from a 32- or 48-byte PSK (RFC 8446 §4.2.11.2).
[[nodiscard]] std::string tls_psk_binder_key(std::string psk) {
  const auto hl = secret_hl(psk);
  const auto early = hkdf_extract_h(hl, zero_bytes(hl), psk);
  const auto bkey = derive_secret_h(hl, early, "res binder", "");
  return hkdf_expand_label_h(hl, bkey, "finished", "", hl);
}

/// Compute the Hash.length PSK binder HMAC over the truncated ClientHello transcript hash.
[[nodiscard]] std::string tls_psk_compute_binder(std::string psk, std::string trunc_th) {
  return tls_hmac(secret_hl(psk), tls_psk_binder_key(psk), trunc_th);
}

/// Seal a server ticket blob with ChaCha20-Poly1305 under ticket-key and a 12-byte random nonce.
[[nodiscard]] std::string tls_psk_seal_server_ticket(std::string ticket_key, std::string nonce12, TLSServerTicket tkt) {
  const auto alpn = tkt.alpn;
  const auto peer = tkt.peer_cert;
  const auto pt = al_cat("ATK1", bytes_u16_be(tkt.cipher), u64_be(tkt.issued_at), bytes_u32_be(tkt.lifetime), bytes_u32_be(tkt.age_add), tkt.psk, bytes_u16_be(al_len(alpn)), alpn, bytes_u32_be(al_len(peer)), peer);
  return al_cat(nonce12, bytes_chacha20_poly1305_seal(ticket_key, nonce12, "alien-tls13-ticket-v1", pt));
}

/// Unseal and validate a server ticket blob; returns nil on tamper, wrong key, bad format, or expiry.
[[nodiscard]] std::optional<TLSServerTicket> tls_psk_open_server_ticket(std::string ticket_key, std::string blob, int64_t now_sec) {
  if (al_len(blob) < int64_t{88}) {
    return std::nullopt;
  } else {
    const auto nonce = al_sub(blob, int64_t{0}, int64_t{12});
    const auto ct = al_sub(blob, int64_t{12}, al_len(blob));
    const auto pt = bytes_chacha20_poly1305_open(ticket_key, nonce, "alien-tls13-ticket-v1", ct);
    const auto pl = al_if((al_is_null(pt) || (al_len(pt) < int64_t{6})), [&]() { return int64_t{32}; }, [&]() { return tls_psk_len(u16_be_at(pt, int64_t{4})); });
    if (al_is_null(pt) ||
      (al_len(pt) < al_fx_add(int64_t{28}, pl)) ||
      (!(al_equal(al_sub(pt, int64_t{0}, int64_t{4}), "ATK1")))) {
      return std::nullopt;
    } else {
      const auto cipher = u16_be_at(pt, int64_t{4});
      const auto issued = u64_be_at(pt, int64_t{6});
      const auto life = bytes_u32be_at(pt, int64_t{14});
      const auto age_add = bytes_u32be_at(pt, int64_t{18});
      const auto psk = al_sub(pt, int64_t{22}, al_fx_add(int64_t{22}, pl));
      const auto alen = u16_be_at(pt, al_fx_add(int64_t{22}, pl));
      const auto p_off = al_fx_add(al_fx_add(int64_t{24}, pl), alen);
      if ((life > tls_psk_max_lifetime()) ||
        (life <= int64_t{0}) ||
        (issued < int64_t{0}) ||
        (now_sec < issued) ||
        (al_fx_sub(now_sec, issued) >= life) ||
        (al_fx_add(p_off, int64_t{4}) > al_len(pt))) {
        return std::nullopt;
      } else {
        const auto alpn = al_sub(pt, al_fx_add(int64_t{24}, pl), p_off);
        const auto plen = bytes_u32be_at(pt, p_off);
        const auto p_end = al_fx_add(al_fx_add(p_off, int64_t{4}), plen);
        if (!(p_end == al_len(pt))) {
          return std::nullopt;
        } else {
          return make_tlsserverticket(
            cipher,
            issued,
            life,
            age_add,
            psk,
            alpn,
            al_sub(pt, al_fx_add(p_off, int64_t{4}), p_end)
          );
        }
      }
    }
  }
}

/// Build a RFC 8446 §4.6.1 NewSessionTicket handshake message (type 4).
[[nodiscard]] std::string tls_psk_build_nst(int64_t lifetime, int64_t age_add, std::string nonce, std::string ticket) {
  const auto life = al_if((lifetime > tls_psk_max_lifetime()), [&]() { return tls_psk_max_lifetime(); }, [&]() { return lifetime; });
  const auto body = al_cat(bytes_u32_be(life), bytes_u32_be(age_add), al_bytes_byte(al_len(nonce)), nonce, bytes_u16_be(al_len(ticket)), ticket, bytes_u16_be(int64_t{0}));
  return al_cat(al_bytes_byte(int64_t{4}), bytes_u24_be(al_len(body)), body);
}

/// Parse a validated NewSessionTicket handshake message (type 4) into a TLSClientTicket.
/// Rejects lifetime == 0 or lifetime > 604800 (7 days, RFC 8446 §4.6.1).
[[nodiscard]] std::optional<TLSClientTicket> tls_psk_parse_nst(std::string msg, std::string res_master, int64_t cipher, std::string alpn, std::string peer_cert, int64_t now_sec) {
  const auto n = al_len(msg);
  if ((n < int64_t{17}) ||
    (!(al_at_c<0>(msg) == int64_t{4})) ||
    (!(al_len(res_master) == tls_psk_len(cipher)))) {
    return std::nullopt;
  } else {
    const auto life = bytes_u32be_at(msg, int64_t{4});
    const auto age_add = bytes_u32be_at(msg, int64_t{8});
    const auto nlen = al_at_c<12>(msg);
    const auto t_off = al_fx_add(int64_t{13}, nlen);
    if ((life <= int64_t{0}) ||
      (life > tls_psk_max_lifetime()) ||
      (al_fx_add(t_off, int64_t{2}) > n)) {
      return std::nullopt;
    } else {
      const auto nonce = al_sub(msg, int64_t{13}, t_off);
      const auto tlen = u16_be_at(msg, t_off);
      const auto e_off = al_fx_add(al_fx_add(t_off, int64_t{2}), tlen);
      if ((tlen == int64_t{0}) || (al_fx_add(e_off, int64_t{2}) > n)) {
        return std::nullopt;
      } else {
        const auto psk = tls_psk_from_nonce(res_master, nonce);
        const auto tkt = al_sub(msg, al_fx_add(t_off, int64_t{2}), e_off);
        return make_tlsclientticket(cipher, now_sec, life, age_add, psk, alpn, tkt, peer_cert);
      }
    }
  }
}

/// Serialize a TLSClientTicket to an opaque binary string for caller storage.
[[nodiscard]] std::string tls_psk_encode_client_ticket(TLSClientTicket tkt) {
  const auto alpn = tkt.alpn;
  const auto blob = tkt.ticket;
  const auto peer = tkt.peer_cert;
  return al_cat("ACT1", bytes_u16_be(tkt.cipher), u64_be(tkt.received_at), bytes_u32_be(tkt.lifetime), bytes_u32_be(tkt.age_add), tkt.psk, bytes_u16_be(al_len(alpn)), alpn, bytes_u16_be(al_len(blob)), blob, bytes_u32_be(al_len(peer)), peer);
}

/// Keep cached tickets usable only inside their original wall-clock lifetime.
[[nodiscard]] bool tls_psk_client_fresh_p(TLSClientTicket tkt, int64_t now_sec) {
  const auto received = tkt.received_at;
  return ((received >= int64_t{0}) &&
    (now_sec >= received) &&
    (al_fx_sub(now_sec, received) < tkt.lifetime));
}

/// Deserialize a TLSClientTicket from a binary string; returns nil if malformed or expired.
[[nodiscard]] std::optional<TLSClientTicket> tls_psk_decode_client_ticket(std::string s, int64_t now_sec) {
  if ((al_len(s) < int64_t{62}) ||
    (!(al_equal(al_sub(s, int64_t{0}, int64_t{4}), "ACT1"))) ||
    (al_len(s) < al_fx_add(int64_t{30}, tls_psk_len(u16_be_at(s, int64_t{4}))))) {
    return std::nullopt;
  } else {
    const auto cipher = u16_be_at(s, int64_t{4});
    const auto pl = tls_psk_len(cipher);
    const auto recv_at = u64_be_at(s, int64_t{6});
    const auto life = bytes_u32be_at(s, int64_t{14});
    const auto age_add = bytes_u32be_at(s, int64_t{18});
    const auto psk = al_sub(s, int64_t{22}, al_fx_add(int64_t{22}, pl));
    const auto alen = u16_be_at(s, al_fx_add(int64_t{22}, pl));
    const auto b_off = al_fx_add(al_fx_add(int64_t{24}, pl), alen);
    if ((life <= int64_t{0}) ||
      (life > tls_psk_max_lifetime()) ||
      (recv_at < int64_t{0}) ||
      (now_sec < recv_at) ||
      (al_fx_sub(now_sec, recv_at) >= life) ||
      (al_fx_add(b_off, int64_t{2}) > al_len(s))) {
      return std::nullopt;
    } else {
      const auto alpn = al_sub(s, al_fx_add(int64_t{24}, pl), b_off);
      const auto blen = u16_be_at(s, b_off);
      const auto p_off = al_fx_add(al_fx_add(b_off, int64_t{2}), blen);
      if ((blen == int64_t{0}) || (al_fx_add(p_off, int64_t{4}) > al_len(s))) {
        return std::nullopt;
      } else {
        const auto blob = al_sub(s, al_fx_add(b_off, int64_t{2}), p_off);
        const auto plen = bytes_u32be_at(s, p_off);
        const auto p_end = al_fx_add(al_fx_add(p_off, int64_t{4}), plen);
        if (!(p_end == al_len(s))) {
          return std::nullopt;
        } else {
          return make_tlsclientticket(
            cipher,
            recv_at,
            life,
            age_add,
            psk,
            alpn,
            blob,
            al_sub(s, al_fx_add(p_off, int64_t{4}), p_end)
          );
        }
      }
    }
  }
}

/// Build psk_key_exchange_modes extension (45) offering only psk_dhe_ke (1).
[[nodiscard]] std::string tls_psk_kex_modes_ext() {
  return al_cat(bytes_u16_be(int64_t{45}), bytes_u16_be(int64_t{2}), al_bytes_byte(int64_t{1}), al_bytes_byte(int64_t{1}));
}

/// Append psk_key_exchange_modes (45) + pre_shared_key (41, LAST extension!) to an existing ClientHello
/// message and fill the exact binder HMAC over the truncated transcript (prefix || truncated ClientHello),
/// hashed with the ticket suite's hash (binder length bl = Hash.length).
[[nodiscard]] std::string tls_psk_append_ch_ext(std::string ch_base, TLSClientTicket tkt, int64_t now_sec, std::string transcript_pfx) {
  const auto bl = tls_psk_len(tkt.cipher);
  const auto age_s = al_fx_sub(now_sec, tkt.received_at);
  const auto age_ms = al_if((age_s < int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return al_fx_mul(age_s, int64_t{1000}); });
  const auto obf_age = (al_fx_add(age_ms, tkt.age_add) & int64_t{4294967295LL});
  const auto ident = tkt.ticket;
  const auto id_entry = al_cat(bytes_u16_be(al_len(ident)), ident, bytes_u32_be(obf_age));
  const auto psk_ext_len = al_fx_add(al_fx_add(int64_t{2}, al_len(id_entry)), al_fx_add(int64_t{3}, bl));
  const auto psk_prefix = al_cat(tls_psk_kex_modes_ext(), bytes_u16_be(int64_t{41}), bytes_u16_be(psk_ext_len), bytes_u16_be(al_len(id_entry)), id_entry);
  const auto add_total = al_fx_add(al_len(psk_prefix), al_fx_add(int64_t{3}, bl));
  const auto sid_len = al_at_c<38>(ch_base);
  const auto cs_off = al_fx_add(int64_t{39}, sid_len);
  const auto cs_len = u16_be_at(ch_base, cs_off);
  const auto comp_off = al_fx_add(al_fx_add(cs_off, int64_t{2}), cs_len);
  const auto comp_len = al_at(ch_base, comp_off);
  const auto ext_len_off = al_fx_add(al_fx_add(comp_off, int64_t{1}), comp_len);
  const auto old_ext_len = u16_be_at(ch_base, ext_len_off);
  const auto new_ext_len = al_fx_add(old_ext_len, add_total);
  const auto old_body_len = u24_be_at(ch_base, int64_t{1});
  const auto new_body_len = al_fx_add(old_body_len, add_total);
  if (new_ext_len > int64_t{65535}) {
    return ch_base;
  } else {
    const auto trunc_ch = al_cat(al_bytes_byte(int64_t{1}), bytes_u24_be(new_body_len), al_sub(ch_base, int64_t{4}, ext_len_off), bytes_u16_be(new_ext_len), al_sub(ch_base, al_fx_add(ext_len_off, int64_t{2}), al_len(ch_base)), psk_prefix);
    const auto binder = tls_psk_compute_binder(tkt.psk, tls_hash(bl, al_cat(transcript_pfx, trunc_ch)));
    return al_cat(trunc_ch, bytes_u16_be(al_fx_add(int64_t{1}, bl)), al_bytes_byte(bl), binder);
  }
}

/// Walk ClientHello extensions to verify extension 41 (if present) is strictly the LAST extension.
// local
[[nodiscard]] bool tls_psk_last_ext_loop(std::string ch, int64_t off, int64_t end, bool seen_psk) {
  if (off == end) {
    return true;
  } else if (seen_psk) {
    return false;
  } else if (al_fx_add(off, int64_t{4}) > end) {
    return false;
  } else {
    const auto etype = u16_be_at(ch, off);
    const auto elen = u16_be_at(ch, al_fx_add(off, int64_t{2}));
    const auto nxt = al_fx_add(al_fx_add(off, int64_t{4}), elen);
    if (nxt > end) {
      return false;
    } else {
      return tls_psk_last_ext_loop(ch, nxt, end, (etype == int64_t{41}));
    }
  }
}

/// Return true iff ClientHello extensions are well-formed and pre_shared_key (41), if present, is last.
[[nodiscard]] bool tls_psk_check_last_ext(std::string ch) {
  if (al_len(ch) < int64_t{44}) {
    return false;
  } else {
    const auto sid_len = al_at_c<38>(ch);
    const auto cs_off = al_fx_add(int64_t{39}, sid_len);
    if (al_fx_add(cs_off, int64_t{2}) > al_len(ch)) {
      return false;
    } else {
      const auto cs_len = u16_be_at(ch, cs_off);
      const auto comp_off = al_fx_add(al_fx_add(cs_off, int64_t{2}), cs_len);
      if (al_fx_add(comp_off, int64_t{1}) > al_len(ch)) {
        return false;
      } else {
        const auto ext_off = al_fx_add(al_fx_add(comp_off, int64_t{1}), al_at(ch, comp_off));
        if (al_fx_add(ext_off, int64_t{2}) > al_len(ch)) {
          return false;
        } else {
          const auto ext_end = al_fx_add(al_fx_add(ext_off, int64_t{2}), u16_be_at(ch, ext_off));
          if (!(ext_end == al_len(ch))) {
            return false;
          } else {
            return tls_psk_last_ext_loop(ch, al_fx_add(ext_off, int64_t{2}), ext_end, false);
          }
        }
      }
    }
  }
}

/// Parse PskIdentity list inside pre_shared_key extension body.
// local
[[nodiscard]] std::optional<std::vector<std::pair<std::string, int64_t>>> tls_psk_parse_ids(std::string body, int64_t off, int64_t end, std::vector<std::pair<std::string, int64_t>> acc) {
  if (off == end) {
    return al_reverse(acc);
  } else if (al_fx_add(off, int64_t{6}) > end) {
    return std::nullopt;
  } else {
    const auto ilen = u16_be_at(body, off);
    const auto a_off = al_fx_add(al_fx_add(off, int64_t{2}), ilen);
    const auto nxt = al_fx_add(a_off, int64_t{4});
    if ((ilen == int64_t{0}) || (nxt > end)) {
      return std::nullopt;
    } else {
      return tls_psk_parse_ids(
        body,
        nxt,
        end,
        al_cons(al_cons(al_sub(body, al_fx_add(off, int64_t{2}), a_off), bytes_u32be_at(body, a_off)), acc)
      );
    }
  }
}

/// Parse PskBinderEntry list inside pre_shared_key extension body.
// local
[[nodiscard]] std::optional<std::vector<std::string>> tls_psk_parse_binders(std::string body, int64_t off, int64_t end, std::vector<std::string> acc) {
  if (off == end) {
    return al_reverse(acc);
  } else if (off >= end) {
    return std::nullopt;
  } else {
    const auto blen = al_at(body, off);
    const auto nxt = al_fx_add(al_fx_add(off, int64_t{1}), blen);
    if ((blen < int64_t{32}) || (nxt > end)) {
      return std::nullopt;
    } else {
      return tls_psk_parse_binders(
        body,
        nxt,
        end,
        al_cons(al_sub(body, al_fx_add(off, int64_t{1}), nxt), acc)
      );
    }
  }
}

/// Parse ClientHello pre_shared_key extension body (verified to be the last extension in ch).
[[nodiscard]] std::optional<TLSChPsk> tls_psk_parse_ch_ext(std::string ch, std::string body) {
  const auto n = al_len(body);
  if (n < int64_t{6}) {
    return std::nullopt;
  } else {
    const auto ids_len = u16_be_at(body, int64_t{0});
    const auto b_off = al_fx_add(int64_t{2}, ids_len);
    if (al_fx_add(b_off, int64_t{2}) > n) {
      return std::nullopt;
    } else {
      const auto b_len = u16_be_at(body, b_off);
      const auto b_end = al_fx_add(al_fx_add(b_off, int64_t{2}), b_len);
      if (!(b_end == n)) {
        return std::nullopt;
      } else {
        const auto ids = tls_psk_parse_ids(body, int64_t{2}, b_off, {});
        const auto binders = tls_psk_parse_binders(body, al_fx_add(b_off, int64_t{2}), b_end, {});
        if (al_list_empty(ids) || al_list_empty(binders) || (!(al_len(ids) == al_len(binders)))) {
          return std::nullopt;
        } else {
          return make_tlschpsk(ids, binders, al_fx_sub(al_len(ch), al_fx_add(int64_t{2}, b_len)));
        }
      }
    }
  }
}

/// Unmask the uint32 wire age and compare with elapsed server time. Allow 10 seconds
/// for ticket delivery, client/server clock granularity, and handshake transit.
// local
[[nodiscard]] bool tls_psk_age_ok(TLSServerTicket tkt, int64_t wire_age, int64_t now_sec) {
  const auto age_ms = (al_fx_sub(wire_age, tkt.age_add) & int64_t{4294967295LL});
  const auto elapsed_ms = al_fx_mul(al_fx_sub(now_sec, tkt.issued_at), int64_t{1000});
  const auto delta = al_fx_sub(age_ms, elapsed_ms);
  return ((delta >= int64_t{-10000}) && (delta <= int64_t{10000}));
}

/// Walk offered PSK identities/binders to select the first valid, unexpired, suite/ALPN-matching ticket and
/// verify its binder in constant time. Returns (cons index TLSServerTicket), (cons -1 ticket) when the selected
/// ticket's binder fails (RFC 8446 4.2.11: the server MUST abort), or nil when no ticket is usable.
// local
[[nodiscard]] std::optional<std::pair<int64_t, TLSServerTicket>> tls_psk_select_loop(std::vector<std::pair<std::string, int64_t>> ids, std::vector<std::string> binders, int64_t idx, std::string ticket_key, std::string trunc_th, int64_t cipher, std::string alpn, bool require_client, int64_t now_sec) {
  if (al_list_empty(ids) || al_list_empty(binders)) {
    return std::nullopt;
  } else {
    const auto blob = al_head(al_head(ids));
    const auto binder = al_head(binders);
    const auto tkt = tls_psk_open_server_ticket(ticket_key, blob, now_sec);
    if ((!al_is_null(tkt)) &&
      tls_psk_age_ok((*tkt), al_tail(al_head(ids)), now_sec) &&
      (tkt.cipher == cipher) &&
      al_equal(tkt.alpn, alpn) &&
      ((!require_client) || (!(al_equal(tkt.peer_cert, ""))))) {
      if (al_truthy(bytes_ct_eq(binder, tls_psk_compute_binder(tkt.psk, trunc_th)))) {
        return al_cons(idx, tkt);
      } else {
        return al_cons(int64_t{-1}, tkt);
      }
    } else {
      return tls_psk_select_loop(
        al_tail(ids),
        al_tail(binders),
        al_fx_add(idx, int64_t{1}),
        ticket_key,
        trunc_th,
        cipher,
        alpn,
        require_client,
        now_sec
      );
    }
  }
}

/// Select a matching PSK identity from ClientHello pre_shared_key extension; nil falls back to full handshake
/// and a negative index means the selected ticket's binder failed (abort the handshake).
[[nodiscard]] std::optional<std::pair<int64_t, TLSServerTicket>> tls_psk_select_identity(TLSChPsk ch_psk, std::string ch, std::string transcript_pfx, std::string ticket_key, int64_t cipher, std::string alpn, bool require_client, int64_t now_sec) {
  const auto trunc_th = tls_th(cipher, al_cat(transcript_pfx, al_sub(ch, int64_t{0}, ch_psk.trunc_len)));
  return tls_psk_select_loop(
    ch_psk.identities,
    ch_psk.binders,
    int64_t{0},
    ticket_key,
    trunc_th,
    cipher,
    alpn,
    require_client,
    now_sec
  );
}

}  // namespace acr_tls_psk


// [Alien pure view (cpp) | 90 fns, 4 structs | 0 effectful]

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
inline AlVal al_quasiquote(AlVal x) { return x; }
inline AlVal al_unquote(AlVal x) { return x; }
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
inline int64_t al_bytes_u32_at(const std::string& s, int64_t i) {
  if (i < 0 || static_cast<std::size_t>(i) + 4 > s.size()) return 0;
  const auto k = static_cast<std::size_t>(i);
  return static_cast<int64_t>(static_cast<uint32_t>(static_cast<unsigned char>(s[k])) |
    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 1])) << 8) |
    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 2])) << 16) |
    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 3])) << 24));
}
inline std::string al_bytes_u32(int64_t) { return std::string(4, '\0'); }
inline std::string al_bytes_u64(int64_t) { return std::string(8, '\0'); }
template <template <typename...> class V, typename T> struct al_is_spec_of : std::false_type {};
template <template <typename...> class V, typename... Args> struct al_is_spec_of<V, V<Args...>> : std::true_type {};
template <template <typename...> class V, typename... Alts> struct al_find_spec { using type = void; };
template <template <typename...> class V, typename Head, typename... Tail>
struct al_find_spec<V, Head, Tail...> {
  using type = std::conditional_t<al_is_spec_of<V, Head>::value, Head, typename al_find_spec<V, Tail...>::type>;
};
template <typename T, typename U> inline const T* al_get_if(const U& x) {
  using D = std::decay_t<U>;
  if constexpr (std::is_same_v<D, T>) return &x;
  else if constexpr (requires { std::get_if<T>(&x); }) return std::get_if<T>(&x);
  else if constexpr (requires { x.ptr; std::get_if<T>(x.ptr.get()); }) return x.ptr ? std::get_if<T>(x.ptr.get()) : nullptr;
  else if constexpr (requires { x.ptr; requires std::is_same_v<decltype(x.ptr), std::shared_ptr<T>>; }) return x.ptr.get();
  else if constexpr (requires { x.template try_as<T>(); }) return x.template try_as<T>();
  else { (void)x; return nullptr; }
}
template <template <typename...> class V, typename... Alts>
inline auto al_get_if(const std::variant<Alts...>& x) {
  using Match = typename al_find_spec<V, Alts...>::type;
  if constexpr (std::is_void_v<Match>) return static_cast<const V<>*>(nullptr);
  else return std::get_if<Match>(&x);
}
template <template <typename...> class V, typename U>
inline auto al_get_if(const U& x) {
  using D = std::decay_t<U>;
  if constexpr (al_is_spec_of<V, D>::value) return &x;
  else if constexpr (requires { x.ptr; al_get_if<V>(*x.ptr); }) {
    return x.ptr ? al_get_if<V>(*x.ptr) : static_cast<decltype(al_get_if<V>(*x.ptr))>(nullptr);
  } else if constexpr (requires { x.template try_as<V<>>(); }) return x.template try_as<V<>>();
  else { (void)x; return static_cast<const V<>*>(nullptr); }
}

namespace acr_proto {

// export: pb-wire-varint, pb-wire-i64, pb-wire-len, pb-wire-i32, pb-max-varint-bytes, pb-max-depth, pb-max-len, pb-max-fields, pb-max-field-num, protou64, make-protou64, protou64-p, protou64-hi, protou64-lo, protoval, pbvarint, pbfixed64, pbbytes, pbfixed32, protofield, make-protofield, protofield-p, protofield-num, protofield-wire-type, protofield-val, grpcframe, make-grpcframe, grpcframe-p, grpcframe-compressed, grpcframe-payload, proto-i64-to-u64, proto-u64-to-i64, proto-encode-varint-u64, proto-decode-varint-u64, proto-encode-varint, proto-decode-varint, proto-zigzag-encode-u64, proto-zigzag-decode-u64, proto-encode-sint64, proto-decode-sint64, proto-encode-fixed32, proto-decode-fixed32, proto-encode-sfixed32, proto-decode-sfixed32, proto-encode-fixed64-u64, proto-decode-fixed64-u64, proto-encode-fixed64, proto-decode-fixed64, proto-encode-tag, proto-decode-tag, proto-field-varint, proto-field-varint-u64, proto-field-sint64, proto-field-bool, proto-field-fixed32, proto-field-fixed64, proto-field-fixed64-u64, proto-field-bytes, proto-field-string, proto-field-submsg, proto-concat, proto-encode-fields, proto-encode-packed-varint, proto-decode-packed-varint, proto-encode-packed-sint64, proto-decode-packed-sint64, proto-encode-packed-fixed32, proto-decode-packed-fixed32, proto-encode-packed-fixed64, proto-decode-packed-fixed64, proto-skip-field, proto-decode-message, proto-decode-submessage, proto-find-field, proto-find-all-fields, grpc-encode-frame, grpc-decode-frame-at, grpc-decode-frame, grpc-decode-stream

// using namespace result  (import result)

/// Full 64-bit unsigned integer represented as two unsigned 32-bit fixnum halves.
struct ProtoU64 {
  int64_t hi;
  int64_t lo;
};

[[nodiscard]] inline ProtoU64 make_protou64(int64_t hi, int64_t lo) {
  return ProtoU64{std::move(hi), std::move(lo)};
}

/// Decoded Protobuf wire value tagged by wire representation.
struct PbVarint {
  ProtoU64 val;
};

struct PbFixed64 {
  ProtoU64 val;
};

struct PbBytes {
  std::string val;
};

struct PbFixed32 {
  int64_t val;
};

using ProtoVal = std::variant<PbVarint, PbFixed64, PbBytes, PbFixed32>;

/// Single decoded Protobuf field pairing field number, wire type, and wire value.
struct ProtoField {
  int64_t num;
  int64_t wire_type;
  ProtoVal val;
};

[[nodiscard]] inline ProtoField make_protofield(int64_t num, int64_t wire_type, ProtoVal val) {
  return ProtoField{std::move(num), std::move(wire_type), std::move(val)};
}

/// Decoded gRPC 5-byte length-prefixed frame with compression flag and raw payload.
struct GrpcFrame {
  bool compressed;
  std::string payload;
};

[[nodiscard]] inline GrpcFrame make_grpcframe(bool compressed, std::string payload) {
  return GrpcFrame{std::move(compressed), std::move(payload)};
}

struct ProtoU64;
struct ProtoField;
struct GrpcFrame;
[[nodiscard]] Result<std::vector<ProtoField>, std::string> decode_msg_loop(std::string buf, int64_t n, int64_t pos, int64_t count, std::vector<ProtoField> acc);

/// Protobuf wire type 0: varint (int32, int64, uint32, uint64, sint32, sint64, bool, enum).
[[nodiscard]] int64_t pb_wire_varint() {
  return int64_t{0};
}

/// Protobuf wire type 1: 64-bit little-endian (fixed64, sfixed64, double).
[[nodiscard]] int64_t pb_wire_i64() {
  return int64_t{1};
}

/// Protobuf wire type 2: length-delimited (string, bytes, embedded messages, packed repeated).
[[nodiscard]] int64_t pb_wire_len() {
  return int64_t{2};
}

/// Protobuf wire type 5: 32-bit little-endian (fixed32, sfixed32, float).
[[nodiscard]] int64_t pb_wire_i32() {
  return int64_t{5};
}

/// Maximum encoded bytes for a 64-bit unsigned varint (ceil(64/7) = 10).
[[nodiscard]] int64_t pb_max_varint_bytes() {
  return int64_t{10};
}

/// Maximum nested submessage recursion depth permitted during decoding.
[[nodiscard]] int64_t pb_max_depth() {
  return int64_t{64};
}

/// Maximum length-delimited payload or gRPC frame payload size (16 MiB).
[[nodiscard]] int64_t pb_max_len() {
  return int64_t{16777216};
}

/// Maximum fields per decoded message, elements per packed field, and frames per gRPC stream.
[[nodiscard]] int64_t pb_max_fields() {
  return int64_t{1048576};
}

/// Maximum valid Protobuf field number (2^29 - 1).
[[nodiscard]] int64_t pb_max_field_num() {
  return int64_t{536870911};
}

/// Encode byte value b (0..255) as a 1-byte string.
// local
[[nodiscard]] std::string byte_str(int64_t b) {
  return al_bytes_byte(b);
}

/// Mask an integer to its unsigned 32-bit representation (0 .. 4294967295).
// local
[[nodiscard]] int64_t u32(int64_t x) {
  return (x & int64_t{4294967295LL});
}

/// Encode an unsigned 32-bit integer as 4 big-endian bytes in one allocation via bytes-u32.
// local
[[nodiscard]] std::string encode_u32_be(int64_t v) {
  return al_bytes_u32(((al_shr(v, int64_t{24}) & int64_t{255}) | (al_shl((al_shr(v, int64_t{16}) & int64_t{255}), int64_t{8}) | (al_shl((al_shr(v, int64_t{8}) & int64_t{255}), int64_t{16}) | al_shl((v & int64_t{255}), int64_t{24})))));
}

/// Decode an unsigned 32-bit big-endian integer starting at pos (caller ensures pos+4 <= len).
// local
[[nodiscard]] int64_t decode_u32_be(std::string s, int64_t pos) {
  return (al_shl(al_at(s, pos), int64_t{24}) | (al_shl(al_at(s, al_fx_add(pos, int64_t{1})), int64_t{16}) | (al_shl(al_at(s, al_fx_add(pos, int64_t{2})), int64_t{8}) | al_at(s, al_fx_add(pos, int64_t{3})))));
}

/// Decode an unsigned 32-bit little-endian integer starting at pos (caller ensures pos+4 <= len).
// local
[[nodiscard]] int64_t decode_u32_le(std::string s, int64_t pos) {
  return al_bytes_u32_at(s, pos);
}

/// Convert a signed 61-bit Alien i64 into a full 64-bit two's-complement ProtoU64.
[[nodiscard]] ProtoU64 proto_i64_to_u64(int64_t n) {
  return make_protou64(u32(al_shr(n, int64_t{32})), u32(n));
}

/// Convert a 64-bit two's-complement ProtoU64 into a signed 61-bit Alien i64, failing if out of range.
[[nodiscard]] Result<int64_t, std::string> proto_u64_to_i64(ProtoU64 v) {
  const auto hi = u32(v.hi);
  const auto lo = u32(v.lo);
  if (hi < int64_t{268435456}) {
    return ok((al_shl(hi, int64_t{32}) | lo));
  } else if (hi >= int64_t{4026531840LL}) {
    const auto signed_hi = al_fx_sub(hi, int64_t{4294967296LL});
    return ok(al_fx_add(al_shl(signed_hi, int64_t{32}), lo));
  } else {
    return err("varint: value outside signed 61-bit i64 range");
  }
}

/// Encode a non-negative 61-bit integer (> 34359738367) into base-128 varint bytes.
// local
[[nodiscard]] std::string encode_varint_pos_loop(int64_t n, std::vector<std::string> acc) {
  if (n < int64_t{128}) {
    return al_bytes_concat(al_reverse(al_cons(byte_str(n), acc)));
  } else {
    return encode_varint_pos_loop(
      al_shr(n, int64_t{7}),
      al_cons(byte_str(((n & int64_t{127}) | int64_t{128})), acc)
    );
  }
}

/// Emit a little-endian word of at most five varint bytes. Fold from the top byte down
/// to keep the existing hot path's XOR association and register use.
// macro
[[nodiscard]] AlVal varint_word(auto value, auto first, auto width, auto terminal) {
  const auto last = (width - int64_t{1});
  const auto fold = [=](auto self, auto i, auto acc) -> AlVal {
    if (i < int64_t{0}) {
      return acc;
    } else {
      const auto shift = (int64_t{7} * (first + i));
      const auto bits = al_if((shift == int64_t{0}), [&]() { return value; }, [&]() { return al_list(al_sym("fxshr"), value, shift); });
      const auto group = al_if((al_truthy(terminal) && (i == last)), [&]() { return bits; }, [&]() { return al_list(al_sym("fxor"), al_list(al_sym("fxand"), bits, int64_t{127}), int64_t{128}); });
      const auto part = al_if((i == int64_t{0}), [&]() { return group; }, [&]() { return al_list(al_sym("fxshl"), group, (int64_t{8} * i)); });
      return self(
        self,
        (i - int64_t{1}),
        al_if((i == last), [&]() { return part; }, [&]() { return al_list(al_sym("fxor"), part, acc); })
      );
    }
  };
  return fold(fold, last, nullptr);
}

/// Fast-path base-128 varint encoder for non-negative 61-bit integers (1-2 allocations for 1..5 bytes).
// local
[[nodiscard]] std::string encode_varint_pos(int64_t n) {
  if (n < int64_t{128}) {
    return al_bytes_byte(n);
  } else if (n < int64_t{16384}) {
    return al_sub(al_bytes_u32(varint_word(n, int64_t{0}, int64_t{2}, true)), int64_t{0}, int64_t{2});
  } else if (n < int64_t{2097152}) {
    return al_sub(al_bytes_u32(varint_word(n, int64_t{0}, int64_t{3}, true)), int64_t{0}, int64_t{3});
  } else if (n < int64_t{268435456}) {
    return al_bytes_u32(varint_word(n, int64_t{0}, int64_t{4}, true));
  } else if (n < int64_t{34359738368LL}) {
    return al_sub(al_bytes_u64(varint_word(n, int64_t{0}, int64_t{5}, true)), int64_t{0}, int64_t{5});
  } else {
    return encode_varint_pos_loop(n, {});
  }
}

/// Encode a negative 61-bit signed integer as a canonical 10-byte 64-bit two's-complement varint.
// local
[[nodiscard]] std::string encode_varint_neg(int64_t n) {
  const auto w0 = varint_word(n, int64_t{0}, int64_t{4}, nullptr);
  const auto w1 = varint_word(n, int64_t{4}, int64_t{4}, nullptr);
  return al_cat(al_bytes_u32(w0), al_bytes_u32(w1), al_bytes_byte(varint_word(n, int64_t{8}, int64_t{1}, nullptr)), al_bytes_byte(int64_t{1}));
}

/// Encode a 64-bit unsigned (hi, lo) with hi > 0 into base-128 varint bytes without ProtoU64 allocs.
// local
[[nodiscard]] std::string encode_varint_u64_loop(int64_t hi, int64_t lo, std::vector<std::string> acc) {
  const auto chunk = (lo & int64_t{127});
  const auto nlo = u32((al_shr(lo, int64_t{7}) | al_shl((hi & int64_t{127}), int64_t{25})));
  const auto nhi = al_shr(hi, int64_t{7});
  if ((nhi == int64_t{0}) && (nlo == int64_t{0})) {
    return al_bytes_concat(al_reverse(al_cons(byte_str(chunk), acc)));
  } else {
    return encode_varint_u64_loop(nhi, nlo, al_cons(byte_str((chunk | int64_t{128})), acc));
  }
}

/// Encode a full 64-bit ProtoU64 as a canonical Protobuf base-128 varint (1 to 10 bytes).
[[nodiscard]] std::string proto_encode_varint_u64(ProtoU64 v) {
  const auto hi = u32(v.hi);
  const auto lo = u32(v.lo);
  if (hi == int64_t{0}) {
    return encode_varint_pos(lo);
  } else {
    return encode_varint_u64_loop(hi, lo, {});
  }
}

/// Decode a base-128 varint into ProtoU64, enforcing the 10-byte and 64-bit overflow bounds.
// local
[[nodiscard]] Result<std::pair<ProtoU64, int64_t>, std::string> decode_varint_u64_loop(std::string buf, int64_t n, int64_t pos, int64_t idx, int64_t hi, int64_t lo) {
  if (pos >= n) {
    return err("varint: truncated input");
  } else if (idx >= int64_t{10}) {
    return err("varint: exceeds 10-byte 64-bit limit");
  } else {
    const auto b = al_at(buf, pos);
    const auto payload = (b & int64_t{127});
    const auto cont = (b >= int64_t{128});
    if ((idx == int64_t{9}) && (payload > int64_t{1})) {
      return err("varint: 10th byte overflows 64-bit unsigned range");
    } else {
      const auto shift = al_fx_mul(idx, int64_t{7});
      const auto new_lo = al_if((shift < int64_t{32}), [&]() { return u32((lo | al_shl(payload, shift))); }, [&]() { return lo; });
      const auto new_hi = [&]() -> AlVal {
        if (shift >= int64_t{32}) {
          return u32((hi | al_shl(payload, al_fx_sub(shift, int64_t{32}))));
        } else if (al_fx_add(shift, int64_t{7}) > int64_t{32}) {
          return u32((hi | al_shr(payload, al_fx_sub(int64_t{32}, shift))));
        } else {
          return hi;
        }
      }();
      if (al_truthy(cont)) {
        return decode_varint_u64_loop(
          buf,
          n,
          al_fx_add(pos, int64_t{1}),
          al_fx_add(idx, int64_t{1}),
          new_hi,
          new_lo
        );
      } else {
        return ok(al_cons(make_protou64(new_hi, new_lo), al_fx_add(pos, int64_t{1})));
      }
    }
  }
}

/// Decode a Protobuf base-128 varint starting at pos into (Ok (cons ProtoU64 next-pos)).
[[nodiscard]] Result<std::pair<ProtoU64, int64_t>, std::string> proto_decode_varint_u64(std::string buf, int64_t pos) {
  const auto n = al_len(buf);
  if (pos < int64_t{0}) {
    return err("varint: negative offset");
  } else if (pos >= n) {
    return err("varint: truncated input");
  } else {
    const auto b0 = al_at(buf, pos);
    if (b0 < int64_t{128}) {
      return ok(al_cons(make_protou64(int64_t{0}, b0), al_fx_add(pos, int64_t{1})));
    } else {
      const auto p1 = al_fx_add(pos, int64_t{1});
      if (p1 >= n) {
        return err("varint: truncated input");
      } else {
        const auto b1 = al_at(buf, p1);
        if (b1 < int64_t{128}) {
          return ok(al_cons(make_protou64(int64_t{0}, ((b0 & int64_t{127}) | al_shl(b1, int64_t{7}))), al_fx_add(pos, int64_t{2})));
        } else {
          return decode_varint_u64_loop(buf, n, pos, int64_t{0}, int64_t{0}, int64_t{0});
        }
      }
    }
  }
}

/// Encode a signed 61-bit i64 as a Protobuf varint (negative values use 10-byte two's complement).
[[nodiscard]] std::string proto_encode_varint(int64_t n) {
  if (n >= int64_t{0}) {
    return encode_varint_pos(n);
  } else {
    return encode_varint_neg(n);
  }
}

/// Fast-path varint decoder for 3..8-byte non-negative values (up to 56 bits), falling back to
/// proto-decode-varint-u64 on 9..10-byte varints.
// local
[[nodiscard]] Result<std::pair<int64_t, int64_t>, std::string> decode_varint_i64_loop(std::string buf, int64_t n, int64_t pos, int64_t shift, int64_t acc, int64_t start) {
  if (pos >= n) {
    return err("varint: truncated input");
  } else if (shift >= int64_t{56}) {
    (void)(proto_decode_varint_u64(buf, start));
    if (false) {
      return err(e);
    }
    if (false) {
      (void)(proto_u64_to_i64(al_head(p)));
      if (false) {
        return err(e);
      }
      if (false) {
        return ok(al_cons(v, al_tail(p)));
      }
      return {};
    }
    return {};
  } else {
    const auto b = al_at(buf, pos);
    const auto val = (acc | al_shl((b & int64_t{127}), shift));
    if (b < int64_t{128}) {
      return ok(al_cons(val, al_fx_add(pos, int64_t{1})));
    } else {
      return decode_varint_i64_loop(
        buf,
        n,
        al_fx_add(pos, int64_t{1}),
        al_fx_add(shift, int64_t{7}),
        val,
        start
      );
    }
  }
}

/// Decode a Protobuf varint starting at pos into a signed 61-bit i64.
[[nodiscard]] Result<std::pair<int64_t, int64_t>, std::string> proto_decode_varint(std::string buf, int64_t pos) {
  const auto n = al_len(buf);
  if (pos < int64_t{0}) {
    return err("varint: negative offset");
  } else if (pos >= n) {
    return err("varint: truncated input");
  } else {
    const auto b0 = al_at(buf, pos);
    if (b0 < int64_t{128}) {
      return ok(al_cons(b0, al_fx_add(pos, int64_t{1})));
    } else {
      const auto p1 = al_fx_add(pos, int64_t{1});
      if (p1 >= n) {
        return err("varint: truncated input");
      } else {
        const auto b1 = al_at(buf, p1);
        if (b1 < int64_t{128}) {
          return ok(al_cons(((b0 & int64_t{127}) | al_shl(b1, int64_t{7})), al_fx_add(pos, int64_t{2})));
        } else {
          return decode_varint_i64_loop(
            buf,
            n,
            al_fx_add(pos, int64_t{2}),
            int64_t{14},
            ((b0 & int64_t{127}) | al_shl((b1 & int64_t{127}), int64_t{7})),
            pos
          );
        }
      }
    }
  }
}

/// Apply Protobuf 64-bit ZigZag encoding to a two's-complement signed ProtoU64.
[[nodiscard]] ProtoU64 proto_zigzag_encode_u64(ProtoU64 v) {
  const auto hi = u32(v.hi);
  const auto lo = u32(v.lo);
  const auto sign = ((hi >= int64_t{2147483648LL}) ? int64_t{4294967295LL} : int64_t{0});
  const auto sh_hi = u32((al_shl(hi, int64_t{1}) | al_shr(lo, int64_t{31})));
  const auto sh_lo = u32(al_shl(lo, int64_t{1}));
  return make_protou64((sh_hi ^ sign), (sh_lo ^ sign));
}

/// Reverse Protobuf 64-bit ZigZag encoding back to a two's-complement signed ProtoU64.
[[nodiscard]] ProtoU64 proto_zigzag_decode_u64(ProtoU64 v) {
  const auto hi = u32(v.hi);
  const auto lo = u32(v.lo);
  const auto mask = (((lo & int64_t{1}) == int64_t{1}) ? int64_t{4294967295LL} : int64_t{0});
  const auto ur_hi = al_shr(hi, int64_t{1});
  const auto ur_lo = u32((al_shr(lo, int64_t{1}) | al_shl((hi & int64_t{1}), int64_t{31})));
  return make_protou64((ur_hi ^ mask), (ur_lo ^ mask));
}

/// Encode a signed 61-bit integer using Protobuf sint64 ZigZag varint encoding.
[[nodiscard]] std::string proto_encode_sint64(int64_t n) {
  if ((n >= int64_t{-288230376151711744LL}) && (n < int64_t{288230376151711744LL})) {
    return encode_varint_pos(al_if((n < int64_t{0}), [&]() { return al_fx_sub(al_fx_mul(int64_t{-2}, n), int64_t{1}); }, [&]() { return al_shl(n, int64_t{1}); }));
  } else {
    return proto_encode_varint_u64(proto_zigzag_encode_u64(proto_i64_to_u64(n)));
  }
}

/// Decode a Protobuf sint64 ZigZag varint starting at pos into a signed 61-bit i64.
[[nodiscard]] Result<std::pair<int64_t, int64_t>, std::string> proto_decode_sint64(std::string buf, int64_t pos) {
  const auto n = al_len(buf);
  if (pos < int64_t{0}) {
    return err("varint: negative offset");
  } else if (pos >= n) {
    return err("varint: truncated input");
  } else {
    const auto b0 = al_at(buf, pos);
    if (b0 < int64_t{128}) {
      return ok(al_cons(al_if(((b0 & int64_t{1}) == int64_t{1}), [&]() { return al_fx_sub(int64_t{0}, al_fx_add(al_shr(b0, int64_t{1}), int64_t{1})); }, [&]() { return al_shr(b0, int64_t{1}); }), al_fx_add(pos, int64_t{1})));
    } else {
      (void)(proto_decode_varint_u64(buf, pos));
      if (false) {
        return err(e);
      }
      if (false) {
        (void)(proto_u64_to_i64(proto_zigzag_decode_u64(al_head(p))));
        if (false) {
          return err(e);
        }
        if (false) {
          return ok(al_cons(v, al_tail(p)));
        }
        return {};
      }
      return {};
    }
  }
}

/// Encode the low 32 bits of v as 4 little-endian bytes (Protobuf fixed32).
[[nodiscard]] std::string proto_encode_fixed32(int64_t v) {
  return al_bytes_u32(u32(v));
}

/// Return t iff [pos, pos+width) lies inside a buffer of n bytes, written as `pos > n - width`
/// so an extreme pos can never wrap the 61-bit fixnum sum past the bound.
// local
[[nodiscard]] bool span_ok(int64_t pos, int64_t width, int64_t n) {
  return ((pos >= int64_t{0}) && (n >= width) && (pos <= al_fx_sub(n, width)));
}

/// Decode an unsigned 32-bit little-endian integer starting at pos.
[[nodiscard]] Result<std::pair<int64_t, int64_t>, std::string> proto_decode_fixed32(std::string buf, int64_t pos) {
  if (!(span_ok(pos, int64_t{4}, al_len(buf)))) {
    return err("fixed32: truncated input");
  } else {
    return ok(al_cons(decode_u32_le(buf, pos), al_fx_add(pos, int64_t{4})));
  }
}

/// Encode a signed 32-bit integer as 4 little-endian bytes (Protobuf sfixed32).
[[nodiscard]] std::string proto_encode_sfixed32(int64_t v) {
  return al_bytes_u32(u32(v));
}

/// Decode a signed 32-bit little-endian integer starting at pos.
[[nodiscard]] Result<std::pair<int64_t, int64_t>, std::string> proto_decode_sfixed32(std::string buf, int64_t pos) {
  (void)(proto_decode_fixed32(buf, pos));
  if (false) {
    return err(e);
  }
  if (false) {
    const auto u = al_head(p);
    return ok(al_cons(al_if((u >= int64_t{2147483648LL}), [&]() { return al_fx_sub(u, int64_t{4294967296LL}); }, [&]() { return u; }), al_tail(p)));
  }
  return {};
}

/// Encode a full 64-bit ProtoU64 as 8 little-endian bytes (Protobuf fixed64).
[[nodiscard]] std::string proto_encode_fixed64_u64(ProtoU64 v) {
  return al_cat(al_bytes_u32(u32(v.lo)), al_bytes_u32(u32(v.hi)));
}

/// Decode 8 little-endian bytes starting at pos into a full 64-bit ProtoU64.
[[nodiscard]] Result<std::pair<ProtoU64, int64_t>, std::string> proto_decode_fixed64_u64(std::string buf, int64_t pos) {
  if (!(span_ok(pos, int64_t{8}, al_len(buf)))) {
    return err("fixed64: truncated input");
  } else {
    const auto lo = decode_u32_le(buf, pos);
    const auto hi = decode_u32_le(buf, al_fx_add(pos, int64_t{4}));
    return ok(al_cons(make_protou64(hi, lo), al_fx_add(pos, int64_t{8})));
  }
}

/// Encode a signed 61-bit i64 as 8 little-endian bytes (Protobuf fixed64/sfixed64).
[[nodiscard]] std::string proto_encode_fixed64(int64_t v) {
  return al_bytes_u64(v);
}

/// Decode 8 little-endian bytes starting at pos into a signed 61-bit i64.
[[nodiscard]] Result<std::pair<int64_t, int64_t>, std::string> proto_decode_fixed64(std::string buf, int64_t pos) {
  (void)(proto_decode_fixed64_u64(buf, pos));
  if (false) {
    return err(e);
  }
  if (false) {
    (void)(proto_u64_to_i64(al_head(p)));
    if (false) {
      return err(e);
    }
    if (false) {
      return ok(al_cons(v, al_tail(p)));
    }
    return {};
  }
  return {};
}

/// Encode a validated field tag `(field-num << 3) | wire-type` directly without Result wrapping.
// local
[[nodiscard]] std::string encode_tag_raw(int64_t field_num, int64_t wire_type) {
  return encode_varint_pos((al_shl(field_num, int64_t{3}) | wire_type));
}

/// Encode a Protobuf field tag `(field-num << 3) | wire-type` as a varint, failing closed on a field
/// number outside 1..PB-MAX-FIELD-NUM or a wire type other than 0, 1, 2, or 5 (groups are unsupported).
[[nodiscard]] Result<std::string, std::string> proto_encode_tag(int64_t field_num, int64_t wire_type) {
  if ((field_num < int64_t{1}) || (field_num > int64_t{536870911})) {
    return err("tag: field number out of valid range 1..536870911");
  } else if (!((wire_type == int64_t{0}) ||
    (wire_type == int64_t{1}) ||
    (wire_type == int64_t{2}) ||
    (wire_type == int64_t{5}))) {
    return err("tag: wire type must be 0, 1, 2, or 5");
  } else {
    return ok(encode_tag_raw(field_num, wire_type));
  }
}

/// Prefix an encoded field value with a validated tag without intermediate Result allocation.
// local
[[nodiscard]] Result<std::string, std::string> tagged(int64_t num, int64_t wire_type, std::string payload) {
  if ((num < int64_t{1}) || (num > int64_t{536870911})) {
    return err("tag: field number out of valid range 1..536870911");
  } else {
    return ok(al_cat(encode_tag_raw(num, wire_type), payload));
  }
}

/// Concatenate encoded field parts in order, returning the first error if any part failed.
// local
[[nodiscard]] Result<std::string, std::string> concat_loop(std::vector<Result<std::string, std::string>> parts, std::vector<std::string> acc) {
  if (al_list_empty(parts)) {
    return ok(al_bytes_concat(al_reverse(acc)));
  } else {
    (void)(al_head(parts));
    if (false) {
      return err(e);
    }
    if (false) {
      return concat_loop(al_tail(parts), al_cons(s, acc));
    }
    return {};
  }
}

/// Join a list of fallible field encodings into one message, failing closed on the first error.
[[nodiscard]] Result<std::string, std::string> proto_concat(std::vector<Result<std::string, std::string>> parts) {
  return concat_loop(parts, {});
}

/// Decode a Protobuf field tag starting at pos, validating field number and wire type.
[[nodiscard]] Result<std::pair<std::pair<int64_t, int64_t>, int64_t>, std::string> proto_decode_tag(std::string buf, int64_t pos) {
  (void)(proto_decode_varint_u64(buf, pos));
  if (false) {
    return err(e);
  }
  if (false) {
    const auto u = al_head(p);
    const auto hi = u.hi;
    const auto lo = u.lo;
    if (!(hi == int64_t{0})) {
      return err("tag: field number exceeds 32-bit tag range");
    } else {
      const auto fnum = al_shr(lo, int64_t{3});
      const auto wtype = (lo & int64_t{7});
      if ((fnum < int64_t{1}) || (fnum > int64_t{536870911})) {
        return err("tag: field number out of valid range 1..536870911");
      } else if ((wtype == int64_t{3}) || (wtype == int64_t{4})) {
        return err("tag: deprecated group wire types 3 and 4 are unsupported");
      } else if ((!(wtype == int64_t{0})) &&
        (!(wtype == int64_t{1})) &&
        (!(wtype == int64_t{2})) &&
        (!(wtype == int64_t{5}))) {
        return err("tag: invalid wire type");
      } else {
        return ok(al_cons(al_cons(fnum, wtype), al_tail(p)));
      }
    }
  }
  return {};
}

/// Encode a varint field (int32/int64/uint32/uint64/enum) with field number num, packing
/// 1-byte tag + 1..3-byte positive varints into a single bytes-u32 write.
[[nodiscard]] Result<std::string, std::string> proto_field_varint(int64_t num, int64_t n) {
  if ((num < int64_t{1}) || (num > int64_t{536870911})) {
    return err("tag: field number out of valid range 1..536870911");
  } else if ((num <= int64_t{15}) && (n >= int64_t{0}) && (n < int64_t{2097152})) {
    const auto tag = al_shl(num, int64_t{3});
    if (n < int64_t{128}) {
      return ok(al_sub(al_bytes_u32((tag | al_shl(n, int64_t{8}))), int64_t{0}, int64_t{2}));
    } else if (n < int64_t{16384}) {
      return ok(al_sub(al_bytes_u32((tag | (al_shl(((n & int64_t{127}) | int64_t{128}), int64_t{8}) | al_shl(al_shr(n, int64_t{7}), int64_t{16})))), int64_t{0}, int64_t{3}));
    } else {
      return ok(al_bytes_u32((tag | (al_shl(((n & int64_t{127}) | int64_t{128}), int64_t{8}) | (al_shl(((al_shr(n, int64_t{7}) & int64_t{127}) | int64_t{128}), int64_t{16}) | al_shl(al_shr(n, int64_t{14}), int64_t{24}))))));
    }
  } else {
    return ok(al_cat(encode_tag_raw(num, int64_t{0}), proto_encode_varint(n)));
  }
}

/// Encode a full 64-bit unsigned varint field with field number num.
[[nodiscard]] Result<std::string, std::string> proto_field_varint_u64(int64_t num, ProtoU64 v) {
  return tagged(num, int64_t{0}, proto_encode_varint_u64(v));
}

/// Encode a ZigZag sint64 field with field number num.
[[nodiscard]] Result<std::string, std::string> proto_field_sint64(int64_t num, int64_t n) {
  return tagged(num, int64_t{0}, proto_encode_sint64(n));
}

/// Encode a boolean field with field number num.
[[nodiscard]] Result<std::string, std::string> proto_field_bool(int64_t num, bool b) {
  return tagged(num, int64_t{0}, al_bytes_byte((b ? int64_t{1} : int64_t{0})));
}

/// Encode a fixed32/sfixed32 field with field number num.
[[nodiscard]] Result<std::string, std::string> proto_field_fixed32(int64_t num, int64_t n) {
  return tagged(num, int64_t{5}, al_bytes_u32(u32(n)));
}

/// Encode a fixed64/sfixed64 field from a 61-bit i64 with field number num.
[[nodiscard]] Result<std::string, std::string> proto_field_fixed64(int64_t num, int64_t n) {
  return tagged(num, int64_t{1}, al_bytes_u64(n));
}

/// Encode a full 64-bit fixed64 field from ProtoU64 with field number num.
[[nodiscard]] Result<std::string, std::string> proto_field_fixed64_u64(int64_t num, ProtoU64 v) {
  return tagged(num, int64_t{1}, proto_encode_fixed64_u64(v));
}

/// Encode a length-delimited bytes field, failing closed above the 16 MiB PB-MAX-LEN decode bound.
[[nodiscard]] Result<std::string, std::string> proto_field_bytes(int64_t num, std::string data) {
  const auto n = al_len(data);
  if (n > int64_t{16777216}) {
    return err("proto: length-delimited field exceeds 16 MiB bound");
  } else if ((num < int64_t{1}) || (num > int64_t{536870911})) {
    return err("tag: field number out of valid range 1..536870911");
  } else {
    return ok(al_cat(encode_tag_raw(num, int64_t{2}), encode_varint_pos(n), data));
  }
}

/// Return t iff b is a UTF-8 continuation byte (0x80..0xBF).
// local
[[nodiscard]] bool utf8_cont_p(int64_t b) {
  return ((b >= int64_t{128}) && (b <= int64_t{191}));
}

/// Validate RFC 3629 UTF-8 bytes in s starting at pos (rejecting overlongs, surrogates, and > U+10FFFF).
// local
[[nodiscard]] bool valid_utf8_loop(std::string s, int64_t pos, int64_t n) {
  if (pos >= n) {
    return true;
  } else {
    const auto b0 = al_at(s, pos);
    if (b0 < int64_t{128}) {
      return valid_utf8_loop(s, al_fx_add(pos, int64_t{1}), n);
    } else if ((b0 >= int64_t{194}) && (b0 <= int64_t{223})) {
      if ((al_fx_add(pos, int64_t{1}) < n) && utf8_cont_p(al_at(s, al_fx_add(pos, int64_t{1})))) {
        return valid_utf8_loop(s, al_fx_add(pos, int64_t{2}), n);
      } else {
        return false;
      }
    } else if ((b0 >= int64_t{224}) && (b0 <= int64_t{239})) {
      if (al_fx_add(pos, int64_t{2}) >= n) {
        return false;
      } else {
        const auto b1 = al_at(s, al_fx_add(pos, int64_t{1}));
        const auto b2 = al_at(s, al_fx_add(pos, int64_t{2}));
        if (!utf8_cont_p(b2)) {
          return false;
        } else if (b0 == int64_t{224}) {
          if ((b1 >= int64_t{160}) && (b1 <= int64_t{191})) {
            return valid_utf8_loop(s, al_fx_add(pos, int64_t{3}), n);
          } else {
            return false;
          }
        } else if (b0 == int64_t{237}) {
          if ((b1 >= int64_t{128}) && (b1 <= int64_t{159})) {
            return valid_utf8_loop(s, al_fx_add(pos, int64_t{3}), n);
          } else {
            return false;
          }
        } else if (utf8_cont_p(b1)) {
          return valid_utf8_loop(s, al_fx_add(pos, int64_t{3}), n);
        } else {
          return false;
        }
      }
    } else if ((b0 >= int64_t{240}) && (b0 <= int64_t{244})) {
      if (al_fx_add(pos, int64_t{3}) >= n) {
        return false;
      } else {
        const auto b1 = al_at(s, al_fx_add(pos, int64_t{1}));
        const auto b2 = al_at(s, al_fx_add(pos, int64_t{2}));
        const auto b3 = al_at(s, al_fx_add(pos, int64_t{3}));
        if (!(utf8_cont_p(b2) && utf8_cont_p(b3))) {
          return false;
        } else if (b0 == int64_t{240}) {
          if ((b1 >= int64_t{144}) && (b1 <= int64_t{191})) {
            return valid_utf8_loop(s, al_fx_add(pos, int64_t{4}), n);
          } else {
            return false;
          }
        } else if (b0 == int64_t{244}) {
          if ((b1 >= int64_t{128}) && (b1 <= int64_t{143})) {
            return valid_utf8_loop(s, al_fx_add(pos, int64_t{4}), n);
          } else {
            return false;
          }
        } else if (utf8_cont_p(b1)) {
          return valid_utf8_loop(s, al_fx_add(pos, int64_t{4}), n);
        } else {
          return false;
        }
      }
    } else {
      return false;
    }
  }
}

/// Return t iff s is valid RFC 3629 UTF-8.
// local
[[nodiscard]] bool valid_utf8_p(std::string s) {
  return valid_utf8_loop(s, int64_t{0}, al_len(s));
}

/// Encode a length-delimited UTF-8 string field with field number num, rejecting invalid UTF-8.
[[nodiscard]] Result<std::string, std::string> proto_field_string(int64_t num, std::string s) {
  if (!valid_utf8_p(s)) {
    return err("proto: string field contains invalid UTF-8");
  } else {
    return proto_field_bytes(num, s);
  }
}

/// Encode an embedded length-delimited submessage with field number num.
[[nodiscard]] Result<std::string, std::string> proto_field_submsg(int64_t num, std::string msg_bytes) {
  return proto_field_bytes(num, msg_bytes);
}

/// Encode a list of ProtoField records into a flat chunk list for single-pass bytes-concat,
/// verifying each field number and that wire-type matches the ProtoVal variant.
// local
[[nodiscard]] Result<std::string, std::string> encode_fields_loop(std::vector<ProtoField> fs, std::vector<std::string> acc) {
  if (al_list_empty(fs)) {
    return ok(al_bytes_concat(al_reverse(acc)));
  } else {
    const auto f = al_head(fs);
    const auto num = f.num;
    const auto wt = f.wire_type;
    if ((num < int64_t{1}) || (num > int64_t{536870911})) {
      return err("tag: field number out of valid range 1..536870911");
    } else {
      const auto xar_m = f.val;
      if (const auto* xar_v = al_get_if<PbVarint>(xar_m)) {
        const auto u = xar_v->val;
        if (wt == int64_t{0}) {
          return encode_fields_loop(
            al_tail(fs),
            al_cons(proto_encode_varint_u64(u), al_cons(encode_tag_raw(num, int64_t{0}), acc))
          );
        } else {
          return err("proto: ProtoField wire-type does not match PbVarint");
        }
      }
      if (const auto* xar_v = al_get_if<PbFixed64>(xar_m)) {
        const auto u = xar_v->val;
        if (wt == int64_t{1}) {
          return encode_fields_loop(
            al_tail(fs),
            al_cons(proto_encode_fixed64_u64(u), al_cons(encode_tag_raw(num, int64_t{1}), acc))
          );
        } else {
          return err("proto: ProtoField wire-type does not match PbFixed64");
        }
      }
      if (const auto* xar_v = al_get_if<PbBytes>(xar_m)) {
        const auto bs = xar_v->val;
        const auto blen = al_len(bs);
        if (!(wt == int64_t{2})) {
          return err("proto: ProtoField wire-type does not match PbBytes");
        } else if (blen > int64_t{16777216}) {
          return err("proto: length-delimited field exceeds 16 MiB bound");
        } else {
          return encode_fields_loop(
            al_tail(fs),
            al_cons(bs, al_cons(encode_varint_pos(blen), al_cons(encode_tag_raw(num, int64_t{2}), acc)))
          );
        }
      }
      if (const auto* xar_v = al_get_if<PbFixed32>(xar_m)) {
        const auto v = xar_v->val;
        if (wt == int64_t{5}) {
          return encode_fields_loop(
            al_tail(fs),
            al_cons(al_bytes_u32(u32(v)), al_cons(encode_tag_raw(num, int64_t{5}), acc))
          );
        } else {
          return err("proto: ProtoField wire-type does not match PbFixed32");
        }
      }
      return {};
    }
  }
}

/// Encode a list of ProtoField records into Protobuf binary wire format, failing on an invalid tag.
[[nodiscard]] Result<std::string, std::string> proto_encode_fields(std::vector<ProtoField> fields) {
  return encode_fields_loop(fields, {});
}

/// Encode a list of varints into packed payload bytes, failing fast on count or 16 MiB bounds.
// local
[[nodiscard]] Result<std::string, std::string> pack_varints(std::vector<int64_t> xs, int64_t cnt, int64_t nbytes, std::vector<std::string> acc) {
  if (al_list_empty(xs)) {
    return ok(al_bytes_concat(al_reverse(acc)));
  } else if (cnt >= int64_t{1048576}) {
    return err("packed: exceeds maximum element count");
  } else {
    const auto chunk = proto_encode_varint(al_head(xs));
    const auto next_bytes = al_fx_add(nbytes, al_len(chunk));
    if (next_bytes > int64_t{16777216}) {
      return err("proto: length-delimited field exceeds 16 MiB bound");
    } else {
      return pack_varints(al_tail(xs), al_fx_add(cnt, int64_t{1}), next_bytes, al_cons(chunk, acc));
    }
  }
}

/// Emit a packed field encoder body, validating the field number before eliding an empty payload.
// macro
[[nodiscard]] AlVal packed_field(auto num, auto xs, auto payload_expr) {
  return al_quasiquote(sexp(
    al_sym("match"),
    sexp(al_sym("proto-encode-tag"), al_unquote(num), int64_t{2}),
    sexp(sexp(al_sym("err"), al_sym("e")), sexp(al_sym("err"), al_sym("e"))),
    sexp(
      sexp(al_sym("ok"), al_sym("tag")),
      sexp(
        al_sym("if"),
        sexp(al_sym("null"), al_unquote(xs)),
        sexp(al_sym("ok"), ""),
        sexp(
          al_sym("match"),
          al_unquote(payload_expr),
          sexp(sexp(al_sym("err"), al_sym("e")), sexp(al_sym("err"), al_sym("e"))),
          sexp(
            sexp(al_sym("ok"), al_sym("payload")),
            sexp(
              al_sym("ok"),
              sexp(
                al_sym("cat"),
                al_sym("tag"),
                sexp(al_sym("encode-varint-pos"), sexp(al_sym("len"), al_sym("payload"))),
                al_sym("payload")
              )
            )
          )
        )
      )
    )
  ));
}

/// Encode a packed repeated varint field with field number num (always validating num).
[[nodiscard]] Result<std::string, std::string> proto_encode_packed_varint(int64_t num, std::vector<int64_t> xs) {
  return packed_field(num, xs, pack_varints(xs, int64_t{0}, int64_t{0}, {}));
}

/// Decode packed repeated varints from a length-delimited byte slice with 1-2 byte fast path.
// local
[[nodiscard]] Result<std::vector<int64_t>, std::string> unpack_varints(std::string data, int64_t n, int64_t pos, int64_t count, std::vector<int64_t> acc) {
  if (pos == n) {
    return ok(al_reverse(acc));
  } else if (count >= int64_t{1048576}) {
    return err("packed: exceeds maximum element count");
  } else {
    const auto b0 = al_at(data, pos);
    if (b0 < int64_t{128}) {
      return unpack_varints(
        data,
        n,
        al_fx_add(pos, int64_t{1}),
        al_fx_add(count, int64_t{1}),
        al_cons(b0, acc)
      );
    } else {
      const auto p1 = al_fx_add(pos, int64_t{1});
      if (p1 >= n) {
        return err("varint: truncated input");
      } else {
        const auto b1 = al_at(data, p1);
        if (b1 < int64_t{128}) {
          return unpack_varints(
            data,
            n,
            al_fx_add(pos, int64_t{2}),
            al_fx_add(count, int64_t{1}),
            al_cons(((b0 & int64_t{127}) | al_shl(b1, int64_t{7})), acc)
          );
        } else {
          (void)(proto_decode_varint(data, pos));
          if (false) {
            return err(e);
          }
          if (false) {
            return unpack_varints(
              data,
              n,
              al_tail(p),
              al_fx_add(count, int64_t{1}),
              al_cons(al_head(p), acc)
            );
          }
          return {};
        }
      }
    }
  }
}

/// Decode a packed repeated varint payload into a list of i64 values.
[[nodiscard]] Result<std::vector<int64_t>, std::string> proto_decode_packed_varint(std::string data) {
  if (al_len(data) > int64_t{16777216}) {
    return err("proto: length-delimited field exceeds 16 MiB bound");
  } else {
    return unpack_varints(data, al_len(data), int64_t{0}, int64_t{0}, {});
  }
}

/// Encode a list of sint64 values into packed ZigZag varint bytes, failing fast on bounds.
// local
[[nodiscard]] Result<std::string, std::string> pack_sint64s(std::vector<int64_t> xs, int64_t cnt, int64_t nbytes, std::vector<std::string> acc) {
  if (al_list_empty(xs)) {
    return ok(al_bytes_concat(al_reverse(acc)));
  } else if (cnt >= int64_t{1048576}) {
    return err("packed: exceeds maximum element count");
  } else {
    const auto chunk = proto_encode_sint64(al_head(xs));
    const auto next_bytes = al_fx_add(nbytes, al_len(chunk));
    if (next_bytes > int64_t{16777216}) {
      return err("proto: length-delimited field exceeds 16 MiB bound");
    } else {
      return pack_sint64s(al_tail(xs), al_fx_add(cnt, int64_t{1}), next_bytes, al_cons(chunk, acc));
    }
  }
}

/// Encode a packed repeated sint64 field with field number num (always validating num).
[[nodiscard]] Result<std::string, std::string> proto_encode_packed_sint64(int64_t num, std::vector<int64_t> xs) {
  return packed_field(num, xs, pack_sint64s(xs, int64_t{0}, int64_t{0}, {}));
}

/// Decode packed repeated sint64 values from a length-delimited byte slice.
// local
[[nodiscard]] Result<std::vector<int64_t>, std::string> unpack_sint64s(std::string data, int64_t n, int64_t pos, int64_t count, std::vector<int64_t> acc) {
  if (pos == n) {
    return ok(al_reverse(acc));
  } else if (count >= int64_t{1048576}) {
    return err("packed: exceeds maximum element count");
  } else {
    (void)(proto_decode_sint64(data, pos));
    if (false) {
      return err(e);
    }
    if (false) {
      return unpack_sint64s(
        data,
        n,
        al_tail(p),
        al_fx_add(count, int64_t{1}),
        al_cons(al_head(p), acc)
      );
    }
    return {};
  }
}

/// Decode a packed repeated sint64 payload into a list of i64 values.
[[nodiscard]] Result<std::vector<int64_t>, std::string> proto_decode_packed_sint64(std::string data) {
  if (al_len(data) > int64_t{16777216}) {
    return err("proto: length-delimited field exceeds 16 MiB bound");
  } else {
    return unpack_sint64s(data, al_len(data), int64_t{0}, int64_t{0}, {});
  }
}

/// Encode a list of fixed32 values into packed 4-byte LE chunks, failing fast on bounds.
// local
[[nodiscard]] Result<std::string, std::string> pack_fixed32s(std::vector<int64_t> xs, int64_t cnt, std::vector<std::string> acc) {
  if (al_list_empty(xs)) {
    return ok(al_bytes_concat(al_reverse(acc)));
  } else if (cnt >= int64_t{1048576}) {
    return err("packed: exceeds maximum element count");
  } else {
    return pack_fixed32s(
      al_tail(xs),
      al_fx_add(cnt, int64_t{1}),
      al_cons(proto_encode_fixed32(al_head(xs)), acc)
    );
  }
}

/// Encode a packed repeated fixed32 field with field number num (always validating num).
[[nodiscard]] Result<std::string, std::string> proto_encode_packed_fixed32(int64_t num, std::vector<int64_t> xs) {
  return packed_field(num, xs, pack_fixed32s(xs, int64_t{0}, {}));
}

/// Decode packed repeated fixed32 values from a length-delimited byte slice.
// local
[[nodiscard]] Result<std::vector<int64_t>, std::string> unpack_fixed32s(std::string data, int64_t n, int64_t pos, int64_t count, std::vector<int64_t> acc) {
  if (pos == n) {
    return ok(al_reverse(acc));
  } else if (count >= int64_t{1048576}) {
    return err("packed: exceeds maximum element count");
  } else {
    (void)(proto_decode_fixed32(data, pos));
    if (false) {
      return err(e);
    }
    if (false) {
      return unpack_fixed32s(
        data,
        n,
        al_tail(p),
        al_fx_add(count, int64_t{1}),
        al_cons(al_head(p), acc)
      );
    }
    return {};
  }
}

/// Decode a packed repeated fixed32 payload into a list of unsigned 32-bit i64 values.
[[nodiscard]] Result<std::vector<int64_t>, std::string> proto_decode_packed_fixed32(std::string data) {
  if (al_len(data) > int64_t{16777216}) {
    return err("proto: length-delimited field exceeds 16 MiB bound");
  } else if (!(al_mod(al_len(data), int64_t{4}) == int64_t{0})) {
    return err("packed fixed32: byte length is not a multiple of 4");
  } else {
    return unpack_fixed32s(data, al_len(data), int64_t{0}, int64_t{0}, {});
  }
}

/// Encode a list of fixed64 values into packed 8-byte LE chunks, failing fast on bounds.
// local
[[nodiscard]] Result<std::string, std::string> pack_fixed64s(std::vector<int64_t> xs, int64_t cnt, std::vector<std::string> acc) {
  if (al_list_empty(xs)) {
    return ok(al_bytes_concat(al_reverse(acc)));
  } else if (cnt >= int64_t{1048576}) {
    return err("packed: exceeds maximum element count");
  } else {
    return pack_fixed64s(
      al_tail(xs),
      al_fx_add(cnt, int64_t{1}),
      al_cons(proto_encode_fixed64(al_head(xs)), acc)
    );
  }
}

/// Encode a packed repeated fixed64 field with field number num (always validating num).
[[nodiscard]] Result<std::string, std::string> proto_encode_packed_fixed64(int64_t num, std::vector<int64_t> xs) {
  return packed_field(num, xs, pack_fixed64s(xs, int64_t{0}, {}));
}

/// Decode packed repeated fixed64 values from a length-delimited byte slice.
// local
[[nodiscard]] Result<std::vector<int64_t>, std::string> unpack_fixed64s(std::string data, int64_t n, int64_t pos, int64_t count, std::vector<int64_t> acc) {
  if (pos == n) {
    return ok(al_reverse(acc));
  } else if (count >= int64_t{1048576}) {
    return err("packed: exceeds maximum element count");
  } else {
    (void)(proto_decode_fixed64(data, pos));
    if (false) {
      return err(e);
    }
    if (false) {
      return unpack_fixed64s(
        data,
        n,
        al_tail(p),
        al_fx_add(count, int64_t{1}),
        al_cons(al_head(p), acc)
      );
    }
    return {};
  }
}

/// Decode a packed repeated fixed64 payload into a list of i64 values.
[[nodiscard]] Result<std::vector<int64_t>, std::string> proto_decode_packed_fixed64(std::string data) {
  if (al_len(data) > int64_t{16777216}) {
    return err("proto: length-delimited field exceeds 16 MiB bound");
  } else if (!(al_mod(al_len(data), int64_t{8}) == int64_t{0})) {
    return err("packed fixed64: byte length is not a multiple of 8");
  } else {
    return unpack_fixed64s(data, al_len(data), int64_t{0}, int64_t{0}, {});
  }
}

/// Skip a single field value starting at pos given its decoded wire-type, returning next offset.
/// Rejects negative or out-of-range offsets for every wire type before any arithmetic.
[[nodiscard]] Result<int64_t, std::string> proto_skip_field(std::string buf, int64_t pos, int64_t wire_type) {
  const auto n = al_len(buf);
  if ((pos < int64_t{0}) || (pos > n)) {
    return err("skip: offset out of range");
  } else if (wire_type == int64_t{0}) {
    (void)(proto_decode_varint_u64(buf, pos));
    if (false) {
      return err(e);
    }
    if (false) {
      return ok(al_tail(p));
    }
    return {};
  } else if (wire_type == int64_t{1}) {
    if (span_ok(pos, int64_t{8}, n)) {
      return ok(al_fx_add(pos, int64_t{8}));
    } else {
      return err("skip: truncated fixed64");
    }
  } else if (wire_type == int64_t{2}) {
    (void)(proto_decode_varint_u64(buf, pos));
    if (false) {
      return err(e);
    }
    if (false) {
      const auto u = al_head(p);
      const auto start = al_tail(p);
      if ((!(u.hi == int64_t{0})) || (u.lo > int64_t{16777216})) {
        return err("skip: length-delimited size exceeds 16 MiB bound");
      } else {
        const auto end = al_fx_add(start, u.lo);
        if (end > n) {
          return err("skip: truncated length-delimited field");
        } else {
          return ok(end);
        }
      }
    }
    return {};
  } else if (wire_type == int64_t{5}) {
    if (span_ok(pos, int64_t{4}, n)) {
      return ok(al_fx_add(pos, int64_t{4}));
    } else {
      return err("skip: truncated fixed32");
    }
  } else {
    return err("skip: unsupported wire type");
  }
}

/// Decode one field value given validated field number and wire type and tail-continue msg loop.
// local
[[nodiscard]] Result<std::vector<ProtoField>, std::string> decode_field_and_continue(std::string buf, int64_t n, int64_t pos, int64_t fnum, int64_t wtype, int64_t count, std::vector<ProtoField> acc) {
  if (wtype == int64_t{0}) {
    if (pos >= n) {
      return err("varint: truncated input");
    } else {
      const auto b0 = al_at(buf, pos);
      if (b0 < int64_t{128}) {
        return decode_msg_loop(
          buf,
          n,
          al_fx_add(pos, int64_t{1}),
          al_fx_add(count, int64_t{1}),
          al_cons(make_protofield(fnum, int64_t{0}, PbVarint{make_protou64(int64_t{0}, b0)}), acc)
        );
      } else {
        const auto p1 = al_fx_add(pos, int64_t{1});
        if (p1 >= n) {
          return err("varint: truncated input");
        } else {
          const auto b1 = al_at(buf, p1);
          if (b1 < int64_t{128}) {
            return decode_msg_loop(
              buf,
              n,
              al_fx_add(pos, int64_t{2}),
              al_fx_add(count, int64_t{1}),
              al_cons(make_protofield(
                fnum,
                int64_t{0},
                PbVarint{make_protou64(int64_t{0}, ((b0 & int64_t{127}) | al_shl(b1, int64_t{7})))}
              ), acc)
            );
          } else {
            (void)(proto_decode_varint_u64(buf, pos));
            if (false) {
              return err(e);
            }
            if (false) {
              return decode_msg_loop(
                buf,
                n,
                al_tail(p),
                al_fx_add(count, int64_t{1}),
                al_cons(make_protofield(fnum, int64_t{0}, PbVarint{al_head(p)}), acc)
              );
            }
            return {};
          }
        }
      }
    }
  } else if (wtype == int64_t{1}) {
    if (!(span_ok(pos, int64_t{8}, n))) {
      return err("fixed64: truncated input");
    } else {
      const auto lo = al_bytes_u32_at(buf, pos);
      const auto hi = al_bytes_u32_at(buf, al_fx_add(pos, int64_t{4}));
      return decode_msg_loop(
        buf,
        n,
        al_fx_add(pos, int64_t{8}),
        al_fx_add(count, int64_t{1}),
        al_cons(make_protofield(fnum, int64_t{1}, PbFixed64{make_protou64(hi, lo)}), acc)
      );
    }
  } else if (wtype == int64_t{2}) {
    if (pos >= n) {
      return err("varint: truncated input");
    } else {
      const auto b0 = al_at(buf, pos);
      if (b0 < int64_t{128}) {
        const auto start = al_fx_add(pos, int64_t{1});
        const auto end = al_fx_add(start, b0);
        if (end > n) {
          return err("proto: truncated length-delimited field");
        } else {
          return decode_msg_loop(
            buf,
            n,
            end,
            al_fx_add(count, int64_t{1}),
            al_cons(make_protofield(fnum, int64_t{2}, PbBytes{al_sub(buf, start, end)}), acc)
          );
        }
      } else {
        (void)(proto_decode_varint_u64(buf, pos));
        if (false) {
          return err(e);
        }
        if (false) {
          const auto u = al_head(p);
          const auto start = al_tail(p);
          if ((!(u.hi == int64_t{0})) || (u.lo > int64_t{16777216})) {
            return err("proto: length-delimited field exceeds 16 MiB bound");
          } else {
            const auto end = al_fx_add(start, u.lo);
            if (end > n) {
              return err("proto: truncated length-delimited field");
            } else {
              return decode_msg_loop(
                buf,
                n,
                end,
                al_fx_add(count, int64_t{1}),
                al_cons(make_protofield(fnum, int64_t{2}, PbBytes{al_sub(buf, start, end)}), acc)
              );
            }
          }
        }
        return {};
      }
    }
  } else if (wtype == int64_t{5}) {
    if (!(span_ok(pos, int64_t{4}, n))) {
      return err("fixed32: truncated input");
    } else {
      return decode_msg_loop(
        buf,
        n,
        al_fx_add(pos, int64_t{4}),
        al_fx_add(count, int64_t{1}),
        al_cons(make_protofield(fnum, int64_t{5}, PbFixed32{al_bytes_u32_at(buf, pos)}), acc)
      );
    }
  } else {
    return err("proto: unsupported wire type");
  }
}

/// Iteratively decode all fields in a Protobuf message buffer up to PB-MAX-FIELDS, fast-pathing
/// single-byte tags (field numbers 1..15) with zero intermediate tag/Result allocations.
// local
[[nodiscard]] Result<std::vector<ProtoField>, std::string> decode_msg_loop(std::string buf, int64_t n, int64_t pos, int64_t count, std::vector<ProtoField> acc) {
  if (pos == n) {
    return ok(al_reverse(acc));
  } else if (count >= int64_t{1048576}) {
    return err("proto: exceeds maximum field count");
  } else {
    const auto tb = al_at(buf, pos);
    if (tb < int64_t{128}) {
      const auto fnum = al_shr(tb, int64_t{3});
      const auto wtype = (tb & int64_t{7});
      if (fnum < int64_t{1}) {
        return err("tag: field number out of valid range 1..536870911");
      } else if ((wtype == int64_t{3}) || (wtype == int64_t{4})) {
        return err("tag: deprecated group wire types 3 and 4 are unsupported");
      } else if ((!(wtype == int64_t{0})) &&
        (!(wtype == int64_t{1})) &&
        (!(wtype == int64_t{2})) &&
        (!(wtype == int64_t{5}))) {
        return err("tag: invalid wire type");
      } else {
        return decode_field_and_continue(buf, n, al_fx_add(pos, int64_t{1}), fnum, wtype, count, acc);
      }
    } else {
      (void)(proto_decode_tag(buf, pos));
      if (false) {
        return err(e);
      }
      if (false) {
        return decode_field_and_continue(
          buf,
          n,
          al_tail(tp),
          al_head(al_head(tp)),
          al_tail(al_head(tp)),
          count,
          acc
        );
      }
      return {};
    }
  }
}

/// Decode an embedded Protobuf submessage while enforcing the maximum recursion depth.
[[nodiscard]] Result<std::vector<ProtoField>, std::string> proto_decode_submessage(std::string buf, int64_t depth) {
  if (depth < int64_t{0}) {
    return err("proto: negative recursion depth");
  } else if (depth > int64_t{64}) {
    return err("proto: exceeds maximum nesting depth (64)");
  } else if (al_len(buf) > int64_t{16777216}) {
    return err("proto: message exceeds 16 MiB bound");
  } else {
    return decode_msg_loop(buf, al_len(buf), int64_t{0}, int64_t{0}, {});
  }
}

/// Decode a top-level Protobuf binary message into an ordered list of ProtoField records.
[[nodiscard]] Result<std::vector<ProtoField>, std::string> proto_decode_message(std::string buf) {
  return proto_decode_submessage(buf, int64_t{0});
}

/// Return the last field matching field number num (Proto3 singular last-wins semantics), or nil.
// local
[[nodiscard]] std::optional<ProtoField> find_field_loop(std::vector<ProtoField> fields, int64_t num, std::optional<ProtoField> found) {
  if (al_list_empty(fields)) {
    return found;
  } else {
    const auto f = al_head(fields);
    return find_field_loop(
      al_tail(fields),
      num,
      al_if((f.num == num), [&]() { return f; }, [&]() { return found; })
    );
  }
}

/// Find the last ProtoField with field number num, or nil if absent.
[[nodiscard]] std::optional<ProtoField> proto_find_field(std::vector<ProtoField> fields, int64_t num) {
  return find_field_loop(fields, num, std::nullopt);
}

/// Collect all ProtoFields matching field number num in wire order.
// local
[[nodiscard]] std::vector<ProtoField> find_all_loop(std::vector<ProtoField> fields, int64_t num, std::vector<ProtoField> acc) {
  if (al_list_empty(fields)) {
    return al_reverse(acc);
  } else {
    const auto f = al_head(fields);
    return find_all_loop(
      al_tail(fields),
      num,
      al_if((f.num == num), [&]() { return al_cons(f, acc); }, [&]() { return acc; })
    );
  }
}

/// Return all ProtoFields with field number num in wire order.
[[nodiscard]] std::vector<ProtoField> proto_find_all_fields(std::vector<ProtoField> fields, int64_t num) {
  return find_all_loop(fields, num, {});
}

/// Encode a gRPC 5-byte length-prefixed frame: compressed(1) + big-endian len(4) + payload.
[[nodiscard]] Result<std::string, std::string> grpc_encode_frame(bool compressed, std::string payload) {
  const auto n = al_len(payload);
  if (n > int64_t{16777216}) {
    return err("grpc: payload exceeds 16 MiB bound");
  } else {
    return ok(al_cat(al_bytes_byte((compressed ? int64_t{1} : int64_t{0})), encode_u32_be(n), payload));
  }
}

/// Decode one gRPC 5-byte frame starting at pos, returning (Ok (cons GrpcFrame next-pos)).
[[nodiscard]] Result<std::pair<GrpcFrame, int64_t>, std::string> grpc_decode_frame_at(std::string buf, int64_t pos) {
  const auto n = al_len(buf);
  if (pos < int64_t{0}) {
    return err("grpc: negative offset");
  } else if (!(span_ok(pos, int64_t{5}, n))) {
    return err("incomplete: gRPC 5-byte header truncated");
  } else {
    const auto cflag = al_at(buf, pos);
    const auto plen = decode_u32_be(buf, al_fx_add(pos, int64_t{1}));
    if ((!(cflag == int64_t{0})) && (!(cflag == int64_t{1}))) {
      return err("grpc: invalid compressed flag (must be 0 or 1)");
    } else if (plen > int64_t{16777216}) {
      return err("grpc: frame length exceeds 16 MiB bound");
    } else if (plen > al_fx_sub(n, al_fx_add(pos, int64_t{5}))) {
      return err("incomplete: gRPC payload truncated");
    } else {
      const auto start = al_fx_add(pos, int64_t{5});
      const auto end = al_fx_add(start, plen);
      return ok(al_cons(make_grpcframe((cflag == int64_t{1}), al_sub(buf, start, end)), end));
    }
  }
}

/// Decode a single complete gRPC frame from buf, failing if trailing bytes remain.
[[nodiscard]] Result<GrpcFrame, std::string> grpc_decode_frame(std::string buf) {
  (void)(grpc_decode_frame_at(buf, int64_t{0}));
  if (false) {
    return err(e);
  }
  if (false) {
    if (!(al_tail(p) == al_len(buf))) {
      return err("grpc: trailing bytes after frame");
    } else {
      return ok(al_head(p));
    }
  }
  return {};
}

/// Decode a sequence of concatenated gRPC frames from a stream buffer.
// local
[[nodiscard]] Result<std::vector<GrpcFrame>, std::string> grpc_decode_stream_loop(std::string buf, int64_t n, int64_t pos, int64_t count, std::vector<GrpcFrame> acc) {
  if (pos == n) {
    return ok(al_reverse(acc));
  } else if (count >= int64_t{1048576}) {
    return err("grpc: exceeds maximum frame count");
  } else {
    (void)(grpc_decode_frame_at(buf, pos));
    if (false) {
      return err(e);
    }
    if (false) {
      return grpc_decode_stream_loop(
        buf,
        n,
        al_tail(p),
        al_fx_add(count, int64_t{1}),
        al_cons(al_head(p), acc)
      );
    }
    return {};
  }
}

/// Decode all gRPC 5-byte length-prefixed frames from buf, failing closed on any truncation.
[[nodiscard]] Result<std::vector<GrpcFrame>, std::string> grpc_decode_stream(std::string buf) {
  return grpc_decode_stream_loop(buf, al_len(buf), int64_t{0}, int64_t{0}, {});
}

}  // namespace acr_proto


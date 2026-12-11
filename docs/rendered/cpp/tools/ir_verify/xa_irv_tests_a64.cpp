// [Alien pure view (cpp) | 68 fns, 0 structs | 2 effectful]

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
template <typename T> inline bool al_list_empty(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (requires { x.has_value(); *x; }) return !x.has_value() || al_list_empty(*x);
  else if constexpr (!std::is_same_v<D, std::string> &&
                     requires { typename D::value_type; x.empty(); std::declval<D&>().push_back(std::declval<typename D::value_type>()); }) return x.empty();
  else return al_is_null(x);
}
template <typename T> inline bool al_truthy(const T& x) { return !al_is_null(x); }
inline int64_t al_fx_wrap(uint64_t u) { return static_cast<int64_t>(u << 3) >> 3; }
template <typename A, typename B> inline auto al_fx_add(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) + static_cast<uint64_t>(static_cast<int64_t>(b)));
  } else { return AlVal(a) + AlVal(b); }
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
template <typename T> inline bool al_is_str(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, const char*> || std::is_same_v<D, std::string_view>) { (void)x; return true; }
  else if constexpr (requires { x.is_str(); }) return x.is_str();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_str(*x);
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
template <typename C, typename I> inline auto al_nth(const C& c, const I& i) { return al_at(c, i); }
template <typename C1, typename C2> inline auto al_append(C1 a, const C2& b) {
  if constexpr (requires { a.insert(a.end(), b.begin(), b.end()); }) a.insert(a.end(), b.begin(), b.end());
  else { (void)b; }
  return a;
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
inline std::string al_format_sexp(const AlVal&) { return {}; }
template <typename C> inline std::string al_bytes_concat(const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; for (const auto& s : xs) out += al_str(s); return out;
  } else { (void)xs; return {}; }
}
inline AlVal al_parse_lisp(const std::string&) { return {}; }
inline std::string al_read_file(const std::string&) { return {}; }
inline AlVal al_write_file(const std::string&, const std::string&) { return nullptr; }

[[nodiscard]] std::vector<AlVal> xav_a64_w87_call(std::string fname, std::vector<AlVal> pre, std::vector<AlVal> more);
[[nodiscard]] std::vector<AlVal> xav_a64_r141c_x9_catch(std::string fname, std::vector<AlVal> hnd);

/// Build a 5-element AArch64 MIR dump fixture (no jump-table metadata).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_dump(std::string fname, std::vector<AlVal> insts) {
  return std::vector<AlVal>{
    al_sym("xa-air-a64-mir-dump"),
    "a64-test",
    nullptr,
    nullptr,
    al_list(al_list(fname, int64_t{0}, int64_t{32}, true, insts)),
  };
}

/// Build a two-function AArch64 MIR dump fixture (a verified sibling entry `xfn_w6sib` for tail-guard / closure targets).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_dump2(std::string fname, std::vector<AlVal> insts) {
  return std::vector<AlVal>{
    al_sym("xa-air-a64-mir-dump"),
    "a64-test",
    nullptr,
    nullptr,
    al_list(
      al_list(fname, int64_t{0}, int64_t{32}, true, insts),
      al_list(
        "xfn_w6sib",
        int64_t{0},
        int64_t{32},
        true,
        sexp(sexp(al_sym("lbl"), "xfn_w6sib"), sexp(al_sym("ret")))
      )
    ),
  };
}

/// Build a 6-element AArch64 MIR dump fixture with explicit ordered jump-table metadata.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_jtbl_dump(std::string fname, std::vector<AlVal> insts, std::vector<AlVal> jtbls) {
  return std::vector<AlVal>{
    al_sym("xa-air-a64-mir-dump"),
    "a64-test",
    nullptr,
    nullptr,
    al_list(al_list(fname, int64_t{0}, int64_t{32}, true, insts, jtbls)),
  };
}

/// Drive the shared ACR policy through the AArch64 verifier's direct call path.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_acr_call(std::string tgt) {
  return xav_a64_dump(
    "xfn_a64_acr_policy",
    al_append(sexp(
      sexp(al_sym("lbl"), "xfn_a64_acr_policy"),
      sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
      sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31})
    ), al_cons(al_list(al_sym("bl"), tgt), sexp(
      sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
      sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
      sexp(al_sym("ret"))
    )))
  );
}

/// Check AArch64 label admission only. The shared policy test asserts the arity table separately.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_acr_pos(std::vector<std::pair<std::string, int64_t>> specs, std::vector<AlVal> acc) {
  if (al_list_empty(specs)) {
    return acc;
  } else {
    const auto tgt = al_head(al_head(specs));
    return xav_a64_acr_pos(
      al_tail(specs),
      al_cons(al_list(al_cat("a64-acr-public-", tgt), nullptr, xav_a64_acr_call(tgt)), acc)
    );
  }
}

/// Check that AArch64 cannot call the same internal labels rejected on x86-64.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_acr_neg(std::vector<std::string> targets, std::vector<AlVal> acc) {
  if (al_list_empty(targets)) {
    return acc;
  } else {
    const auto tgt = al_head(targets);
    return xav_a64_acr_neg(
      al_tail(targets),
      al_cons(al_list(
        al_cat("a64-acr-internal-", tgt),
        nullptr,
        xav_a64_acr_call(tgt),
        al_cat("non-user-callable runtime routine: ", tgt)
      ), acc)
    );
  }
}

/// Positive AArch64 MIR fixtures `(name strict-also-p dump)`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_pos_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-pos-frameless-leaf",
      true,
      xav_a64_dump(
        "xfn_a64p1",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64p1"),
          sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{8}),
          sexp(al_sym("dmb-ish")),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-framed-cs-call",
      true,
      xav_a64_dump(
        "xfn_a64p2",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64p2"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("stp-off"), int64_t{20}, int64_t{19}, int64_t{29}, int64_t{-3}),
          sexp(al_sym("mov-rr"), int64_t{19}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{20}, int64_t{1}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldp-off"), int64_t{20}, int64_t{19}, int64_t{29}, int64_t{-3}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-jtbl-cmp-cs",
      true,
      xav_a64_jtbl_dump(
        "xfn_a64p3",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64p3"),
          sexp(al_sym("cmp-i"), int64_t{0}, int64_t{2}),
          sexp(al_sym("bcond"), "cs", "xjtd_p3"),
          sexp(al_sym("adr-lbl"), int64_t{16}, "xjtbl_p3"),
          sexp(al_sym("ldr-rx"), int64_t{16}, int64_t{16}, int64_t{0}, int64_t{1}),
          sexp(al_sym("br"), int64_t{16}),
          sexp(al_sym("lbl"), "xjta_p3"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), "xjtd_p3"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{15}, int64_t{0}),
          sexp(al_sym("ret"))
        ),
        sexp(sexp("xjtbl_p3", "xjta_p3", "xjtd_p3"))
      )
    ),
    al_list(
      "a64-pos-jtbl-and-bm",
      true,
      xav_a64_jtbl_dump(
        "xfn_a64p4",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64p4"),
          sexp(al_sym("and-bm"), int64_t{1}, int64_t{0}, int64_t{0}, int64_t{1}),
          sexp(al_sym("adr-lbl"), int64_t{16}, "xjtbl_p4"),
          sexp(al_sym("ldr-rx"), int64_t{16}, int64_t{16}, int64_t{1}, int64_t{1}),
          sexp(al_sym("br"), int64_t{16}),
          sexp(al_sym("lbl"), "xjta_p4"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), "xjtd_p4"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{15}, int64_t{0}),
          sexp(al_sym("ret"))
        ),
        sexp(sexp("xjtbl_p4", "xjta_p4", "xjtd_p4", "xjtd_p4", "xjtd_p4"))
      )
    ),
    al_list(
      "a64-pos-heap-bump-alloc",
      true,
      xav_a64_dump(
        "xfn_a64p5",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64p5"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("add-i"), int64_t{16}, int64_t{27}, int64_t{24}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{26}),
          sexp(al_sym("bcond"), "hi", ".Lslow"),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{27}),
          sexp(al_sym("mov-rr"), int64_t{27}, int64_t{16}),
          sexp(al_sym("b"), ".Ldone"),
          sexp(al_sym("lbl"), ".Lslow"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{24}, int64_t{0}),
          sexp(al_sym("bl"), "rt_alloc"),
          sexp(al_sym("lbl"), ".Ldone"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-verified-clo-blr",
      true,
      xav_a64_dump(
        "xfn_a64p6",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64p6"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lslow"),
          sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
          sexp(al_sym("ldur-x"), int64_t{16}, int64_t{9}, int64_t{4}),
          sexp(al_sym("blr"), int64_t{16}),
          sexp(al_sym("b"), ".Ldone"),
          sexp(al_sym("lbl"), ".Lslow"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("lbl"), ".Ldone"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-strict-pure-clo",
      true,
      xav_a64_dump(
        "xfn_a64p7",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64p7"),
          sexp(al_sym("adr-lbl-add"), int64_t{0}, "rt_clo_car", int64_t{4}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-tierA-ffi",
      nullptr,
      xav_a64_dump(
        "xfn_a64p8",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64p8"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("bl"), "rt_ffi_read_u8"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-strict-u64-helpers",
      true,
      xav_a64_dump(
        "xfn_a64p9",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64p9"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("bl"), "rt_w1d_val_to_low_u64"),
          sexp(al_sym("bl"), "rt_w1d_u64_to_val"),
          sexp(al_sym("adr-lbl-add"), int64_t{0}, "rt_clo_u64_add", int64_t{4}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
  };
}

/// Negative AArch64 MIR fixtures group 1: privileged/system ops, standalone brk, x18, and unvalidated br/blr.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_priv_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-neg-priv-svc",
      nullptr,
      xav_a64_dump(
        "xfn_a64n1",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n1"),
          sexp(al_sym("movz"), int64_t{8}, int64_t{93}, int64_t{0}),
          sexp(al_sym("svc"), int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden privileged/system instruction: svc"
    ),
    al_list(
      "a64-neg-priv-hvc",
      true,
      xav_a64_dump(
        "xfn_a64n2",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n2"),
          sexp(al_sym("hvc"), int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden privileged/system instruction under --strict-unpriv: hvc"
    ),
    al_list(
      "a64-neg-priv-smc",
      true,
      xav_a64_dump(
        "xfn_a64n3",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n3"),
          sexp(al_sym("smc"), int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden privileged/system instruction under --strict-unpriv: smc"
    ),
    al_list(
      "a64-neg-priv-msr-tpidr",
      nullptr,
      xav_a64_dump(
        "xfn_a64n4",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n4"),
          sexp(al_sym("msr-tpidr"), int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden privileged/system instruction: msr-tpidr"
    ),
    al_list(
      "a64-neg-priv-mrs-tpidr",
      nullptr,
      xav_a64_dump(
        "xfn_a64n5",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n5"),
          sexp(al_sym("mrs-tpidr"), int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden privileged/system instruction: mrs-tpidr"
    ),
    al_list(
      "a64-neg-priv-dc-cvau",
      nullptr,
      xav_a64_dump(
        "xfn_a64n6",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n6"),
          sexp(al_sym("dc-cvau"), int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden privileged/system instruction: dc-cvau"
    ),
    al_list(
      "a64-neg-standalone-brk",
      nullptr,
      xav_a64_dump(
        "xfn_a64n7",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n7"),
          sexp(al_sym("brk"), int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden standalone brk"
    ),
    al_list(
      "a64-neg-write-x18",
      nullptr,
      xav_a64_dump(
        "xfn_a64n8",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n8"),
          sexp(al_sym("movz"), int64_t{18}, int64_t{1}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden write to platform register x18"
    ),
    al_list(
      "a64-neg-unvalidated-br",
      nullptr,
      xav_a64_dump(
        "xfn_a64n9",
        sexp(sexp(al_sym("lbl"), "xfn_a64n9"), sexp(al_sym("br"), int64_t{0}))
      ),
      "unvalidated indirect branch br x0"
    ),
    al_list(
      "a64-neg-unvalidated-blr",
      nullptr,
      xav_a64_dump(
        "xfn_a64n10",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n10"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("blr"), int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "unvalidated indirect call blr x0"
    ),
    al_list(
      "a64-neg-d4a-mrs-disallowed-sysreg",
      nullptr,
      xav_a64_dump(
        "xfn_a64n11",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n11"),
          sexp(al_sym("mrs-sysreg"), int64_t{0}, int64_t{16512}),
          sexp(al_sym("ret"))
        )
      ),
      "disallowed mrs-sysreg encoding: 16512"
    ),
    al_list(
      "a64-neg-d4a-msr-readonly-sysreg",
      nullptr,
      xav_a64_dump(
        "xfn_a64n12",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n12"),
          sexp(al_sym("msr-sysreg"), int64_t{0}, int64_t{22816}),
          sexp(al_sym("ret"))
        )
      ),
      "disallowed msr-sysreg encoding: 22816"
    ),
    al_list(
      "a64-neg-d4a-msr-from-x28",
      nullptr,
      xav_a64_dump(
        "xfn_a64n13",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n13"),
          sexp(al_sym("msr-sysreg"), int64_t{28}, int64_t{24345}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden msr-sysreg from x28"
    ),
  };
}

/// Negative AArch64 MIR fixtures group 2: stack alignment, frame pairing, below-SP writes, x29/x30 & callee-saved.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_frame_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-neg-unaligned-sp",
      nullptr,
      xav_a64_dump(
        "xfn_a64n11",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n11"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{8}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "unaligned stack pointer sp"
    ),
    al_list(
      "a64-neg-write-below-sp",
      nullptr,
      xav_a64_dump(
        "xfn_a64n12",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n12"),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{31}, int64_t{-8}),
          sexp(al_sym("ret"))
        )
      ),
      "write below stack pointer sp"
    ),
    al_list(
      "a64-neg-x29-clobber-saved-lr",
      nullptr,
      xav_a64_dump(
        "xfn_a64n13",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n13"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{8}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "overwrites saved x29/x30"
    ),
    al_list(
      "a64-neg-x29-below-sp",
      nullptr,
      xav_a64_dump(
        "xfn_a64n14",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n14"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "write below stack pointer sp"
    ),
    al_list(
      "a64-neg-corrupt-x29",
      nullptr,
      xav_a64_dump(
        "xfn_a64n15",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n15"),
          sexp(al_sym("movz"), int64_t{29}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "corrupted frame pointer x29"
    ),
    al_list(
      "a64-neg-corrupt-x30",
      nullptr,
      xav_a64_dump(
        "xfn_a64n16",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n16"),
          sexp(al_sym("movz"), int64_t{30}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "corrupted link register x30"
    ),
    al_list(
      "a64-neg-unbalanced-ret",
      nullptr,
      xav_a64_dump(
        "xfn_a64n17",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n17"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("ret"))
        )
      ),
      "unbalanced x29/x30 frame"
    ),
    al_list(
      "a64-neg-call-unsaved-x30",
      nullptr,
      xav_a64_dump(
        "xfn_a64n18",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n18"),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ret"))
        )
      ),
      "clobbers unsaved link register x30"
    ),
    al_list(
      "a64-neg-unrestored-x19",
      nullptr,
      xav_a64_dump(
        "xfn_a64n19",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n19"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{19}, int64_t{42}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "unrestored callee-saved register"
    ),
  };
}

/// Negative AArch64 MIR fixtures group 3: heap/TC integrity (x26/x27/x28), Tier A/B call policy, and branches/jtbls.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_policy_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-neg-clobber-x28",
      nullptr,
      xav_a64_dump(
        "xfn_a64n20",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n20"),
          sexp(al_sym("movz"), int64_t{28}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden modification of TC register x28"
    ),
    al_list(
      "a64-neg-private-tc-store",
      nullptr,
      xav_a64_dump(
        "xfn_a64n21",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n21"),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{28}, int64_t{504}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden write to private TC slot [x28 + 504]"
    ),
    al_list(
      "a64-neg-clobber-x26",
      nullptr,
      xav_a64_dump(
        "xfn_a64n22",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n22"),
          sexp(al_sym("movz"), int64_t{26}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden modification of heap-limit register x26"
    ),
    al_list(
      "a64-neg-corrupt-x27",
      nullptr,
      xav_a64_dump(
        "xfn_a64n23",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n23"),
          sexp(al_sym("movz"), int64_t{27}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "corrupted heap pointer x27"
    ),
    al_list(
      "a64-neg-unaligned-x27",
      nullptr,
      xav_a64_dump(
        "xfn_a64n24",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n24"),
          sexp(al_sym("add-i"), int64_t{27}, int64_t{27}, int64_t{3}),
          sexp(al_sym("ret"))
        )
      ),
      "unaligned or non-positive heap pointer bump on x27"
    ),
    al_list(
      "a64-neg-unguarded-x27-mov",
      nullptr,
      xav_a64_dump(
        "xfn_a64n25",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n25"),
          sexp(al_sym("add-i"), int64_t{16}, int64_t{27}, int64_t{24}),
          sexp(al_sym("mov-rr"), int64_t{27}, int64_t{16}),
          sexp(al_sym("ret"))
        )
      ),
      "corrupted heap pointer x27"
    ),
    al_list(
      "a64-neg-call-rt-pal",
      nullptr,
      xav_a64_dump(
        "xfn_a64n26",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n26"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("bl"), "rt_pal_mprotect"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "non-user-callable runtime routine: rt_pal_mprotect"
    ),
    al_list(
      "a64-neg-call-rt-gc-run",
      nullptr,
      xav_a64_dump(
        "xfn_a64n27",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n27"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("bl"), "rt_gc_run"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "non-user-callable runtime routine: rt_gc_run"
    ),
    al_list(
      "a64-neg-strict-write-file",
      true,
      xav_a64_dump(
        "xfn_a64n28",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n28"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("bl"), "rt_b_write_file"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden effectful runtime routine under --strict-unpriv: rt_b_write_file"
    ),
    al_list(
      "a64-neg-strict-ffi",
      true,
      xav_a64_dump(
        "xfn_a64n29",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n29"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("bl"), "rt_ffi_read_u8"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden effectful runtime routine under --strict-unpriv: rt_ffi_read_u8"
    ),
    al_list(
      "a64-neg-strict-clo-write",
      true,
      xav_a64_dump(
        "xfn_a64n30",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n30"),
          sexp(al_sym("adr-lbl-add"), int64_t{0}, "rt_clo_write_file", int64_t{4}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden adr-lbl of effectful builtin closure under --strict-unpriv: rt_clo_write_file"
    ),
    al_list(
      "a64-neg-strict-cross-unit",
      true,
      xav_a64_dump(
        "xfn_a64n31",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n31"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("bl"), "xfn_external_unverified"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden cross-unit call/jump under --strict-unpriv: xfn_external_unverified"
    ),
    al_list(
      "a64-neg-undef-local-br",
      nullptr,
      xav_a64_dump(
        "xfn_a64n32",
        sexp(sexp(al_sym("lbl"), "xfn_a64n32"), sexp(al_sym("b"), ".Lmissing_target"))
      ),
      "branch to undefined local label: .Lmissing_target"
    ),
    al_list(
      "a64-neg-jtbl-oob",
      nullptr,
      xav_a64_jtbl_dump(
        "xfn_a64n33",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n33"),
          sexp(al_sym("cmp-i"), int64_t{0}, int64_t{3}),
          sexp(al_sym("bcond"), "cs", "xjtd_n33"),
          sexp(al_sym("adr-lbl"), int64_t{16}, "xjtbl_n33"),
          sexp(al_sym("ldr-rx"), int64_t{16}, int64_t{16}, int64_t{0}, int64_t{1}),
          sexp(al_sym("br"), int64_t{16}),
          sexp(al_sym("lbl"), "xjta_n33"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), "xjtd_n33"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{15}, int64_t{0}),
          sexp(al_sym("ret"))
        ),
        sexp(sexp("xjtbl_n33", "xjta_n33", "xjtd_n33"))
      ),
      "exceeds table span 2"
    ),
    al_list(
      "a64-neg-jtbl-signed-ge",
      nullptr,
      xav_a64_jtbl_dump(
        "xfn_a64n34",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n34"),
          sexp(al_sym("cmp-i"), int64_t{0}, int64_t{2}),
          sexp(al_sym("bcond"), "ge", "xjtd_n34"),
          sexp(al_sym("adr-lbl"), int64_t{16}, "xjtbl_n34"),
          sexp(al_sym("ldr-rx"), int64_t{16}, int64_t{16}, int64_t{0}, int64_t{1}),
          sexp(al_sym("br"), int64_t{16}),
          sexp(al_sym("lbl"), "xjta_n34"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), "xjtd_n34"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{15}, int64_t{0}),
          sexp(al_sym("ret"))
        ),
        sexp(sexp("xjtbl_n34", "xjta_n34", "xjtd_n34"))
      ),
      "not proven in [0, 2)"
    ),
    al_list(
      "a64-neg-jtbl-nometa",
      nullptr,
      xav_a64_dump(
        "xfn_a64n35",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n35"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("adr-lbl"), int64_t{16}, "xjtbl_n35"),
          sexp(al_sym("ldr-rx"), int64_t{16}, int64_t{16}, int64_t{0}, int64_t{1}),
          sexp(al_sym("br"), int64_t{16}),
          sexp(al_sym("lbl"), "xjta_n35"),
          sexp(al_sym("ret"))
        )
      ),
      "missing jump-table metadata for xjtbl_n35"
    ),
    al_list(
      "a64-neg-fp-copy-clobber-lr",
      nullptr,
      xav_a64_dump(
        "xfn_a64n36",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n36"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("add-i"), int64_t{17}, int64_t{29}, int64_t{8}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{17}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "overwrites saved x29/x30"
    ),
    al_list(
      "a64-neg-fp-copy-below-sp",
      nullptr,
      xav_a64_dump(
        "xfn_a64n37",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n37"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("sub-i"), int64_t{17}, int64_t{29}, int64_t{512}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{17}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "write below stack pointer sp"
    ),
    al_list(
      "a64-neg-tc-copy-private-store",
      nullptr,
      xav_a64_dump(
        "xfn_a64n38",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n38"),
          sexp(al_sym("add-i"), int64_t{17}, int64_t{28}, int64_t{504}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{17}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden write to private TC slot [x28 + 504]"
    ),
    al_list(
      "a64-neg-adr-str-rt-global",
      nullptr,
      xav_a64_dump(
        "xfn_a64n39",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64n39"),
          sexp(al_sym("adr-str-x"), int64_t{0}, int64_t{17}, "rt_sa_main_tc"),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden adr-str-x to non-global/counter label: rt_sa_main_tc"
    ),
  };
}

/// Negative AArch64 MIR fixtures group 4: adversarial red-team hardening (C1-C4, H1-H3, M1-M4).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_hardening_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-neg-c1-stp-pre-x28",
      nullptr,
      xav_a64_dump(
        "xfn_a64c1a",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64c1a"),
          sexp(al_sym("stp-pre"), int64_t{0}, int64_t{1}, int64_t{28}, int64_t{8}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden stp-pre writeback on non-sp base x28"
    ),
    al_list(
      "a64-neg-c1-ldp-post-x28",
      nullptr,
      xav_a64_dump(
        "xfn_a64c1b",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64c1b"),
          sexp(al_sym("ldp-post"), int64_t{0}, int64_t{1}, int64_t{28}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden ldp-post writeback on non-sp base x28"
    ),
    al_list(
      "a64-neg-c2-launder-orr-x28",
      nullptr,
      xav_a64_dump(
        "xfn_a64c2a",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64c2a"),
          sexp(al_sym("orr-r"), int64_t{0}, int64_t{31}, int64_t{28}),
          sexp(al_sym("str-x"), int64_t{1}, int64_t{0}, int64_t{504}),
          sexp(al_sym("ret"))
        )
      ),
      "store through unknown-offset frame/TC pointer x0"
    ),
    al_list(
      "a64-neg-c2-launder-add-lsl-x28",
      nullptr,
      xav_a64_dump(
        "xfn_a64c2b",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64c2b"),
          sexp(al_sym("movz"), int64_t{1}, int64_t{0}, int64_t{0}),
          sexp(al_sym("add-r-lsl"), int64_t{0}, int64_t{28}, int64_t{1}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{1}, int64_t{0}, int64_t{504}),
          sexp(al_sym("ret"))
        )
      ),
      "store through unknown-offset frame/TC pointer x0"
    ),
    al_list(
      "a64-neg-c2-launder-csel-x29",
      nullptr,
      xav_a64_dump(
        "xfn_a64c2c",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64c2c"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("csel"), int64_t{0}, int64_t{29}, int64_t{1}, "eq"),
          sexp(al_sym("str-x"), int64_t{2}, int64_t{0}, int64_t{8}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "store through unknown-offset frame/TC pointer x0"
    ),
    al_list(
      "a64-neg-c2-launder-fmov-x28",
      nullptr,
      xav_a64_dump(
        "xfn_a64c2d",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64c2d"),
          sexp(al_sym("fmov-dx"), int64_t{0}, int64_t{28}),
          sexp(al_sym("fmov-xd"), int64_t{1}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{2}, int64_t{1}, int64_t{504}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden move of TC/frame/stack pointer into FP/SIMD"
    ),
    al_list(
      "a64-neg-c2-escape-x28-mem",
      nullptr,
      xav_a64_dump(
        "xfn_a64c2e",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64c2e"),
          sexp(al_sym("str-x"), int64_t{28}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden store escaping TC/frame/stack pointer to memory"
    ),
    al_list(
      "a64-neg-c2-tc-base-reload",
      nullptr,
      xav_a64_dump(
        "xfn_a64c2f",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64c2f"),
          sexp(al_sym("ldr-x"), int64_t{0}, int64_t{28}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{1}, int64_t{0}, int64_t{504}),
          sexp(al_sym("ret"))
        )
      ),
      "store through unknown-offset frame/TC pointer x0"
    ),
    al_list(
      "a64-neg-c3-unframed-sp-alias",
      nullptr,
      xav_a64_dump(
        "xfn_a64c3",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64c3"),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{31}),
          sexp(al_sym("stur-x"), int64_t{1}, int64_t{0}, int64_t{-16}),
          sexp(al_sym("ret"))
        )
      ),
      "write below stack pointer sp"
    ),
    al_list(
      "a64-neg-c4-onesided-ptr-merge",
      nullptr,
      xav_a64_dump(
        "xfn_a64c4",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64c4"),
          sexp(al_sym("cbz"), int64_t{1}, ".Lc4_b"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("b"), ".Lc4_m"),
          sexp(al_sym("lbl"), ".Lc4_b"),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{28}),
          sexp(al_sym("lbl"), ".Lc4_m"),
          sexp(al_sym("str-x"), int64_t{2}, int64_t{0}, int64_t{504}),
          sexp(al_sym("ret"))
        )
      ),
      "store through unknown-offset frame/TC pointer x0"
    ),
    al_list(
      "a64-neg-h1-sp-clobber-saved-fp",
      nullptr,
      xav_a64_dump(
        "xfn_a64h1a",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64h1a"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "overwrites saved x29/x30 or caller frame"
    ),
    al_list(
      "a64-neg-h1-sp-clobber-cs-save",
      nullptr,
      xav_a64_dump(
        "xfn_a64h1b",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64h1b"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("stur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("movz"), int64_t{19}, int64_t{99}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{0}),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "unrestored callee-saved register"
    ),
    al_list(
      "a64-neg-h2-unk-x2-store",
      nullptr,
      xav_a64_dump(
        "xfn_a64h2",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64h2"),
          sexp(al_sym("orr-r"), int64_t{2}, int64_t{31}, int64_t{28}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "store through unknown-offset frame/TC pointer x2"
    ),
    al_list(
      "a64-neg-h3-flag-sp-escape",
      nullptr,
      xav_a64_dump(
        "xfn_a64h3a",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64h3a"),
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{28}, int64_t{208}),
          sexp(al_sym("cbz"), int64_t{9}, ".Lh3a"),
          sexp(al_sym("ldr-x"), int64_t{29}, int64_t{9}, int64_t{8}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{16}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Lh3a"),
          sexp(al_sym("ret"))
        )
      ),
      "corrupted frame pointer x29"
    ),
    al_list(
      "a64-neg-h3-fake-unwind-tail",
      nullptr,
      xav_a64_dump(
        "xfn_a64h3b",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64h3b"),
          sexp(al_sym("ldr-x"), int64_t{29}, int64_t{9}, int64_t{8}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{9}, int64_t{16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{16}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{9}, int64_t{24}),
          sexp(al_sym("br"), int64_t{16})
        )
      ),
      "catch unwind tail without verified non-null catch-top in x9"
    ),
    al_list(
      "a64-neg-m1-unchecked-x27-bump",
      nullptr,
      xav_a64_dump(
        "xfn_a64m1",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64m1"),
          sexp(al_sym("add-i"), int64_t{27}, int64_t{27}, int64_t{16}),
          sexp(al_sym("ret"))
        )
      ),
      "unchecked heap pointer bump on x27 without x26 limit proof"
    ),
    al_list(
      "a64-neg-m3-paciasp",
      nullptr,
      xav_a64_dump(
        "xfn_a64m3a",
        sexp(sexp(al_sym("lbl"), "xfn_a64m3a"), sexp(al_sym("paciasp")), sexp(al_sym("ret")))
      ),
      "forbidden privileged/system instruction: paciasp"
    ),
    al_list(
      "a64-neg-m3-autiasp",
      nullptr,
      xav_a64_dump(
        "xfn_a64m3b",
        sexp(sexp(al_sym("lbl"), "xfn_a64m3b"), sexp(al_sym("autiasp")), sexp(al_sym("ret")))
      ),
      "forbidden privileged/system instruction: autiasp"
    ),
    al_list(
      "a64-neg-m3-bti",
      nullptr,
      xav_a64_dump(
        "xfn_a64m3c",
        sexp(sexp(al_sym("lbl"), "xfn_a64m3c"), sexp(al_sym("bti")), sexp(al_sym("ret")))
      ),
      "forbidden privileged/system instruction: bti"
    ),
    al_list(
      "a64-neg-m3-retaa",
      nullptr,
      xav_a64_dump(
        "xfn_a64m3d",
        sexp(sexp(al_sym("lbl"), "xfn_a64m3d"), sexp(al_sym("retaa")))
      ),
      "forbidden privileged/system instruction: retaa"
    ),
    al_list(
      "a64-neg-m3-braa",
      nullptr,
      xav_a64_dump(
        "xfn_a64m3e",
        sexp(sexp(al_sym("lbl"), "xfn_a64m3e"), sexp(al_sym("braa"), int64_t{0}, int64_t{1}))
      ),
      "forbidden privileged/system instruction: braa"
    ),
    al_list(
      "a64-neg-m3-dc-zva",
      nullptr,
      xav_a64_dump(
        "xfn_a64m3f",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64m3f"),
          sexp(al_sym("dc-zva"), int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden privileged/system instruction: dc-zva"
    ),
    al_list(
      "a64-neg-m3-dc-civac",
      true,
      xav_a64_dump(
        "xfn_a64m3g",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64m3g"),
          sexp(al_sym("dc-civac"), int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden privileged/system instruction under --strict-unpriv: dc-civac"
    ),
    al_list(
      "a64-neg-m3-mrs-cntvct",
      nullptr,
      xav_a64_dump(
        "xfn_a64m3h",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64m3h"),
          sexp(al_sym("mrs-cntvct"), int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden privileged/system instruction: mrs-cntvct"
    ),
    al_list(
      "a64-neg-m3-sys",
      nullptr,
      xav_a64_dump(
        "xfn_a64m3i",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64m3i"),
          sexp(al_sym("sys"), int64_t{0}, int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden privileged/system instruction: sys"
    ),
    al_list(
      "a64-neg-m4-and-bm-sp",
      nullptr,
      xav_a64_dump(
        "xfn_a64m4",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64m4"),
          sexp(al_sym("and-bm"), int64_t{31}, int64_t{0}, int64_t{0}, int64_t{3}),
          sexp(al_sym("ret"))
        )
      ),
      "invalid logical bitmask operand (rd=31 writes sp)"
    ),
    al_list(
      "a64-neg-tc-wide-stp-spill",
      nullptr,
      xav_a64_dump(
        "xfn_a64tw",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64tw"),
          sexp(al_sym("stp-q-off"), int64_t{0}, int64_t{1}, int64_t{28}, int64_t{16}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden write to private TC slot [x28 + 256]"
    ),
    al_list(
      "a64-neg-clo-self-clobber-and",
      nullptr,
      xav_a64_dump(
        "xfn_a64csc",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64csc"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("and-bm"), int64_t{0}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{0}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lbad"),
          sexp(al_sym("ldur-x"), int64_t{16}, int64_t{0}, int64_t{4}),
          sexp(al_sym("blr"), int64_t{16}),
          sexp(al_sym("lbl"), ".Lbad"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "unvalidated indirect call blr x16"
    ),
  };
}

/// Negative AArch64 MIR fixtures group 5: Round-2 adversarial fixes (A-1..A-3, B-H1, B-H2).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_round2_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-neg-a1-crec-merge-launder",
      nullptr,
      xav_a64_dump(
        "xfn_a64a1",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64a1"),
          sexp(al_sym("cbz"), int64_t{1}, ".La1_b"),
          sexp(al_sym("movz"), int64_t{17}, int64_t{8704}, int64_t{0}),
          sexp(al_sym("add-r"), int64_t{2}, int64_t{28}, int64_t{17}),
          sexp(al_sym("b"), ".La1_m"),
          sexp(al_sym("lbl"), ".La1_b"),
          sexp(al_sym("movz"), int64_t{2}, int64_t{0}, int64_t{0}),
          sexp(al_sym("lbl"), ".La1_m"),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "unverified catch record field store at [x28 + 8704]"
    ),
    al_list(
      "a64-neg-a2-adr-str-escape-x28",
      nullptr,
      xav_a64_dump(
        "xfn_a64a2",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64a2"),
          sexp(al_sym("adr-str-x"), int64_t{28}, int64_t{17}, "xglb_leak"),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden adr-str-x escaping TC/frame/stack pointer"
    ),
    al_list(
      "a64-neg-a3-casal-clobber-x28",
      nullptr,
      xav_a64_dump(
        "xfn_a64a3a",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64a3a"),
          sexp(al_sym("casal-x"), int64_t{28}, int64_t{0}, int64_t{1}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden modification of TC register x28"
    ),
    al_list(
      "a64-neg-a3-casal-clobber-x19",
      nullptr,
      xav_a64_dump(
        "xfn_a64a3c",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64a3c"),
          sexp(al_sym("casal-x"), int64_t{19}, int64_t{0}, int64_t{1}),
          sexp(al_sym("ret"))
        )
      ),
      "unrestored callee-saved register"
    ),
    al_list(
      "a64-neg-a3-casal-escape-x28",
      nullptr,
      xav_a64_dump(
        "xfn_a64a3b",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64a3b"),
          sexp(al_sym("casal-x"), int64_t{0}, int64_t{28}, int64_t{1}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden store escaping TC/frame/stack pointer to memory"
    ),
    al_list(
      "a64-neg-bh1-stale-hp-pre",
      nullptr,
      xav_a64_dump(
        "xfn_a64bh1",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64bh1"),
          sexp(al_sym("add-i"), int64_t{16}, int64_t{27}, int64_t{2048}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{26}),
          sexp(al_sym("bcond"), "hi", ".Lbh1_s"),
          sexp(al_sym("add-i"), int64_t{27}, int64_t{27}, int64_t{2048}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{26}),
          sexp(al_sym("bcond"), "hi", ".Lbh1_s"),
          sexp(al_sym("add-i"), int64_t{27}, int64_t{27}, int64_t{2048}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Lbh1_s"),
          sexp(al_sym("ret"))
        )
      ),
      "unchecked heap pointer bump on x27 without x26 limit proof"
    ),
    al_list(
      "a64-neg-bh2-clobber-saved-x9",
      nullptr,
      xav_a64_dump(
        "xfn_a64bh2",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64bh2"),
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{28}, int64_t{208}),
          sexp(al_sym("cbz"), int64_t{9}, ".Lbh2_z"),
          sexp(al_sym("stp-pre"), int64_t{9}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{0}),
          sexp(al_sym("ldp-post"), int64_t{9}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ldr-x"), int64_t{29}, int64_t{9}, int64_t{8}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{9}, int64_t{16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{16}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{9}, int64_t{24}),
          sexp(al_sym("br"), int64_t{16}),
          sexp(al_sym("lbl"), ".Lbh2_z"),
          sexp(al_sym("ret"))
        )
      ),
      "ldp-post reloads x29/x30 from an unverified stack slot"
    ),
  };
}

/// Negative AArch64 MIR fixtures group 6 (B4 red-team, part 1): the B4-1 ldp-post x29/x30 reload and B4-3 catch
/// record head fixes, then LSE/exclusive/indexed stores, TC span edges, sp arithmetic and frame pairing shapes.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_b4_cases_a() {
  return std::vector<AlVal>{
    al_list(
      "a64-neg-b4-ldp-post-x30",
      nullptr,
      xav_a64_dump(
        "xfn_b4n1",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n1"),
          sexp(al_sym("stp-pre"), int64_t{0}, int64_t{1}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("ldp-post"), int64_t{1}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "ldp-post reloads x29/x30 from an unverified stack slot"
    ),
    al_list(
      "a64-neg-b4-ldp-post-x29",
      nullptr,
      xav_a64_dump(
        "xfn_b4n2",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n2"),
          sexp(al_sym("stp-pre"), int64_t{0}, int64_t{1}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{2}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "ldp-post reloads x29/x30 from an unverified stack slot"
    ),
    al_list(
      "a64-neg-b4-ldp-post-9-30-unverified",
      nullptr,
      xav_a64_dump(
        "xfn_b4n3",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n3"),
          sexp(al_sym("stp-pre"), int64_t{9}, int64_t{0}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("ldp-post"), int64_t{9}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "ldp-post reloads x29/x30 from an unverified stack slot"
    ),
    al_list(
      "a64-neg-b4-fps-unframed-clobber-lr",
      true,
      xav_a64_dump(
        "xfn_b4r1",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4r1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{8}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "store overwrites saved x29/x30 or caller frame"
    ),
    al_list(
      "a64-neg-b4-forge-initial-frame-handler",
      true,
      xav_a64_dump(
        "xfn_b4r2",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4r2"),
          sexp(al_sym("add-i12"), int64_t{1}, int64_t{28}, int64_t{2}),
          sexp(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{512}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{1}, int64_t{24}),
          sexp(al_sym("str-x"), int64_t{1}, int64_t{28}, int64_t{208}),
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{28}, int64_t{208}),
          sexp(al_sym("cbz"), int64_t{9}, ".Lb4r2"),
          sexp(al_sym("ldr-x"), int64_t{29}, int64_t{9}, int64_t{8}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{9}, int64_t{16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{16}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{9}, int64_t{24}),
          sexp(al_sym("br"), int64_t{16}),
          sexp(al_sym("lbl"), ".Lb4r2"),
          sexp(al_sym("ret"))
        )
      ),
      "unverified catch record field store at [x28 + 8728]"
    ),
    al_list(
      "a64-neg-b4-catch-top-integer",
      true,
      xav_a64_dump(
        "xfn_b4r3",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4r3"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4660}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{28}, int64_t{208}),
          sexp(al_sym("ret"))
        )
      ),
      "catch top [x28 + 208] set to an unverified catch record"
    ),
    al_list(
      "a64-neg-b4-catch-top-str-w-212",
      true,
      xav_a64_dump(
        "xfn_b4r6",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4r6"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4660}, int64_t{0}),
          sexp(al_sym("str-w"), int64_t{0}, int64_t{28}, int64_t{212}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden write to private TC slot [x28 + 212]"
    ),
    al_list(
      "a64-neg-b4-catch-top-str-b-209",
      true,
      xav_a64_dump(
        "xfn_b4r7",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4r7"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{52}, int64_t{0}),
          sexp(al_sym("str-b"), int64_t{0}, int64_t{28}, int64_t{209}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden write to private TC slot [x28 + 209]"
    ),
    al_list(
      "a64-neg-b4-catch-top-stur-204",
      true,
      xav_a64_dump(
        "xfn_b4r8",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4r8"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{52}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{28}, int64_t{204}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden write to private TC slot [x28 + 204]"
    ),
    al_list(
      "a64-neg-b4-crec-handler-integer",
      true,
      xav_a64_dump(
        "xfn_b4r4",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4r4"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{28}, int64_t{208}),
          sexp(al_sym("add-i"), int64_t{10}, int64_t{9}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{12}, int64_t{63392}, int64_t{0}),
          sexp(al_sym("add-r"), int64_t{11}, int64_t{28}, int64_t{12}),
          sexp(al_sym("cmp-r"), int64_t{10}, int64_t{11}),
          sexp(al_sym("bcond"), "cs", ".Lb4r4"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4660}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{9}, int64_t{10}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{29}, int64_t{10}, int64_t{8}),
          sexp(al_sym("mov-rr"), int64_t{12}, int64_t{31}),
          sexp(al_sym("str-x"), int64_t{12}, int64_t{10}, int64_t{16}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{10}, int64_t{24}),
          sexp(al_sym("str-x"), int64_t{10}, int64_t{28}, int64_t{208}),
          sexp(al_sym("lbl"), ".Lb4r4"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "catch record field store outside the verified catch-enter sequence"
    ),
    al_list(
      "a64-neg-b4-stp-head-wrong-field",
      true,
      xav_a64_dump(
        "xfn_b4r5",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4r5"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("ldr-x"), int64_t{1}, int64_t{28}, int64_t{208}),
          sexp(al_sym("add-i12"), int64_t{2}, int64_t{28}, int64_t{2}),
          sexp(al_sym("add-i"), int64_t{2}, int64_t{2}, int64_t{528}),
          sexp(al_sym("stp-off"), int64_t{1}, int64_t{29}, int64_t{2}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "unverified catch record field store at [x28 + 8720]"
    ),
    al_list(
      "a64-neg-b4-crec-stp-head-plain",
      true,
      xav_a64_dump(
        "xfn_b4n4",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n4"),
          sexp(al_sym("ldr-x"), int64_t{1}, int64_t{28}, int64_t{208}),
          sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{12}, int64_t{63392}, int64_t{0}),
          sexp(al_sym("add-r"), int64_t{11}, int64_t{28}, int64_t{12}),
          sexp(al_sym("cmp-r"), int64_t{2}, int64_t{11}),
          sexp(al_sym("bcond"), "cs", ".Lf"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{5}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{0}, int64_t{29}, int64_t{2}, int64_t{0}),
          sexp(al_sym("lbl"), ".Lf"),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden store escaping TC/frame/stack pointer to memory"
    ),
    al_list(
      "a64-neg-b4-crec-stp-head-not-fp",
      true,
      xav_a64_dump(
        "xfn_b4n5",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n5"),
          sexp(al_sym("ldr-x"), int64_t{1}, int64_t{28}, int64_t{208}),
          sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{12}, int64_t{63392}, int64_t{0}),
          sexp(al_sym("add-r"), int64_t{11}, int64_t{28}, int64_t{12}),
          sexp(al_sym("cmp-r"), int64_t{2}, int64_t{11}),
          sexp(al_sym("bcond"), "cs", ".Lf"),
          sexp(al_sym("stp-off"), int64_t{1}, int64_t{29}, int64_t{2}, int64_t{1}),
          sexp(al_sym("lbl"), ".Lf"),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden store escaping TC/frame/stack pointer to memory"
    ),
    al_list(
      "a64-neg-b4-stlxr-x28",
      nullptr,
      xav_a64_dump(
        "xfn_b4n6",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n6"),
          sexp(al_sym("stlxr-x"), int64_t{1}, int64_t{0}, int64_t{28}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden indexed/atomic store through frame/stack/TC base x28"
    ),
    al_list(
      "a64-neg-b4-ldaddal-sp",
      nullptr,
      xav_a64_dump(
        "xfn_b4n7",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n7"),
          sexp(al_sym("ldaddal-x"), int64_t{0}, int64_t{1}, int64_t{31}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden indexed/atomic store through frame/stack/TC base x31"
    ),
    al_list(
      "a64-neg-b4-swpal-x29",
      nullptr,
      xav_a64_dump(
        "xfn_b4n8",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n8"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("swpal-x"), int64_t{0}, int64_t{1}, int64_t{29}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden indexed/atomic store through frame/stack/TC base x29"
    ),
    al_list(
      "a64-neg-b4-str-rx-sp",
      nullptr,
      xav_a64_dump(
        "xfn_b4n9",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n9"),
          sexp(al_sym("str-rx"), int64_t{0}, int64_t{31}, int64_t{1}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden indexed/atomic store through frame/stack/TC base x31"
    ),
    al_list(
      "a64-neg-b4-stur-neg-tc",
      nullptr,
      xav_a64_dump(
        "xfn_b4n10",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n10"),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{28}, int64_t{-8}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden write to private TC slot [x28 + -8]"
    ),
    al_list(
      "a64-neg-b4-tc-pair-span",
      nullptr,
      xav_a64_dump(
        "xfn_b4n11",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n11"),
          sexp(al_sym("stp-off"), int64_t{0}, int64_t{1}, int64_t{28}, int64_t{32}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden write to private TC slot [x28 + 256]"
    ),
    al_list(
      "a64-neg-b4-sp-add-ext-dyn",
      nullptr,
      xav_a64_dump(
        "xfn_b4n12",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n12"),
          sexp(al_sym("add-ext"), int64_t{31}, int64_t{31}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "unknown dynamic sp adjustment"
    ),
    al_list(
      "a64-neg-b4-sp-mov-rr",
      nullptr,
      xav_a64_dump(
        "xfn_b4n13",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n13"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "untracked modification of sp"
    ),
    al_list(
      "a64-neg-b4-sp-from-gpr",
      nullptr,
      xav_a64_dump(
        "xfn_b4n14",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n14"),
          sexp(al_sym("add-i"), int64_t{31}, int64_t{0}, int64_t{16}),
          sexp(al_sym("ret"))
        )
      ),
      "sp set from non-sp base register"
    ),
    al_list(
      "a64-neg-b4-sp-unaligned-sub12",
      nullptr,
      xav_a64_dump(
        "xfn_b4n15",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n15"),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{24}),
          sexp(al_sym("ret"))
        )
      ),
      "unaligned stack pointer sp (-24)"
    ),
    al_list(
      "a64-neg-b4-sp-raise-unframed",
      nullptr,
      xav_a64_dump(
        "xfn_b4n16",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n16"),
          sexp(al_sym("add-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("ret"))
        )
      ),
      "stack pointer sp raised above frame base"
    ),
    al_list(
      "a64-neg-b4-stp-pre-positive",
      nullptr,
      xav_a64_dump(
        "xfn_b4n17",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n17"),
          sexp(al_sym("stp-pre"), int64_t{0}, int64_t{1}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "unbalanced or out-of-frame stp-pre on sp"
    ),
    al_list(
      "a64-neg-b4-ldp-post-above-entry",
      nullptr,
      xav_a64_dump(
        "xfn_b4n18",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n18"),
          sexp(al_sym("ldp-post"), int64_t{0}, int64_t{1}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "unbalanced ldp-post on sp"
    ),
    al_list(
      "a64-neg-b4-x30-adr",
      nullptr,
      xav_a64_dump(
        "xfn_b4n19",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n19"),
          sexp(al_sym("adr-lbl"), int64_t{30}, ".Lx"),
          sexp(al_sym("lbl"), ".Lx"),
          sexp(al_sym("ret"))
        )
      ),
      "corrupted link register x30"
    ),
    al_list(
      "a64-neg-b4-x29-ldp-off",
      nullptr,
      xav_a64_dump(
        "xfn_b4n20",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n20"),
          sexp(al_sym("stp-pre"), int64_t{0}, int64_t{1}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("ldp-off"), int64_t{29}, int64_t{0}, int64_t{31}, int64_t{0}),
          sexp(al_sym("ldp-post"), int64_t{2}, int64_t{3}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "corrupted frame pointer x29"
    ),
    al_list(
      "a64-neg-b4-x25-ldp-post",
      nullptr,
      xav_a64_dump(
        "xfn_b4n21",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n21"),
          sexp(al_sym("stp-pre"), int64_t{0}, int64_t{1}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("ldp-post"), int64_t{25}, int64_t{0}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "unrestored callee-saved register"
    ),
    al_list(
      "a64-neg-b4-cs-wrong-slot",
      nullptr,
      xav_a64_dump(
        "xfn_b4n22",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n22"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("stur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-8}),
          sexp(al_sym("movz"), int64_t{19}, int64_t{1}, int64_t{0}),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-8}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "unrestored callee-saved register"
    ),
    al_list(
      "a64-neg-b4-blr-frameless",
      nullptr,
      xav_a64_dump(
        "xfn_b4n23",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n23"),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
          sexp(al_sym("ldur-x"), int64_t{16}, int64_t{0}, int64_t{4}),
          sexp(al_sym("blr"), int64_t{16}),
          sexp(al_sym("lbl"), ".Lx"),
          sexp(al_sym("ret"))
        )
      ),
      "call clobbers unsaved link register x30"
    ),
    al_list(
      "a64-neg-b4-x18-ldp-off",
      nullptr,
      xav_a64_dump(
        "xfn_b4n24",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n24"),
          sexp(al_sym("stp-pre"), int64_t{0}, int64_t{1}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("ldp-off"), int64_t{18}, int64_t{0}, int64_t{31}, int64_t{0}),
          sexp(al_sym("ldp-post"), int64_t{2}, int64_t{3}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden write to platform register x18"
    ),
  };
}

/// Negative AArch64 MIR fixtures group 7 (B4 red-team, part 2): reserved registers, provenance laundering into FP and
/// global stores, call/branch policy, operand shapes, and the B4-2 and-bm0 jump-table bound fix with table edges.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_b4_cases_b() {
  return std::vector<AlVal>{
    al_list(
      "a64-neg-b4-x28-ldaddal-rt",
      nullptr,
      xav_a64_dump(
        "xfn_b4n25",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n25"),
          sexp(al_sym("ldaddal-x"), int64_t{0}, int64_t{28}, int64_t{1}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden modification of TC register x28"
    ),
    al_list(
      "a64-neg-b4-x26-csel",
      nullptr,
      xav_a64_dump(
        "xfn_b4n26",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n26"),
          sexp(al_sym("csel"), int64_t{26}, int64_t{0}, int64_t{1}, "eq"),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden modification of heap-limit register x26"
    ),
    al_list(
      "a64-neg-b4-x27-bump-12",
      nullptr,
      xav_a64_dump(
        "xfn_b4n27",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n27"),
          sexp(al_sym("movz"), int64_t{1}, int64_t{12}, int64_t{0}),
          sexp(al_sym("add-r"), int64_t{27}, int64_t{27}, int64_t{1}),
          sexp(al_sym("ret"))
        )
      ),
      "unchecked heap pointer bump on x27 without x26 limit proof"
    ),
    al_list(
      "a64-neg-b4-x27-ld-wrong-tc",
      nullptr,
      xav_a64_dump(
        "xfn_b4n28",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n28"),
          sexp(al_sym("ldr-x"), int64_t{27}, int64_t{28}, int64_t{8}),
          sexp(al_sym("ret"))
        )
      ),
      "corrupted heap pointer x27"
    ),
    al_list(
      "a64-neg-b4-adr-str-code",
      nullptr,
      xav_a64_dump(
        "xfn_b4n29",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n29"),
          sexp(al_sym("adr-str-x"), int64_t{0}, int64_t{17}, "xfn_b4n29"),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden adr-str-x to non-global/counter label: xfn_b4n"
    ),
    al_list(
      "a64-neg-b4-tc-add-r-unk",
      nullptr,
      xav_a64_dump(
        "xfn_b4n30",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n30"),
          sexp(al_sym("add-r"), int64_t{0}, int64_t{28}, int64_t{1}),
          sexp(al_sym("str-x"), int64_t{2}, int64_t{0}, int64_t{504}),
          sexp(al_sym("ret"))
        )
      ),
      "store through unknown-offset frame/TC pointer x0"
    ),
    al_list(
      "a64-neg-b4-fmov-sx-x28",
      nullptr,
      xav_a64_dump(
        "xfn_b4n31",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n31"),
          sexp(al_sym("fmov-sx"), int64_t{0}, int64_t{28}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden move of TC/frame/stack pointer into FP/SIMD register"
    ),
    al_list(
      "a64-neg-b4-scvtf-x29",
      nullptr,
      xav_a64_dump(
        "xfn_b4n32",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n32"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("scvtf-dx"), int64_t{0}, int64_t{29}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden move of TC/frame/stack pointer into FP/SIMD register"
    ),
    al_list(
      "a64-neg-b4-vdup-x28",
      nullptr,
      xav_a64_dump(
        "xfn_b4n33",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n33"),
          sexp(al_sym("v-dup-gpr"), al_sym("d2"), int64_t{0}, int64_t{28}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden move of TC/frame/stack pointer into FP/SIMD register"
    ),
    al_list(
      "a64-neg-b4-bl-data",
      nullptr,
      xav_a64_dump(
        "xfn_b4n34",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n34"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("bl"), "xstr_1"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden transfer to data/closure label: xstr_1"
    ),
    al_list(
      "a64-neg-b4-b-rt-gc",
      nullptr,
      xav_a64_dump(
        "xfn_b4n35",
        sexp(sexp(al_sym("lbl"), "xfn_b4n35"), sexp(al_sym("b"), "rt_gc_run"))
      ),
      "non-user-callable runtime routine: rt_gc_run"
    ),
    al_list(
      "a64-neg-b4-tail-framed",
      nullptr,
      xav_a64_dump(
        "xfn_b4n36",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n36"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("b"), "xfn:other")
        )
      ),
      "tail branch to xfn:other with unbalanced x29/x30 frame still active"
    ),
    al_list(
      "a64-neg-b4-nested-frame",
      nullptr,
      xav_a64_dump(
        "xfn_b4n37",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n37"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("ret"))
        )
      ),
      "nested stp-pre x29/x30 while frame is active"
    ),
    al_list(
      "a64-neg-b4-cond-fall-off",
      nullptr,
      xav_a64_dump(
        "xfn_b4n38",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n38"),
          sexp(al_sym("cbz"), int64_t{0}, ".Lx"),
          sexp(al_sym("lbl"), ".Lx"),
          sexp(al_sym("cbz"), int64_t{1}, ".Lx")
        )
      ),
      "conditional branch falls off end of function"
    ),
    al_list(
      "a64-neg-b4-unknown-op",
      nullptr,
      xav_a64_dump(
        "xfn_b4n39",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n39"),
          sexp(al_sym("frobnicate"), int64_t{1}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "unknown or disallowed AArch64 opcode: frobnicate"
    ),
    al_list(
      "a64-neg-b4-ldp-post-same-reg",
      nullptr,
      xav_a64_dump(
        "xfn_b4n40",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n40"),
          sexp(al_sym("stp-pre"), int64_t{0}, int64_t{1}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("ldp-post"), int64_t{0}, int64_t{0}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "invalid ldp-post operand"
    ),
    al_list(
      "a64-neg-b4-stlxr-status-alias",
      nullptr,
      xav_a64_dump(
        "xfn_b4n41",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n41"),
          sexp(al_sym("stlxr-x"), int64_t{1}, int64_t{1}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "invalid stlxr operand"
    ),
    al_list(
      "a64-neg-b4-orr-bm0-sp",
      nullptr,
      xav_a64_dump(
        "xfn_b4n42",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n42"),
          sexp(al_sym("orr-bm0"), int64_t{31}, int64_t{0}, int64_t{0}, int64_t{3}),
          sexp(al_sym("ret"))
        )
      ),
      "invalid logical bitmask operand (rd=31 writes sp)"
    ),
    al_list(
      "a64-neg-b4-cbz-xzr",
      nullptr,
      xav_a64_dump(
        "xfn_b4n43",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n43"),
          sexp(al_sym("cbz"), int64_t{31}, ".Lx"),
          sexp(al_sym("lbl"), ".Lx"),
          sexp(al_sym("ret"))
        )
      ),
      "invalid cbz/cbnz operand"
    ),
    al_list(
      "a64-neg-b4-no-entry-label",
      nullptr,
      xav_a64_dump("xfn_b4n44", sexp(sexp(al_sym("lbl"), "xfn_other"), sexp(al_sym("ret")))),
      "AArch64 function must start with (lbl"
    ),
    al_list(
      "a64-neg-b4-add-ext-sp-unaligned",
      nullptr,
      xav_a64_dump(
        "xfn_b4n45",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n45"),
          sexp(al_sym("movz"), int64_t{1}, int64_t{24}, int64_t{0}),
          sexp(al_sym("sub-ext"), int64_t{31}, int64_t{31}, int64_t{1}),
          sexp(al_sym("ret"))
        )
      ),
      "unaligned or out-of-range sp ext adjustment"
    ),
    al_list(
      "a64-neg-b4-stp-pre-out-of-frame",
      nullptr,
      xav_a64_dump(
        "xfn_b4n46",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n46"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("stp-pre"), int64_t{0}, int64_t{1}, int64_t{31}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "unbalanced or out-of-frame stp-pre on sp"
    ),
    al_list(
      "a64-neg-b4-tc-ffi-slot-strict",
      true,
      xav_a64_dump(
        "xfn_b4n47",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n47"),
          sexp(al_sym("add-i12"), int64_t{17}, int64_t{28}, int64_t{17}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{17}, int64_t{384}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden write to private TC slot [x28 + 70016]"
    ),
    al_list(
      "a64-neg-b4-x27-ld-ffi-strict",
      true,
      xav_a64_dump(
        "xfn_b4n48",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4n48"),
          sexp(al_sym("add-i12"), int64_t{17}, int64_t{28}, int64_t{17}),
          sexp(al_sym("ldr-x"), int64_t{27}, int64_t{17}, int64_t{384}),
          sexp(al_sym("ret"))
        )
      ),
      "corrupted heap pointer x27"
    ),
    al_list(
      "a64-neg-b4-jtbl-and-bm0",
      nullptr,
      xav_a64_jtbl_dump(
        "xfn_b4j1",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4j1"),
          sexp(al_sym("and-bm0"), int64_t{1}, int64_t{0}, int64_t{0}, int64_t{1}),
          sexp(al_sym("adr-lbl"), int64_t{16}, "xjtbl_b4j1"),
          sexp(al_sym("ldr-rx"), int64_t{16}, int64_t{16}, int64_t{1}, int64_t{1}),
          sexp(al_sym("br"), int64_t{16}),
          sexp(al_sym("lbl"), "xjta_b4j1"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), "xjtd_b4j1"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{15}, int64_t{0}),
          sexp(al_sym("ret"))
        ),
        sexp(sexp("xjtbl_b4j1", "xjta_b4j1", "xjtd_b4j1", "xjtd_b4j1", "xjtd_b4j1"))
      ),
      "index x1 not proven in [0, 4)"
    ),
    al_list(
      "a64-neg-b4-jtbl-hi-span",
      nullptr,
      xav_a64_jtbl_dump(
        "xfn_b4j2",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4j2"),
          sexp(al_sym("cmp-i"), int64_t{0}, int64_t{3}),
          sexp(al_sym("bcond"), "hi", "xjtd_b4j2"),
          sexp(al_sym("adr-lbl"), int64_t{16}, "xjtbl_b4j2"),
          sexp(al_sym("ldr-rx"), int64_t{16}, int64_t{16}, int64_t{0}, int64_t{1}),
          sexp(al_sym("br"), int64_t{16}),
          sexp(al_sym("lbl"), "xjta_b4j2"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), "xjtd_b4j2"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{15}, int64_t{0}),
          sexp(al_sym("ret"))
        ),
        sexp(sexp("xjtbl_b4j2", "xjta_b4j2", "xjtd_b4j2", "xjtd_b4j2"))
      ),
      "bound 4 exceeds table span 3"
    ),
    al_list(
      "a64-neg-b4-jtbl-idx-is-base",
      nullptr,
      xav_a64_jtbl_dump(
        "xfn_b4j3",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4j3"),
          sexp(al_sym("and-bm"), int64_t{16}, int64_t{0}, int64_t{0}, int64_t{1}),
          sexp(al_sym("adr-lbl"), int64_t{16}, "xjtbl_b4j3"),
          sexp(al_sym("ldr-rx"), int64_t{16}, int64_t{16}, int64_t{16}, int64_t{1}),
          sexp(al_sym("br"), int64_t{16}),
          sexp(al_sym("lbl"), "xjta_b4j3"),
          sexp(al_sym("ret"))
        ),
        sexp(sexp("xjtbl_b4j3", "xjta_b4j3", "xjta_b4j3", "xjta_b4j3", "xjta_b4j3"))
      ),
      "unvalidated indirect branch br x16"
    ),
    al_list(
      "a64-neg-b4-jtbl-unscaled",
      nullptr,
      xav_a64_jtbl_dump(
        "xfn_b4j4",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4j4"),
          sexp(al_sym("and-bm"), int64_t{1}, int64_t{0}, int64_t{0}, int64_t{1}),
          sexp(al_sym("adr-lbl"), int64_t{16}, "xjtbl_b4j4"),
          sexp(al_sym("ldr-rx"), int64_t{16}, int64_t{16}, int64_t{1}, int64_t{0}),
          sexp(al_sym("br"), int64_t{16}),
          sexp(al_sym("lbl"), "xjta_b4j4"),
          sexp(al_sym("ret"))
        ),
        sexp(sexp("xjtbl_b4j4", "xjta_b4j4", "xjta_b4j4", "xjta_b4j4", "xjta_b4j4"))
      ),
      "unvalidated indirect branch br x16"
    ),
    al_list(
      "a64-neg-b4-jtbl-nonlocal-slot",
      nullptr,
      xav_a64_jtbl_dump(
        "xfn_b4j5",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4j5"),
          sexp(al_sym("and-bm"), int64_t{1}, int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("adr-lbl"), int64_t{16}, "xjtbl_b4j5"),
          sexp(al_sym("ldr-rx"), int64_t{16}, int64_t{16}, int64_t{1}, int64_t{1}),
          sexp(al_sym("br"), int64_t{16}),
          sexp(al_sym("lbl"), "xjta_b4j5"),
          sexp(al_sym("ret"))
        ),
        sexp(sexp("xjtbl_b4j5", "xjta_b4j5", "xfn_other"))
      ),
      "target xfn_other is not a local label"
    ),
    al_list(
      "a64-neg-b4-jtbl-cbz-other-reg",
      nullptr,
      xav_a64_jtbl_dump(
        "xfn_b4j6",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4j6"),
          sexp(al_sym("cbz"), int64_t{1}, ".Lb4j6"),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Lb4j6"),
          sexp(al_sym("adr-lbl"), int64_t{16}, "xjtbl_b4j6"),
          sexp(al_sym("ldr-rx"), int64_t{16}, int64_t{16}, int64_t{0}, int64_t{1}),
          sexp(al_sym("br"), int64_t{16}),
          sexp(al_sym("lbl"), "xjta_b4j6"),
          sexp(al_sym("ret"))
        ),
        sexp(sexp("xjtbl_b4j6", "xjta_b4j6"))
      ),
      "index x0 not proven in [0, 1)"
    ),
  };
}

/// B4 positive fixtures: the real h.catch.enter record head written as one {previous top, x29} pair (rejected as a
/// pointer escape before B4-3; it returns nil, as a TC address left in x0 is a refused result) and the verified
/// catch-top spill `stp-pre 9 30` / `ldp-post 9 30` around a call.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_b4_pos_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-pos-b4-catch-enter-pair",
      true,
      xav_a64_dump(
        "xfn_b4p1",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4p1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("ldr-x"), int64_t{1}, int64_t{28}, int64_t{208}),
          sexp(al_sym("cbz"), int64_t{1}, ".Lb4p1i"),
          sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{32}),
          sexp(al_sym("add-i12"), int64_t{0}, int64_t{28}, int64_t{15}),
          sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{1952}),
          sexp(al_sym("cmp-r"), int64_t{2}, int64_t{0}),
          sexp(al_sym("bcond"), "cs", ".Lb4p1f"),
          sexp(al_sym("b"), ".Lb4p1g"),
          sexp(al_sym("lbl"), ".Lb4p1i"),
          sexp(al_sym("add-i12"), int64_t{2}, int64_t{28}, int64_t{2}),
          sexp(al_sym("add-i"), int64_t{2}, int64_t{2}, int64_t{512}),
          sexp(al_sym("lbl"), ".Lb4p1g"),
          sexp(al_sym("stp-off"), int64_t{1}, int64_t{29}, int64_t{2}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{31}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{16}),
          sexp(al_sym("adr-lbl"), int64_t{0}, ".Lb4p1h"),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{24}),
          sexp(al_sym("str-x"), int64_t{2}, int64_t{28}, int64_t{208}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{208}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{16}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{208}),
          sexp(al_sym("lbl"), ".Lb4p1h"),
          sexp(al_sym("lbl"), ".Lb4p1f"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-b4-catch-top-spill",
      true,
      xav_a64_dump(
        "xfn_b4p2",
        sexp(
          sexp(al_sym("lbl"), "xfn_b4p2"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{28}, int64_t{208}),
          sexp(al_sym("cbz"), int64_t{9}, "rt_unwind_return"),
          sexp(al_sym("stp-pre"), int64_t{9}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldp-post"), int64_t{9}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
  };
}

/// Build a framed function that runs `pre`, tag-4 guards x0, copies it into x9 and calls its code word with `blr`
/// (the W6 closure-provenance fixtures vary only how x0 is produced).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_w6_clo_call(std::string fname, std::vector<AlVal> pre) {
  return xav_a64_dump(
    fname,
    al_append(al_list(
      al_list(al_sym("lbl"), fname),
      sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
      sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
      sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32})
    ), al_append(pre, sexp(
      sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
      sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
      sexp(al_sym("bcond"), "ne", ".Lx"),
      sexp(al_sym("ldur-x"), int64_t{17}, int64_t{0}, int64_t{12}),
      sexp(al_sym("cmp-i"), int64_t{17}, int64_t{1}),
      sexp(al_sym("bcond"), "ne", ".Lx"),
      sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
      sexp(al_sym("ldur-x"), int64_t{16}, int64_t{0}, int64_t{4}),
      sexp(al_sym("blr"), int64_t{16}),
      sexp(al_sym("lbl"), ".Lx"),
      sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
      sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
      sexp(al_sym("ret"))
    )))
  );
}

/// Build a frameless function that runs `pre`, then tail-calls rt_tail_guard (guard code 1 in x11).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_w6_tail_guard(std::string fname, std::vector<AlVal> pre) {
  return xav_a64_dump2(
    fname,
    al_append(al_list(al_list(al_sym("lbl"), fname)), al_append(pre, sexp(
      sexp(al_sym("movz"), int64_t{11}, int64_t{1}, int64_t{0}),
      sexp(al_sym("b"), "rt_tail_guard")
    )))
  );
}

/// Negative W6 fixtures (A7 closure provenance, part 1): forged values reaching the tag-4 guard through constants,
/// label addresses, ALU results, merges, FP moves, own stack slots, thread-context words and static data loads.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_w6_a7_cases_a() {
  return std::vector<AlVal>{
    al_list(
      "a64-neg-w6-a7-data-label-blr",
      true,
      xav_a64_dump(
        "xfn_t",
        sexp(
          sexp(al_sym("lbl"), "xfn_t"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("adr-lbl-add"), int64_t{0}, "xstr_7", int64_t{4}),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("ldur-x"), int64_t{16}, int64_t{0}, int64_t{4}),
          sexp(al_sym("blr"), int64_t{16}),
          sexp(al_sym("lbl"), ".Lx"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "unvalidated indirect call blr x16"
    ),
    al_list(
      "a64-neg-w6-a7-movz-movk-blr",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6a2",
        sexp(
          sexp(al_sym("movz"), int64_t{0}, int64_t{4}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{0}, int64_t{4096}, int64_t{1})
        )
      ),
      "unvalidated indirect call blr x16"
    ),
    al_list(
      "a64-neg-w6-a7-data-label-br",
      true,
      xav_a64_dump(
        "xfn_w6a3",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6a3"),
          sexp(al_sym("adr-lbl-add"), int64_t{0}, "xstr_7", int64_t{4}),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
          sexp(al_sym("ldur-x"), int64_t{16}, int64_t{0}, int64_t{4}),
          sexp(al_sym("br"), int64_t{16}),
          sexp(al_sym("lbl"), ".Lx"),
          sexp(al_sym("ret"))
        )
      ),
      "unvalidated indirect branch br x16"
    ),
    al_list(
      "a64-neg-w6-a7-movz-movk-br",
      true,
      xav_a64_dump(
        "xfn_w6a4",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6a4"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{0}, int64_t{4096}, int64_t{1}),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
          sexp(al_sym("ldur-x"), int64_t{16}, int64_t{0}, int64_t{4}),
          sexp(al_sym("br"), int64_t{16}),
          sexp(al_sym("lbl"), ".Lx"),
          sexp(al_sym("ret"))
        )
      ),
      "unvalidated indirect branch br x16"
    ),
    al_list(
      "a64-neg-w6-a7-alu-param",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6a5",
        sexp(sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{4}))
      ),
      "unvalidated indirect call blr x16"
    ),
    al_list(
      "a64-neg-w6-a7-local-label",
      nullptr,
      xav_a64_w6_clo_call(
        "xfn_w6a6",
        sexp(sexp(al_sym("adr-lbl-add"), int64_t{0}, ".Lx", int64_t{4}))
      ),
      "unvalidated indirect call blr x16"
    ),
    al_list(
      "a64-neg-w6-a7-fn-entry",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6a7",
        sexp(sexp(al_sym("adr-lbl-add"), int64_t{0}, "xfn_w6a7", int64_t{4}))
      ),
      "unvalidated indirect call blr x16"
    ),
    al_list(
      "a64-neg-w6-a7-stack-launder",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6a8",
        sexp(
          sexp(al_sym("movz"), int64_t{0}, int64_t{4}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{0}, int64_t{4096}, int64_t{1}),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("ldur-x"), int64_t{0}, int64_t{29}, int64_t{-16})
        )
      ),
      "unvalidated indirect call blr x16"
    ),
    al_list(
      "a64-neg-w6-a7-stack-uninit",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6a9",
        sexp(sexp(al_sym("ldur-x"), int64_t{0}, int64_t{29}, int64_t{-16}))
      ),
      "read of unwritten stack bytes"
    ),
    al_list(
      "a64-neg-w6-a7-stack-partial",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6a10",
        sexp(
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("stur-w"), int64_t{1}, int64_t{29}, int64_t{-12}),
          sexp(al_sym("ldur-x"), int64_t{0}, int64_t{29}, int64_t{-16})
        )
      ),
      "unvalidated indirect call blr x16"
    ),
    al_list(
      "a64-neg-w6-a7-stack-released",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6a11",
        sexp(
          sexp(al_sym("stp-pre"), int64_t{0}, int64_t{1}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("ldp-post"), int64_t{2}, int64_t{3}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ldur-x"), int64_t{0}, int64_t{31}, int64_t{-16})
        )
      ),
      "unvalidated indirect call blr x16"
    ),
    al_list(
      "a64-neg-w6-a7-tc-extra-arg",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6a12",
        sexp(
          sexp(al_sym("movz"), int64_t{1}, int64_t{4}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{1}, int64_t{4096}, int64_t{1}),
          sexp(al_sym("str-x"), int64_t{1}, int64_t{28}, int64_t{512}),
          sexp(al_sym("ldr-x"), int64_t{0}, int64_t{28}, int64_t{512})
        )
      ),
      "unvalidated indirect call blr x16"
    ),
    al_list(
      "a64-neg-w6-a7-tc-mv-root",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6a13",
        sexp(
          sexp(al_sym("movz"), int64_t{1}, int64_t{4}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{1}, int64_t{4096}, int64_t{1}),
          sexp(al_sym("str-x"), int64_t{1}, int64_t{28}, int64_t{240}),
          sexp(al_sym("ldr-x"), int64_t{0}, int64_t{28}, int64_t{240})
        )
      ),
      "unvalidated indirect call blr x16"
    ),
    al_list(
      "a64-neg-w6-a7-tc-partial",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6a14",
        sexp(
          sexp(al_sym("str-w"), int64_t{1}, int64_t{28}, int64_t{512}),
          sexp(al_sym("ldr-x"), int64_t{0}, int64_t{28}, int64_t{512})
        )
      ),
      "unvalidated indirect call blr x16"
    ),
    al_list(
      "a64-neg-w6-a7-merge",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6a15",
        sexp(
          sexp(al_sym("cbz"), int64_t{1}, ".La"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{0}, int64_t{4096}, int64_t{1}),
          sexp(al_sym("lbl"), ".La")
        )
      ),
      "unvalidated indirect call blr x16"
    ),
    al_list(
      "a64-neg-w6-a7-csel",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6a16",
        sexp(
          sexp(al_sym("movz"), int64_t{2}, int64_t{4}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{2}, int64_t{4096}, int64_t{1}),
          sexp(al_sym("csel"), int64_t{0}, int64_t{0}, int64_t{2}, "eq")
        )
      ),
      "unvalidated indirect call blr x16"
    ),
    al_list(
      "a64-neg-w6-a7-fmov-launder",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6a17",
        sexp(
          sexp(al_sym("movz"), int64_t{1}, int64_t{4}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{1}, int64_t{4096}, int64_t{1}),
          sexp(al_sym("fmov-dx"), int64_t{0}, int64_t{1}),
          sexp(al_sym("fmov-xd"), int64_t{0}, int64_t{0})
        )
      ),
      "unvalidated indirect call blr x16"
    ),
    al_list(
      "a64-neg-w6-a7-static-str-load",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6a18",
        sexp(
          sexp(al_sym("adr-lbl-add"), int64_t{1}, "xstr_7", int64_t{2}),
          sexp(al_sym("ldur-x"), int64_t{0}, int64_t{1}, int64_t{6})
        )
      ),
      "unvalidated indirect call blr x16"
    ),
    al_list(
      "a64-neg-w6-a7-static-pool-load",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6a19",
        sexp(
          sexp(al_sym("adr-lbl"), int64_t{1}, "xba_dfk_1"),
          sexp(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{0}),
          sexp(al_sym("ldr-x"), int64_t{0}, int64_t{1}, int64_t{0})
        )
      ),
      "unvalidated indirect call blr x16"
    ),
    al_list(
      "a64-neg-w6-a7-partial-load",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6a20",
        sexp(sexp(al_sym("ldr-w"), int64_t{0}, int64_t{1}, int64_t{0}))
      ),
      "unvalidated indirect call blr x16"
    ),
    al_list(
      "a64-neg-w6-a7-x27-launder",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6a21",
        sexp(
          sexp(al_sym("movz"), int64_t{1}, int64_t{4}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{1}, int64_t{4096}, int64_t{1}),
          sexp(al_sym("str-x"), int64_t{1}, int64_t{27}, int64_t{0}),
          sexp(al_sym("ldr-x"), int64_t{0}, int64_t{27}, int64_t{0})
        )
      ),
      "unvalidated indirect call blr x16"
    ),
    al_list(
      "a64-neg-w6-a7-unk-ptr-load",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6a22",
        sexp(
          sexp(al_sym("orr-r"), int64_t{2}, int64_t{31}, int64_t{28}),
          sexp(al_sym("ldr-x"), int64_t{0}, int64_t{2}, int64_t{512})
        )
      ),
      "unvalidated indirect call blr x16"
    ),
    al_list(
      "a64-neg-w6-a7-movz-tag4",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6a23",
        sexp(sexp(al_sym("movz"), int64_t{0}, int64_t{4100}, int64_t{0}))
      ),
      "unvalidated indirect call blr x16"
    ),
  };
}

/// Negative W6 fixtures (A7 closure provenance, part 2): the closure environment x9 and the runtime sinks that call a
/// register-supplied closure or code address (rt_call_clo*, rt_b_funcall / rt_b_apply argv[0], rt_tail_guard x10,
/// rt_alloc_clo code pointer).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_w6_a7_cases_b() {
  return std::vector<AlVal>{
    al_list(
      "a64-neg-w6-a7-x9-env-blr",
      true,
      xav_a64_dump(
        "xfn_w6b1",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6b1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("adr-lbl-add"), int64_t{9}, "xstr_7", int64_t{4}),
          sexp(al_sym("ldur-x"), int64_t{16}, int64_t{0}, int64_t{4}),
          sexp(al_sym("blr"), int64_t{16}),
          sexp(al_sym("lbl"), ".Lx"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "closure call blr x16 without a guarded closure environment in x9"
    ),
    al_list(
      "a64-neg-w6-a7-x9-env-br",
      true,
      xav_a64_dump(
        "xfn_w6b2",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6b2"),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("movz"), int64_t{9}, int64_t{4}, int64_t{0}),
          sexp(al_sym("ldur-x"), int64_t{16}, int64_t{0}, int64_t{4}),
          sexp(al_sym("br"), int64_t{16}),
          sexp(al_sym("lbl"), ".Lx"),
          sexp(al_sym("ret"))
        )
      ),
      "closure tail br x16 without a guarded closure environment in x9"
    ),
    al_list(
      "a64-neg-w6-a7-x9-env-clobbered",
      true,
      xav_a64_dump(
        "xfn_w6b3",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6b3"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
          sexp(al_sym("add-i"), int64_t{9}, int64_t{9}, int64_t{0}),
          sexp(al_sym("ldur-x"), int64_t{16}, int64_t{0}, int64_t{4}),
          sexp(al_sym("blr"), int64_t{16}),
          sexp(al_sym("lbl"), ".Lx"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "closure call blr x16 without a guarded closure environment in x9"
    ),
    al_list(
      "a64-neg-w6-a7-call-clo-forged",
      true,
      xav_a64_dump(
        "xfn_w6b4",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6b4"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{0}, int64_t{4096}, int64_t{1}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{0}, int64_t{0}),
          sexp(al_sym("bl"), "rt_call_clo"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "closure dispatcher rt_call_clo called with an unverified closure value in x0"
    ),
    al_list(
      "a64-neg-w6-a7-call-clo-data-label",
      nullptr,
      xav_a64_dump(
        "xfn_w6b5",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6b5"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("adr-lbl-add"), int64_t{0}, "xstr_7", int64_t{4}),
          sexp(al_sym("bl"), "rt_call_clo"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "closure dispatcher rt_call_clo called with an unverified closure value in x0"
    ),
    al_list(
      "a64-neg-w6-a7-funcall-argv-forged",
      true,
      xav_a64_dump(
        "xfn_w6b6",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6b6"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{2}, int64_t{4}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{2}, int64_t{4096}, int64_t{1}),
          sexp(al_sym("stur-x"), int64_t{2}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}),
          sexp(al_sym("sub-i"), int64_t{1}, int64_t{29}, int64_t{16}),
          sexp(al_sym("bl"), "rt_b_funcall"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "closure dispatcher rt_b_funcall called with an unverified closure value in argv[0]"
    ),
    al_list(
      "a64-neg-w6-a7-apply-argv-unknown",
      true,
      xav_a64_dump(
        "xfn_w6b7",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6b7"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{2}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_apply"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "closure dispatcher rt_b_apply called with an unverified closure value in argv[0]"
    ),
    al_list(
      "a64-neg-w6-a7-tail-guard-int",
      true,
      xav_a64_w6_tail_guard(
        "xfn_w6b8",
        sexp(sexp(al_sym("movz"), int64_t{10}, int64_t{4096}, int64_t{0}))
      ),
      "rt_tail_guard target x10 is not a verified closure code word or function entry"
    ),
    al_list(
      "a64-neg-w6-a7-tail-guard-cond",
      true,
      xav_a64_dump(
        "xfn_w6b9",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6b9"),
          sexp(al_sym("movz"), int64_t{10}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{11}, int64_t{1}, int64_t{0}),
          sexp(al_sym("cbz"), int64_t{0}, "rt_tail_guard"),
          sexp(al_sym("ret"))
        )
      ),
      "rt_tail_guard target x10 is not a verified closure code word or function entry"
    ),
    al_list(
      "a64-neg-w6-a7-tail-guard-disp",
      true,
      xav_a64_w6_tail_guard(
        "xfn_w6b10",
        sexp(
          sexp(al_sym("adr-lbl"), int64_t{10}, "rt_call_clo"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{0}, int64_t{4096}, int64_t{1})
        )
      ),
      "rt_tail_guard target x10 is not a verified closure code word or function entry"
    ),
    al_list(
      "a64-neg-w6-a7-tail-guard-trap",
      nullptr,
      xav_a64_w6_tail_guard(
        "xfn_w6b11",
        sexp(sexp(al_sym("adr-lbl"), int64_t{10}, "rt_unwind_return"))
      ),
      "rt_tail_guard target x10 is not a verified closure code word or function entry"
    ),
    al_list(
      "a64-neg-w6-a7-tail-guard-self",
      nullptr,
      xav_a64_w6_tail_guard(
        "xfn_w6b12",
        sexp(sexp(al_sym("adr-lbl"), int64_t{10}, "rt_tail_guard"))
      ),
      "rt_tail_guard target x10 is not a verified closure code word or function entry"
    ),
    al_list(
      "a64-neg-w6-a7-tail-guard-no-env",
      true,
      xav_a64_w6_tail_guard(
        "xfn_w6b13",
        sexp(
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", "rt_err_notfn"),
          sexp(al_sym("ldur-x"), int64_t{10}, int64_t{0}, int64_t{4})
        )
      ),
      "rt_tail_guard target x10 is not a verified closure code word or function entry"
    ),
    al_list(
      "a64-neg-w6-a7-alloc-clo-int",
      true,
      xav_a64_dump(
        "xfn_w6b14",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6b14"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{1}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{2}, int64_t{1}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{3}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_alloc_clo"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "rt_alloc_clo code pointer x0 is not a verified function entry"
    ),
    al_list(
      "a64-neg-w6-a7-alloc-clo-disp",
      true,
      xav_a64_dump(
        "xfn_w6b15",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6b15"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("adr-lbl"), int64_t{0}, "rt_b_funcall"),
          sexp(al_sym("bl"), "rt_alloc_clo"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "rt_alloc_clo code pointer x0 is not a verified function entry"
    ),
    al_list(
      "a64-neg-w6-a7-alloc-clo-data",
      true,
      xav_a64_dump(
        "xfn_w6b16",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6b16"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("adr-lbl"), int64_t{0}, "xstr_7"),
          sexp(al_sym("bl"), "rt_alloc_clo"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "rt_alloc_clo code pointer x0 is not a verified function entry"
    ),
    al_list(
      "a64-neg-w6-a7-alloc-clo-entry-plus",
      true,
      xav_a64_dump2(
        "xfn_w6b17",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6b17"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("adr-lbl"), int64_t{0}, "xfn_w6sib"),
          sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{4}),
          sexp(al_sym("bl"), "rt_alloc_clo"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "rt_alloc_clo code pointer x0 is not a verified function entry"
    ),
  };
}

/// Negative W6 fixtures (A6): unsaved writes of the callee-saved FP/SIMD registers d8..d15 (scalar, load, NEON lane and
/// vector destinations), wrong-slot / partial / overwritten restores, and tail exits with a dirty register.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_w6_a6_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-neg-w6-a6-fmov-dx-d8",
      true,
      xav_a64_dump(
        "xfn_t",
        sexp(
          sexp(al_sym("lbl"), "xfn_t"),
          sexp(al_sym("fmov-dx"), int64_t{8}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "unrestored callee-saved register(s) mask=128"
    ),
    al_list(
      "a64-neg-w6-a6-fadd-d8",
      true,
      xav_a64_dump(
        "xfn_t",
        sexp(
          sexp(al_sym("lbl"), "xfn_t"),
          sexp(al_sym("fadd-d"), int64_t{8}, int64_t{0}, int64_t{1}),
          sexp(al_sym("ret"))
        )
      ),
      "unrestored callee-saved register(s) mask=128"
    ),
    al_list(
      "a64-neg-w6-a6-ldr-q8",
      true,
      xav_a64_dump(
        "xfn_t",
        sexp(
          sexp(al_sym("lbl"), "xfn_t"),
          sexp(al_sym("ldr-q"), int64_t{8}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "unrestored callee-saved register(s) mask=128"
    ),
    al_list(
      "a64-neg-w6-a6-movi0-d8",
      true,
      xav_a64_dump(
        "xfn_t",
        sexp(
          sexp(al_sym("lbl"), "xfn_t"),
          sexp(al_sym("v-movi0"), int64_t{8}),
          sexp(al_sym("ret"))
        )
      ),
      "unrestored callee-saved register(s) mask=128"
    ),
    al_list(
      "a64-neg-w6-a6-dup-elt-d15",
      true,
      xav_a64_dump(
        "xfn_w6c5",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6c5"),
          sexp(al_sym("v-dup-elt"), al_sym("s4"), int64_t{15}, int64_t{0}, int64_t{1}),
          sexp(al_sym("ret"))
        )
      ),
      "unrestored callee-saved register(s) mask=16384"
    ),
    al_list(
      "a64-neg-w6-a6-v-add-d9",
      true,
      xav_a64_dump(
        "xfn_w6c6",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6c6"),
          sexp(al_sym("v-add"), al_sym("s4"), int64_t{9}, int64_t{0}, int64_t{1}),
          sexp(al_sym("ret"))
        )
      ),
      "unrestored callee-saved register(s) mask=256"
    ),
    al_list(
      "a64-neg-w6-a6-scvtf-d12",
      true,
      xav_a64_dump(
        "xfn_w6c7",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6c7"),
          sexp(al_sym("scvtf-dx"), int64_t{12}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "unrestored callee-saved register(s) mask=2048"
    ),
    al_list(
      "a64-neg-w6-a6-fmadd-d13",
      true,
      xav_a64_dump(
        "xfn_w6c8",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6c8"),
          sexp(al_sym("fmadd-d"), int64_t{13}, int64_t{0}, int64_t{1}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "unrestored callee-saved register(s) mask=4096"
    ),
    al_list(
      "a64-neg-w6-a6-ldp-d-unsaved",
      true,
      xav_a64_dump(
        "xfn_w6c9",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6c9"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("stp-off"), int64_t{0}, int64_t{1}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("ldp-d-off"), int64_t{10}, int64_t{11}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "unrestored callee-saved register(s) mask=1536"
    ),
    al_list(
      "a64-neg-w6-a6-wrong-slot",
      true,
      xav_a64_dump(
        "xfn_w6c10",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6c10"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("stur-d"), int64_t{8}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-8}),
          sexp(al_sym("fmov-dx"), int64_t{8}, int64_t{0}),
          sexp(al_sym("ldur-d"), int64_t{8}, int64_t{29}, int64_t{-8}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "unrestored callee-saved register(s) mask=128"
    ),
    al_list(
      "a64-neg-w6-a6-partial-restore",
      true,
      xav_a64_dump(
        "xfn_w6c11",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6c11"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("stur-d"), int64_t{8}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("fmov-dx"), int64_t{8}, int64_t{0}),
          sexp(al_sym("ldur-s"), int64_t{8}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "unrestored callee-saved register(s) mask=128"
    ),
    al_list(
      "a64-neg-w6-a6-save-overwritten",
      true,
      xav_a64_dump(
        "xfn_w6c12",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6c12"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("stur-d"), int64_t{8}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("fmov-dx"), int64_t{8}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("ldur-d"), int64_t{8}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "unrestored callee-saved register(s) mask=128"
    ),
    al_list(
      "a64-neg-w6-a6-dirty-save",
      true,
      xav_a64_dump(
        "xfn_w6c13",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6c13"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("fmov-dx"), int64_t{8}, int64_t{0}),
          sexp(al_sym("stur-d"), int64_t{8}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("ldur-d"), int64_t{8}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "unrestored callee-saved register(s) mask=128"
    ),
    al_list(
      "a64-neg-w6-a6-gpr-restore-keeps-fp",
      true,
      xav_a64_dump(
        "xfn_w6c14",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6c14"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("stur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("movz"), int64_t{19}, int64_t{1}, int64_t{0}),
          sexp(al_sym("fmov-dx"), int64_t{8}, int64_t{0}),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "unrestored callee-saved register(s) mask=128"
    ),
    al_list(
      "a64-neg-w6-a6-q-save-clobbered",
      true,
      xav_a64_dump(
        "xfn_w6c15",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6c15"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("stur-q"), int64_t{8}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("v-add"), al_sym("s4"), int64_t{8}, int64_t{0}, int64_t{1}),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("ldur-q"), int64_t{8}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "unrestored callee-saved register(s) mask=128"
    ),
    al_list(
      "a64-neg-w6-a6-tail-dirty",
      nullptr,
      xav_a64_dump(
        "xfn_w6c16",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6c16"),
          sexp(al_sym("fmov-dd"), int64_t{8}, int64_t{0}),
          sexp(al_sym("b"), "xfn:other")
        )
      ),
      "tail branch to xfn:other with unrestored callee-saved register(s) mask=128"
    ),
    al_list(
      "a64-neg-w6-a6-cond-tail-dirty",
      nullptr,
      xav_a64_dump(
        "xfn_w6c17",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6c17"),
          sexp(al_sym("fsqrt-d"), int64_t{14}, int64_t{0}),
          sexp(al_sym("cbz"), int64_t{0}, "xfn:other"),
          sexp(al_sym("fmov-dd"), int64_t{14}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "conditional tail branch to xfn:other with unrestored callee-saved register(s) mask=8192"
    ),
  };
}

/// Negative W6 fixtures (A8 fused unwind tail, bonus red team): the fused `ldp-off 29 16 9 1` tail needs a verified
/// catch top, runtime cells and code labels are not loadable by `adr-ldr-x`, and nothing may be stored through a static
/// label address (jump tables, static closures, code and literals live in the writable image).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_w6_b_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-neg-w6-a8-fused-tail-unverified",
      true,
      xav_a64_dump(
        "xfn_w6d1",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6d1"),
          sexp(al_sym("ldp-off"), int64_t{29}, int64_t{16}, int64_t{9}, int64_t{1}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{16}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{9}, int64_t{24}),
          sexp(al_sym("br"), int64_t{16})
        )
      ),
      "catch unwind tail without verified non-null catch-top in x9"
    ),
    al_list(
      "a64-neg-w6-a8-fused-not-tail",
      true,
      xav_a64_dump(
        "xfn_w6d2",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6d2"),
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{28}, int64_t{208}),
          sexp(al_sym("cbz"), int64_t{9}, "rt_unwind_return"),
          sexp(al_sym("ldp-off"), int64_t{29}, int64_t{16}, int64_t{9}, int64_t{1}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{16}),
          sexp(al_sym("ret"))
        )
      ),
      "corrupted frame pointer x29"
    ),
    al_list(
      "a64-neg-w6-adr-ldr-main-tc",
      true,
      xav_a64_dump(
        "xfn_w6d3",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6d3"),
          sexp(al_sym("adr-ldr-x"), int64_t{0}, "rt_sa_main_tc"),
          sexp(al_sym("str-x"), int64_t{1}, int64_t{0}, int64_t{504}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden adr-ldr-x of runtime cell: rt_sa_main_tc"
    ),
    al_list(
      "a64-neg-w6-adr-lbl-main-tc",
      nullptr,
      xav_a64_dump(
        "xfn_w6d4",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6d4"),
          sexp(al_sym("adr-lbl"), int64_t{0}, "rt_sa_main_tc"),
          sexp(al_sym("ldr-x"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{1}, int64_t{0}, int64_t{504}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden adr-lbl of runtime data or internal label: rt_sa_main_tc"
    ),
    al_list(
      "a64-neg-w6-adr-lbl-rt-internal",
      nullptr,
      xav_a64_dump(
        "xfn_w6d5",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6d5"),
          sexp(al_sym("adr-lbl"), int64_t{0}, "rt_gc_run"),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden adr-lbl of runtime data or internal label: rt_gc_run"
    ),
    al_list(
      "a64-neg-w6-adr-ldr-jtbl",
      nullptr,
      xav_a64_dump(
        "xfn_w6d6",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6d6"),
          sexp(al_sym("adr-ldr-x"), int64_t{0}, "xjtbl_w6"),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden adr-ldr-x of code or jump-table label: xjtbl_w6"
    ),
    al_list(
      "a64-neg-w6-adr-ldr-fn-entry",
      nullptr,
      xav_a64_dump(
        "xfn_w6d7",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6d7"),
          sexp(al_sym("adr-ldr-x"), int64_t{0}, "xfn_w6d7"),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden adr-ldr-x of code or jump-table label: xfn_w6d7"
    ),
    al_list(
      "a64-neg-w6-adr-ldr-local",
      nullptr,
      xav_a64_dump(
        "xfn_w6d8",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6d8"),
          sexp(al_sym("adr-ldr-x"), int64_t{0}, ".Lx"),
          sexp(al_sym("lbl"), ".Lx"),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden adr-ldr-x of code or jump-table label: .Lx"
    ),
    al_list(
      "a64-neg-w6-jtbl-overwrite",
      true,
      xav_a64_jtbl_dump(
        "xfn_w6d9",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6d9"),
          sexp(al_sym("adr-lbl"), int64_t{1}, "xjtbl_w6d9"),
          sexp(al_sym("movz"), int64_t{2}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{2}, int64_t{1}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("adr-lbl"), int64_t{16}, "xjtbl_w6d9"),
          sexp(al_sym("ldr-rx"), int64_t{16}, int64_t{16}, int64_t{0}, int64_t{1}),
          sexp(al_sym("br"), int64_t{16}),
          sexp(al_sym("lbl"), "xjta_w6d9"),
          sexp(al_sym("ret"))
        ),
        sexp(sexp("xjtbl_w6d9", "xjta_w6d9"))
      ),
      "forbidden store through static code/data label address x1"
    ),
    al_list(
      "a64-neg-w6-static-clo-overwrite",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6d10",
        sexp(
          sexp(al_sym("adr-lbl"), int64_t{1}, "xclo_w6"),
          sexp(al_sym("movz"), int64_t{2}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{2}, int64_t{1}, int64_t{8}),
          sexp(al_sym("adr-lbl-add"), int64_t{0}, "xclo_w6", int64_t{4})
        )
      ),
      "forbidden store through static code/data label address x1"
    ),
    al_list(
      "a64-neg-w6-code-overwrite",
      true,
      xav_a64_dump(
        "xfn_w6d11",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6d11"),
          sexp(al_sym("adr-lbl"), int64_t{0}, "xfn_w6d11"),
          sexp(al_sym("str-x"), int64_t{1}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden store through static code/data label address x0"
    ),
    al_list(
      "a64-neg-w6-static-derived-store",
      true,
      xav_a64_dump(
        "xfn_w6d12",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6d12"),
          sexp(al_sym("adr-lbl-add"), int64_t{1}, "xclo_w6", int64_t{4}),
          sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{4}),
          sexp(al_sym("stp-off"), int64_t{3}, int64_t{4}, int64_t{2}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden store through static code/data label address x2"
    ),
    al_list(
      "a64-neg-w6-literal-store",
      true,
      xav_a64_dump(
        "xfn_w6d13",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6d13"),
          sexp(al_sym("adr-lbl-add"), int64_t{1}, "xstr_7", int64_t{2}),
          sexp(al_sym("str-b"), int64_t{0}, int64_t{1}, int64_t{14}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden store through static code/data label address x1"
    ),
    al_list(
      "a64-neg-w6-static-atomic",
      true,
      xav_a64_dump(
        "xfn_w6d14",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6d14"),
          sexp(al_sym("adr-lbl"), int64_t{2}, "xjtbl_w6"),
          sexp(al_sym("ldaddal-x"), int64_t{0}, int64_t{1}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden store through static code/data label address x2"
    ),
    al_list(
      "a64-neg-w6-static-loaded-base",
      true,
      xav_a64_dump(
        "xfn_w6d15",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6d15"),
          sexp(al_sym("adr-lbl"), int64_t{1}, "xjtbl_w6"),
          sexp(al_sym("ldr-x"), int64_t{2}, int64_t{1}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden store through static code/data label address x2"
    ),
  };
}

/// Build a real-shaped catch function: a 144-byte frame saving x19..x25 and d8..d15, the compiler catch-enter sequence
/// installing handler `.Lh`, the protected code `mid`, the record pop, and a handler running `hnd` before restoring every
/// callee-saved register and joining the epilogue.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_w6_catch_fn(std::string fname, std::vector<AlVal> mid, std::vector<AlVal> hnd) {
  return xav_a64_dump(
    fname,
    al_append(al_list(al_list(al_sym("lbl"), fname)), al_append(sexp(
      sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
      sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
      sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{144}),
      sexp(al_sym("stp-off"), int64_t{20}, int64_t{19}, int64_t{29}, int64_t{-3}),
      sexp(al_sym("stp-off"), int64_t{22}, int64_t{21}, int64_t{29}, int64_t{-5}),
      sexp(al_sym("stp-off"), int64_t{24}, int64_t{23}, int64_t{29}, int64_t{-7}),
      sexp(al_sym("stur-x"), int64_t{25}, int64_t{29}, int64_t{-72}),
      sexp(al_sym("stp-d-off"), int64_t{9}, int64_t{8}, int64_t{29}, int64_t{-11}),
      sexp(al_sym("stp-d-off"), int64_t{11}, int64_t{10}, int64_t{29}, int64_t{-13}),
      sexp(al_sym("stp-d-off"), int64_t{13}, int64_t{12}, int64_t{29}, int64_t{-15}),
      sexp(al_sym("stp-d-off"), int64_t{15}, int64_t{14}, int64_t{29}, int64_t{-17}),
      sexp(al_sym("ldr-x"), int64_t{1}, int64_t{28}, int64_t{208}),
      sexp(al_sym("cbz"), int64_t{1}, ".Li"),
      sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{32}),
      sexp(al_sym("add-i12"), int64_t{0}, int64_t{28}, int64_t{15}),
      sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{1952}),
      sexp(al_sym("cmp-r"), int64_t{2}, int64_t{0}),
      sexp(al_sym("bcond"), "cs", ".Lf"),
      sexp(al_sym("b"), ".Lg"),
      sexp(al_sym("lbl"), ".Li"),
      sexp(al_sym("add-i12"), int64_t{2}, int64_t{28}, int64_t{2}),
      sexp(al_sym("add-i"), int64_t{2}, int64_t{2}, int64_t{512}),
      sexp(al_sym("lbl"), ".Lg"),
      sexp(al_sym("stp-off"), int64_t{1}, int64_t{29}, int64_t{2}, int64_t{0}),
      sexp(al_sym("mov-rr"), int64_t{0}, int64_t{31}),
      sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{16}),
      sexp(al_sym("adr-lbl"), int64_t{0}, ".Lh"),
      sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{24}),
      sexp(al_sym("str-x"), int64_t{2}, int64_t{28}, int64_t{208})
    ), al_append(mid, al_append(sexp(
      sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{208}),
      sexp(al_sym("ldr-x"), int64_t{16}, int64_t{16}, int64_t{0}),
      sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{208}),
      sexp(al_sym("b"), ".Lj"),
      sexp(al_sym("lbl"), ".Lh")
    ), al_append(hnd, sexp(
      sexp(al_sym("ldp-off"), int64_t{20}, int64_t{19}, int64_t{29}, int64_t{-3}),
      sexp(al_sym("ldp-off"), int64_t{22}, int64_t{21}, int64_t{29}, int64_t{-5}),
      sexp(al_sym("ldp-off"), int64_t{24}, int64_t{23}, int64_t{29}, int64_t{-7}),
      sexp(al_sym("ldur-x"), int64_t{25}, int64_t{29}, int64_t{-72}),
      sexp(al_sym("ldp-d-off"), int64_t{9}, int64_t{8}, int64_t{29}, int64_t{-11}),
      sexp(al_sym("ldp-d-off"), int64_t{11}, int64_t{10}, int64_t{29}, int64_t{-13}),
      sexp(al_sym("ldp-d-off"), int64_t{13}, int64_t{12}, int64_t{29}, int64_t{-15}),
      sexp(al_sym("ldp-d-off"), int64_t{15}, int64_t{14}, int64_t{29}, int64_t{-17}),
      sexp(al_sym("lbl"), ".Lj"),
      sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
      sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
      sexp(al_sym("ret")),
      sexp(al_sym("lbl"), ".Lf"),
      sexp(al_sym("bl"), "rt_err_catch_depth"),
      sexp(al_sym("brk"), int64_t{0})
    ))))))
  );
}

/// Build a small framed function that installs a catch record with handler `.Lh` and then runs `tail-insts`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_w6_install_then(std::string fname, std::vector<AlVal> tail_insts) {
  return xav_a64_dump(
    fname,
    al_append(al_list(al_list(al_sym("lbl"), fname)), al_append(sexp(
      sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
      sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
      sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
      sexp(al_sym("ldr-x"), int64_t{1}, int64_t{28}, int64_t{208}),
      sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{32}),
      sexp(al_sym("add-i12"), int64_t{0}, int64_t{28}, int64_t{15}),
      sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{1952}),
      sexp(al_sym("cmp-r"), int64_t{2}, int64_t{0}),
      sexp(al_sym("bcond"), "cs", ".Lh"),
      sexp(al_sym("stp-off"), int64_t{1}, int64_t{29}, int64_t{2}, int64_t{0}),
      sexp(al_sym("mov-rr"), int64_t{0}, int64_t{31}),
      sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{16}),
      sexp(al_sym("adr-lbl"), int64_t{0}, ".Lh"),
      sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{24}),
      sexp(al_sym("str-x"), int64_t{2}, int64_t{28}, int64_t{208})
    ), al_append(tail_insts, sexp(
      sexp(al_sym("lbl"), ".Lh"),
      sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
      sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
      sexp(al_sym("ret"))
    ))))
  );
}

/// Negative W6 fixtures (catch handlers, bonus red team): a handler block entered only by the unwinder is verified with
/// the unwind-entry state, record fields change only through the exact catch-enter sequence, an installed record pins
/// the frame (no ret, tail exit or inline unwind tail), and every potential throw needs a known handler stack.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_w6_catch_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-neg-w6-handler-x18",
      true,
      xav_a64_w6_catch_fn(
        "xfn_w6e1",
        sexp(sexp(al_sym("bl"), "rt_b_car")),
        sexp(sexp(al_sym("movz"), int64_t{18}, int64_t{0}, int64_t{0}))
      ),
      "forbidden write to platform register x18"
    ),
    al_list(
      "a64-neg-w6-handler-private-tc",
      true,
      xav_a64_w6_catch_fn(
        "xfn_w6e2",
        sexp(sexp(al_sym("bl"), "rt_b_car")),
        sexp(sexp(al_sym("str-x"), int64_t{0}, int64_t{28}, int64_t{504}))
      ),
      "forbidden write to private TC slot [x28 + 504]"
    ),
    al_list(
      "a64-neg-w6-handler-below-sp",
      true,
      xav_a64_w6_catch_fn(
        "xfn_w6e3",
        sexp(sexp(al_sym("bl"), "rt_b_car")),
        sexp(sexp(al_sym("stur-x"), int64_t{0}, int64_t{31}, int64_t{-16}))
      ),
      "write below stack pointer sp"
    ),
    al_list(
      "a64-neg-w6-handler-save-overwritten",
      true,
      xav_a64_w6_catch_fn(
        "xfn_w6e4",
        sexp(
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("bl"), "rt_b_car")
        ),
        {}
      ),
      "ret with unrestored callee-saved register(s) mask=1"
    ),
    al_list(
      "a64-neg-w6-handler-rewritten",
      true,
      xav_a64_w6_catch_fn(
        "xfn_w6e5",
        sexp(
          sexp(al_sym("add-i12"), int64_t{3}, int64_t{28}, int64_t{2}),
          sexp(al_sym("add-i"), int64_t{3}, int64_t{3}, int64_t{512}),
          sexp(al_sym("adr-lbl"), int64_t{0}, ".Lj"),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{3}, int64_t{24}),
          sexp(al_sym("bl"), "rt_b_car")
        ),
        {}
      ),
      "catch record field store outside the verified catch-enter sequence"
    ),
    al_list(
      "a64-neg-w6-record-sp-rewritten",
      true,
      xav_a64_w6_catch_fn(
        "xfn_w6e6",
        sexp(
          sexp(al_sym("sub-i"), int64_t{0}, int64_t{31}, int64_t{16}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{16}),
          sexp(al_sym("bl"), "rt_b_car")
        ),
        {}
      ),
      "forbidden store escaping TC/frame/stack pointer to memory"
    ),
    al_list(
      "a64-neg-w6-throw-above-record-sp",
      true,
      xav_a64_w6_catch_fn(
        "xfn_w6e7",
        sexp(
          sexp(al_sym("add-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("bl"), "rt_b_car"),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16})
        ),
        {}
      ),
      "potential throw outside the frame of its installed catch record"
    ),
    al_list(
      "a64-neg-w6-handler-stack-unknown",
      true,
      xav_a64_w6_catch_fn(
        "xfn_w6e8",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{5}, int64_t{28}, int64_t{208}),
          sexp(al_sym("str-x"), int64_t{5}, int64_t{28}, int64_t{208}),
          sexp(al_sym("bl"), "rt_b_car")
        ),
        {}
      ),
      "potential throw with an unknown catch handler stack"
    ),
    al_list(
      "a64-neg-w6-ret-record-installed",
      true,
      xav_a64_w6_install_then(
        "xfn_w6e9",
        sexp(
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "ret with own catch record still installed"
    ),
    al_list(
      "a64-neg-w6-tail-record-installed",
      nullptr,
      xav_a64_w6_install_then(
        "xfn_w6e10",
        sexp(
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("b"), "xfn:other")
        )
      ),
      "tail branch to xfn:other with own catch record still installed"
    ),
    al_list(
      "a64-neg-w6-unwind-tail-record-installed",
      true,
      xav_a64_w6_install_then(
        "xfn_w6e11",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{28}, int64_t{208}),
          sexp(al_sym("cbz"), int64_t{9}, "rt_unwind_return"),
          sexp(al_sym("ldr-x"), int64_t{29}, int64_t{9}, int64_t{8}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{9}, int64_t{16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{16}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{9}, int64_t{24}),
          sexp(al_sym("br"), int64_t{16})
        )
      ),
      "catch unwind tail with own catch record still installed"
    ),
    al_list(
      "a64-neg-w6-handler-stack-merge",
      true,
      xav_a64_w6_install_then(
        "xfn_w6e12",
        sexp(
          sexp(al_sym("cbz"), int64_t{3}, ".Lm"),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{208}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{16}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{208}),
          sexp(al_sym("lbl"), ".Lm"),
          sexp(al_sym("nop"))
        )
      ),
      "catch handler stack mismatch at CFG merge"
    ),
    al_list(
      "a64-neg-w6-catch-enter-reordered",
      true,
      xav_a64_dump(
        "xfn_w6e13",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6e13"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("ldr-x"), int64_t{1}, int64_t{28}, int64_t{208}),
          sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{32}),
          sexp(al_sym("add-i12"), int64_t{0}, int64_t{28}, int64_t{15}),
          sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{1952}),
          sexp(al_sym("cmp-r"), int64_t{2}, int64_t{0}),
          sexp(al_sym("bcond"), "cs", ".Lh"),
          sexp(al_sym("stp-off"), int64_t{1}, int64_t{29}, int64_t{2}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{31}),
          sexp(al_sym("adr-lbl"), int64_t{3}, ".Lh"),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{16}),
          sexp(al_sym("str-x"), int64_t{3}, int64_t{2}, int64_t{24}),
          sexp(al_sym("str-x"), int64_t{2}, int64_t{28}, int64_t{208}),
          sexp(al_sym("lbl"), ".Lh"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "catch record field store outside the verified catch-enter sequence"
    ),
    al_list(
      "a64-neg-w6-catch-enter-frameless",
      true,
      xav_a64_dump(
        "xfn_w6e14",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6e14"),
          sexp(al_sym("ldr-x"), int64_t{1}, int64_t{28}, int64_t{208}),
          sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{32}),
          sexp(al_sym("add-i12"), int64_t{0}, int64_t{28}, int64_t{15}),
          sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{1952}),
          sexp(al_sym("cmp-r"), int64_t{2}, int64_t{0}),
          sexp(al_sym("bcond"), "cs", ".Lh"),
          sexp(al_sym("stp-off"), int64_t{1}, int64_t{29}, int64_t{2}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{31}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{16}),
          sexp(al_sym("adr-lbl"), int64_t{0}, ".Lh"),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{24}),
          sexp(al_sym("str-x"), int64_t{2}, int64_t{28}, int64_t{208}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{208}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{16}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{208}),
          sexp(al_sym("lbl"), ".Lh"),
          sexp(al_sym("ret"))
        )
      ),
      "catch record installed outside an active x29 frame"
    ),
    al_list(
      "a64-neg-w6-paired-catch-enter-alias",
      true,
      xav_a64_dump(
        "xfn_w6e15",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6e15"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("ldr-x"), int64_t{1}, int64_t{28}, int64_t{208}),
          sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{32}),
          sexp(al_sym("add-i12"), int64_t{0}, int64_t{28}, int64_t{15}),
          sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{1952}),
          sexp(al_sym("cmp-r"), int64_t{2}, int64_t{0}),
          sexp(al_sym("bcond"), "cs", ".Lh"),
          sexp(al_sym("stp-off"), int64_t{1}, int64_t{29}, int64_t{2}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{31}),
          sexp(al_sym("adr-lbl"), int64_t{0}, ".Lh"),
          sexp(al_sym("stp-off"), int64_t{0}, int64_t{0}, int64_t{2}, int64_t{2}),
          sexp(al_sym("str-x"), int64_t{2}, int64_t{28}, int64_t{208}),
          sexp(al_sym("lbl"), ".Lh"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "catch record field store outside the verified catch-enter sequence"
    ),
  };
}

/// Build a framed function (32-byte locals) running `body`; used by the review fixtures.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_w6_framed(std::string fname, std::vector<AlVal> body) {
  return xav_a64_dump(
    fname,
    al_append(al_list(
      al_list(al_sym("lbl"), fname),
      sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
      sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
      sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32})
    ), al_append(body, sexp(
      sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
      sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
      sexp(al_sym("ret"))
    )))
  );
}

/// Negative W6 fixtures (independent review of the W6 hardening): register-offset index operands, static-address taint
/// laundered through stack/TC words or FP registers, and catch records re-installed while live or built from a stale top.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_w6_review_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-neg-w6-rv-ldr-rx-frame-index",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6f1",
        sexp(
          sexp(al_sym("movz"), int64_t{2}, int64_t{4}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{2}, int64_t{4096}, int64_t{1}),
          sexp(al_sym("stur-x"), int64_t{2}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{65520}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{1}, int64_t{65535}, int64_t{1}),
          sexp(al_sym("movk"), int64_t{1}, int64_t{65535}, int64_t{2}),
          sexp(al_sym("movk"), int64_t{1}, int64_t{65535}, int64_t{3}),
          sexp(al_sym("ldr-rx"), int64_t{0}, int64_t{1}, int64_t{29}, int64_t{0})
        )
      ),
      "unvalidated indirect call blr x16"
    ),
    al_list(
      "a64-neg-w6-rv-ldr-rx-tc-index",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6f2",
        sexp(
          sexp(al_sym("movz"), int64_t{2}, int64_t{4}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{2}, int64_t{4096}, int64_t{1}),
          sexp(al_sym("str-x"), int64_t{2}, int64_t{28}, int64_t{512}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{512}, int64_t{0}),
          sexp(al_sym("ldr-rx"), int64_t{0}, int64_t{1}, int64_t{28}, int64_t{0})
        )
      ),
      "unvalidated indirect call blr x16"
    ),
    al_list(
      "a64-neg-w6-rv-ldr-rx-static-index",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6f3",
        sexp(
          sexp(al_sym("adr-lbl-add"), int64_t{1}, "xstr_7", int64_t{2}),
          sexp(al_sym("movz"), int64_t{2}, int64_t{6}, int64_t{0}),
          sexp(al_sym("ldr-rx"), int64_t{0}, int64_t{2}, int64_t{1}, int64_t{0})
        )
      ),
      "unvalidated indirect call blr x16"
    ),
    al_list(
      "a64-neg-w6-rv-str-rx-frame-index",
      true,
      xav_a64_w6_framed(
        "xfn_w6f4",
        sexp(
          sexp(al_sym("movz"), int64_t{1}, int64_t{40}, int64_t{0}),
          sexp(al_sym("str-rx"), int64_t{0}, int64_t{1}, int64_t{29}, int64_t{0})
        )
      ),
      "forbidden indexed store with frame/stack/TC index x29"
    ),
    al_list(
      "a64-neg-w6-rv-str-rx-tc-index",
      true,
      xav_a64_dump(
        "xfn_w6f5",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6f5"),
          sexp(al_sym("movz"), int64_t{1}, int64_t{504}, int64_t{0}),
          sexp(al_sym("str-rx"), int64_t{0}, int64_t{1}, int64_t{28}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden indexed store with frame/stack/TC index x28"
    ),
    al_list(
      "a64-neg-w6-rv-str-rx-stack-index",
      true,
      xav_a64_w6_framed(
        "xfn_w6f6",
        sexp(
          sexp(al_sym("mov-rr"), int64_t{2}, int64_t{31}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{48}, int64_t{0}),
          sexp(al_sym("str-rw"), int64_t{0}, int64_t{1}, int64_t{2}, int64_t{0})
        )
      ),
      "forbidden indexed store with frame/stack/TC index x2"
    ),
    al_list(
      "a64-neg-w6-rv-str-rx-static-index",
      true,
      xav_a64_dump(
        "xfn_w6f7",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6f7"),
          sexp(al_sym("adr-lbl"), int64_t{1}, "xjtbl_w6"),
          sexp(al_sym("movz"), int64_t{2}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-rx"), int64_t{0}, int64_t{2}, int64_t{1}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden store through static code/data label address x1"
    ),
    al_list(
      "a64-neg-w6-rv-sa-stack-spill",
      true,
      xav_a64_w6_framed(
        "xfn_w6f8",
        sexp(
          sexp(al_sym("adr-lbl"), int64_t{1}, "xjtbl_w6"),
          sexp(al_sym("stur-x"), int64_t{1}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("ldur-x"), int64_t{2}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{0})
        )
      ),
      "forbidden store through static code/data label address x2"
    ),
    al_list(
      "a64-neg-w6-rv-sa-tc-spill",
      true,
      xav_a64_dump(
        "xfn_w6f9",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6f9"),
          sexp(al_sym("adr-lbl"), int64_t{1}, "xjtbl_w6"),
          sexp(al_sym("str-x"), int64_t{1}, int64_t{28}, int64_t{512}),
          sexp(al_sym("ldr-x"), int64_t{2}, int64_t{28}, int64_t{512}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden store through static code/data label address x2"
    ),
    al_list(
      "a64-neg-w6-rv-sa-partial-spill",
      true,
      xav_a64_w6_framed(
        "xfn_w6f10",
        sexp(
          sexp(al_sym("adr-lbl"), int64_t{1}, "xjtbl_w6"),
          sexp(al_sym("stur-x"), int64_t{1}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("stur-w"), int64_t{3}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("ldur-x"), int64_t{2}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{0})
        )
      ),
      "forbidden store through static code/data label address x2"
    ),
    al_list(
      "a64-neg-w6-rv-sa-below-sp",
      true,
      xav_a64_w6_framed(
        "xfn_w6f11",
        sexp(
          sexp(al_sym("stp-pre"), int64_t{3}, int64_t{4}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("ldp-post"), int64_t{3}, int64_t{4}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ldur-x"), int64_t{2}, int64_t{31}, int64_t{-16}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{0})
        )
      ),
      "forbidden store through static code/data label address x2"
    ),
    al_list(
      "a64-neg-w6-rv-sa-fmov",
      true,
      xav_a64_dump(
        "xfn_w6f12",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6f12"),
          sexp(al_sym("adr-lbl"), int64_t{1}, "xjtbl_w6"),
          sexp(al_sym("fmov-dx"), int64_t{0}, int64_t{1}),
          sexp(al_sym("fmov-xd"), int64_t{2}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden store through static code/data label address x2"
    ),
    al_list(
      "a64-neg-w6-rv-sa-scvtf",
      true,
      xav_a64_dump(
        "xfn_w6f13",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6f13"),
          sexp(al_sym("adr-lbl"), int64_t{1}, "xclo_w6"),
          sexp(al_sym("scvtf-dx"), int64_t{0}, int64_t{1}),
          sexp(al_sym("fadd-d"), int64_t{3}, int64_t{0}, int64_t{4}),
          sexp(al_sym("fcvtzs-xd"), int64_t{2}, int64_t{3}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden store through static code/data label address x2"
    ),
    al_list(
      "a64-neg-w6-rv-sa-fp-reload",
      true,
      xav_a64_w6_framed(
        "xfn_w6f14",
        sexp(
          sexp(al_sym("adr-lbl"), int64_t{1}, "xjtbl_w6"),
          sexp(al_sym("stur-x"), int64_t{1}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("ldur-d"), int64_t{0}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("fmov-xd"), int64_t{2}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{0})
        )
      ),
      "forbidden store through static code/data label address x2"
    ),
    al_list(
      "a64-neg-w6-rv-sa-fp-spill",
      true,
      xav_a64_w6_framed(
        "xfn_w6f21",
        sexp(
          sexp(al_sym("adr-lbl"), int64_t{1}, "xjtbl_w6"),
          sexp(al_sym("fmov-dx"), int64_t{0}, int64_t{1}),
          sexp(al_sym("stur-d"), int64_t{0}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("ldur-x"), int64_t{2}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{0})
        )
      ),
      "forbidden store through static code/data label address x2"
    ),
    al_list(
      "a64-neg-w6-rv-sa-neon-lane",
      true,
      xav_a64_dump(
        "xfn_w6f22",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6f22"),
          sexp(al_sym("adr-lbl"), int64_t{1}, "xjtbl_w6"),
          sexp(al_sym("v-dup-gpr"), al_sym("d2"), int64_t{0}, int64_t{1}),
          sexp(al_sym("v-umov-d"), int64_t{2}, int64_t{0}, int64_t{1}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden store through static code/data label address x2"
    ),
    al_list(
      "a64-neg-w6-rv-sa-spill-static-load",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6f15",
        sexp(
          sexp(al_sym("adr-lbl-add"), int64_t{1}, "xstr_7", int64_t{2}),
          sexp(al_sym("stur-x"), int64_t{1}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("ldur-x"), int64_t{2}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("ldur-x"), int64_t{0}, int64_t{2}, int64_t{6})
        )
      ),
      "unvalidated indirect call blr x16"
    ),
    al_list(
      "a64-neg-w6-rv-reinstall-initial-frame",
      true,
      xav_a64_w6_framed(
        "xfn_w6f16",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{1}, int64_t{28}, int64_t{208}),
          sexp(al_sym("cbz"), int64_t{1}, ".Li"),
          sexp(al_sym("b"), ".Lo"),
          sexp(al_sym("lbl"), ".Li"),
          sexp(al_sym("add-i12"), int64_t{2}, int64_t{28}, int64_t{2}),
          sexp(al_sym("add-i"), int64_t{2}, int64_t{2}, int64_t{512}),
          sexp(al_sym("stp-off"), int64_t{1}, int64_t{29}, int64_t{2}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{31}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{16}),
          sexp(al_sym("adr-lbl"), int64_t{0}, ".Lo"),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{24}),
          sexp(al_sym("str-x"), int64_t{2}, int64_t{28}, int64_t{208}),
          sexp(al_sym("ldr-x"), int64_t{5}, int64_t{28}, int64_t{208}),
          sexp(al_sym("add-i12"), int64_t{3}, int64_t{28}, int64_t{2}),
          sexp(al_sym("add-i"), int64_t{3}, int64_t{3}, int64_t{512}),
          sexp(al_sym("stp-off"), int64_t{5}, int64_t{29}, int64_t{3}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{31}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{3}, int64_t{16}),
          sexp(al_sym("adr-lbl"), int64_t{0}, ".Lo"),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{3}, int64_t{24}),
          sexp(al_sym("str-x"), int64_t{3}, int64_t{28}, int64_t{208}),
          sexp(al_sym("lbl"), ".Lo")
        )
      ),
      "TC initial catch frame installed while the catch top may be non-null"
    ),
    al_list(
      "a64-neg-w6-rv-reinstall-record",
      true,
      xav_a64_w6_install_then(
        "xfn_w6f17",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{5}, int64_t{28}, int64_t{208}),
          sexp(al_sym("stp-off"), int64_t{5}, int64_t{29}, int64_t{2}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{31}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{16}),
          sexp(al_sym("adr-lbl"), int64_t{0}, ".Lh"),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{24}),
          sexp(al_sym("str-x"), int64_t{2}, int64_t{28}, int64_t{208})
        )
      ),
      "forbidden store escaping TC/frame/stack pointer to memory"
    ),
    al_list(
      "a64-neg-w6-rv-record-stale-top",
      true,
      xav_a64_w6_install_then(
        "xfn_w6f18",
        sexp(
          sexp(al_sym("add-i"), int64_t{3}, int64_t{1}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{12}, int64_t{63392}, int64_t{0}),
          sexp(al_sym("add-r"), int64_t{11}, int64_t{28}, int64_t{12}),
          sexp(al_sym("cmp-r"), int64_t{3}, int64_t{11}),
          sexp(al_sym("bcond"), "cs", "rt_err_catch_depth"),
          sexp(al_sym("stp-off"), int64_t{1}, int64_t{29}, int64_t{3}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{31}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{3}, int64_t{16}),
          sexp(al_sym("adr-lbl"), int64_t{0}, ".Lh"),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{3}, int64_t{24}),
          sexp(al_sym("str-x"), int64_t{3}, int64_t{28}, int64_t{208})
        )
      ),
      "forbidden store escaping TC/frame/stack pointer to memory"
    ),
    al_list(
      "a64-neg-w6-rv-record-from-link",
      true,
      xav_a64_w6_framed(
        "xfn_w6f19",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{1}, int64_t{28}, int64_t{208}),
          sexp(al_sym("ldr-x"), int64_t{4}, int64_t{1}, int64_t{0}),
          sexp(al_sym("add-i"), int64_t{2}, int64_t{4}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{12}, int64_t{63392}, int64_t{0}),
          sexp(al_sym("add-r"), int64_t{11}, int64_t{28}, int64_t{12}),
          sexp(al_sym("cmp-r"), int64_t{2}, int64_t{11}),
          sexp(al_sym("bcond"), "cs", ".Lo"),
          sexp(al_sym("stp-off"), int64_t{1}, int64_t{29}, int64_t{2}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{31}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{16}),
          sexp(al_sym("adr-lbl"), int64_t{0}, ".Lo"),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{24}),
          sexp(al_sym("str-x"), int64_t{2}, int64_t{28}, int64_t{208}),
          sexp(al_sym("lbl"), ".Lo")
        )
      ),
      "forbidden store escaping TC/frame/stack pointer to memory"
    ),
    al_list(
      "a64-neg-w6-rv-initial-frame-after-call",
      true,
      xav_a64_w6_framed(
        "xfn_w6f20",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{1}, int64_t{28}, int64_t{208}),
          sexp(al_sym("cbz"), int64_t{1}, ".Li"),
          sexp(al_sym("b"), ".Lo"),
          sexp(al_sym("lbl"), ".Li"),
          sexp(al_sym("bl"), "rt_b_car"),
          sexp(al_sym("ldr-x"), int64_t{1}, int64_t{28}, int64_t{208}),
          sexp(al_sym("add-i12"), int64_t{2}, int64_t{28}, int64_t{2}),
          sexp(al_sym("add-i"), int64_t{2}, int64_t{2}, int64_t{512}),
          sexp(al_sym("stp-off"), int64_t{1}, int64_t{29}, int64_t{2}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{31}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{16}),
          sexp(al_sym("adr-lbl"), int64_t{0}, ".Lo"),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{24}),
          sexp(al_sym("str-x"), int64_t{2}, int64_t{28}, int64_t{208}),
          sexp(al_sym("lbl"), ".Lo")
        )
      ),
      "TC initial catch frame installed while the catch top may be non-null"
    ),
    al_list(
      "a64-neg-w6-rv-unwind-sa-gpr",
      true,
      xav_a64_w6_catch_fn(
        "xfn_w6f21",
        sexp(
          sexp(al_sym("adr-lbl"), int64_t{19}, "xjtbl_w6"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{1}, int64_t{31}),
          sexp(al_sym("bl"), "rt_b_error")
        ),
        sexp(sexp(al_sym("str-x"), int64_t{0}, int64_t{19}, int64_t{0}))
      ),
      "forbidden store through static code/data label address x19"
    ),
    al_list(
      "a64-neg-w6-rv-unwind-sa-fp",
      true,
      xav_a64_w6_catch_fn(
        "xfn_w6f22",
        sexp(
          sexp(al_sym("adr-lbl"), int64_t{0}, "xjtbl_w6"),
          sexp(al_sym("fmov-dx"), int64_t{8}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{1}, int64_t{31}),
          sexp(al_sym("bl"), "rt_b_error")
        ),
        sexp(
          sexp(al_sym("fmov-xd"), int64_t{1}, int64_t{8}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{1}, int64_t{0})
        )
      ),
      "forbidden store through static code/data label address x1"
    ),
  };
}

/// Positive W6 fixtures: real closure provenance shapes (spill/reload across a call, static closure, csel with nil,
/// TC extra argument, verified rt_tail_guard / rt_alloc_clo / rt_b_funcall uses), d8..d15 save/restore, and the
/// fused multi-value catch-return unwind tail (A8).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_w6_pos_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-pos-w6-a7-spill-reload",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6p1",
        sexp(
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{0}, int64_t{29}, int64_t{-16})
        )
      )
    ),
    al_list(
      "a64-pos-w6-a7-static-clo",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6p2",
        sexp(sexp(al_sym("adr-lbl-add"), int64_t{0}, "xclo_w6p2", int64_t{4}))
      )
    ),
    al_list(
      "a64-pos-w6-a7-csel-nil",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6p3",
        sexp(
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("csel"), int64_t{0}, int64_t{0}, int64_t{16}, "gt")
        )
      )
    ),
    al_list(
      "a64-pos-w6-a7-tc-extra-arg",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6p4",
        sexp(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{28}, int64_t{512}))
      )
    ),
    al_list(
      "a64-pos-w6-a7-call-result",
      true,
      xav_a64_w6_clo_call("xfn_w6p5", sexp(sexp(al_sym("bl"), "rt_b_car")))
    ),
    al_list(
      "a64-pos-w6-a7-tail-guard-entry",
      true,
      xav_a64_w6_tail_guard(
        "xfn_w6p6",
        sexp(sexp(al_sym("adr-lbl"), int64_t{10}, "xfn_w6sib"))
      )
    ),
    al_list(
      "a64-pos-w6-a7-tail-guard-clo",
      true,
      xav_a64_w6_tail_guard(
        "xfn_w6p7",
        sexp(
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", "rt_err_notfn"),
          sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
          sexp(al_sym("ldur-x"), int64_t{10}, int64_t{9}, int64_t{4})
        )
      )
    ),
    al_list(
      "a64-pos-w6-a7-alloc-clo",
      true,
      xav_a64_dump2(
        "xfn_w6p8",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6p8"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("adr-lbl"), int64_t{0}, "xfn_w6sib"),
          sexp(al_sym("movz"), int64_t{1}, int64_t{1}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{2}, int64_t{1}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{3}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_alloc_clo"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-w6-a7-funcall-argv",
      true,
      xav_a64_dump(
        "xfn_w6p9",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6p9"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}),
          sexp(al_sym("sub-i"), int64_t{1}, int64_t{29}, int64_t{16}),
          sexp(al_sym("bl"), "rt_b_funcall"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-w6-a6-pair-save-restore",
      true,
      xav_a64_dump(
        "xfn_w6p10",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6p10"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("stp-d-off"), int64_t{9}, int64_t{8}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("fmov-dx"), int64_t{8}, int64_t{0}),
          sexp(al_sym("fadd-d"), int64_t{9}, int64_t{8}, int64_t{8}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldp-d-off"), int64_t{9}, int64_t{8}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-w6-a6-q-save-restore",
      true,
      xav_a64_dump(
        "xfn_w6p11",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6p11"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("str-q"), int64_t{8}, int64_t{31}, int64_t{0}),
          sexp(al_sym("v-add"), al_sym("s4"), int64_t{8}, int64_t{0}, int64_t{1}),
          sexp(al_sym("v-dup-elt"), al_sym("s4"), int64_t{8}, int64_t{8}, int64_t{0}),
          sexp(al_sym("ldr-q"), int64_t{8}, int64_t{31}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-w6-rv-literal-spill-across-call",
      true,
      xav_a64_w6_framed(
        "xfn_w6p15",
        sexp(
          sexp(al_sym("adr-lbl-add"), int64_t{0}, "xstr_7", int64_t{2}),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("bl"), "rt_b_car"),
          sexp(al_sym("ldur-x"), int64_t{0}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons")
        )
      )
    ),
    al_list(
      "a64-pos-w6-rv-ldr-rx-heap",
      true,
      xav_a64_w6_clo_call(
        "xfn_w6p16",
        sexp(sexp(al_sym("ldr-rx"), int64_t{0}, int64_t{1}, int64_t{2}, int64_t{1}))
      )
    ),
    al_list(
      "a64-pos-w6-rv-static-f64-scvtf",
      true,
      xav_a64_w6_framed(
        "xfn_w6p18",
        sexp(
          sexp(al_sym("adr-lbl-add"), int64_t{0}, "xba_df64_1", int64_t{5}),
          sexp(al_sym("tst-bm"), int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("bcond"), "ne", ".Lz"),
          sexp(al_sym("sbfm"), int64_t{0}, int64_t{0}, int64_t{3}, int64_t{63}),
          sexp(al_sym("scvtf-dx"), int64_t{0}, int64_t{0}),
          sexp(al_sym("fmov-dd"), int64_t{1}, int64_t{0}),
          sexp(al_sym("lbl"), ".Lz")
        )
      )
    ),
    al_list(
      "a64-pos-w6-rv-str-rx-heap",
      true,
      xav_a64_dump(
        "xfn_w6p17",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6p17"),
          sexp(al_sym("str-rx"), int64_t{3}, int64_t{1}, int64_t{2}, int64_t{1}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-w6-catch-fn-call",
      true,
      xav_a64_w6_catch_fn("xfn_w6p13", sexp(sexp(al_sym("bl"), "rt_b_car")), {})
    ),
    al_list(
      "a64-pos-w6-catch-fn-throw",
      true,
      xav_a64_w6_catch_fn(
        "xfn_w6p14",
        sexp(
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{1}, int64_t{31}),
          sexp(al_sym("bl"), "rt_b_error")
        ),
        {}
      )
    ),
    al_list(
      "a64-pos-w6-a8-fused-mv-catch-ret",
      true,
      xav_a64_dump(
        "xfn_w6p12",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6p12"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{28}, int64_t{208}),
          sexp(al_sym("cbz"), int64_t{9}, "rt_unwind_return"),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{216}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{9}, int64_t{8}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{224}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{9}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{208}),
          sexp(al_sym("ldp-off"), int64_t{29}, int64_t{16}, int64_t{9}, int64_t{1}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{16}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{9}, int64_t{24}),
          sexp(al_sym("br"), int64_t{16})
        )
      )
    ),
    al_list(
      "a64-pos-w6-catch-enter-paired-5",
      true,
      xav_a64_dump(
        "xfn_w6p19",
        sexp(
          sexp(al_sym("lbl"), "xfn_w6p19"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{144}),
          sexp(al_sym("stp-off"), int64_t{20}, int64_t{19}, int64_t{29}, int64_t{-3}),
          sexp(al_sym("stp-off"), int64_t{22}, int64_t{21}, int64_t{29}, int64_t{-5}),
          sexp(al_sym("stp-off"), int64_t{24}, int64_t{23}, int64_t{29}, int64_t{-7}),
          sexp(al_sym("stur-x"), int64_t{25}, int64_t{29}, int64_t{-72}),
          sexp(al_sym("stp-d-off"), int64_t{9}, int64_t{8}, int64_t{29}, int64_t{-11}),
          sexp(al_sym("stp-d-off"), int64_t{11}, int64_t{10}, int64_t{29}, int64_t{-13}),
          sexp(al_sym("stp-d-off"), int64_t{13}, int64_t{12}, int64_t{29}, int64_t{-15}),
          sexp(al_sym("stp-d-off"), int64_t{15}, int64_t{14}, int64_t{29}, int64_t{-17}),
          sexp(al_sym("ldr-x"), int64_t{1}, int64_t{28}, int64_t{208}),
          sexp(al_sym("cbz"), int64_t{1}, ".Lz"),
          sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{32}),
          sexp(al_sym("add-i12"), int64_t{0}, int64_t{28}, int64_t{15}),
          sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{1952}),
          sexp(al_sym("cmp-r"), int64_t{2}, int64_t{0}),
          sexp(al_sym("bcond"), "cs", "rt_err_catch_depth"),
          sexp(al_sym("b"), ".Lg"),
          sexp(al_sym("lbl"), ".Lz"),
          sexp(al_sym("add-i12"), int64_t{2}, int64_t{28}, int64_t{2}),
          sexp(al_sym("add-i"), int64_t{2}, int64_t{2}, int64_t{512}),
          sexp(al_sym("lbl"), ".Lg"),
          sexp(al_sym("stp-off"), int64_t{1}, int64_t{29}, int64_t{2}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{31}),
          sexp(al_sym("adr-lbl"), int64_t{16}, ".Lh"),
          sexp(al_sym("stp-off"), int64_t{0}, int64_t{16}, int64_t{2}, int64_t{2}),
          sexp(al_sym("str-x"), int64_t{2}, int64_t{28}, int64_t{208}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_car"),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{208}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{16}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{208}),
          sexp(al_sym("b"), ".Ld"),
          sexp(al_sym("lbl"), ".Lh"),
          sexp(al_sym("ldp-off"), int64_t{20}, int64_t{19}, int64_t{29}, int64_t{-3}),
          sexp(al_sym("ldp-off"), int64_t{22}, int64_t{21}, int64_t{29}, int64_t{-5}),
          sexp(al_sym("ldp-off"), int64_t{24}, int64_t{23}, int64_t{29}, int64_t{-7}),
          sexp(al_sym("ldur-x"), int64_t{25}, int64_t{29}, int64_t{-72}),
          sexp(al_sym("ldp-d-off"), int64_t{9}, int64_t{8}, int64_t{29}, int64_t{-11}),
          sexp(al_sym("ldp-d-off"), int64_t{11}, int64_t{10}, int64_t{29}, int64_t{-13}),
          sexp(al_sym("ldp-d-off"), int64_t{13}, int64_t{12}, int64_t{29}, int64_t{-15}),
          sexp(al_sym("ldp-d-off"), int64_t{15}, int64_t{14}, int64_t{29}, int64_t{-17}),
          sexp(al_sym("lbl"), ".Ld"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-vec-sub-bitwise-ishld",
      true,
      xav_a64_dump(
        "xfn_w7p1",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7p1"),
          sexp(al_sym("v-sub"), al_sym("d2"), int64_t{0}, int64_t{1}, int64_t{2}),
          sexp(al_sym("v-fsub"), al_sym("d2"), int64_t{3}, int64_t{0}, int64_t{1}),
          sexp(al_sym("v-fsub"), al_sym("s4"), int64_t{4}, int64_t{2}, int64_t{3}),
          sexp(al_sym("v-and"), al_sym("b16"), int64_t{5}, int64_t{0}, int64_t{1}),
          sexp(al_sym("v-eor"), al_sym("b16"), int64_t{6}, int64_t{5}, int64_t{2}),
          sexp(al_sym("v-eor"), int64_t{7}, int64_t{6}, int64_t{3}),
          sexp(al_sym("dmb-ishld")),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-vec-sub-d8-save-restore",
      true,
      xav_a64_dump(
        "xfn_w7p2",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7p2"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("str-q"), int64_t{8}, int64_t{31}, int64_t{0}),
          sexp(al_sym("v-fsub"), al_sym("d2"), int64_t{8}, int64_t{0}, int64_t{1}),
          sexp(al_sym("v-eor"), int64_t{8}, int64_t{8}, int64_t{2}),
          sexp(al_sym("ldr-q"), int64_t{8}, int64_t{31}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
  };
}

/// Negative AArch64 MIR fixtures for v-sub/v-fsub/v-and/v-eor operand validation, d8..d15 saves, and fsa-m taint.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_vec_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-neg-v-fsub-bad-arr",
      nullptr,
      xav_a64_dump(
        "xfn_w7n1",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7n1"),
          sexp(al_sym("v-fsub"), al_sym("b16"), int64_t{0}, int64_t{1}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "invalid NEON 3-reg"
    ),
    al_list(
      "a64-neg-v-and-bad-arr",
      nullptr,
      xav_a64_dump(
        "xfn_w7n2",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7n2"),
          sexp(al_sym("v-and"), al_sym("s4"), int64_t{0}, int64_t{1}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "invalid NEON 3-reg"
    ),
    al_list(
      "a64-neg-v-eor-bad-arr",
      nullptr,
      xav_a64_dump(
        "xfn_w7n3",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7n3"),
          sexp(al_sym("v-eor"), al_sym("d2"), int64_t{0}, int64_t{1}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "invalid NEON v-eor"
    ),
    al_list(
      "a64-neg-v-eor-4arg-bad-reg",
      nullptr,
      xav_a64_dump(
        "xfn_w7n4",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7n4"),
          sexp(al_sym("v-eor"), int64_t{32}, int64_t{0}, int64_t{1}),
          sexp(al_sym("ret"))
        )
      ),
      "invalid NEON v-eor"
    ),
    al_list(
      "a64-neg-v-sub-bad-reg",
      nullptr,
      xav_a64_dump(
        "xfn_w7n5",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7n5"),
          sexp(al_sym("v-sub"), al_sym("d2"), int64_t{32}, int64_t{0}, int64_t{1}),
          sexp(al_sym("ret"))
        )
      ),
      "invalid NEON 3-reg"
    ),
    al_list(
      "a64-neg-v-fsub-d8-clobber",
      nullptr,
      xav_a64_dump(
        "xfn_w7n6",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7n6"),
          sexp(al_sym("v-fsub"), al_sym("d2"), int64_t{8}, int64_t{0}, int64_t{1}),
          sexp(al_sym("ret"))
        )
      ),
      "callee-saved"
    ),
    al_list(
      "a64-neg-v-sub-d9-clobber",
      nullptr,
      xav_a64_dump(
        "xfn_w7n7",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7n7"),
          sexp(al_sym("v-sub"), al_sym("s4"), int64_t{9}, int64_t{0}, int64_t{1}),
          sexp(al_sym("ret"))
        )
      ),
      "callee-saved"
    ),
    al_list(
      "a64-neg-v-and-d10-clobber",
      nullptr,
      xav_a64_dump(
        "xfn_w7n8",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7n8"),
          sexp(al_sym("v-and"), al_sym("b16"), int64_t{10}, int64_t{0}, int64_t{1}),
          sexp(al_sym("ret"))
        )
      ),
      "callee-saved"
    ),
    al_list(
      "a64-neg-v-eor-5arg-d11-clobber",
      nullptr,
      xav_a64_dump(
        "xfn_w7n9",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7n9"),
          sexp(al_sym("v-eor"), al_sym("b16"), int64_t{11}, int64_t{0}, int64_t{1}),
          sexp(al_sym("ret"))
        )
      ),
      "callee-saved"
    ),
    al_list(
      "a64-neg-v-eor-4arg-d12-clobber",
      nullptr,
      xav_a64_dump(
        "xfn_w7n10",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7n10"),
          sexp(al_sym("v-eor"), int64_t{12}, int64_t{0}, int64_t{1}),
          sexp(al_sym("ret"))
        )
      ),
      "callee-saved"
    ),
    al_list(
      "a64-neg-v-eor-4arg-fsa-launder",
      nullptr,
      xav_a64_dump(
        "xfn_w7n11",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7n11"),
          sexp(al_sym("adr-lbl"), int64_t{0}, "xglb_secret"),
          sexp(al_sym("fmov-dx"), int64_t{0}, int64_t{0}),
          sexp(al_sym("v-eor"), int64_t{1}, int64_t{0}, int64_t{2}),
          sexp(al_sym("fmov-xd"), int64_t{3}, int64_t{1}),
          sexp(al_sym("str-x"), int64_t{4}, int64_t{3}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "static code/data label"
    ),
  };
}

/// Negative W7-4 fixtures (W6-A open R3): the sandbox fuel word [x28 + 328] takes only the compiler fuel tick (the
/// current fuel minus a positive immediate, stored right after its subs-i and right before its b.lt trap), so guest
/// code can neither reset nor raise its own budget nor run it past zero into a signed wraparound.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_w7_fuel_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-neg-w7-fuel-const-reset",
      nullptr,
      xav_a64_dump(
        "xfn_w7a1",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7a1"),
          sexp(al_sym("movz"), int64_t{16}, int64_t{1000}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("ret"))
        )
      ),
      "sandbox fuel [x28 + 328]"
    ),
    al_list(
      "a64-neg-w7-fuel-increment",
      nullptr,
      xav_a64_dump(
        "xfn_w7a2",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7a2"),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("add-i"), int64_t{16}, int64_t{16}, int64_t{1000}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("ret"))
        )
      ),
      "sandbox fuel [x28 + 328]"
    ),
    al_list(
      "a64-neg-w7-fuel-noop-store",
      nullptr,
      xav_a64_dump(
        "xfn_w7a3",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7a3"),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("ret"))
        )
      ),
      "sandbox fuel [x28 + 328]"
    ),
    al_list(
      "a64-neg-w7-fuel-fp-store",
      nullptr,
      xav_a64_dump(
        "xfn_w7a4",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7a4"),
          sexp(al_sym("str-d"), int64_t{0}, int64_t{28}, int64_t{328}),
          sexp(al_sym("ret"))
        )
      ),
      "sandbox fuel [x28 + 328]"
    ),
    al_list(
      "a64-neg-w7-fuel-two-copies",
      nullptr,
      xav_a64_dump(
        "xfn_w7a5",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7a5"),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("ldr-x"), int64_t{17}, int64_t{28}, int64_t{328}),
          sexp(al_sym("subs-i"), int64_t{16}, int64_t{16}, int64_t{100}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("bcond"), "lt", "rt_sandbox_fuel_err"),
          sexp(al_sym("subs-i"), int64_t{17}, int64_t{17}, int64_t{1}),
          sexp(al_sym("str-x"), int64_t{17}, int64_t{28}, int64_t{328}),
          sexp(al_sym("bcond"), "lt", "rt_sandbox_fuel_err"),
          sexp(al_sym("ret"))
        )
      ),
      "sandbox fuel [x28 + 328]"
    ),
    al_list(
      "a64-neg-w7-fuel-tc-alias-store",
      nullptr,
      xav_a64_dump(
        "xfn_w7a6",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7a6"),
          sexp(al_sym("add-i"), int64_t{1}, int64_t{28}, int64_t{328}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{1000}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{1}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "sandbox fuel [x28 + 328]"
    ),
    al_list(
      "a64-neg-w7-fuel-sub-zero",
      nullptr,
      xav_a64_dump(
        "xfn_w7a7",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7a7"),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("subs-i"), int64_t{16}, int64_t{16}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("ret"))
        )
      ),
      "sandbox fuel [x28 + 328]"
    ),
    al_list(
      "a64-neg-w7-fuel-stale-across-bl",
      nullptr,
      xav_a64_dump(
        "xfn_w7a8",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7a8"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("stur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("ldr-x"), int64_t{19}, int64_t{28}, int64_t{328}),
          sexp(al_sym("subs-i"), int64_t{19}, int64_t{19}, int64_t{1}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("str-x"), int64_t{19}, int64_t{28}, int64_t{328}),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "sandbox fuel [x28 + 328]"
    ),
    al_list(
      "a64-neg-w7-fuel-pair-store",
      nullptr,
      xav_a64_dump(
        "xfn_w7a9",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7a9"),
          sexp(al_sym("stp-off"), int64_t{0}, int64_t{1}, int64_t{28}, int64_t{41}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden write to private TC slot [x28 + 328]"
    ),
    al_list(
      "a64-neg-w7-fuel-merge-forged",
      nullptr,
      xav_a64_dump(
        "xfn_w7a10",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7a10"),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("cbz"), int64_t{0}, ".Lw7f"),
          sexp(al_sym("movz"), int64_t{16}, int64_t{9}, int64_t{0}),
          sexp(al_sym("lbl"), ".Lw7f"),
          sexp(al_sym("subs-i"), int64_t{16}, int64_t{16}, int64_t{1}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("bcond"), "lt", "rt_sandbox_fuel_err"),
          sexp(al_sym("ret"))
        )
      ),
      "sandbox fuel [x28 + 328]"
    ),
    al_list(
      "a64-neg-w7-fuel-sub-reg",
      nullptr,
      xav_a64_dump(
        "xfn_w7a11",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7a11"),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("sub-r"), int64_t{16}, int64_t{16}, int64_t{1}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("ret"))
        )
      ),
      "sandbox fuel [x28 + 328]"
    ),
    al_list(
      "a64-neg-w7-fuel-fd-loop-wrap",
      nullptr,
      xav_a64_dump(
        "xfn_w7a12",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7a12"),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("lbl"), ".Lw7l"),
          sexp(al_sym("subs-i"), int64_t{16}, int64_t{16}, int64_t{4095}),
          sexp(al_sym("cbnz"), int64_t{0}, ".Lw7l"),
          sexp(al_sym("subs-i"), int64_t{16}, int64_t{16}, int64_t{1}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("bcond"), "lt", "rt_sandbox_fuel_err"),
          sexp(al_sym("ret"))
        )
      ),
      "sandbox fuel [x28 + 328] written"
    ),
    al_list(
      "a64-neg-w7-fuel-store-no-trap",
      nullptr,
      xav_a64_dump(
        "xfn_w7a13",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7a13"),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("subs-i"), int64_t{16}, int64_t{16}, int64_t{4095}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("ret"))
        )
      ),
      "not directly followed by the b.lt"
    ),
    al_list(
      "a64-neg-w7-fuel-trap-bogus-label",
      nullptr,
      xav_a64_dump(
        "xfn_w7a14",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7a14"),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("subs-i"), int64_t{16}, int64_t{16}, int64_t{1}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("bcond"), "lt", ".Lw7n"),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Lw7n"),
          sexp(al_sym("ret"))
        )
      ),
      "not directly followed by the b.lt"
    ),
    al_list(
      "a64-neg-w7-fuel-sub-not-adjacent",
      nullptr,
      xav_a64_dump(
        "xfn_w7a15",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7a15"),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("subs-i"), int64_t{16}, int64_t{16}, int64_t{1}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("bcond"), "lt", "rt_sandbox_fuel_err"),
          sexp(al_sym("ret"))
        )
      ),
      "not directly after the subs-i"
    ),
    al_list(
      "a64-neg-w7-fuel-sub-no-flags",
      nullptr,
      xav_a64_dump(
        "xfn_w7a16",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7a16"),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("sub-i"), int64_t{16}, int64_t{16}, int64_t{1}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("bcond"), "lt", "rt_sandbox_fuel_err"),
          sexp(al_sym("ret"))
        )
      ),
      "sandbox fuel [x28 + 328] written"
    ),
    al_list(
      "a64-neg-w7-fuel-trap-not-lt",
      nullptr,
      xav_a64_dump(
        "xfn_w7a17",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7a17"),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("subs-i"), int64_t{16}, int64_t{16}, int64_t{1}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("bcond"), "le", "rt_sandbox_fuel_err"),
          sexp(al_sym("ret"))
        )
      ),
      "not directly followed by the b.lt"
    ),
  };
}

/// Negative W7-4 fixtures (closure environments, the AArch64 X8 port): a function that reads x9 on entry (its closure
/// environment, an inter-procedural summary) is never entered by a direct, conditional or rt_tail_guard transfer with a
/// forged x9 (since W9-3 such a transfer is refused unless it is the reader's own, keeping its entry x9).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_w7_env_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-neg-w7-env-direct-tail",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_w7e20",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_w7e20"),
              sexp(al_sym("movz"), int64_t{9}, int64_t{4096}, int64_t{0}),
              sexp(al_sym("b"), "xfn_lam_w7e20")
            )
          ),
          al_list(
            "xfn_lam_w7e20",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_lam_w7e20"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
              sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
              sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
              sexp(al_sym("bcond"), "ne", ".Lx"),
              sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
              sexp(al_sym("ldur-x"), int64_t{16}, int64_t{0}, int64_t{4}),
              sexp(al_sym("blr"), int64_t{16}),
              sexp(al_sym("lbl"), ".Lx"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          )
        )
      ),
      "reads x9 as its closure environment"
    ),
    al_list(
      "a64-neg-w7-env-direct-call",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_w7e21",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_w7e21"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("add-i"), int64_t{9}, int64_t{0}, int64_t{64}),
              sexp(al_sym("bl"), "xfn_lam_w7e21"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          ),
          al_list(
            "xfn_lam_w7e21",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_lam_w7e21"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
              sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
              sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
              sexp(al_sym("bcond"), "ne", ".Lx"),
              sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
              sexp(al_sym("ldur-x"), int64_t{16}, int64_t{0}, int64_t{4}),
              sexp(al_sym("blr"), int64_t{16}),
              sexp(al_sym("lbl"), ".Lx"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          )
        )
      ),
      "reads x9 as its closure environment"
    ),
    al_list(
      "a64-neg-w7-env-cond-tail",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_w7e22",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_w7e22"),
              sexp(al_sym("movz"), int64_t{9}, int64_t{4096}, int64_t{0}),
              sexp(al_sym("cbz"), int64_t{0}, "xfn_lam_w7e22"),
              sexp(al_sym("ret"))
            )
          ),
          al_list(
            "xfn_lam_w7e22",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_lam_w7e22"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
              sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
              sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
              sexp(al_sym("bcond"), "ne", ".Lx"),
              sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
              sexp(al_sym("ldur-x"), int64_t{16}, int64_t{0}, int64_t{4}),
              sexp(al_sym("blr"), int64_t{16}),
              sexp(al_sym("lbl"), ".Lx"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          )
        )
      ),
      "reads x9 as its closure environment"
    ),
    al_list(
      "a64-neg-w7-env-tailguard-entry",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_w7e23",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_w7e23"),
              sexp(al_sym("movz"), int64_t{9}, int64_t{4096}, int64_t{0}),
              sexp(al_sym("adr-lbl"), int64_t{10}, "xfn_lam_w7e23"),
              sexp(al_sym("movz"), int64_t{11}, int64_t{1}, int64_t{0}),
              sexp(al_sym("b"), "rt_tail_guard")
            )
          ),
          al_list(
            "xfn_lam_w7e23",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_lam_w7e23"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
              sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
              sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
              sexp(al_sym("bcond"), "ne", ".Lx"),
              sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
              sexp(al_sym("ldur-x"), int64_t{16}, int64_t{0}, int64_t{4}),
              sexp(al_sym("blr"), int64_t{16}),
              sexp(al_sym("lbl"), ".Lx"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          )
        )
      ),
      "rt_tail_guard target x10"
    ),
    al_list(
      "a64-neg-w7-env-forward",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_w7e24",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_w7e24"),
              sexp(al_sym("movz"), int64_t{9}, int64_t{4096}, int64_t{0}),
              sexp(al_sym("b"), "xfn_w7e24f")
            )
          ),
          al_list(
            "xfn_w7e24f",
            int64_t{0},
            int64_t{32},
            true,
            sexp(sexp(al_sym("lbl"), "xfn_w7e24f"), sexp(al_sym("b"), "xfn_lam_w7e24"))
          ),
          al_list(
            "xfn_lam_w7e24",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_lam_w7e24"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
              sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
              sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
              sexp(al_sym("bcond"), "ne", ".Lx"),
              sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
              sexp(al_sym("ldur-x"), int64_t{16}, int64_t{0}, int64_t{4}),
              sexp(al_sym("blr"), int64_t{16}),
              sexp(al_sym("lbl"), ".Lx"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          )
        )
      ),
      "reads x9 as its closure environment"
    ),
    al_list(
      "a64-neg-w7-env-spill-reload-read",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_w7e25",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_w7e25"),
              sexp(al_sym("movz"), int64_t{9}, int64_t{4096}, int64_t{0}),
              sexp(al_sym("b"), "xfn_lam_w7e25")
            )
          ),
          al_list(
            "xfn_lam_w7e25",
            int64_t{0},
            int64_t{48},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_lam_w7e25"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
              sexp(al_sym("stur-x"), int64_t{9}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("ldur-x"), int64_t{9}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          )
        )
      ),
      "reads x9 as its closure environment"
    ),
    al_list(
      "a64-neg-w7-env-spill-w-read",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_w7e26",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_w7e26"),
              sexp(al_sym("movz"), int64_t{9}, int64_t{4096}, int64_t{0}),
              sexp(al_sym("b"), "xfn_lam_w7e26")
            )
          ),
          al_list(
            "xfn_lam_w7e26",
            int64_t{0},
            int64_t{48},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_lam_w7e26"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
              sexp(al_sym("stur-x"), int64_t{9}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("ldur-w"), int64_t{0}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("ldur-x"), int64_t{9}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          )
        )
      ),
      "reads x9 as its closure environment"
    ),
    al_list(
      "a64-neg-w7-env-spill-alias-read",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_w7e27",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_w7e27"),
              sexp(al_sym("movz"), int64_t{9}, int64_t{4096}, int64_t{0}),
              sexp(al_sym("b"), "xfn_lam_w7e27")
            )
          ),
          al_list(
            "xfn_lam_w7e27",
            int64_t{0},
            int64_t{48},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_lam_w7e27"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
              sexp(al_sym("sub-i"), int64_t{1}, int64_t{29}, int64_t{16}),
              sexp(al_sym("stur-x"), int64_t{9}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("ldr-x"), int64_t{0}, int64_t{1}, int64_t{0}),
              sexp(al_sym("ldur-x"), int64_t{9}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          )
        )
      ),
      "reads x9 as its closure environment"
    ),
    al_list(
      "a64-neg-w7-env-spill-tailguard",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_w7e28",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_w7e28"),
              sexp(al_sym("movz"), int64_t{9}, int64_t{4096}, int64_t{0}),
              sexp(al_sym("b"), "xfn_w7e28_fwd")
            )
          ),
          al_list(
            "xfn_w7e28_fwd",
            int64_t{0},
            int64_t{48},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_w7e28_fwd"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
              sexp(al_sym("adr-lbl"), int64_t{10}, "xfn_lam_w7e28"),
              sexp(al_sym("stur-x"), int64_t{9}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("ldur-x"), int64_t{9}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("movz"), int64_t{11}, int64_t{1}, int64_t{0}),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("b"), "rt_tail_guard")
            )
          ),
          al_list(
            "xfn_lam_w7e28",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_lam_w7e28"),
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
              sexp(al_sym("ret"))
            )
          )
        )
      ),
      "reads x9 as its closure environment"
    ),
  };
}

/// Positive W7-4 fixtures: the compiler fuel tick at an entry, at a loop header, through a copy and through an exact
/// TC pointer copy, and closure bodies re-entering themselves with their unmodified entry x9 (Tier A and Tier B).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_w7_fuel_pos_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-pos-w7-fuel-entry-tick",
      true,
      xav_a64_dump(
        "xfn_w7ap1",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7ap1"),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("subs-i"), int64_t{16}, int64_t{16}, int64_t{1}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("bcond"), "lt", "rt_sandbox_fuel_err"),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-w7-fuel-loop-tick",
      true,
      xav_a64_dump(
        "xfn_w7ap2",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7ap2"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("lbl"), ".Lw7h"),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("subs-i"), int64_t{16}, int64_t{16}, int64_t{1}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("bcond"), "lt", "rt_sandbox_fuel_err"),
          sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{8}),
          sexp(al_sym("cmp-i"), int64_t{0}, int64_t{80}),
          sexp(al_sym("bcond"), "lt", ".Lw7h"),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-w7-fuel-copy-tick",
      true,
      xav_a64_dump(
        "xfn_w7ap3",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7ap3"),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("mov-rr"), int64_t{17}, int64_t{16}),
          sexp(al_sym("subs-i"), int64_t{17}, int64_t{17}, int64_t{4}),
          sexp(al_sym("str-x"), int64_t{17}, int64_t{28}, int64_t{328}),
          sexp(al_sym("bcond"), "lt", "rt_sandbox_fuel_err"),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-w7-fuel-tc-alias-tick",
      true,
      xav_a64_dump(
        "xfn_w7ap4",
        sexp(
          sexp(al_sym("lbl"), "xfn_w7ap4"),
          sexp(al_sym("add-i"), int64_t{1}, int64_t{28}, int64_t{320}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{1}, int64_t{8}),
          sexp(al_sym("subs-i"), int64_t{16}, int64_t{16}, int64_t{1}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{1}, int64_t{8}),
          sexp(al_sym("bcond"), "lt", "rt_sandbox_fuel_err"),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-w7-env-self-tail",
      true,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_lam_w7ap5",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_lam_w7ap5"),
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
              sexp(al_sym("cbz"), int64_t{0}, ".Lq"),
              sexp(al_sym("b"), "xfn_lam_w7ap5"),
              sexp(al_sym("lbl"), ".Lq"),
              sexp(al_sym("ret"))
            )
          )
        )
      )
    ),
    al_list(
      "a64-pos-w9-env-self-call",
      true,
      xav_a64_w87_call(
        "xfn_w7ap6",
        sexp(
          sexp(al_sym("adr-lbl"), int64_t{0}, "xfn_lam_w7ap6"),
          sexp(al_sym("movz"), int64_t{1}, int64_t{8}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{2}, int64_t{1}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{3}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_alloc_clo")
        ),
        std::vector<AlVal>{
          al_list(
            "xfn_lam_w7ap6",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_lam_w7ap6"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
              sexp(al_sym("cbz"), int64_t{0}, ".Lq"),
              sexp(al_sym("bl"), "xfn_lam_w7ap6"),
              sexp(al_sym("lbl"), ".Lq"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          ),
        }
      )
    ),
    al_list(
      "a64-pos-w7-env-spill-slowpath",
      true,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_w7ap7",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_w7ap7"),
              sexp(al_sym("movz"), int64_t{9}, int64_t{4096}, int64_t{0}),
              sexp(al_sym("b"), "xfn_w7ap7_callee")
            )
          ),
          al_list(
            "xfn_w7ap7_callee",
            int64_t{0},
            int64_t{48},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_w7ap7_callee"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
              sexp(al_sym("stur-x"), int64_t{9}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("movz"), int64_t{0}, int64_t{24}, int64_t{0}),
              sexp(al_sym("bl"), "rt_alloc"),
              sexp(al_sym("ldur-x"), int64_t{9}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          )
        )
      )
    ),
  };
}

/// Negative W8-1 fixtures: a blr / br / rt_tail_guard closure transfer passes the very closure its code word came from
/// as the environment x9 (two guarded closures, a swapped or stale environment), a root entrypoint never reads x9, and
/// a cold fuel trap stub only calls or branches to rt_sandbox_fuel_err.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_w8_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-neg-w8-mixed-blr",
      nullptr,
      xav_a64_dump(
        "xfn_w8a1",
        sexp(
          sexp(al_sym("lbl"), "xfn_w8a1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{1}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("ldur-x"), int64_t{16}, int64_t{0}, int64_t{4}),
          sexp(al_sym("mov-rr"), int64_t{9}, int64_t{1}),
          sexp(al_sym("blr"), int64_t{16}),
          sexp(al_sym("lbl"), ".Lx"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "mixed closure code word and environment"
    ),
    al_list(
      "a64-neg-w8-mixed-br",
      nullptr,
      xav_a64_dump(
        "xfn_w8a2",
        sexp(
          sexp(al_sym("lbl"), "xfn_w8a2"),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{1}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("ldur-x"), int64_t{16}, int64_t{0}, int64_t{4}),
          sexp(al_sym("mov-rr"), int64_t{9}, int64_t{1}),
          sexp(al_sym("br"), int64_t{16}),
          sexp(al_sym("lbl"), ".Lx"),
          sexp(al_sym("ret"))
        )
      ),
      "mixed closure code word and environment"
    ),
    al_list(
      "a64-neg-w8-mixed-tailguard",
      nullptr,
      xav_a64_dump(
        "xfn_w8a3",
        sexp(
          sexp(al_sym("lbl"), "xfn_w8a3"),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{1}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("ldur-x"), int64_t{10}, int64_t{0}, int64_t{4}),
          sexp(al_sym("mov-rr"), int64_t{9}, int64_t{1}),
          sexp(al_sym("movz"), int64_t{11}, int64_t{1}, int64_t{0}),
          sexp(al_sym("b"), "rt_tail_guard"),
          sexp(al_sym("lbl"), ".Lx"),
          sexp(al_sym("ret"))
        )
      ),
      "rt_tail_guard through x10 with the code word of a guarded closure other than the closure environment x9"
    ),
    al_list(
      "a64-neg-w8-env-swap-after-load",
      nullptr,
      xav_a64_dump(
        "xfn_w8a4",
        sexp(
          sexp(al_sym("lbl"), "xfn_w8a4"),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{1}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
          sexp(al_sym("ldur-x"), int64_t{16}, int64_t{9}, int64_t{4}),
          sexp(al_sym("mov-rr"), int64_t{9}, int64_t{1}),
          sexp(al_sym("br"), int64_t{16}),
          sexp(al_sym("lbl"), ".Lx"),
          sexp(al_sym("ret"))
        )
      ),
      "mixed closure code word and environment"
    ),
    al_list(
      "a64-neg-w8-stale-env-copy",
      nullptr,
      xav_a64_dump(
        "xfn_w8a5",
        sexp(
          sexp(al_sym("lbl"), "xfn_w8a5"),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{1}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{2}, int64_t{9}),
          sexp(al_sym("mov-rr"), int64_t{9}, int64_t{1}),
          sexp(al_sym("ldur-x"), int64_t{16}, int64_t{2}, int64_t{4}),
          sexp(al_sym("br"), int64_t{16}),
          sexp(al_sym("lbl"), ".Lx"),
          sexp(al_sym("ret"))
        )
      ),
      "mixed closure code word and environment"
    ),
    al_list(
      "a64-neg-w8-root-reads-x9",
      nullptr,
      xav_a64_dump(
        "xfn_w8a6",
        sexp(
          sexp(al_sym("lbl"), "xfn_w8a6"),
          sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
          sexp(al_sym("ret"))
        )
      ),
      "root entrypoint reads x9 as its closure environment"
    ),
    al_list(
      "a64-neg-w8-root-forward",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_w8a7",
            int64_t{0},
            int64_t{32},
            true,
            sexp(sexp(al_sym("lbl"), "xfn_w8a7"), sexp(al_sym("b"), "xfn_lam_w8a7"))
          ),
          al_list(
            "xfn_lam_w8a7",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_lam_w8a7"),
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
              sexp(al_sym("ret"))
            )
          )
        )
      ),
      "xfn_w8a7@1: function xfn_lam_w8a7 reads x9 as its closure environment but is entered directly"
    ),
    al_list(
      "a64-neg-w8-root-top-init",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn___air_top_init",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn___air_top_init"),
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
              sexp(al_sym("ret"))
            )
          ),
          al_list(
            "xfn_w8a8",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_w8a8"),
              sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
              sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
              sexp(al_sym("bcond"), "ne", ".Lx"),
              sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
              sexp(al_sym("b"), "xfn___air_top_init"),
              sexp(al_sym("lbl"), ".Lx"),
              sexp(al_sym("ret"))
            )
          )
        )
      ),
      "root entrypoint reads x9 as its closure environment"
    ),
    al_list(
      "a64-neg-w8-fuel-stub-branch-back",
      nullptr,
      xav_a64_dump(
        "xfn_w8a9",
        sexp(
          sexp(al_sym("lbl"), "xfn_w8a9"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("lbl"), ".Lw8h"),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("subs-i"), int64_t{16}, int64_t{16}, int64_t{1}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("bcond"), "lt", ".Lsbf_w8"),
          sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{8}),
          sexp(al_sym("cmp-i"), int64_t{0}, int64_t{80}),
          sexp(al_sym("bcond"), "lt", ".Lw8h"),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Lsbf_w8"),
          sexp(al_sym("b"), ".Lw8h")
        )
      ),
      "not directly followed by the b.lt"
    ),
    al_list(
      "a64-neg-w8-fuel-stub-cond-back",
      nullptr,
      xav_a64_dump(
        "xfn_w8a10",
        sexp(
          sexp(al_sym("lbl"), "xfn_w8a10"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("lbl"), ".Lw8h"),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("subs-i"), int64_t{16}, int64_t{16}, int64_t{1}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("bcond"), "lt", ".Lsbf_w8"),
          sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{8}),
          sexp(al_sym("cmp-i"), int64_t{0}, int64_t{80}),
          sexp(al_sym("bcond"), "lt", ".Lw8h"),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Lsbf_w8"),
          sexp(al_sym("cbz"), int64_t{0}, ".Lw8h"),
          sexp(al_sym("bl"), "rt_sandbox_fuel_err"),
          sexp(al_sym("brk"), int64_t{0})
        )
      ),
      "not directly followed by the b.lt"
    ),
  };
}

/// Negative W8-1 review R2 fixtures: a closure body that branches back to its entry with a forged x9, environment
/// readers without a verified producer (a dead lambda stub, a reader-only cycle), csel or a CFG join putting another
/// guarded closure in x9, and a cold fuel trap stub behind two labels.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_w8r2_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-neg-w8-self-branch-env",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_w8a11",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_w8a11"),
              sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
              sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
              sexp(al_sym("bcond"), "ne", ".Lx"),
              sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
              sexp(al_sym("ldur-x"), int64_t{16}, int64_t{0}, int64_t{4}),
              sexp(al_sym("br"), int64_t{16}),
              sexp(al_sym("lbl"), ".Lx"),
              sexp(al_sym("ret"))
            )
          ),
          al_list(
            "xfn_w8a11f",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_w8a11f"),
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
              sexp(al_sym("cbz"), int64_t{0}, ".Lq"),
              sexp(al_sym("movz"), int64_t{9}, int64_t{4096}, int64_t{0}),
              sexp(al_sym("b"), "xfn_w8a11f"),
              sexp(al_sym("lbl"), ".Lq"),
              sexp(al_sym("ret"))
            )
          )
        )
      ),
      "branch back to the entry of a function that reads x9"
    ),
    al_list(
      "a64-neg-w8-dead-lambda-stub",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_w8a12",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_w8a12"),
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
              sexp(al_sym("ret"))
            )
          ),
          al_list(
            "xfn_lam_w8a12",
            int64_t{0},
            int64_t{32},
            true,
            sexp(sexp(al_sym("lbl"), "xfn_lam_w8a12"), sexp(al_sym("b"), "xfn_w8a12"))
          )
        )
      ),
      "root entrypoint reads x9 as its closure environment"
    ),
    al_list(
      "a64-neg-w8-mutual-recursion",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_w8a13a",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_w8a13a"),
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
              sexp(al_sym("adr-lbl"), int64_t{1}, "xfn_w8a13b"),
              sexp(al_sym("ret"))
            )
          ),
          al_list(
            "xfn_w8a13b",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_w8a13b"),
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
              sexp(al_sym("adr-lbl"), int64_t{1}, "xfn_w8a13a"),
              sexp(al_sym("ret"))
            )
          )
        )
      ),
      "root entrypoint reads x9 as its closure environment"
    ),
    al_list(
      "a64-neg-w8-csel-env",
      nullptr,
      xav_a64_dump(
        "xfn_w8a14",
        sexp(
          sexp(al_sym("lbl"), "xfn_w8a14"),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{1}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
          sexp(al_sym("ldur-x"), int64_t{16}, int64_t{9}, int64_t{4}),
          sexp(al_sym("cmp-i"), int64_t{2}, int64_t{0}),
          sexp(al_sym("csel"), int64_t{9}, int64_t{0}, int64_t{1}, "eq"),
          sexp(al_sym("br"), int64_t{16}),
          sexp(al_sym("lbl"), ".Lx"),
          sexp(al_sym("ret"))
        )
      ),
      "closure environment"
    ),
    al_list(
      "a64-neg-w8-merge-env",
      nullptr,
      xav_a64_dump(
        "xfn_w8a15",
        sexp(
          sexp(al_sym("lbl"), "xfn_w8a15"),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{1}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("cbz"), int64_t{2}, ".La"),
          sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
          sexp(al_sym("b"), ".Lb"),
          sexp(al_sym("lbl"), ".La"),
          sexp(al_sym("mov-rr"), int64_t{9}, int64_t{1}),
          sexp(al_sym("lbl"), ".Lb"),
          sexp(al_sym("ldur-x"), int64_t{16}, int64_t{0}, int64_t{4}),
          sexp(al_sym("br"), int64_t{16}),
          sexp(al_sym("lbl"), ".Lx"),
          sexp(al_sym("ret"))
        )
      ),
      "mixed closure code word and environment"
    ),
    al_list(
      "a64-neg-w8-fuel-stub-label-chain",
      nullptr,
      xav_a64_dump(
        "xfn_w8a16",
        sexp(
          sexp(al_sym("lbl"), "xfn_w8a16"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("lbl"), ".Lw8h"),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("subs-i"), int64_t{16}, int64_t{16}, int64_t{1}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{328}),
          sexp(al_sym("bcond"), "lt", ".Lsbf_w8"),
          sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{8}),
          sexp(al_sym("cmp-i"), int64_t{0}, int64_t{80}),
          sexp(al_sym("bcond"), "lt", ".Lw8h"),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Lsbf_w8"),
          sexp(al_sym("lbl"), ".Lsbf2_w8"),
          sexp(al_sym("b"), ".Lw8h")
        )
      ),
      "not directly followed by the b.lt"
    ),
  };
}

/// Positive W8-1 fixtures: closure transfers whose environment x9 is the closure the code word came from (copied
/// before the load, loaded through x9 itself, one of two guarded closures, through rt_tail_guard), and a dead closure
/// body that reads x9 (no root entrypoint).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_w8_pos_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-pos-w8-copy-then-load",
      true,
      xav_a64_dump(
        "xfn_w8ap1",
        sexp(
          sexp(al_sym("lbl"), "xfn_w8ap1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{1}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("mov-rr"), int64_t{9}, int64_t{1}),
          sexp(al_sym("ldur-x"), int64_t{16}, int64_t{1}, int64_t{4}),
          sexp(al_sym("blr"), int64_t{16}),
          sexp(al_sym("lbl"), ".Lx"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-w8-load-via-x9",
      true,
      xav_a64_dump(
        "xfn_w8ap2",
        sexp(
          sexp(al_sym("lbl"), "xfn_w8ap2"),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{1}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
          sexp(al_sym("ldur-x"), int64_t{16}, int64_t{9}, int64_t{4}),
          sexp(al_sym("br"), int64_t{16}),
          sexp(al_sym("lbl"), ".Lx"),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-w8-tailguard-env",
      true,
      xav_a64_dump(
        "xfn_w8ap3",
        sexp(
          sexp(al_sym("lbl"), "xfn_w8ap3"),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{1}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("mov-rr"), int64_t{9}, int64_t{1}),
          sexp(al_sym("ldur-x"), int64_t{10}, int64_t{1}, int64_t{4}),
          sexp(al_sym("movz"), int64_t{11}, int64_t{1}, int64_t{0}),
          sexp(al_sym("b"), "rt_tail_guard"),
          sexp(al_sym("lbl"), ".Lx"),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-w8-dead-lambda-reader",
      true,
      xav_a64_dump(
        "xfn_lam_w8ap4",
        sexp(
          sexp(al_sym("lbl"), "xfn_lam_w8ap4"),
          sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
          sexp(al_sym("ret"))
        )
      )
    ),
  };
}

/// Build a W8-7 AArch64 fixture: function `fname` running `pre` (which leaves a closure in x0), then the guarded closure
/// call through x0's code word with x0 as the environment x9, plus the extra function entries `more`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_w87_call(std::string fname, std::vector<AlVal> pre, std::vector<AlVal> more) {
  return std::vector<AlVal>{
    al_sym("xa-air-a64-mir-dump"),
    "a64-test",
    nullptr,
    nullptr,
    al_cons(al_list(
      fname,
      int64_t{0},
      int64_t{32},
      true,
      al_append(al_list(
        al_list(al_sym("lbl"), fname),
        sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
        sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31})
      ), al_append(pre, sexp(
        sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
        sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
        sexp(al_sym("bcond"), "ne", ".Lx"),
        sexp(al_sym("ldur-x"), int64_t{17}, int64_t{0}, int64_t{12}),
        sexp(al_sym("cmp-i"), int64_t{17}, int64_t{1}),
        sexp(al_sym("bcond"), "ne", ".Lx"),
        sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
        sexp(al_sym("ldur-x"), int64_t{16}, int64_t{0}, int64_t{4}),
        sexp(al_sym("blr"), int64_t{16}),
        sexp(al_sym("lbl"), ".Lx"),
        sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
        sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
        sexp(al_sym("ret"))
      )))
    ), more),
  };
}

/// A one-instruction-body AArch64 closure body `fname` reading its first captured slot `[x9 + 36]`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_w87_reader(std::string fname) {
  return std::vector<AlVal>{
    fname,
    int64_t{0},
    int64_t{32},
    true,
    al_list(
      al_list(al_sym("lbl"), fname),
      sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
      sexp(al_sym("ret"))
    ),
  };
}

/// Negative W8-7 fixtures: a static closure record (40 bytes, no captured slot) never reaches a closure body that reads
/// its captured values from x9 (its own code word, rt_call_clo, another function, a direct, rt_tail_guard or back-edge
/// transfer, a frame spill), and a same-unit record (or, in Tier B, any record) names a function of the dump.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_w87_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-neg-w87-sclo-codeword-call",
      nullptr,
      xav_a64_w87_call(
        "xfn_w87a1",
        sexp(sexp(al_sym("adr-lbl-add"), int64_t{0}, "xclo_lam_t_8751", int64_t{4})),
        std::vector<AlVal>{xav_a64_w87_reader("xfn_lam_8751")}
      ),
      "xfn_w87a1: static closure record xclo_lam_t_8751 materialized for xfn_lam_8751, which reads x9"
    ),
    al_list(
      "a64-neg-w87-sclo-callclo",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_w87a2",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_w87a2"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("adr-lbl-add"), int64_t{0}, "xclo_lam_f4_8752", int64_t{4}),
              sexp(al_sym("movz"), int64_t{1}, int64_t{0}, int64_t{0}),
              sexp(al_sym("bl"), "rt_call_clo"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          ),
          xav_a64_w87_reader("xfn_lam_8752")
        )
      ),
      "xfn_w87a2: static closure record xclo_lam_f4_8752 materialized for xfn_lam_8752, which reads x9"
    ),
    al_list(
      "a64-neg-w87-sclo-pass-value",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_w87a3",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_w87a3"),
              sexp(al_sym("adr-lbl-add"), int64_t{0}, "xclo_lam_t_8753", int64_t{4}),
              sexp(al_sym("b"), "xfn_w87a3b")
            )
          ),
          al_nth(int64_t{0}, al_nth(int64_t{4}, xav_a64_w87_call("xfn_w87a3b", {}, {}))),
          xav_a64_w87_reader("xfn_lam_8753")
        )
      ),
      "xfn_w87a3: static closure record xclo_lam_t_8753 materialized for xfn_lam_8753, which reads x9"
    ),
    al_list(
      "a64-neg-w87-sclo-direct-env",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_w87a4",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_w87a4"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("adr-lbl-add"), int64_t{0}, "xclo_w87a4", int64_t{4}),
              sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
              sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
              sexp(al_sym("bcond"), "ne", ".Lx"),
              sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
              sexp(al_sym("bl"), "xfn_lam_8754"),
              sexp(al_sym("lbl"), ".Lx"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          ),
          xav_a64_w87_reader("xfn_lam_8754")
        )
      ),
      "xfn_w87a4@8: function xfn_lam_8754 reads x9 as its closure environment but is entered with a static closure record in x9"
    ),
    al_list(
      "a64-neg-w87-sclo-tailguard-entry",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_w87a5",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_w87a5"),
              sexp(al_sym("adr-lbl-add"), int64_t{0}, "xclo_w87a5", int64_t{4}),
              sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
              sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
              sexp(al_sym("bcond"), "ne", ".Lx"),
              sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
              sexp(al_sym("adr-lbl"), int64_t{10}, "xfn_lam_8755"),
              sexp(al_sym("movz"), int64_t{11}, int64_t{1}, int64_t{0}),
              sexp(al_sym("b"), "rt_tail_guard"),
              sexp(al_sym("lbl"), ".Lx"),
              sexp(al_sym("ret"))
            )
          ),
          xav_a64_w87_reader("xfn_lam_8755")
        )
      ),
      "xfn_w87a5@8: rt_tail_guard target x10 is not a verified closure code word or function entry"
    ),
    al_list(
      "a64-neg-w87-sclo-back-edge",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_nth(int64_t{0}, al_nth(int64_t{4}, xav_a64_w87_call("xfn_w87a6", {}, {}))),
          al_list(
            "xfn_w87a6p",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_w87a6p"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
              sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
              sexp(al_sym("bcond"), "ne", ".Ly"),
              sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
              sexp(al_sym("ldur-x"), int64_t{16}, int64_t{0}, int64_t{4}),
              sexp(al_sym("blr"), int64_t{16}),
              sexp(al_sym("lbl"), ".Ly"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          ),
          al_list(
            "xfn_lam_8756",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_lam_8756"),
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
              sexp(al_sym("cbz"), int64_t{0}, ".Lq"),
              sexp(al_sym("adr-lbl-add"), int64_t{9}, "xclo_w87a6", int64_t{4}),
              sexp(al_sym("and-bm"), int64_t{17}, int64_t{9}, int64_t{0}, int64_t{2}),
              sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
              sexp(al_sym("bcond"), "ne", ".Lq"),
              sexp(al_sym("b"), "xfn_lam_8756"),
              sexp(al_sym("lbl"), ".Lq"),
              sexp(al_sym("ret"))
            )
          )
        )
      ),
      "xfn_lam_8756@7: branch back to the entry of a function that reads x9 as its closure environment with an x9 that is not a guarded closure (or is a static closure record)"
    ),
    al_list(
      "a64-neg-w87-sclo-spill-env",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_w87a7",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_w87a7"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
              sexp(al_sym("adr-lbl-add"), int64_t{0}, "xclo_w87a7", int64_t{4}),
              sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("ldur-x"), int64_t{9}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("and-bm"), int64_t{17}, int64_t{9}, int64_t{0}, int64_t{2}),
              sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
              sexp(al_sym("bcond"), "ne", ".Lx"),
              sexp(al_sym("bl"), "xfn_lam_8757"),
              sexp(al_sym("lbl"), ".Lx"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          ),
          xav_a64_w87_reader("xfn_lam_8757")
        )
      ),
      "xfn_w87a7@10: function xfn_lam_8757 reads x9 as its closure environment but is entered with a static closure record in x9"
    ),
    al_list(
      "a64-neg-w87-sclo-undefined",
      nullptr,
      xav_a64_w87_call(
        "xfn_w87a8",
        sexp(sexp(al_sym("adr-lbl-add"), int64_t{0}, "xclo_lam_t_8758", int64_t{4})),
        {}
      ),
      "xfn_w87a8: static closure record xclo_lam_t_8758 of a function this dump does not define"
    ),
    al_list(
      "a64-neg-w87-sclo-objpfx-lambda",
      nullptr,
      xav_a64_dump(
        "xfn_w87a9",
        sexp(
          sexp(al_sym("lbl"), "xfn_w87a9"),
          sexp(al_sym("adr-lbl-add"), int64_t{0}, "o5a1_xclo_lam_f2_8759", int64_t{4}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_w87a9: static closure record o5a1_xclo_lam_f2_8759 of a function this dump does not define"
    ),
    al_list(
      "a64-neg-w87-sclo-toplevel-reader",
      nullptr,
      xav_a64_w87_call(
        "xfn_w87a10",
        sexp(sexp(al_sym("adr-lbl-add"), int64_t{0}, "xclo_w87a10r", int64_t{4})),
        std::vector<AlVal>{
          xav_a64_w87_reader("xfn_w87a10r"),
          al_list(
            "xfn_w87a10p",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_w87a10p"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
              sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
              sexp(al_sym("bcond"), "ne", ".Ly"),
              sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
              sexp(al_sym("bl"), "xfn_w87a10r"),
              sexp(al_sym("lbl"), ".Ly"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          ),
        }
      ),
      "xfn_w87a10: static closure record xclo_w87a10r materialized for xfn_w87a10r, which reads x9"
    ),
    al_list(
      "a64-neg-w87-sclo-forwarding-reader",
      nullptr,
      xav_a64_w87_call(
        "xfn_w87a11",
        sexp(sexp(al_sym("adr-lbl-add"), int64_t{0}, "xclo_lam_t_8760", int64_t{4})),
        std::vector<AlVal>{
          al_list(
            "xfn_lam_8760",
            int64_t{0},
            int64_t{32},
            true,
            sexp(sexp(al_sym("lbl"), "xfn_lam_8760"), sexp(al_sym("b"), "xfn_lam_8761"))
          ),
          xav_a64_w87_reader("xfn_lam_8761"),
        }
      ),
      "xfn_w87a11: static closure record xclo_lam_t_8760 materialized for xfn_lam_8760, which reads x9"
    ),
    al_list(
      "a64-neg-w87-sclo-cross-unit-tier-b",
      true,
      xav_a64_dump(
        "xfn_w87a12",
        sexp(
          sexp(al_sym("lbl"), "xfn_w87a12"),
          sexp(al_sym("adr-lbl-add"), int64_t{0}, "xclo:w87ext", int64_t{4}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_w87a12: static closure record xclo:w87ext of a function this dump does not define"
    ),
    al_list(
      "a64-neg-r85-ext-xfn-colon-reader",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn:r85g1",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn:r85g1"),
              sexp(al_sym("adr-lbl"), int64_t{11}, "xfn:r85e1"),
              sexp(al_sym("ret"))
            )
          ),
          xav_a64_w87_reader("xfn:r85e1")
        )
      ),
      "xfn:r85e1: externally callable entry reads x9 as its closure environment on entry; another unit can enter it without a verified environment"
    ),
    al_list(
      "a64-neg-r85-ext-objpfx-reader",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "o5a1_xfn_r85g2",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "o5a1_xfn_r85g2"),
              sexp(al_sym("adr-lbl"), int64_t{11}, "o5a1_xfn_r85e2"),
              sexp(al_sym("ret"))
            )
          ),
          xav_a64_w87_reader("o5a1_xfn_r85e2")
        )
      ),
      "o5a1_xfn_r85e2: externally callable entry reads x9 as its closure environment on entry; another unit can enter it without a verified environment"
    ),
    al_list(
      "a64-neg-r85-ext-alien-reader",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_r85g3",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_r85g3"),
              sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
              sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
              sexp(al_sym("bcond"), "ne", ".Lx"),
              sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
              sexp(al_sym("b"), "alien_r85e3"),
              sexp(al_sym("lbl"), ".Lx"),
              sexp(al_sym("ret"))
            )
          ),
          xav_a64_w87_reader("alien_r85e3")
        )
      ),
      "forbidden AArch64 MIR function label outside the user code namespaces: alien_r85e3"
    ),
    al_list(
      "a64-neg-r85-cross-unit-xfn-colon-tier-b",
      true,
      xav_a64_dump(
        "xfn_r85a4",
        sexp(
          sexp(al_sym("lbl"), "xfn_r85a4"),
          sexp(al_sym("adr-lbl"), int64_t{0}, "xfn:r85ext"),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_r85a4@1: forbidden cross-unit code address under --strict-unpriv: xfn:r85ext"
    ),
  };
}

/// Negative R85b fixtures (HIGH-1, MED-1, LOW-1): caller-side cross-unit non-exported targets (`b`/`adr-lbl`/
/// `rt_tail_guard`), AArch64 function-label namespace checks, non-canonical `<pfx>xclo_lam_*` unit-private records,
/// and `adr-ldr-x` namespace-aware rejections.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_r85b_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-neg-r85b-b-plain-evil",
      nullptr,
      xav_a64_dump(
        "xfn_r85b1",
        sexp(
          sexp(al_sym("lbl"), "xfn_r85b1"),
          sexp(al_sym("movz"), int64_t{9}, int64_t{42}, int64_t{0}),
          sexp(al_sym("b"), "evil")
        )
      ),
      "xfn_r85b1@2: forbidden cross-unit call/jump to non-exported label: evil"
    ),
    al_list(
      "a64-neg-r85b-b-pfxlam",
      nullptr,
      xav_a64_dump(
        "xfn_r85b2",
        sexp(
          sexp(al_sym("lbl"), "xfn_r85b2"),
          sexp(al_sym("movz"), int64_t{9}, int64_t{42}, int64_t{0}),
          sexp(al_sym("b"), "o5a1_xfn_lam_0")
        )
      ),
      "xfn_r85b2@2: forbidden cross-unit call/jump to non-exported label: o5a1_xfn_lam_0"
    ),
    al_list(
      "a64-neg-r85b-b-bare-xfn",
      nullptr,
      xav_a64_dump(
        "xfn_r85b3",
        sexp(
          sexp(al_sym("lbl"), "xfn_r85b3"),
          sexp(al_sym("movz"), int64_t{9}, int64_t{42}, int64_t{0}),
          sexp(al_sym("b"), "xfn_evil")
        )
      ),
      "xfn_r85b3@2: forbidden cross-unit call/jump to non-exported label: xfn_evil"
    ),
    al_list(
      "a64-neg-r85b-b-deadlam",
      nullptr,
      xav_a64_dump(
        "xfn_r85b4",
        sexp(
          sexp(al_sym("lbl"), "xfn_r85b4"),
          sexp(al_sym("movz"), int64_t{9}, int64_t{42}, int64_t{0}),
          sexp(al_sym("b"), "xfn_lam_78")
        )
      ),
      "xfn_r85b4@2: forbidden cross-unit call/jump to non-exported label: xfn_lam_78"
    ),
    al_list(
      "a64-neg-r85b-tg-plain-evil",
      nullptr,
      xav_a64_dump(
        "xfn_r85b5",
        sexp(
          sexp(al_sym("lbl"), "xfn_r85b5"),
          sexp(al_sym("adr-lbl"), int64_t{10}, "evil"),
          sexp(al_sym("movz"), int64_t{9}, int64_t{42}, int64_t{0}),
          sexp(al_sym("b"), "rt_tail_guard")
        )
      ),
      "xfn_r85b5@3: rt_tail_guard target x10 is not a verified closure code word or function entry"
    ),
    al_list(
      "a64-neg-r85b-adr-pfxlam",
      nullptr,
      xav_a64_dump(
        "xfn_r85b6",
        sexp(
          sexp(al_sym("lbl"), "xfn_r85b6"),
          sexp(al_sym("adr-lbl"), int64_t{10}, "o5a1_xfn_lam_0"),
          sexp(al_sym("movz"), int64_t{9}, int64_t{42}, int64_t{0}),
          sexp(al_sym("b"), "rt_tail_guard")
        )
      ),
      "xfn_r85b6@1: forbidden cross-unit adr-lbl of non-exported code label: o5a1_xfn_lam_0"
    ),
    al_list(
      "a64-neg-r85b-fn-lbl-plain",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "ground",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "ground"),
              sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
              sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
              sexp(al_sym("bcond"), "ne", ".Lx"),
              sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
              sexp(al_sym("b"), "evil"),
              sexp(al_sym("lbl"), ".Lx"),
              sexp(al_sym("ret"))
            )
          ),
          xav_a64_w87_reader("evil")
        )
      ),
      "forbidden AArch64 MIR function label outside the user code namespaces: ground"
    ),
    al_list(
      "a64-neg-r85b-fn-lbl-dash",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "o-5_xfn:g",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "o-5_xfn:g"),
              sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
              sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
              sexp(al_sym("bcond"), "ne", ".Lx"),
              sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
              sexp(al_sym("b"), "o-5_xfn:evil"),
              sexp(al_sym("lbl"), ".Lx"),
              sexp(al_sym("ret"))
            )
          ),
          xav_a64_w87_reader("o-5_xfn:evil")
        )
      ),
      "forbidden AArch64 MIR function label outside the user code namespaces: o-5_xfn:g"
    ),
    al_list(
      "a64-neg-r85b-ext-pfx-colon-reader",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "o5a1_xfn:r85g3",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "o5a1_xfn:r85g3"),
              sexp(al_sym("adr-lbl"), int64_t{11}, "o5a1_xfn:r85e3"),
              sexp(al_sym("ret"))
            )
          ),
          xav_a64_w87_reader("o5a1_xfn:r85e3")
        )
      ),
      "o5a1_xfn:r85e3: externally callable entry reads x9 as its closure environment on entry; another unit can enter it without a verified environment"
    ),
    al_list(
      "a64-neg-r85b-sclo-pfxlam-noncanon",
      nullptr,
      xav_a64_dump(
        "xfn_r85b10",
        sexp(
          sexp(al_sym("lbl"), "xfn_r85b10"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("adr-lbl-add"), int64_t{0}, "o5a1_xclo_lam_foo", int64_t{4}),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
          sexp(al_sym("ldur-x"), int64_t{16}, int64_t{0}, int64_t{4}),
          sexp(al_sym("blr"), int64_t{16}),
          sexp(al_sym("lbl"), ".Lx"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_r85b10: static closure record o5a1_xclo_lam_foo of a function this dump does not define"
    ),
    al_list(
      "a64-neg-r85b-adr-ldr-xfn-colon",
      nullptr,
      xav_a64_dump(
        "xfn_r85b11",
        sexp(
          sexp(al_sym("lbl"), "xfn_r85b11"),
          sexp(al_sym("adr-ldr-x"), int64_t{0}, "xfn:foo"),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_r85b11@1: forbidden adr-ldr-x of code or jump-table label: xfn:foo"
    ),
    al_list(
      "a64-neg-r85b-adr-ldr-pfx-xfn",
      nullptr,
      xav_a64_dump(
        "xfn_r85b12",
        sexp(
          sexp(al_sym("lbl"), "xfn_r85b12"),
          sexp(al_sym("adr-ldr-x"), int64_t{0}, "o5a1_xfn_foo"),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_r85b12@1: forbidden adr-ldr-x of code or jump-table label: o5a1_xfn_foo"
    ),
    al_list(
      "a64-neg-r85b-adr-ldr-pfx-jtbl",
      nullptr,
      xav_a64_dump(
        "xfn_r85b13",
        sexp(
          sexp(al_sym("lbl"), "xfn_r85b13"),
          sexp(al_sym("adr-ldr-x"), int64_t{0}, "o5a1_xjtbl_3"),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_r85b13@1: forbidden adr-ldr-x of code or jump-table label: o5a1_xjtbl_3"
    ),
    al_list(
      "a64-neg-r85b-adr-ldr-alien",
      nullptr,
      xav_a64_dump(
        "xfn_r85b14",
        sexp(
          sexp(al_sym("lbl"), "xfn_r85b14"),
          sexp(al_sym("adr-ldr-x"), int64_t{0}, "alien_foo"),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_r85b14@1: forbidden adr-ldr-x of code or jump-table label: alien_foo"
    ),
    al_list(
      "a64-neg-r85c-xaotop-reader",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_r85c1",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_r85c1"),
              sexp(al_sym("adr-lbl"), int64_t{11}, "xfn_xa_top_o9c3_"),
              sexp(al_sym("ret"))
            )
          ),
          xav_a64_w87_reader("xfn_xa_top_o9c3_")
        )
      ),
      "xfn_xa_top_o9c3_: root entrypoint reads x9 as its closure environment on entry, but no verified caller in this dump passes it one"
    ),
    al_list(
      "a64-neg-r85c-mid-xfn-colon-lbl",
      nullptr,
      xav_a64_dump(
        "xfn:r85cg",
        sexp(
          sexp(al_sym("lbl"), "xfn:r85cg"),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
          sexp(al_sym("lbl"), "xfn:mid"),
          sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
          sexp(al_sym("lbl"), ".Lx"),
          sexp(al_sym("ret"))
        )
      ),
      "xfn:r85cg@5: forbidden AArch64 label definition outside local code namespaces: xfn:mid"
    ),
    al_list(
      "a64-neg-r85d-wp-top-reader",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_r85d1",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_r85d1"),
              sexp(al_sym("adr-lbl"), int64_t{11}, "xfn_r85d1e"),
              sexp(al_sym("ret"))
            )
          ),
          xav_a64_w87_reader("xfn_r85d1e")
        )
      ),
      "xfn_r85d1e: top-level function reads x9 as its closure environment on entry; the host enters it through its static closure record"
    ),
    al_list(
      "a64-neg-r85d-wp-top-fwd",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_r85d2",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_r85d2"),
              sexp(al_sym("adr-lbl"), int64_t{11}, "xfn_r85d2e"),
              sexp(al_sym("ret"))
            )
          ),
          al_list(
            "xfn_r85d2e",
            int64_t{0},
            int64_t{32},
            true,
            sexp(sexp(al_sym("lbl"), "xfn_r85d2e"), sexp(al_sym("b"), "xfn_lam_85d2"))
          ),
          xav_a64_w87_reader("xfn_lam_85d2")
        )
      ),
      "xfn_r85d2e@1: function xfn_lam_85d2 reads x9 as its closure environment but is entered directly, not through the code word of its own closure (another closure may hold fewer captured slots)"
    ),
  };
}

/// Positive W8-7 fixtures: static closure records of functions that never read x9 (called through their code word,
/// handed to rt_call_clo), a capturing lambda reached only through its heap closure, and (Tier A only) the exported
/// record of another unit.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_w87_pos_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-pos-w87-sclo-codeword-call",
      true,
      xav_a64_w87_call(
        "xfn_w87ap1",
        sexp(sexp(al_sym("adr-lbl-add"), int64_t{0}, "xclo_lam_t_8771", int64_t{4})),
        std::vector<AlVal>{
          al_list(
            "xfn_lam_8771",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_lam_8771"),
              sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
              sexp(al_sym("ret"))
            )
          ),
        }
      )
    ),
    al_list(
      "a64-pos-w87-sclo-callclo",
      true,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_w87ap2",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_w87ap2"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("adr-lbl-add"), int64_t{0}, "xclo_lam_f4_8772", int64_t{4}),
              sexp(al_sym("movz"), int64_t{1}, int64_t{0}, int64_t{0}),
              sexp(al_sym("bl"), "rt_call_clo"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          ),
          al_list(
            "xfn_lam_8772",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_lam_8772"),
              sexp(al_sym("movz"), int64_t{0}, int64_t{8}, int64_t{0}),
              sexp(al_sym("ret"))
            )
          )
        )
      )
    ),
    al_list(
      "a64-pos-w87-sclo-heap-capturing-sibling",
      true,
      xav_a64_w87_call(
        "xfn_w87ap3",
        sexp(
          sexp(al_sym("adr-lbl"), int64_t{0}, "xfn_lam_8773"),
          sexp(al_sym("movz"), int64_t{1}, int64_t{8}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{2}, int64_t{8}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{3}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_alloc_clo"),
          sexp(al_sym("adr-lbl-add"), int64_t{1}, "xclo_lam_t_8774", int64_t{4})
        ),
        std::vector<AlVal>{
          xav_a64_w87_reader("xfn_lam_8773"),
          al_list(
            "xfn_lam_8774",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_lam_8774"),
              sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
              sexp(al_sym("ret"))
            )
          ),
        }
      )
    ),
    al_list(
      "a64-pos-w87-sclo-cross-unit-export",
      nullptr,
      xav_a64_dump(
        "xfn_w87ap4",
        sexp(
          sexp(al_sym("lbl"), "xfn_w87ap4"),
          sexp(al_sym("adr-lbl-add"), int64_t{0}, "xclo:w87ext", int64_t{4}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-r85-sclo-xclo-colon-call",
      true,
      xav_a64_w87_call(
        "xfn:r85ap5",
        sexp(sexp(al_sym("adr-lbl-add"), int64_t{0}, "xclo:r85h5", int64_t{4})),
        std::vector<AlVal>{
          al_list(
            "xfn:r85h5",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn:r85h5"),
              sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
              sexp(al_sym("ret"))
            )
          ),
        }
      )
    ),
  };
}

/// W9-3 AArch64 dump: function `fname` allocating a heap closure for `code` with `nenv` captured slots (rt_alloc_clo),
/// guarding it into x9 and then running `tail` (the transfer under test, from instruction 12) inside its frame, plus
/// the extra function entries `more`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_w93_heap(std::string fname, std::string code, int64_t nenv, std::vector<AlVal> tail, std::vector<AlVal> more) {
  return std::vector<AlVal>{
    al_sym("xa-air-a64-mir-dump"),
    "a64-test",
    nullptr,
    nullptr,
    al_cons(al_list(
      fname,
      int64_t{0},
      int64_t{32},
      true,
      al_append(al_list(
        al_list(al_sym("lbl"), fname),
        sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
        sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
        al_list(al_sym("adr-lbl"), int64_t{0}, code),
        sexp(al_sym("movz"), int64_t{1}, int64_t{8}, int64_t{0}),
        al_list(al_sym("movz"), int64_t{2}, nenv, int64_t{0}),
        sexp(al_sym("movz"), int64_t{3}, int64_t{7}, int64_t{0}),
        sexp(al_sym("bl"), "rt_alloc_clo"),
        sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
        sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
        sexp(al_sym("bcond"), "ne", ".Lw93x"),
        sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0})
      ), al_append(tail, sexp(
        sexp(al_sym("lbl"), ".Lw93x"),
        sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
        sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
        sexp(al_sym("ret"))
      )))
    ), more),
  };
}

/// W9-3 AArch64 function entry `fname` whose body is `insts` after its entry label.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_w93_fn(std::string fname, std::vector<AlVal> insts) {
  return std::vector<AlVal>{
    fname,
    int64_t{0},
    int64_t{32},
    true,
    al_cons(al_list(al_sym("lbl"), fname), insts),
  };
}

/// W9-3 AArch64 closure body `fname` that copies x9 into x4 (as compiled lambdas do), calls its first captured slot as a
/// closure after an arity-`k` guard and dereferences the result: x4 is an argument of that call only when `k` is at
/// least 5 (xav-env-a-clo-use).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_w93_clo_reader(std::string fname, int64_t k) {
  return xav_a64_w93_fn(
    fname,
    std::vector<AlVal>{
      sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
      sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
      sexp(al_sym("mov-rr"), int64_t{4}, int64_t{9}),
      sexp(al_sym("ldur-x"), int64_t{1}, int64_t{9}, int64_t{36}),
      sexp(al_sym("and-bm"), int64_t{17}, int64_t{1}, int64_t{0}, int64_t{2}),
      sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
      sexp(al_sym("bcond"), "ne", ".Lq"),
      sexp(al_sym("ldur-x"), int64_t{17}, int64_t{1}, int64_t{12}),
      al_list(al_sym("cmp-i"), int64_t{17}, k),
      sexp(al_sym("bcond"), "ne", ".Lq"),
      sexp(al_sym("mov-rr"), int64_t{9}, int64_t{1}),
      sexp(al_sym("ldur-x"), int64_t{16}, int64_t{1}, int64_t{4}),
      sexp(al_sym("blr"), int64_t{16}),
      sexp(al_sym("ldur-x"), int64_t{2}, int64_t{0}, int64_t{7}),
      sexp(al_sym("lbl"), ".Lq"),
      sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
      sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
      sexp(al_sym("ret")),
    }
  );
}

/// The closure call through x0's own code word (x9 its closure) that ends most W9-3 capture-count fixtures.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_w93_own_call() {
  return sexp(
    sexp(al_sym("ldur-x"), int64_t{17}, int64_t{0}, int64_t{12}),
    sexp(al_sym("cmp-i"), int64_t{17}, int64_t{1}),
    sexp(al_sym("bcond"), "ne", ".Lw93x"),
    sexp(al_sym("ldur-x"), int64_t{16}, int64_t{0}, int64_t{4}),
    sexp(al_sym("blr"), int64_t{16})
  );
}

/// Negative W9-3 fixtures (direct entry): a function that reads x9 on entry is entered only through the code word of
/// its own closure or by itself with its unmodified entry x9, so another function's guarded heap closure (a direct,
/// conditional or rt_tail_guard transfer), a guarded parameter, a static record laundered through a call return or
/// the heap, and a branch or call back to its own entry with another closure are refused.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_w93_entry_cases() {
  const auto rd = "reads x9 as its closure environment but is entered directly, not through the code word of its own closure";
  const auto other = [=](std::string nm) -> std::vector<AlVal> {
    return xav_a64_w93_fn(
      nm,
      sexp(sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}), sexp(al_sym("ret")))
    );
  };
  return std::vector<AlVal>{
    al_list(
      "a64-neg-w93-heap-other-direct-b",
      nullptr,
      xav_a64_w93_heap(
        "xfn_w93a1",
        "xfn_lam_9381o",
        int64_t{0},
        sexp(
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("b"), "xfn_lam_9381")
        ),
        std::vector<AlVal>{other("xfn_lam_9381o"), xav_a64_w87_reader("xfn_lam_9381")}
      ),
      al_cat("xfn_w93a1@14: function xfn_lam_9381 ", rd)
    ),
    al_list(
      "a64-neg-w93-heap-other-direct-bl",
      nullptr,
      xav_a64_w93_heap(
        "xfn_w93a2",
        "xfn_lam_9382o",
        int64_t{0},
        sexp(sexp(al_sym("bl"), "xfn_lam_9382")),
        std::vector<AlVal>{other("xfn_lam_9382o"), xav_a64_w87_reader("xfn_lam_9382")}
      ),
      al_cat("xfn_w93a2@12: function xfn_lam_9382 ", rd)
    ),
    al_list(
      "a64-neg-w93-heap-other-tailguard-entry",
      nullptr,
      xav_a64_w93_heap(
        "xfn_w93a3",
        "xfn_lam_9383o",
        int64_t{0},
        sexp(
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("adr-lbl"), int64_t{10}, "xfn_lam_9383"),
          sexp(al_sym("movz"), int64_t{11}, int64_t{1}, int64_t{0}),
          sexp(al_sym("b"), "rt_tail_guard")
        ),
        std::vector<AlVal>{other("xfn_lam_9383o"), xav_a64_w87_reader("xfn_lam_9383")}
      ),
      "xfn_w93a3@16: rt_tail_guard target x10 is the entry of another function that reads x9 as its closure environment"
    ),
    al_list(
      "a64-neg-w93-heap-other-cond-branch",
      nullptr,
      xav_a64_w93_heap(
        "xfn_w93a4",
        "xfn_lam_9384o",
        int64_t{0},
        sexp(
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("cbz"), int64_t{1}, "xfn_lam_9384"),
          sexp(al_sym("ret"))
        ),
        std::vector<AlVal>{other("xfn_lam_9384o"), xav_a64_w87_reader("xfn_lam_9384")}
      ),
      al_cat("xfn_w93a4@14: function xfn_lam_9384 ", rd)
    ),
    al_list(
      "a64-neg-w93-param-direct-b",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          xav_a64_w93_fn(
            "xfn_w93a5",
            sexp(
              sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
              sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
              sexp(al_sym("bcond"), "ne", ".Lq"),
              sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
              sexp(al_sym("b"), "xfn_lam_9385"),
              sexp(al_sym("lbl"), ".Lq"),
              sexp(al_sym("ret"))
            )
          ),
          xav_a64_w87_reader("xfn_lam_9385")
        )
      ),
      al_cat("xfn_w93a5@5: function xfn_lam_9385 ", rd)
    ),
    al_list(
      "a64-neg-w93-launder-call-return",
      nullptr,
      xav_a64_w87_call(
        "xfn_w93a6",
        sexp(
          sexp(al_sym("bl"), "xfn_w93a6r"),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lx"),
          sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
          sexp(al_sym("bl"), "xfn_lam_9386")
        ),
        std::vector<AlVal>{
          xav_a64_w93_fn(
            "xfn_w93a6r",
            sexp(
              sexp(al_sym("adr-lbl-add"), int64_t{0}, "xclo_w93a6r", int64_t{4}),
              sexp(al_sym("ret"))
            )
          ),
          xav_a64_w87_reader("xfn_lam_9386"),
        }
      ),
      "xfn_w93a6@8: function xfn_lam_9386 reads x9 as its closure environment but is entered with a static closure record in x9 (no captured slots)"
    ),
    al_list(
      "a64-neg-w93-launder-heap-store",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          xav_a64_w93_fn(
            "xfn_w93a7",
            sexp(
              sexp(al_sym("adr-lbl-add"), int64_t{0}, "xclo_w93a7", int64_t{4}),
              sexp(al_sym("stur-x"), int64_t{0}, int64_t{1}, int64_t{7}),
              sexp(al_sym("ldur-x"), int64_t{2}, int64_t{1}, int64_t{7}),
              sexp(al_sym("and-bm"), int64_t{17}, int64_t{2}, int64_t{0}, int64_t{2}),
              sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
              sexp(al_sym("bcond"), "ne", ".Lq"),
              sexp(al_sym("mov-rr"), int64_t{9}, int64_t{2}),
              sexp(al_sym("b"), "xfn_lam_9387"),
              sexp(al_sym("lbl"), ".Lq"),
              sexp(al_sym("ret"))
            )
          ),
          xav_a64_w87_reader("xfn_lam_9387")
        )
      ),
      al_cat("xfn_w93a7@8: function xfn_lam_9387 ", rd)
    ),
    al_list(
      "a64-neg-w93-back-edge-other-closure",
      nullptr,
      xav_a64_dump(
        "xfn_lam_9388",
        sexp(
          sexp(al_sym("lbl"), "xfn_lam_9388"),
          sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{1}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lq"),
          sexp(al_sym("mov-rr"), int64_t{9}, int64_t{1}),
          sexp(al_sym("b"), "xfn_lam_9388"),
          sexp(al_sym("lbl"), ".Lq"),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_lam_9388@6: branch back to the entry of a function that reads x9 as its closure environment with an x9 other than its unmodified entry closure"
    ),
    al_list(
      "a64-neg-w93-self-call-other-closure",
      nullptr,
      xav_a64_dump(
        "xfn_lam_9389",
        sexp(
          sexp(al_sym("lbl"), "xfn_lam_9389"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{1}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lq"),
          sexp(al_sym("mov-rr"), int64_t{9}, int64_t{1}),
          sexp(al_sym("bl"), "xfn_lam_9389"),
          sexp(al_sym("lbl"), ".Lq"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_lam_9389@8: function xfn_lam_9389 reads x9 as its closure environment but is entered again with an x9 other than its unmodified entry closure"
    ),
    al_list(
      "a64-neg-w93-self-tailguard-other-closure",
      nullptr,
      xav_a64_dump(
        "xfn_lam_9390",
        sexp(
          sexp(al_sym("lbl"), "xfn_lam_9390"),
          sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
          sexp(al_sym("and-bm"), int64_t{17}, int64_t{1}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{4}),
          sexp(al_sym("bcond"), "ne", ".Lq"),
          sexp(al_sym("mov-rr"), int64_t{9}, int64_t{1}),
          sexp(al_sym("adr-lbl"), int64_t{10}, "xfn_lam_9390"),
          sexp(al_sym("movz"), int64_t{11}, int64_t{1}, int64_t{0}),
          sexp(al_sym("b"), "rt_tail_guard"),
          sexp(al_sym("lbl"), ".Lq"),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_lam_9390@8: rt_tail_guard target x10 is not a verified closure code word or function entry"
    ),
  };
}

/// Negative W9-3 fixtures (capture count, and the fxxor / movk audit of xa_irv_a64.aln): rt_alloc_clo must allocate
/// at least the captured slots its closure body reads (a short or zero count, a count that is no constant, an
/// unbounded extent, an undefined body, a tail transfer); a movk on a code-address marker is no exact constant (it made
/// an `sub-ext sp` move sp by a whole code address while the verifier counted 16 bytes); a register in both unk-m and
/// ctop-m stays in the pointer mask (`fxor` is bitwise OR there).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_w93_alloc_cases() {
  const auto wd = ", whose closure environment escapes or is read at an unknown offset";
  return std::vector<AlVal>{
    al_list(
      "a64-neg-w93-alloc-short",
      nullptr,
      xav_a64_w93_heap(
        "xfn_w93a11",
        "xfn_lam_9391",
        int64_t{1},
        xav_a64_w93_own_call(),
        std::vector<AlVal>{
          xav_a64_w93_fn(
            "xfn_lam_9391",
            sexp(sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{44}), sexp(al_sym("ret")))
          ),
        }
      ),
      "xfn_w93a11@7: rt_alloc_clo of xfn_lam_9391 allocates 1 captured slots, but its body reads 2"
    ),
    al_list(
      "a64-neg-w93-alloc-zero",
      nullptr,
      xav_a64_w93_heap(
        "xfn_w93a12",
        "xfn_lam_9392",
        int64_t{0},
        xav_a64_w93_own_call(),
        std::vector<AlVal>{xav_a64_w87_reader("xfn_lam_9392")}
      ),
      "xfn_w93a12@7: rt_alloc_clo of xfn_lam_9392 allocates 0 captured slots, but its body reads 1"
    ),
    al_list(
      "a64-neg-w93-alloc-nonconst-nenv",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          xav_a64_w93_fn(
            "xfn_w93a13",
            sexp(
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("adr-lbl"), int64_t{0}, "xfn_lam_9393"),
              sexp(al_sym("movz"), int64_t{1}, int64_t{8}, int64_t{0}),
              sexp(al_sym("mov-rr"), int64_t{2}, int64_t{5}),
              sexp(al_sym("movz"), int64_t{3}, int64_t{7}, int64_t{0}),
              sexp(al_sym("bl"), "rt_alloc_clo"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          ),
          xav_a64_w87_reader("xfn_lam_9393")
        )
      ),
      "xfn_w93a13@7: rt_alloc_clo of xfn_lam_9393 (its body reads 1 captured slots) with no same-block constant nenv in x2"
    ),
    al_list(
      "a64-neg-w93-alloc-indexed-env",
      nullptr,
      xav_a64_w93_heap(
        "xfn_w93a14",
        "xfn_lam_9394",
        int64_t{8},
        xav_a64_w93_own_call(),
        std::vector<AlVal>{
          xav_a64_w93_fn(
            "xfn_lam_9394",
            sexp(
              sexp(al_sym("movz"), int64_t{1}, int64_t{0}, int64_t{0}),
              sexp(al_sym("ldr-rx"), int64_t{0}, int64_t{9}, int64_t{1}, int64_t{1}),
              sexp(al_sym("ret"))
            )
          ),
        }
      ),
      al_cat("xfn_w93a14@7: rt_alloc_clo of xfn_lam_9394", wd)
    ),
    al_list(
      "a64-neg-w93-alloc-env-escape",
      nullptr,
      xav_a64_w93_heap(
        "xfn_w93a15",
        "xfn_lam_9395",
        int64_t{8},
        xav_a64_w93_own_call(),
        std::vector<AlVal>{
          xav_a64_w93_fn(
            "xfn_lam_9395",
            sexp(
              sexp(al_sym("stur-x"), int64_t{9}, int64_t{1}, int64_t{7}),
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
              sexp(al_sym("ret"))
            )
          ),
        }
      ),
      al_cat("xfn_w93a15@7: rt_alloc_clo of xfn_lam_9395", wd)
    ),
    al_list(
      "a64-neg-w93-alloc-env-launder-call",
      nullptr,
      xav_a64_w93_heap(
        "xfn_w93a16",
        "xfn_lam_9396",
        int64_t{8},
        xav_a64_w93_own_call(),
        std::vector<AlVal>{
          xav_a64_w93_fn(
            "xfn_lam_9396",
            sexp(
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("mov-rr"), int64_t{0}, int64_t{9}),
              sexp(al_sym("bl"), "xfn_w93a16i"),
              sexp(al_sym("ldur-x"), int64_t{1}, int64_t{0}, int64_t{44}),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          ),
          xav_a64_w93_fn("xfn_w93a16i", sexp(sexp(al_sym("ret")))),
        }
      ),
      al_cat("xfn_w93a16@7: rt_alloc_clo of xfn_lam_9396", wd)
    ),
    al_list(
      "a64-neg-w93-alloc-derived-offset",
      nullptr,
      xav_a64_w93_heap(
        "xfn_w93a17",
        "xfn_lam_9397",
        int64_t{1},
        xav_a64_w93_own_call(),
        std::vector<AlVal>{
          xav_a64_w93_fn(
            "xfn_lam_9397",
            sexp(
              sexp(al_sym("add-i"), int64_t{1}, int64_t{9}, int64_t{8}),
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{1}, int64_t{36}),
              sexp(al_sym("ret"))
            )
          ),
        }
      ),
      "xfn_w93a17@7: rt_alloc_clo of xfn_lam_9397 allocates 1 captured slots, but its body reads 2"
    ),
    al_list(
      "a64-neg-w93-alloc-copy-read",
      nullptr,
      xav_a64_w93_heap(
        "xfn_w93a18",
        "xfn_lam_9398",
        int64_t{2},
        xav_a64_w93_own_call(),
        std::vector<AlVal>{
          xav_a64_w93_fn(
            "xfn_lam_9398",
            sexp(
              sexp(al_sym("mov-rr"), int64_t{1}, int64_t{9}),
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{1}, int64_t{52}),
              sexp(al_sym("ret"))
            )
          ),
        }
      ),
      "xfn_w93a18@7: rt_alloc_clo of xfn_lam_9398 allocates 2 captured slots, but its body reads 3"
    ),
    al_list(
      "a64-neg-w93-alloc-loop-pointer",
      nullptr,
      xav_a64_w93_heap(
        "xfn_w93a19",
        "xfn_lam_9399",
        int64_t{8},
        xav_a64_w93_own_call(),
        std::vector<AlVal>{
          xav_a64_w93_fn(
            "xfn_lam_9399",
            sexp(
              sexp(al_sym("add-i"), int64_t{1}, int64_t{9}, int64_t{36}),
              sexp(al_sym("lbl"), ".Lw93l"),
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{1}, int64_t{0}),
              sexp(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{8}),
              sexp(al_sym("cbnz"), int64_t{0}, ".Lw93l"),
              sexp(al_sym("ret"))
            )
          ),
        }
      ),
      al_cat("xfn_w93a19@7: rt_alloc_clo of xfn_lam_9399", wd)
    ),
    al_list(
      "a64-neg-w93-alloc-env-closure-arg",
      nullptr,
      xav_a64_w93_heap(
        "xfn_w93a25",
        "xfn_lam_9402",
        int64_t{8},
        xav_a64_w93_own_call(),
        std::vector<AlVal>{xav_a64_w93_clo_reader("xfn_lam_9402", int64_t{5})}
      ),
      al_cat("xfn_w93a25@7: rt_alloc_clo of xfn_lam_9402", wd)
    ),
    al_list(
      "a64-neg-w93-alloc-env-self-store",
      nullptr,
      xav_a64_w93_heap(
        "xfn_w93a26",
        "xfn_lam_9403",
        int64_t{1},
        xav_a64_w93_own_call(),
        std::vector<AlVal>{
          xav_a64_w93_fn(
            "xfn_lam_9403",
            sexp(
              sexp(al_sym("stur-x"), int64_t{9}, int64_t{9}, int64_t{36}),
              sexp(al_sym("ldur-x"), int64_t{1}, int64_t{9}, int64_t{36}),
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{1}, int64_t{44}),
              sexp(al_sym("ret"))
            )
          ),
        }
      ),
      al_cat("xfn_w93a26@7: rt_alloc_clo of xfn_lam_9403", wd)
    ),
    al_list(
      "a64-neg-w93-alloc-arity-short",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          xav_a64_w93_fn(
            "xfn_w93a27",
            sexp(
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("adr-lbl"), int64_t{0}, "xfn_lam_9404"),
              sexp(al_sym("movz"), int64_t{1}, int64_t{1}, int64_t{0}),
              sexp(al_sym("movz"), int64_t{2}, int64_t{0}, int64_t{0}),
              sexp(al_sym("movz"), int64_t{3}, int64_t{7}, int64_t{0}),
              sexp(al_sym("bl"), "rt_alloc_clo"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          ),
          xav_a64_w93_fn(
            "xfn_lam_9404",
            sexp(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{4}), sexp(al_sym("ret")))
          )
        )
      ),
      "xfn_w93a27@7: rt_alloc_clo of xfn_lam_9404 declares arity 1 in x1, but its body reads 5 argument registers"
    ),
    al_list(
      "a64-neg-w93-alloc-arity-nonconst",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          xav_a64_w93_fn(
            "xfn_w93a28",
            sexp(
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("adr-lbl"), int64_t{0}, "xfn_lam_9405"),
              sexp(al_sym("mov-rr"), int64_t{1}, int64_t{5}),
              sexp(al_sym("movz"), int64_t{2}, int64_t{0}, int64_t{0}),
              sexp(al_sym("movz"), int64_t{3}, int64_t{7}, int64_t{0}),
              sexp(al_sym("bl"), "rt_alloc_clo"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          ),
          xav_a64_w93_fn(
            "xfn_lam_9405",
            sexp(sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{8}), sexp(al_sym("ret")))
          )
        )
      ),
      "xfn_w93a28@7: rt_alloc_clo of xfn_lam_9405 declares arity <no same-block constant> in x1, but its body reads 1 argument registers"
    ),
    al_list(
      "a64-neg-w93-alloc-undefined",
      nullptr,
      xav_a64_w93_heap("xfn_w93a20", "xfn_lam_9400", int64_t{8}, xav_a64_w93_own_call(), {}),
      "xfn_w93a20@3: forbidden cross-unit adr-lbl of non-exported code label: xfn_lam_9400"
    ),
    al_list(
      "a64-neg-w93-alloc-tail-short",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          xav_a64_w93_fn(
            "xfn_w93a21",
            sexp(
              sexp(al_sym("adr-lbl"), int64_t{0}, "xfn_lam_9401"),
              sexp(al_sym("movz"), int64_t{1}, int64_t{8}, int64_t{0}),
              sexp(al_sym("movz"), int64_t{2}, int64_t{0}, int64_t{0}),
              sexp(al_sym("movz"), int64_t{3}, int64_t{7}, int64_t{0}),
              sexp(al_sym("b"), "rt_alloc_clo")
            )
          ),
          xav_a64_w87_reader("xfn_lam_9401")
        )
      ),
      "xfn_w93a21@5: rt_alloc_clo of xfn_lam_9401 allocates 0 captured slots, but its body reads 1"
    ),
    al_list(
      "a64-neg-w93-movk-mark-sp",
      nullptr,
      xav_a64_dump(
        "xfn_w93a22",
        sexp(
          sexp(al_sym("lbl"), "xfn_w93a22"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("adr-lbl"), int64_t{1}, "xfn_w93a22"),
          sexp(al_sym("movk"), int64_t{1}, int64_t{16}, int64_t{0}),
          sexp(al_sym("sub-ext"), int64_t{31}, int64_t{31}, int64_t{1}),
          sexp(al_sym("movz"), int64_t{2}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{2}, int64_t{31}, int64_t{0}),
          sexp(al_sym("add-ext"), int64_t{31}, int64_t{31}, int64_t{1}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_w93a22@5: unknown dynamic sp adjustment"
    ),
    al_list(
      "a64-neg-w93-ptrmask-overlap-adr-str",
      nullptr,
      xav_a64_dump(
        "xfn_w93a23",
        sexp(
          sexp(al_sym("lbl"), "xfn_w93a23"),
          sexp(al_sym("ldr-x"), int64_t{1}, int64_t{28}, int64_t{208}),
          sexp(al_sym("adr-str-x"), int64_t{1}, int64_t{16}, "xglb_w93a23"),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_w93a23@2: forbidden adr-str-x escaping TC/frame/stack pointer to global"
    ),
    al_list(
      "a64-neg-w93-ptrmask-overlap-fmov",
      nullptr,
      xav_a64_dump(
        "xfn_w93a24",
        sexp(
          sexp(al_sym("lbl"), "xfn_w93a24"),
          sexp(al_sym("ldr-x"), int64_t{1}, int64_t{28}, int64_t{208}),
          sexp(al_sym("fmov-dx"), int64_t{0}, int64_t{1}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_w93a24@2: forbidden move of TC/frame/stack pointer into FP/SIMD register"
    ),
  };
}

/// Positive W9-3 fixtures: rt_alloc_clo covering every captured slot the body reads (exactly, through a derived pointer,
/// or none beyond the closure head), a body re-entering itself with its unmodified entry x9 (rt_tail_guard, a branch
/// after a copy round trip), and a movk on a tracked constant that stays exact.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_w93_pos_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-pos-w93-alloc-exact",
      true,
      xav_a64_w93_heap(
        "xfn_w93ap1",
        "xfn_lam_9411",
        int64_t{3},
        xav_a64_w93_own_call(),
        std::vector<AlVal>{
          xav_a64_w93_fn(
            "xfn_lam_9411",
            sexp(
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
              sexp(al_sym("ldur-x"), int64_t{1}, int64_t{9}, int64_t{44}),
              sexp(al_sym("ldur-x"), int64_t{2}, int64_t{9}, int64_t{52}),
              sexp(al_sym("ret"))
            )
          ),
        }
      )
    ),
    al_list(
      "a64-pos-w93-alloc-head-only",
      true,
      xav_a64_w93_heap(
        "xfn_w93ap2",
        "xfn_lam_9412",
        int64_t{0},
        xav_a64_w93_own_call(),
        std::vector<AlVal>{
          xav_a64_w93_fn(
            "xfn_lam_9412",
            sexp(
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{4}),
              sexp(al_sym("ldur-x"), int64_t{1}, int64_t{9}, int64_t{28}),
              sexp(al_sym("ret"))
            )
          ),
        }
      )
    ),
    al_list(
      "a64-pos-w93-alloc-derived",
      true,
      xav_a64_w93_heap(
        "xfn_w93ap3",
        "xfn_lam_9413",
        int64_t{2},
        xav_a64_w93_own_call(),
        std::vector<AlVal>{
          xav_a64_w93_fn(
            "xfn_lam_9413",
            sexp(
              sexp(al_sym("add-i"), int64_t{1}, int64_t{9}, int64_t{8}),
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{1}, int64_t{36}),
              sexp(al_sym("ret"))
            )
          ),
        }
      )
    ),
    al_list(
      "a64-pos-w93-self-tailguard",
      true,
      xav_a64_dump(
        "xfn_lam_9414",
        sexp(
          sexp(al_sym("lbl"), "xfn_lam_9414"),
          sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
          sexp(al_sym("cbz"), int64_t{0}, ".Lq"),
          sexp(al_sym("adr-lbl"), int64_t{10}, "xfn_lam_9414"),
          sexp(al_sym("movz"), int64_t{11}, int64_t{1}, int64_t{0}),
          sexp(al_sym("b"), "rt_tail_guard"),
          sexp(al_sym("lbl"), ".Lq"),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-w93-copy-round-trip-back-edge",
      true,
      xav_a64_dump(
        "xfn_lam_9415",
        sexp(
          sexp(al_sym("lbl"), "xfn_lam_9415"),
          sexp(al_sym("mov-rr"), int64_t{1}, int64_t{9}),
          sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
          sexp(al_sym("mov-rr"), int64_t{9}, int64_t{1}),
          sexp(al_sym("cbz"), int64_t{0}, ".Lq"),
          sexp(al_sym("b"), "xfn_lam_9415"),
          sexp(al_sym("lbl"), ".Lq"),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-w93-stale-env-copy-closure-call",
      true,
      xav_a64_w93_heap(
        "xfn_w93ap7",
        "xfn_lam_9416",
        int64_t{1},
        xav_a64_w93_own_call(),
        std::vector<AlVal>{xav_a64_w93_clo_reader("xfn_lam_9416", int64_t{1})}
      )
    ),
    al_list(
      "a64-pos-w93-alloc-arity-exact",
      true,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          xav_a64_w93_fn(
            "xfn_w93ap8",
            sexp(
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("adr-lbl"), int64_t{0}, "xfn_lam_9417"),
              sexp(al_sym("movz"), int64_t{1}, int64_t{2}, int64_t{0}),
              sexp(al_sym("movz"), int64_t{2}, int64_t{0}, int64_t{0}),
              sexp(al_sym("movz"), int64_t{3}, int64_t{7}, int64_t{0}),
              sexp(al_sym("bl"), "rt_alloc_clo"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          ),
          xav_a64_w93_fn(
            "xfn_lam_9417",
            sexp(sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{1}), sexp(al_sym("ret")))
          )
        )
      )
    ),
    al_list(
      "a64-pos-w93-arity0-funcall-tail",
      true,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          xav_a64_w93_fn(
            "xfn_w93ap9",
            sexp(
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("adr-lbl"), int64_t{0}, "xfn_lam_9418"),
              sexp(al_sym("movz"), int64_t{1}, int64_t{0}, int64_t{0}),
              sexp(al_sym("movz"), int64_t{2}, int64_t{1}, int64_t{0}),
              sexp(al_sym("movz"), int64_t{3}, int64_t{7}, int64_t{0}),
              sexp(al_sym("bl"), "rt_alloc_clo"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          ),
          xav_a64_w93_fn(
            "xfn_lam_9418",
            sexp(
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
              sexp(al_sym("b"), "xfn_w93ap9f")
            )
          ),
          xav_a64_w93_fn(
            "xfn_w93ap9f",
            sexp(
              sexp(al_sym("and-bm"), int64_t{1}, int64_t{0}, int64_t{0}, int64_t{2}),
              sexp(al_sym("cmp-i"), int64_t{1}, int64_t{4}),
              sexp(al_sym("bcond"), "ne", ".Lq"),
              sexp(al_sym("ldur-x"), int64_t{17}, int64_t{0}, int64_t{12}),
              sexp(al_sym("cbnz"), int64_t{17}, ".Lq"),
              sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
              sexp(al_sym("ldur-x"), int64_t{16}, int64_t{9}, int64_t{4}),
              sexp(al_sym("br"), int64_t{16}),
              sexp(al_sym("lbl"), ".Lq"),
              sexp(al_sym("ret"))
            )
          )
        )
      )
    ),
    al_list(
      "a64-pos-w93-mv2-return-arity0",
      true,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          xav_a64_w93_fn(
            "xfn_w93ap10",
            sexp(
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("adr-lbl"), int64_t{0}, "xfn_lam_9419"),
              sexp(al_sym("movz"), int64_t{1}, int64_t{0}, int64_t{0}),
              sexp(al_sym("movz"), int64_t{2}, int64_t{1}, int64_t{0}),
              sexp(al_sym("movz"), int64_t{3}, int64_t{7}, int64_t{0}),
              sexp(al_sym("bl"), "rt_alloc_clo"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          ),
          xav_a64_w93_fn(
            "xfn_lam_9419",
            sexp(
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{9}, int64_t{36}),
              sexp(al_sym("mov-rr"), int64_t{1}, int64_t{0}),
              sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
              sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{216}),
              sexp(al_sym("ldr-x"), int64_t{16}, int64_t{29}, int64_t{0}),
              sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{224}),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          )
        )
      )
    ),
    al_list(
      "a64-pos-w93-movk-const-sp",
      true,
      xav_a64_dump(
        "xfn_w93ap6",
        sexp(
          sexp(al_sym("lbl"), "xfn_w93ap6"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{16}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{1}, int64_t{0}, int64_t{1}),
          sexp(al_sym("sub-ext"), int64_t{31}, int64_t{31}, int64_t{1}),
          sexp(al_sym("movz"), int64_t{2}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{2}, int64_t{31}, int64_t{0}),
          sexp(al_sym("add-ext"), int64_t{31}, int64_t{31}, int64_t{1}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
  };
}

/// Positive AArch64 ISR x9 save/reload regression: entry-block save of x9 restored only in epilogue tail is not an
/// x9 closure-environment read.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_isr_x9_pos_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-pos-isr-x9-save-reload",
      true,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_isr_a64p1a",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_isr_a64p1a"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("movz"), int64_t{9}, int64_t{4096}, int64_t{0}),
              sexp(al_sym("bl"), "xfn_isr_a64p1b"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          ),
          al_list(
            "xfn_isr_a64p1b",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_isr_a64p1b"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
              sexp(al_sym("stur-x"), int64_t{9}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("movz"), int64_t{9}, int64_t{0}, int64_t{0}),
              sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
              sexp(al_sym("ldur-x"), int64_t{9}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          )
        )
      )
    ),
  };
}

/// Negative AArch64 ISR x9 save/reload regressions: mid-body reload, sp-based ldp-off/ldr-w/ldp-post laundering,
/// and add-ext sp aliasing must still mark the callee as an x9 closure-environment reader.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_isr_x9_neg_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-neg-isr-x9-mid-reload",
      true,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_isr_a64n1a",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_isr_a64n1a"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("movz"), int64_t{9}, int64_t{4096}, int64_t{0}),
              sexp(al_sym("bl"), "xfn_isr_a64n1b"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          ),
          al_list(
            "xfn_isr_a64n1b",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_isr_a64n1b"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
              sexp(al_sym("stur-x"), int64_t{9}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("ldur-x"), int64_t{0}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("ldur-x"), int64_t{9}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          )
        )
      ),
      "reads x9 as its closure environment"
    ),
    al_list(
      "a64-neg-isr-x9-sp-ldpoff",
      true,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_isr_a64n2a",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_isr_a64n2a"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("movz"), int64_t{9}, int64_t{4096}, int64_t{0}),
              sexp(al_sym("bl"), "xfn_isr_a64n2b"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          ),
          al_list(
            "xfn_isr_a64n2b",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_isr_a64n2b"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
              sexp(al_sym("stur-x"), int64_t{9}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("ldp-off"), int64_t{0}, int64_t{1}, int64_t{31}, int64_t{0}),
              sexp(al_sym("ldur-x"), int64_t{2}, int64_t{0}, int64_t{36}),
              sexp(al_sym("ldur-x"), int64_t{9}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          )
        )
      ),
      "reads x9 as its closure environment"
    ),
    al_list(
      "a64-neg-isr-x9-sp-ldrw",
      true,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_isr_a64n3a",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_isr_a64n3a"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("movz"), int64_t{9}, int64_t{4096}, int64_t{0}),
              sexp(al_sym("bl"), "xfn_isr_a64n3b"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          ),
          al_list(
            "xfn_isr_a64n3b",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_isr_a64n3b"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
              sexp(al_sym("stur-x"), int64_t{9}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("ldr-w"), int64_t{0}, int64_t{31}, int64_t{0}),
              sexp(al_sym("ldur-x"), int64_t{9}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          )
        )
      ),
      "reads x9 as its closure environment"
    ),
    al_list(
      "a64-neg-isr-x9-add-ext-sp",
      true,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_isr_a64n4a",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_isr_a64n4a"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("movz"), int64_t{9}, int64_t{4096}, int64_t{0}),
              sexp(al_sym("bl"), "xfn_isr_a64n4b"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          ),
          al_list(
            "xfn_isr_a64n4b",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_isr_a64n4b"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
              sexp(al_sym("stur-x"), int64_t{9}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("movz"), int64_t{1}, int64_t{0}, int64_t{0}),
              sexp(al_sym("add-ext"), int64_t{0}, int64_t{31}, int64_t{1}),
              sexp(al_sym("ldur-x"), int64_t{2}, int64_t{0}, int64_t{0}),
              sexp(al_sym("ldur-x"), int64_t{9}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          )
        )
      ),
      "reads x9 as its closure environment"
    ),
    al_list(
      "a64-neg-isr-x9-ldp-post-sp",
      true,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_isr_a64n5a",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_isr_a64n5a"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("movz"), int64_t{9}, int64_t{4096}, int64_t{0}),
              sexp(al_sym("bl"), "xfn_isr_a64n5b"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          ),
          al_list(
            "xfn_isr_a64n5b",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_isr_a64n5b"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
              sexp(al_sym("stur-x"), int64_t{9}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("ldp-post"), int64_t{0}, int64_t{1}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ldur-x"), int64_t{9}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          )
        )
      ),
      "reads x9 as its closure environment"
    ),
  };
}

/// Frame-link negatives (R141): a load that may read a saved frame link (the own saved x29 through x29, its sp alias, a
/// pair, a partial or misaligned word, a caller-frame word, a stale word below sp, the caller's frame record through x29
/// of an unframed function or a catch record, a register-offset frame load) is an unknown-offset frame pointer, so the
/// store through it into the caller's frame record (its saved x30 included), its escape and its return are refused, an
/// FP/SIMD load of it is refused outright, and `ret` may not return a frame, stack or TC pointer in x0.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_frame_link_cases() {
  const auto un = "store through unknown-offset frame/TC pointer x";
  const auto rx = "ret returns a frame/stack/TC pointer in x0";
  const auto fp = "saved frame link escapes into an FP/SIMD register";
  return std::vector<AlVal>{
    al_list(
      "a64-neg-link-saved-x29-store-x30",
      true,
      xav_a64_w6_framed(
        "xfn_lnka01",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{29}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{9}, int64_t{8})
        )
      ),
      al_cat("xfn_lnka01@6: ", un, "9")
    ),
    al_list(
      "a64-neg-link-saved-x29-sp-alias",
      true,
      xav_a64_w6_framed(
        "xfn_lnka02",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{9}, int64_t{8})
        )
      ),
      al_cat("xfn_lnka02@6: ", un, "9")
    ),
    al_list(
      "a64-neg-link-below-sp-return",
      true,
      xav_a64_w6_framed(
        "xfn_lnka03",
        sexp(sexp(al_sym("ldur-x"), int64_t{0}, int64_t{31}, int64_t{-16}))
      ),
      al_cat("xfn_lnka03@7: ", rx)
    ),
    al_list(
      "a64-neg-link-caller-frame-word",
      true,
      xav_a64_w6_framed(
        "xfn_lnka04",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{29}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{9}, int64_t{8})
        )
      ),
      al_cat("xfn_lnka04@6: ", un, "9")
    ),
    al_list(
      "a64-neg-link-unframed-caller-record",
      true,
      xav_a64_dump(
        "xfn_lnka05",
        sexp(
          sexp(al_sym("lbl"), "xfn_lnka05"),
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{29}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{9}, int64_t{8}),
          sexp(al_sym("ret"))
        )
      ),
      al_cat("xfn_lnka05@3: ", un, "9")
    ),
    al_list(
      "a64-neg-link-ldp-pair",
      true,
      xav_a64_w6_framed(
        "xfn_lnka06",
        sexp(
          sexp(al_sym("ldp-off"), int64_t{9}, int64_t{10}, int64_t{29}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{9}, int64_t{8})
        )
      ),
      al_cat("xfn_lnka06@6: ", un, "9")
    ),
    al_list(
      "a64-neg-link-fp-load-d",
      true,
      xav_a64_w6_framed(
        "xfn_lnka07",
        sexp(
          sexp(al_sym("ldr-d"), int64_t{0}, int64_t{29}, int64_t{0}),
          sexp(al_sym("fmov-xd"), int64_t{9}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{9}, int64_t{8})
        )
      ),
      al_cat("xfn_lnka07@4: ", fp)
    ),
    al_list(
      "a64-neg-link-fp-load-q",
      true,
      xav_a64_w6_framed(
        "xfn_lnka08",
        sexp(
          sexp(al_sym("ldr-q"), int64_t{0}, int64_t{29}, int64_t{0}),
          sexp(al_sym("fmov-xd"), int64_t{9}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{9}, int64_t{8})
        )
      ),
      al_cat("xfn_lnka08@4: ", fp)
    ),
    al_list(
      "a64-neg-link-partial-w",
      true,
      xav_a64_w6_framed(
        "xfn_lnka09",
        sexp(
          sexp(al_sym("ldr-w"), int64_t{9}, int64_t{29}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{9}, int64_t{8})
        )
      ),
      al_cat("xfn_lnka09@6: ", un, "9")
    ),
    al_list(
      "a64-neg-link-two-hop",
      true,
      xav_a64_w6_framed(
        "xfn_lnka10",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{29}, int64_t{0}),
          sexp(al_sym("ldr-x"), int64_t{10}, int64_t{9}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{10}, int64_t{8})
        )
      ),
      al_cat("xfn_lnka10@7: ", un, "10")
    ),
    al_list(
      "a64-neg-link-copy",
      true,
      xav_a64_w6_framed(
        "xfn_lnka11",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{29}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{10}, int64_t{9}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{10}, int64_t{8})
        )
      ),
      al_cat("xfn_lnka11@7: ", un, "10")
    ),
    al_list(
      "a64-neg-link-add",
      true,
      xav_a64_w6_framed(
        "xfn_lnka12",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{29}, int64_t{0}),
          sexp(al_sym("add-i"), int64_t{10}, int64_t{9}, int64_t{8}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{10}, int64_t{0})
        )
      ),
      al_cat("xfn_lnka12@7: ", un, "10")
    ),
    al_list(
      "a64-neg-link-escape-store",
      true,
      xav_a64_w6_framed(
        "xfn_lnka13",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{29}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{9}, int64_t{31}, int64_t{0})
        )
      ),
      "xfn_lnka13@5: forbidden store escaping TC/frame/stack pointer to memory"
    ),
    al_list(
      "a64-neg-link-misaligned",
      true,
      xav_a64_w6_framed(
        "xfn_lnka14",
        sexp(
          sexp(al_sym("ldur-x"), int64_t{9}, int64_t{29}, int64_t{4}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{9}, int64_t{8})
        )
      ),
      al_cat("xfn_lnka14@6: ", un, "9")
    ),
    al_list(
      "a64-neg-link-unframed-sp-caller-word",
      true,
      xav_a64_dump(
        "xfn_lnka15",
        sexp(
          sexp(al_sym("lbl"), "xfn_lnka15"),
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{31}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{9}, int64_t{8}),
          sexp(al_sym("ret"))
        )
      ),
      al_cat("xfn_lnka15@3: ", un, "9")
    ),
    al_list(
      "a64-neg-link-catch-record-x29",
      true,
      xav_a64_w6_framed(
        "xfn_lnka16",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{28}, int64_t{208}),
          sexp(al_sym("ldr-x"), int64_t{10}, int64_t{9}, int64_t{8}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{10}, int64_t{8})
        )
      ),
      al_cat("xfn_lnka16@7: ", un, "10")
    ),
    al_list(
      "a64-neg-link-reg-offset-return",
      true,
      xav_a64_w6_framed(
        "xfn_lnka17",
        sexp(
          sexp(al_sym("movz"), int64_t{10}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ldr-rx"), int64_t{0}, int64_t{29}, int64_t{10}, int64_t{0})
        )
      ),
      al_cat("xfn_lnka17@8: ", rx)
    ),
    al_list(
      "a64-neg-ret-saved-x29",
      true,
      xav_a64_dump(
        "xfn_lnka18",
        sexp(
          sexp(al_sym("lbl"), "xfn_lnka18"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("ldr-x"), int64_t{0}, int64_t{29}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      al_cat("xfn_lnka18@6: ", rx)
    ),
    al_list(
      "a64-neg-ret-x29",
      true,
      xav_a64_dump(
        "xfn_lnka19",
        sexp(
          sexp(al_sym("lbl"), "xfn_lnka19"),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{29}),
          sexp(al_sym("ret"))
        )
      ),
      al_cat("xfn_lnka19@2: ", rx)
    ),
    al_list(
      "a64-neg-ret-sp",
      true,
      xav_a64_dump(
        "xfn_lnka20",
        sexp(
          sexp(al_sym("lbl"), "xfn_lnka20"),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{31}),
          sexp(al_sym("ret"))
        )
      ),
      al_cat("xfn_lnka20@2: ", rx)
    ),
    al_list(
      "a64-neg-ret-tc",
      true,
      xav_a64_dump(
        "xfn_lnka21",
        sexp(
          sexp(al_sym("lbl"), "xfn_lnka21"),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{28}),
          sexp(al_sym("ret"))
        )
      ),
      al_cat("xfn_lnka21@2: ", rx)
    ),
  };
}

/// Frame-link positives (R141): the saved x30 and own stack words still load, a heap word still spills, a saved x29 only
/// compared with x29 stays harmless, and the compiled multi-value publication of the caller's frame pointer (a load of
/// the saved x29 stored as the multi-value marker [x28 + 224]) still verifies.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_frame_link_pos_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-pos-link-saved-x30-compare",
      true,
      xav_a64_w6_framed(
        "xfn_lnkb01",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{29}, int64_t{8}),
          sexp(al_sym("cmp-i"), int64_t{9}, int64_t{0})
        )
      )
    ),
    al_list(
      "a64-pos-link-own-slot-reload",
      true,
      xav_a64_w6_framed(
        "xfn_lnkb02",
        sexp(
          sexp(al_sym("movz"), int64_t{9}, int64_t{7}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{9}, int64_t{31}, int64_t{0}),
          sexp(al_sym("ldr-x"), int64_t{10}, int64_t{31}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{10})
        )
      )
    ),
    al_list(
      "a64-pos-link-heap-load-spill",
      true,
      xav_a64_w6_framed(
        "xfn_lnkb03",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{9}, int64_t{31}, int64_t{0})
        )
      )
    ),
    al_list(
      "a64-pos-link-saved-x29-compare",
      true,
      xav_a64_w6_framed(
        "xfn_lnkb04",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{29}, int64_t{0}),
          sexp(al_sym("cmp-r"), int64_t{9}, int64_t{29})
        )
      )
    ),
    al_list(
      "a64-pos-link-mv-marker-caller-fp",
      true,
      xav_a64_w6_framed(
        "xfn_lnkb05",
        sexp(
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{216}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{29}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{224})
        )
      )
    ),
  };
}

/// TC-link negatives (R141b): the multi-value marker [x28 + 224] holds the caller's frame pointer (any function may
/// publish its saved x29 there), so every reload of it, and of any other private TC word, is an unknown-offset pointer
/// or refused: an FP/SIMD load whose span leaves the plain-data TC ranges (single, pair, partial, through x28, a TC
/// pointer or a register offset, own x29, the TC base, the unwind record), an acquire or exclusive load through a TC
/// pointer, a register-offset load with x28, a TC pointer or an unknown-offset pointer as base or index, and GPR loads of
/// the xa-try / sandbox unwind record [344, 400) or of spans crossing a plain range's end.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_tc_link_cases() {
  const auto un = "store through unknown-offset frame/TC pointer x";
  const auto rx = "ret returns a frame/stack/TC pointer in x0";
  const auto es = "forbidden store escaping TC/frame/stack pointer to memory";
  const auto fp = "private thread-context word escapes into an FP/SIMD register";
  const auto pub = sexp(
    sexp(al_sym("ldr-x"), int64_t{16}, int64_t{29}, int64_t{0}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{224})
  );
  return std::vector<AlVal>{
    al_list(
      "a64-neg-tcl-fp-ldr-d-marker",
      true,
      xav_a64_w6_framed(
        "xfn_tcla01",
        al_append(pub, sexp(
          sexp(al_sym("ldr-d"), int64_t{0}, int64_t{28}, int64_t{224}),
          sexp(al_sym("fmov-xd"), int64_t{9}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{9}, int64_t{8})
        ))
      ),
      al_cat("xfn_tcla01@6: ", fp)
    ),
    al_list(
      "a64-neg-tcl-fp-ldr-d-marker-ret",
      true,
      xav_a64_w6_framed(
        "xfn_tcla02",
        al_append(pub, sexp(
          sexp(al_sym("ldr-d"), int64_t{0}, int64_t{28}, int64_t{224}),
          sexp(al_sym("fmov-xd"), int64_t{0}, int64_t{0})
        ))
      ),
      al_cat("xfn_tcla02@6: ", fp)
    ),
    al_list(
      "a64-neg-tcl-fp-ldp-d-span",
      true,
      xav_a64_w6_framed(
        "xfn_tcla03",
        al_append(pub, sexp(
          sexp(al_sym("ldp-d-off"), int64_t{0}, int64_t{1}, int64_t{28}, int64_t{27}),
          sexp(al_sym("fmov-xd"), int64_t{9}, int64_t{1}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{9}, int64_t{8})
        ))
      ),
      al_cat("xfn_tcla03@6: ", fp)
    ),
    al_list(
      "a64-neg-tcl-fp-ldur-q-span",
      true,
      xav_a64_w6_framed(
        "xfn_tcla04",
        al_append(pub, sexp(
          sexp(al_sym("ldur-q"), int64_t{0}, int64_t{28}, int64_t{216}),
          sexp(al_sym("v-umov-d"), int64_t{9}, int64_t{0}, int64_t{1}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{9}, int64_t{8})
        ))
      ),
      al_cat("xfn_tcla04@6: ", fp)
    ),
    al_list(
      "a64-neg-tcl-fp-ldur-s-halves",
      true,
      xav_a64_w6_framed(
        "xfn_tcla05",
        al_append(pub, sexp(
          sexp(al_sym("ldur-s"), int64_t{0}, int64_t{28}, int64_t{224}),
          sexp(al_sym("ldur-s"), int64_t{1}, int64_t{28}, int64_t{228}),
          sexp(al_sym("fmov-xs"), int64_t{9}, int64_t{0}),
          sexp(al_sym("fmov-xs"), int64_t{10}, int64_t{1}),
          sexp(al_sym("orr-r-lsl"), int64_t{0}, int64_t{9}, int64_t{10}, int64_t{32})
        ))
      ),
      al_cat("xfn_tcla05@6: ", fp)
    ),
    al_list(
      "a64-neg-tcl-fp-tc-alias",
      true,
      xav_a64_w6_framed(
        "xfn_tcla06",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{29}, int64_t{0}),
          sexp(al_sym("add-i"), int64_t{11}, int64_t{28}, int64_t{224}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{11}, int64_t{0}),
          sexp(al_sym("ldr-d"), int64_t{0}, int64_t{11}, int64_t{0}),
          sexp(al_sym("fmov-xd"), int64_t{9}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{9}, int64_t{8})
        )
      ),
      "xfn_tcla06@6: forbidden MV count/marker store through non-x28 TC copy [x28 + 224]"
    ),
    al_list(
      "a64-neg-tcl-fp-tc-alias-load",
      true,
      xav_a64_w6_framed(
        "xfn_tcla06b",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{29}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{224}),
          sexp(al_sym("add-i"), int64_t{11}, int64_t{28}, int64_t{224}),
          sexp(al_sym("ldr-d"), int64_t{0}, int64_t{11}, int64_t{0}),
          sexp(al_sym("fmov-xd"), int64_t{9}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{9}, int64_t{8})
        )
      ),
      al_cat("xfn_tcla06b@7: ", fp)
    ),
    al_list(
      "a64-neg-tcl-fp-own-x29",
      true,
      xav_a64_w6_framed(
        "xfn_tcla07",
        sexp(
          sexp(al_sym("str-x"), int64_t{29}, int64_t{28}, int64_t{224}),
          sexp(al_sym("ldr-d"), int64_t{0}, int64_t{28}, int64_t{224}),
          sexp(al_sym("fmov-xd"), int64_t{9}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{9}, int64_t{8})
        )
      ),
      al_cat("xfn_tcla07@5: ", fp)
    ),
    al_list(
      "a64-neg-tcl-fp-tc-base",
      true,
      xav_a64_w6_framed(
        "xfn_tcla08",
        sexp(
          sexp(al_sym("ldr-d"), int64_t{0}, int64_t{28}, int64_t{0}),
          sexp(al_sym("fmov-xd"), int64_t{9}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{9}, int64_t{208})
        )
      ),
      al_cat("xfn_tcla08@4: ", fp)
    ),
    al_list(
      "a64-neg-tcl-fp-ldp-q-span",
      true,
      xav_a64_w6_framed(
        "xfn_tcla09",
        al_append(pub, sexp(
          sexp(al_sym("ldp-q-off"), int64_t{0}, int64_t{1}, int64_t{28}, int64_t{13}),
          sexp(al_sym("fmov-xd"), int64_t{9}, int64_t{1}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{9}, int64_t{8})
        ))
      ),
      al_cat("xfn_tcla09@6: ", fp)
    ),
    al_list(
      "a64-neg-tcl-fp-unwind-record",
      true,
      xav_a64_w6_framed(
        "xfn_tcla10",
        sexp(
          sexp(al_sym("ldr-d"), int64_t{0}, int64_t{28}, int64_t{344}),
          sexp(al_sym("fmov-xd"), int64_t{9}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{9}, int64_t{8})
        )
      ),
      al_cat("xfn_tcla10@4: ", fp)
    ),
    al_list(
      "a64-neg-tcl-ldar-marker",
      true,
      xav_a64_w6_framed(
        "xfn_tclb01",
        al_append(pub, sexp(
          sexp(al_sym("add-i"), int64_t{10}, int64_t{28}, int64_t{224}),
          sexp(al_sym("ldar-x"), int64_t{9}, int64_t{10}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{9}, int64_t{8})
        ))
      ),
      al_cat("xfn_tclb01@9: ", un, "9")
    ),
    al_list(
      "a64-neg-tcl-ldaxr-marker",
      true,
      xav_a64_w6_framed(
        "xfn_tclb02",
        al_append(pub, sexp(
          sexp(al_sym("add-i"), int64_t{10}, int64_t{28}, int64_t{224}),
          sexp(al_sym("ldaxr-x"), int64_t{9}, int64_t{10}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{9}, int64_t{8})
        ))
      ),
      al_cat("xfn_tclb02@9: ", un, "9")
    ),
    al_list(
      "a64-neg-tcl-ldar-w-halves",
      true,
      xav_a64_w6_framed(
        "xfn_tclb03",
        al_append(pub, sexp(
          sexp(al_sym("add-i"), int64_t{10}, int64_t{28}, int64_t{224}),
          sexp(al_sym("ldar-w"), int64_t{9}, int64_t{10}),
          sexp(al_sym("add-i"), int64_t{11}, int64_t{28}, int64_t{228}),
          sexp(al_sym("ldar-w"), int64_t{12}, int64_t{11}),
          sexp(al_sym("orr-r-lsl"), int64_t{9}, int64_t{9}, int64_t{12}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{9}, int64_t{8})
        ))
      ),
      al_cat("xfn_tclb03@12: ", un, "9")
    ),
    al_list(
      "a64-neg-tcl-ldar-ret",
      true,
      xav_a64_w6_framed(
        "xfn_tclb04",
        al_append(pub, sexp(
          sexp(al_sym("add-i"), int64_t{10}, int64_t{28}, int64_t{224}),
          sexp(al_sym("ldar-x"), int64_t{0}, int64_t{10})
        ))
      ),
      al_cat("xfn_tclb04@10: ", rx)
    ),
    al_list(
      "a64-neg-tcl-ldar-tc-base",
      true,
      xav_a64_w6_framed(
        "xfn_tclb05",
        sexp(
          sexp(al_sym("ldar-x"), int64_t{9}, int64_t{28}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{9}, int64_t{208})
        )
      ),
      al_cat("xfn_tclb05@6: ", un, "9")
    ),
    al_list(
      "a64-neg-tcl-ldr-rx-base-ret",
      true,
      xav_a64_w6_framed(
        "xfn_tclc01",
        al_append(pub, sexp(
          sexp(al_sym("movz"), int64_t{10}, int64_t{224}, int64_t{0}),
          sexp(al_sym("ldr-rx"), int64_t{0}, int64_t{28}, int64_t{10}, int64_t{0})
        ))
      ),
      al_cat("xfn_tclc01@10: ", rx)
    ),
    al_list(
      "a64-neg-tcl-ldr-rx-index-ret",
      true,
      xav_a64_w6_framed(
        "xfn_tclc02",
        al_append(pub, sexp(
          sexp(al_sym("movz"), int64_t{10}, int64_t{224}, int64_t{0}),
          sexp(al_sym("ldr-rx"), int64_t{0}, int64_t{10}, int64_t{28}, int64_t{0})
        ))
      ),
      al_cat("xfn_tclc02@10: ", rx)
    ),
    al_list(
      "a64-neg-tcl-ldr-rx-heap-launder",
      true,
      xav_a64_w6_framed(
        "xfn_tclc03",
        al_append(pub, sexp(
          sexp(al_sym("movz"), int64_t{10}, int64_t{224}, int64_t{0}),
          sexp(al_sym("ldr-rx"), int64_t{9}, int64_t{28}, int64_t{10}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{9}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ldr-x"), int64_t{11}, int64_t{0}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{11}, int64_t{8})
        ))
      ),
      al_cat("xfn_tclc03@8: ", es)
    ),
    al_list(
      "a64-neg-tcl-ldr-rd-heap-launder",
      true,
      xav_a64_w6_framed(
        "xfn_tclc04",
        al_append(pub, sexp(
          sexp(al_sym("movz"), int64_t{10}, int64_t{224}, int64_t{0}),
          sexp(al_sym("ldr-rd"), int64_t{0}, int64_t{28}, int64_t{10}, int64_t{0}),
          sexp(al_sym("fmov-xd"), int64_t{9}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{9}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ldr-x"), int64_t{11}, int64_t{0}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{11}, int64_t{8})
        ))
      ),
      al_cat("xfn_tclc04@7: ", fp)
    ),
    al_list(
      "a64-neg-tcl-ldr-rx-tc-alias-ret",
      true,
      xav_a64_w6_framed(
        "xfn_tclc05",
        al_append(pub, sexp(
          sexp(al_sym("add-i"), int64_t{11}, int64_t{28}, int64_t{200}),
          sexp(al_sym("movz"), int64_t{10}, int64_t{24}, int64_t{0}),
          sexp(al_sym("ldr-rx"), int64_t{0}, int64_t{11}, int64_t{10}, int64_t{0})
        ))
      ),
      al_cat("xfn_tclc05@11: ", rx)
    ),
    al_list(
      "a64-neg-tcl-ldr-rx-unk-index-ret",
      true,
      xav_a64_w6_framed(
        "xfn_tclc06",
        al_append(pub, sexp(
          sexp(al_sym("ldr-x"), int64_t{12}, int64_t{28}, int64_t{224}),
          sexp(al_sym("movz"), int64_t{10}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ldr-rx"), int64_t{0}, int64_t{10}, int64_t{12}, int64_t{0})
        ))
      ),
      al_cat("xfn_tclc06@11: ", rx)
    ),
    al_list(
      "a64-neg-tcl-unwind-host-x29",
      true,
      xav_a64_w6_framed(
        "xfn_tcld01",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{28}, int64_t{344}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{9}, int64_t{8})
        )
      ),
      al_cat("xfn_tcld01@6: ", un, "9")
    ),
    al_list(
      "a64-neg-tcl-unwind-host-sp-ret",
      true,
      xav_a64_w6_framed(
        "xfn_tcld02",
        sexp(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{28}, int64_t{352}))
      ),
      al_cat("xfn_tcld02@7: ", rx)
    ),
    al_list(
      "a64-neg-tcl-span-crosses-344",
      true,
      xav_a64_w6_framed(
        "xfn_tcld03",
        sexp(
          sexp(al_sym("add-i"), int64_t{11}, int64_t{28}, int64_t{320}),
          sexp(al_sym("ldur-x"), int64_t{9}, int64_t{11}, int64_t{20}),
          sexp(al_sym("str-x"), int64_t{9}, int64_t{0}, int64_t{0})
        )
      ),
      al_cat("xfn_tcld03@6: ", es)
    ),
    al_list(
      "a64-neg-tcl-span-crosses-8704",
      true,
      xav_a64_w6_framed(
        "xfn_tcld04",
        sexp(
          sexp(al_sym("add-i"), int64_t{11}, int64_t{28}, int64_t{4095}),
          sexp(al_sym("add-i"), int64_t{11}, int64_t{11}, int64_t{4095}),
          sexp(al_sym("add-i"), int64_t{11}, int64_t{11}, int64_t{510}),
          sexp(al_sym("ldur-x"), int64_t{9}, int64_t{11}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{9}, int64_t{0}, int64_t{0})
        )
      ),
      al_cat("xfn_tcld04@8: ", es)
    ),
  };
}

/// TC-link positives (R141b): plain-data TC words still load into GPR and FP/SIMD registers (single, pair, partial and
/// acquire loads, spans ending exactly at a range's end) and spill to the heap, and a GPR reload of the multi-value
/// marker may still be compared.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_tc_link_pos_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-pos-tcl-fp-plain",
      true,
      xav_a64_w6_framed(
        "xfn_tclp01",
        sexp(
          sexp(al_sym("ldr-d"), int64_t{0}, int64_t{28}, int64_t{232}),
          sexp(al_sym("ldr-q"), int64_t{1}, int64_t{28}, int64_t{512}),
          sexp(al_sym("ldp-d-off"), int64_t{2}, int64_t{3}, int64_t{28}, int64_t{29}),
          sexp(al_sym("ldur-s"), int64_t{4}, int64_t{28}, int64_t{216}),
          sexp(al_sym("ldr-d"), int64_t{5}, int64_t{28}, int64_t{328}),
          sexp(al_sym("ldp-q-off"), int64_t{6}, int64_t{7}, int64_t{28}, int64_t{33})
        )
      )
    ),
    al_list(
      "a64-pos-tcl-acquire-plain",
      true,
      xav_a64_w6_framed(
        "xfn_tclp02",
        sexp(
          sexp(al_sym("add-i"), int64_t{10}, int64_t{28}, int64_t{232}),
          sexp(al_sym("ldar-x"), int64_t{9}, int64_t{10}),
          sexp(al_sym("str-x"), int64_t{9}, int64_t{0}, int64_t{0}),
          sexp(al_sym("add-i"), int64_t{11}, int64_t{28}, int64_t{512}),
          sexp(al_sym("ldaxr-w"), int64_t{12}, int64_t{11}),
          sexp(al_sym("str-x"), int64_t{12}, int64_t{0}, int64_t{8})
        )
      )
    ),
    al_list(
      "a64-pos-tcl-gpr-plain",
      true,
      xav_a64_w6_framed(
        "xfn_tclp03",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{28}, int64_t{216}),
          sexp(al_sym("str-x"), int64_t{9}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ldr-x"), int64_t{10}, int64_t{28}, int64_t{336}),
          sexp(al_sym("str-x"), int64_t{10}, int64_t{0}, int64_t{8}),
          sexp(al_sym("ldr-x"), int64_t{11}, int64_t{28}, int64_t{320}),
          sexp(al_sym("str-x"), int64_t{11}, int64_t{0}, int64_t{16}),
          sexp(al_sym("add-i12"), int64_t{13}, int64_t{28}, int64_t{15}),
          sexp(al_sym("ldr-x"), int64_t{12}, int64_t{13}, int64_t{4056}),
          sexp(al_sym("str-x"), int64_t{12}, int64_t{0}, int64_t{24})
        )
      )
    ),
    al_list(
      "a64-pos-tcl-span-edges",
      true,
      xav_a64_w6_framed(
        "xfn_tclp04",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{28}, int64_t{256}),
          sexp(al_sym("str-x"), int64_t{9}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ldr-x"), int64_t{10}, int64_t{28}, int64_t{8696}),
          sexp(al_sym("str-x"), int64_t{10}, int64_t{0}, int64_t{8}),
          sexp(al_sym("ldr-x"), int64_t{11}, int64_t{28}, int64_t{496}),
          sexp(al_sym("str-x"), int64_t{11}, int64_t{0}, int64_t{16}),
          sexp(al_sym("ldr-x"), int64_t{12}, int64_t{28}, int64_t{168}),
          sexp(al_sym("str-x"), int64_t{12}, int64_t{0}, int64_t{24})
        )
      )
    ),
    al_list(
      "a64-pos-tcl-marker-compare",
      true,
      xav_a64_w6_framed(
        "xfn_tclp05",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{224}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{29})
        )
      )
    ),
  };
}

/// Negatives (R141c): an `adr-lbl` result holds a symbolic code-address marker, never a byte offset, so adding one
/// label address to x28, x29, sp or an exact stack pointer and subtracting another (both markers cancel in the verifier,
/// not at run time) yields an unknown-offset pointer; and a catch handler starts with x9 (the popped record), x19..x25
/// and every x8..x27 that held a frame, TC or catch pointer before the throw as unknown-offset pointers, and x16 (the
/// handler address) static-address tainted.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_r141c_cases() {
  const auto un = "store through unknown-offset frame/TC pointer x";
  const auto rx = "ret returns a frame/stack/TC pointer in x0";
  const auto es = "forbidden store escaping TC/frame/stack pointer to memory";
  const auto pub = sexp(
    sexp(al_sym("ldr-x"), int64_t{16}, int64_t{29}, int64_t{0}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{224})
  );
  const auto lb = sexp(
    sexp(al_sym("lbl"), ".L1"),
    sexp(al_sym("nop")),
    sexp(al_sym("nop")),
    sexp(al_sym("lbl"), ".L2"),
    sexp(al_sym("adr-lbl"), int64_t{11}, ".L1"),
    sexp(al_sym("adr-lbl"), int64_t{12}, ".L2")
  );
  const auto ld = sexp(
    sexp(al_sym("str-x"), int64_t{9}, int64_t{0}, int64_t{0}),
    sexp(al_sym("ldr-x"), int64_t{11}, int64_t{0}, int64_t{0}),
    sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
    sexp(al_sym("str-x"), int64_t{0}, int64_t{11}, int64_t{8})
  );
  return std::vector<AlVal>{
    al_list(
      "a64-neg-r141c-lbl-tc-marker-ret",
      true,
      xav_a64_w6_framed(
        "xfn_r141c01",
        al_append(pub, al_append(lb, sexp(
          sexp(al_sym("add-r"), int64_t{10}, int64_t{28}, int64_t{11}),
          sexp(al_sym("sub-r"), int64_t{10}, int64_t{10}, int64_t{12}),
          sexp(al_sym("ldr-x"), int64_t{0}, int64_t{10}, int64_t{232})
        )))
      ),
      al_cat("xfn_r141c01@17: ", rx)
    ),
    al_list(
      "a64-neg-r141c-lbl-tc-marker-launder",
      true,
      xav_a64_w6_framed(
        "xfn_r141c02",
        al_append(pub, al_append(lb, al_append(sexp(
          sexp(al_sym("add-r"), int64_t{10}, int64_t{28}, int64_t{11}),
          sexp(al_sym("sub-r"), int64_t{10}, int64_t{10}, int64_t{12}),
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{10}, int64_t{232})
        ), ld)))
      ),
      al_cat("xfn_r141c02@15: ", es)
    ),
    al_list(
      "a64-neg-r141c-lbl-tc-marker-fp",
      true,
      xav_a64_w6_framed(
        "xfn_r141c03",
        al_append(pub, al_append(lb, sexp(
          sexp(al_sym("add-r"), int64_t{10}, int64_t{28}, int64_t{11}),
          sexp(al_sym("sub-r"), int64_t{10}, int64_t{10}, int64_t{12}),
          sexp(al_sym("ldr-d"), int64_t{0}, int64_t{10}, int64_t{232}),
          sexp(al_sym("fmov-xd"), int64_t{0}, int64_t{0})
        )))
      ),
      "xfn_r141c03@14: saved frame link escapes into an FP/SIMD register"
    ),
    al_list(
      "a64-neg-r141c-lbl-x29-link",
      true,
      xav_a64_w6_framed(
        "xfn_r141c04",
        al_append(lb, al_append(sexp(
          sexp(al_sym("add-r"), int64_t{10}, int64_t{29}, int64_t{12}),
          sexp(al_sym("sub-r"), int64_t{10}, int64_t{10}, int64_t{11}),
          sexp(al_sym("ldur-x"), int64_t{9}, int64_t{10}, int64_t{-8})
        ), ld))
      ),
      al_cat("xfn_r141c04@13: ", es)
    ),
    al_list(
      "a64-neg-r141c-lbl-unwind-record",
      true,
      xav_a64_w6_framed(
        "xfn_r141c05",
        al_append(lb, al_append(sexp(
          sexp(al_sym("add-r"), int64_t{10}, int64_t{28}, int64_t{12}),
          sexp(al_sym("sub-r"), int64_t{10}, int64_t{10}, int64_t{11}),
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{10}, int64_t{336})
        ), ld))
      ),
      al_cat("xfn_r141c05@13: ", es)
    ),
    al_list(
      "a64-neg-r141c-lbl-fn-entry",
      true,
      xav_a64_dump2(
        "xfn_r141c06",
        sexp(
          sexp(al_sym("lbl"), "xfn_r141c06"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{29}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{224}),
          sexp(al_sym("adr-lbl"), int64_t{11}, "xfn_w6sib"),
          sexp(al_sym("adr-lbl"), int64_t{12}, "xfn_r141c06"),
          sexp(al_sym("add-r"), int64_t{10}, int64_t{28}, int64_t{11}),
          sexp(al_sym("sub-r"), int64_t{10}, int64_t{10}, int64_t{12}),
          sexp(al_sym("ldr-x"), int64_t{0}, int64_t{10}, int64_t{232}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      al_cat("xfn_r141c06@11: ", rx)
    ),
    al_list(
      "a64-neg-r141c-lbl-sp-ext",
      true,
      xav_a64_dump(
        "xfn_r141c07",
        al_cons(sexp(al_sym("lbl"), "xfn_r141c07"), al_cons(sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}), al_append(lb, sexp(
          sexp(al_sym("add-ext"), int64_t{10}, int64_t{31}, int64_t{12}),
          sexp(al_sym("sub-ext"), int64_t{10}, int64_t{10}, int64_t{11}),
          sexp(al_sym("ldr-x"), int64_t{0}, int64_t{10}, int64_t{8}),
          sexp(al_sym("add-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("ret"))
        ))))
      ),
      al_cat("xfn_r141c07@12: ", rx)
    ),
    al_list(
      "a64-neg-r141c-catch-x19-link",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r141c08",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{19}, int64_t{29}, int64_t{0}),
          sexp(al_sym("b"), "rt_prim_oob")
        ),
        sexp(
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{19}, int64_t{8})
        )
      ),
      al_cat("xfn_r141c08@38: ", un, "19")
    ),
    al_list(
      "a64-neg-r141c-catch-x20-tc",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r141c09",
        sexp(sexp(al_sym("mov-rr"), int64_t{20}, int64_t{28}), sexp(al_sym("b"), "rt_prim_oob")),
        sexp(
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{20}, int64_t{496})
        )
      ),
      al_cat("xfn_r141c09@38: ", un, "20")
    ),
    al_list(
      "a64-neg-r141c-catch-x19-ret",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r141c10",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{19}, int64_t{29}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_car"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16})
        ),
        sexp(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{19}))
      ),
      al_cat("xfn_r141c10@50: ", rx)
    ),
    al_list(
      "a64-neg-r141c-catch-x9-record",
      true,
      xav_a64_r141c_x9_catch(
        "xfn_r141c11",
        sexp(
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{9}, int64_t{24})
        )
      ),
      al_cat("xfn_r141c11@38: ", un, "9")
    ),
    al_list(
      "a64-neg-r141c-catch-x22-thrower",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r141c16",
        sexp(sexp(al_sym("bl"), "rt_b_car")),
        sexp(
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{22}, int64_t{0})
        )
      ),
      al_cat("xfn_r141c16@37: ", un, "22")
    ),
    al_list(
      "a64-neg-r141c-catch-x10-scratch",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r141c12",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{10}, int64_t{29}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_car")
        ),
        sexp(
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{10}, int64_t{8})
        )
      ),
      al_cat("xfn_r141c12@38: ", un, "10")
    ),
    al_list(
      "a64-neg-r141c-catch-x11-trap",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r141c13",
        sexp(
          sexp(al_sym("add-i"), int64_t{11}, int64_t{29}, int64_t{0}),
          sexp(al_sym("cbz"), int64_t{4}, "rt_prim_oob")
        ),
        sexp(
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{11}, int64_t{8})
        )
      ),
      al_cat("xfn_r141c13@38: ", un, "11")
    ),
    al_list(
      "a64-neg-r141c-catch-x21-stack",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r141c14",
        sexp(
          sexp(al_sym("add-i"), int64_t{21}, int64_t{31}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_car"),
          sexp(al_sym("ldur-x"), int64_t{21}, int64_t{29}, int64_t{-32})
        ),
        sexp(
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{21}, int64_t{0})
        )
      ),
      al_cat("xfn_r141c14@39: ", un, "21")
    ),
    al_list(
      "a64-neg-r141c-catch-x16-label",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r141c15",
        sexp(sexp(al_sym("bl"), "rt_b_car")),
        sexp(
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{16}, int64_t{0})
        )
      ),
      "xfn_r141c15@37: forbidden store through static code/data label address x16"
    ),
  };
}

/// Build `xav-a64-w6-catch-fn` around the protected call `bl rt_b_car` with an x9 write ahead of the prologue, so a
/// handler that reads x9 does not make the function an entry reader of a closure environment.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_r141c_x9_catch(std::string fname, std::vector<AlVal> hnd) {
  const auto is = al_nth(int64_t{4}, al_head(al_nth(int64_t{4}, xav_a64_w6_catch_fn(fname, sexp(sexp(al_sym("bl"), "rt_b_car")), hnd))));
  return xav_a64_dump(
    fname,
    al_cons(al_head(is), al_cons(sexp(al_sym("movz"), int64_t{9}, int64_t{0}, int64_t{0}), al_tail(is)))
  );
}

/// Positives (R141c): non-negative constants still give exact TC and frame offsets, and a handler may use the delivered
/// x0 and rewrite x9 and the callee-saved registers while pre-throw pointers it never reads stay unused.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_r141c_pos_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-pos-r141c-const-offsets",
      true,
      xav_a64_w6_framed(
        "xfn_r141cp1",
        sexp(
          sexp(al_sym("movz"), int64_t{11}, int64_t{232}, int64_t{0}),
          sexp(al_sym("add-r"), int64_t{10}, int64_t{28}, int64_t{11}),
          sexp(al_sym("ldr-x"), int64_t{0}, int64_t{10}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{11}, int64_t{16}, int64_t{0}),
          sexp(al_sym("add-r"), int64_t{10}, int64_t{31}, int64_t{11}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{10}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{11}, int64_t{8}, int64_t{0}),
          sexp(al_sym("sub-r"), int64_t{10}, int64_t{29}, int64_t{11}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{10}, int64_t{0})
        )
      )
    ),
    al_list(
      "a64-pos-r141c-catch-handler",
      true,
      xav_a64_r141c_x9_catch(
        "xfn_r141cp2",
        sexp(
          sexp(al_sym("mov-rr"), int64_t{3}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{9}, int64_t{1}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{19}, int64_t{0}, int64_t{0}),
          sexp(al_sym("orr-r"), int64_t{0}, int64_t{19}, int64_t{9}),
          sexp(al_sym("str-x"), int64_t{3}, int64_t{31}, int64_t{0})
        )
      )
    ),
    al_list(
      "a64-pos-r141c-catch-unused-ptrs",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r141cp3",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{1}, int64_t{29}, int64_t{0}),
          sexp(al_sym("add-i"), int64_t{11}, int64_t{29}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{12}, int64_t{28}),
          sexp(al_sym("bl"), "rt_b_car")
        ),
        sexp(sexp(al_sym("mov-rr"), int64_t{3}, int64_t{0}))
      )
    ),
    al_list(
      "a64-pos-r141c-catch-mv-receive",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r141cp4",
        sexp(sexp(al_sym("bl"), "rt_b_car")),
        sexp(
          sexp(al_sym("ldp-off"), int64_t{17}, int64_t{16}, int64_t{28}, int64_t{27}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{29}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ccmp-i"), int64_t{17}, int64_t{1}, int64_t{4}, "eq"),
          sexp(al_sym("csel"), int64_t{1}, int64_t{1}, int64_t{16}, "gt"),
          sexp(al_sym("ccmp-i"), int64_t{17}, int64_t{2}, int64_t{4}, "gt"),
          sexp(al_sym("csel"), int64_t{2}, int64_t{2}, int64_t{16}, "gt"),
          sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
          sexp(al_sym("stp-off"), int64_t{1}, int64_t{2}, int64_t{0}, int64_t{0})
        )
      )
    ),
  };
}

/// Run all synthetic positive AArch64 fixtures under Tier A (and Tier B where marked).
// local
[[nodiscard]] std::tuple<bool, int64_t, std::optional<std::string>> xav_a64_run_pos_loop(std::vector<AlVal> cases, std::vector<AlVal> rt_a, std::vector<AlVal> rt_b, int64_t cnt) {
  if (al_list_empty(cases)) {
    return std::make_tuple(true, cnt, std::nullopt);
  } else {
    const auto c = al_head(cases);
    const auto nm = al_nth(int64_t{0}, c);
    const auto also_b = al_nth(int64_t{1}, c);
    const auto dump = al_nth(int64_t{2}, c);
    const auto [ok1, m1, _a1, _f1, _i1] = xav_a64_verify_form_rt(dump, rt_a);
    if (al_is_null(ok1)) {
      return std::make_tuple(false, cnt, al_cat("A64 positive failed (Tier A): ", nm, " -> ", m1));
    } else if (al_truthy(also_b)) {
      const auto [ok2, m2, _a2, _f2, _i2] = xav_a64_verify_form_rt(dump, rt_b);
      if (al_is_null(ok2)) {
        return std::make_tuple(false, cnt, al_cat("A64 positive failed (Tier B): ", nm, " -> ", m2));
      } else {
        return xav_a64_run_pos_loop(al_tail(cases), rt_a, rt_b, al_fx_add(cnt, int64_t{1}));
      }
    } else {
      return xav_a64_run_pos_loop(al_tail(cases), rt_a, rt_b, al_fx_add(cnt, int64_t{1}));
    }
  }
}

/// Run all synthetic negative AArch64 fixtures and verify every case fails with its expected substring.
// local
[[nodiscard]] std::tuple<bool, int64_t, std::optional<std::string>> xav_a64_run_neg_loop(std::vector<AlVal> cases, std::vector<AlVal> rt_a, std::vector<AlVal> rt_b, int64_t cnt) {
  if (al_list_empty(cases)) {
    return std::make_tuple(true, cnt, std::nullopt);
  } else {
    const auto c = al_head(cases);
    const auto nm = al_nth(int64_t{0}, c);
    const auto strict_only = al_nth(int64_t{1}, c);
    const auto dump = al_nth(int64_t{2}, c);
    const auto want = al_nth(int64_t{3}, c);
    const auto tbls = (al_truthy(strict_only) ? rt_b : rt_a);
    const auto [ok, msg, _a, _f, _i] = xav_a64_verify_form_rt(dump, tbls);
    if (al_truthy(ok)) {
      return std::make_tuple(false, cnt, al_cat("A64 negative unexpectedly passed: ", nm));
    } else if (!(al_truthy(xav_str_contains_p(msg, want)))) {
      return std::make_tuple(false, cnt, al_cat("A64 negative wrong reason: ", nm, " (want \"", want, "\", got \"", msg, "\")"));
    } else {
      return xav_a64_run_neg_loop(al_tail(cases), rt_a, rt_b, al_fx_add(cnt, int64_t{1}));
    }
  }
}

/// Extract the quoted Typed Alien-S module list from `(def xa-os-s-kernel-mod-src () '(...))` in `forms`.
// local
[[nodiscard]] AlVal xav_a64_find_os_s_mod(auto forms) {
  if (!al_is_pair(forms)) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto f = al_head(forms);
    return (al_is_pair(f) &&
      (xav_list_len(f) >= int64_t{4}) &&
      al_equal(xav_air_id(al_nth(int64_t{0}, f)), "def") &&
      al_equal(xav_air_id(al_nth(int64_t{1}, f)), "xa-os-s-kernel-mod-src") &&
      al_is_pair(al_nth(int64_t{3}, f)) &&
      al_equal(xav_air_id(al_head(al_nth(int64_t{3}, f))), "quote"));
  }())) {
    return al_nth(int64_t{1}, al_nth(int64_t{3}, al_head(forms)));
  } else {
    return xav_a64_find_os_s_mod(al_tail(forms));
  }
}

/// Serialize a list of top-level forms into newline-separated S-expression source text.
// local
[[nodiscard]] std::string xav_a64_forms_to_src_loop(std::vector<AlVal> xs, std::vector<AlVal> acc) {
  if (al_list_empty(xs)) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    return xav_a64_forms_to_src_loop(
      al_tail(xs),
      al_cons("\n", al_cons(al_format_sexp(al_head(xs)), acc))
    );
  }
}

/// Verify real compiled AArch64 MIR dumps of `examples/hello_pure.aln`, `examples/alien_os/os_kernel.aln`
/// (Tier B --strict-unpriv), and `tests/alien_s_os_selftest.aln` Layer-0 kernel module (Tier B --strict-unpriv).
// local
// effects: (!fs !exec !try)
[[nodiscard]] std::tuple<bool, int64_t, int64_t, std::vector<AlVal>, std::optional<std::string>> xav_a64_run_real_dumps(std::string comp, std::string td, std::vector<AlVal> rt_a, std::vector<AlVal> rt_b, auto verbose) {
  const auto os_path = "examples/alien_os/os_kernel.aln";
  const auto s_path = "tests/alien_s_os_selftest.aln";
  const auto hp_path = "examples/hello_pure.aln";
  const auto os_bundle = xav_path_join(td, "a64_os_kernel_bundle.aln");
  const auto s_mod_file = xav_path_join(td, "a64_alien_s_os_mod.aln");
  if (!(al_truthy(xav_file_exists_p(hp_path)) &&
    al_truthy(xav_file_exists_p(os_path)) &&
    al_truthy(xav_file_exists_p(s_path)) &&
    al_truthy(xav_file_exists_p("lib/json_scan.aln")) &&
    al_truthy(xav_file_exists_p("lib/json.aln")) &&
    al_truthy(xav_file_exists_p("lib/str.aln")) &&
    al_truthy(xav_file_exists_p("lib/os_sys.aln")) &&
    al_truthy(xav_file_exists_p("lib/os_vfs.aln")))) {
    return std::make_tuple(false, int64_t{0}, int64_t{0}, {}, "missing real AArch64 self-test source file");
  } else {
    const auto os_src = al_bytes_concat(al_list(
      al_read_file("lib/json_scan.aln"),
      "\n",
      al_read_file("lib/json.aln"),
      "\n",
      al_read_file("lib/str.aln"),
      "\n",
      al_read_file("lib/os_sys.aln"),
      "\n",
      al_read_file("lib/os_vfs.aln"),
      "\n",
      al_read_file(os_path)
    ));
    [[maybe_unused]] const auto _w1 = al_write_file(os_bundle, os_src);
    const auto s_parsed = al_parse_lisp(al_read_file(s_path));
    const auto s_mod = xav_a64_find_os_s_mod(s_parsed);
    if (!al_is_pair(s_mod)) {
      return std::make_tuple(false, int64_t{0}, int64_t{0}, {}, "could not extract xa-os-s-kernel-mod-src from tests/alien_s_os_selftest.aln");
    } else {
      [[maybe_unused]] const auto _w2 = al_write_file(s_mod_file, xav_a64_forms_to_src_loop(s_mod, {}));
      const auto [ok1, m1, _a1, mf1, mi1] = xav_a64_verify_lisp_rt(comp, hp_path, td, "st_a64_hp", nullptr, rt_a);
      if (al_is_null(ok1)) {
        return std::make_tuple(false, int64_t{0}, int64_t{0}, {}, al_cat("A64 real dump hello_pure -O1 failed: ", m1));
      } else {
        const auto [ok2, m2, _a2, mf2, mi2] = xav_a64_verify_lisp_rt(comp, os_bundle, td, "st_a64_os_o1", nullptr, rt_b);
        if (al_is_null(ok2)) {
          return std::make_tuple(false, int64_t{0}, int64_t{0}, {}, al_cat("A64 real dump os_kernel -O1 (--strict-unpriv) failed: ", m2));
        } else {
          const auto [ok3, m3, _a3, mf3, mi3] = xav_a64_verify_lisp_rt(comp, os_bundle, td, "st_a64_os_o2", true, rt_b);
          if (al_is_null(ok3)) {
            return std::make_tuple(false, int64_t{0}, int64_t{0}, {}, al_cat("A64 real dump os_kernel -O2 (--strict-unpriv) failed: ", m3));
          } else {
            const auto [ok4, m4, _a4, mf4, mi4] = xav_a64_verify_s_lisp_rt(comp, s_mod_file, td, "st_a64_s_os", rt_b);
            if (al_is_null(ok4)) {
              return std::make_tuple(false, int64_t{0}, int64_t{0}, {}, al_cat("A64 real dump alien_s_os_selftest (--strict-unpriv) failed: ", m4));
            } else {
              const auto tot_f = al_fx_add(mf1, al_fx_add(mf2, al_fx_add(mf3, mf4)));
              const auto tot_i = al_fx_add(mi1, al_fx_add(mi2, al_fx_add(mi3, mi4)));
              const auto logs = [&]() -> AlVal {
                if (al_truthy(verbose)) {
                  return al_list(
                    al_cat("  [OK] A64 hello_pure -O1: fns=", al_str(mf1), " insts=", al_str(mi1)),
                    al_cat("  [OK] A64 os_kernel -O1 (--strict-unpriv): fns=", al_str(mf2), " insts=", al_str(mi2)),
                    al_cat("  [OK] A64 os_kernel -O2 (--strict-unpriv): fns=", al_str(mf3), " insts=", al_str(mi3)),
                    al_cat("  [OK] A64 alien_s_os_selftest (--strict-unpriv): fns=", al_str(mf4), " insts=", al_str(mi4))
                  );
                } else {
                  return nullptr;
                }
              }();
              return std::make_tuple(true, tot_f, tot_i, logs, std::nullopt);
            }
          }
        }
      }
    }
  }
}

/// AArch64 negative cases refusing the x86-64-only raw-pointer vector scratch helpers (direct `bl` and `adr-lbl`).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_vscr_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-neg-vscr-fma-v2f64",
      true,
      xav_a64_w6_framed(
        "xfn_a64vscr1",
        sexp(
          sexp(al_sym("add-i"), int64_t{0}, int64_t{29}, int64_t{0}),
          sexp(al_sym("bl"), "rt_fma_soft_v2f64"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0})
        )
      ),
      "x86-64-only scratch helper on AArch64: rt_fma_soft_v2f64"
    ),
    al_list(
      "a64-neg-vscr-fma-v4f32",
      true,
      xav_a64_w6_framed(
        "xfn_a64vscr2",
        sexp(
          sexp(al_sym("add-i"), int64_t{0}, int64_t{29}, int64_t{0}),
          sexp(al_sym("bl"), "rt_fma_soft_v4f32"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0})
        )
      ),
      "x86-64-only scratch helper on AArch64: rt_fma_soft_v4f32"
    ),
    al_list(
      "a64-neg-vscr-f16-narrow",
      true,
      xav_a64_w6_framed(
        "xfn_a64vscr3",
        sexp(
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{28}),
          sexp(al_sym("bl"), "rt_f16_narrow_v"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0})
        )
      ),
      "x86-64-only scratch helper on AArch64: rt_f16_narrow_v"
    ),
    al_list(
      "a64-neg-vscr-f16-widen",
      true,
      xav_a64_w6_framed(
        "xfn_a64vscr4",
        sexp(
          sexp(al_sym("add-i"), int64_t{0}, int64_t{29}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{999}, int64_t{0}),
          sexp(al_sym("bl"), "rt_f16_widen_v"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0})
        )
      ),
      "x86-64-only scratch helper on AArch64: rt_f16_widen_v"
    ),
    al_list(
      "a64-neg-vscr-adr-lbl",
      true,
      xav_a64_w6_framed(
        "xfn_a64vscr5",
        sexp(
          sexp(al_sym("adr-lbl"), int64_t{10}, "rt_fma_soft_v2f64"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0})
        )
      ),
      "forbidden adr-lbl of runtime data or internal label: rt_fma_soft_v2f64"
    ),
  };
}

/// Synthetic AArch64 CT-verifier SIMD taint cases: secret in vn (pos 3) or vm (pos 4) must taint public vd (pos 2)
/// through v-smin/v-smax/v-sub/v-and and trip the cbz sink, and v-fsub must reject a secret operand as an FP sink.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_ct_simd_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-ct-v-smin-vn",
      "xfn_ct_smin1",
      "secret",
      sexp(
        sexp(al_sym("lbl"), "xfn_ct_smin1"),
        sexp(al_sym("fmov-dx"), int64_t{1}, int64_t{0}),
        sexp(al_sym("v-movi0"), int64_t{2}),
        sexp(al_sym("v-movi0"), int64_t{3}),
        sexp(al_sym("v-smin"), al_sym("s4"), int64_t{3}, int64_t{1}, int64_t{2}),
        sexp(al_sym("fmov-xd"), int64_t{2}, int64_t{3}),
        sexp(al_sym("cbz"), int64_t{2}, "L1"),
        sexp(al_sym("lbl"), "L1"),
        sexp(al_sym("ret"))
      )
    ),
    al_list(
      "a64-ct-v-smin-vm",
      "xfn_ct_smin2",
      "secret",
      sexp(
        sexp(al_sym("lbl"), "xfn_ct_smin2"),
        sexp(al_sym("fmov-dx"), int64_t{1}, int64_t{0}),
        sexp(al_sym("v-movi0"), int64_t{2}),
        sexp(al_sym("v-movi0"), int64_t{3}),
        sexp(al_sym("v-smin"), al_sym("s4"), int64_t{3}, int64_t{2}, int64_t{1}),
        sexp(al_sym("fmov-xd"), int64_t{2}, int64_t{3}),
        sexp(al_sym("cbz"), int64_t{2}, "L1"),
        sexp(al_sym("lbl"), "L1"),
        sexp(al_sym("ret"))
      )
    ),
    al_list(
      "a64-ct-v-smax-vn",
      "xfn_ct_smax1",
      "secret",
      sexp(
        sexp(al_sym("lbl"), "xfn_ct_smax1"),
        sexp(al_sym("fmov-dx"), int64_t{1}, int64_t{0}),
        sexp(al_sym("v-movi0"), int64_t{2}),
        sexp(al_sym("v-movi0"), int64_t{3}),
        sexp(al_sym("v-smax"), al_sym("s4"), int64_t{3}, int64_t{1}, int64_t{2}),
        sexp(al_sym("fmov-xd"), int64_t{2}, int64_t{3}),
        sexp(al_sym("cbz"), int64_t{2}, "L1"),
        sexp(al_sym("lbl"), "L1"),
        sexp(al_sym("ret"))
      )
    ),
    al_list(
      "a64-ct-v-smax-vm",
      "xfn_ct_smax2",
      "secret",
      sexp(
        sexp(al_sym("lbl"), "xfn_ct_smax2"),
        sexp(al_sym("fmov-dx"), int64_t{1}, int64_t{0}),
        sexp(al_sym("v-movi0"), int64_t{2}),
        sexp(al_sym("v-movi0"), int64_t{3}),
        sexp(al_sym("v-smax"), al_sym("s4"), int64_t{3}, int64_t{2}, int64_t{1}),
        sexp(al_sym("fmov-xd"), int64_t{2}, int64_t{3}),
        sexp(al_sym("cbz"), int64_t{2}, "L1"),
        sexp(al_sym("lbl"), "L1"),
        sexp(al_sym("ret"))
      )
    ),
    al_list(
      "a64-ct-v-sub-vn",
      "xfn_ct_sub1",
      "secret",
      sexp(
        sexp(al_sym("lbl"), "xfn_ct_sub1"),
        sexp(al_sym("fmov-dx"), int64_t{1}, int64_t{0}),
        sexp(al_sym("v-movi0"), int64_t{2}),
        sexp(al_sym("v-movi0"), int64_t{3}),
        sexp(al_sym("v-sub"), al_sym("s4"), int64_t{3}, int64_t{1}, int64_t{2}),
        sexp(al_sym("fmov-xd"), int64_t{2}, int64_t{3}),
        sexp(al_sym("cbz"), int64_t{2}, "L1"),
        sexp(al_sym("lbl"), "L1"),
        sexp(al_sym("ret"))
      )
    ),
    al_list(
      "a64-ct-v-sub-vm",
      "xfn_ct_sub2",
      "secret",
      sexp(
        sexp(al_sym("lbl"), "xfn_ct_sub2"),
        sexp(al_sym("fmov-dx"), int64_t{1}, int64_t{0}),
        sexp(al_sym("v-movi0"), int64_t{2}),
        sexp(al_sym("v-movi0"), int64_t{3}),
        sexp(al_sym("v-sub"), al_sym("s4"), int64_t{3}, int64_t{2}, int64_t{1}),
        sexp(al_sym("fmov-xd"), int64_t{2}, int64_t{3}),
        sexp(al_sym("cbz"), int64_t{2}, "L1"),
        sexp(al_sym("lbl"), "L1"),
        sexp(al_sym("ret"))
      )
    ),
    al_list(
      "a64-ct-v-and-vn",
      "xfn_ct_and1",
      "secret",
      sexp(
        sexp(al_sym("lbl"), "xfn_ct_and1"),
        sexp(al_sym("fmov-dx"), int64_t{1}, int64_t{0}),
        sexp(al_sym("v-movi0"), int64_t{2}),
        sexp(al_sym("v-movi0"), int64_t{3}),
        sexp(al_sym("v-and"), al_sym("b16"), int64_t{3}, int64_t{1}, int64_t{2}),
        sexp(al_sym("fmov-xd"), int64_t{2}, int64_t{3}),
        sexp(al_sym("cbz"), int64_t{2}, "L1"),
        sexp(al_sym("lbl"), "L1"),
        sexp(al_sym("ret"))
      )
    ),
    al_list(
      "a64-ct-v-and-vm",
      "xfn_ct_and2",
      "secret",
      sexp(
        sexp(al_sym("lbl"), "xfn_ct_and2"),
        sexp(al_sym("fmov-dx"), int64_t{1}, int64_t{0}),
        sexp(al_sym("v-movi0"), int64_t{2}),
        sexp(al_sym("v-movi0"), int64_t{3}),
        sexp(al_sym("v-and"), al_sym("b16"), int64_t{3}, int64_t{2}, int64_t{1}),
        sexp(al_sym("fmov-xd"), int64_t{2}, int64_t{3}),
        sexp(al_sym("cbz"), int64_t{2}, "L1"),
        sexp(al_sym("lbl"), "L1"),
        sexp(al_sym("ret"))
      )
    ),
    al_list(
      "a64-ct-v-fsub-fp-sink",
      "xfn_ct_fsub1",
      "floating-point MIR opcode v-fsub",
      sexp(
        sexp(al_sym("lbl"), "xfn_ct_fsub1"),
        sexp(al_sym("fmov-dx"), int64_t{1}, int64_t{0}),
        sexp(al_sym("v-movi0"), int64_t{2}),
        sexp(al_sym("v-movi0"), int64_t{3}),
        sexp(al_sym("v-fsub"), al_sym("s4"), int64_t{3}, int64_t{1}, int64_t{2}),
        sexp(al_sym("ret"))
      )
    ),
  };
}

/// Run every AArch64 CT SIMD taint case via `xcb-check-mir`, asserting each rejects with its expected violation substring.
// local
[[nodiscard]] std::tuple<bool, int64_t, std::optional<std::string>> xav_a64_run_ct_simd_loop(std::vector<AlVal> cases, std::vector<AlVal> rt_a, int64_t cnt) {
  if (al_list_empty(cases)) {
    return std::make_tuple(true, cnt, std::nullopt);
  } else {
    const auto c = al_head(cases);
    const auto nm = al_nth(int64_t{0}, c);
    const auto lbl = al_nth(int64_t{1}, c);
    const auto want = al_nth(int64_t{2}, c);
    const auto insts = al_nth(int64_t{3}, c);
    const auto mir = al_list(al_list(lbl, int64_t{0}, int64_t{0}, true, insts));
    const auto [ok, msg, viols] = xcb_check_mir(nullptr, mir, lbl, al_list(int64_t{0}), AlMap{}, nullptr, rt_a, "a64");
    const auto joined = al_bytes_concat(xav_list_fold(
      [=](std::vector<AlVal> acc, auto v) -> std::vector<AlVal> {
        return al_cons(al_str(v), al_cons(" ", acc));
      },
      nullptr,
      viols
    ));
    if (al_truthy(ok)) {
      return std::make_tuple(false, cnt, al_cat("A64 CT SIMD negative unexpectedly passed: ", nm));
    } else if (!(al_truthy(xav_str_contains_p(joined, want)))) {
      return std::make_tuple(false, cnt, al_cat("A64 CT SIMD wrong reason: ", nm, " (want \"", want, "\", got \"", joined, "\" / ", msg, ")"));
    } else {
      return xav_a64_run_ct_simd_loop(al_tail(cases), rt_a, al_fx_add(cnt, int64_t{1}));
    }
  }
}

/// Positive A64-W2 D4a fixtures: fixed-op TTBR0_EL1, TLBI ASIDE1IS/VAE1IS, DAIFSet/Clr #2, SGI, CNTVCT in non-strict mode.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_w2_d4a_pos_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-pos-d4a-ttbr0",
      nullptr,
      xav_a64_dump(
        "xfn_a64w2p1",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64w2p1"),
          sexp(al_sym("mrs-sysreg"), int64_t{1}, int64_t{16640}),
          sexp(al_sym("msr-sysreg"), int64_t{0}, int64_t{16640}),
          sexp(al_sym("isb")),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-d4a-tlbi-asid",
      nullptr,
      xav_a64_dump(
        "xfn_a64w2p2",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64w2p2"),
          sexp(al_sym("dsb-ishst")),
          sexp(al_sym("tlbi-aside1is"), int64_t{0}),
          sexp(al_sym("dsb-ish")),
          sexp(al_sym("isb")),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-d4a-tlbi-va",
      nullptr,
      xav_a64_dump(
        "xfn_a64w2p3",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64w2p3"),
          sexp(al_sym("dsb-ishst")),
          sexp(al_sym("tlbi-vae1is"), int64_t{0}),
          sexp(al_sym("dsb-ish")),
          sexp(al_sym("isb")),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-d4a-daif-irq",
      nullptr,
      xav_a64_dump(
        "xfn_a64w2p4",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64w2p4"),
          sexp(al_sym("msr-daifset"), int64_t{2}),
          sexp(al_sym("msr-daifclr"), int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-pos-d4a-sgi-cntvct",
      nullptr,
      xav_a64_dump(
        "xfn_a64w2p5",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64w2p5"),
          sexp(al_sym("mrs-sysreg"), int64_t{0}, int64_t{24322}),
          sexp(al_sym("dsb-ishst")),
          sexp(al_sym("msr-sysreg"), int64_t{1}, int64_t{18013}),
          sexp(al_sym("isb")),
          sexp(al_sym("ret"))
        )
      )
    ),
  };
}

/// Negative A64-W2 D4a fixtures: operand/allowlist checks in non-strict mode and strict rejection (reachable + dead).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_w2_d4a_neg_cases() {
  const auto sp = "forbidden privileged/system instruction under --strict-unpriv: ";
  return std::vector<AlVal>{
    al_list(
      "a64-neg-d4a-strict-tlbi-asid",
      true,
      xav_a64_dump(
        "xfn_a64w2n1",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64w2n1"),
          sexp(al_sym("tlbi-aside1is"), int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      al_cat("xfn_a64w2n1@1: ", sp, "tlbi-aside1is")
    ),
    al_list(
      "a64-neg-d4a-strict-tlbi-va",
      true,
      xav_a64_dump(
        "xfn_a64w2n2",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64w2n2"),
          sexp(al_sym("tlbi-vae1is"), int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      al_cat("xfn_a64w2n2@1: ", sp, "tlbi-vae1is")
    ),
    al_list(
      "a64-neg-d4a-strict-daifset",
      true,
      xav_a64_dump(
        "xfn_a64w2n3",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64w2n3"),
          sexp(al_sym("msr-daifset"), int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      al_cat("xfn_a64w2n3@1: ", sp, "msr-daifset")
    ),
    al_list(
      "a64-neg-d4a-strict-daifclr",
      true,
      xav_a64_dump(
        "xfn_a64w2n4",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64w2n4"),
          sexp(al_sym("msr-daifclr"), int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      al_cat("xfn_a64w2n4@1: ", sp, "msr-daifclr")
    ),
    al_list(
      "a64-neg-d4a-strict-dead-tlbi",
      true,
      xav_a64_dump(
        "xfn_a64w2n5",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64w2n5"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("tlbi-aside1is"), int64_t{0})
        )
      ),
      al_cat("xfn_a64w2n5@3: ", sp, "tlbi-aside1is")
    ),
    al_list(
      "a64-neg-d4a-strict-dead-daif",
      true,
      xav_a64_dump(
        "xfn_a64w2n6",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64w2n6"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("msr-daifclr"), int64_t{2})
        )
      ),
      al_cat("xfn_a64w2n6@3: ", sp, "msr-daifclr")
    ),
    al_list(
      "a64-neg-d4a-strict-ttbr0",
      true,
      xav_a64_dump(
        "xfn_a64w2n7",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64w2n7"),
          sexp(al_sym("msr-sysreg"), int64_t{0}, int64_t{16640}),
          sexp(al_sym("ret"))
        )
      ),
      al_cat("xfn_a64w2n7@1: ", sp, "msr-sysreg")
    ),
    al_list(
      "a64-neg-d4a-tlbi-asid-x28",
      nullptr,
      xav_a64_dump(
        "xfn_a64w2n8",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64w2n8"),
          sexp(al_sym("tlbi-aside1is"), int64_t{28}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden tlbi-aside1is from x28"
    ),
    al_list(
      "a64-neg-d4a-tlbi-asid-badreg",
      nullptr,
      xav_a64_dump(
        "xfn_a64w2n9",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64w2n9"),
          sexp(al_sym("tlbi-aside1is"), int64_t{31}),
          sexp(al_sym("ret"))
        )
      ),
      "invalid tlbi-aside1is register operand"
    ),
    al_list(
      "a64-neg-d4a-tlbi-va-x28",
      nullptr,
      xav_a64_dump(
        "xfn_a64w2n10",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64w2n10"),
          sexp(al_sym("tlbi-vae1is"), int64_t{28}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden tlbi-vae1is from x28"
    ),
    al_list(
      "a64-neg-d4a-daifset-imm15",
      nullptr,
      xav_a64_dump(
        "xfn_a64w2n11",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64w2n11"),
          sexp(al_sym("msr-daifset"), int64_t{15}),
          sexp(al_sym("ret"))
        )
      ),
      "disallowed msr-daifset immediate (only #2 IRQ mask allowed): 15"
    ),
    al_list(
      "a64-neg-d4a-daifclr-imm0",
      nullptr,
      xav_a64_dump(
        "xfn_a64w2n12",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64w2n12"),
          sexp(al_sym("msr-daifclr"), int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "disallowed msr-daifclr immediate (only #2 IRQ mask allowed): 0"
    ),
    al_list(
      "a64-neg-d4a-daifset-oob",
      nullptr,
      xav_a64_dump(
        "xfn_a64w2n13",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64w2n13"),
          sexp(al_sym("msr-daifset"), int64_t{16}),
          sexp(al_sym("ret"))
        )
      ),
      "invalid msr-daifset immediate"
    ),
    al_list(
      "a64-neg-d4a-ttbr0-x28",
      nullptr,
      xav_a64_dump(
        "xfn_a64w2n14",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64w2n14"),
          sexp(al_sym("msr-sysreg"), int64_t{28}, int64_t{16640}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden msr-sysreg from x28"
    ),
    al_list(
      "a64-neg-d4a-tlbi-asid-tc-derived",
      nullptr,
      xav_a64_dump(
        "xfn_a64w2n15",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64w2n15"),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{28}),
          sexp(al_sym("tlbi-aside1is"), int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden tlbi-aside1is from TC/unknown pointer x0"
    ),
    al_list(
      "a64-neg-d4a-tlbi-va-tc-derived",
      nullptr,
      xav_a64_dump(
        "xfn_a64w2n16",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64w2n16"),
          sexp(al_sym("add-i"), int64_t{0}, int64_t{28}, int64_t{16}),
          sexp(al_sym("tlbi-vae1is"), int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden tlbi-vae1is from TC/unknown pointer x0"
    ),
    al_list(
      "a64-neg-d4a-ttbr0-tc-derived",
      nullptr,
      xav_a64_dump(
        "xfn_a64w2n17",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64w2n17"),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{28}),
          sexp(al_sym("msr-sysreg"), int64_t{0}, int64_t{16640}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden msr-sysreg from TC/unknown pointer x0"
    ),
    al_list(
      "a64-neg-d4a-ttbr0-unk-derived",
      nullptr,
      xav_a64_dump(
        "xfn_a64w2n18",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64w2n18"),
          sexp(al_sym("add-r"), int64_t{0}, int64_t{28}, int64_t{1}),
          sexp(al_sym("msr-sysreg"), int64_t{0}, int64_t{16640}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden msr-sysreg from TC/unknown pointer x0"
    ),
  };
}

/// Positive R181b fixtures: valid 32-bit unsigned division `udiv32` accepted under both Tier A and `--strict-unpriv`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_r181b_pos_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-pos-r181b-udiv32",
      true,
      xav_a64_dump(
        "xfn_r181bp1",
        sexp(
          sexp(al_sym("lbl"), "xfn_r181bp1"),
          sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("udiv32"), int64_t{0}, int64_t{0}, int64_t{1}),
          sexp(al_sym("ret"))
        )
      )
    ),
  };
}

/// Negative R181b fixtures: unreachable dead-block D4a privileged ops rejected under `--strict-unpriv` (single and
/// multi-function dumps) and `udiv32` operand, reserved-reg, pointer-taint, static-label-taint, and closure-eligibility checks.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_r181b_cases() {
  const auto sp = "forbidden privileged/system instruction under --strict-unpriv: ";
  return std::vector<AlVal>{
    al_list(
      "a64-neg-r181b-dead-hvc",
      true,
      xav_a64_dump(
        "xfn_r181b01",
        sexp(
          sexp(al_sym("lbl"), "xfn_r181b01"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("hvc"), int64_t{0})
        )
      ),
      al_cat("xfn_r181b01@3: ", sp, "hvc")
    ),
    al_list(
      "a64-neg-r181b-dead-smc",
      true,
      xav_a64_dump(
        "xfn_r181b02",
        sexp(
          sexp(al_sym("lbl"), "xfn_r181b02"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("smc"), int64_t{0})
        )
      ),
      al_cat("xfn_r181b02@3: ", sp, "smc")
    ),
    al_list(
      "a64-neg-r181b-dead-wfi",
      true,
      xav_a64_dump(
        "xfn_r181b03",
        sexp(
          sexp(al_sym("lbl"), "xfn_r181b03"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("wfi"))
        )
      ),
      al_cat("xfn_r181b03@3: ", sp, "wfi")
    ),
    al_list(
      "a64-neg-r181b-dead-mrs",
      true,
      xav_a64_dump(
        "xfn_r181b04",
        sexp(
          sexp(al_sym("lbl"), "xfn_r181b04"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("mrs-sysreg"), int64_t{0}, int64_t{24322})
        )
      ),
      al_cat("xfn_r181b04@3: ", sp, "mrs-sysreg")
    ),
    al_list(
      "a64-neg-r181b-dead-msr",
      true,
      xav_a64_dump(
        "xfn_r181b05",
        sexp(
          sexp(al_sym("lbl"), "xfn_r181b05"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("msr-sysreg"), int64_t{0}, int64_t{24345})
        )
      ),
      al_cat("xfn_r181b05@3: ", sp, "msr-sysreg")
    ),
    al_list(
      "a64-neg-r181b-dead-dc-cvac",
      true,
      xav_a64_dump(
        "xfn_r181b06",
        sexp(
          sexp(al_sym("lbl"), "xfn_r181b06"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("dc-cvac"), int64_t{0})
        )
      ),
      al_cat("xfn_r181b06@3: ", sp, "dc-cvac")
    ),
    al_list(
      "a64-neg-r181b-dead-dc-civac",
      true,
      xav_a64_dump(
        "xfn_r181b07",
        sexp(
          sexp(al_sym("lbl"), "xfn_r181b07"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("dc-civac"), int64_t{0})
        )
      ),
      al_cat("xfn_r181b07@3: ", sp, "dc-civac")
    ),
    al_list(
      "a64-neg-r181b-dead-dc-ivac",
      true,
      xav_a64_dump(
        "xfn_r181b08",
        sexp(
          sexp(al_sym("lbl"), "xfn_r181b08"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("dc-ivac"), int64_t{0})
        )
      ),
      al_cat("xfn_r181b08@3: ", sp, "dc-ivac")
    ),
    al_list(
      "a64-neg-r181b-dead-ic-ivau",
      true,
      xav_a64_dump(
        "xfn_r181b09",
        sexp(
          sexp(al_sym("lbl"), "xfn_r181b09"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("ic-ivau"), int64_t{0})
        )
      ),
      al_cat("xfn_r181b09@3: ", sp, "ic-ivau")
    ),
    al_list(
      "a64-neg-r181b-dead-multifn-hvc",
      true,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_r181b10a",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_r181b10a"),
              sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
              sexp(al_sym("ret"))
            )
          ),
          al_list(
            "xfn_r181b10b",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_r181b10b"),
              sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
              sexp(al_sym("ret")),
              sexp(al_sym("hvc"), int64_t{0}),
              sexp(al_sym("smc"), int64_t{0}),
              sexp(al_sym("wfi"))
            )
          )
        )
      ),
      al_cat("xfn_r181b10b@3: ", sp, "hvc")
    ),
    al_list(
      "a64-neg-r181b-udiv32-ptr-taint",
      true,
      xav_a64_dump(
        "xfn_r181b11",
        sexp(
          sexp(al_sym("lbl"), "xfn_r181b11"),
          sexp(al_sym("movz"), int64_t{1}, int64_t{2}, int64_t{0}),
          sexp(al_sym("udiv32"), int64_t{0}, int64_t{28}, int64_t{1}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_r181b11@3: ret returns a frame/stack/TC pointer in x0"
    ),
    al_list(
      "a64-neg-r181b-udiv32-rm-ptr-taint",
      true,
      xav_a64_dump(
        "xfn_r181b16",
        sexp(
          sexp(al_sym("lbl"), "xfn_r181b16"),
          sexp(al_sym("movz"), int64_t{1}, int64_t{2}, int64_t{0}),
          sexp(al_sym("udiv32"), int64_t{0}, int64_t{1}, int64_t{28}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_r181b16@3: ret returns a frame/stack/TC pointer in x0"
    ),
    al_list(
      "a64-neg-r181b-udiv32-sa-taint",
      true,
      xav_a64_dump(
        "xfn_r181b12",
        sexp(
          sexp(al_sym("lbl"), "xfn_r181b12"),
          sexp(al_sym("adr-lbl"), int64_t{2}, "xglb_u32"),
          sexp(al_sym("movz"), int64_t{1}, int64_t{2}, int64_t{0}),
          sexp(al_sym("udiv32"), int64_t{2}, int64_t{2}, int64_t{1}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_r181b12@4: forbidden store through static code/data label address x2"
    ),
    al_list(
      "a64-neg-r181b-udiv32-forged-clo",
      true,
      xav_a64_w6_clo_call(
        "xfn_r181b13",
        sexp(
          sexp(al_sym("movz"), int64_t{1}, int64_t{2}, int64_t{0}),
          sexp(al_sym("udiv32"), int64_t{0}, int64_t{0}, int64_t{1})
        )
      ),
      "unvalidated indirect call blr x16"
    ),
    al_list(
      "a64-neg-r181b-udiv32-bad-reg",
      true,
      xav_a64_dump(
        "xfn_r181b14",
        sexp(
          sexp(al_sym("lbl"), "xfn_r181b14"),
          sexp(al_sym("udiv32"), int64_t{0}, int64_t{32}, int64_t{1}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_r181b14@1: invalid 3-reg operand"
    ),
    al_list(
      "a64-neg-r181b-udiv32-x18",
      true,
      xav_a64_dump(
        "xfn_r181b15",
        sexp(
          sexp(al_sym("lbl"), "xfn_r181b15"),
          sexp(al_sym("udiv32"), int64_t{18}, int64_t{0}, int64_t{1}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_r181b15@1: forbidden write to platform register x18"
    ),
  };
}

/// Run the complete AArch64 MIR verifier self-test suite (positives + negatives + CT SIMD taint + real compiled dumps).
/// Returns a result vector `#(ok-p n-neg n-pos logs err-or-summary)` for the parallel self-test pool.
// effects: (!fs !exec !try)
[[nodiscard]] std::vector<AlVal> xav_run_a64_selftest(std::string comp, std::string td, std::vector<AlVal> rt_a, auto verbose) {
  const auto rt_b = xav_make_rt_tables_opts(true);
  const auto negs = xav_a64_acr_neg(
    xav_pol_acr_internal(),
    al_append(xav_a64_neg_priv_cases(), al_append(xav_a64_neg_frame_cases(), al_append(xav_a64_neg_policy_cases(), al_append(xav_a64_neg_hardening_cases(), al_append(xav_a64_neg_round2_cases(), al_append(xav_a64_neg_b4_cases_a(), al_append(xav_a64_neg_b4_cases_b(), al_append(xav_a64_neg_w6_a7_cases_a(), al_append(xav_a64_neg_w6_a7_cases_b(), al_append(xav_a64_neg_w6_a6_cases(), al_append(xav_a64_neg_w6_b_cases(), al_append(xav_a64_neg_w6_catch_cases(), al_append(xav_a64_neg_w6_review_cases(), al_append(xav_a64_neg_vec_cases(), al_append(xav_a64_neg_w7_fuel_cases(), al_append(xav_a64_neg_w7_env_cases(), al_append(xav_a64_neg_w8_cases(), al_append(xav_a64_neg_w8r2_cases(), al_append(xav_a64_neg_w87_cases(), al_append(xav_a64_neg_r85b_cases(), al_append(xav_a64_neg_w93_entry_cases(), al_append(xav_a64_neg_w93_alloc_cases(), al_append(xav_a64_isr_x9_neg_cases(), al_append(xav_a64_neg_frame_link_cases(), al_append(xav_a64_neg_tc_link_cases(), al_append(xav_a64_neg_r141c_cases(), al_append(xav_a64_neg_vscr_cases(), al_append(xav_a64_neg_r159_cases(), al_append(xav_a64_neg_r159_cases_b(), al_append(xav_a64_neg_r159b_cases(), al_append(xav_a64_neg_r159b_cases_b(), al_append(xav_a64_neg_r159c_cases(), al_append(xav_a64_neg_r159c_cases_b(), al_append(xav_a64_neg_r181b_cases(), al_append(xav_a64_w2_d4a_neg_cases(), al_append(xav_a64_neg_r191_staged_cases(), al_append(xav_a64_neg_r191_unwritten_cases(), al_append(xav_a64_neg_r191b_cd_cases(), al_append(xav_a64_neg_r191c_cases_a(), al_append(xav_a64_neg_r191c_cases_b(), al_append(xav_a64_neg_r191d_cases_a(), al_append(xav_a64_neg_r191d_cases_b(), al_append(xav_a64_neg_r191e_cases_a(), al_append(xav_a64_neg_r191e_cases_b(), al_append(xav_a64_neg_r191f_cases_a(), al_append(xav_a64_neg_r191f_cases_b(), al_append(xav_a64_neg_r191g_cases_a(), al_append(xav_a64_neg_r191g_cases_b(), al_append(xav_a64_neg_r191h_cases_a(), al_append(xav_a64_neg_r191h_cases_b(), al_append(xav_a64_neg_r191h_cases_c(), al_append(xav_a64_neg_r191i_cases(), xav_a64_neg_csp_cases()))))))))))))))))))))))))))))))))))))))))))))))))))))
  );
  const auto poss = xav_a64_acr_pos(
    xav_pol_acr_public(),
    al_append(xav_a64_pos_cases(), al_append(xav_a64_b4_pos_cases(), al_append(xav_a64_w6_pos_cases(), al_append(xav_a64_w7_fuel_pos_cases(), al_append(xav_a64_w8_pos_cases(), al_append(xav_a64_w87_pos_cases(), al_append(xav_a64_w93_pos_cases(), al_append(xav_a64_isr_x9_pos_cases(), al_append(xav_a64_frame_link_pos_cases(), al_append(xav_a64_tc_link_pos_cases(), al_append(xav_a64_r141c_pos_cases(), al_append(xav_a64_r159_pos_cases(), al_append(xav_a64_r159b_pos_cases(), al_append(xav_a64_r159c_pos_cases(), al_append(xav_a64_r181b_pos_cases(), al_append(xav_a64_w2_d4a_pos_cases(), al_append(xav_a64_r191_pos_cases(), al_append(xav_a64_r191d_pos_cases(), al_append(xav_a64_r191e_pos_cases(), al_append(xav_a64_r191f_pos_cases(), al_append(xav_a64_r191g_pos_cases(), al_append(xav_a64_r191h_pos_cases(), xav_a64_csp_pos_cases()))))))))))))))))))))))
  );
  const auto [okp, np, errp] = xav_a64_run_pos_loop(
    poss,
    xav_a64_csp_legacy_tbls(rt_a),
    xav_a64_csp_legacy_tbls(rt_b),
    int64_t{0}
  );
  if (al_is_null(okp)) {
    return std::vector<AlVal>{nullptr, int64_t{0}, np, nullptr, errp};
  } else {
    const auto [okn, nn, errn] = xav_a64_run_neg_loop(
      negs,
      xav_a64_csp_legacy_tbls(rt_a),
      xav_a64_csp_legacy_tbls(rt_b),
      int64_t{0}
    );
    if (al_is_null(okn)) {
      return std::vector<AlVal>{nullptr, nn, np, nullptr, errn};
    } else {
      const auto rc = xav_a64_csp_run_real(comp, td, rt_a);
      if (al_is_str(rc)) {
        return std::vector<AlVal>{nullptr, nn, np, nullptr, rc};
      } else {
        const auto [okct, nct, errct] = xav_a64_run_ct_simd_loop(xav_a64_ct_simd_cases(), rt_a, int64_t{0});
        if (al_is_null(okct)) {
          return std::vector<AlVal>{nullptr, nn, np, nullptr, errct};
        } else {
          const auto [okr, rf, ri, logs, errr] = xav_a64_run_real_dumps(comp, td, rt_a, rt_b, verbose);
          if (al_is_null(okr)) {
            return std::vector<AlVal>{nullptr, nn, np, logs, errr};
          } else {
            return std::vector<AlVal>{
              true,
              al_fx_add(al_fx_add(nn, nct), rc),
              np,
              logs,
              al_cat("a64_fns=", al_str(rf), " a64_insts=", al_str(ri)),
            };
          }
        }
      }
    }
  }
}


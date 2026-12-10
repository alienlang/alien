// [Alien pure view (cpp) | 8 fns, 0 structs | 2 effectful]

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
template <typename T> inline bool al_list_empty(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (requires { x.has_value(); *x; }) return !x.has_value() || al_list_empty(*x);
  else if constexpr (!std::is_same_v<D, std::string> &&
                     requires { typename D::value_type; x.empty(); std::declval<D&>().push_back(std::declval<typename D::value_type>()); }) return x.empty();
  else return al_is_null(x);
}
template <typename T> inline bool al_truthy(const T& x) { return !al_is_null(x); }
template <typename A, typename F> inline AlVal al_and(const A& a, F&& b) { return al_truthy(a) ? AlVal(b()) : AlVal(nullptr); }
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
inline AlVal al_write_file(const std::string&, const std::string&) { return nullptr; }

/// Alien source of the bytes suite: one function per primitive family, typed where a `_typed` companion is expected.
// local
[[nodiscard]] std::string xal_st_bytes_src() {
  return al_cat("(def mulhi ((a i64) (b i64)) -> i64 (fxmulhi a b))\n", "(def mulhi-any (a b) (fxmulhi a b))\n", "(def le32 ((s str) (o i64)) -> i64 (bytes-u32-at s o))\n", "(def loads (s) (list (bytes-u16-at s 0) (bytes-u56-at s 1) (bytes-u64-at s 0) (bytes-u16be-at s 0) (bytes-u32be-at s 4)))\n", "(def byte-at (s i) (byte s i))\n", "(def slice (s i j) (sub s i j))\n", "(def rejoin (s) (cat (sub s 0 2) (sub s 2 (len s))))\n", "(def pack ((x i64) (y i64)) -> str\n", "  (let* (((b !strbuf) (strbuf-new 16))\n", "         ((b !strbuf) (strbuf-push-byte! b x))\n", "         ((b !strbuf) (strbuf-push-u16! b y))\n", "         ((b !strbuf) (strbuf-push-u32! b y))\n", "         ((b !strbuf) (strbuf-push-u56! b y))\n", "         ((b !strbuf) (strbuf-push-u64! b y)))\n", "    (strbuf-to-str b)))\n", "(def push-any (b x) (strbuf-push-u64! b x))\n", "(def clamp ((k str)) -> str (cat (bytes-byte (fxand (byte k 0) 248)) (sub k 1 3) (bytes-byte (fxor (fxand (byte k 3) 127) 64))))\n", "(def raw () (cat (bytes-byte 255) (bytes-u32 -1)))\n", "(def same-a () (equal (bytes-byte 97) \"a\"))\n", "(def sym-of (s) (sym s))\n", "(def crc-str ((seed i64) (s str) (off i64) (n i64)) -> i64 (crc32-ieee-str seed s off n))\n", "(def crc-u8 ((seed i64) (v u8-vec) (off i64) (n i64)) -> i64 (crc32-ieee-u8-vec seed v off n))\n", "(def adl-str ((st i64) (s str) (off i64) (n i64)) -> i64 (adler32-update st s off n))\n", "(def adl-u8 ((st i64) (v u8-vec) (off i64) (n i64)) -> i64 (adler32-update st v off n))\n", "(def adl-cmb ((a1 i64) (a2 i64) (n2 i64)) -> i64 (adler32-combine a1 a2 n2))\n", "(def u8-rd ((v u8-vec) (o i64)) -> i64 (+ (u8-vec-u16-at v o) (+ (u8-vec-u32-at v o) (u8-vec-u56-at v o))))\n", "(def u8-wr ((v u8-vec)) -> u8-vec (u8-vec-fill (u8-vec-copy (u8-vec-set-u56 (u8-vec-set-u32 (u8-vec-set-u16 v 0 -1) 2 305419896) 1 -1) 2 v 0 4) 6 2 -86))\n");
}

/// Runtime word model of `rt_b_fxmulhi` and its proof of exact agreement with the prelude's `aFxMulHiInt`.
// local
[[nodiscard]] std::string xal_st_bytes_fxmulhi_thms() {
  return al_cat("def wrap64 (x : Int) : Int := (x + 2^63) % 2^64 - 2^63\n", "-- rt_b_fxmulhi on tagged words 8a and 8b: (fix-word (and (shl (mulh wa wb) 1) -8)), read back by sar 3.\n", "def rtFxMulHi (a b : Int) : Int :=\n", "  let h := (8 * a) * (8 * b) / 2^64\n", "  let w := wrap64 (2 * h)\n", "  (w - w % 8) / 8\n", "theorem fix_prod_bounds (a b : Int) (ha1 : -(2^60 : Int) ≤ a) (ha2 : a < 2^60) (hb1 : -(2^60 : Int) ≤ b)\n", "    (hb2 : b < 2^60) : -(2^120 : Int) ≤ a * b ∧ a * b ≤ 2^120 := by\n", "  have e1 := Int.mul_nonneg (show (0:Int) ≤ a + 2^60 by omega) (show (0:Int) ≤ b + 2^60 by omega)\n", "  have e2 := Int.mul_nonneg (show (0:Int) ≤ 2^60 - a by omega) (show (0:Int) ≤ 2^60 - b by omega)\n", "  have e3 := Int.mul_nonneg (show (0:Int) ≤ a + 2^60 by omega) (show (0:Int) ≤ 2^60 - b by omega)\n", "  have e4 := Int.mul_nonneg (show (0:Int) ≤ 2^60 - a by omega) (show (0:Int) ≤ b + 2^60 by omega)\n", "  simp only [Int.add_mul, Int.mul_add, Int.sub_mul, Int.mul_sub] at e1 e2 e3 e4\n", "  omega\n", "theorem fx_wrap_eq (n : Int) : BytesTest.aFxWrap n = if n % 2305843009213693952 >= 1152921504606846976 then n % 2305843009213693952 - 2305843009213693952 else n % 2305843009213693952 := rfl\n", "theorem st_fxmulhi_runtime_word (a b : Int) (ha : BytesTest.aIsFix a = true) (hb : BytesTest.aIsFix b = true) :\n", "    BytesTest.aFxMulHiInt a b = rtFxMulHi a b := by\n", "  simp only [BytesTest.aIsFix, BytesTest.aFxHalf, decide_eq_true_eq] at ha hb\n", "  have hwa : BytesTest.aFxWrap a = a := by rw [fx_wrap_eq]; split <;> omega\n", "  have hwb : BytesTest.aFxWrap b = b := by rw [fx_wrap_eq]; split <;> omega\n", "  have hp := fix_prod_bounds a b (by omega) (by omega) (by omega) (by omega)\n", "  have h64 : (8 * a) * (8 * b) = 64 * (a * b) := by\n", "    rw [Int.mul_assoc, Int.mul_left_comm a 8 b, ← Int.mul_assoc]; rfl\n", "  simp only [BytesTest.aFxMulHiInt, hwa, hwb, rtFxMulHi, wrap64, h64, BytesTest.aFxHalf,\n", "    Int.fdiv_eq_ediv_of_nonneg _ (by decide : (0:Int) ≤ 1152921504606846976)]\n", "  generalize a * b = p at hp ⊢\n", "  rw [fx_wrap_eq]\n", "  split <;> omega\n", "theorem st_fxmulhi_typed (a b : Int) : BytesTest.mulhi_typed a b = BytesTest.aFxMulHiInt a b := rfl\n", "theorem st_fxmulhi_values :\n", "    BytesTest.mulhi (.int 3) (.int 5) = .int 0 ∧\n", "    BytesTest.mulhi (.int 576460752303423488) (.int 4) = .int 2 ∧\n", "    BytesTest.mulhi (.int (-1)) (.int 1) = .int (-1) ∧\n", "    BytesTest.mulhi (.int 0) (.int (-1152921504606846976)) = .int 0 ∧\n", "    BytesTest.mulhi (.int 2251799813685375) (.int 85568392920044250) = .int 167125767421970 ∧\n", "    BytesTest.mulhi (.int (-1152921504606846976)) (.int (-1152921504606846976)) = .int (-1152921504606846976) ∧\n", "    BytesTest.mulhi_any (.int 1152921504606846976) (.int 1) = .err \"not-fixnum\" ∧\n", "    BytesTest.mulhi_any (.int 1) (.int (-1152921504606846977)) = .err \"not-fixnum\" ∧\n", "    BytesTest.mulhi_any (.str \"a\") (.int 1) = .err \"not-fixnum\" := by model_decide\n");
}

/// Kernel checks of the word loads, `byte` / `sub` index normalization and invalid UTF-8 byte strings.
// local
[[nodiscard]] std::string xal_st_bytes_load_thms() {
  return al_cat("theorem st_bytes_loads :\n", "    BytesTest.loads (.str [1, 2, 3, 4, 5, 6, 7, 8]) = BytesTest.aList [.int 513, .int 2259522249032450,\n", "      .int 578437695752307201, .int 258, .int 84281096] ∧\n", "    BytesTest.le32 (.str \"abcd\") (.int 0) = .int 1684234849 ∧\n", "    BytesTest.aBytesU64At (.str [255, 255, 255, 255, 255, 255, 255, 255]) (.int 0) = .int 18446744073709551615 := by\n", "  model_decide\n", "theorem st_bytes_load_reject :\n", "    BytesTest.le32 (.str \"abc\") (.int 0) = .err \"i64-range\" ∧ BytesTest.aBytesU32At (.str \"abc\") (.int 0) = .err \"oob\" ∧\n", "    BytesTest.aBytesU32At (.str \"abcd\") (.int (-1)) = .err \"oob\" ∧\n", "    BytesTest.aBytesU32At (.str \"abcde\") (.int 2) = .err \"oob\" ∧\n", "    BytesTest.aBytesU32At (.str \"abcd\") (.int 1152921504606846976) = .err \"not-fixnum\" ∧\n", "    BytesTest.aBytesU16At (.int 7) (.int 0) = .err \"not-str\" := by model_decide\n", "theorem st_byte_index :\n", "    BytesTest.byte_at (.str \"abc\") (.int (-1)) = .int 99 ∧ BytesTest.byte_at (.str \"abc\") (.int (-3)) = .int 97 ∧\n", "    BytesTest.byte_at (.str \"abc\") (.int (-4)) = .err \"oob\" ∧ BytesTest.byte_at (.str \"abc\") (.int 3) = .err \"oob\" ∧\n", "    BytesTest.byte_at (.str \"abc\") (.int 1152921504606846976) = .err \"not-fixnum\" ∧\n", "    BytesTest.byte_at (.str [200, 255]) (.int 1) = .int 255 := by model_decide\n", "theorem st_sub_bytes :\n", "    BytesTest.slice (.str \"hello\") (.int (-3)) (.int 100) = .str \"llo\" ∧\n", "    BytesTest.slice (.str \"hello\") (.int 4) (.int 1) = .str \"\" ∧\n", "    BytesTest.slice (.str [104, 195, 169]) (.int 0) (.int 2) = .str [104, 195] ∧\n", "    BytesTest.rejoin (.str [104, 195, 169]) = .str [104, 195, 169] ∧\n", "    BytesTest.slice (.str \"hello\") (.int 0) (.int 1152921504606846976) = .err \"not-fixnum\" := by model_decide\n", "theorem st_nonutf8_text :\n", "    BytesTest.aStr (.str [255]) = .str [255] ∧ BytesTest.aHasUnprintable (.pair (.str [255]) .nil) = true ∧\n", "    BytesTest.aDecodeUtf8 [255] = none ∧ BytesTest.aLen (.str [255, 0]) = .int 2 := by model_decide\n", "theorem st_nonutf8_sym : BytesTest.sym_of (.str [255]) = BytesTest.aUnmodelled \"non-utf8-sym\" (.str [255]) := by\n", "  have h : BytesTest.aDecodeUtf8 [255] = none := by decide +kernel\n", "  simp [BytesTest.sym_of, BytesTest.aBytesToSym, h]\n");
}

/// Kernel checks of the builder model: wrapping `push-byte!`, low-byte truncation of negative and BigInt words, the
/// capacity cap and the argument checks that precede any builder access.
// local
[[nodiscard]] std::string xal_st_bytes_builder_thms() {
  return al_cat("theorem st_strbuf_pack :\n", "    BytesTest.pack (.int 321) (.int (-2)) = .str [65, 254, 255, 254, 255, 255, 255, 254, 255, 255, 255, 255, 255, 255,\n", "      254, 255, 255, 255, 255, 255, 255, 255] := by model_decide\n", "theorem st_strbuf_words :\n", "    BytesTest.push_any (.strbuf []) (.int 18446744073709551621) = .strbuf [5, 0, 0, 0, 0, 0, 0, 0] ∧\n", "    BytesTest.push_any (.strbuf [1]) (.int (-18446744073709551617)) = .strbuf [1, 255, 255, 255, 255, 255, 255, 255, 255] ∧\n", "    BytesTest.push_any (.strbuf []) (.str \"a\") = .err \"not-num\" ∧\n", "    BytesTest.push_any (.str \"x\") (.int 1) = .err \"not-strbuf\" ∧\n", "    BytesTest.aStrbufPushByte (.strbuf []) (.int 1152921504606846976) = .err \"not-num\" ∧\n", "    BytesTest.aStrbufPushByte (.strbuf []) (.int (-1)) = .strbuf [255] := by model_decide\n", "theorem st_strbuf_caps :\n", "    BytesTest.aStrbufNew (.int 268435457) = .err \"oob\" ∧ BytesTest.aStrbufNew (.int (-1)) = .err \"oob\" ∧\n", "    BytesTest.aStrbufNew (.int 268435456) = .strbuf [] ∧ BytesTest.aStrbufLen (.strbuf [1, 2]) = .int 2 ∧\n", "    BytesTest.aStrbufToStr (.str \"a\") = .err \"not-strbuf\" := by model_decide\n", "theorem st_bytes_ctors :\n", "    BytesTest.clamp (.str [255, 1, 2, 255]) = .str [248, 1, 2, 127] ∧ BytesTest.raw = .str [255, 255, 255, 255, 255] ∧\n", "    BytesTest.same_a = BytesTest.aTrue := by model_decide\n", "theorem st_checksums_exact :\n", "    BytesTest.crc_str (.int 0) (.str \"123456789\") (.int 0) (.int 9) = .int 3421780262 ∧\n", "    BytesTest.crc_u8 (.int 0) (.u8vec [49, 50, 51, 52, 53, 54, 55, 56, 57]) (.int 0) (.int 9) = .int 3421780262 ∧\n", "    BytesTest.crc_str (.int 305419896) (.str \"\") (.int 0) (.int 0) = .int 305419896 ∧\n", "    BytesTest.adl_str (.int 1) (.str \"Wikipedia\") (.int 0) (.int 9) = .int 300286872 ∧\n", "    BytesTest.adl_u8 (.int 1) (.u8vec [87, 105, 107, 105, 112, 101, 100, 105, 97]) (.int 0) (.int 9) = .int 300286872 ∧\n", "    BytesTest.adl_cmb (.int 64618901) (.int 103285252) (.int 5) = .int 300286872 ∧\n", "    BytesTest.aCrc32IeeeU8Vec (.str \"0\") (.i64vec [0, 0, 0, 0]) (.int 0) (.int 0) = .err \"type\" ∧\n", "    BytesTest.aAdler32Update (.int 65521) (.str \"\") (.int 0) (.int 0) = .err \"adler32-state\" ∧\n", "    BytesTest.aAdler32Combine (.int 1) (.int 1) (.int (-1)) = .err \"adler32-len\" := by\n", "  simp [BytesTest.crc_str, BytesTest.crc_u8, BytesTest.adl_str, BytesTest.adl_u8, BytesTest.adl_cmb]\n", "  decide +kernel\n", "theorem st_u8_vec_r1_exact :\n", "    BytesTest.aU8VecU16At (.u8vec [52, 18, 0]) (.int 0) = .int 4660 ∧\n", "    BytesTest.aU8VecU32At (.u8vec [120, 86, 52, 18]) (.int 0) = .int 305419896 ∧\n", "    BytesTest.aU8VecU56At (.u8vec [255, 255, 255, 255, 255, 255, 255]) (.int 0) = .int 72057594037927935 ∧\n", "    BytesTest.aU8VecU56At (.u8vec [1, 2, 3, 4, 5, 6, 7]) (.int 1) = .err \"oob\" ∧\n", "    BytesTest.aU8VecSetU16 (.u8vec [0, 0, 9]) (.int 0) (.int (-1)) = .u8vec [255, 255, 9] ∧\n", "    BytesTest.aU8VecSetU56 (.u8vec [0, 0, 0, 0, 0, 0, 0, 99]) (.int 0) (.int (-1)) = .u8vec [255, 255, 255, 255, 255, 255, 255, 99] ∧\n", "    BytesTest.aU8VecSetU32 (.u8vec [0, 0, 0, 0]) (.int 0) (.str \"x\") = .err \"not-num\" ∧\n", "    BytesTest.aU8VecCopy (.u8vec [1, 2, 3, 4, 5]) (.int 1) (.u8vec [1, 2, 3, 4, 5]) (.int 0) (.int 4) = .u8vec [1, 1, 2, 3, 4] ∧\n", "    BytesTest.aU8VecCopy (.u8vec [1, 2, 3, 4, 5]) (.int 0) (.u8vec [1, 2, 3, 4, 5]) (.int 1) (.int 4) = .u8vec [2, 3, 4, 5, 5] ∧\n", "    BytesTest.aU8VecCopy (.u8vec [1, 2]) (.int 2) (.u8vec [1, 2]) (.int 2) (.int 0) = .u8vec [1, 2] ∧\n", "    BytesTest.aU8VecFill (.u8vec [1, 2, 3, 4]) (.int 1) (.int 2) (.int (-86)) = .u8vec [1, 170, 170, 4] ∧\n", "    BytesTest.aU8VecFill (.u8vec [1, 2]) (.int 2) (.int 0) (.str \"x\") = .err \"not-num\" ∧\n", "    BytesTest.u8_rd (.u8vec [1, 0, 0, 0, 0, 0, 0]) (.int 0) = .int 3 ∧\n", "    BytesTest.u8_wr (.u8vec [10, 20, 30, 40, 50, 60, 70, 80]) = .u8vec [255, 255, 10, 20, 30, 40, 170, 170] := by\n", "  model_decide\n");
}

/// Theorem names of the suite, each followed by a `#print axioms` audit line.
// local
[[nodiscard]] std::vector<std::string> xal_st_bytes_thm_names() {
  return std::vector<std::string>{
    "st_fxmulhi_runtime_word",
    "st_fxmulhi_typed",
    "st_fxmulhi_values",
    "st_bytes_loads",
    "st_bytes_load_reject",
    "st_byte_index",
    "st_sub_bytes",
    "st_nonutf8_text",
    "st_nonutf8_sym",
    "st_strbuf_pack",
    "st_strbuf_words",
    "st_strbuf_caps",
    "st_bytes_ctors",
    "st_checksums_exact",
    "st_u8_vec_r1_exact",
  };
}

/// Renders the `#print axioms` audit block for the suite's theorems.
// local
[[nodiscard]] std::string xal_st_bytes_axiom_lines(std::vector<std::string> names, std::vector<std::string> acc) {
  if (al_list_empty(names)) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    return xal_st_bytes_axiom_lines(
      al_tail(names),
      al_cons(al_cat("#print axioms ", al_head(names), "\n"), acc)
    );
  }
}

/// Prepares the bytes suite: extracts the source, checks the typed `fxmulhi` lowering and writes the Lean file.
// effects: !fs
[[nodiscard]] AlVal xal_st_prep_bytes(auto lean_bin, auto tmp_dir, auto use_pre) {
  if (al_is_null(lean_bin)) {
    return std::vector<AlVal>{al_sym("skip")};
  } else {
    const auto pres = xal_parse_lisp(xal_st_bytes_src());
    if (al_is_null(al_head(pres))) {
      return std::vector<AlVal>{al_sym("done"), nullptr, al_tail(pres)};
    } else {
      const auto [ok, lean_code, dcnt, lcnt] = xal_translate_program_opts(al_tail(pres), "BytesTest", use_pre);
      if (al_is_null(ok)) {
        return std::vector<AlVal>{al_sym("done"), nullptr, lean_code};
      } else {
        const auto lpath = al_cat(tmp_dir, "/bytes.lean");
        const auto has_typed = xal_str_contains_p(lean_code, "(aFxMulHiInt __xal_var_a __xal_var_b)");
        const auto has_bytes = xal_str_contains_p(lean_code, "(AVal.str ([97] : List UInt8))");
        const auto extra = al_cat("\n-- Exact fxmulhi and byte-string model kernel checks\n", xal_st_bytes_fxmulhi_thms(), xal_st_bytes_load_thms(), xal_st_bytes_builder_thms(), xal_st_bytes_axiom_lines(xal_st_bytes_thm_names(), {}));
        const auto full_lean = al_cat(lean_code, xal_st_lean_model_scope("BytesTest"), extra);
        const auto no_sorry_src = (!(al_truthy(xal_str_contains_p(full_lean, "sorry"))));
        (void)(al_write_file(lpath, full_lean));
        return std::vector<AlVal>{
          al_sym("run"),
          al_list(al_list("bytes", lpath)),
          std::vector<AlVal>{lpath, dcnt, lcnt, has_typed, has_bytes, no_sorry_src},
        };
      }
    }
  }
}

/// Reports the bytes suite: Lean exit 0, no sorry or warnings, the typed fxmulhi lowering and byte-list literals.
// effects: (!io !exec)
[[nodiscard]] AlVal xal_st_finish_bytes(auto lean_bin, auto tmp_dir, auto prep, auto res_map, auto use_pre) {
  const auto tag = al_at_c<0>(prep);
  if (al_eq(tag, al_sym("skip"))) {
    return xal_st_skip("bytes-fxmulhi-exact-lean4");
  } else if (al_eq(tag, al_sym("done"))) {
    return xal_st_report("bytes-fxmulhi-exact-lean4", al_at_c<1>(prep), al_at_c<2>(prep));
  } else {
    const auto st = al_at_c<2>(prep);
    const auto ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "bytes", al_at_c<0>(st), use_pre);
    const auto rc = al_nth(int64_t{0}, ex);
    const auto out = al_nth(int64_t{1}, ex);
    const auto err = al_nth(int64_t{2}, ex);
    const auto no_sorry_ax = xal_st_no_sorry_ax_p(out, err);
    const auto no_warn = xal_st_no_warn_p(out, err);
    const auto pass = al_and(
      (rc == int64_t{0}),
      [&]() -> AlVal {
        return al_and(
          al_at_c<3>(st),
          [&]() -> AlVal {
            return al_and(
              al_at_c<4>(st),
              [&]() -> AlVal {
                return al_and(
                  al_at_c<5>(st),
                  [&]() -> AlVal {
                    return al_and(no_sorry_ax, [&]() -> AlVal { return no_warn; });
                  }
                );
              }
            );
          }
        );
      }
    );
    return xal_st_report(
      "bytes-fxmulhi-exact-lean4",
      pass,
      al_if(al_truthy(pass), [&]() { return al_cat("exit=0 sorry=0 warnings=0 theorems=", al_str(xal_proper_list_len(xal_st_bytes_thm_names())), " defuns=", al_str(al_at_c<1>(st)), " lean_lines=", al_str(al_at_c<2>(st))); }, [&]() { return al_cat("rc=", al_str(rc), " typed=", (al_truthy(al_at_c<3>(st)) ? "t" : "nil"), " bytes=", (al_truthy(al_at_c<4>(st)) ? "t" : "nil"), " warn_ok=", (al_truthy(no_warn) ? "t" : "nil"), " err=", err, " out=", out); })
    );
  }
}


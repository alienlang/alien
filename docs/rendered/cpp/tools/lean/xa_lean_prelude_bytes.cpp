// [Alien pure view (cpp) | 12 fns, 0 structs | 0 effectful]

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
inline int64_t al_fx_wrap(uint64_t u) { return static_cast<int64_t>(u << 3) >> 3; }
template <typename A, typename B> inline auto al_fx_sub(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) - static_cast<uint64_t>(static_cast<int64_t>(b)));
  } else { return AlVal(a) - AlVal(b); }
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
    const double x = static_cast<double>(a), y = static_cast<double>(b);
    return ((x != x) && (y != y)) || x == y;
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
  else if constexpr (requires { c.is_str(); requires std::is_same_v<std::decay_t<decltype(c.sv)>, std::string>; }) return c.is_str() ? static_cast<int64_t>(c.sv.size()) : 0;
  else if constexpr (requires { c.has_value(); *c; }) return c.has_value() ? al_len(*c) : int64_t{0};
  else if constexpr (requires { std::tuple_size<D>::value; }) { (void)c; return static_cast<int64_t>(std::tuple_size_v<D>); }
  else if constexpr (std::is_array_v<std::remove_reference_t<C>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<C>>>, char>) return static_cast<int64_t>(std::string_view(c).size());
  else if constexpr (std::is_same_v<D, const char*> || std::is_same_v<D, char*>) return c ? static_cast<int64_t>(std::string_view(c).size()) : 0;
  else { (void)c; return 0; }
}
template <typename... Args> inline std::string al_cat(const Args&... args) {
  std::string out;
  (out.append(al_str(args)), ...);
  return out;
}
template <typename C> inline std::string al_bytes_concat(const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; for (const auto& s : xs) out += al_str(s); return out;
  } else { (void)xs; return {}; }
}

[[nodiscard]] std::string xal_lean_bytes_pat(std::string s);
[[nodiscard]] std::string xal_lean_bytes_loop(std::string s, int64_t i, std::vector<std::string> acc);

/// Emits an Alien string as a Lean `List UInt8` literal of its exact bytes, ascribed so an empty or numeric-only
/// list never defaults to `List Nat`.
[[nodiscard]] std::string xal_lean_bytes(std::string s) {
  return al_cat("(", xal_lean_bytes_pat(s), " : List UInt8)");
}

/// Emits an Alien string as a bare Lean list pattern of its bytes, for `match` arms and `case` keys.
[[nodiscard]] std::string xal_lean_bytes_pat(std::string s) {
  return al_cat("[", xal_lean_bytes_loop(s, al_fx_sub(al_len(s), int64_t{1}), {}), "]");
}

/// Collects the decimal byte values from the last index down so the list is built without a reversal.
// local
[[nodiscard]] std::string xal_lean_bytes_loop(std::string s, int64_t i, std::vector<std::string> acc) {
  if (i < int64_t{0}) {
    return xal_join(acc, ", ");
  } else {
    return xal_lean_bytes_loop(s, al_fx_sub(i, int64_t{1}), al_cons(al_str(al_at(s, i)), acc));
  }
}

/// Native byte and word builtins with an exact AVal model, keyed by arity: `(name . lean-fn)` pairs.
[[nodiscard]] AlVal xal_bytes_builtin_unary(auto op) {
  const auto xar_case_k = op;
  if (al_equal(xar_case_k, al_sym("strbuf-new"))) {
    return "aStrbufNew";
  } else if (al_equal(xar_case_k, al_sym("strbuf-len"))) {
    return "aStrbufLen";
  } else if (al_equal(xar_case_k, al_sym("strbuf-to-str"))) {
    return "aStrbufToStr";
  } else if (al_equal(xar_case_k, al_sym("bytes-byte"))) {
    return "aBytesByte";
  } else if (al_equal(xar_case_k, al_sym("bytes-u32"))) {
    return "aBytesU32";
  } else if (al_equal(xar_case_k, al_sym("bytes-u64"))) {
    return "aBytesU64";
  } else {
    return nullptr;
  }
}

/// Two-argument word loads and builder appends whose AVal model lives in the bytes prelude chunk.
[[nodiscard]] AlVal xal_bytes_builtin_binary(auto op) {
  const auto xar_case_k = op;
  if (al_equal(xar_case_k, al_sym("bytes-u16-at"))) {
    return "aBytesU16At";
  } else if (al_equal(xar_case_k, al_sym("bytes-u32-at"))) {
    return "aBytesU32At";
  } else if (al_equal(xar_case_k, al_sym("bytes-u56-at"))) {
    return "aBytesU56At";
  } else if (al_equal(xar_case_k, al_sym("bytes-u64-at"))) {
    return "aBytesU64At";
  } else if (al_equal(xar_case_k, al_sym("bytes-u16be-at"))) {
    return "aBytesU16BeAt";
  } else if (al_equal(xar_case_k, al_sym("bytes-u32be-at"))) {
    return "aBytesU32BeAt";
  } else if (al_equal(xar_case_k, al_sym("strbuf-push-byte!"))) {
    return "aStrbufPushByte";
  } else if (al_equal(xar_case_k, al_sym("strbuf-push-str!"))) {
    return "aStrbufPushStr";
  } else if (al_equal(xar_case_k, al_sym("strbuf-push-u16!"))) {
    return "aStrbufPushU16";
  } else if (al_equal(xar_case_k, al_sym("strbuf-push-u32!"))) {
    return "aStrbufPushU32";
  } else if (al_equal(xar_case_k, al_sym("strbuf-push-u56!"))) {
    return "aStrbufPushU56";
  } else if (al_equal(xar_case_k, al_sym("strbuf-push-u64!"))) {
    return "aStrbufPushU64";
  } else {
    return nullptr;
  }
}

/// Admits the modelled byte builtins to the purity whitelist.
[[nodiscard]] AlVal xal_bytes_builtin_p(auto op) {
  return ((!al_is_null(xal_bytes_builtin_unary(op))) || (!al_is_null(xal_bytes_builtin_binary(op))));
}

/// Compiler arity of a modelled byte builtin as `(min . max)`, or nil when `op` is not one.
[[nodiscard]] AlVal xal_bytes_builtin_arity(auto op) {
  if (!al_is_null(xal_bytes_builtin_unary(op))) {
    return al_cons(int64_t{1}, int64_t{1});
  } else if (!al_is_null(xal_bytes_builtin_binary(op))) {
    return al_cons(int64_t{2}, int64_t{2});
  } else {
    return nullptr;
  }
}

/// Core text chunk placed right after the `AVal` declaration: the UTF-8 entry point for source text and the decoder
/// used where a UTF-8 reading is required (extracted code itself always carries literal byte lists).
[[nodiscard]] std::string xal_emit_prelude_bytes_core() {
  return al_bytes_concat(al_list(
    "-- Alien strings are byte strings: source text enters as its exact UTF-8 bytes.\n",
    "@[simp] def aUtf8 (s : String) : List UInt8 := s.toUTF8.toList\n",
    "-- A UTF-8 reading of a byte string; none for bytes that are not UTF-8 (their text form stays unmodelled).\n",
    "def aDecodeUtf8 (bs : List UInt8) : Option String := String.fromUTF8? (ByteArray.mk bs.toArray)\n"
  ));
}

/// Byte access, slicing and word loads: little-endian u16/u32/u56/u64 and big-endian u16/u32 at a checked offset.
// local
[[nodiscard]] std::string xal_emit_prelude_bytes_loads() {
  return al_bytes_concat(al_list(
    "-- rt_b_substring: negative indices count from the end, both ends clamp to [0, n]; exact on every byte string.\n",
    "@[simp] def aSubstring : AVal -> AVal -> AVal -> AVal\n",
    "  | AVal.str s, AVal.int i, AVal.int j =>\n",
    "    if !(aIsFix i && aIsFix j) then AVal.err \"not-fixnum\" else\n",
    "    let n := Int.ofNat s.length\n",
    "    let s0 := if i < 0 then i + n else i\n",
    "    let s1 := if s0 < 0 then 0 else if s0 > n then n else s0\n",
    "    let e0 := if j < 0 then j + n else j\n",
    "    let e1 := if e0 < 0 then 0 else if e0 > n then n else e0\n",
    "    if e1 <= s1 then AVal.str [] else AVal.str ((s.drop s1.toNat).take (e1 - s1).toNat)\n",
    "  | _, _, _ => AVal.err \"type\"\n",
    "-- rt_b_char_code_at (byte / char-code-at): a string and a fixnum index; a negative index counts from the end\n",
    "-- once; the byte 0..255 in bounds, else a trap.\n",
    "@[simp] def aCharCodeAt : AVal -> AVal -> AVal\n",
    "  | AVal.str s, AVal.int i =>\n",
    "    if !aIsFix i then AVal.err \"not-fixnum\" else\n",
    "    let ridx := if i < 0 then i + Int.ofNat s.length else i\n",
    "    if ridx < 0 then AVal.err \"oob\"\n",
    "    else match s[ridx.toNat]? with\n",
    "      | some b => AVal.int (Int.ofNat b.toNat)\n",
    "      | none => AVal.err \"oob\"\n",
    "  | AVal.str _, _ => AVal.err \"not-fixnum\"\n",
    "  | _, _ => AVal.err \"not-str\"\n",
    "-- Unsigned little-endian value of a byte list.\n",
    "@[simp] def aLeNat : List UInt8 -> Nat\n",
    "  | [] => 0\n",
    "  | b :: bs => b.toNat + 256 * aLeNat bs\n",
    "-- rt_b_bytes_uN_at: a string, then a fixnum offset with 0 <= off and off + w <= length, else a trap.\n",
    "@[simp] def aBytesLoad (w : Nat) (be : Bool) : AVal -> AVal -> AVal\n",
    "  | AVal.str bs, AVal.int o =>\n",
    "    if !aIsFix o then AVal.err \"not-fixnum\"\n",
    "    else if o < 0 ∨ bs.length < o.toNat + w then AVal.err \"oob\"\n",
    "    else\n",
    "      let ws := (bs.drop o.toNat).take w\n",
    "      AVal.int (Int.ofNat (aLeNat (if be then ws.reverse else ws)))\n",
    "  | AVal.str _, _ => AVal.err \"not-fixnum\"\n",
    "  | _, _ => AVal.err \"not-str\"\n",
    "@[simp] def aBytesU16At (s o : AVal) : AVal := aBytesLoad 2 false s o\n",
    "@[simp] def aBytesU32At (s o : AVal) : AVal := aBytesLoad 4 false s o\n",
    "@[simp] def aBytesU56At (s o : AVal) : AVal := aBytesLoad 7 false s o\n",
    "-- A value >= 2^60 is a BigInt at runtime: the model's Int is the same exact integer in [0, 2^64).\n",
    "@[simp] def aBytesU64At (s o : AVal) : AVal := aBytesLoad 8 false s o\n",
    "@[simp] def aBytesU16BeAt (s o : AVal) : AVal := aBytesLoad 2 true s o\n",
    "@[simp] def aBytesU32BeAt (s o : AVal) : AVal := aBytesLoad 4 true s o\n"
  ));
}

/// Raw byte constructors and the immutable builder model with the runtime's 2^28-byte cap.
// local
[[nodiscard]] std::string xal_emit_prelude_bytes_builders() {
  return al_bytes_concat(al_list(
    "-- The first k little-endian bytes of n.\n",
    "@[simp] def aLeBytes : Nat -> Nat -> List UInt8\n",
    "  | 0, _ => []\n",
    "  | k + 1, n => UInt8.ofNat (n % 256) :: aLeBytes k (n / 256)\n",
    "-- The low k bytes of an exact integer in two's complement (a BigInt contributes its low 64 bits, a fixnum\n",
    "-- its sign-extended word), i.e. x mod 2^(8k).\n",
    "@[simp] def aLowBytes (k : Nat) (x : Int) : List UInt8 := aLeBytes k (Int.toNat (x % ((2 : Int) ^ (8 * k))))\n",
    "@[simp] def aBytesOfInt (k : Nat) : AVal -> AVal\n",
    "  | AVal.int x => AVal.str (aLowBytes k x)\n",
    "  | _ => AVal.err \"not-num\"\n",
    "@[simp] def aBytesByte (x : AVal) : AVal := aBytesOfInt 1 x\n",
    "@[simp] def aBytesU32 (x : AVal) : AVal := aBytesOfInt 4 x\n",
    "@[simp] def aBytesU64 (x : AVal) : AVal := aBytesOfInt 8 x\n",
    "abbrev aStrbufMax : Nat := 268435456\n",
    "@[simp] def aIsStrbuf : AVal -> Bool | AVal.strbuf _ => true | _ => false\n",
    "-- rt_w1d_strbuf_reserve: a builder whose new length stays within the cap, else a trap.\n",
    "@[simp] def aStrbufAppend (bs : List UInt8) : AVal -> AVal\n",
    "  | AVal.strbuf xs => if xs.length + bs.length ≤ aStrbufMax then AVal.strbuf (xs ++ bs) else AVal.err \"oob\"\n",
    "  | _ => AVal.err \"not-strbuf\"\n",
    "-- rt_b_strbuf_new: a fixnum capacity in [0, 2^28]; the capacity is not observable.\n",
    "@[simp] def aStrbufNew : AVal -> AVal\n",
    "  | AVal.int n => if 0 ≤ n ∧ n ≤ 268435456 then AVal.strbuf [] else AVal.err \"oob\"\n",
    "  | _ => AVal.err \"oob\"\n",
    "@[simp] def aStrbufLen : AVal -> AVal | AVal.strbuf xs => AVal.int xs.length | _ => AVal.err \"not-strbuf\"\n",
    "@[simp] def aStrbufToStr : AVal -> AVal | AVal.strbuf xs => AVal.str xs | _ => AVal.err \"not-strbuf\"\n",
    "-- push-byte! wraps a fixnum mod 256 like bytes-byte; the value is checked before the builder.\n",
    "@[simp] def aStrbufPushByte (sb : AVal) : AVal -> AVal\n",
    "  | AVal.int b => if aIsFix b then aStrbufAppend [UInt8.ofNat (Int.toNat (b % 256))] sb else AVal.err \"not-num\"\n",
    "  | _ => AVal.err \"not-num\"\n",
    "-- push-uN! appends the low N/8 bytes of any exact integer; a non-integer traps before the builder is read.\n",
    "@[simp] def aStrbufPushWord (k : Nat) (sb : AVal) : AVal -> AVal\n",
    "  | AVal.int x => aStrbufAppend (aLowBytes k x) sb\n",
    "  | _ => AVal.err \"not-num\"\n",
    "@[simp] def aStrbufPushU16 (sb x : AVal) : AVal := aStrbufPushWord 2 sb x\n",
    "@[simp] def aStrbufPushU32 (sb x : AVal) : AVal := aStrbufPushWord 4 sb x\n",
    "@[simp] def aStrbufPushU56 (sb x : AVal) : AVal := aStrbufPushWord 7 sb x\n",
    "@[simp] def aStrbufPushU64 (sb x : AVal) : AVal := aStrbufPushWord 8 sb x\n",
    "@[simp] def aStrbufPushStr (sb : AVal) : AVal -> AVal\n",
    "  | AVal.str bs => aStrbufAppend bs sb\n",
    "  | _ => AVal.err \"not-str\"\n"
  ));
}

/// Bytes prelude chunk emitted after the text chunk: word loads, constructors and builders.
[[nodiscard]] std::string xal_emit_prelude_bytes() {
  return al_cat(xal_emit_prelude_bytes_loads(), xal_emit_prelude_bytes_builders());
}

/// AlienPrelude re-export names declared by the two bytes chunks, appended to `xal-emit-prelude-exports`.
[[nodiscard]] std::string xal_emit_prelude_bytes_exports() {
  return al_cat("aUtf8 aDecodeUtf8 aLeNat aBytesLoad aBytesU16At aBytesU32At aBytesU56At aBytesU64At aBytesU16BeAt ", "aBytesU32BeAt aLeBytes aLowBytes aBytesOfInt aBytesByte aBytesU32 aBytesU64 aStrbufMax aIsStrbuf aStrbufAppend ", "aStrbufNew aStrbufLen aStrbufToStr aStrbufPushByte aStrbufPushWord aStrbufPushU16 aStrbufPushU32 ", "aStrbufPushU56 aStrbufPushU64 aStrbufPushStr");
}


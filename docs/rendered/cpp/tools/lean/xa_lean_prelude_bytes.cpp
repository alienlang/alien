// [Alien pure view (cpp) | 18 fns, 0 structs | 0 effectful]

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
  } else if (al_equal(xar_case_k, al_sym("u64"))) {
    return "aU64";
  } else if (al_equal(xar_case_k, al_sym("u64->i64"))) {
    return "aU64ToI64";
  } else if (al_equal(xar_case_k, al_sym("u64-not"))) {
    return "aU64Not";
  } else if (al_equal(xar_case_k, al_sym("u64-bswap"))) {
    return "aU64Bswap";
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
  } else if (al_equal(xar_case_k, al_sym("u8-vec-u16-at"))) {
    return "aU8VecU16At";
  } else if (al_equal(xar_case_k, al_sym("u8-vec-u32-at"))) {
    return "aU8VecU32At";
  } else if (al_equal(xar_case_k, al_sym("u8-vec-u56-at"))) {
    return "aU8VecU56At";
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
  } else if (al_equal(xar_case_k, al_sym("u64+"))) {
    return "aU64Add";
  } else if (al_equal(xar_case_k, al_sym("u64-"))) {
    return "aU64Sub";
  } else if (al_equal(xar_case_k, al_sym("u64*"))) {
    return "aU64Mul";
  } else if (al_equal(xar_case_k, al_sym("u64-mulhi"))) {
    return "aU64MulHi";
  } else if (al_equal(xar_case_k, al_sym("u64-div"))) {
    return "aU64Div";
  } else if (al_equal(xar_case_k, al_sym("u64-rem"))) {
    return "aU64Rem";
  } else if (al_equal(xar_case_k, al_sym("u64-add-carry"))) {
    return "aU64AddCarry";
  } else if (al_equal(xar_case_k, al_sym("u64-sub-borrow"))) {
    return "aU64SubBorrow";
  } else if (al_equal(xar_case_k, al_sym("u64-and"))) {
    return "aU64And";
  } else if (al_equal(xar_case_k, al_sym("u64-or"))) {
    return "aU64Or";
  } else if (al_equal(xar_case_k, al_sym("u64-xor"))) {
    return "aU64Xor";
  } else if (al_equal(xar_case_k, al_sym("u64-shl"))) {
    return "aU64Shl";
  } else if (al_equal(xar_case_k, al_sym("u64-shr"))) {
    return "aU64Shr";
  } else if (al_equal(xar_case_k, al_sym("u64-sar"))) {
    return "aU64Sar";
  } else if (al_equal(xar_case_k, al_sym("u64-rotl"))) {
    return "aU64Rotl";
  } else if (al_equal(xar_case_k, al_sym("u64-rotr"))) {
    return "aU64Rotr";
  } else if (al_equal(xar_case_k, al_sym("u64="))) {
    return "aU64Eq";
  } else if (al_equal(xar_case_k, al_sym("u64<"))) {
    return "aU64Lt";
  } else if (al_equal(xar_case_k, al_sym("u64<="))) {
    return "aU64Le";
  } else if (al_equal(xar_case_k, al_sym("u64>"))) {
    return "aU64Gt";
  } else if (al_equal(xar_case_k, al_sym("u64>="))) {
    return "aU64Ge";
  } else {
    return nullptr;
  }
}

/// Three-argument byte/checksum/u8-vec builtins whose AVal model lives in the bytes prelude chunk.
[[nodiscard]] AlVal xal_bytes_builtin_ternary(auto op) {
  const auto xar_case_k = op;
  if (al_equal(xar_case_k, al_sym("adler32-combine"))) {
    return "aAdler32Combine";
  } else if (al_equal(xar_case_k, al_sym("u8-vec-set-u16"))) {
    return "aU8VecSetU16";
  } else if (al_equal(xar_case_k, al_sym("u8-vec-set-u32"))) {
    return "aU8VecSetU32";
  } else if (al_equal(xar_case_k, al_sym("u8-vec-set-u56"))) {
    return "aU8VecSetU56";
  } else {
    return nullptr;
  }
}

/// Four-argument byte/checksum/u8-vec builtins whose AVal model lives in the bytes prelude chunk.
[[nodiscard]] AlVal xal_bytes_builtin_quaternary(auto op) {
  const auto xar_case_k = op;
  if (al_equal(xar_case_k, al_sym("crc32-ieee-str"))) {
    return "aCrc32IeeeStr";
  } else if (al_equal(xar_case_k, al_sym("crc32-ieee-u8-vec"))) {
    return "aCrc32IeeeU8Vec";
  } else if (al_equal(xar_case_k, al_sym("adler32-update"))) {
    return "aAdler32Update";
  } else if (al_equal(xar_case_k, al_sym("u8-vec-fill"))) {
    return "aU8VecFill";
  } else {
    return nullptr;
  }
}

/// Five-argument u8-vec copy builtin whose AVal model lives in the bytes prelude chunk.
[[nodiscard]] AlVal xal_bytes_builtin_quinary(auto op) {
  const auto xar_case_k = op;
  if (al_equal(xar_case_k, al_sym("u8-vec-copy"))) {
    return "aU8VecCopy";
  } else {
    return nullptr;
  }
}

/// Admits the modelled byte builtins to the purity whitelist.
[[nodiscard]] AlVal xal_bytes_builtin_p(auto op) {
  return ((!al_is_null(xal_bytes_builtin_unary(op))) ||
    (!al_is_null(xal_bytes_builtin_binary(op))) ||
    (!al_is_null(xal_bytes_builtin_ternary(op))) ||
    (!al_is_null(xal_bytes_builtin_quaternary(op))) ||
    (!al_is_null(xal_bytes_builtin_quinary(op))));
}

/// Compiler arity of a modelled byte builtin as `(min . max)`, or nil when `op` is not one.
[[nodiscard]] AlVal xal_bytes_builtin_arity(auto op) {
  if (!al_is_null(xal_bytes_builtin_unary(op))) {
    return al_cons(int64_t{1}, int64_t{1});
  } else if (!al_is_null(xal_bytes_builtin_binary(op))) {
    return al_cons(int64_t{2}, int64_t{2});
  } else if (!al_is_null(xal_bytes_builtin_ternary(op))) {
    return al_cons(int64_t{3}, int64_t{3});
  } else if (!al_is_null(xal_bytes_builtin_quaternary(op))) {
    return al_cons(int64_t{4}, int64_t{4});
  } else if (!al_is_null(xal_bytes_builtin_quinary(op))) {
    return al_cons(int64_t{5}, int64_t{5});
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

/// Exact Init-only Lean 4 AVal models for IEEE 802.3 CRC-32 and RFC 1950 Adler-32.
// local
[[nodiscard]] std::string xal_emit_prelude_bytes_checksums() {
  return al_bytes_concat(al_list(
    "-- One reflected IEEE 802.3 CRC-32 byte step (polynomial 0xEDB88320) over Nat u32.\n",
    "def aCrc32IeeeBit (c : Nat) : Nat := if c % 2 == 1 then Nat.xor (c / 2) 3988292384 else c / 2\n",
    "def aCrc32IeeeByte (c : Nat) (b : UInt8) : Nat :=\n",
    "  aCrc32IeeeBit (aCrc32IeeeBit (aCrc32IeeeBit (aCrc32IeeeBit\n",
    "    (aCrc32IeeeBit (aCrc32IeeeBit (aCrc32IeeeBit (aCrc32IeeeBit (Nat.xor c b.toNat))))))))\n",
    "def aCrc32IeeeBytes (crc : Nat) : List UInt8 -> Nat\n",
    "  | [] => crc\n",
    "  | b :: bs => aCrc32IeeeBytes (aCrc32IeeeByte crc b) bs\n",
    "def aCrc32IeeeSlice (seed off count : Int) (bs : List UInt8) : AVal :=\n",
    "  if !(aIsFix seed && aIsFix off && aIsFix count) then AVal.err \"not-num\"\n",
    "  else if off < 0 ∨ count < 0 ∨ bs.length < off.toNat + count.toNat then AVal.err \"oob\"\n",
    "  else\n",
    "    let s32 := Int.toNat (seed % 4294967296)\n",
    "    if count == 0 then AVal.int (Int.ofNat s32)\n",
    "    else\n",
    "      let out := Nat.xor (aCrc32IeeeBytes (Nat.xor s32 4294967295) ((bs.drop off.toNat).take count.toNat)) 4294967295\n",
    "      AVal.int (Int.ofNat out)\n",
    "def aCrc32IeeeStr : AVal -> AVal -> AVal -> AVal -> AVal\n",
    "  | AVal.int seed, AVal.str bs, AVal.int off, AVal.int count => aCrc32IeeeSlice seed off count bs\n",
    "  | _, AVal.str _, _, _ => AVal.err \"not-num\"\n",
    "  | _, _, _, _ => AVal.err \"not-str\"\n",
    "def aCrc32IeeeU8Vec : AVal -> AVal -> AVal -> AVal -> AVal\n",
    "  | AVal.int seed, AVal.u8vec xs, AVal.int off, AVal.int count =>\n",
    "    aCrc32IeeeSlice seed off count (xs.map (fun x => UInt8.ofNat (Int.toNat (aU8Wrap x))))\n",
    "  | _, AVal.u8vec _, _, _ => AVal.err \"not-num\"\n",
    "  | _, _, _, _ => AVal.err \"type\"\n",
    "-- Canonical RFC 1950 Adler-32 state predicate: 0 <= st <= 0xFFFFFFFF and both a, b in 0..65520.\n",
    "def aAdler32Canon (st : Int) : Bool :=\n",
    "  aIsFix st && decide (0 ≤ st ∧ st ≤ 4294967295 ∧ st % 65536 < 65521 ∧ st / 65536 < 65521)\n",
    "def aAdler32Step (a b : Nat) : List UInt8 -> Nat × Nat\n",
    "  | [] => (a, b)\n",
    "  | x :: xs => let a1 := (a + x.toNat) % 65521; aAdler32Step a1 ((b + a1) % 65521) xs\n",
    "def aAdler32Slice (st off count : Int) (bs : List UInt8) : AVal :=\n",
    "  if !(aIsFix st && aIsFix off && aIsFix count) then AVal.err \"not-num\"\n",
    "  else if !aAdler32Canon st then AVal.err \"adler32-state\"\n",
    "  else if off < 0 ∨ count < 0 ∨ bs.length < off.toNat + count.toNat then AVal.err \"oob\"\n",
    "  else if count == 0 then AVal.int st\n",
    "  else\n",
    "    let r := aAdler32Step (st.toNat % 65536) (st.toNat / 65536) ((bs.drop off.toNat).take count.toNat)\n",
    "    AVal.int (Int.ofNat (r.2 * 65536 + r.1))\n",
    "def aAdler32Update : AVal -> AVal -> AVal -> AVal -> AVal\n",
    "  | AVal.int st, AVal.str bs, AVal.int off, AVal.int count => aAdler32Slice st off count bs\n",
    "  | AVal.int st, AVal.u8vec xs, AVal.int off, AVal.int count =>\n",
    "    aAdler32Slice st off count (xs.map (fun x => UInt8.ofNat (Int.toNat (aU8Wrap x))))\n",
    "  | _, AVal.str _, _, _ => AVal.err \"not-num\"\n",
    "  | _, AVal.u8vec _, _, _ => AVal.err \"not-num\"\n",
    "  | _, _, _, _ => AVal.err \"type\"\n",
    "def aAdler32Combine : AVal -> AVal -> AVal -> AVal\n",
    "  | AVal.int s1, AVal.int s2, AVal.int len2 =>\n",
    "    if !(aIsFix s1 && aIsFix s2 && aIsFix len2) then AVal.err \"not-num\"\n",
    "    else if !(aAdler32Canon s1 && aAdler32Canon s2) then AVal.err \"adler32-state\"\n",
    "    else if len2 < 0 then AVal.err \"adler32-len\"\n",
    "    else\n",
    "      let rem := len2.toNat % 65521\n",
    "      let a1 := s1.toNat % 65536\n",
    "      let sum1 := (a1 + s2.toNat % 65536 + 65520) % 65521\n",
    "      let sum2 := ((rem * a1) % 65521 + s1.toNat / 65536 + s2.toNat / 65536 + 65521 - rem) % 65521\n",
    "      AVal.int (Int.ofNat (sum2 * 65536 + sum1))\n",
    "  | _, _, _ => AVal.err \"not-num\"\n"
  ));
}

/// Exact Init-only Lean 4 AVal models for u8-vec little-endian word loads/stores, memmove copy, and fill.
// local
[[nodiscard]] std::string xal_emit_prelude_u8_word_ops() {
  return al_bytes_concat(al_list(
    "-- Little-endian unsigned word loads on u8-vec (width 2, 4, or 7): checks 0 <= off and off + w <= len.\n",
    "@[simp] def aU8VecLoad (w : Nat) : AVal -> AVal -> AVal\n",
    "  | AVal.u8vec xs, AVal.int o =>\n",
    "    if !aIsFix o then AVal.err \"oob\"\n",
    "    else if o < 0 ∨ xs.length < o.toNat + w then AVal.err \"oob\"\n",
    "    else\n",
    "      let ws := ((xs.drop o.toNat).take w).map (fun x => UInt8.ofNat (Int.toNat (aU8Wrap x)))\n",
    "      AVal.int (Int.ofNat (aLeNat ws))\n",
    "  | AVal.u8vec _, _ => AVal.err \"oob\"\n",
    "  | _, _ => AVal.err \"type\"\n",
    "@[simp] def aU8VecU16At (v o : AVal) : AVal := aU8VecLoad 2 v o\n",
    "@[simp] def aU8VecU32At (v o : AVal) : AVal := aU8VecLoad 4 v o\n",
    "@[simp] def aU8VecU56At (v o : AVal) : AVal := aU8VecLoad 7 v o\n",
    "-- Little-endian word stores on u8-vec (width 2, 4, or 7): validates receiver, bounds, and fixnum val.\n",
    "@[simp] def aU8VecSetWord (w : Nat) : AVal -> AVal -> AVal -> AVal\n",
    "  | AVal.u8vec xs, AVal.int o, AVal.int x =>\n",
    "    if !aIsFix o then AVal.err \"oob\"\n",
    "    else if o < 0 ∨ xs.length < o.toNat + w then AVal.err \"oob\"\n",
    "    else if !aIsFix x then AVal.err \"not-num\"\n",
    "    else\n",
    "      let bs := (aLowBytes w x).map (fun b => Int.ofNat b.toNat)\n",
    "      AVal.u8vec (xs.take o.toNat ++ bs ++ xs.drop (o.toNat + w))\n",
    "  | AVal.u8vec xs, AVal.int o, _ =>\n",
    "    if !aIsFix o ∨ o < 0 ∨ xs.length < o.toNat + w then AVal.err \"oob\"\n",
    "    else AVal.err \"not-num\"\n",
    "  | AVal.u8vec _, _, _ => AVal.err \"oob\"\n",
    "  | _, _, _ => AVal.err \"type\"\n",
    "@[simp] def aU8VecSetU16 (v o x : AVal) : AVal := aU8VecSetWord 2 v o x\n",
    "@[simp] def aU8VecSetU32 (v o x : AVal) : AVal := aU8VecSetWord 4 v o x\n",
    "@[simp] def aU8VecSetU56 (v o x : AVal) : AVal := aU8VecSetWord 7 v o x\n",
    "-- Memmove-safe bulk copy between u8-vecs: reads src before updating dst, checking both spans first.\n",
    "@[simp] def aU8VecCopy : AVal -> AVal -> AVal -> AVal -> AVal -> AVal\n",
    "  | AVal.u8vec ds, AVal.int doff, AVal.u8vec ss, AVal.int soff, AVal.int cnt =>\n",
    "    if !(aIsFix doff && aIsFix soff && aIsFix cnt) then AVal.err \"oob\"\n",
    "    else if doff < 0 ∨ soff < 0 ∨ cnt < 0 ∨ ds.length < doff.toNat + cnt.toNat ∨ ss.length < soff.toNat + cnt.toNat then\n",
    "      AVal.err \"oob\"\n",
    "    else if cnt == 0 then AVal.u8vec ds\n",
    "    else\n",
    "      let mid := ((ss.drop soff.toNat).take cnt.toNat).map aU8Wrap\n",
    "      AVal.u8vec (ds.take doff.toNat ++ mid ++ ds.drop (doff.toNat + cnt.toNat))\n",
    "  | AVal.u8vec _, _, AVal.u8vec _, _, _ => AVal.err \"oob\"\n",
    "  | _, _, _, _, _ => AVal.err \"type\"\n",
    "-- Bulk byte fill on u8-vec: validates receiver, bounds, and fixnum byte before empty-span return.\n",
    "@[simp] def aU8VecFill : AVal -> AVal -> AVal -> AVal -> AVal\n",
    "  | AVal.u8vec ds, AVal.int o, AVal.int cnt, AVal.int b =>\n",
    "    if !(aIsFix o && aIsFix cnt) then AVal.err \"oob\"\n",
    "    else if o < 0 ∨ cnt < 0 ∨ ds.length < o.toNat + cnt.toNat then AVal.err \"oob\"\n",
    "    else if !aIsFix b then AVal.err \"not-num\"\n",
    "    else if cnt == 0 then AVal.u8vec ds\n",
    "    else AVal.u8vec (ds.take o.toNat ++ List.replicate cnt.toNat (aU8Wrap b) ++ ds.drop (o.toNat + cnt.toNat))\n",
    "  | AVal.u8vec ds, AVal.int o, AVal.int cnt, _ =>\n",
    "    if !(aIsFix o && aIsFix cnt) ∨ o < 0 ∨ cnt < 0 ∨ ds.length < o.toNat + cnt.toNat then AVal.err \"oob\"\n",
    "    else AVal.err \"not-num\"\n",
    "  | AVal.u8vec _, _, _, _ => AVal.err \"oob\"\n",
    "  | _, _, _, _ => AVal.err \"type\"\n"
  ));
}

/// Exact Init-only Lean 4 `UInt64` semantics for all 25 native wrapping 64-bit `u64` ALU builtins.
// local
[[nodiscard]] std::string xal_emit_prelude_u64_ops() {
  return al_bytes_concat(al_list(
    "-- Native 64-bit wrapping unsigned ALU builtins, exact UInt64 (mod 2^64) semantics.\n",
    "@[simp] def aU64Mod : Int := 18446744073709551616\n",
    "@[simp] def aU64OfInt (n : Int) : UInt64 := UInt64.ofNat (Int.emod n aU64Mod).toNat\n",
    "@[simp] def aU64Val (u : UInt64) : AVal := AVal.int (Int.ofNat u.toNat)\n",
    "@[simp] def aU64 : AVal -> AVal | AVal.int x => aU64Val (aU64OfInt x) | _ => AVal.err \"not-num\"\n",
    "@[simp] def aU64ToI64 : AVal -> AVal\n",
    "  | AVal.int x => let u := (aU64OfInt x).toNat; AVal.int (if u >= 9223372036854775808 then Int.ofNat u - aU64Mod else Int.ofNat u)\n",
    "  | _ => AVal.err \"not-num\"\n",
    "@[simp] def aU64Not : AVal -> AVal | AVal.int x => aU64Val (~~~(aU64OfInt x)) | _ => AVal.err \"not-num\"\n",
    "@[simp] def aU64BswapU (u : UInt64) : UInt64 :=\n",
    "  ((u &&& 0xFF) <<< 56) ||| (((u >>> 8) &&& 0xFF) <<< 48) ||| (((u >>> 16) &&& 0xFF) <<< 40) ||| (((u >>> 24) &&& 0xFF) <<< 32) |||\n",
    "  (((u >>> 32) &&& 0xFF) <<< 24) ||| (((u >>> 40) &&& 0xFF) <<< 16) ||| (((u >>> 48) &&& 0xFF) <<< 8) ||| ((u >>> 56) &&& 0xFF)\n",
    "@[simp] def aU64Bswap : AVal -> AVal | AVal.int x => aU64Val (aU64BswapU (aU64OfInt x)) | _ => AVal.err \"not-num\"\n",
    "@[simp] def aU64Add : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aU64Val (aU64OfInt a + aU64OfInt b) | _, _ => AVal.err \"not-num\"\n",
    "@[simp] def aU64Sub : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aU64Val (aU64OfInt a - aU64OfInt b) | _, _ => AVal.err \"not-num\"\n",
    "@[simp] def aU64Mul : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aU64Val (aU64OfInt a * aU64OfInt b) | _, _ => AVal.err \"not-num\"\n",
    "@[simp] def aU64MulHi : AVal -> AVal -> AVal\n",
    "  | AVal.int a, AVal.int b => AVal.int (Int.ofNat (((aU64OfInt a).toNat * (aU64OfInt b).toNat) / 18446744073709551616))\n",
    "  | _, _ => AVal.err \"not-num\"\n",
    "@[simp] def aU64Div : AVal -> AVal -> AVal\n",
    "  | AVal.int a, AVal.int b => let ub := aU64OfInt b; if ub == 0 then AVal.err \"div0\" else aU64Val (aU64OfInt a / ub)\n",
    "  | _, _ => AVal.err \"not-num\"\n",
    "@[simp] def aU64Rem : AVal -> AVal -> AVal\n",
    "  | AVal.int a, AVal.int b => let ub := aU64OfInt b; if ub == 0 then AVal.err \"div0\" else aU64Val (aU64OfInt a % ub)\n",
    "  | _, _ => AVal.err \"not-num\"\n",
    "@[simp] def aU64AddCarry : AVal -> AVal -> AVal\n",
    "  | AVal.int a, AVal.int b => AVal.int (if (aU64OfInt a).toNat + (aU64OfInt b).toNat >= 18446744073709551616 then 1 else 0)\n",
    "  | _, _ => AVal.err \"not-num\"\n",
    "@[simp] def aU64SubBorrow : AVal -> AVal -> AVal\n",
    "  | AVal.int a, AVal.int b => AVal.int (if (aU64OfInt a).toNat < (aU64OfInt b).toNat then 1 else 0)\n",
    "  | _, _ => AVal.err \"not-num\"\n",
    "@[simp] def aU64And : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aU64Val (aU64OfInt a &&& aU64OfInt b) | _, _ => AVal.err \"not-num\"\n",
    "@[simp] def aU64Or  : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aU64Val (aU64OfInt a ||| aU64OfInt b) | _, _ => AVal.err \"not-num\"\n",
    "@[simp] def aU64Xor : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aU64Val (aU64OfInt a ^^^ aU64OfInt b) | _, _ => AVal.err \"not-num\"\n",
    "@[simp] def aU64Shl : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aU64Val (aU64OfInt a <<< (aU64OfInt b &&& 63)) | _, _ => AVal.err \"not-num\"\n",
    "@[simp] def aU64Shr : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aU64Val (aU64OfInt a >>> (aU64OfInt b &&& 63)) | _, _ => AVal.err \"not-num\"\n",
    "@[simp] def aU64Sar : AVal -> AVal -> AVal\n",
    "  | AVal.int a, AVal.int b =>\n",
    "    let ua := (aU64OfInt a).toNat\n",
    "    let sa : Int := if ua >= 9223372036854775808 then Int.ofNat ua - aU64Mod else Int.ofNat ua\n",
    "    aU64Val (aU64OfInt (Int.fdiv sa ((2 : Int) ^ ((aU64OfInt b &&& 63).toNat))))\n",
    "  | _, _ => AVal.err \"not-num\"\n",
    "@[simp] def aU64Rotl : AVal -> AVal -> AVal\n",
    "  | AVal.int a, AVal.int b =>\n",
    "    let ua := aU64OfInt a; let k := aU64OfInt b &&& 63\n",
    "    aU64Val ((ua <<< k) ||| (ua >>> ((64 - k) &&& 63)))\n",
    "  | _, _ => AVal.err \"not-num\"\n",
    "@[simp] def aU64Rotr : AVal -> AVal -> AVal\n",
    "  | AVal.int a, AVal.int b =>\n",
    "    let ua := aU64OfInt a; let k := aU64OfInt b &&& 63\n",
    "    aU64Val ((ua >>> k) ||| (ua <<< ((64 - k) &&& 63)))\n",
    "  | _, _ => AVal.err \"not-num\"\n",
    "@[simp] def aU64Eq : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (aU64OfInt a == aU64OfInt b) | _, _ => AVal.err \"not-num\"\n",
    "@[simp] def aU64Lt : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide ((aU64OfInt a).toNat < (aU64OfInt b).toNat)) | _, _ => AVal.err \"not-num\"\n",
    "@[simp] def aU64Le : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide ((aU64OfInt a).toNat <= (aU64OfInt b).toNat)) | _, _ => AVal.err \"not-num\"\n",
    "@[simp] def aU64Gt : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide ((aU64OfInt a).toNat > (aU64OfInt b).toNat)) | _, _ => AVal.err \"not-num\"\n",
    "@[simp] def aU64Ge : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide ((aU64OfInt a).toNat >= (aU64OfInt b).toNat)) | _, _ => AVal.err \"not-num\"\n"
  ));
}

/// Bytes prelude chunk emitted after the text chunk: word loads, constructors, builders, checksums, u8-vec, and u64 ops.
[[nodiscard]] std::string xal_emit_prelude_bytes() {
  return al_bytes_concat(al_list(
    xal_emit_prelude_bytes_loads(),
    xal_emit_prelude_bytes_builders(),
    xal_emit_prelude_bytes_checksums(),
    xal_emit_prelude_u8_word_ops(),
    xal_emit_prelude_u64_ops()
  ));
}

/// AlienPrelude re-export names declared by the bytes chunks, appended to `xal-emit-prelude-exports`.
[[nodiscard]] std::string xal_emit_prelude_bytes_exports() {
  return al_cat("aUtf8 aDecodeUtf8 aLeNat aBytesLoad aBytesU16At aBytesU32At aBytesU56At aBytesU64At aBytesU16BeAt ", "aBytesU32BeAt aLeBytes aLowBytes aBytesOfInt aBytesByte aBytesU32 aBytesU64 aStrbufMax aIsStrbuf aStrbufAppend ", "aStrbufNew aStrbufLen aStrbufToStr aStrbufPushByte aStrbufPushWord aStrbufPushU16 aStrbufPushU32 ", "aStrbufPushU56 aStrbufPushU64 aStrbufPushStr ", "aCrc32IeeeBit aCrc32IeeeByte aCrc32IeeeBytes aCrc32IeeeSlice aCrc32IeeeStr aCrc32IeeeU8Vec ", "aAdler32Canon aAdler32Step aAdler32Slice aAdler32Update aAdler32Combine ", "aU8VecLoad aU8VecU16At aU8VecU32At aU8VecU56At aU8VecSetWord aU8VecSetU16 aU8VecSetU32 aU8VecSetU56 ", "aU64Mod aU64OfInt aU64Val aU64 aU64ToI64 aU64Not aU64BswapU aU64Bswap aU64Add aU64Sub aU64Mul aU64MulHi ", "aU64Div aU64Rem aU64AddCarry aU64SubBorrow aU64And aU64Or aU64Xor aU64Shl aU64Shr aU64Sar aU64Rotl aU64Rotr ", "aU64Eq aU64Lt aU64Le aU64Gt aU64Ge ", "aU8VecCopy aU8VecFill");
}


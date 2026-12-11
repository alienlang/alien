// [Alien pure view (cpp) | 7 fns, 0 structs | 7 effectful]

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
template <typename T> inline bool al_truthy(const T& x) { return !al_is_null(x); }
template <typename A, typename F> inline AlVal al_and(const A& a, F&& b) { return al_truthy(a) ? AlVal(b()) : AlVal(nullptr); }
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
template <typename C> inline auto al_head(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.first; xs.second; }) return xs.first;
  else if constexpr (requires { xs.head; }) return xs.head;
  else if constexpr (requires { xs.front(); xs.empty(); } && !std::is_same_v<D, std::string>) return xs.empty() ? typename D::value_type{} : static_cast<typename D::value_type>(xs.front());
  else { (void)xs; return AlVal{}; }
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
template <typename X, typename C> inline bool al_member(const X& x, const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    for (const auto& e : xs) { if (al_equal(x, e)) return true; }
    return false;
  } else { (void)x; (void)xs; return false; }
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

/// Verifies `xao-collect-match-subpat-vars` on type patterns and record patterns (puns, subpats, defaults, keys).
// local
// effects: !io
[[nodiscard]] bool xao_st_t18_binders() {
  const auto v1 = xao_collect_match_subpat_vars(sexp(al_sym(":"), al_sym("x"), al_sym("i64")), nullptr);
  const auto v2 = xao_collect_match_subpat_vars(
    sexp(al_sym(":"), al_sym("x"), sexp(al_sym("or"), al_sym("i64"), al_sym("str"))),
    nullptr
  );
  const auto v3 = xao_collect_match_subpat_vars(
    sexp(
      al_sym("record"),
      sexp(al_sym(":host")),
      sexp(al_sym(":port"), al_sym("p")),
      sexp(
        al_sym(":timeout"),
        al_sym(":opt"),
        al_sym("tmo"),
        sexp(al_sym("+"), al_sym("a"), int64_t{1})
      ),
      al_sym("&open")
    ),
    nullptr
  );
  const auto v4 = xao_collect_match_subpat_vars(
    sexp(
      al_sym("record"),
      sexp(al_sym(":_")),
      sexp(al_sym(":t")),
      sexp(al_sym(":nil")),
      sexp(
        al_sym(":a"),
        al_sym(":opt"),
        al_sym("_"),
        sexp(al_sym("+"), al_sym("b"), int64_t{1})
      )
    ),
    nullptr
  );
  const auto v5 = xao_collect_match_subpat_vars(
    sexp(
      al_sym("record"),
      sexp(al_sym(":a"), sexp(al_sym(":"), al_sym("x"), al_sym("i64"))),
      sexp(al_sym(":b"), al_sym(":opt"), sexp(al_sym("cons"), al_sym("y"), al_sym("z")))
    ),
    nullptr
  );
  return al_truthy(xao_st_report(
    "t18-pattern-binder-collection",
    (al_equal(v1, sexp(al_sym("x"))) &&
      al_equal(v2, sexp(al_sym("x"))) &&
      (!(al_is_null(al_member(al_sym("host"), v3)))) &&
      (!(al_is_null(al_member(al_sym("p"), v3)))) &&
      (!(al_is_null(al_member(al_sym("tmo"), v3)))) &&
      (al_len(v3) == int64_t{3}) &&
      al_is_null(v4) &&
      (!(al_is_null(al_member(al_sym("x"), v5)))) &&
      (!(al_is_null(al_member(al_sym("y"), v5)))) &&
      (!(al_is_null(al_member(al_sym("z"), v5)))) &&
      (al_len(v5) == int64_t{3})),
    "(: p T) collects only p; record collects puns, subpats, and default binders only"
  ));
}

/// Verifies reserved-name and ->> bad-head parity for if-some/when-some/if-match/when-match and default ->> checks.
// local
// effects: !io
[[nodiscard]] bool xao_st_t18_reserved_and_thread() {
  return al_truthy(xao_st_report(
    "t18-reserved-and-thread-heads",
    al_and(
      xao_macro_reserved_p(al_sym("if-some")),
      [&]() -> AlVal {
        return al_and(
          xao_macro_reserved_p(al_sym("when-some")),
          [&]() -> AlVal {
            return al_and(
              xao_macro_reserved_p(al_sym("if-match")),
              [&]() -> AlVal {
                return al_and(
                  xao_macro_reserved_p(al_sym("when-match")),
                  [&]() -> AlVal {
                    return al_and(
                      xao_thread_bad_head_p("if-some"),
                      [&]() -> AlVal {
                        return al_and(
                          xao_thread_bad_head_p("when-some"),
                          [&]() -> AlVal {
                            return al_and(
                              xao_thread_bad_head_p("if-match"),
                              [&]() -> AlVal {
                                return al_and(
                                  xao_thread_bad_head_p("when-match"),
                                  [&]() -> AlVal {
                                    return al_and(
                                      al_is_null(al_head(xao_parse_program("(def f () (->> 1 (if-some (x 2))))"))),
                                      [&]() -> AlVal {
                                        return al_and(
                                          al_is_null(al_head(xao_parse_program("(def f () (->> 1 (when-match _ 2)))"))),
                                          [&]() -> AlVal {
                                            return al_and(
                                              al_is_null(al_head(xao_parse_program("(def f (v) (match v ((record (:a :opt x (->>))) x)))"))),
                                              [&]() -> AlVal {
                                                return al_head(xao_parse_program("(def f (v) (match v ((record (:a :opt x (->> 1 inc))) x)))"));
                                              }
                                            );
                                          }
                                        );
                                      }
                                    );
                                  }
                                );
                              }
                            );
                          }
                        );
                      }
                    );
                  }
                );
              }
            );
          }
        );
      }
    ),
    "if-some/when-some/if-match/when-match reserved and bad ->> heads; defaults checked for ->>"
  ));
}

/// Verifies purity tracking of record defaults and the four binding forms (with exact binder scoping).
// local
// effects: !io
[[nodiscard]] bool xao_st_t18_purity() {
  return al_truthy(xao_st_report(
    "t18-purity-defaults-and-binding-forms",
    al_and(
      xao_pure_expr_p(
        sexp(
          al_sym("match"),
          al_sym("v"),
          sexp(
            sexp(
              al_sym("record"),
              sexp(al_sym(":a"), al_sym("x")),
              sexp(
                al_sym(":b"),
                al_sym(":opt"),
                al_sym("y"),
                sexp(al_sym("+"), int64_t{1}, int64_t{2})
              )
            ),
            sexp(al_sym("+"), al_sym("x"), al_sym("y"))
          )
        )
      ),
      [&]() -> AlVal {
        return al_and(
          al_is_null(xao_pure_expr_p(
            sexp(
              al_sym("match"),
              al_sym("v"),
              sexp(
                sexp(
                  al_sym("record"),
                  sexp(al_sym(":a"), al_sym("x")),
                  sexp(al_sym(":b"), al_sym(":opt"), al_sym("y"), sexp(al_sym("print"), int64_t{1}))
                ),
                sexp(al_sym("+"), al_sym("x"), al_sym("y"))
              )
            )
          )),
          [&]() -> AlVal {
            return al_and(
              xao_pure_expr_p(
                sexp(
                  al_sym("if-some"),
                  sexp(
                    sexp(al_sym("x"), int64_t{1}),
                    sexp(al_sym("y"), sexp(al_sym("+"), al_sym("x"), int64_t{2}))
                  ),
                  sexp(al_sym("+"), al_sym("x"), al_sym("y")),
                  int64_t{0}
                )
              ),
              [&]() -> AlVal {
                return al_and(
                  al_is_null(xao_pure_expr_p(
                    sexp(
                      al_sym("if-some"),
                      sexp(
                        sexp(al_sym("x"), int64_t{1}),
                        sexp(al_sym("y"), sexp(al_sym("print"), al_sym("x")))
                      ),
                      sexp(al_sym("+"), al_sym("x"), al_sym("y")),
                      int64_t{0}
                    )
                  )),
                  [&]() -> AlVal {
                    return al_and(
                      al_is_null(xao_pure_expr_p(
                        sexp(
                          al_sym("if-some"),
                          sexp(al_sym("x"), int64_t{1}),
                          al_sym("x"),
                          sexp(al_sym("print"), int64_t{0})
                        )
                      )),
                      [&]() -> AlVal {
                        return al_and(
                          xao_pure_expr_p(
                            sexp(
                              al_sym("when-some"),
                              sexp(al_sym("x"), int64_t{1}),
                              sexp(al_sym("+"), al_sym("x"), int64_t{2})
                            )
                          ),
                          [&]() -> AlVal {
                            return al_and(
                              xao_pure_expr_p(
                                sexp(
                                  al_sym("if-match"),
                                  sexp(
                                    al_sym("record"),
                                    sexp(al_sym(":a"), al_sym("x")),
                                    sexp(
                                      al_sym(":b"),
                                      al_sym(":opt"),
                                      al_sym("y"),
                                      sexp(al_sym("+"), int64_t{1}, int64_t{2})
                                    )
                                  ),
                                  al_sym("v"),
                                  sexp(al_sym("+"), al_sym("x"), al_sym("y")),
                                  int64_t{0}
                                )
                              ),
                              [&]() -> AlVal {
                                return al_and(
                                  al_is_null(xao_pure_expr_p(
                                    sexp(
                                      al_sym("if-match"),
                                      sexp(
                                        al_sym("record"),
                                        sexp(al_sym(":a"), al_sym("x")),
                                        sexp(al_sym(":b"), al_sym(":opt"), al_sym("y"), sexp(al_sym("print"), int64_t{1}))
                                      ),
                                      al_sym("v"),
                                      sexp(al_sym("+"), al_sym("x"), al_sym("y")),
                                      int64_t{0}
                                    )
                                  )),
                                  [&]() -> AlVal {
                                    return xao_pure_expr_p(
                                      sexp(
                                        al_sym("when-match"),
                                        sexp(al_sym(":"), al_sym("x"), al_sym("i64")),
                                        al_sym("v"),
                                        sexp(al_sym("+"), al_sym("x"), int64_t{1})
                                      )
                                    );
                                  }
                                );
                              }
                            );
                          }
                        );
                      }
                    );
                  }
                );
              }
            );
          }
        );
      }
    ),
    "record defaults and if-some/when-some/if-match/when-match purity classification"
  ));
}

/// Verifies optimizations never rewrite inside a type of (: p T) or a record key, never rewrite a
/// variable/builtin shadowed by a record pun or pattern binder, and DO rewrite defaults in enclosing scope.
// local
// effects: (!io !fs-ro !try)
[[nodiscard]] bool xao_st_t18_pattern_rewrites(auto laws) {
  return al_truthy(xao_all_pass(
    xao_st_t15_chk(
      "t18-no-rewrite-in-type-or-key",
      al_cat("(type Pos (i64 it (> it (fx+ 0 0))))\n", "(def f ((v any) (n i64)) -> i64 (match v ((: x (i64 it (> it (fx+ 1 0)))) (fx+ n 0)) ((record (:a x)) (fx+ n 0)) (_ 0)))\n"),
      al_list(
        "(: x (i64 it (> it (fx+ 1 0))))",
        "(record (:a x))",
        "((: x (i64 it (> it (fx+ 1 0)))) n)",
        "((record (:a x)) n)"
      ),
      al_list("(fx+ n 0)"),
      int64_t{1},
      laws
    ),
    xao_st_t15_chk(
      "t18-type-name-does-not-shadow-body",
      "(def f ((i64 i64) v) -> i64 (match v ((: x i64) (fx+ i64 0)) (_ 0)))\n",
      al_list("((: x i64) i64)"),
      al_list("(fx+ i64 0)"),
      int64_t{1},
      laws
    ),
    xao_st_t15_chk(
      "t18-pun-shadows-builtin-and-litget",
      al_cat("(def f ((x i64) v) (match v ((record (:fx+)) (fx+ x 0)) ((record (:get)) (get (map ':a 1) ':a)) (_ 0)))\n", xao_st_t15_sib()),
      al_list(
        "((record (:fx+)) (fx+ x 0))",
        "((record (:get)) (get (map ':a 1) ':a))",
        "(def sib ((x i64)) -> i64 7)"
      ),
      nullptr,
      int64_t{1},
      laws
    ),
    xao_st_t15_chk(
      "t18-default-rewritten-in-enclosing-scope-body-shadowed",
      "(def f ((x i64) v) (match v ((record (:a :opt x (fx+ x 0))) (fx* x 8)) ((record (:x)) (fx* x 8)) (_ 0)))\n",
      al_list("((record (:a :opt x x)) (fx* x 8))", "((record (:x)) (fx* x 8))"),
      al_list("(fx+ x 0)"),
      int64_t{1},
      laws
    ),
    xao_st_t15_chk(
      "t18-nested-default-rewritten-and-taint-safe",
      "(def g ((x i64) (bi int) v) (match v ((record (:k (record (:m :opt m (fx+ x 0)))) (:q :opt q (fx* bi 8))) (list m q)) (_ nil)))\n",
      al_list("(:m :opt m x)", "(:q :opt q (fx* bi 8))"),
      al_list("(fx+ x 0)"),
      int64_t{1},
      laws
    )
  ));
}

/// Verifies scoping, shadowing, taint, and optimization for if-some, when-some, if-match, and when-match.
// local
// effects: (!io !fs-ro !try)
[[nodiscard]] bool xao_st_t18_binding_forms(auto laws) {
  return al_truthy(xao_all_pass(
    xao_st_t15_chk(
      "t18-if-some-sequential-shadow-and-else-scope",
      "(def f ((a i64) b) (if-some ((fx+ b) (y (fx+ a 0))) (fx+ a 0) (fx+ a 0)))\n",
      al_list("(if-some ((fx+ b) (y (fx+ a 0))) (fx+ a 0) a)"),
      nullptr,
      int64_t{1},
      laws
    ),
    xao_st_t15_chk(
      "t18-if-some-and-when-some-rewrites",
      al_cat("(def f1 ((a i64)) (if-some (x (fx+ a 0)) (fx+ a 0) (fx+ a 0)))\n", "(def f2 ((a i64)) (when-some ((x (fx+ a 0)) ((y i64) (fx+ a 0))) (fx+ y 0)))\n"),
      al_list("(if-some (x a) a a)", "(when-some ((x a) ((y i64) a)) y)"),
      al_list("(fx+ a 0)", "(fx+ y 0)"),
      int64_t{2},
      laws
    ),
    xao_st_t15_chk(
      "t18-if-match-scoping-and-default-rewrite",
      al_cat("(def m1 ((x i64) v) (if-match (record (:a :opt x (fx+ x 0))) v (fx* x 8) (fx+ x 0)))\n", "(def m2 ((x i64) v) (if-match (record (:fx+)) v (fx+ x 0) (fx+ x 0)))\n", "(def m3 ((x i64) v) (when-match (: y i64) (fx+ x 0) (fx+ x 0)))\n"),
      al_list(
        "(if-match (record (:a :opt x x)) v (fx* x 8) x)",
        "(if-match (record (:fx+)) v (fx+ x 0) x)",
        "(when-match (: y i64) x x)"
      ),
      nullptr,
      int64_t{3},
      laws
    )
  ));
}

/// Verifies that the independent congruence verifier accepts legal default rewrites and rejects forged type/key/binder rewrites.
// local
// effects: !io
[[nodiscard]] bool xao_st_t18_verifier(auto laws) {
  const auto lmap = xao_build_law_map(laws);
  const auto iv = al_put(AlMap{}, al_sym("x"), al_sym("fix"));
  return al_truthy(xao_st_report(
    "t18-pattern-congruence-verifier",
    al_and(
      xao_t18_vstep_pat(
        sexp(
          al_sym("record"),
          sexp(
            al_sym(":a"),
            al_sym(":opt"),
            al_sym("y"),
            sexp(al_sym("fx+"), al_sym("x"), int64_t{0})
          )
        ),
        sexp(al_sym("record"), sexp(al_sym(":a"), al_sym(":opt"), al_sym("y"), al_sym("x"))),
        al_sym("fxadd-zero-r"),
        al_sym("fwd"),
        lmap,
        nullptr,
        AlMap{},
        iv,
        nullptr
      ),
      [&]() -> AlVal {
        return (al_is_null(xao_t18_vstep_pat(
            sexp(al_sym(":"), al_sym("y"), sexp(al_sym("fx+"), al_sym("x"), int64_t{0})),
            sexp(al_sym(":"), al_sym("y"), al_sym("x")),
            al_sym("fxadd-zero-r"),
            al_sym("fwd"),
            lmap,
            nullptr,
            AlMap{},
            iv,
            nullptr
          )) &&
          al_is_null(xao_t18_vstep_pat(
            sexp(al_sym("record"), sexp(al_sym(":a"), al_sym("y"))),
            sexp(al_sym("record"), sexp(al_sym(":b"), al_sym("y"))),
            al_sym("fxadd-zero-r"),
            al_sym("fwd"),
            lmap,
            nullptr,
            AlMap{},
            iv,
            nullptr
          )) &&
          al_is_null(xao_t18_vstep_pat(
            sexp(al_sym("record"), sexp(al_sym(":a"), al_sym(":opt"), al_sym("y"), al_sym("x"))),
            sexp(al_sym("record"), sexp(al_sym(":a"), al_sym(":opt"), al_sym("z"), al_sym("x"))),
            al_sym("fxadd-zero-r"),
            al_sym("fwd"),
            lmap,
            nullptr,
            AlMap{},
            iv,
            nullptr
          )));
      }
    ),
    "verifier accepts default rewrites and rejects forged type, key, or binder changes"
  ));
}

/// Wave-T18 Pillar A gate for alien-opt.
// effects: (!io !fs-ro !try)
[[nodiscard]] bool xao_st_test_t18(auto laws) {
  return al_truthy(xao_all_pass(
    xao_st_t18_binders(),
    xao_st_t18_reserved_and_thread(),
    xao_st_t18_purity(),
    xao_st_t18_pattern_rewrites(laws),
    xao_st_t18_binding_forms(laws),
    xao_st_t18_verifier(laws)
  ));
}


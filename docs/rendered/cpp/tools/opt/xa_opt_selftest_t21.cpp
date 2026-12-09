// [Alien pure view (cpp) | 6 fns, 0 structs | 4 effectful]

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
template <typename T> inline bool al_truthy(const T& x) { return !al_is_null(x); }
template <typename A, typename F> inline AlVal al_and(const A& a, F&& b) { return al_truthy(a) ? AlVal(b()) : AlVal(nullptr); }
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

/// Build a depth-9 nested linear length expression `(+ 1 (+ 1 ...))` to verify the depth-8 parse budget.
// local
[[nodiscard]] AlVal xao_st_t21_deep_len(int64_t d) {
  if (d <= int64_t{0}) {
    return al_sym("n");
  } else {
    return al_list(al_sym("+"), int64_t{1}, xao_st_t21_deep_len(al_fx_sub(d, int64_t{1})));
  }
}

/// Build a 9-variable map `v1..v9` to verify the 8-distinct-variable length budget.
// local
[[nodiscard]] AlVal xao_st_t21_nine_tpset() {
  return al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(AlMap{}, "v1", true), "v2", true), "v3", true), "v4", true), "v5", true), "v6", true), "v7", true), "v8", true), "v9", true);
}

/// Verify linear length grammar acceptance across all six families, `!`/`&`, `(? ...)`, `fn`, and return splitting.
// local
// effects: !io
[[nodiscard]] bool xao_st_t21_len_grammar_ok() {
  const auto tp = al_put(al_put(AlMap{}, "m", true), "n", true);
  const auto tp9 = xao_st_t21_nine_tpset();
  const auto ok_pos = xao_proper_list_all_p(
    sexp(
      sexp(al_sym("vec"), al_sym("i64"), sexp(al_sym("+"), al_sym("m"), al_sym("n"))),
      sexp(al_sym("!vec"), al_sym("i64"), sexp(al_sym("+"), al_sym("m"), al_sym("n"))),
      sexp(al_sym("&vec"), al_sym("i64"), sexp(al_sym("+"), al_sym("m"), al_sym("n"))),
      sexp(al_sym("i64-vec"), sexp(al_sym("+"), al_sym("m"), int64_t{1})),
      sexp(al_sym("!i64-vec"), sexp(al_sym("-"), al_sym("m"), int64_t{1})),
      sexp(al_sym("&i64-vec"), sexp(al_sym("*"), int64_t{2}, al_sym("n"))),
      sexp(al_sym("f64-vec"), sexp(al_sym("*"), al_sym("n"), int64_t{3})),
      sexp(
        al_sym("!f64-vec"),
        sexp(al_sym("+"), int64_t{1}, sexp(al_sym("*"), int64_t{2}, al_sym("n")))
      ),
      sexp(
        al_sym("&f64-vec"),
        sexp(al_sym("-"), sexp(al_sym("+"), al_sym("m"), al_sym("n")), int64_t{1})
      ),
      sexp(
        al_sym("f32-vec"),
        sexp(
          al_sym("+"),
          al_sym("m"),
          al_sym("n"),
          int64_t{1},
          int64_t{2},
          int64_t{3},
          int64_t{4},
          int64_t{5},
          int64_t{6}
        )
      ),
      sexp(al_sym("!f32-vec"), sexp(al_sym("*"), int64_t{0}, al_sym("n"))),
      sexp(al_sym("&f32-vec"), sexp(al_sym("*"), int64_t{1048576}, al_sym("n"))),
      sexp(
        al_sym("i32-vec"),
        sexp(al_sym("-"), sexp(al_sym("+"), int64_t{1048576}, al_sym("n")), int64_t{1048576})
      ),
      sexp(al_sym("!i32-vec"), sexp(al_sym("+"), al_sym("m"), al_sym("n"))),
      sexp(al_sym("&i32-vec"), sexp(al_sym("-"), al_sym("m"), al_sym("n"))),
      sexp(
        al_sym("u8-vec"),
        sexp(
          al_sym("+"),
          sexp(al_sym("*"), int64_t{2}, al_sym("m")),
          sexp(al_sym("*"), int64_t{3}, al_sym("n"))
        )
      ),
      sexp(al_sym("!u8-vec"), sexp(al_sym("+"), int64_t{1}, al_sym("n"))),
      sexp(al_sym("&u8-vec"), sexp(al_sym("+"), al_sym("m"), int64_t{0})),
      sexp(
        al_sym("?"),
        sexp(al_sym("vec"), al_sym("i64"), sexp(al_sym("+"), al_sym("m"), al_sym("n")))
      ),
      sexp(al_sym("?"), sexp(al_sym("f64-vec"), sexp(al_sym("-"), al_sym("n"), int64_t{1}))),
      sexp(
        al_sym("fn"),
        sexp(
          sexp(al_sym("vec"), al_sym("i64"), al_sym("m")),
          sexp(al_sym("vec"), al_sym("i64"), al_sym("n"))
        ),
        sexp(al_sym("vec"), al_sym("i64"), sexp(al_sym("+"), al_sym("m"), al_sym("n")))
      ),
      sexp(
        al_sym("record"),
        sexp(al_sym(":v"), sexp(al_sym("vec"), al_sym("i64"), al_sym("n"))),
        sexp(al_sym(":w"), sexp(al_sym("f64-vec"), int64_t{4}))
      )
    ),
    [=](auto ty) -> AlVal {
      return xao_type_expr_p_with(ty, tp, nullptr);
    }
  );
  const auto ok_8v = xao_type_expr_p_with(
    sexp(
      al_sym("vec"),
      al_sym("i64"),
      sexp(
        al_sym("+"),
        al_sym("v1"),
        al_sym("v2"),
        al_sym("v3"),
        al_sym("v4"),
        al_sym("v5"),
        al_sym("v6"),
        al_sym("v7"),
        al_sym("v8")
      )
    ),
    tp9,
    nullptr
  );
  const auto ok_9term = xao_type_expr_p_with(
    sexp(
      al_sym("vec"),
      al_sym("i64"),
      sexp(
        al_sym("+"),
        int64_t{1},
        sexp(
          al_sym("+"),
          al_sym("v1"),
          al_sym("v2"),
          al_sym("v3"),
          al_sym("v4"),
          al_sym("v5"),
          al_sym("v6"),
          al_sym("v7"),
          al_sym("v8")
        )
      )
    ),
    tp9,
    nullptr
  );
  const auto ok_ret_nosplit = (al_equal(xao_split_ret_refinement_with(
      sexp(al_sym("f64-vec"), sexp(al_sym("+"), al_sym("m"), al_sym("n"))),
      tp
    ), al_cons(sexp(al_sym("f64-vec"), sexp(al_sym("+"), al_sym("m"), al_sym("n"))), nullptr)) &&
    al_equal(xao_split_ret_refinement_with(
      sexp(al_sym("!i64-vec"), sexp(al_sym("-"), al_sym("n"), int64_t{1})),
      tp
    ), al_cons(sexp(al_sym("!i64-vec"), sexp(al_sym("-"), al_sym("n"), int64_t{1})), nullptr)) &&
    al_equal(xao_split_ret_refinement_with(
      sexp(
        sexp(al_sym("f64-vec"), sexp(al_sym("+"), al_sym("m"), al_sym("n"))),
        sexp(al_sym(">"), sexp(al_sym("f64-vec-len"), al_sym("result")), int64_t{0})
      ),
      tp
    ), al_cons(sexp(al_sym("f64-vec"), sexp(al_sym("+"), al_sym("m"), al_sym("n"))), sexp(al_sym(">"), sexp(al_sym("f64-vec-len"), al_sym("result")), int64_t{0}))));
  return al_truthy(xao_st_report(
    "t21c-len-grammar-accept",
    al_and(
      ok_pos,
      [&]() -> AlVal {
        return al_and(
          ok_8v,
          [&]() -> AlVal {
            return al_and(ok_9term, [&]() -> AlVal { return ok_ret_nosplit; });
          }
        );
      }
    ),
    "compound linear lengths across six families, !/&, (? ...), fn, 8 vars, 9-term sum, and return split"
  ));
}

/// Verify linear length grammar rejections: C1 negative const, C2 nonlinear, C7 budgets/overflow, C8 ops, C9 record field.
// local
// effects: !io
[[nodiscard]] bool xao_st_t21_len_grammar_rej() {
  const auto tp = al_put(al_put(AlMap{}, "m", true), "n", true);
  const auto tp9 = xao_st_t21_nine_tpset();
  const auto ok_neg = xao_proper_list_all_p(
    al_list(
      sexp(al_sym("vec"), al_sym("i64"), sexp(al_sym("-"), int64_t{2}, int64_t{5})),
      sexp(al_sym("f64-vec"), sexp(al_sym("-"), int64_t{0}, int64_t{1})),
      sexp(al_sym("vec"), al_sym("i64"), sexp(al_sym("*"), al_sym("m"), al_sym("n"))),
      sexp(
        al_sym("f64-vec"),
        sexp(
          al_sym("*"),
          sexp(al_sym("+"), al_sym("m"), int64_t{1}),
          sexp(al_sym("+"), al_sym("n"), int64_t{1})
        )
      ),
      sexp(al_sym("vec"), al_sym("i64"), sexp(al_sym("/"), al_sym("n"), int64_t{2})),
      sexp(al_sym("vec"), al_sym("i64"), sexp(al_sym("mod"), al_sym("n"), int64_t{2})),
      sexp(al_sym("vec"), al_sym("i64"), sexp(al_sym("+"), al_sym("n"))),
      sexp(
        al_sym("vec"),
        al_sym("i64"),
        sexp(
          al_sym("+"),
          int64_t{1},
          int64_t{2},
          int64_t{3},
          int64_t{4},
          int64_t{5},
          int64_t{6},
          int64_t{7},
          int64_t{8},
          int64_t{9}
        )
      ),
      sexp(al_sym("vec"), al_sym("i64"), sexp(al_sym("-"), al_sym("n"))),
      sexp(
        al_sym("vec"),
        al_sym("i64"),
        sexp(al_sym("-"), al_sym("m"), al_sym("n"), int64_t{1})
      ),
      sexp(al_sym("vec"), al_sym("i64"), sexp(al_sym("*"), int64_t{-1}, al_sym("n"))),
      sexp(al_sym("vec"), al_sym("i64"), sexp(al_sym("*"), int64_t{1048577}, al_sym("n"))),
      sexp(
        al_sym("vec"),
        al_sym("i64"),
        sexp(al_sym("*"), int64_t{1048576}, sexp(al_sym("*"), int64_t{2}, al_sym("n")))
      ),
      sexp(al_sym("vec"), al_sym("i64"), sexp(al_sym("+"), int64_t{1048576}, int64_t{1})),
      sexp(al_sym("vec"), al_sym("i64"), sexp(al_sym("+"), al_sym("m"), al_sym("k"))),
      sexp(al_sym("vec"), al_sym("n"), sexp(al_sym("+"), al_sym("n"), int64_t{1})),
      sexp(
        al_sym("list"),
        sexp(al_sym("i64-vec"), sexp(al_sym("+"), al_sym("m"), al_sym("n")))
      ),
      sexp(
        al_sym("record"),
        sexp(
          al_sym(":v"),
          sexp(al_sym("vec"), al_sym("i64"), sexp(al_sym("+"), al_sym("m"), al_sym("n")))
        )
      ),
      al_list(al_sym("vec"), al_sym("i64"), xao_st_t21_deep_len(int64_t{9}))
    ),
    [=](auto ty) -> AlVal {
      return al_is_null(xao_type_expr_p_with(ty, tp, true));
    }
  );
  const auto ok_9v = al_is_null(xao_type_expr_p_with(
    sexp(
      al_sym("vec"),
      al_sym("i64"),
      sexp(
        al_sym("+"),
        al_sym("v1"),
        sexp(
          al_sym("+"),
          al_sym("v2"),
          al_sym("v3"),
          al_sym("v4"),
          al_sym("v5"),
          al_sym("v6"),
          al_sym("v7"),
          al_sym("v8"),
          al_sym("v9")
        )
      )
    ),
    tp9,
    true
  ));
  return al_truthy(xao_st_report(
    "t21c-len-grammar-reject",
    al_and(ok_neg, [&]() -> AlVal { return ok_9v; }),
    "C1 negative const, C2 nonlinear, C7 budgets/canon overflow, C8 ops, C9 record field, role clash rejected"
  ));
}

/// Verify the six Pillar C builtins are pure and allocating (never total, never int/fix, never dropped, shadowing respected).
// local
// effects: !io
[[nodiscard]] bool xao_st_t21_builtins_and_guards(auto laws) {
  const auto bi_ops = sexp(
    al_sym("vec-append"),
    al_sym("vec-push"),
    al_sym("vec-sub"),
    al_sym("vec-take"),
    al_sym("vec-drop"),
    al_sym("vec-tail")
  );
  const auto ok_pure = xao_proper_list_all_p(
    bi_ops,
    [=](auto op) -> AlVal {
      return xao_pure_op_p(op);
    }
  );
  const auto ok_nontotal = (al_is_null(xao_total_expr_p(
      sexp(al_sym("vec-append"), al_sym("a"), al_sym("b")),
      al_put(al_put(AlMap{}, al_sym("a"), true), al_sym("b"), true),
      AlMap{}
    )) &&
    al_is_null(xao_total_expr_p(
      sexp(al_sym("vec-push"), al_sym("v"), int64_t{1}),
      al_put(AlMap{}, al_sym("v"), true),
      AlMap{}
    )) &&
    al_is_null(xao_total_expr_p(
      sexp(al_sym("vec-sub"), al_sym("v"), int64_t{0}, int64_t{1}),
      al_put(AlMap{}, al_sym("v"), true),
      AlMap{}
    )) &&
    al_is_null(xao_total_expr_p(
      sexp(al_sym("vec-take"), al_sym("v"), int64_t{1}),
      al_put(AlMap{}, al_sym("v"), true),
      AlMap{}
    )) &&
    al_is_null(xao_total_expr_p(
      sexp(al_sym("vec-drop"), al_sym("v"), int64_t{1}),
      al_put(AlMap{}, al_sym("v"), true),
      AlMap{}
    )) &&
    al_is_null(xao_total_expr_p(
      sexp(al_sym("vec-tail"), al_sym("v")),
      al_put(AlMap{}, al_sym("v"), true),
      AlMap{}
    )) &&
    al_is_null(xao_int_result_p(sexp(al_sym("vec-push"), al_sym("v"), int64_t{1}), AlMap{}, AlMap{})) &&
    al_is_null(xao_fix_result_p(sexp(al_sym("vec-tail"), al_sym("v")), AlMap{}, AlMap{})));
  const auto ok_shadow = al_and(
    xao_pure_expr_p(sexp(al_sym("vec-append"), al_sym("a"), al_sym("b"))),
    [&]() -> AlVal {
      return (al_is_null(xao_pure_expr_sh_p(
          sexp(al_sym("vec-append"), al_sym("a"), al_sym("b")),
          al_put(AlMap{}, al_sym("vec-append"), true),
          nullptr
        )) &&
        al_is_null(xao_pure_expr_sh_p(
          sexp(al_sym("vec-push"), al_sym("v"), al_sym("x")),
          al_put(AlMap{}, al_sym("vec-push"), true),
          nullptr
        )) &&
        al_is_null(xao_pure_expr_sh_p(
          sexp(al_sym("vec-sub"), al_sym("v"), int64_t{0}, int64_t{1}),
          al_put(AlMap{}, al_sym("vec-sub"), true),
          nullptr
        )) &&
        al_is_null(xao_pure_expr_sh_p(
          sexp(al_sym("vec-take"), al_sym("v"), int64_t{1}),
          al_put(AlMap{}, al_sym("vec-take"), true),
          nullptr
        )) &&
        al_is_null(xao_pure_expr_sh_p(
          sexp(al_sym("vec-drop"), al_sym("v"), int64_t{1}),
          al_put(AlMap{}, al_sym("vec-drop"), true),
          nullptr
        )) &&
        al_is_null(xao_pure_expr_sh_p(
          sexp(al_sym("vec-tail"), al_sym("v")),
          al_put(AlMap{}, al_sym("vec-tail"), true),
          nullptr
        )));
    }
  );
  return al_truthy(xao_all_pass(
    xao_st_report(
      "t21c-builtins-pure-nontotal-shadow",
      al_and(
        ok_pure,
        [&]() -> AlVal {
          return al_and(ok_nontotal, [&]() -> AlVal { return ok_shadow; });
        }
      ),
      "six builtins are pure, non-total, non-int, and respect lexical shadowing"
    ),
    xao_st_check_prog(
      "t21c-no-drop-partial-and-guards-preserved",
      al_cat("(def (f m n) ((a (vec i64 m)) (b (vec i64 n)) (k i64)) -> (vec i64 (+ m n))\n", "  (let ((_dead (car (cons 1 (vec-tail a)))))\n", "    (if (fx>= k 0) (vec-append a (vec-sub b (fx+ 0 0) (len b))) (vec-append a b))))\n", "(def (g n) ((v (f64-vec n)) (x i64)) -> (f64-vec (+ n 1))\n", "  (vec-push v (fx+ x 0)))\n", "(def keep-guard ((a (vec i64)) (b (vec i64))) -> (vec i64)\n", "  (if (fx= (len a) (len b)) (vec-append a b) (vec-append a b)))\n", "(def keep-nonint ((v (vec i64))) -> i64\n", "  (let ((x (vec-push v 1))) (fx+ x 0)))\n", "(def (clash n) ((a (vec n (+ n 1)))) -> i64 (fx+ 1 2))\n", "(def (bad-rec m n) ((r (record (:v (vec i64 (+ m n)))))) -> i64 (fx+ 1 2))\n"),
      sexp(
        sexp(
          al_sym("def"),
          sexp(al_sym("f"), al_sym("m"), al_sym("n")),
          sexp(
            sexp(al_sym("a"), sexp(al_sym("vec"), al_sym("i64"), al_sym("m"))),
            sexp(al_sym("b"), sexp(al_sym("vec"), al_sym("i64"), al_sym("n"))),
            sexp(al_sym("k"), al_sym("i64"))
          ),
          al_sym("->"),
          sexp(al_sym("vec"), al_sym("i64"), sexp(al_sym("+"), al_sym("m"), al_sym("n"))),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("_dead"),
                sexp(
                  al_sym("car"),
                  sexp(al_sym("cons"), int64_t{1}, sexp(al_sym("vec-tail"), al_sym("a")))
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("fx>="), al_sym("k"), int64_t{0}),
              sexp(
                al_sym("vec-append"),
                al_sym("a"),
                sexp(al_sym("vec-sub"), al_sym("b"), int64_t{0}, sexp(al_sym("len"), al_sym("b")))
              ),
              sexp(al_sym("vec-append"), al_sym("a"), al_sym("b"))
            )
          )
        ),
        sexp(
          al_sym("def"),
          sexp(al_sym("g"), al_sym("n")),
          sexp(
            sexp(al_sym("v"), sexp(al_sym("f64-vec"), al_sym("n"))),
            sexp(al_sym("x"), al_sym("i64"))
          ),
          al_sym("->"),
          sexp(al_sym("f64-vec"), sexp(al_sym("+"), al_sym("n"), int64_t{1})),
          sexp(al_sym("vec-push"), al_sym("v"), al_sym("x"))
        ),
        sexp(
          al_sym("def"),
          al_sym("keep-guard"),
          sexp(
            sexp(al_sym("a"), sexp(al_sym("vec"), al_sym("i64"))),
            sexp(al_sym("b"), sexp(al_sym("vec"), al_sym("i64")))
          ),
          al_sym("->"),
          sexp(al_sym("vec"), al_sym("i64")),
          sexp(
            al_sym("if"),
            sexp(al_sym("fx="), sexp(al_sym("len"), al_sym("a")), sexp(al_sym("len"), al_sym("b"))),
            sexp(al_sym("vec-append"), al_sym("a"), al_sym("b")),
            sexp(al_sym("vec-append"), al_sym("a"), al_sym("b"))
          )
        ),
        sexp(
          al_sym("def"),
          al_sym("keep-nonint"),
          sexp(sexp(al_sym("v"), sexp(al_sym("vec"), al_sym("i64")))),
          al_sym("->"),
          al_sym("i64"),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("x"), sexp(al_sym("vec-push"), al_sym("v"), int64_t{1}))),
            sexp(al_sym("fx+"), al_sym("x"), int64_t{0})
          )
        ),
        sexp(
          al_sym("def"),
          sexp(al_sym("clash"), al_sym("n")),
          sexp(
            sexp(
              al_sym("a"),
              sexp(al_sym("vec"), al_sym("n"), sexp(al_sym("+"), al_sym("n"), int64_t{1}))
            )
          ),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx+"), int64_t{1}, int64_t{2})
        ),
        sexp(
          al_sym("def"),
          sexp(al_sym("bad-rec"), al_sym("m"), al_sym("n")),
          sexp(
            sexp(
              al_sym("r"),
              sexp(
                al_sym("record"),
                sexp(
                  al_sym(":v"),
                  sexp(al_sym("vec"), al_sym("i64"), sexp(al_sym("+"), al_sym("m"), al_sym("n")))
                )
              )
            )
          ),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx+"), int64_t{1}, int64_t{2})
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "t21c-shadowed-builtin-opaque",
      al_cat("(def vec-push (v x) !io (print x) v)\n", "(def caller ((v (vec i64)) (x i64)) -> (vec i64) !io\n", "  (if (fx= x 0) (vec-push v (fx+ x 0)) (vec-push v x)))\n", "(def local-shadow ((v (vec i64)) (x i64)) -> i64\n", "  (let ((vec-tail (lambda (u) (fx+ 1 2)))) (car (cons (fx+ x 0) (funcall vec-tail v)))))\n"),
      sexp(
        sexp(
          al_sym("def"),
          al_sym("vec-push"),
          sexp(al_sym("v"), al_sym("x")),
          al_sym("!io"),
          sexp(al_sym("print"), al_sym("x")),
          al_sym("v")
        ),
        sexp(
          al_sym("def"),
          al_sym("caller"),
          sexp(
            sexp(al_sym("v"), sexp(al_sym("vec"), al_sym("i64"))),
            sexp(al_sym("x"), al_sym("i64"))
          ),
          al_sym("->"),
          sexp(al_sym("vec"), al_sym("i64")),
          al_sym("!io"),
          sexp(
            al_sym("if"),
            sexp(al_sym("fx="), al_sym("x"), int64_t{0}),
            sexp(al_sym("vec-push"), al_sym("v"), al_sym("x")),
            sexp(al_sym("vec-push"), al_sym("v"), al_sym("x"))
          )
        ),
        sexp(
          al_sym("def"),
          al_sym("local-shadow"),
          sexp(
            sexp(al_sym("v"), sexp(al_sym("vec"), al_sym("i64"))),
            sexp(al_sym("x"), al_sym("i64"))
          ),
          al_sym("->"),
          al_sym("i64"),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("vec-tail"), sexp(al_sym("lambda"), sexp(al_sym("u")), int64_t{3}))),
            sexp(
              al_sym("car"),
              sexp(
                al_sym("cons"),
                al_sym("x"),
                sexp(al_sym("funcall"), al_sym("vec-tail"), al_sym("v"))
              )
            )
          )
        )
      ),
      laws
    )
  ));
}

/// Run all Wave-T21 Pillar C optimizer self-tests.
// effects: !io
[[nodiscard]] bool xao_st_test_t21(auto laws) {
  return al_truthy(xao_all_pass(
    xao_st_t21_len_grammar_ok(),
    xao_st_t21_len_grammar_rej(),
    xao_st_t21_builtins_and_guards(laws)
  ));
}


// [Alien pure view (cpp) | 18 fns, 0 structs | 3 effectful]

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
template <typename A, typename F> inline AlVal al_or(const A& a, F&& b) { return al_truthy(a) ? AlVal(a) : AlVal(b()); }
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
template <typename C, typename I> inline auto al_nth(const C& c, const I& i) { return al_at(c, i); }
template <typename X, typename C> inline bool al_member(const X& x, const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    for (const auto& e : xs) { if (al_equal(x, e)) return true; }
    return false;
  } else { (void)x; (void)xs; return false; }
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
inline std::vector<std::string> al_sys_argv() { return {}; }

/// Build an Alien-S condition expression testing whether C env var `dlbl` equals single ASCII char `ch`.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_zc_env_ch(auto pv, auto ch) {
  return al_list(
    al_sym("and"),
    al_list(al_sym("!="), pv, int64_t{0}),
    al_list(
      al_sym("=="),
      al_list(
        al_sym("zext"),
        al_sym("i64"),
        al_list(al_sym("load"), al_sym("i8"), al_list(al_sym("i64->ptr"), pv), int64_t{0})
      ),
      ch
    ),
    al_list(
      al_sym("=="),
      al_list(
        al_sym("zext"),
        al_sym("i64"),
        al_list(al_sym("load"), al_sym("i8"), al_list(al_sym("i64->ptr"), pv), int64_t{1})
      ),
      int64_t{0}
    )
  );
}

/// Build an Alien-S `getenv` pointer expression for data label `dlbl` (string payload at +14).
// local
[[nodiscard]] AlVal xa_air_rt_w1d_zc_getenv(auto dlbl) {
  return al_list(
    al_sym("call-ext-raw"),
    "getenv",
    int64_t{0},
    al_list(
      al_sym("+"),
      al_list(al_sym("val->i64"), al_list(al_sym("data"), dlbl)),
      int64_t{14}
    )
  );
}

/// Lazy thread-safe no-TC hardware capability probes for AEAD (`rt_w1d_aead_hw_flags`) and SHA (`rt_w1d_sha256_hw_flag`).
// local
[[nodiscard]] AlVal xa_air_rt_w1d_zc_hw_probes() {
  const auto env_no_aead = xa_air_rt_w1d_zc_getenv("rt_d_aead_no_hw");
  const auto env_no_sha = xa_air_rt_w1d_zc_getenv("rt_d_pal_no_sha_ni");
  const auto env_a64_s2 = xa_air_rt_w1d_zc_getenv("rt_d_a64_sha2");
  const auto sha_off_binds = al_list(
    al_list(al_sym("p_ns"), al_sym("i64"), env_no_sha),
    al_list(al_sym("p_s2"), al_sym("i64"), env_a64_s2),
    al_list(
      al_sym("off1"),
      al_sym("i64"),
      al_list(
        al_sym("if"),
        xa_air_rt_w1d_zc_env_ch(al_sym("p_ns"), int64_t{49}),
        int64_t{1},
        int64_t{0}
      )
    ),
    al_list(
      al_sym("off2"),
      al_sym("i64"),
      al_list(
        al_sym("if"),
        xa_air_rt_w1d_zc_env_ch(al_sym("p_s2"), int64_t{48}),
        int64_t{1},
        int64_t{0}
      )
    )
  );
  return al_list(
    al_list(
      al_sym("routine"),
      "rt_w1d_aead_hw_flags",
      nullptr,
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
      al_list(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("p"),
            al_sym("ptr"),
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_aead_hw_flags"))
            )
          ),
          sexp(
            al_sym("f"),
            al_sym("i64"),
            sexp(al_sym("load-acq"), al_sym("i64"), al_sym("p"), int64_t{0})
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), al_sym("f"), int64_t{0}),
          sexp(al_sym("ret"), al_sym("f"))
        ),
        al_list(
          al_sym("let"),
          sexp(sexp(al_sym("v"), al_sym("i64"), int64_t{1})),
          al_list(
            al_sym("impl"),
            sexp(al_sym("wasm32"), sexp(al_sym("set!"), al_sym("v"), int64_t{1})),
            sexp(al_sym("windows"), sexp(al_sym("set!"), al_sym("v"), int64_t{1})),
            sexp(
              al_sym("x86-64-none"),
              sexp(al_sym("set!"), al_sym("v"), sexp(al_sym("call"), "rt_aead_hw_probe", int64_t{0}))
            ),
            sexp(al_sym("freestanding"), sexp(al_sym("set!"), al_sym("v"), int64_t{1})),
            sexp(
              al_sym("static"),
              sexp(al_sym("set!"), al_sym("v"), sexp(al_sym("call"), "rt_aead_hw_probe", int64_t{0}))
            ),
            al_list(
              al_sym("apple"),
              al_list(
                al_sym("let"),
                al_list(al_list(al_sym("p_no"), al_sym("i64"), env_no_aead)),
                al_list(
                  al_sym("if"),
                  xa_air_rt_w1d_zc_env_ch(al_sym("p_no"), int64_t{49}),
                  sexp(al_sym("set!"), al_sym("v"), int64_t{1}),
                  sexp(
                    al_sym("set!"),
                    al_sym("v"),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("=="), sexp(al_sym("arch-id")), int64_t{1}),
                      int64_t{67},
                      int64_t{1}
                    )
                  )
                )
              )
            ),
            al_list(
              al_sym("aarch64"),
              al_list(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("envp"),
                    al_sym("i64"),
                    sexp(
                      al_sym("load"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_cli_envp")),
                      int64_t{0}
                    )
                  )
                ),
                al_list(
                  al_sym("if"),
                  sexp(al_sym("!="), al_sym("envp"), int64_t{0}),
                  sexp(al_sym("set!"), al_sym("v"), sexp(al_sym("call"), "rt_aead_hw_probe", int64_t{0})),
                  al_list(
                    al_sym("let"),
                    al_list(al_list(al_sym("p_no"), al_sym("i64"), env_no_aead)),
                    al_list(
                      al_sym("if"),
                      xa_air_rt_w1d_zc_env_ch(al_sym("p_no"), int64_t{49}),
                      sexp(al_sym("set!"), al_sym("v"), int64_t{1}),
                      sexp(
                        al_sym("let"),
                        sexp(
                          sexp(
                            al_sym("hw"),
                            al_sym("i64"),
                            sexp(al_sym("call-ext-raw"), "getauxval", int64_t{0}, int64_t{16})
                          )
                        ),
                        sexp(
                          al_sym("set!"),
                          al_sym("v"),
                          sexp(
                            al_sym("call"),
                            "rt_aead_hw_probe",
                            sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("hw"), int64_t{1}), int64_t{1})
                          )
                        )
                      )
                    )
                  )
                )
              )
            ),
            al_list(
              al_sym("x86-64"),
              al_list(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("envp"),
                    al_sym("i64"),
                    sexp(
                      al_sym("load"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_cli_envp")),
                      int64_t{0}
                    )
                  )
                ),
                al_list(
                  al_sym("if"),
                  sexp(al_sym("!="), al_sym("envp"), int64_t{0}),
                  sexp(al_sym("set!"), al_sym("v"), sexp(al_sym("call"), "rt_aead_hw_probe", int64_t{0})),
                  al_list(
                    al_sym("let*"),
                    al_list(
                      al_list(al_sym("p_no"), al_sym("i64"), env_no_aead),
                      sexp(
                        al_sym("c0"),
                        al_sym("i64"),
                        sexp(
                          al_sym("if"),
                          sexp(al_sym("!="), al_sym("p_no"), int64_t{0}),
                          sexp(
                            al_sym("zext"),
                            al_sym("i64"),
                            sexp(al_sym("load"), al_sym("i8"), sexp(al_sym("i64->ptr"), al_sym("p_no")), int64_t{0})
                          ),
                          int64_t{0}
                        )
                      ),
                      sexp(
                        al_sym("c1"),
                        al_sym("i64"),
                        sexp(
                          al_sym("if"),
                          sexp(
                            al_sym("and"),
                            sexp(al_sym(">="), al_sym("c0"), int64_t{49}),
                            sexp(al_sym("<="), al_sym("c0"), int64_t{52})
                          ),
                          sexp(
                            al_sym("zext"),
                            al_sym("i64"),
                            sexp(al_sym("load"), al_sym("i8"), sexp(al_sym("i64->ptr"), al_sym("p_no")), int64_t{1})
                          ),
                          int64_t{1}
                        )
                      )
                    ),
                    sexp(
                      al_sym("if"),
                      sexp(
                        al_sym("and"),
                        sexp(al_sym("=="), al_sym("c0"), int64_t{49}),
                        sexp(al_sym("=="), al_sym("c1"), int64_t{0})
                      ),
                      sexp(al_sym("set!"), al_sym("v"), int64_t{1}),
                      sexp(
                        al_sym("let"),
                        sexp(sexp(al_sym("hw"), al_sym("i64"), sexp(al_sym("call"), "rt_aead_hw_probe", int64_t{0}))),
                        sexp(
                          al_sym("if"),
                          sexp(
                            al_sym("and"),
                            sexp(al_sym("=="), al_sym("c0"), int64_t{50}),
                            sexp(al_sym("=="), al_sym("c1"), int64_t{0})
                          ),
                          sexp(al_sym("set!"), al_sym("v"), sexp(al_sym("and"), al_sym("hw"), int64_t{-217})),
                          sexp(
                            al_sym("if"),
                            sexp(
                              al_sym("and"),
                              sexp(al_sym("=="), al_sym("c0"), int64_t{51}),
                              sexp(al_sym("=="), al_sym("c1"), int64_t{0})
                            ),
                            sexp(al_sym("set!"), al_sym("v"), sexp(al_sym("and"), al_sym("hw"), int64_t{-193})),
                            sexp(
                              al_sym("if"),
                              sexp(
                                al_sym("and"),
                                sexp(al_sym("=="), al_sym("c0"), int64_t{52}),
                                sexp(al_sym("=="), al_sym("c1"), int64_t{0})
                              ),
                              sexp(al_sym("set!"), al_sym("v"), sexp(al_sym("and"), al_sym("hw"), int64_t{-129})),
                              sexp(al_sym("set!"), al_sym("v"), al_sym("hw"))
                            )
                          )
                        )
                      )
                    )
                  )
                )
              )
            ),
            sexp(
              al_sym("portable"),
              sexp(al_sym("set!"), al_sym("v"), sexp(al_sym("call"), "rt_aead_hw_probe", int64_t{0}))
            )
          ),
          sexp(al_sym("store-rel"), al_sym("i64"), al_sym("p"), int64_t{0}, al_sym("v")),
          sexp(al_sym("ret"), al_sym("v"))
        )
      )
    ),
    al_list(
      al_sym("routine"),
      "rt_w1d_sha256_hw_flag",
      nullptr,
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
      al_list(
        al_sym("impl"),
        sexp(
          al_sym("static"),
          sexp(
            al_sym("ret"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_has_sha_ni")),
              int64_t{0}
            )
          )
        ),
        sexp(al_sym("wasm32"), sexp(al_sym("ret"), int64_t{0})),
        sexp(al_sym("windows"), sexp(al_sym("ret"), int64_t{0})),
        sexp(al_sym("freestanding"), sexp(al_sym("ret"), int64_t{0})),
        al_list(
          al_sym("apple"),
          al_list(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("pp"),
                al_sym("ptr"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_sha_hw_probed"))
                )
              ),
              sexp(
                al_sym("sp"),
                al_sym("ptr"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_has_sha_ni"))
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("!="),
                sexp(al_sym("load-acq"), al_sym("i64"), al_sym("pp"), int64_t{0}),
                int64_t{0}
              ),
              sexp(al_sym("ret"), sexp(al_sym("load-acq"), al_sym("i64"), al_sym("sp"), int64_t{0}))
            ),
            al_list(
              al_sym("let*"),
              xa_append_fast(
                sha_off_binds,
                sexp(
                  sexp(
                    al_sym("v"),
                    al_sym("i64"),
                    sexp(
                      al_sym("if"),
                      sexp(
                        al_sym("or"),
                        sexp(al_sym("!="), al_sym("off1"), int64_t{0}),
                        sexp(al_sym("!="), al_sym("off2"), int64_t{0})
                      ),
                      int64_t{0},
                      int64_t{1}
                    )
                  )
                )
              ),
              sexp(al_sym("store-rel"), al_sym("i64"), al_sym("sp"), int64_t{0}, al_sym("v")),
              sexp(al_sym("store-rel"), al_sym("i64"), al_sym("pp"), int64_t{0}, int64_t{1}),
              sexp(al_sym("ret"), al_sym("v"))
            )
          )
        ),
        al_list(
          al_sym("aarch64"),
          al_list(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("pp"),
                al_sym("ptr"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_sha_hw_probed"))
                )
              ),
              sexp(
                al_sym("sp"),
                al_sym("ptr"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_has_sha_ni"))
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("!="),
                sexp(al_sym("load-acq"), al_sym("i64"), al_sym("pp"), int64_t{0}),
                int64_t{0}
              ),
              sexp(al_sym("ret"), sexp(al_sym("load-acq"), al_sym("i64"), al_sym("sp"), int64_t{0}))
            ),
            al_list(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("envp"),
                  al_sym("i64"),
                  sexp(
                    al_sym("load"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_cli_envp")),
                    int64_t{0}
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), al_sym("envp"), int64_t{0}),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(
                      al_sym("cur"),
                      al_sym("i64"),
                      sexp(al_sym("load-acq"), al_sym("i64"), al_sym("sp"), int64_t{0})
                    )
                  ),
                  sexp(al_sym("store-rel"), al_sym("i64"), al_sym("pp"), int64_t{0}, int64_t{1}),
                  sexp(al_sym("ret"), al_sym("cur"))
                )
              ),
              al_list(
                al_sym("let*"),
                xa_append_fast(sha_off_binds, sexp(sexp(al_sym("v"), al_sym("i64"), int64_t{0}))),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("=="), al_sym("off1"), int64_t{0}),
                    sexp(al_sym("=="), al_sym("off2"), int64_t{0})
                  ),
                  sexp(
                    al_sym("let"),
                    sexp(
                      sexp(
                        al_sym("hw"),
                        al_sym("i64"),
                        sexp(al_sym("call-ext-raw"), "getauxval", int64_t{0}, int64_t{16})
                      )
                    ),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("hw"), int64_t{64}), int64_t{0}),
                      sexp(
                        al_sym("set!"),
                        al_sym("v"),
                        sexp(
                          al_sym("if"),
                          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("hw"), int64_t{32}), int64_t{0}),
                          int64_t{1},
                          int64_t{2}
                        )
                      )
                    )
                  )
                ),
                sexp(al_sym("store-rel"), al_sym("i64"), al_sym("sp"), int64_t{0}, al_sym("v")),
                sexp(al_sym("store-rel"), al_sym("i64"), al_sym("pp"), int64_t{0}, int64_t{1}),
                sexp(al_sym("ret"), al_sym("v"))
              )
            )
          )
        ),
        sexp(
          al_sym("portable"),
          sexp(
            al_sym("ret"),
            sexp(
              al_sym("load-acq"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_has_sha_ni")),
              int64_t{0}
            )
          )
        )
      )
    )
  );
}

/// Apple arm64 AEAD HW leaf stubs: mandatory ARMv8.0-Crypto AES/PMULL/NEON leaves use `a64-aead-hw` replacement.
[[nodiscard]] AlVal xa_air_rt_w1d_aead_apple_stubs() {
  return xa_air_rt_w1d_aead_stubs_for(al_sym("apple"));
}

/// Build `rt_zc_aead_check_seal` (`open-p = nil`) or `rt_zc_aead_check_open` (`open-p = t`), reading `args[0..95]` once.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_zc_aead_check_one(auto open_p) {
  const auto binds = xa_append_fast(
    sexp(
      sexp(
        al_sym("kp"),
        al_sym("i64"),
        sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{0})
      ),
      sexp(
        al_sym("klen"),
        al_sym("i64"),
        sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{8})
      ),
      sexp(
        al_sym("np"),
        al_sym("i64"),
        sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{16})
      ),
      sexp(
        al_sym("nlen"),
        al_sym("i64"),
        sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{24})
      ),
      sexp(
        al_sym("ap"),
        al_sym("i64"),
        sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{32})
      ),
      sexp(
        al_sym("alen"),
        al_sym("i64"),
        sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{40})
      ),
      sexp(
        al_sym("sp"),
        al_sym("i64"),
        sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{48})
      ),
      sexp(
        al_sym("slen"),
        al_sym("i64"),
        sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{56})
      )
    ),
    [&]() -> AlVal {
      if (al_truthy(open_p)) {
        return sexp(
          sexp(
            al_sym("tp"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{64})
          ),
          sexp(
            al_sym("tlen"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{72})
          ),
          sexp(
            al_sym("dp"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{80})
          ),
          sexp(
            al_sym("dcap"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{88})
          )
        );
      } else {
        return sexp(
          sexp(
            al_sym("dp"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{64})
          ),
          sexp(
            al_sym("dcap"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{72})
          ),
          sexp(
            al_sym("tp"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{80})
          ),
          sexp(
            al_sym("tlen"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{88})
          )
        );
      }
    }()
  );
  const auto ovls = xa_append_fast(
    sexp(
      sexp(
        al_sym("!="),
        sexp(
          al_sym("call"),
          "rt_zc_overlaps",
          al_sym("dp"),
          al_sym("slen"),
          al_sym("kp"),
          al_sym("klen")
        ),
        int64_t{0}
      ),
      sexp(
        al_sym("!="),
        sexp(
          al_sym("call"),
          "rt_zc_overlaps",
          al_sym("dp"),
          al_sym("slen"),
          al_sym("np"),
          int64_t{12}
        ),
        int64_t{0}
      ),
      sexp(
        al_sym("!="),
        sexp(
          al_sym("call"),
          "rt_zc_overlaps",
          al_sym("dp"),
          al_sym("slen"),
          al_sym("ap"),
          al_sym("alen")
        ),
        int64_t{0}
      ),
      sexp(
        al_sym("!="),
        sexp(
          al_sym("call"),
          "rt_zc_overlaps",
          al_sym("dp"),
          al_sym("slen"),
          al_sym("tp"),
          int64_t{16}
        ),
        int64_t{0}
      )
    ),
    [&]() -> AlVal {
      if (al_truthy(open_p)) {
        return nullptr;
      } else {
        return sexp(
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_overlaps",
              al_sym("tp"),
              int64_t{16},
              al_sym("sp"),
              al_sym("slen")
            ),
            int64_t{0}
          ),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_overlaps",
              al_sym("tp"),
              int64_t{16},
              al_sym("kp"),
              al_sym("klen")
            ),
            int64_t{0}
          ),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_overlaps",
              al_sym("tp"),
              int64_t{16},
              al_sym("np"),
              int64_t{12}
            ),
            int64_t{0}
          ),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_overlaps",
              al_sym("tp"),
              int64_t{16},
              al_sym("ap"),
              al_sym("alen")
            ),
            int64_t{0}
          )
        );
      }
    }()
  );
  return al_list(
    al_sym("routine"),
    (al_truthy(open_p) ? "rt_zc_aead_check_open" : "rt_zc_aead_check_seal"),
    sexp(
      sexp(al_sym("args"), al_sym("ptr")),
      sexp(al_sym("req_klen"), al_sym("i64")),
      sexp(al_sym("ctx"), al_sym("ptr"))
    ),
    al_sym("->"),
    sexp(al_sym("i64")),
    sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
    sexp(
      al_sym("if"),
      sexp(al_sym("=="), sexp(al_sym("ptr->i64"), al_sym("args")), int64_t{0}),
      sexp(al_sym("ret"), int64_t{-1})
    ),
    al_list(
      al_sym("let*"),
      binds,
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("!="), al_sym("klen"), al_sym("req_klen")),
          sexp(al_sym("!="), al_sym("nlen"), int64_t{12}),
          sexp(al_sym("!="), al_sym("tlen"), int64_t{16})
        ),
        sexp(al_sym("ret"), int64_t{-1})
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_span_bad",
              al_sym("kp"),
              al_sym("klen"),
              int64_t{32},
              int64_t{1}
            ),
            int64_t{0}
          ),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_span_bad",
              al_sym("np"),
              al_sym("nlen"),
              int64_t{12},
              int64_t{1}
            ),
            int64_t{0}
          ),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_span_bad",
              al_sym("ap"),
              al_sym("alen"),
              int64_t{1073741824},
              int64_t{0}
            ),
            int64_t{0}
          ),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_span_bad",
              al_sym("sp"),
              al_sym("slen"),
              int64_t{1073741824},
              int64_t{0}
            ),
            int64_t{0}
          ),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_span_bad",
              al_sym("dp"),
              al_sym("dcap"),
              int64_t{1073741824},
              int64_t{0}
            ),
            int64_t{0}
          ),
          sexp(al_sym("<"), al_sym("dcap"), al_sym("slen")),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_span_bad",
              al_sym("tp"),
              al_sym("tlen"),
              int64_t{16},
              int64_t{1}
            ),
            int64_t{0}
          )
        ),
        sexp(al_sym("ret"), int64_t{-1})
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("!="),
          sexp(
            al_sym("call"),
            "rt_zc_partial_overlaps",
            al_sym("dp"),
            al_sym("slen"),
            al_sym("sp"),
            al_sym("slen")
          ),
          int64_t{0}
        ),
        sexp(al_sym("ret"), int64_t{-1})
      ),
      al_list(al_sym("if"), al_cons(al_sym("or"), ovls), sexp(al_sym("ret"), int64_t{-1})),
      sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{0}, al_sym("kp")),
      sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{8}, al_sym("np")),
      sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{16}, al_sym("ap")),
      sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{24}, al_sym("alen")),
      sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{32}, al_sym("sp")),
      sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{40}, al_sym("slen")),
      sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{48}, al_sym("dp")),
      sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{56}, al_sym("tp")),
      sexp(al_sym("ret"), int64_t{0})
    )
  );
}

/// Validation, TBI-normalized overlap, and DSE-immune zeroing helpers for borrowed-buffer zero-copy crypto kernels.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_zc_helpers() {
  return xa_append_fast(sexp(
    sexp(
      al_sym("routine"),
      "rt_zc_span_bad",
      sexp(
        sexp(al_sym("p"), al_sym("i64")),
        sexp(al_sym("n"), al_sym("i64")),
        sexp(al_sym("max_n"), al_sym("i64")),
        sexp(al_sym("req_nonnull"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("<"), al_sym("n"), int64_t{0}),
          sexp(al_sym(">"), al_sym("n"), al_sym("max_n"))
        ),
        sexp(al_sym("ret"), int64_t{1})
      ),
      sexp(
        al_sym("impl"),
        sexp(
          al_sym("aarch64"),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("pn"),
                al_sym("i64"),
                sexp(al_sym("and"), al_sym("p"), int64_t{72057594037927935LL})
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("and"),
                sexp(al_sym("=="), al_sym("pn"), int64_t{0}),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("!="), al_sym("req_nonnull"), int64_t{0}),
                  sexp(al_sym(">"), al_sym("n"), int64_t{0})
                )
              ),
              sexp(al_sym("ret"), int64_t{1})
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("and"),
                sexp(al_sym(">"), al_sym("n"), int64_t{0}),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("u<"), sexp(al_sym("+"), al_sym("pn"), al_sym("n")), al_sym("pn")),
                  sexp(
                    al_sym("u>"),
                    sexp(al_sym("+"), al_sym("pn"), al_sym("n")),
                    int64_t{72057594037927935LL}
                  )
                )
              ),
              sexp(al_sym("ret"), int64_t{1})
            )
          )
        ),
        sexp(
          al_sym("portable"),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym("=="), al_sym("p"), int64_t{0}),
              sexp(
                al_sym("or"),
                sexp(al_sym("!="), al_sym("req_nonnull"), int64_t{0}),
                sexp(al_sym(">"), al_sym("n"), int64_t{0})
              )
            ),
            sexp(al_sym("ret"), int64_t{1})
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym(">"), al_sym("n"), int64_t{0}),
              sexp(al_sym("u<"), sexp(al_sym("+"), al_sym("p"), al_sym("n")), al_sym("p"))
            ),
            sexp(al_sym("ret"), int64_t{1})
          )
        )
      ),
      sexp(al_sym("ret"), int64_t{0})
    ),
    sexp(
      al_sym("routine"),
      "rt_zc_overlaps",
      sexp(
        sexp(al_sym("a"), al_sym("i64")),
        sexp(al_sym("alen"), al_sym("i64")),
        sexp(al_sym("b"), al_sym("i64")),
        sexp(al_sym("blen"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
      sexp(
        al_sym("impl"),
        sexp(
          al_sym("aarch64"),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("an"),
                al_sym("i64"),
                sexp(al_sym("and"), al_sym("a"), int64_t{72057594037927935LL})
              ),
              sexp(
                al_sym("bn"),
                al_sym("i64"),
                sexp(al_sym("and"), al_sym("b"), int64_t{72057594037927935LL})
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("and"),
                sexp(al_sym(">"), al_sym("alen"), int64_t{0}),
                sexp(al_sym(">"), al_sym("blen"), int64_t{0}),
                sexp(al_sym("u<"), al_sym("an"), sexp(al_sym("+"), al_sym("bn"), al_sym("blen"))),
                sexp(al_sym("u<"), al_sym("bn"), sexp(al_sym("+"), al_sym("an"), al_sym("alen")))
              ),
              sexp(al_sym("ret"), int64_t{1})
            )
          )
        ),
        sexp(
          al_sym("portable"),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym(">"), al_sym("alen"), int64_t{0}),
              sexp(al_sym(">"), al_sym("blen"), int64_t{0}),
              sexp(al_sym("u<"), al_sym("a"), sexp(al_sym("+"), al_sym("b"), al_sym("blen"))),
              sexp(al_sym("u<"), al_sym("b"), sexp(al_sym("+"), al_sym("a"), al_sym("alen")))
            ),
            sexp(al_sym("ret"), int64_t{1})
          )
        )
      ),
      sexp(al_sym("ret"), int64_t{0})
    ),
    sexp(
      al_sym("routine"),
      "rt_zc_partial_overlaps",
      sexp(
        sexp(al_sym("a"), al_sym("i64")),
        sexp(al_sym("alen"), al_sym("i64")),
        sexp(al_sym("b"), al_sym("i64")),
        sexp(al_sym("blen"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
      sexp(
        al_sym("impl"),
        sexp(
          al_sym("aarch64"),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("an"),
                al_sym("i64"),
                sexp(al_sym("and"), al_sym("a"), int64_t{72057594037927935LL})
              ),
              sexp(
                al_sym("bn"),
                al_sym("i64"),
                sexp(al_sym("and"), al_sym("b"), int64_t{72057594037927935LL})
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("and"),
                sexp(al_sym("!="), al_sym("an"), al_sym("bn")),
                sexp(al_sym(">"), al_sym("alen"), int64_t{0}),
                sexp(al_sym(">"), al_sym("blen"), int64_t{0}),
                sexp(al_sym("u<"), al_sym("an"), sexp(al_sym("+"), al_sym("bn"), al_sym("blen"))),
                sexp(al_sym("u<"), al_sym("bn"), sexp(al_sym("+"), al_sym("an"), al_sym("alen")))
              ),
              sexp(al_sym("ret"), int64_t{1})
            )
          )
        ),
        sexp(
          al_sym("portable"),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym("!="), al_sym("a"), al_sym("b")),
              sexp(al_sym(">"), al_sym("alen"), int64_t{0}),
              sexp(al_sym(">"), al_sym("blen"), int64_t{0}),
              sexp(al_sym("u<"), al_sym("a"), sexp(al_sym("+"), al_sym("b"), al_sym("blen"))),
              sexp(al_sym("u<"), al_sym("b"), sexp(al_sym("+"), al_sym("a"), al_sym("alen")))
            ),
            sexp(al_sym("ret"), int64_t{1})
          )
        )
      ),
      sexp(al_sym("ret"), int64_t{0})
    ),
    sexp(
      al_sym("routine"),
      "rt_zc_zero_bytes",
      sexp(sexp(al_sym("p"), al_sym("i64")), sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc"), al_sym("noinline")),
      sexp(al_sym("if"), sexp(al_sym("<="), al_sym("n"), int64_t{0}), sexp(al_sym("ret"))),
      sexp(
        al_sym("impl"),
        sexp(
          al_sym("aarch64"),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("=="),
              sexp(al_sym("and"), al_sym("p"), int64_t{72057594037927935LL}),
              int64_t{0}
            ),
            sexp(al_sym("ret"))
          )
        ),
        sexp(
          al_sym("portable"),
          sexp(al_sym("if"), sexp(al_sym("=="), al_sym("p"), int64_t{0}), sexp(al_sym("ret")))
        )
      ),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("i"), al_sym("i64"), int64_t{0})),
        sexp(
          al_sym("while"),
          sexp(
            al_sym("and"),
            sexp(al_sym("<"), al_sym("i"), al_sym("n")),
            sexp(
              al_sym("!="),
              sexp(al_sym("and"), sexp(al_sym("+"), al_sym("p"), al_sym("i")), int64_t{7}),
              int64_t{0}
            )
          ),
          sexp(
            al_sym("store-rel"),
            al_sym("i8"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("p"), al_sym("i"))),
            int64_t{0},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{0})
          ),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<="), sexp(al_sym("+"), al_sym("i"), int64_t{8}), al_sym("n")),
          sexp(
            al_sym("store-rel"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("p"), al_sym("i"))),
            int64_t{0},
            int64_t{0}
          ),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{8}))
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("i"), al_sym("n")),
          sexp(
            al_sym("store-rel"),
            al_sym("i8"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("p"), al_sym("i"))),
            int64_t{0},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{0})
          ),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
        )
      ),
      sexp(al_sym("fence"))
    )
  ), al_list(xa_air_rt_w1d_zc_aead_check_one(nullptr), xa_air_rt_w1d_zc_aead_check_one(true)));
}

/// Borrowed-buffer zero-copy AES-128/256-GCM, ChaCha20-Poly1305, SHA-256, and HMAC-SHA256 kernels (zero GC/TC/alloc).
// local
[[nodiscard]] AlVal xa_air_rt_w1d_zc_kernels() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_zc_aes_gcm_seal_k",
      sexp(
        sexp(al_sym("args"), al_sym("ptr")),
        sexp(al_sym("klen"), al_sym("i64")),
        sexp(al_sym("nr"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("ctx"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{112}))),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_aead_check_seal",
              al_sym("args"),
              al_sym("klen"),
              al_sym("ctx")
            ),
            int64_t{0}
          ),
          sexp(al_sym("ret"), int64_t{-1})
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("slen"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{40})
            )
          ),
          sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{64}, int64_t{0}),
          sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{80}, int64_t{12}),
          sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{88}, int64_t{0}),
          sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{96}, int64_t{0}),
          sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{104}, int64_t{0}),
          sexp(
            al_sym("ret"),
            sexp(
              al_sym("select"),
              sexp(
                al_sym("=="),
                sexp(al_sym("call"), "rt_w1d_aes_gcm_dispatch", al_sym("ctx"), al_sym("nr")),
                int64_t{1}
              ),
              al_sym("slen"),
              int64_t{-1}
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_zc_aes_gcm_open_k",
      sexp(
        sexp(al_sym("args"), al_sym("ptr")),
        sexp(al_sym("klen"), al_sym("i64")),
        sexp(al_sym("nr"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("ctx"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{112}))),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_aead_check_open",
              al_sym("args"),
              al_sym("klen"),
              al_sym("ctx")
            ),
            int64_t{0}
          ),
          sexp(al_sym("ret"), int64_t{-1})
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("slen"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{40})
            ),
            sexp(
              al_sym("dp"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{48})
            ),
            sexp(al_sym("fl"), al_sym("i64"), sexp(al_sym("call"), "rt_w1d_aead_hw_flags"))
          ),
          sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{64}, int64_t{1}),
          sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{72}, al_sym("fl")),
          sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{80}, int64_t{12}),
          sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{88}, int64_t{0}),
          sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{96}, int64_t{0}),
          sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{104}, int64_t{0}),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("fl"), int64_t{2}), int64_t{0}),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("ok"),
                  al_sym("i64"),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("nr"), int64_t{14}),
                    sexp(al_sym("call"), "rt_aead_aes256_gcm_hw", sexp(al_sym("ptr->i64"), al_sym("ctx"))),
                    sexp(al_sym("call"), "rt_aead_aes128_gcm_hw", sexp(al_sym("ptr->i64"), al_sym("ctx")))
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("ok"), int64_t{1}),
                sexp(al_sym("ret"), al_sym("slen"))
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym(">"), al_sym("slen"), int64_t{0}),
                sexp(al_sym("call-void"), "rt_zc_zero_bytes", al_sym("dp"), al_sym("slen"))
              ),
              sexp(al_sym("ret"), int64_t{-2})
            ),
            sexp(
              al_sym("ret"),
              sexp(
                al_sym("select"),
                sexp(
                  al_sym("=="),
                  sexp(al_sym("call"), "rt_w1d_aes_gcm_sw", al_sym("ctx"), al_sym("nr")),
                  int64_t{1}
                ),
                al_sym("slen"),
                int64_t{-2}
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_zc_aes128_gcm_seal_ctx",
      sexp(sexp(al_sym("args"), al_sym("ptr"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
      sexp(
        al_sym("tailcall"),
        "rt_zc_aes_gcm_seal_k",
        al_sym("args"),
        int64_t{16},
        int64_t{10}
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_zc_aes128_gcm_open_ctx",
      sexp(sexp(al_sym("args"), al_sym("ptr"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
      sexp(
        al_sym("tailcall"),
        "rt_zc_aes_gcm_open_k",
        al_sym("args"),
        int64_t{16},
        int64_t{10}
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_zc_aes256_gcm_seal_ctx",
      sexp(sexp(al_sym("args"), al_sym("ptr"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
      sexp(
        al_sym("tailcall"),
        "rt_zc_aes_gcm_seal_k",
        al_sym("args"),
        int64_t{32},
        int64_t{14}
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_zc_aes256_gcm_open_ctx",
      sexp(sexp(al_sym("args"), al_sym("ptr"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
      sexp(
        al_sym("tailcall"),
        "rt_zc_aes_gcm_open_k",
        al_sym("args"),
        int64_t{32},
        int64_t{14}
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_zc_cc_aead_hw",
      sexp(sexp(al_sym("ctx"), al_sym("ptr")), sexp(al_sym("isdec"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
      sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{64}, al_sym("isdec")),
      sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{72}, int64_t{0}),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("fl"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{80})
          ),
          sexp(
            al_sym("ilen"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{40})
          ),
          sexp(al_sym("rc"), al_sym("i64"), int64_t{-1})
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("fl"), int64_t{16}), int64_t{0}),
            sexp(al_sym(">"), al_sym("ilen"), int64_t{512})
          ),
          sexp(
            al_sym("set!"),
            al_sym("rc"),
            sexp(al_sym("call"), "rt_aead_chacha20_avx512", sexp(al_sym("ptr->i64"), al_sym("ctx")))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("<"), al_sym("rc"), int64_t{0}),
          sexp(
            al_sym("set!"),
            al_sym("rc"),
            sexp(al_sym("call"), "rt_aead_chacha20_avx2", sexp(al_sym("ptr->i64"), al_sym("ctx")))
          )
        ),
        sexp(al_sym("ret"), al_sym("rc"))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_zc_cc_seal_sw_inner",
      sexp(sexp(al_sym("ctx"), al_sym("ptr")), sexp(al_sym("slen"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc"), al_sym("noinline")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("otk"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{64})),
          sexp(
            al_sym("kp"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{0})
          ),
          sexp(
            al_sym("np"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{8})
          ),
          sexp(
            al_sym("dp"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{48})
          )
        ),
        sexp(
          al_sym("call-void"),
          "rt_w1d_chacha20_block_sw",
          al_sym("kp"),
          al_sym("np"),
          int64_t{0},
          al_sym("otk")
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym(">"), al_sym("slen"), int64_t{0}),
          sexp(
            al_sym("call-void"),
            "rt_w1d_chacha20_xor_sw",
            al_sym("kp"),
            al_sym("np"),
            int64_t{1},
            sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{32}),
            al_sym("slen"),
            al_sym("dp")
          )
        ),
        sexp(
          al_sym("call-void"),
          "rt_w1d_poly1305_aead",
          al_sym("otk"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{16}),
          sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{24}),
          al_sym("dp"),
          al_sym("slen"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{56})
        ),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("otk"), int64_t{64}),
        sexp(al_sym("ret"), al_sym("slen"))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_zc_cc_open_sw_inner",
      sexp(
        sexp(al_sym("ctx"), al_sym("ptr")),
        sexp(al_sym("slen"), al_sym("i64")),
        sexp(al_sym("dp"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc"), al_sym("noinline")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("otk"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{64})),
          sexp(al_sym("ctag"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16})),
          sexp(
            al_sym("kp"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{0})
          ),
          sexp(
            al_sym("np"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{8})
          ),
          sexp(
            al_sym("sp"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{32})
          )
        ),
        sexp(
          al_sym("call-void"),
          "rt_w1d_chacha20_block_sw",
          al_sym("kp"),
          al_sym("np"),
          int64_t{0},
          al_sym("otk")
        ),
        sexp(
          al_sym("call-void"),
          "rt_w1d_poly1305_aead",
          al_sym("otk"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{16}),
          sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{24}),
          al_sym("sp"),
          al_sym("slen"),
          sexp(al_sym("ptr->i64"), al_sym("ctag"))
        ),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("otk"), int64_t{64}),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("ok"),
              al_sym("i64"),
              sexp(
                al_sym("call"),
                "rt_w1d_aead_tag_eq",
                sexp(al_sym("ptr->i64"), al_sym("ctag")),
                sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{56})
              )
            ),
            sexp(al_sym("mask"), al_sym("i64"), sexp(al_sym("-"), int64_t{0}, al_sym("ok")))
          ),
          sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("ctag"), int64_t{16}),
          sexp(
            al_sym("if"),
            sexp(al_sym(">"), al_sym("slen"), int64_t{0}),
            sexp(
              al_sym("call-void"),
              "rt_w1d_chacha20_xor_open_sw",
              al_sym("kp"),
              al_sym("np"),
              al_sym("sp"),
              al_sym("slen"),
              al_sym("dp"),
              al_sym("mask")
            )
          ),
          sexp(
            al_sym("ret"),
            sexp(
              al_sym("select"),
              sexp(al_sym("=="), al_sym("ok"), int64_t{1}),
              al_sym("slen"),
              int64_t{-2}
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_zc_chacha20_poly1305_seal_ctx",
      sexp(sexp(al_sym("args"), al_sym("ptr"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("ctx"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{88}))),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_aead_check_seal",
              al_sym("args"),
              int64_t{32},
              al_sym("ctx")
            ),
            int64_t{0}
          ),
          sexp(al_sym("ret"), int64_t{-1})
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("slen"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{40})
            ),
            sexp(al_sym("fl"), al_sym("i64"), sexp(al_sym("call"), "rt_w1d_aead_hw_flags"))
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("fl"), int64_t{68}), int64_t{0}),
            sexp(
              al_sym("progn"),
              sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{80}, al_sym("fl")),
              sexp(
                al_sym("ret"),
                sexp(
                  al_sym("select"),
                  sexp(
                    al_sym("=="),
                    sexp(al_sym("call"), "rt_zc_cc_aead_hw", al_sym("ctx"), int64_t{0}),
                    int64_t{1}
                  ),
                  al_sym("slen"),
                  int64_t{-1}
                )
              )
            )
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("rc"),
                al_sym("i64"),
                sexp(al_sym("call"), "rt_zc_cc_seal_sw_inner", al_sym("ctx"), al_sym("slen"))
              )
            ),
            sexp(al_sym("call-void"), "rt_w1d_aes_scrub_stack"),
            sexp(al_sym("ret"), al_sym("rc"))
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_zc_chacha20_poly1305_open_ctx",
      sexp(sexp(al_sym("args"), al_sym("ptr"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("ctx"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{88}))),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_aead_check_open",
              al_sym("args"),
              int64_t{32},
              al_sym("ctx")
            ),
            int64_t{0}
          ),
          sexp(al_sym("ret"), int64_t{-1})
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("slen"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{40})
            ),
            sexp(
              al_sym("dp"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{48})
            ),
            sexp(al_sym("fl"), al_sym("i64"), sexp(al_sym("call"), "rt_w1d_aead_hw_flags"))
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("fl"), int64_t{68}), int64_t{0}),
            sexp(
              al_sym("progn"),
              sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{80}, al_sym("fl")),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("=="),
                  sexp(al_sym("call"), "rt_zc_cc_aead_hw", al_sym("ctx"), int64_t{1}),
                  int64_t{1}
                ),
                sexp(al_sym("ret"), al_sym("slen"))
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym(">"), al_sym("slen"), int64_t{0}),
                sexp(al_sym("call-void"), "rt_zc_zero_bytes", al_sym("dp"), al_sym("slen"))
              ),
              sexp(al_sym("ret"), int64_t{-2})
            )
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("rc"),
                al_sym("i64"),
                sexp(
                  al_sym("call"),
                  "rt_zc_cc_open_sw_inner",
                  al_sym("ctx"),
                  al_sym("slen"),
                  al_sym("dp")
                )
              )
            ),
            sexp(al_sym("call-void"), "rt_w1d_aes_scrub_stack"),
            sexp(al_sym("ret"), al_sym("rc"))
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_zc_sha256_raw",
      sexp(
        sexp(al_sym("mp"), al_sym("i64")),
        sexp(al_sym("mlen"), al_sym("i64")),
        sexp(al_sym("op"), al_sym("i64")),
        sexp(al_sym("ocap"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_span_bad",
              al_sym("mp"),
              al_sym("mlen"),
              int64_t{1073741824},
              int64_t{0}
            ),
            int64_t{0}
          ),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_span_bad",
              al_sym("op"),
              al_sym("ocap"),
              int64_t{1073741824},
              int64_t{1}
            ),
            int64_t{0}
          ),
          sexp(al_sym("<"), al_sym("ocap"), int64_t{32}),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_partial_overlaps",
              al_sym("op"),
              int64_t{32},
              al_sym("mp"),
              al_sym("mlen")
            ),
            int64_t{0}
          )
        ),
        sexp(al_sym("ret"), int64_t{-1})
      ),
      sexp(al_sym("call-void"), "rt_sha256_raw", al_sym("mp"), al_sym("mlen"), al_sym("op")),
      sexp(al_sym("ret"), int64_t{32})
    ),
    sexp(
      al_sym("routine"),
      "rt_zc_hmac_sha256_raw",
      sexp(
        sexp(al_sym("kp"), al_sym("i64")),
        sexp(al_sym("klen"), al_sym("i64")),
        sexp(al_sym("mp"), al_sym("i64")),
        sexp(al_sym("mlen"), al_sym("i64")),
        sexp(al_sym("op"), al_sym("i64")),
        sexp(al_sym("ocap"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_span_bad",
              al_sym("kp"),
              al_sym("klen"),
              int64_t{1073741824},
              int64_t{0}
            ),
            int64_t{0}
          ),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_span_bad",
              al_sym("mp"),
              al_sym("mlen"),
              int64_t{1073741824},
              int64_t{0}
            ),
            int64_t{0}
          ),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_span_bad",
              al_sym("op"),
              al_sym("ocap"),
              int64_t{1073741824},
              int64_t{1}
            ),
            int64_t{0}
          ),
          sexp(al_sym("<"), al_sym("ocap"), int64_t{32}),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_partial_overlaps",
              al_sym("op"),
              int64_t{32},
              al_sym("mp"),
              al_sym("mlen")
            ),
            int64_t{0}
          ),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_overlaps",
              al_sym("op"),
              int64_t{32},
              al_sym("kp"),
              al_sym("klen")
            ),
            int64_t{0}
          )
        ),
        sexp(al_sym("ret"), int64_t{-1})
      ),
      sexp(
        al_sym("call-void"),
        "rt_hmac_sha256_raw",
        al_sym("kp"),
        al_sym("klen"),
        al_sym("mp"),
        al_sym("mlen"),
        al_sym("op")
      ),
      sexp(al_sym("ret"), int64_t{32})
    )
  );
}

/// Build `rt_b_bytes_chacha20_block` (`xor-p = nil`) or `rt_b_bytes_chacha20_xor` (`xor-p = t`) onto header `hdr`.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_zc_cc_b_one(auto hdr, auto xor_p) {
  const auto body = [&]() -> AlVal {
    if (al_truthy(xor_p)) {
      return sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("ctr"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wc"), int64_t{3})),
          sexp(
            al_sym("dlen"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wd"), int64_t{2})),
              int64_t{8}
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("<"), al_sym("ctr"), int64_t{0}),
            sexp(al_sym(">"), al_sym("ctr"), int64_t{4294967295LL})
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_cc_bad_ctr")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym(">"), al_sym("dlen"), int64_t{0}),
            sexp(
              al_sym(">"),
              sexp(
                al_sym("+"),
                al_sym("ctr"),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("shr"), sexp(al_sym("-"), al_sym("dlen"), int64_t{1}), int64_t{6}),
                  int64_t{1}
                )
              ),
              int64_t{4294967296LL}
            )
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_cc_ctr_ovf")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
          sexp(
            al_sym("call-void"),
            "rt_w1d_sb_charge",
            sexp(al_sym("+"), int64_t{1}, sexp(al_sym("shr"), al_sym("dlen"), int64_t{4}))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("dlen"), int64_t{0}),
          sexp(al_sym("ret"), sexp(al_sym("call"), "rt_str_alloc", int64_t{0}))
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("out"),
              al_sym("val"),
              sexp(al_sym("call"), "rt_str_alloc_any", al_sym("dlen"))
            ),
            sexp(
              al_sym("kp"),
              al_sym("i64"),
              sexp(
                al_sym("+"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("key")), int64_t{2}),
                int64_t{16}
              )
            ),
            sexp(
              al_sym("np"),
              al_sym("i64"),
              sexp(
                al_sym("+"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("nonce")), int64_t{2}),
                int64_t{16}
              )
            ),
            sexp(
              al_sym("dp"),
              al_sym("i64"),
              sexp(
                al_sym("+"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("data")), int64_t{2}),
                int64_t{16}
              )
            ),
            sexp(
              al_sym("op"),
              al_sym("i64"),
              sexp(
                al_sym("+"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{2}),
                int64_t{16}
              )
            ),
            sexp(al_sym("fl"), al_sym("i64"), sexp(al_sym("call"), "rt_w1d_aead_hw_flags"))
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("fl"), int64_t{102}), int64_t{0}),
            sexp(
              al_sym("let"),
              sexp(sexp(al_sym("ctx"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{56}))),
              sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{0}, al_sym("kp")),
              sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{8}, al_sym("np")),
              sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{16}, al_sym("ctr")),
              sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{24}, al_sym("dp")),
              sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{32}, al_sym("dlen")),
              sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{40}, al_sym("op")),
              sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{48}, al_sym("fl")),
              sexp(al_sym("call"), "rt_aead_chacha20_xor_hw", sexp(al_sym("ptr->i64"), al_sym("ctx")))
            ),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("call-void"),
                "rt_w1d_chacha20_xor_sw",
                al_sym("kp"),
                al_sym("np"),
                al_sym("ctr"),
                al_sym("dp"),
                al_sym("dlen"),
                al_sym("op")
              ),
              sexp(al_sym("call-void"), "rt_w1d_aes_scrub_stack")
            )
          ),
          sexp(al_sym("ret"), al_sym("out"))
        )
      );
    } else {
      return sexp(
        al_sym("let"),
        sexp(sexp(al_sym("ctr"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wc"), int64_t{3}))),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("<"), al_sym("ctr"), int64_t{0}),
            sexp(al_sym(">"), al_sym("ctr"), int64_t{4294967295LL})
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_cc_bad_ctr")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
          sexp(al_sym("call-void"), "rt_w1d_sb_charge", int64_t{4})
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("out"), al_sym("val"), sexp(al_sym("call"), "rt_str_alloc", int64_t{64})),
            sexp(
              al_sym("kp"),
              al_sym("i64"),
              sexp(
                al_sym("+"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("key")), int64_t{2}),
                int64_t{16}
              )
            ),
            sexp(
              al_sym("np"),
              al_sym("i64"),
              sexp(
                al_sym("+"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("nonce")), int64_t{2}),
                int64_t{16}
              )
            ),
            sexp(
              al_sym("op"),
              al_sym("i64"),
              sexp(
                al_sym("+"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{2}),
                int64_t{16}
              )
            ),
            sexp(al_sym("fl"), al_sym("i64"), sexp(al_sym("call"), "rt_w1d_aead_hw_flags"))
          ),
          sexp(
            al_sym("call-void"),
            "rt_w1d_chacha20_block_hw",
            al_sym("kp"),
            al_sym("np"),
            al_sym("ctr"),
            al_sym("op"),
            al_sym("fl")
          ),
          sexp(al_sym("ret"), al_sym("out"))
        )
      );
    }
  }();
  return xa_append_fast(
    hdr,
    al_list(
      [&]() -> AlVal {
        if (al_truthy(xor_p)) {
          return sexp(
            sexp(al_sym("key"), al_sym("val")),
            sexp(al_sym("ctrv"), al_sym("val")),
            sexp(al_sym("nonce"), al_sym("val")),
            sexp(al_sym("data"), al_sym("val"))
          );
        } else {
          return sexp(
            sexp(al_sym("key"), al_sym("val")),
            sexp(al_sym("ctrv"), al_sym("val")),
            sexp(al_sym("nonce"), al_sym("val"))
          );
        }
      }(),
      al_sym("->"),
      sexp(al_sym("val")),
      al_list(
        al_sym("let"),
        [&]() -> AlVal {
          if (al_truthy(xor_p)) {
            return sexp(
              sexp(al_sym("wk"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("key"))),
              sexp(al_sym("wc"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("ctrv"))),
              sexp(al_sym("wn"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("nonce"))),
              sexp(al_sym("wd"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("data")))
            );
          } else {
            return sexp(
              sexp(al_sym("wk"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("key"))),
              sexp(al_sym("wc"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("ctrv"))),
              sexp(al_sym("wn"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("nonce")))
            );
          }
        }(),
        [&]() -> AlVal {
          if (al_truthy(xor_p)) {
            return sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wk"), int64_t{7}), int64_t{2}),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wn"), int64_t{7}), int64_t{2}),
                  sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wd"), int64_t{7}), int64_t{2})
                )
              ),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_err_not_str"),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            );
          } else {
            return sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wk"), int64_t{7}), int64_t{2}),
                sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wn"), int64_t{7}), int64_t{2})
              ),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_err_not_str"),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            );
          }
        }(),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), sexp(al_sym("and"), al_sym("wc"), int64_t{7}), int64_t{6}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_cc_bad_ctr")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wc"), int64_t{7}), int64_t{0}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_err_not_num"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wk"), int64_t{2})),
              int64_t{8}
            ),
            int64_t{32}
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_cc_bad_key")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wn"), int64_t{2})),
              int64_t{8}
            ),
            int64_t{12}
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_cc_bad_nonce")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        body
      )
    )
  );
}

/// Standalone SIMD ChaCha20 1-block dispatcher and pure `bytes-chacha20-{block,xor}` builtins.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_zc_cc_builtins() {
  return al_list(
    sexp(
      al_sym("routine"),
      "rt_w1d_chacha20_block_hw",
      sexp(
        sexp(al_sym("kp"), al_sym("i64")),
        sexp(al_sym("np"), al_sym("i64")),
        sexp(al_sym("ctr"), al_sym("i64")),
        sexp(al_sym("outp"), al_sym("i64")),
        sexp(al_sym("fl"), al_sym("i64"))
      ),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("fl"), int64_t{102}), int64_t{0}),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("ctx"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{40}))),
          sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{0}, al_sym("kp")),
          sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{8}, al_sym("np")),
          sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{16}, al_sym("ctr")),
          sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{24}, al_sym("outp")),
          sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{32}, al_sym("fl")),
          sexp(
            al_sym("call"),
            "rt_aead_chacha20_block_hw",
            sexp(al_sym("ptr->i64"), al_sym("ctx"))
          ),
          sexp(al_sym("ret"))
        )
      ),
      sexp(
        al_sym("call-void"),
        "rt_w1d_chacha20_block_sw",
        al_sym("kp"),
        al_sym("np"),
        al_sym("ctr"),
        sexp(al_sym("i64->ptr"), al_sym("outp"))
      ),
      sexp(al_sym("call-void"), "rt_w1d_aes_scrub_stack")
    ),
    xa_air_rt_w1d_zc_cc_b_one(sexp(al_sym("routine"), "rt_b_bytes_chacha20_block"), nullptr),
    xa_air_rt_w1d_zc_cc_b_one(sexp(al_sym("routine"), "rt_b_bytes_chacha20_xor"), true)
  );
}

/// Zero-copy TC-free ChaCha20 block, QUIC HP mask, and multi-block XOR kernels (TBI/56-bit wrap & overlap safe).
// local
[[nodiscard]] AlVal xa_air_rt_w1d_zc_cc_stream_kernels() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_zc_chacha20_block_raw",
      sexp(sexp(al_sym("args"), al_sym("ptr"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), sexp(al_sym("ptr->i64"), al_sym("args")), int64_t{0}),
        sexp(al_sym("ret"), int64_t{-1})
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("kp"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{0})
          ),
          sexp(
            al_sym("klen"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{8})
          ),
          sexp(
            al_sym("ctr"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{16})
          ),
          sexp(
            al_sym("np"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{24})
          ),
          sexp(
            al_sym("nlen"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{32})
          ),
          sexp(
            al_sym("op"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{40})
          ),
          sexp(
            al_sym("ocap"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{48})
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), al_sym("klen"), int64_t{32}),
            sexp(al_sym("!="), al_sym("nlen"), int64_t{12}),
            sexp(al_sym("<"), al_sym("ctr"), int64_t{0}),
            sexp(al_sym(">"), al_sym("ctr"), int64_t{4294967295LL}),
            sexp(al_sym("<"), al_sym("ocap"), int64_t{64}),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("call"),
                "rt_zc_span_bad",
                al_sym("kp"),
                int64_t{32},
                int64_t{32},
                int64_t{1}
              ),
              int64_t{0}
            ),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("call"),
                "rt_zc_span_bad",
                al_sym("np"),
                int64_t{12},
                int64_t{12},
                int64_t{1}
              ),
              int64_t{0}
            ),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("call"),
                "rt_zc_span_bad",
                al_sym("op"),
                al_sym("ocap"),
                int64_t{1073741824},
                int64_t{1}
              ),
              int64_t{0}
            ),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("call"),
                "rt_zc_overlaps",
                al_sym("op"),
                int64_t{64},
                al_sym("kp"),
                int64_t{32}
              ),
              int64_t{0}
            ),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("call"),
                "rt_zc_overlaps",
                al_sym("op"),
                int64_t{64},
                al_sym("np"),
                int64_t{12}
              ),
              int64_t{0}
            )
          ),
          sexp(al_sym("ret"), int64_t{-1})
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("fl"), al_sym("i64"), sexp(al_sym("call"), "rt_w1d_aead_hw_flags"))),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("fl"), int64_t{102}), int64_t{0}),
            sexp(
              al_sym("let"),
              sexp(sexp(al_sym("ctx"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{40}))),
              sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{0}, al_sym("kp")),
              sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{8}, al_sym("np")),
              sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{16}, al_sym("ctr")),
              sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{24}, al_sym("op")),
              sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{32}, al_sym("fl")),
              sexp(
                al_sym("call"),
                "rt_aead_chacha20_block_hw",
                sexp(al_sym("ptr->i64"), al_sym("ctx"))
              )
            ),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("call-void"),
                "rt_w1d_chacha20_block_sw",
                al_sym("kp"),
                al_sym("np"),
                al_sym("ctr"),
                sexp(al_sym("i64->ptr"), al_sym("op"))
              ),
              sexp(al_sym("call-void"), "rt_w1d_aes_scrub_stack")
            )
          ),
          sexp(al_sym("ret"), int64_t{64})
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_zc_chacha20_hp_mask_raw",
      sexp(
        sexp(al_sym("kp"), al_sym("i64")),
        sexp(al_sym("klen"), al_sym("i64")),
        sexp(al_sym("sp"), al_sym("i64")),
        sexp(al_sym("slen"), al_sym("i64")),
        sexp(al_sym("mp"), al_sym("i64")),
        sexp(al_sym("mcap"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("!="), al_sym("klen"), int64_t{32}),
          sexp(al_sym("!="), al_sym("slen"), int64_t{16}),
          sexp(al_sym("<"), al_sym("mcap"), int64_t{5}),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_span_bad",
              al_sym("kp"),
              int64_t{32},
              int64_t{32},
              int64_t{1}
            ),
            int64_t{0}
          ),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_span_bad",
              al_sym("sp"),
              int64_t{16},
              int64_t{16},
              int64_t{1}
            ),
            int64_t{0}
          ),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_span_bad",
              al_sym("mp"),
              al_sym("mcap"),
              int64_t{1073741824},
              int64_t{1}
            ),
            int64_t{0}
          ),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_overlaps",
              al_sym("mp"),
              int64_t{5},
              al_sym("kp"),
              int64_t{32}
            ),
            int64_t{0}
          ),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_zc_overlaps",
              al_sym("mp"),
              int64_t{5},
              al_sym("sp"),
              int64_t{16}
            ),
            int64_t{0}
          )
        ),
        sexp(al_sym("ret"), int64_t{-1})
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("ctr"),
            al_sym("i64"),
            sexp(
              al_sym("zext"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i32"), sexp(al_sym("i64->ptr"), al_sym("sp")), int64_t{0})
            )
          ),
          sexp(al_sym("blk"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{64})),
          sexp(al_sym("fl"), al_sym("i64"), sexp(al_sym("call"), "rt_w1d_aead_hw_flags"))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("fl"), int64_t{102}), int64_t{0}),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("ctx"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{40}))),
            sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{0}, al_sym("kp")),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              al_sym("ctx"),
              int64_t{8},
              sexp(al_sym("+"), al_sym("sp"), int64_t{4})
            ),
            sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{16}, al_sym("ctr")),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              al_sym("ctx"),
              int64_t{24},
              sexp(al_sym("ptr->i64"), al_sym("blk"))
            ),
            sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{32}, al_sym("fl")),
            sexp(
              al_sym("call"),
              "rt_aead_chacha20_block_hw",
              sexp(al_sym("ptr->i64"), al_sym("ctx"))
            )
          ),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("call-void"),
              "rt_w1d_chacha20_block_sw",
              al_sym("kp"),
              sexp(al_sym("+"), al_sym("sp"), int64_t{4}),
              al_sym("ctr"),
              al_sym("blk")
            ),
            sexp(al_sym("call-void"), "rt_w1d_aes_scrub_stack")
          )
        ),
        sexp(
          al_sym("store"),
          al_sym("i32"),
          sexp(al_sym("i64->ptr"), al_sym("mp")),
          int64_t{0},
          sexp(al_sym("load"), al_sym("i32"), al_sym("blk"), int64_t{0})
        ),
        sexp(
          al_sym("store"),
          al_sym("i8"),
          sexp(al_sym("i64->ptr"), al_sym("mp")),
          int64_t{4},
          sexp(al_sym("load"), al_sym("i8"), al_sym("blk"), int64_t{4})
        ),
        sexp(al_sym("store-rel"), al_sym("i64"), al_sym("blk"), int64_t{0}, int64_t{0}),
        sexp(al_sym("store-rel"), al_sym("i64"), al_sym("blk"), int64_t{8}, int64_t{0}),
        sexp(al_sym("store-rel"), al_sym("i64"), al_sym("blk"), int64_t{16}, int64_t{0}),
        sexp(al_sym("store-rel"), al_sym("i64"), al_sym("blk"), int64_t{24}, int64_t{0}),
        sexp(al_sym("store-rel"), al_sym("i64"), al_sym("blk"), int64_t{32}, int64_t{0}),
        sexp(al_sym("store-rel"), al_sym("i64"), al_sym("blk"), int64_t{40}, int64_t{0}),
        sexp(al_sym("store-rel"), al_sym("i64"), al_sym("blk"), int64_t{48}, int64_t{0}),
        sexp(al_sym("store-rel"), al_sym("i64"), al_sym("blk"), int64_t{56}, int64_t{0}),
        sexp(al_sym("fence")),
        sexp(al_sym("ret"), int64_t{5})
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_zc_chacha20_xor_raw",
      sexp(sexp(al_sym("args"), al_sym("ptr"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), sexp(al_sym("ptr->i64"), al_sym("args")), int64_t{0}),
        sexp(al_sym("ret"), int64_t{-1})
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("kp"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{0})
          ),
          sexp(
            al_sym("klen"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{8})
          ),
          sexp(
            al_sym("ctr"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{16})
          ),
          sexp(
            al_sym("np"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{24})
          ),
          sexp(
            al_sym("nlen"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{32})
          ),
          sexp(
            al_sym("sp"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{40})
          ),
          sexp(
            al_sym("slen"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{48})
          ),
          sexp(
            al_sym("dp"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{56})
          ),
          sexp(
            al_sym("dcap"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("args"), int64_t{64})
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), al_sym("klen"), int64_t{32}),
            sexp(al_sym("!="), al_sym("nlen"), int64_t{12}),
            sexp(al_sym("<"), al_sym("ctr"), int64_t{0}),
            sexp(al_sym(">"), al_sym("ctr"), int64_t{4294967295LL}),
            sexp(al_sym("<"), al_sym("dcap"), al_sym("slen")),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("call"),
                "rt_zc_span_bad",
                al_sym("kp"),
                int64_t{32},
                int64_t{32},
                int64_t{1}
              ),
              int64_t{0}
            ),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("call"),
                "rt_zc_span_bad",
                al_sym("np"),
                int64_t{12},
                int64_t{12},
                int64_t{1}
              ),
              int64_t{0}
            ),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("call"),
                "rt_zc_span_bad",
                al_sym("sp"),
                al_sym("slen"),
                int64_t{1073741824},
                int64_t{0}
              ),
              int64_t{0}
            ),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("call"),
                "rt_zc_span_bad",
                al_sym("dp"),
                al_sym("dcap"),
                int64_t{1073741824},
                int64_t{0}
              ),
              int64_t{0}
            )
          ),
          sexp(al_sym("ret"), int64_t{-1})
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("slen"), int64_t{0}),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym(">"),
            sexp(
              al_sym("+"),
              al_sym("ctr"),
              sexp(
                al_sym("+"),
                sexp(al_sym("shr"), sexp(al_sym("-"), al_sym("slen"), int64_t{1}), int64_t{6}),
                int64_t{1}
              )
            ),
            int64_t{4294967296LL}
          ),
          sexp(al_sym("ret"), int64_t{-1})
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("call"),
                "rt_zc_partial_overlaps",
                al_sym("dp"),
                al_sym("slen"),
                al_sym("sp"),
                al_sym("slen")
              ),
              int64_t{0}
            ),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("call"),
                "rt_zc_overlaps",
                al_sym("dp"),
                al_sym("slen"),
                al_sym("kp"),
                int64_t{32}
              ),
              int64_t{0}
            ),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("call"),
                "rt_zc_overlaps",
                al_sym("dp"),
                al_sym("slen"),
                al_sym("np"),
                int64_t{12}
              ),
              int64_t{0}
            )
          ),
          sexp(al_sym("ret"), int64_t{-1})
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("fl"), al_sym("i64"), sexp(al_sym("call"), "rt_w1d_aead_hw_flags"))),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("fl"), int64_t{102}), int64_t{0}),
            sexp(
              al_sym("let"),
              sexp(sexp(al_sym("ctx"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{56}))),
              sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{0}, al_sym("kp")),
              sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{8}, al_sym("np")),
              sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{16}, al_sym("ctr")),
              sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{24}, al_sym("sp")),
              sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{32}, al_sym("slen")),
              sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{40}, al_sym("dp")),
              sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{48}, al_sym("fl")),
              sexp(al_sym("call"), "rt_aead_chacha20_xor_hw", sexp(al_sym("ptr->i64"), al_sym("ctx")))
            ),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("call-void"),
                "rt_w1d_chacha20_xor_sw",
                al_sym("kp"),
                al_sym("np"),
                al_sym("ctr"),
                al_sym("sp"),
                al_sym("slen"),
                al_sym("dp")
              ),
              sexp(al_sym("call-void"), "rt_w1d_aes_scrub_stack")
            )
          ),
          sexp(al_sym("ret"), al_sym("slen"))
        )
      )
    )
  );
}

/// Build one boxed `!ffi` 12-arg AEAD fallback wrapper by attaching body for `(ctx-nm, open-p)` onto header `hdr`.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_zc_ffi_aead_one(auto hdr, auto ctx_nm, auto open_p) {
  const auto ps = [&]() -> AlVal {
    if (al_truthy(open_p)) {
      return sexp(
        sexp(al_sym("kp"), al_sym("val")),
        sexp(al_sym("kl"), al_sym("val")),
        sexp(al_sym("np"), al_sym("val")),
        sexp(al_sym("nl"), al_sym("val")),
        sexp(al_sym("ap"), al_sym("val")),
        sexp(al_sym("al"), al_sym("val")),
        sexp(al_sym("sp"), al_sym("val")),
        sexp(al_sym("sl"), al_sym("val")),
        sexp(al_sym("tp"), al_sym("val")),
        sexp(al_sym("tl"), al_sym("val")),
        sexp(al_sym("dp"), al_sym("val")),
        sexp(al_sym("dc"), al_sym("val"))
      );
    } else {
      return sexp(
        sexp(al_sym("kp"), al_sym("val")),
        sexp(al_sym("kl"), al_sym("val")),
        sexp(al_sym("np"), al_sym("val")),
        sexp(al_sym("nl"), al_sym("val")),
        sexp(al_sym("ap"), al_sym("val")),
        sexp(al_sym("al"), al_sym("val")),
        sexp(al_sym("sp"), al_sym("val")),
        sexp(al_sym("sl"), al_sym("val")),
        sexp(al_sym("dp"), al_sym("val")),
        sexp(al_sym("dc"), al_sym("val")),
        sexp(al_sym("tp"), al_sym("val")),
        sexp(al_sym("tl"), al_sym("val"))
      );
    }
  }();
  const auto p64 = [&]() -> AlVal {
    if (al_truthy(open_p)) {
      return sexp(
        al_sym("=="),
        sexp(
          al_sym("call"),
          "rt_ffi_zc_pack2",
          al_sym("args"),
          int64_t{64},
          al_sym("tp"),
          al_sym("tl")
        ),
        int64_t{0}
      );
    } else {
      return sexp(
        al_sym("=="),
        sexp(
          al_sym("call"),
          "rt_ffi_zc_pack2",
          al_sym("args"),
          int64_t{64},
          al_sym("dp"),
          al_sym("dc")
        ),
        int64_t{0}
      );
    }
  }();
  const auto p80 = [&]() -> AlVal {
    if (al_truthy(open_p)) {
      return sexp(
        al_sym("=="),
        sexp(
          al_sym("call"),
          "rt_ffi_zc_pack2",
          al_sym("args"),
          int64_t{80},
          al_sym("dp"),
          al_sym("dc")
        ),
        int64_t{0}
      );
    } else {
      return sexp(
        al_sym("=="),
        sexp(
          al_sym("call"),
          "rt_ffi_zc_pack2",
          al_sym("args"),
          int64_t{80},
          al_sym("tp"),
          al_sym("tl")
        ),
        int64_t{0}
      );
    }
  }();
  return xa_append_fast(
    hdr,
    al_list(
      ps,
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
        sexp(al_sym("tailcall"), "rt_ffi_sb_cap_val")
      ),
      al_list(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("args"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{96}))
          )
        ),
        al_list(
          al_sym("if"),
          al_list(
            al_sym("or"),
            sexp(
              al_sym("=="),
              sexp(
                al_sym("call"),
                "rt_ffi_zc_pack2",
                al_sym("args"),
                int64_t{0},
                al_sym("kp"),
                al_sym("kl")
              ),
              int64_t{0}
            ),
            sexp(
              al_sym("=="),
              sexp(
                al_sym("call"),
                "rt_ffi_zc_pack2",
                al_sym("args"),
                int64_t{16},
                al_sym("np"),
                al_sym("nl")
              ),
              int64_t{0}
            ),
            sexp(
              al_sym("=="),
              sexp(
                al_sym("call"),
                "rt_ffi_zc_pack2",
                al_sym("args"),
                int64_t{32},
                al_sym("ap"),
                al_sym("al")
              ),
              int64_t{0}
            ),
            sexp(
              al_sym("=="),
              sexp(
                al_sym("call"),
                "rt_ffi_zc_pack2",
                al_sym("args"),
                int64_t{48},
                al_sym("sp"),
                al_sym("sl")
              ),
              int64_t{0}
            ),
            p64,
            p80
          ),
          sexp(
            al_sym("ret"),
            sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-1}, int64_t{3}))
          )
        ),
        al_list(
          al_sym("let"),
          al_list(
            al_list(
              al_sym("rc"),
              al_sym("i64"),
              al_list(al_sym("call"), ctx_nm, sexp(al_sym("i64->ptr"), al_sym("args")))
            )
          ),
          sexp(
            al_sym("ret"),
            sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("rc"), int64_t{3}))
          )
        )
      )
    )
  );
}

/// Boxed `!ffi` fallback helpers and all 11 zero-copy wrappers (Tier-1 sandbox enforcement + Wasm32 [4096, top] bounds).
// local
[[nodiscard]] AlVal xa_air_rt_w1d_zc_ffi_wrappers() {
  return xa_append_fast(sexp(
    sexp(
      al_sym("routine"),
      "rt_ffi_zc_wasm_span_ok",
      sexp(sexp(al_sym("p"), al_sym("i64")), sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("impl"),
        sexp(
          al_sym("wasm32"),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<"), al_sym("n"), int64_t{0}),
              sexp(al_sym(">"), al_sym("n"), int64_t{1073741824})
            ),
            sexp(al_sym("ret"), int64_t{0})
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("top"),
                al_sym("i64"),
                sexp(al_sym("shl"), sexp(al_sym("call"), "rt_wasm_memory_size"), int64_t{16})
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("n"), int64_t{0}),
              sexp(
                al_sym("ret"),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("=="), al_sym("p"), int64_t{0}),
                    sexp(
                      al_sym("and"),
                      sexp(al_sym("u>="), al_sym("p"), int64_t{4096}),
                      sexp(al_sym("u<="), al_sym("p"), al_sym("top"))
                    )
                  ),
                  int64_t{1},
                  int64_t{0}
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("u<"), al_sym("p"), int64_t{4096}),
                sexp(al_sym("u>"), al_sym("p"), al_sym("top")),
                sexp(al_sym("u>"), al_sym("n"), sexp(al_sym("-"), al_sym("top"), al_sym("p")))
              ),
              sexp(al_sym("ret"), int64_t{0})
            ),
            sexp(al_sym("ret"), int64_t{1})
          )
        ),
        sexp(al_sym("portable"), sexp(al_sym("ret"), int64_t{1}))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_ffi_zc_pack2",
      sexp(
        sexp(al_sym("args"), al_sym("i64")),
        sexp(al_sym("off"), al_sym("i64")),
        sexp(al_sym("pv"), al_sym("val")),
        sexp(al_sym("nv"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("p"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_ffi_val_to_u64", al_sym("pv"))
          ),
          sexp(
            al_sym("n"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_ffi_val_to_i64", al_sym("nv"))
          )
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("args")),
          al_sym("off"),
          al_sym("p")
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("args")),
          sexp(al_sym("+"), al_sym("off"), int64_t{8}),
          al_sym("n")
        ),
        sexp(al_sym("tailcall"), "rt_ffi_zc_wasm_span_ok", al_sym("p"), al_sym("n"))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_ffi_zc_sha256",
      sexp(
        sexp(al_sym("mp"), al_sym("val")),
        sexp(al_sym("ml"), al_sym("val")),
        sexp(al_sym("op"), al_sym("val")),
        sexp(al_sym("oc"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
        sexp(al_sym("tailcall"), "rt_ffi_sb_cap_val")
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("m"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_ffi_val_to_u64", al_sym("mp"))
          ),
          sexp(
            al_sym("mn"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_ffi_val_to_i64", al_sym("ml"))
          ),
          sexp(
            al_sym("o"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_ffi_val_to_u64", al_sym("op"))
          ),
          sexp(
            al_sym("on"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_ffi_val_to_i64", al_sym("oc"))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(
              al_sym("=="),
              sexp(al_sym("call"), "rt_ffi_zc_wasm_span_ok", al_sym("m"), al_sym("mn")),
              int64_t{0}
            ),
            sexp(
              al_sym("=="),
              sexp(al_sym("call"), "rt_ffi_zc_wasm_span_ok", al_sym("o"), al_sym("on")),
              int64_t{0}
            )
          ),
          sexp(
            al_sym("ret"),
            sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-1}, int64_t{3}))
          )
        ),
        sexp(
          al_sym("ret"),
          sexp(
            al_sym("fix-word"),
            sexp(
              al_sym("shl"),
              sexp(
                al_sym("call"),
                "rt_zc_sha256_raw",
                al_sym("m"),
                al_sym("mn"),
                al_sym("o"),
                al_sym("on")
              ),
              int64_t{3}
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_ffi_zc_hmac_sha256",
      sexp(
        sexp(al_sym("kp"), al_sym("val")),
        sexp(al_sym("kl"), al_sym("val")),
        sexp(al_sym("mp"), al_sym("val")),
        sexp(al_sym("ml"), al_sym("val")),
        sexp(al_sym("op"), al_sym("val")),
        sexp(al_sym("oc"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
        sexp(al_sym("tailcall"), "rt_ffi_sb_cap_val")
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("k"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_ffi_val_to_u64", al_sym("kp"))
          ),
          sexp(
            al_sym("kn"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_ffi_val_to_i64", al_sym("kl"))
          ),
          sexp(
            al_sym("m"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_ffi_val_to_u64", al_sym("mp"))
          ),
          sexp(
            al_sym("mn"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_ffi_val_to_i64", al_sym("ml"))
          ),
          sexp(
            al_sym("o"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_ffi_val_to_u64", al_sym("op"))
          ),
          sexp(
            al_sym("on"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_ffi_val_to_i64", al_sym("oc"))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(
              al_sym("=="),
              sexp(al_sym("call"), "rt_ffi_zc_wasm_span_ok", al_sym("k"), al_sym("kn")),
              int64_t{0}
            ),
            sexp(
              al_sym("=="),
              sexp(al_sym("call"), "rt_ffi_zc_wasm_span_ok", al_sym("m"), al_sym("mn")),
              int64_t{0}
            ),
            sexp(
              al_sym("=="),
              sexp(al_sym("call"), "rt_ffi_zc_wasm_span_ok", al_sym("o"), al_sym("on")),
              int64_t{0}
            )
          ),
          sexp(
            al_sym("ret"),
            sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-1}, int64_t{3}))
          )
        ),
        sexp(
          al_sym("ret"),
          sexp(
            al_sym("fix-word"),
            sexp(
              al_sym("shl"),
              sexp(
                al_sym("call"),
                "rt_zc_hmac_sha256_raw",
                al_sym("k"),
                al_sym("kn"),
                al_sym("m"),
                al_sym("mn"),
                al_sym("o"),
                al_sym("on")
              ),
              int64_t{3}
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_ffi_zc_chacha20_hp_mask",
      sexp(
        sexp(al_sym("kp"), al_sym("val")),
        sexp(al_sym("kl"), al_sym("val")),
        sexp(al_sym("sp"), al_sym("val")),
        sexp(al_sym("sl"), al_sym("val")),
        sexp(al_sym("mp"), al_sym("val")),
        sexp(al_sym("mc"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
        sexp(al_sym("tailcall"), "rt_ffi_sb_cap_val")
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("k"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_ffi_val_to_u64", al_sym("kp"))
          ),
          sexp(
            al_sym("kn"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_ffi_val_to_i64", al_sym("kl"))
          ),
          sexp(
            al_sym("s"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_ffi_val_to_u64", al_sym("sp"))
          ),
          sexp(
            al_sym("sn"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_ffi_val_to_i64", al_sym("sl"))
          ),
          sexp(
            al_sym("m"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_ffi_val_to_u64", al_sym("mp"))
          ),
          sexp(
            al_sym("mn"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_ffi_val_to_i64", al_sym("mc"))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(
              al_sym("=="),
              sexp(al_sym("call"), "rt_ffi_zc_wasm_span_ok", al_sym("k"), al_sym("kn")),
              int64_t{0}
            ),
            sexp(
              al_sym("=="),
              sexp(al_sym("call"), "rt_ffi_zc_wasm_span_ok", al_sym("s"), al_sym("sn")),
              int64_t{0}
            ),
            sexp(
              al_sym("=="),
              sexp(al_sym("call"), "rt_ffi_zc_wasm_span_ok", al_sym("m"), al_sym("mn")),
              int64_t{0}
            )
          ),
          sexp(
            al_sym("ret"),
            sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-1}, int64_t{3}))
          )
        ),
        sexp(
          al_sym("ret"),
          sexp(
            al_sym("fix-word"),
            sexp(
              al_sym("shl"),
              sexp(
                al_sym("call"),
                "rt_zc_chacha20_hp_mask_raw",
                al_sym("k"),
                al_sym("kn"),
                al_sym("s"),
                al_sym("sn"),
                al_sym("m"),
                al_sym("mn")
              ),
              int64_t{3}
            )
          )
        )
      )
    )
  ), al_list(
    sexp(
      al_sym("routine"),
      "rt_ffi_zc_chacha20_block",
      sexp(
        sexp(al_sym("kp"), al_sym("val")),
        sexp(al_sym("kl"), al_sym("val")),
        sexp(al_sym("ctrv"), al_sym("val")),
        sexp(al_sym("np"), al_sym("val")),
        sexp(al_sym("nl"), al_sym("val")),
        sexp(al_sym("op"), al_sym("val")),
        sexp(al_sym("oc"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
        sexp(al_sym("tailcall"), "rt_ffi_sb_cap_val")
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("args"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{56}))
          ),
          sexp(
            al_sym("ctr"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_ffi_val_to_i64", al_sym("ctrv"))
          )
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("args")),
          int64_t{16},
          al_sym("ctr")
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(
              al_sym("=="),
              sexp(
                al_sym("call"),
                "rt_ffi_zc_pack2",
                al_sym("args"),
                int64_t{0},
                al_sym("kp"),
                al_sym("kl")
              ),
              int64_t{0}
            ),
            sexp(
              al_sym("=="),
              sexp(
                al_sym("call"),
                "rt_ffi_zc_pack2",
                al_sym("args"),
                int64_t{24},
                al_sym("np"),
                al_sym("nl")
              ),
              int64_t{0}
            ),
            sexp(
              al_sym("=="),
              sexp(
                al_sym("call"),
                "rt_ffi_zc_pack2",
                al_sym("args"),
                int64_t{40},
                al_sym("op"),
                al_sym("oc")
              ),
              int64_t{0}
            )
          ),
          sexp(
            al_sym("ret"),
            sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-1}, int64_t{3}))
          )
        ),
        sexp(
          al_sym("ret"),
          sexp(
            al_sym("fix-word"),
            sexp(
              al_sym("shl"),
              sexp(
                al_sym("call"),
                "rt_zc_chacha20_block_raw",
                sexp(al_sym("i64->ptr"), al_sym("args"))
              ),
              int64_t{3}
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_ffi_zc_chacha20_xor",
      sexp(
        sexp(al_sym("kp"), al_sym("val")),
        sexp(al_sym("kl"), al_sym("val")),
        sexp(al_sym("ctrv"), al_sym("val")),
        sexp(al_sym("np"), al_sym("val")),
        sexp(al_sym("nl"), al_sym("val")),
        sexp(al_sym("sp"), al_sym("val")),
        sexp(al_sym("sl"), al_sym("val")),
        sexp(al_sym("dp"), al_sym("val")),
        sexp(al_sym("dc"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
        sexp(al_sym("tailcall"), "rt_ffi_sb_cap_val")
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("args"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{72}))
          ),
          sexp(
            al_sym("ctr"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_ffi_val_to_i64", al_sym("ctrv"))
          )
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("args")),
          int64_t{16},
          al_sym("ctr")
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(
              al_sym("=="),
              sexp(
                al_sym("call"),
                "rt_ffi_zc_pack2",
                al_sym("args"),
                int64_t{0},
                al_sym("kp"),
                al_sym("kl")
              ),
              int64_t{0}
            ),
            sexp(
              al_sym("=="),
              sexp(
                al_sym("call"),
                "rt_ffi_zc_pack2",
                al_sym("args"),
                int64_t{24},
                al_sym("np"),
                al_sym("nl")
              ),
              int64_t{0}
            ),
            sexp(
              al_sym("=="),
              sexp(
                al_sym("call"),
                "rt_ffi_zc_pack2",
                al_sym("args"),
                int64_t{40},
                al_sym("sp"),
                al_sym("sl")
              ),
              int64_t{0}
            ),
            sexp(
              al_sym("=="),
              sexp(
                al_sym("call"),
                "rt_ffi_zc_pack2",
                al_sym("args"),
                int64_t{56},
                al_sym("dp"),
                al_sym("dc")
              ),
              int64_t{0}
            )
          ),
          sexp(
            al_sym("ret"),
            sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-1}, int64_t{3}))
          )
        ),
        sexp(
          al_sym("ret"),
          sexp(
            al_sym("fix-word"),
            sexp(
              al_sym("shl"),
              sexp(al_sym("call"), "rt_zc_chacha20_xor_raw", sexp(al_sym("i64->ptr"), al_sym("args"))),
              int64_t{3}
            )
          )
        )
      )
    ),
    xa_air_rt_w1d_zc_ffi_aead_one(
      sexp(al_sym("routine"), "rt_ffi_zc_aes128_gcm_seal"),
      "rt_zc_aes128_gcm_seal_ctx",
      nullptr
    ),
    xa_air_rt_w1d_zc_ffi_aead_one(
      sexp(al_sym("routine"), "rt_ffi_zc_aes128_gcm_open"),
      "rt_zc_aes128_gcm_open_ctx",
      true
    ),
    xa_air_rt_w1d_zc_ffi_aead_one(
      sexp(al_sym("routine"), "rt_ffi_zc_aes256_gcm_seal"),
      "rt_zc_aes256_gcm_seal_ctx",
      nullptr
    ),
    xa_air_rt_w1d_zc_ffi_aead_one(
      sexp(al_sym("routine"), "rt_ffi_zc_aes256_gcm_open"),
      "rt_zc_aes256_gcm_open_ctx",
      true
    ),
    xa_air_rt_w1d_zc_ffi_aead_one(
      sexp(al_sym("routine"), "rt_ffi_zc_chacha20_poly1305_seal"),
      "rt_zc_chacha20_poly1305_seal_ctx",
      nullptr
    ),
    xa_air_rt_w1d_zc_ffi_aead_one(
      sexp(al_sym("routine"), "rt_ffi_zc_chacha20_poly1305_open"),
      "rt_zc_chacha20_poly1305_open_ctx",
      true
    )
  ));
}

/// Exported Wave 1 Data zero-copy borrowed-buffer crypto and lazy HW probe routines.
[[nodiscard]] AlVal xa_air_rt_w1d_zc_crypto_routines() {
  return xa_air_rt_w1d_concat(
    al_list(
      xa_air_rt_w1d_zc_hw_probes(),
      xa_air_rt_w1d_zc_helpers(),
      xa_air_rt_w1d_zc_kernels(),
      xa_air_rt_w1d_zc_cc_builtins(),
      xa_air_rt_w1d_zc_cc_stream_kernels(),
      xa_air_rt_w1d_zc_ffi_wrappers()
    )
  );
}

/// Runtime symbols rooted and exported by the zero-copy crypto verification `.o` / MIR dump CLIs.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_zc_test_roots() {
  return sexp(
    "rt_zc_aes128_gcm_seal_ctx",
    "rt_zc_aes128_gcm_open_ctx",
    "rt_zc_aes256_gcm_seal_ctx",
    "rt_zc_aes256_gcm_open_ctx",
    "rt_zc_chacha20_poly1305_seal_ctx",
    "rt_zc_chacha20_poly1305_open_ctx",
    "rt_zc_sha256_raw",
    "rt_zc_hmac_sha256_raw",
    "rt_zc_chacha20_block_raw",
    "rt_zc_chacha20_hp_mask_raw",
    "rt_zc_chacha20_xor_raw",
    "rt_zc_zero_bytes",
    "rt_w1d_aead_hw_flags",
    "rt_w1d_sha256_hw_flag",
    "rt_w1d_aead_tag_eq"
  );
}

/// Filter out HW leaf stub functions from `fns` so CT dumps keep HW leaves external for audited leaf summaries.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_zc_filter_stubs(auto fns, auto acc) {
  if (al_is_null(fns)) {
    return al_reverse(acc);
  } else {
    const auto afn = al_head(fns);
    const auto nm = al_str(xa_air_fn_name(afn));
    const auto stub = al_or(
      xa_air_v_has_attr_p(xa_air_fn_attrs(afn), "a64-aead-hw"),
      [&]() -> AlVal {
        return (!(al_is_null(al_member(nm, sexp(
          "rt_aead_hw_probe",
          "rt_aead_aes128_gcm_hw",
          "rt_aead_aes256_gcm_hw",
          "rt_aead_chacha20_avx2",
          "rt_aead_chacha20_avx512",
          "rt_aead_chacha20_block_hw",
          "rt_aead_chacha20_xor_hw",
          "rt_sha256_blocks_shani"
        )))));
      }
    );
    return xa_air_rt_w1d_zc_filter_stubs(
      al_tail(fns),
      al_if(al_truthy(stub), [&]() { return acc; }, [&]() { return al_cons(afn, acc); })
    );
  }
}

/// Parse CLI args, shake `rt_zc_*` call tree (optionally filtering HW stubs), optimize, and preintern data.
// local
// effects: (!io !fs-rw)
[[nodiscard]] AlVal xa_air_rt_w1d_zc_prep(auto drop_stubs_p) {
  const auto args = xa_obj_cli_after_dd(al_sys_argv());
  const auto tname = al_head(args);
  const auto o2_p = al_equal(al_head(al_tail(args)), "-O2");
  const auto out_path = al_nth(int64_t{2}, args);
  const auto td = xa_tgt_lookup(tname);
  [[maybe_unused]] const auto _tchk = [&]() -> AlVal {
    if (al_is_null(td)) {
      throw std::runtime_error(al_str(al_cat("zc-cli: unknown target ", tname)));
    } else {
      return true;
    }
  }();
  const auto forms = xa_air_rt_full_merged_forms_for(td);
  const auto maps = xa_air_rt_raw_build_maps_and_lbls(
    forms,
    AlMap{},
    AlMap{},
    xa_air_rt_default_sigs(),
    nullptr,
    AlMap{}
  );
  const auto lmap = xa_air_rt_add_tramp_lbls(al_nth(int64_t{4}, maps));
  const auto vis = xa_air_rt_raw_worklist_indexed(
    xa_air_rt_w1d_zc_test_roots(),
    AlMap{},
    al_nth(int64_t{1}, maps),
    al_nth(int64_t{0}, maps),
    td,
    xa_air_rt_bclo_table(),
    nullptr
  );
  const auto dr = xa_air_rt_split_mod_items(
    xa_air_rt_raw_filter_forms(forms, vis, nullptr),
    nullptr,
    nullptr
  );
  const auto fns0 = xa_air_l_fix_effects_opts(
    xa_air_rt_lower_routines(al_tail(dr), td, al_nth(int64_t{2}, maps)),
    true
  );
  const auto fns1 = al_if(al_truthy(drop_stubs_p), [&]() { return xa_air_rt_w1d_zc_filter_stubs(fns0, nullptr); }, [&]() { return fns0; });
  const auto lmod0 = xa_air_mk_mod(
    "xa_rt_zc_test",
    xa_air_rt_raw_live_data(al_head(dr), vis, nullptr),
    fns1,
    al_list("privileged")
  );
  const auto lmodr = al_if(al_truthy(o2_p), [&]() { return xa_air_opt_l_mod(lmod0); }, [&]() { return xa_air_ok(lmod0); });
  const auto lmod = [&]() -> AlVal {
    if (al_truthy(xa_air_err_p(lmodr))) {
      throw std::runtime_error(al_str(al_cat("zc-cli opt: ", al_str(al_tail(lmodr)))));
    } else {
      return al_tail(lmodr);
    }
  }();
  const auto cmod0 = al_if(al_truthy(o2_p), [&]() { return xa_cmod_set_o2(xa_cmod_new(), al_list(true, nullptr, nullptr, nullptr)); }, [&]() { return xa_cmod_new(); });
  return al_list(
    td,
    o2_p,
    out_path,
    lmod,
    lmap,
    xa_air_preintern_data_loop(xa_air_mod_data(lmod), cmod0)
  );
}

/// Compiler CLI entry (`--call xa-air-rt-w1d-zc-emit-test-obj-cli -- <target> <-O1|-O2> <out.o>`) for runtime tests.
// effects: (!io !fs-rw)
[[nodiscard]] AlVal xa_air_rt_w1d_zc_emit_test_obj_cli() {
  const auto pr = xa_air_rt_w1d_zc_prep(nullptr);
  const auto td = al_nth(int64_t{0}, pr);
  const auto o2_p = al_nth(int64_t{1}, pr);
  const auto out_path = al_nth(int64_t{2}, pr);
  const auto lmod = al_nth(int64_t{3}, pr);
  const auto lmap = al_nth(int64_t{4}, pr);
  const auto cmod1 = al_nth(int64_t{5}, pr);
  if (al_truthy(xa_tgt_x64_p(td))) {
    const auto cr = xa_be_x64_compile_mod_full_opts(lmod, lmap, cmod1, (!al_truthy(o2_p)), true, true, true);
    [[maybe_unused]] const auto _chk = [&]() -> AlVal {
      if (al_truthy(xa_air_err_p(cr))) {
        throw std::runtime_error(al_str(al_cat("zc-emit-x64: ", al_str(al_tail(cr)))));
      } else {
        return true;
      }
    }();
    const auto hw = xa_append_fast(
      xa_rt_aead_x64_ir(),
      xa_append_fast(
        al_reverse(xa_air_m4b_tramp_shani_only_ir(nullptr)),
        al_reverse(xa_rt_x64_detect_sse41_onto(nullptr))
      )
    );
    const auto code = xa_norm_insts(xa_append_fast(hw, xa_obj_flatten_irs_rev(al_head(al_tail(cr)), nullptr)));
    const auto rtd = al_reverse(xa_asm(
      xa_rt_data_q(
        "rt_has_sse41",
        int64_t{0},
        xa_rt_data_q(
          "rt_has_sha_ni",
          int64_t{0},
          xa_rt_data_q("rt_cli_envp", int64_t{0}, nullptr)
        )
      ),
      align16(),
      label("m4b_shani_shuf"),
      xa_rt_act_emit_u32s_onto(sexp(int64_t{66051}, int64_t{67438087}, int64_t{134810123}, int64_t{202182159})),
      align16(),
      label("m4b_shani_k32"),
      xa_rt_act_emit_u32s_onto(xa_rt_act_sha_k_list()),
      align8()
    ));
    const auto dat = xa_norm_insts(xa_append_fast(rtd, xa_build_user_data(al_head(al_tail(al_tail(cr))))));
    const auto gdefs = al_cons("rt_x64_detect_sha_ni", al_cons("rt_has_sha_ni", xa_air_rt_w1d_zc_test_roots()));
    const auto defs = xa_obj_x64_collect_defs(dat, xa_obj_x64_collect_defs(code, AlMap{}));
    (void)(xa_obj_write_file(
      out_path,
      xa_obj_elf_emit(
        xa_emit_x64_obj_bundle(
          code,
          dat,
          int64_t{0},
          gdefs,
          xa_obj_x64_collect_exts(code, defs, AlMap{}, nullptr),
          al_list(al_cons(al_sym("target"), td))
        )
      )
    ));
  } else {
    const auto cr = xa_be_a64_compile_mod_full_opts(lmod, lmap, cmod1, (!al_truthy(o2_p)), true, true, true);
    [[maybe_unused]] const auto _chk = [&]() -> AlVal {
      if (al_truthy(xa_air_err_p(cr))) {
        throw std::runtime_error(al_str(al_cat("zc-emit-a64: ", al_str(al_tail(cr)))));
      } else {
        return true;
      }
    }();
    const auto code = xa_append_fast(
      xa_be_a64_tramp_sb_raw_ir(nullptr, true, nullptr, nullptr),
      xa_obj_flatten_irs_rev(al_head(al_tail(cr)), nullptr)
    );
    const auto udata = xa_be_a64_x86data_to_a64_loop(
      xa_build_user_data(al_head(al_tail(al_tail(cr)))),
      nullptr
    );
    const auto refs = xa_obj_a64_collect_ref_lbls(udata, xa_obj_a64_collect_ref_lbls(code, AlMap{}));
    const auto dat = xa_append_fast(
      xa_obj_a64_shake_rt_data_loop(
        xa_be_a64_rt_data_globals_base_tgt(td, nullptr),
        refs,
        nullptr,
        nullptr,
        nullptr,
        nullptr
      ),
      udata
    );
    const auto bundle = xa_be_a64_emit_obj_bundle(
      code,
      dat,
      int64_t{0},
      al_cons("rt_has_sha_ni", xa_air_rt_w1d_zc_test_roots()),
      nullptr,
      td,
      al_list(al_cons(al_sym("lib-p"), true))
    );
    (void)(xa_obj_write_file(
      out_path,
      al_if(al_truthy(xa_tgt_apple_p(td)), [&]() { return xa_obj_macho_emit(bundle); }, [&]() { return xa_obj_elf_emit(bundle); })
    ));
  }
  return int64_t{0};
}

/// Compiler CLI entry (`--call xa-air-rt-w1d-zc-dump-mir-cli -- <target> <-O1|-O2> <out.airdump>`) for `--ct-rt`.
// effects: (!io !fs-rw !try)
[[nodiscard]] AlVal xa_air_rt_w1d_zc_dump_mir_cli() {
  const auto pr = xa_air_rt_w1d_zc_prep(true);
  const auto td = al_nth(int64_t{0}, pr);
  const auto o2_p = al_nth(int64_t{1}, pr);
  const auto out_path = al_nth(int64_t{2}, pr);
  const auto lmod = al_nth(int64_t{3}, pr);
  const auto lmap = al_nth(int64_t{4}, pr);
  const auto cmod1 = al_nth(int64_t{5}, pr);
  const auto vres = xa_air_verify_mod_opts(lmod, true);
  [[maybe_unused]] const auto _vchk = [&]() -> AlVal {
    if (al_is_null(al_nth(int64_t{0}, vres))) {
      throw std::runtime_error(al_str(al_cat("zc-dump verify: ", al_str(al_nth(int64_t{1}, vres)))));
    } else {
      return true;
    }
  }();
  const auto dm = xa_be_x64_build_data_map_loop(xa_air_mod_data(lmod), AlMap{});
  const auto lfuncs = xa_air_mod_funcs(lmod);
  const auto x64_p = xa_tgt_x64_p(td);
  const auto root = al_if(al_truthy(x64_p), [&]() { return xa_be_x64_mir_dump_root(); }, [&]() { return xa_be_a64_mir_dump_root(); });
  const auto mstr = [&]() -> AlVal {
    if (al_truthy(x64_p)) {
      if (al_truthy(o2_p)) {
        return "\"rt-zc-o2\"";
      } else {
        return "\"rt-zc-o1\"";
      }
    } else if (al_truthy(o2_p)) {
      return "\"rt-zc-a64-o2\"";
    } else {
      return "\"rt-zc-a64-o1\"";
    }
  }();
  const auto smir = [&]() -> AlVal {
    if (al_truthy(x64_p)) {
      return xa_dump_air_mir_fns_loop(
        lfuncs,
        lmap,
        dm,
        cmod1,
        nullptr,
        nullptr,
        al_cons("(\n", nullptr)
      );
    } else {
      return xa_dump_air_a64_fns_loop(
        lfuncs,
        lmap,
        dm,
        cmod1,
        xa_air_ra_target_a64(),
        AlMap{},
        nullptr,
        al_cons("(\n", nullptr)
      );
    }
  }();
  (void)(xa_dump_air_a64_write(
    out_path,
    al_list(
      xa_cat5("(", root, " ", mstr, "\nnil\n"),
      xa_air_print_mod(lmod),
      "\n",
      smir,
      ")\n"
    )
  ));
  return int64_t{0};
}


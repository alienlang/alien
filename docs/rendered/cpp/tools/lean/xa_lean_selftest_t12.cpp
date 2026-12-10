// [Alien pure view (cpp) | 12 fns, 0 structs | 4 effectful]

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
inline AlVal al_write_file(const std::string&, const std::string&) { return nullptr; }

/// The Wave-T12 positive program: every construct the SPEC requires proven, including its
/// headline closed-singleton-symbol-union `case` and the untouched literal length index.
// local
[[nodiscard]] AlVal xal_st_t12_pos_src() {
  return al_cat("(type Method (or 'get 'post 'put 'delete))\n", "(def code ((m Method)) -> i64 (ensures (>= result 200))\n", "  (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))\n", "(type Ok 'ok)\n", "(def okid ((x Ok)) -> Ok x)\n", "(def mixed ((x (or 'ok str))) -> i64 0)\n", "(def catchall ((m Method)) -> i64 (ensures (>= result 0)) (case m ((get) 1) (t 0)))\n", "(def pairkeys ((m Method)) -> i64 (ensures (>= result 1)) (case m ((get post) 1) (t 2)))\n", "(type Port (i64 pv (and (>= pv 1) (<= pv 65535))))\n", "(type Port2 (i64 pv (>= pv 1) (<= pv 65535)))\n", "(type PrivPort (Port2 q (<= q 1023)))\n", "(type NonEmptyStr (str s (> (string-length s) 0)))\n", "(type NonNeg (i64 n (>= n 0)))\n", "(def clamp1 ((x Port)) -> Port x)\n", "(def clamp2 ((x Port2)) -> Port2 x)\n", "(def privok ((x PrivPort)) -> Port2 x)\n", "(struct Endpoint (host NonEmptyStr) (port Port2))\n", "(struct Interval (lo i64) (hi (i64 h (>= h 0))))\n", "(data Bounds (Range (lo NonNeg) (hi NonNeg)))\n", "(def mkep ((h NonEmptyStr) (p Port2)) -> Endpoint (make-Endpoint h p))\n", "(def epport ((e Endpoint)) -> Port2 (Endpoint-port e))\n", "(def epdown ((e Endpoint)) -> i64 (ensures (>= result 1)) (Endpoint-port e))\n", "(def mkiv ((h NonNeg)) -> Interval (make-Interval 0 h))\n", "(def ivhi ((v Interval)) -> i64 (ensures (>= result 0)) (Interval-hi v))\n", "(def setport ((e Endpoint) (p Port2)) -> Endpoint (Endpoint-with-port e p))\n", "(def mkb ((a NonNeg) (b NonNeg)) -> Bounds (Range a b))\n", "(def (at2 N) ((a (i64-vec N)) (b (i64-vec N)) (i i64))\n", "  -> int (requires (and (>= i 0) (< i (i64-vec-len a))))\n", "  (ensures (= result (i64-vec-ref b i))) (i64-vec-ref b i))\n", "(def (copyv N) ((a (i64-vec N))) -> (i64-vec N) a)\n", "(def (u8at N) ((a (u8-vec N)) (b (u8-vec N)) (i i64)) -> i64\n", "  (requires (and (>= i 0) (< i (u8-vec-len a)))) (ensures (>= result 0)) (u8-vec-ref b i))\n", "(def (fok N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 (ensures (= result 0)) 0)\n", "(def (f32ok N) ((a (f32-vec N))) -> i64 (ensures (= result 0)) 0)\n", "(type P (i64 p (>= p 1)))\n", "(def pid1 ((x P)) -> i64 (ensures (>= result 1)) x)\n", "(module t12m (export R pid2)\n", "  (type R (i64 r (>= r 1)))\n", "  (def pid2 ((x R)) -> i64 (ensures (>= result 1)) x))\n", "(type MixAl (or 'ok str))\n", "(def mixal ((x MixAl)) -> i64 (fx+ 1 2))\n", "(type Meth2 Method)\n", "(def code2 ((m Meth2)) -> i64 (ensures (>= result 200)) (case m ((get) 200) (t 200)))\n", "(type MyI i64)\n", "(struct Boxed (hi (MyI h (>= h 0))))\n", "(def mkboxed ((h NonNeg)) -> Boxed (make-Boxed h))\n", "(def litv ((a (i64-vec 4)) (i i64)) -> i64 (requires (and (>= i 0) (< i 4))) (i64-vec-ref a i))\n", "(def callsym () -> Ok (okid 'ok))\n", "(def calllit ((y i64)) -> i64 (ensures (>= result 200)) (code 'post))\n", "(def callbr ((y i64)) -> i64 (ensures (>= result 200)) (code (if (fx> y 0) 'get 'delete)))\n", "(type M3 (or 'get 'post 'put))\n", "(def fnarrow1 ((x M3)) -> i64 (ensures (>= result 0)) (if (eq x 'get) 0 (case x ((post) 2) ((put) 3))))\n", "(def fnarrow2 ((x M3)) -> i64 (ensures (>= result 0)) (if (eq 'get x) 0 (case x ((post) 2) ((put) 3))))\n", "(def fnarrow3 ((x M3)) -> i64 (ensures (>= result 0)) (if (equal x 'get) 0 (case x ((post) 2) ((put) 3))))\n", "(def fnarrow4 ((x M3)) -> i64 (ensures (>= result 0)) (if (not (eq x 'get)) (case x ((post) 2) ((put) 3)) 0))\n", "(def fnarrow5 ((x M3)) -> i64 (ensures (>= result 1)) (cond ((eq x 'get) 1) ((eq x 'post) 2) (t (case x ((put) 3)))))\n", "(def optp1 ((p (? Port))) -> i64 (ensures (>= result 0)) (if (null p) 0 p))\n", "(def optp2 ((x i64)) -> (? Port) (if (and (>= x 1) (<= x 65535)) x nil))\n", "(type Q2 (i64 p (<= p 10)))\n", "(def pqsum ((x P) (y Q2)) -> int (ensures (and (>= x 1) (<= y 10))) (+ x y))\n", "(type PSub (P p (<= p 10)))\n", "(def psub1 ((x PSub)) -> i64 (ensures (and (>= result 1) (<= result 10))) x)\n", "(def (idveci N) ((v (vec i64 N))) -> (vec i64 N) v)\n", "(def (idveca a N) ((v (vec a N))) -> (vec a N) v)\n", "(def (pickveca a N) ((x (vec a N)) (y (vec a N))) -> (vec a N) y)\n", "(def (idi32 N) ((v (i32-vec N))) -> (i32-vec N) v)\n", "(def (idu8 N) ((v (u8-vec N))) -> (u8-vec N) v)\n", "(def main () -> i64 (ensures (>= result 200)) (calllit 1))\n");
}

/// Wave-T12 programs that must FAIL CLOSED at extraction: a construct the model cannot discharge
/// is rejected with a clear message, never accepted vacuously.
// local
[[nodiscard]] AlVal xal_st_t12_extract_negs() {
  return al_list(
    "(type Method (or 'get 'post 'put)) (def code ((m Method)) -> i64 (case m ((get) 200) ((post) 201)))",
    "(type Method (or 'get 'post)) (def code ((m Method)) -> i64 (case m ((get) 200) ((geet) 201) (t 0)))",
    "(type Method (or 'get 'post)) (def code ((m Method)) -> i64 (case m ((get) 200) ((get) 201) (t 0)))",
    "(type Method (or 'get 'post)) (def code ((m Method)) -> i64 (case m ((get post) 200) ((post) 201) (t 0)))",
    "(type Method (or 'get 'post)) (def code ((m Method)) -> i64 (case m (('get) 200) ((post) 201) (t 0)))",
    "(def code ((m sym)) -> i64 (case m ((get) 200) ((post) 201)))",
    "(type Method (or 'get)) (def code ((m Method)) -> i64 (case m ((get) 200)))",
    "(type Method (or 'get 'get)) (def code ((m Method)) -> i64 (case m ((get) 200)))",
    "(type Bad 'nil)",
    "(type Bad 't)",
    "(type Bad '(a b))",
    "(type Bad '\"s\")",
    "(type Bad '3)",
    "(def f ((v (vec 'ok))) -> i64 0)",
    "(def f ((v (map str 'ok))) -> i64 0)",
    "(def f ((v (? 'ok))) -> i64 0)",
    "(def f ((v (list 'ok))) -> i64 0)",
    "(def copyv ((a (i64-vec N))) -> i64 0)",
    "(def (f N) ((a (vec N N))) -> i64 0)",
    "(def (f N) ((a (f64-vec N))) -> (i64-vec N) a)",
    "(def (f N) ((a i64)) -> (i64-vec N) a)",
    "(def (f N) ((a (i64-vec (i64-vec N)))) -> i64 0)",
    "(def (g N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 0) (def (h M) ((p (f64-vec 4)) (q (f64-vec 8))) -> i64 (g p q))",
    "(def (g N) ((a (i64-vec N)) (b (i64-vec N))) -> i64 0) (def (h M N2) ((p (i64-vec M)) (q (i64-vec N2))) -> i64 (g p q))",
    "(def (g N) ((a (i64-vec N)) (b (i64-vec N))) -> i64 0) (def h ((p (i64-vec 4)) (q (i64-vec 8))) -> i64 (g p q))",
    "(def (g N) ((a (i64-vec N)) (b (i64-vec N))) -> i64 0) (def (h M) ((p (i64-vec 4)) (q (i64-vec M))) -> i64 (g p q))",
    "(def f ((x (or 'ok str))) -> i64 (ensures (>= result 0)) (case x ((ok) 1)))",
    "(type NonNeg (i64 n (>= n 0))) (struct Iv (hi NonNeg)) (def bad ((v (vec Iv))) -> i64 (ensures (>= result 0)) (Iv-hi (vec-ref v 0)))",
    "(type Port (i64 p (>= p 1))) (struct Iv (hi (Port p (< p 99)))) (def mk ((x i64)) -> Iv (requires (and (>= x 1) (< x 99))) (make-Iv x))",
    "(type Port (i64 p))",
    "(type A (B b (> b 0))) (type B (A a (> a 0))) (def f ((x A)) -> i64 x)",
    "(type P (P p (> p 0))) (def f ((x P)) -> i64 x)",
    "(struct Ep (host str) (port (i64 p (>= p 1)))) (def bad ((e Ep)) -> any (vec-set e 1 99))",
    "(data Bn (Range (lo (i64 p (>= p 0))) (hi i64))) (def bad ((e Bn)) -> any (vec-set e 1 99))",
    "(type NonNeg (i64 n (>= n 0))) (struct Iv (lo NonNeg)) (def bad ((x i64)) -> Iv (let ((y 1)) (make-Iv y)))",
    "(type Q (i64 p (< p x))) (def bogus ((x Q)) -> i64 (ensures (= result 999)) 0)",
    "(type A2 (i64 p (< p q))) (type B2 (A2 q (> q 0))) (def bogus ((x B2)) -> i64 (ensures (= result 999)) 0)",
    "(type Q (i64 p (> p lo))) (def f ((lo Q)) -> i64 (ensures (= result 999)) 0)",
    "(type NonNeg (i64 n (>= n 0))) (data Bounds (Range (lo NonNeg) (hi NonNeg))) (def forge ((n NonNeg)) -> Bounds (let ((n -999)) (Range n n)))",
    "(type Prt (i64 pv (>= pv 1))) (struct Ep (host str) (port Prt)) (def forge2 ((p Prt)) -> i64 (let ((p 0)) (Ep-port (make-Ep \"ok\" p))))",
    "(type Prt (i64 pv (>= pv 1))) (struct Ep (host str) (port Prt)) (def forge3 ((e Ep) (p Prt)) -> i64 (let ((p 0)) (Ep-port (Ep-with-port e p))))",
    "(def (bad1 N) ((a (f64-vec N))) -> (f64-vec N) a)",
    "(def (bad2 N) ((a (f64-vec N)) (b (f64-vec 3))) -> (f64-vec N) b)",
    "(def (bad3 N) ((a (i64-vec N)) (b (f64-vec 3))) -> (f64-vec N) b)",
    "(def (bad4 N M) ((a (f64-vec N)) (b (f64-vec M))) -> (f64-vec N) b)",
    "(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 0) (def (badc M K) ((p (f64-vec M)) (q (f64-vec K))) -> i64 (let ((x p) (y q)) (dot x y)))",
    "(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 0) (def badc2 ((p (f64-vec 4)) (q (f64-vec 8))) -> i64 (let ((x p) (y q)) (dot x y)))",
    "(def (dotm N) ((a (i64-vec N)) (b (i64-vec N))) -> i64 0) (def badc3 ((p (i64-vec 4)) (q (i64-vec 8))) -> i64 (dotm p q))",
    "(type Method (or 'get 'post)) (def f1 ((m Method)) -> i64 (let ((x m)) (case x ((get) 200) ((geet) 201) ((post) 202))))",
    "(type Method (or 'get 'post)) (def f2 ((m Method)) -> i64 (let ((x m)) (case x ((get) 200) ((get) 201) ((post) 202))))",
    "(def (f N) ((a (i64-vec N)) (b N)) -> i64 (fx+ 1 2))",
    "(def (g N) ((a (vec (list N) N))) -> i64 (fx+ 1 2))",
    "(def (h N) ((a (i64-vec N))) -> N a)",
    "(def f ((x (or 'get 'get))) -> i64 0)",
    "(def f ((x (or 'ok 'ok str))) -> i64 0)",
    "(struct S (m (or 'get 'get)))",
    "(def f ((x (or 'get 'GET))) -> i64 0)",
    "(def f ((v (vec (or 'get 'post)))) -> i64 0)",
    "(def f ((v (? (or 'get 'post)))) -> i64 0)",
    "(def f ((v (map str (or 'get 'post)))) -> i64 0)",
    "(def f ((x (or (or 'get 'post) 'put))) -> i64 0)",
    "(def f ((x (or (or 'get 'post) 'get))) -> i64 0)",
    "(def f ((xs (list (i64 p (> p 0))))) -> i64 (ensures (> result 0)) 1)",
    "(struct Foo (a i64)) (type Bad (i64 Foo (> Foo 0))) (def f ((x Bad)) -> i64 x)",
    "(type Bad (i64 len (> len 0))) (def f ((x Bad)) -> i64 x)",
    "(type P (P p (> p 0)))",
    "(type Prt (i64 pv (>= pv 1))) (struct Ep (port Prt)) (def bad ((e Ep)) -> any (put e 0 99))",
    "(def (oobx N) ((a (i64-vec N)) (i i64)) -> int (requires (>= i 0)) (i64-vec-ref a i))",
    "(type M3 (or 'get 'post 'put)) (def badfn ((x M3)) -> i64 (if (eq x 'get) 0 (case x ((post) 2))))",
    "(def badoptbool ((x i64)) -> (? bool) (ensures (not (null result))) (> x 5))"
  );
}

/// Wave-T12 programs that must extract cleanly and then be REFUTED by the live Lean 4.36.0 kernel.
// local
[[nodiscard]] AlVal xal_st_t12_kernel_negs() {
  return al_list(
    "(type Method (or 'get 'post 'put 'delete)) (def code ((m Method)) -> i64 (ensures (>= result 205)) (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))",
    "(type Ok 'ok) (def bad ((x Ok)) -> i64 (ensures (= result 1)) 0)",
    "(type Method (or 'get 'post)) (def bad ((m Method)) -> i64 (ensures (>= result 2)) (case m ((get) 1) (t 3)))",
    "(type Port2 (i64 p (>= p 1) (<= p 65535))) (def bad ((x Port2)) -> i64 (ensures (>= result 2)) x)",
    "(type Port2 (i64 p (>= p 1) (<= p 65535))) (type PrivPort (Port2 q (<= q 1023))) (def bad ((x PrivPort)) -> i64 (ensures (<= result 1022)) x)",
    "(type Port2 (i64 p (>= p 1) (<= p 65535))) (type NonEmptyStr (str s (> (string-length s) 0))) (struct Endpoint (host NonEmptyStr) (port Port2)) (def bad () -> Endpoint (make-Endpoint \"ok\" 0))",
    "(struct Interval (lo i64) (hi (i64 h (>= h 0)))) (def bad () -> Interval (make-Interval 0 -1))",
    "(type NonNeg (i64 n (>= n 0))) (data Bounds (Range (lo NonNeg) (hi NonNeg))) (def bad () -> Bounds (Range 0 -1))",
    "(type Port2 (i64 p (>= p 1) (<= p 65535))) (type NonEmptyStr (str s (> (string-length s) 0))) (struct Endpoint (host NonEmptyStr) (port Port2)) (def bad ((e Endpoint)) -> Endpoint (Endpoint-with-port e 0))",
    "(def (oob N) ((a (i64-vec N)) (b (i64-vec N)) (i i64)) -> i64 (requires (and (>= i 0) (< i (i64-vec-len a)))) (ensures (= result 0)) (i64-vec-ref b i))",
    "(def (cpv N) ((a (i64-vec N)) (b (i64-vec N))) -> (i64-vec N) (ensures (= (i64-vec-len result) 7)) b)",
    "(def (cpv2 N) ((a (i64-vec N))) -> (i64-vec N) (ensures (> (i64-vec-len result) (i64-vec-len a))) a)",
    "(type Method (or 'get 'post)) (def code ((m Method)) -> i64 (case m ((get) 200) (t 201))) (def bad ((y i64)) -> i64 (code 'delete))",
    "(type Method (or 'get 'post)) (def code ((m Method)) -> i64 (case m ((get) 200) (t 201))) (def bad ((y i64)) -> i64 (code (if (fx> y 0) 'get 'delete)))",
    "(type Ok 'ok) (def okid ((x Ok)) -> Ok x) (def bad () -> Ok (okid 'nope))",
    "(type M3 (or 'get 'post 'put)) (def badfn ((x M3)) -> i64 (ensures (>= result 3)) (if (eq x 'get) 3 (case x ((post) 2) ((put) 3))))",
    "(type Port (i64 p (and (>= p 1) (<= p 65535)))) (def badop ((p (? Port))) -> i64 (ensures (>= result 2)) (if (null p) 2 p))",
    "(type Port (i64 p (and (>= p 1) (<= p 65535)))) (def bador ((x i64)) -> (? Port) x)",
    "(def (badvec N M) ((a (vec i64 N)) (b (vec i64 M))) -> (vec i64 N) b)",
    "(def (badi32 N M) ((a (i32-vec N)) (b (i32-vec M))) -> (i32-vec N) b)",
    "(def (badu8 N M) ((a (u8-vec N)) (b (u8-vec M))) -> (u8-vec N) b)"
  );
}

/// Prepares the Wave-T12 suite: the positive file, the fail-closed rejections, and the programs
/// whose deliberately false contracts the live kernel must refute.
// local
// effects: !fs
[[nodiscard]] AlVal xal_st_prep_t12(auto lean_bin, auto tmp_dir, auto use_pre) {
  const auto negs = xal_st_t12_extract_negs();
  const auto all_rej = xal_st_all_rejected_p(negs);
  const auto rej_cnt = xal_proper_list_len(negs);
  const auto pres = xal_parse_lisp(xal_st_t12_pos_src());
  if (al_is_null(all_rej)) {
    return std::vector<AlVal>{
      al_sym("done"),
      nullptr,
      "T12 negative extraction case was not rejected",
    };
  } else if (al_is_null(al_head(pres))) {
    return std::vector<AlVal>{al_sym("done"), nullptr, al_tail(pres)};
  } else if (al_is_null(lean_bin)) {
    return std::vector<AlVal>{al_sym("skip")};
  } else {
    const auto [ok, lean_code, dcnt, _lcnt] = xal_translate_program_opts(al_tail(pres), "T12TypesTest", use_pre);
    if (al_is_null(ok)) {
      return std::vector<AlVal>{
        al_sym("done"),
        nullptr,
        al_cat("T12 positive suite failed to extract: ", lean_code),
      };
    } else {
      const auto p = al_cat(tmp_dir, "/t12_types.lean");
      const auto thms = xal_st_count_occ(lean_code, "\ntheorem ", int64_t{0}, int64_t{0});
      const auto has_model = al_and(
        xal_str_contains_p(lean_code, "theorem code_spec"),
        [&]() -> AlVal {
          return al_and(
            xal_str_contains_p(lean_code, "__xal_var_m = (AVal.sym \"delete\")"),
            [&]() -> AlVal {
              return al_and(
                xal_str_contains_p(lean_code, "__xal_var_m = (AVal.sym \"put\")"),
                [&]() -> AlVal {
                  return al_and(
                    xal_str_contains_p(lean_code, "theorem okid_spec"),
                    [&]() -> AlVal {
                      return al_and(
                        xal_str_contains_p(lean_code, "theorem catchall_spec"),
                        [&]() -> AlVal {
                          return al_and(
                            xal_str_contains_p(lean_code, "theorem pairkeys_spec"),
                            [&]() -> AlVal {
                              return al_and(
                                xal_str_contains_p(lean_code, "theorem clamp1_spec"),
                                [&]() -> AlVal {
                                  return al_and(
                                    xal_str_contains_p(lean_code, "theorem clamp2_spec"),
                                    [&]() -> AlVal {
                                      return al_and(
                                        xal_str_contains_p(lean_code, "theorem privok_spec"),
                                        [&]() -> AlVal {
                                          return al_and(
                                            xal_str_contains_p(lean_code, "theorem mkep_spec"),
                                            [&]() -> AlVal {
                                              return al_and(
                                                xal_str_contains_p(lean_code, "theorem epport_spec"),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    xal_str_contains_p(lean_code, "theorem epdown_spec"),
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        xal_str_contains_p(lean_code, "theorem mkiv_spec"),
                                                        [&]() -> AlVal {
                                                          return al_and(
                                                            xal_str_contains_p(lean_code, "theorem ivhi_spec"),
                                                            [&]() -> AlVal {
                                                              return al_and(
                                                                xal_str_contains_p(lean_code, "theorem setport_spec"),
                                                                [&]() -> AlVal {
                                                                  return al_and(
                                                                    xal_str_contains_p(lean_code, "theorem mkb_spec"),
                                                                    [&]() -> AlVal {
                                                                      return al_and(
                                                                        xal_str_contains_p(lean_code, "theorem at2_spec"),
                                                                        [&]() -> AlVal {
                                                                          return al_and(
                                                                            xal_str_contains_p(lean_code, "theorem pid1_spec"),
                                                                            [&]() -> AlVal {
                                                                              return al_and(
                                                                                xal_str_contains_p(lean_code, "theorem t12m_pid2_spec"),
                                                                                [&]() -> AlVal {
                                                                                  return al_and(
                                                                                    xal_str_contains_p(lean_code, "def mixal "),
                                                                                    [&]() -> AlVal {
                                                                                      return al_and(
                                                                                        xal_str_contains_p(lean_code, "theorem code2_spec"),
                                                                                        [&]() -> AlVal {
                                                                                          return al_and(
                                                                                            xal_str_contains_p(lean_code, "theorem mkboxed_spec"),
                                                                                            [&]() -> AlVal {
                                                                                              return al_and(
                                                                                                xal_str_contains_p(lean_code, "theorem copyv_spec"),
                                                                                                [&]() -> AlVal {
                                                                                                  return al_and(
                                                                                                    xal_str_contains_p(lean_code, "theorem u8at_spec"),
                                                                                                    [&]() -> AlVal {
                                                                                                      return al_and(
                                                                                                        xal_str_contains_p(lean_code, "theorem fok_spec"),
                                                                                                        [&]() -> AlVal {
                                                                                                          return al_and(
                                                                                                            xal_str_contains_p(lean_code, "theorem f32ok_spec"),
                                                                                                            [&]() -> AlVal {
                                                                                                              return al_and(
                                                                                                                xal_str_contains_p(lean_code, "theorem callsym_spec"),
                                                                                                                [&]() -> AlVal {
                                                                                                                  return al_and(
                                                                                                                    xal_str_contains_p(lean_code, "theorem calllit_spec"),
                                                                                                                    [&]() -> AlVal {
                                                                                                                      return al_and(
                                                                                                                        xal_str_contains_p(lean_code, "theorem callbr_spec"),
                                                                                                                        [&]() -> AlVal {
                                                                                                                          return al_and(
                                                                                                                            xal_str_contains_p(lean_code, "theorem main_spec"),
                                                                                                                            [&]() -> AlVal {
                                                                                                                              return al_and(
                                                                                                                                xal_str_contains_p(lean_code, "(okid_typed (AVal.sym \"ok\"))"),
                                                                                                                                [&]() -> AlVal {
                                                                                                                                  return al_and(
                                                                                                                                    xal_str_contains_p(lean_code, "(code_typed (AVal.sym \"post\"))"),
                                                                                                                                    [&]() -> AlVal {
                                                                                                                                      return xal_str_contains_p(lean_code, "def litv_typed");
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
          );
        }
      );
      const auto no_false_key = (!(al_truthy(xal_str_contains_p(lean_code, "inductive Method"))));
      const auto no_sorry_src = (!(al_truthy(xal_str_contains_p(lean_code, "sorry"))));
      const auto nr = [&]() -> AlVal {
        (void)(al_write_file(p, lean_code));
        return xal_st_prep_neg_batches(
          xal_st_t12_kernel_negs(),
          tmp_dir,
          "T12Neg",
          int64_t{0},
          nullptr,
          nullptr
        );
      }();
      return std::vector<AlVal>{
        al_sym("run"),
        al_cons(al_list("t12_types", p), al_head(nr)),
        std::vector<AlVal>{
          p,
          dcnt,
          rej_cnt,
          no_sorry_src,
          has_model,
          thms,
          al_tail(nr),
          no_false_key,
        },
      };
    }
  }
}

/// Checks the live Lean 4.36.0 results for the Wave-T12 suite: singleton symbol unions, polymorphic
/// length-indexed vectors and refinement invariants proved with 0 sorry and 0 warnings, every
/// fail-closed case rejected at extraction, and every false contract refuted by the kernel.
// local
// effects: (!io !exec)
[[nodiscard]] AlVal xal_st_finish_t12(auto lean_bin, auto tmp_dir, auto prep, auto res_map, auto use_pre) {
  const auto tag = al_at_c<0>(prep);
  if (al_eq(tag, al_sym("skip"))) {
    return xal_st_skip("t12-symunion-vlen-refine-lean4");
  } else if (al_eq(tag, al_sym("done"))) {
    return xal_st_report("t12-symunion-vlen-refine-lean4", al_at_c<1>(prep), al_at_c<2>(prep));
  } else {
    const auto st = al_at_c<2>(prep);
    const auto p = al_at_c<0>(st);
    const auto dcnt = al_at_c<1>(st);
    const auto rej_cnt = al_at_c<2>(st);
    const auto no_sorry_src = al_at_c<3>(st);
    const auto has_model = al_at_c<4>(st);
    const auto thms = al_at_c<5>(st);
    const auto nkeys = al_at_c<6>(st);
    const auto no_false_key = al_at_c<7>(st);
    const auto ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t12_types", p, use_pre);
    const auto rc = al_nth(int64_t{0}, ex);
    const auto out = al_nth(int64_t{1}, ex);
    const auto err = al_nth(int64_t{2}, ex);
    const auto no_sorry_ax = xal_st_no_sorry_ax_p(out, err);
    const auto no_warn = xal_st_no_warn_p(out, err);
    const auto kern_ok = xal_st_ta_negs_refuted_p(lean_bin, tmp_dir, res_map, nkeys, use_pre);
    const auto pass = al_and(
      (rc == int64_t{0}),
      [&]() -> AlVal {
        return al_and(
          no_sorry_src,
          [&]() -> AlVal {
            return al_and(
              no_sorry_ax,
              [&]() -> AlVal {
                return al_and(
                  no_warn,
                  [&]() -> AlVal {
                    return al_and(
                      has_model,
                      [&]() -> AlVal {
                        return al_and(no_false_key, [&]() -> AlVal { return kern_ok; });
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
    return xal_st_report(
      "t12-symunion-vlen-refine-lean4",
      pass,
      al_if(al_truthy(pass), [&]() { return al_cat("exit=0 sorry=0 warnings=0 theorems=", al_str(thms), " defuns=", al_str(dcnt), " rejected=", al_str(rej_cnt), " kernel_refuted=", al_str(xal_proper_list_len(xal_st_t12_kernel_negs()))); }, [&]() { return al_cat("rc=", al_str(rc), " warn_ok=", (al_truthy(no_warn) ? "t" : "nil"), " has_model=", (al_truthy(has_model) ? "t" : "nil"), " no_false_key=", (al_truthy(no_false_key) ? "t" : "nil"), " kernel_refuted=", (al_truthy(kern_ok) ? "t" : "nil"), " err=", err, " out=", out); })
    );
  }
}

/// Shared declarations of the Wave-T14 programs: a refined alias, a closed symbol union, a refined
/// string alias, and a generic two-variant result type.
// local
[[nodiscard]] std::string xal_st_t14_prelude() {
  return al_cat("(type Port (i64 p (and (>= p 1) (<= p 65535))))\n", "(type Verb (or 'get 'post))\n", "(data (Result a e) (Good (val a)) (Bad (err e)))\n", "(def verb-code ((v Verb)) -> i64 (case v ((get) 1) ((post) 2)))\n");
}

/// The Wave-T14 positive program: refined-alias, inline, string and symbol-union payloads, wildcard,
/// nested, generic, constructor-built and module-qualified binders, all proved from the ADT model.
// local
[[nodiscard]] std::string xal_st_t14_pos_src() {
  return al_cat(xal_st_t14_prelude(), "(type NE (str s (> (string-length s) 0)))\n", "(data Res (Err (v Verb)))\n", "(def rc ((r Res)) -> i64 (match r ((Err v) (verb-code v))))\n", "(data Ep (Tcp (port Port)) (No))\n", "(def pl ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Tcp p) p) ((No) 1)))\n", "(def plret ((e Ep)) -> Port (match e ((Tcp p) p) ((No) 80)))\n", "(def plw ((e Ep)) -> i64 (ensures (>= result 0)) (match e ((Tcp _) 1) ((No) 0)))\n", "(data Iv (R (lo i64) (hi (i64 h (>= h 0)))))\n", "(def ivm ((v Iv)) -> i64 (ensures (>= result 0)) (match v ((R a b) b)))\n", "(data Span (SpanRange (lo Port) (hi Port)))\n", "(def plo ((s Span)) -> i64 (ensures (>= result 1)) (match s ((SpanRange lo hi) lo)))\n", "(data Wrapped (Wrap (inner Span)))\n", "(def nested-port ((w Wrapped)) -> i64 (ensures (>= result 1)) (match w ((Wrap (SpanRange _ p)) p)))\n", "(def mkw ((a Port) (b Port)) -> Wrapped (Wrap (SpanRange a b)))\n", "(def usemk () -> i64 (ensures (>= result 1)) (match (mkw 80 443) ((Wrap (SpanRange a _)) a)))\n", "(data Hst (Host (hn NE)))\n", "(def hl ((x Hst)) -> i64 (ensures (>= result 1)) (match x ((Host h) (string-length h))))\n", "(def generic-port ((r (Result Port str))) -> i64 (ensures (>= result 1)) (match r ((Good p) p) ((Bad _) 1)))\n", "(def generic-verb ((r (Result i64 Verb))) -> i64 (match r ((Good _) 2) ((Bad v) (verb-code v))))\n", "(def make-generic ((p Port)) -> (Result Port str) (Good p))\n", "(def rebuild ((e Ep)) -> (Result Port str) (match e ((Tcp p) (Good p)) ((No) (Bad \"none\"))))\n", "(def epeq ((a Ep) (b Ep)) -> i64 (if (equal a b) 1 0))\n", "(module t14m (export MCap MYes MNo inside)\n", "  (type InPort (i64 p (>= p 1)))\n", "  (data MCap (MYes (port InPort)) (MNo))\n", "  (def inside ((r MCap)) -> i64 (ensures (>= result 1)) (match r ((MYes p) p) ((MNo) 1))))\n", "(module t14n (import t14m) (export outside)\n", "  (def outside ((r t14m/MCap)) -> i64 (ensures (>= result 1))\n", "    (match r ((t14m/MYes p) p) ((t14m/MNo) 1))))\n");
}

/// Wave-T14 programs that must FAIL CLOSED at extraction: a forged proof marker, an untyped
/// scrutinee, a forged value cast from `any`, an untyped caller, a refined container element, the unextracted
/// construction paths (C1 top-level calls, C2 untyped or effectful forgery), and the merge-review triggers
/// (tparam-shadowed symbol union, generic constructors, refined structs and calls at top level, `:after`, `vec-set`).
// local
[[nodiscard]] std::vector<std::string> xal_st_t14_extract_negs() {
  const auto pre = xal_st_t14_prelude();
  const auto ep = "(data Ep (Tcp (port Port)) (No)) (def pl ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Tcp p) p) ((No) 1)))";
  const auto gp = "(def generic-port ((r (Result Port str))) -> i64 (ensures (>= result 1)) (match r ((Good p) p) ((Bad _) 1)))";
  return std::vector<std::string>{
    al_cat(pre, gp, " (generic-port (Good (- 0 5)))"),
    al_cat(pre, ep, " (pl (Tcp (- 0 5)))"),
    al_cat(pre, ep, " (Tcp (- 0 5))"),
    al_cat(pre, ep, " (def- forge () (Tcp (- 0 5))) (def use () -> i64 (ensures (>= result 1)) (pl (forge)))"),
    al_cat(pre, ep, " (def- forge () (Tcp (- 0 5))) (pl (forge))"),
    al_cat(pre, ep, " (def- forge () !io (pl (Tcp (- 0 5))))"),
    al_cat(pre, "(struct S (r (Result Port str))) (def- mk () (make-S (Good (- 0 5))))"),
    al_cat(pre, "(struct S (r (Result Port str)))", " (def g ((s S)) -> i64 (ensures (>= result 1)) (match (S-r s) ((Good p) p) ((Bad _) 1)))", " (g (make-S (Good (- 0 5))))"),
    "(type a (or 'get 'post)) (data (G a) (Mk (v a))) (def use ((g (G sym))) -> i64 (ensures (<= result 2)) (match g ((Mk v) (case v ((get) 1) ((post) 2) (else 99)))))",
    al_cat(pre, gp, " (def mkbad () -> (Result Port str) (let ((v (vec (- 0 5)))) (Good (vec-ref v 0))))"),
    al_cat(pre, gp, " (def (wrap a) ((x a)) -> (Result a str) (Good x)) (def mkbad () -> (Result Port str) (wrap (- 0 5)))"),
    al_cat(pre, gp, " (def- forge () (Good (- 0 5)))"),
    al_cat(pre, gp, " (Good (- 0 5))"),
    al_cat(pre, "(struct Box (port Port)) (def get-p ((b Box)) -> i64 (ensures (>= result 1)) (Box-port b)) (get-p (make-Box (- 0 5)))"),
    al_cat(pre, "(struct Box (port Port)) (def ok-box () -> Box (make-Box 80))", " (def get-p ((b Box)) -> i64 (ensures (>= result 1)) (Box-port b)) (get-p (Box-with-port (ok-box) (- 0 5)))"),
    al_cat(pre, "(def pq ((p Port)) -> i64 (ensures (>= result 1)) p) (pq (- 0 5))"),
    al_cat(pre, ep, " (def main () -> i64 (!io !actors) (recv-match ('never 0) ((:after (progn (print (pl (Tcp (- 0 5)))) 0)) 0)))"),
    al_cat(pre, ep, " (def- tamper (e) (vec-set e 1 (- 0 5)))"),
    al_cat(pre, "(def pick ((v (vec (Result Port str)))) -> (Result Port str) (vec-ref v 0))"),
    "(data D (A (x (__xat_match_field i64 q (>= q 1))))) (def f ((d D)) -> i64 (ensures (>= result 1)) (match d ((A x) x)))",
    al_cat(pre, "(data Ep (Tcp (port Port)) (No)) (def f ((e any)) -> i64 (ensures (>= result 1)) (match e ((Tcp p) p) (_ 1)))"),
    al_cat(pre, "(data Ep (Tcp (port Port)) (No)) (def- cast ((v any)) -> Ep v)", " (def f ((x any)) -> i64 (ensures (>= result 1)) (match (cast x) ((Tcp p) p) ((No) 1)))"),
    al_cat(pre, "(data Ep (Tcp (port Port)) (No)) (def g ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Tcp p) p) ((No) 1)))", " (def- cast ((v any)) -> Ep v) (def f ((x any)) -> i64 (g (cast x)))"),
    al_cat(pre, "(def f ((v (vec Port))) -> i64 (ensures (>= result 1)) (vec-ref v 0))"),
    al_cat(pre, "(def g ((r (Result Port str))) -> i64 (ensures (>= result 1)) (match r ((Good p) p) ((Bad _) 1)))", " (def h ((x any)) -> i64 (g x))"),
  };
}

/// Wave-T14 programs that must extract and then be REFUTED by the live kernel: a binder proves
/// exactly its own variant's invariant, never another variant's, a plain field's or a shadow's.
// local
[[nodiscard]] std::vector<std::string> xal_st_t14_kernel_negs() {
  const auto pre = xal_st_t14_prelude();
  return std::vector<std::string>{
    al_cat(pre, "(data Ep (Tcp (port Port)) (No)) (def wrong ((e Ep)) -> i64 (ensures (>= result 99999)) (match e ((Tcp p) p) ((No) 1)))"),
    "(data Ep (Tcp (port i64)) (No)) (def wrong ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Tcp p) p) ((No) 1)))",
    al_cat(pre, "(data D (A (x Port)) (B (x i64))) (def wrong ((d D)) -> i64 (ensures (>= result 1)) (match d ((B x) x) ((A x) x)))"),
    al_cat(pre, "(data D (A (x Port)) (B (x i64))) (def wrong ((d D)) -> i64 (ensures (>= result 1)) (match d ((or (A x) (B x)) x)))"),
    al_cat(pre, "(data Ep (Tcp (port Port)) (No)) (def wrong ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Tcp p) (let ((p (- 0 5))) p)) ((No) 1)))"),
    al_cat(pre, "(data Ep (Tcp (port Port)) (No)) (def wrong ((a i64)) -> Ep (Tcp a))"),
    al_cat(pre, "(data Ep (Tcp (port Port)) (No)) (def wrong ((e Ep)) -> Port (match e ((Tcp p) (- p 1)) ((No) 80)))"),
    al_cat(pre, "(def wrong ((r (Result i64 str))) -> i64 (ensures (>= result 1)) (match r ((Good v) v) ((Bad _) 1)))"),
    al_cat(pre, "(def wrong ((p i64)) -> (Result Port str) (Good p))"),
    al_cat(pre, "(def wrong ((r (Result i64 Verb))) -> i64 (ensures (>= result 2)) (match r ((Good _) 2) ((Bad v) (verb-code v))))"),
    al_cat(pre, "(data Res (Err (v Verb))) (def wrong () -> Res (Err 'delete))"),
    al_cat(pre, "(data Ep (Tcp (port Port)) (No)) (def wrong () -> Ep (let ((e (Tcp (- 0 5)))) e))"),
    al_cat(pre, "(struct S (r (Result Port str))) (def wrong () -> S (make-S (Good (- 0 5))))"),
    "(type a (i64 p (>= p 100))) (data (G a) (Mk (v a))) (def wrong ((g (G i64))) -> i64 (ensures (>= result 100)) (match g ((Mk v) v)))",
    "(data Iv (R (lo i64) (hi (i64 h (>= h 0))))) (def wrong ((v Iv)) -> i64 (ensures (>= result 0)) (match v ((R a b) a)))",
  };
}

/// The extracted model must show the proof-carrying representation and every expected theorem.
// local
[[nodiscard]] bool xal_st_t14_model_p(std::string lean_code) {
  return al_truthy(xal_list_all_p(
    [=](auto s) -> AlVal {
      return xal_str_contains_p(lean_code, s);
    },
    al_list(
      "(Subtype (α := Int) (fun __xal_var_p => (__xal_var_p ≥ 1 ∧ __xal_var_p ≤ 65535)))",
      "(Subtype (α := AVal)",
      "_h_t14__xal_var_p⟩",
      "def rc_typed",
      "theorem pl_spec",
      "theorem plret_spec",
      "theorem plw_spec",
      "theorem ivm_spec",
      "theorem plo_spec",
      "theorem nested_port_spec",
      "theorem mkw_spec",
      "theorem usemk_spec",
      "theorem hl_spec",
      "theorem generic_port_spec",
      "def generic_verb_typed",
      "def make_generic_typed",
      "def rebuild_typed",
      "theorem t14m_inside_spec",
      "theorem t14n_outside_spec"
    )
  ));
}

/// Prepares the Wave-T14 suite: the positive file, the fail-closed rejections and the kernel negatives.
// local
// effects: !fs
[[nodiscard]] AlVal xal_st_prep_t14(auto lean_bin, auto tmp_dir, auto use_pre) {
  const auto negs = xal_st_t14_extract_negs();
  const auto pres = xal_parse_lisp(xal_st_t14_pos_src());
  if (al_is_null(xal_st_all_rejected_p(negs))) {
    return std::vector<AlVal>{
      al_sym("done"),
      nullptr,
      "T14 negative extraction case was not rejected",
    };
  } else if (al_is_null(al_head(pres))) {
    return std::vector<AlVal>{al_sym("done"), nullptr, al_tail(pres)};
  } else if (al_is_null(lean_bin)) {
    return std::vector<AlVal>{al_sym("skip")};
  } else {
    const auto [ok, lean_code, dcnt, _lcnt] = xal_translate_program_opts(al_tail(pres), "T14MatchTest", use_pre);
    if (al_is_null(ok)) {
      return std::vector<AlVal>{
        al_sym("done"),
        nullptr,
        al_cat("T14 positive suite failed to extract: ", lean_code),
      };
    } else {
      const auto p = al_cat(tmp_dir, "/t14_match.lean");
      const auto thms = xal_st_count_occ(lean_code, "\ntheorem ", int64_t{0}, int64_t{0});
      const auto good = (xal_st_t14_model_p(lean_code) && (!(al_truthy(xal_str_contains_p(lean_code, "sorry")))));
      const auto nr = [&]() -> AlVal {
        (void)(al_write_file(p, lean_code));
        return xal_st_prep_neg_batches(
          xal_st_t14_kernel_negs(),
          tmp_dir,
          "T14Neg",
          int64_t{0},
          nullptr,
          nullptr
        );
      }();
      return std::vector<AlVal>{
        al_sym("run"),
        al_cons(al_list("t14_match", p), al_head(nr)),
        std::vector<AlVal>{p, dcnt, xal_proper_list_len(negs), good, thms, al_tail(nr)},
      };
    }
  }
}

/// Checks the live Lean results for the Wave-T14 suite: 0 sorry, 0 warnings, standard axioms only,
/// every fail-closed case rejected at extraction and every false claim refuted by the kernel.
// local
// effects: (!io !exec)
[[nodiscard]] AlVal xal_st_finish_t14(auto lean_bin, auto tmp_dir, auto prep, auto res_map, auto use_pre) {
  const auto tag = al_at_c<0>(prep);
  const auto name = "t14-match-binders-lean4";
  if (al_eq(tag, al_sym("skip"))) {
    return xal_st_skip(name);
  } else if (al_eq(tag, al_sym("done"))) {
    return xal_st_report(name, al_at_c<1>(prep), al_at_c<2>(prep));
  } else {
    const auto st = al_at_c<2>(prep);
    const auto ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t14_match", al_at_c<0>(st), use_pre);
    const auto rc = al_nth(int64_t{0}, ex);
    const auto out = al_nth(int64_t{1}, ex);
    const auto err = al_nth(int64_t{2}, ex);
    const auto no_warn = xal_st_no_warn_p(out, err);
    const auto kern_ok = xal_st_ta_negs_refuted_p(lean_bin, tmp_dir, res_map, al_at_c<5>(st), use_pre);
    const auto pass = al_and(
      (rc == int64_t{0}),
      [&]() -> AlVal {
        return al_and(
          al_at_c<3>(st),
          [&]() -> AlVal {
            return al_and(
              xal_st_no_sorry_ax_p(out, err),
              [&]() -> AlVal {
                return al_and(no_warn, [&]() -> AlVal { return kern_ok; });
              }
            );
          }
        );
      }
    );
    return xal_st_report(
      name,
      pass,
      al_if(al_truthy(pass), [&]() { return al_cat("exit=0 sorry=0 warnings=0 theorems=", al_str(al_at_c<4>(st)), " defuns=", al_str(al_at_c<1>(st)), " rejected=", al_str(al_at_c<2>(st)), " kernel_refuted=", al_str(xal_proper_list_len(xal_st_t14_kernel_negs()))); }, [&]() { return al_cat("rc=", al_str(rc), " warn_ok=", (al_truthy(no_warn) ? "t" : "nil"), " model=", (al_truthy(al_at_c<3>(st)) ? "t" : "nil"), " kernel_refuted=", (al_truthy(kern_ok) ? "t" : "nil"), " err=", err, " out=", out); })
    );
  }
}


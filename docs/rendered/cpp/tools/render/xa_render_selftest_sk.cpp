// [Alien pure view (cpp) | 17 fns, 0 structs | 5 effectful]
// effects: sys-exec=6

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
template <typename T> inline bool al_truthy(const T& x) { return !al_is_null(x); }
template <typename A, typename F> inline AlVal al_and(const A& a, F&& b) { return al_truthy(a) ? AlVal(b()) : AlVal(nullptr); }
inline int64_t al_fx_wrap(uint64_t u) { return static_cast<int64_t>(u << 3) >> 3; }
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
inline int64_t al_bytes_find_byte(const std::string& s, int64_t start, int64_t b) {
  if (start < 0 || static_cast<std::size_t>(start) >= s.size()) return -1;
  const auto pos = s.find(static_cast<char>(b & 255), static_cast<std::size_t>(start));
  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);
}
inline std::string al_read_file(const std::string&) { return {}; }
inline AlVal al_write_file(const std::string&, const std::string&) { return nullptr; }
inline std::vector<AlVal> al_sys_exec(const AlVal&, const std::string&) { return {}; }
inline std::vector<std::string> al_sys_argv() { return {}; }

/// Skip a double-quoted string literal in Swift/Kotlin source, handling backslash escapes.
// local
[[nodiscard]] int64_t xar_st_sk_skip_str(std::string s, int64_t i, int64_t n) {
  if (i >= n) {
    return int64_t{-1};
  } else if (al_at(s, i) == int64_t{92}) {
    return xar_st_sk_skip_str(s, al_fx_add(i, int64_t{2}), n);
  } else if (al_at(s, i) == int64_t{34}) {
    return al_fx_add(i, int64_t{1});
  } else {
    return xar_st_sk_skip_str(s, al_fx_add(i, int64_t{1}), n);
  }
}

/// Skip a backtick-quoted Swift/Kotlin identifier, returning -1 if unterminated.
// local
[[nodiscard]] int64_t xar_st_sk_skip_bt(std::string s, int64_t i, int64_t n) {
  if (i >= n) {
    return int64_t{-1};
  } else if (al_at(s, i) == int64_t{96}) {
    return al_fx_add(i, int64_t{1});
  } else if (al_at(s, i) == int64_t{10}) {
    return int64_t{-1};
  } else {
    return xar_st_sk_skip_bt(s, al_fx_add(i, int64_t{1}), n);
  }
}

/// Skip a nestable `/* ... */` block comment in Swift/Kotlin, returning -1 if unterminated.
// local
[[nodiscard]] int64_t xar_st_sk_skip_blk(std::string s, int64_t i, int64_t n, int64_t depth) {
  if (depth <= int64_t{0}) {
    return i;
  } else if (al_fx_add(i, int64_t{1}) >= n) {
    return int64_t{-1};
  } else if ((al_at(s, i) == int64_t{47}) && (al_at(s, al_fx_add(i, int64_t{1})) == int64_t{42})) {
    return xar_st_sk_skip_blk(s, al_fx_add(i, int64_t{2}), n, al_fx_add(depth, int64_t{1}));
  } else if ((al_at(s, i) == int64_t{42}) && (al_at(s, al_fx_add(i, int64_t{1})) == int64_t{47})) {
    return xar_st_sk_skip_blk(s, al_fx_add(i, int64_t{2}), n, al_fx_sub(depth, int64_t{1}));
  } else {
    return xar_st_sk_skip_blk(s, al_fx_add(i, int64_t{1}), n, depth);
  }
}

/// Skip a `// ...` line comment to the next newline or EOF.
// local
[[nodiscard]] int64_t xar_st_sk_skip_line(std::string s, int64_t i, int64_t n) {
  const auto nl = al_bytes_find_byte(s, i, int64_t{10});
  if (nl < int64_t{0}) {
    return n;
  } else {
    return al_fx_add(nl, int64_t{1});
  }
}

/// Scan Swift/Kotlin source verifying balanced `()`, `[]`, `{}` delimiters outside strings, backticks, and comments.
// local
[[nodiscard]] bool xar_st_sk_bal_loop(std::string s, int64_t i, int64_t n, auto stk) {
  if (i >= n) {
    return al_is_null(stk);
  } else {
    const auto cc = al_at(s, i);
    if (cc == int64_t{0}) {
      return false;
    } else if (cc == int64_t{34}) {
      const auto nxt = xar_st_sk_skip_str(s, al_fx_add(i, int64_t{1}), n);
      if (nxt < int64_t{0}) {
        return false;
      } else {
        return xar_st_sk_bal_loop(s, nxt, n, stk);
      }
    } else if (cc == int64_t{96}) {
      const auto nxt = xar_st_sk_skip_bt(s, al_fx_add(i, int64_t{1}), n);
      if (nxt < int64_t{0}) {
        return false;
      } else {
        return xar_st_sk_bal_loop(s, nxt, n, stk);
      }
    } else if ((cc == int64_t{47}) &&
      (al_fx_add(i, int64_t{1}) < n) &&
      (al_at(s, al_fx_add(i, int64_t{1})) == int64_t{47})) {
      return xar_st_sk_bal_loop(s, xar_st_sk_skip_line(s, al_fx_add(i, int64_t{2}), n), n, stk);
    } else if ((cc == int64_t{47}) &&
      (al_fx_add(i, int64_t{1}) < n) &&
      (al_at(s, al_fx_add(i, int64_t{1})) == int64_t{42})) {
      const auto nxt = xar_st_sk_skip_blk(s, al_fx_add(i, int64_t{2}), n, int64_t{1});
      if (nxt < int64_t{0}) {
        return false;
      } else {
        return xar_st_sk_bal_loop(s, nxt, n, stk);
      }
    } else if ((cc == int64_t{40}) || (cc == int64_t{91}) || (cc == int64_t{123})) {
      return xar_st_sk_bal_loop(s, al_fx_add(i, int64_t{1}), n, al_cons(cc, stk));
    } else if (cc == int64_t{41}) {
      if (al_is_pair(stk) && (al_head(stk) == int64_t{40})) {
        return xar_st_sk_bal_loop(s, al_fx_add(i, int64_t{1}), n, al_tail(stk));
      } else {
        return false;
      }
    } else if (cc == int64_t{93}) {
      if (al_is_pair(stk) && (al_head(stk) == int64_t{91})) {
        return xar_st_sk_bal_loop(s, al_fx_add(i, int64_t{1}), n, al_tail(stk));
      } else {
        return false;
      }
    } else if (cc == int64_t{125}) {
      if (al_is_pair(stk) && (al_head(stk) == int64_t{123})) {
        return xar_st_sk_bal_loop(s, al_fx_add(i, int64_t{1}), n, al_tail(stk));
      } else {
        return false;
      }
    } else {
      return xar_st_sk_bal_loop(s, al_fx_add(i, int64_t{1}), n, stk);
    }
  }
}

/// Verify that rendered Swift or Kotlin source has balanced delimiters and zero NUL bytes.
[[nodiscard]] bool xar_st_sk_balanced_p(std::string s) {
  return ((al_len(s) > int64_t{0}) && xar_st_sk_bal_loop(s, int64_t{0}, al_len(s), nullptr));
}

/// Build a standalone compile-clean Alien fixture suitable for external `swiftc -parse` and `kotlinc` verification.
// local
[[nodiscard]] std::string xar_st_sk_standalone_src() {
  return al_cat(";; Counter state struct.\n", "(struct State (count i64))\n", ";; Recursive tree ADT.\n", "(data Tree (Leaf (v i64)) (Node (l Tree) (r Tree)))\n", ";; Generic option ADT.\n", "(data (Option a) (None) (Some (val a)))\n", "(type PosI64 (i64 n (> n 0)))\n", "(type NoSlash (str s (not (equal s \"/*\"))))\n", "(type OptUnion (? (or str i64)))\n", ";; Start the counter at zero.\n", "(def init () -> State (make-State 0))\n", ";; Private helper with refinement and let*.\n", "(def- bump ((s State) (delta i64 (>= delta 0))) -> (i64 (>= result 0))\n", "  (let* ((c (State-count s))\n", "         (f (lambda ((x i64)) -> i64 (+ x delta))))\n", "    (funcall f c)))\n", ";; ADT match with :when guard.\n", "(def unwrap-pos ((o (Option i64)) (fallback i64)) -> i64\n", "  (match o\n", "    (None fallback)\n", "    ((Some v) :when (> v 0) v)\n", "    ((Some _) fallback)))\n", ";; Simple unguarded ADT match.\n", "(def tree-sum ((tr Tree)) -> i64\n", "  (match tr\n", "    ((Leaf v) v)\n", "    ((Node l r) (+ (tree-sum l) (tree-sum r)))))\n", ";; Cond, effects, bool params, wildcard params, and keyword identifiers.\n", "(def classify ((default i64) (in i64) (val i64) (when i64) (flag bool) (_ i64)) -> str !io\n", "  (progn\n", "    (print \"$100\")\n", "    (if flag\n", "      \"flag\"\n", "      (cond\n", "        ((let ((y default)) (< y in)) \"lo\")\n", "        ((= val when) \"eq\")\n", "        (t \"hi\")))))\n", "(def collections ((xs (vec i64)) (m (map str i64)) (p (tuple str i64))) -> (? i64)\n", "  (if (> (len xs) 0)\n", "    (get-or m (car p) 0)\n", "    nil))\n");
}

/// Build the extended regression fixture covering nested sub-patterns, partial ADT match, quasiquote, recv-match, and bare top-level forms.
// local
[[nodiscard]] std::string xar_st_sk_edge_src() {
  return al_cat("(struct State (count i64))\n", "(data (Option a) (None) (Some (val a)))\n", "(type RegPid (? (pid (list (or str i64)))))\n", "(def nested-match ((o (Option i64))) -> str\n", "  (match o\n", "    ((Some 0) \"zero\")\n", "    ((Some (or 1 2)) \"small\")\n", "    ((Some _) \"other\")\n", "    (None \"none\")))\n", "(def partial-match ((o (Option i64))) -> i64\n", "  (match o\n", "    ((Some v) v)))\n", "(def qq-demo (x) `(a ,x))\n", "(def actor-wait () !actors (recv-match (nil 0) (x x) (after 10 -1)))\n", "(def helpers ((s State) (tag sym) (pr (pair i64 i64)))\n", "  (let* ((s2 (State-with-count s 9))\n", "         (ok (State-p s2))\n", "         (c (case tag ((a b) 1) (else 2))))\n", "    (match pr\n", "      ((cons h tail) (+ h (+ tail c)))\n", "      (_ (if ok 1 0)))))\n", "(print \"top\")\n");
}

/// Build the mobile UI fixture modeled on `examples/touch/counter.aln`.
// local
[[nodiscard]] std::string xar_st_sk_touch_src() {
  return al_cat("(struct State (count i64))\n", ";; Start the counter at zero on a fresh app instance.\n", "(def init () -> State (make-State 0))\n", ";; Increment only on the counter button's committed tap binding.\n", "(def update ((s State) (ev Event))\n", "  (cons (if (= (ev-handler-id ev) 1) (make-State (+ (State-count s) 1)) s) nil))\n", ";; Keep widget identities stable.\n", "(def view ((s State))\n", "  (let ((st (make-style -1 -1 0 536870911 0 536870911 16 16 16 16 16 0 1 -1 3 0 255))\n", "        (button-style (make-style 1536 704 0 536870911 0 536870911 0 0 0 0 0 0 0 -1 0 0 255)))\n", "    (v-vstack 1 st\n", "      (vec (v-text 2 (default-style) (str-cat \"Count: \" (int->str (State-count s))))\n", "           (v-button 3 button-style \"Increment\" 1)))))\n");
}

/// Build the regression fixture covering H1-H3, M6-M8, and L1 across Swift and Kotlin.
// local
[[nodiscard]] std::string xar_st_sk_regress_src() {
  return al_cat("(struct Pt (x i64) (y i64))\n", "(data (Res a) (Ok (v a)) (Err (v a)))\n", "(module m\n", "  (data Color (Red) (Blue))\n", "  (extern-c c-add \"c_add\" ((a i64)) -> i64)\n", "  (export-c \"al_add\" c-add ((a i64)) -> i64))\n", "(def pair-guard ((p (pair i64 i64))) -> i64\n", "  (match p ((cons a b) :when (> a b) a) (_ 0)))\n", "(def pt-guard ((pt Pt)) -> i64\n", "  (match pt ((Pt x y) :when (or (> x 0) (> y 0)) (+ x y)) (_ 0)))\n", "(def unwrap-or ((x (Res i64))) -> i64\n", "  (match x ((or (Ok v) (Err v)) v)))\n", "(def unwrap-or-pos ((x (Res i64))) -> i64\n", "  (match x ((or (Ok v) (Err v)) :when (> v 0) v) (_ 0)))\n", "(def greet ((flag bool)) -> str\n", "  (cat (if flag \"yes\" \"no\") \"!\"))\n", "(def str-lens ((s str) (arr (vec i64))) -> i64\n", "  (let ((s2 (cat s \"!\"))\n", "        (t2 (sub s 0 1))\n", "        (n2 (str (len arr))))\n", "    (+ (len s) (len s2) (len t2) (len n2) (len (string-downcase s)))))\n", "(def mut-demo ((n i64)) -> i64\n", "  (let ((acc 0) (step 1))\n", "    (let* ((i 0) (k 2))\n", "      (while (< i n)\n", "        (setq acc (+ acc step))\n", "        (setq i (+ i 1)))\n", "      (+ acc k))))\n", "(def color-code ((c m/Color)) -> i64\n", "  (match c (m/Red 1) (m/Blue 2)))\n", "(def drop-rest ((_ i64) &rest (_ (list str))) -> i64 0)\n", "(def packed-nums () -> (list i64)\n", "  (vec 10000 20000 30000 40000 50000 60000 70000 80000 90000 100000 110000 120000 130000 140000))\n", "(def opt-vec-rec ((x (? (vec (record (:a i64)))))) -> (? (vec (record (:a i64)))) x)\n", "(def opt-map-sym ((x (? (map (or 'a 'b) i64)))) -> (? (map (or 'a 'b) i64)) x)\n", "(def opt-fn-rec ((x (? (fn ((record (:a i64))) i64)))) -> (? (fn ((record (:a i64))) i64)) x)\n", "(def opt-vec-len ((x (? (vec (record (:a i64)) 3)))) -> (? (vec (record (:a i64)) 3)) x)\n", "(def opt-vec-fn ((x (? (vec (fn (i64) i64))))) -> (? (vec (fn (i64) i64))) x)\n", "(def opt-fn-ret-opt ((x (? (fn (i64) (? i64))))) -> (? (fn (i64) (? i64))) x)\n", "(def opt-fn-ret-opt-fn ((x (? (fn (i64) (? (fn (i64) i64)))))) -> (? (fn (i64) (? (fn (i64) i64)))) x)\n", "(def opt-vec-sym-glob ((x (? (vec (or '|opt/*/bin| '|/*/*/| '|/**/*/|))))) -> (? (vec (or '|opt/*/bin| '|/*/*/| '|/**/*/|))) x)\n", "(def prec-neg-diff ((a i64) (b i64) (c i64) (d i64)) -> i64 (- (- (+ a b) (+ c d))))\n", "(def prec-not-eq ((a i64) (b i64) (c i64) (d i64)) -> bool (not (= (+ a b) (+ c d))))\n", "(def prec-str-diff ((a i64) (b i64) (c i64) (d i64)) -> str (str (- (+ a b) (+ c d))))\n", "(def prec-cond-if ((a (? i64)) (x (? i64)) (y (? i64))) -> i64 (if (if a x y) 1 2))\n", "(def prec-cat-null ((s str) (x (? i64))) -> str (cat s (null x)))\n", "(def prec-str-paren ((a (? i64)) (b (? i64))) -> i64 (if (equal (if a \"(a\" \"b\") (if b \"c\" \")\")) 1 2))\n");
}

/// Verify Swift H1/H2/M7/M8/L1 and nested optional regressions against the rendered regression fixture.
// local
[[nodiscard]] bool xar_st_swift_regress_ok(std::string s) {
  return (xar_st_sk_balanced_p(s) &&
    al_truthy(xar_has_all(
      s,
      "if __match.0 > __match.1 {",
      "if __match is Pt && (__match.x > 0 || __match.y > 0) {",
      "case .ok(let v), .err(let v):\n        return v",
      "case .ok(let v) where v > 0, .err(let v) where v > 0:",
      "var acc = 0",
      "let step = 1",
      "var i = 0",
      "let k = 2",
      "    // !caps: !ffi\n    // extern-c:",
      "    // export-c:",
      "func dropRest(_: Int64, _: String...) -> Int64",
      "func optVecRec(_ x: [[AnyHashable: Any] /* record {:a: Int64} */]?) -> [[AnyHashable: Any] /* record {:a: Int64} */]?",
      "func optMapSym(_ x: [String /* 'a | 'b */: Int64]?) -> [String /* 'a | 'b */: Int64]?",
      "func optFnRec(_ x: (([AnyHashable: Any] /* record {:a: Int64} */) -> Int64)?) -> (([AnyHashable: Any] /* record {:a: Int64} */) -> Int64)?",
      "func optVecLen(_ x: [[AnyHashable: Any] /* record {:a: Int64} */]? /* len=3 */) -> [[AnyHashable: Any] /* record {:a: Int64} */]? /* len=3 */",
      "func optVecFn(_ x: [(Int64) -> Int64]?) -> [(Int64) -> Int64]?",
      "func optFnRetOpt(_ x: ((Int64) -> Int64?)?) -> ((Int64) -> Int64?)?",
      "func optFnRetOptFn(_ x: ((Int64) -> ((Int64) -> Int64)?)?) -> ((Int64) -> ((Int64) -> Int64)?)?",
      "func optVecSymGlob(_ x: [String /* 'opt/ * /bin | '/ * / * / | '/ ** / * / */]?) -> [String /* 'opt/ * /bin | '/ * / * / | '/ ** / * / */]?",
      "return -((a + b) - (c + d))",
      "return !((a + b) == (c + d))",
      "return s + (x == nil)"
    )) &&
    (!(al_truthy(xar_str_contains_p(s, "return -(a + b) - (c + d)")))) &&
    (!(al_truthy(xar_str_contains_p(s, "return !(a + b) == (c + d)")))) &&
    (!(al_truthy(xar_str_contains_p(s, "return s + x == nil")))) &&
    (!(al_truthy(xar_str_contains_p(s, "if a > b {")))) &&
    (!(al_truthy(xar_str_contains_p(s, "let v2")))) &&
    (!(al_truthy(xar_str_contains_p(s, "fatalError(\"non-exhaustive\")")))) &&
    (!(al_truthy(xar_str_contains_p(s, "_ _:")))) &&
    (!(al_truthy(xar_str_contains_p(s, "[String? /* 'a | 'b */: Int64]")))) &&
    (!(al_truthy(xar_str_contains_p(s, "opt/ */bin")))));
}

/// Verify Kotlin H2/H3/M6/M7/M8 and nested optional regressions against the rendered regression fixture.
// local
[[nodiscard]] bool xar_st_kotlin_regress_ok(std::string s) {
  return (xar_st_sk_balanced_p(s) &&
    al_truthy(xar_has_all(
      s,
      "is Res.Ok -> {\n            val v = x.v\n            return v",
      "is Res.Err -> {\n            val v = x.v\n            return v",
      "x is Res.Ok && x.v > 0L -> {",
      "x is Res.Err && x.v > 0L -> {",
      "(if (flag) \"yes\" else \"no\") + \"!\"",
      "arr.size",
      "s.length",
      "s2.length",
      "t2.length",
      "n2.length",
      "stringDowncase(s).length",
      "var acc = 0L",
      "val step = 1L",
      "var i = 0L",
      "val k = 2L",
      "    // !caps: !ffi\n    // extern-c:",
      "    // export-c:",
      "listOf(\n        10000L, 20000L, 30000L, 40000L, 50000L, 60000L, 70000L, 80000L, 90000L,\n        100000L, 110000L, 120000L, 130000L, 140000L\n    )",
      "fun optVecRec(x: List<Map<Any, Any?> /* record {:a: Long} */>?): List<Map<Any, Any?> /* record {:a: Long} */>?",
      "fun optMapSym(x: Map<String /* 'a | 'b */, Long>?): Map<String /* 'a | 'b */, Long>?",
      "fun optFnRec(x: ((Map<Any, Any?> /* record {:a: Long} */) -> Long)?): ((Map<Any, Any?> /* record {:a: Long} */) -> Long)?",
      "fun optVecLen(x: List<Map<Any, Any?> /* record {:a: Long} */>? /* len=3 */): List<Map<Any, Any?> /* record {:a: Long} */>? /* len=3 */",
      "fun optVecFn(x: List<(Long) -> Long>?): List<(Long) -> Long>?",
      "fun optFnRetOpt(x: ((Long) -> Long?)?): ((Long) -> Long?)?",
      "fun optFnRetOptFn(x: ((Long) -> ((Long) -> Long)?)?): ((Long) -> ((Long) -> Long)?)?",
      "fun optVecSymGlob(x: List<String /* 'opt/ * /bin | '/ * / * / | '/ ** / * / */>?): List<String /* 'opt/ * /bin | '/ * / * / | '/ ** / * / */>?",
      "return -((a + b) - (c + d))",
      "return !((a + b) == (c + d))",
      "return ((a + b) - (c + d)).toString()",
      "if ((if (a != null) x else y) != null) {",
      "if ((if (a != null) \"(a\" else \"b\") == (if (b != null) \"c\" else \")\")) {"
    )) &&
    (!(al_truthy(xar_str_contains_p(s, "return -(a + b) - (c + d)")))) &&
    (!(al_truthy(xar_str_contains_p(s, "return !(a + b) == (c + d)")))) &&
    (!(al_truthy(xar_str_contains_p(s, "return (a + b) - (c + d).toString()")))) &&
    (!(al_truthy(xar_str_contains_p(s, "if (if (a != null) x else y != null)")))) &&
    (!(al_truthy(xar_str_contains_p(
      s,
      "if (if (a != null) \"(a\" else \"b\") == (if (b != null) \"c\" else \")\")"
    )))) &&
    al_equal(xar_wrap_recv("(a + b) - (c + d)"), "((a + b) - (c + d))") &&
    al_equal(xar_wrap_recv("[1] + [2]"), "([1] + [2])") &&
    al_equal(xar_go_wrap_recv("(a + b) - (c + d)"), "((a + b) - (c + d))") &&
    al_equal(xar_cpp_wrap_recv("(a + b) - (c + d)"), "((a + b) - (c + d))") &&
    al_equal(xar_t21_pat_binders(
      sexp(
        al_sym("record"),
        sexp(al_sym(":s")),
        sexp(al_sym(":t"), al_sym(":opt"), al_sym("u"), "fb")
      ),
      nullptr
    ), sexp(al_sym("u"), al_sym("s"))) &&
    (!(al_truthy(xar_str_contains_p(s, "10000L,\n        20000L,")))) &&
    (!(al_truthy(xar_str_contains_p(s, "s.size")))) &&
    (!(al_truthy(xar_str_contains_p(s, "s2.size")))) &&
    (!(al_truthy(xar_str_contains_p(s, "error(\"non-exhaustive\")")))) &&
    (!(al_truthy(xar_str_contains_p(s, "Map<String? /* 'a | 'b */, Long>")))) &&
    (!(al_truthy(xar_str_contains_p(s, "opt/ */bin")))));
}

/// Optional external `swiftc -parse` check; emits `[SKIP]` when `swiftc` is unavailable.
// local
// effects: (!io !fs !exec)
[[nodiscard]] bool xar_st_swift_tool_check(auto td, std::string code) {
  const auto swb = xar_which_cached("swiftc", td);
  if (al_equal(swb, "")) {
    (void)(xar_skip("swiftc", "swift syntax check", al_cat(td, "/x")));
    return true;
  } else {
    const auto p = xar_path_join(td, "st_check.swift");
    [[maybe_unused]] const auto _w = al_write_file(p, code);
    const auto r = al_sys_exec(al_list(swb, "-parse", p), "");
    (void)(xar_safe_unlink(p));
    return (al_head(r) == int64_t{0});
  }
}

/// Optional external `kotlinc` check on the standalone fixture; emits `[SKIP]` when `kotlinc` is unavailable.
// local
// effects: (!io !fs !exec)
[[nodiscard]] bool xar_st_kotlin_tool_check(auto td, std::string code) {
  const auto ktb = xar_which_cached("kotlinc", td);
  if (al_equal(ktb, "")) {
    (void)(xar_skip("kotlinc", "kotlin syntax check", al_cat(td, "/x")));
    return true;
  } else {
    const auto p = xar_path_join(td, "st_check.kt");
    const auto jar = xar_path_join(td, "st_check.jar");
    [[maybe_unused]] const auto _w = al_write_file(p, code);
    const auto r = al_sys_exec(al_list(ktb, p, "-d", jar), "");
    (void)(xar_safe_unlink(p));
    (void)(xar_safe_unlink(jar));
    return (al_head(r) == int64_t{0});
  }
}

/// Self-test case 50: Swift renderer (`--lang swift`) core language, regressions (H1-H5/M1-M9), mobile UI, `--annotate`, determinism, and balanced syntax.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_swift(auto td) {
  const auto csrc = xar_st_sk_standalone_src();
  const auto esrc = xar_st_sk_edge_src();
  const auto msrc = xar_st_sk_touch_src();
  const auto rsrc = xar_st_sk_regress_src();
  const auto cp = xar_parse_lisp(csrc);
  const auto ep = xar_parse_lisp(esrc);
  const auto mp = xar_parse_lisp(msrc);
  const auto rp = xar_parse_lisp(rsrc);
  if (al_is_null(al_head(cp)) ||
    al_is_null(al_head(ep)) ||
    al_is_null(al_head(mp)) ||
    al_is_null(al_head(rp))) {
    return xar_st_report("swift-renderer", nullptr, "self-test source parse error");
  } else {
    const auto [sw1, _d1, _s1, _e1, _l1] = xar_render_program_src(csrc, al_tail(cp), "swift", nullptr);
    const auto [sw2, _d2, _s2, _e2, _l2] = xar_render_program_src(csrc, al_tail(cp), "swift", nullptr);
    const auto [sw_ann, _d3, _s3, _e3, _l3] = xar_render_program_src(csrc, al_tail(cp), "swift", true);
    const auto [sw_edge, _d4, _s4, _e4, _l4] = xar_render_program_src(esrc, al_tail(ep), "swift", nullptr);
    const auto [sw_mob, _d5, _s5, _e5, _l5] = xar_render_program_src(msrc, al_tail(mp), "swift", nullptr);
    const auto [sw_reg, _d6, _s6, _e6, _l6] = xar_render_program_src(rsrc, al_tail(rp), "swift", nullptr);
    const auto det = al_equal(sw1, sw2);
    const auto bal = (xar_st_sk_balanced_p(sw1) &&
      xar_st_sk_balanced_p(sw_ann) &&
      xar_st_sk_balanced_p(sw_edge) &&
      xar_st_sk_balanced_p(sw_mob));
    const auto core_ok = al_and(
      xar_has_all(
        sw1,
        "// Generated by alien-render --lang swift",
        "/// Counter state struct.",
        "struct State {",
        "let count: Int64",
        "indirect enum Tree {",
        "case leaf(Int64)",
        "case node(Tree, Tree)",
        "enum Option<A> {",
        "case none",
        "case some(A)",
        "typealias PosI64 = Int64 /* refine n: (> n 0) */",
        "typealias OptUnion = Any? /* String | Int64 */",
        "func `init`() -> State {",
        "return State(count: 0)",
        "private func bump(_ s: State, _ delta: Int64) -> Int64 {",
        "precondition(delta >= 0, \"requires contract failed\")",
        "precondition(result >= 0, \"ensures contract failed\")",
        "switch o {",
        "case .none:",
        "case .some(let v) where v > 0:",
        "if flag {",
        "if ({\n",
        "// !caps: !io",
        "_ `default`: Int64, _ `in`: Int64",
        "_: Int64",
        "[Int64]",
        "[String: Int64]",
        "(String, Int64)",
        "-> Int64?"
      ),
      [&]() -> AlVal {
        return (!(al_truthy(xar_str_contains_p(sw1, "_ _:"))));
      }
    );
    const auto edge_ok = xar_has_all(
      sw_edge,
      "typealias RegPid = Any? /* pid<[Any]> */",
      "if case Option.some(let _p0) = __match { return _p0 == 0 }",
      "(_p0 == 1 || _p0 == 2)",
      "default:\n        fatalError(\"non-exhaustive\")",
      "[\"a\", x]",
      "State(count: 9)",
      "(s2 is State)",
      "case \"a\", \"b\":"
    );
    const auto reg_ok = xar_st_swift_regress_ok(sw_reg);
    const auto ann_ok = xar_str_contains_p(sw_ann, "// Alien: (struct state (count i64))");
    const auto mob_ok = xar_has_all(
      sw_mob,
      "struct State {",
      "func `init`() -> State {",
      "func update(_ s: State, _ ev: Event) -> Any?",
      "State(count: 0)",
      "State(count: s.count + 1)",
      "evHandlerId(ev) == 1",
      "vVstack(",
      "\"Count: \" + String(s.count)",
      "vButton(3, buttonStyle, \"Increment\", 1)"
    );
    const auto tool_ok = (xar_st_swift_tool_check(td, sw1) && xar_st_swift_tool_check(td, sw_edge));
    const auto ok = al_and(
      det,
      [&]() -> AlVal {
        return al_and(
          bal,
          [&]() -> AlVal {
            return al_and(
              core_ok,
              [&]() -> AlVal {
                return al_and(
                  edge_ok,
                  [&]() -> AlVal {
                    return al_and(
                      reg_ok,
                      [&]() -> AlVal {
                        return al_and(
                          ann_ok,
                          [&]() -> AlVal {
                            return al_and(mob_ok, [&]() -> AlVal { return tool_ok; });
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
    return xar_st_report(
      "swift-renderer",
      ok,
      [&]() -> AlVal {
        if (al_truthy(ok)) {
          return "swift struct/indirect-enum/switch-where/nested-pat/let/cond/lambda/private/effects/refinements/keywords/annotate/mobile-UI/regressions balanced and deterministic";
        } else {
          return xar_st_m_flags(
            "det"(det),
            "bal"(bal),
            "core"(core_ok),
            "edge"(edge_ok),
            "reg"(reg_ok),
            "ann"(ann_ok),
            "mob"(mob_ok),
            "tool"(tool_ok)
          );
        }
      }()
    );
  }
}

/// Verify standalone alien-render --out rejects symlinks, input aliasing, and directories without clobbering targets.
// local
// effects: (!io !fs !exec)
[[nodiscard]] bool xar_st_out_guard_ok(auto td) {
  const auto src_p = xar_path_join(td, "og_src.aln");
  const auto tgt_p = xar_path_join(td, "og_tgt.txt");
  const auto sym_p = xar_path_join(td, "og_sym.out");
  [[maybe_unused]] const auto _w1 = al_write_file(src_p, "(def f ((x i64)) -> i64 (+ x 1))\n");
  [[maybe_unused]] const auto _w2 = al_write_file(tgt_p, "KEEP");
  [[maybe_unused]] const auto _ln = al_sys_exec(al_list("/bin/ln", "-s", tgt_p, sym_p), "");
  const auto self_bin = al_head(al_sys_argv());
  const auto r_sym = al_sys_exec(al_list(
    "/bin/sh",
    "-c",
    "exec -- \"$@\"",
    "_",
    self_bin,
    "--file",
    src_p,
    "--lang",
    "py",
    "--out",
    sym_p
  ), "");
  const auto r_ali = al_sys_exec(al_list(
    "/bin/sh",
    "-c",
    "exec -- \"$@\"",
    "_",
    self_bin,
    "--file",
    src_p,
    "--lang",
    "py",
    "--out",
    src_p
  ), "");
  const auto r_dir = al_sys_exec(al_list(
    "/bin/sh",
    "-c",
    "exec -- \"$@\"",
    "_",
    self_bin,
    "--file",
    src_p,
    "--lang",
    "py",
    "--out",
    td
  ), "");
  const auto ok = al_and(
    (!(al_head(r_sym) == int64_t{0})),
    [&]() -> AlVal {
      return al_and(
        al_equal(al_read_file(tgt_p), "KEEP"),
        [&]() -> AlVal {
          return al_and(
            (!(al_head(r_ali) == int64_t{0})),
            [&]() -> AlVal {
              return al_and(
                xar_str_contains_p(al_read_file(src_p), "(def f"),
                [&]() -> AlVal {
                  return (!(al_head(r_dir) == int64_t{0}));
                }
              );
            }
          );
        }
      );
    }
  );
  (void)(xar_safe_unlink(sym_p));
  (void)(xar_safe_unlink(tgt_p));
  (void)(xar_safe_unlink(src_p));
  return al_truthy(ok);
}

/// Self-test case 51: Kotlin renderer (`--lang kotlin` / `kt`) core language, regressions (H2-H5/M2-M9), mobile UI, `--annotate`, determinism, and balanced syntax.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_kotlin(auto td) {
  const auto csrc = xar_st_sk_standalone_src();
  const auto esrc = xar_st_sk_edge_src();
  const auto msrc = xar_st_sk_touch_src();
  const auto rsrc = xar_st_sk_regress_src();
  const auto cp = xar_parse_lisp(csrc);
  const auto ep = xar_parse_lisp(esrc);
  const auto mp = xar_parse_lisp(msrc);
  const auto rp = xar_parse_lisp(rsrc);
  if (al_is_null(al_head(cp)) ||
    al_is_null(al_head(ep)) ||
    al_is_null(al_head(mp)) ||
    al_is_null(al_head(rp))) {
    return xar_st_report("kotlin-renderer", nullptr, "self-test source parse error");
  } else {
    const auto [kt1, _d1, _s1, _e1, _l1] = xar_render_program_src(csrc, al_tail(cp), "kotlin", nullptr);
    const auto [kt2, _d2, _s2, _e2, _l2] = xar_render_program_src(csrc, al_tail(cp), "kotlin", nullptr);
    const auto [kt_ann, _d3, _s3, _e3, _l3] = xar_render_program_src(csrc, al_tail(cp), "kotlin", true);
    const auto [kt_edge, _d4, _s4, _e4, _l4] = xar_render_program_src(esrc, al_tail(ep), "kotlin", nullptr);
    const auto [kt_mob, _d5, _s5, _e5, _l5] = xar_render_program_src(msrc, al_tail(mp), "kotlin", nullptr);
    const auto [kt_reg, _d6, _s6, _e6, _l6] = xar_render_program_src(rsrc, al_tail(rp), "kotlin", nullptr);
    const auto det = al_equal(kt1, kt2);
    const auto bal = (xar_st_sk_balanced_p(kt1) &&
      xar_st_sk_balanced_p(kt_ann) &&
      xar_st_sk_balanced_p(kt_edge) &&
      xar_st_sk_balanced_p(kt_mob));
    const auto core_ok = xar_has_all(
      kt1,
      "// Generated by alien-render --lang kotlin",
      "// Counter state struct.",
      "data class State(val count: Long)",
      "sealed interface Tree {",
      "data class Leaf(val v: Long) : Tree",
      "data class Node(val l: Tree, val r: Tree) : Tree",
      "sealed interface Option<out A> {",
      "data object None : Option<Nothing>",
      "data class Some<out A>(val `val`: A) : Option<A>",
      "typealias PosI64 = Long /* refine n: (> n 0) */",
      "typealias OptUnion = Any? /* String | Long */",
      "fun init(): State {",
      "return State(0L)",
      "private fun bump(s: State, delta: Long): Long {",
      "require(delta >= 0L) { \"requires contract failed\" }",
      "check(result >= 0L) { \"ensures contract failed\" }",
      "when (tr) {",
      "is Tree.Leaf -> {",
      "is Tree.Node -> {",
      "o is Option.Some && o.`val` > 0L -> {",
      "if (flag) {",
      "// !caps: !io",
      "println(\"\\$100\")",
      "`in`: Long, `val`: Long, `when`: Long, flag: Boolean, _unused: Long",
      "xs.size > 0L",
      "List<Long>",
      "Map<String, Long>",
      "Pair<String, Long>",
      "): Long?"
    );
    const auto edge_ok = xar_has_all(
      kt_edge,
      "typealias RegPid = Any? /* pid<List<Any?>> */",
      "o is Option.Some && o.`val` == 0L -> {",
      "o is Option.Some && (o.`val` == 1L || o.`val` == 2L) -> {",
      "else -> {\n            error(\"non-exhaustive\")",
      "listOf(\"a\", x)",
      "private fun alInit",
      "s.copy(count = 9L)",
      "(s2 is State)",
      "\"a\", \"b\" -> {"
    );
    const auto reg_ok = xar_st_kotlin_regress_ok(kt_reg);
    const auto ann_ok = xar_str_contains_p(kt_ann, "// Alien: (struct state (count i64))");
    const auto mob_ok = al_and(
      xar_has_all(
        kt_mob,
        "data class State(val count: Long)",
        "fun init(): State {",
        "State(0L)",
        "State(s.count + 1L)",
        "Pair(if (evHandlerId(ev) == 1L) State(s.count + 1L) else s, null)",
        "makeStyle(\n        -1L, -1L, 0L, 536870911L, 0L, 536870911L, 16L, 16L, 16L, 16L, 16L, 0L, 1L,\n        -1L, 3L, 0L, 255L\n    )",
        "makeStyle(\n        1536L, 704L, 0L, 536870911L, 0L, 536870911L, 0L, 0L, 0L, 0L, 0L, 0L, 0L,\n        -1L, 0L, 0L, 255L\n    )",
        "vVstack(\n        1L,\n        st,\n        listOf(\n",
        "\"Count: \" + s.count.toString()",
        "vButton(3L, buttonStyle, \"Increment\", 1L)"
      ),
      [&]() -> AlVal {
        return (!(al_truthy(xar_str_contains_p(kt_mob, "-1L,\n        -1L,"))));
      }
    );
    const auto tool_ok = xar_st_kotlin_tool_check(td, kt1);
    const auto out_ok = xar_st_out_guard_ok(td);
    const auto ok = al_and(
      det,
      [&]() -> AlVal {
        return al_and(
          bal,
          [&]() -> AlVal {
            return al_and(
              core_ok,
              [&]() -> AlVal {
                return al_and(
                  edge_ok,
                  [&]() -> AlVal {
                    return al_and(
                      reg_ok,
                      [&]() -> AlVal {
                        return al_and(
                          ann_ok,
                          [&]() -> AlVal {
                            return al_and(
                              mob_ok,
                              [&]() -> AlVal {
                                return al_and(tool_ok, [&]() -> AlVal { return out_ok; });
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
    return xar_st_report(
      "kotlin-renderer",
      ok,
      [&]() -> AlVal {
        if (al_truthy(ok)) {
          return "kotlin data-class/sealed-interface/when/nested-pat/val/lambda/private/effects/refinements/keywords/dollar-escape/annotate/mobile-UI/regressions balanced and deterministic";
        } else {
          return xar_st_m_flags(
            "det"(det),
            "bal"(bal),
            "core"(core_ok),
            "edge"(edge_ok),
            "reg"(reg_ok),
            "ann"(ann_ok),
            "mob"(mob_ok),
            "tool"(tool_ok),
            "out"(out_ok)
          );
        }
      }()
    );
  }
}


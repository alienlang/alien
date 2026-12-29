// [Alien pure view (cpp) | 19 fns, 1 structs | 12 effectful]
// effects: sys-exec=4, xa-jit-call=1, spawn=1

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
static_assert(sizeof(std::size_t) >= 8, "Alien C++20 render prelude requires a 64-bit target");
struct AlSym {
  std::string name;
  bool operator==(const AlSym&) const = default;
};
template <> struct std::hash<AlSym> {
  std::size_t operator()(const AlSym& s) const noexcept { return std::hash<std::string>{}(s.name); }
};

template <typename M = void>
struct AlPid {
  int64_t id{};
  AlPid() = default;
  AlPid(int64_t v) : id(v) {}
  template <typename U, std::enable_if_t<!std::is_same_v<U, M> && (std::is_void_v<U> || std::is_void_v<M>), int> = 0>
  AlPid(const AlPid<U>& o) : id(o.id) {}
  operator int64_t() const { return id; }
  bool operator==(const AlPid&) const = default;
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
template <typename T> inline bool al_is_pair(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (requires { x.head; x.tail; } || requires { x.first; x.second; }) { (void)x; return true; }
  else if constexpr (requires { x.empty(); } && !std::is_same_v<D, std::string>) return !x.empty();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_pair(*x);
  else { (void)x; return false; }
}
template <typename T> inline bool al_is_vec(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (requires { x.size(); x.data(); } && !std::is_same_v<D, std::string>) { (void)x; return true; }
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_vec(*x);
  else { (void)x; return false; }
}
template <typename T> inline bool al_is_str(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, std::string_view>
                || (std::is_array_v<std::remove_reference_t<T>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<T>>>, char>)
                || std::is_same_v<D, const char*> || std::is_same_v<D, char*>) { (void)x; return true; }
  else if constexpr (requires { x.is_str(); }) return x.is_str();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_str(*x);
  else { (void)x; return false; }
}
template <typename T> inline bool al_is_int(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) { (void)x; return true; }
  else if constexpr (requires { x.is_int(); }) return x.is_int();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_int(*x);
  else { (void)x; return false; }
}
template <typename T> inline bool al_is_pid(const T& x) { return al_is_int(x); }
template <typename T> inline int64_t al_int(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) return static_cast<int64_t>(x);
  else if constexpr (std::is_floating_point_v<D>) return static_cast<int64_t>(x);
  else if constexpr (std::is_array_v<std::remove_reference_t<T>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<T>>>, char>)
    return al_int(std::string_view(x, sizeof(x) - 1));
  else if constexpr (std::is_same_v<D, const char*> || std::is_same_v<D, char*>) return al_int(std::string_view(x ? x : ""));
  else if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, std::string_view>) {
    std::size_t i = 0;
    while (i < x.size() && (x[i] == ' ' || x[i] == '\t' || x[i] == '\n' || x[i] == '\r')) ++i;
    const bool neg = i < x.size() && x[i] == '-';
    if (i < x.size() && (x[i] == '+' || x[i] == '-')) ++i;
    const uint64_t lim = neg ? 9223372036854775808ULL : 9223372036854775807ULL;
    uint64_t acc = 0;
    for (; i < x.size() && x[i] >= '0' && x[i] <= '9'; ++i) {
      const uint64_t d = static_cast<uint64_t>(x[i] - '0');
      if (acc > (lim - d) / 10) throw std::overflow_error("al_int: integer exceeds the C++20 view's 64-bit range");
      acc = acc * 10 + d;
    }
    return static_cast<int64_t>(neg ? 0ULL - acc : acc);
  }
  else if constexpr (std::is_same_v<D, AlVal>) return x.is_str() ? al_int(x.sv) : static_cast<int64_t>(x);
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_int(*x) : 0;
  else { (void)x; return 0; }
}
template <typename T> inline std::string al_str(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_same_v<D, std::nullptr_t>) { (void)x; return "nil"; }
  else if constexpr (std::is_same_v<D, std::string>) return x;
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
  if constexpr (std::is_array_v<std::remove_reference_t<C>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<C>>>, char>)
    return al_at(std::string_view(c, sizeof(c) - 1), raw);
  else if constexpr (std::is_same_v<D, const char*> || std::is_same_v<D, char*>)
    return al_at(std::string_view(c ? c : ""), raw);
  else if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, std::string_view>) {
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
  if constexpr (std::is_array_v<std::remove_reference_t<C>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<C>>>, char>)
    return al_sub(std::string(c, sizeof(c) - 1), lo0, hi0);
  else if constexpr (std::is_same_v<D, const char*> || std::is_same_v<D, char*>)
    return al_sub(std::string(c ? c : ""), lo0, hi0);
  else if constexpr (std::is_same_v<D, std::string>) {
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
[[noreturn]] inline AlVal al_big_int(const char* s) { throw std::overflow_error(std::string("Alien integer literal ") + s + " exceeds the C++20 view's 64-bit range"); }
inline AlVal al_recv_timeout(const AlVal&) { return nullptr; }
inline std::string al_format_sexp(const AlVal&) { return {}; }
template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }
inline std::string al_read_file(const std::string&) { return {}; }
inline AlVal al_write_file(const std::string&, const std::string&) { return nullptr; }
inline std::vector<AlVal> al_sys_exec(const AlVal&, const std::string&) { return {}; }
inline int64_t al_sys_time_ns() { return 0; }
inline AlPid<> al_self() { return 0; }
inline AlPid<> al_make_pid(int64_t, int64_t) { return 0; }
template <typename... Args> inline AlPid<> al_spawn(Args&&...) { return 0; }
inline AlVal al_send(const AlVal&, const AlVal&) { return nullptr; }
template <typename... Args> inline AlVal al_node_listen(Args&&...) { return nullptr; }
template <typename... Args> inline AlVal al_node_connect(Args&&...) { return nullptr; }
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

/// TCP port number used for local loopback actor node communication.
using Port = int64_t;

/// Iterative AST-validator worklist item pairing a subexpression with its nesting depth.
using AstWorkItem = std::tuple<AlVal, int64_t>;

/// Explicit stack of pending `AstWorkItem` nodes for bounded AST validation.
using AstWorkStack = std::vector<AstWorkItem>;

/// Symbol-keyed map holding untrusted remote request arguments.
using PayloadMap = std::unordered_map<AlSym, AlVal>;

/// Message protocol ADT exchanged between remote JIT TCP client and sandboxed server nodes.
/// The code/payload/ans fields stay gradual any: they carry untrusted remote ASTs and sandbox results that
/// no type describes, so this file is deliberately not `--strict-types` clean. The arbitrary-precision
/// integers it also carries would now fit the exact `int` type, but the AST and result fields would not.
struct JitReq {
  JitPid reply_pid;
  Port reply_port;
  std::vector<AlVal> code;
  std::string fn_name;
  PayloadMap payload;
};

struct JitResp {
  AlSym tag;
  JitPid worker;
  AlVal ans;
};

struct JitBye {};

using JitMsg = std::variant<JitReq, JitResp, JitBye>;

/// Handle to a node speaking the JitMsg protocol, making every request and reply send statically checked.
using JitPid = AlPid<JitMsg>;

/// sys-exec reply list: the server exit code followed by its captured stdout and stderr.
using ExecResult = std::vector<AlVal /* int64_t | std::string */>;

/// Handle to the actor collecting the launched server's ExecResult.
using ExecPid = AlPid<ExecResult>;

[[nodiscard]] AlVal server_exit_error(int64_t rc, std::string err);

/// Pure 0-tag helpers
/// Pushes vector elements paired with depth d as (tuple any i64) onto the traversal stack for ast-bounded-loop.
// local
[[nodiscard]] AstWorkStack ast_push_vec(std::vector<AlVal> v, int64_t i, int64_t n, int64_t d, AstWorkStack stk) {
  if (i >= n) {
    return stk;
  } else {
    return ast_push_vec(
      v,
      al_fx_add(i, int64_t{1}),
      n,
      d,
      al_cons(std::vector<AlVal>{al_at(v, i), d}, stk)
    );
  }
}

/// Iterative worklist validator rejecting remote ASTs exceeding node budget, nesting depth, or 64 KiB strings.
// local
[[nodiscard]] bool ast_bounded_loop(AstWorkStack stk, int64_t rem, int64_t max_depth) {
  if (rem < int64_t{0}) {
    return false;
  } else if (al_list_empty(stk)) {
    return true;
  } else {
    const auto item = al_head(stk);
    const auto rest = al_tail(stk);
    const auto node = al_at_c<0>(item);
    const auto d = al_at_c<1>(item);
    if (d > max_depth) {
      return false;
    } else if (al_is_pair(node)) {
      return ast_bounded_loop(
        al_cons(std::vector<AlVal>{al_head(node), al_fx_add(d, int64_t{1})}, al_cons(std::vector<AlVal>{al_tail(node), d}, rest)),
        al_fx_sub(rem, int64_t{1}),
        max_depth
      );
    } else if (al_is_vec(node)) {
      const auto n = al_len(node);
      if (n > rem) {
        return false;
      } else {
        return ast_bounded_loop(
          ast_push_vec(node, int64_t{0}, n, al_fx_add(d, int64_t{1}), rest),
          al_fx_sub(rem, int64_t{1}),
          max_depth
        );
      }
    } else if (al_is_str(node)) {
      if (al_len(node) > int64_t{65536}) {
        return false;
      } else {
        return ast_bounded_loop(rest, al_fx_sub(rem, int64_t{1}), max_depth);
      }
    } else {
      return ast_bounded_loop(rest, al_fx_sub(rem, int64_t{1}), max_depth);
    }
  }
}

/// Checks that an untrusted remote AST obeys strict node-count, depth, and string-length bounds.
// local
[[nodiscard]] bool ast_bounded_p(auto form, int64_t max_nodes, int64_t max_depth) {
  return ast_bounded_loop(
    AstWorkStack{std::vector<AlVal>{form, int64_t{0}}},
    max_nodes,
    max_depth
  );
}

/// Validates incoming JitReq fields (unprivileged reply port, bounded AST, and entry name <= 128 bytes)
/// so malformed requests are dropped before reaching the JIT sandbox. Parameters stay gradual on purpose:
/// a peer can put any value on the wire (field guards run at construction, not on receive), so an annotation
/// here would trap where this returns nil. `fixnump` proves the 61-bit range before the `fx` port comparisons.
// local
[[nodiscard]] bool valid_req_fields_p(auto reply_pid, auto reply_port, auto code, auto fn_name) {
  return (al_is_pid(reply_pid) &&
    al_truthy(fixnump(reply_port)) &&
    (reply_port >= int64_t{1024}) &&
    (reply_port <= int64_t{65535}) &&
    al_is_pair(code) &&
    ast_bounded_p(code, int64_t{4096}, int64_t{64}) &&
    al_is_str(fn_name) &&
    (al_len(fn_name) > int64_t{0}) &&
    (al_len(fn_name) <= int64_t{128}));
}

/// Strips trailing CR/LF characters from sys-exec stdout strings such as mktemp paths and ports.
// local
[[nodiscard]] std::string rstrip_nl_loop(std::string s, int64_t end) {
  if (end <= int64_t{0}) {
    return "";
  } else {
    const auto cc = al_at(s, al_fx_sub(end, int64_t{1}));
    if ((cc == int64_t{10}) || (cc == int64_t{13})) {
      return rstrip_nl_loop(s, al_fx_sub(end, int64_t{1}));
    } else {
      return al_sub(s, int64_t{0}, end);
    }
  }
}

/// Returns a distinct (server-port, client-port) pair as multiple return values in 20000..31999.
// local
[[nodiscard]] std::tuple<Port, Port> parse_port_pair(Port p1, Port p2_raw) {
  return std::make_tuple(p1, [&]() -> AlVal {
    if (p2_raw == p1) {
      if (p1 < int64_t{31999}) {
        return al_fx_add(p1, int64_t{1});
      } else {
        return int64_t{20000};
      }
    } else {
      return p2_raw;
    }
  }());
}

/// Server & Client shell functions with explicit minimal effect tags
/// Receives validated JitReq messages, executes their AST inside a zero-cap sandbox (1 MiB / 100k steps),
/// and replies with JitResp until JitBye or a 5-second idle timeout.
// effects: (!actors !net !jit !try)
[[nodiscard]] AlVal srv_loop() {
  const auto xar_msg = al_recv_timeout(int64_t{5000}); // recv-match
  if (al_is_null(xar_msg)) {
    return al_sym("timeout");
  } else {
    const auto xar_m = al_at_c<1>(xar_msg);
    if (const auto* xar_v = al_get_if<JitBye>(xar_m)) {
      (void)xar_v;
      return al_sym("bye");
    }
    if (const auto* xar_v = al_get_if<JitReq>(xar_m)) {
      const auto reply_pid = xar_v->reply_pid;
      const auto reply_port = xar_v->reply_port;
      const auto code = xar_v->code;
      const auto fn_name = xar_v->fn_name;
      const auto payload = xar_v->payload;
      if (valid_req_fields_p(reply_pid, reply_port, code, fn_name)) {
        const auto sb_res = xa_jit_sandbox(
          code,
          fn_name,
          al_list(payload),
          "none",
          int64_t{1048576},
          int64_t{100000}
        );
        const auto jit_ans = al_if((al_is_vec(sb_res) && al_eq(al_at_c<0>(sb_res), al_sym("ok"))), [&]() { return al_at_c<1>(sb_res); }, [&]() { return al_list(al_sym("sandbox-err"), sb_res); });
        (void)(al_try([=]() -> AlVal {
          (void)(al_node_connect(int64_t{2}, "127.0.0.1", reply_port));
          return al_send(reply_pid, JitResp{al_sym("remote-jit-ok"), al_self(), jit_ans});
        }));
        return srv_loop();
      }
    }
    return srv_loop();
  }
}

/// Starts the authenticated server, then publishes readiness before entering the sandboxed JIT loop.
// effects: (!actors !net !jit !try !fs)
[[nodiscard]] AlVal run_server(Port port, std::string ready) {
  (void)(al_node_listen(int64_t{1}, port));
  (void)(al_write_file(ready, "ready"));
  return srv_loop();
}

/// Connects to node 1, ships a sample AST and payload in JitReq, awaits JitResp, and sends JitBye.
// effects: (!actors !net)
[[nodiscard]] std::vector<AlVal> run_client(Port srv_port, Port cli_port) {
  (void)(al_node_connect(int64_t{1}, "127.0.0.1", srv_port));
  const JitPid remote_main = al_make_pid(int64_t{1}, int64_t{1});
  const auto code = sexp(
    sexp(
      al_sym("def"),
      al_sym("agent-task"),
      sexp(al_sym("m")),
      sexp(
        al_sym("list"),
        sexp(al_sym("get"), al_sym("m"), sexp(al_sym("quote"), al_sym("kind"))),
        sexp(
          al_sym("*"),
          sexp(al_sym("get"), al_sym("m"), sexp(al_sym("quote"), al_sym("n"))),
          int64_t{2}
        ),
        sexp(
          al_sym("len"),
          sexp(al_sym("get"), al_sym("m"), sexp(al_sym("quote"), al_sym("v")))
        )
      )
    )
  );
  const PayloadMap m = AlMap{
    {al_sym("kind"), al_sym("shipped-ast")},
    {al_sym("n"), al_big_int("1000000000000000000000000000000")},
    {al_sym("v"), std::vector<AlVal>{int64_t{10}, int64_t{20}, int64_t{30}, int64_t{40}}},
  };
  [[maybe_unused]] const auto _s = al_send(remote_main, JitReq{al_self(), cli_port, code, "agent-task", m});
  const auto ans = [&]() -> AlVal {
    const auto xar_msg = al_recv_timeout(int64_t{5000}); // recv-match
    if (al_is_null(xar_msg)) {
      throw std::runtime_error(al_str("Remote JIT client timed out"));
    } else {
      const auto xar_m = al_at_c<1>(xar_msg);
      if (const auto* xar_v = al_get_if<JitResp>(xar_m)) {
        const auto tag = xar_v->tag;
        const auto worker = xar_v->worker;
        const auto res = xar_v->ans;
        return al_list(tag, worker, res);
      }
      return nullptr;
    }
  }();
  (void)(al_send(remote_main, JitBye{}));
  return ans;
}

/// Launches the separate JIT server process and reports its exit tuple to the parent.
// effects: (!actors !exec)
[[nodiscard]] AlVal spawn_srv(ExecPid parent, std::string comp, std::string srv_lp, Port port, std::string ready) {
  return al_send(parent, al_sys_exec(al_list(
    comp,
    "--jit-aln",
    srv_lp,
    "--call",
    "run-server",
    "--args",
    al_format_sexp(al_list(port, ready))
  ), ""));
}

/// Waits for the server's readiness marker, or reports early server exit or a bounded startup timeout.
// local
// effects: (!actors !io !fs-ro !try)
[[nodiscard]] AlVal wait_srv_ready(std::string ready, int64_t deadline) {
  if (!al_is_null(sys_lstat(ready))) {
    return true;
  } else if (al_sys_time_ns() >= deadline) {
    throw std::runtime_error(al_str("remote JIT server did not become ready within 10 seconds"));
  } else {
    const auto xar_msg = al_recv_timeout(int64_t{20}); // recv-match
    if (al_is_null(xar_msg)) {
      return wait_srv_ready(ready, deadline);
    } else {
      const auto xar_m = al_at_c<1>(xar_msg);
      if (al_is_pair(xar_m) &&
        (al_is_pair(al_tail(xar_m)) &&
          (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
        const auto rc = al_head(xar_m);
        [[maybe_unused]] const auto _out = al_head(al_tail(xar_m));
        const auto err = al_head(al_tail(al_tail(xar_m)));
        return server_exit_error(rc, err);
      }
      return nullptr;
    }
  }
}

/// Attempts to create a private 0700 temp directory (umask 077), returning nil on failure.
// local
// effects: !exec
[[nodiscard]] std::optional<std::string> try_mk_priv_dir() {
  const auto ex = al_sys_exec(al_list(
    "/bin/sh",
    "-c",
    "PATH=/usr/bin:/bin; umask 077; mktemp -d \"${TMPDIR:-/tmp}/alien_tcp_srv.XXXXXXXX\""
  ), "");
  const auto rc = al_nth(int64_t{0}, ex);
  const auto td = rstrip_nl_loop(al_nth(int64_t{1}, ex), al_len(al_nth(int64_t{1}, ex)));
  if ((rc == int64_t{0}) && (al_len(td) > int64_t{0}) && (al_at_c<0>(td) == int64_t{47})) {
    return td;
  } else {
    return std::nullopt;
  }
}

/// Creates a private 0700 temp directory for staging the server script, narrowing (? str) or erroring.
// local
// effects: !exec
[[nodiscard]] std::string mk_priv_dir() {
  const auto td = try_mk_priv_dir();
  if (!al_is_null(td)) {
    return (*td);
  } else {
    throw std::runtime_error(al_str("failed to create private temp dir"));
  }
}

/// Draws a random port in 20000..31999 from the kernel CSPRNG, returning nil on command failure.
// local
// effects: !exec
[[nodiscard]] std::optional<Port> try_random_port() {
  const auto r = al_sys_exec(al_list(
    "/bin/sh",
    "-c",
    "PATH=/usr/bin:/bin; echo $((20000 + $(od -An -N2 -tu2 /dev/urandom | tr -d ' ') % 12000))"
  ), "");
  const auto out = rstrip_nl_loop(al_nth(int64_t{1}, r), al_len(al_nth(int64_t{1}, r)));
  if ((al_nth(int64_t{0}, r) == int64_t{0}) && (al_len(out) > int64_t{0})) {
    return al_int(out);
  } else {
    return std::nullopt;
  }
}

/// Random port in 20000..31999 from the kernel CSPRNG, narrowing (? Port) or erroring.
// local
// effects: !exec
[[nodiscard]] Port random_port() {
  const auto p = try_random_port();
  if (!al_is_null(p)) {
    return (*p);
  } else {
    throw std::runtime_error(al_str("no random port"));
  }
}

/// Report the launched server's exit status and stderr instead of a backend-specific client error.
// local
[[nodiscard]] AlVal server_exit_error(int64_t rc, std::string err) {
  throw std::runtime_error(al_str(al_cat("Remote JIT server exited (rc=", al_str(rc), "): ", err)));
}

/// Invokes a client callback against server and client ports while tracking its static effect set.
// local
// effects: (!actors !net)
[[nodiscard]] std::vector<AlVal> run_client_fn(std::function<std::vector<AlVal>(Port, Port)> f, Port p1, Port p2) {
  return f(p1, p2);
}

/// Runs the client only after the staged server has bound the listener, reporting early server exits cleanly.
// local
// effects: (!actors !io !net !fs !exec !try)
[[nodiscard]] std::vector<AlVal> run_demo(std::string compiler_bin, std::string td, Port p1, Port p2) {
  const auto srv_lp = al_cat(td, "/srv.aln");
  const auto ready = al_cat(td, "/ready");
  [[maybe_unused]] const auto _w = bytes_write_file(al_read_file("examples/remote_jit_tcp.aln"), srv_lp, int64_t{384});
  [[maybe_unused]] const auto _l = al_node_listen(int64_t{2}, p2);
  [[maybe_unused]] const auto _bg = al_spawn(spawn_srv, al_list(al_self(), compiler_bin, srv_lp, p1, ready));
  [[maybe_unused]] const auto _wait = wait_srv_ready(ready, (al_sys_time_ns() + int64_t{10000000000LL}));
  const auto attempt = al_try([=]() -> std::vector<AlVal> {
    return run_client_fn(
      [=](Port sp, Port cp) -> std::vector<AlVal> {
        return run_client(sp, cp);
      },
      p1,
      p2
    );
  });
  {
    const auto xar_msg = al_recv_timeout(int64_t{2000}); // recv-match
    if (al_is_null(xar_msg)) {
      (void)(nullptr);
    } else {
      const auto xar_m = al_at_c<1>(xar_msg);
      if (al_is_pair(xar_m) &&
        (al_is_pair(al_tail(xar_m)) &&
          (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
        const auto rc = al_head(xar_m);
        [[maybe_unused]] const auto _out = al_head(al_tail(xar_m));
        const auto err = al_head(al_tail(al_tail(xar_m)));
        if (rc == int64_t{0}) {
          (void)(nullptr);
        } else {
          (void)(server_exit_error(rc, err));
        }
      }
    }
  }
  if (al_eq(al_at_c<0>(attempt), al_sym("ok"))) {
    return al_at_c<1>(attempt);
  } else {
    throw std::runtime_error(al_str(al_at_c<1>(attempt)));
  }
}

/// Orchestrates the two-process demo and removes its private staging directory on success or error.
// effects: (!actors !io !net !fs !exec !try)
[[nodiscard]] std::vector<AlVal> demo(std::string compiler_bin) {
  const auto [p1, p2] = parse_port_pair(random_port(), random_port());
  const auto td = mk_priv_dir();
  const auto res = al_try([=]() -> std::vector<AlVal> {
    return run_demo(compiler_bin, td, p1, p2);
  });
  const auto cleanup = al_sys_exec(al_list("/bin/rm", "-rf", "--", td), "");
  if (!(al_eq(al_at_c<0>(res), al_sym("ok")))) {
    throw std::runtime_error(al_str(al_at_c<1>(res)));
  } else if (!(al_head(cleanup) == int64_t{0})) {
    throw std::runtime_error(al_str(al_cat("Could not remove remote JIT scratch directory: ", td)));
  } else {
    return al_at_c<1>(res);
  }
}

